-- ServiceRouter.lua
-- Routes player to nearest service POI (AH, Bank, Void Storage, Crafting Table) using Dijkstra.
local ADDON_NAME, QR = ...

local pairs, ipairs, pcall = pairs, ipairs, pcall
local type, tonumber, tostring = type, tonumber, tostring
local string_format = string.format
local string_lower = string.lower
local string_match = string.match
local table_insert, table_sort = table.insert, table.sort
local math_huge = math.huge
local math_floor, math_min, math_abs = math.floor, math.min, math.abs

QR.ServiceRouter = {}

local SR = QR.ServiceRouter
local L

local function IsFinite(value)
    return not (issecretvalue and issecretvalue(value))
        and type(value) == "number" and value == value and value > -math_huge and value < math_huge
end

local function IsPosition(loc)
    return type(loc) == "table" and IsFinite(loc.mapID) and loc.mapID > 0
        and loc.mapID == math_floor(loc.mapID) and IsFinite(loc.x) and IsFinite(loc.y)
        and loc.x >= 0 and loc.x <= 1 and loc.y >= 0 and loc.y <= 1
end

--- Compare complete travel estimates, including available teleports and portals.
function SR:FindNearestLocation(locations)
    local bestLoc, bestCost, bestResult
    for _, loc in ipairs(locations) do
        if QR.PathCalculator and IsPosition(loc) then
            local DC = QR.DataCollection
            local ok, result
            if DC and DC.CalculateTagged then
                ok, result = pcall(DC.CalculateTagged, DC, "service-router", loc.mapID, loc.x, loc.y)
            else
                ok, result = pcall(QR.PathCalculator.CalculatePath, QR.PathCalculator, loc.mapID, loc.x, loc.y)
            end
            if ok and type(result) == "table" and IsFinite(result.totalTime) and result.totalTime >= 0
                and (not bestCost or result.totalTime < bestCost) then
                bestLoc, bestCost, bestResult = loc, result.totalTime, result
            end
        end
    end
    return bestLoc, bestCost, bestResult
end

--- Get all service type keys (sorted for stable order)
-- @return table Array of service type strings
function SR:GetServiceTypes()
    local types = {}
    if QR.ServicePOIs then
        for serviceType in pairs(QR.ServicePOIs) do
            table_insert(types, serviceType)
        end
        table_sort(types)
    end
    return types
end

--- Get faction-filtered locations for a service type
-- @param serviceType string e.g. "AUCTION_HOUSE"
-- @return table Array of location entries
function SR:IsLocationAvailable(loc)
    if not IsPosition(loc) then return false end
    local faction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()
    if loc.faction ~= "both" and loc.faction ~= faction then return false end
    if loc.requiresEngineering and not (QR.PlayerInfo and QR.PlayerInfo:HasEngineering()) then return false end
    return true
end

function SR:GetLocations(serviceType)
    local pois = QR.ServicePOIs and QR.ServicePOIs[serviceType]
    if not pois then return {} end

    local filtered = {}
    for _, loc in ipairs(pois) do
        if self:IsLocationAvailable(loc) then
            table_insert(filtered, loc)
        end
    end
    return filtered
end

--- Get localized service name
-- @param serviceType string e.g. "AUCTION_HOUSE"
-- @return string Localized name
function SR:GetServiceName(serviceType)
    L = QR.L
    -- Key format: SERVICE_AUCTION_HOUSE etc.
    local key = "SERVICE_" .. serviceType
    return L and L[key] or serviceType
end

--- Get city name for a service location via C_Map, with parent zone for context
-- Returns "City (Zone)" format, e.g. "Dalaran (Northrend)" to disambiguate
-- @param loc table Location with mapID
-- @return string City name with zone
function SR:GetCityName(loc)
    if loc.mapID and C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(loc.mapID)
        if info and info.name then
            -- Add parent zone/continent for context
            if info.parentMapID then
                local parentInfo = C_Map.GetMapInfo(info.parentMapID)
                if parentInfo and parentInfo.name then
                    return info.name .. " (" .. parentInfo.name .. ")"
                end
            end
            return info.name
        end
    end
    return string_format("Map %d", loc.mapID or 0)
end

