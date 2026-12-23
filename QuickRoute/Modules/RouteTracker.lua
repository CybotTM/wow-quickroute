-- RouteTracker.lua
-- Live Travel Strip: compact, Blizzard-native HUD strip that replaces the
-- full Route Drawer as the default in-world routing surface.
local ADDON_NAME, QR = ...

local pairs, ipairs, type, tostring, pcall = pairs, ipairs, type, tostring, pcall
local math_max, math_min, math_floor = math.max, math.min, math.floor
local string_format = string.format
local table_insert = table.insert
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local GameTooltip = _G.GameTooltip
local GameTooltip_Hide = _G.GameTooltip_Hide
local C_Timer = _G.C_Timer

local WIDTH = 288
local PAD = 10
local HEADER_H = 22
local ACTION_SIZE = 32
local STEP_H = 40
local NEXT_H = 18
local BANNER_H = 26
local MESSAGE_H = 24
local ARRIVAL_FADE_DELAY = 3.0

local MODE_WINDOW = "window"
local MODE_COMPACT = "compact"

local RouteTracker = {
    frame = nil,
    isShowing = false,
    result = nil,
    currentIndex = nil,
    destination = nil,
    actionOverlay = nil,
    banners = {},
    nextRows = {},
    _arrivalGen = 0,
}
QR.RouteTracker = RouteTracker
RouteTracker.MODE_WINDOW = MODE_WINDOW
RouteTracker.MODE_COMPACT = MODE_COMPACT

--- Current route presentation mode ("compact" = Live Travel Strip, "window" = Route Drawer).
function RouteTracker:GetMode()
    return (QR.db and QR.db.routeViewMode == MODE_WINDOW) and MODE_WINDOW or MODE_COMPACT
end

--- Switch default route display to the Live Travel Strip and show it.
function RouteTracker:SwitchToCompact()
    if QR.db then QR.db.routeViewMode = MODE_COMPACT end
    if QR.MainFrame and QR.MainFrame.isShowing then QR.MainFrame:Hide("switch-compact") end
    self:Show()
    if QR.UI and QR.UI.RefreshRoute then
        QR.UI:RefreshRoute()
    end
end

--- Switch to the parchment Route Details Drawer and open it.
function RouteTracker:SwitchToWindow()
    if QR.db then QR.db.routeViewMode = MODE_WINDOW end
    self:Hide("tracker-expand")
    if QR.MainFrame then QR.MainFrame:Show("route", "tracker-expand") end
end

--- Compute dynamic anchor left of ObjectiveTrackerFrame without colliding.
function RouteTracker:ApplyAnchor(frame)
    frame = frame or self.frame
    if not frame or not frame.ClearAllPoints or not _G.UIParent then return end
    frame:ClearAllPoints()
    local pos = QR.db and QR.db.trackerPosition
    if type(pos) == "table" and pos.point and QR.IsValidWindowPosition
        and QR.IsValidWindowPosition(pos.point, pos.relPoint or pos.point, pos.x, pos.y) then
        frame:SetPoint(pos.point, _G.UIParent, pos.relPoint or pos.point, pos.x, pos.y)
        return
    end
    local objTracker = _G.ObjectiveTrackerFrame
    local uiParent = _G.UIParent
    if objTracker and objTracker.IsShown and objTracker:IsShown() and objTracker.GetLeft then
        local ok, left = pcall(objTracker.GetLeft, objTracker)
        local pWidth = uiParent.GetWidth and uiParent:GetWidth() or 1024
        if ok and not (issecretvalue and issecretvalue(left)) and not (issecretvalue and issecretvalue(pWidth))
            and type(left) == "number" and left > WIDTH + 48 then
            local rightOffset = left - pWidth - 20
            frame:SetPoint("TOPRIGHT", uiParent, "TOPRIGHT", math_min(-24, rightOffset), -210)
            return
        end
    end
    frame:SetPoint("TOPRIGHT", uiParent, "TOPRIGHT", -24, -210)
end

