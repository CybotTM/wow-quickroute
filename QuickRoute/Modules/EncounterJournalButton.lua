-- EncounterJournalButton.lua
-- Adds native "Route" + "Hero's Path Teleport" buttons inside the Encounter Journal.
local ADDON_NAME, QR = ...

local pairs, ipairs, type, tostring, pcall = pairs, ipairs, type, tostring, pcall
local InCombatLockdown = InCombatLockdown
local CreateFrame = CreateFrame
local PlaySound = PlaySound
local GameTooltip = _G.GameTooltip
local GameTooltip_Hide = _G.GameTooltip_Hide

-------------------------------------------------------------------------------
-- EncounterJournalButton Module
-------------------------------------------------------------------------------
QR.EncounterJournalButton = {
    button = nil,
    heroButton = nil,
    heroOverlay = nil,
    initialized = false,
    hookedEJ = false,
}

local EJB = QR.EncounterJournalButton

local function FindKnownHeroSpellForInstance(instanceID)
    if not instanceID or not QR.DungeonTeleportSpells then return nil end
    for spellID, data in pairs(QR.DungeonTeleportSpells) do
        if data.journalInstanceID == instanceID then
            local known = false
            if QR.PlayerInventory and QR.PlayerInventory.KnowsTeleportSpell then
                known = QR.PlayerInventory:KnowsTeleportSpell(spellID, data)
            elseif _G.C_SpellBook and _G.C_SpellBook.IsSpellKnown then
                known = _G.C_SpellBook.IsSpellKnown(spellID)
            elseif _G.IsSpellKnown then
                known = _G.IsSpellKnown(spellID)
            end
            if known then
                return spellID, data
            end
        end
    end
    return nil
end

function EJB:ReleaseHeroOverlay()
    if self.heroOverlay and QR.SecureButtons then
        QR.SecureButtons:ReleaseButton(self.heroOverlay)
    end
    self.heroOverlay = nil
end

function EJB:CreateButton()
    if self.button then return self.button end
    local L = QR.L or {}
    local parent = (_G.EncounterJournal and _G.EncounterJournal.encounter and _G.EncounterJournal.encounter.instance)
        or _G.EncounterJournal or _G.UIParent

    local btn = CreateFrame("Button", "QREncounterJournalRouteButton", parent, "UIPanelButtonTemplate")
    btn:SetText(L["DUNGEON_ROUTE_TO"] or "Route")
    local btnW = 136
    if btn.GetFontString and btn:GetFontString() and btn:GetFontString().GetStringWidth then
        btnW = math.max(136, (btn:GetFontString():GetStringWidth() or 0) + 24)
    end
    btn:SetSize(btnW, 22)
    btn:Hide()
    btn:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPEN) end
        EJB:RouteToCurrentInstance()
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["DUNGEON_ROUTE_TO"] or "Route to Entrance", 1, 1, 1, 1, true)
        GameTooltip:AddLine(L["EJ_ROUTE_BUTTON_TT"] or "Calculate shortest route to this instance entrance", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)

    local heroBtn = CreateFrame("Button", "QREncounterJournalHeroButton", parent, "UIPanelButtonTemplate")
    heroBtn:SetText(L["EJ_HERO_TELEPORT"] or "Teleport")
    local heroW = 116
    if heroBtn.GetFontString and heroBtn:GetFontString() and heroBtn:GetFontString().GetStringWidth then
        heroW = math.max(116, (heroBtn:GetFontString():GetStringWidth() or 0) + 24)
    end
    heroBtn:SetSize(heroW, 22)
    heroBtn:Hide()
    heroBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.spellID and GameTooltip.SetSpellByID then
            GameTooltip:SetSpellByID(self.spellID)
        else
            GameTooltip:SetText(L["EJ_HERO_TELEPORT"] or "Dungeon Teleport")
        end
        GameTooltip:Show()
    end)
    heroBtn:SetScript("OnLeave", GameTooltip_Hide)

    self.button = btn
    self.heroButton = heroBtn
    return btn
end

function EJB:RouteToCurrentInstance()
    local ej = _G.EncounterJournal
    if not ej then return end
    local instanceID = ej.instanceID
    if not QR.IsPublicPositiveInt(instanceID) or not (QR.DungeonData and QR.DungeonData.GetInstance) then return end
    local inst = QR.DungeonData:GetInstance(instanceID)
    if not (inst and inst.zoneMapID and inst.x and inst.y) then return end
    if QR.POIRouting and QR.POIRouting.RouteToMapPosition then
        QR.POIRouting:RouteToMapPosition(inst.zoneMapID, inst.x, inst.y, nil, nil, inst.name)
    end
end

