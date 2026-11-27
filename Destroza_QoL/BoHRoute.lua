-- Destroza QoL - Blood of Heroes route: every Blood of Heroes spawn from
-- Questie's database (Tirisfal edge, Western and Eastern Plaguelands), in an
-- order you can ride: Bulwark -> Felstone -> Northridge -> Andorhal ->
-- Writhing Haunt -> Caer Darrow (swim) -> Gahrron's -> river bank ->
-- Eastern Plaguelands west -> Darrowshire side -> Plaguewood -> Corin's
-- Crossing -> Light's Hope. The game's map waypoint always shows the next
-- spot and moves on by itself when you get there.
local ADDON, ns = ...
local W = ns.W

local R = {}
ns.BoHRoute = R

-- { uiMapID, x, y }  1420 Tirisfal, 1422 Western, 1423 Eastern Plaguelands
local POINTS = {
    {1420, 83.0, 71.4},
    {1420, 82.8, 72.7},
    {1422, 35.9, 57.4},
    {1422, 36.4, 53.7},
    {1422, 38.2, 56.3},
    {1422, 40.7, 57.4},
    {1422, 46.7, 34.4},
    {1422, 49.8, 33.3},
    {1422, 54.9, 27.1},
    {1422, 56.7, 34.7},
    {1422, 52.3, 55.0},
    {1422, 47.9, 53.1},
    {1422, 45.9, 51.1},
    {1422, 44.5, 53.3},
    {1422, 42.2, 54.9},
    {1422, 47.0, 59.9},
    {1422, 44.2, 65.0},
    {1422, 42.8, 64.2},
    {1422, 41.4, 62.1},
    {1422, 39.7, 69.4},
    {1422, 40.6, 73.1},
    {1422, 41.9, 70.5},
    {1422, 43.3, 68.3},
    {1422, 43.6, 70.4},
    {1422, 44.4, 71.6},
    {1422, 45.8, 71.5},
    {1422, 47.6, 70.0},
    {1422, 47.0, 67.1},
    {1422, 49.4, 68.1},
    {1422, 52.2, 66.5},
    {1422, 53.0, 64.2},
    {1422, 53.4, 63.4},
    {1422, 53.3, 65.1},
    {1422, 53.2, 66.5},
    {1422, 55.2, 69.4},
    {1422, 57.8, 66.4},
    {1422, 63.6, 75.4},
    {1422, 64.9, 74.4},
    {1422, 65.8, 76.8},
    {1422, 67.8, 84.6},
    {1422, 68.3, 81.4},
    {1422, 68.7, 79.2},
    {1422, 69.5, 78.6},
    {1422, 68.4, 77.1},
    {1422, 68.9, 73.8},
    {1422, 63.2, 59.2},
    {1422, 62.0, 58.3},
    {1422, 62.9, 57.2},
    {1422, 64.1, 57.9},
    {1422, 67.0, 53.9},
    {1422, 64.0, 48.7},
    {1422, 66.4, 42.1},
    {1422, 68.0, 44.7},
    {1422, 68.7, 49.2},
    {1423, 4.7, 41.9},
    {1423, 5.5, 45.3},
    {1423, 11.1, 54.5},
    {1423, 16.4, 51.1},
    {1423, 16.8, 56.5},
    {1423, 17.7, 62.8},
    {1423, 18.2, 72.8},
    {1423, 20.2, 75.6},
    {1423, 24.3, 73.7},
    {1423, 24.6, 67.2},
    {1423, 22.7, 64.3},
    {1423, 21.8, 63.5},
    {1423, 22.0, 59.7},
    {1423, 22.4, 58.8},
    {1423, 22.9, 53.9},
    {1423, 26.2, 55.2},
    {1423, 27.1, 60.1},
    {1423, 30.4, 62.2},
    {1423, 30.6, 64.5},
    {1423, 29.3, 65.5},
    {1423, 28.9, 68.4},
    {1423, 35.6, 68.0},
    {1423, 36.5, 64.5},
    {1423, 35.7, 55.4},
    {1423, 31.7, 55.4},
    {1423, 32.2, 57.9},
    {1423, 31.6, 59.8},
    {1423, 29.2, 57.3},
    {1423, 33.0, 44.8},
    {1423, 34.3, 41.1},
    {1423, 31.4, 30.4},
    {1423, 28.6, 25.6},
    {1423, 29.4, 19.4},
    {1423, 33.3, 20.3},
    {1423, 32.9, 24.2},
    {1423, 33.4, 28.7},
    {1423, 38.8, 25.9},
    {1423, 42.5, 28.2},
    {1423, 41.1, 33.0},
    {1423, 43.6, 37.2},
    {1423, 46.5, 41.9},
    {1423, 48.3, 49.1},
    {1423, 48.9, 53.8},
    {1423, 45.0, 59.5},
    {1423, 42.4, 56.7},
    {1423, 40.0, 53.9},
    {1423, 39.9, 60.0},
    {1423, 40.2, 63.6},
    {1423, 41.5, 68.3},
    {1423, 43.7, 65.9},
    {1423, 49.7, 70.0},
    {1423, 51.7, 69.1},
    {1423, 50.6, 68.0},
    {1423, 49.2, 64.7},
    {1423, 50.0, 61.0},
    {1423, 50.4, 64.7},
    {1423, 51.9, 64.7},
    {1423, 54.0, 59.4},
    {1423, 52.2, 57.0},
    {1423, 50.9, 54.6},
    {1423, 51.6, 52.2},
    {1423, 55.6, 57.2},
    {1423, 56.6, 55.1},
    {1423, 59.2, 56.4},
    {1423, 59.7, 59.8},
    {1423, 60.4, 60.6},
    {1423, 59.8, 63.4},
    {1423, 60.1, 66.8},
    {1423, 56.6, 69.2},
    {1423, 60.4, 71.2},
    {1423, 60.3, 69.0},
    {1423, 61.9, 69.0},
    {1423, 64.4, 70.2},
    {1423, 65.0, 71.7},
    {1423, 66.7, 71.4},
    {1423, 66.8, 66.6},
    {1423, 64.3, 65.7},
    {1423, 63.3, 66.8},
    {1423, 62.3, 64.0},
    {1423, 67.4, 61.4},
    {1423, 64.4, 59.1},
    {1423, 62.0, 58.8},
    {1423, 57.9, 43.9},
    {1423, 64.8, 42.2},
    {1423, 66.9, 41.6},
    {1423, 66.4, 46.0},
    {1423, 65.6, 49.1},
    {1423, 68.9, 48.0},
    {1423, 70.7, 50.1},
    {1423, 69.2, 53.4},
    {1423, 69.2, 56.8},
}
R.POINTS = POINTS

