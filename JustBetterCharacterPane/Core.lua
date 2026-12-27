local ADDON_NAME, ns = ...

local L = ns.L

local DB_VERSION = 1
local LOG_CAPACITY = 500
-- A development build logs every tooltip request, about 500 lines an hour in a city.
local DEV_LOG_CAPACITY = 10000

local DEFAULT_SETTINGS = {
    showItemLevel = true,
    showEnchant = true,
    showAverage = true,
    showGearScore = true,
    showTooltip = true,
    showItemTooltip = true,
    showBagLevel = true,
    flagMissing = true,
    -- Below the level cap gear is replaced too fast to enchant, so the marker stays off there.
    flagBelowMaxLevel = false,
    -- "level" colours by how high the item is for the wearer's level, "quality" by the item's quality.
    levelColor = "level",
    fontSize = 10,
    minimapButton = true,
    -- Degrees, counter-clockwise from the minimap's right. Blizzard's own buttons leave the lower left free.
    minimapAngle = 225,
}
ns.defaultSettings = DEFAULT_SETTINGS

local frame = CreateFrame("Frame")
local handlers = {}

frame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    for i = 1, #list do
        ns.Safe(list[i], ...)
    end
end)

function ns.On(event, handler)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        frame:RegisterEvent(event)
    end
    list[#list + 1] = handler
end

function ns.Global(name)
    return rawget(_G, name)
end

function ns.Print(message, ...)
    if select("#", ...) > 0 then
        message = message:format(...)
    end
    print(L.CHAT_PREFIX .. message)
end

function ns.ShowTooltip(owner, anchor, title, ...)
    local tooltip = ns.Global("GameTooltip")
    if not tooltip then
        return
    end
    -- The gold of a tooltip's body text.
    local color = ns.Global("NORMAL_FONT_COLOR")
    local red, green, blue = 1, 0.82, 0
    if color and color.r and color.g and color.b then
        red, green, blue = color.r, color.g, color.b
    end
    tooltip:SetOwner(owner, anchor)
    tooltip:SetText(title, 1, 1, 1)
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line then
            tooltip:AddLine(line, red, green, blue, true)
        end
    end
    tooltip:Show()
end

function ns.HideTooltip()
    local tooltip = ns.Global("GameTooltip")
    if tooltip then
        tooltip:Hide()
    end
end

-- The addon runs inside Blizzard's own update calls, and an error of ours must not surface there.
local seenErrors = {}

local function onError(message)
    message = tostring(message)
    if not seenErrors[message] then
        seenErrors[message] = true
        if ns.log then
            ns.log:error("core", "%s\n%s", message, debugstack(2, 6, 0))
        end
    end
end

function ns.Safe(fn, ...)
    return xpcall(fn, onError, ...)
end

local commands = {}
local commandOrder = {}

function ns.Command(name, help, handler)
    commands[name] = { help = help, run = handler }
    commandOrder[#commandOrder + 1] = name
end

function ns.CommandHelp()
    local help = {}
    for i = 1, #commandOrder do
        help[i] = commands[commandOrder[i]].help
    end
    return help
end

local function showHelp()
    ns.Print(L.HELP_HEADER)
    for _, help in ipairs(ns.CommandHelp()) do
        print("  " .. help)
    end
end

local function onSlash(input)
    local name, rest = input:match("^(%S+)%s*(.*)$")
    local command = name and commands[name:lower()]
    if command then
        ns.Safe(command.run, rest)
    elseif not name and ns.ControlPanel then
        ns.Safe(ns.ControlPanel.toggle)
    else
        showHelp()
    end
end

ns.modules = {}

local function start()
    JustBetterCharacterPaneDB = JustBetterCharacterPaneDB or {}
    local db = JustBetterCharacterPaneDB
    db.version = db.version or DB_VERSION
    db.log = db.log or {}
    db.settings = db.settings or {}
    for key, value in pairs(DEFAULT_SETTINGS) do
        if db.settings[key] == nil then
            db.settings[key] = value
        end
    end
    -- Left by versions that had a switch per slot.
    db.settings.slots = nil
    ns.db = db
    local version = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?"
    ns.isDevBuild = version:find("dev", 1, true) ~= nil
    ns.log = ns.Log.new(db.log, ns.isDevBuild and DEV_LOG_CAPACITY or LOG_CAPACITY, GetServerTime)
    local _, build, _, interface = GetBuildInfo()
    ns.log:info("core", "loaded %s on build %s interface %s locale %s", version, build, interface, GetLocale())

    ns.Command("options", L.HELP_OPTIONS, function()
        ns.ControlPanel.toggle()
    end)
    ns.Command("help", L.HELP_HELP, showHelp)
    ns.Command("log", L.HELP_LOG, function(rest)
        local lines = ns.log:tail(tonumber(rest) or 10)
        if #lines == 0 then
            ns.Print(L.LOG_EMPTY)
        end
        for i = 1, #lines do
            print(lines[i])
        end
    end)

    for i = 1, #ns.modules do
        ns.Safe(ns.modules[i])
    end
end

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON_NAME then
        return
    end
    SLASH_JUSTBETTERCHARACTERPANE1 = "/jbcp"
    SLASH_JUSTBETTERCHARACTERPANE2 = "/justbettercharacterpane"
    SlashCmdList.JUSTBETTERCHARACTERPANE = onSlash
    start()
end)
