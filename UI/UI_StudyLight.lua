local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE STUDY'S LIGHT AND CLOCK (Build 6A: what the study kept of the old
-- room, UI_Room.lua, which left with the old painting, its spots and its
-- leaf). The light moves with the player's own clock and the season:
--   R.Mix(hour, month)       how much night and warm low sun (0 to 1 each)
--   R.LightNow(hour, month)  "night", "dusk" or "day"
--   R.Hour() / R.Clock() / R.Season(month) / R.ChosenHour(month)
--   R.ForceLight(what)       the tester's door ("day", "dusk", "night", an
--                            hour, or nil for the clock again)
--   R.OnLight(fn) / R.OnMix(fn)   called when the light or the mix moves
--   R.Shade(tex, zone) / R.Tint(tex, r, g, b) / R.ShadeColor(zone)
--                            a picture takes the light of its part of the
--                            room (the bookcase's spines and stamps)
-- And one hidden holder (R.frame, R.stage) for the old pages' frames that
-- the 1.4 places lend (the sections, the Library's close-up, the chapter
-- book): never shown itself, so nothing of the old room is ever drawn.
-- Every number comes from the theme (UI_StudyTheme.lua).
-- =========================================================
local T = UI.ROOM_THEME
local R = { lightHooks = {}, mixHooks = {}, shaded = {} }
UI.room = R
R.theme = T

-- the holder: the window's size, hidden for good
do
    local f = CreateFrame("Frame", nil, UI.frame)
    f:SetPoint("TOPLEFT", 1, -1)
    f:SetPoint("BOTTOMRIGHT", -1, 1)
    f:SetFrameLevel((UI.frame:GetFrameLevel() or 40) + 1)
    f:Hide()
    R.frame, R.stage = f, f
    -- the old pages' home (UI.NewSection's default host)
    local content = CreateFrame("Frame", nil, f)
    content:SetAllPoints(f)
    UI.content = content
end

-- the status line stands at the window's foot (there is no leaf any more)
UI.statusOnRoom = true
if UI.statusBar then
    UI.statusBar:ClearAllPoints()
    UI.statusBar:SetPoint("BOTTOMLEFT", UI.frame, "BOTTOMLEFT", 28, 8)
    UI.statusBar:SetPoint("BOTTOMRIGHT", UI.frame, "BOTTOMRIGHT", -28, 8)
end

-- The hour: the player's own clock (0.8.1: the realm's clock could be an
-- hour off, so the room said dusk at login and day a moment later)
function R.Hour()
    local h = date and tonumber(date("%H"))
    if h and h >= 0 and h < 24 then return h end
    if GetGameTime then
        local ok, gh = pcall(GetGameTime)
        gh = ok and ns.SafeNum(gh)
        if gh and gh >= 0 and gh < 24 then return gh end
    end
    return 21
end

-- The hour with its minutes (17.5 is half past five in the afternoon)
function R.Clock()
    local m = date and tonumber(date("%M")) or 0
    return R.Hour() + math.max(0, math.min(59, m or 0)) / 60
end

-- The season by the player's calendar month (northern seasons):
-- "winter" (Dec to Feb), "spring", "summer" or "autumn"
local SEASONS = { "winter", "winter", "spring", "spring", "spring", "summer",
    "summer", "summer", "autumn", "autumn", "autumn", "winter" }
function R.Season(month)
    month = tonumber(month) or (date and tonumber(date("%m"))) or 1
    return SEASONS[month] or "winter"
end