local REACH = 25            -- yards: closer than this counts as visited
local MAP_YARDS = {         -- fallback map sizes when the client can't tell
    [1420] = { 4518, 3012 }, [1422] = { 4300, 2866 }, [1423] = { 4100, 2733 },
}
local ZONE_NAME = { [1420] = "Tirisfal Glades", [1422] = "Western Plaguelands", [1423] = "Eastern Plaguelands" }

local frame, ticker

local function DB()
    ns.cdb.bohRoute = ns.cdb.bohRoute or { index = 1, active = false }
    return ns.cdb.bohRoute
end

local function MapYards(map)
    if C_Map.GetMapWorldSize then
        local w, h = C_Map.GetMapWorldSize(map)
        if w and w > 0 then return w, h end
    end
    local s = MAP_YARDS[map]
    return s[1], s[2]
end

-- Yards to the point, or nil while you are on another map.
local function Distance(p)
    local map = C_Map.GetBestMapForUnit("player")
    if map ~= p[1] then return nil end
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    local w, h = MapYards(map)
    return math.sqrt(((x - p[2] / 100) * w) ^ 2 + ((y - p[3] / 100) * h) ^ 2)
end

local function SetWaypoint()
    local p = POINTS[DB().index]
    if not p then return end
    if C_Map.SetUserWaypoint and UiMapPoint then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(p[1], p[2] / 100, p[3] / 100))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
    end
end

local function ClearWaypoint()
    if C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
end

