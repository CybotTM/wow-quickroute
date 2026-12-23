-- Player access checks and phase-state routing. Unknown API state never grants
-- access. The user can supply an explicit current-phase assumption when the
-- client cannot report it; search itself never changes the live game state.
local ADDON_NAME, QR = ...
local pairs, ipairs, type, pcall = pairs, ipairs, type, pcall
local table_sort, table_concat = table.sort, table.concat
local math_huge = math.huge

QR.TravelRequirements = { phaseOverrides = {} }
local TR = QR.TravelRequirements

local function Known(value)
    return not (issecretvalue and issecretvalue(value)) and value ~= nil
end

local function Number(value)
    return Known(value) and type(value) == "number" and value == value
        and value > -math_huge and value < math_huge
end

local function Read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok and Known(value) then return value end
end

function TR:GetLiveMapArtID(mapID)
    -- Some revisions use distinct UiMapIDs (Uldum/Vale/Tirisfal). Standing on
    -- that alternate map is stronger evidence than querying the old map's art.
    local phases = QR.TravelPhaseGroups and QR.TravelPhaseGroups[mapID]
    local playerMap = Read(C_Map and C_Map.GetBestMapForUnit, "player")
    if phases and phases[1] and phases[2] and phases[1].mapID ~= phases[2].mapID then
        for _, phase in ipairs(phases) do if playerMap == phase.mapID then return phase.artID end end
    end
    local art = Read(C_Map and C_Map.GetMapArtID, mapID)
    if Number(art) and art > 0 then
        if not phases then return art end
        for _, phase in ipairs(phases) do if phase.artID == art then return art end end
        -- A new client art variant is unknown to this catalogue. Do not label
        -- it a verified past/present phase or block an explicit assumption.
    end
end

function TR:GetMapArtID(mapID)
    return self:GetLiveMapArtID(mapID) or self.phaseOverrides[mapID]
end

function TR:GetActivePhase(mapID)
    return self:GetMapArtID(mapID)
end

--- Conditional replacements suppress older unconditional copies of the same
-- transport. Otherwise a locked portal could be bypassed through legacy data.
function TR:HasReplacement(fromMapID, toMapID, method)
    if method and method ~= "portal" then return false end
    local data = QR.TravelTransitions
    if not data then return false end
    if self.replacementData ~= data then
        self.replacementData, self.replacementPairs = data, {}
        for _, edge in ipairs(data.edges) do
            if edge.method == "portal" then
                local from, to = data.nodes[edge.from], data.nodes[edge.to]
                self.replacementPairs[from.mapID .. ":" .. to.mapID] = true
                if not edge.oneway then self.replacementPairs[to.mapID .. ":" .. from.mapID] = true end
            end
        end
    end
    return self.replacementPairs[fromMapID .. ":" .. toMapID] or false
end

function TR:GetPhaseOptions()
    local results = {}
    for mapID, phases in pairs(QR.TravelPhaseGroups or {}) do
        local info = Read(C_Map and C_Map.GetMapInfo, mapID)
        local live = self:GetLiveMapArtID(mapID)
        local current = live or self.phaseOverrides[mapID]
        results[#results + 1] = {
            mapID = mapID, name = info and info.name or tostring(mapID),
            currentArtID = current, known = current ~= nil, phases = phases,
            source = live and "client" or (current and "assumed" or "unknown"),
        }
    end
    table_sort(results, function(a, b) return a.mapID < b.mapID end)
    return results
end

function TR:SetPhaseOverride(mapID, artID)
    local phases = QR.TravelPhaseGroups and QR.TravelPhaseGroups[mapID]
    if not phases then return false end
    local valid = artID == nil
    for _, phase in ipairs(phases) do if phase.artID == artID then valid = true end end
    if not valid then return false end
    self.phaseOverrides[mapID] = artID
    if QR.PathCalculator then QR.PathCalculator.graphDirty = true; QR.PathCalculator.dirtyReason = "phase-override" end
    return true
end

local function Boolean(value)
    if type(value) == "boolean" then return value end
end

local function Quest(id)
    return Boolean(Read(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, id))
end

local checkers = {}
local function CalendarStamp(date)
    if type(date) ~= "table" then return nil end
    local stamp = 0
    for _, field in ipairs({"year", "month", "monthDay", "hour", "minute"}) do
        if not Number(date[field]) then return nil end
        stamp = stamp * 100 + date[field]
    end
    return stamp
