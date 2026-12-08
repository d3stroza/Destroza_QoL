-- Destroza QoL - Campfire at max level: Naowh's Campfire reminder (the camp
-- icon or bar) and its "Camp Nearby" alert are for levelling (rested XP). On a
-- character at max level they are hidden; on every other character they stay
-- as Naowh's settings say. Nothing in Naowh's settings changes.
--
-- Naowh's frames: NaowhForeverCampfire (icon / bar), NaowhForeverCampNearby
-- (alert). Both are plain frames, so hiding them is fine in combat too. While
-- Naowh's HUD Editor is unlocked (its mover shows) nothing is hidden, so the
-- frames can still be moved.
local _, ns = ...

local M = {}
ns.CampfireHide = M

local FRAMES = { "NaowhForeverCampfire", "NaowhForeverCampNearby" }

local function MaxLevel()
    local max = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion())
        or (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
    return (UnitLevel("player") or 0) >= max
end

local function Unlocked(f)
    local icon = _G.NaowhForeverCampfire
    local mover = (f and f.mover) or (icon and icon.mover)
    return mover and mover:IsShown() and true or false
end

local function Want()
    return ns.db.campfireHide and ns.db.campfireHide.maxLevel and MaxLevel()
end

local function Check(f)
    if f and f:IsShown() and Want() and not Unlocked(f) then f:Hide() end
end

local hooked, missing = {}, true
local function HookAll()
    missing = false
    for _, name in ipairs(FRAMES) do
        local f = _G[name]
        if f and not hooked[f] then
            hooked[f] = true
            f:HookScript("OnShow", Check)
        elseif not f then
            missing = true
        end
        Check(f)
    end
end

-- Option changed: hide now, or let Naowh show its frames again on its next refresh.
function M.Update()
    HookAll()
    if not Want() then
        local A = _G.NaowhForever and _G.NaowhForever.AuraBuffs
        local Camp = A and A.Camp
        if Camp and Camp.Refresh then pcall(Camp.Refresh) end
    end
end

function M.Init()
    -- Naowh builds the icon on its PLAYER_LOGIN and the alert only when a
    -- campfire is first near: look every 10 s until both exist, then stop.
    -- After that only the OnShow hooks run.
    C_Timer.After(2, HookAll)
    local ticker
    ticker = C_Timer.NewTicker(10, function()
        HookAll()
        if not missing then ticker:Cancel() end
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LEVEL_UP")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function() C_Timer.After(1, HookAll) end)
end
