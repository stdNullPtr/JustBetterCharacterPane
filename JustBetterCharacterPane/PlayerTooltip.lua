-- The game knows another player's gear only after an inspect request, which the server answers. It drops the answers
-- when it is flooded (a comment in Blizzard_InspectUI.lua), and it keeps one inspected player at a time. So a request
-- goes out only for a player the mouse rests on, and what came back is remembered.
local _, ns = ...

local L, Gear, GearScore, LevelColor, Average = ns.L, ns.Gear, ns.GearScore, ns.LevelColor, ns.Average

-- The mouse has to stay on a player this long before the game is asked.
local REST_SECONDS = 0.1
-- Between two requests, whoever makes them: Blizzard's inspect window and other addons count too.
local REQUEST_GAP = 0.5
-- A request from elsewhere gets this long to be answered. Ours would replace it, and Blizzard's inspect window opens
-- only on its own answer.
local FOREIGN_ANSWER_SECONDS = 2
-- A player who was asked for, or who is out of reach, is left alone this long.
local ASK_AGAIN_SECONDS = 5
-- Gear older than this is still shown, and asked for again.
local FRESH_SECONDS = 300
-- Bounds the memory of a long session; the players are then collected anew.
local MAX_KNOWN = 200

-- Player GUID -> { average, unitLevel, score, time, text }, for this session only.
local known, knownCount = {}, 0

local waitingGuid -- the player whose tooltip is open without our line
local restingGuid, restingSince -- the player the mouse came to last
local timerRunning = false -- there is never more than one
local askedGuid, askedAt
local lastRequestAt = -REQUEST_GAP
local foreignGuid, foreignRequestAt -- set while a request that is not ours waits for its answer
local isOurRequest = false
local answeredGuid -- the one player whose gear the game holds now
local loading -- { guid, items }: a player some of whose items the game still has to load

--- In a development build, logs what became of a player, named by the end of the GUID.
local function note(guid, message, ...)
    if ns.isDevBuild then
        ns.log:info("tooltip", "%s: " .. message, guid:sub(-6), ...)
    end
end

local function countOf(items)
    local count = 0
    for _ in pairs(items or {}) do
        count = count + 1
    end
    return count
end

--- The sixteen slots the game's own average counts, an empty one as zero.
local function averageOf(items)
    local sum = 0
    for slotId, item in pairs(items) do
        if slotId ~= 18 then
            sum = sum + (item.itemLevel or 0)
        end
    end
    return sum / 16
end

local function remember(guid, entry)
    if not known[guid] then
        if knownCount >= MAX_KNOWN then
            known, knownCount = {}, 0
        end
        knownCount = knownCount + 1
    end
    known[guid] = entry
end

local function isStale(entry)
    return GetTime() - entry.time > FRESH_SECONDS
end

--- @param isRetry boolean The items have been loaded once already: what is missing now stays missing
local function read(guid, unit, isRetry)
    if InCombatLockdown() then
        return nil
    end
    local started = ns.isDevBuild and debugprofilestop()
    local items, pending = Gear.worn(unit)
    if ns.isDevBuild then
        note(
            guid,
            "%s as %s: %d items worn, %d not loaded",
            isRetry and "read again" or "read",
            unit,
            countOf(items),
            countOf(pending)
        )
    end
    if pending then
        loading = not isRetry and { guid = guid, items = pending } or nil
        return nil
    end
    if not next(items) then
        return nil
    end
    local entry = {
        average = Gear.averageLevel(unit),
        unitLevel = Gear.unitLevel(unit),
        score = GearScore.total(items, Gear.isHunter(unit)),
        time = GetTime(),
    }
    remember(guid, entry)
    if started then
        note(
            guid,
            "level %s, average %s (the items read average %.1f), gear score %s, in %.2f ms",
            tostring(entry.unitLevel),
            tostring(entry.average),
            averageOf(items),
            tostring(entry.score),
            debugprofilestop() - started
        )
    end
    return entry
end

