-- The average item level of the worn gear.
--
-- Character pane: an "Item Level" section at the top of the stats list, as retail has it.
-- Forever's client still ships retail's section in a pane it never shows; ours is built from
-- the same template, art and font, so it looks like Blizzard's own.
--
-- Inspect window, which has no stats list: a figure with a small label under it, towards the
-- model's lower right corner.
local _, ns = ...

local L, Gear = ns.L, ns.Gear

local Average = {}
ns.Average = Average

-- Stats section --------------------------------------------------------------------------------

-- Blizzard's category header is 40 high and its item level row 29.
local HEADER_HEIGHT, ROW_HEIGHT = 40, 29
local SECTION_HEIGHT = HEADER_HEIGHT + ROW_HEIGHT
-- One notch of the mouse wheel moves Blizzard's list by two of its rows of 23.
local WHEEL_STEP = 46
-- Back at the top of the list and no further scrolling: the section returns after this long.
local SETTLE_SECONDS = 0.4

--- Builds the section and makes room for it. Returns false when the client's stats list is not
--- the one this was written for.
---
--- The section is NOT added to Blizzard's list of stats. That list is rebuilt by Blizzard's code
--- from a global table, and an entry of ours in it would make that code run tainted: on this
--- client tainted code may not touch hidden values, and health and mana are hidden, so their
--- rows would break. Instead the section is a frame of our own above the list, inside the stats
--- box, and it is made to behave like the list's first section:
---   * At the top, the mouse wheel first slides the section out (the list's top edge rises with
---     it), then Blizzard's list scrolls as always. Scrolling up beyond the list's top slides the
---     section back in.
---   * Dragging the scroll bar away hides the section. Back at the top it returns.
--- Only the list's top anchor changes (no field of Blizzard's is written). Our code never asks
--- the list for a size: that would make the list lay itself out inside our call, and so tainted.
local function createSection(pane)
    local box = ns.Global("CharacterStatsPaneScrollBox")
    local list = box and box.ScrollBox
    if not list then
        return false
    end
    local top
    for i = 1, list:GetNumPoints() do
        local point, relativeTo, relativePoint, x, y = list:GetPoint(i)
        if point == "TOPLEFT" then
            top = { relativeTo = relativeTo, relativePoint = relativePoint, x = x, y = y }
        end
    end
    if not top then
        return false
    end

    -- The section slides up behind this frame's top edge as the list's top edge rises.
    local clip = CreateFrame("Frame", nil, box)
    clip:SetClipsChildren(true)
    clip:SetPoint("TOPLEFT", top.relativeTo, top.relativePoint, top.x, top.y)
    clip:SetPoint("BOTTOMRIGHT", list, "TOPRIGHT")

    local header = CreateFrame("Frame", nil, clip, "CharacterStatFrameCategoryTemplate")
    header:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT", 0, ROW_HEIGHT)
    header:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT", 0, ROW_HEIGHT)
    header:SetHeight(HEADER_HEIGHT)
    -- The game's own word for it, in the player's language.
    header.Title:SetText(ns.Global("STAT_AVERAGE_ITEM_LEVEL") or L.ITEM_LEVEL)

    local row = CreateFrame("Frame", nil, clip)
    row:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT")
    row:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT")
    row:SetHeight(ROW_HEIGHT)
    local glow = row:CreateTexture(nil, "BORDER")
    glow:SetAtlas("UI-Character-Info-ItemLevel-Bounce", true)
    glow:SetPoint("CENTER")
    local value = row:CreateFontString(nil, "ARTWORK", "Game15Font_o1")
    value:SetPoint("CENTER", 0, -1)

    -- Takes the wheel before Blizzard's list does, while the section is (partly) in view. It
    -- lies over section and list but takes no clicks or hovering, so the stat rows still show
    -- their tooltips.
    -- Its rect is section plus list, whatever the section's state: the list's rect as Blizzard
    -- made it.
    local catcher = CreateFrame("Frame", nil, box)
    catcher:SetPoint("TOPLEFT", top.relativeTo, top.relativePoint, top.x, top.y)
    catcher:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT")
    catcher:SetFrameLevel(list:GetFrameLevel() + 20)

    -- Blizzard's scroll bar hangs from the list's top edge, so with the section in view it would
    -- start below the section. Its top is hung from that fixed rect instead, at the same offset:
    -- the bar then spans the box from the section's top, where it is with the section away.
    local bar = box.ScrollBar
    if bar then
        for i = 1, bar:GetNumPoints() do
            local point, relativeTo, relativePoint, x, y = bar:GetPoint(i)
            if relativeTo == list and relativePoint == "TOPRIGHT" then
                bar:SetPoint(point, catcher, relativePoint, x, y)
            end
        end
    end

    local hidden = 0 -- how much of the section has slid out of view, 0 to SECTION_HEIGHT
    local scrolled = false -- Blizzard's list is away from its top
    local available = true -- there is an average to show; without one the section stays away
    local settleQueued = false

    local function apply()
        list:SetPoint("TOPLEFT", top.relativeTo, top.relativePoint, top.x, top.y - (SECTION_HEIGHT - hidden))
        catcher:EnableMouseWheel(available and hidden < SECTION_HEIGHT and not scrolled)
    end

    local function slide(amount)
        if not available and amount < 0 then
            return
        end
        local target = math.max(0, math.min(SECTION_HEIGHT, hidden + amount))
        if target ~= hidden then
            hidden = target
            apply()
        end
    end

    catcher:SetScript("OnMouseWheel", function(_, delta)
        -- Wheel down slides the section out, wheel up slides it in.
        ns.Safe(slide, delta < 0 and WHEEL_STEP or -WHEEL_STEP)
    end)

    -- With the section out of view the wheel goes to Blizzard's list. At the list's top a wheel
    -- up has nothing left to scroll there: that is the wheel reaching for our section.
    list:HookScript("OnMouseWheel", function(_, delta)
        if delta > 0 and not scrolled and hidden >= SECTION_HEIGHT then
            ns.Safe(slide, -WHEEL_STEP)
        end
    end)

    local function settle()
        settleQueued = false
        if not scrolled and hidden >= SECTION_HEIGHT then
            slide(-SECTION_HEIGHT)
        end
    end

    local function onScroll(_, percentage)
        local nowScrolled = type(percentage) == "number" and percentage > 0.0005
        if nowScrolled == scrolled then
            return
        end
        scrolled = nowScrolled
        if scrolled then
            -- The list left its top (by wheel, or by the scroll bar with the section in view).
            hidden = SECTION_HEIGHT
            apply()
        else
            apply()
            -- Back at the top. A wheel that keeps turning slides the section in step by step;
            -- without one (the scroll bar was dragged, or the wheel stopped) it returns by itself.
            if not settleQueued then
                settleQueued = true
                C_Timer.After(SETTLE_SECONDS, function()
                    ns.Safe(settle)
                end)
            end
        end
    end

    -- Blizzard's scroll box announces every scroll to registered callbacks, behind a taint
    -- barrier of its own (CallbackRegistry). Without it the section still works, pinned.
    local events = ns.Global("BaseScrollBoxEvents")
    if events and events.OnScroll and type(list.RegisterCallback) == "function" then
        list:RegisterCallback(events.OnScroll, function(owner, percentage)
            ns.Safe(onScroll, owner, percentage)
        end, clip)
    else
        ns.log:warn("average", "the stats list announces no scrolling: the item level section stays pinned")
    end

    -- Each time the stats are opened the section starts in view, if the list is at its top.
    clip:SetScript("OnShow", function()
        if not scrolled then
            ns.Safe(slide, -SECTION_HEIGHT)
        end
    end)

    apply()

    pane.setAverage = function(text, red, green, blue)
        value:SetText(text or "")
        value:SetTextColor(red, green, blue)
        local nowAvailable = text ~= nil
        if nowAvailable ~= available then
            available = nowAvailable
            if available then
                -- An average has appeared (switched on, or the first data arrived): into view.
                if scrolled then
                    apply()
                else
                    slide(-SECTION_HEIGHT)
                end
            else
                -- A header over nothing would be worse than no section: the list takes the room.
                hidden = SECTION_HEIGHT
                apply()
            end
        end
    end
    ns.log:info("average", "%s: item level section above the stats list, %d high", pane.name, SECTION_HEIGHT)
    return true
