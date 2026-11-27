-- Destroza QoL - Quiet battlegrounds: EllesmereUI's "Announce Group Deaths"
-- plays its sound for every raid member who dies. In a battleground that is
-- the whole side, so it never stops. EllesmereUI has one sound for every
-- group, so this answers "no sound" to its sound setting while you are in a
-- battleground. Dungeons and raids keep the sound; the on-screen alert stays.
local _, ns = ...

local M = {}
ns.BGDeathSound = M

local function InBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end

local hooked
local function Hook()
    if hooked then return end
    local E = _G.EllesmereUI
    if not (E and type(E.QoLExtrasGet) == "function") then return end
    hooked = true
    local orig = E.QoLExtrasGet
    E.QoLExtrasGet = function(key, ...)
        if key == "groupDeathSoundKey" and ns.db.bgDeath and ns.db.bgDeath.mute and InBattleground() then
            return "none"
        end
        return orig(key, ...)
    end
end

function M.Init() Hook() end
