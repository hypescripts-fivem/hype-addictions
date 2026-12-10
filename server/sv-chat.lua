local MAX_TEXT <const> = 200
local SEND_GAP_MS <const> = 500
local CODE_CHARS <const> = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
local STATE_CACHE_MS <const> = 1000
local MAX_DISCOVER_ROOMS <const> = 50
local CLEANUP_INTERVAL_MS <const> = 10 * 60 * 1000

local loaded = false
local usernames = {}
local serialsByName = {}
local rooms = {}
local lastSend = {}
local lastAction = {}

-- chat-state runs several aggregate queries, so a burst of calls gets the answer from a second ago.
-- Any other chat action clears it, so a fresh account, room or message shows up straight away
local stateCache = {}

local function getTextLength(text)
    return utf8.len(text)
end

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

local function getChatSettings()
    return GetSettings("chat")
end

local function getIdentifier(source)
    return Framework.Server.GetPlayerIdentifier(source)
end

local function getAccount(source)
    local serial = GetPhoneSerial(source)
    if not serial then return nil end
    return serial, usernames[serial]
end

local function getUsername(serial)
    return usernames[serial] or "deleted"
end

local function isMember(room, serial)
    return room.fixedId ~= nil or room.members[serial] == true
end

local function countMembers(room)
    if room.fixedId then return TableSize(usernames) end
    return TableSize(room.members)
end

local function buildDmChannel(a, b)
    if a > b then a, b = b, a end
    return ("dm:%s:%s"):format(a, b)
end

local function getViewChannel(channel, serial)
    if channel:find("^room:") then return channel end

    local a, b = channel:match("^dm:([%w]+):([%w]+)$")
    if a == serial then return "dm:" .. getUsername(b) end
    if b == serial then return "dm:" .. getUsername(a) end
end

local function resolveChannel(serial, channel)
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
    return buildDmChannel(serial, other), other
end

local function buildPlaceholders(count)
    return ("?, "):rep(count):sub(1, -3)
end

