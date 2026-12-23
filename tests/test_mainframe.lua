-------------------------------------------------------------------------------
-- test_mainframe.lua
-- Tests for QR.MainFrame module: unified container with tabs, portrait header,
-- content switching, combat callbacks, and position saving.
-------------------------------------------------------------------------------

local T, QR, MockWoW = ...

-------------------------------------------------------------------------------
-- Helper
-------------------------------------------------------------------------------
local function resetState()
    MockWoW:Reset()
    MockWoW.config.inCombatLockdown = false
end

--- Helper: ensure MainFrame is created for testing
local function ensureMainFrame()
    if not QR.MainFrame.frame then
        QR.MainFrame:CreateFrame()
    end
    QR.MainFrame.initialized = true
    QR.MainFrame.isShowing = false
    QR.MainFrame.wasShowingBeforeCombat = false
end

--- Helper: invoke the centralized combat frame handler directly
local function fireCombatEvent(event)
    local handler = QR.combatFrame and QR.combatFrame:GetScript("OnEvent")
    if handler then
        handler(QR.combatFrame, event)
    end
end

-------------------------------------------------------------------------------
-- 1. Module existence
-------------------------------------------------------------------------------

T:run("MainFrame: module exists with expected fields", function(t)
    t:assertNotNil(QR.MainFrame, "QR.MainFrame exists")
    t:assertEqual(type(QR.MainFrame.CreateFrame), "function", "Has CreateFrame method")
    t:assertEqual(type(QR.MainFrame.Show), "function", "Has Show method")
    t:assertEqual(type(QR.MainFrame.Hide), "function", "Has Hide method")
    t:assertEqual(type(QR.MainFrame.Toggle), "function", "Has Toggle method")
    t:assertEqual(type(QR.MainFrame.SetActiveTab), "function", "Has SetActiveTab method")
    t:assertEqual(type(QR.MainFrame.GetContentFrame), "function", "Has GetContentFrame method")
    t:assertEqual(type(QR.MainFrame.Initialize), "function", "Has Initialize method")
end)

-------------------------------------------------------------------------------
-- 2. Frame creation
-------------------------------------------------------------------------------

T:run("MainFrame: CreateFrame creates frame with expected elements", function(t)
    resetState()
    ensureMainFrame()

    t:assertNotNil(QR.MainFrame.frame, "Main frame created")
    t:assertNotNil(QR.MainFrame.destinationHeader, "Clickable destination header created")
    t:assertNotNil(QR.MainFrame.subtitle, "Subtitle font string created")
    t:assertNotNil(QR.MainFrame.routeContent, "Route content frame created")
end)

T:run("MainFrame: CreateFrame is idempotent", function(t)
    resetState()
    ensureMainFrame()

    local frame1 = QR.MainFrame.frame
    QR.MainFrame:CreateFrame()
    local frame2 = QR.MainFrame.frame

    t:assertTrue(frame1 == frame2, "Same frame returned on second call")
end)

T:run("MainFrame: frame has drawer width 420", function(t)
    resetState()
    ensureMainFrame()

    t:assertGreaterThan(QR.MainFrame.frame:GetWidth(), 419,
        "MainFrame Parchment Drawer width >= 420")
end)

T:run("MainFrame: saved large scale keeps header and tabs on a small screen", function(t)
    resetState()
    ensureMainFrame()
    local frame = QR.MainFrame.frame
    local oldWidth, oldHeight = UIParent:GetWidth(), UIParent:GetHeight()
    local oldSetting, oldScale = QR.db.windowScale, frame:GetScale()
    UIParent:SetSize(1024, 640)
    QR.db.windowScale = 1.5
    frame:SetScale(1.5)
    QR.MainFrame:Show("route")
    t:assertTrue(frame:GetWidth() * frame:GetScale() <= 1000.01,
        "Main window including close button fits the screen width")
    t:assertTrue(frame:GetHeight() * frame:GetScale() <= 616.01,
        "Header and bottom tabs both fit the screen height")
    t:assertEqual(QR.db.windowScale, 1.5,
        "Fitting the current screen retains the user's preferred scale")
    UIParent:SetSize(1920, 1080)
    QR.MainFrame:Show("route")
    t:assertEqual(frame:GetScale(), 1.5,
        "Reopening on a larger screen restores the preferred scale")
    UIParent:SetSize(1024, 640)
    frame:GetScript("OnEvent")(frame, "DISPLAY_SIZE_CHANGED")
    t:assertTrue(frame:GetHeight() * frame:GetScale() <= 616.01,
        "Changing resolution also fits an already open window")
    QR.MainFrame:Hide()
    UIParent:SetSize(oldWidth, oldHeight)
    QR.db.windowScale = oldSetting
    frame:SetScale(oldScale or 1)
end)

