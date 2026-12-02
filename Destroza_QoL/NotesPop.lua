-- Destroza QoL - Note windows: a note pad from the Notes page as a small
-- window of its own (drag a list's head out of the Notes page, or click
-- "Pop out"). Plain look: a dark see-through background (opacity adjustable),
-- no frame art. Hover it for its bar: name, Lock switch, opacity, close.
-- Locked: it can't be moved or resized and clicks go through it, so you can't
-- type into it by accident; hover still shows the bar to unlock it.
-- Open note windows come back after /reload and login.
-- Show/hide all of them: Shift+right-click on the minimap button, or a key
-- (Key Bindings > AddOns > Destroza QoL).
local _, ns = ...
local W = ns.W

local P = {}
ns.NotePops = P

BINDING_NAME_DESTROZAQOL_NOTEWINDOWS = "Show / hide note windows"

local BAR_H = 22
local DEF_W, DEF_H = 240, 200
local MIN_W, MIN_H = 140, 80
local wins = {}
local LockIcon

local function N() return ns.Notes end
local function Store()
    local n = ns.db.notes
    n.pops = n.pops or {}
    if n.popAlpha == nil then n.popAlpha = 0.75 end   -- EllesmereUI's window default: black at 75 %
    return n.pops
end

local function SavePos(f)
    local s = Store()[f.key]
    if not s then return end
    local point, _, rel, x, y = f:GetPoint(1)
    s.point, s.rel, s.x, s.y = point, rel, x, y
    s.w, s.h = f:GetWidth(), f:GetHeight()
end

LockIcon = function(locked) return W.LockIcon(locked) end

local function PaintBg(f)
    f.bg:SetColorTexture(0, 0, 0, ns.db.notes.popAlpha or 0.75)
end

-- Locked: no moving, no sizing, clicks go through (hover still works where
-- the client allows it, so the bar can unlock it again).
local function ApplyLock(f)
    local locked = Store()[f.key] and Store()[f.key].locked
    f:SetMovable(not locked)
    f.grip:SetShown(not locked and f.hover)
    if f.close then f.close:SetShown(not locked or f.hover) end
    local area = f.pad
    area:EnableMouse(not locked)
    area.edit:EnableMouse(not locked)
    if locked and area.edit:HasFocus() then area.edit:ClearFocus() end
    if f.mover then
        f.mover:SetShown(not locked and not area.edit:HasFocus())
        f.mover:EnableMouse(not locked)
        f.mover:EnableMouseWheel(not locked)
    end
    local sf = area.edit:GetParent()
    if sf and sf.EnableMouseWheel then sf:EnableMouse(not locked); sf:EnableMouseWheel(not locked) end
    if f.SetMouseClickEnabled and f.SetMouseMotionEnabled then
        f:SetMouseClickEnabled(not locked)
        f:SetMouseMotionEnabled(true)
    else
        f:EnableMouse(not locked)
    end
    f.title:SetTextColor(1, 1, 1, locked and 0.5 or 0.85)
    if f.lock and f.lock.icon then
        f.lock.icon:SetTexture(LockIcon(locked))
        f.lock.icon:SetVertexColor(1, 1, 1, locked and 1 or 0.6)
    end
end

local function ShowBar(f, on)
    f.hover = on
    f.bar:SetShown(on)
    f.grip:SetShown(on and not (Store()[f.key] and Store()[f.key].locked))
    if f.close then f.close:SetShown(on or not (Store()[f.key] and Store()[f.key].locked)) end
end

-- the bar shows while the mouse is over the window (checked a moment after
-- leaving, since the children take the mouse)
local function WatchHover(f)
    if f.watch then return end
    f.watch = C_Timer.NewTicker(0.2, function()
        local over = f:IsShown() and f:IsMouseOver()
        if over ~= f.hover then ShowBar(f, over) end
        if not over and not f:IsShown() then f.watch:Cancel(); f.watch = nil end
    end)
end

