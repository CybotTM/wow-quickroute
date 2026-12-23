-- MainFrame.lua
-- Route Details Drawer (420 x max 500 Parchment Drawer) and facade for Main window API.
local ADDON_NAME, QR = ...

local pairs, ipairs, type, tostring, pcall = pairs, ipairs, type, tostring, pcall
local table_insert = table.insert
local string_format = string.format
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local GameTooltip = _G.GameTooltip
local GameTooltip_Hide = _G.GameTooltip_Hide
local C_Timer = _G.C_Timer

-------------------------------------------------------------------------------
-- MainFrame Module (Route Details Drawer)
-------------------------------------------------------------------------------
QR.MainFrame = {
    frame = nil,
    activeTab = "route",
    isShowing = false,
    wasShowingBeforeCombat = false,
    initialized = false,
    closeCount = 0,
}

local MainFrame = QR.MainFrame

local FRAME_WIDTH = 440
local FRAME_HEIGHT = 490
local HEADER_BAR_HEIGHT = 36

--- Create the 440x490 parchment Route Details Drawer.
function MainFrame:CreateFrame()
    if self.frame then return self.frame end

    local L = QR.L or {}
    local frame
    if QR.Chrome and QR.Chrome.CreateParchmentDrawer then
        frame = QR.Chrome.CreateParchmentDrawer({
            name = "QuickRouteMainFrame",
            width = FRAME_WIDTH,
            height = FRAME_HEIGHT,
            title = L["ADDON_TITLE"] or "QuickRoute",
            saveKey = "mainFrame",
            frameStrata = "HIGH",
        })
    else
        local tmpl = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
        frame = CreateFrame("Frame", "QuickRouteMainFrame", _G.UIParent, tmpl)
        frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("HIGH")
        frame:Hide()
    end

    local content = frame.Content or frame

    -- Clickable Destination Header Bar (opens Wayfinder Spotlight)
    local destBtn = CreateFrame("Button", nil, content)
    destBtn:SetHeight(HEADER_BAR_HEIGHT)
    destBtn:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -2)
    destBtn:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, -2)

    local destBg = destBtn:CreateTexture(nil, "BACKGROUND")
    destBg:SetAllPoints()
    destBg:SetColorTexture(0.14, 0.11, 0.08, 0.88)

    local destHl = destBtn:CreateTexture(nil, "HIGHLIGHT")
    destHl:SetAllPoints()
    destHl:SetColorTexture(0.75, 0.60, 0.22, 0.16)

    local searchIcon = destBtn:CreateTexture(nil, "ARTWORK")
    searchIcon:SetSize(16, 16)
    searchIcon:SetPoint("LEFT", destBtn, "LEFT", 8, 0)
    if QR.Chrome then
        QR.Chrome:ApplyVerifiedAtlas(searchIcon, "common-search-magnifyingglass",
            "Interface\\Common\\UI-Searchbox-Icon", false)
    end

    local atlasQuickBtn = CreateFrame("Button", nil, destBtn)
    atlasQuickBtn:SetSize(22, 22)
    atlasQuickBtn:SetPoint("RIGHT", destBtn, "RIGHT", -6, 0)
    local atlasTex = atlasQuickBtn:CreateTexture(nil, "ARTWORK")
    atlasTex:SetAllPoints()
    if QR.Chrome then
        local applied = QR.Chrome:ApplyVerifiedAtlas(atlasTex, "dashboard-panel-homestone-teleport-button",
            "Interface\\Icons\\INV_Misc_Rune_01", false)
        if not applied then QR.CropIcon(atlasTex) end
    else
        QR.CropIcon(atlasTex)
    end
    local atlasHl = atlasQuickBtn:CreateTexture(nil, "HIGHLIGHT")
    atlasHl:SetAllPoints()
    atlasHl:SetColorTexture(1, 1, 1, 0.25)
    atlasQuickBtn:SetScript("OnClick", function()
        if QR.PlayUISound and SOUNDKIT then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        if QR.TeleportPanel and QR.TeleportPanel.Show then
            QR.TeleportPanel:Show("drawer-atlas-btn")
        end
    end)
    atlasQuickBtn:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(L["TOOLTIP_TELEPORT_ATLAS"] or "Open Teleport Atlas")
            GameTooltip:Show()
        end
    end)
    atlasQuickBtn:SetScript("OnLeave", GameTooltip_Hide)
    frame.atlasButton = atlasQuickBtn

    local subtitle = destBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    subtitle:SetPoint("LEFT", searchIcon, "RIGHT", 6, 0)
    subtitle:SetPoint("RIGHT", atlasQuickBtn, "LEFT", -6, 0)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetWordWrap(false)
    subtitle:SetTextColor(1.0, 0.85, 0.30, 1)
    subtitle:SetText(L["CLICK_CHOOSE_DESTINATION"] or "Click to choose destination...")
    self.subtitle = subtitle
    frame.subtitle = subtitle

    destBtn:SetScript("OnClick", function()
        if QR.PlayUISound and SOUNDKIT then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        if QR.DestinationSearch and QR.DestinationSearch.Show then
            QR.DestinationSearch:Show(destBtn)
        end
    end)
    destBtn:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
            GameTooltip:SetText(subtitle:GetText() or L["TAB_ROUTE"] or "Route")
            GameTooltip:AddLine(L["WAYFINDER_HINT"] or "Click to search cities, dungeons, quests, or services (/qr to)", 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end
    end)
    destBtn:SetScript("OnLeave", GameTooltip_Hide)
    self.destinationHeader = destBtn

    -- Route content container inside drawer below destination header
    local routeContent = CreateFrame("Frame", nil, content)
    routeContent:SetPoint("TOPLEFT", destBtn, "BOTTOMLEFT", 0, -4)
    routeContent:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -4, 4)
    routeContent:Show()
    self.routeContent = routeContent

    -- Close handler bookkeeping
    if frame.CloseButton then
        frame.CloseButton:SetScript("OnClick", function()
            if QR.PlayUISound and SOUNDKIT then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_CLOSE) end
            MainFrame:Hide("close-button")
        end)
    end
    frame:HookScript("OnHide", function()
        if frame.IsShown and frame:IsShown() then return end
        local hideReason = MainFrame._hideReason or "frame-hidden"
        MainFrame._hideReason = nil
        local fromHide = MainFrame._fromHide
        MainFrame._fromHide = nil
        if MainFrame.isShowing or hideReason ~= "frame-hidden" then
            if QR.Diagnostics and QR.Diagnostics.TraceWindow then
                QR.Diagnostics:TraceWindow("onhide", MainFrame.activeTab, hideReason)
            end
            MainFrame.isShowing = false
            if not fromHide and hideReason ~= "combat" then
                MainFrame.closeCount = (MainFrame.closeCount or 0) + 1
            end
            MainFrame.wasShowingBeforeCombat = false
            MainFrame:ReleaseTabContent()
        end
    end)

    self.frame = frame
    self.activeTab = "route"
    return frame
