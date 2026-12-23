-- QuestTeleportButtons.lua
-- Shows teleport buttons next to tracked quests in the objective tracker
local ADDON_NAME, QR = ...

-- Cache frequently-used globals
local pairs, ipairs, type, tostring = pairs, ipairs, type, tostring
local string_format = string.format
local math_huge = math.huge
local math_floor = math.floor
local math_max = math.max
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local GetTime = GetTime
local GetItemIcon = GetItemIcon

-- Constants
local POOL_SIZE = 8
local CACHE_TTL = 30         -- seconds
local UPDATE_THROTTLE = 0.2  -- seconds
local DEBOUNCE_DELAY = 0.3   -- seconds - debounce rapid QUEST_LOG_UPDATE events
local BUTTON_SIZE = 20
local BUTTON_OFFSET_X = -4   -- pixels left of quest header
local MOVEMENT_CHECK_INTERVAL = 1
local PENDING_GRACE = 2     -- retain an inactive icon across a brief data gap

-- Routes for the buttons are background work: nobody waits for them, so they
-- are asked for as background requests (PathCalculator:CalculatePathAsync),
-- which queue behind every route the player asked for, take a small slice per
-- frame and wait out combat. The consumer key is also the tag the travel
-- observations file the timings under.
local ROUTE_CONSUMER = "quest-buttons"

-- At most this many routes in any ROUTE_WINDOW seconds. Without a bound the
-- buttons routed 1,189 times in 46 minutes of the owner's retail session of
-- 2026-11-22, 26 a minute on average and in runs of 8 to 14 when the player
-- moved. A quest whose route would go over the bound keeps the answer it has,
-- where that answer still holds for the quest's destination, and is asked for
-- again when the window has room.
local ROUTE_WINDOW = 60

-- Entries expire up to this many seconds before CACHE_TTL, offset by quest ID,
-- so the entries one refresh filled do not all expire in the same second.
local EXPIRY_SPREAD = 10

-- Inside a dungeon, raid, scenario (delves included), battleground or arena a
-- quest outside cannot be travelled to before the player leaves, and leaving
-- changes the zone, which refreshes the buttons anyway. The buttons are left as
-- they are rather than hidden: a hearthstone button is how a finished dungeon
-- is left.
local PAUSED_INSTANCE_TYPES = { party = true, raid = true, scenario = true, pvp = true, arena = true }

-- What GetCachedTeleportForQuest returns while its route is still being
-- calculated. The answer arrives through its callback.
local PENDING = {}

-------------------------------------------------------------------------------
-- QuestTeleportButtons Module
-------------------------------------------------------------------------------
QR.QuestTeleportButtons = {
    ROUTES_PER_MINUTE = 20,
    pool = {},            -- Pre-created SecureActionButtonTemplate buttons
    activeButtons = {},   -- { [questID] = button }
    questCache = {},      -- { [questID] = { teleportID, sourceType, data, time } }
    initialized = false,
    updateElapsed = 0,
    enabled = true,
}

local QTB = QR.QuestTeleportButtons

--- Is the player in an instance where the buttons pause (PAUSED_INSTANCE_TYPES)?
-- @return boolean paused
-- @return string|nil the instance type the client reported, when in one
local function IsInPausedInstance()
    local check = _G.IsInInstance
    if type(check) ~= "function" then return false end
    local ok, inInstance, instanceType = pcall(check)
    if not ok or inInstance ~= true then return false end
    if issecretvalue and issecretvalue(instanceType) then return false end
    return PAUSED_INSTANCE_TYPES[instanceType] == true, type(instanceType) == "string" and instanceType or nil
end

--- Count one occurrence for the diagnostic trace's performance window.
local function PerfCount(key)
    local D = QR.Diagnostics
    if D and D.PerfCount then D:PerfCount(key) end
end

--- Drop the cooldown answers remembered for one refresh batch.
-- Called from every path that leaves a batch, including the ones that abandon
-- it half way: a batch left open would keep answering later callers -- the
-- panels, the filters, the readiness check -- from memory, and cooldowns are
-- live state.
local function EndCooldownBatch(generation)
    -- A refresh that has been superseded still gets one more frame, and it must
    -- not close the batch its successor just opened. Callers inside a refresh
    -- pass their generation; callers that mean "close whatever is open" -- the
    -- readiness check, CancelRefresh -- pass nothing.
    if generation and generation ~= QTB._refreshGeneration then return end
    if QR.CooldownTracker and QR.CooldownTracker.EndBatch then
        QR.CooldownTracker:EndBatch()
    end
end

-- The one event after which a cached route may be wrong in a way no field of
-- the cache key can show: a teleport coming off cooldown can beat the one a
-- cached entry chose, and the read path only re-checks the cooldown of the
-- teleport already cached. SPELL_UPDATE_COOLDOWN reaches this table only once
-- UpdateCooldownState has confirmed a readiness really moved.
--
-- Every other event this module listens to is deliberately absent.
--
-- SUPER_TRACKING_CHANGED changes which quest carries the arrow, not what any
-- quest's route is: WaypointIntegration:GetQuestWaypoint takes an explicit
-- questID and never consults C_SuperTrack. Measured with 25 tracked quests, a
-- firing re-computed all 25 routes and none of the 25 values differed, at 62 ms
-- for a character with a full teleport collection. It fires on every quest
-- turn-in and accept, whenever an objective auto-advances the arrow, on any
-- click in the tracker or on the map, and whenever another addon calls
-- C_SuperTrack.SetSuperTrackedQuestID. WaypointIntegration says the same of its
-- own cache one file over: "per-questID entries are already keyed correctly".
--
-- QUEST_WATCH_LIST_CHANGED does change the watched set, but only for the quest
-- added or removed. Every refresh ends in PruneQuestCache(watched), which drops
-- exactly the entries no longer watched, and a newly watched quest has no entry
-- to be stale. Wiping the other 24 measured 50 ms and changed nothing.
--
-- SPELLS_CHANGED and BAG_UPDATE_DELAYED: a teleport appearing or disappearing
-- reaches the graph through PlayerInventory's rescan, which builds a new graph,
-- and every cached entry records the graph it was computed against -- so those
-- invalidate themselves.
local INVALIDATING_EVENTS = {
    SPELL_UPDATE_COOLDOWN = true,
    BAG_UPDATE_COOLDOWN = true,
}

-- A small stable bucket avoids sub-pixel movement invalidating all quest
-- routes, while approaching an objective can replace a teleport with walking.
--
-- The divisor decides how far the player walks before every tracked quest is
-- routed again, and each of those is a Dijkstra run over the whole graph. At
-- 1000 a bucket was a few yards across, so ordinary walking recomputed
-- everything several times a second -- both here and through the movement
-- probe in OnMovementUpdate, which compares the same bucket.
--
-- Of the two decisions the bucket exists for, the zone change is carried by the
-- mapID in the key on its own. The other -- the objective is now close enough
-- to walk to -- is not answered by any divisor: CACHE_TTL already expires every
-- entry within 30 seconds regardless of where the player stands, so that is
-- what bounds how stale this choice can get, and it did so at 1000 too.
-- The longest a teleport can be unavailable without it being worth replanning.
-- The global cooldown is 1.5 seconds and every item and toy teleport shares it.
local GLOBAL_COOLDOWN = 1.5

local POSITION_BUCKETS = 20

-- How far the player may move before a computed route is asked for again, as a
-- fraction of the map. The same span as one position bucket, without the edges.
local POSITION_TOLERANCE = 1 / POSITION_BUCKETS

