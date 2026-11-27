-- Destroza QoL - reset EllesmereUI's "XP per Hour"
-- Shift + right-click on EllesmereUI's XP bar starts the XP per Hour count
-- over from now. EllesmereUI keeps the count per character in
-- EllesmereUI.CharData("xpBar") (rStart = when it started, gained = XP since);
-- this sets the start to now, exactly like EllesmereUI does at login.
-- Costs nothing: two script hooks on the bar, run only on mouse-over / click.
local _, ns = ...

local function Reset()
    local eui = _G.EllesmereUI
    local e = eui and eui.CharData and eui.CharData("xpBar")
    if not e then
        print("|cff0cd29fDestroza QoL:|r XP per Hour is not in use on EllesmereUI's XP bar.")
        return
    end
    e.rStart, e.gained = GetTime(), 0
    e.lastXP, e.lastMax, e.lastLevel = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
    -- EllesmereUI repaints its time texts when the bar shows: hide and show it
    -- in the same frame (nothing visible) so it says 0 XP/Hour right away.
    local bar = _G.EllesmereEAB_XPBar
    if bar and bar:IsShown() then bar:Hide(); bar:Show() end
    print("|cff0cd29fDestroza QoL:|r XP per Hour reset - it counts from now.")
end

local hooked = false
local function Hook()
    if hooked then return true end
    local bar = _G.EllesmereEAB_XPBar
    if not bar then return false end
    hooked = true
    bar:HookScript("OnMouseUp", function(_, button)
        if button == "RightButton" and IsShiftKeyDown() then Reset() end
    end)
    bar:HookScript("OnEnter", function(self)
        if GameTooltip:IsOwned(self) then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Shift + Right-click: reset XP per Hour", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end
    end)
    return true
end

-- EllesmereUI builds its bars a moment after login: look a few times.
function ns.InitXPReset()
    local tries = 0
    local function Try()
        tries = tries + 1
        if not Hook() and tries < 10 then C_Timer.After(2, Try) end
    end
    Try()
end