function EJB:UpdateButton()
    if not self.button then return end
    if InCombatLockdown and InCombatLockdown() then return end
    self:ReleaseHeroOverlay()
    if QR.db and QR.db.showEJButton == false then
        self.button:Hide()
        if self.heroButton then self.heroButton:Hide() end
        return
    end

    local ej = _G.EncounterJournal
    if not ej or not ej:IsShown() then
        self.button:Hide()
        if self.heroButton then self.heroButton:Hide() end
        return
    end

    local instanceID = ej.instanceID
    if not QR.IsPublicPositiveInt(instanceID) or (ej.encounterID and not (issecretvalue and issecretvalue(ej.encounterID))) then
        self.button:Hide()
        if self.heroButton then self.heroButton:Hide() end
        return
    end

    local anchorHost = (ej.encounter and ej.encounter.instance) or ej
    local inst = QR.DungeonData and QR.DungeonData.GetInstance and QR.DungeonData:GetInstance(instanceID)
    if inst and inst.zoneMapID and inst.x and inst.y then
        if self.button.SetParent then pcall(self.button.SetParent, self.button, anchorHost) end
        self.button:ClearAllPoints()
        self.button:SetPoint("TOPRIGHT", anchorHost, "TOPRIGHT", -16, -8)
        self.button:Show()

        -- Also show Hero's Path direct teleport if player unlocked it
        local spellID, spellData = FindKnownHeroSpellForInstance(instanceID)
        if spellID and self.heroButton and QR.SecureButtons then
            if self.heroButton.SetParent then pcall(self.heroButton.SetParent, self.heroButton, anchorHost) end
            self.heroButton:ClearAllPoints()
            self.heroButton:SetPoint("RIGHT", self.button, "LEFT", -6, 0)
            self.heroButton.spellID = spellID
            local secure = QR.SecureButtons:GetButton()
            if secure and QR.SecureButtons:ConfigureButton(secure, spellID, "spell", spellData) then
                self.heroButton:Show()
                secure:SetSize(self.heroButton:GetWidth(), self.heroButton:GetHeight())
                QR.SecureButtons:AttachOverlay(secure, self.heroButton, nil, 0, true)
                secure:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
                secure:SetAlpha(1)
                local onEnter = self.heroButton.GetScript and self.heroButton:GetScript("OnEnter")
                local onLeave = self.heroButton.GetScript and self.heroButton:GetScript("OnLeave")
                if onEnter then secure:SetScript("OnEnter", function() onEnter(self.heroButton) end) end
                if onLeave then secure:SetScript("OnLeave", onLeave) end
                secure:Show()
                if QR.SecureButtons.SyncOverlaysNow then QR.SecureButtons:SyncOverlaysNow() end
                self.heroOverlay = secure
            elseif secure then
                QR.SecureButtons:ReleaseButton(secure)
                self.heroButton:Hide()
            end
        elseif self.heroButton then
            self.heroButton:Hide()
        end
        return
    end

    self.button:Hide()
    if self.heroButton then self.heroButton:Hide() end
end

function EJB:HookEncounterJournal()
    if self.hookedEJ then return end
    local ej = _G.EncounterJournal
    if not ej then return end

    hooksecurefunc(ej, "Show", function() EJB:UpdateButton() end)
    hooksecurefunc(ej, "Hide", function()
        EJB:ReleaseHeroOverlay()
        if EJB.button then EJB.button:Hide() end
        if EJB.heroButton then EJB.heroButton:Hide() end
    end)
    if ej.HookScript then
        pcall(ej.HookScript, ej, "OnShow", function() EJB:UpdateButton() end)
        pcall(ej.HookScript, ej, "OnHide", function()
            EJB:ReleaseHeroOverlay()
            if EJB.button then EJB.button:Hide() end
            if EJB.heroButton then EJB.heroButton:Hide() end
            if GameTooltip_Hide then GameTooltip_Hide() end
        end)
    end
    if _G.EncounterJournal_DisplayInstance then
        hooksecurefunc("EncounterJournal_DisplayInstance", function() EJB:UpdateButton() end)
    end
    if _G.EncounterJournal_DisplayEncounter then
        hooksecurefunc("EncounterJournal_DisplayEncounter", function() EJB:UpdateButton() end)
    end

    self.hookedEJ = true
    QR:Debug("EncounterJournalButton: hooked EJ")
end

function EJB:Initialize()
    if self.initialized then return end
    self.initialized = true

    self:CreateButton()
    if QR.RegisterCombatCallback then
        QR:RegisterCombatCallback(function()
            EJB:ReleaseHeroOverlay()
        end, function()
            EJB:UpdateButton()
        end)
    end

    if _G.EncounterJournal then
        self:HookEncounterJournal()
    else
        local eventFrame = CreateFrame("Frame")
        eventFrame:RegisterEvent("ADDON_LOADED")
        eventFrame:SetScript("OnEvent", function(frame, _, addonName)
            if addonName == "Blizzard_EncounterJournal" then
                frame:UnregisterEvent("ADDON_LOADED")
                EJB:HookEncounterJournal()
            end
        end)
    end

    QR:Debug("EncounterJournalButton initialized")
end
