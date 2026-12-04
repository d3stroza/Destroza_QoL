-- Destroza QoL - Myslot page: saved profiles | text box | what to include
local _, ns = ...
local W = ns.W
local D = ns.MS

local ROW_H = 20

local function Settings()
    local st = D.Store()
    if not st.inc then
        st.inc = { bars = {}, pet = true, keyboard = true, gamepad = true, macroAcc = true, macroChar = true,
                   cvars = false, force = false, allowClear = false,
                   clearBars = false, clearBinds = false, clearMacros = false }
        for _, b in ipairs(D.BARS) do st.inc.bars[b[1]] = true end
    end
    return st.inc
end

-- Myslot opt from the ticks (ticked = included = not ignored)
local function BuildOpt()
    local s = Settings()
    local o = D.NewOpt()
    for i = 1, 15 do o.ignoreActionBars[i] = true end
    for _, b in ipairs(D.BARS) do o.ignoreActionBars[b[1]] = not s.bars[b[1]] end
    -- pages 11-15 (not on Forever) follow the main bar
    for i = 11, 15 do o.ignoreActionBars[i] = not s.bars[1] end
    o.ignorePetActionBar = not s.pet
    o.ignoreBindings.KEYBOARD = not s.keyboard
    o.ignoreBindings.GAMEPAD = not s.gamepad
    o.ignoreMacros.ACCOUNT = not s.macroAcc
    o.ignoreMacros.CHARACTOR = not s.macroChar
    o.ignoreCVars = not s.cvars
    return o
end

local function BuildClearOpt()
    local s = Settings()
    local c = D.NewClearOpt()
    if s.clearBars then for i = 1, 15 do c.ignoreActionBars[i] = true end end
    if s.clearBinds then c.ignoreBindings.KEYBOARD, c.ignoreBindings.GAMEPAD = true, true end
    if s.clearMacros then c.ignoreMacros.ACCOUNT, c.ignoreMacros.CHARACTOR = true, true end
    return c
end

local function When(t) return t and date("%d.%m.%Y %H:%M", t) or "" end

