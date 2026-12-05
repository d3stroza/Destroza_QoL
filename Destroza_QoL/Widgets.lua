-- Destroza QoL - Widgets (same as Destroza Vendor Crafts) in the EllesmereUI look:
-- dark warm panel, 1px faint white borders, accent colour from EllesmereUI,
-- EllesmereUI's font, flat checkboxes and sliders.
local _, ns = ...

local W = {}
ns.W = W

local WHITE8 = "Interface\\Buttons\\WHITE8X8"

-- Colours (EllesmereUI's values; its live ones are used when it is loaded)
W.BG = { 0.069, 0.058, 0.047 }
W.BORDER_A = 0.08
W.DIM_A = 0.53
W.SECTION_A = 0.41

function W.Accent()
    local g = _G.EllesmereUI and _G.EllesmereUI.ELLESMERE_GREEN
    if g and g.r then return g.r, g.g, g.b end
    return 12 / 255, 210 / 255, 157 / 255
end

function W.FontPath()
    local eui = _G.EllesmereUI
    if eui and eui.GetFontPath then
        local ok, path = pcall(eui.GetFontPath)
        if ok and path then return path end
    end
    return STANDARD_TEXT_FONT
end

function W.SetFont(fs, size)
    if not fs:SetFont(W.FontPath(), size, "") then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.6)
end

function W.Text(parent, size, alpha, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    W.SetFont(fs, size or 12)
    fs:SetTextColor(1, 1, 1, alpha or 1)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

-- Background fill plus a 1px border. Returns the border textures.
function W.Skin(frame, bgA, borderA, r, g, b)
    if bgA and bgA > 0 then
        local bg = frame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(r or W.BG[1], g or W.BG[2], b or W.BG[3], bgA)
        frame._bg = bg
    end
    local edges = {}
    local function Edge(p1, p2, horiz)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetColorTexture(1, 1, 1, borderA or W.BORDER_A)
        t:SetPoint(p1)
        t:SetPoint(p2)
        if horiz then t:SetHeight(1) else t:SetWidth(1) end
        edges[#edges + 1] = t
    end
    Edge("TOPLEFT", "TOPRIGHT", true)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    Edge("TOPLEFT", "BOTTOMLEFT", false)
    Edge("TOPRIGHT", "BOTTOMRIGHT", false)
    frame._edges = edges
    return edges
end

function W.SetBorder(frame, r, g, b, a)
    for _, t in ipairs(frame._edges or {}) do t:SetColorTexture(r, g, b, a) end
end

function W.Section(parent, text)
    local fs = W.Text(parent, 10, W.SECTION_A)
    fs:SetText(text:upper())
    return fs
end

-- Hover tooltip. `holder` (optional) is the widget whose inactive reason is shown.
local function Tip(owner, title, text, holder)
    holder = holder or owner
    owner:HookScript("OnEnter", function(self)
        local reason = holder.inactive and holder.inactiveReason
        if not text and not reason then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, 0.85, 0.85, 0.85, true) end
        if reason then GameTooltip:AddLine(reason, 1, 0.6, 0.2, true) end
        GameTooltip:Show()
    end)
    owner:HookScript("OnLeave", GameTooltip_Hide)
end
W.Tip = Tip

-------------------------------------------------------------------------------
-- Inactive options: w:SetActiveWhen(fn, reason). While fn() is false the
-- option is greyed out, ignores clicks and its tooltip says why.
-- w:Update() re-checks it; W.UpdateAll(list) repaints a whole page.
-------------------------------------------------------------------------------
W.INACTIVE_A = 0.35
local function ApplyActive(w)
    local on = true
    if w.activeFn then on = w.activeFn() and true or false end
    w.inactive = not on
    w:SetAlpha(on and 1 or W.INACTIVE_A)
    if w.OnActiveChanged then w:OnActiveChanged(on) end
end
W.ApplyActive = ApplyActive
local function SetActiveWhen(w, fn, reason)
    w.activeFn, w.inactiveReason = fn, reason
    ApplyActive(w)
    return w
end
function W.UpdateAll(list)
    for _, w in ipairs(list) do if w.Update then w:Update() end end
end

-- Search index: every option, button and slider remembers its page, so the
-- search box can find it (ns.buildingPage is set while a page is built).
W.searchIndex = {}
function W.Index(widget, label, tip)
    if not label or label == "" then return end
    W.searchIndex[#W.searchIndex + 1] = { w = widget, label = label, tip = tip, page = ns.buildingPage }
end

-- Popups that open at the mouse and close on a click anywhere else.
function W.AtCursor(frame)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 6, y / scale + 6)
end

function W.CloseOnOutsideClick(frame)
    local watcher = CreateFrame("Frame", nil, frame)
    watcher:SetScript("OnEvent", function()
        if frame:IsShown() and not frame:IsMouseOver() then frame:Hide() end
    end)
    frame:HookScript("OnShow", function() pcall(watcher.RegisterEvent, watcher, "GLOBAL_MOUSE_DOWN") end)
    frame:HookScript("OnHide", function() watcher:UnregisterAllEvents() end)
end

-------------------------------------------------------------------------------
-- Button: flat, accent border on hover
-------------------------------------------------------------------------------
function W.Button(parent, text, w, h, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h or 22)
    W.Skin(b, 0.6, 0.15, 0.03, 0.025, 0.02)
    b.text = W.Text(b, 11, 0.9)
    b.text:SetPoint("CENTER")
    b.text:SetJustifyH("CENTER")
    b.text:SetText(text)
    b:SetScript("OnEnter", function(self)
        local r, g, bl = W.Accent()
        W.SetBorder(self, r, g, bl, 0.9)
        self.text:SetTextColor(1, 1, 1, 1)
    end)
    b:SetScript("OnLeave", function(self)
        W.SetBorder(self, 1, 1, 1, 0.15)
        self.text:SetTextColor(1, 1, 1, 0.9)
    end)
    b:SetScript("OnClick", onClick)
    Tip(b, text, tip)
    W.Index(b, text, tip)
    return b
end

-------------------------------------------------------------------------------
-- Switch in the EllesmereUI style: label on the left, a pill on the right.
-- On: accent-coloured track, knob right. Off: dark grey track, dim knob left.
-- Same look and colours as EllesmereUI's toggles (track #444 at 65% off,
-- accent at 75% on, knob white 50% / 100%, 75 ms slide); our own textures,
-- so it looks the same without EllesmereUI. Keeps the W.Check API:
-- W.Check(parent, label, get, set, tip) -> row with row:Update().
-------------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\Destroza_QoL\\Media\\"
W.CHECK_ROW = 24                 -- spacing of switch rows in the sidebars
local TG = {
    W = 40, H = 20, PAD = 2,
    OFF = { 0.267, 0.267, 0.267, 0.65 },   -- track off
    ON_A = 0.75,                           -- track on (colour = accent)
    KNOB_OFF_A = 0.5, KNOB_ON_A = 1,
    ANIM = 0.075,
}
local function lerp(a, b, t) return a + (b - a) * t end