local function CreateIconButton(parent, atlasName, fallbackTex, size, tooltipText, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(size, size)
    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    if QR.Chrome then
        QR.Chrome:ApplyVerifiedAtlas(tex, atlasName, fallbackTex, false)
    elseif fallbackTex then
        tex:SetTexture(fallbackTex)
    end
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.22)
    btn:SetScript("OnClick", onClick)
    btn:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
            GameTooltip:SetText(tooltipText)
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    return btn
end

function RouteTracker:CreateFrame()
    if self.frame then return self.frame end
    local L = QR.L or {}
    local frame
    if QR.Chrome and QR.Chrome.CreateHudStrip then
        frame = QR.Chrome.CreateHudStrip({
            name = "QuickRouteTracker",
            width = WIDTH,
            height = 104,
            frameStrata = "MEDIUM",
            movable = true,
            defaultAnchorFn = function(f) RouteTracker:ApplyAnchor(f) end,
        })
    else
        frame = CreateFrame("Frame", "QuickRouteTracker", _G.UIParent, "BackdropTemplate")
        frame:SetSize(WIDTH, 104)
        frame:SetFrameStrata("MEDIUM")
        frame:Hide()
    end
    frame:SetScript("OnDragStop", function(f)
        if f.StopMovingOrSizing then f:StopMovingOrSizing() end
        if QR.db and f.GetPoint then
            local point, _, relPoint, x, y = f:GetPoint(1)
            if point then
                QR.db.trackerPosition = { point = point, relPoint = relPoint, x = x, y = y }
            end
        end
    end)

    -- Top control header bar
    local header = CreateFrame("Frame", nil, frame)
    header:SetHeight(HEADER_H)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -6)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -6)
    local headerBg = header:CreateTexture(nil, "BACKGROUND")
    headerBg:SetAllPoints()
    if QR.Chrome then
        QR.Chrome:ApplyVerifiedAtlas(headerBg, "Objective-Header", nil, false)
    end
    headerBg:SetAlpha(0.35)
    self.header = header

    local closeBtn = CreateIconButton(header, "common-icon-redx", "Interface\\Buttons\\UI-Panel-MinimizeButton-Up",
        16, _G.CLOSE or "Close", function() RouteTracker:Hide() end)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", 0, 0)
    self.closeButton = closeBtn

    local expandBtn = CreateIconButton(header, "RedButton-Expand", "Interface\\Buttons\\UI-PlusButton-Up",
        16, L["ROUTE_EXPAND"] or "Open Route Details Drawer", function() RouteTracker:SwitchToWindow() end)
    expandBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    self.expandButton = expandBtn

    local refreshBtn = CreateIconButton(header, "UI-RefreshButton", nil,
        14, L["REFRESH"] or "Refresh", function()
            if QR.UI and QR.UI.RefreshRoute then QR.UI:RefreshRoute() end
        end)
    refreshBtn:SetPoint("RIGHT", expandBtn, "LEFT", -4, 0)
    self.refreshButton = refreshBtn

    local destBtn = CreateFrame("Button", nil, header)
    destBtn:SetPoint("LEFT", header, "LEFT", 2, 0)
    destBtn:SetPoint("RIGHT", refreshBtn, "LEFT", -4, 0)
    destBtn:SetHeight(HEADER_H)
    local destFS = destBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    destFS:SetPoint("TOPLEFT", destBtn, "TOPLEFT", 0, 0)
    destFS:SetPoint("BOTTOMRIGHT", destBtn, "BOTTOMRIGHT", 0, 0)
    destFS:SetJustifyH("LEFT")
    destFS:SetWordWrap(false)
    destFS:SetTextColor(1.0, 0.82, 0.20, 1)
    destBtn:SetScript("OnClick", function()
        if QR.DestinationSearch and QR.DestinationSearch.Show then
            QR.DestinationSearch:Show()
        else
            RouteTracker:SwitchToWindow()
        end
    end)
    destBtn:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_TOPLEFT")
            GameTooltip:SetText(destFS:GetText() or L["ROUTE_NO_ACTIVE_TITLE"] or "QuickRoute")
            GameTooltip:AddLine(L["ROUTE_CLICK_WAYFINDER"] or "Click to choose another destination", 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end
    end)
    destBtn:SetScript("OnLeave", GameTooltip_Hide)
    self.destination = destFS
    self.destinationButton = destBtn

    -- Tier 1: Active Step + 32x32 Secure Action Slot
    local stepRow = CreateFrame("Frame", nil, frame)
    stepRow:SetHeight(STEP_H)
    stepRow:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
    stepRow:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -6)
    self.stepRow = stepRow

    local action = CreateFrame("Button", nil, stepRow)
    action:SetSize(ACTION_SIZE, ACTION_SIZE)
    action:SetPoint("LEFT", stepRow, "LEFT", 0, 0)
    local actionIcon = action:CreateTexture(nil, "ARTWORK")
    actionIcon:SetAllPoints()
    actionIcon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    QR.CropIcon(actionIcon)
    local actionBorder = action:CreateTexture(nil, "BACKGROUND", nil, -1)
    actionBorder:SetPoint("TOPLEFT", action, "TOPLEFT", -1, 1)
    actionBorder:SetPoint("BOTTOMRIGHT", action, "BOTTOMRIGHT", 1, -1)
    actionBorder:SetColorTexture(0.75, 0.58, 0.22, 0.55)
    local okCD, actionCooldown = pcall(CreateFrame, "Cooldown", nil, action, "CooldownFrameTemplate")
    if okCD and actionCooldown then
        actionCooldown:SetAllPoints()
    else
        actionCooldown = nil
    end
    action.icon = actionIcon
    action.cooldown = actionCooldown
    action:SetScript("OnClick", function() RouteTracker:SetWaypoint() end)
    action:SetScript("OnEnter", function(owner)
        if not GameTooltip then return end
        GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
        local step = RouteTracker.result and RouteTracker.currentIndex and RouteTracker.result.steps
            and RouteTracker.result.steps[RouteTracker.currentIndex]
        if InCombatLockdown and InCombatLockdown() then
            GameTooltip:SetText(L["IN_COMBAT_PAUSED"] or "Paused in combat", 1, 0.65, 0.2)
            GameTooltip:AddLine(L["TOOLTIP_SET_WAYPOINT"] or "Click to set waypoint", 0.85, 0.85, 0.85, true)
        elseif step and (step.teleportID or step.spellID) then
            local id = step.teleportID or step.spellID
            local srcType = step.sourceType or (step.type == "teleport" and (step.isSpell and "spell" or "item") or "spell")
            if srcType == "spell" and GameTooltip.SetSpellByID then
                GameTooltip:SetSpellByID(id)
            elseif GameTooltip.SetItemByID then
                GameTooltip:SetItemByID(id)
            else
                GameTooltip:SetText(step.label or step.action or L["TELEPORT"] or "Teleport")
            end
            if QR.AddEquippableTooltipHint then
                QR.AddEquippableTooltipHint(GameTooltip, id)
            end
            GameTooltip:AddLine(L["TRACKER_CLICK_CAST"] or "Click to use teleport or set waypoint", 0.7, 0.9, 0.7)
        else
            GameTooltip:SetText(L["WAYPOINT_SET_BUTTON"] or "Set Waypoint")
            GameTooltip:AddLine(L["TOOLTIP_SET_WAYPOINT"] or "Place map waypoint for this step", 0.85, 0.85, 0.85)
        end
        GameTooltip:Show()
    end)
    action:SetScript("OnLeave", GameTooltip_Hide)
    action:Show()
    self.actionButton = action

    local progressFS = stepRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    progressFS:SetPoint("TOPLEFT", action, "TOPRIGHT", 8, 0)
    progressFS:SetPoint("TOPRIGHT", stepRow, "TOPRIGHT", 0, 0)
    progressFS:SetJustifyH("LEFT")
    progressFS:SetTextColor(0.55, 0.85, 0.72, 1)
    self.progress = progressFS

    local currentFS = stepRow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    currentFS:SetPoint("TOPLEFT", progressFS, "BOTTOMLEFT", 0, -2)
    currentFS:SetPoint("BOTTOMRIGHT", stepRow, "BOTTOMRIGHT", 0, 0)
    currentFS:SetJustifyH("LEFT")
    currentFS:SetJustifyV("TOP")
    currentFS:SetWordWrap(true)
    self.currentText = currentFS

    -- Tier 2: Upcoming Step Peek + Remaining Count
    local nextFS = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nextFS:SetHeight(NEXT_H)
    nextFS:SetPoint("TOPLEFT", stepRow, "BOTTOMLEFT", 0, -4)
    nextFS:SetPoint("TOPRIGHT", stepRow, "BOTTOMRIGHT", 0, -4)
    nextFS:SetJustifyH("LEFT")
    nextFS:SetWordWrap(false)
    nextFS:SetTextColor(0.72, 0.72, 0.72, 1)
    self.nextStepText = nextFS

    -- Conditional Banner Container (Multi-Stop / Zidormi / Detour / Combat)
    local bannerFrame = CreateFrame("Button", nil, frame)
    bannerFrame:SetHeight(BANNER_H)
    bannerFrame:SetPoint("TOPLEFT", nextFS, "BOTTOMLEFT", 0, -4)
    bannerFrame:SetPoint("TOPRIGHT", nextFS, "BOTTOMRIGHT", 0, -4)
    local bannerBg = bannerFrame:CreateTexture(nil, "BACKGROUND")
    bannerBg:SetAllPoints()
    bannerBg:SetColorTexture(0.24, 0.17, 0.05, 0.80)
    local bannerText = bannerFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bannerText:SetPoint("LEFT", bannerFrame, "LEFT", 6, 0)
    bannerText:SetPoint("RIGHT", bannerFrame, "RIGHT", -6, 0)
    bannerText:SetJustifyH("LEFT")
    bannerText:SetWordWrap(false)
    bannerFrame.text = bannerText
    bannerFrame:Hide()
    self.bannerFrame = bannerFrame

    -- Status / Empty / Arrival message (clickable button to open Wayfinder)
    local msgBtn = CreateFrame("Button", nil, frame)
    msgBtn:SetPoint("TOPLEFT", stepRow, "TOPLEFT", 0, 0)
    msgBtn:SetPoint("TOPRIGHT", stepRow, "TOPRIGHT", 0, 0)
    msgBtn:SetHeight(MESSAGE_H)
    msgBtn:SetScript("OnClick", function()
        if QR.PlayUISound and SOUNDKIT then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        if InCombatLockdown and InCombatLockdown() then
            QR:Print(L["CANNOT_USE_IN_COMBAT"] or "Cannot use during combat")
            return
        end
        if QR.DestinationSearch and QR.DestinationSearch.Show then
            QR.DestinationSearch:Show()
        end
    end)
    msgBtn:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
            GameTooltip:SetText(L["OPEN_WAYFINDER"] or "Open Wayfinder")
            GameTooltip:Show()
        end
    end)
    msgBtn:SetScript("OnLeave", GameTooltip_Hide)
    local msgFS = msgBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    msgFS:SetPoint("TOPLEFT", msgBtn, "TOPLEFT", 0, 0)
    msgFS:SetPoint("TOPRIGHT", msgBtn, "TOPRIGHT", 0, 0)
    msgFS:SetJustifyH("LEFT")
    msgFS:SetWordWrap(true)
    msgFS:SetTextColor(0.78, 0.78, 0.78, 1)
    msgBtn.SetText = function(_, t)
        msgFS:SetText(t)
        local h = math_max(MESSAGE_H, (msgFS.GetStringHeight and msgFS:GetStringHeight() or 0) + 4)
        msgBtn:SetHeight(h)
    end
    msgBtn.GetText = function() return msgFS:GetText() end
    msgBtn.GetStringHeight = function() return msgFS.GetStringHeight and msgFS:GetStringHeight() or MESSAGE_H end
    msgBtn:Hide()
    self.message = msgBtn

    frame:HookScript("OnHide", function()
        RouteTracker.isShowing = false
        RouteTracker:ReleaseSecureAction()
        if GameTooltip_Hide then GameTooltip_Hide() end
    end)

    if _G.EventRegistry and _G.EventRegistry.RegisterCallback then
        _G.EventRegistry:RegisterCallback("EditMode.Exit", function()
            if RouteTracker.isShowing and not (QR.db and QR.db.trackerPosition) then
                RouteTracker:ApplyAnchor()
            end
        end, RouteTracker)
    end

    self.frame = frame
    return frame
