local Addiction <const> = require "shared.logic.addiction"

local MAX_NAME <const> = 24
local MAX_SMS <const> = 160
local MAX_CONTACTS <const> = 100
local SMS_GAP_MS <const> = 700

local function digits(value)
    if type(value) == "number" then return tostring(math.floor(value)) end
    return type(value) == "string" and (value:gsub("%D", "")) or ""
end

function FormatPhoneNumber(number)
    if #number == 7 then return number:sub(1, 3) .. "-" .. number:sub(4) end
    return number
end

local function unlocks()
    return GetSettings("dealers").unlocks or {}
end

local function dealerByDigits(number)
    if number == "" then return nil end
    for id, dealer in pairs(GetSettings("dealers").list or {}) do
        if digits(dealer.number) == number then return id, dealer end
    end
end

local progress = {}

local function identifier(source)
    return exports['hype-core']:GetPlayerIdentifier(source)
end

local function progressOf(key)
    if progress[key] then return progress[key] end

    local values = {}
    local ok, rows = pcall(MySQL.query.await, "SELECT name, value FROM hype_addictions_progress WHERE identifier = ?", { key })
    for _, row in ipairs(ok and rows or {}) do values[row.name] = tonumber(row.value) or 0 end
    progress[key] = values
    return values
end

function GetProgress(source, name)
    local key = identifier(source)
    if not key then return 0 end
    return progressOf(key)[name] or 0
end

function AddProgress(source, name, amount)
    local key = identifier(source)
    if not key then return 0 end

    local values = progressOf(key)
    values[name] = (values[name] or 0) + amount
    MySQL.insert("INSERT INTO hype_addictions_progress (identifier, name, value) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE value = value + VALUES(value)",
        { key, name, amount })
    return values[name]
end

function ClaimDocHint(source, kind)
    local doc = unlocks().doc or {}
    local dealer = doc.dealer and GetSettings("dealers").list[doc.dealer]
    if not dealer or not dealer.number then return nil end
    if GetProgress(source, "doc_hint_" .. kind) > 0 then return nil end

    AddProgress(source, "doc_hint_" .. kind, 1)
    return dealer
end

function WorstWithdrawalTier(source)
    local state = GetOnlineStates()[source]
    if not state then return 0 end

    local worst = 0
    for id, cfg in pairs(GetSettings("substances")) do
        local record = state.records[id]
        if record then worst = math.max(worst, Addiction.withdrawalTier(record, cfg)) end
    end
    return worst
end

function RexIntroductions(source)
    local deals = GetProgress(source, "deals")
    local list = GetSettings("dealers").list or {}
    local steps = lib.table.deepclone(unlocks().rex or {})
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

local books = {}
local typed = {}

local function bookOf(serial)
    if books[serial] then return books[serial] end

    local book = {}
    local ok, rows = pcall(MySQL.query.await, "SELECT number, name FROM hype_addictions_phone_contacts WHERE serial = ?", { serial })
    for _, row in ipairs(ok and rows or {}) do book[row.number] = row.name end

    local seededOk, inserted = pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_phone_seeded (serial) VALUES (?)", { serial })
    if not seededOk or inserted == 1 then
        local list = GetSettings("dealers").list or {}
        for _, id in ipairs(unlocks().startContacts or {}) do
            local dealer = list[id]
            local number = dealer and digits(dealer.number) or ""
            if number ~= "" and not book[number] then
                book[number] = dealer.name
                if seededOk then
                    MySQL.insert("INSERT IGNORE INTO hype_addictions_phone_contacts (serial, number, name) VALUES (?, ?, ?)", { serial, number, dealer.name })
                end
            end
        end
    end

    books[serial] = book
    return book
end

function PhoneKnowsDealer(source, dealerId)
    local serial = GetPhoneSerial(source)
    local dealer = (GetSettings("dealers").list or {})[dealerId]
    if not serial or not dealer then return false end

    if typed[serial] and typed[serial][dealerId] then return true end
    if bookOf(serial)[digits(dealer.number)] then return true end
    return (DealerContactInfo(source, dealerId).last or "") ~= ""
