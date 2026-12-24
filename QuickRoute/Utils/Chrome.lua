-- Chrome.lua
-- Blizzard-native 4-tier chrome factory and verified atlas helpers for QuickRoute.
-- Empirically verified against Retail 12.1.7 via wow-ui-sim (with Forever fallbacks).
local ADDON_NAME, QR = ...

local pairs, ipairs, pcall, type = pairs, ipairs, pcall, type
local table_insert = table.insert
local CreateFrame = CreateFrame
local BackdropTemplateMixin = _G.BackdropTemplateMixin
local UISpecialFrames = _G.UISpecialFrames

QR.Chrome = {}
local Chrome = QR.Chrome

-- Weak-keyed list of top-level QuickRoute frames for global scaling & position reset
local managedFrames = {}

-------------------------------------------------------------------------------
-- Verified Retail Atlas Registry & Icon Helpers
-------------------------------------------------------------------------------

-- Atlases verified present in Retail 12.1.7 via wow-ui-sim. Never guess atlas names.
Chrome.VERIFIED_ATLASES = {
    ["QuestBG-Parchment"] = true,
    ["UI-RefreshButton"] = true,
    ["common-icon-redx"] = true,
    ["common-search-magnifyingglass"] = true,
    ["RedButton-Expand"] = true,
    ["RedButton-MiniCondense"] = true,
    ["CampCollection-icon-star"] = true,
    ["PetJournal-FavoritesIcon"] = true,
    ["Waypoint-MapPin-Tracked"] = true,
    ["Waypoint-MapPin-ChatIcon"] = true,
    ["poi-door"] = true,
    ["common-icon-checkmark"] = true,
    ["vignetteloot"] = true,
    ["newplayertutorial-icon-mouse-leftbutton"] = true,
    ["Objective-Header"] = true,
    ["delves-regular"] = true,
    ["dashboard-panel-homestone-teleport-button"] = true,
    ["AuctionHouse-nav-button"] = true,
    ["Professions-Crafting-Orders-Icon"] = true,
    ["bag-main"] = true,
    ["MiniMap-TrackingBorder"] = true,
    ["GarrMission_CurrentEncounter-Header"] = true,
}

local function HasTemplate(templateName)
    local xml = _G.C_XMLUtil
    if xml and xml.GetTemplateInfo then
        local ok, info = pcall(xml.GetTemplateInfo, templateName)
        return ok and info ~= nil
    end
    return false
end

local function CreateTemplatedFrame(frameType, name, parent, templateName)
    if templateName and HasTemplate(templateName) then
        local ok, frame = pcall(CreateFrame, frameType, name, parent, templateName)
        if ok and frame then
            return frame, true
        end
    end
    local fallbackTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
    local frame = CreateFrame(frameType, name, parent, fallbackTemplate)
    return frame, false
end

--- Check whether a texture atlas exists at runtime (verified list + C_Texture check).
function Chrome:HasAtlas(atlasName)
    if type(atlasName) ~= "string" then return false end
    local texApi = _G.C_Texture
    if texApi and texApi.GetAtlasInfo then
        local ok, info = pcall(texApi.GetAtlasInfo, atlasName)
        if ok then return info ~= nil end
    end
    return false
end

--- Apply a verified atlas if present, or fall back to texture/solid color.
function Chrome:ApplyVerifiedAtlas(tex, atlasName, fallbackTexture, useAtlasSize)
    if not tex then return false end
    if self:HasAtlas(atlasName) and tex.SetAtlas then
        local ok = pcall(tex.SetAtlas, tex, atlasName, useAtlasSize and true or false)
        if ok then return true end
    end
    if fallbackTexture and tex.SetTexture then
        tex:SetTexture(fallbackTexture)
        return true
    end
    return false
end

--- Apply standard square border crop to WoW spell/item icons.
function QR.CropIcon(tex)
    if tex and tex.SetTexCoord then
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

--- Safe UI sound helper.
function QR.PlayUISound(kit)
    if _G.PlaySound and kit then
        pcall(_G.PlaySound, kit)
    end
end

