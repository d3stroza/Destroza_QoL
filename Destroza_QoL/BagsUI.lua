-- Destroza QoL - Bags & Loot page: Fast Loot (left), Junk (right)
local _, ns = ...
local W = ns.W

local GREEN, RED = "|cff40ff40", "|cffff5050"
local function YesNo(ok, yes, no) return ok and (GREEN .. yes .. "|r") or (RED .. no .. "|r") end

function ns.pageBuilders.bags(page)
    local widgets = {}

    local function Panel(left)
        local p = CreateFrame("Frame", nil, page)
        if left then
            p:SetPoint("TOPLEFT", 8, -8)
            p:SetPoint("BOTTOMLEFT", 8, 8)
        else
            p:SetPoint("TOPRIGHT", -8, -8)
            p:SetPoint("BOTTOMRIGHT", -8, 8)
        end
        p:SetWidth(458)
        W.Skin(p, 0.25, 0.06, 0, 0, 0)
        local y = -10
        local L = {}
        function L.Head(text)
            y = y - 6
            local s = W.Section(p, text)
            s:SetPoint("TOPLEFT", 14, y)
            y = y - 20
        end
        function L.Text(text, alpha, h)
            local t = W.Text(p, 11, alpha or W.DIM_A)
            t:SetPoint("TOPLEFT", 14, y)
            t:SetPoint("RIGHT", -14, 0)
            t:SetWordWrap(true)
            t:SetJustifyV("TOP")
            t:SetText(text)
            y = y - (h or 30)
            return t
        end
        function L.Check(label, get, set, tip, indent)
            local c = W.Check(p, label, get, function(v) set(v); page:Refresh() end, tip)
            c:SetPoint("TOPLEFT", 14 + (indent or 0), y)
            c:SetPoint("RIGHT", -14, 0)
            y = y - 22
            widgets[#widgets + 1] = c
            return c
        end
        function L.Slider(label, minV, maxV, step, get, set, fmt, tip)
            y = y - 2
            local s = W.Slider(p, label, minV, maxV, step, get, set, fmt, tip)
            s:SetPoint("TOPLEFT", 30, y)
            s:SetPoint("RIGHT", -14, 0)
            y = y - 40
            widgets[#widgets + 1] = s
            return s
        end
        function L.Button(label, w, onClick, tip)
            local b = W.Button(p, label, w, 22, onClick, tip)
            b:SetPoint("TOPLEFT", 30, y)
            y = y - 28
            return b
        end
        function L.Space(h) y = y - h end
        return L, p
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
    local g, s = lt("enabled")
    A.Check("Loot instantly", g, s)
    A.Slider("Pause between items", 0, 200, 1, function() return ns.db.loot.interval end,
        function(v) ns.db.loot.interval = v end,
        function(v) return v == 0 and "none - all at once" or (v .. " ms") end,
        "0 = everything in the same moment (fastest). If items are sometimes left in the loot window, "
        .. "set it a bit higher. SpeedyAutoLoot uses 33 ms.")
    g, s = lt("alwaysAutoLoot")
    A.Check("Turn on Auto Loot on every character", g, s,
        "Switches on the game's Auto Loot setting at login, so new characters loot automatically too.", 16)
    g, s = lt("fishingSound"); A.Check("Reel-in sound when fishing", g, s, nil, 16)
    g, s = lt("fullSound"); A.Check("Sound when the bags are full", g, s, nil, 16)
    A.Space(4)
    local lootWarn = A.Text("", 1, 30)

    local bw = function(k) return function() return ns.db.bagworth[k] end,
        function(v) ns.db.bagworth[k] = v; ns.BagWorth.Update() end end
    A.Head("Bag Worth")
    A.Text("A card on top of your bags: what they would fetch and the most valuable items. "
        .. "Turn off Naowh's own Bag Worth, or you see two.", W.DIM_A, 44)
    g, s = bw("enabled")
    A.Check("Show Bag Worth on my bags", g, s)
    g, s = bw("slotNumbers")
    A.Check("Rank numbers on the items in the bags", g, s,
        "A small square with the item's rank (1, 2, 3 ...) on its bag slot. Baganator: the corner is picked in its settings > Icons (\"Destroza Bag Worth rank\").", 16)
    g, s = bw("offInRaid")
    A.Check("Off in raids", g, s, "Inside a raid instance there is no card and no numbers, and nothing is worked out.", 16)
    A.Slider("Items listed", 0, 10, 1, function() return ns.db.bagworth.top end,
        function(v) ns.db.bagworth.top = v; ns.BagWorth.Refresh() end,
        function(v) return tostring(v) end, "How many of the most valuable items the card lists (and numbers). 0: only the total.")

    -------------------------------------------------------------------------
    -- Right: Junk
    -------------------------------------------------------------------------
    local B = Panel(false)
    local jk = function(k) return function() return ns.db.junk[k] end,
        function(v) ns.db.junk[k] = v; ns.Junk.Update() end end
    B.Head("Junk")
    B.Text("You mark junk with Naowh's Junk Marker (Alt-click in the bags). This puts those items into "
        .. "the Junk category of EllesmereUI Bags or Baganator, so they sit together and get sold with it. "
        .. "Your marks stay per character.",
        W.DIM_A, 70)
    g, s = jk("enabled")
    B.Check("Naowh junk into the Junk category", g, s,
        "EllesmereUI Bags: its Junk category. Baganator: the junk plugin \"Destroza QoL\" (Baganator settings > Junk; it is picked by itself when no other plugin is set).")
    g, s = jk("includeRules")
    B.Check("Also Naowh's \"Junk by rule\"", g, s,
        "Items Naowh calls junk through its rules (Can't wear, Outlevelled), not only items you marked yourself.", 16)
    B.Space(6)
    g, s = jk("trash")
    B.Check("Trash: middle-click an item in the bags", g, s,
        "For items Naowh won't call junk (no sell price, quest items, keys ...). Trash also goes into the Junk "
        .. "category, only for this character. Nothing is sold or deleted. Middle-click again to unmark.")
    local trashLine = B.Text("", 0.8, 24)
    local clear = B.Button("Clear Trash", 120, function()
        W.Dialog({ title = "Clear Trash", text = "Remove every Trash mark on this character?", ok = "Clear",
            onOk = function() ns.Junk.ClearTrash() end })
    end)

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
        lootWarn:SetText(ns.FastLoot.OtherLooterLoaded()
            and (RED .. "SpeedyAutoLoot is still on - Fast Loot waits until you turn it off in the AddOns list.|r") or "")
        local n = ns.Junk.TrashCount()
        trashLine:SetText(n == 0 and "No Trash marks on this character."
            or ("%d item%s marked as Trash on this character."):format(n, n == 1 and "" or "s"))
        clear:SetShown(n > 0)
        local J = ns.Junk
        status:SetText(table.concat({
            "EllesmereUI Bags: " .. YesNo(J.EUIAvailable(), "found", "not found"),
            "EllesmereUI Junk Marker (coin icon): " .. YesNo(J.EUIJunkMarkerOn(), "on", "off - no Junk category"),
            "Baganator: " .. YesNo(J.BaganatorAvailable(), "found (junk plugin \"Destroza QoL\")", "not found"),
            "Naowh Forever: " .. YesNo(J.NaowhAvailable(), "found", "not found"),
            "Naowh Junk Marker: " .. YesNo(J.NaowhMarkerOn(), "on", "off"),
        }, "\n"))
    end
end
