-- Destroza QoL - Class colors in PvP: EllesmereUI's threat colors win over
-- the enemy player class colors, so with Show Threat Colors on "Always" every
-- enemy player fighting you turns red (Tank no aggro / DPS has aggro) in a
-- battleground. This switches EllesmereUI's threat colors off while you are
-- in a battleground or arena and back on when you leave. Your saved
-- EllesmereUI setting is never touched - only the live flag it derives.
local _, ns = ...

local M = {}
ns.BGClassColors = M

local function InPvP()
    local _, kind = IsInInstance()
    return kind == "pvp" or kind == "arena"
end

local function NP() return _G.EllesmereNameplates_NS end

local hooked
local function Hook()
    if hooked then return true end
    local np = NP()
    if not (np and type(np.NP_RefreshThreatColorFlag) == "function") then return false end
    hooked = true
    local orig = np.NP_RefreshThreatColorFlag
    np.NP_RefreshThreatColorFlag = function(...)
        local r = orig(...)
        if ns.db.bgDeath.classColors and InPvP() then np._npThreatColorsOn = false end
        return r
    end
    return true
end

-- Re-derive the flag and repaint every plate (option toggled, zone changed).
function M.Update()
    if not Hook() then return end
    NP().NP_RefreshThreatColorFlag()
    if _G._ENP_RefreshAllSettings then pcall(_G._ENP_RefreshAllSettings) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    -- EllesmereUI re-reads its zone on the same event; apply ours right after.
    if ns.db and ns.db.bgDeath.classColors then C_Timer.After(0.5, M.Update) end
end)

function M.Init() M.Update() end
