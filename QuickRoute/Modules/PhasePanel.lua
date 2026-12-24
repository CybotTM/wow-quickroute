-- PhasePanel.lua
-- Explicit phase assumptions when retail cannot report a remote zone's state.
local ADDON_NAME, QR = ...
local ipairs, format = ipairs, string.format
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown

QR.PhasePanel = { rows = {} }
local Panel = QR.PhasePanel

local INK_PRIMARY = "|cFF1F1912"
local INK_SUB = "|cFF5C4D3B"

local function StyleStateButton(btn, isActive)
    if not btn then return end
    btn._qrActive = isActive and true or false
    if btn.SetAlpha then btn:SetAlpha(1.0) end
    if btn._activeBorder then btn._activeBorder:Hide() end
    local function applyColors(self)
        local active = self._qrActive
        if self.SetBackdropColor then
            if active then
                self:SetBackdropColor(0.30, 0.22, 0.08, 0.98)
                self:SetBackdropBorderColor(0.95, 0.78, 0.28, 1.0)
            else
                self:SetBackdropColor(0.14, 0.13, 0.12, 0.94)
                self:SetBackdropBorderColor(0.45, 0.40, 0.32, 0.95)
            end
        end
        local fs = self.GetFontString and self:GetFontString()
        if fs and fs.SetTextColor then
            if active then
                fs:SetTextColor(1.0, 0.92, 0.55, 1.0)
            else
                fs:SetTextColor(0.90, 0.87, 0.80, 1.0)
            end
        end
    end
    applyColors(btn)
    if not btn._qrStateStyled and btn.HookScript then
        btn._qrStateStyled = true
        btn:HookScript("OnLeave", applyColors)
    end
end

function Panel:Refresh()
    if not self.frame or not QR.TravelRequirements then return end
    for i, zone in ipairs(QR.TravelRequirements:GetPhaseOptions()) do
        local row = self.rows[i]
        if row then
            local phaseName = QR.L["PHASE_UNKNOWN"]
            for j, phase in ipairs(zone.phases) do
                if zone.currentArtID == phase.artID then
                    phaseName = QR.L[j == 1 and "PHASE_PAST" or "PHASE_PRESENT"]
                end
            end
            local source = zone.source == "assumed" and QR.L["PHASE_ASSUMED"] or QR.L["PHASE_DETECTED"]
            row.label:SetText(INK_PRIMARY .. zone.name .. "|r" .. INK_SUB .. "  ·  "
                .. (zone.known and format(source, phaseName) or phaseName) .. "|r")
            row.auto:SetText(QR.L["PHASE_AUTO"])
            StyleStateButton(row.auto, zone.source ~= "assumed")
            for j, btn in ipairs(row.phaseBtns or {}) do
                local phase = zone.phases[j]
                StyleStateButton(btn, zone.source == "assumed" and phase and zone.currentArtID == phase.artID)
            end
        end
    end
end