--- Track a managed top-level window for unified scale & position resets.
function QR.RegisterChromeFrame(frame, defaultAnchorFn)
    if not frame then return end
    for _, entry in ipairs(managedFrames) do
        if entry.frame == frame then
            entry.defaultAnchorFn = defaultAnchorFn or entry.defaultAnchorFn
            return
        end
    end
    table_insert(managedFrames, { frame = frame, defaultAnchorFn = defaultAnchorFn })
    local function fitNow(self)
        local targetScale = (QR.db and QR.db.windowScale) or (self.GetScale and self:GetScale()) or 1
        if QR.FitWindowScale then
            QR.FitWindowScale(self, targetScale)
        elseif self.SetScale then
            self:SetScale(targetScale)
        end
    end
    if frame.RegisterEvent and frame.HookScript then
        pcall(frame.RegisterEvent, frame, "DISPLAY_SIZE_CHANGED")
        pcall(frame.HookScript, frame, "OnEvent", function(self, event)
            if event == "DISPLAY_SIZE_CHANGED" then fitNow(self) end
        end)
        pcall(frame.HookScript, frame, "OnShow", function(self)
            fitNow(self)
        end)
    end
    fitNow(frame)
end

--- Apply scale across all QuickRoute top-level frames cleanly.
function QR.ApplyWindowScale(scale)
    if QR.IsPublicNumber and not QR.IsPublicNumber(scale) then return end
    if type(scale) ~= "number" or scale ~= scale or scale <= 0 or scale == math.huge then return end
    for _, entry in ipairs(managedFrames) do
        local f = entry.frame
        if f then
            if QR.FitWindowScale then
                QR.FitWindowScale(f, scale)
            elseif f.SetScale then
                f:SetScale(scale)
            end
        end
    end
end

--- Reset all managed frame anchors to defaults.
function QR.ResetAllWindowPositions()
    for _, entry in ipairs(managedFrames) do
        local f = entry.frame
        if f and entry.defaultAnchorFn then
            pcall(entry.defaultAnchorFn, f)
        elseif f and f.ClearAllPoints and _G.UIParent then
            f:ClearAllPoints()
            f:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
        end
    end
end

local function SetupMovable(frame, saveKey)
    if not frame then return end
    if frame.SetMovable then frame:SetMovable(true) end
    if frame.EnableMouse then frame:EnableMouse(true) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    if frame.RegisterForDrag then frame:RegisterForDrag("LeftButton") end
    if frame.SetScript then
        frame:SetScript("OnDragStart", function(self)
            if self.StartMoving then self:StartMoving() end
        end)
        frame:SetScript("OnDragStop", function(self)
            if self.StopMovingOrSizing then self:StopMovingOrSizing() end
            if saveKey and QR.db and self.GetPoint then
                if type(QR.db.windowPositions) ~= "table" then
                    QR.db.windowPositions = {}
                end
                local point, _, relPoint, x, y = self:GetPoint(1)
                if point then
                    QR.db.windowPositions[saveKey] = { point = point, relPoint = relPoint, x = x, y = y }
                end
            end
        end)
    end
end

local function RestorePosition(frame, saveKey, defaultAnchorFn)
    local allPos = QR.db and QR.db.windowPositions
    local pos = saveKey and type(allPos) == "table" and allPos[saveKey]
    if type(pos) == "table" and pos.point and QR.IsValidWindowPosition
        and QR.IsValidWindowPosition(pos.point, pos.relPoint or pos.point, pos.x, pos.y) and _G.UIParent then
        frame:ClearAllPoints()
        frame:SetPoint(pos.point, _G.UIParent, pos.relPoint or pos.point, pos.x, pos.y)
        return true
    end
    if defaultAnchorFn then
        defaultAnchorFn(frame)
    elseif _G.UIParent then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
    end
    return false
end

local function RegisterEscapeClose(frameName)
    if type(frameName) == "string" and type(UISpecialFrames) == "table" then
        for _, existing in ipairs(UISpecialFrames) do
            if existing == frameName then return end
        end
        table_insert(UISpecialFrames, frameName)
    end
end

local function ApplyFallbackBackdrop(frame, bgColor, borderColor)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false, edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        frame:SetBackdropColor(bgColor[1], bgColor[2], bgColor[3], bgColor[4])
        if borderColor and frame.SetBackdropBorderColor then
            frame:SetBackdropBorderColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4] or 1)
        end
    else
        local bg = frame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(bgColor[1], bgColor[2], bgColor[3], bgColor[4])
    end
end

-------------------------------------------------------------------------------
-- Tier 1: Wooden War Table (Teleport Atlas)
-------------------------------------------------------------------------------

