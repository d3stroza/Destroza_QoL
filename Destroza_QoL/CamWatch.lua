-- Camera detective: you hold the right mouse button and drag, but the camera
-- does not turn (no mouselook). Then something else had the mouse. Prints
-- which frame it was: name, addon and file, strata, size, how visible it is.
-- Costs nothing until you press the right mouse button.
local _, ns = ...
local M = {}
ns.CamWatch = M

local MOVE_PX = 16      -- cursor moved this far without mouselook = failed turn
local WINDOW  = 0.8     -- held this long without turning = report too
local REPEAT  = 30      -- the same frame is reported at most every 30 s

local watcher = CreateFrame("Frame")
watcher:Hide()
local startX, startY, startT
local lastSaid = {}

local function DB() return ns.db.camWatch end

local function Foci()
    if GetMouseFoci then return GetMouseFoci() end
    return { GetMouseFocus and GetMouseFocus() }
end

local function SourceOf(obj)
    if not obj or not obj.GetSourceLocation then return nil end
    local ok, src = pcall(obj.GetSourceLocation, obj)
    return ok and src or nil
end

local function AddonOf(src)
    return src and src:match("[Aa]dd[Oo]ns[/\\]([^/\\]+)") or nil
end

local function NameOf(obj)
    if obj.GetDebugName then
        local ok, n = pcall(obj.GetDebugName, obj)
        if ok and n and n ~= "" then return n end
    end
    return (obj.GetName and obj:GetName()) or tostring(obj)
end

-- first named frame above it (an anonymous frame says little by itself)
local function NamedParent(obj)
    local p = obj.GetParent and obj:GetParent()
    while p do
        local n = p.GetName and p:GetName()
        if n and n ~= "UIParent" then return n end
        p = p.GetParent and p:GetParent()
    end
end

-- Who stopped mouselook last (an addon calling MouselookStop while you turn)
local lastStop
local stuckUp, rightOpen
hooksecurefunc("MouselookStop", function()
    local st = debugstack and debugstack(3, 3, 0) or ""
    lastStop = { t = GetTime(), addon = AddonOf(st) or "?", where = st:match("[^\n]+") or "" }
end)

local function Report(obj, kind)
    local key, lines = "world", {}
    if kind == "stopped" then
        key = "stopped"
        local who = lastStop and GetTime() - lastStop.t < 1.5 and lastStop
        lines[1] = "camera stopped turning while you held the right mouse button"
            .. (who and (" - MouselookStop by addon |cffffd100" .. who.addon .. "|r") or " - nothing called MouselookStop (game/OS lost the button?)")
        if who and who.where ~= "" then lines[2] = "   " .. who.where end
    elseif not obj or obj == WorldFrame then
        local why = {}
        if GetCursorInfo and GetCursorInfo() then why[#why + 1] = "something is on the cursor (" .. tostring(GetCursorInfo()) .. ")" end
        if SpellIsTargeting and SpellIsTargeting() then why[#why + 1] = "a spell waits for a target" end
        if stuckUp then why[#why + 1] = "the previous right click never got its release (game may think the button is still down)" end
        if #why == 0 then why[1] = "no frame had the mouse - the game itself did not start turning" end
        lines[1] = (kind == "held" and "right button held, no turning: " or "camera did not turn: ") .. table.concat(why, ", ")
        -- context, to see what these moments have in common
        local ctx = {}
        ctx[#ctx + 1] = ("%d fps"):format(GetFramerate and GetFramerate() or 0)
        if InCombatLockdown and InCombatLockdown() then ctx[#ctx + 1] = "in combat" end
        if IsMounted and IsMounted() then ctx[#ctx + 1] = "mounted" end
        if UnitExists("mouseover") then ctx[#ctx + 1] = "over a unit: " .. (UnitName("mouseover") or "?") end
        for _, n in ipairs({ "MerchantFrame", "AuctionHouseFrame", "AuctionFrame", "MailFrame", "GossipFrame", "QuestFrame", "BankFrame", "LootFrame" }) do
            if _G[n] and _G[n].IsShown and _G[n]:IsShown() then ctx[#ctx + 1] = n .. " open" end
        end
        if IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then ctx[#ctx + 1] = "modifier held" end
        lines[2] = "   " .. table.concat(ctx, ", ")
    else
        key = NameOf(obj)
        local src = SourceOf(obj)
        local addon = AddonOf(src) or (obj.IsForbidden and obj:IsForbidden() and "Blizzard (forbidden)") or "?"
        local w, h = obj:GetSize()
        local alpha = obj.GetEffectiveAlpha and obj:GetEffectiveAlpha() or 1
        lines[1] = ("camera did not turn - you pressed on |cffffd100%s|r (addon: |cffffd100%s|r)"):format(key, addon)
        lines[2] = ("   %s %s, %dx%d, visible %d%%%s"):format(obj:GetFrameStrata() or "?", obj:GetFrameLevel() or 0,
            math.floor((w or 0) + 0.5), math.floor((h or 0) + 0.5), math.floor(alpha * 100 + 0.5),
            NamedParent(obj) and (", inside " .. NamedParent(obj)) or "")
        if src then lines[3] = "   " .. src end
    end
    local now = GetTime()
    if lastSaid[key] and now - lastSaid[key] < REPEAT then return end
    lastSaid[key] = now
    for _, l in ipairs(lines) do ns.Print(l) end
    local log = DB().log
    table.insert(log, 1, date("%d.%m. %H:%M") .. "  " .. table.concat(lines, " | "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    while #log > 10 do table.remove(log) end
end

local looked, downFocus
watcher:SetScript("OnUpdate", function(self)
    local held = IsMouseButtonDown("RightButton")
    -- released (the game may swallow GLOBAL_MOUSE_UP after turning the camera)
    if not held then rightOpen = nil; self:Hide(); return end
    if IsMouselooking() then
        looked = true
        return
    end
    -- turning had started and stopped although the button is still down
    if looked then
        self:Hide()
        Report(nil, "stopped")
        return
    end
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    if math.abs(x - startX) / s + math.abs(y - startY) / s >= MOVE_PX then
        self:Hide()
        Report(downFocus)
    elseif GetTime() - startT > WINDOW then
        -- held still without turning: report too (the cursor may be frozen)
        self:Hide()
        Report(downFocus, "held")
    end
end)

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, button)
    if button ~= "RightButton" or not DB().enabled then return end
    if event == "GLOBAL_MOUSE_UP" then rightOpen = nil; return end
    -- a new press while the last one never got its release
    stuckUp = rightOpen
    rightOpen = true
    -- the frame under the mouse when the button went down decides whether
    -- the camera turns, not where the cursor is later
    local f = Foci()[1]
    downFocus = (f and f ~= WorldFrame) and f or nil
    startX, startY = GetCursorPosition()
    startT = GetTime()
    looked = nil
    watcher:Show()
end)

function M.Apply()
    if DB().enabled then
        pcall(events.RegisterEvent, events, "GLOBAL_MOUSE_DOWN")
        pcall(events.RegisterEvent, events, "GLOBAL_MOUSE_UP")
    else events:UnregisterAllEvents(); watcher:Hide() end
end

function M.Init() M.Apply() end