end

local function smsConversations(sim)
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

function BuildPhoneContacts(source)
    local serial = GetPhoneSerial(source)
    if not serial then return {} end

    local book = bookOf(serial)
    local list, seen = {}, {}

    for id, dealer in pairs(GetSettings("dealers").list or {}) do
        local number = digits(dealer.number)
        local saved = number ~= "" and book[number] ~= nil
        local info = DealerContactInfo(source, id)
        if saved or (info.last or "") ~= "" or (typed[serial] and typed[serial][id]) then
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

    local sim = digits(GetPhoneSim(source))
    if sim ~= "" then
        MySQL.update("UPDATE hype_addictions_sms SET delivered = 1 WHERE receiver = ? AND delivered = 0", { sim })

        for other, conversation in pairs(smsConversations(sim)) do
            if not seen[other] and not dealerByDigits(other) then
                seen[other] = true
                list[#list + 1] = {
                    id = "sms:" .. other,
                    kind = "player",
                    name = book[other] or FormatPhoneNumber(other),
                    number = FormatPhoneNumber(other),
                    saved = book[other] ~= nil,
                    unread = conversation.unread,
                    last = conversation.last,
                    lastAt = conversation.at,
                    blocked = false,
                }
            end
        end
    end

    for number, name in pairs(book) do
        if not seen[number] and not dealerByDigits(number) then
            list[#list + 1] = {
                id = "sms:" .. number, kind = "player", name = name, number = FormatPhoneNumber(number),
                saved = true, unread = 0, last = "", blocked = false,
            }
        end
    end

    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

local function nameOn(target, number)
    local serial = GetPhoneSerial(target)
    return serial and bookOf(serial)[number] or FormatPhoneNumber(number)
end

local lastSms = {}

local function smsTarget(source, id)
    local number = type(id) == "string" and id:match("^sms:(%d+)$")
    if not number or #number > 16 then return nil end
    return number
end

function SmsThread(source, id)
    local other = smsTarget(source, id)
    local sim = digits(GetPhoneSim(source))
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
function MarkSmsRead(source, id)
    local other = smsTarget(source, id)
    local sim = digits(GetPhoneSim(source))
    if not other or sim == "" or not GetPhoneSerial(source) then return false end

    local updated, count = pcall(MySQL.update.await, "UPDATE hype_addictions_sms SET is_read = 1, delivered = 1 WHERE sender = ? AND receiver = ? AND is_read = 0", { other, sim })
    if updated and (tonumber(count) or 0) > 0 then
        for target in pairs(GetOpenPhoneSources()) do
            if digits(GetPhoneSim(target)) == other then
                TriggerClientEvent("hype-addictions:client:phone-dealer-status", target, { dealer = "sms:" .. sim, status = "read" })
            end
        end
    end
    return updated == true
end

