-- CurrencyPopupButton.lua
-- Adds a "QuickRoute to vendor" button to the options popup of Blizzard's
-- currency window (TokenFramePopup, opened by a click on a currency row).
--
-- The button is shown only when a vendor that accepts the currency is known
-- (an observed merchant or the destination catalogue). A currency without one
-- is filed in the travel observations (DataCollection list missingVendors), so
-- the gap can be curated later.
-- When no vendor takes it but this character saw a merchant selling it, the
-- button reads "QuickRoute to seller" and routes to that merchant instead.
local ADDON_NAME, QR = ...

local CreateFrame = CreateFrame
local pcall, type, tostring = pcall, type, tostring
local InCombatLockdown = InCombatLockdown

QR.CurrencyPopupButton = {
    button = nil,
    initialized = false,
    hooked = false,
    currencyID = nil,
    kind = nil,       -- nil: a vendor accepts it; "seller": a merchant sells it
}

local CPB = QR.CurrencyPopupButton

-- Height the popup grows by while the button is shown.
CPB.EXTRA_HEIGHT = 28
-- Height the popup grows by while the Delve note is shown.
CPB.NOTE_HEIGHT = 44
local BUTTON_WIDTH, BUTTON_HEIGHT = 150, 22

-- Currencies whose only vendor appears inside a Delve, so there is no fixed
-- place to route to. 3356 Untainted Mana-Crystals: Zah'ran <Delve Equipment>
-- is "found where the treasure spawned after completing delves", from tier 6
-- (Warcraft Wiki, Zah'ran, read 2026-12-02); the currency's tooltip in the
-- 12.1.7 client names Zah'ran. A vendor seen taking it still wins.
CPB.DELVE_CURRENCIES = { [3356] = true }
-- Summon Delve-O-Bot 7001 (SpellName, build 12.1.7.71240). Its dialog took
-- the owner from Silvermoon City into another zone twice on 2026-11-27.
CPB.DELVE_BOT_SPELL = 467465

local function HasLocations(method, currencyID)
    local SR = QR.ServiceRouter
    if not (SR and SR[method]) then return false end
    local ok, locations = pcall(SR[method], SR, currencyID)
    return ok and type(locations) == "table" and #locations > 0
end

-- Label and tooltip keys per kind: nil (a vendor takes it), "seller" (a
-- merchant sells it), "abundance" (the active place of abundance takes it).
local LABELS = {
    vendor = { "CURRENCY_POPUP_ROUTE", "CURRENCY_POPUP_ROUTE_TT" },
    seller = { "CURRENCY_POPUP_SELLER", "CURRENCY_POPUP_SELLER_TT" },
    abundance = { "CURRENCY_POPUP_ABUNDANCE", "CURRENCY_POPUP_ABUNDANCE_TT" },
    delve = { "CURRENCY_POPUP_DELVEBOT", "CURRENCY_POPUP_DELVEBOT_TT" },
}

--- True when this character can summon the Delve-O-Bot.
local function CanSummonBot(spellID)
    local isPlayerSpell = _G.IsPlayerSpell
    if isPlayerSpell and isPlayerSpell(spellID) then return true end
    if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellID) then return true end
    return IsSpellKnown ~= nil and IsSpellKnown(spellID) == true
end

--- The bot's name as the client gives it, else the English one.
local function BotLabel(spellID)
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(spellID)
    local name = info and info.name
    if type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then return name end
    return QR.L["CURRENCY_POPUP_DELVEBOT"]
end

function CPB:CreateButton(popup)
    if self.button then return self.button end
    local L = QR.L
    local btn = QR.CreateModernButton(popup, BUTTON_WIDTH, BUTTON_HEIGHT)
    btn:Hide()
    btn:SetScript("OnClick", function()
        local currencyID = CPB.currencyID
        if CPB.kind == "delve" then
            return -- the bot's secure button above this one takes the click
        elseif CPB.kind == "abundance" and QR.Abundance then
            QR.Abundance:Route()
        elseif currencyID and QR.ServiceRouter then
            QR.ServiceRouter:RouteToCurrency(currencyID, CPB.kind)
        end
    end)
    btn:SetScript("OnEnter", function(self)
        local keys = LABELS[CPB.kind or "vendor"]
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L[keys[1]], 1, 1, 1, 1, true)
        GameTooltip:AddLine(L[keys[2]], 0.7, 0.7, 0.7, true)
        QR.AddTooltipBranding(GameTooltip)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip_Hide() end)
    QR.AddMicroIcon(btn, 16)
    self.button = btn
    return btn
