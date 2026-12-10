local Addiction <const> = require "shared.logic.addiction"

local MAX_NAME <const> = 24
local MAX_SMS <const> = 160
local MAX_CONTACTS <const> = 100
local SMS_GAP_MS <const> = 700

local progress = {}
local books = {}
local typedDealers = {}
local lastSms = {}

local function toDigits(value)
    if type(value) == "number" then return tostring(math.floor(value)) end
    return type(value) == "string" and (value:gsub("%D", "")) or ""
end

local function formatPhoneNumber(number)
    if #number == 7 then return number:sub(1, 3) .. "-" .. number:sub(4) end
    return number
end

local function getUnlocks()
    return GetSettings("dealers").unlocks or {}
end

local function findDealerByDigits(number)
    if number == "" then return nil end
    for id, dealer in pairs(GetSettings("dealers").list or {}) do
        if toDigits(dealer.number) == number then return id, dealer end
    end
end

local function getIdentifier(source)
    return Framework.Server.GetPlayerIdentifier(source)
end

local function getProgressValues(key)
    if progress[key] then return progress[key] end

    local values = {}
    local ok, rows = pcall(MySQL.query.await, "SELECT name, value FROM hype_addictions_progress WHERE identifier = ?", { key })
    for _, row in ipairs(ok and rows or {}) do values[row.name] = tonumber(row.value) or 0 end
    progress[key] = values
    return values
end

local function getProgress(source, name)
    local key = getIdentifier(source)
    if not key then return 0 end
    return getProgressValues(key)[name] or 0
end

local function hasTypedDealer(serial, dealerId)
    return typedDealers[serial] ~= nil and typedDealers[serial][dealerId] == true
end

--- Puts the configured start contacts in a phone book the first time the phone is seen
local function seedStartContacts(serial, book)
    local seededOk, inserted = pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_phone_seeded (serial) VALUES (?)", { serial })
    if seededOk and inserted ~= 1 then return end

    local list = GetSettings("dealers").list or {}
    for _, id in ipairs(getUnlocks().startContacts or {}) do
        local dealer = list[id]
        local number = dealer and toDigits(dealer.number) or ""
        if number ~= "" and not book[number] then
            book[number] = dealer.name
            if seededOk then
                MySQL.insert("INSERT IGNORE INTO hype_addictions_phone_contacts (serial, number, name) VALUES (?, ?, ?)", { serial, number, dealer.name })
            end
        end
    end
end

local function getBook(serial)
    if books[serial] then return books[serial] end

    local book = {}
    local ok, rows = pcall(MySQL.query.await, "SELECT number, name FROM hype_addictions_phone_contacts WHERE serial = ?", { serial })
    for _, row in ipairs(ok and rows or {}) do book[row.number] = row.name end
    seedStartContacts(serial, book)

    books[serial] = book
    return book
end

local function getSmsConversations(sim)
    local list = {}
    local ok, rows = pcall(MySQL.query.await,
        "SELECT sender, receiver, text, is_read, UNIX_TIMESTAMP(created_at) AS at FROM hype_addictions_sms WHERE sender = ? OR receiver = ? ORDER BY id DESC LIMIT 300",
        { sim, sim })

    for _, row in ipairs(ok and rows or {}) do
        local incoming = row.receiver == sim
        local other = incoming and row.sender or row.receiver
        local entry = list[other]
        if not entry then
            entry = { last = row.text, at = math.floor(tonumber(row.at) or 0), unread = 0 }
            list[other] = entry
        end
        if incoming and not ToBoolean(row.is_read) then entry.unread = entry.unread + 1 end
    end
    return list
end

local function addDealerContacts(source, serial, book, list, seen)
    for id, dealer in pairs(GetSettings("dealers").list or {}) do
        local number = toDigits(dealer.number)
        local saved = number ~= "" and book[number] ~= nil
        local info = DealerContactInfo(source, id)
        if saved or (info.last or "") ~= "" or hasTypedDealer(serial, id) then
            list[#list + 1] = {
                id = id,
                kind = "dealer",
                name = saved and book[number] or dealer.name,
                number = dealer.number or "",
                saved = saved,
                unread = info.unread or 0,
                last = info.last or "",
                lastAt = info.lastAt,
                blocked = info.blocked == true,
                area = dealer.area,
                rating = info.rating,
                canRate = info.canRate == true,
            }
            if number ~= "" then seen[number] = true end
        end
    end
