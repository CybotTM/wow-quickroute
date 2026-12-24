-- DestinationSearch.lua
-- Unified search box + dropdown for routing to waypoints, cities, and dungeons.
local ADDON_NAME, QR = ...

local pairs, ipairs, type, tostring = pairs, ipairs, type, tostring
local string_format = string.format
local string_lower = string.lower
local string_find = string.find
local table_insert, table_sort = table.insert, table.sort
local table_remove = table.remove
local math_max, math_floor, math_ceil = math.max, math.floor, math.ceil
local CreateFrame = CreateFrame
local BackdropTemplateMixin = _G.BackdropTemplateMixin
local InCombatLockdown = InCombatLockdown
local debugprofilestop = _G.debugprofilestop

QR.DestinationSearch = {
    frame = nil,
    searchBox = nil,
    isShowing = false,
    activeTab = "all",
    selectedIndex = nil,
    rows = {},
    rowPool = {},   -- every row ever created, for teardown
    freeRows = {},  -- stack of rows ready to hand out
    collapsedSections = {},
}

local DS = QR.DestinationSearch
local L

-- Constants
local DROPDOWN_WIDTH = 420
local POPOVER_MAX_HEIGHT = 436
local ROW_HEIGHT = 24
local HEADER_HEIGHT = 24
local PADDING = 10
local HEADER_AREA_H = 54
local QUICK_SERVICES_H = 50
local FOOTER_H = 24
local MAX_RECENT = 6
local MAX_VISIBLE_ROWS = 14

-- Hidden container for recycled frames
local recycleContainer = CreateFrame("Frame")
recycleContainer:Hide()

-- ATT exposes existing ID indexes, not a free-text search API. Inspect only
-- cached names on explicit searches; never build/traverse its database tree or
-- request uncached item/tooltip data. Work and retained results are bounded.
local ATT_KEYS_PER_FRAME, ATT_KEYS_PER_QUERY, ATT_RESULTS_LIMIT = 200, 40000, 20
local ATT_SOURCES_PER_QUERY = 80

local function PublicValue(value, kind)
    return not (issecretvalue and issecretvalue(value)) and type(value) == kind
end

local function PublicID(value)
    return PublicValue(value, "number") and value > 0 and value < 2147483648 and value % 1 == 0
end

local function DisplayText(value)
    if not PublicValue(value, "string") then return nil end
    return (value:sub(1, 180):gsub("|", "||"))
end

local function ATTProvider()
    local att = _G.AllTheThings or _G.ATTC
    if PublicValue(att, "table") and type(rawget(att, "GetRawFieldContainer")) == "function"
        and QR.TeleportPanel and type(QR.TeleportPanel.GetATTSourceLocation) == "function" then return att end
end

local function CachedItemName(id)
    if not (C_Item and C_Item.IsItemDataCachedByID and C_Item.GetItemNameByID) then return nil end
    local ok, cached = pcall(C_Item.IsItemDataCachedByID, id)
    if not ok or not PublicValue(cached, "boolean") or not cached then return nil end
    local success, name = pcall(C_Item.GetItemNameByID, id)
    if success and PublicValue(name, "string") then return name end
end

local function ValidATTLocation(point)
    return PublicValue(point, "table") and PublicID(point.mapID)
        and PublicValue(point.x, "number") and point.x >= 0 and point.x <= 1
        and PublicValue(point.y, "number") and point.y >= 0 and point.y <= 1
        and PublicValue(point.attSourceNode, "table") and PublicID(point.sourceID)
end

function DS:CancelATTSearch()
    self._attSearch = nil -- Pending callbacks retain at most one bounded query until their next frame.
end

