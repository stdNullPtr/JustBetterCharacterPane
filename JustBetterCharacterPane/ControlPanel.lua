-- Blizzard's Settings window closes the character pane, so a setting changed there cannot be watched taking
-- effect. The settings have a window of their own for that reason.
--
-- The window is not handed to Blizzard's panel manager or put on the list of windows that Escape closes: both
-- mean writing to Blizzard's tables, which taints the code that reads them.
local _, ns = ...

local L, Options = ns.L, ns.Options

local ControlPanel = {}
ns.ControlPanel = ControlPanel

-- The window needs a name: its template names its title and background after their parent, and
-- under a nameless frame those names would land on UIParent's.
local FRAME_NAME = "JustBetterCharacterPaneControlPanel"

local WIDTH = 400
local TITLE_HEIGHT, FOOTER_HEIGHT = 24, 34
local INSET_LEFT, INSET_RIGHT, PADDING = 8, 6, 10
-- Blizzard's stats header bar is 40 high.
local HEADER_HEIGHT, ROW_HEIGHT, SLIDER_ROW_HEIGHT = 40, 26, 34
local SECTION_GAP = 6
local CHECK_SIZE = 26
local COLUMNS = 2
local SLIDER_WIDTH = 190
-- Where the window stands until the player drags it: left edge this far right of the screen's
-- centre, clear of the character pane on the left.
local DEFAULT_POINT = { "LEFT", "CENTER", 40, 30 }

local frame
local failed = false
local refreshers = {} -- one per control: shows the control's saved value

local function playSound(name)
    local kit = ns.Global("SOUNDKIT")
    if kit and kit[name] then
        PlaySound(kit[name])
    end
end

local function showTip(owner, title, text)
    ns.ShowTooltip(owner, "ANCHOR_RIGHT", title, text)
end

