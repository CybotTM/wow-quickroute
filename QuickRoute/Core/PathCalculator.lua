-- PathCalculator.lua
-- Core path calculation module using Dijkstra's algorithm on a travel graph
local ADDON_NAME, QR = ...

-- Cache frequently-used globals for performance
local pairs, ipairs, type, tostring = pairs, ipairs, type, tostring
local math_sqrt, math_max, math_min, math_huge, math_floor = math.sqrt, math.max, math.min, math.huge, math.floor
local string_format = string.format
local table_insert, table_sort, table_concat = table.insert, table.sort, table.concat
local table_remove = table.remove
local pcall = pcall

-- Constants
local DEFAULT_COORDINATE = 0.5    -- Default coordinate when position unknown
local DEFAULT_WALK_SPEED = 7      -- Yards per second (walking speed)
local DEFAULT_FLY_SPEED = 31      -- Yards per second (310% flying)
local ZONE_SIZE_YARDS = 1000      -- Approximate zone size in yards for distance calc
local MIN_TRAVEL_TIME = 5         -- Minimum travel time in seconds
local DEBUG_DISPLAY_LIMIT = 5     -- Max items to show in debug output
local PLAYER_NODE = "Player Location"  -- Graph node key for player's current position
local EMPTY_NODE_LIST = {}  -- Shared empty result; never written to

-- Step types that transport the player to a specific location (for AbsorbRedundantWalkSteps)
-- flight intentionally excluded: flight masters deposit at a fixed point,
-- so the subsequent walk to the actual destination is meaningful, not redundant
local TRANSPORT_TYPES = {
    teleport = true, portal = true, boat = true,
    zeppelin = true, tram = true, jump = true,
}

--- Safe wrapper for TravelTime:EstimateWalkingTime with fallback
-- @param x1 number Source X coordinate (0-1)
-- @param y1 number Source Y coordinate (0-1)
-- @param x2 number Destination X coordinate (0-1)
-- @param y2 number Destination Y coordinate (0-1)
-- @param canFly boolean Whether player can fly
-- @return number Estimated travel time in seconds
local function SafeEstimateWalkingTime(x1, y1, x2, y2, canFly, mapID)
    -- Use TravelTime module directly (pure math, no pcall needed)
    if QR.TravelTime and QR.TravelTime.EstimateWalkingTime then
        return QR.TravelTime:EstimateWalkingTime(x1, y1, x2, y2, canFly, mapID)
    end

    -- Fallback calculation
    local dx = (x2 - x1) * ZONE_SIZE_YARDS
    local dy = (y2 - y1) * ZONE_SIZE_YARDS
    local distance = math_sqrt(dx * dx + dy * dy)
    local speed = canFly and DEFAULT_FLY_SPEED or DEFAULT_WALK_SPEED
    return math_max(MIN_TRAVEL_TIME, distance / speed)
end

-------------------------------------------------------------------------------
-- PathCalculator Module
-------------------------------------------------------------------------------
QR.PathCalculator = {
    graph = nil,       -- The travel graph
    graphDirty = true, -- Flag to indicate graph needs rebuild
}

local PathCalculator = QR.PathCalculator

local function IsFiniteNumber(value)
    return not (issecretvalue and issecretvalue(value))
        and type(value) == "number" and value == value
        and value > -math_huge and value < math_huge
end

local function IsCoordinate(value)
    return IsFiniteNumber(value) and value >= 0 and value <= 1
end

local function IsMapID(value)
    return IsFiniteNumber(value) and value > 0 and value == math_floor(value)
end

--- True when the routing model can place a point on this map: the map has
-- overland links, a continent entry, or graph nodes of its own.
function PathCalculator:IsRoutableMap(mapID)
    if QR.ZoneAdjacencies and QR.ZoneAdjacencies[mapID] then return true end
    if QR.ZoneToContinent and QR.ZoneToContinent[mapID] then return true end
    if not self.graph then return false end
    return #self:NodesOnMap(mapID) > 0
end

