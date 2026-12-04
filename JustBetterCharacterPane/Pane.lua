-- Draws item level and enchant next to the gear slots of the character pane and the inspect
-- window. Blizzard's frames are left as they are: each slot only gets two text lines of ours.
local _, ns = ...

local L, Gear, Rules, LevelColor = ns.L, ns.Gear, ns.Rules, ns.LevelColor

-- Where the text sits relative to its slot. Both windows have the same arrangement: a column of
-- slots on each side of the model with room towards the middle, and the weapons in a row below.
-- The middle weapon has neighbours on both sides, so its text goes above. `after` names a slot
-- that, when shown, sits where the text would go (the ammo slot next to the ranged weapon).
-- `weapon` marks the two outer slots of the weapon row.
local SLOTS = {
    { name = "Head", side = "RIGHT" },
    { name = "Neck", side = "RIGHT" },
    { name = "Shoulder", side = "RIGHT" },
    { name = "Back", side = "RIGHT" },
    { name = "Chest", side = "RIGHT" },
    { name = "Wrist", side = "RIGHT" },
    { name = "Hands", side = "LEFT" },
    { name = "Waist", side = "LEFT" },
    { name = "Legs", side = "LEFT" },
    { name = "Feet", side = "LEFT" },
    { name = "Finger0", side = "LEFT" },
    { name = "Finger1", side = "LEFT" },
    { name = "Trinket0", side = "LEFT" },
    { name = "Trinket1", side = "LEFT" },
    { name = "MainHand", side = "LEFT", weapon = true },
    { name = "SecondaryHand", side = "TOP" },
    { name = "Ranged", side = "RIGHT", after = "Ammo", weapon = true },
}

local JUSTIFY = { RIGHT = "LEFT", LEFT = "RIGHT", TOP = "CENTER" }

