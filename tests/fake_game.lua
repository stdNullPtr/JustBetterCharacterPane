-- A small stand-in for the game client: enough of the API to run the whole addon under LuaJIT.
-- It is strict on purpose. A frame method the stand-in does not have raises an error, so a test
-- fails instead of passing over a call the addon should not make.
--
--   local game = dofile("tests/fake_game.lua")()
--   game.wear("player", 16, 871, 1900)   -- slot, item id, enchant id
--   game.load()                          -- load the addon and fire ADDON_LOADED
--   game.window("Character"):Show()

local ADDON = "JustBetterCharacterPane"

local SLOT_IDS = {
    Head = 1,
    Neck = 2,
    Shoulder = 3,
    Chest = 5,
    Waist = 6,
    Legs = 7,
    Feet = 8,
    Wrist = 9,
    Hands = 10,
    Finger0 = 11,
    Finger1 = 12,
    Trinket0 = 13,
    Trinket1 = 14,
    Back = 15,
    MainHand = 16,
    SecondaryHand = 17,
    Ranged = 18,
    Ammo = 0,
}

-- Frames and font strings -------------------------------------------------------------------------

local Widget = {}
Widget.__index = Widget

local function newWidget(name, parent)
    local widget = setmetatable({
        name = name,
        parent = parent,
        scripts = {},
        hooks = {},
        events = {},
        children = {},
        fontStrings = {},
        points = {},
        shown = true,
        id = 0,
    }, Widget)
    if parent then
        parent.children[#parent.children + 1] = widget
    end
    return widget
end

function Widget:SetScript(script, handler)
    self.scripts[script] = handler
end

function Widget:HookScript(script, handler)
    self.hooks[script] = self.hooks[script] or {}
    table.insert(self.hooks[script], handler)
end

function Widget:RegisterEvent(event)
    self.events[event] = true
end

function Widget:CreateFontString()
    local fontString = newWidget(nil, self)
    self.fontStrings[#self.fontStrings + 1] = fontString
    return fontString
end

function Widget:GetFont()
    return "Fonts\\FRIZQT__.TTF", 10, ""
end

function Widget:SetFont(file, size, flags)
    self.font = { file, size, flags }
end

function Widget:SetText(text)
    assert(type(text) == "string", "SetText needs a string")
    self.text = text
end

function Widget:GetText()
    return self.text
end

function Widget:SetTextColor(red, green, blue, alpha)
    assert(type(red) == "number" and type(green) == "number" and type(blue) == "number", "colour parts are numbers")
    assert(alpha == nil or type(alpha) == "number", "alpha is a number")
    self.color = { red, green, blue }
end

function Widget:SetPoint(point, relativeTo, relativePoint, x, y)
    local entry = { point, relativeTo, relativePoint, x, y }
    for index, existing in ipairs(self.points) do
        if existing[1] == point then
            self.points[index] = entry
            return
        end
    end
    self.points[#self.points + 1] = entry
end

function Widget:ClearAllPoints()
    self.points = {}
end

function Widget:GetNumPoints()
    return #self.points
end

function Widget:GetPoint(index)
    local point = self.points[index]
    if point then
        return point[1], point[2], point[3], point[4], point[5]
    end
end

function Widget:CreateTexture()
    return newWidget(nil, self)
end

function Widget:SetAtlas(atlas)
    self.atlas = atlas
end

function Widget:SetHeight(height)
    self.height = height
end

function Widget:Show()
    self.shown = true
    if self.scripts.OnShow then
        self.scripts.OnShow(self)
    end
    for _, handler in ipairs(self.hooks.OnShow or {}) do
        handler(self)
    end
end

function Widget:Hide()
    self.shown = false
end

function Widget:IsShown()
    return self.shown
end

function Widget:IsVisible()
    return self.shown and (self.parent == nil or self.parent:IsVisible())
end

function Widget:GetID()
    return self.id
end

function Widget:GetParent()
    return self.parent
end

function Widget:GetName()
    return self.name
end

--- The stand-in has no fonts: every character is 6 wide.
function Widget:GetUnboundedStringWidth()
    return #(self.text or "") * 6
end

Widget.GetStringWidth = Widget.GetUnboundedStringWidth

function Widget:SetWidth(width)
    self.width = width
end

function Widget:EnableMouseWheel(enabled)
    self.wheelEnabled = enabled
end

function Widget:GetFrameLevel()
    return self.frameLevel or 1
end

function Widget:SetFrameLevel(level)
    self.frameLevel = level
end

--- Blizzard's scroll boxes announce scrolling to callbacks registered like this.
function Widget:RegisterCallback(event, callback, owner)
    self.callbacks = self.callbacks or {}
    table.insert(self.callbacks, { event = event, callback = callback, owner = owner })
end

for _, method in ipairs({ "SetAllPoints", "SetWordWrap", "SetMaxLines", "SetJustifyH", "SetClipsChildren" }) do
    Widget[method] = function() end
end

-- Where a widget is on screen. A test sets `left`, `right`, `top` or `bottom` on a widget to
-- place it; everything else sits in the same spot.
for method, field in pairs({ GetLeft = "left", GetRight = "right", GetTop = "top", GetBottom = "bottom" }) do
    local default = ({ left = 100, right = 137, top = 500, bottom = 463 })[field]
    Widget[method] = function(self)
        return self[field] or default
    end
end
for method, value in pairs({ GetWidth = 37, GetHeight = 37, GetEffectiveScale = 1 }) do
    Widget[method] = function()
        return value
    end
end

-- The game -----------------------------------------------------------------------------------------

return function()
    local game = {
        SECRET = {}, -- stands for a value the game hides from addons
        items = {}, -- item id -> { level, quality, classID, subClassID, cached, name }
        enchants = {}, -- enchant id -> { text, marked }: marked lines carry the enchant line type
        worn = {}, -- unit -> slot id -> item string
        averages = {}, -- unit -> the game's own average item level; none means the game says 0
        levels = { player = 60 },
        loaded = {},
        locale = "enUS",
        version = "0.1.0-dev",
        timers = {},
        printed = {},
        requested = {},
    }

    local env = setmetatable({}, { __index = _G })
    env._G = env
    game.env = env
    local frames = {}

    env.print = function(...)
        game.printed[#game.printed + 1] = table.concat({ ... }, " ")
    end
    env.CreateFrame = function(_, name, parent, template)
        local frame = newWidget(name, parent)
        frames[#frames + 1] = frame
        if name then
            env[name] = frame
        end
        -- Blizzard's category header template comes with its title text.
        if template == "CharacterStatFrameCategoryTemplate" then
            frame.Title = frame:CreateFontString()
        elseif template ~= nil then
            error("the stand-in does not know the template " .. tostring(template))
        end
        return frame
    end
    env.STAT_AVERAGE_ITEM_LEVEL = "Item Level"
    env.BaseScrollBoxEvents = { OnScroll = "OnScroll" }
    env.hooksecurefunc = function(name, hook)
        local original = assert(env[name], "hooksecurefunc: no function " .. name)
        env[name] = function(...)
            original(...)
            hook(...)
        end
    end
    env.issecretvalue = function(value)
        return value == game.SECRET
    end
    env.debugstack = function()
        return "(stack)"
    end
    env.SlashCmdList = {}
    env.ENCHANTED_TOOLTIP_LINE = "Enchanted: %s"
    env.Enum = {
        ItemClass = { Weapon = 2, Armor = 4 },
        ItemWeaponSubclass = { Bows = 2, Guns = 3, Crossbow = 18, Fishingpole = 20 },
        TooltipDataLineType = { ItemEnchantmentPermanent = 15 },
    }

    local clock = 1000
    env.GetServerTime = function()
        clock = clock + 1
        return clock
    end
    env.GetBuildInfo = function()
        return "1.60.1", "71139", "Dec 1 2026", 16001
    end
    env.GetLocale = function()
        return game.locale
    end
    env.GetMaxLevelForPlayerExpansion = function()
        return 60
    end
    env.UnitLevel = function(unit)
        return game.levels[unit]
    end
    env.GetAverageItemLevel = function()
        local average = game.averages.player or 0
        return average, average, 0
    end
    env.C_PaperDollInfo = {
        GetInspectItemLevel = function(unit)
            return game.averages[unit] or 0
        end,
    }
    env.C_AddOns = {
        GetAddOnMetadata = function()
            return game.version
        end,
        IsAddOnLoaded = function(name)
            return game.loaded[name] == true
        end,
    }
    env.C_Timer = {
        After = function(_, callback)
            game.timers[#game.timers + 1] = callback
        end,
    }

    -- Blizzard's Settings window ---------------------------------------------------------------
    -- Only what an addon may use without tainting the window: categories, settings and rows that
    -- go in through Blizzard's own registration. The helpers that put a row on a page from the
    -- addon's own code (Settings.CreateCheckbox, CreateSlider, CreateDropdown) are missing on
    -- purpose, and so is opening the window (Settings.OpenToCategory): reading any name the
    -- stand-in does not have raises an error.
    game.pages = {} -- the registered categories, each { name, rows, inAddOnList }
    game.variables = {} -- variable -> setting
    game.delegatedCalls = 0 -- calls made through CreateSecureDelegate, when the test provides it

    local madeHere = {} -- categories, settings, option tables and rows the stand-in made
    local function made(object)
        madeHere[object] = true
        return object
    end

    local Setting = {}
    Setting.__index = Setting
    function Setting:GetVariableType()
        return self.variableType
    end
    function Setting:GetName()
        return self.name
    end
    function Setting:GetValue()
        return self.getValue()
    end
    --- What the window does when the player changes the control.
    function Setting:SetValue(value)
        assert(type(value) == self.variableType, self.variable .. " takes a " .. self.variableType)
        self.setValue(value)
    end
    --- The window's Defaults button.
    function Setting:SetValueToDefault()
        self.setValue(self.defaultValue)
    end

    local SliderOptions = {}
    SliderOptions.__index = SliderOptions
    function SliderOptions:SetLabelFormatter(labelType)
        assert(labelType ~= nil, "SetLabelFormatter needs a label type")
        self.formatters = self.formatters or {}
        self.formatters[labelType] = true
    end

    local function controlRow(template, setting, options, tooltip)
        assert(madeHere[setting], "a row needs a setting made by Settings.RegisterProxySetting")
        assert(tooltip == nil or type(tooltip) == "string", "a tooltip is text")
        return made({
            template = template,
            setting = setting,
            name = setting.name,
            options = options,
            tooltip = tooltip,
        })
    end

    env.Settings = setmetatable({
        VarType = { Boolean = "boolean", Number = "number", String = "string" },
        RegisterVerticalLayoutCategory = function(name)
            assert(type(name) == "string", "a category needs a name")
            local page = made({ name = name, rows = {}, inAddOnList = false })
            game.pages[#game.pages + 1] = page
            return page, made({})
        end,
        RegisterProxySetting = function(page, variable, variableType, name, defaultValue, getValue, setValue)
            assert(madeHere[page], "a setting needs its category")
            assert(type(variable) == "string" and type(name) == "string", "variable and name are text")
            assert(game.variables[variable] == nil, "the variable " .. variable .. " is registered twice")
            assert(type(defaultValue) == variableType, variable .. ": the default is not a " .. tostring(variableType))
            assert(type(getValue) == "function" and type(setValue) == "function", variable .. ": no get or set")
            local setting = made(setmetatable({
                variable = variable,
                variableType = variableType,
                name = name,
                defaultValue = defaultValue,
                getValue = getValue,
                setValue = setValue,
            }, Setting))
            game.variables[variable] = setting
            return setting
        end,
        CreateCheckboxInitializer = function(setting, options, tooltip)
            assert(setting:GetVariableType() == "boolean", "a checkbox needs a yes-or-no setting")
            return controlRow("SettingsCheckboxControlTemplate", setting, options, tooltip)
        end,
        CreateSliderOptions = function(minValue, maxValue, rate)
            return made(setmetatable({ minValue = minValue, maxValue = maxValue, rate = rate }, SliderOptions))
        end,
        CreateSliderInitializer = function(setting, options, tooltip)
            assert(setting:GetVariableType() == "number" and madeHere[options], "a slider needs a number and options")
            return controlRow("SettingsSliderControlTemplate", setting, options, tooltip)
        end,
        RegisterInitializer = function(page, row)
            assert(madeHere[page] and madeHere[row], "RegisterInitializer needs a category and a row")
            page.rows[#page.rows + 1] = row
        end,
        RegisterAddOnCategory = function(page)
            assert(madeHere[page], "RegisterAddOnCategory needs a category")
            page.inAddOnList = true
        end,
    }, {
        __index = function(_, key)
            error("the stand-in's Settings has no " .. tostring(key) .. ": an addon must not use it", 2)
        end,
    })
    env.CreateSettingsListSectionHeaderInitializer = function(name)
        assert(type(name) == "string", "a section header needs a name")
        return made({ template = "SettingsListSectionHeaderTemplate", name = name })
    end
    env.MinimalSliderWithSteppersMixin = { Label = { Left = 1, Right = 2, Top = 3, Min = 4, Max = 5 } }
    -- The game's own words for the slots, in the player's language.
    for global, word in pairs({
        INVTYPE_HEAD = "Head",
        INVTYPE_NECK = "Neck",
        INVTYPE_SHOULDER = "Shoulder",
        INVTYPE_CLOAK = "Back",
        INVTYPE_CHEST = "Chest",
        INVTYPE_WRIST = "Wrist",
        INVTYPE_HAND = "Hands",
        INVTYPE_LEGS = "Legs",
        INVTYPE_FEET = "Feet",
        INVTYPE_WEAPONMAINHAND = "Main Hand",
        INVTYPE_WEAPONOFFHAND = "Off Hand",
        INVTYPE_RANGED = "Ranged",
    }) do
        env[global] = word
    end

    --- Gives the client CreateSecureDelegate, which not every client has: the returned caller
    --- runs Blizzard's function in secure code. Call before game.load(). With `mute` the caller
    --- hands nothing back, as a client might whose delegate works another way than documented.
    function game.withSecureDelegate(mute)
        env.CreateSecureDelegate = function(fn)
            assert(type(fn) == "function", "CreateSecureDelegate needs a function")
            return function(...)
                game.delegatedCalls = game.delegatedCalls + 1
                if mute then
                    return nil
                end
                return fn(...)
            end
        end
    end

    --- The addon's page in the Settings window, or nil when it registered none.
    function game.page()
        return game.pages[1]
    end

    --- What the page shows, top to bottom: one line per row, "[Header]", "[x] Name", "[ ] Name"
    --- or "Name: value".
    function game.pageRows()
        local lines = {}
        for index, row in ipairs(game.pages[1].rows) do
            if not row.setting then
                lines[index] = "[" .. row.name .. "]"
            elseif row.setting.variableType == "boolean" then
                lines[index] = (row.setting:GetValue() and "[x] " or "[ ] ") .. row.name
            else
                lines[index] = row.name .. ": " .. tostring(row.setting:GetValue())
            end
        end
        return lines
    end

    --- The player changes the control named `name` on the addon's page.
    function game.choose(name, value)
        for _, row in ipairs(game.pages[1].rows) do
            if row.setting and row.name == name then
                row.setting:SetValue(value)
                return row.setting
            end
        end
        error("the page has no control named " .. name)
    end

    local function idsOf(hyperlink)
        local itemId, enchantId = hyperlink:match("item:(%d+):(%d*)")
        return tonumber(itemId), tonumber(enchantId)
    end

    env.GetInventoryItemLink = function(unit, slotId)
        return game.worn[unit] and game.worn[unit][slotId]
    end
    env.GetInventoryItemQuality = function(unit, slotId)
        local link = env.GetInventoryItemLink(unit, slotId)
        return link and link ~= game.SECRET and game.items[idsOf(link)].quality
    end
    env.C_Item = {
        IsItemDataCachedByID = function(itemId)
            return game.items[itemId].cached
        end,
        RequestLoadItemDataByID = function(itemId)
            game.requested[itemId] = true
        end,
        GetDetailedItemLevelInfo = function(hyperlink)
            return game.items[idsOf(hyperlink)].level
        end,
        GetItemInfoInstant = function(itemId)
            local item = game.items[itemId]
            return itemId, "", "", "", 0, item.classID, item.subClassID
        end,
        GetItemQualityColor = function(quality)
            return quality / 10, 0.5, 0.5, "ff808080"
        end,
    }
    env.C_TooltipInfo = {
        GetHyperlink = function(hyperlink)
            local itemId, enchantId = idsOf(hyperlink)
            local item = game.items[itemId]
            if not item.cached then
                return { lines = { { leftText = "Retrieving item information", type = 0 } } }
            end
            local lines = { { leftText = item.name, type = 22 }, { leftText = "+11 Stamina", type = 0 } }
            local enchant = enchantId and game.enchants[enchantId]
            if enchant then
                lines[#lines + 1] = { leftText = enchant.text, type = enchant.marked and 15 or 0 }
            end
            lines[#lines + 1] = { leftText = "Durability 100 / 100", type = 0 }
            return { lines = lines }
        end,
    }

    --- Defines an item. `fields` may hold level, quality, classID, subClassID, cached, name.
    function game.item(itemId, fields)
        local item = { level = 60, quality = 3, classID = 4, subClassID = 4, cached = true, name = "Item " .. itemId }
        for key, value in pairs(fields or {}) do
            item[key] = value
        end
        game.items[itemId] = item
        return item
    end

    --- Puts an item in a unit's slot, defining it with default fields when it is new.
    function game.wear(unit, slotId, itemId, enchantId)
        if not game.items[itemId] then
            game.item(itemId)
        end
        game.worn[unit] = game.worn[unit] or {}
        game.worn[unit][slotId] = ("item:%d:%s:::::::60:1484::75:::::::"):format(itemId, enchantId or "")
    end

    --- Creates one of Blizzard's two windows with its slot buttons, hidden, as the client does.
    function game.window(prefix)
        local hostName = prefix == "Character" and "PaperDollFrame" or "InspectPaperDollFrame"
        if env[hostName] then
            return env[hostName]
        end
        local window = env.CreateFrame("Frame", prefix .. "Frame")
        local host = env.CreateFrame("Frame", hostName, window)
        host.shown = false
        for slot, id in pairs(SLOT_IDS) do
            if not (prefix == "Inspect" and slot == "Ammo") then
                local button = env.CreateFrame("Button", prefix .. slot .. "Slot", host)
                button.id = id
            end
        end
        local updateName = prefix == "Character" and "PaperDollItemSlotButton_Update"
            or "InspectPaperDollItemSlotButton_Update"
        env[updateName] = function() end
        -- The character pane's stats box with its list of stats inside, anchored as Blizzard does.
        if prefix == "Character" and not game.noStatsList then
            local box = env.CreateFrame("Frame", "CharacterStatsPaneScrollBox", window)
            box.ScrollBox = env.CreateFrame("Frame", nil, box)
            box.ScrollBox:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -8)
            box.ScrollBox:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -30, 30)
            -- The scroll bar hangs from the list's right edge.
            box.ScrollBar = env.CreateFrame("EventFrame", nil, box)
            box.ScrollBar:SetPoint("TOPLEFT", box.ScrollBox, "TOPRIGHT", 5, -12)
            box.ScrollBar:SetPoint("BOTTOMLEFT", box.ScrollBox, "BOTTOMRIGHT", 0, 0)
        end
        return host
    end

    --- The addon's Item Level section in the character pane's stats box: { title, value, color },
    --- or nil when there is none.
    function game.section()
        local box = env.CharacterStatsPaneScrollBox
        if not box then
            return nil
        end
        -- The addon's frames in the box: one holding header and value row, one taking the wheel.
        local title, value, catcher
        for _, child in ipairs(box.children) do
            if child ~= box.ScrollBox then
                if child.scripts.OnMouseWheel then
                    catcher = child
                end
                for _, part in ipairs(child.children) do
                    if part.Title then
                        title = part.Title.text
                    elseif part.fontStrings and part.fontStrings[1] then
                        value = part.fontStrings[1]
                    end
                end
            end
        end
        if not title or not value then
            return nil
        end
        local _, _, _, _, listTop = box.ScrollBox:GetPoint(1)
        return { title = title, value = value.text, color = value.color, catcher = catcher, listTop = listTop }
    end

    --- Turns the mouse wheel over a frame: the frame's own handler, then the hooks on it.
    function game.wheel(frame, delta)
        if frame.scripts.OnMouseWheel then
            frame.scripts.OnMouseWheel(frame, delta)
        end
        for _, hook in ipairs(frame.hooks.OnMouseWheel or {}) do
            hook(frame, delta)
        end
    end

    --- Blizzard's stats list announces that it is now scrolled to `percentage` (0 is the top).
    function game.scrollList(percentage)
        local list = env.CharacterStatsPaneScrollBox.ScrollBox
        for _, entry in ipairs(list.callbacks or {}) do
            if entry.event == "OnScroll" then
                entry.callback(entry.owner, percentage, 0.5, 0.1)
            end
        end
    end

    --- Fires a game event at every frame registered for it.
    function game.fire(event, ...)
        for _, frame in ipairs(frames) do
            if frame.events[event] and frame.scripts.OnEvent then
                frame.scripts.OnEvent(frame, event, ...)
            end
        end
    end

    --- Runs the timers that are due (all of them: the stand-in has no clock for timers).
    function game.runTimers()
        local due = game.timers
        game.timers = {}
        for _, callback in ipairs(due) do
            callback()
        end
        return #due
    end

    --- Loads the addon's files in TOC order and fires its ADDON_LOADED.
    function game.load()
        local ns = {}
        local handle = assert(io.open(ADDON .. "/" .. ADDON .. ".toc", "rb"))
        local toc = handle:read("*a")
        handle:close()
        for line in toc:gmatch("[^\r\n]+") do
            if line:match("%.lua$") then
                local chunk = assert(loadfile(ADDON .. "/" .. line:gsub("\\", "/")))
                setfenv(chunk, env)
                chunk(ADDON, ns)
            end
        end
        game.ns = ns
        game.fire("ADDON_LOADED", ADDON)
        return ns
    end

    --- What the addon shows next to a slot: { level, enchant, levelColor, enchantColor }, and
    --- where: levelPoint and enchantPoint are { point, relativeTo, relativePoint, x, y }.
    function game.shown(buttonName)
        local button = assert(env[buttonName], "no button " .. buttonName)
        local holder = assert(button.children[1], buttonName .. " has no text of ours")
        local level, enchant = holder.fontStrings[1], holder.fontStrings[2]
        return {
            level = level.text,
            enchant = enchant.text,
            levelColor = level.color,
            enchantColor = enchant.color,
            levelPoint = level.points[1],
            enchantPoint = enchant.points[1],
            enchantWidth = enchant.width,
        }
    end

    --- The addon's average item level of a window: the figure's { text, color, point }, the
    --- label's text, colour and point, and the frame the addon put them in.
    function game.summary(prefix)
        local slot = assert(env[prefix .. "Trinket1Slot"], "no second trinket for " .. prefix)
        -- Figure and label are anchored to the second trinket, in a frame the addon added to the
        -- frame that holds the slots.
        local host = slot.parent
        for _, child in ipairs(host.children) do
            local figure, label = child.fontStrings[1], child.fontStrings[2]
            if figure and label and figure.points[1] and figure.points[1][2] == slot then
                return {
                    text = figure.text,
                    color = figure.color,
                    point = figure.points[1],
                    label = label.text,
                    labelColor = label.color,
                    labelPoint = label.points[1],
                    parent = host,
                }
            end
        end
        return nil
    end

    --- The log lines of a level ("error", "warn", "info").
    function game.logged(level)
        local lines = {}
        for _, line in ipairs(game.ns.log:tail()) do
            if line:match("^%d+|" .. level .. "|") then
                lines[#lines + 1] = line
            end
        end
        return lines
    end

    return game
end
