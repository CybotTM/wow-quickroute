-- Localization.lua
-- Localization system for QuickRoute
local ADDON_NAME, QR = ...

QR.L = setmetatable({}, {
    __index = function(t, k)
        return k  -- Return key as fallback
    end
})

local L = QR.L

-------------------------------------------------------------------------------
-- English strings (default)
-------------------------------------------------------------------------------

-- General
L["ADDON_TITLE"] = "QuickRoute"
L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s loaded"
L["ADDON_FIRST_RUN"] = "Type |cFFFFFF00/qr|r to open or |cFFFFFF00/qrhelp|r for commands."
L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute ERROR:|r "
L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute WARNING|r: "
L["MINIMAP_SHOWN"] = "Minimap button shown"
L["MINIMAP_HIDDEN"] = "Minimap button hidden"
L["PRIORITY_SET_TO"] = "Waypoint priority set to '%s'"
L["PRIORITY_USAGE"] = "Usage: /qr dev priority mappin|quest|tomtom"
L["PRIORITY_CURRENT"] = "Current priority"

-- UI Elements
L["DESTINATION"] = "Destination:"
L["NO_WAYPOINT"] = "No waypoint set"
L["REFRESH"] = "Refresh"
L["COPY_DEBUG"] = "Copy Debug"
L["ZONE_INFO"] = "Zone Info"
L["INVENTORY"] = "Inventory"
L["NAV"] = "Nav"
L["USE"] = "Use"
L["CLOSE"] = "Close"
L["FILTER"] = "Filter:"
L["ALL"] = "All"
L["ITEMS"] = "Items"
L["TOYS"] = "Toys"
L["SPELLS"] = "Spells"

-- Status Labels
L["STATUS_READY"] = "READY"
L["STATUS_ON_CD"] = "ON CD"
L["STATUS_OWNED"] = "OWNED"
L["STATUS_MISSING"] = "MISSING"
L["STATUS_NA"] = "N/A"
L["STATUS_ZONE"] = "NOT HERE"

-- Panels
L["TELEPORT_INVENTORY"] = "Teleport Inventory"
L["COPY_DEBUG_TITLE"] = "Copy Debug Info (Ctrl+C)"

-- Status Messages
L["CALCULATING"] = "Calculating..."
L["SCANNING"] = "Scanning..."
L["IN_COMBAT"] = "In Combat"
L["CANNOT_USE_IN_COMBAT"] = "Cannot use during combat"
-- An equippable teleport has to be worn before it can be used, and a macro
-- cannot do both in one click: the item reaches the slot only after the
-- server answers. So the first click equips and says this.
L["EQUIP_THEN_CLICK_AGAIN"] = "%s equipped. Click again to teleport."
L["WAYPOINT_SET"] = "Waypoint set for %s"
L["NO_PATH_FOUND"] = "No route found"
L["NO_DESTINATION"] = "No destination for this step"
L["CANNOT_FIND_LOCATION"] = "Cannot find location for %s"
L["SET_WAYPOINT_HINT"] = "Set a waypoint to calculate route"
L["PATH_CALCULATION_ERROR"] = "Path calculation error"
L["DESTINATION_NOT_REACHABLE"] = "Destination not reachable with current teleports"

-- Debug
L["DEBUG_MODE_ENABLED"] = "Debug mode enabled"
L["DEBUG_MODE_DISABLED"] = "Debug mode disabled"
L["FOUND_TELEPORTS"] = "Found %d teleport methods"
L["UI_INITIALIZED"] = "UI initialized"
L["TELEPORT_PANEL_INITIALIZED"] = "TeleportPanel initialized"
L["SECURE_BUTTONS_INITIALIZED"] = "SecureButtons initialized with %d buttons"
L["POOL_EXHAUSTED"] = "SecureButtons pool exhausted (%d buttons in use)"

-- Summary
L["SHOWING_TELEPORTS"] = "Showing %d teleports | %d owned | %d ready"
L["ESTIMATED_TRAVEL_TIME"] = "%s estimated travel time"
L["SOURCE"] = "Source"
L["SOURCE_MAP_PIN"] = "Map Pin"
L["SOURCE_MAP_CLICK"] = "Map Click"
L["SOURCE_QUEST"] = "Quest Objective"
L["NO_ROUTE_HINT"] = "Try a different destination or scan teleports (/qrinv)"

-- Waypoint Source Selector
L["WAYPOINT_SOURCE"] = "Target:"
L["WAYPOINT_AUTO"] = "Auto"
L["WAYPOINT_MAP_PIN"] = "Map Pin"
L["WAYPOINT_TOMTOM"] = "TomTom"
L["WAYPOINT_QUEST"] = "Quest"
L["TOOLTIP_WAYPOINT_SOURCE"] = "Select which waypoint to navigate to"
L["NO_WAYPOINTS_AVAILABLE"] = "No waypoints available"

-- Column Headers
L["NAME"] = "Name"
L["DESTINATION_HEADER"] = "Destination"
L["STATUS"] = "Status"

-- Tooltips
L["TOOLTIP_REFRESH"] = "Recalculate the route to your waypoint"
L["TOOLTIP_DEBUG"] = "Copy debug information to clipboard"
L["TOOLTIP_ZONE"] = "Copy zone debug information to clipboard"
L["MORE_MENU"] = "More"
L["TOOLTIP_HELP"] = "What the controls of this window do"
L["HELP_TITLE"] = "How the route window works"
L["HELP_SEARCH"] = "Destination: type a place, dungeon, vendor or currency."
L["HELP_REFRESH"] = "Refresh: calculate the route again. Right-click takes back the steps you refused."
L["HELP_COMPACT"] = "Compact: show the route as a small tracker beside the minimap."
L["HELP_MORE"] = "More: multi-route, currency vendors, zone phases and debug tools."
L["HELP_PLAN"] = "Travel plan: every step to the destination, grouped by continent. The step marked Now is the one to do."
L["HELP_PANEL"] = "Next action: one click does the current step. Use for a teleport, Set waypoint for a place, Step not possible for another way."
L["HELP_REOPEN"] = "The ? button opens this help again."
L["HELP_DONE"] = "Got it"
L["COMPACT_MODE"] = "Compact"
L["TOOLTIP_COMPACT_MODE"] = "Show the route in the compact Live Travel Strip. Its expand button brings the Route Details Drawer back."
L["TRACKER_WINDOW"] = "Window"
L["TRACKER_WINDOW_TT"] = "Show the route in the full window again"
L["TRACKER_CLOSE_TT"] = "Hide the tracker. The route stays; the minimap button shows it again."
L["TRACKER_MORE_STEPS"] = "+%d more steps"
L["ROUTE_NOW"] = "Now"
L["ROUTE_PANEL_TIME"] = "Travel time"
L["ROUTE_PANEL_NEXT"] = "Next action"
L["ROUTE_PANEL_STEPS"] = "%d steps"
L["ROUTE_PANEL_CONTINENTS"] = "%d continents"
L["ROUTE_PANEL_USE"] = "Use"
L["ROUTE_PANEL_NAV"] = "Set waypoint"
L["ROUTE_PANEL_REJECT"] = "Step not possible"
L["TOOLTIP_MORE_MENU"] = "Multi-route, currency vendors, zone phases and debug tools"
L["TOOLTIP_PHASES"] = "Show which phase of a zone you see, and where Zidormi switches it"
L["TOOLTIP_TELEPORTS"] = "Open teleport inventory panel"
L["TOOLTIP_NAV"] = "Set navigation waypoint to this destination"
L["TOOLTIP_USE"] = "Use this teleport"
L["HEARTH_DESTINATION_HINT"] = "QuickRoute cannot uniquely locate this hearthstone's inn yet. Use it once or bind at an inn to learn its position for routes."
L["HEARTH_DESTINATION_CATALOG_HINT"] = "Destination found in the inn catalogue and included in routes. Its position is approximate; an observed hearthstone arrival refines it."
L["HEARTH_DESTINATION_DEFAULT_HINT"] = "Default destination: the inn in the current version of this area. Its position is approximate; an observed arrival or new binding automatically takes precedence."
L["DEATH_GATE_DESTINATION_HINT"] = "Death Gate's destination depends on your progress and return point. QuickRoute cannot verify it in your current state and leaves it out of route calculations."

-- Action Types
L["ACTION_TELEPORT"] = "Teleport"
L["ACTION_WALK"] = "Walk"
L["ACTION_FLY"] = "Fly"
L["ACTION_PORTAL"] = "Portal"
L["ACTION_HEARTHSTONE"] = "Hearthstone"
L["ACTION_USE_TELEPORT"] = "Use %s to teleport to %s"
L["ACTION_USE"] = "Use %s"
L["ACTION_BOAT"] = "Boat"
L["ACTION_ZEPPELIN"] = "Zeppelin"
L["ACTION_TRAM"] = "Tram"
L["ACTION_TRAVEL"] = "Travel"
L["ACTION_TELEPORT_TO"] = "Teleport to %s"
L["ACTION_PORTAL_TO"] = "Portal to %s"
L["ACTION_TRAVEL_TO"] = "Travel to %s"
L["ACTION_BOAT_TO"] = "Boat to %s"
L["ACTION_ZEPPELIN_TO"] = "Zeppelin to %s"
L["ACTION_TRAM_TO"] = "Tram to %s"
L["ACTION_FLY_TO"] = "Fly to %s"
L["COOLDOWN_SHORT"] = "CD"

-- Step Descriptions (used in route display)
L["STEP_GO_TO"] = "Go to %s"
L["STEP_GO_TO_IN_ZONE"] = "Go to %s in %s"
L["STEP_TAKE_PORTAL"] = "Take portal to %s"
L["STEP_TAKE_BOAT"] = "Take boat to %s"
L["STEP_TAKE_ZEPPELIN"] = "Take zeppelin to %s"
L["STEP_TAKE_TRAM"] = "Take Deeprun Tram to %s"
L["STEP_TELEPORT_TO"] = "Teleport to %s"

-- Route Progress
L["STEP_COMPLETED"] = "completed"
L["STEP_CURRENT"] = "current"

-- Settings
L["AUTO_WAYPOINT_TOGGLE"] = "Auto-waypoint: "
L["AUTO_WAYPOINT_ON"] = "ON (will set TomTom/native waypoint for first step)"
L["AUTO_WAYPOINT_OFF"] = "OFF (WoW built-in navigation used)"
L["SETTINGS_GENERAL"] = "General"
L["SETTINGS_NAVIGATION"] = "Navigation"
L["SETTINGS_SHOW_MINIMAP"] = "Show Minimap Button"
L["SETTINGS_SHOW_MINIMAP_TT"] = "Show or hide the minimap button"
L["SETTINGS_AUTO_WAYPOINT"] = "Automatic waypoints"
L["SETTINGS_CONSIDER_CD"] = "Include cooldowns"
L["SETTINGS_CONSIDER_CD_TT"] = "Factor teleport cooldowns into route calculations"
L["SETTINGS_AUTO_DEST"] = "Automatic quest routes"
L["SETTINGS_AUTO_DEST_TT"] = "Show QuickRoute (Live Travel Strip or Route Details Drawer) when a tracked quest leads to another zone. An open display updates for every destination."
L["SETTINGS_ROUTING"] = "Routing"
L["SETTINGS_MAX_COOLDOWN"] = "Max Cooldown (hours)"
L["SETTINGS_MAX_COOLDOWN_TT"] = "Exclude teleports with cooldowns longer than this"
L["SETTINGS_LOADING_TIME"] = "Loading Screen Time (seconds)"
L["SETTINGS_LOADING_TIME_TT"] = "Adds this many seconds to each teleport/portal in route calculations to account for loading screens. Higher values make walking preferred over short teleports. Set to 0 to ignore loading times."
L["SETTINGS_APPEARANCE"] = "Appearance"
L["SETTINGS_WINDOW_SCALE"] = "Window Scale"
L["SETTINGS_WINDOW_SCALE_TT"] = "Preferred size of the route and teleport windows (75%-150%). Windows automatically shrink when needed to fit the screen."
L["SETTINGS_DESCRIPTION"] = "Get to any destination as easily and as fast as possible."
L["SETTINGS_FEATURES"] = "Features"
L["SETTINGS_FEAT_ROUTING"] = "Optimal routing"
L["SETTINGS_FEAT_TELEPORTS"] = "Teleport browser"
L["SETTINGS_FEAT_MAPBUTTON"] = "World map button"
L["SETTINGS_FEAT_QUESTBUTTONS"] = "Quest tracker buttons"
L["SETTINGS_FEAT_COLLAPSING"] = "Route collapsing"
L["SETTINGS_FEAT_AUTODEST"] = "Auto-destination"
L["SETTINGS_FEAT_POIROUTING"] = "Map click routing"
L["SETTINGS_FEAT_DESTGROUP"] = "Destination grouping"

-- Minimap Button
L["TOOLTIP_MINIMAP_LEFT"] = "Left-click: Toggle route / Live Travel Strip"
L["TOOLTIP_MINIMAP_RIGHT"] = "Right-click: Toggle Teleport Atlas"
L["TOOLTIP_MINIMAP_DRAG"] = "Drag: Move button"
L["TOOLTIP_COMPARTMENT_LEFT"] = "Left-click: Open Wayfinder"
L["TOOLTIP_COMPARTMENT_RIGHT"] = "Right-click: Toggle Teleport Atlas"
L["TOOLTIP_COMPARTMENT_MIDDLE"] = "Middle-click: Toggle Live Travel Strip"
L["TOOLTIP_COMPARTMENT_SHIFT_LEFT"] = "Shift-click: Toggle Route Details Drawer"
L["TOOLTIP_MINIMAP_DRAG"] = "Drag: Move button"
L["TOOLTIP_MINIMAP_MIDDLE"] = "Middle-click: Quick teleports"

-- Mini Teleport Panel
L["MINI_PANEL_TITLE"] = "Quick Teleports"
L["MINI_PANEL_NO_TELEPORTS"] = "No teleports available"
L["MINI_PANEL_SUMMON_MOUNT"] = "Summon Mount"
L["MINI_PANEL_RANDOM_FAVORITE"] = "Random favorite"
L["MINI_PANEL_VIEW_TILES"] = "Tiles"
L["MINI_PANEL_VIEW_TILES_TIP"] = "A card per teleport: its continent map with a red cross where it lands."
L["MINI_PANEL_VIEW_TABLE"] = "Map table"
L["MINI_PANEL_VIEW_TABLE_TIP"] = "All continents on one table, each teleport pinned where it lands."
L["MINI_PANEL_VIEW_JOURNAL"] = "Travel journal"
L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "A list on parchment with a small map for each teleport."
L["MINI_PANEL_NO_FIXED_PLACE"] = "No fixed place"

-- Dungeon/Raid routing
L["DUNGEON_PICKER_TITLE"] = "Dungeons & Raids"
L["DUNGEON_PICKER_SEARCH"] = "Search..."
L["DUNGEON_PICKER_NO_RESULTS"] = "No matching instances"
L["DUNGEON_NO_ENTRANCE_COORDS"] = "No entrance coordinates available"
L["DUNGEON_ROUTE_TO"] = "Route to entrance"
L["DUNGEON_ROUTE_TO_TT"] = "Calculate the fastest route to this dungeon entrance"
L["DUNGEON_TAG"] = "Dungeon"
L["DUNGEON_RAID_TAG"] = "Raid"
L["DUNGEON_ENTRANCE"] = "%s Entrance"
L["EJ_ROUTE_BUTTON_TT"] = "Route to this instance entrance"

-- Destination Search
L["DEST_SEARCH_PLACEHOLDER"] = "Search destinations..."
L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "Active Waypoint"
L["DEST_SEARCH_CITIES"] = "Cities"
L["DEST_SEARCH_DUNGEONS"] = "Dungeons & Raids"
L["DEST_SEARCH_NO_RESULTS"] = "No matching destinations"
L["DEST_SEARCH_ROUTE_TO_TT"] = "Click to calculate route"
L["DEST_SEARCH_ATT"] = "ATT items and vendors"
L["ATT_SEARCH_LOADING"] = "Searching ATT..."
L["ATT_SEARCH_MORE"] = "Search limit reached. Refine your search."
L["ATT_SEARCH_HINT"] = "Names already loaded in WoW or ATT are searchable; an item link or ID also works."
L["ATT_SEARCH_ITEM_SOURCE"] = "Source for %s"
L["ATT_SEARCH_NPC"] = "NPC/vendor"
L["ATT_SEARCH_SOURCE_TT"] = "Route to this source recorded by ATT; availability is checked when selected."
L["ATT_SEARCH_PURCHASE_TT"] = "You can visit this source. Purchasing may require additional reputation or renown."

-- Service POI routing
L["SERVICE_AUCTION_HOUSE"] = "Auction House"
L["SERVICE_BANK"] = "Bank"
L["SERVICE_VOID_STORAGE"] = "Void Storage"
L["SERVICE_CRAFTING_TABLE"] = "Crafting Table"
L["SERVICE_NEAREST_AUCTION_HOUSE"] = "Nearest Auction House"
L["SERVICE_NEAREST_BANK"] = "Nearest Bank"
L["SERVICE_NEAREST_VOID_STORAGE"] = "Nearest Void Storage"
L["SERVICE_NEAREST_CRAFTING_TABLE"] = "Nearest Crafting Table"
L["DEST_SEARCH_SERVICES"] = "Services"
L["DEST_SEARCH_QUESTS"] = "Tracked Quests"

-- Errors / Hints
L["UNKNOWN"] = "Unknown"
L["UNKNOWN_VENDOR"] = "Unknown vendor"
L["QUEST_FALLBACK"] = "Quest #%d"
L["TELEPORT_FALLBACK"] = "Teleport"
L["NO_LIMIT"] = "No limit"
L["WAYPOINT_DETECTION_FAILED"] = "Waypoint detection failed"
L["TOOLTIP_RESCAN"] = "Rescan inventory for teleport items"
L["HOW_TO_OBTAIN"] = "How to obtain:"
L["ACQUISITION_HELP"] = "How to obtain"
L["ACQUISITION_CLICK_HINT"] = "Left-click: details in ATT, if available. Right-click: QuickRoute acquisition help and source routing."
L["ACQUISITION_VENDOR_ROUTE"] = "Route to vendor"
L["ACQUISITION_VENDOR_UNKNOWN"] = "An exact location for this acquisition source is not yet known."
L["ACQUISITION_COPY_LINK"] = "Wowhead details: select the link and press Ctrl+C."
L["ACQUISITION_ATT_HINT"] = "Optional: ALL THE THINGS adds collection and source details to item tooltips."
L["ACQUISITION_OPEN_ATT"] = "Open in ATT"
L["ACQUISITION_ATT_UNAVAILABLE"] = "ATT could not open this entry. The available acquisition details are shown here."
L["ACQUISITION_SOURCE"] = "Acquisition source"
L["ACQUISITION_SOURCE_ROUTE"] = "Route to source"
L["ACQUISITION_ATT_SOURCE"] = "One source recorded in ALL THE THINGS"
L["ACQUISITION_NPC_FALLBACK"] = "NPC %d"
L["ACQUISITION_QUEST_GROUP"] = "Prerequisite quests (%d of %d): %s"
L["ACQUISITION_COST"] = "Cost"
L["STATUS_UNAVAILABLE"] = "Unavailable"
L["HINT_CHECK_TOY_VENDORS"] = "Check Toy vendors, world drops, or achievements"
L["HINT_REQUIRES_ENGINEERING"] = "Requires Engineering profession"
L["HINT_CHECK_WOWHEAD"] = "Check Wowhead for acquisition details"

-- Dynamic destination names (nil-mapID entries, cannot use C_Map.GetMapInfo)
L["DEST_BOUND_LOCATION"] = "Bound Location"
L["DEST_GARRISON"] = "Garrison"
L["DEST_GARRISON_SHIPYARD"] = "Garrison Shipyard"
L["DEST_CAMP_LOCATION"] = "Camp Location"
L["DEST_RANDOM"] = "Random location"
L["DEST_RANDOM_DELVE"] = "Random Delve"
L["DEST_ILLIDARI_CAMP"] = "Illidari Camp"
L["DEST_RANDOM_NORTHREND"] = "Random Northrend Location"
L["DEST_RANDOM_PANDARIA"] = "Random Pandaria Location"
L["DEST_RANDOM_DRAENOR"] = "Random Draenor Location"
L["DEST_RANDOM_ARGUS"] = "Random Argus Location"
L["DEST_RANDOM_KUL_TIRAS"] = "Random Kul Tiras Location"
L["DEST_RANDOM_ZANDALAR"] = "Random Zandalar Location"
L["DEST_RANDOM_SHADOWLANDS"] = "Random Shadowlands Location"
L["DEST_RANDOM_DRAGON_ISLES"] = "Random Dragon Isles Location"
L["DEST_RANDOM_KHAZ_ALGAR"] = "Random Khaz Algar Location"
L["DEST_HOMESTEAD"] = "Homestead"
L["DEST_RANDOM_WORLDWIDE"] = "Random location worldwide"
L["DEST_RANDOM_NATURAL"] = "Random natural location"
L["DEST_RANDOM_BROKEN_ISLES"] = "Random Broken Isles Ley Line"

-- Acquisition text
L["ACQ_LEGION_INTRO"] = "Quest reward from initial Legion intro questline"
L["ACQ_WOD_INTRO"] = "Quest reward from Warlords of Draenor intro questline"
L["ACQ_KYRIAN"] = "Kyrian covenant feature"
L["ACQ_VENTHYR"] = "Venthyr covenant feature"
L["ACQ_NIGHT_FAE"] = "Night Fae covenant feature"
L["ACQ_NECROLORD"] = "Necrolord covenant feature"
L["ACQ_ARGENT_TOURNAMENT"] = "Exalted with Argent Crusade + Champion of faction at Argent Tournament"
L["ACQ_HELLSCREAMS_REACH"] = "Exalted with Hellscream's Reach (Tol Barad dailies)"
L["ACQ_BARADINS_WARDENS"] = "Exalted with Baradin's Wardens (Tol Barad dailies)"
L["ACQ_KARAZHAN_OPERA"] = "Drop from The Big Bad Wolf (Opera event) in Karazhan"
L["ACQ_ICC_LK25"] = "Drop from heroic Lich King 25 in Icecrown Citadel"

-- Acquisition requirement labels
L["ACQUISITION_UNOBTAINABLE"] = "Currently unobtainable"
L["ACQUISITION_UNOBTAINABLE_SHORT"] = "Unobtainable"
L["ACQUISITION_REPUTATION_MIN"] = "%s: at least %g reputation"
L["ACQUISITION_REPUTATION_MAX"] = "%s: below %g reputation"
L["ACQUISITION_RENOWN_MIN"] = "%s: Renown %g required"
L["ACQUISITION_FACTION_FALLBACK"] = "Faction %d"
L["ACQUISITION_UNOBTAINABLE_HINT"] = "According to ALL THE THINGS, the recorded sources are no longer obtainable. Previously learned teleports remain usable."
L["REQ_REPUTATION"] = "Reputation"
L["REQ_QUEST"] = "Quest"
L["REQ_ACHIEVEMENT"] = "Achievement"
L["REQ_COMPLETE"] = "Complete"
L["REQ_IN_PROGRESS"] = "In Progress"
L["REQ_NOT_STARTED"] = "Not Started"
L["REQ_CURRENT"] = "Current"

-- TeleportPanel grouping
L["GROUP_BY_DEST"] = "Group by Destination"
L["GROUP_BY_DEST_TT"] = "Group teleports by destination zone"
L["TELEPORTS_COUNT"] = "%d teleports"

-- TeleportPanel location strings
L["LOC_TOY_COLLECTION"] = "Toy Collection (account-wide)"
L["LOC_IN_BAGS"] = "In bags (Bag %d, Slot %d)"
L["LOC_IN_BANK_MAIN"] = "In bank (Main)"
L["LOC_IN_BANK_BAG"] = "In bank (Bag %d)"
L["LOC_BANK_OR_BAGS"] = "Location: Bank or bags (visit bank to check)"
L["LOC_VENDOR"] = "Vendor:"
L["LOC_LOCATION"] = "Location:"

-- Availability filter
L["AVAIL_ALL"] = "Show All"
L["AVAIL_USABLE"] = "Usable Now"
L["AVAIL_OBTAINABLE"] = "Obtainable"
L["AVAIL_FILTER_TT"] = "Cycle filter: Show All (everything) / Usable Now (off cooldown, owned) / Obtainable (owned + obtainable, excludes faction/class-locked)"

-- Settings hint
L["SETTINGS_COMMANDS_HINT"] = "/qr - Route window | /qrteleports - Inventory | /qrtest graph - Run tests"

-- Icon buttons
L["SETTINGS_ICON_BUTTONS"] = "Use Icon Buttons"
L["SETTINGS_ICON_BUTTONS_TT"] = "Replace text labels on buttons with icons for a more compact UI"
L["SETTINGS_DIAGNOSTIC_TRACE"] = "Diagnostic trace (for bug reports)"
L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "Keep a detailed log of window opens, waypoint changes, quest and travel events in SavedVariables. Written on /reload or logout; export with scripts/export_trace.py. Off by default."
L["SETTINGS_ZONE_SURVEY"] = "Zone survey (record zone changes)"
L["SETTINGS_ZONE_SURVEY_TT"] = "On every zone change, records which map you arrive on and where you came from (on foot, by flight or through a loading screen). Stored only locally in your SavedVariables; nothing is sent anywhere. Off by default."
L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute: the zone survey is now off by default. To record zone changes, tick it under Options > AddOns > QuickRoute or type /qrsurvey on. What it recorded so far is kept."
L["SETTINGS_DATA_COLLECTION"] = "Travel observations (local only)"
L["SETTINGS_DATA_COLLECTION_TT"] = "Records teleport landings, unknown teleports, routes without a result, step times, refused steps and route calculation times. The zone survey has its own setting. The data stays in the SavedVariables file on this computer and is never sent anywhere. /qrdata shows the counts. Off by default."
L["DATA_COLLECTION_ON"] = "Travel observations are on. The data stays in the SavedVariables file on this computer and is never sent anywhere."
L["DATA_COLLECTION_OFF"] = "Travel observations are off."
L["DATA_COLLECTION_CLEARED"] = "Travel observations cleared."
L["DATA_COLLECTION_COUNTS"] = "Teleport landings %d, unknown teleports %d, routes without result %d, step times %d, refused steps %d, calculation times %d, currencies without a known vendor %d, refused teleport uses %d. /qrdata on||off||clear"
L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "travel observations"
L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "Travel observations: %d new entries"
L["SAVE_REMINDER_TITLE"] = "QuickRoute: save recorded data"
L["SAVE_REMINDER_ACTIVE"] = "Recording: %s"
L["SAVE_REMINDER_TRACE_NAME"] = "diagnostic trace"
L["SAVE_REMINDER_SURVEY_NAME"] = "zone survey"
L["SAVE_REMINDER_WHY"] = "WoW writes addon data to disk only on /reload or logout. A crash or disconnect loses everything recorded since."
L["SAVE_REMINDER_UNSAVED"] = "Unsaved since the last save: %d entries"
L["SAVE_REMINDER_TRACE_FILL"] = "Trace buffer since the last save: %d%%"
L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d of %d entries, %d of %d KB"
L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "At 100 %, unsaved entries start to get lost."
L["SAVE_REMINDER_SURVEY_NEW"] = "Zone survey: %d new crossings"
L["SAVE_REMINDER_RELOAD"] = "Reload now"
L["SAVE_REMINDER_CLOSE"] = "Close"
L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute: cannot reload in combat. Reload after the fight."
L["SETTINGS_SAVE_REMINDER"] = "Remind me to save recorded data"
L["SETTINGS_SAVE_REMINDER_TT"] = "While the diagnostic trace, the zone survey or the travel observations record, offer a reload from time to time so the data reaches disk. Never in combat, on a taxi, in a loading screen or an instance."
L["SETTINGS_SAVE_REMINDER_MINUTES"] = "Save reminder every (minutes)"
L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "Minutes between two save reminders"
L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "Save reminder closes after (seconds)"
L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "The reminder closes by itself after this many seconds without interaction"
L["SETTINGS_HEADER_SUBTITLE"] = "Shortest way to your destination, via teleports, portals and spells."
L["SETTINGS_VERSION"] = "Version"
L["SETTINGS_TOMTOM"] = "TomTom"
L["SETTINGS_TOMTOM_FOUND"] = "found"
L["SETTINGS_TOMTOM_FOUND_VERSION"] = "found, v%s"
L["SETTINGS_TOMTOM_MISSING"] = "not found"
L["SETTINGS_TELEPORTS_FOUND"] = "Teleports found"
L["SETTINGS_OPEN_ROUTE"] = "Open route window"

-- Map teleport button
L["MAP_BTN_LEFT_CLICK"] = "Left-click: Nearby teleports & zone route"
L["MAP_BTN_RIGHT_CLICK"] = "Right-click: Toggle Route Details Drawer"
L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+Right-click map: Route to location"
L["QUEST_TRACK_HINT"] = "Shift+Click quest to route to objective"

-- Map sidebar panel
L["SIDEBAR_TITLE"] = "QuickRoute"
L["SIDEBAR_NO_TELEPORTS"] = "No nearby teleports on this continent"
L["MAP_FLYOUT_NO_TELEPORTS"] = "No nearby teleports on this continent"
L["SIDEBAR_COLLAPSE_TT"] = "Click to collapse/expand"
L["SECTION_COLLAPSE_TT"] = "Click to collapse/expand"

-- Main frame tabs
L["TAB_ROUTE"] = "Route"
L["TAB_TELEPORTS"] = "Teleport Atlas"
L["FILTER_OPTIONS"] = "Filter Options"

-- Multi-destination trips and observed currency vendors (English fallback).
L["STEP_USE_TRANSLOCATION_PAD"] = "Use the translocation pad to %s"
L["STEP_JUMP_TO"] = "Jump into the central shaft to %s"
L["CHOOSE_DESTINATION"] = "Choose: %s"
L["QUEST_ROUTE_USAGE"] = "Usage: /qr quest <questID> [target|giver]"
L["DEST_SEARCH_CATALOG"] = "NPCs & quest locations"
L["CATALOG_GIVER"] = "Quest giver"
L["CATALOG_REFERENCE"] = "Quest reference"
L["CATALOG_NPC"] = "NPC"
L["CATALOG_LOCATION"] = "Catalogue location (AllTheThings); phase and availability can change."
L["CATALOG_MORE"] = "More matches: narrow your search."
L["CATALOG_SEARCH_LANGUAGE"] = "No match? Try the English name or quest/NPC ID. Translated catalogue names are not yet fully available."
L["CURRENCY_VENDOR_MOVED"] = "Position changed during comparison. Stop moving and try again."
L["CURRENCY_VENDOR_SELECT"] = "Vendors for %s"
L["CURRENCY_VENDOR_BACK"] = "Back to currencies"
L["CURRENCY_VENDOR_BACK_TT"] = "Click to choose another currency."
L["CURRENCY_VENDOR_OPEN_TT"] = "Click to view vendors for this currency."
L["CURRENCY_VENDOR_KNOWN"] = "Known vendor"
L["CURRENCY_VENDOR_OBSERVED_SHORT"] = "Visited vendor"
L["PHASE_TITLE"] = "Zone phases"
L["PHASE_UNKNOWN"] = "Phase unknown"
L["PHASE_PAST"] = "Past"
L["PHASE_PRESENT"] = "Present"
L["PHASE_AUTO"] = "Automatic"
L["PHASE_ASSUMED"] = "Assumed: %s"
L["PHASE_DETECTED"] = "Detected: %s"
L["PHASE_HINT"] = "If a remote zone's phase is unknown, select your current phase. Assumptions last this session and apply only when the client cannot report it. Change the actual phase by speaking to Zidormi."
L["STEP_CHANGE_PHASE_TO"] = "Speak to Zidormi: %s"
L["MULTI_POSITION_CHANGED"] = "Position changed during comparison. Stop moving and try again."
L["MULTI_MATRIX_PROGRESS"] = "Comparing trip legs: %d / %d"
L["MULTI_ITINERARY"] = "Remaining stops"
L["MULTI_EMPTY"] = "Paste waypoints or import your TomTom collection to begin."
L["MULTI_RESUME"] = "Saved trip restored. Choose Reached / next to resume routing."
L["MULTI_TOUR_ESTIMATE"] = "Tour estimate: %s (%s; excludes personal teleport cooldowns)."
L["MULTI_EXACT"] = "shortest estimated order"
L["MULTI_HEURISTIC"] = "optimized estimate"
L["MULTI_LIVE_FALLBACK"] = "No complete reusable tour found; selecting the next stop with live teleports."
L["MULTI_TITLE"] = "Multi-destination trip"
L["MULTI_HINT"] = "Paste up to 20 waypoints, one per line: /way #84 52.1 73.4 Destination\nOptimize the visit order or follow input order. Mark each stop reached to continue."
L["MULTI_FASTEST_NEXT"] = "Optimize the whole trip (reusable routes; live teleports per leg)"
L["MULTI_START"] = "Route list"
L["MULTI_TOMTOM"] = "From TomTom"
L["MULTI_NEXT"] = "Reached / next"
L["MULTI_CLEAR"] = "Clear trip"
L["MULTI_PROGRESS"] = "Stop %d of %d: %s"
L["MULTI_COMPLETE"] = "Trip complete."
L["MULTI_INVALID"] = "Use /way mapID x y with coordinates from 0 to 100, one destination per line."
L["MULTI_LIMIT"] = "A trip supports 1 to 20 destinations. Split longer lists into smaller trips."
L["MULTI_NO_TOMTOM"] = "No active TomTom waypoints found."
L["ROUTE_FAIL_INVALID_DESTINATION"] = "That destination has no usable map position."
L["ROUTE_FAIL_POSITION_UNAVAILABLE"] = "Your position is not available yet. This usually resolves after the loading screen."
L["ROUTE_FAIL_GRAPH_UNAVAILABLE"] = "The travel graph is not ready yet. Try again in a moment."
L["ROUTE_FAIL_SEARCH_LIMIT"] = "The search hit its budget before finishing. This does not mean the destination is unreachable."
L["ROUTE_FAIL_BLOCKED"] = "Every known route needs something this character does not have yet."
L["ROUTE_FAIL_NO_CONNECTION"] = "QuickRoute knows no connection to that destination."
L["ROUTE_FAIL_INTERNAL"] = "The route could not be built. See the debug log."
L["ROUTE_FAIL_STEP_REJECTED"] = "The only known route uses a step you refused. Right-click Refresh to take your refusals back."
L["ROUTE_FAIL_SUPERSEDED"] = "Another destination replaced this calculation before it finished."
L["TARGET_ROLE_OBJECTIVE"] = "Active objective"
L["TARGET_ROLE_TURN_IN"] = "Hand in"
L["TARGET_ROLE_REFERENCE"] = "Known location"
L["TARGET_ROLE_PREREQUISITE"] = "Needed first"
L["TARGET_ROLE_ACQUISITION"] = "Source"
L["TARGET_ROLE_SERVICE"] = "Service"
L["TARGET_ROLE_ENTRANCE"] = "Entrance"
L["TARGET_ROLE_HUB"] = "Hub"
L["DUNGEON_OFFER_ROUTE"] = "Route to %s"
L["DUNGEON_OFFER_READY"] = "Group accepted for %s. Open QuickRoute to route there."
L["STEP_REJECT"] = "Cannot use"
L["STEP_REJECT_TT"] = "Refuse this step and look for another route to this destination. It applies to this destination only, lasts for the session, and records nothing about your character."
L["STEP_REJECT_CLEARED"] = "%d refused steps restored."
L["STEP_REJECT_RESTORE_TT"] = "Right-click to take back %d refused steps."
L["STEP_REJECT_DONE"] = "Step refused: %s. Recalculating."
L["ROUTE_FAIL_RETRY_HINT"] = "Try again in a moment; this is a temporary state, not a missing connection."
L["MULTI_IMPORT_SUMMARY"] = "Imported %d of %d lines."
L["MULTI_IMPORT_SKIPPED"] = "Line %d is not a waypoint and was skipped: %s"
L["MULTI_IMPORT_BAD_COORDS"] = "Line %d holds no coordinate pair from 0 to 100."
L["MULTI_IMPORT_AMBIGUOUS_COORDS"] = "Line %d can be read two ways: its comma may be a decimal mark or a separator. Write both coordinates the same way."
L["MULTI_IMPORT_UNKNOWN_MAP"] = "Line %d: '%s' matches no zone QuickRoute knows. Use /way #mapID x y."
L["MULTI_IMPORT_AMBIGUOUS_MAP"] = "Line %d: '%s' matches more than one zone. Use /way #mapID x y."
L["MULTI_IMPORT_MORE"] = "%d more lines were reported but are not shown."
L["MULTI_IMPORT_NO_POSITION"] = "Line %d gives no map ID and the current map is unknown."
L["MULTI_IMPORT_COMMA_CHOICE"] = "Line %d reads two ways. Comma as decimal mark: %s. Comma between the values: %s."
L["MULTI_IMPORT_CHOOSE"] = "Some lines read two ways. Nothing is imported until a reading is chosen for each one."
L["MULTI_COMMA_USE"] = "Line %d: use %s"
L["DEST_SEARCH_CURRENCIES"] = "Currency vendors"
L["CURRENCY_VENDOR_NEAREST"] = "Fastest to reach: %s"
L["CURRENCY_VENDOR_FASTEST"] = "Fastest to reach"
L["CURRENCY_VENDOR_TRAVEL_TIME_TT"] = "Compares estimated travel time to eligible vendors, including available teleports and transport. Uses known vendor locations; availability can change."
L["CURRENCY_POPUP_ROUTE"] = "QuickRoute to vendor"
L["CURRENCY_POPUP_ROUTE_TT"] = "Route to the fastest-to-reach vendor that accepts this currency"
L["TRADING_POST"] = "Trading Post"
L["CURRENCY_POPUP_SELLER"] = "QuickRoute to seller"
L["CURRENCY_POPUP_SELLER_TT"] = "No known vendor accepts this currency. Route to the fastest-to-reach NPC that gives it: a merchant you saw selling it, or one QuickRoute lists"
L["CURRENCY_POPUP_DELVEBOT"] = "Summon Delve-O-Bot 7001"
L["CURRENCY_POPUP_DELVEBOT_TT"] = "Summons the Delve-O-Bot. Its dialog takes you to a Delve"
L["CURRENCY_POPUP_DELVE_NOTE"] = "Zah'ran takes this currency. He appears only at the end of a Delve of tier 6 or higher"
L["CURRENCY_SELLER_NONE"] = "No merchant you visited sells this currency."
L["CURRENCY_SOURCE_LISTED"] = "Location from QuickRoute's list; the NPC hands the currency out through a quest or a service."
L["ORIN_STRAYLIGHT"] = "Orin Straylight"
L["CURRENCY_POPUP_ABUNDANCE"] = "QuickRoute to Abundance"
L["CURRENCY_POPUP_ABUNDANCE_TT"] = "Route to the place of abundance that is active now, where a Shard of Dundun starts a harvest"
L["ABUNDANCE_PLACE"] = "Place of abundance"
L["ABUNDANCE_NONE"] = "The active place of abundance is not known right now."
L["CURRENCY_VENDOR_NONE"] = "No eligible known vendor for this currency. Visiting merchants adds verified observations to the catalogue."
L["CURRENCY_VENDOR_OBSERVED"] = "Observed vendor location; stock, phasing and access may change."
L["DEST_SEARCH_ALL_QUESTS"] = "Quests & map objectives"
L["DESTINATION_UNAVAILABLE"] = "No verified destination coordinates are available."
L["DESTINATION_INACCESSIBLE"] = "This destination is no longer available to this character."
L["CURRENCY_VENDORS"] = "Currency vendors"
L["MULTI_ROUTE"] = "Multi-route"
L["DUNGEON_OTHER"] = "Other entrances"
L["TOOLTIP_CURRENCY_VENDORS"] = "Compare estimated travel times to vendors for a selected currency, including available teleports."
L["TOOLTIP_MULTI_ROUTE"] = "Plan a trip through multiple destinations."

