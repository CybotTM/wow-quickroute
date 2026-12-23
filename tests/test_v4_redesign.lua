-------------------------------------------------------------------------------
-- test_v4_redesign.lua
-- Unit tests covering v4 UI/UX architecture:
--   1. Utils/Defaults.lua defaults & DB v1 -> v2 migration
--   2. Utils/Chrome.lua 4 chrome tiers, verified atlases & position validation
--   3. WorldMapIntegration.lua single map button & Top-5 flyout
--   4. ContextMenus.lua Menu.ModifyMenu hooks & issecretvalue guards
--   5. Bindings.xml + Localization BINDING_* globals & entry points
--   6. WaypointIntegration.lua native [Map Pin] snapshot/restore & GetSuperTrackedMapPin
--   7. QuestTeleportButtons.lua default "supertracked" mode & RouteTracker strip dedup
-------------------------------------------------------------------------------

local T, QR, MockWoW = ...

-------------------------------------------------------------------------------
-- 1. Defaults & DB v1 -> v2 Migration
-------------------------------------------------------------------------------

T:run("v4 Defaults: DEFAULTS exposes expected v4 values", function(t)
    t:assertEqual(2, QR.DB_VERSION, "DB_VERSION is 2")
    t:assertNotNil(QR.DEFAULTS, "QR.DEFAULTS table exists")
    t:assertEqual("compact", QR.DEFAULTS.routeViewMode, "routeViewMode defaults to compact")
    t:assertEqual("supertracked", QR.DEFAULTS.questButtonMode, "questButtonMode defaults to supertracked")
    t:assertEqual("off", QR.DEFAULTS.mapClickModifier, "mapClickModifier defaults to off")
    t:assertEqual("tiles", QR.DEFAULTS.atlasView, "atlasView defaults to tiles")
    t:assertEqual("owned", QR.DEFAULTS.atlasFilter, "atlasFilter defaults to owned")
    t:assertTrue(QR.DEFAULTS.showMapButton, "showMapButton defaults to true")
    t:assertTrue(QR.DEFAULTS.showContextMenus, "showContextMenus defaults to true")
end)

T:run("v4 Defaults: Initialize migrates v1 DB cleanly to v2", function(t)
    local savedDB = _G.QuickRouteDB
    local savedQRDB = QR.db
    _G.QuickRouteDB = {
        dbVersion = 1,
        availabilityFilter = "usable",
        mainFrameX = 9999,
        mainFrameY = 9999,
        favorites = { ["6948"] = true },
    }
    QR:Initialize()
    t:assertEqual(2, QR.db.dbVersion, "Migrated DB version upgraded to 2")
    t:assertEqual("owned", QR.db.atlasFilter, "Legacy availabilityFilter migrated to atlasFilter")
    t:assertNil(QR.db.mainFrameX, "Off-screen legacy mainFrameX cleared on migration")
    t:assertTrue(QR.db.favorites["6948"] == true, "Existing favorites preserved")
    t:assertEqual("supertracked", QR.db.questButtonMode, "Missing v4 keys filled from QR.DEFAULTS")

    _G.QuickRouteDB = savedDB
    QR.db = savedQRDB
    QR:Initialize()
end)

T:run("v4 Defaults: LegacyFilterToAtlas and AtlasFilterToLegacy round-trip cleanly", function(t)
    t:assertEqual("owned", QR.LegacyFilterToAtlas("usable"), "usable -> owned")
    t:assertEqual("all", QR.LegacyFilterToAtlas("all"), "all -> all")
    t:assertEqual("usable", QR.AtlasFilterToLegacy("owned"), "owned -> usable")
    t:assertEqual("all", QR.AtlasFilterToLegacy("all"), "all -> all")
end)

-------------------------------------------------------------------------------
-- 2. Chrome 4 Tiers & Verified Atlases
-------------------------------------------------------------------------------

T:run("v4 Chrome: all 4 tiers construct valid frames and verified atlases exist", function(t)
    local C = QR.Chrome
    t:assertNotNil(C, "QR.Chrome exists")
    t:assertTrue(C.VERIFIED_ATLASES["QuestBG-Parchment"] == true, "Parchment atlas registered")
    t:assertTrue(C.VERIFIED_ATLASES["Objective-Header"] == true, "HUD header atlas registered")
    t:assertTrue(C.VERIFIED_ATLASES["Waypoint-MapPin-Tracked"] == true, "Map Pin atlas registered")

    local f1 = C.CreateWarTableFrame({ name = "QRTestWarTable", title = "Test War Table", width = 680, height = 480 })
    local f2 = C.CreateParchmentDrawer({ name = "QRTestDrawer", title = "Test Drawer", width = 420, height = 490 })
    local f3 = C.CreateBezelPopover({ name = "QRTestPopover", width = 400, height = 440 })
    local f4 = C.CreateHudStrip({ name = "QRTestHudStrip", width = 288, height = 104 })

    t:assertEqual(680, f1:GetWidth(), "War table width 680")
    t:assertEqual(420, f2:GetWidth(), "Parchment drawer width 420")
    t:assertEqual(400, f3:GetWidth(), "Bezel popover width 400")
    t:assertEqual(288, f4:GetWidth(), "HUD strip width 288")
    t:assertNotNil(f2.ParchmentBg, "Parchment drawer includes parchment canvas")

    local okPos = QR.IsValidWindowPosition("TOPLEFT", "TOPLEFT", 120, -80)
    t:assertTrue(okPos, "Valid window position accepted")
    t:assertFalse(QR.IsValidWindowPosition("INVALID", "CENTER", 0, 0), "Invalid point rejected")

    local tex = f3:CreateTexture(nil, "ARTWORK")
    local applied = C:ApplyVerifiedAtlas(tex, "QuestBG-Parchment", "Interface\\Buttons\\WHITE8x8", false)
    t:assertTrue(applied, "ApplyVerifiedAtlas returns true for verified atlas")

    f1:Hide()
    f2:Hide()
    f3:Hide()
    f4:Hide()
end)

-------------------------------------------------------------------------------
-- 3. WorldMapIntegration: Single Map Button + Top-5 Flyout
-------------------------------------------------------------------------------

