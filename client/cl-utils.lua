--- Spawns a frozen, invincible local ped that ignores the world (shopkeepers, NPCs).
---@param model string|number
---@param coords vector4
---@return number? ped
function CreateFrozenPed(model, coords)
    local ok, modelHash = pcall(lib.requestModel, model)
    if not ok then return nil end

    local ped = CreatePed(4, modelHash, coords.x, coords.y, coords.z, coords.w, false, true)
    SetEntityHeading(ped, coords.w)
    SetEntityAsMissionEntity(ped, true, true)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetPedDiesWhenInjured(ped, false)
    SetPedCanPlayAmbientAnims(ped, true)
    SetPedCanRagdollFromPlayerImpact(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(modelHash)

    return ped
end

--- Deletes a ped created with CreateFrozenPed.
---@param ped number?
---@return nil
function RemoveFrozenPed(ped)
    if ped and DoesEntityExist(ped) then DeletePed(ped) end
end

--- Creates a short range map blip at the coords.
---@param label string
---@param sprite number
---@param color number
---@param scale number
---@param coords vector3
---@return number blip
function CreateMapBlip(label, sprite, color, scale, coords)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, sprite)
    SetBlipColour(blip, color)
    SetBlipScale(blip, scale)
    SetBlipAsShortRange(blip, true)

    BeginTextCommandSetBlipName("STRING")
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(blip)

    return blip
end

--- Turns the GPS route to a blip on or off.
---@param blip number?
---@param enabled boolean
---@param color number? Route colour.
---@return nil
function SetMapBlipRoute(blip, enabled, color)
    if not blip or not DoesBlipExist(blip) then return end

    SetBlipRoute(blip, enabled)
    if enabled and color then SetBlipRouteColour(blip, color) end
end

--- Removes a blip created with CreateMapBlip.
---@param blip number?
---@return nil
function RemoveMapBlip(blip)
    if blip and DoesBlipExist(blip) then RemoveBlip(blip) end
end
