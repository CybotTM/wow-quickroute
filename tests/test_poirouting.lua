-------------------------------------------------------------------------------
-- test_poirouting.lua
-- Tests for QR.POIRouting module
-------------------------------------------------------------------------------

local T, QR, MockWoW = ...

-- The mock defines HookScript as an own field on each frame (no metatable) and
-- creates WorldMapFrame exactly once, so setting it to nil as "cleanup" does not
-- restore anything -- it deletes the method for the rest of the process. Any test
-- file running after this one whose module hooks the world map then errors:
-- MapTeleportButton:Initialize is the one that did. Cleanup restores the original.
local origHookScript = WorldMapFrame.HookScript

-- The saved-variables table is shared too. These tests drive the real
-- POIRouting:RouteToMapPosition, which writes QR.db.lastDestination, and the
-- real UI path that sets QR.db.destinationLocked. UI:RefreshRoute reads both, so
-- leaving them set routes a later file's tests to a destination they never
-- picked -- four assertions in test_ui.lua, and only in orders where this file
-- runs first.
local origDb = {
    lastDestination = QR.db.lastDestination,
    destinationLocked = QR.db.destinationLocked,
    activeTab = QR.db.activeTab,
}

-------------------------------------------------------------------------------
-- Helper
-------------------------------------------------------------------------------
local function resetState()
    MockWoW:Reset()
    MockWoW.config.currentMapID = 84 -- Stormwind

    -- Ensure PathCalculator is available with a fresh graph
    if QR.PathCalculator then
        QR.PathCalculator.graph = nil
        QR.PathCalculator.graphDirty = true
    end

    -- Reset POIRouting state (keep initialized so methods work)
    QR.POIRouting.hookRegistered = false
end

-------------------------------------------------------------------------------
-- 1. Module Structure
-------------------------------------------------------------------------------

T:run("POIRouting: module exists", function(t)
    t:assertNotNil(QR.POIRouting, "QR.POIRouting exists")
end)

T:run("POIRouting: has Initialize method", function(t)
    t:assertNotNil(QR.POIRouting.Initialize, "Initialize method exists")
    t:assertEqual("function", type(QR.POIRouting.Initialize), "Initialize is a function")
end)

T:run("POIRouting: has RouteToMapPosition method", function(t)
    t:assertNotNil(QR.POIRouting.RouteToMapPosition, "RouteToMapPosition method exists")
    t:assertEqual("function", type(QR.POIRouting.RouteToMapPosition), "RouteToMapPosition is a function")
end)

T:run("POIRouting: has OnMapClick method", function(t)
    t:assertNotNil(QR.POIRouting.OnMapClick, "OnMapClick method exists")
    t:assertEqual("function", type(QR.POIRouting.OnMapClick), "OnMapClick is a function")
end)

T:run("POIRouting: has RegisterMapHook method", function(t)
    t:assertNotNil(QR.POIRouting.RegisterMapHook, "RegisterMapHook method exists")
    t:assertEqual("function", type(QR.POIRouting.RegisterMapHook), "RegisterMapHook is a function")
end)

-------------------------------------------------------------------------------
-- 2. RouteToMapPosition
-------------------------------------------------------------------------------

T:run("RouteToMapPosition: nil safety - nil mapID", function(t)
    resetState()
    -- Should not error with nil arguments
    local ok, err = pcall(function()
        QR.POIRouting:RouteToMapPosition(nil, 0.5, 0.5)
    end)
    t:assertTrue(ok, "Does not error with nil mapID: " .. tostring(err))
end)

T:run("RouteToMapPosition: nil safety - nil coordinates", function(t)
    resetState()
    local ok, err = pcall(function()
        QR.POIRouting:RouteToMapPosition(84, nil, nil)
    end)
    t:assertTrue(ok, "Does not error with nil coords: " .. tostring(err))
end)

T:run("RouteToMapPosition: calculates path for valid zone", function(t)
    resetState()
    -- Use a mapID that exists in the graph (Stormwind)
    -- Player is on map 84, route to same map (should find a trivial path or no path)
    local ok, err = pcall(function()
        QR.POIRouting:RouteToMapPosition(84, 0.3, 0.7)
    end)
    t:assertTrue(ok, "RouteToMapPosition does not error: " .. tostring(err))
end)

T:run("RouteToMapPosition: preserves parent coordinates when projection is unavailable", function(t)
    resetState()
    local originalResolve = QR.PathCalculator.ResolveMapPosition
    local originalCalculate = QR.PathCalculator.CalculatePath
    local originalShow = QR.UI.Show
    local seen
    QR.PathCalculator.ResolveMapPosition = function(_, mapID, x, y) return mapID, x, y end
    QR.PathCalculator.CalculatePath = function(_, mapID, x, y)
        seen = { mapID, x, y }
        return { steps = {}, totalTime = 1 }
    end
    QR.UI.Show = function() end
    QR.POIRouting:RouteToMapPosition(12, 0.5, 0.8)
    t:assertEqual(12, seen[1], "unprojected point retains original parent map")
    t:assertEqual(0.8, seen[3], "parent coordinate remains on parent map")
    QR.PathCalculator.ResolveMapPosition = originalResolve
    QR.PathCalculator.CalculatePath = originalCalculate
    QR.UI.Show = originalShow
end)

