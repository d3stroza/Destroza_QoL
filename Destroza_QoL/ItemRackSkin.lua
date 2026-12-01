-- ItemRack in the EllesmereUI look, through EllesmereUI's own skinning API
-- (EllesmereUI.RegisterSkin): options window, popout menus and the on-screen
-- slot buttons. ItemRack itself is not changed. Runs once at login (and once
-- when ItemRack's options load); no events or tickers afterwards.
-- Off: Destroza_QoL General page, or EUI > Blizzard Skins+ > Third-Party Addons.
local _, ns = ...
local M = {}
ns.ItemRackSkin = M

local S
local done = {}

local function Fade(tex) if tex and tex.SetAlpha then tex:SetAlpha(0) end end

-- square icon + thin border, Blizzard slot art faded
local function IconButton(btn, icon)
    if not btn or not icon or done[btn] then return end
    done[btn] = true
    Fade(btn.GetNormalTexture and btn:GetNormalTexture())
    Fade(btn.GetPushedTexture and btn:GetPushedTexture())
    S.SquareIcon(icon, btn)
end

-- our own panel behind a frame, so ItemRack's backdrop calls can't undo it
local function Backing(frame)
    if frame._dqBack then return frame._dqBack end
    local b = CreateFrame("Frame", nil, frame)
    b:SetAllPoints()
    b:SetFrameLevel(math.max(0, frame:GetFrameLevel()))
    S.Panel(b)
    frame._dqBack = b
    return b
end

local function ClearBackdrop(frame)
    if frame.SetBackdropColor then
        frame:SetBackdropColor(0, 0, 0, 0)
        frame:SetBackdropBorderColor(0, 0, 0, 0)
    end
end

---------------------------------------------------------------- slot buttons
-- Rounded like EllesmereUI's Cooldown Manager icons: Blizzard's cooldown
-- viewer mask, its bevel ring and its rounded swipe (same art, same ring inset).
local CDM_MASK    = "UI-HUD-CoolDownManager-Mask"
local CDM_RING    = "UI-HUD-CoolDownManager-IconOverlay"
local CDM_SWIPE   = "Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"
local RING_X, RING_Y = 0.18, 0.16

local function Atlas(tex, name)
    if EllesmereUI and EllesmereUI.StockAtlas then
        local ok = pcall(EllesmereUI.StockAtlas, tex, name)
        if ok then return end
    end
    tex:SetAtlas(name)
end

local function RoundButton(btn, icon, cd)
    if not btn or not icon or done[btn] then return end
    done[btn] = true
    Fade(btn.GetNormalTexture and btn:GetNormalTexture())
    Fade(btn.GetPushedTexture and btn:GetPushedTexture())
    local border = _G[(btn:GetName() or "") .. "Border"]
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = btn:CreateMaskTexture()
    mask:SetAtlas(CDM_MASK)
    mask:SetAllPoints(btn)
    icon:AddMaskTexture(mask)
    for _, t in ipairs({ btn.GetHighlightTexture and btn:GetHighlightTexture(),
                         btn.GetCheckedTexture and btn:GetCheckedTexture(), border }) do
        if t and t.AddMaskTexture then pcall(t.AddMaskTexture, t, mask) end
    end
    if cd and cd.SetSwipeTexture then pcall(cd.SetSwipeTexture, cd, CDM_SWIPE) end
    local host = CreateFrame("Frame", nil, btn)
    host:SetAllPoints(btn)
    host:EnableMouse(false)
    host:SetFrameLevel(btn:GetFrameLevel() + 5)
    local ring = host:CreateTexture(nil, "OVERLAY", nil, 5)
    Atlas(ring, CDM_RING)
    local function Place()
        local w, h = btn:GetSize()
        ring:ClearAllPoints()
        ring:SetPoint("TOPLEFT", host, "TOPLEFT", -w * RING_X, h * RING_Y)
        ring:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", w * RING_X, -h * RING_Y)
    end
    Place()
    btn:HookScript("OnSizeChanged", Place)
    -- count / hotkey / name above the ring
    for _, suffix in ipairs({ "Count", "HotKey", "Name", "Queue" }) do
        local r = _G[btn:GetName() .. suffix]
        if r and r.SetParent then pcall(r.SetParent, r, host) end
    end
end

local function SkinButtons()
    for i = 0, 20 do
        local n = "ItemRackButton" .. i
        local b = _G[n]
        if b then RoundButton(b, _G[n .. "ItemRackIcon"], _G[n .. "Cooldown"]) end
    end
end

---------------------------------------------------------------- popout menus
local function SkinMenuFrame(frame, hideBorder)
    if not frame then return end
    local back = Backing(frame)
    ClearBackdrop(frame)
    back:SetShown(not hideBorder)
end

local function SkinMenuButton(name)
    local b = _G[name]
    if b then IconButton(b, _G[name .. "Icon"]) end
end

---------------------------------------------------------------- options window
local function Walk(frame, fn)
    for _, c in ipairs({ frame:GetChildren() }) do
        fn(c)
        Walk(c, fn)
    end
end

-- thin track, accent fill up to the thumb, small white thumb
local function SkinSlider(sl)
    if done[sl] then return end
    done[sl] = true
    ClearBackdrop(sl)
    local thumb = sl:GetThumbTexture()
    if thumb then
        thumb:SetTexture(nil)
        thumb:SetColorTexture(1, 1, 1, 0.9)
        thumb:SetSize(6, 12)
    end
    local track = sl:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(4)
    track:SetPoint("LEFT", 0, 0); track:SetPoint("RIGHT", 0, 0)
    track:SetColorTexture(1, 1, 1, 0.12)
    if thumb then
        local fill = sl:CreateTexture(nil, "BORDER")
        fill:SetHeight(4)
        fill:SetPoint("LEFT", track, "LEFT")
        fill:SetPoint("RIGHT", thumb, "CENTER")
        local r, g, b = S.GetAccentColor()
        fill:SetColorTexture(r, g, b, 0.9)
        S.OnLooksChanged(function() local r2, g2, b2 = S.GetAccentColor(); fill:SetColorTexture(r2, g2, b2, 0.9) end)
    end
    local name = sl:GetName()
    if name then
        if _G[name .. "Min"] then S.Font(_G[name .. "Min"]) end
        if _G[name .. "Max"] then S.Font(_G[name .. "Max"]) end
    end
end

-- list rows: section titles in the accent colour over a thin accent line
-- instead of the gold text on a grey gradient
local function SkinListRow(row)
    local name = row:GetName()
    if not name or done[row] then return end
    done[row] = true
    local label, under = _G[name .. "Label"], _G[name .. "Underline"]
    if label then
        S.Font(label)
        local r, g, b = S.GetAccentColor()
        label:SetTextColor(r, g, b)
    end
    if _G[name .. "CheckText"] then S.Font(_G[name .. "CheckText"]) end
    if _G[name .. "NumberLabel"] then S.Font(_G[name .. "NumberLabel"]) end
    if under then
        under:SetAlpha(0)
        local line = row:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("BOTTOMLEFT", 0, 1); line:SetPoint("BOTTOMRIGHT", 0, 1)
        local r, g, b = S.GetAccentColor()
        line:SetColorTexture(r, g, b, 0.6)
        local function Sync() line:SetShown(under:IsShown()) end
        hooksecurefunc(under, "Show", Sync)
        hooksecurefunc(under, "Hide", Sync)
        hooksecurefunc(under, "SetShown", Sync)
        Sync()
    end
    -- ItemRack swaps the check box art on mouse down/up; keep it faded
    local check = _G[name .. "CheckButton"]
    if check then
        local function Refade()
            local n = check:GetNormalTexture(); if n then n:SetAlpha(0) end
        end
        row:HookScript("OnMouseDown", Refade)
        row:HookScript("OnMouseUp", Refade)
    end
end

local function SkinOptions()
    local opt = _G.ItemRackOptFrame
    if not opt or done[opt] then return end
    done[opt] = true
    ClearBackdrop(opt)
    S.Shell(opt, { noTopBar = true })
    if _G.ItemRackOptClose then
        Fade(_G.ItemRackOptClose:GetNormalTexture()); Fade(_G.ItemRackOptClose:GetPushedTexture())
        S.CloseButton(_G.ItemRackOptClose)
    end
    if _G.ItemRackOptFrameTitle then S.Font(_G.ItemRackOptFrameTitle) end

    -- tabs: ItemRack marks the open tab by disabling it
    local function PaintTabs()
        if not S.SetTabSelection then return end
        for i = 1, 4 do
            local t = _G["ItemRackOptTab" .. i]
            if t then S.SetTabSelection(t, not t:IsEnabled()) end
        end
    end
    for i = 1, 4 do
        local t = _G["ItemRackOptTab" .. i]
        if t then S.Tab(t) end
    end
    if ItemRackOpt and ItemRackOpt.TabOnClick then hooksecurefunc(ItemRackOpt, "TabOnClick", PaintTabs) end
    PaintTabs()

    Walk(opt, function(c)
        local name = c.GetName and c:GetName()
        local t = c:GetObjectType()
        if t == "Slider" then
            SkinSlider(c)
            return
        end
        if name and name:match("^ItemRackOptList%d+$") then SkinListRow(c) end
        if t == "ScrollFrame" then
            local bar = name and _G[name .. "ScrollBar"] or c.ScrollBar
            if bar then S.ScrollBar(bar) end
        elseif t == "EditBox" then
            if name then
                Fade(_G[name .. "TextureLeft"]); Fade(_G[name .. "TextureRight"]); Fade(_G[name .. "TextureMiddle"])
                Fade(_G[name .. "Left"]); Fade(_G[name .. "Right"]); Fade(_G[name .. "Middle"])
            end
            S.EditBox(c)
        elseif t == "CheckButton" or t == "Button" then
            local icon = name and _G[name .. "Icon"]
            if icon and icon.GetObjectType and icon:GetObjectType() == "Texture" and (c:GetWidth() or 0) <= 40 then
                IconButton(c, icon)
            elseif t == "CheckButton" and (c.Text or (name and _G[name .. "Text"])) and (c:GetWidth() or 0) <= 32 then
                S.Checkbox(c)
            elseif c.Left and c.Middle and c.Right then        -- UIPanelButton family
                S.Button(c)
                S.WhiteButtonLabel(c)
            elseif name and _G[name .. "TextureLeft"] then     -- ItemRack's dropdowns
                Fade(_G[name .. "TextureLeft"]); Fade(_G[name .. "TextureRight"]); Fade(_G[name .. "TextureMiddle"])
                Backing(c)
            end
        elseif t == "Frame" and c.SetBackdrop and name and name ~= "ItemRackOptVersionBadge" then
            -- sub pages and list boxes: drop the gradient and the tooltip border
            ClearBackdrop(c)
            S.FadeRegions(c)
            local back = Backing(c)
            back:SetFrameLevel(c:GetFrameLevel())
        end
    end)
end

---------------------------------------------------------------- setup
local function Skin(api)
    S = api
    SkinButtons()
    SkinMenuFrame(_G.ItemRackMenuFrame)
    SkinMenuFrame(_G.ItemRackPinnedMenuFrame)
    if ItemRack then
        if ItemRack.ApplyMenuFrameBackdrop then
            hooksecurefunc(ItemRack, "ApplyMenuFrameBackdrop", SkinMenuFrame)
        end
        if ItemRack.CreateMenuButton then
            hooksecurefunc(ItemRack, "CreateMenuButton", function(idx, itemID, viewKey)
                SkinMenuButton(((viewKey == "pinned") and "ItemRackPinnedMenu" or "ItemRackMenu") .. idx)
            end)
        end
    end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if loaded and loaded("ItemRackOptions") then
        SkinOptions()
    else
        local f = CreateFrame("Frame")
        f:RegisterEvent("ADDON_LOADED")
        f:SetScript("OnEvent", function(self, _, name)
            if name == "ItemRackOptions" then
                self:UnregisterAllEvents()
                SkinOptions()
            end
        end)
    end
end

function M.Init()
    if not ns.db.itemRackSkin then return end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not (loaded and loaded("ItemRack")) then return end
    if not (EllesmereUI and EllesmereUI.RegisterSkin) then return end
    EllesmereUI.RegisterSkin("ItemRack", function(api)
        local ok, err = pcall(Skin, api)
        if not ok and ns.Print then ns.Print("ItemRack skin: " .. tostring(err)) end
    end)
end
