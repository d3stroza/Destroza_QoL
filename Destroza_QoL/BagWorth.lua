-- Destroza QoL - Bag Worth (own version of Naowh's Bag Worth)
-- A card on top of your bags (EllesmereUI Bags, Baganator or Blizzard bags): what they would fetch in total and the most
-- valuable items (1-10, your choice). Optional square rank numbers on those
-- items' bag slots. An item counts at the higher of its auction price after
-- the 5% cut and its vendor price; soulbound items at the vendor price.
-- Prices: Naowh Forever's auction scan, else Auctionator, else vendor only.
-- Lightweight: it only works while your bags are open.
local _, ns = ...
local W = ns.W

local B = {}
ns.BagWorth = B

local function db() return ns.db.bagworth end

-- Off in raids (setting): nothing is shown or worked out inside a raid instance.
local function Blocked()
    if not db().offInRaid then return false end
    local inside, kind = IsInInstance()
    return inside and kind == "raid"
end


local FIRST_BAG, LAST_BAG = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4)
local MAX_ROWS = 10
local ROW_H = 22

local items, total = {}, 0
local rankAt = {}          -- "bag:slot" -> rank (first slot of each top item)
local slotButtons = {}     -- "bag:slot" -> button (EllesmereUI bag slots seen)
local badges = {}          -- button -> badge

-------------------------------------------------------------------------------
-- Prices
-------------------------------------------------------------------------------
local function AHEach(itemID, link)
    local nf = _G.NaowhForever
    if nf and nf.AuctionPrice then
        local p = nf.AuctionPrice(itemID)
        if p and p > 0 then
            local M = nf.Market
            return (M and M.AfterCut) and M.AfterCut(p) or math.floor(p * 0.95)
        end
        return nil
    end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemLink then
        local ok, p = pcall(api.GetAuctionPriceByItemLink, "Destroza_QoL", link)
        if ok and type(p) == "number" and p > 0 then return math.floor(p * 0.95) end
    end
end

function B.PriceSource()
    local nf = _G.NaowhForever
    if nf and nf.AuctionPrice then return "Naowh Forever" end
    if Auctionator and Auctionator.API then return "Auctionator" end
    return "vendor prices only"
end

-------------------------------------------------------------------------------
-- Reading the bags
-------------------------------------------------------------------------------
local missing = false

