-- Strict on purpose: a frame method the stand-in does not have raises an error, so a test fails instead of
-- passing over a call the addon should not make.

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
    fontString.isFontString = true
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
    local wasShown = self.shown
    self.shown = false
    if wasShown and self.scripts.OnHide then
        self.scripts.OnHide(self)
    end
end

--- Unlike Show above, this tells the frame only when something changes, as the client does.
function Widget:SetShown(shown)
    if shown and not self.shown then
        self:Show()
    elseif not shown then
        self:Hide()
    end
end

function Widget:SetSize(width, height)
    assert(type(width) == "number" and type(height) == "number", "SetSize needs two numbers")
    self.width, self.height = width, height
end

function Widget:SetChecked(checked)
    self.checked = checked and true or false
end

function Widget:GetChecked()
    return self.checked == true
end

function Widget:SetMaxLines(lines)
    self.maxLines = lines
end

function Widget:SetTexture(texture)
    self.texture = texture
end

function Widget:SetHighlightTexture(texture)
    self.highlightTexture = texture
end

function Widget:StartMoving()
    self.moving = true
end

function Widget:StopMovingOrSizing()
    self.moving = false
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

--- The texts a frame draws itself. The stand-in keeps no list of a frame's textures.
function Widget:GetRegions()
    return unpack(self.fontStrings)
end

