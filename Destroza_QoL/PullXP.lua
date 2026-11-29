-- Destroza QoL - XP per Pull: for AoE grinding. A pull runs from entering
-- combat until a moment after leaving it; the XP gained in between is the
-- pull's XP. Texts without background, movable: the average XP of the last
-- pulls, how many pulls like that are left to the next level and (optional)
-- how many mobs are left, from the average XP of the last killed mobs.
-- Costs nothing out of combat: a few events, the texts change only when a
-- pull ends or the XP changes. A padlock on the unlocked frame locks it;
-- unlocking is done in Destroza QoL > General.
local _, ns = ...
local W = ns.W

local M = {}
ns.PullXP = M

local KEEP = 5       -- pulls in the average
local KEEP_MOBS = 20 -- killed mobs in the mob average
local GRACE = 1.5    -- seconds after combat in which kill XP still counts
local SIZE = 13

local frame, line1, line2, line3
local inPull, gained, lastXP, lastLv, lastMax, endToken = false, 0, 0, 0, 0, 0

local function DB() return ns.db.pullXP end
local function Pulls()
    ns.cdb.pulls = ns.cdb.pulls or {}
    return ns.cdb.pulls
end

local function Kills()
    ns.cdb.kills = ns.cdb.kills or {}
    return ns.cdb.kills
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

local function MobAverage()
    local k = Kills()
    if #k == 0 then return nil end
    local sum = 0
    for i = 1, #k do sum = sum + k[i] end
    return sum / #k, #k
end