end

function RouteTracker:ReleaseSecureAction()
    if self.actionOverlay and QR.SecureButtons then
        QR.SecureButtons:ReleaseButton(self.actionOverlay)
    end
    self.actionOverlay = nil
    if QR.SecureButtons and QR.SecureButtons.UpdateNextStepBinding then
        QR.SecureButtons:UpdateNextStepBinding(nil)
    end
end

function RouteTracker:Show(skipUpdate)
    local frame = self:CreateFrame()
    self:ApplyAnchor(frame)
    self.isShowing = true
    self._arrivalGen = (self._arrivalGen or 0) + 1
    frame:Show()
    if skipUpdate then return end
    if self.result then
        self:Update(self.result, self.currentIndex)
    else
        self:ShowMessage((QR.L and QR.L["NO_ACTIVE_ROUTE"]) or "No active route. Click here or press Wayfinder to pick a destination.")
    end
end

function RouteTracker:Hide(reason)
    local wasShowing = self.isShowing
    self:ReleaseSecureAction()
    self.isShowing = false
    if wasShowing and reason ~= "combat" and reason ~= "tracker-expand" then
        if QR.MainFrame then
            QR.MainFrame.closeCount = (QR.MainFrame.closeCount or 0) + 1
        end
        if QR.Diagnostics and QR.Diagnostics.TraceWindow then
            QR.Diagnostics:TraceWindow("hide", "route", reason or "tracker-close")
        end
    end
    if self.frame then self.frame:Hide() end
