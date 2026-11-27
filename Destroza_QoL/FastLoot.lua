-- Destroza QoL - Fast Loot (same idea as SpeedyAutoLoot)
-- With Auto Loot on, every slot is looted at once from code instead of
-- waiting for the loot window, which stays hidden. It only shows up when
-- something is left: bags full, a locked item or a roll in a group.
-- Lightweight: no events at all while it is off.
local _, ns = ...

local F = {}
ns.FastLoot = F

local function db() return ns.db.loot end

local hidden = CreateFrame("Frame", nil, UIParent)
hidden:Hide()

local ev = CreateFrame("Frame")
local looting, lastNum, autoState, failure, anyLocked, soundPlayed = false, nil, nil, false, false, false
local threshold = 10
local ticker
local lootFrameHidden = false

local SLOT_ITEM = Enum.LootSlotType and Enum.LootSlotType.Item or 1
local SLOT_NONE = Enum.LootSlotType and Enum.LootSlotType.None or 0
local KEYRING = Enum.BagIndex and Enum.BagIndex.Keyring
local REAGENT = Enum.BagIndex and Enum.BagIndex.ReagentBag

local function OtherLooterLoaded()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
    return loaded and loaded("SpeedyAutoLoot") or false
end
F.OtherLooterLoaded = OtherLooterLoaded

-------------------------------------------------------------------------------
-- Does the item fit into the bags?
-------------------------------------------------------------------------------
local function HasKeyring()
    if IsKeyRingEnabled then return IsKeyRingEnabled() end
    if C_ActionBar and C_ActionBar.ShouldShowKeyring then return C_ActionBar.ShouldShowKeyring() end
    return false
end

local function Fits(link, quantity)
    if not link then return true end
    local stackSize, _, _, _, _, _, _, _, _, isReagent = select(8, C_Item.GetItemInfo(link))
    local family = C_Item.GetItemFamily(link)
    if KEYRING and family == 256 and HasKeyring() and C_Container.GetContainerNumFreeSlots(KEYRING) > 0 then
        return true
    end
    local have = C_Item.GetItemCount(link)
    if stackSize and have > 0 and stackSize > 1 and ((stackSize - have) % stackSize) >= (quantity or 1) then
        return true
    end
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
        local free, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
        if free and free > 0 then
            if bag == REAGENT then
                if isReagent then return true end
            elseif not bagFamily or bagFamily == 0 or (family and bit.band(family, bagFamily) > 0) then
                return true
            end
        end
    end
    return false
end

-------------------------------------------------------------------------------
-- Loot window: hidden while looting, shown when something is left
-------------------------------------------------------------------------------
local function HideLootFrame()
    if LootFrame and LootFrame:IsEventRegistered("LOOT_OPENED") then
        LootFrame:SetParent(hidden)
        lootFrameHidden = true
    end
end

local function RestoreLootFrame()
    if lootFrameHidden and LootFrame then
        LootFrame:SetParent(UIParent)
        LootFrame:SetFrameStrata("HIGH")
        lootFrameHidden = false
    end
end

local function ShowLootFrame()
    if not (LootFrame and LootFrame:IsEventRegistered("LOOT_OPENED")) then return end
    RestoreLootFrame()
    if GetCVarBool("lootUnderMouse") then
        local x, y = GetCursorPosition()
        local s = LootFrame:GetEffectiveScale()
        LootFrame:ClearAllPoints()
        LootFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 40, y / s + 20)
    end
    LootFrame:Raise()
end

-------------------------------------------------------------------------------
-- Looting
-------------------------------------------------------------------------------
local function SetThreshold()
    threshold = 10
    if not IsInGroup() then return end
    local ok, method = pcall(C_PartyInfo.GetLootMethod)
    local M = Enum.LootMethod
    if ok and M and (method == M.Group or method == M.Needbeforegreed or method == M.Masterlooter) then
        threshold = GetLootThreshold() or 10
    end
