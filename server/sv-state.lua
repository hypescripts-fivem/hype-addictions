local Addiction <const> = require "shared.logic.addiction"
Treatment = require "shared.logic.treatment"

local states = {}

local function decodeJson(value)
    if type(value) ~= "string" then return value end
    local ok, decoded = pcall(json.decode, value)
    return ok and decoded or nil
end

--- The legal treatment of a substance: from the alphabetically first legal medicine for it
local function getLegalMedicine(substance)
    local medicines = GetSettings("medicines")
    local names = {}
    for name, medicine in pairs(medicines) do
        if medicine.kind == "legal" and medicine.substance == substance and type(medicine.legal) == "table" then
            names[#names + 1] = name
        end
    end

    if #names == 0 then return nil end
    table.sort(names)
    return medicines[names[1]].legal
end

local function getTreatmentIntensity(substance, record)
    local medicine = getLegalMedicine(substance)
    if not medicine then return 1 end
    return Treatment.intensity(record, medicine)
end

local function tickTreatment(substance, record, minutes)
    local medicine = getLegalMedicine(substance)
    if not medicine then return record end
    return Treatment.tick(record, medicine, minutes)
end

local function tickRecord(substance, record, cfg, minutes)
    Addiction.tick(record, cfg, minutes)
    tickTreatment(substance, record, minutes)
end

--- Converts a database value to a boolean (MySQL returns tinyint columns as numbers).
---@param value any
---@return boolean
function ToBoolean(value)
    return value == true or value == 1
end

--- Builds an addiction record from a hype_addictions row.
---@param row table
---@return table record
function RecordFromRow(row)
    local record = Addiction.new()
    record.puffs = tonumber(row.puffs) or 0
    record.addicted = ToBoolean(row.addicted)
    record.level = tonumber(row.level) or 0
    record.excess = tonumber(row.excess) or 0

    local treatment = decodeJson(row.treatment)
    if type(treatment) == "table" and tonumber(treatment.doses) then
        record.treatment = { doses = math.floor(tonumber(treatment.doses)), elapsed = tonumber(treatment.elapsed) or 0 }
    end

    return record
end

local function loadState(source)
    local identifier = Framework.Server.GetPlayerIdentifier(source)
    if not identifier then return nil end

    local state = {
        identifier = identifier,
        name = Framework.Server.GetCharacterName(source) or GetPlayerName(source) or identifier,
        records = {},
        dirty = {},
    }

    local ok, rows = pcall(MySQL.query.await, "SELECT substance, puffs, addicted, level, excess, treatment FROM hype_addictions WHERE identifier = ?", { identifier })
    if not ok then
        Debug("error", "could not load addictions of %s: %s", identifier, tostring(rows))
        rows = {}
    end

    for _, row in ipairs(rows or {}) do
        state.records[row.substance] = RecordFromRow(row)
    end

    states[source] = state
    Debug("info", "loaded addictions of player %s (%s)", source, identifier)
    return state
end

local function getState(source)
    return states[source] or loadState(source)
end

local function buildStateList(state)
    local substances = GetSettings("substances")
    local list = {}

    for id, cfg in pairs(substances) do
        local record = state.records[id]

        if record and record.addicted then
            list[#list + 1] = {
                id = id,
                label = locale(cfg.label),
                addicted = true,
                level = record.level,
                tier = Addiction.withdrawalTier(record, cfg),
                overdosed = Addiction.isOverdosed(record, cfg),
                intensity = getTreatmentIntensity(id, record),
            }
        end
    end

    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function pushState(source)
    local state = states[source]
    if not state then return end

    TriggerClientEvent("hype-addictions:client:state", source, buildStateList(state))
end

local function buildSaveQueries(state)
    local queries = {}
    for substance in pairs(state.dirty) do
        local record = state.records[substance]

        queries[#queries + 1] = {
            query = "INSERT INTO hype_addictions (identifier, substance, puffs, addicted, level, excess, treatment, name) VALUES (?, ?, ?, ?, ?, ?, ?, ?) " ..
                "ON DUPLICATE KEY UPDATE puffs = VALUES(puffs), addicted = VALUES(addicted), level = VALUES(level), excess = VALUES(excess), " ..
                "treatment = VALUES(treatment), name = VALUES(name)",
            values = {
                state.identifier,
                substance,
                record.puffs,
                record.addicted and 1 or 0,
                record.level,
                record.excess or 0,
                record.treatment and json.encode(record.treatment) or nil,
                state.name,
            },
        }
    end

    return queries
end

--- Returns the player's record for a substance, creating an empty one if needed.
---@param source number The player's server id.
---@param substance string
---@return table record
function GetRecord(source, substance)
    local state = getState(source)
    if not state then return Addiction.new() end

    if not state.records[substance] then
        state.records[substance] = Addiction.new()
    end

    return state.records[substance]
end

--- The loaded states of all online players, keyed by server id.
---@return table<number, table>
function GetOnlineStates()
    return states
end

--- Stores a changed record, marks it for saving and sends the new state to the player.
---@param source number The player's server id.
---@param substance string
---@param record table
function UpdateRecord(source, substance, record)
    local state = getState(source)
    if not state then return end

    state.records[substance] = record
    state.dirty[substance] = true
    pushState(source)
end

--- Saves the player's changed records.
---@param source number The player's server id.
---@return boolean saved true when nothing was pending or the save went through
function SaveState(source)
    local state = states[source]
    if not state or not next(state.dirty) then return true end

    -- Swap the dirty set out before yielding, so changes made during the save stay marked for the next one
    local queries = buildSaveQueries(state)
    local dirty = state.dirty
    state.dirty = {}

    local ok, err = pcall(MySQL.transaction.await, queries)
    if not ok or err == false then
        for substance in pairs(dirty) do state.dirty[substance] = true end
        print(("^1[hype-addictions] could not save addictions of %s: %s^0"):format(state.identifier, tostring(err)))
        return false
    end
    return true
end

local function unloadState(source)
    if not SaveState(source) then SaveState(source) end -- one retry; the error is printed either way
    states[source] = nil
end

--- Adds columns introduced after the first release to existing databases
function MigrateStateSchema()
    if not pcall(MySQL.query.await, "SELECT excess FROM hype_addictions LIMIT 0") then
        pcall(MySQL.query.await, "ALTER TABLE hype_addictions ADD COLUMN excess FLOAT NOT NULL DEFAULT 0")
    end
end

--- Loads and pushes the state of every player already online (resource restart).
function LoadOnlinePlayers()
    for _, playerId in ipairs(GetPlayers()) do
        local source = tonumber(playerId)
        if source and Framework.Server.GetPlayerIdentifier(source) then
            loadState(source)
            pushState(source)
        end
    end
end

local function buildSnapshot(record, cfg)
    return ("%s:%d:%s:%s"):format(
        Addiction.withdrawalTier(record, cfg),
        math.floor(record.level),
        tostring(Addiction.isOverdosed(record, cfg)),
        record.treatment and record.treatment.doses or 0
    )
end

local function tickAll(minutes)
    local substances = GetSettings("substances")

    for source, state in pairs(states) do
        local changed = false

        for id, record in pairs(state.records) do
            local cfg = substances[id]

            if cfg and (record.addicted or record.excess > 0 or record.treatment) then
                local before = buildSnapshot(record, cfg)

                tickRecord(id, record, cfg, minutes)

                state.dirty[id] = true
                if buildSnapshot(record, cfg) ~= before then changed = true end
            end
        end

        if changed then pushState(source) end
    end
end

local function saveAllStates()
    local sources = {}
    for source in pairs(states) do sources[#sources + 1] = source end

    for _, source in ipairs(sources) do
        local saved, saveErr = pcall(SaveState, source)
        if not saved then Debug("error", "save failed for %s: %s", source, tostring(saveErr)) end
    end
end

local function runTickLoop()
    local lastSave = os.time()

    while true do
        local general = GetSettings("general")
        local seconds = math.max(5, tonumber(general.tickSeconds) or 60)

        Wait(seconds * 1000)

        local ok, err = pcall(tickAll, seconds / 60)
        if not ok then Debug("error", "tick failed: %s", tostring(err)) end

        if os.time() - lastSave >= (tonumber(general.saveMinutes) or 5) * 60 then
            lastSave = os.time()
            saveAllStates()
        end
    end
end

local function getOwnState(source)
    local state = getState(source)
    return state and buildStateList(state) or {}
end

local function onPlayerLoaded(playerId)
    -- The loaded event can be re-sent by the client: keep the live state of the same character instead of reloading
    -- an older copy from the database (that would undo recent puffs and clear an overdose)
    local current = states[playerId]
    if current and current.identifier == Framework.Server.GetPlayerIdentifier(playerId) then
        return pushState(playerId)
    end

    if current then unloadState(playerId) end
    if loadState(playerId) then pushState(playerId) end
end

local function onPlayerDropped()
    unloadState(source)
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end

    local queries = {}
    for _, state in pairs(states) do
        if next(state.dirty) then
            for _, query in ipairs(buildSaveQueries(state)) do queries[#queries + 1] = query end
        end
    end

    if #queries > 0 then MySQL.transaction(queries) end
end

local function onSettingsChanged(section)
    if section ~= "substances" and section ~= "medicines" then return end

    for source in pairs(states) do
        pushState(source)
    end
end

lib.callback.register("hype-addictions:server:get-state", getOwnState)

AddEventHandler("hype-addictions:server:player-loaded", onPlayerLoaded)
AddEventHandler("hype-addictions:server:player-unloaded", unloadState)
AddEventHandler("playerDropped", onPlayerDropped)
AddEventHandler("onResourceStop", onResourceStop)
AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)

CreateThread(runTickLoop)

if Config.Debug then
    local DEBUG_FIELDS <const> = { puffs = true, addicted = true, level = true, excess = true, treatment_elapsed = true }

    local function setRecordField(source, args)
        if source ~= 0 then return end

        local playerId, substance, field, value = tonumber(args[1]), args[2], args[3], tonumber(args[4])
        if not playerId or not GetSettings("substances")[substance] or not DEBUG_FIELDS[field] or not value then
            return print("usage: addictions_debug <playerId> <substance> <puffs|addicted|level|excess|treatment_elapsed> <value>")
        end

        local record = GetRecord(playerId, substance)
        if field == "addicted" then
            record.addicted = value ~= 0
        elseif field == "treatment_elapsed" then
            if not record.treatment then return print("no treatment in progress") end
            record.treatment.elapsed = value
        else
            record[field] = value
        end

        UpdateRecord(playerId, substance, record)
        print(("%s.%s = %s"):format(substance, field, value))
    end

    local function tickPlayer(source, args)
        if source ~= 0 then return end

        local playerId, minutes = tonumber(args[1]), tonumber(args[2])
        local state = playerId and states[playerId]
        if not state or not minutes then return print("usage: addictions_tick <playerId> <minutes>") end

        local substances = GetSettings("substances")
        for id, record in pairs(state.records) do
            local cfg = substances[id]
            if cfg then
                tickRecord(id, record, cfg, minutes)
                state.dirty[id] = true
            end
        end

        pushState(playerId)
        print(("ticked %s minutes"):format(minutes))
    end

    RegisterCommand("addictions_debug", setRecordField, true)
    RegisterCommand("addictions_tick", tickPlayer, true)
end
