local _, ns = ...

local L, ControlPanel = ns.L, ns.ControlPanel

local MinimapButton = {}
ns.MinimapButton = MinimapButton

-- The measures of Blizzard's own ring button on the classic minimap (its mail button).
local SIZE, ICON_SIZE, ICON_X, ICON_Y, RING_SIZE = 33, 18, 7, -6, 52
local RING = "Interface\\Minimap\\MiniMap-TrackingBorder"
local HIGHLIGHT = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"
local ICON = "Interface\\Icons\\INV_Helmet_08"
-- How far outside the minimap's edge the button's centre sits.
local OUTSIDE = 5

-- Addons that gather minimap buttons into one place look through the minimap's children for names like this
-- one. Such an addon gives the button another parent, removes its drag scripts and makes SetPoint do nothing,
-- so nothing here may depend on those.
local BUTTON_NAME = "JustBetterCharacterPaneMinimapButton"

local button
local minimap -- the game's minimap frame; the button's parent until another addon gathers it

local function place()
    local angle = math.rad(ns.db.settings.minimapAngle)
    local radius = minimap:GetWidth() / 2 + OUTSIDE
    local x, y = math.cos(angle) * radius, math.sin(angle) * radius
    -- Addons that make the minimap square say so through this function, by a convention among
    -- addons; the button then follows the square's edge instead of a circle inside it.
    local shape = ns.Global("GetMinimapShape")
    if type(shape) == "function" and shape() == "SQUARE" then
        local reach = radius * math.sqrt(2)
        x = math.max(-radius, math.min(radius, math.cos(angle) * reach))
        y = math.max(-radius, math.min(radius, math.sin(angle) * reach))
    end
    button:SetPoint("CENTER", minimap, "CENTER", x, y)
end

local function followMouse()
    local centerX, centerY = minimap:GetCenter()
    local mouseX, mouseY = GetCursorPosition()
    local scale = minimap:GetEffectiveScale()
    if not (centerX and centerY and mouseX and mouseY and scale and scale > 0) then
        return
    end
    local angle = math.deg(math.atan2(mouseY / scale - centerY, mouseX / scale - centerX))
    ns.db.settings.minimapAngle = math.floor(angle % 360 + 0.5)
    place()
end

local function build()
    button = CreateFrame("Button", BUTTON_NAME, minimap)
    button:SetSize(SIZE, SIZE)
    -- Above the minimap's own frame art and its blips.
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(minimap:GetFrameLevel() + 8)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", ICON_X, ICON_Y)
    icon:SetTexture(ICON)
    -- Without the icon's own square border, which would show in the round hole.
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetSize(RING_SIZE, RING_SIZE)
    ring:SetPoint("TOPLEFT", button, "TOPLEFT")
    ring:SetTexture(RING)
    button:SetHighlightTexture(HIGHLIGHT, "ADD")

    button:SetScript("OnClick", function()
        ns.Safe(ControlPanel.toggle)
    end)
    button:SetScript("OnEnter", function(self)
        ns.ShowTooltip(self, "ANCHOR_LEFT", L.ADDON_NAME, L.MINIMAP_CLICK, L.MINIMAP_DRAG)
    end)
    button:SetScript("OnLeave", ns.HideTooltip)

    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self)
        ns.HideTooltip()
        self:SetScript("OnUpdate", function()
            ns.Safe(followMouse)
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        ns.log:info("minimap", "button moved to %d degrees", ns.db.settings.minimapAngle)
    end)
end

function MinimapButton.applySettings()
    if not button then
        return
    end
    local wanted = ns.db.settings.minimapButton
    if wanted then
        place()
    end
    if wanted ~= button:IsShown() then
        button:SetShown(wanted)
        ns.log:info("minimap", "button %s", wanted and "shown" or "hidden")
    end
end

ns.modules[#ns.modules + 1] = function()
    minimap = ns.Global("Minimap")
    if not minimap then
        ns.log:warn("minimap", "this client has no frame named Minimap: no minimap button")
        return
    end
    build()
    place()
    button:SetShown(ns.db.settings.minimapButton)
    ns.log:info(
        "minimap",
        "button %s at %d degrees",
        ns.db.settings.minimapButton and "shown" or "hidden",
        ns.db.settings.minimapAngle
    )
    ns.onSettingsApplied[#ns.onSettingsApplied + 1] = MinimapButton.applySettings
end