function W.Check(parent, label, get, set, tip, icon)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(20)
    row.SetActiveWhen = SetActiveWhen

    local sw = CreateFrame("Frame", nil, row)
    sw:SetSize(TG.W, TG.H)
    sw:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    local track = sw:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetTexture(MEDIA .. "toggle-pill")
    local knobD = TG.H - 2 * TG.PAD
    local knob = sw:CreateTexture(nil, "ARTWORK")
    knob:SetSize(knobD, knobD)
    knob:SetTexture(MEDIA .. "toggle-knob")
    local travel = TG.W - 2 * TG.PAD - knobD
    row.switch = sw

    local text = W.Text(row, 11, 0.9)
    if icon then
        local tex = row:CreateTexture(nil, "ARTWORK")
        tex:SetSize(16, 16)
        tex:SetPoint("LEFT", row, "LEFT", 0, 0)
        tex:SetTexture(icon)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.icon = tex
        text:SetPoint("LEFT", tex, "RIGHT", 6, 0)
    else
        text:SetPoint("LEFT", row, "LEFT", 0, 0)
    end
    text:SetPoint("RIGHT", sw, "LEFT", -6, 0)
    text:SetText(label)
    row.label = text

    local p = get() and 1 or 0          -- 0 = off, 1 = on (animated in between)
    local target = p
    local function Paint(t)
        local r, g, b = W.Accent()
        knob:ClearAllPoints()
        knob:SetPoint("LEFT", sw, "LEFT", TG.PAD + math.floor(travel * t + 0.5), 0)
        track:SetVertexColor(lerp(TG.OFF[1], r, t), lerp(TG.OFF[2], g, t), lerp(TG.OFF[3], b, t),
            lerp(TG.OFF[4], TG.ON_A, t))
        knob:SetVertexColor(1, 1, 1, lerp(TG.KNOB_OFF_A, TG.KNOB_ON_A, t))
    end
    local function Animate(self, elapsed)
        local dir = target == 1 and 1 or -1
        p = p + dir * elapsed / TG.ANIM
        if (dir == 1 and p >= 1) or (dir == -1 and p <= 0) then
            p = target
            self:SetScript("OnUpdate", nil)
        end
        Paint(p)
    end

    -- Update(): show the stored value; slides when visible, snaps otherwise.
    function row:Update()
        ApplyActive(self)
        target = get() and 1 or 0
        if target == p then
            sw:SetScript("OnUpdate", nil)
            Paint(p)
        elseif sw:IsVisible() then
            sw:SetScript("OnUpdate", Animate)
        else
            p = target
            sw:SetScript("OnUpdate", nil)
            Paint(p)
        end
    end
    row:SetScript("OnClick", function(self)
        if self.inactive then return end
        set(not get())
        self:Update()
    end)
    row:SetScript("OnEnter", function(self) if not self.inactive then text:SetTextColor(1, 1, 1, 1) end end)
    row:SetScript("OnLeave", function() text:SetTextColor(1, 1, 1, 0.9) end)
    Tip(row, label, tip)
    W.Index(row, label, tip)
    Paint(p)
    return row
end

