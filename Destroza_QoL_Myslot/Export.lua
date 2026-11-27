-- Destroza QoL - Myslot core: hand the loaded core to Destroza QoL.
local _, ns = ...
local M = ns.Myslot

Destroza_QoL_MyslotCore = M

-- Chat-link sharing, unless the original Myslot addon already does it.
local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
if M.share and not (loaded and loaded("Myslot")) then
    M.share.Init()
end
