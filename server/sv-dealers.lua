local Negotiation <const> = require "shared.logic.negotiation"
local Purity <const> = require "shared.logic.purity"
local Parse <const> = require "shared.logic.parse"

local MEET_DISTANCE <const> = 5.0
local MEET_LEAVE_DISTANCE <const> = 50.0
local PED_CLAIM_DISTANCE <const> = 15.0
local MAX_TEXT <const> = 120
local MAX_PRICE <const> = 10000000
local MAX_THREAD_MESSAGES <const> = 30
local SEND_COOLDOWN_MS <const> = 500
local CALL_COOLDOWN_MS <const> = 8000
local DOC_REFERRAL_DELAY_MS <const> = 20000

local threads = {}
local blocks = {}
local hostile = {}
local lastSend = {}
local lastCall = {}
local vpnEnabled = {}
local vpnUntil = {}
local ratings = {}
local canRate = {}
local nextDealId = 0

Deals = {}

local function getDealerSettings()
    return GetSettings("dealers")
end

local function getCharacterKey(source)
    return Framework.Server.GetPlayerIdentifier(source) or ("source:" .. source)
end

local function getSimKey(source)
    local sim = GetPhoneSim(source)
    return sim and ("sim:" .. sim) or ("nosim:" .. getCharacterKey(source))
end

local function getPhoneKey(source)
    return GetPhoneSerial(source) or ("nophone:" .. getCharacterKey(source))
end

local function isPhonelessKey(key)
    return key:find("^nophone:") ~= nil
end

local function getItemLabel(item)
    return locale("item_" .. item)
end

local function getPointCoords(point)
    return vec3(point.x, point.y, point.z)
end

local function parseInteger(value, min, max)
    value = tonumber(value)
    if not value or value ~= math.floor(value) or value < min or value > max then return nil end
    return math.tointeger(value)
end

local function findProduct(dealer, item)
    for _, product in ipairs(dealer.products or {}) do
        if product.item == item then return product end
    end
end