end

-- Badge ----------------------------------------------------------------------------------------

-- The badge hangs at the upper left corner of the second trinket: figure above the gap between
-- the two trinkets, label below it, both ending this far left of the slots. Lower would run
-- into the ranged weapon.
local BADGE_SLOT = "Trinket1"
local BADGE_INSET = 14
-- How far above the second trinket's top edge the label's top is; the figure stands on it.
-- High enough to stand clear of text at the ranged weapon.
local BADGE_LIFT = 7
local LABEL_COLOR = { 0.69, 0.69, 0.69 }

local function createBadge(pane)
    for i = 1, #pane.widgets do
        local button = pane.widgets[i].button
        if pane.widgets[i].name == BADGE_SLOT then
            -- In the frame that holds the slots: it draws over the model and hides with the slots.
            local parent = button:GetParent() or pane.host
            local holder = CreateFrame("Frame", nil, parent)
            holder:SetAllPoints(parent)
            local figure = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            local label = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            -- The label has the size of the slots' enchant text, the figure stands out from it.
            pane.sizeAverage = function()
                local fontFile = figure:GetFont()
                if fontFile then
                    local size = ns.db.settings.fontSize
                    figure:SetFont(fontFile, size + 4, "OUTLINE")
                    label:SetFont(fontFile, size, "OUTLINE")
                end
            end
            pane.sizeAverage()
            figure:SetPoint("BOTTOMRIGHT", button, "TOPLEFT", -BADGE_INSET, BADGE_LIFT + 2)
            label:SetPoint("TOPRIGHT", button, "TOPLEFT", -BADGE_INSET, BADGE_LIFT)
            label:SetTextColor(LABEL_COLOR[1], LABEL_COLOR[2], LABEL_COLOR[3])

            pane.setAverage = function(text, red, green, blue)
                figure:SetText(text or "")
                figure:SetTextColor(red, green, blue)
                label:SetText(text and L.ITEM_LEVEL or "")
            end
            return true
        end
    end
    return false