--- Find the nearest service location using PathCalculator
-- @param serviceType string e.g. "AUCTION_HOUSE"
-- @return table|nil bestLocation, number|nil bestCost, table|nil bestResult
function SR:FindNearest(serviceType)
    return self:FindNearestLocation(self:GetLocations(serviceType))
end

local function ReadPlayerOrigin()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local ok, point = pcall(function()
        local mapID = C_Map.GetBestMapForUnit("player")
        if not IsFinite(mapID) or mapID <= 0 then return nil end
        local pos = C_Map.GetPlayerMapPosition(mapID, "player")
        if not pos then return nil end
        local p = { mapID = mapID, x = pos.x, y = pos.y }
        if pos.GetXY then p.x, p.y = pos:GetXY() end
        if IsPosition(p) then return p end
    end)
    return ok and point or nil
end

local ORIGIN_TOLERANCE = 0.005

--- Route to the nearest service of the given type asynchronously across frames.
-- @param serviceType string e.g. "AUCTION_HOUSE"
function SR:RouteToNearest(serviceType)
    L = QR.L
    self:CancelServiceRouting()
    local locations = self:GetLocations(serviceType)
    if #locations == 0 then
        QR:Print(string_format("|cFFFF6600QuickRoute:|r %s",
            L and L["DEST_SEARCH_NO_RESULTS"] or "No matching destinations"))
        return false
    end

    local generation = self._serviceGeneration
    local closes = QR.MainFrame and QR.MainFrame.closeCount
    local index, bestLoc, bestCost, bestResult = 1, nil, nil, nil
    local origin, restarts = ReadPlayerOrigin(), 0

    local function Step()
        if generation ~= SR._serviceGeneration then return end
        local current = ReadPlayerOrigin()
        if origin and current then
            local moved = origin.mapID ~= current.mapID
                or math_abs(origin.x - current.x) > ORIGIN_TOLERANCE
                or math_abs(origin.y - current.y) > ORIGIN_TOLERANCE
            if moved then
                restarts = restarts + 1
                if restarts <= 2 then
                    origin, index, bestLoc, bestCost, bestResult = current, 1, nil, nil, nil
                end
            end
        end
        if index > #locations then
            if not bestLoc then
                QR:Print(string_format("|cFFFF6600QuickRoute:|r %s",
                    L and L["DEST_SEARCH_NO_RESULTS"] or "No matching destinations"))
                return
            end
            if QR.POIRouting then
                local serviceName = self:GetServiceName(serviceType)
                local cityName = self:GetCityName(bestLoc)
                local title = string_format("%s (%s)", serviceName, cityName)
                QR.POIRouting:RouteToMapPosition(
                    bestLoc.mapID, bestLoc.x, bestLoc.y, closes, bestResult, title, "service"
                )
                if QR.DestinationSearch and QR.DestinationSearch.SetSearchText then
                    QR.DestinationSearch:SetSearchText(title)
                end
            end
            return
        end
        local loc, cost, result = SR:FindNearestLocation({ locations[index] })
        if loc and (not bestCost or cost < bestCost) then
            bestLoc, bestCost, bestResult = loc, cost, result
        end
        index = index + 1
        C_Timer.After(0, Step)
    end
    C_Timer.After(0, Step)
    return true
end

function SR:CancelServiceRouting()
    self._serviceGeneration = (self._serviceGeneration or 0) + 1
end

--- Find service type by slash alias
-- @param alias string e.g. "ah"
-- @return string|nil serviceType
function SR:FindByAlias(alias)
    if not alias or not QR.ServiceTypes then return nil end
    local aliasLower = string_lower(alias)
    for serviceType, meta in pairs(QR.ServiceTypes) do
        if meta.slashAlias == aliasLower then
            return serviceType
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Currency vendors learned from actual merchant interactions
-------------------------------------------------------------------------------

local MAX_VENDOR_LOCATIONS = 500
local MAX_VENDOR_CURRENCIES = 32
local MAX_MERCHANT_ITEMS = 300

local function GetCharacter()
    local guid = _G.UnitGUID and _G.UnitGUID("player")
    if issecretvalue and issecretvalue(guid) then return nil end
    return type(guid) == "string" and guid or nil
end

local function GetCurrencyName(currencyID)
    local api = _G.C_CurrencyInfo
    if api and api.GetCurrencyInfo then
        local ok, info = pcall(api.GetCurrencyInfo, currencyID)
        if ok and type(info) == "table" and not (issecretvalue and issecretvalue(info.name))
            and type(info.name) == "string" then return info.name end
    end
    return tostring(currencyID)