-------------------------------------------------------------------------------
-- Lock switch: the standard switch with a lock symbol on its left.
-- Closed lock while on, open (dimmed) while off. Uses EllesmereUI's lock
-- (Damage Meter media) when that is installed, else Blizzard's.
-------------------------------------------------------------------------------
local EUI_LOCK = "Interface\\AddOns\\EllesmereUIDamageMeters\\Media\\"
local euiLock
local function HasEUILock()
    if euiLock == nil then
        local get = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
        local ok, name = false, nil
        if get then ok, name = pcall(get, "EllesmereUIDamageMeters") end
        euiLock = ok and type(name) == "string" or false
    end
    return euiLock
end
function W.LockIcon(locked)
    if HasEUILock() then return EUI_LOCK .. (locked and "dm_locked.png" or "dm_unlocked.png") end
    return locked and "Interface\\Buttons\\LockButton-Locked-Up" or "Interface\\Buttons\\LockButton-Unlocked-Up"
end
function W.LockCheck(parent, label, get, set, tip)
    local row = W.Check(parent, label, get, set, tip, W.LockIcon(false))
    row.icon:SetTexCoord(0, 1, 0, 1)
    row.icon:SetSize(14, 14)
    local function PaintIcon()
        local on = get() and true or false
        row.icon:SetTexture(W.LockIcon(on))
        row.icon:SetVertexColor(1, 1, 1, on and 1 or 0.6)
    end
    local update = row.Update
    function row:Update() update(self); PaintIcon() end
    PaintIcon()
    return row
end

-------------------------------------------------------------------------------
-- Slider: label + value on top, flat track with accent fill below
-------------------------------------------------------------------------------
-- How a slider's number is typed in (default: the stored value as a plain number).
-- Ranks: type the rank, stored as rank x per.
function W.EditRank(per)
    return {
        toText = function(v) return tostring(math.floor(v / per + 0.5)) end,
        parse = function(t) local n = tonumber(t); return n and n * per end,
        hint = "Type the rank.",
    }
end

-- Money: "1g 20s", "50s", "75c" or a plain number (silver).
W.EditMoney = {
    toText = function(v)
        local g, si, c = math.floor(v / 10000), math.floor(v / 100) % 100, v % 100
        local parts = {}
        if g > 0 then parts[#parts + 1] = g .. "g" end
        if si > 0 then parts[#parts + 1] = si .. "s" end
        if c > 0 or #parts == 0 then parts[#parts + 1] = c .. "c" end
        return table.concat(parts, " ")
    end,
    parse = function(t)
        t = t:lower():gsub(",", ".")
        local plain = tonumber(t)
        if plain then return math.floor(plain * 100 + 0.5) end
        local total, found = 0, false
        for n, unit in t:gmatch("([%d%.]+)%s*([gsc])") do
            local x = tonumber(n)
            if x then
                found = true
                total = total + x * (unit == "g" and 10000 or unit == "s" and 100 or 1)
            end
        end
        return found and math.floor(total + 0.5) or nil
    end,
    hint = "Type e.g. 1g 50s, 75s or 20c (a plain number counts as silver).",
}

function W.Slider(parent, label, minV, maxV, step, get, set, fmt, tip, icon, edit)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(32)
    holder.SetActiveWhen = SetActiveWhen
    local name = W.Text(holder, 11, 0.9)
    if icon then
        local tex = holder:CreateTexture(nil, "ARTWORK")
        tex:SetSize(14, 14)
        tex:SetPoint("TOPLEFT", 0, 1)
        tex:SetTexture(icon)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        name:SetPoint("TOPLEFT", tex, "TOPRIGHT", 5, -1)
    else
        name:SetPoint("TOPLEFT", 0, 0)
    end
    name:SetText(label)
    local value = W.Text(holder, 11, 1)
    value:SetPoint("TOPRIGHT", 0, 0)
    value:SetJustifyH("RIGHT")

    local s = CreateFrame("Slider", nil, holder)
    s:SetPoint("BOTTOMLEFT", 0, 4)
    s:SetPoint("BOTTOMRIGHT", 0, 4)
    s:SetHeight(10)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:EnableMouseWheel(true)

    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(1, 1, 1, 0.16)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(4)
    local fillTex = s:CreateTexture(nil, "ARTWORK")
    fillTex:SetPoint("LEFT", track, "LEFT")
    fillTex:SetHeight(4)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(1, 1, 1, 1)
    thumb:SetSize(8, 12)
    s:SetThumbTexture(thumb)

    local function Paint(v)
        local r, g, b = W.Accent()
        fillTex:SetColorTexture(r, g, b, 0.75)
        local w = s:GetWidth()
        local pct = (maxV > minV) and (v - minV) / (maxV - minV) or 0
        fillTex:SetWidth(math.max(1, w * pct))
        value:SetText(fmt and fmt(v) or tostring(v))
    end
    local busy = false
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        Paint(v)
        if not busy then set(v) end
    end)
    s:SetScript("OnMouseWheel", function(self, d)
        self:SetValue(math.max(minV, math.min(maxV, self:GetValue() + d * step)))
    end)
    s:SetScript("OnSizeChanged", function() Paint(s:GetValue()) end)

    -- Click the number to type a value: Enter applies, Escape cancels.
    edit = edit or {}
    local toText = edit.toText or function(v) return tostring(v) end
    local parse = edit.parse or function(t) return tonumber((t:gsub(",", "."))) end
    local box = CreateFrame("EditBox", nil, holder)
    box:SetSize(90, 16)
    box:SetPoint("TOPRIGHT", 2, 2)
    box:SetAutoFocus(false)
    box:SetJustifyH("RIGHT")
    box:SetFont(W.FontPath(), 11, "")
    box:SetTextColor(1, 1, 1, 1)
    box:SetTextInsets(4, 4, 0, 0)
    box:SetMaxLetters(16)
    local boxBg = box:CreateTexture(nil, "BACKGROUND")
    boxBg:SetAllPoints()
    boxBg:SetColorTexture(0, 0, 0, 0.6)
    boxBg:Hide()
    local function Show(editing)
        boxBg:SetShown(editing)
        value:SetShown(not editing)
        if not editing then box:SetText("") end
    end
    box:SetScript("OnEditFocusGained", function(self)
        Show(true)
        self:SetText(toText(get()))
        self:HighlightText()
    end)
    box:SetScript("OnEditFocusLost", function() Show(false) end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self)
        local v = parse(self:GetText() or "")
        if v then
            v = math.max(minV, math.min(maxV, math.floor(v + 0.5)))
            set(v)
            busy = true
            s:SetValue(v)
            busy = false
            Paint(v)
        end
        self:ClearFocus()
    end)
    box:SetScript("OnEnter", function(self)
        if self:HasFocus() then return end
        value:SetTextColor(W.Accent())
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(label, 1, 1, 1)
        GameTooltip:AddLine("Click to type a value, Enter to apply.", 0.85, 0.85, 0.85, true)
        if edit.hint then GameTooltip:AddLine(edit.hint, 0.85, 0.85, 0.85, true) end
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function()
        value:SetTextColor(1, 1, 1, 1)
        GameTooltip_Hide()
    end)
    name:SetPoint("RIGHT", box, "LEFT", -6, 0)

    function holder:OnActiveChanged(on)
        s:EnableMouse(on)
        s:EnableMouseWheel(on)
        box:EnableMouse(on)
        if not on and box:HasFocus() then box:ClearFocus() end
        self:EnableMouse(not on)
    end
    Tip(holder, label, tip)
    function holder:Update()
        ApplyActive(self)
        busy = true
        s:SetValue(get())
        busy = false
        Paint(get())
    end
    Tip(s, label, tip, holder)
    W.Index(holder, label, tip)
    holder:Update()
    return holder
