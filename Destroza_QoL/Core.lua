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
        autoSort     = true,  -- press EllesmereUI's Sort button when the bags open
        muteSortSound = true, -- no clean-up sound when sorting (auto or by hand)
    },
    -- Gold Icons (was Destroza_GoldIcons; defaults = the settings it had)
    gold = {
        enabled       = true,
        show          = { vendor = true, auction = true, disenchant = true },
        hideGrey      = true,
        hideSoulbound = false,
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
        tooltipShift  = true,        -- Shift held: whole stack <-> per item (like Naowh's Shift Swaps Stack Prices)
        craftCosts    = true,        -- tooltip: what crafting an item costs and gains (any recipe, needs Naowh)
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
    pullXP = { enabled = true, locked = false, mobs = true, classes = { MAGE = true, PALADIN = true } }, -- XP per Pull / Pulls to level texts (pos = where moved to)
    minimap = { hide = false, minimapPos = 200 },
    page = "general",
    bagsSub = "bags",        -- Bags & Loot sub-tab: "bags" (Loot & Junk) | "gold" (Gold Icons)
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
            keys = { "accept", "role", "loot", "bagworth", "junk", "gold", "rxpMacroGuard", "singleBuy", "ahFavSync", "minimap", "dpsSwap", "bgDeath", "bgRez", "profCd", "pullXP", "summon", "block", "itemNotesTooltip", "duoLoot" },
        }, Destroza_QoLDB)
        -- money settings got an on/off switch: on if a value was set before
        local gold = Destroza_QoLDB.gold
        if gold then
            if gold.minValueOn == nil then gold.minValueOn = (gold.minValue or 0) > 0 end
            if gold.auctionMarginOn == nil then gold.auctionMarginOn = (gold.auctionMargin or 0) > 0 end
        end
        Fill(Destroza_QoLDB, DEFAULTS)
        ns.db = Destroza_QoLDB
        Destroza_QoLCharDB = Destroza_QoLCharDB or {}
        Destroza_QoLCharDB.trash = Destroza_QoLCharDB.trash or {}
        ns.cdb = Destroza_QoLCharDB
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        if ns.InitAutoInvite then ns.InitAutoInvite() end
        if ns.InitAutoRole then ns.InitAutoRole() end
        if ns.Gold then ns.Gold.Init() end
        if ns.FastLoot then ns.FastLoot.Init() end
        if ns.Junk then ns.Junk.Init() end
        if ns.BagWorth then ns.BagWorth.Init() end
        if ns.SingleBuy then ns.SingleBuy.Init() end
        if ns.AHFavorites then ns.AHFavorites.Init() end
        if ns.InitXPReset then ns.InitXPReset() end
        if ns.DPSSwap then ns.DPSSwap.Init() end
        if ns.BGDeathSound then ns.BGDeathSound.Init() end
        if ns.BGRez then ns.BGRez.Init() end
        if ns.Requests then ns.Requests.Init() end
        if ns.DuoLoot then ns.DuoLoot.Init() end
        if ns.Notes then ns.Notes.Init() end
        if ns.BGClassColors then ns.BGClassColors.Init() end
        if ns.ProfCooldowns then ns.ProfCooldowns.Init() end
        if ns.PullXP then ns.PullXP.Init() end
        if ns.CamWatch then ns.CamWatch.Init() end
        if ns.ItemRackSkin then ns.ItemRackSkin.Init() end
        if ns.MoveMatches then ns.MoveMatches.Init() end
        if ns.BaganatorLook then ns.BaganatorLook.Init() end
        if ns.BoHRoute then ns.BoHRoute.Init() end
        if ns.InitMinimap then ns.InitMinimap() end
    end
end)
