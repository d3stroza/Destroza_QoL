-- Destroza QoL - Junk Bridge (was the Destroza_JunkBridge addon)
-- 1. Naowh junk in the EllesmereUI Junk category: EllesmereUI Bags treats what
--    Naowh Forever's Junk Marker calls junk (for the character you are on) as
--    junk too. Nothing is written into EllesmereUI's data. With Baganator the
--    same as a Baganator junk plugin.
-- 2. Trash marks: for items Naowh won't call junk (no sell price, quest items,
--    keys ...): middle-click in the bags, per character.
--    Marking keys: Alt-click = Junk / Trash, Ctrl-click = Bank, again = unmark
--    (or Naowh's own cycle).
-- 3. Auto sort: presses EllesmereUI's Sort button each time the bags open.
-- Lightweight: hooks are set up only once a part is switched on, the
-- middle-click listener only runs while Trash marks are on.
local _, ns = ...

local J = {}
ns.Junk = J

local TAG = "|cffffd200Destroza QoL:|r "
local ItemIDOf = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local function db() return ns.db.junk end
local function Marks() return ns.cdb and ns.cdb.trash end

-------------------------------------------------------------------------------
-- Naowh side
-------------------------------------------------------------------------------
local function Scrap()
    local nf = _G.NaowhForever
    return nf and nf.ScrapMarker
end
function J.NaowhAvailable() return Scrap() ~= nil end
function J.NaowhMarkerOn()
    local s = Scrap()
    return s and s.On and s.On() and true or false
end

function J.IsTrash(id)
    local m = Marks()
    return db().trash and m and id and m[id] and true or false
end

local function IsJunk(itemID)
    if not (db().enabled and itemID) then return false end
    if J.IsTrash(itemID) then return true end
    local s = Scrap()
    if not (s and s.IsScrap and s.IsScrap(itemID)) then return false end
    if db().includeRules then return true end
    return s.Scope and s.Scope(itemID) ~= nil or false
end

-------------------------------------------------------------------------------
-- EllesmereUI side
-------------------------------------------------------------------------------
local function CM()
    local cm = _G.EUI_CategoryManager
    if cm and cm.ClassifyItem and cm.IsJunk and cm.GetCategories then return cm end
end
function J.EUIAvailable() return CM() ~= nil end
function J.EUIJunkMarkerOn()
    local cm = CM()
    return cm and cm.IsJunkMarkerEnabled and cm:IsJunkMarkerEnabled() or false
end

local hooked = false
local function Hook(cm)
    if hooked then return end
    hooked = true
    local origIsJunk = cm.IsJunk
    cm.IsJunk = function(self, itemID, quality)
        if origIsJunk(self, itemID, quality) then return true end
        if not self:IsJunkMarkerEnabled() then return false end
        return IsJunk(itemID)
    end
    local origClassify = cm.ClassifyItem
    cm.ClassifyItem = function(self, itemLink, itemID, bag, slot, quality, separateReagentBag)
        local idx = origClassify(self, itemLink, itemID, bag, slot, quality, separateReagentBag)
        -- bag == nil: another character's bags (offline view) - leave alone
        if bag == nil or not db().enabled then return idx end
        if not itemID and itemLink then itemID = ItemIDOf(itemLink) end
        if not itemID then return idx end
        local cats = self:GetCategories()
        local cur = idx and cats[idx]
        if cur and (cur.isJunk or cur.isReagentBag or cur.isSpecialBag) then return idx end
        if not IsJunk(itemID) then return idx end
        for i = #cats, 1, -1 do if cats[i].isJunk then return i end end
        return idx
    end
end

-- Baganator: a junk plugin ("Destroza QoL"): Naowh junk and Trash marks get
-- Baganator's junk coin and its Junk category. Baganator picks it by itself
-- when no other junk plugin is set (settings > Junk).
local bagaJunk = false
local function HookBaganatorJunk()
    if bagaJunk then return true end
    local API = _G.Baganator and _G.Baganator.API
    if not (API and type(API.RegisterJunkPlugin) == "function") then return false end
    bagaJunk = true
    local ok, err = pcall(API.RegisterJunkPlugin, "Destroza QoL (Naowh junk + Trash)", "destroza_junk",
        function(_, _, itemID, itemLink)
            if not itemID and itemLink then itemID = ItemIDOf(itemLink) end
            -- grey items stay junk, as with Baganator's own "Poor quality" setting
            local q = itemID and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
            if q == 0 then return true end
            return IsJunk(itemID)
        end)
    if not ok then geterrorhandler()(err) end
    return true
end
function J.BaganatorAvailable() return _G.Baganator ~= nil and _G.Baganator.API ~= nil end

function J.Refresh()
    if bagaJunk then
        local API = _G.Baganator and _G.Baganator.API
        if API and API.RequestItemButtonsRefresh then pcall(API.RequestItemButtonsRefresh) end
    end
    local cm = CM()
    if cm and cm.OnJunkChanged then cm:OnJunkChanged() end
    local bags = _G.EUI_Bags
    if bags and bags.IsShown and bags:IsShown() and bags.RefreshInventory then bags:RefreshInventory() end
    local rb = _G.EUI_BagsReagent
    if rb and rb.IsShown and rb:IsShown() and rb.RefreshInventory then rb:RefreshInventory() end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

local listening = false
local function ListenToNaowh()
    if listening then return end
    local s = Scrap()
    if s and s.OnChange then
        s.OnChange(function() if db().enabled then J.Refresh() end end)
        listening = true
    end
end

-------------------------------------------------------------------------------
-- Trash marks
-------------------------------------------------------------------------------
local function Toggle(id, link)
    local m = Marks()
    if not m then return end
    local name = link or ("item " .. id)
    if m[id] then
        m[id] = nil
        print(TAG .. name .. " is no longer Trash.")
    else
        m[id] = true
        print(TAG .. name .. " marked as Trash (goes to the Junk category).")
    end
    J.Refresh()
end

function J.TrashCount()
    local n = 0
    for _ in pairs(Marks() or {}) do n = n + 1 end
    return n
end

function J.ClearTrash()
    local m = Marks()
    if m then wipe(m) end
    print(TAG .. "Trash marks cleared.")
    J.Refresh()
end

local mouse = CreateFrame("Frame")
mouse:SetScript("OnEvent", function(_, _, button)
    if button ~= "MiddleButton" then return end
    if not (GameTooltip:IsShown() and GameTooltip.GetItem) then return end
    local _, link = GameTooltip:GetItem()
    local id = link and ItemIDOf(link)
    if id and (C_Item.GetItemCount(id, false) or 0) > 0 then Toggle(id, link) end
end)

-- Naowh's marking click. Two ways (setting "splitKeys"):
--  * Separate keys (default): Alt-click = Junk (or Trash when Naowh won't call
--    it junk), Ctrl-click = Bank. Clicking again with the same key unmarks.
--  * Cycle (Naowh's own): its marking key steps unmarked -> Junk -> Bank ->
--    unmarked; with Trash on: unmarked -> Trash -> Bank -> unmarked.
-- Naowh asks Scrap.Modifier() on every click: in split mode we answer with
-- the key that is down, so its click handler runs for Alt and for Ctrl, and
-- remember which one it was for the calls it makes next (same frame).
local wrapped = false
local intent, intentAt                     -- "junk" | "bank", GetTime() of the click
local function Intent()
    if intent and intentAt == GetTime() then return intent end
end
local function Split() return db().splitKeys ~= false end

-- One click must toggle an item once. Naowh's own click hook (only there while
-- its "Naowh Forever Junk" icon sits in a Baganator corner) and ours can both
-- fire for the same click: whoever comes second in that frame does nothing.
local ownRunning = false              -- our Toggle is running (nested calls ok)
local ownAt, ownId                    -- our Toggle ran: GetTime(), item
local naowhAt, naowhId                -- Naowh changed a mark: GetTime(), item
local function Blocked(id)
    if ownRunning then return false end
    local now = GetTime()
    if ownAt == now and ownId == id then return true end
    naowhAt, naowhId = now, id
    return false
end

local function WrapNaowh()
    if wrapped then return true end
    local nf = _G.NaowhForever
    local bank, scrap = nf and nf.BankMarker, nf and nf.ScrapMarker
    if not (bank and bank.Mark and bank.Clear and bank.On and scrap and scrap.Refusal
        and scrap.Mark and scrap.Unscrap and scrap.Modifier) then return false end
    local origMark, origClear = bank.Mark, bank.Clear
    local origScrapMark, origModifier = scrap.Modifier and scrap.Mark, scrap.Modifier

    scrap.Modifier = function(...)
        if Split() then
            if IsControlKeyDown() and not IsAltKeyDown() then
                intent, intentAt = "bank", GetTime()
                return "ctrl"
            elseif IsAltKeyDown() and not IsControlKeyDown() then
                intent, intentAt = "junk", GetTime()
                return "alt"
            end
        end
        intent = nil
        return origModifier(...)
    end

    -- Ctrl-click on an unmarked item: Naowh would mark it Junk - Bank instead
    scrap.Mark = function(id, link, ...)
        if Blocked(id) then return true end
        if Intent() == "bank" then
            local m = Marks()
            if m and id and m[id] then m[id] = nil; J.Refresh() end
            if bank.On() then origMark(id, link) end
            return true
        end
        return origScrapMark(id, link, ...)
    end

    -- Alt-click on a Bank item: unmark the bank, mark it Junk (or Trash)
    bank.Clear = function(id, link, ...)
        if Blocked(id) then return end
        if Intent() == "junk" then
            origClear(id, nil)
            if not origScrapMark(id, link, ...) then
                local ok, refused = pcall(scrap.Refusal, id)
                if ok and refused and db().trash then Toggle(id, link) end
            end
            return
        end
        return origClear(id, link, ...)
    end

    bank.Mark = function(id, link, ...)
        if Blocked(id) then return true end
        local m = Marks()
        local want = Intent()
        if want == "junk" then
            -- Alt on a Junk item (Naowh steps on to Bank): unmark instead.
            -- Alt on an item Naowh refused: Trash on / off.
            if m and id and m[id] then m[id] = nil; J.Refresh(); return end
            local ok, refused = pcall(scrap.Refusal, id)
            if ok and refused then
                if db().trash then Toggle(id, link) end
                return
            end
            scrap.Unscrap(id, link)
            return
        elseif want == "bank" then
            if m and id and m[id] then m[id] = nil; J.Refresh() end
            return origMark(id, link, ...)
        end
        -- cycle mode (Naowh's), with Trash in it
        if id and m and db().enabled and db().trash then
            if m[id] then
                m[id] = nil
                J.Refresh()
            else
                local ok, refused = pcall(scrap.Refusal, id)
                if ok and refused then Toggle(id, link); return end
            end
        end
        return origMark(id, link, ...)
    end
    local origUnscrap = scrap.Unscrap
    scrap.Unscrap = function(id, ...)
        if Blocked(id) then return end
        return origUnscrap(id, ...)
    end
    wrapped = true
    return true
end

-------------------------------------------------------------------------------
-- Marking clicks in Baganator. Naowh hooks a Baganator bag slot's click only
-- when Baganator paints its corner icon "Naowh Forever Junk" - take that icon
-- out of the Icon Corners and Alt/Ctrl-click does nothing. So we hook the
-- slots ourselves and do what Naowh's click does (its Toggle), through the
-- wrapped functions above. One hook on Baganator's button mixin, set when this
-- file loads (before Baganator builds any slot); the click does the work.
-------------------------------------------------------------------------------
local GetContainerItemID = C_Container and C_Container.GetContainerItemID or GetContainerItemID
local GetContainerItemLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink

local function NaowhToggle(id, bag, slot)
    local nf = _G.NaowhForever
    local bank, scrap = nf.BankMarker, nf.ScrapMarker
    local link = GetContainerItemLink(bag, slot) or ("item:" .. id)
    -- Alt with Trash on: an item Naowh won't call junk (no sell price, quest
    -- item ...) is marked / unmarked as Trash here - also while Naowh's Bank
    -- Marker is off, where Naowh's own click would only say "can't be junk".
    if Intent() == "junk" and db().trash then
        local m = Marks()
        if m and m[id] then Toggle(id, link) return end
        local ok, refused = pcall(scrap.Refusal, id, bag, slot)
        if ok and refused and not (bank.IsMarked and bank.IsMarked(id)) then Toggle(id, link) return end
    end
    if bank.On() then
        if bank.IsMarked(id) then
            bank.Clear(id, link)
        elseif not scrap.On() or scrap.IsScrap(id) then
            bank.Mark(id, link)
        elseif not scrap.Mark(id, link, bag, slot) then
            bank.Mark(id, link)
        end
        return
    end
    if scrap.IsScrap(id) then scrap.Unscrap(id, link) else scrap.Mark(id, link, bag, slot) end
end

local function BaganatorSlotClick(button, mouse)
    if db().debug and (IsAltKeyDown() or IsControlKeyDown()) then
        print(TAG .. ("click: %s, wrapped %s, bag %s slot %s"):format(tostring(mouse), tostring(wrapped),
            tostring(button.GetBagID and button:GetBagID()), tostring(button:GetID())))
    end
    if not wrapped or mouse ~= "LeftButton" or IsShiftKeyDown() or GetCursorInfo() then return end
    local nf = _G.NaowhForever
    local bank, scrap = nf and nf.BankMarker, nf and nf.ScrapMarker
    if not (bank and scrap and bank.IsMarked and scrap.IsScrap and scrap.On) then return end
    if not (scrap.On() or bank.On()) then return end
    if scrap.Modifier() == "ctrl" then              -- (ours in split mode: the key that is down)
        if not IsControlKeyDown() or IsAltKeyDown() then return end
    elseif not IsAltKeyDown() or IsControlKeyDown() then
        return
    end
    local bag, slot = button.GetBagID and button:GetBagID(), button:GetID()
    local id = bag and slot and GetContainerItemID(bag, slot)
    if not id then return end
    local now = GetTime()
    if naowhAt == now and naowhId == id then return end   -- Naowh's hook did it already
    ownRunning = true
    local ok, err = pcall(NaowhToggle, id, bag, slot)
    ownRunning = false
    ownAt, ownId = now, id
    if not ok then geterrorhandler()(err) end
end

local slotHooked = setmetatable({}, { __mode = "k" })
local function HookSlot(button)
    if slotHooked[button] or InCombatLockdown() then return end
    slotHooked[button] = true
    button:HookScript("OnClick", BaganatorSlotClick)
end
for _, name in ipairs({ "BaganatorRetailLiveContainerItemButtonMixin", "BaganatorClassicLiveContainerItemButtonMixin" }) do
    local mixin = _G[name]
    if type(mixin) == "table" and type(mixin.SetItemDetails) == "function" then
        hooksecurefunc(mixin, "SetItemDetails", HookSlot)
    end
end

-------------------------------------------------------------------------------
-- Naowh's Bank Marker asks "Deposit marked items?" in a panel beside the
-- bank window - EllesmereUI's or Blizzard's. Baganator hides Blizzard's bank,
-- so the panel had nothing visible to sit beside: put it beside Baganator's.
-------------------------------------------------------------------------------
local bagaBank = {}
local function BaganatorBankFrame()
    if not _G.Baganator then return nil end
    for f in pairs(bagaBank) do if f:IsVisible() then return f end end
    for k, v in pairs(_G) do
        if type(k) == "string" and type(v) == "table" and k:find("^Baganator_%a+ViewBankViewFrame")
            and v.IsVisible then
            bagaBank[v] = true
        end
    end
    for f in pairs(bagaBank) do if f:IsVisible() then return f end end
end

local besideWrapped = false
local function WrapBankPanel()
    if besideWrapped then return true end
    local nf = _G.NaowhForever
    local parts = nf and nf.Shared and nf.Shared.Parts
    if not (parts and parts.ShowBeside) then return false end
    local orig = parts.ShowBeside
    parts.ShowBeside = function(panel, from, ...)
        if from and not from:IsVisible() then
            local baga = BaganatorBankFrame()
            if baga then from = baga end
        end
        return orig(panel, from, ...)
    end
    besideWrapped = true
    return true
end

local tipHooked = false
local function HookTooltip()
    if tipHooked or not (TooltipDataProcessor and Enum and Enum.TooltipDataType) then return end
    tipHooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if not db().trash or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then return end
        local id = data and data.id
        if not id and tooltip.GetItem then
            local _, link = tooltip:GetItem()
            id = link and ItemIDOf(link)
        end
        if id and J.IsTrash(id) then
            tooltip:AddLine("Trash - middle-click to unmark", 1, 0.45, 0.25)
        end
    end)
