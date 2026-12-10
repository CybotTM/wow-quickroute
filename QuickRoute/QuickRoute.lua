-- QuickRoute.lua
local ADDON_NAME, QR = ...

-- Cache frequently-used globals for performance
local date = date
local pairs = pairs
local ipairs = ipairs
local type = type
local tostring = tostring
local pcall = pcall

-- Namespace setup
QR.version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("QuickRoute", "Version") or "dev"
QR.debugMode = false
-- WoW Forever (client game type "camelot"). The client loads QuickRoute_Camelot.toc
-- there, so the data is already Forever's; this flag is for the few places that
-- must say or do something different at runtime. A client that does not define
-- WOW_PROJECT_CAMELOT is not Forever.
QR.IsForever = WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT

-- Constants
local DB_VERSION = 1
local INIT_DELAY = 2

-------------------------------------------------------------------------------
-- Debug Log System (ring buffer)
-------------------------------------------------------------------------------
local LOG_MAX_ENTRIES = 200
local logBuffer = {}
local logIndex = 0
local logCount = 0

--- Add a message to the debug log
-- Reuses existing table entries in the circular buffer to reduce GC pressure
-- @param level string "INFO", "WARN", "ERROR", "DEBUG"
-- @param msg string The message to log
function QR:Log(level, msg)
    logIndex = (logIndex % LOG_MAX_ENTRIES) + 1
    local entry = logBuffer[logIndex]
    if entry then
        entry.time = date("%H:%M:%S")
        entry.level = level
        entry.msg = msg
    else
        logBuffer[logIndex] = { time = date("%H:%M:%S"), level = level, msg = msg }
    end
    if logCount < LOG_MAX_ENTRIES then
        logCount = logCount + 1
    end
    -- With the diagnostic trace on, the line is also kept in SavedVariables.
    -- Trace never logs, so this cannot recurse.
    local diagnostics = self.Diagnostics
    if self.db and self.db.diagnosticTrace and diagnostics and diagnostics.Trace then
        diagnostics:Trace("log", msg, nil, level)
    end
end

--- Get all log entries in chronological order
-- @return table Array of {time, level, msg} entries
function QR:GetLogEntries()
    local entries = {}
    if logCount == 0 then return entries end

    -- Start from oldest entry
    local start
    if logCount < LOG_MAX_ENTRIES then
        start = 1
    else
        start = (logIndex % LOG_MAX_ENTRIES) + 1
    end

    for i = 0, logCount - 1 do
        local idx = ((start - 1 + i) % LOG_MAX_ENTRIES) + 1
        if logBuffer[idx] then
            entries[#entries + 1] = logBuffer[idx]
        end
    end
    return entries
end

--- Clear all log entries
function QR:ClearLog()
    wipe(logBuffer)
    logIndex = 0
    logCount = 0
end

--- Print and log a message (replaces direct print calls)
-- @param msg string Message to print (can include WoW color codes)
function QR:Print(msg)
    print(msg)
    -- Strip color codes for clean log storage
    local cleanMsg = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    self:Log("INFO", cleanMsg)
end

--- Print and log a debug message (only if debugMode is on)
-- @param msg string Debug message
function QR:Debug(msg)
    if self.debugMode then
        local L = self.L
        local prefix = L and L["DEBUG_PREFIX"] or "|cFF00FF00QuickRoute|r: "
        print(prefix .. msg)
    end
    self:Log("DEBUG", msg)
end

--- Print and log a warning message
-- @param msg string Warning message
function QR:Warn(msg)
    local L = self.L
    local prefix = L and L["WARNING_PREFIX"] or "|cFFFF6600QuickRoute WARNING|r: "
    print(prefix .. msg)
    self:Log("WARN", msg)
end

--- Print and log an error message
-- @param msg string Error message
function QR:Error(msg)
    local L = self.L
    local prefix = L and L["ERROR_PREFIX"] or "|cFFFF0000QuickRoute ERROR:|r "
    print(prefix .. msg)
    self:Log("ERROR", msg)
end

-- Create main frame for event handling
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" and ... == ADDON_NAME then
        QR:Initialize()
    elseif event == "PLAYER_LOGIN" then
        QR:OnPlayerLogin()
    end
end)

