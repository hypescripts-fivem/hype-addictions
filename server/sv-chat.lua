local MAX_TEXT <const> = 200
local SEND_GAP_MS <const> = 500
local CODE_CHARS <const> = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

local function chars(text)
    return utf8.len(text)
end

local loaded = false
local usernames = {}
local serialsByName = {}
local rooms = {}
local lastSend = {}
local lastAction = {}

local function throttle(source, key, gap)
    local now = GetGameTimer()
    lastAction[source] = lastAction[source] or {}
    if now - (lastAction[source][key] or -gap) < gap then return false end
    lastAction[source][key] = now
    return true
end

local function cleanPassword(value)
    return type(value) == "string" and TrimString(value):sub(1, 32) or ""
end

local function settings()
    return GetSettings("chat")
end

local function identifier(source)
    return exports['hype-core']:GetPlayerIdentifier(source)
end

local function account(source)
    local serial = GetPhoneSerial(source)
    if not serial then return nil end
    return serial, usernames[serial]
end

local function nameOf(serial)
    return usernames[serial] or "deleted"
end

local function isMember(room, serial)
    return room.fixedId ~= nil or room.members[serial] == true
end

local function memberCount(room)
    if room.fixedId then return TableSize(usernames) end
    return TableSize(room.members)
end

local function dmChannel(a, b)
    if a > b then a, b = b, a end
    return ("dm:%s:%s"):format(a, b)
end

local function viewChannel(channel, serial)
    if channel:find("^room:") then return channel end

    local a, b = channel:match("^dm:([%w]+):([%w]+)$")
    if a == serial then return "dm:" .. nameOf(b) end
    if b == serial then return "dm:" .. nameOf(a) end
end

local function resolve(serial, channel)
    if type(channel) ~= "string" then return nil, nil, locale("error_invalid_action") end

    local roomId = tonumber(channel:match("^room:(%d+)$"))
    if roomId then
        local room = rooms[roomId]
        if not room then return nil, nil, locale("error_chat_room_gone") end
        if not isMember(room, serial) then return nil, nil, locale("error_chat_not_member") end
        return "room:" .. room.id, room
    end

    local username = channel:match("^dm:([%w_]+)$")
    local other = username and serialsByName[username:lower()]
    if not other then return nil, nil, locale("error_chat_user_unknown") end
    if other == serial then return nil, nil, locale("error_chat_self") end
    return dmChannel(serial, other), other
end

local function placeholders(count)
    return ("?, "):rep(count):sub(1, -3)
end

local function messageView(row, serial, status)
    local me = row.sender_serial == serial
    return {
        id = row.id,
        from = nameOf(row.sender_serial),
        me = me,
        status = me and (status or "delivered") or nil,
        kind = row.kind == "location" and "location" or "text",
        text = row.text,
        x = row.x,
        y = row.y,
        at = tonumber(row.at) or os.time(),
    }
end

local function markRead(serial, channel, id)
    MySQL.insert([[INSERT INTO hype_addictions_chat_reads (serial, channel, last_id, delivered_id) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE last_id = GREATEST(last_id, VALUES(last_id)), delivered_id = GREATEST(delivered_id, VALUES(delivered_id))]],
        { serial, channel, id, id })
end

local function markDelivered(serial, channel, id)
    MySQL.insert([[INSERT INTO hype_addictions_chat_reads (serial, channel, last_id, delivered_id) VALUES (?, ?, 0, ?)
        ON DUPLICATE KEY UPDATE delivered_id = GREATEST(delivered_id, VALUES(delivered_id))]], { serial, channel, id })
end

local function pushReceipt(channel, readerSerial, kind, id)
    local a, b = channel:match("^dm:([%w]+):([%w]+)$")
    if not a then return end
    local other = a == readerSerial and b or a

    for source, serial in pairs(GetOpenPhoneSources()) do
        if serial == other then
            TriggerClientEvent("hype-addictions:client:chat-receipt", source, { channel = "dm:" .. nameOf(readerSerial), [kind] = id })
        end
    end
end

