-- The item level on gear in Blizzard's own bag windows. An addon that replaces those windows (Bagnon, Baganator,
-- AdiBags) has buttons of its own, which Blizzard's update never reaches: nothing of ours appears there.
--
-- An addon that writes the item level onto Blizzard's buttons cannot be asked whether it does, and there are too
-- many to know by name. What it does shows on the button, though: a text that is not ours and reads the item's
-- level. Once one is seen, ours stay away until the next reload.
local _, ns = ...

local Gear, GearScore, ItemLink = ns.Gear, ns.GearScore, ns.ItemLink

-- Blizzard names its bag windows ContainerFrame1 and up; no client has had this many.
local MAX_BAG_WINDOWS = 20
-- An item's data can arrive after the item. Look again this often, this many times.
local RETRY_SECONDS, MAX_RETRIES = 0.5, 6
-- How many of a window's numbers are compared with what else is on their buttons, per update.
local COMPARED_PER_UPDATE = 3

local windows = {}
local widgets = {} -- item button -> { holder, level, link, unitLevel, text, pending }
local yielded = false -- another addon shows the item level on these buttons
local retries, retryQueued = 0, false
local comparing = {} -- item button -> true: to be compared on the next frame
local compareQueued = false

local function plain(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function readsTheSame(region, text)
    if not region:IsObjectType("FontString") or not region:IsShown() then
        return false
    end
    local theirs = Gear.visible(region:GetText())
    return type(theirs) == "string" and plain(theirs) == text
end

--- Somebody else's text on the button, or on a frame laid over it, that reads `text`.
local function hasForeignText(button, widget, text)
    local regions = { button:GetRegions() }
    for i = 1, #regions do
        -- The stack count is Blizzard's, and gear has none.
        if regions[i] ~= button.Count and readsTheSame(regions[i], text) then
            return true
        end
    end
    local children = { button:GetChildren() }
    for i = 1, #children do
        if children[i] ~= widget.holder then
            regions = { children[i]:GetRegions() }
            for j = 1, #regions do
                if readsTheSame(regions[j], text) then
                    return true
                end
            end
        end
    end
    return false
end

local function clear(widget)
    if widget.text ~= "" then
        widget.text = ""
        widget.level:SetText("")
    end
    widget.link, widget.pending = nil, false
end

local function newWidget(button)
    local holder = CreateFrame("Frame", nil, button)
    holder:SetAllPoints(button)
    -- Above the button's cooldown sweep, which is a child frame of the button like ours.
    holder:SetFrameLevel(button:GetFrameLevel() + 2)
    local widget = { holder = holder, level = ns.NewLevelText(holder, button), text = "" }
    ns.StyleLevelText(widget.level)
    widgets[button] = widget
    return widget
end

--- @return string? link nil for an empty slot
--- @return number? quality
--- @return boolean pending The slot has an item whose link the game has not delivered
local function itemIn(button)
    local info = C_Container.GetContainerItemInfo(button:GetBagID(), button:GetID())
    if type(info) ~= "table" then
        return nil, nil, false
    end
    local link = Gear.visible(info.hyperlink)
    if type(link) ~= "string" then
        return nil, nil, true
    end
    return link, Gear.visible(info.quality), false
end

--- @return boolean pending The button's item is not fully loaded yet
local function show(button, unitLevel, force)
    local widget = widgets[button]
    local link, quality, pending = itemIn(button)
    if widget and not force and not widget.pending and widget.link == link and widget.unitLevel == unitLevel then
        return false
    end
    local text = ""
    local itemId, _, itemString = ItemLink.parse(link)
    local itemLevel
    if itemId and itemString then
        local _, _, _, equipLoc = C_Item.GetItemInfoInstant(itemId)
        if GearScore.isGear(equipLoc) then
            if not C_Item.IsItemDataCachedByID(itemId) then
                C_Item.RequestLoadItemDataByID(itemId)
                pending = true
            end
            itemLevel = Gear.visible(C_Item.GetDetailedItemLevelInfo(itemString))
            if type(itemLevel) == "number" and itemLevel > 0 then
                text = tostring(itemLevel)
            end
        end
    end
    if not widget then
        if text == "" then
            return pending
        end
        widget = newWidget(button)
    end
    widget.link, widget.unitLevel, widget.pending = link, unitLevel, pending
    if text ~= widget.text then
        widget.text = text
        widget.level:SetText(text)
    end
    if text ~= "" then
        widget.level:SetTextColor(ns.ColorForItem(itemLevel, unitLevel, quality))
    end
    return pending
end

local refreshAll

local function yield()
    yielded = true
    ns.log:info("bags", "another addon shows item levels on the bag buttons: ours stay away until the next reload")
    refreshAll(true)
end

local function compare()
    compareQueued = false
    local buttons = comparing
    comparing = {}
    if yielded then
        return
    end
    for button in pairs(buttons) do
        local widget = widgets[button]
        if widget and widget.text ~= "" and hasForeignText(button, widget, widget.text) then
            yield()
            return
        end
    end
end

local function update(window, force)
    local active = ns.db.settings.showBagLevel and not yielded
    local unitLevel = Gear.unitLevel("player")
    local pending, toCompare = false, 0
    for _, button in window:EnumerateValidItems() do
        if active then
            if show(button, unitLevel, force) then
                pending = true
            end
            -- The other addon may draw after us, so the look at the button waits for the next frame.
            if toCompare < COMPARED_PER_UPDATE and widgets[button] and widgets[button].text ~= "" then
                toCompare = toCompare + 1
                comparing[button] = true
            end
        elseif widgets[button] then
            clear(widgets[button])
        end
    end
    if toCompare > 0 and not compareQueued then
        compareQueued = true
        C_Timer.After(0, function()
            ns.Safe(compare)
        end)
    end
    if not pending then
        retries = 0
    elseif not retryQueued and retries < MAX_RETRIES then
        retryQueued = true
        retries = retries + 1
        C_Timer.After(RETRY_SECONDS, function()
            retryQueued = false
            ns.Safe(refreshAll, false)
        end)
    end
end

function refreshAll(force)
    for i = 1, #windows do
        if windows[i]:IsShown() then
            update(windows[i], force)
        end
    end
end

local function hook(window)
    if type(window.UpdateItems) ~= "function" or type(window.EnumerateValidItems) ~= "function" then
        return
    end
    hooksecurefunc(window, "UpdateItems", function(self)
        ns.Safe(update, self, false)
    end)
    windows[#windows + 1] = window
end

ns.modules[#ns.modules + 1] = function()
    local combined = ns.Global("ContainerFrameCombinedBags")
    if combined then
        hook(combined)
    end
    for i = 1, MAX_BAG_WINDOWS do
        local window = ns.Global("ContainerFrame" .. i)
        if not window then
            break
        end
        hook(window)
    end
    if #windows == 0 then
        ns.log:info("bags", "the client's bag windows are not the ones expected: no item levels in the bags")
        return
    end
    ns.log:info("bags", "%d bag windows", #windows)

    ns.onSettingsApplied[#ns.onSettingsApplied + 1] = function()
        for _, widget in pairs(widgets) do
            ns.StyleLevelText(widget.level)
        end
        retries = 0
        refreshAll(true)
    end
end