end

-------------------------------------------------------------------------------
-- Single-line input
-------------------------------------------------------------------------------
function W.Input(parent, w, h)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(w, h or 22)
    box:SetAutoFocus(false)
    box:SetFont(W.FontPath(), 11, "")
    box:SetTextColor(1, 1, 1, 1)
    box:SetTextInsets(6, 6, 0, 0)
    W.Skin(box, 0.5, 0.15, 0, 0, 0)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusGained", function(self) W.SetBorder(self, W.Accent()) end)
    box:SetScript("OnEditFocusLost", function(self) W.SetBorder(self, 1, 1, 1, 0.15) end)
    return box
end

-------------------------------------------------------------------------------
-- Money input: label on the left, gold / silver / copper boxes with coin
-- icons on the right. Enter, Tab or clicking away applies; Escape undoes.
-------------------------------------------------------------------------------
local COINS = {
    { key = "g", icon = "Interface\\MoneyFrame\\UI-GoldIcon",   w = 44, max = 5 },
    { key = "s", icon = "Interface\\MoneyFrame\\UI-SilverIcon", w = 30, max = 2 },
    { key = "c", icon = "Interface\\MoneyFrame\\UI-CopperIcon", w = 30, max = 2 },
}
function W.Money(parent, label, get, set, tip, isOn, setOn)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(46)
    -- greying is passed on to the switch and the boxes (not the row, or it dims twice)
    function row:SetActiveWhen(fn, reason)
        self.activeFn, self.inactiveReason = fn, reason
        self:Update()
        return self
    end
    -- top line: label + switch
    local check = W.Check(row, label, isOn, setOn, tip)
    check:SetPoint("TOPLEFT", 0, 0)
    check:SetPoint("TOPRIGHT", 0, 0)
    row.check = check
    -- line below: the three boxes, greyed while the switch is off
    local line = CreateFrame("Frame", nil, row)
    line:SetHeight(20)
    line:SetPoint("TOPLEFT", check, "BOTTOMLEFT", 16, -4)
    line:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    line.inactiveReason = "Inactive: the switch above is off."

    local boxes = {}
    local function Split(v)
        v = math.max(0, math.floor(v or 0))
        return math.floor(v / 10000), math.floor(v / 100) % 100, v % 100
    end
    local function Show()
        local g, si, c = Split(get())
        boxes.g:SetText(tostring(g)); boxes.s:SetText(tostring(si)); boxes.c:SetText(tostring(c))
    end
    local function Apply()
        local g = tonumber(boxes.g:GetText()) or 0
        local si = tonumber(boxes.s:GetText()) or 0
        local c = tonumber(boxes.c:GetText()) or 0
        local v = g * 10000 + si * 100 + c          -- 150 silver becomes 1g 50s
        if v ~= (get() or 0) then set(v) end
        Show()
    end
    local prev
    for _, info in ipairs(COINS) do
        local box = W.Input(line, info.w, 20)
        if prev then box:SetPoint("LEFT", prev, "RIGHT", 8, 0) else box:SetPoint("LEFT", line, "LEFT", 0, 0) end
        box:SetJustifyH("RIGHT")
        box:SetNumeric(true)
        box:SetMaxLetters(info.max)
        local icon = line:CreateTexture(nil, "ARTWORK")
        icon:SetSize(13, 13)
        icon:SetTexture(info.icon)
        icon:SetPoint("LEFT", box, "RIGHT", 3, 0)
        box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        box:SetScript("OnEscapePressed", function(self) self.undo = true; self:ClearFocus() end)
        box:HookScript("OnEditFocusGained", function(self) self.undo = nil; self:HighlightText() end)
        box:HookScript("OnEditFocusLost", function(self)
            self:HighlightText(0, 0)
            if self.undo then self.undo = nil; Show() else Apply() end
        end)
        Tip(box, label, tip, line)
        boxes[info.key] = box
        prev = icon
    end
    -- Tab jumps gold -> silver -> copper -> gold
    local order = { boxes.g, boxes.s, boxes.c }
    for i, b in ipairs(order) do
        b:SetScript("OnTabPressed", function() order[i % 3 + 1]:SetFocus() end)
    end

    function row:Update()
        local rowOn = not self.activeFn or (self.activeFn() and true or false)
        self.inactive = not rowOn
        check.activeFn, check.inactiveReason = self.activeFn, self.inactiveReason
        check:Update()
        local on = rowOn and isOn() and true or false
        line.inactive = not on
        line.inactiveReason = rowOn and "Inactive: the switch above is off." or self.inactiveReason
        line:SetAlpha(on and 1 or W.INACTIVE_A)
        for _, b in pairs(boxes) do
            if not on and b:HasFocus() then b:ClearFocus() end
            b:EnableKeyboard(on)
        end
        if not (boxes.g:HasFocus() or boxes.s:HasFocus() or boxes.c:HasFocus()) then Show() end
    end
    for _, b in pairs(boxes) do
        b:HookScript("OnMouseDown", function(self) if line.inactive then self:ClearFocus() end end)
        b:HookScript("OnEditFocusGained", function(self) if line.inactive then self:ClearFocus() end end)
    end
    W.Index(row, label, tip)
    Show()
    return row