local function Build(key)
    local f = CreateFrame("Frame", nil, UIParent)
    f.key = key
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H) elseif f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if self:IsMovable() then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos(self) end)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    PaintBg(f)

    -- name, always (dim)
    f.title = W.Text(f, 11, 0.85)
    f.title:SetPoint("TOPLEFT", 8, -5)
    f.title:SetPoint("RIGHT", f, "RIGHT", -26, 0)
    f.title:SetWordWrap(false)

    -- bar on hover: Lock switch, opacity, close
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetHeight(BAR_H)
    bar:SetFrameLevel(f:GetFrameLevel() + 10)
    local bbg = bar:CreateTexture(nil, "BACKGROUND")
    bbg:SetAllPoints()
    bbg:SetColorTexture(0, 0, 0, 0.6)
    f.bar = bar
    -- close: always there while unlocked (on the window, not only on the bar)
    local close = CreateFrame("Button", nil, f)
    close:SetSize(18, 18)
    close:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
    close:SetFrameLevel(bar:GetFrameLevel() + 2)
    close.text = W.Text(close, 13, 0.6)
    close.text:SetPoint("CENTER")
    close.text:SetText("x")
    close:SetScript("OnClick", function() P.Close(key) end)
    close:SetScript("OnEnter", function(self) self.text:SetAlpha(1) end)
    close:HookScript("OnLeave", function(self) self.text:SetAlpha(0.6) end)
    f.close = close
    W.Tip(close, "Close", "The note stays saved; drag it out of the Notes page again to get the window back.")
    local plus = W.Button(bar, "+", 18, 18, function()
        ns.db.notes.popAlpha = math.min(1, (ns.db.notes.popAlpha or 0.75) + 0.1); P.PaintAll()
    end, "Background: less see-through (all note windows).")
    plus:SetPoint("RIGHT", close, "LEFT", -4, 0)
    local minus = W.Button(bar, "-", 18, 18, function()
        ns.db.notes.popAlpha = math.max(0, (ns.db.notes.popAlpha or 0.75) - 0.1); P.PaintAll()
    end, "Background: more see-through (all note windows).")
    minus:SetPoint("RIGHT", plus, "LEFT", -2, 0)
    local lock = W.LockCheck(bar, "Lock", function() return Store()[key] and Store()[key].locked end,
        function(v) if Store()[key] then Store()[key].locked = v and true or false end; ApplyLock(f) end,
        "Locked: the window can't be moved or resized and clicks go through it - you can't type into it by accident. Hover it to unlock.")
    lock:SetPoint("RIGHT", minus, "LEFT", -8, 0)
    lock:SetWidth(62)          -- lock symbol + switch, no "Lock" text (tooltip keeps it)
    lock.label:Hide()
    f.lock = lock
    bar:Hide()

    -- the note itself
    local pad = W.TextArea(f)
    pad:SetPoint("TOPLEFT", 2, -BAR_H)
    pad:SetPoint("BOTTOMRIGHT", -2, 2)
    if pad._bg then pad._bg:SetAlpha(0) end
    for _, t in ipairs(pad._edges or {}) do t:SetAlpha(0) end
    local edit = pad.edit
    edit:SetMaxLetters(0)
    edit:SetTextColor(1, 1, 1, 0.92)
    edit:SetScript("OnTextChanged", function(self, user)
        if not user then return end
        N().SetText(key, self:GetText())
        if N().SyncPad then N().SyncPad(key) end
    end)
    f.pad = pad

    -- mover over the text: drag anywhere to move the window, a click (no
    -- drag) starts typing. While you type it steps aside, so dragging in
    -- the text selects text as usual.
    local sf = edit:GetParent()
    local mover = CreateFrame("Button", nil, pad)
    mover:SetPoint("TOPLEFT", 0, 0)
    mover:SetPoint("BOTTOMRIGHT", -14, 0)
    mover:SetFrameLevel(pad:GetFrameLevel() + 5)
    mover:RegisterForDrag("LeftButton")
    mover:RegisterForClicks("LeftButtonUp")
    mover:SetScript("OnDragStart", function() if f:IsMovable() then f:StartMoving() end end)
    mover:SetScript("OnDragStop", function() f:StopMovingOrSizing(); SavePos(f) end)
    mover:SetScript("OnClick", function()
        mover:Hide()
        edit:SetFocus()
        edit:SetCursorPosition(#(edit:GetText() or ""))
    end)
    mover:SetScript("OnMouseWheel", function(_, delta)
        local fn = sf and sf:GetScript("OnMouseWheel")
        if fn then fn(sf, delta) end
    end)
    edit:HookScript("OnEditFocusGained", function() mover:Hide() end)
    edit:HookScript("OnEditFocusLost", function()
        if not (Store()[key] and Store()[key].locked) then mover:Show() end
    end)
    f.mover = mover

    -- size grip (bottom right, unlocked only)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    grip:SetFrameLevel(f:GetFrameLevel() + 10)
    local gt = grip:CreateTexture(nil, "OVERLAY")
    gt:SetAllPoints()
    gt:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    gt:SetAlpha(0.6)
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); SavePos(f) end)
    grip:Hide()
    f.grip = grip

    f:SetScript("OnShow", function(self) WatchHover(self) end)
    -- start hidden: a new frame is already "shown", so Show() in Open would
    -- not fire OnShow and the hover bar (Lock, opacity, close) never came up
    f:Hide()
    wins[key] = f
    return f