function SendSms(source, id, text)
    local other = smsTarget(source, id)
    if not other or not IsPhoneOpenServer(source) then return Fail(locale("error_invalid_action")) end
    if not GetPhoneSerial(source) then return Fail(locale("error_phone_locked")) end -- open but still on the lock screen

    local sim = digits(GetPhoneSim(source))
    if sim == "" then return Fail(locale("error_no_sim")) end
    if other == sim then return Fail(locale("error_sms_self")) end
    if dealerByDigits(other) then return Fail(locale("error_invalid_action")) end

    text = type(text) == "string" and TrimString(text) or ""
    local length = utf8.len(text)
    if text == "" or not length then return Fail(locale("error_invalid_action")) end
    if length > MAX_SMS then return Fail(locale("error_sms_long", MAX_SMS)) end

    local now = GetGameTimer()
    if now - (lastSms[source] or 0) < SMS_GAP_MS then return Fail(locale("error_too_fast")) end
    lastSms[source] = now

    if PhoneTipOff(source, GetSettings("dealers").vpnMessageRiskPercent) then
        local coords = GetEntityCoords(GetPlayerPed(source))
        TriggerClientEvent("hype-addictions:client:dispatch", source, "messaging", { x = coords.x, y = coords.y, z = coords.z })
    end

    local target = FindPhoneByNumber and FindPhoneByNumber(other) or nil
    local ok = pcall(MySQL.insert.await, "INSERT INTO hype_addictions_sms (sender, receiver, text, delivered) VALUES (?, ?, ?, ?)",
        { sim, other, text, target and 1 or 0 })
    if not ok then return Fail(locale("error_database")) end

    if target then
        if GetPhoneSerial(target) and digits(GetPhoneSim(target)) == other then
            TriggerClientEvent("hype-addictions:client:phone-message", target, {
                dealer = "sms:" .. sim, from = "them", text = text, name = nameOn(target, sim),
            })
        else
            Notify(target, locale("notify_sms", FormatPhoneNumber(sim)), "inform")
        end
    end

    return Success({ status = target and "delivered" or "sent" })
end

local function entryFor(source, number)
    local serial = GetPhoneSerial(source)
    local book = serial and bookOf(serial) or {}
    local dealerId, dealer = dealerByDigits(number)
    if dealerId and dealer then return dealerId, book[number] or dealer.name, "dealer" end
    return "sms:" .. number, book[number] or FormatPhoneNumber(number), "player"
end

lib.callback.register("hype-addictions:server:phone-contact-save", function(source, data)
    local serial = GetPhoneSerial(source)
    if not serial or type(data) ~= "table" then return Fail(locale("error_invalid_action")) end

    local name = type(data.name) == "string" and TrimString(data.name) or ""
    local length = utf8.len(name)
    if name == "" or not length or length > MAX_NAME then return Fail(locale("error_contact_name", MAX_NAME)) end

    local number = digits(data.number)
    if #number ~= 7 then return Fail(locale("error_contact_number")) end

    local book = bookOf(serial)
    if not book[number] then
        local count = 0
        for _ in pairs(book) do count = count + 1 end
        if count >= MAX_CONTACTS then return Fail(locale("error_contacts_full", MAX_CONTACTS)) end
    end

    local ok = pcall(MySQL.query.await,
        "INSERT INTO hype_addictions_phone_contacts (serial, number, name) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)",
        { serial, number, name })
    if not ok then return Fail(locale("error_database")) end

    book[number] = name
    local id = entryFor(source, number)
    return Success({ contacts = BuildPhoneContacts(source), id = id })
end)

lib.callback.register("hype-addictions:server:phone-contact-delete", function(source, data)
    local serial = GetPhoneSerial(source)
    local number = type(data) == "table" and digits(data.number) or ""
    if not serial or number == "" then return Fail(locale("error_invalid_action")) end

    pcall(MySQL.query.await, "DELETE FROM hype_addictions_phone_contacts WHERE serial = ? AND number = ?", { serial, number })
    bookOf(serial)[number] = nil
    return Success({ contacts = BuildPhoneContacts(source) })
end)

lib.callback.register("hype-addictions:server:phone-resolve", function(source, data)
    local serial = GetPhoneSerial(source)
    local number = type(data) == "table" and digits(data.number) or ""
    if not serial then return Fail(locale("error_invalid_action")) end
    if #number ~= 7 then return Fail(locale("error_contact_number")) end
    if number == digits(GetPhoneSim(source)) then return Fail(locale("error_sms_self")) end

    local id, name, kind = entryFor(source, number)
    if kind == "dealer" then
        typed[serial] = typed[serial] or {}
        typed[serial][id] = true
    end
    return Success({ id = id, name = name, kind = kind })
end)

AddEventHandler("playerDropped", function()
    lastSms[source] = nil
end)
