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
local DB_VERSION = QR.DB_VERSION or 2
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
    if issecretvalue and issecretvalue(msg) then return end
    local text = type(msg) == "string" and msg or tostring(msg)
    print(text)
    -- Strip color codes for clean log storage
    local cleanMsg = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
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
    if currentVersion < 2 then
        -- v2 migration: unify teleport filter, atlas view, and default HUD mode
        if QuickRouteDB.availabilityFilter ~= nil and QuickRouteDB.atlasFilter == nil then
            QuickRouteDB.atlasFilter = QR.LegacyFilterToAtlas
                and QR.LegacyFilterToAtlas(QuickRouteDB.availabilityFilter) or "owned"
        end
        if QuickRouteDB.miniPanelView ~= nil and QuickRouteDB.atlasView == nil then
            QuickRouteDB.atlasView = QuickRouteDB.miniPanelView
        end
        if QuickRouteDB.routeViewMode == nil then
            QuickRouteDB.routeViewMode = "compact"
        end
        -- Clamp legacy window offsets if resized windows would exceed viewport
        local mx, my = QuickRouteDB.mainFrameX, QuickRouteDB.mainFrameY
        if (mx ~= nil and not (QR.IsPublicNumber(mx) and math.abs(mx) <= 2000))
            or (my ~= nil and not (QR.IsPublicNumber(my) and math.abs(my) <= 2000)) then
            QuickRouteDB.mainFrameX = nil
            QuickRouteDB.mainFrameY = nil
        end
    end
    if currentVersion < DB_VERSION then
        QuickRouteDB.dbVersion = DB_VERSION
    end

    -- Set defaults for missing keys (also validates types for existing keys)
    local defaults = QR.DEFAULTS or {}
    for k, v in pairs(defaults) do
        if QuickRouteDB[k] == nil or type(QuickRouteDB[k]) ~= type(v) then
            if type(v) == "table" then
                QuickRouteDB[k] = {}
            else
                QuickRouteDB[k] = v
            end
        end
    end

    -- SavedVariables can outlive old settings ranges or be edited externally.
    -- Reject nonfinite values before passing them to frame APIs or graph costs.
    local ranges = QR.DB_RANGES or {}
    for key, range in pairs(ranges) do
        local value = QuickRouteDB[key]
        if value ~= value or value == math.huge or value == -math.huge then
            value = defaults[key]
        end
        QuickRouteDB[key] = math.max(range[1], math.min(range[2], value))
    end
    local choices = QR.DB_CHOICES or {}
    for key, allowed in pairs(choices) do
        if not allowed[QuickRouteDB[key]] then QuickRouteDB[key] = defaults[key] end
    end
    -- Keep legacy aliases aligned with canonical v2 fields
    if QR.AtlasFilterToLegacy then
        QuickRouteDB.availabilityFilter = QR.AtlasFilterToLegacy(QuickRouteDB.atlasFilter)
    end
    QuickRouteDB.miniPanelView = QuickRouteDB.atlasView

    -- Sanitize nested / non-DEFAULTS SavedVariables stores against tampering/corruption
    if QuickRouteDB.windowPositions ~= nil and type(QuickRouteDB.windowPositions) ~= "table" then
        QuickRouteDB.windowPositions = {}
    end
    if QuickRouteDB.trackerPosition ~= nil and type(QuickRouteDB.trackerPosition) ~= "table" then
        QuickRouteDB.trackerPosition = nil
    end
    if QuickRouteDB.minimapAngle ~= nil and not QR.IsPublicNumber(QuickRouteDB.minimapAngle) then
        QuickRouteDB.minimapAngle = nil
    end
    if QuickRouteDB.lastDestination ~= nil then
        local ld = QuickRouteDB.lastDestination
        if type(ld) ~= "table" or not QR.IsPublicPositiveInt(ld.mapID) then
            QuickRouteDB.lastDestination = nil
        end
    end
    if type(QuickRouteDB.recentDestinations) == "table" then
        local cleanRecent = {}
        for _, entry in ipairs(QuickRouteDB.recentDestinations) do
            if type(entry) == "table" and QR.IsPublicString(entry.name) and entry.name ~= "" then
                table.insert(cleanRecent, entry)
            end
        end
        QuickRouteDB.recentDestinations = cleanRecent
    else
        QuickRouteDB.recentDestinations = {}
    end
    if QuickRouteDB.errors ~= nil and type(QuickRouteDB.errors) ~= "table" then
        QuickRouteDB.errors = {}
    end
    if QuickRouteDB.refreshes ~= nil and type(QuickRouteDB.refreshes) ~= "table" then
        QuickRouteDB.refreshes = {}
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
            { "TravelRequirements",   function() if QR.TravelRequirements then QR.TravelRequirements:Initialize() end end },
            { "Hearthstone",          function() if QR.Hearthstone then QR.Hearthstone:Initialize() end end },
            { "TeleportDestinations", function() if QR.TeleportDestinations then QR.TeleportDestinations:Initialize() end end },
            { "Graph",                function() QR:InitializeGraph() end },
            { "PlayerTeleports",      function() QR:ScanPlayerTeleports() end },
            { "InventoryCombat",      function() if QR.PlayerInventory then QR.PlayerInventory:RegisterCombatCallback() end end },
            { "SecureButtons",        function() if QR.SecureButtons then QR.SecureButtons:Initialize() end end },
            { "WaypointIntegration",  function() if QR.WaypointIntegration then QR.WaypointIntegration:Initialize() end end },
            { "MainFrame",            function() if QR.MainFrame then QR.MainFrame:Initialize() end end },
            { "UI",                   function() if QR.UI then QR.UI:Initialize() end end },
            { "RouteTracker",         function() if QR.RouteTracker then QR.RouteTracker:Initialize() end end },
            { "TeleportPanel",        function() if QR.TeleportPanel then QR.TeleportPanel:Initialize() end end },
            { "MinimapButton",        function() if QR.MinimapButton then QR.MinimapButton:Initialize() end end },
            { "WorldMapIntegration",  function() if QR.WorldMapIntegration then QR.WorldMapIntegration:Initialize() end end },
            { "ContextMenus",         function() if QR.ContextMenus then QR.ContextMenus:Initialize() end end },
            { "QuestTeleportBtns",    function() if QR.QuestTeleportButtons then QR.QuestTeleportButtons:Initialize() end end },
            { "POIRouting",           function() if QR.POIRouting then QR.POIRouting:Initialize() end end },
            { "EJButton",             function() if QR.EncounterJournalButton then QR.EncounterJournalButton:Initialize() end end },
            { "CurrencyPopupBtn",     function() if QR.CurrencyPopupButton then QR.CurrencyPopupButton:Initialize() end end },
            { "DestinationSearch",    function() if QR.DestinationSearch then QR.DestinationSearch:Initialize() end end },
            { "DungeonTravelOffer",   function() if QR.DungeonTravelOffer then QR.DungeonTravelOffer:Initialize() end end },
            { "ServiceRouter",        function() if QR.ServiceRouter then QR.ServiceRouter:Initialize() end end },
            { "MultiRoute",           function() if QR.MultiRoute then QR.MultiRoute:Initialize() end end },
            { "PhasePanel",           function() if QR.PhasePanel then QR.PhasePanel:Initialize() end end },
            { "SettingsPanel",        function() if QR.SettingsPanel then QR.SettingsPanel:Initialize() end end },
            { "ZoneSurvey",           function() if QR.ZoneSurvey then QR.ZoneSurvey:Initialize() end end },
            { "Diagnostics",          function() if QR.Diagnostics then QR.Diagnostics:Initialize() end end },
            { "DataCollection",       function() if QR.DataCollection then QR.DataCollection:Initialize() end end },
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
    pcall(combatFrame.RegisterEvent, combatFrame, "ADDON_RESTRICTION_STATE_CHANGED")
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