-- Screenshot command
L["SCREENSHOT_SAVED"] = "Screenshot saved to Screenshots folder"
L["SCREENSHOT_COMBAT"] = "Cannot take screenshots during combat"
L["SCREENSHOT_CYCLING"] = "Cycling through panels for screenshots..."
L["SCREENSHOT_DONE"] = "All screenshots captured!"

-- v4 UI & Immersion strings (enUS base)
L["SLASH_HELP_USER_INTRO"] = "|cFF00FF00QuickRoute|r — Fastest routes in Azeroth:"
L["OPEN_WAYFINDER"] = "Open Wayfinder"
L["OPEN_ATLAS"] = "Teleport Atlas >"
L["WAYFINDER_HINT"] = "Click to search cities, dungeons, quests, or services (/qr to)"
L["WAYFINDER_FOOTER_HINT"] = "Enter Route  ·  Esc Close"
L["WAYFINDER_TAB_ALL"] = "All"
L["WAYFINDER_TAB_CITIES"] = "Cities & Zones"
L["WAYFINDER_TAB_DUNGEONS"] = "Dungeons & Raids"
L["WAYFINDER_TAB_SERVICES"] = "Services"
L["DEST_SEARCH_RECENT"] = "Recent"
L["ABUNDANCE_TAG"] = "Abundance"
L["CLICK_CHOOSE_DESTINATION"] = "Click to choose destination..."
L["EMPTY_ROUTE_TITLE"] = "Where are you heading?"
L["EMPTY_ROUTE_DESC"] = "Set a Map Pin, track a quest, or pick any place via Wayfinder."
L["TOOLTIP_TELEPORT_ATLAS"] = "Open Teleport Atlas"
L["ROUTE_EXPAND"] = "Open Route Details Drawer"
L["ROUTE_CLICK_WAYFINDER"] = "Click to choose another destination"
L["TRACKER_CLICK_CAST"] = "Click to use teleport or set waypoint"
L["IN_COMBAT_PAUSED"] = "In combat — teleport actions locked"
L["MULTI_ROUTE_STOP"] = "Stop"
L["PHASE_WARNING"] = "Past Timeline — Visit Zidormi"
L["JOURNEY_DETOUR_ACTIVE"] = "Detour active — Click to resume route"
L["ROUTE_ARRIVED"] = "Arrived at destination!"
L["NO_ACTIVE_ROUTE"] = "No active route. Click here or open Wayfinder to choose a destination."
L["ATLAS_VIEW_TILES"] = "Tiles"
L["ATLAS_VIEW_TABLE"] = "Table"
L["ATLAS_VIEW_JOURNAL"] = "Journal"
L["ATLAS_FILTER_OWNED"] = "Owned"
L["ATLAS_FILTER_UNCOLLECTED"] = "Uncollected"
L["ATLAS_PIN"] = "Pin"
L["ATLAS_PIN_TT"] = "Keep Teleport Atlas open after casting a teleport"
L["ATLAS_SEARCH_PLACEHOLDER"] = "Search teleports or zones..."
L["ATLAS_FAVORITES"] = "Favorites"
L["ATLAS_HEROS_PATH"] = "Hero's Path"
L["PHASE_ROUTE_ZIDORMI"] = "Zidormi"
L["PHASE_AUTO_TT"] = "Detect the zone's timeline automatically."
L["PHASE_OVERRIDE_TT"] = "Assume this timeline for route planning (does not switch your in-game phase)."
L["PHASE_ZIDORMI_TT"] = "Calculate a route to Zidormi to switch timeline."
L["PHASE_WARNING_TT"] = "Click to open zone phase controls & route to Zidormi."
L["EQUIP_TWO_CLICK_TT"] = "Requires 2 clicks (equips first, restores gear after teleport)."
L["ATLAS_RIGHT_CLICK_FAV_TT"] = "Right-click: Toggle favorite"
L["ATLAS_HEROS_PATH_TT"] = "Show only Mythic+ dungeon teleport spells."
L["ATLAS_CLEAR_FILTERS"] = "Clear Filters"
L["ATLAS_EMPTY_DEFAULT"] = "No teleports match the current filter."
L["ATLAS_EMPTY_SEARCH"] = "No teleports match your search query."
L["ATLAS_EMPTY_FAVORITES"] = "No favorites yet. Right-click any owned teleport to star it."
L["ATLAS_EMPTY_HERO"] = "No Mythic+ Hero's Path teleports match the current filter."
L["ATLAS_EMPTY_UNCOLLECTED"] = "No obtainable uncollected teleports left!"
L["HELP_CMD_TOGGLE"] = "Toggle QuickRoute route / Live Travel Strip"
L["HELP_CMD_VIEW"] = "Switch Live Travel Strip / Route Details Drawer"
L["HELP_CMD_PHASES"] = "Open zone phase / Zidormi controls"
L["CURRENCY_RIGHT_PICK_SELLER_TT"] = "Right-click to pick a specific seller"
L["DUNGEON_OFFER_ROUTE_TT"] = "Calculate shortest route to this dungeon entrance."
L["DUNGEON_OFFER_DISMISS_TT"] = "Hide this travel prompt."
L["TOOLTIP_CLICK_TO_OPEN"] = "Click to open Multi-Stop Trip planner."
L["MULTI_START_TT"] = "Parse waypoints and start the multi-stop trip."
L["MULTI_TOMTOM_TT"] = "Import all active TomTom waypoints."
L["MULTI_NEXT_TT"] = "Advance to the next stop in the trip."
L["MULTI_CLEAR_TT"] = "Clear all stops and end the trip."
L["TOOLTIP_MINIMAP_SHIFT_LEFT"] = "Shift-click: Live Travel Strip"
L["MAP_FLYOUT_TITLE"] = "QuickRoute — Map Teleports"
L["MAP_ROUTE_TO_ZONE"] = "Route to This Zone"
L["CTX_ROUTE_WITH_QR"] = "Route with QuickRoute"
L["CTX_ROUTE_TO_PLAYER"] = "Route to Player (QuickRoute)"
L["CTX_ROUTE_TO_ENTRANCE"] = "Route to Entrance (QuickRoute)"
L["CTX_ROUTE_TO_SOURCE"] = "Route to Source (QuickRoute)"
L["QUEST_BTN_RIGHT_CLICK_TT"] = "Right-click: Open QuickRoute route"
L["QUEST_DETAIL_ROUTE"] = "Route"
L["EJ_HERO_TELEPORT"] = "Teleport"
L["CURRENCY_PICK_VENDOR"] = "Choose Vendor"
L["CURRENCY_RIGHT_PICK_TT"] = "Right-click to pick a specific vendor"
L["DUNGEON_OFFER_TOAST_ROUTE"] = "Route Here"
L["DUNGEON_OFFER_READY_SHORT"] = "— Ready to travel"
L["DISMISS"] = "Dismiss"
L["SETTINGS_SEC_GENERAL"] = "General & HUD"
L["SETTINGS_SEC_ROUTING"] = "Routing & Waypoints"
L["SETTINGS_SEC_INTEGRATIONS"] = "Blizzard UI Integrations"
L["SETTINGS_SEC_DIAGNOSTICS"] = "Diagnostics"
L["SETTINGS_ROUTE_VIEW_MODE"] = "Default Route Display"
L["SETTINGS_ROUTE_VIEW_MODE_TT"] = "Choose between the compact Live Travel Strip and the parchment Route Details Drawer"
L["ROUTE_VIEW_COMPACT"] = "Live Travel Strip"
L["ROUTE_VIEW_WINDOW"] = "Route Details Drawer"
L["SETTINGS_RESET_POSITIONS"] = "Reset Window Positions"
L["SETTINGS_RESET_POSITIONS_BTN"] = "Reset"
L["SETTINGS_RESET_POSITIONS_TT"] = "Restore all QuickRoute windows to default screen positions"
L["SETTINGS_POSITIONS_RESET"] = "Window positions reset."
L["SETTINGS_NO_LIMIT"] = "No limit"
L["SETTINGS_SHOW_MAP_BUTTON"] = "World Map Teleport Button"
L["SETTINGS_SHOW_MAP_BUTTON_TT"] = "Show the circular teleport button and top-5 flyout on the World Map"
L["SETTINGS_MAP_CLICK_MOD"] = "World Map Quick-Route Click"
L["SETTINGS_MAP_CLICK_MOD_TT"] = "Optional modifier + right-click on the World Map canvas to route directly"
L["SETTINGS_OFF"] = "Off"
L["SETTINGS_MOD_SHIFT_RIGHT"] = "Shift + Right-Click"
L["SETTINGS_MOD_ALT_RIGHT"] = "Alt + Right-Click"
L["SETTINGS_MOD_CTRL_RIGHT"] = "Ctrl + Right-Click"
L["SETTINGS_QUEST_BTN_MODE"] = "Objective Tracker Teleport Action"
L["SETTINGS_QUEST_BTN_MODE_TT"] = "Show inline quick-teleport icons next to tracked quests"
L["SETTINGS_QUEST_SUPERTRACKED"] = "Super-tracked quest only"
L["SETTINGS_QUEST_ALL"] = "All tracked quests"
L["SETTINGS_SHOW_CONTEXT_MENUS"] = "Right-Click Menu Actions"
L["SETTINGS_SHOW_CONTEXT_MENUS_TT"] = "Add 'Route with QuickRoute' entries to native Blizzard context menus"
L["SETTINGS_SHOW_EJ_BUTTON"] = "Adventure Guide Route Button"
L["SETTINGS_SHOW_EJ_BUTTON_TT"] = "Show Route and Hero's Path teleport buttons inside the Adventure Guide"
L["SETTINGS_SHOW_CURRENCY_BUTTON"] = "Currency Vendor Route Button"
L["SETTINGS_SHOW_CURRENCY_BUTTON_TT"] = "Show 'QuickRoute to vendor' in the currency details popup"
L["SETTINGS_SHOW_DUNGEON_OFFER"] = "Group Finder Travel Prompt"
L["SETTINGS_SHOW_DUNGEON_OFFER_TT"] = "Offer a quick travel prompt when invited or accepted into a dungeon group"
L["SETTINGS_OPEN_WAYFINDER_TT"] = "Search any destination, dungeon, or service (/qr to)"
L["BINDING_NEXT_STEP"] = "Use / Advance Next Route Step"
L["BINDING_OPEN_WAYFINDER"] = "Open Wayfinder Search"
L["BINDING_TOGGLE_ATLAS"] = "Toggle Teleport Atlas"
L["BINDING_TOGGLE_TRACKER"] = "Toggle Live Travel Strip"
L["SETTINGS_AUTO_WAYPOINT_TT"] = "Automatically place a waypoint on the next travel step"
L["ROUTE_NO_ACTIVE_TITLE"] = "QuickRoute"
L["TELEPORT"] = "Teleport"
L["WAYPOINT_SET_BUTTON"] = "Set Waypoint"
L["TOOLTIP_SET_WAYPOINT"] = "Place map waypoint for this step"
L["HELP_COMMANDS_HEADER"] = "Commands:"
L["HELP_CMD_WAYFINDER"] = "Open Wayfinder search (where to?)"
L["HELP_CMD_TO"] = "Find fastest route to a destination"
L["HELP_CMD_ATLAS"] = "Toggle Teleport Atlas"
L["HELP_CMD_SERVICE"] = "Route to nearest service"
L["HELP_CMD_CURRENCY"] = "Route to currency vendor"
L["HELP_CMD_MULTI"] = "Plan a multi-stop trip"
L["HELP_CMD_SETTINGS"] = "Open addon settings"
L["HELP_CMD_DEV"] = "Developer & diagnostic tools"

-------------------------------------------------------------------------------
-- German translations (deDE)
-------------------------------------------------------------------------------
if GetLocale() == "deDE" then
    L["STEP_USE_TRANSLOCATION_PAD"] = "Translokationsplattform nach %s benutzen"
    L["STEP_JUMP_TO"] = "Durch den zentralen Schacht nach %s springen"
    L["CHOOSE_DESTINATION"] = "Auswählen: %s"
    L["QUEST_ROUTE_USAGE"] = "Verwendung: /qr quest <Quest-ID> [target|giver]"
    L["DEST_SEARCH_CATALOG"] = "NSCs & Questorte"
    L["CATALOG_GIVER"] = "Questgeber"
    L["CATALOG_REFERENCE"] = "Questort (Referenz)"
    L["CATALOG_NPC"] = "NSC"
    L["CATALOG_LOCATION"] = "Katalogposition (AllTheThings); Phase und Verfügbarkeit können sich ändern."
    L["CATALOG_MORE"] = "Weitere Treffer: Suche eingrenzen."
    L["CATALOG_SEARCH_LANGUAGE"] = "Kein Treffer? Versuche den englischen Namen oder die Quest-/NSC-ID. Übersetzte Katalognamen sind noch nicht vollständig verfügbar."
    L["CURRENCY_VENDOR_MOVED"] = "Position während des Vergleichs geändert. Stehen bleiben und erneut versuchen."
    L["CURRENCY_VENDOR_SELECT"] = "Händler für %s"
    L["CURRENCY_VENDOR_BACK"] = "Zurück zu den Währungen"
    L["CURRENCY_VENDOR_BACK_TT"] = "Klicken, um eine andere Währung auszuwählen."
    L["CURRENCY_VENDOR_OPEN_TT"] = "Klicken, um Händler für diese Währung anzuzeigen."
    L["CURRENCY_VENDOR_KNOWN"] = "Bekannter Händler"
    L["CURRENCY_VENDOR_OBSERVED_SHORT"] = "Besuchter Händler"
    L["PHASE_TITLE"] = "Gebietsphasen"
    L["PHASE_UNKNOWN"] = "Phase unbekannt"
    L["PHASE_PAST"] = "Vergangenheit"
    L["PHASE_PRESENT"] = "Gegenwart"
    L["PHASE_AUTO"] = "Automatisch"
    L["PHASE_ASSUMED"] = "Angenommen: %s"
    L["PHASE_DETECTED"] = "Erkannt: %s"
    L["PHASE_HINT"] = "Bei unbekannter Gebietsphase die aktuelle Phase auswählen. Die Annahme gilt für diese Sitzung und nur ohne Client-Auskunft. Die tatsächliche Phase ändert Zidormi im Gespräch."
    L["STEP_CHANGE_PHASE_TO"] = "Mit Zidormi sprechen: %s"
    L["MULTI_POSITION_CHANGED"] = "Position während des Vergleichs geändert. Stehen bleiben und erneut versuchen."
    L["MULTI_MATRIX_PROGRESS"] = "Reiseetappen vergleichen: %d / %d"
    L["MULTI_ITINERARY"] = "Verbleibende Ziele"
    L["MULTI_EMPTY"] = "Wegpunkte einfügen oder die TomTom-Sammlung importieren."
    L["MULTI_RESUME"] = "Gespeicherte Reise geladen. Mit Erreicht / weiter die Navigation fortsetzen."
    L["MULTI_TOUR_ESTIMATE"] = "Geschätzte Reise: %s (%s; ohne persönliche Teleport-Abklingzeiten)."
    L["MULTI_EXACT"] = "kürzeste geschätzte Reihenfolge"
    L["MULTI_HEURISTIC"] = "optimierte Schätzung"
    L["MULTI_LIVE_FALLBACK"] = "Keine vollständige wiederverwendbare Reise gefunden; nächstes Ziel mit aktuellen Teleports wählen."
    L["MULTI_TITLE"] = "Reise mit mehreren Zielen"
    L["MULTI_HINT"] = "Bis zu 20 Wegpunkte einfügen, einen pro Zeile: /way #84 52.1 73.4 Ziel\nBesuchsreihenfolge optimieren oder Eingabereihenfolge nutzen. Erreichte Ziele bestätigen."
    L["MULTI_FASTEST_NEXT"] = "Gesamte Reise optimieren (wiederverwendbare Wege; Teleports je Etappe)"
    L["MULTI_START"] = "Liste starten"
    L["MULTI_TOMTOM"] = "Aus TomTom"
    L["MULTI_NEXT"] = "Erreicht / weiter"
    L["MULTI_CLEAR"] = "Reise löschen"
    L["MULTI_PROGRESS"] = "Ziel %d von %d: %s"
    L["MULTI_COMPLETE"] = "Reise abgeschlossen."
    L["MULTI_INVALID"] = "Format: /way mapID x y mit Koordinaten von 0 bis 100, ein Ziel pro Zeile."
    L["MULTI_LIMIT"] = "Eine Reise unterstützt 1 bis 20 Ziele. Längere Listen bitte aufteilen."
    L["MULTI_NO_TOMTOM"] = "Keine aktiven TomTom-Wegpunkte gefunden."
    L["ROUTE_FAIL_INVALID_DESTINATION"] = "Dieses Ziel hat keine nutzbare Kartenposition."
    L["ROUTE_FAIL_POSITION_UNAVAILABLE"] = "Deine Position ist noch nicht verfügbar. Das klärt sich meist nach dem Ladebildschirm."
    L["ROUTE_FAIL_GRAPH_UNAVAILABLE"] = "Der Reisegraph ist noch nicht bereit. Bitte gleich noch einmal versuchen."
    L["ROUTE_FAIL_SEARCH_LIMIT"] = "Die Suche hat ihr Budget erreicht, bevor sie fertig war. Das Ziel ist deshalb nicht unerreichbar."
    L["ROUTE_FAIL_BLOCKED"] = "Jede bekannte Route verlangt etwas, das dieser Charakter noch nicht hat."
    L["ROUTE_FAIL_NO_CONNECTION"] = "QuickRoute kennt keine Verbindung zu diesem Ziel."
    L["ROUTE_FAIL_INTERNAL"] = "Die Route konnte nicht gebaut werden. Siehe Debug-Log."
    L["ROUTE_FAIL_STEP_REJECTED"] = "Die einzige bekannte Route nutzt einen Schritt, den du abgelehnt hast. Rechtsklick auf Aktualisieren nimmt Ablehnungen zurück."
    L["ROUTE_FAIL_SUPERSEDED"] = "Ein anderes Ziel hat diese Berechnung ersetzt, bevor sie fertig war."
    L["TARGET_ROLE_OBJECTIVE"] = "Aktives Ziel"
    L["TARGET_ROLE_TURN_IN"] = "Abgabe"
    L["TARGET_ROLE_REFERENCE"] = "Bekannter Ort"
    L["TARGET_ROLE_PREREQUISITE"] = "Vorher nötig"
    L["TARGET_ROLE_ACQUISITION"] = "Quelle"
    L["TARGET_ROLE_SERVICE"] = "Dienst"
    L["TARGET_ROLE_ENTRANCE"] = "Eingang"
    L["TARGET_ROLE_HUB"] = "Knotenpunkt"
    L["DUNGEON_OFFER_ROUTE"] = "Route nach %s"
    L["DUNGEON_OFFER_READY"] = "Gruppe für %s angenommen. QuickRoute öffnen, um dorthin zu routen."
    L["STEP_REJECT"] = "Nicht nutzbar"
    L["STEP_REJECT_TT"] = "Diesen Schritt ablehnen und eine andere Route zu diesem Ziel suchen. Gilt nur für dieses Ziel, für diese Sitzung, und speichert nichts über deinen Charakter."
    L["STEP_REJECT_CLEARED"] = "%d abgelehnte Schritte wiederhergestellt."
    L["STEP_REJECT_RESTORE_TT"] = "Rechtsklick nimmt %d abgelehnte Schritte zurück."
    L["STEP_REJECT_DONE"] = "Schritt abgelehnt: %s. Neuberechnung läuft."
    L["ROUTE_FAIL_RETRY_HINT"] = "Bitte gleich noch einmal versuchen. Das ist ein vorübergehender Zustand, keine fehlende Verbindung."
    L["MULTI_IMPORT_SUMMARY"] = "%d von %d Zeilen übernommen."
    L["MULTI_IMPORT_SKIPPED"] = "Zeile %d ist kein Wegpunkt und wurde übersprungen: %s"
    L["MULTI_IMPORT_BAD_COORDS"] = "Zeile %d enthält kein Koordinatenpaar von 0 bis 100."
    L["MULTI_IMPORT_AMBIGUOUS_COORDS"] = "Zeile %d lässt sich auf zwei Arten lesen: Das Komma kann Dezimalzeichen oder Trennzeichen sein. Bitte beide Koordinaten gleich schreiben."
    L["MULTI_IMPORT_UNKNOWN_MAP"] = "Zeile %d: '%s' ist keine QuickRoute bekannte Zone. Bitte /way #mapID x y verwenden."
    L["MULTI_IMPORT_AMBIGUOUS_MAP"] = "Zeile %d: '%s' passt auf mehrere Zonen. Bitte /way #mapID x y verwenden."
    L["MULTI_IMPORT_MORE"] = "%d weitere Zeilen wurden gemeldet, aber nicht angezeigt."
    L["MULTI_IMPORT_NO_POSITION"] = "Zeile %d nennt keine Karten-ID und die aktuelle Karte ist unbekannt."
    L["MULTI_IMPORT_COMMA_CHOICE"] = "Zeile %d lässt sich auf zwei Arten lesen. Komma als Dezimalzeichen: %s. Komma zwischen den Werten: %s."
    L["MULTI_IMPORT_CHOOSE"] = "Einige Zeilen lassen sich auf zwei Arten lesen. Importiert wird erst, wenn für jede eine Lesart gewählt ist."
    L["MULTI_COMMA_USE"] = "Zeile %d: %s verwenden"
    L["DEST_SEARCH_CURRENCIES"] = "Währungshändler"
    L["CURRENCY_VENDOR_NEAREST"] = "Am schnellsten erreichbar: %s"
    L["CURRENCY_VENDOR_FASTEST"] = "Am schnellsten erreichbar"
    L["CURRENCY_VENDOR_TRAVEL_TIME_TT"] = "Vergleicht die geschätzte Reisezeit zu zugänglichen Händlern, einschließlich verfügbarer Teleports und Transportwege. Berücksichtigt bekannte Händlerstandorte; die Verfügbarkeit kann sich ändern."
    L["CURRENCY_POPUP_ROUTE"] = "QuickRoute zum Händler"
    L["CURRENCY_POPUP_ROUTE_TT"] = "Route zum am schnellsten erreichbaren Händler, der diese Währung annimmt"
    L["TRADING_POST"] = "Handelsposten"
    L["CURRENCY_POPUP_SELLER"] = "QuickRoute zum Verkäufer"
    L["CURRENCY_POPUP_SELLER_TT"] = "Kein bekannter Händler nimmt diese Währung an. Route zum am schnellsten erreichbaren NPC, der sie ausgibt: ein Händler, bei dem du sie zum Kauf gesehen hast, oder einer aus der QuickRoute-Liste"
    L["CURRENCY_POPUP_DELVEBOT"] = "Tiefenbot 7001 rufen"
    L["CURRENCY_POPUP_DELVEBOT_TT"] = "Ruft den Tiefenbot. Sein Dialog bringt dich in eine Tiefe"
    L["CURRENCY_POPUP_DELVE_NOTE"] = "Zah'ran nimmt diese Währung an. Er erscheint nur am Ende einer Tiefe ab Stufe 6"
    L["CURRENCY_SELLER_NONE"] = "Kein besuchter Händler verkauft diese Währung."
    L["CURRENCY_SOURCE_LISTED"] = "Position aus der QuickRoute-Liste; der NPC gibt die Währung über eine Quest oder einen Dienst aus."
    L["ORIN_STRAYLIGHT"] = "Orin Irrlicht"
    L["CURRENCY_POPUP_ABUNDANCE"] = "QuickRoute zum Überfluss"
    L["CURRENCY_POPUP_ABUNDANCE_TT"] = "Route zum gerade aktiven Ort des Überflusses, an dem ein Splitter von Dundun eine Ernte startet"
    L["ABUNDANCE_PLACE"] = "Ort des Überflusses"
    L["ABUNDANCE_NONE"] = "Der aktive Ort des Überflusses ist gerade nicht bekannt."
    L["CURRENCY_VENDOR_NONE"] = "Kein zugänglicher bekannter Händler für diese Währung. Händlerbesuche ergänzen den Katalog um beobachtete Standorte."
    L["CURRENCY_VENDOR_OBSERVED"] = "Beobachteter Händlerstandort; Angebot, Phase und Zugang können sich ändern."
    L["DEST_SEARCH_ALL_QUESTS"] = "Quests und Kartenziele"
    L["DESTINATION_UNAVAILABLE"] = "Keine bestätigten Zielkoordinaten verfügbar."
    L["DESTINATION_INACCESSIBLE"] = "Dieses Ziel ist für deinen Charakter nicht mehr verfügbar."
    L["CURRENCY_VENDORS"] = "Währungshändler"
    L["MULTI_ROUTE"] = "Mehrere Ziele"
    L["DUNGEON_OTHER"] = "Weitere Eingänge"
    L["TOOLTIP_CURRENCY_VENDORS"] = "Vergleiche die geschätzte Reisezeit zu Händlern für die gewählte Währung, einschließlich verfügbarer Teleports."
    L["TOOLTIP_MULTI_ROUTE"] = "Plane eine Reise mit mehreren Zielen."
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s geladen"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute FEHLER:|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute WARNUNG|r: "
    L["ADDON_FIRST_RUN"] = "Tippe |cFFFFFF00/qr|r zum Öffnen oder |cFFFFFF00/qrhelp|r für Befehle."
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
    L["MINIMAP_SHOWN"] = "Minimap-Button angezeigt"
    L["MINIMAP_HIDDEN"] = "Minimap-Button versteckt"
    L["PRIORITY_SET_TO"] = "Wegpunkt-Priorität auf '%s' gesetzt"
    L["PRIORITY_USAGE"] = "Verwendung: /qr dev priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "Aktuelle Priorität"

    -- UI Elements
    L["DESTINATION"] = "Ziel:"
    L["NO_WAYPOINT"] = "Kein Wegpunkt gesetzt"
    L["REFRESH"] = "Aktualisieren"
    L["COPY_DEBUG"] = "Debug kopieren"
    L["ZONE_INFO"] = "Zoneninfo"
    L["INVENTORY"] = "Inventar"
    L["NAV"] = "Nav"
    L["USE"] = "Nutzen"
    L["CLOSE"] = "Schließen"
    L["FILTER"] = "Filter:"
    L["ALL"] = "Alle"
    L["ITEMS"] = "Gegenstände"
    L["TOYS"] = "Spielzeug"
    L["SPELLS"] = "Zauber"

    -- Status Labels
    L["STATUS_READY"] = "BEREIT"
    L["STATUS_ON_CD"] = "CD"
    L["STATUS_OWNED"] = "BESITZT"
    L["STATUS_MISSING"] = "FEHLT"
    L["STATUS_NA"] = "N/V"
    L["STATUS_ZONE"] = "NICHT HIER"

    -- Panels
    L["TELEPORT_INVENTORY"] = "Teleport-Inventar"
    L["COPY_DEBUG_TITLE"] = "Debug-Info kopieren (Strg+C)"

    -- Status Messages
    L["CALCULATING"] = "Berechne..."
    L["SCANNING"] = "Scanne..."
    L["IN_COMBAT"] = "Im Kampf"
    L["CANNOT_USE_IN_COMBAT"] = "Im Kampf nicht nutzbar"
    L["EQUIP_THEN_CLICK_AGAIN"] = "%s angelegt. Zum Teleportieren erneut klicken."
    L["WAYPOINT_SET"] = "Wegpunkt gesetzt für %s"
    L["NO_PATH_FOUND"] = "Keine Route gefunden"
    L["NO_DESTINATION"] = "Kein Ziel für diesen Schritt"
    L["CANNOT_FIND_LOCATION"] = "Position für %s nicht gefunden"
    L["SET_WAYPOINT_HINT"] = "Setze einen Wegpunkt um Route zu berechnen"
    L["PATH_CALCULATION_ERROR"] = "Fehler bei Routenberechnung"
    L["DESTINATION_NOT_REACHABLE"] = "Ziel mit aktuellen Teleports nicht erreichbar"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "Debug-Modus aktiviert"
    L["DEBUG_MODE_DISABLED"] = "Debug-Modus deaktiviert"
    L["FOUND_TELEPORTS"] = "%d Teleportmethoden gefunden"
    L["UI_INITIALIZED"] = "UI initialisiert"
    L["TELEPORT_PANEL_INITIALIZED"] = "TeleportPanel initialisiert"
    L["SECURE_BUTTONS_INITIALIZED"] = "SecureButtons mit %d Buttons initialisiert"
    L["POOL_EXHAUSTED"] = "SecureButtons-Pool erschöpft (%d Buttons in Verwendung)"

    -- Summary
    L["SHOWING_TELEPORTS"] = "Zeige %d Teleporte | %d im Besitz | %d bereit"
    L["ESTIMATED_TRAVEL_TIME"] = "%s geschätzte Reisezeit"
    L["SOURCE"] = "Quelle"
    L["SOURCE_MAP_PIN"] = "Kartenmarkierung"
    L["SOURCE_MAP_CLICK"] = "Kartenklick"
    L["SOURCE_QUEST"] = "Questziel"
    L["NO_ROUTE_HINT"] = "Versuche ein anderes Ziel oder scanne Teleports (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "Ziel:"
    L["WAYPOINT_AUTO"] = "Automatisch"
    L["WAYPOINT_MAP_PIN"] = "Kartenmarkierung"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "Questziel"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "Wegpunktziel zur Navigation auswählen"
    L["NO_WAYPOINTS_AVAILABLE"] = "Keine Wegpunkte verfügbar"

    -- Column Headers
    L["NAME"] = "Name"
    L["DESTINATION_HEADER"] = "Ziel"
    L["STATUS"] = "Status"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "Route zu deinem Wegpunkt neu berechnen"
    L["TOOLTIP_DEBUG"] = "Debug-Informationen in Zwischenablage kopieren"
    L["TOOLTIP_ZONE"] = "Zonen-Debug-Infos in Zwischenablage kopieren"
    L["MORE_MENU"] = "Mehr"
    L["TOOLTIP_HELP"] = "Was die Knöpfe dieses Fensters tun"
    L["HELP_TITLE"] = "So funktioniert das Routenfenster"
    L["HELP_SEARCH"] = "Ziel: Ort, Dungeon, Händler oder Währung eingeben."
    L["HELP_REFRESH"] = "Aktualisieren: Route neu berechnen. Rechtsklick nimmt abgelehnte Etappen zurück."
    L["HELP_COMPACT"] = "Kompakt: Route als kleinen Tracker neben der Minikarte zeigen."
    L["HELP_MORE"] = "Mehr: Mehrere Ziele, Währungshändler, Gebietsphasen und Debug-Werkzeuge."
    L["HELP_PLAN"] = "Reiseplan: alle Etappen bis zum Ziel, nach Kontinent gruppiert. Die Etappe mit Jetzt ist die nächste."
    L["HELP_PANEL"] = "Nächste Aktion: ein Klick erledigt die aktuelle Etappe. Benutzen für einen Teleport, Wegpunkt setzen für einen Ort, Etappe nicht möglich für einen anderen Weg."
    L["HELP_REOPEN"] = "Der Knopf ? öffnet diese Hilfe wieder."
    L["HELP_DONE"] = "Verstanden"
    L["COMPACT_MODE"] = "Kompakt"
    L["TOOLTIP_COMPACT_MODE"] = "Die Route in der kompakten Live-Reiseleiste zeigen. Der Erweitern-Knopf holt das Routendetails-Fenster zurück."
    L["TRACKER_WINDOW"] = "Fenster"
    L["TRACKER_WINDOW_TT"] = "Die Route wieder im großen Fenster zeigen"
    L["TRACKER_CLOSE_TT"] = "Tracker ausblenden. Die Route bleibt; der Minikarten-Knopf zeigt sie wieder."
    L["TRACKER_MORE_STEPS"] = "+%d weitere Etappen"
    L["ROUTE_NOW"] = "Jetzt"
    L["ROUTE_PANEL_TIME"] = "Reisezeit"
    L["ROUTE_PANEL_NEXT"] = "Nächste Aktion"
    L["ROUTE_PANEL_STEPS"] = "%d Etappen"
    L["ROUTE_PANEL_CONTINENTS"] = "%d Kontinente"
    L["ROUTE_PANEL_USE"] = "Benutzen"
    L["ROUTE_PANEL_NAV"] = "Wegpunkt setzen"
    L["ROUTE_PANEL_REJECT"] = "Etappe nicht möglich"
    L["TOOLTIP_MORE_MENU"] = "Mehrere Ziele, Währungshändler, Gebietsphasen und Debug-Werkzeuge"
    L["TOOLTIP_PHASES"] = "Zeigt, welche Phase eines Gebiets du siehst und wo Zidormi sie wechselt"
    L["TOOLTIP_TELEPORTS"] = "Teleport-Inventar öffnen"
    L["TOOLTIP_NAV"] = "Navigations-Wegpunkt zu diesem Ziel setzen"
    L["TOOLTIP_USE"] = "Diesen Teleport verwenden"
    L["HEARTH_DESTINATION_HINT"] = "QuickRoute kann dem Gasthaus dieses Ruhesteins noch keine eindeutige Position zuordnen. Benutze ihn einmal oder binde dich an ein Gasthaus, damit QR seine Position für Routen lernt."
    L["HEARTH_DESTINATION_CATALOG_HINT"] = "Ziel im Gasthauskatalog gefunden und in Routen berücksichtigt. Die Position ist eine Näherung; eine beobachtete Ruhesteinankunft präzisiert sie."
    L["HEARTH_DESTINATION_DEFAULT_HINT"] = "Standardziel ist das Gasthaus in der aktuellen Gebietsversion. Seine Position ist geschätzt; eine beobachtete Ankunft oder neue Bindung hat automatisch Vorrang."
    L["DEATH_GATE_DESTINATION_HINT"] = "Das Ziel der Todespforte hängt von deinem Fortschritt und Rückkehrpunkt ab. QuickRoute kann es im aktuellen Zustand nicht verifizieren und berücksichtigt es deshalb nicht in der Routenberechnung."

    -- Action Types
    L["ACTION_TELEPORT"] = "Teleport"
    L["ACTION_WALK"] = "Laufen"
    L["ACTION_FLY"] = "Fliegen"
    L["ACTION_PORTAL"] = "Portal"
    L["ACTION_HEARTHSTONE"] = "Ruhestein"
    L["ACTION_USE_TELEPORT"] = "%s benutzen um nach %s zu teleportieren"
    L["ACTION_USE"] = "%s benutzen"
    L["ACTION_BOAT"] = "Schiff"
    L["ACTION_ZEPPELIN"] = "Zeppelin"
    L["ACTION_TRAM"] = "Tram"
    L["ACTION_TRAVEL"] = "Reisen"
    L["ACTION_TELEPORT_TO"] = "Teleport nach %s"
    L["ACTION_PORTAL_TO"] = "Portal nach %s"
    L["ACTION_TRAVEL_TO"] = "Reise nach %s"
    L["ACTION_BOAT_TO"] = "Schiff nach %s"
    L["ACTION_ZEPPELIN_TO"] = "Zeppelin nach %s"
    L["ACTION_TRAM_TO"] = "Tram nach %s"
    L["ACTION_FLY_TO"] = "Flug nach %s"
    L["COOLDOWN_SHORT"] = "AZ"

    -- Step Descriptions
    L["STEP_GO_TO"] = "Gehe zu %s"
    L["STEP_GO_TO_IN_ZONE"] = "Gehe zu %s in %s"
    L["STEP_TAKE_PORTAL"] = "Portal nach %s nehmen"
    L["STEP_TAKE_BOAT"] = "Schiff nach %s nehmen"
    L["STEP_TAKE_ZEPPELIN"] = "Zeppelin nach %s nehmen"
    L["STEP_TAKE_TRAM"] = "Tiefenbahn nach %s nehmen"
    L["STEP_TELEPORT_TO"] = "Teleport nach %s"

    -- Route Progress
    L["STEP_COMPLETED"] = "erledigt"
    L["STEP_CURRENT"] = "aktuell"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "Auto-Wegpunkt: "
    L["AUTO_WAYPOINT_ON"] = "AN (setzt TomTom/nativen Wegpunkt für ersten Schritt)"
    L["AUTO_WAYPOINT_OFF"] = "AUS (WoW-eigene Navigation wird verwendet)"
    L["SETTINGS_GENERAL"] = "Allgemein"
    L["SETTINGS_NAVIGATION"] = "Navigation"
    L["SETTINGS_SHOW_MINIMAP"] = "Minimap-Button anzeigen"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "Minimap-Button ein- oder ausblenden"
    L["SETTINGS_AUTO_WAYPOINT"] = "Wegpunkt automatisch setzen"
    L["SETTINGS_CONSIDER_CD"] = "Abklingzeiten beachten"
    L["SETTINGS_CONSIDER_CD_TT"] = "Teleport-Abklingzeiten in Routenberechnungen einbeziehen"
    L["SETTINGS_AUTO_DEST"] = "Quest-Routen automatisch"
    L["SETTINGS_AUTO_DEST_TT"] = "QuickRoute (Live-Reiseleiste oder Routendetails-Fenster) zeigen, wenn eine verfolgte Quest in eine andere Zone führt. Eine offene Anzeige wird bei jedem Ziel aktualisiert."
    L["SETTINGS_ROUTING"] = "Routenberechnung"
    L["SETTINGS_MAX_COOLDOWN"] = "Max. Abklingzeit (Stunden)"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "Teleports mit längeren Abklingzeiten ausschließen"
    L["SETTINGS_LOADING_TIME"] = "Ladebildschirmzeit (Sekunden)"
    L["SETTINGS_LOADING_TIME_TT"] = "Addiert diese Sekunden zu jedem Teleport/Portal bei der Routenberechnung für Ladebildschirme. Höhere Werte bevorzugen Laufen gegenüber kurzen Teleports. Auf 0 setzen um Ladezeiten zu ignorieren."
    L["SETTINGS_APPEARANCE"] = "Darstellung"
    L["SETTINGS_WINDOW_SCALE"] = "Fensterskalierung"
    L["SETTINGS_WINDOW_SCALE_TT"] = "Gewünschte Größe der Routen- und Teleportfenster (75%-150%). Bei wenig Platz werden die Fenster automatisch an den Bildschirm angepasst."
    L["SETTINGS_DESCRIPTION"] = "So einfach und schnell wie möglich zu jedem Ziel gelangen."
    L["SETTINGS_FEATURES"] = "Funktionen"
    L["SETTINGS_FEAT_ROUTING"] = "Optimale Routenführung"
    L["SETTINGS_FEAT_TELEPORTS"] = "Teleport-Browser"
    L["SETTINGS_FEAT_MAPBUTTON"] = "Weltkarten-Button"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "Quest-Tracker-Buttons"
    L["SETTINGS_FEAT_COLLAPSING"] = "Routenschritte zusammenfassen"
    L["SETTINGS_FEAT_AUTODEST"] = "Auto-Ziel"
    L["SETTINGS_FEAT_POIROUTING"] = "Kartenklick-Routing"
    L["SETTINGS_FEAT_DESTGROUP"] = "Zielgruppierung"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "Linksklick: Route / Live-Reiseleiste umschalten"
    L["TOOLTIP_MINIMAP_RIGHT"] = "Rechtsklick: Teleport-Atlas umschalten"
    L["TOOLTIP_MINIMAP_DRAG"] = "Ziehen: Knopf verschieben"
    L["TOOLTIP_COMPARTMENT_LEFT"] = "Linksklick: Wegfinder öffnen"
    L["TOOLTIP_COMPARTMENT_RIGHT"] = "Rechtsklick: Teleport-Atlas umschalten"
    L["TOOLTIP_COMPARTMENT_MIDDLE"] = "Mittelklick: Live-Reiseleiste umschalten"
    L["TOOLTIP_COMPARTMENT_SHIFT_LEFT"] = "Umschalt-Klick: Routendetails-Fenster umschalten"
    L["TOOLTIP_MINIMAP_DRAG"] = "Ziehen: Button verschieben"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "Mittelklick: Schnell-Teleports"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "Schnell-Teleports"
    L["MINI_PANEL_NO_TELEPORTS"] = "Keine Teleporte verfügbar"
    L["MINI_PANEL_SUMMON_MOUNT"] = "Reittier rufen"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "Zufälliger Favorit"
    L["MINI_PANEL_VIEW_TILES"] = "Kacheln"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "Eine Karte pro Teleport: die Kontinentkarte mit einem roten Kreuz am Ziel."
    L["MINI_PANEL_VIEW_TABLE"] = "Kartentisch"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "Alle Kontinente auf einem Tisch, jeder Teleport an seinem Ziel angeheftet."
    L["MINI_PANEL_VIEW_JOURNAL"] = "Reisebuch"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "Eine Liste auf Pergament mit einer kleinen Karte zu jedem Teleport."
    L["MINI_PANEL_NO_FIXED_PLACE"] = "Ohne festen Ort"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "Dungeons & Schlachtzüge"
    L["DUNGEON_PICKER_SEARCH"] = "Suchen..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "Keine passenden Instanzen"
    L["DUNGEON_NO_ENTRANCE_COORDS"] = "Keine Eingangskoordinaten vorhanden"
    L["DUNGEON_ROUTE_TO"] = "Route zum Eingang"
    L["DUNGEON_ROUTE_TO_TT"] = "Berechne die schnellste Route zum Eingang dieser Instanz"
    L["DUNGEON_TAG"] = "Dungeon"
    L["DUNGEON_RAID_TAG"] = "Schlachtzug"
    L["DUNGEON_ENTRANCE"] = "%s Eingang"
    L["EJ_ROUTE_BUTTON_TT"] = "Route zum Eingang dieser Instanz"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "Ziele suchen..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "Aktiver Wegpunkt"
    L["DEST_SEARCH_CITIES"] = "Staedte"
    L["DEST_SEARCH_DUNGEONS"] = "Dungeons & Schlachtzuege"
    L["DEST_SEARCH_NO_RESULTS"] = "Keine passenden Ziele"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "Klicken um Route zu berechnen"
    L["DEST_SEARCH_ATT"] = "ATT: Gegenstände und Händler"
    L["ATT_SEARCH_LOADING"] = "ATT wird durchsucht..."
    L["ATT_SEARCH_MORE"] = "Suchgrenze erreicht. Suche eingrenzen."
    L["ATT_SEARCH_HINT"] = "Bereits in WoW oder ATT geladene Namen sind durchsuchbar; auch ein Gegenstandslink oder eine ID funktioniert."
    L["ATT_SEARCH_ITEM_SOURCE"] = "Bezugsquelle für %s"
    L["ATT_SEARCH_NPC"] = "NSC/Händler"
    L["ATT_SEARCH_SOURCE_TT"] = "Route zu dieser in ATT erfassten Bezugsquelle. Die Verfügbarkeit wird beim Auswählen geprüft."
    L["ATT_SEARCH_PURCHASE_TT"] = "Du kannst diese Bezugsquelle besuchen. Für den Kauf kann weiterer Ruf oder Ruhm erforderlich sein."

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "Auktionshaus"
    L["SERVICE_BANK"] = "Bank"
    L["SERVICE_VOID_STORAGE"] = "Leerenlager"
    L["SERVICE_CRAFTING_TABLE"] = "Handwerkstisch"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "Nächstes Auktionshaus"
    L["SERVICE_NEAREST_BANK"] = "Nächste Bank"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "Nächstes Leerenlager"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "Nächster Handwerkstisch"
    L["DEST_SEARCH_SERVICES"] = "Dienste"
    L["DEST_SEARCH_QUESTS"] = "Verfolgte Quests"

    -- Errors / Hints
    L["UNKNOWN"] = "Unbekannt"
    L["UNKNOWN_VENDOR"] = "Unbekannter Händler"
    L["QUEST_FALLBACK"] = "Quest #%d"
    L["TELEPORT_FALLBACK"] = "Teleport"
    L["NO_LIMIT"] = "Kein Limit"
    L["WAYPOINT_DETECTION_FAILED"] = "Wegpunkterkennung fehlgeschlagen"
    L["TOOLTIP_RESCAN"] = "Inventar nach Teleport-Gegenständen erneut durchsuchen"
    L["HOW_TO_OBTAIN"] = "So erhältlich:"
    L["ACQUISITION_HELP"] = "So erhältlich"
    L["ACQUISITION_CLICK_HINT"] = "Linksklick: Details in ATT, sofern verfügbar. Rechtsklick: QuickRoute-Bezugsquellen und Weg dorthin."
    L["ACQUISITION_VENDOR_ROUTE"] = "Weg zum Händler"
    L["ACQUISITION_VENDOR_UNKNOWN"] = "Für diese Bezugsquelle ist noch keine genaue Position bekannt."
    L["ACQUISITION_COPY_LINK"] = "Details auf Wowhead: Link markieren und Strg+C drücken."
    L["ACQUISITION_ATT_HINT"] = "Optional: ALL THE THINGS ergänzt Gegenstands-Tooltips um Sammlungsdetails und Bezugsquellen."
    L["ACQUISITION_OPEN_ATT"] = "In ATT öffnen"
    L["ACQUISITION_ATT_UNAVAILABLE"] = "ATT konnte diesen Eintrag nicht öffnen. Hier stehen die verfügbaren Angaben zur Beschaffung."
    L["ACQUISITION_SOURCE"] = "Bezugsquelle"
    L["ACQUISITION_SOURCE_ROUTE"] = "Weg zur Bezugsquelle"
    L["ACQUISITION_ATT_SOURCE"] = "Eine in ALL THE THINGS hinterlegte Bezugsquelle"
    L["ACQUISITION_NPC_FALLBACK"] = "NSC %d"
    L["ACQUISITION_QUEST_GROUP"] = "Vorausgesetzte Quests (%d von %d): %s"
    L["ACQUISITION_COST"] = "Kosten"
    L["STATUS_UNAVAILABLE"] = "Nicht nutzbar"
    L["HINT_CHECK_TOY_VENDORS"] = "Spielzeughändler, Weltdrops oder Erfolge prüfen"
    L["HINT_REQUIRES_ENGINEERING"] = "Erfordert Ingenieurskunst"
    L["HINT_CHECK_WOWHEAD"] = "Auf Wowhead nach Beschaffungsdetails suchen"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "Gebundener Ort"
    L["DEST_GARRISON"] = "Garnison"
    L["DEST_GARRISON_SHIPYARD"] = "Garnisons-Werft"
    L["DEST_CAMP_LOCATION"] = "Lagerort"
    L["DEST_RANDOM"] = "Zufälliger Ort"
    L["DEST_RANDOM_DELVE"] = "Zufällige Tiefe"
    L["DEST_ILLIDARI_CAMP"] = "Illidari-Lager"
    L["DEST_RANDOM_NORTHREND"] = "Zufälliger Ort in Nordend"
    L["DEST_RANDOM_PANDARIA"] = "Zufälliger Ort in Pandaria"
    L["DEST_RANDOM_DRAENOR"] = "Zufälliger Ort in Draenor"
    L["DEST_RANDOM_ARGUS"] = "Zufälliger Ort auf Argus"
    L["DEST_RANDOM_KUL_TIRAS"] = "Zufälliger Ort in Kul Tiras"
    L["DEST_RANDOM_ZANDALAR"] = "Zufälliger Ort in Zandalar"
    L["DEST_RANDOM_SHADOWLANDS"] = "Zufälliger Ort in den Schattenlanden"
    L["DEST_RANDOM_DRAGON_ISLES"] = "Zufälliger Ort auf den Dracheninseln"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "Zufälliger Ort in Khaz Algar"
    L["DEST_HOMESTEAD"] = "Grundstück"
    L["DEST_RANDOM_WORLDWIDE"] = "Zufälliger Ort weltweit"
    L["DEST_RANDOM_NATURAL"] = "Zufälliger natürlicher Ort"
    L["DEST_RANDOM_BROKEN_ISLES"] = "Zufällige Ley-Linie der Verheerten Inseln"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "Questbelohnung der Legion-Einstiegsquestreihe"
    L["ACQ_WOD_INTRO"] = "Questbelohnung der Warlords-of-Draenor-Einstiegsquestreihe"
    L["ACQ_KYRIAN"] = "Kyrianer-Pakt-Feature"
    L["ACQ_VENTHYR"] = "Venthyr-Pakt-Feature"
    L["ACQ_NIGHT_FAE"] = "Nachtfae-Pakt-Feature"
    L["ACQ_NECROLORD"] = "Nekrolord-Pakt-Feature"
    L["ACQ_ARGENT_TOURNAMENT"] = "Ehrfürchtig beim Argentumkreuzzug + Streiter der Fraktion beim Argentumturnier"
    L["ACQ_HELLSCREAMS_REACH"] = "Ehrfürchtig bei Höllschreis Hand (Tol-Barad-Dailys)"
    L["ACQ_BARADINS_WARDENS"] = "Ehrfürchtig bei Baradins Wächter (Tol-Barad-Dailys)"
    L["ACQ_KARAZHAN_OPERA"] = "Drop vom Großen Bösen Wolf (Oper) in Karazhan"
    L["ACQ_ICC_LK25"] = "Drop vom heroischen Lichkönig 25 in der Eiskronenzitadelle"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "Derzeit nicht erhältlich"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "Nicht erhältlich"
    L["ACQUISITION_REPUTATION_MIN"] = "%s: mindestens %g Ruf"
    L["ACQUISITION_REPUTATION_MAX"] = "%s: weniger als %g Ruf"
    L["ACQUISITION_RENOWN_MIN"] = "%s: Ruhmstufe %g erforderlich"
    L["ACQUISITION_FACTION_FALLBACK"] = "Fraktion %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "Laut ALL THE THINGS ist dieser Teleport über die hinterlegten Bezugsquellen derzeit nicht mehr erhältlich. Bereits erlernte Teleports bleiben nutzbar."
    L["REQ_REPUTATION"] = "Ruf"
    L["REQ_QUEST"] = "Quest"
    L["REQ_ACHIEVEMENT"] = "Erfolg"
    L["REQ_COMPLETE"] = "Abgeschlossen"
    L["REQ_IN_PROGRESS"] = "In Bearbeitung"
    L["REQ_NOT_STARTED"] = "Nicht begonnen"
    L["REQ_CURRENT"] = "Aktuell"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "Nach Ziel gruppieren"
    L["GROUP_BY_DEST_TT"] = "Teleports nach Zielzone gruppieren"
    L["TELEPORTS_COUNT"] = "%d Teleports"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "Spielzeugsammlung (accountweit)"
    L["LOC_IN_BAGS"] = "In Taschen (Tasche %d, Platz %d)"
    L["LOC_IN_BANK_MAIN"] = "In Bank (Hauptfach)"
    L["LOC_IN_BANK_BAG"] = "In Bank (Tasche %d)"
    L["LOC_BANK_OR_BAGS"] = "Ort: Bank oder Taschen (Bank besuchen zum Prüfen)"
    L["LOC_VENDOR"] = "Händler:"
    L["LOC_LOCATION"] = "Ort:"

    -- Availability filter
    L["AVAIL_ALL"] = "Alle anzeigen"
    L["AVAIL_USABLE"] = "Jetzt nutzbar"
    L["AVAIL_OBTAINABLE"] = "Erhältlich"
    L["AVAIL_FILTER_TT"] = "Filter wechseln: Alle (alles) / Jetzt nutzbar (bereit, im Besitz) / Erhältlich (besessen + erhältlich, ohne Fraktions-/Klassenbeschränkung)"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - Routenfenster | /qrteleports - Inventar | /qrtest graph - Tests ausführen"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "Symbol-Buttons verwenden"
    L["SETTINGS_ICON_BUTTONS_TT"] = "Textbeschriftungen auf Buttons durch Symbole ersetzen für eine kompaktere Oberfläche"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "Diagnose-Protokoll (für Fehlerberichte)"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "Protokolliert Fensteröffnungen, Wegpunktänderungen, Quest- und Reiseereignisse ausführlich in den SavedVariables. Gespeichert bei /reload oder Abmelden; Export mit scripts/export_trace.py. Standardmäßig aus."
    L["SETTINGS_ZONE_SURVEY"] = "Zonenerfassung (Zonenwechsel aufzeichnen)"
    L["SETTINGS_ZONE_SURVEY_TT"] = "Zeichnet bei jedem Zonenwechsel auf, auf welcher Karte du ankommst und woher du kamst (zu Fuß, per Flug oder über einen Ladebildschirm). Wird nur lokal in den SavedVariables gespeichert und nirgendwohin gesendet. Standardmäßig aus."
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute: Die Zonenerfassung ist jetzt standardmäßig aus. Zum Aufzeichnen unter Optionen > AddOns > QuickRoute anhaken oder /qrsurvey on eingeben. Bisher Aufgezeichnetes bleibt erhalten."
    L["SETTINGS_DATA_COLLECTION"] = "Reisebeobachtungen (nur lokal)"
    L["SETTINGS_DATA_COLLECTION_TT"] = "Zeichnet Teleport-Landungen, unbekannte Teleports, Routen ohne Ergebnis, Schrittzeiten, abgelehnte Schritte und Berechnungszeiten auf. Die Zonenerfassung hat eine eigene Einstellung. Die Daten bleiben in der SavedVariables-Datei auf diesem Computer und werden nirgendwohin gesendet. /qrdata zeigt die Anzahl. Standardmäßig aus."
    L["DATA_COLLECTION_ON"] = "Reisebeobachtungen sind an. Die Daten bleiben in der SavedVariables-Datei auf diesem Computer und werden nirgendwohin gesendet."
    L["DATA_COLLECTION_OFF"] = "Reisebeobachtungen sind aus."
    L["DATA_COLLECTION_CLEARED"] = "Reisebeobachtungen gelöscht."
    L["DATA_COLLECTION_COUNTS"] = "Teleport-Landungen %d, unbekannte Teleports %d, Routen ohne Ergebnis %d, Schrittzeiten %d, abgelehnte Schritte %d, Berechnungszeiten %d, Währungen ohne bekannten Händler %d, abgelehnte Teleport-Nutzungen %d. /qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "Reisebeobachtungen"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "Reisebeobachtungen: %d neue Einträge"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute: Aufzeichnung sichern"
    L["SAVE_REMINDER_ACTIVE"] = "Aktiv: %s"
    L["SAVE_REMINDER_TRACE_NAME"] = "Diagnose-Protokoll"
    L["SAVE_REMINDER_SURVEY_NAME"] = "Zonenerfassung"
    L["SAVE_REMINDER_WHY"] = "WoW speichert Addon-Daten nur bei /reload oder beim Abmelden. Bei Absturz oder Verbindungsabbruch geht alles seitdem Aufgezeichnete verloren."
    L["SAVE_REMINDER_UNSAVED"] = "Nicht gespeichert: %d Einträge"
    L["SAVE_REMINDER_TRACE_FILL"] = "Protokollpuffer seit dem Speichern: %d %%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d von %d Einträgen, %d von %d KB"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "Bei 100 % gehen ungespeicherte Einträge verloren."
    L["SAVE_REMINDER_SURVEY_NEW"] = "Zonenerfassung: %d neue Übergänge"
    L["SAVE_REMINDER_RELOAD"] = "Jetzt neu laden"
    L["SAVE_REMINDER_CLOSE"] = "Schließen"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute: Im Kampf kein Neuladen möglich. Bitte nach dem Kampf neu laden."
    L["SETTINGS_SAVE_REMINDER"] = "An das Sichern der Aufzeichnung erinnern"
    L["SETTINGS_SAVE_REMINDER_TT"] = "Solange Diagnose-Protokoll, Zonenerfassung oder Reisebeobachtungen aufzeichnen, ab und zu ein Neuladen anbieten, damit die Daten auf die Festplatte kommen. Nie im Kampf, auf einem Flug, im Ladebildschirm oder in einer Instanz."
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "Erinnerung zum Sichern alle (Minuten)"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "Minuten zwischen zwei Erinnerungen"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "Erinnerung schließt nach (Sekunden)"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "Die Erinnerung schließt sich nach so vielen Sekunden ohne Eingabe von selbst"
    L["SETTINGS_HEADER_SUBTITLE"] = "Kürzester Weg zum Ziel, über Teleports, Portale und Zauber."
    L["SETTINGS_VERSION"] = "Version"
    L["SETTINGS_TOMTOM"] = "TomTom"
    L["SETTINGS_TOMTOM_FOUND"] = "erkannt"
    L["SETTINGS_TOMTOM_FOUND_VERSION"] = "erkannt, v%s"
    L["SETTINGS_TOMTOM_MISSING"] = "nicht gefunden"
    L["SETTINGS_TELEPORTS_FOUND"] = "Teleports erkannt"
    L["SETTINGS_OPEN_ROUTE"] = "Routenfenster öffnen"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "Linksklick: Nahe Teleporte & Zonenroute"
    L["MAP_BTN_RIGHT_CLICK"] = "Rechtsklick: Routendetails-Fenster umschalten"
    L["MAP_BTN_CTRL_RIGHT"] = "Strg+Rechtsklick auf Karte: Route zum Ort"
    L["QUEST_TRACK_HINT"] = "Shift+Klick auf Quest: Route zum Ziel"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "Keine nahen Teleporte auf diesem Kontinent"
    L["MAP_FLYOUT_NO_TELEPORTS"] = "Keine nahen Teleporte auf diesem Kontinent"
    L["SIDEBAR_COLLAPSE_TT"] = "Klicken zum Ein-/Ausklappen"
    L["SECTION_COLLAPSE_TT"] = "Klicken zum Ein-/Ausklappen"

    -- Main frame tabs
    L["TAB_ROUTE"] = "Route"
    L["TAB_TELEPORTS"] = "Teleport-Atlas"
    L["FILTER_OPTIONS"] = "Filteroptionen"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "Screenshot im Screenshots-Ordner gespeichert"
    L["SCREENSHOT_COMBAT"] = "Screenshots können im Kampf nicht erstellt werden"
    L["SCREENSHOT_CYCLING"] = "Durchlaufe Panels für Screenshots..."
    L["SCREENSHOT_DONE"] = "Alle Screenshots erstellt!"
