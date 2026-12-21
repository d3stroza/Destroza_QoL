-- Destroza QoL - Mount Gear: while you ride, ItemRack puts on your mount set,
-- and in a Desert zone your desert set instead. Dismounting brings the gear
-- you wore before back. Not in dungeons, raids, battlegrounds or on a taxi.
--
-- Desert zones: the areas of the game's Desert area group (the one the biome
-- item effects use), the same list EllesmereUI's "Show Current Biome" uses.
-- Names come from C_Map.GetAreaInfo, so every client language works.
--
-- The swap runs through ItemRack's own event stack under the event name
-- "Destroza Mount Gear", so it layers with ItemRack's other events (zones,
-- drinking ...) like ItemRack's own Mounted event. That event is a plain Buff
-- event that ItemRack never fires by itself (no Script event: ItemRack deletes
-- those for the whole account when a character that did not approve them logs
-- out). This file does the swapping; nothing runs while the option is off.
local _, ns = ...

local M = {}
ns.MountGear = M

local EVENT = "Destroza Mount Gear"
M.NONE = "None"
M.SAME = "Same as mount set"

-- AreaGroupMember of the Desert group (9097), from EllesmereUI's BiomeData.
local DESERT_IDS = { 3, 4, 14, 17, 400, 405, 440, 1176, 1337, 1377, 1637, 3428, 3429, 3478, 16017, 16076, 16115 }
local desert -- [zone name] = true, built when first needed

local active   -- set we put on; false = none; nil = unknown (just logged in)
local ticker, pending
local f = CreateFrame("Frame")

local function IR()
    local IR = _G.ItemRack
    return IR and IR.ScriptEventEquip and IR.ScriptEventUnequip and _G.ItemRackUser
        and _G.ItemRackUser.Sets and _G.ItemRackEvents and IR or nil
end

function M.Available() return IR() ~= nil end

-- This character's ItemRack sets (without ItemRack's internal "~" sets).
function M.Sets()
    local t = {}
    if IR() then
        for name in pairs(ItemRackUser.Sets) do
            if type(name) == "string" and name:sub(1, 1) ~= "~" then t[#t + 1] = name end
        end
        table.sort(t)
    end
    return t
end

local function IsDesert()
    if not desert or not next(desert) then
        desert = {}
        for _, id in ipairs(DESERT_IDS) do
            local name = C_Map.GetAreaInfo(id)
            if name then desert[name] = true end
        end
    end
    return desert[GetRealZoneText() or ""] and true or false
end
M.IsDesert = IsDesert

local function Exists(name)
    return name and name ~= M.NONE and name ~= M.SAME and ItemRackUser.Sets[name] and name or nil
end

-- The set that should be on right now, or false.
local function Wanted()
    local o = ns.db.mountGear
    if not (o.enabled and IR()) then return false end
    if ItemRackUser.EnableEvents == "OFF" then return false end
    if not IsMounted() or UnitOnTaxi("player") or UnitIsDeadOrGhost("player") then return false end
    local _, kind = IsInInstance()
    if kind and kind ~= "none" then return false end
    local mountSet = Exists(o.mountSet)
    if IsDesert() then
        if o.desertSet == M.SAME then return mountSet or false end
        return Exists(o.desertSet) or false
    end
    return mountSet or false
end

-- ItemRack's event for our layer: a Buff event that never fires on its own;
-- Unequip = 1 so leaving the layer puts the earlier gear back.
local function EnsureEvent()
    local e = ItemRackEvents[EVENT]
    if type(e) ~= "table" or e.Type ~= "Buff" then
        ItemRackEvents[EVENT] = { Type = "Buff", Buff = EVENT, Unequip = 1 }
    end
end

local function StopTicker()
    if ticker then ticker:Cancel(); ticker = nil end
end

local Check
local function Later(sec)
    if pending then return end
    pending = true
    C_Timer.After(sec, function() pending = nil; Check() end)
end

function Check()
    local R = IR()
    if not R then return end
    local want = Wanted()
    if want == active then return end
    if R.IsAutomaticSwapBlocked and R.IsAutomaticSwapBlocked() then
        Later(1) -- loading screen, summon ...: try again in a moment
        return
    end
    if want then
        EnsureEvent()
        ItemRackUser.Events.Set = ItemRackUser.Events.Set or {}
        ItemRackUser.Events.Set[EVENT] = want
        R.ScriptEventEquip(EVENT, want)
        -- catches a dismount the aura events miss (e.g. on a flight path)
        if not ticker then ticker = C_Timer.NewTicker(1, Check) end
    else
        local state = ItemRackUser.EventState
        if active or (state and state.byEvent and state.byEvent[EVENT]) then
            R.ScriptEventUnequip(EVENT)
        end
        if ItemRackUser.Events.Set then ItemRackUser.Events.Set[EVENT] = nil end
        StopTicker()
    end
    active = want
end
M.Check = Check

f:SetScript("OnEvent", function()
    Check()
    -- IsMounted() can lag a little behind the mount aura
    Later(0.8)
end)

function M.Update()
    local on = ns.db.mountGear.enabled and IR()
    if on then
        f:RegisterEvent("PLAYER_ENTERING_WORLD")
        f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        f:RegisterUnitEvent("UNIT_AURA", "player")
        pcall(f.RegisterEvent, f, "PLAYER_MOUNT_DISPLAY_CHANGED")
    else
        f:UnregisterAllEvents()
    end
    -- turned off: take our layer off again (also one left from the last session)
    Check()
    if not on then StopTicker() end
end

function M.Init()
    if not IR() then return end
    M.Update()
end
