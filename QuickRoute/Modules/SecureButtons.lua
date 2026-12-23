-- SecureButtons.lua
-- Manages secure action buttons for teleportation that work during combat lockdown
local ADDON_NAME, QR = ...

-- Cache frequently-used globals
local pairs, tostring, type, pcall = pairs, tostring, type, pcall
local string_format = string.format
local table_insert = table.insert
local math_floor = math.floor
local math_huge = math.huge
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local GetInventoryItemID = GetInventoryItemID
local EquipItemByName = EquipItemByName

-- Constants
-- 10 UI/strip buttons + 72 viewport Atlas cards/tokens + margin
local POOL_SIZE = 96

local function GetUseKeyDown()
    if C_CVar and C_CVar.GetCVarBool then
        local ok, val = pcall(C_CVar.GetCVarBool, "ActionButtonUseKeyDown")
        if ok then return val and true or false end
    end
    if GetCVarBool then
        local ok, val = pcall(GetCVarBool, "ActionButtonUseKeyDown")
        if ok then return val and true or false end
    end
    return true
end

-------------------------------------------------------------------------------
-- SecureButtons Module
-------------------------------------------------------------------------------
QR.SecureButtons = {
    pool = {},
    maxPoolSize = POOL_SIZE,
    initialized = false,
    combatEndCallbacks = {},  -- Registered callbacks for combat end notifications
}

local SecureButtons = QR.SecureButtons

-- Equipment swap state for equippable teleport items
local savedEquipment = {}  -- [slotNum] = itemID that was equipped before swap
local swappedEquipment = {} -- [slotNum] = teleport item we actually equipped
local pendingRestore = false

-------------------------------------------------------------------------------
-- Overlay Manager (single OnUpdate replaces per-button OnUpdate handlers)
-------------------------------------------------------------------------------
local activeOverlays = {}   -- { [btn] = { stepFrame, scrollFrame, xOffset, lastX, lastY, anchorLeft } }
local overlayManagerFrame = nil
local overlayThrottle = 0

-- UIParent parenting avoids taint, but does not inherit the target's layer.
-- Keep the activation area just above its target, below covering dialogs.
local function SyncOverlayLayer(btn, target)
    local strata, level = target:GetFrameStrata(), target:GetFrameLevel() + 1
    if btn:GetFrameStrata() ~= strata then btn:SetFrameStrata(strata) end
    if btn:GetFrameLevel() ~= level then btn:SetFrameLevel(level) end
end

local function SyncOverlayPosition(btn, info)
    local sf = info.stepFrame
    if not sf or not sf:IsVisible() then
        btn:Hide()
        return
    end
    SyncOverlayLayer(btn, sf)
    local targetScale = sf:GetEffectiveScale()
    local relativeScale = targetScale / UIParent:GetEffectiveScale()
    if btn:GetScale() ~= relativeScale then
        btn:SetScale(relativeScale)
    end
    local clipped = false
    local scroll = info.scrollFrame
    if scroll then
        local scrollTop = scroll:GetTop()
        local scrollBottom = scroll:GetBottom()
        local rowTop = sf:GetTop()
        local rowBottom = sf:GetBottom()
        if scrollTop and scrollBottom and rowTop and rowBottom then
            local scrollScale = scroll:GetEffectiveScale() / targetScale
            scrollTop, scrollBottom = scrollTop * scrollScale, scrollBottom * scrollScale
            local rowCenter = (rowTop + rowBottom) / 2
            -- Relaxed center-point check so partial scroll edges remain usable
            if rowCenter > scrollTop or rowCenter < scrollBottom then
                btn:Hide()
                clipped = true
            end
        end
    end
    if not clipped then
        local left = sf:GetLeft()
        local right = sf:GetRight()
        local top = sf:GetTop()
        local bottom = sf:GetBottom()
        if left and right and top and bottom then
            local newX, anchor
            if info.anchorLeft then
                newX = left + info.xOffset
                anchor = "LEFT"
            else
                newX = right + info.xOffset
                anchor = "RIGHT"
            end
            local newY
            if info.yFromTop then
                newY = top - info.yFromTop
            else
                newY = (top + bottom) / 2
            end
            if info.lastX ~= newX or info.lastY ~= newY then
                info.lastX = newX
                info.lastY = newY
                btn:ClearAllPoints()
                btn:SetPoint(anchor, UIParent, "BOTTOMLEFT", newX, newY)
            end
            if not btn:IsShown() then
                btn:Show()
            end
        end
    end
end

--- Immediately re-sync all active overlays (e.g. after scroll or drag).
function SecureButtons:SyncOverlaysNow()
    if InCombatLockdown() then return end
    for btn, info in pairs(activeOverlays) do
        SyncOverlayPosition(btn, info)
    end
