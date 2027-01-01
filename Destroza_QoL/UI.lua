-- Destroza QoL - main window (EllesmereUI look): General | Auto | Bags & Loot (one scrolling page: Loot & Junk, Gold Icons) | Bars & Binds | Character Setup | Notes | Profiles
local _, ns = ...
local W = ns.W

local WIN_W, WIN_H = 940, 650
local frame
local pages, tabs = {}, {}

ns.pageBuilders = ns.pageBuilders or {}

local function PaintTabs()
    local r, g, b = W.Accent()
    for key, t in pairs(tabs) do
        local on = ns.db.page == key
        t.text:SetTextColor(1, 1, 1, on and 1 or 0.6)
        t.under:SetColorTexture(r, g, b, 1)
        t.under:SetShown(on)
    end
end

local searchBox, results
local function ShowPage()
    if ns.db.page == "gold" then ns.db.page = "bags" end   -- Gold Icons is part of Bags & Loot now
    for key, p in pairs(pages) do
        local on = ns.db.page == key
        p:SetShown(on)
        if on and p.Refresh then p:Refresh() end
    end
    PaintTabs()
end
ns.ShowPage = ShowPage

-------------------------------------------------------------------------------
-- Shared two-column layout for the General and Auto pages: the page scrolls,
-- each column is a Flow (sub-options close up while their option is off).
-------------------------------------------------------------------------------
local function Columns(page)
    local checks = {}
    local content = W.ScrollPage(page)
    local col1 = CreateFrame("Frame", nil, content)
    col1:SetPoint("TOPLEFT", 8, -8)
    col1:SetWidth(452)
    W.Skin(col1, 0.25, 0.06, 0, 0, 0)
    local col2 = CreateFrame("Frame", nil, content)
    col2:SetPoint("TOPLEFT", col1, "TOPRIGHT", 8, 0)
    col2:SetPoint("RIGHT", content, "RIGHT", -8, 0)
    W.Skin(col2, 0.25, 0.06, 0, 0, 0)
    local flows = {}

    local function Layout(parent)
        local F = W.Flow(parent, { pad = 12, top = -10 })
        flows[#flows + 1] = F
        local L = { F = F }
        function L.Head(text) F:Head(text, 6) end
        function L.Check(label, get, set, tip, indent, opts)
            local c = W.Check(parent, label, get, function(v) set(v); page:Refresh() end, tip)
            F:Add(c, 21, indent, { sub = (indent or 0) > 0, when = opts and opts.when })
            checks[#checks + 1] = c
            return c
        end
        function L.LockCheck(label, get, set, tip, indent)
            local c = W.LockCheck(parent, label, get, function(v) set(v); page:Refresh() end, tip)
            F:Add(c, 21, indent, { sub = (indent or 0) > 0 })
            checks[#checks + 1] = c
            return c
        end
        -- any frame or font string as a row (o: stretch, when, sub)
        function L.Row(f, h, indent, o) return F:Add(f, h, indent, o) end
        function L.Space(h) F:Space(h) end
        return L
    end

    local L1, L2 = Layout(col1), Layout(col2)
    function page:Relayout()
        page.FitContent()
        local h = math.max(L1.F:Relayout(), L2.F:Relayout(), (page.ViewHeight() or 0) - 16)
        col1:SetHeight(h); col2:SetHeight(h)
        content:SetHeight(h + 16)
    end
    page:HookScript("OnSizeChanged", function() page:Relayout() end)
    return col1, col2, L1, L2, checks
end

-------------------------------------------------------------------------------
-- General page: group death sound, RestedXP, AH, profession cooldowns,
-- routes, XP per Pull, minimap button
-------------------------------------------------------------------------------
local function BuildGeneral(page)
    local col1, col2, L1, L2, checks = Columns(page)
    local PaintProfCd

    L1.Head("Group Deaths (EllesmereUI)")
    L1.Check("No death sound in battlegrounds", function() return ns.db.bgDeath.mute end,
        function(v) ns.db.bgDeath.mute = v end,
        "EllesmereUI's Announce Group Deaths plays its sound for every raid member who dies - in a battleground "
        .. "that is your whole side. On: no sound inside battlegrounds. Dungeons and raids keep the sound, the "
        .. "on-screen alert stays everywhere.")
    L1.Space(10)
    L1.Head("RestedXP")
    L1.Check("No duplicate target macro after login", function() return ns.db.rxpMacroGuard end,
        function(v) ns.db.rxpMacroGuard = v end,
        "Right after login the game has not loaded your macros yet. RestedXP then can't find its RXPTargeting macro "
        .. "and creates a second one. This holds RestedXP's macro updates back until the macros are loaded.")
    L1.Space(10)
    L1.Head("Auction House")
    L1.Check("Buy single listings from Naowh's Shopping List", function() return ns.db.singleBuy end,
        function(v) ns.db.singleBuy = v; if ns.SingleBuy then ns.SingleBuy.Refresh() end end,
        "Naowh's Buy All only buys items sold by amount. Rows that say \"single listings: buy by hand\" get a "
        .. "button instead: first click finds the cheapest listing, the next click buys it. More than 50 % above "
        .. "Naowh's last scan: shown in red and it asks once more.")
    L1.Check("Share Auction House favorites across characters", function() return ns.db.ahFavSync ~= false end,
        function(v) ns.db.ahFavSync = v end,
        "Blizzard saves the AH stars per character. With this on, every star you set or remove is remembered "
        .. "for the whole account and set on the character you are on when the Auction House opens. "
        .. "Stars a character already had are picked up once they show in a search or the Favorites list.")
    L1.Space(10)
    L1.Head("Profession Cooldowns (Naowh)")
    local pcInfo = W.Text(col1, 11, 0.6)
    pcInfo:SetJustifyH("LEFT")
    pcInfo:SetText("Never show the cooldowns of these characters:")
    L1.Row(pcInfo, 20)
    local pcBox = CreateFrame("Frame", nil, col1)
    local pcEmpty = W.Text(pcBox, 11, 0.45)
    pcEmpty:SetPoint("TOPLEFT", 16, 0)
    pcEmpty:SetPoint("RIGHT", 0, 0)
    pcEmpty:SetJustifyH("LEFT")
    pcEmpty:SetWordWrap(true)
    pcEmpty:SetText("No character with a profession cooldown yet. Naowh records one when you log in on it "
        .. "with Profession Cooldown Reminders on.")
    local pcRows, pcCount = {}, 0
    L1.Row(pcBox, function() return pcCount == 0 and 34 or pcCount * 21 end)
    PaintProfCd = function()
        local chars = ns.ProfCooldowns and ns.ProfCooldowns.Characters() or {}
        pcEmpty:SetShown(#chars == 0)
        pcCount = #chars
        for i, c in ipairs(chars) do
            local row = pcRows[i]
            if not row then
                local slot = { key = c.key }
                row = W.Check(pcBox, "", function() return ns.db.profCd.hide[slot.key] and true or false end,
                    function(v) ns.db.profCd.hide[slot.key] = v or nil end,
                    "Hidden from Naowh's Profession Cooldown Reminders on every character, this one included. "
                    .. "Nothing in Naowh's settings changes.")
                row:SetPoint("TOPLEFT", 16, -(i - 1) * 21)
                row:SetPoint("RIGHT", 0, 0)
                row.label = select(1, row:GetRegions())
                row.slot = slot
                pcRows[i] = row
            end
            row.slot.key = c.key
            local who, realm = c.key:match("^(.-)%-(.+)$")
            row.label:SetText((who or c.name) .. (realm and ("  |cff808080" .. realm .. "|r") or ""))
            row:Show()
            row:Update()
        end
        for i = #chars + 1, #pcRows do pcRows[i]:Hide() end
    end

    L1.Space(10)
    L1.Head("Campfire (Naowh)")
    L1.Check("Hide at max level", function() return ns.db.campfireHide.maxLevel end,
        function(v) ns.db.campfireHide.maxLevel = v; if ns.CampfireHide then ns.CampfireHide.Update() end end,
        "Naowh's Campfire reminder (camp icon or bar) and the Camp Nearby alert are hidden on characters at max level - "
        .. "rested XP is no use there. Characters below max level keep them as Naowh's settings say. "
        .. "Nothing in Naowh's settings changes; while Naowh's HUD Editor is unlocked they stay visible to move them.")

    L1.Space(10)
    L1.Head("Glimmer (Naowh)")
    L1.Check("Glimmer in combat (open world)", function() return ns.db.glimmerCombat.enabled end,
        function(v) ns.db.glimmerCombat.enabled = v; if ns.GlimmerCombat then ns.GlimmerCombat.Update() end end,
        "Naowh's Glimmer always stops in combat. With this it keeps lighting up herbs, ore, chests and so on while you "
        .. "fight, with the effects and colors you set in Naowh. Not in dungeons, raids and battlegrounds. In combat, "
        .. "NPCs and objects you could interact with can show a nameplate even if Glimmer does not light them. "
        .. "Switched on during a fight it starts with the next one.")
        :SetActiveWhen(function() return ns.GlimmerCombat and ns.GlimmerCombat.Available() end,
            "Inactive: Naowh Forever's QoL module (Glimmer) is not loaded.")

    L1.Space(10)
    L1.Head("Deadly Boss Mods")
    L1.Check("Zoom timer bar icons", function() return ns.db.dbmIconZoom ~= false end,
        function(v) ns.db.dbmIconZoom = v; if ns.DBMIconZoom then ns.DBMIconZoom.Update() end end,
        "The spell icons on DBM's timer bars are zoomed in like every other icon of your UI - "
        .. "the Blizzard border is cut off. DBM has no option for this; nothing in DBM's settings changes.")

    L1.Space(10)
    L1.Head("GearScore")
    L1.Check("Show GearScore beside the item level", function() return ns.db.gearScore.enabled end,
        function(v) ns.db.gearScore.enabled = v; if ns.GearScore then ns.GearScore.Update() end end,
        "Adds the GearScore to EllesmereUI's average item level on the character sheet and in the inspect window "
        .. "(e.g. \"61.63  ·  GS 812\"). Same formula as GearScoreLite, TacoTip and GearScore Forever, so it matches "
        .. "what other players see. Hover the number on the character sheet for the score of every slot. "
        .. "Needs EllesmereUI's Show Average Item Level.")
        :SetActiveWhen(function() return ns.GearScore and ns.GearScore.Available() end,
            "Inactive: EllesmereUI's Blizzard skin (EllesmereUIBlizzardSkin) is not loaded.")

    L2.Head("Routes")
    local boh = W.Button(col2, "Blood of Heroes route", 180, 22, function()
        if ns.BoHRoute then ns.BoHRoute.Toggle() end
    end, "A small window that leads you along every Blood of Heroes spawn in the Plaguelands with the map waypoint.")
    L2.Row(boh, 28, 0, { stretch = false })
    L2.Space(10)
    L2.Head("XP per Pull (AoE grinding)")
    local pxOn = function() return ns.db.pullXP.enabled end
    L2.Check("Show XP per Pull and Pulls to level", function() return ns.db.pullXP.enabled end,
        function(v) ns.db.pullXP.enabled = v; if ns.PullXP then ns.PullXP.Update() end end,
        "Two texts without background: the average XP of your last 5 pulls (combat start to combat end) "
        .. "and how many such pulls are left to the next level. Hidden at max level. Only for the classes ticked below.")
    L2.LockCheck("Lock position", function() return ns.db.pullXP.locked end,
        function(v) ns.db.pullXP.locked = v and true or false; if ns.PullXP then ns.PullXP.ApplyLock() end end,
        "Locked: clicks go through the texts; hovering them shows a lock to unlock. Unlocked: a faint frame with an open lock shows around the texts and you can drag them; click the lock to lock.", 16)
        :SetActiveWhen(pxOn, "Inactive: XP per Pull is off.")
    L2.Check("Show Mobs to level", function() return ns.db.pullXP.mobs end,
        function(v) ns.db.pullXP.mobs = v; if ns.PullXP then ns.PullXP.Paint() end end,
        "A third line: how many mobs are left to the next level, from the average XP of your last "
        .. "20 killed mobs (quest XP does not count).", 16)
        :SetActiveWhen(pxOn, "Inactive: XP per Pull is off.")
    local pxBtns = CreateFrame("Frame", nil, col2)
    pxBtns:SetHeight(22)
    local pxReset = W.Button(pxBtns, "Reset pulls", 90, 22, function()
        if ns.PullXP then ns.PullXP.ResetPulls() end
    end, "Forget the recorded pulls and mobs, e.g. after switching to another spot.")
    pxReset:SetPoint("TOPLEFT", 0, 0)
    local pxPos = W.Button(pxBtns, "Reset position", 100, 22, function()
        if ns.PullXP then ns.PullXP.ResetPos() end
    end, "Back under EllesmereUI's XP bar.")
    pxPos:SetPoint("LEFT", pxReset, "RIGHT", 6, 0)
    L2.Row(pxBtns, 28, 16, { when = pxOn })
    -- classes it shows for (Mage and Paladin by default: the AoE grinders)
    local clsLabel = W.Text(col2, 11, 0.6)
    clsLabel:SetText("Show for these classes:")
    L2.Row(clsLabel, 18, 16, { when = pxOn })
    local clsBox = CreateFrame("Frame", nil, col2)
    local CLASSES = { "MAGE", "PALADIN", "WARRIOR", "PRIEST", "WARLOCK", "HUNTER", "ROGUE", "DRUID", "SHAMAN" }
    for i, cls in ipairs(CLASSES) do
        local name = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or (cls:sub(1, 1) .. cls:sub(2):lower())
        local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        if cc then name = ("|cff%02x%02x%02x%s|r"):format(cc.r * 255, cc.g * 255, cc.b * 255, name) end
        local c = W.Check(clsBox, name, function() return ns.db.pullXP.classes[cls] and true or false end,
            function(v) ns.db.pullXP.classes[cls] = v and true or false; if ns.PullXP then ns.PullXP.Update() end end,
            "XP per Pull shows on characters of this class.")
        local colI, rowI = (i - 1) % 3, math.floor((i - 1) / 3)
        c:SetPoint("TOPLEFT", colI * 140, -rowI * 22)
        c:SetWidth(124)
        checks[#checks + 1] = c
    end
    L2.Row(clsBox, 3 * 22 + 4, 16, { when = pxOn })
    for _, c in ipairs(checks) do
        if c:GetParent() == clsBox then c.flowRow = clsBox.flowRow; c.flow = clsBox.flow end
    end
    L2.Space(10)
    L2.Head("Bags")
    L2.Check("Move search matches", function() return ns.db.moveMatches end,
        function(v) ns.db.moveMatches = v and true or false; if ns.MoveMatches then ns.MoveMatches.Apply() end end,
        "At the bank or the mailbox's Send tab: type into the EllesmereUI bag search and a button above the bags moves every matching bag item into the bank, or attaches it to the mail (unbound items, up to 12). EllesmereUI Bags only - Baganator has its own Transfer button for this.")
    L2.Space(10)
    L2.Head("Skins")
    L2.Check("ItemRack in EllesmereUI look", function() return ns.db.itemRackSkin end,
        function(v) ns.db.itemRackSkin = v and true or false end,
        "Options window, popout menus and slot buttons of ItemRack in the EllesmereUI style (via EllesmereUI's skinning API). Takes effect after /reload.")
    L2.Space(10)
    L2.Head("Camera")
    L2.Check("Camera detective", function() return ns.db.camWatch.enabled end,
        function(v) ns.db.camWatch.enabled = v; if ns.CamWatch then ns.CamWatch.Apply() end end,
        "You hold the right mouse button and drag, but the camera does not turn: the chat then names the frame that had the mouse - with its addon and file. Nothing runs until you press the right mouse button.")
    L2.Space(10)
    L2.Head("Minimap")
    L2.Check("Hide minimap button", function() return ns.db.minimap.hide end,
        function(v) ns.db.minimap.hide = v; ns.UpdateMinimapButton() end,
        "Show it again: /run Destroza_QoLDB.minimap.hide=false ReloadUI()")

    function page:Refresh()
        for _, c in ipairs(checks) do c:Update() end
        PaintProfCd()
        page:Relayout()
    end
end
ns.pageBuilders.general = BuildGeneral

-------------------------------------------------------------------------------
-- Auto page: everything the addon does by itself - group invites, role,
-- battleground resurrection, damage meter switching
-------------------------------------------------------------------------------
local function BuildAuto(page)
    local col1, col2, L1, L2, checks = Columns(page)
    local g, s

    L1.Head("Accept Group Invites")
    local acc = function(k) return function() return ns.db.accept[k] end, function(v) ns.db.accept[k] = v; ns.UpdateAutoAccept() end end
    g, s = acc("enabled")
    L1.Check("Accept invites automatically from ...", g, s, "Only while you are not in a group and not queued in the Dungeon Finder, so you never leave a group by accident.")
    local accChecks = {}
    g, s = acc("friends"); accChecks[#accChecks + 1] = L1.Check("Friends", g, s, "Invites from people on your friends list.", 16)
    g, s = acc("bnet"); accChecks[#accChecks + 1] = L1.Check("Battle.net friends", g, s, "Invites from your Battle.net friends, on any of their characters.", 16)
    g, s = acc("guild"); accChecks[#accChecks + 1] = L1.Check("Guild members", g, s, "Invites from members of your guild.", 16)
    g, s = acc("notify"); accChecks[#accChecks + 1] = L1.Check("Chat message when accepted", g, s, "A short line in chat saying whose invite was accepted.", 16)
    for _, c in ipairs(accChecks) do
        c:SetActiveWhen(function() return ns.db.accept.enabled end, "Inactive: Accept invites automatically is off.")
    end
    L1.Space(10)
    L1.Head("Battlegrounds")
    L1.Check("Accept resurrection automatically", function() return ns.db.bgRez.enabled end,
        function(v) ns.db.bgRez.enabled = v; if ns.BGRez then ns.BGRez.Update() end end,
        "Only inside battlegrounds: a resurrection from another player is accepted at once, and as a ghost "
        .. "next to the spirit healer you join its next area resurrection without clicking. Outside "
        .. "battlegrounds nothing changes.")
    local rezNotify = L1.Check("Chat message when accepted", function() return ns.db.bgRez.notify end,
        function(v) ns.db.bgRez.notify = v end, "A short line in chat when a resurrection was accepted for you.", 16)
    rezNotify:SetActiveWhen(function() return ns.db.bgRez.enabled end, "Inactive: Accept resurrection automatically is off.")
    L1.Check("Release your spirit automatically", function() return ns.db.bgRez.release end,
        function(v) ns.db.bgRez.release = v; if ns.Requests then ns.Requests.Update() end end,
        "Only inside battlegrounds: when you die, your spirit is released at once (like Leatrix Plus). "
        .. "Not with a Soulstone or Reincarnation - you choose those yourself.")
    L1.Check("Class colors on enemy nameplates", function() return ns.db.bgDeath.classColors end,
        function(v) ns.db.bgDeath.classColors = v; if ns.BGClassColors then ns.BGClassColors.Update() end end,
        "In battlegrounds and arenas EllesmereUI's threat colors (Show Threat Colors) are switched off, so enemy "
        .. "players keep their class color instead of turning red when they fight you. Leaving switches them back "
        .. "on; your EllesmereUI setting itself is not changed.")
    L1.Space(10)
    L1.Head("Duo FFA")
    local duoOn = function() return ns.db.duoLoot.enabled end
    local dl = function(k) return function() return ns.db.duoLoot[k] end, function(v) ns.db.duoLoot[k] = v; if ns.DuoLoot then ns.DuoLoot.Update() end end end
    g, s = dl("enabled")
    L1.Check("FFA with my duo partner", g, s,
        "While the group is exactly your duo pair and you lead it, loot is set to Free for All. When a third player "
        .. "joins, the loot method from before comes back. Only the leader can change loot, so set the pair up on the "
        .. "character (or both accounts) that leads.")
    local pairInfo = W.Text(col1, 11, 0.6)
    L1.Row(pairInfo, 20, 16, { when = duoOn })
    local pairBtn = W.Button(col1, "Use current group as duo", 190, 22, function()
        if ns.DuoLoot then ns.DuoLoot.UseCurrentGroup() end
        page:Refresh()
    end, "Group up with just your duo partner, then click: you and your partner become the duo pair.")
    L1.Row(pairBtn, 26, 16, { stretch = false, when = duoOn })
    g, s = dl("notify")
    local duoNotify = L1.Check("Chat message when switched", g, s, "A short line in chat when the loot method is changed.", 16)
    duoNotify:SetActiveWhen(duoOn, "Inactive: FFA with my duo partner is off.")

    L2.Head("Auto Role (Warrior)")
    local rl = function(k) return function() return ns.db.role[k] end, function(v) ns.db.role[k] = v; ns.UpdateAutoRole() end end
    g, s = rl("enabled")
    L2.Check("Tank role while specced Protection", g, s, "Most talent points in Protection: role Tank - your group role and your Group Finder roles. Checked on login, on joining a group and when your talents change.")
    g, s = rl("backToDamage"); L2.Check("Otherwise set role to Damage", g, s, "Arms or Fury: role back to Damage. Off: left as it is.", 16)
        :SetActiveWhen(function() return ns.db.role.enabled end, "Inactive: Tank role while specced Protection is off.")
    g, s = rl("notify"); L2.Check("Chat message when the role changes", g, s, "A short line in chat when your role was changed.", 16)
        :SetActiveWhen(function() return ns.db.role.enabled end, "Inactive: Tank role while specced Protection is off.")
    L2.Space(10)
    L2.Head("Summons")
    local sm = function(k) return function() return ns.db.summon[k] end, function(v) ns.db.summon[k] = v; if ns.Requests then ns.Requests.Update() end end end
    g, s = sm("enabled")
    L2.Check("Accept summons automatically", g, s, "A summon (warlock or meeting stone) is accepted at once. In combat it waits until the fight ends.")
    g, s = sm("onlyKnown")
    L2.Check("Only from friends, guild and group", g, s, "Summons from anyone else keep the normal popup.", 16)
        :SetActiveWhen(function() return ns.db.summon.enabled end, "Inactive: Accept summons automatically is off.")
    g, s = sm("notify")
    L2.Check("Chat message when accepted", g, s, "A short line in chat with who summoned you and where to.", 16)
        :SetActiveWhen(function() return ns.db.summon.enabled end, "Inactive: Accept summons automatically is off.")
    L2.Space(10)
    L2.Head("Block Requests From Strangers")
    local bl = function(k) return function() return ns.db.block[k] end, function(v) ns.db.block[k] = v; if ns.Requests then ns.Requests.Update() end end end
    g, s = bl("duels"); L2.Check("Decline duels", g, s, "Duel requests from anyone who is not a friend, Battle.net friend, guild or group member are declined.")
    g, s = bl("party"); L2.Check("Decline group invites", g, s, "Group invites from strangers are declined. Friends and guild members still get the normal popup (or Accept Group Invites).")
    g, s = bl("guild"); L2.Check("Decline guild invites", g, s, "Guild invites from strangers are declined.")
    g, s = bl("notify")
    L2.Check("Chat message when declined", g, s, "A short line in chat for every declined request.", 16)
        :SetActiveWhen(function() return ns.db.block.duels or ns.db.block.party or ns.db.block.guild end,
            "Inactive: nothing is declined.")
    L2.Space(10)
    L2.Head("Damage Meter (EllesmereUI)")
    L2.Check("Current in combat, Overall out of combat", function() return ns.db.dpsSwap.enabled end,
        function(v) ns.db.dpsSwap.enabled = v; if ns.DPSSwap then ns.DPSSwap.Update() end end,
        "EllesmereUI's damage meter windows that show Damage Done or DPS switch to Current when a fight starts "
        .. "and to Overall a second after it ends.")
    L2.Space(10)
    L2.Head("Mount Gear (ItemRack)")
    local MG = ns.MountGear
    local mgOn = function() return ns.db.mountGear.enabled end
    L2.Check("Swap ItemRack sets while mounted", mgOn,
        function(v) ns.db.mountGear.enabled = v; if MG then MG.Update() end end,
        "While you ride, ItemRack puts on your mount set; in a Desert zone (Tanaris, Silithus, Desolace, Badlands, "
        .. "The Barrens, Durotar, Thousand Needles, Blasted Lands ...) your desert set instead. Dismounting puts your "
        .. "earlier gear back. Not in dungeons, raids, battlegrounds or on a flight path. Runs through ItemRack's own "
        .. "event list as \"Destroza Mount Gear\" (leave that one switched off in ItemRack). Turn off ItemRack's own "
        .. "Mounted event, or both swap.")
        :SetActiveWhen(function() return MG and MG.Available() end, "Inactive: ItemRack is not loaded.")
    -- one row: label + dropdown of this character's ItemRack sets
    local function SetRow(label, key, extra, tip)
        local h = CreateFrame("Frame", nil, col2)
        h:SetHeight(22)
        local t = W.Text(h, 11, 0.9)
        t:SetPoint("TOPLEFT", 0, -4)
        t:SetWidth(90)
        t:SetJustifyH("LEFT")
        t:SetText(label)
        local dd = W.Dropdown(h, 200, function()
            local list = {}
            for _, x in ipairs(extra) do list[#list + 1] = x end
            for _, n in ipairs(MG and MG.Sets() or {}) do list[#list + 1] = n end
            return list
        end, function()
            local v = ns.db.mountGear[key]
            if v and v ~= MG.NONE and v ~= MG.SAME and not (ItemRackUser and ItemRackUser.Sets and ItemRackUser.Sets[v]) then
                return v .. " |cffff9933(no such set here)|r"
            end
            return v
        end, function(v)
            ns.db.mountGear[key] = v
            if MG then MG.Check() end
            page:Refresh()
        end)
        dd:SetPoint("TOPLEFT", 96, 0)
        dd:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:AddLine(tip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        dd:HookScript("OnLeave", function() GameTooltip:Hide() end)
        checks[#checks + 1] = dd
        W.Index(h, label, tip)
        L2.Row(h, 28, 16, { when = mgOn })
        return dd
    end
    SetRow("Mount set", "mountSet", { MG.NONE },
        "The ItemRack set to wear while mounted outside Desert zones (e.g. your riding trinket and Carrot on a Stick). "
        .. "None: nothing changes outside Desert zones. Sets are per character - one with this name is used on every character that has it.")
    SetRow("Desert set", "desertSet", { MG.SAME, MG.NONE },
        "The ItemRack set to wear while mounted in a Desert zone. Same as mount set: no difference in deserts. "
        .. "None: nothing changes in Desert zones.")

    function page:Refresh()
        for _, c in ipairs(checks) do c:Update() end
        local pairText = ns.DuoLoot and ns.DuoLoot.PairText()
        pairInfo:SetText(pairText and ("Duo pair: |cffffffff" .. pairText .. "|r") or "Duo pair: |cffff9933not set yet|r")
        page:Relayout()
    end
end
ns.pageBuilders.auto = BuildAuto

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local TABS = {
    { "general", "General" },
    { "auto", "Auto" },
    { "bags", "Bags & Loot" },   -- Loot & Junk, then Gold Icons, on one scrolling page
    { "myslot", "Bars & Binds" },
    { "setup", "Character Setup" },
    { "notes", "Notes" },
    { "profiles", "Profiles" },
}

-- Bags & Loot: one scrolling page - Loot & Junk (BagsUI), then Gold Icons
-- (GoldIconsUI). A small bar on top jumps to a part.
local BAG_PARTS = { { "bags", "Loot & Junk" }, { "gold", "Gold Icons" } }
local function BuildBagsAndGold(page)
    local bar = CreateFrame("Frame", nil, page)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetHeight(26)
    local line = bar:CreateTexture(nil, "BORDER")
    line:SetColorTexture(1, 1, 1, 0.05)
    line:SetPoint("BOTTOMLEFT", 8, 0)
    line:SetPoint("BOTTOMRIGHT", -8, 0)
    line:SetHeight(1)
    local body = CreateFrame("Frame", nil, page)
    body:SetPoint("TOPLEFT", 0, -26)
    body:SetPoint("BOTTOMRIGHT", 0, 0)
    local content = W.ScrollPage(body)
    page.ScrollTo = function(_, w) body:ScrollTo(w) end

    local parts, x, prev = {}, 8, nil
    for _, t in ipairs(BAG_PARTS) do
        local key = t[1]
        local sec = CreateFrame("Frame", nil, content)
        if prev then sec:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -14) else sec:SetPoint("TOPLEFT", 0, -8) end
        sec:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        sec:SetHeight(1)
        ns.buildingPage = key            -- the search knows which part an option is in
        if ns.pageBuilders[key] then ns.pageBuilders[key](sec) end
        parts[#parts + 1] = sec
        prev = sec
        local jb = CreateFrame("Button", nil, bar)
        jb:SetHeight(24)
        jb:SetPoint("TOPLEFT", x, 0)
        jb.text = W.Text(jb, 11, 0.6)
        jb.text:SetPoint("CENTER")
        jb.text:SetText(t[2])
        jb:SetWidth(math.ceil(jb.text:GetStringWidth()) + 20)
        jb:SetScript("OnEnter", function(self) self.text:SetTextColor(W.Accent()) end)
        jb:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1, 0.6) end)
        jb:SetScript("OnClick", function()
            local top, st = content:GetTop(), sec:GetTop()
            if top and st then body.scroll:SetVerticalScroll(math.max(0, math.min(top - st,
                math.max(0, content:GetHeight() - body.scroll:GetHeight())))); body.ScrollPaint() end
        end)
        x = x + jb:GetWidth()
    end
    ns.buildingPage = "bags"
    -- a part that lays itself out again (an option switched) changes the page height
    local function UpdateHeight()
        local h = 8
        for i, sec in ipairs(parts) do h = h + sec:GetHeight() + (i > 1 and 14 or 0) end
        content:SetHeight(h + 8)
    end
    for _, sec in ipairs(parts) do
        if sec.Relayout then hooksecurefunc(sec, "Relayout", UpdateHeight) end
    end
    function page:Refresh()
        body.FitContent()
        for _, sec in ipairs(parts) do
            if sec.Refresh then sec:Refresh() elseif sec.Relayout then sec:Relayout() end
        end
        UpdateHeight()
    end
end

-- Profiles tab: the account-wide settings profiles of this addon
ns.pageBuilders.profiles = function(page)
    if _G.DestrozaProfiles and DestrozaProfiles.Embed then DestrozaProfiles.Embed(page, "qol") end
end

-------------------------------------------------------------------------------
-- Search: one box over all pages. Typing lists matching options (label and
-- tooltip text); a click opens the page and flashes the option.
-------------------------------------------------------------------------------
local PAGE_NAME = {}
local MAX_HITS = 10

local function Flash(w)
    if not w.flash then
        local t = w:CreateTexture(nil, "BACKGROUND", nil, -1)
        t:SetPoint("TOPLEFT", -4, 2)
        t:SetPoint("BOTTOMRIGHT", 4, -2)
        w.flash = t
        local ag = t:CreateAnimationGroup()
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(1.6); a:SetStartDelay(0.3)
        ag:SetScript("OnFinished", function() t:Hide() end)
        w.flashAnim = ag
    end
    local r, g, b = W.Accent()
    w.flash:SetColorTexture(r, g, b, 0.25)
    w.flash:SetAlpha(1)
    w.flash:Show()
    w.flashAnim:Stop()
    w.flashAnim:Play()
end

local function PaintResults()
    local q = (searchBox:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if q == "" then results:Hide(); return end
    -- smart search (W.SearchMatch): every word, any order, word starts;
    -- hits in the option's name rank above hits in its tooltip or section
    local words = W.SearchWords(q)
    local hits = {}
    for _, e in ipairs(W.searchIndex) do
        if e.page and PAGE_NAME[e.page] then
            e.hayLabel = e.hayLabel or W.SearchPrep(e.label)
            e.hayAll = e.hayAll or W.SearchPrep(e.label .. " " .. (e.tip or "") .. " " .. (PAGE_NAME[e.page] or ""))
            local inLabel = W.SearchMatch(words, e.hayLabel)
            local any = inLabel or W.SearchMatch(words, e.hayAll)
            if any then
                hits[#hits + 1] = { e = e, rank = inLabel and 0 or 1, score = any }
            end
        end
    end
    table.sort(hits, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.score ~= b.score then return a.score > b.score end
        return a.e.label < b.e.label
    end)
    for i = 1, MAX_HITS do
        local row, h = results.rows[i], hits[i]
        if h then
            row.entry = h.e
            row.text:SetText(("|cff808080%s  >|r  %s"):format(PAGE_NAME[h.e.page], h.e.label))
            row:Show()
        else
            row:Hide()
        end
    end
    local n = math.min(#hits, MAX_HITS)
    results.none:SetShown(n == 0)
    results:SetHeight(math.max(1, n) * 22 + 8)
    results:Show()
end

local function BuildSearch()
    for _, t in ipairs(TABS) do PAGE_NAME[t[1]] = t[2] end
    PAGE_NAME.bags = "Bags & Loot"
    PAGE_NAME.gold = "Bags & Loot > Gold Icons"
    searchBox = CreateFrame("EditBox", nil, frame)
    searchBox:SetSize(140, 20)
    searchBox:SetPoint("TOPRIGHT", -80, -9)
    searchBox:SetAutoFocus(false)
    searchBox:SetFont(W.FontPath(), 11, "")
    searchBox:SetTextColor(1, 1, 1, 1)
    searchBox:SetTextInsets(6, 6, 0, 0)
    searchBox:SetMaxLetters(40)
    W.Skin(searchBox, 0.5, 0.15, 0, 0, 0)
    local hint = W.Text(searchBox, 11, 0.4)
    hint:SetPoint("LEFT", 6, 0)
    hint:SetText("Search options ...")
    searchBox:SetScript("OnTextChanged", function(self)
        hint:SetShown((self:GetText() or "") == "" and not self:HasFocus())
        PaintResults()
    end)
    searchBox:SetScript("OnEditFocusGained", function() hint:Hide() end)
    searchBox:SetScript("OnEditFocusLost", function(self) hint:SetShown((self:GetText() or "") == "") end)
    searchBox:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self)
        local first = results.rows[1]
        if results:IsShown() and first:IsShown() then first:Click() end
        self:ClearFocus()
    end)

    results = CreateFrame("Frame", nil, frame)
    results:SetPoint("TOPRIGHT", searchBox, "BOTTOMRIGHT", 0, -2)
    results:SetWidth(320)
    results:SetFrameStrata("DIALOG")
    W.Skin(results, 0.98, 0.15)
    results.rows = {}
    for i = 1, MAX_HITS do
        local row = CreateFrame("Button", nil, results)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 22)
        row:SetPoint("RIGHT", -4, 0)
        row.hl = row:CreateTexture(nil, "BACKGROUND")
        row.hl:SetAllPoints()
        row.hl:SetColorTexture(1, 1, 1, 0.06)
        row.hl:Hide()
        row.text = W.Text(row, 11, 0.95)
        row.text:SetPoint("LEFT", 6, 0)
        row.text:SetPoint("RIGHT", -6, 0)
        row:SetScript("OnEnter", function(self) self.hl:Show() end)
        row:SetScript("OnLeave", function(self) self.hl:Hide() end)
        row:SetScript("OnClick", function(self)
            local e = self.entry
            if not e then return end
            local key = (e.page == "gold") and "bags" or e.page
            ns.db.page = key
            ShowPage()
            results:Hide()
            searchBox:ClearFocus()
            -- a hidden sub-option is shown (greyed) and the option it depends on flashes
            if e.w.revealFn then e.w.revealFn() end
            local parent = W.Reveal(e.w)
            if parent and pages[key].Refresh then pages[key]:Refresh() end
            local target = e.w
            if target:IsVisible() and pages[key].ScrollTo then pages[key]:ScrollTo(target) end
            if target:IsVisible() then Flash(target) end
            if parent and parent:IsVisible() and parent.CreateTexture then Flash(parent) end
        end)
        results.rows[i] = row
    end
    results.none = W.Text(results, 11, 0.5)
    results.none:SetPoint("LEFT", 10, 0)
    results.none:SetText("Nothing found.")
    results:Hide()
    W.CloseOnOutsideClick(results)
end

local function Build()
    frame = CreateFrame("Frame", "Destroza_QoLFrame", UIParent)
    ns.frame = frame
    frame:SetSize(WIN_W, WIN_H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    W.Skin(frame, 0.96, 0.08)
    tinsert(UISpecialFrames, frame:GetName())

    local r, g, b = W.Accent()
    local title = W.Text(frame, 14, 1)
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText(("|cff%02x%02x%02xDestroza|r QoL"):format(r * 255, g * 255, b * 255))

    local x = 130
    for _, t in ipairs(TABS) do
        local key, label = t[1], t[2]
        local tb = CreateFrame("Button", nil, frame)
        tb:SetSize(120, 30)
        tb:SetPoint("TOPLEFT", x, -5)
        tb.text = W.Text(tb, 13, 1)
        tb.text:SetPoint("CENTER")
        tb.text:SetJustifyH("CENTER")
        tb.text:SetText(label)
        -- as wide as the label, so the search box fits on the same line
        tb:SetWidth(math.ceil(tb.text:GetStringWidth()) + 22)
        tb.under = tb:CreateTexture(nil, "OVERLAY")
        tb.under:SetPoint("BOTTOMLEFT", 10, 0)
        tb.under:SetPoint("BOTTOMRIGHT", -10, 0)
        tb.under:SetHeight(2)
        tb:SetScript("OnClick", function() ns.db.page = key; ShowPage() end)
        tabs[key] = tb
        x = x + tb:GetWidth()
    end

    -- wide enough for every tab plus the search box (fonts differ in width)
    frame:SetWidth(math.max(WIN_W, math.ceil(x + 20 + 140 + 80)))

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -6, -6)
    close.text = W.Text(close, 16, 0.6)
    close.text:SetPoint("CENTER")
    close.text:SetText("x")
    close:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1, 1) end)
    close:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1, 0.6) end)
    close:SetScript("OnClick", function() frame:Hide() end)

    -- Version, small and dim, left of the close button
    local ver = W.Text(frame, 10, W.DIM_A)
    ver:SetPoint("RIGHT", close, "LEFT", -8, 0)
    ver:SetJustifyH("RIGHT")
    ver:SetText("v" .. (((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata)("Destroza_QoL", "Version") or "?"))

    local line = frame:CreateTexture(nil, "BORDER")
    line:SetColorTexture(1, 1, 1, 0.08)
    line:SetPoint("TOPLEFT", 1, -38)
    line:SetPoint("TOPRIGHT", -1, -38)
    line:SetHeight(1)

    for _, t in ipairs(TABS) do
        local key = t[1]
        local p = CreateFrame("Frame", nil, frame)
        p:SetPoint("TOPLEFT", 0, -38)
        p:SetPoint("BOTTOMRIGHT", 0, 0)
        p:Hide()
        pages[key] = p
        ns.buildingPage = key
        if not p.ScrollTo then p.ScrollTo = function(self, w) if self.scroll then
            local top, wt = self.content:GetTop(), w:GetTop()
            if top and wt then self.scroll:SetVerticalScroll(math.max(0, math.min(top - wt - 40,
                math.max(0, self.content:GetHeight() - self.scroll:GetHeight())))); self.ScrollPaint() end
        end end end
        if key == "bags" then BuildBagsAndGold(p)
        elseif ns.pageBuilders[key] then ns.pageBuilders[key](p) end
        ns.buildingPage = nil
    end

    BuildSearch()

    frame:SetScript("OnShow", ShowPage)
    frame:HookScript("OnHide", function()
        W.ClearReveals()
        if ns.Gold and ns.Gold.HidePreview then ns.Gold.HidePreview() end
    end)
    frame:Hide()
end

function ns.Toggle(page)
    if page == "gold" then page = "bags" end
    if ns.db.page == "gold" then ns.db.page = "bags" end   -- saved from before the merge
    if not frame then Build() end
    if page then
        ns.db.page = page
        frame:Show()
        ShowPage()
        return
    end
    frame:SetShown(not frame:IsShown())
end
ns.OpenOptions = function() ns.Toggle() end
function ns.RefreshOptions()
    if frame and frame:IsShown() then ShowPage() end
end