end

function RouteTracker:Toggle()
    if self.isShowing then
        self:Hide()
    else
        self:Show()
        if QR.UI and QR.UI.displayedResult then
            self:Update(QR.UI.displayedResult)
        end
    end
end

function RouteTracker:ShowMessage(text)
    local frame = self:CreateFrame()
    self:ReleaseSecureAction()
    self.result = nil
    self.currentIndex = nil
    if self.stepRow then self.stepRow:Hide() end
    if self.nextStepText then self.nextStepText:Hide() end
    if self.bannerFrame then self.bannerFrame:Hide() end
    self.destination:SetText((QR.L and QR.L["ADDON_TITLE"]) or "QuickRoute")
    self.message:SetText(text or "")
    self.message:Show()
    self:Resize()
    if QR.SecureButtons and QR.SecureButtons.SyncOverlaysNow then
        QR.SecureButtons:SyncOverlaysNow()
    end
    return frame
end

function RouteTracker:Resize()
    if not self.frame then return end
    local h = 12 + HEADER_H + 6
    if self.message and self.message:IsShown() then
        local msgH = math_max(MESSAGE_H, (self.message.GetStringHeight and self.message:GetStringHeight() or 0) + 4)
        h = h + msgH + 14
    else
        h = h + STEP_H + 4
        if self.bannerFrame then
            self.bannerFrame:ClearAllPoints()
            if self.nextStepText and self.nextStepText:IsShown() then
                self.bannerFrame:SetPoint("TOPLEFT", self.nextStepText, "BOTTOMLEFT", 0, -4)
                self.bannerFrame:SetPoint("TOPRIGHT", self.nextStepText, "BOTTOMRIGHT", 0, -4)
            elseif self.stepRow then
                self.bannerFrame:SetPoint("TOPLEFT", self.stepRow, "BOTTOMLEFT", 0, -4)
                self.bannerFrame:SetPoint("TOPRIGHT", self.stepRow, "BOTTOMRIGHT", 0, -4)
            end
        end
        if self.nextStepText and self.nextStepText:IsShown() then
            h = h + NEXT_H + 4
        end
        if self.bannerFrame and self.bannerFrame:IsShown() then
            h = h + BANNER_H + 4
        end
        h = h + 6
    end
    self.frame:SetHeight(math_max(72, h))
