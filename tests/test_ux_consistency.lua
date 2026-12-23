-------------------------------------------------------------------------------
-- test_ux_consistency.lua
-- Tests for UX consistency patterns across all UI modules:
--   1. AddTooltipBranding before every GameTooltip:Show()
--   2. GameTooltip_Hide() in all OnLeave handlers
--   3. PlaySound on all OnClick/PostClick handlers
--   4. PlaySound conditional (OPEN vs CLOSE) on minimap button
--   5. AddMicroIcon on floating overlay buttons
--   6. Title colors (gold 1, 0.82, 0)
--   7. Separator colors (neutral gray)
--   8. Border colors on popups
--   9. Close button tooltip on MainFrame
--  10. isShowing sync on OnHide (tested elsewhere, verified here)
-------------------------------------------------------------------------------

local T, QR, MockWoW = ...

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------

local function resetState()
    MockWoW:Reset()
    MockWoW.config.inCombatLockdown = false
    MockWoW.config.playedSounds = {}
    MockWoW.config.tooltipHideCalls = 0
    if GameTooltip._calls then
        for k in pairs(GameTooltip._calls) do GameTooltip._calls[k] = nil end
    end
    GameTooltip._calls = {}
end

--- Clear tooltip call tracking
local function resetTooltip()
    for k in pairs(GameTooltip._calls) do GameTooltip._calls[k] = nil end
    GameTooltip._calls = {}
    MockWoW.config.tooltipHideCalls = 0
end

--- Check that a tooltip handler sequence displays content and calls Show
local function tooltipHasContent(calls)
    local foundContent = false
    local foundShow = false
    for _, call in ipairs(calls) do
        if (call.method == "SetText" or call.method == "AddLine") and call.text then
            foundContent = true
        end
        if call.method == "Show" then
            foundShow = true
            break
        end
    end
    return foundContent and foundShow
end

--- Simulate OnEnter on a frame and return tooltip calls
local function simulateOnEnter(frame)
    resetTooltip()
    local handler = frame._scripts and frame._scripts["OnEnter"]
    if handler then
        handler(frame)
    end
    return GameTooltip._calls
end

--- Simulate OnLeave on a frame
local function simulateOnLeave(frame)
    local prevHideCalls = MockWoW.config.tooltipHideCalls
    local handler = frame._scripts and frame._scripts["OnLeave"]
    if handler then
        handler(frame)
    end
    return MockWoW.config.tooltipHideCalls > prevHideCalls
end

--- Simulate OnClick on a frame
local function simulateOnClick(frame, button)
    MockWoW.config.playedSounds = {}
    local handler = frame._scripts and frame._scripts["OnClick"]
    if handler then
        handler(frame, button or "LeftButton")
    end
    return MockWoW.config.playedSounds
end

--- Simulate PostClick on a frame
local function simulatePostClick(frame, button)
    MockWoW.config.playedSounds = {}
    local handler = frame._scripts and frame._scripts["PostClick"]
    if handler then
        handler(frame, button or "LeftButton")
    end
    return MockWoW.config.playedSounds
end

--- Ensure MainFrame is created
local function ensureMainFrame()
    if not QR.MainFrame.frame then
        QR.MainFrame:CreateFrame()
    end
    QR.MainFrame.initialized = true
    QR.MainFrame.isShowing = false
end

--- Ensure UI content frame is created
local function ensureUIFrame()
    ensureMainFrame()
    if not QR.UI.frame then
        local contentFrame = QR.MainFrame:GetContentFrame("route")
        QR.UI:CreateContent(contentFrame)
    end
end

--- Ensure TeleportPanel content frame is created (standalone War Table Atlas)
local function ensureTeleportPanel()
    if not QR.TeleportPanel.frame then
        QR.TeleportPanel:CreateFrame()
    end
end

--- Ensure MinimapButton is created
local function ensureMinimapButton()
    if not QR.MinimapButton.button then
        QR.MinimapButton.button = nil
        QR.MinimapButton.initialized = false
        QR.db.showMinimap = true
        QR.MinimapButton:Create()
    end
end

--- Ensure WorldMapIntegration circular map button is created
local function ensureWorldMapIntegration()
    if QR.WorldMapIntegration and not QR.WorldMapIntegration.button then
        QR.WorldMapIntegration:Initialize()
    end
end

-------------------------------------------------------------------------------
-- 1. Native tooltips on interactive controls
-------------------------------------------------------------------------------