--- Start or reuse an explicit query against ATT's already-built flat indexes.
function DS:StartATTSearch(query, catalogResults)
    local att = ATTProvider()
    if self._currencyOnly or not self.isShowing or InCombatLockdown() or not att
        or not PublicValue(query, "string") or #query < 2 or #query > 200 then
        self:CancelATTSearch()
        return
    end
    if self._attSearch and self._attSearch.query == query and self._attSearch.provider == att then return end
    self:CancelATTSearch()
    local okItems, items = pcall(att.GetRawFieldContainer, "itemID")
    local okNPCs, npcs = pcall(att.GetRawFieldContainer, "npcID")
    if not okItems or not PublicValue(items, "table") then items = nil end
    if not okNPCs or not PublicValue(npcs, "table") then npcs = nil end
    if not items and not npcs then return end
    local names = rawget(att, "NPCNameFromID")
    if not PublicValue(names, "table") then names = nil end
    local state = { query = query, provider = att, results = {}, seen = {}, searching = true,
        scanned = 0, sourceChecks = 0, stage = 1, direct = {}, directIndex = 1, nextRefresh = 0 }
    self._attSearch = state
    local queryLower = string_lower(query)
    local function direct(id, isNPC, name)
        local container
        if isNPC then container = npcs else container = items end
        if PublicID(id) and container and PublicValue(rawget(container, id), "table") then
            state.direct[#state.direct + 1] = {id = id, isNPC = isNPC, name = name}
        end
    end
    local itemID = tonumber(query:match("item:(%d+)"))
    local numericID = tonumber(query:match("^%s*(%d+)%s*$"))
    if itemID or numericID then
        direct(itemID or numericID, false, CachedItemName(itemID or numericID))
        if numericID then direct(numericID, true, names and rawget(names, numericID)) end
    elseif C_Item and C_Item.GetItemInfo then
        -- One exact-name lookup, before unordered indexes: a cached item name
        -- or pasted link remains usable even when the broad scan is truncated.
        local success, name, link = pcall(C_Item.GetItemInfo, query)
        if success and PublicValue(link, "string") and #link <= 2048 then
            direct(tonumber(link:match("item:(%d+)")), false, name)
        end
    end
    -- Existing catalogue matches are also bounded (40). Resolve their NPC IDs
    -- directly so an exact vendor name does not depend on ATT index ordering.
    for index = 1, math.min(type(catalogResults) == "table" and #catalogResults or 0, 40) do
        local entry = catalogResults[index]
        direct(entry.npcID, true, entry.name)
    end
    local function active()
        return self._attSearch == state and self.isShowing and not self._currencyOnly
            and not InCombatLockdown() and ATTProvider() == att
    end
    local function add(id, isNPC, name)
        local key = (isNPC and "npc:" or "item:") .. id
        if state.seen[key] then return end
        if state.sourceChecks >= ATT_SOURCES_PER_QUERY then
            state.limited, state.searching = true, false
            return
        end
        state.sourceChecks = state.sourceChecks + 1
        state.seen[key] = true
        local entry = {id = id, isNPC = isNPC == true}
        local success, point = pcall(QR.TeleportPanel.GetATTSourceLocation, QR.TeleportPanel, entry)
        if not success or not ValidATTLocation(point) then return end
        local sourceName = DisplayText(point.name) or tostring(point.sourceID)
        local title = DisplayText(name) or tostring(id)
        state.results[#state.results + 1] = {
            name = isNPC and sourceName or (title .. " - " .. sourceName),
            mapID = point.mapID, x = point.x, y = point.y, npcID = point.npcID, questID = point.questID,
            source = "ATT", attQuery = query, attEntry = entry, attProvider = att, attSourceNode = point.attSourceNode,
            attSourceID = point.sourceID, attSourceKind = point.sourceKind,
            attPurchaseRequirement = point.purchaseRequirements ~= nil and point.purchaseAvailable ~= true,
            tag = isNPC and QR.L["ATT_SEARCH_NPC"] or sourceName,
            attDescription = not isNPC and string_format(QR.L["ATT_SEARCH_ITEM_SOURCE"], title) or nil,
        }
    end
    local function step()
        if not active() then
            if self._attSearch == state then self:CancelATTSearch() end
            return
        end
        local before = #state.results
        local candidate = state.direct[state.directIndex]
        if candidate then
            state.directIndex = state.directIndex + 1
            add(candidate.id, candidate.isNPC, candidate.name)
        else
            local started = debugprofilestop and debugprofilestop()
            for index = 1, ATT_KEYS_PER_FRAME do
                if state.scanned >= ATT_KEYS_PER_QUERY then state.limited = true; state.searching = false; break end
                local container
                if state.stage == 1 then container = names else container = items end
                if not container then
                    state.stage, state.cursor = state.stage + 1, nil
                    if state.stage > 2 then state.searching = false; break end
                else
                    -- ATT may update a cache between frames. A removed cursor
                    -- ends this partial scan safely instead of restarting it.
                    local success, id, value = pcall(next, container, state.cursor)
                    if not success then state.limited = true; state.searching = false; break end
                    if id == nil then
                        state.stage, state.cursor = state.stage + 1, nil
                        if state.stage > 2 then state.searching = false; break end
                    else
                        state.cursor, state.scanned = id, state.scanned + 1
                        if PublicID(id) then
                            local isNPC = state.stage == 1
                            local name
                            if isNPC then name = value else name = CachedItemName(id) end
                            if PublicValue(name, "string") and #name <= 600
                                and string_find(string_lower(name), queryLower, 1, true) then
                                add(id, isNPC, name)
                                break -- At most one source ancestry lookup per frame.
                            end
                        end
                    end
                end
                if started and index % 20 == 0 and debugprofilestop() - started >= 1.5 then break end
            end
        end
        if #state.results >= ATT_RESULTS_LIMIT then state.limited = true; state.searching = false end
        if not state.searching or (#state.results > before and GetTime() >= state.nextRefresh) then
            state.nextRefresh = GetTime() + 0.15
            self:RefreshDropdown(query)
        end
        if state.searching and active() then C_Timer.After(0, step) end
    end
    C_Timer.After(0, step)
end

-- How well a name answers a query. A lower rank is a better answer, so an exact
-- name and a name that starts with the query come before a name that merely
-- contains it somewhere. Sorting alphabetically alone put "Temple of the
-- Jade Serpent" above "Jade Forest" for the query "jade".
local RANK_EXACT, RANK_PREFIX, RANK_WORD, RANK_SUBSTRING, RANK_NONE = 1, 2, 3, 4, 5

local function MatchRank(name, queryLower)
    if queryLower == "" then return RANK_EXACT end
    if type(name) ~= "string" then return RANK_NONE end
    local lower = string_lower(name)
    if lower == queryLower then return RANK_EXACT end
    if string_find(lower, queryLower, 1, true) == 1 then return RANK_PREFIX end
    -- A query that starts a later word is still a name the player typed on
    -- purpose: "serpent" for "Temple of the Jade Serpent".
    if string_find(lower, " " .. queryLower, 1, true) then return RANK_WORD end
    if string_find(lower, queryLower, 1, true) then return RANK_SUBSTRING end
    return RANK_NONE
end

DS.MatchRank = MatchRank


-- Order by how well the name answers the query, then alphabetically so the
-- order is stable between keystrokes.
local function ByRelevance(queryLower)
    return function(a, b)
        local rankA, rankB = MatchRank(a.name, queryLower), MatchRank(b.name, queryLower)
        if rankA ~= rankB then return rankA < rankB end
        return a.name < b.name
    end
end

DS.ByRelevance = function(_, queryLower) return ByRelevance(queryLower) end

-- A search that matches at most this many currencies lists each one's vendors
-- under its "fastest to reach" row. More matches list the currencies alone:
-- every expansion reads all vendor locations of that currency, on every
-- debounced keystroke.
local MAX_EXPANDED_CURRENCIES = 3
-- Rows in the currency list at most, vendors included.
local MAX_CURRENCY_ROWS = 102

--- Append one row per vendor of `currencyID` to `list`, keeping the vendors
-- whose name or zone contains `filter` ("" keeps all). A row carries
-- vendorCurrencyID and vendorLocation and never currencyID: SelectResult
-- sends a currencyID row to the fastest-vendor search, not to this vendor.
-- @return boolean true when the list reached MAX_CURRENCY_ROWS
local function AppendVendorRows(list, currencyID, filter)
    for _, loc in ipairs(QR.ServiceRouter:GetCurrencyLocations(currencyID)) do
        local map = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(loc.mapID)
        local zoneName = map and map.name or tostring(loc.mapID)
        if filter == "" or string_find(string_lower(loc.name or ""), filter, 1, true)
            or string_find(string_lower(zoneName), filter, 1, true) then
            if #list >= MAX_CURRENCY_ROWS then return true end
            table_insert(list, {
                name = (loc.name or L["CURRENCY_VENDOR_KNOWN"]) .. " (" .. zoneName .. ")",
                mapID = loc.mapID, x = loc.x, y = loc.y, source = loc.source,
                reference = loc.reference,
                tag = loc.source == "merchant" and L["CURRENCY_VENDOR_OBSERVED_SHORT"] or L["CURRENCY_VENDOR_KNOWN"],
                vendorCurrencyID = currencyID, vendorLocation = loc,
            })
        end
    end
    return false
end

--- Collect all destination results, optionally filtered by search query
-- @param query string Search text (empty = all results)
-- @return table { waypoints = {}, quests = {}, cities = {}, dungeons = {}, services = {}, status = {} }
function DS:CollectResults(query)
    L = QR.L
    local queryLower = string_lower(query or "")
    local isSearching = queryLower ~= ""

    local results = {
        waypoints = {},
        quests = {},
        cities = {},
        dungeons = {},
        services = {},
        currencies = {},
        catalog = {},
        -- Why a search came back thin. An empty list can mean the query matched
        -- nothing, or that the catalogue the query was run against is not
        -- loaded, or that the client gave no localized names to match. They are
        -- different problems and the player can only act on the first.
        status = {
            query = query or "",
            -- Counted while the results are built, not derived from whether the
            -- API exists: on a live client the function is always there, so its
            -- presence could never explain a thin result.
            localizedNames = 0,
            unnamedMaps = 0,
            dungeonCatalogue = (QR.DungeonData and QR.DungeonData.numTiers or 0) > 0,
        },
    }

    local tab = self.activeTab or "all"
    local collectCities = not self._currencyOnly and (tab == "all" or tab == "cities")
    local collectDungeons = not self._currencyOnly and (tab == "all" or tab == "dungeons")
    local collectServices = not self._currencyOnly and (tab == "all" or tab == "services")
    local collectWaypointsQuests = not self._currencyOnly and (tab == "all" or tab == "cities")

    -- 1. Active Waypoints
    if collectWaypointsQuests and QR.WaypointIntegration then
        local ok, available = pcall(function()
            return QR.WaypointIntegration:GetAllAvailableWaypoints()
        end)
        if ok and available then
            for _, entry in ipairs(available) do
                if entry.waypoint then
                    local title = entry.waypoint.title or entry.label or "?"
                    if not isSearching or string_find(string_lower(title), queryLower, 1, true) then
                        table_insert(results.waypoints, {
                            name = title,
                            label = entry.label,
                            key = entry.key,
                            mapID = entry.waypoint.mapID,
                            x = entry.waypoint.x,
                            y = entry.waypoint.y,
                            source = entry.key,
                        })
                    end
                end
            end
        end
    end

    -- 1.5. Tracked Quests (watched but not super-tracked)
    -- Uses cached quest waypoints resolved once on dropdown open (see ResolveWatchedQuests)
    if collectWaypointsQuests and self._cachedWatchedQuests then
        for _, quest in ipairs(self._cachedWatchedQuests) do
            local title = quest.title or "?"
            local zoneName = quest.zoneName or ""
            if not isSearching
                or string_find(string_lower(title), queryLower, 1, true)
                or string_find(string_lower(zoneName), queryLower, 1, true) then
                table_insert(results.quests, {
                    name = title,
                    questID = quest.questID,
                    -- A quest that is no longer in the log is a known location,
                    -- not something this character can work on.
                    role = QR.TargetIdentity:QuestRole(quest.questID),
                    mapID = quest.mapID,
                    x = quest.x,
                    y = quest.y,
                    tag = zoneName ~= "" and ("|cFF88CC88" .. zoneName .. "|r") or "",
                })
            end
        end
    end

    -- 2. Cities (filtered by player faction)
    local playerFaction = QR.PlayerInfo and QR.PlayerInfo:GetFaction() or "Alliance"
    local cities = QR.CAPITAL_CITIES
    if collectCities and cities then
        local cityList = {}
        for englishName, data in pairs(cities) do
            if data.faction == "both" or data.faction == playerFaction then
                -- Use localized city name from WoW API
                local displayName = englishName
                if data.mapID and C_Map and C_Map.GetMapInfo then
                    local mapInfo = C_Map.GetMapInfo(data.mapID)
                    if mapInfo and mapInfo.name then
                        displayName = mapInfo.name
                        results.status.localizedNames = results.status.localizedNames + 1
                    else
                        results.status.unnamedMaps = results.status.unnamedMaps + 1
                    end
                else
                    results.status.unnamedMaps = results.status.unnamedMaps + 1
                end
                -- Get continent/region as tag (localized via C_Map.GetMapInfo)
                local regionTag = ""
                local continentKey
                if QR.GetContinentForZone and QR.Continents then
                    continentKey = QR.GetContinentForZone(data.mapID)
                    if continentKey and QR.Continents[continentKey] then
                        local cData = QR.Continents[continentKey]
                        -- Prefer localized continent name from WoW API
                        if cData.continentMapID and C_Map and C_Map.GetMapInfo then
                            local cInfo = C_Map.GetMapInfo(cData.continentMapID)
                            if cInfo and cInfo.name then
                                regionTag = cInfo.name
                            end
                        end
                        -- Fallback to English name from data table
                        if regionTag == "" then
                            regionTag = cData.name or ""
                        end
                    end
                end
                -- Disambiguate cities with same localized name (e.g. two "Dalaran")
                -- by appending the continent if the English key had a parenthetical
                local paren = englishName:match("%b()")
                if paren and regionTag ~= "" then
                    displayName = displayName .. " (" .. regionTag .. ")"
                end
                -- Search matches both localized and English name
                if not isSearching
                    or string_find(string_lower(displayName), queryLower, 1, true)
                    or string_find(string_lower(englishName), queryLower, 1, true)
                    or string_find(string_lower(regionTag), queryLower, 1, true) then
                    table_insert(cityList, {
                        name = displayName,
                        role = QR.TargetIdentity.ROLE.HUB,
                        mapID = data.mapID,
                        x = data.x,
                        y = data.y,
                        faction = data.faction,
                        tag = "|cFF88CC88" .. regionTag .. "|r",
                    })
                end
            end
        end
        table_sort(cityList, ByRelevance(queryLower))
        results.cities = cityList
    end

    -- 3. Dungeons & Raids (from DungeonData, grouped by tier)
    local DD = QR.DungeonData
    if collectDungeons and DD then
        local listed = {}
        for tier = DD.numTiers, 1, -1 do
            local tierName = DD:GetTierName(tier) or string_format("Tier %d", tier)
            local tierInstances = DD.byTier[tier] or {}

            local matchingInstances = {}
            for _, instanceID in ipairs(tierInstances) do
                local inst = DD.instances[instanceID]
                if inst and inst.name then
                    listed[instanceID] = true
                    if not isSearching or string_find(string_lower(inst.name), queryLower, 1, true) then
                        table_insert(matchingInstances, {
                            name = inst.name,
                            role = QR.TargetIdentity.ROLE.ENTRANCE,
                            isRaid = inst.isRaid,
                            zoneMapID = inst.zoneMapID,
                            x = inst.x,
                            y = inst.y,
                        })
                    end
                end
            end

            local byRelevance = ByRelevance(queryLower)
            table_sort(matchingInstances, function(a, b)
                local rankA, rankB = MatchRank(a.name, queryLower), MatchRank(b.name, queryLower)
                if rankA ~= rankB then return rankA < rankB end
                if a.isRaid ~= b.isRaid then return not a.isRaid end
                return byRelevance(a, b)
            end)

            if #matchingInstances > 0 or not isSearching then
                table_insert(results.dungeons, {
                    tierName = tierName,
                    tierIndex = tier,
                    instances = matchingInstances,
                })
            end
        end
        -- Static/API-only entrances remain searchable even while the Journal
        -- is unavailable or does not assign that instance to an expansion.
        local other = {}
        for instanceID, inst in pairs(DD.instances) do
            if not listed[instanceID] and inst.name and inst.zoneMapID and inst.x and inst.y
                and (not isSearching or string_find(string_lower(inst.name), queryLower, 1, true)) then
                table_insert(other, { name = inst.name, role = QR.TargetIdentity.ROLE.ENTRANCE, isRaid = inst.isRaid,
                    zoneMapID = inst.zoneMapID, x = inst.x, y = inst.y })
            end
        end
        if #other > 0 then
            table_sort(other, ByRelevance(queryLower))
            table_insert(results.dungeons, { tierName = L["DUNGEON_OTHER"], tierIndex = 0, instances = other })
        end
    end

    -- 4. Services (AH, Bank, Void Storage, Crafting Table)
    local SR = QR.ServiceRouter
    if collectServices and SR then
        local serviceTypes = SR:GetServiceTypes()
        for _, serviceType in ipairs(serviceTypes) do
            local serviceName = SR:GetServiceName(serviceType)
            -- Match by localized name or slash alias (e.g. "ah" matches "Auction House")
            local aliasMatch = false
            if isSearching and QR.ServiceTypes and QR.ServiceTypes[serviceType] then
                local alias = QR.ServiceTypes[serviceType].slashAlias
                if alias and string_find(alias, queryLower, 1, true) then
                    aliasMatch = true
                end
            end
            if not isSearching or aliasMatch or string_find(string_lower(serviceName), queryLower, 1, true) then
                local locations = SR:GetLocations(serviceType)
                if #locations > 0 then
                    local locs = {}
                    for _, loc in ipairs(locations) do
                        table_insert(locs, {
                            name = SR:GetCityName(loc),
                            mapID = loc.mapID,
                            x = loc.x,
                            y = loc.y,
                            serviceType = serviceType,
                            serviceReference = loc,
                        })
                    end
                    -- Alphabetical, not by relevance: a service group is
                    -- matched on the service's name, and its locations are
                    -- never compared against the query at all. Ranking them by
                    -- it gave every location the same "no match" rank and then
                    -- sorted alphabetically anyway, so the two are
                    -- indistinguishable from outside and no test can tell them
                    -- apart. This says what is meant.
                    table_sort(locs, function(a, b) return a.name < b.name end)
                    table_insert(results.services, {
                        serviceType = serviceType,
                        serviceName = serviceName,
                        locations = locs,
                    })
                end
            end
        end
    end

    if (self._currencyOnly or tab == "all" or tab == "services") and SR and SR.GetKnownCurrencies then
        for _, currency in ipairs(SR:GetKnownCurrencies(isSearching or self._currencyOnly)) do
            if not isSearching or string_find(string_lower(currency.name), queryLower, 1, true)
                or tostring(currency.currencyID) == queryLower then
                table_insert(results.currencies, {
                    name = self._currencyOnly and currency.name or string_format(L["CURRENCY_VENDOR_NEAREST"], currency.name),
                    currencyID = currency.currencyID,
                    selectCurrency = self._currencyOnly,
                    tag = currency.quantity and tostring(currency.quantity) or "",
                })
            end
        end
        -- A search for a currency is a search for the places that take it:
        -- each matched currency's vendors follow its "fastest to reach" row.
        local matchedCurrencies = results.currencies
        if isSearching and not self._currencyOnly and #matchedCurrencies <= MAX_EXPANDED_CURRENCIES then
            local expanded = {}
            for _, currency in ipairs(matchedCurrencies) do
                table_insert(expanded, currency)
                if AppendVendorRows(expanded, currency.currencyID, "") then
                    results.catalogMore = true
                    break
                end
            end
            results.currencies = expanded
        end
    end

    if QR.Catalog and not self._currencyOnly and (tab == "all" or tab == "cities") then
        local mapID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
        if not mapID and C_Map and C_Map.GetBestMapForUnit then mapID = C_Map.GetBestMapForUnit("player") end
        local entries, more = QR.Catalog:Search(query, mapID, 40)
        for _, entry in ipairs(entries) do
            table_insert(results.catalog, {
                name = QR.Catalog:GetDisplayName(entry), mapID = entry.mapID, x = entry.x, y = entry.y,
                questID = entry.questID, npcID = entry.npcID, source = "catalogue", reference = entry,
                tag = L[entry.role == "giver" and "CATALOG_GIVER" or entry.questID and "CATALOG_REFERENCE" or "CATALOG_NPC"],
            })
        end
        -- A cut vendor list above keeps its "more matches" line.
        results.catalogMore = results.catalogMore or more
    end

    -- Every countable row, not the groups they are nested in: services arrive
    -- as one group per service type, so counting groups understated a service
    -- query by the number of places it actually offers.
    local matched = #results.cities + #results.waypoints + #results.quests
        + #results.currencies + #results.catalog
    for _, tier in ipairs(results.dungeons) do matched = matched + #tier.instances end
    for _, group in ipairs(results.services) do
        matched = matched + #(group.locations or group.entries or {})
    end
    results.status.matched = matched
    return results
end

function DS:Initialize()
    L = QR.L
    self:RegisterCombat()
    QR:Debug("DestinationSearch initialized")
end

function DS:RegisterCombat()
    QR:RegisterCombatCallback(
        function() DS:HideDropdown() end,
        nil
    )
end

function DS:HideDropdown()
    self:CancelATTSearch()
    if self._searchTimer then self._searchTimer:Cancel(); self._searchTimer = nil end
    if self.frame then
        if self.frame.hoverHighlight then self.frame.hoverHighlight:Hide() end
        self.frame:Hide()
    end
    self.isShowing = false
    self.selectedIndex = nil
    self._cachedWatchedQuests = nil -- clear stale quest data
    self._currencyOnly = nil
    self._selectedCurrencyID = nil
end

local function RecordRecentDestination(entry)
    if not (QR.db and entry and QR.IsPublicString(entry.name) and entry.name ~= "") then return end
    local mapID = entry.mapID or entry.zoneMapID
    if not QR.IsPublicPositiveInt(mapID) then return end
    if type(QR.db.recentDestinations) ~= "table" then
        QR.db.recentDestinations = {}
    end
    local list = QR.db.recentDestinations
    for i = #list, 1, -1 do
        local item = list[i]
        if type(item) ~= "table" or (item.name == entry.name and item.mapID == mapID) then
            table_remove(list, i)
        end
    end
    table_insert(list, 1, {
        name = entry.name,
        mapID = mapID,
        x = entry.x,
        y = entry.y,
        tag = QR.IsPublicString(entry.tag) and entry.tag or "",
    })
    while #list > MAX_RECENT do
        table_remove(list)
    end
end

local function MoveKeyboardSelection(delta)
    if not DS.rows or #DS.rows == 0 then return end
    local actionable = {}
    for _, row in ipairs(DS.rows) do
        if not row._isHeader and row._entryData and not row._entryData.informational then
            table_insert(actionable, row)
        end
    end
    if #actionable == 0 then return end
    local current = DS.selectedIndex or 0
    local nextIdx = current + delta
    if nextIdx < 1 then nextIdx = #actionable end
    if nextIdx > #actionable then nextIdx = 1 end
    DS.selectedIndex = nextIdx
    local target = actionable[nextIdx]
    if DS.frame and DS.frame.hoverHighlight and target then
        DS.frame.hoverHighlight:ClearAllPoints()
        DS.frame.hoverHighlight:SetAllPoints(target)
        DS.frame.hoverHighlight:Show()
    end
    local sf = DS.frame and DS.frame.scrollFrame
    if target and sf and sf.GetVerticalScroll and sf.SetVerticalScroll and sf.GetHeight and target.GetTop then
        local sfTop = sf:GetTop()
        local sfBottom = sf:GetBottom()
        local rowTop = target:GetTop()
        local rowBottom = target:GetBottom()
        if sfTop and sfBottom and rowTop and rowBottom then
            local curScroll = sf:GetVerticalScroll() or 0
            local maxScroll = (sf.GetVerticalScrollRange and sf:GetVerticalScrollRange()) or 99999
            if rowTop > sfTop then
                sf:SetVerticalScroll(math_max(0, curScroll - (rowTop - sfTop)))
            elseif rowBottom < sfBottom then
                local nextScroll = curScroll + (sfBottom - rowBottom)
                if nextScroll > maxScroll then nextScroll = maxScroll end
                sf:SetVerticalScroll(math_max(0, nextScroll))
            end
        end
    end
end

local function ActivateKeyboardSelection()
    if not DS.rows or #DS.rows == 0 then return end
    local actionable = {}
    for _, row in ipairs(DS.rows) do
        if not row._isHeader and row._entryData and not row._entryData.informational then
            table_insert(actionable, row)
        end
    end
    local idx = DS.selectedIndex or 1
    local target = actionable[idx]
    if target and target.GetScript and target:GetScript("OnClick") then
        target:GetScript("OnClick")(target)
    end
end

-------------------------------------------------------------------------------
-- Frame Creation (Wayfinder Spotlight Popover)
-------------------------------------------------------------------------------

local TABS = {
    { key = "all",      labelKey = "WAYFINDER_TAB_ALL",      fallback = "All" },
    { key = "cities",   labelKey = "WAYFINDER_TAB_CITIES",   fallback = "Cities & Zones" },
    { key = "dungeons", labelKey = "WAYFINDER_TAB_DUNGEONS", fallback = "Dungeons & Raids" },
    { key = "services", labelKey = "WAYFINDER_TAB_SERVICES", fallback = "Services" },
}

local QUICK_SERVICES = {
    { serviceType = "AUCTION_HOUSE",  labelKey = "SERVICE_AUCTION_HOUSE",  fallback = "Auction House" },
    { serviceType = "BANK",           labelKey = "SERVICE_BANK",           fallback = "Bank" },
    { serviceType = "VOID_STORAGE",   labelKey = "SERVICE_VOID_STORAGE",   fallback = "Void Storage" },
    { serviceType = "CRAFTING_TABLE", labelKey = "SERVICE_CRAFTING_TABLE", fallback = "Crafting Table" },
}

local function UpdateTabAppearance(frame)
    if not frame or not frame.tabButtons then return end
    for _, btn in ipairs(frame.tabButtons) do
        local active = (DS.activeTab == btn._tabKey)
        if btn.bg then
            btn.bg:SetColorTexture(
                active and 0.72 or 0.12,
                active and 0.56 or 0.10,
                active and 0.18 or 0.08,
                active and 0.94 or 0.92
            )
        end
        if btn.SetBackdropBorderColor then
            if active then
                btn:SetBackdropBorderColor(0.95, 0.80, 0.35, 1.0)
            else
                btn:SetBackdropBorderColor(0.42, 0.36, 0.24, 0.75)
            end
        end
        if btn.label then
            if active then
                btn.label:SetTextColor(0.10, 0.08, 0.05, 1)
            else
                btn.label:SetTextColor(0.88, 0.85, 0.78, 1)
            end
        end
    end
end

--- Create the Wayfinder Spotlight popover frame.
-- @return Frame The popover frame
function DS:CreateDropdown()
    if self.frame then return self.frame end

    L = QR.L or {}
    local frame
    if QR.Chrome and QR.Chrome.CreateBezelPopover then
        frame = QR.Chrome.CreateBezelPopover({
            name = "QRDestSearchDropdown",
            width = DROPDOWN_WIDTH,
            height = POPOVER_MAX_HEIGHT,
            frameStrata = "DIALOG",
            movable = false,
            unmanaged = false,
        })
    else
        frame = CreateFrame("Frame", "QRDestSearchDropdown", UIParent, "BackdropTemplate")
        frame:SetSize(DROPDOWN_WIDTH, POPOVER_MAX_HEIGHT)
        frame:SetFrameStrata("DIALOG")
        frame:SetClampedToScreen(true)
        table_insert(UISpecialFrames, "QRDestSearchDropdown")
    end

    -- Top SearchBox (always HookScript on SearchBoxTemplate to keep XML clear/placeholder)
    local searchBox
    if QR.Chrome and QR.Chrome.CreateSearchBox then
        searchBox = QR.Chrome.CreateSearchBox(frame, DROPDOWN_WIDTH - PADDING * 2 - 4, 22,
            L["DEST_SEARCH_PLACEHOLDER"] or "Search cities, dungeons, quests, or services...")
    else
        searchBox = CreateFrame("EditBox", "QRWayfinderSearchBox", frame, "InputBoxTemplate")
        searchBox:SetSize(DROPDOWN_WIDTH - PADDING * 2 - 4, 22)
        searchBox:SetAutoFocus(false)
    end
    searchBox:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING + 2, -PADDING)
    searchBox:HookScript("OnTextChanged", function(box)
        DS:OnSearchTextChanged(box:GetText() or "")
    end)
    searchBox:HookScript("OnEscapePressed", function(box)
        box:ClearFocus()
        DS:HideDropdown()
    end)
    searchBox:HookScript("OnEnterPressed", function(box)
        box:ClearFocus()
        ActivateKeyboardSelection()
    end)
    if searchBox.HookScript then
        pcall(searchBox.HookScript, searchBox, "OnKeyDown", function(_, key)
            if key == "DOWN" then
                MoveKeyboardSelection(1)
            elseif key == "UP" then
                MoveKeyboardSelection(-1)
            end
        end)
    end
    frame.searchBox = searchBox
    self.searchBox = searchBox

    -- 4-Tab Bar directly below search box (proportional widths so longer locales never collide)
    frame.tabButtons = {}
    local tabGap = 4
    local availTabW = DROPDOWN_WIDTH - PADDING * 2 - (#TABS - 1) * tabGap
    local tabTmpl = BackdropTemplateMixin and "BackdropTemplate" or nil
    local natWidths = {}
    local sumNatW = 0
    for i, tab in ipairs(TABS) do
        local btn = CreateFrame("Button", nil, frame, tabTmpl)
        if btn.SetBackdrop then
            btn:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8x8",
                edgeFile = "Interface\\Buttons\\WHITE8x8",
                edgeSize = 1,
                insets = { left = 1, right = 1, top = 1, bottom = 1 },
            })
            btn:SetBackdropColor(0, 0, 0, 0)
            btn:SetBackdropBorderColor(0.42, 0.36, 0.24, 0.75)
        end
        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        btn.bg:SetPoint("TOPLEFT", 1, -1)
        btn.bg:SetPoint("BOTTOMRIGHT", -1, 1)
        btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        btn.label:SetPoint("CENTER")
        btn.label:SetWordWrap(false)
        local text = L[tab.labelKey] or tab.fallback
        btn.label:SetText(text)
        local _, charCount = tostring(text):gsub("[^\128-\191]", "")
        local strW = (btn.label.GetStringWidth and btn.label:GetStringWidth()) or 0
        local natW = math_max(40, math_ceil(math_max(strW, charCount * 6.5)) + 14)
        natWidths[i] = natW
        sumNatW = sumNatW + natW
        btn._tabKey = tab.key
        btn:SetScript("OnClick", function()
            if QR.PlayUISound and SOUNDKIT then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            DS.activeTab = tab.key
            UpdateTabAppearance(frame)
            DS:RefreshDropdown(DS._lastQuery or "")
        end)
        frame.tabButtons[i] = btn
    end
    local tabX = PADDING
    local extraPerTab = (sumNatW <= availTabW) and ((availTabW - sumNatW) / #TABS) or 0
    for i, btn in ipairs(frame.tabButtons) do
        local w
        if i == #frame.tabButtons then
            w = (PADDING + availTabW) - tabX
        elseif sumNatW <= availTabW then
            w = math_floor(natWidths[i] + extraPerTab)
        else
            w = math_max(32, math_floor(natWidths[i] * availTabW / sumNatW))
        end
        btn:SetSize(w, 20)
        btn.label:SetWidth(math_max(16, w - 6))
        btn:SetPoint("TOPLEFT", frame, "TOPLEFT", tabX, -PADDING - 26)
        tabX = tabX + w + tabGap
    end
    UpdateTabAppearance(frame)

    -- 2x2 Quick Services Strip (shown when browsing empty query on All/Services tabs)
    local quickPanel = CreateFrame("Frame", nil, frame)
    quickPanel:SetHeight(QUICK_SERVICES_H)
    quickPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -PADDING - HEADER_AREA_H)
    quickPanel:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -PADDING - HEADER_AREA_H)
    local chipW = (DROPDOWN_WIDTH - PADDING * 2 - 6) / 2
    for i, svc in ipairs(QUICK_SERVICES) do
        local col = (i - 1) % 2
        local rowIdx = (i <= 2) and 0 or 1
        local chip = QR.CreateModernButton(quickPanel, chipW, 22)
        chip:SetPoint("TOPLEFT", quickPanel, "TOPLEFT", col * (chipW + 6), -rowIdx * 24)
        local svcName = (QR.ServiceRouter and QR.ServiceRouter:GetServiceName(svc.serviceType)) or L[svc.labelKey] or svc.fallback
        chip:SetText(svcName)
        chip:SetScript("OnClick", function()
            if QR.PlayUISound and SOUNDKIT then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            if QR.ServiceRouter then
                QR.ServiceRouter:RouteToNearest(svc.serviceType)
            end
            DS:HideDropdown()
        end)
        chip:SetScript("OnEnter", function(owner)
            if GameTooltip then
                GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
                GameTooltip:SetText(svcName, 1, 0.82, 0)
                GameTooltip:AddLine(L["DEST_SEARCH_ROUTE_TO_TT"] or "Click to route to nearest location", 0.85, 0.85, 0.85, true)
                GameTooltip:Show()
            end
        end)
        chip:SetScript("OnLeave", GameTooltip_Hide)
    end
    frame.quickPanel = quickPanel

    -- Footer Bar (24px) with keyboard legend & Atlas jump button
    local footer = CreateFrame("Frame", nil, frame)
    footer:SetHeight(FOOTER_H)
    footer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PADDING, 6)
    footer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PADDING, 6)
    local footerLine = footer:CreateTexture(nil, "ARTWORK")
    footerLine:SetHeight(1)
    footerLine:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
    footerLine:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
    footerLine:SetColorTexture(0.6, 0.48, 0.22, 0.45)

    local footerHint = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footerHint:SetPoint("LEFT", footer, "LEFT", 2, -1)
    footerHint:SetTextColor(0.65, 0.62, 0.56, 1)
    footerHint:SetText(L["WAYFINDER_FOOTER_HINT"] or "Enter Route  ·  Esc Close")

    local atlasText = L["OPEN_ATLAS"] or "Teleport Atlas >"
    local _, atlasChars = tostring(atlasText):gsub("[^\128-\191]", "")
    local atlasBtn = CreateFrame("Button", nil, footer)
    local atlasLbl = atlasBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    atlasLbl:SetPoint("RIGHT", atlasBtn, "RIGHT", 0, 0)
    atlasLbl:SetText(atlasText)
    local atlasStrW = (atlasLbl.GetStringWidth and atlasLbl:GetStringWidth()) or 0
    atlasBtn:SetSize(math_max(96, math_ceil(math_max(atlasStrW, atlasChars * 6.5)) + 12), 18)
    atlasBtn:SetPoint("RIGHT", footer, "RIGHT", 0, -1)
    local atlasHl = atlasBtn:CreateTexture(nil, "HIGHLIGHT")
    atlasHl:SetAllPoints()
    atlasHl:SetColorTexture(0.85, 0.70, 0.25, 0.16)
    atlasBtn:SetScript("OnClick", function()
        DS:HideDropdown()
        if QR.TeleportPanel and QR.TeleportPanel.Show then
            QR.TeleportPanel:Show("wayfinder-footer")
        end
    end)
    atlasBtn:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_TOP")
            GameTooltip:SetText(L["TOOLTIP_TELEPORT_ATLAS"] or "Open Teleport Atlas", 1, 0.82, 0)
            GameTooltip:Show()
        end
    end)
    atlasBtn:SetScript("OnLeave", GameTooltip_Hide)
    frame.footer = footer

    -- Scroll frame for rows
    local scrollFrame = CreateFrame("ScrollFrame", "QRDestSearchScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", quickPanel, "BOTTOMLEFT", 0, -4)
    scrollFrame:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", -14, 4)
    if QR.Chrome and QR.Chrome.SkinScrollFrame then
        QR.Chrome.SkinScrollFrame(scrollFrame)
    elseif QR.SkinScrollBar then
        QR.SkinScrollBar(scrollFrame)
    end

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetWidth(DROPDOWN_WIDTH - PADDING * 2 - 20)
    scrollChild:SetHeight(1)
    scrollFrame:SetScrollChild(scrollChild)
    frame.scrollFrame = scrollFrame
    frame.scrollChild = scrollChild

    -- Single flicker-free hover highlight texture
    local hoverHighlight = scrollChild:CreateTexture(nil, "BACKGROUND")
    hoverHighlight:SetColorTexture(0.75, 0.60, 0.22, 0.18)
    hoverHighlight:Hide()
    frame.hoverHighlight = hoverHighlight

    frame:SetScript("OnHide", function()
        DS.isShowing = false
        DS.selectedIndex = nil
        DS._cachedWatchedQuests = nil
        DS:CancelATTSearch()
        if DS._searchTimer then DS._searchTimer:Cancel(); DS._searchTimer = nil end
        if frame.hoverHighlight then frame.hoverHighlight:Hide() end
    end)

    frame:Hide()
    self.frame = frame
    return frame