end

--- Keep SetActiveTab compatibility for tests and callers.
function MainFrame:SetActiveTab(tabName)
    if tabName == "teleports" and QR.TeleportPanel and QR.TeleportPanel.CreateFrame then
        self.activeTab = "route"
        QR.TeleportPanel:Show("tab-forward")
        return
    end
    self.activeTab = "route"
    if self.routeContent then self.routeContent:Show() end
    if QR.UI and QR.UI.frame then
        QR.UI.frame:Show()
        QR.UI:RefreshRoute()
    end
end

--- Provide content container for UI (and compatibility fallback for teleports callers).
function MainFrame:GetContentFrame(tabName)
    if tabName ~= "route" and tabName ~= "teleports" then return nil end
    if not self.frame then self:CreateFrame() end
    if tabName == "teleports" then
        if not self.teleportFallback then
            self.teleportFallback = CreateFrame("Frame", nil, self.frame)
            self.teleportFallback:Hide()
        end
        return self.teleportFallback
    end
    return self.routeContent
end

--- Check whether this show reason should open the compact Live Travel Strip
-- instead of the full parchment Route Details Drawer.
function MainFrame:RoutesGoToTracker(reason)
    if self.isShowing then
        return false
    end
    if not (QR.RouteTracker and QR.RouteTracker:GetMode() == QR.RouteTracker.MODE_COMPACT) then
        return false
    end
    if not reason then return false end
    if reason:match("^waypoint%-auto") or reason == "poi-routing"
        or reason == "slash-qr" or reason == "slash-qr-service"
        or reason == "minimap-left" or reason == "quest-button" then
        return true
    end
    return false
end

