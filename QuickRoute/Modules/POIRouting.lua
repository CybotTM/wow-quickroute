-- POIRouting.lua
-- Adds Ctrl+Right-click routing from the World Map canvas
local ADDON_NAME, QR = ...

-- Cache frequently-used globals for performance
local pairs, type, tostring, pcall = pairs, type, tostring, pcall
local string_format = string.format

-------------------------------------------------------------------------------
-- POIRouting Module
-------------------------------------------------------------------------------
QR.POIRouting = {
    initialized = false,
    hookRegistered = false,
}

local POIRouting = QR.POIRouting

-------------------------------------------------------------------------------
-- Core Routing
-------------------------------------------------------------------------------

--- Route to a specific map position
-- Resolves continent-level maps to zones, calculates path, and shows in UI
-- @param mapID number The destination map ID
-- @param x number X coordinate (0-1)
-- @param y number Y coordinate (0-1)
-- @param closes number|nil `MainFrame.closeCount` when the player asked, for a
--   caller that searched for the destination across frames before calling here.
--   Without it the count is taken now.
function POIRouting:RouteToMapPosition(mapID, x, y, closes, precomputedResult, customTitle, waypointSource)
    mapID, x, y = QR.PathCalculator:ResolveMapPosition(mapID, x, y)
    if not mapID then
        QR:Debug("POIRouting: invalid arguments")
        return
    end
    if QR.ServiceRouter and QR.ServiceRouter.CancelCurrencyRouting then
        QR.ServiceRouter:CancelCurrencyRouting()
    end
    if QR.MultiRoute then QR.MultiRoute:CancelSelection() end

    -- Get zone name for display
    local L = QR.L
    local zoneName = customTitle
    if not zoneName or zoneName == "" then
        zoneName = string_format((L and L["UNKNOWN"] or "Unknown") .. " (%d)", mapID)
        if C_Map and C_Map.GetMapInfo then
            local info = C_Map.GetMapInfo(mapID)
            if info and info.name then
                zoneName = info.name
            end
        end
    end

    -- A destination the player chose by hand is theirs. Claiming it and locking
    -- it means an alert or a guide step can ask for a detour but cannot quietly
    -- replace where they were going.
    --
    -- TakeOver rather than Claim: a detour must not stand against the player
    -- choosing somewhere else by hand. Refusing here made every routing entry
    -- point -- the map click, the dungeon picker, the Encounter Journal button,
    -- the vendor router -- dead for as long as a dungeon offer was pending.
    if QR.Journey then
        QR.Journey:TakeOver(QR.Journey.SOURCE.MANUAL, { mapID = mapID, x = x, y = y, title = zoneName })
        QR.Journey:Lock(QR.Journey.SOURCE.MANUAL)
    end

    QR:Debug(string_format(
        "POIRouting: routing to map %d (%s) at (%.4f, %.4f)",
        mapID, zoneName, x, y
    ))

    -- Saved before the search rather than after it. The search now spans
    -- frames, and the destination the player picked is theirs from the click,
    -- not from the moment a route for it happens to be ready.
    if QR.db then
        QR.db.lastDestination = { mapID = mapID, x = x, y = y, title = zoneName }
        QR.db.destinationLocked = true
    end

    -- The search yields between frames instead of holding the client, so
    -- everything that needs its result happens in the callback. A raised error
    -- inside the search is caught by the driver and arrives here as a failure.
    if closes == nil then closes = QR.MainFrame and QR.MainFrame.closeCount end
    if precomputedResult then
        precomputedResult.waypoint = { mapID = mapID, x = x, y = y, title = zoneName }
        precomputedResult.waypointSource = waypointSource or "service"
        if QR.UI then
            QR.UI._pendingPOIRoute = precomputedResult
            QR.UI:Show("poi-routing")
        end
        return
    end
    QR.PathCalculator:CalculatePathAsync(mapID, x, y, zoneName, function(result, failure)
        -- No route is an answer, not an error: the panel names the reason.
        -- A search that raised has already been logged by the driver.
        if not result then
            QR:Debug("POIRouting: no route, " .. tostring(failure and failure.reason))
        end
        -- Closing the window after the click is the player's later decision,
        -- so the answer does not open it again. The destination is already
        -- saved and locked above: the next time the window opens, it routes
        -- there. That covers the window hidden for combat too.
        if QR.MainFrame and QR.MainFrame:ClosedSince(closes) then
            QR:Debug("POIRouting: window closed while routing, not reopening")
            return
        end
        -- Show route in UI. Pass the calculated result via _pendingPOIRoute so
        -- RefreshRoute (triggered by SetActiveTab during Show) uses it directly
        -- instead of calculating a second time.
        if QR.UI then
            QR.UI._pendingPOIRoute = nil
            if result then
                result.waypoint = { mapID = mapID, x = x, y = y, title = zoneName }
                result.waypointSource = waypointSource or "map_click"
                QR.UI._pendingPOIRoute = result
            end
            QR.UI:Show("poi-routing")
        end
    end, { consumer = QR.ROUTE_CONSUMER.ROUTE_PANEL })
end

-------------------------------------------------------------------------------
-- World Map Hook
-------------------------------------------------------------------------------