end

--- Single OnUpdate handler that iterates all tracked overlays and updates positions.
-- Replaces per-button OnUpdate scripts with one centralized loop.
local function UpdateAllOverlays(self, elapsed)
    overlayThrottle = overlayThrottle + elapsed
    if overlayThrottle < 0.1 then return end
    overlayThrottle = 0

    if InCombatLockdown() then return end
    for btn, info in pairs(activeOverlays) do
        SyncOverlayPosition(btn, info)
    end
end

-------------------------------------------------------------------------------
-- Initialization
-------------------------------------------------------------------------------

--- Initialize the secure button pool
-- Must be called outside of combat lockdown
-- Will retry automatically if called during combat
function SecureButtons:Initialize()
    if self.initialized then
        return
    end

    if InCombatLockdown() then
        -- Retry when combat ends via event instead of polling timer
        local waitFrame = CreateFrame("Frame")
        waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        waitFrame:SetScript("OnEvent", function(frame)
            frame:UnregisterAllEvents()
            SecureButtons:Initialize()
        end)
        return
    end

    local useDown = GetUseKeyDown()
    -- Pre-create button pool outside of combat
    for i = 1, self.maxPoolSize do
        local btn = CreateFrame("Button", "QRSecBtn" .. i, UIParent, "SecureActionButtonTemplate")
        btn:RegisterForClicks("AnyDown", "AnyUp")
        btn:SetAttribute("useOnKeyDown", useDown)
        btn:SetSize(22, 22)
        btn:Hide()
        -- These UIParent children draw above unrelated target frames. Binding
        -- them to UIParent's level conflicts with AttachOverlay's own level.
        if btn.SetUsingParentLevel then btn:SetUsingParentLevel(false) end
        -- Native Cooldown sweep overlay
        local okCd, cd = pcall(CreateFrame, "Cooldown", nil, btn, "CooldownFrameTemplate")
        if not okCd or not cd then
            cd = CreateFrame("Frame", nil, btn)
        end
        cd:SetAllPoints(btn)
        if cd.SetDrawEdge then cd:SetDrawEdge(true) end
        cd:Hide()
        btn.cooldown = cd
        btn.inUse = false
        btn.poolIndex = i
        table_insert(self.pool, btn)
    end

    -- Hidden global keybind button for Bindings.xml ("Execute Next Route Step")
    if not self.nextStepButton then
        local nextBtn = CreateFrame("Button", "QuickRouteNextStepButton", UIParent, "SecureActionButtonTemplate")
        nextBtn:RegisterForClicks("AnyDown", "AnyUp")
        nextBtn:SetAttribute("useOnKeyDown", useDown)
        nextBtn:SetSize(1, 1)
        nextBtn:Hide()
        self.nextStepButton = nextBtn
    end

    -- Keep useOnKeyDown synchronized with Blizzard's CVar
    if not self.cvarFrame then
        local cvarFrame = CreateFrame("Frame")
        cvarFrame:RegisterEvent("CVAR_UPDATE")
        cvarFrame:SetScript("OnEvent", function(_, _, cvarName)
            if cvarName == "ActionButtonUseKeyDown" then
                SecureButtons:SyncUseKeyDown()
            end
        end)
        self.cvarFrame = cvarFrame
    end

    self.initialized = true

    -- Register combat events during initialization (idempotent)
    self:RegisterCombatEvents()

    QR:Debug("SecureButtons initialized with " .. self.maxPoolSize .. " buttons")
end

--- Sync useOnKeyDown across all pool buttons and QuickRouteNextStepButton.
function SecureButtons:SyncUseKeyDown()
    if InCombatLockdown() then
        self._pendingSyncKeyDown = true
        return
    end
    self._pendingSyncKeyDown = false
    local useDown = GetUseKeyDown()
    for _, btn in ipairs(self.pool) do
        btn:SetAttribute("useOnKeyDown", useDown)
    end
    if self.nextStepButton then
        self.nextStepButton:SetAttribute("useOnKeyDown", useDown)
    end
end

-------------------------------------------------------------------------------
-- Pool Management
-------------------------------------------------------------------------------

--- Get an available button from the pool
-- @return Button|nil A button from the pool, or nil if all are in use
function SecureButtons:GetButton()
    if not self.initialized then
        QR:Debug("SecureButtons not initialized")
        return nil
    end

    -- Defense-in-depth: callers should check before calling, but guard here too
    if InCombatLockdown() then
        return nil
    end

    for _, btn in ipairs(self.pool) do
        if not btn.inUse then
            btn.inUse = true
            return btn
        end
    end

    -- Always log a warning when pool is exhausted (not just in debug mode)
    QR:Warn("SecureButtons pool exhausted (" .. self.maxPoolSize .. " buttons in use)")
    return nil
