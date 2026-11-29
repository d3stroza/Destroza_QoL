-- Destroza QoL - Duo loot: Free for All while the group is exactly your duo
-- pair (two characters, e.g. on your two accounts) and you lead it. A third
-- player joins: the loot method you had before comes back. Only the group
-- leader can change the loot method, so this works on the leading character.
-- Events are only registered while the option is on.
local _, ns = ...

local M = {}
ns.DuoLoot = M

local f = CreateFrame("Frame")
local EVENTS = { "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_REGEN_ENABLED" }

local function FullName(unit)
    local name, realm = UnitName(unit)
    if not name then return nil end
    if not realm or realm == "" then realm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName() end
    return name .. "-" .. realm
end

-- you plus exactly one other player, both on the duo list
local function IsDuo()
    local o = ns.db.duoLoot
    if IsInRaid() or not IsInGroup() or GetNumGroupMembers() ~= 2 then return false end
    local me, other = FullName("player"), FullName("party1")
    return me and other and o.names[me] and o.names[other] and true or false
end

local function FFA() return Enum and Enum.LootMethod and Enum.LootMethod.Freeforall end

local function Update()
    local o = ns.db.duoLoot
    if not o.enabled or InCombatLockdown() or not IsInGroup() or not UnitIsGroupLeader("player") then return end
    if not (C_PartyInfo and C_PartyInfo.GetLootMethod and C_PartyInfo.SetLootMethod) then return end
    local ffa = FFA()
    if not ffa then return end
    local now = C_PartyInfo.GetLootMethod()
    if IsDuo() then
        if now ~= ffa and (not C_PartyInfo.IsLootMethodAvailable or C_PartyInfo.IsLootMethodAvailable(ffa)) then
            o.prev = now
            if C_PartyInfo.SetLootMethod(ffa) and o.notify then ns.Print("duo group: loot set to Free for All.") end
        end
    elseif o.prev and now == ffa then
        -- someone else joined: back to the loot method from before
        local prev = o.prev
        o.prev = nil
        if (not C_PartyInfo.IsLootMethodAvailable or C_PartyInfo.IsLootMethodAvailable(prev)) and C_PartyInfo.SetLootMethod(prev) then
            if o.notify then ns.Print("not just your duo any more: loot method set back.") end
        end
    end
end

f:SetScript("OnEvent", function() C_Timer.After(0.5, Update) end)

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
    for k in pairs(ns.db.duoLoot.names) do list[#list + 1] = (k:match("^(.-)%-") or k) end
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

function M.Init() M.Update() end
