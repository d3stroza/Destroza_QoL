-- Move search matches (like Baganator's transfer button): while the bank or
-- the mailbox's Send tab is open and the EllesmereUI bag search holds text,
-- a button above the bags moves every bag item that matches the search into
-- the bank, or attaches it to the mail (unbound items, up to 12).
-- Uses the game's own search result (isFiltered), so it matches exactly what
-- the bags show. Nothing runs while bank and mail are closed.
local _, ns = ...
local W = ns.W
local M = {}
ns.MoveMatches = M

local btn, busy
local STEP = 0.08          -- seconds between two moves (the server needs a moment)

local function DB() return ns.db end

local function SearchText()
    local bags = _G.EUI_Bags
    return bags and bags._appliedSearch or ""
end

local function Target()
    if SendMailFrame and SendMailFrame:IsVisible() then return "mail" end
    if (BankFrame and BankFrame:IsShown()) or (_G.EUI_BankFrame and _G.EUI_BankFrame:IsShown()) then return "bank" end
end

local function LastBag()
    return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

local function AttachedCount()
    local n = 0
    for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
        if GetSendMailItem and GetSendMailItem(i) then n = n + 1 end
    end
    return n
end

-- bag slots that match the current search
local function Matches(target)
    local out = {}
    if SearchText() == "" then return out end
    local bags = _G.EUI_Bags
    for bag = 0, LastBag() do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and bags and bags.ApplyBindKeyword then bags.ApplyBindKeyword(info, bag, slot) end
            if info and not info.isFiltered and not info.isLocked
                and not (target == "mail" and info.isBound) then
                out[#out + 1] = { bag, slot }
            end
        end
    end
    return out
end

local function Paint()
    if not btn then return end
    local target = DB().moveMatches and Target()
    if not target or SearchText() == "" or InCombatLockdown() then btn:Hide(); return end
    local n = #Matches(target)
    if target == "mail" then n = math.min(n, (ATTACHMENTS_MAX_SEND or 12) - AttachedCount()) end
    btn.target, btn.count = target, n
    btn.text:SetText(busy and "Moving..." or
        ((target == "mail" and "Attach %d to mail" or "Move %d to bank"):format(n)))
    btn:SetEnabled(n > 0 and not busy)
    btn:Show()
end

local function Run()
    local target = Target()
    if not target or busy or InCombatLockdown() then return end
    local list = Matches(target)
    if target == "mail" then
        local room = (ATTACHMENTS_MAX_SEND or 12) - AttachedCount()
        while #list > room do table.remove(list) end
    end
    if #list == 0 then return end
    busy = true
    Paint()
    local i, moved = 0, 0
    local function Next()
        i = i + 1
        local e = list[i]
        if not e or Target() ~= target or InCombatLockdown() then
            busy = false
            if ns.Print then ns.Print(("%s %d item(s)."):format(target == "mail" and "Attached" or "Moved to the bank:", moved)) end
            Paint()
            return
        end
        local info = C_Container.GetContainerItemInfo(e[1], e[2])
        if info and not info.isLocked then
            C_Container.UseContainerItem(e[1], e[2])
            moved = moved + 1
        end
        C_Timer.After(STEP, Next)
    end
    Next()
end

local function Build()
    local bags = _G.EUI_Bags
    if btn or not bags then return end
    btn = W.Button(bags, "", 150, 22, Run,
        "Moves every bag item that matches the bag search into the bank, or attaches it to the mail you are writing (unbound items, up to 12 attachments).")
    btn:SetPoint("BOTTOMRIGHT", bags, "TOPRIGHT", 0, 4)
    btn:SetFrameStrata(bags:GetFrameStrata())
    btn:Hide()
    bags:HookScript("OnShow", Paint)
    bags:HookScript("OnHide", function() btn:Hide() end)
end

-- While bank or mail is open, look again every second: switching the mailbox
-- tab (Inbox / Send Mail) has no event of its own.
local ticker
local function Watch(on)
    if on and not ticker then
        ticker = C_Timer.NewTicker(1, function() if not busy then Paint() end end)
    elseif not on and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

local hooked
local function HookTabs()
    if hooked or not SendMailFrame then return end
    hooked = true
    SendMailFrame:HookScript("OnShow", function() C_Timer.After(0.05, Paint) end)
    SendMailFrame:HookScript("OnHide", function() C_Timer.After(0.05, Paint) end)
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event)
    if event == "BANKFRAME_OPENED" or event == "MAIL_SHOW" then
        Build()
        HookTabs()
        Watch(true)
        ev:RegisterEvent("INVENTORY_SEARCH_UPDATE")
        ev:RegisterEvent("BAG_UPDATE_DELAYED")
        ev:RegisterEvent("MAIL_SEND_INFO_UPDATE")
        C_Timer.After(0.2, Paint)
    elseif event == "BANKFRAME_CLOSED" or event == "MAIL_CLOSED" then
        ev:UnregisterEvent("INVENTORY_SEARCH_UPDATE")
        ev:UnregisterEvent("BAG_UPDATE_DELAYED")
        ev:UnregisterEvent("MAIL_SEND_INFO_UPDATE")
        busy = false
        Watch(false)
        if btn then btn:Hide() end
    else
        Paint()
    end
end)

function M.Apply()
    ev:UnregisterAllEvents()
    if DB().moveMatches then
        for _, e in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED" }) do
            pcall(ev.RegisterEvent, ev, e)
        end
    elseif btn then
        btn:Hide()
    end
end

-- /dqol move: says why the button shows or not.
function M.Debug()
    local bags = _G.EUI_Bags
    local target = Target()
    ns.Print(("Move matches: option %s, EUI bags %s, target %s, search \"%s\", button %s, matches %d.")
        :format(DB().moveMatches and "on" or "off",
            bags and (bags:IsShown() and "shown" or "hidden") or "missing",
            target or "none", SearchText(),
            btn and (btn:IsShown() and "shown" or "hidden") or "not built",
            target and #Matches(target) or 0))
    Build(); HookTabs(); Paint()
end

function M.Init()
    M.Apply()
    HookTabs()
end