end

--- Release a button back to the pool
-- Will defer release if called during combat lockdown
-- @param btn Button The button to release
function SecureButtons:ReleaseButton(btn)
    if not btn then
        return
    end

    -- Verify button belongs to our pool (defense against stale/foreign frames)
    if not btn.poolIndex or btn.poolIndex < 1 or btn.poolIndex > self.maxPoolSize then
        return
    end

    if InCombatLockdown() then
        -- Queue release for after combat (deduplicated)
        if not self.pendingReleases then
            self.pendingReleases = {}
        end
        for _, existing in ipairs(self.pendingReleases) do
            if existing == btn then return end
        end
        table_insert(self.pendingReleases, btn)
        return
    end

    btn:Hide()
    -- Remove from centralized overlay tracking
    activeOverlays[btn] = nil
    -- Hide manager frame when no overlays remain
    if overlayManagerFrame and not next(activeOverlays) then
        overlayManagerFrame:Hide()
    end
    btn:SetScript("OnUpdate", nil)
    btn:SetScript("PreClick", nil)
    btn:SetScript("PostClick", nil)
    btn:SetScript("OnEnter", nil)
    btn:SetScript("OnLeave", nil)
    btn._qrStepFrame = nil
    btn._qrScrollFrame = nil
    btn._lastX = nil
    btn._lastY = nil
    btn._elapsed = nil
    btn:ClearAllPoints()
    btn:SetParent(UIParent)
    btn:SetAttribute("type", nil)
    btn:SetAttribute("type1", nil)
    btn:SetAttribute("*type2", nil)
    btn:SetAttribute("*type3", nil)
    btn:SetAttribute("macrotext", nil)
    btn:SetAttribute("spell", nil)
    btn:SetAttribute("toy", nil)
    btn:SetAttribute("item", nil)
    btn:SetAttribute("house-neighborhood-guid", nil)
    btn:SetAttribute("house-guid", nil)
    btn:SetAttribute("house-plot-id", nil)
    btn:SetAttribute("useOnKeyDown", GetUseKeyDown())
    btn.inUse = false
    btn.teleportID = nil
    btn.sourceType = nil
    btn.equipSlot = nil
    btn.qrAfterUse = nil
    btn.qrOnRightClick = nil
    if btn.cooldown then
        if btn.cooldown.Clear then btn.cooldown:Clear() end
        btn.cooldown:Hide()
    end
    -- Reset visual state for icon-as-button reuse
    if btn.iconTexture then
        btn.iconTexture:Hide()
    end
    if btn.text then
        btn.text:Hide()
    end
    btn:SetAlpha(1.0)
    btn:SetScale(1)
    if btn.ClearNormalTexture then btn:ClearNormalTexture() end
    local nt = btn.GetNormalTexture and btn:GetNormalTexture()
    if nt then
        if nt.SetTexture then nt:SetTexture(nil) end
        if nt.Hide then nt:Hide() end
    end
    if btn.ClearPushedTexture then btn:ClearPushedTexture() end
    local pt = btn.GetPushedTexture and btn:GetPushedTexture()
    if pt then
        if pt.SetTexture then pt:SetTexture(nil) end
        if pt.Hide then pt:Hide() end
    end
    if btn.ClearHighlightTexture then btn:ClearHighlightTexture() end
    local ht = btn.GetHighlightTexture and btn:GetHighlightTexture()
    if ht then
        if ht.SetTexture then ht:SetTexture(nil) end
        if ht.Hide then ht:Hide() end
    end
    btn.styled = false
end

--- Release all pending buttons (call after combat ends)
function SecureButtons:ReleasePendingButtons()
    if InCombatLockdown() then
        return
    end

    if self.pendingReleases then
        for _, btn in ipairs(self.pendingReleases) do
            self:ReleaseButton(btn)
        end
        self.pendingReleases = nil
    end
end

--- Get the number of buttons currently in use
-- @return number Count of buttons in use
function SecureButtons:GetInUseCount()
    local count = 0
    for _, btn in ipairs(self.pool) do
        if btn.inUse then
            count = count + 1
        end
    end
    return count
end

-------------------------------------------------------------------------------
-- Button Configuration
-------------------------------------------------------------------------------

