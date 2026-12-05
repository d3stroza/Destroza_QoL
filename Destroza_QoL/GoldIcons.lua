-- Destroza QoL - Gold Icons (was the Destroza_GoldIcons addon)
-- Shows the best way to turn an item into gold - Vendor, Auction House or
-- Disenchant - as an icon on the bag slot (EllesmereUI Bags, Baganator or
-- Blizzard bags), in the item tooltip and as bag categories in EllesmereUI Bags. Prices: Naowh Forever (The Market), else
-- Auctionator, else vendor prices only.
-- Lightweight: nothing is hooked while it is off, and prices are only worked
-- out again while bags are open.
local ADDON, ns = ...

local G = {}
ns.Gold = G

G.METHODS = { "vendor", "auction", "disenchant" }
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
G.MEDIA = MEDIA
G.INFO = {
    vendor     = { label = "Vendor",        icon = MEDIA .. "Vendor" },
    auction    = { label = "Auction House", icon = MEDIA .. "Auction" },
    disenchant = { label = "Disenchant",    icon = MEDIA .. "Disenchant" },
}

local function db() return ns.db.gold end

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local VENDOR_PRICE = 11

-------------------------------------------------------------------------------
-- Prices
-------------------------------------------------------------------------------
local function VendorPrice(link)
    local p = select(VENDOR_PRICE, GetItemInfo(link))
    return type(p) == "number" and p or 0
end

local function Naowh()
    local nf = _G.NaowhForever
    local Market = nf and nf.Market
    local Worth = Market and Market.Worth
    if not (Worth and Worth.Best and Market.AfterCut) then return nil end
    return nf, Market, Worth
end

local function NaowhDisenchant(nf, link, itemID)
    local P = nf.Professions
    local values = P and P.DisenchantValues
    if not values then return nil end
    local _, _, quality, baseLevel, _, _, _, _, equip, _, _, classID = GetItemInfo(link)
    if not (quality and values.ItemTakes(itemID, classID, quality, equip)) then return nil end
    local level = (C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(link)) or baseLevel
    local required = values.RequiredSkill(level, quality)
    local prices = nf.AuctionPriceList and nf.AuctionPriceList()
    local gross = prices and values.Expected(classID, quality, level, prices)
    return gross and values.AfterCut(gross), required
end

local function NaowhValues(link, itemID, isBound)
    local nf, Market, Worth = Naowh()
    if not nf then return nil end
    local vendor = VendorPrice(link)
    local each, at
    if nf.AuctionPrice then each, at = nf.AuctionPrice(itemID) end
    if each and not at and nf.AuctionScanTime then at = nf.AuctionScanTime() end
    local auction = each and Market.AfterCut(each)
    if isBound then auction = false end
    local disenchant, required = NaowhDisenchant(nf, link, itemID)
    local P = nf.Professions
    local yours = false
    if disenchant then
        -- "never": ignore your Enchanting skill; "bound": only soulbound items
        -- need it (others can be mailed to an alt); "always": like Naowh.
        local mode = db().deSkill
        local needsSkill = (mode == "always") or (mode == "bound" and isBound)
        if not needsSkill then
            yours = disenchant
        elseif required and P and P.DisenchantDeals and P.DisenchantDeals.MeetsSkill then
            yours = P.DisenchantDeals.MeetsSkill(required) and disenchant or false
        end
    end
    return { vendor = vendor, auction = auction or nil, disenchant = yours or nil, auctionGross = auction and each or nil,
        auctionAt = auction and at or nil }
end

local function AuctionatorValues(link, isBound)
    local values = { vendor = VendorPrice(link) }
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not isBound and api and api.GetAuctionPriceByItemLink then
        local ok, price = pcall(api.GetAuctionPriceByItemLink, "Destroza_QoL", link)
        if ok and type(price) == "number" and price > 0 then
            values.auction = math.floor(price * 0.95)
            values.auctionGross = price
        end
    end
    return values
end

function G.PriceSource()
    if Naowh() then return "Naowh Forever (The Market)" end
    if Auctionator and Auctionator.API then return "Auctionator" end
    return "vendor prices only"
end

local cache = {}
local dirty = false   -- prices changed while no bag was open
local pending = {}    -- [itemID] = true: item data not loaded yet, not judged

-- The best way to sell. Ties go to the surer gold (vendor > auction >
-- disenchant). The auction house must pay more than our own margin (per item
-- or per full stack, after the 5% cut) to beat a vendor; below that it ranks
-- just under the vendor, so disenchanting can still win.
-- Green (uncommon) gear that binds when equipped and isn't bound yet
local function GreenBoE(link, isBound)
    if isBound then return false end
    local _, _, quality, _, _, _, _, _, equipLoc, _, _, _, _, bindType = GetItemInfo(link)
    return quality == 2 and equipLoc ~= nil and equipLoc ~= "" and bindType == 2
