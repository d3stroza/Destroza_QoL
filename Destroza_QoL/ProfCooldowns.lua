-- Destroza QoL - Profession Cooldowns: Naowh's Buff Reminders can show the
-- profession cooldowns (Transmute, Salt Shaker, Mooncloth, Dedicated Study) of
-- your other characters. Characters ticked here never show up there - handy
-- for bank characters. Naowh's own setting and data stay untouched: its list
-- of reminders is filtered just before it is drawn.
local _, ns = ...

local M = {}
ns.ProfCooldowns = M

local function Hidden() return ns.db.profCd.hide end

-- Naowh's own records: [charKey] = { name = "Name", ready = { ... } }
function M.Characters()
    local nf = _G.NaowhForever
    local acc = nf and nf.AccountSettings and nf.AccountSettings()
    local recs = acc and type(acc.professionCooldowns) == "table" and acc.professionCooldowns or {}
    local list, seen = {}, {}
    for key, rec in pairs(recs) do
        if type(rec) == "table" then
            list[#list + 1] = { key = key, name = rec.name or key:match("^[^-]+") or key }
            seen[key] = true
        end
    end
    -- excluded characters whose record is gone (no cooldown right now) stay listed
    for key in pairs(Hidden()) do
        if not seen[key] then list[#list + 1] = { key = key, name = key:match("^[^-]+") or key } end
    end
    table.sort(list, function(a, b) return a.key < b.key end)
    return list
end

local myKey
local function MyKey()
    if not myKey then
        local nf = _G.NaowhForever
        myKey = nf and nf.CharKey and nf.CharKey()
    end
    return myKey
end

local function Filter(list)
    if type(list) ~= "table" then return list end
    local hide = Hidden()
    if not next(hide) then return list end
    for i = #list, 1, -1 do
        local key = list[i].key
        local rest = type(key) == "string" and key:match("^profession:(.+)$")
        if rest then
            local char = rest:match("^(.*):[^:]+$")   -- other characters: profession:<char>:<cooldown>
            if hide[char or MyKey() or ""] then table.remove(list, i) end
        end
    end
    return list
end

local hooked
local function Hook()
    if hooked then return end
    local nf = _G.NaowhForever
    local R = nf and nf.AuraBuffs and nf.AuraBuffs.Buffs
    if not (R and type(R.Collect) == "function") then return end
    hooked = true
    local orig = R.Collect
    R.Collect = function(...) return Filter(orig(...)) end
end

function M.Init()
    Hook()
    if hooked then return end
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self)
        Hook()
        if hooked then self:UnregisterAllEvents() end
    end)
end
