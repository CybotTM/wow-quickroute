-- WaypointIntegration.lua
-- Integrates with TomTom and native WoW waypoint systems
local ADDON_NAME, QR = ...

-- Cache frequently-used globals for performance
local pairs, type, tostring, pcall = pairs, type, tostring, pcall
local ipairs = ipairs
local string_format = string.format
local string_lower = string.lower
local table_insert, table_concat, table_sort = table.insert, table.concat, table.sort
local CreateFrame = CreateFrame
local GetTime = GetTime
local wipe = wipe
local math_huge = math.huge
local math_abs = math.abs

local function IsCoordinate(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
        and value == value and value >= 0 and value <= 1
end

local function IsMapID(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
        and value > 0 and value < math_huge and value % 1 == 0
end

local DUNGEON_TAGS = {}
if Enum and Enum.QuestTag then
    for _, key in ipairs({ "Dungeon", "Raid", "Raid10", "Raid25", "Delve" }) do
        local tag = Enum.QuestTag[key]
        if tag ~= nil then
            DUNGEON_TAGS[tag] = true
        end
    end
end

-- Only observable matching coordinates identify a native pin as QR's output.
-- Reuse this rule for cleanup and for excluding that output from route inputs.
local function IsOwnedNativeWaypoint(owner, point)
    if not owner._lastWpNative then return false end
    local ok, owned = pcall(function()
        if not point or (issecretvalue and issecretvalue(point)) then return false end
        local mapID, position = point.uiMapID, point.position
        if not IsMapID(mapID) or not position or (issecretvalue and issecretvalue(position)) then return false end
        local x, y = position.x, position.y
        if position.GetXY then x, y = position:GetXY() end
        return IsCoordinate(x) and IsCoordinate(y) and mapID == owner._lastWpMapID
            and IsCoordinate(owner._lastWpX) and IsCoordinate(owner._lastWpY)
            and math_abs(x - owner._lastWpX) < 0.000001 and math_abs(y - owner._lastWpY) < 0.000001
    end)
    return ok and owned
end

-------------------------------------------------------------------------------
-- WaypointIntegration Module
-------------------------------------------------------------------------------
QR.WaypointIntegration = {}

local WaypointIntegration = QR.WaypointIntegration

-- Track TomTom waypoint UIDs set by QuickRoute for cleanup
WaypointIntegration._tomtomUIDs = {}

-- Module-scope source definitions (initialized after methods are defined)
local waypointSourceDefs
local activeWaypointSources

-- Event frame for waypoint events
local eventFrame = nil

-- Quest coordinate cache to avoid repeated expensive zone scans
local questCoordCache = {} -- { [questID] = { mapID, x, y, time } or { time = t } for "not found" }
local questCoordCacheOrder = {}
local questCoordCacheNext = 1
local questCoordGeneration = 0
local QUEST_COORD_CACHE_LIMIT = 256
local QUEST_COORD_CACHE_TTL = 30 -- seconds

-- TTL controls freshness; this FIFO ring also bounds retention during long
-- sessions. Refreshing an existing quest does not consume another slot.
local function CacheQuestCoordinates(questID, entry)
    if not questCoordCache[questID] then
        local oldestQuestID = questCoordCacheOrder[questCoordCacheNext]
        if oldestQuestID then
            questCoordCache[oldestQuestID] = nil
        end
        questCoordCacheOrder[questCoordCacheNext] = questID
        questCoordCacheNext = questCoordCacheNext % QUEST_COORD_CACHE_LIMIT + 1
    end
    questCoordCache[questID] = entry
end

-- Debug lines of one quest resolution. The resolver writes up to a dozen
-- lines per quest, and the trackers resolve every tracked quest again after
-- each waypoint change, zone change or /reload. In the owner's trace these
-- repeats were 77 % of the log ring (3,290 of 4,292 lines in 18 hours), which
-- then dropped 1,930 older lines. A resolution that writes the same lines as
-- the quest's last one writes one line that says so instead.
local questTranscript = nil
local lastQuestTranscript = {}
local lastQuestTranscriptCount = 0
local QUEST_TRANSCRIPT_LIMIT = 256

local function QuestDebug(msg)
    if questTranscript then
        questTranscript[#questTranscript + 1] = msg
    else
        QR:Debug(msg)
    end
end

--- Write the lines of one resolution, or one line when they repeat the
-- quest's last resolution in this session.
local function FlushQuestTranscript(questID, lines)
    if #lines == 0 then return end
    local text = table_concat(lines, "\n")
    if #lines > 1 and lastQuestTranscript[questID] == text then
        QR:Debug(string_format("Quest %d: same %d lines as the last resolution, ending: %s",
            questID, #lines, lines[#lines]))
        return
    end
    if lastQuestTranscript[questID] == nil then
        if lastQuestTranscriptCount >= QUEST_TRANSCRIPT_LIMIT then
            wipe(lastQuestTranscript)
            lastQuestTranscriptCount = 0
        end
        lastQuestTranscriptCount = lastQuestTranscriptCount + 1
    end
    lastQuestTranscript[questID] = text
    for i = 1, #lines do QR:Debug(lines[i]) end
end

-- Debounce timer for OnWaypointChanged to prevent rapid-fire recalculations
-- when quests cycle via SUPER_TRACKING_CHANGED
local waypointChangedTimer = nil
local WAYPOINT_DEBOUNCE = 0.3 -- seconds

-------------------------------------------------------------------------------
-- Waypoint Source Detection
-------------------------------------------------------------------------------

--- Check if TomTom addon is available
-- @return boolean True if TomTom is loaded
function WaypointIntegration:HasTomTom()
    return TomTom ~= nil
end

--- Get TomTom's current waypoint if available
-- @return table|nil {mapID, x, y, title} or nil if no waypoint
function WaypointIntegration:GetTomTomWaypoint()
    if not self:HasTomTom() then
        return nil
    end

    local waypoint = nil

    -- Method 1: GetClosestWaypoint (older TomTom versions)
    if TomTom.GetClosestWaypoint then
        local uid = TomTom:GetClosestWaypoint()
        if uid then
            if type(uid) == "table" then
                waypoint = uid
            elseif TomTom.waypoints and TomTom.waypoints[uid] then
                waypoint = TomTom.waypoints[uid]
            end
        end
    end

    -- Method 2: GetCrazyArrowTarget (newer TomTom versions)
    if not waypoint and TomTom.GetCrazyArrow then
        local arrow = TomTom:GetCrazyArrow()
        if arrow and arrow.waypoint then
            waypoint = arrow.waypoint
        end
    end

    -- Method 3: Direct waydb access
    if not waypoint and TomTom.waydb then
        -- Get current map
        local currentMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        if currentMapID and TomTom.waydb[currentMapID] then
            -- Get first waypoint on current map
            for _, wp in pairs(TomTom.waydb[currentMapID]) do
                waypoint = wp
                break
            end
        end
    end

    -- Method 4: Check profile waypoints
    if not waypoint and TomTom.db and TomTom.db.profile and TomTom.db.profile.waypoints then
        local currentMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        if currentMapID then
            local mapWaypoints = TomTom.db.profile.waypoints[currentMapID]
            if mapWaypoints then
                for _, wp in pairs(mapWaypoints) do
                    waypoint = wp
                    break
                end
            end
        end
    end

    if not waypoint then
        return nil
    end

    -- Extract waypoint info - TomTom stores coordinates as 0-1 range
    local mapID = waypoint.mapID or waypoint.m or waypoint[1]
    local x = waypoint.x or waypoint[2]
    local y = waypoint.y or waypoint[3]
    local title = waypoint.title or waypoint.desc or waypoint[4] or QR.L["WAYPOINT_TOMTOM"]

    -- Type-check TomTom waypoint fields to prevent bad data propagation
    if type(mapID) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then
        return nil
    end

    return {
        mapID = mapID,
        x = x,
        y = y,
        title = type(title) == "string" and title or QR.L["WAYPOINT_TOMTOM"],
    }
end

--- Check if a quest has objectives beyond a portal from the resolved zone.
-- When a quest resolves to zone A but the actual objective is in zone B
-- (accessible only via portal from A), route to B instead.
-- Example: quest in underground Harandar resolves to Eversong (surface entrance),
-- but we should route to Harandar so the pathfinder includes the portal step.
-- @param questID number The quest ID
-- @param resolvedMapID number The map ID the quest initially resolved to
-- @return number|nil portalDestMapID if quest has objectives beyond a portal, nil otherwise
-- @return number|nil x coordinate on destination map
-- @return number|nil y coordinate on destination map
local function CheckPortalThroughZone(questID, resolvedMapID)
    if not (QR.StandalonePortals and C_QuestLog and C_QuestLog.GetQuestsOnMap) then
        return nil
    end

    -- Only portals this character may take, as QR:GetAvailablePortals filters
    -- them for routing: a portal for the other faction or another class leads
    -- nowhere for us.
    local faction = QR.PlayerInfo and QR.PlayerInfo.GetFaction and QR.PlayerInfo:GetFaction()
    for _, portal in ipairs(QR.StandalonePortals) do
        local portalFaction = portal.faction or "both"
        local usable = portalFaction == "both" or not faction or portalFaction == faction
        if usable and portal.class and QR.PlayerInfo and QR.PlayerInfo.IsClass then
            usable = QR.PlayerInfo:IsClass(portal.class) and true or false
        end
        -- Check portals FROM the resolved zone
        local destMapID = nil
        if not usable then
            destMapID = nil
        elseif portal.from and portal.from.mapID == resolvedMapID and portal.to then
            destMapID = portal.to.mapID
        elseif portal.bidirectional and portal.to and portal.to.mapID == resolvedMapID and portal.from then
            destMapID = portal.from.mapID
        end

        if destMapID then
            -- Check if the quest has objectives on the portal destination map
            local questsOnDest = C_QuestLog.GetQuestsOnMap(destMapID)
            if questsOnDest then
                for _, questInfo in ipairs(questsOnDest) do
                    if questInfo.questID == questID and IsCoordinate(questInfo.x) and IsCoordinate(questInfo.y)
                        and (questInfo.x ~= 0 or questInfo.y ~= 0) then
                        -- Quest has objectives beyond the portal — route there instead
                        local x, y = questInfo.x, questInfo.y
                        QuestDebug(string_format(
                            "Quest %d: portal-through detected! %d -> %d (quest has POI at %.4f, %.4f)",
                            questID, resolvedMapID, destMapID, x, y))
                        return destMapID, x, y
                    end
                end
            end
        end
    end
    return nil
end

--- Resolve waypoint coordinates for a specific quest ID; GetQuestWaypoint
-- below calls it and writes its debug lines.
-- Uses C_QuestLog APIs (Methods 1-6) with caching and transit hub detection
-- @return table|nil {mapID, x, y, title} or nil if no coordinates found
function WaypointIntegration:_ResolveQuestWaypoint(questID, ignoreNegativeCache, scanBatch)
    if not IsMapID(questID) or not C_QuestLog then
        return nil
    end

    -- Check quest coordinate cache. The title is asked for after the cache is
    -- consulted, and remembered with the entry: a hit is by far the common case
    -- -- the cache serves most of the refreshes in a minute of walking -- and
    -- asking the client for a title it already answered was measured at 925
    -- calls a minute for 25 quests.
    local now = GetTime()
    local cached = questCoordCache[questID]
    if cached and (now - cached.time) < QUEST_COORD_CACHE_TTL then
        if cached.mapID then
            QuestDebug(string_format("Quest %d: Using cached coords map %d", questID, cached.mapID))
            return {
                mapID = cached.mapID,
                x = cached.x,
                y = cached.y,
                -- Asked for again when the entry has none: quest data streams
                -- in after login, so an early miss would otherwise freeze
                -- "Quest Objective" into the entry for the next 30 seconds.
                title = cached.title
                    or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID))
                    or QR.L["SOURCE_QUEST"],
            }
        elseif not ignoreNegativeCache then
            -- Cached "not found" result — skip for dropdown queries which retry
            QuestDebug(string_format("Quest %d: negative cache hit (no coords found previously)", questID))
            return nil
        end
    end

    local questTitle = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID) or QR.L["SOURCE_QUEST"]

    -- A tracker refresh resolves several quests on successive frames. They
    -- share map-wide API answers, never per-quest visited markers or projection
    -- answers. The caller discards this context after the refresh; quest events
    -- invalidate it even when they arrive between two queued callbacks.
    scanBatch = scanBatch or {}
    if scanBatch.generation ~= questCoordGeneration then
        wipe(scanBatch)
        scanBatch.generation = questCoordGeneration
        scanBatch.questMaps, scanBatch.queriedQuestMaps = {}, {}
        scanBatch.mapInfo, scanBatch.queriedMapInfo = {}, {}
    end
    local function GetMapInfoOnce(mapID)
        if not scanBatch.queriedMapInfo[mapID] then
            scanBatch.queriedMapInfo[mapID] = true
            scanBatch.mapInfo[mapID] = C_Map.GetMapInfo(mapID)
        end
        return scanBatch.mapInfo[mapID]
    end
    local function GetWorldChildrenOnce()
        if not scanBatch.queriedChildren then
            scanBatch.queriedChildren = true
            scanBatch.children = C_Map.GetMapChildrenInfo(947, 3, true)
        end
        return scanBatch.children
    end

    -- Every entry carries the title it was resolved with, so a later hit does
    -- not have to ask the client for it again.
    local function RememberQuestCoordinates(entry)
        -- Only a real title is kept. The fallback means the client has not
        -- loaded this quest yet, and remembering it would outlive the reason.
        if questTitle ~= QR.L["SOURCE_QUEST"] then entry.title = questTitle end
        CacheQuestCoordinates(questID, entry)
    end

    -- Build transit hub set from PortalHubs (cities that are routing intermediaries)
    local transitHubMapIDs = {}
    if QR.PortalHubs then
        for _, hubData in pairs(QR.PortalHubs) do
            if hubData and hubData.mapID then
                transitHubMapIDs[hubData.mapID] = true
            end
        end
    end
    local transitFallback = nil

    -- Check for intermediate waypoint text (e.g. "Go to Valdrakken")
    -- When GetNextWaypointText returns non-nil, the waypoint from GetNextWaypoint
    -- is an INTERMEDIATE navigation step (like a portal room), NOT the final objective.
    -- In that case, we save it as fallback and search for the actual destination.
    local isIntermediateWaypoint = false
    if C_QuestLog.GetNextWaypointText then
        local wpText = C_QuestLog.GetNextWaypointText(questID)
        if wpText and wpText ~= "" then
            questTitle = questTitle .. " - " .. wpText
            isIntermediateWaypoint = true
            QuestDebug(string_format("Quest %d: intermediate waypoint detected (text: %s)", questID, wpText))
        end
    end

    -- Method 1: GetNextWaypoint returns the actual target mapID + coordinates
    -- Works even when the quest objective is on a different map from the player
    -- Added in Patch 8.2.0
    if C_QuestLog.GetNextWaypoint then
        local wpMapID, wpX, wpY = C_QuestLog.GetNextWaypoint(questID)
        if wpMapID and wpX and wpY then
            QuestDebug(string_format("Quest %d: GetNextWaypoint -> map %d (%.4f, %.4f)", questID, wpMapID, wpX, wpY))

            -- Check if the returned map is continent/world level (mapType 0=Cosmic, 1=World, 2=Continent)
            -- Continent-level coordinates are NOT valid on zone-level maps, so we must resolve
            local useContinent = false
            if C_Map and C_Map.GetMapInfo then
                local mapInfo = GetMapInfoOnce(wpMapID)
                if mapInfo and mapInfo.mapType and mapInfo.mapType <= 2 then
                    useContinent = true
                    QuestDebug(string_format("Quest %d: map %d is continent-level (type %d), resolving to zone",
                        questID, wpMapID, mapInfo.mapType))

                    -- Resolve continent to zone
                    if C_Map.GetMapInfoAtPosition then
                        local childInfo = C_Map.GetMapInfoAtPosition(wpMapID, wpX, wpY)
                        if childInfo and childInfo.mapID and childInfo.mapID ~= wpMapID then
                            -- Got a zone - get zone-level coordinates via GetNextWaypointForMap
                            if C_QuestLog.GetNextWaypointForMap then
                                local zoneX, zoneY = C_QuestLog.GetNextWaypointForMap(questID, childInfo.mapID)
                                if zoneX and zoneY then
                                    QuestDebug(string_format("Quest %d: Resolved continent %d -> zone %d (%s) coords (%.4f, %.4f)",
                                        questID, wpMapID, childInfo.mapID, childInfo.name or "?", zoneX, zoneY))
                                    if isIntermediateWaypoint or transitHubMapIDs[childInfo.mapID] then
                                        QuestDebug(string_format("Quest %d: zone %d is intermediate/transit, scanning for final destination", questID, childInfo.mapID))
                                        transitFallback = { mapID = childInfo.mapID, x = zoneX, y = zoneY }
                                    else
                                        -- Check portal-through before returning
                                        local throughMapID, throughX, throughY = CheckPortalThroughZone(questID, childInfo.mapID)
                                        if throughMapID then
                                            RememberQuestCoordinates({ mapID = throughMapID, x = throughX, y = throughY, time = now })
                                            return {
                                                mapID = throughMapID,
                                                x = throughX,
                                                y = throughY,
                                                title = questTitle,
                                            }
                                        end
                                        RememberQuestCoordinates({ mapID = childInfo.mapID, x = zoneX, y = zoneY, time = now })
                                        return {
                                            mapID = childInfo.mapID,
                                            x = zoneX,
                                            y = zoneY,
                                            title = questTitle,
                                        }
                                    end
                                end
                            end
                            -- Fallback: use zone mapID but skip continent coords (let methods below handle it)
                            QuestDebug(string_format("Quest %d: Resolved to zone %d but couldn't get zone coords, falling through",
                                questID, childInfo.mapID))
                        end
                    end
                    -- Fall through to other methods for zone-level coordinates
                end
            end

            if not useContinent then
                if isIntermediateWaypoint or transitHubMapIDs[wpMapID] then
                    QuestDebug(string_format("Quest %d: waypoint map %d is %s, scanning for final destination",
                        questID, wpMapID, isIntermediateWaypoint and "intermediate" or "transit hub"))
                    transitFallback = { mapID = wpMapID, x = wpX, y = wpY }
                    -- Fall through to Methods 2-5 to find actual objective
                else
                    -- Check if quest has objectives beyond a portal from this zone
                    local throughMapID, throughX, throughY = CheckPortalThroughZone(questID, wpMapID)
                    if throughMapID then
                        RememberQuestCoordinates({ mapID = throughMapID, x = throughX, y = throughY, time = now })
                        return {
                            mapID = throughMapID,
                            x = throughX,
                            y = throughY,
                            title = questTitle,
                        }
                    end
                    RememberQuestCoordinates({ mapID = wpMapID, x = wpX, y = wpY, time = now })
                    return {
                        mapID = wpMapID,
                        x = wpX,
                        y = wpY,
                        title = questTitle,
                    }
                end
            end
        end
    end

    -- Method 2: GetNextWaypointForMap projects the objective onto a specific map
    -- Signature: C_QuestLog.GetNextWaypointForMap(questID, uiMapID) -> x, y
    -- NOTE: Skip when intermediate - GetNextWaypointForMap also returns projected
    -- intermediate waypoints, not the actual objective location
    local playerMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not isIntermediateWaypoint and playerMapID and C_QuestLog.GetNextWaypointForMap then
        local wpX, wpY = C_QuestLog.GetNextWaypointForMap(questID, playerMapID)
        if wpX and wpY and not (transitFallback and transitHubMapIDs[playerMapID]) then
            QuestDebug(string_format("Quest %d: GetNextWaypointForMap -> (%.4f, %.4f) on map %d", questID, wpX, wpY, playerMapID))
            -- Check if quest has objectives beyond a portal from this zone
            local throughMapID, throughX, throughY = CheckPortalThroughZone(questID, playerMapID)
            if throughMapID then
                RememberQuestCoordinates({ mapID = throughMapID, x = throughX, y = throughY, time = now })
                return {
                    mapID = throughMapID,
                    x = throughX,
                    y = throughY,
                    title = questTitle,
                }
            end
            RememberQuestCoordinates({ mapID = playerMapID, x = wpX, y = wpY, time = now })
            return {
                mapID = playerMapID,
                x = wpX,
                y = wpY,
                title = questTitle,
            }
        end
    end

    -- Visited maps belong to this quest, while both populated and empty map
    -- answers serve every quest in this refresh. Sharing visited markers would
    -- silently skip the second quest's objective on an already fetched map.
    local scannedMaps = {}
    local function GetQuestsOnMapOnce(mapID)
        scannedMaps[mapID] = true
        if not scanBatch.queriedQuestMaps[mapID] then
            scanBatch.queriedQuestMaps[mapID] = true
            scanBatch.questMaps[mapID] = C_QuestLog.GetQuestsOnMap(mapID)
        end
        return scanBatch.questMaps[mapID]
    end

    -- Method 3: GetQuestsOnMap returns all quests with POIs on a specific map
    if playerMapID and C_QuestLog.GetQuestsOnMap then
        local questsOnMap = GetQuestsOnMapOnce(playerMapID)
        if questsOnMap then
            for _, questInfo in ipairs(questsOnMap) do
                if questInfo.questID == questID then
                    local qx, qy = questInfo.x, questInfo.y
                    if qx and qy and (qx ~= 0 or qy ~= 0) and not (transitFallback and transitHubMapIDs[playerMapID]) then
                        QuestDebug(string_format("Quest %d: GetQuestsOnMap -> (%.4f, %.4f)", questID, qx, qy))
                        RememberQuestCoordinates({ mapID = playerMapID, x = qx, y = qy, time = now })
                        return {
                            mapID = playerMapID,
                            x = qx,
                            y = qy,
                            title = questTitle,
                        }
                    end
                end
            end
        end
    end

    -- Method 3b: Broad scan using GetQuestsOnMap across all zone maps
    -- GetQuestsOnMap returns actual objective POIs (not intermediate waypoints),
    -- making it reliable for finding the true destination when Method 1 returned an intermediate step.
    -- Only runs when intermediate waypoint is detected and Method 3 didn't find the objective on player's map.
    if isIntermediateWaypoint and C_QuestLog.GetQuestsOnMap then
        QuestDebug(string_format("Quest %d: Broad GetQuestsOnMap scan for actual objective", questID))
        -- Phase 1: Scan all known zones from QR.Continents
        if QR.Continents then
            for _, continentData in pairs(QR.Continents) do
                for _, zoneID in ipairs(continentData.zones) do
                    if not scannedMaps[zoneID] then
                        local questsOnMap = GetQuestsOnMapOnce(zoneID)
                        if questsOnMap then
                            for _, questInfo in ipairs(questsOnMap) do
                                if questInfo.questID == questID then
                                    local qx, qy = questInfo.x, questInfo.y
                                    if qx and qy and (qx ~= 0 or qy ~= 0) then
                                        QuestDebug(string_format("Quest %d: Broad GetQuestsOnMap found objective on map %d (%.4f, %.4f)", questID, zoneID, qx, qy))
                                        RememberQuestCoordinates({ mapID = zoneID, x = qx, y = qy, time = now })
                                        return {
                                            mapID = zoneID,
                                            x = qx,
                                            y = qy,
                                            title = questTitle,
                                        }
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Phase 2: Dynamic map discovery via C_Map.GetMapChildrenInfo
        -- Catches zones not in our hardcoded list (e.g. Tazavesh, instance zones)
        -- World map (947) -> all descendant zone maps (mapType 3)
        -- Only returns results for ROUTABLE zones (known continent) — unroutable maps
        -- (e.g. K'aresh) are skipped so the transit fallback is used instead.
        if C_Map and C_Map.GetMapChildrenInfo then
            local childMaps = GetWorldChildrenOnce()
            if childMaps then
                for _, childInfo in ipairs(childMaps) do
                    local childMapID = childInfo.mapID
                    if childMapID and not scannedMaps[childMapID] then
                        local questsOnMap = GetQuestsOnMapOnce(childMapID)
                        if questsOnMap then
                            for _, questInfo in ipairs(questsOnMap) do
                                if questInfo.questID == questID then
                                    local qx, qy = questInfo.x, questInfo.y
                                    if qx and qy and (qx ~= 0 or qy ~= 0) then
                                        -- Verify the zone is routable (has a known continent)
                                        local continent = QR.GetContinentForZone and QR.GetContinentForZone(childMapID)
                                        if continent then
                                            QuestDebug(string_format("Quest %d: Dynamic scan found routable objective on map %d (%s) (%.4f, %.4f)",
                                                questID, childMapID, childInfo.name or "?", qx, qy))
                                            RememberQuestCoordinates({ mapID = childMapID, x = qx, y = qy, time = now })
                                            return {
                                                mapID = childMapID,
                                                x = qx,
                                                y = qy,
                                                title = questTitle,
                                            }
                                        else
                                            QuestDebug(string_format("Quest %d: Dynamic scan found objective on map %d (%s) but zone is not routable, skipping",
                                                questID, childMapID, childInfo.name or "?"))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- Method 4: For world quests, try C_TaskQuest.GetQuestLocation
    if playerMapID and C_TaskQuest and C_TaskQuest.GetQuestLocation then
        local tqX, tqY = C_TaskQuest.GetQuestLocation(questID, playerMapID)
        if tqX and tqY and (tqX ~= 0 or tqY ~= 0) and not (transitFallback and transitHubMapIDs[playerMapID]) then
            QuestDebug(string_format("Quest %d: TaskQuest.GetQuestLocation -> (%.4f, %.4f)", questID, tqX, tqY))
            RememberQuestCoordinates({ mapID = playerMapID, x = tqX, y = tqY, time = now })
            return {
                mapID = playerMapID,
                x = tqX,
                y = tqY,
                title = questTitle,
            }
        end
    end

    -- Method 5: Broad scan - try GetNextWaypointForMap on all known zone maps
    -- Only runs when faster methods fail; result is cached to avoid repeated scans
    -- NOTE: Skip when intermediate - GetNextWaypointForMap projects intermediate waypoints
    -- onto zone maps, causing false positives (e.g. Elwynn Forest for a Stormwind portal waypoint)
    if not isIntermediateWaypoint and C_QuestLog.GetNextWaypointForMap and QR.Continents then
        for _, continentData in pairs(QR.Continents) do
            for _, zoneID in ipairs(continentData.zones) do
                if zoneID ~= playerMapID then  -- already checked player's map in Method 2
                    local wpX, wpY = C_QuestLog.GetNextWaypointForMap(questID, zoneID)
                    if wpX and wpY and not transitHubMapIDs[zoneID] then
                        QuestDebug(string_format("Quest %d: Broad scan found on map %d (%.4f, %.4f)", questID, zoneID, wpX, wpY))
                        RememberQuestCoordinates({ mapID = zoneID, x = wpX, y = wpY, time = now })
                        return {
                            mapID = zoneID,
                            x = wpX,
                            y = wpY,
                            title = questTitle,
                        }
                    end
                end
            end
        end
    end

    -- Resolve quest log header (shared by Methods 5b, 6, and final fallback)
    local questHeader = nil
    if C_QuestLog.GetHeaderIndexForQuest then
        local headerIndex = C_QuestLog.GetHeaderIndexForQuest(questID)
        if headerIndex and C_QuestLog.GetInfo then
            local headerInfo = C_QuestLog.GetInfo(headerIndex)
            if headerInfo and headerInfo.title then
                questHeader = headerInfo.title
            end
        end
    end

    -- Method 5b: Header → zone name match → GetQuestsOnMap
    -- The quest log header often IS the zone name (e.g. "Insel von Dorn", "Immersangwald").
    -- Check GetQuestsOnMap for the matching zone to get precise quest POI coordinates.
    if questHeader and C_QuestLog.GetQuestsOnMap and QR.Continents then
        QuestDebug(string_format("Quest %d: quest log header = %q, checking zone match", questID, questHeader))
        local headerLower = string_lower(questHeader)
        for _, continentData in pairs(QR.Continents) do
            for _, zoneID in ipairs(continentData.zones) do
                if C_Map and C_Map.GetMapInfo then
                    local mapInfo = GetMapInfoOnce(zoneID)
                    if mapInfo and mapInfo.name and string_lower(mapInfo.name) == headerLower then
                        local questsOnMap = GetQuestsOnMapOnce(zoneID)
                        if questsOnMap then
                            for _, questInfo in ipairs(questsOnMap) do
                                if questInfo.questID == questID then
                                    local qx, qy = questInfo.x, questInfo.y
                                    if qx and qy and (qx ~= 0 or qy ~= 0) then
                                        QuestDebug(string_format("Quest %d: header %q -> zone %d, GetQuestsOnMap (%.4f, %.4f)",
                                            questID, questHeader, zoneID, qx, qy))
                                        RememberQuestCoordinates({ mapID = zoneID, x = qx, y = qy, time = now })
                                        return {
                                            mapID = zoneID,
                                            x = qx,
                                            y = qy,
                                            title = questTitle,
                                        }
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- Method 6: Dungeon/raid quest entrance fallback
    -- When quest coordinate APIs fail, use the quest log header to identify
    -- the dungeon/zone and route to its entrance via DungeonData.
    -- Strategies: (a) highlights→unique entrance, (b) header→dungeon, (c) title prefix→dungeon
    if QR.DungeonData and QR.DungeonData.scanned then
        -- Check if quest is dungeon/raid type via Enum.QuestTag constants
        local isDungeonQuest = false
        if C_QuestLog.GetQuestTagInfo then
            local okTag, tagInfo = pcall(C_QuestLog.GetQuestTagInfo, questID)
            if okTag and tagInfo and tagInfo.tagID and not (issecretvalue and issecretvalue(tagInfo.tagID)) then
                isDungeonQuest = DUNGEON_TAGS[tagInfo.tagID] or false
            end
        end

        -- Compare the resolved target instance, not merely whether the player
        -- is inside any dungeon: a quest can require a different instance.
        --
        -- GetInstanceForGameMap takes a game map id, which is the 8th value of
        -- GetInstanceInfo. playerMapID is a UI map id from C_Map, another
        -- namespace: passing it answered nil, or another instance, so a player
        -- already inside the quest's dungeon was sent back to its entrance.
        local playerInstanceID
        if isDungeonQuest and IsInInstance and IsInInstance() then
            if _G.GetInstanceInfo and C_EncounterJournal and C_EncounterJournal.GetInstanceForGameMap then
                local ok, _, _, _, _, _, _, _, instanceMapID = pcall(_G.GetInstanceInfo)
                if ok and type(instanceMapID) == "number" then
                    playerInstanceID = C_EncounterJournal.GetInstanceForGameMap(instanceMapID)
                end
            end
        end

        -- Strategy (6a): GetQuestAdditionalHighlights → GetDungeonEntrancesForMap
        -- Stronger than header matching: uses Blizzard's quest→map→entrance chain directly
        if isDungeonQuest and C_QuestLog.GetQuestAdditionalHighlights then
            local highlightMapID, _, _, dungeons, _ = C_QuestLog.GetQuestAdditionalHighlights(questID)
            if highlightMapID and dungeons then
                QuestDebug(string_format("Quest %d: GetQuestAdditionalHighlights -> map %d (dungeons=true)", questID, highlightMapID))
                if C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap then
                    local entrances = C_EncounterJournal.GetDungeonEntrancesForMap(highlightMapID)
                    if entrances and #entrances == 1 then
                        local entrance = entrances[1]
                        if playerInstanceID and entrance.journalInstanceID == playerInstanceID then
                            RememberQuestCoordinates({ time = now })
                            return nil
                        end
                        local ex, ey
                        if entrance.position then
                            if entrance.position.GetXY then
                                ex, ey = entrance.position:GetXY()
                            end
                            if not ex or not ey then
                                ex, ey = entrance.position.x, entrance.position.y
                            end
                        end
                        if ex and ey then
                            QuestDebug(string_format("Quest %d: Entrance %q at map %d (%.4f, %.4f)",
                                questID, entrance.name or "?", highlightMapID, ex, ey))
                            RememberQuestCoordinates({ mapID = highlightMapID, x = ex, y = ey, time = now })
                            return {
                                mapID = highlightMapID,
                                x = ex,
                                y = ey,
                                title = questTitle,
                            }
                        end
                    end
                end
            end
        end

        if questHeader then
            -- Search DungeonData for an instance matching the header name
            for instanceID, inst in pairs(QR.DungeonData.instances) do
                if inst.name and inst.zoneMapID and inst.x and inst.y then
                    if string_lower(inst.name) == string_lower(questHeader) then
                        if playerInstanceID == instanceID then RememberQuestCoordinates({ time = now }); return nil end
                        QuestDebug(string_format("Quest %d: header matches dungeon %q (instance %d) at map %d",
                            questID, inst.name, instanceID, inst.zoneMapID))
                        RememberQuestCoordinates({ mapID = inst.zoneMapID, x = inst.x, y = inst.y, time = now })
                        return {
                            mapID = inst.zoneMapID,
                            x = inst.x,
                            y = inst.y,
                            title = questTitle,
                        }
                    end
                end
            end
        end

        -- Strategy (b): Extract quest title prefix (text before ":") and match
        -- e.g. "Der Seelenschlund: Vom Sturm gehämmert" → "Der Seelenschlund"
        if isDungeonQuest or questHeader then
            local titlePrefix = questTitle and questTitle:match("^([^:]+):")
            if titlePrefix then
                titlePrefix = titlePrefix:trim()
                QuestDebug(string_format("Quest %d: trying title prefix %q", questID, titlePrefix))

                for instanceID, inst in pairs(QR.DungeonData.instances) do
                    if inst.name and inst.zoneMapID and inst.x and inst.y then
                        if string_lower(inst.name) == string_lower(titlePrefix) then
                            if playerInstanceID == instanceID then RememberQuestCoordinates({ time = now }); return nil end
                            QuestDebug(string_format("Quest %d: title prefix matches dungeon %q (instance %d) at map %d",
                                questID, inst.name, instanceID, inst.zoneMapID))
                            RememberQuestCoordinates({ mapID = inst.zoneMapID, x = inst.x, y = inst.y, time = now })
                            return {
                                mapID = inst.zoneMapID,
                                x = inst.x,
                                y = inst.y,
                                title = questTitle,
                            }
                        end
                    end
                end

                -- A zone-name match does not locate the objective. Continue to
                -- real POI lookups rather than manufacturing the zone midpoint.
            end
        end
    end

    -- Method 7: Final fallback — broad GetQuestsOnMap scan across all known zones
    -- Expensive but catches quests that have map POIs but no waypoint data from Methods 1-5.
    -- Only reaches here when all faster methods failed.
    if C_QuestLog.GetQuestsOnMap and QR.Continents then
        QuestDebug(string_format("Quest %d: final fallback — broad GetQuestsOnMap scan", questID))
        for _, continentData in pairs(QR.Continents) do
            for _, zoneID in ipairs(continentData.zones) do
                if not scannedMaps[zoneID] then
                    local questsOnMap = GetQuestsOnMapOnce(zoneID)
                    if questsOnMap then
                        for _, questInfo in ipairs(questsOnMap) do
                            if questInfo.questID == questID then
                                local qx, qy = questInfo.x, questInfo.y
                                if qx and qy and (qx ~= 0 or qy ~= 0) then
                                    QuestDebug(string_format("Quest %d: broad GetQuestsOnMap found on map %d (%.4f, %.4f)",
                                        questID, zoneID, qx, qy))
                                    RememberQuestCoordinates({ mapID = zoneID, x = qx, y = qy, time = now })
                                    return {
                                        mapID = zoneID,
                                        x = qx,
                                        y = qy,
                                        title = questTitle,
                                    }
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Phase 2: Dynamic map discovery for zones not in our hardcoded list
        if C_Map and C_Map.GetMapChildrenInfo then
            local childMaps = GetWorldChildrenOnce()
            if childMaps then
                for _, childInfo in ipairs(childMaps) do
                    local childMapID = childInfo.mapID
                    if childMapID and not scannedMaps[childMapID] then
                        local questsOnMap = GetQuestsOnMapOnce(childMapID)
                        if questsOnMap then
                            for _, questInfo in ipairs(questsOnMap) do
                                if questInfo.questID == questID then
                                    local qx, qy = questInfo.x, questInfo.y
                                    if qx and qy and (qx ~= 0 or qy ~= 0) then
                                        local continent = QR.GetContinentForZone and QR.GetContinentForZone(childMapID)
                                        if continent then
                                            QuestDebug(string_format("Quest %d: dynamic scan found on routable map %d (%s) (%.4f, %.4f)",
                                                questID, childMapID, childInfo.name or "?", qx, qy))
                                            RememberQuestCoordinates({ mapID = childMapID, x = qx, y = qy, time = now })
                                            return {
                                                mapID = childMapID,
                                                x = qx,
                                                y = qy,
                                                title = questTitle,
                                            }
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- The transit-hub fallback is by definition the last resort, so it runs
    -- after every other method rather than before Methods 5b, 6 and 7. It used
    -- to sit above them and return as soon as it was set, which made the
    -- dungeon-entrance resolution below unreachable for any quest that had a
    -- transit hub.
    if transitFallback then
        QuestDebug(string_format("Quest %d: no better destination found, using transit hub fallback map %d", questID, transitFallback.mapID))
        RememberQuestCoordinates({ mapID = transitFallback.mapID, x = transitFallback.x, y = transitFallback.y, time = now })
        return { mapID = transitFallback.mapID, x = transitFallback.x, y = transitFallback.y, title = questTitle }
    end

    -- No coordinates found from any API - cache negative result to avoid repeated scans
    QuestDebug(string_format("Quest %d (%s): no coordinates found from any API", questID, questTitle))
    RememberQuestCoordinates({ time = now })
    return nil
end

--- Get waypoint coordinates for a specific quest ID. The resolution's debug
-- lines are written when it ends (see FlushQuestTranscript).
-- @param questID number The quest ID to resolve coordinates for
-- @param ignoreNegativeCache boolean If true, bypass "not found" cache entries (for dropdown queries)
-- @param scanBatch table|nil Map answers shared only by one caller-owned refresh
-- @return table|nil {mapID, x, y, title} or nil if no coordinates found
function WaypointIntegration:GetQuestWaypoint(questID, ignoreNegativeCache, scanBatch)
    questTranscript = {}
    local ok, result = pcall(self._ResolveQuestWaypoint, self, questID, ignoreNegativeCache, scanBatch)
    local lines = questTranscript
    questTranscript = nil
    FlushQuestTranscript(questID, lines)
    if not ok then error(result, 0) end
    return result
end

--- Clear the quest coordinate cache (used by tests and when quest state changes significantly)
function WaypointIntegration:ClearQuestCoordCache()
    questCoordGeneration = questCoordGeneration + 1
    wipe(questCoordCache)
    wipe(questCoordCacheOrder)
    questCoordCacheNext = 1
end

--- Get waypoint from super-tracked quest
-- Thin wrapper around GetQuestWaypoint using C_SuperTrack API
-- @return table|nil {mapID, x, y, title} or nil if no tracked quest waypoint
function WaypointIntegration:GetSuperTrackedWaypoint()
    if not (C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID) then
        return nil
    end
    local questID = C_SuperTrack.GetSuperTrackedQuestID()
    if not questID or questID == 0 then
        return nil
    end
    return self:GetQuestWaypoint(questID)
end

--- Get waypoints for all watched (tracked) quests except the super-tracked one
-- @param scanBatch table|nil Map answers shared across quests in this batch
-- @return table Array of {questID, title, mapID, x, y, zoneName}
function WaypointIntegration:GetWatchedQuestWaypoints(scanBatch)
    local results = {}
    scanBatch = scanBatch or {}

    if not (C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex) then
        QR:Debug("GetWatchedQuestWaypoints: C_QuestLog watch APIs not available")
        return results
    end

    -- Get the super-tracked quest ID to exclude it (already shown in Active Waypoints)
    local superTrackedID = 0
    if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        superTrackedID = C_SuperTrack.GetSuperTrackedQuestID() or 0
    end

    local numWatches = C_QuestLog.GetNumQuestWatches() or 0
    QR:Debug(string_format("GetWatchedQuestWaypoints: %d watches, super-tracked=%d", numWatches, superTrackedID))

    local seen = {} -- dedup protection for duplicate quest IDs
    local skipped = 0
    local errors = 0
    for i = 1, numWatches do
        local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if questID and questID ~= 0 and questID ~= superTrackedID and not seen[questID] then
            seen[questID] = true
            -- pcall per-quest so one erroring quest doesn't kill all others
            local ok, wp = pcall(self.GetQuestWaypoint, self, questID, true, scanBatch)
            if not ok then
                errors = errors + 1
                QR:Debug(string_format("GetWatchedQuestWaypoints: quest %d errored: %s", questID, tostring(wp)))
            elseif wp and wp.mapID then
                -- Get localized zone name for the tag
                local zoneName = ""
                if C_Map and C_Map.GetMapInfo then
                    local mapInfo = C_Map.GetMapInfo(wp.mapID)
                    if mapInfo and mapInfo.name then
                        zoneName = mapInfo.name
                    end
                end
                table_insert(results, {
                    questID = questID,
                    title = wp.title or "?",
                    mapID = wp.mapID,
                    x = wp.x,
                    y = wp.y,
                    zoneName = zoneName,
                })
            else
                skipped = skipped + 1
                QR:Debug(string_format("GetWatchedQuestWaypoints: quest %d has no resolvable coords", questID))
            end
        end
    end

    -- Sort alphabetically by title for consistent display
    table_sort(results, function(a, b) return (a.title or "") < (b.title or "") end)

    if errors > 0 then
        QR:Debug(string_format("GetWatchedQuestWaypoints: resolved %d quests, skipped %d, errors %d", #results, skipped, errors))
    else
        QR:Debug(string_format("GetWatchedQuestWaypoints: resolved %d quests, skipped %d", #results, skipped))
    end
    return results
end

--- Include unwatched log quests plus objective and available quest-giver pins
-- exposed for the viewed/player map. No worldwide quest/NPC catalogue exists in
-- these APIs; unavailable coordinates are deliberately omitted.
function WaypointIntegration:GetSearchQuestWaypoints()
    local scanBatch = {}
    local results = self:GetWatchedQuestWaypoints(scanBatch)
    local seen = {}
    for _, quest in ipairs(results) do seen[quest.questID] = true end
    local superID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    if superID then seen[superID] = true end

    local function Add(questID, waypoint)
        if not IsMapID(questID) or seen[questID] or type(waypoint) ~= "table"
            or not IsMapID(waypoint.mapID) or not IsCoordinate(waypoint.x) or not IsCoordinate(waypoint.y) then return end
        local title = waypoint.title
        if not title and C_QuestLog and C_QuestLog.GetTitleForQuestID then title = C_QuestLog.GetTitleForQuestID(questID) end
        if not title and C_TaskQuest and C_TaskQuest.GetQuestInfoByQuestID then title = C_TaskQuest.GetQuestInfoByQuestID(questID) end
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(waypoint.mapID)
        table_insert(results, { questID = questID, title = title or (QR.L["SOURCE_QUEST"] .. " " .. questID),
            mapID = waypoint.mapID, x = waypoint.x, y = waypoint.y, zoneName = info and info.name or "" })
        seen[questID] = true
    end

    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local count = C_QuestLog.GetNumQuestLogEntries() or 0
        for index = 1, count do
            local ok, info = pcall(C_QuestLog.GetInfo, index)
            if ok and info and not info.isHeader and IsMapID(info.questID) and not seen[info.questID] then
                local resolved, wp = pcall(self.GetQuestWaypoint, self, info.questID, false, scanBatch)
                if resolved then pcall(Add, info.questID, wp) end
            end
        end
    end

    local maps = {}
    local viewed = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    local current = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if IsMapID(viewed) then maps[viewed] = true end
    if IsMapID(current) then maps[current] = true end
    for mapID in pairs(maps) do
        local providers = {
            C_QuestLog and C_QuestLog.GetQuestsOnMap,
            C_TaskQuest and C_TaskQuest.GetQuestsOnMap,
            _G.C_QuestLine and _G.C_QuestLine.GetAvailableQuestLines,
        }
        -- Numeric traversal retains later optional providers when earlier ones are nil.
        for index = 1, 3 do
            if providers[index] then
                local ok, entries = pcall(providers[index], mapID)
                if ok and type(entries) == "table" then
                    for _, entry in ipairs(entries) do
                        if not entry.isHidden then
                            pcall(Add, entry.questID, { mapID = mapID, x = entry.x, y = entry.y,
                                title = entry.questName or entry.title })
                        end
                    end
                end
            end
        end
    end
    table_sort(results, function(a, b) return (a.title or "") < (b.title or "") end)
    return results
end

--- Find super-tracked map pin (TaxiNode, AreaPOI, DigSite, etc.) when no
-- user waypoint is set.
local function GetSuperTrackedMapPinWaypoint(self)
    if not (C_SuperTrack and C_SuperTrack.GetSuperTrackedMapPin) then return nil end
    local ok, _, pinID = pcall(C_SuperTrack.GetSuperTrackedMapPin)
    if not ok or not pinID or (issecretvalue and issecretvalue(pinID)) or pinID == 0 then
        return nil
    end

    local candidates = {}
    local playerMap = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if IsMapID(playerMap) then table_insert(candidates, playerMap) end
    local viewedMap = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    if IsMapID(viewedMap) and viewedMap ~= playerMap then table_insert(candidates, viewedMap) end

    for _, candidateMapID in ipairs(candidates) do
        local x, y, desc
        if C_SuperTrack.GetNextWaypointForMap then
            local wOk, wx, wy, wDesc = pcall(C_SuperTrack.GetNextWaypointForMap, candidateMapID)
            if wOk and IsCoordinate(wx) and IsCoordinate(wy) then
                x, y, desc = wx, wy, wDesc
            end
        end
        local title
        if C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIInfo then
            local pOk, info = pcall(C_AreaPoiInfo.GetAreaPOIInfo, candidateMapID, pinID)
            if pOk and type(info) == "table" then
                if not (issecretvalue and issecretvalue(info.name)) and type(info.name) == "string" then
                    title = info.name
                end
                if (not x or not y) and info.position then
                    local px, py = info.position.x, info.position.y
                    if info.position.GetXY then px, py = info.position:GetXY() end
                    if IsCoordinate(px) and IsCoordinate(py) then
                        x, y = px, py
                    end
                end
            end
        end
        if IsCoordinate(x) and IsCoordinate(y) then
            local resolvedMapID = candidateMapID
            if QR.PathCalculator and QR.PathCalculator.ResolveMapPosition then
                resolvedMapID, x, y = QR.PathCalculator:ResolveMapPosition(resolvedMapID, x, y)
            end
            if IsMapID(resolvedMapID) and IsCoordinate(x) and IsCoordinate(y) then
                if not title then
                    title = type(desc) == "string" and not (issecretvalue and issecretvalue(desc)) and desc ~= "" and desc or nil
                end
                if not title and C_Map and C_Map.GetMapInfo then
                    local mapInfo = C_Map.GetMapInfo(resolvedMapID)
                    title = mapInfo and mapInfo.name or QR.L["SOURCE_MAP_PIN"]
                end
                return { mapID = resolvedMapID, x = x, y = y, title = title or QR.L["SOURCE_MAP_PIN"] }
            end
        end
    end
    return nil
end

--- Restore a previously snapshotted user map pin if one was saved before QR
-- placed a native step waypoint.
function WaypointIntegration:RestoreSavedUserMapPin()
    local saved = self._savedUserMapPin
    if not saved then return false end
    self._savedUserMapPin = nil
    if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
        return false
    end
    local wasSetting = self._settingWaypoint
    self._settingWaypoint = true
    local ok = pcall(function()
        local uiMapPoint = UiMapPoint.CreateFromCoordinates(saved.uiMapID, saved.x, saved.y)
        C_Map.SetUserWaypoint(uiMapPoint)
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
    end)
    self._settingWaypoint = wasSetting
    return ok
end

--- Get the user's map pin (manual waypoint or super-tracked map pin)
-- Uses C_Map.HasUserWaypoint and C_Map.GetUserWaypoint, falling back to
-- C_SuperTrack.GetSuperTrackedMapPin for non-user map pins.
-- @return table|nil {mapID, x, y, title} or nil if no map pin
function WaypointIntegration:GetMapPing()
    -- Check API availability and if user has set a waypoint on the map
    if not (C_Map and C_Map.HasUserWaypoint and C_Map.GetUserWaypoint) then
        return GetSuperTrackedMapPinWaypoint(self)
    end
    local okHas, hasWp = pcall(C_Map.HasUserWaypoint)
    if not okHas or not QR.IsPublicBoolean(hasWp) or not hasWp then
        return GetSuperTrackedMapPinWaypoint(self)
    end

    local okPoint, point = pcall(C_Map.GetUserWaypoint)
    if not okPoint or not point or (issecretvalue and issecretvalue(point)) then
        return GetSuperTrackedMapPinWaypoint(self)
    end
    -- A QR navigation arrow marks an intermediate step, not a new user target.
    -- Keeping it out of the input list lets a newly tracked quest take effect.
    if IsOwnedNativeWaypoint(self, point) then
        return GetSuperTrackedMapPinWaypoint(self)
    end

    -- point is a UiMapPoint with mapID and position
    local mapID = point.uiMapID
    local position = point.position

    -- Fallback: use the map the player is currently viewing or the player's current map
    if not mapID or mapID == 0 then
        -- Try WorldMapFrame's current map first (if map is open)
        if WorldMapFrame and WorldMapFrame.GetMapID then
            mapID = WorldMapFrame:GetMapID()
        end
        -- Final fallback: player's current zone
        if not mapID or mapID == 0 then
            mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        end
    end

    if not position or (issecretvalue and issecretvalue(position)) then
        return nil
    end

    local x, y = position.x, position.y
    if position.GetXY then
        local okXY, px, py = pcall(position.GetXY, position)
        if okXY then x, y = px, py end
    end
    if not IsCoordinate(x) or not IsCoordinate(y) then
        return nil
    end
    if QR.PathCalculator and QR.PathCalculator.ResolveMapPosition then
        mapID, x, y = QR.PathCalculator:ResolveMapPosition(mapID, x, y)
    end
    if not IsMapID(mapID) or not IsCoordinate(x) or not IsCoordinate(y) then return nil end

    -- Use zone name as title (more useful than generic "Map Pin")
    local title = QR.L["SOURCE_MAP_PIN"]
    if mapID and C_Map and C_Map.GetMapInfo then
        local mapInfo = C_Map.GetMapInfo(mapID)
        if mapInfo and mapInfo.name then
            title = mapInfo.name
        end
    end

    return {
        mapID = mapID,
        x = x,
        y = y,
        title = title,
    }
end

-------------------------------------------------------------------------------
-- Active Waypoint Selection
-------------------------------------------------------------------------------

--- Get the current active waypoint from any source
-- Priority is configurable via QR.db.waypointPriority
-- @return table|nil waypoint {mapID, x, y, title}
-- @return string|nil source "mappin", "tomtom", "quest", or nil
function WaypointIntegration:GetActiveWaypoint()
    local priority = QR.db and QR.db.waypointPriority or "mappin"

    local sources = activeWaypointSources

    -- Define order based on priority setting
    -- When a quest is super-tracked, auto-promote quest above TomTom.
    -- TomTom's GetClosestWaypoint returns the geographically closest waypoint
    -- from ALL set waypoints, which is often unrelated to the current quest.
    local hasSuperTrackedQuest = self:GetSuperTrackedQuestIDSafe() ~= nil
    local order
    if priority == "quest" then
        order = {"quest", "mappin", "tomtom"}
    elseif priority == "tomtom" then
        order = {"tomtom", "mappin", "quest"}
    elseif hasSuperTrackedQuest then
        -- Default with super-tracked quest: quest wins over TomTom's random closest
        order = {"mappin", "quest", "tomtom"}
    else
        -- Default: "mappin"
        order = {"mappin", "tomtom", "quest"}
    end

    for _, src in ipairs(order) do
        local wp = sources[src]()
        if wp then return wp, src end
    end
    return nil, nil
end

--- Get all currently available waypoints from all sources
-- @return table Array of {key, waypoint, label} entries
function WaypointIntegration:GetAllAvailableWaypoints()
    local available = {}
    local L = QR.L
    for _, src in ipairs(waypointSourceDefs) do
        local wp = src.getter()
        if wp then
            local label = L[src.labelKey]
            if wp.title and wp.title ~= "" then
                label = label .. ": " .. wp.title
            end
            table_insert(available, { key = src.key, waypoint = wp, label = label })
        end
    end
    return available
end

-------------------------------------------------------------------------------
-- Path Calculation Integration
-------------------------------------------------------------------------------

--- Calculate the path to the active waypoint across frames.
-- The search yields between frames rather than running to completion inside
-- one, so a long calculation does not hold the client.
-- The failure reason travels with the empty result so the caller can tell
-- "cannot reach" from "cannot currently establish a route".
-- @param callback function Receives (result, failure). The result carries the
--   waypoint and the source it came from
-- @param onSuperseded function|nil Called instead when another consumer of the
--   route panel replaces this request, so the caller can give up its state
-- @return boolean False when there is no active waypoint to route to
function WaypointIntegration:CalculatePathToWaypointAsync(callback, onSuperseded)
    local waypoint, source = self:GetActiveWaypoint()
    if not waypoint then
        if type(callback) == "function" then callback(nil, nil) end
        return false
    end

    -- Detect if player is inside an instance
    local inInstance = IsInInstance()
    if inInstance then
        QR:Log("WARN", "Player is inside instance, pathfinding may be limited")
    end

    QR.PathCalculator:CalculatePathAsync(
        waypoint.mapID,
        waypoint.x,
        waypoint.y,
        waypoint.title,
        function(result, failure)
            if result then
                result.waypoint = waypoint
                result.waypointSource = source
            end
            if type(callback) == "function" then callback(result, failure) end
        end,
        { consumer = QR.ROUTE_CONSUMER.ROUTE_PANEL, onSuperseded = onSuperseded }
    )
    return true
end

-------------------------------------------------------------------------------
-- Event Handling and Hooks
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
-- Diagnostic trace of waypoint triggers
-------------------------------------------------------------------------------

local MAX_PENDING_TRIGGERS = 8

--- The tracking state at this moment, as scalar fields for the trace.
-- Every API is guarded: the two clients do not offer the same ones.
--
-- Only state the client reports is read here. The waypoint itself is never
-- resolved for the trace: resolving a quest whose coordinates are not loaded
-- yet caches "not found" for that quest, so tracing at trigger time would
-- change what the debounced change finds. The waypoint is passed in by
-- _ProcessWaypointChange, which resolves it anyway.
-- @param waypoint table|nil The waypoint already resolved by the caller
-- @param source string|nil Its source
function WaypointIntegration:CollectTraceContext(waypoint, source)
    local f = {
        settingWaypoint = self._settingWaypoint and true or false,
        autoDestination = QR.db and QR.db.autoDestination and true or false,
        destinationLocked = QR.db and QR.db.destinationLocked and true or false,
    }
    if type(waypoint) == "table" then
        f.source = source
        f.wpMap = waypoint.mapID
        f.wpX = type(waypoint.x) == "number" and math.floor(waypoint.x * 10000 + 0.5) / 10000 or nil
        f.wpY = type(waypoint.y) == "number" and math.floor(waypoint.y * 10000 + 0.5) / 10000 or nil
        f.wpTitle = waypoint.title
    end
    if C_SuperTrack then
        if C_SuperTrack.GetSuperTrackedQuestID then
            local sok, questID = pcall(C_SuperTrack.GetSuperTrackedQuestID)
            if sok then f.superQuestID = questID end
        end
        if C_SuperTrack.GetHighestPrioritySuperTrackingType then
            local sok, kind = pcall(C_SuperTrack.GetHighestPrioritySuperTrackingType)
            if sok then f.superType = kind end
        end
        if C_SuperTrack.IsSuperTrackingUserWaypoint then
            local sok, on = pcall(C_SuperTrack.IsSuperTrackingUserWaypoint)
            if sok then f.superUserWaypoint = on and true or false end
        end
        if C_SuperTrack.GetSuperTrackedMapPin then
            local sok, pinType, pinID = pcall(C_SuperTrack.GetSuperTrackedMapPin)
            if sok then f.superPinType, f.superPinID = pinType, pinID end
        end
    end
    if C_Map and C_Map.HasUserWaypoint then
        local hok, has = pcall(C_Map.HasUserWaypoint)
        if hok then f.hasUserWaypoint = has and true or false end
    end
    if self:HasTomTom() and TomTom.GetClosestWaypoint then
        local tok, uid = pcall(TomTom.GetClosestWaypoint, TomTom)
        if tok and type(uid) == "table" then
            f.tomtomTitle = uid.title
            f.tomtomMap = uid[1]
        elseif tok and uid ~= nil then
            f.tomtomUid = tostring(uid)
        end
    end
    return f
end

--- Trace one waypoint trigger and what was done with it. No-op when off.
-- @param waypoint table|nil,source string|nil Only where already resolved
function WaypointIntegration:TraceTrigger(trigger, outcome, extra, waypoint, source)
    local diagnostics = QR.Diagnostics
    if not (diagnostics and diagnostics.IsTracing and diagnostics:IsTracing()) then return end
    local fields = self:CollectTraceContext(waypoint, source)
    fields.trigger = trigger
    fields.outcome = outcome
    for k, v in pairs(extra or {}) do fields[k] = v end
    diagnostics:Trace("waypoint", tostring(trigger) .. " -> " .. tostring(outcome), fields)
end

--- Called when a waypoint changes (from any source)
-- Debounced to prevent rapid-fire recalculations when quests cycle
-- @param trigger string|nil The event or callback that reported the change.
--   Every trigger in a debounce window is kept: the first may be the cause.
-- @param extra table|nil Callback arguments, for the trace
function WaypointIntegration:OnWaypointChanged(trigger, extra)
    trigger = trigger or "unspecified"
    local pending = self._pendingTriggers or {}
    if #pending < MAX_PENDING_TRIGGERS then pending[#pending + 1] = trigger end
    self._pendingTriggers = pending
    self:TraceTrigger(trigger, "debounce", extra)
    if waypointChangedTimer then
        waypointChangedTimer:Cancel()
    end
    waypointChangedTimer = C_Timer.NewTimer(WAYPOINT_DEBOUNCE, function()
        waypointChangedTimer = nil
        self:_ProcessWaypointChange()
    end)
end

--- Internal: process a waypoint change after debounce
function WaypointIntegration:_ProcessWaypointChange()
    -- Nothing here is worth a frame drop mid-fight: resolving the waypoint and
    -- routing to it costs a search over the whole graph, and a route the player
    -- cannot act on until the fight ends is not urgent. Remembered rather than
    -- dropped -- the leave-combat callback registered in RegisterHooks runs it
    -- once, against the state the player is actually in by then.
    local triggers = self._pendingTriggers
    local trigger = triggers and #triggers > 0 and table.concat(triggers, "+") or "direct"
    if InCombatLockdown() then
        self._waypointChangePending = "changed"
        self:TraceTrigger(trigger, "deferred: combat")
        return
    end
    self._waypointChangePending = false
    self._pendingTriggers = nil
    -- A retry belongs to one unresolved spell of one tracked quest. Whatever
    -- this change decides, an earlier arming is spent: only the
    -- skip-unresolved branch below arms it again. A newly tracked quest may be
    -- retried once more, even one that was retried before.
    self._unresolvedQuestID = nil
    local tracked = self:GetSuperTrackedQuestIDSafe()
    if tracked ~= self._trackedQuestID then
        self._trackedQuestID = tracked
        self._retriedQuestID = nil
    end

    local waypoint, source = self:GetActiveWaypoint()

    -- The travel observations time a route until its waypoint goes away. With
    -- the route window closed nothing below reaches the panel, so they are
    -- told here, from the waypoint itself.
    if QR.DataCollection and QR.DataCollection.OnWaypointResolved then
        pcall(QR.DataCollection.OnWaypointResolved, QR.DataCollection, waypoint)
    end

    if waypoint then
        QR:Log("INFO", string_format("Waypoint changed (%s) -> %s at map %d (%.2f, %.2f)",
            source or "?", waypoint.title or "?", waypoint.mapID or 0, waypoint.x or 0, waypoint.y or 0))
        QR:Debug(string_format(
            "Waypoint changed (%s) -> %s at %d (%.2f, %.2f)",
            source or "?",
            waypoint.title or "?",
            waypoint.mapID or 0,
            waypoint.x or 0,
            waypoint.y or 0
        ))
    else
        QR:Log("INFO", "Waypoint cleared")
        QR:Debug("Waypoint cleared")
    end

    -- Auto-destination opens the window only for a destination in another
    -- zone. The client changes super-tracking on its own when a quest is
    -- accepted or turned in, and a WoW Forever trace showed what that does:
    -- of 28 automatic opens, 11 had no destination left (the quest was just
    -- turned in, the window opened in the quest giver's dialog) and 13 had
    -- one in the zone the player stood in. An open route window is still
    -- refreshed below, whatever the destination.
    local otherZone, playerZone, destZone = false, nil, nil
    if waypoint then otherZone, playerZone, destZone = self:IsInOtherZone(waypoint) end
    local zones = { playerZone = playerZone, destZone = destZone }
    if QR.UI then
        local isRouteVisible = (QR.UI.IsRouteVisible and QR.UI:IsRouteVisible())
            or (QR.MainFrame and QR.MainFrame.isShowing and QR.MainFrame.activeTab == "route")
        if QR.db and QR.db.autoDestination and otherZone then
            self:TraceTrigger(trigger, "auto-show", zones, waypoint, source)
            QR.UI:Show("waypoint-auto:" .. trigger)
        elseif isRouteVisible then
            self:TraceTrigger(trigger, "refresh", nil, waypoint, source)
            QR.UI:RefreshRoute()
        elseif not (QR.db and QR.db.autoDestination) then
            self:TraceTrigger(trigger, "none: window closed, auto-destination off", nil, waypoint, source)
        elseif not waypoint then
            -- A quest still super-tracked but not resolved: its coordinates
            -- may not have streamed in yet. Look once more when the client
            -- next reports quest POIs (OnQuestPOIUpdate).
            local questID = self:GetSuperTrackedQuestIDSafe()
            if questID then
                if self._retriedQuestID ~= questID then self._unresolvedQuestID = questID end
                self:TraceTrigger(trigger, "skip-unresolved", zones, waypoint, source)
            else
                self:TraceTrigger(trigger, "skip-cleared", zones, waypoint, source)
            end
        else
            self:TraceTrigger(trigger, "skip-same-zone", zones, waypoint, source)
        end
    end
end

--- The super-tracked quest, or nil (none, zero, or a value the client hides).
function WaypointIntegration:GetSuperTrackedQuestIDSafe()
    if not (C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID) then return nil end
    local ok, questID = pcall(C_SuperTrack.GetSuperTrackedQuestID)
    if not ok or type(questID) ~= "number" or (issecretvalue and issecretvalue(questID))
        or questID <= 0 then
        return nil
    end
    return questID
end

--- QUEST_POI_UPDATE: the quest a waypoint change could not resolve is looked
-- at once more, if it is still the one super-tracked. Once per quest: a quest
-- that has no coordinates at all does not retry on every POI update.
function WaypointIntegration:OnQuestPOIUpdate()
    local questID = self._unresolvedQuestID
    if not questID then return end
    self._unresolvedQuestID = nil
    if self:GetSuperTrackedQuestIDSafe() ~= questID then return end
    self._retriedQuestID = questID
    self:OnWaypointChanged("QUEST_POI_UPDATE:retry")
end

--- The zone a map belongs to and its enclosing zones, up to the continent.
-- @return table set of map IDs
local function ZoneChain(mapID)
    local chain, guard = {}, 0
    local PC = QR.PathCalculator
    while mapID and mapID ~= 0 and guard < 16 do
        chain[mapID] = true
        -- A map the routing knows is a place of its own, whatever its UiMap
        -- parent: Undermine (2346) is a child of The Ringing Deeps (2214) and
        -- is reached only through the Dornogal teleporter, so it is another
        -- zone. Only a map routing cannot place climbs to its parent, the same
        -- rule PathCalculator:ResolveMapPosition applies.
        if PC and PC.IsRoutableMap and PC:IsRoutableMap(mapID) then break end
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        -- A continent or the world is not a zone: two zones on one continent
        -- are not the same place.
        if not info or (info.mapType and info.mapType <= 2) then break end
        local parent = info.parentMapID
        local parentInfo = parent and parent ~= 0 and C_Map.GetMapInfo(parent)
        if not parentInfo or (parentInfo.mapType and parentInfo.mapType <= 2) then break end
        mapID = parent
        guard = guard + 1
    end
    return chain
end

--- Whether a waypoint lies in a zone other than the player's.
-- Both points are first resolved the way routing resolves them
-- (PathCalculator:ResolveMapPosition: a continent point to the zone under it,
-- a microzone or an unknown sub-zone to its parent zone). A destination in a
-- sub-zone of the player's zone, or the player in a sub-zone of the
-- destination's zone, counts as the same zone.
-- @return boolean otherZone (true when the player's zone cannot be read: the
--   window opens as it always did), number|nil playerZone, number|nil destZone
function WaypointIntegration:IsInOtherZone(waypoint)
    if type(waypoint) ~= "table" or not waypoint.mapID then return false, nil, nil end
    local PC = QR.PathCalculator
    local destZone = waypoint.mapID
    if PC and PC.ResolveMapPosition and waypoint.x and waypoint.y then
        destZone = PC:ResolveMapPosition(waypoint.mapID, waypoint.x, waypoint.y) or destZone
    end
    local playerZone = PC and PC.GetPlayerPosition and PC:GetPlayerPosition() or nil
    if not playerZone and C_Map and C_Map.GetBestMapForUnit then
        local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
        if ok and type(mapID) == "number" and not (issecretvalue and issecretvalue(mapID))
            and mapID > 0 and mapID < math.huge and mapID % 1 == 0 then
            playerZone = mapID
        end
    end
    if not playerZone then return true, nil, destZone end
    if playerZone == destZone then return false, playerZone, destZone end
    if ZoneChain(destZone)[playerZone] or ZoneChain(playerZone)[destZone] then
        return false, playerZone, destZone
    end
    return true, playerZone, destZone
end

--- Run whichever waypoint work combat postponed, if any.
-- Called by the leave-combat callback registered in RegisterHooks. Which of the
-- two paths is owed matters: see the comment in OnWaypointCleared.
function WaypointIntegration:ResumeDeferredWaypointWork()
    local pending = self._waypointChangePending
    self._waypointChangePending = false
    if pending == "cleared" then
        self:OnWaypointCleared("combat-resume")
    elseif pending then
        local triggers = self._pendingTriggers or {}
        triggers[#triggers + 1] = "combat-resume"
        self._pendingTriggers = triggers
        self:_ProcessWaypointChange()
    end
end

--- Called when waypoint is cleared
-- @param trigger string|nil The event that reported it, for the trace
function WaypointIntegration:OnWaypointCleared(trigger)
    QR:Debug("Waypoint cleared")
    self:TraceTrigger(trigger or "unspecified", InCombatLockdown() and "cleared: deferred, combat" or "cleared")
    -- Not deferred like the redraw below: the trip ends now, in combat too.
    if QR.DataCollection and QR.DataCollection.OnWaypointCleared then
        pcall(QR.DataCollection.OnWaypointCleared, QR.DataCollection)
    end

    -- Redrawing the route costs the same graph search as computing one, so it
    -- waits for the fight to end like every other route work. The flag records
    -- WHICH work is owed, because the two are not interchangeable: a clear only
    -- ever refreshes a window that is already open, while a change may open one
    -- when auto-destination is on. A clear on its own is therefore resumed as a
    -- clear: through the change path it would pop the route window up after
    -- every fight in which the player removed their map pin. A change followed
    -- by a clear in the same fight is resumed as the change, as it would run
    -- out of combat: the change re-resolves everything the clear would, and a
    -- clear after it must not hide the new destination.
    if InCombatLockdown() then
        if self._waypointChangePending ~= "changed" then
            self._waypointChangePending = "cleared"
        end
        return
    end
    self._waypointChangePending = false

    -- Update UI if showing
    local isVisible = QR.UI and ((QR.UI.IsRouteVisible and QR.UI:IsRouteVisible())
        or (QR.UI.frame and QR.UI.frame:IsShown()))
    if isVisible then
        QR.UI:RefreshRoute()
    end
end

--- Register hooks for TomTom and WoW events
-- Safe to call multiple times; hooks are only registered once
function WaypointIntegration:RegisterHooks()
    if self.hooksRegistered then
        return
    end
    self.hooksRegistered = true

    -- Create event frame if not exists
    if not eventFrame then
        eventFrame = CreateFrame("Frame")
    end

    -- Run the waypoint change that combat postponed. Registered here rather
    -- than at file scope because QR:RegisterCombatCallback is declared in
    -- QuickRoute.lua, which the .toc loads after this file.
    if QR.RegisterCombatCallback then
        QR:RegisterCombatCallback(nil, function()
            WaypointIntegration:ResumeDeferredWaypointWork()
        end)
    end

    -- Register WoW events
    eventFrame:RegisterEvent("USER_WAYPOINT_UPDATED")
    eventFrame:RegisterEvent("SUPER_TRACKING_CHANGED")
    eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
    eventFrame:RegisterEvent("QUEST_POI_UPDATE")
    eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")

    eventFrame:SetScript("OnEvent", function(self, event, ...)
        local ok, err = pcall(function()
            if event == "USER_WAYPOINT_UPDATED" then
                -- Skip if QuickRoute itself is setting the waypoint (auto-waypoint / POI routing)
                if WaypointIntegration._settingWaypoint then
                    WaypointIntegration:TraceTrigger(event, "skipped: settingWaypoint")
                    return
                end
                -- Player intentionally updated/cleared their own map pin
                WaypointIntegration._savedUserMapPin = nil
                -- User manually placed/removed a map pin: unlock any locked destination
                if QR.db then QR.db.destinationLocked = false end
                -- Map pin added/removed
                if C_Map and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() then
                    WaypointIntegration:OnWaypointChanged(event)
                else
                    WaypointIntegration:OnWaypointCleared(event)
                end
            elseif event == "QUEST_LOG_UPDATE" or event == "QUEST_POI_UPDATE" then
                -- Objective/turn-in coordinates change without changing questID.
                WaypointIntegration:ClearQuestCoordCache()
                if event == "QUEST_POI_UPDATE" then WaypointIntegration:OnQuestPOIUpdate() end
            elseif event == "ZONE_CHANGED_NEW_AREA" then
                local saved = WaypointIntegration._savedUserMapPin
                if saved and C_Map and C_Map.GetBestMapForUnit then
                    local curOk, currentMap = pcall(C_Map.GetBestMapForUnit, "player")
                    if curOk and not (issecretvalue and issecretvalue(currentMap)) and currentMap == saved.uiMapID then
                        WaypointIntegration:ClearTomTomWaypoints()
                    end
                end
            elseif event == "SUPER_TRACKING_CHANGED" then
                -- Native QR guidance updates super-tracking as well as the map
                -- pin. Those internal events must not unlock the final target.
                if WaypointIntegration._settingWaypoint then
                    WaypointIntegration:TraceTrigger(event, "skipped: settingWaypoint")
                    return
                end
                -- Do not clobber a locked Multi-Stop trip on automatic super-tracking changes
                local j = QR.Journey and QR.Journey:Get()
                if j and j.locked and j.source == QR.Journey.SOURCE.MULTI_ROUTE then
                    WaypointIntegration:TraceTrigger(event, "skipped: multi_route locked")
                    return
                end
                -- Don't wipe questCoordCache here — per-questID entries are already
                -- keyed correctly and wiping destroys negative-result caching, causing
                -- expensive repeated zone scans when quests cycle rapidly.
                -- Unlock any locked destination so the new quest's waypoint takes effect
                if QR.db then QR.db.destinationLocked = false end
                WaypointIntegration:OnWaypointChanged(event)
            end
        end)
        if not ok then
            QR:Error("Waypoint event error: " .. tostring(err))
        end
    end)

    -- Hook TomTom callbacks if available
    if self:HasTomTom() then
        local tomtomOk, tomtomErr = pcall(function()
            -- TomTom fires callbacks when waypoints change
            if TomTom.RegisterCallback then
                TomTom:RegisterCallback("Waypoint", function(event, uid, mapID, x, y, title)
                    -- The callback's arguments, for the trace only.
                    local args
                    if QR.Diagnostics and QR.Diagnostics.IsTracing and QR.Diagnostics:IsTracing() then
                        args = {
                            ttEvent = tostring(event), ttUid = tostring(uid), ttMap = mapID,
                            ttX = type(x) == "number" and x or nil, ttY = type(y) == "number" and y or nil,
                            ttTitle = type(title) == "string" and title or nil,
                        }
                    end
                    -- Skip if QuickRoute itself is setting the waypoint (prevents feedback loop)
                    if not WaypointIntegration._settingWaypoint then
                        WaypointIntegration:OnWaypointChanged("TomTom:Waypoint", args)
                    else
                        WaypointIntegration:TraceTrigger("TomTom:Waypoint", "skipped: settingWaypoint", args)
                    end
                end)
            end

            -- Alternative: hook SetClosestWaypoint if available (using safe post-hook)
            if TomTom.SetClosestWaypoint then
                -- Use hooksecurefunc for safe hooking that doesn't overwrite other addons' hooks
                hooksecurefunc(TomTom, "SetClosestWaypoint", function()
                    if not WaypointIntegration._settingWaypoint then
                        WaypointIntegration:OnWaypointChanged("TomTom:SetClosestWaypoint")
                    else
                        WaypointIntegration:TraceTrigger("TomTom:SetClosestWaypoint", "skipped: settingWaypoint")
                    end
                end)
            end
        end)

        if tomtomOk then
            QR:Debug("TomTom integration enabled")
        else
            QR:Warn("TomTom hook registration failed: " .. tostring(tomtomErr))
        end
    end
end

-------------------------------------------------------------------------------
-- Waypoint Setting
-------------------------------------------------------------------------------

--- Remove all TomTom waypoints previously set by QuickRoute
function WaypointIntegration:ClearTomTomWaypoints()
    -- Cleanup is an internal update, just like creating a QR waypoint. Its
    -- removal callbacks must not cancel the route that requested the cleanup.
    local wasSettingWaypoint = self._settingWaypoint
    self._settingWaypoint = true
    if TomTom and TomTom.RemoveWaypoint then
        for i = #self._tomtomUIDs, 1, -1 do
            local ok, err = pcall(TomTom.RemoveWaypoint, TomTom, self._tomtomUIDs[i])
            if not ok then
                QR:Debug("Failed to remove TomTom waypoint: " .. tostring(err))
            end
        end
    end
    -- A user or another addon may have replaced our native pin. Only remove
    -- the same observable coordinates; unknown/secret ownership fails closed.
    if self._lastWpNative and C_Map and C_Map.GetUserWaypoint and C_Map.ClearUserWaypoint then
        local ok, point = pcall(C_Map.GetUserWaypoint)
        if ok and IsOwnedNativeWaypoint(self, point) then
            local cleared, err = pcall(C_Map.ClearUserWaypoint)
            if not cleared then QR:Debug("Failed to clear native waypoint: " .. tostring(err)) end
        end
    end
    self._lastWpNative = nil

    wipe(self._tomtomUIDs)
    self._lastWpUID = nil
    self._lastWpMapID = nil
    self._lastWpX = nil
    self._lastWpY = nil
    self._lastWpTitle = nil
    self._lastWpTime = nil
    self._settingWaypoint = wasSettingWaypoint
    self:RestoreSavedUserMapPin()
end

--- Set a TomTom waypoint or native map pin
-- @param mapID number The destination map ID
-- @param x number X coordinate (0-1)
-- @param y number Y coordinate (0-1)
-- @param title string Optional waypoint title
-- @return table|nil TomTom waypoint UID or nil for native waypoint
function WaypointIntegration:SetTomTomWaypoint(mapID, x, y, title)
    if not mapID then
        QR:Error("Cannot set waypoint - no mapID provided")
        return nil
    end

    -- Deduplicate: skip if setting the exact same waypoint we just set
    local now = GetTime and GetTime() or 0
    if self._lastWpMapID == mapID and self._lastWpX == x and self._lastWpY == y
        and self._lastWpTitle == title and (now - (self._lastWpTime or 0)) < 2 then
        return self._lastWpUID
    end

    -- Remove previous QR waypoints before setting a new one
    self:ClearTomTomWaypoints()

    self._lastWpMapID = mapID
    self._lastWpX = x
    self._lastWpY = y
    self._lastWpTitle = title
    self._lastWpTime = now

    if TomTom then
        -- Use TomTom addon
        -- Sanitize title: escape pipe characters to prevent UI string injection
        local safeTitle = "QR: " .. (title and title:gsub("|", "||") or "QuickRoute")
        local opts = {
            title = safeTitle,
            from = "QuickRoute",
            persistent = false,
            minimap = true,
            world = true,
            crazy = true,
            silent = true,
            cleardistance = 10,
        }
        -- Guard: prevent TomTom callback from triggering OnWaypointChanged
        self._settingWaypoint = true
        local ok, uid = pcall(TomTom.AddWaypoint, TomTom, mapID, x, y, opts)
        self._settingWaypoint = false
        if not ok then
            QR:Warn("TomTom:AddWaypoint failed: " .. tostring(uid))
            return nil
        end
        self._lastWpUID = uid
        if uid ~= nil then
            table_insert(self._tomtomUIDs, uid)
        end
        QR:Print(string_format(QR.L["WAYPOINT_SET"], safeTitle))
        QR:Log("INFO", "TomTom waypoint set: " .. safeTitle .. string_format(" at map %d (%.2f, %.2f)", mapID, x, y))
        return uid
    end

    -- Fallback to native waypoint using C_Map API
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        -- Snapshot any non-QR user map pin before overwriting it with an intermediate step
        if not self._savedUserMapPin and C_Map.HasUserWaypoint and C_Map.GetUserWaypoint and C_Map.HasUserWaypoint() then
            local pOk, existing = pcall(C_Map.GetUserWaypoint)
            if pOk and existing and not (issecretvalue and issecretvalue(existing))
                and not IsOwnedNativeWaypoint(self, existing) then
                local pos = existing.position
                local px, py = pos and pos.x, pos and pos.y
                if pos and pos.GetXY then px, py = pos:GetXY() end
                if IsMapID(existing.uiMapID) and IsCoordinate(px) and IsCoordinate(py) then
                    self._savedUserMapPin = { uiMapID = existing.uiMapID, x = px, y = py }
                end
            end
        end
        self._settingWaypoint = true
        local success, err = pcall(function()
            local uiMapPoint = UiMapPoint.CreateFromCoordinates(mapID, x, y)
            C_Map.SetUserWaypoint(uiMapPoint)
            -- Remembered so the cleanup below can take it back again: a native
            -- waypoint QuickRoute set outranks the player's super-tracked quest
            -- in GetActiveWaypoint, so leaving it behind silently hijacks their
            -- tracking until they clear the pin by hand.
            WaypointIntegration._lastWpNative = true
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                C_SuperTrack.SetSuperTrackedUserWaypoint(true)
            end
        end)
        self._settingWaypoint = false
        if success then
            local safeTitle = QR.EscapeUI and QR.EscapeUI(title or QR.L["UNKNOWN"]) or (title or QR.L["UNKNOWN"])
            QR:Print(string_format(QR.L["WAYPOINT_SET"], safeTitle))
            QR:Log("INFO", string_format("Native waypoint set: %s at map %d (%.2f, %.2f)", safeTitle, mapID, x, y))
            return nil
        else
            QR:Warn("Native waypoint API failed: " .. tostring(err))
        end
    else
        QR:Warn("No waypoint system available (install TomTom for better support)")
    end
    return nil
end

-------------------------------------------------------------------------------
-- Initialization
-------------------------------------------------------------------------------

--- Initialize the WaypointIntegration module
-- Called from QuickRoute:OnPlayerLogin
function WaypointIntegration:Initialize()
    self:RegisterHooks()

    QR:Debug("WaypointIntegration initialized")
end

-- Initialize module-scope source definitions (all methods are now defined)
-- Single source of truth - activeWaypointSources is derived from waypointSourceDefs
waypointSourceDefs = {
    { key = "mappin", getter = function() return WaypointIntegration:GetMapPing() end, labelKey = "WAYPOINT_MAP_PIN" },
    { key = "tomtom", getter = function() return WaypointIntegration:GetTomTomWaypoint() end, labelKey = "WAYPOINT_TOMTOM" },
    { key = "quest",  getter = function() return WaypointIntegration:GetSuperTrackedWaypoint() end, labelKey = "WAYPOINT_QUEST" },
}

-- Derive lookup table from waypointSourceDefs to avoid duplication
activeWaypointSources = {}
for _, src in ipairs(waypointSourceDefs) do
    activeWaypointSources[src.key] = src.getter
end

-------------------------------------------------------------------------------
-- Slash Command
-------------------------------------------------------------------------------

--- Debug command to show what waypoint sources are detected
--- Use "copy" subcommand to open the copy-paste debug popup
SLASH_QRDEBUG1 = "/qrdebug"
SlashCmdList["QRDEBUG"] = function(msg)
    -- /qrdebug copy → open the Copy Debug popup (markdown, ready for GitHub issues)
    if msg and msg:lower():find("copy") then
        if QR.UI and QR.UI.CopyDebugToClipboard then
            QR.UI:CopyDebugToClipboard()
        else
            print("|cFFFF0000QuickRoute|r: UI not loaded yet")
        end
        return
    end
    print("|cFF00FF00QuickRoute|r: Waypoint Detection Debug")
    print("----------------------------------------")

    -- Check native map pin
    local hasUserWP = C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()
    print(string_format("  C_Map.HasUserWaypoint(): %s", tostring(hasUserWP)))
    if hasUserWP then
        local point = C_Map.GetUserWaypoint()
        if point then
            print(string_format("    -> uiMapID: %s", tostring(point.uiMapID)))
            print(string_format("    -> position: x=%.4f, y=%.4f",
                point.position and point.position.x or 0,
                point.position and point.position.y or 0))
        end
    end

    -- Show fallback map info
    local playerMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    print(string_format("  Player current map: %s", tostring(playerMapID)))
    if WorldMapFrame and WorldMapFrame.GetMapID then
        print(string_format("  WorldMapFrame map: %s", tostring(WorldMapFrame:GetMapID())))
    end

    -- Check TomTom
    local hasTomTom = TomTom ~= nil
    print(string_format("  TomTom loaded: %s", tostring(hasTomTom)))
    if hasTomTom then
        local uid = TomTom.GetClosestWaypoint and TomTom:GetClosestWaypoint()
        print(string_format("    -> GetClosestWaypoint: %s (type: %s)", tostring(uid), type(uid)))

        -- Try to get waypoint data
        if uid then
            if type(uid) == "table" then
                local keys = {}
                for k in pairs(uid) do keys[#keys + 1] = tostring(k) end
                print(string_format("    -> uid is table with keys: %s", table_concat(keys, ", ")))
                local m = uid.mapID or uid.m or uid[1]
                local x = uid.x or uid[2]
                local y = uid.y or uid[3]
                print(string_format("    -> mapID: %s, x: %s, y: %s", tostring(m), tostring(x), tostring(y)))
            end
        end

        -- Check crazy arrow
        if TomTom.GetCrazyArrowTarget then
            local arrowTarget = TomTom:GetCrazyArrowTarget()
            print(string_format("    -> GetCrazyArrowTarget: %s", tostring(arrowTarget)))
        end
    end

    -- Check super-tracked quest
    local questID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    print(string_format("  Super-tracked quest: %s", tostring(questID)))

    if questID and questID ~= 0 then
        local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID) or "?"
        print(string_format("    -> Title: %s", title))

        -- Method 1: GetNextWaypoint (cross-map, added 8.2.0)
        if C_QuestLog.GetNextWaypoint then
            local wpMap, wpX, wpY = C_QuestLog.GetNextWaypoint(questID)
            print(string_format("    -> GetNextWaypoint: map=%s x=%s y=%s",
                tostring(wpMap), tostring(wpX), tostring(wpY)))
        else
            print("    -> GetNextWaypoint: API not available")
        end

        -- Method 2: GetNextWaypointForMap (projection onto player map)
        if C_QuestLog.GetNextWaypointForMap and playerMapID then
            local fmX, fmY = C_QuestLog.GetNextWaypointForMap(questID, playerMapID)
            print(string_format("    -> GetNextWaypointForMap(%d, %d): x=%s y=%s",
                questID, playerMapID, tostring(fmX), tostring(fmY)))
        end

        -- Method 3: GetNextWaypointText
        if C_QuestLog.GetNextWaypointText then
            local wpText = C_QuestLog.GetNextWaypointText(questID)
            print(string_format("    -> GetNextWaypointText: %s", tostring(wpText)))
        end

        -- Method 4: GetQuestsOnMap match
        if C_QuestLog.GetQuestsOnMap and playerMapID then
            local questsOnMap = C_QuestLog.GetQuestsOnMap(playerMapID)
            local found = false
            if questsOnMap then
                for _, qi in ipairs(questsOnMap) do
                    if qi.questID == questID then
                        print(string_format("    -> GetQuestsOnMap match: x=%s y=%s",
                            tostring(qi.x), tostring(qi.y)))
                        found = true
                        break
                    end
                end
            end
            if not found then
                print(string_format("    -> GetQuestsOnMap: quest not on map %d", playerMapID))
            end
        end

        -- Method 5: C_TaskQuest (world quests)
        if C_TaskQuest and C_TaskQuest.GetQuestLocation and playerMapID then
            local tqX, tqY = C_TaskQuest.GetQuestLocation(questID, playerMapID)
            if tqX and tqY then
                print(string_format("    -> TaskQuest.GetQuestLocation: x=%s y=%s",
                    tostring(tqX), tostring(tqY)))
            end
        end

        -- Distance info
        if C_QuestLog.GetDistanceSqToQuest then
            local distSq, onContinent = C_QuestLog.GetDistanceSqToQuest(questID)
            print(string_format("    -> DistanceSqToQuest: %s (onContinent: %s)",
                tostring(distSq), tostring(onContinent)))
        end
    end

    -- Final result
    local waypoint, source = WaypointIntegration:GetActiveWaypoint()
    print("----------------------------------------")
    if waypoint then
        print(string_format("|cFF00FF00RESULT:|r Found waypoint from '%s'", source))
        print(string_format("  Title: %s", waypoint.title or "?"))
        print(string_format("  MapID: %d, Position: (%.2f, %.2f)", waypoint.mapID or 0, waypoint.x or 0, waypoint.y or 0))
    else
        print("|cFFFF0000RESULT:|r No waypoint detected")
    end
    print("")
    print("|cFF888888Tip: Use |cFFFFFF00/qrdebug copy|r|cFF888888 or the Copy Debug button for full diagnostics (markdown, ready for bug reports)|r")
end

-------------------------------------------------------------------------------
-- Waypoint resolution cost (/qrwpcost)
-------------------------------------------------------------------------------

--- Time a cold and a warm GetQuestWaypoint for every tracked quest.
-- Written for the number #71 asks for and cannot get here: the cost of the
-- broad zone scan, which only a live client with real quests can produce.
-- Since #69 the resolution runs on every cache read, and questCoordCache is
-- wiped on QUEST_LOG_UPDATE and QUEST_POI_UPDATE -- about once a second while
-- the player moves -- so the cold column is what the refresh actually pays.
--
-- Milliseconds, not a call count. Counting client calls would mean wrapping
-- C_QuestLog functions, and an addon that overwrites a field of a C_ table
-- taints Blizzard's own quest tracker until the next reload.
-- @return string The report
function WaypointIntegration:MeasureWaypointCost()
    local lines = {}
    local function add(fmt, ...)
        local n = select("#", ...)
        lines[#lines + 1] = n > 0 and string_format(fmt, ...) or fmt
    end

    add("QuickRoute waypoint resolution cost")
    add("addon %s", tostring(QR.version))
    add("")

    local clock = debugprofilestop
    if not clock then
        add("debugprofilestop is unavailable -- nothing can be timed here.")
        return table_concat(lines, "\n")
    end

    local watched = {}
    if C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex then
        for index = 1, C_QuestLog.GetNumQuestWatches() do
            local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
            if questID then watched[#watched + 1] = questID end
        end
    end
    if #watched == 0 then
        add("No quests are being tracked. Track the quests you play with and run this again --")
        add("the cost this measures is per tracked quest, so an empty tracker measures nothing.")
        return table_concat(lines, "\n")
    end

    local playerMap = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    add("%d quest(s) tracked, player on map %s", #watched, tostring(playerMap))
    add("")
    add("%-8s %8s %8s  %s", "quest", "cold ms", "warm ms", "resolved")

    local coldTotal, warmTotal, coldMax, ownMap, elsewhere, unresolved = 0, 0, 0, 0, 0, 0
    for _, questID in ipairs(watched) do
        -- Cleared per quest, not once: resolving one quest populates only its
        -- own entry, but the negative cache and the LRU are shared, and the
        -- refresh this stands in for meets an empty cache every time.
        self:ClearQuestCoordCache()
        local coldStart = clock()
        local cold = self:GetQuestWaypoint(questID, true)
        local coldMs = clock() - coldStart

        local warmStart = clock()
        self:GetQuestWaypoint(questID, true)
        local warmMs = clock() - warmStart

        local where
        if not cold or not cold.mapID then
            where = "not found"
            unresolved = unresolved + 1
        elseif cold.mapID == playerMap then
            where = string_format("map %d (the player's own)", cold.mapID)
            ownMap = ownMap + 1
        else
            where = string_format("map %d", cold.mapID)
            elsewhere = elsewhere + 1
        end

        add("%-8d %8.3f %8.3f  %s", questID, coldMs, warmMs, where)
        coldTotal = coldTotal + coldMs
        warmTotal = warmTotal + warmMs
        if coldMs > coldMax then coldMax = coldMs end
    end

    add("")
    add("cold total : %.3f ms for %d quest(s), worst single %.3f ms", coldTotal, #watched, coldMax)
    add("warm total : %.3f ms", warmTotal)
    add("resolved   : %d on the player's own map, %d elsewhere, %d not found",
        ownMap, elsewhere, unresolved)
    add("")
    add("The cold total is what a refresh pays when the coordinate cache has just been")
    add("wiped, which QUEST_LOG_UPDATE and QUEST_POI_UPDATE do about once a second while")
    add("moving. Compare it against one frame at your frame rate.")
    add("")
    add("Measuring the cold case means clearing that cache, so this run left it empty for")
    add("every quest but the last. The next refresh pays the cold cost once -- the same")
    add("thing a quest update does on its own.")

    return table_concat(lines, "\n")
end

SLASH_QRWPCOST1 = "/qrwpcost"
SlashCmdList["QRWPCOST"] = function()
    -- Refused rather than deferred: the measurement describes the quests and
    -- the position it ran at, and one that runs when the fight ends describes
    -- something else. The addon also does no work at all in combat.
    if InCombatLockdown and InCombatLockdown() then
        print("|cFFFF0000QuickRoute|r: not while in combat -- run this again afterwards.")
        return
    end

    local report = WaypointIntegration:MeasureWaypointCost()
    for line in report:gmatch("[^\n]+") do
        print(line)
    end

    -- The same copy window the other diagnostics use, so the report can be
    -- pasted into the issue rather than retyped from the chat frame.
    if QR.UI and QR.UI.CopyDebugToClipboard then
        QR.UI:CopyDebugToClipboard()
        if QR.UI.copyFrame and QR.UI.copyFrame.editBox then
            QR.UI.copyFrame.editBox:SetText(report)
            QR.UI.copyFrame.editBox:HighlightText()
        end
    end
end

SLASH_QRWP1 = "/qrwp"
SlashCmdList["QRWP"] = function(msg)
    local success, err = pcall(function()
        -- Ensure modules are initialized
        if QR.PathCalculator and not QR.PathCalculator.graph then
            QR.PathCalculator:BuildGraph()
        end

        -- Get active waypoint
        local waypoint, source = WaypointIntegration:GetActiveWaypoint()

        if not waypoint then
            print("|cFFFF0000QuickRoute|r: No active waypoint found")
            print("  Set a waypoint using: Map pin, TomTom, or quest tracking")
            -- Also show UI with error
            if QR.UI then
                QR.UI:Show("slash-qrwpcost")
            end
            return
        end

        print(string_format("|cFF00FF00QuickRoute|r: Calculating path to %s...", waypoint.title))
        print(string_format("  Source: %s | Map: %d | Position: (%.2f, %.2f)",
            source, waypoint.mapID or 0, waypoint.x or 0, waypoint.y or 0))

        -- The report is printed from the callback: the search runs across
        -- frames, so there is nothing to print yet when this returns. A window
        -- closed while it ran stays closed; the report is printed either way.
        local closes = QR.MainFrame and QR.MainFrame.closeCount
        WaypointIntegration:CalculatePathToWaypointAsync(function(result)
            if QR.UI and not (QR.MainFrame and QR.MainFrame:ClosedSince(closes)) then
                QR.UI:Show("slash-qrwpcost")
                if result then
                    QR.UI:UpdateRoute(result)
                else
                    QR.UI:ClearRoute()
                end
            end

            if not result then
                print("|cFFFF0000QuickRoute|r: No path found to waypoint")
                return
            end

            print("----------------------------------------")
            print(string_format("|cFFFFFF00Destination:|r %s", waypoint.title))
            print(string_format("|cFFFFFF00Total time:|r %s",
                QR.CooldownTracker and QR.CooldownTracker:FormatTime(result.totalTime) or tostring(result.totalTime)))
            print("----------------------------------------")
            print("|cFFFFFF00Steps:|r")

            if result.steps then
                for i, step in ipairs(result.steps) do
                    local timeStr = QR.CooldownTracker and QR.CooldownTracker:FormatTime(step.time) or "?"
                    print(string_format("  %d. %s |cFFAAAAAA(%s)|r", i, step.action or "?", timeStr))
                end
            end

            print("----------------------------------------")
        end, function()
            -- Another request for the route panel replaced this one before it
            -- answered. The command used to report every time; it still does.
            print("|cFFFF0000QuickRoute|r: " .. QR.PathCalculator:DescribeFailure({ reason = "superseded" }))
        end)
    end)

    if not success then
        print("|cFFFF0000QuickRoute ERROR:|r " .. tostring(err))
    end
end
