-- Destroza QoL - Notes: to-do lists (one for the account, one per character)
-- and item notes. Item notes: hover an item and press the hotkey (Key
-- Bindings > AddOns, Alt+N by default) - a small popup at the item shows the
-- note to edit, colour or delete; the note shows in the item's tooltip.
-- Everything is account-wide.
local _, ns = ...
local W = ns.W

local M = {}
ns.Notes = M

BINDING_HEADER_DESTROZAQOL = "Destroza QoL"
BINDING_NAME_DESTROZAQOL_ITEMNOTE = "Item note for the item under the mouse"
local BIND = "DESTROZAQOL_ITEMNOTE"
local DEFAULT_KEY = "ALT-N"
local NOTE_ICON = "|TInterface\\Icons\\INV_Misc_Note_01:12:12:0:0:64:64:5:59:5:59|t "

M.COLORS = {
    { "ffd200", "Yellow" }, { "ffffff", "White" }, { "40ff40", "Green" }, { "66ccff", "Blue" },
    { "ff9933", "Orange" }, { "ff5050", "Red" }, { "c080ff", "Purple" },
}
M.DEFAULT_COLOR = "ffd200"

-------------------------------------------------------------------------------
-- Characters and lists
-------------------------------------------------------------------------------
function M.CharKey()
    return UnitName("player") .. "-" .. (GetRealmName() or "?")
end

function M.List(key)
    local lists = ns.db.notes.lists
    if not lists[key] then lists[key] = {} end
    return lists[key]
end