end

function RouteTracker:SetWaypoint()
    local result, idx = self.result, self.currentIndex
    if not result or not result.steps or not idx then return end
    local step = result.steps[idx]
    if not step or not QR.WaypointIntegration then return end
    if QR.PathCalculator and QR.PathCalculator.SelectStepAnchor then
        local anchor = QR.PathCalculator:SelectStepAnchor(step)
        if anchor and anchor.mapID then
            QR.WaypointIntegration:SetTomTomWaypoint(
                anchor.mapID, anchor.x or 0.5, anchor.y or 0.5,
                anchor.title or step.label or step.action or result.destination
            )
            return
        end
    end
    local x, y = step.destX, step.destY
    if not (x and y) and step.fromMapID and step.mapID == step.fromMapID then
        x, y = step.x, step.y
    end
    if not (x and y) and step.to then
        x, y = step.to.x, step.to.y
    end
    local mapID = step.destMapID or (step.to and step.to.mapID) or step.mapID
    if not mapID then return end
    QR.WaypointIntegration:SetTomTomWaypoint(mapID, x or 0.5, y or 0.5, step.label or step.action or result.destination)
end

local function ResolveStepIcon(id, srcType, step)
    if srcType == "spell" and C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        if info and info.iconID then return info.iconID end
    elseif C_Item and C_Item.GetItemIconByID then
        local tex = C_Item.GetItemIconByID(id)
        if tex then return tex end
    elseif GetItemIcon then
        local tex = GetItemIcon(id)
        if tex then return tex end
    end
    if step and step.type == "portal" then
        return "Interface\\Icons\\Spell_Arcane_PortalStormwind"
    elseif step and (step.type == "flight" or step.type == "taxi") then
        return "Interface\\Icons\\Ability_Mount_Gryphon_01"
    end
    return "Interface\\Icons\\INV_Misc_Rune_01"
