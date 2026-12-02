local T, QR, MockWoW = ...

local function withMerchant(fn)
    local saved = { db = QR.db, UnitGUID = _G.UnitGUID, UnitName = _G.UnitName,
        merchant = _G.C_MerchantFrame, currency = _G.C_CurrencyInfo, time = _G.time,
        map = C_Map, pc = QR.PathCalculator, catalog = QR.Catalog, faction = MockWoW.config.playerFaction,
        sources = QR.CurrencySources }
    QR.db = { currencyVendors = {} }
    QR.Catalog = nil
    QR.CurrencySources = {}
    _G.UnitGUID = function(unit)
        return unit == "player" and "Player-1-A" or "Creature-0-1-2-3-12345-0001"
    end
    _G.UnitName = function() return "Token Merchant" end
    _G.C_MerchantFrame = { GetMerchantCurrencies = function() return { 2003, 3008 } end }
    _G.C_CurrencyInfo = { GetCurrencyInfo = function(id)
        return { name = id == 2003 and "Dragon Isles Supplies" or "Valorstones" }
    end }
    _G.time = function() return 100000 end
    C_Map = { GetBestMapForUnit = function() return 84 end,
        GetPlayerMapPosition = function() return { x = 0.3, y = 0.7 } end }
    MockWoW.config.playerFaction = "Alliance"
    QR.PlayerInfo:InvalidateCache()
    local ok, err = pcall(fn)
    QR.db, _G.UnitGUID, _G.UnitName = saved.db, saved.UnitGUID, saved.UnitName
    _G.C_MerchantFrame, _G.C_CurrencyInfo, _G.time = saved.merchant, saved.currency, saved.time
    C_Map, QR.PathCalculator = saved.map, saved.pc
    QR.Catalog, QR.CurrencySources = saved.catalog, saved.sources
    MockWoW.config.playerFaction = saved.faction
    QR.PlayerInfo:InvalidateCache()
    if not ok then error(err) end
end

