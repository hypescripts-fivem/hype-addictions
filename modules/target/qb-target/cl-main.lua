---@diagnostic disable: duplicate-set-field
if GetResourceState("qb-target") == "missing" then return end
if GetResourceState("ox_target") ~= "missing" then return end

local Config <const> = require "config.config"

local qb_target <const> = exports["qb-target"]
local labelsByName = {}
local entityLabels = {}

--- Maps ox style options (onSelect, name) to qb-target (action, label).
---@param options table[]
---@return table[]
local function fixOptions(options)
    for _, option in pairs(options) do
        local action = option.onSelect or option.action
        if action then
            option.action = function(data)
                if type(data) == "table" then return action(data.entity) end
                return action(data)
            end
            option.onSelect = nil
        end

        if option.name and option.label then labelsByName[option.name] = option.label end
    end

    return options
end

--- qb-target takes one distance per target, so the largest option distance is used.
---@param options table[]
---@return number
local function largestDistance(options)
    local largest
    for _, option in pairs(options) do
        if option.distance and (not largest or option.distance > largest) then largest = option.distance end
    end
    return largest or 2.0
end

--- Adds target options to a local (non-networked) entity.
---@param entity number
---@param options table[]
---@return nil
function Modules.Client.Target.AddLocalEntity(entity, options)
    options = fixOptions(options)
    qb_target:AddTargetEntity(entity, { options = options, distance = largestDistance(options) })

    local labels = entityLabels[entity] or {}
    for _, option in pairs(options) do labels[#labels + 1] = option.label end
    entityLabels[entity] = labels
end

--- Removes every target option of a local entity.
---@param entity number
---@return nil
function Modules.Client.Target.RemoveLocalEntity(entity)
    qb_target:RemoveTargetEntity(entity, entityLabels[entity] or {})
    entityLabels[entity] = nil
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

    qb_target:AddBoxZone(name, coords, size.x, size.y, {
        name = name,
        debugPoly = Config.Debug,
        heading = heading,
        minZ = coords.z - (size.z * 0.5),
        maxZ = coords.z + (size.z * 0.5),
    }, {
        options = options,
        distance = largestDistance(options),
    })
end

--- Removes a box zone by name.
---@param name string
---@return nil
function Modules.Client.Target.RemoveZone(name)
    if name then qb_target:RemoveZone(name) end
end

--- Adds target options to every player.
---@param options table[]
---@return nil
function Modules.Client.Target.AddGlobalPlayer(options)
    options = fixOptions(options)
    qb_target:AddGlobalPlayer({ options = options, distance = largestDistance(options) })
end

--- Removes global player options by name.
---@param names string[]
---@return nil
function Modules.Client.Target.RemoveGlobalPlayer(names)
    local labels = {}
    for index, name in ipairs(names) do labels[index] = labelsByName[name] or name end
    qb_target:RemoveGlobalPlayer(labels)
end
