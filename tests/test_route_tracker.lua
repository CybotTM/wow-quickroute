-------------------------------------------------------------------------------
-- test_route_tracker.lua
-- The compact route tracker (design F of 2026-11-17): the switch between the
-- window and the tracker, which requests open which view, the tracker's own
-- saved position, and what it shows for a route.
-------------------------------------------------------------------------------

local T, QR, MockWoW = ...

local RT = QR.RouteTracker
local MF = QR.MainFrame

local function route(firstType, extra)
    local steps = {
        { type = firstType or "walk", to = "Portal Room", localizedTo = "Portal Room", time = 4,
          fromMapID = 84, destMapID = 84, destX = 0.487, destY = 0.936,
          teleportID = firstType == "teleport" and 6948 or nil, sourceType = "item" },
        { type = "portal", to = "Valdrakken", localizedTo = "Valdrakken", time = 10,
          fromMapID = 84, destMapID = 2112, destX = 0.5, destY = 0.5 },
        { type = "walk", to = "Zaralek Cavern", localizedTo = "Zaralek Cavern", time = 90,
          fromMapID = 2112, destMapID = 2133, destX = 0.5, destY = 0.5 },
    }
    for i = 1, (extra or 0) do
        steps[#steps + 1] = { type = "walk", to = "Extra " .. i, localizedTo = "Extra " .. i, time = 5,
            fromMapID = 2133, destMapID = 2133, destX = 0.5, destY = 0.5 }
    end
    return { waypoint = { title = "Aberrus", mapID = 2133, x = 0.5, y = 0.5 }, totalTime = 104, steps = steps }
end

local function withTracker(fn)
    local savedDB = QR.db
    QR.db = setmetatable({}, { __index = savedDB })
    MockWoW.config.inCombatLockdown = false
    if not MF.frame then MF:CreateFrame() end
    MF.initialized = true
    if not QR.UI.frame then QR.UI:CreateContent(MF:GetContentFrame("route")) end
    QR.UI.initialized = true
    local savedRefresh = QR.UI.RefreshRoute
    local refreshes = 0
    QR.UI.RefreshRoute = function() refreshes = refreshes + 1 end
    RT:CreateFrame()
    local ok, err = pcall(fn, function() return refreshes end)
    QR.UI.RefreshRoute = savedRefresh
    RT:Hide()
    MF:Hide("test")
    if QR.SecureButtons and QR.SecureButtons.ReleasePendingButtons then
        QR.SecureButtons:ReleasePendingButtons()
    end
    QR.db = savedDB
    if not ok then error(err, 0) end
end

