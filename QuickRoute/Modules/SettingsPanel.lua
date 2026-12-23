-- SettingsPanel.lua
-- Settings panel for WoW Interface Options
-- Uses native Settings API (vertical layout + Diagnostics subcategory)
local ADDON_NAME, QR = ...

local pairs, ipairs, pcall, type = pairs, ipairs, pcall, type
local string_format = string.format

-------------------------------------------------------------------------------
-- SettingsPanel Module
-------------------------------------------------------------------------------
QR.SettingsPanel = {
    panel = nil,
    category = nil,
    diagnosticsCategory = nil,
    controls = {},
    initialized = false,
}

local SettingsPanel = QR.SettingsPanel

-- Localization shorthand (set during init)
local L

local function GetDefault(dbKey, fallback)
    if QR.DEFAULTS and QR.DEFAULTS[dbKey] ~= nil then
        return QR.DEFAULTS[dbKey]
    end
    return fallback
end

-------------------------------------------------------------------------------
-- Native Settings API Helpers
-------------------------------------------------------------------------------

local function AddSectionHeader(layout, title)
    if not layout or not title then return end
    local createHeader = _G.CreateSettingsListSectionHeaderInitializer
    if type(createHeader) == "function" then
        local ok, init = pcall(createHeader, title)
        if ok and init and layout.AddInitializer then
            layout:AddInitializer(init)
            return
        end
    end
    if Settings and Settings.CreateElementInitializer and layout.AddInitializer then
        local ok, init = pcall(Settings.CreateElementInitializer, "SettingsListSectionHeaderTemplate", { name = title })
        if ok and init then
            layout:AddInitializer(init)
        end
    end
end

--- Register a proxy checkbox that reads/writes QR.db[key]
local function RegisterCheckbox(category, label, tooltip, dbKey, onChange)
    local defaultVal = GetDefault(dbKey, false) and true or false
    local setting = Settings.RegisterProxySetting(
        category,
        "QuickRoute_" .. dbKey,
        Settings.VarType.Boolean,
        label,
        defaultVal,
        function()
            if QR.db and QR.db[dbKey] ~= nil then
                return QR.db[dbKey] and true or false
            end
            return defaultVal
        end,
        function(value)
            if QR.db then QR.db[dbKey] = value and true or false end
            if onChange then onChange(value and true or false) end
        end
    )
    local initializer = Settings.CreateCheckbox(category, setting, tooltip)
    SettingsPanel.controls[dbKey] = { dbKey = dbKey, setting = setting, initializer = initializer }
    return initializer
end

--- Register a proxy slider that reads/writes QR.db[key]
local function RegisterSlider(category, label, tooltip, dbKey, minVal, maxVal, step, onChange, formatter)
    local defaultVal = GetDefault(dbKey, minVal)
    if type(defaultVal) ~= "number" then defaultVal = minVal end
    local setting = Settings.RegisterProxySetting(
        category,
        "QuickRoute_" .. dbKey,
        Settings.VarType.Number,
        label,
        defaultVal,
        function()
            if QR.db and type(QR.db[dbKey]) == "number" then
                return QR.db[dbKey]
            end
            return defaultVal
        end,
        function(value)
            if QR.db and QR.IsPublicNumber(value) then
                QR.db[dbKey] = math.max(minVal, math.min(maxVal, value))
            end
            if onChange then onChange(QR.db and QR.db[dbKey] or defaultVal) end
        end
    )
    local options = Settings.CreateSliderOptions(minVal, maxVal, step)
    if options and options.SetLabelFormatter and MinimalSliderWithSteppersMixin then
        if formatter then
            pcall(options.SetLabelFormatter, options, MinimalSliderWithSteppersMixin.Label.Right, formatter)
        else
            pcall(options.SetLabelFormatter, options, MinimalSliderWithSteppersMixin.Label.Right)
        end
    end
    local initializer = Settings.CreateSlider(category, setting, options, tooltip)
    SettingsPanel.controls[dbKey] = { dbKey = dbKey, setting = setting, initializer = initializer }
    return initializer
end

