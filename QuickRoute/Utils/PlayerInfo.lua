-- PlayerInfo.lua
-- Centralized player information utility (faction, class, professions)
-- Eliminates duplication across TeleportPanel, TeleportItems, Portals,
-- PlayerInventory, and PathCalculator modules.
local ADDON_NAME, QR = ...

-- Cache frequently-used globals
local UnitFactionGroup = UnitFactionGroup
local UnitClass = UnitClass
local GetProfessions = GetProfessions
local GetProfessionInfo = GetProfessionInfo

-------------------------------------------------------------------------------
-- PlayerInfo Module
-------------------------------------------------------------------------------
QR.PlayerInfo = {}

local PlayerInfo = QR.PlayerInfo

-- Internal cache (module-level locals for speed)
local cachedFaction = nil
local cachedClass = nil
local cachedRace = nil
local cachedHasEngineering = nil

-- Engineering skill line ID (works for all locales)
local ENGINEERING_SKILL_LINE_ID = 202

--- Get player faction as "Alliance", "Horde" or "Neutral" (cached, with one
--- exception).
--
-- "Neutral" is the only value that can change while the player is logged in: a
-- pandaren begins neutral and picks a side at the end of the starting
-- experience. So it is deliberately not cached, and every other value is,
-- exactly as before. That needs no event registration and no guess at which
-- event fires -- which matters, because the addon registers no faction events
-- and nothing in it ever called InvalidateCache.
--
-- Without this a pandaren who chose Horde kept "Neutral" for the rest of the
-- session, and every faction-gated decision was made for the wrong character.
-- @return string "Alliance", "Horde" or "Neutral"
function PlayerInfo:GetFaction()
    if cachedFaction and cachedFaction ~= "Neutral" then
        return cachedFaction
    end
    if UnitFactionGroup then
        local ok, faction = pcall(UnitFactionGroup, "player")
        if ok and QR.IsPublicString(faction) and faction ~= "" then
            cachedFaction = faction
        end
    end
    return cachedFaction or "Alliance"
end

--- Get player class as uppercase token like "MAGE", "DRUID" (cached)
-- @return string The uppercase class token
function PlayerInfo:GetClass()
    if not cachedClass and UnitClass then
        local ok, _, classToken = pcall(UnitClass, "player")
        if ok and QR.IsPublicString(classToken) and classToken ~= "" then
            cachedClass = classToken
        end
    end
    return cachedClass
end

--- Get the locale-independent race token; unavailable or secret data grants no
-- racial access. Do not infer race from faction or the character's appearance.
function PlayerInfo:GetRace()
    local unitRace = _G.UnitRace
    if not cachedRace and unitRace then
        local ok, _, raceToken = pcall(unitRace, "player")
        if ok and not (issecretvalue and issecretvalue(raceToken))
            and type(raceToken) == "string" and raceToken ~= "" then
            cachedRace = raceToken
        end
    end
    return cachedRace
end

--- Character restrictions shared by inventory presentation and route edges.
-- Collection ownership, cooldowns, current zone, and per-destination unlocks
-- remain separate checks so a collected account-wide toy is not called usable
-- merely because another character can use it.
function PlayerInfo:CanUseTeleport(data)
    if type(data) ~= "table" then return false end
    if data.faction and data.faction ~= "both" and data.faction ~= self:GetFaction() then return false end
    if data.class and data.class ~= self:GetClass() then return false end
    if data.race and data.race ~= self:GetRace() then return false end
    if (data.requiresEngineering or data.profession == "Engineering") and not self:HasEngineering() then return false end
    return true
end

--- A fingerprint of everything about the player that the travel graph is built
-- against. Faction, class and race decide which teleports exist for this
-- character at all, and Engineering gates the profession-only ones -- exactly
-- the inputs CanUseTeleport reads. All four are cached, so this costs four
-- table reads once the cache is warm.
--
-- It exists so that an inventory event does not have to assume the worst. The
-- teleport set is compared directly; this covers the rest of what a rebuild
-- would have picked up.
-- @return string
function PlayerInfo:CapabilitySignature()
    return table.concat({
        tostring(self:GetFaction()),
        tostring(self:GetClass()),
        tostring(self:GetRace()),
        tostring(self:HasEngineering()),
    }, "|")
end

--- Check if player class matches the given class name
-- @param className string Uppercase class token to check (e.g. "MAGE")
-- @return boolean True if the player's class matches
function PlayerInfo:IsClass(className)
    return self:GetClass() == className
end

--- Check if player has Engineering profession (cached)
-- Uses skill line ID 202 for locale-independence, with string fallback
-- for older API versions.
-- @return boolean True if the player has Engineering
function PlayerInfo:HasEngineering()
    if cachedHasEngineering == nil then
        cachedHasEngineering = false
        if not GetProfessions or not GetProfessionInfo then
            return cachedHasEngineering
        end
        local okP, prof1, prof2 = pcall(GetProfessions)
        if not okP then
            return cachedHasEngineering
        end

        -- Helper to check if a profession index is Engineering
        local function CheckProfession(profIndex)
            if not profIndex or (issecretvalue and issecretvalue(profIndex)) then return false end
            local okI, name, _, _, _, _, _, skillLineID = pcall(GetProfessionInfo, profIndex)
            if not okI then return false end
            -- Check skill line ID (locale-independent)
            if QR.IsPublicNumber(skillLineID) and skillLineID == ENGINEERING_SKILL_LINE_ID then
                return true
            end
            -- Fallback for older API versions that don't return skillLineID
            if QR.IsPublicString(name) and (name == "Engineering" or name == "Ingenieurwesen" or name == "Ingénierie") then
                return true
            end
            return false
        end

        cachedHasEngineering = CheckProfession(prof1) or CheckProfession(prof2)
    end
    return cachedHasEngineering
end

--- Whether the player stands on one of the given maps or on a map nested
-- inside one of them (a raid floor inside its island, a city inside its zone).
-- Teleports with a `usableOnMaps` list only work there; the game refuses
-- them elsewhere, so the addon must not offer them as ready.
-- @param mapIDs table Array of uiMapIDs
-- @return boolean true when the player's map, or one of its ancestors, is listed;
--   also true when the map API cannot say where the player is
function PlayerInfo:IsOnAnyMap(mapIDs)
    if not mapIDs or #mapIDs == 0 then return true end
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo) then return true end
    local okM, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if not okM or not QR.IsPublicPositiveInt(mapID) then return true end
    local wanted = {}
    for _, id in ipairs(mapIDs) do wanted[id] = true end
    local guard = 0
    while mapID and guard < 16 do
        if wanted[mapID] then return true end
        local okInfo, info = pcall(C_Map.GetMapInfo, mapID)
        local parent = okInfo and type(info) == "table" and info.parentMapID or nil
        if not QR.IsPublicPositiveInt(parent) then
            mapID = nil
        else
            mapID = parent
        end
        guard = guard + 1
    end
    return false
end

--- Clear all cached values
-- Call when profession changes or for testing purposes.
function PlayerInfo:InvalidateCache()
    cachedFaction = nil
    cachedClass = nil
    cachedRace = nil
    cachedHasEngineering = nil
end