--- Resolve a parent-map click without changing the location it represents.
-- Map IDs and normalized coordinates form one value; never relabel coordinates.
-- Returns the original point if the client cannot project it, nil for bad input.
-- A continent can hold another continent-level map: Eastern Kingdoms (13)
-- holds Quel'Thalas (2537). A point on such a map is projected again, at most
-- MAX_CONTINENT_DEPTH times, until it reaches a map below continent level.
local MAX_CONTINENT_DEPTH = 3
function PathCalculator:ResolveMapPosition(mapID, x, y, depth)
    if not IsMapID(mapID) or not IsCoordinate(x) or not IsCoordinate(y) then return nil end
    if not (C_Map and C_Map.GetMapInfo and C_Map.GetMapInfoAtPosition
        and C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then
        return mapID, x, y
    end
    local ok, childMapID, childX, childY = pcall(function()
        local info = C_Map.GetMapInfo(mapID)
        if not info or not info.mapType then return end
        local targetMapID
        if info.mapType <= 2 then
            local child = C_Map.GetMapInfoAtPosition(mapID, x, y)
            targetMapID = child and child.mapID
        elseif info.mapType == 5 and IsMapID(info.parentMapID) then
            -- Outdoor microzones have their own normalized coordinates. Use
            -- the client transform (e.g. The Den -> Harandar), never relabel.
            local parent = C_Map.GetMapInfo(info.parentMapID)
            if parent and parent.mapType == 3 then targetMapID = info.parentMapID end
        elseif (info.mapType == 3 or info.mapType == 4) and IsMapID(info.parentMapID)
            and not self:IsRoutableMap(mapID) then
            -- A sub-zone the model does not know (a district such as Murder
            -- Row in Silvermoon, a cave, a phased copy of a zone) has no
            -- overland edge, so a point on it reaches nothing on foot. Its
            -- parent zone does. Dungeons sit in their own world space, so the
            -- transform below fails for them and they keep their own map.
            local parent = C_Map.GetMapInfo(info.parentMapID)
            if parent and (parent.mapType == 3 or parent.mapType == 4) then
                targetMapID = info.parentMapID
            end
        end
        if not IsMapID(targetMapID) or targetMapID == mapID then return end
        local worldID, worldPos = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
        if not worldID or not worldPos then return end
        local resolvedID, pos = C_Map.GetMapPosFromWorldPos(worldID, worldPos, targetMapID)
        if resolvedID ~= targetMapID or not pos then return end
        local px, py = pos:GetXY()
        if IsCoordinate(px) and IsCoordinate(py) then return resolvedID, px, py end
    end)
    if ok and childMapID then
        depth = depth or 0
        if depth < MAX_CONTINENT_DEPTH then
            local infoOK, childInfo = pcall(C_Map.GetMapInfo, childMapID)
            if infoOK and childInfo and childInfo.mapType and childInfo.mapType <= 2 then
                return self:ResolveMapPosition(childMapID, childX, childY, depth + 1)
            end
        end
        return childMapID, childX, childY
    end
    return mapID, x, y
end

--- Read and project the actual player origin as one map/coordinate value.
-- Missing positions remain unavailable; never invent a midpoint while loading.
function PathCalculator:GetPlayerPosition(mapID)
    if not (C_Map and C_Map.GetPlayerMapPosition) then return nil end
    if mapID == nil then
        if not C_Map.GetBestMapForUnit then return nil end
        local ok, currentMap = pcall(C_Map.GetBestMapForUnit, "player")
        if not ok then return nil end
        mapID = currentMap
    end
    if not IsMapID(mapID) then return nil end
    local ok, position = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not ok or not position then return nil end
    local coordinatesOK, x, y = pcall(function() return position:GetXY() end)
    if not coordinatesOK or not IsCoordinate(x) or not IsCoordinate(y) then return nil end
    return self:ResolveMapPosition(mapID, x, y)
end

--- Movement capability comes from measured/usable character abilities.
local function GetCachedIsFlyable(mapID)
    mapID = mapID or QR.TravelTime:GetCurrentMapID()
    if QR.TravelTime.CanFly then return QR.TravelTime:CanFly(mapID) end
    return false
end

--- Signature of the player's current map, flight permission, and movement
-- speeds so cosmetic mount events do not trigger a full graph rebuild.
local function GetMovementSignature()
    local tt = QR.TravelTime
    if not tt then return nil end
    local mapID = tt.GetCurrentMapID and tt:GetCurrentMapID() or nil
    local flyable = GetCachedIsFlyable(mapID) and 1 or 0
    local groundSpeed = tt.GetMovementSpeed and tt:GetMovementSpeed(mapID, "ground") or 0
    local speed = tt.GetMovementSpeed and tt:GetMovementSpeed(mapID) or 0
    return string_format("%s:%d:%.2f:%.2f", tostring(mapID), flyable, groundSpeed, speed)
end

local flyableCacheFrame = CreateFrame("Frame")
for _, event in ipairs({ "ZONE_CHANGED_NEW_AREA", "TAXI_NODE_STATUS_CHANGED", "TAXIMAP_OPENED",
    "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_CONTROL_GAINED" }) do
    flyableCacheFrame:RegisterEvent(event)
end
--- A flight or movement event: speeds and flight permission may have changed.
-- @param event string The event name, recorded as the rebuild's reason
function PathCalculator:OnMovementEvent(event)
    if QR.TravelTime.ClearMovementCache then QR.TravelTime:ClearMovementCache() end
    if event == "PLAYER_MOUNT_DISPLAY_CHANGED" or event == "PLAYER_CONTROL_GAINED" then
        local sig = GetMovementSignature()
        if self.graph and self.graphMovementSignature and sig == self.graphMovementSignature then
            return
        end
    end
    self.graphDirty = true
    self.dirtyReason = "movement:" .. tostring(event)
end
flyableCacheFrame:SetScript("OnEvent", function(_, event)
    PathCalculator:OnMovementEvent(event)
end)

--- Get a localized display name for a graph node
-- Uses C_Map to resolve localized zone and continent/parent names
-- Handles disambiguation like "Dalaran (Broken Isles)" → "Dalaran (Verheerte Inseln)" on deDE
-- @param nodeName string The graph node name (may contain English zone names)
-- @param mapID number The map ID for the node
-- @return string The localized display name
-- A zone's name does not change while the player is logged in, and every step
-- of every route asks for one: measured at 1430 identical queries a minute for
-- two distinct maps. Keyed by node and map because the answer also depends on
-- the node's own parenthetical.
local localizedNodeNames = {}

local function GetLocalizedNodeDisplayName(nodeName, mapID)
    if not mapID or not C_Map or not C_Map.GetMapInfo then
        return nodeName
    end

    local memoKey = nodeName .. "\0" .. mapID
    local remembered = localizedNodeNames[memoKey]
    if remembered then return remembered end

    local mapInfo = C_Map.GetMapInfo(mapID)
    if not mapInfo or not mapInfo.name then
        return nodeName
    end

    local zoneName = mapInfo.name

    -- Check if node name has a parenthetical disambiguation (e.g., "Dalaran (Broken Isles)")
    local display = zoneName
    local _, parenthetical = nodeName:match("^(.+)%s*%((.+)%)$")
    if parenthetical and mapInfo.parentMapID then
        -- Get the localized parent (continent/region) name
        local parentInfo = C_Map.GetMapInfo(mapInfo.parentMapID)
        if parentInfo and parentInfo.name and parentInfo.name ~= zoneName then
            display = zoneName .. " (" .. parentInfo.name .. ")"
        end
    end

    localizedNodeNames[memoKey] = display
    return display
end

-------------------------------------------------------------------------------
-- Graph Building Methods
-------------------------------------------------------------------------------

--- Build the complete travel graph
-- Creates nodes for locations and edges for travel methods
-- @return Graph|nil The constructed travel graph, or nil on error
-- What graphDirty holds while a build inside the driver pauses (BuildGraph).
-- BuildGraph returns the graph and whether the build succeeded; a build that
-- gave up returns the graph that replaced it and that build's outcome.
local PAUSED_BUILD = setmetatable({}, { __tostring = function() return "paused build" end })

function PathCalculator:BuildGraph()
    -- Inside the asynchronous driver the build pauses between its steps when
    -- the slice's budget is spent. A pause puts the previous, complete graph
    -- back for everybody else and takes the half-built one along; a build that
    -- finds on resuming that somebody else rebuilt meanwhile gives up and
    -- leaves that graph in place.
    local sliced = self.asyncRunning ~= nil and coroutine.running() == self.asyncRunning.thread
    -- What marked the graph for this build, for the diagnostic trace. A build
    -- nobody asked for by a recorded reason (the first one, a test) is "other".
    local reason = self.dirtyReason or (self.graph and "other" or "first")
    self.dirtyReason = nil
    local D = QR.Diagnostics
    if D and D.PerfCount then D:PerfCount("rebuild:" .. reason) end
    local clock = type(_G.debugprofilestop) == "function" and _G.debugprofilestop or nil
    local buildStarted = clock and clock()
    local published = sliced and {
        graph = self.graph, nodeIndex = self.nodeIndex,
        zoneTravelGraph = self.zoneTravelGraph, zoneTravelCache = self.zoneTravelCache,
        build = self.graphBuild or 0,
    } or nil
    -- A mark written while the build pauses must survive it: the build
    -- ends with graphDirty = not buildSuccess, which would drop a mark that
    -- asked for data newer than this build read. The flag holds a sentinel
    -- while paused (truthy, so every other caller still rebuilds); any write
    -- replaces it, and the build then leaves the graph marked.
    local markedWhilePaused = false
    local function Pause()
        if not sliced or not QR.Graph.BudgetSpent() then return true end
        local mine = {
            graph = self.graph, nodeIndex = self.nodeIndex,
            zoneTravelGraph = self.zoneTravelGraph, zoneTravelCache = self.zoneTravelCache,
        }
        self.graph, self.nodeIndex = published.graph, published.nodeIndex
        self.zoneTravelGraph, self.zoneTravelCache = published.zoneTravelGraph, published.zoneTravelCache
        self.graphPauses = (self.graphPauses or 0) + 1
        if D and D.PerfCount then D:PerfCount("build-pause") end
        self.graphDirty = PAUSED_BUILD
        coroutine.yield()
        if self.graph ~= published.graph or (self.graphBuild or 0) ~= published.build then
            QR:Log("INFO", "BuildGraph abandoned: the graph was rebuilt while it paused")
            return false
        end
        if self.graphDirty ~= PAUSED_BUILD then markedWhilePaused = true end
        self.graphDirty = true
        -- What a reader built for the previous graph meanwhile stays with it.
        published.nodeIndex = self.nodeIndex
        published.zoneTravelGraph, published.zoneTravelCache = self.zoneTravelGraph, self.zoneTravelCache
        self.graph, self.nodeIndex = mine.graph, mine.nodeIndex
        self.zoneTravelGraph, self.zoneTravelCache = mine.zoneTravelGraph, mine.zoneTravelCache
        return true
    end

    -- How long each step of the build took, as "step:<name>" samples in the
    -- diagnostic trace, so a long slice in the game can be attributed.
    local function Timed(name, started)
        if started and D and D.PerfSample then D:PerfSample("step:" .. name, clock() - started) end
    end

    -- Create new graph
    self.graph = QR.Graph:New()
    -- The index belongs to the graph that was just discarded. Leaving it in
    -- place is worse than having none: NodesOnMap would hand back names from
    -- the old object, AddEdge would refuse them, and the edges would vanish
    -- without an error.
    self.nodeIndex = nil
    self.zoneTravelGraph = nil
    self.zoneTravelCache = nil
    if not self.graph then
        QR:Error("Failed to create graph")
        return nil
    end

    QR:Log("INFO", "BuildGraph started (" .. reason .. ")")

    local buildSuccess = true
    local buildError = nil

    -- Add zone/city nodes
    local t_zones = clock and clock()
    local success, err = pcall(function()
        self:AddZoneNodes()
    end)
    Timed("zones", t_zones)
    if not success then
        QR:Error("AddZoneNodes failed: " .. tostring(err))
        buildSuccess = false
        buildError = err
    end

    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- Add portal hub connections
    local t_portals = clock and clock()
    success, err = pcall(function()
        self:AddPortalConnections()
    end)
    Timed("portals", t_portals)
    if not success then
        QR:Error("AddPortalConnections failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end

    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- Add conditional transition nodes and edges in chunks so Pause() stays
    -- outside pcall (Lua 5.1 forbids yielding across a C-call boundary).
    local transitions = QR.TravelTransitions
    if transitions then
        local CONDITIONAL_CHUNK = 32
        local nodeIDs = {}
        for id in pairs(transitions.nodes) do
            table_insert(nodeIDs, id)
        end
        table_sort(nodeIDs)
        for startIdx = 1, #nodeIDs, CONDITIONAL_CHUNK do
            local endIdx = math_min(startIdx + CONDITIONAL_CHUNK - 1, #nodeIDs)
            local t_chunk = clock and clock()
            success, err = pcall(function()
                self:AddConditionalNodeRange(nodeIDs, startIdx, endIdx)
            end)
            Timed("portals", t_chunk)
            if not success then
                QR:Error("AddConditionalConnections failed: " .. tostring(err))
                buildSuccess = false
                buildError = buildError or err
                break
            end
            if not Pause() then return self.graph, self.lastBuildSucceeded == true end
        end

        if success then
            local edges = transitions.edges
            for startIdx = 1, #edges, CONDITIONAL_CHUNK do
                local endIdx = math_min(startIdx + CONDITIONAL_CHUNK - 1, #edges)
                local t_chunk = clock and clock()
                success, err = pcall(function()
                    self:AddConditionalEdgeRange(edges, startIdx, endIdx)
                end)
                Timed("portals", t_chunk)
                if not success then
                    QR:Error("AddConditionalConnections failed: " .. tostring(err))
                    buildSuccess = false
                    buildError = buildError or err
                    break
                end
                if not Pause() then return self.graph, self.lastBuildSucceeded == true end
            end
        end
    end

    -- Add player teleport edges
    local t_teleports = clock and clock()
    success, err = pcall(function()
        self:AddPlayerTeleportEdges()
    end)
    Timed("teleports", t_teleports)
    if not success then
        QR:Error("AddPlayerTeleportEdges failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end

    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- Add dungeon/raid entrance nodes. The two passes of AddDungeonNodes, run
    -- here so the second one -- three quarters of a build, measured on the
    -- test graph -- can pause after every node: one node took up to 3.7 ms
    -- there, and the game ran the build about five times slower.
    local dungeonNodes
    success, err = pcall(function()
        dungeonNodes = self:AddDungeonEntranceNodes()
    end)
    if success then
        for index, dn in ipairs(dungeonNodes or {}) do
            local started = clock and clock()
            success, err = pcall(self.ConnectViaContinentRouting, self, dn.name, dn.mapID, dn.x, dn.y)
            Timed("dungeon-node", started)
            if not success then break end
            if not Pause() then return self.graph, self.lastBuildSucceeded == true end
        end
    end
    if not success then
        QR:Error("AddDungeonNodes failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end
    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- Dungeon teleports the player knows. Must come after AddDungeonNodes:
    -- the nodes these edges point at do not exist before it.
    local t_dungeon_teleports = clock and clock()
    success, err = pcall(function()
        self:AddDungeonTeleportEdges()
    end)
    Timed("dungeon-teleports", t_dungeon_teleports)
    if not success then
        QR:Error("AddDungeonTeleportEdges failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end

    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- A zone whose only reason to be in the graph is its flight master. Before
    -- the island and flight passes, so the node gets its overland edges and
    -- AddFlightEdges finds an anchor on the map.
    local t_flight_masters = clock and clock()
    success, err = pcall(function()
        self:AddFlightMasterNodes()
    end)
    Timed("flight-masters", t_flight_masters)
    if not success then
        QR:Error("AddFlightMasterNodes failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end

    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- IMPORTANT: Connect all nodes on the same map with walking edges
    -- This ensures teleport destinations connect to portal hubs on the same map
    -- One map at a time, so the build can pause between maps.
    local sameMapGroups
    success, err = pcall(function()
        sameMapGroups = self:SameMapGroups()
    end)
    if success then
        for _, group in ipairs(sameMapGroups or {}) do
            local started = clock and clock()
            success, err = pcall(self.ConnectSameMapGroup, self, group)
            Timed("same-map", started)
            if not success then break end
            if not Pause() then return self.graph, self.lastBuildSucceeded == true end
        end
    end
    if not success then
        QR:Error("ConnectSameMapNodes failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end

    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- Connect island nodes to the continent graph.
    -- Portal destinations and dungeon entrances may be the only node on their
    -- map, leaving them isolated. Give each one a hub/continent edge so
    -- Dijkstra can traverse across maps.
    -- The player node last, once every other node and edge exists.
    local t_player_node = clock and clock()
    success, err = pcall(function()
        self:ConnectPlayerNode()
    end)
    Timed("player-node", t_player_node)
    if not success then
        QR:Error("ConnectPlayerNode failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end

    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- One node at a time, so the build can pause between nodes.
    local islandCandidates
    success, err = pcall(function()
        islandCandidates = self:IslandCandidates()
    end)
    if success then
        for _, nodeName in ipairs(islandCandidates or {}) do
            local started = clock and clock()
            success, err = pcall(self.ConnectIslandNode, self, nodeName)
            Timed("island-node", started)
            if not success then break end
            if not Pause() then return self.graph, self.lastBuildSucceeded == true end
        end
    end
    if not success then
        QR:Error("ConnectIslandNodes failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end

    -- Flight last, so every edge it might replace already exists. Run earlier,
    -- AddFlightEdges wrote into empty slots and its "only if it beats what is
    -- there" guard had nothing to compare against: ConnectIslandNodes then saw
    -- the node as connected and skipped the continent edge it would otherwise
    -- have written. The result was still faster at the shipped FLIGHT_SPEED,
    -- but only by margin -- recalibrating the speed below ~17 yd/s made flight
    -- routes slower than the ones they displaced. Now the guard decides it.
    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- One zone at a time, so the build can pause between zones: the pass took
    -- up to 209 ms in one piece in the owner's retail trace of 2026-11-22 to
    -- 2026-12-02.
    local flightZones
    success, err = pcall(function()
        flightZones = self:FlightZones()
    end)
    if success then
        local flightAdded = 0
        for index = 1, #(flightZones or {}) do
            local started = clock and clock()
            local ok, written = pcall(self.ConnectFlightZone, self, flightZones, index)
            Timed("flight-edges", started)
            success, err = ok, written
            if not ok then break end
            flightAdded = flightAdded + written
            if not Pause() then return self.graph, self.lastBuildSucceeded == true end
        end
        if success and flightAdded > 0 then
            QR:Debug(string_format("PathCalculator: %d flight edge(s)", flightAdded))
        end
    end
    if not success then
        QR:Error("AddFlightEdges failed: " .. tostring(err))
        buildSuccess = false
        buildError = buildError or err
    end

    -- The phase maps of the fixed graph, collected now rather than in the
    -- first search that needs them, where the collection took a slice of its
    -- own (7 ms on the test graph). Here it can pause every 16 nodes: nobody
    -- else sees this graph yet. A pause cannot cross pcall, so only the
    -- build in one piece guards it.
    if not Pause() then return self.graph, self.lastBuildSucceeded == true end
    local TRQ = QR.TravelRequirements
    if TRQ and TRQ.StaticPhaseMaps then
        if sliced then
            local collected = TRQ:StaticPhaseMaps(self.graph, function(visited)
                return visited % 16 ~= 0 or Pause()
            end)
            if not collected then return self.graph, self.lastBuildSucceeded == true end
        else
            pcall(TRQ.StaticPhaseMaps, TRQ, self.graph)
        end
    end

    -- Counted before the graph is published, so a sliced build can pause in
    -- it: the count over every edge took 3.5 ms in one piece on the test graph.
    if not Pause() then return self.graph, self.lastBuildSucceeded == true end

    -- Log graph stats
    local nodeCount, edgeCount = 0, 0
    -- The fixed graph's shape: fixed nodes, edges between them and their
    -- weights. A build that ends with the shape of the one before it most
    -- likely changed nothing (equal shapes are a hint, not a proof), which
    -- the diagnostic trace counts per reason.
    local transient = QR.Graph.IsTransientNode
    local fixedNodes, fixedEdges, fixedWeight = 0, 0, 0
    for _, node in pairs(self.graph.nodes) do
        nodeCount = nodeCount + 1
        if not transient(node) then fixedNodes = fixedNodes + 1 end
    end
    local visited = 0
    for from, edges in pairs(self.graph.edges) do
        visited = visited + 1
        if visited % 64 == 0 and not Pause() then return self.graph, self.lastBuildSucceeded == true end
        local fixedFrom = not transient(self.graph.nodes[from])
        for to, edge in pairs(edges) do
            edgeCount = edgeCount + 1
            if fixedFrom and not transient(self.graph.nodes[to]) then
                fixedEdges = fixedEdges + 1
                fixedWeight = fixedWeight + (edge.weight or 0)
            end
        end
    end
    -- Counted so an asynchronous search can tell "the graph I searched was
    -- replaced underneath me" from "I rebuilt it myself on the way in".
    self.graphBuild = (self.graphBuild or 0) + 1

    -- Only mark clean if all steps succeeded, and nothing marked the graph
    -- while the build paused.
    self.graphDirty = not buildSuccess or markedWhilePaused
    -- Remembered so CalculatePath can notice a faction change. Recorded even
    -- on a failed build: a half-built graph belongs to the faction it was
    -- attempted for.
    self.graphFaction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()

    local shape = string_format("%d:%d:%.1f", fixedNodes, fixedEdges, fixedWeight)
    if buildSuccess and shape == self.lastGraphShape and D and D.PerfCount then
        D:PerfCount("rebuild-same:" .. reason)
    end
    if buildSuccess then
        self.lastGraphShape = shape
        self.graphMovementSignature = GetMovementSignature()
    end
    QR:Log("INFO", string_format("BuildGraph complete: %d nodes, %d edges, success=%s",
        nodeCount, edgeCount, tostring(buildSuccess)))
    self.lastBuildSucceeded = buildSuccess
    -- A sliced build's span includes its pauses; only a build in one piece
    -- is a duration of work.
    if D and D.PerfSample and buildStarted then
        if sliced then
            D:PerfCount("build-sliced")
        else
            D:PerfSample("build", clock() - buildStarted)
        end
    end

    return self.graph, buildSuccess
end

--- Add a slice of conditional transition nodes to self.graph.
function PathCalculator:AddConditionalNodeRange(nodeIDs, startIdx, endIdx)
    local transitions = QR.TravelTransitions
    if not transitions then return end
    for i = startIdx, endIdx do
        local id = nodeIDs[i]
        local data = transitions.nodes[id]
        local node = {}
        for key, value in pairs(data) do node[key] = value end
        local mapID, x, y = self:ResolveMapPosition(node.mapID, node.x, node.y)
        if mapID then node.mapID, node.x, node.y = mapID, x, y end
        node.nodeType = "transition"
        self.graph:AddNode("Travel:" .. id, node)
    end
end

--- Add a slice of conditional transition edges to self.graph.
function PathCalculator:AddConditionalEdgeRange(edges, startIdx, endIdx)
    for i = startIdx, endIdx do
        local edge = edges[i]
        local from, to = "Travel:" .. edge.from, "Travel:" .. edge.to
        local seconds = edge.cost or (edge.method == "phaseswitch" and 10
            or edge.method == "flight" and 120
            or edge.noLoadingScreen and 0.001 or QR.TravelTime:GetPortalTime())
        if edge.method == "flight" and edge.distanceYards then
            seconds = QR.TravelTime.FLIGHT_OVERHEAD + edge.distanceYards / QR.TravelTime.FLIGHT_SPEED
        end
        local function add(source, target)
            local targetData, sourceData = self.graph.nodes[target], self.graph.nodes[source]
            local requirements = edge.requirements
            if edge.method == "flight" then
                requirements = {}
                for key, value in pairs(edge.requirements or {}) do requirements[key] = value end
                requirements.flightDiscovery = { sourceData, targetData }
            end
            if edge.method ~= "flight" or (QR.TravelRequirements and QR.TravelRequirements:Check(requirements, nil, true) == true) then
                self.graph:AddEdgeOption(source, target, seconds, edge.method, {
                    requirements = requirements,
                    fromMapID = sourceData.mapID, toMapID = targetData.mapID,
                    flightPoint = edge.method == "flight" and { mapID=sourceData.mapID, x=sourceData.x, y=sourceData.y } or nil,
                    estimatedTime = edge.distanceYards ~= nil,
                    instructionKey = edge.instructionKey,
                    phaseMapID = edge.method == "phaseswitch" and (targetData.phaseCheckMapID or targetData.mapID) or nil,
                    phaseArtID = edge.method == "phaseswitch" and targetData.mapArtID or nil,
                })
            end
        end
        add(from, to)
        if not edge.oneway then add(to, from) end
    end
end

--- Add sourced access-gated portals and explicit NPC phase changes.
function PathCalculator:AddConditionalConnections()
    local transitions = QR.TravelTransitions
    if not transitions then return end
    local nodeIDs = {}
    for id in pairs(transitions.nodes) do
        table_insert(nodeIDs, id)
    end
    self:AddConditionalNodeRange(nodeIDs, 1, #nodeIDs)
    self:AddConditionalEdgeRange(transitions.edges, 1, #transitions.edges)
end

--- Connect all nodes that share the same mapID with walking edges
-- This is crucial for connecting teleport destinations to nearby portal hubs
function PathCalculator:ConnectSameMapNodes()
    local connectionsAdded = 0
    for _, group in ipairs(self:SameMapGroups()) do
        connectionsAdded = connectionsAdded + self:ConnectSameMapGroup(group)
    end
    QR:Debug(string_format("Connected %d same-map node pairs", connectionsAdded))
end

--- The graph's nodes grouped by map, for maps with more than one node, in
-- the order ConnectSameMapNodes connects them.
-- @return table Array of { mapID, nodes, canFly }
function PathCalculator:SameMapGroups()
    -- Measured for the current map; unknown for any other one, so TravelTime
    -- decides from what that zone allows and what the character owns.
    local playerMapID = QR.TravelTime:GetCurrentMapID()
    local playerCanFly = GetCachedIsFlyable(playerMapID)

    -- Group nodes by mapID
    local nodesByMap = {}
    for nodeName, nodeData in pairs(self.graph.nodes) do
        if nodeData.mapID then
            if not nodesByMap[nodeData.mapID] then
                nodesByMap[nodeData.mapID] = {}
            end
            table_insert(nodesByMap[nodeData.mapID], {name = nodeName, data = nodeData})
        end
    end

    local groups = {}
    for mapID, nodes in pairs(nodesByMap) do
        if #nodes > 1 then
            -- The current map's flight permission is measured. A remote map is
            -- not: passing false there said "this zone is ground-only", which
            -- is a claim, and it kept TravelTime's own zone model from ever
            -- being consulted. Nil says the caller does not know.
            local canFly
            if mapID == playerMapID then canFly = playerCanFly or false end
            groups[#groups + 1] = { mapID = mapID, nodes = nodes, canFly = canFly }
        end
    end
    return groups
end

--- Connect every pair of nodes of one map group with walking edges.
-- @param group table One entry of SameMapGroups
-- @return number Pairs connected
function PathCalculator:ConnectSameMapGroup(group)
    local mapID, nodes, canFly = group.mapID, group.nodes, group.canFly
    local connectionsAdded = 0
    -- Connect each pair of nodes on this map
    for i = 1, #nodes do
        for j = i + 1, #nodes do
            local nodeA = nodes[i]
            local nodeB = nodes[j]

            -- Check if edge already exists; override coarse "travel" estimates
            -- Check both directions since AddBidirectionalEdge writes both
            local existingEdge = self.graph:GetEdge(nodeA.name, nodeB.name)
            local reverseEdge = self.graph:GetEdge(nodeB.name, nodeA.name)
            if nodeA.name == PLAYER_NODE or nodeB.name == PLAYER_NODE
                or (existingEdge and existingEdge.edgeType == "flight" and existingEdge.data and existingEdge.data.requirements)
                or (reverseEdge and reverseEdge.edgeType == "flight" and reverseEdge.data and reverseEdge.data.requirements)
                or ((not existingEdge or existingEdge.edgeType == "travel")
                and (not reverseEdge or reverseEdge.edgeType == "travel")) then
                -- Calculate walking time
                local walkTime = SafeEstimateWalkingTime(
                    nodeA.data.x or 0.5, nodeA.data.y or 0.5,
                    nodeB.data.x or 0.5, nodeB.data.y or 0.5,
                    canFly, mapID
                )

                -- Add bidirectional walking edge
                local edgeData = {
                    autoConnected = true,
                    mapID = mapID,
                }
                self.graph:AddEdgeOption(nodeA.name, nodeB.name, walkTime, "walk", edgeData)
                self.graph:AddEdgeOption(nodeB.name, nodeA.name, walkTime, "walk", edgeData)
                connectionsAdded = connectionsAdded + 1
            end
        end
    end
    return connectionsAdded
end

--- Add capital cities and major hubs as nodes
-- Filters by player faction
function PathCalculator:AddZoneNodes()
    local playerFaction = QR.PlayerInfo:GetFaction()

    for nodeName, nodeData in pairs(QR.CAPITAL_CITIES or {}) do
        -- Check faction compatibility
        local factionMatch = nodeData.faction == "both" or nodeData.faction == playerFaction

        if factionMatch then
            self.graph:AddNode(nodeName, {
                mapID = nodeData.mapID,
                x = nodeData.x,
                y = nodeData.y,
                faction = nodeData.faction,
                nodeType = "city",
            })
        end
    end
end

--- Add portal hub nodes and their portal edges
-- Uses QR:GetAvailablePortals() to get faction-filtered portals
function PathCalculator:AddPortalConnections()
    local portals = QR:GetAvailablePortals()

    -- Add hub nodes and portal edges
    for hubName, hubData in pairs(portals.hubs) do
        -- Ensure hub node exists
        if not self.graph.nodes[hubName] then
            self.graph:AddNode(hubName, {
                mapID = hubData.mapID,
                x = hubData.x,
                y = hubData.y,
                faction = hubData.faction,
                nodeType = "hub",
            })
        end

        -- Add edges from hub to each portal destination
        for _, portal in ipairs(hubData.portals) do
            local destName = portal.destination

            -- Ensure destination node exists
            if not self.graph.nodes[destName] then
                self.graph:AddNode(destName, {
                    mapID = portal.mapID,
                    x = portal.x,
                    y = portal.y,
                    nodeType = "destination",
                })
            end

            -- Add portal edge with travel time as weight
            local travelTime = QR.TravelTime:GetPortalTime()
            if not QR.TravelRequirements or not QR.TravelRequirements:HasReplacement(hubData.mapID, portal.mapID, "portal") then
                self.graph:AddEdge(hubName, destName, travelTime, "portal", { portalData = portal })
            end
        end
    end

    -- Add standalone portal connections (boats, zeppelins, trams)
    for _, transport in ipairs(portals.standalone) do
        local fromName = transport.name .. " (Start)"
        local toName = transport.name .. " (End)"

        -- Create nodes for transport endpoints if needed
        if not self.graph.nodes[fromName] then
            self.graph:AddNode(fromName, {
                mapID = transport.from.mapID,
                x = transport.from.x,
                y = transport.from.y,
                nodeType = "transport",
            })
        end

        if not self.graph.nodes[toName] then
            self.graph:AddNode(toName, {
                mapID = transport.to.mapID,
                x = transport.to.x,
                y = transport.to.y,
                nodeType = "transport",
            })
        end

        -- Add transport edge
        local travelTime = transport.travelTime or QR.TravelTime:GetTransportTime(transport.type)
        local replaced = QR.TravelRequirements and QR.TravelRequirements:HasReplacement(
            transport.from.mapID, transport.to.mapID, transport.type or "portal")
        if not replaced then
            self.graph:AddEdge(fromName, toName, travelTime, transport.type, { transportData = transport })
        end

        -- Preserve each independent direction/method. A ship remains available
        -- even if a sourced quest-gated portal connects the same pair of maps.
        local reverseReplaced = QR.TravelRequirements and QR.TravelRequirements:HasReplacement(
            transport.to.mapID, transport.from.mapID, transport.type or "portal")
        if transport.bidirectional and not reverseReplaced then
            self.graph:AddEdge(toName, fromName, travelTime, transport.type, { transportData = transport })
        end
    end
end

--- Add edges for player's available teleport methods
-- Uses PlayerInventory:GetAllTeleports() to get available teleports
function PathCalculator:AddPlayerTeleportEdges()
    local teleports = QR.PlayerInventory:GetAllTeleports()

    -- Add "Player Location" as a special node
    if not self.graph.nodes[PLAYER_NODE] then
        local mapID, x, y = self:GetPlayerPosition()
        if not mapID then return end  -- In loading screen or unmapped area

        self.graph:AddNode(PLAYER_NODE, {
            mapID = mapID,
            x = x,
            y = y,
            nodeType = "player",
            isDynamic = true,
        })
    end

    -- Add edges from player location to each teleport destination
    for teleportID, teleport in pairs(teleports) do
        local destinations
        if QR.TeleportDestinations then
            destinations = QR.TeleportDestinations:GetDestinations(teleportID, teleport)
        else
            local data = teleport.data
            if QR.Hearthstone then data = QR.Hearthstone:ResolveTeleport(data) end
            destinations = data and { data } or {}
        end
        for _, data in ipairs(destinations) do
            local usable = not (issecretvalue and issecretvalue(teleport.isUsable)) and teleport.isUsable ~= false
            local eligible = QR.PlayerInfo:CanUseTeleport(data)
            if data and data.mapID and not data.isDynamic and not data.isRandom and usable and eligible then
                local destName = data.nodeKey or data.destination or data.name

                -- Ensure destination node exists
                if not self.graph.nodes[destName] then
                    self.graph:AddNode(destName, {
                        mapID = data.mapID,
                        x = data.x or 0.5,
                        y = data.y or 0.5,
                        nodeType = "teleport_dest",
                    })
                end

                -- Check max cooldown filter — skip teleports that exceed threshold
                local skipTeleport = false
                local maxCDHours = QR.db and QR.db.maxCooldownHours
                if maxCDHours and maxCDHours < 24 then  -- 24 = "no filter"
                    local maxCDSeconds = maxCDHours * 3600
                    if QR.CooldownTracker then
                        local cdInfo = QR.CooldownTracker:GetCooldown(teleportID, teleport.sourceType)
                        if cdInfo and cdInfo.duration and cdInfo.duration > maxCDSeconds then
                            skipTeleport = true
                        end
                    end
                end

                if not skipTeleport then
                    -- Calculate effective travel time (with optional cooldown wait)
                    local includeCooldown = QR.db and QR.db.considerCooldowns
                    local travelTime = QR.TravelTime:GetEffectiveTime(teleportID, data, includeCooldown, teleport.sourceType)

                    self.graph:AddEdgeOption(PLAYER_NODE, destName, travelTime, "teleport", {
                        teleportID = teleportID,
                        teleportData = data,
                        sourceType = teleport.sourceType,
                        requirements = data.requirements,
                    })
                end
            end
        end
    end
end

--- Re-price the player's teleport edges against live cooldown state.
-- AddPlayerTeleportEdges bakes the remaining cooldown into the edge weight, but
-- it only runs inside BuildGraph, and no cooldown event marks the graph dirty —
-- PlayerInventory registers BAG_UPDATE, PLAYER_EQUIPMENT_CHANGED, TOYS_UPDATED
-- and SPELLS_CHANGED, but neither BAG_UPDATE_COOLDOWN nor SPELL_UPDATE_COOLDOWN.
-- Weights therefore froze at build time in both directions: a teleport used
-- after the build stayed priced as ready, and one that was on cooldown during
-- the build stayed expensive long after it came back up.
-- Registering the cooldown events instead would mean a full rebuild on events
-- that fire constantly; this is O(number of teleports) and needs no rebuild.
function PathCalculator:RefreshTeleportEdgeWeights()
    local outgoing = self.graph and self.graph.edges[PLAYER_NODE]
    if not outgoing then return end
    local includeCooldown = QR.db and QR.db.considerCooldowns
    for target, edge in pairs(outgoing) do
        local options = {}
        for _, option in ipairs(edge.alternatives or { edge }) do
            local data = option.data
            if option.edgeType == "teleport" and data and data.teleportID and data.teleportData then
                local seconds = QR.TravelTime:GetEffectiveTime(
                    data.teleportID, data.teleportData, includeCooldown, data.sourceType)
                if IsFiniteNumber(seconds) then
                    options[#options + 1] = {
                        weight = math_max(0.001, seconds), edgeType = "teleport", data = data,
                    }
                end
            else
                options[#options + 1] = option
            end
        end
        self.graph:SetEdgeOptions(PLAYER_NODE, target, options)
    end
end

--- Add dungeon/raid entrance nodes to the graph
-- Each entrance becomes a node connected to its parent zone via walking edge
function PathCalculator:AddDungeonNodes()
    -- BuildGraph runs the two passes itself, so it can pause between nodes.
    local dungeonNodes = self:AddDungeonEntranceNodes()
    for _, dn in ipairs(dungeonNodes or {}) do
        self:ConnectViaContinentRouting(dn.name, dn.mapID, dn.x, dn.y)
    end
end

--- First pass of AddDungeonNodes: add every entrance node, index the nodes.
-- @return table|nil the entrances to connect: {name, mapID, x, y}
function PathCalculator:AddDungeonEntranceNodes()
    if not QR.DungeonData or not QR.DungeonData.scanned then
        QR:Debug("PathCalculator: DungeonData not available, skipping dungeon nodes")
        return
    end

    -- First pass: add all dungeon nodes
    local dungeonNodes = {}
    local addedCount = 0
    for instanceID, inst in pairs(QR.DungeonData.instances) do
        if inst.zoneMapID and inst.x and inst.y and inst.name then
            local nodeName = "Dungeon: " .. inst.name
            self.graph:AddNode(nodeName, {
                mapID = inst.zoneMapID,
                x = inst.x,
                y = inst.y,
                journalInstanceID = instanceID,
                isRaid = inst.isRaid,
                isDungeon = true,
            })
            table_insert(dungeonNodes, {name = nodeName, mapID = inst.zoneMapID, x = inst.x, y = inst.y})
            addedCount = addedCount + 1
        end
    end

    -- Second pass: connect dungeon nodes via continent routing
    -- (all dungeon+teleport nodes exist by now, so adjacency edges work)
    -- The index is built once here rather than per node: without it each of the
    -- hundreds of dungeon nodes drives four full scans of the node table.
    self:BuildNodeIndex()
    QR:Debug(string_format("PathCalculator: added %d dungeon/raid entrance nodes", addedCount))
    return dungeonNodes
end

-------------------------------------------------------------------------------
-- Path Calculation Methods
-------------------------------------------------------------------------------

-- Why a route calculation produced nothing. "Cannot reach" and "cannot
-- currently establish a route" are different answers and need different
-- responses from the player, so the caller is told which one it got.
PathCalculator.FAILURE = {
    INVALID_DESTINATION = "invalid_destination",
    POSITION_UNAVAILABLE = "position_unavailable",
    GRAPH_UNAVAILABLE = "graph_unavailable",
    SEARCH_LIMIT = "search_limit",
    BLOCKED = "blocked",
    STEP_REJECTED = "step_rejected",
    SUPERSEDED = "superseded",
    NO_CONNECTION = "no_connection",
    INTERNAL_ERROR = "internal_error",
}

-- Reason codes the graph and the requirement layer produce, mapped onto the
-- codes callers see.
local SEARCH_FAILURE = {
    unknown_node = PathCalculator.FAILURE.NO_CONNECTION,
    disconnected = PathCalculator.FAILURE.NO_CONNECTION,
    search_limit = PathCalculator.FAILURE.SEARCH_LIMIT,
    blocked = PathCalculator.FAILURE.BLOCKED,
    blocked_start = PathCalculator.FAILURE.BLOCKED,
    step_rejected = PathCalculator.FAILURE.STEP_REJECTED,
}

local FAILURE_MESSAGE = {
    invalid_destination = "ROUTE_FAIL_INVALID_DESTINATION",
    position_unavailable = "ROUTE_FAIL_POSITION_UNAVAILABLE",
    graph_unavailable = "ROUTE_FAIL_GRAPH_UNAVAILABLE",
    search_limit = "ROUTE_FAIL_SEARCH_LIMIT",
    blocked = "ROUTE_FAIL_BLOCKED",
    step_rejected = "ROUTE_FAIL_STEP_REJECTED",
    superseded = "ROUTE_FAIL_SUPERSEDED",
    no_connection = "ROUTE_FAIL_NO_CONNECTION",
    internal_error = "ROUTE_FAIL_INTERNAL",
}

-- Whether trying the same request again can succeed without the player doing
-- anything. A search budget is worth retrying; a missing connection is not.
local FAILURE_RETRYABLE = {
    superseded = true,
    position_unavailable = true,
    graph_unavailable = true,
    search_limit = true,
}

--- Describe a failure for display.
-- @param failure table Second return value of CalculatePath
-- @return string Localized sentence naming what happened
function PathCalculator:DescribeFailure(failure)
    local reason = type(failure) == "table" and failure.reason or failure
    -- No failure table is not an internal error. A caller that produced no
    -- route without saying why -- a waypoint that disappeared between the
    -- lookup and the calculation -- gets the plain "no route" sentence.
    if reason == nil then return QR.L["NO_PATH_FOUND"] end
    local key = FAILURE_MESSAGE[reason] or FAILURE_MESSAGE.internal_error
    return QR.L[key]
end

local function Failure(reason, detail)
    local failure = { reason = reason, retryable = FAILURE_RETRYABLE[reason] == true }
    if type(detail) == "table" then
        failure.blockedFrom, failure.blockedTo = detail.from, detail.to
        failure.requirements = detail.requirements
    end
    return failure
end

--- Calculate optimal path to a destination
-- Rebuilds graph, adds destination node, runs Dijkstra
-- @param destMapID number The destination map ID
-- @param destX number The destination X coordinate (0-1)
-- @param destY number The destination Y coordinate (0-1)
-- @return table|nil {path, totalTime, edges, steps}, or nil on failure
-- @return table|nil On failure: {reason, retryable, blockedFrom, blockedTo, requirements}
function PathCalculator:CalculatePath(destMapID, destX, destY, destTitle)
    destMapID, destX, destY = self:ResolveMapPosition(destMapID, destX, destY)
    if not destMapID then return nil, Failure(self.FAILURE.INVALID_DESTINATION) end
    self:NoteJourneyDestination(destMapID, destX, destY)
    if type(destTitle) ~= "string" then destTitle = nil end
    -- Rebuild graph if needed. Faction is part of "needed": AddZoneNodes and
    -- AddFlightEdges both read it at build time, so a graph built before a
    -- pandaren picked a side describes the wrong character. Nothing else can
    -- change faction mid-session, so this comparison is free the rest of the
    -- time.
    local faction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()
    if self.graph and self.graphFaction and faction and self.graphFaction ~= faction then
        QR:Debug("PathCalculator: faction changed from " .. tostring(self.graphFaction)
            .. " to " .. tostring(faction) .. ", rebuilding the graph")
        self.graphDirty = true
        self.dirtyReason = "faction"
    end
    if self.graphDirty or not self.graph then
        -- Whether the build itself succeeded, not graphDirty: a build that a
        -- newer mark reached while it paused leaves the graph marked for the
        -- next calculation, and this one still uses the graph it just built.
        local _, built = self:BuildGraph()
        if not built or not self.graph then return nil, Failure(self.FAILURE.GRAPH_UNAVAILABLE) end
    end
    -- Recorded after any rebuild this calculation did itself, so the guard in
    -- ResumeAsync only fires on a rebuild by somebody else. Capturing the graph
    -- before the coroutine started made an ordinary search discard its own
    -- correct result whenever it had to build the graph on the way in.
    -- Only the asynchronous coroutine itself may re-arm its own baseline. A
    -- synchronous CalculatePath running while it is suspended would otherwise
    -- re-arm it, and a rebuild by that caller would then go unnoticed.
    if self.asyncRunning and coroutine.running() == self.asyncRunning.thread then
        self.asyncRunning.graphBuild = self.graphBuild or 0
    end

    -- Update player location node. No position is a temporary state during
    -- loading, not an unreachable destination.
    if self:UpdatePlayerLocation() == false then return nil, Failure(self.FAILURE.POSITION_UNAVAILABLE) end

    -- Cooldowns move without marking the graph dirty, so re-price the player's
    -- teleport edges against live state before searching.
    self:RefreshTeleportEdgeWeights()

    -- Build human-readable destination node name
    local destZoneName
    if C_Map and C_Map.GetMapInfo then
        local destMapInfo = C_Map.GetMapInfo(destMapID)
        if destMapInfo and destMapInfo.name then
            destZoneName = destMapInfo.name
        end
    end
    local destName
    if destTitle and destTitle ~= "" then
        destName = destTitle
    elseif destZoneName then
        destName = destZoneName
    else
        destName = string_format("Map %d", destMapID)
    end
    -- Ensure unique node name (title might conflict with existing nodes like city names)
    if self.graph.nodes[destName] then
        destName = destName .. string_format(" (%.0f, %.0f)", destX * 100, destY * 100)
    end
    local baseName, suffix = destName, 1
    while self.graph.nodes[destName] do
        suffix = suffix + 1
        destName = baseName .. " #" .. suffix
    end

    -- Add destination node. Transient: it exists for this search only, and
    -- what is derived from the fixed graph (QR.Graph.IsTransientNode) ignores it.
    self.graph:AddNode(destName, {
        mapID = destMapID,
        x = destX,
        y = destY,
        nodeType = "destination",
        transient = true,
    })

    -- Debug: Show destination continent info
    if QR.debugMode then
        local destContinent = QR.GetContinentForZone and QR.GetContinentForZone(destMapID) or "unknown"
        QR:Debug(string_format("Destination map %d is on continent: %s", destMapID, tostring(destContinent)))

        -- Show nodes on same continent
        local sameContinentNodes = {}
        for nodeName, nodeData in pairs(self.graph.nodes) do
            if nodeData.mapID then
                local nodeContinent = QR.GetContinentForZone and QR.GetContinentForZone(nodeData.mapID)
                if nodeContinent == destContinent then
                    table_insert(sameContinentNodes, string_format("%s (map %d)", nodeName, nodeData.mapID))
                end
            end
        end
        QR:Debug(string_format("  Nodes on same continent: %d", #sameContinentNodes))
        for i, name in ipairs(sameContinentNodes) do
            if i <= DEBUG_DISPLAY_LIMIT then
                QR:Debug(string_format("    - %s", name))
            end
        end
        if #sameContinentNodes > DEBUG_DISPLAY_LIMIT then
            QR:Debug(string_format("    ... and %d more", #sameContinentNodes - DEBUG_DISPLAY_LIMIT))
        end
    end

    -- Connect destination to nearby nodes on the same map
    self:ConnectNearbyNodes(destName, destMapID, destX, destY)

    -- Debug: Show edges created for destination
    if QR.debugMode then
        local destEdges = self.graph.edges[destName]
        if destEdges then
            local edgeCount = 0
            for _ in pairs(destEdges) do edgeCount = edgeCount + 1 end
            QR:Debug(string_format("Destination has %d outgoing edges:", edgeCount))
            local shown = 0
            for toNode, edge in pairs(destEdges) do
                if shown < DEBUG_DISPLAY_LIMIT then
                    QR:Debug(string_format("    -> %s (%s, %ds)", toNode, edge.edgeType, edge.weight))
                    shown = shown + 1
                end
            end
        else
            QR:Warn("Destination has NO outgoing edges!")
        end
    end

    -- Run Dijkstra's algorithm. Only this search may yield to the asynchronous
    -- driver (see QR.Graph.AllowYield); the graph is complete here.
    local path, totalTime, pathEdges, searchReason, blocked
    QR.Graph.AllowYield(true)
    if QR.TravelRequirements then
        path, totalTime, pathEdges, searchReason, blocked =
            QR.TravelRequirements:FindPath(self.graph, PLAYER_NODE, destName)
    else
        path, totalTime, pathEdges, searchReason = self.graph:FindShortestPath(PLAYER_NODE, destName)
    end
    QR.Graph.AllowYield(false)

    if not path then
        -- Clean up destination node on failure
        self.graph:RemoveNode(destName)
        local reason = SEARCH_FAILURE[searchReason] or self.FAILURE.NO_CONNECTION
        QR:Debug("Dijkstra found no path: " .. reason)
        QR:Log("WARN", string_format("No path found to map %d (%.2f, %.2f): %s",
            destMapID, destX, destY, reason))
        return nil, Failure(reason, blocked)
    end

    QR:Log("INFO", string_format("Path found to map %d: %d nodes, %ds", destMapID, #path, totalTime or 0))

    -- Build human-readable steps BEFORE removing destination node
    -- (BuildSteps needs node data for coordinates and zone name resolution)
    local stepOk, steps = pcall(function() return self:BuildSteps(path, pathEdges) end)

    -- Clean up temporary destination node (always, even if BuildSteps errors)
    self.graph:RemoveNode(destName)

    if not stepOk then
        QR:Error("BuildSteps error: " .. tostring(steps))
        return nil, Failure(self.FAILURE.INTERNAL_ERROR)
    end

    -- Collapse consecutive walk/travel steps
    steps = self:CollapseConsecutiveSteps(steps)

    -- Absorb walk steps that follow a transport to the same map
    -- e.g. "Teleport to Stormwind" + "Go to Stormwind" → just "Teleport to Stormwind"
    steps = self:AbsorbRedundantWalkSteps(steps)

    return {
        path = path,
        totalTime = totalTime,
        edges = pathEdges,
        steps = steps,
    }
end

-------------------------------------------------------------------------------
-- Rejected steps
--
-- A predicted portal can be absent, an NPC can be gone, a connection can be
-- unusable for a reason QuickRoute has no way to check. The player says so once
-- and the journey is replanned without that connection, keeping the
-- destination.
--
-- A rejection is not unlock data. It applies to one direction of one
-- connection, it lives only for this session, and nothing writes it to disk:
-- being unable to use a step today is not evidence about the character.
-------------------------------------------------------------------------------

-- Refusal key -> the destination it was made for. "For this journey" was a
-- claim in a comment and nothing enforced it.
--
-- Clearing the set whenever the destination changed was the wrong enforcement:
-- CalculatePath also runs for every candidate of a vendor comparison and for
-- every tracked quest, so an ordinary background refresh wiped the player's
-- refusals seconds after they made them. Stamping each refusal with its
-- destination instead means a calculation for somewhere else simply does not
-- see it, and coming back to the original destination does.
local excludedEdges = {}
local currentJourney

local function JourneyKey(mapID, x, y)
    return string_format("%d:%.4f:%.4f", mapID, x or 0, y or 0)
end

-- Both sides of the comparison must be resolved the same way. CalculatePath
-- resolves before it stamps, while every producer of `result.waypoint` stores
-- what the player pointed at -- a continent pin, a microzone -- so a refusal
-- made on such a route was stamped with one key and read against another, and
-- the refused step came straight back.
local function ResolvedJourneyKey(self, destination)
    if type(destination) ~= "table" or not IsMapID(destination.mapID) then return nil end
    local mapID, x, y = self:ResolveMapPosition(destination.mapID, destination.x, destination.y)
    if not mapID then return nil end
    return JourneyKey(mapID, x, y)
end

local function EdgeKey(from, to)
    return tostring(from) .. "\1" .. tostring(to)
end

--- The graph hops one displayed row stands for.
-- A merged or absorbed row's own from/to can span several hops, which is not a
-- connection the router knows. Refusing a row means refusing these.
-- @param step table A route step
-- @return table Array of {from, to}
function PathCalculator:StepEdgePairs(step)
    if type(step) ~= "table" then return {} end
    if type(step.edgePairs) == "table" and #step.edgePairs > 0 then return step.edgePairs end
    if step.from == nil or step.to == nil then return {} end
    return { { from = step.from, to = step.to } }
end

--- Refuse one connection, in one direction, for one journey.
-- The destination is a parameter, not a global. `currentJourney` is rewritten
-- by every CalculatePath, including the background ones a quest button or a
-- vendor comparison makes, so reading it here stamped the refusal with whatever
-- happened to be calculated last rather than with the route on screen.
-- @param from string Node the step starts at
-- @param to string Node the step leads to
-- @param destination table|nil {mapID, x, y}; the current one when omitted
function PathCalculator:ExcludeEdge(from, to, destination, strictDestination)
    if from == nil or to == nil then return false end
    local key = ResolvedJourneyKey(self, destination)
    if strictDestination and not key then return false end
    -- `true` when no destination is known at all: a refusal that applies until
    -- it is cleared is safer than one that silently applies to nothing.
    excludedEdges[EdgeKey(from, to)] = key or currentJourney or true
    return true
end

--- Say which destination is being routed to right now.
-- Refusals made for it apply to it, and to nothing else.
-- @return boolean True when the destination was accepted
function PathCalculator:NoteJourneyDestination(mapID, x, y)
    if not IsMapID(mapID) then return false end
    currentJourney = JourneyKey(mapID, x, y)
    return true
end

--- Accept a previously refused connection again.
function PathCalculator:IncludeEdge(from, to)
    if from == nil or to == nil then return false end
    excludedEdges[EdgeKey(from, to)] = nil
    return true
end

--- Forget every refusal, for example when a new journey starts.
function PathCalculator:ClearExcludedEdges()
    excludedEdges = {}
    currentJourney = nil
end

--- Whether this connection is refused for this journey.
--- Whether this connection is refused for the journey being calculated.
-- The journey is the one the calculation is for, not a parameter: every caller
-- is inside a search, and a search that is parked between frames carries its
-- own journey through ResumeAsync.
function PathCalculator:IsEdgeExcluded(from, to)
    local stamp = excludedEdges[EdgeKey(from, to)]
    if stamp == nil then return false end
    if stamp == true then return true end
    return stamp == currentJourney
end

--- Whether any connection is refused at all.
-- The probes on the failure paths are skipped when nothing is refused: with an
-- empty set the extra search is a bit-identical repeat of the one that just
-- failed.
function PathCalculator:HasExcludedEdges()
    return next(excludedEdges) ~= nil
end

--- Every refused connection, for display.
-- @return table Array of {from, to}
function PathCalculator:GetExcludedEdges()
    local list = {}
    for key in pairs(excludedEdges) do
        local from, to = key:match("^(.-)\1(.*)$")
        list[#list + 1] = { from = from, to = to }
    end
    return list
end

-------------------------------------------------------------------------------
-- Cooperative route calculation
--
-- Scheduling one calculation per frame bounds how many searches start, not what
-- one of them costs. A single expensive search still ran to completion inside
-- one frame. The driver below runs a calculation inside a coroutine, spends a
-- measured budget per slice of the graph search and continues on the next
-- frame. What that does and does not bound is set out further down.
--
-- Two guarantees matter as much as the budget. A superseded calculation cannot
-- publish: its result is dropped once it is marked superseded. And a superseded
-- calculation is still run to the end rather than abandoned, because
-- CalculatePath adds a temporary destination node to the shared graph and
-- removes it on the way out; dropping the coroutine would leave it behind.
--
-- Requests carry a consumer key and wait in a queue. A new request supersedes
-- the earlier requests of its OWN consumer and nothing else: a player who picks
-- another destination does not want the one they just replaced, and a route
-- panel refresh must not destroy the dungeon offer's search or a foreign
-- addon's. One calculation runs at a time. The budget is checked inside the
-- graph search only; building the graph, placing the player and turning the
-- path into steps run inside a slice without a check. And it bounds a slice,
-- not a frame: a finish schedules the next start for the next frame, but a
-- request that arrives before then starts the head of the queue at once, and
-- every finish schedules its own start, so a frame can run more than one
-- slice. A flag that held those starts back was tried and dropped -- if its
-- timer ever failed to fire, every later request would wait in the queue for
-- good, which is worse than a frame spending the budget twice.
--
-- A queued request reads no ambient state while it waits. CalculatePath notes
-- its own destination as the journey before anything can yield, so a request
-- that starts three frames late still answers for the destination it was made
-- for.
-------------------------------------------------------------------------------

-- Milliseconds of graph search per slice.
PathCalculator.FRAME_BUDGET_MS = 6
-- Milliseconds per slice for a background request (the quest buttons). Nobody
-- waits for its answer, so it takes a third of a route the player asked for.
-- While a foreground request waits behind it, it runs at FRAME_BUDGET_MS so it
-- is out of the way sooner.
PathCalculator.BACKGROUND_BUDGET_MS = 2
-- Seconds between two looks at a background request parked by combat.
PathCalculator.BACKGROUND_COMBAT_RECHECK = 1
PathCalculator.asyncGeneration = 0
-- Requests waiting for the calculator, oldest first.
PathCalculator.asyncQueue = {}

-- The consumers that ask for a route. A key names an owner, not a call site:
-- the route panel, a map click and the waypoint command all fill the same
-- panel, so they share one and supersede each other.
-- On the namespace rather than on PathCalculator: a route context created by
-- CreateRouteContext falls through to PathCalculator for functions only, and a
-- test that stands a double in for the calculator would take the keys with it.
local CONSUMER = {
    ROUTE_PANEL = "route_panel",
    DUNGEON_OFFER = "dungeon_offer",
    API = "api",
    GRAPH_BUILD = "graph_build",
}
QR.ROUTE_CONSUMER = CONSUMER

local function ProfileClock()
    local clock = _G.debugprofilestop
    if type(clock) ~= "function" then return nil end
    local ok, value = pcall(clock)
    if not ok or type(value) ~= "number" then return nil end
    return clock
end

-- Mark one request superseded and tell whoever asked for it.
local function Supersede(request)
    if request.superseded then return end
    request.superseded = true
    if type(request.onSuperseded) == "function" then request.onSuperseded() end
end

--- Supersede every request of one consumer, queued or running.
-- @param consumer string The consumer key
function PathCalculator:SupersedeConsumer(consumer)
    local kept = {}
    for _, request in ipairs(self.asyncQueue or {}) do
        if request.consumer == consumer then
            Supersede(request)
        else
            kept[#kept + 1] = request
        end
    end
    self.asyncQueue = kept
    local running = self.asyncRunning
    if running and running.consumer == consumer then Supersede(running) end
end

--- Supersede one request by the generation CalculatePathAsync returned.
-- What a consumer withdrawing a single request needs: its other requests, and
-- everybody else's, are left alone.
-- @param generation number
-- @return boolean True when a request with that generation was found
function PathCalculator:CancelRequest(generation)
    local found, kept = false, {}
    for _, request in ipairs(self.asyncQueue or {}) do
        if request.generation == generation then
            found = true
            request.superseded = true
        else
            kept[#kept + 1] = request
        end
    end
    self.asyncQueue = kept
    local running = self.asyncRunning
    if running and running.generation == generation then
        running.superseded = true
        found = true
    end
    return found
end

--- Supersede every calculation, queued or in flight.
-- The blunt form: nothing published afterwards, whoever asked. A running search
-- still finishes so the graph is left clean. Each request it drops is told
-- through its own `onSuperseded`, which is how the public contract hears.
-- @return number The new current generation
function PathCalculator:CancelAsync()
    self.asyncGeneration = (self.asyncGeneration or 0) + 1
    for _, request in ipairs(self.asyncQueue or {}) do Supersede(request) end
    self.asyncQueue = {}
    if self.asyncRunning then Supersede(self.asyncRunning) end
    return self.asyncGeneration
end

--- Is a request other than a background one waiting for the calculator?
-- @return boolean
function PathCalculator:HasForegroundWaiting()
    for _, request in ipairs(self.asyncQueue or {}) do
        if not request.background then return true end
    end
    return false
end

--- Calculate a route across frames.
-- @param callback function Receives (route, failure) unless this request is
--   superseded first
-- @param options table|nil `consumer` names the owner whose earlier requests
--   this one replaces; `onSuperseded` is called if this request is replaced;
--   `background` marks a request nobody is waiting for: it queues behind every
--   other request, runs at BACKGROUND_BUDGET_MS, waits out combat and writes no
--   trace entries
-- @return number The generation of this request
function PathCalculator:CalculatePathAsync(destMapID, destX, destY, destTitle, callback, options)
    options = options or {}
    local consumer = options.consumer or CONSUMER.ROUTE_PANEL
    local background = options.background == true
    local generation = (self.asyncGeneration or 0) + 1
    self.asyncGeneration = generation
    -- Before the new request is queued, so a consumer's own supersession
    -- notice cannot announce the new request as replaced by itself.
    self:SupersedeConsumer(consumer)
    self.asyncQueue = self.asyncQueue or {}
    local queue = self.asyncQueue
    -- A foreground request goes ahead of every waiting background request; a
    -- background request goes to the end.
    local position = #queue + 1
    if not background then
        for index, waiting in ipairs(queue) do
            if waiting.background then position = index; break end
        end
    end
    table_insert(queue, position, {
        generation = generation,
        consumer = consumer,
        background = background,
        onSuperseded = options.onSuperseded,
        args = { destMapID, destX, destY, destTitle },
        callback = callback,
    })
    if not background and QR.Diagnostics and QR.Diagnostics.IsTracing and QR.Diagnostics:IsTracing() then
        QR.Diagnostics:Trace("route", "route requested", {
            destMap = destMapID, destX = destX, destY = destY, destTitle = destTitle,
            consumer = tostring(consumer), generation = generation,
            queued = #self.asyncQueue, running = self.asyncRunning ~= nil,
        })
    end
    if not self.asyncRunning then self:StepAsync() end
    return generation
end

--- Build the graph across frames, as a background request.
-- Nobody waits for the result, so it runs at BACKGROUND_BUDGET_MS and pauses
-- between the steps of the build (BuildGraph). The login uses it: built in one
-- piece, the graph held a frame for 140 to 245 ms in the retail trace of
-- 2026-12-03 to 2026-12-10, in the frame where the other addons start too.
-- A newer request of the same kind replaces a queued one.
-- @return number The generation of this request
function PathCalculator:BuildGraphAsync()
    local generation = (self.asyncGeneration or 0) + 1
    self.asyncGeneration = generation
    self:SupersedeConsumer(CONSUMER.GRAPH_BUILD)
    self.asyncQueue = self.asyncQueue or {}
    table_insert(self.asyncQueue, {
        generation = generation,
        consumer = CONSUMER.GRAPH_BUILD,
        background = true,
        work = function() return self:BuildGraph() end,
    })
    if not self.asyncRunning then self:StepAsync() end
    return generation
end

--- Start the next queued request, if any and if nothing is running.
function PathCalculator:StepAsync()
    if self.asyncRunning then return end
    -- A superseded request is taken out of the queue by whatever superseded
    -- it, so the head of the queue is always live.
    local queue = self.asyncQueue or {}
    if #queue == 0 then return end
    local pending = table_remove(queue, 1)
    -- Baseline. CalculatePath raises it again if it rebuilds the graph itself,
    -- so only a rebuild by somebody else leaves the two apart.
    pending.graphBuild = self.graphBuild or 0
    pending.startedAt = GetTime and GetTime() or nil
    pending.thread = coroutine.create(pending.work or function()
        return self:CalculatePath(pending.args[1], pending.args[2], pending.args[3], pending.args[4])
    end)
    self.asyncRunning = pending
    self:ContinueAsync()
end

-- A background request does no work in combat, nor in the wait after a fight
-- (QR.POST_COMBAT_GRACE), unless a foreground request waits behind it. Parked,
-- it keeps the temporary destination node it may have added; it is resumed
-- afterwards, never dropped (see the section header).
-- @return string|nil "combat" or "grace" when it must park
local function MustPark(self, running)
    if not running.background or self:HasForegroundWaiting() then return nil end
    local inCombat = _G.InCombatLockdown
    if type(inCombat) == "function" and inCombat() == true then return "combat" end
    if QR.PostCombatGraceLeft and QR:PostCombatGraceLeft() > 0 then return "grace" end
    return nil
end

--- Run the next slice of the running calculation, or look again later when it
-- is a background request parked by combat.
function PathCalculator:ContinueAsync()
    local running = self.asyncRunning
    if not running then return end
    local parked = MustPark(self, running)
    if parked then
        local D = QR.Diagnostics
        if D and D.PerfCount then D:PerfCount(parked == "grace" and "bg-grace" or "bg-parked") end
        if C_Timer and C_Timer.After then
            C_Timer.After(self.BACKGROUND_COMBAT_RECHECK or 1, function()
                if self.asyncRunning == running then self:ContinueAsync() end
            end)
        end
        return
    end
    self:ResumeAsync()
end

--- Run one slice of the running calculation, within the search budget.
function PathCalculator:ResumeAsync()
    local running = self.asyncRunning
    if not running then return end
    local clock = ProfileClock()
    local budget = self.FRAME_BUDGET_MS or 6
    local D = QR.Diagnostics
    if running.background then
        if self:HasForegroundWaiting() then
            if D and D.PerfCount then D:PerfCount("bg-raised") end
        else
            budget = self.BACKGROUND_BUDGET_MS or 2
        end
    end
    -- One reading for both: when the slice started and where its budget ends.
    local sliceStarted = clock and clock()
    local deadline = sliceStarted and (sliceStarted + budget)
    QR.Graph.SetYieldHook(clock and function() return clock() >= deadline end or nil)
    -- The journey the search belongs to travels with the request: restored for
    -- the slice, captured again after it, and the outer one put back so a
    -- synchronous caller keeps its own. A search parked between frames used to
    -- read whatever destination a synchronous CalculatePath had set in the
    -- meantime, so its refusal checks answered for somebody else's route and
    -- the refused hop came back.
    --
    -- Nothing seeds this before the first slice: CalculatePath notes the
    -- destination before any yield is possible, so the capture below is what
    -- carries it.
    local outerJourney = currentJourney
    currentJourney = running.journey or currentJourney
    local ok, route, failure = coroutine.resume(running.thread)
    if sliceStarted and D and D.PerfSample then
        D:PerfSample(running.background and "slice-bg" or "slice-fg", clock() - sliceStarted)
    end
    running.journey = currentJourney
    currentJourney = outerJourney
    QR.Graph.SetYieldHook(nil)

    if ok and coroutine.status(running.thread) ~= "dead" then
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() self:ContinueAsync() end)
        else
            self:ResumeAsync()
        end
        return
    end

    self.asyncRunning = nil
    -- A graph build has no route and nobody to tell; BuildGraph has written
    -- its own samples and log lines.
    if running.work then
        if not ok then QR:Error("Asynchronous graph build failed: " .. tostring(route)) end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() self:StepAsync() end)
        else
            self:StepAsync()
        end
        return
    end
    if not ok then
        QR:Error("Asynchronous route calculation failed: " .. tostring(route))
        route, failure = nil, { reason = self.FAILURE.INTERNAL_ERROR, retryable = false }
    end
    if route and running.graphBuild and (self.graphBuild or 0) ~= running.graphBuild then
        QR:Debug("Asynchronous route discarded: the graph was rebuilt while it ran")
        route, failure = nil, { reason = self.FAILURE.GRAPH_UNAVAILABLE, retryable = true }
    end
    -- A superseded request never publishes, whatever it found.
    --
    -- The callback is guarded. It belongs to whoever asked, and with a queue
    -- behind it a raising callback would strand every request waiting on the
    -- calculator until somebody happened to ask again.
    if not running.background and QR.Diagnostics and QR.Diagnostics.IsTracing and QR.Diagnostics:IsTracing() then
        local args = running.args or {}
        QR.Diagnostics:Trace("route", route and "route found" or "no route", {
            destMap = args[1], destX = args[2], destY = args[3], destTitle = args[4],
            consumer = tostring(running.consumer), generation = running.generation,
            seconds = running.startedAt and GetTime and (GetTime() - running.startedAt) or nil,
            steps = route and route.steps and #route.steps or nil,
            totalTime = route and route.totalTime or nil,
            failure = failure and tostring(failure.reason) or nil,
            superseded = running.superseded and true or false,
        })
    end
    if D and D.PerfSample and running.startedAt and GetTime then
        D:PerfSample(running.background and "route-bg" or "route-fg", (GetTime() - running.startedAt) * 1000)
    end
    if not running.superseded and type(running.callback) == "function" then
        local delivered, err = pcall(running.callback, route, failure)
        if not delivered then
            QR:Error("Route callback failed: " .. tostring(err))
        end
    end
    -- The next queued request is started from the next frame rather than from
    -- here. See the section header for what that does and does not bound.
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() self:StepAsync() end)
    else
        self:StepAsync()
    end
end

--- Create a reusable calculator with its own graph and position caches.
-- Transport topology is copied once; current access/phase requirements are
-- still evaluated on every query. Exclusions are fixed for this context.
-- A tour matrix is built once and reused for every leg, so an ability that can
-- only be spent once must not appear in it. Cooldown is what decides that, not
-- the edge type: a mage teleport has no cooldown and is available for every leg
-- of the trip, while a hearthstone is gone after the first.
--
-- The classification is conservative. Only a teleport whose catalogue record
-- states a cooldown of zero counts as reusable; a missing or unknown cooldown
-- keeps the edge out, which is the behaviour every teleport had before.
local function ReusableTeleportEdge(edge)
    if edge.edgeType ~= "teleport" then return true end
    local data = edge.data and edge.data.teleportData
    return type(data) == "table" and data.cooldown == 0
end

function PathCalculator:CreateRouteContext(options)
    -- Only methods may fall through. A nil cache/index on the private object
    -- must never expose mutable state from the live PathCalculator singleton.
    local calculator = setmetatable({ graphDirty = false }, { __index = function(_, key)
        local value = PathCalculator[key]
        if type(value) == "function" then return value end
    end })
    local discoveryOverride = self.knownFlightZonesOverride
    if type(discoveryOverride) == "table" then
        calculator.knownFlightZonesOverride = {}
        for mapID, known in pairs(discoveryOverride) do calculator.knownFlightZonesOverride[mapID] = known end
    elseif type(discoveryOverride) == "boolean" then
        calculator.knownFlightZonesOverride = discoveryOverride
    end
    local excludeCooldowns = options and options.excludeCooldowns == true
    local baselineNodes = {}
    local originMapID, originX, originY
    local function prepare(instance, filterTeleports)
        local graph = instance.graph
        if not graph then return end
        if filterTeleports and excludeCooldowns then
            for from, outgoing in pairs(graph.edges) do
                for to, selected in pairs(outgoing) do
                    local retained = {}
                    for _, edge in ipairs(selected.alternatives or { selected }) do
                        if ReusableTeleportEdge(edge) then retained[#retained+1] = edge end
                    end
                    graph:SetEdgeOptions(from, to, retained)
                end
            end
        end
        baselineNodes = {}
        for name in pairs(graph.nodes) do baselineNodes[name] = true end
        instance.nodeIndex = nil
    end
    local base = self.graph
    local faction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()
    if not base or self.graphDirty or (self.graphFaction and faction and self.graphFaction ~= faction) then
        local ok = pcall(PathCalculator.BuildGraph, calculator)
        if not ok or calculator.graphDirty or not calculator.graph then return nil end
        prepare(calculator, true)
    else
        local graph = QR.Graph:New()
        for name, data in pairs(base.nodes) do
            local node = {}
            for key, value in pairs(data) do node[key] = value end
            graph:AddNode(name, node)
        end
        for from, outgoing in pairs(base.edges) do
            for to, selected in pairs(outgoing) do
                local alternatives = {}
                for _, edge in ipairs(selected.alternatives or { selected }) do
                    if not excludeCooldowns or ReusableTeleportEdge(edge) then
                        alternatives[#alternatives+1] = edge
                    end
                end
                graph:SetEdgeOptions(from, to, alternatives)
            end
        end
        calculator.graph, calculator.graphDirty = graph, false
        calculator.graphFaction = faction
        calculator.zoneTravelGraph, calculator.zoneTravelCache = nil, nil
        prepare(calculator, false)
    end
    -- CalculatePath can rebuild after a faction change. Such a rebuild remains
    -- private and must preserve this context's personal-teleport exclusion.
    calculator.BuildGraph = function(instance)
        local graph = PathCalculator.BuildGraph(instance)
        prepare(instance, true)
        return graph
    end
    calculator.UpdatePlayerLocation = function(instance)
        if not originMapID then return false end
        local graph = instance.graph
        local node = graph.nodes[PLAYER_NODE]
        if not node then
            graph:AddNode(PLAYER_NODE, { nodeType = "player" })
            node = graph.nodes[PLAYER_NODE]
            baselineNodes[PLAYER_NODE] = true
        end
        node.mapID, node.x, node.y = originMapID, originX, originY
        instance:ReconnectPlayerNode(originMapID, originX, originY)
        return true
    end
    calculator.CalculatePathFrom = function(instance, startMapID, startX, startY, destMapID, destX, destY, queryOptions)
        local mapID, x, y = instance:ResolveMapPosition(startMapID, startX, startY)
        if not mapID then return nil end
        originMapID, originX, originY = mapID, x, y
        local ok, result = pcall(PathCalculator.CalculatePath, instance,
            destMapID, destX, destY, queryOptions and queryOptions.title)
        -- CalculatePath normally removes its destination. Also recover when a
        -- connection/API/search failure interrupts it after that node is added.
        if instance.graph then
            for name in pairs(instance.graph.nodes) do
                if not baselineNodes[name] then instance.graph:RemoveNode(name) end
            end
        end
        if not ok then
            instance.nodeIndex = nil
            QR:Debug("Hypothetical route calculation failed: " .. tostring(result))
            return nil
        end
        return result
    end
    return calculator
end

--- Backward-compatible one-shot query; tours can reuse CreateRouteContext.
function PathCalculator:CalculatePathFrom(startMapID, startX, startY, destMapID, destX, destY, options)
    startMapID, startX, startY = self:ResolveMapPosition(startMapID, startX, startY)
    if not startMapID then return nil end
    local context = self:CreateRouteContext(options)
    if not context then return nil end
    return context:CalculatePathFrom(startMapID, startX, startY, destMapID, destX, destY, options)
end

--- Update player location node with current position
function PathCalculator:UpdatePlayerLocation()
    local mapID, x, y = self:GetPlayerPosition()

    -- Abort if no valid map (e.g., in instance loading, unmapped area)
    if not mapID then
        QR:Debug("Cannot get player map ID (instance/loading?)")
        return false
    end

    local node = self.graph.nodes[PLAYER_NODE]
    if not node then
        self.graphDirty = true
        self.dirtyReason = "player-node"
        return false
    end

    local moved = (node.mapID ~= mapID) or (node.x ~= x) or (node.y ~= y)

    node.mapID = mapID
    node.x = x
    node.y = y

    -- The node's walk and travel edges were computed once, in BuildGraph,
    -- against whatever map the player stood on then. Nothing marks the graph
    -- dirty on movement, so without this every route computed after a zone
    -- change until the next bag update started with a walk into the old zone.
    if moved then
        self:ReconnectPlayerNode(mapID, x, y)
    end
    return true
end

--- True when either direction between two nodes already holds a teleport edge.
-- The graph holds one edge per ordered pair, so every write is a replacement:
-- a teleport edge and a walk or travel edge between the same two nodes cannot
-- coexist. A teleport edge IS the teleport as far as the route is concerned --
-- the step carries its teleportID and its secure Use button off that edge -- so
-- an estimate written over it removes the teleport from every route until an
-- inventory event happens to rebuild the graph. ReconnectPlayerNode keeps the
-- teleport edges on purpose when the player moves; without this the very next
-- ConnectNearbyNodes overwrote them anyway.
--
-- Both directions are checked because the writers use AddBidirectionalEdge,
-- which writes both. The backward half is defence in depth, not covered code:
-- teleport edges are only ever written as PLAYER_NODE -> destination, and no
-- writer is currently reached with the player node as the target, so replacing
-- that half with `false` reddens nothing. It is kept for the case where a
-- future writer -- ConnectIslandNodes reaching a teleport destination node
-- with the player node among its candidates -- does arrive from the other side.
local function HasTeleportEdge(graph, from, to)
    local function containsTeleport(edge)
        if not edge then return false end
        if edge.edgeType == "teleport" then return true end
        for _, option in ipairs(edge.alternatives or {}) do
            if option.edgeType == "teleport" then return true end
        end
        return false
    end
    return containsTeleport(graph:GetEdge(from, to)) or containsTeleport(graph:GetEdge(to, from))
end

--- True when a walking edge may be written between two nodes.
local function CanOverwriteWithWalk(graph, from, to)
    return not HasTeleportEdge(graph, from, to)
end

--- Rebuild the player node's position-derived edges for its current map.
-- Walk and travel edges depend on where the player stands and are dropped;
-- teleport edges do not and are kept.
-- @param mapID number The player's current map ID
-- @param x number The X coordinate (0-1)
-- @param y number The Y coordinate (0-1)
function PathCalculator:ReconnectPlayerNode(mapID, x, y)
    local outgoing = self.graph.edges[PLAYER_NODE]
    if outgoing then
        for otherName, edge in pairs(outgoing) do
            local retained = {}
            for _, option in ipairs(edge.alternatives or { edge }) do
                if option.edgeType ~= "walk" and option.edgeType ~= "travel" then
                    retained[#retained + 1] = option
                end
            end
            self.graph:SetEdgeOptions(PLAYER_NODE, otherName, retained)
        end
        for _, incoming in pairs(self.graph.edges) do
            local edge = incoming[PLAYER_NODE]
            if edge and (edge.edgeType == "walk" or edge.edgeType == "travel") then
                incoming[PLAYER_NODE] = nil
            end
        end
    end

    self:ConnectNearbyNodes(PLAYER_NODE, mapID, x, y)
end

--- Connect a node to other nodes on the same map with walking edges
-- Uses zone adjacency data for proper cross-zone connections
-- @param nodeName string The node to connect
-- @param mapID number The map ID
-- @param x number The X coordinate (0-1)
-- @param y number The Y coordinate (0-1)
function PathCalculator:ConnectNearbyNodes(nodeName, mapID, x, y)
    -- Measured for the current map; unknown for any other one, so TravelTime
    -- decides from what that zone allows and what the character owns.
    local playerMapID = QR.TravelTime:GetCurrentMapID()
    local canFly
    if mapID == playerMapID then canFly = GetCachedIsFlyable(playerMapID) or false end

    -- First pass: connect to nodes on the same map
    for otherName, otherData in pairs(self.graph.nodes) do
        if otherName ~= nodeName and otherData.mapID == mapID
            and (nodeName == PLAYER_NODE or otherName == PLAYER_NODE
                or CanOverwriteWithWalk(self.graph, nodeName, otherName)) then
            -- Calculate walking time between nodes
            local walkTime = SafeEstimateWalkingTime(
                x, y,
                otherData.x, otherData.y,
                canFly, mapID
            )

            -- Add bidirectional walking edge
            local edgeData = {
                distance = QR.TravelTime:CalculateDistance(x, y, otherData.x, otherData.y),
            }
            self.graph:AddEdgeOption(nodeName, otherName, walkTime, "walk", edgeData)
            self.graph:AddEdgeOption(otherName, nodeName, walkTime, "walk", edgeData)
        end
    end

    -- Always use continent routing for robust connectivity.
    -- Same-map nodes (e.g. dungeon entrances) may be isolated from the graph,
    -- so we need hub/continent edges regardless.
    self:ConnectViaContinentRouting(nodeName, mapID, x, y)
end

--- Connect a node using continent-aware routing
-- Uses ZoneAdjacency.lua data for proper geographic routing
-- @param nodeName string The node to connect
-- @param mapID number The map ID
-- @param x number The X coordinate (0-1)
-- @param y number The Y coordinate (0-1)
--- True when a coarse "travel" estimate may be written over whatever edge is
-- already there. Continent routing only estimates; a "walk" edge produced by
-- the same-map pass is measured from real coordinates and must not be replaced.
local function CanOverwriteWithTravel(graph, from, to)
    if HasTeleportEdge(graph, from, to) then
        return false
    end
    local existing = graph:GetEdge(from, to)
    return not existing or existing.edgeType == "travel"
end

--- Index the current nodes by map, by continent, and by hub/city status.
-- ConnectViaContinentRouting filters on nothing but equality, so a lookup
-- replaces a full scan without changing which nodes match. Rebuilt whenever the
-- set of nodes changes; ConnectViaContinentRouting falls back to scanning when
-- no index is present, so a missed rebuild costs speed rather than correctness.
function PathCalculator:BuildNodeIndex()
    local byMap, byContinent, hubsAndCities = {}, {}, {}

    for nodeName, nodeData in pairs(self.graph.nodes) do
        local mapID = nodeData.mapID
        if mapID then
            local bucket = byMap[mapID]
            if not bucket then
                bucket = {}
                byMap[mapID] = bucket
            end
            bucket[#bucket + 1] = nodeName

            local continent = QR.GetContinentForZone and QR.GetContinentForZone(mapID)
            if continent then
                local cont = byContinent[continent]
                if not cont then
                    cont = {}
                    byContinent[continent] = cont
                end
                cont[#cont + 1] = nodeName
            end
        end

        if nodeData.nodeType == "hub" or nodeData.nodeType == "city" then
            hubsAndCities[#hubsAndCities + 1] = nodeName
        end
    end

    self.nodeIndex = {
        byMap = byMap,
        byContinent = byContinent,
        hubsAndCities = hubsAndCities,
    }
    return self.nodeIndex
end

--- Node names on a given map, from the index when it exists.
-- @return table Array of node names
function PathCalculator:NodesOnMap(mapID)
    if self.nodeIndex then
        return self.nodeIndex.byMap[mapID] or EMPTY_NODE_LIST
    end
    local names = {}
    for nodeName, nodeData in pairs(self.graph.nodes) do
        if nodeData.mapID == mapID then
            names[#names + 1] = nodeName
        end
    end
    return names
end

--- Connect only through documented zone links. A shared continent is not
-- evidence of a transport: disconnected islands must stay disconnected.
-- Costs are directed and cached per source map for this graph generation.
function PathCalculator:ConnectViaContinentRouting(nodeName, mapID, x, y)
    if not QR.BuildZoneTravelGraph then return end
    if not self.zoneTravelGraph then
        self.zoneTravelGraph = QR.BuildZoneTravelGraph()
        self.zoneTravelCache = {}
    end
    local function costsFrom(sourceMapID)
        local costs = self.zoneTravelCache[sourceMapID]
        if not costs then
            costs = self.zoneTravelGraph:FindDistances(sourceMapID)
            self.zoneTravelCache[sourceMapID] = costs
        end
        return costs
    end
    local forward = costsFrom(mapID)
    for otherName, otherData in pairs(self.graph.nodes) do
        local otherMapID = otherData.mapID
        if otherName ~= nodeName and otherMapID and otherMapID ~= mapID then
            local playerPair = nodeName == PLAYER_NODE or otherName == PLAYER_NODE
            local seconds = forward[otherMapID]
            if seconds and (playerPair or CanOverwriteWithTravel(self.graph, nodeName, otherName)) then
                self.graph:AddEdgeOption(nodeName, otherName, seconds, "travel", {
                    fromMapID = mapID, toMapID = otherMapID,
                    note = "Documented overland zone connections",
                })
            end
            seconds = costsFrom(otherMapID)[mapID]
            if seconds and (playerPair or CanOverwriteWithTravel(self.graph, otherName, nodeName)) then
                self.graph:AddEdgeOption(otherName, nodeName, seconds, "travel", {
                    fromMapID = otherMapID, toMapID = mapID,
                    note = "Documented overland zone connections",
                })
            end
        end
    end
end

--- Add an edge from the player to each dungeon they can teleport to.
-- Separate from AddPlayerTeleportEdges because that one runs before the dungeon
-- nodes exist and builds its own destination node from data.mapID, which these
-- spells do not carry: a dungeon teleport lands at an entrance the graph already
-- models, so it should reuse that node rather than invent a second one beside it.
function PathCalculator:AddDungeonTeleportEdges()
    if not QR.DungeonTeleportSpells or not QR.PlayerInventory then
        return
    end

    -- Index the dungeon nodes by instance, so a spell finds its entrance in one
    -- lookup rather than a scan per spell.
    local nodeByInstance = {}
    for nodeName, nodeData in pairs(self.graph.nodes) do
        if nodeData.isDungeon and nodeData.journalInstanceID then
            nodeByInstance[nodeData.journalInstanceID] = nodeName
        end
    end
    if not next(nodeByInstance) then
        return
    end

    local teleports = QR.PlayerInventory:GetAllTeleports()
    local added = 0
    for teleportID, teleport in pairs(teleports) do
        local data = teleport.data
        local instanceID = data and data.journalInstanceID
        local destName = instanceID and nodeByInstance[instanceID]
        if destName then
            local includeCooldown = QR.db and QR.db.considerCooldowns
            local travelTime = QR.TravelTime:GetEffectiveTime(teleportID, data, includeCooldown, teleport.sourceType)

            self.graph:AddEdgeOption(PLAYER_NODE, destName, travelTime, "teleport", {
                teleportID = teleportID,
                teleportData = data,
                sourceType = teleport.sourceType,
            })
            added = added + 1
        end
    end

    if added > 0 then
        QR:Debug(string_format("PathCalculator: %d dungeon teleport edge(s)", added))
    end
end

--- The flight point in a zone that THIS player can actually use.
-- Most zones have one flight master per faction and they are not in the same
-- place: The Hinterlands has Aerie Peak in the north-west for the Alliance and
-- Revantusk Village in the south-east for the Horde, and neutral towns like
-- Booty Bay and Gadgetzan have two nodes a few yards apart. Collapsing that to
-- one entry per zone priced 45 of 141 zones from a flight master half the
-- players cannot walk up to.
--
-- Returns nil when the zone has no flight master for this faction, which is a
-- real answer: 17 zones are Alliance-only and 12 are Horde-only.
--
-- Anything that is not one of the two factions -- "Neutral" for a pandaren who
-- has not chosen a side, or any value the client returns that is neither --
-- gets the primary entry, which is what the addon did before this filter
-- existed. The first version tested `not faction` instead, which can never be
-- true because GetFaction falls back to "Alliance"; a neutral character
-- therefore matched no branch and lost 74 of 141 zones and 392 of its 479
-- flight edges. (A neutral character has 479 on main, not the 599 an Alliance
-- one has, because AddZoneNodes withholds the faction capitals from them --
-- so fewer zones carry a graph node in the first place.)
--
-- Note what this branch does NOT cover: a client that has not answered yet.
-- UnitFactionGroup returns nil there and GetFaction turns that into
-- "Alliance", so such a character is filtered as Alliance rather than falling
-- through here. The fallback is for a genuine third value, not for silence.
-- @param uiMapID number
-- @return table|nil
function PathCalculator:FlightPointFor(uiMapID)
    local point = QR.FlightPoints and QR.FlightPoints[uiMapID]
    if not point then
        return nil
    end
    -- The QR.PlayerInfo guard is defence in depth, not covered code: the
    -- module is set at load and no build path reaches here without it, so
    -- dropping it reddens nothing. It is kept because a false faction here
    -- silently filters the whole flight network.
    local faction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()
    -- A character who is neither Alliance nor Horde -- a pandaren who has not
    -- chosen -- can use a neutral flight master and no other: the faction ones
    -- are hostile to them. AddZoneNodes has always read it that way for zone
    -- nodes; this returned every point instead, so one character got no
    -- Stormwind node and every Alliance flight master. One rule now, in both
    -- places, and it is the one the game plays by.
    if faction ~= "Alliance" and faction ~= "Horde" then
        return point.faction == "both" and point or nil
    end
    if point.faction == "both" or point.faction == faction then
        return point
    end
    local alt = point.alt
    -- alt.faction is always the opposite of the primary's, so reaching here
    -- means this is the player's side. The check is defence in depth against a
    -- future generator that emits a third shape, not covered code: replacing
    -- it with `if alt then` reddens nothing.
    if alt and alt.faction == faction then
        return alt
    end
    return nil
end

--- Which flight points the player has actually discovered.
-- Returns a set keyed by uiMapID, or nil when the client cannot tell us. nil is
-- not the same as empty: empty means "the player has none", nil means "do not
-- model flight at all", and the caller treats them differently. Flying from a
-- flight master you have not discovered is not possible, so guessing here would
-- hand out routes that cannot be walked.
-- @return table|nil Set of uiMapIDs, or nil if the client does not say
function PathCalculator:GetKnownFlightZones()
    if self.knownFlightZonesOverride ~= nil then return self.knownFlightZonesOverride end
    if not C_TaxiMap then return nil end
    -- Unlike GetAllTaxiNodes, this works without an open flight-master session.
    local discovery = C_TaxiMap.GetTaxiNodesForMap
    local query = discovery or C_TaxiMap.GetAllTaxiNodes
    if not query then return nil end
    local known = {}
    for uiMapID in pairs(QR.FlightPoints or {}) do
        local point = self:FlightPointFor(uiMapID)
        local ok, nodes = pcall(query, uiMapID)
        if point and ok and type(nodes) == "table" then
            for _, node in ipairs(nodes) do
                -- FlightPathState: Current=0, Reachable=1, Unreachable=2.
                local available = discovery and node.isUndiscovered == false
                    or (not discovery and (node.state == 0 or node.state == 1))
                local pos = node.position
                -- Generated data does not yet carry taxi node IDs. Match the
                -- exact modeled master by normalized position, never just zone.
                if available and pos and IsCoordinate(pos.x) and IsCoordinate(pos.y)
                    and math.abs(pos.x - point.x) <= 0.001
                    and math.abs(pos.y - point.y) <= 0.001 then
                    known[uiMapID] = true
                    break
                end
            end
        end
    end
    return known
end

--- The graph node a zone's flight edges attach to.
-- NodesOnMap yields whatever pairs() order the node table happens to have, so
-- taking its first element makes the graph depend on hash order: adding an
-- unrelated teleport rehashes the table and re-anchors flight edges on maps
-- that have nothing to do with it. Sorting fixes that.
--
-- The player node is excluded outright. It carries the position the graph was
-- built at, and ReconnectPlayerNode drops only walk and travel edges when the
-- player moves -- a flight edge would survive the move and price a flight from
-- a zone the player has left, which is a route that cannot be taken rather
-- than merely a bad estimate.
--
-- The node that best stands for the zone wins, by nodeType. A dungeon-prefix
-- test was not enough: it left Stormwind and Ironforge anchored on the Deeprun
-- Tram platform, because "Deeprun Tram (...)" sorts before "Stormwind City"
-- and neither is a dungeon. Of the anchored maps only 5 were a city that way;
-- 15 were a transport endpoint and 14 a portal destination.
local FLIGHT_ANCHOR_RANK = {
    city = 1,
    hub = 2,
    destination = 3,
    teleport_dest = 4,
    transport = 5,
}
local FLIGHT_ANCHOR_RANK_DEFAULT = 6   -- dungeons and anything unclassified

--- Give every zone with a usable flight master at least one node.
-- AddFlightEdges attaches flights only to zones that already have a node, and
-- a zone gets nodes only from a capital, portal, teleport landing, dungeon or
-- transition. A zone with none of those -- 23 retail flight zones for an
-- Alliance character, Riverglades on WoW Forever -- had a flight master in the
-- data and no flight in the graph. The node stands where the flight master
-- stands; zones that already have a node are left alone.
function PathCalculator:AddFlightMasterNodes()
    if not QR.FlightPoints then return end
    local added = false
    for uiMapID in pairs(QR.FlightPoints) do
        local point = self:FlightPointFor(uiMapID)
        if point and point.node and #self:NodesOnMap(uiMapID) == 0
            and not self.graph.nodes[point.node] then
            self.graph:AddNode(point.node, {
                mapID = uiMapID,
                x = point.x,
                y = point.y,
                nodeType = "flight_master",
            })
            added = true
        end
    end
    -- AddDungeonNodes already built the node index; a stale one hides these
    -- nodes from NodesOnMap, and FlightAnchorForMap then finds no anchor.
    if added and self.nodeIndex then
        self:BuildNodeIndex()
    end
end

function PathCalculator:FlightAnchorForMap(mapID)
    local candidates = {}
    for _, name in ipairs(self:NodesOnMap(mapID)) do
        if name ~= PLAYER_NODE then
            candidates[#candidates + 1] = name
        end
    end
    if #candidates == 0 then
        return nil
    end
    local nodes = self.graph.nodes
    local function rank(name)
        local data = nodes[name]
        local nodeType = data and data.nodeType
        return (nodeType and FLIGHT_ANCHOR_RANK[nodeType]) or FLIGHT_ANCHOR_RANK_DEFAULT
    end
    table_sort(candidates, function(a, b)
        local ra, rb = rank(a), rank(b)
        if ra ~= rb then
            return ra < rb
        end
        return a < b
    end)
    return candidates[1]
end

--- True when two flight zones are on the same taxi network.
-- Sharing a world map (continentID) is necessary but not sufficient. World map
-- 530 holds Outland and the Burning Crusade starting zones together, because
-- they share a coordinate space, and they are not one flight network -- without
-- the second test the graph offered 50 flights that cannot be taken, including
-- Azuremyst Isle to Shattrath. The addon's own continent is the second opinion,
-- and it is the same notion the rest of the routing uses.
--
-- Only world maps that actually mix continents are held to the stricter test.
-- Falling back to "allow" whenever a continent is unknown re-opened the bug for
-- any zone QR.ZoneToContinent does not cover -- map 530 has one such zone, and a
-- node placed on it would have flown to Shattrath again. On a world map whose
-- flight zones all belong to one continent there is nothing to disambiguate, so
-- an unknown zone there is allowed through.
--
-- A *_NEUTRAL continent is a wildcard on its own world map: the addon files
-- Mechagon and Tol Dagor under BFA_NEUTRAL while the rest of Kul Tiras is
-- KUL_TIRAS, and those flights do exist. Two named continents on one world map
-- stay separate, which is what keeps Kul Tiras and Zandalar apart.
local mixedWorldMaps

local function IsNeutral(continent)
    return continent ~= nil and continent:find("NEUTRAL", 1, true) ~= nil
end

local function WorldMapMixesContinents(continentID)
    if not mixedWorldMaps then
        mixedWorldMaps = {}
        local seen = {}
        -- Both halves of a zone's entry, not just the primary. The alternate
        -- carries its own world map, and a world map that only an alternate
        -- puts a second continent on would otherwise never be flagged mixed --
        -- SameFlightNetwork would then short-circuit to "same network" and
        -- offer a flight the strict test exists to refuse. No shipped zone has
        -- its two nodes on different world maps, so this changes nothing
        -- today; it is here so the alternate is treated like the entry it is.
        local function note(uiMapID, worldMap)
            local continent = QR.GetContinentForZone and QR.GetContinentForZone(uiMapID)
            if not continent or IsNeutral(continent) then
                return
            end
            local known = seen[worldMap]
            if not known then
                seen[worldMap] = continent
            elseif known ~= continent then
                mixedWorldMaps[worldMap] = true
            end
        end
        for uiMapID, point in pairs(QR.FlightPoints or {}) do
            note(uiMapID, point.continentID)
            if point.alt then
                note(uiMapID, point.alt.continentID)
            end
        end
    end
    return mixedWorldMaps[continentID] or false
end

--- Both directions must exist through masters available to this faction.
-- World maps alone cannot establish this: Outland and the Burning Crusade
-- starting zones share one map, while Dornogal / Gundargaz span two.
local function SameTaxiNetwork(a, b)
    local na, nb = a.point.network, b.point.network
    -- A regenerated FlightPoints always carries the field. An older one does
    -- not, and answering "different network" for a missing field would delete
    -- every flight edge in the graph, so the absence falls back to the world
    -- map, which is what decided this before the field existed.
    if type(na) ~= "table" or type(nb) ~= "table" then
        return a.point.continentID == b.point.continentID
    end
    local faction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()
    return na[faction] ~= nil and na[faction] == nb[faction]
end

local function SameFlightNetwork(a, b)
    if not SameTaxiNetwork(a, b) then
        return false
    end
    -- Connectivity does not justify pricing a cross-continent journey as a
    -- straight line. Neutral subregions such as Mechagon remain compatible
    -- with their own world map; a cross-world pair needs the same named landmass.
    local pa = QR.GetContinentForZone and QR.GetContinentForZone(a.mapID)
    local pb = QR.GetContinentForZone and QR.GetContinentForZone(b.mapID)
    if pa and pb and not (IsNeutral(pa) or IsNeutral(pb)) and pa ~= pb then
        return false
    end
    if a.point.continentID ~= b.point.continentID then
        return pa ~= nil and pa == pb and not IsNeutral(pa)
    end
    if not WorldMapMixesContinents(a.point.continentID) then
        return true
    end
    -- No IsNeutral test here. One was written and was dead code: a world map
    -- carrying a neutral continent alongside a single named one is not
    -- "mixed", so it returns above and never reaches this line. Kul Tiras and
    -- Mechagon are allowed by that early return, not by a wildcard. Removing
    -- the dead clause is also what lets a test see the difference -- with it
    -- present, forcing every world map through the strict path changed
    -- nothing observable.
    local ca = QR.GetContinentForZone and QR.GetContinentForZone(a.mapID)
    local cb = QR.GetContinentForZone and QR.GetContinentForZone(b.mapID)
    return ca ~= nil and cb ~= nil and ca == cb
end

--- Write one direction of a flight edge, if it is allowed and worth writing.
--
-- The teleport guard below is defence in depth, not covered code, and the same
-- kind as the backward half of HasTeleportEdge. Teleport edges are only ever
-- written PLAYER_NODE -> destination, and FlightAnchorForMap excludes the
-- player node, so no flight write can currently meet one: replacing the guard
-- with `true` reddens nothing. It is kept for the case where a future anchor
-- rule does reach a teleport destination from the other side.
-- @return boolean true when an edge was written
function PathCalculator:WriteFlightEdge(from, to, seconds, data)
    if not CanOverwriteWithWalk(self.graph, from, to) then
        return false
    end
    local existing = self.graph:GetEdge(from, to)
    -- Flying is only worth an edge where it beats what is already there;
    -- otherwise it clutters the graph with a slower alternative Dijkstra would
    -- never take, and -- worse -- discards the portal or transport data the
    -- edge it replaced was carrying.
    if existing and seconds >= existing.weight then
        return false
    end
    self.graph:AddEdge(from, to, seconds, "flight", data)
    return true
end

--- Connect the zones the player can fly between.
-- A faction-specific strongly connected TaxiPath component proves travel in
-- both directions. One-way-only connections are conservatively omitted, since
-- this layer writes paired flights. Geography remains a cost-model constraint.
--
-- Cost is a heuristic horizontal coordinate distance divided by FLIGHT_SPEED,
-- plus boarding/landing overhead. TaxiNodes positions are sourced, but this
-- does not measure the flight spline, height changes, intermediate stops, or
-- shared coordinate origins across world maps. Network reachability is proven
-- separately; the displayed time remains an estimate requiring client timing.
--- The flight zones AddFlightEdges pairs up: zones the graph models and the
-- player has discovered, each with its anchor node. The anchor is chosen once
-- per zone; the pass adds edges only, so no anchor changes while it runs.
-- @return table Array of { mapID, point, anchor }
function PathCalculator:FlightZones()
    if not QR.FlightPoints then
        return {}
    end
    local known = self:GetKnownFlightZones()
    if not known then
        QR:Debug("PathCalculator: no flight point data from the client, skipping flight edges")
        return {}
    end

    -- Only zones the graph already models AND the player has discovered.
    local usable = {}
    for uiMapID in pairs(QR.FlightPoints) do
        local point = self:FlightPointFor(uiMapID)
        if point and known[uiMapID] and next(self:NodesOnMap(uiMapID)) then
            usable[#usable + 1] = { mapID = uiMapID, point = point, anchor = self:FlightAnchorForMap(uiMapID) }
        end
    end
    -- No sort here on purpose. Iteration order does not reach the result:
    -- WriteFlightEdge writes only when the new weight beats what is already
    -- there, so the cheapest pair wins whichever order the pairs arrive in. A
    -- sort would look like it was load-bearing and no defect injection could
    -- redden it. The order that DOES matter is the anchor choice, which
    -- FlightAnchorForMap sorts.

    return usable
end

--- Write the flight edges between zone i and every later zone of `zones`.
-- One call is one unit of the pass, so a sliced build can pause after it.
-- @return number The number of edges written
function PathCalculator:ConnectFlightZone(zones, i)
    local speed = QR.TravelTime.FLIGHT_SPEED
    local overhead = QR.TravelTime.FLIGHT_OVERHEAD
    local added = 0
    for j = i + 1, #zones do
        local a, b = zones[i], zones[j]
        if SameFlightNetwork(a, b) then
            local nodeA, nodeB = a.anchor, b.anchor
            -- nodeA ~= nodeB is defence in depth, not covered code: no
            -- two flight zones currently resolve to the same anchor (0
            -- collisions over all 136), so removing it reddens nothing.
            if nodeA and nodeB and nodeA ~= nodeB then
                local dx = a.point.worldX - b.point.worldX
                local dy = a.point.worldY - b.point.worldY
                local yards = math_sqrt(dx * dx + dy * dy)
                local seconds = overhead + yards / speed
                -- Each direction is decided on its own. The graph holds one
                -- edge per ordered pair and portals and one-way transports
                -- are written unpaired, so a bidirectional write guarded by
                -- the forward edge alone replaces a portal nobody looked at:
                -- Valdrakken -> The Waking Shores went from a 10s portal to
                -- a 101s flight that way, because the guard checked the
                -- other direction.
                --
                -- Each direction also gets its OWN data. Sharing one table
                -- made "from" mean the far end on half the edges: 301 of
                -- 599. That was invisible while nothing read it, and became
                -- a wrong waypoint the moment something did -- a player in
                -- Mount Hyjal was sent to Teldrassil to board the flight.
                -- Only the two map IDs. fromNode and toNode were carried
                -- here and read by nothing, which is the same shape as the
                -- unread x/y that let a transposed projection sit in the
                -- data for four review rounds.
                if self:WriteFlightEdge(nodeA, nodeB, seconds, {
                    fromMapID = a.mapID, toMapID = b.mapID,
                }) then
                    added = added + 1
                end
                if self:WriteFlightEdge(nodeB, nodeA, seconds, {
                    fromMapID = b.mapID, toMapID = a.mapID,
                }) then
                    added = added + 1
                end
            end
        end
    end
    return added
end

--- Connect the zones the player can fly between, in one piece.
function PathCalculator:AddFlightEdges()
    local zones = self:FlightZones()
    local added = 0
    for i = 1, #zones do
        added = added + self:ConnectFlightZone(zones, i)
    end
    if added > 0 then
        QR:Debug(string_format("PathCalculator: %d flight edge(s)", added))
    end
end

--- Give the player node its position-derived edges at build time.
-- Without this the player is only connected by whatever teleports they own.
-- ConnectSameMapNodes reaches them only when another node shares their map, and
-- ConnectIslandNodes skips them by name, so a character with no teleports
-- standing somewhere with no other node -- Thunder Bluff, Warspear, most of
-- Pandaria and Draenor -- had a player node with zero edges and no route
-- anywhere until they happened to move, because ReconnectPlayerNode is the only
-- other caller and it is gated on the position having changed.
--
-- Measured on the tree before this change: 29 of the 153 zones in
-- ZoneAdjacencies could not route a teleport-less character to Stormwind.
function PathCalculator:ConnectPlayerNode()
    local nodeData = self.graph.nodes[PLAYER_NODE]
    if not nodeData or not nodeData.mapID then
        return
    end
    self:ConnectNearbyNodes(PLAYER_NODE, nodeData.mapID, nodeData.x, nodeData.y)
end

--- Connect island nodes that lack cross-map edges
-- Portal destinations and dungeon entrances may be the only node on their
-- map after ConnectSameMapNodes, leaving them isolated. This gives each
-- one continent routing edges so Dijkstra can traverse across maps.
function PathCalculator:ConnectIslandNodes()
    local connectedCount = 0
    for _, nodeName in ipairs(self:IslandCandidates()) do
        if self:ConnectIslandNode(nodeName) then connectedCount = connectedCount + 1 end
    end
    QR:Debug(string_format("ConnectIslandNodes: connected %d isolated nodes", connectedCount))
end

--- The nodes ConnectIslandNode looks at: neither the player nor a city or
-- hub, in the order of the graph's node table.
-- @return table Array of node names
function PathCalculator:IslandCandidates()
    local candidates = {}
    for nodeName, nodeData in pairs(self.graph.nodes) do
        -- Skip player node and well-connected city/hub nodes
        if nodeName ~= PLAYER_NODE
            and nodeData.mapID
            and nodeData.nodeType ~= "city"
            and nodeData.nodeType ~= "hub"
        then
            candidates[#candidates + 1] = nodeName
        end
    end
    return candidates
end

--- Give one node continent routing edges unless it already reaches the
-- broader graph. Decided when the node's turn comes, so an earlier node's
-- new edges count.
-- @param nodeName string
-- @return boolean Whether the node was connected
function PathCalculator:ConnectIslandNode(nodeName)
    local nodeData = self.graph.nodes[nodeName]
    if not nodeData then return false end
    -- Check if this node is connected to the broader graph:
    -- either has an edge to a different map, or to a city/hub node
    -- (which have portal edges to other maps)
    local edges = self.graph.edges[nodeName]
    if edges then
        for destName, _ in pairs(edges) do
            local destData = self.graph.nodes[destName]
            if destData then
                if destData.mapID ~= nodeData.mapID then return false end
                if destData.nodeType == "city" or destData.nodeType == "hub" then return false end
            end
        end
    end
    self:ConnectViaContinentRouting(
        nodeName, nodeData.mapID,
        nodeData.x or DEFAULT_COORDINATE,
        nodeData.y or DEFAULT_COORDINATE
    )
    return true
end

--- Build human-readable steps from path and edges
-- @param path table Array of node names
-- @param edges table Array of edge data
-- @return table Array of step descriptions
function PathCalculator:BuildSteps(path, edges)
    local steps = {}

    for i = 1, #path - 1 do
        local fromNode = path[i]
        local toNode = path[i + 1]
        local edge = edges[i]

        local step = {
            from = fromNode,
            to = toNode,
            time = edge.weight,
            type = edge.edgeType,
            action = "",
        }

        -- Get source node mapID for route progress tracking
        local fromNodeData = self.graph and self.graph.nodes and self.graph.nodes[fromNode]
        if fromNodeData then
            step.fromMapID = fromNodeData.mapID
        end

        -- Get destination node coordinates for Nav button
        local toNodeData = self.graph and self.graph.nodes and self.graph.nodes[toNode]
        if toNodeData then
            step.destMapID = toNodeData.mapID
            step.destX = toNodeData.x or 0.5
            step.destY = toNodeData.y or 0.5
        end

        -- The edge only fills a gap, never overrides. It used to be allowed to
        -- overwrite destX and destY unconditionally while destMapID stayed
        -- with the node, so a step could name one node's map and another
        -- node's position -- the shape that put a flight waypoint in the wrong
        -- zone twice. Nothing writes toX or toY into edge.data (the portal
        -- descriptor that has them is nested under portalData), so those two
        -- branches were reading a field that is never set; they are gone.
        --
        -- The toMapID fallback stays and currently never fires: every edge
        -- carrying it has a to-node, so the node's map always wins. It is here
        -- for an edge whose node is missing, not because it does work today.
        if edge.data and edge.data.toMapID then
            step.destMapID = step.destMapID or edge.data.toMapID
        end

        -- Get localized display names for source and destination nodes
        -- Uses C_Map API to resolve zone and continent names for the player's locale
        local localizedToNode = GetLocalizedNodeDisplayName(toNode, toNodeData and toNodeData.mapID)
        step.localizedTo = localizedToNode
        local localizedFromNode = GetLocalizedNodeDisplayName(fromNode, fromNodeData and fromNodeData.mapID)
        step.localizedFrom = localizedFromNode

        -- Build action description based on edge type
        local L = QR.L
        if edge.edgeType == "teleport" then
            local teleportData = edge.data.teleportData
            if teleportData then
                step.action = string_format(L["ACTION_USE_TELEPORT"],
                    teleportData.name or "teleport",
                    localizedToNode
                )
                step.teleportID = edge.data.teleportID
                step.sourceType = edge.data.sourceType
                step.teleportData = teleportData
                step.choiceText = teleportData.choiceText
                -- Get coordinates from teleport data if available
                if teleportData.mapID then
                    step.destMapID = teleportData.mapID
                end
                if teleportData.x then
                    step.destX = teleportData.x
                end
                if teleportData.y then
                    step.destY = teleportData.y
                end
                -- Where the landing point is a catalogue guess rather than
                -- something this character was observed doing, say so on the
                -- step. `teleportData` never leaves the addon, so a consumer
                -- of the public contract cannot otherwise tell a guessed
                -- landing from a known one.
                if teleportData.isApproximate then
                    step.destApproximate = true
                end
                -- Stronger than approximate, and a different kind of claim:
                -- the MAP was chosen for this record rather than known. An
                -- approximate coordinate on the right map and a chosen map are
                -- both guesses, and a consumer deciding whether to route on
                -- one needs to tell them apart. The addon's own tooltip does.
                if teleportData.hearthstoneDefault then
                    step.destDefault = true
                end
            else
                step.action = string_format(L["STEP_TELEPORT_TO"], localizedToNode)
            end
        elseif edge.edgeType == "portal" then
            step.action = string_format(L["STEP_TAKE_PORTAL"], localizedToNode)
        elseif edge.edgeType == "phaseswitch" then
            step.phaseMapID, step.phaseArtID = edge.data.phaseMapID, edge.data.phaseArtID
            step.action = string_format(L["STEP_CHANGE_PHASE_TO"], toNodeData and toNodeData.name or localizedToNode)
        elseif edge.edgeType == "walk" or edge.edgeType == "travel" then
            -- Walk/travel step: localized node name already includes disambiguation
            step.action = string_format(L["STEP_GO_TO"], localizedToNode)
        elseif edge.edgeType == "boat" then
            step.action = string_format(L["STEP_TAKE_BOAT"], localizedToNode)
        elseif edge.edgeType == "zeppelin" then
            step.action = string_format(L["STEP_TAKE_ZEPPELIN"], localizedToNode)
        elseif edge.edgeType == "tram" then
            step.action = string_format(L["STEP_TAKE_TRAM"], localizedToNode)
        elseif edge.edgeType == "flight" then
            -- ACTION_FLY_TO already exists in every locale because the route
            -- list uses it; without this branch a flight leg fell through to
            -- STEP_GO_TO and every text surface but that list read "Go to X".
            step.action = string_format(L["ACTION_FLY_TO"], localizedToNode)
        else
            step.action = string_format(L["STEP_GO_TO"], localizedToNode)
        end

        -- Navigation coordinates: where the player needs to physically walk
        -- For portal/transport steps, navigate to the entrance (from node)
        -- For walk/travel/teleport steps, navigate to the destination (to node)
        step.navMapID = step.destMapID
        step.navX = step.destX
        step.navY = step.destY
        step.navTitle = toNode

        -- A boarded transport starts where you board it, so navigation points
        -- at the from node rather than at the destination.
        if edge.edgeType == "portal" or edge.edgeType == "boat"
            or edge.edgeType == "zeppelin" or edge.edgeType == "tram"
            or edge.edgeType == "flight" or edge.edgeType == "phaseswitch" or edge.edgeType == "jump" then
            if fromNodeData then
                step.navMapID = fromNodeData.mapID
                step.navX = fromNodeData.x or 0.5
                step.navY = fromNodeData.y or 0.5
                step.navTitle = step.action
                step.navLabel = fromNodeData.name
            end
        end

        -- The block above already put the waypoint on the right MAP, via the
        -- from node. Only the position still needs correcting: that node is
        -- whatever FlightAnchorForMap ranked highest on the map, which for the
        -- Badlands is a dungeon entrance 0.48 of the zone from Fuselight.
        -- QR.FlightPoints carries the flight master's own position -- nothing
        -- read it until this block, which is why a transposed x/y went
        -- unnoticed for four review rounds.
        if edge.edgeType == "flight" and edge.data and QR.FlightPoints then
            local master = edge.data.flightPoint or self:FlightPointFor(edge.data.fromMapID)
            if master and master.x and master.y then
                step.navX = master.x
                step.navY = master.y
            end
        end

        if edge.data and edge.data.instructionKey then
            step.instructionKey = edge.data.instructionKey
            step.action = string_format(L[step.instructionKey], localizedToNode)
            step.navTitle = step.action
        end
        table_insert(steps, step)
    end

    return steps
end

--- Collapse consecutive walk/travel steps into a single step
-- Merges "Walk to A" + "Walk to B" into "Walk to B" with combined time
-- @param steps table Array of step objects from BuildSteps
-- @return table Collapsed steps array
-- How close the player must be to count as having reached an intermediate
-- anchor, in normalized map units. 0.02 is about 2 percent of a zone.
local ANCHOR_REACHED = 0.02

--- Pick the anchor a step should navigate to right now.
-- A merged row can stand for several segments. Navigation executes them in
-- order: the first anchor the player has not reached yet, and the final
-- destination once the intermediate ones are behind them.
--
-- Arrival is a transition, not a place the player stands in. Proximity alone
-- says only "the player is here now", so re-scanning from the first anchor on
-- every call reopens an anchor the moment they walk off it. Reaching an anchor
-- writes `step.anchorCursor` on the step instead, and the cursor only ever
-- moves forward. A recalculated route builds new step tables, which is what
-- resets it; nothing else does.
--
-- This writes to the step it is given. A caller that means to re-read a route
-- from the beginning has to pass a freshly built step table, which is what
-- every calculation produces.
-- @param step table A route step, possibly carrying `waypoints`
-- @return table Anchor with mapID, x, y and title
function PathCalculator:SelectStepAnchor(step)
    local final = {
        mapID = step.navMapID or step.destMapID,
        x = step.navX or step.destX,
        y = step.navY or step.destY,
        title = step.navTitle or step.to,
    }
    local anchors = step.waypoints
    if type(anchors) ~= "table" or #anchors < 2 then return final end
    local cursor = step.anchorCursor
    if type(cursor) ~= "number" or cursor < 1 then cursor = 1 end
    for index = cursor, #anchors - 1 do
        local anchor = anchors[index]
        if anchor.mapID and anchor.x and anchor.y then
            -- Both sides are resolved the same way before they are compared.
            -- GetPlayerPosition returns the map after resolution, so comparing
            -- it against an unresolved anchor map would never match on a map
            -- that resolves to a child, and navigation would stick on the first
            -- anchor for the whole journey.
            local anchorMap, anchorX, anchorY = self:ResolveMapPosition(anchor.mapID, anchor.x, anchor.y)
            local mapID, x, y = self:GetPlayerPosition(anchorMap or anchor.mapID)
            -- No position, and a position on another map, are both no evidence
            -- that this anchor is behind the player. The cursor stays where it
            -- is rather than counting the anchor as done.
            if not anchorMap or mapID ~= anchorMap then return anchor end
            local dx, dy = x - anchorX, y - anchorY
            if (dx * dx + dy * dy) > (ANCHOR_REACHED * ANCHOR_REACHED) then return anchor end
        end
        -- Reached, or carrying no position of its own to compare against:
        -- either way this anchor is done and navigation never returns to it.
        step.anchorCursor = index + 1
    end
    return final
end

-- One step's navigation anchor: where the player is sent for that segment.
local function navigationAnchor(step)
    return {
        mapID = step.navMapID or step.destMapID,
        x = step.navX or step.destX,
        y = step.navY or step.destY,
        title = step.navTitle or step.to,
    }
end

-- Two consecutive segments may be summarised into one display row only when
-- they stay on one map.
--
-- A constrained approach -- a cave mouth, a stair, a floor change -- should
-- stop a merge too, and that is not shipped: no data source marks one. A field
-- read here and set nowhere is a declaration nothing produces, so it was
-- removed rather than left looking like protection. The map comparison is what
-- does the work today; the anchor marking returns when there are surveyed
-- approaches to drive it.
local function mergeable(current, nextStep)
    if nextStep.type ~= "walk" and nextStep.type ~= "travel" then return false end
    -- Two steps with no map are two steps with no evidence of a crossing, and
    -- that is the shape the pure display fixtures use; a known map on one side
    -- and not the other is a difference and stops the merge.
    return (current.navMapID or current.destMapID) == (nextStep.navMapID or nextStep.destMapID)
end

--- Summarise consecutive walk/travel steps into one display row.
-- Merging stops at a map change. The merged row
-- carries `waypoints`, the ordered anchors of every segment it represents, so
-- navigation can still execute them in order.
-- @param steps table Array of step objects
-- @return table Steps with same-map walk/travel runs merged
function PathCalculator:CollapseConsecutiveSteps(steps)
    if not steps or #steps <= 1 then return steps end

    local collapsed = {}
    local i = 1
    while i <= #steps do
        local step = steps[i]
        -- Check if this is a walk/travel step that can be merged
        if step.type == "walk" or step.type == "travel" then
            -- Look ahead for consecutive walk/travel steps on the same map. A
            -- merge across maps hid the zone crossing, and a merge past a
            -- map boundary hid the crossing itself; both left the
            -- player pointed straight at the final coordinate.
            local combinedTime = step.time
            local lastStep = step
            local mergedCount = 0
            local waypoints = { navigationAnchor(step) }
            -- The row's own from/to span several hops once it is merged, and
            -- that pair is not an edge in the graph. Refusing the row has to
            -- refuse the hops it stands for, so they travel with it.
            local edgePairs = { { from = step.from, to = step.to } }
            while i + 1 <= #steps and mergeable(lastStep, steps[i + 1]) do
                i = i + 1
                combinedTime = combinedTime + steps[i].time
                lastStep = steps[i]
                mergedCount = mergedCount + 1
                waypoints[#waypoints + 1] = navigationAnchor(lastStep)
                edgePairs[#edgePairs + 1] = { from = lastStep.from, to = lastStep.to }
            end
            if mergedCount > 0 then
                -- Create merged step using the final destination. The ordered
                -- anchors of the merged segments stay executable on the step:
                -- the display row is a summary, the geometry is not.
                local mergedStep = {}
                for k, v in pairs(lastStep) do mergedStep[k] = v end
                mergedStep.time = combinedTime
                mergedStep.from = step.from
                mergedStep.collapsed = true
                mergedStep.collapsedCount = mergedCount + 1
                mergedStep.waypoints = waypoints
                mergedStep.edgePairs = edgePairs
                table_insert(collapsed, mergedStep)
            else
                table_insert(collapsed, step)
            end
        else
            table_insert(collapsed, step)
        end
        i = i + 1
    end
    return collapsed
end

--- Absorb walk/travel steps that follow a transport step to the same map.
-- "Teleport to Stormwind" + "Go to Stormwind" becomes just "Teleport to Stormwind"
-- with the walk time added and destination coordinates updated.
-- @param steps table Array of step objects
-- @return table Steps with redundant walk steps absorbed
function PathCalculator:AbsorbRedundantWalkSteps(steps)
    if not steps or #steps <= 1 then return steps end

    local result = {}
    local i = 1
    while i <= #steps do
        local step = steps[i]
        local nextStep = steps[i + 1]

        -- Check: transport step followed by walk/travel to the same map
        if nextStep and TRANSPORT_TYPES[step.type]
            and (nextStep.type == "walk" or nextStep.type == "travel")
            and step.destMapID and nextStep.destMapID
            and step.destMapID == nextStep.destMapID
            and IsCoordinate(step.destX) and IsCoordinate(step.destY)
            and step.destX == nextStep.destX and step.destY == nextStep.destY then
            -- Absorb the walk into the transport step
            local merged = {}
            for k, v in pairs(step) do merged[k] = v end
            merged.time = (step.time or 0) + (nextStep.time or 0)
            -- Use the walk step's final destination but keep transport's nav coords
            merged.destX = nextStep.destX or step.destX
            merged.destY = nextStep.destY or step.destY
            merged.to = nextStep.to or step.to
            merged.localizedTo = nextStep.localizedTo or step.localizedTo
            -- `to` now names the walk's destination while `from` still names
            -- the transport's origin, so the row's own pair is not an edge.
            -- Refusing this row means refusing the transport hop.
            merged.edgePairs = { { from = step.from, to = step.to } }
            -- Keep the transport step's nav coords (portal entrance), not the walk destination
            merged.navX = step.navX or nextStep.navX or nextStep.destX
            merged.navY = step.navY or nextStep.navY or nextStep.destY
            merged.navTitle = step.navTitle or nextStep.navTitle
            table_insert(result, merged)
            i = i + 2  -- skip the absorbed walk step
        else
            table_insert(result, step)
            i = i + 1
        end
    end
    return result
end

-------------------------------------------------------------------------------
-- Event Handlers
-------------------------------------------------------------------------------

--- Called when player inventory changes
-- Marks graph as dirty for rebuild
function PathCalculator:OnInventoryChanged()
    self.graphDirty = true
    self.dirtyReason = "inventory"

    QR:Debug("Inventory changed, graph marked for rebuild")
end

-------------------------------------------------------------------------------
-- Debug Methods
-------------------------------------------------------------------------------

--- Print the current graph structure
function PathCalculator:PrintGraph()
    if not self.graph then
        print("|cFF00FF00QuickRoute|r: No graph built yet")
        return
    end

    self.graph:Print()
end

-------------------------------------------------------------------------------
-- Slash Command
-------------------------------------------------------------------------------

SLASH_QRPATH1 = "/qrpath"
SlashCmdList["QRPATH"] = function(msg)
    -- Parse arguments: mapID x y
    local args = {}
    for arg in string.gmatch(msg, "%S+") do
        table_insert(args, arg)
    end

    if #args < 3 then
        print("|cFF00FF00QuickRoute|r: Usage: /qrpath <mapID> <x> <y>")
        print("  Example: /qrpath 84 0.5 0.5")
        return
    end

    local destMapID = tonumber(args[1])
    local destX = tonumber(args[2])
    local destY = tonumber(args[3])

    if not destMapID or not destX or not destY then
        print("|cFFFF0000QuickRoute|r: Invalid arguments. Use numbers for mapID, x, and y")
        return
    end

    -- Validate mapID is a positive integer
    if destMapID <= 0 or destMapID ~= math_floor(destMapID) then
        QR:Print("|cFFFF0000Invalid map ID|r")
        return
    end

    -- Clamp coordinates to valid range
    destX = math_max(0, math_min(1, destX))
    destY = math_max(0, math_min(1, destY))

    print(string_format("|cFF00FF00QuickRoute|r: Calculating path to map %d (%.2f, %.2f)...",
        destMapID, destX, destY))

    local result = PathCalculator:CalculatePath(destMapID, destX, destY)

    if not result then
        print("|cFFFF0000QuickRoute|r: No path found to destination")
        return
    end

    print("----------------------------------------")
    print(string_format("|cFFFFFF00Total time:|r %s",
        QR.CooldownTracker:FormatTime(result.totalTime)))
    print("----------------------------------------")
    print("|cFFFFFF00Steps:|r")

    for i, step in ipairs(result.steps) do
        local timeStr = QR.CooldownTracker:FormatTime(step.time)
        print(string_format("  %d. %s |cFFAAAAAA(%s)|r", i, step.action, timeStr))
    end

    print("----------------------------------------")
end

-- Debug command to print graph
SLASH_QRGRAPH1 = "/qrgraph"
SlashCmdList["QRGRAPH"] = function(msg)
    -- Ensure graph is built
    if not PathCalculator.graph then
        PathCalculator:BuildGraph()
    end
    PathCalculator:PrintGraph()
end

-- Debug command to check zone adjacency data
SLASH_QRZONE1 = "/qrzone"
SlashCmdList["QRZONE"] = function(msg)
    local mapID = tonumber(msg)
    if not mapID then
        -- Use current map if no argument
        mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    end
    -- Clamp to valid WoW map ID range
    if mapID and (mapID < 1 or mapID > 9999 or mapID ~= math_floor(mapID)) then
        print("|cFFFF0000QuickRoute|r: Invalid mapID: " .. tostring(msg))
        return
    end

    print(string_format("|cFF00FF00QuickRoute|r: Zone Adjacency Debug for MapID %d", mapID or 0))
    print("----------------------------------------")

    -- Check if ZoneAdjacency data is loaded
    if not QR.Continents then
        print("|cFFFF0000ERROR: QR.Continents not loaded!|r")
        return
    end

    if not QR.ZoneToContinent then
        print("|cFFFF0000ERROR: QR.ZoneToContinent not loaded!|r")
        return
    end

    -- Get continent for zone
    local continent = QR.GetContinentForZone and QR.GetContinentForZone(mapID)
    print(string_format("Continent: %s", tostring(continent)))

    if continent and QR.Continents[continent] then
        local contData = QR.Continents[continent]
        print(string_format("Continent Name: %s", contData.name))
        print(string_format("Hub MapID: %d", contData.hub or 0))
    end

    -- Get adjacent zones
    local adjacent = QR.GetAdjacentZones and QR.GetAdjacentZones(mapID) or {}
    print(string_format("Adjacent Zones: %d", #adjacent))
    for _, adj in ipairs(adjacent) do
        print(string_format("  -> MapID %d (%ds travel)", adj.zone, adj.travelTime))
    end

    -- Check graph nodes on same continent
    if PathCalculator.graph then
        local sameContinent = {}
        for nodeName, nodeData in pairs(PathCalculator.graph.nodes) do
            if nodeData.mapID then
                local nodeContinent = QR.GetContinentForZone and QR.GetContinentForZone(nodeData.mapID)
                if nodeContinent == continent then
                    table_insert(sameContinent, {name = nodeName, mapID = nodeData.mapID})
                end
            end
        end
        print(string_format("Graph nodes on same continent: %d", #sameContinent))
        for _, node in ipairs(sameContinent) do
            print(string_format("  - %s (map %d)", node.name, node.mapID))
        end
    else
        print("Graph not built yet")
    end

    print("----------------------------------------")
end

-- Debug command to test path calculation with verbose output
SLASH_QRDEBUGPATH1 = "/qrdebugpath"
SlashCmdList["QRDEBUGPATH"] = function(msg)
    local oldDebug = QR.debugMode
    QR.debugMode = true

    -- Wrap in pcall to ensure debugMode is always restored
    local success, errMsg = pcall(function()
        -- Get current waypoint
        local waypoint = QR.WaypointIntegration:GetActiveWaypoint()
        if not waypoint then
            print("|cFFFF0000QuickRoute|r: No waypoint set")
            return
        end

        print(string_format("|cFF00FF00QuickRoute|r: Debug path to %s (map %d)",
            waypoint.title or "waypoint", waypoint.mapID))

        -- Force rebuild graph
        PathCalculator.graphDirty = true
        local result = PathCalculator:CalculatePath(waypoint.mapID, waypoint.x, waypoint.y)

        if result then
            print("|cFF00FF00Path found!|r")
            for i, step in ipairs(result.steps) do
                print(string_format("  %d. %s", i, step.action))
            end
        else
            print("|cFFFF0000No path found|r")
        end
    end)

    -- Always restore debug mode
    QR.debugMode = oldDebug

    if not success then
        print("|cFFFF0000QuickRoute ERROR:|r " .. tostring(errMsg))
    end
end