local function readUpToNow(serial, channel)
    MySQL.insert.await([[INSERT INTO hype_addictions_chat_reads (serial, channel, last_id)
        SELECT ?, ?, COALESCE(MAX(id), 0) FROM hype_addictions_chat_messages WHERE channel = ?
        ON DUPLICATE KEY UPDATE last_id = GREATEST(hype_addictions_chat_reads.last_id, VALUES(last_id))]], { serial, channel, channel })
end

local function recipients(channel, target)
    local list = {}
    for source, serial in pairs(GetOpenPhoneSources()) do
        if usernames[serial] then
            if type(target) == "table" then
                if isMember(target, serial) then list[source] = serial end
            elseif channel:find(serial, 1, true) then
                list[source] = serial
            end
        end
    end
    return list
end

local function pushRoomRemoved(roomId, serials)
    for source, serial in pairs(GetOpenPhoneSources()) do
        if not serials or serials[serial] then
            TriggerClientEvent("hype-addictions:client:chat-room-removed", source, roomId)
        end
    end
end

local function syncFixedRooms()
    if not loaded then return end

    local wanted = {}
    for _, entry in ipairs(settings().fixedRooms or {}) do wanted[entry.id] = entry.name end

    for id, room in pairs(rooms) do
        if room.fixedId and not wanted[room.fixedId] then
            rooms[id] = nil
            MySQL.update("DELETE FROM hype_addictions_chat_rooms WHERE id = ?", { id })
            MySQL.update("DELETE FROM hype_addictions_chat_messages WHERE channel = ?", { "room:" .. id })
            MySQL.update("DELETE FROM hype_addictions_chat_reads WHERE channel = ?", { "room:" .. id })
            pushRoomRemoved(id)
        end
    end

    for fixedId, name in pairs(wanted) do
        local existing
        for _, room in pairs(rooms) do
            if room.fixedId == fixedId then existing = room end
        end

        if existing then
            if existing.name ~= name then
                local ok = pcall(MySQL.update.await, "UPDATE hype_addictions_chat_rooms SET name = ? WHERE id = ?", { name, existing.id })
                if ok then existing.name = name else Debug("error", "HSChat fixed room name '%s' is taken", name) end
            end
        else
            local ok, id = pcall(MySQL.insert.await, "INSERT INTO hype_addictions_chat_rooms (name, fixed_id) VALUES (?, ?)", { name, fixedId })
            if ok and id then
                rooms[id] = { id = id, name = name, fixedId = fixedId, members = {} }
            else
                Debug("error", "HSChat fixed room '%s' could not be created (name taken?)", name)
            end
        end
    end
end

local function load()
    local ok, accounts = pcall(MySQL.query.await, "SELECT serial, username FROM hype_addictions_chat_accounts")
    if not ok then return Debug("error", "HSChat tables are missing: run INSTALL/install.sql") end

    for _, row in ipairs(accounts or {}) do
        usernames[row.serial] = row.username
        serialsByName[row.username:lower()] = row.serial
    end

    for _, row in ipairs(MySQL.query.await("SELECT id, name, owner_serial, password, fixed_id FROM hype_addictions_chat_rooms") or {}) do
        rooms[row.id] = { id = row.id, name = row.name, owner = row.owner_serial, password = row.password, fixedId = row.fixed_id, members = {} }
    end

    for _, row in ipairs(MySQL.query.await("SELECT room_id, serial FROM hype_addictions_chat_members") or {}) do
        local room = rooms[row.room_id]
        if room then room.members[row.serial] = true end
    end

    if not pcall(MySQL.query.await, "SELECT delivered_id FROM hype_addictions_chat_reads LIMIT 0") then
        pcall(MySQL.query.await, "ALTER TABLE hype_addictions_chat_reads ADD COLUMN delivered_id INT NOT NULL DEFAULT 0")
    end

    loaded = true
    syncFixedRooms()
    Debug("success", "HSChat loaded: %d accounts, %d rooms", TableSize(usernames), TableSize(rooms))
end

AddEventHandler("hype-addictions:server:ready", function()
    if not loaded then load() end
end)

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "chat" then syncFixedRooms() end
end)