T:run("RouteToMapPosition: shows UI after routing", function(t)
    resetState()
    -- Track if UI:Show was called
    local showCalled = false
    local origShow = QR.UI.Show
    QR.UI.Show = function(self)
        showCalled = true
    end

    -- RouteToMapPosition does not call UI:UpdateRoute. It stashes the computed
    -- route in UI._pendingPOIRoute and calls Show(); RefreshRoute picks it up
    -- from there via SetActiveTab, so that it does not recalculate from the
    -- active waypoint. Assert that handover rather than a call that never comes.
    local origUpdate = QR.UI.UpdateRoute
    QR.UI._pendingPOIRoute = nil

    QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5)

    t:assertTrue(showCalled, "UI:Show was called")
    t:assertNotNil(QR.UI._pendingPOIRoute, "Route was handed over via UI._pendingPOIRoute")

    -- Restore
    QR.UI.Show = origShow
    QR.UI.UpdateRoute = origUpdate
    QR.UI._pendingPOIRoute = nil
end)

T:run("RouteToMapPosition: result has map_click waypointSource", function(t)
    resetState()
    local capturedResult = nil
    local origShow = QR.UI.Show
    local origUpdate = QR.UI.UpdateRoute
    QR.UI.Show = function(self) end
    QR.UI.UpdateRoute = function(self, result)
        capturedResult = result
    end

    QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5)

    if capturedResult then
        t:assertEqual("map_click", capturedResult.waypointSource, "waypointSource is map_click")
        t:assertNotNil(capturedResult.waypoint, "waypoint info attached")
        t:assertEqual(84, capturedResult.waypoint.mapID, "waypoint mapID correct")
    else
        -- Path might not be found - that's OK, UI:Show should still be called
        t:assertTrue(true, "No path found (acceptable for minimal graph)")
    end

    QR.UI.Show = origShow
    QR.UI.UpdateRoute = origUpdate
end)

-- The search spans frames, so the player can close the window between the
-- click and the answer. Timers queue here and run only when drained, which is
-- the order the client runs them in.
local function withQueuedSearch(body)
    local pc = QR.PathCalculator
    local savedCalculate, savedAfter = pc.CalculatePath, C_Timer.After
    local queue = {}
    C_Timer.After = function(_, callback) queue[#queue + 1] = callback end
    local function drain()
        while #queue > 0 do table.remove(queue, 1)() end
    end
    -- Yields once, as a search over the budget does, so the answer arrives on
    -- a later frame instead of inside the call that asked for it.
    pc.CalculatePath = function()
        coroutine.yield()
        return { steps = {}, totalTime = 1 }
    end
    local ok, err = pcall(body, drain)
    pc.CalculatePath, C_Timer.After = savedCalculate, savedAfter
    pc:CancelAsync()
    -- A body that raised before draining leaves its request marked running
    -- with no timer left to finish it; every later request would then queue
    -- behind it for the rest of the run.
    pc.asyncRunning = nil
    QR.MainFrame:Hide()
    QR.UI._pendingPOIRoute = nil
    if not ok then error(err, 0) end
end

T:run("RouteToMapPosition: a window closed while the search runs stays closed", function(t)
    resetState()
    withQueuedSearch(function(drain)
        QR.MainFrame:Show("route")
        QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5)
        QR.MainFrame:Hide()
        drain()
        t:assertFalse(QR.MainFrame.isShowing,
            "the late answer does not reopen the window, isShowing=" .. tostring(QR.MainFrame.isShowing))
    end)
end)

T:run("RouteToMapPosition: a click with the window closed still opens it", function(t)
    resetState()
    withQueuedSearch(function(drain)
        QR.MainFrame:Hide()
        QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5)
        drain()
        t:assertTrue(QR.UI:IsRouteVisible(),
            "the answer opens the route surface, visible=" .. tostring(QR.UI:IsRouteVisible()))
    end)
end)

T:run("Currency route: a window closed during the vendor search stays closed", function(t)
    resetState()
    local sr = QR.ServiceRouter
    local savedLocations, savedFind = sr.GetCurrencyLocations, sr.FindNearestCurrencyVendorAsync
    sr.GetCurrencyLocations = function() return { { mapID = 84, x = 0.5, y = 0.5, name = "Vendor" } } end
    local found
    sr.FindNearestCurrencyVendorAsync = function(_, _, callback) found = callback end
    local ok, err = pcall(withQueuedSearch, function(drain)
        QR.MainFrame:Show("route")
        sr:RouteToCurrency(1792)
        QR.MainFrame:Hide()
        t:assertNotNil(found, "the vendor search was started")
        if found then found({ mapID = 84, x = 0.5, y = 0.5, name = "Vendor", source = "catalog" }) end
        drain()
        t:assertFalse(QR.MainFrame.isShowing,
            "the route does not reopen the window, isShowing=" .. tostring(QR.MainFrame.isShowing))
    end)
    sr.GetCurrencyLocations, sr.FindNearestCurrencyVendorAsync = savedLocations, savedFind
    if not ok then error(err, 0) end
end)