--- Configure a button to use an item
-- Uses macro approach for items with charges: /use item:itemID
-- @param btn Button The button to configure
-- @param itemID number The item ID to use
-- @return boolean True if configuration succeeded, false if in combat lockdown
function SecureButtons:ConfigureForItem(btn, itemID)
    if InCombatLockdown() then
        return false
    end

    if not btn or not itemID then
        return false
    end

    -- Validate itemID is a positive integer to prevent macro injection
    if type(itemID) ~= "number" or itemID ~= math_floor(itemID) or itemID <= 0 or itemID >= math_huge then
        return false
    end

    btn:SetAttribute("type", "macro")
    btn:SetAttribute("macrotext", "/use item:" .. itemID)
    btn.teleportID = itemID
    btn.sourceType = "item"
    return true
end

--- Configure a button to cast a spell
-- @param btn Button The button to configure
-- @param spellID number The spell ID to cast
-- @return boolean True if configuration succeeded, false if in combat lockdown
function SecureButtons:ConfigureForSpell(btn, spellID)
    if InCombatLockdown() then
        return false
    end

    if not btn or not spellID then
        return false
    end

    -- Validate spellID is a positive integer
    if type(spellID) ~= "number" or spellID ~= math_floor(spellID) or spellID <= 0 or spellID >= math_huge then
        return false
    end

    -- The "spell" action type resolves through the spellbook, so it does
    -- nothing for a spell the player can cast but has not learned. The housing
    -- teleport is one: verified in the client, 1233637 reports
    -- IsSpellKnown=false with usable=true and the name "Nach Hause
    -- teleportieren". Clicking it did nothing at all, with no error.
    --
    -- So the unknown case falls back to casting by name in a macro. The name
    -- comes from the client, so it is already localised. For 1233637 that did
    -- not teleport either (no cast, no error in the trace of 2026-11-22), so
    -- ConfigureButton sends it through "teleporthome" when a house is known.
    local known = IsSpellKnown and IsSpellKnown(spellID)
    if issecretvalue and issecretvalue(known) then known = false end
    if not known then
        local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(spellID)
        local spellName = info and info.name
        if QR.IsPublicString(spellName) and spellName ~= "" and not spellName:find("[\r\n]") then
            btn:SetAttribute("type", "macro")
            btn:SetAttribute("macrotext", "/cast " .. spellName)
            btn.teleportID = spellID
            btn.sourceType = "spell"
            return true
        end
        -- No safe name to cast by. "spell" would do nothing, so report the failure
        -- rather than hand back a button that silently does nothing.
        return false
    end

    btn:SetAttribute("type", "spell")
    btn:SetAttribute("spell", spellID)
    btn.teleportID = spellID
    btn.sourceType = "spell"
    return true
end

--- Configure a button to use a toy
-- @param btn Button The button to configure
-- @param toyID number The toy item ID to use
-- @return boolean True if configuration succeeded, false if in combat lockdown
function SecureButtons:ConfigureForToy(btn, toyID)
    if InCombatLockdown() then
        return false
    end

    if not btn or not toyID then
        return false
    end

    -- Validate toyID is a positive integer
    if type(toyID) ~= "number" or toyID ~= math_floor(toyID) or toyID <= 0 or toyID >= math_huge then
        return false
    end

    btn:SetAttribute("type", "toy")
    btn:SetAttribute("toy", toyID)
    btn.teleportID = toyID
    btn.sourceType = "toy"
    return true
end