end

--- The note that Zah'ran is found only in Delves.
function CPB:GetNote(popup)
    if self.note then return self.note end
    local note = popup:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetWidth(BUTTON_WIDTH + 30)
    note:SetJustifyH("LEFT")
    note:SetText(QR.L["CURRENCY_POPUP_DELVE_NOTE"])
    note:Hide()
    self.note = note
    return note
end

--- The secure button that casts the bot. It lies over CPB.button, which
-- shows its label, because a click that casts a spell needs a secure frame.
function CPB:GetBotButton()
    if self.botButton then return self.botButton end
    local btn = CreateFrame("Button", "QuickRouteDelveBotButton", UIParent, "SecureActionButtonTemplate")
    btn:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
    btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:Hide()
    -- In a fight nothing can move or hide it, and the popup under it can
    -- close or switch currency. Blizzard's secure driver hides it there, as
    -- SecureButtons:ConfigureButton does for pool buttons. With no "show"
    -- clause the driver never shows it; after the fight the overlay manager
    -- shows it again only while it is attached to a visible popup button.
    if RegisterStateDriver then RegisterStateDriver(btn, "visibility", "[combat] hide") end
    btn:SetScript("OnEnter", function(frame)
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        GameTooltip:SetText(BotLabel(CPB.DELVE_BOT_SPELL), 1, 1, 1, 1, true)
        GameTooltip:AddLine(QR.L["CURRENCY_POPUP_DELVEBOT_TT"], 0.7, 0.7, 0.7, true)
        QR.AddTooltipBranding(GameTooltip)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip_Hide() end)
    self.botButton = btn
    return btn
end

--- Take the bot's secure button off CPB.button. Out of combat only: in
-- combat a secure frame can be neither hidden nor moved.
function CPB:DetachBot()
    if self.botButton and QR.SecureButtons and QR.SecureButtons.DetachOverlay then
        QR.SecureButtons:DetachOverlay(self.botButton)
    end
end

--- Runs after TokenFrame:UpdatePopup(entry), which has just sized the popup
-- for the currency of that row.
function CPB:Update(entry)
    local popup = _G.TokenFramePopup
    if not popup then return end
    local data = type(entry) == "table" and entry.elementData or nil
    local currencyID = type(data) == "table" and data.currencyID or nil
    if issecretvalue and issecretvalue(currencyID) then currencyID = nil end
    if self.note then self.note:Hide() end
    if not InCombatLockdown() then self:DetachBot() end
    if type(currencyID) ~= "number" or currencyID <= 0 then
        self.currencyID = nil
        if self.button then self.button:Hide() end
        return
    end
    self.currencyID = currencyID
    local kind, detail = nil, nil
    local abundance = QR.Abundance
    if abundance and currencyID == abundance.SHARD_CURRENCY_ID then
        -- A Shard of Dundun is spent at the active place of abundance. When
        -- that is not known for certain, the returned events are filed.
        local ok, active, returned = pcall(abundance.GetActive, abundance)
        if ok and active then
            kind = "abundance"
        else
            detail = "abundance:" .. tostring(ok and returned or "error")
        end
    end
    if not kind and self.DELVE_CURRENCIES[currencyID] and not HasLocations("GetCurrencyLocations", currencyID) then
        return self:ShowDelve(popup)
    end
    if not kind and not HasLocations("GetCurrencyLocations", currencyID) then
        -- No known place to spend it: filed for curation, and the merchant
        -- seen selling it, if any, is offered in place of a vendor.
        if QR.DataCollection then
            pcall(QR.DataCollection.RecordMissingVendor, QR.DataCollection, currencyID, "popup", detail)
        end
        if not HasLocations("GetCurrencySellers", currencyID) then
            self.kind = nil
            if self.button then self.button:Hide() end
            return
        end
        kind = "seller"
    end
    self.kind = kind
    local btn = self:CreateButton(popup)
    btn:SetText(QR.L[LABELS[kind or "vendor"][1]])
    btn:ClearAllPoints()
    local transfer = popup.CurrencyTransferToggleButton
    if transfer and transfer:IsShown() then
        -- Between the checkboxes and the transfer button, which is anchored
        -- to the bottom of the popup and moves down as the popup grows.
        btn:SetPoint("BOTTOMLEFT", transfer, "TOPLEFT", 0, 4)
    else
        btn:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 23, 20)
    end
    -- UpdatePopup sets the height afresh on every call, so this never adds up.
    popup:SetHeight(popup:GetHeight() + self.EXTRA_HEIGHT)
    btn:Show()
