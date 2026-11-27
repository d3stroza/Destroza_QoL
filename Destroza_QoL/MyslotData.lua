-- Destroza QoL - Myslot: saved profiles, backups, export/import around the
-- Myslot core (Destroza_QoL_Myslot - Apache 2.0, by Boshi Lian). Strings are the
-- same as Myslot's, so old Myslot strings import and ours work in Myslot.
-- The core is load on demand: it is loaded the first time you export, import,
-- save, share or remove something - never at login.
local _, ns = ...

local D = {}
ns.MS = D

local M -- the Myslot core, once loaded

local function Core()
    if M then return M end
    local load = (C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
    local ok, reason = load("Destroza_QoL_Myslot")
    M = _G.Destroza_QoL_MyslotCore
    if not M then
        ns.Print("Could not load Destroza_QoL_Myslot (" .. tostring(reason or "missing")
            .. ") - it has to be installed and enabled in the AddOns list.")
        return nil
    end
    -- Shared profiles from chat links land in the text box (share.lua calls this).
    function M:ShowImportText(text, title)
        if ns.ShowMyslotText then ns.ShowMyslotText(text, title) end
    end
    return M
end
D.Core = Core

local BACKUPS = 3

-- Myslot option tables. ignore* = true: that part is left out.
-- Action bar pages: 1-2 main, 3 right, 4 left, 5 bottom right, 6 bottom left, 7-10 stance bars.
D.BARS = {
    { 1, "Main bar page 1" }, { 2, "Main bar page 2" },
    { 6, "Bottom left bar" }, { 5, "Bottom right bar" },
    { 3, "Right bar" }, { 4, "Right bar 2" },
    { 7, "Stance bar 1" }, { 8, "Stance bar 2" }, { 9, "Stance bar 3" }, { 10, "Stance bar 4" },
}

function D.NewOpt()
    local bars = {}
    for i = 1, 15 do bars[i] = false end
    return {
        ignoreActionBars = bars,
        ignoreBindings = { KEYBOARD = false, GAMEPAD = false },
        ignoreMacros = { ACCOUNT = false, CHARACTOR = false },
        ignorePetActionBar = false,
        ignoreCooldownManager = true,
        ignoreClickBindings = true,
        ignoreCVars = true,
    }
end

function D.NewClearOpt()
    local bars = {}
    for i = 1, 15 do bars[i] = false end
    return {
        ignoreActionBars = bars,
        ignoreBindings = { KEYBOARD = false, GAMEPAD = false },
        ignoreMacros = { ACCOUNT = false, CHARACTOR = false },
    }
end

local function Store()
    local db = ns.db
    db.myslot = db.myslot or {}
    db.myslot.exports = db.myslot.exports or {}
    db.myslot.backups = db.myslot.backups or {}
    return db.myslot
end
D.Store = Store

function D.Exports() return Store().exports end
function D.Backups() return Store().backups end

function D.Export(opt)
    if InCombatLockdown() then ns.Print("Not in combat."); return end
    if not Core() then return end
    local ok, s = pcall(M.Export, M, opt)
    if not ok then ns.Print("Export failed: " .. tostring(s)); return end
    return s
end

function D.Save(name, value)
    if not value or value == "" then return end
    local list = D.Exports()
    for _, p in ipairs(list) do
        if p.name == name then p.value = value; p.time = time(); return end
    end
    list[#list + 1] = { name = name, value = value, time = time() }
end

function D.Delete(index) table.remove(D.Exports(), index) end

function D.Valid(text)
    if not (text and text ~= "") or not Core() then return false end
    return M:IsValidExportText(text)
end

-- Backs up first (everything the import or the clear touches), then clears,
-- then restores the string. onDone(ok) when finished.
function D.Import(text, opt, clearOpt, allowClear, force, onDone)
    if not Core() then if onDone then onDone(false) end return end
    local msg = M:Import(text, { force = force })
    if not msg then if onDone then onDone(false) end return end

    -- backup
    local bopt = D.NewOpt()
    for k, v in pairs(opt) do
        if type(v) == "table" then bopt[k] = {}; for kk, vv in pairs(v) do bopt[k][kk] = vv end else bopt[k] = v end
    end
    if allowClear then
        for _, key in ipairs({ "ignoreMacros", "ignoreActionBars", "ignoreBindings" }) do
            for kk, vv in pairs(clearOpt[key] or {}) do
                if vv then bopt[key][kk] = false end
            end
        end
    end
    local backup = D.Export(bopt)
    if backup then
        local b = D.Backups()
        b[#b + 1] = { value = backup, time = time() }
        while #b > BACKUPS do table.remove(b, 1) end
        M:Print("Backup saved.")
    elseif not force then
        M:Print("Backup failed - nothing imported.")
        if onDone then onDone(false) end
        return
    end

    if allowClear then
        M:Clear("MACRO", clearOpt.ignoreMacros)
        M:Clear("ACTION", clearOpt.ignoreActionBars)
        if clearOpt.ignoreBindings.KEYBOARD or clearOpt.ignoreBindings.GAMEPAD then
            M:Clear("BINDING", clearOpt.ignoreBindings)
        end
    end

    M:RunAsync(function()
        M:RecoverData(msg, { actionOpt = opt, clearOpt = clearOpt })
    end, function(p) if D.OnProgress then D.OnProgress(p) end end,
    function(ok) if D.OnProgress then D.OnProgress(nil) end; if onDone then onDone(ok) end end)
end

-- "Remove everything": what = ACTION / BINDING / MACRO
function D.ClearAll(what)
    if InCombatLockdown() then ns.Print("Not in combat."); return end
    if not Core() then return end
    local all = {}
    for i = 1, 15 do all[i] = true end
    all.ACCOUNT, all.CHARACTOR, all.KEYBOARD, all.GAMEPAD = true, true, true, true
    M:Clear(what, all)
end

function D.Share(index)
    local p = D.Exports()[index]
    if p and Core() and M.share then M.share.LinkProfile(p.name, p.value) end
end