--- Where a quest points, at the same resolution as the player's own position.
-- Keyed on the map alone this missed an objective advancing to another part of
-- the same zone -- a destination is wired into the graph by its coordinates, so
-- two points in one zone attach to different nearby nodes and can pick a
-- different first teleport. Keyed on exact coordinates it would recompute
-- constantly instead: C_QuestLog.GetNextWaypoint walks a multi-step quest along
-- its path, so the coordinates drift while the destination does not. The same
-- grid that decides the player has moved decides the objective has.
local function DestinationBucket(waypoint)
    if not waypoint or not waypoint.mapID then return nil end
    local x, y = waypoint.x, waypoint.y
    if type(x) ~= "number" or type(y) ~= "number" then return waypoint.mapID .. ":?" end
    return string_format("%d:%d:%d", waypoint.mapID,
        math_floor(x * POSITION_BUCKETS), math_floor(y * POSITION_BUCKETS))
end

--- Where the player is, unrounded, or nil when the client cannot say.
-- The bucket below answers "should we look again"; this answers "is the answer
-- we have still the answer", and those want different shapes -- see
-- PositionStillValid.
local function GetPlayerPosition()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local ok, mapID, x, y = pcall(function()
        local map = C_Map.GetBestMapForUnit("player")
        if type(map) ~= "number" or (issecretvalue and issecretvalue(map))
            or map ~= map or map <= 0 or map >= math_huge or map % 1 ~= 0 then return end
        local position = C_Map.GetPlayerMapPosition(map, "player")
        if not position then return end
        local px, py = position.x, position.y
        if position.GetXY then px, py = position:GetXY() end
        if (issecretvalue and (issecretvalue(px) or issecretvalue(py)))
            or type(px) ~= "number" or type(py) ~= "number"
            or px ~= px or py ~= py or px < 0 or px > 1 or py < 0 or py > 1 then return end
        return map, px, py
    end)
    if not ok or not mapID then return nil end
    return mapID, x, y
end

--- Is a route computed at (mapID, x, y) still the route for where we are now?
-- Distance, not a grid cell. A grid has edges, and a player who walks along one
-- -- circling an objective, strafing in a fight -- crosses it over and over: a
-- measured 80 route calculations for ten steps of 0.0002 across one boundary,
-- against none for the same movement a little to either side. Distance from the
-- position the answer was computed at has no edges to flap across.
local function PositionStillValid(cached, mapID, x, y)
    if not cached or not mapID or cached.mapID ~= mapID then return false end
    if type(cached.x) ~= "number" or type(cached.y) ~= "number" then return false end
    local dx, dy = x - cached.x, y - cached.y
    return (dx * dx + dy * dy) <= POSITION_TOLERANCE * POSITION_TOLERANCE
end

local function GetPositionBucket()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local ok, bucket = pcall(function()
        local mapID = C_Map.GetBestMapForUnit("player")
        if type(mapID) ~= "number" or (issecretvalue and issecretvalue(mapID))
            or mapID ~= mapID or mapID <= 0 or mapID >= math_huge or mapID % 1 ~= 0 then return end
        local position = C_Map.GetPlayerMapPosition(mapID, "player")
        if not position then return end
        local x, y = position.x, position.y
        if position.GetXY then x, y = position:GetXY() end
        if (issecretvalue and (issecretvalue(x) or issecretvalue(y))) or type(x) ~= "number" or type(y) ~= "number"
            or x ~= x or y ~= y or x < 0 or x > 1 or y < 0 or y > 1 then return end
        return string_format("%d:%d:%d", mapID,
            math_floor(x * POSITION_BUCKETS), math_floor(y * POSITION_BUCKETS))
    end)
    return ok and bucket or nil
end

-------------------------------------------------------------------------------
-- Route-based Teleport Selection
-------------------------------------------------------------------------------

--- Offer only an immediately usable first step of the computed quest route.
-- A teleport on the same continent is not necessarily faster than walking,
-- and a teleport later in the route must not skip its preceding travel.
--- Where this quest currently points. Resolved through WaypointIntegration's
-- coordinate cache. A quest event makes that cache cold; map-wide fallback
-- answers are then shared across the current refresh's queued quests.
local function ResolveQuestWaypoint(questID, scanBatch)
    if not QR.WaypointIntegration then return nil end
    local button = QTB.activeButtons[questID]
    local retry = button and button._pendingSince ~= nil
    return QR.WaypointIntegration:GetQuestWaypoint(questID, retry, scanBatch)
end

local function CanRoute(waypoint)
    return waypoint and QR.WaypointIntegration and QR.PathCalculator and QR.PlayerInventory and true or false
end

--- The first step of a computed route, as the button's teleport.
-- @return teleportID, entry, incomplete, direct
local function TeleportFromRoute(route)
    if not route then return nil, nil, true end
    local step = route and route.steps and route.steps[1]
    if not step or step.type ~= "teleport" or not step.teleportID then
        return nil, nil, nil, true
    end
    local teleports = QR.PlayerInventory:GetAllTeleports()
    local entry = teleports and teleports[step.teleportID]
    local cooldown = QR.CooldownTracker and QR.CooldownTracker:GetCooldown(step.teleportID, step.sourceType)
    if not entry or not entry.data or not cooldown or not cooldown.ready then
        return nil, nil
    end
    return step.teleportID, { sourceType = entry.sourceType, data = step.teleportData or entry.data }
end

-------------------------------------------------------------------------------
-- Cache Management
-------------------------------------------------------------------------------

local function Pack(...)
    return { n = select("#", ...), ... }
end

--- Seconds this quest's entries expire before CACHE_TTL.
local function ExpirySpread(questID)
    if type(questID) ~= "number" then return 0 end
    return questID % (EXPIRY_SPREAD + 1)
end

local function EntryExpired(cached, now)
    if type(cached.time) ~= "number" then return true end
    return now - cached.time >= CACHE_TTL - (cached.spread or 0)
end

-- When the routes of the last ROUTE_WINDOW seconds started, oldest first.
local routeStarts = {}

