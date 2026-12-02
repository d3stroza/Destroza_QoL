-- Destroza QoL - Character Setup page: addon profiles, CVars, a Myslot profile
local _, ns = ...
local W = ns.W
local P = ns.Profiles
local C = ns.CVars
local D = ns.MS

function ns.pageBuilders.setup(page)
    local sources, picks = {}, {}
    local rowsFrames = {}

    -------------------------------------------------------------------------
    -- Left: addon profiles
    -------------------------------------------------------------------------
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -8)
    left:SetPoint("BOTTOMLEFT", 8, 8)
    left:SetWidth(500)
    W.Skin(left, 0.25, 0.06, 0, 0, 0)

    local h = W.Section(left, "Addon profiles for this character")
    h:SetPoint("TOPLEFT", 12, -12)
    local sub = W.Text(left, 10, W.DIM_A)
    sub:SetPoint("TOPLEFT", 12, -28)
    sub:SetText("Pick a profile per addon, then Apply. Addons that keep no profiles are not listed.")

    local list = CreateFrame("ScrollFrame", nil, left, "UIPanelScrollFrameTemplate")
    list:SetPoint("TOPLEFT", 8, -48)
    list:SetPoint("BOTTOMRIGHT", -28, 46)
    local content = CreateFrame("Frame", nil, list)
    content:SetSize(460, 10)
    list:SetScrollChild(content)

    local applyBtn
    local function Dirty()
        local n = 0
        for _, s in ipairs(sources) do
            if picks[s.key] and picks[s.key] ~= s.current() then n = n + 1 end
        end
        applyBtn.text:SetText(n > 0 and ("Apply (%d)"):format(n) or "Apply")
        return n
    end

    local function BuildRows()
        sources = P.Sources()
        wipe(picks)
        for _, r in ipairs(rowsFrames) do r:Hide() end
        local y = 0
        for i, s in ipairs(sources) do
            local r = rowsFrames[i]
            if not r then
                r = CreateFrame("Frame", nil, content)
                r:SetHeight(40)
                r.bg = r:CreateTexture(nil, "BACKGROUND")
                r.bg:SetAllPoints()
                r.title = W.Text(r, 12, 1)
                r.title:SetPoint("TOPLEFT", 8, -5)
                r.title:SetWidth(220)
                r.note = W.Text(r, 10, W.DIM_A)
                r.note:SetPoint("TOPLEFT", 8, -22)
                r.note:SetWidth(240)
                rowsFrames[i] = r
            end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
            r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
            r.title:SetText(s.title)
            r.note:SetText(s.note or "")
            r.src = s
            if not r.dd then
                local row = r
                r.dd = W.Dropdown(r, 190, function() return row.src.list() end,
                    function() return picks[row.src.key] or row.src.current() end,
                    function(v) picks[row.src.key] = v; Dirty() end, "no profiles")
                r.dd:SetPoint("RIGHT", -8, 0)
            end
            r.dd:Update()
            r:Show()
            y = y + 42
        end
        content:SetHeight(math.max(10, y))
        if not rowsFrames.empty then
            local t = W.Text(content, 11, W.DIM_A)
            t:SetPoint("TOPLEFT", 8, -8)
            t:SetText("No addon with profiles found.")
            rowsFrames.empty = t
        end
        rowsFrames.empty:SetShown(#sources == 0)
        Dirty()
    end

    applyBtn = W.Button(left, "Apply", 140, 28, function()
        local changed, reload = P.Apply(sources, picks)
        wipe(picks)
        for _, r in ipairs(rowsFrames) do if r.dd then r.dd:Update() end end
        Dirty()
        if changed == 0 then ns.Print("Nothing to change - every addon already uses the picked profile.") return end
        W.Dialog({ title = "Profiles applied",
            text = ("%d addon profile%s switched.%s Reload the UI now so every addon picks it up cleanly?")
                :format(changed, changed == 1 and "" or "s", reload and " Some of them need a reload." or ""),
            ok = "Reload", onOk = function() ReloadUI() end })
    end, "Switches every addon whose pick differs from its current profile.")
    applyBtn:SetPoint("BOTTOMRIGHT", -12, 12)
    local refresh = W.Button(left, "Refresh list", 110, 28, function() BuildRows() end)
    refresh:SetPoint("RIGHT", applyBtn, "LEFT", -8, 0)
    local dzp = W.Button(left, "Destroza Profiles", 140, 28, function()
        if _G.DestrozaProfiles then DestrozaProfiles.Open("qol") end
    end, "Account-wide profiles of all Destroza addons: Default for every character, own choice per character, new, copy, rename, delete, export and import.")
    dzp:SetPoint("BOTTOMLEFT", 12, 12)

    -------------------------------------------------------------------------
    -- Right top: CVars
    -------------------------------------------------------------------------
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 8, 0)
    right:SetPoint("BOTTOMRIGHT", -8, 8)
    W.Skin(right, 0.25, 0.06, 0, 0, 0)

    local hc = W.Section(right, "CVars (game settings)")
    hc:SetPoint("TOPLEFT", 12, -12)
    local cvInfo = W.Text(right, 10, W.DIM_A)
    cvInfo:SetPoint("TOPLEFT", 12, -28)
    cvInfo:SetPoint("RIGHT", -12, 0)
    cvInfo:SetText("Every setting that differs from the default: camera, nameplates, interface, graphics, sound ...")

    local cvBox = W.TextArea(right)
    cvBox:SetPoint("TOPLEFT", 10, -46)
    cvBox:SetPoint("RIGHT", -10, 0)
    cvBox:SetHeight(230)

    local bCopy = W.Button(right, "Copy my CVars", 130, 22, function()
        local text, n = C.Export()
        cvBox:SetText(text)
        cvBox:SelectAll()
        cvInfo:SetText(("|cffffffff%d|r changed CVars - Ctrl+C to copy, then paste on the other character."):format(n))
    end, "Puts every changed CVar into the box and selects it - press Ctrl+C.")
    bCopy:SetPoint("TOPLEFT", cvBox, "BOTTOMLEFT", 0, -8)
    local bApply = W.Button(right, "Apply pasted CVars", 150, 22, function()
        local text = cvBox:GetText()
        local list = C.Parse(text)
        if not list then ns.Print("Paste a CVar string (it starts with !DQCV1!) into the box first."); return end
        W.Dialog({ title = "Apply CVars", text = ("Set %d CVars on this character / account?"):format(#list), ok = "Apply",
            onOk = function()
                local a = C.Import(text)
                if a and a > 0 then
                    W.Dialog({ title = "CVars applied", text = "Some settings only take effect after a reload. Reload now?",
                        ok = "Reload", onOk = function() ReloadUI() end })
                end
            end })
    end, "Paste a string you copied on another character into the box, then click this.")
    bApply:SetPoint("LEFT", bCopy, "RIGHT", 8, 0)

    -------------------------------------------------------------------------
    -- Right bottom: Myslot profile
    -------------------------------------------------------------------------
    local hm = W.Section(right, "Action bars, key bindings, macros")
    hm:SetPoint("TOPLEFT", bCopy, "BOTTOMLEFT", 2, -24)
    local msInfo = W.Text(right, 10, W.DIM_A)
    msInfo:SetPoint("TOPLEFT", hm, "BOTTOMLEFT", 0, -4)
    msInfo:SetPoint("RIGHT", -12, 0)
    msInfo:SetWordWrap(true)
    msInfo:SetText("Load one of your saved Myslot profiles onto this character (uses the ticks on the Myslot page).")

    local msPick
    local dd = W.Dropdown(right, 200, function()
        local t = {}
        for _, p in ipairs(D.Exports()) do t[#t + 1] = p.name end
        return t
    end, function() return msPick end, function(v) msPick = v end, "pick a saved profile")
    dd:SetPoint("TOPLEFT", msInfo, "BOTTOMLEFT", 0, -10)

    local bLoad = W.Button(right, "Load onto this character", 160, 22, function()
        local value
        for _, p in ipairs(D.Exports()) do if p.name == msPick then value = p.value end end
        if not value then ns.Print("Pick a saved Myslot profile first."); return end
        ns.Toggle("myslot")
        if ns.ShowMyslotText then ns.ShowMyslotText(value, msPick) end
    end, "Opens it on the Myslot page - check the ticks there, then click Import.")
    bLoad:SetPoint("LEFT", dd, "RIGHT", 8, 0)

    function page:Refresh()
        BuildRows()
        dd:Update()
    end
end