end

-------------------------------------------------------------------------------
-- French translations (frFR)
-------------------------------------------------------------------------------
if GetLocale() == "frFR" then
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s chargé"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute ERREUR :|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute ATTENTION|r : "
    L["ADDON_FIRST_RUN"] = "Tapez |cFFFFFF00/qr|r pour ouvrir ou |cFFFFFF00/qrhelp|r pour les commandes."
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r : "
    L["MINIMAP_SHOWN"] = "Bouton minimap affiché"
    L["MINIMAP_HIDDEN"] = "Bouton minimap masqué"
    L["PRIORITY_SET_TO"] = "Priorité du waypoint définie sur '%s'"
    L["PRIORITY_USAGE"] = "Usage : /qr priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "Priorité actuelle"

    -- UI Elements
    L["DESTINATION"] = "Destination :"
    L["NO_WAYPOINT"] = "Aucun point de passage défini"
    L["REFRESH"] = "Actualiser"
    L["COPY_DEBUG"] = "Copier Debug"
    L["ZONE_INFO"] = "Info Zone"
    L["INVENTORY"] = "Inventaire"
    L["NAV"] = "Nav"
    L["USE"] = "Utiliser"
    L["CLOSE"] = "Fermer"
    L["FILTER"] = "Filtre :"
    L["ALL"] = "Tous"
    L["ITEMS"] = "Objets"
    L["TOYS"] = "Jouets"
    L["SPELLS"] = "Sorts"

    -- Status Labels
    L["STATUS_READY"] = "PRÊT"
    L["STATUS_ON_CD"] = "EN RA"
    L["STATUS_OWNED"] = "POSSÉDÉ"
    L["STATUS_MISSING"] = "MANQUANT"
    L["STATUS_NA"] = "N/D"

    -- Panels
    L["TELEPORT_INVENTORY"] = "Inventaire de téléportation"
    L["COPY_DEBUG_TITLE"] = "Copier les infos de debug (Ctrl+C)"

    -- Status Messages
    L["CALCULATING"] = "Calcul en cours..."
    L["SCANNING"] = "Analyse..."
    L["IN_COMBAT"] = "En combat"
    L["CANNOT_USE_IN_COMBAT"] = "Inutilisable en combat"
    L["WAYPOINT_SET"] = "Point de passage défini pour %s"
    L["NO_PATH_FOUND"] = "Aucun itinéraire trouvé"
    L["NO_DESTINATION"] = "Pas de destination pour cette étape"
    L["CANNOT_FIND_LOCATION"] = "Impossible de trouver l'emplacement de %s"
    L["SET_WAYPOINT_HINT"] = "Définir un point de passage pour calculer l'itinéraire"
    L["PATH_CALCULATION_ERROR"] = "Erreur de calcul d'itinéraire"
    L["DESTINATION_NOT_REACHABLE"] = "Destination inaccessible avec les téléportations actuelles"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "Mode debug activé"
    L["DEBUG_MODE_DISABLED"] = "Mode debug désactivé"
    L["FOUND_TELEPORTS"] = "%d méthodes de téléportation trouvées"
    L["UI_INITIALIZED"] = "Interface initialisée"
    L["TELEPORT_PANEL_INITIALIZED"] = "Panneau de téléportation initialisé"
    L["SECURE_BUTTONS_INITIALIZED"] = "Boutons sécurisés initialisés avec %d boutons"
    L["POOL_EXHAUSTED"] = "Pool de boutons sécurisés épuisé (%d boutons utilisés)"

    -- Summary
    L["SHOWING_TELEPORTS"] = "%d téléportations affichées | %d possédées | %d prêtes"
    L["ESTIMATED_TRAVEL_TIME"] = "%s temps de trajet estimé"
    L["SOURCE"] = "Source"
    L["SOURCE_MAP_PIN"] = "Repère sur la carte"
    L["SOURCE_MAP_CLICK"] = "Clic sur la carte"
    L["SOURCE_QUEST"] = "Objectif de quête"
    L["NO_ROUTE_HINT"] = "Essayez une autre destination ou analysez les téléportations (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "Cible :"
    L["WAYPOINT_AUTO"] = "Auto"
    L["WAYPOINT_MAP_PIN"] = "Repère carte"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "Quête"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "Choisir le point de passage pour la navigation"
    L["NO_WAYPOINTS_AVAILABLE"] = "Aucun point de passage disponible"

    -- Column Headers
    L["NAME"] = "Nom"
    L["DESTINATION_HEADER"] = "Destination"
    L["STATUS"] = "Statut"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "Recalculer l'itinéraire vers votre point de passage"
    L["TOOLTIP_DEBUG"] = "Copier les informations de debug dans le presse-papiers"
    L["TOOLTIP_ZONE"] = "Copier les informations de zone dans le presse-papiers"
    L["TOOLTIP_TELEPORTS"] = "Ouvrir le panneau d'inventaire de téléportation"
    L["TOOLTIP_NAV"] = "Définir un point de navigation vers cette destination"
    L["TOOLTIP_USE"] = "Utiliser cette téléportation"

    -- Action Types
    L["ACTION_TELEPORT"] = "Téléportation"
    L["ACTION_WALK"] = "Marcher"
    L["ACTION_FLY"] = "Voler"
    L["ACTION_PORTAL"] = "Portail"
    L["ACTION_HEARTHSTONE"] = "Pierre de foyer"
    L["ACTION_USE_TELEPORT"] = "Utiliser %s pour se téléporter à %s"
    L["ACTION_USE"] = "Utiliser %s"
    L["ACTION_BOAT"] = "Bateau"
    L["ACTION_ZEPPELIN"] = "Zeppelin"
    L["ACTION_TRAM"] = "Tram"
    L["ACTION_TRAVEL"] = "Voyager"
    L["ACTION_TRAVEL_TO"] = "Voyager vers %s"
    L["ACTION_TELEPORT_TO"] = "Téléportation vers %s"
    L["ACTION_PORTAL_TO"] = "Portail vers %s"
    L["ACTION_BOAT_TO"] = "Bateau vers %s"
    L["ACTION_ZEPPELIN_TO"] = "Zeppelin vers %s"
    L["ACTION_TRAM_TO"] = "Tram vers %s"
    L["ACTION_FLY_TO"] = "Vol vers %s"
    L["COOLDOWN_SHORT"] = "RA"

    -- Step Descriptions
    L["STEP_GO_TO"] = "Aller à %s"
    L["STEP_GO_TO_IN_ZONE"] = "Aller à %s dans %s"
    L["STEP_TAKE_PORTAL"] = "Prendre le portail vers %s"
    L["STEP_TAKE_BOAT"] = "Prendre le bateau vers %s"
    L["STEP_TAKE_ZEPPELIN"] = "Prendre le zeppelin vers %s"
    L["STEP_TAKE_TRAM"] = "Prendre le Tram des profondeurs vers %s"
    L["STEP_TELEPORT_TO"] = "Se téléporter à %s"

    -- Route Progress
    L["STEP_COMPLETED"] = "terminé"
    L["STEP_CURRENT"] = "en cours"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "Point de passage auto : "
    L["AUTO_WAYPOINT_ON"] = "ACTIVÉ (définira un point TomTom/natif pour la première étape)"
    L["AUTO_WAYPOINT_OFF"] = "DÉSACTIVÉ (navigation intégrée de WoW utilisée)"
    L["SETTINGS_GENERAL"] = "Général"
    L["SETTINGS_NAVIGATION"] = "Navigation"
    L["SETTINGS_SHOW_MINIMAP"] = "Afficher le bouton Minicarte"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "Afficher ou masquer le bouton de la minicarte"
    L["SETTINGS_AUTO_WAYPOINT"] = "Point de passage auto pour la première étape"
    L["SETTINGS_CONSIDER_CD"] = "Prendre en compte les temps de recharge"
    L["SETTINGS_CONSIDER_CD_TT"] = "Intégrer les temps de recharge des téléportations dans le calcul d'itinéraire"
    L["SETTINGS_AUTO_DEST"] = "Afficher l'itinéraire auto lors du suivi de quête"
    L["SETTINGS_AUTO_DEST_TT"] = "Ouvrir la fenêtre d'itinéraire quand une quête suivie mène dans une autre zone. Une fenêtre déjà ouverte est mise à jour pour chaque destination."
    L["SETTINGS_ROUTING"] = "Itinéraire"
    L["SETTINGS_MAX_COOLDOWN"] = "Temps de recharge max (heures)"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "Exclure les téléportations avec un temps de recharge supérieur"
    L["SETTINGS_LOADING_TIME"] = "Temps d'écran de chargement (secondes)"
    L["SETTINGS_LOADING_TIME_TT"] = "Ajoute ces secondes à chaque téléportation/portail dans le calcul d'itinéraire pour les écrans de chargement. Des valeurs plus élevées favorisent la marche. Réglez à 0 pour ignorer."
    L["SETTINGS_APPEARANCE"] = "Apparence"
    L["SETTINGS_WINDOW_SCALE"] = "Échelle de la fenêtre"
    L["SETTINGS_WINDOW_SCALE_TT"] = "Échelle des fenêtres d'itinéraire et de téléportation (75%-150%)"
    L["SETTINGS_DESCRIPTION"] = "Atteignez n'importe quelle destination le plus facilement et rapidement possible."
    L["SETTINGS_FEATURES"] = "Fonctionnalités"
    L["SETTINGS_FEAT_ROUTING"] = "Itinéraire optimal"
    L["SETTINGS_FEAT_TELEPORTS"] = "Explorateur de téléportations"
    L["SETTINGS_FEAT_MAPBUTTON"] = "Bouton carte du monde"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "Boutons du suivi de quêtes"
    L["SETTINGS_FEAT_COLLAPSING"] = "Regroupement d'itinéraire"
    L["SETTINGS_FEAT_AUTODEST"] = "Destination automatique"
    L["SETTINGS_FEAT_POIROUTING"] = "Itinéraire par clic sur la carte"
    L["SETTINGS_FEAT_DESTGROUP"] = "Regroupement par destination"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "Clic gauche : Afficher/masquer la fenêtre d'itinéraire"
    L["TOOLTIP_MINIMAP_RIGHT"] = "Clic droit : Inventaire de téléportation"
    L["TOOLTIP_MINIMAP_DRAG"] = "Glisser : Déplacer le bouton"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "Clic molette : Téléportations rapides"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "Téléportations rapides"
    L["MINI_PANEL_NO_TELEPORTS"] = "Aucune téléportation disponible"
    L["MINI_PANEL_SUMMON_MOUNT"] = "Invoquer la monture"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "Favori aléatoire"
    L["MINI_PANEL_VIEW_TILES"] = "Tuiles"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "Une carte par téléportation : la carte du continent avec une croix rouge à l'arrivée."
    L["MINI_PANEL_VIEW_TABLE"] = "Table des cartes"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "Tous les continents sur une table, chaque téléportation épinglée à son arrivée."
    L["MINI_PANEL_VIEW_JOURNAL"] = "Carnet de voyage"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "Une liste sur parchemin avec une petite carte pour chaque téléportation."
    L["MINI_PANEL_NO_FIXED_PLACE"] = "Sans lieu fixe"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "Donjons & Raids"
    L["DUNGEON_PICKER_SEARCH"] = "Rechercher..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "Aucune instance correspondante"
    L["DUNGEON_ROUTE_TO"] = "Itinéraire vers l'entrée"
    L["DUNGEON_ROUTE_TO_TT"] = "Calculer l'itinéraire le plus rapide vers l'entrée de ce donjon"
    L["DUNGEON_TAG"] = "Donjon"
    L["DUNGEON_RAID_TAG"] = "Raid"
    L["DUNGEON_ENTRANCE"] = "Entrée de %s"
    L["EJ_ROUTE_BUTTON_TT"] = "Itinéraire vers l'entrée de cette instance"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "Rechercher destinations..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "Point de passage actif"
    L["DEST_SEARCH_CITIES"] = "Villes"
    L["DEST_SEARCH_DUNGEONS"] = "Donjons & Raids"
    L["DEST_SEARCH_NO_RESULTS"] = "Aucune destination correspondante"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "Cliquer pour calculer l'itineraire"

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "Hotel des ventes"
    L["SERVICE_BANK"] = "Banque"
    L["SERVICE_VOID_STORAGE"] = "Coffre du Vide"
    L["SERVICE_CRAFTING_TABLE"] = "Table d'artisanat"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "Hôtel des ventes le plus proche"
    L["SERVICE_NEAREST_BANK"] = "Banque la plus proche"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "Stockage du Vide le plus proche"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "Table d'artisanat la plus proche"
    L["DEST_SEARCH_SERVICES"] = "Services"
    L["DEST_SEARCH_QUESTS"] = "Quêtes suivies"

    -- Errors / Hints
    L["UNKNOWN"] = "Inconnu"
    L["UNKNOWN_VENDOR"] = "Vendeur inconnu"
    L["QUEST_FALLBACK"] = "Quête n°%d"
    L["TELEPORT_FALLBACK"] = "Téléport"
    L["NO_LIMIT"] = "Sans limite"
    L["WAYPOINT_DETECTION_FAILED"] = "Échec de la détection du point de passage"
    L["TOOLTIP_RESCAN"] = "Réanalyser l'inventaire pour les objets de téléportation"
    L["HOW_TO_OBTAIN"] = "Comment l'obtenir :"
    L["HINT_CHECK_TOY_VENDORS"] = "Vérifiez les vendeurs de jouets, les butins ou les hauts faits"
    L["HINT_REQUIRES_ENGINEERING"] = "Nécessite la profession Ingénierie"
    L["HINT_CHECK_WOWHEAD"] = "Consultez Wowhead pour les détails d'obtention"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "Lieu de liaison"
    L["DEST_GARRISON"] = "Fief"
    L["DEST_GARRISON_SHIPYARD"] = "Chantier naval du fief"
    L["DEST_CAMP_LOCATION"] = "Emplacement du camp"
    L["DEST_RANDOM"] = "Lieu aléatoire"
    L["DEST_ILLIDARI_CAMP"] = "Camp illidari"
    L["DEST_RANDOM_NORTHREND"] = "Lieu aléatoire en Norfendre"
    L["DEST_RANDOM_PANDARIA"] = "Lieu aléatoire en Pandarie"
    L["DEST_RANDOM_DRAENOR"] = "Lieu aléatoire en Draenor"
    L["DEST_RANDOM_ARGUS"] = "Lieu aléatoire sur Argus"
    L["DEST_RANDOM_KUL_TIRAS"] = "Lieu aléatoire à Kul Tiras"
    L["DEST_RANDOM_ZANDALAR"] = "Lieu aléatoire à Zandalar"
    L["DEST_RANDOM_SHADOWLANDS"] = "Lieu aléatoire dans les Ombreterre"
    L["DEST_RANDOM_DRAGON_ISLES"] = "Lieu aléatoire aux Îles des Dragons"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "Lieu aléatoire à Khaz Algar"
    L["DEST_HOMESTEAD"] = "Propriété"
    L["DEST_RANDOM_WORLDWIDE"] = "Lieu aléatoire mondial"
    L["DEST_RANDOM_NATURAL"] = "Lieu naturel aléatoire"
    L["DEST_RANDOM_BROKEN_ISLES"] = "Ligne tellurique aléatoire des Îles Brisées"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "Récompense de quête de l'introduction de Legion"
    L["ACQ_WOD_INTRO"] = "Récompense de quête de l'introduction de Warlords of Draenor"
    L["ACQ_KYRIAN"] = "Fonctionnalité du pacte kyrien"
    L["ACQ_VENTHYR"] = "Fonctionnalité du pacte venthyr"
    L["ACQ_NIGHT_FAE"] = "Fonctionnalité du pacte faë nocturne"
    L["ACQ_NECROLORD"] = "Fonctionnalité du pacte nécro-seigneur"
    L["ACQ_ARGENT_TOURNAMENT"] = "Exalté auprès de la Croisade d'argent + Champion au Tournoi d'argent"
    L["ACQ_HELLSCREAMS_REACH"] = "Exalté auprès du Poing de Hurlenfer (quêtes journalières de Tol Barad)"
    L["ACQ_BARADINS_WARDENS"] = "Exalté auprès des Gardiens de Baradin (quêtes journalières de Tol Barad)"
    L["ACQ_KARAZHAN_OPERA"] = "Butin du Grand méchant loup (Opéra) à Karazhan"
    L["ACQ_ICC_LK25"] = "Butin du Roi-liche héroïque 25 à la Citadelle de la Couronne de glace"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "Impossible à obtenir actuellement"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "Indisponible"
    L["ACQUISITION_REPUTATION_MIN"] = "%s : réputation d'au moins %g"
    L["ACQUISITION_REPUTATION_MAX"] = "%s : réputation inférieure à %g"
    L["ACQUISITION_RENOWN_MIN"] = "%s : renom %g requis"
    L["ACQUISITION_FACTION_FALLBACK"] = "Faction %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "Selon ALL THE THINGS, les sources répertoriées ne permettent plus d'obtenir cette téléportation. Les téléportations déjà apprises restent utilisables."
    L["REQ_REPUTATION"] = "Réputation"
    L["REQ_QUEST"] = "Quête"
    L["REQ_ACHIEVEMENT"] = "Haut fait"
    L["REQ_COMPLETE"] = "Terminé"
    L["REQ_IN_PROGRESS"] = "En cours"
    L["REQ_NOT_STARTED"] = "Non commencé"
    L["REQ_CURRENT"] = "Actuel"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "Grouper par destination"
    L["GROUP_BY_DEST_TT"] = "Grouper les téléportations par zone de destination"
    L["TELEPORTS_COUNT"] = "%d téléportations"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "Collection de jouets (tout le compte)"
    L["LOC_IN_BAGS"] = "Dans les sacs (Sac %d, Emplacement %d)"
    L["LOC_IN_BANK_MAIN"] = "En banque (Principal)"
    L["LOC_IN_BANK_BAG"] = "En banque (Sac %d)"
    L["LOC_BANK_OR_BAGS"] = "Emplacement : Banque ou sacs (visitez la banque pour vérifier)"
    L["LOC_VENDOR"] = "Vendeur :"
    L["LOC_LOCATION"] = "Emplacement :"

    -- Availability filter
    L["AVAIL_ALL"] = "Tout afficher"
    L["AVAIL_USABLE"] = "Utilisable"
    L["AVAIL_OBTAINABLE"] = "Obtenable"
    L["AVAIL_FILTER_TT"] = "Changer le filtre : Tout / Utilisable (prêt, possédé) / Obtenable (possédé + obtenable, exclut faction/classe)"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - Fenêtre de route | /qrteleports - Inventaire | /qrtest graph - Lancer les tests"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "Utiliser les boutons icônes"
    L["SETTINGS_ICON_BUTTONS_TT"] = "Remplacer les libellés texte par des icônes pour une interface plus compacte"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "Trace de diagnostic (pour rapports de bogue)"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "Enregistre en détail les ouvertures de fenêtre, changements de point de passage, événements de quête et de voyage dans les SavedVariables. Écrit lors d'un /reload ou de la déconnexion ; export avec scripts/export_trace.py. Désactivé par défaut."
    L["SETTINGS_ZONE_SURVEY"] = "Relevé des zones (enregistrer les changements de zone)"
    L["SETTINGS_ZONE_SURVEY_TT"] = "À chaque changement de zone, enregistre la carte d'arrivée et d'où vous veniez (à pied, en vol ou par un écran de chargement). Stocké uniquement en local dans vos SavedVariables ; rien n'est envoyé. Désactivé par défaut."
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute : le relevé des zones est désormais désactivé par défaut. Pour l'activer, cochez-le dans Options > AddOns > QuickRoute ou tapez /qrsurvey on. Les données déjà enregistrées sont conservées."
    L["SETTINGS_DATA_COLLECTION"] = "Observations de voyage (en local)"
    L["SETTINGS_DATA_COLLECTION_TT"] = "Enregistre les arrivées de téléportation, les téléportations inconnues, les itinéraires sans résultat, les durées d'étape, les étapes refusées et les temps de calcul. Le relevé des zones a son propre réglage. Les données restent dans le fichier SavedVariables de cet ordinateur et ne sont jamais envoyées. /qrdata affiche les nombres. Désactivé par défaut."
    L["DATA_COLLECTION_ON"] = "Observations de voyage activées. Les données restent dans le fichier SavedVariables de cet ordinateur et ne sont jamais envoyées."
    L["DATA_COLLECTION_OFF"] = "Observations de voyage désactivées."
    L["DATA_COLLECTION_CLEARED"] = "Observations de voyage effacées."
    L["DATA_COLLECTION_COUNTS"] = "Arrivées de téléportation %d, téléportations inconnues %d, itinéraires sans résultat %d, durées d'étape %d, étapes refusées %d, temps de calcul %d, monnaies sans marchand connu %d, utilisations de téléportation refusées %d. /qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "observations de voyage"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "Observations de voyage : %d nouvelles entrées"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute : sauvegarder les données"
    L["SAVE_REMINDER_ACTIVE"] = "Actif : %s"
    L["SAVE_REMINDER_TRACE_NAME"] = "trace de diagnostic"
    L["SAVE_REMINDER_SURVEY_NAME"] = "relevé des zones"
    L["SAVE_REMINDER_WHY"] = "WoW n'écrit les données d'addon qu'au /reload ou à la déconnexion. Un plantage ou une coupure perd tout ce qui a été enregistré depuis."
    L["SAVE_REMINDER_UNSAVED"] = "Non sauvegardé : %d entrées"
    L["SAVE_REMINDER_TRACE_FILL"] = "Tampon de trace depuis la sauvegarde : %d %%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d sur %d entrées, %d sur %d Ko"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "À 100 %, des entrées non sauvegardées se perdent."
    L["SAVE_REMINDER_SURVEY_NEW"] = "Relevé des zones : %d nouveaux passages"
    L["SAVE_REMINDER_RELOAD"] = "Recharger"
    L["SAVE_REMINDER_CLOSE"] = "Fermer"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute : impossible de recharger en combat. Rechargez après le combat."
    L["SETTINGS_SAVE_REMINDER"] = "Rappeler de sauvegarder les données"
    L["SETTINGS_SAVE_REMINDER_TT"] = "Tant que la trace de diagnostic, le relevé des zones ou les observations de voyage enregistrent, propose de temps en temps un rechargement pour écrire les données sur le disque. Jamais en combat, en vol, pendant un écran de chargement ou en instance."
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "Rappel de sauvegarde toutes les (minutes)"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "Minutes entre deux rappels"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "Le rappel se ferme après (secondes)"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "Le rappel se ferme seul après ce nombre de secondes sans interaction"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "Clic gauche : Utiliser le téléport"
    L["MAP_BTN_RIGHT_CLICK"] = "Clic droit : Afficher l'itinéraire"
    L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+Clic droit sur la carte : Itinéraire vers ce lieu"
    L["QUEST_TRACK_HINT"] = "Shift+Clic sur quête : Itinéraire vers l'objectif"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "Aucun téléport pour cette zone"
    L["SIDEBAR_COLLAPSE_TT"] = "Cliquer pour réduire/développer"

    -- Main frame tabs
    L["TAB_ROUTE"] = "Itinéraire"
    L["TAB_TELEPORTS"] = "Téléports"
    L["FILTER_OPTIONS"] = "Options de filtre"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "Capture d'écran enregistrée dans le dossier Screenshots"
    L["SCREENSHOT_COMBAT"] = "Impossible de capturer en combat"
    L["SCREENSHOT_CYCLING"] = "Parcours des panneaux pour captures d'écran..."
    L["SCREENSHOT_DONE"] = "Toutes les captures d'écran effectuées !"
