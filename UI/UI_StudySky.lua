local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE VIEW THROUGH THE NEW STUDY'S WINDOW (1.4, package 3A).
-- The nine town views (sky-clear, sky-rain, sky-snow, each by day, at dusk
-- and by night) lie behind the room in their own rect; the clear glass of
-- the room's paintings shows them. They cross-fade with the study's light.
-- The weather is the hourly round (M.PickWeather below: clear, rain, wet,
-- fog, snow, snowy; or the one chosen in Options): rain and wet
-- take the rain views, snow and snowy the snow views, fog the clear views.
-- Rain, fog and snow fall past the glass with the kept pictures and the
-- study's motion helpers (UI_StudyMotion.lua), drawn behind the room so only
-- the glass shows them. Room motion off: nothing falls.
-- Fix round 1: the fall's frame stands at the sky's rect on the weather
-- layer, over the town views and under the room painting, whose arch and
-- bars hide its edges (no clipping frame). The study's rain is a little
-- stronger and slower than the old room's (its window is smaller), at most
-- SK.MOST_FLAKES flakes fall, and "wet" lets nothing fall (the wet town
-- only). SK.Force(kind) is the tester's door (/retold test weather).
-- Self-check: "study weather" (kind, what falls, pieces, the fall frame's
-- rect in pixels, its level against the sky and the room, shown or not),
-- "study fps" (the frame rate while the study shows, with and without a
-- fall), and the weather in "study shown".
-- Pass 1b: the room's window has no inner bars; its glass is painted into
-- the room itself (half-clear pixels over the view and the fall). The one
-- piece of code is the frost: window-frost at the town view's rect, on the
-- frost layer (over the falling weather, under the room), shown at every
-- light whenever the view is the snow one (snow, snowy), hidden otherwise.
-- Its state is in "study weather" ("frost shown yes/no (art, WxH px)") and
-- its first showing is the seen note "study frost".
-- =========================================================
local ST = UI.study
local M = UI.roomMotion
local T = UI.ROOM_THEME
if not (ST and M and T) then return end
local A = ns.Art
local W = T.weather or {}

local SK = { views = {}, groups = {} }
ST.sky_ = SK
-- the study's own strength and pace for the rain loop, and the most flakes
SK.RAIN_ALPHA = 0.32
SK.RAIN_RATE = 0.8
SK.MOST_FLAKES = 24

-- the view each weather shows, and what falls in it
SK.VIEW = { clear = "clear", rain = "rain", wet = "rain", fog = "clear", snow = "snow", snowy = "snow" }
SK.FALLS = { rain = "rain", fog = "fog", snow = "snow" }
local LIGHTS = { "day", "dusk", "night" }

-- the nine views, one texture each, on the sky layer at their rect
for _, kind in ipairs({ "clear", "rain", "snow" }) do
    local set = {}
    for i, light in ipairs(LIGHTS) do
        set[light] = ST.Paint(ST.sky, "study", "sky-" .. kind .. "-" .. light, i - 1)
    end
    SK.views[kind] = set
end

-- the frost in the glass's corners: its own layer over the fall, under the room
SK.frost = ST.Paint(ST.frost, "study", "window-frost", 0)
SK.frost:Hide()
SK.FROST_VIEW = "snow"

