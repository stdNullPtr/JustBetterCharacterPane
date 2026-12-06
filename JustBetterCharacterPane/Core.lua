-- Start-up, saved data, event dispatch and slash commands.
local ADDON_NAME, ns = ...

local L = ns.L

local DB_VERSION = 1
local LOG_CAPACITY = 500

local DEFAULT_SETTINGS = {
    showItemLevel = true,
    showEnchant = true,
    -- The average item level of the worn gear: a section of the character pane's stats list,
    -- a figure beside the trinkets on the inspect window.
    showAverage = true,
    -- The red marker on an item that could be enchanted and is not. Shown with or without the
    -- enchant text.
    flagMissing = true,
    -- Below the level cap gear is replaced too fast to enchant, so the marker stays off there.
    flagBelowMaxLevel = false,
    -- What colours the item level: "level" (how high it is for the wearer's level, grey up to
    -- purple) or "quality" (the item's quality colour).
    levelColor = "level",
    fontSize = 10,
    -- Slot kind -> boolean, replacing an entry of Rules.defaults.
    slots = {},
}
--- What a setting is before the player changes it; the settings page offers these as defaults.
ns.defaultSettings = DEFAULT_SETTINGS

-- Events ---------------------------------------------------------------------------------------
-- One frame for the whole addon. Modules subscribe with ns.On; nothing polls.

local frame = CreateFrame("Frame")
local handlers = {}

frame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    for i = 1, #list do
        list[i](...)
    end
end)

--- Calls `handler(...)` with the event's arguments every time `event` fires.
function ns.On(event, handler)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        frame:RegisterEvent(event)
    end
    list[#list + 1] = handler
end

-- Globals --------------------------------------------------------------------------------------

--- A global that may not exist: a frame of a Blizzard addon that loads on demand, a text constant
--- of the game, a function another game version lacks. nil when it is not there.
function ns.Global(name)
    return rawget(_G, name)
end

-- Chat -----------------------------------------------------------------------------------------

function ns.Print(message, ...)
    if select("#", ...) > 0 then
        message = message:format(...)
    end
    print(L.CHAT_PREFIX .. message)
end

-- Errors ---------------------------------------------------------------------------------------
-- The addon runs inside Blizzard's own update calls. An error of ours must not surface there
-- again and again, so every entry point goes through ns.Safe: the error is logged once.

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

--- Calls `fn(...)`; an error is logged once per distinct message and does not propagate.
function ns.Safe(fn, ...)
    return xpcall(fn, onError, ...)
end

-- Slash commands -------------------------------------------------------------------------------

local commands = {}
local commandOrder = {}

--- Registers `/jbcp <name> [rest]`. `help` is the locale string shown by `/jbcp`.
function ns.Command(name, help, handler)
    commands[name] = { help = help, run = handler }
    commandOrder[#commandOrder + 1] = name
end

local function showHelp()
    ns.Print(L.HELP_HEADER)
    for i = 1, #commandOrder do
        print("  " .. commands[commandOrder[i]].help)
    end
end

local function onSlash(input)
    local name, rest = input:match("^(%S+)%s*(.*)$")
    local command = name and commands[name:lower()]
    if command then
        ns.Safe(command.run, rest)
    else
        showHelp()
    end
end

-- Start-up -------------------------------------------------------------------------------------

--- Modules register a start function; it runs once, after the saved data is ready.
ns.modules = {}

local function start()
    JustBetterCharacterPaneDB = JustBetterCharacterPaneDB or {}
    local db = JustBetterCharacterPaneDB
    db.version = db.version or DB_VERSION
    db.log = db.log or {}
    db.settings = db.settings or {}
    for key, value in pairs(DEFAULT_SETTINGS) do
        if db.settings[key] == nil then
            db.settings[key] = type(value) == "table" and {} or value
        end
    end
    ns.db = db
    ns.log = ns.Log.new(db.log, LOG_CAPACITY, GetServerTime)

    local version = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?"
    -- A development build records more (see Debug.lua). A release version has no "dev" in it.
    ns.isDevBuild = version:find("dev", 1, true) ~= nil
    local _, build, _, interface = GetBuildInfo()
    ns.log:info("core", "loaded %s on build %s interface %s locale %s", version, build, interface, GetLocale())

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
