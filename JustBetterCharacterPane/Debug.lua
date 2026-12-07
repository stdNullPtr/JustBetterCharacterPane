-- Records what the game reports for every slot, for bug reports and for checking the addon
-- against a new game version: where the slots are, each item's link and its tooltip lines.
-- `/jbcp dump` saves it on request; a development build also saves it the first time each
-- window opens in a session. Read it from the saved file with tools/saved.lua.
local _, ns = ...

local L, Gear, ItemLink = ns.L, ns.Gear, ns.ItemLink

-- Give late item data a moment to arrive before the automatic dump.
local AUTO_DUMP_DELAY = 2

--- "x y w h" of a frame inside its window, in the window's own units from its top left corner.
local function rect(frame, window)
    local left, top = frame:GetLeft(), frame:GetTop()
    local windowLeft, windowTop = window:GetLeft(), window:GetTop()
    if not (left and top and windowLeft and windowTop) then
        return "not placed"
    end
    local ratio = frame:GetEffectiveScale() / window:GetEffectiveScale()
    return ("x %.0f y %.0f w %.0f h %.0f"):format(
        left * ratio - windowLeft,
        windowTop - top * ratio,
        frame:GetWidth() * ratio,
        frame:GetHeight() * ratio
    )
end

local function dumpPane(pane)
    local host = pane.host
    local unit = pane.unit()
    if not host or not host:IsVisible() or not unit then
        return nil
    end
    local window = host:GetParent() or host
    local dump = {
        time = GetServerTime(),
        window = ("%s w %.0f h %.0f scale %.2f"):format(
            window:GetName() or "?",
            window:GetWidth(),
            window:GetHeight(),
            window:GetEffectiveScale()
        ),
        unitLevel = Gear.unitLevel(unit),
        slots = {},
    }
    for _, extra in ipairs({ "AmmoSlot", "ModelFrame", "ModelScene" }) do
        local frame = ns.Global(pane.prefix .. extra)
        if frame then
            dump[extra] = rect(frame, window) .. (frame:IsShown() and "" or " (hidden)")
        end
    end

    local count = 0
    for i = 1, #pane.widgets do
        local widget = pane.widgets[i]
        local entry = {
            id = widget.slotId,
            rect = rect(widget.button, window),
            levelShown = widget.level:GetText(),
            enchantShown = widget.enchant:GetText(),
        }
        local _, enchantId, itemString = ItemLink.parse(Gear.link(unit, widget.slotId))
        if itemString then
            entry.item = itemString
            entry.enchantId = enchantId
            local lines = Gear.tooltipLines(itemString)
            if lines then
                entry.tooltip = {}
                for index = 1, #lines do
                    entry.tooltip[index] = tostring(lines[index].type) .. "|" .. lines[index].text
                end
            end
        end
        dump.slots[widget.name] = entry
        count = count + 1
    end

    ns.db.debug = ns.db.debug or {}
    ns.db.debug[pane.name] = dump
    ns.log:info("debug", "saved %d slots of the %s", count, pane.name)
    return count
end

ns.modules[#ns.modules + 1] = function()
    ns.Command("dump", L.HELP_DUMP, function()
        local saved = false
        for i = 1, #ns.panes do
            local count = dumpPane(ns.panes[i])
            if count then
                saved = true
                ns.Print(L.DUMP_SAVED, count, ns.panes[i].name)
            end
        end
        if not saved then
            ns.Print(L.DUMP_NOTHING)
        end
    end)

    if ns.isDevBuild then
        ns.onPaneShown[#ns.onPaneShown + 1] = function(pane)
            if pane.dumped then
                return
            end
            pane.dumped = true
            C_Timer.After(AUTO_DUMP_DELAY, function()
                -- A window closed again within the delay is dumped the next time it opens.
                local ok, count = ns.Safe(dumpPane, pane)
                if not (ok and count) then
                    pane.dumped = false
                end
            end)
        end
    end
end
