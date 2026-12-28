-- Destroza QoL - Baganator look: font of the texts on the bag slots (stack
-- count, item level, BoE ...) and thickness of the item quality border.
-- Works on top of any Baganator skin. Off ("Skin default") = nothing touched.
-- Lightweight: Baganator tells us about every button it makes (its skin
-- listener); nothing runs while the bags are closed. Also keeps Baganator's
-- item icons from staying grey after a lock is gone (always on).
local _, ns = ...
local W = ns.W

local B = {}
ns.BaganatorLook = B

local function db() return ns.db.baga end

-- Font choices (shown in the dropdown)
B.FONTS = {
    { "Skin default", nil },
    { "EllesmereUI font", "eui" },
    { "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
    { "Arial Narrow", "Fonts\\ARIALN.TTF" },
    { "Morpheus", "Fonts\\MORPHEUS.TTF" },
    { "Skurri", "Fonts\\SKURRI.TTF" },
}
B.OUTLINES = {
    { "No outline", "" },
    { "Outline", "OUTLINE" },
    { "Thick outline", "THICKOUTLINE" },
}

local function FontPath()
    local name = db().font
    for _, f in ipairs(B.FONTS) do
        if f[1] == name then
            if f[2] == "eui" then return W.FontPath() end
            return f[2]
        end
    end
end

local function OutlineFlag()
    for _, o in ipairs(B.OUTLINES) do
        if o[1] == db().outline then return o[2] end
    end
    return "OUTLINE"
end

-------------------------------------------------------------------------------
-- Fonts
-------------------------------------------------------------------------------
local fontStrings = {}   -- FontString -> original { path, size, flags }

local function ApplyFont(fs)
    if not (fs and fs.GetFont) then return end
    if not fontStrings[fs] then
        local p, s, f = fs:GetFont()
        fontStrings[fs] = { p, s, f }
    end
    local orig = fontStrings[fs]
    local path = FontPath()
    if path then
        fs:SetFont(path, orig[2] or 14, OutlineFlag())
    elseif orig[1] then
        fs:SetFont(orig[1], orig[2] or 14, orig[3] or "")
    end
end

-------------------------------------------------------------------------------
-- Quality border: four edges of our own, coloured like the skin's border
-------------------------------------------------------------------------------
local buttons = {}       -- item button -> edge frame

local function Pixel(button)
    local _, h = GetPhysicalScreenSize()
    local scale = button:GetEffectiveScale()
    if not (h and h > 0 and scale and scale > 0) then return 1 end
    return 768 / h / scale
end

local function LayoutEdges(e, button)
    local t = (db().border or 0) * Pixel(button)
    e.top:SetHeight(t); e.bottom:SetHeight(t)
    e.left:SetWidth(t); e.right:SetWidth(t)
end

local function PaintBorder(button)
    local e = buttons[button]
    if not e then return end
    local ib = button.IconBorder
    local on = (db().border or 0) > 0
    if not on then
        e:Hide()
        if ib then ib:SetAlpha(1) end
        return
    end
    if ib then ib:SetAlpha(0) end
    if ib and ib:IsShown() then
        -- items that don't match the bag search (or the current context) are
        -- greyed out by Baganator: our border fades with them
        local so, co = button.searchOverlay, button.ItemContextOverlay
        local dim = (so and so:IsShown()) or (co and co:IsShown())
        e:SetAlpha(dim and 0.3 or 1)
        local r, g, b = ib:GetVertexColor()
        for _, t in ipairs(e.edges) do t:SetColorTexture(r or 1, g or 1, b or 1, 1) end
        LayoutEdges(e, button)
        e:Show()
    else
        e:Hide()
    end
end

-------------------------------------------------------------------------------
-- Items that stay grey: the game locks items for a moment while gear is
-- swapped or bags are sorted. Baganator remembers "was locked" from when it
-- painted the slot, and every later refresh of the slot icons greys it again
-- although the lock is long gone. So whenever an icon turns grey, the slot's
-- real lock is looked up; while it is locked, twice a second until it is free.
-- Junk stays grey (Baganator's own setting).
-------------------------------------------------------------------------------
local RECHECK = 0.5
local waiting, waitTimer = {}, false      -- [button] = true: grey, lock still on
local clearing = false

-- true / false = locked or not, nil = not a slot of the open bags or bank
local function Locked(button)
    local loc = button.BGR and button.BGR.itemLocation
    local bag, slot = loc and loc.bagID, loc and loc.slotIndex
    if not (bag and slot) then return nil end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    return info and info.isLocked and true or false
end

local Recheck
local function WaitFor(button)
    waiting[button] = true
    if waitTimer then return end
    waitTimer = true
    C_Timer.After(RECHECK, Recheck)
end

local function CheckGrey(button)
    if clearing or not button.icon then return end
    if button.BGR and button.BGR.persistIconGrey then waiting[button] = nil return end
    local locked = Locked(button)
    if locked == false then
        waiting[button] = nil
        button.BGR.blizzLocked = false
        clearing = true
        button.icon:SetDesaturated(false)
        clearing = false
    elseif locked then
        WaitFor(button)
    else
        waiting[button] = nil
    end
end

function Recheck()
    waitTimer = false
    local now = waiting
    waiting = {}
    for button in pairs(now) do
        if button.icon and button.icon:IsDesaturated() then CheckGrey(button) end
    end
end

local function SetupButton(button)
    if buttons[button] then return end
    if button.icon then
        hooksecurefunc(button.icon, "SetDesaturated", function(_, on)
            if on then CheckGrey(button) end
        end)
        if button.icon:IsDesaturated() then CheckGrey(button) end
    end
    local e = CreateFrame("Frame", nil, button)
    e:SetAllPoints()
    e:SetFrameLevel(button:GetFrameLevel() + 2)
    local function Edge() return e:CreateTexture(nil, "OVERLAY", nil, 6) end
    e.top, e.bottom, e.left, e.right = Edge(), Edge(), Edge(), Edge()
    e.top:SetPoint("TOPLEFT"); e.top:SetPoint("TOPRIGHT")
    e.bottom:SetPoint("BOTTOMLEFT"); e.bottom:SetPoint("BOTTOMRIGHT")
    e.left:SetPoint("TOPLEFT"); e.left:SetPoint("BOTTOMLEFT")
    e.right:SetPoint("TOPRIGHT"); e.right:SetPoint("BOTTOMRIGHT")
    e.edges = { e.top, e.bottom, e.left, e.right }
    e:Hide()
    buttons[button] = e
    local ib = button.IconBorder
    if ib then
        -- the skin (or the game) colours and shows/hides the border: follow it
        local function Follow() PaintBorder(button) end
        hooksecurefunc(ib, "SetVertexColor", Follow)
        hooksecurefunc(ib, "Show", Follow)
        hooksecurefunc(ib, "Hide", Follow)
        if ib.SetShown then hooksecurefunc(ib, "SetShown", Follow) end
    end
    for _, key in ipairs({ "searchOverlay", "ItemContextOverlay" }) do
        local o = button[key]
        local function Follow() PaintBorder(button) end
        if o then
            hooksecurefunc(o, "Show", Follow)
            hooksecurefunc(o, "Hide", Follow)
            if o.SetShown then hooksecurefunc(o, "SetShown", Follow) end
        end
    end
    if button.Count then ApplyFont(button.Count) end
    PaintBorder(button)
end

-------------------------------------------------------------------------------
-- Baganator's skin listener: every region it makes
-------------------------------------------------------------------------------
local function OnRegion(details)
    local region, kind = details and details.region, details and details.regionType
    if not region then return end
    if kind == "ItemButton" then
        SetupButton(region)
    elseif kind == "CornerWidget" and region.IsObjectType and region:IsObjectType("FontString") then
        ApplyFont(region)
    end
end

-- Repaint everything we know (a setting changed)
function B.Apply()
    for fs in pairs(fontStrings) do ApplyFont(fs) end
    for button in pairs(buttons) do PaintBorder(button) end
end

local hooked = false
function B.Init()
    if hooked then return end
    local API = _G.Baganator and _G.Baganator.API
    if not (API and API.Skins and API.Skins.RegisterListener) then return end
    hooked = true
    API.Skins.RegisterListener(OnRegion)
    -- regions made before we were listening
    for _, details in ipairs(API.Skins.GetAllFrames() or {}) do OnRegion(details) end
end

function B.Available() return _G.Baganator ~= nil and _G.Baganator.API ~= nil end
