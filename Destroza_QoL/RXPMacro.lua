-- Destroza QoL - RestedXP target macro guard
-- Right after login the game has not loaded your macros yet. If RestedXP
-- updates its "RXPTargeting" / "RXPFollow" macro in that moment, it can't find
-- it and creates a second one - and from then on only edits the first, so a
-- button with the other one never changes. This holds RestedXP's macro
-- updates back until the macros are loaded, then lets the last one through.
-- Nothing in RestedXP's files is changed; it costs nothing once the macros are in.
local _, ns = ...

local R = {}
ns.RXPMacro = R

local ready = false
local held = {}        -- method name -> { self, args }
local wrapped = false

local function Release()
    if ready then return end
    ready = true
    for method, call in pairs(held) do
        local fn = call.target and call.target[method]
        if fn then pcall(fn, call.target, unpack(call.args, 1, call.n)) end
    end
    wipe(held)
end

local function Wrap()
    if wrapped then return end
    local Ace = LibStub and LibStub("AceAddon-3.0", true)
    local ok, rxp = pcall(function() return Ace and Ace:GetAddon("RXPGuides", true) end)
    local t = ok and rxp and rxp.targeting
    if not t then return end
    for _, method in ipairs({ "UpdateMacro", "UpdateFollowMacro" }) do
        local orig = t[method]
        if type(orig) == "function" then
            t[method] = function(self, ...)
                if not ready and ns.db.rxpMacroGuard then
                    held[method] = { target = self, args = { ... }, n = select("#", ...) }
                    return
                end
                return orig(self, ...)
            end
        end
    end
    wrapped = true
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("UPDATE_MACROS")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == "RXPGuides" then Wrap(); self:UnregisterEvent("ADDON_LOADED") end
    elseif event == "UPDATE_MACROS" then
        -- the macros are in: let RestedXP update now, then stop listening
        Release()
        self:UnregisterAllEvents()
    elseif event == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        -- safety net: never hold longer than 20 s
        C_Timer.After(20, function() Release(); f:UnregisterAllEvents() end)
    end
end)
