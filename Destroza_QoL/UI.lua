-- Destroza QoL - main window (EllesmereUI look): General | Myslot | Character Setup
local _, ns = ...
local W = ns.W

local WIN_W, WIN_H = 940, 620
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

local function ShowPage()
    for key, p in pairs(pages) do
        local on = ns.db.page == key
        p:SetShown(on)
        if on and p.Refresh then p:Refresh() end
    end
    PaintTabs()
end
ns.ShowPage = ShowPage

-------------------------------------------------------------------------------
-- General page: Accept Group Invites, Auto Role, minimap button
-------------------------------------------------------------------------------
local function BuildGeneral(page)
    local checks = {}
    local PaintProfCd
    local col1 = CreateFrame("Frame", nil, page)
    col1:SetPoint("TOPLEFT", 8, -8)
    col1:SetPoint("BOTTOMLEFT", 8, 8)
    col1:SetWidth(452)
    W.Skin(col1, 0.25, 0.06, 0, 0, 0)
    local col2 = CreateFrame("Frame", nil, page)
    col2:SetPoint("TOPLEFT", col1, "TOPRIGHT", 8, 0)
    col2:SetPoint("BOTTOMRIGHT", -8, 8)
    W.Skin(col2, 0.25, 0.06, 0, 0, 0)

    local function Layout(parent)
        local y = -10
        local L = {}
        function L.Head(text)
            y = y - 6
            local s = W.Section(parent, text)
            s:SetPoint("TOPLEFT", 12, y)
            y = y - 18
        end
        function L.Check(label, get, set, tip, indent)
            local c = W.Check(parent, label, get, function(v) set(v); page:Refresh() end, tip)
            c:SetPoint("TOPLEFT", 12 + (indent or 0), y)
            c:SetPoint("RIGHT", -12, 0)
            y = y - 21
            checks[#checks + 1] = c
            return c
        end
        function L.Space(h) y = y - h end
        function L.Y() return y end
        return L
    end

    local L1 = Layout(col1)
    local g, s
    L1.Head("Accept Group Invites")
    local acc = function(k) return function() return ns.db.accept[k] end, function(v) ns.db.accept[k] = v; ns.UpdateAutoAccept() end end
    g, s = acc("enabled")
    L1.Check("Accept invites automatically from ...", g, s, "Only while you are not in a group and not queued in the Dungeon Finder, so you never leave a group by accident.")
    local accChecks = {}
    g, s = acc("friends"); accChecks[#accChecks + 1] = L1.Check("Friends", g, s, nil, 16)
    g, s = acc("bnet"); accChecks[#accChecks + 1] = L1.Check("Battle.net friends", g, s, nil, 16)
    g, s = acc("guild"); accChecks[#accChecks + 1] = L1.Check("Guild members", g, s, nil, 16)
    g, s = acc("notify"); accChecks[#accChecks + 1] = L1.Check("Chat message when accepted", g, s, nil, 16)
    L1.Space(10)
    L1.Head("Group Deaths (EllesmereUI)")
    L1.Check("No death sound in battlegrounds", function() return ns.db.bgDeath.mute end,
        function(v) ns.db.bgDeath.mute = v end,
        "EllesmereUI's Announce Group Deaths plays its sound for every raid member who dies - in a battleground "
        .. "that is your whole side. On: no sound inside battlegrounds. Dungeons and raids keep the sound, the "
        .. "on-screen alert stays everywhere.")
    L1.Space(10)
    L1.Head("Profession Cooldowns (Naowh)")
    local pcInfo = W.Text(col1, 11, 0.6)
    pcInfo:SetPoint("TOPLEFT", 12, L1.Y())
    pcInfo:SetPoint("RIGHT", -12, 0)
    pcInfo:SetJustifyH("LEFT")
    pcInfo:SetText("Never show the cooldowns of these characters:")
    L1.Space(20)
    local pcTop = L1.Y()
    local pcEmpty = W.Text(col1, 11, 0.45)
    pcEmpty:SetPoint("TOPLEFT", 28, pcTop)
    pcEmpty:SetPoint("RIGHT", -12, 0)
    pcEmpty:SetJustifyH("LEFT")
    pcEmpty:SetText("No character with a profession cooldown yet. Naowh records one when you log in on it "
        .. "with Profession Cooldown Reminders on.")
    local pcRows = {}
    PaintProfCd = function()
        local chars = ns.ProfCooldowns and ns.ProfCooldowns.Characters() or {}
        pcEmpty:SetShown(#chars == 0)
        for i, c in ipairs(chars) do
            local row = pcRows[i]
            if not row then
                local slot = { key = c.key }
                row = W.Check(col1, "", function() return ns.db.profCd.hide[slot.key] and true or false end,
                    function(v) ns.db.profCd.hide[slot.key] = v or nil end,
                    "Hidden from Naowh's Profession Cooldown Reminders on every character, this one included. "
                    .. "Nothing in Naowh's settings changes.")
                row:SetPoint("TOPLEFT", 28, pcTop - (i - 1) * 21)
                row:SetPoint("RIGHT", -12, 0)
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

    local L2 = Layout(col2)
    L2.Head("Auto Role (Warrior)")
    local rl = function(k) return function() return ns.db.role[k] end, function(v) ns.db.role[k] = v; ns.UpdateAutoRole() end end
    g, s = rl("enabled")
    L2.Check("Tank role while specced Protection", g, s, "Most talent points in Protection: role Tank - your group role and your Group Finder roles. Checked on login, on joining a group and when your talents change.")
    g, s = rl("backToDamage"); L2.Check("Otherwise set role to Damage", g, s, "Arms or Fury: role back to Damage. Off: left as it is.", 16)
    g, s = rl("notify"); L2.Check("Chat message when the role changes", g, s, nil, 16)
    L2.Space(10)
    L2.Head("RestedXP")
    L2.Check("No duplicate target macro after login", function() return ns.db.rxpMacroGuard end,
        function(v) ns.db.rxpMacroGuard = v end,
        "Right after login the game has not loaded your macros yet. RestedXP then can't find its RXPTargeting macro "
        .. "and creates a second one. This holds RestedXP's macro updates back until the macros are loaded.")
    L2.Space(10)
    L2.Head("Auction House")
    L2.Check("Buy single listings from Naowh's Shopping List", function() return ns.db.singleBuy end,
        function(v) ns.db.singleBuy = v; if ns.SingleBuy then ns.SingleBuy.Refresh() end end,
        "Naowh's Buy All only buys items sold by amount. Rows that say \"single listings: buy by hand\" get a "
        .. "button instead: first click finds the cheapest listing, the next click buys it. More than 50 % above "
        .. "Naowh's last scan: shown in red and it asks once more.")
    L2.Space(10)
    L2.Head("Damage Meter (EllesmereUI)")
    L2.Check("Current in combat, Overall out of combat", function() return ns.db.dpsSwap.enabled end,
        function(v) ns.db.dpsSwap.enabled = v; if ns.DPSSwap then ns.DPSSwap.Update() end end,
        "EllesmereUI's damage meter windows that show Damage Done or DPS switch to Current when a fight starts "
        .. "and to Overall a second after it ends.")
    L2.Space(10)
    L2.Head("Routes")
    local boh = W.Button(col2, "Blood of Heroes route", 180, 22, function()
        if ns.BoHRoute then ns.BoHRoute.Toggle() end
    end, "A small window that leads you along every Blood of Heroes spawn in the Plaguelands with the map waypoint.")
    boh:SetPoint("TOPLEFT", 12, L2.Y())
    L2.Space(28)
    L2.Space(10)
    L2.Head("XP per Pull (AoE grinding)")
    L2.Check("Show XP per Pull and Pulls to level", function() return ns.db.pullXP.enabled end,
        function(v) ns.db.pullXP.enabled = v; if ns.PullXP then ns.PullXP.Paint() end end,
        "Two texts without background: the average XP of your last 5 pulls (combat start to combat end) "
        .. "and how many such pulls are left to the next level. Hidden at max level.")
    L2.Check("Unlocked: drag the texts to move them", function() return not ns.db.pullXP.locked end,
        function(v) ns.db.pullXP.locked = not v; if ns.PullXP then ns.PullXP.ApplyLock() end end,
        "Unlocked: a faint frame and a padlock show around the texts and you can drag them. "
        .. "Click the padlock to lock them. Locked: clicks go through.", 16)
    L2.Check("Show Mobs to level", function() return ns.db.pullXP.mobs end,
        function(v) ns.db.pullXP.mobs = v; if ns.PullXP then ns.PullXP.Paint() end end,
        "A third line: how many mobs are left to the next level, from the average XP of your last "
        .. "20 killed mobs (quest XP does not count).", 16)
    local pxReset = W.Button(col2, "Reset pulls", 90, 20, function()
        if ns.PullXP then ns.PullXP.ResetPulls() end
    end, "Forget the recorded pulls and mobs, e.g. after switching to another spot.")
    pxReset:SetPoint("TOPLEFT", 28, L2.Y())
    local pxPos = W.Button(col2, "Reset position", 100, 20, function()
        if ns.PullXP then ns.PullXP.ResetPos() end
    end, "Back under EllesmereUI's XP bar.")
    pxPos:SetPoint("LEFT", pxReset, "RIGHT", 6, 0)
    L2.Space(26)
    L2.Space(10)
    L2.Head("Minimap")
    L2.Check("Hide minimap button", function() return ns.db.minimap.hide end,
        function(v) ns.db.minimap.hide = v; ns.UpdateMinimapButton() end,
        "Show it again: /run Destroza_QoLDB.minimap.hide=false ReloadUI()")

    function page:Refresh()
        for _, c in ipairs(checks) do c:Update() end
        PaintProfCd()
        local aon = ns.db.accept.enabled
        for _, c in ipairs(accChecks) do c:SetAlpha(aon and 1 or 0.4); c:EnableMouse(aon) end
    end
end
ns.pageBuilders.general = BuildGeneral

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local TABS = {
    { "general", "General" },
    { "bags", "Bags & Loot" },
    { "gold", "Gold Icons" },
    { "myslot", "Myslot" },
    { "setup", "Character Setup" },
}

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
        tb:SetSize(140, 30)
        tb:SetPoint("TOPLEFT", x, -5)
        tb.text = W.Text(tb, 13, 1)
        tb.text:SetPoint("CENTER")
        tb.text:SetJustifyH("CENTER")
        tb.text:SetText(label)
        tb.under = tb:CreateTexture(nil, "OVERLAY")
        tb.under:SetPoint("BOTTOMLEFT", 10, 0)
        tb.under:SetPoint("BOTTOMRIGHT", -10, 0)
        tb.under:SetHeight(2)
        tb:SetScript("OnClick", function() ns.db.page = key; ShowPage() end)
        tabs[key] = tb
        x = x + 140
    end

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
        if ns.pageBuilders[key] then ns.pageBuilders[key](p) end
    end

    frame:SetScript("OnShow", ShowPage)
    frame:Hide()
end

function ns.Toggle(page)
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