end

-------------------------------------------------------------------------------
-- Auto sort (EllesmereUI Bags' Sort button when the bags open)
-------------------------------------------------------------------------------
local sorting, sortHooked = false, false

function J.SortAvailable()
    local bags = _G.EUI_Bags
    return bags and bags._sortBtn ~= nil or false
end

local function GuardPopup()
    local EUI = _G.EllesmereUI
    if not (EUI and EUI.ShowConfirmPopup) or EUI._destrozaQoLSortGuard then return end
    local orig = EUI.ShowConfirmPopup
    EUI.ShowConfirmPopup = function(self, opts, ...)
        if sorting and type(opts) == "table" and (opts.title == "OneBag Sort" or opts.title == "MultiBag Sort") then
            return
        end
        return orig(self, opts, ...)
    end
    EUI._destrozaQoLSortGuard = true
end

local function RunSort()
    if not db().autoSort or InCombatLockdown() or GetCursorInfo() then return end
    local bags = _G.EUI_Bags
    local btn = bags and bags._sortBtn
    if not btn or (btn.IsMouseEnabled and not btn:IsMouseEnabled()) then return end
    local onClick = btn:GetScript("OnClick")
    if not onClick then return end
    GuardPopup()
    sorting = true
    local ok, err = pcall(onClick, btn, "LeftButton")
    sorting = false
    if not ok then geterrorhandler()(err) end
end

-- Sort sound: Blizzard's clean-up sound (sound/interface/ui_bagsorting_01.ogg,
-- file 1045703) is muted with MuteSoundFile, like Leatrix Plus mutes sounds.
-- Only this one file - every other sound stays as it is. It covers the
-- automatic sort, your own click on Sort and the bank's Sort button.
local SORT_SOUND_FILE = 1045703
local sortMuted = false