end

local function LootOne(slot)
    local slotType = GetLootSlotType(slot)
    if slotType == SLOT_NONE then return true end
    local quantity, _, quality, locked = select(3, GetLootSlotInfo(slot))
    if locked or (slotType == SLOT_ITEM and quality and quality >= threshold) then
        anyLocked = true
        return false
    end
    if slotType ~= SLOT_ITEM or Fits(GetLootSlotLink(slot), quantity) then
        LootSlot(slot)
        return true
    end
    return false
end

local function Stop()
    if ticker then ticker:Cancel(); ticker = nil end
end

local function StartLooting(num)
    Stop()
    local ms = db().interval or 0
    if ms <= 0 then
        for slot = num, 1, -1 do
            if not LootOne(slot) then failure = true end
        end
        if failure then ShowLootFrame() end
        return
    end
    local slot = num
    ticker = C_Timer.NewTicker(ms / 1000, function()
        if slot >= 1 then
            if not LootOne(slot) then failure = true end
            slot = slot - 1
        else
            if failure then ShowLootFrame() end
            Stop()
        end
    end, num + 1)
end

local function OnLootReady(autoLoot)
    looting = true
    if autoState == nil then
        autoState = autoLoot or (GetCVarBool("autoLootDefault") ~= IsModifiedClick("AUTOLOOTTOGGLE"))
    end
    local num = GetNumLootItems()
    if num == 0 or lastNum == num then return end
    if IsFishingLoot() and db().fishingSound then
        PlaySound(SOUNDKIT.FISHING_REEL_IN, "master")
    end
    if autoState then
        SetThreshold()
        StartLooting(num)
    else
        ShowLootFrame()
    end
    lastNum = num
end

local function OnLootClosed()
    looting, lastNum, autoState, failure, anyLocked, soundPlayed = false, nil, nil, false, false, false
    Stop()
    HideLootFrame()
end

local FULL = { [ERR_INV_FULL or "?"] = true, [ERR_ITEM_MAX_COUNT or "?"] = true, [ERR_LOOT_ROLL_PENDING or "?"] = true }

local function OnError(_, message)
    if not (looting and FULL[message]) then return end
    ShowLootFrame()
    if message ~= ERR_LOOT_ROLL_PENDING and db().fullSound and not soundPlayed and not anyLocked then
        soundPlayed = true
        PlaySound(db().fullSoundID or 139, "master")
    end
end

ev:SetScript("OnEvent", function(_, event, ...)
    if event == "LOOT_READY" or event == "LOOT_OPENED" then OnLootReady(...)
    elseif event == "LOOT_CLOSED" then OnLootClosed()
    elseif event == "UI_ERROR_MESSAGE" then OnError(...)
    end
end)

local EVENTS = { "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "UI_ERROR_MESSAGE" }

-------------------------------------------------------------------------------
-- On / off
-------------------------------------------------------------------------------
-- Edit Mode must still be able to show the loot window to move it.
local editHooked = false
local function HookEditMode()
    if editHooked or not (LootFrame and type(LootFrame.UpdateShownState) == "function") then return end
    editHooked = true
    hooksecurefunc(LootFrame, "UpdateShownState", function(self)
        if not lootFrameHidden and not self.isInEditMode then return end
        if self.isInEditMode then self:SetParent(UIParent) else self:SetParent(hidden) end
    end)
end

function F.Update()
    local on = db().enabled and not OtherLooterLoaded()
    if on then HookEditMode() end
    for _, e in ipairs(EVENTS) do
        if on then ev:RegisterEvent(e) else ev:UnregisterEvent(e) end
    end
    if on then
        if not looting then HideLootFrame() end
        if db().alwaysAutoLoot then SetCVar("autoLootDefault", "1") end
    else
        Stop()
        RestoreLootFrame()
    end
end

function F.Init()
    if db().enabled then F.Update() end
end
