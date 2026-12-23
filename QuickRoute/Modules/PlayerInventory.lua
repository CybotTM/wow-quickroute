-- PlayerInventory.lua
-- Scans and tracks the player's available teleport items, toys, and spells
local ADDON_NAME, QR = ...

-- Cache frequently-used globals
local pairs, ipairs, type, tostring = pairs, ipairs, type, tostring
local string_format = string.format
local table_insert = table.insert
local CreateFrame = CreateFrame

-- Constants
local DEBOUNCE_DELAY = 0.5

local function TrueFromAPI(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, value = pcall(fn, ...)
    return ok and not (issecretvalue and issecretvalue(value)) and value == true
end

local function KnownSpell(spellID)
    local spellBook = _G.C_SpellBook
    local probe = spellBook and spellBook.IsSpellKnown or IsSpellKnown
    if not probe then return false end
    local ok, known = pcall(probe, spellID)
    return ok and not (issecretvalue and issecretvalue(known)) and known == true
end

-------------------------------------------------------------------------------
-- PlayerInventory Module
-------------------------------------------------------------------------------
QR.PlayerInventory = {
    teleportItems = {},  -- Items from bags/equipped
    toys = {},           -- Toys from toy box
    spells = {},         -- Known teleport spells
    pendingScan = false, -- Debounce flag for event-triggered scans
}

local PlayerInventory = QR.PlayerInventory

-- Cache for GetAllTeleports() result (invalidated by ScanAll)
local allTeleportsCache = nil

-- Which equipment slots to scan. Derived from the data rather than written
-- out, because a hand-kept list beside a table that declares the same thing
-- drifts: this one named rings, tabard and trinkets while TeleportItemsData
-- had eleven items in three slots it did not name -- the six guild cloaks and
-- Mountebank's Colorful Cloak on the back (15), three pairs of slippers on the
-- feet (8), and the Blessed Medallion of Karabor on the neck (2). While any of
-- those was worn it was invisible: not owned, so no button, so nothing to
-- click.
--
-- Rings are the reason slot 12 is in here without being in the data. An item
-- that declares INVSLOT_FINGER1 can be worn in either finger, so both are
-- scanned; the same holds for the two trinket slots.
local PAIRED_SLOTS = {
    [11] = 12,  -- finger
    [12] = 11,
    [13] = 14,  -- trinket
    [14] = 13,
}

local equipSlotsCache = nil

local function EquipSlots()
    if equipSlotsCache then
        return equipSlotsCache
    end
    local seen = {}
    for _, data in pairs(QR.TeleportItemsData or {}) do
        local slot = data.equipSlot
        if slot then
            seen[slot] = true
            if PAIRED_SLOTS[slot] then
                seen[PAIRED_SLOTS[slot]] = true
            end
        end
    end
    equipSlotsCache = {}
    for slot in pairs(seen) do
        equipSlotsCache[#equipSlotsCache + 1] = slot
    end
    table.sort(equipSlotsCache)
    return equipSlotsCache
end

-------------------------------------------------------------------------------
-- Scanning Methods
-------------------------------------------------------------------------------

--- Scan all bags for teleport items
-- Helper functions for container API compatibility
local function SafeGetContainerNumSlots(bagID)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bagID)
    elseif GetContainerNumSlots then
        return GetContainerNumSlots(bagID)
    end
    return 0
end

local function SafeGetContainerItemID(bagID, slot)
    if C_Container and C_Container.GetContainerItemID then
        return C_Container.GetContainerItemID(bagID, slot)
    elseif GetContainerItemID then
        return GetContainerItemID(bagID, slot)
    end
    return nil
end

local function SafeGetContainerItemInfo(bagID, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        return C_Container.GetContainerItemInfo(bagID, slot)
    elseif GetContainerItemInfo then
        -- Old API returns individual values, not a table
        local icon, itemCount, locked, quality, readable, lootable, itemLink, isFiltered, noValue, itemID = GetContainerItemInfo(bagID, slot)
        if itemID then
            return {
                itemID = itemID,
                stackCount = itemCount or 1,
                itemLink = itemLink,
            }
        end
    end
    return nil
end

-- Expose container helpers for reuse by other modules (e.g., TeleportPanel)
PlayerInventory.SafeGetContainerNumSlots = SafeGetContainerNumSlots
PlayerInventory.SafeGetContainerItemID = SafeGetContainerItemID

-- Uses C_Container API (with fallback for older clients) to iterate through all bag slots
function PlayerInventory:ScanBags()
    local maxBags = NUM_BAG_SLOTS or 4

    -- SafeGetContainerNumSlots answers 0 both for "this bag has no slots" and
    -- for "the container API cannot answer right now", and the second happens:
    -- a teleport is followed by a loading screen, and the rescan that the
    -- teleport's own bag event scheduled lands inside it.
    --
    -- Wiping on that answer turns a full inventory into an empty one that stays
    -- empty until something schedules another scan. The teleport panel rebuilds
    -- 0.2s after the scan runs, and with its availability filter on "usable" it
    -- then draws nothing at all -- which is the empty list reported from the
    -- client, cured by closing and reopening the window because that rebuilds
    -- from an inventory that has since been rescanned.
    --
    -- A character always has a backpack with slots, so every bag reporting none
    -- is the API declining to answer rather than a real result. A real empty
    -- result -- bags that exist and hold no teleport item -- still writes,
    -- because those bags report their slots.
    local slotsPerBag, totalSlots = {}, 0
    for bagID = 0, maxBags do
        local okN, n = pcall(SafeGetContainerNumSlots, bagID)
        if not okN or not QR.IsPublicNumber(n) or n < 0 then n = 0 end
        slotsPerBag[bagID] = n
        totalSlots = totalSlots + n
    end
    if totalSlots == 0 then
        QR:Debug("ScanBags: no bag reported any slot, keeping the previous scan")
        return self.teleportItems
    end

    wipe(self.teleportItems)

    -- Scan bags 0 (backpack) through NUM_BAG_SLOTS. Check itemID before
    -- fetching full info table to avoid allocating a table for non-teleport slots.
    for bagID = 0, maxBags do
        local numSlots = slotsPerBag[bagID]
        for slot = 1, numSlots do
            local okID, itemID = pcall(SafeGetContainerItemID, bagID, slot)
            if okID and QR.IsPublicPositiveInt(itemID) and QR.TeleportItemsData and QR.TeleportItemsData[itemID] then
                local data = QR.TeleportItemsData[itemID]
                -- Skip toys since they're handled separately
                if data.type ~= QR.TeleportTypes.TOY then
                    local okInfo, itemInfo = pcall(SafeGetContainerItemInfo, bagID, slot)
                    local count = (okInfo and type(itemInfo) == "table" and QR.IsPublicNumber(itemInfo.stackCount))
                        and itemInfo.stackCount or 1
                    self.teleportItems[itemID] = {
                        id = itemID,
                        data = data,
                        bagID = bagID,
                        slot = slot,
                        count = count,
                    }
                end
            end
        end
    end

    return self.teleportItems
end

--- Scan equipped items for teleport items
-- Checks every slot TeleportItemsData declares, plus the paired finger and
-- trinket slots
function PlayerInventory:ScanEquipped()
    if not GetInventoryItemID then return self.teleportItems end
    for _, slotID in ipairs(EquipSlots()) do
        local okID, itemID = pcall(GetInventoryItemID, "player", slotID)
        if okID and QR.IsPublicPositiveInt(itemID) and QR.TeleportItemsData[itemID] then
            local data = QR.TeleportItemsData[itemID]
            -- Skip toys since they're handled separately
            if data.type ~= QR.TeleportTypes.TOY then
                self.teleportItems[itemID] = {
                    id = itemID,
                    data = data,
                    slotID = slotID,
                    isEquipped = true,
                }
            end
        end
    end

    return self.teleportItems
end

--- Scan toy box for teleport toys
-- Iterates through TeleportItemsData for type==TOY and checks PlayerHasToy
-- Filters by faction
function PlayerInventory:ScanToys()
    if not (C_ToyBox and PlayerHasToy) then return end
    wipe(self.toys)
    local playerFaction = QR.PlayerInfo:GetFaction()

    for itemID, data in pairs(QR.TeleportItemsData) do
        if data.type == QR.TeleportTypes.TOY or data.type == QR.TeleportTypes.ENGINEER then
            -- Check faction restriction
            local factionOK = not data.faction or data.faction == "both" or data.faction == playerFaction
            if factionOK and TrueFromAPI(PlayerHasToy, itemID) then
                local isUsable = self:IsToyUsable(itemID, data)
                self.toys[itemID] = {
                    id = itemID,
                    data = data,
                    isUsable = isUsable,
                }
            end
        end
    end

    return self.toys
end

--- Account-wide collection does not imply this character can activate a toy.
-- Unknown client eligibility stays unavailable until the next UI/scan refresh.
function PlayerInventory:IsToyUsable(itemID, data)
    return QR.PlayerInfo:CanUseTeleport(data)
        and TrueFromAPI(C_ToyBox and C_ToyBox.IsToyUsable, itemID)
end

--- Use the same retail spellbook probe in scans and every inventory view.
-- Some general actions (housing) are usable without being learned spells.
function PlayerInventory:KnowsTeleportSpell(spellID, data)
    if data and data.useSpellUsable and C_Spell and C_Spell.IsSpellUsable then
        return TrueFromAPI(C_Spell.IsSpellUsable, spellID)
    end
    return KnownSpell(spellID)
end

--- Scan known spells for teleport spells
-- Checks class spells and mage teleports using IsSpellKnown
function PlayerInventory:ScanSpells()
    wipe(self.spells)

    -- Get player info for filtering (cached)
    local playerClass = QR.PlayerInfo:GetClass()
    local playerFaction = QR.PlayerInfo:GetFaction()

    -- Check class-specific teleport spells
    for spellID, data in pairs(QR.ClassTeleportSpells) do
        if data.class == playerClass then
            if KnownSpell(spellID) then
                self.spells[spellID] = {
                    id = spellID,
                    data = data,
                    isClass = true,
                }
            end
        end
    end

    -- Check mage teleports if player is a mage
    if playerClass == "MAGE" then
        -- Check faction-specific mage teleports
        local factionTeleports = QR.MageTeleports[playerFaction]
        if factionTeleports then
            for spellID, data in pairs(factionTeleports) do
                if KnownSpell(spellID) then
                    self.spells[spellID] = {
                        id = spellID,
                        data = data,
                        isMageTeleport = true,
                    }
                end
            end
        end

        -- Check shared/neutral mage teleports
        for spellID, data in pairs(QR.MageTeleports.Shared) do
            if not self.spells[spellID] and KnownSpell(spellID) then
                self.spells[spellID] = {
                    id = spellID,
                    data = data,
                    isMageTeleport = true,
                }
            end
        end
    end

    -- Check racial teleport spells
    if QR.RacialTeleportSpells then
        for spellID, data in pairs(QR.RacialTeleportSpells) do
            if KnownSpell(spellID) then
                self.spells[spellID] = {
                    id = spellID,
                    data = data,
                    isRacial = true,
                }
            end
        end
    end

    -- Check general spells (housing, etc.)
    if QR.GeneralTeleportSpells then
        for spellID, data in pairs(QR.GeneralTeleportSpells) do
            if self:KnowsTeleportSpell(spellID, data) then
                self.spells[spellID] = {
                    id = spellID,
                    data = data,
                }
            end
        end
    end

    -- Dungeon and raid teleports. The table is a generous name match against the
    -- client's instance list, so IsSpellKnown is what makes it correct: a spell
    -- nobody can learn never lands here, and neither does a boss ability that
    -- happens to share the name.
    if QR.DungeonTeleportSpells then
        for spellID, data in pairs(QR.DungeonTeleportSpells) do
            if not self.spells[spellID] and KnownSpell(spellID) then
                -- No marker field: GetAllTeleports would drop it, and the
                -- graph step keys on data.journalInstanceID, which is what
                -- actually distinguishes these.
                self.spells[spellID] = {
                    id = spellID,
                    data = data,
                }
            end
        end
    end

    return self.spells
end

--- Scan all sources for teleport options
-- Calls all scan methods and returns combined results
-- @return table Table with items, toys, and spells keys
function PlayerInventory:ScanAll()
    allTeleportsCache = nil

    -- Debug: check if data is loaded
    if QR.debugMode then
        local dataCount = 0
        if QR.TeleportItemsData then
            for _ in pairs(QR.TeleportItemsData) do dataCount = dataCount + 1 end
        end
        QR:Debug(string_format("ScanAll - TeleportItemsData has %d entries", dataCount))

        local classSpellCount = 0
        if QR.ClassTeleportSpells then
            for _ in pairs(QR.ClassTeleportSpells) do classSpellCount = classSpellCount + 1 end
        end
        QR:Debug(string_format("ScanAll - ClassTeleportSpells has %d entries", classSpellCount))
    end

    self:ScanBags()
    self:ScanEquipped()
    self:ScanToys()
    self:ScanSpells()

    if QR.debugMode then
        local itemCount, toyCount, spellCount = 0, 0, 0
        for _ in pairs(self.teleportItems) do itemCount = itemCount + 1 end
        for _ in pairs(self.toys) do toyCount = toyCount + 1 end
        for _ in pairs(self.spells) do spellCount = spellCount + 1 end
        QR:Debug(string_format("Found %d items, %d toys, %d spells", itemCount, toyCount, spellCount))
    end

    return {
        items = self.teleportItems,
        toys = self.toys,
        spells = self.spells,
    }
end

-------------------------------------------------------------------------------
-- Query Methods
-------------------------------------------------------------------------------

--- Force rescan command
SLASH_QRSCAN1 = "/qrscan"
SlashCmdList["QRSCAN"] = function(msg)
    print("|cFF00FF00QuickRoute|r: Rescanning teleports...")
    local oldDebug = QR.debugMode
    QR.debugMode = true  -- Temporarily enable debug

    local success, err = pcall(function()
        QR.PlayerInventory:ScanAll()

        local all = QR.PlayerInventory:GetAllTeleports()
        local count = 0
        for id, entry in pairs(all) do
            count = count + 1
            local dataInfo = "NO DATA"
            if entry.data then
                dataInfo = string_format("name=%s, dest=%s, mapID=%s",
                    tostring(entry.data.name),
                    tostring(entry.data.destination),
                    tostring(entry.data.mapID))
            end
            print(string_format("  [%d] %s: %s", id, entry.sourceType or "?", dataInfo))
        end
        print(string_format("|cFF00FF00QuickRoute|r: Total %d teleports found", count))
    end)

    QR.debugMode = oldDebug  -- Always restore
    if not success then
        print("|cFFFF0000QuickRoute ERROR:|r " .. tostring(err))
    end
end

--- Get all teleports as a flat table with sourceType added
-- Merges items, toys, and spells into a single table
-- @return table Flat table of all available teleports
function PlayerInventory:GetAllTeleports()
    if allTeleportsCache then return allTeleportsCache end

    local all = {}

    -- Add items with sourceType
    for id, entry in pairs(self.teleportItems) do
        local teleport = {
            id = id,
            data = entry.data,
            sourceType = "item",
        }
        if entry.isEquipped then
            teleport.sourceType = "equipped"
            teleport.slotID = entry.slotID
        else
            teleport.bagID = entry.bagID
            teleport.slot = entry.slot
        end
        all[id] = teleport
    end

    -- Add toys with sourceType
    for id, entry in pairs(self.toys) do
        all[id] = {
            id = id,
            data = entry.data,
            sourceType = "toy",
            isUsable = entry.isUsable,
        }
    end

    -- Add spells with sourceType
    for id, entry in pairs(self.spells) do
        all[id] = {
            id = id,
            data = entry.data,
            sourceType = "spell",
            isClass = entry.isClass,
            isMageTeleport = entry.isMageTeleport,
        }
    end

    allTeleportsCache = all
    return all
end

--- Check if the player has a specific teleport
-- @param id number The item/spell ID to check
-- @return boolean True if player has this teleport available
function PlayerInventory:HasTeleport(id)
    if self.teleportItems[id] then
        return true
    end
    if self.toys[id] then
        return true
    end
    if self.spells[id] then
        return true
    end
    return false
end

--- Get the total count of all available teleports
-- @return number Total count of items + toys + spells
function PlayerInventory:GetTeleportCount()
    local count = 0

    for _ in pairs(self.teleportItems) do
        count = count + 1
    end
    for _ in pairs(self.toys) do
        count = count + 1
    end
    for _ in pairs(self.spells) do
        count = count + 1
    end

    return count
end

--- Print a formatted debug list of all teleports
function PlayerInventory:PrintDebug()
    print("|cFF00FF00QuickRoute|r: Player Teleport Inventory")
    print("----------------------------------------")

    local count = 0

    -- Print items
    if next(self.teleportItems) then
        print("|cFFFFFF00Items:|r")
        for id, entry in pairs(self.teleportItems) do
            local location = entry.isEquipped and "equipped" or string_format("bag %d slot %d", entry.bagID, entry.slot)
            print(string_format("  [%d] %s (%s)", id, entry.data.name, location))
            count = count + 1
        end
    end

    -- Print toys
    if next(self.toys) then
        print("|cFFFFFF00Toys:|r")
        for id, entry in pairs(self.toys) do
            local usable = entry.isUsable and "|cFF00FF00usable|r" or "|cFFFF0000not usable|r"
            print(string_format("  [%d] %s (%s)", id, entry.data.name, usable))
            count = count + 1
        end
    end

    -- Print spells
    if next(self.spells) then
        print("|cFFFFFF00Spells:|r")
        for id, entry in pairs(self.spells) do
            local spellType = entry.isMageTeleport and "mage" or "class"
            print(string_format("  [%d] %s (%s)", id, entry.data.name, spellType))
            count = count + 1
        end
    end

    print("----------------------------------------")
    print(string_format("|cFF00FF00Total:|r %d teleport methods available", count))
end

-------------------------------------------------------------------------------
-- Event Handling
-------------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
PlayerInventory.eventFrame = eventFrame
local debounceTimer = nil

-- Ordinary loot still needs a bag scan, but unchanged teleport options do not
-- require rebuilding every travel connection. Compare the flat scan records;
-- their destination data references are shared with the static data tables.
local function SameTeleports(before, after)
    for id, entry in pairs(before) do
        local other = after[id]
        if not other then return false end
        for key, value in pairs(entry) do
            local newValue = other[key]
            if issecretvalue and (issecretvalue(value) or issecretvalue(newValue)) then return false end
            if value ~= newValue then return false end
        end
        for key in pairs(other) do
            if entry[key] == nil then return false end
        end
    end
    for id in pairs(after) do
        if not before[id] then return false end
    end
    return true
end

-- Events that should trigger a rescan
eventFrame:RegisterEvent("BAG_UPDATE")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("TOYS_UPDATED")
eventFrame:RegisterEvent("SPELLS_CHANGED")
eventFrame:RegisterEvent("SKILL_LINES_CHANGED")

--- The scan the debounce timer runs. Also called from the leave-combat callback
-- below, for the case where the timer landed mid-fight and postponed it.
function PlayerInventory:RunDeferredScan()
    PlayerInventory.pendingScan = false
    PlayerInventory.scanDeferredByCombat = false
    -- What the graph was built against, besides the teleports themselves. A
    -- change here has to rebuild; an unchanged signature means the comparison
    -- below is the whole story.
    local capabilities = QR.PlayerInfo and QR.PlayerInfo:CapabilitySignature()
    local force = capabilities ~= PlayerInventory.graphCapabilities

    -- Skip scan if addon not fully initialized yet
    if not QR.db then return end
    -- Recorded only now: stored above, it would be consumed by a scan that did
    -- not run, and the change it described would never force a rebuild.
    PlayerInventory.graphCapabilities = capabilities

    -- Perform the scan
    local before = not force and PlayerInventory:GetAllTeleports()
    PlayerInventory:ScanAll()
    local changed = force or not SameTeleports(before, PlayerInventory:GetAllTeleports())

    -- Notify PathCalculator if it exists. The combat branch is a backstop: the
    -- callers below only reach here out of combat, but a fight can start
    -- between that check and this line, and a rebuild is the expensive part.
    if changed and QR.PathCalculator and QR.PathCalculator.OnInventoryChanged then
        if InCombatLockdown() then
            QR.PathCalculator.graphDirty = true
            QR.PathCalculator.dirtyReason = "inventory"
        else
            QR.PathCalculator:OnInventoryChanged()
        end
    end

    if QR.debugMode then
        local count = PlayerInventory:GetTeleportCount()
        QR:Debug(string_format("Inventory updated (%d teleports)", count))
    end
end

--- Register the leave-combat callback. Called from Initialize rather than file
-- scope: QR:RegisterCombatCallback lives in QuickRoute.lua, which the .toc
-- loads after this file.
function PlayerInventory:RegisterCombatCallback()
    if self.combatCallbackRegistered or not QR.RegisterCombatCallback then return end
    self.combatCallbackRegistered = true
    QR:RegisterCombatCallback(nil, function()
        if PlayerInventory.scanDeferredByCombat then
            PlayerInventory:RunDeferredScan()
        end
    end)
end

eventFrame:SetScript("OnEvent", function(self, event, ...)
    -- Every event except BAG_UPDATE used to force a full graph rebuild here,
    -- on the grounds that it might have changed something the teleport
    -- comparison cannot see. SPELLS_CHANGED fires constantly for reasons that
    -- have nothing to do with travel, and each firing cost a rebuild of the
    -- whole graph plus a route for every tracked quest -- measured at 44 ms in
    -- one frame with 51 teleports and 25 quests tracked, which is a visible
    -- stutter and the one players reported.
    --
    -- What that force protected is now stated instead of assumed: the teleport
    -- set is compared entry by entry, and PlayerInfo:CapabilitySignature covers
    -- the rest of what CanUseTeleport reads -- faction, class, race,
    -- Engineering. Equipment changes reach the comparison because an equipped
    -- teleport carries its slot in the entry.
    --
    -- The build also gates flight edges on TravelRequirements:Check, and an
    -- edge it rejects is absent from the graph rather than filtered at search
    -- time. What that check reads for a flight edge is whether the flight
    -- master is discovered, plus faction on the four edges in TravelTransitions
    -- that carry a requirement at all -- faction is in the signature, and
    -- discovery is covered by the frame in PathCalculator that marks the graph
    -- dirty on TAXIMAP_OPENED, TAXI_NODE_STATUS_CHANGED and the zone events.
    -- Discovering a flight master means talking to one, which opens that map.
    -- A learned or unlearned spell is the only thing that changes a cast time.
    if event == "SPELLS_CHANGED" and QR.TravelTime then
        QR.TravelTime.castTimeBySpell = nil
    end

    -- A deferred scan is normally run by the leave-combat callback. If that
    -- never arrives -- a reload or a logout while fighting ends the fight
    -- without PLAYER_REGEN_ENABLED reaching this session -- pendingScan would
    -- stay set, and the guard below would then swallow every inventory event
    -- for the rest of the session. Releasing both flags lets this event arm a
    -- timer as usual, so the recovered scan is still debounced rather than run
    -- inside an event handler. The capability signature is compared when the
    -- scan finally runs, so a change made during the fight is still noticed.
    if PlayerInventory.scanDeferredByCombat and not InCombatLockdown() then
        PlayerInventory.scanDeferredByCombat = false
        PlayerInventory.pendingScan = false
    end
    if event == "SKILL_LINES_CHANGED" and QR.PlayerInfo then
        QR.PlayerInfo:InvalidateCache()
    end
    -- Debounce rapid events with a 0.5 second timer
    if PlayerInventory.pendingScan then
        return
    end

    PlayerInventory.pendingScan = true

    -- Cancel any existing timer
    if debounceTimer then
        debounceTimer:Cancel()
        debounceTimer = nil
    end

    -- Set a new timer
    if C_Timer and C_Timer.NewTimer then
        debounceTimer = C_Timer.NewTimer(DEBOUNCE_DELAY, function()
            -- Bags, spells and cooldowns churn constantly during a fight, and
            -- scanning them walks every bag slot and every known teleport. Leaving
            -- pendingScan set makes the rest of the fight's events fold into this
            -- one deferred scan, which the leave-combat callback then runs.
            if InCombatLockdown() then
                PlayerInventory.scanDeferredByCombat = true
                return
            end
            PlayerInventory:RunDeferredScan()
        end)
    else
        PlayerInventory:RunDeferredScan()
    end
end)

-------------------------------------------------------------------------------
-- Slash Command
-------------------------------------------------------------------------------

SLASH_QRINV1 = "/qrinv"
SlashCmdList["QRINV"] = function(msg)
    if QR.MainFrame then
        QR.MainFrame:Toggle("teleports", "slash-qrinv")
    else
        PlayerInventory:ScanAll()
        PlayerInventory:PrintDebug()
    end
end