end

--- A currency spent only in Delves: the note, and the bot's button when this
-- character can summon it and no fight is on.
function CPB:ShowDelve(popup)
    self.kind = "delve"
    local transfer = popup.CurrencyTransferToggleButton
    local below, belowPoint, x, y = popup, "BOTTOMLEFT", 23, 20
    if transfer and transfer:IsShown() then below, belowPoint, x, y = transfer, "TOPLEFT", 0, 4 end
    local spellID = self.DELVE_BOT_SPELL
    local bot = CanSummonBot(spellID) and not InCombatLockdown() and QR.SecureButtons
        and QR.SecureButtons:ConfigureForSpell(self:GetBotButton(), spellID)
    local note = self:GetNote(popup)
    note:ClearAllPoints()
    local grow = self.NOTE_HEIGHT
    if bot then
        local btn = self:CreateButton(popup)
        btn:SetText(BotLabel(spellID))
        btn:ClearAllPoints()
        btn:SetPoint("BOTTOMLEFT", below, belowPoint, x, y)
        btn:Show()
        QR.SecureButtons:AttachOverlay(self.botButton, btn, nil, 0, true)
        note:SetPoint("BOTTOMLEFT", btn, "TOPLEFT", 0, 4)
        grow = grow + self.EXTRA_HEIGHT
    else
        if self.button then self.button:Hide() end
        note:SetPoint("BOTTOMLEFT", below, belowPoint, x, y)
    end
    note:Show()
    -- UpdatePopup sets the height afresh on every call, so this never adds up.
    popup:SetHeight(popup:GetHeight() + grow)
end

function CPB:Hook()
    if self.hooked then return true end
    local tokenFrame = _G.TokenFrame
    if not (tokenFrame and _G.TokenFramePopup and type(tokenFrame.UpdatePopup) == "function") then
        return false
    end
    hooksecurefunc(tokenFrame, "UpdatePopup", function(_, entry)
        local ok, err = pcall(CPB.Update, CPB, entry)
        if not ok then QR:Debug("CurrencyPopupButton: " .. tostring(err)) end
    end)
    self.hooked = true
    return true
end

--- After a fight: take the bot's secure button off unless it still covers
-- the bot's own label. In a fight the popup can switch to another currency or
-- close, and neither can move a secure frame then.
function CPB:OnCombatEnd()
    local popup = _G.TokenFramePopup
    if self.kind == "delve" and popup and popup:IsVisible() and self.button and self.button:IsVisible() then
        return
    end
    self:DetachBot()
end

function CPB:Initialize()
    if self.initialized then return end
    self.initialized = true
    if not self.combatRegistered and QR.RegisterCombatCallback then
        self.combatRegistered = true
        QR:RegisterCombatCallback(nil, function() CPB:OnCombatEnd() end)
    end
    if self:Hook() then return end
    local eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("ADDON_LOADED")
    eventFrame:SetScript("OnEvent", function(frame, _, addonName)
        if addonName == "Blizzard_TokenUI" and CPB:Hook() then
            frame:UnregisterEvent("ADDON_LOADED")
        end
    end)
end
