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

-- Blizzard's category header is 40 high and its item level row 29. The next category's header
-- follows without a gap, as the categories in the list follow each other.
local HEADER_HEIGHT, ROW_HEIGHT, SECTION_GAP = 40, 29, 0

--- Builds the section and makes room for it. Returns false when the client's stats list is not
--- the one this was written for.
---
--- The section is NOT added to Blizzard's list of stats. That list is rebuilt by Blizzard's code
--- from a global table, and an entry of ours in it would make that code run tainted: on this
--- client tainted code may not touch hidden values, and health and mana are hidden, so their
--- rows would break. Instead the section is a frame of our own inside the stats box, and the
--- list's top edge moves down by the section's height. Only the list's anchors change (no field
--- of Blizzard's is written), once, at start-up, while the window is closed.
local function createSection(pane)
    local box = ns.Global("CharacterStatsPaneScrollBox")
    local list = box and box.ScrollBox
    if not list or list:GetNumPoints() == 0 then
        return false
    end

    local points = {}
    for i = 1, list:GetNumPoints() do
        points[i] = { list:GetPoint(i) }
    end
    local drop = HEADER_HEIGHT + ROW_HEIGHT + SECTION_GAP
    list:ClearAllPoints()
    for i = 1, #points do
        local point, relativeTo, relativePoint, x, y = unpack(points[i])
        if point:find("TOP", 1, true) then
            y = y - drop
        end
        list:SetPoint(point, relativeTo, relativePoint, x, y)
    end

    -- In the stats box, so it shows and hides with the stats (not with titles or the pet).
    local header = CreateFrame("Frame", nil, box, "CharacterStatFrameCategoryTemplate")
    header:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 0, ROW_HEIGHT + SECTION_GAP)
    header:SetPoint("BOTTOMRIGHT", list, "TOPRIGHT", 0, ROW_HEIGHT + SECTION_GAP)
    header:SetHeight(HEADER_HEIGHT)
    -- The game's own word for it, in the player's language.
    header.Title:SetText(ns.Global("STAT_AVERAGE_ITEM_LEVEL") or L.ITEM_LEVEL)

    local row = CreateFrame("Frame", nil, box)
    row:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
    row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT")
    row:SetHeight(ROW_HEIGHT)
    local glow = row:CreateTexture(nil, "BORDER")
    glow:SetAtlas("UI-Character-Info-ItemLevel-Bounce", true)
    glow:SetPoint("CENTER")
    local value = row:CreateFontString(nil, "ARTWORK", "Game15Font_o1")
    value:SetPoint("CENTER", 0, -1)

    pane.setAverage = function(text, red, green, blue)
        value:SetText(text or "")
        value:SetTextColor(red, green, blue)
    end
    ns.log:info("average", "%s: item level section in the stats list, which starts %d lower", pane.name, drop)
    return true
end

-- Badge ----------------------------------------------------------------------------------------

-- The badge hangs at the upper left corner of the second trinket: figure above the gap between
-- the two trinkets, label below it, both ending this far left of the slots so that the slots'
-- own numbers stay clear. Lower would run into the ranged weapon.
local BADGE_SLOT = "Trinket1"
local BADGE_INSET = 26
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
            local fontFile = figure:GetFont()
            if fontFile then
                local size = ns.db.settings.fontSize
                figure:SetFont(fontFile, size + 4, "OUTLINE")
                label:SetFont(fontFile, size, "OUTLINE")
            end
            figure:SetPoint("BOTTOMRIGHT", button, "TOPLEFT", -BADGE_INSET, 3)
            label:SetPoint("TOPRIGHT", button, "TOPLEFT", -BADGE_INSET, 1)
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

--- Gives the window its place for the average item level. `inStats` asks for the section in
--- the stats list; a window without one, or a client where the list is not as expected, gets
--- the badge.
function Average.create(pane, inStats)
    if not ns.db.settings.showAverage then
        -- Decided at start-up: the stats list is not moved for a section that stays empty.
        return
    end
    if inStats and createSection(pane) then
        return
    end
    if not createBadge(pane) then
        ns.log:warn("average", "%s: no place for the average item level", pane.name)
    end
end

-- The number -----------------------------------------------------------------------------------

--- The average over the worn items as the slots show them, and how many there are. Used when the
--- game has no average of its own to give. The ranged slot is left out, as the game leaves it out
--- of its own average (seen 2026-12-05: 59.50 for sixteen slots averaging 59.5 plus a 65 libram).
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
    local unitLevel = Gear.unitLevel(unit)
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