end

local function Highest(values, link, isBound)
    local d = db()
    local skipAuction = d.noAuctionGreenBoE and GreenBoE(link, isBound)
    local margin = d.auctionMarginOn and (d.auctionMargin or 0) or 0
    if margin > 0 and d.marginMode == "stack" then
        local stack = select(8, GetItemInfo(link))
        margin = margin / math.max(tonumber(stack) or 1, 1)
    end
    local best, bestValue
    for _, m in ipairs(G.METHODS) do
        local v = values[m]
        if type(v) == "number" and v > 0 and not (m == "auction" and skipAuction) then
            local score = v
            if m == "auction" and margin > 0 then
                local vendor = values.vendor or 0
                if vendor > 0 and v > vendor and v - vendor <= margin then score = vendor - 0.5 end
            end
            if not bestValue or score > bestValue then best, bestValue = m, score end
        end
    end
    return best
end

local function BestMethod(link, count, isBound)
    count = count or 1
    local itemID = (C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(link)) or tonumber(link:match("item:(%d+)"))
    if not itemID then return nil end
    local key = link .. (isBound and ":b" or "")
    local hit = cache[key]
    if not hit then
        -- item data not there yet: judge it once it arrives (not cached)
        if not GetItemInfo(link) then
            pending[itemID] = true
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
            return nil
        end
        local ok, values = pcall(NaowhValues, link, itemID, isBound)
        if not ok or not values then values = AuctionatorValues(link, isBound) end
        local best = Highest(values, link, isBound)
        hit = { best = best, values = values }
        cache[key] = hit
    end
    local best = hit.best
    if not best then return nil end
    local each = hit.values[best] or 0
    local total = (best == "disenchant") and each or each * count
    -- shown like the market price (before the cut); decisions use the net value
    local showEach = (best == "auction" and hit.values.auctionGross) or each
    local showTotal = (best == "disenchant") and showEach or showEach * count
    return best, total, each, showTotal, showEach, hit.values.auctionAt
end

-- The method an item gets with the current settings, or nil.
function G.Evaluate(link, count, isBound)
    local d = db()
    if not (d.enabled and link) then return nil end
    if dirty then wipe(cache); dirty = false end
    if isBound and d.hideSoulbound then return nil end
    if d.hideGrey and select(3, GetItemInfo(link)) == 0 then return nil end
    local method, value, each, showValue, showEach, at = BestMethod(link, count, isBound)
    if not method or not d.show[method] or (value or 0) < (d.minValueOn and d.minValue or 0) then return nil end
    return method, showValue, showEach, at
end

-------------------------------------------------------------------------------
-- Icons on bag slots
-------------------------------------------------------------------------------
local tracked = {}

local function ApplyLook(btn, tex)
    local d = db()
    tex:SetSize(d.size, d.size)
    tex:ClearAllPoints()
    local c = d.corner
    local x = c:find("LEFT") and 2 or (c:find("RIGHT") and -2 or 0)
    local y = c:find("TOP") and -2 or (c:find("BOTTOM") and 2 or 0)
    tex:SetPoint(c, btn, c, x, y)
end

-- Disenchant (spell 13262) is known by every character with Enchanting
local function IsEnchanter()
    local known = IsPlayerSpell or IsSpellKnown
    return known and known(13262) and true or false
end
G.IsEnchanter = IsEnchanter

-- What the bag slot shows: the tooltip's verdict, filtered by the slot options
local function SlotMethod(link, count, isBound)
    local d = db()
    if not d.showOnSlots then return nil end
    if d.slotsEnchanterOnly and not IsEnchanter() then return nil end
    local method = G.Evaluate(link, count, isBound)
    if d.slotsOnlyDisenchant and method ~= "disenchant" then return nil end
    return method
end

local function SetIcon(btn, link, count, isBound)
    if not btn then return end
    local tex = tracked[btn]
    local method = SlotMethod(link, count, isBound)
    if not method then
        if tex then tex:Hide() end
        return
    end
    if not tex then
        tex = (btn._textOverlay or btn):CreateTexture(nil, "OVERLAY", nil, 7)
        tracked[btn] = tex
    end
    ApplyLook(btn, tex)
    tex:SetTexture(G.INFO[method].icon)
    tex:Show()
end

local function IsBound(bag, slot)
    if not (bag and slot and C_Item and C_Item.IsBound and ItemLocation) then return false end
    local ok, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    if not ok or not loc then return false end
    local ok2, bound = pcall(C_Item.IsBound, loc)
    return ok2 and bound or false
end

local euiHooked, blizzHooked = false, false