end

local function ConfigureAction(self, step)
    self:ReleaseSecureAction()
    local btn = self.actionButton
    if not btn then return end
    if btn.cooldown then
        if btn.cooldown.Clear then btn.cooldown:Clear() end
        btn.cooldown:Hide()
    end
    if InCombatLockdown and InCombatLockdown() then
        btn.icon:SetTexture("Interface\\Icons\\INV_Misc_Key_03")
        QR.CropIcon(btn.icon)
        btn:SetAlpha(0.65)
        return
    end
    btn:SetAlpha(1.0)
    local isTeleport = step and (step.type == "teleport" or step.teleportID or step.spellID)
    if isTeleport and QR.SecureButtons and (step.teleportID or step.spellID) then
        local id = step.teleportID or step.spellID
        local srcType = step.sourceType or (step.type == "teleport" and (step.isSpell and "spell" or "item") or "spell")
        local secure = QR.SecureButtons:GetButton()
        if secure and QR.SecureButtons:ConfigureButton(secure, id, srcType, step.teleportData) then
            secure:SetSize(ACTION_SIZE, ACTION_SIZE)
            QR.SecureButtons:AttachOverlay(secure, btn, nil, 0, true)
            secure:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
            secure:SetAlpha(1)
            local onEnter = btn.GetScript and btn:GetScript("OnEnter")
            local onLeave = btn.GetScript and btn:GetScript("OnLeave")
            if onEnter then secure:SetScript("OnEnter", function() onEnter(btn) end) end
            if onLeave then secure:SetScript("OnLeave", onLeave) end
            secure:Show()
            self.actionOverlay = secure
            btn.icon:SetTexture(ResolveStepIcon(id, srcType, step))
            QR.CropIcon(btn.icon)
            QR.SecureButtons:UpdateNextStepBinding(step)
            return
        elseif secure then
            QR.SecureButtons:ReleaseButton(secure)
        end
    end
    -- Walk / portal / flight action
    local icon = "Interface\\Icons\\INV_Misc_Map_01"
    if step and step.type == "portal" then
        icon = "Interface\\Icons\\Spell_Arcane_PortalStormwind"
    elseif step and (step.type == "flight" or step.type == "taxi") then
        icon = "Interface\\Icons\\Ability_Mount_Gryphon_01"
    end
    btn.icon:SetTexture(icon)
    QR.CropIcon(btn.icon)
    if QR.SecureButtons then QR.SecureButtons:UpdateNextStepBinding(step) end