function ns.pageBuilders.myslot(page)
    local selected, offset = nil, 0
    local box, status, rows, bkRows = nil, nil, {}, {}
    local widgets = {}

    -------------------------------------------------------------------------
    -- Left: saved profiles + backups
    -------------------------------------------------------------------------
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -8)
    left:SetPoint("BOTTOMLEFT", 8, 8)
    left:SetWidth(250)
    W.Skin(left, 0.25, 0.06, 0, 0, 0)

    local h1 = W.Section(left, "Saved profiles")
    h1:SetPoint("TOPLEFT", 12, -12)

    local list = CreateFrame("Frame", nil, left)
    list:SetPoint("TOPLEFT", 8, -30)
    list:SetPoint("RIGHT", -8, 0)
    local VISIBLE = 15
    list:SetHeight(VISIBLE * ROW_H)
    W.Skin(list, 0.3, 0.06, 0, 0, 0)
    list:EnableMouseWheel(true)

    local function Paint() end -- defined below

    for i = 1, VISIBLE do
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(ROW_H)
        r:SetPoint("TOPLEFT", 1, -(i - 1) * ROW_H)
        r:SetPoint("RIGHT", -1, 0)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.name = W.Text(r, 11, 0.9)
        r.name:SetPoint("LEFT", 8, 0)
        r.name:SetPoint("RIGHT", -8, 0)
        r:SetScript("OnClick", function(self)
            selected = self.index
            local p = D.Exports()[selected]
            if p then box:SetText(p.value); status:SetText("Profile: |cffffffff" .. p.name .. "|r") end
            Paint()
        end)
        r:SetScript("OnEnter", function(self)
            if not self.index then return end
            local p = D.Exports()[self.index]
            if not p then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(p.name, 1, 1, 1)
            GameTooltip:AddLine("Saved " .. When(p.time), 0.85, 0.85, 0.85)
            GameTooltip:AddLine("Click: show in the text box", 0.85, 0.85, 0.85)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        rows[i] = r
    end

    local empty = W.Text(list, 11, W.DIM_A)
    empty:SetPoint("CENTER")
    empty:SetText("No saved profiles yet")

    list:SetScript("OnMouseWheel", function(_, d)
        local maxOff = math.max(0, #D.Exports() - VISIBLE)
        offset = math.max(0, math.min(maxOff, offset - d))
        Paint()
    end)

    Paint = function()
        local all = D.Exports()
        local maxOff = math.max(0, #all - VISIBLE)
        offset = math.max(0, math.min(offset, maxOff))
        local r, g, b = W.Accent()
        for i, row in ipairs(rows) do
            local idx = i + offset
            local p = all[idx]
            row.index = p and idx or nil
            if p then
                row:Show()
                row.name:SetText(p.name)
                if idx == selected then
                    row.bg:SetColorTexture(r, g, b, 0.22)
                    row.name:SetTextColor(1, 1, 1, 1)
                else
                    row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
                    row.name:SetTextColor(1, 1, 1, 0.85)
                end
            else
                row:Hide()
            end
        end
        empty:SetShown(#all == 0)
        for i, br in ipairs(bkRows) do
            local bk = D.Backups()[#D.Backups() - i + 1]
            br.data = bk
            if bk then
                br.text:SetText("Backup " .. When(bk.time))
                br:Show()
            else
                br:Hide()
            end
        end
    end

    -- buttons under the list
    local function SelectedProfile()
        return selected and D.Exports()[selected]
    end
    local bSave = W.Button(left, "Save text as...", 113, 22, function()
        local text = box:GetText()
        if not D.Valid(text) then ns.Print("The text box holds no valid Myslot string - export first."); return end
        local p = SelectedProfile()
        W.Dialog({ title = "Save profile", text = "Name for this profile:", input = p and p.name or (UnitName("player") .. " - " .. date("%d.%m.%Y")),
            ok = "Save", onOk = function(name)
                name = strtrim(name or "")
                if name == "" then return end
                D.Save(name, text)
                for i, q in ipairs(D.Exports()) do if q.name == name then selected = i end end
                status:SetText("Profile: |cffffffff" .. name .. "|r")
                Paint()
            end })
    end, "Saves the string in the text box under a name (same name: replaces it).")
    bSave:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -8)
    local bDel = W.Button(left, "Delete", 113, 22, function()
        local p = SelectedProfile()
        if not p then return end
        W.Dialog({ title = "Delete profile", text = ("Delete the profile |cffffffff%s|r?"):format(p.name), ok = "Delete",
            onOk = function() D.Delete(selected); selected = nil; Paint() end })
    end)
    bDel:SetPoint("TOPRIGHT", list, "BOTTOMRIGHT", 0, -8)
    local bShare = W.Button(left, "Share in chat", 234, 22, function()
        if not SelectedProfile() then ns.Print("Select a saved profile first."); return end
        D.Share(selected)
    end, "Puts a link to the selected profile in your chat box. Players with Myslot or Destroza QoL can click it to get the profile.")
    bShare:SetPoint("TOPLEFT", bSave, "BOTTOMLEFT", 0, -6)

    local h2 = W.Section(left, "Backups (before each import)")
    h2:SetPoint("TOPLEFT", bShare, "BOTTOMLEFT", 4, -16)
    for i = 1, 3 do
        local br = CreateFrame("Button", nil, left)
        br:SetHeight(ROW_H)
        br:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", -4, -4 - (i - 1) * ROW_H)
        br:SetPoint("RIGHT", left, "RIGHT", -8, 0)
        br.text = W.Text(br, 11, 0.8)
        br.text:SetPoint("LEFT", 8, 0)
        br:SetScript("OnClick", function(self)
            if not self.data then return end
            selected = nil
            box:SetText(self.data.value)
            status:SetText("Backup from |cffffffff" .. When(self.data.time) .. "|r - click Import to go back to it")
            Paint()
        end)
        br:SetScript("OnEnter", function(self) self.text:SetTextColor(W.Accent()) end)
        br:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1, 0.8) end)
        bkRows[i] = br
    end

    -------------------------------------------------------------------------
    -- Right: what to include, import options, danger zone
    -------------------------------------------------------------------------
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPRIGHT", -8, -8)
    right:SetPoint("BOTTOMRIGHT", -8, 8)
    right:SetWidth(250)
    W.Skin(right, 0.25, 0.06, 0, 0, 0)

    -- Everything is placed by Reflow() from top to bottom, so groups can fold.
    -- Only one group is open at a time (accordion), so it always fits.
    local items = {}          -- { w = widget, h = height, indent = px, group = key or nil, x = extra }
    local open = ns.db.bbOpen or {}
    ns.db.bbOpen = open
    local Toggle
    local function Add(w, h, indent, group)
        local it = { w = w, h = h, indent = indent or 0, group = group }
        items[#items + 1] = it
        -- search: open the folded group the option is in, then show it
        w.revealFn = function()
            if it.group and not open[it.group] then Toggle(it.group) end
            if it.forced == nil and it.w.activeFn and not it.w.activeFn() then it.forced = true end
        end
        return w
    end
    local function Reflow()
        local y = -10
        for _, it in ipairs(items) do
            local show = not it.group or open[it.group]
            -- sub-options (indented, depending on the option above) close up while it is off
            if show and (it.indent or 0) > 0 and it.w.activeFn and not it.w.activeFn() and not it.forced then
                show = false
            end
            it.w:SetShown(show)
            if show then
                it.w:ClearAllPoints()
                it.w:SetPoint("TOPLEFT", right, "TOPLEFT", 12 + (it.indent or 0), y)
                if it.stretch then it.w:SetPoint("RIGHT", right, "RIGHT", -10, 0) end
                y = y - it.h
            end
        end
    end
    local function Head(text)
        local s = W.Section(right, text)
        Add(s, 21)
        return s
    end
    local function Check(label, get, set, tip, indent, group)
        local c = W.Check(right, label, get, set, tip)
        Add(c, 22, indent, group)
        items[#items].stretch = true
        widgets[#widgets + 1] = c
        return c
    end
    function Toggle(group)
        local was = open[group]
        for k in pairs(open) do open[k] = nil end
        open[group] = not was or nil
        Reflow()
        page:Refresh()
    end
    -- fold arrow: points right when closed, down when open
    local CHEV = "Interface\\AddOns\\Destroza_QoL\\Media\\chevron-"
    local function Chevron(parent, key, size)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(size + 6, size + 6)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetSize(size, size)
        b.tex:SetPoint("CENTER")
        function b:Paint(hover)
            local r, g, bl = W.Accent()
            self.tex:SetTexture(CHEV .. (open[key] and "down" or "right"))
            if hover then self.tex:SetVertexColor(1, 1, 1, 1) else self.tex:SetVertexColor(r, g, bl, 1) end
        end
        b:SetScript("OnClick", function() Toggle(key) end)
        b:SetScript("OnEnter", function(self)
            self:Paint(true)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(open[key] and "Hide the single parts" or "Show the single parts", 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self) self:Paint(false); GameTooltip:Hide() end)
        widgets[#widgets + 1] = { Update = function() b:Paint(false) end }
        b:Paint(false)
        return b
    end
    -- a switch for a whole group, with an arrow next to it to fold its parts out
    local function Group(key, label, parts, tip)
        local c = Check(label,
            function() for _, p in ipairs(parts) do if p.get() then return true end end return false end,
            function(v) for _, p in ipairs(parts) do p.set(v) end; page:Refresh() end,
            (tip and (tip .. " ") or "") .. "The arrow next to the switch shows the single parts.")
        local b = Chevron(c, key, 12)
        b:SetPoint("RIGHT", c.switch, "LEFT", -4, 0)
        c.label:SetPoint("RIGHT", b, "LEFT", -2, 0)
        for _, p in ipairs(parts) do
            Check(p.label, p.get, function(v) p.set(v); page:Refresh() end, p.tip, 14, key)
        end
        return c
    end
    local S = Settings
    local function Part(label, get, set, tip) return { label = label, get = get, set = set, tip = tip } end

    Head("What to export / import")
    local bars = {}
    for _, b in ipairs(D.BARS) do
        local id = b[1]
        bars[#bars + 1] = Part(b[2], function() return S().bars[id] end, function(v) S().bars[id] = v end)
    end
    bars[#bars + 1] = Part("Pet bar", function() return S().pet end, function(v) S().pet = v end)
    Group("bars", "Action bars", bars, "Every action bar and the pet bar.")
    Group("binds", "Key bindings", {
        Part("Keyboard", function() return S().keyboard end, function(v) S().keyboard = v end),
        Part("Gamepad", function() return S().gamepad end, function(v) S().gamepad = v end),
    }, "Your key bindings.")
    Group("macros", "Macros", {
        Part("General macros", function() return S().macroAcc end, function(v) S().macroAcc = v end),
        Part("Character macros", function() return S().macroChar end, function(v) S().macroChar = v end),
    }, "Your macros.")
    Check("CVars (Myslot's list)", function() return S().cvars end, function(v) S().cvars = v end,
        "Myslot's own short list of gameplay / UI CVars. For all changed CVars use the Character Setup page.")

    -- Advanced: folded away by default
    local adv = CreateFrame("Button", nil, right)
    adv:SetSize(226, 20)
    W.Skin(adv, 0.35, 0.12, 0, 0, 0)
    adv.text = W.Text(adv, 10, 0.8)
    adv.text:SetPoint("LEFT", 6, 0)
    adv.text:SetText("ADVANCED")
    adv:SetScript("OnClick", function() Toggle("adv") end)
    W.Tip(adv, "Advanced", "Import options and removing everything at once. Usually not needed.")
    items[#items + 1] = { w = CreateFrame("Frame", nil, right), h = 8, indent = 0 }   -- gap
    Add(adv, 28)
    items[#items].stretch = true
    local function AdvHead(text)
        local h = W.Section(right, text)
        Add(h, 19, 0, "adv")
    end
    AdvHead("Import")
    Check("Force import (ignore bad checksum)", function() return S().force end, function(v) S().force = v end,
        "Imports a string even when its checksum doesn't match (e.g. a few letters went missing while copying).", 0, "adv")
    Check("Clear before import", function() return S().allowClear end, function(v) S().allowClear = v; Reflow(); page:Refresh() end,
        "Empties the ticked parts first, so nothing of the old setup is left over. A backup is made before.", 0, "adv")
    local clr = {}
    clr[1] = Check("Action bars", function() return S().clearBars end, function(v) S().clearBars = v end, nil, 18, "adv")
    clr[2] = Check("Key bindings", function() return S().clearBinds end, function(v) S().clearBinds = v end, nil, 18, "adv")
    clr[3] = Check("Macros", function() return S().clearMacros end, function(v) S().clearMacros = v end, nil, 18, "adv")
    for _, c in ipairs(clr) do
        c:SetActiveWhen(function() return S().allowClear end, "Inactive: Clear before import is off.")
    end
    AdvHead("Remove everything now")
    local function Danger(label, what, word)
        local b = W.Button(right, label, 226, 22, function()
            W.Dialog({ title = label, text = ("Type |cffff5050%s|r to confirm. This can't be undone (export a backup first)."):format(word),
                input = "", ok = "Remove", onOk = function(t)
                    if t == word then D.ClearAll(what) else ns.Print("Not removed - type " .. word .. " to confirm.") end
                end })
        end, "Asks you to type a word to confirm.")
        Add(b, 24, 0, "adv")
        items[#items].stretch = true
    end
    Danger("Remove all action bars", "ACTION", "ACTION")
    Danger("Remove all key bindings", "BINDING", "BINDING")
    Danger("Remove all macros", "MACRO", "MACRO")
    local advArrow = Chevron(adv, "adv", 12)
    advArrow:SetPoint("RIGHT", -2, 0)
    advArrow:EnableMouse(false)          -- the whole bar is the button
    Reflow()

    -------------------------------------------------------------------------
    -- Middle: text box + buttons
    -------------------------------------------------------------------------
    local mid = CreateFrame("Frame", nil, page)
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 8, 0)
    mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", -8, 0)

    status = W.Text(mid, 11, 0.8)
    status:SetPoint("TOPLEFT", 4, -4)
    status:SetPoint("RIGHT", -4, 0)
    status:SetText("Export your bars, key bindings and macros - or paste a string (Myslot strings work too)")

    box = W.TextArea(mid)
    box:SetPoint("TOPLEFT", 0, -22)
    box:SetPoint("BOTTOMRIGHT", 0, 64)

    local function Export()
        local s = D.Export(BuildOpt())
        if s then
            selected = nil
            box:SetText(s)
            status:SetText("Exported |cffffffff" .. (UnitName("player") or "") .. "|r - Save it or copy it (Ctrl+C)")
            Paint()
        end
    end
    local busy = false
    local function Import()
        if busy then return end
        local text = box:GetText()
        if not text or strtrim(text) == "" then ns.Print("Paste a string first (from here or from Myslot)."); return end
        local s = S()
        local warn = s.allowClear and (s.clearBars or s.clearBinds or s.clearMacros)
            and "\n\n|cffff5050The ticked parts are cleared first.|r" or ""
        W.Dialog({ title = "Import", text = "Import this string onto |cffffffff" .. UnitName("player") .. "|r? A backup is saved first." .. warn,
            ok = "Import", onOk = function()
                busy = true
                D.Import(text, BuildOpt(), BuildClearOpt(), s.allowClear, s.force, function(ok)
                    busy = false
                    status:SetText(ok and "|cff40ff40Imported.|r" or "|cffff5050Import stopped - see chat.|r")
                    Paint()
                end)
            end })
    end
    D.OnProgress = function(p)
        if p then status:SetText(("Importing... %d%%"):format(math.floor(p * 100))) end
    end

    local bExp = W.Button(mid, "Export", 120, 28, Export, "Your action bars, key bindings and macros as one string (what is ticked on the right).")
    bExp:SetPoint("BOTTOMLEFT", 0, 30)
    local bImp = W.Button(mid, "Import", 120, 28, Import, "Applies the string in the text box to this character.")
    bImp:SetPoint("LEFT", bExp, "RIGHT", 8, 0)
    local bSel = W.Button(mid, "Select all", 90, 28, function() box:SelectAll() end, "Then Ctrl+C to copy.")
    bSel:SetPoint("LEFT", bImp, "RIGHT", 8, 0)
    local bClr = W.Button(mid, "Empty box", 90, 28, function() box:SetText(""); selected = nil; status:SetText(""); Paint() end)
    bClr:SetPoint("LEFT", bSel, "RIGHT", 8, 0)
    local hint = W.Text(mid, 10, W.DIM_A)
    hint:SetPoint("BOTTOMLEFT", 2, 8)
    hint:SetPoint("RIGHT", -2, 0)
    hint:SetWordWrap(true)
    hint:SetText("Compatible with Myslot: Myslot strings import here, and these strings import in Myslot.")

    -- Shared profiles from chat links
    ns.ShowMyslotText = function(text, title)
        ns.Toggle("myslot")
        selected = nil
        box:SetText(text)
        status:SetText("Received |cffffffff" .. (title or "") .. "|r - check it, then Import")
        Paint()
    end

    function page:Refresh()
        for _, w in ipairs(widgets) do w:Update() end
        Paint()
    end
    ns.MyslotPaint = function() Paint() end
end