--- Configure a button to equip and use an equippable teleport item
-- Saves the currently equipped item in that slot, then creates a macro
-- that equips the teleport item and uses the slot
-- @param btn Button The button to configure
-- @param itemID number The item ID to equip and use
-- @param equipSlot number The inventory slot number (e.g. 15=back, 11=finger1)
-- @return boolean True if configuration succeeded
function SecureButtons:ConfigureForEquippable(btn, itemID, equipSlot, nocombat)
    if InCombatLockdown() then
        return false
    end

    if not btn or not itemID or not equipSlot then
        return false
    end

    if type(itemID) ~= "number" or itemID ~= math_floor(itemID) or itemID <= 0 or itemID >= math_huge then
        return false
    end

    if type(equipSlot) ~= "number" or equipSlot ~= math_floor(equipSlot) or equipSlot < 1 or equipSlot > 19 then
        return false
    end

    local cond = nocombat and "[nocombat] " or ""

    -- Save currently equipped item in this slot, and pick the macro to run.
    --
    -- /equip searches the bags only. Firing it at an item the player is
    -- already wearing prints "Item not found" and the teleport does not
    -- happen, which is what the guild cloaks did: they are worn, so every
    -- click failed on the first line. Whether the item is worn is only known
    -- at click time, so the macro is chosen here rather than at configure
    -- time. Setting an attribute is safe out of combat and the guard above
    -- returns before it in combat.
    btn:SetScript("PreClick", function(self, button, down)
        if InCombatLockdown() then return end
        if button ~= nil and button ~= "LeftButton" then return end
        if down ~= nil and down ~= GetUseKeyDown() then return end
        local okInv, currentItemID = pcall(GetInventoryItemID, "player", equipSlot)
        if not okInv or not QR.IsPublicPositiveInt(currentItemID) then
            currentItemID = nil
        end
        if currentItemID == itemID then
            self:SetAttribute("macrotext", string_format("/use %s%d", cond, equipSlot))
            if savedEquipment[equipSlot] then
                pendingRestore = true
            end
            return
        end
        if currentItemID and not savedEquipment[equipSlot] then
            savedEquipment[equipSlot] = currentItemID
            QR:Debug(string_format("Saved equipment slot %d: item %d", equipSlot, currentItemID))
        end
        swappedEquipment[equipSlot] = itemID
        if savedEquipment[equipSlot] then
            pendingRestore = true
        end
        -- Equip only on first click
        self:SetAttribute("macrotext", string_format("/equip %sitem:%d", cond, itemID))
        local itemName
        if C_Item and C_Item.GetItemInfo then
            local okName, name = pcall(C_Item.GetItemInfo, itemID)
            if okName and QR.IsPublicString(name) then
                itemName = name
            end
        end
        QR:Print(string_format(QR.L["EQUIP_THEN_CLICK_AGAIN"],
            itemName or ("item:" .. itemID)))
    end)

    btn:SetAttribute("type", "macro")
    btn:SetAttribute("macrotext", string_format("/equip %sitem:%d\n/use %s%d", cond, itemID, cond, equipSlot))
    btn.teleportID = itemID
    btn.sourceType = "equipped"
    btn.equipSlot = equipSlot
    return true
end

--- Configure a button based on source type
-- Dispatches to the appropriate configuration method
-- @param btn Button The button to configure
-- @param id number The item or spell ID
-- @param sourceType string "spell", "toy", "item", or "equipped"
-- @return boolean True if configuration succeeded
function SecureButtons:ConfigureButton(btn, id, sourceType, teleportData)
    if InCombatLockdown() or not btn then return false end
    if type(id) ~= "number" or id ~= math_floor(id) or id <= 0 or id >= math_huge then
        return false
    end

    -- Map/tracker buttons are reused without passing through ReleaseButton.
    -- A former equipment callback must never run when this is now a spell/toy.
    btn:SetScript("PreClick", nil)
    btn:SetScript("PostClick", nil)
    btn.equipSlot = nil
    btn.qrAfterUse = nil
    btn.qrOnRightClick = nil
    btn:SetAttribute("type", nil)
    btn:SetAttribute("type1", nil)
    btn:SetAttribute("macrotext", nil)
    btn:SetAttribute("spell", nil)
    btn:SetAttribute("toy", nil)
    btn:SetAttribute("item", nil)
    btn:SetAttribute("house-neighborhood-guid", nil)
    btn:SetAttribute("house-guid", nil)
    btn:SetAttribute("house-plot-id", nil)
    btn:SetAttribute("useOnKeyDown", GetUseKeyDown())
    -- Right/middle clicks are reserved for navigation/context actions.
    -- nil would fall back to the unqualified teleport action.
    btn:SetAttribute("*type2", "")
    btn:SetAttribute("*type3", "")

    local ok
    -- The housing teleport goes through the secure "teleporthome" action of
    -- SecureTemplates.lua, which calls C_Housing.TeleportHome, the call the
    -- housing dashboard makes. A
    -- destination resolved to a plot carries its house; any other caller (the
    -- Quick Teleports popup lists the spell itself) uses the first house the
    -- client reported (PLAYER_HOUSE_LIST_UPDATED). Casting the spell by name
    -- did nothing in the client on 2026-11-22: no cast, no error.
    local housing = type(teleportData) == "table" and teleportData.housing
    if id == 1233637 and type(housing) ~= "table" then
        local houses = QR.TeleportDestinations and QR.TeleportDestinations.houses
        housing = type(houses) == "table" and houses[1] or nil
    end
    if id == 1233637 and type(housing) == "table" then
        local house = housing
        local neighborhood, guid, plot = house.neighborhoodGUID, house.houseGUID, house.plotID
        if (issecretvalue and (issecretvalue(neighborhood) or issecretvalue(guid) or issecretvalue(plot)))
            or type(neighborhood) ~= "string" or neighborhood == ""
            or type(guid) ~= "string" or guid == "" or type(plot) ~= "number"
            or plot ~= math_floor(plot) or plot < 0 or plot >= math_huge then return false end
        btn:SetAttribute("type", "teleporthome")
        btn:SetAttribute("house-neighborhood-guid", neighborhood)
        btn:SetAttribute("house-guid", guid)
        btn:SetAttribute("house-plot-id", plot)
        btn.teleportID, btn.sourceType = id, "spell"
        ok = true
    elseif sourceType == "spell" then
        ok = self:ConfigureForSpell(btn, id)
    elseif sourceType == "toy" then
        ok = self:ConfigureForToy(btn, id)
    elseif sourceType == "item" or sourceType == "equipped" then
        -- Check if the item has an equipSlot (needs equip-swap logic)
        local itemData = QR.TeleportItemsData and QR.TeleportItemsData[id]
        if itemData and itemData.equipSlot then
            ok = self:ConfigureForEquippable(btn, id, itemData.equipSlot)
        else
            ok = self:ConfigureForItem(btn, id)
        end
    else
        ok = self:ConfigureForItem(btn, id)
    end
    -- Add PostClick sound + debug logging
    if ok then
        -- Blizzard's secure visibility driver can hide protected buttons in
        -- combat. No default "show": released/hidden pool entries must stay
        -- hidden after combat until their owner positions and shows them.
        if RegisterStateDriver and not btn._qrCombatVisibility then
            RegisterStateDriver(btn, "visibility", "[combat] hide")
            btn._qrCombatVisibility = true
        end
        btn:SetScript("PostClick", function(self, button, down)
            if button == "RightButton" then
                if down ~= true and type(self.qrOnRightClick) == "function" then
                    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                    self.qrOnRightClick(self)
                end
                return
            end
            if (button ~= nil and button ~= "LeftButton") or (down ~= nil and down ~= GetUseKeyDown()) then
                return
            end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            QR:Debug(string_format("SecureButton clicked: %s id=%s type=%s btn=%s down=%s",
                tostring(self.sourceType), tostring(self.teleportID),
                tostring(self:GetAttribute("type")), tostring(button), tostring(down)))
            local macro = self:GetAttribute("macrotext")
            local equipOnly = self.equipSlot and type(macro) == "string" and macro:find("^/equip") ~= nil
            if not equipOnly then
                local DC = QR.DataCollection
                if DC and DC.NoteButtonUse then pcall(DC.NoteButtonUse, DC, self.teleportID, self.sourceType) end
                if type(self.qrAfterUse) == "function" then self.qrAfterUse(self) end
            end
        end)
        self:UpdateCooldown(btn, id, sourceType)
    end
    return ok
