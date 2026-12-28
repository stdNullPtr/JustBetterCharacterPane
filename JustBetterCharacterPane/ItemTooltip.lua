-- Two lines in the tooltip of a piece of gear, right below its name, where the game puts an item level on the clients
-- that show one: the item level, where the tooltip has none, and the gear score.
--
-- The game tells addons about each line it has just added. Lines of ours added at the name's turn land below the
-- name, and the game goes on below them; nothing of the game's own tooltip data is changed. On a client that does
-- not tell, the lines go at the foot of the tooltip.
--
-- A recipe's tooltip is the exception: the link the game gives for it is of the item the recipe makes. The figures
-- are that item's, so they go below its name further down, or nowhere when the game does not tell of that line.
--
-- Other addons add figures of their own without announcing it. What the game's data and the finished tooltip show
-- can be read, though, and is not said a second time.
local _, ns = ...

local L, Gear, GearScore, ItemLink = ns.L, ns.Gear, ns.GearScore, ns.ItemLink

-- The game's tooltip, the one a clicked link opens, and the two that compare with what is worn.
local NAMES = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }

local ours = {} -- tooltip frame -> true
local itemType -- Enum.TooltipDataType.Item
local levelWording -- the game's "Item Level %d", when the client has it
local levelPattern -- matches a line made with it
local levelLabel -- the game's words for an item level, or ours
local nameLine -- Enum.TooltipDataLineType.ItemName
local saidWhere = false -- the log has it where the first tooltip's lines went
-- The gold of a tooltip's body text.
local gold = { 1, 0.82, 0 }
-- Tooltip frame -> { data, level, score }: the tooltip being built whose lines went below the name, and which.
local placed = {}
-- Another addon was seen to add the figure to item tooltips, after our turn below the name. It is left to that addon
-- until the next reload.
local foreignLevel, foreignScore = false, false

local function plain(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""))
end

--- nil for a hidden value and for a table the game restricts, which reading from would raise an error: inside
--- instances all tooltip data is restricted. Otherwise the table.
local function open(value)
    value = Gear.visible(value)
    if type(value) ~= "table" then
        return nil
    end
    local isRestricted = ns.Global("issecrettable")
    if isRestricted and isRestricted(value) then
        return nil
    end
    return value
end

--- A Lua pattern for a line made with a format string that holds one number, such as "Item Level %d".
local function patternOf(format)
    local pattern = format:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
    -- "%d", or "%1$d" in a language that orders its words: its dollar sign has just been escaped.
    return (pattern:gsub("%%%d?%%?%$?d", "%%d+"))
end

--- @return boolean namesLevel
--- @return boolean namesScore
local function read(text)
    text = Gear.visible(text)
    if type(text) ~= "string" then
        return false, false
    end
    -- Only a line that starts with the figure's name and goes on with a number: a line that merely mentions the
    -- words must not make ours stay away.
    text = plain(text)
    local lower = text:lower()
    local namesLevel = (levelPattern and text:find(levelPattern) ~= nil)
        or lower:find("^item ?level:?%s*%d") ~= nil
        or lower:find("^ilvl:?%s*%d") ~= nil
    local namesScore = lower:find("^gear ?score:?%s*%d") ~= nil or lower:find("^gs:?%s*%d") ~= nil
    return namesLevel, namesScore
end

--- How many lines of the finished tooltip name an item level, and how many a gear score.
local function countOn(tooltip)
    local name = tooltip:GetName()
    local levels, scores = 0, 0
    -- The first line is the item's name.
    for i = 2, tooltip:NumLines() do
        local line = ns.Global(name .. "TextLeft" .. i)
        local namesLevel, namesScore = read(line and line:GetText())
        levels = levels + (namesLevel and 1 or 0)
        scores = scores + (namesScore and 1 or 0)
    end
    return levels, scores
end

