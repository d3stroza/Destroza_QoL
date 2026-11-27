-- Destroza QoL - Settings window (opened from the minimap button)
local _, ns = ...

local frame
local checks = {}
local keyBox

local function Flat(f, r, g, b, a)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(r, g, b, a)
    f:SetBackdropBorderColor(0, 0, 0, 1)
end

local function AddCheck(key, label, tip, y, indent)
    local cb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", 14 + (indent or 0), y)
    cb.text = cb.text or cb.Text
    if cb.text then cb.text:SetText(label); cb.text:SetFontObject("GameFontHighlight") end
    cb:SetScript("OnClick", function(self)
        local v = self:GetChecked() and true or false
        if key == "hideMinimap" then
            ns.db.minimap.hide = v
            ns.UpdateMinimapButton()
        elseif key:sub(1, 5) == "role." then
            ns.db.role[key:sub(6)] = v
            ns.UpdateAutoRole()
        else
            ns.db.invite[key] = v
            ns.UpdateAutoInvite()
        end
        ns.RefreshOptions()
    end)
    cb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(label, 1, 1, 1)
        GameTooltip:AddLine(tip, 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", GameTooltip_Hide)
    checks[key] = cb
end

function ns.RefreshOptions()
    if not (frame and frame:IsShown()) then return end
    local o = ns.db.invite
    for _, k in ipairs({ "enabled", "friends", "bnet", "guild", "everyone", "notify" }) do
        checks[k]:SetChecked(o[k])
    end
    checks.hideMinimap:SetChecked(ns.db.minimap.hide)
    local r = ns.db.role
    checks["role.enabled"]:SetChecked(r.enabled)
    checks["role.backToDamage"]:SetChecked(r.backToDamage)
    checks["role.notify"]:SetChecked(r.notify)
    for _, k in ipairs({ "role.backToDamage", "role.notify" }) do
        checks[k]:SetEnabled(r.enabled)
        checks[k]:SetAlpha(r.enabled and 1 or 0.45)
    end
    -- Who-filters do nothing while Everyone is on or the feature is off.
    local whoOn = o.enabled and not o.everyone
    for _, k in ipairs({ "friends", "bnet", "guild" }) do
        checks[k]:SetEnabled(whoOn)
        checks[k]:SetAlpha(whoOn and 1 or 0.45)
    end
    for _, k in ipairs({ "everyone", "notify" }) do
        checks[k]:SetEnabled(o.enabled)
        checks[k]:SetAlpha(o.enabled and 1 or 0.45)
    end
    if not keyBox:HasFocus() then keyBox:SetText(o.keywords) end
end

local function SaveKeywords()
    local t = strtrim(keyBox:GetText() or "")
    if t == "" then t = "inv, invite" end
    ns.db.invite.keywords = t
    ns.UpdateAutoInvite()
end

local function Build()
    frame = CreateFrame("Frame", "Destroza_QoLOptions", UIParent, "BackdropTemplate")
    frame:SetSize(380, 470)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetClampedToScreen(true)
    Flat(frame, 0.05, 0.05, 0.06, 0.95)
    tinsert(UISpecialFrames, frame:GetName()) -- Escape closes it

    local bar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT"); bar:SetHeight(26)
    Flat(bar, 0.10, 0.10, 0.12, 1)
    local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", 10, 0)
    title:SetText("Destroza QoL")
    local close = CreateFrame("Button", nil, bar, "UIPanelCloseButton")
    close:SetSize(24, 24)
    close:SetPoint("RIGHT", -1, 0)

    local head = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT", 16, -38)
    head:SetText("Invite from Whispers")

    AddCheck("enabled", "Enable", "Whisper your keyword to get a group invite. Only while you are solo, "
        .. "group leader or assistant, and not while queued in the Dungeon Finder.", -56)

    local kl = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    kl:SetPoint("TOPLEFT", 20, -88)
    kl:SetText("Keywords (comma-separated, whole message, case doesn't matter):")
    keyBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    keyBox:SetSize(330, 20)
    keyBox:SetPoint("TOPLEFT", 26, -104)
    keyBox:SetAutoFocus(false)
    keyBox:SetMaxLetters(100)
    keyBox:SetScript("OnEnterPressed", function(self) SaveKeywords(); self:ClearFocus() end)
    keyBox:SetScript("OnEscapePressed", function(self) self:ClearFocus(); ns.RefreshOptions() end)
    keyBox:SetScript("OnEditFocusLost", SaveKeywords)

    local who = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    who:SetPoint("TOPLEFT", 20, -136)
    who:SetText("Who gets invited")
    AddCheck("friends", "Friends", "Characters on your friend list.", -152, 8)
    AddCheck("bnet", "Battle.net friends", "Battle.net friends who are playing WoW - whispered from their "
        .. "character or through Battle.net.", -176, 8)
    AddCheck("guild", "Guild members", "Members of your guild. A brand-new member may need you to open "
        .. "the guild window (J) once before they are known.", -200, 8)
    AddCheck("everyone", "Everyone", "Anyone who whispers the keyword, friend or not.", -224, 8)

    AddCheck("notify", "Chat message when someone is invited", "Prints a short line in your chat window.", -248)

    local head2 = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head2:SetPoint("TOPLEFT", 16, -284)
    head2:SetText("Auto Role (Warrior)")
    AddCheck("role.enabled", "Tank role while specced Protection",
        "When most of your talent points are in Protection, your role is set to Tank - your group role "
        .. "and your Group Finder roles. Checked on login, on joining a group and when your talents change.", -302)
    AddCheck("role.backToDamage", "Otherwise set role to Damage",
        "Arms or Fury: your role is set back to Damage. Off: it is left as it is.", -326, 8)
    AddCheck("role.notify", "Chat message when the role changes", "Prints a short line in your chat window.", -350, 8)

    AddCheck("hideMinimap", "Hide minimap button",
        "Show it again: /run Destroza_QoLDB.minimap.hide=false ReloadUI()", -388)

    local note = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    note:SetPoint("BOTTOMLEFT", 16, 12)
    note:SetWidth(348)
    note:SetJustifyH("LEFT")
    note:SetText("Turn off Leatrix Plus' \"Invite from whispers\" if you use both, or people get two invites.")

    frame:SetScript("OnShow", ns.RefreshOptions)
end

function ns.OpenOptions()
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() else frame:Show() end
end
