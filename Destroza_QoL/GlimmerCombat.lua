-- Destroza QoL - Glimmer in combat: Naowh's Glimmer (the effect on herbs, ore,
-- chests, quest objects ...) always rests in combat. This keeps it going in the
-- open world, with Naowh's own effects, colors and settings. Naowh's files and
-- settings stay as they are; in dungeons, raids and battlegrounds nothing changes.
--
-- How: the effect hangs on the nameplate the game gives the object it would
-- interact with (unit "softinteract"). Naowh closes that nameplate (a CVar) on
-- PLAYER_REGEN_DISABLED, just before the game locks CVars. It is opened again
-- right there, and given back the way Naowh wants it once combat ends.
-- Naowh draws nothing in combat, so an effect of our own is shown until then.
-- The events below are only registered while in combat.
local _, ns = ...

local M = {}
ns.GlimmerCombat = M

local UNIT = "softinteract"
local BAR_PARTS = { "HealthBarsContainer", "LevelFrame", "PlayerLevelDiffFrame" }
local COMBAT_EVENTS = { "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_LOOT" }

local N, G              -- NaowhForever, its Glimmer
local ev, watch, fx, line
local active = false    -- in combat and lighting
local entering = false  -- between PLAYER_REGEN_DISABLED and the lockdown
local opened = false    -- we hold the nameplate CVar open
local naowhOpen = false -- what Naowh last set it to
local plate, shown, barOwner
local read, last = {}, nil

local function Enabled()
    return ns.db.glimmerCombat and ns.db.glimmerCombat.enabled and true or false
end

function M.Available()
    local n = _G.NaowhForever
    local g = n and n.Glimmer
    return g and g.Settings and g.C and g.C.PLATE_CVAR and g.Style and g.Lighting and g.StyleOf and g.Plain
        and g.Target and g.Target.Read and g.Target.Wanted and g.Target.Reach
        and g.Effects and g.Effects.New and g.Effects.Set and g.Effects.Start
        and g.CVars and g.CVars.SetPlate and true or false
end

local function WritePlate(open)
    local value = open and "1" or "0"
    if C_CVar.GetCVar(G.C.PLATE_CVAR) ~= value then C_CVar.SetCVar(G.C.PLATE_CVAR, value) end
end

local function SoftPlate()
    local to = C_NamePlate.GetNamePlateForUnit(UNIT)
    if G.Plain(to) and to then return to end
end

local function Release()
    if barOwner then
        for _, name in ipairs(BAR_PARTS) do if barOwner[name] then barOwner[name]:SetAlpha(1) end end
        barOwner = nil
    end
    if not plate then return end
    fx:Hide()
    fx:ClearAllPoints()
    fx:SetParent(nil)
    watch:Hide()
    plate, shown = nil, nil
end

-- What the object is. The game can hide unit data from addons in combat; an
-- object that was read before (when combat started) then keeps what was read.
local function Read()
    local ok, info = pcall(G.Target.Read, UNIT, read)
    if ok and info then
        last = {}
        for k, v in pairs(info) do last[k] = v end
        return last
    end
    if not ok or not G.Plain(UnitGUID(UNIT)) then return last end
end

local function Paint(info)
    local S, St = G.Settings, G.Style
    local color = info.tier and S.Get("skillColors") and St.TIER_RGB[info.tier] or S.Get(info.category .. "Color")
    G.Effects.Set(fx, G.StyleOf(info.category), color, S.Get("brightness"), S.Get("size"), info.ready, info.locked)
    local text, rgb
    if info.category == "quest" then
        text, rgb = info.line, St.QUEST_LINE_RGB
    elseif info.tier and G.Target.TierText then
        text, rgb = G.Target.TierText(info.category, info.need, info.tier), St.TIER_RGB[info.tier]
    end
    if text and rgb and S.Get("showLine") then
        line:SetText(text)
        line:SetTextColor(rgb.r, rgb.g, rgb.b)
        line:Show()
    else
        line:Hide()
    end
end

local function OnWatch(self, elapsed)
    self.since = (self.since or 0) + elapsed
    if self.since < 0.2 then return end
    self.since = 0
    if not shown then return end
    local ready = G.Target.Reach(UNIT)
    if ready ~= shown.ready then
        shown.ready = ready
        Paint(shown)
    end
end

