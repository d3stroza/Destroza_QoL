-- Destroza QoL - GearScore: the classic GearScoreLite number beside the
-- average item level that EllesmereUI shows on the character sheet and in the
-- inspect window ("61.63 · GS 812").
--
-- Formula: GearScoreLite (Mirrikat45), the one TacoTip and GearScore Forever
-- use, so the number matches what other players see on you. Per item:
--   (item level - A) / B * slot weight * 1.8618 * quality scale
-- with A and B by quality (own table up to item level 120). Enchants and gems
-- don't count. Hunters: melee weapons x0.3164, ranged x5.3224.
--
-- Lightweight: nothing runs on its own. It hooks EllesmereUI's item level text
-- and only calculates when EllesmereUI writes that text (sheet open, gear
-- changed, inspect data arrived).
local _, ns = ...

local G = {}
ns.GearScore = G

local GetItemInfo = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
local floor = math.floor

local SCALE = 1.8618
-- [quality] = { A, B }
local TABLE_HIGH = { [4] = { 91.45, 0.65 }, [3] = { 81.375, 0.8125 }, [2] = { 73, 1 } }       -- item level > 120
local TABLE_LOW  = { [4] = { 26, 1.2 }, [3] = { 0.75, 1.8 }, [2] = { 8, 2 }, [1] = { 0, 2.25 } } -- up to 120

local SLOT_WEIGHT = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 0.5625, INVTYPE_SHOULDER = 0.75, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1,
    INVTYPE_WAIST = 0.75, INVTYPE_LEGS = 1, INVTYPE_FEET = 0.75, INVTYPE_WRIST = 0.5625, INVTYPE_HAND = 0.75,
    INVTYPE_FINGER = 0.5625, INVTYPE_TRINKET = 0.5625, INVTYPE_CLOAK = 0.5625,
    INVTYPE_2HWEAPON = 2, INVTYPE_WEAPON = 1, INVTYPE_WEAPONMAINHAND = 1, INVTYPE_WEAPONOFFHAND = 1,
    INVTYPE_SHIELD = 1, INVTYPE_HOLDABLE = 1,
    INVTYPE_RANGED = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164, INVTYPE_THROWN = 0.3164, INVTYPE_RELIC = 0.3164,
}

-- Shirt (4) and tabard (19) don't count.
local SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local SLOT_NAME = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
    [9] = "Wrist", [10] = "Hands", [11] = "Finger 1", [12] = "Finger 2", [13] = "Trinket 1", [14] = "Trinket 2",
    [15] = "Back", [16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged",
}

-- Colors per 400 points (the Classic scale TacoTip uses for Classic Era).
local COLORS = {
    { 0.62, 0.62, 0.62 }, -- grey
    { 1, 1, 1 },          -- white
    { 0.12, 1, 0 },       -- green
    { 0, 0.44, 0.87 },    -- blue
    { 0.64, 0.21, 0.93 }, -- purple
    { 1, 0.5, 0 },        -- orange
}
local BRACKET = 400