end

local function RefreshBanner(self, result)
    local banner = self.bannerFrame
    if not banner then return end
    local L = QR.L or {}

    if InCombatLockdown and InCombatLockdown() then
        banner.text:SetText("|cFFFF9900" .. (L["IN_COMBAT_PAUSED"] or "In combat — teleport actions locked") .. "|r")
        banner:SetScript("OnClick", nil)
        banner:Show()
        return
    end

    -- Multi-Stop banner takes priority if active
    local MR = QR.MultiRoute
    if MR and MR.GetActiveProgress then
        local stopIdx, totalStops, nextTitle = MR:GetActiveProgress()
        if stopIdx and totalStops then
            banner.text:SetText(string_format("|cFFFFD100%s %d/%d:|r %s",
                L["MULTI_ROUTE_STOP"] or "Stop", stopIdx, totalStops, nextTitle or ""))
            banner:SetScript("OnClick", function()
                if MR.Show then MR:Show() end
            end)
            banner:SetScript("OnEnter", function(owner)
                if GameTooltip then
                    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
                    GameTooltip:SetText(L["MULTI_TITLE"] or "Multi-Stop Trip")
                    GameTooltip:AddLine(L["TOOLTIP_CLICK_TO_OPEN"] or "Click to open Multi-Stop Trip planner", 0.85, 0.85, 0.85)
                    GameTooltip:Show()
                end
            end)
            banner:SetScript("OnLeave", GameTooltip_Hide)
            banner:Show()
            return
        end
    end

    -- Zidormi phase banner
    local destMapID = result and result.waypoint and result.waypoint.mapID
    local phases = destMapID and QR.TravelPhaseGroups and QR.TravelPhaseGroups[destMapID]
    if phases and QR.TravelRequirements and QR.TravelRequirements.GetActivePhase then
        local activeArt = QR.TravelRequirements:GetActivePhase(destMapID)
        local pastArt = phases[1] and phases[1].artID
        if activeArt and pastArt and activeArt == pastArt then
            banner.text:SetText("|cFFFFCC00" .. (L["PHASE_WARNING"] or "Past Timeline — Visit Zidormi") .. "|r")
            banner:SetScript("OnClick", function()
                if QR.PhasePanel and QR.PhasePanel.Show then QR.PhasePanel:Show() end
            end)
            banner:SetScript("OnEnter", function(owner)
                if GameTooltip then
                    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
                    GameTooltip:SetText(L["PHASE_TITLE"] or "Zone Phases")
                    GameTooltip:AddLine(L["PHASE_WARNING_TT"] or "Click to open zone phase controls & route to Zidormi", 0.85, 0.85, 0.85)
                    GameTooltip:Show()
                end
            end)
            banner:SetScript("OnLeave", GameTooltip_Hide)
            banner:Show()
            return
        end
    end

    -- Detour banner
    if QR.Journey then
        local j = QR.Journey:Get()
        if j and j.detour then
            banner.text:SetText("|cFF66CCFF" .. (L["JOURNEY_DETOUR_ACTIVE"] or "Detour active — Click to resume route") .. "|r")
            banner:SetScript("OnClick", function()
                QR.Journey:Resume(j.source)
                if QR.UI and QR.UI.RefreshRoute then QR.UI:RefreshRoute() end
            end)
            banner:Show()
            return
        end
    end

    banner:Hide()