end

-------------------------------------------------------------------------------
-- Row Pool
-------------------------------------------------------------------------------

--- Create or recycle a row frame
-- @return Frame A row frame
function DS:GetRow()
    -- Recycle from the free list. This used to scan the whole pool for the
    -- first row with inUse false, which made rendering a list O(N^2): the Nth
    -- row walked past N-1 busy ones. The free list is a stack, matching the
    -- convention TeleportPanel already uses.
    local row = table_remove(self.freeRows)
    if row then
        row.inUse = true
        row:SetParent(self.frame.scrollChild)
        -- A row that was a section header keeps its height and label width
        -- otherwise, so a recycled result row overlaps the one below it.
        row:SetHeight(ROW_HEIGHT)
        if row.nameLabel then
            row.nameLabel:ClearAllPoints()
            row.nameLabel:SetPoint("LEFT", row, "LEFT", 4, 0)
            if row.tagLabel then
                row.tagLabel:Show()
                row.nameLabel:SetPoint("RIGHT", row.tagLabel, "LEFT", -6, 0)
            else
                row.nameLabel:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            end
            row.nameLabel:SetWordWrap(false)
        end
        row:Show()
        return row
    end

    -- Create new row
    row = CreateFrame("Button", nil, self.frame.scrollChild)
    row:SetHeight(ROW_HEIGHT)

    -- Name label
    local nameLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameLabel:SetPoint("LEFT", row, "LEFT", 4, 0)
    nameLabel:SetJustifyH("LEFT")
    nameLabel:SetWordWrap(false)
    row.nameLabel = nameLabel

    -- Tag label (category info)
    local tagLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tagLabel:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    tagLabel:SetJustifyH("RIGHT")
    tagLabel:SetWidth(120)
    tagLabel:SetWordWrap(false)
    row.tagLabel = tagLabel

    nameLabel:SetPoint("RIGHT", tagLabel, "LEFT", -6, 0)

    -- Highlight on mouse over
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.1)

    row.inUse = true
    table_insert(self.rowPool, row)
    return row