--- Take one of the window's slots, or say there is none.
-- @return boolean
local function TakeRouteSlot(now)
    local kept = {}
    for _, started in ipairs(routeStarts) do
        if now - started < ROUTE_WINDOW then kept[#kept + 1] = started end
    end
    routeStarts = kept
    if #routeStarts >= (QTB.ROUTES_PER_MINUTE or 20) then
        -- Look again when the oldest slot frees.
        local retryAt = routeStarts[1] + ROUTE_WINDOW
        if not QTB._pendingRefreshAt or retryAt < QTB._pendingRefreshAt then QTB._pendingRefreshAt = retryAt end
        return false
    end
    routeStarts[#routeStarts + 1] = now
    return true
end

--- Forget the window's slots (tests, and a disabled feature).
function QTB:ResetRouteBudget()
    routeStarts = {}
end

--- How many slots of the window are taken.
function QTB:GetRouteBudgetUsed()
    return #routeStarts
end

--- Get or compute the best teleport for a quest, with caching
-- @param questID number
-- @return number|nil teleportID
-- @return string|nil sourceType
-- @return table|nil data from TeleportItemsData
local function GetCachedTeleportForQuest(questID, scanBatch, onLate)
    local now = GetTime()
    local mapID, px, py = GetPlayerPosition()
    if not mapID then QTB.questCache[questID] = nil; return nil, nil, nil, true end
    local cached = QTB.questCache[questID]
    local calculator = QR.PathCalculator

    -- Where the quest points is part of the key. Completing an objective can
    -- advance a quest to one on another continent without the player moving a
    -- step, and every other field of this key would still match -- the cached
    -- entry would go on offering a teleport to where the quest used to be.
    --
    -- The map, not the coordinates: GetNextWaypoint walks a multi-step quest
    -- along its path, so x and y drift while the destination stays put, and
    -- comparing them would recompute a route that cannot have changed. Which
    -- zone the player is being sent to is what decides the first step.
    local waypoint = ResolveQuestWaypoint(questID, scanBatch)
    local destination = DestinationBucket(waypoint)

    -- A destination the client cannot state right now is not a quest that
    -- points nowhere, and the two arrive here as the same nil. Comparing them
    -- evicted a good entry over a gap the rest of the module is built to ride
    -- out: the miss recomputed with no waypoint, came back incomplete, deleted
    -- the entry and cleared the button, leaving an icon on screen that does
    -- nothing until PENDING_GRACE hides it. Before the destination joined this
    -- key a hit never consulted the waypoint layer at all.
    --
    -- What this stops detecting: a quest that genuinely loses its waypoint for
    -- good keeps its cached teleport until the TTL, the player moves, or the
    -- graph changes -- at most CACHE_TTL, and what happened before #69.
    local destinationKnown = destination ~= nil

    if cached and not (QTB.flightChoices and QTB.flightChoices[questID])
        and PositionStillValid(cached.position, mapID, px, py)
        and cached.graph == (calculator and calculator.graph)
        and (not destinationKnown or cached.destination == destination)
        and not (calculator and calculator.graphDirty) and not EntryExpired(cached, now) then
        local cooldown = cached.teleportID and QR.CooldownTracker
            and QR.CooldownTracker:GetCooldown(cached.teleportID, cached.sourceType)
        if not cached.teleportID or (cooldown and cooldown.ready) then
            return cached.teleportID, cached.sourceType, cached.data, nil, cached.direct
        end
    end

    if not CanRoute(waypoint) then
        QTB.questCache[questID] = nil
        return nil, nil, nil, true
    end

    -- A route for this quest and destination may still be running for a
    -- refresh that an event replaced. Wait for it instead of starting over:
    -- the events arrive about once a second while the player moves, and a
    -- search in 2 ms slices can take longer than that.
    QTB.inflight = QTB.inflight or {}
    local running = QTB.inflight[questID]
    if running and running.destination == destination and running.epoch == QTB._cacheEpoch then
        running.onLate = onLate
        PerfCount("qtb-joined")
        return PENDING
    end

    -- Over the bound: keep the answer we have, where it is still an answer for
    -- this destination on this graph and its teleport is still ready. Moving
    -- or waiting changes only how fast the route is, never where it goes.
    if not TakeRouteSlot(now) then
        PerfCount("qtb-deferred")
        local cooldown = cached and cached.teleportID and QR.CooldownTracker
            and QR.CooldownTracker:GetCooldown(cached.teleportID, cached.sourceType)
        if cached and not (QTB.flightChoices and QTB.flightChoices[questID])
            and cached.graph == (calculator and calculator.graph)
            and not (calculator and calculator.graphDirty)
            and (not destinationKnown or cached.destination == destination)
            and (not cached.teleportID or (cooldown and cooldown.ready)) then
            PerfCount("qtb-kept")
            return cached.teleportID, cached.sourceType, cached.data, nil, cached.direct
        end
        -- A button already on screen may stay only for the destination it was
        -- made for; a quest that moved on must lose its old teleport.
        local sameDestination = not destinationKnown
            or (QTB.lastDestinations and QTB.lastDestinations[questID] == destination)
        return nil, nil, nil, true, nil, sameDestination
    end

    PerfCount("qtb-route")
    local epoch = QTB._cacheEpoch
    local function Store(route)
        -- An invalidation since the request (a cooldown that moved, the
        -- feature switched off) cancels this result. Never refill the cache
        -- with a route from before it. A refresh merely replaced by an event
        -- does not: the entry's key is checked again on every read.
        if epoch ~= QTB._cacheEpoch then return nil, nil, nil, true end
        local teleportID, entry, incomplete, direct = TeleportFromRoute(route)
        if incomplete then
            -- An API/route gap is not a confirmed walking result. In
            -- particular, do not suppress a pending button's short retry with
            -- a 30s negative.
            QTB.questCache[questID] = nil
            return nil, nil, nil, true
        end
        local graph = QR.PathCalculator and QR.PathCalculator.graph
        QTB.lastDestinations = QTB.lastDestinations or {}
        QTB.lastDestinations[questID] = destination
        if teleportID and entry then
            QTB.questCache[questID] = {
                teleportID = teleportID,
                sourceType = entry.sourceType,
                data = entry.data,
                time = now,
                spread = ExpirySpread(questID),
                position = { mapID = mapID, x = px, y = py },
                destination = destination,
                graph = graph,
            }
            return teleportID, entry.sourceType, entry.data
        end
        QTB.questCache[questID] = { time = now, spread = ExpirySpread(questID),
            position = { mapID = mapID, x = px, y = py },
            destination = destination, graph = graph, direct = direct }
        return nil, nil, nil, nil, direct
    end

    local PC = QR.PathCalculator
    if not PC.CalculatePathAsync then
        local ok, route = pcall(PC.CalculatePath, PC, waypoint.mapID, waypoint.x, waypoint.y, waypoint.title)
        return Store(ok and route or nil)
    end
    -- A request that finishes inside the call (nothing else was running and
    -- the search fitted one slice) answers here; a later one through the
    -- onLate of whichever refresh waits for it last.
    local request = { destination = destination, epoch = epoch, onLate = onLate }
    local delivered, waiting
    local function Forget()
        if QTB.inflight and QTB.inflight[questID] == request then QTB.inflight[questID] = nil end
    end
    PC:CalculatePathAsync(waypoint.mapID, waypoint.x, waypoint.y, waypoint.title, function(route)
        Forget()
        local result = Pack(Store(route))
        if not waiting then delivered = result; return end
        if type(request.onLate) == "function" then request.onLate(unpack(result, 1, result.n)) end
    end, {
        consumer = ROUTE_CONSUMER,
        background = true,
        -- Replaced by another quest's route or an invalidation: the refresh
        -- waiting for it goes on as for any route that could not be had.
        onSuperseded = function()
            Forget()
            if waiting and type(request.onLate) == "function" then request.onLate(nil, nil, nil, true) end
        end,
    })
    if delivered then return unpack(delivered, 1, delivered.n) end
    waiting = true
    QTB.inflight[questID] = request
    return PENDING
end

--- Start a new cache epoch: routes still running for the old one neither
-- answer nor fill the cache.
function QTB:BumpCacheEpoch()
    self._cacheEpoch = (self._cacheEpoch or 0) + 1
    if self.inflight then wipe(self.inflight) end
    local PC = QR.PathCalculator
    if PC and PC.SupersedeConsumer then PC:SupersedeConsumer(ROUTE_CONSUMER) end
end

--- Invalidate the cache for all quests
function QTB:InvalidateCache()
    self:CancelRefresh()
    self:BumpCacheEpoch()
    wipe(self.questCache)
end

--- Invalidate queued per-frame work without touching protected buttons.
function QTB:CancelRefresh()
    self._refreshGeneration = (self._refreshGeneration or 0) + 1
    self._refreshRunning = false
    EndCooldownBatch()
end

-- TTL must release entries, not just stop reusing them. Lower-priority quests
-- may never be queried again after the eight-button pool fills, and each entry
-- can otherwise retain an entire obsolete travel graph.
local function PruneQuestCache(watched)
    local now = GetTime()
    if watched and QTB.lastDestinations then
        for questID in pairs(QTB.lastDestinations) do
            if not watched[questID] then QTB.lastDestinations[questID] = nil end
        end
    end
    local graph = QR.PathCalculator and QR.PathCalculator.graph
    for questID, cached in pairs(QTB.questCache) do
        if (watched and not watched[questID]) or type(cached.time) ~= "number"
            or EntryExpired(cached, now) or cached.graph ~= graph then
            QTB.questCache[questID] = nil
        end
    end
end

-- SPELL_UPDATE_COOLDOWN also fires for unrelated abilities and global
-- cooldown updates. Replan quests only when a teleport's readiness changes.
local function UpdateCooldownState()
    -- This is the check that decides whether a cooldown moved, so it has to see
    -- the client and not a batch's remembered answers -- CooldownTracker's own
    -- comment says as much. A refresh batch spans a frame per tracked quest, so
    -- one can still be open when SPELL_UPDATE_COOLDOWN arrives; reading its
    -- memo here would report "nothing changed" for the very teleport the player
    -- just used, and the rest of the batch would hand out a button for it.
    --
    -- Suspended rather than ended, because this event arrives on every global
    -- cooldown and almost always finds nothing moved. Ending it stripped a
    -- running refresh of its memo for its remaining frames -- 12 client reads
    -- for a refresh of 12 quests where an undisturbed one takes 3 -- and gave
    -- back the saving on the path that fires most often. The scan below reads
    -- live either way; only what happens afterwards differs.
    local ct = QR.CooldownTracker
    local suspended = ct and ct.SuspendBatch and ct:SuspendBatch()
    if not (ct and ct.SuspendBatch) then EndCooldownBatch() end
    local previous = QTB.cooldownState or {}
    local current, changed = {}, false
    local now, nextExpiry = GetTime(), nil
    local teleports = QR.PlayerInventory and QR.PlayerInventory:GetAllTeleports() or {}
    for id, entry in pairs(teleports) do
        local cooldown = QR.CooldownTracker and QR.CooldownTracker:GetCooldown(id, entry.sourceType)
        -- A teleport that is a global cooldown away from being usable counts as
        -- ready HERE, which is a question about replanning and not about what
        -- the player is shown. Items and toys share the global cooldown, so
        -- pressing any ability at all flips every one of them to unavailable
        -- for about a second and a half; taking that for a readiness change
        -- emptied the quest route cache and re-routed every tracked quest on
        -- every keypress -- measured at 13.8 ms and eight routes per press with
        -- 52 teleports and 25 quests tracked. No route can change over a window
        -- that closes before the player could act on the answer.
        --
        -- CooldownTracker deliberately does not make this inference when it
        -- reports a cooldown, because a short real cooldown is a real cooldown.
        -- That is the reporting question; this is the planning one.
        local remaining = cooldown and cooldown.remaining
        local knownRemaining = not (issecretvalue and issecretvalue(remaining))
            and type(remaining) == "number" and remaining > 0 and remaining < math_huge
        -- A known personal cooldown stays unavailable through its final 1.5s.
        -- Its total duration identifies one first observed in that window;
        -- modern spell answers explicitly exclude GCD in CooldownTracker. Otherwise the
        -- expiry disappears and a standing player keeps a slower alternative.
        local duration = cooldown and cooldown.duration
        local personalDuration = not (issecretvalue and issecretvalue(duration))
            and type(duration) == "number" and duration > GLOBAL_COOLDOWN and duration < math_huge
        local shortCooldown = knownRemaining and remaining <= GLOBAL_COOLDOWN
            and not (cooldown and cooldown.isPersonal) and not personalDuration and previous[id] ~= false
        current[id] = (cooldown and cooldown.ready == true) or shortCooldown or false
        if not current[id] and knownRemaining then
            local deadline = now + remaining
            if not nextExpiry or deadline < nextExpiry then nextExpiry = deadline end
        end
        if current[id] ~= previous[id] then changed = true end
    end
    for id in pairs(previous) do
        if current[id] == nil then changed = true end
    end
    QTB.cooldownState = current
    QTB._nextCooldownExpiry = nextExpiry
    -- A readiness that moved invalidates the cache and re-routes, so the memo
    -- of the batch that was running describes a world that no longer holds:
    -- drop it. Nothing moved means the memo is still the same answer it was.
    if changed then
        EndCooldownBatch()
    elseif ct and ct.ResumeBatch then
        ct:ResumeBatch(suspended)
    end
    return changed
end

-------------------------------------------------------------------------------
-- Button Pool & Configuration
-------------------------------------------------------------------------------

--- Initialize the module: create button pool and register events
function QTB:Initialize()
    if self.initialized then return end
    self:CancelRefresh()

    if InCombatLockdown() then
        -- Defer initialization until combat ends
        QR:RegisterCombatCallback(nil, function()
            QTB:Initialize()
        end)
        return
    end

    -- Create button pool
    for i = 1, POOL_SIZE do
        local btn = CreateFrame("Button", "QRQuestBtn" .. i, UIParent, "SecureActionButtonTemplate")
        btn:RegisterForClicks("AnyDown", "AnyUp")
        btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
        btn:Hide()
        btn.inUse = false
        btn.questID = nil

        -- Create icon texture
        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        btn.icon = icon

        -- Tooltip handlers (preserve RegisterForClicks("AnyDown", "AnyUp") for ActionButtonUseKeyDown)
        btn:SetScript("OnEnter", function(self)
            if not self.tooltipText then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.tooltipText, 1, 1, 1, 1, true)
            if self.tooltipSubtext then
                GameTooltip:AddLine(self.tooltipSubtext, 0.7, 0.7, 0.7, true)
            end
            GameTooltip:AddLine(QR.L["QUEST_BTN_RIGHT_CLICK_TT"] or "Right-click: Open QuickRoute route", 0.55, 0.80, 0.95, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(self)
            GameTooltip_Hide()
        end)

        self.pool[i] = btn
    end

    -- Native "Route" button inside Quest Details pane (World Map Quest Log)
    self:InstallQuestLogDetailButton()

    -- Create the OnUpdate frame for positioning
    self.updateFrame = CreateFrame("Frame")
    self.updateFrame:SetScript("OnUpdate", function(frame, elapsed)
        QTB:OnUpdate(elapsed)
    end)
    self.updateFrame:Hide() -- Only show when buttons are active

    -- Keep lightweight movement detection separate from secure positioning:
    -- walking may become preferable even when no teleport button is visible.
    self.movementFrame = CreateFrame("Frame")
    self.movementFrame:SetScript("OnUpdate", function(_, elapsed) QTB:OnMovementUpdate(elapsed) end)
    self.movementFrame:Hide()

    -- Register events
    self:RegisterEvents()

    -- Register combat callbacks to hide/show buttons
    QR:RegisterCombatCallback(
        function() -- entering combat: hide update frame (buttons freeze in place)
            QTB:CancelRefresh()
            if QTB.updateFrame then
                QTB.updateFrame:Hide()
            end
            if QTB.movementFrame then QTB.movementFrame:Hide() end
        end,
        function() -- leaving combat: refresh
            QTB:RefreshButtons()
        end
    )

    self.initialized = true
    QR:Debug("QuestTeleportButtons initialized with " .. POOL_SIZE .. " buttons")
end

--- Get a free button from the pool
-- @return Button|nil
local function GetFreeButton()
    for _, btn in ipairs(QTB.pool) do
        if not btn.inUse then
            btn.inUse = true
            return btn
        end
    end
    return nil
end

-- Clear the action without changing the icon or its position. A pending
-- recommendation must never leave the previous teleport/equipment clickable.
local function ClearButtonAction(btn)
    btn:SetAttribute("type", nil)
    btn:SetAttribute("macrotext", nil)
    btn:SetAttribute("spell", nil)
    btn:SetAttribute("toy", nil)
    btn:SetAttribute("item", nil)
    btn:SetAttribute("house-neighborhood-guid", nil)
    btn:SetAttribute("house-guid", nil)
    btn:SetAttribute("house-plot-id", nil)
    btn:SetScript("PreClick", nil)
    btn:SetScript("PostClick", nil)
    btn.qrOnRightClick = nil
    btn.teleportID, btn.sourceType, btn.equipSlot = nil, nil, nil
end

--- Release a button back to the pool
-- @param btn Button
local function ReleaseButton(btn)
    if not btn then return end
    if InCombatLockdown() then return end
    if QR.AreActionsRestricted and QR:AreActionsRestricted() then return end

    btn:Hide()
    btn:ClearAllPoints()
    ClearButtonAction(btn)
    btn._pendingSince = nil
    btn._pendingTeleportID, btn._pendingSourceType = nil, nil
    btn.inUse = false
    btn.questID = nil
    -- The next quest to use this button must be positioned, not assumed to be
    -- where the last one was.
    btn._lastX, btn._lastY, btn._lastScale = nil, nil, nil
    btn.tooltipText = nil
    btn.tooltipSubtext = nil
    if btn.icon then
        btn.icon:SetTexture(nil)
    end
end

--- Is the button's teleport still one the player can use right now?
local function ButtonStillUsable(btn)
    local id, source = btn._pendingTeleportID or btn.teleportID, btn._pendingSourceType or btn.sourceType
    if btn._pendingSince then return false end
    local inventory = QR.PlayerInventory and QR.PlayerInventory:GetAllTeleports()
    local entry = inventory and inventory[id]
    local cooldown = id and QR.CooldownTracker and QR.CooldownTracker:GetCooldown(id, source)
    return entry and entry.data and entry.sourceType == source
        and not (issecretvalue and issecretvalue(entry.isUsable)) and entry.isUsable ~= false
        and cooldown and cooldown.ready and true or false
end

local function KeepPendingButton(btn)
    local id, source = btn._pendingTeleportID or btn.teleportID, btn._pendingSourceType or btn.sourceType
    local inventory = QR.PlayerInventory and QR.PlayerInventory:GetAllTeleports()
    local entry = inventory and inventory[id]
    local cooldown = id and QR.CooldownTracker and QR.CooldownTracker:GetCooldown(id, source)
    if not entry or not entry.data or entry.sourceType ~= source
        or (issecretvalue and issecretvalue(entry.isUsable)) or entry.isUsable == false
        or not cooldown or not cooldown.ready then return false end
    local now = GetTime()
    if not btn._pendingSince then
        btn._pendingSince = now
        btn._pendingTeleportID, btn._pendingSourceType = id, source
        ClearButtonAction(btn)
        btn.tooltipText = QR.L["CALCULATING"]
        btn.tooltipSubtext = nil
    end
    if now - btn._pendingSince >= PENDING_GRACE then return false end
    -- The deadline belongs to the first failed sample and is never extended.
    -- The lightweight movement probe retries even if the player stops moving.
    local retryAt = now + MOVEMENT_CHECK_INTERVAL
    if not QTB._pendingRefreshAt or retryAt < QTB._pendingRefreshAt then QTB._pendingRefreshAt = retryAt end
    return true
end

--- Release all active buttons
function QTB:ReleaseAllButtons()
    self:CancelRefresh()
    self:BumpCacheEpoch()
    wipe(self.questCache)
    if self.lastDestinations then wipe(self.lastDestinations) end
    self._lastRefreshGraph, self._lastRefreshPosition = nil, nil
    self._pendingRefreshAt = nil
    self._nextCooldownExpiry = nil
    if self.flightChoices then wipe(self.flightChoices) end
    if self.movementFrame then self.movementFrame:Hide() end
    if InCombatLockdown() then return end
    if QR.AreActionsRestricted and QR:AreActionsRestricted() then return end

    for questID, btn in pairs(self.activeButtons) do
        ReleaseButton(btn)
    end
    wipe(self.activeButtons)

    if self.updateFrame then
        self.updateFrame:Hide()
    end
end

--- Configure a button for a teleport
-- @param btn Button
-- @param teleportID number
-- @param sourceType string "spell", "toy", "item", "equipped"
-- @param data table TeleportItemsData entry
-- @return boolean success
local function ConfigureButton(btn, teleportID, sourceType, data)
    if InCombatLockdown() then return false end
    if not btn or not teleportID then return false end

    if not QR.SecureButtons or not QR.SecureButtons:ConfigureButton(btn, teleportID, sourceType, data) then
        return false
    end

    -- Set icon
    if btn.icon then
        local iconID
        if sourceType == "spell" then
            iconID = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(teleportID)
                or GetSpellTexture and GetSpellTexture(teleportID)
        else
            iconID = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(teleportID)
                or GetItemIcon and GetItemIcon(teleportID)
        end
        -- A retained quest button may now cast a different teleport whose
        -- texture is not cached yet. Never leave the previous action's icon.
        btn.icon:SetTexture(iconID or 134400)
        if QR.CropIcon then QR.CropIcon(btn.icon) end
    end

    -- Right-click opens full QuickRoute route for this quest (dispatched by SecureButtons PostClick)
    btn.qrOnRightClick = function(selfBtn)
        local qid = selfBtn.questID
        if qid and QR.Catalog and QR.Catalog.RouteToQuest then
            QR.Catalog:RouteToQuest(qid, "target")
        elseif QR.UI and QR.UI.Show then
            QR.UI:Show("quest-button")
        end
    end

    -- Set tooltip
    local name = data and data.name or tostring(teleportID)
    local dest = data and data.destination or ""
    btn.tooltipText = name
    btn.tooltipSubtext = dest ~= "" and dest or nil
    btn.teleportID, btn.sourceType = teleportID, sourceType
    btn._pendingSince = nil
    btn._pendingTeleportID, btn._pendingSourceType = nil, nil

    return true
end

-------------------------------------------------------------------------------
-- Quest Watch List & Button Refresh
-------------------------------------------------------------------------------

local function IsPublicPositiveID(val)
    return not (issecretvalue and issecretvalue(val)) and type(val) == "number" and val == val and val > 0
end

local function IsQuestHandledByStrip(questID)
    if not IsPublicPositiveID(questID) then return false end
    if not (QR.RouteTracker and QR.RouteTracker.isShowing and QR.RouteTracker.result) then
        return false
    end
    if QR.RouteTracker.result.waypointSource ~= "quest" then return false end
    local superID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    if not IsPublicPositiveID(superID) then return false end
    return superID == questID
end

--- Get currently tracked quest IDs respecting QR.db.questButtonMode & strip dedup.
-- @return table Array of quest IDs
local function GetTrackedQuestIDs()
    local mode = QR.db and QR.db.questButtonMode or "supertracked"
    if mode == "off" then return {} end

    local quests = {}
    if mode == "supertracked" then
        local superID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID
            and C_SuperTrack.GetSuperTrackedQuestID()
        if IsPublicPositiveID(superID) and not IsQuestHandledByStrip(superID) then
            quests[1] = superID
        end
        return quests
    end

    if C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex then
        local numWatches = C_QuestLog.GetNumQuestWatches()
        if IsPublicPositiveID(numWatches) then
            for i = 1, numWatches do
                local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
                if IsPublicPositiveID(questID) and not IsQuestHandledByStrip(questID) then
                    quests[#quests + 1] = questID
                end
            end
        end
    end

    return quests
end

--- Refresh all quest teleport buttons
-- Called on quest list changes, after combat, etc.
function QTB:RefreshButtons()
    self:CancelRefresh()
    if not self.initialized then return end
    if InCombatLockdown() then return end
    if QR.AreActionsRestricted and QR:AreActionsRestricted() then return end
    -- After a fight the refresh waits (QR.POST_COMBAT_GRACE): one timer runs
    -- it when the wait is over, whatever asked for it meanwhile. The buttons
    -- on screen follow the tracker again at once.
    local grace = QR.PostCombatGraceLeft and QR:PostCombatGraceLeft() or 0
    if grace > 0 and self.enabled then
        local D = QR.Diagnostics
        if D and D.PerfCount then D:PerfCount("qtb-grace") end
        if self.updateFrame and next(self.activeButtons) then self.updateFrame:Show() end
        if not self._graceTimer and C_Timer and C_Timer.After then
            self._graceTimer = true
            C_Timer.After(grace + 0.1, function()
                QTB._graceTimer = nil
                QTB:RefreshButtons()
            end)
        end
        return
    end
    if not self.enabled then
        self:ReleaseAllButtons()
        return
    end

    -- Combat may have deferred the event that made a faster option ready.
    if UpdateCooldownState() then
        self:BumpCacheEpoch()
        wipe(self.questCache)
    end

    local trackedQuests = GetTrackedQuestIDs()
    local watched = {}
    for _, questID in ipairs(trackedQuests) do watched[questID] = true end
    local flying = false
    if _G.IsFlying then
        local ok, value = pcall(_G.IsFlying)
        flying = ok and not (issecretvalue and issecretvalue(value)) and value == true
    end
    self.flightChoices = self.flightChoices or {}
    for questID in pairs(self.flightChoices) do
        if not flying or not watched[questID] then self.flightChoices[questID] = nil end
    end
    -- Keep surviving buttons in place while the asynchronous route batch runs.
    -- Releasing the entire pool here made every movement refresh visibly blink.
    for questID, btn in pairs(self.activeButtons) do
        if not watched[questID] then
            ReleaseButton(btn)
            self.activeButtons[questID] = nil
        end
    end
    PruneQuestCache(watched)
    if #trackedQuests == 0 then self:ReleaseAllButtons(); return end
    -- After the untracked quests lost their buttons, before any routing.
    PerfCount("qtb-refresh")
    local paused, instanceType = IsInPausedInstance()
    -- Which instance types the client reports, so the paused list can be
    -- checked against the game: the housing types are documented, not seen.
    if instanceType then PerfCount("instance:" .. instanceType) end
    if paused then PerfCount("qtb-paused"); return end
    if self.movementFrame then self.movementFrame:Show() end
    self._lastRefreshPosition = GetPositionBucket()
    self._lastRefreshGraph = QR.PathCalculator and QR.PathCalculator.graph

    local generation = self._refreshGeneration
    local index, activeCount, retained = 1, 0, {}
    local scanBatch = {}
    local hasBatchGraph = false
    self._pendingRefreshAt = nil
    self._refreshRunning = true
    -- Every route in this batch prices every teleport against its cooldown, and
    -- the batch runs one route per frame, so the same question reaches the
    -- client once per tracked quest. One answer serves the batch.
    if QR.CooldownTracker and QR.CooldownTracker.BeginBatch then
        QR.CooldownTracker:BeginBatch()
    end
    local function IsCurrent()
        return generation == QTB._refreshGeneration and QTB.initialized and QTB.enabled and not InCombatLockdown()
    end
    local function GraphChanged()
        local calculator = QR.PathCalculator
        return hasBatchGraph and (not calculator or calculator.graphDirty or calculator.graph ~= QTB._lastRefreshGraph)
    end
    local function RefreshOne()
        if not IsCurrent() then EndCooldownBatch(generation); return end
        local questID = trackedQuests[index]
        if not questID or activeCount >= POOL_SIZE then EndCooldownBatch(generation); return end
        -- A bind/phase update can arrive between queued quests. Earlier buttons
        -- then describe the old graph even if a later route rebuilds it. Start
        -- one replacement batch; keeping the first successful graph as the
        -- baseline avoids restarting for the normal initial dirty build.
        if GraphChanged() then QTB:RefreshButtons(); return end
        -- What to do with this quest's answer. Called at once when the answer
        -- is at hand (a cached route, or a search that fitted one slice), or
        -- from the route's callback frames later.
        local function Finish(ok, teleportID, sourceType, data, incomplete, direct, deferred)
            if not IsCurrent() then EndCooldownBatch(generation); return end
            if not ok then
                QR:Debug("Quest button route unavailable: " .. tostring(teleportID))
                teleportID = nil
                incomplete = true
            end
            -- A calculation itself may discover a faction change and rebuild.
            if GraphChanged() then QTB:RefreshButtons(); return end
            local calculator = QR.PathCalculator
            if not incomplete and calculator and calculator.graph and not calculator.graphDirty then
                -- Reuse the movement observer's reference rather than retaining a
                -- graph inside callbacks after cancellation or pool release.
                QTB._lastRefreshGraph = calculator.graph
                hasBatchGraph = true
            end
            local previous = QTB.flightChoices[questID]
            if flying and direct and (previous or QTB.activeButtons[questID]) then
                -- Instantaneous flight speed can cross the direct/teleport tie on
                -- adjacent samples. Retire a slower teleport immediately, but ask
                -- for a fresh confirmation before showing it again.
                QTB.flightChoices[questID] = {}
            elseif flying and teleportID and sourceType and previous then
                local now = GetTime()
                if previous.id ~= teleportID or previous.source ~= sourceType then
                    previous.id, previous.source, previous.since = teleportID, sourceType, now
                end
                if now - previous.since < MOVEMENT_CHECK_INTERVAL then
                    QTB.questCache[questID] = nil -- confirmation must calculate a fresh route
                    local retryAt = previous.since + MOVEMENT_CHECK_INTERVAL
                    if not QTB._pendingRefreshAt or retryAt < QTB._pendingRefreshAt then QTB._pendingRefreshAt = retryAt end
                    teleportID = nil
                else
                    QTB.flightChoices[questID] = nil
                end
            elseif incomplete and previous then
                QTB.flightChoices[questID] = {}
            elseif not incomplete then
                QTB.flightChoices[questID] = nil
            end
            if deferred and QTB.activeButtons[questID] and ButtonStillUsable(QTB.activeButtons[questID]) then
                -- Over the route bound with no answer to fall back on: the
                -- button already on screen stays as it is until a slot frees.
                retained[questID] = true
                activeCount = activeCount + 1
            elseif teleportID and sourceType then
                local btn = QTB.activeButtons[questID] or GetFreeButton()
                if not btn then
                    -- A new higher-priority quest may replace a full pool's last
                    -- unprocessed entry. Already-confirmed quests keep their slot.
                    for candidate = #trackedQuests, index + 1, -1 do
                        local oldID = trackedQuests[candidate]
                        local old = QTB.activeButtons[oldID]
                        if old and not retained[oldID] then
                            ReleaseButton(old)
                            QTB.activeButtons[oldID] = nil
                            btn = GetFreeButton()
                            break
                        end
                    end
                end
                if btn then
                    if ConfigureButton(btn, teleportID, sourceType, data) then
                        btn.questID = questID
                        QTB.activeButtons[questID] = btn
                        retained[questID] = true
                        activeCount = activeCount + 1
                        if QTB.updateFrame then QTB.updateFrame:Show() end
                    else
                        ReleaseButton(btn)
                        QTB.activeButtons[questID] = nil
                    end
                end
            elseif incomplete and QTB.activeButtons[questID] and KeepPendingButton(QTB.activeButtons[questID]) then
                retained[questID] = true
                activeCount = activeCount + 1
            elseif QTB.activeButtons[questID] then
                ReleaseButton(QTB.activeButtons[questID])
                QTB.activeButtons[questID] = nil
            end
            index = index + 1
            if index <= #trackedQuests and activeCount < POOL_SIZE then
                C_Timer.After(0, RefreshOne)
            else
                PruneQuestCache(watched) -- A route in this batch may have rebuilt the graph.
                for oldID, btn in pairs(QTB.activeButtons) do
                    if not retained[oldID] then
                        ReleaseButton(btn)
                        QTB.activeButtons[oldID] = nil
                    end
                end
                if not next(QTB.activeButtons) and QTB.updateFrame then QTB.updateFrame:Hide() end
                QTB._refreshRunning = false
                EndCooldownBatch(generation)
            end
        end
        local answer = Pack(pcall(GetCachedTeleportForQuest, questID, scanBatch, function(...)
            Finish(true, ...)
        end))
        if answer[1] and answer[2] == PENDING then return end
        Finish(unpack(answer, 1, answer.n))
    end
    C_Timer.After(0, RefreshOne)
end

--- Sample movement at most once per second; route work remains in the batch.
function QTB:OnMovementUpdate(elapsed)
    self._movementElapsed = (self._movementElapsed or 0) + elapsed
    if self._movementElapsed < MOVEMENT_CHECK_INTERVAL then return end
    self._movementElapsed = 0
    if not self.initialized or not self.enabled or InCombatLockdown() or self._refreshRunning
        or IsInPausedInstance() then return end
    if self._nextCooldownExpiry and GetTime() >= self._nextCooldownExpiry and UpdateCooldownState() then
        self:InvalidateCache()
        self:RefreshButtons()
        return
    end
    PruneQuestCache()
    local position = GetPositionBucket()
    local calculator = QR.PathCalculator
    if (self._pendingRefreshAt and GetTime() >= self._pendingRefreshAt)
        or position ~= self._lastRefreshPosition or (calculator and (calculator.graph ~= self._lastRefreshGraph or calculator.graphDirty)) then
        self:RefreshButtons()
    end
end

-------------------------------------------------------------------------------
-- Button Positioning via OnUpdate
-------------------------------------------------------------------------------

--- OnUpdate handler: position buttons relative to ObjectiveTracker quest blocks
-- @param elapsed number Time since last frame
--- Collect the objective-tracker blocks keyed by questID.
-- The tracker's shape has changed more than once and is Blizzard's own UI
-- code, not a documented API, so all three known shapes are tried in turn and
-- an unknown one yields an empty table rather than an error:
--   * modules + EnumerateActiveBlocks(callback)  -- current mixin surface
--   * modules + nested usedBlocks[template][id]  -- intermediate shape
--   * MODULES + flat usedBlocks[questID]         -- what this file assumed
-- @return table { [questID] = block }
-- @return boolean Whether every block provider present was read successfully.
--   An empty table with recognised = true means the tracker really has no
--   blocks. recognised = false means either an unknown shape or a provider
--   that raised -- in both cases the block set is incomplete and the caller
--   must not conclude a quest's block is gone. One provider failing is enough:
--   its blocks are missing from an otherwise plausible-looking result.
-- Reused across calls. This runs five times a second for as long as a quest
-- teleport button is on screen, and two fresh tables plus two closures per call
-- measured 2.9 KiB each time -- around 50 MiB an hour of standing still. The
-- returned table is only read before the next call, which is the same contract
-- CooldownTracker's result tables carry.
local collectedBlocks = {}
local collectedQuestTagged = {}

function QTB:CollectQuestBlocks()
    local blocks = collectedBlocks
    local questTagged = collectedQuestTagged
    wipe(blocks)
    wipe(questTagged)
    local recognised = false
    local failed = false

    local record = self._recordQuestBlock
    if not record then
        record = function(id, block, isQuestModule)
            if type(id) == "number" and not (issecretvalue and issecretvalue(id))
                and type(block) == "table" and block.HeaderText
                and (isQuestModule or not questTagged[id]) then
                blocks[id] = block
                questTagged[id] = isQuestModule
            end
        end
        self._recordQuestBlock = record
    end

    local modules = ObjectiveTrackerFrame and
        (ObjectiveTrackerFrame.modules or ObjectiveTrackerFrame.MODULES)
    if type(modules) ~= "table" then
        return blocks, false
    end

    for _, module in pairs(modules) do
        if type(module) == "table" then
            local tagOK, tag = true, module.tag
            if type(module.GetTag) == "function" then
                tagOK, tag = pcall(module.GetTag, module)
            end
            if not tagOK or (issecretvalue and issecretvalue(tag)) then
                -- An unreadable identity cannot prove that a quest disappeared.
                failed = true
            elseif tag == nil or tag == "" or tag == "quest" then
                -- Native ordinary/campaign quests share this tag. Achievement and
                -- recipe modules use independent numeric IDs, so their untagged
                -- blocks must never replace a tagged quest with the same ID.
                -- Keep untagged providers for older and custom tracker layouts.
                local isQuestModule = tag == "quest"
                local hasEnumerator = type(module.EnumerateActiveBlocks) == "function"
                local hasUsedBlocks = type(module.usedBlocks) == "table"
                local handled = false

                if hasEnumerator then
                    -- Only a call that returned counts as read. An enumerator that
                    -- errors tells us nothing about how many blocks there are, and
                    -- reporting "read it, none there" would hide every button --
                    -- exactly what the caller's guard exists to prevent.
                    handled = pcall(module.EnumerateActiveBlocks, module, function(block)
                        if type(block) == "table" then
                            record(block.id, block, isQuestModule)
                        end
                    end)
                end

                -- Fall through to the older shape when the enumerator is absent OR
                -- raised. This was an elseif, so a module carrying both fields got
                -- no fallback at all.
                if not handled and hasUsedBlocks then
                    for key, value in pairs(module.usedBlocks) do
                        if type(value) == "table" and value.HeaderText then
                            -- Flat: usedBlocks[questID] = block
                            record(key, value, isQuestModule)
                        elseif type(value) == "table" then
                            -- Nested: usedBlocks[template][id] = block
                            for id, block in pairs(value) do
                                record(id, block, isQuestModule)
                            end
                        end
                    end
                    handled = true
                end

                if handled then
                    recognised = true
                elseif hasEnumerator or hasUsedBlocks then
                    -- A block provider we could not read. A module carrying
                    -- neither field is simply not one -- the tracker has many
                    -- module types -- and must not count as a failure.
                    failed = true
                end
            end
        end
    end

    return blocks, recognised and not failed
end


function QTB:OnUpdate(elapsed)
    self.updateElapsed = self.updateElapsed + elapsed
    if self.updateElapsed < UPDATE_THROTTLE then return end
    self.updateElapsed = 0

    if InCombatLockdown() then return end
    if QR.AreActionsRestricted and QR:AreActionsRestricted() then return end

    -- Nothing to position. The frame is hidden when the last button goes, so
    -- this is belt and braces -- but walking the tracker's whole module tree
    -- five times a second to place no buttons is the one case worth spelling
    -- out.
    if not next(self.activeButtons) then return end

    -- No ObjectiveTrackerFrame in test environment or if hidden
    if not ObjectiveTrackerFrame then
        return
    end

    local questBlocks, recognised = self:CollectQuestBlocks()
    if not recognised then
        -- The tracker's shape is one this code does not know. Leaving the
        -- buttons where they are beats hiding every one of them: that is a
        -- positioning problem, not a reason to take working teleports off the
        -- screen. An empty table from a shape that IS recognised falls through
        -- to the loop below, which hides the buttons whose block is gone.
        return
    end

    -- Position each active button next to its quest block header with left-edge safety
    for questID, btn in pairs(self.activeButtons) do
        local block = questBlocks[questID]
        if block and block:IsVisible() then
            local anchorRegion = (block.HeaderText and block.HeaderText.GetLeft and block.HeaderText) or block
            local left = anchorRegion:GetLeft() or block:GetLeft()
            local top = anchorRegion:GetTop() or block:GetTop()
            local bottom = anchorRegion:GetBottom() or block:GetBottom()
                local scale = 1
                local bScale = block.GetEffectiveScale and block:GetEffectiveScale()
                local uScale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
                if QR.IsPublicNumber(bScale) and QR.IsPublicNumber(uScale) and uScale > 0 then
                    scale = bScale / uScale
                end
                if QR.IsPublicNumber(left) and QR.IsPublicNumber(top) and QR.IsPublicNumber(bottom) then
                    local centerY = (top + bottom) / 2
                    local anchorX = math_max(24, left + BUTTON_OFFSET_X)
                    if btn._lastX ~= anchorX or btn._lastY ~= centerY or btn._lastScale ~= scale then
                        btn:SetScale(scale)
                        btn:ClearAllPoints()
                        btn:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", anchorX, centerY)
                        btn._lastX, btn._lastY, btn._lastScale = anchorX, centerY, scale
                    end
                    if not btn:IsShown() then
                        btn:Show()
                    end
                end
        else
            -- Quest block not visible; hide button
            btn:Hide()
        end
    end
end

-------------------------------------------------------------------------------
-- Event Handling
-------------------------------------------------------------------------------

--- Register for quest-related events
function QTB:RegisterEvents()
    if self.eventFrame then return end

    self.eventFrame = CreateFrame("Frame")
    self.eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
    self.eventFrame:RegisterEvent("QUEST_POI_UPDATE")
    self.eventFrame:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
    self.eventFrame:RegisterEvent("SUPER_TRACKING_CHANGED")
    self.eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    self.eventFrame:RegisterEvent("SPELLS_CHANGED")
    self.eventFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    self.eventFrame:RegisterEvent("BAG_UPDATE_COOLDOWN")
    self.eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")

    self.eventFrame:SetScript("OnEvent", function(frame, event, ...)
        -- Quest targets can change during combat or while this feature is
        -- disabled. Invalidate Lua state now; defer all button work.
        if InCombatLockdown() then
            -- Nothing is read from the cache during a fight and no button work
            -- runs, so there is nothing to keep fresh; emptying it here would
            -- only move a full recompute of every tracked quest to the moment
            -- the fight ends, on top of the inventory scan and graph rebuild
            -- that land there. A quest untracked mid-fight is dropped by the
            -- PruneQuestCache at the end of the first refresh afterwards, and a
            -- newly tracked one has no entry to be stale.
            QTB:CancelRefresh()
            return
        end
        if not QTB.enabled or (QR.db and QR.db.questButtonMode == "off") then
            QTB:InvalidateCache()
            return
        end
        if (event == "SPELL_UPDATE_COOLDOWN" or event == "BAG_UPDATE_COOLDOWN")
            and not UpdateCooldownState() then return end

        -- Only a confirmed cooldown change empties the cache; see
        -- INVALIDATING_EVENTS above for why nothing else has to.
        -- Everything a cached entry depends on -- the player's
        -- position bucket, the graph it was computed against, whether the graph
        -- is dirty, the entry's age, and the teleport's cooldown -- is checked
        -- on every read, so a wholesale wipe here adds no freshness. It did
        -- take all of it away: QUEST_LOG_UPDATE fires about once a second while
        -- the player moves, and every firing then re-routed each tracked quest
        -- from scratch, which is one Dijkstra run over the whole graph per
        -- quest. Any addon that makes the client re-check quests, spells or
        -- bags paid the same bill, which is why the cost grew with the number
        -- of addons installed rather than with anything QuickRoute was asked to
        -- do. See https://github.com/CybotTM/wow-quickroute/issues/66.
        --
        -- The in-flight refresh is still cancelled on every event: its results
        -- describe the state before whatever just happened.
        if INVALIDATING_EVENTS[event] then
            QTB:InvalidateCache()
        else
            QTB:CancelRefresh()
        end

        -- Debounce rapid QUEST_LOG_UPDATE events with a timer
        if QTB.debounceTimer then
            QTB.debounceTimer:Cancel()
        end
        QTB.debounceTimer = C_Timer.NewTimer(DEBOUNCE_DELAY, function()
            QTB.debounceTimer = nil
            if not InCombatLockdown() then
                QTB:RefreshButtons()
            end
        end)
    end)
end

-------------------------------------------------------------------------------
-- Public API
-------------------------------------------------------------------------------

--- Enable or disable the quest teleport buttons
-- @param enable boolean
function QTB:SetEnabled(enable)
    self.enabled = enable
    if not enable then
        -- Cancel any pending debounce timer
        if self.debounceTimer then
            self.debounceTimer:Cancel()
            self.debounceTimer = nil
        end
        self:ReleaseAllButtons()
    else
        self:RefreshButtons()
    end
end

--- Add native "Route" button to World Map Quest Details header back frame.
function QTB:InstallQuestLogDetailButton()
    if self.detailRouteButton then return self.detailRouteButton end
    local qmf = _G.QuestMapFrame
    local backFrame = qmf and qmf.DetailsFrame and qmf.DetailsFrame.BackFrame
    if not backFrame then return nil end

    local btn = CreateFrame("Button", "QRQuestDetailRouteButton", backFrame, "UIPanelButtonTemplate")
    btn:SetSize(74, 22)
    btn:SetPoint("RIGHT", backFrame, "RIGHT", -4, 0)
    btn:SetText(QR.L["QUEST_DETAIL_ROUTE"] or "Route")
    btn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText(QR.L["QUEST_DETAIL_ROUTE"] or "Route", 1, 0.82, 0)
        GameTooltip:AddLine(QR.L["QUEST_BTN_RIGHT_CLICK_TT"] or "Find fastest route to this quest", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    btn:SetScript("OnClick", function()
        if QR.PlayUISound and SOUNDKIT then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        local getDetailID = _G.QuestMapFrame_GetDetailQuestID
        local questID = (type(getDetailID) == "function" and getDetailID())
            or (qmf.DetailsFrame and qmf.DetailsFrame.questID)
        if IsPublicPositiveID(questID) and QR.Catalog and QR.Catalog.RouteToQuest then
            QR.Catalog:RouteToQuest(questID, "target")
        end
    end)
    if backFrame.HookScript then
        backFrame:HookScript("OnShow", function()
            local mode = QR.db and QR.db.questButtonMode or "supertracked"
            btn:SetShown(mode ~= "off")
        end)
    end
    self.detailRouteButton = btn
    return btn
end

function QTB:Refresh()
    if self.detailRouteButton then
        local mode = QR.db and QR.db.questButtonMode or "supertracked"
        self.detailRouteButton:SetShown(mode ~= "off")
    end
    return self:RefreshButtons()
end

--- Get the pool size
-- @return number
function QTB:GetPoolSize()
    return POOL_SIZE
end

--- Get the cache TTL
-- @return number seconds
function QTB:GetCacheTTL()
    return CACHE_TTL
end