-- Free text of one note pad. Old to-do lists (before v1.23.3) become lines:
-- "[ ] text" or a greyed "[x] text".
function M.Text(key)
    local n = ns.db.notes
    n.text = n.text or {}
    if n.text[key] == nil then
        local old = n.lists and n.lists[key]
        local lines = {}
        for _, it in ipairs(old or {}) do
            lines[#lines + 1] = it.done and ("|cff808080[x] " .. it.text .. "|r") or ("[ ] " .. it.text)
        end
        n.text[key] = table.concat(lines, "\n")
        if n.lists then n.lists[key] = nil end
    end
    return n.text[key]
end

function M.SetText(key, text)
    ns.db.notes.text = ns.db.notes.text or {}
    ns.db.notes.text[key] = text or ""
end

function M.KeyText(key)
    if key == "global" then return "Account" end
    local c = ns.db.notes.chars[key]
    local name = key:match("^(.-)%-") or key
    local col = c and c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    if col then return ("|cff%02x%02x%02x%s|r"):format(col.r * 255, col.g * 255, col.b * 255, name) end
    return name
end

-- account list, this character, then the others by name (hidden ones left out)
function M.Keys(withHidden)
    local me = M.CharKey()
    local out, others = { "global", me }, {}
    for key in pairs(ns.db.notes.chars) do
        if key ~= me and (withHidden or not ns.db.notes.hidden[key]) then others[#others + 1] = key end
    end
    table.sort(others)
    for _, k in ipairs(others) do out[#out + 1] = k end
    return out
end

-------------------------------------------------------------------------------
-- Item notes
-------------------------------------------------------------------------------
local function ItemID(link)
    if not link then return end
    if C_Item and C_Item.GetItemInfoInstant then return (C_Item.GetItemInfoInstant(link)) end
    return tonumber(link:match("item:(%d+)"))
end

function M.ItemNote(id) return id and ns.db.itemNotes[id] end

function M.SetItemNote(id, text, color)
    text = text and strtrim(text) or ""
    if text == "" then ns.db.itemNotes[id] = nil; return end
    local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
    local old = ns.db.itemNotes[id] or {}
    ns.db.itemNotes[id] = { text = text, color = color or old.color or M.DEFAULT_COLOR,
        name = name or old.name, icon = icon or old.icon, quality = quality or old.quality }
end

local function AddToTooltip(tt, id)
    if not (ns.db and ns.db.itemNotesTooltip) then return end
    local n = M.ItemNote(id)
    if not n then return end
    local first = true
    for line in (n.text .. "\n"):gmatch("(.-)\n") do
        if line ~= "" then
            tt:AddLine(("|cff%s%s%s|r"):format(n.color or M.DEFAULT_COLOR, first and NOTE_ICON or "", line), 1, 1, 1, true)
            first = false
        end
    end
end

local function HookTooltips()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
            local id = data and data.id
            if not id and tt.GetItem then id = ItemID(select(2, tt:GetItem())) end
            if id then pcall(AddToTooltip, tt, id) end
        end)
    else
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
            tt:HookScript("OnTooltipSetItem", function(self)
                local id = ItemID(select(2, self:GetItem()))
                if id then pcall(AddToTooltip, self, id) end
            end)
        end
    end
end

-------------------------------------------------------------------------------
-- Popup: edit the note of one item
-------------------------------------------------------------------------------
local popup
local function BuildPopup()
    popup = CreateFrame("Frame", "Destroza_QoLItemNote", UIParent)
    popup:SetSize(320, 222)
    popup:SetFrameStrata("DIALOG")
    popup:SetClampedToScreen(true)
    popup:EnableMouse(true)
    popup:SetMovable(true)
    popup:RegisterForDrag("LeftButton")
    popup:SetScript("OnDragStart", popup.StartMoving)
    popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
    W.Skin(popup, 0.97, 0.15)
    tinsert(UISpecialFrames, popup:GetName())

    popup.icon = popup:CreateTexture(nil, "ARTWORK")
    popup.icon:SetSize(20, 20)
    popup.icon:SetPoint("TOPLEFT", 10, -10)
    popup.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    popup.title = W.Text(popup, 13, 1)
    popup.title:SetPoint("LEFT", popup.icon, "RIGHT", 8, 0)
    popup.title:SetPoint("RIGHT", -30, 0)

    local close = CreateFrame("Button", nil, popup)
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", -6, -8)
    close.text = W.Text(close, 14, 0.6)
    close.text:SetPoint("CENTER")
    close.text:SetText("x")
    close:SetScript("OnClick", function() popup:Hide() end)

    popup.area = W.TextArea(popup)
    popup.area:SetPoint("TOPLEFT", 10, -40)
    popup.area:SetPoint("TOPRIGHT", -10, -40)
    popup.area:SetHeight(100)
    local edit = popup.area.edit
    edit:SetScript("OnEnterPressed", function(self)
        if IsShiftKeyDown() then self:Insert("\n") else popup.save:Click() end
    end)
    edit:SetScript("OnEscapePressed", function() popup:Hide() end)

    -- colour swatches
    popup.swatches = {}
    local lbl = W.Text(popup, 11, W.DIM_A)
    lbl:SetPoint("TOPLEFT", popup.area, "BOTTOMLEFT", 0, -10)
    lbl:SetText("Color")
    for i, c in ipairs(M.COLORS) do
        local b = CreateFrame("Button", nil, popup)
        b:SetSize(18, 18)
        b:SetPoint("LEFT", lbl, "RIGHT", 10 + (i - 1) * 24, 0)
        W.Skin(b, 0, 0.3)
        b.fill = b:CreateTexture(nil, "ARTWORK")
        b.fill:SetPoint("TOPLEFT", 3, -3)
        b.fill:SetPoint("BOTTOMRIGHT", -3, 3)
        local r, g, bl = tonumber(c[1]:sub(1, 2), 16) / 255, tonumber(c[1]:sub(3, 4), 16) / 255, tonumber(c[1]:sub(5, 6), 16) / 255
        b.fill:SetColorTexture(r, g, bl, 1)
        b:SetScript("OnClick", function() popup.color = c[1]; popup:PaintColors() end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(c[2]); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b.hex = c[1]
        popup.swatches[i] = b
    end
    function popup:PaintColors()
        local r, g, b = W.Accent()
        for _, s in ipairs(self.swatches) do
            if s.hex == self.color then W.SetBorder(s, 1, 1, 1, 1) else W.SetBorder(s, 1, 1, 1, 0.2) end
        end
        self.area.edit:SetTextColor(tonumber(self.color:sub(1, 2), 16) / 255, tonumber(self.color:sub(3, 4), 16) / 255,
            tonumber(self.color:sub(5, 6), 16) / 255, 1)
    end

    local hint = W.Text(popup, 10, 0.45)
    hint:SetPoint("BOTTOMLEFT", 10, 40)
    hint:SetText("Enter: save  -  Shift+Enter: new line  -  Esc: cancel")

    popup.save = W.Button(popup, "Save", 90, 22, function()
        M.SetItemNote(popup.itemID, popup.area:GetText(), popup.color)
        popup:Hide()
        if M.OnChanged then M.OnChanged() end
    end, "Save the note. An empty note is deleted.")
    popup.save:SetPoint("BOTTOMRIGHT", -10, 10)
    popup.delete = W.Button(popup, "Delete", 90, 22, function()
        M.SetItemNote(popup.itemID, "")
        popup:Hide()
        if M.OnChanged then M.OnChanged() end
    end, "Delete the note of this item.")
    popup.delete:SetPoint("RIGHT", popup.save, "LEFT", -6, 0)
    popup:Hide()
end

function M.Edit(id)
    if not id then return end
    if not popup then BuildPopup() end
    local n = M.ItemNote(id)
    local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
    name, icon, quality = name or (n and n.name) or ("item " .. id), icon or (n and n.icon) or 134400, quality or (n and n.quality)
    local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    popup.itemID = id
    popup.icon:SetTexture(icon)
    popup.title:SetText(qc and (qc.hex .. name .. "|r") or name)
    popup.color = n and n.color or M.DEFAULT_COLOR
    popup.area:SetText(n and n.text or "")
    popup:PaintColors()
    popup.delete:SetShown(n ~= nil)
    W.AtCursor(popup)
    popup:Show()
    popup:Raise()
    -- focus a frame later, so the hotkey's letter is not typed into the note
    C_Timer.After(0, function()
        if popup:IsShown() then popup.area.edit:SetFocus(); popup.area.edit:SetCursorPosition(#(popup.area:GetText() or "")) end
    end)
end

-- the hotkey
local function Hovered()
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tt and tt:IsShown() and tt.GetItem then
            local _, link = tt:GetItem()
            local id = ItemID(link)
            if id then return id end
        end
    end
end

function M.EditHovered()
    local id = Hovered()
    if id then M.Edit(id) else ns.Print("hover an item first, then press the item note key.") end
end
function Destroza_QoL_ItemNote() M.EditHovered() end

function M.KeyText_Binding()
    local key = GetBindingKey(BIND)
    return key and GetBindingText(key) or nil
end

-- Alt+N once per character, when that key is still free
local function DefaultBinding()
    if ns.cdb.itemNoteKeySet then return end
    ns.cdb.itemNoteKeySet = true
    if GetBindingKey(BIND) then return end
    local taken = GetBindingAction(DEFAULT_KEY)
    if taken and taken ~= "" then return end
    if SetBinding(DEFAULT_KEY, BIND) then
        SaveBindings(GetCurrentBindingSet())
    end
end

function M.Init()
    local key = M.CharKey()
    ns.db.notes.chars[key] = { class = select(2, UnitClass("player")) }
    HookTooltips()
    if ns.NotePops then ns.NotePops.Init() end
    if not InCombatLockdown() then pcall(DefaultBinding) end
end
