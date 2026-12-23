#!/usr/bin/env python3
"""Render the current route, teleport inventory, quick list and quest gallery.

Uses render_player_review's CLI and explicit simulated collection/locale. The
route uses the shipped Aberrus entrance; the quest view uses the simulator's
declared The Lost Expedition quest and C_QuestLog waypoint. Player position is
an explicit input, while graph costs, route steps, names, icons and recommended
quest teleports come from the actual addon. Nothing is cropped or drawn later.
All scenes retain UIParent-owned secure buttons by remaining unfiltered.
"""
import importlib.util
from pathlib import Path


REPO = Path(__file__).resolve().parents[1]

SETUP = r'''
        QR_DOC.HideOverlapping({"PlayerFrame", "TargetFrame", "PartyFrame", "CompactRaidFrameManager", "GameMenuFrame"})
        QR.db.windowScale = 1.3
        QR.db.autoWaypoint = false
        QR.db.routeViewMode = "window"
        local position = {mapID=84,x=.4965,y=.8725}
        C_Map.GetBestMapForUnit = function(unit)
            if unit == "player" then return position.mapID end
        end
        C_Map.GetPlayerMapPosition = function(mapID, unit)
            if unit == "player" and mapID == position.mapID then
                return CreateVector2D(position.x,position.y)
            end
        end
        local function settle(action)
            local after, pending = C_Timer.After, {}
            C_Timer.After = function(delay, callback)
                if delay == 0 then pending[#pending+1] = callback else after(delay, callback) end
            end
            local ok, err = pcall(function()
                action()
                for _=1,500 do
                    local callback = table.remove(pending,1)
                    if callback then
                        callback()
                    elseif QR.PathCalculator and QR.PathCalculator.asyncRunning then
                        QR.PathCalculator:ResumeAsync()
                    else
                        return
                    end
                end
                error("Gallery scene exceeded its callback budget")
            end)
            C_Timer.After = after
            if not ok then error(err) end
        end
        QR_DOC.RebuildGraph()
'''

ROUTE = SETUP + r'''
        QR_DOC.HideOverlapping({"ObjectiveTrackerFrame"})
        local entrance = QR.DungeonData:GetInstance(1208)
        assert(entrance and entrance.zoneMapID == 2133 and entrance.x and entrance.y,
            "Expected shipped Aberrus entrance")
        settle(function() QR.DestinationSearch:SelectResult(entrance) end)
        assert(#QR.UI.stepLabels > 1, "Aberrus example must show the computed travel steps")
        QR.MainFrame:Show("route")
'''

TRACKER = ROUTE + r'''
        QR.RouteTracker:SwitchToCompact()
        assert(QR.RouteTracker.isShowing and not QR.MainFrame.isShowing,
            "Compact must close the window and open the tracker")
        local tracker = QR.RouteTracker.frame
        tracker:SetScale(1.4)
        tracker:ClearAllPoints()
        tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -190)
        QR_DOC.Reposition()
'''

WAYFINDER = SETUP + r'''
        QR.DestinationSearch:Show()
        assert(QR.DestinationSearch.isShowing, "The Wayfinder spotlight must be open")
'''

TELEPORTS = SETUP + r'''
        QR_DOC.HideOverlapping({"ObjectiveTrackerFrame"})
        QR.db.atlasFilter = "owned"
        QR.db.atlasView = "tiles"
        QR.TeleportPanel:SetView("tiles")
        QR.TeleportPanel:Show()
        assert(QR.TeleportPanel.atlasFrame:IsShown(), "Teleport Atlas must be visible")
        QR_DOC.Reposition()
'''

QUICK = SETUP + r'''
        QR_DOC.HideOverlapping({"ObjectiveTrackerFrame", "MinimapCluster"})
        QR.TeleportPanel:SetView("journal")
        QR.TeleportPanel:Show()
        QR_DOC.Reposition()
'''

QUEST = SETUP + r'''
        -- The native simulator tracker owns this explicit example quest.
        -- Its title/waypoint/objectives are not replaced by this renderer.
        position.mapID, position.x, position.y = 630, .40, .40
        QR_DOC.RebuildGraph()
        local questID = 80000
        local waypoint = QR.WaypointIntegration:GetQuestWaypoint(questID, true)
        assert(waypoint and waypoint.mapID and waypoint.x and waypoint.y,
            "Simulator quest must expose its actual C_QuestLog waypoint")
        local title = C_QuestLog.GetTitleForQuestID(questID)
        assert(title and title ~= "", "Simulator quest must have its seeded title")
        QR.db.questButtonMode = "all"
        ObjectiveTrackerFrame:Show()
        if QuestObjectiveTracker and ObjectiveTrackerFrame.AddModule then
            pcall(ObjectiveTrackerFrame.AddModule, ObjectiveTrackerFrame, QuestObjectiveTracker)
            if QuestObjectiveTracker.MarkDirty then QuestObjectiveTracker:MarkDirty() end
            if ObjectiveTrackerFrame.Update then pcall(ObjectiveTrackerFrame.Update, ObjectiveTrackerFrame) end
            if QuestObjectiveTracker.Update then pcall(QuestObjectiveTracker.Update, QuestObjectiveTracker) end
        end
        settle(function()
            QR.DestinationSearch:SelectResult({questID=questID,name=title})
            QR.QuestTeleportButtons:RefreshButtons()
        end)
        local main = QR.MainFrame.frame
        QR.MainFrame:Show("route")
        main:ClearAllPoints()
        main:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 36, -110)
        settle(function()
            QR.QuestTeleportButtons:RefreshButtons()
        end)
        QR.QuestTeleportButtons:OnUpdate(1)
        local button = QR.QuestTeleportButtons.activeButtons[questID]
        assert(button and button:IsShown(), "Quest example must show its computed teleport recommendation")
        assert(#QR.UI.stepLabels > 0, "Quest example must show its computed route")
        QR_DOC.Reposition()
'''


def main():
    spec = importlib.util.spec_from_file_location(
        "render_player_review", REPO / "scripts/render_player_review.py"
    )
    renderer = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(renderer)
    renderer.__doc__ = __doc__
    renderer.VIEWS = {
        "gallery-route": ("", ROUTE, 1600, 1000),
        "gallery-tracker": ("", TRACKER, 1600, 1000),
        "gallery-wayfinder": ("", WAYFINDER, 1600, 1000),
        "gallery-teleports": ("", TELEPORTS, 1600, 1000),
        "gallery-quick": ("", QUICK, 1366, 768),
        "gallery-quest": ("", QUEST, 1600, 1000),
    }
    renderer.main()


if __name__ == "__main__":
    main()