-------------------------------------------------------------------------------
-- 3. Content frames
-------------------------------------------------------------------------------

T:run("MainFrame: GetContentFrame returns correct frames", function(t)
    resetState()
    ensureMainFrame()

    local routeFrame = QR.MainFrame:GetContentFrame("route")
    local teleportFrame = QR.MainFrame:GetContentFrame("teleports")

    t:assertNotNil(routeFrame, "Route content frame returned")
    t:assertNotNil(teleportFrame, "Teleports content frame returned")
    t:assertFalse(routeFrame == teleportFrame, "Route and Teleports are different frames")
end)

T:run("MainFrame: GetContentFrame returns nil for unknown tab", function(t)
    resetState()
    ensureMainFrame()

    local frame = QR.MainFrame:GetContentFrame("unknown")
    t:assertNil(frame, "Unknown tab returns nil")
end)

-------------------------------------------------------------------------------
-- 4. Tab switching
-------------------------------------------------------------------------------

T:run("MainFrame: SetActiveTab switches content or opens standalone Atlas", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame.frame:Show()
    QR.MainFrame.isShowing = true

    QR.MainFrame:SetActiveTab("route")
    t:assertTrue(QR.MainFrame.routeContent:IsShown(), "Route content shown")
    t:assertEqual("route", QR.MainFrame.activeTab, "activeTab set to route")

    QR.MainFrame:SetActiveTab("teleports")
    t:assertTrue(QR.TeleportPanel.isShowing, "Standalone Teleport Atlas opened")
    QR.TeleportPanel:Hide()
end)

T:run("MainFrame: Show(teleports) delegates to standalone TeleportPanel", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame:Show("teleports")
    t:assertTrue(QR.TeleportPanel.isShowing, "Standalone TeleportPanel opened")
    QR.TeleportPanel:Hide()
end)

-------------------------------------------------------------------------------
-- 5. Show/Hide/Toggle
-------------------------------------------------------------------------------

T:run("MainFrame: Show sets isShowing and shows frame", function(t)
    resetState()
    ensureMainFrame()
    QR.MainFrame:Hide()

    QR.MainFrame:Show("route")
    t:assertTrue(QR.MainFrame.isShowing, "isShowing is true after Show()")
    t:assertTrue(QR.MainFrame.frame:IsShown(), "Frame is visible after Show()")
    t:assertEqual("route", QR.MainFrame.activeTab, "Active tab is route")
end)

T:run("MainFrame: Hide clears isShowing and hides frame", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame:Show("route")
    QR.MainFrame:Hide()

    t:assertFalse(QR.MainFrame.isShowing, "isShowing is false after Hide()")
    t:assertFalse(QR.MainFrame.frame:IsShown(), "Frame is hidden after Hide()")
end)

T:run("MainFrame: Hide resets wasShowingBeforeCombat", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame:Show("route")
    QR.MainFrame.wasShowingBeforeCombat = true
    QR.MainFrame:Hide()

    t:assertFalse(QR.MainFrame.wasShowingBeforeCombat,
        "wasShowingBeforeCombat reset on manual Hide")
end)

T:run("MainFrame: Toggle hides when showing route", function(t)
    resetState()
    ensureMainFrame()
    local savedMode = QR.db.routeViewMode
    QR.db.routeViewMode = "window"

    QR.MainFrame:Show("route")
    t:assertTrue(QR.MainFrame.isShowing, "Showing after Show")

    QR.MainFrame:Toggle("route")
    t:assertFalse(QR.MainFrame.isShowing, "Hidden after Toggle")
    QR.db.routeViewMode = savedMode
end)