--- Whether the game's own lines for the item, of which only the name is on the tooltip yet, name its level.
local function gameNamesLevel(data)
    local lines = open(data.lines)
    if not lines then
        return false
    end
    for i = 1, #lines do
        local line = open(lines[i])
        if line and read(line.leftText) then
            return true
        end
    end
    return false
end

--- Whether the name line the game has just added is one of this data's lines. A tooltip keeps the data of what it
--- showed last, and that must not be taken for the item whose tooltip is being built.
local function holdsLine(data, nameLineData)
    local lines = open(data.lines)
    if not lines then
        return false
    end
    local name = Gear.visible(nameLineData.leftText)
    for i = 1, #lines do
        local line = open(lines[i])
        if line == nameLineData then
            return true
        end
        if line and type(name) == "string" and Gear.visible(line.type) == nameLine then
            return Gear.visible(line.leftText) == name
        end
    end
    return false
end

--- Whether the name line the game has just added is a later name of this data's than its first, and another name
--- than that one: the name of what a recipe makes.
local function holdsLaterName(data, nameLineData, firstName)
    local lines = open(data.lines)
    local name = Gear.visible(nameLineData.leftText)
    if not lines or type(name) ~= "string" or name == firstName then
        return false
    end
    local pastFirst = false
    for i = 1, #lines do
        local line = open(lines[i])
        if line then
            local isName = Gear.visible(line.type) == nameLine
            if pastFirst and (line == nameLineData or (isName and Gear.visible(line.leftText) == name)) then
                return true
            end
            pastFirst = pastFirst or isName
        end
    end
    return false
end

--- The data of the tooltip that is being built or was built last.
local function dataOf(tooltip)
    local building = open(tooltip.processingInfo)
    local data = building and open(building.tooltipData)
    if not data and tooltip.GetPrimaryTooltipData then
        data = open(tooltip:GetPrimaryTooltipData())
    end
    return data
end

local function sayWhere(where)
    if not saidWhere then
        saidWhere = true
        ns.log:info("tooltip", "the first item tooltip got its lines %s", where)
    end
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

--- @return number? itemLevel nil for what is not gear, or not known
--- @return number score 0 for an item that scores nothing, and with the gear score switched off
--- @return boolean made The figures are not of the tooltip's own item: a recipe's tooltip is the recipe's, and the
---   link the game gives for it is of what the recipe makes.
local function figuresOf(tooltip, data)
    local itemId, _, itemString = ItemLink.parse(linkOf(tooltip, data))
    if not itemId or not itemString then
        return nil, 0, false
    end
    local _, _, _, equipLoc = C_Item.GetItemInfoInstant(itemId)
    if not GearScore.isGear(equipLoc) then
        return nil, 0, false
    end
    local itemLevel = Gear.visible(C_Item.GetDetailedItemLevelInfo(itemString))
    if type(itemLevel) ~= "number" or itemLevel <= 0 then
        return nil, 0, false
    end
    local own = Gear.visible(data.id)
    local made = type(own) == "number" and own ~= itemId
    local quality = Gear.visible(C_Item.GetItemQualityByID(itemId))
    if not ns.db.settings.showGearScore or type(quality) ~= "number" then
        return itemLevel, 0, made
    end
    return itemLevel, GearScore.item(itemLevel, quality, equipLoc), made
end

local function addLevel(tooltip, itemLevel)
    local text = levelWording and levelWording:format(itemLevel) or (levelLabel .. " " .. itemLevel)
    tooltip:AddLine(text, gold[1], gold[2], gold[3])
end

local function addScore(tooltip, score)
    tooltip:AddLine(L.GEAR_SCORE .. " " .. score, gold[1], gold[2], gold[3])
end

--- Adds the lines below the name the game has just added, and notes on the entry which.
local function place(tooltip, entry, itemLevel, score)
    entry.level = not foreignLevel and not gameNamesLevel(entry.data)
    entry.score = score > 0 and not foreignScore
    if entry.level then
        addLevel(tooltip, itemLevel)
    end
    if entry.score then
        addScore(tooltip, score)
    end
    sayWhere("below the name")
