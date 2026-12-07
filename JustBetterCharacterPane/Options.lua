-- The settings the player can change, as the control panel lists them: what each is called, how
-- it reads and writes the saved settings, and what it starts as. No frames here; the window is
-- ControlPanel.lua.
local _, ns = ...

local L, Rules = ns.L, ns.Rules

local Options = {}
ns.Options = Options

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

--- The control panel's sections, top to bottom, filled at start-up. A section is
--- { title, rows = { { control, ... }, ... }, gridTitle, grid = { control, ... } }: `rows` are its
--- controls as they stand side by side, `grid` its many small switches (one per slot kind).
--- A control is { id, kind = "check" | "slider", label, tip, default, get, set }; a slider also
--- has min and max.
Options.sections = {}

local function build()
    local settings, defaults = ns.db.settings, ns.defaultSettings

    --- A switch for one yes-or-no entry of the saved settings.
    local function toggle(key, label, tip)
        return {
            id = key,
            kind = "check",
            label = label,
            tip = tip,
            default = defaults[key],
            get = function()
                return settings[key]
            end,
            set = function(value)
                settings[key] = value
            end,
        }
    end

    local colorByQuality = {
        id = "colorByQuality",
        kind = "check",
        label = L.OPT_COLOR_QUALITY,
        tip = L.OPT_COLOR_QUALITY_TIP,
        default = defaults.levelColor == "quality",
        get = function()
            return settings.levelColor == "quality"
        end,
        set = function(value)
            settings.levelColor = value and "quality" or "level"
        end,
    }

    local textSize = {
        id = "fontSize",
        kind = "slider",
        label = L.OPT_TEXT_SIZE,
        tip = L.OPT_TEXT_SIZE_TIP,
        default = defaults.fontSize,
        min = FONT_MIN,
        max = FONT_MAX,
        get = function()
            return settings.fontSize
        end,
        set = function(value)
            -- A slider hands over whatever it is at; only whole sizes on offer are kept.
            settings.fontSize = math.max(FONT_MIN, math.min(FONT_MAX, math.floor(value + 0.5)))
        end,
    }

    local slots = {}
    for i = 1, #SLOT_KINDS do
        local slot = SLOT_KINDS[i]
        local kind = slot.kind
        local expected = Rules.defaults[kind]
        slots[i] = {
            id = "expect" .. kind,
            kind = "check",
            label = ns.Global(slot.global) or slot.name,
            tip = L.OPT_EXPECTED_TIP,
            default = expected,
            get = function()
                local own = settings.slots[kind]
                if own == nil then
                    return expected
                end
                return own
            end,
            set = function(value)
                -- Only a choice that differs from the addon's own is kept, so that a slot the
                -- player never touched follows the addon when a later game phase changes what it
                -- expects.
                if value == expected then
                    settings.slots[kind] = nil
                else
                    settings.slots[kind] = value
                end
            end,
        }
    end

    Options.sections = {
        {
            title = L.OPT_HEADER_LEVEL,
            rows = {
                { toggle("showItemLevel", L.OPT_ITEM_LEVEL, L.OPT_ITEM_LEVEL_TIP), colorByQuality },
                { toggle("showAverage", L.OPT_AVERAGE, L.OPT_AVERAGE_TIP) },
            },
        },
        {
            title = L.OPT_HEADER_ENCHANTS,
            rows = {
                { toggle("showEnchant", L.OPT_ENCHANT, L.OPT_ENCHANT_TIP) },
                {
                    toggle("flagMissing", L.OPT_MISSING, L.OPT_MISSING_TIP),
                    toggle("flagBelowMaxLevel", L.OPT_BELOW_CAP, L.OPT_BELOW_CAP_TIP),
                },
            },
            gridTitle = L.OPT_EXPECTED,
            grid = slots,
        },
        {
            title = L.OPT_HEADER_GENERAL,
            rows = {
                { textSize },
                { toggle("minimapButton", L.OPT_MINIMAP, L.OPT_MINIMAP_TIP) },
            },
        },
    }
end

--- Calls `visit(control)` for every control of every section.
local function each(visit)
    for _, section in ipairs(Options.sections) do
        for _, row in ipairs(section.rows) do
            for _, control in ipairs(row) do
                visit(control)
            end
        end
        for _, control in ipairs(section.grid or {}) do
            visit(control)
        end
    end
end

--- The control named `id`, or nil.
function Options.find(id)
    local found
    each(function(control)
        if control.id == id then
            found = control
        end
    end)
    return found
end

--- The player set `control` to `value`. A change is logged and shown at once; a slider being
--- dragged also hands over values that change nothing, and those do nothing.
function Options.change(control, value)
    local before = control.get()
    control.set(value)
    local now = control.get()
    if now ~= before then
        ns.log:info("options", "%s: %s -> %s", control.id, tostring(before), tostring(now))
        ns.ApplySettings()
    end
end

--- Puts every listed setting back to what the addon starts with. Where the window and the
--- minimap button stand is not a listed setting and stays.
function Options.reset()
    local changed = 0
    each(function(control)
        if control.get() ~= control.default then
            control.set(control.default)
            changed = changed + 1
        end
    end)
    ns.log:info("options", "defaults: %d settings put back", changed)
    if changed > 0 then
        ns.ApplySettings()
    end
end

ns.modules[#ns.modules + 1] = build
