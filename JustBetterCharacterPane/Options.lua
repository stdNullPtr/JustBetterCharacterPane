-- The addon's page in the game's Settings window (Options, AddOns).
--
-- Forever's Settings code keeps addons behind a taint barrier (Blizzard_SettingsInbound.lua):
-- categories, settings and the registration of a row all cross it. So every row goes in with
-- Settings.RegisterInitializer, and Settings.CreateCheckbox / CreateSlider / CreateDropdown are
-- never used: those add the row to the page from the addon's own code, the game's settings
-- search reads every page, and a page an addon wrote taints the search (another Forever addon
-- traced a blocked protected button to exactly that). Where the client has CreateSecureDelegate,
-- the row descriptions are also made through it, so that even their contents come from secure
-- code.
--
-- The page is not opened from our code either: a window an addon opens runs its opening code
-- tainted (rule 10). `/jbcp options` says where the page is.
local _, ns = ...

local L, Rules = ns.L, ns.Rules

-- Text sizes on offer. The slots are 37 wide, so an item level above 14 no longer fits its corner.
local FONT_MIN, FONT_MAX = 8, 14

-- The slot kinds that can hold an enchant at all in Forever (see Rules.lua), in the order of the
-- character pane, each with the game's own word for it and ours for a client that lacks it.
local SLOT_KINDS = {
    { kind = "HEAD", global = "INVTYPE_HEAD", name = L.SLOT_HEAD },
    { kind = "NECK", global = "INVTYPE_NECK", name = L.SLOT_NECK },
    { kind = "SHOULDER", global = "INVTYPE_SHOULDER", name = L.SLOT_SHOULDER },
    { kind = "BACK", global = "INVTYPE_CLOAK", name = L.SLOT_BACK },
    { kind = "CHEST", global = "INVTYPE_CHEST", name = L.SLOT_CHEST },
    { kind = "WRIST", global = "INVTYPE_WRIST", name = L.SLOT_WRIST },
    { kind = "HANDS", global = "INVTYPE_HAND", name = L.SLOT_HANDS },
    { kind = "LEGS", global = "INVTYPE_LEGS", name = L.SLOT_LEGS },
    { kind = "FEET", global = "INVTYPE_FEET", name = L.SLOT_FEET },
    { kind = "MAINHAND", global = "INVTYPE_WEAPONMAINHAND", name = L.SLOT_MAINHAND },
    { kind = "OFFHAND", global = "INVTYPE_WEAPONOFFHAND", name = L.SLOT_OFFHAND },
    { kind = "RANGED", global = "INVTYPE_RANGED", name = L.SLOT_RANGED },
}

