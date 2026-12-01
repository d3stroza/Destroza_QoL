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
local function SkinButtons()
    for i = 0, 20 do
        local b = _G["ItemRackButton" .. i]
        if b then IconButton(b, _G["ItemRackButton" .. i .. "ItemRackIcon"]) end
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