local function PaintEUISlot(btn, data)
    local info = data and data.info
    local link = info and info.itemID and (data.itemLink or info.hyperlink) or nil
    local bound = info and info.isBound
    if bound == nil then bound = IsBound(data and data.bag, data and data.slot) end
    SetIcon(btn, link, info and info.stackCount or 1, bound)
end

local function HookEUIBags()
    if euiHooked then return true end
    local bags = _G.EUI_Bags
    if not (bags and type(bags.RegisterItemOverlayIcon) == "function") then return false end
    bags.RegisterItemOverlayIcon("Destroza_QoL_Gold", PaintEUISlot)
    euiHooked = true
    return true
end

local function PaintBlizzardFrame(frame)
    if not (frame and frame.GetID and frame.GetName) then return end
    local bag, name = frame:GetID(), frame:GetName()
    if not name then return end
    for i = 1, (frame.size or 36) do
        local btn = _G[name .. "Item" .. i]
        if btn and btn.GetID then
            local info = C_Container and C_Container.GetContainerItemInfo(bag, btn:GetID())
            SetIcon(btn, info and info.hyperlink, info and info.stackCount or 1, info and info.isBound)
        end
    end
end

local function HookBlizzardBags()
    if blizzHooked or type(ContainerFrame_Update) ~= "function" then return end
    hooksecurefunc("ContainerFrame_Update", PaintBlizzardFrame)
    blizzHooked = true
end

