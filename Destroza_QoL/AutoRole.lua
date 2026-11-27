-- Destroza QoL - Auto Role (Warrior)
-- Sets your role to Tank while most of your talent points are in Protection,
-- otherwise (optional) back to Damage. Sets both the group role (raid frames,
-- role icon) and the Group Finder roles you sign up with.
-- The talent trees are read from Naowh Forever's Training Planner when it is
-- loaded (always today's tree); otherwise from a snapshot below.
local _, ns = ...

local WARRIOR = 1
local PROT_TREE = 3

-- Warrior talent node -> tree (1 Arms, 2 Fury, 3 Protection), game build 1.60.1.
local SNAPSHOT = {
    [105926]=2, [105927]=2, [105928]=2, [105930]=2, [105931]=2, [105932]=2, [105933]=2, [105934]=2,
    [105935]=2, [105937]=2, [105938]=2, [105939]=2, [105941]=1, [105942]=1, [105944]=1, [105945]=1,
    [105947]=1, [105948]=1, [105949]=1, [105950]=1, [105951]=1, [105952]=1, [105953]=2, [105954]=1,
    [105955]=1, [105956]=1, [105957]=1, [105958]=1, [105959]=3, [105961]=3, [105962]=3, [105963]=3,
    [105964]=3, [105965]=3, [105966]=3, [105967]=3, [105968]=3, [105969]=3, [105970]=3, [105971]=3,
    [105972]=3, [105974]=3, [105975]=3, [105976]=3, [105977]=2, [105978]=2, [110524]=1, [110856]=3,
    [110857]=2, [110858]=1, [113569]=2, [113570]=3, [113636]=2,
}

local nodeTrees
local function NodeTrees()
    if nodeTrees then return nodeTrees end
    local nf = _G.NaowhForever
    local tree = nf and nf.TrainingBuilds and nf.TrainingBuilds[WARRIOR]
    local C = nf and nf.Training and nf.Training.C
    if tree and tree.talents and C and C.NODE_COLUMN then
        local map = {}
        for node, t in pairs(tree.talents) do map[node] = t[C.NODE_COLUMN] end
        nodeTrees = map
        return map
    end
    nodeTrees = SNAPSHOT
    return SNAPSHOT
end

-- Points per tree; returns the tree with the most points (nil if none spent).
local function MainTree()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return nil end
    local config = C_ClassTalents.GetActiveConfigID()
    if not config then return nil end
    local spent = { 0, 0, 0 }
    for node, col in pairs(NodeTrees()) do
        local info = C_Traits.GetNodeInfo(config, node)
        local rank = info and info.activeRank or 0
        if spent[col] then spent[col] = spent[col] + rank end
    end
    local best, bestPts = nil, 0
    for col = 1, 3 do
        if spent[col] > bestPts then best, bestPts = col, spent[col] end
    end
    return best, spent
end

local function WantedRole()
    local tree = MainTree()
    if not tree then return nil end
    if tree == PROT_TREE then return "TANK" end
    if ns.db.role.backToDamage then return "DAMAGER" end
    return nil
end

local lastAnnounced

local function Apply()
    if not ns.db.role.enabled then return end
    if InCombatLockdown() then ns.roleFrame:RegisterEvent("PLAYER_REGEN_ENABLED") return end

    local role = WantedRole()
    if not role then return end
    local changed = false

    -- Group role (shown on unit/raid frames)
    if IsInGroup() and UnitSetRole and UnitGroupRolesAssigned then
        local cur = UnitGroupRolesAssigned("player")
        if (not issecretvalue or not issecretvalue(cur)) and cur ~= role then
            UnitSetRole("player", role)
            changed = true
        end
    end

    -- Group Finder sign-up roles
    if GetLFGRoles and SetLFGRoles then
        local leader, tank, healer, dps = GetLFGRoles()
        local wantTank, wantDps = role == "TANK", role == "DAMAGER"
        if tank ~= wantTank or dps ~= wantDps or healer then
            SetLFGRoles(leader and true or false, wantTank, false, wantDps)
            changed = true
        end
    end

    if changed and ns.db.role.notify and lastAnnounced ~= role then
        ns.Print("Role set to " .. (role == "TANK" and "|cff4fa3ffTank|r" or "|cffff4040Damage|r") .. ".")
    end
    lastAnnounced = role
end

-- Talent events come in bursts: run once, a moment after the last one.
local pending
local function Queue()
    if pending then return end
    pending = true
    C_Timer.After(1, function() pending = false; Apply() end)
end

ns.roleFrame = CreateFrame("Frame")
ns.roleFrame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_REGEN_ENABLED" then self:UnregisterEvent(event) end
    Queue()
end)

-- Only a Warrior with the feature on listens to anything: on joining a group
-- and when talents change. Nothing runs in between.
local EVENTS = { "GROUP_JOINED", "TRAIT_CONFIG_UPDATED", "CHARACTER_POINTS_CHANGED" }

function ns.UpdateAutoRole()
    local f = ns.roleFrame
    local _, _, classID = UnitClass("player")
    local on = ns.db.role.enabled and classID == WARRIOR
    for _, e in ipairs(EVENTS) do
        if on then pcall(f.RegisterEvent, f, e) else pcall(f.UnregisterEvent, f, e) end
    end
    if on then lastAnnounced = nil; Queue() end
end

function ns.InitAutoRole() ns.UpdateAutoRole() end
