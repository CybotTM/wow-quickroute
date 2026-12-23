-- ContextMenus.lua
-- Native Blizzard context menu entries via Menu.ModifyMenu (Retail 11.0+).
-- Gracefully no-ops on clients without Menu.ModifyMenu (e.g., Forever).
local ADDON_NAME, QR = ...

local pcall, type, ipairs = pcall, type, ipairs

QR.ContextMenus = {
    initialized = false,
    registered = {},
}

local CM = QR.ContextMenus

local function Enabled()
    return not (QR.db and QR.db.showContextMenus == false)
end

local function IsPublicNumber(val)
    return not (issecretvalue and issecretvalue(val)) and type(val) == "number" and val == val
end

local function RouteToQuest(questID)
    if not IsPublicNumber(questID) or questID <= 0 then return end
    if QR.Catalog and QR.Catalog.RouteToQuest then
        QR.Catalog:RouteToQuest(questID, "target")
        return
    end
    if QR.WaypointIntegration and QR.WaypointIntegration.GetQuestWaypoint then
        local wp = QR.WaypointIntegration:GetQuestWaypoint(questID, true)
        if wp and wp.mapID and QR.POIRouting then
            QR.POIRouting:RouteToMapPosition(wp.mapID, wp.x or 0.5, wp.y or 0.5)
        end
    end
end

local function RouteToUnit(unit)
    if (issecretvalue and issecretvalue(unit)) or type(unit) ~= "string" or unit == "player" then return end
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local ok, mapID, x, y = pcall(function()
        local m = C_Map.GetBestMapForUnit(unit)
        if not IsPublicNumber(m) or m <= 0 then return nil end
        local pos = C_Map.GetPlayerMapPosition(m, unit)
        if not pos or (issecretvalue and issecretvalue(pos)) then return nil end
        local px, py = pos.x, pos.y
        if pos.GetXY then px, py = pos:GetXY() end
        if IsPublicNumber(px) and IsPublicNumber(py) then return m, px, py end
    end)
    if ok and mapID and x and y and QR.POIRouting then
        QR.POIRouting:RouteToMapPosition(mapID, x, y)
    end
end

local function RouteToLFGEntry(contextData)
    if type(contextData) ~= "table" or not IsPublicNumber(contextData.resultID) then return end
    if QR.DungeonTravelOffer and QR.DungeonTravelOffer.ResolveInstance then
        local instanceID, inst = QR.DungeonTravelOffer:ResolveInstance(contextData.resultID)
        if instanceID and inst and inst.zoneMapID and QR.POIRouting then
            QR.POIRouting:RouteToMapPosition(inst.zoneMapID, inst.x or 0.5, inst.y or 0.5, nil, nil, inst.name)
            return
        end
    end
    local lfg = _G.C_LFGList
    local ej = _G.C_EncounterJournal
    if not (lfg and lfg.GetSearchResultInfo and QR.DungeonData) then return end
    local ok, info = pcall(lfg.GetSearchResultInfo, contextData.resultID)
    if not ok or type(info) ~= "table" then return end
    local activityID = info.activityIDs and info.activityIDs[1] or info.activityID
    if not IsPublicNumber(activityID) then return end
    if lfg.GetActivityInfoTable and ej and ej.GetInstanceForGameMap and QR.DungeonData.GetInstance then
        local okAct, actInfo = pcall(lfg.GetActivityInfoTable, activityID)
        local gameMapID = okAct and type(actInfo) == "table" and actInfo.mapID
        if IsPublicNumber(gameMapID) then
            local okInst, journalID = pcall(ej.GetInstanceForGameMap, gameMapID)
            local inst = okInst and IsPublicNumber(journalID) and QR.DungeonData:GetInstance(journalID)
            if inst and inst.zoneMapID and QR.POIRouting then
                QR.POIRouting:RouteToMapPosition(inst.zoneMapID, inst.x or 0.5, inst.y or 0.5, nil, nil, inst.name)
            end
        end
    end
end

local function HookTag(tag, handler)
    local Menu = _G.Menu
    if not (Menu and type(Menu.ModifyMenu) == "function") then return false end
    local ok = pcall(Menu.ModifyMenu, tag, function(owner, rootDescription, contextData)
        if not Enabled() then return end
        if not (rootDescription and rootDescription.CreateButton) then return end
        handler(owner, rootDescription, contextData)
    end)
    if ok then
        CM.registered[tag] = true
    end
    return ok
end

function CM:RegisterMenus()
    local L = QR.L or {}
    local routeLabel = L["CTX_ROUTE_WITH_QR"] or "Route with QuickRoute"

    -- 1. Quest Tracker & Quest Log
    for _, tag in ipairs({ "MENU_QUEST_OBJECTIVE_TRACKER", "MENU_QUEST_MAP_LOG_TITLE" }) do
        HookTag(tag, function(_, rootDescription, contextData)
            local questID = contextData and contextData.questID
            if IsPublicNumber(questID) and questID > 0 then
                rootDescription:CreateDivider()
                rootDescription:CreateButton(routeLabel, function() RouteToQuest(questID) end)
            end
        end)
    end

    -- 2. Party / Raid Player Units (non-secret coordinates only)
    for _, tag in ipairs({ "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER" }) do
        HookTag(tag, function(_, rootDescription, contextData)
            local unit = contextData and contextData.unit
            if (issecretvalue and issecretvalue(unit)) or type(unit) ~= "string" or unit == "player" then return end
            rootDescription:CreateButton(L["CTX_ROUTE_TO_PLAYER"] or routeLabel, function() RouteToUnit(unit) end)
        end)
    end

    -- 3. Group Finder (LFG Search Entry)
    HookTag("MENU_LFG_FRAME_SEARCH_ENTRY", function(_, rootDescription, contextData)
        if contextData and IsPublicNumber(contextData.resultID) then
            rootDescription:CreateButton(L["CTX_ROUTE_TO_ENTRANCE"] or routeLabel, function() RouteToLFGEntry(contextData) end)
        end
    end)
end

function CM:Initialize()
    if self.initialized then return end
    self.initialized = true
    local Menu = _G.Menu
    if Menu and type(Menu.ModifyMenu) == "function" then
        self:RegisterMenus()
    end
    QR:Debug("ContextMenus initialized")
end
