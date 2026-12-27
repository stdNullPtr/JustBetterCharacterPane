-- Two rows at the foot of the tooltip of a piece of gear, a label on the left and its figure on the right, as other
-- addons add theirs: the item level, where the tooltip has none, and the gear score.
--
-- On this client the game's own tooltip names the item level, and other addons add figures of their own. Nobody
-- announces that, but what is on the tooltip when our turn comes can be read, and is not said a second time.
local _, ns = ...

local L, Gear, GearScore, ItemLink = ns.L, ns.Gear, ns.GearScore, ns.ItemLink

-- The game's tooltip, the one a clicked link opens, and the two that compare with what is worn.
local NAMES = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }

local ours = {} -- tooltip frame -> true
local levelPattern -- matches the game's own "Item Level 62" line, when the client has the wording
local levelLabel -- the game's words for an item level, or ours
-- The gold of a tooltip's body text, for the labels.
local labelColor = { 1, 0.82, 0 }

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
            -- Another addon's line, the game's own, or the label of ours when the tooltip is built a second time.
            if (levelPattern and text:find(levelPattern)) or lower:find("%f[%a]ilvl:?%s*%d") or text == levelLabel then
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
    local score = 0
    if settings.showGearScore and not hasScore and type(quality) == "number" then
        score = GearScore.item(itemLevel, quality, equipLoc)
    end
    if hasLevel and score <= 0 then
        return
    end
    local labelRed, labelGreen, labelBlue = labelColor[1], labelColor[2], labelColor[3]
    -- Sets the rows apart from the sell price above them.
    tooltip:AddLine(" ")
    if not hasLevel then
        local red, green, blue = ns.ColorForItem(itemLevel, Gear.unitLevel("player"), quality)
        tooltip:AddDoubleLine(levelLabel, tostring(itemLevel), labelRed, labelGreen, labelBlue, red, green, blue)
    end
    if score > 0 then
        -- One item's score has no scale of its own (the steps of 200 are a whole character's), so it has the
        -- colour of the item's quality. The call returns a fourth value that must not reach the tooltip.
        local red, green, blue = C_Item.GetItemQualityColor(quality)
        tooltip:AddDoubleLine(L.GEAR_SCORE, tostring(score), labelRed, labelGreen, labelBlue, red, green, blue)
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
    levelLabel = ns.Global("STAT_AVERAGE_ITEM_LEVEL") or L.ITEM_LEVEL
    local gold = ns.Global("NORMAL_FONT_COLOR")
    if gold and gold.r and gold.g and gold.b then
        labelColor = { gold.r, gold.g, gold.b }
    end
    processor.AddTooltipPostCall(itemType, function(tooltip, data)
        ns.Safe(onItemTooltip, tooltip, data)
    end)
end