local function buildMessageView(row, serial, status)
    local me = row.sender_serial == serial
    return {
        id = row.id,
        from = getUsername(row.sender_serial),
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

local function markReadUpToNow(serial, channel)
    MySQL.insert.await([[INSERT INTO hype_addictions_chat_reads (serial, channel, last_id)
        SELECT ?, ?, COALESCE(MAX(id), 0) FROM hype_addictions_chat_messages WHERE channel = ?
        ON DUPLICATE KEY UPDATE last_id = GREATEST(hype_addictions_chat_reads.last_id, VALUES(last_id))]], { serial, channel, channel })
end

local function pushReceipt(channel, readerSerial, kind, id)
    local a, b = channel:match("^dm:([%w]+):([%w]+)$")
    if not a then return end
    local other = a == readerSerial and b or a

    for source, serial in pairs(GetOpenPhoneSources()) do
        if serial == other then
            TriggerClientEvent("hype-addictions:client:chat-receipt", source, { channel = "dm:" .. getUsername(readerSerial), [kind] = id })
        end
    end
end

local function getRecipients(channel, target)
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

local function removeStaleFixedRooms(wanted)
    for id, room in pairs(rooms) do
        if room.fixedId and not wanted[room.fixedId] then
            rooms[id] = nil
            MySQL.update("DELETE FROM hype_addictions_chat_rooms WHERE id = ?", { id })
            MySQL.update("DELETE FROM hype_addictions_chat_messages WHERE channel = ?", { "room:" .. id })
            MySQL.update("DELETE FROM hype_addictions_chat_reads WHERE channel = ?", { "room:" .. id })
            pushRoomRemoved(id)
        end
    end
end

local function upsertFixedRoom(fixedId, name)
    local existing
    for _, room in pairs(rooms) do
        if room.fixedId == fixedId then existing = room end
    end

    if not existing then
        local ok, id = pcall(MySQL.insert.await, "INSERT INTO hype_addictions_chat_rooms (name, fixed_id) VALUES (?, ?)", { name, fixedId })
        if ok and id then
            rooms[id] = { id = id, name = name, fixedId = fixedId, members = {} }
        else
            Debug("error", "HSChat fixed room '%s' could not be created (name taken?)", name)
        end
        return
    end

    if existing.name == name then return end
    local ok = pcall(MySQL.update.await, "UPDATE hype_addictions_chat_rooms SET name = ? WHERE id = ?", { name, existing.id })
    if ok then existing.name = name else Debug("error", "HSChat fixed room name '%s' is taken", name) end
end

local function syncFixedRooms()
    if not loaded then return end

    local wanted = {}
    for _, entry in ipairs(getChatSettings().fixedRooms or {}) do wanted[entry.id] = entry.name end

    removeStaleFixedRooms(wanted)
    for fixedId, name in pairs(wanted) do upsertFixedRoom(fixedId, name) end
end

local function loadChat()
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

local function guardChatAction(source, needAccount)
    if not loaded or not getChatSettings().enabled then return nil, Fail(locale("error_chat_disabled")) end
    if not IsPhoneOpen(source) then return nil, Fail(locale("error_invalid_action")) end

    local serial, username = getAccount(source)
    if not serial then return nil, Fail(locale("error_invalid_action")) end
    if needAccount and not username then return nil, Fail(locale("error_chat_no_account")) end
    return serial
end

local function deleteRoom(room)
    local members = room.members
    rooms[room.id] = nil
    MySQL.update.await("DELETE FROM hype_addictions_chat_rooms WHERE id = ?", { room.id })
    MySQL.update("DELETE FROM hype_addictions_chat_members WHERE room_id = ?", { room.id })
    MySQL.update("DELETE FROM hype_addictions_chat_messages WHERE channel = ?", { "room:" .. room.id })
    MySQL.update("DELETE FROM hype_addictions_chat_reads WHERE channel = ?", { "room:" .. room.id })
    pushRoomRemoved(room.id, members)
end

local function addRoomViews(serial, channels, views)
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
end

local function addDmViews(serial, channels, views)
    local rows = MySQL.query.await("SELECT DISTINCT channel FROM hype_addictions_chat_messages WHERE channel LIKE ? OR channel LIKE ?",
        { ("dm:%s:%%"):format(serial), ("dm:%%:%s"):format(serial) }) or {}
    for _, row in ipairs(rows) do
        local view = getViewChannel(row.channel, serial)
        if view then
            channels[#channels + 1] = row.channel
            views[row.channel] = { channel = view, kind = "dm", name = view:sub(4), unread = 0 }
        end
    end
end

--- Fills in the unread count of every view and returns their total
local function applyUnreadCounts(serial, channels, views)
    local values = { serial }
    for i = 1, #channels do values[#values + 1] = channels[i] end
    values[#values + 1] = serial

    local rows = MySQL.query.await(([[
        SELECT m.channel, COUNT(*) AS count FROM hype_addictions_chat_messages m
        LEFT JOIN hype_addictions_chat_reads r ON r.serial = ? AND r.channel = m.channel
        WHERE m.channel IN (%s) AND m.sender_serial <> ? AND m.id > COALESCE(r.last_id, 0)
        GROUP BY m.channel]]):format(buildPlaceholders(#channels)), values) or {}

    local total = 0
    for _, row in ipairs(rows) do
        local view = views[row.channel]
        if view then
            view.unread = tonumber(row.count) or 0
            total = total + view.unread
        end
    end
    return total
end

local function applyLastMessages(serial, channels, views)
    local rows = MySQL.query.await(([[
        SELECT m.channel, m.kind, m.text, m.id FROM hype_addictions_chat_messages m
        JOIN (SELECT channel, MAX(id) AS id FROM hype_addictions_chat_messages WHERE channel IN (%s) GROUP BY channel) l ON l.id = m.id]])
        :format(buildPlaceholders(#channels)), channels) or {}

    for _, row in ipairs(rows) do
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

local function buildChatState(source)
    if not loaded or not getChatSettings().enabled then return Success({ enabled = false }) end
    local serial, username = getAccount(source)
    if not serial then return Fail(locale("error_invalid_action")) end
    if not username then return Success({ enabled = true, account = false }) end

    local channels, views = {}, {}
    addRoomViews(serial, channels, views)
    addDmViews(serial, channels, views)

    local unreadTotal = 0
    if #channels > 0 then
        unreadTotal = applyUnreadCounts(serial, channels, views)
        applyLastMessages(serial, channels, views)
    end

    local list = {}
    for _, view in pairs(views) do list[#list + 1] = view end
    table.sort(list, function(a, b) return (a.lastId or 0) > (b.lastId or 0) end)

    return Success({ enabled = true, account = { username = username }, channels = list, unread = unreadTotal })
end

local function getChatState(source)
    local cached = stateCache[source]
    if cached and GetGameTimer() - cached.at < STATE_CACHE_MS then return cached.response end
    local response = buildChatState(source)
    stateCache[source] = { at = GetGameTimer(), response = response }
    return response
end

local function registerAccount(source, code, username)
    local serial, failure = guardChatAction(source)
    if not serial then return failure end
    if usernames[serial] then return Fail(locale("error_chat_registered")) end

    code = type(code) == "string" and TrimString(code):upper() or ""
    username = type(username) == "string" and TrimString(username) or ""

    local cfg = getChatSettings()
    if #username < cfg.usernameMin or #username > cfg.usernameMax or not username:match("^[%w_]+$") then
        return Fail(locale("error_chat_username", cfg.usernameMin, cfg.usernameMax))
    end
    if serialsByName[username:lower()] then return Fail(locale("error_chat_username_taken")) end

    local row = MySQL.single.await(
        "SELECT identifier, used_at IS NULL AND created_at > (NOW() - INTERVAL ? HOUR) AS usable FROM hype_addictions_chat_codes WHERE code = ?",
        { cfg.referral.codeHours, code })
    if not row or not ToBoolean(row.usable) then return Fail(locale("error_chat_code")) end
    if row.identifier ~= getIdentifier(source) then return Fail(locale("error_chat_code_owner")) end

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
        if room.fixedId then markReadUpToNow(serial, "room:" .. room.id) end
    end

    return Success({ username = username })
end

local function discoverRooms(source)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end

    local list = {}
    for _, room in pairs(rooms) do
        if not room.fixedId then
            list[#list + 1] = {
                id = room.id,
                name = room.name,
                members = countMembers(room),
                locked = room.password ~= nil,
                joined = isMember(room, serial),
            }
        end
    end
    table.sort(list, function(a, b) return a.members > b.members end)
    while #list > MAX_DISCOVER_ROOMS do table.remove(list) end

    return Success({ rooms = list })
end

local function createRoom(source, name, password)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end

    if not throttle(source, "room-create", 2000) then return Fail(locale("error_too_fast")) end

    name = type(name) == "string" and TrimString(name) or ""
    local length = getTextLength(name)
    if not length or length < 3 or length > 24 or name:find("%c") then return Fail(locale("error_chat_room_name")) end
    password = cleanPassword(password)

    local owned = 0
    for _, room in pairs(rooms) do
        if room.name:lower() == name:lower() then return Fail(locale("error_chat_room_taken")) end
        if room.owner == serial then owned = owned + 1 end
    end
    if owned >= getChatSettings().maxRoomsPerUser then return Fail(locale("error_chat_room_limit")) end

    local ok, id = pcall(MySQL.insert.await, "INSERT INTO hype_addictions_chat_rooms (name, owner_serial, password) VALUES (?, ?, ?)",
        { name, serial, password ~= "" and password or nil })
    if not ok or not id then return Fail(locale("error_chat_room_taken")) end

    MySQL.insert.await("INSERT IGNORE INTO hype_addictions_chat_members (room_id, serial) VALUES (?, ?)", { id, serial })
    rooms[id] = { id = id, name = name, owner = serial, password = password ~= "" and password or nil, members = { [serial] = true } }

    return Success({ channel = "room:" .. id, id = id, name = name })
end

local function joinRoom(source, id, password)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end

    local room = rooms[tonumber(id) or -1]
    if not room then return Fail(locale("error_chat_room_gone")) end
    if isMember(room, serial) then return Success({ channel = "room:" .. room.id }) end
    if not throttle(source, "room-join", 1000) then return Fail(locale("error_too_fast")) end
    if room.password and room.password ~= cleanPassword(password) then return Fail(locale("error_chat_room_password")) end

    MySQL.insert.await("INSERT IGNORE INTO hype_addictions_chat_members (room_id, serial) VALUES (?, ?)", { room.id, serial })
    room.members[serial] = true
    markReadUpToNow(serial, "room:" .. room.id)
    return Success({ channel = "room:" .. room.id })
end

local function leaveRoom(source, id)
    local serial, failure = guardChatAction(source, true)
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
end

local function kickFromRoom(source, id, username)
    local serial, failure = guardChatAction(source, true)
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
end

local function getRoomMembers(source, id)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end

    local room = rooms[tonumber(id) or -1]
    if not room or not isMember(room, serial) then return Fail(locale("error_chat_not_member")) end

    local list = {}
    if not room.fixedId then
        for member in pairs(room.members) do
            list[#list + 1] = { username = getUsername(member), owner = member == room.owner }
        end
        table.sort(list, function(a, b) return a.owner and not b.owner or (a.owner == b.owner and a.username < b.username) end)
    end

    return Success({ members = list, count = countMembers(room), owner = room.owner == serial, fixed = room.fixedId ~= nil })
end

local function getHistory(source, channel)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end

    local db, target, err = resolveChannel(serial, channel)
    if not db then return Fail(err) end

    local limit = math.min(100, getChatSettings().historyLimit)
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
        list[#list + 1] = buildMessageView(row, serial, status)
    end

    if #rows > 0 then
        markRead(serial, db, rows[#rows].id)
        if other then pushReceipt(db, serial, "read", rows[#rows].id) end
    end

    return Success({ messages = list })
end

local function readChannel(source, channel, id)
    local serial = getAccount(source)
    if not serial or not usernames[serial] or type(id) ~= "number" then return false end
    local db, target = resolveChannel(serial, channel)
    if not db then return true end

    -- Never past the newest message, or future messages would arrive already "read"
    local newest = tonumber(MySQL.scalar.await("SELECT MAX(id) FROM hype_addictions_chat_messages WHERE channel = ?", { db })) or 0
    id = math.min(math.floor(id), newest)
    if id <= 0 then return true end
    markRead(serial, db, id)
    if type(target) == "string" then pushReceipt(db, serial, "read", id) end
    return true
end

--- Returns kind, text, x and y of the message, or nil when the text is empty or too long
local function readMessagePayload(payload, coords)
    if payload.location == true then
        return "location", "location", math.floor(coords.x * 10) / 10, math.floor(coords.y * 10) / 10
    end

    local text = type(payload.text) == "string" and TrimString(payload.text) or ""
    local length = getTextLength(text)
    if text == "" or not length or length > MAX_TEXT then return nil end
    return "text", text, nil, nil
end

local function isReceiverOnline(receivers, target)
    for _, receiverSerial in pairs(receivers) do
        if receiverSerial == target then return true end
    end
    return false
end

local function sendMessage(source, channel, payload)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end
    if type(payload) ~= "table" then return Fail(locale("error_invalid_action")) end
    if not GetPhoneSim(source) then return Fail(locale("error_no_sim")) end

    local now = GetGameTimer()
    if now - (lastSend[source] or 0) < SEND_GAP_MS then return Fail(locale("error_too_fast")) end
    lastSend[source] = now

    local db, target, err = resolveChannel(serial, channel)
    if not db then return Fail(err) end

    local coords = GetEntityCoords(GetPlayerPed(source))
    local kind, text, x, y = readMessagePayload(payload, coords)
    if not kind then return Fail(locale("error_chat_text")) end

    local id = MySQL.insert.await("INSERT INTO hype_addictions_chat_messages (channel, sender_serial, kind, text, x, y) VALUES (?, ?, ?, ?, ?, ?)",
        { db, serial, kind, text, x, y })
    if not id then return Fail(locale("error_database")) end
    markRead(serial, db, id)

    local row = { id = id, sender_serial = serial, kind = kind, text = text, x = x, y = y, at = os.time() }
    local receivers = getRecipients(db, target)

    local status = "delivered"
    if type(target) == "string" then
        status = isReceiverOnline(receivers, target) and "delivered" or "sent"
        if status == "delivered" then markDelivered(target, db, id) end
    end

    for receiver, receiverSerial in pairs(receivers) do
        TriggerClientEvent("hype-addictions:client:chat-message", receiver, {
            channel = getViewChannel(db, receiverSerial),
            message = buildMessageView(row, receiverSerial, status),
        })
    end

    if RollPhoneTipOff(source, getChatSettings().vpnMessageRiskPercent) then
        TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", { x = coords.x, y = coords.y, z = coords.z })
        Debug("info", "HSChat message of player %s tipped off the police (no VPN)", source)
    end

    return Success({ id = id, status = status })
end

local function getListings(source)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end

    local rows = MySQL.query.await([[
        SELECT id, seller_serial, title, price, description, UNIX_TIMESTAMP(expires_at) - UNIX_TIMESTAMP(NOW()) AS seconds
        FROM hype_addictions_chat_listings WHERE expires_at > NOW() ORDER BY id DESC LIMIT 100]]) or {}

    local list = {}
    for _, row in ipairs(rows) do
        list[#list + 1] = {
            id = row.id,
            seller = getUsername(row.seller_serial),
            mine = row.seller_serial == serial,
            title = row.title,
            price = row.price,
            description = row.description,
            hours = math.max(1, math.ceil((tonumber(row.seconds) or 0) / 3600)),
        }
    end

    return Success({ listings = list, max = getChatSettings().maxListings })
end

local function isValidListing(title, price, description)
    local titleLength, descriptionLength = getTextLength(title), getTextLength(description)
    return title ~= "" and titleLength and titleLength <= 40 and descriptionLength and descriptionLength <= 200
        and price and price == math.floor(price) and price >= 1 and price <= 10000000
end

local function createListing(source, title, price, description)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end

    if not throttle(source, "listing-create", 2000) then return Fail(locale("error_too_fast")) end

    title = type(title) == "string" and TrimString(title) or ""
    description = type(description) == "string" and TrimString(description) or ""
    price = tonumber(price)
    if not isValidListing(title, price, description) then return Fail(locale("error_chat_listing")) end

    local cfg = getChatSettings()
    local active = MySQL.scalar.await("SELECT COUNT(*) FROM hype_addictions_chat_listings WHERE seller_serial = ? AND expires_at > NOW()", { serial })
    if (tonumber(active) or 0) >= cfg.maxListings then return Fail(locale("error_chat_listing_limit")) end

    local id = MySQL.insert.await([[INSERT INTO hype_addictions_chat_listings (seller_serial, title, price, description, expires_at)
        VALUES (?, ?, ?, ?, NOW() + INTERVAL ? MINUTE)]], { serial, title, math.tointeger(price), description, math.floor(cfg.listingHours * 60) })
    if not id then return Fail(locale("error_database")) end

    return Success({ id = id })
end

local function deleteListing(source, id)
    local serial, failure = guardChatAction(source, true)
    if not serial then return failure end

    local deleted = MySQL.update.await("DELETE FROM hype_addictions_chat_listings WHERE id = ? AND seller_serial = ?", { tonumber(id) or -1, serial })
    if deleted ~= 1 then return Fail(locale("error_invalid_action")) end
    return Success()
end

local function isNearNpc(source)
    local maxDistance = tonumber(GetSettings("general").interaction.maxDistance) or 4.0
    for _, location in ipairs(getChatSettings().referral.locations or {}) do
        if IsPlayerNearCoords(source, vec3(location.x, location.y, location.z), maxDistance) then return true end
    end
    return false
end

local function getCurrentCode(source)
    return MySQL.scalar.await(
        "SELECT code FROM hype_addictions_chat_codes WHERE identifier = ? AND used_at IS NULL AND created_at > (NOW() - INTERVAL ? HOUR) ORDER BY created_at DESC LIMIT 1",
        { getIdentifier(source), getChatSettings().referral.codeHours })
end

local function createCode(owner)
    for _ = 1, 10 do
        local picked = {}
        for index = 1, 5 do
            local at = math.random(#CODE_CHARS)
            picked[index] = CODE_CHARS:sub(at, at)
        end

        local code = "HS-" .. table.concat(picked)
        local ok, inserted = pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_chat_codes (code, identifier) VALUES (?, ?)", { code, owner })
        if ok and inserted == 1 then return code end
    end
end

--- Returns a failure response when the player can't talk to the referral NPC right now
local function guardNpc(source)
    local cfg = getChatSettings()
    if not loaded or not cfg.enabled or not cfg.referral.enabled then return Fail(DealerLine("npc_closed")) end
    if not isNearNpc(source) then return Fail(locale("error_too_far")) end
    if not getIdentifier(source) then return Fail(locale("error_invalid_action")) end
end

local function buildNpcOptions()
    return {
        { id = "buy", label = locale("npc_opt_buy", getChatSettings().referral.price) },
        { id = "code", label = locale("npc_opt_code") },
        { id = "about", label = locale("npc_opt_about") },
        { id = "contacts", label = locale("npc_opt_contacts") },
        { id = "leave", label = locale("npc_opt_leave") },
    }
end

local function buyReferralCode(source)
    if not throttle(source, "npc-buy", 2000) then return Fail(locale("error_too_fast")) end

    local existing = getCurrentCode(source)
    if existing then return Success({ text = DealerLine("npc_has_code", existing) }) end

    local referral = getChatSettings().referral
    if (tonumber(Framework.Server.GetPlayerMoney(source, referral.account)) or 0) < referral.price then
        return Success({ text = DealerLine("npc_no_money", referral.price) })
    end

    local code = createCode(getIdentifier(source))
    if not code then return Fail(locale("error_database")) end

    if referral.price > 0 and not Framework.Server.RemovePlayerMoney(source, referral.account, referral.price) then
        MySQL.update.await("DELETE FROM hype_addictions_chat_codes WHERE code = ?", { code })
        return Success({ text = DealerLine("npc_no_money", referral.price) })
    end

    Notify(source, locale("notify_chat_code", code), "success")
    return Success({ text = DealerLine("npc_code_bought", code), code = code })
end

local function talkToNpc(source)
    local failure = guardNpc(source)
    if failure then return failure end
    return Success({ name = locale("chat_npc_name"), text = DealerLine("npc_greet"), options = buildNpcOptions() })
end

local function chooseNpcOption(source, option)
    local failure = guardNpc(source)
    if failure then return failure end

    if option == "leave" then return Success({ text = DealerLine("npc_bye"), close = true }) end
    if option == "about" then return Success({ text = DealerLine("npc_about") }) end
    if option == "contacts" then return Success({ text = GetRexIntroductions(source) }) end

    if option == "code" then
        local code = getCurrentCode(source)
        return Success({ text = code and DealerLine("npc_code_again", code) or DealerLine("npc_code_none") })
    end

    if option ~= "buy" then return Fail(locale("error_invalid_action")) end
    return buyReferralCode(source)
end

local function cleanupChat()
    if not loaded then return end
    local cfg = getChatSettings()
    MySQL.update.await("DELETE FROM hype_addictions_chat_listings WHERE expires_at <= NOW()")
    MySQL.update.await("DELETE FROM hype_addictions_chat_codes WHERE used_at IS NULL AND created_at <= (NOW() - INTERVAL ? HOUR)",
        { cfg.referral.codeHours })

    local limit = cfg.historyLimit
    local full = MySQL.query.await("SELECT channel FROM hype_addictions_chat_messages GROUP BY channel HAVING COUNT(*) > ?", { limit })
    for _, row in ipairs(full or {}) do
        local cutoff = MySQL.scalar.await(
            ("SELECT id FROM hype_addictions_chat_messages WHERE channel = ? ORDER BY id DESC LIMIT 1 OFFSET %d"):format(limit - 1), { row.channel })
        if cutoff then
            MySQL.update.await("DELETE FROM hype_addictions_chat_messages WHERE channel = ? AND id < ?", { row.channel, cutoff })
        end
    end
end

local function runCleanupLoop()
    while true do
        Wait(CLEANUP_INTERVAL_MS)
        local ok, err = pcall(cleanupChat)
        if not ok then Debug("error", "HSChat cleanup failed: %s", tostring(err)) end
    end
end

local function registerChatCallback(name, handler)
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

---@return table moderation rooms, listings and account count for the admin panel
function GetChatModeration()
    local roomList = {}
    for _, room in pairs(rooms) do
        roomList[#roomList + 1] = {
            id = room.id,
            name = room.name,
            owner = room.owner and getUsername(room.owner) or false,
            members = countMembers(room),
            locked = room.password ~= nil,
            fixed = room.fixedId ~= nil,
        }
    end
    table.sort(roomList, function(a, b) return a.members > b.members end)

    local listings = {}
    local ok, rows = pcall(MySQL.query.await,
        "SELECT id, seller_serial, title, price FROM hype_addictions_chat_listings WHERE expires_at > NOW() ORDER BY id DESC LIMIT 200")
    for _, row in ipairs(ok and rows or {}) do
        listings[#listings + 1] = { id = row.id, title = row.title, price = row.price, seller = getUsername(row.seller_serial) }
    end

    return { rooms = roomList, listings = listings, accounts = TableSize(usernames) }
end

---@param kind "room" | "listing"
---@param id number
---@return boolean deleted
---@return string? name name of the deleted room or title of the deleted listing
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

local function onServerReady()
    if not loaded then loadChat() end
end

local function onSettingsChanged(section)
    if section == "chat" then syncFixedRooms() end
end

local function onPlayerDropped()
    lastSend[source], lastAction[source], stateCache[source] = nil, nil, nil
end

AddEventHandler("hype-addictions:server:ready", onServerReady)
AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)
AddEventHandler("playerDropped", onPlayerDropped)

registerChatCallback("chat-state", getChatState)
registerChatCallback("chat-register", registerAccount)
registerChatCallback("chat-discover", discoverRooms)
registerChatCallback("chat-room-create", createRoom)
registerChatCallback("chat-room-join", joinRoom)
registerChatCallback("chat-room-leave", leaveRoom)
registerChatCallback("chat-room-kick", kickFromRoom)
registerChatCallback("chat-room-members", getRoomMembers)
registerChatCallback("chat-history", getHistory)
registerChatCallback("chat-read", readChannel)
registerChatCallback("chat-send", sendMessage)
registerChatCallback("chat-listings", getListings)
registerChatCallback("chat-listing-create", createListing)
registerChatCallback("chat-listing-delete", deleteListing)
registerChatCallback("chat-npc-talk", talkToNpc)
registerChatCallback("chat-npc-option", chooseNpcOption)

CreateThread(runCleanupLoop)