T:run("UX: UI Refresh button tooltip sets native text", function(t)
    resetState()
    ensureUIFrame()

    local btn = QR.UI.frame.refreshButton
    t:assertNotNil(btn, "Refresh button exists")

    local calls = simulateOnEnter(btn)
    t:assertTrue(tooltipHasContent(calls), "UI Refresh button tooltip has content")
end)

T:run("UX: UI Copy Debug button tooltip sets native text", function(t)
    resetState()
    ensureUIFrame()

    local btn = QR.UI.frame.copyDebugButton
    t:assertNotNil(btn, "Copy Debug button exists")

    local calls = simulateOnEnter(btn)
    t:assertTrue(tooltipHasContent(calls), "UI Copy Debug button tooltip has content")
end)

T:run("UX: UI Zone Debug button tooltip sets native text", function(t)
    resetState()
    ensureUIFrame()

    local btn = QR.UI.frame.zoneDebugButton
    t:assertNotNil(btn, "Zone Debug button exists")

    local calls = simulateOnEnter(btn)
    t:assertTrue(tooltipHasContent(calls), "UI Zone Debug button tooltip has content")
end)

T:run("UX: TeleportPanel refresh button tooltip sets native text", function(t)
    resetState()
    ensureTeleportPanel()

    local btn = QR.TeleportPanel.frame.refreshButton
    t:assertNotNil(btn, "TeleportPanel refresh button exists")

    local calls = simulateOnEnter(btn)
    t:assertTrue(tooltipHasContent(calls), "TeleportPanel refresh button tooltip has content")
end)

T:run("UX: MinimapButton tooltip sets QuickRoute header", function(t)
    resetState()
    ensureMinimapButton()

    local btn = QR.MinimapButton.button
    t:assertNotNil(btn, "MinimapButton exists")

    local calls = simulateOnEnter(btn)
    t:assertTrue(tooltipHasContent(calls), "MinimapButton tooltip has content")
end)

T:run("UX: WorldMapIntegration button exists and has OnEnter handler", function(t)
    resetState()
    ensureWorldMapIntegration()

    local btn = QR.WorldMapIntegration and QR.WorldMapIntegration.button
    t:assertNotNil(btn, "WorldMapIntegration mapButton exists")
    if btn then
        local calls = simulateOnEnter(btn)
        t:assertTrue(tooltipHasContent(calls), "WorldMapIntegration button tooltip has content")
    end
end)

-------------------------------------------------------------------------------
-- 2. GameTooltip_Hide() in all OnLeave handlers
-------------------------------------------------------------------------------

T:run("UX: UI Refresh button OnLeave calls GameTooltip_Hide", function(t)
    resetState()
    ensureUIFrame()

    local btn = QR.UI.frame.refreshButton
    t:assertNotNil(btn, "Refresh button exists")
    t:assertTrue(simulateOnLeave(btn), "OnLeave calls GameTooltip_Hide()")
end)

T:run("UX: UI Copy Debug button OnLeave calls GameTooltip_Hide", function(t)
    resetState()
    ensureUIFrame()

    local btn = QR.UI.frame.copyDebugButton
    t:assertNotNil(btn, "Copy Debug button exists")
    t:assertTrue(simulateOnLeave(btn), "OnLeave calls GameTooltip_Hide()")
end)

T:run("UX: UI Zone Debug button OnLeave calls GameTooltip_Hide", function(t)
    resetState()
    ensureUIFrame()

    local btn = QR.UI.frame.zoneDebugButton
    t:assertNotNil(btn, "Zone Debug button exists")
    t:assertTrue(simulateOnLeave(btn), "OnLeave calls GameTooltip_Hide()")
end)

T:run("UX: TeleportPanel refresh OnLeave calls GameTooltip_Hide", function(t)
    resetState()
    ensureTeleportPanel()

    local btn = QR.TeleportPanel.frame.refreshButton
    t:assertNotNil(btn, "TeleportPanel refresh button exists")
    t:assertTrue(simulateOnLeave(btn), "OnLeave calls GameTooltip_Hide()")
end)

T:run("UX: MinimapButton OnLeave calls GameTooltip_Hide", function(t)
    resetState()
    ensureMinimapButton()

    local btn = QR.MinimapButton.button
    t:assertNotNil(btn, "MinimapButton exists")
    t:assertTrue(simulateOnLeave(btn), "OnLeave calls GameTooltip_Hide()")
end)