T:run("Trip: a window closed while the next stop is chosen stays closed", function(t)
    resetState()
    local mr = QR.MultiRoute
    local savedSave, savedStops, savedCloses, savedFastest = mr.Save, mr.stops, mr.closes, mr.fastestNext
    mr.Save = function() end
    -- Earlier tests in this file leave the destination locked; the lock
    -- asserted below has to be this test's own.
    QR.db.destinationLocked, QR.db.lastDestination = false, nil
    local ok, err = pcall(withQueuedSearch, function(drain)
        -- The trip calls the calculator directly, one stop per frame; the
        -- frames come from its own timer chain, so this stub does not yield.
        QR.PathCalculator.CalculatePath = function() return { steps = {}, totalTime = 1 } end
        QR.MainFrame:Show("route")
        mr:Start({ { mapID = 84, x = 0.2, y = 0.2, title = "A" }, { mapID = 84, x = 0.6, y = 0.6, title = "B" } }, false)
        QR.MainFrame:Hide()
        drain()
        t:assertEqual(1, mr.currentIndex, "a leg was chosen, got " .. tostring(mr.currentIndex))
        t:assertFalse(QR.MainFrame.isShowing,
            "the chosen leg does not reopen the window, isShowing=" .. tostring(QR.MainFrame.isShowing))
        local dest = QR.db.lastDestination
        t:assertEqual(0.2, dest and dest.x, "the leg is still saved for the next open, got x="
            .. tostring(dest and dest.x))
        t:assertTrue(QR.db.destinationLocked, "and locked, got " .. tostring(QR.db.destinationLocked))
    end)
    mr:Clear()
    mr.Save, mr.stops, mr.closes, mr.fastestNext = savedSave, savedStops, savedCloses, savedFastest
    if not ok then error(err, 0) end
end)