end

--- Update a secure button's native CooldownFrame sweep.
function SecureButtons:UpdateCooldown(btn, id, sourceType)
    if not btn or not btn.cooldown then return end
    if QR.CooldownTracker and QR.CooldownTracker.ApplyToCooldownFrame then
        local active = QR.CooldownTracker:ApplyToCooldownFrame(btn.cooldown, id, sourceType)
        if active then
            btn.cooldown:Show()
        else
            local cd = QR.CooldownTracker:GetCooldown(id, sourceType)
            if cd and (not cd.ready or cd.durationObj) then
                btn.cooldown:Show()
            else
                btn.cooldown:Hide()
            end
        end
    end
end

--- Update the global Bindings.xml keybind button (QuickRouteNextStepButton)
-- for the current active step. Prefix teleport macros with [nocombat] so a
-- stale keybind cannot fire in combat if the player zoned into combat.
-- @param step table|nil Current step table, or nil on arrival/dismiss
function SecureButtons:UpdateNextStepBinding(step)
    local nextBtn = self.nextStepButton
    if not nextBtn or InCombatLockdown() then return end

    nextBtn:SetScript("PreClick", nil)
    nextBtn:SetScript("PostClick", nil)
    nextBtn.equipSlot = nil
    nextBtn.qrAfterUse = nil
    nextBtn.qrOnRightClick = nil
    nextBtn:SetAttribute("type", nil)
    nextBtn:SetAttribute("type1", nil)
    nextBtn:SetAttribute("*type2", nil)
    nextBtn:SetAttribute("*type3", nil)
    nextBtn:SetAttribute("macrotext", nil)
    nextBtn:SetAttribute("spell", nil)
    nextBtn:SetAttribute("toy", nil)
    nextBtn:SetAttribute("item", nil)
    nextBtn:SetAttribute("house-neighborhood-guid", nil)
    nextBtn:SetAttribute("house-guid", nil)
    nextBtn:SetAttribute("house-plot-id", nil)
    nextBtn:SetAttribute("useOnKeyDown", GetUseKeyDown())

    if not step then
        return
    end

    if step.type == "teleport" and step.teleportID then
        local id, st = step.teleportID, step.sourceType
        if type(id) ~= "number" or id ~= math_floor(id) or id <= 0 or id >= math_huge then
            return
        end
        if id == 1233637 then
            local ok = self:ConfigureButton(nextBtn, id, st, step.teleportData)
            if not ok then
                nextBtn:SetAttribute("type", nil)
            end
        elseif st == "spell" then
            local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
            local name = info and info.name
            if QR.IsPublicString(name) and name ~= "" and not name:find("[\r\n]") then
                nextBtn:SetAttribute("type", "macro")
                nextBtn:SetAttribute("macrotext", "/cast [nocombat] " .. name)
            end
        elseif st == "toy" then
            nextBtn:SetAttribute("type", "macro")
            nextBtn:SetAttribute("macrotext", "/use [nocombat] item:" .. tostring(id))
        else
            local itemData = QR.TeleportItemsData and QR.TeleportItemsData[id]
            if itemData and itemData.equipSlot then
                self:ConfigureForEquippable(nextBtn, id, itemData.equipSlot, true)
            else
                nextBtn:SetAttribute("type", "macro")
                nextBtn:SetAttribute("macrotext", "/use [nocombat] item:" .. tostring(id))
            end
        end
    else
        -- Non-teleport step: PostClick sets navigation waypoint
        nextBtn:SetScript("PostClick", function(_, button, down)
            if button == "LeftButton" and down == GetUseKeyDown() and QR.RouteTracker then
                QR.RouteTracker:SetWaypoint()
            end
        end)
    end