function QR:Initialize()
    -- Initialize saved variables
    if type(QuickRouteDB) ~= "table" then QuickRouteDB = {} end

    -- Migration logic
    local currentVersion = tonumber(QuickRouteDB.dbVersion) or 0
    if currentVersion < DB_VERSION then
        -- Future migrations go here
        -- if currentVersion < 1 then ... end
        -- if currentVersion < 2 then ... end
        QuickRouteDB.dbVersion = DB_VERSION
    end

    -- Set defaults for missing keys (also validates types for existing keys)
    local defaults = {
        showMinimap = true,
        considerCooldowns = true,
        waypointPriority = "mappin",  -- "mappin", "quest", "tomtom"
        autoWaypoint = false,  -- Auto-set TomTom/native waypoint for first route step
        autoDestination = true,       -- Auto-show route on quest tracking change
        maxCooldownHours = 24,        -- Max cooldown filter (24 = no limit)
        loadingScreenTime = 5,        -- Loading screen time in seconds
        windowScale = 1.0,            -- Window scale (1.0 = 100%)
        availabilityFilter = "all",   -- Teleport panel filter: "all", "available", "ready"
        useIconButtons = false,       -- Replace button text with icons
        sidebarCollapsed = false,     -- Map sidebar collapsed state
        activeTab = "route",          -- Last active tab in unified window
        groupByDestination = false,   -- Group teleports by destination
        miniPanelView = "tiles",      -- Quick Teleports popup: "tiles", "table" or "journal"
        multiRouteTrips = {},        -- Pending trips, partitioned by character
        currencyVendors = {},         -- Verified merchant observations, partitioned by character
        hearthstoneBinds = {},        -- Observed inn bindings, partitioned by character
        diagnosticTrace = false,      -- Persist a diagnostic trace (Modules/Diagnostics.lua)
        dataCollection = false,       -- Opt-in: record observations into SavedVariables
        saveReminder = true,          -- Offer a reload while trace/survey/observation data is unsaved
        saveReminderMinutes = 20,     -- Minutes between save reminders
        saveReminderTimeout = 30,     -- Seconds a save reminder stays without interaction
    }
    for k, v in pairs(defaults) do
        if QuickRouteDB[k] == nil or type(QuickRouteDB[k]) ~= type(v) then
            QuickRouteDB[k] = v
        end
    end

    -- SavedVariables can outlive old settings ranges or be edited externally.
    -- Reject nonfinite values before passing them to frame APIs or graph costs.
    local ranges = {
        windowScale = { 0.75, 1.5 },
        loadingScreenTime = { 0, 30 },
        maxCooldownHours = { 1, 24 },
        saveReminderMinutes = { 5, 120 },
        saveReminderTimeout = { 10, 120 },
    }
    for key, range in pairs(ranges) do
        local value = QuickRouteDB[key]
        if value ~= value or value == math.huge or value == -math.huge then
            value = defaults[key]
        end
        QuickRouteDB[key] = math.max(range[1], math.min(range[2], value))
    end
    local choices = {
        activeTab = { route = true, teleports = true },
        waypointPriority = { mappin = true, quest = true, tomtom = true },
        availabilityFilter = { all = true, available = true, ready = true },
        miniPanelView = { tiles = true, table = true, journal = true },
    }
    for key, allowed in pairs(choices) do
        if not allowed[QuickRouteDB[key]] then QuickRouteDB[key] = defaults[key] end
    end

    self.db = QuickRouteDB

    -- First-run welcome message
    if not self.db.firstRunShown then
        local L = self.L
        local loadedMsg = L and L["ADDON_LOADED"] or "|cFF00FF00QuickRoute|r v%s loaded"
        local firstRunMsg = L and L["ADDON_FIRST_RUN"] or "Type |cFFFFFF00/qr|r to open or |cFFFFFF00/qrhelp|r for commands."
        print(string.format(loadedMsg, self.version) .. " " .. firstRunMsg)
        self.db.firstRunShown = true
    elseif self.debugMode then
        local L = self.L
        local loadedMsg = L and L["ADDON_LOADED"] or "|cFF00FF00QuickRoute|r v%s loaded"
        print(string.format(loadedMsg, self.version))
    end