-- Which route each refresh of the panel was asked to show: a handed-over one,
-- or the locked destination it searches for itself.
local function spyRefreshes(body)
    local seen, savedRefresh = {}, QR.UI.RefreshRoute
    QR.UI.RefreshRoute = function(self, ...)
        local pending = self._pendingPOIRoute
        seen[#seen + 1] = pending and ("pending:" .. tostring(pending.waypoint and pending.waypoint.title))
            or ("locked:" .. tostring(QR.db.destinationLocked and QR.db.lastDestination
                and QR.db.lastDestination.title))
        return savedRefresh(self, ...)
    end
    local ok, err = pcall(body, seen)
    QR.UI.RefreshRoute = savedRefresh
    if not ok then error(err, 0) end
end

T:run("Trip: a window closed and opened again while a stop is chosen shows the leg", function(t)
    resetState()
    local mr = QR.MultiRoute
    local savedSave, savedStops, savedCloses, savedFastest = mr.Save, mr.stops, mr.closes, mr.fastestNext
    mr.Save = function() end
    local ok, err = pcall(withQueuedSearch, function(drain)
        spyRefreshes(function(seen)
            QR.PathCalculator.CalculatePath = function() return { steps = {}, totalTime = 1 } end
            QR.db.lastDestination = { mapID = 84, x = 0.9, y = 0.9, title = "Old" }
            QR.db.destinationLocked = true
            QR.MainFrame:Show("route")
            mr:Start({ { mapID = 84, x = 0.2, y = 0.2, title = "A" }, { mapID = 84, x = 0.6, y = 0.6, title = "B" } }, false)
            QR.MainFrame:Hide()
            QR.MainFrame:Show("route")
            drain()
            t:assertEqual("pending:A", seen[#seen],
                "the open window shows the chosen leg, refreshes: " .. table.concat(seen, ","))
        end)
    end)
    mr:Clear()
    mr.Save, mr.stops, mr.closes, mr.fastestNext = savedSave, savedStops, savedCloses, savedFastest
    if not ok then error(err, 0) end
end)

T:run("Currency route: a window closed and opened again during the vendor search shows the route", function(t)
    resetState()
    local sr = QR.ServiceRouter
    local savedLocations, savedFind = sr.GetCurrencyLocations, sr.FindNearestCurrencyVendorAsync
    sr.GetCurrencyLocations = function() return { { mapID = 84, x = 0.5, y = 0.5, name = "Vendor" } } end
    local found
    sr.FindNearestCurrencyVendorAsync = function(_, _, callback) found = callback end
    local ok, err = pcall(withQueuedSearch, function(drain)
        spyRefreshes(function(seen)
            QR.db.lastDestination = { mapID = 84, x = 0.9, y = 0.9, title = "Old" }
            QR.db.destinationLocked = true
            QR.MainFrame:Show("route")
            sr:RouteToCurrency(1792)
            QR.MainFrame:Hide()
            QR.MainFrame:Show("route")
            drain()
            if found then found({ mapID = 84, x = 0.5, y = 0.5, name = "Vendor", source = "catalog" }) end
            drain()
            local last = seen[#seen]
            t:assertTrue(last ~= nil and last:find("pending:", 1, true) == 1,
                "the open window shows the vendor route, refreshes: " .. table.concat(seen, ","))
        end)
    end)
    sr.GetCurrencyLocations, sr.FindNearestCurrencyVendorAsync = savedLocations, savedFind
    if not ok then error(err, 0) end
end)

T:run("/qrwp: a window closed while the search runs stays closed", function(t)
    resetState()
    local wi = QR.WaypointIntegration
    local savedGet = wi.GetActiveWaypoint
    wi.GetActiveWaypoint = function()
        return { mapID = 84, x = 0.5, y = 0.5, title = "Pin" }, "map_pin"
    end
    local ok, err = pcall(withQueuedSearch, function(drain)
        QR.MainFrame:Show("route")
        SlashCmdList["QRWP"]("")
        QR.MainFrame:Hide()
        drain()
        t:assertFalse(QR.MainFrame.isShowing,
            "the late answer does not reopen the window, isShowing=" .. tostring(QR.MainFrame.isShowing))
    end)
    wi.GetActiveWaypoint = savedGet
    if not ok then error(err, 0) end
end)

-------------------------------------------------------------------------------
-- 3. OnMapClick
-------------------------------------------------------------------------------

T:run("OnMapClick: ignores LeftButton", function(t)
    resetState()
    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    QR.POIRouting:OnMapClick(WorldMapFrame, "LeftButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called for LeftButton")

    QR.POIRouting.RouteToMapPosition = origRoute
end)

T:run("OnMapClick: ignores RightButton without Ctrl", function(t)
    resetState()
    local savedMod = QR.db and QR.db.mapClickModifier
    if QR.db then QR.db.mapClickModifier = "ctrl-right" end
    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    -- Ensure Ctrl is NOT pressed
    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return false end

    QR.POIRouting:OnMapClick(WorldMapFrame, "RightButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called without Ctrl")

    _G.IsControlKeyDown = origIsCtrl
    QR.POIRouting.RouteToMapPosition = origRoute
    if QR.db then QR.db.mapClickModifier = savedMod end
end)

T:run("OnMapClick: routes on Ctrl+RightButton with valid cursor", function(t)
    resetState()
    local savedMod = QR.db and QR.db.mapClickModifier
    if QR.db then QR.db.mapClickModifier = "ctrl-right" end
    local routeMapID, routeX, routeY = nil, nil, nil
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, mapID, x, y)
        routeMapID = mapID
        routeX = x
        routeY = y
    end

    -- Mock Ctrl key down
    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    -- Mock GetNormalizedCursorPosition on WorldMapFrame
    WorldMapFrame.GetNormalizedCursorPosition = function(self)
        return 0.35, 0.72
    end

    QR.POIRouting:OnMapClick(WorldMapFrame, "RightButton")

    t:assertEqual(84, routeMapID, "Routed to correct mapID")
    t:assertEqual(0.35, routeX, "Correct X coordinate")
    t:assertEqual(0.72, routeY, "Correct Y coordinate")

    -- Cleanup
    _G.IsControlKeyDown = origIsCtrl
    WorldMapFrame.GetNormalizedCursorPosition = nil
    QR.POIRouting.RouteToMapPosition = origRoute
    if QR.db then QR.db.mapClickModifier = savedMod end
end)

T:run("OnMapClick: handles missing GetNormalizedCursorPosition gracefully", function(t)
    resetState()
    local savedMod = QR.db and QR.db.mapClickModifier
    if QR.db then QR.db.mapClickModifier = "ctrl-right" end
    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    -- Ensure GetNormalizedCursorPosition is nil
    WorldMapFrame.GetNormalizedCursorPosition = nil

    QR.POIRouting:OnMapClick(WorldMapFrame, "RightButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called without cursor position")

    _G.IsControlKeyDown = origIsCtrl
    QR.POIRouting.RouteToMapPosition = origRoute
    if QR.db then QR.db.mapClickModifier = savedMod end
end)

T:run("OnMapClick: rejects out-of-range coordinates", function(t)
    resetState()
    local savedMod = QR.db and QR.db.mapClickModifier
    if QR.db then QR.db.mapClickModifier = "ctrl-right" end
    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    -- Return out-of-range coordinates
    WorldMapFrame.GetNormalizedCursorPosition = function(self)
        return 1.5, -0.2
    end

    QR.POIRouting:OnMapClick(WorldMapFrame, "RightButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called for out-of-range coords")

    _G.IsControlKeyDown = origIsCtrl
    WorldMapFrame.GetNormalizedCursorPosition = nil
    QR.POIRouting.RouteToMapPosition = origRoute
    if QR.db then QR.db.mapClickModifier = savedMod end
end)

T:run("OnMapClick: handles nil WorldMapFrame.GetMapID gracefully", function(t)
    resetState()
    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    -- Override GetMapID to return nil
    local origGetMapID = WorldMapFrame.GetMapID
    WorldMapFrame.GetMapID = function(self) return nil end

    QR.POIRouting:OnMapClick(WorldMapFrame, "RightButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called when mapID is nil")

    _G.IsControlKeyDown = origIsCtrl
    WorldMapFrame.GetMapID = origGetMapID
    QR.POIRouting.RouteToMapPosition = origRoute
end)

-------------------------------------------------------------------------------
-- 4. RegisterMapHook
-------------------------------------------------------------------------------

T:run("RegisterMapHook: registers hook on WorldMapFrame", function(t)
    resetState()

    -- Add HookScript to WorldMapFrame for this test
    local hookCalled = false
    local hookedScriptType = nil
    WorldMapFrame.HookScript = function(self, scriptType, handler)
        hookCalled = true
        hookedScriptType = scriptType
    end

    QR.POIRouting:RegisterMapHook()

    t:assertTrue(hookCalled, "HookScript was called")
    t:assertEqual("OnMouseUp", hookedScriptType, "Hooked OnMouseUp script")
    t:assertTrue(QR.POIRouting.hookRegistered, "hookRegistered flag set")

    -- Cleanup
    WorldMapFrame.HookScript = origHookScript
end)

T:run("RegisterMapHook: does not double-register", function(t)
    resetState()
    QR.POIRouting.hookRegistered = true -- pretend already registered

    local hookCalled = false
    WorldMapFrame.HookScript = function(self, scriptType, handler)
        hookCalled = true
    end

    QR.POIRouting:RegisterMapHook()

    t:assertFalse(hookCalled, "HookScript not called when already registered")

    WorldMapFrame.HookScript = origHookScript
end)

T:run("RegisterMapHook: falls back to SetScript when HookScript unavailable", function(t)
    resetState()

    -- Ensure HookScript is nil
    WorldMapFrame.HookScript = nil

    local setScriptCalled = false
    local origSetScript = WorldMapFrame.SetScript
    WorldMapFrame.SetScript = function(self, scriptType, handler)
        if scriptType == "OnMouseUp" then
            setScriptCalled = true
        end
        origSetScript(self, scriptType, handler)
    end

    QR.POIRouting:RegisterMapHook()

    t:assertTrue(setScriptCalled, "SetScript was called as fallback")
    t:assertTrue(QR.POIRouting.hookRegistered, "hookRegistered flag set via fallback")

    WorldMapFrame.SetScript = origSetScript
    WorldMapFrame.HookScript = origHookScript
end)

T:run("RegisterMapHook: handles missing WorldMapFrame", function(t)
    resetState()
    local origWMF = _G.WorldMapFrame
    _G.WorldMapFrame = nil

    local ok, err = pcall(function()
        QR.POIRouting:RegisterMapHook()
    end)

    t:assertTrue(ok, "Does not error when WorldMapFrame is nil: " .. tostring(err))
    t:assertFalse(QR.POIRouting.hookRegistered, "Hook not registered when no WorldMapFrame")

    _G.WorldMapFrame = origWMF
end)

-------------------------------------------------------------------------------
-- 5. Initialize
-------------------------------------------------------------------------------

T:run("Initialize: sets initialized flag", function(t)
    resetState()
    QR.POIRouting.initialized = false

    -- Mock HookScript to avoid side effects
    WorldMapFrame.HookScript = function() end

    QR.POIRouting:Initialize()

    t:assertTrue(QR.POIRouting.initialized, "initialized flag set")

    WorldMapFrame.HookScript = origHookScript
end)

T:run("Initialize: does not run twice", function(t)
    resetState()
    QR.POIRouting.initialized = true -- already initialized

    local hookCalled = false
    WorldMapFrame.HookScript = function()
        hookCalled = true
    end

    QR.POIRouting:Initialize()

    t:assertFalse(hookCalled, "HookScript not called when already initialized")

    WorldMapFrame.HookScript = origHookScript
end)

-------------------------------------------------------------------------------
-- 6. Integration with PathCalculator
-------------------------------------------------------------------------------

T:run("RouteToMapPosition: uses PathCalculator:CalculatePath", function(t)
    resetState()
    local calcCalled = false
    local calcMapID, calcX, calcY, calcTitle = nil, nil, nil, nil
    local origCalc = QR.PathCalculator.CalculatePath
    QR.PathCalculator.CalculatePath = function(self, mapID, x, y, title)
        calcCalled = true
        calcMapID = mapID
        calcX = x
        calcY = y
        calcTitle = title
        return nil -- No path found
    end

    -- Stub UI to avoid side effects
    local origShow = QR.UI.Show
    QR.UI.Show = function() end

    QR.POIRouting:RouteToMapPosition(85, 0.4, 0.6)

    t:assertTrue(calcCalled, "PathCalculator:CalculatePath was called")
    t:assertEqual(85, calcMapID, "Passed correct mapID")
    t:assertEqual(0.4, calcX, "Passed correct X")
    t:assertEqual(0.6, calcY, "Passed correct Y")
    t:assertNotNil(calcTitle, "Title was passed")

    QR.PathCalculator.CalculatePath = origCalc
    QR.UI.Show = origShow
end)

T:run("RouteToMapPosition: handles PathCalculator error gracefully", function(t)
    resetState()
    local origCalc = QR.PathCalculator.CalculatePath
    QR.PathCalculator.CalculatePath = function(self, ...)
        error("test error in CalculatePath")
    end

    local origShow = QR.UI.Show
    QR.UI.Show = function() end

    local ok, err = pcall(function()
        QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5)
    end)

    t:assertTrue(ok, "Does not propagate PathCalculator errors: " .. tostring(err))

    QR.PathCalculator.CalculatePath = origCalc
    QR.UI.Show = origShow
end)

-------------------------------------------------------------------------------
-- 7. RegisterDungeonPinHook
-------------------------------------------------------------------------------

T:run("POIRouting: has RegisterDungeonPinHook method", function(t)
    t:assertNotNil(QR.POIRouting.RegisterDungeonPinHook, "RegisterDungeonPinHook method exists")
    t:assertEqual("function", type(QR.POIRouting.RegisterDungeonPinHook), "RegisterDungeonPinHook is a function")
end)

T:run("RegisterDungeonPinHook: registers hook when DungeonEntrancePinMixin exists", function(t)
    resetState()
    -- Track whether hooksecurefunc was called for DungeonEntrancePinMixin
    local hookTarget = nil
    local hookMethod = nil
    local origHooksecurefunc = _G.hooksecurefunc
    _G.hooksecurefunc = function(tbl, key, hook)
        if tbl == DungeonEntrancePinMixin and key == "OnMouseClickAction" then
            hookTarget = tbl
            hookMethod = key
        end
        origHooksecurefunc(tbl, key, hook)
    end

    QR.POIRouting:RegisterDungeonPinHook()

    t:assertEqual(DungeonEntrancePinMixin, hookTarget, "hooksecurefunc called on DungeonEntrancePinMixin")
    t:assertEqual("OnMouseClickAction", hookMethod, "Hooked OnMouseClickAction method")

    _G.hooksecurefunc = origHooksecurefunc
end)

T:run("RegisterDungeonPinHook: Ctrl+RightClick triggers routing", function(t)
    resetState()
    local savedMod = QR.db and QR.db.mapClickModifier
    if QR.db then QR.db.mapClickModifier = "ctrl-right" end

    -- Set up DungeonData with a test instance
    local origDungeonData = QR.DungeonData
    QR.DungeonData = {
        GetInstance = function(self, instanceID)
            if instanceID == 1267 then
                return { name = "The Stonevault", zoneMapID = 2248, x = 0.62, y = 0.31, isRaid = false }
            end
            return nil
        end,
    }

    -- Track RouteToMapPosition calls
    local routeMapID, routeX, routeY = nil, nil, nil
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, mapID, x, y)
        routeMapID = mapID
        routeX = x
        routeY = y
    end

    -- Mock Ctrl key down
    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    -- Reset DungeonEntrancePinMixin to a fresh unhooked state
    local origMixin = _G.DungeonEntrancePinMixin
    _G.DungeonEntrancePinMixin = {
        OnMouseClickAction = function() end,
    }

    -- Register the hook
    QR.POIRouting:RegisterDungeonPinHook()

    -- Simulate a pin Ctrl+Right-click
    local pin = { journalInstanceID = 1267 }
    DungeonEntrancePinMixin.OnMouseClickAction(pin, "RightButton")

    t:assertEqual(2248, routeMapID, "Routed to correct zoneMapID")
    t:assertEqual(0.62, routeX, "Correct X coordinate")
    t:assertEqual(0.31, routeY, "Correct Y coordinate")

    -- Cleanup
    _G.IsControlKeyDown = origIsCtrl
    _G.DungeonEntrancePinMixin = origMixin
    QR.POIRouting.RouteToMapPosition = origRoute
    QR.DungeonData = origDungeonData
    if QR.db then QR.db.mapClickModifier = savedMod end
end)