-- Baganator: our icon is one of its corner widgets (the corner is picked in
-- Baganator's settings > Icons, like its other corner icons).
local bagaHooked = false
local function BagaAPI() return _G.Baganator and _G.Baganator.API end

local function HookBaganator()
    if bagaHooked then return true end
    local API = BagaAPI()
    if not (API and type(API.RegisterCornerWidget) == "function") then return false end
    bagaHooked = true
    local ok, err = pcall(API.RegisterCornerWidget, "Destroza Gold Icons", "destroza_gold",
        -- onUpdate: true = show, false = hide, nil = item data still loading
        function(tex, details)
            local link = details and details.itemLink
            if not link then return false end
            if not GetItemInfo(link) then return nil end
            local method = SlotMethod(link, details.itemCount or 1, details.isBound)
            if not method then return false end
            local size = db().size
            tex:SetSize(size, size)
            tex:SetTexture(G.INFO[method].icon)
            return true
        end,
        function(itemButton)
            local tex = itemButton:CreateTexture(nil, "OVERLAY", nil, 7)
            tex:SetSize(db().size, db().size)
            return tex
        end,
        { corner = "top_right", priority = 1 })
    if not ok then geterrorhandler()(err) end
    return true
end

local function AnyBagOpen()
    if bagaHooked then return true end   -- Baganator only repaints what is shown
    local bags = _G.EUI_Bags
    if bags and bags.IsShown and bags:IsShown() then return true end
    local bank = _G.EUI_BankFrame
    if bank and bank.IsShown and bank:IsShown() then return true end
    if blizzHooked then
        for i = 1, (NUM_CONTAINER_FRAMES or 13) do
            local fr = _G["ContainerFrame" .. i]
            if fr and fr:IsShown() then return true end
        end
    end
    return false
end

local function RefreshBags()
    if bagaHooked then
        local API = BagaAPI()
        if API and API.RequestItemButtonsRefresh then pcall(API.RequestItemButtonsRefresh) end
    end
    for btn, tex in pairs(tracked) do
        if not db().enabled or not db().showOnSlots then tex:Hide()
        elseif tex:IsShown() then ApplyLook(btn, tex) end
    end
    local bags = _G.EUI_Bags
    if bags and bags.IsShown and bags:IsShown() and bags.RefreshInventory then pcall(bags.RefreshInventory, bags) end
    local bank = _G.EUI_BankFrame
    if bank and bank.IsShown and bank:IsShown() and bank.RefreshBank then pcall(bank.RefreshBank, bank) end
    if blizzHooked then
        for i = 1, (NUM_CONTAINER_FRAMES or 13) do
            local fr = _G["ContainerFrame" .. i]
            if fr and fr:IsShown() then PaintBlizzardFrame(fr) end
        end
    end
end

-------------------------------------------------------------------------------
-- Tooltip
-------------------------------------------------------------------------------
local function IconString(method, size)
    return ("|T%s:%d:%d|t"):format(G.INFO[method].icon, size, size)
end

local function IsSoulbound(tooltip)
    local name = tooltip:GetName()
    if not name then return false end
    for i = 2, math.min(tooltip:NumLines(), 6) do
        local fs = _G[name .. "TextLeft" .. i]
        local t = fs and fs:GetText()
        if t and (t == ITEM_SOULBOUND or t == ITEM_BIND_QUEST) then return true end
    end
    return false
end

local function StackCount(tooltip)
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if not owner then return 1 end
    local bag = owner.GetBagID and owner:GetBagID()
        or (owner.GetParent and owner:GetParent() and owner:GetParent().GetID and owner:GetParent():GetID())
    local slot = owner.GetID and owner:GetID()
    if bag and slot and C_Container and C_Container.GetContainerItemInfo then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if ok and info and info.stackCount then return info.stackCount end
    end
    return 1
end

local function Money(c) return (GetMoneyString and GetMoneyString(c, true)) or tostring(c) end

-- "11m", "3h", "2d" - how old the auction price is
local function Age(t)
    local sec = math.max(0, (GetServerTime and GetServerTime() or time()) - t)
    if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. "m" end
    if sec < 86400 then return math.floor(sec / 3600) .. "h" end
    return math.floor(sec / 86400) .. "d"
end

-- Shift held swaps "whole stack" and "per item" (like Naowh's Shift Swaps
-- Stack Prices). Bag tooltips are built again five times a second, so the
-- line follows the key without any listener of ours.
local SWAPPED = { stack = "each", each = "stack" }
local function StackMode(d)
    local mode = d.tooltipValue
    local key = d.shiftValue or "both"
    if key ~= "off" and IsShiftKeyDown() then
        if key == "both" then return "both" end
        return SWAPPED[mode] or mode
    end
    return mode
end

local function ValueText(mode, total, each, count, method)
    if count <= 1 or method == "disenchant" or not each then return Money(total) end
    if mode == "each" then return Money(each) .. " each" end
    if mode == "both" then return Money(total) .. " (" .. Money(each) .. " each)" end
    return Money(total)
end

-- Adds the Gold Icons line(s) to a tooltip. Returns which lines it touched
-- ({ value = n, age = n }) for the preview. `force`: even with Gold Icons off.
local function AddGoldLines(tooltip, link, count, isBound, force)
    local d = db()
    if d.tooltipMode == "off" then return end
    local method, value, each, at
    if force and not d.enabled then
        d.enabled = true
        method, value, each, at = G.Evaluate(link, count, isBound)
        d.enabled = false
    else
        method, value, each, at = G.Evaluate(link, count, isBound)
    end
    if not method then return end
    local name = tooltip:GetName()
    local touched = {}
    local icon = IconString(method, d.tooltipSize)
    local mode = d.tooltipMode
    if mode == "topleft" then
        local fs = _G[name .. "TextLeft1"]
        local t = fs and fs:GetText()
        if t and not t:find(icon, 1, true) then fs:SetText(icon .. " " .. t) end
        touched.value = 1
    elseif mode == "topright" then
        local fs = _G[name .. "TextRight1"]
        if fs and not (fs:IsShown() and fs:GetText() and fs:GetText() ~= "") then fs:SetText(icon); fs:Show() end
        touched.value = 1
    elseif d.tooltipSpacer then
        tooltip:AddLine(" ")
    end
    if mode == "bottomline" then
        tooltip:AddLine(icon .. " " .. G.INFO[method].label .. "  |cffffffff"
            .. ValueText(StackMode(d), value, each, count, method) .. "|r", 1, 0.82, 0)
        touched.value = tooltip:NumLines()
    elseif mode == "bottomright" then
        tooltip:AddDoubleLine(" ", icon)
        touched.value = tooltip:NumLines()
    end
    if d.tooltipAge and at then
        tooltip:AddDoubleLine(" ", "Last scan " .. Age(at) .. " ago", 1, 1, 1, 0.5, 0.5, 0.5)
        touched.age = tooltip:NumLines()
    end
    tooltip:Show()
    return touched
end

local function OnTooltip(tooltip)
    local d = db()
    if not (d.enabled and d.tooltipMode ~= "off") then return end
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    local _, link = tooltip:GetItem()
    if not link then return end
    AddGoldLines(tooltip, link, StackCount(tooltip), IsSoulbound(tooltip))
end

-------------------------------------------------------------------------------
-- Bag categories (EllesmereUI Bags): own view "Gold" or three extra categories
-------------------------------------------------------------------------------
local VIEW_ID, CAT_PREFIX = "Destroza_QoL_Gold", "Destroza_QoL_Gold_"
local GROUPS = {
    { id = "vendor",     name = "Sell",       order = 1 },
    { id = "auction",    name = "Market",     order = 2 },
    { id = "disenchant", name = "Disenchant", order = 3 },
}

local function CM()
    local cm = _G.EUI_CategoryManager
    if cm and cm.RegisterVirtualCategory and cm.RegisterVirtualView then return cm end
end
G.CategoriesSupported = function() return CM() ~= nil end

local function Classify(itemLink, itemID, bag, slot)
    local info = bag and slot and C_Container and C_Container.GetContainerItemInfo(bag, slot)
    return (G.Evaluate(itemLink, info and info.stackCount or 1, info and info.isBound or false))
end

local registered
local function UpdateCategories()
    local cm = CM()
    if not cm then return end
    local mode = db().enabled and db().categoryMode or "off"
    if mode ~= registered then
        if registered == "view" then cm:UnregisterVirtualView(VIEW_ID)
        elseif registered == "inline" then
            for _, g in ipairs(GROUPS) do cm:UnregisterVirtualCategory(CAT_PREFIX .. g.id) end
        end
        registered = nil
        if mode == "view" then
            cm:RegisterVirtualView(VIEW_ID, { name = "Gold", icon = MEDIA .. "Vendor", order = 50,
                otherName = "Keep", keepPinned = true, groups = GROUPS, classify = Classify })
            registered = "view"
        elseif mode == "inline" then
            for _, g in ipairs(GROUPS) do
                local method = g.id
                cm:RegisterVirtualCategory(CAT_PREFIX .. method, { name = g.name, icon = G.INFO[method].icon,
                    order = g.order, classify = function(l, id, b, s) return Classify(l, id, b, s) == method end })
            end
            registered = "inline"
        end
    elseif registered == "view" then cm:RefreshVirtualViews()
    elseif registered == "inline" then cm:RefreshVirtualCategories()
    end
end

-------------------------------------------------------------------------------
-- Refresh, events, start
-------------------------------------------------------------------------------
local timer

-- New prices / item data: bags are repainted right away only while they are
-- open; otherwise the prices are just marked old and worked out again the
-- next time an item is looked at.
local function Refresh(force)
    if not force and not AnyBagOpen() then dirty = true; return end
    if timer then return end
    timer = C_Timer.NewTimer(0.2, function()
        timer = nil
        wipe(cache)
        dirty = false
        RefreshBags()
        UpdateCategories()
    end)
end
G.Changed = function() Refresh(true) end   -- a setting changed

-- Only what changes a verdict repaints the bags: an item we were still
-- waiting for, the auction house closing (new prices) and your Enchanting
-- skill - not every skill-up (weapon skills fire SKILL_LINES_CHANGED all the
-- time) and not every item that loads somewhere else in the game.
local function EnchantSig()
    local sig = IsEnchanter() and "E" or "-"
    if GetProfessions and GetProfessionInfo then
        for _, index in pairs({ GetProfessions() }) do
            local ok, _, _, rank, _, _, _, line = pcall(GetProfessionInfo, index)
            if ok and line == 333 then sig = sig .. (rank or 0) end
        end
    end
    return sig
end
local lastEnchant
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, id)
    if event == "GET_ITEM_INFO_RECEIVED" then
        if not (id and pending[id]) then return end
        pending[id] = nil
    elseif event == "SKILL_LINES_CHANGED" then
        local sig = EnchantSig()
        if sig == lastEnchant then return end
        lastEnchant = sig
    end
    Refresh(false)