local function loadThreadHistory(thread, key, dealerId)
    local ok, rows = pcall(MySQL.query.await,
        "SELECT sender, text, is_read, UNIX_TIMESTAMP(created_at) AS at FROM (SELECT id, sender, text, is_read, created_at FROM hype_addictions_phone_messages WHERE serial = ? AND dealer = ? ORDER BY id DESC LIMIT 30) recent ORDER BY id ASC",
        { key, dealerId })

    local messages = thread.messages
    for _, row in ipairs(ok and rows or {}) do
        messages[#messages + 1] = { from = row.sender == "me" and "me" or "them", text = row.text, at = math.floor(tonumber(row.at) or 0) }
        if row.sender == "them" and not ToBoolean(row.is_read) then thread.unread = thread.unread + 1 end
    end
end

local function getThread(source, dealerId, key)
    key = key or getPhoneKey(source)
    threads[key] = threads[key] or {}

    local thread = threads[key][dealerId]
    if thread then return thread end

    -- Stored before loading so a second caller during the query gets the same thread
    thread = { messages = {}, unread = 0 }
    threads[key][dealerId] = thread
    if not isPhonelessKey(key) then loadThreadHistory(thread, key, dealerId) end
    return thread
end

local function markThreadRead(source, dealerId)
    local thread = getThread(source, dealerId)
    thread.unread = 0
    MySQL.update("UPDATE hype_addictions_phone_messages SET is_read = 1 WHERE serial = ? AND dealer = ? AND is_read = 0",
        { getPhoneKey(source), dealerId })
    return thread
end

-- Blocks follow the SIM, hostility follows the character
local function getTimerKey(map, source)
    return map == blocks and getSimKey(source) or getCharacterKey(source)
end

local function isActive(map, source, dealerId)
    local key = getTimerKey(map, source)
    local untilTime = map[key] and map[key][dealerId]
    return untilTime ~= nil and untilTime > os.time()
end

local function setActiveFor(map, source, dealerId, minutes)
    local key = getTimerKey(map, source)
    map[key] = map[key] or {}
    map[key][dealerId] = os.time() + math.floor(minutes * 60)
end

local function isDealerOpen(dealer)
    local hours = dealer.hours
    if type(hours) ~= "table" then return true end

    local time = GetGameTime()
    if not time then return true end

    local hour = time.hour
    if hours.from == hours.to then return true end
    if hours.from <= hours.to then return hour >= hours.from and hour < hours.to end
    return hour >= hours.from or hour < hours.to
end

local function buildReplies(source, dealerId, key)
    local dealer = getDealerSettings().list[dealerId]
    if not dealer then return {} end

    local thread = getThread(source, dealerId, key)
    local list = { { id = "ask_menu", text = locale("reply_ask_menu") } }

    for _, product in ipairs(dealer.products or {}) do
        list[#list + 1] = { id = "order", text = locale("reply_order", getItemLabel(product.item)), slot = "amount", item = product.item }
    end

    if thread.order then
        list[#list + 1] = { id = "offer", text = locale("reply_offer"), slot = "price" }
        list[#list + 1] = { id = "accept", text = locale("reply_accept") }
    end

    list[#list + 1] = { id = "cancel", text = locale("reply_cancel") }
    return list
end

local function addMessage(source, dealerId, from, text, key)
    key = key or getPhoneKey(source)
    local thread = getThread(source, dealerId, key)
    local messages = thread.messages
    messages[#messages + 1] = { from = from, text = text, at = os.time() }
    while #messages > MAX_THREAD_MESSAGES do table.remove(messages, 1) end

    if not isPhonelessKey(key) then
        -- Awaited so the row exists before the client sees the message and can mark it read
        pcall(MySQL.insert.await, "INSERT INTO hype_addictions_phone_messages (serial, dealer, sender, text, is_read) VALUES (?, ?, ?, ?, ?)",
            { key, dealerId, from, text:sub(1, 255), from == "me" and 1 or 0 })
    end

    if from ~= "them" then return end
    thread.unread = thread.unread + 1

    local dealer = getDealerSettings().list[dealerId]
    local name = dealer and dealer.name or dealerId

    if GetPhoneSerial(source) ~= key then
        Notify(source, locale("notify_phone_message", name), "inform")
        return
    end

    TriggerClientEvent("hype-addictions:client:phone-message", source, {
        dealer = dealerId,
        name = name,
        from = "them",
        text = text,
        replies = buildReplies(source, dealerId, key),
    })
end

local function addMessageLater(source, dealerId, text, key, delayMs)
    SetTimeout(delayMs, function()
        if GetPlayerName(source) then addMessage(source, dealerId, "them", text, key) end
    end)
end

local function sendDealerStatus(source, dealerId, key, status)
    if GetPlayerName(source) and GetPhoneSerial(source) == key then
        TriggerClientEvent("hype-addictions:client:phone-dealer-status", source, { dealer = dealerId, status = status })
    end
end

-- Plays the "read" and "typing" states before the dealer's answer lands, paced by the configured reply delay
local function replyLater(source, dealerId, text)
    if not text then return end
    local key = getPhoneKey(source)

    local delay = getDealerSettings().replyDelay or { 3, 8 }
    local low, high = tonumber(delay[1]) or 3, tonumber(delay[2]) or 8
    local seconds = low + math.random() * math.max(0, high - low)

    local readAt = math.max(0.8, seconds * 0.35)
    local typingAt = readAt + 0.6
    local answerAt = math.max(seconds, typingAt + math.max(1.5, math.min(6.0, #text / 25)))

    SetTimeout(math.floor(readAt * 1000), function() sendDealerStatus(source, dealerId, key, "read") end)
    SetTimeout(math.floor(typingAt * 1000), function() sendDealerStatus(source, dealerId, key, "typing") end)
    addMessageLater(source, dealerId, text, key, math.floor(answerAt * 1000))
end

local function buildMenuText(dealer)
    local parts = {}
    for _, product in ipairs(dealer.products or {}) do
        parts[#parts + 1] = ("%s $%d"):format(getItemLabel(product.item), product.basePrice)
    end
    return table.concat(parts, ", ")
end

local function dispatchFromPlayer(source)
    local coords = GetEntityCoords(GetPlayerPed(source))
    TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", { x = coords.x, y = coords.y, z = coords.z })
end

local function endDeal(source, reason)
    local deal = Deals[source]
    if not deal then return end

    Deals[source] = nil
    TriggerClientEvent("hype-addictions:client:deal-end", source, deal.id, reason)
    Debug("info", "deal %s of player %s ended: %s", deal.id, source, reason)
end

local function deleteNetEntity(netId)
    local entity = NetworkGetEntityFromNetworkId(netId)
    if entity ~= 0 and DoesEntityExist(entity) then DeleteEntity(entity) end
end

local function deleteDealPeds(deal)
    for _, netId in ipairs(deal.crewNetIds or {}) do
        deleteNetEntity(netId)
    end

    if deal.netId then deleteNetEntity(deal.netId) end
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
        expires = os.time() + math.floor((tonumber(getDealerSettings().meetMinutes) or 10) * 60),
        haggle = haggle,
        payment = lib.table.deepclone(getDealerSettings().payment or { type = "account", name = "cash" }),
        buyerName = GetPhoneProfile(source).name,
        phoneKey = getPhoneKey(source),
        crewNetIds = {},
        purity = Purity.roll(dealer.purity, math.random),
        state = "waiting",
    }

    Deals[source] = deal
    thread.order, thread.haggle = nil, nil

    if RollPhoneTipOff(source, getDealerSettings().vpnRiskPercent) then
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

    return DealerLine("dealer_accept_meet", order.amount, getItemLabel(order.item), total)
end

local function respondToOffer(source, dealerId, dealer, thread, price)
    if not thread.order or not thread.haggle then return DealerLine("dealer_what_order") end
    if not price then return DealerLine("dealer_confused") end

    local result
    thread.haggle, result = Negotiation.offer(thread.haggle, thread.order.amount, price)

    if result == "accept" then return createDeal(source, dealerId, dealer, thread, price) end
    if result == "counter" then return DealerLine("dealer_counter", thread.haggle.counterTotal) end
    if result == "insult" then return DealerLine("dealer_insult") end

    setActiveFor(blocks, source, dealerId, tonumber(getDealerSettings().blockMinutes) or 30)
    thread.order, thread.haggle = nil, nil
    return DealerLine("dealer_block")
end

local function respondToOrder(source, dealerId, dealer, thread, input)
    local maxAmount = tonumber(getDealerSettings().maxAmount) or 20
    local product = input.item and findProduct(dealer, input.item)
    if not product then return DealerLine("dealer_dont_have") end
    if not input.amount then return DealerLine("dealer_how_many", getItemLabel(product.item)) end
    if input.amount < 1 or input.amount > maxAmount then return DealerLine("dealer_too_many", maxAmount) end

    -- Re-ordering the same item keeps the running haggle, so patience and the hidden minimum can't be re-rolled
    local sameItem = thread.order and thread.order.item == product.item and thread.haggle
    thread.order = { item = product.item, amount = input.amount }
    if not sameItem then thread.haggle = Negotiation.open(product, math.random(), dealer.patience) end

    if input.price then return respondToOffer(source, dealerId, dealer, thread, input.price) end
    return DealerLine("dealer_quote", input.amount, getItemLabel(product.item), thread.haggle.ask * input.amount)
end

-- Free text is resolved to an order (an item was named) or an offer (a price on a running order)
local function resolveTextKind(input, thread)
    if input.item then return "order" end
    if input.price and thread.order then return "offer" end
end

local function buildResponse(source, dealerId, input)
    local dealer = getDealerSettings().list[dealerId]
    if not dealer then return DealerLine("dealer_gone") end
    if isActive(hostile, source, dealerId) then return DealerLine("dealer_hostile") end
    if isActive(blocks, source, dealerId) then return nil end
    if not isDealerOpen(dealer) then return DealerLine("dealer_closed") end

    if Deals[source] then
        if input.kind == "cancel" and Deals[source].dealer == dealerId then
            endDeal(source, "cancelled")
            return DealerLine("dealer_bye")
        end
        return DealerLine("dealer_busy")
    end

    local thread = getThread(source, dealerId)
    local kind = input.kind
    if kind == "text" then
        kind = resolveTextKind(input, thread)
        if not kind then return DealerLine("dealer_confused") end
    end

    if kind == "ask_menu" then return DealerLine("dealer_menu", buildMenuText(dealer)) end
    if kind == "order" then return respondToOrder(source, dealerId, dealer, thread, input) end
    if kind == "offer" then return respondToOffer(source, dealerId, dealer, thread, input.price) end

    if kind == "accept" then
        if not thread.order or not thread.haggle then return DealerLine("dealer_what_order") end
        Negotiation.acceptAsk(thread.haggle, thread.order.amount)
        return createDeal(source, dealerId, dealer, thread, thread.haggle.agreed)
    end

    if kind == "cancel" then
        thread.order, thread.haggle = nil, nil
        return DealerLine("dealer_bye")
    end

    return DealerLine("dealer_confused")
end

local function getRating(id, dealer)
    local entry = ratings[id] or { sum = 0, count = 0 }
    local start = tonumber(dealer.startRating) or 3
    local score = (start * 3 + entry.sum) / (3 + entry.count)
    return { score = math.floor(score * 10 + 0.5) / 10, votes = entry.count }
end

local function getVpnSeconds(source)
    local serial = GetPhoneSerial(source)
    if not serial then return 0 end

    if vpnUntil[serial] == nil then
        local ok, value = pcall(MySQL.scalar.await, "SELECT UNIX_TIMESTAMP(expires_at) FROM hype_addictions_vpn WHERE serial = ?", { serial })
        vpnUntil[serial] = ok and tonumber(value) and math.floor(tonumber(value)) or 0
    end

    return math.max(0, vpnUntil[serial] - os.time())
end

local function buildVpnState(source)
    local phone = getDealerSettings().phone
    local seconds = getVpnSeconds(source)
    if seconds <= 0 then vpnEnabled[source] = nil end
    return { on = vpnEnabled[source] == true, seconds = seconds, price = tonumber(phone.vpnPrice) or 250, hours = tonumber(phone.vpnHours) or 24 }
end

local function toDigits(number)
    return type(number) == "string" and number:gsub("%D", ""):sub(1, 15) or ""
end

local function findDealerByNumber(number)
    if number == "" then return nil end
    for id, dealer in pairs(getDealerSettings().list or {}) do
        if toDigits(dealer.number) == number then return id end
    end
end

local function callPlayer(source, typed, number)
    local response = StartPlayerCall(source, typed, number:sub(1, 16))
    if response.success and RollPhoneTipOff(source, getDealerSettings().vpnMessageRiskPercent) then
        dispatchFromPlayer(source)
    end
    return response
end

local function callDealer(source, dealerId)
    local serial = GetPhoneSerial(source)
    local dealer = getDealerSettings().list[dealerId]
    local seconds = math.random(5, 8)
    local key = getPhoneKey(source)
    LogCall(serial, dealer.number or "", dealerId, "no_answer")

    if not isActive(blocks, source, dealerId) then
        addMessageLater(source, dealerId, DealerLine("dealer_call_reply"), key, math.floor((seconds + 1.5) * 1000))
    end

    if RollPhoneTipOff(source, getDealerSettings().vpnMessageRiskPercent) then dispatchFromPlayer(source) end

    return Success({ seconds = seconds, dealer = dealerId })
end

-- Returns the dealer input and the text shown in the thread, or nil for an invalid reply
local function parseReplyInput(payload)
    local reply = payload.reply

    if reply == "order" then
        local amount = parseInteger(payload.amount, 1, tonumber(getDealerSettings().maxAmount) or 20)
        if not amount or type(payload.item) ~= "string" then return nil end
        local shown = locale("reply_order", getItemLabel(payload.item)):gsub("___", tostring(amount))
        return { kind = "order", item = payload.item, amount = amount }, shown
    end

    if reply == "offer" then
        local price = parseInteger(payload.price, 1, MAX_PRICE)
        if not price then return nil end
        local shown = locale("reply_offer"):gsub("___", tostring(price))
        return { kind = "offer", price = price }, shown
    end

    if reply == "ask_menu" or reply == "accept" or reply == "cancel" then
        return { kind = reply }, locale("reply_" .. reply)
    end
end

local function parseTextInput(rawText, dealerId)
    local text = TrimString(rawText):sub(1, MAX_TEXT)
    if text == "" then return nil end

    local dealer = getDealerSettings().list[dealerId]
    local parsed = Parse.parse(text, dealer and dealer.products or {})
    return {
        kind = "text",
        item = parsed.item,
        amount = parsed.amount and parseInteger(parsed.amount, 0, 1000000),
        price = parsed.price and parseInteger(parsed.price, 1, MAX_PRICE),
    }, text
end

-- A player deep in withdrawal gets pointed to the doc once, by whichever other dealer they are texting
local function sendDocWithdrawalHint(source, dealerId)
    local doc = (getDealerSettings().unlocks or {}).doc or {}
    local tier = tonumber(doc.withdrawalTier) or 0
    if tier <= 0 or dealerId == doc.dealer or GetWorstWithdrawalTier(source) < tier then return end

    local docDealer = ClaimDocHint(source, "withdrawal")
    if not docDealer then return end

    local key = getPhoneKey(source)
    local delay = getDealerSettings().replyDelay or { 3, 8 }
    addMessageLater(source, dealerId, DealerLine("dealer_doc_withdrawal", docDealer.name, docDealer.number), key,
        math.floor(((tonumber(delay[2]) or 8) + 6) * 1000))
end

local function getOwnDeal(source, id)
    local deal = Deals[source]
    if deal and deal.id == id then return deal end
end

local function isNearDeal(source, deal)
    return IsPlayerNearCoords(source, getPointCoords(deal.point), MEET_DISTANCE)
end

local function makeHostile(source, deal, reason)
    setActiveFor(hostile, source, deal.dealer, tonumber(getDealerSettings().hostileMinutes) or 60)
    endDeal(source, reason)
end

-- Only a ped of the expected model, owned by this player and standing at the meet point, can be claimed
local function isClaimablePed(source, netId, model, point)
    local entity = NetworkGetEntityFromNetworkId(netId)
    if entity == 0 or not DoesEntityExist(entity) or GetEntityType(entity) ~= 1 then return false end
    if GetEntityModel(entity) ~= joaat(model) or NetworkGetEntityOwner(entity) ~= source then return false end
    return #(GetEntityCoords(entity) - getPointCoords(point)) <= PED_CLAIM_DISTANCE
end

local function isDealerDown(deal)
    if not deal.netId then return false end
    local entity = NetworkGetEntityFromNetworkId(deal.netId)
    return entity == 0 or not DoesEntityExist(entity) or GetEntityHealth(entity) <= 0
end

local function getMeetableDeal(source, id)
    local deal = getOwnDeal(source, id)
    if not deal then return nil, Fail(locale("error_deal_gone")) end

    if GetEntityHealth(GetPlayerPed(source)) <= 0 then return nil, Fail(locale("error_deal_gone")) end

    if isDealerDown(deal) then
        makeHostile(source, deal, "killed")
        return nil, Fail(locale("error_deal_gone"))
    end

    if not isNearDeal(source, deal) then return nil, Fail(locale("error_too_far")) end
    return deal
end

local function canAfford(source, payment, amount)
    if payment.type == "item" then return Modules.Server.Inventory.HasItem(source, payment.name, amount) end
    return (tonumber(Framework.Server.GetPlayerMoney(source, payment.name)) or 0) >= amount
end

local function takePayment(source, payment, amount)
    if payment.type == "item" then return Modules.Server.Inventory.RemoveItem(source, payment.name, amount) end
    return Framework.Server.RemovePlayerMoney(source, payment.name, amount)
end

local function refundPayment(source, payment, amount)
    if payment.type == "item" then
        Modules.Server.Inventory.AddItem(source, payment.name, amount)
    else
        Framework.Server.AddPlayerMoney(source, payment.name, amount)
    end
end

local function notifyPurchase(source, deal)
    if deal.purity then
        Notify(source, locale("notify_bought_purity", deal.amount, getItemLabel(deal.item), deal.total,
            locale("purity_" .. Purity.tier(deal.purity)), deal.purity), "success")
    else
        Notify(source, locale("notify_bought", deal.amount, getItemLabel(deal.item), deal.total), "success")
    end
end

local function allowRating(source, dealerId)
    local rater = getCharacterKey(source)
    canRate[rater] = canRate[rater] or {}
    canRate[rater][dealerId] = true
end

-- Counts the deal and, once enough deals with the configured dealer are done, has that dealer refer the doc
local function rewardDealProgress(source, deal)
    AddProgress(source, "deals", 1)
    local withDealer = AddProgress(source, "deals_" .. deal.dealer, 1)
    local doc = (getDealerSettings().unlocks or {}).doc or {}
    local needed = tonumber(doc.fromDealerDeals) or 0
    if doc.fromDealer ~= deal.dealer or needed <= 0 or withDealer < needed then return end

    local docDealer = ClaimDocHint(source, "dealer")
    if not docDealer then return end

    addMessageLater(source, deal.dealer, DealerLine("dealer_doc_referral", docDealer.name, docDealer.number), deal.phoneKey,
        DOC_REFERRAL_DELAY_MS)
end

local function payDealNow(source, deal)
    local payment = deal.payment

    if not canAfford(source, payment, deal.total) then return Fail(DealerLine("meet_no_money")) end
    if not Modules.Server.Inventory.CanCarryItem(source, deal.item, deal.amount) then return Fail(locale("notify_cant_carry")) end
    if not takePayment(source, payment, deal.total) then return Fail(DealerLine("meet_no_money")) end

    local metadata = deal.purity and PurityMetadata(deal.purity) or nil
    if not Modules.Server.Inventory.AddItem(source, deal.item, deal.amount, metadata) then
        refundPayment(source, payment, deal.total)
        return Fail(locale("notify_cant_carry"))
    end

    notifyPurchase(source, deal)
    allowRating(source, deal.dealer)
    rewardDealProgress(source, deal)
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

local function expireDeals(now)
    for source, deal in pairs(Deals) do
        if deal.state == "waiting" and now >= deal.expires then
            endDeal(source, "expired")
            replyLater(source, deal.dealer, DealerLine("dealer_noshow"))
        elseif deal.state == "met" and not IsPlayerNearCoords(source, getPointCoords(deal.point), MEET_LEAVE_DISTANCE) then
            endDeal(source, "cancelled")
        end
    end
end

local function pruneTimers(map, now)
    for key, dealers in pairs(map) do
        for dealerId, untilTime in pairs(dealers) do
            if untilTime <= now then dealers[dealerId] = nil end
        end
        if not next(dealers) then map[key] = nil end
    end
end

local function forgetPlayer(source)
    local deal = Deals[source]
    if deal then
        deleteDealPeds(deal)
        Deals[source] = nil
    end

    lastSend[source], vpnEnabled[source], lastCall[source] = nil, nil, nil
end

---Picks a random numbered variant of a dealer line (`key_1` .. `key_9`), falling back to `key` itself.
---@param key string
---@return string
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

---@param source number
---@param id string dealer id
---@return { unread: number, last: string, lastAt: number?, rating: table?, canRate: boolean, blocked: boolean }
function DealerContactInfo(source, id)
    local dealer = getDealerSettings().list[id]
    if not dealer then return { unread = 0, last = "", canRate = false, blocked = false } end

    local thread = GetPhoneSerial(source) and getThread(source, id) or nil
    local last = thread and thread.messages[#thread.messages]
    return {
        unread = thread and thread.unread or 0,
        last = last and last.text or "",
        lastAt = last and last.at or nil,
        rating = getRating(id, dealer),
        canRate = (canRate[getCharacterKey(source)] or {})[id] == true,
        blocked = isActive(blocks, source, id) or isActive(hostile, source, id),
    }
end

---@param source number
---@return boolean
function IsVpnOn(source)
    return vpnEnabled[source] == true and getVpnSeconds(source) > 0
end

---@param number any
---@return boolean
function IsDealerNumber(number)
    return findDealerByNumber(toDigits(number)) ~= nil
end

---Stores a call in the phone's recents and keeps only the newest 50 per phone.
---@param serial string?
---@param number any
---@param dealerId string?
---@param outcome string
---@param duration number?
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

local function loadRatings()
    local ok, rows = pcall(MySQL.query.await,
        "SELECT dealer, SUM(stars) AS total, COUNT(*) AS count FROM hype_addictions_dealer_ratings GROUP BY dealer")
    if not ok then return Debug("error", "hype_addictions_dealer_ratings is missing: run INSTALL/install.sql") end
    for _, row in ipairs(rows or {}) do
        ratings[row.dealer] = { sum = tonumber(row.total) or 0, count = tonumber(row.count) or 0 }
    end
end

local function onPhoneRate(source, dealerId, stars)
    if not IsPhoneUnlocked(source) then return Fail(locale("error_phone_locked")) end
    local dealer = type(dealerId) == "string" and getDealerSettings().list[dealerId]
    stars = tonumber(stars)
    if not dealer or not stars or stars ~= math.floor(stars) or stars < 1 or stars > 5 then return Fail(locale("error_invalid_action")) end

    local rater = getCharacterKey(source)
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

    return Success({ rating = getRating(dealerId, dealer) })
end

local function onPhoneContacts(source)
    return BuildPhoneContacts(source)
end

local function onVpnState(source)
    return buildVpnState(source)
end

local function onVpnToggle(source, on)
    if not IsPhoneUnlocked(source) then return Fail(locale("error_phone_locked")) end
    if on == true and getVpnSeconds(source) <= 0 then return Fail(locale("error_vpn_expired")) end
    vpnEnabled[source] = on == true or nil
    return Success(buildVpnState(source))
end

local function onVpnBuy(source)
    local serial = GetPhoneSerial(source)
    if not serial or not IsPhoneOpen(source) then return Fail(locale("error_invalid_action")) end

    local phone = getDealerSettings().phone
    local price = tonumber(phone.vpnPrice) or 250
    local account = phone.vpnAccount or "bank"
    local hours = tonumber(phone.vpnHours) or 24

    if (tonumber(Framework.Server.GetPlayerMoney(source, account)) or 0) < price then return Fail(locale("error_no_money")) end
    if price > 0 and not Framework.Server.RemovePlayerMoney(source, account, price) then return Fail(locale("error_no_money")) end

    local untilTime = math.max(os.time(), os.time() + getVpnSeconds(source)) + math.floor(hours * 3600)
    local ok = pcall(MySQL.update.await,
        "INSERT INTO hype_addictions_vpn (serial, expires_at) VALUES (?, FROM_UNIXTIME(?)) ON DUPLICATE KEY UPDATE expires_at = FROM_UNIXTIME(?)",
        { serial, untilTime, untilTime })
    if not ok then
        if price > 0 then Framework.Server.AddPlayerMoney(source, account, price) end
        return Fail(locale("error_database"))
    end

    vpnUntil[serial] = untilTime
    vpnEnabled[source] = true
    Notify(source, locale("notify_vpn_bought", math.floor(hours)), "success")
    return Success(buildVpnState(source))
end

local function watchVpnExpiry()
    while true do
        Wait(30000)
        for source in pairs(vpnEnabled) do
            if getVpnSeconds(source) <= 0 then
                vpnEnabled[source] = nil
                TriggerClientEvent("hype-addictions:client:phone-vpn", source, buildVpnState(source))
                Notify(source, locale("notify_vpn_expired"), "error")
            end
        end
    end
end

local function onPhoneCall(source, target)
    if type(target) ~= "table" or not IsPhoneOpen(source) then return Fail(locale("error_invalid_action")) end
    if not IsPhoneUnlocked(source) then return Fail(locale("error_phone_locked")) end
    if not GetPhoneSim(source) then return Fail(locale("error_no_sim")) end

    local dealerId = type(target.dealer) == "string" and getDealerSettings().list[target.dealer] and target.dealer or nil
    local typed = toDigits(target.number)
    if not dealerId then
        if typed == "" then return Fail(locale("error_invalid_action")) end
        dealerId = findDealerByNumber(typed)
    end

    local now = GetGameTimer()
    if now - (lastCall[source] or -60000) < CALL_COOLDOWN_MS then return Fail(locale("error_too_fast")) end
    lastCall[source] = now

    if not dealerId then return callPlayer(source, typed, target.number) end
    return callDealer(source, dealerId)
end

local function onPhoneRecents(source)
    local serial = GetPhoneSerial(source)
    if not serial then return Success({ calls = {} }) end

    local ok, rows = pcall(MySQL.query.await,
        "SELECT id, number, dealer, outcome, duration, UNIX_TIMESTAMP(created_at) AS at FROM hype_addictions_phone_calls WHERE serial = ? ORDER BY id DESC LIMIT 30", { serial })

    local list = {}
    for _, row in ipairs(ok and rows or {}) do
        local dealer = row.dealer and getDealerSettings().list[row.dealer]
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
end

local function onPhoneWallet(source)
    if not IsPhoneUnlocked(source) then return {} end
    local list = {}

    local function add(id, account)
        local ok, amount = pcall(Framework.Server.GetPlayerMoney, source, account)
        if ok and tonumber(amount) then list[#list + 1] = { id = id, amount = math.floor(tonumber(amount)) } end
    end

    add("cash", "cash")
    add("bank", "bank")

    local payment = getDealerSettings().payment or {}
    if payment.type == "account" and payment.name ~= "cash" and payment.name ~= "bank" and payment.name ~= "money" then
        add(payment.name, payment.name)
    end

    return list
end

local function onPhoneThread(source, dealerId)
    if type(dealerId) ~= "string" then return { messages = {}, replies = {} } end
    if not GetPhoneSerial(source) then return { messages = {}, replies = {} } end
    if dealerId:find("^sms:") then return GetSmsThread(source, dealerId) end
    if not DoesPhoneKnowDealer(source, dealerId) then return { messages = {}, replies = {} } end

    local thread = markThreadRead(source, dealerId)
    local blocked = isActive(blocks, source, dealerId)

    if not GetPhoneSim(source) then return { messages = thread.messages, replies = {}, blocked = blocked } end
    return { messages = thread.messages, replies = buildReplies(source, dealerId), blocked = blocked }
end

-- Messages that arrive while the thread is already open are read on screen, so the client reports them here
local function onPhoneMarkRead(source, dealerId)
    if type(dealerId) ~= "string" or not GetPhoneSerial(source) or not IsPhoneOpen(source) then return false end
    if dealerId:find("^sms:") then return MarkSmsRead(source, dealerId) end
    if not DoesPhoneKnowDealer(source, dealerId) then return false end

    markThreadRead(source, dealerId)
    return true
end

local function onPhoneSend(source, dealerId, payload)
    if type(dealerId) ~= "string" or type(payload) ~= "table" then return Fail(locale("error_invalid_action")) end
    if dealerId:find("^sms:") then return SendSms(source, dealerId, payload.text) end
    if not DoesPhoneKnowDealer(source, dealerId) then return Fail(locale("error_invalid_action")) end
    if not IsPhoneOpen(source) then return Fail(locale("error_invalid_action")) end
    if not GetPhoneSim(source) then return Fail(locale("error_no_sim")) end

    local now = GetGameTimer()
    if now - (lastSend[source] or 0) < SEND_COOLDOWN_MS then return Fail(locale("error_too_fast")) end
    lastSend[source] = now

    local input, shown
    if type(payload.reply) == "string" then
        input, shown = parseReplyInput(payload)
    elseif type(payload.text) == "string" then
        input, shown = parseTextInput(payload.text, dealerId)
    end
    if not input then return Fail(locale("error_invalid_action")) end

    addMessage(source, dealerId, "me", shown)

    if RollPhoneTipOff(source, getDealerSettings().vpnMessageRiskPercent) then
        dispatchFromPlayer(source)
        Debug("info", "message of player %s tipped off the police (no VPN)", source)
    end

    local blocked = isActive(blocks, source, dealerId)
    replyLater(source, dealerId, buildResponse(source, dealerId, input))
    if not blocked then sendDocWithdrawalHint(source, dealerId) end

    return Success({ status = blocked and "sent" or "delivered" })
end

local function onDealPed(source, id, netId)
    local deal = getOwnDeal(source, id)
    if not deal or deal.netId or type(netId) ~= "number" then return false end
    if not isClaimablePed(source, netId, deal.dealerCopy.ped, deal.point) then return false end

    deal.netId = netId
    return true
end

local function onDealCrew(source, id, netId)
    local deal = getOwnDeal(source, id)
    local crew = deal and deal.dealerCopy.crew
    if not crew or type(netId) ~= "number" or #deal.crewNetIds >= crew.count then return false end
    if not isClaimablePed(source, netId, crew.ped, deal.point) then return false end

    for _, known in ipairs(deal.crewNetIds) do
        if known == netId then return true end
    end
    deal.crewNetIds[#deal.crewNetIds + 1] = netId
    return true
end

local function onDealTalk(source, id)
    local deal, failure = getMeetableDeal(source, id)
    if not deal then return failure end

    deal.state = "met"
    return Success({
        name = deal.dealerCopy.name,
        text = (deal.buyerName and (deal.buyerName .. ", ") or "") .. DealerLine("meet_greet", deal.amount, getItemLabel(deal.item), deal.total),
        total = deal.total,
    })
end

local function onDealPay(source, id)
    local deal, failure = getMeetableDeal(source, id)
    if not deal then return failure end
    return payDeal(source, deal)
end

local function onDealOffer(source, id, total)
    local deal, failure = getMeetableDeal(source, id)
    if not deal then return failure end

    if deal.locked then return Fail(locale("error_offer_locked")) end

    total = parseInteger(total, 1, MAX_PRICE)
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
    makeHostile(source, deal, "hostile")
    return Success({ result = "hostile", text = text })
end

local ASK_LINES <const> = {
    offer = "meet_offer_prompt",
    goods = "meet_goods",
    talk = "meet_talk",
    leave = "meet_bye",
}

local function onDealAsk(source, id, topic)
    local deal, failure = getMeetableDeal(source, id)
    if not deal then return failure end

    if topic == "safe" then
        return Success({ text = DealerLine(deal.tipped and "meet_safe_hot" or "meet_safe_clean"), tense = deal.tipped == true })
    end

    if topic == "offer" and deal.locked then return Fail(locale("error_offer_locked")) end

    local line = ASK_LINES[topic]
    if not line then return Fail(locale("error_invalid_action")) end
    return Success({ text = DealerLine(line) })
end

local function onDealCancel(source, id)
    if not getOwnDeal(source, id) then return false end
    endDeal(source, "cancelled")
    return true
end

local function onDealProvoke(source, id, reason)
    local deal = getOwnDeal(source, id)
    if not deal then return false end

    if reason == "aimed" then
        makeHostile(source, deal, "hostile")
        return true
    end

    if reason == "killed" then
        local entity = deal.netId and NetworkGetEntityFromNetworkId(deal.netId) or 0
        if entity ~= 0 and DoesEntityExist(entity) and GetEntityHealth(entity) > 0 then return false end
        makeHostile(source, deal, "killed")
        return true
    end

    return false
end

local function watchDeals()
    while true do
        Wait(5000)
        local now = os.time()
        expireDeals(now)
        pruneTimers(blocks, now)
        pruneTimers(hostile, now)
    end
end

local function onPlayerDropped()
    forgetPlayer(source)
end

local function onPlayerUnloaded(playerId)
    if Deals[playerId] then
        deleteDealPeds(Deals[playerId])
        endDeal(playerId, "cancelled")
    end
    lastSend[playerId], vpnEnabled[playerId] = nil, nil
end

AddEventHandler("hype-addictions:server:ready", loadRatings)
AddEventHandler("playerDropped", onPlayerDropped)
AddEventHandler("hype-addictions:server:player-unloaded", onPlayerUnloaded)

lib.callback.register("hype-addictions:server:phone-rate", onPhoneRate)
lib.callback.register("hype-addictions:server:phone-contacts", onPhoneContacts)
lib.callback.register("hype-addictions:server:phone-vpn-state", onVpnState)
lib.callback.register("hype-addictions:server:phone-vpn", onVpnToggle)
lib.callback.register("hype-addictions:server:phone-vpn-buy", onVpnBuy)
lib.callback.register("hype-addictions:server:phone-call", onPhoneCall)
lib.callback.register("hype-addictions:server:phone-recents", onPhoneRecents)
lib.callback.register("hype-addictions:server:phone-wallet", onPhoneWallet)
lib.callback.register("hype-addictions:server:phone-thread", onPhoneThread)
lib.callback.register("hype-addictions:server:phone-mark-read", onPhoneMarkRead)
lib.callback.register("hype-addictions:server:phone-send", onPhoneSend)
lib.callback.register("hype-addictions:server:deal-ped", onDealPed)
lib.callback.register("hype-addictions:server:deal-crew", onDealCrew)
lib.callback.register("hype-addictions:server:deal-talk", onDealTalk)
lib.callback.register("hype-addictions:server:deal-pay", onDealPay)
lib.callback.register("hype-addictions:server:deal-offer", onDealOffer)
lib.callback.register("hype-addictions:server:deal-ask", onDealAsk)
lib.callback.register("hype-addictions:server:deal-cancel", onDealCancel)
lib.callback.register("hype-addictions:server:deal-provoke", onDealProvoke)

CreateThread(watchVpnExpiry)
CreateThread(watchDeals)
