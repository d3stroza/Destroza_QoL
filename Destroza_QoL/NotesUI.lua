-- Destroza QoL - Notes page: to-do lists side by side (Account + one per
-- character) and an overview of all item notes with search.
local _, ns = ...
local W = ns.W

local COLS = 4
local ROW_H = 20
local GAP = 8

local function BuildNotes(page)
    local N = ns.Notes
    local views = {}

    ---------------------------------------------------------------------------
    -- Top bar: Lists | Item Notes
    ---------------------------------------------------------------------------
    local viewBtns = {}
    local function PaintViewBtns()
        local r, g, b = W.Accent()
        for key, btn in pairs(viewBtns) do
            local on = ns.db.notes.view == key
            if on then W.SetBorder(btn, r, g, b, 0.9) else W.SetBorder(btn, 1, 1, 1, 0.15) end
            btn.text:SetTextColor(1, 1, 1, on and 1 or 0.6)
        end
    end
    local function ShowView()
        for key, v in pairs(views) do v:SetShown(ns.db.notes.view == key) end
        PaintViewBtns()
        local v = views[ns.db.notes.view]
        if v and v.Refresh then v:Refresh() end
    end
    local x = 8
    for _, t in ipairs({ { "lists", "Notes" }, { "items", "Item Notes" } }) do
        local b = W.Button(page, t[2], 100, 22, function() ns.db.notes.view = t[1]; ShowView() end)
        b:SetPoint("TOPLEFT", x, -8)
        b:HookScript("OnLeave", PaintViewBtns)
        viewBtns[t[1]] = b
        x = x + 106
    end

    local function Area()
        local f = CreateFrame("Frame", nil, page)
        f:SetPoint("TOPLEFT", 8, -38)
        f:SetPoint("BOTTOMRIGHT", -8, 8)
        f:Hide()
        return f
    end

    ---------------------------------------------------------------------------
    -- Lists: Account + characters, four free-text pads side by side (like
    -- Notepad). One small toolbar at the top formats what is selected in the
    -- pad you are typing in: colours, clear formatting, a done box, a dash.
    ---------------------------------------------------------------------------
    local lists = Area()
    views.lists = lists
    local firstCol = 1
    local columns = {}
    local active          -- the pad that had the focus last

    local prevBtn = W.Button(page, "<", 24, 22, function() firstCol = math.max(1, firstCol - 1); lists:Refresh() end,
        "Earlier characters.")
    local nextBtn = W.Button(page, ">", 24, 22, function() firstCol = firstCol + 1; lists:Refresh() end,
        "More characters.")
    nextBtn:SetPoint("TOPRIGHT", -8, -8)
    prevBtn:SetPoint("RIGHT", nextBtn, "LEFT", -4, 0)
    local showHidden = W.Button(page, "Show hidden", 110, 22, function()
        wipe(ns.db.notes.hidden); lists:Refresh()
    end, "Show the notes of every character you hid again.")
    showHidden:SetPoint("RIGHT", prevBtn, "LEFT", -8, 0)
    local pageInfo = W.Text(page, 11, W.DIM_A)
    pageInfo:SetPoint("RIGHT", showHidden, "LEFT", -10, 0)

    -- formatting -------------------------------------------------------------
    local MARK = "\127"
    -- Replace the selection by a marker: what vanished is the selection, the
    -- marker shows where it was. Returns text, start (1-based), selection.
    local function Selection(edit)
        local before = edit:GetText() or ""
        edit:Insert(MARK)
        local after = edit:GetText() or ""
        local p = after:find(MARK, 1, true)
        if not p then return before, nil end
        local len = #before - (#after - 1)
        return before, p, before:sub(p, p + len - 1)
    end
    local function LineBounds(text, p)
        local s = p
        while s > 1 and text:sub(s - 1, s - 1) ~= "\n" do s = s - 1 end
        local e = text:find("\n", p, true)
        return s, e and e - 1 or #text
    end
    local function StripColor(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

    local function Apply(fn)
        local edit = active
        if not (edit and edit:IsVisible()) then
            ns.Print("click into a note first, then select the text.")
            return
        end
        if not edit:HasFocus() then edit:SetFocus() end
        local text, p, sel = Selection(edit)
        if not p then edit:SetText(text); return end
        local s, e
        if sel == "" then
            s, e = LineBounds(text, p)          -- nothing selected: the whole line
            if p > e then e = p - 1 end
        else
            s, e = p, p + #sel - 1
        end
        local new = fn(text:sub(s, e))
        local out = text:sub(1, s - 1) .. new .. text:sub(e + 1)
        edit:SetText(out)
        edit:SetCursorPosition(s - 1 + #new)
        edit:HighlightText(s - 1, s - 1 + #new)
        if edit.Save then edit:Save() end
    end
    local function Color(hex)
        return function(t) return "|cff" .. hex .. StripColor(t) .. "|r" end
    end
    local DONE, OPEN, GREY = "[x] ", "[ ] ", "|cff808080"
    local function ToggleDone(t)
        -- line by line: open box -> done (grey), done -> open, nothing -> open box
        local out = {}
        for line in (t .. "\n"):gmatch("(.-)\n") do
            local plain = StripColor(line)
            if plain:sub(1, 4) == DONE then
                out[#out + 1] = OPEN .. plain:sub(5)
            elseif plain:sub(1, 4) == OPEN then
                out[#out + 1] = GREY .. DONE .. plain:sub(5) .. "|r"
            elseif line ~= "" then
                out[#out + 1] = OPEN .. line
            else
                out[#out + 1] = line
            end
        end
        return table.concat(out, "\n")
    end
    local function ToggleDash(t)
        local out = {}
        for line in (t .. "\n"):gmatch("(.-)\n") do
            if line:sub(1, 2) == "- " then out[#out + 1] = line:sub(3)
            elseif line ~= "" then out[#out + 1] = "- " .. line
            else out[#out + 1] = line end
        end
        return table.concat(out, "\n")
    end

    -- toolbar: one row next to Lists | Item Notes
    local bar = CreateFrame("Frame", nil, page)
    bar:SetPoint("TOPLEFT", 230, -8)
    bar:SetSize(10, 22)
    local bx = 0
    local function ToolBtn(label, w, fn, title, tip)
        local b = W.Button(bar, label, w, 22, function() Apply(fn) end, tip)
        b:SetPoint("LEFT", bar, "LEFT", bx, 0)
        b.text:SetText(label)
        bx = bx + w + 4
        return b
    end
    for _, c in ipairs(N.COLORS) do
        local hex = c[1]
        local b = CreateFrame("Button", nil, bar)
        b:SetSize(20, 22)
        b:SetPoint("LEFT", bar, "LEFT", bx, 0)
        W.Skin(b, 0.6, 0.15, 0.03, 0.025, 0.02)
        local f = b:CreateTexture(nil, "ARTWORK")
        f:SetPoint("TOPLEFT", 5, -6)
        f:SetPoint("BOTTOMRIGHT", -5, 6)
        f:SetColorTexture(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 1)
        b:SetScript("OnClick", function() Apply(Color(hex)) end)
        b:SetScript("OnEnter", function(self)
            local r, g, bl = W.Accent(); W.SetBorder(self, r, g, bl, 0.9)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(c[2], 1, 1, 1)
            GameTooltip:AddLine("Colours the selected text (nothing selected: the whole line).", 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self) W.SetBorder(self, 1, 1, 1, 0.15); GameTooltip:Hide() end)
        bx = bx + 24
    end
    bx = bx + 6
    ToolBtn("Clear", 52, StripColor, "Clear", "Removes the colours from the selected text (nothing selected: the whole line).")
    ToolBtn("[x]", 34, ToggleDone, "Done", "Puts a box in front of the selected lines; click again to tick it (greyed out), once more to untick.")
    ToolBtn("-", 26, ToggleDash, "Dash", "Puts a dash in front of the selected lines, or removes it.")
    bar:SetWidth(bx)

    -- columns ----------------------------------------------------------------
    local function MakeColumn(i)
        local col = CreateFrame("Frame", nil, lists)
        W.Skin(col, 0.25, 0.06, 0, 0, 0)
        col.head = W.Text(col, 13, 1)
        col.head:SetPoint("TOPLEFT", 10, -9)
        col.hide = CreateFrame("Button", nil, col)
        col.hide:SetSize(18, 18)
        col.hide:SetPoint("TOPRIGHT", -6, -6)
        col.hide.text = W.Text(col.hide, 13, 0.5)
        col.hide.text:SetPoint("CENTER")
        col.hide.text:SetText("x")
        col.hide:SetScript("OnClick", function() ns.db.notes.hidden[col.key] = true; lists:Refresh() end)
        W.Tip(col.hide, "Hide these notes", "They stay saved. Show hidden brings them back.")
        -- pop out: as a note window of its own (also: drag the name out of this window)
        col.pop = W.Button(col, "Pop out", 58, 18, function()
            local P = ns.NotePops
            if not (P and col.key) then return end
            if P.IsOpen(col.key) then P.Close(col.key) else
                local x = (ns.frame and ns.frame:GetRight() or 400) * UIParent:GetEffectiveScale() + 20
                local y = (ns.frame and ns.frame:GetTop() or 600) * UIParent:GetEffectiveScale()
                P.Open(col.key, x, y)
            end
            lists:Refresh()
        end, "This note as a small window of its own that stays open without this window. You can also drag the name out of this window. Click again to close it.")
        col.pop:SetPoint("RIGHT", col.hide, "LEFT", -6, 0)
        -- drag the head out of the window
        local grab = CreateFrame("Frame", nil, col)
        grab:SetPoint("TOPLEFT", 0, 0)
        grab:SetPoint("RIGHT", col.pop, "LEFT", -4, 0)
        grab:SetHeight(30)
        grab:EnableMouse(true)
        grab:RegisterForDrag("LeftButton")
        local ghost
        grab:SetScript("OnDragStart", function()
            if not col.key then return end
            if not ghost then
                ghost = CreateFrame("Frame", nil, UIParent)
                ghost:SetSize(160, 24)
                ghost:SetFrameStrata("TOOLTIP")
                W.Skin(ghost, 0.85, 0.3, 0, 0, 0)
                ghost.text = W.Text(ghost, 11, 1)
                ghost.text:SetPoint("CENTER")
            end
            ghost.text:SetText(N.KeyText(col.key))
            ghost:SetScript("OnUpdate", function(self)
                local x, y = GetCursorPosition()
                local sc = UIParent:GetEffectiveScale()
                self:ClearAllPoints()
                self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / sc + 8, y / sc - 8)
            end)
            ghost:Show()
        end)
        grab:SetScript("OnDragStop", function()
            if ghost then ghost:Hide(); ghost:SetScript("OnUpdate", nil) end
            if not (col.key and ns.NotePops) then return end
            if ns.frame and ns.frame:IsMouseOver() then return end   -- dropped inside: nothing
            local x, y = GetCursorPosition()
            ns.NotePops.Open(col.key, x, y)
            lists:Refresh()
        end)
        grab:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Drag out of the window", 1, 1, 1)
            GameTooltip:AddLine("Drop the name outside this window: the note becomes a small window of its own.", 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end)
        grab:SetScript("OnLeave", GameTooltip_Hide)
        local line = col:CreateTexture(nil, "BORDER")
        line:SetColorTexture(1, 1, 1, 0.08)
        line:SetPoint("TOPLEFT", 1, -30)
        line:SetPoint("TOPRIGHT", -1, -30)
        line:SetHeight(1)

        -- the whole rest of the column is the writing area
        col.pad = W.TextArea(col)
        col.pad:SetPoint("TOPLEFT", 4, -34)
        col.pad:SetPoint("BOTTOMRIGHT", -4, 4)
        if col.pad._bg then col.pad._bg:SetAlpha(0) end
        for _, t in ipairs(col.pad._edges or {}) do t:SetAlpha(0) end
        local edit = col.pad.edit
        edit:SetMaxLetters(0)
        edit:SetTextColor(1, 1, 1, 0.92)
        edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        edit:HookScript("OnEditFocusGained", function(self) active = self; col.hint:Hide() end)
        edit:HookScript("OnEditFocusLost", function(self) col.hint:SetShown((self:GetText() or "") == "") end)
        function edit:Save()
            if col.key then
                N.SetText(col.key, self:GetText())
                if ns.NotePops then ns.NotePops.Sync(col.key) end
            end
        end
        edit:SetScript("OnTextChanged", function(self, user)
            if user then self:Save() end
            col.hint:SetShown((self:GetText() or "") == "" and not self:HasFocus())
        end)
        col.hint = W.Text(col.pad, 11, 0.35)
        col.hint:SetPoint("TOPLEFT", 8, -8)
        col.hint:SetText("Click here and type ...")
        columns[i] = col
        return col
    end
    for i = 1, COLS do MakeColumn(i) end

    local function Layout(self, w)
        if not w or w < 50 then return end
        local cw = (w - (COLS - 1) * GAP) / COLS
        for i, col in ipairs(columns) do
            col:ClearAllPoints()
            col:SetPoint("TOPLEFT", self, "TOPLEFT", (i - 1) * (cw + GAP), 0)
            col:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", (i - 1) * (cw + GAP), 0)
            col:SetWidth(cw)
        end
    end
    lists:SetScript("OnSizeChanged", Layout)

    function lists:Refresh()
        if columns[1]:GetWidth() < 50 then Layout(self, self:GetWidth()) end
        local keys = N.Keys()
        local maxFirst = math.max(1, #keys - COLS + 1)
        firstCol = math.max(1, math.min(firstCol, maxFirst))
        local me = N.CharKey()
        for i, col in ipairs(columns) do
            local key = keys[firstCol + i - 1]
            local edit = col.pad.edit
            if col.key ~= key then
                if edit:HasFocus() then edit:ClearFocus() end
                col.key = key
                if key then col.pad:SetText(N.Text(key)) end
            end
            col:SetShown(key ~= nil)
            if key then
                col.head:SetText(N.KeyText(key) .. (key == me and " |cff808080(you)|r" or ""))
                col.hide:SetShown(key ~= "global" and key ~= me)
                col.hint:SetShown((edit:GetText() or "") == "" and not edit:HasFocus())
                local open = ns.NotePops and ns.NotePops.IsOpen(key)
                col.pop.text:SetText(open and "Close" or "Pop out")
            end
        end
        local hidden = 0
        for _ in pairs(ns.db.notes.hidden) do hidden = hidden + 1 end
        showHidden:SetShown(hidden > 0)
        showHidden.text:SetText(("Show hidden (%d)"):format(hidden))
        prevBtn:SetShown(#keys > COLS)
        nextBtn:SetShown(#keys > COLS)
        prevBtn:SetAlpha(firstCol > 1 and 1 or 0.35)
        nextBtn:SetAlpha(firstCol < maxFirst and 1 or 0.35)
        pageInfo:SetText(#keys > COLS and ("%d-%d of %d"):format(firstCol, math.min(#keys, firstCol + COLS - 1), #keys) or "")
    end
    ---------------------------------------------------------------------------
    -- Item Notes: every item note, with search
    ---------------------------------------------------------------------------
    local items = Area()
    views.items = items
    W.Skin(items, 0.25, 0.06, 0, 0, 0)
    local search = W.Input(items, 240, 22)
    search:SetPoint("TOPLEFT", 10, -10)
    local shint = W.Text(search, 11, 0.4)
    shint:SetPoint("LEFT", 6, 0)
    shint:SetText("Search item or note ...")
    local tipCheck = W.Check(items, "Show item notes in tooltips", function() return ns.db.itemNotesTooltip end,
        function(v) ns.db.itemNotesTooltip = v end, "The note shows in the item's tooltip, in its colour.")
    tipCheck:SetPoint("TOPRIGHT", -10, -11)
    tipCheck:SetWidth(240)
    local keyInfo = W.Text(items, 11, W.DIM_A)
    keyInfo:SetPoint("LEFT", search, "RIGHT", 14, 0)
    keyInfo:SetPoint("RIGHT", tipCheck, "LEFT", -14, 0)

    local empty = W.Text(items, 13, W.DIM_A)
    empty:SetPoint("CENTER")
    empty:SetJustifyH("CENTER")
    empty:SetWordWrap(true)

    local rows, offset, shown = {}, 0, {}
    for j = 1, 24 do
        local r = CreateFrame("Button", nil, items)
        r:SetHeight(ROW_H)
        r:SetPoint("TOPLEFT", 10, -42 - (j - 1) * ROW_H)
        r:SetPoint("RIGHT", -10, 0)
        r.hl = r:CreateTexture(nil, "BACKGROUND")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.05)
        r.hl:Hide()
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT", 2, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.name = W.Text(r, 11, 1)
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetWidth(240)
        r.note = W.Text(r, 11, 1)
        r.note:SetPoint("LEFT", r.name, "RIGHT", 10, 0)
        r.note:SetPoint("RIGHT", -20, 0)
        r.del = CreateFrame("Button", nil, r)
        r.del:SetSize(16, 16)
        r.del:SetPoint("RIGHT")
        r.del.text = W.Text(r.del, 12, 0.5)
        r.del.text:SetPoint("CENTER")
        r.del.text:SetText("x")
        r.del:Hide()
        r.del:SetScript("OnClick", function() N.SetItemNote(r.id, ""); items:Refresh() end)
        local function Over() r.hl:Show(); r.del:Show() end
        local function Out() if not r:IsMouseOver() then r.hl:Hide(); r.del:Hide() end end
        r:SetScript("OnEnter", function(self)
            Over()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.id)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click: edit the note. x: delete.", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() Out(); GameTooltip:Hide() end)
        r.del:SetScript("OnEnter", Over)
        r.del:SetScript("OnLeave", Out)
        r:SetScript("OnClick", function(self) N.Edit(self.id) end)
        rows[j] = r
    end
    items:EnableMouseWheel(true)
    items:SetScript("OnMouseWheel", function(_, d)
        offset = math.max(0, math.min(offset - d, math.max(0, #shown - #rows)))
        items:Refresh(true)
    end)

    function items:Refresh(keepList)
        if not keepList then
            wipe(shown)
            -- smart search (W.SearchMatch): item name and note text, any word order, word starts
            local words = W.SearchWords(search:GetText() or "")
            for id, n in pairs(ns.db.itemNotes) do
                local name = C_Item.GetItemInfo(id) or n.name or ("item " .. id)
                if #words == 0 or W.SearchMatch(words, W.SearchPrep(name .. " " .. (n.text or ""))) then
                    shown[#shown + 1] = { id = id, n = n, name = name }
                end
            end
            table.sort(shown, function(a, b) return a.name < b.name end)
        end
        offset = math.max(0, math.min(offset, math.max(0, #shown - #rows)))
        for j, r in ipairs(rows) do
            local e = shown[j + offset]
            if e then
                local _, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(e.id)
                quality, icon = quality or e.n.quality, icon or e.n.icon or 134400
                local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
                r.id = e.id
                r.icon:SetTexture(icon)
                r.name:SetText(qc and (qc.hex .. e.name .. "|r") or e.name)
                r.note:SetText(("|cff%s%s|r"):format(e.n.color or N.DEFAULT_COLOR, (e.n.text:gsub("\n", "  /  "))))
                r:Show()
            else
                r:Hide()
            end
        end
        local key = N.KeyText_Binding()
        keyInfo:SetText(key and ("Hotkey: |cffffffff%s|r over an item (Key Bindings > AddOns)"):format(key)
            or "|cffff9933No hotkey yet:|r set one under Key Bindings > AddOns > Destroza QoL")
        local total = 0
        for _ in pairs(ns.db.itemNotes) do total = total + 1 end
        if total == 0 then
            empty:SetText("No item notes yet.\n|cffbbbbbbHover an item and press " .. (key or "your item note key") .. ".|r")
        else
            empty:SetText("No item note matches your search.")
        end
        empty:SetShown(#shown == 0)
        tipCheck:Update()
    end
    search:SetScript("OnTextChanged", function(self)
        shint:SetShown((self:GetText() or "") == "" and not self:HasFocus())
        offset = 0
        items:Refresh()
    end)
    search:HookScript("OnEditFocusGained", function() shint:Hide() end)
    search:HookScript("OnEditFocusLost", function(self) shint:SetShown((self:GetText() or "") == "") end)

    -- lists-only buttons in the top bar
    local function TopButtons()
        local on = ns.db.notes.view == "lists"
        pageInfo:SetShown(on)
        bar:SetShown(on)
        if not on then prevBtn:Hide(); nextBtn:Hide(); showHidden:Hide() end
    end
    hooksecurefunc(lists, "Refresh", TopButtons)
    local oldShow = ShowView
    ShowView = function() oldShow(); TopButtons() end

    N.OnChanged = function() if page:IsVisible() then ShowView() end end
    -- a note window changed a note: show it here too (unless you type in it)
    N.SyncPad = function(key)
        for _, col in ipairs(columns) do
            if col.key == key and not col.pad.edit:HasFocus() then col.pad:SetText(N.Text(key)) end
        end
    end
    function page:Refresh() ShowView() end
end
ns.pageBuilders.notes = BuildNotes
