-- SettingsHeader.lua
-- Clean, unobtrusive header inside Blizzard's Settings Panel for QuickRoute.
local ADDON_NAME, QR = ...
local CreateFrame = CreateFrame
local string_format = string.format
local pairs, ipairs, pcall, type, unpack = pairs, ipairs, pcall, type, unpack

QR.SettingsHeader = { registrations = setmetatable({}, { __mode = "k" }) }
local SettingsHeader = QR.SettingsHeader
local HEADER_HEIGHT = 96
local GUTTER = 160
local DIVIDER_ATLAS = "Options_HorizontalDivider"

function SettingsHeader:GetStatusData()
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata
    local version = QR.version or (meta and meta(ADDON_NAME, "Version")) or "dev"
    local author = (meta and meta(ADDON_NAME, "Author")) or "Sebastian Mendel"
    local tomtomFound = QR.WaypointIntegration and QR.WaypointIntegration:HasTomTom() or false
    return {
        version = version,
        author = author,
        tomtomFound = tomtomFound,
        tomtomVersion = tomtomFound and meta and meta("TomTom", "Version") or nil,
        teleportCount = QR.PlayerInventory and QR.PlayerInventory:GetTeleportCount() or 0,
    }
end

function SettingsHeader:FormatTomTom(data)
    local L = QR.L
    if data.tomtomFound then
        if data.tomtomVersion and data.tomtomVersion ~= "" then
            local ver = data.tomtomVersion:gsub("^[vV]", "")
            return string_format(L["SETTINGS_TOMTOM_FOUND_VERSION"], ver)
        end
        return L["SETTINGS_TOMTOM_FOUND"]
    end
    return nil
end

local function CreateHeaderText(parent, template, y, height)
    local text = parent:CreateFontString(nil, "OVERLAY", template)
    text:SetPoint("TOPLEFT", parent, "TOPLEFT", 86, y)
    text:SetPoint("RIGHT", parent, "RIGHT", -GUTTER, 0)
    text:SetHeight(height)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    text:SetWordWrap(false)
    return text
end

QuickRouteSettingsHeaderMixin = {}