-- the falling weather's frame: the sky's own rect (outside it only the
-- room's solid paint would cover it)
local fall = CreateFrame("Frame", nil, ST.weather)
fall:SetFrameLevel(ST.weather:GetFrameLevel())
if fall.EnableMouse then fall:EnableMouse(false) end
fall:Show()
ns.WatchFrame(fall, "study weather")
SK.fall = fall
do
    local info = A.SpaceInfo("study", "sky-clear-day")
    local r = info and info.rect
    if r then ST.Place(fall, r[1], r[2], r[3], r[4]) else fall:SetAllPoints(ST.weather) end
end

-- one frame per kind of falling weather, each a frame of its own (faded
-- and shown by itself)
local layers = {}
SK.layers = layers
local function Layer(key)
    local l = CreateFrame("Frame", nil, fall)
    l:SetAllPoints(fall)
    l:SetFrameLevel(fall:GetFrameLevel())
    l:Hide()
    l.groups = {}
    layers[key] = l
    return l
end

-- rain: the kept painted loop, crisp, stepped by the study (the old room's
-- own stepper runs only while the old room shows)
do
    local l = Layer("rain")
    local def = W.rain
    if def then
        local fb = { owner = l, def = def, t = 0, rate = SK.RAIN_RATE, crisp = true, frame = -1, shown = 0 }
        for i, key in ipairs({ "a", "b" }) do
            local t = l:CreateTexture(nil, "ARTWORK", nil, i - 1)
            t:SetAllPoints(l)
            t:SetTexture(def.file)
            pcall(t.SetBlendMode, t, "ADD")
            fb[key] = t
        end
        M.Still(fb)
        l.flip = fb
        l.strength = SK.RAIN_ALPHA
    end
end

-- fog: two banks drifting across at their own pace
do
    local l = Layer("fog")
    local def = W.fog
    l.strength = 1
    l.banks = {}
    if def then
        for i = 1, 2 do
            local g = l:CreateTexture(nil, "BORDER", nil, i)
            g:SetTexture(def.file)
            g:SetAlpha(def.alpha and def.alpha[i] or 0.5)
            l.banks[i] = g
            M.Group(l, "study fog", l.groups, "REPEAT", function(ag)
                g.move = M.Move(ag, g, 100, 0, def.secs and def.secs[i] or 40)
            end)
        end
    end
end

-- snow: soft flakes falling the window's height, each at its own pace
do
    local l = Layer("snow")
    local S = W.snow
    l.strength = 1
    l.flakes = {}
    if S then
        for i = 1, math.min(S.count or 0, SK.MOST_FLAKES) do
            local t = l:CreateTexture(nil, "ARTWORK", nil, 1)
            t:SetTexture(T.mote)
            pcall(t.SetBlendMode, t, "ADD")
            t:SetVertexColor(S.color[1], S.color[2], S.color[3])
            t:SetAlpha(0)
            l.flakes[i] = t
            local secs = S.secs[1] + M.Rnd(i, 21) * (S.secs[2] - S.secs[1])
            local peak = S.alpha[1] + M.Rnd(i, 22) * (S.alpha[2] - S.alpha[1])
            local delay = M.Rnd(i, 23) * secs * 0.5
            M.Group(l, "study snow", l.groups, "REPEAT", function(ag)
                t.move = M.Move(ag, t, 0, -100, secs, delay)
            end)
            M.Group(l, "study snow fade", l.groups, "REPEAT", function(ag)
                M.Alpha(ag, t, 0, peak, secs * 0.15, delay, nil, 1)
                M.Alpha(ag, t, peak, peak, secs * 0.65, nil, nil, 2)
                M.Alpha(ag, t, peak, 0, secs * 0.2, nil, nil, 3)
            end)
        end
    end
end
for key, l in pairs(layers) do
    for _, ag in ipairs(l.groups) do
        if ns.WatchAnim then pcall(ns.WatchAnim, ag, "study " .. key) end
    end
end

-- placed in pixels, so again when the window changes size
function SK.Place()
    local w, h = fall:GetWidth() or 100, fall:GetHeight() or 160
    if w < 2 or h < 2 then w, h = 100, 160 end
    for i, g in ipairs(layers.fog.banks) do
        local cw = w * (i == 1 and 1 or 1.5)
        g:SetSize(cw * 2, h * (i == 1 and 0.6 or 0.45))
        g:ClearAllPoints()
        g:SetPoint("BOTTOMLEFT", fall, "BOTTOMLEFT", -cw, (i - 1) * h * 0.3)
        if g.move then pcall(g.move.SetOffset, g.move, cw, 0) end
    end
    local S = W.snow
    for i, t in ipairs(layers.snow.flakes) do
        local size = math.max(2, w * (S.size[1] + M.Rnd(i, 24) * (S.size[2] - S.size[1])))
        t:SetSize(size, size)
        t:ClearAllPoints()
        t:SetPoint("CENTER", fall, "TOPLEFT", M.Rnd(i, 25) * w, size)
        if t.move then pcall(t.move.SetOffset, t.move, (M.Rnd(i, 26) - 0.5) * 2 * S.drift * w, -(h + size * 2)) end
    end
end
ST.OnReflow(SK.Place)

-- ---------------------------------------------------------
-- Which weather now, and does it move
-- ---------------------------------------------------------
-- Which weather (moved here from the old room's UI_RoomWeather.lua in
-- Build 6A): the theme's cycle goes round one kind at a time, a new one each
-- `hours` hours of the player's clock, so the study has the same sky each
-- time it opens in that hour; Options > Effects > Weather can choose one.
-- "clear" or one of the theme's kinds, for now (or a date table `t`)
function M.PickWeather(t)
    if M.forced then return M.forced end
    t = t or (date and date("*t"))
    local cycle = W.cycle or { "clear" }
    if type(t) ~= "table" or not (t.year and t.yday and t.hour) then return cycle[1] end
    local block = math.floor(((t.year * 366 + t.yday) * 24 + t.hour) / (W.hours or 1))
    return cycle[block % #cycle + 1]
end

local CHOSEN = { CLEAR = "clear", RAIN = "rain", FOG = "fog", SNOW = "snow" }
function M.ChosenWeather()
    return CHOSEN[ns.Get("roomWeather")]
end

-- Tests and the tester's door: "rain", "wet", "fog", "snow", "snowy",
-- "clear", or nil to follow the clock again
function M.SetWeather(kind)
    M.forced = kind
    if ST.frame:IsShown() and SK.Sync then SK.Sync() end
end

-- a forced one (tests), the one chosen in Options, else the hour's
function SK.Kind()
    if M.forced then return M.forced end
    local chosen = M.ChosenWeather()
    if chosen then return chosen end
    local ok, k = pcall(M.PickWeather)
    return (ok and type(k) == "string") and k or "clear"
end

function SK.Moves()
    if not (M.On and M.On()) then return false end
    if M.Resting then
        local r = M.Resting()
        -- (an old page or book over the old room is the old room's rest, not
        -- the study's; a fight rests both)
        if r == "combat" then return false end
    end
    return true
end

local function Run(list, on)
    for _, ag in ipairs(list) do
        if on then
            if ag.IsPlaying and not ag:IsPlaying() then ag:Play() end
        elseif ag.IsPlaying and ag:IsPlaying() then
            ag:Stop()
        end
    end
end

-- the views at this light and weather; the fall shown or put away
function SK.Sync(light)
    light = light or ST.light or ST.Light()
    local kind = SK.Kind()
    local view = SK.VIEW[kind] or "clear"
    local night, warm = ST.night or 0, ST.warm or 0
    for k, set in pairs(SK.views) do
        local on = k == view
        set.day:SetShown(on and ST.levels["study.sky-" .. k .. "-day"] == "art")
        set.night:SetShown(on and ST.levels["study.sky-" .. k .. "-night"] == "art")
        set.dusk:SetShown(on and ST.levels["study.sky-" .. k .. "-dusk"] == "art")
        if on then
            set.day:SetAlpha(1)
            set.night:SetAlpha(night)
            set.dusk:SetAlpha(warm)
        end
    end
    -- the frost: in the snow view only, at every light (a placeholder only in a
    -- test build, as the views)
    local frostOn = view == SK.FROST_VIEW and ST.levels["study.window-frost"] ~= nil
        and (ST.levels["study.window-frost"] == "art" or (ns.IsTestBuild and ns.IsTestBuild()))
    SK.frost:SetShown(frostOn and true or false)
    SK.frostOn = frostOn and true or false
    local moves = SK.Moves()
    local falls = moves and SK.FALLS[kind] or nil
    for key, l in pairs(layers) do
        local on = key == falls
        if on then
            l:SetAlpha(l.strength or 1)
            l:Show()
        else
            l:Hide()
        end
        Run(l.groups, on)
        if l.flip and not on then M.Still(l.flip) end
    end
    SK.moving = moves
    local was = ST.weatherKind
    ST.weatherKind = kind
    SK.falls = falls
    if was ~= kind and ST.sound_ and ST.sound_.OnWeather then pcall(ST.sound_.OnWeather, kind) end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.3, function() if ST.frame:IsShown() then SK.Proof() end end)
    end
    local line = string.format("%s (%s view, %s, %s, frost %s)", kind, view, light, falls and (falls .. " falling") or "nothing falling",
        SK.frostOn and "shown" or "hidden")
    if line ~= SK.line then
        SK.line = line
        ns.Debug("ui", "study weather: " .. line)
        if ns.SelfCheckNote then ns.SelfCheckNote("study weather", line) end
        if ns.SelfCheckSeen then ns.SelfCheckSeen("study weather", kind .. " at " .. tostring(light) .. (falls and (", " .. falls .. " falls") or "")) end
    end
    return kind, view, falls
end

-- how many pieces a falling layer draws
local function Pieces(key)
    local l = layers[key]
    if not l then return 0 end
    if key == "rain" then return l.flip and 2 or 0 end
    if key == "fog" then return #(l.banks or {}) end
    if key == "snow" then return #(l.flakes or {}) end
    return 0
end
SK.Pieces = Pieces

-- the frost as the game draws it: "frost shown yes (file art, 96x96 px on
-- screen, level 23 over the fall, under the room)"; a frost that should show
-- and is not visible says FROST NOT DRAWN
function SK.FrostProof()
    local t = SK.frost
    local level = tostring(ST.levels["study.window-frost"] or "none")
    local es, w, h = 1, 0, 0
    pcall(function()
        es = tonumber(t:GetEffectiveScale()) or 1
        w = tonumber(t:GetWidth()) or 0
        h = tonumber(t:GetHeight()) or 0
    end)
    local lv = function(fr) return tonumber(fr and fr:GetFrameLevel()) or -1 end
    local order = (lv(SK.fall) < lv(ST.frost) and lv(ST.frost) < lv(ST.room)) and "over the fall, under the room" or "FROST OUT OF ORDER"
    local visible = t:IsVisible() and true or false
    local shown = SK.frostOn and "yes" or "no"
    local line = string.format("frost shown %s (file %s, %dx%d px on screen, level %d %s)", shown, level == "art" and "art" or "placeholder " .. level,
        math.floor(w * es + 0.5), math.floor(h * es + 0.5), lv(ST.frost), order)
    if SK.frostOn and not (visible and w * es >= 8 and h * es >= 8) then line = line .. ", FROST NOT DRAWN" end
    if SK.frostOn and visible and not SK.frostSeen then
        SK.frostSeen = true
        if ns.SelfCheckSeen then ns.SelfCheckSeen("study frost", string.format("%s at %s, %dx%d px", tostring(ST.weatherKind), tostring(ST.light), math.floor(w * es + 0.5), math.floor(h * es + 0.5))) end
    end
    SK.frostLine = line
    return line
end

-- what the game really draws: the fall frame's rect in pixels, its level
-- against the sky's and the room's, whether it and its parents show, the
-- falling layer's alpha and pieces; a fall that should show and does not
-- says NOT DRAWN
function SK.Proof()
    local kind, falls = ST.weatherKind or "?", SK.falls
    local es, x, y, w, h = 1, 0, 0, 0, 0
    pcall(function()
        es = tonumber(fall:GetEffectiveScale()) or 1
        x = tonumber(fall:GetLeft()) or 0
        y = tonumber(fall:GetBottom()) or 0
        w = tonumber(fall:GetWidth()) or 0
        h = tonumber(fall:GetHeight()) or 0
    end)
    local l = falls and layers[falls]
    local visible = fall:IsVisible() and (not l or l:IsVisible())
    local alpha = l and (tonumber(l:GetAlpha()) or 0) or 0
    local lv = function(fr) return tonumber(fr and fr:GetFrameLevel()) or -1 end
    local order = (lv(ST.sky) < lv(fall) and lv(fall) < lv(ST.room)) and "over sky, under room" or "OUT OF ORDER"
    local drawn
    if not falls then drawn = "nothing falls"
    elseif visible and w * es >= 8 and h * es >= 8 and alpha > 0 then drawn = "drawn"
    else drawn = "NOT DRAWN" end
    local line = string.format("%s: %s, %d pieces, alpha %.2f, fall %d,%d %dx%d px, level %d (sky %d, room %d) %s, %s, strata %s, %s",
        kind, falls and (falls .. " falls") or "nothing falls", falls and Pieces(falls) or 0, alpha,
        math.floor(x * es + 0.5), math.floor(y * es + 0.5), math.floor(w * es + 0.5), math.floor(h * es + 0.5),
        lv(fall), lv(ST.sky), lv(ST.room), order, drawn, tostring(fall:GetFrameStrata()), SK.FrostProof())
    SK.proof = line
    if ns.SelfCheckNote then ns.SelfCheckNote("study weather", line) end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("study weather drawn", kind .. ": " .. drawn .. ", " .. order) end
    return line
end
ST.OnLog(function() if ST.frame:IsShown() then SK.Proof() end end)

-- the tester's door: "clear", "rain", "wet", "snow", "snowy", "fog", or
-- "auto" (nil) to follow the hour or Options again
SK.KINDS = { clear = true, rain = true, wet = true, fog = true, snow = true, snowy = true }
function SK.Force(kind)
    if kind == "auto" then kind = nil end
    if kind ~= nil and not SK.KINDS[kind] then return nil end
    M.SetWeather(kind)
    return kind or "auto"
end

-- the frame rate while the study shows, apart with and without a fall,
-- sampled every 10 seconds for the session report
do
    local fps = { fall = { n = 0, sum = 0 }, still = { n = 0, sum = 0 } }
    SK.fps = fps
    function SK.SampleFps()
        if not (GetFramerate and ST.frame:IsShown()) then return end
        local ok, f = pcall(GetFramerate)
        f = ok and tonumber(f)
        if not f or f <= 0 then return end
        local k = (SK.falls and SK.moving) and "fall" or "still"
        fps[k].n, fps[k].sum = fps[k].n + 1, fps[k].sum + f
        local function Say(b) return b.n > 0 and string.format("%.0f (%d samples)", b.sum / b.n, b.n) or "none" end
        SK.fpsLine = "with a fall " .. Say(fps.fall) .. ", without " .. Say(fps.still)
        if ns.SelfCheckNote then ns.SelfCheckNote("study fps", SK.fpsLine) end
    end
    if C_Timer and C_Timer.NewTicker then pcall(C_Timer.NewTicker, 10, SK.SampleFps) end
end

-- the light moves the views; the weather is looked at again each 20
-- seconds while the study shows, and the rain's loop is stepped here
ST.OnLight(function(light) SK.Sync(light) end)
ST.OnShown(function() SK.Place() SK.Sync() end)
do
    local acc = 0
    fall:SetScript("OnUpdate", function(_, elapsed)
        local dt = math.min(elapsed or 0, 0.25)
        local rain = layers.rain
        if SK.moving and rain.flip and rain:IsShown() then
            local fb = rain.flip
            M.Show(fb, fb.t + dt * fb.def.fps * (fb.rate or 1))
        end
        acc = acc + dt
        if acc < 20 then return end
        acc = 0
        if SK.Kind() ~= ST.weatherKind then SK.Sync() end
    end)
end
ns.Listen("setting", function(key)
    if (key == "bookMotion" or key == "roomMotion" or key == "roomWeather") and ST.frame:IsShown() then SK.Sync() end
end)
ns.On({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function()
    if ST.frame:IsShown() then SK.Sync() end
end)
SK.Place()
