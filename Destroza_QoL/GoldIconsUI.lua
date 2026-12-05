-- Destroza QoL - Gold Icons page: everything on one page.
-- Top: what the icons mean. Left: which items get one. Right: where it shows.
local _, ns = ...
local W = ns.W
local G = ns.Gold

-- key <-> text for the dropdowns
local function Choices(list)
    local texts, byText, byKey = {}, {}, {}
    for _, c in ipairs(list) do
        texts[#texts + 1] = c[2]
        byText[c[2]] = c[1]
        byKey[c[1]] = c[2]
    end
    return texts, byText, byKey
end

local SKILL = { { "bound", "Only for soulbound items" }, { "always", "Always (like Naowh)" }, { "never", "Never" } }
local CORNER = { { "TOPLEFT", "Top left" }, { "TOP", "Top" }, { "TOPRIGHT", "Top right" },
    { "LEFT", "Left" }, { "CENTER", "Center" }, { "RIGHT", "Right" },
    { "BOTTOMLEFT", "Bottom left" }, { "BOTTOM", "Bottom" }, { "BOTTOMRIGHT", "Bottom right" } }
local TIP = { { "off", "Off" }, { "bottomline", "Last line, with value" }, { "topleft", "Before the name" },
    { "topright", "Top right corner" }, { "bottomright", "Bottom right corner" } }
local VALUE = { { "stack", "Whole stack" }, { "each", "Per item" }, { "both", "Both" } }
local MARGIN = { { "item", "Per item" }, { "stack", "Per full stack" } }
local SHIFT = { { "both", "Shows stack and per item" }, { "swap", "Swaps stack / per item" }, { "off", "Does nothing" } }
local CRAFTKEY = { { "always", "Always" }, { "shift", "While Shift is held" }, { "ctrl", "While Ctrl is held" },
    { "alt", "While Alt is held" } }
local CATS = { { "off", "Off" }, { "view", "Own view \"Gold\"" }, { "inline", "Extra categories" } }

local function Icon(method, size)
    return ("|T%s:%d:%d|t"):format(G.INFO[method].icon, size or 14, size or 14)
end

local function GoldText(c)
    if c == 0 then return "off" end
    local g = c / 10000
    return (g == math.floor(g)) and ("%dg"):format(g) or ("%.1fg"):format(g)
end

function ns.pageBuilders.gold(page)
    local widgets = {}
    local function D() return ns.db.gold end
    local function Changed() G.Changed(); page:Refresh() end

    -- Preview: hovering an option shows a sample tooltip / sample bag slots
    -- beside the window, the part it changes blinks.
    local function Prev(w, what)
        local function hook(f)
            if f.IsMouseEnabled and f:IsMouseEnabled() then
                f:HookScript("OnEnter", function() G.ShowPreview(what) end)
                f:HookScript("OnLeave", function() G.HidePreview(true) end)
            end
            for _, c in ipairs({ f:GetChildren() }) do hook(c) end
        end
        hook(w)
        return w
    end
    page:HookScript("OnHide", function() G.HidePreview() end)

    -------------------------------------------------------------------------
    -- Top: legend
    -------------------------------------------------------------------------
    local top = CreateFrame("Frame", nil, page)
    top:SetPoint("TOPLEFT", 8, 0)
    top:SetPoint("TOPRIGHT", -8, 0)
    top:SetHeight(44)
    W.Skin(top, 0.25, 0.06, 0, 0, 0)
    local legend = W.Text(top, 12, 0.95)
    legend:SetPoint("LEFT", 14, 0)
    legend:SetText(("The icon shows how an item makes the most gold:     %s  Sell to a vendor      %s  Auction House      %s  Disenchant")
        :format(Icon("vendor", 18), Icon("auction", 18), Icon("disenchant", 18)))
    local source = W.Text(top, 10, W.DIM_A)
    source:SetPoint("RIGHT", -14, 0)
    source:SetJustifyH("RIGHT")

    local panels = {}
    local function Panel(anchorLeft, width)
        local p = CreateFrame("Frame", nil, page)
        if anchorLeft then
            p:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -8)
        else
            p:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", 0, -8)
        end
        p:SetWidth(width)
        W.Skin(p, 0.25, 0.06, 0, 0, 0)
        local F = W.Flow(p, { pad = 14, top = -10 })
        panels[#panels + 1] = { p = p, F = F }
        local L = { frame = p, F = F }
        function L.Head(text) F:Head(text, 6) end
        function L.Check(label, get, set, tip, indent)
            local c = W.Check(p, label, get, function(v) set(v); Changed() end, tip)
            F:Add(c, 22, indent)
            widgets[#widgets + 1] = c
            return c
        end
        function L.Slider(label, minV, maxV, step, get, set, fmt, tip, edit)
            local s = W.Slider(p, label, minV, maxV, step, get, function(v) set(v); G.Changed(); G.RefreshPreview() end, fmt, tip, nil, edit)
            F:Space(2)
            F:Add(s, 38)
            widgets[#widgets + 1] = s
            return s
        end
        function L.Money(label, get, set, tip, onKey)
            local m = W.Money(p, label, get, function(v) set(v); G.Changed(); G.RefreshPreview() end, tip,
                function() return D()[onKey] end, function(v) D()[onKey] = v; Changed() end)
            F:Space(2)
            F:Add(m, 48)
            widgets[#widgets + 1] = m
            return m
        end
        function L.Drop(label, list, key, tip)
            local texts, byText, byKey = Choices(list)
            local h = CreateFrame("Frame", nil, p)
            h:SetHeight(22)
            local t = W.Text(h, 11, 0.9)
            t:SetPoint("LEFT", 0, 0)
            t:SetText(label)
            local dd = W.Dropdown(h, 210, function() return texts end,
                function() return byKey[D()[key]] end,
                function(v) D()[key] = byText[v]; Changed() end)
            dd:SetPoint("RIGHT", 0, 0)
            t:SetPoint("RIGHT", dd, "LEFT", -8, 0)
            t:SetWordWrap(false)
            W.Tip(dd, label, tip, h)
            h.SetActiveWhen = function(self, fn, reason)
                self.activeFn, self.inactiveReason = fn, reason
                W.ApplyActive(self)
                return self
            end
            function h:OnActiveChanged(on) dd:EnableMouse(on) end
            function h:Update()
                W.ApplyActive(self)
                if dd.Update then dd:Update() end
            end
            F:Add(h, 30)
            widgets[#widgets + 1] = h
            return h
        end
        function L.Note(text)
            local n = W.Text(p, 10, W.DIM_A)
            n:SetWordWrap(true)
            n:SetText(text)
            F:Add(n, 28)
            return n
        end
        function L.Space(h) F:Space(h) end
        return L
    end

    function page:Relayout()
        local h = 0
        for _, x in ipairs(panels) do h = math.max(h, x.F:Relayout()) end
        if page.minHeight then h = math.max(h, page.minHeight() - 52) end
        for _, x in ipairs(panels) do x.p:SetHeight(h) end
        page:SetHeight(h + 52)
        return h + 52
    end

    -------------------------------------------------------------------------
    -- Left: which items
    -------------------------------------------------------------------------
    local A = Panel(true, 452)
    A.Head("Which items get an icon")
    A.Check("Gold Icons on", function() return D().enabled end, function(v) D().enabled = v; G.Update(); page:Refresh() end,
        "Off: no icons, no tooltip line, no Gold categories - and nothing runs in the background.")
    A.Space(4)
    local shows = {}
    for _, m in ipairs(G.METHODS) do
        shows[m] = A.Check(Icon(m) .. "  " .. G.INFO[m].label, function() return D().show[m] end,
            function(v) D().show[m] = v end, nil, 16)
    end
    A.Space(4)
    local grey = A.Check("Not on grey items", function() return D().hideGrey end, function(v) D().hideGrey = v end,
        "Grey items only sell to a vendor anyway.")
    local bound = A.Check("Not on soulbound items", function() return D().hideSoulbound end, function(v) D().hideSoulbound = v end,
        "Soulbound items can't go to the Auction House.")
    local greenBoE = A.Check("No Auction House for green BoE gear", function() return D().noAuctionGreenBoE end,
        function(v) D().noAuctionGreenBoE = v end,
        "Green (uncommon) gear that binds when equipped never gets the Auction House: the best of Vendor and "
        .. "Disenchant is shown instead. Other items are not affected.")
    A.Space(6)
    local minV = A.Money("Only items worth at least", function() return D().minValue end,
        function(v) D().minValue = v end, "Cheaper items get no icon.", "minValueOn")
    local margin = A.Money("Auction must beat vendor by", function() return D().auctionMargin or 0 end,
        function(v) D().auctionMargin = v end,
        "If the Auction House pays less than this over a vendor, Vendor is shown - "
        .. "selling to a vendor is instant and sure. Off = the higher price wins. "
        .. "Counted after the 5% Auction House cut (the tooltip shows the price before the cut, like Naowh). "
        .. "Destroza's own setting - Naowh's Auction Margin is not used.", "auctionMarginOn")
    local marginMode = A.Drop("Margin counts", MARGIN, "marginMode",
        "Per item: the margin is for one item. Per full stack: for a full stack (e.g. 20 Heavy Stones), "
        .. "so cheap items that stack high still go to the Auction House.")
    A.Space(4)
    local deSkill = A.Drop("Disenchant needs my skill", SKILL, "deSkill",
        "When Disenchant only counts if your own Enchanting skill is high enough. "
        .. "\"Only for soulbound items\": others can be mailed to an alt or a friend, so they count either way.")
    A.Head("Tooltip extras")
    local craft = A.Check("Craft costs on recipes and crafted items", function() return D().craftCosts end,
        function(v) D().craftCosts = v; G.UpdateCraftCosts() end,
        "Any recipe in the game, also on characters without the profession: what the item sells for (best of "
        .. "Auction, Vendor, Disenchant), what the materials cost and the profit per craft. Prices from Naowh's scan. "
        .. "Works without Gold Icons and without Naowh's tooltip lines - turn off Naowh's Craft Costs so it isn't shown twice.")
    local craftMats = A.Check("List the materials", function() return D().craftMats end,
        function(v) D().craftMats = v end,
        "Under \"Materials\": one line per reagent with how many a craft needs, what they cost (Naowh's buy price, "
        .. "Auction House or vendor) and how many you have in your bags - handy for buying them on a character "
        .. "without the profession.", 16)
    local craftKey = A.Drop("Show craft costs", CRAFTKEY, "craftCostsKey",
        "Always, or only while a key is held - then the tooltip just says \"Hold Shift for craft costs\" "
        .. "on recipes and crafted items. Shift also changes the value line (Holding Shift).")
    local shift = A.Drop("Holding Shift", SHIFT, "shiftValue",
        "What the value line does while Shift is held. \"Shows stack and per item\": both values, e.g. "
        .. "83g 22s (13s 87c each). \"Swaps\": the other one of whole stack / per item, like Naowh's "
        .. "\"Shift Swaps Stack Prices\". Set \"Value for stacks\" to Whole stack or Per item for this to matter.")

    -------------------------------------------------------------------------
    -- Right: where it shows
    -------------------------------------------------------------------------
    local B = Panel(false, 452)
    B.Head("Bag slots")
    local slots = B.Check("Icon on the bag slot", function() return D().showOnSlots end, function(v) D().showOnSlots = v end)
    local onlyDE = B.Check("Only Disenchant icons", function() return D().slotsOnlyDisenchant end,
        function(v) D().slotsOnlyDisenchant = v end,
        "Bag slots only show the Disenchant icon. The tooltip still shows every way to sell.", 16)
    local enchOnly = B.Check("Only on characters with Enchanting", function() return D().slotsEnchanterOnly end,
        function(v) D().slotsEnchanterOnly = v end,
        "No bag slot icons on characters without Enchanting. The tooltip still shows on every character.", 16)
    local corner = B.Drop("Position", CORNER, "corner")
    local size = B.Slider("Size", 8, 24, 1, function() return D().size end, function(v) D().size = v end)
    B.Head("Tooltip")
    local tipMode = B.Drop("Show in tooltip", TIP, "tooltipMode")
    local tipSize = B.Slider("Icon size", 10, 28, 1, function() return D().tooltipSize end, function(v) D().tooltipSize = v end)
    local spacer = B.Check("Empty line before it", function() return D().tooltipSpacer end, function(v) D().tooltipSpacer = v end,
        "Sets the icon apart from the rest of the tooltip.")
    local tipAge = B.Check("Show scan age", function() return D().tooltipAge end, function(v) D().tooltipAge = v end,
        "A short line under it, on the right: how old the Auction House price is (e.g. \"Last scan 11m ago\"). "
        .. "Only when an Auction House price is known.")
    local tipValue = B.Drop("Value for stacks", VALUE, "tooltipValue", "Only for \"Last line, with value\".")
    B.Head("Bag categories (EllesmereUI Bags)")
    local catDrop = B.Drop("Sort into Sell / Market / Disenchant", CATS, "categoryMode",
        "Own view: an entry \"Gold\" in the bags' sidebar. Extra categories: three groups at the end of your normal bag view.")
    local catNote = B.Note("")

    -- Options without effect are greyed out; the tooltip says why.
    local function On() return D().enabled end
    local OFF = "Inactive: Gold Icons are off."
    for _, w in pairs(shows) do w:SetActiveWhen(On, OFF) end
    for _, w in ipairs({ grey, bound, greenBoE, minV, margin, slots, tipMode }) do w:SetActiveWhen(On, OFF) end
    local function Rule(w, fn, reason)
        w:SetActiveWhen(function()
            if not On() then w.inactiveReason = OFF; return false end
            w.inactiveReason = reason
            return fn()
        end, reason)
    end
    for _, w in pairs(shows) do Prev(w, "slot") end
    for _, w in ipairs({ slots, onlyDE, enchOnly, corner, size }) do Prev(w, "slot") end
    for _, w in ipairs({ tipMode, tipSize, spacer, tipValue, shift, grey, bound, greenBoE, minV, margin, marginMode, deSkill }) do
        Prev(w, "value")
    end
    Prev(tipAge, "age")
    Prev(craft, "craft")
    Prev(craftKey, "craft")
    Prev(craftMats, "craft")
    craftMats:SetActiveWhen(function() return D().craftCosts end, "Inactive: Craft costs are off.")
    W.SubOption(craftMats)
    W.SubOption(craftKey, function() return D().craftCosts end)

    -- sub-options: hidden while the option above them is off (W.SubOption)
    local slotsOn = function() return D().showOnSlots end
    local tipOn = function() return D().tooltipMode ~= "off" end
    local lineOn = function() return D().tooltipMode == "bottomline" end
    Rule(marginMode, function() return D().auctionMarginOn end, "Inactive: \"Auction must beat vendor by\" is off.")
    W.SubOption(marginMode, function() return D().auctionMarginOn end)
    Rule(deSkill, function() return D().show.disenchant end, "Inactive: Disenchant icons are off.")
    W.SubOption(deSkill, function() return D().show.disenchant end)
    Rule(onlyDE, slotsOn, "Inactive: \"Icon on the bag slot\" is off.")
    Rule(enchOnly, slotsOn, "Inactive: \"Icon on the bag slot\" is off.")
    W.SubOption(onlyDE, slotsOn); W.SubOption(enchOnly, slotsOn)
    Rule(corner, function() return D().showOnSlots and not (_G.Baganator and _G.Baganator.API) end,
        "Inactive: with Baganator the corner is picked in Baganator's settings > Icons (\"Destroza Gold Icons\").")
    W.SubOption(corner, slotsOn)
    Rule(size, slotsOn, "Inactive: \"Icon on the bag slot\" is off.")
    W.SubOption(size, slotsOn)
    local TIPOFF = "Inactive: \"Show in tooltip\" is Off."
    Rule(tipSize, tipOn, TIPOFF); W.SubOption(tipSize, tipOn)
    Rule(spacer, tipOn, TIPOFF); W.SubOption(spacer, tipOn)
    Rule(tipAge, tipOn, TIPOFF); W.SubOption(tipAge, tipOn)
    Rule(tipValue, lineOn, "Inactive: only for \"Last line, with value\"."); W.SubOption(tipValue, lineOn)
    craft:SetActiveWhen(function() return G.CraftCostsAvailable() end, "Inactive: needs Naowh Forever (The Market and Professions).")
    Rule(shift, function() return D().tooltipMode == "bottomline" and D().tooltipValue ~= "both" end,
        "Inactive: only for \"Last line, with value\" with \"Whole stack\" or \"Per item\".")
    W.SubOption(shift, lineOn)
    Rule(catDrop, function() return G.CategoriesSupported() end, "Inactive: needs EllesmereUI Bags.")

    function page:Refresh()
        for _, w in ipairs(widgets) do if w.Update then w:Update() end end
        source:SetText("Prices: " .. G.PriceSource())
        catNote:SetText(G.CategoriesSupported() and "" or "Needs EllesmereUI Bags.")
        page:Relayout()
        G.RefreshPreview()
    end
end