local function Build()
    if fx then return end
    fx = G.Effects.New(UIParent)
    fx:Hide()
    line = N.Font(fx, G.Style.LINE_SIZE)
    local parts = N.Shared and N.Shared.Parts
    if parts and parts.HudText then parts.HudText(line) end
    watch = CreateFrame("Frame")
    watch:Hide()
    watch:SetScript("OnUpdate", OnWatch)
end

local function Evaluate()
    if not active then return end
    Release()
    if not Enabled() or not G.Lighting() or IsInInstance() then return end
    local info = Read()
    if not info or not G.Target.Wanted(info.category) then return end
    local S, St = G.Settings, G.Style
    if info.locked and S.Get("hideLocked") then return end
    local to = SoftPlate()
    if not to then return end
    Build()
    local giver = info.category == "giver"
    local y = St.PLATE_Y
    if giver then y = y + S.Get("giverOffset") elseif info.category == "bobber" then y = St.BOBBER_Y end
    fx:SetParent(to)
    local level = to:GetFrameLevel()
    if G.Plain(level) then fx:SetFrameLevel(math.max(level - 1, 0)) end
    fx:SetIgnoreParentAlpha(true)
    fx:ClearAllPoints()
    fx:SetPoint("CENTER", to, "CENTER", 0, y)
    line:ClearAllPoints()
    line:SetPoint("TOP", to, "BOTTOM", 0, St.LINE_Y)
    if (info.category == "corpse" or (giver and S.Get("giverHideBar"))) and to.UnitFrame then
        barOwner = to.UnitFrame
        for _, name in ipairs(BAR_PARTS) do if barOwner[name] then barOwner[name]:SetAlpha(0) end end
    end
    plate, shown = to, info
    Paint(info)
    G.Effects.Start(fx)
    fx:Show()
    watch:Show()
end

local function Begin()
    if active or not Enabled() or not G.Lighting() or IsInInstance() then return end
    active, last = true, nil
    if not InCombatLockdown() then
        entering, opened = true, true
        Read()   -- while the game still tells everything
        WritePlate(true)
    end
    for _, e in ipairs(COMBAT_EVENTS) do ev:RegisterEvent(e) end
    -- next frame: Naowh has let go of the nameplate by then
    C_Timer.After(0, function()
        entering = false
        Evaluate()
    end)
end

local function Finish()
    Release()
    active, entering, last = false, false, nil
    for _, e in ipairs(COMBAT_EVENTS) do ev:UnregisterEvent(e) end
end

-- After combat Naowh takes over again: its nameplate setting as it last set it.
-- With Glimmer turned off meanwhile, Naowh has put the game's own value back.
local function GiveBack()
    if not opened or active or InCombatLockdown() then return end
    opened = false
    if G.Lighting() then WritePlate(naowhOpen) end
end

local function OnNaowhPlate(open)
    if InCombatLockdown() then return end   -- Naowh's call did nothing
    naowhOpen = open and true or false
    if entering then
        WritePlate(true)
    elseif active then
        Finish()   -- combat is over and Naowh is about to draw: let go first
    end
end

local function OnEvent(_, event, unit)
    if event == "PLAYER_REGEN_DISABLED" then
        Begin()
    elseif event == "PLAYER_REGEN_ENABLED" then
        Finish()
        C_Timer.After(0, GiveBack)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local gone = plate and C_NamePlate.GetNamePlateForUnit(unit)
        if gone and G.Plain(gone) and gone == plate then Release() end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if not plate then Evaluate() end
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        last = nil
        Evaluate()
    elseif event == "UNIT_LOOT" then
        if shown and shown.category == "corpse" or not shown then Evaluate() end
    end
end

-- Option changed. The game locks the nameplate setting in combat, so switched
-- on in a fight it starts with the next one.
function M.Update()
    if not ev then return end
    if Enabled() then
        ev:RegisterEvent("PLAYER_REGEN_DISABLED")
        ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        ev:UnregisterEvent("PLAYER_REGEN_DISABLED")
        Finish()
        if not opened then ev:UnregisterEvent("PLAYER_REGEN_ENABLED") end
    end
end

function M.Init()
    if not M.Available() then return end
    N = _G.NaowhForever
    G = N.Glimmer
    ev = CreateFrame("Frame")
    ev:SetScript("OnEvent", OnEvent)
    hooksecurefunc(G.CVars, "SetPlate", OnNaowhPlate)
    M.Update()
end