local function lineTexts()
    local texts = {}
    for _, line in ipairs(RT.lines) do texts[#texts + 1] = line:GetText() end
    return texts
end

local function anyLine(pattern)
    for _, text in ipairs(lineTexts()) do
        if text:find(pattern, 1, true) then return true end
    end
    return false
end

T:run("RouteTracker: the compact strip is the default view", function(t)
    withTracker(function()
        t:assertEqual(RT.MODE_COMPACT, RT:GetMode(), "compact strip mode by default")
        MF:Show("route", "poi-routing")
        t:assertFalse(MF.isShowing, "route request keeps the full drawer closed")
        t:assertTrue(RT.isShowing, "and opens the compact Live Travel Strip")
    end)
end)

T:run("RouteTracker: Strip button closes the window and opens the tracker", function(t)
    withTracker(function()
        QR.db.routeViewMode = RT.MODE_WINDOW
        MF:Show("route", "test")
        QR.UI.frame.compactButton:GetScript("OnClick")(QR.UI.frame.compactButton)
        t:assertEqual(RT.MODE_COMPACT, QR.db.routeViewMode, "compact mode is saved")
        t:assertFalse(MF.isShowing, "the drawer is closed")
        t:assertTrue(RT.isShowing, "the tracker is open")
    end)
end)

T:run("RouteTracker: in compact mode route requests open the tracker, teleports open Atlas", function(t)
    withTracker(function(refreshes)
        QR.db.routeViewMode = RT.MODE_COMPACT
        local before = refreshes()
        for _, reason in ipairs({ "poi-routing", "minimap-left", "slash-qr", "waypoint-auto:test" }) do
            RT:Hide()
            MF:Show("route", reason)
            t:assertFalse(MF.isShowing, reason .. ": the drawer stays closed")
            t:assertTrue(RT.isShowing, reason .. ": the tracker opens")
        end
        t:assertGreaterThan(refreshes(), before, "the route is still calculated")
        MF:Show("teleports", "minimap-right")
        t:assertTrue(QR.TeleportPanel.isShowing, "the Teleports view opens the standalone Atlas")
        QR.TeleportPanel:Hide()
        MF:Hide("test")
        MF:Show("route", "screenshot")
        t:assertTrue(MF.isShowing, "a screenshot gets the drawer")
    end)
end)

T:run("RouteTracker: in compact mode toggling the route toggles the tracker", function(t)
    withTracker(function()
        QR.db.routeViewMode = RT.MODE_COMPACT
        RT:Hide()
        MF:Toggle("route", "minimap-left")
        t:assertTrue(RT.isShowing, "the first toggle opens the tracker")
        MF:Toggle("route", "minimap-left")
        t:assertFalse(RT.isShowing, "the second closes it")
        t:assertFalse(MF.isShowing, "the drawer never opened")
    end)
end)

T:run("RouteTracker: Expand button switches back and opens the drawer on the route", function(t)
    withTracker(function()
        QR.db.routeViewMode = RT.MODE_COMPACT
        RT:Show()
        RT.expandButton:GetScript("OnClick")(RT.expandButton)
        t:assertEqual(RT.MODE_WINDOW, QR.db.routeViewMode, "window mode is saved")
        t:assertFalse(RT.isShowing, "the tracker is closed")
        t:assertTrue(MF.isShowing, "the drawer is open")
        t:assertEqual("route", MF.activeTab, "on the route view")
    end)
end)

T:run("RouteTracker: the tracker saves its position apart from the drawer", function(t)
    withTracker(function()
        QR.db.mainFramePoint, QR.db.mainFrameX = "CENTER", 11
        local savedPos = QR.db.trackerPosition
        local frame = RT.frame
        local savedGetPoint = frame.GetPoint
        frame.GetPoint = function() return "TOPLEFT", UIParent, "TOPLEFT", 120, -80 end
        frame:GetScript("OnDragStop")(frame)
        frame.GetPoint = savedGetPoint
        t:assertEqual("TOPLEFT", QR.db.trackerPosition and QR.db.trackerPosition.point, "trackerPosition point saved")
        t:assertEqual(120, QR.db.trackerPosition and QR.db.trackerPosition.x, "trackerPosition x saved")
        t:assertEqual(-80, QR.db.trackerPosition and QR.db.trackerPosition.y, "trackerPosition y saved")
        t:assertEqual("CENTER", QR.db.mainFramePoint, "the drawer's point is untouched")
        t:assertEqual(11, QR.db.mainFrameX, "the drawer's x is untouched")
        local old = RT.frame
        RT.frame = nil
        RT:CreateFrame()
        local p = RT.frame._points[1] or {}
        local point, x, y = p[1], p[4], p[5]
        t:assertEqual("TOPLEFT", point, "a new tracker frame comes back at the saved point")
        t:assertEqual(120, x, "at the saved x")
        t:assertEqual(-80, y, "at the saved y")
        RT.frame:Hide()
        RT.frame = old
        QR.db.trackerPosition = savedPos
    end)
end)

T:run("RouteTracker: shows the time, destination, current step and next-step peek", function(t)
    withTracker(function()
        RT:Show()
        RT:Update(route())
        t:assertTrue(RT.destination:GetText():find("Aberrus", 1, true) ~= nil, "the destination is shown")
        t:assertTrue(RT.destination:GetText():find("2m", 1, true) ~= nil, "the ETA is shown")
        t:assertTrue(RT.progress:GetText():find("1/3", 1, true) ~= nil, "step progress 1/3 is shown")
        t:assertNotNil(RT.currentText:GetText(), "current step action is shown")
        t:assertTrue(RT.nextStepText:IsShown(), "next step peek is shown")
        t:assertTrue(RT.nextStepText:GetText():find("+1", 1, true) ~= nil, "remaining count (+1) is shown")
        t:assertTrue(RT.actionButton:IsShown(), "action slot is shown")
    end)
end)

T:run("RouteTracker: a long route summarizes remaining steps (+N) in the peek", function(t)
    withTracker(function()
        RT:Show()
        RT:Update(route(nil, 6), 1)
        t:assertTrue(RT.nextStepText:IsShown(), "next step peek is shown")
        t:assertTrue(RT.nextStepText:GetText():find("+7", 1, true) ~= nil, "nine steps -> +7 remaining after step 2")
    end)
end)

T:run("RouteTracker: a walk step's action sets the waypoint", function(t)
    withTracker(function()
        RT:Show()
        RT:Update(route())
        local set
        local saved = QR.WaypointIntegration.SetTomTomWaypoint
        QR.WaypointIntegration.SetTomTomWaypoint = function(_, mapID, x, y) set = { mapID, x, y } end
        local ok, err = pcall(function() RT.actionButton:GetScript("OnClick")(RT.actionButton) end)
        QR.WaypointIntegration.SetTomTomWaypoint = saved
        if not ok then error(err, 0) end
        local anchor = QR.PathCalculator:SelectStepAnchor(route().steps[1])
        t:assertEqual(anchor.mapID, set and set[1], "on the current step's map")
        t:assertNil(RT.actionOverlay, "no secure overlay for a walk")
    end)
end)

T:run("RouteTracker: a teleport step's action is a secure overlay, released on hide", function(t)
    withTracker(function()
        RT:Show()
        RT:Update(route("teleport"))
        t:assertNotNil(RT.actionOverlay, "a secure button covers the action")
        t:assertEqual(6948, RT.actionOverlay and RT.actionOverlay.teleportID, "for the step's teleport")
        local secure = RT.actionOverlay
        RT:Hide()
        t:assertNil(RT.actionOverlay, "hiding drops it")
        t:assertFalse(secure.inUse, "and returns it to the pool")
        RT:Show()
        MockWoW.config.inCombatLockdown = true
        RT:Update(route("teleport"))
        MockWoW.config.inCombatLockdown = false
        t:assertNil(RT.actionOverlay, "no secure button under lockdown")
    end)
end)

T:run("RouteTracker: the route drawer feeds the open tracker", function(t)
    withTracker(function()
        RT:Show()
        RT:ShowMessage("before")
        t:assertNil(RT.result, "the tracker starts without a route")
        QR.UI:UpdateRoute(route())
        t:assertNotNil(RT.result, "UpdateRoute reaches the tracker")
        t:assertEqual("Portal Room", RT.result.steps[1].to, "step 1 matches")
        QR.UI:ClearRoute()
        t:assertNil(RT.result, "a cleared route clears it")
        t:assertTrue(RT.message:GetText():find(QR.L["SET_WAYPOINT_HINT"], 1, true) ~= nil,
            "and it says to set a waypoint")
    end)
end)