function Widget:GetChildren()
    local frames = {}
    for _, child in ipairs(self.children) do
        if child.kind then
            frames[#frames + 1] = child
        end
    end
    return unpack(frames)
end

function Widget:IsObjectType(kind)
    if kind == "FontString" then
        return self.isFontString == true
    end
    return self.kind == kind
end

--- Only an item button in a bag window has one.
function Widget:GetBagID()
    return assert(self.bagId, "GetBagID is for an item button in a bag window")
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

for _, method in ipairs({
    "SetAllPoints",
    "SetWordWrap",
    "SetJustifyH",
    "SetClipsChildren",
    "SetFrameStrata",
    "SetToplevel",
    "SetClampedToScreen",
    "SetMovable",
    "EnableMouse",
    "RegisterForDrag",
    "SetHitRectInsets",
    "SetTexCoord",
    "SetShadowColor",
    "SetShadowOffset",
}) do
    Widget[method] = function() end
end

-- Blizzard's frame templates, as far as the addon builds on them: what each one gives the frame.
local Templates = {
    -- The header bar of the character pane's stats comes with its title text.
    CharacterStatFrameCategoryTemplate = function(frame)
        frame.Title = frame:CreateFontString()
    end,
    -- Blizzard's plain window: a title bar with the title's text, set through SetTitle.
    DefaultPanelTemplate = function(frame)
        frame.TitleContainer = { TitleText = newWidget(nil, nil) }
        function frame:SetTitle(title)
            self.TitleContainer.TitleText:SetText(title)
        end
    end,
    InsetFrameTemplate = function() end,
    UIPanelCloseButtonNoScripts = function() end,
    UICheckButtonArtTemplate = function() end,
    UIPanelButtonTemplate = function() end,
    -- Blizzard's slider with a stepper button at each end. It must be given its range with Init
    -- before anything else, and tells its callbacks when its value changes.
    MinimalSliderWithSteppersTemplate = function(frame)
        local function showValue(self)
            local formatter = self.formatters and self.formatters[2] -- the label on the right
            self.rightText = formatter and formatter(self.value) or nil
        end
        function frame:Init(value, minValue, maxValue, steps, formatters)
            assert(type(value) == "number" and minValue < maxValue and steps > 0, "a slider needs a range")
            self.value, self.minValue, self.maxValue, self.steps = value, minValue, maxValue, steps
            self.formatters = formatters
            showValue(self)
        end
        function frame:SetValue(value)
            assert(self.minValue, "the slider is used before Init")
            value = math.max(self.minValue, math.min(self.maxValue, value))
            if value == self.value then
                return
            end
            self.value = value
            showValue(self)
            for _, entry in ipairs(self.callbacks or {}) do
                if entry.event == "OnValueChanged" then
                    entry.callback(entry.owner, value)
                end
            end
        end
    end,
}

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

return function()
    local game = {
        SECRET = {}, -- stands for a value the game hides from addons
        -- item id -> { level, quality, classID, subClassID, cached, name, linkless }; a linkless item has an id and
        -- no link yet
        items = {},
        enchants = {}, -- enchant id -> { text, marked }: marked lines carry the enchant line type
        worn = {}, -- unit -> slot id -> item string
        averages = {}, -- unit -> the game's own average item level; none means the game says 0
        missingTemplates = {}, -- template name -> true: this client does not have it
        levels = { player = 60 },
        classes = { player = "PALADIN" },
        guids = { player = "Player-1-0001" }, -- unit -> GUID
        now = 100, -- GetTime's clock
        inspects = {}, -- the GUIDs asked for with NotifyInspect
        unreachable = {}, -- unit -> true: CanInspect says no
        combat = false,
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
    env.CreateFrame = function(kind, name, parent, template)
        local frame = newWidget(name, parent)
        frame.kind, frame.template = kind, template
        frames[#frames + 1] = frame
        if name then
            env[name] = frame
        end
        if template ~= nil then
            local build = Templates[template]
            if not build then
                error("the stand-in does not know the template " .. tostring(template))
            end
            if game.missingTemplates[template] then
                error("Couldn't find inherited node: " .. template) -- what the client says
            end
            build(frame)
        end
        return frame
    end
    env.STAT_AVERAGE_ITEM_LEVEL = "Item Level"
    env.ITEM_LEVEL = "Item Level %d"
    env.BaseScrollBoxEvents = { OnScroll = "OnScroll" }
    --- hooksecurefunc(name, hook) for a global function, hooksecurefunc(owner, name, hook) for a method.
    env.hooksecurefunc = function(owner, name, hook)
        if hook == nil then
            owner, name, hook = env, owner, name
        end
        local original = assert(owner[name], "hooksecurefunc: no function " .. name)
        owner[name] = function(...)
            original(...)
            hook(...)
        end
    end
    env.issecretvalue = function(value)
        return value == game.SECRET
    end
    game.restricted = setmetatable({}, { __mode = "k" }) -- table -> true: reading from it raises an error
    env.issecrettable = function(value)
        return game.restricted[value] == true
    end
    env.debugstack = function()
        return "(stack)"
    end
    env.SlashCmdList = {}
    env.ENCHANTED_TOOLTIP_LINE = "Enchanted: %s"
    env.Enum = {
        ItemClass = { Weapon = 2, Armor = 4 },
        ItemWeaponSubclass = { Bows = 2, Guns = 3, Crossbow = 18, Fishingpole = 20 },
        TooltipDataLineType = { ItemEnchantmentPermanent = 15, ItemName = 22 },
        TooltipDataType = { Item = 0, Unit = 2 },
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
    env.UnitClassBase = function(unit)
        return game.classes[unit] or "WARRIOR"
    end
    env.UnitGUID = function(unit)
        return game.guids[unit]
    end
    env.UnitTokenFromGUID = function(guid)
        for unit, unitGuid in pairs(game.guids) do
            if unitGuid == guid then
                return unit
            end
        end
    end
    env.C_PlayerInfo = {
        GUIDIsPlayer = function(guid)
            return guid:find("^Player%-") ~= nil
        end,
    }
    env.GetTime = function()
        return game.now
    end
    env.debugprofilestop = function()
        return game.now * 1000
    end
    env.InCombatLockdown = function()
        return game.combat
    end
    env.CanInspect = function(unit)
        return game.guids[unit] ~= nil and not game.unreachable[unit]
    end
    env.NotifyInspect = function(unit)
        game.inspects[#game.inspects + 1] = game.guids[unit]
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

    -- Only what an addon may use without tainting the window: a category, and rows that go in
    -- through Blizzard's own registration. The helpers that put a row on a page from the addon's
    -- own code (Settings.CreateCheckbox, CreateSlider, CreateDropdown) are missing on purpose,
    -- and so is opening the window (Settings.OpenToCategory): reading any name the stand-in
    -- does not have raises an error.
    game.pages = {} -- the registered categories, each { name, rows, inAddOnList }
    game.delegatedCalls = 0 -- calls made through CreateSecureDelegate, when the test provides it

    local madeHere = {} -- categories and rows the stand-in made
    local function made(object)
        madeHere[object] = true
        return object
    end

    env.Settings = setmetatable({
        RegisterVerticalLayoutCategory = function(name)
            assert(type(name) == "string", "a category needs a name")
            local page = made({ name = name, rows = {}, inAddOnList = false })
            game.pages[#game.pages + 1] = page
            return page, made({})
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
    env.CreateSettingsButtonInitializer = function(name, buttonText, buttonClick, tooltip, addSearchTags)
        assert(type(name) == "string" and type(buttonText) == "string", "a button row needs its two texts")
        assert(type(buttonClick) == "function", "a button row needs its click")
        assert(tooltip == nil or type(tooltip) == "string", "a tooltip is text")
        -- Blizzard asserts that this is given; with true it adds the search words in the caller's
        -- own context, which an addon must not do.
        assert(addSearchTags == false, "addSearchTags must be false for an addon")
        return made({
            template = "SettingButtonControlTemplate",
            name = name,
            buttonText = buttonText,
            buttonClick = buttonClick,
            tooltip = tooltip,
        })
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

    function game.page()
        return game.pages[1]
    end

    function game.pressPageButton()
        for _, row in ipairs(game.pages[1].rows) do
            if row.buttonClick then
                row.buttonClick(newWidget(nil, nil), "LeftButton", false)
                return
            end
        end
        error("the page has no button")
    end

    env.UIParent = env.CreateFrame("Frame", "UIParent")
    -- The minimap: 140 across, its centre at 500, 400 on a screen with scale 1.
    local minimap = env.CreateFrame("Frame", "Minimap", env.UIParent)
    function minimap:GetWidth()
        return 140
    end
    function minimap:GetCenter()
        return 500, 400
    end
    game.cursor = { x = 0, y = 0 }
    env.GetCursorPosition = function()
        return game.cursor.x, game.cursor.y
    end

    game.tooltip = { shown = false, lines = {} }
    env.GameTooltip = {
        SetOwner = function(_, owner, anchor)
            assert(type(owner) == "table" and type(anchor) == "string", "SetOwner needs a frame and an anchor")
            game.tooltip = { owner = owner, shown = false, lines = {} }
        end,
        SetText = function(_, text)
            assert(type(text) == "string", "tooltip text")
            game.tooltip.lines = { text }
        end,
        AddLine = function(_, text)
            assert(type(text) == "string", "tooltip text")
            table.insert(game.tooltip.lines, text)
        end,
        Show = function()
            game.tooltip.shown = true
        end,
        Hide = function()
            game.tooltip.shown = false
        end,
        IsShown = function()
            return game.tooltip.shown
        end,
        GetPrimaryTooltipData = function()
            return game.tooltip.data
        end,
        GetName = function()
            return "GameTooltip"
        end,
        NumLines = function()
            return #game.tooltip.lines
        end,
    }
    -- The client names a tooltip's lines after the tooltip.
    for index = 1, 30 do
        env["GameTooltipTextLeft" .. index] = {
            GetText = function()
                return game.tooltip.lines[index]
            end,
        }
    end

    local tooltipCalls = { [env.Enum.TooltipDataType.Item] = {}, [env.Enum.TooltipDataType.Unit] = {} }
    local nameLineCalls = {}
    env.TooltipDataProcessor = {
        AddTooltipPostCall = function(tooltipType, callback)
            local calls = assert(tooltipCalls[tooltipType], "only item and unit tooltips are expected")
            calls[#calls + 1] = callback
        end,
        --- The game tells of each line it has added to a tooltip, to those who asked for lines of its kind.
        AddLinePostCall = function(lineType, callback)
            assert(lineType == env.Enum.TooltipDataLineType.ItemName, "only the item's name line is expected")
            nameLineCalls[#nameLineCalls + 1] = callback
        end,
    }
    env.TooltipUtil = {
        GetDisplayedItem = function()
            local link = game.tooltip.data and game.tooltip.data.shownLink
            return link and "Item", link
        end,
    }

    --- The mouse moves onto a unit, or off every unit with nil: the game builds the tooltip anew, then tells the
    --- addons. Returns the lines the addon added.
    function game.pointAt(guid)
        game.guids.mouseover = guid
        game.tooltip = { shown = guid ~= nil, lines = {}, data = guid and { type = 2, guid = guid } }
        if guid then
            for _, callback in ipairs(tooltipCalls[env.Enum.TooltipDataType.Unit]) do
                callback(env.GameTooltip, game.tooltip.data)
            end
        end
        return game.tooltip.lines
    end

    game.sounds = {}
    env.SOUNDKIT = {
        IG_MAINMENU_OPEN = 850,
        IG_MAINMENU_CLOSE = 851,
        IG_MAINMENU_OPTION_CHECKBOX_ON = 856,
        IG_MAINMENU_OPTION_CHECKBOX_OFF = 857,
    }
    env.PlaySound = function(sound)
        assert(type(sound) == "number", "PlaySound needs a sound kit id")
        game.sounds[#game.sounds + 1] = sound
    end
    env.DEFAULTS = "Defaults"
    env.MinimalSliderWithSteppersMixin = {
        Label = { Left = 1, Right = 2, Top = 3, Min = 4, Max = 5 },
        Event = { OnValueChanged = "OnValueChanged" },
    }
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

    function game.panel()
        return env.JustBetterCharacterPaneControlPanel
    end

    local function find(root, text)
        if root.text == text then
            return root
        end
        for _, fontString in ipairs(root.fontStrings) do
            if fontString.text == text then
                return root
            end
        end
        for _, child in ipairs(root.children) do
            if not child.isFontString then
                local found = find(child, text)
                if found then
                    return found
                end
            end
        end
        return nil
    end

    function game.control(label)
        local panel = assert(game.panel(), "the control panel has not been opened")
        return assert(find(panel, label), "the control panel has no control labelled " .. label)
    end

    local function sliderOf(row)
        for _, child in ipairs(row.children) do
            if child.template == "MinimalSliderWithSteppersTemplate" then
                return child
            end
        end
        return nil
    end

    --- The player clicks a frame: a check box flips first, as the client does it.
    function game.click(frame)
        if frame.kind == "CheckButton" then
            frame.checked = not frame.checked
        end
        if frame.scripts.OnClick then
            frame.scripts.OnClick(frame, "LeftButton", false)
        end
        for _, hook in ipairs(frame.hooks.OnClick or {}) do
            hook(frame, "LeftButton", false)
        end
    end

    function game.choose(label, value)
        local control = game.control(label)
        if control.kind == "CheckButton" then
            if control:GetChecked() ~= value then
                game.click(control)
            end
        else
            assert(sliderOf(control), label .. " is neither a check box nor a slider"):SetValue(value)
        end
        return control
    end

    --- What the control panel shows, top to bottom: one line per header and control, "[Header]",
    --- "[x] Name", "[ ] Name" or "Name: value".
    function game.panelRows()
        local panel = assert(game.panel(), "the control panel has not been opened")
        local inset
        for _, child in ipairs(panel.children) do
            if child.template == "InsetFrameTemplate" then
                inset = child
            end
        end
        local lines = {}
        for _, child in ipairs(assert(inset, "the control panel has no inset").children) do
            if child.Title then
                lines[#lines + 1] = "[" .. child.Title.text .. "]"
            elseif child.kind == "CheckButton" then
                lines[#lines + 1] = (child:GetChecked() and "[x] " or "[ ] ") .. child.fontStrings[1].text
            elseif sliderOf(child) then
                lines[#lines + 1] = child.fontStrings[1].text .. ": " .. sliderOf(child).rightText
            end
        end
        return lines
    end

    function game.minimapButton()
        for _, child in ipairs(minimap.children) do
            if child.kind == "Button" then
                return child
            end
        end
        return nil
    end

    function game.hover(frame)
        if frame.scripts.OnEnter then
            frame.scripts.OnEnter(frame)
        end
        for _, hook in ipairs(frame.hooks.OnEnter or {}) do
            hook(frame)
        end
        return game.tooltip
    end

    --- The player drags a frame with the left button and lets go with the mouse at x, y.
    --- `settle`, if given, runs before the release: what the client does to the frame meanwhile.
    function game.drag(frame, x, y, settle)
        frame.scripts.OnDragStart(frame, "LeftButton")
        game.cursor = { x = x, y = y }
        if frame.scripts.OnUpdate then
            frame.scripts.OnUpdate(frame, 0.02)
        end
        if settle then
            settle()
        end
        frame.scripts.OnDragStop(frame)
    end

    local function idsOf(hyperlink)
        local itemId, enchantId = hyperlink:match("item:(%d+):(%d*)")
        return tonumber(itemId), tonumber(enchantId)
    end

    env.GetInventoryItemLink = function(unit, slotId)
        local link = game.worn[unit] and game.worn[unit][slotId]
        if link and link ~= game.SECRET and game.items[idsOf(link)].linkless then
            return nil
        end
        return link
    end
    env.GetInventoryItemID = function(unit, slotId)
        local link = game.worn[unit] and game.worn[unit][slotId]
        return link and (link == game.SECRET and link or (idsOf(link)))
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
            return itemId, "", "", item.equipLoc, 0, item.classID, item.subClassID
        end,
        GetItemQualityColor = function(quality)
            return quality / 10, 0.5, 0.5, "ff808080"
        end,
        GetItemQualityByID = function(itemId)
            return game.items[itemId].quality
        end,
    }

    game.bags = {} -- bag id -> slot -> { link, count }
    env.C_Container = {
        GetContainerItemInfo = function(bagId, slot)
            local entry = game.bags[bagId] and game.bags[bagId][slot]
            if not entry then
                return nil
            end
            local item = game.items[idsOf(entry.link)]
            return {
                hyperlink = not item.linkless and entry.link or nil,
                quality = item.quality,
                stackCount = entry.count,
            }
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

    function game.item(itemId, fields)
        local item = {
            level = 60,
            quality = 3,
            classID = 4,
            subClassID = 4,
            equipLoc = "INVTYPE_CHEST",
            cached = true,
            name = "Item " .. itemId,
        }
        for key, value in pairs(fields or {}) do
            item[key] = value
        end
        game.items[itemId] = item
        return item
    end

    function game.wear(unit, slotId, itemId, enchantId)
        if not game.items[itemId] then
            game.item(itemId)
        end
        game.worn[unit] = game.worn[unit] or {}
        game.worn[unit][slotId] = ("item:%d:%s:::::::60:1484::75:::::::"):format(itemId, enchantId or "")
    end

    local function linkOf(itemId, enchantId)
        if not game.items[itemId] then
            game.item(itemId)
        end
        return ("item:%d:%s:::::::60:1484::75:::::::"):format(itemId, enchantId or "")
    end

    --- One of Blizzard's bag windows with its item buttons. Make it before game.load(): the client has its bag
    --- windows before any addon loads.
    function game.bagWindow(bagId, slots)
        local window = env.CreateFrame("Frame", "ContainerFrame" .. (bagId + 1), env.UIParent)
        window.buttons = {}
        for slot = 1, slots do
            local button = env.CreateFrame("ItemButton", nil, window)
            button.id, button.bagId = slot, bagId
            button.Count = button:CreateFontString()
            button.Count.shown = false
            window.buttons[slot] = button
        end
        function window:UpdateItems() end
        function window:EnumerateValidItems()
            return ipairs(self.buttons)
        end
        return window
    end

    --- Puts an item in a bag slot, or empties the slot with no item id.
    function game.putInBag(bagId, slot, itemId, count)
        game.bags[bagId] = game.bags[bagId] or {}
        game.bags[bagId][slot] = itemId and { link = linkOf(itemId), count = count or 1 } or nil
    end

    --- What the addon shows on a bag button: { text, color, outline }, or nil when it put nothing there.
    function game.bagText(window, slot)
        local holder
        for _, child in ipairs(window.buttons[slot].children) do
            -- Ours is the first frame on the button: another addon's comes later.
            if child.kind == "Frame" and not holder then
                holder = child
            end
        end
        local level = holder and holder.fontStrings[1]
        return level and { text = level.text, color = level.color, outline = level.font and level.font[3] }
    end

    --- The mouse rests on an item: the game builds the tooltip line by line, telling the addons of the name line and
    --- then of the finished tooltip. `options`, all optional:
    ---   native   the game's own lines below the name
    ---   addons   lines that other addons added before our turn at the finished tooltip
    ---   tooltip  a tooltip frame that is not one of the game's four
    ---   link     the item's link, when it is not the plain one (a hidden value, say)
    ---   stale    true: while it is built, the tooltip still answers with the data of what it showed before
    ---   restricted  true: the game restricts the tooltip's data, as it does inside instances
    ---   makes    the id of the item this one, a recipe, makes: the game gives that item's link for the tooltip and
    ---            names it below the recipe's name, above the native lines
    ---   makesUntold  true: the game does not tell the addons of the made item's name line
    --- Returns the lines below the name, without their colour codes.
    function game.hoverItem(itemId, options)
        options = options or {}
        local link = options.link or linkOf(options.makes or itemId)
        local tooltip = options.tooltip or env.GameTooltip
        local name = game.items[itemId].name
        local data = { type = 0, id = itemId, hyperlink = link, shownLink = link, lines = {} }
        data.lines[1] = { leftText = name, type = env.Enum.TooltipDataLineType.ItemName }
        local madeLine
        if options.makes then
            madeLine = { leftText = game.items[options.makes].name, type = env.Enum.TooltipDataLineType.ItemName }
            data.lines[2] = madeLine
        end
        for _, line in ipairs(options.native or {}) do
            data.lines[#data.lines + 1] = { leftText = line, type = 0 }
        end
        local shownBefore = game.tooltip.data
        game.tooltip = { shown = true, lines = { name }, data = options.stale and shownBefore or data }
        if options.restricted then
            game.restricted[data] = true
        end
        for _, callback in ipairs(nameLineCalls) do
            callback(tooltip, data.lines[1])
        end
        if madeLine then
            table.insert(game.tooltip.lines, madeLine.leftText)
            for _, callback in ipairs(options.makesUntold and {} or nameLineCalls) do
                callback(tooltip, madeLine)
            end
        end
        game.tooltip.data = data
        for _, line in ipairs(options.native or {}) do
            table.insert(game.tooltip.lines, line)
        end
        for _, line in ipairs(options.addons or {}) do
            table.insert(game.tooltip.lines, line)
        end
        for _, callback in ipairs(tooltipCalls[env.Enum.TooltipDataType.Item]) do
            callback(tooltip, data)
        end
        local below = {}
        for index = 2, #game.tooltip.lines do
            below[#below + 1] = game.plain(game.tooltip.lines[index])
        end
        return below
    end

    --- A client that does not tell addons of single tooltip lines. Call before game.load().
    function game.withoutLineCalls()
        env.TooltipDataProcessor.AddLinePostCall = nil
    end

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

    --- One of the addon's sections in the character pane's stats box, the item level's unless another title is
    --- given: { title, value, color, shown, bottom }, or nil when the addon made none. `bottom` is how far the
    --- section stands above the list.
    function game.section(title)
        title = title or "Item Level"
        local box = env.CharacterStatsPaneScrollBox
        if not box then
            return nil
        end
        local catcher, section
        for _, child in ipairs(box.children) do
            if child ~= box.ScrollBox then
                if child.scripts.OnMouseWheel then
                    catcher = child
                end
                for _, block in ipairs(child.children) do
                    if block.value and block.children[1].Title.text == title then
                        section = block
                    end
                end
            end
        end
        if not section then
            return nil
        end
        local _, _, _, _, listTop = box.ScrollBox:GetPoint(1)
        return {
            title = title,
            value = section.value.text,
            color = section.value.color,
            shown = section.shown,
            bottom = section.points[1] and section.points[1][5],
            catcher = catcher,
            listTop = listTop,
        }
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
            enchantLines = enchant.maxLines,
            levelOutline = level.font and level.font[3],
        }
    end

    --- The addon's two lines beside the trinkets of a window: { average, score } texts without their colour codes,
    --- `raw` with them, and where the two lines are anchored.
    function game.summary(prefix)
        local slot = assert(env[prefix .. "Trinket1Slot"], "no second trinket for " .. prefix)
        for _, child in ipairs(slot.parent.children) do
            local average, score = child.fontStrings[1], child.fontStrings[2]
            if average and score and average.points[1] and average.points[1][2] == slot then
                return {
                    average = game.plain(average.text),
                    score = game.plain(score.text),
                    raw = { average.text, score.text },
                    labelColor = average.color,
                    averagePoint = average.points[1],
                    scorePoint = score.points[1],
                }
            end
        end
        return nil
    end

    function game.plain(text)
        return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end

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