end

-------------------------------------------------------------------------------
-- Combat State Management
-------------------------------------------------------------------------------

--- Check if secure buttons can be modified
-- @return boolean True if not in combat lockdown
function SecureButtons:CanModify()
    return not InCombatLockdown()
end

--- Register a callback to be called when combat ends
-- @param callback function The callback function to register
function SecureButtons:RegisterCombatEndCallback(callback)
    if type(callback) == "function" then
        table_insert(self.combatEndCallbacks, callback)
    end
end

--- Register for combat events to handle pending operations.
-- Uses the centralized QR combat manager instead of a per-module frame.
-- Called automatically during Initialize() - idempotent.
function SecureButtons:RegisterCombatEvents()
    if self.combatEventsRegistered then
        return
    end
    self.combatEventsRegistered = true

    QR:RegisterCombatCallback(
        nil,  -- no enter-combat action needed
        function()  -- leave combat
            if SecureButtons._pendingSyncKeyDown then
                SecureButtons:SyncUseKeyDown()
            end
            -- Combat ended, release pending buttons
            SecureButtons:ReleasePendingButtons()
            -- Re-sync overlays after combat
            SecureButtons:SyncOverlaysNow()
            -- Call all registered combat end callbacks
            for _, callback in ipairs(SecureButtons.combatEndCallbacks) do
                local success, err = pcall(callback)
                if not success then
                    QR:Error("Combat end callback error: " .. tostring(err))
                end
            end
        end
    )

    -- Defined further down, after the equipment-restore upvalues exist.
    self:RegisterEquipmentRestoreCallback()
end

-------------------------------------------------------------------------------
-- Overlay Positioning
-------------------------------------------------------------------------------

--- Attach a secure button as an overlay that tracks a target frame's position.
-- The button stays parented to UIParent (required for secure frames in WoW 11.x)
-- and uses a throttled OnUpdate to follow the target frame's screen position.
-- @param btn Button The secure button to attach
-- @param targetFrame Frame The frame to track (e.g. a step row)
-- @param scrollFrame Frame|nil Optional scroll frame for clipping (hide when row scrolls out)
-- @param xOffset number|nil Offset from anchor edge of target (default: -5)
-- @param anchorLeft boolean|nil If true, anchor button's LEFT to target's LEFT + xOffset
-- @param yFromTop number|nil If set, position button center at this offset from target's top edge
function SecureButtons:AttachOverlay(btn, targetFrame, scrollFrame, xOffset, anchorLeft, yFromTop)
    if not btn or not targetFrame or InCombatLockdown() then
        return
    end

    xOffset = xOffset or -5
    SyncOverlayLayer(btn, targetFrame)

    -- Keep per-button properties for backward compatibility
    btn._qrStepFrame = targetFrame
    btn._qrScrollFrame = scrollFrame or nil

    -- Remove any old per-button OnUpdate (from prior code or external callers)
    btn:SetScript("OnUpdate", nil)

    -- Register in centralized tracking table
    local info = {
        stepFrame = targetFrame,
        scrollFrame = scrollFrame or nil,
        xOffset = xOffset,
        anchorLeft = anchorLeft or false,
        yFromTop = yFromTop or nil,
        lastX = nil,
        lastY = nil,
    }
    activeOverlays[btn] = info

    -- Synchronously apply initial position to eliminate 100ms stale-position flash
    SyncOverlayPosition(btn, info)

    -- Ensure manager frame exists and is running
    if not overlayManagerFrame then
        overlayManagerFrame = CreateFrame("Frame")
        overlayManagerFrame:SetScript("OnUpdate", UpdateAllOverlays)
    end
    overlayManagerFrame:Show()