end

--- Release all rows back to pool
function DS:ReleaseAllRows()
    for _, row in ipairs(self.rowPool) do
        if row.inUse then
            row.inUse = false
            table_insert(self.freeRows, row)
            row:Hide()
            row:SetParent(recycleContainer)
            row:SetScript("OnClick", nil)
            row:SetScript("OnEnter", nil)
            row:SetScript("OnLeave", nil)
            row:SetHeight(ROW_HEIGHT)
            if row.tagLabel then row.tagLabel:Show() end
            if row.nameLabel then
                row.nameLabel:SetWordWrap(false)
                row.nameLabel:SetWidth(0)
                row.nameLabel:ClearAllPoints()
                row.nameLabel:SetPoint("LEFT", row, "LEFT", 4, 0)
                if row.tagLabel then
                    row.nameLabel:SetPoint("RIGHT", row.tagLabel, "LEFT", -6, 0)
                end
            end
            row._isHeader = nil
            row._entryData = nil
        end
    end
    self.rows = {}
end

-------------------------------------------------------------------------------
-- Section Header Creation
-------------------------------------------------------------------------------

--- Create a collapsible section header row
-- @param sectionKey string Key for collapsedSections tracking
-- @param title string The section title text
-- @param yOffset number The vertical offset
-- @return Frame headerRow, number newYOffset
function DS:CreateSectionHeader(sectionKey, title, yOffset)
    local row = self:GetRow()
    row:SetPoint("TOPLEFT", self.frame.scrollChild, "TOPLEFT", 0, -yOffset)
    row:SetPoint("RIGHT", self.frame.scrollChild, "RIGHT", 0, 0)
    row:SetHeight(HEADER_HEIGHT)

    -- Style as header: gold text with collapse arrow
    local collapsed = self.collapsedSections[sectionKey]
    local arrow = collapsed and "|cFFAAAAAA+ |r" or "|cFFAAAAAA- |r"
    row.nameLabel:SetText(arrow .. title)
    row.nameLabel:SetTextColor(1, 0.82, 0) -- Gold header color
    row.nameLabel:ClearAllPoints()
    row.nameLabel:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.nameLabel:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.tagLabel:SetText("")
    row.tagLabel:Hide()

    -- Click to toggle collapse
    row:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        DS.collapsedSections[sectionKey] = not DS.collapsedSections[sectionKey]
        DS:RefreshDropdown(DS._lastQuery)
    end)

    -- Tooltip for header
    row:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title, 1, 0.82, 0)
        local tipText = L and (L["SECTION_COLLAPSE_TT"] or L["SIDEBAR_COLLAPSE_TT"]) or "Click to collapse/expand"
        GameTooltip:AddLine(tipText, 1, 1, 1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
        GameTooltip_Hide()
    end)

    row._isHeader = true
    table_insert(self.rows, row)
    return row, yOffset + HEADER_HEIGHT