end

function QR:OnPlayerLogin()
    -- Defer heavy initialization until player is fully loaded
    C_Timer.After(INIT_DELAY, function()
        if not self.db then
            self:Error("SavedVariables not initialized")
            return
        end
        -- Initialize dungeon data before graph build so nodes are available
        if QR.DungeonData then
            local ddOk, ddErr = pcall(function() QR.DungeonData:Initialize() end)
            if not ddOk then
                QR:Error("DungeonData init failed: " .. tostring(ddErr))
            end
        end

        local steps = {
            { "TravelRequirements", function() QR.TravelRequirements:Initialize() end },
            { "Hearthstone",        function() QR.Hearthstone:Initialize() end },
            { "TeleportDestinations", function() QR.TeleportDestinations:Initialize() end },
            { "Graph",              function() QR:InitializeGraph() end },
            { "PlayerTeleports",    function() QR:ScanPlayerTeleports() end },
            { "InventoryCombat",    function() QR.PlayerInventory:RegisterCombatCallback() end },
            { "SecureButtons",      function() QR.SecureButtons:Initialize() end },
            { "WaypointIntegration",function() QR.WaypointIntegration:Initialize() end },
            { "MainFrame",          function() QR.MainFrame:Initialize() end },
            { "UI",                 function() QR.UI:Initialize() end },
            { "RouteTracker",       function() QR.RouteTracker:Initialize() end },
            { "TeleportPanel",      function() QR.TeleportPanel:Initialize() end },
            { "MinimapButton",      function() QR.MinimapButton:Initialize() end },
            { "MiniTeleportPanel",  function() QR.MiniTeleportPanel:Initialize() end },
            { "MapSidebar",         function() QR.MapSidebar:Initialize() end },
            { "MapTeleportButton",  function() QR.MapTeleportButton:Initialize() end },
            { "QuestTeleportBtns",  function() QR.QuestTeleportButtons:Initialize() end },
            { "POIRouting",         function() QR.POIRouting:Initialize() end },
            { "EJButton",           function() if QR.EncounterJournalButton then QR.EncounterJournalButton:Initialize() end end },
            { "CurrencyPopupBtn",   function() if QR.CurrencyPopupButton then QR.CurrencyPopupButton:Initialize() end end },
            { "DungeonPicker",      function() QR.DungeonPicker:Initialize() end },
            { "DestinationSearch",  function() QR.DestinationSearch:Initialize() end },
            { "DungeonTravelOffer", function() QR.DungeonTravelOffer:Initialize() end },
            { "ServiceRouter",      function() QR.ServiceRouter:Initialize() end },
            { "MultiRoute",         function() QR.MultiRoute:Initialize() end },
            { "SettingsPanel",      function() QR.SettingsPanel:Initialize() end },
            { "ZoneSurvey",         function() QR.ZoneSurvey:Initialize() end },
            { "Diagnostics",        function() QR.Diagnostics:Initialize() end },
            { "DataCollection",     function() QR.DataCollection:Initialize() end },
        }
        for _, step in ipairs(steps) do
            local ok, err = pcall(step[2])
            if not ok then
                QR:Error("Init " .. step[1] .. " failed: " .. tostring(err))
            end
        end
    end)
end

-- The login builds the graph across frames (PathCalculator:BuildGraphAsync).
-- In one piece it took 140 to 245 ms of the frame in which the other addons
-- start as well. A route asked for before the build ends builds the graph
-- itself, as before.
function QR:InitializeGraph()
    QR.PathCalculator:BuildGraphAsync()
end

