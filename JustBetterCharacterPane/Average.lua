local _, ns = ...

local L, Gear, GearScore, LevelColor = ns.L, ns.Gear, ns.GearScore, ns.LevelColor

local Average = {}
ns.Average = Average

-- Blizzard's category header is 40 high and its item level row 29.
local HEADER_HEIGHT, ROW_HEIGHT = 40, 29
local BLOCK_HEIGHT = HEADER_HEIGHT + ROW_HEIGHT
-- One notch of the mouse wheel moves Blizzard's list by two of its rows of 23.
local WHEEL_STEP = 46
-- Back at the top of the list and no further scrolling: the sections return after this long.
local SETTLE_SECONDS = 0.4

-- A header with one figure under it, in Blizzard's own composition.
local function createBlock(clip, title)
    local block = CreateFrame("Frame", nil, clip)
    block:SetHeight(BLOCK_HEIGHT)

    local header = CreateFrame("Frame", nil, block, "CharacterStatFrameCategoryTemplate")
    header:SetPoint("TOPLEFT", block, "TOPLEFT")
    header:SetPoint("TOPRIGHT", block, "TOPRIGHT")
    header:SetHeight(HEADER_HEIGHT)
    header.Title:SetText(title)

    local row = CreateFrame("Frame", nil, block)
    row:SetPoint("BOTTOMLEFT", block, "BOTTOMLEFT")
    row:SetPoint("BOTTOMRIGHT", block, "BOTTOMRIGHT")
    row:SetHeight(ROW_HEIGHT)
    local glow = row:CreateTexture(nil, "BORDER")
    glow:SetAtlas("UI-Character-Info-ItemLevel-Bounce", true)
    glow:SetPoint("CENTER")
    block.value = row:CreateFontString(nil, "ARTWORK", "Game15Font_o1")
    block.value:SetPoint("CENTER", 0, -1)
    block:Hide()
    return block
end