end

-------------------------------------------------------------------------------
-- Spanish translations (esES / esMX)
-------------------------------------------------------------------------------
local esLocale = GetLocale()
if esLocale == "esES" or esLocale == "esMX" then
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s cargado"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute ERROR:|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute AVISO|r: "
    L["ADDON_FIRST_RUN"] = "Escribe |cFFFFFF00/qr|r para abrir o |cFFFFFF00/qrhelp|r para comandos."
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
    L["MINIMAP_SHOWN"] = "Botón del minimapa visible"
    L["MINIMAP_HIDDEN"] = "Botón del minimapa oculto"
    L["PRIORITY_SET_TO"] = "Prioridad del waypoint establecida en '%s'"
    L["PRIORITY_USAGE"] = "Uso: /qr priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "Prioridad actual"

    -- UI Elements
    L["DESTINATION"] = "Destino:"
    L["NO_WAYPOINT"] = "Sin punto de referencia"
    L["REFRESH"] = "Actualizar"
    L["COPY_DEBUG"] = "Copiar Debug"
    L["ZONE_INFO"] = "Info de Zona"
    L["INVENTORY"] = "Inventario"
    L["NAV"] = "Nav"
    L["USE"] = "Usar"
    L["CLOSE"] = "Cerrar"
    L["FILTER"] = "Filtro:"
    L["ALL"] = "Todo"
    L["ITEMS"] = "Objetos"
    L["TOYS"] = "Juguetes"
    L["SPELLS"] = "Hechizos"

    -- Status Labels
    L["STATUS_READY"] = "LISTO"
    L["STATUS_ON_CD"] = "EN RE"
    L["STATUS_OWNED"] = "POSEÍDO"
    L["STATUS_MISSING"] = "FALTA"
    L["STATUS_NA"] = "N/D"

    -- Panels
    L["TELEPORT_INVENTORY"] = "Inventario de teletransporte"
    L["COPY_DEBUG_TITLE"] = "Copiar info de debug (Ctrl+C)"

    -- Status Messages
    L["CALCULATING"] = "Calculando..."
    L["SCANNING"] = "Escaneando..."
    L["IN_COMBAT"] = "En combate"
    L["CANNOT_USE_IN_COMBAT"] = "No se puede usar en combate"
    L["WAYPOINT_SET"] = "Punto de referencia establecido para %s"
    L["NO_PATH_FOUND"] = "No se encontró ruta"
    L["NO_DESTINATION"] = "Sin destino para este paso"
    L["CANNOT_FIND_LOCATION"] = "No se puede encontrar la ubicación de %s"
    L["SET_WAYPOINT_HINT"] = "Establece un punto de referencia para calcular la ruta"
    L["PATH_CALCULATION_ERROR"] = "Error al calcular la ruta"
    L["DESTINATION_NOT_REACHABLE"] = "Destino inalcanzable con los teletransportes actuales"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "Modo debug activado"
    L["DEBUG_MODE_DISABLED"] = "Modo debug desactivado"
    L["FOUND_TELEPORTS"] = "%d métodos de teletransporte encontrados"
    L["UI_INITIALIZED"] = "Interfaz inicializada"
    L["TELEPORT_PANEL_INITIALIZED"] = "Panel de teletransporte inicializado"
    L["SECURE_BUTTONS_INITIALIZED"] = "Botones seguros inicializados con %d botones"
    L["POOL_EXHAUSTED"] = "Pool de botones seguros agotado (%d botones en uso)"

    -- Summary
    L["SHOWING_TELEPORTS"] = "Mostrando %d teletransportes | %d poseídos | %d listos"
    L["ESTIMATED_TRAVEL_TIME"] = "%s tiempo de viaje estimado"
    L["SOURCE"] = "Fuente"
    L["SOURCE_MAP_PIN"] = "Marcador del mapa"
    L["SOURCE_MAP_CLICK"] = "Clic en el mapa"
    L["SOURCE_QUEST"] = "Objetivo de misión"
    L["NO_ROUTE_HINT"] = "Prueba otro destino o escanea teletransportes (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "Objetivo:"
    L["WAYPOINT_AUTO"] = "Auto"
    L["WAYPOINT_MAP_PIN"] = "Marcador"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "Misión"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "Seleccionar punto de referencia para la navegación"
    L["NO_WAYPOINTS_AVAILABLE"] = "No hay puntos de referencia disponibles"

    -- Column Headers
    L["NAME"] = "Nombre"
    L["DESTINATION_HEADER"] = "Destino"
    L["STATUS"] = "Estado"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "Recalcular la ruta hacia tu punto de referencia"
    L["TOOLTIP_DEBUG"] = "Copiar información de debug al portapapeles"
    L["TOOLTIP_ZONE"] = "Copiar información de zona al portapapeles"
    L["TOOLTIP_TELEPORTS"] = "Abrir panel de inventario de teletransporte"
    L["TOOLTIP_NAV"] = "Establecer punto de navegación a este destino"
    L["TOOLTIP_USE"] = "Usar este teletransporte"

    -- Action Types
    L["ACTION_TELEPORT"] = "Teletransporte"
    L["ACTION_WALK"] = "Caminar"
    L["ACTION_FLY"] = "Volar"
    L["ACTION_PORTAL"] = "Portal"
    L["ACTION_HEARTHSTONE"] = "Piedra de hogar"
    L["ACTION_USE_TELEPORT"] = "Usar %s para teletransportarse a %s"
    L["ACTION_USE"] = "Usar %s"
    L["ACTION_BOAT"] = "Barco"
    L["ACTION_ZEPPELIN"] = "Zepelín"
    L["ACTION_TRAM"] = "Tranvía"
    L["ACTION_TRAVEL"] = "Viajar"
    L["ACTION_TELEPORT_TO"] = "Teletransporte a %s"
    L["ACTION_PORTAL_TO"] = "Portal a %s"
    L["ACTION_TRAVEL_TO"] = "Viajar a %s"
    L["ACTION_BOAT_TO"] = "Barco a %s"
    L["ACTION_ZEPPELIN_TO"] = "Zepelín a %s"
    L["ACTION_TRAM_TO"] = "Tranvía a %s"
    L["ACTION_FLY_TO"] = "Volar a %s"
    L["COOLDOWN_SHORT"] = "RE"

    -- Step Descriptions
    L["STEP_GO_TO"] = "Ir a %s"
    L["STEP_GO_TO_IN_ZONE"] = "Ir a %s en %s"
    L["STEP_TAKE_PORTAL"] = "Tomar portal a %s"
    L["STEP_TAKE_BOAT"] = "Tomar barco a %s"
    L["STEP_TAKE_ZEPPELIN"] = "Tomar zepelín a %s"
    L["STEP_TAKE_TRAM"] = "Tomar Tranvía Subterráneo a %s"
    L["STEP_TELEPORT_TO"] = "Teletransportarse a %s"

    -- Route Progress
    L["STEP_COMPLETED"] = "completado"
    L["STEP_CURRENT"] = "actual"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "Punto de referencia auto: "
    L["AUTO_WAYPOINT_ON"] = "ACTIVADO (establecerá punto TomTom/nativo para el primer paso)"
    L["AUTO_WAYPOINT_OFF"] = "DESACTIVADO (se usa la navegación integrada de WoW)"
    L["SETTINGS_GENERAL"] = "General"
    L["SETTINGS_NAVIGATION"] = "Navegación"
    L["SETTINGS_SHOW_MINIMAP"] = "Mostrar botón del minimapa"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "Mostrar u ocultar el botón del minimapa"
    L["SETTINGS_AUTO_WAYPOINT"] = "Establecer punto de referencia auto para el primer paso"
    L["SETTINGS_CONSIDER_CD"] = "Considerar tiempos de reutilización en la ruta"
    L["SETTINGS_CONSIDER_CD_TT"] = "Incluir tiempos de reutilización de teletransporte en el cálculo de ruta"
    L["SETTINGS_AUTO_DEST"] = "Mostrar ruta auto al seguir misiones"
    L["SETTINGS_AUTO_DEST_TT"] = "Abrir la ventana de ruta cuando una misión seguida lleva a otra zona. Una ventana ya abierta se actualiza con cada destino."
    L["SETTINGS_ROUTING"] = "Cálculo de ruta"
    L["SETTINGS_MAX_COOLDOWN"] = "Tiempo de reutilización máx. (horas)"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "Excluir teletransportes con tiempo de reutilización mayor"
    L["SETTINGS_LOADING_TIME"] = "Tiempo de pantalla de carga (segundos)"
    L["SETTINGS_LOADING_TIME_TT"] = "Añade estos segundos a cada teletransporte/portal en el cálculo de ruta para pantallas de carga. Valores más altos prefieren caminar. Pon 0 para ignorar."
    L["SETTINGS_APPEARANCE"] = "Apariencia"
    L["SETTINGS_WINDOW_SCALE"] = "Escala de ventana"
    L["SETTINGS_WINDOW_SCALE_TT"] = "Escala de las ventanas de ruta y teletransporte (75%-150%)"
    L["SETTINGS_DESCRIPTION"] = "Llega a cualquier destino de la forma más fácil y rápida posible."
    L["SETTINGS_FEATURES"] = "Características"
    L["SETTINGS_FEAT_ROUTING"] = "Ruta óptima"
    L["SETTINGS_FEAT_TELEPORTS"] = "Explorador de teletransportes"
    L["SETTINGS_FEAT_MAPBUTTON"] = "Botón del mapa del mundo"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "Botones del rastreador de misiones"
    L["SETTINGS_FEAT_COLLAPSING"] = "Compactación de ruta"
    L["SETTINGS_FEAT_AUTODEST"] = "Destino automático"
    L["SETTINGS_FEAT_POIROUTING"] = "Ruta por clic en el mapa"
    L["SETTINGS_FEAT_DESTGROUP"] = "Agrupación por destino"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "Clic izquierdo: Mostrar/ocultar ventana de ruta"
    L["TOOLTIP_MINIMAP_RIGHT"] = "Clic derecho: Inventario de teletransporte"
    L["TOOLTIP_MINIMAP_DRAG"] = "Arrastrar: Mover botón"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "Clic central: Teletransportes rápidos"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "Teletransportes rápidos"
    L["MINI_PANEL_NO_TELEPORTS"] = "No hay teletransportes disponibles"
    L["MINI_PANEL_SUMMON_MOUNT"] = "Invocar montura"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "Favorito aleatorio"
    L["MINI_PANEL_VIEW_TILES"] = "Mosaico"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "Una tarjeta por teletransporte: el mapa del continente con una cruz roja en el destino."
    L["MINI_PANEL_VIEW_TABLE"] = "Mesa de mapas"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "Todos los continentes en una mesa, cada teletransporte clavado en su destino."
    L["MINI_PANEL_VIEW_JOURNAL"] = "Diario de viaje"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "Una lista en pergamino con un pequeño mapa para cada teletransporte."
    L["MINI_PANEL_NO_FIXED_PLACE"] = "Sin lugar fijo"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "Mazmorras y bandas"
    L["DUNGEON_PICKER_SEARCH"] = "Buscar..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "No se encontraron instancias"
    L["DUNGEON_ROUTE_TO"] = "Ruta a la entrada"
    L["DUNGEON_ROUTE_TO_TT"] = "Calcular la ruta más rápida a la entrada de esta mazmorra"
    L["DUNGEON_TAG"] = "Mazmorra"
    L["DUNGEON_RAID_TAG"] = "Banda"
    L["DUNGEON_ENTRANCE"] = "Entrada de %s"
    L["EJ_ROUTE_BUTTON_TT"] = "Ruta a la entrada de esta instancia"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "Buscar destinos..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "Punto de ruta activo"
    L["DEST_SEARCH_CITIES"] = "Ciudades"
    L["DEST_SEARCH_DUNGEONS"] = "Mazmorras y bandas"
    L["DEST_SEARCH_NO_RESULTS"] = "No se encontraron destinos"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "Clic para calcular la ruta"

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "Casa de subastas"
    L["SERVICE_BANK"] = "Banco"
    L["SERVICE_VOID_STORAGE"] = "Depósito del Vacío"
    L["SERVICE_CRAFTING_TABLE"] = "Mesa de artesanía"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "Casa de subastas más cercana"
    L["SERVICE_NEAREST_BANK"] = "Banco más cercano"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "Depósito del Vacío más cercano"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "Mesa de artesanía más cercana"
    L["DEST_SEARCH_SERVICES"] = "Servicios"
    L["DEST_SEARCH_QUESTS"] = "Misiones rastreadas"

    -- Errors / Hints
    L["UNKNOWN"] = "Desconocido"
    L["UNKNOWN_VENDOR"] = "Vendedor desconocido"
    L["QUEST_FALLBACK"] = "Misión n.º %d"
    L["TELEPORT_FALLBACK"] = "Teletransporte"
    L["NO_LIMIT"] = "Sin límite"
    L["WAYPOINT_DETECTION_FAILED"] = "Detección de punto de referencia fallida"
    L["TOOLTIP_RESCAN"] = "Reescanear inventario en busca de objetos de teletransporte"
    L["HOW_TO_OBTAIN"] = "Cómo obtenerlo:"
    L["HINT_CHECK_TOY_VENDORS"] = "Revisa vendedores de juguetes, botines o logros"
    L["HINT_REQUIRES_ENGINEERING"] = "Requiere la profesión Ingeniería"
    L["HINT_CHECK_WOWHEAD"] = "Consulta Wowhead para detalles de obtención"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "Ubicación vinculada"
    L["DEST_GARRISON"] = "Bastión"
    L["DEST_GARRISON_SHIPYARD"] = "Astillero del bastión"
    L["DEST_CAMP_LOCATION"] = "Ubicación del campamento"
    L["DEST_RANDOM"] = "Ubicación aleatoria"
    L["DEST_ILLIDARI_CAMP"] = "Campamento illidari"
    L["DEST_RANDOM_NORTHREND"] = "Ubicación aleatoria en Rasganorte"
    L["DEST_RANDOM_PANDARIA"] = "Ubicación aleatoria en Pandaria"
    L["DEST_RANDOM_DRAENOR"] = "Ubicación aleatoria en Draenor"
    L["DEST_RANDOM_ARGUS"] = "Ubicación aleatoria en Argus"
    L["DEST_RANDOM_KUL_TIRAS"] = "Ubicación aleatoria en Kul Tiras"
    L["DEST_RANDOM_ZANDALAR"] = "Ubicación aleatoria en Zandalar"
    L["DEST_RANDOM_SHADOWLANDS"] = "Ubicación aleatoria en Tierras Sombrías"
    L["DEST_RANDOM_DRAGON_ISLES"] = "Ubicación aleatoria en las Islas Dragón"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "Ubicación aleatoria en Khaz Algar"
    L["DEST_HOMESTEAD"] = "Hogar"
    L["DEST_RANDOM_WORLDWIDE"] = "Ubicación aleatoria mundial"
    L["DEST_RANDOM_NATURAL"] = "Ubicación natural aleatoria"
    L["DEST_RANDOM_BROKEN_ISLES"] = "Línea Ley aleatoria de las Islas Abruptas"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "Recompensa de misión de la introducción de Legion"
    L["ACQ_WOD_INTRO"] = "Recompensa de misión de la introducción de Warlords of Draenor"
    L["ACQ_KYRIAN"] = "Característica del pacto kyrian"
    L["ACQ_VENTHYR"] = "Característica del pacto venthyr"
    L["ACQ_NIGHT_FAE"] = "Característica del pacto sílfide nocturna"
    L["ACQ_NECROLORD"] = "Característica del pacto necroseñor"
    L["ACQ_ARGENT_TOURNAMENT"] = "Exaltado con la Cruzada Argenta + Campeón en el Torneo Argenta"
    L["ACQ_HELLSCREAMS_REACH"] = "Exaltado con el Dominio de Grito Infernal (diarias de Tol Barad)"
    L["ACQ_BARADINS_WARDENS"] = "Exaltado con los Custodios de Baradin (diarias de Tol Barad)"
    L["ACQ_KARAZHAN_OPERA"] = "Botín del Gran Lobo Malvado (Ópera) en Karazhan"
    L["ACQ_ICC_LK25"] = "Botín del Rey Exánime heroico 25 en Ciudadela de la Corona de Hielo"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "Actualmente no se puede obtener"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "No obtenible"
    L["ACQUISITION_REPUTATION_MIN"] = "%s: al menos %g de reputación"
    L["ACQUISITION_REPUTATION_MAX"] = "%s: menos de %g de reputación"
    L["ACQUISITION_RENOWN_MIN"] = "%s: se requiere renombre %g"
    L["ACQUISITION_FACTION_FALLBACK"] = "Facción %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "Según ALL THE THINGS, las fuentes registradas ya no permiten obtener este teletransporte. Los teletransportes ya aprendidos siguen siendo utilizables."
    L["REQ_REPUTATION"] = "Reputación"
    L["REQ_QUEST"] = "Misión"
    L["REQ_ACHIEVEMENT"] = "Logro"
    L["REQ_COMPLETE"] = "Completado"
    L["REQ_IN_PROGRESS"] = "En progreso"
    L["REQ_NOT_STARTED"] = "No iniciado"
    L["REQ_CURRENT"] = "Actual"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "Agrupar por destino"
    L["GROUP_BY_DEST_TT"] = "Agrupar teletransportes por zona de destino"
    L["TELEPORTS_COUNT"] = "%d teletransportes"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "Colección de juguetes (toda la cuenta)"
    L["LOC_IN_BAGS"] = "En bolsas (Bolsa %d, Espacio %d)"
    L["LOC_IN_BANK_MAIN"] = "En banco (Principal)"
    L["LOC_IN_BANK_BAG"] = "En banco (Bolsa %d)"
    L["LOC_BANK_OR_BAGS"] = "Ubicación: Banco o bolsas (visita el banco para verificar)"
    L["LOC_VENDOR"] = "Vendedor:"
    L["LOC_LOCATION"] = "Ubicación:"

    -- Availability filter
    L["AVAIL_ALL"] = "Mostrar todo"
    L["AVAIL_USABLE"] = "Usable ahora"
    L["AVAIL_OBTAINABLE"] = "Obtenible"
    L["AVAIL_FILTER_TT"] = "Cambiar filtro: Todo / Usable ahora (listo, poseído) / Obtenible (poseído + obtenible, excluye facción/clase)"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - Ventana de ruta | /qrteleports - Inventario | /qrtest graph - Ejecutar tests"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "Usar botones de icono"
    L["SETTINGS_ICON_BUTTONS_TT"] = "Reemplazar etiquetas de texto con iconos para una interfaz más compacta"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "Registro de diagnóstico (para informes de errores)"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "Guarda un registro detallado de aperturas de ventana, cambios de punto de ruta y eventos de misión y viaje en las SavedVariables. Se escribe con /reload o al salir; exportar con scripts/export_trace.py. Desactivado por defecto."
    L["SETTINGS_ZONE_SURVEY"] = "Sondeo de zonas (registrar cambios de zona)"
    L["SETTINGS_ZONE_SURVEY_TT"] = "En cada cambio de zona registra el mapa al que llegas y de dónde venías (a pie, en vuelo o tras una pantalla de carga). Solo se guarda localmente en tus SavedVariables; no se envía nada. Desactivado por defecto."
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute: el sondeo de zonas ahora está desactivado por defecto. Para activarlo, márcalo en Opciones > Accesorios > QuickRoute o escribe /qrsurvey on. Lo grabado hasta ahora se conserva."
    L["SETTINGS_DATA_COLLECTION"] = "Observaciones de viaje (solo local)"
    L["SETTINGS_DATA_COLLECTION_TT"] = "Registra llegadas de teletransporte, teletransportes desconocidos, rutas sin resultado, tiempos de etapa, etapas rechazadas y tiempos de cálculo. El sondeo de zonas tiene su propio ajuste. Los datos se quedan en el archivo SavedVariables de este ordenador y nunca se envían. /qrdata muestra los recuentos. Desactivado por defecto."
    L["DATA_COLLECTION_ON"] = "Observaciones de viaje activadas. Los datos se quedan en el archivo SavedVariables de este ordenador y nunca se envían."
    L["DATA_COLLECTION_OFF"] = "Observaciones de viaje desactivadas."
    L["DATA_COLLECTION_CLEARED"] = "Observaciones de viaje borradas."
    L["DATA_COLLECTION_COUNTS"] = "Llegadas de teletransporte %d, teletransportes desconocidos %d, rutas sin resultado %d, tiempos de etapa %d, etapas rechazadas %d, tiempos de cálculo %d, monedas sin vendedor conocido %d, usos de teletransporte rechazados %d. /qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "observaciones de viaje"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "Observaciones de viaje: %d entradas nuevas"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute: guardar datos grabados"
    L["SAVE_REMINDER_ACTIVE"] = "Grabando: %s"
    L["SAVE_REMINDER_TRACE_NAME"] = "registro de diagnóstico"
    L["SAVE_REMINDER_SURVEY_NAME"] = "sondeo de zonas"
    L["SAVE_REMINDER_WHY"] = "WoW solo escribe los datos de los addons en disco con /reload o al salir. Un cierre inesperado o una desconexión pierde todo lo grabado desde entonces."
    L["SAVE_REMINDER_UNSAVED"] = "Sin guardar: %d entradas"
    L["SAVE_REMINDER_TRACE_FILL"] = "Búfer del registro desde el guardado: %d %%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d de %d entradas, %d de %d KB"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "Al 100 %, se pierden entradas sin guardar."
    L["SAVE_REMINDER_SURVEY_NEW"] = "Sondeo de zonas: %d cruces nuevos"
    L["SAVE_REMINDER_RELOAD"] = "Recargar ahora"
    L["SAVE_REMINDER_CLOSE"] = "Cerrar"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute: no se puede recargar en combate. Recarga después del combate."
    L["SETTINGS_SAVE_REMINDER"] = "Recordar guardar los datos grabados"
    L["SETTINGS_SAVE_REMINDER_TT"] = "Mientras el registro de diagnóstico, el sondeo de zonas o las observaciones de viaje graban, ofrece de vez en cuando recargar para que los datos lleguen al disco. Nunca en combate, en vuelo, en una pantalla de carga ni en una instancia."
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "Recordatorio cada (minutos)"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "Minutos entre dos recordatorios"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "El recordatorio se cierra tras (segundos)"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "El recordatorio se cierra solo tras estos segundos sin interacción"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "Clic izquierdo: Usar teletransporte"
    L["MAP_BTN_RIGHT_CLICK"] = "Clic derecho: Mostrar ruta"
    L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+Clic derecho en mapa: Ruta a ubicación"
    L["QUEST_TRACK_HINT"] = "Shift+Clic en misión: Ruta al objetivo"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "No hay teletransportes para esta zona"
    L["SIDEBAR_COLLAPSE_TT"] = "Clic para contraer/expandir"

    -- Main frame tabs
    L["TAB_ROUTE"] = "Ruta"
    L["TAB_TELEPORTS"] = "Teletransportes"
    L["FILTER_OPTIONS"] = "Opciones de filtro"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "Captura guardada en la carpeta Screenshots"
    L["SCREENSHOT_COMBAT"] = "No se pueden tomar capturas en combate"
    L["SCREENSHOT_CYCLING"] = "Recorriendo paneles para capturas..."
    L["SCREENSHOT_DONE"] = "¡Todas las capturas realizadas!"
end

