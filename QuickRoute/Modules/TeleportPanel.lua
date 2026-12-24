-- TeleportPanel.lua
-- Teleport Inventory Panel - shows all available teleport items, toys, and spells
local ADDON_NAME, QR = ...

-- Cache frequently-used globals for performance
local pairs, ipairs, type, tostring, pcall = pairs, ipairs, type, tostring, pcall
local math_max = math.max
local math_min = math.min
local string_format = string.format
local table_insert, table_sort, table_concat = table.insert, table.sort, table.concat
local math_floor = math.floor
local math_ceil = math.ceil
local CreateFrame = CreateFrame
local BackdropTemplateMixin = _G.BackdropTemplateMixin
local C_Timer = _G.C_Timer
local GetTime = GetTime
local InCombatLockdown = InCombatLockdown

-------------------------------------------------------------------------------
-- TeleportPanel Module
-------------------------------------------------------------------------------
QR.TeleportPanel = {
    frame = nil,
    atlasFrame = nil,
    isShowing = false,
    teleportRows = {},
    headerRows = {},  -- Pool-separate: zone group header frames
    headerPool = {},  -- Pool of reusable header frames
    rowPool = {},  -- Pool of reusable row frames
    iconPool = {},   -- Pool of reusable icon frames for grid mode
    cardPool = {},   -- Pool of reusable group cards
    cards = {},      -- Cards currently on screen
    iconFrames = {}, -- Active icon frames (parallel to teleportRows for grid mode)
    journalPanels = {},
    journalPanelPool = {},
    currentFilter = "All",
    atlasView = "tiles",
    searchQuery = "",
    favoritesOnly = false,
    heroPathOnly = false,
    sortedTeleports = {},
    groupByDestination = true,
    -- Throttle tracking
    lastRefreshClickTime = 0,
    -- State tracking
    isScanning = false,
}

-- Bag scan cache (avoids scanning 150+ slots on every tooltip hover)
local bagScanCache = {}
local bagScanCacheTime = 0
local BAG_CACHE_TTL = 5  -- seconds
local bannerTilesCache = {}
local searchDebounceTimer = nil

-- Hidden container for recycled frames (avoids SetParent(nil) taint)
local recycleContainer = CreateFrame("Frame")
recycleContainer:Hide()

local TeleportPanel = QR.TeleportPanel

-- Localization shorthand (accessed after addon loads)
local L

-- The filter dropdown's label is the selected availability filter plus the
-- grouping checkbox, so its length follows the localized strings. The
-- template's own width is fixed, which cut "Usable Now, Group by Destination"
-- mid-word.
local DROPDOWN_CHROME = 44
local DROPDOWN_MIN_WIDTH = 150
local DROPDOWN_MAX_WIDTH = 320