-- EllesmereUI's OneBag sort also switches off ALL sound effects for the whole
-- run (Sound_EnableSFX via EllesmereUI.HoldCVar), only to silence the item
-- pick-up / put-down clicks. With this option on, that hold is replaced:
-- just those 36 pick-up / put-down sound files are muted during the run.
local PICKUP_FILES = {}
for id = 567542, 567577 do PICKUP_FILES[#PICKUP_FILES + 1] = id end
local pickupMuted = false
local function MutePickups(on)
    if on == pickupMuted then return end
    for _, id in ipairs(PICKUP_FILES) do
        if on then MuteSoundFile(id) else UnmuteSoundFile(id) end
    end
    pickupMuted = on
end

local holdWrapped = false
local function WrapSortHold()
    if holdWrapped then return true end
    local E = _G.EllesmereUI
    if not (E and E.HoldCVar and E.ReleaseCVar) then return false end
    local function IsSortHold(name, owner)
        return owner == "EllesmereUIBags" and type(name) == "string" and name:lower() == "sound_enablesfx"
    end
    local function Ours(name, owner) return db().muteSortSound and IsSortHold(name, owner) end
    local hold, release, drop = E.HoldCVar, E.ReleaseCVar, E.DropHold
    E.HoldCVar = function(name, value, owner, ...)
        if Ours(name, owner) and tostring(value) == "0" then MutePickups(true); return true end
        return hold(name, value, owner, ...)
    end
    E.ReleaseCVar = function(name, value, owner, ...)
        if IsSortHold(name, owner) and pickupMuted then MutePickups(false); return true end
        return release(name, value, owner, ...)
    end
    if drop then
        E.DropHold = function(name, owner, ...)
            if IsSortHold(name, owner) and pickupMuted then MutePickups(false); return true end
            return drop(name, owner, ...)
        end
    end
    holdWrapped = true
    return true
end

local function UpdateSortSound()
    local want = db().muteSortSound and true or false
    if want == sortMuted then return end
    if want then MuteSoundFile(SORT_SOUND_FILE) else UnmuteSoundFile(SORT_SOUND_FILE) end
    sortMuted = want
end

local function HookSort()
    if sortHooked then return true end
    local bags = _G.EUI_Bags
    if not (bags and bags.HookScript) then return false end
    bags:HookScript("OnShow", function()
        if not db().autoSort then return end
        C_Timer.After(0.3, function()
            local b = _G.EUI_Bags
            if b and b:IsShown() then RunSort() end
        end)
    end)
    sortHooked = true
    return true
end

-------------------------------------------------------------------------------
-- Start / settings changed
-------------------------------------------------------------------------------
local function Connect()
    local d = db()
    local done = true
    if d.enabled or d.trash then
        local cm = CM()
        local baga = HookBaganatorJunk()
        if cm then Hook(cm) elseif not baga then done = false end
        ListenToNaowh()
        if not listening then done = false end
    end
    if d.trash then HookTooltip() end
    if (d.trash or d.splitKeys ~= false) and not WrapNaowh() then done = false end
    if _G.Baganator and not WrapBankPanel() then done = false end
    if d.autoSort and not HookSort() then done = false end
    return done
end

local retry
function J.Update()
    local d = db()
    UpdateSortSound()
    if d.muteSortSound then WrapSortHold() end
    if d.trash then mouse:RegisterEvent("GLOBAL_MOUSE_DOWN") else mouse:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
    if not Connect() and not retry then
        -- EllesmereUI Bags or Naowh may finish setting up after us
        local tries = 0
        retry = C_Timer.NewTicker(1, function()
            tries = tries + 1
            if Connect() or tries >= 15 then retry:Cancel(); retry = nil; J.Refresh() end
        end)
    end
    J.Refresh()
end

function J.Init()
    -- left over from the earlier volume method
    if ns.db.sortMuteRestore then SetCVar("Sound_SFXVolume", ns.db.sortMuteRestore); ns.db.sortMuteRestore = nil end
    local d = db()
    if d.enabled or d.trash or d.autoSort or d.muteSortSound or d.splitKeys ~= false or _G.Baganator then J.Update() end
end
