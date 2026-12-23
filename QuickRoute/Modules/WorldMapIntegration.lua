-- WorldMapIntegration.lua
-- Unified World Map integration: a single 32x32 circular map button that opens
-- a compact 268px Top-5 Teleport + Zone Route flyout popover.
local ADDON_NAME, QR = ...

local pairs, ipairs, type, tostring, pcall = pairs, ipairs, type, tostring, pcall
local string_format = string.format
local table_insert, table_sort = table.insert, table.sort
local math_min, math_max = math.min, math.max
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local GameTooltip = _G.GameTooltip
local GameTooltip_Hide = _G.GameTooltip_Hide
local WorldMapFrame = _G.WorldMapFrame

local MAX_ROWS = 5
local FLYOUT_WIDTH = 268
local ROW_HEIGHT = 28
local ICON_SIZE = 22
local BUTTON_SIZE = 32

QR.WorldMapIntegration = {
    button = nil,
    flyout = nil,
    rows = {},
    overlayButtons = {},
    currentMapID = nil,
    initialized = false,
}

local WMI = QR.WorldMapIntegration

local function GetLocalizedName(id, sourceType, fallbackName)
    if sourceType == "spell" then
        if C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(id)
            if info and info.name then return info.name end
        end
        if GetSpellInfo then
            local name = GetSpellInfo(id)
            if name then return name end
        end
    else
        if GetItemInfo then
            local name = GetItemInfo(id)
            if name then return name end
        end
    end
    return fallbackName or (QR.L and QR.L["TELEPORT_FALLBACK"] or "Teleport")
end

local function GetIconTexture(id, sourceType)
    if sourceType == "spell" and C_Spell and C_Spell.GetSpellTexture then
        local tex = C_Spell.GetSpellTexture(id)
        if tex then return tex end
    elseif sourceType == "spell" and C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        if info and info.iconID then return info.iconID end
    end
    if C_Item and C_Item.GetItemIconByID then
        local tex = C_Item.GetItemIconByID(id)
        if tex then return tex end
    end
    if GetItemIcon then
        local tex = GetItemIcon(id)
        if tex then return tex end
    end
    return "Interface\\Icons\\INV_Misc_Rune_01"
end

