-- Luacheck configuration for WoW Addon development
-- Run: luacheck QuickRoute/

-- Use Lua 5.1 (WoW uses Lua 5.1/LuaJIT)
std = "lua51"

-- WoW global variables (read-write)
globals = {
    "UnitLevel", "C_Covenants", "C_Reputation", "C_DateAndTime", "C_Calendar",
    "QuickRouteSettingsHeaderMixin",
    -- Addon namespace
    "QR",

    -- WoW API globals
    "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE", "WOW_PROJECT_CAMELOT",
    "UnitOnTaxi",
    "time", "GetQuestID", "GetZoneText", "GetSubZoneText",
    "UnitAffectingCombat", "IsEncounterInProgress", "C_UI", "ReloadUI",
    "UnitRace", "GetInstanceInfo",
    "CreateFrame",
    "CreateVector2D",
    "RegisterStateDriver",
    "UIParent",
    "GetTime",
    "debugprofilestop",
    "UnitClass",
    "UnitFactionGroup",
    "UnitName",
    "UnitGUID",
    "GetProfessions",
    "GetProfessionInfo",
    "SlashCmdList",
    "WorldMapFrame",
    "GameFontNormal",
    "GameFontNormalLarge",
    "GameFontNormalSmall",
    "GameFontHighlight",
    "GameFontHighlightSmall",

    -- WoW API namespaces
    "C_AddOns",
    "C_AreaPoiInfo",
    "C_CVar",
    "C_XMLUtil",
    "C_Map",
    "C_Container",
    "C_Spell",
    "C_Item",
    "C_SuperTrack",
    "C_QuestLog",
    "C_ToyBox",
    "C_Texture",
    -- Blizzard_SharedXML nine-slice & menu/scroll helpers
    "NineSliceUtil",
    "NineSliceLayouts",
    "Menu",
    "MenuUtil",
    "ScrollUtil",
    "EventRegistry",
    "EditModeManagerFrame",
    "C_Timer",
    "C_TaxiMap",
    "C_TaskQuest",
    "C_EncounterJournal",
    -- Reached through _G / a macrotext string, so a plain grep does not find
    -- the call sites; declared here so the linter does not flag the tests.
    "C_Housing",
    "C_MountJournal",
    "C_Garrison",

    -- 12.0+ secret-value probe (absent on older clients)
    "issecretvalue",

    -- Encounter Journal, load-on-demand: nil until Blizzard_EncounterJournal loads
    "EJ_GetInstanceInfo",
    "LoadAddOn",
    -- 11.0+ spell book namespace
    "C_SpellBook",
    -- 12.0+ addon restriction states
    "C_RestrictedActions",

    -- WoW API functions
    "GetItemInfo",
    "GetItemIcon",
    "GetSpellInfo",
    "GetSpellLink",
    "GetSpellTexture",
    "GetSpellCooldown",
    "GetItemCount",
    "GetItemCooldown",
    "GetContainerNumSlots",
    "GetContainerItemInfo",
    "GetContainerItemID",
    "GetInventoryItemID",
    "IsFlyableArea",
    "IsSpellKnown",
    "IsInInstance",
    "IsAtBank",
    "IsControlKeyDown",
    "IsShiftKeyDown",
    "IsAltKeyDown",
    "GetCVarBool",
    "GetMinimapShape",
    "UIErrorsFrame",
    "ERR_NOT_IN_COMBAT",
    "HideUIPanel",
    "PlayerHasToy",
    "InCombatLockdown",
    "GetLocale",
    "GetBuildInfo",
    "GetBindLocation",
    "GetCursorPosition",
    "GetQuestLink",
    "GetAchievementLink",
    "GetNumFactions",
    "GetFactionInfo",
    "PlaySound",
    "Screenshot",
    "hooksecurefunc",
    "CreateSettingsListSectionHeaderInitializer",
    "seterrorhandler",
    "geterrorhandler",
    "debugstack",
    "wipe",
    "GameTooltip",
    "GameTooltip_Hide",
    "UiMapPoint",

    -- WoW UI globals
    "UISpecialFrames",
    "ObjectiveTrackerFrame",
    "QuestMapFrame",
    "Minimap",
    "SOUNDKIT",
    "Settings",
    "ShoppingTooltip1",
    "ShoppingTooltip2",
    "MinimalSliderWithSteppersMixin",
    "CLOSE",

    -- Enum namespace
    "Enum",

    -- Encounter Journal globals
    "EncounterJournal",
    "EncounterJournal_DisplayInstance",
    "EncounterJournal_DisplayEncounter",
    "EJ_ContentTab_Select",
    "EJ_GetNumTiers",
    "EJ_SelectTier",
    "EJ_GetInstanceByIndex",
    "EJ_GetTierInfo",
    "DungeonEntrancePinMixin",

    -- WoW API functions (equipment/achievement)
    "EquipItemByName",
    "GetAchievementInfo",

    -- WoW constants
    "NUM_BAG_SLOTS",
    "INVSLOT_TRINKET1",
    "INVSLOT_TRINKET2",
    "INVSLOT_FINGER1",
    "INVSLOT_FINGER2",
    "INVSLOT_TABARD",

    -- SavedVariables
    "QuickRouteDB",
    -- The routing contract other addons consume; defined in Modules/RoutingAPI.lua
    "QuickRouteAPI",

    -- TomTom (optional)
    "TomTom",

    -- Slash command globals
    "SLASH_QR1",
    "SLASH_QR2",
    "SLASH_QRWP1",
    "SLASH_QRWPCOST1",
    "SLASH_QRDEBUG1",
    "SLASH_QRHELP1",
    "SLASH_QRTEST1",
    "SLASH_QRPATH1",
    "SLASH_QRCD1",
    "SLASH_QRINV1",
    "SLASH_QRGRAPH1",
    "SLASH_QRZONE1",
    "SLASH_QRDEBUGPATH1",
    "SLASH_QRSCAN1",
    "SLASH_QRTELEPORTS1",
    "SLASH_QRDUNGEONS1",
    "SLASH_QRSCREENSHOT1",
    "SLASH_QREXTRACT1",
    "SLASH_QRVERIFYMAP1",
    "SLASH_QRSURVEY1",
    "SLASH_QRDIAG1",
    "SLASH_QRDATA1",

    -- Addon compartment & keybinding functions (referenced in TOC / Bindings.xml)
    "QuickRoute_OnAddonCompartmentClick",
    "QuickRoute_OnAddonCompartmentEnter",
    "QuickRoute_OnAddonCompartmentLeave",
    "QuickRoute_OpenWayfinder",
    "QuickRoute_ToggleAtlas",
    "QuickRoute_ToggleTracker",
    "BINDING_HEADER_QUICKROUTE",
    "BINDING_NAME_QUICKROUTE_OPEN_WAYFINDER",
    "BINDING_NAME_QUICKROUTE_TOGGLE_ATLAS",
    "BINDING_NAME_QUICKROUTE_TOGGLE_TRACKER",
}