end

-------------------------------------------------------------------------------
-- Result Row Creation
-------------------------------------------------------------------------------

--- Create a result row for an individual entry
-- @param entry table Entry data with name, mapID, x, y, and optional category info
-- @param yOffset number The vertical offset
-- @return Frame row, number newYOffset
function DS:CreateResultRow(entry, yOffset)
    local row = self:GetRow()
    row:SetPoint("TOPLEFT", self.frame.scrollChild, "TOPLEFT", 0, -yOffset)
    row:SetPoint("RIGHT", self.frame.scrollChild, "RIGHT", 0, 0)

    -- Name (indented under header; escape untrusted strings for WoW UI codes)
    local displayName = QR.EscapeUI and QR.EscapeUI(entry.name or "?") or (entry.name or "?")
    row.nameLabel:SetText("  " .. displayName)
    row.nameLabel:SetTextColor(1, 1, 1)

    -- Tag label with category info
    local tag = entry.tag or ""
    if entry.isRaid ~= nil then
        local tagText = entry.isRaid and (L and L["DUNGEON_RAID_TAG"] or "Raid") or (L and L["DUNGEON_TAG"] or "Dungeon")
        local tagColor = entry.isRaid and "|cFFFF6600" or "|cFF66CCFF"
        tag = tagColor .. tagText .. "|r"
    end
    row.tagLabel:SetText(tag)

    -- Click to select and route
    row:SetScript("OnClick", not entry.informational and function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        DS:SelectResult(entry)
    end or nil)

    -- Tooltip + single flicker-free highlight
    row:SetScript("OnEnter", not entry.informational and function(btn)
        if DS.frame and DS.frame.hoverHighlight then
            DS.frame.hoverHighlight:ClearAllPoints()
            DS.frame.hoverHighlight:SetAllPoints(btn)
            DS.frame.hoverHighlight:Show()
        end
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        GameTooltip:AddLine(entry.name or "?", 1, 0.82, 0)
        local mapID = entry.mapID or entry.zoneMapID
        if mapID and C_Map and C_Map.GetMapInfo then
            local mapInfo = C_Map.GetMapInfo(mapID)
            if mapInfo and mapInfo.name then
                GameTooltip:AddLine(mapInfo.name, 0.7, 0.7, 0.7)
            end
        end
        if entry.questID and QR.debugMode then
            GameTooltip:AddLine(string_format("Quest ID: %d", entry.questID), 0.4, 0.4, 0.4)
        end
        if entry.source == "catalogue" then
            GameTooltip:AddLine(L["CATALOG_LOCATION"], 0.7, 0.7, 0.7, true)
            GameTooltip:AddLine(L["CATALOG_SEARCH_LANGUAGE"], 0.7, 0.7, 0.7, true)
        elseif entry.source == "ATT" then
            if entry.attDescription then GameTooltip:AddLine(entry.attDescription, 0.7, 0.7, 0.7, true) end
            GameTooltip:AddLine(L["ATT_SEARCH_SOURCE_TT"], 0.7, 0.7, 0.7, true)
            if entry.attPurchaseRequirement then GameTooltip:AddLine(L["ATT_SEARCH_PURCHASE_TT"], 1, 0.82, 0, true) end
        elseif entry.source == "merchant" then
            GameTooltip:AddLine(L["CURRENCY_VENDOR_OBSERVED"], 0.7, 0.7, 0.7, true)
        end
        if entry.currencyID and not entry.selectCurrency then
            GameTooltip:AddLine(L["CURRENCY_VENDOR_TRAVEL_TIME_TT"], 0.7, 0.7, 0.7, true)
        end
        local hintKey = entry.currencyBack and "CURRENCY_VENDOR_BACK_TT"
            or entry.selectCurrency and "CURRENCY_VENDOR_OPEN_TT" or "DEST_SEARCH_ROUTE_TO_TT"
        GameTooltip:AddLine(L[hintKey], 0.5, 0.5, 0.5, true)
        GameTooltip:Show()
    end or nil)
    row:SetScript("OnLeave", function()
        if DS.frame and DS.frame.hoverHighlight then DS.frame.hoverHighlight:Hide() end
        GameTooltip_Hide()
    end)

    row._entryData = entry
    table_insert(self.rows, row)
    if entry.multiline or entry.informational then
        row.tagLabel:Hide()
        row.nameLabel:ClearAllPoints()
        row.nameLabel:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -4)
        row.nameLabel:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -4)
        row.nameLabel:SetWordWrap(true)
        row.nameLabel:SetWidth(DROPDOWN_WIDTH - PADDING * 2 - 32)
        local textH = row.nameLabel.GetStringHeight and row.nameLabel:GetStringHeight() or 14
        local rowH = math_max(ROW_HEIGHT, math_ceil(textH) + 10)
        row:SetHeight(rowH)
        return row, yOffset + rowH
    end
    return row, yOffset + ROW_HEIGHT