--- Rank top-5 closest teleports to viewedMapID (direct map > same continent; ready > cooldown).
function WMI:FindTeleportsForMap(viewedMapID)
    local results = {}
    if not viewedMapID or not QR.PlayerInventory then return results end
    local teleports = QR.PlayerInventory:GetAllTeleports()
    if not teleports then return results end

    local viewedContinent = QR.GetContinentForZone and QR.GetContinentForZone(viewedMapID)
    local candidates = {}
    for id, entry in pairs(teleports) do
        local destinations = QR.TeleportDestinations
            and QR.TeleportDestinations:GetDestinations(id, entry) or { entry.data }
        for _, data in ipairs(destinations) do
            local allowed = data and (not data.requirements or
                (QR.TravelRequirements and QR.TravelRequirements:Check(data.requirements) == true))
            if allowed and data.mapID and not data.isDynamic and not data.isRandom
                and (entry.sourceType == "toy" or entry.isUsable ~= false)
                and QR.PlayerInfo and QR.PlayerInfo:CanUseTeleport(data)
                and (entry.sourceType ~= "toy" or QR.PlayerInventory:IsToyUsable(id, data))
                and (not data.usableOnMaps or QR.PlayerInfo:IsOnAnyMap(data.usableOnMaps)) then
                local isReady = false
                local cooldownRemaining
                if QR.CooldownTracker then
                    local cdInfo = QR.CooldownTracker:GetCooldown(id, entry.sourceType)
                    isReady = cdInfo and cdInfo.ready or false
                    cooldownRemaining = cdInfo and cdInfo.remaining
                end
                local isDirect = data.mapID == viewedMapID
                local isSameContinent = false
                if not isDirect and viewedContinent and QR.GetContinentForZone then
                    isSameContinent = QR.GetContinentForZone(data.mapID) == viewedContinent
                end
                if isDirect or isSameContinent then
                    table_insert(candidates, {
                        id = id,
                        data = data,
                        sourceType = entry.sourceType,
                        isReady = isReady,
                        cooldownRemaining = cooldownRemaining,
                        isDirect = isDirect,
                    })
                end
            end
        end
    end

    table_sort(candidates, function(a, b)
        if a.isDirect ~= b.isDirect then return a.isDirect end
        if a.isReady ~= b.isReady then return a.isReady end
        if a.id ~= b.id then return a.id < b.id end
        return (a.data.nodeKey or a.data.destination or "") < (b.data.nodeKey or b.data.destination or "")
    end)

    for i = 1, math_min(#candidates, MAX_ROWS) do
        results[i] = candidates[i]
    end
    return results
end

function WMI:ReleaseOverlays()
    for _, overlay in ipairs(self.overlayButtons) do
        if QR.SecureButtons then QR.SecureButtons:ReleaseButton(overlay) end
    end
    wipe(self.overlayButtons)
end

local function PositionButton(btn)
    if not btn or not WorldMapFrame then return end
    local canvas = WorldMapFrame.ScrollContainer or WorldMapFrame
    local nextY = -68
    if WorldMapFrame.overlayFrames then
        for _, ov in ipairs(WorldMapFrame.overlayFrames) do
            if ov ~= btn and ov.IsShown and ov:IsShown() and ov.GetPoint and ov.GetHeight then
                local pt, rel, _, x, y = ov:GetPoint(1)
                if pt == "TOPRIGHT" and (rel == canvas or rel == WorldMapFrame)
                    and type(x) == "number" and x > -48
                    and type(y) == "number" and y <= 0 and y >= -140 then
                    local h = ov:GetHeight() or 32
                    nextY = math_min(nextY, y - h - 2)
                end
            end
        end
    end
    btn:ClearAllPoints()
    btn:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", -4, nextY)
end

function WMI:CreateButton()
    if self.button then return self.button end
    if not WorldMapFrame then return nil end

    local L = QR.L or {}
    local btn = CreateFrame("Button", "QRWorldMapButton", WorldMapFrame)
    btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    local strata = (host.GetFrameStrata and host:GetFrameStrata()) or "HIGH"
    local baseLevel = (host.GetFrameLevel and host:GetFrameLevel()) or 10
    if not QR.IsPublicNumber(baseLevel) then baseLevel = 10 end
    btn:SetFrameStrata(strata)
    btn:SetFrameLevel(baseLevel + 10)
    PositionButton(btn)

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture(QR.LOGO_MINIMAP_PATH or "Interface\\Icons\\INV_Misc_Map02")
    QR.CropIcon(icon)
    btn.icon = icon

    local overlay = btn:CreateTexture(nil, "OVERLAY")
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetSize(54, 54)
    overlay:SetPoint("TOPLEFT", -1, 1)
    btn.overlay = overlay

    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", function(_, mouseButton)
        if QR.PlayUISound and SOUNDKIT then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        if mouseButton == "RightButton" then
            if QR.MainFrame then QR.MainFrame:Toggle("route", "map-button") end
        else
            WMI:ToggleFlyout()
        end
    end)
    btn:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
            GameTooltip:SetText(L["MAP_FLYOUT_TITLE"] or "QuickRoute — Map Teleports")
            GameTooltip:AddLine(L["MAP_BTN_LEFT_CLICK"] or "Left-click: Nearby teleports & zone route", 0.85, 0.85, 0.85)
            GameTooltip:AddLine(L["MAP_BTN_RIGHT_CLICK"] or "Right-click: Open QuickRoute", 0.70, 0.82, 0.90)
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)

    self.button = btn
    return btn
end

