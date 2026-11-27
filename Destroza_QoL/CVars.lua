-- Destroza QoL - CVars: copy every game setting (CVar) that differs from its
-- default as text, and paste it on another character or account.
local _, ns = ...

local C = {}
ns.CVars = C

local HEADER = "!DQCV1!"

-- Session, account or machine bound: never copied.
local SKIP = {
    accountName = true, accountList = true, lastCharacterIndex = true, lastCharacterGuid = true,
    realmList = true, realmName = true, portal = true, lastSelectedRealm = true,
    lastAddonVersion = true, launchCount = true, readContest = true, readTOS = true,
    readEULA = true, readScanning = true, readTerminationWithoutNotice = true,
    seenAsiaCharacterUpgradePopup = true, gxAdapter = true, gxMonitor = true,
    agentUID = true, installLocale = true, lastVoiceChatChannel = true,
    g_activeContextID = true, webChallengeURLTimeout = true,
}

local GetCVar = (C_CVar and C_CVar.GetCVar) or _G.GetCVar
local SetCVar = (C_CVar and C_CVar.SetCVar) or _G.SetCVar
local GetDefault = (C_CVar and C_CVar.GetCVarDefault) or _G.GetCVarDefault
local GetInfo = (C_CVar and C_CVar.GetCVarInfo) or _G.GetCVarInfo

local function AllNames()
    local list = {}
    local getAll = (C_Console and C_Console.GetAllCommands) or _G.ConsoleGetAllCommands
    if not getAll then return list end
    local ok, cmds = pcall(getAll)
    if not ok or type(cmds) ~= "table" then return list end
    local CVAR = Enum and Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0
    for _, c in ipairs(cmds) do
        if c.commandType == CVAR and c.command then list[#list + 1] = c.command end
    end
    table.sort(list, function(a, b) return a:lower() < b:lower() end)
    return list
end

-- Locked / secure / read-only CVars can't be set by addons.
local function Writable(name)
    if not GetInfo then return true end
    local ok, value, default, isStoredServerAccount, isStoredServerCharacter, isLockedFromUser, isSecure, isReadOnly =
        pcall(GetInfo, name)
    if not ok or value == nil then return false end
    if isLockedFromUser or isSecure or isReadOnly then return false end
    return true
end

-- Every changed, copyable CVar: { {name, value}, ... }
function C.Changed()
    local out = {}
    for _, name in ipairs(AllNames()) do
        if not SKIP[name] then
            local ok, value = pcall(GetCVar, name)
            local okD, default = pcall(GetDefault, name)
            if ok and okD and value ~= nil and default ~= nil and value ~= default
                and not value:find("[\r\n]") and Writable(name) then
                out[#out + 1] = { name, value }
            end
        end
    end
    return out
end

function C.Export()
    local list = C.Changed()
    local lines = { HEADER .. " " .. (UnitName("player") or "?") .. " - " .. date("%Y-%m-%d") }
    for _, e in ipairs(list) do lines[#lines + 1] = e[1] .. "=" .. e[2] end
    return table.concat(lines, "\n"), #list
end

function C.Parse(text)
    if type(text) ~= "string" or not text:find(HEADER, 1, true) then return nil end
    local out = {}
    for line in text:gmatch("[^\r\n]+") do
        local name, value = line:match("^%s*([%w_]+)=(.*)$")
        if name then out[#out + 1] = { name, (value:gsub("%s+$", "")) } end
    end
    return out
end

-- Returns applied, unchanged, skipped
function C.Import(text)
    if InCombatLockdown() then
        ns.Print("CVars can't be set in combat.")
        return
    end
    local list = C.Parse(text)
    if not list then
        ns.Print("That is not a Destroza QoL CVar string (it starts with " .. HEADER .. ").")
        return
    end
    local applied, same, skipped = 0, 0, 0
    for _, e in ipairs(list) do
        local name, value = e[1], e[2]
        local ok, cur = pcall(GetCVar, name)
        if SKIP[name] or not ok or cur == nil or not Writable(name) then
            skipped = skipped + 1
        elseif cur == value then
            same = same + 1
        else
            local okSet = pcall(SetCVar, name, value)
            local _, now = pcall(GetCVar, name)
            if okSet and now == value then applied = applied + 1 else skipped = skipped + 1 end
        end
    end
    ns.Print(("CVars: %d applied, %d already set, %d skipped. Some settings only take effect after a /reload.")
        :format(applied, same, skipped))
    return applied, same, skipped
end
