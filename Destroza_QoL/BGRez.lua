-- Destroza QoL - Battleground resurrection: in a battleground, accept a
-- resurrection from another player at once, and join the spirit healer's
-- next area resurrection as soon as you stand next to it. Off by default;
-- nothing is registered while it is off or outside battlegrounds.
local _, ns = ...

local M = {}
ns.BGRez = M

local POPUPS = { "RESURRECT", "RESURRECT_NO_SICKNESS", "RESURRECT_NO_TIMER", "AREA_SPIRIT_HEAL" }

local function InBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end

local f = CreateFrame("Frame")

local function HidePopups()
    if not StaticPopup_Hide then return end
    for _, which in ipairs(POPUPS) do StaticPopup_Hide(which) end
end

f:SetScript("OnEvent", function(_, event, who)
    if not (ns.db.bgRez.enabled and InBattleground()) then return end
    if event == "RESURRECT_REQUEST" then
        if AcceptResurrect then
            AcceptResurrect()
            HidePopups()
            if ns.db.bgRez.notify then ns.Print("resurrection from " .. (who or "?") .. " accepted.") end
        end
    elseif event == "AREA_SPIRIT_HEALER_IN_RANGE" then
        if AcceptAreaSpiritHeal and UnitIsGhost("player") then
            pcall(AcceptAreaSpiritHeal)
            HidePopups()
        end
    end
end)

-- Events only while the option is on and you are inside a battleground.
function M.Update()
    local on = ns.db.bgRez.enabled and InBattleground()
    for _, e in ipairs({ "RESURRECT_REQUEST", "AREA_SPIRIT_HEALER_IN_RANGE" }) do
        if on then pcall(f.RegisterEvent, f, e) else f:UnregisterEvent(e) end
    end
end

local zone = CreateFrame("Frame")
zone:RegisterEvent("PLAYER_ENTERING_WORLD")
zone:RegisterEvent("ZONE_CHANGED_NEW_AREA")
zone:SetScript("OnEvent", function() if ns.db then M.Update() end end)

function M.Init() M.Update() end
