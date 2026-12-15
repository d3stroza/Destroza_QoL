-- Destroza QoL - Bags & Loot page: Fast Loot (left), Junk (right)
local _, ns = ...
local W = ns.W

local GREEN, RED = "|cff40ff40", "|cffff5050"
local function YesNo(ok, yes, no) return ok and (GREEN .. yes .. "|r") or (RED .. no .. "|r") end

-- Builds into `page` (a section of the scrolling Bags & Loot page). The two
-- panels are Flows; page:Relayout() places the rows and returns the height.
function ns.pageBuilders.bags(page)
    local widgets = {}
    local panels = {}

    local function Panel(left)
        local p = CreateFrame("Frame", nil, page)
        if left then p:SetPoint("TOPLEFT", 8, 0) else p:SetPoint("TOPRIGHT", -8, 0) end
        p:SetWidth(458)
        W.Skin(p, 0.25, 0.06, 0, 0, 0)
        local F = W.Flow(p, { pad = 14, top = -10 })
        panels[#panels + 1] = { p = p, F = F }
        local L = { F = F }
        function L.Head(text) F:Head(text, 6) end
        function L.Text(text, alpha, h, indent, o)
            local t = W.Text(p, 11, alpha or W.DIM_A)
            t:SetWordWrap(true)
            t:SetJustifyV("TOP")
            t:SetText(text)
            F:Add(t, h or 30, indent, o)
            return t
        end
        function L.Check(label, get, set, tip, indent)
            local c = W.Check(p, label, get, function(v) set(v); page:Refresh() end, tip)
            F:Add(c, 22, indent, { sub = (indent or 0) > 0 })
            widgets[#widgets + 1] = c
            return c
        end
        function L.Slider(label, minV, maxV, step, get, set, fmt, tip, indent)
            local s = W.Slider(p, label, minV, maxV, step, get, set, fmt, tip)
            F:Space(2)
            F:Add(s, 40, indent or 16, { sub = true })
            widgets[#widgets + 1] = s
            return s
        end
        function L.Button(label, w, onClick, tip, indent, o)
            local b = W.Button(p, label, w, 22, onClick, tip)
            o = o or {}
            o.stretch = false
            F:Add(b, 28, indent or 16, o)
            return b
        end
        -- one row with up to two dropdowns: { label, width, items, get, set }
        function L.DropRow(a, b2)
            local h = CreateFrame("Frame", nil, p)
            h:SetHeight(22)
            local x, out = 0, {}
            for _, d in ipairs({ a, b2 }) do
                if d then
                    if d[1] ~= "" then
                        local t = W.Text(h, 11, 0.9)
                        t:SetPoint("TOPLEFT", x, -4)
                        t:SetText(d[1])
                        x = x + t:GetStringWidth() + 8
                    end
                    local dd = W.Dropdown(h, d[2], d[3], d[4], function(v) d[5](v); page:Refresh() end)
                    dd:SetPoint("TOPLEFT", x, 0)
                    x = x + d[2] + 12
                    widgets[#widgets + 1] = dd
                    out[#out + 1] = dd
                end
            end
            F:Add(h, 28, 16)
            return out[1], out[2]
        end
        function L.Space(h) F:Space(h) end
        return L, p
    end

    function page:Relayout()
        local h = 0
        for _, x in ipairs(panels) do h = math.max(h, x.F:Relayout()) end
        if page.minHeight then h = math.max(h, page.minHeight()) end
        for _, x in ipairs(panels) do x.p:SetHeight(h) end
        page:SetHeight(h)
        return h
    end

    -------------------------------------------------------------------------
    -- Left: Fast Loot
    -------------------------------------------------------------------------
    local A = Panel(true)
    local lt = function(k) return function() return ns.db.loot[k] end,
        function(v) ns.db.loot[k] = v; ns.FastLoot.Update() end end
    A.Head("Fast Loot")
    A.Text("With Auto Loot on, everything is picked up at once and the loot window stays hidden. "
        .. "It only appears when something is left: full bags, a locked item or a group roll.", W.DIM_A, 44)
    local lootOn = function() return ns.db.loot.enabled end
    local LOOTOFF = "Inactive: Loot instantly is off."
    local g, s = lt("enabled")
    A.Check("Loot instantly", g, s)
    A.Slider("Pause between items", 0, 200, 1, function() return ns.db.loot.interval end,
        function(v) ns.db.loot.interval = v end,
        function(v) return v == 0 and "none - all at once" or (v .. " ms") end,
        "0 = everything in the same moment (fastest). If items are sometimes left in the loot window, "
        .. "set it a bit higher. SpeedyAutoLoot uses 33 ms."):SetActiveWhen(lootOn, LOOTOFF)
    g, s = lt("alwaysAutoLoot")
    A.Check("Turn on Auto Loot on every character", g, s,
        "Switches on the game's Auto Loot setting at login, so new characters loot automatically too.", 16)
        :SetActiveWhen(lootOn, LOOTOFF)
    g, s = lt("fishingSound"); A.Check("Reel-in sound when fishing", g, s, nil, 16):SetActiveWhen(lootOn, LOOTOFF)
    g, s = lt("fullSound"); A.Check("Sound when the bags are full", g, s, nil, 16):SetActiveWhen(lootOn, LOOTOFF)
    A.Space(4)
    local lootWarn = A.Text("", 1, 30)

    local bw = function(k) return function() return ns.db.bagworth[k] end,
        function(v) ns.db.bagworth[k] = v; ns.BagWorth.Update() end end
    A.Head("Bag Worth")
    A.Text("A card on top of your bags: what they would fetch and the most valuable items. "
        .. "Turn off Naowh's own Bag Worth, or you see two.", W.DIM_A, 44)
    local bwOn = function() return ns.db.bagworth.enabled end
    local BWOFF = "Inactive: Bag Worth is off."
    g, s = bw("enabled")
    A.Check("Show Bag Worth on my bags", g, s)
    g, s = bw("slotNumbers")
    A.Check("Rank numbers on the items in the bags", g, s,
        "A small square with the item's rank (1, 2, 3 ...) on its bag slot. Baganator: the corner is picked in its settings > Icons (\"Destroza Bag Worth rank\").", 16)
        :SetActiveWhen(bwOn, BWOFF)
    g, s = bw("offInRaid")
    A.Check("Off in raids", g, s, "Inside a raid instance there is no card and no numbers, and nothing is worked out.", 16)
        :SetActiveWhen(bwOn, BWOFF)
    A.Slider("Items listed", 0, 10, 1, function() return ns.db.bagworth.top end,
        function(v) ns.db.bagworth.top = v; ns.BagWorth.Refresh() end,
        function(v) return tostring(v) end, "How many of the most valuable items the card lists (and numbers). 0: only the total.")
        :SetActiveWhen(bwOn, BWOFF)

    -- Baganator look: font of the slot texts, quality border thickness
    local BL = ns.BaganatorLook
    local function Names(list) local t = {} for i, e in ipairs(list) do t[i] = e[1] end return t end
    local function Apply() if BL then BL.Apply() end end
    A.Head("Baganator look")
    local fontDD, outDD = A.DropRow(
        { "Font", 150, function() return BL and Names(BL.FONTS) or {} end,
            function() return ns.db.baga.font end, function(v) ns.db.baga.font = v; Apply() end },
        { "", 130, function() return BL and Names(BL.OUTLINES) or {} end,
            function() return ns.db.baga.outline end, function(v) ns.db.baga.outline = v; Apply() end })
    A.Slider("Quality border", 0, 4, 1, function() return ns.db.baga.border end,
        function(v) ns.db.baga.border = v; Apply() end,
        function(v) return v == 0 and "skin default" or (v .. " px") end,
        "Thickness of the coloured item quality border on Baganator's slots, in screen pixels. 0: as the skin draws it.")
    local bagaNote = A.Text("", 0.8, 18, 16)

    -------------------------------------------------------------------------
    -- Right: Junk
    -------------------------------------------------------------------------
    local B = Panel(false)
    local jk = function(k) return function() return ns.db.junk[k] end,
        function(v) ns.db.junk[k] = v; ns.Junk.Update() end end
    B.Head("Junk")
    B.Text("You mark junk with Naowh's Junk Marker (Alt-click in the bags). This puts those items into "
        .. "the Junk category of EllesmereUI Bags or Baganator, so they sit together and get sold with it.",
        W.DIM_A, 56)
    -- Marking: either modifier clicks or two hotkeys over the hovered item
    local MODES = { "Alt- / Ctrl-click", "Hotkeys over the item" }
    local keysOn = function() return ns.db.junk.markMode == "keys" end
    local clickOn = function() return not keysOn() end
    B.DropRow({ "Mark items with", 190, function() return MODES end,
        function() return keysOn() and MODES[2] or MODES[1] end,
        function(v) ns.db.junk.markMode = (v == MODES[2]) and "keys" or "click"; ns.Junk.Update() end })
    local sg, ss = jk("splitKeys")
    B.Check("Alt-click = Junk, Ctrl-click = Bank", function() return sg() ~= false end, ss,
        "Alt-click marks Junk (or Trash, when Naowh won't call it junk), Ctrl-click marks Bank. "
        .. "Clicking again with the same key removes the mark. Off: Naowh's own cycle with its marking key "
        .. "(unmarked > Junk > Bank > unmarked). Note: Ctrl-click on gear also opens the dressing room.", 16)
        :SetActiveWhen(clickOn, "Inactive: marking is set to hotkeys.")

    -- key capture: left-click, then press a key (modifiers allowed); Esc
    -- cancels, right-click clears
    local MODS = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, LMETA = 1, RMETA = 1 }
    local keyButtons = {}
    local function KeyText(k) return k and (GetBindingText and GetBindingText(k) or k) or "|cff999999not set|r" end
    local function KeyButton(label, field)
        local b
        b = B.Button("", 230, function(self, mouse)
            if mouse == "RightButton" then
                ns.db.junk[field] = nil
                self.capturing = false; self:EnableKeyboard(false)
                ns.Junk.ApplyKeys(); page:Refresh()
                return
            end
            self.capturing = true
            self.text:SetText("Press a key ... (Esc: cancel)")
            self:EnableKeyboard(true)
        end, "Left-click, then press the key (Shift / Ctrl / Alt combinations work). Right-click: remove the key.",
            16, { when = keysOn })
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnKeyDown", function(self, key)
            if not self.capturing then self:SetPropagateKeyboardInput(true); return end
            self:SetPropagateKeyboardInput(false)
            if MODS[key] then return end
            if key ~= "ESCAPE" then
                local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
                    .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
                -- one key for one job
                local other = field == "keyTrash" and "keyBank" or "keyTrash"
                if ns.db.junk[other] == combo then ns.db.junk[other] = nil end
                ns.db.junk[field] = combo
                ns.Junk.ApplyKeys()
            end
            self.capturing = false
            self:EnableKeyboard(false)
            page:Refresh()
        end)
        b:EnableKeyboard(false)
        b.Update = function(self)
            if not self.capturing then self.text:SetText(label .. ":  " .. KeyText(ns.db.junk[field])) end
        end
        keyButtons[#keyButtons + 1] = b
        return b
    end
    KeyButton("Junk / Trash key", "keyTrash")
    KeyButton("Bank key", "keyBank")
    B.Text("Point at an item in your bags or bank and press the key; again removes the mark. "
        .. "With the mouse elsewhere the key does nothing. Alt-/Ctrl-click and middle-click don't mark then.",
        W.DIM_A, 44, 16, { when = keysOn })
    g, s = jk("enabled")
    B.Check("Naowh junk into the Junk category", g, s,
        "EllesmereUI Bags: its Junk category. Baganator: the junk plugin \"Destroza QoL\" (Baganator settings > Junk; it is picked by itself when no other plugin is set).")
    g, s = jk("includeRules")
    B.Check("Also Naowh's \"Junk by rule\"", g, s,
        "Items Naowh calls junk through its rules (Can't wear, Outlevelled), not only items you marked yourself.", 16)
        :SetActiveWhen(function() return ns.db.junk.enabled end, "Inactive: Naowh junk into the Junk category is off.")
    B.Space(6)
    g, s = jk("trash")
    B.Check("Trash marks (items Naowh won't call junk)", g, s,
        "For items Naowh won't call junk (no sell price, quest items, keys ...). Trash also goes into the Junk "
        .. "category, only for this character. Nothing is sold or deleted. Marked with middle-click or Alt-click "
        .. "- or with the Junk / Trash hotkey when marking is set to hotkeys. Again to unmark.")
    local trashOn = function() return ns.db.junk.trash end
    local trashLine = B.Text("", 0.8, 24, 16, { when = trashOn })
    local clear = B.Button("Clear Trash", 120, function()
        W.Dialog({ title = "Clear Trash", text = "Remove every Trash mark on this character?", ok = "Clear",
            onOk = function() ns.Junk.ClearTrash() end })
    end, nil, 16, { when = function() return trashOn() and ns.Junk.TrashCount() > 0 end })

    B.Head("Sorting")
    g, s = jk("autoSort")
    B.Check("Sort the bags automatically when they open", g, s,
        "EllesmereUI Bags only (Baganator has its own auto sort in its settings). Presses EllesmereUI's Sort button for you (never in combat). OneBag / MultiBag: it only sorts once you "
        .. "have ticked \"Don't show me again\" in EllesmereUI's sort question.")
    g, s = jk("muteSortSound")
    B.Check("No sound when sorting", g, s,
        "Mutes only the clean-up sound when sorting - automatic, clicked by you, bags and bank. Every other sound stays.")

    B.Head("Status")
    local status = B.Text("", 0.9, 98)
    status:SetSpacing(3)

    function page:Refresh()
        for _, w in ipairs(widgets) do if w.Update then w:Update() end end
        for _, b in ipairs(keyButtons) do b:Update() end
        lootWarn:SetText(ns.FastLoot.OtherLooterLoaded()
            and (RED .. "SpeedyAutoLoot is still on - Fast Loot waits until you turn it off in the AddOns list.|r") or "")
        bagaNote:SetText(BL and BL.Available() and "Font: texts on the slots (count, item level, BoE). Size: Baganator settings > Icons."
            or "|cffff5050Baganator not found - these settings do nothing.|r")
        local n = ns.Junk.TrashCount()
        trashLine:SetText(n == 0 and "No Trash marks on this character."
            or ("%d item%s marked as Trash on this character."):format(n, n == 1 and "" or "s"))
        local J = ns.Junk
        status:SetText(table.concat({
            "EllesmereUI Bags: " .. YesNo(J.EUIAvailable(), "found", "not found"),
            "EllesmereUI Junk Marker (coin icon): " .. YesNo(J.EUIJunkMarkerOn(), "on", "off - no Junk category"),
            "Baganator: " .. YesNo(J.BaganatorAvailable(), "found (junk plugin \"Destroza QoL\")", "not found"),
            "Naowh Forever: " .. YesNo(J.NaowhAvailable(), "found", "not found"),
            "Naowh Junk Marker: " .. YesNo(J.NaowhMarkerOn(), "on", "off"),
        }, "\n"))
        page:Relayout()
    end
end