--- Every label the filter menu can put on the button.
-- The menu joins the availability filter and the grouping checkbox with a
-- comma, so the combined forms are the long ones.
-- @return table array of strings
function TeleportPanel.FilterLabelCandidates()
    local group = L and L["GROUP_BY_DEST"] or "Group by Destination"
    local candidates = { L and L["FILTER_OPTIONS"] or "Filter Options" }
    local filters = {
        L and L["AVAIL_ALL"] or "Show All",
        L and L["AVAIL_USABLE"] or "Usable Now",
        L and L["AVAIL_OBTAINABLE"] or "Obtainable",
    }
    for _, filter in ipairs(filters) do
        candidates[#candidates + 1] = filter
        candidates[#candidates + 1] = filter .. ", " .. group
    end
    return candidates
end

--- Width that fits every label in `candidates`, clamped to the panel.
-- @param probe FontString used only for measuring
-- @param candidates table array of strings
-- @return number width in pixels
function TeleportPanel.FilterDropdownWidth(probe, candidates)
    local widest = 0
    for _, text in ipairs(candidates) do
        probe:SetText(text)
        widest = math_max(widest, probe:GetStringWidth() or 0)
    end
    probe:SetText("")
    return math_min(math_max(widest + DROPDOWN_CHROME, DROPDOWN_MIN_WIDTH), DROPDOWN_MAX_WIDTH)
end

--- Size the filter dropdown to the widest label its menu can produce.
-- @param dropdown Frame the DropdownButton
local function SizeFilterDropdown(dropdown)
    local probe = dropdown:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    if not (probe and probe.GetStringWidth) then
        return
    end
    probe:Hide()
    local label = dropdown.Text
    if label and label.GetFontObject and probe.SetFontObject then
        probe:SetFontObject(label:GetFontObject())
    end
    dropdown:SetWidth(TeleportPanel.FilterDropdownWidth(probe, TeleportPanel.FilterLabelCandidates()))
end

-- Color constants shorthand
local C = QR.Colors

-- Constants
local PANEL_MIN_WIDTH = 640
local ATLAS_WIDTH = 740
local ATLAS_HEIGHT = 480
local ROW_HEIGHT = 36
local ICON_SIZE = 32
local PADDING = 10

local PARCHMENT_INK = "|cFF1F1912"
local PARCHMENT_SUB = "|cFF5C4D3B"

-- Grid icon constants (grouped mode)
-- Cards, for the grouped view.
--
-- Count columns inside the scroll viewport. A 244px minimum keeps three cards
-- in the default window after its scrollbar gutters are removed; five 36px
-- icons plus their gaps, padding and status dot require 236px.
local CARD_MIN_WIDTH = 244
local CARD_GAP = 12
local CARD_PADDING = 10
-- K2 from the design canvas: a 68px picture banner carrying the name and the
-- continent, then a foot with the teleport icons and a status dot.
local CARD_BANNER_HEIGHT = 68
local CARD_FOOT_HEIGHT = 56          -- CARD_PADDING + 36px icons + CARD_PADDING
local CARD_HEIGHT = CARD_BANNER_HEIGHT + CARD_FOOT_HEIGHT
local CARD_DOT_SIZE = 8
local CARD_ICON_SOURCE_SIZE = 64     -- WoW icons are 64x64

local GRID_ICON_SIZE = 36
local GRID_ICON_GAP = 4
local GRID_ROW_PADDING = 6

-------------------------------------------------------------------------------
-- Localized Name Helpers
-------------------------------------------------------------------------------

--- Map of English destination strings (nil-mapID entries) to L[] keys.
-- Used for destinations that cannot be resolved via C_Map.GetMapInfo.
QR.DEST_L_KEYS = {
    ["Bound Location"]             = "DEST_BOUND_LOCATION",
    ["Garrison"]                   = "DEST_GARRISON",
    ["Garrison Shipyard"]          = "DEST_GARRISON_SHIPYARD",
    ["Camp Location"]              = "DEST_CAMP_LOCATION",
    ["Random location"]            = "DEST_RANDOM",
    ["Random Delve"]               = "DEST_RANDOM_DELVE",
    ["Illidari Camp"]              = "DEST_ILLIDARI_CAMP",
    ["Random Northrend Location"]  = "DEST_RANDOM_NORTHREND",
    ["Random Pandaria Location"]   = "DEST_RANDOM_PANDARIA",
    ["Random Draenor Location"]    = "DEST_RANDOM_DRAENOR",
    ["Random Argus Location"]      = "DEST_RANDOM_ARGUS",
    ["Random Kul Tiras Location"]  = "DEST_RANDOM_KUL_TIRAS",
    ["Random Zandalar Location"]   = "DEST_RANDOM_ZANDALAR",
    ["Random Shadowlands Location"] = "DEST_RANDOM_SHADOWLANDS",
    ["Random Dragon Isles Location"] = "DEST_RANDOM_DRAGON_ISLES",
    ["Random Khaz Algar Location"] = "DEST_RANDOM_KHAZ_ALGAR",
    ["Homestead"]                  = "DEST_HOMESTEAD",
    ["Random location worldwide"]       = "DEST_RANDOM_WORLDWIDE",
    ["Random natural location"]         = "DEST_RANDOM_NATURAL",
    ["Random Broken Isles Ley Line"]    = "DEST_RANDOM_BROKEN_ISLES",
}
local DEST_L_KEYS = QR.DEST_L_KEYS

--- Map of English acquisition strings to L[] keys.
local ACQ_L_KEYS = {
    ["Quest reward from initial Legion intro questline"]                            = "ACQ_LEGION_INTRO",
    ["Quest reward from Warlords of Draenor intro questline"]                       = "ACQ_WOD_INTRO",
    ["Kyrian covenant feature"]                                                     = "ACQ_KYRIAN",
    ["Venthyr covenant feature"]                                                    = "ACQ_VENTHYR",
    ["Night Fae covenant feature"]                                                  = "ACQ_NIGHT_FAE",
    ["Necrolord covenant feature"]                                                  = "ACQ_NECROLORD",
    ["Exalted with Argent Crusade + Champion of faction at Argent Tournament"]      = "ACQ_ARGENT_TOURNAMENT",
    ["Exalted with Hellscream's Reach (Tol Barad dailies)"]                         = "ACQ_HELLSCREAMS_REACH",
    ["Exalted with Baradin's Wardens (Tol Barad dailies)"]                          = "ACQ_BARADINS_WARDENS",
    ["Drop from The Big Bad Wolf (Opera event) in Karazhan"]                        = "ACQ_KARAZHAN_OPERA",
    ["Drop from heroic Lich King 25 in Icecrown Citadel"]                           = "ACQ_ICC_LK25",
}

--- Get localized name for a teleport entry via WoW API.
-- Falls back to data.name if the API doesn't return a result.
-- @param entry table The teleport entry (with .id, .isSpell, .data)
-- @return string The localized name
local function GetLocalizedTeleportName(entry)
    local id = entry.id
    if entry.isSpell then
        if C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(id)
            if info and info.name then return info.name end
        end
        if GetSpellInfo then
            local name = GetSpellInfo(id)
            if name then return name end
        end
    else
        if C_Item and C_Item.GetItemInfo then
            local name = C_Item.GetItemInfo(id)
            if name then return name end
        end
        if GetItemInfo then
            local name = GetItemInfo(id)
            if name then return name end
        end
    end
    return entry.data.name
end

--- Get localized destination for a teleport entry.
-- Uses C_Map.GetMapInfo when mapID is available, otherwise L[] keys.
-- @param entry table The teleport entry (with .data.mapID, .data.destination)
-- @return string The localized destination
local function GetLocalizedDestination(entry)
    local data = entry and entry.data
    if not data then return "" end
    -- Try C_Map for entries with a mapID
    if data.mapID and C_Map and C_Map.GetMapInfo then
        local mapInfo = C_Map.GetMapInfo(data.mapID)
        if mapInfo and mapInfo.name then return mapInfo.name end
    end
    -- For dynamic hearthstone-type items, show actual bind location
    if data.isDynamic and data.destination == "Bound Location" then
        if GetBindLocation then
            local bindLoc = GetBindLocation()
            if bindLoc and bindLoc ~= "" then return bindLoc end
        end
    end
    -- For nil-mapID entries, use L[] keys
    local dest = data.destination
    if dest then
        local lKey = DEST_L_KEYS[dest]
        if lKey and QR.L then
            return QR.L[lKey]
        end
    end
    return dest
end

--- Get localized acquisition text via L[] keys.
-- @param acquisition string The English acquisition text from data
-- @return string The localized acquisition text
local function GetLocalizedAcquisition(acquisition)
    if not acquisition then return nil end
    local lKey = ACQ_L_KEYS[acquisition]
    if lKey and QR.L then
        return QR.L[lKey]
    end
    return acquisition
end

-- Status constants with colors and sort order (text will be localized on init)
local STATUS = {
    READY = { key = "STATUS_READY", color = "|cFF00FF00", sortOrder = 1 },     -- Bright green
    ON_CD = { key = "STATUS_ON_CD", color = "|cFFFF6600", sortOrder = 2 },     -- Orange
    OWNED = { key = "STATUS_OWNED", color = "|cFF00CC00", sortOrder = 3 },     -- Green (fallback)
    UNAVAILABLE = { key = "STATUS_UNAVAILABLE", color = QR.Colors.GRAY, sortOrder = 4 },
    MISSING = { key = "STATUS_MISSING", color = "|cFFFFFF00", sortOrder = 4 }, -- Yellow
    NA = { key = "STATUS_NA", color = "|cFF666666", sortOrder = 5 },
    -- Owned, but the game only accepts it on certain maps and the player is elsewhere
    ZONE = { key = "STATUS_ZONE", color = "|cFF888888", sortOrder = 4 },          -- Gray
}

-- Initialize localized status text
local function InitializeStatusText()
    L = QR.L
    STATUS.READY.text = L["STATUS_READY"]
    STATUS.ON_CD.text = L["STATUS_ON_CD"]
    STATUS.OWNED.text = L["STATUS_OWNED"]
    STATUS.UNAVAILABLE.text = L["STATUS_UNAVAILABLE"]
    STATUS.MISSING.text = L["STATUS_MISSING"]
    STATUS.NA.text = L["STATUS_NA"]
    STATUS.ZONE.text = L["STATUS_ZONE"]
end

local function InitializeFilters()
    L = QR.L
end

-------------------------------------------------------------------------------
-- Helper Functions
-------------------------------------------------------------------------------

--- Determine the status of a teleport for the current player
-- @param id number The item/spell ID
-- @param data table The teleport data
-- @param isSpell boolean Whether this is a spell (vs item/toy)
-- @return table Status info with text, color, sortOrder, and cooldownRemaining
local function GetTeleportStatus(id, data, isSpell)
    if not QR.PlayerInfo:CanUseTeleport(data) then
        return STATUS.NA, nil
    end

    -- Check ownership
    local owned = false
    local sourceType = "item"

    if isSpell then
        owned = QR.PlayerInventory and QR.PlayerInventory:KnowsTeleportSpell(id, data) or false
        sourceType = "spell"
    elseif data.type == QR.TeleportTypes.TOY then
        owned = PlayerHasToy and PlayerHasToy(id) or false
        sourceType = "toy"
    else
        -- Check via PlayerInventory for items (with defensive nil check)
        if QR.PlayerInventory then
            owned = QR.PlayerInventory:HasTeleport(id)
        else
            owned = false
        end
        sourceType = "item"
    end

    if not owned then
        return STATUS.MISSING, nil
    end

    -- Zone restriction (Kirin Tor Beacon: Isle of Thunder only, and so on)
    if data.usableOnMaps and not QR.PlayerInfo:IsOnAnyMap(data.usableOnMaps) then
        return STATUS.ZONE, nil
    end

    if sourceType == "toy" and not QR.PlayerInventory:IsToyUsable(id, data) then
        return STATUS.UNAVAILABLE, nil
    end

    -- Check cooldown
    if QR.CooldownTracker then
        local cooldown = QR.CooldownTracker:GetCooldown(id, sourceType)
        if cooldown then
            if cooldown.ready then
                return STATUS.READY, 0
            else
                return STATUS.ON_CD, cooldown.remaining
            end
        end
    end

    -- Fallback if cooldown check unavailable
    return STATUS.OWNED, nil
end

--- Determine filter category for a teleport type
-- @param teleportType string The type from TeleportTypes
-- @return string Filter category: "Items", "Toys", or "Spells"
local function GetFilterCategory(teleportType)
    if teleportType == QR.TeleportTypes.SPELL then
        return "Spells"
    elseif teleportType == QR.TeleportTypes.TOY then
        return "Toys"
    else
        -- HEARTHSTONE, ITEM, ENGINEER all count as Items
        return "Items"
    end
end

-------------------------------------------------------------------------------
-- Data Collection
-------------------------------------------------------------------------------

--- Collect all teleports from all data sources
-- @return table Array of teleport entries with id, data, isSpell, status, etc.
function TeleportPanel:CollectAllTeleports()
    local teleports = {}
    local seen = {} -- Track IDs to avoid duplicates

    -- Collect from TeleportItemsData (items, toys, hearthstones, engineering)
    for id, data in pairs(QR.TeleportItemsData or {}) do
        if not seen[id] then
            seen[id] = true
            local status, cooldownRemaining = GetTeleportStatus(id, data, false)
            table_insert(teleports, {
                id = id,
                data = data,
                isSpell = false,
                status = status,
                cooldownRemaining = cooldownRemaining,
                filterCategory = GetFilterCategory(data.type),
            })
        end
    end

    -- Collect from ClassTeleportSpells
    for id, data in pairs(QR.ClassTeleportSpells or {}) do
        if not seen[id] then
            seen[id] = true
            local status, cooldownRemaining = GetTeleportStatus(id, data, true)
            table_insert(teleports, {
                id = id,
                data = data,
                isSpell = true,
                status = status,
                cooldownRemaining = cooldownRemaining,
                filterCategory = "Spells",
            })
        end
    end

    -- Collect from MageTeleports (Alliance, Horde, Shared)
    for faction, spells in pairs(QR.MageTeleports or {}) do
        for id, data in pairs(spells) do
            if not seen[id] then
                seen[id] = true
                -- Add faction info if not already present
                local dataWithFaction = data
                if faction == "Alliance" or faction == "Horde" then
                    dataWithFaction = setmetatable({ faction = faction }, { __index = data })
                end
                local status, cooldownRemaining = GetTeleportStatus(id, dataWithFaction, true)
                table_insert(teleports, {
                    id = id,
                    data = data,
                    isSpell = true,
                    status = status,
                    cooldownRemaining = cooldownRemaining,
                    filterCategory = "Spells",
                    mageFaction = faction, -- Track which faction table it came from
                })
            end
        end
    end

    -- Collect from RacialTeleportSpells
    for id, data in pairs(QR.RacialTeleportSpells or {}) do
        if not seen[id] then
            seen[id] = true
            local status, cooldownRemaining = GetTeleportStatus(id, data, true)
            table_insert(teleports, {
                id = id,
                data = data,
                isSpell = true,
                status = status,
                cooldownRemaining = cooldownRemaining,
                filterCategory = "Spells",
            })
        end
    end

    -- Collect from GeneralTeleportSpells (available to all players)
    for id, data in pairs(QR.GeneralTeleportSpells or {}) do
        if not seen[id] then
            seen[id] = true
            local status, cooldownRemaining = GetTeleportStatus(id, data, true)
            table_insert(teleports, {
                id = id,
                data = data,
                isSpell = true,
                status = status,
                cooldownRemaining = cooldownRemaining,
                filterCategory = "Spells",
            })
        end
    end

    -- Collect from DungeonTeleportSpells (Hero's Path M+ teleports)
    for id, data in pairs(QR.DungeonTeleportSpells or {}) do
        if not seen[id] then
            seen[id] = true
            local spellInfo = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
            local destName = data.destination or (spellInfo and spellInfo.name) or ("Spell " .. tostring(id))
            local heroData = setmetatable({
                name = (spellInfo and spellInfo.name) or destName,
                destination = destName,
                type = QR.TeleportTypes and QR.TeleportTypes.SPELL or "spell",
            }, { __index = data })
            local status, cooldownRemaining = GetTeleportStatus(id, heroData, true)
            table_insert(teleports, {
                id = id,
                data = heroData,
                isSpell = true,
                isHeroPath = true,
                status = status,
                cooldownRemaining = cooldownRemaining,
                filterCategory = "Spells",
            })
        end
    end

    return teleports
end

local function IsFavorite(id)
    return QR.db and QR.db.atlasFavorites and QR.db.atlasFavorites[id] == true
end

function TeleportPanel:ToggleFavorite(id)
    if not (QR.db and id) then return end
    QR.db.atlasFavorites = QR.db.atlasFavorites or {}
    QR.db.atlasFavorites[id] = not QR.db.atlasFavorites[id] or nil
    self:RefreshList()
end

--- Sort teleports by favorite first, then status (READY > ON_CD > MISSING > N/A), then name
-- @param teleports table Array of teleport entries
-- @return table Sorted array
function TeleportPanel:SortTeleports(teleports)
    table_sort(teleports, function(a, b)
        local favA, favB = IsFavorite(a.id), IsFavorite(b.id)
        if favA ~= favB then return favA end
        if a.status.sortOrder ~= b.status.sortOrder then
            return a.status.sortOrder < b.status.sortOrder
        end
        local nameA = a.data.name or ""
        local nameB = b.data.name or ""
        return nameA < nameB
    end)
    return teleports
end

--- Filter teleports by current filter setting
-- @param teleports table Array of teleport entries
-- @return table Filtered array
function TeleportPanel:FilterTeleports(teleports)
    -- Check if current filter is "All" (or localized equivalent)
    local allFilter = L and L["ALL"] or "All"
    if self.currentFilter == allFilter or self.currentFilter == "All" then
        return teleports
    end

    -- Map localized filter names to category keys
    local itemsFilter = L and L["ITEMS"] or "Items"
    local toysFilter = L and L["TOYS"] or "Toys"
    local spellsFilter = L and L["SPELLS"] or "Spells"

    local categoryMap = {
        [itemsFilter] = "Items",
        [toysFilter] = "Toys",
        [spellsFilter] = "Spells",
        -- Fallbacks for English
        ["Items"] = "Items",
        ["Toys"] = "Toys",
        ["Spells"] = "Spells",
    }

    local targetCategory = categoryMap[self.currentFilter] or self.currentFilter

    local filtered = {}
    for _, entry in ipairs(teleports) do
        if entry.filterCategory == targetCategory then
            table_insert(filtered, entry)
        end
    end
    return filtered
end

-------------------------------------------------------------------------------
-- Destination Grouping
-------------------------------------------------------------------------------

--- Group teleports by destination zone name
-- @param teleports table Array of teleport entries
-- @return table Array of groups, each with name, mapID, and sorted teleports
function TeleportPanel:GroupTeleportsByDestination(teleports)
    local groups = {} -- keyed by destination name
    local groupOrder = {} -- preserve insertion order for deterministic sort

    for _, entry in ipairs(teleports) do
        local dest = GetLocalizedDestination(entry) or entry.data.name or L["UNKNOWN"]
        if not groups[dest] then
            groups[dest] = { name = dest, teleports = {}, mapID = entry.data.mapID,
                             destination = entry.data.destination }
            table_insert(groupOrder, dest)
        end
        -- Adopt mapID from later entries if group has none
        if not groups[dest].mapID and entry.data.mapID then
            groups[dest].mapID = entry.data.mapID
        end
        if not groups[dest].destination and entry.data.destination then
            groups[dest].destination = entry.data.destination
        end
        table_insert(groups[dest].teleports, entry)
    end

    -- Build sorted array of groups
    local sorted = {}
    for _, destName in ipairs(groupOrder) do
        table_insert(sorted, groups[destName])
    end
    table_sort(sorted, function(a, b)
        -- Sort by best (lowest sortOrder) status within each group
        local bestA = 999
        for _, t in ipairs(a.teleports) do
            if t.status.sortOrder < bestA then bestA = t.status.sortOrder end
        end
        local bestB = 999
        for _, t in ipairs(b.teleports) do
            if t.status.sortOrder < bestB then bestB = t.status.sortOrder end
        end
        if bestA ~= bestB then return bestA < bestB end
        return a.name < b.name
    end)

    -- Sort teleports within each group by status then name
    for _, group in ipairs(sorted) do
        self:SortTeleports(group.teleports)
    end

    return sorted
end

--- Get a header frame from the pool or create a new one
-- @return Frame A header frame
function TeleportPanel:GetHeaderFrame()
    local header = table.remove(self.headerPool)
    if not header then
        header = CreateFrame("Frame", nil, nil)
        header:SetHeight(24)

        -- Zone name text (gold)
        local zoneText = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        zoneText:SetPoint("LEFT", header, "LEFT", 5, 0)
        zoneText:SetJustifyH("LEFT")
        header.zoneText = zoneText

        -- Count text (gray, right-aligned)
        local countText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        countText:SetPoint("RIGHT", header, "RIGHT", -5, 0)
        countText:SetJustifyH("RIGHT")
        header.countText = countText

        -- Background texture
        local bg = header:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.15, 0.15, 0.15, 0.8)
        header.bg = bg

        -- Bottom separator line
        local sep = header:CreateTexture(nil, "ARTWORK")
        sep:SetColorTexture(0.5, 0.5, 0.5, 0.5)
        sep:SetHeight(1)
        sep:SetPoint("BOTTOMLEFT", 0, 0)
        sep:SetPoint("BOTTOMRIGHT", 0, 0)
        header.sep = sep
    end
    return header
end

--- Release a header frame back to the pool
-- @param header Frame The header frame to release
function TeleportPanel:ReleaseHeaderFrame(header)
    if not header then return end
    header:Hide()
    header:SetParent(recycleContainer)
    header:ClearAllPoints()
    table_insert(self.headerPool, header)
end

--- Clear all header rows (releases frames to pool)
function TeleportPanel:ClearHeaders()
    for _, header in ipairs(self.headerRows) do
        self:ReleaseHeaderFrame(header)
    end
    wipe(self.headerRows)
end

-------------------------------------------------------------------------------
-- Icon Grid (grouped mode)
-------------------------------------------------------------------------------

--- Get an icon frame from the pool or create a new one
-- @return Frame A square icon frame for grid display
function TeleportPanel:GetIconFrame()
    local icon = table.remove(self.iconPool)
    if not icon then
        icon = CreateFrame("Frame", nil, nil)
        icon:SetSize(GRID_ICON_SIZE, GRID_ICON_SIZE)
        icon:EnableMouse(true)

        local tex = icon:CreateTexture(nil, "ARTWORK")
        tex:SetAllPoints()
        icon.iconTexture = tex

        local border = icon:CreateTexture(nil, "BACKGROUND")
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        border:SetColorTexture(0.4, 0.4, 0.4, 0.8)
        border:SetDrawLayer("BACKGROUND", -1)
        icon.border = border

        local cdText = icon:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        cdText:SetPoint("BOTTOM", icon, "BOTTOM", 0, 2)
        cdText:SetTextColor(1, 1, 1)
        icon.cooldownText = cdText

        local favStar = icon:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        favStar:SetPoint("TOPRIGHT", icon, "TOPRIGHT", -1, 0)
        favStar:SetText("|cFFFFD100*|r")
        favStar:Hide()
        icon.favStar = favStar
    end
    return icon
end

--- Release an icon frame back to the pool
-- @param icon Frame The icon frame to release
function TeleportPanel:ReleaseIconFrame(icon)
    if not icon then return end

    -- Release secure button back to pool
    if icon.useButton and QR.SecureButtons then
        QR.SecureButtons:ReleaseButton(icon.useButton)
        icon.useButton = nil
    end

    icon:Hide()
    icon:SetParent(recycleContainer)
    icon:ClearAllPoints()
    icon:SetScript("OnEnter", nil)
    icon:SetScript("OnLeave", nil)
    icon:SetScript("OnMouseUp", nil)
    if icon.helpBadge then icon.helpBadge:Hide() end
    if icon.favStar then icon.favStar:Hide() end
    if icon.unavailableBadge then icon.unavailableBadge:Hide() end

    -- Reset textures
    if icon.iconTexture then
        icon.iconTexture:SetDesaturated(false)
        icon.iconTexture:SetAlpha(1.0)
        icon.iconTexture:SetTexture(nil)
    end
    if icon.border then
        icon.border:SetColorTexture(0.4, 0.4, 0.4, 0.8)
        icon.border:Show()
    end
    if icon.cooldownText then
        icon.cooldownText:SetText("")
    end

    -- Clear stored data
    icon.teleportID = nil
    icon.isSpell = nil
    icon.data = nil
    icon.entry = nil

    table_insert(self.iconPool, icon)
end

--- Clear all active icon frames (releases to pool)
function TeleportPanel:ClearIcons()
    for _, icon in ipairs(self.iconFrames) do
        self:ReleaseIconFrame(icon)
    end
    wipe(self.iconFrames)
end


-------------------------------------------------------------------------------
-- Frame Creation
-------------------------------------------------------------------------------

--- Create teleport panel content inside a parent content frame (from MainFrame).
-- @param parentFrame Frame The content frame to parent all elements to
-- @return Frame The parent frame (with panel elements attached)
local function SyncAtlasFilterToLegacy(avail)
    TeleportPanel.availabilityFilter = avail
    if QR.db then
        if avail == "owned" or avail == "uncollected" or avail == "all" then
            QR.db.atlasFilter = avail
            if QR.AtlasFilterToLegacy then
                QR.db.availabilityFilter = QR.AtlasFilterToLegacy(avail)
            else
                QR.db.availabilityFilter = avail
            end
        else
            QR.db.availabilityFilter = avail
            if QR.LegacyFilterToAtlas then
                QR.db.atlasFilter = QR.LegacyFilterToAtlas(avail)
            end
        end
    end
end

local function SyncAtlasView(view)
    TeleportPanel.atlasView = view
    TeleportPanel.groupByDestination = (view == "tiles")
    if QR.db then
        QR.db.atlasView = view
        QR.db.miniPanelView = view
        QR.db.groupByDestination = TeleportPanel.groupByDestination
    end
end

local function SetPillStyle(btn, active)
    if not btn or not btn.bg then return end
    if active then
        btn.bg:SetColorTexture(0.72, 0.56, 0.18, 0.96)
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(0.95, 0.80, 0.35, 1.0)
        end
    else
        btn.bg:SetColorTexture(0.11, 0.09, 0.08, 0.92)
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(0.48, 0.40, 0.25, 0.80)
        end
    end
    if btn.label then
        if active then
            btn.label:SetTextColor(0.10, 0.08, 0.05, 1)
        else
            btn.label:SetTextColor(0.90, 0.88, 0.82, 1)
        end
    end
end

local function UpdateAtlasPills(frame)
    if frame.viewPills then
        for _, p in ipairs(frame.viewPills) do
            SetPillStyle(p, TeleportPanel.atlasView == p._val)
        end
    end
    if frame.filterPills then
        for _, p in ipairs(frame.filterPills) do
            SetPillStyle(p, TeleportPanel.availabilityFilter == p._val)
        end
    end
    if frame.pinBtn then
        SetPillStyle(frame.pinBtn, QR.db and QR.db.atlasPinned == true)
    end
    if frame.favBtn then
        SetPillStyle(frame.favBtn, TeleportPanel.favoritesOnly == true)
    end
    if frame.heroBtn then
        SetPillStyle(frame.heroBtn, TeleportPanel.heroPathOnly == true)
    end
end

function TeleportPanel:SetView(view)
    SyncAtlasView(view or "tiles")
    if self.frame then UpdateAtlasPills(self.frame) end
    self:RefreshList()
end

local function MakePill(parent, minW, h, text, onClick)
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local btn = CreateFrame("Button", nil, parent, template)
    if btn.SetBackdrop then
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        btn:SetBackdropColor(0, 0, 0, 0)
        btn:SetBackdropBorderColor(0.48, 0.40, 0.25, 0.80)
    end
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    bg:SetColorTexture(0.11, 0.09, 0.08, 0.92)
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.14)
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER")
    fs:SetWordWrap(false)
    fs:SetText(text)
    local plain = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local _, charCount = plain:gsub("[^\128-\191]", "")
    local textW = (fs.GetStringWidth and fs:GetStringWidth()) or 0
    local estW = charCount * 6.8
    local finalW = math_max(minW or 44, math_ceil(math_max(textW > 0 and textW or 0, estW)) + 16)
    btn:SetSize(finalW, h)
    btn.bg = bg
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

--- Build the standalone 740x480 Wooden War Table frame for Teleport Atlas.
function TeleportPanel:CreateFrame()
    if self.atlasFrame then return self.atlasFrame end
    L = QR.L or {}
    local atlasFrame
    if QR.Chrome and QR.Chrome.CreateWarTableFrame then
        atlasFrame = QR.Chrome.CreateWarTableFrame({
            name = "QuickRouteTeleportAtlas",
            width = ATLAS_WIDTH,
            height = ATLAS_HEIGHT,
            title = L["TAB_TELEPORTS"] or "Teleport Atlas",
            saveKey = "teleportAtlas",
            frameStrata = "HIGH",
        })
    else
        local tmpl = BackdropTemplateMixin and "BackdropTemplate" or nil
        atlasFrame = CreateFrame("Frame", "QuickRouteTeleportAtlas", _G.UIParent, tmpl)
        atlasFrame:SetSize(ATLAS_WIDTH, ATLAS_HEIGHT)
        atlasFrame:SetPoint("CENTER")
        atlasFrame:SetFrameStrata("HIGH")
        atlasFrame:Hide()
    end

    atlasFrame:HookScript("OnHide", function()
        TeleportPanel.isShowing = false
        if searchDebounceTimer then
            searchDebounceTimer:Cancel()
            searchDebounceTimer = nil
        end
        TeleportPanel:ClearRows()
    end)

    self.atlasFrame = atlasFrame
    self:CreateContent(atlasFrame.Content or atlasFrame)
    return atlasFrame
end

function TeleportPanel:CreateContent(parentFrame)
    if self.frame then
        return self.frame
    end

    local frame = parentFrame
    L = QR.L or {}

    local savedAtlasFilter = QR.db and QR.db.atlasFilter
    local initialAvail = savedAtlasFilter
        or (QR.db and QR.db.availabilityFilter and QR.LegacyFilterToAtlas and QR.LegacyFilterToAtlas(QR.db.availabilityFilter))
        or "owned"
    self.availabilityFilter = initialAvail
    self.atlasView = (QR.db and QR.db.atlasView) or "tiles"
    self.groupByDestination = (self.atlasView == "tiles")

    -- Compatibility dropdown reference for external callers/tests (guarded for Forever/Classic)
    local okDd, filterDropdown = pcall(CreateFrame, "DropdownButton", "QRTeleportFilterDropdown", frame, "WowStyle1DropdownTemplate")
    if okDd and filterDropdown then
        filterDropdown:Hide()
        if filterDropdown.SetupMenu then
            filterDropdown:SetupMenu(function(_, rootDescription)
                rootDescription:CreateTitle(L["FILTER"] or "Filter:")
                rootDescription:CreateRadio(L["AVAIL_ALL"],
                    function() return TeleportPanel.availabilityFilter == "all" end,
                    function() SyncAtlasFilterToLegacy("all"); UpdateAtlasPills(frame); TeleportPanel:RefreshList() end)
                rootDescription:CreateRadio(L["AVAIL_USABLE"],
                    function() return TeleportPanel.availabilityFilter == "owned" or TeleportPanel.availabilityFilter == "usable" end,
                    function() SyncAtlasFilterToLegacy("owned"); UpdateAtlasPills(frame); TeleportPanel:RefreshList() end)
                rootDescription:CreateRadio(L["AVAIL_OBTAINABLE"],
                    function() return TeleportPanel.availabilityFilter == "uncollected" or TeleportPanel.availabilityFilter == "obtainable" end,
                    function() SyncAtlasFilterToLegacy("uncollected"); UpdateAtlasPills(frame); TeleportPanel:RefreshList() end)
            end)
        end
        SizeFilterDropdown(filterDropdown)
        frame.filterDropdown = filterDropdown
    end

    -- Header Row 1: View Switcher (Tiles | Table | Journal), 3-State Filter, Pin, Refresh
    frame.viewPills = {}
    local viewDefs = {
        { val = "tiles",   label = L["ATLAS_VIEW_TILES"]   or "Tiles" },
        { val = "table",   label = L["ATLAS_VIEW_TABLE"]   or "Table" },
        { val = "journal", label = L["ATLAS_VIEW_JOURNAL"] or "Journal" },
    }
    local xPos = PADDING
    for _, v in ipairs(viewDefs) do
        local pill = MakePill(frame, 56, 22, v.label, function()
            if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            SyncAtlasView(v.val)
            UpdateAtlasPills(frame)
            TeleportPanel:RefreshList()
        end)
        pill:SetPoint("TOPLEFT", frame, "TOPLEFT", xPos, -2)
        pill._val = v.val
        table_insert(frame.viewPills, pill)
        xPos = xPos + pill:GetWidth() + 4
    end

    frame.filterPills = {}
    local filterDefs = {
        { val = "owned",       label = L["ATLAS_FILTER_OWNED"]       or "Owned" },
        { val = "uncollected", label = L["ATLAS_FILTER_UNCOLLECTED"] or "Uncollected" },
        { val = "all",         label = L["ALL"]                      or "All" },
    }
    xPos = xPos + 10
    for _, f in ipairs(filterDefs) do
        local pill = MakePill(frame, 48, 22, f.label, function()
            if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            SyncAtlasFilterToLegacy(f.val)
            UpdateAtlasPills(frame)
            TeleportPanel:RefreshList()
        end)
        pill:SetPoint("TOPLEFT", frame, "TOPLEFT", xPos, -2)
        pill._val = f.val
        table_insert(frame.filterPills, pill)
        xPos = xPos + pill:GetWidth() + 4
    end

    -- Refresh button (right-anchored on row 1)
    local refreshText = L["REFRESH"] or "Refresh"
    local refreshWidth = math_max(68, (#refreshText * 7) + 16)
    local refreshButton = QR.CreateModernButton(frame, refreshWidth, 22)
    refreshButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -2)
    refreshButton:SetText(refreshText)
    refreshButton:SetScript("OnClick", function()
        local success, err = pcall(function()
            local now = GetTime()
            if now - TeleportPanel.lastRefreshClickTime < 1 then return end
            TeleportPanel.lastRefreshClickTime = now
            if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end

            TeleportPanel.isScanning = true
            refreshButton:SetText("...")
            frame.statusSummary:SetText(C.YELLOW .. L["SCANNING"] .. C.R)

            QR.PlayerInventory:ScanAll()
            TeleportPanel:RefreshList()

            TeleportPanel.isScanning = false
            refreshButton:SetText(L["REFRESH"])
        end)
        if not success then
            QR:Error(tostring(err))
        end
    end)
    refreshButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["TOOLTIP_RESCAN"])
        GameTooltip:Show()
    end)
    refreshButton:SetScript("OnLeave", GameTooltip_Hide)
    frame.refreshButton = refreshButton

    -- Pin toggle left of Refresh
    local pinBtn = MakePill(frame, 48, 22, L["ATLAS_PIN"] or "Pin", function()
        if QR.db then QR.db.atlasPinned = not QR.db.atlasPinned end
        UpdateAtlasPills(frame)
    end)
    pinBtn:SetPoint("RIGHT", refreshButton, "LEFT", -6, 0)
    pinBtn:SetScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
        GameTooltip:SetText(L["ATLAS_PIN_TT"] or "Keep Atlas open after casting a teleport")
        GameTooltip:Show()
    end)
    pinBtn:SetScript("OnLeave", GameTooltip_Hide)
    frame.pinBtn = pinBtn

    -- Header Row 2: Live Search, Favorites filter, Hero's Path filter, Status Summary
    local searchBox
    if QR.Chrome and QR.Chrome.CreateSearchBox then
        searchBox = QR.Chrome.CreateSearchBox(frame, 200, 20, L["ATLAS_SEARCH_PLACEHOLDER"] or "Search teleports or zones...")
    else
        searchBox = CreateFrame("EditBox", "QRAtlasSearchBox", frame, "InputBoxTemplate")
        searchBox:SetSize(200, 20)
        searchBox:SetAutoFocus(false)
    end
    searchBox:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -28)
    searchBox:HookScript("OnTextChanged", function(box)
        TeleportPanel.searchQuery = box:GetText() or ""
        if not TeleportPanel.isShowing then return end
        if searchDebounceTimer then
            searchDebounceTimer:Cancel()
            searchDebounceTimer = nil
        end
        if C_Timer and C_Timer.NewTimer then
            searchDebounceTimer = C_Timer.NewTimer(0.15, function()
                searchDebounceTimer = nil
                if TeleportPanel.isShowing and not InCombatLockdown() then
                    TeleportPanel:RefreshList()
                end
            end)
        else
            TeleportPanel:RefreshList()
        end
    end)
    frame.searchBox = searchBox
    self.searchBox = searchBox
    if searchBox.HookScript then
        pcall(searchBox.HookScript, searchBox, "OnEscapePressed", function(box)
            box:ClearFocus()
        end)
    end

    local favBtn = MakePill(frame, 76, 20, "* " .. (L["ATLAS_FAVORITES"] or "Favorites"), function()
        TeleportPanel.favoritesOnly = not TeleportPanel.favoritesOnly
        UpdateAtlasPills(frame)
        TeleportPanel:RefreshList()
    end)
    favBtn:SetPoint("LEFT", searchBox, "RIGHT", 8, 0)
    favBtn:SetScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["ATLAS_FAVORITES"] or "Favorites", 1, 0.82, 0)
        GameTooltip:AddLine(L["ATLAS_RIGHT_CLICK_FAV_TT"] or "Right-click any owned teleport to toggle favorite", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    favBtn:SetScript("OnLeave", GameTooltip_Hide)
    frame.favBtn = favBtn

    local heroBtn = MakePill(frame, 90, 20, L["ATLAS_HEROS_PATH"] or "Hero's Path", function()
        TeleportPanel.heroPathOnly = not TeleportPanel.heroPathOnly
        UpdateAtlasPills(frame)
        TeleportPanel:RefreshList()
    end)
    heroBtn:SetPoint("LEFT", favBtn, "RIGHT", 6, 0)
    heroBtn:SetScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["ATLAS_HEROS_PATH"] or "Hero's Path", 1, 0.82, 0)
        GameTooltip:AddLine(L["ATLAS_HEROS_PATH_TT"] or "Show only Mythic+ dungeon teleport spells", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    heroBtn:SetScript("OnLeave", GameTooltip_Hide)
    frame.heroBtn = heroBtn

    local statusSummary = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusSummary:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -32)
    statusSummary:SetTextColor(0.82, 0.78, 0.68)
    statusSummary:SetText("")
    frame.statusSummary = statusSummary

    UpdateAtlasPills(frame)

    -- Column headers (visible in Table view)
    local headerY = -56
    local nameHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameHeader:SetPoint("TOPLEFT", PADDING + ICON_SIZE + 10, headerY)
    nameHeader:SetText(C.WHITE .. L["NAME"] .. C.R)
    frame.nameHeader = nameHeader

    local statusHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statusHeader:SetPoint("TOPRIGHT", -PADDING - 22, headerY)
    statusHeader:SetText(C.WHITE .. L["STATUS"] .. C.R)
    frame.statusHeader = statusHeader

    local headerSep = frame:CreateTexture(nil, "ARTWORK")
    headerSep:SetColorTexture(0.55, 0.45, 0.25, 0.55)
    headerSep:SetHeight(1)
    headerSep:SetPoint("TOPLEFT", PADDING, headerY - 12)
    headerSep:SetPoint("TOPRIGHT", -PADDING, headerY - 12)
    frame.headerSep = headerSep

    local scrollFrame = CreateFrame("ScrollFrame", "QRTeleportScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", PADDING, headerY - 15)
    scrollFrame:SetPoint("BOTTOMRIGHT", -PADDING - 18, PADDING)
    frame.scrollFrame = scrollFrame
    if QR.Chrome and QR.Chrome.SkinScrollFrame then
        QR.Chrome.SkinScrollFrame(scrollFrame)
    elseif QR.SkinScrollBar then
        QR.SkinScrollBar(scrollFrame)
    end

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    local contentWidth = frame.GetWidth and frame:GetWidth() or PANEL_MIN_WIDTH
    if contentWidth < 200 then contentWidth = PANEL_MIN_WIDTH end
    scrollChild:SetSize(math_max(200, contentWidth - 42), 1)
    scrollFrame:SetScrollChild(scrollChild)
    frame.scrollChild = scrollChild

    self.frame = frame
    return frame