T:run("Currency vendors: merchant observations retain accepted currencies and position", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        local vendors = QR.ServiceRouter:GetCurrencyLocations(2003)
        t:assertEqual(1, #vendors, "One observed vendor accepts supplies")
        if vendors[1] then
            t:assertEqual(84, vendors[1].mapID, "Observed map is Stormwind")
            t:assertEqual(0.3, vendors[1].x, "Observed interaction x is retained")
            t:assertEqual("Token Merchant", vendors[1].name, "Merchant name retained")
        end
        t:assertEqual(0, #QR.ServiceRouter:GetCurrencyLocations(9999), "Unknown currency has no invented vendors")
        t:assertEqual(2, #QR.ServiceRouter:GetKnownCurrencies(), "Two accepted currencies are searchable")
    end)
end)

T:run("Currency vendors: a merchant is kept when the GUID's server ID is not a number", function(t)
    withMerchant(function()
        -- Patch 12.1.7 obfuscates the server and spawn ID parts of creature
        -- GUIDs (Warcraft Wiki, Patch 12.1.7/API changes); the form of the
        -- new value is not stated.
        _G.UnitGUID = function(unit)
            return unit == "player" and "Player-1-A" or "Creature-0-9fA3c1-2-3-12345-x7Qe0b"
        end
        QR.ServiceRouter:ObserveMerchant()
        local vendors = QR.ServiceRouter:GetCurrencyLocations(2003)
        t:assertEqual(1, #vendors, "the merchant is observed, got " .. #vendors)
        t:assertEqual(12345, vendors[1] and vendors[1].npcID, "with its NPC ID, got " .. tostring(vendors[1] and vendors[1].npcID))
    end)
end)

T:run("Currency vendors: observations cannot grant another character access", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        _G.UnitGUID = function() return "Player-1-B" end
        t:assertEqual(0, #QR.ServiceRouter:GetCurrencyLocations(2003), "Other character sees no unverified vendors")
    end)
end)

T:run("Currency vendors: invalid coordinates and non-creature merchants are discarded", function(t)
    withMerchant(function()
        C_Map.GetPlayerMapPosition = function() return { x = 0 / 0, y = 0.7 } end
        QR.ServiceRouter:ObserveMerchant()
        t:assertEqual(0, #QR.ServiceRouter:GetCurrencyLocations(2003), "NaN position is not saved")
        C_Map.GetPlayerMapPosition = function() return { x = 0.3, y = 0.7 } end
        _G.UnitGUID = function(unit) return unit == "player" and "Player-1-A" or "Player-1-B" end
        QR.ServiceRouter:ObserveMerchant()
        t:assertEqual(0, #QR.ServiceRouter:GetKnownCurrencies(), "Player mount vendor is not stored as permanent NPC")
    end)
end)

T:run("Currency vendors: nearest uses travel time and skips invalid path costs", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        C_Map.GetBestMapForUnit = function() return 85 end
        QR.ServiceRouter:ObserveMerchant()
        QR.PathCalculator = { CalculatePath = function(_, mapID)
            return { totalTime = mapID == 85 and 25 or 100 }
        end }
        local loc, cost = QR.ServiceRouter:FindNearestCurrencyVendor(2003)
        t:assertEqual(85, loc and loc.mapID, "Teleport-accessible vendor wins by travel time")
        t:assertEqual(25, cost, "Shortest estimated travel time returned")
        QR.PathCalculator.CalculatePath = function() return { totalTime = -1 } end
        t:assertNil(QR.ServiceRouter:FindNearestCurrencyVendor(2003), "Negative path estimates never win")
    end)
end)

T:run("Currency vendors: repeated observations replace entries and bound saved history", function(t)
    withMerchant(function()
        for i = 1, 505 do
            _G.UnitGUID = function(unit)
                return unit == "player" and "Player-1-A" or ("Creature-0-1-2-3-" .. i .. "-0001")
            end
            QR.ServiceRouter:ObserveMerchant()
        end
        local count = 0
        for _ in pairs(QR.db.currencyVendors) do count = count + 1 end
        t:assertEqual(500, count, "Saved merchant history is capped at 500 locations")
        QR.ServiceRouter:ObserveMerchant()
        count = 0
        for _ in pairs(QR.db.currencyVendors) do count = count + 1 end
        t:assertEqual(500, count, "Revisiting does not grow history")
    end)
end)

T:run("Currency vendors: search exposes localized currency names and fastest route action", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        local results = QR.DestinationSearch:CollectResults("supplies")
        local currencyRows = 0
        for _, row in ipairs(results.currencies or {}) do
            if row.currencyID then currencyRows = currencyRows + 1 end
        end
        t:assertEqual(1, currencyRows, "Name search finds the observed currency")
        if results.currencies and results.currencies[1] then
            t:assertEqual(2003, results.currencies[1].currencyID, "Result identifies spending currency")
        end
        t:assertEqual(2, #(results.currencies or {}), "followed by the one observed vendor")
    end)
end)

T:run("Currency vendors: async search yields between vendors and cancellation cannot publish", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        C_Map.GetBestMapForUnit = function() return 85 end
        QR.ServiceRouter:ObserveMerchant()
        local after = C_Timer.After
        local pending, calls, published = {}, 0, 0
        C_Timer.After = function(_, callback) pending[#pending + 1] = callback end
        QR.PathCalculator = { CalculatePath = function()
            calls = calls + 1
            return { totalTime = 20 }
        end }
        local ok, err = pcall(function()
            QR.ServiceRouter:FindNearestCurrencyVendorAsync(2003, function() published = published + 1 end)
            t:assertEqual(0, calls, "Search does no path work in the click handler")
            pending[1]()
            t:assertEqual(1, calls, "One candidate calculated per callback")
            QR.ServiceRouter:CancelCurrencyRouting()
            for index = 2, #pending do pending[index]() end
            t:assertEqual(0, published, "Canceled vendor choice never publishes over another route")
        end)
        C_Timer.After = after
        if not ok then error(err) end
    end)
end)

T:run("Currency vendors: a loaded merchant with no currency costs removes stale acceptance", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        _G.C_MerchantFrame.GetMerchantCurrencies = function() return {} end
        local oldCount = _G.GetMerchantNumItems
        _G.GetMerchantNumItems = function() return 5 end
        QR.ServiceRouter:ObserveMerchant()
        _G.GetMerchantNumItems = oldCount
        t:assertEqual(0, #QR.ServiceRouter:GetCurrencyLocations(2003), "Removed currency offering is not recommended again")
    end)
end)

T:run("Currency vendors: unvisited catalogue locations merge with observed precedence", function(t)
    withMerchant(function()
        QR.Catalog = { GetCurrencyLocations = function()
            return {
                {npcID = 12345, name = "Old Position", mapID = 84, x = 0.2, y = 0.2, source = "catalogue"},
                {npcID = 999, name = "New Seller", mapID = 85, x = 0.4, y = 0.4, source = "catalogue"},
            }
        end }
        t:assertEqual(2, #QR.ServiceRouter:GetCurrencyLocations(2003), "Unvisited source vendors are available before merchant interaction")
        QR.ServiceRouter:ObserveMerchant()
        local results = QR.ServiceRouter:GetCurrencyLocations(2003)
        t:assertEqual(2, #results, "Observed vendor replaces the same NPC's catalogue point")
        local merchant
        for _, loc in ipairs(results) do if loc.npcID == 12345 then merchant = loc end end
        t:assertEqual(0.3, merchant and merchant.x, "Observed interaction position has precedence")
        QR.db.currencyVendors.corrupt = {character = "Player-1-A", faction = "Alliance", source = "merchant",
            name = "Broken", mapID = 84, x = 0.4, y = 0.5, currencies = {[2003] = true}}
        t:assertEqual(2, #QR.ServiceRouter:GetCurrencyLocations(2003), "Corrupted NPC identity is discarded during merge")
    end)
end)

T:run("Currency vendors: origin changes restart comparison without mixing travel estimates", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        C_Map.GetBestMapForUnit = function() return 85 end
        QR.ServiceRouter:ObserveMerchant()
        local origin, pending, routed, calls = 84, {}, nil, 0
        C_Map.GetBestMapForUnit = function() return origin end
        QR.PathCalculator = { CalculatePath = function(_, mapID)
            calls = calls + 1
            return {totalTime = origin == mapID and 10 or 90}
        end }
        local savedAfter = C_Timer.After
        C_Timer.After = function(_, callback) pending[#pending + 1] = callback end
        local ok, err = pcall(function()
            QR.ServiceRouter:FindNearestCurrencyVendorAsync(2003, function(loc) routed = loc end)
            pending[1]()
            origin = 85
            local index = 2
            while pending[index] do pending[index](); index = index + 1 end
            t:assertEqual(85, routed and routed.mapID, "New origin chooses its own nearest vendor")
            t:assertEqual(3, calls, "Old-origin first comparison is discarded and both candidates are recomputed")
        end)
        C_Timer.After = savedAfter
        if not ok then error(err) end
    end)
end)

T:run("Currency vendors: sustained movement aborts after bounded restarts", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        local pending, reason, calls, x = {}, nil, 0, 0.3
        C_Map.GetPlayerMapPosition = function() return {x = x, y = 0.5} end
        QR.PathCalculator = {CalculatePath = function() calls = calls + 1; return {totalTime = 10} end}
        local savedAfter = C_Timer.After
        C_Timer.After = function(_, callback) pending[#pending + 1] = callback end
        local ok, err = pcall(function()
            QR.ServiceRouter:FindNearestCurrencyVendorAsync(2003, function(_, _, _, why) reason = why end)
            for index = 1, 10 do
                if not pending[index] then break end
                x = x + 0.02
                pending[index]()
            end
            t:assertEqual("position_changed", reason, "Ongoing movement reports why comparison stopped")
            t:assertEqual(2, calls, "Only two restart calculations are allowed")
        end)
        C_Timer.After = savedAfter
        if not ok then error(err) end
    end)
end)

T:run("Currency vendors: picker allows explicit vendor selection and return to currencies", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        local ds = QR.DestinationSearch
        local oldShowing, oldCurrency, oldSelected, oldFrame = ds.isShowing, ds._currencyOnly, ds._selectedCurrencyID, ds.frame
        ds:ShowCurrencyDropdown()
        local entry
        for _, row in ipairs(ds.rows) do if row._entryData and row._entryData.currencyID == 2003 then entry = row._entryData; break end end
        t:assertTrue(entry and entry.selectCurrency, "Currency picker row opens its vendor choices")
        ds:SelectResult(entry)
        t:assertEqual(2003, ds._selectedCurrencyID, "Selected currency is retained while viewing vendors")
        local direct, fastest, back
        for _, row in ipairs(ds.rows) do
            local data = row._entryData
            if data and data.source == "merchant" then direct = data end
            if data and data.currencyID == 2003 then fastest = data end
            if data and data.currencyBack then back = data end
        end
        t:assertNotNil(direct, "Individual observed vendor has a direct route row")
        t:assertNotNil(fastest, "Fastest eligible vendor action remains available")
        ds:SelectResult(back)
        t:assertNil(ds._selectedCurrencyID, "Back control returns to currency list")
        ds:HideDropdown()
        ds.isShowing, ds._currencyOnly, ds._selectedCurrencyID = oldShowing, oldCurrency, oldSelected
        if oldFrame and oldShowing then oldFrame:Show() end
    end)
end)

T:run("Currency vendors: changed merchant acceptance suppresses obsolete catalogue costs", function(t)
    withMerchant(function()
        QR.Catalog = {GetCurrencyLocations = function()
            return {{npcID=12345,name="Reference Seller",mapID=84,x=0.2,y=0.2,source="catalogue"}}
        end}
        _G.C_MerchantFrame.GetMerchantCurrencies = function() return {3008} end
        QR.ServiceRouter:ObserveMerchant()
        t:assertEqual(0, #QR.ServiceRouter:GetCurrencyLocations(2003), "Observed absence of a cost suppresses the old catalogue offering")
        _G.C_MerchantFrame.GetMerchantCurrencies = function() return {} end
        local count = _G.GetMerchantNumItems
        _G.GetMerchantNumItems = function() return 5 end
        QR.ServiceRouter:ObserveMerchant()
        _G.GetMerchantNumItems = count
        t:assertEqual(0, #QR.ServiceRouter:GetCurrencyLocations(3008), "Loaded merchant with no currency costs suppresses every old reference cost")
        t:assertEqual(1, #QR.ServiceRouter:GetCurrencyLocations(), "Bounded negative observation remains for this character")
    end)
end)

T:run("Currency vendors: stale explicit picker selection cannot route after accepted cost disappears", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        local ds, savedPOI = QR.DestinationSearch, QR.POIRouting
        local savedRefresh = ds.RefreshDropdown
        local vendor = QR.ServiceRouter:GetCurrencyLocations(2003)[1]
        local routed, refreshed = 0, 0
        QR.POIRouting = {RouteToMapPosition=function() routed = routed + 1 end}
        ds.RefreshDropdown = function() refreshed = refreshed + 1 end
        _G.C_MerchantFrame.GetMerchantCurrencies = function() return {3008} end
        QR.ServiceRouter:ObserveMerchant()
        ds:SelectResult({name=vendor.name,mapID=vendor.mapID,x=vendor.x,y=vendor.y,
            vendorCurrencyID=2003,vendorLocation=vendor,source="merchant"})
        t:assertEqual(0, routed, "Displayed seller no longer accepting the currency does not start navigation")
        t:assertEqual(1, refreshed, "Stale choices refresh to show current availability")
        ds.RefreshDropdown, QR.POIRouting = savedRefresh, savedPOI
    end)
end)

T:run("Currency vendors: asynchronous winner is revalidated before publication", function(t)
    withMerchant(function()
        QR.ServiceRouter:ObserveMerchant()
        local savedAfter = C_Timer.After
        local pending, selected, reason = {}, nil, nil
        C_Timer.After = function(_, fn) pending[#pending+1] = fn end
        QR.PathCalculator = {CalculatePath=function()return {totalTime=5}end}
        QR.ServiceRouter:FindNearestCurrencyVendorAsync(2003,function(loc,_,_,why) selected,reason=loc,why end)
        pending[1]()
        _G.C_MerchantFrame.GetMerchantCurrencies = function() return {3008} end
        QR.ServiceRouter:ObserveMerchant()
        pending[2]()
        t:assertNil(selected, "A winner whose currency offer disappeared cannot be published")
        t:assertEqual("vendor_unavailable", reason, "Unavailable winner reports changed offer instead of a false fastest result")
        C_Timer.After = savedAfter
    end)
end)

T:run("Currency vendors: unavailable selected currency has explanation and back control without fastest action", function(t)
    withMerchant(function()
        local ds = QR.DestinationSearch
        local savedCurrency, savedSelected, savedShowing = ds._currencyOnly, ds._selectedCurrencyID, ds.isShowing
        ds:CreateDropdown()
        ds._currencyOnly, ds._selectedCurrencyID = true, 99999
        ds:RefreshDropdown("")
        local back, explanation, fastest = false, false, false
        for _, row in ipairs(ds.rows) do
            local entry = row._entryData
            if entry then
                if entry.currencyBack then back = true end
                if entry.currencyID then fastest = true end
                if entry.informational and entry.name == QR.L["CURRENCY_VENDOR_NONE"] then
                    explanation = true
                    t:assertNil(row:GetScript("OnClick"), "Unavailable vendor explanation is not an actionable route")
                    t:assertNil(row:GetScript("OnEnter"), "Unavailable vendor explanation does not advertise a route tooltip")
                end
            end
        end
        t:assertTrue(back, "Player can return to currencies when none of the selected vendors is accessible")
        t:assertTrue(explanation, "Missing eligible vendors are explained in the picker")
        t:assertFalse(fastest, "No fastest-vendor action is advertised without a candidate")
        ds:HideDropdown()
        ds._currencyOnly, ds._selectedCurrencyID, ds.isShowing = savedCurrency, savedSelected, savedShowing
    end)
end)

-- A search for a currency lists the vendors that take it. The first case is the
-- owner's: "Leerenlichtmergel" (currency 3316) against the shipped catalogue,
-- which showed one "fastest to reach" row and none of its vendors.
local function withCurrencyNames(names, fn)
    local saved = { currency = _G.C_CurrencyInfo, db = QR.db }
    QR.db = { currencyVendors = {} }
    _G.C_CurrencyInfo = { GetCurrencyInfo = function(id)
        return { name = names[id] or ("Currency " .. id), quantity = names[id] and 10 or 0 }
    end }
    local ok, err = pcall(fn)
    _G.C_CurrencyInfo, QR.db = saved.currency, saved.db
    if not ok then error(err, 0) end
end

T:run("Currency vendors: searching a currency lists its vendors under the fastest row", function(t)
    withCurrencyNames({ [3316] = "Leerenlichtmergel" }, function()
        local vendors = QR.ServiceRouter:GetCurrencyLocations(3316)
        t:assertTrue(#vendors > 0, "the catalogue knows vendors for 3316, got " .. #vendors)
        local rows = QR.DestinationSearch:CollectResults("Leerenlichtmergel").currencies
        t:assertEqual(1 + #vendors, #rows, "the currency row and one row per vendor")
        t:assertEqual(3316, rows[1] and rows[1].currencyID, "the fastest-vendor row comes first")
        for i = 2, #rows do
            t:assertEqual(3316, rows[i].vendorCurrencyID, "row " .. i .. " is a vendor of 3316")
            t:assertNil(rows[i].currencyID, "row " .. i .. " routes to its vendor, not to the fastest search")
        end
        local ds, savedPOI, savedRouter = QR.DestinationSearch, QR.POIRouting, QR.ServiceRouter.RouteToCurrency
        local routed, fastest
        QR.POIRouting = { RouteToMapPosition = function(_, mapID, x, y) routed = { mapID, x, y } end }
        QR.ServiceRouter.RouteToCurrency = function() fastest = true end
        local ok, err = pcall(ds.SelectResult, ds, rows[2])
        QR.POIRouting, QR.ServiceRouter.RouteToCurrency = savedPOI, savedRouter
        if not ok then error(err, 0) end
        t:assertNil(fastest, "a vendor row does not start the fastest-vendor search")
        t:assertEqual(rows[2].mapID, routed and routed[1], "a vendor row routes to that vendor's map")
        t:assertEqual(rows[2].x, routed and routed[2], "and position")
    end)
end)

T:run("Currency vendors: a misspelt currency name finds no currency", function(t)
    withCurrencyNames({ [3316] = "Leerenlichtmergel" }, function()
        local rows = QR.DestinationSearch:CollectResults("leerenlichtmerkel").currencies
        t:assertEqual(0, #rows, "the owner's query of 2026-11-15 matches no currency name")
    end)
end)

T:run("Currency vendors: a query matching many currencies lists them without vendors", function(t)
    local names = {}
    for _, id in ipairs(QR.Catalog:GetCurrencies()) do names[id] = "Coin " .. id end
    withCurrencyNames(names, function()
        local rows = QR.DestinationSearch:CollectResults("coin").currencies
        t:assertTrue(#rows > 3, "more than three currencies match, got " .. #rows)
        for _, row in ipairs(rows) do
            t:assertNil(row.vendorCurrencyID, "no vendor rows for " .. tostring(row.name))
        end
    end)
end)

T:run("Currency vendors: the currency section renders above the catalogue", function(t)
    withCurrencyNames({ [3316] = "Silvermoon Marl" }, function()
        local ds = QR.DestinationSearch
        local savedShowing = ds.isShowing
        ds:CreateDropdown()
        ds:RefreshDropdown("silver")
        local currencyHeader, catalogHeader
        for i, row in ipairs(ds.rows) do
            local text = row.nameLabel and row.nameLabel:GetText() or ""
            if not currencyHeader and text:find(QR.L["DEST_SEARCH_CURRENCIES"], 1, true) then currencyHeader = i end
            if not catalogHeader and text:find(QR.L["DEST_SEARCH_CATALOG"], 1, true) then catalogHeader = i end
        end
        t:assertNotNil(currencyHeader, "the currency section is shown")
        t:assertNotNil(catalogHeader, "the catalogue section is shown")
        t:assertTrue((currencyHeader or 0) < (catalogHeader or 0),
            "currencies before the catalogue: " .. tostring(currencyHeader) .. " < " .. tostring(catalogHeader))
        ds:HideDropdown()
        ds.isShowing = savedShowing
    end)
end)

T:run("Currency vendors: a cut vendor list keeps its more-matches line", function(t)
    withCurrencyNames({ [2003] = "Cut Supplies" }, function()
        local many = {}
        for i = 1, 150 do
            many[i] = { npcID = 5000 + i, name = "Seller " .. i, mapID = 84, x = 0.5, y = 0.5,
                source = "catalogue", currencies = { [2003] = true } }
        end
        local savedLocations, savedKnown = QR.ServiceRouter.GetCurrencyLocations, QR.ServiceRouter.GetKnownCurrencies
        QR.ServiceRouter.GetCurrencyLocations = function() return many end
        QR.ServiceRouter.GetKnownCurrencies = function() return { { currencyID = 2003, name = "Cut Supplies" } } end
        local ok, results = pcall(QR.DestinationSearch.CollectResults, QR.DestinationSearch, "cut supplies")
        QR.ServiceRouter.GetCurrencyLocations, QR.ServiceRouter.GetKnownCurrencies = savedLocations, savedKnown
        if not ok then error(results, 0) end
        t:assertEqual(102, #results.currencies, "the list stops at 102 rows")
        t:assertTrue(results.catalogMore == true, "and says there are more matches")
    end)
end)

-- C_MerchantFrame.GetItemInfo(index).currencyID names the currency an offer
-- gives (Blizzard_APIDocumentationGenerated/MerchantFrameDocumentation.lua).
T:run("Currency vendors: a merchant offering a currency is recorded as its seller", function(t)
    withMerchant(function()
        local count = _G.GetMerchantNumItems
        _G.GetMerchantNumItems = function() return 3 end
        _G.C_MerchantFrame.GetItemInfo = function(index)
            if index == 2 then return { name = "Nebulous Voidcore", currencyID = 3418 } end
            return { name = "Item " .. index }
        end
        local ok, err = pcall(function()
            QR.ServiceRouter:ObserveMerchant()
            local sellers = QR.ServiceRouter:GetCurrencySellers(3418)
            t:assertEqual(1, #sellers, "the merchant sells 3418")
            t:assertEqual(0.3, sellers[1] and sellers[1].x, "at the observed position")
            t:assertEqual(0, #QR.ServiceRouter:GetCurrencySellers(2003), "an accepted cost is not a sale")
            t:assertEqual(0, #QR.ServiceRouter:GetCurrencyLocations(3418), "a sale is not an accepted cost")
            MockWoW.config.playerFaction = "Horde"
            QR.PlayerInfo:InvalidateCache()
            t:assertEqual(0, #QR.ServiceRouter:GetCurrencySellers(3418), "the other faction sees no seller")
            MockWoW.config.playerFaction = "Alliance"
            QR.PlayerInfo:InvalidateCache()
            _G.UnitGUID = function() return "Player-1-B" end
            t:assertEqual(0, #QR.ServiceRouter:GetCurrencySellers(3418), "another character sees no seller")
        end)
        _G.GetMerchantNumItems = count
        if not ok then error(err, 0) end
    end)
end)

T:run("Currency vendors: a seller route goes to the merchant selling the currency", function(t)
    withMerchant(function()
        local count, savedAfter, savedPOI, savedPrint = _G.GetMerchantNumItems, C_Timer.After, QR.POIRouting, QR.Print
        _G.GetMerchantNumItems = function() return 1 end
        _G.C_MerchantFrame.GetItemInfo = function() return { currencyID = 3418 } end
        local pending, routed, printed = {}, nil, {}
        local ok, err = pcall(function()
            QR.ServiceRouter:ObserveMerchant()
            C_Timer.After = function(_, fn) pending[#pending + 1] = fn end
            QR.POIRouting = { RouteToMapPosition = function(_, mapID, x, y) routed = { mapID, x, y } end }
            QR.PathCalculator = { CalculatePath = function() return { totalTime = 5 } end }
            QR.Print = function(_, msg) printed[#printed + 1] = msg end
            t:assertTrue(QR.ServiceRouter:RouteToCurrency(3418, "seller"), "the seller route starts")
            local i = 1
            while pending[i] do pending[i](); i = i + 1 end
            t:assertEqual(84, routed and routed[1], "and routes to the seller's map")
            t:assertFalse(QR.ServiceRouter:RouteToCurrency(9999, "seller"), "no seller, no route")
            t:assertEqual(QR.L["CURRENCY_SELLER_NONE"], printed[#printed], "and says so")
        end)
        _G.GetMerchantNumItems, C_Timer.After, QR.POIRouting, QR.Print = count, savedAfter, savedPOI, savedPrint
        if not ok then error(err, 0) end
    end)
end)

-- The owner's case of 2026-11-16: no merchant sells the Nebulous Voidcore;
-- Orin Straylight hands it out through a weekly quest (Data/CurrencySources.lua).
T:run("Currency vendors: the shipped list names Orin Straylight for the Nebulous Voidcore", function(t)
    local found
    for _, src in ipairs(QR.CurrencySources or {}) do
        if src.currencyID == 3418 then found = src end
    end
    t:assertNotNil(found, "a source row for 3418")
    t:assertEqual(269987, found and found.npcID, "Orin Straylight")
    t:assertEqual(2393, found and found.mapID, "in Silvermoon City")
    t:assertEqual("both", found and found.faction, "for both factions")
    t:assertEqual("Orin Straylight", QR.L[found and found.nameKey], "with a name")
end)

T:run("Currency vendors: a listed source is a seller without a merchant visit", function(t)
    withMerchant(function()
        QR.CurrencySources = { { currencyID = 3418, npcID = 269987, nameKey = "ORIN_STRAYLIGHT",
            mapID = 2393, x = 0.4006, y = 0.6471, faction = "both" },
            { currencyID = 3418, npcID = 7, nameKey = "ORIN_STRAYLIGHT", mapID = 85, x = 0.5, y = 0.5, faction = "Horde" } }
        local sellers = QR.ServiceRouter:GetCurrencySellers(3418)
        t:assertEqual(1, #sellers, "the Alliance character gets the shared source only")
        local s = sellers[1] or {}
        t:assertEqual(2393, s.mapID, "on its map")
        t:assertEqual(0.4006, s.x, "at its position")
        t:assertEqual("catalogue", s.source, "marked as listed")
        t:assertEqual(269987, s.npcID, "with its npcID")
        t:assertEqual("Orin Straylight", s.name, "and its name")
        t:assertEqual(0, #QR.ServiceRouter:GetCurrencySellers(2003), "another currency gets none")
        t:assertEqual(0, #QR.ServiceRouter:GetCurrencyLocations(3418), "a source is not an accepting vendor")
        MockWoW.config.playerFaction = "Horde"
        QR.PlayerInfo:InvalidateCache()
        t:assertEqual(2, #QR.ServiceRouter:GetCurrencySellers(3418), "the Horde character gets both")
        _G.UnitGUID = function() return nil end
        t:assertEqual(2, #QR.ServiceRouter:GetCurrencySellers(3418), "the list needs no known character")
    end)
end)

T:run("Currency vendors: a visit to a listed NPC replaces its listed position", function(t)
    withMerchant(function()
        QR.CurrencySources = { { currencyID = 3418, npcID = 12345, nameKey = "ORIN_STRAYLIGHT",
            mapID = 84, x = 0.9, y = 0.9, faction = "both" } }
        local count = _G.GetMerchantNumItems
        _G.GetMerchantNumItems = function() return 1 end
        _G.C_MerchantFrame.GetItemInfo = function() return { currencyID = 3418 } end
        local ok, err = pcall(function()
            QR.ServiceRouter:ObserveMerchant()
            local sellers = QR.ServiceRouter:GetCurrencySellers(3418)
            t:assertEqual(1, #sellers, "one row for the NPC")
            t:assertEqual(0.3, sellers[1] and sellers[1].x, "at the observed position")
            t:assertEqual("merchant", sellers[1] and sellers[1].source, "from the visit")
        end)
        _G.GetMerchantNumItems = count
        if not ok then error(err, 0) end
    end)
end)

T:run("Currency vendors: a seller route to a listed source says where the position comes from", function(t)
    withMerchant(function()
        local savedAfter, savedPOI, savedPrint = C_Timer.After, QR.POIRouting, QR.Print
        QR.CurrencySources = { { currencyID = 3418, npcID = 269987, nameKey = "ORIN_STRAYLIGHT",
            mapID = 2393, x = 0.4006, y = 0.6471, faction = "both" } }
        local pending, routed, printed = {}, nil, {}
        local ok, err = pcall(function()
            C_Timer.After = function(_, fn) pending[#pending + 1] = fn end
            QR.POIRouting = { RouteToMapPosition = function(_, mapID, x, y) routed = { mapID, x, y } end }
            QR.PathCalculator = { CalculatePath = function() return { totalTime = 5 } end }
            QR.Print = function(_, msg) printed[#printed + 1] = msg end
            t:assertTrue(QR.ServiceRouter:RouteToCurrency(3418, "seller"), "the seller route starts")
            local i = 1
            while pending[i] do pending[i](); i = i + 1 end
            t:assertEqual(2393, routed and routed[1], "to Orin's map")
            t:assertEqual(0.6471, routed and routed[3], "at Orin's position")
            t:assertEqual(QR.L["CURRENCY_SOURCE_LISTED"], printed[#printed], "and names the list as the source")
        end)
        C_Timer.After, QR.POIRouting, QR.Print = savedAfter, savedPOI, savedPrint
        if not ok then error(err, 0) end
    end)
end)