-------------------------------------------------------------------------------
-- Brazilian Portuguese translations (ptBR)
-------------------------------------------------------------------------------
if GetLocale() == "ptBR" then
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s carregado"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute ERRO:|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute AVISO|r: "
    L["ADDON_FIRST_RUN"] = "Digite |cFFFFFF00/qr|r para abrir ou |cFFFFFF00/qrhelp|r para comandos."
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
    L["MINIMAP_SHOWN"] = "Botão do minimapa exibido"
    L["MINIMAP_HIDDEN"] = "Botão do minimapa oculto"
    L["PRIORITY_SET_TO"] = "Prioridade do waypoint definida para '%s'"
    L["PRIORITY_USAGE"] = "Uso: /qr priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "Prioridade atual"

    -- UI Elements
    L["DESTINATION"] = "Destino:"
    L["NO_WAYPOINT"] = "Nenhum ponto de referência definido"
    L["REFRESH"] = "Atualizar"
    L["COPY_DEBUG"] = "Copiar Debug"
    L["ZONE_INFO"] = "Info da Zona"
    L["INVENTORY"] = "Inventário"
    L["NAV"] = "Nav"
    L["USE"] = "Usar"
    L["CLOSE"] = "Fechar"
    L["FILTER"] = "Filtro:"
    L["ALL"] = "Tudo"
    L["ITEMS"] = "Itens"
    L["TOYS"] = "Brinquedos"
    L["SPELLS"] = "Feitiços"

    -- Status Labels
    L["STATUS_READY"] = "PRONTO"
    L["STATUS_ON_CD"] = "EM REC"
    L["STATUS_OWNED"] = "POSSUI"
    L["STATUS_MISSING"] = "FALTA"
    L["STATUS_NA"] = "N/D"

    -- Panels
    L["TELEPORT_INVENTORY"] = "Inventário de teletransporte"
    L["COPY_DEBUG_TITLE"] = "Copiar info de debug (Ctrl+C)"

    -- Status Messages
    L["CALCULATING"] = "Calculando..."
    L["SCANNING"] = "Escaneando..."
    L["IN_COMBAT"] = "Em combate"
    L["CANNOT_USE_IN_COMBAT"] = "Não é possível usar em combate"
    L["WAYPOINT_SET"] = "Ponto de referência definido para %s"
    L["NO_PATH_FOUND"] = "Nenhuma rota encontrada"
    L["NO_DESTINATION"] = "Sem destino para esta etapa"
    L["CANNOT_FIND_LOCATION"] = "Não foi possível encontrar a localização de %s"
    L["SET_WAYPOINT_HINT"] = "Defina um ponto de referência para calcular a rota"
    L["PATH_CALCULATION_ERROR"] = "Erro ao calcular a rota"
    L["DESTINATION_NOT_REACHABLE"] = "Destino inacessível com os teletransportes atuais"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "Modo debug ativado"
    L["DEBUG_MODE_DISABLED"] = "Modo debug desativado"
    L["FOUND_TELEPORTS"] = "%d métodos de teletransporte encontrados"
    L["UI_INITIALIZED"] = "Interface inicializada"
    L["TELEPORT_PANEL_INITIALIZED"] = "Painel de teletransporte inicializado"
    L["SECURE_BUTTONS_INITIALIZED"] = "Botões seguros inicializados com %d botões"
    L["POOL_EXHAUSTED"] = "Pool de botões seguros esgotado (%d botões em uso)"

    -- Summary
    L["SHOWING_TELEPORTS"] = "Mostrando %d teletransportes | %d possuídos | %d prontos"
    L["ESTIMATED_TRAVEL_TIME"] = "%s tempo de viagem estimado"
    L["SOURCE"] = "Fonte"
    L["SOURCE_MAP_PIN"] = "Marcador do mapa"
    L["SOURCE_MAP_CLICK"] = "Clique no mapa"
    L["SOURCE_QUEST"] = "Objetivo de missão"
    L["NO_ROUTE_HINT"] = "Tente outro destino ou escaneie teletransportes (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "Alvo:"
    L["WAYPOINT_AUTO"] = "Auto"
    L["WAYPOINT_MAP_PIN"] = "Marcador"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "Missão"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "Selecionar ponto de referência para navegação"
    L["NO_WAYPOINTS_AVAILABLE"] = "Nenhum ponto de referência disponível"

    -- Column Headers
    L["NAME"] = "Nome"
    L["DESTINATION_HEADER"] = "Destino"
    L["STATUS"] = "Status"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "Recalcular a rota até seu ponto de referência"
    L["TOOLTIP_DEBUG"] = "Copiar informações de debug para a área de transferência"
    L["TOOLTIP_ZONE"] = "Copiar informações de zona para a área de transferência"
    L["TOOLTIP_TELEPORTS"] = "Abrir painel de inventário de teletransporte"
    L["TOOLTIP_NAV"] = "Definir ponto de navegação para este destino"
    L["TOOLTIP_USE"] = "Usar este teletransporte"

    -- Action Types
    L["ACTION_TELEPORT"] = "Teletransporte"
    L["ACTION_WALK"] = "Caminhar"
    L["ACTION_FLY"] = "Voar"
    L["ACTION_PORTAL"] = "Portal"
    L["ACTION_HEARTHSTONE"] = "Pedra de regresso"
    L["ACTION_USE_TELEPORT"] = "Usar %s para se teletransportar para %s"
    L["ACTION_USE"] = "Usar %s"
    L["ACTION_BOAT"] = "Barco"
    L["ACTION_ZEPPELIN"] = "Zepelim"
    L["ACTION_TRAM"] = "Metrô"
    L["ACTION_TRAVEL"] = "Viajar"
    L["ACTION_TELEPORT_TO"] = "Teletransporte para %s"
    L["ACTION_PORTAL_TO"] = "Portal para %s"
    L["ACTION_TRAVEL_TO"] = "Viajar para %s"
    L["ACTION_BOAT_TO"] = "Barco para %s"
    L["ACTION_ZEPPELIN_TO"] = "Zepelim para %s"
    L["ACTION_TRAM_TO"] = "Metrô para %s"
    L["ACTION_FLY_TO"] = "Voar para %s"
    L["COOLDOWN_SHORT"] = "REC"

    -- Step Descriptions
    L["STEP_GO_TO"] = "Ir para %s"
    L["STEP_GO_TO_IN_ZONE"] = "Ir para %s em %s"
    L["STEP_TAKE_PORTAL"] = "Pegar portal para %s"
    L["STEP_TAKE_BOAT"] = "Pegar barco para %s"
    L["STEP_TAKE_ZEPPELIN"] = "Pegar zepelim para %s"
    L["STEP_TAKE_TRAM"] = "Pegar Metrô Subterrâneo para %s"
    L["STEP_TELEPORT_TO"] = "Teletransportar para %s"

    -- Route Progress
    L["STEP_COMPLETED"] = "concluído"
    L["STEP_CURRENT"] = "atual"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "Ponto de referência auto: "
    L["AUTO_WAYPOINT_ON"] = "LIGADO (definirá ponto TomTom/nativo para a primeira etapa)"
    L["AUTO_WAYPOINT_OFF"] = "DESLIGADO (navegação integrada do WoW usada)"
    L["SETTINGS_GENERAL"] = "Geral"
    L["SETTINGS_NAVIGATION"] = "Navegação"
    L["SETTINGS_SHOW_MINIMAP"] = "Mostrar botão do minimapa"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "Mostrar ou ocultar o botão do minimapa"
    L["SETTINGS_AUTO_WAYPOINT"] = "Definir ponto de referência auto para a primeira etapa"
    L["SETTINGS_CONSIDER_CD"] = "Considerar recarga no cálculo de rota"
    L["SETTINGS_CONSIDER_CD_TT"] = "Incluir tempos de recarga de teletransporte no cálculo de rota"
    L["SETTINGS_AUTO_DEST"] = "Mostrar rota auto ao rastrear missões"
    L["SETTINGS_AUTO_DEST_TT"] = "Abrir a janela de rota quando uma missão rastreada leva a outra zona. Uma janela já aberta é atualizada a cada destino."
    L["SETTINGS_ROUTING"] = "Cálculo de rota"
    L["SETTINGS_MAX_COOLDOWN"] = "Recarga máxima (horas)"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "Excluir teletransportes com recarga maior que este valor"
    L["SETTINGS_LOADING_TIME"] = "Tempo de tela de carregamento (segundos)"
    L["SETTINGS_LOADING_TIME_TT"] = "Adiciona estes segundos a cada teletransporte/portal no cálculo de rota para telas de carregamento. Valores maiores preferem caminhar. Defina 0 para ignorar."
    L["SETTINGS_APPEARANCE"] = "Aparência"
    L["SETTINGS_WINDOW_SCALE"] = "Escala da janela"
    L["SETTINGS_WINDOW_SCALE_TT"] = "Escala das janelas de rota e teletransporte (75%-150%)"
    L["SETTINGS_DESCRIPTION"] = "Chegue a qualquer destino da forma mais fácil e rápida possível."
    L["SETTINGS_FEATURES"] = "Recursos"
    L["SETTINGS_FEAT_ROUTING"] = "Rota otimizada"
    L["SETTINGS_FEAT_TELEPORTS"] = "Navegador de teletransportes"
    L["SETTINGS_FEAT_MAPBUTTON"] = "Botão do mapa-múndi"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "Botões do rastreador de missões"
    L["SETTINGS_FEAT_COLLAPSING"] = "Compactação de rota"
    L["SETTINGS_FEAT_AUTODEST"] = "Destino automático"
    L["SETTINGS_FEAT_POIROUTING"] = "Rota por clique no mapa"
    L["SETTINGS_FEAT_DESTGROUP"] = "Agrupamento por destino"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "Clique esquerdo: Mostrar/ocultar janela de rota"
    L["TOOLTIP_MINIMAP_RIGHT"] = "Clique direito: Inventário de teletransporte"
    L["TOOLTIP_MINIMAP_DRAG"] = "Arrastar: Mover botão"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "Clique do meio: Teletransportes rápidos"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "Teletransportes rápidos"
    L["MINI_PANEL_NO_TELEPORTS"] = "Nenhum teletransporte disponível"
    L["MINI_PANEL_SUMMON_MOUNT"] = "Invocar montaria"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "Favorito aleatório"
    L["MINI_PANEL_VIEW_TILES"] = "Blocos"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "Um cartão por teletransporte: o mapa do continente com uma cruz vermelha no destino."
    L["MINI_PANEL_VIEW_TABLE"] = "Mesa de mapas"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "Todos os continentes em uma mesa, cada teletransporte fixado no destino."
    L["MINI_PANEL_VIEW_JOURNAL"] = "Diário de viagem"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "Uma lista em pergaminho com um pequeno mapa para cada teletransporte."
    L["MINI_PANEL_NO_FIXED_PLACE"] = "Sem lugar fixo"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "Masmorras e Raides"
    L["DUNGEON_PICKER_SEARCH"] = "Pesquisar..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "Nenhuma instância encontrada"
    L["DUNGEON_ROUTE_TO"] = "Rota para a entrada"
    L["DUNGEON_ROUTE_TO_TT"] = "Calcular a rota mais rápida para a entrada desta masmorra"
    L["DUNGEON_TAG"] = "Masmorra"
    L["DUNGEON_RAID_TAG"] = "Raide"
    L["DUNGEON_ENTRANCE"] = "Entrada de %s"
    L["EJ_ROUTE_BUTTON_TT"] = "Rota para a entrada desta instância"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "Pesquisar destinos..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "Ponto de rota ativo"
    L["DEST_SEARCH_CITIES"] = "Cidades"
    L["DEST_SEARCH_DUNGEONS"] = "Masmorras e Raides"
    L["DEST_SEARCH_NO_RESULTS"] = "Nenhum destino encontrado"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "Clique para calcular a rota"

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "Casa de Leilões"
    L["SERVICE_BANK"] = "Banco"
    L["SERVICE_VOID_STORAGE"] = "Armazém do Vazio"
    L["SERVICE_CRAFTING_TABLE"] = "Mesa de Artesanato"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "Casa de Leilões mais próxima"
    L["SERVICE_NEAREST_BANK"] = "Banco mais próximo"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "Armazém do Vazio mais próximo"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "Mesa de Artesanato mais próxima"
    L["DEST_SEARCH_SERVICES"] = "Serviços"
    L["DEST_SEARCH_QUESTS"] = "Missões rastreadas"

    -- Errors / Hints
    L["UNKNOWN"] = "Desconhecido"
    L["UNKNOWN_VENDOR"] = "Vendedor desconhecido"
    L["QUEST_FALLBACK"] = "Missão #%d"
    L["TELEPORT_FALLBACK"] = "Teletransporte"
    L["NO_LIMIT"] = "Sem limite"
    L["WAYPOINT_DETECTION_FAILED"] = "Falha na detecção do ponto de referência"
    L["TOOLTIP_RESCAN"] = "Reescanear inventário em busca de itens de teletransporte"
    L["HOW_TO_OBTAIN"] = "Como obter:"
    L["HINT_CHECK_TOY_VENDORS"] = "Verifique vendedores de brinquedos, drops ou conquistas"
    L["HINT_REQUIRES_ENGINEERING"] = "Requer a profissão Engenharia"
    L["HINT_CHECK_WOWHEAD"] = "Consulte o Wowhead para detalhes de obtenção"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "Local vinculado"
    L["DEST_GARRISON"] = "Guarnição"
    L["DEST_GARRISON_SHIPYARD"] = "Estaleiro da guarnição"
    L["DEST_CAMP_LOCATION"] = "Local do acampamento"
    L["DEST_RANDOM"] = "Local aleatório"
    L["DEST_ILLIDARI_CAMP"] = "Acampamento illidari"
    L["DEST_RANDOM_NORTHREND"] = "Local aleatório em Nortúndria"
    L["DEST_RANDOM_PANDARIA"] = "Local aleatório em Pandária"
    L["DEST_RANDOM_DRAENOR"] = "Local aleatório em Draenor"
    L["DEST_RANDOM_ARGUS"] = "Local aleatório em Argus"
    L["DEST_RANDOM_KUL_TIRAS"] = "Local aleatório em Kul Tiras"
    L["DEST_RANDOM_ZANDALAR"] = "Local aleatório em Zandalar"
    L["DEST_RANDOM_SHADOWLANDS"] = "Local aleatório nas Terras Sombrias"
    L["DEST_RANDOM_DRAGON_ISLES"] = "Local aleatório nas Ilhas Dragão"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "Local aleatório em Khaz Algar"
    L["DEST_HOMESTEAD"] = "Propriedade"
    L["DEST_RANDOM_WORLDWIDE"] = "Local aleatório mundial"
    L["DEST_RANDOM_NATURAL"] = "Local natural aleatório"
    L["DEST_RANDOM_BROKEN_ISLES"] = "Linha Ley aleatória das Ilhas Partidas"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "Recompensa de missão da introdução de Legion"
    L["ACQ_WOD_INTRO"] = "Recompensa de missão da introdução de Warlords of Draenor"
    L["ACQ_KYRIAN"] = "Recurso do pacto kyriano"
    L["ACQ_VENTHYR"] = "Recurso do pacto venthyr"
    L["ACQ_NIGHT_FAE"] = "Recurso do pacto feérico noturno"
    L["ACQ_NECROLORD"] = "Recurso do pacto necrosenhor"
    L["ACQ_ARGENT_TOURNAMENT"] = "Exaltado com a Cruzada Argêntea + Campeão no Torneio Argênteo"
    L["ACQ_HELLSCREAMS_REACH"] = "Exaltado com o Domínio de Grito Infernal (diárias de Tol Barad)"
    L["ACQ_BARADINS_WARDENS"] = "Exaltado com os Guardiões de Baradin (diárias de Tol Barad)"
    L["ACQ_KARAZHAN_OPERA"] = "Drop do Grande Lobo Mau (Ópera) em Karazhan"
    L["ACQ_ICC_LK25"] = "Drop do Lich Rei heroico 25 na Cidadela da Coroa de Gelo"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "Não pode ser obtido atualmente"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "Não obtível"
    L["ACQUISITION_REPUTATION_MIN"] = "%s: pelo menos %g de reputação"
    L["ACQUISITION_REPUTATION_MAX"] = "%s: menos de %g de reputação"
    L["ACQUISITION_RENOWN_MIN"] = "%s: Renome %g necessário"
    L["ACQUISITION_FACTION_FALLBACK"] = "Facção %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "Segundo o ALL THE THINGS, as fontes registradas não permitem mais obter este teletransporte. Teletransportes já aprendidos continuam utilizáveis."
    L["REQ_REPUTATION"] = "Reputação"
    L["REQ_QUEST"] = "Missão"
    L["REQ_ACHIEVEMENT"] = "Conquista"
    L["REQ_COMPLETE"] = "Concluído"
    L["REQ_IN_PROGRESS"] = "Em andamento"
    L["REQ_NOT_STARTED"] = "Não iniciado"
    L["REQ_CURRENT"] = "Atual"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "Agrupar por destino"
    L["GROUP_BY_DEST_TT"] = "Agrupar teletransportes por zona de destino"
    L["TELEPORTS_COUNT"] = "%d teletransportes"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "Coleção de brinquedos (toda a conta)"
    L["LOC_IN_BAGS"] = "Nas bolsas (Bolsa %d, Espaço %d)"
    L["LOC_IN_BANK_MAIN"] = "No banco (Principal)"
    L["LOC_IN_BANK_BAG"] = "No banco (Bolsa %d)"
    L["LOC_BANK_OR_BAGS"] = "Localização: Banco ou bolsas (visite o banco para verificar)"
    L["LOC_VENDOR"] = "Vendedor:"
    L["LOC_LOCATION"] = "Localização:"

    -- Availability filter
    L["AVAIL_ALL"] = "Mostrar tudo"
    L["AVAIL_USABLE"] = "Usável agora"
    L["AVAIL_OBTAINABLE"] = "Obtível"
    L["AVAIL_FILTER_TT"] = "Alternar filtro: Tudo / Usável agora (pronto, possuído) / Obtível (possuído + obtível, exclui facção/classe)"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - Janela de rota | /qrteleports - Inventário | /qrtest graph - Executar testes"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "Usar botões de ícone"
    L["SETTINGS_ICON_BUTTONS_TT"] = "Substituir rótulos de texto por ícones para uma interface mais compacta"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "Registro de diagnóstico (para relatórios de erro)"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "Guarda um registro detalhado de aberturas de janela, mudanças de ponto de navegação e eventos de missão e viagem nas SavedVariables. Gravado no /reload ou ao sair; exportar com scripts/export_trace.py. Desativado por padrão."
    L["SETTINGS_ZONE_SURVEY"] = "Pesquisa de zonas (registrar mudanças de zona)"
    L["SETTINGS_ZONE_SURVEY_TT"] = "A cada mudança de zona, registra o mapa onde você chega e de onde veio (a pé, em voo ou por uma tela de carregamento). Fica salvo apenas localmente nas suas SavedVariables; nada é enviado. Desativado por padrão."
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute: a pesquisa de zonas agora vem desativada. Para ativar, marque em Opções > AddOns > QuickRoute ou digite /qrsurvey on. O que já foi gravado é mantido."
    L["SETTINGS_DATA_COLLECTION"] = "Observações de viagem (só local)"
    L["SETTINGS_DATA_COLLECTION_TT"] = "Registra chegadas de teleporte, teleportes desconhecidos, rotas sem resultado, tempos de etapa, etapas recusadas e tempos de cálculo. A pesquisa de zonas tem sua própria opção. Os dados ficam no arquivo SavedVariables deste computador e nunca são enviados. /qrdata mostra as contagens. Desativado por padrão."
    L["DATA_COLLECTION_ON"] = "Observações de viagem ativadas. Os dados ficam no arquivo SavedVariables deste computador e nunca são enviados."
    L["DATA_COLLECTION_OFF"] = "Observações de viagem desativadas."
    L["DATA_COLLECTION_CLEARED"] = "Observações de viagem apagadas."
    L["DATA_COLLECTION_COUNTS"] = "Chegadas de teleporte %d, teleportes desconhecidos %d, rotas sem resultado %d, tempos de etapa %d, etapas recusadas %d, tempos de cálculo %d, moedas sem vendedor conhecido %d, usos de teleporte recusados %d. /qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "observações de viagem"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "Observações de viagem: %d novas entradas"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute: salvar dados gravados"
    L["SAVE_REMINDER_ACTIVE"] = "Ativo: %s"
    L["SAVE_REMINDER_TRACE_NAME"] = "registro de diagnóstico"
    L["SAVE_REMINDER_SURVEY_NAME"] = "pesquisa de zonas"
    L["SAVE_REMINDER_WHY"] = "O WoW só grava os dados dos addons no disco com /reload ou ao sair. Uma queda ou desconexão perde tudo o que foi gravado desde então."
    L["SAVE_REMINDER_UNSAVED"] = "Não salvo: %d entradas"
    L["SAVE_REMINDER_TRACE_FILL"] = "Buffer do registro desde o salvamento: %d %%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d de %d entradas, %d de %d KB"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "Em 100 %, entradas não salvas se perdem."
    L["SAVE_REMINDER_SURVEY_NEW"] = "Pesquisa de zonas: %d novas travessias"
    L["SAVE_REMINDER_RELOAD"] = "Recarregar agora"
    L["SAVE_REMINDER_CLOSE"] = "Fechar"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute: não é possível recarregar em combate. Recarregue depois do combate."
    L["SETTINGS_SAVE_REMINDER"] = "Lembrar de salvar os dados gravados"
    L["SETTINGS_SAVE_REMINDER_TT"] = "Enquanto o registro de diagnóstico, a pesquisa de zonas ou as observações de viagem gravam, oferece de vez em quando recarregar para que os dados cheguem ao disco. Nunca em combate, em voo, em tela de carregamento ou em instância."
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "Lembrete a cada (minutos)"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "Minutos entre dois lembretes"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "O lembrete fecha após (segundos)"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "O lembrete fecha sozinho após estes segundos sem interação"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "Clique esquerdo: Usar teletransporte"
    L["MAP_BTN_RIGHT_CLICK"] = "Clique direito: Mostrar rota"
    L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+Clique direito no mapa: Rota para local"
    L["QUEST_TRACK_HINT"] = "Shift+Clique na missão: Rota ao objetivo"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "Nenhum teletransporte para esta zona"
    L["SIDEBAR_COLLAPSE_TT"] = "Clique para recolher/expandir"

    -- Main frame tabs
    L["TAB_ROUTE"] = "Rota"
    L["TAB_TELEPORTS"] = "Teletransportes"
    L["FILTER_OPTIONS"] = "Opções de filtro"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "Captura salva na pasta Screenshots"
    L["SCREENSHOT_COMBAT"] = "Não é possível capturar em combate"
    L["SCREENSHOT_CYCLING"] = "Percorrendo painéis para capturas..."
    L["SCREENSHOT_DONE"] = "Todas as capturas realizadas!"
end

-------------------------------------------------------------------------------
-- Russian translations (ruRU)
-------------------------------------------------------------------------------
if GetLocale() == "ruRU" then
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s загружен"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute ОШИБКА:|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute ВНИМАНИЕ|r: "
    L["ADDON_FIRST_RUN"] = "Введите |cFFFFFF00/qr|r для открытия или |cFFFFFF00/qrhelp|r для списка команд."
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
    L["MINIMAP_SHOWN"] = "Кнопка миникарты показана"
    L["MINIMAP_HIDDEN"] = "Кнопка миникарты скрыта"
    L["PRIORITY_SET_TO"] = "Приоритет путевой точки установлен на '%s'"
    L["PRIORITY_USAGE"] = "Использование: /qr priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "Текущий приоритет"

    -- UI Elements
    L["DESTINATION"] = "Назначение:"
    L["NO_WAYPOINT"] = "Путевая точка не задана"
    L["REFRESH"] = "Обновить"
    L["COPY_DEBUG"] = "Копир. отладку"
    L["ZONE_INFO"] = "Инфо зоны"
    L["INVENTORY"] = "Инвентарь"
    L["NAV"] = "Навиг."
    L["USE"] = "Исп."
    L["CLOSE"] = "Закрыть"
    L["FILTER"] = "Фильтр:"
    L["ALL"] = "Все"
    L["ITEMS"] = "Предметы"
    L["TOYS"] = "Игрушки"
    L["SPELLS"] = "Заклинания"

    -- Status Labels
    L["STATUS_READY"] = "ГОТОВО"
    L["STATUS_ON_CD"] = "ПЕРЕЗАР."
    L["STATUS_OWNED"] = "ЕСТЬ"
    L["STATUS_MISSING"] = "НЕТ"
    L["STATUS_NA"] = "Н/Д"

    -- Panels
    L["TELEPORT_INVENTORY"] = "Инвентарь телепортации"
    L["COPY_DEBUG_TITLE"] = "Копировать отладочную информацию (Ctrl+C)"

    -- Status Messages
    L["CALCULATING"] = "Вычисление..."
    L["SCANNING"] = "Сканирование..."
    L["IN_COMBAT"] = "В бою"
    L["CANNOT_USE_IN_COMBAT"] = "Нельзя использовать в бою"
    L["WAYPOINT_SET"] = "Путевая точка задана для %s"
    L["NO_PATH_FOUND"] = "Маршрут не найден"
    L["NO_DESTINATION"] = "Нет назначения для этого шага"
    L["CANNOT_FIND_LOCATION"] = "Невозможно найти местоположение %s"
    L["SET_WAYPOINT_HINT"] = "Задайте путевую точку для расчёта маршрута"
    L["PATH_CALCULATION_ERROR"] = "Ошибка расчёта маршрута"
    L["DESTINATION_NOT_REACHABLE"] = "Назначение недоступно с текущими телепортами"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "Режим отладки включён"
    L["DEBUG_MODE_DISABLED"] = "Режим отладки отключён"
    L["FOUND_TELEPORTS"] = "Найдено %d способов телепортации"
    L["UI_INITIALIZED"] = "Интерфейс инициализирован"
    L["TELEPORT_PANEL_INITIALIZED"] = "Панель телепортации инициализирована"
    L["SECURE_BUTTONS_INITIALIZED"] = "Защищённые кнопки инициализированы: %d кнопок"
    L["POOL_EXHAUSTED"] = "Пул защищённых кнопок исчерпан (%d кнопок используется)"

    -- Summary
    L["SHOWING_TELEPORTS"] = "Показано %d телепортов | %d в наличии | %d готовых"
    L["ESTIMATED_TRAVEL_TIME"] = "%s расчётное время в пути"
    L["SOURCE"] = "Источник"
    L["SOURCE_MAP_PIN"] = "Метка на карте"
    L["SOURCE_MAP_CLICK"] = "Клик по карте"
    L["SOURCE_QUEST"] = "Цель задания"
    L["NO_ROUTE_HINT"] = "Попробуйте другое назначение или просканируйте телепорты (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "Цель:"
    L["WAYPOINT_AUTO"] = "Авто"
    L["WAYPOINT_MAP_PIN"] = "Метка"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "Задание"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "Выберите путевую точку для навигации"
    L["NO_WAYPOINTS_AVAILABLE"] = "Нет доступных путевых точек"

    -- Column Headers
    L["NAME"] = "Название"
    L["DESTINATION_HEADER"] = "Назначение"
    L["STATUS"] = "Статус"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "Пересчитать маршрут до путевой точки"
    L["TOOLTIP_DEBUG"] = "Скопировать отладочную информацию в буфер обмена"
    L["TOOLTIP_ZONE"] = "Скопировать информацию о зоне в буфер обмена"
    L["TOOLTIP_TELEPORTS"] = "Открыть панель инвентаря телепортации"
    L["TOOLTIP_NAV"] = "Установить навигационную точку к этому назначению"
    L["TOOLTIP_USE"] = "Использовать этот телепорт"

    -- Action Types
    L["ACTION_TELEPORT"] = "Телепорт"
    L["ACTION_WALK"] = "Пешком"
    L["ACTION_FLY"] = "Полёт"
    L["ACTION_PORTAL"] = "Портал"
    L["ACTION_HEARTHSTONE"] = "Камень возвращения"
    L["ACTION_USE_TELEPORT"] = "Использовать %s для телепортации в %s"
    L["ACTION_USE"] = "Использовать %s"
    L["ACTION_BOAT"] = "Корабль"
    L["ACTION_ZEPPELIN"] = "Дирижабль"
    L["ACTION_TRAM"] = "Трамвай"
    L["ACTION_TRAVEL"] = "Путешествие"
    L["ACTION_TELEPORT_TO"] = "Телепорт в %s"
    L["ACTION_PORTAL_TO"] = "Портал в %s"
    L["ACTION_TRAVEL_TO"] = "Путешествие в %s"
    L["ACTION_BOAT_TO"] = "Корабль в %s"
    L["ACTION_ZEPPELIN_TO"] = "Дирижабль в %s"
    L["ACTION_TRAM_TO"] = "Трамвай в %s"
    L["ACTION_FLY_TO"] = "Полёт в %s"
    L["COOLDOWN_SHORT"] = "ПЗ"

    -- Step Descriptions
    L["STEP_GO_TO"] = "Идти в %s"
    L["STEP_GO_TO_IN_ZONE"] = "Идти в %s в зоне %s"
    L["STEP_TAKE_PORTAL"] = "Войти в портал до %s"
    L["STEP_TAKE_BOAT"] = "Сесть на корабль до %s"
    L["STEP_TAKE_ZEPPELIN"] = "Сесть на дирижабль до %s"
    L["STEP_TAKE_TRAM"] = "Сесть на подземный поезд до %s"
    L["STEP_TELEPORT_TO"] = "Телепортироваться в %s"

    -- Route Progress
    L["STEP_COMPLETED"] = "завершено"
    L["STEP_CURRENT"] = "текущий"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "Авто-точка: "
    L["AUTO_WAYPOINT_ON"] = "ВКЛ (установит TomTom/стандартную точку для первого шага)"
    L["AUTO_WAYPOINT_OFF"] = "ВЫКЛ (используется встроенная навигация WoW)"
    L["SETTINGS_GENERAL"] = "Общие"
    L["SETTINGS_NAVIGATION"] = "Навигация"
    L["SETTINGS_SHOW_MINIMAP"] = "Показать кнопку миникарты"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "Показать или скрыть кнопку миникарты"
    L["SETTINGS_AUTO_WAYPOINT"] = "Авто-установка точки для первого шага"
    L["SETTINGS_CONSIDER_CD"] = "Учитывать перезарядку при построении маршрута"
    L["SETTINGS_CONSIDER_CD_TT"] = "Учитывать время перезарядки телепортов при расчёте маршрута"
    L["SETTINGS_AUTO_DEST"] = "Авто-показ маршрута при отслеживании заданий"
    L["SETTINGS_AUTO_DEST_TT"] = "Открывать окно маршрута, когда отслеживаемое задание ведёт в другую зону. Уже открытое окно обновляется для любой цели."
    L["SETTINGS_ROUTING"] = "Маршрутизация"
    L["SETTINGS_MAX_COOLDOWN"] = "Макс. перезарядка (часы)"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "Исключить телепорты с перезарядкой больше указанного"
    L["SETTINGS_LOADING_TIME"] = "Время загрузки (секунды)"
    L["SETTINGS_LOADING_TIME_TT"] = "Добавляет указанные секунды к каждому телепорту/порталу при расчёте маршрута для экранов загрузки. Большие значения предпочитают ходьбу. Установите 0 для игнорирования."
    L["SETTINGS_APPEARANCE"] = "Внешний вид"
    L["SETTINGS_WINDOW_SCALE"] = "Масштаб окна"
    L["SETTINGS_WINDOW_SCALE_TT"] = "Масштаб окон маршрута и телепортации (75%-150%)"
    L["SETTINGS_DESCRIPTION"] = "Доберитесь до любого назначения максимально легко и быстро."
    L["SETTINGS_FEATURES"] = "Возможности"
    L["SETTINGS_FEAT_ROUTING"] = "Оптимальный маршрут"
    L["SETTINGS_FEAT_TELEPORTS"] = "Обозреватель телепортов"
    L["SETTINGS_FEAT_MAPBUTTON"] = "Кнопка карты мира"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "Кнопки отслеживания заданий"
    L["SETTINGS_FEAT_COLLAPSING"] = "Сворачивание маршрута"
    L["SETTINGS_FEAT_AUTODEST"] = "Авто-назначение"
    L["SETTINGS_FEAT_POIROUTING"] = "Маршрут по клику на карте"
    L["SETTINGS_FEAT_DESTGROUP"] = "Группировка по назначению"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "ЛКМ: Показать/скрыть окно маршрута"
    L["TOOLTIP_MINIMAP_RIGHT"] = "ПКМ: Инвентарь телепортации"
    L["TOOLTIP_MINIMAP_DRAG"] = "Перетащить: Переместить кнопку"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "СКМ: Быстрые телепорты"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "Быстрые телепорты"
    L["MINI_PANEL_NO_TELEPORTS"] = "Нет доступных телепортов"
    L["MINI_PANEL_SUMMON_MOUNT"] = "Призвать ездовое"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "Случайное избранное"
    L["MINI_PANEL_VIEW_TILES"] = "Плитки"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "Карточка на каждый телепорт: карта континента с красным крестом в точке прибытия."
    L["MINI_PANEL_VIEW_TABLE"] = "Стол с картой"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "Все континенты на одном столе, каждый телепорт приколот к точке прибытия."
    L["MINI_PANEL_VIEW_JOURNAL"] = "Дорожный журнал"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "Список на пергаменте с маленькой картой для каждого телепорта."
    L["MINI_PANEL_NO_FIXED_PLACE"] = "Без точного места"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "Подземелья и рейды"
    L["DUNGEON_PICKER_SEARCH"] = "Поиск..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "Подземелья не найдены"
    L["DUNGEON_ROUTE_TO"] = "Маршрут ко входу"
    L["DUNGEON_ROUTE_TO_TT"] = "Рассчитать быстрейший маршрут ко входу в подземелье"
    L["DUNGEON_TAG"] = "Подземелье"
    L["DUNGEON_RAID_TAG"] = "Рейд"
    L["DUNGEON_ENTRANCE"] = "Вход в %s"
    L["EJ_ROUTE_BUTTON_TT"] = "Маршрут ко входу в эту инстанцию"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "Поиск направлений..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "Активная точка маршрута"
    L["DEST_SEARCH_CITIES"] = "Города"
    L["DEST_SEARCH_DUNGEONS"] = "Подземелья и рейды"
    L["DEST_SEARCH_NO_RESULTS"] = "Направления не найдены"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "Нажмите для расчета маршрута"

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "Аукцион"
    L["SERVICE_BANK"] = "Банк"
    L["SERVICE_VOID_STORAGE"] = "Хранилище Бездны"
    L["SERVICE_CRAFTING_TABLE"] = "Стол ремёсел"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "Ближайший аукцион"
    L["SERVICE_NEAREST_BANK"] = "Ближайший банк"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "Ближайшее хранилище Бездны"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "Ближайший ремесленный стол"
    L["DEST_SEARCH_SERVICES"] = "Сервисы"
    L["DEST_SEARCH_QUESTS"] = "Отслеживаемые задания"

    -- Errors / Hints
    L["UNKNOWN"] = "Неизвестно"
    L["UNKNOWN_VENDOR"] = "Неизвестный торговец"
    L["QUEST_FALLBACK"] = "Задание #%d"
    L["TELEPORT_FALLBACK"] = "Телепорт"
    L["NO_LIMIT"] = "Без ограничений"
    L["WAYPOINT_DETECTION_FAILED"] = "Не удалось определить путевую точку"
    L["TOOLTIP_RESCAN"] = "Пересканировать инвентарь на предмет телепортов"
    L["HOW_TO_OBTAIN"] = "Как получить:"
    L["HINT_CHECK_TOY_VENDORS"] = "Проверьте торговцев игрушками, мировые находки или достижения"
    L["HINT_REQUIRES_ENGINEERING"] = "Требуется профессия Инженерное дело"
    L["HINT_CHECK_WOWHEAD"] = "Подробности на Wowhead"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "Привязанное место"
    L["DEST_GARRISON"] = "Гарнизон"
    L["DEST_GARRISON_SHIPYARD"] = "Верфь гарнизона"
    L["DEST_CAMP_LOCATION"] = "Место лагеря"
    L["DEST_RANDOM"] = "Случайное место"
    L["DEST_ILLIDARI_CAMP"] = "Лагерь иллидари"
    L["DEST_RANDOM_NORTHREND"] = "Случайное место в Нордсколе"
    L["DEST_RANDOM_PANDARIA"] = "Случайное место в Пандарии"
    L["DEST_RANDOM_DRAENOR"] = "Случайное место в Дреноре"
    L["DEST_RANDOM_ARGUS"] = "Случайное место на Аргусе"
    L["DEST_RANDOM_KUL_TIRAS"] = "Случайное место в Кул-Тирасе"
    L["DEST_RANDOM_ZANDALAR"] = "Случайное место в Зандаларе"
    L["DEST_RANDOM_SHADOWLANDS"] = "Случайное место в Темных Землях"
    L["DEST_RANDOM_DRAGON_ISLES"] = "Случайное место на Островах Дракона"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "Случайное место в Каз Алгаре"
    L["DEST_HOMESTEAD"] = "Усадьба"
    L["DEST_RANDOM_WORLDWIDE"] = "Случайное место в мире"
    L["DEST_RANDOM_NATURAL"] = "Случайное природное место"
    L["DEST_RANDOM_BROKEN_ISLES"] = "Случайная лей-линия Расколотых островов"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "Награда за вступительную цепочку заданий Легиона"
    L["ACQ_WOD_INTRO"] = "Награда за вступительную цепочку заданий Warlords of Draenor"
    L["ACQ_KYRIAN"] = "Особенность ковенанта кирий"
    L["ACQ_VENTHYR"] = "Особенность ковенанта вентиров"
    L["ACQ_NIGHT_FAE"] = "Особенность ковенанта ночного народца"
    L["ACQ_NECROLORD"] = "Особенность ковенанта некролордов"
    L["ACQ_ARGENT_TOURNAMENT"] = "Превознесение у Серебряного Авангарда + Чемпион на Серебряном турнире"
    L["ACQ_HELLSCREAMS_REACH"] = "Превознесение у Длани Адского Крика (ежедневные Тол Барад)"
    L["ACQ_BARADINS_WARDENS"] = "Превознесение у Стражей Барадина (ежедневные Тол Барад)"
    L["ACQ_KARAZHAN_OPERA"] = "Добыча с Большого злого волка (Опера) в Каражане"
    L["ACQ_ICC_LK25"] = "Добыча с героического Короля-лича 25 в Цитадели Ледяной Короны"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "Сейчас нельзя получить"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "Недоступно"
    L["ACQUISITION_REPUTATION_MIN"] = "%s: требуется не менее %g репутации"
    L["ACQUISITION_REPUTATION_MAX"] = "%s: репутация ниже %g"
    L["ACQUISITION_RENOWN_MIN"] = "%s: требуется известность %g"
    L["ACQUISITION_FACTION_FALLBACK"] = "Фракция %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "По данным ALL THE THINGS, указанные источники больше не позволяют получить этот телепорт. Ранее изученные телепорты по-прежнему можно использовать."
    L["REQ_REPUTATION"] = "Репутация"
    L["REQ_QUEST"] = "Задание"
    L["REQ_ACHIEVEMENT"] = "Достижение"
    L["REQ_COMPLETE"] = "Выполнено"
    L["REQ_IN_PROGRESS"] = "В процессе"
    L["REQ_NOT_STARTED"] = "Не начато"
    L["REQ_CURRENT"] = "Текущий"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "Группировать по назначению"
    L["GROUP_BY_DEST_TT"] = "Группировать телепорты по зоне назначения"
    L["TELEPORTS_COUNT"] = "%d телепортов"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "Коллекция игрушек (для всего аккаунта)"
    L["LOC_IN_BAGS"] = "В сумках (Сумка %d, Ячейка %d)"
    L["LOC_IN_BANK_MAIN"] = "В банке (Основное)"
    L["LOC_IN_BANK_BAG"] = "В банке (Сумка %d)"
    L["LOC_BANK_OR_BAGS"] = "Расположение: Банк или сумки (посетите банк для проверки)"
    L["LOC_VENDOR"] = "Торговец:"
    L["LOC_LOCATION"] = "Расположение:"

    -- Availability filter
    L["AVAIL_ALL"] = "Показать все"
    L["AVAIL_USABLE"] = "Доступно сейчас"
    L["AVAIL_OBTAINABLE"] = "Получаемые"
    L["AVAIL_FILTER_TT"] = "Переключить фильтр: Все / Доступно сейчас (готовые, в наличии) / Получаемые (в наличии + доступные, кроме фракций/классов)"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - Окно маршрута | /qrteleports - Инвентарь | /qrtest graph - Запуск тестов"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "Кнопки-значки"
    L["SETTINGS_ICON_BUTTONS_TT"] = "Заменить текстовые подписи на значки для более компактного интерфейса"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "Диагностический журнал (для отчётов об ошибках)"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "Подробно записывает открытия окна, смены путевых точек, события заданий и перемещений в SavedVariables. Сохраняется при /reload или выходе; экспорт через scripts/export_trace.py. По умолчанию выключено."
    L["SETTINGS_ZONE_SURVEY"] = "Обзор зон (записывать смену зон)"
    L["SETTINGS_ZONE_SURVEY_TT"] = "При каждой смене зоны записывает, на какую карту вы прибыли и откуда (пешком, в полёте или через экран загрузки). Хранится только локально в SavedVariables, никуда не отправляется. По умолчанию выключено."
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute: обзор зон теперь выключен по умолчанию. Чтобы включить, отметьте его в Настройки > Модификации > QuickRoute или введите /qrsurvey on. Уже записанные данные сохраняются."
    L["SETTINGS_DATA_COLLECTION"] = "Наблюдения за путешествиями (только локально)"
    L["SETTINGS_DATA_COLLECTION_TT"] = "Записывает места прибытия телепортов, неизвестные телепорты, маршруты без результата, время этапов, отклонённые этапы и время расчёта маршрутов. У обзора зон своя настройка. Данные остаются в файле SavedVariables на этом компьютере и никуда не отправляются. /qrdata показывает количество. По умолчанию выключено."
    L["DATA_COLLECTION_ON"] = "Наблюдения за путешествиями включены. Данные остаются в файле SavedVariables на этом компьютере и никуда не отправляются."
    L["DATA_COLLECTION_OFF"] = "Наблюдения за путешествиями выключены."
    L["DATA_COLLECTION_CLEARED"] = "Наблюдения за путешествиями удалены."
    L["DATA_COLLECTION_COUNTS"] = "Прибытия телепортов %d, неизвестные телепорты %d, маршруты без результата %d, время этапов %d, отклонённые этапы %d, время расчёта %d, валюты без известного торговца %d, отклонённые использования телепортов %d. /qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "наблюдения за путешествиями"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "Наблюдения за путешествиями: %d новых записей"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute: сохранить данные"
    L["SAVE_REMINDER_ACTIVE"] = "Запись: %s"
    L["SAVE_REMINDER_TRACE_NAME"] = "журнал диагностики"
    L["SAVE_REMINDER_SURVEY_NAME"] = "обзор зон"
    L["SAVE_REMINDER_WHY"] = "WoW записывает данные аддонов на диск только при /reload или выходе. При сбое или разрыве связи всё записанное с тех пор теряется."
    L["SAVE_REMINDER_UNSAVED"] = "Не сохранено: %d записей"
    L["SAVE_REMINDER_TRACE_FILL"] = "Буфер журнала с сохранения: %d%%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d из %d записей, %d из %d КБ"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "При 100% несохранённые записи теряются."
    L["SAVE_REMINDER_SURVEY_NEW"] = "Обзор зон: %d новых переходов"
    L["SAVE_REMINDER_RELOAD"] = "Перезагрузить"
    L["SAVE_REMINDER_CLOSE"] = "Закрыть"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute: перезагрузка в бою невозможна. Перезагрузитесь после боя."
    L["SETTINGS_SAVE_REMINDER"] = "Напоминать о сохранении данных"
    L["SETTINGS_SAVE_REMINDER_TT"] = "Пока ведётся журнал диагностики, обзор зон или наблюдения за путешествиями, время от времени предлагать перезагрузку, чтобы данные попали на диск. Никогда в бою, в полёте, на экране загрузки или в подземелье."
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "Напоминание каждые (минут)"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "Минут между двумя напоминаниями"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "Напоминание закрывается через (секунд)"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "Напоминание закрывается само через столько секунд без действий"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "Левый клик: Использовать телепорт"
    L["MAP_BTN_RIGHT_CLICK"] = "Правый клик: Показать маршрут"
    L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+ПКМ на карте: Маршрут к месту"
    L["QUEST_TRACK_HINT"] = "Shift+Клик на задание: Маршрут к цели"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "Нет телепортов для этой зоны"
    L["SIDEBAR_COLLAPSE_TT"] = "Нажмите, чтобы свернуть/развернуть"

    -- Main frame tabs
    L["TAB_ROUTE"] = "Маршрут"
    L["TAB_TELEPORTS"] = "Телепорты"
    L["FILTER_OPTIONS"] = "Параметры фильтра"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "Скриншот сохранён в папку Screenshots"
    L["SCREENSHOT_COMBAT"] = "Нельзя делать скриншоты в бою"
    L["SCREENSHOT_CYCLING"] = "Переключение панелей для скриншотов..."
    L["SCREENSHOT_DONE"] = "Все скриншоты сделаны!"
end