-- The sections are frames of their own above Blizzard's list, not entries in it. The list is rebuilt from a
-- global table, and an entry of ours there would taint the code that reads it: on this client tainted code
-- may not touch hidden values, which health and mana are, so their rows would break.
--
-- For the same reason only the list's top anchor is changed, and the list is never asked for its size: that
-- would make it lay itself out inside our call.
local function createSections(pane)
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

    -- The sections slide up behind this frame's top edge as the list's top edge rises.
    local clip = CreateFrame("Frame", nil, box)
    clip:SetClipsChildren(true)
    clip:SetPoint("TOPLEFT", top.relativeTo, top.relativePoint, top.x, top.y)
    clip:SetPoint("BOTTOMRIGHT", list, "TOPRIGHT")

    local averageBlock = createBlock(clip, ns.Global("STAT_AVERAGE_ITEM_LEVEL") or L.ITEM_LEVEL)
    local scoreBlock = createBlock(clip, L.GEAR_SCORE)

    -- Takes the wheel before Blizzard's list does, while a section is (partly) in view. It takes no clicks
    -- or hovering, so the stat rows still show their tooltips. Its rect is the list's as Blizzard made it.
    local catcher = CreateFrame("Frame", nil, box)
    catcher:SetPoint("TOPLEFT", top.relativeTo, top.relativePoint, top.x, top.y)
    catcher:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT")
    catcher:SetFrameLevel(list:GetFrameLevel() + 20)

    -- Blizzard's scroll bar hangs from the list's top edge, so with the sections in view it would
    -- start below them. Its top is hung from that fixed rect instead, at the same offset:
    -- the bar then spans the box from the first section's top, where it is with the sections away.
    local bar = box.ScrollBar
    if bar then
        for i = 1, bar:GetNumPoints() do
            local point, relativeTo, relativePoint, x, y = bar:GetPoint(i)
            if relativeTo == list and relativePoint == "TOPRIGHT" then
                bar:SetPoint(point, catcher, relativePoint, x, y)
            end
        end
    end

    local height = 0 -- of the sections that have something to show
    local hidden = 0 -- how much of that has slid out of view, 0 to height
    local scrolled = false -- Blizzard's list is away from its top
    local settleQueued = false

    local function apply()
        list:SetPoint("TOPLEFT", top.relativeTo, top.relativePoint, top.x, top.y - (height - hidden))
        catcher:EnableMouseWheel(hidden < height and not scrolled)
    end

    local function slide(amount)
        local target = math.max(0, math.min(height, hidden + amount))
        if target ~= hidden then
            hidden = target
            apply()
        end
    end

    catcher:SetScript("OnMouseWheel", function(_, delta)
        ns.Safe(slide, delta < 0 and WHEEL_STEP or -WHEEL_STEP)
    end)

    -- With the sections out of view the wheel goes to Blizzard's list. At the list's top a wheel
    -- up has nothing left to scroll there: that is the wheel reaching for our sections.
    list:HookScript("OnMouseWheel", function(_, delta)
        if delta > 0 and not scrolled and hidden >= height then
            ns.Safe(slide, -WHEEL_STEP)
        end
    end)

    local function settle()
        settleQueued = false
        if not scrolled and hidden >= height then
            slide(-height)
        end
    end

    local function onScroll(_, percentage)
        local nowScrolled = type(percentage) == "number" and percentage > 0.0005
        if nowScrolled == scrolled then
            return
        end
        scrolled = nowScrolled
        if scrolled then
            -- The list left its top (by wheel, or by the scroll bar with a section in view).
            hidden = height
            apply()
        else
            apply()
            -- Back at the top. A wheel that keeps turning slides the sections in step by step;
            -- without one (the scroll bar was dragged, or the wheel stopped) they return by themselves.
            if not settleQueued then
                settleQueued = true
                C_Timer.After(SETTLE_SECONDS, function()
                    ns.Safe(settle)
                end)
            end
        end
    end

    -- Blizzard's scroll box announces every scroll to registered callbacks, behind a taint
    -- barrier of its own (CallbackRegistry). Without it the sections still work, pinned.
    local events = ns.Global("BaseScrollBoxEvents")
    if events and events.OnScroll and type(list.RegisterCallback) == "function" then
        list:RegisterCallback(events.OnScroll, function(owner, percentage)
            ns.Safe(onScroll, owner, percentage)
        end, clip)
    else
        ns.log:warn("average", "the stats list announces no scrolling: the sections above it stay pinned")
    end

    clip:SetScript("OnShow", function()
        if not scrolled then
            ns.Safe(slide, -height)
        end
    end)

    local function arrange()
        local before = height
        height = 0
        for _, block in ipairs({ scoreBlock, averageBlock }) do
            if block:IsShown() then
                block:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT", 0, height)
                block:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT", 0, height)
                height = height + BLOCK_HEIGHT
            end
        end
        if height ~= before then
            hidden = scrolled and height or 0
            apply()
        end
    end

    -- A header over nothing would be worse than no section: without a figure the list takes the room.
    local function setter(block)
        return function(text, red, green, blue)
            block.value:SetText(text or "")
            block.value:SetTextColor(red, green, blue)
            if block:IsShown() ~= (text ~= nil) then
                block:SetShown(text ~= nil)
                arrange()
            end
        end
    end

    apply()

    pane.setAverage, pane.setScore = setter(averageBlock), setter(scoreBlock)
    ns.log:info("average", "%s: sections above the stats list", pane.name)
    return true
end

-- The badge hangs at the upper left corner of the second trinket: the item level above the gap between the two
-- trinkets, the gear score below it, both ending this far left of the slots. Lower would run into the ranged
-- weapon.
local BADGE_SLOT = "Trinket1"
local BADGE_INSET = 14
-- How far above the second trinket's top edge the lower line's top is; the upper line stands on it.
-- High enough to stand clear of text at the ranged weapon.
local BADGE_LIFT = 7
-- How much larger than the enchant text the badge is.
local BADGE_LARGER = 2
local LABEL_COLOR = { 0.69, 0.69, 0.69 }

