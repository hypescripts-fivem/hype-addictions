---@diagnostic disable: duplicate-set-field
if Framework.Name ~= "qb-core" then return end

local QBCore <const> = exports["qb-core"]:GetCoreObject()

--- Whether the local player is dead or in last stand.
---@return boolean
function Framework.Client.GetIsPlayerDead()
    local data = QBCore.Functions.GetPlayerData()
    local meta = data and data.metadata
    if not meta then return false end
    return meta.isdead == true or meta.inlaststand == true
end

local function onPlayerLoaded()
    Wait(1500)
    TriggerEvent("hype-addictions:client:player-loaded")
end

local function onPlayerUnload()
    TriggerEvent("hype-addictions:client:player-unloaded")
end

local function onJobUpdated(job)
    TriggerEvent("hype-addictions:client:player-job-updated", job)
end

RegisterNetEvent("QBCore:Client:OnPlayerLoaded", onPlayerLoaded)
RegisterNetEvent("QBCore:Client:OnPlayerUnload", onPlayerUnload)
RegisterNetEvent("QBCore:Client:OnJobUpdate", onJobUpdated)