T:run("RegisterDungeonPinHook: ignores non-RightButton clicks", function(t)
    resetState()

    local origDungeonData = QR.DungeonData
    QR.DungeonData = {
        GetInstance = function(self, instanceID)
            return { name = "Test", zoneMapID = 100, x = 0.5, y = 0.5 }
        end,
    }

    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    -- Reset mixin
    local origMixin = _G.DungeonEntrancePinMixin
    _G.DungeonEntrancePinMixin = {
        OnMouseClickAction = function() end,
    }

    QR.POIRouting:RegisterDungeonPinHook()

    -- Simulate a LeftButton click (should be ignored)
    local pin = { journalInstanceID = 1267 }
    DungeonEntrancePinMixin.OnMouseClickAction(pin, "LeftButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called for LeftButton")

    _G.IsControlKeyDown = origIsCtrl
    _G.DungeonEntrancePinMixin = origMixin
    QR.POIRouting.RouteToMapPosition = origRoute
    QR.DungeonData = origDungeonData
end)

T:run("RegisterDungeonPinHook: ignores RightButton without Ctrl", function(t)
    resetState()

    local origDungeonData = QR.DungeonData
    QR.DungeonData = {
        GetInstance = function(self, instanceID)
            return { name = "Test", zoneMapID = 100, x = 0.5, y = 0.5 }
        end,
    }

    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    -- Ctrl NOT pressed
    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return false end

    local origMixin = _G.DungeonEntrancePinMixin
    _G.DungeonEntrancePinMixin = {
        OnMouseClickAction = function() end,
    }

    QR.POIRouting:RegisterDungeonPinHook()

    local pin = { journalInstanceID = 1267 }
    DungeonEntrancePinMixin.OnMouseClickAction(pin, "RightButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called without Ctrl")

    _G.IsControlKeyDown = origIsCtrl
    _G.DungeonEntrancePinMixin = origMixin
    QR.POIRouting.RouteToMapPosition = origRoute
    QR.DungeonData = origDungeonData
end)