end

function SR:GetCurrencyName(currencyID)
    return GetCurrencyName(currencyID)
end

--- Save a bounded observation for this character. Coordinates are the player's
-- interaction location, not a claim that a moving/phased NPC is always there.
-- GetMerchantCurrencies is the list spent at the merchant. GetItemInfo.currencyID
-- is the currency being SOLD and must never be interpreted as an accepted cost.
function SR:ObserveMerchant()
    local api = _G.C_MerchantFrame
    if not (QR.db and api and api.GetMerchantCurrencies and _G.UnitGUID
        and C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local character = GetCharacter()
    local guid = _G.UnitGUID("npc")
    if not character or (issecretvalue and issecretvalue(guid)) or type(guid) ~= "string" then return end
    local npcID = tonumber(string_match(guid, "^Creature%-[^%-]+%-[^%-]+%-[^%-]+%-[^%-]+%-(%d+)%-"))
    if not npcID then return end -- no player/pet/vehicle vendors with unstable identity
    local mapID = C_Map.GetBestMapForUnit("player")
    if not IsFinite(mapID) or mapID <= 0 then return end
    local position = C_Map.GetPlayerMapPosition(mapID, "player")
    if not position then return end
    local x, y = position.x, position.y
    if position.GetXY then x, y = position:GetXY() end
    local loc = { mapID = mapID, x = x, y = y }
    if not IsPosition(loc) then return end
    local ok, accepted = pcall(api.GetMerchantCurrencies)
    if not ok or type(accepted) ~= "table" then return end
    if #accepted == 0 then
        -- Empty results also occur while merchant data loads. Keep a negative
        -- observation only once a populated inventory confirms this visit, so
        -- an obsolete reference-catalogue offering cannot reappear on merge.
        local itemCount = _G.GetMerchantNumItems and _G.GetMerchantNumItems()
        if not IsFinite(itemCount) or itemCount <= 0 then return end
    end
    if #accepted > MAX_VENDOR_CURRENCIES then
        QR:Debug("Currency vendor observation exceeds currency limit; keeping previous verified data")
        return
    end
    local currencies = {}
    for index = 1, math_min(#accepted, MAX_VENDOR_CURRENCIES) do
        local currencyID = accepted[index]
        if IsFinite(currencyID) and currencyID > 0 and currencyID == math_floor(currencyID) then
            currencies[currencyID] = true
        end
    end
    if #accepted > 0 and not next(currencies) then return end
    local name = UnitName and UnitName("npc")
    -- Currencies this merchant sells: an offer whose GetItemInfo carries a
    -- currencyID gives that currency, so the merchant is where to get more.
    local sells = {}
    local itemCount = _G.GetMerchantNumItems and _G.GetMerchantNumItems()
    if api.GetItemInfo and IsFinite(itemCount) then
        for index = 1, math_min(itemCount, MAX_MERCHANT_ITEMS) do
            local okItem, info = pcall(api.GetItemInfo, index)
            local currencyID = okItem and type(info) == "table" and info.currencyID or nil
            if issecretvalue and issecretvalue(currencyID) then currencyID = nil end
            if IsFinite(currencyID) and currencyID > 0 and currencyID == math_floor(currencyID) then
                sells[currencyID] = true
            end
        end
    end
    if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" then return end
    loc.name = name:sub(1, 128)
    loc.npcID, loc.character = npcID, character
    loc.faction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()
    loc.currencies = currencies
    loc.sells = sells
    loc.lastSeen = _G.time and _G.time() or 0
    loc.source = "merchant"
    if type(QR.db.currencyVendors) ~= "table" then QR.db.currencyVendors = {} end
    local vendors = QR.db.currencyVendors
    vendors[character .. ":" .. npcID .. ":" .. mapID] = loc

    local entries = {}
    for key, entry in pairs(vendors) do
        if type(entry) ~= "table" or not IsFinite(entry.lastSeen) or not IsPosition(entry) then
            vendors[key] = nil
        else
            table_insert(entries, { key = key, time = entry.lastSeen })
        end
    end
    if #entries > MAX_VENDOR_LOCATIONS then
        table_sort(entries, function(a, b) return a.time < b.time end)
        for index = 1, #entries - MAX_VENDOR_LOCATIONS do vendors[entries[index].key] = nil end
    end
end

function SR:GetCurrencyLocations(currencyID)
    local results, observed = {}, {}
    local vendors = QR.db and QR.db.currencyVendors
    local character = GetCharacter()
    if type(vendors) ~= "table" then vendors = {} end
    local faction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()
    for _, loc in pairs(vendors) do
        if character and IsPosition(loc) and loc.source == "merchant" and loc.character == character
            and loc.faction == faction and type(loc.name) == "string" and IsFinite(loc.npcID) and loc.npcID > 0
            and type(loc.currencies) == "table" then
            observed[loc.npcID .. ":" .. loc.mapID] = true
            if not currencyID or loc.currencies[currencyID] == true then table_insert(results, loc) end
        end
    end
    if currencyID and QR.Catalog then
        for _, loc in ipairs(QR.Catalog:GetCurrencyLocations(currencyID)) do
            -- The character's direct observation supersedes a reference point
            -- for the same vendor on this map (including changed positions).
            if not observed[loc.npcID .. ":" .. loc.mapID] then table_insert(results, loc) end
        end
    end
    -- Places that take the currency without being merchants (the Trading Post).
    for _, poi in ipairs(currencyID and QR.CurrencyPOIs or {}) do
        if poi.currencyID == currencyID and (poi.faction == "both" or poi.faction == faction) then
            table_insert(results, { name = QR.L[poi.nameKey], mapID = poi.mapID, x = poi.x, y = poi.y,
                source = "catalogue", areaPoiID = poi.areaPoiID, currencies = { [currencyID] = true } })
        end
    end
    table_sort(results, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.mapID < b.mapID
    end)
    return results
end

--- Merchants this character saw selling the currency (an offer that gives it),
-- and the NPCs in QR.CurrencySources that hand it out without a merchant offer.
function SR:GetCurrencySellers(currencyID)
    local results, observed = {}, {}
    if not IsFinite(currencyID) then return results end
    local vendors = QR.db and QR.db.currencyVendors
    local character = GetCharacter()
    if type(vendors) ~= "table" then vendors = {} end
    local faction = QR.PlayerInfo and QR.PlayerInfo:GetFaction()
    for _, loc in pairs(vendors) do
        if character and IsPosition(loc) and loc.source == "merchant" and loc.character == character
            and loc.faction == faction and type(loc.name) == "string" and IsFinite(loc.npcID) and loc.npcID > 0
            and type(loc.sells) == "table" and loc.sells[currencyID] == true then
            observed[loc.npcID .. ":" .. loc.mapID] = true
            table_insert(results, loc)
        end
    end
    for _, src in ipairs(QR.CurrencySources or {}) do
        if src.currencyID == currencyID and (src.faction == "both" or src.faction == faction)
            and not observed[src.npcID .. ":" .. src.mapID] then
            table_insert(results, { name = QR.L[src.nameKey], npcID = src.npcID, mapID = src.mapID,
                x = src.x, y = src.y, source = "catalogue" })
        end
    end
    table_sort(results, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.mapID < b.mapID
    end)
    return results
end

--- Accepting vendors by default; kind "seller" asks for the merchants selling it.
local function LocationsFor(self, currencyID, kind)
    if kind == "seller" then return self:GetCurrencySellers(currencyID) end
    return self:GetCurrencyLocations(currencyID)
end

--- Revalidate a displayed or previously ranked point against current offers.
-- A new observation can replace its position or remove the accepted currency.
function SR:IsCurrencyLocationAvailable(currencyID, location, kind)
    if not IsPosition(location) then return false end
    for _, current in ipairs(LocationsFor(self, currencyID, kind)) do
        if current.npcID == location.npcID and current.mapID == location.mapID
            and current.x == location.x and current.y == location.y then return true end
    end
    return false
end

function SR:GetKnownCurrencies(includeAll)
    local currencies, seen = {}, {}
    for _, loc in ipairs(self:GetCurrencyLocations()) do
        for currencyID in pairs(loc.currencies) do
            if IsFinite(currencyID) and currencyID > 0 and not seen[currencyID] then
                seen[currencyID] = true
                table_insert(currencies, { currencyID = currencyID, name = GetCurrencyName(currencyID) })
            end
        end
    end
    local listed = QR.Catalog and QR.Catalog:GetCurrencies() or {}
    for _, poi in ipairs(QR.CurrencyPOIs or {}) do table_insert(listed, poi.currencyID) end
    if #listed > 0 then
        local api = _G.C_CurrencyInfo
        for _, currencyID in ipairs(listed) do
            local ok, info = false, nil
            if api and api.GetCurrencyInfo then ok, info = pcall(api.GetCurrencyInfo, currencyID) end
            local quantity = ok and type(info) == "table" and info.quantity
            if not seen[currencyID] and (includeAll or (IsFinite(quantity) and quantity > 0)) then
                seen[currencyID] = true
                table_insert(currencies, { currencyID = currencyID, name = GetCurrencyName(currencyID),
                    quantity = IsFinite(quantity) and quantity or nil })
            end
        end
    end
    table_sort(currencies, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.currencyID < b.currencyID
    end)
    return currencies
end

function SR:FindNearestCurrencyVendor(currencyID)
    return self:FindNearestLocation(self:GetCurrencyLocations(currencyID))
end

function SR:CancelCurrencyRouting()
    self._currencyGeneration = (self._currencyGeneration or 0) + 1
end

--- Yield between candidates so a large personal catalogue cannot freeze a
-- frame. A newer route selection invalidates callbacks already in flight.
function SR:FindNearestCurrencyVendorAsync(currencyID, callback, kind)
    self:CancelCurrencyRouting()
    local generation = self._currencyGeneration
    local locations = LocationsFor(self, currencyID, kind)
    local index, bestLoc, bestCost, bestResult = 1
    local origin, restarts = ReadPlayerOrigin(), 0
    local function CalculateOne()
        if generation ~= SR._currencyGeneration then return end
        local current = ReadPlayerOrigin()
        if not origin or not current then
            callback(nil, nil, nil, "position_unavailable")
            return
        end
        local moved = origin.mapID ~= current.mapID
            or math_abs(origin.x - current.x) > ORIGIN_TOLERANCE
            or math_abs(origin.y - current.y) > ORIGIN_TOLERANCE
        if moved then
            restarts = restarts + 1
            if restarts > 2 then
                callback(nil, nil, nil, "position_changed")
                return
            end
            -- Never compare estimates measured from different origins. Two
            -- bounded restarts tolerate a short reposition without an endless
            -- background scan while a player continues traveling.
            origin, index, bestLoc, bestCost, bestResult = current, 1, nil, nil, nil
        end
        if index > #locations then
            if bestLoc and not SR:IsCurrencyLocationAvailable(currencyID, bestLoc, kind) then
                callback(nil, nil, nil, "vendor_unavailable")
            else
                callback(bestLoc, bestCost, bestResult)
            end
            return
        end
        local loc, cost, result = SR:FindNearestLocation({ locations[index] })
        if loc and (not bestCost or cost < bestCost) then
            bestLoc, bestCost, bestResult = loc, cost, result
        end
        index = index + 1
        C_Timer.After(0, CalculateOne)
    end
    C_Timer.After(0, CalculateOne)
end

--- Route by currency ID, exact localized name, or unique substring match.
-- kind "seller" routes to the nearest merchant seen selling the currency.
function SR:RouteToCurrency(query, kind)
    if kind == "seller" then return self:RouteToCurrencySeller(query) end
    self:CancelCurrencyRouting()
    if QR.MultiRoute and QR.MultiRoute.CancelSelection then QR.MultiRoute:CancelSelection() end
    local currencyID = tonumber(query)
    if not currencyID and type(query) == "string" then
        local name = string_lower(query):match("^%s*(.-)%s*$")
        if name ~= "" then
            local known = self:GetKnownCurrencies(true)
            for _, currency in ipairs(known) do
                if string_lower(currency.name) == name then currencyID = currency.currencyID; break end
            end
            if not currencyID then
                local matches = {}
                for _, currency in ipairs(known) do
                    if string_lower(currency.name):find(name, 1, true) then
                        matches[#matches + 1] = currency.currencyID
                    end
                end
                if #matches == 1 then
                    currencyID = matches[1]
                end
            end
        end
    end
    if not currencyID or #self:GetCurrencyLocations(currencyID) == 0 then
        if currencyID and QR.DataCollection then
            pcall(QR.DataCollection.RecordMissingVendor, QR.DataCollection, currencyID, "route")
        end
        QR:Print(QR.L["CURRENCY_VENDOR_NONE"])
        return false
    end
    QR:Log("INFO", "Routing to currency vendor: " .. tostring(currencyID))
    -- Taken before the vendor search, which spans frames: a window the player
    -- closes while it runs stays closed when the route arrives.
    local closes = QR.MainFrame and QR.MainFrame.closeCount
    self:FindNearestCurrencyVendorAsync(currencyID, function(loc, _, bestResult, reason)
        if not loc then
            QR:Print(QR.L[reason == "position_changed" and "CURRENCY_VENDOR_MOVED"
                or reason == "vendor_unavailable" and "CURRENCY_VENDOR_NONE"
                or reason == "position_unavailable" and "DESTINATION_UNAVAILABLE" or "NO_PATH_FOUND"])
            return
        end
        if QR.POIRouting then
            local title = loc.name .. " — " .. GetCurrencyName(currencyID)
            QR.POIRouting:RouteToMapPosition(loc.mapID, loc.x, loc.y, closes, bestResult, title, "currency")
            if QR.DestinationSearch and QR.DestinationSearch.SetSearchText then
                QR.DestinationSearch:SetSearchText(title)
            end
            QR:Print(QR.L[loc.source == "merchant" and "CURRENCY_VENDOR_OBSERVED" or "CATALOG_LOCATION"])
        end
    end)
    return true
end

--- Route to the nearest seller: a merchant this character saw selling the
-- currency, or an NPC from QR.CurrencySources.
function SR:RouteToCurrencySeller(currencyID)
    self:CancelCurrencyRouting()
    if QR.MultiRoute and QR.MultiRoute.CancelSelection then QR.MultiRoute:CancelSelection() end
    if not IsFinite(currencyID) or #self:GetCurrencySellers(currencyID) == 0 then
        QR:Print(QR.L["CURRENCY_SELLER_NONE"])
        return false
    end
    QR:Log("INFO", "Routing to currency seller: " .. tostring(currencyID))
    local closes = QR.MainFrame and QR.MainFrame.closeCount
    self:FindNearestCurrencyVendorAsync(currencyID, function(loc, _, bestResult, reason)
        if not loc then
            QR:Print(QR.L[reason == "position_changed" and "CURRENCY_VENDOR_MOVED"
                or reason == "vendor_unavailable" and "CURRENCY_SELLER_NONE"
                or reason == "position_unavailable" and "DESTINATION_UNAVAILABLE" or "NO_PATH_FOUND"])
            return
        end
        if QR.POIRouting then
            local title = loc.name .. " — " .. GetCurrencyName(currencyID)
            QR.POIRouting:RouteToMapPosition(loc.mapID, loc.x, loc.y, closes, bestResult, title, "currency")
            if QR.DestinationSearch and QR.DestinationSearch.SetSearchText then
                QR.DestinationSearch:SetSearchText(title)
            end
            QR:Print(QR.L[loc.source == "merchant" and "CURRENCY_VENDOR_OBSERVED" or "CURRENCY_SOURCE_LISTED"])
        end
    end, "seller")
    return true
end

function SR:Initialize()
    L = QR.L
    if not self.eventFrame then
        self.eventFrame = CreateFrame("Frame")
        self.eventFrame:RegisterEvent("MERCHANT_SHOW")
        self.eventFrame:RegisterEvent("MERCHANT_UPDATE")
        self.eventFrame:RegisterEvent("MERCHANT_CLOSED")
        self.eventFrame:SetScript("OnEvent", function(_, event)
            if event == "MERCHANT_SHOW" then SR._merchantOpen = true end
            if event == "MERCHANT_CLOSED" then SR._merchantOpen = false end
            if SR._merchantTimer then SR._merchantTimer:Cancel(); SR._merchantTimer = nil end
            if SR._merchantOpen then
                SR._merchantTimer = C_Timer.NewTimer(0.2, function()
                    SR._merchantTimer = nil
                    local ok, err = pcall(SR.ObserveMerchant, SR)
                    if not ok then QR:Debug("Currency vendor observation unavailable: " .. tostring(err)) end
                end)
            end
        end)
    end
    QR:Debug("ServiceRouter initialized")
end