T:run("UX: WorldMapIntegration button OnLeave calls GameTooltip_Hide", function(t)
    resetState()
    ensureWorldMapIntegration()

    local btn = QR.WorldMapIntegration and QR.WorldMapIntegration.button
    t:assertNotNil(btn, "WorldMapIntegration button exists")
    if btn then
        t:assertTrue(simulateOnLeave(btn), "OnLeave calls GameTooltip_Hide()")
    end
end)

-------------------------------------------------------------------------------
-- 3. PlaySound on all click handlers
-------------------------------------------------------------------------------

T:run("UX: UI Refresh button plays sound on click", function(t)
    resetState()
    ensureUIFrame()

    QR.UI.lastRefreshClickTime = 0
    local btn = QR.UI.frame.refreshButton
    t:assertNotNil(btn, "Refresh button exists")

    local sounds = simulateOnClick(btn)
    t:assertGreaterThan(#sounds, 0, "PlaySound called on Refresh click")
end)

T:run("UX: UI Copy Debug button plays sound on click", function(t)
    resetState()
    ensureUIFrame()

    local btn = QR.UI.frame.copyDebugButton
    t:assertNotNil(btn, "Copy Debug button exists")

    local sounds = simulateOnClick(btn)
    t:assertGreaterThan(#sounds, 0, "PlaySound called on Copy Debug click")
end)

T:run("UX: UI Zone Debug button plays sound on click", function(t)
    resetState()
    ensureUIFrame()

    local btn = QR.UI.frame.zoneDebugButton
    t:assertNotNil(btn, "Zone Debug button exists")

    local sounds = simulateOnClick(btn)
    t:assertGreaterThan(#sounds, 0, "PlaySound called on Zone Debug click")
end)

T:run("UX: TeleportPanel refresh button plays sound on click", function(t)
    resetState()
    ensureTeleportPanel()

    QR.TeleportPanel.lastRefreshClickTime = 0
    local btn = QR.TeleportPanel.frame.refreshButton
    t:assertNotNil(btn, "TeleportPanel refresh button exists")

    local sounds = simulateOnClick(btn)
    t:assertGreaterThan(#sounds, 0, "PlaySound called on TeleportPanel refresh click")
end)

T:run("UX: WorldMapIntegration button click plays sound", function(t)
    resetState()
    ensureWorldMapIntegration()

    local btn = QR.WorldMapIntegration and QR.WorldMapIntegration.button
    t:assertNotNil(btn, "WorldMapIntegration button exists")
    if btn then
        local sounds = simulateOnClick(btn, "LeftButton")
        t:assertGreaterThan(#sounds, 0, "PlaySound called on WorldMap button click")
        if QR.WorldMapIntegration.HideFlyout then QR.WorldMapIntegration:HideFlyout() end
    end
end)

-------------------------------------------------------------------------------
-- 4. MinimapButton conditional OPEN/CLOSE sounds
-------------------------------------------------------------------------------

T:run("UX: MinimapButton left-click plays OPEN when route surface is hidden", function(t)
    resetState()
    ensureMinimapButton()
    ensureMainFrame()
    if QR.RouteTracker then QR.RouteTracker:Hide() end
    QR.MainFrame:Hide()

    local sounds = simulateOnClick(QR.MinimapButton.button, "LeftButton")
    local foundOpen = false
    for _, s in ipairs(sounds) do
        if s.soundID == SOUNDKIT.IG_MAINMENU_OPEN then
            foundOpen = true
            break
        end
    end
    t:assertTrue(foundOpen, "Plays OPEN sound when route is hidden")
    if QR.RouteTracker then QR.RouteTracker:Hide() end
    QR.MainFrame:Hide()
end)

T:run("UX: MinimapButton left-click plays CLOSE when route drawer is showing", function(t)
    resetState()
    ensureMinimapButton()
    ensureMainFrame()
    local savedMode = QR.db.routeViewMode
    QR.db.routeViewMode = "window"
    QR.MainFrame:Show("route")

    local sounds = simulateOnClick(QR.MinimapButton.button, "LeftButton")
    local foundClose = false
    for _, s in ipairs(sounds) do
        if s.soundID == SOUNDKIT.IG_MAINMENU_CLOSE then
            foundClose = true
            break
        end
    end
    t:assertTrue(foundClose, "Plays CLOSE sound when route drawer is showing")
    QR.MainFrame:Hide()
    QR.db.routeViewMode = savedMode
end)

T:run("UX: MinimapButton right-click plays OPEN when Teleport Atlas is hidden", function(t)
    resetState()
    ensureMinimapButton()
    if QR.TeleportPanel then QR.TeleportPanel:Hide() end

    local sounds = simulateOnClick(QR.MinimapButton.button, "RightButton")
    local foundOpen = false
    for _, s in ipairs(sounds) do
        if s.soundID == SOUNDKIT.IG_MAINMENU_OPEN then
            foundOpen = true
            break
        end
    end
    t:assertTrue(foundOpen, "Plays OPEN sound on right-click when Atlas is hidden")
    if QR.TeleportPanel then QR.TeleportPanel:Hide() end
end)

T:run("UX: MinimapButton right-click plays CLOSE when Teleport Atlas is showing", function(t)
    resetState()
    ensureMinimapButton()
    if QR.TeleportPanel then QR.TeleportPanel:Show() end

    local sounds = simulateOnClick(QR.MinimapButton.button, "RightButton")
    local foundClose = false
    for _, s in ipairs(sounds) do
        if s.soundID == SOUNDKIT.IG_MAINMENU_CLOSE then
            foundClose = true
            break
        end
    end
    t:assertTrue(foundClose, "Plays CLOSE sound on right-click when Atlas is showing")
    if QR.TeleportPanel then QR.TeleportPanel:Hide() end
end)

T:run("UX: MinimapButton middle-click toggles Settings / Wayfinder cleanly", function(t)
    resetState()
    ensureMinimapButton()
    local sounds = simulateOnClick(QR.MinimapButton.button, "MiddleButton")
    t:assertGreaterThan(#sounds, 0, "PlaySound called on middle-click")
    if QR.DestinationSearch and QR.DestinationSearch.HideDropdown then QR.DestinationSearch:HideDropdown() end
end)

-------------------------------------------------------------------------------
-- 5. AddExternalTooltipAttribution for Blizzard-owned hooks
-------------------------------------------------------------------------------

T:run("UX: AddExternalTooltipAttribution function exists and works", function(t)
    resetState()
    t:assertNotNil(QR.AddExternalTooltipAttribution, "QR.AddExternalTooltipAttribution function exists")
    t:assertEqual(type(QR.AddExternalTooltipAttribution), "function", "Is a function")

    resetTooltip()
    QR.AddExternalTooltipAttribution(GameTooltip)
    local foundQuickRoute = false
    for _, call in ipairs(GameTooltip._calls) do
        if call.method == "AddLine" and call.text and call.text:find("QuickRoute") then
            foundQuickRoute = true
            break
        end
    end
    t:assertTrue(foundQuickRoute, "AddExternalTooltipAttribution adds QuickRoute line")
end)

T:run("UX: AddExternalTooltipAttribution handles nil tooltip safely", function(t)
    resetState()
    QR.AddExternalTooltipAttribution(nil)
end)

T:run("UX: Deleted v3 branding helpers remain removed", function(t)
    t:assertNil(QR.AddMicroIcon, "AddMicroIcon removed in v4")
    t:assertNil(QR.AddTooltipBranding, "AddTooltipBranding removed in v4")
    t:assertNil(QR.MapSidebar, "MapSidebar removed in v4")
    t:assertNil(QR.MapTeleportButton, "MapTeleportButton removed in v4")
    t:assertNotNil(QR.MiniTeleportPanel, "MiniTeleportPanel compatibility facade preserved for callers")
end)

-------------------------------------------------------------------------------
-- 10. isShowing sync on OnHide
-------------------------------------------------------------------------------

T:run("UX: MainFrame OnHide resets isShowing", function(t)
    resetState()
    ensureMainFrame()

    QR.MainFrame.frame:Show()
    QR.MainFrame.isShowing = true
    QR.MainFrame.frame:Hide()
    t:assertFalse(QR.MainFrame.isShowing, "isShowing reset to false on real frame Hide")
end)

T:run("UX: TeleportPanel OnHide resets isShowing", function(t)
    resetState()
    ensureTeleportPanel()

    QR.TeleportPanel:Show()
    t:assertTrue(QR.TeleportPanel.isShowing, "TeleportPanel showing")
    QR.TeleportPanel.atlasFrame:Hide()
    t:assertFalse(QR.TeleportPanel.isShowing, "isShowing reset to false on OnHide")
end)

-------------------------------------------------------------------------------
-- 12. Comprehensive: every module's tooltip & OnLeave handlers work consistently
-------------------------------------------------------------------------------

T:run("UX: All tooltip OnEnter handlers show valid tooltip content", function(t)
    resetState()
    ensureUIFrame()
    ensureTeleportPanel()
    ensureMinimapButton()
    ensureWorldMapIntegration()

    local handlers = {}

    if QR.UI.frame then
        if QR.UI.frame.refreshButton then
            handlers[#handlers + 1] = { name = "UI.refreshButton", frame = QR.UI.frame.refreshButton }
        end
        if QR.UI.frame.copyDebugButton then
            handlers[#handlers + 1] = { name = "UI.copyDebugButton", frame = QR.UI.frame.copyDebugButton }
        end
        if QR.UI.frame.zoneDebugButton then
            handlers[#handlers + 1] = { name = "UI.zoneDebugButton", frame = QR.UI.frame.zoneDebugButton }
        end
    end

    if QR.TeleportPanel.frame and QR.TeleportPanel.frame.refreshButton then
        handlers[#handlers + 1] = { name = "TeleportPanel.refreshButton", frame = QR.TeleportPanel.frame.refreshButton }
    end

    if QR.MinimapButton.button then
        handlers[#handlers + 1] = { name = "MinimapButton", frame = QR.MinimapButton.button }
    end

    if QR.WorldMapIntegration and QR.WorldMapIntegration.button then
        handlers[#handlers + 1] = { name = "WorldMapIntegration.button", frame = QR.WorldMapIntegration.button }
    end

    t:assertGreaterThan(#handlers, 0, "Found tooltip handlers to test")

    local allPass = true
    local failures = {}
    for _, h in ipairs(handlers) do
        resetTooltip()
        local onEnter = h.frame._scripts and h.frame._scripts["OnEnter"]
        if onEnter then
            onEnter(h.frame)
            if not tooltipHasContent(GameTooltip._calls) then
                allPass = false
                failures[#failures + 1] = h.name
            end
        end
    end

    if not allPass then
        t:assertTrue(false, "Missing tooltip content in: " .. table.concat(failures, ", "))
    else
        t:assertTrue(true, "All " .. #handlers .. " tooltip handlers work cleanly")
    end
end)

T:run("UX: All OnLeave handlers call GameTooltip_Hide", function(t)
    resetState()
    ensureUIFrame()
    ensureTeleportPanel()
    ensureMinimapButton()
    ensureWorldMapIntegration()

    local handlers = {}

    if QR.UI.frame then
        if QR.UI.frame.refreshButton then
            handlers[#handlers + 1] = { name = "UI.refreshButton", frame = QR.UI.frame.refreshButton }
        end
        if QR.UI.frame.copyDebugButton then
            handlers[#handlers + 1] = { name = "UI.copyDebugButton", frame = QR.UI.frame.copyDebugButton }
        end
        if QR.UI.frame.zoneDebugButton then
            handlers[#handlers + 1] = { name = "UI.zoneDebugButton", frame = QR.UI.frame.zoneDebugButton }
        end
    end

    if QR.TeleportPanel.frame and QR.TeleportPanel.frame.refreshButton then
        handlers[#handlers + 1] = { name = "TeleportPanel.refreshButton", frame = QR.TeleportPanel.frame.refreshButton }
    end

    if QR.MinimapButton.button then
        handlers[#handlers + 1] = { name = "MinimapButton", frame = QR.MinimapButton.button }
    end

    if QR.WorldMapIntegration and QR.WorldMapIntegration.button then
        handlers[#handlers + 1] = { name = "WorldMapIntegration.button", frame = QR.WorldMapIntegration.button }
    end

    t:assertGreaterThan(#handlers, 0, "Found OnLeave handlers to test")

    local allPass = true
    local failures = {}
    for _, h in ipairs(handlers) do
        MockWoW.config.tooltipHideCalls = 0
        local onLeave = h.frame._scripts and h.frame._scripts["OnLeave"]
        if onLeave then
            onLeave(h.frame)
            if MockWoW.config.tooltipHideCalls == 0 then
                allPass = false
                failures[#failures + 1] = h.name
            end
        else
            allPass = false
            failures[#failures + 1] = h.name .. " (no OnLeave)"
        end
    end

    if not allPass then
        t:assertTrue(false, "Missing GameTooltip_Hide in: " .. table.concat(failures, ", "))
    else
        t:assertTrue(true, "All " .. #handlers .. " OnLeave handlers call GameTooltip_Hide")
    end
end)
