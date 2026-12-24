-- UI.lua
-- User interface for displaying route information
local ADDON_NAME, QR = ...

-- Cache frequently-used globals for performance
local pairs, ipairs, type, tostring = pairs, ipairs, type, tostring
local math_max, math_min = math.max, math.min
local string_format = string.format
local table_insert, table_concat, table_sort = table.insert, table.concat, table.sort
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local GetTime = GetTime

-- Debug: confirm file loaded (guard for load order - Debug defined in QuickRoute.lua)
if QR.Debug then QR:Debug("UI.lua loading...") end

-------------------------------------------------------------------------------
-- UI Module
-------------------------------------------------------------------------------
QR.UI = {
    frame = nil,
    stepLabels = {},
    stepLabelPool = {},  -- Pool of reusable step label frames
    groupHeaders = {},   -- Continent headers on screen
    groupHeaderPool = {},
    combatDimmedSteps = {},  -- Step frames dimmed because combat blocks their teleport
    -- Cache tables for localized names (reduces repeated API calls)
    itemInfoCache = {},
    spellInfoCache = {},
    -- LRU tracking for caches
    itemInfoAccessOrder = {},
    spellInfoAccessOrder = {},
    -- Throttle tracking
    lastRefreshClickTime = 0,
    lastRestoreClickTime = 0,
    -- State tracking
    isCalculating = false,
    _pendingPOIRoute = nil,  -- Pre-computed route from POI routing (consumed by RefreshRoute)
}

local UI = QR.UI

-- Alpha for a teleport step whose Use button combat is blocking
local COMBAT_DIMMED_ALPHA = 0.5

-- Localization shorthand
local L = QR.L

-- Color constants shorthand
local C = QR.Colors

-- Hidden container for recycled frames (SetParent(nil) can cause issues in WoW)
local recycleContainer = CreateFrame("Frame")
recycleContainer:Hide()

-- Constants
local FRAME_MIN_WIDTH = 392
local STEP_HEIGHT = 48
local STEP_ICON_SIZE = 28
local PADDING = 8
local BUTTON_HEIGHT = 22
local BUTTON_PADDING = 4
local BUTTON_MIN_WIDTH = 50
local MENU_INSET = 6
local TOOLBAR_BOTTOM = -28
local HERO_HEIGHT = 84
local RAIL_X = 12           -- x of the timeline rail inside a step row
local STEP_TEXT_LEFT = 28 + STEP_ICON_SIZE + 6  -- rail, icon, gap
local GROUP_HEADER_HEIGHT = 22
local CACHE_MAX_SIZE = 100  -- Max entries in item/spell caches (LRU eviction)

-- Parchment ink hex codes for Step Cards on QuestBG-Parchment
local INK_PRIMARY = "|cFF1F1912"
local INK_SECONDARY = "|cFF5C4D3B"
local INK_CURRENT = "|cFF8B5000"
local INK_COMPLETE = "|cFF2A5E2E"

--- Helper to calculate button width based on text (for localization flexibility)
-- @param text string The button label text
-- @return number The calculated width
local function CalculateButtonWidth(text)
    -- Approximate: 7 pixels per character + 16 padding
    local width = (#text * 7) + 16
    return math_max(width, BUTTON_MIN_WIDTH)
end

--- Calculate total width needed for a row of buttons
-- @param buttonTexts table Array of button text strings
-- @return number Total width including padding between buttons
local function CalculateButtonRowWidth(buttonTexts)
    local total = 0
    for i, text in ipairs(buttonTexts) do
        total = total + CalculateButtonWidth(text)
        if i < #buttonTexts then
            total = total + BUTTON_PADDING
        end
    end
    return total + (PADDING * 2)  -- Add frame padding
end

-- Icon texture paths for step type icons (used as Texture frames in card layout)
-- "travel" type (continent routing) falls through to walk icon via fallback
-- "hearthstone" was intentionally removed: hearthstones use type="teleport"
local STEP_ICON_PATHS = {
    teleport = "Interface\\Icons\\INV_Misc_Rune_01",
    portal = "Interface\\Icons\\Spell_Arcane_PortalStormwind",
    walk = "Interface\\Icons\\Ability_Tracking",
    flight = "Interface\\Icons\\Ability_Mount_RocketMount",
    boat = "Interface\\Icons\\INV_Misc_Anchor",
    zeppelin = "Interface\\Icons\\Ability_Mount_RocketMount",
    jump = "Interface\\Icons\\Ability_Rogue_Sprint",
    phaseswitch = "Interface\\Icons\\Spell_Holy_BorrowedTime",
    tram = "Interface\\Icons\\Achievement_Character_Gnome_Male",
}
local NAV_ICON_PATH = "Interface\\Icons\\INV_Misc_Map_01"

-- Button icon textures (used when useIconButtons is enabled)
local BUTTON_ICONS = {
    refresh = "Interface\\Icons\\Spell_Nature_Reincarnation",
    debug = "Interface\\Icons\\INV_Misc_Gear_01",
    zone = "Interface\\Icons\\INV_Misc_Map02",
    inventory = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
    nav = "Interface\\Icons\\Ability_Spy",
    use = "Interface\\Icons\\Spell_Nature_Astralrecalgroup",
    close = "Interface\\Icons\\Spell_ChargeNegative",
    dungeon = "Interface\\Icons\\INV_Misc_Gear_02",
}

-- Registry of styled buttons for live style updates
local styledButtons = {}

--- Apply icon or text to a button based on settings
-- @param button Frame The button frame
-- @param textLabel string The text label (used when icons disabled)
-- @param iconKey string Key into BUTTON_ICONS table
-- @param size number|nil Icon size (default 16)
local function ApplyButtonStyle(button, textLabel, iconKey, size)
    size = size or 16
    styledButtons[button] = { textLabel = textLabel, iconKey = iconKey, size = size }
    button:SetText(textLabel)
    local width = (#textLabel * 7) + 16
    if width < BUTTON_MIN_WIDTH then width = BUTTON_MIN_WIDTH end
    button:SetWidth(width)
end

function UI:UpdateAllButtonStyles()
    for button, info in pairs(styledButtons) do
        ApplyButtonStyle(button, info.textLabel, info.iconKey, info.size)
    end
end

-------------------------------------------------------------------------------
-- Localized Name and Link Helpers
-------------------------------------------------------------------------------

-- Position tracking tables for O(1) LRU operations
local itemPosTracker = {}
local spellPosTracker = {}

--- Helper to update LRU order using position tracking for fast lookup
-- Lookup is O(1) via posTracker; removal/insertion involves O(n) array shifts.
-- Acceptable for CACHE_MAX_SIZE=100.
-- @param accessOrder table The access order array
-- @param posTracker table Position tracker (id -> index)
-- @param cache table The cache table
-- @param id number The item/spell ID
local function updateLRUOrder(accessOrder, posTracker, cache, id)
    -- Remove existing entry if present (O(1) lookup via posTracker)
    local existingPos = posTracker[id]
    if existingPos then
        -- Shift subsequent entries back and update their positions
        for i = existingPos, #accessOrder - 1 do
            accessOrder[i] = accessOrder[i + 1]
            posTracker[accessOrder[i]] = i
        end
        accessOrder[#accessOrder] = nil
    end
    -- Add to end (most recently accessed)
    table_insert(accessOrder, id)
    posTracker[id] = #accessOrder
    -- Evict oldest if over limit
    while #accessOrder > CACHE_MAX_SIZE do
        local oldestID = accessOrder[1]
        posTracker[oldestID] = nil
        cache[oldestID] = nil
        -- Shift all entries back
        for i = 1, #accessOrder - 1 do
            accessOrder[i] = accessOrder[i + 1]
            if accessOrder[i] then
                posTracker[accessOrder[i]] = i
            end
        end
        accessOrder[#accessOrder] = nil
    end
end

--- Get localized item info including clickable link (cached with LRU)
-- @param itemID number The item ID
-- @return string|nil name The localized item name
-- @return string|nil link The clickable item link
function UI:GetLocalizedItemInfo(itemID)
    if not itemID then
        return nil, nil
    end
    -- Check cache first
    local cached = self.itemInfoCache[itemID]
    if cached then
        updateLRUOrder(self.itemInfoAccessOrder, itemPosTracker, self.itemInfoCache, itemID)
        return cached.name, cached.link
    end
    -- Fetch from API. C_Item is the current namespace; the global GetItemInfo
    -- only still exists behind Blizzard's deprecation shim and is kept as a
    -- guarded last resort.
    local name, link
    if C_Item and C_Item.GetItemInfo then
        name, link = C_Item.GetItemInfo(itemID)
    elseif GetItemInfo then
        name, link = GetItemInfo(itemID)
    end
    -- Only cache if we got valid data (item info may not be available immediately)
    if name then
        self.itemInfoCache[itemID] = { name = name, link = link }
        updateLRUOrder(self.itemInfoAccessOrder, itemPosTracker, self.itemInfoCache, itemID)
    end
    return name, link
end

--- Get localized spell info including clickable link (cached with LRU)
-- @param spellID number The spell ID
-- @return string|nil name The localized spell name
-- @return string|nil link The clickable spell link
function UI:GetLocalizedSpellInfo(spellID)
    if not spellID then
        return nil, nil
    end
    -- Check cache first
    local cached = self.spellInfoCache[spellID]
    if cached then
        updateLRUOrder(self.spellInfoAccessOrder, spellPosTracker, self.spellInfoCache, spellID)
        return cached.name, cached.link
    end
    local name, link
    -- Use C_Spell.GetSpellInfo for name (returns table in modern API)
    local spellInfo = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(spellID)
    if spellInfo then
        name = spellInfo.name
    else
        -- Fallback to older GetSpellInfo API
        name = GetSpellInfo and GetSpellInfo(spellID)
    end
    -- Get clickable link
    link = GetSpellLink and GetSpellLink(spellID)
    -- Cache the result if we got a name
    if name then
        self.spellInfoCache[spellID] = { name = name, link = link }
        updateLRUOrder(self.spellInfoAccessOrder, spellPosTracker, self.spellInfoCache, spellID)
    end
    return name, link
end

-------------------------------------------------------------------------------
-- Frame Creation
-------------------------------------------------------------------------------

--- Create UI content elements inside a parent content frame (from MainFrame).
-- @param parentFrame Frame The content frame to parent all UI elements to
-- @return Frame The parent frame (with UI elements attached)
function UI:CreateContent(parentFrame)
    if self.frame then
        return self.frame
    end

    local frame = parentFrame

    -- Single compact utility bar (Refresh, optional Dungeon Offer, Compact Strip toggle, More)
    local refreshText = L["REFRESH"] or "Refresh"
    local refreshButton = QR.CreateModernButton(frame, CalculateButtonWidth(refreshText), BUTTON_HEIGHT)
    refreshButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -2)
    ApplyButtonStyle(refreshButton, refreshText, "refresh")
    refreshButton:SetScript("OnClick", function(_, button)
        if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        local now = GetTime()
        if button == "RightButton" then
            if now - (UI.lastRestoreClickTime or 0) < 1 then return end
            UI.lastRestoreClickTime = now
            local refused = #QR.PathCalculator:GetExcludedEdges()
            QR.PathCalculator:ClearExcludedEdges()
            if refused > 0 then QR:Print(string_format(L["STEP_REJECT_CLEARED"], refused)) end
            UI:RefreshRoute()
            return
        end
        if now - UI.lastRefreshClickTime < 1 then return end
        UI.lastRefreshClickTime = now
        if QR.db then QR.db.destinationLocked = false end
        UI:RefreshRoute()
    end)
    refreshButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    refreshButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["TOOLTIP_REFRESH"])
        local refused = #QR.PathCalculator:GetExcludedEdges()
        if refused > 0 then
            GameTooltip:AddLine(string_format(L["STEP_REJECT_RESTORE_TT"], refused), 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    refreshButton:SetScript("OnLeave", GameTooltip_Hide)
    frame.refreshButton = refreshButton

    -- "More" menu anchored top-right
    local moreButton = QR.CreateModernButton(frame, CalculateButtonWidth(L["MORE_MENU"] or "More"), BUTTON_HEIGHT)
    moreButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -2)
    moreButton:SetText(L["MORE_MENU"] or "More")
    frame.moreButton = moreButton

    -- "Strip" switches to compact Live Travel Strip
    local compactButton = QR.CreateModernButton(frame, CalculateButtonWidth(L["COMPACT_MODE"] or "Strip"), BUTTON_HEIGHT)
    compactButton:SetPoint("RIGHT", moreButton, "LEFT", -BUTTON_PADDING, 0)
    compactButton:SetText(L["COMPACT_MODE"] or "Strip")
    compactButton:SetScript("OnClick", function()
        if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        if QR.RouteTracker then QR.RouteTracker:SwitchToCompact() end
    end)
    compactButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["TOOLTIP_COMPACT_MODE"])
        GameTooltip:Show()
    end)
    compactButton:SetScript("OnLeave", GameTooltip_Hide)
    frame.compactButton = compactButton

    local moreTmpl = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
    local moreMenu = CreateFrame("Frame", nil, frame, moreTmpl)
    if moreMenu.SetBackdrop then
        moreMenu:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        moreMenu:SetBackdropColor(0.08, 0.07, 0.06, 0.97)
        moreMenu:SetBackdropBorderColor(0.65, 0.52, 0.24, 0.9)
    else
        local moreBg = moreMenu:CreateTexture(nil, "BACKGROUND")
        moreBg:SetAllPoints()
        moreBg:SetColorTexture(0.08, 0.07, 0.06, 0.97)
    end
    moreMenu:SetFrameStrata("DIALOG")
    moreMenu:SetPoint("TOPRIGHT", moreButton, "BOTTOMRIGHT", 0, -2)
    moreMenu:Hide()
    frame.moreMenu = moreMenu
    if frame.HookScript then frame:HookScript("OnHide", function() moreMenu:Hide() end) end

    moreButton:SetScript("OnClick", function()
        if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        if moreMenu:IsShown() then moreMenu:Hide() else moreMenu:Show() end
    end)
    moreButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["TOOLTIP_MORE_MENU"])
        GameTooltip:Show()
    end)
    moreButton:SetScript("OnLeave", GameTooltip_Hide)

    local entries = {
        { key = "wayfinderButton", label = L["OPEN_WAYFINDER"] or "Wayfinder",
            tooltip = L["WAYFINDER_HINT"] or "Search any destination, dungeon, or service", action = function()
                if QR.DestinationSearch then QR.DestinationSearch:Show() end
            end },
        { key = "atlasButton", label = L["TAB_TELEPORTS"] or "Teleport Atlas",
            tooltip = L["TOOLTIP_TELEPORT_ATLAS"] or "Open the Teleport Atlas", action = function()
                if QR.TeleportPanel then QR.TeleportPanel:Show("more-menu") end
            end },
        { key = "multiRouteButton", label = L["MULTI_ROUTE"], tooltip = L["TOOLTIP_MULTI_ROUTE"], action = function()
            if QR.MultiRoute then QR.MultiRoute:Show() end
        end },
        { key = "currencyButton", label = L["CURRENCY_VENDORS"], tooltip = L["TOOLTIP_CURRENCY_VENDORS"], action = function()
            if QR.DestinationSearch and QR.DestinationSearch.ShowCurrencyDropdown then
                QR.DestinationSearch:ShowCurrencyDropdown(moreButton)
            end
        end },
    }
    if QR.PhasePanel then
        entries[#entries + 1] = { key = "phaseButton", label = L["PHASE_TITLE"], tooltip = L["TOOLTIP_PHASES"],
            action = function() if QR.PhasePanel then QR.PhasePanel:Show() end end }
    end
    entries[#entries + 1] = { separator = true }
    entries[#entries + 1] = { key = "copyDebugButton", label = L["COPY_DEBUG"], tooltip = L["TOOLTIP_DEBUG"],
        action = function() UI:CopyDebugToClipboard() end }
    entries[#entries + 1] = { key = "zoneDebugButton", label = L["ZONE_INFO"], tooltip = L["TOOLTIP_ZONE"],
        action = function() UI:CopyZoneDebugToClipboard() end }

    local menuWidth = CalculateButtonWidth(L["MORE_MENU"] or "More")
    for _, entry in ipairs(entries) do
        if entry.label then menuWidth = math_max(menuWidth, CalculateButtonWidth(entry.label)) end
    end
    menuWidth = menuWidth + 2 * MENU_INSET
    local y = -MENU_INSET
    for _, entry in ipairs(entries) do
        if entry.separator then
            local line = moreMenu:CreateTexture(nil, "ARTWORK")
            line:SetColorTexture(0.5, 0.4, 0.2, 0.5)
            line:SetHeight(1)
            line:SetPoint("TOPLEFT", moreMenu, "TOPLEFT", MENU_INSET, y - 3)
            line:SetPoint("TOPRIGHT", moreMenu, "TOPRIGHT", -MENU_INSET, y - 3)
            y = y - 7
        else
            local item = QR.CreateModernButton(moreMenu, menuWidth - 2 * MENU_INSET, BUTTON_HEIGHT)
            item:SetPoint("TOPLEFT", moreMenu, "TOPLEFT", MENU_INSET, y)
            item:SetText(entry.label)
            item:SetScript("OnClick", function()
                if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
                moreMenu:Hide()
                entry.action()
            end)
            item:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetText(entry.tooltip)
                GameTooltip:Show()
            end)
            item:SetScript("OnLeave", GameTooltip_Hide)
            frame[entry.key] = item
            y = y - BUTTON_HEIGHT - 2
        end
    end
    moreMenu:SetSize(menuWidth, -y + MENU_INSET - 2)

    -- Conditional Dungeon Travel Offer chip between Refresh and Strip
    local dungeonOfferButton = QR.CreateModernButton(frame, 100, BUTTON_HEIGHT)
    dungeonOfferButton:Hide()
    dungeonOfferButton:SetScript("OnClick", function()
        if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        if QR.DungeonTravelOffer then QR.DungeonTravelOffer:Route() end
    end)
    dungeonOfferButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self:GetText())
        GameTooltip:Show()
    end)
    dungeonOfferButton:SetScript("OnLeave", GameTooltip_Hide)
    frame.dungeonOfferButton = dungeonOfferButton
    frame.dungeonOfferAnchor = function()
        dungeonOfferButton:ClearAllPoints()
        dungeonOfferButton:SetPoint("LEFT", refreshButton, "RIGHT", BUTTON_PADDING, 0)
        local w = frame.GetWidth and frame:GetWidth()
        if not QR.IsPublicNumber(w) or w < 200 then w = FRAME_MIN_WIDTH end
        local room = w - (refreshButton:GetWidth() + moreButton:GetWidth() + compactButton:GetWidth() + 28)
        if dungeonOfferButton:GetWidth() > room then
            dungeonOfferButton:SetWidth(math_max(room, 60))
        end
    end

    -- Thin divider beneath utility bar
    local separator = frame:CreateTexture(nil, "ARTWORK")
    separator:SetColorTexture(0.45, 0.35, 0.20, 0.55)
    separator:SetHeight(1)
    separator:SetPoint("TOPLEFT", 4, TOOLBAR_BOTTOM)
    separator:SetPoint("TOPRIGHT", -4, TOOLBAR_BOTTOM)

    -- Hero Card (replaces old right-hand black summaryPanel with unified full-width Hero Card)
    self:CreateSummaryPanel(frame, separator)

    -- Status / Empty / Failure banner under Hero Card (above step timeline)
    local timeLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    timeLabel:SetPoint("TOPLEFT", separator, "BOTTOMLEFT", 6, -6)
    timeLabel:SetPoint("TOPRIGHT", separator, "BOTTOMRIGHT", -6, -6)
    timeLabel:SetJustifyH("LEFT")
    timeLabel:SetWordWrap(true)
    timeLabel:SetText(INK_SECONDARY .. "--:--" .. "|r")
    frame.timeLabel = timeLabel

    -- Curated Empty State container on parchment
    local emptyState = CreateFrame("Frame", nil, frame)
    emptyState:SetPoint("TOPLEFT", separator, "BOTTOMLEFT", 12, -34)
    emptyState:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 20)
    emptyState:Hide()
    local emptyTitle = emptyState:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    emptyTitle:SetPoint("TOP", emptyState, "TOP", 0, -24)
    emptyTitle:SetText(INK_PRIMARY .. (L["EMPTY_ROUTE_TITLE"] or "Where are you heading?") .. "|r")
    local emptyDesc = emptyState:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyDesc:SetPoint("TOP", emptyTitle, "BOTTOM", 0, -10)
    emptyDesc:SetPoint("LEFT", emptyState, "LEFT", 18, 0)
    emptyDesc:SetPoint("RIGHT", emptyState, "RIGHT", -18, 0)
    emptyDesc:SetJustifyH("CENTER")
    emptyDesc:SetWordWrap(true)
    emptyDesc:SetText(INK_SECONDARY .. (L["EMPTY_ROUTE_DESC"] or "Set a Map Pin, track a quest, or pick any place via Wayfinder.") .. "|r")
    local emptyBtn = CreateFrame("Button", nil, emptyState, "UIPanelButtonTemplate")
    emptyBtn:SetSize(160, 26)
    emptyBtn:SetPoint("TOP", emptyDesc, "BOTTOM", 0, -18)
    emptyBtn:SetText(L["OPEN_WAYFINDER"] or "Open Wayfinder")
    emptyBtn:SetScript("OnClick", function()
        if QR.DestinationSearch then QR.DestinationSearch:Show() end
    end)
    emptyBtn:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_TOP")
            GameTooltip:SetText(L["OPEN_WAYFINDER"] or "Open Wayfinder", 1, 0.82, 0)
            GameTooltip:AddLine(L["SETTINGS_OPEN_WAYFINDER_TT"] or "Search any destination, dungeon, or service (/qr to)", 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end
    end)
    emptyBtn:SetScript("OnLeave", GameTooltip_Hide)
    frame.emptyState = emptyState

    -- Full-width step timeline below Hero Card
    local scrollFrame = CreateFrame("ScrollFrame", "QuickRouteScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", frame.summaryPanel, "BOTTOMLEFT", 0, -6)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -22, 4)
    frame.scrollFrame = scrollFrame
    if QR.Chrome and QR.Chrome.SkinScrollFrame then
        QR.Chrome.SkinScrollFrame(scrollFrame)
    elseif QR.SkinScrollBar then
        QR.SkinScrollBar(scrollFrame)
    end

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    local contentWidth = frame.GetWidth and frame:GetWidth() or FRAME_MIN_WIDTH
    if contentWidth < 200 then contentWidth = FRAME_MIN_WIDTH end
    scrollChild:SetSize(contentWidth - 28, 1)
    scrollFrame:SetScrollChild(scrollChild)
    frame.scrollChild = scrollChild

    self.frame = frame
    return frame