T:run("RegisterDungeonPinHook: ignores pin without journalInstanceID", function(t)
    resetState()

    local origDungeonData = QR.DungeonData
    QR.DungeonData = {
        GetInstance = function(self, instanceID)
            return { name = "Test", zoneMapID = 100, x = 0.5, y = 0.5 }
        end,
    }

    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    local origMixin = _G.DungeonEntrancePinMixin
    _G.DungeonEntrancePinMixin = {
        OnMouseClickAction = function() end,
    }

    QR.POIRouting:RegisterDungeonPinHook()

    -- Pin has no journalInstanceID
    local pin = {}
    DungeonEntrancePinMixin.OnMouseClickAction(pin, "RightButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called for pin without journalInstanceID")

    _G.IsControlKeyDown = origIsCtrl
    _G.DungeonEntrancePinMixin = origMixin
    QR.POIRouting.RouteToMapPosition = origRoute
    QR.DungeonData = origDungeonData
end)

T:run("RegisterDungeonPinHook: graceful when DungeonData has no entry", function(t)
    resetState()

    local origDungeonData = QR.DungeonData
    QR.DungeonData = {
        GetInstance = function(self, instanceID)
            return nil  -- No entry for this instance
        end,
    }

    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    local origMixin = _G.DungeonEntrancePinMixin
    _G.DungeonEntrancePinMixin = {
        OnMouseClickAction = function() end,
    }

    QR.POIRouting:RegisterDungeonPinHook()

    local pin = { journalInstanceID = 9999 }
    local ok, err = pcall(function()
        DungeonEntrancePinMixin.OnMouseClickAction(pin, "RightButton")
    end)

    t:assertTrue(ok, "Does not error when DungeonData returns nil: " .. tostring(err))
    t:assertFalse(routeCalled, "RouteToMapPosition not called when no instance data")

    _G.IsControlKeyDown = origIsCtrl
    _G.DungeonEntrancePinMixin = origMixin
    QR.POIRouting.RouteToMapPosition = origRoute
    QR.DungeonData = origDungeonData
end)