end

local function isOurs(tooltip, data)
    return ns.db.settings.showItemTooltip and ours[tooltip] and Gear.visible(data.type) == itemType
end

-- The game has just added the item's name to a tooltip.
local function onNameLine(tooltip, nameLineData)
    nameLineData = open(nameLineData)
    local data = nameLineData and dataOf(tooltip)
    if not nameLineData or not data or not isOurs(tooltip, data) then
        return
    end
    local before = placed[tooltip]
    if before and before.data == data then
        -- A recipe's tooltip names a second item, the one it makes: the figures are that item's.
        local made = before.made
        if made and holdsLaterName(data, nameLineData, made.recipeName) then
            before.made = nil
            place(tooltip, before, made.itemLevel, made.score)
        end
        return
    end
    placed[tooltip] = nil
    if not holdsLine(data, nameLineData) then
        return
    end
    local itemLevel, score, made = figuresOf(tooltip, data)
    if not itemLevel then
        return
    end
    local entry = { data = data, level = false, score = false }
    placed[tooltip] = entry
    if made then
        -- Below the recipe's own name they would read as the recipe's.
        entry.made = { itemLevel = itemLevel, score = score, recipeName = Gear.visible(nameLineData.leftText) }
        return
    end
    place(tooltip, entry, itemLevel, score)
end

-- Runs for every finished item tooltip and again whenever the game rebuilds one.
local function onItemTooltip(tooltip, data)
    data = open(data)
    if not data or not isOurs(tooltip, data) then
        return
    end
    local levels, scores = countOn(tooltip)
    local below = placed[tooltip]
    if below and below.data == data then
        placed[tooltip] = nil
        -- More of a figure than we put there: an addon that had its turn after the name's adds it too.
        if not foreignLevel and levels > (below.level and 1 or 0) and not gameNamesLevel(data) then
            foreignLevel = true
            ns.log:info("tooltip", "another addon adds the item level to item tooltips: ours is left out")
        end
        if not foreignScore and scores > (below.score and 1 or 0) then
            foreignScore = true
            ns.log:info("tooltip", "another addon adds a gear score to item tooltips: ours is left out")
        end
        return
    end
    -- The name's turn never came: the lines go at the foot. Not on a recipe, where they are of what it makes.
    local itemLevel, score, made = figuresOf(tooltip, data)
    if not itemLevel or made then
        return
    end
    if levels == 0 then
        addLevel(tooltip, itemLevel)
    end
    if scores == 0 and score > 0 then
        addScore(tooltip, score)
    end
    sayWhere("at the foot")
end

ns.modules[#ns.modules + 1] = function()
    local processor = ns.Global("TooltipDataProcessor")
    itemType = Enum.TooltipDataType and Enum.TooltipDataType.Item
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
    -- A wording that orders its words ("%1$d") is not one that every format call takes.
    levelWording = type(wording) == "string" and wording:find("%d", 1, true) and wording or nil
    levelPattern = type(wording) == "string" and patternOf(wording) or nil
    levelLabel = ns.Global("STAT_AVERAGE_ITEM_LEVEL") or L.ITEM_LEVEL
    local color = ns.Global("NORMAL_FONT_COLOR")
    if color and color.r and color.g and color.b then
        gold = { color.r, color.g, color.b }
    end

    nameLine = Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemName
    local belowName = nameLine ~= nil and type(processor.AddLinePostCall) == "function"
    if belowName then
        processor.AddLinePostCall(nameLine, function(tooltip, nameLineData)
            ns.Safe(onNameLine, tooltip, nameLineData)
        end)
    end
    processor.AddTooltipPostCall(itemType, function(tooltip, data)
        ns.Safe(onItemTooltip, tooltip, data)
    end)
    ns.log:info("tooltip", "item tooltips: lines %s", belowName and "below the name" or "at the foot")
end
