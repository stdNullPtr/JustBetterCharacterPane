-- Draws item level and enchant next to the gear slots of the character pane and the inspect
-- window. Blizzard's frames are left as they are: each slot only gets two text lines of ours.
local _, ns = ...

local L, Gear, Rules = ns.L, ns.Gear, ns.Rules

-- Where the text sits relative to its slot. Both windows have the same arrangement: a column of
-- slots on each side of the model with room towards the middle, and the weapons in a row below.
-- The middle weapon has neighbours on both sides, so its text goes above. `after` names a slot
-- that, when shown, sits where the text would go (the ammo slot next to the ranged weapon).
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
    { name = "MainHand", side = "LEFT" },
    { name = "SecondaryHand", side = "TOP" },
    { name = "Ranged", side = "RIGHT", after = "Ammo" },
}

local JUSTIFY = { RIGHT = "LEFT", LEFT = "RIGHT", TOP = "CENTER" }

-- Distance from the slot's edge: clear of the border art around the icon.
local GAP = 8
local ENCHANT_COLOR = { 0.35, 1, 0.35 }
local MISSING_COLOR = { 1, 0.2, 0.2 }
-- An item's data can arrive after its link. Look again this often, this many times.
local RETRY_SECONDS = 0.5
local MAX_RETRIES = 6

local function newPane(name, prefix, textWidth, getUnit)
    return {
        name = name,
        prefix = prefix, -- Blizzard names the slot buttons <prefix><slot>Slot
        textWidth = textWidth,
        unit = getUnit,
        widgets = {},
        byButton = {},
        retries = 0,
    }
end

local character = newPane("character pane", "Character", 110, function()
    return "player"
end)
local inspect = newPane("inspect window", "Inspect", 92, function()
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
    -- A long enchant name is cut off with an ellipsis instead of running into the other column.
    enchant:SetWordWrap(false)
    enchant:SetWidth(pane.textWidth)
    enchant:SetJustifyH(JUSTIFY[spec.side])
    return {
        name = spec.name,
        side = spec.side,
        after = spec.after,
        button = button,
        slotId = button:GetID(),
        kind = Rules.kindOfSlot[button:GetID()],
        level = level,
        enchant = enchant,
    }
end

--- Anchors the lines that have text: two lines share the slot's height, one line is centred on it.
local function place(pane, widget, hasLevel, hasEnchant)
    local anchor = widget.button
    if widget.after then
        local other = ns.Global(pane.prefix .. widget.after .. "Slot")
        if other and other:IsShown() then
            anchor = other
        end
    end
    local mode = (hasLevel and 1 or 0) + (hasEnchant and 2 or 0)
    if widget.mode == mode and widget.anchor == anchor then
        return
    end
    widget.mode, widget.anchor = mode, anchor

    local level, enchant, side = widget.level, widget.enchant, widget.side
    level:ClearAllPoints()
    enchant:ClearAllPoints()
    local both = hasLevel and hasEnchant
    if side == "TOP" then
        level:SetPoint("BOTTOM", anchor, "TOP", 0, 5)
        if both then
            enchant:SetPoint("BOTTOM", level, "TOP", 0, 1)
        else
            enchant:SetPoint("BOTTOM", anchor, "TOP", 0, 5)
        end
        return
    end
    -- The text hangs off the side of the slot that faces the middle of the window.
    local slotPoint, textPoint, x = "RIGHT", "LEFT", GAP
    if side == "LEFT" then
        slotPoint, textPoint, x = "LEFT", "RIGHT", -GAP
    end
    if both then
        level:SetPoint("BOTTOM" .. textPoint, anchor, slotPoint, x, 1)
        enchant:SetPoint("TOP" .. textPoint, anchor, slotPoint, x, -1)
    else
        level:SetPoint(textPoint, anchor, slotPoint, x, 0)
        enchant:SetPoint(textPoint, anchor, slotPoint, x, 0)
    end
end

-- Content --------------------------------------------------------------------------------------

local maxLevel
local info = {} -- reused for every read

local function flagsMissing(unit, settings)
    if not settings.flagMissing then
        return false
    end
    if settings.flagBelowMaxLevel then
        return true
    end
    local level = Gear.unitLevel(unit)
    return level ~= nil and level >= maxLevel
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
    if not link or not Gear.read(unit, widget.slotId, info) then
        clear(widget)
        return
    end

    local settings = ns.db.settings
    local levelText = ""
    if settings.showItemLevel and info.itemLevel then
        levelText = tostring(info.itemLevel)
    end
    local enchantText, color = "", ENCHANT_COLOR
    if settings.showEnchant then
        if info.enchantId then
            enchantText = info.enchantShort or L.ENCHANTED
        elseif
            flagsMissing(unit, settings)
            and Rules.expectsEnchant(widget.kind, info.takesScope, info.isFishingPole, settings.slots)
        then
            enchantText, color = L.NO_ENCHANT, MISSING_COLOR
        end
    end

    widget.level:SetText(levelText)
    local red, green, blue = 1, 1, 1
    if info.quality then
        -- The call returns a fourth value (a colour code) that must not reach SetTextColor.
        red, green, blue = C_Item.GetItemQualityColor(info.quality)
    end
    widget.level:SetTextColor(red, green, blue)
    widget.enchant:SetText(enchantText)
    widget.enchant:SetTextColor(color[1], color[2], color[3])
    place(pane, widget, levelText ~= "", enchantText ~= "")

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
local function setUp(pane, hostName, updateName)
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

    setUp(character, "PaperDollFrame", "PaperDollItemSlotButton_Update")

    -- The inspect window is a separate Blizzard addon that loads the first time it is needed.
    local INSPECT_ADDON = "Blizzard_InspectUI"
    local function setUpInspect()
        setUp(inspect, "InspectPaperDollFrame", "InspectPaperDollItemSlotButton_Update")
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
end
