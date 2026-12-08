-- The settings the player can change, as the control panel lists them: what each is called, how
-- it reads and writes the saved settings, and what it starts as. No frames here; the window is
-- ControlPanel.lua.
local _, ns = ...

local L = ns.L

local Options = {}
ns.Options = Options

-- Text sizes on offer. The slots are 37 wide, so an item level above 14 no longer fits its corner.
local FONT_MIN, FONT_MAX = 8, 14

--- The control panel's sections, top to bottom, filled at start-up. A section is
--- { title, rows = { { control, ... }, ... } }: `rows` are its controls as they stand side by side.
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