function QR:ScanPlayerTeleports()
    QR.PlayerInventory:ScanAll()
    local count = QR.PlayerInventory:GetTeleportCount()
    if self.debugMode then
        local L = self.L
        QR:Debug(string.format(L and L["FOUND_TELEPORTS"] or "Found %d teleport methods", count))
    end
end

-------------------------------------------------------------------------------
-- Centralized Combat State Manager
-- Single event frame for PLAYER_REGEN_DISABLED/ENABLED, replacing per-module
-- combat frames. Modules register callbacks via QR:RegisterCombatCallback().
-------------------------------------------------------------------------------

QR.inCombat = false

-- Internal: registered callbacks { { enter = func|nil, leave = func|nil }, ... }
local combatCallbacks = {}

--- Register callbacks to be invoked when the player enters/leaves combat.
-- Either callback may be nil to skip that event.
-- @param enterCallback function|nil Called on PLAYER_REGEN_DISABLED (entering combat)
-- @param leaveCallback function|nil Called on PLAYER_REGEN_ENABLED (leaving combat)
function QR:RegisterCombatCallback(enterCallback, leaveCallback)
    if type(enterCallback) ~= "function" then enterCallback = nil end
    if type(leaveCallback) ~= "function" then leaveCallback = nil end
    if not enterCallback and not leaveCallback then return end
    combatCallbacks[#combatCallbacks + 1] = {
        enter = enterCallback,
        leave = leaveCallback,
    }
end

--- True while the client is withholding data from addons.
-- Patch 12.0 introduced restriction states: under combat, an encounter, a
-- Mythic+ run, a PvP match, or map and chat restrictions, APIs marked
-- SecretWhenCooldownsRestricted hand back secret values instead of numbers.
-- Anything derived from them while a restriction is active is not to be
-- trusted once it lifts.
-- @return boolean, string|nil active, the restriction that is active
function QR:AreActionsRestricted()
    if not (C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
        and Enum and Enum.AddOnRestrictionType) then
        return false, nil
    end
    for name, value in pairs(Enum.AddOnRestrictionType) do
        local ok, active = pcall(C_RestrictedActions.IsAddOnRestrictionActive, value)
        if ok and active then
            return true, name
        end
    end
    return false, nil
end

-- Seconds after a fight in which background work (the quest buttons and
-- their routes) waits. Combat end is when the game and other addons do their
-- own work -- loot, achievements, boss mods -- and a background route that
-- starts then competes with it. A route the player asks for is not delayed.
QR.POST_COMBAT_GRACE = 10

--- Seconds left of the wait after the last fight, 0 when none is running.
-- A new fight restarts it from its end.
-- @return number
function QR:PostCombatGraceLeft()
    local ended = self.combatEndedAt
    if not ended or type(GetTime) ~= "function" then return 0 end
    local left = ended + (self.POST_COMBAT_GRACE or 0) - GetTime()
    return left > 0 and left or 0
end

-- Create and register the single combat event frame
do
    local combatFrame = CreateFrame("Frame")
    combatFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    combatFrame:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
    combatFrame:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            QR.inCombat = true
            for _, cb in ipairs(combatCallbacks) do
                if cb.enter then
                    local ok, err = pcall(cb.enter)
                    if not ok then
                        QR:Error("Combat enter callback error: " .. tostring(err))
                    end
                end
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            QR.inCombat = false
            QR.combatEndedAt = GetTime and GetTime() or nil
            for _, cb in ipairs(combatCallbacks) do
                if cb.leave then
                    local ok, err = pcall(cb.leave)
                    if not ok then
                        QR:Error("Combat leave callback error: " .. tostring(err))
                    end
                end
            end
        elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
            -- Cooldown data read while a restriction was active came back as
            -- secret values, so whatever the graph priced from it is stale the
            -- moment the restriction lifts. Marking the graph dirty re-reads it
            -- on the next route request rather than leaving wrong weights in
            -- place.
            local restricted, which = QR:AreActionsRestricted()
            QR:Debug("Addon restriction state changed: " ..
                (restricted and ("active (" .. tostring(which) .. ")") or "clear"))
            if not restricted and QR.PathCalculator then
                QR.PathCalculator.graphDirty = true
                QR.PathCalculator.dirtyReason = "restriction"
            end
        end
    end)
    -- Expose the frame for test access
    QR.combatFrame = combatFrame