--- Show the Route Details Drawer (or route automatic requests to the Live Travel Strip).
function MainFrame:Show(tabName, reason)
    if QR.Diagnostics and QR.Diagnostics.TraceWindow then
        QR.Diagnostics:TraceWindow("show", tabName or "route", reason)
    end
    if tabName == "teleports" then
        if QR.TeleportPanel and QR.TeleportPanel.Show then
            QR.TeleportPanel:Show(reason or "mainframe-teleports")
        end
        return
    end
    if self:RoutesGoToTracker(reason) then
        if QR.RouteTracker then
            QR.RouteTracker:Show(true)
            if QR.UI and QR.UI.RefreshRoute then
                QR.UI:RefreshRoute()
            end
        end
        return
    end

    if not self.frame then self:CreateFrame() end
    if QR.RouteTracker and QR.RouteTracker.isShowing and reason == "tracker-expand" then
        QR.RouteTracker:Hide("tracker-expand")
    end

    self.isShowing = true
    self.wasShowingBeforeCombat = false
    self.activeTab = "route"
    if QR.FitWindowScale and QR.db and QR.db.windowScale then
        QR.FitWindowScale(self.frame, QR.db.windowScale)
    end
    self.frame:Show()

    if QR.UI and QR.UI.frame then
        QR.UI.frame:Show()
        QR.UI:RefreshRoute()
    end
end

--- Release secure frames held inside tabs (used before combat).
function MainFrame:ReleaseTabContent()
    if QR.UI and QR.UI.ReleasePanelUseButton then QR.UI:ReleasePanelUseButton() end
    if QR.UI and QR.UI.stepLabels then
        for _, stepFrame in ipairs(QR.UI.stepLabels) do
            if stepFrame.useButton and QR.SecureButtons then
                QR.SecureButtons:ReleaseButton(stepFrame.useButton)
                stepFrame.useButton = nil
            end
        end
    end
end

function MainFrame:ClosedSince(count)
    if self.isShowing or (QR.RouteTracker and QR.RouteTracker.isShowing) then
        return false
    end
    return (self.closeCount or 0) > (count or 0)
end

--- Hide the Route Details Drawer.
function MainFrame:Hide(reason)
    if QR.Diagnostics and QR.Diagnostics.TraceWindow then
        QR.Diagnostics:TraceWindow("hide", self.activeTab, reason)
    end
    self.wasShowingBeforeCombat = false
    if reason ~= "combat" then
        self.closeCount = (self.closeCount or 0) + 1
    end
    self.isShowing = false
    self:ReleaseTabContent()
    if QR.RouteTracker and QR.RouteTracker.isShowing and reason ~= "switch-compact" then
        QR.RouteTracker:Hide(reason or "mainframe-hide")
    end
    if self.frame and self.frame.IsShown and self.frame:IsShown() then
        self._hideReason = reason or "hide"
        self._fromHide = true
        self.frame:Hide()
        self._hideReason = nil
        self._fromHide = nil
    elseif self.frame then
        self.frame:Hide()
    end
end

--- Toggle route view (Live Travel Strip in compact mode, Drawer in window mode).
function MainFrame:Toggle(tabName, reason)
    if QR.Diagnostics and QR.Diagnostics.TraceWindow then
        QR.Diagnostics:TraceWindow("toggle", tabName or self.activeTab, reason)
    end
    if tabName == "teleports" then
        if QR.TeleportPanel and QR.TeleportPanel.Toggle then
            QR.TeleportPanel:Toggle(reason)
        end
        return
    end
    if self.isShowing then
        self:Hide(reason or "toggle")
        return
    end
    if self:RoutesGoToTracker(reason or "slash-qr") then
        if QR.RouteTracker then
            if QR.RouteTracker.isShowing then
                QR.RouteTracker:Hide()
            else
                QR.RouteTracker:Show()
                if QR.UI and QR.UI.displayedResult then
                    QR.RouteTracker:Update(QR.UI.displayedResult)
                elseif QR.UI then
                    QR.UI:RefreshRoute()
                end
            end
        end
        return
    end
    if self.isShowing then
        self:Hide(reason or "toggle")
    else
        self:Show("route", reason or "toggle")
    end
end

--- Initialize the MainFrame module.
function MainFrame:Initialize()
    if self.initialized then return end
    self.initialized = true

    self:CreateFrame()

    -- No automatic combat reopen: release secure actions cleanly on combat enter,
    -- dim any locked teleport steps without closing player's drawer or auto-popping after.
    QR:RegisterCombatCallback(
        function()
            if MainFrame.isShowing then
                MainFrame:ReleaseTabContent()
            end
        end,
        function()
            if MainFrame.isShowing and QR.UI then
                QR.UI:OnCombatEnd()
            end
        end
    )

    QR:Debug("MainFrame initialized")
end
