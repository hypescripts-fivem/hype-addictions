---@diagnostic disable: duplicate-set-field
if Framework.Name ~= "es_extended" then return end

local ESX <const> = exports.es_extended:getSharedObject()

--- Whether the local player is dead.
---@return boolean
function Framework.Client.GetIsPlayerDead()
    local data = ESX.GetPlayerData()
    return data and data.dead == true or false
end

local function onPlayerLoaded()
    Wait(1500)
    TriggerEvent("hype-addictions:client:player-loaded")
end

local function onPlayerLogout()
    TriggerEvent("hype-addictions:client:player-unloaded")
end

local function onJobUpdated(job)
    TriggerEvent("hype-addictions:client:player-job-updated", job)
end

RegisterNetEvent("esx:playerLoaded", onPlayerLoaded)
RegisterNetEvent("esx:onPlayerLogout", onPlayerLogout)
RegisterNetEvent("esx:setJob", onJobUpdated)