end

local function FormatDuration(seconds)
    if not seconds or seconds <= 0 then return "" end
    if seconds < 60 then return string_format("%ds", math_floor(seconds + 0.5)) end
    local mins = math_floor(seconds / 60 + 0.5)
    return string_format("%dm", math_max(1, mins))
end

function RouteTracker:Update(result, currentIndex, groups)
    local frame = self:CreateFrame()
    if not result or not result.steps or #result.steps == 0 then
        local wasShowingRoute = self.result ~= nil and #(self.result.steps or {}) > 0
        if wasShowingRoute and result and result.arrived then
            self:ShowMessage("|cFF44FF66" .. ((QR.L and QR.L["ROUTE_ARRIVED"]) or "Arrived at destination!") .. "|r")
            local gen = (self._arrivalGen or 0) + 1
            self._arrivalGen = gen
            if C_Timer and C_Timer.After then
                C_Timer.After(ARRIVAL_FADE_DELAY, function()
                    if RouteTracker._arrivalGen == gen and RouteTracker.isShowing and not RouteTracker.result then
                        RouteTracker:Hide()
                    end
                end)
            end
        else
            self:ShowMessage((QR.L and QR.L["NO_ACTIVE_ROUTE"]) or "No active route.")
        end
        return frame
    end

    self._arrivalGen = (self._arrivalGen or 0) + 1
    self.result = result
    local idx = currentIndex or 1
    if idx < 1 then idx = 1 end
    if idx > #result.steps then idx = #result.steps end
    self.currentIndex = idx

    if self.message then self.message:Hide() end
    if self.stepRow then self.stepRow:Show() end

    local destTitle = (result.waypoint and result.waypoint.title) or result.destination or ((QR.L and QR.L["UNKNOWN"]) or "Destination")
    local eta = FormatDuration(result.totalTime)
    self.destination:SetText(eta ~= "" and (destTitle .. "  |cFFBBBBBB(" .. eta .. ")|r") or destTitle)

    local step = result.steps[idx]
    local total = #result.steps
    local stepLabel = step and (step.action or step.label or step.description) or ""
    local stepType = step and step.type or "step"
    self.progress:SetText(string_format("%d/%d  %s", idx, total,
        step and step.time and step.time > 0 and ("(" .. FormatDuration(step.time) .. ")") or ""))
    self.currentText:SetText(stepLabel ~= "" and stepLabel or tostring(stepType))

    ConfigureAction(self, step)

    if idx < total then
        local nextStep = result.steps[idx + 1]
        local nextText = (nextStep and (nextStep.action or nextStep.label)) or ""
        local remain = total - idx
        if remain > 1 then
            self.nextStepText:SetText(string_format("-> %s (+%d)", nextText, remain - 1))
        else
            self.nextStepText:SetText("-> " .. nextText)
        end
        self.nextStepText:Show()
    else
        self.nextStepText:Hide()
    end

    RefreshBanner(self, result)
    self:Resize()
    if QR.SecureButtons and QR.SecureButtons.SyncOverlaysNow then
        QR.SecureButtons:SyncOverlaysNow()
    end
    return frame
end

function RouteTracker:Initialize()
    if self.initialized then return end
    self.initialized = true
    self:CreateFrame()
    if QR.RegisterCombatCallback then
        QR:RegisterCombatCallback(
            function()
                if RouteTracker.isShowing then
                    RouteTracker:ReleaseSecureAction()
                    RefreshBanner(RouteTracker, RouteTracker.result)
                    RouteTracker:Resize()
                end
            end,
            function()
                if RouteTracker.isShowing and RouteTracker.result then
                    RouteTracker:Update(RouteTracker.result, RouteTracker.currentIndex)
                end
            end
        )
    end
    QR:Debug("RouteTracker initialized")
end
