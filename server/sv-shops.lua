local Negotiation <const> = require "shared.logic.negotiation"

local MAX_BUY_AMOUNT <const> = 10
local MAX_OFFER <const> = 10000000
local OPTION_COOLDOWN_MS <const> = 300

local talks = {}
local refused = {}
local lastOption = {}

local function isNearShop(shop, source)
    local maxDistance = tonumber(GetSettings("general").interaction.maxDistance) or 4.0

    for _, location in ipairs(shop.locations or {}) do
        if IsPlayerNearCoords(source, vec3(location.x, location.y, location.z), maxDistance) then
            return true
        end
    end

    return false
end

local function getAccount(shop)
    return shop.account == "bank" and "bank" or "cash"
end

local function hasMoney(source, account, amount)
    return (tonumber(Framework.Server.GetPlayerMoney(source, account)) or 0) >= amount
end

local function trackSpend(source, shopId, total)
    local doc = (GetSettings("dealers").unlocks or {}).doc or {}
    local spend = tonumber(doc.pharmacySpend) or 0
    if shopId ~= doc.pharmacyShop or spend <= 0 or total <= 0 or AddProgress(source, "pharmacy_spent", total) < spend then return end

    local docDealer = ClaimDocHint(source, "pharmacy")
    if not docDealer then return end

    SetTimeout(1500, function()
        if GetPlayerName(source) then Notify(source, locale("notify_pharmacist_doc", docDealer.name, docDealer.number), "inform", 15000) end
    end)
end

local function findShopEntry(shop, item)
    for _, row in ipairs(shop.items or {}) do
        if row.item == item then return row end
    end
end

local function buyFromShop(source, shopId, item, amount)
    local shop = GetSettings("shops")[shopId]
    if type(shop) ~= "table" or not shop.enabled then return Fail(locale("error_shop_closed")) end
    -- Dialog shops (pharmacy, phone) sell only through the NPC conversation, which applies their fees and rules
    if shop.dialog then return Fail(locale("error_shop_closed")) end

    local entry = findShopEntry(shop, item)
    if not entry then return Fail(locale("error_shop_item")) end

    amount = tonumber(amount)
    if not amount or amount ~= math.floor(amount) or amount < 1 or amount > MAX_BUY_AMOUNT then
        return Fail(locale("error_shop_amount"))
    end
    amount = math.tointeger(amount)

    if not isNearShop(shop, source) then return Fail(locale("error_too_far")) end

    local account = getAccount(shop)
    local total = math.floor((tonumber(entry.price) or 0) * amount)

    if not hasMoney(source, account, total) then return Fail(locale("error_no_money")) end

    if not Modules.Server.Inventory.CanCarryItem(source, item, amount) then return Fail(locale("notify_cant_carry")) end
    if not Framework.Server.RemovePlayerMoney(source, account, total) then return Fail(locale("error_no_money")) end

    if not Modules.Server.Inventory.AddItem(source, item, amount) then
        Framework.Server.AddPlayerMoney(source, account, total)
        return Fail(locale("notify_cant_carry"))
    end
    Notify(source, locale("notify_bought", amount, locale("item_" .. item), total), "success")
    trackSpend(source, shopId, total)

    return Success()
end

local function getCharacterKey(source)
    return Framework.Server.GetPlayerIdentifier(source) or ("source:" .. source)
end

local function getHaggleConfig(shop)
    local h = type(shop.haggle) == "table" and shop.haggle or {}
    local factor = type(h.minFactor) == "table" and h.minFactor or {}
    return {
        patience = math.max(1, math.floor(tonumber(h.patience) or 3)),
        minFactor = { tonumber(factor[1]) or 0.75, tonumber(factor[2]) or 0.9 },
        insultFactor = tonumber(h.insultFactor) or 0.5,
        cooldownMinutes = tonumber(h.cooldownMinutes) or 5,
    }
end

local function getNpcName(shop)
    return type(shop.npcName) == "string" and shop.npcName ~= "" and shop.npcName or locale(shop.label)