-- Kill XP comes as "<mob> dies, you gain N experience." (plus rested/group
-- variants). Patterns are built from the client's own strings; quest and
-- discovery XP ("You gain N experience.", UNNAMED) are not mob kills.
local killPatterns
local function KillPatterns()
    if killPatterns then return killPatterns end
    killPatterns = {}
    for key, fmt in pairs(_G) do
        if type(key) == "string" and type(fmt) == "string"
            and key:find("^COMBATLOG_XPGAIN_FIRSTPERSON") and not key:find("UNNAMED") then
            local pat = fmt:gsub("%%%d%$", "%%")                     -- %1$s -> %s
                :gsub("%%s", "\1"):gsub("%%d", "\2")                   -- placeholders
                :gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")         -- escape magic chars
                :gsub("\1", "(.-)"):gsub("\2", "(%%d+)")
            killPatterns[#killPatterns + 1] = "^" .. pat
        end
    end
    -- longest first, so a rested/group variant wins over the plain message
    table.sort(killPatterns, function(a, b) return #a > #b end)
    return killPatterns
end

local function OnXPMessage(msg)
    if type(msg) ~= "string" then return end
    for _, pat in ipairs(KillPatterns()) do
        local name, xp = msg:match(pat)
        xp = tonumber(xp)
        if name and xp and xp > 0 then
            local k = Kills()
            k[#k + 1] = xp
            while #k > KEEP_MOBS do table.remove(k, 1) end
            return
        end
    end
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
    local left = math.max(0, UnitXPMax("player") - UnitXP("player"))
    local avg, n = Average()
    if avg then
        line1:SetText(("XP per Pull: %s%s|r |cff888888(last %d)|r"):format(hex, Fmt(avg), n))
        line2:SetText(("Pulls to level: %s%d|r"):format(hex, math.ceil(left / avg)))
    else
        line1:SetText("XP per Pull: |cff888888--|r")
        line2:SetText("Pulls to level: |cff888888--|r")
    end
    local mobs = DB().mobs
    line3:SetShown(mobs)
    local w = math.max(line1:GetStringWidth(), line2:GetStringWidth(), 60)
    if mobs then
        local mAvg, mN = MobAverage()
        if mAvg then
            line3:SetText(("Mobs to level: %s%d|r |cff888888(%s each, last %d)|r"):format(
                hex, math.ceil(left / mAvg), Fmt(mAvg), mN))
        else
            line3:SetText("Mobs to level: |cff888888--|r")
        end
        w = math.max(w, line3:GetStringWidth())
    end
    frame:SetWidth(w + 4 + (frame.lock:IsShown() and 18 or 0))
    frame:SetHeight(SIZE * (mobs and 3 or 2) + (mobs and 9 or 6))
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

-- Unlocked: frame to grab and an open padlock. Locked: clicks go through,
-- but hovering the texts shows a closed padlock to unlock (like
-- EllesmereUI's damage meter).
local LOCK_OPEN, LOCK_SHUT = "Interface\\Buttons\\LockButton-Unlocked-Up", "Interface\\Buttons\\LockButton-Locked-Up"
function M.ApplyLock()
    if not frame then return end
    local unlocked = not DB().locked
    frame:EnableMouse(unlocked)
    if not unlocked and frame.SetMouseMotionEnabled then frame:SetMouseMotionEnabled(true) end
    frame.box:SetShown(unlocked)
    frame.lock:SetNormalTexture(unlocked and LOCK_OPEN or LOCK_SHUT)
    frame.lock:SetShown(unlocked or frame:IsMouseOver())
    M.Paint()
end

function M.Lock()
    DB().locked = true
    GameTooltip_Hide()
    M.ApplyLock()
    if ns.RefreshOptions then ns.RefreshOptions() end
end

function M.Unlock()
    DB().locked = false
    GameTooltip_Hide()
    M.ApplyLock()
    if ns.RefreshOptions then ns.RefreshOptions() end
end

-- locked: hide the padlock again once the mouse has left texts and padlock
local function HideLockSoon()
    C_Timer.After(0.3, function()
        if frame and DB().locked and not frame:IsMouseOver() then frame.lock:Hide() end
    end)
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
        if DB().locked then self.lock:Show(); return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("XP per Pull", 1, 1, 1)
        GameTooltip:AddLine("Drag to move. Click the padlock to lock it.", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip_Hide(); HideLockSoon() end)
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
    line3 = Line()
    line3:SetPoint("TOPLEFT", line2, "BOTTOMLEFT", 0, -3)
    -- padlock: open while unlocked (click = lock), closed on hover while locked (click = unlock)
    local lock = CreateFrame("Button", nil, frame)
    lock:SetSize(16, 16)
    lock:SetPoint("TOPRIGHT", 0, 0)
    lock:SetNormalTexture("Interface\\Buttons\\LockButton-Unlocked-Up")
    lock:SetPushedTexture("Interface\\Buttons\\LockButton-Locked-Down")
    lock:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    lock:SetScript("OnClick", function() if DB().locked then M.Unlock() else M.Lock() end end)
    lock:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if DB().locked then
            GameTooltip:AddLine("Unlock position", 1, 1, 1)
            GameTooltip:AddLine("Click to move the texts again.", 0.85, 0.85, 0.85, true)
        else
            GameTooltip:AddLine("Lock position", 1, 1, 1)
            GameTooltip:AddLine("Clicks then go through the texts. Hover them to unlock again.", 0.85, 0.85, 0.85, true)
        end
        GameTooltip:Show()
    end)
    lock:SetScript("OnLeave", function() GameTooltip_Hide(); HideLockSoon() end)
    frame.lock = lock
    Place()
    M.ApplyLock()
end

function M.ResetPulls()
    wipe(Pulls())
    wipe(Kills())
    M.Paint()
end

local ev = CreateFrame("Frame")
local EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
    "CHAT_MSG_COMBAT_XP_GAIN" }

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
    ev:SetScript("OnEvent", function(_, event, msg)
        if event == "CHAT_MSG_COMBAT_XP_GAIN" then
            OnXPMessage(msg)             -- comes before PLAYER_XP_UPDATE, which repaints
        elseif event == "PLAYER_REGEN_DISABLED" then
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
