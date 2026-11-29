-- Destroza QoL - Duo FFA: Free for All while the group is exactly your duo
-- pair (two characters, e.g. on your two accounts) and you lead it. A third
-- player joins: the loot method you had before comes back. Only the group
-- leader can change the loot method, so this works on the leading character.
-- Events are only registered while the option is on.
local _, ns = ...

local M = {}
ns.DuoLoot = M

local f = CreateFrame("Frame")
local EVENTS = { "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_REGEN_ENABLED" }

-- Character names only (the duo is on one realm), compared case-insensitively.
local function Key(name) return name and strtrim(name):lower() or nil end
local function FullName(unit)
    local name = UnitName(unit)
    return name
end

-- Gerrit's duo pair, set up once on these characters (both accounts)
local SEED = { "Nilajah Destroza", "Niljin Destoroyah" }

-- you plus exactly one other player, both on the duo list
local function IsDuo()
    local o = ns.db.duoLoot
    if IsInRaid() or not IsInGroup() or GetNumGroupMembers() ~= 2 then return false end
    local me, other = Key(FullName("player")), Key(FullName("party1"))
    if not (me and other) then return false end
    local has = {}
    for k in pairs(o.names) do has[Key(k)] = true end
    return has[me] and has[other] and true or false
end

local function FFA() return Enum and Enum.LootMethod and Enum.LootMethod.Freeforall end

-- After asking the server for a change, wait for its answer: the loot method
-- only changes a moment later, and the roster sends several events at once.
local waitUntil = 0

local function Update()
    local o = ns.db.duoLoot
    if GetTime() < waitUntil then return end
    if not o.enabled or InCombatLockdown() or not IsInGroup() or not UnitIsGroupLeader("player") then return end
    if not (C_PartyInfo and C_PartyInfo.GetLootMethod and C_PartyInfo.SetLootMethod) then return end
    local ffa = FFA()
    if not ffa then return end
    local now = C_PartyInfo.GetLootMethod()
    if IsDuo() then
        if now ~= ffa and (not C_PartyInfo.IsLootMethodAvailable or C_PartyInfo.IsLootMethodAvailable(ffa)) then
            o.prev = now
            waitUntil = GetTime() + 3
            if C_PartyInfo.SetLootMethod(ffa) and o.notify then ns.Print("Duo FFA: loot set to Free for All.") end
        end
    elseif o.prev and now == ffa then
        -- someone else joined: back to the loot method from before
        local prev = o.prev
        o.prev = nil
        waitUntil = GetTime() + 3
        if (not C_PartyInfo.IsLootMethodAvailable or C_PartyInfo.IsLootMethodAvailable(prev)) and C_PartyInfo.SetLootMethod(prev) then
            if o.notify then ns.Print("Duo FFA: not just your duo any more, loot method set back.") end
        end
    end
end

-- one check per burst of roster events
local queued = false
f:SetScript("OnEvent", function()
    if queued then return end
    queued = true
    C_Timer.After(0.5, function() queued = false; Update() end)
end)

-- the current group (you + one player) becomes the duo pair
function M.UseCurrentGroup()
    if IsInRaid() or GetNumGroupMembers() ~= 2 then
        ns.Print("group up with just your duo partner first, then click again.")
        return false
    end
    local o = ns.db.duoLoot
    wipe(o.names)
    o.names[FullName("player")] = true
    o.names[FullName("party1")] = true
    Update()
    return true
end

function M.PairText()
    local list = {}
    for k in pairs(ns.db.duoLoot.names) do list[#list + 1] = k end
    table.sort(list)
    return #list > 0 and table.concat(list, " + ") or nil
end

function M.Update()
    local on = ns.db.duoLoot.enabled
    for _, e in ipairs(EVENTS) do
        if on then pcall(f.RegisterEvent, f, e) else f:UnregisterEvent(e) end
    end
    if on then Update() end
end

function M.Init()
    local o = ns.db.duoLoot
    if not o.seeded and not next(o.names) then
        local me = Key(UnitName("player"))
        for _, n in ipairs(SEED) do
            if Key(n) == me then
                for _, m in ipairs(SEED) do o.names[m] = true end
                o.enabled = true
                break
            end
        end
    end
    o.seeded = true
    -- pairs saved by v1.24.0 carried the realm: keep the name only
    local fix = {}
    for k in pairs(o.names) do
        local short = k:match("^(.-)%-")
        if short then fix[k] = short end
    end
    for k, short in pairs(fix) do o.names[k] = nil; o.names[short] = true end
    M.Update()
end