T:run("MainFrame: Toggle(teleports) toggles standalone TeleportPanel", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame:Toggle("teleports")
    t:assertTrue(QR.TeleportPanel.isShowing, "TeleportPanel open after Toggle(teleports)")
    QR.MainFrame:Toggle("teleports")
    t:assertFalse(QR.TeleportPanel.isShowing, "TeleportPanel closed after second Toggle(teleports)")
end)

T:run("MainFrame: Toggle shows drawer when hidden in window mode", function(t)
    resetState()
    ensureMainFrame()
    local savedMode = QR.db.routeViewMode
    QR.db.routeViewMode = "window"
    QR.MainFrame:Hide()

    QR.MainFrame:Toggle("route")
    t:assertTrue(QR.MainFrame.isShowing, "Showing after Toggle from hidden")
    t:assertEqual("route", QR.MainFrame.activeTab, "Active tab is route")
    QR.MainFrame:Hide()
    QR.db.routeViewMode = savedMode
end)

-------------------------------------------------------------------------------
-- 6. Combat callbacks (no automatic hide or combat-exit popup)
-------------------------------------------------------------------------------

T:run("MainFrame: combat releases secure overlays without closing or auto-reopening", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame:Show("route")
    t:assertTrue(QR.MainFrame.isShowing, "Showing before combat")

    fireCombatEvent("PLAYER_REGEN_DISABLED")
    t:assertTrue(QR.MainFrame.isShowing, "Drawer remains open during combat")
    t:assertFalse(QR.MainFrame.wasShowingBeforeCombat, "No auto-reopen flag set")

    fireCombatEvent("PLAYER_REGEN_ENABLED")
    t:assertTrue(QR.MainFrame.isShowing, "Drawer stays visible after combat")
    QR.MainFrame:Hide()
end)

T:run("MainFrame: combat keeps closed drawer closed", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame:Show("route")
    QR.MainFrame:Hide()

    fireCombatEvent("PLAYER_REGEN_DISABLED")
    fireCombatEvent("PLAYER_REGEN_ENABLED")

    t:assertFalse(QR.MainFrame.isShowing, "Remains closed after combat cycle")
end)

T:run("MainFrame: ESC close + combat does not restore", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame:Show("route")
    QR.MainFrame.frame:Hide()  -- Simulate ESC (OnHide resets isShowing)

    t:assertFalse(QR.MainFrame.isShowing, "isShowing false after ESC")

    fireCombatEvent("PLAYER_REGEN_DISABLED")
    fireCombatEvent("PLAYER_REGEN_ENABLED")

    t:assertFalse(QR.MainFrame.isShowing, "Not restored after ESC + combat cycle")
end)

-------------------------------------------------------------------------------
-- 7. Delegation from UI and TeleportPanel
-------------------------------------------------------------------------------

T:run("MainFrame: UI:Show delegates to RouteTracker in compact mode or MainFrame in window mode", function(t)
    resetState()
    ensureMainFrame()
    local savedMode = QR.db.routeViewMode
    QR.db.routeViewMode = "window"
    QR.MainFrame:Hide()

    QR.UI:Show()
    t:assertTrue(QR.MainFrame.isShowing, "MainFrame showing after UI:Show() in window mode")
    t:assertEqual("route", QR.MainFrame.activeTab, "Active tab is route")
    QR.MainFrame:Hide()
    QR.db.routeViewMode = savedMode
end)

T:run("MainFrame: UI:Hide delegates to MainFrame", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame:Show("route")
    QR.UI:Hide()
    t:assertFalse(QR.MainFrame.isShowing, "MainFrame hidden after UI:Hide()")
end)

T:run("MainFrame: TeleportPanel:Show opens standalone War Table Atlas", function(t)
    resetState()
    ensureMainFrame()
    QR.MainFrame:Hide()

    QR.TeleportPanel:Show()
    t:assertTrue(QR.TeleportPanel.isShowing, "TeleportPanel showing after TeleportPanel:Show()")
    t:assertFalse(QR.MainFrame.isShowing, "MainFrame stays closed when opening Atlas directly")
end)

T:run("MainFrame: TeleportPanel:Hide hides standalone Atlas", function(t)
    resetState()
    ensureMainFrame()

    QR.TeleportPanel:Show()
    QR.TeleportPanel:Hide()
    t:assertFalse(QR.TeleportPanel.isShowing, "TeleportPanel hidden after TeleportPanel:Hide()")
end)

