local T, QR, MockWoW = ...

local function Isolated(fn)
    MockWoW:Reset()
    QR.PlayerInfo:InvalidateCache()
    local saved = {}
    local function set(owner, key, value)
        saved[#saved + 1] = { owner, key, owner[key] }
        owner[key] = value
    end
    local ok, err = pcall(fn, set)
    for i = #saved, 1, -1 do
        local entry = saved[i]
        entry[1][entry[2]] = entry[3]
    end
    MockWoW:Reset()
    QR.PlayerInfo:InvalidateCache()
    QR.PlayerInventory:ScanAll()
    if not ok then error(err) end
end

local function Find(entries, id)
    for _, entry in ipairs(entries or {}) do
        if entry.id == id then return entry end
    end
end

T:run("Live teleports: modern spellbook ownership agrees in TeleportPanel and MiniTeleportPanel facade", function(t)
    Isolated(function(set)
        MockWoW.config.playerClass = "MAGE"
        set(_G, "C_SpellBook", { IsSpellKnown = function(id) return id == 3561 end })
        set(_G, "IsSpellKnown", function() return false end)
        QR.PlayerInfo:InvalidateCache()
        QR.PlayerInventory:ScanAll()
        t:assertNotNil(QR.PlayerInventory.spells[3561], "Retail spellbook detects the known Stormwind teleport")
        local entry = Find(QR.TeleportPanel:CollectAllTeleports(), 3561)
        t:assertEqual("STATUS_READY", entry and entry.status.key,
            "The Teleport Atlas recognizes the same spell without the legacy API")
        QR.MiniTeleportPanel:Show()
        t:assertTrue(QR.TeleportPanel.isShowing, "MiniTeleportPanel facade opens standalone Teleport Atlas")
        QR.MiniTeleportPanel:Hide()
        t:assertFalse(QR.TeleportPanel.isShowing, "MiniTeleportPanel facade closes standalone Teleport Atlas")
    end)
end)

local function Clock(set)
    local now, timers = 1000, {}
    set(_G, "GetTime", function() return now end)
    set(C_Timer, "NewTimer", function(delay, callback)
        local timer = { deadline = now + delay, callback = callback }
        function timer:Cancel() self.cancelled = true end
        timers[#timers + 1] = timer
        return timer
    end)
    return function(seconds)
        now = now + seconds
        local due = timers
        timers = {}
        for _, timer in ipairs(due) do
            if not timer.cancelled then
                if timer.deadline <= now then timer.callback()
                else timers[#timers + 1] = timer end
            end
        end
    end
end

local function ResetObserver(set)
    local tracker = QR.CooldownTracker
    for _, key in ipairs({ "listeners", "observedCooldowns" }) do set(tracker, key, {}) end
    for _, key in ipairs({ "eventFrame", "refreshTimer", "expiryTimer", "expiryDeadline",
        "notifying", "forceRefresh" }) do set(tracker, key, nil) end
    return tracker
end

T:run("Live teleports: one observer debounces cooldown events and refreshes at expiry", function(t)
    Isolated(function(set)
        local advance = Clock(set)
        local tracker = ResetObserver(set)
        local active, refreshes, queries = true, 0, 0
        set(QR.PlayerInventory, "GetAllTeleports", function()
            queries = queries + 1
            return { [140192] = { sourceType = "toy", data = QR.TeleportItemsData[140192] } }
        end)
        tracker:RegisterListener({}, function() refreshes = refreshes + 1 end, function() return active end)
        tracker:WatchActiveCooldowns()
        refreshes, queries = 0, 0
        local event = tracker.eventFrame:GetScript("OnEvent")
        MockWoW.config.itemCooldowns[140192] = { start = 1000, duration = 20, enable = 1 }
        event(tracker.eventFrame, "SPELL_UPDATE_COOLDOWN")
        event(tracker.eventFrame, "BAG_UPDATE_COOLDOWN")
        t:assertEqual(0, refreshes, "A cooldown event burst waits for one deferred update")
        advance(0.2)
        t:assertEqual(1, refreshes, "The event burst produces one changed-state refresh")
        t:assertEqual(1, queries, "The event burst scans the owned inventory once")
        event(tracker.eventFrame, "SPELL_UPDATE_COOLDOWN")
        advance(0.2)
        t:assertEqual(1, refreshes, "Unchanged cooldowns do not rebuild any UI")
        advance(20)
        t:assertEqual(2, refreshes, "Cooldown expiry refreshes readiness without another game event")
        active = false
        queries = 0
        event(tracker.eventFrame, "SPELL_UPDATE_COOLDOWN")
        advance(0.2)
        t:assertEqual(0, queries, "Hidden views do not scan cooldowns")
    end)
end)

T:run("Live teleports: usable filter removes a cooldown and restores it on expiry", function(t)
    Isolated(function(set)
        local advance = Clock(set)
        local tracker = ResetObserver(set)
        MockWoW.config.ownedToys[140192] = true
        QR.PlayerInventory:ScanAll()
        local panel = QR.TeleportPanel
        set(panel, "isShowing", true)
        set(panel, "initialized", false)
        set(panel, "availabilityFilter", "usable")
        set(panel, "currentFilter", "All")
        set(panel, "searchText", "")
        for _, key in ipairs({ "teleportRows", "rowPool", "iconButtons", "cardPool", "cards" }) do
            set(panel, key, {})
        end
        set(panel, "frame", nil)
        set(panel, "sortedTeleports", {})
        panel:CreateContent(CreateFrame("Frame"))
        panel:Initialize()
        panel.availabilityFilter = "usable"
        panel:RefreshList()
        t:assertNotNil(Find(panel.sortedTeleports, 140192), "An off-cooldown owned toy is visible in usable")
        local event = tracker.eventFrame:GetScript("OnEvent")
        MockWoW.config.itemCooldowns[140192] = { start = 1000, duration = 20, enable = 1 }
        event(tracker.eventFrame, "BAG_UPDATE_COOLDOWN")
        advance(0.2)
        t:assertNil(Find(panel.sortedTeleports, 140192), "A newly used toy leaves the usable list automatically")
        advance(20)
        t:assertNotNil(Find(panel.sortedTeleports, 140192), "The toy returns when the cooldown expires")
        MockWoW.config.inCombatLockdown = true
        MockWoW.config.itemCooldowns[140192] = { start = 1020, duration = 20, enable = 1 }
        event(tracker.eventFrame, "BAG_UPDATE_COOLDOWN")
        advance(0.2)
        t:assertNotNil(Find(panel.sortedTeleports, 140192), "Combat does not rebuild secure activation rows")
        MockWoW.config.inCombatLockdown = false
        event(tracker.eventFrame, "PLAYER_REGEN_ENABLED")
        advance(0.2)
        t:assertNil(Find(panel.sortedTeleports, 140192), "Deferred state catches up after combat")
        panel.frame:Hide()
    end)
end)

T:run("Live teleports: WorldMapIntegration resolves garrison choices and rejects the other faction", function(t)
    Isolated(function()
        MockWoW.config.ownedToys[110560] = true
        MockWoW.config.playerFaction = "Alliance"
        QR.PlayerInfo:InvalidateCache()
        QR.PlayerInventory:ScanAll()
        local entry = Find(QR.WorldMapIntegration:FindTeleportsForMap(582), 110560)
        t:assertNotNil(entry, "Garrison Hearthstone appears for the resolved Lunarfall destination")
        if entry then
            t:assertEqual(582, entry.data.mapID, "The flyout uses the selected landing map")
            t:assertFalse(entry.data.isDynamic, "The selected landing is resolved")
        end
        for _, candidate in ipairs(QR.WorldMapIntegration:FindTeleportsForMap(525)) do
            t:assertFalse(candidate.data.mapID == 525,
                "An Alliance player never gets the Horde Frostwall landing")
        end
    end)
end)

T:run("Live teleports: WorldMapIntegration honors activation zone restrictions", function(t)
    Isolated(function(set)
        MockWoW.config.ownedToys[95567] = true
        set(C_ToyBox, "IsToyUsable", function() return true end)
        set(QR.PlayerInventory, "GetAllTeleports", function()
            return { [95567] = { sourceType = "toy", data = {
                name = "Kirin Tor Beacon", mapID = 504, x = 0.5, y = 0.5,
                usableOnMaps = { 504 },
            } } }
        end)
        set(QR.PlayerInfo, "IsOnAnyMap", function() return false end)
        t:assertNil(Find(QR.WorldMapIntegration:FindTeleportsForMap(504), 95567),
            "The beacon is not offered from outside the Isle of Thunder")
        set(QR.PlayerInfo, "IsOnAnyMap", function() return true end)
        t:assertNotNil(Find(QR.WorldMapIntegration:FindTeleportsForMap(504), 95567),
            "The beacon remains available inside its activation zone")
    end)
end)

local function MapViews(set)
    local map = CreateFrame("Frame")
    map.mapID = 627
    function map:GetMapID() return self.mapID end
    function map:SetMapID(id) self.mapID = id end
    set(_G, "WorldMapFrame", map)
    local wmi = QR.WorldMapIntegration
    set(wmi, "initialized", false)
    set(wmi, "button", nil)
    set(wmi, "flyout", nil)
    set(wmi, "currentMapID", nil)
    set(wmi, "rows", {})
    set(wmi, "overlayButtons", {})
    wmi:Initialize()
    map:Show()
    wmi:ShowFlyout()
    wmi:UpdateForMap(627)
    return map, wmi
end

T:run("Live teleports: Atlas and WorldMap flyout follow shared cooldown expiry", function(t)
    Isolated(function(set)
        local advance = Clock(set)
        local tracker = ResetObserver(set)
        MockWoW.config.ownedToys[140192] = true
        QR.PlayerInventory:ScanAll()
        local panel = QR.TeleportPanel
        set(panel, "initialized", false)
        panel:Initialize()
        panel:Show()
        local map, wmi = MapViews(set)
        tracker:WatchActiveCooldowns()
        local event = tracker.eventFrame:GetScript("OnEvent")
        MockWoW.config.itemCooldowns[140192] = { start = 1000, duration = 20, enable = 1 }
        event(tracker.eventFrame, "BAG_UPDATE_COOLDOWN")
        advance(0.2)
        t:assertGreaterThan(#wmi.overlayButtons, 0, "Flyout shows activation overlays")
        advance(20)
        local entry = Find(panel.sortedTeleports, 140192)
        t:assertEqual("STATUS_READY", entry and entry.status.key, "Atlas shows toy ready after cooldown expiry")
        wmi:HideFlyout()
        panel:Hide()
        map:Hide()
    end)
end)

T:run("Live teleports: reopening the map flyout restores activation overlays", function(t)
    Isolated(function(set)
        ResetObserver(set)
        MockWoW.config.ownedToys[140192] = true
        QR.PlayerInventory:ScanAll()
        local map, wmi = MapViews(set)
        wmi:UpdateForMap(627)
        t:assertGreaterThan(#wmi.overlayButtons, 0, "First flyout open has clickable teleport icons")
        wmi:HideFlyout()
        t:assertEqual(0, #wmi.overlayButtons, "Closing the flyout releases its activation overlays")
        wmi:ShowFlyout()
        wmi:UpdateForMap(627)
        t:assertGreaterThan(#wmi.overlayButtons, 0, "Reopening the flyout rebuilds clickable icons")
        wmi:HideFlyout()
        map:Hide()
    end)
end)