--- Builds the page. `api` is the game's Settings table.
local function build(api)
    local settings, defaults = ns.db.settings, ns.defaultSettings
    local category = api.RegisterVerticalLayoutCategory(L.ADDON_NAME)

    local delegate = ns.Global("CreateSecureDelegate")
    local delegated = type(delegate) == "function"
    --- Blizzard's `fn`, to be called so that it runs in secure code where the client offers that:
    --- CreateSecureDelegate(fn) returns such a caller. A client without it, or one that refuses,
    --- gets the plain function.
    local function secure(fn)
        if delegated then
            local ok, caller = pcall(delegate, fn)
            if ok and type(caller) == "function" then
                return caller
            end
            delegated = false
            ns.log:warn("options", "CreateSecureDelegate gave no caller (%s): rows are made directly", tostring(caller))
        end
        return fn
    end

    --- What Blizzard's `fn(...)` makes (a row, a slider's options), made in secure code where
    --- that works. A caller that hands nothing back is given up on: it is made directly.
    local function make(fn, ...)
        local result = secure(fn)(...)
        if result == nil and delegated then
            delegated = false
            ns.log:warn("options", "CreateSecureDelegate's caller returned nothing: rows are made directly")
            result = fn(...)
        end
        return result
    end

    local function addRow(initializer)
        api.RegisterInitializer(category, initializer)
    end

    local function header(text)
        local create = ns.Global("CreateSettingsListSectionHeaderInitializer")
        if create then
            addRow(make(create, text))
        end
    end

    --- A setting the page reads with `get` and writes with `set`. A change is logged and shown at
    --- once; the page also writes values that change nothing (a slider being dragged does).
    local function proxy(variable, variableType, name, default, get, set)
        return api.RegisterProxySetting(category, variable, variableType, name, default, get, function(value)
            ns.Safe(function()
                local before = get()
                set(value)
                local now = get()
                if now ~= before then
                    ns.log:info("options", "%s: %s -> %s", variable, tostring(before), tostring(now))
                    ns.ApplySettings()
                end
            end)
        end)
    end

    --- A checkbox whose value is read with `get` and written with `set`.
    local function checkbox(variable, name, tooltip, default, get, set)
        local setting = proxy(variable, api.VarType.Boolean, name, default, get, set)
        addRow(make(api.CreateCheckboxInitializer, setting, nil, tooltip))
    end

    --- A checkbox for one yes-or-no entry of the saved settings.
    local function toggle(key, name, tooltip)
        checkbox("JBCP_" .. key, name, tooltip, defaults[key], function()
            return settings[key]
        end, function(value)
            settings[key] = value
        end)
    end

    header(L.OPT_HEADER_SLOTS)
    toggle("showItemLevel", L.OPT_ITEM_LEVEL, L.OPT_ITEM_LEVEL_TIP)
    checkbox(
        "JBCP_colorByQuality",
        L.OPT_COLOR_QUALITY,
        L.OPT_COLOR_QUALITY_TIP,
        defaults.levelColor == "quality",
        function()
            return settings.levelColor == "quality"
        end,
        function(value)
            settings.levelColor = value and "quality" or "level"
        end
    )
    toggle("showEnchant", L.OPT_ENCHANT, L.OPT_ENCHANT_TIP)

    if api.CreateSliderOptions and api.CreateSliderInitializer then
        local size = proxy("JBCP_fontSize", api.VarType.Number, L.OPT_TEXT_SIZE, defaults.fontSize, function()
            return settings.fontSize
        end, function(value)
            settings.fontSize = math.max(FONT_MIN, math.min(FONT_MAX, math.floor(value + 0.5)))
        end)
        local sliderOptions = make(api.CreateSliderOptions, FONT_MIN, FONT_MAX, 1)
        -- Without a label the slider would not say which size it is at.
        local slider = ns.Global("MinimalSliderWithSteppersMixin")
        if slider and slider.Label and slider.Label.Right ~= nil and sliderOptions.SetLabelFormatter then
            secure(sliderOptions.SetLabelFormatter)(sliderOptions, slider.Label.Right)
        end
        addRow(make(api.CreateSliderInitializer, size, sliderOptions, L.OPT_TEXT_SIZE_TIP))
    end

    header(L.OPT_HEADER_AVERAGE)
    toggle("showAverage", L.OPT_AVERAGE, L.OPT_AVERAGE_TIP)

    header(L.OPT_HEADER_MISSING)
    toggle("flagMissing", L.OPT_MISSING, L.OPT_MISSING_TIP)
    toggle("flagBelowMaxLevel", L.OPT_BELOW_CAP, L.OPT_BELOW_CAP_TIP)

    header(L.OPT_HEADER_EXPECTED)
    for i = 1, #SLOT_KINDS do
        local slot = SLOT_KINDS[i]
        local kind = slot.kind
        local expected = Rules.defaults[kind]
        checkbox("JBCP_expect_" .. kind, ns.Global(slot.global) or slot.name, L.OPT_EXPECTED_TIP, expected, function()
            local own = settings.slots[kind]
            if own == nil then
                return expected
            end
            return own
        end, function(value)
            -- Only a choice that differs from the addon's own is kept, so that a slot the player
            -- never touched follows the addon when a later game phase changes what it expects.
            if value == expected then
                settings.slots[kind] = nil
            else
                settings.slots[kind] = value
            end
        end)
    end

    api.RegisterAddOnCategory(category)
    return delegated
end

ns.modules[#ns.modules + 1] = function()
    ns.Command("options", L.HELP_OPTIONS, function()
        ns.Print(L.OPTIONS_WHERE)
    end)

    local api = ns.Global("Settings")
    local usable = api
        and api.VarType
        and api.RegisterVerticalLayoutCategory
        and api.RegisterProxySetting
        and api.RegisterInitializer
        and api.CreateCheckboxInitializer
        and api.RegisterAddOnCategory
    if not usable then
        ns.log:warn("options", "the game's Settings functions are not the ones expected: no settings page")
        return
    end
    local delegated = build(api)
    ns.log:info(
        "options",
        "settings page registered, rows %s",
        delegated and "made through the client's secure delegate" or "made directly (no secure delegate here)"
    )
end