end

-------------------------------------------------------------------------------
-- Refresh Dropdown
-------------------------------------------------------------------------------

--- Refresh the dropdown content, applying search filter
-- @param query string|nil The search query text
function DS:RefreshDropdown(query)
    if not self.frame then return end

    L = QR.L

    self:ReleaseAllRows()

    query = query or ""
    self._lastQuery = query
    self.selectedIndex = nil
    if self.frame.hoverHighlight then self.frame.hoverHighlight:Hide() end

    local tab = self.activeTab or "all"
    local showQuick = (query == "") and not self._currencyOnly and (tab == "all" or tab == "services")
    if self.frame.quickPanel and self.frame.scrollFrame then
        if showQuick then
            self.frame.quickPanel:Show()
            self.frame.scrollFrame:ClearAllPoints()
            self.frame.scrollFrame:SetPoint("TOPLEFT", self.frame.quickPanel, "BOTTOMLEFT", 0, -4)
            self.frame.scrollFrame:SetPoint("BOTTOMRIGHT", self.frame.footer, "TOPRIGHT", -14, 4)
        else
            self.frame.quickPanel:Hide()
            self.frame.scrollFrame:ClearAllPoints()
            self.frame.scrollFrame:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PADDING, -PADDING - HEADER_AREA_H)
            self.frame.scrollFrame:SetPoint("BOTTOMRIGHT", self.frame.footer, "TOPRIGHT", -14, 4)
        end
    end

    local results = self:CollectResults(query)
    if tab == "cities" then
        results.dungeons, results.services, results.currencies = {}, {}, {}
    elseif tab == "dungeons" then
        results.waypoints, results.quests, results.cities, results.services, results.currencies, results.catalog = {}, {}, {}, {}, {}, {}
    elseif tab == "services" then
        results.waypoints, results.quests, results.cities, results.dungeons, results.catalog = {}, {}, {}, {}, {}
    end
    if tab == "all" or tab == "cities" then
        self:StartATTSearch(query, results.catalog)
    else
        self:CancelATTSearch()
    end
    if self._currencyOnly then
        results.waypoints, results.quests, results.cities, results.dungeons, results.services, results.catalog = {}, {}, {}, {}, {}, {}
        if self._selectedCurrencyID then
            local currencyID = self._selectedCurrencyID
            local locations = QR.ServiceRouter:GetCurrencyLocations(currencyID)
            results.currencies = {
                { name = L["CURRENCY_VENDOR_BACK"], currencyBack = true },
            }
            if #locations > 0 then
                table_insert(results.currencies, { name = L["CURRENCY_VENDOR_FASTEST"], currencyID = currencyID })
            else
                table_insert(results.currencies, { name = L["CURRENCY_VENDOR_NONE"], informational = true, multiline = true })
            end
            if AppendVendorRows(results.currencies, currencyID, string_lower(query)) then
                results.catalogMore = true
            end
        end
    end

    local yOffset = 0
    local totalRows = 0

    -- 0. Recent Destinations (only on empty query & All tab)
    if query == "" and not self._currencyOnly and (self.activeTab or "all") == "all"
        and QR.db and type(QR.db.recentDestinations) == "table" and #QR.db.recentDestinations > 0 then
        local title = L and L["DEST_SEARCH_RECENT"] or "Recent"
        local _, newY = self:CreateSectionHeader("recent", title, yOffset)
        yOffset = newY
        totalRows = totalRows + 1
        if not self.collapsedSections["recent"] then
            for _, recent in ipairs(QR.db.recentDestinations) do
                if type(recent) == "table" and QR.IsPublicString(recent.name) then
                    local _, newY2 = self:CreateResultRow(recent, yOffset)
                    yOffset = newY2
                    totalRows = totalRows + 1
                end
            end
        end
    end

    -- 0.5 Active Abundance Harvest Cave (Retail Midnight)
    if not self._currencyOnly and ((self.activeTab or "all") == "all" or self.activeTab == "services")
        and QR.Abundance and QR.Abundance.GetActive then
        local activeAbund = QR.Abundance:GetActive()
        if activeAbund and (query == "" or string_find(string_lower(activeAbund.name or "abundance"), string_lower(query), 1, true)) then
            local entry = {
                name = activeAbund.name or L["ABUNDANCE_PLACE"] or "Abundant Harvest",
                mapID = activeAbund.mapID,
                x = activeAbund.x,
                y = activeAbund.y,
                tag = "|cFFAA66FF" .. (L["ABUNDANCE_TAG"] or "Abundance") .. "|r",
            }
            local _, newY = self:CreateResultRow(entry, yOffset)
            yOffset = newY
            totalRows = totalRows + 1
        end
    end

    -- 1. Active Waypoints section
    if #results.waypoints > 0 then
        local title = L and L["DEST_SEARCH_ACTIVE_WAYPOINT"] or "Active Waypoint"
        local _, newY = self:CreateSectionHeader("waypoints", title, yOffset)
        yOffset = newY
        totalRows = totalRows + 1

        if not self.collapsedSections["waypoints"] then
            for _, wp in ipairs(results.waypoints) do
                wp.tag = wp.source or ""
                local _, newY2 = self:CreateResultRow(wp, yOffset)
                yOffset = newY2
                totalRows = totalRows + 1
            end
        end
    end

    -- 1.5. Tracked Quests section
    if #results.quests > 0 then
        local title = L and L["DEST_SEARCH_ALL_QUESTS"] or "Quests & map objectives"
        local _, newY = self:CreateSectionHeader("quests", title, yOffset)
        yOffset = newY
        totalRows = totalRows + 1

        if not self.collapsedSections["quests"] then
            for _, quest in ipairs(results.quests) do
                local _, newY2 = self:CreateResultRow(quest, yOffset)
                yOffset = newY2
                totalRows = totalRows + 1
            end
        end
    end

    -- 2. Cities section
    if #results.cities > 0 then
        local title = L and L["DEST_SEARCH_CITIES"] or "Cities"
        local _, newY = self:CreateSectionHeader("cities", title, yOffset)
        yOffset = newY
        totalRows = totalRows + 1

        if not self.collapsedSections["cities"] then
            for _, city in ipairs(results.cities) do
                -- tag already set with continent/region in CollectResults
                local _, newY2 = self:CreateResultRow(city, yOffset)
                yOffset = newY2
                totalRows = totalRows + 1
            end
        end
    end

    -- 3. Dungeons & Raids section (one sub-header per tier)
    if #results.dungeons > 0 then
        local hasAnyInstances = false
        for _, tier in ipairs(results.dungeons) do
            if #tier.instances > 0 then hasAnyInstances = true end
        end

        if hasAnyInstances then
            local sectionTitle = L and L["DEST_SEARCH_DUNGEONS"] or "Dungeons & Raids"
            local _, newY = self:CreateSectionHeader("dungeons", sectionTitle, yOffset)
            yOffset = newY
            totalRows = totalRows + 1

            if not self.collapsedSections["dungeons"] then
                for _, tier in ipairs(results.dungeons) do
                    if #tier.instances > 0 then
                        -- Tier sub-header
                        local tierKey = "tier_" .. (tier.tierIndex or 0)
                        local _, newYTier = self:CreateSectionHeader(tierKey, tier.tierName, yOffset)
                        yOffset = newYTier
                        totalRows = totalRows + 1

                        if not self.collapsedSections[tierKey] then
                            for _, inst in ipairs(tier.instances) do
                                inst.mapID = inst.zoneMapID
                                local _, newY2 = self:CreateResultRow(inst, yOffset)
                                yOffset = newY2
                                totalRows = totalRows + 1
                            end
                        end
                    end
                end
            end
        end
    end

    -- 4. Services section
    if #results.services > 0 then
        local sectionTitle = L and L["DEST_SEARCH_SERVICES"] or "Services"
        local _, newY = self:CreateSectionHeader("services", sectionTitle, yOffset)
        yOffset = newY
        totalRows = totalRows + 1

        if not self.collapsedSections["services"] then
            for _, svc in ipairs(results.services) do
                -- "Nearest X" auto-pick row
                local nearestKey = "SERVICE_NEAREST_" .. svc.serviceType
                local nearestLabel = L and L[nearestKey] or ("Nearest " .. svc.serviceName)
                local nearestRow = self:GetRow()
                nearestRow:SetPoint("TOPLEFT", self.frame.scrollChild, "TOPLEFT", 0, -yOffset)
                nearestRow:SetPoint("RIGHT", self.frame.scrollChild, "RIGHT", 0, 0)
                nearestRow.nameLabel:SetText("  " .. nearestLabel)
                nearestRow.nameLabel:SetTextColor(0.4, 0.8, 1)  -- Blue highlight for auto-pick
                nearestRow.tagLabel:SetText("")
                nearestRow._entryData = { name = nearestLabel, serviceType = svc.serviceType }

                nearestRow:SetScript("OnClick", function()
                    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                    if QR.ServiceRouter then
                        QR.ServiceRouter:RouteToNearest(svc.serviceType)
                    end
                    DS:HideDropdown()
                end)
                nearestRow:SetScript("OnEnter", function(btn)
                    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(nearestLabel, 1, 0.82, 0)
                    GameTooltip:AddLine(L and L["DEST_SEARCH_ROUTE_TO_TT"] or "Click to calculate route", 0.5, 0.5, 0.5, true)
                    GameTooltip:Show()
                end)
                nearestRow:SetScript("OnLeave", function() GameTooltip_Hide() end)
                table_insert(self.rows, nearestRow)
                yOffset = yOffset + ROW_HEIGHT
                totalRows = totalRows + 1

                -- Individual city locations
                for _, loc in ipairs(svc.locations) do
                    loc.tag = ""
                    local _, newY2 = self:CreateResultRow(loc, yOffset)
                    yOffset = newY2
                    totalRows = totalRows + 1
                end
            end
        end
    end

    -- Currency vendors come before the catalogue and the ATT search: a query
    -- that names a currency is answered by its vendors, and below up to 40
    -- catalogue rows and the ATT results they were out of sight.
    if #results.currencies > 0 then
        local title = self._selectedCurrencyID and string_format(L["CURRENCY_VENDOR_SELECT"], QR.ServiceRouter:GetCurrencyName(self._selectedCurrencyID)) or L["DEST_SEARCH_CURRENCIES"]
        local _, newY = self:CreateSectionHeader("currencies", title, yOffset)
        yOffset = newY
        totalRows = totalRows + 1
        if not self.collapsedSections.currencies then
            for _, currency in ipairs(results.currencies) do
                local _, newY2 = self:CreateResultRow(currency, yOffset)
                yOffset = newY2
                totalRows = totalRows + 1
            end
        end
    end

    if #results.catalog > 0 then
        local _, newY = self:CreateSectionHeader("catalog", L["DEST_SEARCH_CATALOG"], yOffset)
        yOffset, totalRows = newY, totalRows + 1
        if not self.collapsedSections.catalog then
            for _, entry in ipairs(results.catalog) do
                local _, nextY = self:CreateResultRow(entry, yOffset)
                yOffset, totalRows = nextY, totalRows + 1
            end
        end
    end

    local attSearch = self._attSearch
    if attSearch then
        local _, nextY = self:CreateSectionHeader("att", L["DEST_SEARCH_ATT"], yOffset)
        yOffset, totalRows = nextY, totalRows + 1
        if not self.collapsedSections.att then
            for _, entry in ipairs(attSearch.results) do
                local duplicate = false
                if entry.attEntry.isNPC then
                    for _, known in ipairs(results.catalog) do
                        if known.npcID == entry.npcID and known.mapID == entry.mapID
                            and known.x == entry.x and known.y == entry.y then duplicate = true; break end
                    end
                end
                if not duplicate then
                    local _, rowY = self:CreateResultRow(entry, yOffset)
                    yOffset, totalRows = rowY, totalRows + 1
                end
            end
            if attSearch.searching or attSearch.limited or #attSearch.results == 0 then
                local statusKey = attSearch.searching and "ATT_SEARCH_LOADING"
                    or (attSearch.limited and "ATT_SEARCH_MORE" or "DEST_SEARCH_NO_RESULTS")
                local _, rowY = self:CreateResultRow({ name = L[statusKey],
                    informational = true, multiline = true }, yOffset)
                yOffset, totalRows = rowY, totalRows + 1
            end
            local _, rowY = self:CreateResultRow({ name = L["ATT_SEARCH_HINT"], informational = true, multiline = true }, yOffset)
            yOffset, totalRows = rowY, totalRows + 1
        end
    end

    if results.catalogMore then
        local row, nextY = self:CreateResultRow({ name = L["CATALOG_MORE"], informational = true }, yOffset)
        row:SetScript("OnClick", nil)
        yOffset, totalRows = nextY, totalRows + 1
    end

    -- "No results" message
    if totalRows == 0 then
        local row = self:GetRow()
        row:SetPoint("TOPLEFT", self.frame.scrollChild, "TOPLEFT", 0, 0)
        row:SetPoint("RIGHT", self.frame.scrollChild, "RIGHT", 0, 0)
        row.nameLabel:SetText(self._currencyOnly and L["CURRENCY_VENDOR_NONE"]
            or (L and L["DEST_SEARCH_NO_RESULTS"] or "No matching destinations"))
        if self._currencyOnly then
            row.nameLabel:SetWordWrap(true)
            row.nameLabel:SetWidth(DROPDOWN_WIDTH - PADDING * 2 - 18)
            row:SetHeight(ROW_HEIGHT * 3)
        end
        row.nameLabel:SetTextColor(0.5, 0.5, 0.5)
        row.tagLabel:SetText("")
        table_insert(self.rows, row)
        yOffset = self._currencyOnly and ROW_HEIGHT * 3 or ROW_HEIGHT
    end

    -- Resize frame based on content
    local locale = GetLocale and GetLocale()
    if not self._currencyOnly and query ~= "" and locale ~= "enUS" and locale ~= "enGB" then
        local _, nextY = self:CreateResultRow({ name = L["CATALOG_SEARCH_LANGUAGE"], informational = true, multiline = true }, yOffset)
        yOffset = nextY
    end
    local maxHeight = POPOVER_MAX_HEIGHT
    local chromeH = PADDING * 2 + HEADER_AREA_H + (showQuick and QUICK_SERVICES_H + 4 or 0) + FOOTER_H + 8
    local desired = yOffset + chromeH
    local visibleHeight = desired < maxHeight and math.max(desired, 220) or maxHeight
    self.frame:SetHeight(visibleHeight)
    self.frame.scrollChild:SetHeight(yOffset)