end

checkers.holiday = function(name)
    if not TR.calendarReady then return nil end
    local icons = QR.TravelHolidayIcons and QR.TravelHolidayIcons[name]
    if not icons then return nil end
    local today = Read(C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime)
    local month = Read(C_Calendar and C_Calendar.GetMonthInfo, 0)
    if type(today) ~= "table" or type(month) ~= "table" or not Number(today.monthDay)
        or today.month ~= month.month or today.year ~= month.year then return nil end
    local count = Read(C_Calendar and C_Calendar.GetNumDayEvents, 0, today.monthDay)
    if not Number(count) or count < 0 or count > 366 then return nil end
    for index = 1, count do
        local event = Read(C_Calendar.GetDayEvent, 0, today.monthDay, index)
        if type(event) ~= "table" then return nil end
        if event.calendarType == "HOLIDAY" then
            for _, texture in ipairs(icons) do
                if event.iconTexture == texture then
                    -- CalendarDayEvent exposes the full interval. A holiday
                    -- shown on today's calendar can still be closed this hour.
                    local now, first, last = CalendarStamp(today), CalendarStamp(event.startTime), CalendarStamp(event.endTime)
                    if not now or not first or not last then return nil end
                    if now >= first and now < last then return true end
                end
            end
        end
    end
    return false