local function Paint()
    if not (frame and frame:IsShown()) then return end
    local db = DB()
    local p = POINTS[db.index]
    if not p then
        frame.step:SetText("Route done - all " .. #POINTS .. " spots visited.")
        frame.info:SetText("Reset starts again at the Bulwark.")
    else
        frame.step:SetText(("Spot |cffffffff%d|r / %d   %s %.1f, %.1f"):format(db.index, #POINTS,
            ZONE_NAME[p[1]] or "?", p[2], p[3]))
        local d = Distance(p)
        frame.info:SetText(not db.active and "|cff999999Paused|r"
            or d and ("%d yards" .. (d < REACH * 2 and "  |cff50e050- look around|r" or "")):format(d)
            or ("Go to " .. (ZONE_NAME[p[1]] or "the next zone")))
    end
    frame.toggle.text:SetText(db.active and "Pause" or "Start")
end

local function Tick()
    local db = DB()
    if not db.active then return end
    local p = POINTS[db.index]
    if not p then R.Stop(); return end
    local d = Distance(p)
    if d and d < REACH then
        db.index = db.index + 1
        if POINTS[db.index] then
            SetWaypoint()
        else
            ns.Print("Blood of Heroes route done.")
            R.Stop()
        end
    end
    Paint()
end

function R.Start()
    local db = DB()
    if not POINTS[db.index] then db.index = 1 end
    db.active = true
    SetWaypoint()
    if not ticker then ticker = C_Timer.NewTicker(0.5, Tick) end
    Paint()
end

function R.Stop()
    DB().active = false
    if ticker then ticker:Cancel(); ticker = nil end
    ClearWaypoint()
    Paint()
end

function R.Step(n)
    local db = DB()
    db.index = math.max(1, math.min(#POINTS, db.index + n))
    if db.active then SetWaypoint() end
    Paint()
end

-- Jump to the spot nearest to you on your current map.
function R.Nearest()
    local db = DB()
    local best, bestD
    for i, p in ipairs(POINTS) do
        local d = Distance(p)
        if d and (not bestD or d < bestD) then best, bestD = i, d end
    end
    if not best then ns.Print("No route spot on this map.") return end
    db.index = best
    if db.active then SetWaypoint() end
    Paint()
end

local function Build()
    frame = CreateFrame("Frame", "Destroza_QoLBoHRoute", UIParent)
    frame:SetSize(330, 108)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -120)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, rel, x, y = self:GetPoint(1)
        DB().pos = { pt, rel, x, y }
    end)
    W.Skin(frame, 0.94, 0.1)
    local pos = DB().pos
    if pos then frame:ClearAllPoints(); frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end

    local r, g, b = W.Accent()
    local title = W.Text(frame, 12, 1)
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText(("|cff%02x%02x%02xBlood of Heroes|r Route"):format(r * 255, g * 255, b * 255))
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", -4, -4)
    close.text = W.Text(close, 14, 0.6)
    close.text:SetPoint("CENTER")
    close.text:SetText("x")
    close:SetScript("OnClick", function() R.Stop(); frame:Hide() end)
    local ver = W.Text(frame, 9, W.DIM_A)
    ver:SetPoint("RIGHT", close, "LEFT", -6, 0)
    ver:SetText("v" .. (((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata)(ADDON, "Version") or "?"))

    frame.step = W.Text(frame, 11, 0.95)
    frame.step:SetPoint("TOPLEFT", 10, -30)
    frame.info = W.Text(frame, 11, 0.75)
    frame.info:SetPoint("TOPLEFT", 10, -48)

    frame.toggle = W.Button(frame, "Start", 70, 22, function()
        if DB().active then R.Stop() else R.Start() end
    end, "Start: the map waypoint shows the next spot and moves on once you are within 25 yards. Pause clears it.")
    frame.toggle:SetPoint("BOTTOMLEFT", 10, 10)
    local back = W.Button(frame, "<", 30, 22, function() R.Step(-1) end, "Previous spot.")
    back:SetPoint("LEFT", frame.toggle, "RIGHT", 6, 0)
    local skip = W.Button(frame, "Skip >", 60, 22, function() R.Step(1) end,
        "Next spot - e.g. when you can't get there or someone took it.")
    skip:SetPoint("LEFT", back, "RIGHT", 6, 0)
    local near = W.Button(frame, "Nearest", 70, 22, function() R.Nearest() end,
        "Continue at the route spot closest to you on this map.")
    near:SetPoint("LEFT", skip, "RIGHT", 6, 0)
    local reset = W.Button(frame, "Reset", 54, 22, function() DB().index = 1; if DB().active then SetWaypoint() end; Paint() end,
        "Back to spot 1 at the Bulwark.")
    reset:SetPoint("LEFT", near, "RIGHT", 6, 0)
    frame:SetScript("OnShow", Paint)
end

function R.Toggle()
    if not frame then Build() end
    frame:SetShown(not frame:IsShown())
    Paint()
end

function R.Init()
    if DB().active then
        if not frame then Build() end
        frame:Show()
        R.Start()
    end
end