end

--- Notes where the window's average item level goes, and builds that place if the average is
--- switched on. `inStats` asks for the section in the stats list; a window without one, or a
--- client where the list is not as expected, gets the badge.
function Average.create(pane, inStats)
    pane.inStats = inStats
    Average.applySettings(pane)
end

--- Follows the settings after one of them changed (and at start-up).
---
--- While the average is switched off nothing is built: the stats list stays exactly as Blizzard
--- made it. The place is built the first time the average is wanted. Switched off later, the
--- section slides away and the list has its room back (see `setAverage` with no text).
function Average.applySettings(pane)
    if not pane.host then
        return -- the window does not exist yet (the inspect window loads on demand)
    end
    if ns.db.settings.showAverage and not pane.setAverage and not pane.noAveragePlace then
        if not (pane.inStats and createSection(pane)) and not createBadge(pane) then
            pane.noAveragePlace = true
            ns.log:warn("average", "%s: no place for the average item level", pane.name)
        end
    end
    if pane.sizeAverage then
        pane.sizeAverage()
    end
end

-- The number -----------------------------------------------------------------------------------

--- The average over the worn items as the slots show them, and how many there are. Used when the
--- game has no average of its own to give. The ranged slot is left out, as the game leaves it out
--- of its own average (seen in game: 59.50 for sixteen slots averaging 59.5 plus a 65 libram).
local function ownAverage(pane)
    local sum, count = 0, 0
    for i = 1, #pane.widgets do
        local widget = pane.widgets[i]
        local level = widget.itemLevel
        if level and widget.kind ~= "RANGED" then
            sum, count = sum + level, count + 1
        end
    end
    if count == 0 then
        return nil, 0
    end
    return sum / count, count
end

--- Brings the window's average up to date.
function Average.update(pane)
    pane.averageStale = false
    local setAverage = pane.setAverage
    if not setAverage then
        return
    end
    local unit = pane.unit()
    local settings = ns.db.settings
    local unitLevel = unit and Gear.unitLevel(unit)
    local fromGame, own, count
    if unit and settings.showAverage then
        fromGame = Gear.averageLevel(unit)
        own, count = ownAverage(pane)
    end
    local average = fromGame or own
    if not average then
        setAverage(nil, 1, 1, 1)
        pane.averageTenths = nil
        return
    end

    -- One decimal: a single upgrade moves the average by less than a whole level.
    local tenths = math.floor(average * 10 + 0.5)
    local red, green, blue = 1, 1, 1
    if settings.levelColor == "level" and unitLevel then
        red, green, blue = ns.ColorForLead(average - unitLevel)
    end
    setAverage(("%.1f"):format(tenths / 10), red, green, blue)

    if ns.isDevBuild and pane.averageTenths ~= tenths then
        ns.log:info(
            "average",
            "%s: %.1f (the game says %s, the %d worn items average %s)",
            pane.name,
            tenths / 10,
            fromGame and ("%.2f"):format(fromGame) or "nothing",
            count,
            own and ("%.2f"):format(own) or "nothing"
        )
    end
    pane.averageTenths = tenths
end