end

local function AddDestinationHint(entry)
    if not entry or not entry.data or (entry.status ~= STATUS.READY
        and entry.status ~= STATUS.ON_CD and entry.status ~= STATUS.OWNED) then return end
    local hint
    if entry.data.isDynamic and entry.data.destination == "Bound Location" and QR.Hearthstone then
        local destination = QR.Hearthstone:GetDestination()
        if not destination then
            hint = L["HEARTH_DESTINATION_HINT"]
        elseif destination.isDefault then
            hint = L["HEARTH_DESTINATION_DEFAULT_HINT"]
        elseif destination.source == "INN_DATABASE" then
            hint = L["HEARTH_DESTINATION_CATALOG_HINT"]
        end
    elseif entry.id == 50977 and QR.TeleportDestinations
        and not QR.TeleportDestinations:CanRouteDeathGate() then
        hint = L["DEATH_GATE_DESTINATION_HINT"]
    end
    if hint then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(C.GOLD .. hint .. C.R, nil, nil, nil, true)
    end
end

--- Configure hover highlight and tooltip with extended info on a row
-- @param row Frame The row frame to configure
function TeleportPanel:ConfigureRowTooltip(row)
    -- Reuse or create highlight texture
    local highlight = row.highlight
    if not highlight then
        highlight = row:CreateTexture(nil, "BACKGROUND")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, 0.1)
        row.highlight = highlight
    end
    highlight:Hide()

    row:SetScript("OnEnter", function(self)
        self.highlight:Show()
        -- Show tooltip with extended info
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.isSpell then
            GameTooltip:SetSpellByID(self.teleportID)
        else
            GameTooltip:SetItemByID(self.teleportID)
            -- Suppress comparison tooltips for equipped items
            if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
            if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
        end
        -- Add location info for items
        if self.entry and not self.isSpell then
            local locInfo = TeleportPanel:GetItemLocationInfo(self.teleportID, self.entry)
            if locInfo then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(locInfo, 0.7, 0.7, 1.0, true)
            end
        end
        -- Add acquisition info for missing items
        if self.entry and self.entry.status == STATUS.MISSING then
            local acqInfo = TeleportPanel:GetAcquisitionInfo(self.teleportID, self.entry)
            if acqInfo then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(C.YELLOW .. L["HOW_TO_OBTAIN"] .. C.R, 1, 1, 0)
                GameTooltip:AddLine(acqInfo, 0.8, 0.8, 0.8, true)
            end
            GameTooltip:AddLine(L["ACQUISITION_CLICK_HINT"], 1, 1, 1, true)
        end
        AddDestinationHint(self.entry)
        GameTooltip:Show()
    end)

    row:SetScript("OnLeave", function(self)
        self.highlight:Hide()
        GameTooltip_Hide()
    end)
end

--- Get icon texture ID for a teleport entry
-- @param entry table The teleport entry
-- @return number|string Icon texture ID or fallback path
local function GetIconTexture(entry)
    if entry.isSpell then
        -- C_Spell.GetSpellInfo is MayReturnNothing: uncached spell data yields
        -- nil, which is the common state right after login. The global
        -- GetSpellInfo was removed in 11.0.2, so fall back to
        -- C_Spell.GetSpellTexture the way MapSidebar.lua:64 does.
        local spellInfo = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(entry.id)
        if spellInfo and spellInfo.iconID then
            return spellInfo.iconID
        end
        if C_Spell and C_Spell.GetSpellTexture then
            local tex = C_Spell.GetSpellTexture(entry.id)
            if tex then return tex end
        end
    else
        if C_Item and C_Item.GetItemIconByID then
            local tex = C_Item.GetItemIconByID(entry.id)
            if tex then return tex end
        end
        if GetItemIcon then
            local tex = GetItemIcon(entry.id)
            if tex then return tex end
        end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

--- Configure the icon on a row - for owned items the icon IS the secure action button
-- @param row Frame The row frame
-- @param entry table The teleport entry
function TeleportPanel:ConfigureRowIcon(row, entry)
    local iconTexture = GetIconTexture(entry)
    local isOwned = entry.status == STATUS.READY or entry.status == STATUS.ON_CD or entry.status == STATUS.OWNED

    if isOwned and QR.SecureButtons and not InCombatLockdown() then
        -- Icon IS the secure action button
        local iconBtn = QR.SecureButtons:GetButton()
        if iconBtn then
            local sourceType = entry.isSpell and "spell" or (entry.data.type == QR.TeleportTypes.TOY and "toy" or "item")
            local configured = QR.SecureButtons:ConfigureButton(iconBtn, entry.id, sourceType, entry.data)
            if configured then
                iconBtn:SetSize(ICON_SIZE, ICON_SIZE)
                QR.SecureButtons:AttachOverlay(iconBtn, row, self.frame and self.frame.scrollFrame, 2, true)
                iconBtn.qrOnRightClick = function()
                    TeleportPanel:ToggleFavorite(entry.id)
                end
                iconBtn.qrAfterUse = function()
                    if not (QR.db and QR.db.atlasPinned) and not InCombatLockdown() then
                        TeleportPanel:Hide("atlas-cast")
                    end
                end

                -- Create icon texture on the secure button
                if not iconBtn.iconTexture then
                    iconBtn.iconTexture = iconBtn:CreateTexture(nil, "ARTWORK")
                    iconBtn.iconTexture:SetAllPoints()
                end
                iconBtn.iconTexture:SetTexture(iconTexture)
                QR.CropIcon(iconBtn.iconTexture)
                iconBtn.iconTexture:Show()

                -- Hide any leftover border from recycled buttons
                if iconBtn.border then
                    iconBtn.border:Hide()
                end

                -- Highlight on hover
                iconBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")

                -- Dim if on cooldown
                if entry.status == STATUS.ON_CD then
                    iconBtn:SetAlpha(0.5)
                else
                    iconBtn:SetAlpha(1.0)
                end

                -- Tooltip on the icon button
                iconBtn:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    if self.sourceType == "spell" then
                        GameTooltip:SetSpellByID(self.teleportID)
                    else
                        GameTooltip:SetItemByID(self.teleportID)
                        -- Suppress comparison tooltips for equipped items
                        if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
                        if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
                    end
                    if InCombatLockdown() then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine("|cFFFF0000" .. L["CANNOT_USE_IN_COMBAT"] .. "|r")
                    end
                    if QR.AddEquippableTooltipHint then
                        QR.AddEquippableTooltipHint(GameTooltip, self.teleportID)
                    end
                    AddDestinationHint(entry)
                    GameTooltip:AddLine(L["ATLAS_RIGHT_CLICK_FAV_TT"] or "Right-click: Toggle favorite", 0.55, 0.80, 0.95, true)
                    GameTooltip:Show()
                end)
                iconBtn:SetScript("OnLeave", function()
                    GameTooltip_Hide()
                end)

                iconBtn:Show()
                row.useButton = iconBtn

                -- Hide the static icon (secure button replaces it)
                if row.icon then row.icon:Hide() end
                return
            else
                QR.SecureButtons:ReleaseButton(iconBtn)
            end
        end
    end

    -- Fallback: static icon texture (non-owned or no button available)
    local icon = row.icon
    if not icon then
        icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon:SetPoint("LEFT", row, "LEFT", 2, 0)
        row.icon = icon
    end
    icon:SetTexture(iconTexture)
    QR.CropIcon(icon)
    -- Desaturate non-owned items
    if entry.status == STATUS.MISSING or entry.status == STATUS.NA or entry.status == STATUS.UNAVAILABLE then
        icon:SetDesaturated(true)
        icon:SetAlpha(0.5)
    else
        icon:SetDesaturated(false)
        icon:SetAlpha(1.0)
    end
    icon:Show()
end