local function textOf(entry)
    if not entry.text then
        local parts = {}
        if entry.average then
            local red, green, blue = Average.color(entry.average, entry.unitLevel)
            local figure = LevelColor.wrap(Average.format(entry.average), red, green, blue)
            parts[#parts + 1] = L.SHORT_ITEM_LEVEL .. " " .. figure
        end
        if entry.score and ns.db.settings.showGearScore then
            local figure = LevelColor.wrap(tostring(entry.score), ns.ColorForScore(entry.score))
            parts[#parts + 1] = L.SHORT_GEAR_SCORE .. " " .. figure
        end
        entry.text = table.concat(parts, "  ")
    end
    return entry.text
end

local function addLine(tooltip, entry)
    local text = textOf(entry)
    if text ~= "" then
        tooltip:AddLine(text)
    end
end

local function windowGuid()
    local window = ns.Global("InspectFrame")
    return window and window.unit and Gear.guid(window.unit)
end

--- Blizzard's inspect window is open, or would open on the answer because it still waits for this player.
local function inspectInUse(guid)
    local window = ns.Global("InspectFrame")
    if window and (window:IsShown() or windowGuid() == guid) then
        return true
    end
    local talents = ns.Global("PlayerSpellsFrame")
    return talents ~= nil and talents:IsShown() and talents:IsInspecting()
end

local function ask(guid)
    askedGuid, askedAt = guid, GetTime()
    if inspectInUse(guid) then
        note(guid, "not asked: the inspect window is in use")
    elseif not CanInspect("mouseover") then
        note(guid, "not asked: the game does not allow an inspect")
    else
        note(guid, "asked")
        isOurRequest = true
        NotifyInspect("mouseover")
        isOurRequest = false
    end
end

local onTimer

local function startTimer(seconds)
    timerRunning = true
    C_Timer.After(seconds, function()
        timerRunning = false
        ns.Safe(onTimer)
    end)
end

function onTimer()
    local guid = restingGuid
    if not guid or Gear.guid("mouseover") ~= guid or InCombatLockdown() then
        restingGuid = nil
        return
    end
    local due = math.max(restingSince + REST_SECONDS, lastRequestAt + REQUEST_GAP)
    if foreignRequestAt then
        due = math.max(due, foreignRequestAt + FOREIGN_ANSWER_SECONDS)
    end
    local wait = due - GetTime()
    if wait > 0 then
        -- The other request's answer can end the wait early, so look again after the usual gap.
        startTimer(math.min(wait, REQUEST_GAP))
        return
    end
    restingGuid = nil
    ask(guid)
end

local function askWhenRested(guid)
    local now = GetTime()
    if InCombatLockdown() or (guid == askedGuid and now - askedAt < ASK_AGAIN_SECONDS) then
        return
    end
    if restingGuid ~= guid then
        restingGuid, restingSince = guid, now
    end
    if not timerRunning then
        startTimer(REST_SECONDS)
    end
end

-- Runs for every unit tooltip and again whenever the game rebuilds one, so a known player costs a table lookup.
local function onUnitTooltip(tooltip, data)
    if tooltip ~= ns.Global("GameTooltip") or not ns.db.settings.showTooltip then
        return
    end
    waitingGuid = nil
    local guid = Gear.visible(data.guid)
    if not guid or not C_PlayerInfo.GUIDIsPlayer(guid) then
        return
    end
    local entry = known[guid]
    local needsReading = not entry or isStale(entry)
    if needsReading and guid == Gear.guid("player") then
        entry = read(guid, "player", false) or entry
        needsReading = false
    end
    if entry then
        addLine(tooltip, entry)
    else
        waitingGuid = guid
    end
    if needsReading then
        askWhenRested(guid)
    end
end

-- UnitTokenFromGUID alone is not enough: it has no answer for some players the mouse is on or who are in the group.
local function unitOf(guid)
    for _, unit in ipairs({ "mouseover", "target" }) do
        if Gear.guid(unit) == guid then
            return unit
        end
    end
    if windowGuid() == guid then
        return ns.Global("InspectFrame").unit
    end
    return Gear.visible(UnitTokenFromGUID(guid))
end

local function onGearArrived(guid, isRetry)
    -- While its items loaded, the game may have moved on to another inspected player.
    local unit = (guid == answeredGuid or guid == Gear.guid("player")) and unitOf(guid)
    if not unit then
        note(guid, "the gear arrived, but no unit stands for the player any more")
        if askedGuid == guid then
            askedGuid = nil -- the answer is lost: the player may be asked for again at once
        end
        return
    end
    local entry = read(guid, unit, isRetry)
    if not entry or guid ~= waitingGuid then
        return
    end
    -- The tooltip may have moved on without the game building another unit tooltip.
    local tooltip = ns.Global("GameTooltip")
    local data = tooltip:IsShown() and tooltip:GetPrimaryTooltipData()
    if data and Gear.visible(data.guid) == guid and Gear.guid("mouseover") == guid then
        waitingGuid = nil
        addLine(tooltip, entry)
        tooltip:Show() -- fits the tooltip to the added line
    end
end

ns.modules[#ns.modules + 1] = function()
    local processor = ns.Global("TooltipDataProcessor")
    if not processor then
        ns.log:warn("tooltip", "the client has no TooltipDataProcessor: nothing is added to player tooltips")
        return
    end
    processor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
        ns.Safe(onUnitTooltip, tooltip, data)
    end)

    local function onRequest(unit)
        lastRequestAt = GetTime()
        foreignGuid, foreignRequestAt = nil, nil
        if not isOurRequest then
            foreignGuid, foreignRequestAt = Gear.guid(unit), lastRequestAt
        end
    end
    hooksecurefunc("NotifyInspect", function(unit)
        ns.Safe(onRequest, unit)
    end)

    ns.On("INSPECT_READY", function(inspected)
        local guid = Gear.visible(inspected)
        answeredGuid = guid
        -- An answer to our own earlier request can still arrive while the other one waits.
        if guid == foreignGuid then
            foreignGuid, foreignRequestAt = nil, nil
        end
        if guid and guid == askedGuid then
            note(guid, "answered %.0f ms after the request", (GetTime() - askedAt) * 1000)
        end
        -- What Blizzard's window asked for is read too: it costs no request.
        if guid and (guid == askedGuid or guid == windowGuid()) then
            ns.Safe(onGearArrived, guid, false)
        end
    end)

    ns.On("ITEM_DATA_LOAD_RESULT", function(itemId, success)
        if not loading or not loading.items[itemId] then
            return
        end
        if not success then
            note(loading.guid, "item %d did not load", itemId)
        end
        loading.items[itemId] = nil
        if not next(loading.items) then
            local guid = loading.guid
            loading = nil
            ns.Safe(onGearArrived, guid, true)
        end
    end)

    local function forgetOwnGear()
        local guid = Gear.guid("player")
        if guid and known[guid] then
            known[guid] = nil
            knownCount = knownCount - 1
        end
    end
    ns.On("PLAYER_EQUIPMENT_CHANGED", forgetOwnGear)
    -- The game works out its average a moment after the gear changed.
    ns.On("PLAYER_AVG_ITEM_LEVEL_UPDATE", forgetOwnGear)

    ns.onSettingsApplied[#ns.onSettingsApplied + 1] = function()
        for _, entry in pairs(known) do
            entry.text = nil
        end
    end
end
