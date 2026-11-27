-- Destroza QoL - Buy single listings from Naowh's Shopping List
-- Naowh's "Buy All" only buys items sold by amount (commodities). Items sold
-- as single listings (quest items, pages, gear ...) show "single listings:
-- buy by hand". This puts a small button on exactly those rows:
--   first click  : looks up the cheapest listing ("Buy 5s 20c")
--   next click   : buys it (the game wants one click per purchase)
--   much too dear: more than 50 % over Naowh's last scan -> red, one more click
-- Bought items come off the list like Naowh's own purchases.
-- Nothing runs until the Auction House opens.
local _, ns = ...

local SB = {}
ns.SingleBuy = SB

local WARN = 1.5          -- price / scan price above this: ask once more
local BUY_TIMEOUT = 4
local SEARCH_TIMEOUT = 5
local PRICE_SORT = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }

local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:10:10:1:0|t"
local GOLD, SILVER, COPPER = COIN:format("Gold"), COIN:format("Silver"), COIN:format("Copper")
local function Money(c)
    c = math.floor(c or 0)
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    if g > 0 then return g .. GOLD .. (s > 0 and (" " .. s .. SILVER) or "") end
    if s > 0 then return s .. SILVER .. (k > 0 and (" " .. k .. COPPER) or "") end
    return k .. COPPER
end

local function NF() return _G.NaowhForever end
local function Shop()
    local nf = NF()
    return nf and nf.Professions and nf.Professions.Shopping
end
local function Print(msg) print("|cff0cd29fDestroza QoL:|r " .. msg) end

local panel
local buttons = {}        -- row -> button
local quotes = {}         -- itemID -> { auctionID, price, qty, warn } | false (none listed)
local searching           -- itemID being looked up
local buying              -- { item, auctionID, price, qty, money }
local ev = CreateFrame("Frame")

local function On() return ns.db and ns.db.singleBuy ~= false end

-------------------------------------------------------------------------------
--  Listings
-------------------------------------------------------------------------------
local function ReadResults(item, need)
    local key = C_AuctionHouse.MakeItemKey(item)
    local n = C_AuctionHouse.GetNumItemSearchResults(key) or 0
    if n == 0 then return nil end
    local best
    for i = 1, n do
        local r = C_AuctionHouse.GetItemSearchResultInfo(key, i)
        if r and r.buyoutAmount and r.auctionID and not r.containsOwnerItem then
            local q = r.quantity or 1
            local unit = r.buyoutAmount / q
            -- a listing no bigger than what you still need, cheapest per item
            local fits = q <= math.max(1, need or 1)
            if fits and (not best or unit < best.unit) then
                best = { auctionID = r.auctionID, price = r.buyoutAmount, qty = q, unit = unit }
            end
        end
    end
    if not best then return false end
    local nf = NF()
    local scan = nf and nf.AuctionPrice and nf.AuctionPrice(item)
    best.warn = scan and scan > 0 and best.unit > scan * WARN or false
    return best
end

-------------------------------------------------------------------------------
--  Row buttons
-------------------------------------------------------------------------------
local Paint

local function Search(item)
    if searching then return end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
        return
    end
    searching = item
    C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(item), PRICE_SORT, false)
    C_Timer.After(SEARCH_TIMEOUT, function()
        if searching == item then searching = nil; Paint() end
    end)
    Paint()
end

local function Buy(b)
    local q = quotes[b.item]
    if not q or buying then return end
    if q.warn and not b.sure then
        b.sure = true
        return Paint()
    end
    if GetMoney() < q.price then
        Print("not enough gold.")
        return
    end
    buying = { item = b.item, auctionID = q.auctionID, price = q.price, qty = q.qty, money = GetMoney() }
    quotes[b.item] = nil
    b.sure = nil
    C_AuctionHouse.PlaceBid(q.auctionID, q.price)
    local mine = buying
    C_Timer.After(BUY_TIMEOUT, function()
        if buying == mine then
            buying = nil
            Print("no answer to the purchase - look again before buying more.")
            Paint()
        end
    end)
    Paint()
end

local function Bought()
    local b = buying
    buying = nil
    local shop = Shop()
    if shop and shop.Bought then
        pcall(shop.Bought, b.item, b.qty)
        if shop.Redraw then pcall(shop.Redraw) end
    end
    local name = C_Item.GetItemNameByID(b.item) or ("item " .. b.item)
    Print(("bought %dx %s for %s."):format(b.qty, name, Money(b.price)))
    Paint()
end

local function OnClick(b)
    if not b.item then return end
    local q = quotes[b.item]
    if q then return Buy(b) end
    Search(b.item)