function WMI:CreateFlyout()
    if self.flyout then return self.flyout end
    local L = QR.L or {}
    local flyout
    if QR.Chrome and QR.Chrome.CreateBezelPopover then
        flyout = QR.Chrome.CreateBezelPopover({
            name = "QRWorldMapFlyout",
            width = FLYOUT_WIDTH,
            height = 240,
            frameStrata = "FULLSCREEN_DIALOG",
            unmanaged = true,
        })
    else
        local tmpl = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
        flyout = CreateFrame("Frame", "QRWorldMapFlyout", _G.UIParent, tmpl)
        flyout:SetSize(FLYOUT_WIDTH, 240)
        flyout:SetFrameStrata("FULLSCREEN_DIALOG")
    end

    local title = flyout:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetPoint("TOPRIGHT", -30, -10)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    flyout.title = title

    local closeBtn = CreateFrame("Button", nil, flyout, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", flyout, "TOPRIGHT", -2, -2)
    closeBtn:SetScript("OnClick", function() WMI:HideFlyout() end)

    local routeZoneBtn = QR.CreateModernButton(flyout, FLYOUT_WIDTH - 24, 24)
    routeZoneBtn:SetPoint("TOPLEFT", flyout, "TOPLEFT", 12, -32)
    routeZoneBtn:SetText(L["MAP_ROUTE_TO_ZONE"] or "Route to This Zone")
    routeZoneBtn:SetScript("OnClick", function()
        local mapID = WMI.currentMapID
        if mapID and QR.POIRouting then
            WMI:HideFlyout()
            QR.POIRouting:RouteToMapPosition(mapID, 0.5, 0.5)
        end
    end)
    flyout.routeZoneBtn = routeZoneBtn

    local emptyText = flyout:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emptyText:SetPoint("TOPLEFT", routeZoneBtn, "BOTTOMLEFT", 0, -10)
    emptyText:SetPoint("RIGHT", flyout, "RIGHT", -12, 0)
    emptyText:SetJustifyH("LEFT")
    emptyText:SetTextColor(0.65, 0.65, 0.65)
    emptyText:SetText(L["MAP_FLYOUT_NO_TELEPORTS"] or "No nearby teleports on this continent")
    emptyText:Hide()
    flyout.emptyText = emptyText

    self.rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, flyout)
        row:SetSize(FLYOUT_WIDTH - 24, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", routeZoneBtn, "BOTTOMLEFT", 0, -8 - (i - 1) * (ROW_HEIGHT + 2))
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon:SetPoint("LEFT", row, "LEFT", 0, 0)
        QR.CropIcon(icon)
        row.icon = icon

        local nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameFS:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        nameFS:SetPoint("RIGHT", row, "RIGHT", -68, 0)
        nameFS:SetJustifyH("LEFT")
        nameFS:SetWordWrap(false)
        row.nameText = nameFS

        local statusFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        statusFS:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        statusFS:SetJustifyH("RIGHT")
        row.statusText = statusFS

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.8, 0.65, 0.2, 0.14)

        row:Hide()
        self.rows[i] = row
    end

    local atlasBtn = QR.CreateModernButton(flyout, FLYOUT_WIDTH - 24, 22)
    atlasBtn:SetPoint("BOTTOMLEFT", flyout, "BOTTOMLEFT", 12, 10)
    atlasBtn:SetText(L["OPEN_ATLAS"] or "Open Teleport Atlas")
    atlasBtn:SetScript("OnClick", function()
        WMI:HideFlyout()
        if QR.TeleportPanel then QR.TeleportPanel:Show("map-flyout") end
    end)
    flyout.atlasBtn = atlasBtn

    flyout:HookScript("OnHide", function() WMI:ReleaseOverlays() end)
    flyout:Hide()
    self.flyout = flyout
    return flyout
end