end

local function getLocaleOr(key, fallback)
    local text = locale(key)
    return text ~= key and text or fallback
end

--- A random NPC line: the shop's own variant when the locale has one, else the generic shop line
local function getShopLine(shopId, key, ...)
    local own = ("shopnpc_%s_%s"):format(shopId, key)
    if locale(own) ~= own or locale(own .. "_1") ~= own .. "_1" then return DealerLine(own, ...) end
    return DealerLine("shopnpc_" .. key, ...)
end

local function getMedicineSubstance(item)
    local medicine = GetSettings("medicines")[item]
    return type(medicine) == "table" and medicine.substance or nil
end

--- Shops with a checkup only sell medicine for substances the checkup found
local function canAsk(shop, talk, row)
    if not shop.checkup then return true end
    local substance = getMedicineSubstance(row.item)
    return not substance or (talk.diagnosis or {})[substance] == true
end

--- The item actually handed over: a checkup shop may hand out medicine for the wrong substance
local function pickHandedItem(shop, talk, item)
    local substance = getMedicineSubstance(item)
    if not shop.checkup or not substance or math.random() >= (tonumber(shop.checkup.wrongChance) or 0) then return item end

    local diagnosis = talk.diagnosis or {}
    local wrong = {}
    for _, row in ipairs(shop.items or {}) do
        local other = getMedicineSubstance(row.item)
        if other and other ~= substance and not diagnosis[other] then wrong[#wrong + 1] = row.item end
    end

    return wrong[1] and wrong[math.random(#wrong)] or item
end

local function getAskLabel(row)
    if row.group then
        return getLocaleOr("shopnpc_ask_group_" .. row.group, locale("shopnpc_want", getLocaleOr("shop_group_" .. row.group, row.group)))
    end
    return getLocaleOr("shopnpc_ask_" .. row.item, locale("shopnpc_want", locale("item_" .. row.item)))
end

local function buildMenuOptions(shop, talk)
    local options, seen = {}, {}
    if shop.checkup and not talk.diagnosis then
        local price = math.floor(tonumber(shop.checkup.price) or 0)
        options[1] = { id = "checkup", label = price > 0 and locale("shopnpc_opt_checkup_paid", price) or locale("shopnpc_opt_checkup") }
    end

    for index, row in ipairs(shop.items or {}) do
        if row.group and canAsk(shop, talk, row) then
            if not seen[row.group] then
                seen[row.group] = true
                options[#options + 1] = { id = "group:" .. row.group, label = getAskLabel(row) }
            end
        elseif canAsk(shop, talk, row) then
            options[#options + 1] = { id = "item:" .. index, label = getAskLabel(row) }
        end
    end
    options[#options + 1] = { id = "leave", label = locale("npc_opt_leave") }
    return options
end

local function buildGroupOptions(shop, talk, group)
    local options = {}
    for index, row in ipairs(shop.items or {}) do
        if row.group == group and canAsk(shop, talk, row) then
            options[#options + 1] = { id = "item:" .. index, label = getLocaleOr("shopnpc_variant_" .. row.item, locale("item_" .. row.item)) }
        end
    end
    options[#options + 1] = { id = "back", label = locale("shopnpc_opt_back") }
    options[#options + 1] = { id = "leave", label = locale("npc_opt_leave") }
    return options
end

local function buildDealOptions(talk)
    local options = { { id = "pay", label = ("%s ($%s)"):format(locale("meet_pay"), talk.total) } }
    if not talk.locked then options[#options + 1] = { id = "offer", label = locale("meet_offer") } end
    options[#options + 1] = { id = "back", label = locale("shopnpc_opt_back") }
    options[#options + 1] = { id = "leave", label = locale("npc_opt_leave") }
    return options
end

local function clearDeal(talk)
    talk.row, talk.haggle, talk.total, talk.locked = nil, nil, nil, nil
end

--- Returns the player's open conversation and its shop, or nil and a Fail response
local function getCurrentTalk(source)
    local talk = talks[source]
    if not talk then return nil, Fail(locale("error_shop_closed")) end

    local shop = GetSettings("shops")[talk.shop]
    if type(shop) ~= "table" or not shop.enabled or not shop.dialog then
        talks[source] = nil
        return nil, Fail(locale("error_shop_closed"))
    end

    if not isNearShop(shop, source) then return nil, Fail(locale("error_too_far")) end
    return talk, shop
end

local function sellItem(source, shop, talk, total)
    local account = getAccount(shop)
    local item = pickHandedItem(shop, talk, talk.row.item)

    if not hasMoney(source, account, total) then
        return Success({ text = getShopLine(talk.shop, "no_money"), options = buildDealOptions(talk), result = "no_money" })
    end
    if not Modules.Server.Inventory.CanCarryItem(source, item, 1) then
        return Success({ text = getShopLine(talk.shop, "cant_carry"), options = buildDealOptions(talk), result = "no_money" })
    end
    if total > 0 and not Framework.Server.RemovePlayerMoney(source, account, total) then
        return Success({ text = getShopLine(talk.shop, "no_money"), options = buildDealOptions(talk), result = "no_money" })
    end

    if not Modules.Server.Inventory.AddItem(source, item, 1) then
        if total > 0 then Framework.Server.AddPlayerMoney(source, account, total) end
        return Fail(locale("notify_cant_carry"))
    end

    Notify(source, locale("notify_bought", 1, locale("item_" .. talk.row.item), total), "success")
    trackSpend(source, talk.shop, total)

    clearDeal(talk)
    return Success({ text = getShopLine(talk.shop, "paid"), options = buildMenuOptions(shop, talk), result = "bought" })
end

local function startShopTalk(source, shopId)
    local shop = type(shopId) == "string" and GetSettings("shops")[shopId] or nil
    if type(shop) ~= "table" or not shop.enabled or not shop.dialog then return Fail(locale("error_shop_closed")) end
    if not isNearShop(shop, source) then return Fail(locale("error_too_far")) end

    local key = getCharacterKey(source)
    if refused[key] and refused[key] > os.time() then return Fail(getShopLine(shopId, "refused")) end
    refused[key] = nil

    local talk = { shop = shopId }
    talks[source] = talk
    return Success({
        name = getNpcName(shop),
        text = getShopLine(shopId, "greet"),
        options = buildMenuOptions(shop, talk),
        labels = { send = locale("meet_send"), back = locale("meet_back") },
    })
end

local function leaveTalk(source)
    local had = talks[source]
    talks[source] = nil
    return Success({ text = had and getShopLine(had.shop, "bye") or "", close = true })
end

local function runCheckup(source, shop, talk)
    if not shop.checkup or talk.diagnosis then return Fail(locale("error_invalid_action")) end

    local price = math.floor(tonumber(shop.checkup.price) or 0)
    if price > 0 then
        local account = getAccount(shop)
        if not hasMoney(source, account, price) or not Framework.Server.RemovePlayerMoney(source, account, price) then
            return Success({ text = getShopLine(talk.shop, "no_money"), options = buildMenuOptions(shop, talk), result = "no_money" })
        end
        trackSpend(source, talk.shop, price)
    end

    local found = {}
    talk.diagnosis = {}
    for id, cfg in pairs(GetSettings("substances")) do
        if GetRecord(source, id).addicted then
            talk.diagnosis[id] = true
            found[#found + 1] = locale(cfg.label)
        end
    end
    table.sort(found)

    local text = #found > 0 and getShopLine(talk.shop, "checkup_found", table.concat(found, ", ")) or getShopLine(talk.shop, "checkup_clean")
    return Success({ text = text, options = buildMenuOptions(shop, talk) })
end

local function pickGroup(shop, talk, group)
    local found = false
    for _, row in ipairs(shop.items or {}) do
        if row.group == group and canAsk(shop, talk, row) then found = true break end
    end
    if not found then return Fail(locale("error_shop_item")) end

    clearDeal(talk)
    return Success({
        text = DealerLine(getLocaleOr("shopnpc_which_" .. group .. "_1", "") ~= "" and ("shopnpc_which_" .. group) or "shopnpc_which"),
        options = buildGroupOptions(shop, talk, group),
    })
end

local function pickItem(shop, talk, index)
    local row = (shop.items or {})[index]
    if not row or not canAsk(shop, talk, row) then return Fail(locale("error_shop_item")) end

    local cfg = getHaggleConfig(shop)
    talk.row = row
    talk.total = math.floor(tonumber(row.price) or 0)
    talk.locked = false
    -- One haggle per item for the whole conversation, so going back and re-picking doesn't refill patience or re-roll the minimum
    talk.haggles = talk.haggles or {}
    talk.haggles[row.item] = talk.haggles[row.item] or Negotiation.open({
        item = row.item,
        basePrice = talk.total,
        minFactor = cfg.minFactor,
        insultFactor = cfg.insultFactor,
    }, math.random(), cfg.patience)
    talk.haggle = talk.haggles[row.item]

    return Success({ text = getShopLine(talk.shop, "item", locale("item_" .. row.item), talk.total), options = buildDealOptions(talk) })
end

local function makeOffer(source, shop, talk, value)
    if talk.locked then return Fail(locale("error_offer_locked")) end

    if value == nil then
        return Success({ text = getShopLine(talk.shop, "offer_prompt"), offer = { total = talk.total } })
    end

    local total = tonumber(value)
    if not total or total ~= math.floor(total) or total < 1 or total > MAX_OFFER then return Fail(locale("error_invalid_action")) end
    total = math.tointeger(total)

    local result
    talk.haggle, result = Negotiation.offer(talk.haggle, 1, total)

    if result == "accept" then
        talk.total = total
        talk.locked = true
        return sellItem(source, shop, talk, total)
    end

    if result == "counter" then
        talk.total = talk.haggle.counterTotal
        return Success({ text = getShopLine(talk.shop, "counter", talk.total), options = buildDealOptions(talk), result = "counter" })
    end

    if result == "insult" then
        return Success({ text = getShopLine(talk.shop, "insult"), options = buildDealOptions(talk), result = "insult" })
    end

    refused[getCharacterKey(source)] = os.time() + math.floor(getHaggleConfig(shop).cooldownMinutes * 60)
    talks[source] = nil
    return Success({ text = getShopLine(talk.shop, "angry"), close = true, result = "angry" })
end

local function chooseShopOption(source, option, value)
    if option == "leave" then return leaveTalk(source) end

    local talk, shop = getCurrentTalk(source)
    if not talk then return shop end

    local now = GetGameTimer()
    if now - (lastOption[source] or 0) < OPTION_COOLDOWN_MS then return Fail(locale("error_too_fast")) end
    lastOption[source] = now

    if option == "back" then
        clearDeal(talk)
        return Success({ text = getShopLine(talk.shop, "back"), options = buildMenuOptions(shop, talk) })
    end

    if option == "checkup" then return runCheckup(source, shop, talk) end

    if type(option) == "string" and option:sub(1, 6) == "group:" then return pickGroup(shop, talk, option:sub(7)) end
    if type(option) == "string" and option:sub(1, 5) == "item:" then return pickItem(shop, talk, tonumber(option:sub(6))) end

    if not talk.row then return Fail(locale("error_invalid_action")) end

    if option == "pay" then return sellItem(source, shop, talk, talk.total) end
    if option ~= "offer" then return Fail(locale("error_invalid_action")) end

    return makeOffer(source, shop, talk, value)
end

local function onPlayerDropped()
    talks[source] = nil
    lastOption[source] = nil
end

lib.callback.register("hype-addictions:server:shop-buy", buyFromShop)
lib.callback.register("hype-addictions:server:shop-talk", startShopTalk)
lib.callback.register("hype-addictions:server:shop-option", chooseShopOption)

AddEventHandler("playerDropped", onPlayerDropped)