end

-------------------------------------------------------------------------------
-- Show / Select / Search
-------------------------------------------------------------------------------

--- Resolve watched quest waypoints once (expensive), cache for filtering
-- Called on dropdown open to avoid re-resolving on every keystroke
function DS:ResolveWatchedQuests()
    self._cachedWatchedQuests = nil
    if not (QR.WaypointIntegration and QR.WaypointIntegration.GetWatchedQuestWaypoints) then
        return
    end
    local ok, quests = pcall(function()
        return QR.WaypointIntegration:GetSearchQuestWaypoints()
    end)
    if ok and quests then
        self._cachedWatchedQuests = quests
    else
        QR:Debug("DestinationSearch: Failed to resolve watched quests: " .. tostring(quests))
        self._cachedWatchedQuests = {}
    end
end

--- Show the dropdown, optionally anchored to a frame
-- @param anchorFrame Frame|nil The frame to anchor below
function DS:ShowDropdown(anchorFrame, skipRefresh)
    if InCombatLockdown() then
        QR:Print((QR.L and QR.L["CANNOT_USE_IN_COMBAT"]) or "Cannot use during combat")
        return
    end
    self._currencyOnly = nil
    self._selectedCurrencyID = nil

    if not self.frame then
        self:CreateDropdown()
    end

    -- Anchor flush over header bar inside MainFrame, or center-top spotlight on screen
    self.frame:ClearAllPoints()
    if anchorFrame then
        self.frame:SetPoint("TOP", anchorFrame, "TOP", 0, 4)
    else
        self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    end

    -- Resolve watched quest waypoints once (expensive operation)
    self:ResolveWatchedQuests()

    self.frame:Show()
    self.isShowing = true
    if not skipRefresh then
        self:RefreshDropdown(self.searchBox and self.searchBox:GetText() or "")
    end
    if self.searchBox and self.searchBox.SetFocus then
        self.searchBox:SetFocus()
        if self.searchBox.HighlightText then
            self.searchBox:HighlightText()
        end
    end