--- Configure the name, destination, and status text columns on a row
-- @param row Frame The row frame
-- @param entry table The teleport entry
function TeleportPanel:ConfigureRowTexts(row, entry)
    local textLeftOffset = ICON_SIZE + 8

    -- Reuse or create name text (top line, next to icon)
    local nameText = row.nameText
    if not nameText then
        nameText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nameText:SetPoint("TOPLEFT", row, "TOPLEFT", textLeftOffset, -2)
        nameText:SetPoint("RIGHT", row, "RIGHT", -70, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetWordWrap(false)
        row.nameText = nameText
    end

    -- Apply status color to name (localized via WoW API)
    local name = GetLocalizedTeleportName(entry) or ("ID: " .. entry.id)
    local starPrefix = IsFavorite(entry.id) and "|cFFFFD100*|r " or ""
    local coloredName = starPrefix .. entry.status.color .. name .. "|r"
    nameText:SetText(coloredName)
    if nameText.SetTextToFit then nameText:SetTextToFit(coloredName) end
    nameText:Show()

    -- Reuse or create destination text (bottom line, below name)
    local destText = row.destText
    if not destText then
        destText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        destText:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", textLeftOffset, 2)
        destText:SetPoint("RIGHT", row, "RIGHT", -70, 0)
        destText:SetJustifyH("LEFT")
        destText:SetWordWrap(false)
        row.destText = destText
    end
    destText:SetTextColor(0.6, 0.6, 0.6)
    local destLabel = GetLocalizedDestination(entry) or L["UNKNOWN"]
    destText:SetText(destLabel)
    if destText.SetTextToFit then destText:SetTextToFit(destLabel) end
    destText:Show()

    -- Reuse or create status text (right-aligned, vertically centered)
    local statusText = row.statusText
    if not statusText then
        statusText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        statusText:SetPoint("RIGHT", row, "RIGHT", -5, 0)
        statusText:SetJustifyH("RIGHT")
        row.statusText = statusText
    end

    -- Format status with cooldown time if applicable
    local statusStr = entry.status.text or entry.status.key or "?"
    if entry.status == STATUS.ON_CD and entry.cooldownRemaining then
        local timeStr = QR.CooldownTracker:FormatTime(entry.cooldownRemaining)
        statusStr = statusStr .. " " .. timeStr
    end
    statusText:SetText(entry.status.color .. statusStr .. "|r")
    statusText:Show()

    if entry.status == STATUS.MISSING and not row.helpButton then
        local helpButton = QR.CreateModernButton(row, 116, 24)
        helpButton:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        helpButton:SetText(L["ACQUISITION_HELP"])
        helpButton:SetScript("OnClick", function()
            if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            TeleportPanel:ShowAcquisitionHelp(row.entry)
        end)
        helpButton:SetScript("OnEnter", function(button)
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            local unavailable = TeleportPanel:IsAcquisitionUnavailable(row.entry)
            GameTooltip:SetText(L[unavailable and "ACQUISITION_UNOBTAINABLE" or "ACQUISITION_HELP"])
            if unavailable then GameTooltip:AddLine(L["ACQUISITION_UNOBTAINABLE_HINT"], 0.8, 0.8, 0.8, true) end
            GameTooltip:Show()
        end)
        helpButton:SetScript("OnLeave", GameTooltip_Hide)
        row.helpButton = helpButton
    end
    local missing = entry.status == STATUS.MISSING
    if row.helpButton then
        row.helpButton:SetShown(missing)
        local helpLabel = L[self:IsAcquisitionUnavailable(entry)
            and "ACQUISITION_UNOBTAINABLE_SHORT" or "ACQUISITION_HELP"]
        row.helpButton:SetText(helpLabel)
        if row.helpButton.GetFontString and row.helpButton:GetFontString() and row.helpButton:GetFontString().GetStringWidth then
            row.helpButton:SetWidth(math_max(116, (row.helpButton:GetFontString():GetStringWidth() or 0) + 18))
        end
    end
    if missing then statusText:Hide() end
    -- Keep a dedicated action visible without placing it over the item name.
    local rightReserve = missing and -128 or -92
    nameText:SetPoint("RIGHT", row, "RIGHT", rightReserve, 0)
    destText:SetPoint("RIGHT", row, "RIGHT", rightReserve, 0)
end

--- Create a row for a single teleport entry
-- @param entry table The teleport entry
-- @param yOffset number Vertical offset for the row
-- @return Frame The created row frame
function TeleportPanel:CreateTeleportRow(entry, yOffset)
    local scrollChild = self.frame.scrollChild
    local panelWidth = self.frame:GetWidth()

    -- Get row frame from pool (or create new)
    local row = self:GetRowFrame()
    row:SetParent(scrollChild)
    row:SetSize(panelWidth - 50, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -yOffset)
    row:EnableMouse(true)
    row:Show()

    -- Store data for tooltip
    row.teleportID = entry.id
    row.isSpell = entry.isSpell
    row.data = entry.data
    row.entry = entry

    self:ConfigureRowTooltip(row)
    self:ConfigureRowIcon(row, entry)
    self:ConfigureRowTexts(row, entry)
    row:SetScript("OnMouseUp", nil)
    if entry.status == STATUS.MISSING then
        row:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                TeleportPanel:OpenAcquisitionDetails(row.entry)
            elseif button == "RightButton" then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                TeleportPanel:ShowAcquisitionHelp(row.entry)
            end
        end)
    else
        row:SetScript("OnMouseUp", function(_, button)
            if button == "RightButton" then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                TeleportPanel:ToggleFavorite(entry.id)
            end
        end)
    end

    return row
end

--- Get item location information (bags, bank, etc.)
-- @param itemID number The item ID
-- @param entry table The teleport entry
-- @return string|nil Location description or nil
function TeleportPanel:GetItemLocationInfo(itemID, entry)
    if not itemID then return nil end

    local data = entry and entry.data
    local itemType = data and data.type

    -- Toys are account-wide, no specific location
    if itemType == QR.TeleportTypes.TOY then
        if PlayerHasToy and PlayerHasToy(itemID) then
            return L["LOC_TOY_COLLECTION"]
        end
        return nil
    end

    -- Check bag scan cache to avoid scanning 150+ slots on every tooltip hover
    local now = GetTime()
    if now - bagScanCacheTime >= BAG_CACHE_TTL then
        wipe(bagScanCache)
        bagScanCacheTime = now
    elseif bagScanCache[itemID] ~= nil then
        return bagScanCache[itemID]
    end

    -- Use shared container API helpers from PlayerInventory (DRY)
    local safeNumSlots = QR.PlayerInventory.SafeGetContainerNumSlots
    local safeItemID = QR.PlayerInventory.SafeGetContainerItemID

    -- Check bags (0-4 standard + 5 reagent bag in Retail)
    local result = nil
    for bag = 0, 5 do
        local numSlots = safeNumSlots(bag)
        for slot = 1, numSlots do
            if safeItemID(bag, slot) == itemID then
                result = string_format(L["LOC_IN_BAGS"], bag, slot)
                bagScanCache[itemID] = result
                return result
            end
        end
    end

    -- Check bank (if we can access it)
    if IsAtBank and IsAtBank() then
        -- Main bank slots (bag -1)
        local numBankSlots = safeNumSlots(-1)
        for slot = 1, numBankSlots do
                if safeItemID(-1, slot) == itemID then
                    result = L["LOC_IN_BANK_MAIN"]
                    bagScanCache[itemID] = result
                    return result
                end
        end
        -- Bank bags (5-11)
        for bag = 5, 11 do
            local numSlots = safeNumSlots(bag)
            for slot = 1, numSlots do
                if safeItemID(bag, slot) == itemID then
                    result = string_format(L["LOC_IN_BANK_BAG"], bag - 4)
                    bagScanCache[itemID] = result
                    return result
                end
            end
        end
    end

    -- If owned but not found, might be in bank (not at bank NPC)
    if entry and (entry.status == STATUS.OWNED or entry.status == STATUS.READY or entry.status == STATUS.ON_CD) then
        result = L["LOC_BANK_OR_BAGS"]
        bagScanCache[itemID] = result
        return result
    end

    -- Cache nil result too (as false, since cache uses ~= nil check)
    bagScanCache[itemID] = false
    return nil
end

--- Check if a reputation requirement is satisfied
-- @param factionName string The faction name (English)
-- @param requiredLevel string The required standing (e.g., "Exalted", "Revered")
-- @return boolean, number, string Whether met, current standing value, standing name
local function CheckReputationRequirement(factionName, requiredLevel)
    if not factionName then return false, 0, L["UNKNOWN"] end

    local standingValues = {
        ["Hated"] = 1, ["Hostile"] = 2, ["Unfriendly"] = 3, ["Neutral"] = 4,
        ["Friendly"] = 5, ["Honored"] = 6, ["Revered"] = 7, ["Exalted"] = 8,
    }
    local requiredValue = standingValues[requiredLevel] or 5
    local targetLower = factionName:lower()

    local rep = _G.C_Reputation
    if rep and rep.GetNumFactions and rep.GetFactionDataByIndex then
        local count = rep.GetNumFactions() or 0
        for i = 1, count do
            local data = rep.GetFactionDataByIndex(i)
            if type(data) == "table" and data.name and data.name:lower() == targetLower then
                local standingID = data.reaction or 4
                local standingName = _G["FACTION_STANDING_LABEL" .. standingID] or L["UNKNOWN"]
                return standingID >= requiredValue, standingID, standingName
            end
        end
    end

    local numFactions = _G.GetNumFactions and _G.GetNumFactions() or 0
    for i = 1, numFactions do
        local name, _, standingID = _G.GetFactionInfo(i)
        if name and name:lower() == targetLower then
            local standingName = _G["FACTION_STANDING_LABEL" .. standingID] or L["UNKNOWN"]
            return standingID >= requiredValue, standingID, standingName
        end
    end

    return false, 0, L["UNKNOWN"]
end

--- Check if a quest requirement is satisfied
-- @param questID number The quest ID
-- @return boolean, boolean Whether completed, whether on quest log
local function CheckQuestRequirement(questID)
    if not questID then return false, false end

    local isComplete = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
        and C_QuestLog.IsQuestFlaggedCompleted(questID)
    local isOnLog = C_QuestLog and C_QuestLog.IsOnQuest
        and C_QuestLog.IsOnQuest(questID)

    return isComplete or false, isOnLog or false
end

--- Check if an achievement requirement is satisfied
-- @param achievementID number The achievement ID
-- @return boolean, string Whether completed, achievement name
local function CheckAchievementRequirement(achievementID)
    if not achievementID then return false, L["UNKNOWN"] end

    local id, name, _, completed = GetAchievementInfo(achievementID)
    return completed or false, name or L["REQ_ACHIEVEMENT"]
end

--- Get acquisition information for missing items with requirement checks
-- @param itemID number The item ID
-- @param entry table The teleport entry
-- @return string|nil Acquisition info or nil
function TeleportPanel:GetAcquisitionInfo(itemID, entry, forParchment)
    L = QR.L
    if not itemID or not entry then return nil end

    local data = entry.data
    if not data then return nil end

    local cOK = forParchment and (C.PARCHMENT_READY or "|cFF0A4D14") or "|cFF00FF00"
    local cWarn = forParchment and (C.PARCHMENT_WARN or "|cFF7A4200") or "|cFFFFFF00"
    local cLabel = forParchment and (C.PARCHMENT_TITLE or "|cFF241205") or C.WHITE
    local cMuted = forParchment and (C.PARCHMENT_MUTED or "|cFF472B12") or C.GRAY

    if self:IsAcquisitionUnavailable(entry) then
        return cMuted .. L["ACQUISITION_UNOBTAINABLE"] .. C.R .. "\n" .. L["ACQUISITION_UNOBTAINABLE_HINT"]
    end

    local lines = {}

    -- Check for reputation requirement
    if data.requiredRep then
        local factionName = data.requiredRep.faction or L["UNKNOWN"]
        local requiredLevel = data.requiredRep.level or "Friendly"
        local isMet, currentStanding, standingName = CheckReputationRequirement(factionName, requiredLevel)

        local statusIcon = isMet and "|A:common-icon-checkmark:14:14|a" or "|A:common-icon-redx:14:14|a"
        local statusColor = isMet and cOK or cWarn

        -- Use localized standing name from WoW globals (FACTION_STANDING_LABEL1..8)
        local standingValues = {
            ["Hated"] = 1, ["Hostile"] = 2, ["Unfriendly"] = 3, ["Neutral"] = 4,
            ["Friendly"] = 5, ["Honored"] = 6, ["Revered"] = 7, ["Exalted"] = 8,
        }
        local reqVal = standingValues[requiredLevel] or 5
        local localizedLevel = _G and _G["FACTION_STANDING_LABEL" .. reqVal] or requiredLevel

        table_insert(lines, string_format("%s %s: %s%s|r - %s",
            statusIcon, L["REQ_REPUTATION"], statusColor, localizedLevel, factionName))
        if not isMet and standingName ~= L["UNKNOWN"] then
            table_insert(lines, string_format("   %s: %s", L["REQ_CURRENT"], standingName))
        end
    end

    -- Check for quest requirement
    if data.requiredQuest then
        local questID = data.requiredQuest.id
        local questName = data.requiredQuest.name or string_format(L["QUEST_FALLBACK"], questID)
        local isComplete, isOnLog = CheckQuestRequirement(questID)

        local statusIcon = isComplete and "|A:common-icon-checkmark:14:14|a" or "|A:common-icon-redx:14:14|a"
        local questLink = questID and GetQuestLink and GetQuestLink(questID)
        local displayName = questLink or questName

        if isComplete then
            table_insert(lines, string_format("%s %s: %s (%s)", statusIcon, L["REQ_QUEST"], displayName, L["REQ_COMPLETE"]))
        elseif isOnLog then
            table_insert(lines, string_format("%s %s: %s (%s)", statusIcon, L["REQ_QUEST"], displayName, L["REQ_IN_PROGRESS"]))
        else
            table_insert(lines, string_format("%s %s: %s (%s)", statusIcon, L["REQ_QUEST"], displayName, L["REQ_NOT_STARTED"]))
        end
    end

    -- Check for achievement requirement
    if data.requiredAchievement then
        local achievementID = data.requiredAchievement.id
        local isComplete, achievementName = CheckAchievementRequirement(achievementID)

        local statusIcon = isComplete and "|A:common-icon-checkmark:14:14|a" or "|A:common-icon-redx:14:14|a"
        local achievementLink = achievementID and GetAchievementLink and GetAchievementLink(achievementID)
        local displayName = achievementLink or achievementName

        table_insert(lines, string_format("%s %s: %s", statusIcon, L["REQ_ACHIEVEMENT"], displayName))
    end

    if data.profession == "Engineering" or data.type == QR.TeleportTypes.ENGINEERING then
        local hasProfession = QR.PlayerInfo and QR.PlayerInfo:HasEngineering()
        local icon = hasProfession and "|A:common-icon-checkmark:14:14|a" or "|A:common-icon-redx:14:14|a"
        table_insert(lines, icon .. " " .. L["HINT_REQUIRES_ENGINEERING"])
    end

    -- Add vendor/NPC info if available
    if data.vendor then
        local vendorName = data.vendor.name or L["UNKNOWN_VENDOR"]
        local vendorLocation = data.vendor.location or ""
        local vendorMapID = data.vendor.mapID
        local vendorX = data.vendor.x
        local vendorY = data.vendor.y

        local locationStr = vendorLocation
        if vendorMapID and C_Map and C_Map.GetMapInfo then
            local mapInfo = C_Map.GetMapInfo(vendorMapID)
            if mapInfo then
                locationStr = mapInfo.name
                if vendorX and vendorY then
                    locationStr = locationStr .. string_format(" (%.1f, %.1f)", vendorX * 100, vendorY * 100)
                end
            end
        end

        table_insert(lines, string_format(cLabel .. L["LOC_VENDOR"] .. C.R .. " %s", vendorName))
        if locationStr and locationStr ~= "" then
            table_insert(lines, string_format("   %s %s", L["LOC_LOCATION"], locationStr))
        end

        -- Store vendor info for Nav button
        entry.vendorMapID = vendorMapID
        entry.vendorX = vendorX
        entry.vendorY = vendorY
        entry.vendorName = vendorName
    end

    -- Add specific acquisition text (localized via L[] keys)
    if data.acquisition then
        local localizedAcq = GetLocalizedAcquisition(data.acquisition)
        table_insert(lines, cMuted .. localizedAcq .. C.R)
    end

    -- Generic hints based on item type (only if no specific info)
    if #lines == 0 then
        local itemType = data.type
        if itemType == QR.TeleportTypes.TOY then
            return L["HINT_CHECK_TOY_VENDORS"]
        elseif itemType == QR.TeleportTypes.ENGINEERING then
            return L["HINT_REQUIRES_ENGINEERING"]
        end
        return L["HINT_CHECK_WOWHEAD"]
    end

    return table_concat(lines, "\n")
end

--- Get vendor location for Nav button
-- @param entry table The teleport entry
-- @return number|nil, number|nil, number|nil, string|nil mapID, x, y, name
function TeleportPanel:GetVendorLocation(entry)
    if not entry or not entry.data then return nil end

    local data = entry.data
    local vendor = data.vendor
    local function finite(value)
        return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
            and value == value and value > -math.huge and value < math.huge
    end
    if type(vendor) == "table" and finite(vendor.mapID) and vendor.mapID > 0 and vendor.mapID % 1 == 0
        and finite(vendor.x) and finite(vendor.y) and vendor.x >= 0 and vendor.x <= 1 and vendor.y >= 0 and vendor.y <= 1 then
        return vendor.mapID, vendor.x, vendor.y, vendor.name
    end

    return nil
end

local function IsAcquisitionID(id)
    return not (issecretvalue and issecretvalue(id)) and type(id) == "number"
        and id > 0 and id < math.huge and id % 1 == 0
end

--- Return a copyable public reference URL; item names never become URL input.
function TeleportPanel:GetAcquisitionURL(entry)
    local id = entry and entry.id
    if not IsAcquisitionID(id) then return nil end
    return string_format("https://www.wowhead.com/%s=%d", entry.isSpell and "spell" or "item", id)
end