end)
local EVENTS = { "GET_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_CLOSED", "SKILL_LINES_CHANGED" }

local started = false
local function Start()
    if started then return end
    started = true
    HookBaganator()
    if not HookEUIBags() then
        if not bagaHooked then HookBlizzardBags() end
        local tries = 0
        local t
        t = C_Timer.NewTicker(1, function()
            tries = tries + 1
            HookBaganator()
            if HookEUIBags() or tries >= 10 then t:Cancel() end
        end)
    end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltip)
    end
    if CM() then UpdateCategories() else
        local tries = 0
        local t
        t = C_Timer.NewTicker(1, function()
            tries = tries + 1
            if CM() then UpdateCategories() end
            if CM() or tries >= 10 then t:Cancel() end
        end)
    end
end

-------------------------------------------------------------------------------
-- Craft costs on tooltips: any recipe in the game, also on characters without
-- the profession. Naowh's The Market knows them (Market.Crafts: recipe data,
-- materials at Naowh's buy prices, the output at its best outlet) - we only
-- ask it, so Naowh's own tooltip lines can stay off. Its own hook, set up the
-- first time the option is on; one recipe priced per hover.
-------------------------------------------------------------------------------
local OUTLET = { vendor = "Vendor", disenchant = "Disenchant" }
local function MarketCrafts()
    local nf = _G.NaowhForever
    return nf and nf.Market and nf.Market.Crafts
end
G.CraftCostsAvailable = function()
    local c = MarketCrafts()
    return c and c.Teaches and c.Cost and true or false
end

