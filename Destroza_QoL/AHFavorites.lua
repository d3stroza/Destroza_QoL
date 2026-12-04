-- Account-wide Auction House favorites.
-- Blizzard keeps the AH stars per character on the server. This remembers every star you set or
-- remove (on any character) in the account-wide SavedVariables and applies the list when the
-- Auction House opens. Stars that already exist on a character are learned when they show up in
-- browse results. Removed stars are kept as "false" so they get removed on the other characters too.
local ADDON, ns = ...
local F = {}
ns.AHFavorites = F

local AH = C_AuctionHouse
local applying = false          -- true while we set stars ourselves (the hook ignores those)
local queue, ticker = {}, nil

local function Store()
    Destroza_QoLDB.ahFavs = Destroza_QoLDB.ahFavs or {}
    return Destroza_QoLDB.ahFavs
end

local function On() return ns.db and ns.db.ahFavSync ~= false end

local function KeyString(k)
    if type(k) ~= "table" or not k.itemID then return nil end
    return ("%d:%d:%d:%d"):format(k.itemID, k.itemLevel or 0, k.itemSuffix or 0, k.battlePetSpeciesID or 0)
end

local function ItemKey(s)
    local id, lvl, suf, pet = s:match("^(%d+):(%d+):(%d+):(%d+)$")
    if not id then return nil end
    return { itemID = tonumber(id), itemLevel = tonumber(lvl), itemSuffix = tonumber(suf),
        battlePetSpeciesID = tonumber(pet) }
end

local function Available()
    return AH and AH.SetFavoriteItem and AH.IsFavoriteItem
        and (not AH.FavoritesAreAvailable or AH.FavoritesAreAvailable())
end

-- a few calls at a time so the server does not throttle us
local function Work()
    for _ = 1, 5 do
        local job = table.remove(queue, 1)
        if not job then
            if ticker then ticker:Cancel(); ticker = nil end
            return
        end
        if Available() then
            applying = true
            pcall(AH.SetFavoriteItem, job.key, job.fav)
            applying = false
        end
    end
end

local function Sync(tries)
    if not On() or not AH then return end
    if not Available() then
        tries = (tries or 0) + 1
        if tries <= 5 then C_Timer.After(1, function() Sync(tries) end) end
        return
    end
    wipe(queue)
    for s, fav in pairs(Store()) do
        local key = ItemKey(s)
        if key then
            local ok, isFav = pcall(AH.IsFavoriteItem, key)
            if ok and (isFav and true or false) ~= fav then
                queue[#queue + 1] = { key = key, fav = fav }
            end
        end
    end
    if #queue > 0 and not ticker then ticker = C_Timer.NewTicker(0.2, Work) end
end

-- learn stars this character already has (and the account list does not know yet)
local function Learn(keys)
    if not On() or not Available() then return end
    local store = Store()
    for _, k in ipairs(keys) do
        local s = KeyString(k)
        if s and store[s] == nil then
            local ok, isFav = pcall(AH.IsFavoriteItem, k)
            if ok and isFav then store[s] = true end
        end
    end
end

local function LearnBrowse()
    if not AH.GetBrowseResults then return end
    local ok, results = pcall(AH.GetBrowseResults)
    if not ok or type(results) ~= "table" then return end
    local keys = {}
    for _, r in ipairs(results) do if r.itemKey then keys[#keys + 1] = r.itemKey end end
    Learn(keys)
end

function F.Count()
    local n = 0
    for _, fav in pairs(Store()) do if fav then n = n + 1 end end
    return n
end

function F.Init()
    if not AH or not AH.SetFavoriteItem then return end
    hooksecurefunc(AH, "SetFavoriteItem", function(itemKey, isFavorite)
        if applying or not On() then return end
        local s = KeyString(itemKey)
        if s then Store()[s] = isFavorite and true or false end
    end)
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_SHOW")
    pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_CLOSED")
    pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
    ev:SetScript("OnEvent", function(_, event)
        if event == "AUCTION_HOUSE_SHOW" then
            C_Timer.After(0.5, Sync)
        elseif event == "AUCTION_HOUSE_CLOSED" then
            wipe(queue)
            if ticker then ticker:Cancel(); ticker = nil end
        else
            LearnBrowse()
        end
    end)
end