end

local function addSmsContacts(source, book, list, seen)
    local sim = toDigits(GetPhoneSim(source))
    if sim == "" then return end

    MySQL.update("UPDATE hype_addictions_sms SET delivered = 1 WHERE receiver = ? AND delivered = 0", { sim })

    for other, conversation in pairs(getSmsConversations(sim)) do
        if not seen[other] and not findDealerByDigits(other) then
            seen[other] = true
            list[#list + 1] = {
                id = "sms:" .. other,
                kind = "player",
                name = book[other] or formatPhoneNumber(other),
                number = formatPhoneNumber(other),
                saved = book[other] ~= nil,
                unread = conversation.unread,
                last = conversation.last,
                lastAt = conversation.at,
                blocked = false,
            }
        end
    end
end

local function addSavedContacts(book, list, seen)
    for number, name in pairs(book) do
        if not seen[number] and not findDealerByDigits(number) then
            list[#list + 1] = {
                id = "sms:" .. number, kind = "player", name = name, number = formatPhoneNumber(number),
                saved = true, unread = 0, last = "", blocked = false,
            }
        end
    end
end

local function getNameOnPhone(target, number)
    local serial = GetPhoneSerial(target)
    return serial and getBook(serial)[number] or formatPhoneNumber(number)
end

local function parseSmsNumber(id)
    local number = type(id) == "string" and id:match("^sms:(%d+)$")
    if not number or #number > 16 then return nil end
    return number
end

local function resolveEntry(source, number)
    local serial = GetPhoneSerial(source)
    local book = serial and getBook(serial) or {}
    local dealerId, dealer = findDealerByDigits(number)
    if dealerId and dealer then return dealerId, book[number] or dealer.name, "dealer" end
    return "sms:" .. number, book[number] or formatPhoneNumber(number), "player"
end

---@param source number
---@param name string progress counter
---@param amount number
---@return number value the new value, 0 without an identifier
function AddProgress(source, name, amount)
    local key = getIdentifier(source)
    if not key then return 0 end

    local values = getProgressValues(key)
    values[name] = (values[name] or 0) + amount
    MySQL.insert("INSERT INTO hype_addictions_progress (identifier, name, value) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE value = value + VALUES(value)",
        { key, name, amount })
    return values[name]
end

--- Returns the doc dealer the first time this hint kind is claimed, nil afterwards
---@param source number
---@param kind string
---@return table? dealer
function ClaimDocHint(source, kind)
    local doc = getUnlocks().doc or {}
    local dealer = doc.dealer and GetSettings("dealers").list[doc.dealer]
    if not dealer or not dealer.number then return nil end
    if getProgress(source, "doc_hint_" .. kind) > 0 then return nil end

    AddProgress(source, "doc_hint_" .. kind, 1)
    return dealer
end

---@param source number
---@return number tier the worst withdrawal tier over all substances
function GetWorstWithdrawalTier(source)
    local state = GetOnlineStates()[source]
    if not state then return 0 end

    local worst = 0
    for id, cfg in pairs(GetSettings("substances")) do
        local record = state.records[id]
        if record then worst = math.max(worst, Addiction.withdrawalTier(record, cfg)) end
    end
    return worst
end

