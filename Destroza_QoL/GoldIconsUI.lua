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

    -------------------------------------------------------------------------
    -- Top: legend
    -------------------------------------------------------------------------
    local top = CreateFrame("Frame", nil, page)
    top:SetPoint("TOPLEFT", 8, -8)
    top:SetPoint("TOPRIGHT", -8, -8)
    top:SetHeight(44)
    W.Skin(top, 0.25, 0.06, 0, 0, 0)
    local legend = W.Text(top, 12, 0.95)
    legend:SetPoint("LEFT", 14, 0)
    legend:SetText(("The icon shows how an item makes the most gold:     %s  Sell to a vendor      %s  Auction House      %s  Disenchant")
        :format(Icon("vendor", 18), Icon("auction", 18), Icon("disenchant", 18)))
    local source = W.Text(top, 10, W.DIM_A)
    source:SetPoint("RIGHT", -14, 0)
    source:SetJustifyH("RIGHT")

    local function Panel(anchorLeft, width)
        local p = CreateFrame("Frame", nil, page)
        if anchorLeft then
            p:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -8)
            p:SetPoint("BOTTOMLEFT", 8, 8)
            p:SetWidth(width)
        else
            p:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", 0, -8)
            p:SetPoint("BOTTOMRIGHT", -8, 8)
            p:SetWidth(width)
        end
        W.Skin(p, 0.25, 0.06, 0, 0, 0)
        local y = -10
        local L = { frame = p }
        function L.Head(text)
            y = y - 6
            local s = W.Section(p, text)
            s:SetPoint("TOPLEFT", 14, y)
            y = y - 20
        end
        function L.Check(label, get, set, tip, indent)
            local c = W.Check(p, label, get, function(v) set(v); Changed() end, tip)
            c:SetPoint("TOPLEFT", 14 + (indent or 0), y)
            c:SetPoint("RIGHT", -14, 0)
            y = y - 22
            widgets[#widgets + 1] = c
            return c
        end
        function L.Slider(label, minV, maxV, step, get, set, fmt, tip, edit)
            y = y - 2
            local s = W.Slider(p, label, minV, maxV, step, get, function(v) set(v); G.Changed() end, fmt, tip, nil, edit)
            s:SetPoint("TOPLEFT", 14, y)
            s:SetPoint("RIGHT", -14, 0)
            y = y - 38
            widgets[#widgets + 1] = s
            return s
        end
        function L.Money(label, get, set, tip)
            y = y - 2
            local m = W.Money(p, label, get, function(v) set(v); G.Changed() end, tip)
            m:SetPoint("TOPLEFT", 14, y)
            m:SetPoint("RIGHT", -14, 0)
            y = y - 30
            widgets[#widgets + 1] = m
            return m
        end
        function L.Drop(label, list, key, tip)
            local texts, byText, byKey = Choices(list)
            local t = W.Text(p, 11, 0.9)
            t:SetPoint("TOPLEFT", 14, y - 4)
            t:SetText(label)
            local dd = W.Dropdown(p, 210, function() return texts end,
                function() return byKey[D()[key]] end,
                function(v) D()[key] = byText[v]; Changed() end)
            dd:SetPoint("TOPRIGHT", -14, y)
            if tip then
                dd:HookScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(label, 1, 1, 1)
                    GameTooltip:AddLine(tip, 0.85, 0.85, 0.85, true)
                    GameTooltip:Show()
                end)
                dd:HookScript("OnLeave", GameTooltip_Hide)
            end
            y = y - 30
            widgets[#widgets + 1] = dd
            return dd
        end
        function L.Note(text)
            local n = W.Text(p, 10, W.DIM_A)
            n:SetPoint("TOPLEFT", 14, y)
            n:SetPoint("RIGHT", -14, 0)
            n:SetWordWrap(true)
            n:SetText(text)
            y = y - 28
            return n
        end
        function L.Space(h) y = y - h end
        return L
    end

    -------------------------------------------------------------------------
    -- Left: which items
    -------------------------------------------------------------------------
    local A = Panel(true, 452)
    A.Head("Which items get an icon")
    A.Check("Gold Icons on", function() return D().enabled end, function(v) D().enabled = v; G.Update() end,
        "Off: no icons, no tooltip line, no Gold categories - and nothing runs in the background.")
    A.Space(4)
    for _, m in ipairs(G.METHODS) do
        A.Check(Icon(m) .. "  " .. G.INFO[m].label, function() return D().show[m] end,
            function(v) D().show[m] = v end, nil, 16)
    end
    A.Space(4)
    A.Check("Not on grey items", function() return D().hideGrey end, function(v) D().hideGrey = v end,
        "Grey items only sell to a vendor anyway.")
    A.Check("Not on soulbound items", function() return D().hideSoulbound end, function(v) D().hideSoulbound = v end,
        "Soulbound items can't go to the Auction House.")
    A.Space(6)
    A.Money("Only items worth at least", function() return D().minValue end,
        function(v) D().minValue = v end, "Cheaper items get no icon. 0 = every item.")
    A.Space(4)
    A.Money("Auction must beat vendor by", function() return D().auctionMargin or 0 end,
        function(v) D().auctionMargin = v end,
        "If the Auction House (after its 5% cut) pays less than this over a vendor, Vendor is shown - "
        .. "selling to a vendor is instant and sure. 0 = the higher price wins. "
        .. "Destroza's own setting - Naowh's Auction Margin is not used.")
    A.Drop("Margin counts", MARGIN, "marginMode",
        "Per item: the margin is for one item. Per full stack: for a full stack (e.g. 20 Heavy Stones), "
        .. "so cheap items that stack high still go to the Auction House.")
    A.Space(4)
    A.Drop("Disenchant needs my skill", SKILL, "deSkill",
        "When Disenchant only counts if your own Enchanting skill is high enough. "
        .. "\"Only for soulbound items\": others can be mailed to an alt or a friend, so they count either way.")

    -------------------------------------------------------------------------
    -- Right: where it shows
    -------------------------------------------------------------------------
    local B = Panel(false, 452)
    B.Head("Bag slots")
    B.Check("Icon on the bag slot", function() return D().showOnSlots end, function(v) D().showOnSlots = v end)
    B.Drop("Position", CORNER, "corner")
    B.Slider("Size", 8, 24, 1, function() return D().size end, function(v) D().size = v end)
    B.Head("Tooltip")
    B.Drop("Show in tooltip", TIP, "tooltipMode")
    B.Slider("Icon size", 10, 28, 1, function() return D().tooltipSize end, function(v) D().tooltipSize = v end)
    B.Check("Empty line before it", function() return D().tooltipSpacer end, function(v) D().tooltipSpacer = v end,
        "Sets the icon apart from the rest of the tooltip.")
    B.Drop("Value for stacks", VALUE, "tooltipValue", "Only for \"Last line, with value\".")
    B.Head("Bag categories (EllesmereUI Bags)")
    local catDrop = B.Drop("Sort into Sell / Market / Disenchant", CATS, "categoryMode",
        "Own view: an entry \"Gold\" in the bags' sidebar. Extra categories: three groups at the end of your normal bag view.")
    local catNote = B.Note("")

    function page:Refresh()
        for _, w in ipairs(widgets) do if w.Update then w:Update() end end
        source:SetText("Prices: " .. G.PriceSource())
        local ok = G.CategoriesSupported()
        catDrop:SetAlpha(ok and 1 or 0.4)
        catDrop:EnableMouse(ok)
        catNote:SetText(ok and "" or "Needs EllesmereUI Bags.")
        local on = D().enabled
        for i = 2, #widgets do widgets[i]:SetAlpha(on and 1 or 0.45) end
        if not ok then catDrop:SetAlpha(0.4) end
    end
end