-------------------------------------------------------------------------------
-- Korean translations (koKR)
-------------------------------------------------------------------------------
if GetLocale() == "koKR" then
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s 로드됨"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute 오류:|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute 경고|r: "
    L["ADDON_FIRST_RUN"] = "|cFFFFFF00/qr|r로 열기 또는 |cFFFFFF00/qrhelp|r로 명령어 확인."
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
    L["MINIMAP_SHOWN"] = "미니맵 버튼 표시"
    L["MINIMAP_HIDDEN"] = "미니맵 버튼 숨김"
    L["PRIORITY_SET_TO"] = "경유지 우선순위가 '%s'(으)로 설정됨"
    L["PRIORITY_USAGE"] = "사용법: /qr priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "현재 우선순위"

    -- UI Elements
    L["DESTINATION"] = "목적지:"
    L["NO_WAYPOINT"] = "경유지가 설정되지 않음"
    L["REFRESH"] = "새로고침"
    L["COPY_DEBUG"] = "디버그 복사"
    L["ZONE_INFO"] = "지역 정보"
    L["INVENTORY"] = "보관함"
    L["NAV"] = "내비"
    L["USE"] = "사용"
    L["CLOSE"] = "닫기"
    L["FILTER"] = "필터:"
    L["ALL"] = "전체"
    L["ITEMS"] = "아이템"
    L["TOYS"] = "장난감"
    L["SPELLS"] = "주문"

    -- Status Labels
    L["STATUS_READY"] = "준비"
    L["STATUS_ON_CD"] = "재사용"
    L["STATUS_OWNED"] = "보유"
    L["STATUS_MISSING"] = "없음"
    L["STATUS_NA"] = "해당없음"

    -- Panels
    L["TELEPORT_INVENTORY"] = "순간이동 보관함"
    L["COPY_DEBUG_TITLE"] = "디버그 정보 복사 (Ctrl+C)"

    -- Status Messages
    L["CALCULATING"] = "계산 중..."
    L["SCANNING"] = "검색 중..."
    L["IN_COMBAT"] = "전투 중"
    L["CANNOT_USE_IN_COMBAT"] = "전투 중에는 사용할 수 없습니다"
    L["WAYPOINT_SET"] = "%s 경유지 설정됨"
    L["NO_PATH_FOUND"] = "경로를 찾을 수 없습니다"
    L["NO_DESTINATION"] = "이 단계에 대한 목적지 없음"
    L["CANNOT_FIND_LOCATION"] = "%s 위치를 찾을 수 없습니다"
    L["SET_WAYPOINT_HINT"] = "경로 계산을 위해 경유지를 설정하세요"
    L["PATH_CALCULATION_ERROR"] = "경로 계산 오류"
    L["DESTINATION_NOT_REACHABLE"] = "현재 순간이동으로 도달할 수 없는 목적지입니다"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "디버그 모드 활성화됨"
    L["DEBUG_MODE_DISABLED"] = "디버그 모드 비활성화됨"
    L["FOUND_TELEPORTS"] = "%d개의 순간이동 수단 발견"
    L["UI_INITIALIZED"] = "UI 초기화됨"
    L["TELEPORT_PANEL_INITIALIZED"] = "순간이동 패널 초기화됨"
    L["SECURE_BUTTONS_INITIALIZED"] = "보안 버튼 %d개 초기화됨"
    L["POOL_EXHAUSTED"] = "보안 버튼 풀 소진 (%d개 사용 중)"

    -- Summary
    L["SHOWING_TELEPORTS"] = "%d개 순간이동 표시 | %d개 보유 | %d개 준비"
    L["ESTIMATED_TRAVEL_TIME"] = "%s 예상 이동 시간"
    L["SOURCE"] = "출처"
    L["SOURCE_MAP_PIN"] = "지도 핀"
    L["SOURCE_MAP_CLICK"] = "지도 클릭"
    L["SOURCE_QUEST"] = "퀘스트 목표"
    L["NO_ROUTE_HINT"] = "다른 목적지를 시도하거나 순간이동을 스캔하세요 (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "대상:"
    L["WAYPOINT_AUTO"] = "자동"
    L["WAYPOINT_MAP_PIN"] = "지도 핀"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "퀘스트"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "내비게이션 경유지 선택"
    L["NO_WAYPOINTS_AVAILABLE"] = "이용 가능한 경유지 없음"

    -- Column Headers
    L["NAME"] = "이름"
    L["DESTINATION_HEADER"] = "목적지"
    L["STATUS"] = "상태"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "경유지까지의 경로 재계산"
    L["TOOLTIP_DEBUG"] = "디버그 정보를 클립보드에 복사"
    L["TOOLTIP_ZONE"] = "지역 디버그 정보를 클립보드에 복사"
    L["TOOLTIP_TELEPORTS"] = "순간이동 보관함 패널 열기"
    L["TOOLTIP_NAV"] = "이 목적지로 내비게이션 경유지 설정"
    L["TOOLTIP_USE"] = "이 순간이동 사용"

    -- Action Types
    L["ACTION_TELEPORT"] = "순간이동"
    L["ACTION_WALK"] = "걷기"
    L["ACTION_FLY"] = "비행"
    L["ACTION_PORTAL"] = "차원문"
    L["ACTION_HEARTHSTONE"] = "귀환석"
    L["ACTION_USE_TELEPORT"] = "%s을(를) 사용하여 %s(으)로 순간이동"
    L["ACTION_USE"] = "%s 사용"
    L["ACTION_BOAT"] = "배"
    L["ACTION_ZEPPELIN"] = "비행선"
    L["ACTION_TRAM"] = "지하철"
    L["ACTION_TRAVEL"] = "여행"
    L["ACTION_TELEPORT_TO"] = "%s(으)로 순간이동"
    L["ACTION_PORTAL_TO"] = "%s(으)로 차원문"
    L["ACTION_TRAVEL_TO"] = "%s(으)로 여행"
    L["ACTION_BOAT_TO"] = "%s(으)로 배"
    L["ACTION_ZEPPELIN_TO"] = "%s(으)로 비행선"
    L["ACTION_TRAM_TO"] = "%s(으)로 지하철"
    L["ACTION_FLY_TO"] = "%s(으)로 비행"
    L["COOLDOWN_SHORT"] = "재사용"

    -- Step Descriptions
    L["STEP_GO_TO"] = "%s(으)로 이동"
    L["STEP_GO_TO_IN_ZONE"] = "%s %s(으)로 이동"
    L["STEP_TAKE_PORTAL"] = "%s행 차원문 이용"
    L["STEP_TAKE_BOAT"] = "%s행 배 이용"
    L["STEP_TAKE_ZEPPELIN"] = "%s행 비행선 이용"
    L["STEP_TAKE_TRAM"] = "%s행 깊은굴 지하철 이용"
    L["STEP_TELEPORT_TO"] = "%s(으)로 순간이동"

    -- Route Progress
    L["STEP_COMPLETED"] = "완료"
    L["STEP_CURRENT"] = "현재"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "자동 경유지: "
    L["AUTO_WAYPOINT_ON"] = "켜짐 (첫 단계에 TomTom/기본 경유지 설정)"
    L["AUTO_WAYPOINT_OFF"] = "꺼짐 (WoW 기본 내비게이션 사용)"
    L["SETTINGS_GENERAL"] = "일반"
    L["SETTINGS_NAVIGATION"] = "내비게이션"
    L["SETTINGS_SHOW_MINIMAP"] = "미니맵 버튼 표시"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "미니맵 버튼 표시 또는 숨기기"
    L["SETTINGS_AUTO_WAYPOINT"] = "첫 단계에 자동 경유지 설정"
    L["SETTINGS_CONSIDER_CD"] = "경로 계산 시 재사용 대기시간 고려"
    L["SETTINGS_CONSIDER_CD_TT"] = "경로 계산에 순간이동 재사용 대기시간 반영"
    L["SETTINGS_AUTO_DEST"] = "퀘스트 추적 시 자동 경로 표시"
    L["SETTINGS_AUTO_DEST_TT"] = "추적 중인 퀘스트가 다른 지역으로 이어질 때 경로 창을 엽니다. 이미 열린 경로 창은 모든 목적지에 대해 갱신됩니다."
    L["SETTINGS_ROUTING"] = "경로 계산"
    L["SETTINGS_MAX_COOLDOWN"] = "최대 재사용 대기시간 (시간)"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "이보다 긴 재사용 대기시간의 순간이동 제외"
    L["SETTINGS_LOADING_TIME"] = "로딩 화면 시간 (초)"
    L["SETTINGS_LOADING_TIME_TT"] = "경로 계산 시 각 순간이동/차원문에 이 초를 추가합니다. 높은 값은 걷기를 선호합니다. 0으로 설정하면 무시됩니다."
    L["SETTINGS_APPEARANCE"] = "외형"
    L["SETTINGS_WINDOW_SCALE"] = "창 크기"
    L["SETTINGS_WINDOW_SCALE_TT"] = "경로 및 순간이동 창의 크기 (75%-150%)"
    L["SETTINGS_DESCRIPTION"] = "가장 쉽고 빠른 방법으로 어디든 도달하세요."
    L["SETTINGS_FEATURES"] = "기능"
    L["SETTINGS_FEAT_ROUTING"] = "최적 경로"
    L["SETTINGS_FEAT_TELEPORTS"] = "순간이동 탐색기"
    L["SETTINGS_FEAT_MAPBUTTON"] = "세계 지도 버튼"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "퀘스트 추적기 버튼"
    L["SETTINGS_FEAT_COLLAPSING"] = "경로 축소"
    L["SETTINGS_FEAT_AUTODEST"] = "자동 목적지"
    L["SETTINGS_FEAT_POIROUTING"] = "지도 클릭 경로"
    L["SETTINGS_FEAT_DESTGROUP"] = "목적지별 그룹화"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "좌클릭: 경로 창 표시/숨기기"
    L["TOOLTIP_MINIMAP_RIGHT"] = "우클릭: 순간이동 보관함"
    L["TOOLTIP_MINIMAP_DRAG"] = "드래그: 버튼 이동"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "가운데 클릭: 빠른 순간이동"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "빠른 순간이동"
    L["MINI_PANEL_NO_TELEPORTS"] = "사용 가능한 순간이동이 없습니다"
    L["MINI_PANEL_SUMMON_MOUNT"] = "탈것 소환"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "무작위 즐겨찾기"
    L["MINI_PANEL_VIEW_TILES"] = "타일"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "순간이동마다 카드 한 장: 도착 지점에 빨간 십자가가 표시된 대륙 지도."
    L["MINI_PANEL_VIEW_TABLE"] = "지도 탁자"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "모든 대륙을 한 탁자에, 각 순간이동은 도착 지점에 고정."
    L["MINI_PANEL_VIEW_JOURNAL"] = "여행 일지"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "양피지 위 목록, 순간이동마다 작은 지도 포함."
    L["MINI_PANEL_NO_FIXED_PLACE"] = "고정 위치 없음"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "던전 및 공격대"
    L["DUNGEON_PICKER_SEARCH"] = "검색..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "일치하는 인스턴스 없음"
    L["DUNGEON_ROUTE_TO"] = "입구까지 경로"
    L["DUNGEON_ROUTE_TO_TT"] = "이 던전 입구까지의 최적 경로를 계산합니다"
    L["DUNGEON_TAG"] = "던전"
    L["DUNGEON_RAID_TAG"] = "공격대"
    L["DUNGEON_ENTRANCE"] = "%s 입구"
    L["EJ_ROUTE_BUTTON_TT"] = "이 인스턴스 입구까지의 경로"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "목적지 검색..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "활성 경유지"
    L["DEST_SEARCH_CITIES"] = "도시"
    L["DEST_SEARCH_DUNGEONS"] = "던전 및 공격대"
    L["DEST_SEARCH_NO_RESULTS"] = "일치하는 목적지 없음"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "클릭하여 경로 계산"

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "경매장"
    L["SERVICE_BANK"] = "은행"
    L["SERVICE_VOID_STORAGE"] = "공허 보관함"
    L["SERVICE_CRAFTING_TABLE"] = "제작대"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "가장 가까운 경매장"
    L["SERVICE_NEAREST_BANK"] = "가장 가까운 은행"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "가장 가까운 공허 보관소"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "가장 가까운 제작대"
    L["DEST_SEARCH_SERVICES"] = "서비스"
    L["DEST_SEARCH_QUESTS"] = "추적 중인 퀘스트"

    -- Errors / Hints
    L["UNKNOWN"] = "알 수 없음"
    L["UNKNOWN_VENDOR"] = "알 수 없는 상인"
    L["QUEST_FALLBACK"] = "퀘스트 #%d"
    L["TELEPORT_FALLBACK"] = "텔레포트"
    L["NO_LIMIT"] = "제한 없음"
    L["WAYPOINT_DETECTION_FAILED"] = "경유지 감지 실패"
    L["TOOLTIP_RESCAN"] = "순간이동 아이템 재검색"
    L["HOW_TO_OBTAIN"] = "획득 방법:"
    L["HINT_CHECK_TOY_VENDORS"] = "장난감 상인, 월드 드롭 또는 업적을 확인하세요"
    L["HINT_REQUIRES_ENGINEERING"] = "기계공학 전문기술 필요"
    L["HINT_CHECK_WOWHEAD"] = "획득 상세 정보는 Wowhead를 확인하세요"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "귀환 장소"
    L["DEST_GARRISON"] = "주둔지"
    L["DEST_GARRISON_SHIPYARD"] = "주둔지 조선소"
    L["DEST_CAMP_LOCATION"] = "야영지"
    L["DEST_RANDOM"] = "무작위 장소"
    L["DEST_ILLIDARI_CAMP"] = "일리다리 야영지"
    L["DEST_RANDOM_NORTHREND"] = "무작위 노스렌드 장소"
    L["DEST_RANDOM_PANDARIA"] = "무작위 판다리아 장소"
    L["DEST_RANDOM_DRAENOR"] = "무작위 드레노어 장소"
    L["DEST_RANDOM_ARGUS"] = "무작위 아르거스 장소"
    L["DEST_RANDOM_KUL_TIRAS"] = "무작위 쿨 티라스 장소"
    L["DEST_RANDOM_ZANDALAR"] = "무작위 잔달라 장소"
    L["DEST_RANDOM_SHADOWLANDS"] = "무작위 어둠땅 장소"
    L["DEST_RANDOM_DRAGON_ISLES"] = "무작위 용의 섬 장소"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "무작위 카즈 알가르 장소"
    L["DEST_HOMESTEAD"] = "거주지"
    L["DEST_RANDOM_WORLDWIDE"] = "전 세계 무작위 장소"
    L["DEST_RANDOM_NATURAL"] = "무작위 자연 장소"
    L["DEST_RANDOM_BROKEN_ISLES"] = "무작위 부서진 섬 레이 라인"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "군단 도입 퀘스트 보상"
    L["ACQ_WOD_INTRO"] = "드레노어의 전쟁군주 도입 퀘스트 보상"
    L["ACQ_KYRIAN"] = "키리안 성약의 단 기능"
    L["ACQ_VENTHYR"] = "벤티르 성약의 단 기능"
    L["ACQ_NIGHT_FAE"] = "나이트 페이 성약의 단 기능"
    L["ACQ_NECROLORD"] = "강령군주 성약의 단 기능"
    L["ACQ_ARGENT_TOURNAMENT"] = "은빛십자군 확장 + 은빛대회 진영 용사"
    L["ACQ_HELLSCREAMS_REACH"] = "지옥파도의 영역 확장 (톨 바라드 일일퀘)"
    L["ACQ_BARADINS_WARDENS"] = "바라딘 파수대 확장 (톨 바라드 일일퀘)"
    L["ACQ_KARAZHAN_OPERA"] = "카라잔 오페라의 커다란 나쁜 늑대 드롭"
    L["ACQ_ICC_LK25"] = "얼음왕관 성채 영웅 리치 왕 25인 드롭"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "현재 획득 불가"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "획득 불가"
    L["ACQUISITION_REPUTATION_MIN"] = "%s: 평판 %g 이상 필요"
    L["ACQUISITION_REPUTATION_MAX"] = "%s: 평판 %g 미만 필요"
    L["ACQUISITION_RENOWN_MIN"] = "%s: 영예 %g 필요"
    L["ACQUISITION_FACTION_FALLBACK"] = "진영 %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "ALL THE THINGS에 따르면 기록된 획득처에서는 더 이상 얻을 수 없습니다. 이미 배운 순간이동은 계속 사용할 수 있습니다."
    L["REQ_REPUTATION"] = "평판"
    L["REQ_QUEST"] = "퀘스트"
    L["REQ_ACHIEVEMENT"] = "업적"
    L["REQ_COMPLETE"] = "완료"
    L["REQ_IN_PROGRESS"] = "진행 중"
    L["REQ_NOT_STARTED"] = "시작 안 함"
    L["REQ_CURRENT"] = "현재"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "목적지별 그룹화"
    L["GROUP_BY_DEST_TT"] = "목적지 지역별로 순간이동 그룹화"
    L["TELEPORTS_COUNT"] = "순간이동 %d개"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "장난감 수집함 (계정 공유)"
    L["LOC_IN_BAGS"] = "가방 안 (가방 %d, 칸 %d)"
    L["LOC_IN_BANK_MAIN"] = "은행 (기본)"
    L["LOC_IN_BANK_BAG"] = "은행 (가방 %d)"
    L["LOC_BANK_OR_BAGS"] = "위치: 은행 또는 가방 (은행 방문하여 확인)"
    L["LOC_VENDOR"] = "상인:"
    L["LOC_LOCATION"] = "위치:"

    -- Availability filter
    L["AVAIL_ALL"] = "전체 표시"
    L["AVAIL_USABLE"] = "지금 사용 가능"
    L["AVAIL_OBTAINABLE"] = "획득 가능"
    L["AVAIL_FILTER_TT"] = "필터 전환: 전체 / 지금 사용 가능 (준비, 보유) / 획득 가능 (보유 + 획득 가능, 진영/직업 제외)"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - 경로 창 | /qrteleports - 보관함 | /qrtest graph - 테스트 실행"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "아이콘 버튼 사용"
    L["SETTINGS_ICON_BUTTONS_TT"] = "더 컴팩트한 UI를 위해 버튼의 텍스트 라벨을 아이콘으로 교체"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "진단 기록 (버그 보고용)"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "창 열림, 웨이포인트 변경, 퀘스트 및 이동 이벤트를 SavedVariables에 자세히 기록합니다. /reload 또는 로그아웃 시 저장되며 scripts/export_trace.py로 내보냅니다. 기본값은 꺼짐입니다."
    L["SETTINGS_ZONE_SURVEY"] = "지역 조사 (지역 이동 기록)"
    L["SETTINGS_ZONE_SURVEY_TT"] = "지역이 바뀔 때마다 도착한 지도와 출발 지점(도보, 비행, 로딩 화면)을 기록합니다. SavedVariables에 로컬로만 저장되며 어디에도 전송되지 않습니다. 기본값은 꺼짐입니다."
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute: 지역 조사는 이제 기본적으로 꺼져 있습니다. 켜려면 설정 > 애드온 > QuickRoute에서 선택하거나 /qrsurvey on을 입력하세요. 지금까지 기록된 내용은 유지됩니다."
    L["SETTINGS_DATA_COLLECTION"] = "이동 관찰 (로컬 전용)"
    L["SETTINGS_DATA_COLLECTION_TT"] = "순간이동 도착 지점, 알 수 없는 순간이동, 결과 없는 경로, 단계 소요 시간, 거부한 단계, 경로 계산 시간을 기록합니다. 지역 조사는 별도 설정입니다. 데이터는 이 컴퓨터의 SavedVariables 파일에만 남으며 어디에도 전송되지 않습니다. /qrdata로 개수를 확인합니다. 기본값은 꺼짐입니다."
    L["DATA_COLLECTION_ON"] = "이동 관찰이 켜졌습니다. 데이터는 이 컴퓨터의 SavedVariables 파일에만 남으며 어디에도 전송되지 않습니다."
    L["DATA_COLLECTION_OFF"] = "이동 관찰이 꺼졌습니다."
    L["DATA_COLLECTION_CLEARED"] = "이동 관찰 데이터를 지웠습니다."
    L["DATA_COLLECTION_COUNTS"] = "순간이동 도착 %d, 알 수 없는 순간이동 %d, 결과 없는 경로 %d, 단계 시간 %d, 거부한 단계 %d, 계산 시간 %d, 알려진 상인이 없는 화폐 %d, 거부된 순간이동 사용 %d. /qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "이동 관찰"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "이동 관찰: 새 항목 %d개"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute: 기록 데이터 저장"
    L["SAVE_REMINDER_ACTIVE"] = "기록 중: %s"
    L["SAVE_REMINDER_TRACE_NAME"] = "진단 기록"
    L["SAVE_REMINDER_SURVEY_NAME"] = "지역 조사"
    L["SAVE_REMINDER_WHY"] = "WoW는 /reload 또는 로그아웃 시에만 애드온 데이터를 디스크에 씁니다. 충돌이나 연결 끊김 시 그 이후 기록이 모두 사라집니다."
    L["SAVE_REMINDER_UNSAVED"] = "저장되지 않음: %d개 항목"
    L["SAVE_REMINDER_TRACE_FILL"] = "마지막 저장 이후 진단 기록 버퍼: %d%%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d / %d 항목, %d / %d KB"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "100%가 되면 저장되지 않은 항목이 사라집니다."
    L["SAVE_REMINDER_SURVEY_NEW"] = "지역 조사: 새 이동 %d건"
    L["SAVE_REMINDER_RELOAD"] = "지금 다시 불러오기"
    L["SAVE_REMINDER_CLOSE"] = "닫기"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute: 전투 중에는 다시 불러올 수 없습니다. 전투 후에 다시 불러오세요."
    L["SETTINGS_SAVE_REMINDER"] = "기록 데이터 저장 알림"
    L["SETTINGS_SAVE_REMINDER_TT"] = "진단 기록, 지역 조사 또는 이동 관찰이 기록하는 동안 가끔 다시 불러오기를 제안해 데이터가 디스크에 저장되게 합니다. 전투, 비행, 로딩 화면, 인스턴스 중에는 표시하지 않습니다."
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "저장 알림 간격 (분)"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "두 알림 사이의 분"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "알림 자동 닫기 (초)"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "아무 조작이 없으면 이 시간(초) 후 알림이 저절로 닫힙니다"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "좌클릭: 텔레포트 사용"
    L["MAP_BTN_RIGHT_CLICK"] = "우클릭: 경로 표시"
    L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+우클릭 지도: 위치까지 경로"
    L["QUEST_TRACK_HINT"] = "Shift+클릭으로 퀘스트 경로 찾기"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "이 지역에 사용 가능한 텔레포트 없음"
    L["SIDEBAR_COLLAPSE_TT"] = "클릭하여 접기/펼치기"

    -- Main frame tabs
    L["TAB_ROUTE"] = "경로"
    L["TAB_TELEPORTS"] = "텔레포트"
    L["FILTER_OPTIONS"] = "필터 옵션"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "스크린샷이 Screenshots 폴더에 저장되었습니다"
    L["SCREENSHOT_COMBAT"] = "전투 중에는 스크린샷을 찍을 수 없습니다"
    L["SCREENSHOT_CYCLING"] = "스크린샷을 위해 패널 순환 중..."
    L["SCREENSHOT_DONE"] = "모든 스크린샷 완료!"
end

-------------------------------------------------------------------------------
-- Simplified Chinese translations (zhCN)
-------------------------------------------------------------------------------
if GetLocale() == "zhCN" then
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s 已加载"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute 错误:|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute 警告|r: "
    L["ADDON_FIRST_RUN"] = "输入 |cFFFFFF00/qr|r 打开，或 |cFFFFFF00/qrhelp|r 查看命令。"
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
    L["MINIMAP_SHOWN"] = "小地图按钮已显示"
    L["MINIMAP_HIDDEN"] = "小地图按钮已隐藏"
    L["PRIORITY_SET_TO"] = "路径点优先级已设为 '%s'"
    L["PRIORITY_USAGE"] = "用法：/qr priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "当前优先级"

    -- UI Elements
    L["DESTINATION"] = "目的地："
    L["NO_WAYPOINT"] = "未设置路径点"
    L["REFRESH"] = "刷新"
    L["COPY_DEBUG"] = "复制调试"
    L["ZONE_INFO"] = "区域信息"
    L["INVENTORY"] = "背包"
    L["NAV"] = "导航"
    L["USE"] = "使用"
    L["CLOSE"] = "关闭"
    L["FILTER"] = "过滤："
    L["ALL"] = "全部"
    L["ITEMS"] = "物品"
    L["TOYS"] = "玩具"
    L["SPELLS"] = "法术"

    -- Status Labels
    L["STATUS_READY"] = "就绪"
    L["STATUS_ON_CD"] = "冷却中"
    L["STATUS_OWNED"] = "已拥有"
    L["STATUS_MISSING"] = "缺失"
    L["STATUS_NA"] = "不适用"

    -- Panels
    L["TELEPORT_INVENTORY"] = "传送背包"
    L["COPY_DEBUG_TITLE"] = "复制调试信息 (Ctrl+C)"

    -- Status Messages
    L["CALCULATING"] = "计算中..."
    L["SCANNING"] = "扫描中..."
    L["IN_COMBAT"] = "战斗中"
    L["CANNOT_USE_IN_COMBAT"] = "战斗中无法使用"
    L["WAYPOINT_SET"] = "已为 %s 设置路径点"
    L["NO_PATH_FOUND"] = "未找到路线"
    L["NO_DESTINATION"] = "此步骤无目的地"
    L["CANNOT_FIND_LOCATION"] = "无法找到 %s 的位置"
    L["SET_WAYPOINT_HINT"] = "设置一个路径点以计算路线"
    L["PATH_CALCULATION_ERROR"] = "路线计算错误"
    L["DESTINATION_NOT_REACHABLE"] = "当前传送方式无法到达目的地"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "调试模式已启用"
    L["DEBUG_MODE_DISABLED"] = "调试模式已禁用"
    L["FOUND_TELEPORTS"] = "发现 %d 种传送方式"
    L["UI_INITIALIZED"] = "界面已初始化"
    L["TELEPORT_PANEL_INITIALIZED"] = "传送面板已初始化"
    L["SECURE_BUTTONS_INITIALIZED"] = "安全按钮已初始化，共 %d 个"
    L["POOL_EXHAUSTED"] = "安全按钮池已耗尽（%d 个正在使用）"

    -- Summary
    L["SHOWING_TELEPORTS"] = "显示 %d 个传送 | %d 个已拥有 | %d 个就绪"
    L["ESTIMATED_TRAVEL_TIME"] = "%s 预计旅行时间"
    L["SOURCE"] = "来源"
    L["SOURCE_MAP_PIN"] = "地图标记"
    L["SOURCE_MAP_CLICK"] = "地图点击"
    L["SOURCE_QUEST"] = "任务目标"
    L["NO_ROUTE_HINT"] = "尝试其他目的地或扫描传送 (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "目标："
    L["WAYPOINT_AUTO"] = "自动"
    L["WAYPOINT_MAP_PIN"] = "地图标记"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "任务"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "选择导航路径点"
    L["NO_WAYPOINTS_AVAILABLE"] = "没有可用的路径点"

    -- Column Headers
    L["NAME"] = "名称"
    L["DESTINATION_HEADER"] = "目的地"
    L["STATUS"] = "状态"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "重新计算到路径点的路线"
    L["TOOLTIP_DEBUG"] = "复制调试信息到剪贴板"
    L["TOOLTIP_ZONE"] = "复制区域调试信息到剪贴板"
    L["TOOLTIP_TELEPORTS"] = "打开传送背包面板"
    L["TOOLTIP_NAV"] = "设置导航路径点到此目的地"
    L["TOOLTIP_USE"] = "使用此传送"

    -- Action Types
    L["ACTION_TELEPORT"] = "传送"
    L["ACTION_WALK"] = "步行"
    L["ACTION_FLY"] = "飞行"
    L["ACTION_PORTAL"] = "传送门"
    L["ACTION_HEARTHSTONE"] = "炉石"
    L["ACTION_USE_TELEPORT"] = "使用 %s 传送到 %s"
    L["ACTION_USE"] = "使用 %s"
    L["ACTION_BOAT"] = "船"
    L["ACTION_ZEPPELIN"] = "飞艇"
    L["ACTION_TRAM"] = "矿道地铁"
    L["ACTION_TRAVEL"] = "旅行"
    L["ACTION_TELEPORT_TO"] = "传送至%s"
    L["ACTION_PORTAL_TO"] = "传送门至%s"
    L["ACTION_TRAVEL_TO"] = "旅行至%s"
    L["ACTION_BOAT_TO"] = "乘船至%s"
    L["ACTION_ZEPPELIN_TO"] = "飞艇至%s"
    L["ACTION_TRAM_TO"] = "地铁至%s"
    L["ACTION_FLY_TO"] = "飞行至%s"
    L["COOLDOWN_SHORT"] = "冷却"

    -- Step Descriptions
    L["STEP_GO_TO"] = "前往 %s"
    L["STEP_GO_TO_IN_ZONE"] = "前往 %s 的 %s"
    L["STEP_TAKE_PORTAL"] = "穿过传送门前往 %s"
    L["STEP_TAKE_BOAT"] = "乘船前往 %s"
    L["STEP_TAKE_ZEPPELIN"] = "乘飞艇前往 %s"
    L["STEP_TAKE_TRAM"] = "乘矿道地铁前往 %s"
    L["STEP_TELEPORT_TO"] = "传送到 %s"

    -- Route Progress
    L["STEP_COMPLETED"] = "已完成"
    L["STEP_CURRENT"] = "当前"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "自动路径点："
    L["AUTO_WAYPOINT_ON"] = "开启（将为第一步设置 TomTom/原生路径点）"
    L["AUTO_WAYPOINT_OFF"] = "关闭（使用 WoW 内置导航）"
    L["SETTINGS_GENERAL"] = "常规"
    L["SETTINGS_NAVIGATION"] = "导航"
    L["SETTINGS_SHOW_MINIMAP"] = "显示小地图按钮"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "显示或隐藏小地图按钮"
    L["SETTINGS_AUTO_WAYPOINT"] = "自动设置第一步路径点"
    L["SETTINGS_CONSIDER_CD"] = "路线计算时考虑冷却时间"
    L["SETTINGS_CONSIDER_CD_TT"] = "在路线计算中考虑传送冷却时间"
    L["SETTINGS_AUTO_DEST"] = "追踪任务时自动显示路线"
    L["SETTINGS_AUTO_DEST_TT"] = "追踪的任务通往其他区域时打开路线窗口。已打开的路线窗口会随每个目的地更新。"
    L["SETTINGS_ROUTING"] = "路线"
    L["SETTINGS_MAX_COOLDOWN"] = "最大冷却时间（小时）"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "排除冷却时间超过此值的传送"
    L["SETTINGS_LOADING_TIME"] = "加载画面时间（秒）"
    L["SETTINGS_LOADING_TIME_TT"] = "在路线计算中为每次传送/传送门添加此秒数以计算加载画面时间。较高值优先步行。设为0忽略。"
    L["SETTINGS_APPEARANCE"] = "外观"
    L["SETTINGS_WINDOW_SCALE"] = "窗口缩放"
    L["SETTINGS_WINDOW_SCALE_TT"] = "路线和传送窗口的缩放比例 (75%-150%)"
    L["SETTINGS_DESCRIPTION"] = "以最简便、最快捷的方式到达任何目的地。"
    L["SETTINGS_FEATURES"] = "功能"
    L["SETTINGS_FEAT_ROUTING"] = "最优路线"
    L["SETTINGS_FEAT_TELEPORTS"] = "传送浏览器"
    L["SETTINGS_FEAT_MAPBUTTON"] = "世界地图按钮"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "任务追踪按钮"
    L["SETTINGS_FEAT_COLLAPSING"] = "路线折叠"
    L["SETTINGS_FEAT_AUTODEST"] = "自动目的地"
    L["SETTINGS_FEAT_POIROUTING"] = "地图点击路线"
    L["SETTINGS_FEAT_DESTGROUP"] = "目的地分组"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "左键点击：显示/隐藏路线窗口"
    L["TOOLTIP_MINIMAP_RIGHT"] = "右键点击：传送背包"
    L["TOOLTIP_MINIMAP_DRAG"] = "拖动：移动按钮"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "中键点击：快速传送"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "快速传送"
    L["MINI_PANEL_NO_TELEPORTS"] = "没有可用的传送"
    L["MINI_PANEL_SUMMON_MOUNT"] = "召唤坐骑"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "随机最爱"
    L["MINI_PANEL_VIEW_TILES"] = "卡片"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "每个传送一张卡片：大陆地图上用红色十字标出目的地。"
    L["MINI_PANEL_VIEW_TABLE"] = "地图桌"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "所有大陆摆在一张桌上，每个传送钉在目的地。"
    L["MINI_PANEL_VIEW_JOURNAL"] = "旅行日志"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "羊皮纸上的列表，每个传送附一张小地图。"
    L["MINI_PANEL_NO_FIXED_PLACE"] = "无固定地点"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "地下城与团队副本"
    L["DUNGEON_PICKER_SEARCH"] = "搜索..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "没有匹配的副本"
    L["DUNGEON_ROUTE_TO"] = "前往入口的路线"
    L["DUNGEON_ROUTE_TO_TT"] = "计算前往此地下城入口的最快路线"
    L["DUNGEON_TAG"] = "地下城"
    L["DUNGEON_RAID_TAG"] = "团队副本"
    L["DUNGEON_ENTRANCE"] = "%s 入口"
    L["EJ_ROUTE_BUTTON_TT"] = "前往此副本入口的路线"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "搜索目的地..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "当前路径点"
    L["DEST_SEARCH_CITIES"] = "城市"
    L["DEST_SEARCH_DUNGEONS"] = "地下城与团队副本"
    L["DEST_SEARCH_NO_RESULTS"] = "没有匹配的目的地"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "点击计算路线"

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "拍卖行"
    L["SERVICE_BANK"] = "银行"
    L["SERVICE_VOID_STORAGE"] = "虚空仓库"
    L["SERVICE_CRAFTING_TABLE"] = "制作台"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "最近的拍卖行"
    L["SERVICE_NEAREST_BANK"] = "最近的银行"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "最近的虚空仓库"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "最近的制作台"
    L["DEST_SEARCH_SERVICES"] = "服务"
    L["DEST_SEARCH_QUESTS"] = "追踪的任务"

    -- Errors / Hints
    L["UNKNOWN"] = "未知"
    L["UNKNOWN_VENDOR"] = "未知商人"
    L["QUEST_FALLBACK"] = "任务 #%d"
    L["TELEPORT_FALLBACK"] = "传送"
    L["NO_LIMIT"] = "无限制"
    L["WAYPOINT_DETECTION_FAILED"] = "路径点检测失败"
    L["TOOLTIP_RESCAN"] = "重新扫描背包中的传送物品"
    L["HOW_TO_OBTAIN"] = "获取方式："
    L["HINT_CHECK_TOY_VENDORS"] = "查看玩具商人、世界掉落或成就"
    L["HINT_REQUIRES_ENGINEERING"] = "需要工程学专业"
    L["HINT_CHECK_WOWHEAD"] = "在 Wowhead 查看获取详情"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "绑定位置"
    L["DEST_GARRISON"] = "要塞"
    L["DEST_GARRISON_SHIPYARD"] = "要塞船坞"
    L["DEST_CAMP_LOCATION"] = "营地位置"
    L["DEST_RANDOM"] = "随机位置"
    L["DEST_ILLIDARI_CAMP"] = "伊利达雷营地"
    L["DEST_RANDOM_NORTHREND"] = "随机诺森德位置"
    L["DEST_RANDOM_PANDARIA"] = "随机潘达利亚位置"
    L["DEST_RANDOM_DRAENOR"] = "随机德拉诺位置"
    L["DEST_RANDOM_ARGUS"] = "随机阿古斯位置"
    L["DEST_RANDOM_KUL_TIRAS"] = "随机库尔提拉斯位置"
    L["DEST_RANDOM_ZANDALAR"] = "随机赞达拉位置"
    L["DEST_RANDOM_SHADOWLANDS"] = "随机暗影界位置"
    L["DEST_RANDOM_DRAGON_ISLES"] = "随机巨龙群岛位置"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "随机卡兹阿加位置"
    L["DEST_HOMESTEAD"] = "家园"
    L["DEST_RANDOM_WORLDWIDE"] = "全球随机位置"
    L["DEST_RANDOM_NATURAL"] = "随机自然位置"
    L["DEST_RANDOM_BROKEN_ISLES"] = "随机破碎群岛魔网线"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "军团引导任务线奖励"
    L["ACQ_WOD_INTRO"] = "德拉诺之王引导任务线奖励"
    L["ACQ_KYRIAN"] = "格里恩盟约功能"
    L["ACQ_VENTHYR"] = "温西尔盟约功能"
    L["ACQ_NIGHT_FAE"] = "法夜盟约功能"
    L["ACQ_NECROLORD"] = "通灵领主盟约功能"
    L["ACQ_ARGENT_TOURNAMENT"] = "银色北伐军崇拜 + 银色锦标赛阵营勇士"
    L["ACQ_HELLSCREAMS_REACH"] = "地狱咆哮之手崇拜（托尔巴拉德日常）"
    L["ACQ_BARADINS_WARDENS"] = "巴拉丁典狱官崇拜（托尔巴拉德日常）"
    L["ACQ_KARAZHAN_OPERA"] = "卡拉赞歌剧院大灰狼掉落"
    L["ACQ_ICC_LK25"] = "冰冠堡垒英雄巫妖王25人掉落"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "当前无法获取"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "无法获取"
    L["ACQUISITION_REPUTATION_MIN"] = "%s：需要至少 %g 点声望"
    L["ACQUISITION_REPUTATION_MAX"] = "%s：声望须低于 %g"
    L["ACQUISITION_RENOWN_MIN"] = "%s：需要达到名望 %g 级"
    L["ACQUISITION_FACTION_FALLBACK"] = "阵营 %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "根据 ALL THE THINGS 的记录，目前已无法通过所列来源获取此传送。已经学会的传送仍可使用。"
    L["REQ_REPUTATION"] = "声望"
    L["REQ_QUEST"] = "任务"
    L["REQ_ACHIEVEMENT"] = "成就"
    L["REQ_COMPLETE"] = "已完成"
    L["REQ_IN_PROGRESS"] = "进行中"
    L["REQ_NOT_STARTED"] = "未开始"
    L["REQ_CURRENT"] = "当前"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "按目的地分组"
    L["GROUP_BY_DEST_TT"] = "按目的地区域对传送进行分组"
    L["TELEPORTS_COUNT"] = "%d 个传送"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "玩具收藏（账号共享）"
    L["LOC_IN_BAGS"] = "在背包中（背包 %d，格 %d）"
    L["LOC_IN_BANK_MAIN"] = "在银行（主栏）"
    L["LOC_IN_BANK_BAG"] = "在银行（背包 %d）"
    L["LOC_BANK_OR_BAGS"] = "位置：银行或背包（前往银行查看）"
    L["LOC_VENDOR"] = "商人："
    L["LOC_LOCATION"] = "位置："

    -- Availability filter
    L["AVAIL_ALL"] = "显示全部"
    L["AVAIL_USABLE"] = "立即可用"
    L["AVAIL_OBTAINABLE"] = "可获取"
    L["AVAIL_FILTER_TT"] = "切换过滤：全部 / 立即可用（就绪且拥有）/ 可获取（已拥有+可获取，排除阵营/职业限制）"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - 路线窗口 | /qrteleports - 背包 | /qrtest graph - 运行测试"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "使用图标按钮"
    L["SETTINGS_ICON_BUTTONS_TT"] = "用图标替换按钮上的文字标签，使界面更紧凑"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "诊断记录（用于错误报告）"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "在 SavedVariables 中详细记录窗口打开、路点变化、任务和旅行事件。在 /reload 或登出时写入；使用 scripts/export_trace.py 导出。默认关闭。"
    L["SETTINGS_ZONE_SURVEY"] = "区域调查（记录区域切换）"
    L["SETTINGS_ZONE_SURVEY_TT"] = "每次切换区域时，记录你到达的地图以及从哪里来（步行、飞行或经过载入画面）。仅保存在本地的 SavedVariables 中，不会发送到任何地方。默认关闭。"
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute：区域调查现在默认关闭。如需开启，请在 选项 > 插件 > QuickRoute 中勾选，或输入 /qrsurvey on。已记录的数据会保留。"
    L["SETTINGS_DATA_COLLECTION"] = "旅行观察（仅本地）"
    L["SETTINGS_DATA_COLLECTION_TT"] = "记录传送落点、未知传送、无结果的路线、步骤耗时、被拒绝的步骤和路线计算耗时。区域调查有单独的设置。数据只保存在本机的 SavedVariables 文件中，不会发送到任何地方。/qrdata 显示数量。默认关闭。"
    L["DATA_COLLECTION_ON"] = "旅行观察已开启。数据只保存在本机的 SavedVariables 文件中，不会发送到任何地方。"
    L["DATA_COLLECTION_OFF"] = "旅行观察已关闭。"
    L["DATA_COLLECTION_CLEARED"] = "旅行观察已清除。"
    L["DATA_COLLECTION_COUNTS"] = "传送落点 %d，未知传送 %d，无结果路线 %d，步骤耗时 %d，被拒绝步骤 %d，计算耗时 %d，无已知商人的货币 %d，被拒绝的传送使用 %d。/qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "旅行观察"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "旅行观察：%d 条新记录"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute：保存记录的数据"
    L["SAVE_REMINDER_ACTIVE"] = "正在记录：%s"
    L["SAVE_REMINDER_TRACE_NAME"] = "诊断记录"
    L["SAVE_REMINDER_SURVEY_NAME"] = "区域调查"
    L["SAVE_REMINDER_WHY"] = "魔兽世界只在 /reload 或登出时把插件数据写入磁盘。崩溃或断线会丢失此后记录的所有内容。"
    L["SAVE_REMINDER_UNSAVED"] = "未保存：%d 条"
    L["SAVE_REMINDER_TRACE_FILL"] = "自上次保存后的诊断缓冲区：%d%%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d / %d 条，%d / %d KB"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "达到 100% 时，未保存的条目会丢失。"
    L["SAVE_REMINDER_SURVEY_NEW"] = "区域调查：%d 次新穿越"
    L["SAVE_REMINDER_RELOAD"] = "立即重载"
    L["SAVE_REMINDER_CLOSE"] = "关闭"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute：战斗中无法重载，请在战斗后重载。"
    L["SETTINGS_SAVE_REMINDER"] = "提醒保存记录的数据"
    L["SETTINGS_SAVE_REMINDER_TT"] = "诊断记录、区域调查或旅行观察记录期间，不时提示重载，使数据写入磁盘。战斗、飞行、载入画面或副本中从不提示。"
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "保存提醒间隔（分钟）"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "两次提醒之间的分钟数"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "提醒自动关闭（秒）"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "无操作达到此秒数后提醒自动关闭"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "左键点击：使用传送"
    L["MAP_BTN_RIGHT_CLICK"] = "右键点击：显示路线"
    L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+右键点击地图：路线到目的地"
    L["QUEST_TRACK_HINT"] = "Shift+点击任务：规划路线到目标"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "此区域无传送"
    L["SIDEBAR_COLLAPSE_TT"] = "点击折叠/展开"

    -- Main frame tabs
    L["TAB_ROUTE"] = "路线"
    L["TAB_TELEPORTS"] = "传送"
    L["FILTER_OPTIONS"] = "筛选选项"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "截图已保存至Screenshots文件夹"
    L["SCREENSHOT_COMBAT"] = "战斗中无法截图"
    L["SCREENSHOT_CYCLING"] = "正在循环面板截图..."
    L["SCREENSHOT_DONE"] = "所有截图已完成！"