end

--- Stop tracking a button attached with AttachOverlay and hide it, for a
-- button that is not from the pool. Refused in combat.
-- @return boolean true when the button was detached
function SecureButtons:DetachOverlay(btn)
    if not btn or InCombatLockdown() then
        return false
    end
    activeOverlays[btn] = nil
    btn:Hide()
    if overlayManagerFrame and not next(activeOverlays) then
        overlayManagerFrame:Hide()
    end
    return true
end

--- Get the number of overlays currently being tracked by the manager frame.
-- @return number Count of active overlays
function SecureButtons:GetActiveOverlayCount()
    local count = 0
    for _ in pairs(activeOverlays) do count = count + 1 end
    return count
end

-------------------------------------------------------------------------------
-- Equipment Restore After Teleport
-- When equippable teleport items are used, restore the original equipment
-- after a zone change (indicating teleport completed)
-------------------------------------------------------------------------------

--- Restore previously saved equipment after a teleport
local function RestoreEquipment()
    if not pendingRestore then return end
    if InCombatLockdown() then return end

    local restored = false
    for slotNum, savedItemID in pairs(savedEquipment) do
        local currentItemID = GetInventoryItemID("player", slotNum)
        local equip = C_Item and C_Item.EquipItemByName or EquipItemByName
        if currentItemID == swappedEquipment[slotNum] and equip then
            -- Respect equipment changes the player made after the teleport.
            -- Passing the slot also restores a ring to its original finger.
            equip(savedItemID, slotNum)
            QR:Debug(string_format("Restoring equipment slot %d: item %d", slotNum, savedItemID))
            restored = true
        end
        savedEquipment[slotNum] = nil
        swappedEquipment[slotNum] = nil
    end
    pendingRestore = false

    if restored then
        QR:Debug("Equipment restored after teleport")
    end
end

-- Register zone change events to trigger equipment restore
local restoreFrame = CreateFrame("Frame")
local restoreTimer = nil
restoreFrame:RegisterEvent("ZONE_CHANGED")
restoreFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
restoreFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
if restoreFrame.RegisterUnitEvent then
    local okUnit = pcall(restoreFrame.RegisterUnitEvent, restoreFrame, "UNIT_SPELLCAST_SUCCEEDED", "player")
    if not okUnit then
        pcall(restoreFrame.RegisterEvent, restoreFrame, "UNIT_SPELLCAST_SUCCEEDED")
    end
else
    pcall(restoreFrame.RegisterEvent, restoreFrame, "UNIT_SPELLCAST_SUCCEEDED")
end
restoreFrame:SetScript("OnEvent", function(self, event, unit, _, spellID)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if (issecretvalue and issecretvalue(unit)) or unit ~= "player" then return end
        if issecretvalue and issecretvalue(spellID) then return end
        for slotNum, itemID in pairs(swappedEquipment) do
            if C_Item and C_Item.GetItemSpell then
                local _, itemSpellID = C_Item.GetItemSpell(itemID)
                if itemSpellID and not (issecretvalue and issecretvalue(itemSpellID)) and itemSpellID == spellID then
                    if savedEquipment[slotNum] then
                        pendingRestore = true
                    end
                    break
                end
            end
        end
        return
    end
    -- Delay slightly to ensure the teleport is complete
    if pendingRestore then
        if restoreTimer then
            restoreTimer:Cancel()
        end
        restoreTimer = C_Timer.NewTimer(1, function()
            restoreTimer = nil
            RestoreEquipment()
        end)
    end
end)

--- Also restore when leaving combat (in case teleport happened during combat).
-- Defined here rather than called at file scope: QR:RegisterCombatCallback is
-- declared in QuickRoute.lua, which the .toc loads after this file. Called from
-- RegisterCombatEvents() during Initialize(), by which point it exists.
function SecureButtons:RegisterEquipmentRestoreCallback()
    if self.equipmentRestoreRegistered then
        return
    end
    self.equipmentRestoreRegistered = true

    QR:RegisterCombatCallback(nil, function()
        if pendingRestore then
            if restoreTimer then
                restoreTimer:Cancel()
            end
            restoreTimer = C_Timer.NewTimer(0.5, function()
                restoreTimer = nil
                RestoreEquipment()
            end)
        end
    end)
end