end

-------------------------------------------------------------------------------
-- Multi-line text area with a scroll bar
-------------------------------------------------------------------------------
function W.TextArea(parent)
    local holder = CreateFrame("Frame", nil, parent)
    W.Skin(holder, 0.45, 0.12, 0, 0, 0)
    local sf = CreateFrame("ScrollFrame", nil, holder)
    sf:SetPoint("TOPLEFT", 6, -6)
    sf:SetPoint("BOTTOMRIGHT", -14, 6)
    local edit = CreateFrame("EditBox", nil, sf)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFont(W.FontPath(), 11, "")
    edit:SetTextColor(1, 1, 1, 0.9)
    edit:SetWidth(400)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sf:SetScrollChild(edit)

    -- thin scrollbar like EllesmereUI's panels: 4 px track, white thumb,
    -- only while the text is longer than the box. Drag it or click the track.
    local track = CreateFrame("Frame", nil, holder)
    track:SetWidth(4)
    track:SetPoint("TOPRIGHT", -5, -6)
    track:SetPoint("BOTTOMRIGHT", -5, 6)
    local tbg = track:CreateTexture(nil, "BACKGROUND")
    tbg:SetAllPoints()
    tbg:SetColorTexture(1, 1, 1, 0.02)
    local thumb = CreateFrame("Frame", nil, track)
    thumb:SetWidth(4)
    local ttex = thumb:CreateTexture(nil, "ARTWORK")
    ttex:SetAllPoints()
    ttex:SetColorTexture(1, 1, 1, 0.27)
    local hit = CreateFrame("Button", nil, holder)   -- wider grab area
    hit:SetWidth(14)
    hit:SetPoint("TOPRIGHT", 0, -6)
    hit:SetPoint("BOTTOMRIGHT", 0, 6)
    hit:SetFrameLevel(track:GetFrameLevel() + 2)

    local function Range() return math.max(0, (edit:GetHeight() or 0) - (sf:GetHeight() or 0)) end
    local function Paint()
        local max = Range()
        if max <= 0.5 then track:Hide(); hit:Hide(); sf:SetVerticalScroll(0); return end
        track:Show(); hit:Show()
        local trackH = track:GetHeight()
        local visH = sf:GetHeight()
        local thumbH = math.max(20, trackH * visH / (visH + max))
        thumb:SetHeight(thumbH)
        local cur = math.min(sf:GetVerticalScroll() or 0, max)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, -(cur / max) * (trackH - thumbH))
    end
    local function ScrollTo(v)
        sf:SetVerticalScroll(math.max(0, math.min(Range(), v)))
        Paint()
    end
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(_, delta) ScrollTo((sf:GetVerticalScroll() or 0) - delta * 36) end)
    sf:SetScript("OnSizeChanged", function(_, w) edit:SetWidth(math.max(50, w)); Paint() end)
    edit:HookScript("OnSizeChanged", Paint)
    -- keep the cursor in view while typing
    edit:SetScript("OnCursorChanged", function(self, _, y, _, h)
        if not self:HasFocus() then return end
        local top, visH = sf:GetVerticalScroll() or 0, sf:GetHeight() or 0
        y = -y
        if y < top then ScrollTo(y) elseif y + h > top + visH then ScrollTo(y + h - visH) end
    end)
    local dragging
    hit:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        local max = Range()
        if max <= 0 then return end
        dragging = true
        hit:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then dragging = nil; hit:SetScript("OnUpdate", nil); return end
            local _, cy = GetCursorPosition()
            cy = cy / track:GetEffectiveScale()
            local trackH, thumbH = track:GetHeight(), thumb:GetHeight()
            if trackH <= thumbH then return end
            local frac = ((track:GetTop() or 0) - cy - thumbH / 2) / (trackH - thumbH)
            ScrollTo(math.max(0, math.min(1, frac)) * Range())
        end)
    end)
    hit:SetScript("OnMouseUp", function() dragging = nil; hit:SetScript("OnUpdate", nil) end)
    hit:SetScript("OnMouseWheel", function(_, delta) ScrollTo((sf:GetVerticalScroll() or 0) - delta * 36) end)
    hit:SetScript("OnEnter", function() ttex:SetColorTexture(1, 1, 1, 0.45) end)
    hit:SetScript("OnLeave", function() if not dragging then ttex:SetColorTexture(1, 1, 1, 0.27) end end)
    track:Hide(); hit:Hide()

    holder:EnableMouse(true)
    holder:SetScript("OnMouseDown", function() edit:SetFocus() end)
    holder.edit = edit
    holder.scroll = sf
    function holder:SetText(t) edit:SetText(t or ""); edit:SetCursorPosition(0); sf:SetVerticalScroll(0); Paint() end
    function holder:GetText() return edit:GetText() end
    function holder:SelectAll() edit:SetFocus(); edit:HighlightText() end
    return holder