end

-- Expose namespace globally only in debug mode (for /run inspection)
if QR.debugMode then
    _G.QuickRoute = QR
end

-- Help command
local function PrintHelp()
    print("|cFF00FF00QuickRoute|r - Commands:")
    print("  /qr - Toggle pathfinder window")
    print("  /qr show - Show window")
    print("  /qr hide - Hide window")
    print("  /qr settings - Open settings panel")
    print("  /qr minimap - Toggle minimap button")
    print("  /qr debug - Toggle debug mode")
    print("  /qr priority mappin|quest|tomtom - Set waypoint source priority")
    print("  /qr autowaypoint - Toggle auto-waypoint")
    print("  /qrdebug - Show waypoint detection info")
    print("  /qrdebug copy - Copy full debug info (markdown for bug reports)")
    print("  /qrteleports - Toggle the teleport inventory")
    print("  /qrdungeons - Toggle the dungeon and raid picker")
    print("  /qrinv - Show available teleports")
    print("  /qrcd - Show teleport cooldowns")
    print("  /qrwp - Calculate path to current waypoint")
    print("  /qrverifymap [mapID] - What the client and the addon each say about a map")
    print("  /qrwpcost - What resolving each tracked quest's waypoint costs, cold and warm")
    print("  /qrpath <mapID> <x> <y> - Calculate path to coordinates")
    print("  /qr ah - Route to nearest Auction House")
    print("  /qr bank - Route to nearest Bank")
    print("  /qr void - Route to nearest Void Storage")
    print("  /qr craft - Route to nearest Crafting Table")
    QR:Print("  /qr currency <ID or name> - Route to fastest known currency vendor")
    QR:Print("  /qr multi - Plan a trip through pasted or TomTom waypoints")
    print("  /qrdata [on||off||clear] - Local travel observations (stay on this computer)")
    print("  /qrscreenshot [all|route|teleport|search|mini] - Take UI screenshots")
    print("  /qrextract [zones|quests|portals|continent] - Extract data for development")
    QR:Print(QR.L["QUEST_ROUTE_USAGE"])
    QR:Print("/qr phases - " .. QR.L["PHASE_TITLE"])
    print("  Development: /qrscan, /qrgraph, /qrzone, /qrdebugpath, /qrtest graph")
end

SLASH_QRHELP1 = "/qrhelp"
SlashCmdList["QRHELP"] = PrintHelp

-------------------------------------------------------------------------------
-- Addon Compartment (WoW 10.x+) - minimap gear menu integration
-------------------------------------------------------------------------------
function QuickRoute_OnAddonCompartmentClick(addonName, buttonName)
    if buttonName == "RightButton" then
        if QR.MainFrame then
            QR.MainFrame:Toggle("teleports", "addon-compartment-right")
        end
    else
        if QR.MainFrame then
            QR.MainFrame:Toggle("route", "addon-compartment-left")
        end
    end
end

function QuickRoute_OnAddonCompartmentEnter(addonName, menuButtonFrame)
    local L = QR.L
    GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOPRIGHT", menuButtonFrame, "BOTTOMRIGHT", 0, 0)
    GameTooltip:AddLine(L["ADDON_TITLE"])
    GameTooltip:AddLine(L["TOOLTIP_MINIMAP_LEFT"], 0.7, 0.7, 0.7)
    GameTooltip:AddLine(L["TOOLTIP_MINIMAP_RIGHT"], 0.7, 0.7, 0.7)
    QR.AddTooltipBranding(GameTooltip)
    GameTooltip:Show()
end

function QuickRoute_OnAddonCompartmentLeave(addonName, menuButtonFrame)
    GameTooltip_Hide()
end