-- Help command (clean user-facing summary; dev tools live under /qr dev)
local function PrintHelp()
    local L = QR.L or {}
    QR:Print("|cFFFFD100QuickRoute|r — " .. (L["HELP_COMMANDS_HEADER"] or "Commands:"))
    QR:Print("  /qr  — " .. (L["HELP_CMD_TOGGLE"] or "Toggle QuickRoute route / Live Travel Strip"))
    QR:Print("  /qr to <place>  — " .. (L["HELP_CMD_TO"] or "Find fastest route to a destination"))
    QR:Print("  /qr tp||atlas  — " .. (L["HELP_CMD_ATLAS"] or "Toggle Teleport Atlas"))
    QR:Print("  /qr compact||window  — " .. (L["HELP_CMD_VIEW"] or "Switch Live Travel Strip / Route Drawer"))
    QR:Print("  /qr ah||bank||void||craft  — " .. (L["HELP_CMD_SERVICE"] or "Route to nearest service"))
    QR:Print("  /qr currency <name||ID>  — " .. (L["HELP_CMD_CURRENCY"] or "Route to currency vendor"))
    QR:Print("  /qr multi  — " .. (L["HELP_CMD_MULTI"] or "Plan a multi-stop trip"))
    QR:Print("  /qr phases  — " .. (L["HELP_CMD_PHASES"] or "Open zone phase / Zidormi controls"))
    QR:Print("  /qr settings  — " .. (L["HELP_CMD_SETTINGS"] or "Open addon settings"))
    QR:Print("  /qr dev  — " .. (L["HELP_CMD_DEV"] or "Developer & diagnostic tools"))
