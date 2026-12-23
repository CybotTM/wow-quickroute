-- Defaults.lua
-- Centralized SavedVariables defaults, bounds, choices, and DB v2 migration helpers.
local ADDON_NAME, QR = ...

QR.DB_VERSION = 2

QR.DEFAULTS = {
    -- Core HUD & Routing
    showMinimap = true,
    considerCooldowns = true,
    waypointPriority = "mappin",      -- "mappin", "quest", "tomtom"
    autoWaypoint = false,             -- Auto-set TomTom/native waypoint for first route step
    autoDestination = true,           -- Auto-show Live Travel Strip on cross-zone tracking change
    maxCooldownHours = 24,            -- Max cooldown filter (24 = no limit)
    loadingScreenTime = 5,            -- Loading screen time in seconds
    windowScale = 1.0,                -- Window scale (0.75 - 1.5)
    routeViewMode = "compact",        -- "compact" (Live Travel Strip) or "window" (Route Drawer)

    -- Teleport Atlas
    atlasView = "tiles",              -- "tiles", "table", "journal"
    atlasFilter = "owned",            -- "owned", "uncollected", "all"
    atlasPinned = false,              -- Keep Atlas open after casting a ready teleport
    atlasFavorites = {},              -- [teleportKey] = true
    recentDestinations = {},          -- Array of recent destination records (capped)

    -- Legacy aliases kept in sync for SavedVariables / external compatibility
    availabilityFilter = "usable",    -- "usable", "obtainable", "all"
    groupByDestination = true,
    miniPanelView = "tiles",
    sidebarCollapsed = false,
    activeTab = "route",
    useIconButtons = false,

    -- Contextual Blizzard UI Integrations (opt-out toggles)
    showMapButton = true,             -- Circular teleport button + top-5 flyout on World Map
    mapClickModifier = "off",         -- "off", "shift-right", "alt-right", "ctrl-right"
    questButtonMode = "supertracked", -- "supertracked", "all", "off"
    showContextMenus = true,          -- Native Menu.ModifyMenu right-click entries
    showEJButton = true,              -- Adventure Guide Route + Hero's Path buttons
    showCurrencyButton = true,        -- Currency window "Route to vendor" button
    showDungeonOffer = true,          -- Premade Group dungeon travel toast

    -- Per-character & Diagnostic Stores
    multiRouteTrips = {},
    currencyVendors = {},
    hearthstoneBinds = {},
    diagnosticTrace = false,
    dataCollection = false,
    saveReminder = true,
    saveReminderMinutes = 20,
    saveReminderTimeout = 30,
}

QR.DB_RANGES = {
    windowScale = { 0.75, 1.5 },
    loadingScreenTime = { 0, 30 },
    maxCooldownHours = { 1, 24 },
    saveReminderMinutes = { 5, 120 },
    saveReminderTimeout = { 10, 120 },
}

QR.DB_CHOICES = {
    activeTab = { route = true, teleports = true },
    routeViewMode = { compact = true, window = true },
    waypointPriority = { mappin = true, quest = true, tomtom = true },
    atlasFilter = { owned = true, uncollected = true, all = true },
    atlasView = { tiles = true, table = true, journal = true },
    availabilityFilter = { all = true, usable = true, obtainable = true },
    miniPanelView = { tiles = true, table = true, journal = true },
    mapClickModifier = { off = true, ["shift-right"] = true, ["alt-right"] = true, ["ctrl-right"] = true },
    questButtonMode = { supertracked = true, all = true, off = true },
}

--- Convert legacy availabilityFilter value to v2 atlasFilter.
-- @param legacy string|nil
-- @return string "owned"|"uncollected"|"all"
function QR.LegacyFilterToAtlas(legacy)
    if legacy == "usable" or legacy == "ready" or legacy == "available" then
        return "owned"
    elseif legacy == "obtainable" then
        return "uncollected"
    elseif legacy == "all" then
        return "all"
    end
    return "owned"
end

--- Shared boundary validation helpers (WoW 12.0+ secret-value safe).
local type, floor, huge = type, math.floor, math.huge

function QR.IsPublicNumber(v)
    if type(v) ~= "number" then return false end
    if issecretvalue and issecretvalue(v) then return false end
    return v == v and v > -huge and v < huge
end

function QR.IsPublicPositiveInt(v)
    return QR.IsPublicNumber(v) and v > 0 and v == floor(v)
end

function QR.IsPublicString(v)
    if type(v) ~= "string" then return false end
    return not (issecretvalue and issecretvalue(v))
end

function QR.IsPublicBoolean(v)
    if type(v) ~= "boolean" then return false end
    return not (issecretvalue and issecretvalue(v))
end

function QR.EscapeUI(str)
    if not QR.IsPublicString(str) then return "" end
    return (str:gsub("|", "||"))
end

--- Append a pre-click 2-click warning when an equippable teleport item is not yet worn.
function QR.AddEquippableTooltipHint(tooltip, id)
    if not tooltip or not QR.IsPublicPositiveInt(id) then return end
    local itemData = QR.TeleportItemsData and QR.TeleportItemsData[id]
    if not (itemData and itemData.equipSlot and _G.GetInventoryItemID) then return end
    local ok, worn = pcall(_G.GetInventoryItemID, "player", itemData.equipSlot)
    if ok and QR.IsPublicPositiveInt(worn) and worn == id then return end
    local msg = (QR.L and QR.L["EQUIP_TWO_CLICK_TT"])
        or "Requires 2 clicks (equips first, restores gear after teleport)"
    tooltip:AddLine(msg, 1, 0.82, 0.25, true)
end

--- Convert v2 atlasFilter value to legacy availabilityFilter.
-- @param atlasFilter string|nil
-- @return string "usable"|"obtainable"|"all"
function QR.AtlasFilterToLegacy(atlasFilter)
    if atlasFilter == "uncollected" then
        return "obtainable"
    elseif atlasFilter == "all" then
        return "all"
    end
    return "usable"
end