--- Only complete, explicit ATT evidence can label a missing acquisition.
-- The preview's character filter excludes removed sources, so inspect the
-- raw indexed matches here. Never retain ATT objects or scan its full tree.
function TeleportPanel:IsAcquisitionUnavailable(entry)
    if not entry or entry.status ~= STATUS.MISSING or not IsAcquisitionID(entry.id) then return false end
    local att = _G.AllTheThings or _G.ATTC
    if type(att) ~= "table" or type(att.SearchForField) ~= "function" then return false end
    local phases = att.PhaseConstants
    if type(phases) ~= "table" or not IsAcquisitionID(phases.REMOVED_FROM_GAME)
        or not IsAcquisitionID(phases.NEVER_IMPLEMENTED) then return false end
    local field = entry.isSpell and "spellID" or "itemID"
    local ok, matches = pcall(att.SearchForField, field, entry.id)
    if not ok or type(matches) ~= "table" then return false end
    local count = 0
    for index in pairs(matches) do
        count = count + 1
        if count > 32 or not IsAcquisitionID(index) or index > 32 then return false end
    end
    if count == 0 then return false end
    for index = 1, count do
        local node = rawget(matches, index)
        if type(node) ~= "table" then return false end
        local id = rawget(node, field)
        if not IsAcquisitionID(id) or id ~= entry.id then return false end
        -- Removed unbound/BoE items can still have tradeable existing copies.
        if not entry.isSpell then
            local binding = rawget(node, "b")
            if (issecretvalue and issecretvalue(binding)) or binding ~= 1 then return false end
        end
        local removed, seen = false, {}
        for _ = 1, 16 do
            if type(node) ~= "table" or seen[node] then return false end
            seen[node] = true
            local phase = rawget(node, "u")
            if issecretvalue and issecretvalue(phase) then return false end
            if phase ~= nil then
                if not IsAcquisitionID(phase) or (phase ~= phases.REMOVED_FROM_GAME
                    and phase ~= phases.NEVER_IMPLEMENTED) then return false end
                removed = true
            end
            node = rawget(node, "sourceParent") or rawget(node, "parent")
            if node == nil then break end
        end
        -- Truncation and unmarked alternatives remain unknown, even if an
        -- earlier historical source was explicitly removed.
        if node ~= nil or not removed then return false end
    end
    return true
end

-- Verified ATT API: src/base.lua exposes AllTheThings/ATTC;
-- src/UI/Window Definitions.lua CreatePopoutForSearch accepts itemID:<id>
-- and spellID:<id>, exactly as its own /att command does. No ATT dependency.
function TeleportPanel:OpenInATT(entry)
    if InCombatLockdown() or not self:GetAcquisitionURL(entry) then return false end
    local att = _G.AllTheThings or _G.ATTC
    if type(att) ~= "table" or type(att.CreatePopoutForSearch) ~= "function" then return false end
    local ok, opened = pcall(att.CreatePopoutForSearch,string_format("%s:%d",entry.isSpell and "spellID" or "itemID",entry.id))
    return ok and opened == true
end

function TeleportPanel:OpenAcquisitionDetails(entry)
    if self:OpenInATT(entry) then return true end
    return self:ShowAcquisitionHelp(entry)
end