end

-------------------------------------------------------------------------------
-- Dropdown: a flat button, the list opens below it.
-- items() -> { "a", "b", ... }   get() -> current   set(value)
-------------------------------------------------------------------------------
local openList

function W.Dropdown(parent, w, items, get, set, empty)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 22)
    W.Skin(b, 0.6, 0.15, 0.03, 0.025, 0.02)
    b.text = W.Text(b, 11, 0.9)
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -20, 0)
    local arrow = W.Text(b, 11, 0.6)
    arrow:SetPoint("RIGHT", -7, 0)
    arrow:SetText("v")

    function b:Update()
        local v = get()
        self.text:SetText(v or ("|cff888888" .. (empty or "-") .. "|r"))
    end

    -- Parented to UIParent so a scroll frame can't clip it.
    local list = CreateFrame("Frame", nil, UIParent)
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    b:HookScript("OnHide", function() list:Hide() end)
    list:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
    list:SetWidth(w)
    W.Skin(list, 0.98, 0.15)
    list:Hide()
    W.CloseOnOutsideClick(list)
    list.rows = {}
    list:HookScript("OnHide", function() list.hiddenAt = GetTime() end)

    local function Open()
        local all = items()
        local cur = get()
        for i, v in ipairs(all) do
            local r = list.rows[i]
            if not r then
                r = CreateFrame("Button", nil, list)
                r:SetHeight(20)
                r:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 20)
                r:SetPoint("RIGHT", -1, 0)
                r.hl = r:CreateTexture(nil, "BACKGROUND")
                r.hl:SetAllPoints()
                r.hl:SetColorTexture(1, 1, 1, 0.06)
                r.hl:Hide()
                r.text = W.Text(r, 11, 0.9)
                r.text:SetPoint("LEFT", 8, 0)
                r.text:SetPoint("RIGHT", -8, 0)
                r:SetScript("OnEnter", function(self) self.hl:Show() end)
                r:SetScript("OnLeave", function(self) self.hl:Hide() end)
                r:SetScript("OnClick", function(self)
                    list:Hide()
                    set(self.value)
                    b:Update()
                end)
                list.rows[i] = r
            end
            r.value = v
            r.text:SetText(v)
            if v == cur then r.text:SetTextColor(W.Accent()) else r.text:SetTextColor(1, 1, 1, 0.9) end
            r:Show()
        end
        for i = #all + 1, #list.rows do list.rows[i]:Hide() end
        list:SetHeight(math.max(22, #all * 20 + 2))
        if #all == 0 then return end
        if openList and openList ~= list then openList:Hide() end
        openList = list
        list:Show()
    end

    b:SetScript("OnClick", function()
        if list:IsShown() then list:Hide()
        elseif GetTime() - (list.hiddenAt or 0) > 0.2 then Open() end
    end)
    b:SetScript("OnEnter", function(self) W.SetBorder(self, W.Accent()) end)
    b:SetScript("OnLeave", function(self) W.SetBorder(self, 1, 1, 1, 0.15) end)
    b:Update()
    return b
end

-------------------------------------------------------------------------------
-- Dialog: message, optional input, OK / Cancel.  W.Dialog{ title, text,
-- input = default text or nil, ok = "OK", onOk(inputText) }
-------------------------------------------------------------------------------
local dlg
function W.Dialog(o)
    if not dlg then
        dlg = CreateFrame("Frame", "Destroza_QoLDialog", UIParent)
        dlg:SetSize(360, 150)
        dlg:SetPoint("CENTER", 0, 120)
        dlg:SetFrameStrata("FULLSCREEN_DIALOG")
        dlg:SetToplevel(true)
        dlg:EnableMouse(true)
        W.Skin(dlg, 0.98, 0.15)
        tinsert(UISpecialFrames, dlg:GetName())
        dlg.title = W.Text(dlg, 13, 1)
        dlg.title:SetPoint("TOPLEFT", 14, -12)
        dlg.text = W.Text(dlg, 11, 0.85)
        dlg.text:SetPoint("TOPLEFT", 14, -34)
        dlg.text:SetWidth(332)
        dlg.text:SetWordWrap(true)
        dlg.input = W.Input(dlg, 332, 22)
        dlg.cancel = W.Button(dlg, "Cancel", 100, 22, function() dlg:Hide() end)
        dlg.cancel:SetPoint("BOTTOMRIGHT", -14, 12)
        dlg.ok = W.Button(dlg, "OK", 100, 22, function()
            local t = dlg.input:IsShown() and dlg.input:GetText() or nil
            dlg:Hide()
            if dlg.onOk then dlg.onOk(t) end
        end)
        dlg.ok:SetPoint("RIGHT", dlg.cancel, "LEFT", -8, 0)
        dlg.input:SetScript("OnEnterPressed", function() dlg.ok:Click() end)
    end
    local r, g, b = W.Accent()
    dlg.title:SetText(o.title or "Destroza QoL")
    dlg.title:SetTextColor(r, g, b, 1)
    dlg.text:SetText(o.text or "")
    dlg.ok.text:SetText(o.ok or "OK")
    dlg.onOk = o.onOk
    local th = dlg.text:GetStringHeight()
    dlg.input:ClearAllPoints()
    dlg.input:SetPoint("TOPLEFT", dlg.text, "BOTTOMLEFT", 0, -10)
    if o.input ~= nil then
        dlg.input:Show()
        dlg.input:SetText(o.input)
        dlg:SetHeight(34 + th + 10 + 22 + 46)
        dlg:Show()
        dlg.input:SetFocus()
        dlg.input:HighlightText()
    else
        dlg.input:Hide()
        dlg:SetHeight(34 + th + 46)
        dlg:Show()
    end
end

-------------------------------------------------------------------------------
-- Flow: options stacked top-down that close up when some are hidden.
--   local F = W.Flow(panel, { pad = 14, top = -10 })
--   F:Add(frame, height, indent, opts)   opts: stretch (default true),
--       sub (hide while the row's activeFn is false), when = fn (shown while
--       fn() is true), x = extra left offset
--   F:Space(h), F:Head(text), F:Relayout() -> used height
-- A sub-option is an option that only matters while the one above it is on
-- (its SetActiveWhen): it disappears instead of being greyed out. Its parent
-- is the row added before it with a smaller indent. Options that can't work
-- for another reason (an addon missing ...) stay greyed out.
-- The search still finds hidden options: W.Reveal(widget) shows it (greyed)
-- until the window closes and returns the parent to flash.
-------------------------------------------------------------------------------
local Flow = {}
Flow.__index = Flow

function W.Flow(parent, o)
    o = o or {}
    return setmetatable({ parent = parent, pad = o.pad or 14, top = o.top or -10, rows = {},
        onLayout = o.onLayout }, Flow)
end

function Flow:Add(f, h, indent, o)
    o = o or {}
    local row = { f = f, h = h, x = self.pad + (indent or 0) + (o.x or 0), indent = indent or 0,
        stretch = o.stretch ~= false, sub = o.sub, when = o.when }
    for i = #self.rows, 1, -1 do
        local p = self.rows[i]
        if p.f and not p.head and p.indent < row.indent then row.parent = p; break end
    end
    self.rows[#self.rows + 1] = row
    f.flowRow, f.flow = row, self
    return f
end

-- A header is hidden when every option under it (up to the next header) is.
function Flow:Head(text, gap)
    local s = W.Section(self.parent, text)
    local row = { f = s, h = 20, gapBefore = gap or 6, x = self.pad, indent = -1, head = true, stretch = false }
    self.rows[#self.rows + 1] = row
    return s
end

function Flow:Space(h)
    self.rows[#self.rows + 1] = { space = h }
end

local function Shown(row)
    if row.forced then return true end
    if (row.sub or row.when) and row.parent and not Shown(row.parent) then return false end
    if row.when then return row.when() and true or false end
    if row.sub and row.f.activeFn then return row.f.activeFn() and true or false end
    return true
end
W.RowShown = Shown

function Flow:Relayout()
    local y = self.top
    -- headers: shown when something below them is
    local headShown, cur = {}, nil
    for _, r in ipairs(self.rows) do
        if r.head then cur = r; headShown[r] = false
        elseif cur and r.f and Shown(r) then headShown[cur] = true end
    end
    local lastShown = true
    for _, r in ipairs(self.rows) do
        if r.space then
            if lastShown then y = y - r.space end
        else
            local on
            if r.head then on = headShown[r] ~= false else on = Shown(r) end
            r.f:SetShown(on)
            lastShown = on
            if on then
                if r.head then y = y - (r.gapBefore or 0) end
                r.f:ClearAllPoints()
                r.f:SetPoint("TOPLEFT", self.parent, "TOPLEFT", r.x, y)
                if r.stretch then r.f:SetPoint("RIGHT", self.parent, "RIGHT", -self.pad, 0) end
                local h = type(r.h) == "function" and r.h() or r.h
                y = y - h
            end
        end
    end
    self.height = -y + 10
    if self.onLayout then self.onLayout(self.height) end
    return self.height
end

-- Search: show a hidden option (greyed) until the window is closed.
local revealed = {}
function W.Reveal(w)
    local row = w.flowRow
    if not row then return nil end
    local hidden = not Shown(row)
    if hidden then
        local r = row
        while r do r.forced = true; revealed[#revealed + 1] = r; r = (r.sub or r.when) and r.parent or nil end
        if w.flow then w.flow:Relayout() end
        if w.Update then w:Update() end
    end
    return hidden and row.parent and row.parent.f or nil
end

-- Mark a widget already in a Flow as a sub-option: hidden while fn() is false
-- (or, without fn, while its own SetActiveWhen is false).
function W.SubOption(w, fn)
    local row = w.flowRow
    if not row then return w end
    if fn then row.when = fn else row.sub = true end
    return w
end
function W.ClearReveals()
    for _, r in ipairs(revealed) do r.forced = nil end
    wipe(revealed)
end

-------------------------------------------------------------------------------
-- Scroll page: a page whose content scrolls with the mouse wheel; a thin
-- EllesmereUI-style bar shows when it doesn't fit. page.content is the parent
-- for everything; content:SetHeight(h) after a layout. W.ScrollTo(w) brings
-- a widget into view.
-------------------------------------------------------------------------------
function W.ScrollPage(page)
    local sf = CreateFrame("ScrollFrame", nil, page)
    sf:SetPoint("TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", -6, 0)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(1, 1)
    sf:SetScrollChild(content)
    -- the content is as wide as the view (it can't anchor to a scroll frame)
    local function Fit() local w = sf:GetWidth(); if w and w > 1 then content:SetWidth(w) end end
    sf:SetScript("OnSizeChanged", Fit)
    page:HookScript("OnShow", Fit)
    page.FitContent = Fit
    local track = page:CreateTexture(nil, "OVERLAY")
    track:SetColorTexture(1, 1, 1, 0.05)
    track:SetPoint("TOPRIGHT", -2, -8)
    track:SetPoint("BOTTOMRIGHT", -2, 8)
    track:SetWidth(3)
    local thumb = page:CreateTexture(nil, "OVERLAY", nil, 1)
    thumb:SetColorTexture(1, 1, 1, 0.35)
    thumb:SetWidth(3)
    local function Range() return math.max(0, content:GetHeight() - sf:GetHeight()) end
    local function Paint()
        local max = Range()
        if max <= 0.5 then track:Hide(); thumb:Hide(); sf:SetVerticalScroll(0); return end
        track:Show(); thumb:Show()
        local th = track:GetHeight()
        local h = math.max(24, th * sf:GetHeight() / content:GetHeight())
        thumb:SetHeight(h)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, -(th - h) * (sf:GetVerticalScroll() / max))
    end
    local function Set(v) sf:SetVerticalScroll(math.max(0, math.min(Range(), v))); Paint() end
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(_, d) Set(sf:GetVerticalScroll() - d * 60) end)
    content:SetScript("OnSizeChanged", Paint)
    sf:HookScript("OnSizeChanged", Paint)
    page.content, page.scroll = content, sf
    page.ViewHeight = function() return sf:GetHeight() end
    page.ScrollTo = function(_, w)
        local top, wt = content:GetTop(), w:GetTop()
        if not (top and wt) then return end
        local off = top - wt
        local cur, vh = sf:GetVerticalScroll(), sf:GetHeight()
        if off < cur + 10 or off > cur + vh - 60 then Set(off - 40) end
    end
    page.ScrollPaint = Paint
    return content
end

-------------------------------------------------------------------------------
-- Smart search (shared by every search box): every word you type must be in
-- the text - in any order, as the start of a word ("rapid lib" finds "Libram
-- of Rapidity") or, from 3 letters, anywhere in it. Case, colour codes and
-- punctuation don't matter.
--   local words = W.SearchWords(typed)        -- once per keystroke
--   W.SearchMatch(words, W.SearchPrep(text))   -- nil = no match, else a score
-- (higher = better: word starts count more than hits inside a word).
-------------------------------------------------------------------------------
function W.SearchPrep(text)
    text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    text = text:lower():gsub("[^%w]+", " ")
    return " " .. text
end

function W.SearchWords(typed)
    local words = {}
    for w in W.SearchPrep(typed):gmatch("%S+") do words[#words + 1] = w end
    return words
end

function W.SearchMatch(words, hay)
    if not words or #words == 0 then return 0 end
    local score = 0
    for _, w in ipairs(words) do
        if hay:find(" " .. w, 1, true) then
            score = score + 2
        elseif #w >= 3 and hay:find(w, 1, true) then
            score = score + 1
        else
            return nil
        end
    end
    return score
end