end

--- Build unified full-width Hero Card at top of the Parchment Route Drawer.
function UI:CreateSummaryPanel(frame, anchorBelow)
    local panelTmpl = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
    local panel = CreateFrame("Frame", nil, frame, panelTmpl)
    panel:SetPoint("TOPLEFT", anchorBelow, "BOTTOMLEFT", 0, -6)
    panel:SetPoint("TOPRIGHT", anchorBelow, "BOTTOMRIGHT", 0, -6)
    panel:SetHeight(HERO_HEIGHT)
    if panel.SetBackdrop then
        panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        panel:SetBackdropColor(0.11, 0.09, 0.07, 0.90)
        panel:SetBackdropBorderColor(0.65, 0.52, 0.24, 0.85)
    else
        local pBg = panel:CreateTexture(nil, "BACKGROUND")
        pBg:SetAllPoints()
        pBg:SetColorTexture(0.11, 0.09, 0.07, 0.90)
    end
    panel:Hide()

    panel.timeTitle = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.timeTitle:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -8)
    panel.timeTitle:SetTextColor(0.75, 0.70, 0.60, 1)
    panel.timeTitle:SetText(L["ROUTE_PANEL_TIME"] or "ESTIMATED TRAVEL")

    panel.timeValue = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    panel.timeValue:SetPoint("TOPLEFT", panel.timeTitle, "BOTTOMLEFT", 0, -2)
    panel.timeValue:SetTextColor(1.0, 0.85, 0.30, 1)

    panel.timeDetail = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.timeDetail:SetPoint("LEFT", panel.timeValue, "RIGHT", 8, -1)
    panel.timeDetail:SetPoint("RIGHT", panel, "RIGHT", -114, 0)
    panel.timeDetail:SetJustifyH("LEFT")
    panel.timeDetail:SetWordWrap(false)
    panel.timeDetail:SetTextColor(0.78, 0.78, 0.78, 1)

    panel.nextTitle = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.nextTitle:SetPoint("TOPLEFT", panel.timeValue, "BOTTOMLEFT", 0, -4)
    panel.nextTitle:SetTextColor(0.68, 0.85, 0.72, 1)
    panel.nextTitle:SetText((L["ROUTE_PANEL_NEXT"] or "Current step") .. ":")

    panel.nextText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.nextText:SetPoint("TOPLEFT", panel.nextTitle, "TOPRIGHT", 4, 0)
    panel.nextText:SetWidth(180)
    panel.nextText:SetJustifyH("LEFT")
    panel.nextText:SetJustifyV("TOP")
    panel.nextText:SetWordWrap(true)
    if panel.nextText.SetMaxLines then panel.nextText:SetMaxLines(2) end

    local useText = L["ROUTE_PANEL_USE"] or "Use"
    panel.useAction = QR.CreateModernButton(panel, math_max(96, CalculateButtonWidth(useText)), 26)
    panel.useAction:SetText(useText)
    local navText = L["ROUTE_PANEL_NAV"] or "Set Pin"
    panel.navAction = QR.CreateModernButton(panel, math_max(96, CalculateButtonWidth(navText)), 26)
    panel.navAction:SetText(navText)
    panel.rejectAction = QR.CreateModernButton(panel, 22, 22)
    panel.rejectAction:SetText("x")

    panel.navAction:SetScript("OnClick", function()
        local row = UI.currentStepFrame
        local nav = row and row.navButton
        if nav and nav:GetScript("OnClick") then nav:GetScript("OnClick")(nav) end
    end)
    panel.navAction:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L["TOOLTIP_NAV"])
        GameTooltip:Show()
    end)
    panel.navAction:SetScript("OnLeave", GameTooltip_Hide)

    panel.rejectAction:SetScript("OnClick", function()
        local row = UI.currentStepFrame
        local reject = row and row.rejectButton
        if reject and reject:IsShown() and reject:GetScript("OnClick") then reject:GetScript("OnClick")(reject) end
    end)
    panel.rejectAction:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L["STEP_REJECT"])
        GameTooltip:AddLine(L["STEP_REJECT_TT"], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    panel.rejectAction:SetScript("OnLeave", GameTooltip_Hide)

    frame.summaryPanel = panel
end

local function LayoutPanelButtons(panel)
    panel.useAction:ClearAllPoints()
    panel.navAction:ClearAllPoints()
    panel.rejectAction:ClearAllPoints()
    if panel.useAction:IsShown() then
        panel.useAction:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -10)
        if panel.navAction:IsShown() then
            panel.navAction:SetPoint("TOPRIGHT", panel.useAction, "BOTTOMRIGHT", 0, -4)
        end
    elseif panel.navAction:IsShown() then
        panel.navAction:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -14)
    end
    if panel.rejectAction:IsShown() then
        local anchorBtn = panel.navAction:IsShown() and panel.navAction
            or (panel.useAction:IsShown() and panel.useAction or nil)
        if anchorBtn then
            panel.rejectAction:SetPoint("BOTTOMLEFT", anchorBtn, "BOTTOMLEFT", -26, 0)
        else
            panel.rejectAction:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -10)
        end
    end
    if panel.nextText then
        panel.nextText:ClearAllPoints()
        panel.nextText:SetPoint("TOPLEFT", panel.nextTitle, "TOPRIGHT", 4, 0)
        local panelW = (panel.GetWidth and panel:GetWidth()) or 0
        if panelW <= 0 then
            panelW = (panel:GetParent() and panel:GetParent().GetWidth and panel:GetParent():GetWidth()) or 380
        end
        local titleW = (panel.nextTitle and panel.nextTitle.GetStringWidth and panel.nextTitle:GetStringWidth()) or 84
        local rightReserve = 10
        if panel.useAction:IsShown() or panel.navAction:IsShown() then
            local actionW = math_max(
                panel.useAction:IsShown() and (panel.useAction:GetWidth() or 96) or 0,
                panel.navAction:IsShown() and (panel.navAction:GetWidth() or 96) or 0
            )
            rightReserve = rightReserve + actionW + 8
        end
        if panel.rejectAction:IsShown() then
            rightReserve = rightReserve + 26 + 4
        end
        local availW = math_max(80, math.floor(panelW - 10 - titleW - 4 - rightReserve))
        panel.nextText:SetWidth(availW)
    end
    if panel.timeDetail then
        panel.timeDetail:ClearAllPoints()
        panel.timeDetail:SetPoint("LEFT", panel.timeValue, "RIGHT", 8, -1)
        if panel.useAction:IsShown() then
            panel.timeDetail:SetPoint("RIGHT", panel.useAction, "LEFT", -8, 0)
        elseif panel.navAction:IsShown() then
            panel.timeDetail:SetPoint("RIGHT", panel.navAction, "LEFT", -8, 0)
        else
            panel.timeDetail:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
        end
    end
end

function UI:ReleasePanelUseButton()
    local panel = self.frame and self.frame.summaryPanel
    if panel and panel.secureUse and QR.SecureButtons then
        QR.SecureButtons:ReleaseButton(panel.secureUse)
    end
    if panel then panel.secureUse = nil end
end

