-- Destroza QoL - XP per Pull: for AoE grinding. A pull runs from entering
-- combat until a moment after leaving it; the XP gained in between is the
-- pull's XP. Two texts, no background, movable: the average XP of the last
-- pulls and how many pulls like that are left to the next level.
-- Costs nothing out of combat: three events, the texts change only when a
-- pull ends or the XP changes.
local _, ns = ...
local W = ns.W

local M = {}
ns.PullXP = M

local KEEP = 5       -- pulls in the average
local GRACE = 1.5    -- seconds after combat in which kill XP still counts
local SIZE = 13

local frame, line1, line2
local inPull, gained, lastXP, lastLv, lastMax, endToken = false, 0, 0, 0, 0, 0

local function DB() return ns.db.pullXP end
local function Pulls()
    ns.cdb.pulls = ns.cdb.pulls or {}
    return ns.cdb.pulls
end

local function Fmt(n)
    n = math.floor(n + 0.5)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

local function Average()
    local p = Pulls()
    if #p == 0 then return nil end
    local sum = 0
    for i = 1, #p do sum = sum + p[i] end
    return sum / #p, #p
end

local function AtMax()
    local maxLv = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
    return UnitLevel("player") >= maxLv
end

-- On for this character: switched on and its class ticked (Mage and Paladin by default)
function M.ActiveHere()
    local d = DB()
    local class = select(2, UnitClass("player"))
    return d.enabled and d.classes and class and d.classes[class] and true or false
end

function M.Paint()
    if not frame then return end
    local on = M.ActiveHere() and not AtMax()
    frame:SetShown(on)
    if not on then return end
    local r, g, b = W.Accent()
    local hex = ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255)
    local avg, n = Average()
    if avg then
        local left = math.max(0, UnitXPMax("player") - UnitXP("player"))
        line1:SetText(("XP per Pull: %s%s|r |cff888888(last %d)|r"):format(hex, Fmt(avg), n))
        line2:SetText(("Pulls to level: %s%d|r"):format(hex, math.ceil(left / avg)))
    else
        line1:SetText("XP per Pull: |cff888888--|r")
        line2:SetText("Pulls to level: |cff888888--|r")
    end
    frame:SetWidth(math.max(line1:GetStringWidth(), line2:GetStringWidth(), 60) + 4)
end

-- XP since the last reading; a level-up adds the rest of the old level.
local function Track()
    local cur, lv = UnitXP("player"), UnitLevel("player")
    if lv == lastLv then
        if cur > lastXP then gained = gained + (cur - lastXP) end
    elseif lv > lastLv then
        gained = gained + math.max(0, lastMax - lastXP) + cur
    end
    lastXP, lastLv, lastMax = cur, lv, UnitXPMax("player")
end

local function StartPull()
    endToken = endToken + 1          -- a pull chained into the last one keeps counting
    if inPull then return end
    inPull, gained = true, 0
    lastXP, lastLv, lastMax = UnitXP("player"), UnitLevel("player"), UnitXPMax("player")
end

local function EndPull()
    endToken = endToken + 1
    local token = endToken
    C_Timer.After(GRACE, function()
        if token ~= endToken or not inPull then return end
        Track()
        inPull = false
        if gained > 0 then
            local p = Pulls()
            p[#p + 1] = gained
            while #p > KEEP do table.remove(p, 1) end
        end
        M.Paint()
    end)
end

local function SavePos()
    local x, y = frame:GetLeft(), frame:GetTop()
    if x and y then DB().pos = { x = x, y = y } end
end

local function Place()
    frame:ClearAllPoints()
    local pos = DB().pos
    local bar = _G.EllesmereEAB_XPBar
    if pos then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    elseif bar then
        frame:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -4)
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -120)
    end
end

function M.ApplyLock()
    if not frame then return end
    local unlocked = not DB().locked
    frame:EnableMouse(unlocked)
    frame.box:SetShown(unlocked)
end

function M.ResetPos()
    DB().pos = nil
    if frame then Place() end
end

local function Build()
    frame = CreateFrame("Frame", "Destroza_QoLPullXP", UIParent)
    frame:SetSize(160, SIZE * 2 + 6)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos(); Place() end)
    -- only while unlocked: a faint frame to grab
    frame.box = CreateFrame("Frame", nil, frame)
    frame.box:SetPoint("TOPLEFT", -3, 3)
    frame.box:SetPoint("BOTTOMRIGHT", 3, -3)
    W.Skin(frame.box, 0.25, 0.5)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("XP per Pull", 1, 1, 1)
        GameTooltip:AddLine("Drag to move. Lock it in Destroza QoL > General.", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
    local function Line()
        local fs = frame:CreateFontString(nil, "OVERLAY")
        if not fs:SetFont(W.FontPath(), SIZE, "OUTLINE") then fs:SetFont(STANDARD_TEXT_FONT, SIZE, "OUTLINE") end
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    line1 = Line()
    line1:SetPoint("TOPLEFT", 2, -1)
    line2 = Line()
    line2:SetPoint("TOPLEFT", line1, "BOTTOMLEFT", 0, -3)
    Place()
    M.ApplyLock()
end

function M.ResetPulls()
    wipe(Pulls())
    M.Paint()
end

local ev = CreateFrame("Frame")
local EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP" }

-- events only while it is on for this character's class
function M.Update()
    local on = M.ActiveHere()
    for _, e in ipairs(EVENTS) do
        if on then ev:RegisterEvent(e) else ev:UnregisterEvent(e) end
    end
    if not on then inPull = false end
    M.Paint()
end

function M.Init()
    Build()
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            StartPull()
        elseif event == "PLAYER_REGEN_ENABLED" then
            if inPull then EndPull() end
        elseif event == "PLAYER_XP_UPDATE" then
            if inPull then Track() end
            M.Paint()
        else
            C_Timer.After(0.5, M.Paint)
        end
    end)
    -- EllesmereUI builds its XP bar a moment after login: place under it then
    if not DB().pos then C_Timer.After(3, function() if frame and not DB().pos then Place() end end) end
    M.Update()
end