function G.Color(score)
    local c = COLORS[math.min(#COLORS, floor((score or 0) / BRACKET) + 1)]
    return c[1], c[2], c[3]
end

local function Hex(score)
    local r, g, b = G.Color(score)
    return string.format("ff%02x%02x%02x", r * 255, g * 255, b * 255)
end

-- Score of one item (no slot extras). nil while the item isn't cached yet.
function G.ItemScore(link)
    local _, _, quality, ilvl, _, _, _, _, equipLoc = GetItemInfo(link)
    if not quality or not ilvl then return nil end
    local weight = SLOT_WEIGHT[equipLoc]
    if not weight then return 0, equipLoc end
    local qScale = 1
    if quality == 5 then qScale, quality = 1.3, 4
    elseif quality == 1 or quality == 0 then qScale, quality = 0.005, 2
    elseif quality == 7 then quality, ilvl = 3, 187.05 end
    local t = (ilvl > 120 and TABLE_HIGH or TABLE_LOW)[quality]
    if not t then return 0, equipLoc end
    local s = floor((ilvl - t[1]) / t[2] * weight * SCALE * qScale)
    return s > 0 and s or 0, equipLoc
end

-- GearScore of a unit ("player", the inspect unit). Second value: list of
-- { slot, score } per item; third: true if an item wasn't cached yet.
function G.UnitScore(unit)
    if not unit or not UnitExists(unit) then return 0, {}, false end
    local hunter = select(2, UnitClass(unit)) == "HUNTER"
    local links, locs = {}, {}
    for _, id in ipairs(SLOTS) do
        local link = GetInventoryItemLink(unit, id)
        if link then
            links[id] = link
            locs[id] = select(4, C_Item.GetItemInfoInstant(link))
        end
    end
    -- two two-handers (Titan's Grip): each counts half
    local titan = locs[16] == "INVTYPE_2HWEAPON" and locs[17] == "INVTYPE_2HWEAPON"
    local total, parts, missing = 0, {}, false
    for _, id in ipairs(SLOTS) do
        local link = links[id]
        if link then
            local s = G.ItemScore(link)
            if not s then
                missing = true
            else
                if titan and (id == 16 or id == 17) then s = s * 0.5 end
                if hunter then
                    if id == 16 or id == 17 then s = s * 0.3164 elseif id == 18 then s = s * 5.3224 end
                end
                total = total + s
                parts[#parts + 1] = { id = id, score = floor(s), link = link }
            end
        end
    end
    return floor(total), parts, missing
end

--------------------------------------------------------------------------------
-- Hooking EllesmereUI's item level texts
--------------------------------------------------------------------------------
local base = {}      -- [fontstring] = EllesmereUI's own text ("61.63")
local unitOf = {}    -- [fontstring] = function returning the unit
local hooked = {}
local retries = {}
local writing

local function On() return ns.db and ns.db.gearScore and ns.db.gearScore.enabled end

local Apply
local function Retry(fs)
    retries[fs] = (retries[fs] or 0) + 1
    if retries[fs] > 6 then return end
    C_Timer.After(0.4, function() Apply(fs) end)
end

function Apply(fs)
    local text = base[fs]
    if not text or text == "" then return end
    local out = text
    if On() then
        local score, _, missing = G.UnitScore(unitOf[fs]())
        if score > 0 then
            out = text .. "  ·  |c" .. Hex(score) .. "GS " .. score .. "|r"
        end
        if missing then Retry(fs) else retries[fs] = nil end
    end
    writing = true
    fs:SetText(out)
    writing = nil
end

local function Hook(fs, unitFn)
    if hooked[fs] then return end
    hooked[fs] = true
    unitOf[fs] = unitFn
    base[fs] = fs:GetText()
    hooksecurefunc(fs, "SetFormattedText", function(self)
        if writing then return end
        base[self] = self:GetText()
        retries[self] = nil
        Apply(self)
    end)
    hooksecurefunc(fs, "SetText", function(self, t)
        if writing then return end
        base[self] = t
    end)
    Apply(fs)
end

local function IsIlvl(t) return type(t) == "string" and t:match("^%d+%.%d%d$") end

-- The first font string under `parent`'s child frames that shows "61.63".
local function FindIlvlText(parent, skip)
    if not parent then return end
    for _, child in ipairs({ parent:GetChildren() }) do
        if not skip or not skip[child] then
            for _, r in ipairs({ child:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == "FontString" and IsIlvl(r:GetText()) then
                    return r, child
                end
            end
        end
    end
end

-- Character sheet: the line above the stats list, with a per slot tooltip.
local charFS
local function ShowTooltip(host)
    if not (On() and charFS) then return end
    local score, parts = G.UnitScore("player")
    if score <= 0 then return end
    if EllesmereUI and EllesmereUI.HideWidgetTooltip then EllesmereUI.HideWidgetTooltip() end
    GameTooltip:SetOwner(host, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Equipped Item Level " .. (base[charFS] or ""), 1, 1, 1)
    local r, g, b = G.Color(score)
    GameTooltip:AddDoubleLine("GearScore", score, 1, 0.82, 0, r, g, b)
    GameTooltip:AddLine(" ")
    table.sort(parts, function(a, c) return a.id < c.id end)
    for _, p in ipairs(parts) do
        local q = select(3, GetItemInfo(p.link))
        local qr, qg, qb = 1, 1, 1
        if q and C_Item.GetItemQualityColor then qr, qg, qb = C_Item.GetItemQualityColor(q) end
        GameTooltip:AddDoubleLine(SLOT_NAME[p.id] or p.id, p.score, 0.8, 0.8, 0.8, qr, qg, qb)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("GearScoreLite formula (as TacoTip / GearScore Forever)", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function FindCharacter()
    if charFS then return true end
    local box = _G.CharacterStatsPaneScrollBox
    if not box then return false end
    local skip = { [box.ScrollBox or 0] = true, [box.ScrollBar or 0] = true }
    local fs, host = FindIlvlText(box, skip)
    if not fs then return false end
    charFS = fs
    Hook(fs, function() return "player" end)
    host:HookScript("OnEnter", ShowTooltip)
    host:HookScript("OnLeave", function() if GameTooltip:GetOwner() == host then GameTooltip:Hide() end end)
    return true
end

-- Inspect window: the line under the level text.
local inspFS
local function FindInspect()
    if inspFS then return true end
    local frame = _G.InspectFrame
    if not frame then return false end
    local fs = FindIlvlText(frame)
    if not fs then return false end
    inspFS = fs
    Hook(fs, function() return frame.unit end)
    return true
end

-- EllesmereUI writes its text right after the window shows: look a moment later.
local function Look(find, tries)
    if find() then return end
    tries = (tries or 0) + 1
    if tries <= 5 then C_Timer.After(0.2, function() Look(find, tries) end) end
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(self, event, arg1)
    if event == "INSPECT_READY" then
        if _G.InspectFrame and not inspFS then Look(FindInspect) end
        if inspFS then self:UnregisterEvent("INSPECT_READY") end
    end
end)

function G.Update()
    for fs in pairs(hooked) do Apply(fs) end
end

function G.Available()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUIBlizzardSkin") or false
end

function G.Init()
    if _G.CharacterFrame then
        _G.CharacterFrame:HookScript("OnShow", function() Look(FindCharacter) end)
    end
    ev:RegisterEvent("INSPECT_READY")
end
