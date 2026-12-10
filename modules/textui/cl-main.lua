local Config <const> = require "config.config"

local PROVIDERS <const> = {
    {
        name = "jg-textui",
        show = function(text) exports["jg-textui"]:DrawText(text) end,
        hide = function() exports["jg-textui"]:HideText() end,
    },
    {
        name = "okokTextUI",
        show = function(text) exports["okokTextUI"]:Open(text, "lightblue", "left") end,
        hide = function() exports["okokTextUI"]:Close() end,
    },
    {
        name = "ps-ui",
        show = function(text) exports["ps-ui"]:DisplayText(text, "primary") end,
        hide = function() exports["ps-ui"]:HideText() end,
    },
    {
        name = "ox_lib",
        show = function(text) lib.showTextUI(text, { position = "left-center" }) end,
        hide = function() lib.hideTextUI() end,
    },
    {
        name = "qb-core",
        show = function(text) exports["qb-core"]:DrawText(text) end,
        hide = function() exports["qb-core"]:HideText() end,
    },
}

--- Returns the text UI provider to use, honouring Config.TextUI. Falls back to ox_lib, which is
--- always running as a dependency.
---@return { name: string, show: fun(text: string), hide: fun() }
local function getProvider()
    local fallback

    for _, entry in ipairs(PROVIDERS) do
        if Config.TextUI == entry.name then return entry end
        if entry.name == "ox_lib" then fallback = entry end
    end

    for _, entry in ipairs(PROVIDERS) do
        if GetResourceState(entry.name) == "started" then return entry end
    end

    return fallback
end

--- Shows a text hint on screen.
---@param text string
---@return nil
function Modules.Client.TextUI.ShowTextUI(text)
    getProvider().show(text)
end

--- Hides the text hint.
---@return nil
function Modules.Client.TextUI.HideTextUI()
    getProvider().hide()
end