function Panel:Show()
    if InCombatLockdown() then QR:Print(QR.L["CANNOT_USE_IN_COMBAT"]); return end
    if not QR.TravelRequirements then return end
    if not self.frame then
        local L = QR.L
        local zones = QR.TravelRequirements:GetPhaseOptions()
        local frameW = 420
        local frameH = 128 + #zones * 76
        local frame
        if QR.Chrome and QR.Chrome.CreateParchmentDrawer then
            frame = QR.Chrome.CreateParchmentDrawer({
                name = "QuickRoutePhaseFrame",
                title = L["PHASE_TITLE"],
                width = frameW,
                height = frameH,
                saveKey = "phasePanel",
                frameStrata = "HIGH",
            })
        else
            frame = QR.CreateStandardWindow({ name = "QuickRoutePhaseFrame", title = L["PHASE_TITLE"], width = frameW, height = frameH })
        end
        self.frame = frame
        local host = frame.Content or frame

        local hint = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", 6, -4)
        hint:SetWidth(frameW - 44)
        hint:SetJustifyH("LEFT")
        hint:SetWordWrap(true)
        hint:SetTextColor(0.12, 0.10, 0.07, 1)
        hint:SetText(INK_PRIMARY .. L["PHASE_HINT"] .. "|r")
        local hintH = math.max(36, (hint.GetStringHeight and hint:GetStringHeight() or 0) + 6)
        hint:SetHeight(hintH)

        local contentStartY = -hintH - 14
        frame:SetHeight(math.max(frameH, hintH + 84 + #zones * 76))

        for i, zone in ipairs(zones) do
            local row = { phaseBtns = {} }
            self.rows[i] = row
            local rowY = contentStartY - (i - 1) * 76
            row.label = host:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.label:SetPoint("TOPLEFT", 6, rowY)
            row.label:SetWidth(frameW - 44)
            row.label:SetJustifyH("LEFT")

            local labels = {
                L["PHASE_AUTO"],
                L["PHASE_PAST"],
                L["PHASE_PRESENT"],
                L["PHASE_ROUTE_ZIDORMI"] or "Zidormi",
            }
            local availW = frameW - 44
            local gap = 6
            local natW = {}
            local sumNat = 0
            local probe = host:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            for k, lbl in ipairs(labels) do
                probe:SetText(lbl)
                local w = math.max(66, (probe.GetStringWidth and probe:GetStringWidth() or 60) + 18)
                natW[k] = w
                sumNat = sumNat + w
            end
            probe:Hide()
            local scale = (availW - gap * 3) / math.max(1, sumNat)
            local xOff = 6
            local function button(text, idx, tooltipText, onClick)
                local w = math.floor(natW[idx] * scale + 0.5)
                local btn = QR.CreateModernButton(host, w, 22)
                btn:SetPoint("TOPLEFT", xOff, rowY - 22)
                xOff = xOff + w + gap
                btn:SetText(text)
                StyleStateButton(btn, false)
                btn:SetScript("OnClick", onClick)
                if tooltipText then
                    btn:SetScript("OnEnter", function(owner)
                        if GameTooltip then
                            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
                            GameTooltip:SetText(text, 1, 0.82, 0)
                            GameTooltip:AddLine(tooltipText, 0.85, 0.85, 0.85, true)
                            GameTooltip:Show()
                        end
                    end)
                    btn:SetScript("OnLeave", GameTooltip_Hide)
                end
                return btn
            end

            row.auto = button(labels[1], 1, L["PHASE_AUTO_TT"] or "Detect timeline automatically", function()
                if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
                if InCombatLockdown() then QR:Print(L["CANNOT_USE_IN_COMBAT"]); return end
                QR.TravelRequirements:SetPhaseOverride(zone.mapID, nil)
                self:Refresh()
            end)
            for j, phase in ipairs(zone.phases) do
                local lblIdx = j == 1 and 2 or 3
                local tt = L["PHASE_OVERRIDE_TT"] or "Assume this timeline for route planning (does not change in-game phase)"
                row.phaseBtns[j] = button(labels[lblIdx], lblIdx, tt, function()
                    if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
                    if InCombatLockdown() then QR:Print(L["CANNOT_USE_IN_COMBAT"]); return end
                    QR.TravelRequirements:SetPhaseOverride(zone.mapID, phase.artID)
                    self:Refresh()
                end)
            end
            -- "Route to Zidormi" button for immediate timeline navigation
            local zidBtn = button(labels[4], 4, L["PHASE_ZIDORMI_TT"] or "Calculate route to Zidormi to switch timeline", function()
                if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
                if InCombatLockdown() then QR:Print(L["CANNOT_USE_IN_COMBAT"]); return end
                local activeArt = QR.TravelRequirements:GetActivePhase(zone.mapID)
                local targetPhase = zone.phases and zone.phases[1]
                for _, phase in ipairs(zone.phases or {}) do
                    if phase.artID == activeArt then
                        targetPhase = phase
                        break
                    end
                end
                local targetMap = (targetPhase and targetPhase.mapID) or zone.mapID
                local zx = (targetPhase and targetPhase.x) or 0.5
                local zy = (targetPhase and targetPhase.y) or 0.5
                if QR.POIRouting then
                    QR.POIRouting:RouteToMapPosition(targetMap, zx, zy, nil, nil, labels[4])
                end
            end)
            row.zidormiButton = zidBtn
        end

        frame:HookScript("OnShow", function() self:Refresh() end)
        local evt = CreateFrame("Frame", nil, frame)
        evt:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        evt:SetScript("OnEvent", function()
            if frame:IsShown() then self:Refresh() end
        end)
    end
    QR.FitWindowScale(self.frame, QR.db and QR.db.windowScale or 1)
    self:Refresh()
    self.frame:Show()
end

function Panel:Initialize()
    -- Frame built lazily on first Show()
end