-- ATT's current-character filter ignores account collection display settings.
-- Validate the whole source ancestry before picking any NPC from it; a gate
-- above that NPC still applies. Avoid ATT's unbounded recursive convenience API.
local function GetATTSourcePaths(panel, entry)
    local att = _G.AllTheThings or _G.ATTC
    if not panel:GetAcquisitionURL(entry) or type(att) ~= "table"
        or type(att.SearchForField) ~= "function" or type(att.CurrentCharacterFilters) ~= "function" then return {} end
    local field = entry.isNPC and "npcID" or (entry.isSpell and "spellID" or "itemID")
    local ok, matches = pcall(att.SearchForField, field, entry.id)
    if not ok or type(matches) ~= "table" then return {} end
    local paths = {}
    for index = 1, math_min(#matches, 12) do
        local node, seen, path = rawget(matches, index), {}, {}
        for _ = 1, 12 do
            if type(node) ~= "table" or seen[node] then break end
            seen[node] = true
            local filtered, eligible = pcall(att.CurrentCharacterFilters, node)
            if not filtered or (issecretvalue and issecretvalue(eligible)) or eligible ~= true then break end
            path[#path + 1] = node
            node = rawget(node, "sourceParent") or rawget(node, "parent")
            if node == nil then paths[#paths + 1] = path; break end
        end
    end
    return paths
end

--- Small, read-only preview from ATT's indexed result. Full variants and
-- dynamic unlock logic remain in ATT's own popout; do not flatten its tree.
function TeleportPanel:GetATTAcquisitionInfo(entry, sourcePath)
    L = QR.L
    local path = sourcePath or GetATTSourcePaths(self, entry)[1]
    if not path then return nil end
    local lines,used = {},{}
    local function safeString(value)
        if not (issecretvalue and issecretvalue(value)) and type(value) == "string" and value ~= "" then return value:sub(1,600) end
    end
    local function questName(id)
        if not IsAcquisitionID(id) then return nil end
        local success,name
        if C_QuestLog and C_QuestLog.GetTitleForQuestID then success,name=pcall(C_QuestLog.GetTitleForQuestID,id) end
        return success and safeString(name) or string_format(L["QUEST_FALLBACK"],id)
    end
    local function add(text)
        if text and not used[text] and #lines < 8 then lines[#lines+1]=text;used[text]=true end
    end
    for _,node in ipairs(path) do
        if #lines >= 8 then break end
        local description=safeString(rawget(node,"description"))
        if description then add(description) end
        for key, label in pairs({ minReputation = "ACQUISITION_REPUTATION_MIN",
            maxReputation = "ACQUISITION_REPUTATION_MAX", minRenown = "ACQUISITION_RENOWN_MIN" }) do
            local rule = rawget(node, key)
            if type(rule) == "table" and not (issecretvalue and issecretvalue(rule)) then
                local faction, amount = rawget(rule, 1), rawget(rule, 2)
                if IsAcquisitionID(faction) and not (issecretvalue and issecretvalue(amount))
                    and type(amount) == "number" and amount == amount and amount > -math.huge and amount < math.huge then
                    local api = _G.C_Reputation
                    local success, info
                    if api and api.GetFactionDataByID then success, info = pcall(api.GetFactionDataByID, faction) end
                    local name = success and type(info) == "table" and safeString(info.name)
                        or string_format(L["ACQUISITION_FACTION_FALLBACK"], faction)
                    add(string_format(L[label], name, amount))
                end
            end
        end
        local quest=questName(rawget(node,"questID"))
        if quest then add(L["REQ_QUEST"] .. ": " .. quest) end
        local prerequisites=rawget(node,"sourceQuests")
        if type(prerequisites) == "table" and #prerequisites > 0 and #prerequisites <= 6 then
            local names={}
            for _,id in ipairs(prerequisites) do
                local name=questName(id)
                if name then names[#names+1]=name end
            end
            local required=rawget(node,"sqreq") or #prerequisites
            if #names == #prerequisites and type(required) == "number" and required >= 0 and required <= #names and required % 1 == 0 then
                add(string_format(L["ACQUISITION_QUEST_GROUP"],required,#names,table_concat(names,", ")))
            end
        end
        if rawget(node,"requireSkill") == 202 then add(L["HINT_REQUIRES_ENGINEERING"]) end
        local costs=rawget(node,"cost")
        local currencyAPI = _G.C_CurrencyInfo
        if type(costs) == "table" and currencyAPI and currencyAPI.GetCurrencyInfo then
            for index=1,math_min(#costs,6) do
                local cost=rawget(costs,index)
                if type(cost) == "table" and cost[1] == "c" and type(cost[2]) == "number"
                    and type(cost[3]) == "number" and cost[3] > 0 and cost[3] < math.huge then
                    local success,info=pcall(currencyAPI.GetCurrencyInfo,cost[2])
                    local name=success and type(info) == "table" and safeString(info.name)
                    if name then add(L["ACQUISITION_COST"] .. ": " .. string_format("%g %s",cost[3],name)) end
                end
            end
        end
    end
    if #lines > 0 then return L["ACQUISITION_ATT_SOURCE"] .. ":\n" .. table_concat(lines,"\n") end
end

-- CurrentCharacterFilters does not evaluate quest completion, level, or timed
-- availability. Map only the same supported conditions as the catalogue
-- importer; an uncertain source can still be read/opened in ATT without a route.
local function IsATTVendor(path, index)
    local att = _G.AllTheThings or _G.ATTC
    local constants = type(att) == "table" and rawget(att, "HeaderConstants")
    local vendors = type(constants) == "table" and rawget(constants, "VENDORS")
    if (issecretvalue and issecretvalue(vendors)) or type(vendors) ~= "number"
        or vendors >= 0 or vendors <= -math.huge or vendors % 1 ~= 0 then return false end
    local parent = path[index + 1]
    local header = parent and rawget(parent, "headerID")
    -- Match ATT's NPC vendor classification, not every NPC that drops loot.
    return not (issecretvalue and issecretvalue(header)) and header == vendors
end

local function GetATTPurchaseNode(path)
    if not IsAcquisitionID(rawget(path[1], "itemID")) or rawget(path[1], "npcID") then return nil end
    for index = 2, #path do
        if rawget(path[index], "questID") then return nil end
        if IsAcquisitionID(rawget(path[index], "npcID")) then
            return IsATTVendor(path, index) and path[1] or nil
        end
    end
end

local function IsATTSourceRoutable(catalog, path, purchaseNode)
    local purchaseRequirements = {}
    local function number(value)
        return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
            and value > -math.huge and value < math.huge
    end
    for _, node in ipairs(path) do
        for _, key in ipairs({ "e", "eventID", "u", "unobtainable", "rwp", "pb",
            "isWorldQuest", "isWeekly", "isDaily", "isMonthly", "OnUpdate", "OnClick", "customCollect" }) do
            if rawget(node, key) ~= nil then return false end
        end
        local added = rawget(node, "awp")
        if added ~= nil then
            local ok, _, _, _, interface = pcall(GetBuildInfo)
            if not ok or not IsAcquisitionID(added) or not IsAcquisitionID(interface)
                or added > interface then return false end
        end
        local req = {}
        local level = rawget(node, "lvl")
        if level ~= nil then
            if type(level) == "table" and not (issecretvalue and issecretvalue(level)) then
                -- Catalogue requirements support a minimum, not a level range.
                if rawget(level, 2) ~= nil then return false end
                level = rawget(level, 1)
            end
            if not number(level) or level < 0 or level % 1 ~= 0 then return false end
            req.lvl = level
        end
        for _, key in ipairs({ "minReputation", "maxReputation", "minRenown" }) do
            local rule = rawget(node, key)
            if rule ~= nil then
                if (issecretvalue and issecretvalue(rule)) or type(rule) ~= "table" then return false end
                local faction, amount = rawget(rule, 1), rawget(rule, 2)
                if not IsAcquisitionID(faction) or not number(amount) or rawget(rule, 3) ~= nil then return false end
                -- An item's reputation price gate does not prevent visiting
                -- its vendor. NPC/ancestor reputation remains an access gate.
                local requirements = node == purchaseNode and purchaseRequirements or req
                requirements[key] = { faction, amount }
            end
        end
        local covenant = rawget(node, "covenantID")
        if covenant ~= nil then
            if not IsAcquisitionID(covenant) then return false end
            req.covenantID = covenant
        end
        local quests, required = rawget(node, "sourceQuests"), rawget(node, "sqreq")
        if quests ~= nil then
            if (issecretvalue and issecretvalue(quests)) or type(quests) ~= "table" or #quests > 64 then return false end
            local ids, seen, count = {}, {}, 0
            for key in next, quests do
                count = count + 1
                if count > 64 or not IsAcquisitionID(key) or key > #quests then return false end
            end
            for index = 1, #quests do
                local id = rawget(quests, index)
                if not IsAcquisitionID(id) or seen[id] then return false end
                ids[index], seen[id] = id, true
            end
            if required == nil then required = #ids end
            if not number(required) or required < 0 or required > #ids or required % 1 ~= 0 then return false end
            req.questGroups = { { ids = ids, required = required } }
        elseif required ~= nil then
            return false
        end
        if next(req) then
            if type(catalog.CheckRequirements) ~= "function" then return false end
            local ok, available = pcall(catalog.CheckRequirements, catalog, req)
            if not ok or (issecretvalue and issecretvalue(available)) or available ~= true then return false end
        end
    end
    local purchaseAvailable
    if next(purchaseRequirements) then
        if type(catalog.CheckRequirements) == "function" then
            local ok, available = pcall(catalog.CheckRequirements, catalog, purchaseRequirements)
            if ok and not (issecretvalue and issecretvalue(available)) and type(available) == "boolean" then
                purchaseAvailable = available
            end
        end
    else
        purchaseRequirements = nil
    end
    return true, purchaseRequirements, purchaseAvailable
end

-- Only coordinates owned by an identified NPC establish a vendor/giver
-- position. ATT 5.3 uses map-keyed arrays of percentage coordinate pairs.
local function GetATTNPCPoint(node, isVendor)
    local npcID, coords = rawget(node, "npcID"), rawget(node, "coords")
    if not IsAcquisitionID(npcID) or type(coords) ~= "table"
        or (issecretvalue and issecretvalue(coords)) then return nil end
    local maps = {}
    for mapID in next, coords do
        if not IsAcquisitionID(mapID) or #maps >= 12 then return nil end
        maps[#maps + 1] = mapID
    end
    table_sort(maps)
    for _, mapID in ipairs(maps) do
        local points = rawget(coords, mapID)
        if type(points) == "table" and not (issecretvalue and issecretvalue(points)) then
            for index = 1, math_min(#points, 12) do
                local pair = rawget(points, index)
                if type(pair) == "table" and not (issecretvalue and issecretvalue(pair)) and rawget(pair, 3) == nil then
                    local x, y = rawget(pair, 1), rawget(pair, 2)
                    local secret = issecretvalue and (issecretvalue(x) or issecretvalue(y))
                    if not secret and type(x) == "number" and type(y) == "number"
                        and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
                        local name = rawget(node, "name")
                        local att = _G.AllTheThings or _G.ATTC
                        local names = type(att) == "table" and rawget(att, "NPCNameFromID")
                        if type(name) ~= "string" and type(names) == "table" then name = rawget(names, npcID) end
                        if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" or name == "" then
                            name = string_format(QR.L["ACQUISITION_NPC_FALLBACK"], npcID)
                        end
                        return { mapID = mapID, x = x / 100, y = y / 100, npcID = npcID, name = name,
                            kind = isVendor and "vendor" or "npc", source = "ATT",
                            sourceKind = "npc", sourceID = npcID, attSourceNode = node }
                    end
                end
            end
        end
    end
end

--- Resolve an ATT item/spell source or an explicitly requested NPC. The optional
-- source identity pins a later click to the original result while rechecking
-- its current ancestry, access, and coordinates. No ATT object is modified.
-- purchaseRequirements contains copied reputation/renown pairs from the leaf
-- item; purchaseAvailable describes those gates only, not a promise of stock.
function TeleportPanel:GetATTSourceLocation(entry, expectedSourceNode)
    local catalog = QR.Catalog or {}
    local field = entry and entry.isNPC and "npcID" or (entry and entry.isSpell and "spellID" or "itemID")
    local giverPoints, giverLookups = {}, 0
    for _, path in ipairs(GetATTSourcePaths(self, entry)) do
        local allowed, purchaseRequirements, purchaseAvailable = IsATTSourceRoutable(catalog, path, GetATTPurchaseNode(path))
        if rawget(path[1], field) == entry.id and allowed then
            for pathIndex, node in ipairs(path) do
                if (not entry.isNPC or rawget(node, "npcID") == entry.id)
                    and (not expectedSourceNode or node == expectedSourceNode) then
                    local point = GetATTNPCPoint(node, IsATTVendor(path, pathIndex))
                    if point then
                        point.purchaseRequirements, point.purchaseAvailable = purchaseRequirements, purchaseAvailable
                        return point, path
                    end
                end
                -- Quest coordinates are references, not guaranteed giver
                -- positions. Follow explicit qgs IDs to independent NPC nodes.
                local qgs = not entry.isNPC and IsAcquisitionID(rawget(node, "questID")) and rawget(node, "qgs")
                if type(qgs) == "table" and not (issecretvalue and issecretvalue(qgs)) then
                    for index = 1, math_min(#qgs, 12) do
                        local npcID = rawget(qgs, index)
                        if IsAcquisitionID(npcID) then
                            if giverPoints[npcID] == nil and giverLookups < 12 then
                                giverLookups = giverLookups + 1
                                giverPoints[npcID] = self:GetATTSourceLocation({ id = npcID, isNPC = true }, expectedSourceNode) or false
                            end
                            local point = giverPoints[npcID]
                            if point then
                                point.kind, point.questID = "quest", rawget(node, "questID")
                                return point, path
                            end
                        end
                    end
                end
            end
        end
    end
end

--- Match an indexed ATT source relationship to an independently recorded
-- NPC/quest-giver coordinate. Never treat item/quest reference coords as a
-- vendor position, traverse the full ATT database, or mutate ATT's objects.
function TeleportPanel:GetAcquisitionLocation(entry)
    if self:IsAcquisitionUnavailable(entry) then return nil end
    local mapID,x,y,name = self:GetVendorLocation(entry)
    if mapID then return {mapID=mapID,x=x,y=y,name=name,kind="vendor"} end
    local catalog = QR.Catalog
    if not catalog then return nil end
    local quest = entry and entry.data and entry.data.requiredQuest
    if quest and quest.id then
        local givers = catalog:GetQuestLocations(quest.id,"giver",true)
        if givers[1] then return givers[1] end
    end
    local attPoint, attPath = self:GetATTSourceLocation(entry)
    if attPoint then return attPoint, attPath end
    catalog:Initialize()
    for _,path in ipairs(GetATTSourcePaths(self, entry)) do
        local allowed, purchaseRequirements, purchaseAvailable = IsATTSourceRoutable(catalog, path, GetATTPurchaseNode(path))
        if allowed then
            for _,current in ipairs(path) do
                local npcID,questID = rawget(current,"npcID"),rawget(current,"questID")
                if IsAcquisitionID(npcID) then
                    local points = catalog.byNPC[npcID] or {}
                    for pointIndex=1,math_min(#points,12) do
                        local point = points[pointIndex]
                        if self:GetVendorLocation({data={vendor=point}}) and catalog:IsAvailable(point,true) then
                            if purchaseRequirements then
                                local copy = {}
                                for key, value in pairs(point) do copy[key] = value end
                                copy.purchaseRequirements, copy.purchaseAvailable = purchaseRequirements, purchaseAvailable
                                return copy, path
                            end
                            return point,path
                        end
                    end
                elseif IsAcquisitionID(questID) then
                    local givers = catalog:GetQuestLocations(questID,"giver",true)
                    if givers[1] then return givers[1],path end
                end
            end
        end
    end
end

--- User-initiated source help is an ordinary window, separate from casting.
function TeleportPanel:ShowAcquisitionHelp(entry)
    L = QR.L
    if not entry or not entry.data then return false end
    local url = self:GetAcquisitionURL(entry)
    if not url then return false end
    if not self.acquisitionFrame then
        local frame
        if QR.Chrome and QR.Chrome.CreateParchmentDrawer then
            frame = QR.Chrome.CreateParchmentDrawer({
                name = "QuickRouteAcquisitionFrame",
                title = L["ACQUISITION_HELP"],
                width = 420,
                height = 334,
                frameStrata = "DIALOG",
                unmanaged = false,
            })
        else
            frame = QR.CreateStandardWindow({ name = "QuickRouteAcquisitionFrame", title = L["ACQUISITION_HELP"], width = 420, height = 334 })
        end
        self.acquisitionFrame = frame
        local host = frame.Content or frame
        local name = host:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        name:SetPoint("TOPLEFT", 6, -4)
        name:SetPoint("TOPRIGHT", -6, -4)
        name:SetJustifyH("LEFT")
        frame.itemName = name
        local scroll = CreateFrame("ScrollFrame", "QuickRouteAcquisitionScroll", host, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -8)
        scroll:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -22, 96)
        QR.SkinScrollBar(scroll)
        local child = CreateFrame("Frame", nil, scroll)
        child:SetSize(366, 140)
        scroll:SetScrollChild(child)
        local details = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        details:SetTextColor(0.14, 0.08, 0.03, 1)
        details:SetPoint("TOPLEFT")
        details:SetWidth(358)
        details:SetJustifyH("LEFT")
        details:SetWordWrap(true)
        frame.details, frame.detailContent, frame.detailScroll = details, child, scroll
        local copyHint = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        copyHint:SetPoint("BOTTOMLEFT", 6, 66)
        copyHint:SetPoint("BOTTOMRIGHT", -6, 66)
        copyHint:SetJustifyH("LEFT")
        copyHint:SetTextColor(0.16, 0.11, 0.06, 1)
        copyHint:SetText(L["ACQUISITION_COPY_LINK"] or "Copy Wowhead link:")
        local link = CreateFrame("EditBox", nil, host, "InputBoxTemplate")
        link:SetPoint("BOTTOMLEFT", 10, 40)
        link:SetPoint("BOTTOMRIGHT", -10, 40)
        link:SetHeight(22)
        link:SetAutoFocus(false)
        link:SetScript("OnEditFocusGained", function(box) box:HighlightText() end)
        link:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
        frame.link = link
        local route = QR.CreateModernButton(host, 150, 24)
        route:SetPoint("BOTTOMLEFT", 6, 2)
        route:SetText(L["ACQUISITION_VENDOR_ROUTE"])
        route:SetScript("OnClick", function()
            if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            local location = TeleportPanel:GetAcquisitionLocation(frame.entry)
            if location and QR.POIRouting then QR.POIRouting:RouteToMapPosition(location.mapID, location.x, location.y) end
        end)
        frame.routeButton = route
        local noVendor = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        noVendor:SetTextColor(0.14, 0.08, 0.03, 1)
        noVendor:SetPoint("BOTTOMLEFT", 6, 8)
        noVendor:SetWidth(226)
        noVendor:SetJustifyH("LEFT")
        noVendor:SetWordWrap(true)
        noVendor:SetText(L["ACQUISITION_VENDOR_UNKNOWN"])
        frame.noVendor = noVendor
        local attButton = QR.CreateModernButton(host, 150, 24)
        attButton:SetPoint("BOTTOMRIGHT", -6, 2)
        attButton:SetText(L["ACQUISITION_OPEN_ATT"])
        attButton:SetScript("OnClick", function()
            if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            if not TeleportPanel:OpenInATT(frame.entry) then QR:Print(L["ACQUISITION_ATT_UNAVAILABLE"]) end
        end)
        frame.attButton = attButton
    end
    local frame = self.acquisitionFrame
    frame.entry = entry
    local unavailable = self:IsAcquisitionUnavailable(entry)
    local titleStr = L[unavailable and "ACQUISITION_UNOBTAINABLE" or "ACQUISITION_HELP"]
    if frame.SetTitle then pcall(frame.SetTitle, frame, titleStr)
    elseif frame.titleText then frame.titleText:SetText(titleStr) end
    frame.itemName:SetTextColor(0.14, 0.07, 0.02, 1)
    frame.itemName:SetText(PARCHMENT_INK .. (GetLocalizedTeleportName(entry) or entry.data.name or tostring(entry.id)) .. "|r")
    local location, sourcePath = self:GetAcquisitionLocation(entry)
    local details = self:GetAcquisitionInfo(entry.id, entry, true) or L["HINT_CHECK_WOWHEAD"]
    if location and (details == L["HINT_CHECK_TOY_VENDORS"] or details == L["HINT_CHECK_WOWHEAD"]) then details = "" end
    local function append(text)
        details = details ~= "" and (details .. "\n\n" .. text) or text
    end
    local attInfo = self:GetATTAcquisitionInfo(entry, sourcePath)
    if attInfo then append(QR.EscapeUI and QR.EscapeUI(attInfo) or attInfo) end
    if location and location.purchaseRequirements and next(location.purchaseRequirements)
        and location.purchaseAvailable ~= true then
        append(L["ATT_SEARCH_PURCHASE_TT"])
    end
    if location and (location.kind ~= "vendor" or location.source == "ATT") then
        local map = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(location.mapID)
        append(L["ACQUISITION_SOURCE"] .. ": " .. (location.name or L["UNKNOWN"])
            .. string_format("\n%s (%.1f, %.1f)", map and map.name or tostring(location.mapID), location.x * 100, location.y * 100))
    end
    frame.details:SetText(PARCHMENT_INK .. details .. "|r")
    frame.detailContent:SetHeight(math_max(140, frame.details:GetStringHeight() or 140))
    if frame.detailScroll.SetVerticalScroll then frame.detailScroll:SetVerticalScroll(0) end
    frame.link:SetText(url)
    local hasVendor = location ~= nil
    frame.routeButton:SetShown(hasVendor)
    frame.routeButton:SetText(L[location and location.kind == "vendor" and "ACQUISITION_VENDOR_ROUTE" or "ACQUISITION_SOURCE_ROUTE"])
    frame.noVendor:SetText(PARCHMENT_INK .. L[unavailable and "ACQUISITION_UNOBTAINABLE" or "ACQUISITION_VENDOR_UNKNOWN"] .. "|r")
    frame.noVendor:SetShown(not hasVendor)
    local att = _G.AllTheThings or _G.ATTC
    frame.attButton:SetShown(type(att) == "table" and type(att.CreatePopoutForSearch) == "function")
    QR.FitWindowScale(frame, QR.db and QR.db.windowScale or 1)
    if frame.SetFrameStrata then frame:SetFrameStrata("DIALOG") end
    frame:Show()
    if frame.Raise then frame:Raise() end
    return true
end

-------------------------------------------------------------------------------
-- Grid Icon Configuration (grouped mode) — must be after GetIconTexture
-------------------------------------------------------------------------------

--- Configure a single grid icon for a teleport entry
-- @param iconFrame Frame The icon frame to configure
-- @param entry table The teleport entry
function TeleportPanel:ConfigureGridIcon(iconFrame, entry)
    local iconTexture = GetIconTexture(entry)
    local isOwned = entry.status == STATUS.READY or entry.status == STATUS.ON_CD or entry.status == STATUS.OWNED

    -- Store data for tooltip
    iconFrame.teleportID = entry.id
    iconFrame.isSpell = entry.isSpell
    iconFrame.data = entry.data
    iconFrame.entry = entry
    iconFrame:SetScript("OnMouseUp",nil)
    if iconFrame.helpBadge then iconFrame.helpBadge:Hide() end
    if iconFrame.unavailableBadge then iconFrame.unavailableBadge:Hide() end
    local isFav = IsFavorite(entry.id)
    if iconFrame.favStar then iconFrame.favStar:SetShown(isFav) end

    if isOwned and QR.SecureButtons and not InCombatLockdown() then
        local iconBtn = QR.SecureButtons:GetButton()
        if iconBtn then
            local sourceType = entry.isSpell and "spell" or (entry.data.type == QR.TeleportTypes.TOY and "toy" or "item")
            local configured = QR.SecureButtons:ConfigureButton(iconBtn, entry.id, sourceType, entry.data)
            if configured then
                iconBtn:SetSize(GRID_ICON_SIZE, GRID_ICON_SIZE)
                QR.SecureButtons:AttachOverlay(iconBtn, iconFrame, self.frame and self.frame.scrollFrame, 0, true)
                iconBtn.qrOnRightClick = function()
                    TeleportPanel:ToggleFavorite(entry.id)
                end
                iconBtn.qrAfterUse = function()
                    if not (QR.db and QR.db.atlasPinned) and not InCombatLockdown() then
                        TeleportPanel:Hide("atlas-cast")
                    end
                end

                if iconBtn.iconTexture then iconBtn.iconTexture:Hide() end
                if iconBtn.border then iconBtn.border:Hide() end
                if iconBtn.ClearNormalTexture then iconBtn:ClearNormalTexture() end
                local nt = iconBtn.GetNormalTexture and iconBtn:GetNormalTexture()
                if nt then
                    if nt.SetTexture then nt:SetTexture(nil) end
                    if nt.Hide then nt:Hide() end
                end
                if iconBtn.ClearPushedTexture then iconBtn:ClearPushedTexture() end
                local pt = iconBtn.GetPushedTexture and iconBtn:GetPushedTexture()
                if pt then
                    if pt.SetTexture then pt:SetTexture(nil) end
                    if pt.Hide then pt:Hide() end
                end
                iconBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
                iconBtn:SetAlpha(1)

                iconFrame.iconTexture:SetTexture(iconTexture)
                QR.CropIcon(iconFrame.iconTexture)
                iconFrame.iconTexture:SetDesaturated(false)
                iconFrame.iconTexture:SetAlpha(entry.status == STATUS.ON_CD and 0.5 or 1.0)
                iconFrame.iconTexture:Show()
                if iconFrame.border then
                    if entry.status == STATUS.READY or entry.status == STATUS.OWNED then
                        iconFrame.border:SetColorTexture(0, 0.6, 0, 0.7)
                    else
                        iconFrame.border:SetColorTexture(0.4, 0.4, 0.4, 0.8)
                    end
                    iconFrame.border:Show()
                end

                -- Tooltip on the secure button
                iconBtn:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    if self.sourceType == "spell" then
                        GameTooltip:SetSpellByID(self.teleportID)
                    else
                        GameTooltip:SetItemByID(self.teleportID)
                        -- Suppress comparison tooltips for equipped items
                        if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
                        if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
                    end
                    if InCombatLockdown() then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine("|cFFFF0000" .. L["CANNOT_USE_IN_COMBAT"] .. "|r")
                    end
                    if QR.AddEquippableTooltipHint then
                        QR.AddEquippableTooltipHint(GameTooltip, self.teleportID)
                    end
                    AddDestinationHint(entry)
                    GameTooltip:AddLine(L["ATLAS_RIGHT_CLICK_FAV_TT"] or "Right-click: Toggle favorite", 0.55, 0.80, 0.95, true)
                    GameTooltip:Show()
                end)
                iconBtn:SetScript("OnLeave", function()
                    GameTooltip_Hide()
                end)

                iconBtn:Show()
                iconFrame.useButton = iconBtn
                return
            else
                QR.SecureButtons:ReleaseButton(iconBtn)
            end
        end
    end

    -- Fallback: static icon (non-owned or no button available)
    iconFrame.iconTexture:SetTexture(iconTexture)
    QR.CropIcon(iconFrame.iconTexture)
    iconFrame.iconTexture:Show()

    if entry.status == STATUS.MISSING then
        iconFrame.iconTexture:SetDesaturated(true)
        iconFrame.iconTexture:SetAlpha(0.7)
    elseif entry.status == STATUS.NA or entry.status == STATUS.UNAVAILABLE then
        iconFrame.iconTexture:SetDesaturated(true)
        iconFrame.iconTexture:SetAlpha(0.5)
    elseif entry.status == STATUS.ON_CD then
        iconFrame.iconTexture:SetDesaturated(false)
        iconFrame.iconTexture:SetAlpha(0.6)
    else
        iconFrame.iconTexture:SetDesaturated(false)
        iconFrame.iconTexture:SetAlpha(1.0)
    end

    -- Border by status: subtle green for owned, dark for cooldown, hidden for unowned
    if iconFrame.border then
        if entry.status == STATUS.READY or entry.status == STATUS.OWNED then
            iconFrame.border:SetColorTexture(0, 0.6, 0, 0.6)
            iconFrame.border:Show()
        elseif entry.status == STATUS.ON_CD then
            iconFrame.border:SetColorTexture(0.3, 0.3, 0.3, 0.6)
            iconFrame.border:Show()
        else
            iconFrame.border:Hide()
        end
    end

    -- Cooldown text overlay
    if entry.status == STATUS.ON_CD and entry.cooldownRemaining and QR.CooldownTracker then
        iconFrame.cooldownText:SetText(QR.CooldownTracker:FormatTime(entry.cooldownRemaining))
    else
        iconFrame.cooldownText:SetText("")
    end

    -- Tooltip on the static icon frame
    iconFrame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.isSpell then
            GameTooltip:SetSpellByID(self.teleportID)
        else
            GameTooltip:SetItemByID(self.teleportID)
            -- Suppress comparison tooltips for equipped items
            if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
            if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
        end
        if self.entry and not self.isSpell then
            local locInfo = TeleportPanel:GetItemLocationInfo(self.teleportID, self.entry)
            if locInfo then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(locInfo, 0.7, 0.7, 1.0, true)
            end
        end
        if self.entry and self.entry.status == STATUS.MISSING then
            local acqInfo = TeleportPanel:GetAcquisitionInfo(self.teleportID, self.entry)
            if acqInfo then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(C.YELLOW .. L["HOW_TO_OBTAIN"] .. C.R, 1, 1, 0)
                GameTooltip:AddLine(acqInfo, 0.8, 0.8, 0.8, true)
            end
            GameTooltip:AddLine(L["ACQUISITION_CLICK_HINT"],1,1,1,true)
        end
        AddDestinationHint(self.entry)
        GameTooltip:Show()
    end)
    iconFrame:SetScript("OnLeave", function()
        GameTooltip_Hide()
    end)
    if entry.status == STATUS.MISSING then
        if not iconFrame.helpBadge then
            local badge = iconFrame:CreateFontString(nil,"OVERLAY","GameFontNormal")
            badge:SetPoint("BOTTOMRIGHT",-1,1)
            badge:SetText("?")
            iconFrame.helpBadge = badge
        end
        local unavailable = self:IsAcquisitionUnavailable(entry)
        if unavailable and not iconFrame.unavailableBadge then
            local badge = iconFrame:CreateTexture(nil, "OVERLAY")
            badge:SetSize(14, 14)
            badge:SetPoint("BOTTOMRIGHT", -1, 1)
            if QR.Chrome and QR.Chrome.ApplyVerifiedAtlas then
                QR.Chrome:ApplyVerifiedAtlas(badge, "common-icon-redx", "Interface\\RaidFrame\\ReadyCheck-NotReady", false)
            elseif badge.SetTexture then
                badge:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
            end
            iconFrame.unavailableBadge = badge
        end
        if iconFrame.unavailableBadge then iconFrame.unavailableBadge:SetShown(unavailable) end
        iconFrame.helpBadge:SetText("?")
        iconFrame.helpBadge:SetShown(not unavailable)
        iconFrame:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                TeleportPanel:OpenAcquisitionDetails(iconFrame.entry)
            elseif button == "RightButton" then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                TeleportPanel:ShowAcquisitionHelp(iconFrame.entry)
            end
        end)
    else
        iconFrame:SetScript("OnMouseUp", function(_, button)
            if button == "RightButton" then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                TeleportPanel:ToggleFavorite(entry.id)
            end
        end)
    end
end

-------------------------------------------------------------------------------
-- Group cards
--
-- The grouped view draws one card per destination instead of a full-width
-- header followed by a grid. Name and continent sit one above the other rather
-- than side by side, because at a card's width they collide; the status is a
-- dot rather than a dot and a word, for the same reason.
-------------------------------------------------------------------------------

--- Texture coordinates that make a square icon cover a banner the way the
-- design specifies ("beschnitten statt gestaucht", xMidYMid slice): the icon
-- is scaled to the banner's width and the middle band shown, never squashed.
-- A banner taller than the scaled icon shows the whole icon.
-- @param cardWidth number
-- @param bannerHeight number
-- @param iconSize number Source icon edge in pixels (WoW: 64)
-- @return number, number, number, number left, right, top, bottom
function TeleportPanel.BannerTexCoords(cardWidth, bannerHeight, iconSize)
    iconSize = iconSize or CARD_ICON_SOURCE_SIZE
    if not cardWidth or not bannerHeight or cardWidth <= 0 or bannerHeight <= 0 then
        return 0, 1, 0, 1
    end
    local visible = bannerHeight / cardWidth   -- the icon is scaled to cardWidth square
    if visible >= 1 then
        return 0, 1, 0, 1
    end
    local band = (1 - visible) / 2
    return 0, 1, band, 1 - band
end

-- Destinations without a map of their own still have a place that stands for
-- them: the garrison and the housing plot have a map per faction, a random
-- location somewhere on a continent has that continent, a random delve has
-- Khaz Algar, where the delves are. uiMapIDs verified against the client's
-- UiMap table (12.1.0). Keyed by the English destination from the data.
local function byFaction(alliance, horde)
    return function(faction) return faction == "Horde" and horde or alliance end
end
local PICTURE_MAPS = {
    ["Garrison"]                     = byFaction(582, 590),   -- Lunarfall / Frostwall
    ["Garrison Shipyard"]            = byFaction(582, 590),
    ["Homestead"]                    = byFaction(2352, 2351), -- Founder's Point / Razorwind Shores
    ["Random location worldwide"]    = 947,                   -- Azeroth
    ["Random natural location"]      = 947,
    ["Random Northrend Location"]    = 113,
    ["Random Pandaria Location"]     = 424,
    ["Random Draenor Location"]      = 572,
    ["Random Argus Location"]        = 905,
    ["Random Kul Tiras Location"]    = 876,
    ["Random Zandalar Location"]     = 875,
    ["Random Shadowlands Location"]  = 1550,
    ["Random Dragon Isles Location"] = 1978,
    ["Random Khaz Algar Location"]   = 2274,
    ["Random Delve"]                 = 2274,
    ["Random Broken Isles Ley Line"] = 619,
    ["Illidari Camp"]                = 619,
    -- "Bound Location", "Camp Location" and "Random location" have no map
    -- the client could name; they keep the icon.
}

--- The map whose art pictures a group: its own map, or the stand-in for a
-- destination without one.
-- @param group table { mapID, destination }
-- @return number|nil uiMapID
function TeleportPanel.PictureMapFor(group)
    if not group then return nil end
    if group.mapID then return group.mapID end
    local pick = group.destination and PICTURE_MAPS[group.destination]
    if type(pick) == "function" then
        local faction = QR.PlayerInfo and QR.PlayerInfo.GetFaction and QR.PlayerInfo:GetFaction()
        return pick(faction)
    end
    return pick
end

--- The two map tiles that picture a destination: the middle two of the
-- middle row of the zone map's base art layer, side by side. A zone map is
-- tiled (256px squares, row-major), so its centre is where the zone is.
-- @param mapID number|nil uiMapID of the destination
-- @return number|nil, number|nil, number|nil left fileDataID, right fileDataID, tile edge
function TeleportPanel.ZoneBannerTiles(mapID)
    if not mapID or not (C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then
        return nil
    end
    local cached = bannerTilesCache[mapID]
    if cached ~= nil then
        if cached == false then return nil end
        return cached[1], cached[2], cached[3]
    end
    local layers = C_Map.GetMapArtLayers(mapID)
    local layer = layers and layers[1]
    if not layer or not layer.tileWidth or layer.tileWidth <= 0 or not layer.tileHeight or layer.tileHeight <= 0 then
        return nil
    end
    local tiles = C_Map.GetMapArtLayerTextures(mapID, 1)
    if not tiles or #tiles == 0 then
        return nil
    end
    local cols = math.ceil((layer.layerWidth or 0) / layer.tileWidth)
    local rows = math.ceil((layer.layerHeight or 0) / layer.tileHeight)
    if cols < 2 or rows < 1 then
        return nil
    end
    local midRow = math_floor((rows - 1) / 2)
    local leftCol = math_floor(cols / 2) - 1
    local first = midRow * cols + leftCol + 1
    local left, right = tiles[first], tiles[first + 1]
    if not left or not right then
        return nil
    end
    bannerTilesCache[mapID] = { left, right, layer.tileWidth }
    return left, right, layer.tileWidth
end

--- How many cards fit across the panel.
-- @param panelWidth number The panel's current width
-- @return number At least one
function TeleportPanel:CardsPerRow(panelWidth)
    local avail = (panelWidth or 0) - CARD_PADDING * 2
    local perRow = math_floor((avail + CARD_GAP) / (CARD_MIN_WIDTH + CARD_GAP))
    if perRow < 1 then perRow = 1 end
    return perRow
end

--- How wide each card is once they share the row.
-- Cards stretch to fill rather than leaving a ragged right edge, so the width
-- is a result of the column count, not the other way round.
-- @param panelWidth number The panel's current width
-- @return number, number The card width and the number per row
function TeleportPanel:CardWidth(panelWidth)
    local perRow = self:CardsPerRow(panelWidth)
    local avail = (panelWidth or 0) - CARD_PADDING * 2
    local width = (avail - (perRow - 1) * CARD_GAP) / perRow
    if width < 1 then width = 1 end
    return width, perRow
end

--- How many teleport icons fit along the foot of a card.
-- The status dot sits at the right-hand end and is not negotiable, so it comes
-- off the top before the icons are counted.
-- @param cardWidth number
-- @return number At least one
function TeleportPanel:IconsPerCard(cardWidth)
    local avail = (cardWidth or 0) - CARD_PADDING * 2 - CARD_DOT_SIZE - CARD_GAP
    local n = math_floor((avail + GRID_ICON_GAP) / (GRID_ICON_SIZE + GRID_ICON_GAP))
    if n < 1 then n = 1 end
    return n
end

--- Take a card frame from the pool, building one if the pool is empty.
--- The picture stays in the background: a little darker and less saturated,
-- so the name on it and the icons under it are what the eye lands on.
local function DampenPicture(tex)
    tex:SetVertexColor(0.72, 0.74, 0.80, 1)
    if tex.SetDesaturation then tex:SetDesaturation(0.35) end
end

function TeleportPanel:GetCardFrame()
    local card = table.remove(self.cardPool)
    if not card then
        local tmpl = BackdropTemplateMixin and "BackdropTemplate" or nil
        card = CreateFrame("Frame", nil, nil, tmpl)
        card:SetHeight(CARD_HEIGHT)
        if card.SetBackdrop then
            card:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8x8",
                edgeFile = "Interface\\Buttons\\WHITE8x8",
                edgeSize = 1,
            })
            card:SetBackdropColor(0.082, 0.086, 0.110, 1)        -- #15161c
            card:SetBackdropBorderColor(0.239, 0.227, 0.200, 1)  -- #3d3a33
        else
            local cardBg = card:CreateTexture(nil, "BACKGROUND")
            cardBg:SetAllPoints()
            cardBg:SetColorTexture(0.082, 0.086, 0.110, 1)
        end

        -- The picture: the group's icon scaled to the card's width and cut to
        -- the banner's height (ConfigureCard sets the band).
        local banner = card:CreateTexture(nil, "ARTWORK")
        banner:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
        banner:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)
        banner:SetHeight(CARD_BANNER_HEIGHT)
        DampenPicture(banner)
        card.banner = banner

        -- The destination's map, two tiles side by side (ConfigureCard fills
        -- them and hides the icon banner when the map has art).
        local tileLeft = card:CreateTexture(nil, "ARTWORK")
        tileLeft:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
        tileLeft:SetPoint("BOTTOMRIGHT", card, "TOP", 0, -(1 + CARD_BANNER_HEIGHT))
        local tileRight = card:CreateTexture(nil, "ARTWORK")
        tileRight:SetPoint("TOPLEFT", card, "TOP", 0, -1)
        tileRight:SetPoint("BOTTOMRIGHT", card, "TOPRIGHT", -1, -(1 + CARD_BANNER_HEIGHT))
        DampenPicture(tileLeft)
        DampenPicture(tileRight)
        card.tiles = { tileLeft, tileRight }

        -- Darkens towards the bottom so the name stays readable on any picture.
        local scrim = card:CreateTexture(nil, "ARTWORK", nil, 1)
        scrim:SetAllPoints(banner)
        if scrim.SetGradient and _G.CreateColor then
            scrim:SetColorTexture(1, 1, 1, 1)
            local okGrad = pcall(scrim.SetGradient, scrim, "VERTICAL",
                _G.CreateColor(0.03, 0.035, 0.055, 0.92), _G.CreateColor(0.03, 0.035, 0.055, 0.06))
            if not okGrad then
                scrim:SetColorTexture(0.03, 0.035, 0.055, 0.50)
            end
        else
            scrim:SetColorTexture(0.03, 0.035, 0.055, 0.50)
        end
        card.scrim = scrim

        -- Name over continent, both at the banner's bottom-left, stacked: at a
        -- card's width they collide side by side.
        local contText = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        contText:SetPoint("BOTTOMLEFT", banner, "BOTTOMLEFT", CARD_PADDING, 5)
        contText:SetPoint("RIGHT", banner, "RIGHT", -CARD_PADDING, 0)
        contText:SetJustifyH("LEFT")
        contText:SetWordWrap(false)
        contText:SetShadowOffset(0, -1)
        contText:SetShadowColor(0, 0, 0, 0.95)
        card.contText = contText

        local nameText = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nameText:SetFont(STANDARD_TEXT_FONT, 14, "")
        nameText:SetPoint("BOTTOMLEFT", contText, "TOPLEFT", 0, 1)
        nameText:SetPoint("RIGHT", banner, "RIGHT", -CARD_PADDING, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetWordWrap(false)
        nameText:SetShadowOffset(0, -1)
        nameText:SetShadowColor(0, 0, 0, 0.95)
        card.nameText = nameText

        -- Round status dot, right end of the foot, on the icons' centre line.
        local dot = card:CreateTexture(nil, "OVERLAY")
        dot:SetSize(CARD_DOT_SIZE, CARD_DOT_SIZE)
        dot:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -CARD_PADDING, (CARD_FOOT_HEIGHT - CARD_DOT_SIZE) / 2)
        card.dot = dot

        card.iconFrames = {}
    end
    return card
end

--- Give a card back, and its icon frames with it.
function TeleportPanel:ReleaseCardFrame(card)
    if not card then return end
    -- Icons are already reparented to recycleContainer and returned to iconPool by ClearIcons.
    if card.iconFrames then wipe(card.iconFrames) end
    card:Hide()
    card:SetParent(recycleContainer)
    card:ClearAllPoints()
    table_insert(self.cardPool, card)
end

--- Return every card on screen to the pool.
function TeleportPanel:ClearCards()
    for _, card in ipairs(self.cards or {}) do
        self:ReleaseCardFrame(card)
    end
    self.cards = {}
end

--- The status dot for a group, taken from its best entry: a round indicator
-- texture, green when ready, yellow on cooldown, grey otherwise.
local function GroupStatusDot(group)
    local best = group.teleports and group.teleports[1]
    local key = best and best.status and best.status.key
    if key == "STATUS_READY" then return "Interface\\COMMON\\Indicator-Green" end
    if key == "STATUS_ON_CD" then return "Interface\\COMMON\\Indicator-Yellow" end
    return "Interface\\COMMON\\Indicator-Gray"
end

--- Fill one card for one group.
-- @param card Frame
-- @param group table
-- @param cardWidth number
function TeleportPanel:ConfigureCard(card, group, cardWidth)
    card:SetWidth(cardWidth)

    -- The picture is the destination: the middle of its zone map, or of the
    -- map that stands for it (PictureMapFor). Only a destination with neither
    -- falls back to the icon of the group's first-sorted teleport.
    local left, right, tileSize = TeleportPanel.ZoneBannerTiles(TeleportPanel.PictureMapFor(group))
    if left then
        local half = (cardWidth - 2) / 2
        card.tiles[1]:SetTexture(left)
        card.tiles[2]:SetTexture(right)
        for _, tile in ipairs(card.tiles) do
            tile:SetTexCoord(TeleportPanel.BannerTexCoords(half, CARD_BANNER_HEIGHT, tileSize))
            tile:Show()
        end
        card.banner:SetAlpha(1)
        if card.banner.SetVertexColor then card.banner:SetVertexColor(1, 1, 1) end
        card.banner:Hide()
    else
        local best = group.teleports and group.teleports[1]
        card.banner:SetTexture(best and GetIconTexture(best)
            or "Interface\\Icons\\INV_Misc_QuestionMark")
        card.banner:SetTexCoord(TeleportPanel.BannerTexCoords(cardWidth, CARD_BANNER_HEIGHT, CARD_ICON_SOURCE_SIZE))
        card.banner:SetAlpha(0.28)
        if card.banner.SetVertexColor then card.banner:SetVertexColor(0.60, 0.55, 0.45) end
        card.banner:Show()
        for _, tile in ipairs(card.tiles) do tile:Hide() end
    end

    card.nameText:SetText(C.GOLD .. tostring(group.name or "?") .. C.R)

    local continentKey = group.mapID and QR.GetContinentForZone
        and QR.GetContinentForZone(group.mapID)
    local continentName = continentKey and QR.GetLocalizedContinentName
        and QR.GetLocalizedContinentName(continentKey)
    card.contText:SetText(C.GRAY .. (continentName or "") .. C.R)

    card.dot:SetTexture(GroupStatusDot(group))

    local maxIcons = self:IconsPerCard(cardWidth)
    local shown = 0
    for i, entry in ipairs(group.teleports or {}) do
        if i > maxIcons then break end
        local iconFrame = self:GetIconFrame()
        iconFrame:SetParent(card)
        iconFrame:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT",
            CARD_PADDING + (i - 1) * (GRID_ICON_SIZE + GRID_ICON_GAP), CARD_PADDING)
        iconFrame:Show()
        self:ConfigureGridIcon(iconFrame, entry)
        -- Two lists, one owner. The card holds references so it can hide them
        -- with itself; releasing them back to the pool is the panel's job,
        -- through ClearIcons. Doing it in both places put the same frame into
        -- iconPool twice -- measured: three icons built, six pool entries,
        -- three duplicates, and the next GetIconFrame handing one frame to two
        -- callers.
        table_insert(card.iconFrames, iconFrame)
        table_insert(self.iconFrames, iconFrame)
        shown = i
    end

    -- Anything that did not fit is stated rather than silently dropped.
    local hidden = #(group.teleports or {}) - shown
    if hidden > 0 then
        card.contText:SetText(C.GRAY .. (continentName or "")
            .. (continentName and "  " or "") .. "+" .. hidden .. C.R)
    end
end

--- Lay the group cards out in as many columns as the panel allows.
-- @param groups table Array of groups
-- @param yOffset number
-- @return number The offset below the last row of cards
function TeleportPanel:CreateGroupCards(groups, yOffset)
    local scrollChild = self.frame.scrollChild
    local viewport = self.frame.scrollFrame
    local availableWidth = viewport and viewport:GetWidth() or 0
    if availableWidth <= 0 then
        -- Before native anchor layout has resolved, reserve the same gutters
        -- as CreateContent's ScrollFrame instead of using the full panel.
        local frameW = self.frame.GetWidth and self.frame:GetWidth() or 0
        if frameW <= 0 and self.atlasFrame and self.atlasFrame.GetWidth then
            frameW = self.atlasFrame:GetWidth() - 16
        end
        if frameW <= 0 then frameW = ATLAS_WIDTH - 16 end
        availableWidth = frameW - PADDING * 2 - 12
    end
    local cardWidth, perRow = self:CardWidth(availableWidth)

    for i, group in ipairs(groups) do
        local col = (i - 1) % perRow
        local row = math_floor((i - 1) / perRow)

        local card = self:GetCardFrame()
        card:SetParent(scrollChild)
        card:SetPoint("TOPLEFT", scrollChild, "TOPLEFT",
            CARD_PADDING + col * (cardWidth + CARD_GAP),
            -(yOffset + row * (CARD_HEIGHT + CARD_GAP)))
        card:Show()

        self:ConfigureCard(card, group, cardWidth)
        table_insert(self.cards, card)
    end

    local rows = math.ceil(#groups / perRow)
    if rows < 1 then rows = 0 end
    return yOffset + rows * (CARD_HEIGHT + CARD_GAP)
end


-------------------------------------------------------------------------------
-- List Management
-------------------------------------------------------------------------------

--- Release a row frame back to the pool
-- @param row Frame The row frame to release
function TeleportPanel:ReleaseRowFrame(row)
    if not row then return end

    -- Release secure button back to pool
    if row.useButton and QR.SecureButtons then
        QR.SecureButtons:ReleaseButton(row.useButton)
        row.useButton = nil
    end

    row:Hide()
    row:SetParent(recycleContainer)
    row:ClearAllPoints()
    row:SetScript("OnEnter", nil)
    row:SetScript("OnLeave", nil)
    row:SetScript("OnMouseUp", nil)

    -- Hide all child elements to prevent ghost text
    if row.icon then
        row.icon:Hide()
        row.icon:SetDesaturated(false)
        row.icon:SetAlpha(1.0)
    end
    if row.nameText then row.nameText:Hide() end
    if row.destText then row.destText:Hide() end
    if row.statusText then row.statusText:Hide() end
    if row.highlight then row.highlight:Hide() end
    if row.helpButton then row.helpButton:Hide() end

    -- Clear stored data
    row.teleportID = nil
    row.isSpell = nil
    row.data = nil
    row.entry = nil

    table_insert(self.rowPool, row)
end

--- Get a row frame from the pool or create a new one
-- @return Frame A row frame
function TeleportPanel:GetRowFrame()
    local row = table.remove(self.rowPool)
    if not row then
        row = CreateFrame("Frame", nil, nil)
        local panelWidth = self.frame and self.frame:GetWidth() or 0
        if panelWidth < PANEL_MIN_WIDTH then panelWidth = PANEL_MIN_WIDTH end
        row:SetSize(panelWidth - 50, ROW_HEIGHT)
    end
    return row
end

--- Acquire or recycle a continent panel frame for Journal view.
function TeleportPanel:GetJournalPanel()
    local banner = table.remove(self.journalPanelPool)
    if not banner then
        local tmpl = BackdropTemplateMixin and "BackdropTemplate" or nil
        banner = CreateFrame("Frame", nil, nil, tmpl)
        if banner.SetBackdrop then
            banner:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            banner:SetBackdropColor(0.10, 0.08, 0.06, 0.85)
            banner:SetBackdropBorderColor(0.55, 0.43, 0.22, 0.85)
        else
            local bg = banner:CreateTexture(nil, "BACKGROUND", nil, -1)
            bg:SetAllPoints()
            bg:SetColorTexture(0.10, 0.08, 0.06, 0.85)
        end

        local tileLeft = banner:CreateTexture(nil, "BACKGROUND")
        tileLeft:SetPoint("TOPLEFT", banner, "TOPLEFT", 1, -1)
        tileLeft:SetPoint("BOTTOMRIGHT", banner, "BOTTOM", 0, 1)
        tileLeft:SetAlpha(0.32)
        banner.tileLeft = tileLeft

        local tileRight = banner:CreateTexture(nil, "BACKGROUND")
        tileRight:SetPoint("TOPLEFT", banner, "TOP", 0, -1)
        tileRight:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", -1, 1)
        tileRight:SetAlpha(0.32)
        banner.tileRight = tileRight

        local scrim = banner:CreateTexture(nil, "ARTWORK")
        scrim:SetPoint("TOPLEFT", banner, "TOPLEFT", 1, -1)
        scrim:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", -1, 1)
        if scrim.SetGradient and _G.CreateColor then
            local ok = pcall(function()
                scrim:SetColorTexture(1, 1, 1, 1)
                scrim:SetGradient("HORIZONTAL", _G.CreateColor(0.08, 0.07, 0.06, 0.05), _G.CreateColor(0.08, 0.07, 0.06, 0.55))
            end)
            if not ok then
                scrim:SetColorTexture(0.08, 0.07, 0.06, 0.25)
            end
        else
            scrim:SetColorTexture(0.08, 0.07, 0.06, 0.25)
        end
        banner.scrim = scrim
    end
    return banner
end

--- Return all active Journal continent panels back to pool.
function TeleportPanel:ClearJournalPanels()
    for _, panel in ipairs(self.journalPanels or {}) do
        panel:Hide()
        panel:SetParent(recycleContainer)
        panel:ClearAllPoints()
        table_insert(self.journalPanelPool, panel)
    end
    wipe(self.journalPanels)
end

--- Clear all teleport rows and headers (releases frames to pool)
function TeleportPanel:ClearRows()
    for _, row in ipairs(self.teleportRows) do
        self:ReleaseRowFrame(row)
    end
    wipe(self.teleportRows)
    self:ClearIcons()
    self:ClearHeaders()
    self:ClearCards()
    self:ClearJournalPanels()
end


--- Refresh the teleport list
local function ContinentOf(mapID)
    local guard = 0
    local current = mapID
    while current and current ~= 0 and guard < 12 do
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(current)
        if not info then break end
        if info.mapType == 2 then
            return current, info.name
        end
        if not info.parentMapID or info.parentMapID == 0 or info.parentMapID == current then
            break
        end
        current = info.parentMapID
        guard = guard + 1
    end
    return nil, nil
end

local function CreateJournalContinentView(self, entries, yOffset)
    local scrollChild = self.frame.scrollChild
    local viewport = self.frame.scrollFrame
    local viewportW = viewport and viewport.GetWidth and viewport:GetWidth() or 0
    local width = (viewportW > 200) and (math_floor(viewportW) - 4) or (scrollChild:GetWidth() or 600)
    if width < 200 then width = 600 end
    local groupsByCont, order = {}, {}
    local unmapped = {}
    for _, entry in ipairs(entries) do
        local mapID = entry.data and entry.data.mapID
        local contID, contName = ContinentOf(mapID)
        if contID then
            if not groupsByCont[contID] then
                groupsByCont[contID] = { mapID = contID, name = contName or ("Continent " .. contID), items = {} }
                table_insert(order, contID)
            end
            table_insert(groupsByCont[contID].items, entry)
        else
            table_insert(unmapped, entry)
        end
    end

    local iconStep = GRID_ICON_SIZE + 8
    local maxCols = math_max(1, math_floor((width - 16 + 8) / iconStep))
    for _, contID in ipairs(order) do
        local cont = groupsByCont[contID]
        local header = self:GetHeaderFrame()
        table_insert(self.headerRows, header)
        header:SetParent(scrollChild)
        header:ClearAllPoints()
        header:SetSize(width, 22)
        header:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -yOffset)
        if header.zoneText then header.zoneText:SetText(cont.name) end
        if header.countText then header.countText:SetText("(" .. #cont.items .. ")") end
        header:Show()
        yOffset = yOffset + 24

        -- Continent war-table strip using ZoneBannerTiles fallback if continent art is absent (e.g. Khaz Algar 2274)
        local banner = self:GetJournalPanel()
        table_insert(self.journalPanels, banner)
        banner:SetParent(scrollChild)
        banner:ClearAllPoints()
        banner:SetWidth(width)
        banner:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -yOffset)

        local rows = math_max(1, math_ceil(#cont.items / maxCols))
        local bannerHeight = math_max(70, rows * iconStep + 12)
        local artMap = cont.items[1] and cont.items[1].data and cont.items[1].data.mapID
        local tileLeft, tileRight, tileSize
        if self.ZoneBannerTiles then
            tileLeft, tileRight, tileSize = self.ZoneBannerTiles(contID)
            if not (tileLeft and tileRight) and artMap then
                tileLeft, tileRight, tileSize = self.ZoneBannerTiles(artMap)
            end
        end
        if tileLeft and tileRight then
            banner.tileLeft:SetTexture(tileLeft)
            banner.tileRight:SetTexture(tileRight)
            if self.BannerTexCoords and tileSize then
                local halfW = math_max(1, (width - 2) / 2)
                banner.tileLeft:SetTexCoord(self.BannerTexCoords(halfW, bannerHeight, tileSize))
                banner.tileRight:SetTexCoord(self.BannerTexCoords(halfW, bannerHeight, tileSize))
            end
            banner.tileLeft:Show()
            banner.tileRight:Show()
        else
            banner.tileLeft:Hide()
            banner.tileRight:Hide()
        end

        for i, entry in ipairs(cont.items) do
            local col = (i - 1) % maxCols
            local rowIdx = math_floor((i - 1) / maxCols)
            local rowFrame = self:GetIconFrame()
            rowFrame:SetParent(banner)
            rowFrame:ClearAllPoints()
            rowFrame:SetPoint("TOPLEFT", banner, "TOPLEFT", 8 + col * iconStep, -8 - rowIdx * iconStep)
            self:ConfigureGridIcon(rowFrame, entry)
            rowFrame:Show()
            table_insert(self.iconFrames, rowFrame)
        end
        banner:SetHeight(bannerHeight)
        banner:Show()
        yOffset = yOffset + bannerHeight + 8
    end

    for _, entry in ipairs(unmapped) do
        local row = self:CreateTeleportRow(entry, yOffset)
        table_insert(self.teleportRows, row)
        yOffset = yOffset + ROW_HEIGHT
    end

    return yOffset
end

function TeleportPanel:RefreshList()
    if not self.frame then
        return
    end
    UpdateAtlasPills(self.frame)

    if QR.CooldownTracker then QR.CooldownTracker:WatchActiveCooldowns(self) end

    local now = GetTime()
    if now - bagScanCacheTime >= BAG_CACHE_TTL then
        wipe(bagScanCache)
        bagScanCacheTime = now
    end
    self:ClearRows()

    local viewportW = self.frame.scrollFrame and self.frame.scrollFrame.GetWidth and self.frame.scrollFrame:GetWidth() or 0
    if viewportW > 200 and self.frame.scrollChild and self.frame.scrollChild.SetWidth then
        self.frame.scrollChild:SetWidth(math_floor(viewportW) - 4)
    end

    local allTeleports = self:CollectAllTeleports()
    local filtered = self:FilterTeleports(allTeleports)

    local availFilter = self.availabilityFilter or (QR.db and QR.db.atlasFilter) or "owned"
    local searchLower = self.searchQuery and self.searchQuery:lower():trim() or ""
    local finalFiltered = {}
    for _, entry in ipairs(filtered) do
        local passAvail = true
        if availFilter == "owned" then
            passAvail = (entry.status == STATUS.READY or entry.status == STATUS.ON_CD
                or entry.status == STATUS.OWNED or entry.status == STATUS.ZONE)
        elseif availFilter == "uncollected" then
            passAvail = (entry.status == STATUS.MISSING and not self:IsAcquisitionUnavailable(entry))
        elseif availFilter == "usable" then
            passAvail = (entry.status == STATUS.READY)
        elseif availFilter == "obtainable" then
            passAvail = (entry.status ~= STATUS.NA and not self:IsAcquisitionUnavailable(entry))
        end
        local passFav = (not self.favoritesOnly) or IsFavorite(entry.id)
        local passHero = (not self.heroPathOnly) or (entry.isHeroPath == true)
        local passSearch = true
        if searchLower ~= "" then
            local name = (GetLocalizedTeleportName(entry) or entry.data.name or ""):lower()
            local dest = (GetLocalizedDestination(entry) or entry.data.destination or ""):lower()
            passSearch = name:find(searchLower, 1, true) ~= nil or dest:find(searchLower, 1, true) ~= nil
        end
        if passAvail and passFav and passHero and passSearch then
            table_insert(finalFiltered, entry)
        end
    end
    filtered = finalFiltered

    local yOffset = 0
    local readyCount, ownedCount, totalCount = 0, 0, 0

    local view
    if self.atlasView == "journal" then
        view = "journal"
    elseif not self.groupByDestination then
        view = "table"
    else
        view = self.atlasView or "tiles"
    end
    local showColumnHeaders = (view == "table")
    if self.frame.nameHeader then self.frame.nameHeader:SetShown(showColumnHeaders) end
    if self.frame.statusHeader then self.frame.statusHeader:SetShown(showColumnHeaders) end
    if self.frame.headerSep then self.frame.headerSep:SetShown(showColumnHeaders) end

    if view == "tiles" then
        local groups = self:GroupTeleportsByDestination(filtered)
        yOffset = self:CreateGroupCards(groups, yOffset)
        self.sortedTeleports = filtered
    elseif view == "journal" then
        local sorted = self:SortTeleports(filtered)
        self.sortedTeleports = sorted
        yOffset = CreateJournalContinentView(self, sorted, yOffset)
    else
        local sorted = self:SortTeleports(filtered)
        self.sortedTeleports = sorted
        for _, entry in ipairs(sorted) do
            local row = self:CreateTeleportRow(entry, yOffset)
            table_insert(self.teleportRows, row)
            yOffset = yOffset + ROW_HEIGHT
        end
    end

    for _, entry in ipairs(filtered) do
        totalCount = totalCount + 1
        if entry.status == STATUS.READY or entry.status == STATUS.ON_CD or entry.status == STATUS.OWNED then
            ownedCount = ownedCount + 1
            if entry.status == STATUS.READY then
                readyCount = readyCount + 1
            end
        end
    end

    if self.frame.emptyState then
        self.frame.emptyState:Hide()
    elseif totalCount == 0 and self.frame.scrollFrame then
        local es = CreateFrame("Frame", nil, self.frame)
        es:SetPoint("TOPLEFT", self.frame.scrollFrame, "TOPLEFT", 16, -24)
        es:SetPoint("TOPRIGHT", self.frame.scrollFrame, "TOPRIGHT", -16, -24)
        es:SetHeight(120)
        local msg = es:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        msg:SetPoint("TOP", es, "TOP", 0, -12)
        msg:SetWidth(360)
        msg:SetJustifyH("CENTER")
        msg:SetWordWrap(true)
        msg:SetTextColor(0.82, 0.78, 0.68, 1)
        es.text = msg
        local clearBtn = QR.CreateModernButton(es, 130, 24)
        clearBtn:SetPoint("TOP", msg, "BOTTOM", 0, -12)
        clearBtn:SetText(L["ATLAS_CLEAR_FILTERS"] or "Clear Filters")
        clearBtn:SetScript("OnClick", function()
            TeleportPanel.searchQuery = ""
            TeleportPanel.favoritesOnly = false
            TeleportPanel.heroPathOnly = false
            if TeleportPanel.searchBox then TeleportPanel.searchBox:SetText("") end
            SyncAtlasFilterToLegacy("all")
            UpdateAtlasPills(TeleportPanel.frame)
            TeleportPanel:RefreshList()
        end)
        es.clearBtn = clearBtn
        self.frame.emptyState = es
    end
    if self.frame.emptyState then
        if totalCount == 0 then
            local reasonKey = "ATLAS_EMPTY_DEFAULT"
            if searchLower ~= "" then
                reasonKey = "ATLAS_EMPTY_SEARCH"
            elseif self.favoritesOnly then
                reasonKey = "ATLAS_EMPTY_FAVORITES"
            elseif self.heroPathOnly then
                reasonKey = "ATLAS_EMPTY_HERO"
            elseif availFilter == "uncollected" then
                reasonKey = "ATLAS_EMPTY_UNCOLLECTED"
            end
            self.frame.emptyState.text:SetText(L[reasonKey] or "No teleports match the current filter.")
            self.frame.emptyState:Show()
            if self.frame.scrollFrame then self.frame.scrollFrame:Hide() end
        else
            self.frame.emptyState:Hide()
            if self.frame.scrollFrame then self.frame.scrollFrame:Show() end
        end
    end

    self.frame.scrollChild:SetHeight(yOffset + PADDING)
    if QR.SecureButtons and QR.SecureButtons.SyncOverlaysNow then
        QR.SecureButtons:SyncOverlaysNow()
    end

    self.frame.statusSummary:SetText(string_format(
        L["SHOWING_TELEPORTS"],
        totalCount, ownedCount, readyCount
    ))
end

-------------------------------------------------------------------------------
-- Show/Hide/Toggle
-------------------------------------------------------------------------------

function TeleportPanel:Show(reason)
    if InCombatLockdown() then
        QR:Print((QR.L and QR.L["CANNOT_USE_IN_COMBAT"]) or "Cannot use during combat")
        return
    end
    local frame = self:CreateFrame()
    self.isShowing = true
    frame:Show()
    self:RefreshList()
end

function TeleportPanel:Hide(reason)
    self:ClearRows()
    self.isShowing = false
    if self.atlasFrame then self.atlasFrame:Hide() end
end

function TeleportPanel:Toggle(reason)
    if self.isShowing then
        self:Hide(reason or "teleport-panel-toggle")
    else
        self:Show(reason or "teleport-panel-toggle")
    end
end

-------------------------------------------------------------------------------
-- Initialization
-------------------------------------------------------------------------------

function TeleportPanel:Initialize()
    if self.initialized then
        return
    end
    self.initialized = true

    InitializeStatusText()
    InitializeFilters()

    if QR.CooldownTracker then
        QR.CooldownTracker:RegisterListener(self, function() self:RefreshList() end, function()
            return self.isShowing and self.frame
        end)
    end

    self:CreateFrame()

    if QR.SecureButtons then
        QR.SecureButtons:RegisterCombatEndCallback(function()
            if TeleportPanel.isShowing and TeleportPanel.frame then
                TeleportPanel:RefreshList()
            end
        end)
    end

    -- Refresh inventory changes while Atlas is open (auto-close handled by secure qrAfterUse)
    local refreshFrame = CreateFrame("Frame")
    local refreshDebounceTimer = nil
    pcall(refreshFrame.RegisterEvent, refreshFrame, "BAG_UPDATE_DELAYED")
    pcall(refreshFrame.RegisterEvent, refreshFrame, "TOYS_UPDATED")
    pcall(refreshFrame.RegisterEvent, refreshFrame, "SPELLS_CHANGED")
    refreshFrame:SetScript("OnEvent", function()
        if TeleportPanel.isShowing and not InCombatLockdown() then
            if refreshDebounceTimer then refreshDebounceTimer:Cancel() end
            refreshDebounceTimer = C_Timer.NewTimer(0.7, function()
                refreshDebounceTimer = nil
                if TeleportPanel.isShowing and not InCombatLockdown() then
                    TeleportPanel:RefreshList()
                end
            end)
        end
    end)

    QR:Debug("TeleportPanel initialized")
end

-------------------------------------------------------------------------------
-- Legacy MiniTeleportPanel Facade (merged into Teleport Atlas)
-------------------------------------------------------------------------------

QR.MiniTeleportPanel = {
    VIEW_TILES = "tiles",
    VIEW_TABLE = "table",
    VIEW_JOURNAL = "journal",
}
function QR.MiniTeleportPanel:Show() TeleportPanel:Show("mini-facade") end
function QR.MiniTeleportPanel:Hide() TeleportPanel:Hide("mini-facade") end
function QR.MiniTeleportPanel:Toggle() TeleportPanel:Toggle("mini-facade") end
function QR.MiniTeleportPanel:Refresh() TeleportPanel:RefreshList() end
function QR.MiniTeleportPanel:GetView() return TeleportPanel.atlasView end
function QR.MiniTeleportPanel:SetView(view) TeleportPanel:SetView(view) end
function QR.MiniTeleportPanel:Initialize() end

-------------------------------------------------------------------------------
-- Slash Command
-------------------------------------------------------------------------------

SLASH_QRTELEPORTS1 = "/qrteleports"
SlashCmdList["QRTELEPORTS"] = function(msg)
    TeleportPanel:Toggle("slash-qrteleports")
end
