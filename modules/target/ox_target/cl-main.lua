---@diagnostic disable: duplicate-set-field
if GetResourceState("ox_target") == "missing" then return end

local Config <const> = require "config.config"

local ox_target <const> = exports.ox_target
local zones = {}

--- Makes onSelect always receive the entity, like qb-target's action.
---@param options table[]
---@return table[]
local function fixOptions(options)
    for _, option in pairs(options) do
        local action = option.onSelect or option.action
        if action then
            option.onSelect = function(data)
                if type(data) == "table" then return action(data.entity) end
                return action(data)
            end
            option.action = nil
        end
    end

    return options
end

--- Adds target options to a local (non-networked) entity.
---@param entity number
---@param options table[]
---@return nil
function Modules.Client.Target.AddLocalEntity(entity, options)
    ox_target:addLocalEntity(entity, fixOptions(options))
end

--- Removes every target option of a local entity.
---@param entity number
---@return nil
function Modules.Client.Target.RemoveLocalEntity(entity)
    ox_target:removeLocalEntity(entity)
end

--- Adds a named box zone with target options.
---@param name string
---@param coords vector3
---@param size vector3
---@param heading number
---@param options table[]
---@return nil
function Modules.Client.Target.AddBoxZone(name, coords, size, heading, options)
    options = fixOptions(options or {})
    if not next(options) then return end

    zones[name] = ox_target:addBoxZone({
        coords = coords,
        size = size,
        rotation = heading,
        debug = Config.Debug,
        options = options,
    })
end

--- Removes a box zone by name.
---@param name string
---@return nil
function Modules.Client.Target.RemoveZone(name)
    local id = name and zones[name]
    if not id then return end

    ox_target:removeZone(id)
    zones[name] = nil
end

--- Adds target options to every player.
---@param options table[]
---@return nil
function Modules.Client.Target.AddGlobalPlayer(options)
    ox_target:addGlobalPlayer(fixOptions(options))
end

--- Removes global player options by name.
---@param names string[]
---@return nil
function Modules.Client.Target.RemoveGlobalPlayer(names)
    ox_target:removeGlobalPlayer(names)
end
