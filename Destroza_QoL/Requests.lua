-- Destroza QoL - Summons and requests from strangers (ideas from Leatrix Plus):
--   * accept summons automatically (optionally only from friends, guild and group)
--   * battlegrounds: release your spirit automatically when you die
--   * decline duels, group invites and guild invites from strangers
-- "Known" = friend, Battle.net friend, guild member or group member.
-- Events are only registered while their option is on.
local _, ns = ...

local M = {}
ns.Requests = M

local function Known(name, guid) return ns.IsKnownPlayer and ns.IsKnownPlayer(name, guid) end
local function Short(name) return name and (strsplit("-", name, 2)) or "?" end

-------------------------------------------------------------------------------
-- Summons
-------------------------------------------------------------------------------
local summon = CreateFrame("Frame")
local waitingSummon = false

local function TrySummon()
    local o = ns.db.summon
    if not (o.enabled and C_SummonInfo and C_SummonInfo.ConfirmSummon) then return end
    local left = C_SummonInfo.GetSummonConfirmTimeLeft and C_SummonInfo.GetSummonConfirmTimeLeft() or 1
    if left <= 0 then return end
    local who = C_SummonInfo.GetSummonConfirmSummoner and C_SummonInfo.GetSummonConfirmSummoner()
    if o.onlyKnown and not Known(who) then return end
    if UnitAffectingCombat("player") then
        -- can't be summoned in combat: try again when it ends
        waitingSummon = true
        summon:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    C_SummonInfo.ConfirmSummon()
    if StaticPopup_Hide then StaticPopup_Hide("CONFIRM_SUMMON") end
    if o.notify then
        local where = C_SummonInfo.GetSummonConfirmAreaName and C_SummonInfo.GetSummonConfirmAreaName()
        ns.Print(("summon from %s accepted%s."):format(Short(who), where and (" (" .. where .. ")") or ""))
    end
end

summon:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        if waitingSummon then waitingSummon = false; TrySummon() end
    else
        -- a short delay so the summon popup exists and can be closed
        C_Timer.After(0.2, TrySummon)
    end
end)

-------------------------------------------------------------------------------
-- Battlegrounds: release on death
-------------------------------------------------------------------------------
local release = CreateFrame("Frame")
local function InBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end

release:SetScript("OnEvent", function()
    if not (ns.db.bgRez.release and InBattleground()) then return end
    -- a soulstone or a reincarnation waits for you to choose
    if HasSoulstone and HasSoulstone() then return end
    C_Timer.After(0.4, function()
        if UnitIsDead("player") and not UnitIsGhost("player") and InBattleground() then
            RepopMe()
            if StaticPopup_Hide then StaticPopup_Hide("DEATH") end
        end
    end)
end)

-------------------------------------------------------------------------------
-- Block duels, group invites and guild invites from strangers
-------------------------------------------------------------------------------
local block = CreateFrame("Frame")
local function Note(what, who)
    if ns.db.block.notify then ns.Print(("declined %s from %s."):format(what, Short(who))) end
end

block:SetScript("OnEvent", function(_, event, a1, _, _, _, _, _, a7)
    local o = ns.db.block
    if event == "DUEL_REQUESTED" then
        if o.duels and not Known(a1) then
            CancelDuel()
            if StaticPopup_Hide then StaticPopup_Hide("DUEL_REQUESTED") end
            Note("a duel", a1)
        end
    elseif event == "PARTY_INVITE_REQUEST" then
        -- friends and guild stay allowed (and Accept Group Invites can take them)
        if o.party and not Known(a1, a7) then
            DeclineGroup()
            if StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
            Note("a group invite", a1)
        end
    elseif event == "GUILD_INVITE_REQUEST" then
        if o.guild and not Known(a1) then
            DeclineGuild()
            if StaticPopup_Hide then StaticPopup_Hide("GUILD_INVITE") end
            Note("a guild invite", a1)
        end
    end
end)

local function Toggle(frame, event, on)
    if on then pcall(frame.RegisterEvent, frame, event) else frame:UnregisterEvent(event) end
end

function M.Update()
    local db = ns.db
    Toggle(summon, "CONFIRM_SUMMON", db.summon.enabled)
    Toggle(release, "PLAYER_DEAD", db.bgRez.release)
    Toggle(block, "DUEL_REQUESTED", db.block.duels)
    Toggle(block, "PARTY_INVITE_REQUEST", db.block.party)
    Toggle(block, "GUILD_INVITE_REQUEST", db.block.guild)
end

function M.Init() M.Update() end