end

-------------------------------------------------------------------------------
-- Traditional Chinese translations (zhTW)
-------------------------------------------------------------------------------
if GetLocale() == "zhTW" then
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s 已載入"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute 錯誤:|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute 警告|r: "
    L["ADDON_FIRST_RUN"] = "輸入 |cFFFFFF00/qr|r 開啟，或 |cFFFFFF00/qrhelp|r 查看指令。"
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
    L["MINIMAP_SHOWN"] = "小地圖按鈕已顯示"
    L["MINIMAP_HIDDEN"] = "小地圖按鈕已隱藏"
    L["PRIORITY_SET_TO"] = "路徑點優先級已設為 '%s'"
    L["PRIORITY_USAGE"] = "用法：/qr priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "目前優先級"

    -- UI Elements
    L["DESTINATION"] = "目的地："
    L["NO_WAYPOINT"] = "未設定路徑點"
    L["REFRESH"] = "重新整理"
    L["COPY_DEBUG"] = "複製偵錯"
    L["ZONE_INFO"] = "區域資訊"
    L["INVENTORY"] = "背包"
    L["NAV"] = "導航"
    L["USE"] = "使用"
    L["CLOSE"] = "關閉"
    L["FILTER"] = "篩選："
    L["ALL"] = "全部"
    L["ITEMS"] = "物品"
    L["TOYS"] = "玩具"
    L["SPELLS"] = "法術"

    -- Status Labels
    L["STATUS_READY"] = "就緒"
    L["STATUS_ON_CD"] = "冷卻中"
    L["STATUS_OWNED"] = "已擁有"
    L["STATUS_MISSING"] = "缺少"
    L["STATUS_NA"] = "不適用"

    -- Panels
    L["TELEPORT_INVENTORY"] = "傳送背包"
    L["COPY_DEBUG_TITLE"] = "複製偵錯資訊 (Ctrl+C)"

    -- Status Messages
    L["CALCULATING"] = "計算中..."
    L["SCANNING"] = "掃描中..."
    L["IN_COMBAT"] = "戰鬥中"
    L["CANNOT_USE_IN_COMBAT"] = "戰鬥中無法使用"
    L["WAYPOINT_SET"] = "已為 %s 設定路徑點"
    L["NO_PATH_FOUND"] = "未找到路線"
    L["NO_DESTINATION"] = "此步驟無目的地"
    L["CANNOT_FIND_LOCATION"] = "無法找到 %s 的位置"
    L["SET_WAYPOINT_HINT"] = "設定一個路徑點以計算路線"
    L["PATH_CALCULATION_ERROR"] = "路線計算錯誤"
    L["DESTINATION_NOT_REACHABLE"] = "目前的傳送方式無法到達目的地"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "偵錯模式已啟用"
    L["DEBUG_MODE_DISABLED"] = "偵錯模式已停用"
    L["FOUND_TELEPORTS"] = "發現 %d 種傳送方式"
    L["UI_INITIALIZED"] = "介面已初始化"
    L["TELEPORT_PANEL_INITIALIZED"] = "傳送面板已初始化"
    L["SECURE_BUTTONS_INITIALIZED"] = "安全按鈕已初始化，共 %d 個"
    L["POOL_EXHAUSTED"] = "安全按鈕池已耗盡（%d 個正在使用）"

    -- Summary
    L["SHOWING_TELEPORTS"] = "顯示 %d 個傳送 | %d 個已擁有 | %d 個就緒"
    L["ESTIMATED_TRAVEL_TIME"] = "%s 預估旅行時間"
    L["SOURCE"] = "來源"
    L["SOURCE_MAP_PIN"] = "地圖標記"
    L["SOURCE_MAP_CLICK"] = "地圖點擊"
    L["SOURCE_QUEST"] = "任務目標"
    L["NO_ROUTE_HINT"] = "嘗試其他目的地或掃描傳送 (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "目標："
    L["WAYPOINT_AUTO"] = "自動"
    L["WAYPOINT_MAP_PIN"] = "地圖標記"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "任務"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "選擇導航路徑點"
    L["NO_WAYPOINTS_AVAILABLE"] = "沒有可用的路徑點"

    -- Column Headers
    L["NAME"] = "名稱"
    L["DESTINATION_HEADER"] = "目的地"
    L["STATUS"] = "狀態"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "重新計算到路徑點的路線"
    L["TOOLTIP_DEBUG"] = "複製偵錯資訊到剪貼簿"
    L["TOOLTIP_ZONE"] = "複製區域偵錯資訊到剪貼簿"
    L["TOOLTIP_TELEPORTS"] = "開啟傳送背包面板"
    L["TOOLTIP_NAV"] = "設定導航路徑點到此目的地"
    L["TOOLTIP_USE"] = "使用此傳送"

    -- Action Types
    L["ACTION_TELEPORT"] = "傳送"
    L["ACTION_WALK"] = "步行"
    L["ACTION_FLY"] = "飛行"
    L["ACTION_PORTAL"] = "傳送門"
    L["ACTION_HEARTHSTONE"] = "爐石"
    L["ACTION_USE_TELEPORT"] = "使用 %s 傳送到 %s"
    L["ACTION_USE"] = "使用 %s"
    L["ACTION_BOAT"] = "船"
    L["ACTION_ZEPPELIN"] = "飛艇"
    L["ACTION_TRAM"] = "乘坐地鐵"
    L["ACTION_TRAVEL"] = "旅行"
    L["ACTION_TELEPORT_TO"] = "傳送至%s"
    L["ACTION_PORTAL_TO"] = "傳送門至%s"
    L["ACTION_TRAVEL_TO"] = "旅行至%s"
    L["ACTION_BOAT_TO"] = "乘船至%s"
    L["ACTION_ZEPPELIN_TO"] = "飛艇至%s"
    L["ACTION_TRAM_TO"] = "地鐵至%s"
    L["ACTION_FLY_TO"] = "飛行至%s"
    L["COOLDOWN_SHORT"] = "冷卻"

    -- Step Descriptions
    L["STEP_GO_TO"] = "前往 %s"
    L["STEP_GO_TO_IN_ZONE"] = "前往 %s 的 %s"
    L["STEP_TAKE_PORTAL"] = "穿過傳送門前往 %s"
    L["STEP_TAKE_BOAT"] = "搭船前往 %s"
    L["STEP_TAKE_ZEPPELIN"] = "搭飛船前往 %s"
    L["STEP_TAKE_TRAM"] = "搭乘乘礦道地鐵前往 %s"
    L["STEP_TELEPORT_TO"] = "傳送到 %s"

    -- Route Progress
    L["STEP_COMPLETED"] = "已完成"
    L["STEP_CURRENT"] = "目前"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "自動路徑點："
    L["AUTO_WAYPOINT_ON"] = "開啟（將為第一步設定 TomTom/原生路徑點）"
    L["AUTO_WAYPOINT_OFF"] = "關閉（使用 WoW 內建導航）"
    L["SETTINGS_GENERAL"] = "一般"
    L["SETTINGS_NAVIGATION"] = "導航"
    L["SETTINGS_SHOW_MINIMAP"] = "顯示小地圖按鈕"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "顯示或隱藏小地圖按鈕"
    L["SETTINGS_AUTO_WAYPOINT"] = "自動設定第一步路徑點"
    L["SETTINGS_CONSIDER_CD"] = "路線計算時考慮冷卻時間"
    L["SETTINGS_CONSIDER_CD_TT"] = "在路線計算中考慮傳送冷卻時間"
    L["SETTINGS_AUTO_DEST"] = "追蹤任務時自動顯示路線"
    L["SETTINGS_AUTO_DEST_TT"] = "追蹤的任務通往其他區域時開啟路線視窗。已開啟的路線視窗會隨每個目的地更新。"
    L["SETTINGS_ROUTING"] = "路線"
    L["SETTINGS_MAX_COOLDOWN"] = "最大冷卻時間（小時）"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "排除冷卻時間超過此值的傳送"
    L["SETTINGS_LOADING_TIME"] = "載入畫面時間（秒）"
    L["SETTINGS_LOADING_TIME_TT"] = "在路線計算中為每次傳送/傳送門添加此秒數以計算載入畫面時間。較高值優先步行。設為0忽略。"
    L["SETTINGS_APPEARANCE"] = "外觀"
    L["SETTINGS_WINDOW_SCALE"] = "視窗縮放"
    L["SETTINGS_WINDOW_SCALE_TT"] = "路線和傳送視窗的縮放比例 (75%-150%)"
    L["SETTINGS_DESCRIPTION"] = "以最簡便、最快捷的方式到達任何目的地。"
    L["SETTINGS_FEATURES"] = "功能"
    L["SETTINGS_FEAT_ROUTING"] = "最佳路線"
    L["SETTINGS_FEAT_TELEPORTS"] = "傳送瀏覽器"
    L["SETTINGS_FEAT_MAPBUTTON"] = "世界地圖按鈕"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "任務追蹤按鈕"
    L["SETTINGS_FEAT_COLLAPSING"] = "路線摺疊"
    L["SETTINGS_FEAT_AUTODEST"] = "自動目的地"
    L["SETTINGS_FEAT_POIROUTING"] = "地圖點擊路線"
    L["SETTINGS_FEAT_DESTGROUP"] = "目的地分組"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "左鍵點擊：顯示/隱藏路線視窗"
    L["TOOLTIP_MINIMAP_RIGHT"] = "右鍵點擊：傳送背包"
    L["TOOLTIP_MINIMAP_DRAG"] = "拖曳：移動按鈕"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "中鍵點擊：快速傳送"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "快速傳送"
    L["MINI_PANEL_NO_TELEPORTS"] = "沒有可用的傳送"
    L["MINI_PANEL_SUMMON_MOUNT"] = "召喚坐騎"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "隨機最愛"
    L["MINI_PANEL_VIEW_TILES"] = "卡片"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "每個傳送一張卡片：大陸地圖上以紅色十字標出目的地。"
    L["MINI_PANEL_VIEW_TABLE"] = "地圖桌"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "所有大陸擺在一張桌上，每個傳送釘在目的地。"
    L["MINI_PANEL_VIEW_JOURNAL"] = "旅行日誌"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "羊皮紙上的清單，每個傳送附一張小地圖。"
    L["MINI_PANEL_NO_FIXED_PLACE"] = "無固定地點"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "地城與團隊副本"
    L["DUNGEON_PICKER_SEARCH"] = "搜尋..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "沒有符合的副本"
    L["DUNGEON_ROUTE_TO"] = "前往入口的路線"
    L["DUNGEON_ROUTE_TO_TT"] = "計算前往此地城入口的最快路線"
    L["DUNGEON_TAG"] = "地城"
    L["DUNGEON_RAID_TAG"] = "團隊副本"
    L["DUNGEON_ENTRANCE"] = "%s 入口"
    L["EJ_ROUTE_BUTTON_TT"] = "前往此副本入口的路線"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "搜尋目的地..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "目前路徑點"
    L["DEST_SEARCH_CITIES"] = "城市"
    L["DEST_SEARCH_DUNGEONS"] = "地城與團隊副本"
    L["DEST_SEARCH_NO_RESULTS"] = "沒有匹配的目的地"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "點擊計算路線"

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "拍賣場"
    L["SERVICE_BANK"] = "銀行"
    L["SERVICE_VOID_STORAGE"] = "虛空倉庫"
    L["SERVICE_CRAFTING_TABLE"] = "製作檯"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "最近的拍賣場"
    L["SERVICE_NEAREST_BANK"] = "最近的銀行"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "最近的虛空倉庫"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "最近的製作檯"
    L["DEST_SEARCH_SERVICES"] = "服務"
    L["DEST_SEARCH_QUESTS"] = "追蹤的任務"

    -- Errors / Hints
    L["UNKNOWN"] = "未知"
    L["UNKNOWN_VENDOR"] = "未知商人"
    L["QUEST_FALLBACK"] = "任務 #%d"
    L["TELEPORT_FALLBACK"] = "傳送"
    L["NO_LIMIT"] = "無限制"
    L["WAYPOINT_DETECTION_FAILED"] = "路徑點偵測失敗"
    L["TOOLTIP_RESCAN"] = "重新掃描背包中的傳送物品"
    L["HOW_TO_OBTAIN"] = "取得方式："
    L["HINT_CHECK_TOY_VENDORS"] = "查看玩具商人、世界掉落或成就"
    L["HINT_REQUIRES_ENGINEERING"] = "需要工程學專業"
    L["HINT_CHECK_WOWHEAD"] = "在 Wowhead 查看取得詳情"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "綁定位置"
    L["DEST_GARRISON"] = "要塞"
    L["DEST_GARRISON_SHIPYARD"] = "要塞船塢"
    L["DEST_CAMP_LOCATION"] = "營地位置"
    L["DEST_RANDOM"] = "隨機位置"
    L["DEST_ILLIDARI_CAMP"] = "伊利達瑞營地"
    L["DEST_RANDOM_NORTHREND"] = "隨機北裂境位置"
    L["DEST_RANDOM_PANDARIA"] = "隨機潘達利亞位置"
    L["DEST_RANDOM_DRAENOR"] = "隨機德拉諾位置"
    L["DEST_RANDOM_ARGUS"] = "隨機阿古斯位置"
    L["DEST_RANDOM_KUL_TIRAS"] = "隨機庫爾提拉斯位置"
    L["DEST_RANDOM_ZANDALAR"] = "隨機贊達拉位置"
    L["DEST_RANDOM_SHADOWLANDS"] = "隨機暗影界位置"
    L["DEST_RANDOM_DRAGON_ISLES"] = "隨機巨龍群島位置"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "隨機卡茲阿加位置"
    L["DEST_HOMESTEAD"] = "家園"
    L["DEST_RANDOM_WORLDWIDE"] = "全球隨機位置"
    L["DEST_RANDOM_NATURAL"] = "隨機自然位置"
    L["DEST_RANDOM_BROKEN_ISLES"] = "隨機破碎群島魔網線"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "軍臨天下引導任務線獎勵"
    L["ACQ_WOD_INTRO"] = "德拉諾之霸引導任務線獎勵"
    L["ACQ_KYRIAN"] = "琪瑞安盟約功能"
    L["ACQ_VENTHYR"] = "汎希爾盟約功能"
    L["ACQ_NIGHT_FAE"] = "暗夜妖精盟約功能"
    L["ACQ_NECROLORD"] = "死靈領主盟約功能"
    L["ACQ_ARGENT_TOURNAMENT"] = "銀白十字軍崇拜 + 銀白聯賽陣營勇士"
    L["ACQ_HELLSCREAMS_REACH"] = "地獄吼先鋒崇拜（托爾巴拉德日常）"
    L["ACQ_BARADINS_WARDENS"] = "巴拉丁鐵衛崇拜（托爾巴拉德日常）"
    L["ACQ_KARAZHAN_OPERA"] = "卡拉贊歌劇院大野狼掉落"
    L["ACQ_ICC_LK25"] = "冰冠城塞英雄巫妖王25人掉落"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "目前無法取得"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "無法取得"
    L["ACQUISITION_REPUTATION_MIN"] = "%s：需要至少 %g 點聲望"
    L["ACQUISITION_REPUTATION_MAX"] = "%s：聲望須低於 %g"
    L["ACQUISITION_RENOWN_MIN"] = "%s：需要達到名望 %g 級"
    L["ACQUISITION_FACTION_FALLBACK"] = "陣營 %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "根據 ALL THE THINGS 的紀錄，目前已無法透過所列來源取得此傳送。已經學會的傳送仍可使用。"
    L["REQ_REPUTATION"] = "聲望"
    L["REQ_QUEST"] = "任務"
    L["REQ_ACHIEVEMENT"] = "成就"
    L["REQ_COMPLETE"] = "已完成"
    L["REQ_IN_PROGRESS"] = "進行中"
    L["REQ_NOT_STARTED"] = "未開始"
    L["REQ_CURRENT"] = "目前"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "按目的地分組"
    L["GROUP_BY_DEST_TT"] = "按目的地區域對傳送進行分組"
    L["TELEPORTS_COUNT"] = "%d 個傳送"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "玩具收藏（帳號共享）"
    L["LOC_IN_BAGS"] = "在背包中（背包 %d，格 %d）"
    L["LOC_IN_BANK_MAIN"] = "在銀行（主欄）"
    L["LOC_IN_BANK_BAG"] = "在銀行（背包 %d）"
    L["LOC_BANK_OR_BAGS"] = "位置：銀行或背包（前往銀行查看）"
    L["LOC_VENDOR"] = "商人："
    L["LOC_LOCATION"] = "位置："

    -- Availability filter
    L["AVAIL_ALL"] = "顯示全部"
    L["AVAIL_USABLE"] = "立即可用"
    L["AVAIL_OBTAINABLE"] = "可取得"
    L["AVAIL_FILTER_TT"] = "切換篩選：全部 / 立即可用（就緒且擁有）/ 可取得（已擁有+可取得，排除陣營/職業限制）"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - 路線視窗 | /qrteleports - 背包 | /qrtest graph - 執行測試"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "使用圖示按鈕"
    L["SETTINGS_ICON_BUTTONS_TT"] = "用圖示取代按鈕上的文字標籤，使介面更緊湊"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "診斷記錄（用於錯誤回報）"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "在 SavedVariables 中詳細記錄視窗開啟、路徑點變更、任務與旅行事件。於 /reload 或登出時寫入；使用 scripts/export_trace.py 匯出。預設關閉。"
    L["SETTINGS_ZONE_SURVEY"] = "區域調查（記錄區域切換）"
    L["SETTINGS_ZONE_SURVEY_TT"] = "每次切換區域時，記錄你到達的地圖以及從哪裡來（步行、飛行或經過讀取畫面）。僅儲存在本機的 SavedVariables 中，不會傳送到任何地方。預設關閉。"
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute：區域調查現在預設關閉。如需開啟，請在 選項 > 插件 > QuickRoute 中勾選，或輸入 /qrsurvey on。已記錄的資料會保留。"
    L["SETTINGS_DATA_COLLECTION"] = "旅行觀察（僅本機）"
    L["SETTINGS_DATA_COLLECTION_TT"] = "記錄傳送落點、未知傳送、無結果的路線、步驟耗時、被拒絕的步驟和路線計算耗時。區域調查有獨立的設定。資料只儲存在本機的 SavedVariables 檔案中，不會傳送到任何地方。/qrdata 顯示數量。預設關閉。"
    L["DATA_COLLECTION_ON"] = "旅行觀察已開啟。資料只儲存在本機的 SavedVariables 檔案中，不會傳送到任何地方。"
    L["DATA_COLLECTION_OFF"] = "旅行觀察已關閉。"
    L["DATA_COLLECTION_CLEARED"] = "旅行觀察已清除。"
    L["DATA_COLLECTION_COUNTS"] = "傳送落點 %d，未知傳送 %d，無結果路線 %d，步驟耗時 %d，被拒絕步驟 %d，計算耗時 %d，無已知商人的貨幣 %d，被拒絕的傳送使用 %d。/qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "旅行觀察"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "旅行觀察：%d 筆新記錄"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute：儲存記錄的資料"
    L["SAVE_REMINDER_ACTIVE"] = "正在記錄：%s"
    L["SAVE_REMINDER_TRACE_NAME"] = "診斷記錄"
    L["SAVE_REMINDER_SURVEY_NAME"] = "區域調查"
    L["SAVE_REMINDER_WHY"] = "魔獸世界只在 /reload 或登出時把插件資料寫入磁碟。當機或斷線會遺失此後記錄的所有內容。"
    L["SAVE_REMINDER_UNSAVED"] = "未儲存：%d 筆"
    L["SAVE_REMINDER_TRACE_FILL"] = "自上次儲存後的診斷緩衝區：%d%%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d / %d 筆，%d / %d KB"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "達到 100% 時，未儲存的項目會遺失。"
    L["SAVE_REMINDER_SURVEY_NEW"] = "區域調查：%d 次新穿越"
    L["SAVE_REMINDER_RELOAD"] = "立即重載"
    L["SAVE_REMINDER_CLOSE"] = "關閉"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute：戰鬥中無法重載，請在戰鬥後重載。"
    L["SETTINGS_SAVE_REMINDER"] = "提醒儲存記錄的資料"
    L["SETTINGS_SAVE_REMINDER_TT"] = "診斷記錄、區域調查或旅行觀察記錄期間，不時提示重載，讓資料寫入磁碟。戰鬥、飛行、讀取畫面或副本中從不提示。"
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "儲存提醒間隔（分鐘）"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "兩次提醒之間的分鐘數"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "提醒自動關閉（秒）"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "無操作達到此秒數後提醒自動關閉"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "左鍵點擊：使用傳送"
    L["MAP_BTN_RIGHT_CLICK"] = "右鍵點擊：顯示路線"
    L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+右鍵點擊地圖：路線到目的地"
    L["QUEST_TRACK_HINT"] = "Shift+點擊任務：規劃路線到目標"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "此區域無傳送"
    L["SIDEBAR_COLLAPSE_TT"] = "點擊摺疊/展開"

    -- Main frame tabs
    L["TAB_ROUTE"] = "路線"
    L["TAB_TELEPORTS"] = "傳送"
    L["FILTER_OPTIONS"] = "篩選選項"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "截圖已儲存至Screenshots資料夾"
    L["SCREENSHOT_COMBAT"] = "戰鬥中無法截圖"
    L["SCREENSHOT_CYCLING"] = "正在循環面板截圖..."
    L["SCREENSHOT_DONE"] = "所有截圖已完成！"
end

-------------------------------------------------------------------------------
-- Italian translations (itIT)
-------------------------------------------------------------------------------
if GetLocale() == "itIT" then
    -- General
    L["ADDON_TITLE"] = "QuickRoute"
    L["ADDON_LOADED"] = "|cFF00FF00QuickRoute|r v%s caricato"
    L["ERROR_PREFIX"] = "|cFFFF0000QuickRoute ERRORE:|r "
    L["WARNING_PREFIX"] = "|cFFFF6600QuickRoute ATTENZIONE|r: "
    L["ADDON_FIRST_RUN"] = "Digita |cFFFFFF00/qr|r per aprire o |cFFFFFF00/qrhelp|r per i comandi."
    L["DEBUG_PREFIX"] = "|cFF00FF00QuickRoute|r: "
    L["MINIMAP_SHOWN"] = "Pulsante minimappa mostrato"
    L["MINIMAP_HIDDEN"] = "Pulsante minimappa nascosto"
    L["PRIORITY_SET_TO"] = "Priorità waypoint impostata su '%s'"
    L["PRIORITY_USAGE"] = "Utilizzo: /qr priority mappin|quest|tomtom"
    L["PRIORITY_CURRENT"] = "Priorità attuale"

    -- UI Elements
    L["DESTINATION"] = "Destinazione:"
    L["NO_WAYPOINT"] = "Nessun punto di riferimento impostato"
    L["REFRESH"] = "Aggiorna"
    L["COPY_DEBUG"] = "Copia Debug"
    L["ZONE_INFO"] = "Info Zona"
    L["INVENTORY"] = "Inventario"
    L["NAV"] = "Nav"
    L["USE"] = "Usa"
    L["CLOSE"] = "Chiudi"
    L["FILTER"] = "Filtro:"
    L["ALL"] = "Tutti"
    L["ITEMS"] = "Oggetti"
    L["TOYS"] = "Giocattoli"
    L["SPELLS"] = "Incantesimi"

    -- Status Labels
    L["STATUS_READY"] = "PRONTO"
    L["STATUS_ON_CD"] = "IN RIC"
    L["STATUS_OWNED"] = "POSSEDUTO"
    L["STATUS_MISSING"] = "MANCANTE"
    L["STATUS_NA"] = "N/D"

    -- Panels
    L["TELEPORT_INVENTORY"] = "Inventario teletrasporto"
    L["COPY_DEBUG_TITLE"] = "Copia info di debug (Ctrl+C)"

    -- Status Messages
    L["CALCULATING"] = "Calcolo in corso..."
    L["SCANNING"] = "Scansione..."
    L["IN_COMBAT"] = "In combattimento"
    L["CANNOT_USE_IN_COMBAT"] = "Non utilizzabile in combattimento"
    L["WAYPOINT_SET"] = "Punto di riferimento impostato per %s"
    L["NO_PATH_FOUND"] = "Nessun percorso trovato"
    L["NO_DESTINATION"] = "Nessuna destinazione per questo passaggio"
    L["CANNOT_FIND_LOCATION"] = "Impossibile trovare la posizione di %s"
    L["SET_WAYPOINT_HINT"] = "Imposta un punto di riferimento per calcolare il percorso"
    L["PATH_CALCULATION_ERROR"] = "Errore nel calcolo del percorso"
    L["DESTINATION_NOT_REACHABLE"] = "Destinazione non raggiungibile con i teletrasporti attuali"

    -- Debug
    L["DEBUG_MODE_ENABLED"] = "Modalità debug attivata"
    L["DEBUG_MODE_DISABLED"] = "Modalità debug disattivata"
    L["FOUND_TELEPORTS"] = "%d metodi di teletrasporto trovati"
    L["UI_INITIALIZED"] = "Interfaccia inizializzata"
    L["TELEPORT_PANEL_INITIALIZED"] = "Pannello teletrasporto inizializzato"
    L["SECURE_BUTTONS_INITIALIZED"] = "Pulsanti sicuri inizializzati con %d pulsanti"
    L["POOL_EXHAUSTED"] = "Pool di pulsanti sicuri esaurito (%d pulsanti in uso)"

    -- Summary
    L["SHOWING_TELEPORTS"] = "%d teletrasporti mostrati | %d posseduti | %d pronti"
    L["ESTIMATED_TRAVEL_TIME"] = "%s tempo di viaggio stimato"
    L["SOURCE"] = "Fonte"
    L["SOURCE_MAP_PIN"] = "Segnaposto mappa"
    L["SOURCE_MAP_CLICK"] = "Clic sulla mappa"
    L["SOURCE_QUEST"] = "Obiettivo missione"
    L["NO_ROUTE_HINT"] = "Prova un'altra destinazione o scansiona i teletrasporti (/qrinv)"

    -- Waypoint Source Selector
    L["WAYPOINT_SOURCE"] = "Obiettivo:"
    L["WAYPOINT_AUTO"] = "Auto"
    L["WAYPOINT_MAP_PIN"] = "Segnaposto"
    L["WAYPOINT_TOMTOM"] = "TomTom"
    L["WAYPOINT_QUEST"] = "Missione"
    L["TOOLTIP_WAYPOINT_SOURCE"] = "Seleziona il punto di riferimento per la navigazione"
    L["NO_WAYPOINTS_AVAILABLE"] = "Nessun punto di riferimento disponibile"

    -- Column Headers
    L["NAME"] = "Nome"
    L["DESTINATION_HEADER"] = "Destinazione"
    L["STATUS"] = "Stato"

    -- Tooltips
    L["TOOLTIP_REFRESH"] = "Ricalcola il percorso verso il punto di riferimento"
    L["TOOLTIP_DEBUG"] = "Copia le informazioni di debug negli appunti"
    L["TOOLTIP_ZONE"] = "Copia le informazioni della zona negli appunti"
    L["TOOLTIP_TELEPORTS"] = "Apri il pannello inventario teletrasporto"
    L["TOOLTIP_NAV"] = "Imposta un punto di navigazione verso questa destinazione"
    L["TOOLTIP_USE"] = "Usa questo teletrasporto"

    -- Action Types
    L["ACTION_TELEPORT"] = "Teletrasporto"
    L["ACTION_WALK"] = "Cammina"
    L["ACTION_FLY"] = "Vola"
    L["ACTION_PORTAL"] = "Portale"
    L["ACTION_HEARTHSTONE"] = "Pietra del ritorno"
    L["ACTION_USE_TELEPORT"] = "Usa %s per teletrasportarti a %s"
    L["ACTION_USE"] = "Usa %s"
    L["ACTION_BOAT"] = "Nave"
    L["ACTION_ZEPPELIN"] = "Zeppelin"
    L["ACTION_TRAM"] = "Tram"
    L["ACTION_TRAVEL"] = "Viaggio"
    L["ACTION_TELEPORT_TO"] = "Teletrasporto a %s"
    L["ACTION_PORTAL_TO"] = "Portale per %s"
    L["ACTION_TRAVEL_TO"] = "Viaggio a %s"
    L["ACTION_BOAT_TO"] = "Nave per %s"
    L["ACTION_ZEPPELIN_TO"] = "Zeppelin per %s"
    L["ACTION_TRAM_TO"] = "Tram per %s"
    L["ACTION_FLY_TO"] = "Volo per %s"
    L["COOLDOWN_SHORT"] = "RIC"

    -- Step Descriptions
    L["STEP_GO_TO"] = "Vai a %s"
    L["STEP_GO_TO_IN_ZONE"] = "Vai a %s in %s"
    L["STEP_TAKE_PORTAL"] = "Prendi il portale per %s"
    L["STEP_TAKE_BOAT"] = "Prendi la nave per %s"
    L["STEP_TAKE_ZEPPELIN"] = "Prendi lo zeppelin per %s"
    L["STEP_TAKE_TRAM"] = "Prendi il Tram Sotterraneo per %s"
    L["STEP_TELEPORT_TO"] = "Teletrasportati a %s"

    -- Route Progress
    L["STEP_COMPLETED"] = "completato"
    L["STEP_CURRENT"] = "attuale"

    -- Settings
    L["AUTO_WAYPOINT_TOGGLE"] = "Punto auto: "
    L["AUTO_WAYPOINT_ON"] = "ATTIVO (imposterà punto TomTom/nativo per il primo passo)"
    L["AUTO_WAYPOINT_OFF"] = "DISATTIVO (navigazione integrata di WoW)"
    L["SETTINGS_GENERAL"] = "Generale"
    L["SETTINGS_NAVIGATION"] = "Navigazione"
    L["SETTINGS_SHOW_MINIMAP"] = "Mostra pulsante minimappa"
    L["SETTINGS_SHOW_MINIMAP_TT"] = "Mostra o nascondi il pulsante della minimappa"
    L["SETTINGS_AUTO_WAYPOINT"] = "Imposta automaticamente il punto per il primo passo"
    L["SETTINGS_CONSIDER_CD"] = "Considera i tempi di ricarica nel percorso"
    L["SETTINGS_CONSIDER_CD_TT"] = "Includere i tempi di ricarica dei teletrasporti nel calcolo del percorso"
    L["SETTINGS_AUTO_DEST"] = "Mostra percorso auto al tracciamento missioni"
    L["SETTINGS_AUTO_DEST_TT"] = "Apre la finestra del percorso quando una missione tracciata porta in un'altra zona. Una finestra già aperta viene aggiornata per ogni destinazione."
    L["SETTINGS_ROUTING"] = "Calcolo percorso"
    L["SETTINGS_MAX_COOLDOWN"] = "Ricarica massima (ore)"
    L["SETTINGS_MAX_COOLDOWN_TT"] = "Escludi teletrasporti con ricarica superiore"
    L["SETTINGS_LOADING_TIME"] = "Tempo schermata di caricamento (secondi)"
    L["SETTINGS_LOADING_TIME_TT"] = "Aggiunge questi secondi a ogni teletrasporto/portale nel calcolo del percorso per le schermate di caricamento. Valori più alti preferiscono camminare. Imposta 0 per ignorare."
    L["SETTINGS_APPEARANCE"] = "Aspetto"
    L["SETTINGS_WINDOW_SCALE"] = "Scala finestra"
    L["SETTINGS_WINDOW_SCALE_TT"] = "Scala delle finestre percorso e teletrasporto (75%-150%)"
    L["SETTINGS_DESCRIPTION"] = "Raggiungi qualsiasi destinazione nel modo più semplice e veloce possibile."
    L["SETTINGS_FEATURES"] = "Funzionalità"
    L["SETTINGS_FEAT_ROUTING"] = "Percorso ottimale"
    L["SETTINGS_FEAT_TELEPORTS"] = "Esploratore teletrasporti"
    L["SETTINGS_FEAT_MAPBUTTON"] = "Pulsante mappa del mondo"
    L["SETTINGS_FEAT_QUESTBUTTONS"] = "Pulsanti tracciamento missioni"
    L["SETTINGS_FEAT_COLLAPSING"] = "Compattamento percorso"
    L["SETTINGS_FEAT_AUTODEST"] = "Destinazione automatica"
    L["SETTINGS_FEAT_POIROUTING"] = "Percorso tramite clic sulla mappa"
    L["SETTINGS_FEAT_DESTGROUP"] = "Raggruppamento per destinazione"

    -- Minimap Button
    L["TOOLTIP_MINIMAP_LEFT"] = "Clic sinistro: Mostra/nascondi finestra percorso"
    L["TOOLTIP_MINIMAP_RIGHT"] = "Clic destro: Inventario teletrasporto"
    L["TOOLTIP_MINIMAP_DRAG"] = "Trascina: Sposta pulsante"
    L["TOOLTIP_MINIMAP_MIDDLE"] = "Clic centrale: Teletrasporti rapidi"

    -- Mini Teleport Panel
    L["MINI_PANEL_TITLE"] = "Teletrasporti rapidi"
    L["MINI_PANEL_NO_TELEPORTS"] = "Nessun teletrasporto disponibile"
    L["MINI_PANEL_SUMMON_MOUNT"] = "Evoca cavalcatura"
    L["MINI_PANEL_RANDOM_FAVORITE"] = "Preferito casuale"
    L["MINI_PANEL_VIEW_TILES"] = "Riquadri"
    L["MINI_PANEL_VIEW_TILES_TIP"] = "Una scheda per teletrasporto: la mappa del continente con una croce rossa sulla destinazione."
    L["MINI_PANEL_VIEW_TABLE"] = "Tavolo delle mappe"
    L["MINI_PANEL_VIEW_TABLE_TIP"] = "Tutti i continenti su un tavolo, ogni teletrasporto fissato alla sua destinazione."
    L["MINI_PANEL_VIEW_JOURNAL"] = "Diario di viaggio"
    L["MINI_PANEL_VIEW_JOURNAL_TIP"] = "Un elenco su pergamena con una piccola mappa per ogni teletrasporto."
    L["MINI_PANEL_NO_FIXED_PLACE"] = "Senza luogo fisso"

    -- Dungeon/Raid routing
    L["DUNGEON_PICKER_TITLE"] = "Spedizioni e incursioni"
    L["DUNGEON_PICKER_SEARCH"] = "Cerca..."
    L["DUNGEON_PICKER_NO_RESULTS"] = "Nessuna istanza trovata"
    L["DUNGEON_ROUTE_TO"] = "Percorso verso l'ingresso"
    L["DUNGEON_ROUTE_TO_TT"] = "Calcola il percorso più veloce verso l'ingresso di questa spedizione"
    L["DUNGEON_TAG"] = "Spedizione"
    L["DUNGEON_RAID_TAG"] = "Incursione"
    L["DUNGEON_ENTRANCE"] = "Ingresso di %s"
    L["EJ_ROUTE_BUTTON_TT"] = "Percorso verso l'ingresso di questa istanza"

    -- Destination Search
    L["DEST_SEARCH_PLACEHOLDER"] = "Cerca destinazioni..."
    L["DEST_SEARCH_ACTIVE_WAYPOINT"] = "Punto di passaggio attivo"
    L["DEST_SEARCH_CITIES"] = "Citta"
    L["DEST_SEARCH_DUNGEONS"] = "Dungeon e Raid"
    L["DEST_SEARCH_NO_RESULTS"] = "Nessuna destinazione trovata"
    L["DEST_SEARCH_ROUTE_TO_TT"] = "Clicca per calcolare il percorso"

    -- Service POI routing
    L["SERVICE_AUCTION_HOUSE"] = "Casa d'aste"
    L["SERVICE_BANK"] = "Banca"
    L["SERVICE_VOID_STORAGE"] = "Deposito del Vuoto"
    L["SERVICE_CRAFTING_TABLE"] = "Tavolo da lavoro"
    L["SERVICE_NEAREST_AUCTION_HOUSE"] = "Casa d'aste più vicina"
    L["SERVICE_NEAREST_BANK"] = "Banca più vicina"
    L["SERVICE_NEAREST_VOID_STORAGE"] = "Deposito del Vuoto più vicino"
    L["SERVICE_NEAREST_CRAFTING_TABLE"] = "Tavolo da artigianato più vicino"
    L["DEST_SEARCH_SERVICES"] = "Servizi"
    L["DEST_SEARCH_QUESTS"] = "Missioni tracciate"

    -- Errors / Hints
    L["UNKNOWN"] = "Sconosciuto"
    L["UNKNOWN_VENDOR"] = "Venditore sconosciuto"
    L["QUEST_FALLBACK"] = "Missione #%d"
    L["TELEPORT_FALLBACK"] = "Teletrasporto"
    L["NO_LIMIT"] = "Nessun limite"
    L["WAYPOINT_DETECTION_FAILED"] = "Rilevamento punto di riferimento fallito"
    L["TOOLTIP_RESCAN"] = "Riscansiona l'inventario per oggetti di teletrasporto"
    L["HOW_TO_OBTAIN"] = "Come ottenerlo:"
    L["HINT_CHECK_TOY_VENDORS"] = "Controlla i venditori di giocattoli, i drop o gli obiettivi"
    L["HINT_REQUIRES_ENGINEERING"] = "Richiede la professione Ingegneria"
    L["HINT_CHECK_WOWHEAD"] = "Consulta Wowhead per i dettagli di acquisizione"
    -- Dynamic destination names
    L["DEST_BOUND_LOCATION"] = "Posizione vincolata"
    L["DEST_GARRISON"] = "Guarnigione"
    L["DEST_GARRISON_SHIPYARD"] = "Cantiere navale della guarnigione"
    L["DEST_CAMP_LOCATION"] = "Posizione del campo"
    L["DEST_RANDOM"] = "Posizione casuale"
    L["DEST_ILLIDARI_CAMP"] = "Campo illidari"
    L["DEST_RANDOM_NORTHREND"] = "Posizione casuale a Nordania"
    L["DEST_RANDOM_PANDARIA"] = "Posizione casuale a Pandaria"
    L["DEST_RANDOM_DRAENOR"] = "Posizione casuale a Draenor"
    L["DEST_RANDOM_ARGUS"] = "Posizione casuale su Argus"
    L["DEST_RANDOM_KUL_TIRAS"] = "Posizione casuale a Kul Tiras"
    L["DEST_RANDOM_ZANDALAR"] = "Posizione casuale a Zandalar"
    L["DEST_RANDOM_SHADOWLANDS"] = "Posizione casuale nelle Terreombre"
    L["DEST_RANDOM_DRAGON_ISLES"] = "Posizione casuale alle Isole dei Draghi"
    L["DEST_RANDOM_KHAZ_ALGAR"] = "Posizione casuale a Khaz Algar"
    L["DEST_HOMESTEAD"] = "Dimora"
    L["DEST_RANDOM_WORLDWIDE"] = "Posizione casuale mondiale"
    L["DEST_RANDOM_NATURAL"] = "Posizione naturale casuale"
    L["DEST_RANDOM_BROKEN_ISLES"] = "Linea di Ley casuale delle Isole Disperse"
    -- Acquisition text
    L["ACQ_LEGION_INTRO"] = "Ricompensa missione dell'introduzione di Legion"
    L["ACQ_WOD_INTRO"] = "Ricompensa missione dell'introduzione di Warlords of Draenor"
    L["ACQ_KYRIAN"] = "Funzionalità del patto dei kyrian"
    L["ACQ_VENTHYR"] = "Funzionalità del patto dei venthyr"
    L["ACQ_NIGHT_FAE"] = "Funzionalità del patto dei silfi della notte"
    L["ACQ_NECROLORD"] = "Funzionalità del patto dei necrosignori"
    L["ACQ_ARGENT_TOURNAMENT"] = "Osannato con la Crociata d'Argento + Campione al Torneo d'Argento"
    L["ACQ_HELLSCREAMS_REACH"] = "Osannato con la Portata di Urloinfernale (giornaliere di Tol Barad)"
    L["ACQ_BARADINS_WARDENS"] = "Osannato con i Guardiani di Baradin (giornaliere di Tol Barad)"
    L["ACQ_KARAZHAN_OPERA"] = "Drop dal Grande Lupo Cattivo (Opera) a Karazhan"
    L["ACQ_ICC_LK25"] = "Drop dal Re dei Lich eroico 25 nella Cittadella della Corona di Ghiaccio"

    -- Acquisition requirement labels
    L["ACQUISITION_UNOBTAINABLE"] = "Attualmente non ottenibile"
    L["ACQUISITION_UNOBTAINABLE_SHORT"] = "Non ottenibile"
    L["ACQUISITION_REPUTATION_MIN"] = "%s: almeno %g reputazione"
    L["ACQUISITION_REPUTATION_MAX"] = "%s: reputazione inferiore a %g"
    L["ACQUISITION_RENOWN_MIN"] = "%s: richiesta Fama %g"
    L["ACQUISITION_FACTION_FALLBACK"] = "Fazione %d"
    L["ACQUISITION_UNOBTAINABLE_HINT"] = "Secondo ALL THE THINGS, le fonti registrate non permettono più di ottenere questo teletrasporto. I teletrasporti già appresi restano utilizzabili."
    L["REQ_REPUTATION"] = "Reputazione"
    L["REQ_QUEST"] = "Missione"
    L["REQ_ACHIEVEMENT"] = "Obiettivo"
    L["REQ_COMPLETE"] = "Completato"
    L["REQ_IN_PROGRESS"] = "In corso"
    L["REQ_NOT_STARTED"] = "Non iniziato"
    L["REQ_CURRENT"] = "Attuale"

    -- TeleportPanel grouping
    L["GROUP_BY_DEST"] = "Raggruppa per destinazione"
    L["GROUP_BY_DEST_TT"] = "Raggruppa i teletrasporti per zona di destinazione"
    L["TELEPORTS_COUNT"] = "%d teletrasporti"

    -- TeleportPanel location strings
    L["LOC_TOY_COLLECTION"] = "Collezione giocattoli (tutto l'account)"
    L["LOC_IN_BAGS"] = "Nelle borse (Borsa %d, Slot %d)"
    L["LOC_IN_BANK_MAIN"] = "In banca (Principale)"
    L["LOC_IN_BANK_BAG"] = "In banca (Borsa %d)"
    L["LOC_BANK_OR_BAGS"] = "Posizione: Banca o borse (visita la banca per verificare)"
    L["LOC_VENDOR"] = "Venditore:"
    L["LOC_LOCATION"] = "Posizione:"

    -- Availability filter
    L["AVAIL_ALL"] = "Mostra tutti"
    L["AVAIL_USABLE"] = "Utilizzabile ora"
    L["AVAIL_OBTAINABLE"] = "Ottenibile"
    L["AVAIL_FILTER_TT"] = "Cambia filtro: Tutti / Utilizzabile ora (pronto, posseduto) / Ottenibile (posseduto + ottenibile, esclusi fazione/classe)"

    -- Settings hint
    L["SETTINGS_COMMANDS_HINT"] = "/qr - Finestra percorso | /qrteleports - Inventario | /qrtest graph - Esegui test"

    -- Icon buttons
    L["SETTINGS_ICON_BUTTONS"] = "Usa pulsanti icona"
    L["SETTINGS_ICON_BUTTONS_TT"] = "Sostituisci le etichette di testo con icone per un'interfaccia più compatta"
    L["SETTINGS_DIAGNOSTIC_TRACE"] = "Traccia diagnostica (per segnalazioni di bug)"
    L["SETTINGS_DIAGNOSTIC_TRACE_TT"] = "Registra in dettaglio aperture della finestra, cambi di waypoint, eventi di missione e di viaggio nelle SavedVariables. Scritta con /reload o all'uscita; esporta con scripts/export_trace.py. Disattivata per impostazione predefinita."
    L["SETTINGS_ZONE_SURVEY"] = "Rilievo zone (registra i cambi di zona)"
    L["SETTINGS_ZONE_SURVEY_TT"] = "A ogni cambio di zona registra la mappa in cui arrivi e da dove venivi (a piedi, in volo o tramite una schermata di caricamento). Salvato solo in locale nelle tue SavedVariables; non viene inviato nulla. Disattivato per impostazione predefinita."
    L["ZONE_SURVEY_NOW_OFF"] = "QuickRoute: il rilievo zone ora è disattivato per impostazione predefinita. Per attivarlo, spuntalo in Opzioni > AddOn > QuickRoute o digita /qrsurvey on. I dati già registrati restano."
    L["SETTINGS_DATA_COLLECTION"] = "Osservazioni di viaggio (solo in locale)"
    L["SETTINGS_DATA_COLLECTION_TT"] = "Registra gli arrivi dei teletrasporti, i teletrasporti sconosciuti, i percorsi senza risultato, i tempi delle tappe, le tappe rifiutate e i tempi di calcolo. Il rilievo zone ha una sua impostazione. I dati restano nel file SavedVariables di questo computer e non vengono mai inviati. /qrdata mostra i conteggi. Disattivato per impostazione predefinita."
    L["DATA_COLLECTION_ON"] = "Osservazioni di viaggio attive. I dati restano nel file SavedVariables di questo computer e non vengono mai inviati."
    L["DATA_COLLECTION_OFF"] = "Osservazioni di viaggio disattivate."
    L["DATA_COLLECTION_CLEARED"] = "Osservazioni di viaggio cancellate."
    L["DATA_COLLECTION_COUNTS"] = "Arrivi dei teletrasporti %d, teletrasporti sconosciuti %d, percorsi senza risultato %d, tempi delle tappe %d, tappe rifiutate %d, tempi di calcolo %d, valute senza mercante noto %d, usi di teletrasporto rifiutati %d. /qrdata on||off||clear"
    L["SAVE_REMINDER_OBSERVATIONS_NAME"] = "osservazioni di viaggio"
    L["SAVE_REMINDER_OBSERVATIONS_NEW"] = "Osservazioni di viaggio: %d nuove voci"
    L["SAVE_REMINDER_TITLE"] = "QuickRoute: salva i dati registrati"
    L["SAVE_REMINDER_ACTIVE"] = "Registrazione: %s"
    L["SAVE_REMINDER_TRACE_NAME"] = "traccia diagnostica"
    L["SAVE_REMINDER_SURVEY_NAME"] = "rilievo zone"
    L["SAVE_REMINDER_WHY"] = "WoW scrive i dati degli addon su disco solo con /reload o all'uscita. Un crash o una disconnessione perde tutto ciò che è stato registrato da allora."
    L["SAVE_REMINDER_UNSAVED"] = "Non salvato: %d voci"
    L["SAVE_REMINDER_TRACE_FILL"] = "Buffer traccia dall'ultimo salvataggio: %d %%"
    L["SAVE_REMINDER_TRACE_FILL_DETAIL"] = "%d di %d voci, %d di %d KB"
    L["SAVE_REMINDER_TRACE_FULL_NOTE"] = "Al 100 %, le voci non salvate vanno perse."
    L["SAVE_REMINDER_SURVEY_NEW"] = "Rilievo zone: %d nuovi passaggi"
    L["SAVE_REMINDER_RELOAD"] = "Ricarica ora"
    L["SAVE_REMINDER_CLOSE"] = "Chiudi"
    L["SAVE_REMINDER_IN_COMBAT"] = "QuickRoute: impossibile ricaricare in combattimento. Ricarica dopo il combattimento."
    L["SETTINGS_SAVE_REMINDER"] = "Ricorda di salvare i dati registrati"
    L["SETTINGS_SAVE_REMINDER_TT"] = "Finché la traccia diagnostica, il rilievo zone o le osservazioni di viaggio registrano, propone ogni tanto di ricaricare perché i dati arrivino su disco. Mai in combattimento, in volo, durante una schermata di caricamento o in un'istanza."
    L["SETTINGS_SAVE_REMINDER_MINUTES"] = "Promemoria ogni (minuti)"
    L["SETTINGS_SAVE_REMINDER_MINUTES_TT"] = "Minuti tra due promemoria"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT"] = "Il promemoria si chiude dopo (secondi)"
    L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"] = "Il promemoria si chiude da solo dopo questi secondi senza interazione"

    -- Map teleport button
    L["MAP_BTN_LEFT_CLICK"] = "Clic sinistro: Usa teletrasporto"
    L["MAP_BTN_RIGHT_CLICK"] = "Clic destro: Mostra percorso"
    L["MAP_BTN_CTRL_RIGHT"] = "Ctrl+Clic destro su mappa: Percorso alla posizione"
    L["QUEST_TRACK_HINT"] = "Shift+Clic su missione: Percorso verso obiettivo"

    -- Map sidebar panel
    L["SIDEBAR_TITLE"] = "QuickRoute"
    L["SIDEBAR_NO_TELEPORTS"] = "Nessun teletrasporto per questa zona"
    L["SIDEBAR_COLLAPSE_TT"] = "Clicca per comprimere/espandere"

    -- Main frame tabs
    L["TAB_ROUTE"] = "Percorso"
    L["TAB_TELEPORTS"] = "Teletrasporti"
    L["FILTER_OPTIONS"] = "Opzioni filtro"

    -- Screenshot command
    L["SCREENSHOT_SAVED"] = "Screenshot salvato nella cartella Screenshots"
    L["SCREENSHOT_COMBAT"] = "Impossibile acquisire screenshot in combattimento"
    L["SCREENSHOT_CYCLING"] = "Scorrimento pannelli per screenshot..."
    L["SCREENSHOT_DONE"] = "Tutti gli screenshot acquisiti!"