-- One line per reagent under "Materials": count, name, what that many cost
-- (Naowh's buy price: Auction House or vendor) and how many are in the bags.
local function MaterialLines(tooltip, spell)
    local nf = _G.NaowhForever
    local P = nf and nf.Professions
    local need = P and P.RecipeReagents and spell and P.RecipeReagents[spell]
    local shop = P and P.Shopping
    if type(need) ~= "table" then return end
    for i = 1, #need, 2 do
        local id, per = need[i], need[i + 1] or 1
        local name = C_Item.GetItemNameByID(id) or ("item " .. id)
        local have = C_Item.GetItemCount and C_Item.GetItemCount(id) or 0
        local buy = shop and shop.BuyPrice and shop.BuyPrice(id)
        local vendor = shop and shop.VendorPrice and shop.VendorPrice(id)
        local right = buy and (Money(buy * per) .. (vendor and "  |cff999999vendor|r" or "")) or "|cff999999no price|r"
        local left = ("      %dx %s"):format(per, name)
        if have > 0 then left = left .. ("  |cff40c040(%d in bags)|r"):format(have) end
        tooltip:AddDoubleLine(left, right, 0.7, 0.7, 0.7, 0.9, 0.9, 0.9)
    end
end

local function CraftLines(tooltip, quote, head, headRight)
    -- quote is Naowh's reused table: read it now
    local cost, sale, profit, outlet = quote.cost, quote.sale, quote.profit, quote.outlet
    local spell = quote.recipe
    if db().tooltipSpacer then tooltip:AddLine(" ") end
    tooltip:AddDoubleLine(head, headRight or "", 1, 0.82, 0, 1, 1, 1)
    if sale then
        tooltip:AddDoubleLine("  Sells for", Money(sale) .. "  |cff999999" .. (OUTLET[outlet] or "Auction") .. "|r",
            0.8, 0.8, 0.8, 1, 1, 1)
    end
    if cost then
        tooltip:AddDoubleLine("  Materials", Money(cost), 0.8, 0.8, 0.8, 1, 1, 1)
        if db().craftMats then MaterialLines(tooltip, spell) end
        if profit then
            local up = profit >= 0
            tooltip:AddDoubleLine(up and "  Profit per craft" or "  Loss per craft", Money(math.abs(profit)),
                0.8, 0.8, 0.8, up and 0.3 or 1, up and 1 or 0.35, up and 0.3 or 0.35)
        end
    else
        tooltip:AddLine("  Materials not all scanned", 0.6, 0.6, 0.6)
        if db().craftMats then MaterialLines(tooltip, spell) end
    end
end

-- Adds the craft lines for item `id`; returns the first and last line it added.
local function AddCraftLines(tooltip, id)
    local crafts = MarketCrafts()
    if not (crafts and crafts.Teaches) then return end
    local first = tooltip:NumLines() + 1
    local ok, quote = pcall(crafts.Teaches, id)
    if ok and quote then
        local name = quote.output and C_Item.GetItemNameByID(quote.output) or "?"
        if (quote.made or 1) > 1 then name = name .. " x" .. quote.made end
        CraftLines(tooltip, quote, "Crafts", name)
        tooltip:Show()
        return first, tooltip:NumLines()
    end
    ok, quote = pcall(crafts.Cost, id)
    if ok and quote then
        local made = (quote.made or 1) > 1 and (" (makes " .. quote.made .. ")") or ""
        CraftLines(tooltip, quote, "Made by", (quote.skill and C_Spell.GetSpellName(quote.skill) or "") .. made)
        tooltip:Show()
        return first, tooltip:NumLines()
    end
end

-- Craft costs only while a key is held (option): bag tooltips are built
-- again five times a second, so they follow the key; others show a hint.
local KEY_DOWN = { shift = IsShiftKeyDown, ctrl = IsControlKeyDown, alt = IsAltKeyDown }
local KEY_NAME = { shift = "Shift", ctrl = "Ctrl", alt = "Alt" }
local function OnCraftTooltip(tooltip, data)
    local d = db()
    if not d.craftCosts then return end
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    local id = data and data.id
    if not id or (issecretvalue and issecretvalue(id)) then return end
    local key = d.craftCostsKey or "always"
    local down = KEY_DOWN[key]
    if down and not down() then
        -- only a hint, and only on items that have craft costs
        local crafts = MarketCrafts()
        if not crafts then return end
        local ok, q = pcall(crafts.Teaches, id)
        if not (ok and q) then ok, q = pcall(crafts.Cost, id) end
        if ok and q then
            tooltip:AddLine("Hold " .. KEY_NAME[key] .. " for craft costs", 0.5, 0.5, 0.5)
            tooltip:Show()
        end
        return
    end
    AddCraftLines(tooltip, id)
end

-------------------------------------------------------------------------------
-- Preview for the options page: hovering an option shows a sample tooltip or
-- sample bag slots next to the window; the part the option changes blinks.
-- Built the first time it is needed; a short ticker only while it shows.
-------------------------------------------------------------------------------
local pv = {}            -- tip, slots, ticker, what, blink = { font strings / textures }
local SAMPLE_CLOTH = 2589            -- Linen Cloth: fallback when the bags have nothing priced

local function PreviewAnchor(f)
    local win = ns.frame
    f:ClearAllPoints()
    if not win then f:SetPoint("CENTER"); return end
    local right = win:GetRight() or 0
    local screen = UIParent:GetRight() or 0
    if screen - right > (f:GetWidth() or 260) + 12 then
        f:SetPoint("TOPLEFT", win, "TOPRIGHT", 8, -40)
    else
        f:SetPoint("TOPRIGHT", win, "TOPLEFT", -8, -40)
    end
end

-- A bag item the Gold Icons have something to say about (else Linen Cloth x20)
local function SampleBagItem()
    local d = db()
    local was = d.enabled
    d.enabled = true
    local GetInfo = C_Container and C_Container.GetContainerItemInfo
    for bag = 0, 4 do
        for slot = 1, (C_Container and C_Container.GetContainerNumSlots(bag) or 0) do
            local info = GetInfo and GetInfo(bag, slot)
            local link = info and info.hyperlink
            if link and (info.stackCount or 1) > 1 and G.Evaluate(link, info.stackCount, info.isBound) then
                d.enabled = was
                return link, info.stackCount, info.isBound
            end
        end
    end
    -- no priced stack: any priced item
    for bag = 0, 4 do
        for slot = 1, (C_Container and C_Container.GetContainerNumSlots(bag) or 0) do
            local info = GetInfo and GetInfo(bag, slot)
            local link = info and info.hyperlink
            if link and G.Evaluate(link, info.stackCount or 1, info.isBound) then
                d.enabled = was
                return link, info.stackCount or 1, info.isBound
            end
        end
    end
    d.enabled = was
    return select(2, GetItemInfo(SAMPLE_CLOTH)) or ("item:" .. SAMPLE_CLOTH), 20, false
end

-- A recipe item Naowh can price (a recipe in the bags first)
local sampleRecipe
local function SampleRecipe()
    local crafts = MarketCrafts()
    if not crafts then return nil end
    local GetInfo = C_Container and C_Container.GetContainerItemInfo
    for bag = 0, 4 do
        for slot = 1, (C_Container and C_Container.GetContainerNumSlots(bag) or 0) do
            local info = GetInfo and GetInfo(bag, slot)
            if info and info.itemID then
                local ok, q = pcall(crafts.Teaches, info.itemID)
                if ok and q then return info.itemID end
            end
        end
    end
    if sampleRecipe then return sampleRecipe end
    local recipes = _G.NaowhForever and _G.NaowhForever.RecipeData
    for _, data in pairs(recipes or {}) do
        for _, r in ipairs(data.recipes or {}) do
            if r.recipe then
                local ok, q = pcall(crafts.Teaches, r.recipe)
                if ok and q and q.cost then sampleRecipe = r.recipe; return sampleRecipe end
            end
        end
    end
end

local function StopBlink()
    if pv.ticker then pv.ticker:Cancel(); pv.ticker = nil end
    for _, r in ipairs(pv.blink or {}) do r:SetAlpha(1) end
    pv.blink = {}
end

local function Blink(regions)
    StopBlink()
    pv.blink = regions
    if #regions == 0 then return end
    local on = false
    pv.ticker = C_Timer.NewTicker(0.45, function()
        on = not on
        for _, r in ipairs(pv.blink) do r:SetAlpha(on and 0.2 or 1) end
    end)
end

local function TipLines(tip, from, to)
    local out, name = {}, tip:GetName()
    for i = from, to do
        for _, side in ipairs({ "TextLeft", "TextRight" }) do
            local fs = _G[name .. side .. i]
            if fs then out[#out + 1] = fs end
        end
    end
    return out
end

local function ShowTip(what)
    if not pv.tip then
        pv.tip = CreateFrame("GameTooltip", "DestrozaQoLPreviewTip", UIParent, "GameTooltipTemplate")
        pv.tip:SetFrameStrata("TOOLTIP")
    end
    local tip = pv.tip
    tip:SetOwner(ns.frame or UIParent, "ANCHOR_NONE")
    local blink = {}
    if what == "craft" then
        local id = SampleRecipe()
        if not id then
            tip:AddLine("Preview: no recipe Naowh can price yet", 1, 1, 1)
            tip:AddLine("Scan the Auction House with Naowh first.", 0.7, 0.7, 0.7, true)
        else
            tip:SetItemByID(id)
            if not db().craftCosts then
                tip:AddLine(" ")
                tip:AddLine("(Craft costs are off)", 0.6, 0.6, 0.6)
            else
                local a, b = AddCraftLines(tip, id)
                if a then blink = TipLines(tip, a, b) end
            end
        end
    else
        local link, count, bound = SampleBagItem()
        tip:SetHyperlink(link)
        if count > 1 then tip:AddLine(("Preview: a stack of %d"):format(count), 0.6, 0.6, 0.6) end
        local touched = AddGoldLines(tip, link, count, bound, true)
        if not touched then
            tip:AddLine(" ")
            tip:AddLine(db().tooltipMode == "off" and "(No Gold Icons line: \"Show in tooltip\" is Off)"
                or "(No line for this item with the current settings)", 0.6, 0.6, 0.6, true)
        else
            local n = (what == "age") and touched.age or touched.value
            if n then blink = TipLines(tip, n, n) end
        end
    end
    tip:Show()
    PreviewAnchor(tip)
    Blink(blink)
end

-- Three sample bag slots, one per way to sell, with the icon as it would show
local SLOT_ICONS = { vendor = 133784, auction = 132889, disenchant = 135240 }   -- coin, linen, a green
local function ShowSlots()
    local d = db()
    if not pv.slots then
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetFrameStrata("TOOLTIP")
        f:SetSize(3 * 46 + 24, 96)
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetAllPoints()
        f.bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f.title:SetPoint("TOPLEFT", 10, -8)
        f.title:SetText("Preview: bag slots")
        f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.note:SetPoint("BOTTOMLEFT", 10, 7)
        f.note:SetPoint("RIGHT", -10, 0)
        f.note:SetJustifyH("LEFT")
        f.slots = {}
        for i, m in ipairs(G.METHODS) do
            local b = CreateFrame("Frame", nil, f)
            b:SetSize(37, 37)
            b:SetPoint("TOPLEFT", 12 + (i - 1) * 46, -26)
            b.item = b:CreateTexture(nil, "ARTWORK")
            b.item:SetAllPoints()
            b.item:SetTexture(SLOT_ICONS[m])
            b.item:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            b.icon = b:CreateTexture(nil, "OVERLAY", nil, 7)
            f.slots[m] = b
        end
        pv.slots = f
    end
    local f = pv.slots
    local blink = {}
    for _, m in ipairs(G.METHODS) do
        local b = f.slots[m]
        local show = d.showOnSlots and d.show[m] and not (d.slotsOnlyDisenchant and m ~= "disenchant")
        if show then
            b.icon:SetTexture(G.INFO[m].icon)
            ApplyLook(b, b.icon)
            b.icon:Show()
            blink[#blink + 1] = b.icon
        else
            b.icon:Hide()
        end
    end
    local notes = {}
    if not d.showOnSlots then notes[#notes + 1] = "Icons on bag slots are off" end
    if _G.Baganator and _G.Baganator.API then notes[#notes + 1] = "Baganator picks the corner" end
    if d.slotsEnchanterOnly and not IsEnchanter() then notes[#notes + 1] = "not on this character (no Enchanting)" end
    f.note:SetText(table.concat(notes, " - "))
    f:Show()
    PreviewAnchor(f)
    Blink(blink)
end

function G.ShowPreview(what)
    if pv.hideTimer then pv.hideTimer:Cancel(); pv.hideTimer = nil end
    pv.what = what
    if what == "slot" then
        if pv.tip then pv.tip:Hide() end
        ShowSlots()
    else
        if pv.slots then pv.slots:Hide() end
        ShowTip(what)
    end
end

function G.HidePreview(soon)
    if soon then
        -- leaving one part of a widget for another: wait a moment
        if pv.hideTimer then pv.hideTimer:Cancel() end
        pv.hideTimer = C_Timer.NewTimer(0.15, function() pv.hideTimer = nil; G.HidePreview() end)
        return
    end
    StopBlink()
    pv.what = nil
    if pv.tip then pv.tip:Hide() end
    if pv.slots then pv.slots:Hide() end
end

-- After an option changed: draw the preview again with the new setting
function G.RefreshPreview()
    if pv.what then G.ShowPreview(pv.what) end
end

local craftHooked = false
function G.UpdateCraftCosts()
    if craftHooked or not db().craftCosts then return end
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType) then return end
    craftHooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnCraftTooltip)
end

-- On/off: events only while on; hooks are set up the first time it is on.
function G.Update()
    local on = db().enabled
    for _, e in ipairs(EVENTS) do
        if on then pcall(ev.RegisterEvent, ev, e) else pcall(ev.UnregisterEvent, ev, e) end
    end
    if on then Start(); lastEnchant = EnchantSig() end
    Refresh(true)
end

function G.Init()
    if db().enabled then G.Update() end
    G.UpdateCraftCosts()
end