function UI:UpdateSummaryPanel(result, currentIndex, groups)
    local panel = self.frame and self.frame.summaryPanel
    if not panel then return end
    self:ReleasePanelUseButton()
    local steps = result and result.steps
    if not steps or #steps == 0 then
        panel:Hide()
        if self.frame.timeLabel then self.frame.timeLabel:Show() end
        return
    end
    if self.frame.timeLabel then self.frame.timeLabel:Hide() end
    if self.frame.emptyState then self.frame.emptyState:Hide() end
    local step = steps[currentIndex] or steps[1]

    panel.timeValue:SetText(result.totalTime and QR.CooldownTracker:FormatTime(result.totalTime) or "--:--")
    local continents = 0
    for _, group in ipairs(groups) do if group.name then continents = continents + 1 end end
    local detail = string_format(L["ROUTE_PANEL_STEPS"], #steps)
    if continents > 1 then detail = detail .. "  ·  " .. string_format(L["ROUTE_PANEL_CONTINENTS"], continents) end
    panel.timeDetail:SetText(detail)
    panel.nextText:SetText((self:BuildStepCardTexts(step)))

    local row = self.currentStepFrame
    panel.navAction:SetShown(row and row.navButton and row.navButton:IsShown() or false)
    panel.rejectAction:SetShown(row and row.rejectButton and row.rejectButton:IsShown() or false)
    panel.useAction:Hide()
    LayoutPanelButtons(panel)
    if step.type == "teleport" and step.teleportID and QR.SecureButtons and not InCombatLockdown() then
        local secure = QR.SecureButtons:GetButton()
        if secure and QR.SecureButtons:ConfigureButton(secure, step.teleportID, step.sourceType, step.teleportData) then
            panel.useAction:Show()
            LayoutPanelButtons(panel)
            secure:SetSize(panel.useAction:GetWidth(), panel.useAction:GetHeight())
            QR.SecureButtons:AttachOverlay(secure, panel.useAction, nil, 0, true)
            if secure.SetHighlightTexture then
                secure:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
            end
            secure:SetAlpha(1)
            local stepID, stepSrc = step.teleportID, step.sourceType
            secure:SetScript("OnEnter", function(owner)
                if not GameTooltip then return end
                GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
                if stepSrc == "spell" and GameTooltip.SetSpellByID then
                    GameTooltip:SetSpellByID(stepID)
                elseif GameTooltip.SetItemByID then
                    GameTooltip:SetItemByID(stepID)
                    if _G.ShoppingTooltip1 and _G.ShoppingTooltip1.Hide then _G.ShoppingTooltip1:Hide() end
                    if _G.ShoppingTooltip2 and _G.ShoppingTooltip2.Hide then _G.ShoppingTooltip2:Hide() end
                else
                    GameTooltip:SetText(panel.useAction:GetText() or L["ROUTE_PANEL_USE"] or "Use")
                end
                if QR.AddEquippableTooltipHint then
                    QR.AddEquippableTooltipHint(GameTooltip, stepID)
                end
                GameTooltip:Show()
            end)
            secure:SetScript("OnLeave", GameTooltip_Hide)
            secure:Show()
            if QR.SecureButtons.SyncOverlaysNow then QR.SecureButtons:SyncOverlaysNow() end
            panel.secureUse = secure
        elseif secure then
            QR.SecureButtons:ReleaseButton(secure)
        end
    end
    panel:Show()
end

--- The continent a step happens on: where it starts, else where it ends.
-- @param step table The step
-- @return string|nil The continent key
local function StepContinent(step)
    local key = QR.GetContinentForZone and (QR.GetContinentForZone(step.fromMapID)
        or QR.GetContinentForZone(step.navMapID) or QR.GetContinentForZone(step.destMapID))
    return key
end

--- Split the steps into runs on one continent. A step whose continent is
-- unknown joins the run before it, so it never opens a group of its own.
-- @param steps table The route steps
-- @return table Groups { first, last, key, name, time }
function UI:BuildContinentGroups(steps)
    local groups = {}
    for i, step in ipairs(steps or {}) do
        local key = StepContinent(step)
        local current = groups[#groups]
        if not current or (key and key ~= current.key) then
            current = { first = i, last = i, key = key, time = 0,
                name = key and QR.GetLocalizedContinentName and QR.GetLocalizedContinentName(key) or nil }
            groups[#groups + 1] = current
        else
            current.last = i
            if not current.key and key then
                current.key = key
                current.name = QR.GetLocalizedContinentName and QR.GetLocalizedContinentName(key) or nil
            end
        end
        current.time = current.time + (tonumber(step.time) or 0)
    end
    return groups
end

--- A header row naming a continent group, taken from a small pool.
function UI:CreateGroupHeader(group, yOffset)
    local header = table.remove(self.groupHeaderPool)
    if not header then
        header = CreateFrame("Frame", nil, nil)
        header.background = header:CreateTexture(nil, "BACKGROUND")
        header.background:SetAllPoints(header)
        header.background:SetColorTexture(0.22, 0.17, 0.11, 0.15)
        header.label = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        header.label:SetPoint("LEFT", header, "LEFT", 8, 0)
        header.label:SetPoint("RIGHT", header, "RIGHT", -8, 0)
        header.label:SetJustifyH("LEFT")
    end
    local scrollChild = self.frame.scrollChild
    header:SetParent(scrollChild)
    header:ClearAllPoints()
    header:SetSize(scrollChild:GetWidth(), GROUP_HEADER_HEIGHT)
    header:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -yOffset)
    local count = group.last - group.first + 1
    local parts = { string_format(L["ROUTE_PANEL_STEPS"], count) }
    if group.time > 0 then table_insert(parts, QR.CooldownTracker:FormatTime(group.time)) end
    header.label:SetText(INK_PRIMARY .. group.name .. "|r" .. INK_SECONDARY .. "  ·  " .. table_concat(parts, "  ·  ") .. "|r")
    header.group = group
    header:Show()
    table_insert(self.groupHeaders, header)
    return header
end

--- Return every group header to the pool.
function UI:ClearGroupHeaders()
    for _, header in ipairs(self.groupHeaders or {}) do
        header:Hide()
        header:SetParent(recycleContainer)
        header:ClearAllPoints()
        table_insert(self.groupHeaderPool, header)
    end
    wipe(self.groupHeaders)
end

-------------------------------------------------------------------------------
-- Show/Hide/Toggle
-------------------------------------------------------------------------------

--- Single authoritative visibility check for either Live Travel Strip or Route Drawer.
function UI:IsRouteVisible()
    if QR.RouteTracker and QR.RouteTracker.isShowing then return true end
    if QR.MainFrame and QR.MainFrame.isShowing and QR.MainFrame.activeTab == "route" then return true end
    if self.frame and self.frame.IsShown and self.frame:IsShown()
        and QR.MainFrame and QR.MainFrame.frame and QR.MainFrame.frame.IsShown and QR.MainFrame.frame:IsShown() then
        return true
    end
    return false
end

--- Show the UI (delegates to MainFrame, which respects routeViewMode)
-- @param reason string|nil Who asked, for the diagnostic trace
function UI:Show(reason)
    if QR.MainFrame then
        QR.MainFrame:Show("route", reason or "ui-show")
    end
end

--- Hide the UI (delegates to MainFrame)
function UI:Hide(reason)
    if QR.MainFrame then
        QR.MainFrame:Hide(reason or "ui-hide")
    end
end

--- Toggle the UI (delegates to MainFrame)
function UI:Toggle(reason)
    if QR.MainFrame then
        QR.MainFrame:Toggle("route", reason or "ui-toggle")
    end
end

-------------------------------------------------------------------------------
-- Route Display
-------------------------------------------------------------------------------

local function DestinationSubtitle(waypoint)
    local name = waypoint.title or L["UNKNOWN"]
    local mapInfo = waypoint.mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(waypoint.mapID)
    if mapInfo and mapInfo.name and mapInfo.name ~= name then
        return name .. " (" .. mapInfo.name .. ")"
    end
    return name
end

--- Refresh the route display by calculating path to current waypoint
function UI:RefreshRoute()
    if not self.frame and not (QR.RouteTracker and QR.RouteTracker.isShowing) then
        return
    end

    -- A finished route handed over to the panel replaces whatever panel search
    -- is still running: a parked refresh, a map click, the waypoint command.
    -- The route handed over is the newer decision. Without this, a refresh's
    -- guard held the route back until the next refresh, and a map click still
    -- searching painted its older route over the trip planner's stop once it
    -- finished. Superseding gives a refresh's calculating flag back through its
    -- abandon notice, and the route is read below. When a map click hands over
    -- its own route, nothing is left to replace: its request has finished, and
    -- any panel request made after it would already have replaced the click, so
    -- the click's callback would not be running. A re-entrant call from the
    -- pending branch finds nothing pending, because that branch clears it
    -- before rendering.
    if self._pendingPOIRoute then
        QR.PathCalculator:SupersedeConsumer(QR.ROUTE_CONSUMER.ROUTE_PANEL)
    end

    -- Re-entrancy guard: auto-waypoint triggers TomTom callback which re-enters here
    if self.isCalculating then
        return
    end

    -- Check for pre-calculated POI route (set by POIRouting before Show)
    -- This is consumed once and avoids re-calculating from the active waypoint.
    if self._pendingPOIRoute then
        local poiResult = self._pendingPOIRoute
        self._pendingPOIRoute = nil
        self.isCalculating = true  -- Guard against re-entrancy via TomTom callbacks
        QR:Debug("RefreshRoute: using pending POI route")

        -- Lock this destination so quest waypoints don't override it
        if QR.db then
            QR.db.destinationLocked = true
        end

        -- Update subtitle with destination info
        if poiResult.waypoint and QR.MainFrame and QR.MainFrame.subtitle
            and QR.MainFrame.activeTab == "route" then
            QR.MainFrame.subtitle:SetText(DestinationSubtitle(poiResult.waypoint))
        end

        local ok, err = pcall(self.UpdateRoute, self, poiResult)
        if not ok then
            self:ClearRouteGuidance()
            self.frame.timeLabel:SetText(C.ERROR_RED .. L["PATH_CALCULATION_ERROR"] .. C.R)
            QR:Error("UpdateRoute error (POI): " .. tostring(err))
        end
        self.isCalculating = false
        return
    end

    -- Show calculating state
    self.isCalculating = true
    self.routeGeneration = (self.routeGeneration or 0) + 1
    if self.frame and self.frame.timeLabel then
        self.frame.timeLabel:SetText(INK_CURRENT .. L["CALCULATING"] .. "|r")
        if self.frame.emptyState then self.frame.emptyState:Hide() end
    end
    if self.frame and self.frame.refreshButton then
        self.frame.refreshButton:SetText("...")
    end

    QR:Log("INFO", "RefreshRoute started")

    -- When the user has explicitly selected a destination (dropdown/map click),
    -- use that instead of the active waypoint. This prevents quest waypoints
    -- from constantly overriding the user's selection.
    local waypoint = nil
    if QR.db and QR.db.destinationLocked and type(QR.db.lastDestination) == "table" then
        local dest = QR.db.lastDestination
        if dest.mapID and dest.x and dest.y then
            waypoint = {
                mapID = dest.mapID,
                x = dest.x,
                y = dest.y,
                title = dest.title or "?",
                source = "locked",
            }
            QR:Debug("RefreshRoute: using locked destination " .. (dest.title or "?"))
        end
    end

    -- Normal waypoint detection (when no locked destination)
    if not waypoint then
        local wpSuccess, wpErr = pcall(function()
            waypoint = QR.WaypointIntegration:GetActiveWaypoint()
        end)

        if not wpSuccess then
            self:ClearRouteGuidance()
            if self.frame and self.frame.timeLabel then
                self.frame.timeLabel:SetText((C.PARCHMENT_COOLDOWN or "|cFF8F1A1A") .. L["WAYPOINT_DETECTION_FAILED"] .. C.R)
            end
            if QR.MainFrame and QR.MainFrame.subtitle and QR.MainFrame.activeTab == "route" then
                QR.MainFrame.subtitle:SetText(L["CLICK_CHOOSE_DESTINATION"] or L["TAB_ROUTE"] or "Route")
            end
            QR:Error("Waypoint detection: " .. tostring(wpErr))
            self:ResetCalculatingState()
            return
        end
    end

    if not waypoint then
        -- Only fall back to saved destination when no quest/waypoint is actively tracked.
        -- If a super-tracked quest exists but has no coordinates (e.g. Shadowlands quests),
        -- do NOT show a stale saved destination — show "no route" instead.
        local hasActiveQuest = QR.WaypointIntegration and QR.WaypointIntegration.GetSuperTrackedQuestIDSafe
            and QR.WaypointIntegration:GetSuperTrackedQuestIDSafe() ~= nil
        local hasMapPin = false
        if C_Map and C_Map.HasUserWaypoint then
            local okPin, pinVal = pcall(C_Map.HasUserWaypoint)
            hasMapPin = okPin and QR.IsPublicBoolean(pinVal) and pinVal or false
        end

        if not hasActiveQuest and not hasMapPin and QR.db and type(QR.db.lastDestination) == "table" then
            local dest = QR.db.lastDestination
            if dest.mapID and dest.x and dest.y then
                waypoint = {
                    mapID = dest.mapID,
                    x = dest.x,
                    y = dest.y,
                    title = dest.title or "?",
                    source = "saved",
                }
            end
        end
        if not waypoint then
            self:ClearRoute()
            self:ResetCalculatingState()
            return
        end
    end

    -- Update MainFrame subtitle with destination
    if QR.MainFrame and QR.MainFrame.subtitle and QR.MainFrame.activeTab == "route" then
        QR.MainFrame.subtitle:SetText(DestinationSubtitle(waypoint))
    end

    -- The search runs across frames, so what follows it happens in a callback.
    -- The route this refresh belongs to is stamped above; a result that arrives
    -- after the panel moved on to another destination is dropped rather than
    -- rendered over the newer one.
    local generation = self.routeGeneration
    local function abandoned() self:AbandonRefresh() end
    local success, errOrResult = pcall(function()
        -- For saved/locked destinations, calculate directly (bypass waypoint detection)
        if waypoint.source == "saved" or waypoint.source == "locked" then
            return QR.PathCalculator:CalculatePathAsync(
                waypoint.mapID, waypoint.x, waypoint.y, waypoint.title,
                function(calcResult, calcFailure)
                    if calcResult then
                        calcResult.waypoint = waypoint
                        calcResult.waypointSource = waypoint.source
                    end
                    self:PublishRefreshedRoute(generation, waypoint, calcResult, calcFailure)
                end,
                { consumer = QR.ROUTE_CONSUMER.ROUTE_PANEL, onSuperseded = abandoned })
        end
        return QR.WaypointIntegration:CalculatePathToWaypointAsync(function(calcResult, calcFailure)
            self:PublishRefreshedRoute(generation, waypoint, calcResult, calcFailure)
        end, abandoned)
    end)

    if not success then
        -- Show error in UI
        if self.frame and self.frame.timeLabel then
            self.frame.timeLabel:SetText(C.ERROR_RED .. L["PATH_CALCULATION_ERROR"] .. C.R)
        end
        self:ClearRouteGuidance()
        self:ResetCalculatingState()
        QR:Error(tostring(errOrResult))
        return
    end
end

--- Give up a refresh that will never publish.
-- Another consumer of the panel -- a map click, the waypoint command -- can
-- replace this refresh's request, and then its callback never runs. The
-- calculating flag set at the top of RefreshRoute would stay set, and
-- RefreshRoute returns at its own guard while that flag stands: the panel
-- would keep "Calculating..." and refuse every later refresh for the rest of
-- the session.
--
-- The stamp is not checked here. It moves while a refresh is parked -- the
-- window closing, another consumer's route reaching UpdateRoute -- and a
-- replaced refresh must give the flag back in that case too. Nothing newer can
-- lose its state: only RefreshRoute sets the flag, it starts a new refresh
-- only once the flag is down, and at most one panel request is live, so the
-- request this notice belongs to is the one the standing flag was set for.
function UI:AbandonRefresh()
    self:ResetCalculatingState()
end

--- Render the result of one RefreshRoute search.
-- @param generation number The route stamp the search was started under
-- @param waypoint table The destination the search was for
-- @param result table|nil The route
-- @param failure table|nil Why there is none
function UI:PublishRefreshedRoute(generation, waypoint, result, failure)
    -- Another destination was asked for while this search ran. Its own callback
    -- renders; this one would only overwrite it with an older answer.
    --
    -- The calculating flag still has to come back. RefreshRoute cannot have
    -- started a second time while it stood -- its own guard forbids that -- so
    -- the flag standing here is this request's, and nothing newer loses its
    -- state. The stamp moves on from outside RefreshRoute too: clearing the
    -- step list does it, and another consumer publishing a route does it
    -- through UpdateRoute.
    if self.routeGeneration ~= generation then
        self:ResetCalculatingState()
        return
    end
    if result then
        local updateOk, updateErr = pcall(function()
            self:UpdateRoute(result)
        end)
        if not updateOk then
            self:ClearRouteGuidance()
            if self.frame and self.frame.timeLabel then
                self.frame.timeLabel:SetText((C.PARCHMENT_COOLDOWN or "|cFF8F1A1A") .. L["PATH_CALCULATION_ERROR"] .. C.R)
            end
            QR:Error("UpdateRoute error: " .. tostring(updateErr))
            self:ResetCalculatingState()
            return
        end
        self.lastRefreshTime = GetTime()
        QR:Log("INFO", string_format("Route found: %d steps, %ds total",
            result.steps and #result.steps or 0, result.totalTime or 0))
    else
        local explanation = QR.PathCalculator:DescribeFailure(failure)
        local hint = (failure and failure.retryable) and L["ROUTE_FAIL_RETRY_HINT"] or L["NO_ROUTE_HINT"]
        if self.frame and self.frame.timeLabel then
            self.frame.timeLabel:SetText((C.PARCHMENT_WARN or "|cFF7A4200") .. explanation .. "\n" .. INK_SECONDARY .. hint .. "|r")
            if self.frame.emptyState then self.frame.emptyState:Hide() end
            if self.frame.scrollFrame then self.frame.scrollFrame:Hide() end
            self.frame.timeLabel:Show()
        end
        self:ClearRouteGuidance()
        if QR.RouteTracker and QR.RouteTracker.isShowing then QR.RouteTracker:ShowMessage(explanation) end
        QR:Log("WARN", string_format("No route found to map %d: %s", waypoint.mapID or 0,
            failure and failure.reason or "unknown"))
    end

    self:ResetCalculatingState()
end

--- Reset the calculating state (button text and flag)
function UI:ResetCalculatingState()
    self.isCalculating = false
    if self.frame and self.frame.refreshButton then
        ApplyButtonStyle(self.frame.refreshButton, L["REFRESH"], "refresh")
    end
end

--- Determine the current step index based on player's current map zone
-- @param steps table The route steps
-- @return number The 1-based index of the current step
function UI:GetCurrentStepIndex(steps)
    if not steps or #steps == 0 then return 1 end
    local currentMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not currentMapID then return 1 end

    -- Being in a zone does not complete walking across it. Prefer its first
    -- starting step, including the walk to a portal or a same-zone teleport.
    -- Revisited zones are ambiguous without travel history; keep the earlier
    -- action rather than incorrectly marking an unperformed step complete.
    for i = 1, #steps do
        if steps[i].fromMapID == currentMapID then
            local step = steps[i]
            if step.type ~= "phaseswitch" or not QR.TravelRequirements
                or not QR.TravelRequirements.GetLiveMapArtID
                or QR.TravelRequirements:GetLiveMapArtID(step.phaseMapID) ~= step.phaseArtID then return i end
        end
    end

    for i = 1, #steps do
        if steps[i].destMapID == currentMapID and steps[i].fromMapID ~= currentMapID then
            return math_min(i + 1, #steps)
        end
    end

    return 1
end

--- Update the route display with calculation result
-- @param result table The result from CalculatePathToWaypoint
--- Show or hide the dungeon-offer button for the offer currently pending.
function UI:RefreshDungeonOffer()
    local button = self.frame and self.frame.dungeonOfferButton
    if not button then return end
    local pending = QR.DungeonTravelOffer and QR.DungeonTravelOffer.pending
    if not pending then button:Hide() return end
    local text = string_format(L["DUNGEON_OFFER_ROUTE"], tostring(pending.title))
    button:SetText(text)
    button:SetWidth(CalculateButtonWidth(text))
    if self.frame.dungeonOfferAnchor then self.frame.dungeonOfferAnchor() end
    button:Show()
end

function UI:UpdateRoute(result)
    self.displayedResult = result
    local steps = result and result.steps
    local currentStepIndex = self:GetCurrentStepIndex(steps)

    if not self.frame then
        if QR.RouteTracker and QR.RouteTracker.isShowing then
            local groups = steps and self:BuildContinentGroups(steps) or {}
            QR.RouteTracker:Update(result, currentStepIndex, groups)
        end
        return
    end
    self:RefreshDungeonOffer()

    -- Clear combat disabled buttons tracking to prevent duplicates on refresh
    wipe(self.combatDimmedSteps)

    if QR.MainFrame and QR.MainFrame.subtitle and result.waypoint then
        QR.MainFrame.subtitle:SetText(DestinationSubtitle(result.waypoint))
    end

    -- Update time label
    if result.totalTime then
        local timeStr = QR.CooldownTracker:FormatTime(result.totalTime)
        self.frame.timeLabel:SetText(INK_SECONDARY .. string_format(L["ESTIMATED_TRAVEL_TIME"], timeStr) .. "|r")
    else
        self.frame.timeLabel:SetText(INK_SECONDARY .. "--:--|r")
    end

    -- Replace the whole guidance state, including any arrow for an old target.
    self:ClearRouteGuidance()

    -- Create step labels, with a header where the route reaches a new
    -- continent: the player sees at a glance which part happens where.
    local groups = self:BuildContinentGroups(steps)
    self.currentStepFrame = nil
    if steps and #steps > 0 then
        if self.frame.emptyState then self.frame.emptyState:Hide() end
        if self.frame.scrollFrame then self.frame.scrollFrame:Show() end
        local yOffset = 0
        local groupStarts = {}
        for _, group in ipairs(groups) do groupStarts[group.first] = group end

        for i, step in ipairs(steps) do
            local group = groupStarts[i]
            if group and group.name then
                local header = self:CreateGroupHeader(group, yOffset)
                yOffset = yOffset + header:GetHeight() + 2
            end
            local status = (i < currentStepIndex) and "completed"
                or (i == currentStepIndex) and "current"
                or "upcoming"
            local stepFrame = self:CreateStepLabel(i, step, yOffset, status, i == 1, i == #steps)
            table_insert(self.stepLabels, stepFrame)
            if status == "current" then self.currentStepFrame = stepFrame end
            yOffset = yOffset + (stepFrame:GetHeight() or STEP_HEIGHT)
        end

        -- Update scroll child height
        self.frame.scrollChild:SetHeight(yOffset + PADDING)
    end
    self:UpdateSummaryPanel(result, currentStepIndex, groups)
    if QR.RouteTracker and QR.RouteTracker.isShowing then
        QR.RouteTracker:Update(result, currentStepIndex, groups)
    end

    -- Auto-set waypoint for current actionable step (opt-in, deferred to avoid re-entrant RefreshRoute)
    if QR.db and QR.db.autoWaypoint and result.steps and #result.steps > 0 then
        local stepIdx = self:GetCurrentStepIndex(result.steps)
        local activeStep = result.steps[stepIdx] or result.steps[1]
        local anchor = QR.PathCalculator:SelectStepAnchor(activeStep)
        local navMapID = anchor.mapID
        local navX = anchor.x
        local navY = anchor.y
        local navTitle = anchor.title or "Next step"
        if navMapID and navX and navY then
            local generation = self.routeGeneration
            C_Timer.After(0, function()
                if self.routeGeneration ~= generation or not (QR.db and QR.db.autoWaypoint)
                    or not UI:IsRouteVisible() then return end
                local ok, err = pcall(function()
                    QR.WaypointIntegration:SetTomTomWaypoint(navMapID, navX, navY, navTitle)
                end)
                if not ok then
                    QR:Warn("Auto-waypoint failed: " .. tostring(err))
                end
            end)
        end
    end

    -- Update search text if Wayfinder is tracking it
    if result.waypoint and result.waypoint.title and QR.DestinationSearch and QR.DestinationSearch.SetSearchText then
        QR.DestinationSearch:SetSearchText(result.waypoint.title)
    end
end

--- Build card-style text for a route step (two lines)
-- Line 1: action + destination (e.g. "Portal to Stormwind", "Use [Hearthstone] to Stormwind")
-- Line 2: coordinates + travel time (e.g. "45.2, 63.1 · 3:20")
-- @param step table The step data
-- @return string actionLine The action text for line 1
-- @return string detailLine The detail text for line 2
function UI:BuildStepCardTexts(step)
    local actionLine = ""
    local detailLine = ""
    local dest = step.localizedTo or step.to or L["UNKNOWN"]

    -- Line 1: action + destination
    if step.instructionKey and step.action and step.action ~= "" then
        actionLine = step.action
    elseif step.type == "teleport" and step.teleportID then
        local localizedName, link
        if step.sourceType == "spell" then
            localizedName, link = self:GetLocalizedSpellInfo(step.teleportID)
        else
            localizedName, link = self:GetLocalizedItemInfo(step.teleportID)
        end
        local itemText = link or localizedName or (step.action or L["UNKNOWN"])
        actionLine = string_format(L["ACTION_USE_TELEPORT"], itemText, dest)
    elseif step.type == "teleport" then
        actionLine = string_format(L["ACTION_TELEPORT_TO"], dest)
    elseif step.type == "jump" then
        actionLine = step.action or string_format(L["STEP_JUMP_TO"], dest)
    elseif step.type == "phaseswitch" then
        actionLine = step.action or string_format(L["STEP_CHANGE_PHASE_TO"], dest)
    elseif step.type == "portal" then
        actionLine = string_format(L["ACTION_PORTAL_TO"], dest)
    elseif step.type == "walk" or step.type == "travel" then
        actionLine = string_format(L["ACTION_TRAVEL_TO"], dest)
    elseif step.type == "boat" then
        actionLine = string_format(L["ACTION_BOAT_TO"], dest)
    elseif step.type == "zeppelin" then
        actionLine = string_format(L["ACTION_ZEPPELIN_TO"], dest)
    elseif step.type == "tram" then
        actionLine = string_format(L["ACTION_TRAM_TO"], dest)
    elseif step.type == "flight" then
        actionLine = string_format(L["ACTION_FLY_TO"], dest)
    else
        actionLine = step.action or L["UNKNOWN"]
    end

    -- Add cooldown indication for teleport steps
    if step.type == "teleport" and step.teleportID and QR.CooldownTracker then
        local cdInfo = QR.CooldownTracker:GetCooldown(step.teleportID, step.sourceType)
        if cdInfo and cdInfo.remaining and cdInfo.remaining > 0 then
            local cdStr = QR.CooldownTracker:FormatTime(cdInfo.remaining)
            actionLine = (C.PARCHMENT_COOLDOWN or "|cFF8F1A1A") .. actionLine .. " (" .. L["COOLDOWN_SHORT"] .. ": " .. cdStr .. ")" .. C.R
        end
    end

    -- A multi-choice teleport only opens a destination menu. Tell the player
    -- which option to choose; secure buttons cannot make that choice for them.
    if type(step.choiceText) == "string" and not (issecretvalue and issecretvalue(step.choiceText)) then
        actionLine = actionLine .. " — " .. string_format(L["CHOOSE_DESTINATION"], step.choiceText:gsub("|", "||"))
    end

    -- Line 2: location context + coordinates + travel time
    -- Use nav coordinates (where the player physically walks to)
    local parts = {}
    if type(step.navLabel) == "string" and not (issecretvalue and issecretvalue(step.navLabel)) then
        table_insert(parts, (step.navLabel:gsub("|", "||")))
    end
    local navMapID = step.navMapID or step.destMapID
    if navMapID and C_Map and C_Map.GetMapInfo then
        local mapInfo = C_Map.GetMapInfo(navMapID)
        if mapInfo and mapInfo.name then
            -- The continent now heads the group the row sits in.
            table_insert(parts, mapInfo.name)
        end
    end
    local navX = step.navX or step.destX
    local navY = step.navY or step.destY
    if navX and navY then
        table_insert(parts, string_format("%.1f, %.1f", navX * 100, navY * 100))
    end
    if step.time and QR.CooldownTracker then
        table_insert(parts, QR.CooldownTracker:FormatTime(step.time))
    end
    detailLine = table_concat(parts, "  ·  ")

    return actionLine, detailLine
end

--- Set up the Nav button for a step (creates or reuses, configures click/tooltip)
-- @param stepFrame Frame The step container frame
-- @param step table The step data
-- @return Button navButton The configured Nav button
function UI:SetupStepNavButton(stepFrame, step)
    -- Reuse or create Nav button (28×28 icon, matching step icon style)
    local navButton = stepFrame.navButton
    if not navButton then
        navButton = CreateFrame("Button", nil, stepFrame)
        navButton:SetSize(STEP_ICON_SIZE, STEP_ICON_SIZE)
        -- Nav icon filling the full button
        navButton.iconTexture = navButton:CreateTexture(nil, "ARTWORK")
        navButton.iconTexture:SetAllPoints(navButton)
        if QR.Chrome and QR.Chrome.ApplyVerifiedAtlas then
            QR.Chrome:ApplyVerifiedAtlas(navButton.iconTexture, "Waypoint-MapPin-Tracked", NAV_ICON_PATH, false)
        else
            navButton.iconTexture:SetTexture(NAV_ICON_PATH)
        end
        -- Subtle highlight on hover
        navButton.highlightTexture = navButton:CreateTexture(nil, "HIGHLIGHT")
        navButton.highlightTexture:SetAllPoints(navButton)
        navButton.highlightTexture:SetColorTexture(1, 1, 1, 0.15)
        stepFrame.navButton = navButton
    end
    navButton:ClearAllPoints()
    navButton:SetPoint("TOPRIGHT", stepFrame, "TOPRIGHT", -3, -10)
    local anchor = QR.PathCalculator:SelectStepAnchor(step)
    navButton.stepTo = anchor.title  -- Store navigation title
    navButton.destMapID = anchor.mapID  -- Nav coordinates (from node for portals, next anchor for merged rows)
    navButton.destX = anchor.x
    navButton.destY = anchor.y
    navButton:Show()

    navButton:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        local success, err = pcall(function()
            local nodeName = self.stepTo
            if not nodeName then
                QR:Error(L["NO_DESTINATION"])
                return
            end

            -- First try to use the coordinates stored directly in the step
            local mapID = self.destMapID
            local x = self.destX or 0.5
            local y = self.destY or 0.5

            -- If no direct coordinates, try looking up in graph
            if not mapID then
                local nodeData = nil
                if QR.PathCalculator and QR.PathCalculator.graph and QR.PathCalculator.graph.nodes then
                    nodeData = QR.PathCalculator.graph.nodes[nodeName]
                end
                if nodeData then
                    mapID = nodeData.mapID
                    x = nodeData.x or 0.5
                    y = nodeData.y or 0.5
                end
            end

            if mapID then
                QR.WaypointIntegration:SetTomTomWaypoint(mapID, x, y, nodeName)
            else
                QR:Error(string_format(L["CANNOT_FIND_LOCATION"], nodeName))
            end
        end)
        if not success then
            QR:Error(tostring(err))
        end
    end)

    -- Tooltip for Nav button
    navButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["TOOLTIP_NAV"])
        GameTooltip:Show()
    end)
    navButton:SetScript("OnLeave", GameTooltip_Hide)

    return navButton
end

--- Set up the "Cannot use" button for a step.
-- The player refuses one connection, in one direction, for this session, and
-- the route is recalculated to the same destination without it. Nothing about
-- the character is recorded.
-- @param stepFrame Frame The step container frame
-- @param step table The step data
-- @return Button|nil The button, or nil for a step with no connection to refuse
function UI:SetupStepRejectButton(stepFrame, step)
    local rejectButton = stepFrame.rejectButton
    if #QR.PathCalculator:StepEdgePairs(step) == 0 then
        if rejectButton then rejectButton:Hide() end
        return nil
    end
    if not rejectButton then
        rejectButton = CreateFrame("Button", nil, stepFrame)
        rejectButton:SetSize(STEP_ICON_SIZE, STEP_ICON_SIZE)
        rejectButton.label = rejectButton:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        rejectButton.label:SetPoint("CENTER", rejectButton, "CENTER", 0, 0)
        rejectButton.label:SetText("x")
        rejectButton.highlightTexture = rejectButton:CreateTexture(nil, "HIGHLIGHT")
        rejectButton.highlightTexture:SetAllPoints(rejectButton)
        rejectButton.highlightTexture:SetColorTexture(1, 1, 1, 0.15)
        stepFrame.rejectButton = rejectButton
    end
    rejectButton:ClearAllPoints()
    -- Third slot. The secure Use overlay sits at -33 and is 28 wide, so
    -- anything nearer than -67 shares pixels with it and the click lands on a
    -- protected action instead of on this button.
    rejectButton:SetPoint("TOPRIGHT", stepFrame, "TOPRIGHT", -(2 * STEP_ICON_SIZE + 11), -10)
    -- A merged row spans several hops; refusing it refuses all of them.
    rejectButton.edgePairs = QR.PathCalculator:StepEdgePairs(step)
    -- The destination the row belongs to, taken from the route on screen. Read
    -- from a global instead, it was whatever a background calculation set last.
    local displayed = self.displayedResult and self.displayedResult.waypoint
    rejectButton.destination = displayed
        and { mapID = displayed.mapID, x = displayed.x, y = displayed.y } or nil
    rejectButton.stepLabel = step.navTitle or step.to
    rejectButton:Show()

    rejectButton:SetScript("OnClick", function(self)
        if QR.PlayUISound then QR.PlayUISound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        local refused = 0
        for _, pair in ipairs(self.edgePairs or {}) do
            if QR.PathCalculator:ExcludeEdge(pair.from, pair.to, self.destination) then
                refused = refused + 1
            end
        end
        if refused == 0 then return end
        QR:Print(string_format(L["STEP_REJECT_DONE"], tostring(self.stepLabel)))
        UI:RefreshRoute()
    end)
    rejectButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["STEP_REJECT"])
        GameTooltip:AddLine(L["STEP_REJECT_TT"], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    rejectButton:SetScript("OnLeave", GameTooltip_Hide)
    return rejectButton
end

--- Dim a teleport step whose Use button combat is blocking, and remember it so
-- OnCombatEnd can undim it.
-- @param stepFrame Frame The step container frame
function UI:MarkStepCombatDimmed(stepFrame)
    if not stepFrame or not stepFrame.SetAlpha then
        return
    end
    stepFrame:SetAlpha(COMBAT_DIMMED_ALPHA)
    table_insert(self.combatDimmedSteps, stepFrame)
end

--- Configure a secure "Use" button for a teleport step
-- @param stepFrame Frame The step container frame
-- @param step table The step data
-- @return Button|nil useButton The configured button, or nil if not applicable
function UI:ConfigureStepUseButton(stepFrame, step)
    if not (step.type == "teleport" and step.teleportID and QR.SecureButtons) then
        return nil
    end

    -- Must check InCombatLockdown BEFORE GetButton to avoid wasting pool slots.
    if InCombatLockdown() then
        return nil
    end

    local useButton = QR.SecureButtons:GetButton()
    if not useButton then
        return nil
    end

    -- Configure the secure button based on source type
    local configured = QR.SecureButtons:ConfigureButton(useButton, step.teleportID, step.sourceType, step.teleportData)

    if not configured then
        -- Configuration failed (likely in combat), release button
        QR.SecureButtons:ReleaseButton(useButton)
        return nil
    end

    -- Overlay positioning: keep on UIParent, track stepFrame position
    -- Cannot use SetParent/SetPoint to anchor secure frames to non-secure frames (WoW 11.x restriction)
    useButton:SetSize(STEP_ICON_SIZE, STEP_ICON_SIZE)
    -- Overlay left of Nav button, vertically aligned with nav button (top -10, half icon = 14)
    local navCenterFromTop = 10 + STEP_ICON_SIZE / 2
    QR.SecureButtons:AttachOverlay(useButton, stepFrame, self.frame and self.frame.scrollFrame, -STEP_ICON_SIZE - 5, false, navCenterFromTop)

    -- Hide text label (icon-only button)
    if useButton.text then
        useButton.text:SetText("")
    end

    -- Style as icon button: suppress default button chrome
    if not useButton.styled then
        if useButton.ClearNormalTexture then useButton:ClearNormalTexture() end
        local nt = useButton.GetNormalTexture and useButton:GetNormalTexture()
        if nt then
            if nt.SetTexture then nt:SetTexture(nil) end
            if nt.Hide then nt:Hide() end
        end
        if useButton.SetHighlightTexture then
            useButton:SetHighlightTexture("Interface\\Buttons\\WHITE8x8")
            local ht = useButton.GetHighlightTexture and useButton:GetHighlightTexture()
            if ht and ht.SetVertexColor then ht:SetVertexColor(1, 1, 1, 0.15) end
        end
        if useButton.ClearPushedTexture then useButton:ClearPushedTexture() end
        local pt = useButton.GetPushedTexture and useButton:GetPushedTexture()
        if pt then
            if pt.SetTexture then pt:SetTexture(nil) end
            if pt.Hide then pt:Hide() end
        end
        useButton.styled = true
    end

    -- Icon filling the full button (same size as step icon)
    if not useButton.iconTexture then
        useButton.iconTexture = useButton:CreateTexture(nil, "OVERLAY")
        useButton.iconTexture:SetAllPoints(useButton)
    end

    -- Get and set the item/spell icon
    local iconID = nil
    if step.sourceType == "spell" then
        local spellInfo = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(step.teleportID)
        if spellInfo then
            iconID = spellInfo.iconID
        end
    else
        iconID = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(step.teleportID)
            or GetItemIcon and GetItemIcon(step.teleportID)
    end
    if iconID then
        useButton.iconTexture:SetTexture(iconID)
        QR.CropIcon(useButton.iconTexture)
        useButton.iconTexture:Show()
    else
        local fallbackPath = STEP_ICON_PATHS[step.type] or STEP_ICON_PATHS.teleport
        useButton.iconTexture:SetTexture(fallbackPath)
        QR.CropIcon(useButton.iconTexture)
        useButton.iconTexture:Show()
    end
    if QR.SecureButtons.UpdateCooldown then
        QR.SecureButtons:UpdateCooldown(useButton, step.teleportID, step.sourceType)
    end

    useButton:SetAlpha(1.0)

    -- Set up tooltip
    useButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.sourceType == "spell" then
            GameTooltip:SetSpellByID(self.teleportID)
        else
            GameTooltip:SetItemByID(self.teleportID)
            if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
            if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
        end
        if InCombatLockdown() then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(C.ERROR_RED .. L["CANNOT_USE_IN_COMBAT"] .. C.R)
        end
        if QR.AddEquippableTooltipHint then
            QR.AddEquippableTooltipHint(GameTooltip, self.teleportID)
        end
        GameTooltip:Show()
    end)
    useButton:SetScript("OnLeave", function()
        GameTooltip_Hide()
    end)

    useButton:Show()
    stepFrame.useButton = useButton

    return useButton
end

--- Create a card-style label for a single route step
-- Layout: 28×28 icon left, line 1 (action) + line 2 (destination) right of icon, buttons top-right
-- @param index number The step index
-- @param step table The step data
-- @param yOffset number The vertical offset
-- @param status string "completed", "current", or "upcoming"
-- @return Frame The created step frame
function UI:CreateStepLabel(index, step, yOffset, status, isFirst, isLast)
    local scrollChild = self.frame.scrollChild

    -- Get container frame for the step from pool (or create new)
    local stepFrame = self:GetStepLabelFrame()
    stepFrame:SetParent(scrollChild)
    stepFrame:SetSize(scrollChild:GetWidth(), STEP_HEIGHT)
    stepFrame:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -yOffset)
    stepFrame:Show()

    -- Store teleportID and sourceType in frame for tooltip access
    stepFrame.teleportID = step.teleportID
    stepFrame.sourceType = step.sourceType

    -- Current step: subtle warm gold parchment wash
    local highlight = stepFrame.highlight
    if not highlight then
        highlight = stepFrame:CreateTexture(nil, "BACKGROUND")
        highlight:SetAllPoints(stepFrame)
        highlight:SetColorTexture(0.75, 0.56, 0.14, 0.22)
        stepFrame.highlight = highlight
    end
    highlight:SetShown(status == "current")

    -- Timeline rail through all rows and a node per step
    local rail = stepFrame.rail
    if not rail then
        rail = stepFrame:CreateTexture(nil, "BORDER")
        rail:SetWidth(2)
        stepFrame.rail = rail
        stepFrame.node = stepFrame:CreateTexture(nil, "ARTWORK")
        stepFrame.node:SetSize(9, 9)
    end
    rail:ClearAllPoints()
    rail:SetPoint("TOP", stepFrame, "TOPLEFT", RAIL_X, isFirst and -24 or 0)
    rail:SetPoint("BOTTOM", stepFrame, "BOTTOMLEFT", RAIL_X, 0)
    rail:SetShown(not (isFirst and isLast))
    if isLast and not isFirst then
        rail:ClearAllPoints()
        rail:SetPoint("TOP", stepFrame, "TOPLEFT", RAIL_X, 0)
        rail:SetPoint("BOTTOM", stepFrame, "TOPLEFT", RAIL_X, -24)
    end
    if status == "completed" then
        rail:SetColorTexture(0.18, 0.48, 0.22, 0.9)
        stepFrame.node:SetColorTexture(0.18, 0.48, 0.22, 1)
    elseif status == "current" then
        rail:SetColorTexture(0.76, 0.48, 0.04, 0.95)
        stepFrame.node:SetColorTexture(0.85, 0.56, 0.06, 1)
    else
        rail:SetColorTexture(0.45, 0.38, 0.28, 0.65)
        stepFrame.node:SetColorTexture(0.55, 0.46, 0.35, 0.9)
    end
    stepFrame.node:ClearAllPoints()
    stepFrame.node:SetPoint("CENTER", stepFrame, "TOPLEFT", RAIL_X + 1, -24)
    stepFrame.node:Show()

    -- Step icon (28x28 cropped)
    local iconTexture = stepFrame.iconTexture
    if not iconTexture then
        iconTexture = stepFrame:CreateTexture(nil, "ARTWORK")
        iconTexture:SetSize(STEP_ICON_SIZE, STEP_ICON_SIZE)
        iconTexture:SetPoint("TOPLEFT", stepFrame, "TOPLEFT", 28, -10)
        stepFrame.iconTexture = iconTexture
    end
    local iconPath = STEP_ICON_PATHS[step.type] or STEP_ICON_PATHS.walk
    iconTexture:SetTexture(iconPath)
    QR.CropIcon(iconTexture)
    if status == "completed" then
        iconTexture:SetDesaturated(true)
        iconTexture:SetAlpha(0.6)
    else
        iconTexture:SetDesaturated(false)
        iconTexture:SetAlpha(1.0)
    end
    iconTexture:Show()

    -- Set up Nav button for waypoint navigation
    local navButton = self:SetupStepNavButton(stepFrame, step)

    -- "Cannot use" refuses this connection for the session and replans
    self:SetupStepRejectButton(stepFrame, step)

    -- Configure secure "Use" button for teleport steps
    local useButton = self:ConfigureStepUseButton(stepFrame, step)

    -- Build card text (action line + destination line)
    local actionLine, destLine = self:BuildStepCardTexts(step)

    -- Line 1: step number + action text (right of icon, top-aligned)
    local label1 = stepFrame.label
    if not label1 then
        label1 = stepFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label1:SetJustifyH("LEFT")
        stepFrame.label = label1
    end
    label1:ClearAllPoints()
    local textLeft = STEP_TEXT_LEFT
    -- Reserve pixels from the step frame's right edge so wrapped multi-line
    -- text stays strictly left of Nav (-3), Use (slot 2), and Reject (slot 3).
    local rightReserve = STEP_ICON_SIZE + 10
    if stepFrame.rejectButton and stepFrame.rejectButton:IsShown() then
        rightReserve = 3 * STEP_ICON_SIZE + 16
    elseif useButton then
        rightReserve = 2 * STEP_ICON_SIZE + 14
    end
    label1:SetPoint("TOPLEFT", stepFrame, "TOPLEFT", textLeft, -6)
    label1:SetPoint("TOPRIGHT", stepFrame, "TOPRIGHT", -rightReserve, -6)
    label1:SetWordWrap(true)
    label1:SetTextColor(0.23, 0.13, 0.04, 1)

    -- Apply parchment ink styling to line 1
    local stepPrefix = string_format("%d. ", index)
    if status == "completed" then
        label1:SetText(INK_COMPLETE .. stepPrefix .. actionLine .. "|r")
        stepFrame:SetAlpha(0.6)
    elseif status == "current" then
        label1:SetText(INK_CURRENT .. L["ROUTE_NOW"] .. ":|r " .. INK_PRIMARY .. actionLine .. "|r")
        stepFrame:SetAlpha(1.0)
    else
        label1:SetText(INK_PRIMARY .. stepPrefix .. actionLine .. "|r")
        stepFrame:SetAlpha(1.0)
    end
    label1:Show()

    -- Line 2: destination + travel time (below line 1, muted brown ink)
    local label2 = stepFrame.label2
    if not label2 then
        label2 = stepFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label2:SetJustifyH("LEFT")
        stepFrame.label2 = label2
    end
    label2:ClearAllPoints()
    label2:SetPoint("TOPLEFT", label1, "BOTTOMLEFT", 0, -2)
    label2:SetPoint("TOPRIGHT", label1, "BOTTOMRIGHT", 0, -2)
    label2:SetWordWrap(true)
    label2:SetTextColor(0.28, 0.17, 0.07, 1)

    label2:SetText(INK_SECONDARY .. destLine .. "|r")
    label2:Show()

    -- Dynamic height: grow the step frame if text wraps
    local line1Height = label1:GetStringHeight() or 14
    local line2Height = label2:GetStringHeight() or 12
    local totalTextHeight = line1Height + line2Height + 2 -- 2px gap between lines
    local actualHeight = math_max(STEP_HEIGHT, totalTextHeight + 16) -- 16px total vertical padding
    stepFrame:SetHeight(actualHeight)

    -- Enable mouse for nav button clicks
    stepFrame:EnableMouse(true)

    -- Last, because the progress styling above writes this frame's alpha too:
    -- a teleport step rendered under lockdown gets no Use button, and without
    -- this it looks identical to a step whose teleport is simply unavailable.
    if step.type == "teleport" and step.teleportID
        and not stepFrame.useButton and InCombatLockdown() then
        self:MarkStepCombatDimmed(stepFrame)
    end

    return stepFrame
end

--- Release a step label frame back to the pool
-- @param stepFrame Frame The step frame to release
function UI:ReleaseStepLabelFrame(stepFrame)
    if not stepFrame then return end

    -- Release secure button back to SecureButtons pool
    if stepFrame.useButton and QR.SecureButtons then
        QR.SecureButtons:ReleaseButton(stepFrame.useButton)
        stepFrame.useButton = nil
    end

    -- Hide child elements (but keep them for reuse)
    if stepFrame.label then stepFrame.label:Hide() end
    if stepFrame.label2 then stepFrame.label2:Hide() end
    if stepFrame.iconTexture then stepFrame.iconTexture:Hide() end
    if stepFrame.highlight then stepFrame.highlight:Hide() end
    if stepFrame.rail then stepFrame.rail:Hide() end
    if stepFrame.node then stepFrame.node:Hide() end
    if stepFrame.navButton then
        stepFrame.navButton:Hide()
        stepFrame.navButton:SetScript("OnClick", nil)
        stepFrame.navButton:SetScript("OnEnter", nil)
        stepFrame.navButton:SetScript("OnLeave", nil)
    end
    if stepFrame.rejectButton then
        stepFrame.rejectButton:Hide()
        stepFrame.rejectButton:SetScript("OnClick", nil)
        stepFrame.rejectButton:SetScript("OnEnter", nil)
        stepFrame.rejectButton:SetScript("OnLeave", nil)
        stepFrame.rejectButton.edgePairs = nil
        stepFrame.rejectButton.destination = nil
    end

    -- Clear stored data
    stepFrame.teleportID = nil
    stepFrame.sourceType = nil

    -- A frame dimmed during combat must not come back out of the pool dim.
    stepFrame:SetAlpha(1.0)

    -- Hide and unparent
    stepFrame:Hide()
    stepFrame:SetParent(recycleContainer)
    stepFrame:ClearAllPoints()

    -- Clear scripts to avoid stale references
    stepFrame:SetScript("OnEnter", nil)
    stepFrame:SetScript("OnLeave", nil)

    -- Add to pool
    table_insert(self.stepLabelPool, stepFrame)
end

--- Get a step label frame from the pool or create a new one
-- @return Frame A step label frame
function UI:GetStepLabelFrame()
    local stepFrame = table.remove(self.stepLabelPool)
    if not stepFrame then
        -- Create new frame if pool is empty
        stepFrame = CreateFrame("Frame", nil, nil)
        stepFrame:SetSize(1, STEP_HEIGHT)  -- Width set dynamically in CreateStepLabel
    end
    return stepFrame
end

--- Clear all step labels (releases frames to pool)
function UI:ClearStepLabels()
    self.routeGeneration = (self.routeGeneration or 0) + 1
    for _, stepFrame in ipairs(self.stepLabels) do
        self:ReleaseStepLabelFrame(stepFrame)
    end
    wipe(self.stepLabels)
    wipe(self.combatDimmedSteps)
    self:ClearGroupHeaders()
    self.currentStepFrame = nil
    self:ReleasePanelUseButton()
    if self.frame and self.frame.summaryPanel then self.frame.summaryPanel:Hide() end
    if self.frame and self.frame.scrollChild and self.frame.scrollChild.SetHeight then
        self.frame.scrollChild:SetHeight(1)
    end
    if self.frame and self.frame.scrollFrame and self.frame.scrollFrame.SetVerticalScroll then
        self.frame.scrollFrame:SetVerticalScroll(0)
    end
end

--- Invalidate both the actionable route and navigation owned by QuickRoute.
-- Keep the caller's error/empty-state text rather than replacing it with hints.
function UI:ClearRouteGuidance()
    self:ClearStepLabels()
    if QR.WaypointIntegration then
        QR.WaypointIntegration:ClearTomTomWaypoints()
    end
end

--- Clear the route display to default empty state
function UI:ClearRoute()
    self:ClearRouteGuidance()
    if QR.RouteTracker and QR.RouteTracker.isShowing then
        QR.RouteTracker:ShowMessage(L["SET_WAYPOINT_HINT"])
    end
    if not self.frame then
        return
    end

    self.frame.timeLabel:SetText("")
    self.frame.timeLabel:Hide()
    if self.frame.emptyState then
        self.frame.emptyState:Show()
    end
    if self.frame.scrollFrame then
        self.frame.scrollFrame:Hide()
    end

    if QR.MainFrame and QR.MainFrame.subtitle then
        QR.MainFrame.subtitle:SetText(L["CLICK_CHOOSE_DESTINATION"] or L["TAB_ROUTE"] or "Route")
    end
end

-------------------------------------------------------------------------------
-- Debug Copy Functionality
-------------------------------------------------------------------------------

--- Append player class/faction/map info to debug lines
-- @param lines table The lines table to append to
function UI:AppendPlayerDebugInfo(lines)
    table_insert(lines, "### Player")
    table_insert(lines, "")
    local _, playerClass = UnitClass("player")
    local playerFaction = UnitFactionGroup("player")
    local playerMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local mapInfo = playerMapID and C_Map.GetMapInfo(playerMapID)
    local zoneName = mapInfo and mapInfo.name or "?"
    table_insert(lines, "| | |")
    table_insert(lines, "|---|---|")
    table_insert(lines, "| Class | " .. tostring(playerClass) .. " |")
    table_insert(lines, "| Faction | " .. tostring(playerFaction) .. " |")
    table_insert(lines, "| Current Zone | " .. zoneName .. " (MapID " .. tostring(playerMapID) .. ") |")
    table_insert(lines, "")
end

--- Append waypoint detection info to debug lines
-- @param lines table The lines table to append to
-- @return table|nil waypoint The active waypoint (for use by other debug sections)
function UI:AppendWaypointDebugInfo(lines)
    table_insert(lines, "### Waypoint Detection")
    table_insert(lines, "")
    table_insert(lines, "```")
    local hasUserWP = C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()
    table_insert(lines, "Map Pin: " .. tostring(hasUserWP))

    if hasUserWP then
        local point = C_Map.GetUserWaypoint()
        if point then
            local destMapInfo = point.uiMapID and C_Map.GetMapInfo(point.uiMapID)
            table_insert(lines, string_format("  -> %s (MapID %s) at (%.4f, %.4f)",
                destMapInfo and destMapInfo.name or "?",
                tostring(point.uiMapID),
                point.position and point.position.x or 0,
                point.position and point.position.y or 0))
        end
    end

    -- TomTom
    table_insert(lines, "TomTom: " .. tostring(TomTom ~= nil))
    if TomTom then
        local uid = TomTom.GetClosestWaypoint and TomTom:GetClosestWaypoint()
        table_insert(lines, "  -> Waypoint: " .. tostring(uid) .. " (" .. type(uid) .. ")")
    end

    -- Super-tracked quest
    local questID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    table_insert(lines, "Super-tracked Quest: " .. tostring(questID))
    table_insert(lines, "```")

    -- Final waypoint result
    table_insert(lines, "")
    table_insert(lines, "**Active Waypoint:**")
    local waypoint, source = QR.WaypointIntegration:GetActiveWaypoint()
    if waypoint then
        local destMapInfo = waypoint.mapID and C_Map.GetMapInfo(waypoint.mapID)
        table_insert(lines, string_format("> **%s** (%s) — source: `%s`, MapID %s at (%.4f, %.4f)",
            waypoint.title or "?",
            destMapInfo and destMapInfo.name or "?",
            tostring(source),
            tostring(waypoint.mapID),
            waypoint.x or 0, waypoint.y or 0))
    else
        table_insert(lines, "> None detected")
    end
    table_insert(lines, "")

    return waypoint
end

--- Append available teleports listing to debug lines
-- @param lines table The lines table to append to
function UI:AppendTeleportDebugInfo(lines)
    table_insert(lines, "### Teleports")
    table_insert(lines, "")
    if QR.PlayerInventory then
        -- Count raw inventory
        local rawItems, rawToys, rawSpells = 0, 0, 0
        if QR.PlayerInventory.teleportItems then
            for _ in pairs(QR.PlayerInventory.teleportItems) do rawItems = rawItems + 1 end
        end
        if QR.PlayerInventory.toys then
            for _ in pairs(QR.PlayerInventory.toys) do rawToys = rawToys + 1 end
        end
        if QR.PlayerInventory.spells then
            for _ in pairs(QR.PlayerInventory.spells) do rawSpells = rawSpells + 1 end
        end

        -- List all teleports with full details
        local teleports = QR.PlayerInventory:GetAllTeleports()
        local count = 0
        local teleportLines = {}
        for id, entry in pairs(teleports) do
            count = count + 1
            local cdInfo = "?"
            if QR.CooldownTracker then
                local cdData = QR.CooldownTracker:GetCooldown(id, entry.sourceType)
                if cdData and cdData.remaining and cdData.remaining > 0 then
                    cdInfo = QR.CooldownTracker:FormatTime(cdData.remaining)
                else
                    cdInfo = "Ready"
                end
            end
            local teleportData = entry.data
            if teleportData then
                table_insert(teleportLines, string_format("| %s | %s | %s | %s | %s |",
                    tostring(id),
                    entry.sourceType or "?",
                    teleportData.name or "?",
                    teleportData.destination or "?",
                    cdInfo))
            else
                table_insert(teleportLines, string_format("| %s | %s | (no data) | - | %s |",
                    tostring(id), entry.sourceType or "?", cdInfo))
            end
        end

        table_insert(lines, string_format("**%d** teleports (%d items, %d toys, %d spells)", count, rawItems, rawToys, rawSpells))
        table_insert(lines, "")

        if count > 0 then
            table_insert(lines, "<details>")
            table_insert(lines, "<summary>Teleport list</summary>")
            table_insert(lines, "")
            table_insert(lines, "| ID | Source | Name | Destination | Cooldown |")
            table_insert(lines, "|---|---|---|---|---|")
            for _, line in ipairs(teleportLines) do
                table_insert(lines, line)
            end
            table_insert(lines, "")
            table_insert(lines, "</details>")
        end
    else
        table_insert(lines, "PlayerInventory module not loaded")
    end
    table_insert(lines, "")
end

--- Append available portals info to debug lines
-- @param lines table The lines table to append to
function UI:AppendPortalDebugInfo(lines)
    table_insert(lines, "### Portals")
    table_insert(lines, "")
    if QR.GetAvailablePortals then
        local portals = QR:GetAvailablePortals()
        if portals.hubs then
            local hubCount = 0
            table_insert(lines, "```")
            for hubName, hubData in pairs(portals.hubs) do
                hubCount = hubCount + 1
                table_insert(lines, string_format("Hub: %s (MapID %s) - %d portals",
                    hubName, tostring(hubData.mapID), #hubData.portals))
            end
            table_insert(lines, string_format("Total: %d hubs, %d standalone",
                hubCount, portals.standalone and #portals.standalone or 0))
            table_insert(lines, "```")
        end
    else
        table_insert(lines, "`GetAvailablePortals` not available")
    end
    table_insert(lines, "")
end

--- Append graph info and path calculation to debug lines
-- @param lines table The lines table to append to
-- @param waypoint table|nil The active waypoint
function UI:AppendPathDebugInfo(lines, waypoint)
    table_insert(lines, "### Path Calculation")
    table_insert(lines, "")
    if waypoint then
        if QR.PathCalculator then
            local graphBuilt = QR.PathCalculator.graph ~= nil
            if not graphBuilt then
                table_insert(lines, "> Graph not yet built (run Refresh)")
                table_insert(lines, "")
                return
            end

            -- Count nodes/edges
            local nodeCount = 0
            for _ in pairs(QR.PathCalculator.graph.nodes or {}) do
                nodeCount = nodeCount + 1
            end
            local edgeCount = 0
            for _, edges in pairs(QR.PathCalculator.graph.edges or {}) do
                for _ in pairs(edges) do edgeCount = edgeCount + 1 end
            end
            table_insert(lines, string_format("Graph: %d nodes, %d edges", nodeCount, edgeCount))
            table_insert(lines, "")

            local success, result = pcall(function()
                return QR.PathCalculator:CalculatePath(waypoint.mapID, waypoint.x, waypoint.y)
            end)

            if not success then
                table_insert(lines, "**ERROR:** `" .. tostring(result) .. "`")
            elseif result then
                local timeStr = QR.CooldownTracker and QR.CooldownTracker:FormatTime(result.totalTime) or tostring(result.totalTime)
                table_insert(lines, string_format("**Route found** — %s (%d steps)",
                    timeStr, result.steps and #result.steps or 0))
                table_insert(lines, "")
                table_insert(lines, "```")
                if result.steps then
                    for i, step in ipairs(result.steps) do
                        local stepTime = step.time and QR.CooldownTracker and QR.CooldownTracker:FormatTime(step.time) or "?"
                        table_insert(lines, string_format("%d. [%s] %s (%s)",
                            i, step.type or "?", step.action or "?", stepTime))
                    end
                end
                table_insert(lines, "```")
            else
                table_insert(lines, "> No path found — destination may not be reachable with current teleports")
            end
        else
            table_insert(lines, "`PathCalculator` not loaded")
        end
    else
        table_insert(lines, "> No waypoint set — path calculation skipped")
    end
    table_insert(lines, "")
end

--- Append cooldown status to debug lines
-- @param lines table The lines table to append to
function UI:AppendCooldownDebugInfo(lines)
    table_insert(lines, "### Cooldowns")
    table_insert(lines, "")
    if QR.CooldownTracker then
        local ready = QR.CooldownTracker:GetReadyTeleports()
        local readyCount = 0
        for _ in pairs(ready) do readyCount = readyCount + 1 end
        table_insert(lines, "Ready teleports: **" .. readyCount .. "**")
    else
        table_insert(lines, "`CooldownTracker` not loaded")
    end
    table_insert(lines, "")
end

--- Append DungeonData status to debug lines
-- @param lines table The lines table to append to
function UI:AppendDungeonDataDebugInfo(lines)
    local DD = QR.DungeonData
    if not DD then return end

    table_insert(lines, "### Dungeon Data")
    table_insert(lines, "")

    -- Check which zones are reachable in the pathfinding graph
    local reachableZones = {}
    if QR.ZoneAdjacencies then
        for zoneID, adjs in pairs(QR.ZoneAdjacencies) do
            reachableZones[zoneID] = true
            for _, adj in ipairs(adjs) do
                reachableZones[adj.zone] = true
            end
        end
    end
    if QR.StandalonePortals then
        for _, p in ipairs(QR.StandalonePortals) do
            if p.from and p.from.mapID then reachableZones[p.from.mapID] = true end
            if p.to and p.to.mapID then reachableZones[p.to.mapID] = true end
        end
    end

    local total, withCoords, routable, dungeons, raids = 0, 0, 0, 0, 0
    local missingList = {}
    local unreachableList = {}
    for id, inst in pairs(DD.instances) do
        total = total + 1
        local hasCoords = inst.x and inst.y and inst.zoneMapID
        if hasCoords then
            withCoords = withCoords + 1
            if reachableZones[inst.zoneMapID] then
                routable = routable + 1
            else
                table_insert(unreachableList, { id = id, name = inst.name or "?", tier = inst.tier, zoneMapID = inst.zoneMapID })
            end
        else
            table_insert(missingList, { id = id, name = inst.name or "?", tier = inst.tier })
        end
        if inst.isRaid then raids = raids + 1 else dungeons = dungeons + 1 end
    end

    table_insert(lines, string_format("**%d** instances (%d dungeons, %d raids), **%d** with coordinates, **%d** routable",
        total, dungeons, raids, withCoords, routable))
    if #missingList > 0 then
        table_insert(lines, string_format("Missing coords: **%d**, unreachable zones: **%d**", #missingList, #unreachableList))
    elseif #unreachableList > 0 then
        table_insert(lines, string_format("Unreachable zones: **%d**", #unreachableList))
    end
    table_insert(lines, "")

    if #unreachableList > 0 then
        table_sort(unreachableList, function(a, b)
            if (a.tier or 0) ~= (b.tier or 0) then return (a.tier or 0) > (b.tier or 0) end
            return (a.name or "") < (b.name or "")
        end)
        table_insert(lines, "<details>")
        table_insert(lines, "<summary>Unreachable instances (" .. #unreachableList .. ") — zone not in pathfinding graph</summary>")
        table_insert(lines, "")
        table_insert(lines, "| ID | Name | Zone MapID | Tier |")
        table_insert(lines, "|---|---|---|---|")
        for _, m in ipairs(unreachableList) do
            local tierName = DD.tierNames and DD.tierNames[m.tier] or tostring(m.tier or "?")
            table_insert(lines, string_format("| %d | %s | %d | %s |", m.id, m.name, m.zoneMapID or 0, tierName))
        end
        table_insert(lines, "")
        table_insert(lines, "</details>")
    end

    if #missingList > 0 then
        table_sort(missingList, function(a, b)
            if (a.tier or 0) ~= (b.tier or 0) then return (a.tier or 0) > (b.tier or 0) end
            return (a.name or "") < (b.name or "")
        end)
        table_insert(lines, "<details>")
        table_insert(lines, "<summary>Instances missing coordinates (" .. #missingList .. ")</summary>")
        table_insert(lines, "")
        table_insert(lines, "| ID | Name | Tier |")
        table_insert(lines, "|---|---|---|")
        for _, m in ipairs(missingList) do
            local tierName = DD.tierNames and DD.tierNames[m.tier] or tostring(m.tier or "?")
            table_insert(lines, string_format("| %d | %s | %s |", m.id, m.name, tierName))
        end
        table_insert(lines, "")
        table_insert(lines, "</details>")
    end
    table_insert(lines, "")
end

--- Append zone adjacency info to debug lines
-- @param lines table The lines table to append to
-- @param waypoint table|nil The active waypoint
function UI:AppendZoneDebugInfo(lines, waypoint)
    table_insert(lines, "### Zone & Adjacency")
    table_insert(lines, "")
    if waypoint and waypoint.mapID then
        local destContinent = QR.GetContinentForZone and QR.GetContinentForZone(waypoint.mapID)
        local contName = "?"
        if destContinent and QR.Continents and QR.Continents[destContinent] then
            contName = QR.Continents[destContinent].name or destContinent
        end
        table_insert(lines, "Destination continent: **" .. contName .. "** (`" .. tostring(destContinent) .. "`)")

        -- Adjacent zones for destination
        local adjacent = QR.GetAdjacentZones and QR.GetAdjacentZones(waypoint.mapID) or {}
        if #adjacent > 0 then
            table_insert(lines, "")
            table_insert(lines, "Adjacent zones: " .. #adjacent)
            table_insert(lines, "```")
            for i, adj in ipairs(adjacent) do
                if i <= 8 then
                    local adjInfo = C_Map.GetMapInfo(adj.zone)
                    table_insert(lines, string_format("  %s (MapID %d) - %ds", adjInfo and adjInfo.name or "?", adj.zone, adj.travelTime))
                end
            end
            if #adjacent > 8 then
                table_insert(lines, "  ... and " .. (#adjacent - 8) .. " more")
            end
            table_insert(lines, "```")
        else
            table_insert(lines, "Adjacent zones: 0")
        end
    else
        table_insert(lines, "> No waypoint — zone info skipped")
    end
    table_insert(lines, "")
end

--- Append module status to debug lines
-- @param lines table The lines table to append to
function UI:AppendModuleDebugInfo(lines)
    table_insert(lines, "<details>")
    table_insert(lines, "<summary>Module & API Status</summary>")
    table_insert(lines, "")
    local modules = {
        "Graph", "PathCalculator", "PlayerInventory", "CooldownTracker",
        "WaypointIntegration", "SecureButtons", "TeleportPanel", "UI",
        "TeleportItemsData", "ClassTeleportSpells", "MageTeleports", "PortalHubs",
    }
    local funcs = { "GetContinentForZone", "GetAdjacentZones" }
    table_insert(lines, "| Module | Loaded |")
    table_insert(lines, "|---|---|")
    for _, m in ipairs(modules) do
        local ok = QR[m] ~= nil and "Yes" or "No"
        table_insert(lines, "| " .. m .. " | " .. ok .. " |")
    end
    for _, f in ipairs(funcs) do
        local ok = QR[f] ~= nil and "Yes" or "No"
        table_insert(lines, "| " .. f .. "() | " .. ok .. " |")
    end
    table_insert(lines, "")
end

--- Append WoW API availability to debug lines
-- @param lines table The lines table to append to
function UI:AppendAPIDebugInfo(lines)
    local apis = {
        { "C_Map.GetBestMapForUnit",     C_Map and C_Map.GetBestMapForUnit },
        { "C_Map.HasUserWaypoint",       C_Map and C_Map.HasUserWaypoint },
        { "C_Map.SetUserWaypoint",       C_Map and C_Map.SetUserWaypoint },
        { "C_SuperTrack",                C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID },
        { "C_QuestLog.GetNextWaypointForMap", C_QuestLog and C_QuestLog.GetNextWaypointForMap },
        { "C_Spell.GetSpellInfo",        C_Spell and C_Spell.GetSpellInfo },
        { "UiMapPoint",                  UiMapPoint and UiMapPoint.CreateFromCoordinates },
        { "C_Item.GetItemInfo",          C_Item and C_Item.GetItemInfo },
        { "C_Item.GetItemIconByID",      C_Item and C_Item.GetItemIconByID },
        { "C_Spell.GetSpellTexture",     C_Spell and C_Spell.GetSpellTexture },
        { "C_Spell.GetSpellCooldown",    C_Spell and C_Spell.GetSpellCooldown },
        { "C_QuestLog.GetLogIndexForQuestID", C_QuestLog and C_QuestLog.GetLogIndexForQuestID },
        { "PlayerHasToy",               PlayerHasToy },
        { "IsSpellKnown",               IsSpellKnown },
    }
    local missing = {}
    for _, api in ipairs(apis) do
        if not api[2] then table_insert(missing, api[1]) end
    end
    if #missing > 0 then
        table_insert(lines, "**Missing APIs:** " .. table_concat(missing, ", "))
    else
        table_insert(lines, "All required WoW APIs available.")
    end
    table_insert(lines, "")
end

--- Append SecureButtons pool status to debug lines
-- @param lines table The lines table to append to
function UI:AppendSecureButtonDebugInfo(lines)
    if QR.SecureButtons then
        local inUse = 0
        local total = #(QR.SecureButtons.pool or {})
        for _, btn in ipairs(QR.SecureButtons.pool or {}) do
            if btn.inUse then inUse = inUse + 1 end
        end
        table_insert(lines, string_format("SecureButtons: %d/%d in use, combat=%s",
            inUse, total, tostring(InCombatLockdown())))
    end
end

--- Append TeleportPanel status to debug lines
-- @param lines table The lines table to append to
function UI:AppendPanelDebugInfo(lines)
    if QR.TeleportPanel then
        table_insert(lines, string_format("TeleportPanel: filter=%s, rows=%d, sorted=%d",
            tostring(QR.TeleportPanel.currentFilter),
            #(QR.TeleportPanel.rowPool or {}),
            #(QR.TeleportPanel.sortedTeleports or {})))
    end
end

--- Append localization check to debug lines
-- @param lines table The lines table to append to
function UI:AppendLocalizationCheckDebugInfo(lines)
    -- Compact locale line (already in header as Locale)
end

--- Append cache status to debug lines
-- @param lines table The lines table to append to
function UI:AppendCacheDebugInfo(lines)
    local itemCacheCount = 0
    for _ in pairs(self.itemInfoCache or {}) do itemCacheCount = itemCacheCount + 1 end
    local spellCacheCount = 0
    for _ in pairs(self.spellInfoCache or {}) do spellCacheCount = spellCacheCount + 1 end
    table_insert(lines, string_format("Cache: %d/%d items, %d/%d spells",
        itemCacheCount, CACHE_MAX_SIZE, spellCacheCount, CACHE_MAX_SIZE))
end

--- Append debug log entries to debug lines
-- @param lines table The lines table to append to
function UI:AppendLogDebugInfo(lines)
    local logEntries = QR.GetLogEntries and QR:GetLogEntries() or {}
    -- Only show WARN/ERROR entries + last 10 entries
    local errors = {}
    for _, entry in ipairs(logEntries) do
        if entry.level == "ERROR" or entry.level == "WARN" then
            table_insert(errors, entry)
        end
    end

    if #errors > 0 then
        table_insert(lines, "### Errors & Warnings")
        table_insert(lines, "")
        table_insert(lines, "```")
        local startIdx = math_max(1, #errors - 19)
        for i = startIdx, #errors do
            local entry = errors[i]
            table_insert(lines, string_format("[%s] %s: %s",
                entry.time or "?", entry.level or "?", entry.msg or ""))
        end
        table_insert(lines, "```")
        table_insert(lines, "")
    end

    if #logEntries > 0 then
        table_insert(lines, "<details>")
        table_insert(lines, "<summary>Recent log (" .. #logEntries .. " entries)</summary>")
        table_insert(lines, "")
        table_insert(lines, "```")
        local startIdx = math_max(1, #logEntries - 29)
        for i = startIdx, #logEntries do
            local entry = logEntries[i]
            table_insert(lines, string_format("[%s] %s: %s",
                entry.time or "?", entry.level or "?", entry.msg or ""))
        end
        table_insert(lines, "```")
        table_insert(lines, "")
        table_insert(lines, "</details>")
    end
    table_insert(lines, "")
end

--- Generate debug info string (markdown-formatted for GitHub issue pasting)
function UI:GenerateDebugInfo()
    local lines = {}

    -- Header with key system info
    local wowVersion, wowBuild, _, tocVersion = GetBuildInfo()
    table_insert(lines, "## QuickRoute Debug Info")
    table_insert(lines, "")
    table_insert(lines, "| | |")
    table_insert(lines, "|---|---|")
    table_insert(lines, "| QuickRoute | v" .. (QR.version or "?") .. " |")
    table_insert(lines, "| WoW | " .. tostring(wowVersion) .. " (build " .. tostring(wowBuild) .. ", TOC " .. tostring(tocVersion) .. ") |")
    table_insert(lines, "| Data set | " .. (QR.IsForever and "WoW Forever" or "Retail") .. " |")
    table_insert(lines, "| Locale | " .. tostring(GetLocale()) .. " |")
    table_insert(lines, "| Date | " .. date("%Y-%m-%d %H:%M:%S") .. " |")
    table_insert(lines, "")

    self:AppendPlayerDebugInfo(lines)
    local waypoint = self:AppendWaypointDebugInfo(lines)
    self:AppendTeleportDebugInfo(lines)
    self:AppendPortalDebugInfo(lines)
    self:AppendPathDebugInfo(lines, waypoint)
    self:AppendCooldownDebugInfo(lines)
    self:AppendDungeonDataDebugInfo(lines)
    self:AppendZoneDebugInfo(lines, waypoint)
    self:AppendModuleDebugInfo(lines)
    self:AppendAPIDebugInfo(lines)
    self:AppendSecureButtonDebugInfo(lines)
    self:AppendPanelDebugInfo(lines)
    self:AppendLocalizationCheckDebugInfo(lines)
    self:AppendCacheDebugInfo(lines)
    table_insert(lines, "")
    table_insert(lines, "</details>")
    table_insert(lines, "")
    self:AppendLogDebugInfo(lines)

    return table_concat(lines, "\n")
end

--- Copy debug info to clipboard via EditBox popup
function UI:CopyDebugToClipboard()
    local success, debugInfo = pcall(function()
        return self:GenerateDebugInfo()
    end)

    if not success then
        debugInfo = "ERROR generating debug info:\n" .. tostring(debugInfo)
        QR:Error(tostring(debugInfo))
    end

    -- Create or reuse popup frame
    if not self.copyFrame then
        local copyTmpl = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
        local f = CreateFrame("Frame", "QuickRouteCopyFrame", UIParent, copyTmpl)
        f:SetSize(450, 350)
        f:SetPoint("CENTER")
        if f.SetBackdrop then
            f:SetBackdrop({
                bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 16,
                insets = { left = 4, right = 4, top = 4, bottom = 4 }
            })
            f:SetBackdropColor(0.08, 0.08, 0.1, 0.95)
        else
            local cBg = f:CreateTexture(nil, "BACKGROUND")
            cBg:SetAllPoints()
            cBg:SetColorTexture(0.08, 0.08, 0.1, 0.95)
        end
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetFrameStrata("DIALOG")

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOP", 0, -15)
        title:SetText(L["COPY_DEBUG_TITLE"])

        local scrollFrame = CreateFrame("ScrollFrame", "QRCopyScrollFrame", f, "UIPanelScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", 15, -40)
        scrollFrame:SetPoint("BOTTOMRIGHT", -25, 45)
        QR.SkinScrollBar(scrollFrame)

        local editBox = CreateFrame("EditBox", nil, scrollFrame)
        editBox:SetMultiLine(true)
        editBox:SetFontObject(GameFontHighlightSmall)
        editBox:SetWidth(380)
        editBox:SetAutoFocus(false)
        editBox:SetScript("OnEscapePressed", function() f:Hide() end)
        scrollFrame:SetScrollChild(editBox)
        f.editBox = editBox

        local closeBtn = QR.CreateModernButton(f, 80, 22)
        closeBtn:SetPoint("BOTTOM", 0, 12)
        closeBtn:SetText(L["CLOSE"])
        closeBtn:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE)
            f:Hide()
        end)

        table_insert(UISpecialFrames, "QuickRouteCopyFrame")
        self.copyFrame = f
    end

    self.copyFrame.editBox:SetText(debugInfo)
    self.copyFrame:Show()
    self.copyFrame.editBox:HighlightText()
    self.copyFrame.editBox:SetFocus()
end

--- Generate zone-specific debug info for pathfinding (markdown-formatted)
-- @return string Debug info text
function UI:GenerateZoneDebugInfo()
    local lines = {}
    table_insert(lines, "## QuickRoute Zone/Path Debug")
    table_insert(lines, "")
    table_insert(lines, "*" .. date("%Y-%m-%d %H:%M:%S") .. "*")
    table_insert(lines, "")

    -- Get waypoint
    local waypoint = QR.WaypointIntegration and QR.WaypointIntegration:GetActiveWaypoint()
    local destMapID = waypoint and waypoint.mapID

    if not destMapID then
        table_insert(lines, "> No waypoint set — using current map")
        table_insert(lines, "")
        destMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    end

    local mapInfo = destMapID and C_Map.GetMapInfo(destMapID)
    table_insert(lines, string_format("**Target:** %s (MapID %d)", mapInfo and mapInfo.name or "unknown", destMapID or 0))
    table_insert(lines, "")

    -- Continent info
    table_insert(lines, "### Continent & Adjacency")
    table_insert(lines, "")
    local continent = QR.GetContinentForZone and QR.GetContinentForZone(destMapID)

    if continent and QR.Continents and QR.Continents[continent] then
        local contData = QR.Continents[continent]
        table_insert(lines, string_format("Continent: **%s** (`%s`), hub MapID %s, %d zones",
            tostring(contData.name), tostring(continent),
            tostring(contData.hub), contData.zones and #contData.zones or 0))
    else
        table_insert(lines, "**ERROR:** Continent data not found for MapID " .. tostring(destMapID))
        if QR.Continents then
            for contKey, contData in pairs(QR.Continents) do
                for _, zoneID in ipairs(contData.zones or {}) do
                    if zoneID == destMapID then
                        table_insert(lines, "> Found in `" .. contKey .. "` but lookup failed!")
                    end
                end
            end
        end
    end
    table_insert(lines, "")

    -- Adjacent zones
    local adjacent = QR.GetAdjacentZones and QR.GetAdjacentZones(destMapID) or {}
    if #adjacent > 0 then
        table_insert(lines, "**Adjacent zones:** " .. #adjacent)
        table_insert(lines, "```")
        for _, adj in ipairs(adjacent) do
            local adjMapInfo = C_Map.GetMapInfo(adj.zone)
            table_insert(lines, string_format("  %s (MapID %d) - %ds",
                adjMapInfo and adjMapInfo.name or "?", adj.zone, adj.travelTime))
        end
        table_insert(lines, "```")
    else
        table_insert(lines, "**Adjacent zones:** none (check ZoneAdjacencies)")
    end
    table_insert(lines, "")

    -- Graph nodes on same continent
    table_insert(lines, "### Graph Nodes on Continent")
    table_insert(lines, "")
    if QR.PathCalculator then
        if not QR.PathCalculator.graph then
            table_insert(lines, "> Graph not built yet — click Refresh")
        else
            local sameContinent = {}
            local adjacentNodeFound = false
            for nodeName, nodeData in pairs(QR.PathCalculator.graph.nodes or {}) do
                if nodeData.mapID then
                    local nodeContinent = QR.GetContinentForZone and QR.GetContinentForZone(nodeData.mapID)
                    if nodeContinent == continent then
                        local adjInfo = ""
                        for _, adj in ipairs(adjacent) do
                            if nodeData.mapID == adj.zone then
                                adjInfo = " **[ADJACENT]**"
                                adjacentNodeFound = true
                            end
                        end
                        table_insert(sameContinent, string_format("- %s (MapID %d)%s", nodeName, nodeData.mapID, adjInfo))
                    end
                end
            end
            table_insert(lines, "Nodes: **" .. #sameContinent .. "**")
            if #sameContinent > 0 then
                table_insert(lines, "")
                for _, name in ipairs(sameContinent) do
                    table_insert(lines, name)
                end
            end

            if not adjacentNodeFound and #adjacent > 0 then
                table_insert(lines, "")
                table_insert(lines, "> **WARNING:** No graph nodes in adjacent zones! Destination cannot be connected via adjacency.")
            end
        end
    else
        table_insert(lines, "`PathCalculator` not loaded")
    end
    table_insert(lines, "")

    -- Test path calculation
    table_insert(lines, "### Path Calculation Test")
    table_insert(lines, "")
    if waypoint and QR.PathCalculator then
        local oldDebug = QR.debugMode
        local oldGraphDirty = QR.PathCalculator.graphDirty
        QR.debugMode = true
        QR.PathCalculator.graphDirty = true
        QR.PathCalculator.dirtyReason = "ui"

        local success, result = pcall(function()
            return QR.PathCalculator:CalculatePath(waypoint.mapID, waypoint.x, waypoint.y)
        end)

        QR.debugMode = oldDebug
        QR.PathCalculator.graphDirty = oldGraphDirty

        if not success then
            table_insert(lines, "**ERROR:** `" .. tostring(result) .. "`")
        elseif result then
            table_insert(lines, string_format("**Path found** — %ss total", tostring(result.totalTime)))
            table_insert(lines, "")
            table_insert(lines, "```")
            for i, step in ipairs(result.steps or {}) do
                table_insert(lines, string_format("%d. [%s] %s", i, step.type or "?", step.action or "?"))
            end
            table_insert(lines, "```")
        else
            table_insert(lines, "> **No path found**")
            table_insert(lines, ">")
            table_insert(lines, "> Possible reasons: no portal to this continent, no adjacent zone nodes, missing ZoneAdjacency data")
        end
    else
        table_insert(lines, "> Skipped — no waypoint or PathCalculator")
    end

    return table_concat(lines, "\n")
end

--- Copy zone debug info to clipboard
function UI:CopyZoneDebugToClipboard()
    local success, debugInfo = pcall(function()
        return self:GenerateZoneDebugInfo()
    end)

    if not success then
        debugInfo = "ERROR generating zone debug info:\n" .. tostring(debugInfo)
    end

    -- Reuse the same copy frame
    if not self.copyFrame then
        self:CopyDebugToClipboard()  -- This creates the frame
        self.copyFrame:Hide()
    end

    self.copyFrame.editBox:SetText(debugInfo)
    self.copyFrame:Show()
    self.copyFrame.editBox:HighlightText()
    self.copyFrame.editBox:SetFocus()
end

-------------------------------------------------------------------------------
-- Combat State Handling
-------------------------------------------------------------------------------

--- Called when combat ends (PLAYER_REGEN_ENABLED)
-- Re-renders the route so its Use buttons come back. ConfigureStepUseButton
-- refuses to take a secure button under lockdown, so a route rendered during a
-- fight -- the window opened with /qr mid-combat, or a waypoint changed while
-- it was open -- has none, and nothing else rebuilds it: MainFrame only
-- restores a window that combat itself hid. TeleportPanel covers its own tab
-- through SecureButtons:RegisterCombatEndCallback; this is the route tab.
function UI:OnCombatEnd()
    -- Undimming is a re-render rather than SetAlpha(1.0): the progress styling
    -- writes this same alpha -- 0.6 for a completed step -- so forcing 1.0
    -- would erase that. The refresh below reapplies both, and frames are reset
    -- to full alpha when they return to the pool.
    --
    -- No separate "was anything dimmed" branch: a dimmed step is by definition
    -- a teleport step without a Use button, which is exactly what the loop
    -- below looks for. Removing such a branch changed no test, which is how it
    -- was found to be redundant rather than protective.
    wipe(self.combatDimmedSteps)

    if not UI:IsRouteVisible() then
        return
    end

    -- Only when a teleport step is actually missing its button. MainFrame's
    -- callback is registered before this one and restores a window that combat
    -- hid, which rebuilds the tab already -- refreshing unconditionally ran
    -- pathfinding twice and released and re-acquired every secure button in
    -- the same frame. teleportID is set on the step whether or not the button
    -- could be taken, so its presence without a useButton is exactly the
    -- rendered-under-lockdown case.
    for _, stepFrame in ipairs(self.stepLabels) do
        if stepFrame.teleportID and not stepFrame.useButton then
            self:RefreshRoute()
            return
        end
    end
end

-------------------------------------------------------------------------------
-- Initialization
-------------------------------------------------------------------------------

--- Initialize the UI module
function UI:Initialize()
    if self.initialized then
        return
    end
    self.initialized = true

    -- Clear stale destination lock from previous session
    if QR.db then
        QR.db.destinationLocked = false
    end

    -- Create content inside MainFrame's route content area
    if QR.MainFrame then
        local contentFrame = QR.MainFrame:GetContentFrame("route")
        if contentFrame then
            self:CreateContent(contentFrame)
        end
    end

    -- Combat callback: re-enable Use buttons when combat ends
    QR:RegisterCombatCallback(
        nil,  -- enter combat handled by MainFrame
        function()  -- leave combat
            UI:OnCombatEnd()
        end
    )

    -- Event frame for zone-change auto-refresh (non-combat events)
    self.eventFrame = CreateFrame("Frame")
    self.eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    self.eventFrame:SetScript("OnEvent", function(_, event)
        if event == "ZONE_CHANGED_NEW_AREA" then
            if UI:IsRouteVisible() and not UI.isCalculating and not InCombatLockdown() then
                UI:RefreshRoute()
            end
        end
    end)

    QR:Debug("UI initialized")
end

-------------------------------------------------------------------------------
-- Slash Commands
-------------------------------------------------------------------------------

local function HandleDevCommand(sub)
    local subLower = sub:lower():trim()
    if subLower == "debug" then
        QR.debugMode = not QR.debugMode
        QR:Print(QR.debugMode and L["DEBUG_MODE_ENABLED"] or L["DEBUG_MODE_DISABLED"])
    elseif subLower:match("^priority") then
        local newPriority = subLower:match("priority%s+(%S+)")
        if newPriority and (newPriority == "mappin" or newPriority == "quest" or newPriority == "tomtom") then
            QR.db.waypointPriority = newPriority
            QR:Print(string_format(L["PRIORITY_SET_TO"] or "Waypoint priority set to '%s'", newPriority))
            if UI:IsRouteVisible() then UI:RefreshRoute() end
        else
            QR:Print(L["PRIORITY_USAGE"] or "Usage: /qr dev priority mappin|quest|tomtom")
        end
    elseif subLower == "autowaypoint" or subLower == "autowp" then
        QR.db.autoWaypoint = not QR.db.autoWaypoint
        print("|cFF00FF00QuickRoute|r: " .. L["AUTO_WAYPOINT_TOGGLE"]
            .. (QR.db.autoWaypoint and L["AUTO_WAYPOINT_ON"] or L["AUTO_WAYPOINT_OFF"]))
    elseif subLower == "zone" then
        UI:CopyZoneDebugToClipboard()
    elseif subLower == "copy" then
        UI:CopyDebugToClipboard()
    else
        print("|cFF00FF00QuickRoute dev|r: debug | priority mappin/quest/tomtom | autowaypoint | zone | copy")
    end
end

SLASH_QR1 = "/qr"
SLASH_QR2 = "/quickroute"
SlashCmdList["QR"] = function(msg)
    local raw = msg and msg:trim() or ""
    local cmd = raw:lower()

    if not QR.db then QR:Error("Not initialized yet"); return end

    if cmd == "show" then
        if QR.MainFrame then QR.MainFrame:Show("route", "slash-qr-show") end
    elseif cmd == "hide" then
        if QR.MainFrame then QR.MainFrame:Hide("slash-qr-hide") end
        if QR.RouteTracker and QR.RouteTracker.isShowing then QR.RouteTracker:Hide() end
    elseif cmd == "atlas" or cmd == "teleports" or cmd == "tp" then
        if QR.TeleportPanel then QR.TeleportPanel:Toggle("slash-atlas") end
    elseif cmd == "compact" or cmd == "strip" then
        if QR.RouteTracker then QR.RouteTracker:SwitchToCompact() end
    elseif cmd == "window" or cmd == "drawer" then
        if QR.RouteTracker then QR.RouteTracker:SwitchToWindow() end
    elseif cmd == "to" or cmd:match("^to%s") then
        local query = raw:match("^%S+%s*(.-)%s*$") or ""
        if QR.DestinationSearch and QR.DestinationSearch.ShowWithQuery then
            QR.DestinationSearch:ShowWithQuery(query)
        elseif QR.DestinationSearch and QR.DestinationSearch.Show then
            QR.DestinationSearch:Show()
        end
    elseif cmd == "dev" or cmd:match("^dev%s") then
        local sub = raw:match("^%S+%s*(.-)%s*$") or ""
        HandleDevCommand(sub)
    elseif cmd == "debug" or cmd:match("^priority") or cmd == "autowaypoint" or cmd == "autowp" then
        HandleDevCommand(raw)
    elseif cmd == "settings" or cmd == "options" or cmd == "config" then
        if QR.SettingsPanel then QR.SettingsPanel:Open() end
    elseif cmd == "minimap" then
        QR.db.showMinimap = not QR.db.showMinimap
        if QR.MinimapButton then QR.MinimapButton:ApplyVisibility() end
        QR:Print(QR.db.showMinimap and (L["MINIMAP_SHOWN"] or "Minimap button shown") or (L["MINIMAP_HIDDEN"] or "Minimap button hidden"))
    elseif cmd == "currency" or cmd:match("^currency%s") then
        if QR.ServiceRouter and QR.ServiceRouter.RouteToCurrency then
            local query = raw:match("^%S+%s*(.-)%s*$") or ""
            QR.ServiceRouter:RouteToCurrency(query)
        end
    elseif cmd == "phases" then
        if QR.PhasePanel then QR.PhasePanel:Show() end
    elseif cmd == "quest" or cmd:match("^quest%s") then
        local questID, role = cmd:match("^quest%s+(%d+)%s*(%a*)$")
        if questID and (role == "" or role == "target" or role == "giver") and QR.Catalog then
            QR.Catalog:RouteToQuest(questID, role == "giver" and "giver" or "target")
        else QR:Print(L["QUEST_ROUTE_USAGE"]) end
    elseif cmd == "multi" then
        if QR.MultiRoute then QR.MultiRoute:Show() end
    elseif cmd == "ah" or cmd == "bank" or cmd == "void" or cmd == "craft" then
        if QR.ServiceRouter then
            local serviceType = QR.ServiceRouter:FindByAlias(cmd)
            if serviceType then
                QR.ServiceRouter:RouteToNearest(serviceType)
            end
        end
    elseif cmd == "" then
        if QR.MainFrame then QR.MainFrame:Toggle("route", "slash-qr") end
    else
        if QR.ShowSlashHelp then
            QR:ShowSlashHelp()
        else
            print("|cFF00FF00QuickRoute|r: /qr | /qr to <place> | /qr atlas | /qr ah|bank|craft | /qr settings")
        end
    end
end

SLASH_QRDUNGEONS1 = "/qrdungeons"
SlashCmdList["QRDUNGEONS"] = function()
    if QR.DestinationSearch and QR.DestinationSearch.ShowTab then
        QR.DestinationSearch:ShowTab("dungeons")
    elseif QR.DestinationSearch and QR.DestinationSearch.Show then
        QR.DestinationSearch:Show()
    end
end

local SCREENSHOT_PANELS = { "route", "teleport", "search", "settings" }

local function TakeScreenshotOfPanel(panel)
    if panel == "route" then
        if QR.MainFrame then QR.MainFrame:Show("route", "screenshot") end
    elseif panel == "teleport" or panel == "mini" then
        if QR.TeleportPanel then QR.TeleportPanel:Show("screenshot") end
    elseif panel == "search" then
        if QR.DestinationSearch then QR.DestinationSearch:Show() end
    elseif panel == "settings" then
        if QR.SettingsPanel and QR.SettingsPanel.Open then
            QR.SettingsPanel:Open()
        end
    end

    C_Timer.After(0.2, function()
        Screenshot()
        QR:Print(L["SCREENSHOT_SAVED"])
    end)
end

SLASH_QRSCREENSHOT1 = "/qrscreenshot"
SlashCmdList["QRSCREENSHOT"] = function(msg)
    local L = QR.L
    local cmd = msg and msg:lower():trim() or ""

    if InCombatLockdown() then
        QR:Print(L["SCREENSHOT_COMBAT"])
        return
    end

    if cmd == "all" then
        QR:Print(L["SCREENSHOT_CYCLING"])
        for i, panel in ipairs(SCREENSHOT_PANELS) do
            C_Timer.After((i - 1) * 1.5, function()
                TakeScreenshotOfPanel(panel)
            end)
        end
        C_Timer.After(#SCREENSHOT_PANELS * 1.5, function()
            QR:Print(L["SCREENSHOT_DONE"])
        end)
    elseif cmd == "route" or cmd == "teleport" or cmd == "search" or cmd == "settings" or cmd == "mini" then
        TakeScreenshotOfPanel(cmd)
    elseif cmd == "" then
        -- Screenshot current state
        C_Timer.After(0.2, function()
            Screenshot()
            QR:Print(L["SCREENSHOT_SAVED"])
        end)
    else
        QR:Print("Usage: /qrscreenshot [all|route|teleport|search|settings]")
    end
end

-------------------------------------------------------------------------------
-- /qrextract — Structured data extraction for development
-------------------------------------------------------------------------------

--- Safe wrapper for C_Map.GetMapInfo that handles invalid mapIDs
local function SafeGetMapInfo(mapID)
    if not mapID or type(mapID) ~= "number" or not (C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    return ok and info or nil
end

--- Generate structured zone map data for the player's current continent
-- Enumerates all child zones with mapID, name, mapType, and parent
local function ExtractZoneTree(lines, rootMapID, depth, maxDepth)
    if depth > (maxDepth or 3) then return end
    if not (C_Map and C_Map.GetMapChildrenInfo) then return end

    local children = C_Map.GetMapChildrenInfo(rootMapID)
    if not children then return end

    for _, child in ipairs(children) do
        local indent = string.rep("  ", depth)
        local typeName = ({
            [0] = "Cosmic", [1] = "World", [2] = "Continent",
            [3] = "Zone", [4] = "Dungeon", [5] = "Micro", [6] = "Orphan",
        })[child.mapType] or tostring(child.mapType)

        table_insert(lines, string_format("%s[%d] %s (type=%s)", indent, child.mapID, child.name or "?", typeName))
        ExtractZoneTree(lines, child.mapID, depth + 1, maxDepth)
    end
end

--- Extract data about standalone portals: verify coordinates against live game
local function ExtractPortalVerification(lines)
    if not QR.StandalonePortals then return end
    table_insert(lines, "")
    table_insert(lines, "### Standalone Portals (from our data)")
    table_insert(lines, "")
    table_insert(lines, "| Name | From MapID | From XY | To MapID | To XY | Bidir | Type |")
    table_insert(lines, "|---|---|---|---|---|---|---|")

    for _, p in ipairs(QR.StandalonePortals) do
        local fromXY = p.from and string_format("%.2f, %.2f", p.from.x or 0, p.from.y or 0) or "?"
        local toXY = p.to and string_format("%.2f, %.2f", p.to.x or 0, p.to.y or 0) or "?"
        table_insert(lines, string_format("| %s | %s | %s | %s | %s | %s | %s |",
            p.name or "?",
            p.from and p.from.mapID or "?", fromXY,
            p.to and p.to.mapID or "?", toXY,
            p.bidirectional and "yes" or "no",
            p.type or "?"))
    end
end

--- Extract current quest tracking data for all tracked quests
local function ExtractQuestData(lines)
    if not (C_QuestLog and C_QuestLog.GetNumQuestWatches) then return end

    table_insert(lines, "")
    table_insert(lines, "### Tracked Quest Data")
    table_insert(lines, "")

    local superTracked = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID() or 0

    local numWatches = C_QuestLog.GetNumQuestWatches() or 0
    for i = 1, numWatches do
        local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if questID and questID ~= 0 then
            local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID) or "?"
            local isSuperTracked = (questID == superTracked) and " **[SUPER-TRACKED]**" or ""

            table_insert(lines, string_format("**Quest %d**: %s%s", questID, title, isSuperTracked))

            -- Quest log header (section name)
            -- Renamed: GetQuestLogIndexByID no longer exists, so this branch
            -- was permanently dead and the debug dump silently omitted the
            -- quest-log context it claims to print.
            if C_QuestLog.GetLogIndexForQuestID then
                local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
                if logIndex then
                    local info = C_QuestLog.GetInfo and C_QuestLog.GetInfo(logIndex)
                    if info then
                        table_insert(lines, string_format("  - Log section: `%s`", info.header and "header" or "quest"))
                    end
                    -- Walk backward to find header
                    for j = logIndex - 1, 1, -1 do
                        local hInfo = C_QuestLog.GetInfo(j)
                        if hInfo and hInfo.isHeader then
                            table_insert(lines, string_format("  - Quest header: `%s`", hInfo.title or "?"))
                            break
                        end
                    end
                end
            end

            -- Method 1: GetNextWaypoint
            if C_QuestLog.GetNextWaypoint then
                local wpM, wpX, wpY = C_QuestLog.GetNextWaypoint(questID)
                if wpM then
                    local mapInfo = SafeGetMapInfo(wpM)
                    local mapName = mapInfo and mapInfo.name or "?"
                    local mapType = mapInfo and mapInfo.mapType or "?"
                    table_insert(lines, string_format("  - GetNextWaypoint: map %d (%s, type=%s) at (%.4f, %.4f)",
                        wpM, mapName, tostring(mapType), wpX or 0, wpY or 0))
                else
                    table_insert(lines, "  - GetNextWaypoint: nil")
                end
            end

            -- GetNextWaypointText
            if C_QuestLog.GetNextWaypointText then
                local wpText = C_QuestLog.GetNextWaypointText(questID)
                if wpText and wpText ~= "" then
                    table_insert(lines, string_format("  - GetNextWaypointText: `%s`", wpText))
                end
            end

            -- GetNextWaypointForMap on player's map
            local playerMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
            if playerMapID and C_QuestLog.GetNextWaypointForMap then
                local fmX, fmY = C_QuestLog.GetNextWaypointForMap(questID, playerMapID)
                if fmX then
                    table_insert(lines, string_format("  - GetNextWaypointForMap(%d): (%.4f, %.4f)", playerMapID, fmX, fmY))
                end
            end

            -- GetQuestsOnMap for nearby zones — check portal destinations
            if C_QuestLog.GetQuestsOnMap and QR.StandalonePortals then
                local checkedMaps = {}
                -- Check player map
                if playerMapID then
                    local qom = C_QuestLog.GetQuestsOnMap(playerMapID)
                    if qom then
                        for _, qi in ipairs(qom) do
                            if qi.questID == questID then
                                table_insert(lines, string_format("  - QuestsOnMap(%d): POI at (%.4f, %.4f)",
                                    playerMapID, qi.x or 0, qi.y or 0))
                            end
                        end
                    end
                    checkedMaps[playerMapID] = true
                end
                -- Check all portal destination maps
                for _, portal in ipairs(QR.StandalonePortals) do
                    local maps = {}
                    if portal.from and portal.from.mapID then maps[portal.from.mapID] = true end
                    if portal.to and portal.to.mapID then maps[portal.to.mapID] = true end
                    for mapID in pairs(maps) do
                        if not checkedMaps[mapID] then
                            checkedMaps[mapID] = true
                            local qom = C_QuestLog.GetQuestsOnMap(mapID)
                            if qom then
                                for _, qi in ipairs(qom) do
                                    if qi.questID == questID then
                                        local mn = SafeGetMapInfo(mapID)
                                        table_insert(lines, string_format("  - QuestsOnMap(%d/%s): POI at (%.4f, %.4f)",
                                            mapID, mn and mn.name or "?", qi.x or 0, qi.y or 0))
                                    end
                                end
                            end
                        end
                    end
                end
            end

            -- QuickRoute resolution result
            QR.WaypointIntegration:ClearQuestCoordCache()
            local wp = QR.WaypointIntegration:GetQuestWaypoint(questID, true)
            if wp then
                table_insert(lines, string_format("  - **QR resolves to**: map %d at (%.4f, %.4f)", wp.mapID, wp.x, wp.y))
            else
                table_insert(lines, "  - **QR resolves to**: nil (no coords found)")
            end

            table_insert(lines, "")
        end
    end
end

--- Extract zone adjacency data for current zone
local function ExtractCurrentZoneData(lines)
    local playerMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not playerMapID then return end

    local mapInfo = SafeGetMapInfo(playerMapID)
    table_insert(lines, "")
    table_insert(lines, "### Current Zone Details")
    table_insert(lines, "")
    table_insert(lines, string_format("- **MapID**: %d", playerMapID))
    table_insert(lines, string_format("- **Name**: %s", mapInfo and mapInfo.name or "?"))
    table_insert(lines, string_format("- **MapType**: %s", mapInfo and tostring(mapInfo.mapType) or "?"))
    if mapInfo and mapInfo.parentMapID then
        local parentInfo = SafeGetMapInfo(mapInfo.parentMapID)
        table_insert(lines, string_format("- **Parent**: %d (%s)", mapInfo.parentMapID, parentInfo and parentInfo.name or "?"))
    end

    -- Continent
    local continent = QR.GetContinentForZone and QR.GetContinentForZone(playerMapID)
    table_insert(lines, string_format("- **QR Continent**: %s", continent or "nil (NOT IN OUR DATA!)"))

    -- Adjacent zones from our data
    local adjacent = QR.GetAdjacentZones and QR.GetAdjacentZones(playerMapID)
    if adjacent and #adjacent > 0 then
        table_insert(lines, string_format("- **Adjacent zones** (%d):", #adjacent))
        for _, adj in ipairs(adjacent) do
            local adjMapID = type(adj) == "table" and (adj.zone or adj.mapID) or adj
            if adjMapID and type(adjMapID) == "number" then
                local adjInfo = SafeGetMapInfo(adjMapID)
                table_insert(lines, string_format("  - %d (%s)", adjMapID, adjInfo and adjInfo.name or "?"))
            end
        end
    else
        table_insert(lines, "- **Adjacent zones**: NONE in our data")
    end

    -- Child zones from WoW API
    table_insert(lines, "- **Child zones** (from C_Map):")
    ExtractZoneTree(lines, playerMapID, 1, 2)
end

--- Extract continent zone tree (for identifying missing zones)
local function ExtractContinentTree(lines, continentMapID)
    if not continentMapID then return end
    local mapInfo = SafeGetMapInfo(continentMapID)
    table_insert(lines, "")
    table_insert(lines, string_format("### Continent Zone Tree: %s (MapID %d)",
        mapInfo and mapInfo.name or "?", continentMapID))
    table_insert(lines, "")
    table_insert(lines, "```")
    ExtractZoneTree(lines, continentMapID, 0, 3)
    table_insert(lines, "```")
end

local function ExtractTeleportVerification(lines)
    table_insert(lines, "### Teleport Spell Verification")
    table_insert(lines, "")

    local spellSources = {
        { name = "GeneralTeleportSpells", tbl = QR.GeneralTeleportSpells },
        { name = "ClassTeleportSpells",   tbl = QR.ClassTeleportSpells },
        { name = "RacialTeleportSpells",  tbl = QR.RacialTeleportSpells },
    }

    for _, source in ipairs(spellSources) do
        if source.tbl then
            table_insert(lines, string_format("**%s**", source.name))
            local any = false
            for spellID, data in pairs(source.tbl) do
                any = true
                local known = IsSpellKnown and IsSpellKnown(spellID)
                local spellName = "?"
                if C_Spell and C_Spell.GetSpellInfo then
                    local info = C_Spell.GetSpellInfo(spellID)
                    if info then spellName = info.name or "?" end
                end
                table_insert(lines, string_format(
                    "  - [%d] %s → dest: %s, mapID: %s, known: %s, API name: `%s`",
                    spellID, data.name or "?",
                    data.destination or "?", tostring(data.mapID),
                    known and "YES" or "no", spellName))
            end
            if not any then
                table_insert(lines, "  (empty)")
            end
            table_insert(lines, "")
        end
    end

    -- Check specific candidate spell IDs for housing teleport
    table_insert(lines, "**Housing Spell Candidates**")
    local candidates = {
        1233637, -- Our current data entry
        442341, 442890, 444738, 446540, 448691, 449935, 450514,
        451324, 453027, 453975, 456710, 457822, 458133, 459000,
    }
    local found = false
    if C_Spell and C_Spell.GetSpellInfo then
        for _, id in ipairs(candidates) do
            local ok, info = pcall(C_Spell.GetSpellInfo, id)
            if ok and info and info.name then
                local known = IsSpellKnown and IsSpellKnown(id)
                table_insert(lines, string_format(
                    "  - [%d] `%s` — known: %s",
                    id, info.name, known and "YES" or "no"))
                found = true
            end
        end
    end
    if not found then
        table_insert(lines, "  (no candidates resolved)")
    end
    table_insert(lines, "")

    -- Also show /qrscan results
    table_insert(lines, "**Detected Teleports** (`/qrscan` results)")
    local all = QR.PlayerInventory and QR.PlayerInventory:GetAllTeleports()
    if all then
        local count = 0
        for id, entry in pairs(all) do
            count = count + 1
            local d = entry.data
            table_insert(lines, string_format("  - [%d] %s: %s → %s (mapID %s)",
                id, entry.sourceType or "?",
                d and d.name or "?",
                d and d.destination or "?",
                d and tostring(d.mapID) or "nil"))
        end
        table_insert(lines, string_format("  **Total: %d teleports**", count))
    end
    table_insert(lines, "")
end

--- Main extraction function
function UI:GenerateExtractData(subcommand)
    local lines = {}

    table_insert(lines, "## QuickRoute Data Extract")
    table_insert(lines, "")
    table_insert(lines, "| | |")
    table_insert(lines, "|---|---|")
    table_insert(lines, string_format("| QuickRoute | v%s |", QR.version or "?"))
    table_insert(lines, string_format("| Date | %s |", date("%Y-%m-%d %H:%M:%S")))

    local playerMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if playerMapID then
        local mapInfo = SafeGetMapInfo(playerMapID)
        table_insert(lines, string_format("| Zone | %s (MapID %d) |", mapInfo and mapInfo.name or "?", playerMapID))
    end

    -- Always include spell diagnostics in header
    if QR.GeneralTeleportSpells then
        for spellID, data in pairs(QR.GeneralTeleportSpells) do
            local checks = {}
            -- IsSpellKnown
            if IsSpellKnown then
                checks[#checks + 1] = "IsSpellKnown=" .. tostring(IsSpellKnown(spellID))
                checks[#checks + 1] = "IsSpellKnown2=" .. tostring(IsSpellKnown(spellID, true))
            end
            -- C_Spell checks
            if C_Spell then
                if C_Spell.GetSpellInfo then
                    local ok2, info = pcall(C_Spell.GetSpellInfo, spellID)
                    checks[#checks + 1] = "api=" .. (ok2 and info and info.name or "nil")
                end
                if C_Spell.IsSpellUsable then
                    local ok2, usable = pcall(C_Spell.IsSpellUsable, spellID)
                    checks[#checks + 1] = "usable=" .. (ok2 and tostring(usable) or "err")
                end
                if C_Spell.DoesSpellExist then
                    local ok2, exists = pcall(C_Spell.DoesSpellExist, spellID)
                    checks[#checks + 1] = "exists=" .. (ok2 and tostring(exists) or "err")
                end
            end
            -- C_Housing API
            local housingInfo = {}
            if _G.C_Housing then
                housingInfo[#housingInfo + 1] = "C_Housing=YES"
                if _G.C_Housing.IsOwner then
                    local ok2, v = pcall(_G.C_Housing.IsOwner)
                    housingInfo[#housingInfo + 1] = "IsOwner=" .. (ok2 and tostring(v) or "err")
                end
                if _G.C_Housing.HasHouse then
                    local ok2, v = pcall(_G.C_Housing.HasHouse)
                    housingInfo[#housingInfo + 1] = "HasHouse=" .. (ok2 and tostring(v) or "err")
                end
                if _G.C_Housing.IsHousingUnlocked then
                    local ok2, v = pcall(_G.C_Housing.IsHousingUnlocked)
                    housingInfo[#housingInfo + 1] = "IsUnlocked=" .. (ok2 and tostring(v) or "err")
                end
            else
                housingInfo[#housingInfo + 1] = "C_Housing=nil"
            end
            table_insert(lines, string_format("| Spell %d | %s |",
                spellID, table.concat(checks, ", ")))
            table_insert(lines, string_format("| Housing API | %s |",
                table.concat(housingInfo, ", ")))
        end
    end

    -- Show total detected teleports
    if QR.PlayerInventory then
        local ok3, all = pcall(QR.PlayerInventory.GetAllTeleports, QR.PlayerInventory)
        if ok3 and all then
            local count = 0
            for _ in pairs(all) do count = count + 1 end
            table_insert(lines, string_format("| Teleports | %d detected |", count))
        end
    end

    table_insert(lines, "")

    if not subcommand or subcommand == "" or subcommand == "all" then
        ExtractCurrentZoneData(lines)
        ExtractQuestData(lines)
        ExtractPortalVerification(lines)
        local ok, err = pcall(ExtractTeleportVerification, lines)
        if not ok then
            table_insert(lines, "### Teleport Spell Verification")
            table_insert(lines, string_format("**ERROR**: %s", tostring(err)))
            table_insert(lines, "")
        end

        -- Extract continent tree for player's current continent
        if playerMapID then
            local continent = QR.GetContinentForZone and QR.GetContinentForZone(playerMapID)
            if continent and QR.Continents and QR.Continents[continent] then
                ExtractContinentTree(lines, QR.Continents[continent].mapID)
            end
        end
    elseif subcommand == "zones" then
        ExtractCurrentZoneData(lines)
        if playerMapID then
            local continent = QR.GetContinentForZone and QR.GetContinentForZone(playerMapID)
            if continent and QR.Continents and QR.Continents[continent] then
                ExtractContinentTree(lines, QR.Continents[continent].mapID)
            end
        end
    elseif subcommand == "quests" then
        ExtractQuestData(lines)
    elseif subcommand == "portals" then
        ExtractPortalVerification(lines)
    elseif subcommand == "teleports" then
        table_insert(lines, "### Teleport Spell Verification")
        table_insert(lines, "")

        -- GeneralTeleportSpells
        table_insert(lines, "**GeneralTeleportSpells**")
        if QR.GeneralTeleportSpells then
            for spellID, data in pairs(QR.GeneralTeleportSpells) do
                local known = IsSpellKnown and IsSpellKnown(spellID) and "YES" or "no"
                local apiName = "?"
                if C_Spell and C_Spell.GetSpellInfo then
                    local ok2, info = pcall(C_Spell.GetSpellInfo, spellID)
                    if ok2 and info then apiName = info.name or "?" end
                end
                table_insert(lines, string_format("  - [%d] %s dest=%s known=%s api=`%s`",
                    spellID, data.name or "?", data.destination or "?", known, apiName))
            end
        else
            table_insert(lines, "  (nil)")
        end
        table_insert(lines, "")

        -- Detected teleports
        table_insert(lines, "**Detected Teleports**")
        if QR.PlayerInventory then
            local all = QR.PlayerInventory:GetAllTeleports()
            if all then
                local count = 0
                for id, entry in pairs(all) do
                    count = count + 1
                    local d = entry.data
                    table_insert(lines, string_format("  - [%d] %s: %s mapID=%s",
                        id, entry.sourceType or "?",
                        d and d.name or "?",
                        d and tostring(d.mapID) or "nil"))
                end
                table_insert(lines, string_format("  **Total: %d**", count))
            end
        end
        table_insert(lines, "")
    elseif subcommand == "continent" then
        -- Extract ALL continent trees
        if QR.Continents then
            for name, data in pairs(QR.Continents) do
                if data.mapID then
                    ExtractContinentTree(lines, data.mapID)
                end
            end
        end
    end

    return table_concat(lines, "\n")
end

SLASH_QREXTRACT1 = "/qrextract"
SlashCmdList["QREXTRACT"] = function(msg)
    local cmd = msg and msg:lower():trim() or ""

    if cmd == "help" then
        QR:Print("Usage: /qrextract [subcommand]")
        QR:Print("  (empty) or all - Extract everything")
        QR:Print("  zones - Current zone details + continent tree")
        QR:Print("  quests - Tracked quest waypoint data")
        QR:Print("  portals - Standalone portal verification table")
        QR:Print("  continent - All continent zone trees")
        return
    end

    local success, data = pcall(function()
        return QR.UI:GenerateExtractData(cmd)
    end)

    if not success then
        QR:Error("Extract failed: " .. tostring(data))
        return
    end

    -- Reuse the copy-to-clipboard popup
    QR.UI:CopyDebugToClipboard()
    -- Override the editbox content with extract data
    if QR.UI.copyFrame and QR.UI.copyFrame.editBox then
        QR.UI.copyFrame.editBox:SetText(data)
        QR.UI.copyFrame.editBox:HighlightText()
    end
end

-------------------------------------------------------------------------------
-- Map verification (/qrverifymap)
-------------------------------------------------------------------------------

--- Report what the client says about a map, and what this addon believes about
-- it. Written for the questions the repo cannot answer from data alone: which
-- map a teleport spell actually lands on, and whether a service is still where
-- the addon thinks it is. Both need a character standing in the place.
-- @param mapID number|nil The map to report on; defaults to where the player is
-- @return string The report
function UI:GenerateMapVerification(mapID)
    local lines = {}
    local function add(fmt, ...)
        local n = select("#", ...)
        lines[#lines + 1] = n > 0 and string_format(fmt, ...) or fmt
    end

    local currentMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local target = mapID or currentMapID

    add("QuickRoute map verification")
    add("addon %s", tostring(QR.version))
    add("")

    if not target then
        add("C_Map.GetBestMapForUnit returned nothing -- no map to report.")
        return table_concat(lines, "\n")
    end

    if mapID and currentMapID and mapID ~= currentMapID then
        add("Reporting map %d on request. The player is on %d.", mapID, currentMapID)
    else
        add("The client places the player on map %d.", target)
    end

    -- The client's own view, walked up the parent chain: a wrong map is usually
    -- recognisable by its parent rather than by its name.
    local chain, seen, walk = {}, {}, target
    while walk and not seen[walk] do
        seen[walk] = true
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(walk)
        if not info then
            chain[#chain + 1] = string_format("%d (the client has no info for this map)", walk)
            break
        end
        chain[#chain + 1] = string_format("%d %s (type %s)", walk,
            tostring(info.name), tostring(info.mapType))
        walk = info.parentMapID
        if walk == 0 then walk = nil end
    end
    add("client   : %s", table_concat(chain, "  <-  "))

    if target == currentMapID and C_Map and C_Map.GetPlayerMapPosition then
        local pos = C_Map.GetPlayerMapPosition(target, "player")
        if pos then
            local x, y = pos:GetXY()
            if x and y then
                add("position : %.4f, %.4f", x, y)
            end
        end
    end

    -- What the addon believes, so a mismatch is visible in one screen rather
    -- than after a round trip.
    local continent = QR.GetContinentForZone and QR.GetContinentForZone(target)
    local adjacent = QR.GetAdjacentZones and QR.GetAdjacentZones(target) or {}
    add("addon    : continent %s, %d adjacent zone(s)",
        tostring(continent), #adjacent)

    local nodes = {}
    local graph = QR.PathCalculator and QR.PathCalculator.graph
    if graph then
        for name, data in pairs(graph.nodes or {}) do
            if data.mapID == target then nodes[#nodes + 1] = name end
        end
        table_sort(nodes)
    end
    add("graph    : %d node(s)%s", #nodes,
        #nodes > 0 and (" -- " .. table_concat(nodes, ", ")) or "")

    -- Anything in the data that claims this map. This is the half that answers
    -- "does the addon send people here, and for what".
    local claims = {}
    local sources = {
        TeleportItemsData = QR.TeleportItemsData,
        ClassTeleportSpells = QR.ClassTeleportSpells,
        RacialTeleportSpells = QR.RacialTeleportSpells,
        GeneralTeleportSpells = QR.GeneralTeleportSpells,
        MageTeleports = QR.MageTeleports,
    }
    local function claim(source, id, entry)
        if type(entry) ~= "table" then return end
        if entry.mapID == target then
            claims[#claims + 1] = string_format("  %s[%s] %s -> %s",
                source, tostring(id), tostring(entry.name or "?"),
                tostring(entry.destination or "?"))
        end
        for key, nested in pairs(entry) do
            if type(nested) == "table" and nested.mapID then
                claim(source, tostring(id) .. "." .. tostring(key), nested)
            end
        end
    end
    for source, data in pairs(sources) do
        for id, entry in pairs(data or {}) do
            claim(source, id, entry)
        end
    end
    -- ServicePOIs is keyed by service type, each holding a list of positions --
    -- not by map. Indexing it by the map yielded nil for every map in the game,
    -- so this branch could never report anything, and the fields it read do not
    -- exist in that data either.
    for serviceType, locations in pairs(QR.ServicePOIs or {}) do
        for _, poi in ipairs(locations) do
            if poi.mapID == target then
                claims[#claims + 1] = string_format("  ServicePOIs %s (%s) at %.4f, %.4f",
                    tostring(serviceType), tostring(poi.faction or "both"),
                    poi.x or 0, poi.y or 0)
            end
        end
    end

    -- Flight points and portals are data pointing at a map too. Without them
    -- this reported "nothing points at map 63" for Ashenvale, which has a
    -- flight master for each faction.
    local flight = QR.FlightPoints and QR.FlightPoints[target]
    if flight then
        claims[#claims + 1] = string_format("  FlightPoints %s (%s)",
            tostring(flight.node or "?"), tostring(flight.faction or "?"))
        if flight.alt then
            claims[#claims + 1] = string_format("  FlightPoints %s (%s, alt)",
                tostring(flight.alt.node or "?"), tostring(flight.alt.faction or "?"))
        end
    end

    for hubName, hub in pairs(QR.PortalHubs or {}) do
        if hub.mapID == target then
            claims[#claims + 1] = string_format("  PortalHubs %s (hub is here)", hubName)
        end
        for _, portal in ipairs(hub.portals or {}) do
            if portal.mapID == target then
                claims[#claims + 1] = string_format("  PortalHubs %s -> %s",
                    hubName, tostring(portal.destination or "?"))
            end
        end
    end
    table_sort(claims)
    if #claims > 0 then
        add("")
        add("The addon points these at map %d:", target)
        for _, line in ipairs(claims) do add(line) end
    else
        add("")
        add("Nothing in the addon's data points at map %d.", target)
    end

    return table_concat(lines, "\n")
end

SLASH_QRVERIFYMAP1 = "/qrverifymap"
SlashCmdList["QRVERIFYMAP"] = function(msg)
    local arg = msg and msg:match("%d+")
    local report = QR.UI:GenerateMapVerification(arg and tonumber(arg) or nil)

    for line in report:gmatch("[^\n]+") do
        print(line)
    end

    -- Same copy window the other diagnostics use, so the report can be pasted
    -- straight back rather than retyped from the chat frame.
    QR.UI:CopyDebugToClipboard()
    if QR.UI.copyFrame and QR.UI.copyFrame.editBox then
        QR.UI.copyFrame.editBox:SetText(report)
        QR.UI.copyFrame.editBox:HighlightText()
    end
end