function QuickRouteSettingsHeaderMixin:OnLoad()
    if self.Logo then return end
    self:SetHeight(HEADER_HEIGHT)

    local logo = self:CreateTexture(nil, "ARTWORK")
    logo:SetSize(64, 64)
    logo:SetPoint("TOPLEFT", self, "TOPLEFT", 12, -16)
    logo:SetTexture(QR.LOGO_PATH or "Interface\\Icons\\INV_Misc_Map02")
    if logo.SetTexCoord then
        logo:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    self.Logo = logo

    self.Title = CreateHeaderText(self, "GameFontNormalHuge", -10, 26)
    self.Title:SetText(QR.L["ADDON_TITLE"])
    self.MetaLine = CreateHeaderText(self, "GameFontHighlightSmall", -38, 16)
    self.Subtitle = CreateHeaderText(self, "GameFontHighlightSmall", -55, 16)
    self.Subtitle:SetText(QR.L["SETTINGS_HEADER_SUBTITLE"])
    self.StatusText = CreateHeaderText(self, "GameFontNormalSmall", -74, 16)

    -- Official Blizzard button positioned neatly in the right gutter below Defaults
    local btn = CreateFrame("Button", nil, self, "UIPanelButtonTemplate")
    btn:SetText(QR.L["OPEN_WAYFINDER"] or "Open Wayfinder")
    local btnW = 128
    if btn.GetFontString and btn:GetFontString() and btn:GetFontString().GetStringWidth then
        btnW = math.max(128, (btn:GetFontString():GetStringWidth() or 0) + 24)
    end
    btn:SetSize(btnW, 22)
    btn:SetPoint("TOPRIGHT", self, "TOPRIGHT", -36, -50)
    btn:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        end
        if _G.HideUIPanel and _G.SettingsPanel then
            pcall(_G.HideUIPanel, _G.SettingsPanel)
        elseif _G.SettingsPanel and _G.SettingsPanel.Hide then
            pcall(_G.SettingsPanel.Hide, _G.SettingsPanel)
        end
        if QR.DestinationSearch and QR.DestinationSearch.Show then
            QR.DestinationSearch:Show()
        elseif QR.UI and QR.UI.Show then
            QR.UI:Show("settings-header")
        end
    end)
    btn:SetScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetText(QR.L["OPEN_WAYFINDER"] or "Open Wayfinder")
        GameTooltip:AddLine(QR.L["SETTINGS_OPEN_WAYFINDER_TT"] or "Search any destination, dungeon, or service (/qr to)", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    self.RouteButton = btn
end

function QuickRouteSettingsHeaderMixin:Refresh()
    local data, L = SettingsHeader:GetStatusData(), QR.L
    self.MetaLine:SetText(string_format("%s %s  |  %s", L["SETTINGS_VERSION"], data.version, data.author))
    local ttStatus = SettingsHeader:FormatTomTom(data)
    if ttStatus then
        self.StatusText:SetText(string_format("%s: %d  |  %s %s",
            L["SETTINGS_TELEPORTS_FOUND"], data.teleportCount, L["SETTINGS_TOMTOM"], ttStatus))
    else
        self.StatusText:SetText(string_format("%s: %d", L["SETTINGS_TELEPORTS_FOUND"], data.teleportCount))
    end
end

function QuickRouteSettingsHeaderMixin:Init()
    self:Refresh()
end

local function NativeHeader(panel)
    local list
    if type(panel.GetSettingsList) == "function" then
        local ok, result = pcall(panel.GetSettingsList, panel)
        if ok then list = result end
    elseif panel.Container then
        list = panel.Container.SettingsList
    end
    return list and list.Header
end

local function Divider(header)
    if not header.GetRegions then return end
    for _, region in ipairs({ header:GetRegions() }) do
        if region.GetAtlas and region:GetAtlas() == DIVIDER_ATLAS
            and region.GetNumPoints and region.GetPoint then
            return region
        end
    end
end

function SettingsHeader:Restore(panel)
    local registration = self.registrations[panel]
    local state = registration and registration.state
    if not state then return end
    registration.frame:Hide()
    state.header:SetHeight(state.height)
    state.title:SetShown(state.titleShown)
    state.divider:ClearAllPoints()
    for _, point in ipairs(state.points) do state.divider:SetPoint(unpack(point, 1, 5)) end
    registration.state = nil
end

local function Searching(panel)
    if panel.SearchBox and panel.SearchBox.GetText then
        local text = panel.SearchBox:GetText()
        return type(text) == "string" and text ~= ""
    end
    return type(panel.searchText) == "string" and panel.searchText ~= ""
end

function SettingsHeader:Update(panel, category)
    local registration = self.registrations[panel]
    if not registration then return end
    if not category and panel.GetCurrentCategory then category = panel:GetCurrentCategory() end
    if category ~= registration.category or Searching(panel) or not panel:IsShown() then
        self:Restore(panel)
        return
    end
    local header = NativeHeader(panel)
    if registration.state and registration.state.header ~= header then
        self:Restore(panel)
        registration.frame = nil
    end
    if not header or not header.Title or not header.GetHeight then return end
    local divider = Divider(header)
    if not divider then self:Restore(panel); return end
    if not registration.frame then
        local frame
        local ok = pcall(function()
            frame = CreateFrame("Frame", nil, header)
            frame:Hide()
            frame:SetFrameLevel(header:GetFrameLevel())
            for key, method in pairs(QuickRouteSettingsHeaderMixin) do frame[key] = method end
            frame:OnLoad()
            frame:SetPoint("TOPLEFT", header, "TOPLEFT", 0, 0)
            frame:SetPoint("TOPRIGHT", header, "TOPRIGHT", 0, 0)
        end)
        if not ok then if frame then frame:Hide() end; return end
        registration.frame = frame
    end
    if not registration.state then
        local points = {}
        for index = 1, divider:GetNumPoints() do points[index] = { divider:GetPoint(index) } end
        registration.state = {
            header = header, height = header:GetHeight(), title = header.Title,
            titleShown = header.Title:IsShown(), divider = divider, points = points,
        }
    end
    registration.frame:Refresh()
    header:SetHeight(HEADER_HEIGHT)
    header.Title:Hide()
    divider:ClearAllPoints()
    divider:SetPoint("BOTTOM", header, "BOTTOM", 0, 0)
    registration.frame:Show()
end

--- Add post-hooks to one native panel. No Blizzard method is replaced.
function SettingsHeader:Install(panel, category)
    if not panel or not category or type(hooksecurefunc) ~= "function"
        or type(panel.DisplayCategory) ~= "function" or type(panel.OnSearchTextChanged) ~= "function"
        or type(panel.HookScript) ~= "function" or type(panel.IsShown) ~= "function" then return false end
    local registration = self.registrations[panel]
    if registration then
        self:Restore(panel)
        registration.category = category
    else
        registration = { category = category }
        self.registrations[panel] = registration
        hooksecurefunc(panel, "DisplayCategory", function(owner, displayed) SettingsHeader:Update(owner, displayed) end)
        hooksecurefunc(panel, "OnSearchTextChanged", function(owner) SettingsHeader:Update(owner) end)
        panel:HookScript("OnShow", function(owner) SettingsHeader:Update(owner) end)
        panel:HookScript("OnHide", function(owner) SettingsHeader:Restore(owner) end)
    end
    self:Update(panel)
    return true
end