-- How much night (0 to 1) and how much warm low sun (0 to 1) the room has
-- at an hour (with minutes) of a month: the theme's dawn before midday,
-- its dusk after, around the season's sunrise and sunset
local function Curve(points, t)
    if t <= points[1][1] then return points[1][2], points[1][3] end
    for i = 2, #points do
        local a, b = points[i - 1], points[i]
        if t <= b[1] then
            local k = (t - a[1]) / (b[1] - a[1])
            return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
        end
    end
    local last = points[#points]
    return last[2], last[3]
end

-- 1.0 (A21): the hour the window keeps when a time of day is chosen
-- (Options > Effects > Time of day); nil while it follows the clock
function R.ChosenHour(month)
    local pick = ns.Get("roomTime")
    if pick == "DAY" then return 12 end
    if pick == "NIGHT" then return 0 end
    if pick == "DUSK" then
        local sun = T.sun[R.Season(month)] or T.sun.winter
        return sun[2]
    end
    return nil
end

function R.Mix(hour, month)
    if not hour and R.forcedHour then hour = R.forcedHour end
    if not hour then hour = R.ChosenHour(month) end
    hour = tonumber(hour) or R.Clock()
    local sun = T.sun[R.Season(month)] or T.sun.winter
    if hour < (sun[1] + sun[2]) / 2 then return Curve(T.dawn, hour - sun[1]) end
    return Curve(T.dusk, hour - sun[2])
end

-- The light's name from how much night and warmth there is
local function Named(night, warm)
    if warm >= 0.5 then return "dusk" end
    if night >= 0.5 then return "night" end
    return "day"
end

-- "night", "dusk" or "day" at an hour of a month (now by default)
function R.LightNow(hour, month)
    return Named(R.Mix(hour, month))
end

-- 0.8.1 last test, for trying the room out (/rp room): the room shows
-- this light until it is set back. "day", "dusk", "night", an hour (0 to
-- 24), or nil for the player's own clock again. Returns the hour used.
local FORCED = { day = 12, noon = 12, night = 0, midnight = 0 }
function R.ForceLight(what)
    local hour
    if what == "dusk" then
        local sun = T.sun[R.Season()] or T.sun.winter
        hour = sun[2]
    elseif what == "dawn" then
        local sun = T.sun[R.Season()] or T.sun.winter
        hour = sun[1]
    elseif what ~= nil then
        hour = FORCED[what] or tonumber(what)
        if hour and (hour < 0 or hour > 24) then hour = nil end
    end
    R.forcedHour = hour
    R.ApplyLight(true)
    return hour
end

function R.OnLight(fn) table.insert(R.lightHooks, fn) end
function R.OnMix(fn) table.insert(R.mixHooks, fn) end

-- =========================================================
-- The shared light: a picture drawn over the study takes the color its
-- part of the room has (theme shade: its night color; by day it is as
-- painted). R.Tint sets its own color under that light.
-- =========================================================
R.fireLit, R.fireLevel = {}, 1
local function ShadeColor(zone)
    local c = T.shade[zone]
    local n = R.night or 0
    if not c then return 1, 1, 1 end
    return 1 + (c[1] - 1) * n, 1 + (c[2] - 1) * n, 1 + (c[3] - 1) * n
end

-- (the spines' stamped titles are dimmed the same way, UI_SpineStamp.lua)
R.ShadeColor = ShadeColor

local function Apply(tex)
    local r, g, b = ShadeColor(tex.rpcZone)
    local own = tex.rpcOwn or { 1, 1, 1 }
    -- (the fire dims it a little as it dies down, never brightens it)
    local f = 1 - (tex.rpcFire or 0) * (1 - R.fireLevel)
    tex:SetVertexColor(r * own[1] * f, g * own[2] * f, b * own[3] * f)
end

function R.FireLight(tex, weight)
    if not tex or not weight or weight <= 0 then return end
    tex.rpcFire = weight
    table.insert(R.fireLit, tex)
    Apply(tex)
end

-- level: how strong the fire's light is now (0 to 1; 1 while it rests)
function R.SetFire(level)
    level = math.max(0, math.min(1, level or 1))
    if math.abs(level - R.fireLevel) < 0.004 then return end
    R.fireLevel = level
    for _, tex in ipairs(R.fireLit) do Apply(tex) end
end

function R.Shade(tex, zone)
    if not tex or not zone then return end
    tex.rpcZone = zone
    table.insert(R.shaded, tex)
    Apply(tex)
end

function R.Tint(tex, r, g, b)
    if not tex then return end
    if not tex.rpcZone then tex:SetVertexColor(r, g, b) return end
    tex.rpcOwn = { r, g, b }
    Apply(tex)
end

function R.ApplyLight(force)
    local night, warm = R.Mix()
    -- (in steps of a hundredth: the room changes a little each minute)
    night = math.floor(night * 100 + 0.5) / 100
    warm = math.floor(warm * 100 + 0.5) / 100
    if night == R.night and warm == R.warm and not force then return end
    R.night, R.warm = night, warm
    for _, tex in ipairs(R.shaded) do Apply(tex) end
    for _, fn in ipairs(R.mixHooks) do pcall(fn, night, warm) end
    local name = Named(night, warm)
    if name == R.light and not force then return end
    R.light = name
    ns.Debug("info", string.format("room light: %s (%s, %s; night %.2f, warm %.2f)", name,
        date and date("%H:%M") or tostring(R.Hour()), R.Season(), night, warm))
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("room light", name)
        ns.SelfCheckSeen("room season", R.Season())
    end
    for _, fn in ipairs(R.lightHooks) do pcall(fn, name, T.lights[name]) end
end

-- Is the fire burning in this light? (0.8.1: in every light, low by day)
function R.Lit()
    local l = T.lights[R.light or R.LightNow()]
    return l and (l.fire or 0) > 0 or false
end

-- The light follows the clock while the window is open, and a time of day
-- chosen in Options shows at once
UI.frame:HookScript("OnShow", function() R.ApplyLight() end)
do
    local acc = 0
    local tick = CreateFrame("Frame", nil, UI.frame)
    tick:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 60 then return end
        acc = 0
        R.ApplyLight()
    end)
end
R.ApplyLight(true)
ns.Listen("setting", function(key)
    if key == "roomTime" then R.ApplyLight(true) end
end)