-- Read-only globals
read_globals = {
    "CreateColor",
    "STANDARD_TEXT_FONT",
    "SettingsPanel",
    "print",
    "pairs",
    "ipairs",
    "type",
    "tostring",
    "tonumber",
    "setmetatable",
    "getmetatable",
    "pcall",
    "xpcall",
    "error",
    "assert",
    "select",
    "unpack",
    "next",
    "rawget",
    "rawset",
    "date",
    "string",
    "table",
    "math",
    "bit",
}

-- Ignore certain warnings
ignore = {
    "131", -- Unused implicitly defined global variable
    "211", -- Unused local variable (common: cached globals, ADDON_NAME)
    "212", -- Unused argument (common in callbacks)
    "213", -- Unused loop variable
    "221", -- Variable never set (common: destructuring multi-returns)
    "311", -- Value assigned to variable is unused (common: multi-return)
    "431", -- Shadowing upvalue (common: nested self in WoW callbacks)
    "432", -- Shadowing upvalue argument (common: nested self in WoW callbacks)
    "512", -- Loop executed at most once (pattern: for with early return)
    "631", -- Line too long
}

-- Max line length (warning only, suppressed via 631 above)
max_line_length = 150

-- Exclude in-game test files from some checks
files["**/Tests/**"] = {
    ignore = {"111"} -- Setting undefined global (for test setup)
}