end

SLASH_QRHELP1 = "/qrhelp"
QR.ShowSlashHelp = PrintHelp
SlashCmdList["QRHELP"] = PrintHelp

-------------------------------------------------------------------------------
-- Global Keybinding Entry Points (Bindings.xml)
-------------------------------------------------------------------------------
function QuickRoute_OpenWayfinder()
    if QR.DestinationSearch and QR.DestinationSearch.ToggleStandalone then
        QR.DestinationSearch:ToggleStandalone()
    elseif QR.MainFrame then
        QR.MainFrame:Toggle("route", "keybind-wayfinder")
    end
end

function QuickRoute_ToggleAtlas()
    if QR.TeleportPanel and QR.TeleportPanel.Toggle then
        QR.TeleportPanel:Toggle("keybind-atlas")
    elseif QR.MainFrame then
        QR.MainFrame:Toggle("teleports", "keybind-atlas")
    end
end

function QuickRoute_ToggleTracker()
    if QR.RouteTracker then
        QR.RouteTracker:Toggle()
        if QR.RouteTracker.isShowing and QR.UI and QR.UI.displayedResult then
            QR.RouteTracker:Update(QR.UI.displayedResult)
        end
    end
end

-------------------------------------------------------------------------------
-- Addon Compartment (WoW 10.x+) - minimap gear menu integration
-------------------------------------------------------------------------------
function QuickRoute_OnAddonCompartmentClick(addonName, buttonName)
    if buttonName == "RightButton" then
        QuickRoute_ToggleAtlas()
    elseif buttonName == "MiddleButton" then
        QuickRoute_ToggleTracker()
    elseif IsShiftKeyDown and IsShiftKeyDown() then
        if QR.MainFrame then
            QR.MainFrame:Toggle("route", "addon-compartment-shift")
        end
    else
        QuickRoute_OpenWayfinder()
    end
end

function QuickRoute_OnAddonCompartmentEnter(addonName, menuButtonFrame)
    local L = QR.L
    GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOPRIGHT", menuButtonFrame, "BOTTOMRIGHT", 0, 0)
    GameTooltip:AddLine(L["ADDON_TITLE"], 1, 0.82, 0)
    GameTooltip:AddLine(L["TOOLTIP_COMPARTMENT_LEFT"] or "Left-click: Open Wayfinder", 0.85, 0.85, 0.85)
    GameTooltip:AddLine(L["TOOLTIP_COMPARTMENT_RIGHT"] or "Right-click: Toggle Teleport Atlas", 0.85, 0.85, 0.85)
    GameTooltip:AddLine(L["TOOLTIP_COMPARTMENT_MIDDLE"] or "Middle-click: Toggle Live Travel Strip", 0.70, 0.82, 0.90)
    GameTooltip:AddLine(L["TOOLTIP_COMPARTMENT_SHIFT_LEFT"] or "Shift+Left-click: Toggle Route Details Drawer", 0.70, 0.70, 0.70)
    GameTooltip:Show()
end

function QuickRoute_OnAddonCompartmentLeave(addonName, menuButtonFrame)
    GameTooltip_Hide()
end
