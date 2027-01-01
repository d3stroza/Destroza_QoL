-- Destroza QoL - Core: saved variables and startup
local ADDON, ns = ...

ns.PREFIX = "|cffffd200Destroza QoL:|r "

local DEFAULTS = {
    -- Accept group invites automatically (like Leatrix Plus)
    accept = {
        enabled = true,
        friends = true,   -- character friend list
        bnet    = true,   -- Battle.net friends
        guild   = true,   -- guild members
        notify  = true,
    },
    role = {
        enabled      = true,
        backToDamage = true,   -- not Protection -> Damage
        notify       = true,
    },
    -- Fast Loot (like SpeedyAutoLoot)
    loot = {
        enabled        = true,
        interval       = 33,     -- ms between two loot slots (0 = all at once)
        alwaysAutoLoot = false,  -- turn on the game's Auto Loot on every character
        fishingSound   = true,   -- reel-in sound when fishing loot opens
        fullSound      = false,  -- sound when the bags are full while looting
        fullSoundID    = 139,
    },
    -- Bag Worth (own version of Naowh's)
    bagworth = {
        enabled     = true,
        slotNumbers = true,   -- square rank numbers on the items' bag slots
        top         = 5,      -- items listed on the card (1-10)
        offInRaid   = true,   -- nothing shown inside raid instances
    },
    -- Junk Bridge (was Destroza_JunkBridge)
    junk = {
        enabled      = true,  -- Naowh junk -> EllesmereUI Junk category
        includeRules = true,  -- also Naowh's "Junk by rule" (Can't wear, Outlevelled)
        trash        = true,  -- own Trash marks (middle-click), per character
        splitKeys    = true,  -- Alt-click = Junk/Trash, Ctrl-click = Bank, again = unmark (off: Naowh's cycle)
        markMode     = "click", -- "click": Alt/Ctrl-click (+ middle-click Trash); "keys": hotkeys over the hovered item
        -- keyTrash, keyBank: the hotkeys (e.g. "DELETE", "INSERT"), unset by default
        autoSort     = true,  -- press EllesmereUI's Sort button when the bags open
        muteSortSound = true, -- no clean-up sound when sorting (auto or by hand)
    },
    -- Gold Icons (was Destroza_GoldIcons; defaults = the settings it had)
    gold = {
        enabled       = true,
        show          = { vendor = true, auction = true, disenchant = true },
        hideGrey      = true,
        hideSoulbound = false,
        noAuctionGreenBoE = false,   -- green BoE gear: never Auction House (best of Vendor / Disenchant)
        deSkill       = "bound",     -- "bound", "always", "never"
        minValueOn    = false,
        minValue      = 0,           -- copper
        auctionMarginOn = false,
        auctionMargin = 0,           -- copper the AH must beat a vendor by
        marginMode    = "item",      -- "item" or "stack" (a full stack)
        showOnSlots   = false,
        slotsOnlyDisenchant = false, -- bag slots: only Disenchant icons
        slotsEnchanterOnly  = false, -- bag slots: only on characters with Enchanting
        corner        = "TOPLEFT",
        size          = 16,
        tooltipMode   = "bottomline", -- "off", "topleft", "topright", "bottomline", "bottomright"
        tooltipSize   = 16,
        tooltipSpacer = true,
        tooltipAge    = true,        -- "Last scan 11m ago" under the line (auction prices)
        tooltipValue  = "stack",     -- "stack", "each", "both"
        tooltipShift  = true,        -- (before v1.40: on/off of the Shift swap - see shiftValue)
        shiftValue    = "both",      -- Shift held on the value line: "off", "swap" (stack <-> per item), "both"
        craftCosts    = true,        -- tooltip: what crafting an item costs and gains (any recipe, needs Naowh)
        craftMats     = true,        -- craft costs: one line per reagent (count, cost, in bags)
        craftCostsKey = "always",    -- craft costs shown "always" or only while "shift" / "ctrl" / "alt" is held
        categoryMode  = "view",      -- "off", "view", "inline"
    },
    rxpMacroGuard = true,    -- RestedXP: no duplicate RXPTargeting macro after login
    singleBuy = true,        -- Buy buttons for single listings on Naowh's Shopping List
    ahFavSync = true,        -- AH favorites (stars) shared by all characters of the account
    dpsSwap = { enabled = true }, -- EllesmereUI damage meter: Current in combat, Overall out of it
    bgDeath = { mute = true, classColors = true },    -- EllesmereUI group death sound: silent in battlegrounds
    bgRez = { enabled = false, notify = true, release = false }, -- battlegrounds: accept resurrections and the spirit healer automatically; release on death
    summon = { enabled = false, onlyKnown = true, notify = true }, -- accept summons (only from friends, guild, group)
    block = { duels = false, party = false, guild = false, notify = true }, -- decline requests from strangers
    duoLoot = { enabled = false, names = {}, notify = true }, -- Free for All while the group is just your duo pair
    -- Notes (account data, not part of the settings profiles)
    notes = { text = {}, chars = {}, hidden = {}, view = "lists" },
    itemNotes = {},              -- [itemID] = { text = "...", color = "ffd200", name = "...", icon = id }
    itemNotesTooltip = true,     -- show item notes in item tooltips
    profCd = { hide = {} },       -- Naowh profession cooldowns: characters never shown
    moveMatches = true,   -- bank/mail: move bag items matching the bag search
    itemRackSkin = true,  -- ItemRack in the EllesmereUI look
    baga = { font = "Skin default", outline = "Outline", border = 0 }, -- Baganator: slot text font, quality border px (0 = skin)
    camWatch = { enabled = true, log = {} }, -- camera detective: who blocked right-click turning
    campfireHide = { maxLevel = true }, -- Naowh's Campfire reminder hidden on max-level characters
    glimmerCombat = { enabled = false }, -- Naowh's Glimmer also in combat (open world only)
    dbmIconZoom = true,   -- DBM timer bar icons zoomed in (TexCoord 0.08)
    gearScore = { enabled = true }, -- GearScore beside EllesmereUI's average item level (character sheet, inspect)
    mountGear = { enabled = false, mountSet = "Mounted", desertSet = "Desert" }, -- ItemRack: mount set while riding, desert set in Desert zones
    pullXP = { enabled = true, locked = false, mobs = true, classes = { MAGE = true, PALADIN = true } }, -- XP per Pull / Pulls to level texts (pos = where moved to)
    minimap = { hide = false, minimapPos = 200 },
    page = "general",
    bagsSub = "bags",        -- unused since v1.38 (Bags & Loot is one page)
}

local function Fill(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            Fill(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

function ns.Print(msg) print(ns.PREFIX .. msg) end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        Destroza_QoLDB = Destroza_QoLDB or {}
        -- account-wide settings profiles (Myslot strings etc. stay account data)
        DestrozaProfiles.Init({
            id = "qol", title = "Destroza QoL", addon = ADDON,
            keys = { "accept", "role", "loot", "bagworth", "junk", "gold", "rxpMacroGuard", "singleBuy", "ahFavSync", "minimap", "dpsSwap", "bgDeath", "bgRez", "profCd", "pullXP", "summon", "block", "itemNotesTooltip", "duoLoot", "campfireHide", "glimmerCombat", "dbmIconZoom", "mountGear", "gearScore" },
        }, Destroza_QoLDB)
        -- money settings got an on/off switch: on if a value was set before
        local gold = Destroza_QoLDB.gold
        if gold then
            if gold.minValueOn == nil then gold.minValueOn = (gold.minValue or 0) > 0 end
            if gold.auctionMarginOn == nil then gold.auctionMarginOn = (gold.auctionMargin or 0) > 0 end
            -- v1.40: the Shift switch became a choice; switched off stays off
            if gold.shiftValue == nil and gold.tooltipShift == false then gold.shiftValue = "off" end
        end
        Fill(Destroza_QoLDB, DEFAULTS)
        ns.db = Destroza_QoLDB
        Destroza_QoLCharDB = Destroza_QoLCharDB or {}
        Destroza_QoLCharDB.trash = Destroza_QoLCharDB.trash or {}
        ns.cdb = Destroza_QoLCharDB
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        -- Every module starts on its own: one that fails can't stop the rest
        -- (the minimap button, marking ...). Its error goes to the chat.
        local function Start(name, fn)
            if not fn then
                print("|cffffd200Destroza QoL:|r " .. name .. " is missing - a file of the addon failed to load (see the Lua error).")
                return
            end
            local ok, err = xpcall(fn, function(e) return debugstack and (tostring(e) .. "\n" .. debugstack(2, 6, 0)) or tostring(e) end)
            if not ok then
                print("|cffffd200Destroza QoL:|r " .. name .. " could not start - please send this to the author:")
                print("|cffff5555" .. tostring(err):gsub("\n", " | ") .. "|r")
                if geterrorhandler then pcall(geterrorhandler(), err) end
            end
        end
        Start("InitAutoInvite", ns.InitAutoInvite)
        Start("InitAutoRole", ns.InitAutoRole)
        Start("Gold.Init", ns.Gold and ns.Gold.Init)
        Start("FastLoot.Init", ns.FastLoot and ns.FastLoot.Init)
        Start("Junk.Init", ns.Junk and ns.Junk.Init)
        Start("BagWorth.Init", ns.BagWorth and ns.BagWorth.Init)
        Start("SingleBuy.Init", ns.SingleBuy and ns.SingleBuy.Init)
        Start("AHFavorites.Init", ns.AHFavorites and ns.AHFavorites.Init)
        Start("InitXPReset", ns.InitXPReset)
        Start("DPSSwap.Init", ns.DPSSwap and ns.DPSSwap.Init)
        Start("BGDeathSound.Init", ns.BGDeathSound and ns.BGDeathSound.Init)
        Start("BGRez.Init", ns.BGRez and ns.BGRez.Init)
        Start("Requests.Init", ns.Requests and ns.Requests.Init)
        Start("DuoLoot.Init", ns.DuoLoot and ns.DuoLoot.Init)
        Start("Notes.Init", ns.Notes and ns.Notes.Init)
        Start("BGClassColors.Init", ns.BGClassColors and ns.BGClassColors.Init)
        Start("ProfCooldowns.Init", ns.ProfCooldowns and ns.ProfCooldowns.Init)
        Start("PullXP.Init", ns.PullXP and ns.PullXP.Init)
        Start("CamWatch.Init", ns.CamWatch and ns.CamWatch.Init)
        Start("ItemRackSkin.Init", ns.ItemRackSkin and ns.ItemRackSkin.Init)
        Start("MoveMatches.Init", ns.MoveMatches and ns.MoveMatches.Init)
        Start("BaganatorLook.Init", ns.BaganatorLook and ns.BaganatorLook.Init)
        Start("BoHRoute.Init", ns.BoHRoute and ns.BoHRoute.Init)
        Start("CampfireHide.Init", ns.CampfireHide and ns.CampfireHide.Init)
        Start("GlimmerCombat.Init", ns.GlimmerCombat and ns.GlimmerCombat.Init)
        Start("DBMIconZoom.Init", ns.DBMIconZoom and ns.DBMIconZoom.Init)
        Start("MountGear.Init", ns.MountGear and ns.MountGear.Init)
        Start("GearScore.Init", ns.GearScore and ns.GearScore.Init)
        Start("InitMinimap", ns.InitMinimap)
    end
end)