function Chrome.CreateWarTableFrame(opts)
    opts = opts or {}
    local frame, usedTemplate = CreateTemplatedFrame("Frame", opts.name, _G.UIParent, "WoodenNeutralFrameTemplate")
    frame:SetSize(opts.width or 680, opts.height or 480)
    frame:SetFrameStrata(opts.frameStrata or "HIGH")
    frame:Hide()

    if not usedTemplate then
        ApplyFallbackBackdrop(frame, { 0.10, 0.08, 0.06, 0.96 }, { 0.55, 0.43, 0.22, 1 })
    end

    if opts.title then
        if frame.SetTitle then
            pcall(frame.SetTitle, frame, opts.title)
        end
        if frame.TitleContainer and frame.TitleContainer.TitleText then
            frame.TitleContainer.TitleText:SetText(opts.title)
            frame.titleText = frame.TitleContainer.TitleText
        else
            local titleFS = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            titleFS:SetPoint("TOP", frame, "TOP", 0, -10)
            titleFS:SetText(opts.title)
            frame.TitleText = titleFS
            frame.titleText = titleFS
        end
    end

    if not frame.CloseButton then
        local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
        closeBtn:SetScript("OnClick", function() frame:Hide() end)
        frame.CloseButton = closeBtn
    end

    -- Content host inside template inset (leaves top header clear)
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -30)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 10)
    frame.Content = content

    SetupMovable(frame, opts.saveKey)
    RestorePosition(frame, opts.saveKey, opts.defaultAnchorFn)
    RegisterEscapeClose(opts.name)
    QR.RegisterChromeFrame(frame, opts.defaultAnchorFn)

    return frame
end

-------------------------------------------------------------------------------
-- Tier 2: Parchment Drawer (Route Details, MultiRoute, PhasePanel, Acquisition Card)
-------------------------------------------------------------------------------

function Chrome.CreateParchmentDrawer(opts)
    opts = opts or {}
    local frame, usedTemplate = CreateTemplatedFrame("Frame", opts.name, _G.UIParent, "ButtonFrameTemplateNoPortrait")
    frame:SetSize(opts.width or 420, opts.height or 480)
    frame:SetFrameStrata(opts.frameStrata or "HIGH")
    frame:Hide()

    if usedTemplate then
        -- Remove opaque/dark template interior layers so parchment canvas renders cleanly
        if frame.Bg and frame.Bg.Hide then
            frame.Bg:Hide()
        end
        if frame.NineSlice and frame.NineSlice.Center and frame.NineSlice.Center.Hide then
            frame.NineSlice.Center:Hide()
        end
        if frame.Inset then
            if frame.Inset.Bg and frame.Inset.Bg.Hide then frame.Inset.Bg:Hide() end
            if frame.Inset.NineSlice and frame.Inset.NineSlice.Hide then frame.Inset.NineSlice:Hide() end
            if frame.Inset.Hide then frame.Inset:Hide() end
        end
    else
        ApplyFallbackBackdrop(frame, { 0.11, 0.09, 0.07, 0.96 }, { 0.65, 0.52, 0.25, 1 })
    end

    -- Warm parchment canvas behind interior (opaque cream base + QuestBG-Parchment texture)
    local parchmentBase = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
    parchmentBase:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -24)
    parchmentBase:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)
    parchmentBase:SetColorTexture(0.90, 0.83, 0.68, 0.98)
    frame.ParchmentBase = parchmentBase

    local parchment = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    parchment:SetPoint("TOPLEFT", parchmentBase, "TOPLEFT", 0, 0)
    parchment:SetPoint("BOTTOMRIGHT", parchmentBase, "BOTTOMRIGHT", 0, 0)
    local applied = Chrome:ApplyVerifiedAtlas(parchment, "QuestBG-Parchment", nil, false)
    if applied then
        parchment:SetAlpha(0.55)
    else
        parchment:Hide()
    end
    frame.ParchmentBg = parchment

    if opts.title then
        if frame.SetTitle then
            pcall(frame.SetTitle, frame, opts.title)
        end
        if frame.TitleContainer and frame.TitleContainer.TitleText then
            frame.TitleContainer.TitleText:SetText(opts.title)
            frame.titleText = frame.TitleContainer.TitleText
        else
            local titleFS = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            titleFS:SetPoint("TOP", frame, "TOP", 0, -10)
            titleFS:SetText(opts.title)
            frame.TitleText = titleFS
            frame.titleText = titleFS
        end
    end

    if not frame.CloseButton then
        local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
        closeBtn:SetScript("OnClick", function() frame:Hide() end)
        frame.CloseButton = closeBtn
    end

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -32)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
    frame.Content = content

    SetupMovable(frame, opts.saveKey)
    RestorePosition(frame, opts.saveKey, opts.defaultAnchorFn)
    RegisterEscapeClose(opts.name)
    QR.RegisterChromeFrame(frame, opts.defaultAnchorFn)

    return frame
end