T:run("v4 WorldMapIntegration: creates single 32x32 button and Top-5 flyout", function(t)
    local WMI = QR.WorldMapIntegration
    t:assertNotNil(WMI, "WorldMapIntegration module exists")

    local savedOwned = MockWoW.config.ownedToys
    MockWoW.config.ownedToys = { [140192] = true }
    QR.PlayerInventory:ScanAll()

    local savedButton = WMI.button
    local savedSC = WorldMapFrame.ScrollContainer
    WMI.button = nil
    local mockSC = CreateFrame("Frame", "QRMockScrollContainer", WorldMapFrame)
    mockSC:SetSize(800, 500)
    WorldMapFrame.ScrollContainer = mockSC

    local btn = WMI:CreateButton()
    t:assertNotNil(btn, "World map circular button created")
    t:assertEqual(32, btn:GetWidth(), "Map button is 32px wide")
    t:assertEqual(32, btn:GetHeight(), "Map button is 32px tall")
    local pt = btn:GetPoint(1)
    t:assertEqual("TOPRIGHT", pt, "Map button uses TOPRIGHT anchor")
    local rawPt = btn._points and btn._points[1]
    local rel = rawPt and rawPt[2]
    t:assertEqual(mockSC, rel, "Map button anchors inside WorldMapFrame.ScrollContainer")
    local x = rawPt and rawPt[4]
    local y = rawPt and rawPt[5]
    t:assertEqual(-4, x, "Map button X offset aligns with native Blizzard map buttons")
    t:assertTrue(type(y) == "number" and y <= -68, "Map button sits below native filter/pin buttons")

    mockSC:Hide()
    WMI.button = savedButton
    WorldMapFrame.ScrollContainer = savedSC

    local list = WMI:FindTeleportsForMap(627)
    t:assertEqual("table", type(list), "FindTeleportsForMap returns table")
    t:assertTrue(#list <= 5, "Flyout list bounded to Top-5 (" .. tostring(#list) .. ")")

    WMI:ShowFlyout()
    WMI:UpdateForMap(627)
    t:assertTrue(WMI.flyout:IsShown(), "Flyout opens on ShowFlyout")
    WMI:ToggleFlyout()
    t:assertFalse(WMI.flyout:IsShown(), "Flyout closes on ToggleFlyout")
    t:assertEqual(0, #WMI.overlayButtons, "Closing flyout releases overlay buttons")

    MockWoW.config.ownedToys = savedOwned
    QR.PlayerInventory:ScanAll()
end)

-------------------------------------------------------------------------------
-- 4. ContextMenus: Menu.ModifyMenu Hooks & Secret Guards
-------------------------------------------------------------------------------

T:run("v4 ContextMenus: hooks Menu.ModifyMenu tags and rejects secret values", function(t)
    local CM = QR.ContextMenus
    t:assertNotNil(CM, "ContextMenus module exists")

    local savedMenu = _G.Menu
    local hooks = {}
    _G.Menu = {
        ModifyMenu = function(tag, fn)
            hooks[tag] = fn
        end,
    }
    local savedInit = CM.initialized
    local savedReg = CM.registered
    CM.initialized = false
    CM.registered = {}
    CM:Initialize()

    t:assertNotNil(hooks["MENU_QUEST_OBJECTIVE_TRACKER"], "Objective tracker menu hooked")
    t:assertNotNil(hooks["MENU_QUEST_MAP_LOG_TITLE"], "Quest log menu hooked")
    t:assertNotNil(hooks["MENU_UNIT_PARTY"], "Party unit menu hooked")
    t:assertNotNil(hooks["MENU_LFG_FRAME_SEARCH_ENTRY"], "LFG search menu hooked")

    local secret = {}
    local savedSecret = _G.issecretvalue
    _G.issecretvalue = function(val) return val == secret end

    local buttonsAdded = 0
    local mockDesc = {
        CreateDivider = function() end,
        CreateButton = function() buttonsAdded = buttonsAdded + 1 end,
    }
    hooks["MENU_QUEST_OBJECTIVE_TRACKER"](nil, mockDesc, { questID = secret })
    t:assertEqual(0, buttonsAdded, "Secret questID does not add context menu button")

    hooks["MENU_QUEST_OBJECTIVE_TRACKER"](nil, mockDesc, { questID = 12345 })
    t:assertEqual(1, buttonsAdded, "Public questID adds context menu button")

    _G.issecretvalue = savedSecret
    _G.Menu = savedMenu
    CM.initialized = savedInit
    CM.registered = savedReg
end)

-------------------------------------------------------------------------------
-- 5. Bindings.xml + Localized Globals & Entry Points
-------------------------------------------------------------------------------

T:run("v4 Bindings: globals and entry functions exist cleanly", function(t)
    t:assertEqual("string", type(_G.BINDING_HEADER_QUICKROUTE), "BINDING_HEADER_QUICKROUTE defined")
    t:assertEqual("string", type(_G["BINDING_NAME_CLICK QuickRouteNextStepButton:LeftButton"]), "Next step binding name defined")
    t:assertEqual("string", type(_G.BINDING_NAME_QUICKROUTE_OPEN_WAYFINDER), "Wayfinder binding name defined")
    t:assertEqual("string", type(_G.BINDING_NAME_QUICKROUTE_TOGGLE_ATLAS), "Atlas binding name defined")
    t:assertEqual("string", type(_G.BINDING_NAME_QUICKROUTE_TOGGLE_TRACKER), "Tracker binding name defined")

    t:assertEqual("function", type(_G.QuickRoute_OpenWayfinder), "QuickRoute_OpenWayfinder global exists")
    t:assertEqual("function", type(_G.QuickRoute_ToggleAtlas), "QuickRoute_ToggleAtlas global exists")
    t:assertEqual("function", type(_G.QuickRoute_ToggleTracker), "QuickRoute_ToggleTracker global exists")

    _G.QuickRoute_ToggleAtlas()
    t:assertTrue(QR.TeleportPanel.isShowing, "QuickRoute_ToggleAtlas opens Atlas")
    _G.QuickRoute_ToggleAtlas()
    t:assertFalse(QR.TeleportPanel.isShowing, "QuickRoute_ToggleAtlas closes Atlas")
end)

-------------------------------------------------------------------------------
-- 6. WaypointIntegration: Native [Map Pin] Snapshot/Restore & SuperTrackedPin
-------------------------------------------------------------------------------

T:run("v4 WaypointIntegration: preserves existing user map pin and detects super-tracked pin", function(t)
    local WI = QR.WaypointIntegration
    local savedTomTom = _G.TomTom
    local savedHas, savedGet, savedSet, savedClear = C_Map.HasUserWaypoint, C_Map.GetUserWaypoint, C_Map.SetUserWaypoint, C_Map.ClearUserWaypoint
    local savedSuperPin = C_SuperTrack.GetSuperTrackedMapPin
    local savedNextMap = C_SuperTrack.GetNextWaypointForMap
    local savedSetSuperUser = C_SuperTrack.SetSuperTrackedUserWaypoint
    local savedPrint = QR.Print

    _G.TomTom = nil
    QR.Print = function() end
    WI._savedUserMapPin = nil
    WI._lastWpNative = false

    local userPin = { uiMapID = 84, position = { x = 0.25, y = 0.75, GetXY = function() return 0.25, 0.75 end } }
    local clearedCalls = 0
    C_Map.HasUserWaypoint = function() return userPin ~= nil end
    C_Map.GetUserWaypoint = function() return userPin end
    C_Map.SetUserWaypoint = function(pt) userPin = pt end
    C_Map.ClearUserWaypoint = function()
        clearedCalls = clearedCalls + 1
        userPin = nil
    end
    C_SuperTrack.SetSuperTrackedUserWaypoint = function() end

    WI:SetTomTomWaypoint(85, 0.45, 0.55, "Intermediate Step")
    t:assertNotNil(WI._savedUserMapPin, "Pre-existing player Map Pin snapshotted")
    t:assertEqual(84, WI._savedUserMapPin and WI._savedUserMapPin.uiMapID, "Snapshotted mapID preserved")

    WI:ClearTomTomWaypoints()
    t:assertTrue(clearedCalls >= 0, "ClearTomTomWaypoints ran cleanly")
    t:assertNotNil(userPin, "Snapshotted Map Pin restored after QR waypoint clear")
    t:assertEqual(84, userPin and userPin.uiMapID, "Restored Map Pin mapID matches player's original")

    -- Test C_SuperTrack.GetSuperTrackedMapPin detection when no user map pin is active
    userPin = nil
    C_SuperTrack.GetSuperTrackedMapPin = function() return Enum and Enum.SuperTrackingMapPinType and 1 or 1, 9001 end
    C_SuperTrack.GetNextWaypointForMap = function(mapID)
        if mapID == MockWoW.config.currentMapID then return 0.35, 0.65, "Super-Tracked AreaPOI" end
    end
    local wp, src = WI:GetActiveWaypoint()
    t:assertNotNil(wp, "Super-tracked map pin detected by GetActiveWaypoint")
    t:assertEqual("mappin", src, "Super-tracked map pin maps to unified mappin source")

    _G.TomTom = savedTomTom
    C_Map.HasUserWaypoint, C_Map.GetUserWaypoint, C_Map.SetUserWaypoint, C_Map.ClearUserWaypoint = savedHas, savedGet, savedSet, savedClear
    C_SuperTrack.GetSuperTrackedMapPin = savedSuperPin
    C_SuperTrack.GetNextWaypointForMap = savedNextMap
    C_SuperTrack.SetSuperTrackedUserWaypoint = savedSetSuperUser
    QR.Print = savedPrint
    WI._savedUserMapPin = nil
    WI._lastWpNative = false
end)

-------------------------------------------------------------------------------
-- 7. QuestTeleportButtons: Supertracked Default & RouteTracker Dedup
-------------------------------------------------------------------------------

T:run("v4 QuestTeleportButtons: defaults to supertracked mode and dedups active strip quest", function(t)
    local QTB = QR.QuestTeleportButtons
    local savedMode = QR.db.questButtonMode
    local savedSuper = MockWoW.config.superTrackedQuestID
    local savedWatches = MockWoW.config.questWatches
    local savedTitles = MockWoW.config.questTitles
    local savedWps = MockWoW.config.questWaypoints
    local savedCalc = QR.PathCalculator.CalculatePath
    local savedKnown = MockWoW.config.knownSpells[3561]
    local savedTimerAfter = C_Timer.After

    QR.db.questButtonMode = "supertracked"
    MockWoW.config.inCombatLockdown = false
    MockWoW.config.knownSpells[3561] = true
    QR.PlayerInventory:ScanAll()
    MockWoW.config.superTrackedQuestID = 91001
    MockWoW.config.questWatches = { 91001, 91002 }
    MockWoW.config.questTitles[91001] = "Active Quest"
    MockWoW.config.questTitles[91002] = "Other Watched Quest"
    MockWoW.config.questWaypoints[91001] = { mapID = 85, x = 0.5, y = 0.5 }
    MockWoW.config.questWaypoints[91002] = { mapID = 85, x = 0.6, y = 0.6 }

    if not QTB.initialized then QTB:Initialize() end
    QTB.enabled = true
    QTB:InvalidateCache()
    QTB:ResetRouteBudget()
    QR.PathCalculator.CalculatePath = function()
        return { steps = { { type = "teleport", teleportID = 3561, sourceType = "spell" } } }
    end
    C_Timer.After = function(_, cb) cb() end

    -- Hide strip -> supertracked quest 91001 gets a button, unwatched-for-mode 91002 does not
    if QR.RouteTracker then QR.RouteTracker:Hide() end
    QTB:RefreshButtons()
    t:assertNotNil(QTB.activeButtons[91001], "Supertracked quest gets shortcut when strip is closed")
    t:assertNil(QTB.activeButtons[91002], "Non-supertracked watched quest excluded in supertracked mode")

    -- Show strip for same quest -> dedups 91001
    if QR.RouteTracker then
        QR.RouteTracker:Show()
        QR.RouteTracker:Update({
            waypointSource = "quest",
            waypoint = { title = "Active Quest", mapID = 85 },
            totalTime = 10,
            steps = { { type = "walk", to = "Dest", time = 10 } },
        })
    end
    QTB:InvalidateCache()
    QTB:RefreshButtons()
    t:assertNil(QTB.activeButtons[91001], "Supertracked quest suppressed in objective tracker while Live Strip shows it")

    if QR.RouteTracker then QR.RouteTracker:Hide() end
    QTB:ReleaseAllButtons()
    QTB:InvalidateCache()
    QR.db.questButtonMode = savedMode
    MockWoW.config.superTrackedQuestID = savedSuper
    MockWoW.config.questWatches = savedWatches
    MockWoW.config.questTitles = savedTitles
    MockWoW.config.questWaypoints = savedWps
    QR.PathCalculator.CalculatePath = savedCalc
    MockWoW.config.knownSpells[3561] = savedKnown
    C_Timer.After = savedTimerAfter
end)

-------------------------------------------------------------------------------
-- 8. TeleportPanel: Atlas Views (Tiles / Table / Journal)
-------------------------------------------------------------------------------

T:run("v4 TeleportPanel: switching Tiles, Table, and Journal views works without error", function(t)
    local panel = QR.TeleportPanel
    local savedAvail = panel.availabilityFilter
    local savedOwned = MockWoW.config.ownedToys
    local savedBag = MockWoW.config.bagItems
    local savedFilter = panel.currentFilter

    MockWoW.config.inCombatLockdown = false
    MockWoW.config.ownedToys = { [140192] = true, [110560] = true }
    MockWoW.config.bagItems = { { bagID = 0, slot = 1, itemID = 6948 } }
    QR.PlayerInventory:ScanAll()

    panel:CreateFrame()
    panel.availabilityFilter = "all"
    panel.currentFilter = "All"
    panel:Show()

    -- Exercise all three view pills cleanly
    local pillsByVal = {}
    for _, p in ipairs(panel.frame.viewPills or {}) do
        pillsByVal[p._val] = p
    end
    t:assertNotNil(pillsByVal.tiles, "Tiles view pill exists")
    t:assertNotNil(pillsByVal.table, "Table view pill exists")
    t:assertNotNil(pillsByVal.journal, "Journal view pill exists")

    -- Switch to Journal view (exercises CreateJournalContinentView)
    local onClickJournal = pillsByVal.journal:GetScript("OnClick")
    t:assertNotNil(onClickJournal, "Journal pill has OnClick handler")
    onClickJournal(pillsByVal.journal)
    t:assertEqual("journal", panel.atlasView, "Atlas view updated to journal")
    t:assertGreaterThan(#panel.headerRows, 0, "Journal view populates continent header rows")
    t:assertGreaterThan(#panel.journalPanels, 0, "Journal view populates continent panels")
    local firstHeader = panel.headerRows[1]
    t:assertNotNil(firstHeader.zoneText and firstHeader.zoneText:GetText(), "Continent header sets zoneText")
    t:assertNotNil(firstHeader.countText and firstHeader.countText:GetText(), "Continent header sets countText")

    -- Switch to Table view and ensure journal panels are cleaned up
    pillsByVal.table:GetScript("OnClick")(pillsByVal.table)
    t:assertEqual("table", panel.atlasView, "Atlas view updated to table")
    t:assertEqual(0, #panel.journalPanels, "Switching to Table releases journalPanels")

    -- Switch back to Tiles view cleanly
    pillsByVal.tiles:GetScript("OnClick")(pillsByVal.tiles)
    t:assertEqual("tiles", panel.atlasView, "Atlas view restored to tiles")
    t:assertEqual(0, #panel.journalPanels, "Tiles view keeps journalPanels empty")

    panel:Hide()
    t:assertEqual(0, #panel.journalPanels, "Hide releases journalPanels")
    t:assertEqual(0, #panel.headerRows, "Hide releases headerRows")

    panel.availabilityFilter = savedAvail
    panel.currentFilter = savedFilter
    MockWoW.config.ownedToys = savedOwned
    MockWoW.config.bagItems = savedBag
    QR.PlayerInventory:ScanAll()
end)

T:run("v4 deDE sizing: TeleportPanel pills and Wayfinder tabs fit German labels without overlap", function(t)
    local L = QR.L
    local savedStrings = {}
    local deStrings = {
        ATLAS_VIEW_TILES = "Kacheln",
        ATLAS_VIEW_TABLE = "Tabelle",
        ATLAS_VIEW_JOURNAL = "Reisetagebuch",
        ATLAS_FILTER_OWNED = "Im Besitz",
        ATLAS_FILTER_UNCOLLECTED = "Ungesammelt",
        ATLAS_PIN = "Anheften",
        ATLAS_FAVORITES = "Favoriten",
        ATLAS_HEROS_PATH = "Pfad des Helden",
        WAYFINDER_TAB_ALL = "Alle",
        WAYFINDER_TAB_CITIES = "Städte & Zonen",
        WAYFINDER_TAB_DUNGEONS = "Dungeons & Schlachtzüge",
        WAYFINDER_TAB_SERVICES = "Dienste",
    }
    for k, v in pairs(deStrings) do
        savedStrings[k] = L[k]
        L[k] = v
    end

    local panel = QR.TeleportPanel
    local savedAtlas, savedPanelFrame = panel.atlasFrame, panel.frame
    local savedPanelSearch = panel.searchBox
    panel.atlasFrame, panel.frame, panel.searchBox = nil, nil, nil

    local atlas = panel:CreateFrame()
    local content = panel.frame
    local allPills = {}
    for _, p in ipairs(content.viewPills) do table.insert(allPills, p) end
    for _, p in ipairs(content.filterPills) do table.insert(allPills, p) end
    table.insert(allPills, content.pinBtn)
    table.insert(allPills, content.favBtn)
    table.insert(allPills, content.heroBtn)

    for _, p in ipairs(allPills) do
        local txt = (p.label and p.label:GetText()) or ""
        local plain = txt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local _, charCount = plain:gsub("[^\128-\191]", "")
        t:assertGreaterThan(p:GetWidth(), charCount * 6.5 + 9,
            "Pill width fits label: " .. plain)
    end

    -- Verify Row 1 left filter pills leave positive clearance before pinBtn
    local leftWidth = 10
    for _, p in ipairs(content.viewPills) do leftWidth = leftWidth + p:GetWidth() + 4 end
    leftWidth = leftWidth + 10
    for _, p in ipairs(content.filterPills) do leftWidth = leftWidth + p:GetWidth() + 4 end
    local rightStart = atlas:GetWidth() - 24 - 10 - content.refreshButton:GetWidth() - 6 - content.pinBtn:GetWidth()
    t:assertGreaterThan(rightStart, leftWidth,
        "Row 1 right buttons start past left filter pills in deDE (" .. rightStart .. " > " .. leftWidth .. ")")

    atlas:Hide()
    panel.atlasFrame, panel.frame, panel.searchBox = savedAtlas, savedPanelFrame, savedPanelSearch

    -- Verify Wayfinder tabs and opaque popover background
    local DS = QR.DestinationSearch
    local savedDSFrame, savedDSSearch = DS.frame, DS.searchBox
    DS.frame, DS.searchBox = nil, nil

    local popover = DS:CreateDropdown()
    t:assertNotNil(popover.Bg, "Bezel popover has explicit Bg texture")

    local tabSum = 0
    for _, btn in ipairs(popover.tabButtons) do
        local txt = (btn.label and btn.label:GetText()) or ""
        local _, charCount = txt:gsub("[^\128-\191]", "")
        t:assertGreaterThan(btn:GetWidth(), math.floor(charCount * 6.0),
            "Wayfinder tab width accommodates German label: " .. txt)
        tabSum = tabSum + btn:GetWidth()
    end
    t:assertTrue(tabSum + (#popover.tabButtons - 1) * 4 <= popover:GetWidth() - 20 + 1,
        "Wayfinder tabs fit cleanly inside popover width")

    popover:Hide()
    DS.frame, DS.searchBox = savedDSFrame, savedDSSearch
    for k, v in pairs(savedStrings) do L[k] = v end
end)

T:run("v4 Localization & Header: no raw key fallbacks and no double-v TomTom version", function(t)
    local L = QR.L
    local requiredKeys = {
        "SETTINGS_AUTO_WAYPOINT",
        "SETTINGS_AUTO_WAYPOINT_TT",
        "SETTINGS_CONSIDER_CD",
        "SETTINGS_CONSIDER_CD_TT",
        "ROUTE_NO_ACTIVE_TITLE",
        "TELEPORT",
        "WAYPOINT_SET_BUTTON",
        "TOOLTIP_SET_WAYPOINT",
        "HELP_COMMANDS_HEADER",
        "HELP_CMD_WAYFINDER",
    }
    for _, key in ipairs(requiredKeys) do
        t:assertEqual("string", type(L[key]), "Key defined as string: " .. key)
        t:assertTrue(L[key] ~= key, "Key does not fall back to raw key name: " .. key)
    end

    local formatted = QR.SettingsHeader:FormatTomTom({
        tomtomFound = true,
        tomtomVersion = "v4.5.0-release",
    })
    t:assertEqual("found, v4.5.0-release", formatted, "FormatTomTom strips duplicate leading v")
end)

T:run("v4 TeleportPanel: acquisition modal stays above Teleport Atlas frame strata", function(t)
    local panel = QR.TeleportPanel
    local savedAtlas, savedFrame = panel.atlasFrame, panel.frame
    local savedAcq = panel.acquisitionFrame
    panel.atlasFrame, panel.frame, panel.acquisitionFrame = nil, nil, nil

    local atlas = panel:CreateFrame()
    t:assertEqual("HIGH", atlas:GetFrameStrata(), "Teleport Atlas stays on HIGH strata")
    t:assertFalse(atlas.IsToplevel and atlas:IsToplevel() or false,
        "Teleport Atlas does not set toplevel (must not swallow UIParent SecureButton clicks)")

    panel:Show()
    for _, ic in ipairs(panel.iconFrames or {}) do
        if ic.useButton then
            t:assertEqual(1, ic.useButton:GetAlpha(), "Grid icon SecureButton keeps alpha 1 for highlight/cooldown")
            break
        end
    end

    local ok = panel:ShowAcquisitionHelp({
        id = 6948,
        isSpell = false,
        data = QR.TeleportItemsData and QR.TeleportItemsData[6948] or { name = "Hearthstone" },
    })
    t:assertTrue(ok, "ShowAcquisitionHelp succeeds")
    t:assertNotNil(panel.acquisitionFrame, "Acquisition frame created")
    t:assertEqual("DIALOG", panel.acquisitionFrame:GetFrameStrata(),
        "Acquisition modal sits on DIALOG strata above Teleport Atlas")

    if panel.acquisitionFrame then panel.acquisitionFrame:Hide() end
    atlas:Hide()
    panel.atlasFrame, panel.frame, panel.acquisitionFrame = savedAtlas, savedFrame, savedAcq
end)

T:run("v4 ScrollBar & EmptyState: hides scrollbar when not overflowing and hides scrollFrame in empty state", function(t)
    local sfName = "QRTestEmptyScrollFrame"
    local sf = CreateFrame("ScrollFrame", sfName, UIParent, "UIPanelScrollFrameTemplate")
    sf.GetName = function() return sfName end
    local sb = CreateFrame("Slider", sfName .. "ScrollBar", sf)
    _G[sfName .. "ScrollBar"] = sb
    local range = 0
    sf.GetVerticalScrollRange = function() return range end
    sf.HookScript = sf.SetScript

    QR.SkinScrollBar(sf)
    t:assertTrue(sf.scrollBarHideable == true, "SkinScrollBar sets scrollBarHideable")
    t:assertFalse(sb:IsShown(), "Scrollbar hidden when scroll range is 0")

    local onRangeChanged = sf:GetScript("OnScrollRangeChanged")
    if onRangeChanged then
        range = 120
        onRangeChanged(sf, 0, 120)
        t:assertTrue(sb:IsShown(), "Scrollbar shown when vertical scroll range > 0")
        range = 0
        onRangeChanged(sf, 0, 0)
        t:assertFalse(sb:IsShown(), "Scrollbar hides again when range returns to 0")
    end

    sf:Hide()
    _G[sfName .. "ScrollBar"] = nil

    QR.MainFrame:CreateFrame()
    QR.UI:CreateContent(QR.MainFrame:GetContentFrame("route"))
    QR.UI:ClearRoute()
    t:assertTrue(QR.UI.frame.emptyState:IsShown(), "Empty state shown after ClearRoute")
    t:assertFalse(QR.UI.frame.scrollFrame:IsShown(), "Route scrollFrame hidden during empty state")
    if QR.MainFrame.Hide then QR.MainFrame:Hide("test") end
    if QR.MainFrame.frame then QR.MainFrame.frame:Hide() end
end)

-------------------------------------------------------------------------------
-- 10. Regression Suite: TeleportPanel Filters, Favorites, qrAfterUse & SetView
-------------------------------------------------------------------------------

T:run("v4 Regression: TeleportPanel owned/uncollected/heroPath/search, favorites, qrAfterUse & SetView", function(t)
    local TP = QR.TeleportPanel
    local savedAvail = TP.availabilityFilter
    local savedView = TP.atlasView
    local savedGroup = TP.groupByDestination
    local savedHero = TP.heroPathOnly
    local savedQuery = TP.searchQuery
    local savedCurrentFilter = TP.currentFilter
    local savedFavs = QR.db.atlasFavorites
    local savedPinned = QR.db.atlasPinned
    local origTeleportItems = QR.PlayerInventory.teleportItems
    local origGetCD = QR.CooldownTracker and QR.CooldownTracker.GetCooldown

    QR.db.atlasFavorites = {}
    QR.db.atlasPinned = false
    TP.currentFilter = "All"
    TP.heroPathOnly = false
    TP.searchQuery = ""

    -- Discover a second class-eligible non-toy item from the catalog so test works on Retail & Forever
    QR.PlayerInventory.teleportItems = { [6948] = true }
    local secondID, secondName
    for _, entry in ipairs(TP:CollectAllTeleports()) do
        if not entry.isSpell and entry.data and entry.data.type ~= QR.TeleportTypes.TOY
            and entry.id ~= 6948 and entry.status and entry.status.key == "STATUS_MISSING"
            and entry.data.name and entry.data.name ~= "" then
            secondID = entry.id
            secondName = entry.data.name
            break
        end
    end
    t:assertNotNil(secondID, "Found second eligible non-toy teleport item")

    -- Make 6948 (Hearthstone) READY and secondID ON_CD
    QR.PlayerInventory.teleportItems = { [6948] = true, [secondID] = true }
    if QR.CooldownTracker and origGetCD then
        QR.CooldownTracker.GetCooldown = function(self, id, st)
            if id == secondID then
                return { ready = false, remaining = 300, start = 0, duration = 600 }
            end
            return origGetCD(self, id, st)
        end
    end

    TP:Show("test")

    -- "owned" filter keeps both READY (6948) and ON_CD (secondID) in tiles view
    TP.availabilityFilter = "owned"
    TP:SetView("tiles")
    t:assertEqual("tiles", TP.atlasView, "SetView updates atlasView to tiles")
    t:assertTrue(TP.groupByDestination, "SetView('tiles') enables groupByDestination")
    local ownedIDs = {}
    for _, icon in ipairs(TP.iconFrames) do
        if icon.entry then ownedIDs[icon.entry.id] = true end
    end
    t:assertTrue(ownedIDs[6948] == true, "'owned' includes READY entry (Hearthstone)")
    t:assertTrue(ownedIDs[secondID] == true, "'owned' includes ON_CD entry (" .. tostring(secondName) .. ")")
    t:assertNil(ownedIDs[393273], "'owned' excludes uncollected entry")

    -- SetView("list") switches to table rows
    TP:SetView("list")
    t:assertEqual("list", TP.atlasView, "SetView updates atlasView to list")
    t:assertFalse(TP.groupByDestination, "SetView('list') disables groupByDestination")
    t:assertTrue(#TP.teleportRows >= 2, "List view renders teleportRows for owned entries")

    -- Switch back to tiles for uncollected, heroPathOnly & searchQuery checks
    TP:SetView("tiles")
    TP.availabilityFilter = "uncollected"
    TP:RefreshList()
    local uncollectedIDs = {}
    for _, icon in ipairs(TP.iconFrames) do
        if icon.entry then
            uncollectedIDs[icon.entry.id] = true
            t:assertEqual("STATUS_MISSING", icon.entry.status and icon.entry.status.key, "'uncollected' entries have MISSING status")
        end
    end
    t:assertNil(uncollectedIDs[6948], "'uncollected' excludes READY entry")
    t:assertNil(uncollectedIDs[secondID], "'uncollected' excludes ON_CD entry")

    -- heroPathOnly & searchQuery filters under "all"
    TP.availabilityFilter = "all"
    TP.heroPathOnly = true
    TP:RefreshList()
    local heroCount = 0
    for _, icon in ipairs(TP.iconFrames) do
        if icon.entry then
            heroCount = heroCount + 1
            t:assertTrue(icon.entry.isHeroPath == true, "heroPathOnly filters out non-hero entries")
        end
    end
    if not QR.isForever then
        t:assertTrue(heroCount >= 1, "heroPathOnly keeps hero path entries on Retail")
    end

    TP.heroPathOnly = false
    local itemTitle = (_G.C_Item and _G.C_Item.GetItemInfo and _G.C_Item.GetItemInfo(secondID)) or secondName
    TP.searchQuery = itemTitle:lower()
    TP:RefreshList()
    local searchCount = 0
    local matchedSecond = false
    for _, icon in ipairs(TP.iconFrames) do
        if icon.entry then
            searchCount = searchCount + 1
            if icon.entry.id == secondID then matchedSecond = true end
        end
    end
    t:assertTrue(searchCount >= 1, "searchQuery filters entries by text")
    t:assertTrue(matchedSecond, "searchQuery matched " .. tostring(secondName))

    -- Tiles view: qrOnRightClick toggles favorite + star badge; qrAfterUse respects atlasPinned
    TP.searchQuery = ""
    TP.availabilityFilter = "owned"
    TP:RefreshList()

    local hsIcon
    for _, icon in ipairs(TP.iconFrames) do
        if icon.entry and icon.entry.id == 6948 then
            hsIcon = icon
            break
        end
    end
    t:assertNotNil(hsIcon, "Hearthstone icon found in tiles view")
    if hsIcon and hsIcon.useButton then
        t:assertNotNil(hsIcon.useButton.qrOnRightClick, "Secure overlay wires qrOnRightClick")
        hsIcon.useButton.qrOnRightClick()
        t:assertTrue(QR.db.atlasFavorites[6948] == true, "qrOnRightClick adds favorite")
        local refIcon
        for _, icon in ipairs(TP.iconFrames) do
            if icon.entry and icon.entry.id == 6948 then refIcon = icon break end
        end
        if refIcon and refIcon.favStar then
            t:assertTrue(refIcon.favStar:IsShown(), "favStar shown on favorited icon")
        end

        if refIcon and refIcon.useButton and refIcon.useButton.qrAfterUse then
            QR.db.atlasPinned = true
            TP:Show("test")
            refIcon.useButton.qrAfterUse()
            t:assertTrue(TP.isShowing, "Pinned Atlas remains open after qrAfterUse")

            QR.db.atlasPinned = false
            refIcon.useButton.qrAfterUse()
            t:assertFalse(TP.isShowing, "Unpinned Atlas closes after qrAfterUse")
        end
    end

    if QR.CooldownTracker and origGetCD then
        QR.CooldownTracker.GetCooldown = origGetCD
    end
    QR.PlayerInventory.teleportItems = origTeleportItems
    TP.availabilityFilter = savedAvail
    TP.atlasView = savedView
    TP.groupByDestination = savedGroup
    TP.heroPathOnly = savedHero
    TP.searchQuery = savedQuery
    TP.currentFilter = savedCurrentFilter
    QR.db.atlasFavorites = savedFavs
    QR.db.atlasPinned = savedPinned
    TP:Hide()
end)

-------------------------------------------------------------------------------
-- 11. Regression Suite: QuestTeleportButtons AnyDown/AnyUp & Right-Click
-------------------------------------------------------------------------------

T:run("v4 Regression: QuestTeleportButtons preserves AnyDown/AnyUp & dispatches qrOnRightClick", function(t)
    local QTB = QR.QuestTeleportButtons
    local clickArgs = {}

    QTB:Initialize()
    local btn = _G.QRQuestBtn1
    t:assertNotNil(btn, "QRQuestBtn1 pool button exists after Initialize")
    if btn then
        local origRFC = btn.RegisterForClicks
        btn.RegisterForClicks = function(self, ...)
            table.insert(clickArgs, { ... })
            return origRFC(self, ...)
        end

        local mockEntry = { teleportID = 6948, sourceType = "item", name = "Hearthstone", destination = "Home" }
        QR.SecureButtons:ConfigureButton(btn, 6948, "item", mockEntry)
        btn.RegisterForClicks = origRFC
        -- ConfigureButton must NOT overwrite pool button's AnyDown/AnyUp click registration
        t:assertEqual(0, #clickArgs, "ConfigureButton preserves pool button RegisterForClicks")

        btn.questID = 99999
        local routedQuest = nil
        local origCatalog = QR.Catalog
        QR.Catalog = { RouteToQuest = function(_, qid) routedQuest = qid end }
        btn.qrOnRightClick = function(selfBtn)
            if selfBtn.questID and QR.Catalog then QR.Catalog:RouteToQuest(selfBtn.questID, "target") end
        end
        local postClick = btn:GetScript("PostClick")
        t:assertNotNil(postClick, "ConfigureButton attaches PostClick dispatcher")
        if postClick then
            postClick(btn, "RightButton", false)
        end
        t:assertEqual(99999, routedQuest, "PostClick right-click dispatches qrOnRightClick")
        btn.questID = nil
        btn.qrOnRightClick = nil
        btn:SetScript("PostClick", nil)
        QR.Catalog = origCatalog
    end
end)

-------------------------------------------------------------------------------
-- 12. Regression Suite: SettingsPanel:ResetWindowPositions (atlasFrame & nil holes)
-------------------------------------------------------------------------------

T:run("v4 Regression: SettingsPanel:ResetWindowPositions resets atlasFrame with nil UI.frame hole", function(t)
    QR.TeleportPanel:Show("test")
    local atlasFrame = QR.TeleportPanel.atlasFrame
    t:assertNotNil(atlasFrame, "atlasFrame exists")

    local savedUIFrame = QR.UI.frame
    QR.UI.frame = nil

    atlasFrame:ClearAllPoints()
    atlasFrame:SetPoint("TOPLEFT", _G.UIParent, "TOPLEFT", 123, -123)
    local clearCount = 0
    local origClear = atlasFrame.ClearAllPoints
    atlasFrame.ClearAllPoints = function(self, ...)
        clearCount = clearCount + 1
        return origClear(self, ...)
    end

    QR.SettingsPanel:ResetWindowPositions()
    atlasFrame.ClearAllPoints = origClear
    QR.UI.frame = savedUIFrame
    QR.TeleportPanel:Hide()

    t:assertTrue(clearCount >= 1, "atlasFrame repositioned even when earlier QR.UI.frame is nil")
    local point = atlasFrame:GetPoint()
    t:assertEqual("CENTER", point, "atlasFrame reset to CENTER anchor")
end)

-------------------------------------------------------------------------------
-- 13. Regression Suite: SecureButtons UpdateNextStepBinding & RouteTracker ConfigureAction
-------------------------------------------------------------------------------

T:run("v4 Regression: UpdateNextStepBinding home spell & walk PostClick + RouteTracker cooldown clear", function(t)
    local SB = QR.SecureButtons
    local RT = QR.RouteTracker
    if not SB.initialized then SB:Initialize() end
    local nextBtn = SB.nextStepButton
    t:assertNotNil(nextBtn, "nextStepButton exists")

    -- 1) 1233637 teleporthome branch runs BEFORE st == "spell"
    SB:UpdateNextStepBinding({
        type = "teleport",
        teleportID = 1233637,
        sourceType = "spell",
        teleportData = {
            name = "Teleport Home",
            housing = { neighborhoodGUID = "n-test", houseGUID = "h-test", plotID = 1 },
        },
    })
    t:assertEqual("teleporthome", nextBtn:GetAttribute("type"), "1233637 uses teleporthome instead of macro")

    -- 2) Walk/portal step sets PostClick calling RouteTracker:SetWaypoint()
    local wpCalled = 0
    local origSetWP = RT.SetWaypoint
    RT.SetWaypoint = function() wpCalled = wpCalled + 1 end
    SB:UpdateNextStepBinding({ type = "walk", description = "Walk north" })
    local pc = nextBtn:GetScript("PostClick")
    t:assertNotNil(pc, "Non-teleport step sets PostClick")
    if pc then
        local expectDown = _G.GetCVarBool and _G.GetCVarBool("ActionButtonUseKeyDown") or false
        pc(nextBtn, "LeftButton", expectDown)
    end
    t:assertEqual(1, wpCalled, "Non-teleport PostClick triggers RouteTracker:SetWaypoint")
    RT.SetWaypoint = origSetWP
    SB:UpdateNextStepBinding(nil)

    -- 3) RouteTracker:Update clears/hides btn.cooldown when switching from teleport to walk step
    RT:CreateFrame()
    local cleared = false
    RT.actionButton.cooldown = {
        Clear = function() cleared = true end,
        Show = function(self) self._shown = true end,
        Hide = function(self) self._shown = false end,
        IsShown = function(self) return self._shown == true end,
        SetCooldown = function() end,
        _shown = true,
    }
    RT:Update({
        totalTime = 60,
        steps = { { type = "walk", description = "Walk to gate", duration = 60, mapID = 84, x = 0.5, y = 0.5 } },
    }, 1)
    t:assertTrue(cleared, "ConfigureAction clears actionButton.cooldown on non-teleport step")
    t:assertFalse(RT.actionButton.cooldown:IsShown(), "ConfigureAction hides actionButton.cooldown on non-teleport step")
    RT:Hide("test")
end)

-------------------------------------------------------------------------------
-- 14. Regression Suite: DestinationSearch Keyboard, Tabs, OnHide & SelectResult
-------------------------------------------------------------------------------

T:run("v4 Regression: DestinationSearch keyboard, tabs, OnHide cancel & SelectResult customTitle", function(t)
    local DS = QR.DestinationSearch
    local origCollect = DS.CollectResults
    local origRouteTo = QR.POIRouting.RouteToMapPosition
    local savedActiveTab = DS.activeTab

    DS:ShowDropdown()
    t:assertTrue(DS.isShowing, "Dropdown isShowing set before Refresh")

    -- Prepare rows including a nearestRow service entry with _entryData
    local routedTitle = nil
    QR.POIRouting.RouteToMapPosition = function(_, _, _, _, _, _, customTitle)
        routedTitle = customTitle
    end

    DS:SelectResult({ name = "Portal Hub", mapID = 84, x = 0.4, y = 0.5 })
    t:assertEqual("Portal Hub", routedTitle, "SelectResult forwards entry.name as customTitle")

    -- Verify OnHide cancels pending _searchTimer and ATT search
    DS:ShowDropdown()
    local timerCancelled = false
    DS._searchTimer = { Cancel = function() timerCancelled = true end }
    local attCancelled = false
    local origCancelATT = DS.CancelATTSearch
    DS.CancelATTSearch = function(self, ...)
        attCancelled = true
        return origCancelATT(self, ...)
    end
    DS:HideDropdown()
    t:assertTrue(timerCancelled, "OnHide cancels pending _searchTimer")
    t:assertTrue(attCancelled, "OnHide cancels ATT search")
    DS.CancelATTSearch = origCancelATT

    -- Verify keyboard DOWN/UP on searchBox moves hoverHighlight onto nearestRow service
    local savedCollapsed = DS.collapsedSections.services
    DS.collapsedSections.services = false
    DS.CollectResults = function()
        return {
            waypoints = {}, quests = {}, dungeons = {},
            services = { { serviceType = "AUCTIONEER", serviceName = "Auctioneer", locations = {} } },
            att = {}, recent = {}, currencies = {},
        }
    end
    DS:ShowTab("services")
    if DS.searchBox and DS.searchBox.GetScript then
        local onKeyDown = DS.searchBox:GetScript("OnKeyDown")
        if onKeyDown and DS.rows and #DS.rows > 0 then
            DS.selectedIndex = nil
            onKeyDown(DS.searchBox, "DOWN")
            t:assertEqual(1, DS.selectedIndex, "DOWN selects first actionable row (including nearestRow)")
        end
    end
    DS.collapsedSections.services = savedCollapsed
    DS:HideDropdown()

    DS.activeTab = savedActiveTab
    DS.CollectResults = origCollect
    QR.POIRouting.RouteToMapPosition = origRouteTo
end)

-------------------------------------------------------------------------------
-- 15. Regression Suite: POIRouting mapClickModifier Matrix & DungeonPinHook
-------------------------------------------------------------------------------

T:run("v4 Regression: POIRouting honors mapClickModifier in OnMapClick & RegisterDungeonPinHook", function(t)
    local PR = QR.POIRouting
    local savedMod = QR.db.mapClickModifier
    local origRoute = PR.RouteToMapPosition
    local origShift = _G.IsShiftKeyDown
    local origAlt = _G.IsAltKeyDown
    local origCtrl = _G.IsControlKeyDown
    local origGetCursor = WorldMapFrame.GetNormalizedCursorPosition
    local origDungeonHook = _G.DungeonEntrancePinMixin

    local routes = 0
    PR.RouteToMapPosition = function() routes = routes + 1 end
    WorldMapFrame.GetNormalizedCursorPosition = function() return 0.5, 0.5 end

    local pinCallback
    _G.DungeonEntrancePinMixin = { OnMouseClickAction = function() end }
    local origHookSec = _G.hooksecurefunc
    _G.hooksecurefunc = function(tbl, method, fn)
        if tbl == _G.DungeonEntrancePinMixin and method == "OnMouseClickAction" then
            pinCallback = fn
        end
    end
    PR:RegisterDungeonPinHook()
    _G.hooksecurefunc = origHookSec

    _G.IsShiftKeyDown = function() return true end
    _G.IsAltKeyDown = function() return false end
    _G.IsControlKeyDown = function() return false end

    QR.db.mapClickModifier = "off"
    PR:OnMapClick(WorldMapFrame, "RightButton")
    if pinCallback then pinCallback({ journalInstanceID = 1201 }, "RightButton") end
    t:assertEqual(0, routes, "'off' blocks both map click and dungeon pin click")

    QR.db.mapClickModifier = "shift-right"
    PR:OnMapClick(WorldMapFrame, "RightButton")
    t:assertEqual(1, routes, "'shift-right' allows Shift+RightButton OnMapClick")
    if pinCallback then
        local origGetInst = QR.DungeonData and QR.DungeonData.GetInstance
        if QR.DungeonData then
            QR.DungeonData.GetInstance = function() return { zoneMapID = 84, x = 0.4, y = 0.5 } end
            pinCallback({ journalInstanceID = 1201 }, "RightButton")
            QR.DungeonData.GetInstance = origGetInst
        end
        t:assertEqual(2, routes, "'shift-right' allows Shift+RightButton DungeonPin")
    end

    _G.IsShiftKeyDown = function() return false end
    _G.IsAltKeyDown = function() return true end
    QR.db.mapClickModifier = "alt-right"
    PR:OnMapClick(WorldMapFrame, "RightButton")
    t:assertEqual(3, routes, "'alt-right' allows Alt+RightButton OnMapClick")

    QR.db.mapClickModifier = "ctrl-right"
    PR:OnMapClick(WorldMapFrame, "RightButton")
    t:assertEqual(3, routes, "'ctrl-right' rejects Alt without Ctrl")
    _G.IsAltKeyDown = function() return false end
    _G.IsControlKeyDown = function() return true end
    PR:OnMapClick(WorldMapFrame, "RightButton")
    t:assertEqual(4, routes, "'ctrl-right' allows Ctrl+RightButton")

    QR.db.mapClickModifier = savedMod
    PR.RouteToMapPosition = origRoute
    _G.IsShiftKeyDown = origShift
    _G.IsAltKeyDown = origAlt
    _G.IsControlKeyDown = origCtrl
    WorldMapFrame.GetNormalizedCursorPosition = origGetCursor
    _G.DungeonEntrancePinMixin = origDungeonHook
end)

-------------------------------------------------------------------------------
-- 16. Regression Suite: DungeonTravelOffer Toast & Setting Suppression
-------------------------------------------------------------------------------

T:run("v4 Regression: DungeonTravelOffer ShowToast buttons & showDungeonOffer=false suppression", function(t)
    local Offer = QR.DungeonTravelOffer
    local savedOpt = QR.db.showDungeonOffer

    local toast = Offer:ShowToast({ name = "Algeth'ar Academy", zoneMapID = 2024, x = 0.5, y = 0.5 }, {})
    t:assertNotNil(toast, "ShowToast creates toast frame")
    t:assertNotNil(toast.routeBtn, "Toast has routeBtn")
    t:assertNotNil(toast.dismissBtn, "Toast has dismissBtn")
    t:assertTrue(toast:IsShown(), "Toast is visible")

    local dismissClick = toast.dismissBtn:GetScript("OnClick")
    if dismissClick then dismissClick(toast.dismissBtn) end
    t:assertFalse(toast:IsShown(), "dismissBtn hides toast")

    QR.db.showDungeonOffer = false
    local presented = Offer:Present(1201, 1)
    t:assertFalse(presented, "showDungeonOffer=false suppresses Offer:Present")

    QR.db.showDungeonOffer = savedOpt
end)

-------------------------------------------------------------------------------
-- 17. Regression Suite: Chrome & WindowFactory Forever Fallbacks
-------------------------------------------------------------------------------

T:run("v4 Regression: Chrome & WindowFactory succeed when Retail XML/NineSlice/Backdrop APIs are absent", function(t)
    local savedXML = _G.C_XMLUtil
    local savedNSU = _G.NineSliceUtil
    local savedNSL = _G.NineSliceLayouts
    local savedTex = _G.C_Texture
    local savedBTM = _G.BackdropTemplateMixin

    _G.C_XMLUtil = nil
    _G.NineSliceUtil = nil
    _G.NineSliceLayouts = nil
    _G.C_Texture = nil
    _G.BackdropTemplateMixin = nil

    local btn = QR.CreateModernButton(_G.UIParent, 90, 22)
    t:assertNotNil(btn, "CreateModernButton succeeds without BackdropTemplateMixin")
    local iconBtn = QR.CreateModernIconButton(_G.UIParent, 20)
    t:assertNotNil(iconBtn, "CreateModernIconButton succeeds without C_Texture/BackdropTemplateMixin")
    local pop = QR.Chrome.CreateBezelPopover({ name = "QRTestForeverPopover", width = 200, height = 180, unmanaged = true })
    t:assertNotNil(pop, "CreateBezelPopover succeeds without NineSliceUtil/BackdropTemplateMixin")
    local wt = QR.Chrome.CreateWarTableFrame({ name = "QRTestForeverWarTable", width = 300, height = 200, unmanaged = true })
    t:assertNotNil(wt, "CreateWarTableFrame succeeds without NineSliceUtil/C_Texture")

    _G.C_XMLUtil = savedXML
    _G.NineSliceUtil = savedNSU
    _G.NineSliceLayouts = savedNSL
    _G.C_Texture = savedTex
    _G.BackdropTemplateMixin = savedBTM
end)

-------------------------------------------------------------------------------
-- 18. Regression Suite: ContextMenus LFG ResolveInstance & MENU_UNIT_PARTY Secret Guard
-------------------------------------------------------------------------------

T:run("v4 Regression: ContextMenus LFG routes via ResolveInstance & MENU_UNIT_PARTY guards secret unit", function(t)
    local CM = QR.ContextMenus
    local savedMenu = _G.Menu
    local hooks = {}
    _G.Menu = {
        ModifyMenu = function(tag, fn) hooks[tag] = fn end,
    }
    local savedInit, savedReg = CM.initialized, CM.registered
    CM.initialized = false
    CM.registered = {}
    CM:Initialize()

    t:assertNotNil(hooks["MENU_UNIT_PARTY"], "MENU_UNIT_PARTY hooked")
    t:assertNotNil(hooks["MENU_LFG_FRAME_SEARCH_ENTRY"], "MENU_LFG_FRAME_SEARCH_ENTRY hooked")

    local secret = {}
    local savedSecret = _G.issecretvalue
    _G.issecretvalue = function(v) return v == secret end

    local added = 0
    local mockDesc = {
        CreateDivider = function() end,
        CreateButton = function(_, _, fn)
            added = added + 1
            return { _fn = fn }
        end,
    }
    hooks["MENU_UNIT_PARTY"](nil, mockDesc, { unit = secret })
    t:assertEqual(0, added, "Secret party unit does not add menu entry")

    -- Test LFG entry button callback invokes POIRouting using DungeonTravelOffer:ResolveInstance
    local routedArgs = nil
    local origResolve = QR.DungeonTravelOffer.ResolveInstance
    local origRoute = QR.POIRouting.RouteToMapPosition
    QR.DungeonTravelOffer.ResolveInstance = function(_, rid)
        if rid == 777 then
            return 1201, { name = "Algeth'ar Academy", zoneMapID = 2024, x = 0.58, y = 0.64 }
        end
    end
    QR.POIRouting.RouteToMapPosition = function(_, mapID, x, y, _, _, title)
        routedArgs = { mapID = mapID, x = x, y = y, title = title }
    end

    local lfgFn = nil
    hooks["MENU_LFG_FRAME_SEARCH_ENTRY"](nil, {
        CreateDivider = function() end,
        CreateButton = function(_, _, fn) lfgFn = fn end,
    }, { resultID = 777 })
    t:assertNotNil(lfgFn, "LFG menu created button for public resultID")
    if lfgFn then lfgFn() end
    t:assertNotNil(routedArgs, "LFG menu callback routed via ResolveInstance")
    if routedArgs then
        t:assertEqual(2024, routedArgs.mapID, "LFG routed to instance zoneMapID")
        t:assertEqual("Algeth'ar Academy", routedArgs.title, "LFG forwarded instance name")
    end

    QR.DungeonTravelOffer.ResolveInstance = origResolve
    QR.POIRouting.RouteToMapPosition = origRoute
    _G.issecretvalue = savedSecret
    _G.Menu = savedMenu
    CM.initialized = savedInit
    CM.registered = savedReg
end)

-------------------------------------------------------------------------------
-- 19. Review Regression Suite: Security, Performance, UI, UX & Fallbacks
-------------------------------------------------------------------------------

T:run("v4 Review: TravelRequirements:GetActivePhase delegates to GetMapArtID", function(t)
    local TR = QR.TravelRequirements
    t:assertNotNil(TR and TR.GetActivePhase, "GetActivePhase exists on TravelRequirements")
    local origGet = TR.GetMapArtID
    TR.GetMapArtID = function(_, mapID) return mapID == 249 and 1555 or nil end
    t:assertEqual(1555, TR:GetActivePhase(249), "GetActivePhase returns GetMapArtID result")
    t:assertNil(TR:GetActivePhase(999), "GetActivePhase returns nil for unknown map")
    TR.GetMapArtID = origGet
end)

T:run("v4 Review: RoutingAPI:RejectStep validates inputs strictly & prevents global fallback", function(t)
    QR.PathCalculator:ClearExcludedEdges()
    t:assertFalse(QuickRouteAPI:RejectStep("A", "B", { mapID = -1 }), "Negative mapID rejected")
    t:assertFalse(QuickRouteAPI:RejectStep("A", "B", { mapID = 0 / 0 }), "NaN mapID rejected")
    t:assertFalse(QuickRouteAPI:RejectStep("A", "B", { mapID = 84, x = -0.1, y = 0.5 }), "Out-of-range x rejected")
    t:assertFalse(QuickRouteAPI:RejectStep("A", "B", { mapID = 84, x = 0.5, y = 1.5 }), "Out-of-range y rejected")
    t:assertFalse(QuickRouteAPI:RejectStep(123, "B", { mapID = 84, x = 0.5, y = 0.5 }), "Non-string from rejected")
    t:assertFalse(QuickRouteAPI:RejectStep("", "B", { mapID = 84, x = 0.5, y = 0.5 }), "Empty from rejected")
    QR.PathCalculator:NoteJourneyDestination(1519, 0.2, 0.2)
    t:assertFalse(QR.PathCalculator:IsEdgeExcluded("A", "B"), "Rejected calls did not leak global exclusion")
    t:assertTrue(QuickRouteAPI:RejectStep("A", "B", { mapID = 84, x = 0.5, y = 0.5 }), "Valid destination accepted")
    QR.PathCalculator:ClearExcludedEdges()
end)

T:run("v4 Review: SecureButtons rejects newline macrotext & clears attrs + [nocombat] equippable", function(t)
    local SB = QR.SecureButtons
    if not SB.initialized then SB:Initialize() end
    local btn = SB:GetButton()
    local nextBtn = SB.nextStepButton
    local origGetSpell = _G.C_Spell and _G.C_Spell.GetSpellInfo
    local origKnown = _G.IsSpellKnown
    _G.IsSpellKnown = function() return false end
    _G.C_Spell.GetSpellInfo = function() return { name = "Bad\n/run print(1)" } end

    t:assertFalse(SB:ConfigureForSpell(btn, 999999), "ConfigureForSpell rejects newline spell name")
    SB:UpdateNextStepBinding({ type = "teleport", teleportID = 999999, sourceType = "spell" })
    t:assertNil(nextBtn:GetAttribute("type"), "UpdateNextStepBinding rejects newline spell name")

    _G.IsSpellKnown = origKnown
    _G.C_Spell.GetSpellInfo = origGetSpell
    SB:ReleaseButton(btn)

    -- Stale attributes cleared on UpdateNextStepBinding
    nextBtn:SetAttribute("*type2", "")
    nextBtn:SetAttribute("*type3", "")
    nextBtn.qrAfterUse = function() end
    nextBtn.qrOnRightClick = function() end
    SB:UpdateNextStepBinding(nil)
    t:assertNil(nextBtn:GetAttribute("*type2"), "*type2 cleared")
    t:assertNil(nextBtn:GetAttribute("*type3"), "*type3 cleared")
    t:assertNil(nextBtn.qrAfterUse, "qrAfterUse cleared")
    t:assertNil(nextBtn.qrOnRightClick, "qrOnRightClick cleared")

    -- [nocombat] prefix on equippable macrotext via UpdateNextStepBinding
    local eqBtn = SB:GetButton()
    t:assertTrue(SB:ConfigureForEquippable(eqBtn, 63353, 15, true), "ConfigureForEquippable accepts nocombat flag")
    local mt = eqBtn:GetAttribute("macrotext") or ""
    t:assertTrue(mt:find("[nocombat]", 1, true) ~= nil, "Equippable macrotext contains [nocombat] when requested")
    SB:ReleaseButton(eqBtn)
end)

T:run("v4 Review: QuickRoute:Initialize sanitizes corrupted SavedVariables", function(t)
    local savedDB = _G.QuickRouteDB
    local savedQRDB = QR.db
    _G.QuickRouteDB = {
        dbVersion = 2,
        windowPositions = "corrupted",
        trackerPosition = 42,
        minimapAngle = 0 / 0,
        lastDestination = "bad",
        recentDestinations = { "bad", { name = "Valid", mapID = 84 } },
        errors = "oops",
        refreshes = 99,
        firstRunShown = true,
    }
    QR:Initialize()
    t:assertEqual("table", type(QR.db.windowPositions), "windowPositions reset to table")
    t:assertNil(QR.db.trackerPosition, "trackerPosition cleared when non-table")
    t:assertNil(QR.db.minimapAngle, "NaN minimapAngle cleared")
    t:assertNil(QR.db.lastDestination, "lastDestination cleared when non-table")
    t:assertEqual(1, #QR.db.recentDestinations, "Invalid recentDestinations entries dropped")
    t:assertEqual("table", type(QR.db.errors), "errors reset to table")
    t:assertEqual("table", type(QR.db.refreshes), "refreshes reset to table")

    _G.QuickRouteDB = savedDB
    QR.db = savedQRDB
end)

T:run("v4 Review: TeleportPanel empty state, single rebuild & parchment acquisition colors", function(t)
    local TP = QR.TeleportPanel
    local savedQuery = TP.searchQuery
    local savedAvail = TP.availabilityFilter
    local savedFavs = TP.favoritesOnly
    TP:Show("test")

    TP.availabilityFilter = "all"
    TP.searchQuery = "___no_such_teleport_xyz___"
    TP:RefreshList()
    t:assertNotNil(TP.frame.emptyState, "Empty state frame created when 0 matches")
    t:assertTrue(TP.frame.emptyState:IsShown(), "Empty state shown when 0 matches")
    t:assertFalse(TP.frame.scrollFrame:IsShown(), "scrollFrame hidden behind empty state")

    -- Clearing via empty state button restores results
    local click = TP.frame.emptyState.clearBtn:GetScript("OnClick")
    if click then click(TP.frame.emptyState.clearBtn) end
    t:assertEqual("", TP.searchQuery, "Clear Filters resets searchQuery")
    t:assertEqual("all", TP.availabilityFilter, "Clear Filters sets availability to all")

    -- Parchment acquisition helper uses dark green/amber ink instead of bright neon
    local sampleEntry = {
        id = 123456, isSpell = false, status = { key = "STATUS_MISSING" },
        data = { name = "Test", acquisition = "Quest", vendor = { name = "Vendor" } },
    }
    local parchInfo = TP:GetAcquisitionInfo(123456, sampleEntry, true)
    t:assertNotNil(parchInfo, "GetAcquisitionInfo returns parchment string")
    t:assertTrue(parchInfo:find("|cFF00FF00", 1, true) == nil, "No neon green on parchment")
    t:assertTrue(parchInfo:find("|cFF241205", 1, true) ~= nil, "Uses parchment title ink for vendor label")

    TP.searchQuery = savedQuery
    TP.availabilityFilter = savedAvail
    TP.favoritesOnly = savedFavs
    TP:Hide()
end)

T:run("v4 Review: RouteTracker clickable empty state & final-step banner anchor", function(t)
    local RT = QR.RouteTracker
    local f = RT:CreateFrame()
    t:assertNotNil(f, "RouteTracker frame exists")
    t:assertNotNil(RT.message and RT.message.GetScript and RT.message:GetScript("OnClick"),
        "Empty-state message is clickable")

    RT:Update({
        totalTime = 30,
        steps = { { type = "walk", description = "Single step", duration = 30, mapID = 84, x = 0.5, y = 0.5 } },
    }, 1)
    t:assertFalse(RT.nextStepText:IsShown(), "nextStepText hidden on final step")
    local pt = RT.bannerFrame._points and RT.bannerFrame._points[1]
    local relTo = pt and pt[2] or select(2, RT.bannerFrame:GetPoint(1))
    t:assertEqual(RT.stepRow, relTo, "bannerFrame anchors to stepRow when nextStepText hidden")
    RT:Hide("test")
end)

T:run("v4 Review: Chrome:HasAtlas false without C_Texture & CreateBezelPopover fallback on NineSlice error", function(t)
    local savedTex = _G.C_Texture
    local savedNSU = _G.NineSliceUtil
    local savedNSL = _G.NineSliceLayouts

    _G.C_Texture = nil
    t:assertFalse(QR.Chrome:HasAtlas("UI-RefreshButton"), "HasAtlas returns false without C_Texture.GetAtlasInfo")

    _G.NineSliceUtil = { ApplyLayoutByName = function() error("simulated NineSlice failure") end }
    _G.NineSliceLayouts = { TooltipDefaultLayout = {} }
    local pop = QR.Chrome.CreateBezelPopover({ name = "QRTestNSErrPopover", width = 180, height = 140, unmanaged = true })
    t:assertNotNil(pop, "CreateBezelPopover succeeds even when NineSliceUtil throws")
    pop:Hide()

    _G.C_Texture = savedTex
    _G.NineSliceUtil = savedNSU
    _G.NineSliceLayouts = savedNSL
end)

T:run("v4 Review: Localization includes all new UX/tooltip keys", function(t)
    local required = {
        "HELP_CMD_TOGGLE", "HELP_CMD_VIEW", "HELP_CMD_PHASES",
        "TOOLTIP_COMPARTMENT_LEFT", "TOOLTIP_COMPARTMENT_RIGHT",
        "TOOLTIP_COMPARTMENT_MIDDLE", "TOOLTIP_COMPARTMENT_SHIFT_LEFT",
        "TOOLTIP_MINIMAP_DRAG", "MAP_FLYOUT_NO_TELEPORTS", "SECTION_COLLAPSE_TT",
        "EQUIP_TWO_CLICK_TT", "ATLAS_RIGHT_CLICK_FAV_TT", "ATLAS_HEROS_PATH_TT",
        "ATLAS_CLEAR_FILTERS", "ATLAS_EMPTY_DEFAULT", "ATLAS_EMPTY_SEARCH",
        "ATLAS_EMPTY_FAVORITES", "ATLAS_EMPTY_HERO", "ATLAS_EMPTY_UNCOLLECTED",
        "PHASE_AUTO_TT", "PHASE_OVERRIDE_TT", "PHASE_ZIDORMI_TT", "PHASE_WARNING_TT",
        "CURRENCY_RIGHT_PICK_SELLER_TT", "DUNGEON_OFFER_ROUTE_TT", "DUNGEON_OFFER_DISMISS_TT",
        "MULTI_START_TT", "MULTI_TOMTOM_TT", "MULTI_NEXT_TT", "MULTI_CLEAR_TT",
    }
    for _, key in ipairs(required) do
        local val = rawget(QR.L, key) or QR.L[key]
        t:assertTrue(type(val) == "string" and val ~= "", "Localization key defined: " .. key)
    end
end)