end
checkers.flightDiscovery = function(points)
    if type(points) ~= "table" or not (C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return nil end
    local playerFaction = Read(UnitFactionGroup, "player")
    for _, point in ipairs(points) do
        local nodes = Read(C_TaxiMap.GetTaxiNodesForMap, point.mapID)
        if type(nodes) ~= "table" then return nil end
        local found = false
        for _, node in ipairs(nodes) do
            local position = node.position
            local faction = node.faction == 0 or (node.faction == 1 and playerFaction == "Horde")
                or (node.faction == 2 and playerFaction == "Alliance")
            local matches = point.taxiNodeID and node.nodeID == point.taxiNodeID
            if not point.taxiNodeID and position and Number(position.x) and Number(position.y)
                and Number(point.x) and Number(point.y) then
                matches = math.abs(position.x-point.x) <= 0.001 and math.abs(position.y-point.y) <= 0.001
            end
            if node.isUndiscovered == false and faction and matches then
                found = true
                break
            end
        end
        if not found then return false end
    end
    return #points > 0
end
checkers.quest = Quest
checkers.questNotCompleted = function(id)
    local complete = Quest(id)
    if complete ~= nil then return not complete end
end
checkers.anyQuest = function(ids)
    if type(ids) ~= "table" then return nil end
    local unknown = false
    for _, id in ipairs(ids) do
        local result = Quest(id)
        if result == true then return true end
        if result == nil then unknown = true end
    end
    if not unknown then return false end
end
checkers.minLevel = function(level)
    local actual = Read(UnitLevel, "player")
    if Number(actual) and actual > 0 and Number(level) then return actual >= level end
end
checkers.maxLevel = function(level)
    local actual = Read(UnitLevel, "player")
    if Number(actual) and actual > 0 and Number(level) then return actual <= level end
end
checkers.faction = function(faction)
    local actual = Read(UnitFactionGroup, "player")
    if type(actual) == "string" then return actual == faction end
end
checkers.class = function(class)
    if not UnitClass then return nil end
    local ok, _, actual = pcall(UnitClass, "player")
    if ok and Known(actual) and type(actual) == "string" then return actual == class end
end
checkers.covenant = function(id)
    local actual = Read(C_Covenants and C_Covenants.GetActiveCovenantID)
    if Number(actual) then return actual == id end
end
checkers.reputation = function(required)
    if type(required) ~= "table" then return nil end
    local info = Read(C_Reputation and C_Reputation.GetFactionDataByID, required.factionID)
    if type(info) == "table" and Number(info.reaction) and Number(required.standing) then
        return info.reaction >= required.standing
    end
end
checkers.mapArtID = function(required, phases, ignorePhase)
    if ignorePhase then return true end
    if type(required) ~= "table" then return nil end
    local mapID, artID = required.mapID or required[1], required.artID or required[2]
    local current = phases and phases[mapID]
    if current == nil then current = TR:GetMapArtID(mapID) end
    if Number(current) and Number(artID) then return current == artID end
end
local MAX_MAP_DEPTH = 16
-- A teleport whose item works only inside an area: the client refuses it
-- elsewhere ("You must be in <area>"). The start map, or one of the maps it
-- lies within, has to be listed. `origin` is the map a route search starts
-- from, so a leg planned from somewhere else (multi-route) is checked against
-- its own start; outside a search the player's current map is the start.
checkers.usableOnMaps = function(maps, _, _, origin)
    if type(maps) ~= "table" then return nil end
    local mapID = origin
    if not Number(mapID) then mapID = Read(C_Map and C_Map.GetBestMapForUnit, "player") end
    if not Number(mapID) then return nil end
    for _ = 1, MAX_MAP_DEPTH do
        for _, allowed in ipairs(maps) do
            if allowed == mapID then return true end
        end
        local info = Read(C_Map and C_Map.GetMapInfo, mapID)
        local parent = type(info) == "table" and info.parentMapID
        if not Number(parent) or parent <= 0 or parent == mapID then return false end
        mapID = parent
    end
    return false
end
checkers.anyOf = function(requirements, phases, ignorePhase, origin)
    if type(requirements) ~= "table" then return nil end
    local unknown = false
    for kind, value in pairs(requirements) do
        local result
        if type(kind) == "number" then
            result = TR:Check(value, phases, ignorePhase, origin)
        elseif checkers[kind] then
            result = checkers[kind](value, phases, ignorePhase, origin)
        end
        if result == true then return true end
        if result == nil then unknown = true end
    end
    if not unknown then return false end
end

--- true=available, false=known locked, nil=unknown. ignorePhase is only for
-- graph construction: phase conditions still apply during stateful search.
-- origin is the map the route search starts from (nil: the player's map).
function TR:Check(requirements, phases, ignorePhase, origin)
    if requirements == nil then return true end
    if type(requirements) ~= "table" then return nil end
    local unknown = false
    for kind, value in pairs(requirements) do
        local checker = checkers[kind]
        local ok, result = false, nil
        if checker then ok, result = pcall(checker, value, phases, ignorePhase, origin) end
        if ok and result == false then return false end
        if not ok or result == nil then unknown = true end
    end
    if not unknown then return true end
end

--- Maps which exist in only one documented phase (including alternate UiMapIDs)
-- inherit that requirement even for generic dungeon/player/destination nodes.
function TR:GetNodePhase(mapID)
    if not mapID then return nil end
    local data, groups = QR.TravelTransitions, QR.TravelPhaseGroups
    if self.nodePhaseData ~= data or self.nodePhaseGroups ~= groups then
        self.nodePhaseData, self.nodePhaseGroups, self.nodePhases = data, groups, {}
        local function add(id, control, art)
            local prior = self.nodePhases[id]
            if prior == false then return end
            if prior and (prior.mapID ~= control or prior.artID ~= art) then
                self.nodePhases[id] = false -- This UiMapID can represent both phases.
            else
                self.nodePhases[id] = { mapID = control, artID = art }
            end
        end
        for control, phases in pairs(groups or {}) do
            for _, phase in ipairs(phases) do add(phase.mapID, control, phase.artID) end
        end
        for _, node in pairs(data and data.nodes or {}) do
            if node.mapArtID then add(node.mapID, node.phaseCheckMapID or node.mapID, node.mapArtID) end
        end
    end
    return self.nodePhases[mapID] or nil
end

function TR:CanTraverseZoneMaps(fromMapID, toMapID)
    local from, to = self:GetNodePhase(fromMapID), self:GetNodePhase(toMapID)
    return not (from and to and from.mapID == to.mapID and from.artID ~= to.artID)
end

--- The phase maps the fixed part of a graph refers to: every node except the
-- transient ones (QR.Graph.IsTransientNode) and every edge that neither starts
-- nor ends at one. Kept on the graph and computed again when its fixed part
-- changed (graph.staticVersion).
--
-- Edges that end at a transient node are left out without being read. Their
-- writers (ConnectNearbyNodes, ConnectViaContinentRouting) attach walk and
-- travel data only, which carries no requirements and no phaseMapID.
--
-- `pause`, when given, is called after every node of both passes with a running
-- count; it may yield, which is safe only while nobody else can change the
-- graph (BuildGraph's own, unpublished one). When it returns false the
-- collection is abandoned: nothing is kept and nil is returned.
-- @return table|nil set of mapIDs
function TR:StaticPhaseMaps(graph, pause)
    -- GetNodePhase replaces its table when the travel data changed; ask it
    -- first, so the comparison below sees the current one.
    self:GetNodePhase(0)
    local version = graph.staticVersion or 0
    local cached = graph.phaseMapCache
    if cached and cached.version == version and cached.nodePhases == self.nodePhases then
        return cached.maps
    end
    local maps = {}
    local function collect(requirements)
        if type(requirements) ~= "table" then return end
        if type(requirements.mapArtID) == "table" then
            local mapID = requirements.mapArtID.mapID or requirements.mapArtID[1]
            if Number(mapID) then maps[mapID] = true end
        end
        if type(requirements.anyOf) == "table" then
            for kind, value in pairs(requirements.anyOf) do
                collect(type(kind) == "number" and value or { [kind] = value })
            end
        end
    end
    local transient = QR.Graph.IsTransientNode
    local visited = 0
    for _, node in pairs(graph.nodes) do
        visited = visited + 1
        if pause and not pause(visited) then return nil end
        if not transient(node) then
            local implicit = self:GetNodePhase(node.mapID)
            if implicit then maps[implicit.mapID] = true end
            if node.mapArtID then maps[node.phaseCheckMapID or node.mapID] = true end
            collect(node.requirements)
        end
    end
    for from, outgoing in pairs(graph.edges) do
        visited = visited + 1
        if pause and not pause(visited) then return nil end
        if not transient(graph.nodes[from]) then
            for to, selected in pairs(outgoing) do
                if not transient(graph.nodes[to]) then
                    for _, edge in ipairs(selected.alternatives or { selected }) do
                        collect(edge.data and edge.data.requirements)
                        if edge.data and edge.data.phaseMapID then maps[edge.data.phaseMapID] = true end
                    end
                end
            end
        end
    end
    -- GetNodePhase rebuilds its table when the travel data changes; an entry
    -- computed against the old one is stale.
    graph.phaseMapCache = { version = version, maps = maps, nodePhases = self.nodePhases }
    return maps
end

function TR:FindPath(graph, start, goal)
    local startNode = graph.nodes[start]
    local origin = startNode and startNode.mapID
    -- First find the unrestricted lower bound. If that exact route satisfies
    -- every requirement, it is already optimal; disconnected destinations need
    -- no phase-state expansion at all.
    local staticChecks = {}
    local function staticAllowed(requirements)
        if requirements == nil then return true end
        if staticChecks[requirements] == nil then
            staticChecks[requirements] = self:Check(requirements, nil, true, origin) == true
        end
        return staticChecks[requirements]
    end
    -- A step the player reported as unusable is refused for this journey. It is
    -- a rejection of one connection, not a record of what the character has
    -- unlocked, and it lives only as long as the session.
    local excluded = QR.PathCalculator and QR.PathCalculator.IsEdgeExcluded
    -- Toggled for the probes on the failure paths below.
    local ignoreRefusals = false
    local function rejected(from, to)
        if ignoreRefusals then return false end
        return excluded and QR.PathCalculator:IsEdgeExcluded(from, to) or false
    end

    -- Asked only on a failure path, and only when a refusal exists at all: would
    -- this search succeed if the player took their refusals back? Anything less
    -- blames a refusal for a route that a missing unlock closed.
    local function anyRefusal()
        return excluded and QR.PathCalculator.HasExcludedEdges
            and QR.PathCalculator:HasExcludedEdges() or false
    end
    local function probe(run)
        if not anyRefusal() then return nil end
        ignoreRefusals = true
        local a, b, c = run()
        ignoreRefusals = false
        return a, b, c
    end
    local function withoutPhase(from, to, edge)
        if rejected(from, to) then return false end
        return staticAllowed(graph.nodes[from].requirements) and staticAllowed(graph.nodes[to].requirements)
            and staticAllowed(edge.data and edge.data.requirements)
    end
    local optimisticPath, optimisticCost, optimisticEdges, optimisticReason =
        graph:FindShortestPath(start, goal, withoutPhase)
    if not optimisticPath then
        -- The filtered search found nothing. Whether that is "no connection" or
        -- "locked" is the difference between a coverage gap and a prerequisite,
        -- so the unrestricted graph is asked once, on the failure path only.
        local rawPath, _, rawEdges = graph:FindShortestPath(start, goal)
        if not rawPath then return nil, nil, nil, optimisticReason or "disconnected" end
        -- A refused hop on this path is the reason only if lifting the refusals
        -- would produce a route at all. Blaming the first refused hop told a
        -- player who lacks an unlock to take back a refusal that changes
        -- nothing -- the same defect as in the phase-aware branch below.
        for index, edge in ipairs(rawEdges) do
            local from, to = rawPath[index], rawPath[index + 1]
            if rejected(from, to) and probe(function()
                    return graph:FindShortestPath(start, goal, withoutPhase)
                end) then
                return nil, nil, nil, "step_rejected", { from = from, to = to }
            end
            if not rejected(from, to) and not withoutPhase(from, to, edge) then
                return nil, nil, nil, "blocked", {
                    from = from,
                    to = to,
                    requirements = (edge.data and edge.data.requirements)
                        or graph.nodes[to].requirements or graph.nodes[from].requirements,
                }
            end
        end
        return nil, nil, nil, "blocked"
    end
    local phaseMaps = {}
    local function collect(requirements)
        if type(requirements) ~= "table" then return end
        if type(requirements.mapArtID) == "table" then
            local mapID = requirements.mapArtID.mapID or requirements.mapArtID[1]
            if Number(mapID) then phaseMaps[mapID] = true end
        end
        if type(requirements.anyOf) == "table" then
            for kind, value in pairs(requirements.anyOf) do
                collect(type(kind) == "number" and value or { [kind] = value })
            end
        end
    end
    local function collectNode(node)
        local implicit = self:GetNodePhase(node.mapID)
        if implicit then phaseMaps[implicit.mapID] = true end
        if node.mapArtID then phaseMaps[node.phaseCheckMapID or node.mapID] = true end
        collect(node.requirements)
    end
    local function collectEdge(edge)
        collect(edge.data and edge.data.requirements)
        if edge.data and edge.data.phaseMapID then phaseMaps[edge.data.phaseMapID] = true end
    end
    -- Most queries already have a valid lower-bound route. Inspect only its
    -- phase dependencies before considering the rest of the transport graph.
    for _, name in ipairs(optimisticPath) do collectNode(graph.nodes[name]) end
    for _, edge in ipairs(optimisticEdges) do collectEdge(edge) end
    local keys, initial = {}, {}
    local function initializePhases()
        for mapID in pairs(phaseMaps) do
            if initial[mapID] == nil then
                keys[#keys + 1] = mapID
                initial[mapID] = self:GetMapArtID(mapID) or false
            end
        end
        table_sort(keys)
    end
    initializePhases()
    local policy = { initialState = initial }
    function policy:Signature(state)
        local parts = {}
        for _, mapID in ipairs(keys) do parts[#parts + 1] = tostring(state[mapID]) end
        return table_concat(parts, ",")
    end
    -- Requirements/API answers are stable for one synchronous search. Reuse
    -- their result per phase state to avoid repeated quest calls on dense maps.
    local checks = {}
    local function check(requirements, state)
        if requirements == nil then return true end
        local byState = checks[state]
        if not byState then byState = {}; checks[state] = byState end
        if byState[requirements] == nil then byState[requirements] = TR:Check(requirements, state, nil, origin) == true end
        return byState[requirements]
    end
    local function allowed(node, state)
        if not check(node.requirements, state) then return false end
        local implicit = TR:GetNodePhase(node.mapID)
        if implicit and state[implicit.mapID] ~= implicit.artID then return false end
        if node.mapArtID then
            return state[node.phaseCheckMapID or node.mapID] == node.mapArtID
        end
        return true
    end
    function policy:Advance(from, to, edge, state)
        if rejected(from, to) then return nil end
        if not allowed(graph.nodes[from], state) then return nil end
        local data = edge.data or {}
        if not check(data.requirements, state) then return nil end
        local nextState = state
        if edge.edgeType == "phaseswitch" then
            local target = graph.nodes[to]
            local mapID = data.phaseMapID or target.phaseCheckMapID or target.mapID
            local artID = data.phaseArtID or target.mapArtID
            if not Number(mapID) or not Number(artID) then return nil end
            nextState = {}
            for key, value in pairs(state) do nextState[key] = value end
            nextState[mapID] = artID
        end
        if allowed(graph.nodes[to], nextState) then return nextState end
    end
    local optimisticState = allowed(graph.nodes[start], initial) and initial or nil
    -- The starting node itself is refused, so no route from here can be walked.
    if not optimisticState then return nil, nil, nil, "blocked_start" end
    -- Where the unrestricted route is refused, the first refused hop is the
    -- concrete unmet requirement and is reported with the failure.
    local blocked
    for index, edge in ipairs(optimisticEdges) do
        local advanced = policy:Advance(optimisticPath[index], optimisticPath[index+1], edge, optimisticState)
        if not advanced then
            blocked = {
                from = optimisticPath[index],
                to = optimisticPath[index + 1],
                requirements = edge.data and edge.data.requirements
                    or graph.nodes[optimisticPath[index + 1]].requirements,
            }
            optimisticState = nil
            break
        end
        optimisticState = advanced
    end
    if optimisticState then return optimisticPath, optimisticCost, optimisticEdges end

    -- A rejected lower bound can require a detour through unrelated phase
    -- controls. Discover all alternatives before the existing stateful search,
    -- extending the original live state rather than the failed route's state.
    --
    -- The fixed part of the graph is collected once per graph and kept
    -- (StaticPhaseMaps); only the transient nodes -- the player and a search's
    -- destination -- and the edges leaving them are read here. Collecting all
    -- of it on every search was the larger half of the longest slices.
    for mapID in pairs(self:StaticPhaseMaps(graph)) do phaseMaps[mapID] = true end
    for name, node in pairs(graph.nodes) do
        if QR.Graph.IsTransientNode(node) then
            collectNode(node)
            for _, selected in pairs(graph.edges[name] or {}) do
                for _, edge in ipairs(selected.alternatives or { selected }) do collectEdge(edge) end
            end
        end
    end
    initializePhases()
    checks = {} -- Initial state gained keys; discard checks made against its earlier shape.
    local path, cost, edges, reason = graph:FindShortestPathWithState(start, goal, policy)
    if path then return path, cost, edges end
    -- The phase-aware search has no notion of a refusal, so it reports
    -- "blocked". Telling the player an unlock is missing for a step they
    -- refused themselves is the wrong sentence.
    --
    -- Which refusal, though, has to be one that lies on a route to the goal.
    -- `rejected` fires for every edge the optimistic search relaxes, including
    -- dead ends, so remembering the first one blamed a refusal that had nothing
    -- to do with why the destination is unreachable. The unrestricted path is
    -- walked instead, exactly as the earlier failure branch does.
    if reason == "blocked" then
        checks = {}
        local openPath, _, openEdges = probe(function()
            return graph:FindShortestPathWithState(start, goal, policy)
        end)
        if openPath then
            for index in ipairs(openEdges or {}) do
                local from, to = openPath[index], openPath[index + 1]
                if QR.PathCalculator:IsEdgeExcluded(from, to) then
                    return nil, nil, nil, "step_rejected", { from = from, to = to }
                end
            end
            return nil, nil, nil, "step_rejected"
        end
    end
    return nil, nil, nil, reason or "blocked", blocked
end

function TR:Initialize()
    if self.frame then return end
    local frame = CreateFrame("Frame")
    for _, event in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
        pcall(frame.RegisterEvent, frame, event)
    end
    pcall(frame.RegisterEvent, frame, "CALENDAR_UPDATE_EVENT_LIST")
    frame:SetScript("OnEvent", function(_, event)
        if event == "CALENDAR_UPDATE_EVENT_LIST" then
            self.calendarReady = true
            if frame.UnregisterEvent then
                pcall(frame.UnregisterEvent, frame, "CALENDAR_UPDATE_EVENT_LIST")
            end
        end
        -- Access requirements are evaluated live at search time; objective and
        -- calendar updates do not rebuild the entire retained transport graph.
        if (event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD") and QR.PathCalculator then
            QR.PathCalculator.graphDirty = true
            QR.PathCalculator.dirtyReason = event == "ZONE_CHANGED_NEW_AREA" and "zone" or "entering-world"
        end
    end)
    self.frame = frame
    -- Requests calendar data; does not open Blizzard's calendar UI.
    Read(C_Calendar and C_Calendar.OpenCalendar)
end