end

-------------------------------------------------------------------------------
-- v4 Locale Translations across all 10 supported WoW locales
-------------------------------------------------------------------------------
local V4_LOCALES = {
    deDE = {
        OPEN_WAYFINDER = "Wegfinder öffnen",
        OPEN_ATLAS = "Teleport-Atlas >",
        WAYFINDER_TAB_ALL = "Alle",
        WAYFINDER_TAB_CITIES = "Städte & Zonen",
        WAYFINDER_TAB_DUNGEONS = "Dungeons & Schlachtzüge",
        WAYFINDER_TAB_SERVICES = "Dienste",
        DEST_SEARCH_RECENT = "Zuletzt",
        ABUNDANCE_TAG = "Überfluss",
        CLICK_CHOOSE_DESTINATION = "Klicken, um Ziel zu wählen...",
        EMPTY_ROUTE_TITLE = "Wohin soll es gehen?",
        EMPTY_ROUTE_DESC = "Kartenmarkierung setzen, Quest verfolgen oder Ziel im Wegfinder wählen.",
        TOOLTIP_TELEPORT_ATLAS = "Teleport-Atlas öffnen",
        ROUTE_EXPAND = "Routendetails öffnen",
        ROUTE_ARRIVED = "Ziel erreicht!",
        IN_COMBAT_PAUSED = "Im Kampf — Teleportaktionen gesperrt",
        MULTI_ROUTE_STOP = "Stopp",
        PHASE_WARNING = "Vergangene Zeitlinie — Besuche Zidormi",
        ATLAS_VIEW_TILES = "Kacheln",
        ATLAS_VIEW_TABLE = "Tabelle",
        ATLAS_VIEW_JOURNAL = "Reisetagebuch",
        ATLAS_FILTER_OWNED = "Im Besitz",
        ATLAS_FILTER_UNCOLLECTED = "Ungesammelt",
        ATLAS_PIN = "Anheften",
        ATLAS_PIN_TT = "Teleport-Atlas nach dem Wirken geöffnet lassen",
        ATLAS_SEARCH_PLACEHOLDER = "Teleporte oder Zonen suchen...",
        ATLAS_FAVORITES = "Favoriten",
        ATLAS_HEROS_PATH = "Pfad des Helden",
        WAYFINDER_FOOTER_HINT = "Enter Route  ·  Esc Schließen",
        WAYFINDER_HINT = "Klicken, um Städte, Dungeons, Quests oder Dienste zu suchen (/qr to)",
        ROUTE_VIEW_COMPACT = "Live-Reiseleiste",
        ROUTE_VIEW_WINDOW = "Routendetails-Fenster",
        MAP_FLYOUT_TITLE = "QuickRoute — Kartenteleporte",
        MAP_ROUTE_TO_ZONE = "Route in diese Zone",
        CTX_ROUTE_WITH_QR = "Mit QuickRoute routen",
        CTX_ROUTE_TO_PLAYER = "Zum Spieler routen (QuickRoute)",
        CTX_ROUTE_TO_ENTRANCE = "Zum Eingang routen (QuickRoute)",
        CTX_ROUTE_TO_SOURCE = "Zur Quelle routen (QuickRoute)",
        QUEST_DETAIL_ROUTE = "Route",
        EJ_HERO_TELEPORT = "Teleportieren",
        CURRENCY_PICK_VENDOR = "Händler wählen",
        DUNGEON_OFFER_TOAST_ROUTE = "Route starten",
        DISMISS = "Ausblenden",
        SETTINGS_SEC_GENERAL = "Allgemein & HUD",
        SETTINGS_SEC_ROUTING = "Routing & Wegpunkte",
        SETTINGS_SEC_INTEGRATIONS = "Blizzard-UI-Integrationen",
        SETTINGS_SEC_DIAGNOSTICS = "Diagnose",
        SETTINGS_AUTO_WAYPOINT_TT = "Setzt automatisch einen Wegpunkt für den nächsten Reiseschritt",
        SETTINGS_ROUTE_VIEW_MODE = "Standard-Routenanzeige",
        SETTINGS_ROUTE_VIEW_MODE_TT = "Zwischen kompakter Live-Reiseleiste und Pergament-Routenfenster wählen",
        SETTINGS_RESET_POSITIONS = "Fensterpositionen zurücksetzen",
        SETTINGS_RESET_POSITIONS_BTN = "Zurücksetzen",
        SETTINGS_RESET_POSITIONS_TT = "Alle QuickRoute-Fenster auf Standardpositionen zurücksetzen",
        SETTINGS_POSITIONS_RESET = "Fensterpositionen zurückgesetzt.",
        SETTINGS_NO_LIMIT = "Kein Limit",
        SETTINGS_SHOW_MAP_BUTTON = "Weltkarten-Teleportknopf",
        SETTINGS_SHOW_MAP_BUTTON_TT = "Zeigt den runden Teleportknopf mit Top-5-Auswahl auf der Weltkarte",
        SETTINGS_MAP_CLICK_MOD = "Weltkarten-Schnellroute",
        SETTINGS_MAP_CLICK_MOD_TT = "Optionaler Modifikator + Rechtsklick auf die Weltkarte für direkte Routen",
        SETTINGS_OFF = "Aus",
        SETTINGS_MOD_SHIFT_RIGHT = "Umschalt + Rechtsklick",
        SETTINGS_MOD_ALT_RIGHT = "Alt + Rechtsklick",
        SETTINGS_MOD_CTRL_RIGHT = "Strg + Rechtsklick",
        SETTINGS_QUEST_BTN_MODE = "Questverfolgung-Teleportknopf",
        SETTINGS_QUEST_BTN_MODE_TT = "Zeigt Schnellteleport-Symbole neben verfolgten Quests",
        SETTINGS_QUEST_SUPERTRACKED = "Nur aktiv verfolgte Quest",
        SETTINGS_QUEST_ALL = "Alle verfolgten Quests",
        SETTINGS_SHOW_CONTEXT_MENUS = "Rechtsklick-Menüeinträge",
        SETTINGS_SHOW_CONTEXT_MENUS_TT = "Fügt 'Mit QuickRoute routen' zu Blizzard-Kontextmenüs hinzu",
        SETTINGS_SHOW_EJ_BUTTON = "Abenteuerführer-Routenknopf",
        SETTINGS_SHOW_EJ_BUTTON_TT = "Zeigt Route- und Pfad-des-Helden-Knöpfe im Abenteuerführer",
        SETTINGS_SHOW_CURRENCY_BUTTON = "Währungshändler-Routenknopf",
        SETTINGS_SHOW_CURRENCY_BUTTON_TT = "Zeigt 'Zum Händler routen' im Währungs-Detailfenster",
        SETTINGS_SHOW_DUNGEON_OFFER = "Gruppensuche-Reisehinweis",
        SETTINGS_SHOW_DUNGEON_OFFER_TT = "Bietet schnelle Reise-Option bei Einladung oder Beitritt zu einer Dungeongruppe",
        SETTINGS_OPEN_WAYFINDER_TT = "Beliebiges Ziel, Dungeon oder Dienst suchen (/qr to)",
        ROUTE_CLICK_WAYFINDER = "Klicken, um ein anderes Ziel zu wählen",
        TRACKER_CLICK_CAST = "Klicken, um Teleport zu nutzen oder Wegpunkt zu setzen",
        JOURNEY_DETOUR_ACTIVE = "Umweg aktiv — Klicken zum Fortsetzen der Route",
        NO_ACTIVE_ROUTE = "Keine aktive Route. Hier klicken oder Wegfinder öffnen.",
        PHASE_ROUTE_ZIDORMI = "Zidormi",
        TOOLTIP_MINIMAP_SHIFT_LEFT = "Umschalt-Klick: Live-Reiseleiste",
        QUEST_BTN_RIGHT_CLICK_TT = "Rechtsklick: QuickRoute-Route öffnen",
        CURRENCY_RIGHT_PICK_TT = "Rechtsklick, um einen bestimmten Händler zu wählen",
        DUNGEON_OFFER_READY_SHORT = "— Bereit zur Reise",
        SLASH_HELP_USER_INTRO = "|cFF00FF00QuickRoute|r — Schnellste Routen in Azeroth:",
        SCREENSHOT_CYCLING = "Fenster für Screenshots werden durchgeschaltet...",
        SCREENSHOT_DONE = "Alle Screenshots aufgenommen!",
        ROUTE_NO_ACTIVE_TITLE = "QuickRoute",
        TELEPORT = "Teleport",
        WAYPOINT_SET_BUTTON = "Wegpunkt setzen",
        TOOLTIP_SET_WAYPOINT = "Kartenwegpunkt für diesen Schritt setzen",
        HELP_COMMANDS_HEADER = "Befehle:",
        HELP_CMD_WAYFINDER = "Wegfinder-Suche öffnen (Wohin?)",
        HELP_CMD_TO = "Schnellste Route zu einem Ziel finden",
        HELP_CMD_ATLAS = "Teleport-Atlas umschalten",
        HELP_CMD_SERVICE = "Zum nächsten Dienst routen",
        HELP_CMD_CURRENCY = "Zum Währungshändler routen",
        HELP_CMD_MULTI = "Reise mit mehreren Stopps planen",
        HELP_CMD_SETTINGS = "Addon-Einstellungen öffnen",
        HELP_CMD_DEV = "Entwickler- & Diagnose-Werkzeuge",
        BINDING_NEXT_STEP = "Nächsten Routenschritt ausführen",
        BINDING_OPEN_WAYFINDER = "Wegfinder öffnen",
        BINDING_TOGGLE_ATLAS = "Teleport-Atlas umschalten",
        BINDING_TOGGLE_TRACKER = "Live-Reiseleiste umschalten",
        PHASE_AUTO_TT = "Zeitlinie der Zone automatisch erkennen.",
        PHASE_OVERRIDE_TT = "Diese Zeitlinie für die Routenplanung annehmen (wechselt nicht die Phase im Spiel).",
        PHASE_ZIDORMI_TT = "Route zu Zidormi berechnen, um die Zeitlinie zu wechseln.",
        PHASE_WARNING_TT = "Klicken, um Zonenphasen-Steuerung & Route zu Zidormi zu öffnen.",
        EQUIP_TWO_CLICK_TT = "Benötigt 2 Klicks (legt zuerst an, stellt Ausrüstung nach dem Teleport wieder her).",
        ATLAS_RIGHT_CLICK_FAV_TT = "Rechtsklick: Favorit umschalten",
        ATLAS_HEROS_PATH_TT = "Nur Mythisch+-Dungeon-Teleportzauber anzeigen.",
        ATLAS_CLEAR_FILTERS = "Filter zurücksetzen",
        ATLAS_EMPTY_DEFAULT = "Keine Teleporte entsprechen dem aktuellen Filter.",
        ATLAS_EMPTY_SEARCH = "Keine Teleporte entsprechen deiner Suche.",
        ATLAS_EMPTY_FAVORITES = "Noch keine Favoriten. Rechtsklick auf einen Teleport im Besitz markiert ihn.",
        ATLAS_EMPTY_HERO = "Keine Mythisch+-Teleporte (Pfad des Helden) entsprechen dem Filter.",
        ATLAS_EMPTY_UNCOLLECTED = "Keine erhältlichen ungesammelten Teleporte mehr!",
        HELP_CMD_TOGGLE = "QuickRoute-Route / Live-Reiseleiste umschalten",
        HELP_CMD_VIEW = "Live-Reiseleiste / Routendetails-Fenster wechseln",
        HELP_CMD_PHASES = "Zonenphasen / Zidormi-Steuerung öffnen",
        CURRENCY_RIGHT_PICK_SELLER_TT = "Rechtsklick, um einen bestimmten Verkäufer zu wählen",
        DUNGEON_OFFER_ROUTE_TT = "Kürzeste Route zu diesem Dungeoneingang berechnen.",
        DUNGEON_OFFER_DISMISS_TT = "Diesen Reisehinweis ausblenden.",
        TOOLTIP_CLICK_TO_OPEN = "Klicken, um den Mehrfach-Stopp-Planer zu öffnen.",
        MULTI_START_TT = "Wegpunkte einlesen und Mehrfach-Stopp-Reise starten.",
        MULTI_TOMTOM_TT = "Alle aktiven TomTom-Wegpunkte importieren.",
        MULTI_NEXT_TT = "Zum nächsten Stopp der Reise weiterschalten.",
        MULTI_CLEAR_TT = "Alle Stopps löschen und die Reise beenden.",
    },
    frFR = {
        OPEN_WAYFINDER = "Ouvrir l'éclaireur",
        OPEN_ATLAS = "Atlas des téléportations >",
        WAYFINDER_FOOTER_HINT = "Entrée Route  ·  Échap Fermer",
        WAYFINDER_TAB_ALL = "Tout",
        WAYFINDER_TAB_CITIES = "Villes & Zones",
        WAYFINDER_TAB_DUNGEONS = "Donjons & Raids",
        WAYFINDER_TAB_SERVICES = "Services",
        DEST_SEARCH_RECENT = "Récent",
        ABUNDANCE_TAG = "Abondance",
        EMPTY_ROUTE_TITLE = "Où allez-vous ?",
        ATLAS_VIEW_TILES = "Tuiles",
        ATLAS_VIEW_TABLE = "Tableau",
        ATLAS_VIEW_JOURNAL = "Journal",
        ATLAS_FILTER_OWNED = "Possédés",
        ATLAS_FILTER_UNCOLLECTED = "Non collectionnés",
        ATLAS_PIN = "Épingler",
        ATLAS_SEARCH_PLACEHOLDER = "Rechercher téléportations ou zones...",
        ATLAS_FAVORITES = "Favoris",
        MAP_ROUTE_TO_ZONE = "Itinéraire vers cette zone",
        CTX_ROUTE_WITH_QR = "Itinéraire avec QuickRoute",
        QUEST_DETAIL_ROUTE = "Itinéraire",
        EJ_HERO_TELEPORT = "Téléporter",
        DISMISS = "Fermer",
        SETTINGS_SEC_GENERAL = "Général & ATH",
        SETTINGS_SEC_ROUTING = "Itinéraires & Points de repère",
        SETTINGS_SEC_INTEGRATIONS = "Intégrations Blizzard",
        SETTINGS_SEC_DIAGNOSTICS = "Diagnostics",
        SETTINGS_NO_LIMIT = "Sans limite",
        SETTINGS_OFF = "Désactivé",
        BINDING_NEXT_STEP = "Utiliser l'étape suivante",
        BINDING_OPEN_WAYFINDER = "Ouvrir la recherche",
        BINDING_TOGGLE_ATLAS = "Afficher l'Atlas",
        BINDING_TOGGLE_TRACKER = "Afficher la barre de trajet",
    },
    esES = {
        OPEN_WAYFINDER = "Abrir buscador",
        OPEN_ATLAS = "Atlas de teletransporte >",
        WAYFINDER_FOOTER_HINT = "Intro Ruta  ·  Esc Cerrar",
        WAYFINDER_TAB_ALL = "Todo",
        WAYFINDER_TAB_CITIES = "Ciudades y zonas",
        WAYFINDER_TAB_DUNGEONS = "Mazmorras y bandas",
        WAYFINDER_TAB_SERVICES = "Servicios",
        DEST_SEARCH_RECENT = "Reciente",
        EMPTY_ROUTE_TITLE = "¿A dónde vas?",
        ATLAS_VIEW_TILES = "Mosaicos",
        ATLAS_VIEW_TABLE = "Tabla",
        ATLAS_VIEW_JOURNAL = "Diario",
        ATLAS_FILTER_OWNED = "Obtenidos",
        ATLAS_FILTER_UNCOLLECTED = "Sin obtener",
        ATLAS_PIN = "Fijar",
        ATLAS_SEARCH_PLACEHOLDER = "Buscar teletransportes o zonas...",
        ATLAS_FAVORITES = "Favoritos",
        MAP_ROUTE_TO_ZONE = "Ruta a esta zona",
        CTX_ROUTE_WITH_QR = "Ruta con QuickRoute",
        QUEST_DETAIL_ROUTE = "Ruta",
        EJ_HERO_TELEPORT = "Teletransporte",
        DISMISS = "Cerrar",
        SETTINGS_NO_LIMIT = "Sin límite",
        SETTINGS_OFF = "Desactivado",
        BINDING_NEXT_STEP = "Usar siguiente paso de ruta",
        BINDING_OPEN_WAYFINDER = "Abrir buscador",
        BINDING_TOGGLE_ATLAS = "Alternar Atlas",
        BINDING_TOGGLE_TRACKER = "Alternar barra de viaje",
    },
    ptBR = {
        OPEN_WAYFINDER = "Abrir Localizador",
        OPEN_ATLAS = "Atlas de Teleporte >",
        WAYFINDER_FOOTER_HINT = "Enter Rota  ·  Esc Fechar",
        WAYFINDER_TAB_ALL = "Tudo",
        WAYFINDER_TAB_CITIES = "Cidades e Zonas",
        WAYFINDER_TAB_DUNGEONS = "Masmorras e Raides",
        WAYFINDER_TAB_SERVICES = "Serviços",
        DEST_SEARCH_RECENT = "Recente",
        ATLAS_VIEW_TILES = "Blocos",
        ATLAS_VIEW_TABLE = "Tabela",
        ATLAS_VIEW_JOURNAL = "Diário",
        ATLAS_FILTER_OWNED = "Possuídos",
        ATLAS_FILTER_UNCOLLECTED = "Faltando",
        ATLAS_SEARCH_PLACEHOLDER = "Buscar teleportes ou zonas...",
        ATLAS_FAVORITES = "Favoritos",
        MAP_ROUTE_TO_ZONE = "Rota para esta zona",
        CTX_ROUTE_WITH_QR = "Rota com QuickRoute",
        QUEST_DETAIL_ROUTE = "Rota",
        EJ_HERO_TELEPORT = "Teleporte",
        DISMISS = "Dispensar",
        SETTINGS_NO_LIMIT = "Sem limite",
        SETTINGS_OFF = "Desligado",
        BINDING_NEXT_STEP = "Usar próximo passo da rota",
        BINDING_OPEN_WAYFINDER = "Abrir Localizador",
        BINDING_TOGGLE_ATLAS = "Alternar Atlas de Teleporte",
        BINDING_TOGGLE_TRACKER = "Alternar Barra de Viagem",
    },
    ruRU = {
        OPEN_WAYFINDER = "Открыть поиск пути",
        OPEN_ATLAS = "Атлас телепортов >",
        WAYFINDER_FOOTER_HINT = "Enter Маршрут  ·  Esc Закрыть",
        WAYFINDER_TAB_ALL = "Все",
        WAYFINDER_TAB_CITIES = "Города и зоны",
        WAYFINDER_TAB_DUNGEONS = "Подземелья и рейды",
        WAYFINDER_TAB_SERVICES = "Службы",
        DEST_SEARCH_RECENT = "Недавние",
        ATLAS_VIEW_TILES = "Плитки",
        ATLAS_VIEW_TABLE = "Таблица",
        ATLAS_VIEW_JOURNAL = "Дневник",
        ATLAS_FILTER_OWNED = "Имеющиеся",
        ATLAS_FILTER_UNCOLLECTED = "Неполученные",
        ATLAS_SEARCH_PLACEHOLDER = "Поиск телепортов или зон...",
        ATLAS_FAVORITES = "Избранное",
        MAP_ROUTE_TO_ZONE = "Маршрут в эту зону",
        CTX_ROUTE_WITH_QR = "Маршрут через QuickRoute",
        QUEST_DETAIL_ROUTE = "Маршрут",
        EJ_HERO_TELEPORT = "Телепорт",
        DISMISS = "Скрыть",
        SETTINGS_NO_LIMIT = "Без ограничений",
        SETTINGS_OFF = "Выкл",
        BINDING_NEXT_STEP = "Использовать следующий шаг",
        BINDING_OPEN_WAYFINDER = "Открыть поиск пути",
        BINDING_TOGGLE_ATLAS = "Переключить Атлас",
        BINDING_TOGGLE_TRACKER = "Переключить полосу маршрута",
    },
    koKR = {
        OPEN_WAYFINDER = "길찾기 열기",
        OPEN_ATLAS = "순간이동 도감 >",
        WAYFINDER_FOOTER_HINT = "Enter 경로  ·  Esc 닫기",
        WAYFINDER_TAB_ALL = "전체",
        WAYFINDER_TAB_CITIES = "도시 및 지역",
        WAYFINDER_TAB_DUNGEONS = "던전 및 공격대",
        WAYFINDER_TAB_SERVICES = "편의 기능",
        DEST_SEARCH_RECENT = "최근",
        ATLAS_VIEW_TILES = "타일",
        ATLAS_VIEW_TABLE = "목록",
        ATLAS_VIEW_JOURNAL = "일지",
        ATLAS_FILTER_OWNED = "보유",
        ATLAS_FILTER_UNCOLLECTED = "미보유",
        ATLAS_SEARCH_PLACEHOLDER = "순간이동 또는 지역 검색...",
        ATLAS_FAVORITES = "즐겨찾기",
        MAP_ROUTE_TO_ZONE = "이 지역으로 경로 탐색",
        CTX_ROUTE_WITH_QR = "QuickRoute로 길찾기",
        QUEST_DETAIL_ROUTE = "경로",
        EJ_HERO_TELEPORT = "순간이동",
        DISMISS = "닫기",
        SETTINGS_NO_LIMIT = "제한 없음",
        SETTINGS_OFF = "끄기",
        BINDING_NEXT_STEP = "다음 경로 단계 사용",
        BINDING_OPEN_WAYFINDER = "길찾기 열기",
        BINDING_TOGGLE_ATLAS = "순간이동 도감 토글",
        BINDING_TOGGLE_TRACKER = "이동 표시줄 토글",
    },
    zhCN = {
        OPEN_WAYFINDER = "打开寻路器",
        OPEN_ATLAS = "传送图鉴 >",
        WAYFINDER_FOOTER_HINT = "Enter 路线  ·  Esc 关闭",
        WAYFINDER_TAB_ALL = "全部",
        WAYFINDER_TAB_CITIES = "主城与区域",
        WAYFINDER_TAB_DUNGEONS = "地下城与团队副本",
        WAYFINDER_TAB_SERVICES = "服务",
        DEST_SEARCH_RECENT = "最近",
        ATLAS_VIEW_TILES = "磁贴",
        ATLAS_VIEW_TABLE = "列表",
        ATLAS_VIEW_JOURNAL = "日志",
        ATLAS_FILTER_OWNED = "已拥有",
        ATLAS_FILTER_UNCOLLECTED = "未收集",
        ATLAS_SEARCH_PLACEHOLDER = "搜索传送或区域...",
        ATLAS_FAVORITES = "收藏",
        MAP_ROUTE_TO_ZONE = "规划到此区域的路线",
        CTX_ROUTE_WITH_QR = "使用 QuickRoute 规划路线",
        QUEST_DETAIL_ROUTE = "路线",
        EJ_HERO_TELEPORT = "传送",
        DISMISS = "忽略",
        SETTINGS_NO_LIMIT = "无限制",
        SETTINGS_OFF = "关闭",
        BINDING_NEXT_STEP = "使用下一步传送/路线动作",
        BINDING_OPEN_WAYFINDER = "打开寻路器",
        BINDING_TOGGLE_ATLAS = "切换传送图鉴",
        BINDING_TOGGLE_TRACKER = "切换行进条",
    },
    zhTW = {
        OPEN_WAYFINDER = "開啟尋路器",
        OPEN_ATLAS = "傳送圖鑑 >",
        WAYFINDER_FOOTER_HINT = "Enter 路線  ·  Esc 關閉",
        WAYFINDER_TAB_ALL = "全部",
        WAYFINDER_TAB_CITIES = "主城與區域",
        WAYFINDER_TAB_DUNGEONS = "地城與團隊副本",
        WAYFINDER_TAB_SERVICES = "服務",
        DEST_SEARCH_RECENT = "最近",
        ATLAS_VIEW_TILES = "方塊",
        ATLAS_VIEW_TABLE = "列表",
        ATLAS_VIEW_JOURNAL = "日誌",
        ATLAS_FILTER_OWNED = "已擁有",
        ATLAS_FILTER_UNCOLLECTED = "未收集",
        ATLAS_SEARCH_PLACEHOLDER = "搜尋傳送或區域...",
        ATLAS_FAVORITES = "最愛",
        MAP_ROUTE_TO_ZONE = "規劃至此區域路線",
        CTX_ROUTE_WITH_QR = "使用 QuickRoute 規劃路線",
        QUEST_DETAIL_ROUTE = "路線",
        EJ_HERO_TELEPORT = "傳送",
        DISMISS = "關閉",
        SETTINGS_NO_LIMIT = "無限制",
        SETTINGS_OFF = "關閉",
        BINDING_NEXT_STEP = "使用下一步驟",
        BINDING_OPEN_WAYFINDER = "開啟尋路器",
        BINDING_TOGGLE_ATLAS = "切換傳送圖鑑",
        BINDING_TOGGLE_TRACKER = "切換行進條",
    },
    itIT = {
        OPEN_WAYFINDER = "Apri Cercavia",
        OPEN_ATLAS = "Atlante Teletrasporti >",
        WAYFINDER_FOOTER_HINT = "Invio Percorso  ·  Esc Chiudi",
        WAYFINDER_TAB_ALL = "Tutto",
        WAYFINDER_TAB_CITIES = "Città e Zone",
        WAYFINDER_TAB_DUNGEONS = "Spedizioni e Incursioni",
        WAYFINDER_TAB_SERVICES = "Servizi",
        DEST_SEARCH_RECENT = "Recenti",
        ATLAS_VIEW_TILES = "Riquadri",
        ATLAS_VIEW_TABLE = "Tabella",
        ATLAS_VIEW_JOURNAL = "Diario",
        ATLAS_FILTER_OWNED = "Posseduti",
        ATLAS_FILTER_UNCOLLECTED = "Mancanti",
        ATLAS_SEARCH_PLACEHOLDER = "Cerca teletrasporti o zone...",
        ATLAS_FAVORITES = "Preferiti",
        MAP_ROUTE_TO_ZONE = "Percorso verso questa zona",
        CTX_ROUTE_WITH_QR = "Percorso con QuickRoute",
        QUEST_DETAIL_ROUTE = "Percorso",
        EJ_HERO_TELEPORT = "Teletrasporto",
        DISMISS = "Chiudi",
        SETTINGS_NO_LIMIT = "Nessun limite",
        SETTINGS_OFF = "Disattivato",
        BINDING_NEXT_STEP = "Usa prossimo passo",
        BINDING_OPEN_WAYFINDER = "Apri Cercavia",
        BINDING_TOGGLE_ATLAS = "Attiva Atlante Teletrasporti",
        BINDING_TOGGLE_TRACKER = "Attiva Barra di Viaggio",
    },
}
V4_LOCALES.esMX = V4_LOCALES.esES

local currentLocale = GetLocale and GetLocale()
local extraStrings = currentLocale and V4_LOCALES[currentLocale]
if extraStrings then
    for k, v in pairs(extraStrings) do
        L[k] = v
    end
end

-- Localized keybinding strings read by WoW's Keybindings UI
_G.BINDING_HEADER_QUICKROUTE = "QuickRoute"
_G["BINDING_NAME_CLICK QuickRouteNextStepButton:LeftButton"] = L["BINDING_NEXT_STEP"]
_G.BINDING_NAME_QUICKROUTE_OPEN_WAYFINDER = L["BINDING_OPEN_WAYFINDER"]
_G.BINDING_NAME_QUICKROUTE_TOGGLE_ATLAS = L["BINDING_TOGGLE_ATLAS"]
_G.BINDING_NAME_QUICKROUTE_TOGGLE_TRACKER = L["BINDING_TOGGLE_TRACKER"]
