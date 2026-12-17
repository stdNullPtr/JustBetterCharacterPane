-- Forever's Settings code keeps addons behind a taint barrier (Blizzard_SettingsInbound.lua). Categories and
-- Settings.RegisterInitializer cross it. The helpers that add a row from the addon's own code do not: the
-- game's settings search reads every page, and a page written by an addon taints the search.
--
-- The Settings window is not closed from here either: closing it commits settings and saves key bindings,
-- which must not run from an addon's call. Our window stands above it instead.
local _, ns = ...

local L, ControlPanel = ns.L, ns.ControlPanel

--- CreateSecureDelegate(fn) returns a caller that runs `fn` in secure code. Not every client has it.
--- Returns what was made and whether it went through the delegate.
local function make(create, ...)
    local delegate = ns.Global("CreateSecureDelegate")
    if type(delegate) == "function" then
        local ok, caller = pcall(delegate, create)
        local made = ok and type(caller) == "function" and caller(...) or nil
        if made ~= nil then
            return made, true
        end
        ns.log:warn("page", "CreateSecureDelegate made nothing: the row is made directly")
    end
    return create(...), false
end

local function build(api)
    local category = api.RegisterVerticalLayoutCategory(L.ADDON_NAME)

    local row, delegated
    local createButton = ns.Global("CreateSettingsButtonInitializer")
    local createHeader = ns.Global("CreateSettingsListSectionHeaderInitializer")
    if type(createButton) == "function" then
        local function open()
            ns.Safe(ControlPanel.show)
        end
        -- The last argument keeps the row out of the settings search: Blizzard's function adds
        -- the search words in the caller's own context.
        row, delegated = make(createButton, L.PAGE_LABEL, L.PAGE_BUTTON, open, L.PAGE_TIP, false)
    elseif type(createHeader) == "function" then
        row, delegated = make(createHeader, L.PAGE_NOTE)
    end
    if row then
        api.RegisterInitializer(category, row)
    end
    api.RegisterAddOnCategory(category)

    ns.log:info(
        "page",
        "settings page registered with %s%s",
        type(createButton) == "function" and "a button" or (row and "a note" or "nothing on it"),
        delegated and ", made through the client's secure delegate" or ""
    )
end

ns.modules[#ns.modules + 1] = function()
    local api = ns.Global("Settings")
    local usable = api and api.RegisterVerticalLayoutCategory and api.RegisterInitializer and api.RegisterAddOnCategory
    if not usable then
        ns.log:warn("page", "the game's Settings functions are not the ones expected: no settings page")
        return
    end
    build(api)
end
