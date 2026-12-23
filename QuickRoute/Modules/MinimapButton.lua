-- MinimapButton.lua
-- Dynamic minimap button for quick access to QuickRoute
local ADDON_NAME, QR = ...

local math_cos, math_sin, math_atan2 = math.cos, math.sin, math.atan2
local math_max, math_min = math.max, math.min
local math_pi = math.pi
local CreateFrame = CreateFrame
local IsShiftKeyDown = _G.IsShiftKeyDown

-------------------------------------------------------------------------------
-- MinimapButton Module
-------------------------------------------------------------------------------
QR.MinimapButton = {
    button = nil,
    initialized = false,
}

local MinimapButton = QR.MinimapButton

-- Constants
local BUTTON_SIZE = 32
local ICON_SIZE = 20
local DEFAULT_ANGLE = math_pi * 0.75

local MINIMAP_SHAPES = {
    ["ROUND"]                 = { true, true, true, true },
    ["SQUARE"]                = { false, false, false, false },
    ["CORNER-TOPLEFT"]        = { false, false, false, true },
    ["CORNER-TOPRIGHT"]       = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"]     = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"]    = { true, false, false, false },
    ["SIDE-LEFT"]             = { false, true, false, true },
    ["SIDE-RIGHT"]            = { true, false, true, false },
    ["SIDE-TOP"]              = { false, false, true, true },
    ["SIDE-BOTTOM"]           = { true, true, false, false },
    ["TRICORNER-TOPLEFT"]     = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"]    = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"]  = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

--- Calculate button offset dynamically from Minimap size and GetMinimapShape().
local function GetPositionFromAngle(angle)
    local cos, sin = math_cos(angle), math_sin(angle)
    local round = true
    local shape = _G.GetMinimapShape and _G.GetMinimapShape() or "ROUND"
    local quadTable = MINIMAP_SHAPES[shape]
    if quadTable then
        local q = 1
        if cos < 0 then q = q + 1 end
        if sin > 0 then q = q + 2 end
        round = quadTable[q]
    end
    local w = (Minimap and Minimap.GetWidth and Minimap:GetWidth()) or 140
    local h = (Minimap and Minimap.GetHeight and Minimap:GetHeight()) or 140
    local rX, rY = w / 2 + 6, h / 2 + 6
    if round then
        return cos * rX, sin * rY
    end
    local x = math_max(-rX, math_min(rX, cos * rX * 1.4142))
    local y = math_max(-rY, math_min(rY, sin * rY * 1.4142))
    return x, y
end

--- Calculate cursor angle relative to Minimap center in Minimap's own coordinate space.
local function GetAngleFromCursor()
    if not Minimap then return DEFAULT_ANGLE end
    local mx, my = Minimap:GetCenter()
    if not mx or not my then return DEFAULT_ANGLE end
    local cx, cy = GetCursorPosition()
    local scale = (Minimap.GetEffectiveScale and Minimap:GetEffectiveScale())
        or (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    if scale <= 0 then scale = 1 end
    cx, cy = cx / scale, cy / scale
    return math_atan2(cy - my, cx - mx)
end

--- Create the minimap button frame
function MinimapButton:Create()
    if self.button then return self.button end
    if not Minimap then
        QR:Debug("MinimapButton: Minimap frame not found")
        return nil
    end

    local btn = CreateFrame("Button", "QRMinimapButton", Minimap)
    btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(QR.LOGO_MINIMAP_PATH or "Interface\\Icons\\INV_Misc_Map02")
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    icon:SetPoint("CENTER")
    QR.CropIcon(icon)
    btn.icon = icon

    local overlay = btn:CreateTexture(nil, "OVERLAY")
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetSize(54, 54)
    overlay:SetPoint("TOPLEFT", -1, 1)
    btn.overlay = overlay

    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    btn:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" or mouseButton == "MiddleButton" then
            if QR.TeleportPanel then
                local isOpen = QR.TeleportPanel.isShowing
                PlaySound(isOpen and SOUNDKIT.IG_MAINMENU_CLOSE or SOUNDKIT.IG_MAINMENU_OPEN)
                QR.TeleportPanel:Toggle("minimap-right")
            end
        elseif IsShiftKeyDown and IsShiftKeyDown() then
            if QR.RouteTracker then
                local isOpen = QR.RouteTracker.isShowing
                PlaySound(isOpen and SOUNDKIT.IG_MAINMENU_CLOSE or SOUNDKIT.IG_MAINMENU_OPEN)
                QR.RouteTracker:Toggle()
            end
        else
            if QR.MainFrame then
                local isOpen = QR.UI and QR.UI.IsRouteVisible and QR.UI:IsRouteVisible()
                PlaySound(isOpen and SOUNDKIT.IG_MAINMENU_CLOSE or SOUNDKIT.IG_MAINMENU_OPEN)
                QR.MainFrame:Toggle("route", "minimap-left")
            end
        end
    end)

    -- Clean 3-line tooltip (no branding/credits footer)
    local L = QR.L
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L["ADDON_TITLE"] or "QuickRoute")
        GameTooltip:AddLine(L["TOOLTIP_MINIMAP_LEFT"] or "Left-click: Toggle route", 0.85, 0.85, 0.85)
        GameTooltip:AddLine(L["TOOLTIP_MINIMAP_RIGHT"] or "Right-click: Teleport Atlas", 0.85, 0.85, 0.85)
        GameTooltip:AddLine(L["TOOLTIP_MINIMAP_SHIFT_LEFT"] or "Shift-click: Live Travel Strip", 0.70, 0.82, 0.90)
        GameTooltip:AddLine(L["TOOLTIP_MINIMAP_DRAG"] or "Drag: Move button", 0.65, 0.65, 0.65)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)

    btn:SetMovable(true)
    btn:RegisterForDrag("LeftButton")
    btn:SetScript("OnDragStart", function(self)
        self._dragging = true
        self:SetScript("OnUpdate", function(s)
            local angle = GetAngleFromCursor()
            local x, y = GetPositionFromAngle(angle)
            s:ClearAllPoints()
            s:SetPoint("CENTER", Minimap, "CENTER", x, y)
            if QR.db then
                QR.db.minimapAngle = angle
            end
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self._dragging = false
        self:SetScript("OnUpdate", nil)
    end)

    self.button = btn
    return btn
end

function MinimapButton:UpdatePosition()
    if not self.button then return end
    local angle = QR.db and QR.db.minimapAngle
    if not (QR.IsPublicNumber and QR.IsPublicNumber(angle)) then
        angle = DEFAULT_ANGLE
    end
    local x, y = GetPositionFromAngle(angle)
    self.button:ClearAllPoints()
    self.button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function MinimapButton:Show()
    if not self.button then
        self:Create()
    end
    if self.button then
        self:UpdatePosition()
        self.button:Show()
    end
end

function MinimapButton:Hide()
    if self.button then
        self.button:Hide()
    end
end

function MinimapButton:ApplyVisibility()
    if QR.db and QR.db.showMinimap then
        self:Show()
    else
        self:Hide()
    end
end

function MinimapButton:Initialize()
    if self.initialized then return end
    self.initialized = true

    self:Create()
    self:ApplyVisibility()

    QR:Debug("MinimapButton initialized")
end
