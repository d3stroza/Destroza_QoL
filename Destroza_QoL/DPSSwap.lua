-- Destroza QoL - DPS Meter Swap: EllesmereUI's damage meter shows Current
-- while you fight and Overall afterwards. EllesmereUI has no such option, so
-- this sets the windows' segment in its profile and lets it re-read it
-- (_G._EDM_Apply). Only windows showing damage (Damage Done / DPS) switch.
local _, ns = ...

local M = {}
ns.DPSSwap = M

local function Windows()
    local d = _G._EDM_DB
    local dm = d and d.profile and d.profile.dm
    return dm and dm.windows
end

local function Swap(toCurrent)
    if not (ns.db.dpsSwap and ns.db.dpsSwap.enabled) then return end
    local wins = Windows()
    local ST = Enum and Enum.DamageMeterSessionType
    if not (wins and ST and _G._EDM_Apply) then return end
    local want = toCurrent and ST.Current or ST.Overall
    local changed = false
    for _, w in ipairs(wins) do
        -- 0 = Damage Done, 1 = DPS
        if (w.curDMType == nil or w.curDMType <= 1) and w.curSession ~= want then
            w.curSession = want
            changed = true
        end
    end
    if changed then pcall(_G._EDM_Apply) end
end

local outTimer
local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if outTimer then outTimer:Cancel(); outTimer = nil end
        Swap(true)
    else
        -- a moment later: the last fight is counted into Overall first
        if outTimer then outTimer:Cancel() end
        outTimer = C_Timer.NewTimer(1, function() outTimer = nil; Swap(false) end)
    end
end)

function M.Update()
    if ns.db.dpsSwap and ns.db.dpsSwap.enabled then
        f:RegisterEvent("PLAYER_REGEN_DISABLED")
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        if not InCombatLockdown() then Swap(false) end
    else
        f:UnregisterAllEvents()
    end
end

function M.Init() M.Update() end
