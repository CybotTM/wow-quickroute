-- Colors.lua
-- Centralized WoW color code constants
local ADDON_NAME, QR = ...

QR.Colors = {
    -- UI colors
    ADDON_GREEN = "|cFF4CE666",  -- Addon name / success (softer WoW green)
    ERROR_RED = "|cFFFF6B6B",    -- Errors
    WARN_ORANGE = "|cFFFFB347",  -- Warnings
    WHITE = "|cFFF2ECE1",        -- General warm off-white text
    YELLOW = "|cFFFFD100",       -- Highlights / commands
    GRAY = "|cFFA89F91",         -- Dimmed text (type labels)
    LIGHT_BLUE = "|cFF5CD6FF",   -- Step numbers / info
    GOLD = "|cFFFFD100",         -- Section headers

    -- Step type colors
    TELEPORT = "|cFF5CD6FF",     -- Teleport steps
    PORTAL = "|cFFC299FF",       -- Portal steps
    WALK = "|cFFF2ECE1",         -- Walk steps
    TRANSPORT = "|cFFFFB347",    -- Boat/zeppelin/tram

    -- Cooldown colors
    READY_GREEN = "|cFF4CE666",  -- Ready / off cooldown
    COOLDOWN_RED = "|cFFFF6B6B", -- On cooldown

    -- Parchment-safe WCAG AA hex codes (for #E6D4AD cream surfaces)
    PARCHMENT_TITLE = "|cFF241205",
    PARCHMENT_BODY = "|cFF3B210A",
    PARCHMENT_MUTED = "|cFF472B12",
    PARCHMENT_READY = "|cFF0A4D14",
    PARCHMENT_COOLDOWN = "|cFF8F1A1A",
    PARCHMENT_WARN = "|cFF7A4200",
    PARCHMENT_BLUE = "|cFF0D4D73",

    -- Brand colors (warm WoW gold/brass accent)
    BRAND_R = 0.84,
    BRAND_G = 0.68,
    BRAND_B = 0.28,
    BRAND_A = 0.95,
    BRAND_HEX = "|cFFFFD100",

    -- Reset
    R = "|r",                    -- Color reset shorthand

    -- Dual-surface WCAG AA (>= 4.5:1) RGB palettes
    PALETTE_DARK = {
        title     = { 1.00, 0.82, 0.00 },
        body      = { 0.95, 0.93, 0.88 },
        upcoming  = { 0.84, 0.81, 0.77 },
        muted     = { 0.66, 0.62, 0.57 },
        ready     = { 0.30, 0.90, 0.40 },
        cooldown  = { 1.00, 0.42, 0.42 },
        teleport  = { 0.36, 0.84, 1.00 },
        portal    = { 0.76, 0.60, 1.00 },
        transport = { 1.00, 0.70, 0.28 },
        divider   = { 0.78, 0.66, 0.35, 0.45 },
    },
    PALETTE_PARCHMENT = {
        title     = { 0.14, 0.07, 0.02 },
        body      = { 0.23, 0.13, 0.04 },
        muted     = { 0.28, 0.17, 0.07 },
        ready     = { 0.04, 0.30, 0.08 },
        cooldown  = { 0.56, 0.10, 0.10 },
        teleport  = { 0.05, 0.30, 0.45 },
        portal    = { 0.31, 0.13, 0.47 },
        transport = { 0.48, 0.24, 0.00 },
        divider   = { 0.40, 0.26, 0.12, 0.70 },
    },
}

-------------------------------------------------------------------------------
-- Branding: Subtle external tooltip attribution only
-------------------------------------------------------------------------------

local BRAND_ICON = "Interface\\AddOns\\QuickRoute\\Textures\\logo"
QR.LOGO_PATH = BRAND_ICON
QR.LOGO_MINIMAP_PATH = "Interface\\AddOns\\QuickRoute\\Textures\\logo-minimap"

--- Add a single subtle attribution line when augmenting external Blizzard tooltips.
-- Internal QuickRoute UI tooltips must NOT call this.
function QR.AddExternalTooltipAttribution(tooltip, text)
    if not tooltip then return end
    tooltip:AddLine(text or "|cFFA89F91QuickRoute|r", 0.66, 0.62, 0.57)
end
