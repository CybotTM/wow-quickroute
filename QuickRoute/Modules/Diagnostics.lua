-- Diagnostics.lua
-- Records Lua errors and teleport-list rebuilds into SavedVariables.
--
-- Both answer questions that only exist while the game is running and that a
-- screenshot of the error frame answers badly: what exactly threw, and what the
-- teleport panel believed it had at the moment it drew an empty list. Keeping
-- them on disk means a report is "reproduce it once and reload" rather than a
-- transcription.
local ADDON_NAME, QR = ...

-- Cache frequently-used globals
local pairs, ipairs, pcall, tostring = pairs, ipairs, pcall, tostring
local string_format = string.format
local table_concat, table_remove = table.concat, table.remove
local date = date

QR.Diagnostics = {}
local Diagnostics = QR.Diagnostics

-- Ring buffers. Small, because these live in SavedVariables and are rewritten
-- whole on every logout.
local MAX_ERRORS = 40
local MAX_REFRESHES = 60

local function push(list, entry, cap)
    list[#list + 1] = entry
    while #list > cap do
        table_remove(list, 1)
    end
end

local function Count(t)
    local n = 0
    for _ in pairs(t or {}) do n = n + 1 end
    return n
end

--- Record one Lua error.
-- @param message string The error text the handler was given
-- @param stack string|nil The stack, captured by the caller. It has to be
--   taken in the error handler itself: read from in here it describes this
--   function and the pcall wrapping it, not where the error came from.
function Diagnostics:RecordError(message, stack)
    if not QR.db then return end
    self:Trace("lua-error", tostring(message), { stack = stack }, "ERROR")
    if type(QR.db.errors) ~= "table" then QR.db.errors = {} end
    local text = tostring(message)
    -- Collapse a repeat rather than filling the buffer with one error.
    local last = QR.db.errors[#QR.db.errors]
    if last and last.message == text then
        last.count = (last.count or 1) + 1
        last.seen = date("%Y-%m-%d %H:%M:%S")
        return
    end
    push(QR.db.errors, {
        message = text,
        stack = stack,
        seen = date("%Y-%m-%d %H:%M:%S"),
        count = 1,
    }, MAX_ERRORS)
end

--- Record the outcome of one teleport-list rebuild.
-- The panel keeps its filtered result on itself, so this reads the counts after
-- the fact rather than reaching into RefreshList.
function Diagnostics:RecordRefresh()
    if not QR.db then return end
    if type(QR.db.refreshes) ~= "table" then QR.db.refreshes = {} end
    local panel = QR.TeleportPanel
    local inv = QR.PlayerInventory
    push(QR.db.refreshes, {
        shown = panel and panel.sortedTeleports and #panel.sortedTeleports or 0,
        filter = (panel and panel.availabilityFilter)
            or (QR.db and QR.db.availabilityFilter) or "all",
        invItems = inv and Count(inv.teleportItems) or -1,
        invToys = inv and Count(inv.toys) or -1,
        invSpells = inv and Count(inv.spells) or -1,
        loading = (_G.LoadingScreenEnabled ~= nil) and tostring(_G.LoadingScreenEnabled) or nil,
        combat = InCombatLockdown and InCombatLockdown() or false,
        seen = date("%H:%M:%S"),
    }, MAX_REFRESHES)
end

function Diagnostics:Clear()
    if not QR.db then return end
    QR.db.errors = {}
    QR.db.refreshes = {}
    if QR.db.trace ~= nil then QR.db.trace = nil end
end

-------------------------------------------------------------------------------
-- Diagnostic trace
--
-- Opt-in (setting `diagnosticTrace`, default off). While on, every QR:Log line
-- and a set of structured entries -- window opens and closes with their
-- caller, waypoint triggers with the tracking state at that moment, quest/NPC
-- and travel events, asynchronous route calculations -- go into
-- QuickRouteDB.trace, a ring buffer that survives /reload and logout.
-- scripts/export_trace.py turns it into JSONL.
--
-- The buffer is written in place: `e` is indexed 1..cap, `first` is the oldest
-- entry and `n` the count. Shifting a list on every insert, as push() above
-- does, would move 20000 entries per line.
--
-- Plain QR:Log lines have a ring of their own, `log` inside the store, with
-- the same layout and a smaller budget: background work (the quest buttons
-- resolving every tracked quest, the route behind each button) logs the same
-- lines over and over, and in one shared ring those evicted the structured
-- entries within days. Every entry carries `q`, a sequence number across both
-- rings, so the two read back in the order they were written. A log line
-- that repeats an earlier one with the same level and text within
-- TRACE_REPEAT_SECONDS of that one's first occurrence, with no barrier entry
-- (see Folding below) written since its last occurrence, takes no slot: the
-- earlier entry counts it in `r` (occurrences, the first included) and keeps
-- the time of the last one in `rt` and `rg`.
-------------------------------------------------------------------------------

Diagnostics.TRACE_VERSION = 1
Diagnostics.TRACE_CAP = 20000
-- A second bound, on the estimated serialized size, so a run of long entries
-- cannot grow the SavedVariables file past this however few entries it has.
-- With the log ring's bound below, the two add up to the 6 MiB of one ring
-- before.
Diagnostics.TRACE_MAX_BYTES = 4.5 * 1024 * 1024
-- The log lines' own ring.
Diagnostics.TRACE_LOG_CAP = 5000
Diagnostics.TRACE_LOG_MAX_BYTES = 1.5 * 1024 * 1024
-- A repeat of a log line within this many seconds of the line's first
-- occurrence is counted on that entry instead of taking a slot.
Diagnostics.TRACE_REPEAT_SECONDS = 300
-- QUEST_LOG_UPDATE and QUEST_POI_UPDATE fire in bursts; one entry per event
-- per this many seconds, and the next one let through says how many it hid.
Diagnostics.TRACE_THROTTLE_SECONDS = 2

local TRACE_MSG_MAX = 200
-- A waypoint entry carries up to 24 fields (tracking state, trigger, TomTom's
-- callback arguments); the cap leaves room above that.
local TRACE_FIELD_KEYS_MAX = 32
Diagnostics.TRACE_FIELD_KEYS_MAX = TRACE_FIELD_KEYS_MAX
local TRACE_FIELD_STR_MAX = 160
local TRACE_STACK_MAX = 400

local TRACE_EVENTS = {
    "QUEST_DETAIL", "QUEST_ACCEPTED", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "QUEST_FINISHED", "QUEST_TURNED_IN", "QUEST_WATCH_LIST_CHANGED",
    "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE",
    "GOSSIP_SHOW", "GOSSIP_CLOSED",
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "TAXIMAP_OPENED", "TAXIMAP_CLOSED",
    "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
    "PLAYER_ENTERING_WORLD", "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED",
    "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "SUPER_TRACKING_CHANGED", "USER_WAYPOINT_UPDATED",
    -- The performance window is written out before WoW saves (see FlushPerf).
    "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT",
}
Diagnostics.TRACE_EVENTS = TRACE_EVENTS

local THROTTLED_EVENTS = { QUEST_LOG_UPDATE = true, QUEST_POI_UPDATE = true }

-- Events whose dialog belongs to an NPC: the NPC's name and ID are read for them.
local NPC_EVENTS = {
    QUEST_DETAIL = true, QUEST_PROGRESS = true, QUEST_COMPLETE = true,
    GOSSIP_SHOW = true, MERCHANT_SHOW = true, TAXIMAP_OPENED = true,
    PLAYER_INTERACTION_MANAGER_FRAME_SHOW = true,
}

local function Truncate(s, max)
    s = tostring(s)
    if #s > max then return s:sub(1, max) end
    return s
end

local function Round(n, places)
    local m = 10 ^ places
    return math.floor(n * m + 0.5) / m
end

--- Copy the scalar fields of a table, bounded in key count and string length.
local function SanitizeFields(fields)
    if type(fields) ~= "table" then return nil end
    local out, count = {}, 0
    for k, v in pairs(fields) do
        if count >= TRACE_FIELD_KEYS_MAX then
            out._truncated = true
            break
        end
        local tk, tv = type(k), type(v)
        if tk == "string" or tk == "number" then
            if tv == "string" then
                out[k] = Truncate(v, k == "stack" and TRACE_STACK_MAX or TRACE_FIELD_STR_MAX)
                count = count + 1
            elseif tv == "number" then
                if v == v and v ~= math.huge and v ~= -math.huge then
                    out[k] = v
                    count = count + 1
                end
            elseif tv == "boolean" then
                out[k] = v
                count = count + 1
            end
        end
    end
    if count == 0 and not out._truncated then return nil end
    return out
end

--- Rough serialized size of a value: the line WoW writes for it, plus the
-- key. Only used to bound the buffer; the measured size is in AGENTS.md.
local function ValueSize(v)
    local t = type(v)
    if t == "string" then return #v + 4 end
    if t == "table" then
        local size = 4
        for k, item in pairs(v) do
            size = size + #tostring(k) + 10 + ValueSize(item)
        end
        return size
    end
    return 20
end
Diagnostics.TraceEntrySize = ValueSize

--- A ring: the store itself (structured entries) or its `log` ring.
local function NewRing(cap)
    return { cap = cap, first = 1, n = 0, bytes = 0, dropped = 0, e = {} }
end

local function NewStore(cap)
    local s = NewRing(cap)
    s.v = Diagnostics.TRACE_VERSION
    return s
end

local function ValidRing(s)
    return type(s) == "table" and type(s.e) == "table"
        and type(s.cap) == "number" and s.cap >= 1
        and type(s.first) == "number" and s.first >= 1 and s.first <= s.cap
        and type(s.n) == "number" and s.n >= 0 and s.n <= s.cap
end

-- A store written before the log ring existed is still valid; on the next
-- write its log lines move into a log ring (SplitLogLines).
local function ValidStore(s)
    return ValidRing(s) and s.v == Diagnostics.TRACE_VERSION
end

local function StoreEntries(s)
    local list = {}
    for i = 0, s.n - 1 do
        local entry = s.e[((s.first - 1 + i) % s.cap) + 1]
        if type(entry) == "table" then list[#list + 1] = entry end
    end
    return list
end

--- The ring resized to `cap`, keeping its newest entries in order.
local function Resized(ring, cap, fresh)
    local old = StoreEntries(ring)
    fresh.dropped = (tonumber(ring.dropped) or 0) + math.max(0, #old - cap)
    for i = math.max(1, #old - cap + 1), #old do
        fresh.e[fresh.n + 1] = old[i]
        fresh.n = fresh.n + 1
        fresh.bytes = fresh.bytes + ValueSize(old[i])
    end
    return fresh
end

local function CountBytes(ring)
    if type(ring.bytes) ~= "number" then
        ring.bytes = 0
        for _, entry in ipairs(StoreEntries(ring)) do ring.bytes = ring.bytes + ValueSize(entry) end
    end
end

--- Drop the oldest entries of a ring until it is within its bounds, leaving
-- room for `incoming` more entries of `size` estimated bytes.
local function Evict(ring, maxBytes, incoming, size)
    while ring.n > 0 and (ring.n + incoming > ring.cap or ring.bytes + size > maxBytes) do
        local old = ring.e[ring.first]
        ring.e[ring.first] = nil
        ring.bytes = ring.bytes - (old and ValueSize(old) or 0)
        ring.first = (ring.first % ring.cap) + 1
        ring.n = ring.n - 1
        ring.dropped = (tonumber(ring.dropped) or 0) + 1
    end
end

-------------------------------------------------------------------------------
-- Folding repeated log lines
--
-- A folder remembers, per log line (level and text), the entry of its first
-- occurrence and the sequence number at its last one. A repeat is counted on
-- that entry while it is less than TRACE_REPEAT_SECONDS old and no barrier was
-- written since the line's last occurrence: a structured entry that marks a
-- moment the reader looks around (a window, a waypoint, a taxi, a reminder, a
-- Lua error, a session start, a loading screen, entering a new zone, a
-- change of the tracked quest). What a trigger caused then shows after the trigger,
-- not folded into an entry from before it.
-------------------------------------------------------------------------------

local BARRIER_CATEGORIES = {
    window = true, waypoint = true, taxi = true, reminder = true, ["lua-error"] = true, session = true,
}
local BARRIER_EVENTS = {
    LOADING_SCREEN_ENABLED = true, LOADING_SCREEN_DISABLED = true, PLAYER_ENTERING_WORLD = true,
    ZONE_CHANGED_NEW_AREA = true, SUPER_TRACKING_CHANGED = true,
}
-- A subzone change (ZONE_CHANGED, ZONE_CHANGED_INDOORS) is no barrier: in the
-- owner's trace it ended a fold 41 times in 2.5 days and took the log lines
-- from 2,764 slots to 4,491.

local function IsBarrier(entry)
    return BARRIER_CATEGORIES[entry.c] == true or (entry.c == "event" and BARRIER_EVENTS[entry.m] == true)
end

local function NewFolder()
    return { lines = {}, barrier = 0 }
end

local function FoldKey(entry)
    if entry.c ~= "log" or entry.f then return nil end
    return tostring(entry.l) .. "\0" .. tostring(entry.m)
end

--- Count `count` more occurrences of the line `key`, the last at `g`/`t`, on
-- the entry of its first occurrence. `seq` is the sequence number now.
-- @return table|nil The entry counted on; nil when the line starts a new entry
local function Fold(folder, key, g, t, count, seq, ring, repeatSeconds)
    local seen = folder.lines[key]
    if not seen then return nil end
    local entry = seen.entry
    local age = (g and entry.g) and (g - entry.g) or nil
    -- GetTime restarts with the client; a negative age is another session.
    if (ring and ring.e[seen.slot] ~= entry) or folder.barrier > seen.last
        or not age or age < 0 or age >= repeatSeconds then
        folder.lines[key] = nil
        return nil
    end
    entry.r = (tonumber(entry.r) or 1) + count
    entry.rg = Round(g, 3)
    entry.rt = t
    seen.last = seq
    return entry
end

--- Give a store without a log ring one: its log lines move there, folded the
-- way they would have been when written, and every entry is numbered in the
-- order it was written. A trace from before the split holds mostly log lines;
-- left in the structured ring, they would fill its smaller byte bound and
-- evict the structured entries.
local function SplitLogLines(s, logCap, logMaxBytes, repeatSeconds)
    local structured, lines = {}, {}
    local seq = 0
    local folder = NewFolder()
    for _, entry in ipairs(StoreEntries(s)) do
        local key = FoldKey(entry)
        if entry.c == "session" then folder = NewFolder() end
        if not (key and Fold(folder, key, entry.g, entry.t, tonumber(entry.r) or 1, seq, nil, repeatSeconds)) then
            seq = seq + 1
            entry.q = seq
            if entry.c == "log" then
                lines[#lines + 1] = entry
                if key then folder.lines[key] = { entry = entry, last = seq } end
            else
                structured[#structured + 1] = entry
                if IsBarrier(entry) then folder.barrier = seq end
            end
        end
    end
    s.e, s.first, s.n, s.bytes = {}, 1, 0, 0
    for _, entry in ipairs(structured) do
        s.n = s.n + 1
        s.e[s.n] = entry
        s.bytes = s.bytes + ValueSize(entry)
    end
    local log = Resized({ cap = #lines + 1, first = 1, n = #lines, e = lines }, logCap, NewRing(logCap))
    Evict(log, logMaxBytes, 0, 0)
    s.log, s.seq = log, seq
end

--- The trace store, created or repaired as needed. Only called while tracing,
-- so a player who never turns the setting on never gets a `trace` key.
function Diagnostics:GetTraceStore()
    local s = QR.db.trace
    if not ValidStore(s) then
        s = NewStore(self.TRACE_CAP)
        QR.db.trace = s
    elseif s.cap ~= self.TRACE_CAP then
        -- The cap changed between versions: keep the newest entries in order.
        local fresh = Resized(s, self.TRACE_CAP, NewStore(self.TRACE_CAP))
        fresh.client, fresh.log, fresh.seq = s.client, s.log, s.seq
        s = fresh
        QR.db.trace = s
    end
    CountBytes(s)
    if not ValidRing(s.log) then
        SplitLogLines(s, self.TRACE_LOG_CAP, self.TRACE_LOG_MAX_BYTES, self.TRACE_REPEAT_SECONDS)
    elseif s.log.cap ~= self.TRACE_LOG_CAP then
        s.log = Resized(s.log, self.TRACE_LOG_CAP, NewRing(self.TRACE_LOG_CAP))
    end
    CountBytes(s.log)
    if type(s.seq) ~= "number" then s.seq = 0 end
    return s
end

--- What this login or /reload wrote into a ring: entries and bytes. In memory
-- only, so it starts at zero after every reload, and keyed by the ring table,
-- so a replaced or resized ring starts at zero too. The entries are the
-- ring's newest, so eviction (oldest first) reaches them last.
local sessionWrites = setmetatable({}, { __mode = "k" })
local function SessionWrites(ring)
    local w = sessionWrites[ring]
    if not w then
        w = { n = 0, bytes = 0 }
        sessionWrites[ring] = w
    end
    return w
end
Diagnostics.SessionWrites = SessionWrites

--- Append an entry to a ring. @return number The slot it went into
local function Push(s, ring, maxBytes, entry)
    s.seq = s.seq + 1
    entry.q = s.seq
    local size = ValueSize(entry)
    Evict(ring, maxBytes, 1, size)
    local slot = ((ring.first - 1 + ring.n) % ring.cap) + 1
    ring.e[slot] = entry
    ring.n = ring.n + 1
    ring.bytes = ring.bytes + size
    local w = SessionWrites(ring)
    w.n, w.bytes = w.n + 1, w.bytes + size
    -- Entries written since this login or /reload: what a reload would save.
    Diagnostics.unsavedTrace = (Diagnostics.unsavedTrace or 0) + 1
    return slot
end

--- Merge two lists already in write order by their sequence number. Entries
-- written before sequence numbers existed have none and are the oldest.
local function MergeBySeq(a, b)
    local out, i, j = {}, 1, 1
    while i <= #a or j <= #b do
        local x, y = a[i], b[j]
        if y == nil or (x ~= nil and (tonumber(x.q) or 0) <= (tonumber(y.q) or 0)) then
            out[#out + 1] = x
            i = i + 1
        else
            out[#out + 1] = y
            j = j + 1
        end
    end
    return out
end

--- Trace entries in chronological order (empty when there are none), the
-- structured entries and the log lines merged.
function Diagnostics:GetTraceEntries()
    if not (QR.db and ValidStore(QR.db.trace)) then return {} end
    local s = QR.db.trace
    local entries = StoreEntries(s)
    if ValidRing(s.log) then entries = MergeBySeq(entries, StoreEntries(s.log)) end
    return entries
end

function Diagnostics:IsTracing()
    return QR.db ~= nil and QR.db.diagnosticTrace == true
end

local function PlayerPosition()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local okM, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if not okM or not QR.IsPublicPositiveInt(mapID) then return nil end
    local x, y
    if C_Map.GetPlayerMapPosition then
        local okP, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
        if okP and pos and not (issecretvalue and issecretvalue(pos)) then
            if pos.GetXY then
                local okXY, px, py = pcall(pos.GetXY, pos)
                if okXY then x, y = px, py end
            else
                x, y = pos.x, pos.y
            end
            if not QR.IsPublicNumber(x) then x = nil end
            if not QR.IsPublicNumber(y) then y = nil end
        end
    end
    return mapID, x, y
end

local function OnTaxi()
    if not UnitOnTaxi then return false end
    local ok, onTaxi = pcall(UnitOnTaxi, "player")
    return ok and QR.IsPublicBoolean(onTaxi) and onTaxi or false
end

local function MakeEntry(level, category, message, fields)
    local entry = {
        t = time and time() or nil,
        g = GetTime and Round(GetTime(), 3) or nil,
        l = level,
        c = category,
        m = Truncate(message or "", TRACE_MSG_MAX),
        f = SanitizeFields(fields),
    }
    local ok, mapID, x, y = pcall(PlayerPosition)
    if ok and mapID then
        entry.map = mapID
        if type(x) == "number" and type(y) == "number" then
            entry.x, entry.y = Round(x, 4), Round(y, 4)
        end
    end
    if InCombatLockdown and InCombatLockdown() then entry.cb = true end
    return entry
end

--- The live folder, for this store. In memory only: after a /reload a line
-- starts a new entry.
local function LiveFolder(self, store)
    local folder = self._logRepeats
    if not folder or folder.store ~= store then
        folder = NewFolder()
        folder.store = store
        self._logRepeats = folder
    end
    return folder
end

local function TraceLog(self, store, message, fields, level)
    local entry = MakeEntry(level or "INFO", "log", message, fields)
    local ring = store.log
    local key = FoldKey(entry)
    local folder = LiveFolder(self, store)
    if key then
        local before
        local seen = folder.lines[key]
        if seen then before = ValueSize(seen.entry) end
        local counted = Fold(folder, key, entry.g, entry.t, 1, store.seq, ring, self.TRACE_REPEAT_SECONDS)
        if counted then
            local grown = ValueSize(counted) - before
            ring.bytes = ring.bytes + grown
            -- The folder lives in memory, so the entry was written this session.
            local w = SessionWrites(ring)
            w.bytes = w.bytes + grown
            Evict(ring, self.TRACE_LOG_MAX_BYTES, 0, 0)
            -- The changed entry is saved with the next reload too.
            Diagnostics.unsavedTrace = (Diagnostics.unsavedTrace or 0) + 1
            return
        end
    end
    local slot = Push(store, ring, self.TRACE_LOG_MAX_BYTES, entry)
    if key then folder.lines[key] = { entry = entry, slot = slot, last = entry.q } end
end

--- Append a structured entry; a barrier ends every fold in progress.
local function PushStructured(self, store, entry)
    Push(store, store, self.TRACE_MAX_BYTES, entry)
    if IsBarrier(entry) then LiveFolder(self, store).barrier = entry.q end
end

local function TraceUnsafe(self, category, message, fields, level)
    local store = self:GetTraceStore()
    -- Taxi state has no event of its own on every client, so each entry
    -- compares it with the last one and records the transition first.
    local taxi = OnTaxi()
    if self._lastTaxi ~= nil and taxi ~= self._lastTaxi then
        PushStructured(self, store, MakeEntry("INFO", "taxi",
            taxi and "taxi started" or "taxi ended", { onTaxi = taxi }))
    end
    self._lastTaxi = taxi
    if category == "log" then
        TraceLog(self, store, message, fields, level)
        return
    end
    PushStructured(self, store, MakeEntry(level or "INFO", category or "misc", message, fields))
end

--- Add one entry to the trace when the setting is on; a no-op otherwise.
-- Never calls QR:Log, so QR:Log can forward here without recursion.
-- @param category string e.g. "window", "waypoint", "event", "route", "log"
-- @param message string Short prose, truncated to 200 characters
-- @param fields table|nil Scalar fields, at most 32, strings to 160 characters
-- @param level string|nil "INFO" (default), "WARN", "ERROR", "DEBUG"
function Diagnostics:Trace(category, message, fields, level)
    if not self:IsTracing() or self._inTrace then return end
    self._inTrace = true
    local ok, err = pcall(TraceUnsafe, self, category, message, fields, level)
    self._inTrace = false
    if not ok then self.lastTraceError = tostring(err) end
end

-------------------------------------------------------------------------------
-- Performance samples (diagnostic trace only)
--
-- What the route work costs in the game, where the standalone measurements
-- cannot reach: how long each slice of a route search takes, how long a
-- graph build takes and what marked the graph for it, how often the quest
-- buttons route, wait, defer or pause, and which instance types the client
-- reports. Samples and counts are summed in memory and written as "perf"
-- entries once per PERF_WINDOW_SECONDS, and before WoW saves
-- (PLAYER_LEAVING_WORLD, PLAYER_LOGOUT): one entry per sample kind with its
-- count, total, maximum and a histogram, and one "counts" entry.
-------------------------------------------------------------------------------

Diagnostics.PERF_WINDOW_SECONDS = 300
-- Upper bounds of the histogram buckets in milliseconds. 16 is one frame at
-- 60 fps, 33 two.
local PERF_BUCKETS = { 2, 4, 8, 16, 33 }
Diagnostics.PERF_BUCKETS = PERF_BUCKETS

local function PerfWindow(self)
    local perf = self._perf
    if not perf then
        perf = { start = GetTime and GetTime() or 0, samples = {}, counts = {} }
        self._perf = perf
    end
    return perf
end

local function PerfDue(self, perf)
    local now = GetTime and GetTime() or 0
    if now - perf.start >= (self.PERF_WINDOW_SECONDS or 300) then self:FlushPerf("window") end
end

--- Add one duration to the window.
-- @param kind string e.g. "slice-bg", "build"
-- @param ms number milliseconds
function Diagnostics:PerfSample(kind, ms)
    if not self:IsTracing() or type(kind) ~= "string" or type(ms) ~= "number"
        or ms ~= ms or ms < 0 or ms == math.huge then return end
    local perf = PerfWindow(self)
    local sample = perf.samples[kind]
    if not sample then
        sample = { n = 0, total = 0, max = 0, buckets = {} }
        perf.samples[kind] = sample
    end
    sample.n = sample.n + 1
    sample.total = sample.total + ms
    if ms > sample.max then sample.max = ms end
    local slot = #PERF_BUCKETS + 1
    for index, bound in ipairs(PERF_BUCKETS) do
        if ms < bound then slot = index; break end
    end
    sample.buckets[slot] = (sample.buckets[slot] or 0) + 1
    PerfDue(self, perf)
end

--- Count one occurrence in the window.
-- @param key string e.g. "qtb-route", "rebuild:zone", "instance:party"
function Diagnostics:PerfCount(key)
    if not self:IsTracing() or type(key) ~= "string" then return end
    local perf = PerfWindow(self)
    perf.counts[key] = (perf.counts[key] or 0) + 1
    PerfDue(self, perf)
end

--- Write the window's samples and counts as "perf" entries and start a new
-- window. Nothing is written for an empty window.
-- @param reason string "window", "PLAYER_LOGOUT", ...
function Diagnostics:FlushPerf(reason)
    local perf = self._perf
    self._perf = nil
    if not perf or not self:IsTracing() then return end
    local seconds = Round((GetTime and GetTime() or 0) - perf.start, 1)
    for kind, sample in pairs(perf.samples) do
        local fields = {
            reason = reason, seconds = seconds, n = sample.n,
            total = Round(sample.total, 2), max = Round(sample.max, 2),
        }
        for index, bound in ipairs(PERF_BUCKETS) do
            fields["lt" .. bound] = sample.buckets[index] or 0
        end
        fields["ge" .. PERF_BUCKETS[#PERF_BUCKETS]] = sample.buckets[#PERF_BUCKETS + 1] or 0
        self:Trace("perf", kind, fields)
    end
    -- In parts below the trace's key limit (TRACE_FIELD_KEYS_MAX), which
    -- would otherwise cut keys off without saying which.
    local keys = {}
    for key in pairs(perf.counts) do keys[#keys + 1] = key end
    table.sort(keys)
    local perPart = TRACE_FIELD_KEYS_MAX - 3
    for first = 1, #keys, perPart do
        local fields = { reason = reason, seconds = seconds, part = math.floor((first - 1) / perPart) + 1 }
        for index = first, math.min(#keys, first + perPart - 1) do
            fields[keys[index]] = perf.counts[keys[index]]
        end
        self:Trace("perf", "counts", fields)
    end
end

local function TrimStack(stack)
    if type(stack) ~= "string" then return nil end
    stack = stack:gsub("Interface[/\\]AddOns[/\\]", ""):gsub("%s*\n%s*", " | "):gsub(" | $", "")
    return Truncate(stack, TRACE_STACK_MAX)
end
Diagnostics.TrimStack = TrimStack

--- Trace a window action with its reason and the Lua stack that led to it.
-- @param action string "show", "hide", "toggle", "switch", "onhide"
-- @param tab string|nil Requested tab
-- @param reason string|nil Who asked; nil is stored as "unspecified"
-- @param extra table|nil More fields
function Diagnostics:TraceWindow(action, tab, reason, extra)
    if not self:IsTracing() then return end
    local mf = QR.MainFrame
    local trackerShowing = QR.RouteTracker and QR.RouteTracker.isShowing or false
    local fields = {
        action = action,
        tab = tab,
        reason = reason or "unspecified",
        wasShowing = (mf and mf.isShowing) or (tab == "route" and trackerShowing) or false,
        trackerShowing = trackerShowing,
        activeTab = mf and mf.activeTab,
        closeCount = mf and mf.closeCount,
        -- From TraceWindow outwards; the frames after the MainFrame method
        -- name the caller.
        stack = TrimStack(debugstack and debugstack(2, 7, 0) or nil),
    }
    for k, v in pairs(extra or {}) do fields[k] = v end
    self:Trace("window", action .. " " .. tostring(tab or "-") .. " (" .. fields.reason .. ")", fields)
end

--- Client identification, kept in the store and in each session entry so the
-- exporter can tell a retail trace from a Forever one.
function Diagnostics:ClientInfo()
    local version, build, _, interface
    if GetBuildInfo then version, build, _, interface = GetBuildInfo() end
    return {
        flavor = QR.IsForever and "forever" or "retail",
        project = WOW_PROJECT_ID,
        interface = interface,
        build = build,
        clientVersion = version,
        addonVersion = QR.version,
    }
end


-- Events whose entry carries the game map the client put the player on.
local GAME_MAP_EVENTS = {
    ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true, ZONE_CHANGED_NEW_AREA = true,
    PLAYER_ENTERING_WORLD = true, LOADING_SCREEN_ENABLED = true, LOADING_SCREEN_DISABLED = true,
}

--- A value the trace can store: not a secret value, and a scalar.
local function Plain(value)
    if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
    local kind = type(value)
    if kind == "string" or kind == "number" or kind == "boolean" then return value end
    return nil
end

--- The dialog's NPC: its name, the GUID's type (Creature, GameObject, ...)
-- and the ID the GUID carries. Under addon restrictions both values can be
-- secret; a secret one is left out, and the entry is still written.
local function NpcFields(fields)
    if UnitName then
        local name = Plain(UnitName("npc"))
        if type(name) == "string" then fields.npc = name end
    end
    if UnitGUID then
        local guid = Plain(UnitGUID("npc"))
        if type(guid) == "string" then
            local kind, id = guid:match("^(%a+)%-[^%-]+%-[^%-]+%-[^%-]+%-[^%-]+%-(%d+)%-")
            if id then fields.npcID, fields.npcType = tonumber(id), kind end
        end
    end
end

--- Which game map the player is on, beside the UI map every entry has.
-- WoW gives no phase ID for the player. A phase or terrain swap that puts the
-- player on another game map (a phased copy of a city, an instance) shows up
-- here as instanceMapID; a phase on the same game map does not show at all.
-- Each call is guarded; a value the client does not give is left out.
local function GameMapFields(fields)
    if GetInstanceInfo then
        local ok, name, instanceType, difficultyID, _, _, _, _, instanceMapID = pcall(GetInstanceInfo)
        if ok then
            fields.instanceName = Plain(name)
            fields.instanceType = Plain(instanceType)
            fields.difficultyID = Plain(difficultyID)
            fields.instanceMapID = Plain(instanceMapID)
        end
    end
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, best = pcall(C_Map.GetBestMapForUnit, "player")
        best = ok and Plain(best) or nil
        fields.bestMap = best
        if best and C_Map.GetMapInfo then
            local infoOK, info = pcall(C_Map.GetMapInfo, best)
            if infoOK and type(info) == "table" then fields.bestMapType = Plain(info.mapType) end
        end
    end
end
Diagnostics.GameMapFields = GameMapFields

function Diagnostics:OnTraceEvent(event, ...)
    if not self:IsTracing() then return end
    local now = GetTime and GetTime() or 0
    local fields = {}
    if THROTTLED_EVENTS[event] then
        self._throttle = self._throttle or {}
        local slot = self._throttle[event]
        if not slot then
            slot = { last = nil, dropped = 0 }
            self._throttle[event] = slot
        end
        if slot.last and now - slot.last < self.TRACE_THROTTLE_SECONDS then
            slot.dropped = slot.dropped + 1
            return
        end
        if slot.dropped > 0 then fields.dropped = slot.dropped end
        slot.last, slot.dropped = now, 0
    end
    for i = 1, math.min(select("#", ...), 4) do
        local v = select(i, ...)
        local tv = type(v)
        if tv == "string" or tv == "number" or tv == "boolean" then
            fields["a" .. i] = v
        elseif v ~= nil then
            fields["a" .. i] = tv
        end
    end
    if NPC_EVENTS[event] then pcall(NpcFields, fields) end
    if event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
        if GetQuestID then
            local ok, questID = pcall(GetQuestID)
            if ok and questID and questID ~= 0 then fields.questID = questID end
        end
    end
    if event == "SUPER_TRACKING_CHANGED" and C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        local ok, questID = pcall(C_SuperTrack.GetSuperTrackedQuestID)
        if ok then fields.superQuestID = questID end
    end
    if event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS"
        or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
        if GetZoneText then fields.zone = GetZoneText() end
        if GetSubZoneText then fields.subzone = GetSubZoneText() end
    end
    if GAME_MAP_EVENTS[event] then GameMapFields(fields) end
    self:Trace("event", event, fields)
    if event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then self:FlushPerf(event) end
end

--- Register or unregister the trace events to match the setting.
-- RegisterEvent raises on an event the client does not know, and the two
-- clients do not know the same ones, so each registration is guarded and the
-- names that failed are recorded in the session entry.
function Diagnostics:ApplyTraceSetting()
    if not CreateFrame then return end
    if not self.traceFrame then
        self.traceFrame = CreateFrame("Frame")
        self.traceFrame:SetScript("OnEvent", function(_, event, ...)
            local ok, err = pcall(Diagnostics.OnTraceEvent, Diagnostics, event, ...)
            if not ok then Diagnostics.lastTraceError = tostring(err) end
        end)
    end
    local frame = self.traceFrame
    frame:UnregisterAllEvents()
    self.traceEventsRegistered = false
    if self.Reminder and self.Reminder.Refresh then self.Reminder:Refresh() end
    if not self:IsTracing() then return end

    local failed = {}
    for _, event in ipairs(TRACE_EVENTS) do
        local ok = pcall(frame.RegisterEvent, frame, event)
        if not ok then failed[#failed + 1] = event end
    end
    self.traceEventsRegistered = true
    self._lastTaxi = nil
    self._throttle = {}
    self._logRepeats = nil

    local store = self:GetTraceStore()
    local client = self:ClientInfo()
    store.client = client
    local fields = {}
    for k, v in pairs(client) do fields[k] = v end
    fields.unregistered = #failed > 0 and table_concat(failed, ",") or nil
    fields.cap = self.TRACE_CAP
    fields.logCap = self.TRACE_LOG_CAP
    -- The character, so a connection seen for one race or faction can be told
    -- from one that is open to all: the race's file token (not its localized
    -- name), the faction and class tokens, the level. No name, no GUID.
    if UnitRace then
        local ok, _, raceFile, raceID = pcall(UnitRace, "player")
        if ok then fields.race, fields.raceID = Plain(raceFile), Plain(raceID) end
    end
    if UnitFactionGroup then
        local ok, faction = pcall(UnitFactionGroup, "player")
        if ok then fields.faction = Plain(faction) end
    end
    if UnitClass then
        local ok, _, classFile = pcall(UnitClass, "player")
        if ok then fields.class = Plain(classFile) end
    end
    if UnitLevel then
        local ok, level = pcall(UnitLevel, "player")
        if ok then fields.level = Plain(level) end
    end
    self:Trace("session", "trace started", fields)
end

function Diagnostics:Render()
    local lines = { "## QuickRoute Diagnostics", "" }
    local errors = (QR.db and QR.db.errors) or {}
    lines[#lines + 1] = string_format("### Errors (%d)", #errors)
    lines[#lines + 1] = ""
    for _, e in ipairs(errors) do
        lines[#lines + 1] = string_format("- `%s` x%d — %s",
            tostring(e.message), e.count or 1, tostring(e.seen))
    end
    if #errors == 0 then lines[#lines + 1] = "  (none)" end

    local refreshes = (QR.db and QR.db.refreshes) or {}
    lines[#lines + 1] = ""
    lines[#lines + 1] = string_format("### Teleport list rebuilds (%d)", #refreshes)
    lines[#lines + 1] = ""
    lines[#lines + 1] = "| time | shown | filter | items | toys | spells | combat |"
    lines[#lines + 1] = "|---|---|---|---|---|---|---|"
    for _, r in ipairs(refreshes) do
        lines[#lines + 1] = string_format("| %s | %d | %s | %d | %d | %d | %s |",
            tostring(r.seen), r.shown or 0, tostring(r.filter),
            r.invItems or -1, r.invToys or -1, r.invSpells or -1,
            tostring(r.combat))
    end

    local trace = self:GetTraceEntries()
    lines[#lines + 1] = ""
    lines[#lines + 1] = string_format("### Diagnostic trace: %s, %d entries",
        self:IsTracing() and "on" or "off", #trace)
    return table_concat(lines, "\n")
end

function Diagnostics:Initialize()
    if QR.db then
        QR.db.errors = QR.db.errors or {}
        QR.db.refreshes = QR.db.refreshes or {}
    end

    -- Chain rather than replace: whatever was handling errors keeps handling
    -- them, including the default frame the player sees.
    if seterrorhandler and geterrorhandler and not self.errorHandlerInstalled then
        local previous = geterrorhandler()
        seterrorhandler(function(err)
            -- Captured here, where the erroring frames are still on the stack.
            local stack = debugstack and debugstack(2, 12, 0) or nil
            pcall(function() Diagnostics:RecordError(err, stack) end)
            if previous then return previous(err) end
        end)
        self.errorHandlerInstalled = true
    end

    -- A post-hook, so a rebuild is recorded even when it is the one that ends
    -- up drawing nothing.
    if hooksecurefunc and QR.TeleportPanel and not self.refreshHookInstalled then
        hooksecurefunc(QR.TeleportPanel, "RefreshList", function()
            pcall(function() Diagnostics:RecordRefresh() end)
        end)
        self.refreshHookInstalled = true
    end

    self:ApplyTraceSetting()
    self.Reminder:Initialize()

    QR:Debug("Diagnostics initialized")
end

-------------------------------------------------------------------------------
-- Save reminder
--
-- WoW writes SavedVariables only on /reload or logout, so a crash or a
-- disconnect loses whatever the diagnostic trace, the zone survey and the
-- observations (DataCollection.lua) recorded since. While one of them is on and
-- something is unsaved, a small window offers a
-- reload every `saveReminderMinutes`, never at a moment where a reload would
-- cost the player something (combat, a taxi, a loading screen, an instance or
-- encounter, a secure button QuickRoute still has to release). A reminder that
-- falls due at such a moment waits for the next check: every
-- REMINDER_CHECK_SECONDS, and at once when combat ends, a loading screen
-- finishes or the player regains control.
-------------------------------------------------------------------------------

local Reminder = {
    sinceLast = 0,       -- seconds since login, the last reminder or its close
    checkElapsed = 0,
    due = false,         -- due, but the last check found an unsafe moment
    loading = false,
}
Diagnostics.Reminder = Reminder
Diagnostics.REMINDER_CHECK_SECONDS = 5
local REMINDER_WIDTH = 400
local REMINDER_PAD = 12
local REMINDER_BAR_HEIGHT = 6

--- Whether reminders apply now: the setting is on and something records.
function Reminder:Active()
    local db = QR.db
    if not db or db.saveReminder == false then return false end
    return db.diagnosticTrace == true or db.zoneSurveyEnabled == true or db.dataCollection == true
end

function Reminder:IntervalSeconds()
    return ((QR.db and tonumber(QR.db.saveReminderMinutes)) or 20) * 60
end

function Reminder:TimeoutSeconds()
    return (QR.db and tonumber(QR.db.saveReminderTimeout)) or 30
end

--- Unsaved counts of the recorders that are on.
-- @return number total, number traceEntries, number surveyCaptures, number surveyCrossings,
--   number observations
function Reminder:Unsaved()
    local db = QR.db or {}
    local trace = db.diagnosticTrace == true and (Diagnostics.unsavedTrace or 0) or 0
    local survey = QR.ZoneSurvey
    local captures, crossings = 0, 0
    if db.zoneSurveyEnabled == true and survey then
        captures = survey.unsavedCaptures or 0
        crossings = survey.unsavedCrossings or 0
    end
    local collection = QR.DataCollection
    local observations = db.dataCollection == true and collection and (collection.unsavedCount or 0) or 0
    return trace + captures + observations, trace, captures, crossings, observations
end

--- How much of the trace this login or /reload wrote: the fuller of the two
-- rings, each against its own entry cap and byte bound, because each ring
-- drops its oldest entries on its own. The rings themselves are saved and
-- stay full; what a reload changes is how much of them is not yet on disk.
-- At 100 % a ring drops entries that never reached disk. The counts and
-- bounds returned are that ring's, so the line under the bar shows the
-- numbers the percentage comes from.
-- @return number percent (0-100), number n, number cap, number bytes, number maxBytes
function Reminder:TraceFill()
    local store = QR.db and QR.db.trace
    if not ValidStore(store) then
        return 0, 0, Diagnostics.TRACE_CAP, 0, Diagnostics.TRACE_MAX_BYTES
    end
    local function RingFill(ring, cap, maxBytes)
        local w = SessionWrites(ring)
        -- Written past the bound: the ring holds only its newest, all of
        -- them from this session.
        local n = math.min(w.n, ring.n)
        local bytes = math.min(w.bytes, tonumber(ring.bytes) or 0)
        return math.max(n / cap, bytes / maxBytes), n, cap, bytes, maxBytes
    end
    local fill, n, cap, bytes, maxBytes = RingFill(store, Diagnostics.TRACE_CAP, Diagnostics.TRACE_MAX_BYTES)
    if ValidRing(store.log) then
        local logFill, logN, logCap, logBytes, logMax =
            RingFill(store.log, Diagnostics.TRACE_LOG_CAP, Diagnostics.TRACE_LOG_MAX_BYTES)
        if logFill > fill then
            fill, n, cap, bytes, maxBytes = logFill, logN, logCap, logBytes, logMax
        end
    end
    fill = math.min(1, fill)
    return math.floor(fill * 100 + 0.5), n, cap, bytes, maxBytes
end

--- Whether a reload now would cost the player nothing.
-- @return boolean safe, string|nil the reason it is not
function Reminder:IsSafeMoment()
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    if UnitAffectingCombat and UnitAffectingCombat("player") then return false, "combat" end
    if UnitOnTaxi then
        local ok, onTaxi = pcall(UnitOnTaxi, "player")
        -- A state the client will not tell is treated as a taxi: wait.
        if not ok or (issecretvalue and issecretvalue(onTaxi)) or onTaxi then return false, "taxi" end
    end
    if self.loading then return false, "loading" end
    if IsInInstance then
        local ok, inInstance = pcall(IsInInstance)
        if not ok or (issecretvalue and issecretvalue(inInstance)) or inInstance then return false, "instance" end
    end
    if IsEncounterInProgress and IsEncounterInProgress() then return false, "encounter" end
    local secure = QR.SecureButtons
    if secure and secure.pendingReleases and #secure.pendingReleases > 0 then
        return false, "secure-pending"
    end
    return true, nil
end

local function SetLine(fs, text, color)
    fs:SetText(text or "")
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
end

--- Build the window once; the text is filled in by Populate on every show.
function Reminder:CreatePopup()
    if self.popup then return self.popup end
    local L = QR.L
    local frame = QR.CreateStandardWindow({
        name = "QuickRouteSaveReminder",
        title = L["SAVE_REMINDER_TITLE"],
        width = REMINDER_WIDTH,
        height = 200,
        defaultPoint = "TOP",
        defaultY = -120,
        onClose = function() Reminder:Close("close") end,
        -- ESC hides the window without the close button: the interval counts
        -- from that close too. (Combat hides it as well; OnCombatEnter marks
        -- it owed again after the hide.)
        onHide = function() Reminder.sinceLast = 0 end,
    })
    local inner = REMINDER_WIDTH - 2 * REMINDER_PAD
    frame.lines = {}
    for _, key in ipairs({ "active", "why", "unsaved", "fill", "fillDetail", "fullNote", "survey",
        "observations" }) do
        local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetWidth(inner)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        frame.lines[key] = fs
    end
    local barBg = frame:CreateTexture(nil, "ARTWORK")
    barBg:SetColorTexture(0.2, 0.2, 0.22, 1)
    barBg:SetSize(inner, REMINDER_BAR_HEIGHT)
    local bar = frame:CreateTexture(nil, "OVERLAY")
    bar:SetColorTexture(QR.Colors.BRAND_R, QR.Colors.BRAND_G, QR.Colors.BRAND_B, QR.Colors.BRAND_A)
    bar:SetHeight(REMINDER_BAR_HEIGHT)
    frame.barBg, frame.bar = barBg, bar

    local reload = QR.CreateModernButton(frame, 130, 22)
    reload:SetText(L["SAVE_REMINDER_RELOAD"])
    reload:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Reminder:OnReloadClick()
    end)
    local close = QR.CreateModernButton(frame, 100, 22)
    close:SetText(L["SAVE_REMINDER_CLOSE"])
    close:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE)
        Reminder:Close("close")
    end)
    frame.reloadButton, frame.dismissButton = reload, close

    -- Hovering or dragging is interaction: the timeout waits for it.
    if frame.HookScript then
        frame:HookScript("OnEnter", function() frame.hovered = true end)
        frame:HookScript("OnLeave", function() frame.hovered = false end)
    end
    frame:SetScript("OnUpdate", function(self, elapsed)
        if self.hovered or (self.IsMouseOver and self:IsMouseOver()) then return end
        self.shownFor = (self.shownFor or 0) + elapsed
        if self.shownFor >= Reminder:TimeoutSeconds() then
            Reminder:Close("timeout")
        end
    end)
    self.popup = frame
    return frame
end

--- Fill the window with the current counts and size it to its text.
function Reminder:Populate()
    local frame = self:CreatePopup()
    local L = QR.L
    local db = QR.db or {}
    local names = {}
    if db.diagnosticTrace == true then names[#names + 1] = L["SAVE_REMINDER_TRACE_NAME"] end
    if db.zoneSurveyEnabled == true then names[#names + 1] = L["SAVE_REMINDER_SURVEY_NAME"] end
    if db.dataCollection == true then names[#names + 1] = L["SAVE_REMINDER_OBSERVATIONS_NAME"] end
    local total, _, _, crossings, observations = self:Unsaved()
    local lines = frame.lines
    frame.titleText:SetText(L["SAVE_REMINDER_TITLE"])
    SetLine(lines.active, string_format(L["SAVE_REMINDER_ACTIVE"], table_concat(names, " + ")))
    SetLine(lines.why, L["SAVE_REMINDER_WHY"], { 0.8, 0.8, 0.8 })
    SetLine(lines.unsaved, string_format(L["SAVE_REMINDER_UNSAVED"], total), { 1, 0.82, 0 })

    local showTrace = db.diagnosticTrace == true
    local percent, n, cap, bytes, maxBytes = self:TraceFill()
    SetLine(lines.fill, showTrace and string_format(L["SAVE_REMINDER_TRACE_FILL"], percent) or "")
    SetLine(lines.fillDetail, showTrace and string_format(L["SAVE_REMINDER_TRACE_FILL_DETAIL"],
        n, cap, math.floor(bytes / 1024 + 0.5), math.floor(maxBytes / 1024 + 0.5))
        or "", { 0.8, 0.8, 0.8 })
    SetLine(lines.fullNote, showTrace and L["SAVE_REMINDER_TRACE_FULL_NOTE"] or "", { 0.8, 0.8, 0.8 })
    SetLine(lines.survey, db.zoneSurveyEnabled == true
        and string_format(L["SAVE_REMINDER_SURVEY_NEW"], crossings) or "")
    SetLine(lines.observations, db.dataCollection == true
        and string_format(L["SAVE_REMINDER_OBSERVATIONS_NEW"], observations) or "")

    -- Stack the lines from the top; empty ones take no room.
    local inner = REMINDER_WIDTH - 2 * REMINDER_PAD
    local y = -36
    local order = { "active", "why", "unsaved", "fill", "bar", "fillDetail", "fullNote", "survey",
        "observations" }
    for _, key in ipairs(order) do
        if key == "bar" then
            frame.barBg:ClearAllPoints()
            frame.bar:ClearAllPoints()
            frame.barBg:SetShown(showTrace)
            frame.bar:SetShown(showTrace)
            if showTrace then
                frame.barBg:SetPoint("TOPLEFT", frame, "TOPLEFT", REMINDER_PAD, y)
                frame.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", REMINDER_PAD, y)
                frame.barWidth = math.max(1, inner * percent / 100)
                frame.bar:SetWidth(frame.barWidth)
                y = y - REMINDER_BAR_HEIGHT - 4
            end
        else
            local fs = lines[key]
            fs:ClearAllPoints()
            local text = fs:GetText() or ""
            fs:SetShown(text ~= "")
            if text ~= "" then
                fs:SetPoint("TOPLEFT", frame, "TOPLEFT", REMINDER_PAD, y)
                y = y - (fs:GetStringHeight() or 12) - 4
            end
        end
    end
    -- Buttons sized to their label, so a long translation is not cut.
    local reload, close = frame.reloadButton, frame.dismissButton
    for _, button in ipairs({ reload, close }) do
        local label = button.GetFontString and button:GetFontString()
        local width = label and label.GetStringWidth and label:GetStringWidth() or 0
        button:SetWidth(math.max(100, width + 24))
    end
    y = y - 6
    reload:ClearAllPoints()
    reload:SetPoint("TOPLEFT", frame, "TOPLEFT", REMINDER_PAD, y)
    close:ClearAllPoints()
    close:SetPoint("LEFT", reload, "RIGHT", 8, 0)
    frame:SetHeight(-y + 22 + REMINDER_PAD)
    return frame
end

function Reminder:ShowPopup()
    local frame = self:Populate()
    frame.shownFor = 0
    frame.hovered = false
    frame:Show()
    local _, trace, captures, crossings, observations = self:Unsaved()
    Diagnostics:Trace("reminder", "save reminder shown",
        { trace = trace, captures = captures, crossings = crossings, observations = observations })
end

--- Close or time out: the next reminder comes a full interval later.
function Reminder:Close(reason)
    if self.popup then self.popup:Hide() end
    self.sinceLast = 0
    self.due = false
    Diagnostics:Trace("reminder", "save reminder " .. tostring(reason))
end

--- The reload button. A hardware click, so the reload is allowed; combat is
-- checked again because the window may have stayed open into a fight.
function Reminder:OnReloadClick()
    if (InCombatLockdown and InCombatLockdown())
        or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        QR:Print(QR.L["SAVE_REMINDER_IN_COMBAT"])
        return false
    end
    local reload = (C_UI and C_UI.Reload) or ReloadUI
    if not reload then return false end
    Diagnostics:Trace("reminder", "save reminder: reload")
    reload()
    return true
end

--- Show the reminder if it is due, something is unsaved and the moment is safe.
-- @return boolean shown, string|nil why not
function Reminder:Check()
    if not self:Active() then return false, "inactive" end
    if self.popup and self.popup:IsShown() then return false, "shown" end
    if not self.due and self.sinceLast < self:IntervalSeconds() then return false, "not-due" end
    if self:Unsaved() <= 0 then return false, "nothing-unsaved" end
    local safe, why = self:IsSafeMoment()
    if not safe then
        self.due = true
        return false, why
    end
    self.due = false
    self.sinceLast = 0
    self:ShowPopup()
    return true
end

function Reminder:OnTick(elapsed)
    if not self:Active() then return end
    self.sinceLast = self.sinceLast + elapsed
    self.checkElapsed = self.checkElapsed + elapsed
    if self.checkElapsed < Diagnostics.REMINDER_CHECK_SECONDS then return end
    self.checkElapsed = 0
    self:Check()
end

function Reminder:Initialize()
    if self.ticker or not CreateFrame then return end
    local ticker = CreateFrame("Frame")
    ticker:SetScript("OnUpdate", function(_, elapsed) Reminder:OnTick(elapsed) end)
    for _, event in ipairs({ "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED",
        "PLAYER_CONTROL_GAINED", "ZONE_CHANGED_NEW_AREA" }) do
        pcall(ticker.RegisterEvent, ticker, event)
    end
    ticker:SetScript("OnEvent", function(_, event)
        if event == "LOADING_SCREEN_ENABLED" then
            Reminder.loading = true
            return
        end
        if event == "LOADING_SCREEN_DISABLED" then Reminder.loading = false end
        if Reminder.due then Reminder:Check() end
    end)
    self.ticker = ticker
    self:Refresh()
    if QR.RegisterCombatCallback then
        QR:RegisterCombatCallback(function() Reminder:OnCombatEnter() end,
            function() Reminder:OnCombatLeave() end)
    end
end

--- Show the ticker only while reminders apply, so its OnUpdate does not run
-- every frame for a player who records nothing. Called on load and whenever
-- the trace, the survey, the observations or the reminder setting changes.
function Reminder:Refresh()
    if not self.ticker then return end
    if self:Active() then self.ticker:Show() else self.ticker:Hide() end
end

--- Never on screen in a fight; owed again once it ends.
function Reminder:OnCombatEnter()
    if self.popup and self.popup:IsShown() then
        self.popup:Hide()
        self.due = true
    end
end

function Reminder:OnCombatLeave()
    if self.due then self:Check() end
end

SLASH_QRDIAG1 = "/qrdiag"
SlashCmdList["QRDIAG"] = function(msg)
    local cmd = msg and msg:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    if cmd == "clear" then
        Diagnostics:Clear()
        QR:Print("Diagnostics cleared.")
        return
    end
    local report = Diagnostics:Render()
    QR:Print(string_format("Diagnostics: %d error(s), %d rebuild(s).",
        #((QR.db and QR.db.errors) or {}), #((QR.db and QR.db.refreshes) or {})))
    if QR.UI and QR.UI.CopyDebugToClipboard then
        QR.UI:CopyDebugToClipboard()
        if QR.UI.copyFrame and QR.UI.copyFrame.editBox then
            QR.UI.copyFrame.editBox:SetText(report)
            QR.UI.copyFrame.editBox:HighlightText()
        end
    end
end
