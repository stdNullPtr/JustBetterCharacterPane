-- The addon's page in the game's Settings window (Options, AddOns): one button that opens the
-- control panel. The settings themselves are in the control panel, because Blizzard's Settings
-- window closes the character pane, where they take effect.
--
-- Forever's Settings code keeps addons behind a taint barrier (Blizzard_SettingsInbound.lua):
-- categories and the registration of a row cross it. So the row goes in with
-- Settings.RegisterInitializer, never through a helper that adds it to the page from the addon's
-- own code: the game's settings search reads every page, and a page an addon wrote taints the
-- search (another Forever addon traced a blocked protected button to exactly that). Where the
-- client has CreateSecureDelegate, the row's description is also made through it.
--
-- To stay clear of taint the button only shows our own window, which stands above the Settings
-- window. The
-- Settings window is not closed from here: closing it runs Blizzard's code that commits settings
-- and saves key bindings, and that must not run from an addon's call. The player closes it, and
-- our window stays.
local _, ns = ...

local L, ControlPanel = ns.L, ns.ControlPanel

--- Blizzard's `create(...)`, run in secure code where the client offers that:
--- CreateSecureDelegate(fn) returns such a caller. A client without it, or one whose caller
--- hands nothing back, gets the plain call. Returns what was made and whether it went through
--- the delegate.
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
        -- A client without that button gets a line saying how the window opens.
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
