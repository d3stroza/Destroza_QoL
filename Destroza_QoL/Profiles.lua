-- Destroza QoL - Addon profiles: list the profiles of your addons and switch
-- this character to one. EllesmereUI and Naowh Forever through their own API,
-- the Destroza addons through Destroza Profiles, every other addon that uses
-- AceDB-3.0 through AceDB (data-only stores like RestedXP's RXPDB are hidden).
local _, ns = ...

local P = {}
ns.Profiles = P

local GetNumAddOns = (C_AddOns and C_AddOns.GetNumAddOns) or _G.GetNumAddOns
local GetAddOnInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or _G.GetAddOnInfo
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded

local function Sorted(t)
    table.sort(t, function(a, b) return tostring(a):lower() < tostring(b):lower() end)
    return t
end

-- SavedVariables name -> addon title, from every installed addon's TOC.
local svOwner
local function SVOwner(sv)
    if not svOwner then
        svOwner = {}
        for i = 1, (GetNumAddOns and GetNumAddOns()) or 0 do
            local name, title = GetAddOnInfo(i)
            for _, field in ipairs({ "SavedVariables", "SavedVariablesPerCharacter" }) do
                local list = GetMeta and GetMeta(i, field)
                if list then
                    for v in list:gmatch("[^,%s]+") do
                        svOwner[v] = { name = name, title = (title and title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or name }
                    end
                end
            end
        end
    end
    return svOwner[sv]
end

-------------------------------------------------------------------------------
-- Sources: each returns entries { key, title, note, list(), current(), set(name) }
-------------------------------------------------------------------------------
local function EllesmereSource(out)
    local E = _G.EllesmereUI
    if not (E and E.GetProfileList and E.SwitchProfile and E.GetActiveProfileName) then return end
    out[#out + 1] = {
        key = "ellesmere",
        title = "EllesmereUI",
        note = "Account-wide in EllesmereUI: switching here switches it for every character. Reload afterwards.",
        reload = true,
        list = function()
            local order, profiles = E.GetProfileList()
            local t = {}
            for _, n in ipairs(order or {}) do if profiles and profiles[n] then t[#t + 1] = n end end
            if #t == 0 and profiles then for n in pairs(profiles) do t[#t + 1] = n end; Sorted(t) end
            return t
        end,
        current = function() return E.GetActiveProfileName() end,
        set = function(name) E.SwitchProfile(name) end,
    }
end

local function NaowhSource(out)
    local N = _G.NaowhForever
    if not (N and N.ListProfiles and N.SwitchProfile and N.ActiveProfileName) then return end
    out[#out + 1] = {
        key = "naowh",
        title = "Naowh Forever",
        note = "For this character only.",
        list = function()
            local t = {}
            for _, n in ipairs(N.ListProfiles() or {}) do t[#t + 1] = n end
            return t
        end,
        current = function() return N.ActiveProfileName() end,
        set = function(name) N.SwitchProfile(name) end,
    }
end

-- AceDB stores that hold data, not settings: never offered as a profile.
local HIDE_SV = {
    RXPCComms = true,         -- RestedXP: group / announcement data
    RXPCTrackingData = true,  -- RestedXP: Leveling Tracker statistics
    RXPDB = true,             -- RestedXP: imported guides
}

local function HasProfileDefaults(db)
    return type(db.defaults) == "table" and type(db.defaults.profile) == "table" and next(db.defaults.profile) ~= nil
end

local function AceSources(out)
    local AceDB = _G.LibStub and _G.LibStub("AceDB-3.0", true)
    if not (AceDB and AceDB.db_registry) then return end
    -- SavedVariables table -> its global name
    local svName = {}
    for db in pairs(AceDB.db_registry) do
        if type(db) == "table" and not db.parent and db.sv then svName[db.sv] = false end
    end
    for k, v in pairs(_G) do
        if type(k) == "string" and type(v) == "table" and svName[v] == false then svName[v] = k end
    end
    -- candidates grouped by addon
    local byOwner, ownerOrder = {}, {}
    for db in pairs(AceDB.db_registry) do
        if type(db) == "table" and not db.parent and db.sv and db.GetProfiles and db.SetProfile then
            local sv = svName[db.sv]
            local owner = sv and SVOwner(sv)
            if not (sv and HIDE_SV[sv]) and not (owner and (owner.name:find("^EllesmereUI") or owner.name:find("^NaowhForever"))) then
                local okey = owner and owner.name or (sv or tostring(db))
                if not byOwner[okey] then byOwner[okey] = {}; ownerOrder[#ownerOrder + 1] = okey end
                table.insert(byOwner[okey], { db = db, sv = sv, owner = owner })
            end
        end
    end
    local seen = {}
    for _, okey in ipairs(ownerOrder) do
        local list = byOwner[okey]
        -- an addon with several stores: only the ones with profile settings
        if #list > 1 then
            local withDefaults = {}
            for _, c in ipairs(list) do if HasProfileDefaults(c.db) then withDefaults[#withDefaults + 1] = c end end
            if #withDefaults > 0 then list = withDefaults end
        end
        for _, c in ipairs(list) do
            local db, sv, owner = c.db, c.sv, c.owner
            local title = owner and owner.title or sv or "Unknown addon"
            local key = "ace:" .. (sv or tostring(db))
            if not seen[key] then
                seen[key] = true
                out[#out + 1] = {
                    key = key,
                    title = title,
                    note = sv and ("AceDB profile (" .. sv .. ")") or "AceDB profile",
                    list = function()
                        local t = {}
                        db:GetProfiles(t)
                        return Sorted(t)
                    end,
                    current = function() return db:GetCurrentProfile() end,
                    set = function(name) db:SetProfile(name) end,
                }
            end
        end
    end
end

-- Own addons (Destroza Profiles, account-wide with a Default)
local function DestrozaSources(out)
    local D = _G.DestrozaProfiles
    if not (D and D.Addons) then return end
    for _, id in ipairs(D.Addons()) do
        out[#out + 1] = {
            key = "dz:" .. id,
            title = D.Title(id),
            note = ("Account-wide. Default: %s%s"):format(D.Default(id) or "?",
                D.Own(id) and "  -  this character has its own choice" or ""),
            reload = true,
            list = function() return D.List(id) end,
            current = function() return D.Active(id) end,
            set = function(name) D.Use(id, name, true) end,
        }
    end
end

function P.Sources()
    local out = {}
    pcall(EllesmereSource, out)
    pcall(NaowhSource, out)
    pcall(DestrozaSources, out)
    local first = #out
    pcall(AceSources, out)
    -- AceDB addons alphabetically after the two big ones
    local rest = {}
    for i = first + 1, #out do rest[#rest + 1] = out[i]; out[i] = nil end
    table.sort(rest, function(a, b) return a.title:lower() < b.title:lower() end)
    for _, s in ipairs(rest) do out[#out + 1] = s end
    return out
end

-- Apply picks { [key] = profileName }. Returns changed count, needs reload.
function P.Apply(sources, picks)
    local changed, reload = 0, false
    for _, s in ipairs(sources) do
        local want = picks[s.key]
        if want and want ~= s.current() then
            local ok, err = pcall(s.set, want)
            if ok then
                changed = changed + 1
                if s.reload then reload = true end
                ns.Print(("%s: profile |cffffffff%s|r."):format(s.title, want))
            else
                ns.Print(("%s: could not switch profile (%s)."):format(s.title, tostring(err)))
            end
        end
    end
    return changed, reload
end
