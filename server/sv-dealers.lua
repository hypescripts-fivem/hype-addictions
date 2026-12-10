local Negotiation <const> = require "shared.logic.negotiation"
local Purity <const> = require "shared.logic.purity"
local Parse <const> = require "shared.logic.parse"

local MEET_DISTANCE <const> = 5.0
local MAX_TEXT <const> = 120

local threads = {}
local blocks = {}
local hostile = {}
local lastSend = {}
local vpn = {}

local function characterKey(source)
    return exports['hype-core']:GetPlayerIdentifier(source) or ("source:" .. source)
end

local function simKey(source)
    local sim = GetPhoneSim(source)
    return sim and ("sim:" .. sim) or ("nosim:" .. characterKey(source))
end
Deals = {}
local nextDealId = 0

function DealerLine(key, ...)
    local variants = {}
    for index = 1, 9 do
        local name = ("%s_%d"):format(key, index)
        if locale(name) == name then break end
        variants[#variants + 1] = name
    end

    if #variants == 0 then return locale(key, ...) end
    return locale(variants[math.random(#variants)], ...)
end

local function settings()
    return GetSettings("dealers")
end

local function itemLabel(item)
    return locale("item_" .. item)
end

local function findProduct(dealer, item)
    for _, product in ipairs(dealer.products or {}) do
        if product.item == item then return product end
    end
end

local function phoneKey(source)
    return GetPhoneSerial(source) or ("nophone:" .. characterKey(source))
end

local function getThread(source, dealerId, key)
    key = key or phoneKey(source)
    threads[key] = threads[key] or {}

    if not threads[key][dealerId] then
        local thread = { messages = {}, unread = 0 }
        threads[key][dealerId] = thread

        if not key:find("^nophone:") then
            local ok, rows = pcall(MySQL.query.await,
                "SELECT sender, text, is_read, UNIX_TIMESTAMP(created_at) AS at FROM (SELECT id, sender, text, is_read, created_at FROM hype_addictions_phone_messages WHERE serial = ? AND dealer = ? ORDER BY id DESC LIMIT 30) recent ORDER BY id ASC",
                { key, dealerId })

            for _, row in ipairs(ok and rows or {}) do
                thread.messages[#thread.messages + 1] = { from = row.sender == "me" and "me" or "them", text = row.text, at = math.floor(tonumber(row.at) or 0) }
                if row.sender == "them" and not ToBoolean(row.is_read) then thread.unread = thread.unread + 1 end
            end
        end
    end

    return threads[key][dealerId]
end

local function active(map, source, dealerId)
    local key = map == blocks and simKey(source) or characterKey(source)
    local untilTime = map[key] and map[key][dealerId]
    return untilTime ~= nil and untilTime > os.time()
end

local function setUntil(map, source, dealerId, minutes)
    local key = map == blocks and simKey(source) or characterKey(source)
    map[key] = map[key] or {}
    map[key][dealerId] = os.time() + math.floor(minutes * 60)
end

local function isOpen(dealer)
    local hours = dealer.hours
    if type(hours) ~= "table" then return true end

    local time = exports['hype-core']:GetGameTime()
    if not time then return true end

    local hour = time.hour
    if hours.from == hours.to then return true end
    if hours.from <= hours.to then return hour >= hours.from and hour < hours.to end
    return hour >= hours.from or hour < hours.to
end

local readyReplies

local function addMessage(source, dealerId, from, text, key)
    key = key or phoneKey(source)
    local thread = getThread(source, dealerId, key)
    thread.messages[#thread.messages + 1] = { from = from, text = text, at = os.time() }
    while #thread.messages > 30 do table.remove(thread.messages, 1) end

    if not key:find("^nophone:") then
        -- Awaited so the row exists before the client sees the message and can mark it read
        pcall(MySQL.insert.await, "INSERT INTO hype_addictions_phone_messages (serial, dealer, sender, text, is_read) VALUES (?, ?, ?, ?, ?)",
            { key, dealerId, from, text:sub(1, 255), from == "me" and 1 or 0 })
    end

    if from == "them" and GetPhoneSerial(source) ~= key then
        thread.unread = thread.unread + 1
        Notify(source, locale("notify_phone_message", (settings().list[dealerId] or {}).name or dealerId), "inform")
        return
    end

    if from == "them" then
        thread.unread = thread.unread + 1
        local dealer = settings().list[dealerId]
        TriggerClientEvent("hype-addictions:client:phone-message", source, {
            dealer = dealerId,
            name = dealer and dealer.name or dealerId,
            from = "them",
            text = text,
            replies = readyReplies(source, dealerId, key),
        })
    end
end

local function reply(source, dealerId, text)
    if not text then return end
    local key = phoneKey(source)

    local delay = settings().replyDelay or { 3, 8 }
    local low, high = tonumber(delay[1]) or 3, tonumber(delay[2]) or 8
    local seconds = low + math.random() * math.max(0, high - low)

    local readAt = math.max(0.8, seconds * 0.35)
    local typingAt = readAt + 0.6
    local answerAt = math.max(seconds, typingAt + math.max(1.5, math.min(6.0, #text / 25)))

    local function tell(status)
        if GetPlayerName(source) and GetPhoneSerial(source) == key then
            TriggerClientEvent("hype-addictions:client:phone-dealer-status", source, { dealer = dealerId, status = status })
        end
    end

    SetTimeout(math.floor(readAt * 1000), function() tell("read") end)
    SetTimeout(math.floor(typingAt * 1000), function() tell("typing") end)
    SetTimeout(math.floor(answerAt * 1000), function()
        if GetPlayerName(source) then addMessage(source, dealerId, "them", text, key) end
    end)
end

local function menuText(dealer)
    local parts = {}
    for _, product in ipairs(dealer.products or {}) do
        parts[#parts + 1] = ("%s $%d"):format(itemLabel(product.item), product.basePrice)
    end
    return table.concat(parts, ", ")
end

local function endDeal(source, reason)
    local deal = Deals[source]
    if not deal then return end

    Deals[source] = nil
    TriggerClientEvent("hype-addictions:client:deal-end", source, deal.id, reason)
    Debug("info", "deal %s of player %s ended: %s", deal.id, source, reason)
end

local function deletePed(deal)
    for _, netId in ipairs(deal.crewNetIds or {}) do
        local guard = NetworkGetEntityFromNetworkId(netId)
        if guard ~= 0 and DoesEntityExist(guard) then DeleteEntity(guard) end
    end

    if not deal.netId then return end
    local entity = NetworkGetEntityFromNetworkId(deal.netId)
    if entity ~= 0 and DoesEntityExist(entity) then DeleteEntity(entity) end
end

local function createDeal(source, dealerId, dealer, thread, total)
    local points = dealer.meetPoints or {}
    if #points == 0 then return DealerLine("dealer_confused") end

    nextDealId = nextDealId + 1
    local order = thread.order
    local haggle = lib.table.deepclone(thread.haggle)
    haggle.ask = math.floor(total / order.amount)
    haggle.patience = dealer.patience
    haggle.agreed = total

    local deal = {
        id = nextDealId,
        dealer = dealerId,
        dealerCopy = lib.table.deepclone(dealer),
        item = order.item,
        amount = order.amount,
        total = total,
        point = lib.table.deepclone(points[math.random(#points)]),
        expires = os.time() + math.floor((tonumber(settings().meetMinutes) or 10) * 60),
        haggle = haggle,
        payment = lib.table.deepclone(settings().payment or { type = "account", name = "cash" }),
        buyerName = GetPhoneProfile(source).name,
        phoneKey = phoneKey(source),
        crewNetIds = {},
        purity = Purity.roll(dealer.purity, math.random),
        state = "waiting",
    }

    Deals[source] = deal
    thread.order, thread.haggle = nil, nil

    if PhoneTipOff(source, settings().vpnRiskPercent) then
        deal.tipped = true
        TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", deal.point)
        Debug("info", "deal %s of player %s tipped off the police (no VPN)", deal.id, source)
    end

    TriggerClientEvent("hype-addictions:client:deal-start", source, {
        id = deal.id,
        name = dealer.name,
        ped = dealer.ped,
        weapon = dealer.weapon,
        crew = dealer.crew and dealer.crew.count > 0 and dealer.crew or nil,
        point = deal.point,
        seconds = deal.expires - os.time(),
    })

    return DealerLine("dealer_accept_meet", order.amount, itemLabel(order.item), total)
end

local function respond(source, dealerId, input)
    local dealer = settings().list[dealerId]
    if not dealer then return DealerLine("dealer_gone") end
    if active(hostile, source, dealerId) then return DealerLine("dealer_hostile") end
    if active(blocks, source, dealerId) then return nil end
    if not isOpen(dealer) then return DealerLine("dealer_closed") end

    if Deals[source] then
        if input.kind == "cancel" and Deals[source].dealer == dealerId then
            endDeal(source, "cancelled")
            return DealerLine("dealer_bye")
        end
        return DealerLine("dealer_busy")
    end

    local thread = getThread(source, dealerId)
    local maxAmount = tonumber(settings().maxAmount) or 20

    if input.kind == "text" then
        if input.item then
            input.kind = "order"
        elseif input.price and thread.order then
            input.kind = "offer"
        else
            return DealerLine("dealer_confused")
        end
    end

    if input.kind == "ask_menu" then
        return DealerLine("dealer_menu", menuText(dealer))
    end

    if input.kind == "order" then
        local product = input.item and findProduct(dealer, input.item)
        if not product then return DealerLine("dealer_dont_have") end
        if not input.amount then return DealerLine("dealer_how_many", itemLabel(product.item)) end
        if input.amount < 1 or input.amount > maxAmount then return DealerLine("dealer_too_many", maxAmount) end

        -- Re-ordering the same item keeps the running haggle, so patience and the hidden minimum can't be re-rolled
        local sameItem = thread.order and thread.order.item == product.item and thread.haggle
        thread.order = { item = product.item, amount = input.amount }
        if not sameItem then thread.haggle = Negotiation.open(product, math.random(), dealer.patience) end

        if input.price then
            input.kind = "offer"
        else
            return DealerLine("dealer_quote", input.amount, itemLabel(product.item), thread.haggle.ask * input.amount)
        end
    end

    if input.kind == "offer" then
        if not thread.order or not thread.haggle then return DealerLine("dealer_what_order") end
        if not input.price then return DealerLine("dealer_confused") end

        local result
        thread.haggle, result = Negotiation.offer(thread.haggle, thread.order.amount, input.price)

        if result == "accept" then return createDeal(source, dealerId, dealer, thread, input.price) end
        if result == "counter" then return DealerLine("dealer_counter", thread.haggle.counterTotal) end
        if result == "insult" then return DealerLine("dealer_insult") end

        setUntil(blocks, source, dealerId, tonumber(settings().blockMinutes) or 30)
        thread.order, thread.haggle = nil, nil
        return DealerLine("dealer_block")
    end

    if input.kind == "accept" then
        if not thread.order or not thread.haggle then return DealerLine("dealer_what_order") end
        Negotiation.acceptAsk(thread.haggle, thread.order.amount)
        return createDeal(source, dealerId, dealer, thread, thread.haggle.agreed)
    end

    if input.kind == "cancel" then
        thread.order, thread.haggle = nil, nil
        return DealerLine("dealer_bye")
    end

    return DealerLine("dealer_confused")
end

function readyReplies(source, dealerId, key)
    local dealer = settings().list[dealerId]
    if not dealer then return {} end

    local thread = getThread(source, dealerId, key)
    local list = { { id = "ask_menu", text = locale("reply_ask_menu") } }

    for _, product in ipairs(dealer.products or {}) do
        list[#list + 1] = { id = "order", text = locale("reply_order", itemLabel(product.item)), slot = "amount", item = product.item }
    end

    if thread.order then
        list[#list + 1] = { id = "offer", text = locale("reply_offer"), slot = "price" }
        list[#list + 1] = { id = "accept", text = locale("reply_accept") }
    end

    list[#list + 1] = { id = "cancel", text = locale("reply_cancel") }
    return list
end

local function int(value, min, max)
    value = tonumber(value)
    if not value or value ~= math.floor(value) or value < min or value > max then return nil end
    return math.tointeger(value)
end

local ratings = {}
local canRate = {}

AddEventHandler("hype-addictions:server:ready", function()
    local ok, rows = pcall(MySQL.query.await,
        "SELECT dealer, SUM(stars) AS total, COUNT(*) AS count FROM hype_addictions_dealer_ratings GROUP BY dealer")
    if not ok then return Debug("error", "hype_addictions_dealer_ratings is missing: run INSTALL/install.sql") end
    for _, row in ipairs(rows or {}) do
        ratings[row.dealer] = { sum = tonumber(row.total) or 0, count = tonumber(row.count) or 0 }
    end
end)

local function ratingOf(id, dealer)
    local entry = ratings[id] or { sum = 0, count = 0 }
    local start = tonumber(dealer.startRating) or 3
    local score = (start * 3 + entry.sum) / (3 + entry.count)
    return { score = math.floor(score * 10 + 0.5) / 10, votes = entry.count }
end

lib.callback.register("hype-addictions:server:phone-rate", function(source, dealerId, stars)
    if not IsPhoneUnlocked(source) then return Fail(locale("error_phone_locked")) end
    local dealer = type(dealerId) == "string" and settings().list[dealerId]
    stars = tonumber(stars)
    if not dealer or not stars or stars ~= math.floor(stars) or stars < 1 or stars > 5 then return Fail(locale("error_invalid_action")) end

    local rater = characterKey(source)
    if not (canRate[rater] and canRate[rater][dealerId]) then return Fail(locale("error_rate")) end
    canRate[rater][dealerId] = nil

    local previous = MySQL.scalar.await("SELECT stars FROM hype_addictions_dealer_ratings WHERE identifier = ? AND dealer = ?", { rater, dealerId })
    local ok = pcall(MySQL.update.await, [[INSERT INTO hype_addictions_dealer_ratings (identifier, dealer, stars) VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE stars = VALUES(stars)]], { rater, dealerId, stars })
    if not ok then return Fail(locale("error_database")) end

    local entry = ratings[dealerId] or { sum = 0, count = 0 }
    if previous then
        entry.sum = entry.sum - (tonumber(previous) or 0) + stars
    else
        entry.sum, entry.count = entry.sum + stars, entry.count + 1
    end
    ratings[dealerId] = entry

    return Success({ rating = ratingOf(dealerId, dealer) })
end)

function DealerContactInfo(source, id)
    local dealer = settings().list[id]
    if not dealer then return { unread = 0, last = "", canRate = false, blocked = false } end

    local thread = GetPhoneSerial(source) and getThread(source, id) or nil
    local last = thread and thread.messages[#thread.messages]
    return {
        unread = thread and thread.unread or 0,
        last = last and last.text or "",
        lastAt = last and last.at or nil,
        rating = ratingOf(id, dealer),
        canRate = (canRate[characterKey(source)] or {})[id] == true,
        blocked = active(blocks, source, id) or active(hostile, source, id),
    }
end

lib.callback.register("hype-addictions:server:phone-contacts", function(source)
    return BuildPhoneContacts(source)
end)

local vpnUntil = {}

local function vpnSeconds(source)
    local serial = GetPhoneSerial(source)
    if not serial then return 0 end

    if vpnUntil[serial] == nil then
        local ok, value = pcall(MySQL.scalar.await, "SELECT UNIX_TIMESTAMP(expires_at) FROM hype_addictions_vpn WHERE serial = ?", { serial })
        vpnUntil[serial] = ok and tonumber(value) and math.floor(tonumber(value)) or 0
    end

    return math.max(0, vpnUntil[serial] - os.time())
end

function IsVpnOn(source)
    return vpn[source] == true and vpnSeconds(source) > 0
end

local function vpnState(source)
    local phone = settings().phone
    local seconds = vpnSeconds(source)
    if seconds <= 0 then vpn[source] = nil end
    return { on = vpn[source] == true, seconds = seconds, price = tonumber(phone.vpnPrice) or 250, hours = tonumber(phone.vpnHours) or 24 }
end

lib.callback.register("hype-addictions:server:phone-vpn-state", function(source)
    return vpnState(source)
end)

lib.callback.register("hype-addictions:server:phone-vpn", function(source, on)
    if not IsPhoneUnlocked(source) then return Fail(locale("error_phone_locked")) end
    if on == true and vpnSeconds(source) <= 0 then return Fail(locale("error_vpn_expired")) end
    vpn[source] = on == true or nil
    return Success(vpnState(source))
end)

local lastCall = {}

local function digits(number)
    return type(number) == "string" and number:gsub("%D", ""):sub(1, 15) or ""
end

local function dealerByNumber(number)
    if number == "" then return nil end
    for id, dealer in pairs(settings().list or {}) do
        if digits(dealer.number) == number then return id end
    end
end

function IsDealerNumber(number)
    return dealerByNumber(digits(number)) ~= nil
end

function LogCall(serial, number, dealerId, outcome, duration)
    if not serial then return end
    CreateThread(function()
        local ok = pcall(MySQL.insert.await, "INSERT INTO hype_addictions_phone_calls (serial, number, dealer, outcome, duration) VALUES (?, ?, ?, ?, ?)",
            { serial, tostring(number or ""):sub(1, 16), dealerId, outcome, duration })
        if not ok then return end

        local cutoff = MySQL.scalar.await("SELECT id FROM hype_addictions_phone_calls WHERE serial = ? ORDER BY id DESC LIMIT 1 OFFSET 49", { serial })
        if cutoff then MySQL.update("DELETE FROM hype_addictions_phone_calls WHERE serial = ? AND id < ?", { serial, cutoff }) end
    end)
end

lib.callback.register("hype-addictions:server:phone-call", function(source, target)
    if type(target) ~= "table" or not IsPhoneOpenServer(source) then return Fail(locale("error_invalid_action")) end
    if not IsPhoneUnlocked(source) then return Fail(locale("error_phone_locked")) end
    if not GetPhoneSim(source) then return Fail(locale("error_no_sim")) end

    local dealerId = type(target.dealer) == "string" and settings().list[target.dealer] and target.dealer or nil
    local typed = digits(target.number)
    if not dealerId then
        if typed == "" then return Fail(locale("error_invalid_action")) end
        dealerId = dealerByNumber(typed)
    end

    local now = GetGameTimer()
    if now - (lastCall[source] or -60000) < 8000 then return Fail(locale("error_too_fast")) end
    lastCall[source] = now

    local serial = GetPhoneSerial(source)

    if not dealerId then
        local response = StartPlayerCall(source, typed, target.number:sub(1, 16))
        if response.success and PhoneTipOff(source, settings().vpnMessageRiskPercent) then
            local coords = GetEntityCoords(GetPlayerPed(source))
            TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", { x = coords.x, y = coords.y, z = coords.z })
        end
        return response
    end

    local dealer = settings().list[dealerId]
    local seconds = math.random(5, 8)
    local key = phoneKey(source)
    LogCall(serial, dealer.number or "", dealerId, "no_answer")

    if not active(blocks, source, dealerId) then
        SetTimeout(math.floor((seconds + 1.5) * 1000), function()
            if GetPlayerName(source) then addMessage(source, dealerId, "them", DealerLine("dealer_call_reply"), key) end
        end)
    end

    if PhoneTipOff(source, settings().vpnMessageRiskPercent) then
        local coords = GetEntityCoords(GetPlayerPed(source))
        TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", { x = coords.x, y = coords.y, z = coords.z })
    end

    return Success({ seconds = seconds, dealer = dealerId })
end)

lib.callback.register("hype-addictions:server:phone-recents", function(source)
    local serial = GetPhoneSerial(source)
    if not serial then return Success({ calls = {} }) end

    local ok, rows = pcall(MySQL.query.await,
        "SELECT id, number, dealer, outcome, duration, UNIX_TIMESTAMP(created_at) AS at FROM hype_addictions_phone_calls WHERE serial = ? ORDER BY id DESC LIMIT 30", { serial })

    local list = {}
    for _, row in ipairs(ok and rows or {}) do
        local dealer = row.dealer and settings().list[row.dealer]
        list[#list + 1] = {
            id = row.id,
            number = row.number,
            dealer = dealer and row.dealer or nil,
            name = dealer and dealer.name or nil,
            outcome = row.outcome,
            duration = tonumber(row.duration),
            at = tonumber(row.at) or os.time(),
        }
    end
    return Success({ calls = list })
end)

lib.callback.register("hype-addictions:server:phone-vpn-buy", function(source)
    local serial = GetPhoneSerial(source)
    if not serial or not IsPhoneOpenServer(source) then return Fail(locale("error_invalid_action")) end

    local phone = settings().phone
    local price = tonumber(phone.vpnPrice) or 250
    local account = phone.vpnAccount or "bank"
    local core = exports['hype-core']

    if (tonumber(core:GetPlayerMoney(source, account)) or 0) < price then return Fail(locale("error_no_money")) end
    if price > 0 and not core:RemovePlayerMoney(source, account, price) then return Fail(locale("error_no_money")) end

    local untilTime = math.max(os.time(), os.time() + vpnSeconds(source)) + math.floor((tonumber(phone.vpnHours) or 24) * 3600)
    local ok = pcall(MySQL.update.await,
        "INSERT INTO hype_addictions_vpn (serial, expires_at) VALUES (?, FROM_UNIXTIME(?)) ON DUPLICATE KEY UPDATE expires_at = FROM_UNIXTIME(?)",
        { serial, untilTime, untilTime })
    if not ok then
        if price > 0 then core:AddPlayerMoney(source, account, price) end
        return Fail(locale("error_database"))
    end

    vpnUntil[serial] = untilTime
    vpn[source] = true
    Notify(source, locale("notify_vpn_bought", math.floor((tonumber(phone.vpnHours) or 24))), "success")
    return Success(vpnState(source))
end)

CreateThread(function()
    while true do
        Wait(30000)
        for source in pairs(vpn) do
            if vpnSeconds(source) <= 0 then
                vpn[source] = nil
                TriggerClientEvent("hype-addictions:client:phone-vpn", source, vpnState(source))
                Notify(source, locale("notify_vpn_expired"), "error")
            end
        end
    end
end)

lib.callback.register("hype-addictions:server:phone-wallet", function(source)
    if not IsPhoneUnlocked(source) then return {} end
    local core = exports['hype-core']
    local list = {}

    local function add(id, account)
        local ok, amount = pcall(core.GetPlayerMoney, core, source, account)
        if ok and tonumber(amount) then list[#list + 1] = { id = id, amount = math.floor(tonumber(amount)) } end
    end

    add("cash", "cash")
    add("bank", "bank")

    local payment = settings().payment or {}
    if payment.type == "account" and payment.name ~= "cash" and payment.name ~= "bank" and payment.name ~= "money" then
        add(payment.name, payment.name)
    end

    return list
end)

lib.callback.register("hype-addictions:server:phone-thread", function(source, dealerId)
    if type(dealerId) ~= "string" then return { messages = {}, replies = {} } end
    if not GetPhoneSerial(source) then return { messages = {}, replies = {} } end
    if dealerId:find("^sms:") then return SmsThread(source, dealerId) end
    if not PhoneKnowsDealer(source, dealerId) then return { messages = {}, replies = {} } end

    local thread = getThread(source, dealerId)
    thread.unread = 0
    MySQL.update("UPDATE hype_addictions_phone_messages SET is_read = 1 WHERE serial = ? AND dealer = ? AND is_read = 0",
        { phoneKey(source), dealerId })

    local blocked = active(blocks, source, dealerId)

    if not GetPhoneSim(source) then return { messages = thread.messages, replies = {}, blocked = blocked } end
    return { messages = thread.messages, replies = readyReplies(source, dealerId), blocked = blocked }
end)

-- Messages that arrive while the thread is already open are read on screen, so the client reports them here
lib.callback.register("hype-addictions:server:phone-mark-read", function(source, dealerId)
    if type(dealerId) ~= "string" or not GetPhoneSerial(source) or not IsPhoneOpenServer(source) then return false end
    if dealerId:find("^sms:") then return MarkSmsRead(source, dealerId) end
    if not PhoneKnowsDealer(source, dealerId) then return false end

    getThread(source, dealerId).unread = 0
    MySQL.update("UPDATE hype_addictions_phone_messages SET is_read = 1 WHERE serial = ? AND dealer = ? AND is_read = 0",
        { phoneKey(source), dealerId })
    return true
end)

lib.callback.register("hype-addictions:server:phone-send", function(source, dealerId, payload)
    if type(dealerId) ~= "string" or type(payload) ~= "table" then return Fail(locale("error_invalid_action")) end
    if dealerId:find("^sms:") then return SendSms(source, dealerId, payload.text) end
    if not PhoneKnowsDealer(source, dealerId) then return Fail(locale("error_invalid_action")) end
    if not IsPhoneOpenServer(source) then return Fail(locale("error_invalid_action")) end
    if not GetPhoneSim(source) then return Fail(locale("error_no_sim")) end

    local now = GetGameTimer()
    if now - (lastSend[source] or 0) < 500 then return Fail(locale("error_too_fast")) end
    lastSend[source] = now

    local maxAmount = tonumber(settings().maxAmount) or 20
    local input, shown

    if type(payload.reply) == "string" then
        local reply = payload.reply
        if reply == "order" then
            local amount = int(payload.amount, 1, maxAmount)
            if not amount or type(payload.item) ~= "string" then return Fail(locale("error_invalid_action")) end
            input = { kind = "order", item = payload.item, amount = amount }
            shown = locale("reply_order", itemLabel(payload.item)):gsub("___", tostring(amount))
        elseif reply == "offer" then
            local price = int(payload.price, 1, 10000000)
            if not price then return Fail(locale("error_invalid_action")) end
            input = { kind = "offer", price = price }
            shown = locale("reply_offer"):gsub("___", tostring(price))
        elseif reply == "ask_menu" or reply == "accept" or reply == "cancel" then
            input = { kind = reply }
            shown = locale("reply_" .. reply)
        else
            return Fail(locale("error_invalid_action"))
        end
    elseif type(payload.text) == "string" then
        local text = TrimString(payload.text):sub(1, MAX_TEXT)
        if text == "" then return Fail(locale("error_invalid_action")) end

        local dealer = settings().list[dealerId]
        local parsed = Parse.parse(text, dealer and dealer.products or {})
        input = {
            kind = "text",
            item = parsed.item,
            amount = parsed.amount and int(parsed.amount, 0, 1000000),
            price = parsed.price and int(parsed.price, 1, 10000000),
        }
        shown = text
    else
        return Fail(locale("error_invalid_action"))
    end

    addMessage(source, dealerId, "me", shown)

    if PhoneTipOff(source, settings().vpnMessageRiskPercent) then
        local coords = GetEntityCoords(GetPlayerPed(source))
        TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", { x = coords.x, y = coords.y, z = coords.z })
        Debug("info", "message of player %s tipped off the police (no VPN)", source)
    end

    local blocked = active(blocks, source, dealerId)
    reply(source, dealerId, respond(source, dealerId, input))

    local doc = (settings().unlocks or {}).doc or {}
    local tier = tonumber(doc.withdrawalTier) or 0
    if not blocked and tier > 0 and dealerId ~= doc.dealer and WorstWithdrawalTier(source) >= tier then
        local docDealer = ClaimDocHint(source, "withdrawal")
        if docDealer then
            local key = phoneKey(source)
            local delay = settings().replyDelay or { 3, 8 }
            SetTimeout(math.floor(((tonumber(delay[2]) or 8) + 6) * 1000), function()
                if GetPlayerName(source) then
                    addMessage(source, dealerId, "them", DealerLine("dealer_doc_withdrawal", docDealer.name, docDealer.number), key)
                end
            end)
        end
    end

    return Success({ status = blocked and "sent" or "delivered" })
end)

local function ownDeal(source, id)
    local deal = Deals[source]
    if deal and deal.id == id then return deal end
end

local function isNear(source, deal)
    local point = deal.point
    return exports['hype-core']:IsPlayerNearCoords(source, vec3(point.x, point.y, point.z), MEET_DISTANCE)
end

local function goHostile(source, deal, reason)
    setUntil(hostile, source, deal.dealer, tonumber(settings().hostileMinutes) or 60)
    endDeal(source, reason)
end

lib.callback.register("hype-addictions:server:deal-ped", function(source, id, netId)
    local deal = ownDeal(source, id)
    if not deal or deal.netId or type(netId) ~= "number" then return false end

    local entity = NetworkGetEntityFromNetworkId(netId)
    if entity == 0 or not DoesEntityExist(entity) or GetEntityType(entity) ~= 1 then return false end
    if GetEntityModel(entity) ~= joaat(deal.dealerCopy.ped) then return false end
    if NetworkGetEntityOwner(entity) ~= source then return false end

    local point = deal.point
    if #(GetEntityCoords(entity) - vec3(point.x, point.y, point.z)) > 15.0 then return false end

    deal.netId = netId
    return true
end)

lib.callback.register("hype-addictions:server:deal-crew", function(source, id, netId)
    local deal = ownDeal(source, id)
    local crew = deal and deal.dealerCopy.crew
    if not crew or type(netId) ~= "number" or #deal.crewNetIds >= crew.count then return false end

    local entity = NetworkGetEntityFromNetworkId(netId)
    if entity == 0 or not DoesEntityExist(entity) or GetEntityType(entity) ~= 1 then return false end
    if GetEntityModel(entity) ~= joaat(crew.ped) or NetworkGetEntityOwner(entity) ~= source then return false end

    local point = deal.point
    if #(GetEntityCoords(entity) - vec3(point.x, point.y, point.z)) > 15.0 then return false end

    for _, known in ipairs(deal.crewNetIds) do
        if known == netId then return true end
    end
    deal.crewNetIds[#deal.crewNetIds + 1] = netId
    return true
end)

local function dealerDown(deal)
    if not deal.netId then return false end
    local entity = NetworkGetEntityFromNetworkId(deal.netId)
    return entity == 0 or not DoesEntityExist(entity) or GetEntityHealth(entity) <= 0
end

local function meetDeal(source, id)
    local deal = ownDeal(source, id)
    if not deal then return nil, Fail(locale("error_deal_gone")) end

    if GetEntityHealth(GetPlayerPed(source)) <= 0 then return nil, Fail(locale("error_deal_gone")) end

    if dealerDown(deal) then
        goHostile(source, deal, "killed")
        return nil, Fail(locale("error_deal_gone"))
    end

    if not isNear(source, deal) then return nil, Fail(locale("error_too_far")) end
    return deal
end

lib.callback.register("hype-addictions:server:deal-talk", function(source, id)
    local deal, failure = meetDeal(source, id)
    if not deal then return failure end

    deal.state = "met"
    return Success({
        name = deal.dealerCopy.name,
        text = (deal.buyerName and (deal.buyerName .. ", ") or "") .. DealerLine("meet_greet", deal.amount, itemLabel(deal.item), deal.total),
        total = deal.total,
    })
end)

local function payDealNow(source, deal)
    local core = exports['hype-core']
    local payment = deal.payment

    if payment.type == "item" then
        if not core:HasItem(source, payment.name, deal.total) then return Fail(DealerLine("meet_no_money")) end
    elseif (tonumber(core:GetPlayerMoney(source, payment.name)) or 0) < deal.total then
        return Fail(DealerLine("meet_no_money"))
    end

    if not core:CanCarryItem(source, deal.item, deal.amount) then return Fail(locale("notify_cant_carry")) end

    local paid
    if payment.type == "item" then
        paid = core:RemoveItem(source, payment.name, deal.total)
    else
        paid = core:RemovePlayerMoney(source, payment.name, deal.total)
    end
    if not paid then return Fail(DealerLine("meet_no_money")) end

    local metadata = deal.purity and PurityMetadata(deal.purity) or nil
    if not core:AddItem(source, deal.item, deal.amount, metadata) then
        if payment.type == "item" then
            core:AddItem(source, payment.name, deal.total)
        else
            core:AddPlayerMoney(source, payment.name, deal.total)
        end
        return Fail(locale("notify_cant_carry"))
    end

    if deal.purity then
        Notify(source, locale("notify_bought_purity", deal.amount, itemLabel(deal.item), deal.total,
            locale("purity_" .. Purity.tier(deal.purity)), deal.purity), "success")
    else
        Notify(source, locale("notify_bought", deal.amount, itemLabel(deal.item), deal.total), "success")
    end

    local rater = characterKey(source)
    canRate[rater] = canRate[rater] or {}
    canRate[rater][deal.dealer] = true

    AddProgress(source, "deals", 1)
    local withDealer = AddProgress(source, "deals_" .. deal.dealer, 1)
    local doc = (settings().unlocks or {}).doc or {}
    local needed = tonumber(doc.fromDealerDeals) or 0
    if doc.fromDealer == deal.dealer and needed > 0 and withDealer >= needed then
        local docDealer = ClaimDocHint(source, "dealer")
        if docDealer then
            local dealerId, key = deal.dealer, deal.phoneKey
            SetTimeout(20000, function()
                if GetPlayerName(source) then
                    addMessage(source, dealerId, "them", DealerLine("dealer_doc_referral", docDealer.name, docDealer.number), key)
                end
            end)
        end
    end

    endDeal(source, "paid")

    return Success({ result = "paid", text = DealerLine("meet_paid") })
end

local function payDeal(source, deal)
    -- Exports and progress saves can yield; a second pay call must not run while this one is in flight
    if deal.paying then return Fail(locale("error_deal_gone")) end
    deal.paying = true
    local ok, response = pcall(payDealNow, source, deal)
    deal.paying = nil
    if not ok then error(response, 0) end
    return response
end

lib.callback.register("hype-addictions:server:deal-pay", function(source, id)
    local deal, failure = meetDeal(source, id)
    if not deal then return failure end
    return payDeal(source, deal)
end)

lib.callback.register("hype-addictions:server:deal-offer", function(source, id, total)
    local deal, failure = meetDeal(source, id)
    if not deal then return failure end

    if deal.locked then return Fail(locale("error_offer_locked")) end

    total = int(total, 1, 10000000)
    if not total then return Fail(locale("error_invalid_action")) end

    local result
    deal.haggle, result = Negotiation.offer(deal.haggle, deal.amount, total)

    if result == "accept" then
        deal.total = total
        deal.locked = true
        return payDeal(source, deal)
    end

    if result == "counter" then
        deal.total = deal.haggle.counterTotal
        return Success({ result = "counter", text = DealerLine("meet_counter", deal.total), total = deal.total })
    end

    -- An insult costs patience but the gun only comes out once it is gone
    if result == "insult" then
        return Success({ result = "counter", text = DealerLine("dealer_insult"), total = deal.total })
    end

    local text = DealerLine("meet_hostile")
    goHostile(source, deal, "hostile")
    return Success({ result = "hostile", text = text })
end)

local ASK_LINES <const> = {
    offer = "meet_offer_prompt",
    goods = "meet_goods",
    talk = "meet_talk",
    leave = "meet_bye",
}

lib.callback.register("hype-addictions:server:deal-ask", function(source, id, topic)
    local deal, failure = meetDeal(source, id)
    if not deal then return failure end

    if topic == "safe" then
        return Success({ text = DealerLine(deal.tipped and "meet_safe_hot" or "meet_safe_clean"), tense = deal.tipped == true })
    end

    if topic == "offer" and deal.locked then return Fail(locale("error_offer_locked")) end

    local line = ASK_LINES[topic]
    if not line then return Fail(locale("error_invalid_action")) end
    return Success({ text = DealerLine(line) })
end)

lib.callback.register("hype-addictions:server:deal-cancel", function(source, id)
    if not ownDeal(source, id) then return false end
    endDeal(source, "cancelled")
    return true
end)

lib.callback.register("hype-addictions:server:deal-provoke", function(source, id, reason)
    local deal = ownDeal(source, id)
    if not deal then return false end

    if reason == "aimed" then
        goHostile(source, deal, "hostile")
        return true
    end

    if reason == "killed" then
        local entity = deal.netId and NetworkGetEntityFromNetworkId(deal.netId) or 0
        if entity ~= 0 and DoesEntityExist(entity) and GetEntityHealth(entity) > 0 then return false end
        goHostile(source, deal, "killed")
        return true
    end

    return false
end)

CreateThread(function()
    while true do
        Wait(5000)
        local now = os.time()

        for source, deal in pairs(Deals) do
            if deal.state == "waiting" and now >= deal.expires then
                endDeal(source, "expired")
                reply(source, deal.dealer, DealerLine("dealer_noshow"))
            elseif deal.state == "met" then
                local point = deal.point
                if not exports['hype-core']:IsPlayerNearCoords(source, vec3(point.x, point.y, point.z), 50.0) then
                    endDeal(source, "cancelled")
                end
            end
        end

        for _, map in ipairs({ blocks, hostile }) do
            for key, dealers in pairs(map) do
                for dealerId, untilTime in pairs(dealers) do
                    if untilTime <= now then dealers[dealerId] = nil end
                end
                if not next(dealers) then map[key] = nil end
            end
        end
    end
end)

local function forget(source)
    local deal = Deals[source]
    if deal then
        deletePed(deal)
        Deals[source] = nil
    end

    lastSend[source], vpn[source], lastCall[source] = nil, nil, nil
end

AddEventHandler("playerDropped", function()
    forget(source)
end)

AddEventHandler("hype-core:server:player-unloaded", function(playerId)
    if Deals[playerId] then
        deletePed(Deals[playerId])
        endDeal(playerId, "cancelled")
    end
    lastSend[playerId], vpn[playerId] = nil, nil
end)