local function guard(source, needAccount)
    if not loaded or not settings().enabled then return nil, Fail(locale("error_chat_disabled")) end
    if not IsPhoneOpenServer(source) then return nil, Fail(locale("error_invalid_action")) end

    local serial, username = account(source)
    if not serial then return nil, Fail(locale("error_invalid_action")) end
    if needAccount and not username then return nil, Fail(locale("error_chat_no_account")) end
    return serial
end

-- chat-state runs several aggregate queries, so a burst of calls gets the answer from a second ago.
-- Any other chat action clears it, so a fresh account, room or message shows up straight away
local stateCache = {}

local function callback(name, handler)
    lib.callback.register("hype-addictions:server:" .. name, function(source, ...)
        if name ~= "chat-state" then stateCache[source] = nil end
        local ok, response = pcall(handler, source, ...)
        if not ok then
            Debug("error", "%s failed: %s", name, tostring(response))
            return Fail(locale("error_generic"))
        end
        return response
    end)
end

local buildChatState

callback("chat-state", function(source)
    local cached = stateCache[source]
    if cached and GetGameTimer() - cached.at < 1000 then return cached.response end
    local response = buildChatState(source)
    stateCache[source] = { at = GetGameTimer(), response = response }
    return response
end)

buildChatState = function(source)
    if not loaded or not settings().enabled then return Success({ enabled = false }) end
    local serial, username = account(source)
    if not serial then return Fail(locale("error_invalid_action")) end
    if not username then return Success({ enabled = true, account = false }) end

    local channels, views = {}, {}

    for _, room in pairs(rooms) do
        if isMember(room, serial) then
            local channel = "room:" .. room.id
            channels[#channels + 1] = channel
            views[channel] = {
                channel = channel,
                kind = "room",
                id = room.id,
                name = room.name,
                fixed = room.fixedId ~= nil,
                owner = room.owner == serial,
                locked = room.password ~= nil,
                unread = 0,
            }
        end
    end

    local like = MySQL.query.await("SELECT DISTINCT channel FROM hype_addictions_chat_messages WHERE channel LIKE ? OR channel LIKE ?",
        { ("dm:%s:%%"):format(serial), ("dm:%%:%s"):format(serial) }) or {}
    for _, row in ipairs(like) do
        local view = viewChannel(row.channel, serial)
        if view then
            channels[#channels + 1] = row.channel
            views[row.channel] = { channel = view, kind = "dm", name = view:sub(4), unread = 0 }
        end
    end

    local unreadTotal = 0
    if #channels > 0 then
        local values = { serial }
        for _, channel in ipairs(channels) do values[#values + 1] = channel end
        values[#values + 1] = serial

        local unread = MySQL.query.await(([[
            SELECT m.channel, COUNT(*) AS count FROM hype_addictions_chat_messages m
            LEFT JOIN hype_addictions_chat_reads r ON r.serial = ? AND r.channel = m.channel
            WHERE m.channel IN (%s) AND m.sender_serial <> ? AND m.id > COALESCE(r.last_id, 0)
            GROUP BY m.channel]]):format(placeholders(#channels)), values) or {}
        for _, row in ipairs(unread) do
            if views[row.channel] then
                views[row.channel].unread = tonumber(row.count) or 0
                unreadTotal = unreadTotal + views[row.channel].unread
            end
        end

        local last = MySQL.query.await(([[
            SELECT m.channel, m.kind, m.text, m.id FROM hype_addictions_chat_messages m
            JOIN (SELECT channel, MAX(id) AS id FROM hype_addictions_chat_messages WHERE channel IN (%s) GROUP BY channel) l ON l.id = m.id]])
            :format(placeholders(#channels)), channels) or {}
        for _, row in ipairs(last) do
            local view = views[row.channel]
            if view then
                view.last = row.text
                view.lastKind = row.kind
                view.lastId = row.id

                if view.kind == "dm" and view.unread > 0 then
                    markDelivered(serial, row.channel, row.id)
                    pushReceipt(row.channel, serial, "delivered", row.id)
                end
            end
        end
    end

    local list = {}
    for _, view in pairs(views) do list[#list + 1] = view end
    table.sort(list, function(a, b) return (a.lastId or 0) > (b.lastId or 0) end)

    return Success({ enabled = true, account = { username = username }, channels = list, unread = unreadTotal })
end

callback("chat-register", function(source, code, username)
    local serial, failure = guard(source)
    if not serial then return failure end
    if usernames[serial] then return Fail(locale("error_chat_registered")) end

    code = type(code) == "string" and TrimString(code):upper() or ""
    username = type(username) == "string" and TrimString(username) or ""

    local cfg = settings()
    if #username < cfg.usernameMin or #username > cfg.usernameMax or not username:match("^[%w_]+$") then
        return Fail(locale("error_chat_username", cfg.usernameMin, cfg.usernameMax))
    end
    if serialsByName[username:lower()] then return Fail(locale("error_chat_username_taken")) end

    local row = MySQL.single.await(
        "SELECT identifier, used_at IS NULL AND created_at > (NOW() - INTERVAL ? HOUR) AS usable FROM hype_addictions_chat_codes WHERE code = ?",
        { cfg.referral.codeHours, code })
    if not row or not ToBoolean(row.usable) then return Fail(locale("error_chat_code")) end
    if row.identifier ~= identifier(source) then return Fail(locale("error_chat_code_owner")) end

    local closed = MySQL.update.await("UPDATE hype_addictions_chat_codes SET used_at = NOW(), used_serial = ? WHERE code = ? AND used_at IS NULL",
        { serial, code })
    if closed ~= 1 then return Fail(locale("error_chat_code")) end

    local ok = pcall(MySQL.insert.await, "INSERT INTO hype_addictions_chat_accounts (serial, username) VALUES (?, ?)", { serial, username })
    if not ok then
        MySQL.update.await("UPDATE hype_addictions_chat_codes SET used_at = NULL, used_serial = NULL WHERE code = ?", { code })
        return Fail(locale("error_chat_username_taken"))
    end

    usernames[serial] = username
    serialsByName[username:lower()] = serial

    for _, room in pairs(rooms) do
        if room.fixedId then readUpToNow(serial, "room:" .. room.id) end
    end

    return Success({ username = username })
end)

callback("chat-discover", function(source)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    local list = {}
    for _, room in pairs(rooms) do
        if not room.fixedId then
            list[#list + 1] = {
                id = room.id,
                name = room.name,
                members = memberCount(room),
                locked = room.password ~= nil,
                joined = isMember(room, serial),
            }
        end
    end
    table.sort(list, function(a, b) return a.members > b.members end)
    while #list > 50 do table.remove(list) end

    return Success({ rooms = list })
end)

callback("chat-room-create", function(source, name, password)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    if not throttle(source, "room-create", 2000) then return Fail(locale("error_too_fast")) end

    name = type(name) == "string" and TrimString(name) or ""
    local length = chars(name)
    if not length or length < 3 or length > 24 or name:find("%c") then return Fail(locale("error_chat_room_name")) end
    password = cleanPassword(password)

    local owned = 0
    for _, room in pairs(rooms) do
        if room.name:lower() == name:lower() then return Fail(locale("error_chat_room_taken")) end
        if room.owner == serial then owned = owned + 1 end
    end
    if owned >= settings().maxRoomsPerUser then return Fail(locale("error_chat_room_limit")) end

    local ok, id = pcall(MySQL.insert.await, "INSERT INTO hype_addictions_chat_rooms (name, owner_serial, password) VALUES (?, ?, ?)",
        { name, serial, password ~= "" and password or nil })
    if not ok or not id then return Fail(locale("error_chat_room_taken")) end

    MySQL.insert.await("INSERT IGNORE INTO hype_addictions_chat_members (room_id, serial) VALUES (?, ?)", { id, serial })
    rooms[id] = { id = id, name = name, owner = serial, password = password ~= "" and password or nil, members = { [serial] = true } }

    return Success({ channel = "room:" .. id, id = id, name = name })
end)

callback("chat-room-join", function(source, id, password)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    local room = rooms[tonumber(id) or -1]
    if not room then return Fail(locale("error_chat_room_gone")) end
    if isMember(room, serial) then return Success({ channel = "room:" .. room.id }) end
    if not throttle(source, "room-join", 1000) then return Fail(locale("error_too_fast")) end
    if room.password and room.password ~= cleanPassword(password) then return Fail(locale("error_chat_room_password")) end

    MySQL.insert.await("INSERT IGNORE INTO hype_addictions_chat_members (room_id, serial) VALUES (?, ?)", { room.id, serial })
    room.members[serial] = true
    readUpToNow(serial, "room:" .. room.id)
    return Success({ channel = "room:" .. room.id })
end)

local function deleteRoom(room)
    local members = room.members
    rooms[room.id] = nil
    MySQL.update.await("DELETE FROM hype_addictions_chat_rooms WHERE id = ?", { room.id })
    MySQL.update("DELETE FROM hype_addictions_chat_members WHERE room_id = ?", { room.id })
    MySQL.update("DELETE FROM hype_addictions_chat_messages WHERE channel = ?", { "room:" .. room.id })
    MySQL.update("DELETE FROM hype_addictions_chat_reads WHERE channel = ?", { "room:" .. room.id })
    pushRoomRemoved(room.id, members)
end

callback("chat-room-leave", function(source, id)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    local room = rooms[tonumber(id) or -1]
    if not room then return Fail(locale("error_chat_room_gone")) end
    if room.fixedId then return Fail(locale("error_chat_fixed")) end

    if room.owner == serial then
        deleteRoom(room)
        return Success()
    end

    room.members[serial] = nil
    MySQL.update.await("DELETE FROM hype_addictions_chat_members WHERE room_id = ? AND serial = ?", { room.id, serial })
    return Success()
end)

callback("chat-room-kick", function(source, id, username)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    local room = rooms[tonumber(id) or -1]
    if not room then return Fail(locale("error_chat_room_gone")) end
    if room.fixedId then return Fail(locale("error_chat_fixed")) end
    if room.owner ~= serial then return Fail(locale("error_chat_not_owner")) end

    local target = type(username) == "string" and serialsByName[username:lower()]
    if not target or not room.members[target] then return Fail(locale("error_chat_user_unknown")) end
    if target == serial then return Fail(locale("error_chat_self")) end

    room.members[target] = nil
    MySQL.update.await("DELETE FROM hype_addictions_chat_members WHERE room_id = ? AND serial = ?", { room.id, target })
    pushRoomRemoved(room.id, { [target] = true })
    return Success()
end)

callback("chat-room-members", function(source, id)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    local room = rooms[tonumber(id) or -1]
    if not room or not isMember(room, serial) then return Fail(locale("error_chat_not_member")) end

    local list = {}
    if not room.fixedId then
        for member in pairs(room.members) do
            list[#list + 1] = { username = nameOf(member), owner = member == room.owner }
        end
        table.sort(list, function(a, b) return a.owner and not b.owner or (a.owner == b.owner and a.username < b.username) end)
    end

    return Success({ members = list, count = memberCount(room), owner = room.owner == serial, fixed = room.fixedId ~= nil })
end)

callback("chat-history", function(source, channel)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    local db, target, err = resolve(serial, channel)
    if not db then return Fail(err) end

    local limit = math.min(100, settings().historyLimit)
    local rows = MySQL.query.await(([[
        SELECT * FROM (SELECT id, sender_serial, kind, text, x, y, UNIX_TIMESTAMP(created_at) AS at
        FROM hype_addictions_chat_messages WHERE channel = ? ORDER BY id DESC LIMIT %d) recent ORDER BY id ASC]]):format(limit), { db }) or {}

    local readId, deliveredId = math.huge, math.huge
    local other = type(target) == "string" and target or nil
    if other then
        local receipt = MySQL.single.await("SELECT last_id, delivered_id FROM hype_addictions_chat_reads WHERE serial = ? AND channel = ?", { other, db })
        readId = receipt and tonumber(receipt.last_id) or 0
        deliveredId = math.max(readId, receipt and tonumber(receipt.delivered_id) or 0)
    end

    local list = {}
    for _, row in ipairs(rows) do
        local status = "delivered"
        if other then status = row.id <= readId and "read" or row.id <= deliveredId and "delivered" or "sent" end
        list[#list + 1] = messageView(row, serial, status)
    end

    if #rows > 0 then
        markRead(serial, db, rows[#rows].id)
        if other then pushReceipt(db, serial, "read", rows[#rows].id) end
    end

    return Success({ messages = list })
end)

callback("chat-read", function(source, channel, id)
    local serial = account(source)
    if not serial or not usernames[serial] or type(id) ~= "number" then return false end
    local db, target = resolve(serial, channel)
    if db then
        -- Never past the newest message, or future messages would arrive already "read"
        local newest = tonumber(MySQL.scalar.await("SELECT MAX(id) FROM hype_addictions_chat_messages WHERE channel = ?", { db })) or 0
        id = math.min(math.floor(id), newest)
        if id <= 0 then return true end
        markRead(serial, db, id)
        if type(target) == "string" then pushReceipt(db, serial, "read", id) end
    end
    return true
end)

callback("chat-send", function(source, channel, payload)
    local serial, failure = guard(source, true)
    if not serial then return failure end
    if type(payload) ~= "table" then return Fail(locale("error_invalid_action")) end
    if not GetPhoneSim(source) then return Fail(locale("error_no_sim")) end

    local now = GetGameTimer()
    if now - (lastSend[source] or 0) < SEND_GAP_MS then return Fail(locale("error_too_fast")) end
    lastSend[source] = now

    local db, target, err = resolve(serial, channel)
    if not db then return Fail(err) end

    local kind, text, x, y = "text", nil, nil, nil
    local coords = GetEntityCoords(GetPlayerPed(source))

    if payload.location == true then
        kind, text = "location", "location"
        x, y = math.floor(coords.x * 10) / 10, math.floor(coords.y * 10) / 10
    else
        text = type(payload.text) == "string" and TrimString(payload.text) or ""
        local length = chars(text)
        if text == "" or not length or length > MAX_TEXT then return Fail(locale("error_chat_text")) end
    end

    local id = MySQL.insert.await("INSERT INTO hype_addictions_chat_messages (channel, sender_serial, kind, text, x, y) VALUES (?, ?, ?, ?, ?, ?)",
        { db, serial, kind, text, x, y })
    if not id then return Fail(locale("error_database")) end
    markRead(serial, db, id)

    local row = { id = id, sender_serial = serial, kind = kind, text = text, x = x, y = y, at = os.time() }
    local receivers = recipients(db, target)

    local status = "delivered"
    if type(target) == "string" then
        status = "sent"
        for _, receiverSerial in pairs(receivers) do
            if receiverSerial == target then status = "delivered" end
        end
        if status == "delivered" then markDelivered(target, db, id) end
    end

    for receiver, receiverSerial in pairs(receivers) do
        TriggerClientEvent("hype-addictions:client:chat-message", receiver, {
            channel = viewChannel(db, receiverSerial),
            message = messageView(row, receiverSerial, status),
        })
    end

    if PhoneTipOff(source, settings().vpnMessageRiskPercent) then
        TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", { x = coords.x, y = coords.y, z = coords.z })
        Debug("info", "HSChat message of player %s tipped off the police (no VPN)", source)
    end

    return Success({ id = id, status = status })
end)

callback("chat-listings", function(source)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    local rows = MySQL.query.await([[
        SELECT id, seller_serial, title, price, description, UNIX_TIMESTAMP(expires_at) - UNIX_TIMESTAMP(NOW()) AS seconds
        FROM hype_addictions_chat_listings WHERE expires_at > NOW() ORDER BY id DESC LIMIT 100]]) or {}

    local list = {}
    for _, row in ipairs(rows) do
        list[#list + 1] = {
            id = row.id,
            seller = nameOf(row.seller_serial),
            mine = row.seller_serial == serial,
            title = row.title,
            price = row.price,
            description = row.description,
            hours = math.max(1, math.ceil((tonumber(row.seconds) or 0) / 3600)),
        }
    end

    return Success({ listings = list, max = settings().maxListings })
end)

callback("chat-listing-create", function(source, title, price, description)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    if not throttle(source, "listing-create", 2000) then return Fail(locale("error_too_fast")) end

    title = type(title) == "string" and TrimString(title) or ""
    description = type(description) == "string" and TrimString(description) or ""
    price = tonumber(price)
    local titleLength, descriptionLength = chars(title), chars(description)
    if title == "" or not titleLength or titleLength > 40 or not descriptionLength or descriptionLength > 200
        or not price or price ~= math.floor(price) or price < 1 or price > 10000000 then
        return Fail(locale("error_chat_listing"))
    end

    local active = MySQL.scalar.await("SELECT COUNT(*) FROM hype_addictions_chat_listings WHERE seller_serial = ? AND expires_at > NOW()", { serial })
    if (tonumber(active) or 0) >= settings().maxListings then return Fail(locale("error_chat_listing_limit")) end

    local id = MySQL.insert.await([[INSERT INTO hype_addictions_chat_listings (seller_serial, title, price, description, expires_at)
        VALUES (?, ?, ?, ?, NOW() + INTERVAL ? MINUTE)]], { serial, title, math.tointeger(price), description, math.floor(settings().listingHours * 60) })
    if not id then return Fail(locale("error_database")) end

    return Success({ id = id })
end)

callback("chat-listing-delete", function(source, id)
    local serial, failure = guard(source, true)
    if not serial then return failure end

    local deleted = MySQL.update.await("DELETE FROM hype_addictions_chat_listings WHERE id = ? AND seller_serial = ?", { tonumber(id) or -1, serial })
    if deleted ~= 1 then return Fail(locale("error_invalid_action")) end
    return Success()
end)

local function nearNpc(source)
    local maxDistance = tonumber(GetSettings("general").interaction.maxDistance) or 4.0
    for _, location in ipairs(settings().referral.locations or {}) do
        if exports['hype-core']:IsPlayerNearCoords(source, vec3(location.x, location.y, location.z), maxDistance) then return true end
    end
    return false
end

local function currentCode(source)
    return MySQL.scalar.await(
        "SELECT code FROM hype_addictions_chat_codes WHERE identifier = ? AND used_at IS NULL AND created_at > (NOW() - INTERVAL ? HOUR) ORDER BY created_at DESC LIMIT 1",
        { identifier(source), settings().referral.codeHours })
end

local function newCode(owner)
    for _ = 1, 10 do
        local chars = {}
        for index = 1, 5 do
            local at = math.random(#CODE_CHARS)
            chars[index] = CODE_CHARS:sub(at, at)
        end

        local code = "HS-" .. table.concat(chars)
        local ok, inserted = pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_chat_codes (code, identifier) VALUES (?, ?)", { code, owner })
        if ok and inserted == 1 then return code end
    end
end

local function npcGuard(source)
    local cfg = settings()
    if not loaded or not cfg.enabled or not cfg.referral.enabled then return Fail(DealerLine("npc_closed")) end
    if not nearNpc(source) then return Fail(locale("error_too_far")) end
    if not identifier(source) then return Fail(locale("error_invalid_action")) end
end

local function npcOptions()
    return {
        { id = "buy", label = locale("npc_opt_buy", settings().referral.price) },
        { id = "code", label = locale("npc_opt_code") },
        { id = "about", label = locale("npc_opt_about") },
        { id = "contacts", label = locale("npc_opt_contacts") },
        { id = "leave", label = locale("npc_opt_leave") },
    }
end

callback("chat-npc-talk", function(source)
    local failure = npcGuard(source)
    if failure then return failure end
    return Success({ name = locale("chat_npc_name"), text = DealerLine("npc_greet"), options = npcOptions() })
end)

callback("chat-npc-option", function(source, option)
    local failure = npcGuard(source)
    if failure then return failure end

    if option == "leave" then return Success({ text = DealerLine("npc_bye"), close = true }) end
    if option == "about" then return Success({ text = DealerLine("npc_about") }) end
    if option == "contacts" then return Success({ text = RexIntroductions(source) }) end

    if option == "code" then
        local code = currentCode(source)
        return Success({ text = code and DealerLine("npc_code_again", code) or DealerLine("npc_code_none") })
    end

    if option ~= "buy" then return Fail(locale("error_invalid_action")) end

    if not throttle(source, "npc-buy", 2000) then return Fail(locale("error_too_fast")) end

    local existing = currentCode(source)
    if existing then return Success({ text = DealerLine("npc_has_code", existing) }) end

    local referral = settings().referral
    local core = exports['hype-core']
    if (tonumber(core:GetPlayerMoney(source, referral.account)) or 0) < referral.price then
        return Success({ text = DealerLine("npc_no_money", referral.price) })
    end

    local code = newCode(identifier(source))
    if not code then return Fail(locale("error_database")) end

    if referral.price > 0 and not core:RemovePlayerMoney(source, referral.account, referral.price) then
        MySQL.update.await("DELETE FROM hype_addictions_chat_codes WHERE code = ?", { code })
        return Success({ text = DealerLine("npc_no_money", referral.price) })
    end

    Notify(source, locale("notify_chat_code", code), "success")
    return Success({ text = DealerLine("npc_code_bought", code), code = code })
end)

function GetChatModeration()
    local roomList = {}
    for _, room in pairs(rooms) do
        roomList[#roomList + 1] = {
            id = room.id,
            name = room.name,
            owner = room.owner and nameOf(room.owner) or false,
            members = memberCount(room),
            locked = room.password ~= nil,
            fixed = room.fixedId ~= nil,
        }
    end
    table.sort(roomList, function(a, b) return a.members > b.members end)

    local listings = {}
    local ok, rows = pcall(MySQL.query.await,
        "SELECT id, seller_serial, title, price FROM hype_addictions_chat_listings WHERE expires_at > NOW() ORDER BY id DESC LIMIT 200")
    for _, row in ipairs(ok and rows or {}) do
        listings[#listings + 1] = { id = row.id, title = row.title, price = row.price, seller = nameOf(row.seller_serial) }
    end

    return { rooms = roomList, listings = listings, accounts = TableSize(usernames) }
end

function DeleteChatEntry(kind, id)
    if kind == "room" then
        local room = rooms[id]
        if not room or room.fixedId then return false end
        deleteRoom(room)
        return true, room.name
    end

    if kind == "listing" then
        local row = MySQL.single.await("SELECT title FROM hype_addictions_chat_listings WHERE id = ?", { id })
        if not row then return false end
        MySQL.update.await("DELETE FROM hype_addictions_chat_listings WHERE id = ?", { id })
        return true, row.title
    end

    return false
end

CreateThread(function()
    while true do
        Wait(10 * 60 * 1000)

        local ok, err = pcall(function()
            if not loaded then return end
            MySQL.update.await("DELETE FROM hype_addictions_chat_listings WHERE expires_at <= NOW()")
            MySQL.update.await("DELETE FROM hype_addictions_chat_codes WHERE used_at IS NULL AND created_at <= (NOW() - INTERVAL ? HOUR)",
                { settings().referral.codeHours })

            local limit = settings().historyLimit
            local full = MySQL.query.await("SELECT channel FROM hype_addictions_chat_messages GROUP BY channel HAVING COUNT(*) > ?", { limit })
            for _, row in ipairs(full or {}) do
                local cutoff = MySQL.scalar.await(
                    ("SELECT id FROM hype_addictions_chat_messages WHERE channel = ? ORDER BY id DESC LIMIT 1 OFFSET %d"):format(limit - 1), { row.channel })
                if cutoff then
                    MySQL.update.await("DELETE FROM hype_addictions_chat_messages WHERE channel = ? AND id < ?", { row.channel, cutoff })
                end
            end
        end)
        if not ok then Debug("error", "HSChat cleanup failed: %s", tostring(err)) end
    end
end)

AddEventHandler("playerDropped", function()
    lastSend[source], lastAction[source], stateCache[source] = nil, nil, nil
end)
