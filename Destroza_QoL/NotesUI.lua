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
    for _, t in ipairs({ { "lists", "Lists" }, { "items", "Item Notes" } }) do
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
    -- Lists: Account + characters, four columns side by side
    ---------------------------------------------------------------------------
    local lists = Area()
    views.lists = lists
    local firstCol = 1
    local columns = {}

    local prevBtn = W.Button(page, "<", 24, 22, function() firstCol = math.max(1, firstCol - 1); lists:Refresh() end,
        "Earlier characters.")
    local nextBtn = W.Button(page, ">", 24, 22, function() firstCol = firstCol + 1; lists:Refresh() end,
        "More characters.")
    nextBtn:SetPoint("TOPRIGHT", -8, -8)
    prevBtn:SetPoint("RIGHT", nextBtn, "LEFT", -4, 0)
    local showHidden = W.Button(page, "Show hidden", 110, 22, function()
        wipe(ns.db.notes.hidden); lists:Refresh()
    end, "Show the lists of every character you hid again.")
    showHidden:SetPoint("RIGHT", prevBtn, "LEFT", -8, 0)
    local pageInfo = W.Text(page, 11, W.DIM_A)
    pageInfo:SetPoint("RIGHT", showHidden, "LEFT", -10, 0)

    local function MakeColumn(i)
        local col = CreateFrame("Frame", nil, lists)
        col:SetPoint("TOPLEFT", lists, "TOPLEFT", 0, 0)
        col:SetPoint("BOTTOMLEFT", lists, "BOTTOMLEFT", 0, 0)
        W.Skin(col, 0.25, 0.06, 0, 0, 0)
        col.offset = 0

        col.head = W.Text(col, 13, 1)
        col.head:SetPoint("TOPLEFT", 10, -9)
        col.count = W.Text(col, 11, W.DIM_A)
        col.count:SetPoint("LEFT", col.head, "RIGHT", 8, 0)
        col.hide = CreateFrame("Button", nil, col)
        col.hide:SetSize(18, 18)
        col.hide:SetPoint("TOPRIGHT", -6, -6)
        col.hide.text = W.Text(col.hide, 13, 0.5)
        col.hide.text:SetPoint("CENTER")
        col.hide.text:SetText("x")
        col.hide:SetScript("OnClick", function() ns.db.notes.hidden[col.key] = true; lists:Refresh() end)
        W.Tip(col.hide, "Hide this list", "Its notes stay saved. Show hidden brings it back.")
        col.clear = CreateFrame("Button", nil, col)
        col.clear:SetSize(70, 18)
        col.clear:SetPoint("RIGHT", col.hide, "LEFT", -4, 0)
        col.clear.text = W.Text(col.clear, 10, 0.5)
        col.clear.text:SetPoint("RIGHT")
        col.clear.text:SetText("Clear done")
        col.clear:SetScript("OnClick", function()
            local list = N.List(col.key)
            for k = #list, 1, -1 do if list[k].done then table.remove(list, k) end end
            lists:Refresh()
        end)
        W.Tip(col.clear, "Clear done", "Remove every ticked note of this list.")
        local line = col:CreateTexture(nil, "BORDER")
        line:SetColorTexture(1, 1, 1, 0.08)
        line:SetPoint("TOPLEFT", 1, -30)
        line:SetPoint("TOPRIGHT", -1, -30)
        line:SetHeight(1)

        -- add / edit box at the bottom
        col.input = W.Input(col, 10, 22)
        col.input:SetPoint("BOTTOMLEFT", 6, 6)
        col.input:SetPoint("BOTTOMRIGHT", -6, 6)
        col.input:SetMaxLetters(200)
        col.hint = W.Text(col.input, 11, 0.4)
        col.hint:SetPoint("LEFT", 6, 0)
        local function PaintHint()
            col.hint:SetText(col.editIndex and "Edit note (Enter)" or "Add a note (Enter)")
            col.hint:SetShown((col.input:GetText() or "") == "" and not col.input:HasFocus())
        end
        col.input:HookScript("OnEditFocusGained", PaintHint)
        col.input:HookScript("OnEditFocusLost", PaintHint)
        col.input:SetScript("OnTextChanged", PaintHint)
        col.input:SetScript("OnEscapePressed", function(self)
            col.editIndex = nil; self:SetText(""); self:ClearFocus(); PaintHint()
        end)
        col.input:SetScript("OnEnterPressed", function(self)
            local text = strtrim(self:GetText() or "")
            local list = N.List(col.key)
            if col.editIndex and list[col.editIndex] then
                if text == "" then table.remove(list, col.editIndex) else list[col.editIndex].text = text end
            elseif text ~= "" then
                list[#list + 1] = { text = text }
            end
            col.editIndex = nil
            self:SetText("")
            lists:Refresh()
            if text ~= "" then self:SetFocus() else self:ClearFocus() end
            PaintHint()
        end)
        col.PaintHint = PaintHint

        col.rows = {}
        col:EnableMouseWheel(true)
        col:SetScript("OnMouseWheel", function(self, d)
            self.offset = math.max(0, math.min(self.offset - d, math.max(0, #N.List(self.key) - #self.rows)))
            lists:Refresh()
        end)
        columns[i] = col
        return col
    end

    local function MakeRow(col, j)
        local r = CreateFrame("Button", nil, col)
        r:SetHeight(ROW_H)
        r:SetPoint("TOPLEFT", 6, -34 - (j - 1) * ROW_H)
        r:SetPoint("RIGHT", -6, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r.hl = r:CreateTexture(nil, "BACKGROUND")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.05)
        r.hl:Hide()
        r.box = CreateFrame("Frame", nil, r)
        r.box:SetSize(14, 14)
        r.box:SetPoint("LEFT", 2, 0)
        W.Skin(r.box, 0.35, 0.3, 0, 0, 0)
        r.fill = r.box:CreateTexture(nil, "ARTWORK")
        r.fill:SetPoint("TOPLEFT", 3, -3)
        r.fill:SetPoint("BOTTOMRIGHT", -3, 3)
        r.text = W.Text(r, 11, 0.9)
        r.text:SetPoint("LEFT", r.box, "RIGHT", 7, 0)
        r.text:SetPoint("RIGHT", -18, 0)
        r.del = CreateFrame("Button", nil, r)
        r.del:SetSize(16, 16)
        r.del:SetPoint("RIGHT", 0, 0)
        r.del.text = W.Text(r.del, 12, 0.5)
        r.del.text:SetPoint("CENTER")
        r.del.text:SetText("x")
        r.del:Hide()
        r.del:SetScript("OnClick", function()
            table.remove(N.List(col.key), r.index)
            lists:Refresh()
        end)
        local function Over() r.hl:Show(); r.del:Show() end
        local function Out() if not r:IsMouseOver() then r.hl:Hide(); r.del:Hide() end end
        r:SetScript("OnEnter", function(self)
            Over()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.item and self.item.text or "", 1, 1, 1, true)
            GameTooltip:AddLine("Click: done / not done. Right-click: edit. x: delete.", 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() Out(); GameTooltip:Hide() end)
        r.del:SetScript("OnEnter", Over)
        r.del:SetScript("OnLeave", Out)
        r:SetScript("OnClick", function(self, button)
            local it = self.item
            if not it then return end
            if button == "RightButton" then
                col.editIndex = self.index
                col.input:SetText(it.text)
                col.input:SetFocus()
                col.input:HighlightText()
                col.PaintHint()
            else
                it.done = not it.done or nil
                lists:Refresh()
            end
        end)
        col.rows[j] = r
        return r
    end

    for i = 1, COLS do
        local col = MakeColumn(i)
        for j = 1, 23 do MakeRow(col, j) end
    end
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
        local r, g, b = W.Accent()
        for i, col in ipairs(columns) do
            local key = keys[firstCol + i - 1]
            if col.key ~= key then col.offset, col.editIndex = 0, nil; col.input:SetText("") end
            col.key = key
            col:SetShown(key ~= nil)
            if key then
                local list = N.List(key)
                local done = 0
                for _, it in ipairs(list) do if it.done then done = done + 1 end end
                col.head:SetText(N.KeyText(key) .. (key == me and " |cff808080(you)|r" or ""))
                col.count:SetText(#list > 0 and ("%d/%d"):format(done, #list) or "")
                col.hide:SetShown(key ~= "global" and key ~= me)
                col.clear:SetShown(done > 0)
                col.offset = math.max(0, math.min(col.offset, math.max(0, #list - #col.rows)))
                for j, row in ipairs(col.rows) do
                    local idx = j + col.offset
                    local it = list[idx]
                    row.item, row.index = it, idx
                    if it then
                        row.text:SetText(it.text)
                        row.text:SetTextColor(1, 1, 1, it.done and 0.35 or 0.9)
                        row.fill:SetColorTexture(r, g, b, 1)
                        row.fill:SetShown(it.done and true or false)
                        W.SetBorder(row.box, it.done and r or 1, it.done and g or 1, it.done and b or 1, it.done and 0.8 or 0.3)
                        row:Show()
                    else
                        row:Hide()
                    end
                end
                col.PaintHint()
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
        pageInfo:SetText(#keys > COLS and ("%d-%d of %d lists"):format(firstCol, math.min(#keys, firstCol + COLS - 1), #keys) or "")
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
            local q = (search:GetText() or ""):lower()
            for id, n in pairs(ns.db.itemNotes) do
                local name = C_Item.GetItemInfo(id) or n.name or ("item " .. id)
                if q == "" or name:lower():find(q, 1, true) or n.text:lower():find(q, 1, true) then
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
        if not on then prevBtn:Hide(); nextBtn:Hide(); showHidden:Hide() end
    end
    hooksecurefunc(lists, "Refresh", TopButtons)
    local oldShow = ShowView
    ShowView = function() oldShow(); TopButtons() end

    N.OnChanged = function() if page:IsVisible() then ShowView() end end
    function page:Refresh() ShowView() end
end
ns.pageBuilders.notes = BuildNotes
