-- Destroza QoL - Accept Group Invites
-- Group invites from friends, Battle.net friends or guild members are
-- accepted automatically - only while you are solo and not queued.
-- (Inviting on a whispered keyword was removed: Naowh Forever does that now.)
local _, ns = ...

local strlower, strtrim, strsplit = strlower, strtrim, strsplit

-- Retail-style "secret values": skip what an addon may not read.
local function Readable(v)
    if canaccessvalue then return canaccessvalue(v) end
    return true
end

local function ShortName(name)
    if not name then return nil end
    return (strsplit("-", name, 2))
end

-------------------------------------------------------------------------------
-- Dungeon Finder queue
-------------------------------------------------------------------------------
local function InLFGQueue()
    if not GetLFGMode then return false end
    local cats = { LE_LFG_CATEGORY_LFD, LE_LFG_CATEGORY_LFR, LE_LFG_CATEGORY_RF,
                   LE_LFG_CATEGORY_SCENARIO, LE_LFG_CATEGORY_FLEXRAID }
    for _, cat in ipairs(cats) do
        if cat then
            local ok, mode = pcall(GetLFGMode, cat)
            if ok and mode then return true end
        end
    end
    return false
end

-------------------------------------------------------------------------------
-- Who is allowed?
-------------------------------------------------------------------------------
local function IsCharFriend(name)
    if not (C_FriendList and C_FriendList.GetNumFriends) then return false end
    for i = 1, C_FriendList.GetNumFriends() or 0 do
        local info = C_FriendList.GetFriendInfoByIndex(i)
        if info and info.name and ShortName(info.name) == name then return true end
    end
    return false
end

local function IsBNetFriendChar(name)
    if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendNumGameAccounts) then return false end
    for i = 1, (BNGetNumFriends()) or 0 do
        for j = 1, C_BattleNet.GetFriendNumGameAccounts(i) or 0 do
            local ga = C_BattleNet.GetFriendGameAccountInfo(i, j)
            if ga and ga.clientProgram == (BNET_CLIENT_WOW or "WoW") and ga.characterName == name then
                return true
            end
        end
    end
    return false
end

local function IsGuildMember(name)
    if not IsInGuild() then return false end
    for i = 1, GetNumGuildMembers() or 0 do
        local gName = GetGuildRosterInfo(i)
        if gName and ShortName(gName) == name then return true end
    end
    return false
end

-------------------------------------------------------------------------------
-- Accept group invites from friends / Battle.net friends / guild members
-------------------------------------------------------------------------------
local function IsBNetFriendGUID(guid)
    if guid and C_BattleNet and C_BattleNet.GetAccountInfoByGUID then
        local ok, acc = pcall(C_BattleNet.GetAccountInfoByGUID, guid)
        if ok and acc and acc.isFriend ~= false then return true end
    end
    return false
end

local function AcceptAllowed(name, guid)
    local o = ns.db.accept
    local short = ShortName(name)
    if o.friends and ((guid and C_FriendList and C_FriendList.IsFriend and C_FriendList.IsFriend(guid))
        or IsCharFriend(short)) then return true, "friend" end
    if o.bnet and (IsBNetFriendGUID(guid) or IsBNetFriendChar(short)) then return true, "Battle.net friend" end
    if o.guild and ((guid and _G.IsGuildMember and IsInGuild() and _G.IsGuildMember(guid)) or IsGuildMember(short)) then
        return true, "guild"
    end
    return false
end

-- Friend, Battle.net friend, guild member or in your group - whatever the
-- Accept Group Invites switches say (used by Summons and Block Requests).
function ns.IsKnownPlayer(name, guid)
    if not name or not Readable(name) then return false end
    if guid and not Readable(guid) then guid = nil end
    local short = ShortName(name)
    if (guid and C_FriendList and C_FriendList.IsFriend and C_FriendList.IsFriend(guid)) or IsCharFriend(short) then return true end
    if IsBNetFriendGUID(guid) or IsBNetFriendChar(short) then return true end
    if (guid and _G.IsGuildMember and IsInGuild() and _G.IsGuildMember(guid)) or IsGuildMember(short) then return true end
    if UnitInParty(short) or UnitInRaid(short) then return true end
    return false
end

local acceptFrame = CreateFrame("Frame")
local pendingHide = false
acceptFrame:SetScript("OnEvent", function(self, event, name, _, _, _, _, _, guid)
    if event == "GROUP_ROSTER_UPDATE" then
        -- the invite popup stays up after AcceptGroup(): close it once we're in
        if pendingHide and IsInGroup() then
            pendingHide = false
            StaticPopup_Hide("PARTY_INVITE")
            self:UnregisterEvent("GROUP_ROSTER_UPDATE")
        end
        return
    end
    if not ns.db.accept.enabled or not Readable(name) then return end
    if IsInGroup() or InLFGQueue() then return end   -- don't leave a group or a queue by accident
    local ok, why = AcceptAllowed(name or "", Readable(guid) and guid or nil)
    if not ok then return end
    AcceptGroup()
    pendingHide = true
    self:RegisterEvent("GROUP_ROSTER_UPDATE")
    C_Timer.After(1, function() if pendingHide then StaticPopup_Hide("PARTY_INVITE") end end)
    if ns.db.accept.notify then
        ns.Print("Accepted the group invite from " .. ShortName(name) .. " (" .. why .. ").")
    end
end)

function ns.UpdateAutoAccept()
    if ns.db.accept.enabled then
        acceptFrame:RegisterEvent("PARTY_INVITE_REQUEST")
    else
        acceptFrame:UnregisterEvent("PARTY_INVITE_REQUEST")
    end
end

function ns.InitAutoInvite()
    ns.UpdateAutoAccept()
end