--- Register configurable modifier+Right-click handler on the WorldMapFrame
-- Uses HookScript to avoid overriding existing handlers
function POIRouting:RegisterMapHook()
    if self.hookRegistered then
        return
    end

    if not WorldMapFrame then
        QR:Debug("POIRouting: WorldMapFrame not available, skipping hook")
        return
    end

    -- Wrap in pcall since HookScript or GetNormalizedCursorPosition may not exist
    local ok, err = pcall(function()
        -- Prefer HookScript to avoid overwriting existing handlers
        if WorldMapFrame.HookScript then
            WorldMapFrame:HookScript("OnMouseUp", function(frame, button)
                POIRouting:OnMapClick(frame, button)
            end)
        else
            -- Fallback: preserve existing handler via raw hook
            local existing = WorldMapFrame.GetScript and WorldMapFrame:GetScript("OnMouseUp")
            WorldMapFrame:SetScript("OnMouseUp", function(frame, button, ...)
                if existing then
                    existing(frame, button, ...)
                end
                POIRouting:OnMapClick(frame, button)
            end)
        end
    end)

    if ok then
        self.hookRegistered = true
        QR:Debug("POIRouting: World Map hook registered")
    else
        QR:Warn("POIRouting: Failed to hook WorldMapFrame: " .. tostring(err))
    end
end

local function IsMapClickModifierMatch()
    local mod = QR.db and QR.db.mapClickModifier or "off"
    if mod == "off" then
        return false
    elseif mod == "shift-right" then
        return IsShiftKeyDown and IsShiftKeyDown() or false
    elseif mod == "alt-right" then
        return IsAltKeyDown and IsAltKeyDown() or false
    elseif mod == "ctrl-right" then
        return IsControlKeyDown and IsControlKeyDown() or false
    end
    return false
end

--- Handle mouse click on the World Map
-- Respects QR.db.mapClickModifier ("off", "shift-right", "alt-right", "ctrl-right")
-- @param frame Frame The WorldMapFrame
-- @param button string The mouse button ("LeftButton", "RightButton", etc.)
function POIRouting:OnMapClick(frame, button)
    if button ~= "RightButton" then
        return
    end

    if not IsMapClickModifierMatch() then
        return
    end

    local mapID = nil
    if WorldMapFrame and WorldMapFrame.GetMapID then
        mapID = WorldMapFrame:GetMapID()
    end

    if not mapID then
        QR:Debug("POIRouting: no mapID from WorldMapFrame")
        return
    end

    -- Get cursor position relative to map canvas
    local cursorX, cursorY
    local posOk, posErr = pcall(function()
        if WorldMapFrame.GetNormalizedCursorPosition then
            cursorX, cursorY = WorldMapFrame:GetNormalizedCursorPosition()
        end
    end)

    if not posOk or not cursorX or not cursorY then
        QR:Debug("POIRouting: could not get cursor position: " .. tostring(posErr))
        return
    end

    -- Validate coordinates are in valid range
    if cursorX < 0 or cursorX > 1 or cursorY < 0 or cursorY > 1 then
        QR:Debug(string_format(
            "POIRouting: cursor position out of range (%.4f, %.4f)", cursorX, cursorY
        ))
        return
    end

    self:RouteToMapPosition(mapID, cursorX, cursorY)
end

-------------------------------------------------------------------------------
-- Dungeon Entrance Pin Hook
-------------------------------------------------------------------------------

--- Hook dungeon entrance map pins for configurable modifier+Right-click routing
-- DungeonEntrancePinMixin is Blizzard's pin template for dungeon entrances
-- on the world map. We post-hook OnMouseClickAction to intercept modifier+Right-click.
function POIRouting:RegisterDungeonPinHook()
    if not WorldMapFrame then return end

    local ok, err = pcall(function()
        if DungeonEntrancePinMixin and DungeonEntrancePinMixin.OnMouseClickAction then
            hooksecurefunc(DungeonEntrancePinMixin, "OnMouseClickAction", function(pin, button)
                if button ~= "RightButton" then return end
                if not IsMapClickModifierMatch() then return end
                if not pin or not QR.IsPublicPositiveInt(pin.journalInstanceID) then return end

                if QR.DungeonData then
                    local inst = QR.DungeonData:GetInstance(pin.journalInstanceID)
                    if inst and inst.zoneMapID and inst.x and inst.y then
                        POIRouting:RouteToMapPosition(inst.zoneMapID, inst.x, inst.y, nil, nil, inst.name)
                    end
                end
            end)
            QR:Debug("POIRouting: Dungeon pin hook registered")
        else
            QR:Debug("POIRouting: DungeonEntrancePinMixin not available, pin hook skipped")
        end
    end)

    if not ok then
        QR:Debug("POIRouting: Failed to hook dungeon pins: " .. tostring(err))
    end
end

-------------------------------------------------------------------------------
-- Initialization
-------------------------------------------------------------------------------

--- Initialize the POIRouting module
-- Called from QuickRoute:OnPlayerLogin
function POIRouting:Initialize()
    if self.initialized then
        return
    end
    self.initialized = true

    self:RegisterMapHook()
    self:RegisterDungeonPinHook()
    QR:Debug("POIRouting initialized")
end