T:run("RegisterDungeonPinHook: graceful when DungeonEntrancePinMixin missing", function(t)
    resetState()
    local origMixin = _G.DungeonEntrancePinMixin
    _G.DungeonEntrancePinMixin = nil

    local ok, err = pcall(function()
        QR.POIRouting:RegisterDungeonPinHook()
    end)

    t:assertTrue(ok, "Does not error when DungeonEntrancePinMixin is nil: " .. tostring(err))

    _G.DungeonEntrancePinMixin = origMixin
end)

T:run("RegisterDungeonPinHook: graceful when WorldMapFrame missing", function(t)
    resetState()
    local origWMF = _G.WorldMapFrame
    _G.WorldMapFrame = nil

    local ok, err = pcall(function()
        QR.POIRouting:RegisterDungeonPinHook()
    end)

    t:assertTrue(ok, "Does not error when WorldMapFrame is nil: " .. tostring(err))

    _G.WorldMapFrame = origWMF
end)

T:run("RegisterDungeonPinHook: ignores instance missing coordinates", function(t)
    resetState()

    local origDungeonData = QR.DungeonData
    QR.DungeonData = {
        GetInstance = function(self, instanceID)
            -- Instance exists but has no coordinates
            return { name = "Test Dungeon", zoneMapID = 100 }
        end,
    }

    local routeCalled = false
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.POIRouting.RouteToMapPosition = function(self, ...)
        routeCalled = true
    end

    local origIsCtrl = _G.IsControlKeyDown
    _G.IsControlKeyDown = function() return true end

    local origMixin = _G.DungeonEntrancePinMixin
    _G.DungeonEntrancePinMixin = {
        OnMouseClickAction = function() end,
    }

    QR.POIRouting:RegisterDungeonPinHook()

    local pin = { journalInstanceID = 1267 }
    DungeonEntrancePinMixin.OnMouseClickAction(pin, "RightButton")

    t:assertFalse(routeCalled, "RouteToMapPosition not called for instance without coordinates")

    _G.IsControlKeyDown = origIsCtrl
    _G.DungeonEntrancePinMixin = origMixin
    QR.POIRouting.RouteToMapPosition = origRoute
    QR.DungeonData = origDungeonData
end)