end

function DS:Show(anchorFrame)
    return self:ShowDropdown(anchorFrame)
end

function DS:ToggleStandalone()
    if self.isShowing then
        self:HideDropdown()
    else
        self:ShowDropdown(nil)
    end
end

function DS:ShowWithQuery(query)
    self.activeTab = "all"
    self:ShowDropdown(nil, true)
    if not self.isShowing then return end
    if self.frame then UpdateTabAppearance(self.frame) end
    if self.searchBox then
        self:SetSearchText(query or "")
    end
    self:RefreshDropdown(query or "")
end

function DS:ShowTab(tabKey)
    self.activeTab = tabKey or "all"
    self:ShowDropdown(nil, true)
    if not self.isShowing then return end
    if self.frame then UpdateTabAppearance(self.frame) end
    self:RefreshDropdown(self.searchBox and self.searchBox:GetText() or "")
end

function DS:ShowCurrencyDropdown(anchorFrame)
    self:ShowDropdown(anchorFrame, true)
    if not self.isShowing then return end
    self._currencyOnly = true
    self.collapsedSections.currencies = false
    self:RefreshDropdown("")
end

--- Select a result entry and route to it
-- @param entry table Entry data with name, mapID, x, y
function DS:SelectResult(entry)
    if not entry then return end
    if entry.informational then return end
    if entry.source == "ATT" and (InCombatLockdown() or not self._attSearch
        or self._attSearch.query ~= entry.attQuery) then return end
    if entry.currencyBack then
        self._selectedCurrencyID = nil
        self:RefreshDropdown("")
        return
    end
    if entry.selectCurrency then
        self._selectedCurrencyID = entry.currencyID
        self:RefreshDropdown("")
        return
    end
    if entry.reference and QR.Catalog and not QR.Catalog:IsAvailable(entry.reference) then
        QR:Print(QR.L["DESTINATION_INACCESSIBLE"])
        self:RefreshDropdown(self._lastQuery)
        return
    end
    if entry.serviceReference and QR.ServiceRouter and not QR.ServiceRouter:IsLocationAvailable(entry.serviceReference) then
        QR:Print(QR.L["DESTINATION_INACCESSIBLE"])
        self:RefreshDropdown(self._lastQuery)
        return
    end
    if entry.vendorCurrencyID and QR.ServiceRouter
        and not QR.ServiceRouter:IsCurrencyLocationAvailable(entry.vendorCurrencyID, entry.vendorLocation) then
        QR:Print(QR.L["CURRENCY_VENDOR_NONE"])
        self:RefreshDropdown(self._lastQuery)
        return
    end

    if entry.currencyID and QR.ServiceRouter then
        QR.ServiceRouter:RouteToCurrency(entry.currencyID)
        self:HideDropdown()
        return
    end

    -- Note: PlaySound is already called by the row OnClick handler
    local mapID = entry.mapID or entry.zoneMapID
    local x, y = entry.x, entry.y
    if entry.source == "ATT" then
        local point
        if entry.attProvider == ATTProvider() and type(entry.attEntry) == "table" and entry.attSourceNode then
            local ok, fresh = pcall(QR.TeleportPanel.GetATTSourceLocation, QR.TeleportPanel, entry.attEntry, entry.attSourceNode)
            if ok and ValidATTLocation(fresh) and fresh.attSourceNode == entry.attSourceNode
                and fresh.sourceID == entry.attSourceID and fresh.sourceKind == entry.attSourceKind then point = fresh end
        end
        if not point then
            QR:Print(QR.L["DESTINATION_INACCESSIBLE"])
            self:CancelATTSearch()
            self:RefreshDropdown(self._lastQuery)
            return
        end
        mapID, x, y = point.mapID, point.x, point.y
    elseif entry.questID and entry.source ~= "catalogue" then
        local wi = QR.WaypointIntegration
        local ok, waypoint = false, nil
        if wi and wi.GetQuestWaypoint then ok, waypoint = pcall(wi.GetQuestWaypoint, wi, entry.questID, true) end
        if not ok or not waypoint then
            QR:Print(QR.L["DESTINATION_UNAVAILABLE"])
            return
        end
        mapID, x, y = waypoint.mapID, waypoint.x, waypoint.y
    end
    if mapID and x and y and QR.POIRouting then
        RecordRecentDestination(entry)
        QR.POIRouting:RouteToMapPosition(mapID, x, y, nil, nil, entry.name)
    else
        QR:Print(QR.L["DESTINATION_UNAVAILABLE"])
        return
    end

    -- Update search box text (suppress OnTextChanged to avoid re-entrancy)
    if self.searchBox and entry.name then
        self._suppressTextChanged = true
        self.searchBox:SetText(entry.name)
        self._suppressTextChanged = false
    end

    self:HideDropdown()
end

--- Called when search text changes while dropdown is visible
-- @param text string The current search text
function DS:OnSearchTextChanged(text)
    if self._suppressTextChanged then return end
    if not self.isShowing then return end

    self:CancelATTSearch()

    -- Debounced: every keystroke used to re-collect and re-render the whole
    -- result set, so typing a six-letter zone name rebuilt the list six times.
    -- Same pattern TeleportPanel uses for its own refresh, with a shorter
    -- interval because this one runs while the user is still typing.
    if self._searchTimer then
        self._searchTimer:Cancel()
        self._searchTimer = nil
    end
    self._searchTimer = C_Timer.NewTimer(0.15, function()
        self._searchTimer = nil
        if self.isShowing and not InCombatLockdown() then
            self:RefreshDropdown(text)
        end
    end)
end

--- Set search box text programmatically (suppresses OnTextChanged re-entrancy)
-- @param text string The text to set
function DS:SetSearchText(text)
    if self.searchBox then
        self._suppressTextChanged = true
        self.searchBox:SetText(text or "")
        self._suppressTextChanged = false
    end
end