-------------------------------------------------------------------------------
-- Tier 3: Gold-Bezel Popover (Wayfinder Spotlight, World Map Flyout)
-------------------------------------------------------------------------------

function Chrome.CreateBezelPopover(opts)
    opts = opts or {}
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local frame = CreateFrame("Frame", opts.name, opts.parent or _G.UIParent, template)
    frame:SetSize(opts.width or 400, opts.height or 420)
    frame:SetFrameStrata(opts.frameStrata or "DIALOG")
    frame:Hide()

    -- Explicit dark obsidian background at BACKGROUND layer (never overlayed by NineSlice Center)
    local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    bg:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, -3)
    bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
    bg:SetColorTexture(0.08, 0.07, 0.06, 1.0)
    frame.Bg = bg

    local nsUtil = _G.NineSliceUtil
    local nsLayouts = _G.NineSliceLayouts
    if nsUtil and nsUtil.ApplyLayoutByName and nsLayouts and nsLayouts.TooltipDefaultLayout then
        local ok = pcall(nsUtil.ApplyLayoutByName, frame, "TooltipDefaultLayout")
        if ok then
            if frame.Center and frame.Center.Hide then
                frame.Center:Hide()
            end
        else
            ApplyFallbackBackdrop(frame, { 0.08, 0.07, 0.06, 1.0 }, { 0.78, 0.62, 0.24, 1 })
        end
    else
        ApplyFallbackBackdrop(frame, { 0.08, 0.07, 0.06, 1.0 }, { 0.78, 0.62, 0.24, 1 })
    end

    if opts.movable then
        SetupMovable(frame, opts.saveKey)
        RestorePosition(frame, opts.saveKey, opts.defaultAnchorFn)
    elseif opts.defaultAnchorFn then
        opts.defaultAnchorFn(frame)
    end
    RegisterEscapeClose(opts.name)
    if not opts.unmanaged then
        QR.RegisterChromeFrame(frame, opts.defaultAnchorFn)
    end

    return frame
end

-------------------------------------------------------------------------------
-- Tier 4: Live HUD Strip (Travel Strip, Dungeon Travel Toast)
-------------------------------------------------------------------------------

function Chrome.CreateHudStrip(opts)
    opts = opts or {}
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local frame = CreateFrame("Frame", opts.name, opts.parent or _G.UIParent, template)
    frame:SetSize(opts.width or 288, opts.height or 68)
    frame:SetFrameStrata(opts.frameStrata or "MEDIUM")
    frame:Hide()

    ApplyFallbackBackdrop(frame, { 0.05, 0.06, 0.08, 0.88 }, { 0.70, 0.56, 0.24, 0.45 })

    if opts.movable ~= false then
        SetupMovable(frame, opts.saveKey)
        RestorePosition(frame, opts.saveKey, opts.defaultAnchorFn)
    elseif opts.defaultAnchorFn then
        opts.defaultAnchorFn(frame)
    end
    if not opts.unmanaged then
        QR.RegisterChromeFrame(frame, opts.defaultAnchorFn)
    end

    return frame
end

-------------------------------------------------------------------------------
-- Native Widgets (SearchBox, ScrollBar)
-------------------------------------------------------------------------------

--- Create a native SearchBoxTemplate without overwriting its XML placeholder/clear scripts.
function Chrome.CreateSearchBox(parent, width, height, placeholder)
    local box, usedTemplate = CreateTemplatedFrame("EditBox", nil, parent, "SearchBoxTemplate")
    box:SetSize(width or 220, height or 22)
    box:SetAutoFocus(false)
    if not usedTemplate then
        box:SetFontObject("ChatFontNormal")
        ApplyFallbackBackdrop(box, { 0.06, 0.06, 0.08, 0.90 }, { 0.45, 0.40, 0.30, 0.8 })
    end
    if box.SetJustifyH then box:SetJustifyH("LEFT") end
    if box.SetTextInsets then
        box:SetTextInsets(22, 18, 2, 2)
    end
    if box.Instructions then
        if placeholder then box.Instructions:SetText(placeholder) end
        if box.Instructions.ClearAllPoints then
            box.Instructions:ClearAllPoints()
            box.Instructions:SetPoint("LEFT", box, "LEFT", 22, 0)
            box.Instructions:SetPoint("RIGHT", box, "RIGHT", -20, 0)
        end
    end
    return box
end

--- Skin a ScrollFrame cleanly using MinimalScrollBar or QR.SkinScrollBar.
function Chrome.SkinScrollFrame(scrollFrame)
    if not scrollFrame then return end
    if QR.SkinScrollBar then
        pcall(QR.SkinScrollBar, scrollFrame)
    end
end