local function newCheck(parent, control, size, width, font)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonArtTemplate")
    check:SetSize(size, size)
    local label = check:CreateFontString(nil, "ARTWORK", font)
    label:SetPoint("LEFT", check, "RIGHT", 1, 1)
    label:SetWidth(width - size - 4)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    label:SetText(control.label)
    check:SetHitRectInsets(0, -(width - size - 4), 0, 0)

    check:SetScript("OnClick", function(self)
        local checked = self:GetChecked() and true or false
        playSound(checked and "IG_MAINMENU_OPTION_CHECKBOX_ON" or "IG_MAINMENU_OPTION_CHECKBOX_OFF")
        ns.Safe(Options.change, control, checked)
    end)
    check:SetScript("OnEnter", function(self)
        showTip(self, control.label, control.tip)
    end)
    check:SetScript("OnLeave", ns.HideTooltip)

    refreshers[#refreshers + 1] = function()
        check:SetChecked(control.get())
    end
    return check
end

local function newSlider(parent, control, width)
    local mixin = ns.Global("MinimalSliderWithSteppersMixin")
    if not (mixin and mixin.Label and mixin.Label.Right ~= nil and mixin.Event and mixin.Event.OnValueChanged) then
        ns.log:warn("panel", "the client's slider is not the one expected: no control for %s", control.id)
        return nil
    end
    -- The row itself takes the mouse, for the tooltip; the slider on it takes its own.
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, SLIDER_ROW_HEIGHT)
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        showTip(self, control.label, control.tip)
    end)
    row:SetScript("OnLeave", ns.HideTooltip)
    local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", row, "LEFT", 5, 0)
    label:SetText(control.label)

    local slider = CreateFrame("Frame", nil, row, "MinimalSliderWithSteppersTemplate")
    slider:SetSize(SLIDER_WIDTH, SLIDER_ROW_HEIGHT - 4)
    slider:SetPoint("LEFT", row, "LEFT", 100, 0)
    local formatters = {
        [mixin.Label.Right] = function(value)
            return tostring(math.floor(value + 0.5))
        end,
    }
    slider:Init(control.get(), control.min, control.max, control.max - control.min, formatters)
    slider:RegisterCallback(mixin.Event.OnValueChanged, function(_, value)
        ns.Safe(Options.change, control, value)
    end, row)

    refreshers[#refreshers + 1] = function()
        slider:SetValue(control.get())
    end
    return row
end

local function savePosition()
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    if point then
        ns.db.window = { point = point, relativePoint = relativePoint, x = x, y = y }
        ns.log:info("panel", "moved to %s %s %.0f %.0f", point, relativePoint, x, y)
    end
end

local function build()
    local parent = ns.Global("UIParent")
    local panel = CreateFrame("Frame", FRAME_NAME, parent, "DefaultPanelTemplate")
    panel:Hide()
    -- Above Blizzard's Settings window (strata HIGH), from which this window can be opened.
    panel:SetFrameStrata("DIALOG")
    panel:SetToplevel(true)
    panel:SetClampedToScreen(true)
    if panel.SetTitle then
        panel:SetTitle(L.ADDON_NAME)
    end

    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        ns.Safe(savePosition)
    end)

    -- Blizzard's close button art, where this client puts its own close buttons, with a click of
    -- ours: Blizzard's own script would go through the panel manager.
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButtonNoScripts")
    close:SetSize(28, 28)
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 3)
    close:SetScript("OnClick", function()
        panel:Hide()
    end)

    local inset = CreateFrame("Frame", nil, panel, "InsetFrameTemplate")
    inset:SetPoint("TOPLEFT", panel, "TOPLEFT", INSET_LEFT, -TITLE_HEIGHT)
    inset:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -INSET_RIGHT, FOOTER_HEIGHT)

    local contentWidth = WIDTH - INSET_LEFT - INSET_RIGHT - 2 * PADDING
    local y = -SECTION_GAP -- the next thing's top edge, down from the inset's
    for _, section in ipairs(Options.sections) do
        local header = CreateFrame("Frame", nil, inset, "CharacterStatFrameCategoryTemplate")
        header:SetPoint("TOPLEFT", inset, "TOPLEFT", PADDING, y)
        header:SetPoint("TOPRIGHT", inset, "TOPRIGHT", -PADDING, y)
        header:SetHeight(HEADER_HEIGHT)
        header.Title:SetText(section.title)
        y = y - HEADER_HEIGHT

        for _, row in ipairs(section.rows) do
            local height = ROW_HEIGHT
            for column, control in ipairs(row) do
                local x = PADDING + (column - 1) * contentWidth / COLUMNS
                if control.kind == "slider" then
                    local slider = newSlider(inset, control, contentWidth)
                    if slider then
                        slider:SetPoint("TOPLEFT", inset, "TOPLEFT", x, y)
                        height = SLIDER_ROW_HEIGHT
                    end
                else
                    local check = newCheck(inset, control, CHECK_SIZE, contentWidth / COLUMNS, "GameFontHighlight")
                    check:SetPoint("TOPLEFT", inset, "TOPLEFT", x, y)
                end
            end
            y = y - height
        end

        y = y - SECTION_GAP
    end
    panel:SetSize(WIDTH, TITLE_HEIGHT - y + FOOTER_HEIGHT)

    local defaults = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    defaults:SetSize(110, 22)
    defaults:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 7)
    defaults:SetText(ns.Global("DEFAULTS") or L.OPT_DEFAULTS)
    defaults:SetScript("OnClick", function()
        playSound("IG_MAINMENU_OPTION_CHECKBOX_ON")
        ns.Safe(Options.reset)
    end)
    -- Hooks, not scripts: the template has its own for these.
    defaults:HookScript("OnEnter", function(self)
        showTip(self, self:GetText(), L.OPT_DEFAULTS_TIP)
    end)
    defaults:HookScript("OnLeave", ns.HideTooltip)

    local saved = ns.db.window
    if saved and saved.point then
        panel:SetPoint(saved.point, parent, saved.relativePoint, saved.x, saved.y)
    else
        panel:SetPoint(DEFAULT_POINT[1], parent, DEFAULT_POINT[2], DEFAULT_POINT[3], DEFAULT_POINT[4])
    end

    panel:SetScript("OnShow", function()
        playSound("IG_MAINMENU_OPEN")
        ns.Safe(ControlPanel.refresh)
    end)
    panel:SetScript("OnHide", function()
        playSound("IG_MAINMENU_CLOSE")
    end)

    frame = panel
    ns.log:info("panel", "control panel built, %d controls", #refreshers)
end

local function window()
    if not frame and not failed then
        ns.Safe(build)
        if not frame then
            failed = true
            ns.Print(L.PANEL_FAILED)
        end
    end
    return frame
end

function ControlPanel.refresh()
    if frame and frame:IsShown() then
        for i = 1, #refreshers do
            refreshers[i]()
        end
    end
end

function ControlPanel.show()
    local panel = window()
    if panel and not panel:IsShown() then
        panel:Show()
    end
end

function ControlPanel.toggle()
    local panel = window()
    if not panel then
        return
    end
    if panel:IsShown() then
        panel:Hide()
    else
        panel:Show()
    end
end

function ControlPanel.isShown()
    return frame ~= nil and frame:IsShown()
end

ns.modules[#ns.modules + 1] = function()
    ns.onSettingsApplied[#ns.onSettingsApplied + 1] = ControlPanel.refresh
end
