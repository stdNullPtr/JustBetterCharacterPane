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
    self.points[#self.points + 1] = { point, relativeTo, relativePoint, x, y }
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

for _, method in ipairs({ "SetAllPoints", "SetWordWrap", "SetMaxLines", "SetWidth", "SetJustifyH" }) do
    Widget[method] = function() end
end
for method, value in pairs({ GetLeft = 100, GetTop = 500, GetWidth = 37, GetHeight = 37, GetEffectiveScale = 1 }) do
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
        local title, value
        for _, child in ipairs(box.children) do
            if child.Title then
                title = child.Title.text
            elseif child ~= box.ScrollBox and child.fontStrings[1] then
                value = child.fontStrings[1]
            end
        end
        if not title or not value then
            return nil
        end
        return { title = title, value = value.text, color = value.color }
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