local function createBadge(pane)
    for i = 1, #pane.widgets do
        local button = pane.widgets[i].button
        if pane.widgets[i].name == BADGE_SLOT then
            -- In the frame that holds the slots: it draws over the model and hides with the slots.
            local parent = button:GetParent() or pane.host
            local holder = CreateFrame("Frame", nil, parent)
            holder:SetAllPoints(parent)
            local average = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            local score = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            average:SetPoint("BOTTOMRIGHT", button, "TOPLEFT", -BADGE_INSET, BADGE_LIFT + 2)
            score:SetPoint("TOPRIGHT", button, "TOPLEFT", -BADGE_INSET, BADGE_LIFT)

            pane.sizeBadge = function()
                local fontFile = average:GetFont()
                if fontFile then
                    local size = ns.db.settings.fontSize + BADGE_LARGER
                    average:SetFont(fontFile, size, "OUTLINE")
                    score:SetFont(fontFile, size, "OUTLINE")
                end
            end
            pane.sizeBadge()

            local function setter(line, label)
                line:SetTextColor(LABEL_COLOR[1], LABEL_COLOR[2], LABEL_COLOR[3])
                return function(text, red, green, blue)
                    line:SetText(text and label .. " " .. LevelColor.wrap(text, red, green, blue) or "")
                end
            end
            pane.setAverage = setter(average, L.SHORT_ITEM_LEVEL)
            pane.setScore = setter(score, L.SHORT_GEAR_SCORE)
            return true
        end
    end
    return false
end

function Average.create(pane, inStats)
    pane.inStats = inStats
    Average.applySettings(pane)
end

function Average.applySettings(pane)
    if not pane.host then
        return -- the window does not exist yet (the inspect window loads on demand)
    end
    local wanted = ns.db.settings.showAverage or ns.db.settings.showGearScore
    if wanted and not pane.setAverage and not pane.noAveragePlace then
        if not (pane.inStats and createSections(pane)) and not createBadge(pane) then
            pane.noAveragePlace = true
            ns.log:warn("average", "%s: no place for the average and the gear score", pane.name)
        end
    end
    if pane.sizeBadge then
        pane.sizeBadge()
    end
end

-- The ranged slot is left out, as the game leaves it out of its own average (it gives 59.50 for sixteen
-- slots averaging 59.5 plus a level 65 libram).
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

--- One decimal: a single upgrade moves the average by less than a whole level.
function Average.format(average)
    return ("%.1f"):format(math.floor(average * 10 + 0.5) / 10)
end

function Average.color(average, unitLevel)
    if ns.db.settings.levelColor == "level" and unitLevel then
        return ns.ColorForLead(average - unitLevel)
    end
    return 1, 1, 1
end

local function updateAverage(pane, unit)
    local fromGame, own, count
    if unit and ns.db.settings.showAverage then
        fromGame = Gear.averageLevel(unit)
        own, count = ownAverage(pane)
    end
    local average = fromGame or own
    if not average then
        pane.setAverage(nil, 1, 1, 1)
        pane.averageShown = nil
        return
    end

    local text = Average.format(average)
    pane.setAverage(text, Average.color(average, Gear.unitLevel(unit)))
    if ns.isDevBuild and pane.averageShown ~= text then
        ns.log:info(
            "average",
            "%s: %s (the game says %s, the %d worn items average %s)",
            pane.name,
            text,
            fromGame and ("%.2f"):format(fromGame) or "nothing",
            count,
            own and ("%.2f"):format(own) or "nothing"
        )
    end
    pane.averageShown = text
end

--- In a development build, logs the score when it, the player or the combat state changes.
local function noteScore(pane, unit, score)
    local inCombat = InCombatLockdown()
    local key = ("%s %s %s"):format(tostring(Gear.guid(unit)), tostring(score), tostring(inCombat))
    if pane.scoreNoted == key then
        return
    end
    pane.scoreNoted = key
    local read, awaited, hidden = 0, 0, 0
    for slotId, widget in pairs(pane.bySlot) do
        if widget.awaited then
            awaited = awaited + 1
        elseif widget.link then
            read = read + 1
        end
        if issecretvalue(GetInventoryItemLink(unit, slotId)) then
            hidden = hidden + 1
        end
    end
    ns.log:info(
        "score",
        "%s: gear score %s %s combat (%d items read, %d awaited, %d links hidden)",
        pane.name,
        tostring(score),
        inCombat and "in" or "out of",
        read,
        awaited,
        hidden
    )
end

local function updateScore(pane, unit)
    local score = unit and ns.db.settings.showGearScore and GearScore.total(pane.bySlot, Gear.isHunter(unit))
    if ns.isDevBuild and unit and ns.db.settings.showGearScore then
        noteScore(pane, unit, score)
    end
    if not score then
        pane.setScore(nil, 1, 1, 1)
        return
    end
    pane.setScore(tostring(score), ns.ColorForScore(score))
end

function Average.update(pane)
    pane.averageStale = false
    if pane.setAverage then
        local unit = pane.unit()
        updateAverage(pane, unit)
        updateScore(pane, unit)
    end
end