end

local function Place(f, s)
    f:ClearAllPoints()
    f:SetSize(s.w or DEF_W, s.h or DEF_H)
    if s.point then
        f:SetPoint(s.point, UIParent, s.rel or s.point, s.x or 0, s.y or 0)
    else
        f:SetPoint("CENTER")
    end
end

local function Fill(f)
    f.title:SetText(N().KeyText(f.key))
    if not f.pad.edit:HasFocus() then f.pad:SetText(N().Text(f.key)) end
    PaintBg(f)
    f.lock:Update()
    ApplyLock(f)
end

-------------------------------------------------------------------------------
-- API
-------------------------------------------------------------------------------
-- Open the note of `key` as a window; x, y: screen point for its top left
-- (the cursor where the list was dropped), else where it was last time.
function P.Open(key, x, y)
    if not key then return end
    local store = Store()
    local s = store[key]
    if not s then
        s = { w = DEF_W, h = DEF_H, locked = false }
        store[key] = s
    end
    if x and y then
        local scale = UIParent:GetEffectiveScale()
        s.point, s.rel, s.x, s.y = "TOPLEFT", "BOTTOMLEFT", x / scale - 20, y / scale + 10
    end
    local f = wins[key] or Build(key)
    Place(f, s)
    Fill(f)
    ns.db.notes.popsHidden = false
    f:Show()
    WatchHover(f)
end

function P.Close(key)
    Store()[key] = nil
    if wins[key] then wins[key]:Hide() end
end

function P.IsOpen(key) return Store()[key] ~= nil end

-- the note changed elsewhere (Notes page): show it, unless you type here
function P.Sync(key)
    local f = wins[key]
    if f and f:IsShown() and not f.pad.edit:HasFocus() then f.pad:SetText(N().Text(key)) end
end

function P.PaintAll()
    for _, f in pairs(wins) do PaintBg(f) end
end

-- Show or hide every open note window (they stay open for the next login).
function P.ToggleAll()
    local n = ns.db.notes
    n.popsHidden = not n.popsHidden
    for key in pairs(Store()) do
        if n.popsHidden then
            if wins[key] then wins[key]:Hide() end
        else
            P.Open(key)
        end
    end
    if not next(Store()) then
        ns.Print("no note windows yet - drag a list's name out of the Notes page (or click Pop out).")
    end
end
function Destroza_QoL_NoteWindows() P.ToggleAll() end

function P.Init()
    Store()
    if ns.db.notes.popsHidden then return end
    for key in pairs(Store()) do P.Open(key) end
end
