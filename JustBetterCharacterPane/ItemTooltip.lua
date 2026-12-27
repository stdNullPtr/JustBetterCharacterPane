-- One line in the tooltip of a piece of gear: its gear score, and its item level where the tooltip has none.
--
-- On this client the game's own tooltip names the item level, and other addons add figures of their own. Nobody
-- announces that, but what is on the tooltip when our turn comes can be read, and is not said a second time.
local _, ns = ...

local L, Gear, GearScore, ItemLink, LevelColor = ns.L, ns.Gear, ns.GearScore, ns.ItemLink, ns.LevelColor

-- The game's tooltip, the one a clicked link opens, and the two that compare with what is worn.
local NAMES = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }

local ours = {} -- tooltip frame -> true
local levelPattern -- matches the game's own "Item Level 62" line, when the client has the wording

local function plain(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

--- A Lua pattern for a line made with a format string that holds one number, such as "Item Level %d".
local function patternOf(format)
    local pattern = format:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
    -- "%d", or "%1$d" in a language that orders its words: its dollar sign has just been escaped.
    return (pattern:gsub("%%%d?%%?%$?d", "%%d+"))
end

--- @return boolean hasLevel The tooltip names the item level
--- @return boolean hasScore The tooltip names a gear score
local function alreadyOn(tooltip)
    local name = tooltip:GetName()
    local hasLevel, hasScore = false, false
    -- The first line is the item's name.
    for i = 2, tooltip:NumLines() do
        local line = ns.Global(name .. "TextLeft" .. i)
        local text = line and Gear.visible(line:GetText())
        if type(text) == "string" then
            text = plain(text)
            local lower = text:lower()
            if (levelPattern and text:find(levelPattern)) or lower:find("%f[%a]ilvl:?%s*%d") then
                hasLevel = true
            end
            if lower:find("gear ?score") or lower:find("%f[%a]gs:?%s*%d") then
                hasScore = true
            end
        end
    end
    return hasLevel, hasScore
end

local function linkOf(tooltip, data)
    local link = Gear.visible(data.hyperlink)
    if type(link) == "string" then
        return link
    end
    local util = ns.Global("TooltipUtil")
    if util and util.GetDisplayedItem then
        local _, shown = util.GetDisplayedItem(tooltip)
        return Gear.visible(shown)
    end
    return nil
end

-- Runs for every item tooltip and again whenever the game rebuilds one.
local function onItemTooltip(tooltip, data)
    local settings = ns.db.settings
    if not settings.showItemTooltip or not ours[tooltip] then
        return
    end
    local itemId, _, itemString = ItemLink.parse(linkOf(tooltip, data))
    if not itemId or not itemString then
        return
    end
    local _, _, _, equipLoc = C_Item.GetItemInfoInstant(itemId)
    if not GearScore.isGear(equipLoc) then
        return
    end
    local itemLevel = Gear.visible(C_Item.GetDetailedItemLevelInfo(itemString))
    if type(itemLevel) ~= "number" or itemLevel <= 0 then
        return
    end
    local quality = Gear.visible(C_Item.GetItemQualityByID(itemId))
    local hasLevel, hasScore = alreadyOn(tooltip)
    local red, green, blue = ns.ColorForItem(itemLevel, Gear.unitLevel("player"), quality)
    local parts = {}
    if not hasLevel then
        parts[#parts + 1] = L.SHORT_ITEM_LEVEL .. " " .. LevelColor.wrap(tostring(itemLevel), red, green, blue)
    end
    if settings.showGearScore and not hasScore and type(quality) == "number" then
        local score = GearScore.item(itemLevel, quality, equipLoc)
        if score > 0 then
            parts[#parts + 1] = L.SHORT_GEAR_SCORE .. " " .. LevelColor.wrap(tostring(score), red, green, blue)
        end
    end
    if #parts > 0 then
        tooltip:AddLine(table.concat(parts, "  "))
    end
end

ns.modules[#ns.modules + 1] = function()
    local processor = ns.Global("TooltipDataProcessor")
    local itemType = Enum.TooltipDataType and Enum.TooltipDataType.Item
    if not processor or itemType == nil then
        ns.log:warn("tooltip", "the client has no item tooltips to add to: nothing is added to them")
        return
    end
    for _, name in ipairs(NAMES) do
        local tooltip = ns.Global(name)
        if tooltip then
            ours[tooltip] = true
        end
    end
    local wording = ns.Global("ITEM_LEVEL")
    levelPattern = type(wording) == "string" and patternOf(wording) or nil
    processor.AddTooltipPostCall(itemType, function(tooltip, data)
        ns.Safe(onItemTooltip, tooltip, data)
    end)
end