--- Rex's line about the dealer numbers the player's deal count has earned
---@param source number
---@return string
function GetRexIntroductions(source)
    local deals = getProgress(source, "deals")
    local list = GetSettings("dealers").list or {}
    local steps = lib.table.deepclone(getUnlocks().rex or {})
    table.sort(steps, function(a, b) return a.deals < b.deals end)

    local earned, nextStep = {}, nil
    for _, step in ipairs(steps) do
        local dealer = list[step.dealer]
        if dealer and dealer.number then
            if deals >= step.deals then
                earned[#earned + 1] = ("%s: %s"):format(dealer.name, dealer.number)
            elseif not nextStep then
                nextStep = step
            end
        end
    end

    if #earned == 0 then
        return DealerLine("npc_contacts_none", nextStep and (nextStep.deals - deals) or 0)
    end

    local numbers = table.concat(earned, ", ")
    Notify(source, locale("notify_numbers_learned", numbers), "inform", 15000)
    return DealerLine(nextStep and "npc_contacts_give" or "npc_contacts_all", numbers)
end

---@param source number
---@param dealerId string
---@return boolean
function DoesPhoneKnowDealer(source, dealerId)
    local serial = GetPhoneSerial(source)
    local dealer = (GetSettings("dealers").list or {})[dealerId]
    if not serial or not dealer then return false end

    if hasTypedDealer(serial, dealerId) then return true end
    if getBook(serial)[toDigits(dealer.number)] then return true end
    return (DealerContactInfo(source, dealerId).last or "") ~= ""
end

--- Dealers and SMS conversations shown in the phone's contact list, sorted by name
---@param source number
---@return table[]
function BuildPhoneContacts(source)
    local serial = GetPhoneSerial(source)
    if not serial then return {} end

    local book = getBook(serial)
    local list, seen = {}, {}
    addDealerContacts(source, serial, book, list, seen)
    addSmsContacts(source, book, list, seen)
    addSavedContacts(book, list, seen)

    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

---@param source number
---@param id string "sms:<number>"
---@return table thread messages and replies
function GetSmsThread(source, id)
    local other = parseSmsNumber(id)
    local sim = toDigits(GetPhoneSim(source))
    if not other or sim == "" or not GetPhoneSerial(source) then return { messages = {}, replies = {} } end

    local ok, rows = pcall(MySQL.query.await,
        "SELECT sender, text, delivered, is_read FROM (SELECT id, sender, text, delivered, is_read FROM hype_addictions_sms WHERE (sender = ? AND receiver = ?) OR (sender = ? AND receiver = ?) ORDER BY id DESC LIMIT 50) recent ORDER BY id ASC",
        { sim, other, other, sim })

    local messages = {}
    for _, row in ipairs(ok and rows or {}) do
        local mine = row.sender == sim
        messages[#messages + 1] = {
            from = mine and "me" or "them",
            text = row.text,
            status = mine and (ToBoolean(row.is_read) and "read" or ToBoolean(row.delivered) and "delivered" or "sent") or nil,
        }
    end

    MarkSmsRead(source, id)

    return { messages = messages, replies = {} }
end

--- Marks every message the other number sent to this phone as read and shows the sender the read receipt
---@param source number
---@param id string "sms:<number>"
---@return boolean
function MarkSmsRead(source, id)
    local other = parseSmsNumber(id)
    local sim = toDigits(GetPhoneSim(source))
    if not other or sim == "" or not GetPhoneSerial(source) then return false end

    local updated, count = pcall(MySQL.update.await, "UPDATE hype_addictions_sms SET is_read = 1, delivered = 1 WHERE sender = ? AND receiver = ? AND is_read = 0", { other, sim })
    if updated and (tonumber(count) or 0) > 0 then
        for target in pairs(GetOpenPhoneSources()) do
            if toDigits(GetPhoneSim(target)) == other then
                TriggerClientEvent("hype-addictions:client:phone-dealer-status", target, { dealer = "sms:" .. sim, status = "read" })
            end
        end
    end
    return updated == true
end

---@param source number
---@param id string "sms:<number>"
---@param text string
---@return table response Success / Fail
function SendSms(source, id, text)
    local other = parseSmsNumber(id)
    if not other or not IsPhoneOpen(source) then return Fail(locale("error_invalid_action")) end
    if not GetPhoneSerial(source) then return Fail(locale("error_phone_locked")) end -- open but still on the lock screen

    local sim = toDigits(GetPhoneSim(source))
    if sim == "" then return Fail(locale("error_no_sim")) end
    if other == sim then return Fail(locale("error_sms_self")) end
    if findDealerByDigits(other) then return Fail(locale("error_invalid_action")) end

    text = type(text) == "string" and TrimString(text) or ""
    local length = utf8.len(text)
    if text == "" or not length then return Fail(locale("error_invalid_action")) end
    if length > MAX_SMS then return Fail(locale("error_sms_long", MAX_SMS)) end

    local now = GetGameTimer()
    if now - (lastSms[source] or 0) < SMS_GAP_MS then return Fail(locale("error_too_fast")) end
    lastSms[source] = now

    if RollPhoneTipOff(source, GetSettings("dealers").vpnMessageRiskPercent) then
        local coords = GetEntityCoords(GetPlayerPed(source))
        TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", { x = coords.x, y = coords.y, z = coords.z })
    end

    local target = FindPhoneByNumber and FindPhoneByNumber(other) or nil
    local ok = pcall(MySQL.insert.await, "INSERT INTO hype_addictions_sms (sender, receiver, text, delivered) VALUES (?, ?, ?, ?)",
        { sim, other, text, target and 1 or 0 })
    if not ok then return Fail(locale("error_database")) end

    if target then
        if GetPhoneSerial(target) and toDigits(GetPhoneSim(target)) == other then
            TriggerClientEvent("hype-addictions:client:phone-message", target, {
                dealer = "sms:" .. sim, from = "them", text = text, name = getNameOnPhone(target, sim),
            })
        else
            Notify(target, locale("notify_sms", formatPhoneNumber(sim)), "inform")
        end
    end

    return Success({ status = target and "delivered" or "sent" })
end

local function saveContact(source, data)
    local serial = GetPhoneSerial(source)
    if not serial or type(data) ~= "table" then return Fail(locale("error_invalid_action")) end

    local name = type(data.name) == "string" and TrimString(data.name) or ""
    local length = utf8.len(name)
    if name == "" or not length or length > MAX_NAME then return Fail(locale("error_contact_name", MAX_NAME)) end

    local number = toDigits(data.number)
    if #number ~= 7 then return Fail(locale("error_contact_number")) end

    local book = getBook(serial)
    if not book[number] and TableSize(book) >= MAX_CONTACTS then return Fail(locale("error_contacts_full", MAX_CONTACTS)) end

    local ok = pcall(MySQL.query.await,
        "INSERT INTO hype_addictions_phone_contacts (serial, number, name) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)",
        { serial, number, name })
    if not ok then return Fail(locale("error_database")) end

    book[number] = name
    local id = resolveEntry(source, number)
    return Success({ contacts = BuildPhoneContacts(source), id = id })
end

local function deleteContact(source, data)
    local serial = GetPhoneSerial(source)
    local number = type(data) == "table" and toDigits(data.number) or ""
    if not serial or number == "" then return Fail(locale("error_invalid_action")) end

    pcall(MySQL.query.await, "DELETE FROM hype_addictions_phone_contacts WHERE serial = ? AND number = ?", { serial, number })
    getBook(serial)[number] = nil
    return Success({ contacts = BuildPhoneContacts(source) })
end

local function resolveNumber(source, data)
    local serial = GetPhoneSerial(source)
    local number = type(data) == "table" and toDigits(data.number) or ""
    if not serial then return Fail(locale("error_invalid_action")) end
    if #number ~= 7 then return Fail(locale("error_contact_number")) end
    if number == toDigits(GetPhoneSim(source)) then return Fail(locale("error_sms_self")) end

    local id, name, kind = resolveEntry(source, number)
    if kind == "dealer" then
        typedDealers[serial] = typedDealers[serial] or {}
        typedDealers[serial][id] = true
    end
    return Success({ id = id, name = name, kind = kind })
end

local function onPlayerDropped()
    lastSms[source] = nil
end

lib.callback.register("hype-addictions:server:phone-contact-save", saveContact)
lib.callback.register("hype-addictions:server:phone-contact-delete", deleteContact)
lib.callback.register("hype-addictions:server:phone-resolve", resolveNumber)

AddEventHandler("playerDropped", onPlayerDropped)