function WMI:UpdateForMap(mapID)
    mapID = mapID or (WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID())
    if not QR.IsPublicPositiveInt(mapID) then return end
    self.currentMapID = mapID
    if not (self.flyout and self.flyout:IsShown()) then return end

    self:ReleaseOverlays()
    local L = QR.L or {}
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    self.flyout.title:SetText((info and info.name) or string_format(L["UNKNOWN"] .. " (%d)", mapID))

    local matches = self:FindTeleportsForMap(mapID)
    for i = 1, MAX_ROWS do
        local row = self.rows[i]
        local entry = matches[i]
        if entry then
            row.icon:SetTexture(GetIconTexture(entry.id, entry.sourceType))
            QR.CropIcon(row.icon)
            row.nameText:SetText(GetLocalizedName(entry.id, entry.sourceType, entry.data.name))
            if entry.isReady then
                row.statusText:SetText("|cFF44FF66" .. (L["STATUS_READY"] or "Ready") .. "|r")
            elseif entry.cooldownRemaining and QR.CooldownTracker then
                row.statusText:SetText("|cFFFF8844" .. QR.CooldownTracker:FormatTime(entry.cooldownRemaining) .. "|r")
            else
                row.statusText:SetText("|cFF888888" .. (L["STATUS_ON_CD"] or "CD") .. "|r")
            end
            row:Show()
            if not InCombatLockdown() and QR.SecureButtons then
                local secure = QR.SecureButtons:GetButton()
                if secure and QR.SecureButtons:ConfigureButton(secure, entry.id, entry.sourceType, entry.data) then
                    secure:SetSize(FLYOUT_WIDTH - 24, ROW_HEIGHT)
                    QR.SecureButtons:AttachOverlay(secure, row, nil, 0, true)
                    secure:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
                    secure:SetAlpha(1)
                    secure:SetScript("OnEnter", function(secBtn)
                        if GameTooltip then
                            GameTooltip:SetOwner(secBtn, "ANCHOR_RIGHT")
                            if secBtn.sourceType == "spell" then
                                GameTooltip:SetSpellByID(secBtn.teleportID)
                            else
                                GameTooltip:SetItemByID(secBtn.teleportID)
                            end
                            if _G.ShoppingTooltip1 and _G.ShoppingTooltip1.Hide then _G.ShoppingTooltip1:Hide() end
                            if _G.ShoppingTooltip2 and _G.ShoppingTooltip2.Hide then _G.ShoppingTooltip2:Hide() end
                            if QR.AddEquippableTooltipHint then
                                QR.AddEquippableTooltipHint(GameTooltip, secBtn.teleportID)
                            end
                            GameTooltip:Show()
                        end
                    end)
                    secure:SetScript("OnLeave", GameTooltip_Hide)
                    secure:Show()
                    table_insert(self.overlayButtons, secure)
                elseif secure then
                    QR.SecureButtons:ReleaseButton(secure)
                end
            end
        else
            row:Hide()
        end
    end

    self.flyout.emptyText:SetShown(#matches == 0)
    local rowsHeight = (#matches > 0) and (#matches * (ROW_HEIGHT + 2)) or 26
    self.flyout:SetHeight(math_max(120, 68 + rowsHeight + 36))
    if QR.SecureButtons and QR.SecureButtons.SyncOverlaysNow then
        QR.SecureButtons:SyncOverlaysNow()
    end
end

function WMI:ShowFlyout()
    if InCombatLockdown() then
        QR:Print((QR.L and QR.L["CANNOT_USE_IN_COMBAT"]) or "Cannot use during combat")
        return
    end
    if QR.db and QR.db.showMapButton == false then return end
    local btn = self:CreateButton()
    local flyout = self:CreateFlyout()
    flyout:ClearAllPoints()
    if btn then
        flyout:SetPoint("TOPRIGHT", btn, "TOPLEFT", -6, 0)
    else
        flyout:SetPoint("CENTER")
    end
    flyout:Show()
    self:UpdateForMap(WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID())
end

function WMI:HideFlyout()
    self:ReleaseOverlays()
    if self.flyout then self.flyout:Hide() end
end

function WMI:ToggleFlyout()
    if self.flyout and self.flyout:IsShown() then
        self:HideFlyout()
    else
        self:ShowFlyout()
    end
end

function WMI:RefreshVisibility()
    local enabled = not (QR.db and QR.db.showMapButton == false)
    if self.button then
        PositionButton(self.button)
        self.button:SetShown(enabled)
    end
    if not enabled then
        self:HideFlyout()
    end
end

function WMI:Initialize()
    if self.initialized then return end
    self.initialized = true

    if WorldMapFrame then
        self:CreateButton()
        self:RefreshVisibility()
        if WorldMapFrame.HookScript then
            WorldMapFrame:HookScript("OnShow", function()
                WMI:RefreshVisibility()
                WMI:UpdateForMap()
            end)
            WorldMapFrame:HookScript("OnHide", function()
                WMI:HideFlyout()
            end)
        end
        if type(hooksecurefunc) == "function" and WorldMapFrame.SetMapID then
            hooksecurefunc(WorldMapFrame, "SetMapID", function(_, mapID)
                WMI:UpdateForMap(mapID)
            end)
        end
    end

    QR:RegisterCombatCallback(function()
        WMI:HideFlyout()
    end, nil)

    QR:Debug("WorldMapIntegration initialized")
end