end

local function Button(row)
    local b = buttons[row]
    if b then return b end
    b = ns.W.Button(row, "", 96, 18, OnClick)
    b:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
    b:SetFrameLevel(row:GetFrameLevel() + 5)
    b:Hide()
    buttons[row] = b
    return b
end

local function PaintButton(row, b)
    local item = b.item
    local q = quotes[item]
    local enabled = true
    local text
    if buying and buying.item == item then
        text, enabled = "Buying...", false
    elseif searching == item then
        text, enabled = "Looking...", false
    elseif q == false then
        text, enabled = "|cffff5050none listed|r", true   -- click: look again
    elseif q then
        if q.warn then
            text = b.sure and ("|cffff5050Sure? " .. Money(q.price) .. "|r") or ("|cffff5050Buy " .. Money(q.price) .. "|r")
        else
            text = "Buy " .. Money(q.price)
        end
        if q.qty > 1 then text = q.qty .. "x " .. text end
    else
        text = "Find price"
        enabled = not searching and not buying
    end
    b.text:SetText(text)
    b:SetEnabled(enabled)
    b:SetAlpha(enabled and 1 or 0.6)
end

-- Called whenever Naowh writes a row's note: show our button only on
-- "buy by hand" rows, and hide Naowh's note behind it.
local function UpdateRow(row, text)
    local b = Button(row)
    local single = On() and row.item and type(text) == "string" and text:find("buy by hand", 1, true)
    if not single then
        b:Hide(); b.item = nil
        row.note:SetAlpha(1)
        return
    end
    if b.item ~= row.item then b.item, b.sure = row.item, nil end
    b.need = row.qty
    row.note:SetAlpha(0)
    -- Naowh's own price check may already have the listings
    if quotes[b.item] == nil then
        local q = ReadResults(b.item, b.need)
        if q ~= nil then quotes[b.item] = q end
    end
    PaintButton(row, b)
    b:Show()
end

function Paint()
    for row, b in pairs(buttons) do
        if b:IsShown() and b.item then PaintButton(row, b) end
    end
end

-------------------------------------------------------------------------------
--  Finding Naowh's Shopping List box (it has no global name)
-------------------------------------------------------------------------------
local function FindPanel()
    for _, f in ipairs({ UIParent:GetChildren() }) do
        if f.rows and f.primary and f.skip and f.title and f.title.GetText
            and f.title:GetText() == "Shopping List" and type(f.rows) == "table" then
            return f
        end
    end
end

local function Attach()
    if panel then return true end
    panel = FindPanel()
    if not panel then return false end
    for _, row in ipairs(panel.rows) do
        if row.note and row.remove then
            hooksecurefunc(row.note, "SetText", function(_, text) UpdateRow(row, text) end)
            UpdateRow(row, row.note:GetText())
        end
    end
    return true
end

-------------------------------------------------------------------------------
--  Events (only while the Auction House is open)
-------------------------------------------------------------------------------
local AH_EVENTS = { "ITEM_SEARCH_RESULTS_UPDATED", "PLAYER_MONEY", "AUCTION_HOUSE_SHOW_ERROR" }

ev:SetScript("OnEvent", function(_, event, a)
    if event == "AUCTION_HOUSE_SHOW" then
        if not On() then return end
        for _, e in ipairs(AH_EVENTS) do pcall(ev.RegisterEvent, ev, e) end
        local tries = 0
        local function Try()
            tries = tries + 1
            if not Attach() and tries < 6 then C_Timer.After(1, Try) end
        end
        C_Timer.After(0.6, Try)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        for _, e in ipairs(AH_EVENTS) do pcall(ev.UnregisterEvent, ev, e) end
        wipe(quotes); searching, buying = nil, nil
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        local id = type(a) == "table" and a.itemID
        if not id then return end
        -- any search for this item (ours or Naowh's) refreshes its price
        local need
        for _, b in pairs(buttons) do if b.item == id then need = b.need end end
        if not need then return end
        local q = ReadResults(id, need)
        if q ~= nil or searching == id then quotes[id] = q or false end
        if searching == id then searching = nil end
        Paint()
    elseif event == "PLAYER_MONEY" then
        if buying and GetMoney() <= buying.money - buying.price + 1 then Bought() end
    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
        if buying then
            buying = nil
            Print("the purchase failed - the listing may be gone. Look up the price again.")
            Paint()
        end
    end
end)

function SB.Init()
    pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_SHOW")
    pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_CLOSED")
end

function SB.Refresh()
    if not panel then return end
    for _, row in ipairs(panel.rows) do
        if row.note then UpdateRow(row, row.note:GetText()) end
    end
end