--- Register a proxy dropdown that reads/writes QR.db[key]
local function RegisterDropdown(category, label, tooltip, dbKey, opts, onChange)
    local defaultVal = GetDefault(dbKey, opts[1] and opts[1].value or "")
    local setting = Settings.RegisterProxySetting(
        category,
        "QuickRoute_" .. dbKey,
        Settings.VarType.String,
        label,
        defaultVal,
        function()
            if QR.db and QR.db[dbKey] ~= nil then
                return QR.db[dbKey]
            end
            return defaultVal
        end,
        function(value)
            local allowed = QR.DB_CHOICES and QR.DB_CHOICES[dbKey]
            if QR.db and (not allowed or allowed[value]) then
                QR.db[dbKey] = value
            end
            if onChange then onChange(QR.db and QR.db[dbKey] or defaultVal) end
        end
    )
    local function GetOptions()
        local container = Settings.CreateControlTextContainer()
        for _, opt in ipairs(opts) do
            container:Add(opt.value, opt.text)
        end
        return container:GetData()
    end
    local initializer = Settings.CreateDropdown(category, setting, GetOptions, tooltip)
    SettingsPanel.controls[dbKey] = { dbKey = dbKey, setting = setting, initializer = initializer }
    return initializer
end

local function CollectManagedWindows()
    local candidates = {
        QR.MainFrame and QR.MainFrame.frame,
        QR.RouteTracker and QR.RouteTracker.frame,
        QR.DestinationSearch and QR.DestinationSearch.frame,
        QR.TeleportPanel and (QR.TeleportPanel.atlasFrame or QR.TeleportPanel.frame),
        QR.MultiRoute and QR.MultiRoute.frame,
        QR.PhasePanel and QR.PhasePanel.frame,
    }
    local frames = {}
    for i = 1, 6 do
        if candidates[i] then
            frames[#frames + 1] = candidates[i]
        end
    end
    return frames
end

--- Reset all saved QuickRoute window positions back to default anchoring.
function SettingsPanel:ResetWindowPositions()
    if QR.db then
        QR.db.windowPositions = nil
        QR.db.trackerPosition = nil
    end
    if QR.ResetAllWindowPositions then
        pcall(QR.ResetAllWindowPositions)
    else
        for _, frame in ipairs(CollectManagedWindows()) do
            if frame.ClearAllPoints then
                frame:ClearAllPoints()
                if frame == (QR.RouteTracker and QR.RouteTracker.frame) then
                    if QR.RouteTracker and QR.RouteTracker.ApplyAnchor then
                        QR.RouteTracker:ApplyAnchor()
                    elseif _G.UIParent then
                        frame:SetPoint("TOPRIGHT", _G.UIParent, "TOPRIGHT", -24, -220)
                    end
                elseif _G.UIParent then
                    frame:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
                end
            end
        end
    end
    if QR.Print and L then
        QR:Print(L["SETTINGS_POSITIONS_RESET"] or "Window positions reset.")
    end
end

local function ApplyScaleEverywhere(scale)
    if QR.ApplyWindowScale then
        pcall(QR.ApplyWindowScale, scale)
        return
    end
    for _, frame in ipairs(CollectManagedWindows()) do
        if QR.FitWindowScale then
            QR.FitWindowScale(frame, scale)
        elseif frame.SetScale and type(scale) == "number" then
            frame:SetScale(scale)
        end
    end
end

local function RefreshVisibleRoute()
    if QR.UI and QR.UI.IsRouteVisible and QR.UI:IsRouteVisible() then
        QR.UI:RefreshRoute()
    elseif QR.MainFrame and QR.MainFrame.isShowing and QR.MainFrame.activeTab == "route" and QR.UI then
        QR.UI:RefreshRoute()
    end
end

local function RegisterDiagnosticsControls(diagCategory)
    RegisterCheckbox(diagCategory,
        L["SETTINGS_DIAGNOSTIC_TRACE"],
        L["SETTINGS_DIAGNOSTIC_TRACE_TT"],
        "diagnosticTrace",
        function()
            if QR.Diagnostics and QR.Diagnostics.ApplyTraceSetting then
                QR.Diagnostics:ApplyTraceSetting()
            end
        end)

    RegisterCheckbox(diagCategory,
        L["SETTINGS_ZONE_SURVEY"],
        L["SETTINGS_ZONE_SURVEY_TT"],
        "zoneSurveyEnabled",
        function(checked)
            if QR.ZoneSurvey and QR.ZoneSurvey.SetEnabled then QR.ZoneSurvey:SetEnabled(checked, true) end
        end)

    RegisterCheckbox(diagCategory,
        L["SETTINGS_DATA_COLLECTION"],
        L["SETTINGS_DATA_COLLECTION_TT"],
        "dataCollection",
        function(checked)
            if QR.DataCollection and QR.DataCollection.SetEnabled then QR.DataCollection:SetEnabled(checked) end
        end)

    RegisterCheckbox(diagCategory,
        L["SETTINGS_SAVE_REMINDER"],
        L["SETTINGS_SAVE_REMINDER_TT"],
        "saveReminder",
        function(checked)
            local reminder = QR.Diagnostics and QR.Diagnostics.Reminder
            if not checked and reminder and reminder.popup then reminder.popup:Hide() end
            if reminder and reminder.Refresh then reminder:Refresh() end
        end)

    RegisterSlider(diagCategory,
        L["SETTINGS_SAVE_REMINDER_MINUTES"],
        L["SETTINGS_SAVE_REMINDER_MINUTES_TT"],
        "saveReminderMinutes", 5, 120, 5)

    RegisterSlider(diagCategory,
        L["SETTINGS_SAVE_REMINDER_TIMEOUT"],
        L["SETTINGS_SAVE_REMINDER_TIMEOUT_TT"],
        "saveReminderTimeout", 10, 120, 5)
end

--- Register native Settings API controls
local function RegisterNativeSettings()
    if not (Settings and Settings.RegisterVerticalLayoutCategory) then return nil end
    local category, layout = Settings.RegisterVerticalLayoutCategory("QuickRoute")
    SettingsPanel.layout = layout

    -- Section: General & HUD
    AddSectionHeader(layout, L["SETTINGS_SEC_GENERAL"] or "General & HUD")

    RegisterCheckbox(category,
        L["SETTINGS_SHOW_MINIMAP"],
        L["SETTINGS_SHOW_MINIMAP_TT"],
        "showMinimap",
        function(checked)
            if QR.MinimapButton then
                if checked then QR.MinimapButton:Show() else QR.MinimapButton:Hide() end
            end
        end)

    RegisterCheckbox(category,
        L["SETTINGS_AUTO_DEST"],
        L["SETTINGS_AUTO_DEST_TT"],
        "autoDestination")

    RegisterDropdown(category,
        L["SETTINGS_ROUTE_VIEW_MODE"] or "Default Route Display",
        L["SETTINGS_ROUTE_VIEW_MODE_TT"] or "Choose the Live Travel Strip or the full parchment Route Drawer",
        "routeViewMode",
        {
            { value = "compact", text = L["ROUTE_VIEW_COMPACT"] or "Live Travel Strip" },
            { value = "window",  text = L["ROUTE_VIEW_WINDOW"]  or "Route Drawer" },
        })

    RegisterSlider(category,
        L["SETTINGS_WINDOW_SCALE"] or "Window Scale",
        L["SETTINGS_WINDOW_SCALE_TT"] or "Scale of QuickRoute windows (75%-150%)",
        "windowScale", 0.75, 1.5, 0.05,
        function(v) ApplyScaleEverywhere(v) end)

    local createButtonInit = _G.CreateSettingsButtonInitializer
    if layout and layout.AddInitializer and type(createButtonInit) == "function" then
        local ok, btnInit = pcall(createButtonInit,
            L["SETTINGS_RESET_POSITIONS"] or "Reset Window Positions",
            L["SETTINGS_RESET_POSITIONS_BTN"] or "Reset",
            function() SettingsPanel:ResetWindowPositions() end,
            L["SETTINGS_RESET_POSITIONS_TT"] or "Restore all QuickRoute windows to default screen positions",
            true
        )
        if ok and btnInit then
            layout:AddInitializer(btnInit)
        end
    end

    -- Section: Routing & Pathfinding
    AddSectionHeader(layout, L["SETTINGS_SEC_ROUTING"] or "Routing & Waypoints")

    RegisterDropdown(category,
        L["WAYPOINT_SOURCE"],
        L["TOOLTIP_WAYPOINT_SOURCE"],
        "waypointPriority",
        {
            { value = "mappin", text = L["WAYPOINT_MAP_PIN"] },
            { value = "tomtom", text = L["WAYPOINT_TOMTOM"] },
            { value = "quest",  text = L["WAYPOINT_QUEST"] },
        },
        function() RefreshVisibleRoute() end)

    RegisterCheckbox(category,
        L["SETTINGS_AUTO_WAYPOINT"],
        L["SETTINGS_AUTO_WAYPOINT_TT"],
        "autoWaypoint")

    RegisterCheckbox(category,
        L["SETTINGS_CONSIDER_CD"],
        L["SETTINGS_CONSIDER_CD_TT"],
        "considerCooldowns",
        function()
            if QR.PathCalculator then
                QR.PathCalculator.graphDirty = true
                QR.PathCalculator.dirtyReason = "settings"
            end
        end)

    RegisterSlider(category,
        L["SETTINGS_MAX_COOLDOWN"] or "Max Cooldown (hours)",
        L["SETTINGS_MAX_COOLDOWN_TT"] or "Exclude teleports with cooldowns longer than this (24h = no limit)",
        "maxCooldownHours", 1, 24, 1,
        function()
            if QR.PathCalculator then
                QR.PathCalculator.graphDirty = true
                QR.PathCalculator.dirtyReason = "settings"
            end
        end,
        function(value)
            if value >= 24 then
                return L["SETTINGS_NO_LIMIT"] or "No limit"
            end
            return string_format("%dh", value)
        end)

    RegisterSlider(category,
        L["SETTINGS_LOADING_TIME"] or "Loading Screen Time (seconds)",
        L["SETTINGS_LOADING_TIME_TT"] or "Extra time to account for loading screens when using portals/teleports",
        "loadingScreenTime", 0, 30, 1,
        function()
            if QR.PathCalculator then
                QR.PathCalculator.graphDirty = true
                QR.PathCalculator.dirtyReason = "settings"
            end
        end)

    -- Section: World & Contextual UI Integrations
    AddSectionHeader(layout, L["SETTINGS_SEC_INTEGRATIONS"] or "Blizzard UI Integrations")

    RegisterCheckbox(category,
        L["SETTINGS_SHOW_MAP_BUTTON"] or "World Map Teleport Button",
        L["SETTINGS_SHOW_MAP_BUTTON_TT"] or "Show the circular teleport button and top-5 flyout on the World Map",
        "showMapButton",
        function()
            if QR.WorldMapIntegration and QR.WorldMapIntegration.RefreshVisibility then
                QR.WorldMapIntegration:RefreshVisibility()
            end
        end)

    RegisterDropdown(category,
        L["SETTINGS_MAP_CLICK_MOD"] or "World Map Quick-Route Click",
        L["SETTINGS_MAP_CLICK_MOD_TT"] or "Optional modifier + right-click on the World Map canvas to route directly",
        "mapClickModifier",
        {
            { value = "off",         text = L["SETTINGS_OFF"] or "Off" },
            { value = "shift-right", text = L["SETTINGS_MOD_SHIFT_RIGHT"] or "Shift + Right-Click" },
            { value = "alt-right",   text = L["SETTINGS_MOD_ALT_RIGHT"]   or "Alt + Right-Click" },
            { value = "ctrl-right",  text = L["SETTINGS_MOD_CTRL_RIGHT"]  or "Ctrl + Right-Click" },
        })

    RegisterDropdown(category,
        L["SETTINGS_QUEST_BTN_MODE"] or "Objective Tracker Teleport Action",
        L["SETTINGS_QUEST_BTN_MODE_TT"] or "Show inline quick-teleport icons next to tracked quests",
        "questButtonMode",
        {
            { value = "supertracked", text = L["SETTINGS_QUEST_SUPERTRACKED"] or "Super-tracked quest only" },
            { value = "all",          text = L["SETTINGS_QUEST_ALL"]          or "All tracked quests" },
            { value = "off",          text = L["SETTINGS_OFF"]                or "Off" },
        },
        function()
            if QR.QuestTeleportButtons and QR.QuestTeleportButtons.Refresh then
                QR.QuestTeleportButtons:Refresh()
            end
        end)

    RegisterCheckbox(category,
        L["SETTINGS_SHOW_CONTEXT_MENUS"] or "Right-Click Menu Actions",
        L["SETTINGS_SHOW_CONTEXT_MENUS_TT"] or "Add 'Route here with QuickRoute' entries to native Blizzard menus",
        "showContextMenus")

    RegisterCheckbox(category,
        L["SETTINGS_SHOW_EJ_BUTTON"] or "Adventure Guide Route Button",
        L["SETTINGS_SHOW_EJ_BUTTON_TT"] or "Show Route and Hero's Path buttons inside the Adventure Guide",
        "showEJButton",
        function()
            if QR.EncounterJournalButton and QR.EncounterJournalButton.UpdateButton then
                QR.EncounterJournalButton:UpdateButton()
            end
        end)

    RegisterCheckbox(category,
        L["SETTINGS_SHOW_CURRENCY_BUTTON"] or "Currency Vendor Route Button",
        L["SETTINGS_SHOW_CURRENCY_BUTTON_TT"] or "Show 'Route to Vendor' in the currency details popup",
        "showCurrencyButton",
        function()
            if QR.CurrencyPopupButton and QR.CurrencyPopupButton.UpdateButton then
                QR.CurrencyPopupButton:UpdateButton()
            end
        end)

    RegisterCheckbox(category,
        L["SETTINGS_SHOW_DUNGEON_OFFER"] or "Group Finder Travel Prompt",
        L["SETTINGS_SHOW_DUNGEON_OFFER_TT"] or "Offer a quick travel prompt when invited or accepted to a dungeon group",
        "showDungeonOffer",
        function(val)
            if not val and QR.DungeonTravelOffer and QR.DungeonTravelOffer.HideToast then
                QR.DungeonTravelOffer:HideToast()
            end
        end)

    -- Diagnostics Subcategory (or inline fallback when RegisterVerticalLayoutSubcategory is absent)
    if type(Settings.RegisterVerticalLayoutSubcategory) == "function" then
        local diagOk, diagCategory = pcall(Settings.RegisterVerticalLayoutSubcategory,
            category, L["SETTINGS_SEC_DIAGNOSTICS"] or "Diagnostics")
        if diagOk and diagCategory then
            SettingsPanel.diagnosticsCategory = diagCategory
            RegisterDiagnosticsControls(diagCategory)
        else
            AddSectionHeader(layout, L["SETTINGS_SEC_DIAGNOSTICS"] or "Diagnostics")
            RegisterDiagnosticsControls(category)
        end
    else
        AddSectionHeader(layout, L["SETTINGS_SEC_DIAGNOSTICS"] or "Diagnostics")
        RegisterDiagnosticsControls(category)
    end

    Settings.RegisterAddOnCategory(category)
    return category
end

-------------------------------------------------------------------------------
-- Public API
-------------------------------------------------------------------------------

--- Register the panel with Interface Options
function SettingsPanel:Register()
    self.category = RegisterNativeSettings()
    if QR.SettingsHeader then QR.SettingsHeader:Install(_G.SettingsPanel, self.category) end
end

--- Open the settings panel
function SettingsPanel:Open()
    if Settings and Settings.OpenToCategory and self.category then
        Settings.OpenToCategory(self.category:GetID())
    end
end

--- Initialize the settings panel
function SettingsPanel:Initialize()
    if self.initialized then return end
    self.initialized = true

    L = QR.L
    self:Register()

    QR:Debug("SettingsPanel initialized")
end