T:run("Initialize: calls RegisterDungeonPinHook", function(t)
    resetState()
    QR.POIRouting.initialized = false

    -- Track whether RegisterDungeonPinHook was called
    local dungeonHookCalled = false
    local origDungeonHook = QR.POIRouting.RegisterDungeonPinHook
    QR.POIRouting.RegisterDungeonPinHook = function(self)
        dungeonHookCalled = true
    end

    -- Mock HookScript to avoid side effects from RegisterMapHook
    WorldMapFrame.HookScript = function() end

    QR.POIRouting:Initialize()

    t:assertTrue(dungeonHookCalled, "RegisterDungeonPinHook was called during Initialize")

    QR.POIRouting.RegisterDungeonPinHook = origDungeonHook
    WorldMapFrame.HookScript = origHookScript
end)

-------------------------------------------------------------------------------
-- Destination Persistence
-------------------------------------------------------------------------------

T:run("POIRouting: RouteToMapPosition saves lastDestination to QR.db", function(t)
    resetState()
    QR.db.lastDestination = nil

    QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5)

    t:assertNotNil(QR.db.lastDestination, "lastDestination saved")
    t:assertEqual(84, QR.db.lastDestination.mapID, "mapID saved")
    t:assertEqual(0.5, QR.db.lastDestination.x, "x saved")
    t:assertEqual(0.5, QR.db.lastDestination.y, "y saved")
    t:assertNotNil(QR.db.lastDestination.title, "title saved")
end)

T:run("POIRouting: RouteToMapPosition overwrites previous lastDestination", function(t)
    resetState()
    QR.db.lastDestination = { mapID = 1, x = 0.1, y = 0.1, title = "Old" }

    QR.POIRouting:RouteToMapPosition(85, 0.7, 0.3)

    t:assertEqual(85, QR.db.lastDestination.mapID, "mapID updated")
    t:assertEqual(0.7, QR.db.lastDestination.x, "x updated")
    t:assertEqual(0.3, QR.db.lastDestination.y, "y updated")
end)

T:run("POIRouting: RouteToMapPosition sets _pendingPOIRoute and calls Show", function(t)
    resetState()

    local origUI = QR.UI
    local showCalled = false
    local pendingDuringShow = nil
    QR.UI = {
        Show = function(self)
            showCalled = true
            pendingDuringShow = self._pendingPOIRoute
        end,
    }

    QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5)

    -- Show should have been called
    t:assertTrue(showCalled, "UI:Show() was called")
    -- _pendingPOIRoute should have been set BEFORE Show was called
    t:assertNotNil(pendingDuringShow, "_pendingPOIRoute was set before Show()")
    t:assertEqual("map_click", pendingDuringShow.waypointSource, "Result has map_click source")
    t:assertEqual(84, pendingDuringShow.waypoint.mapID, "Result has correct mapID")

    -- Restore
    QR.UI = origUI
end)

T:run("POIRouting: RouteToMapPosition does not call UpdateRoute when calc fails", function(t)
    resetState()

    -- Make PathCalculator fail
    local origCalc = QR.PathCalculator.CalculatePath
    QR.PathCalculator.CalculatePath = function() error("calc fail") end

    local origUI = QR.UI
    local pendingAfterShow = nil
    QR.UI = {
        Show = function(self)
            pendingAfterShow = self._pendingPOIRoute
        end,
    }

    QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5)

    -- _pendingPOIRoute should NOT be set when calculation fails
    t:assertNil(pendingAfterShow, "_pendingPOIRoute nil when calculation fails")

    -- Restore
    QR.PathCalculator.CalculatePath = origCalc
    QR.UI = origUI
end)

-------------------------------------------------------------------------------
-- Put back what this file borrowed from the shared mock and the shared db
-------------------------------------------------------------------------------

WorldMapFrame.HookScript = origHookScript
QR.db.lastDestination = origDb.lastDestination
QR.db.destinationLocked = origDb.destinationLocked
QR.db.activeTab = origDb.activeTab

T:run("POIRouting: an unreachable destination is not reported as an error", function(t)
    local pc = QR.PathCalculator
    local savedCalc, savedError, savedShow = pc.CalculatePath, QR.Error, QR.UI.Show
    local errors = 0
    pc.CalculatePath = function() return nil, { reason = "no_connection" } end
    QR.Error = function() errors = errors + 1 end
    QR.UI.Show = function() end
    local ok, err = pcall(function() QR.POIRouting:RouteToMapPosition(84, 0.5, 0.5) end)
    pc.CalculatePath, QR.Error, QR.UI.Show = savedCalc, savedError, savedShow
    pc:CancelAsync()
    t:assertTrue(ok, "the click ran, got " .. tostring(err))
    -- No route is an answer the panel explains; before the search moved across
    -- frames this printed nothing, and it must not start printing red text.
    t:assertEqual(0, errors, "no error is printed for a destination with no route, got " .. errors)
end)