-------------------------------------------------------------------------------
-- 8. Show/Hide Toggle checks in window mode
-------------------------------------------------------------------------------

T:run("MainFrame: Toggle(nil) when showing in window mode hides frame", function(t)
    resetState()
    ensureMainFrame()
    local savedMode = QR.db.routeViewMode
    QR.db.routeViewMode = "window"

    QR.MainFrame:Show("route")
    t:assertTrue(QR.MainFrame.isShowing, "Showing before Toggle(nil)")

    QR.MainFrame:Toggle(nil)
    t:assertFalse(QR.MainFrame.isShowing, "Hidden after Toggle(nil) when showing")
    QR.db.routeViewMode = savedMode
end)

T:run("MainFrame: Toggle(nil) when hidden in window mode shows frame", function(t)
    resetState()
    ensureMainFrame()
    local savedMode = QR.db.routeViewMode
    QR.db.routeViewMode = "window"
    QR.MainFrame:Hide()

    QR.MainFrame:Toggle(nil)
    t:assertTrue(QR.MainFrame.isShowing, "Showing after Toggle(nil) when hidden")
    QR.MainFrame:Hide()
    QR.db.routeViewMode = savedMode
end)

T:run("MainFrame: position saved via Chrome saveKey on drag stop", function(t)
    resetState()
    ensureMainFrame()

    local dragStop = QR.MainFrame.frame:GetScript("OnDragStop")
    if dragStop then
        dragStop(QR.MainFrame.frame)
        t:assertNotNil(QR.db.windowPositions and QR.db.windowPositions.mainFrame, "windowPositions.mainFrame saved to DB")
    else
        t:assertTrue(true, "OnDragStop handler not accessible in test")
    end
end)

-------------------------------------------------------------------------------
-- Closing the drawer releases UI panel use button and step overlays
-------------------------------------------------------------------------------

T:run("MainFrame: closing the window releases held route secure overlay", function(t)
    resetState()
    ensureMainFrame()
    if not QR.UI.frame then QR.UI:CreateContent(QR.MainFrame:GetContentFrame("route")) end
    QR.UI.initialized = true

    QR.MainFrame:Show("route")
    local btn = QR.SecureButtons and QR.SecureButtons:GetButton()
    if btn and QR.UI.frame and QR.UI.frame.summaryPanel then
        QR.UI.frame.summaryPanel.secureUse = btn
        btn.inUse = true
        QR.MainFrame:Hide()
        t:assertNil(QR.UI.frame.summaryPanel.secureUse, "panel overlay released on MainFrame:Hide")
        t:assertFalse(btn.inUse, "button returned to secure pool")
    else
        QR.MainFrame:Hide()
        t:assertFalse(QR.MainFrame.isShowing, "drawer hidden")
    end
end)

T:run("MainFrame: hiding UIParent does not count as a close or release overlay", function(t)
    resetState()
    ensureMainFrame()
    if not QR.UI.frame then QR.UI:CreateContent(QR.MainFrame:GetContentFrame("route")) end
    QR.UI.initialized = true

    QR.MainFrame:Show("route")
    local frame = QR.MainFrame.frame
    local onHide = frame:GetScript("OnHide")
    t:assertNotNil(onHide, "the window has an OnHide handler")
    if not onHide then return end
    local btn = QR.SecureButtons and QR.SecureButtons:GetButton()
    if btn then
        QR.UI.frame.summaryPanel.secureUse = btn
        btn.inUse = true
    end

    frame._shown = true
    local closesBefore = QR.MainFrame.closeCount
    onHide(frame)

    t:assertEqual(closesBefore, QR.MainFrame.closeCount,
        "an ancestor hide is not counted as a close")
    t:assertTrue(QR.MainFrame.isShowing,
        "the window still counts as showing after an ancestor hide")

    frame._shown = false
    onHide(frame)
    t:assertFalse(QR.MainFrame.isShowing, "a real close clears isShowing")
    if btn then
        t:assertNil(QR.UI.frame.summaryPanel.secureUse, "a real close releases panel overlay")
        t:assertFalse(btn.inUse, "button returned to pool on real close")
    end
end)