-- How wide the enchant text may be, from the slot positions measured in game (2026-12-04, in
-- the window's own units). `column` is for the slots beside the model, `top` for the middle
-- weapon, `weapon` for the outer weapons.
--
-- Character pane: the columns' inner edges are 280 apart, and the weapon row lies below the
-- wrist and trinket slots, so the outer weapons' text can run underneath those.
-- `averageBelow` puts the average item level in the pane's lower right corner, where gear score
-- addons have always shown their number: `averageDrop` below the named slot, right edges in
-- line. Below the second trinket there are 66 to the pane's bottom edge; Pawn, which many players
-- run, hangs its button 18 to 39 below that slot, so 46 clears it and still leaves 9 to the edge.
local CHARACTER_LAYOUT = { column = 125, top = 150, weapon = 125, averageBelow = "Trinket1", averageDrop = 46 }
-- Inspect window: the columns are 246 apart. Its weapon row sits between the wrist and trinket
-- slots, 63 from each and half a slot lower. Text centred on an outer weapon would run into the
-- wrist's or trinket's own text, so there it hangs from the slot's bottom edge, on one line.
-- The lower right corner has no room for the average: 38 below the second trinket, taken by the
-- ranged weapon's text and by Pawn's button. It goes on the header line instead.
local INSPECT_LAYOUT = { column = 105, top = 120, weapon = 92, weaponAtBottom = true }

-- Distance from the slot's edge: clear of the border art around the icon.
local GAP = 8
-- Half the height of a line of enchant text: a second line lifts the text block by this much,
-- which keeps it centred on the slot.
local HALF_LINE = 5
local ENCHANT_COLOR = { 0.35, 1, 0.35 }
local MISSING_COLOR = { 1, 0.2, 0.2 }
-- An item's data can arrive after its link. Look again this often, this many times.
local RETRY_SECONDS = 0.5
local MAX_RETRIES = 6

local function newPane(name, prefix, layout, getUnit)
    return {
        name = name,
        prefix = prefix, -- Blizzard names the slot buttons <prefix><slot>Slot
        layout = layout,
        unit = getUnit,
        widgets = {},
        byButton = {},
        retries = 0,
    }
end

local character = newPane("character pane", "Character", CHARACTER_LAYOUT, function()
    return "player"
end)
local inspect = newPane("inspect window", "Inspect", INSPECT_LAYOUT, function()
    local frame = ns.Global("InspectFrame")
    return frame and frame.unit
end)
ns.panes = { character, inspect }

--- Functions called with the pane each time one of the two windows is shown.
ns.onPaneShown = {}

-- Layout ---------------------------------------------------------------------------------------

local function createWidget(pane, button, spec)
    local holder = CreateFrame("Frame", nil, button)
    holder:SetAllPoints(button)
    local level = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local enchant = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local fontFile = level:GetFont()
    if fontFile then
        local size = ns.db.settings.fontSize
        level:SetFont(fontFile, size + 1, "OUTLINE")
        enchant:SetFont(fontFile, size, "OUTLINE")
    end
    local layout = pane.layout
    local width = layout.column
    if spec.side == "TOP" then
        width = layout.top
    elseif spec.weapon then
        width = layout.weapon
    end
    local atBottom = spec.weapon == true and layout.weaponAtBottom == true
    -- A long enchant wraps onto a second line (where there is room for one); what still does not
    -- fit is cut off with an ellipsis instead of running into the other column.
    enchant:SetWidth(width)
    enchant:SetJustifyH(JUSTIFY[spec.side])
    enchant:SetWordWrap(not atBottom)
    enchant:SetMaxLines(atBottom and 1 or 2)
    return {
        name = spec.name,
        side = spec.side,
        after = spec.after,
        atBottom = atBottom,
        width = width,
        button = button,
        slotId = button:GetID(),
        kind = Rules.kindOfSlot[button:GetID()],
        level = level,
        enchant = enchant,
    }
end

--- Anchors the lines that have text. Beside a slot, level and enchant share the slot's height
--- and a single line is centred on it. `wraps` says the enchant takes two lines.
local function place(pane, widget, hasLevel, hasEnchant, wraps)
    local anchor = widget.button
    if widget.after then
        local other = ns.Global(pane.prefix .. widget.after .. "Slot")
        if other and other:IsShown() then
            anchor = other
        end
    end
    local mode = (hasLevel and 1 or 0) + (hasEnchant and 2 or 0) + (wraps and 4 or 0)
    if widget.mode == mode and widget.anchor == anchor then
        return
    end
    widget.mode, widget.anchor = mode, anchor

    local level, enchant, side = widget.level, widget.enchant, widget.side
    level:ClearAllPoints()
    enchant:ClearAllPoints()
    local both = hasLevel and hasEnchant
    if side == "TOP" then
        -- Stacked upwards from the slot: the level, then the enchant, which grows away from it.
        level:SetPoint("BOTTOM", anchor, "TOP", 0, 5)
        if both then
            enchant:SetPoint("BOTTOM", level, "TOP", 0, 1)
        else
            enchant:SetPoint("BOTTOM", anchor, "TOP", 0, 5)
        end
        return
    end
    -- The text hangs off the side of the slot that faces away from its neighbours.
    local slotPoint, textPoint, x = "RIGHT", "LEFT", GAP
    if side == "LEFT" then
        slotPoint, textPoint, x = "LEFT", "RIGHT", -GAP
    end
    if widget.atBottom then
        -- Stacked upwards from the slot's bottom edge: the enchant lowest, the level above it.
        enchant:SetPoint("BOTTOM" .. textPoint, anchor, "BOTTOM" .. slotPoint, x, 0)
        if hasEnchant then
            level:SetPoint("BOTTOM" .. textPoint, enchant, "TOP" .. textPoint, 0, 1)
        else
            level:SetPoint("BOTTOM" .. textPoint, anchor, "BOTTOM" .. slotPoint, x, 0)
        end
    elseif both then
        local lift = wraps and HALF_LINE or 0
        level:SetPoint("BOTTOM" .. textPoint, anchor, slotPoint, x, 1 + lift)
        enchant:SetPoint("TOP" .. textPoint, anchor, slotPoint, x, lift - 1)
    else
        level:SetPoint(textPoint, anchor, slotPoint, x, 0)
        enchant:SetPoint(textPoint, anchor, slotPoint, x, 0)
    end
end

-- Content --------------------------------------------------------------------------------------

local maxLevel
local info = {} -- reused for every read
-- The five colours an item level blends through, worst to best: the client's own quality colours,
-- which follow what the player set up in the game's options.
local palette = LevelColor.STANDARD

local function flagsMissing(unitLevel, settings)
    if not settings.flagMissing then
        return false
    end
    if settings.flagBelowMaxLevel then
        return true
    end
    return unitLevel ~= nil and unitLevel >= maxLevel
end

local refreshPane

local function retryLater(pane)
    if pane.retryQueued or pane.retries >= MAX_RETRIES then
        return
    end
    pane.retryQueued = true
    pane.retries = pane.retries + 1
    C_Timer.After(RETRY_SECONDS, function()
        pane.retryQueued = false
        ns.Safe(refreshPane, pane, false)
    end)
end

local function clear(widget)
    widget.level:SetText("")
    widget.enchant:SetText("")
    widget.shown = nil
    widget.itemLevel = nil
end

-- Summary --------------------------------------------------------------------------------------
-- The average item level of the worn gear: in the window's lower right corner where the layout
-- has room for it, else on the header line after Blizzard's own text ("Level 44 Mage").

-- Distance between the end of Blizzard's header text and ours.
local HEADER_GAP = 8

local function newSummary(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetAllPoints(parent)
    local summary = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local fontFile = summary:GetFont()
    if fontFile then
        summary:SetFont(fontFile, ns.db.settings.fontSize + 1, "OUTLINE")
    end
    return summary
end

local function createSummary(pane, headerName)
    local layout = pane.layout
    for i = 1, #pane.widgets do
        local button = pane.widgets[i].button
        if pane.widgets[i].name == layout.averageBelow then
            -- In the frame that holds the slots: it draws over the model and hides with the slots.
            local summary = newSummary(button:GetParent() or pane.host)
            summary:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -layout.averageDrop)
            pane.summary = summary
            return
        end
    end

    local header = ns.Global(headerName)
    if not header then
        ns.log:warn("pane", "%s: header text %s not found, no average item level there", pane.name, headerName)
        return
    end
    -- Our frame goes into the header's frame, so it hides when that does. A layout frame sizes
    -- itself around its children, and ours must not become one of them: there the window itself
    -- takes our frame.
    local parent = header:GetParent()
    if not parent or type(parent.Layout) == "function" then
        parent = pane.host
    end
    pane.header, pane.summary = header, newSummary(parent)
end

--- The average over the worn items as the slots show them, and how many there are. Used when the
--- game has no average of its own to give.
local function ownAverage(pane)
    local sum, count = 0, 0
    for i = 1, #pane.widgets do
        local level = pane.widgets[i].itemLevel
        if level then
            sum, count = sum + level, count + 1
        end
    end
    if count == 0 then
        return nil, 0
    end
    return sum / count, count
end

local function summarize(pane)
    pane.summaryStale = false
    local summary = pane.summary
    if not summary then
        return
    end
    local unit = pane.unit()
    local settings = ns.db.settings
    local fromGame, own, count
    if unit and settings.showAverage then
        fromGame = Gear.averageLevel(unit)
        own, count = ownAverage(pane)
    end
    local average = fromGame or own
    if not average then
        summary:SetText("")
        pane.summaryTenths = nil
        return
    end

    -- One decimal: a single upgrade moves the average by less than a whole level.
    local tenths = math.floor(average * 10 + 0.5)
    summary:SetText(L.AVERAGE_ITEM_LEVEL:format(tenths / 10))
    local red, green, blue = 1, 1, 1
    local unitLevel = Gear.unitLevel(unit)
    if settings.levelColor == "level" and unitLevel then
        red, green, blue = LevelColor.blend(average - unitLevel, palette)
    end
    summary:SetTextColor(red, green, blue)
    local header = pane.header
    if header then
        -- Blizzard centres its header text whatever its length; ours starts where that ends.
        summary:ClearAllPoints()
        summary:SetPoint("LEFT", header, "CENTER", header:GetStringWidth() / 2 + HEADER_GAP, 0)
    end

    if ns.isDevBuild and pane.summaryTenths ~= tenths then
        ns.log:info(
            "pane",
            "%s average item level %.1f (the game says %s, the %d worn items average %s)",
            pane.name,
            tenths / 10,
            fromGame and ("%.2f"):format(fromGame) or "nothing",
            count,
            own and ("%.2f"):format(own) or "nothing"
        )
    end
    pane.summaryTenths = tenths
end

--- Brings one slot's text up to date. Runs inside Blizzard's own slot update, which fires often,
--- so the usual case (same item as last time) returns after one comparison.
local function show(pane, widget, force)
    local unit = pane.unit()
    local link = unit and Gear.link(unit, widget.slotId)
    if not force and not widget.pending and link == widget.link then
        return
    end
    widget.link = link
    widget.pending = false
    pane.summaryStale = true
    if not link or not Gear.read(unit, widget.slotId, info) then
        clear(widget)
        return
    end
    widget.itemLevel = info.itemLevel

    local settings = ns.db.settings
    local unitLevel = Gear.unitLevel(unit)
    local levelText = ""
    if settings.showItemLevel and info.itemLevel then
        levelText = tostring(info.itemLevel)
    end
    local enchantText, color = "", ENCHANT_COLOR
    if settings.showEnchant then
        if info.enchantId then
            enchantText = info.enchantShort or L.ENCHANTED
        elseif
            flagsMissing(unitLevel, settings)
            and Rules.expectsEnchant(widget.kind, info.takesScope, info.isFishingPole, settings.slots)
        then
            enchantText, color = L.NO_ENCHANT, MISSING_COLOR
        end
    end

    widget.level:SetText(levelText)
    local red, green, blue = 1, 1, 1
    if settings.levelColor == "level" and unitLevel and info.itemLevel then
        -- How high the item is for its wearer. The slot's border already shows the quality.
        red, green, blue = LevelColor.blend(info.itemLevel - unitLevel, palette)
    elseif info.quality then
        -- The call returns a fourth value (a colour code) that must not reach SetTextColor.
        red, green, blue = C_Item.GetItemQualityColor(info.quality)
    end
    widget.level:SetTextColor(red, green, blue)
    widget.enchant:SetText(enchantText)
    widget.enchant:SetTextColor(color[1], color[2], color[3])
    -- The text's width on one line tells whether it wraps, without waiting for the game to lay it out.
    local wraps = enchantText ~= "" and not widget.atBottom and widget.enchant:GetUnboundedStringWidth() > widget.width
    place(pane, widget, levelText ~= "", enchantText ~= "", wraps)

    if info.pending and pane.retries < MAX_RETRIES then
        widget.pending = true
        retryLater(pane)
    end

    -- A development build logs every change of what a slot shows; a release build stays quiet.
    if ns.isDevBuild then
        local shown = levelText .. "|" .. enchantText
        if shown ~= widget.shown then
            widget.shown = shown
            ns.log:info(
                "pane",
                "%s %s: level %s, enchant %s (item %d, enchant id %s%s)",
                pane.name,
                widget.name,
                levelText ~= "" and levelText or "-",
                enchantText ~= "" and ('"' .. enchantText .. '"') or "-",
                info.itemId,
                tostring(info.enchantId),
                info.pending and ", data pending" or ""
            )
        end
    end
end

function refreshPane(pane, force)
    if not pane.host or not pane.host:IsVisible() then
        return
    end
    for i = 1, #pane.widgets do
        show(pane, pane.widgets[i], force)
    end
    summarize(pane)
end

--- Reads every slot of both windows again, for example after a setting changed.
function ns.RefreshAll()
    for i = 1, #ns.panes do
        ns.panes[i].retries = 0
        refreshPane(ns.panes[i], true)
    end
end

-- Hooks ----------------------------------------------------------------------------------------

--- Creates the text for a window's slots and follows Blizzard's updates of them.
--- @param hostName string The frame that holds the slots; its OnShow means "window opened"
--- @param updateName string Blizzard's global function that redraws one slot button
--- @param headerName string Blizzard's text with the character's level and class
local function setUp(pane, hostName, updateName, headerName)
    local host = ns.Global(hostName)
    if not host then
        ns.log:warn("pane", "%s: frame %s not found, nothing is shown there", pane.name, hostName)
        return
    end
    for i = 1, #SLOTS do
        local spec = SLOTS[i]
        local button = ns.Global(pane.prefix .. spec.name .. "Slot")
        -- A slot the client does not use (no ranged slot, say) keeps id 0.
        if button and Rules.kindOfSlot[button:GetID()] then
            local widget = createWidget(pane, button, spec)
            pane.widgets[#pane.widgets + 1] = widget
            pane.byButton[button] = widget
        end
    end
    pane.host = host
    createSummary(pane, headerName)

    host:HookScript("OnShow", function()
        pane.retries = 0
        ns.Safe(refreshPane, pane, true)
        for i = 1, #ns.onPaneShown do
            ns.Safe(ns.onPaneShown[i], pane)
        end
    end)

    local hooked = type(ns.Global(updateName)) == "function"
    if hooked then
        hooksecurefunc(updateName, function(button)
            local widget = pane.byButton[button]
            if widget then
                ns.Safe(show, pane, widget, false)
                if pane.summaryStale then
                    ns.Safe(summarize, pane)
                end
            end
        end)
    end
    ns.log:info(
        "pane",
        "%s: %d slots%s",
        pane.name,
        #pane.widgets,
        hooked and "" or (", " .. updateName .. " is missing so slots update only when the window opens")
    )
    ns.Safe(refreshPane, pane, true)
end

ns.modules[#ns.modules + 1] = function()
    maxLevel = GetMaxLevelForPlayerExpansion()
    ns.log:info("pane", "level cap %s", tostring(maxLevel))

    -- Qualities 0 to 4 are poor, common, uncommon, rare and epic in every version of the game.
    local ownPalette = {}
    for quality = 0, #LevelColor.LEADS - 1 do
        local red, green, blue = C_Item.GetItemQualityColor(quality)
        if not (red and green and blue) then
            ownPalette = nil
            ns.log:warn("pane", "no colour for quality %d from the client, using the standard colours", quality)
            break
        end
        ownPalette[quality + 1] = { red, green, blue }
    end
    palette = ownPalette or LevelColor.STANDARD

    setUp(character, "PaperDollFrame", "PaperDollItemSlotButton_Update", "CharacterLevelText")

    -- The inspect window is a separate Blizzard addon that loads the first time it is needed.
    local INSPECT_ADDON = "Blizzard_InspectUI"
    local function setUpInspect()
        setUp(inspect, "InspectPaperDollFrame", "InspectPaperDollItemSlotButton_Update", "InspectLevelText")
    end
    if C_AddOns.IsAddOnLoaded(INSPECT_ADDON) then
        setUpInspect()
    else
        ns.On("ADDON_LOADED", function(name)
            if name == INSPECT_ADDON then
                ns.Safe(setUpInspect)
            end
        end)
    end

    -- The inspected player's items arrive with this event, after the window opened.
    ns.On("INSPECT_READY", function()
        inspect.retries = 0
        ns.Safe(refreshPane, inspect, true)
    end)

    -- The game works out its average a moment after the gear changed.
    ns.On("PLAYER_AVG_ITEM_LEVEL_UPDATE", function()
        if character.host and character.host:IsVisible() then
            ns.Safe(summarize, character)
        end
    end)

    -- Reaching the level cap is when missing enchants start to be marked.
    ns.On("PLAYER_LEVEL_UP", function()
        C_Timer.After(1, function()
            ns.Safe(refreshPane, character, true)
        end)
    end)

    ns.Command("refresh", L.HELP_REFRESH, function()
        ns.RefreshAll()
        ns.Print(L.REFRESHED)
    end)

    ns.Command("color", L.HELP_COLOR, function(rest)
        local choice = rest:lower()
        if choice == "level" then
            ns.Print(L.COLOR_BY_LEVEL)
        elseif choice == "quality" then
            ns.Print(L.COLOR_BY_QUALITY)
        else
            ns.Print(L.COLOR_USAGE)
            return
        end
        ns.db.settings.levelColor = choice
        ns.log:info("pane", "item level colour set to %s", choice)
        ns.RefreshAll()
    end)
end