local function Read()
    wipe(items); wipe(rankAt)
    total, missing = 0, false
    local byKey = {}
    for bag = FIRST_BAG, LAST_BAG do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.hasNoValue then
                local bound = info.isBound and true or false
                local key = info.itemID .. (bound and ":b" or "")
                local e = byKey[key]
                if not e then
                    local name, _, quality, _, _, _, _, _, _, icon, vendor = C_Item.GetItemInfo(info.hyperlink or info.itemID)
                    if not name then missing = true end
                    local ah = (not bound) and AHEach(info.itemID, info.hyperlink) or nil
                    local each = math.max(vendor or 0, ah or 0)
                    e = { id = info.itemID, name = name or info.hyperlink or ("item " .. info.itemID),
                          quality = quality or info.quality, icon = icon or info.iconFileID,
                          each = each, count = 0, bag = bag, slot = slot }
                    byKey[key] = e
                    items[#items + 1] = e
                end
                e.count = e.count + (info.stackCount or 1)
            end
        end
    end
    for i = #items, 1, -1 do
        local e = items[i]
        e.worth = e.each * e.count
        if e.worth <= 0 then table.remove(items, i) else total = total + e.worth end
    end
    table.sort(items, function(a, b) return a.worth > b.worth end)
    local top = math.min(db().top or 5, #items)
    for i = 1, top do rankAt[items[i].bag .. ":" .. items[i].slot] = i end
end

-------------------------------------------------------------------------------
-- Rank numbers on the slots (EllesmereUI Bags)
-------------------------------------------------------------------------------
local function Badge(btn)
    local b = badges[btn]
    if b then return b end
    b = CreateFrame("Frame", nil, btn._textOverlay or btn)
    b:SetSize(15, 15)
    b:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    b:SetFrameLevel((btn:GetFrameLevel() or 1) + 6)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetPoint("TOPLEFT", -1, 1)
    b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(0, 0, 0, 0.9)
    b.bg:SetDrawLayer("ARTWORK")
    b.text = W.Text(b, 10, 1)
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetJustifyH("CENTER")
    badges[btn] = b
    return b
end

local function PaintSlot(btn, bag, slot)
    if not btn then return end
    local rank = db().enabled and db().slotNumbers and not Blocked() and bag and slot and rankAt[bag .. ":" .. slot]
    local b = badges[btn]
    if not rank then
        if b then b:Hide() end
        return
    end
    b = Badge(btn)
    local r, g, bl = W.Accent()
    b.bg:SetColorTexture(r * 0.35, g * 0.35, bl * 0.35, 0.95)
    b.edge:SetColorTexture(r, g, bl, 0.9)
    b.text:SetText(rank)
    b:Show()
end

local function OnEUISlot(btn, data)
    local bag, slot = data and data.bag, data and data.slot
    if bag and slot then
        local key = bag .. ":" .. slot
        if slotButtons[key] ~= btn then slotButtons[key] = btn end
    end
    -- bag == nil: another character's bags (offline view) - no numbers
    if not data or data.bag == nil or not data.info or not data.info.itemID then
        PaintSlot(btn, nil, nil)
    else
        PaintSlot(btn, bag, slot)
    end
end

local function RepaintSlots()
    for key, btn in pairs(slotButtons) do
        local bag, slot = key:match("^(%-?%d+):(%d+)$")
        PaintSlot(btn, tonumber(bag), tonumber(slot))
    end
end

-- Baganator: the rank number is one of its corner widgets ("Destroza Bag
-- Worth rank", corner picked in Baganator's settings > Icons).
local bagaWidget = false
local function HookBaganatorWidget()
    if bagaWidget then return end
    local API = _G.Baganator and _G.Baganator.API
    if not (API and type(API.RegisterCornerWidget) == "function") then return end
    bagaWidget = true
    local ok, err = pcall(API.RegisterCornerWidget, "Destroza Bag Worth rank", "destroza_bagworth",
        function(b, details)
            if not (db().enabled and db().slotNumbers) or Blocked() then return false end
            local loc = details and details.itemLocation
            if not (loc and loc.IsBagAndSlot and loc:IsBagAndSlot()) then return false end
            local bag, slot = loc:GetBagAndSlot()
            local rank = bag and slot and rankAt[bag .. ":" .. slot]
            if not rank then return false end
            local r, g, bl = W.Accent()
            b.bg:SetColorTexture(r * 0.35, g * 0.35, bl * 0.35, 0.95)
            b.edge:SetColorTexture(r, g, bl, 0.9)
            b.text:SetText(rank)
            return true
        end,
        function(itemButton)
            local b = CreateFrame("Frame", nil, itemButton)
            b:SetSize(15, 15)
            b:SetFrameLevel((itemButton:GetFrameLevel() or 1) + 6)
            b.edge = b:CreateTexture(nil, "BORDER")
            b.edge:SetPoint("TOPLEFT", -1, 1)
            b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
            b.bg = b:CreateTexture(nil, "ARTWORK")
            b.bg:SetAllPoints()
            b.text = W.Text(b, 10, 1)
            b.text:SetPoint("CENTER", 0, 0)
            b.text:SetJustifyH("CENTER")
            return b
        end,
        { corner = "top_left", priority = 2 })
    if not ok then geterrorhandler()(err) end
end
local function RepaintBaganator()
    if not bagaWidget then return end
    local API = _G.Baganator and _G.Baganator.API
    if API and API.RequestItemButtonsRefresh then pcall(API.RequestItemButtonsRefresh) end
end

local overlayOn = false
local function SetOverlay(on)
    local bags = _G.EUI_Bags
    if not (bags and bags.RegisterItemOverlayIcon) then return end
    if on and not overlayOn then
        bags.RegisterItemOverlayIcon("Destroza_QoL_BagWorth", OnEUISlot)
        overlayOn = true
    elseif not on and overlayOn then
        if bags.UnregisterItemOverlayIcon then bags.UnregisterItemOverlayIcon("Destroza_QoL_BagWorth") end
        overlayOn = false
        for _, b in pairs(badges) do b:Hide() end
    end
end

-------------------------------------------------------------------------------
-- The card
-------------------------------------------------------------------------------
local card, rows = nil, {}

-- 2 [gold] 10 [silver] 16 [copper], with the coin icons
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:12:12:2:0|t"
local GOLD, SILVER, COPPER = COIN:format("Gold"), COIN:format("Silver"), COIN:format("Copper")
local function Money(c)
    c = math.floor(c or 0)
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if g > 0 then t[#t + 1] = g .. GOLD end
    if s > 0 or g > 0 then t[#t + 1] = s .. SILVER end
    t[#t + 1] = k .. COPPER
    return table.concat(t, " ")
end

-- Baganator's backpack windows ("Baganator_SingleViewBackpackViewFrame<skin>"
-- and the category view): found by name once Baganator has made them.
local bagaFrames = {}
local function FindBaganator()
    if not _G.Baganator then return false end
    local found = false
    for k, v in pairs(_G) do
        -- only the windows themselves ("...ViewFrame" + lower-case skin name), not
        -- their named children such as "...ViewFrameellesmereuiIconQuestTexture"
        if type(k) == "string" and type(v) == "table" and k:find("^Baganator_%a+ViewBackpackViewFrame%l*$")
            and v.HookScript and v.IsShown and v.IsObjectType and v:IsObjectType("Frame")
            and bagaFrames[v] == nil then
            bagaFrames[v] = false   -- false: not hooked yet
            found = true
        end
    end
    return found or next(bagaFrames) ~= nil
end

local function BagFrame()
    local eui = _G.EUI_Bags
    if eui and eui.IsShown and eui:IsShown() then return eui end
    for f in pairs(bagaFrames) do
        if f:IsShown() then return f end
    end
    if eui and eui.IsShown then return eui end
    local any = next(bagaFrames)
    if any then return any end
    return _G.ContainerFrameCombinedBags or _G.ContainerFrame1
end

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, card)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 8, -30 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", -8, 0)
    r.hl = r:CreateTexture(nil, "BACKGROUND")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 1, 1, 0.05)
    r.hl:Hide()
    -- square rank
    r.rank = CreateFrame("Frame", nil, r)
    r.rank:SetSize(16, 16)
    r.rank:SetPoint("LEFT", 0, 0)
    r.rank.bg = r.rank:CreateTexture(nil, "BACKGROUND")
    r.rank.bg:SetAllPoints()
    W.Skin(r.rank, 0, 0.9)
    r.rank.text = W.Text(r.rank, 10, 1)
    r.rank.text:SetPoint("CENTER")
    r.rank.text:SetJustifyH("CENTER")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", r.rank, "RIGHT", 8, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.worth = W.Text(r, 11, 1)
    r.worth:SetPoint("RIGHT", -2, 0)
    r.worth:SetJustifyH("RIGHT")
    r.name = W.Text(r, 11, 1)
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.name:SetPoint("RIGHT", r.worth, "LEFT", -8, 0)
    r:SetScript("OnEnter", function(self)
        self.hl:Show()
        if self.entry then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetBagItem(self.entry.bag, self.entry.slot)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip_Hide() end)
    rows[i] = r
    return r
end

local function BuildCard(parent)
    card = CreateFrame("Frame", "Destroza_QoLBagWorth", parent)
    card:SetSize(300, 40)
    card:SetFrameStrata(parent:GetFrameStrata())
    card:SetFrameLevel(parent:GetFrameLevel() + 20)
    W.Skin(card, 0.96, 0.12)
    card.title = W.Text(card, 12, 1)
    card.title:SetPoint("TOPLEFT", 10, -9)
    card.total = W.Text(card, 12, 1)
    card.total:SetPoint("TOPRIGHT", -10, -9)
    card.total:SetJustifyH("RIGHT")
    local line = card:CreateTexture(nil, "BORDER")
    card.line = line
    line:SetColorTexture(1, 1, 1, 0.08)
    line:SetPoint("TOPLEFT", 1, -26)
    line:SetPoint("TOPRIGHT", -1, -26)
    line:SetHeight(1)
    -- two sums under the list: the listed items, and everything in the bags
    card.sumLine = card:CreateTexture(nil, "BORDER")
    card.sumLine:SetColorTexture(1, 1, 1, 0.08)
    card.sumLine:SetHeight(1)
    card.topLabel = W.Text(card, 11, 0.85)
    card.topValue = W.Text(card, 11, 1)
    card.topValue:SetJustifyH("RIGHT")
    card.allLabel = W.Text(card, 12, 1)
    card.allValue = W.Text(card, 12, 1)
    card.allValue:SetJustifyH("RIGHT")
    card.foot = W.Text(card, 10, W.DIM_A)
    card.foot:SetPoint("BOTTOMLEFT", 10, 7)
end

local function PaintCard()
    local parent = BagFrame()
    if not (parent and parent:IsShown()) then return end
    if not card then BuildCard(parent) end
    if card:GetParent() ~= parent then card:SetParent(parent) end
    card:ClearAllPoints()
    card:SetPoint("BOTTOMRIGHT", parent, "TOPRIGHT", 0, 4)
    local r, g, b = W.Accent()
    card.title:SetText("Bags worth")
    card.title:SetTextColor(r, g, b, 1)
    card.total:SetText(Money(total))
    -- 0 items listed: just the header line with the total
    local compact = (db().top or 5) == 0
    for _, region in ipairs({ card.line, card.sumLine, card.topLabel, card.topValue,
        card.allLabel, card.allValue, card.foot }) do
        region:SetShown(not compact)
    end
    if compact then
        for i = 1, #rows do rows[i]:Hide() end
        card:SetHeight(28)
        card:Show()
        return
    end
    local n = math.min(db().top or 5, #items, MAX_ROWS)
    for i = 1, n do
        local e, row = items[i], Row(i)
        row.entry = e
        row.rank.text:SetText(i)
        W.SetBorder(row.rank, r, g, b, 0.9)
        row.rank.bg:SetColorTexture(r * 0.35, g * 0.35, b * 0.35, 0.95)
        row.icon:SetTexture(e.icon or 134400)
        local qc = e.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality]
        row.name:SetText((e.name or "?") .. (e.count > 1 and (" |cff888888x" .. e.count .. "|r") or ""))
        if qc then row.name:SetTextColor(qc.r, qc.g, qc.b) else row.name:SetTextColor(1, 1, 1) end
        row.worth:SetText(Money(e.worth))
        row:Show()
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    local y = -30 - n * ROW_H - 6
    card.sumLine:ClearAllPoints()
    card.sumLine:SetPoint("TOPLEFT", 1, y)
    card.sumLine:SetPoint("TOPRIGHT", -1, y)
    local topSum = 0
    for i = 1, n do topSum = topSum + items[i].worth end
    card.topLabel:ClearAllPoints(); card.topLabel:SetPoint("TOPLEFT", 10, y - 7)
    card.topValue:ClearAllPoints(); card.topValue:SetPoint("TOPRIGHT", -10, y - 7)
    card.topLabel:SetText(("Top %d items"):format(n))
    card.topValue:SetText(Money(topSum))
    card.allLabel:ClearAllPoints(); card.allLabel:SetPoint("TOPLEFT", 10, y - 27)
    card.allValue:ClearAllPoints(); card.allValue:SetPoint("TOPRIGHT", -10, y - 27)
    card.allLabel:SetText(("All items (%d)"):format(#items))
    card.allLabel:SetTextColor(r, g, b, 1)
    card.allValue:SetText(Money(total))
    card.foot:SetText("Prices: " .. B.PriceSource() .. (B.PriceSource() ~= "vendor prices only" and ", after the auction cut" or ""))
    card:SetHeight(30 + n * ROW_H + 6 + 48 + 22)
    card:Show()
end

-------------------------------------------------------------------------------
-- Refresh only while bags are open
-------------------------------------------------------------------------------
local pending
local function Refresh()
    if pending then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = false
        local parent = BagFrame()
        if not (db().enabled and parent and parent:IsShown()) then return end
        if Blocked() then
            if card then card:Hide() end
            for _, b in pairs(badges) do b:Hide() end
            return
        end
        Read()
        PaintCard()
        RepaintSlots()
        RepaintBaganator()
        if missing then C_Timer.After(1, Refresh) end   -- item names still loading
    end)
end
B.Refresh = Refresh

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", Refresh)

-- Entering / leaving a raid while the bags are open
local zone = CreateFrame("Frame")
zone:SetScript("OnEvent", function()
    if Blocked() then
        if card then card:Hide() end
        for _, b in pairs(badges) do b:Hide() end
    else
        Refresh()
    end
end)

local function OnBagsShow()
    if not db().enabled then return end
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    Refresh()
end
local function OnBagsHide()
    local f = BagFrame()
    if not (f and f:IsShown()) then ev:UnregisterEvent("BAG_UPDATE_DELAYED") end
end

local hooked = false
local function HookBags()
    -- Baganator windows (all of them: single and category view)
    if FindBaganator() then
        HookBaganatorWidget()
        for f, done in pairs(bagaFrames) do
            if not done then
                f:HookScript("OnShow", OnBagsShow)
                f:HookScript("OnHide", OnBagsHide)
                bagaFrames[f] = true
            end
        end
        return true
    end
    if hooked then return true end
    local parent = BagFrame()
    if not (parent and parent.HookScript) then return false end
    parent:HookScript("OnShow", OnBagsShow)
    parent:HookScript("OnHide", OnBagsHide)
    hooked = true
    return true
end

function B.Update()
    local on = db().enabled
    SetOverlay(on and db().slotNumbers)
    if on and db().offInRaid then zone:RegisterEvent("PLAYER_ENTERING_WORLD") else zone:UnregisterEvent("PLAYER_ENTERING_WORLD") end
    if not on then
        ev:UnregisterEvent("BAG_UPDATE_DELAYED")
        if card then card:Hide() end
        for _, b in pairs(badges) do b:Hide() end
        RepaintBaganator()
        return
    end
    if _G.Baganator and not next(bagaFrames) then
        -- Baganator makes its windows a moment after login
        local tries = 0
        local t
        t = C_Timer.NewTicker(2, function()
            tries = tries + 1
            HookBags()
            if next(bagaFrames) or tries >= 10 then t:Cancel() end
        end)
    end
    if not HookBags() then
        local tries = 0
        local t
        t = C_Timer.NewTicker(1, function()
            tries = tries + 1
            if HookBags() or tries >= 10 then t:Cancel(); SetOverlay(db().enabled and db().slotNumbers) end
        end)
    end
    local parent = BagFrame()
    if parent and parent:IsShown() then ev:RegisterEvent("BAG_UPDATE_DELAYED") end
    Refresh()
end

function B.Init()
    if db().enabled then B.Update() end
end
