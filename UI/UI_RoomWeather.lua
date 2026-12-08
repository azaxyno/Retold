local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WEATHER AT THE STUDY'S WINDOW (0.8.1 fix part 3). One weather at a
-- time. 0.8.2: the sky goes round every kind in turn (the theme's
-- `cycle`), a new one each hour of the player's clock, so the study has
-- the same sky each time it opens in that hour:
--   clear  the town as it is
--   rain   a light painted rain falling outside, past the window
--   wet    after the rain: the wet town, nothing falls
--   fog    painted mist drifting past
--   snow   soft flakes falling past the snowy town
--   snowy  the snowy town, nothing falling
-- (0.8.3: nothing runs down the glass any more: the rain is outside.)
-- While it is wet the town outside is the rainy one, while it snows or
-- the snow lies the snowy one (R.towns, the theme's weather.town), and in
-- rain, fog and snow the light from outside (the sun's shafts, the
-- window's patch) is dimmed. A weather fades in and out. Behind the Room
-- weather choice (1.0: Automatic takes turns as above; Clear, Rain, Fog
-- or Snow stays), and while the room moves (UI_RoomMotion: M.Sync asks
-- M.SyncWeather; a chosen weather shows its still town without motion).
--
-- Where things are and which pictures they use: UI_RoomTheme.lua.
-- =========================================================
local R = UI.room
local M = UI.roomMotion
local T = UI.ROOM_THEME
local W = T.weather

-- which layers each weather shows
-- a chosen weather while the room stands still: its town, nothing falls
local STILL = { rain = "wet", wet = "wet", snow = "snowy", snowy = "snowy" }
local LAYERS = {
    rain = { rain = true },
    wet = {},
    fog = { fog = true },
    snow = { snow = true },
    snowy = {},
}

-- One layer over the town, under the painting: one level over the view
-- (0.8.3: on the view's own level the client could draw the rainy town,
-- a frame of its own then, over the rain) and one under the painting (the
-- view's rect is wider than the arched glass), so all of it is outside the
-- glass; drawn in the order they are made (rain, fog, snow); the view
-- clips them
local wx = {}
local function Layer(key)
    local f = CreateFrame("Frame", nil, R.view)
    f:SetAllPoints(R.view)
    f:SetFrameLevel(R.viewLevel + 1)
    f:SetAlpha(0)
    f:Hide()
    f.groups = {}
    wx[key] = f
    M.weather[key] = f.groups
    return f
end

-- rain: the painted loop, crisp (rain does not fade between frames)
do
    local f = Layer("rain")
    f.flip = M.Flip(f, W.rain, "room rain", { crisp = true })
    f.strength = W.rain.alpha or 0.6
end

-- fog: two banks drifting across at their own pace
do
    local f = Layer("fog")
    f.strength = 1
    f.banks = {}
    for i = 1, 2 do
        local g = f:CreateTexture(nil, "BORDER", nil, i)
        g:SetTexture(W.fog.file)
        g:SetAlpha(W.fog.alpha[i] or 0.5)
        f.banks[i] = g
        M.Group(f, "room fog", f.groups, "REPEAT", function(ag)
            g.move = M.Move(ag, g, 100, 0, W.fog.secs[i] or 40)
        end)
    end
end

-- snow: soft flakes falling the window's height, each from its own place,
-- at its own pace, drifting a little sideways, fading in at the top and
-- out at the bottom
do
    local f = Layer("snow")
    local S = W.snow
    f.strength = 1
    f.flakes = {}
    for i = 1, S.count or 0 do
        local t = f:CreateTexture(nil, "ARTWORK", nil, 1)
        t:SetTexture(T.mote)
        pcall(t.SetBlendMode, t, "ADD")
        t:SetVertexColor(S.color[1], S.color[2], S.color[3])
        t:SetAlpha(0)
        f.flakes[i] = t
        local secs = S.secs[1] + M.Rnd(i, 21) * (S.secs[2] - S.secs[1])
        local peak = S.alpha[1] + M.Rnd(i, 22) * (S.alpha[2] - S.alpha[1])
        local delay = M.Rnd(i, 23) * secs * 0.5
        -- (the fall and the fades are two loops of the same length, so they
        -- keep step)
        M.Group(f, "room snow", f.groups, "REPEAT", function(ag)
            t.move = M.Move(ag, t, 0, -100, secs, delay)
        end)
        M.Group(f, "room snow fade", f.groups, "REPEAT", function(ag)
            M.Alpha(ag, t, 0, peak, secs * 0.15, delay, nil, 1)
            M.Alpha(ag, t, peak, peak, secs * 0.65, nil, nil, 2)
            M.Alpha(ag, t, peak, 0, secs * 0.2, nil, nil, 3)
        end)
    end
end

-- Placed in pixels, so again when the window changes size. A fog bank
-- holds its picture twice side by side and drifts one copy.
function M.PlaceWeather()
    local w, h = R.view:GetWidth() or 100, R.view:GetHeight() or 200
    if w < 2 or h < 2 then w, h = 100, 200 end
    for i, g in ipairs(wx.fog.banks) do
        local cw = w * (i == 1 and 1 or 1.5)
        g:SetSize(cw * 2, h * (i == 1 and 0.6 or 0.45))
        g:ClearAllPoints()
        g:SetPoint("BOTTOMLEFT", R.view, "BOTTOMLEFT", -cw, (i - 1) * h * 0.3)
        if g.move then pcall(g.move.SetOffset, g.move, cw, 0) end
    end
    local S = W.snow
    for i, t in ipairs(wx.snow.flakes) do
        local size = math.max(2, w * (S.size[1] + M.Rnd(i, 24) * (S.size[2] - S.size[1])))
        t:SetSize(size, size)
        t:ClearAllPoints()
        t:SetPoint("CENTER", R.view, "TOPLEFT", M.Rnd(i, 25) * w, size)
        if t.move then pcall(t.move.SetOffset, t.move, (M.Rnd(i, 26) - 0.5) * 2 * S.drift * w, -(h + size * 2)) end
    end
end

-- =========================================================
-- Which weather: the next of the theme's cycle each `hours` hours
-- =========================================================
-- "clear" or one of the theme's kinds, for now (or a date table `t`)
function M.PickWeather(t)
    if M.forced then return M.forced end
    t = t or (date and date("*t"))
    local cycle = W.cycle or { "clear" }
    if type(t) ~= "table" or not (t.year and t.yday and t.hour) then return cycle[1] end
    local block = math.floor(((t.year * 366 + t.yday) * 24 + t.hour) / (W.hours or 1))
    return cycle[block % #cycle + 1]
end

-- (the sky turns with the clock while the study stays open)
do
    local acc = 0
    R.fx:HookScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 20 then return end
        acc = 0
        local now = M.PickWeather()
        if now ~= M.picked then
            M.picked = now
            M.Sync()
        end
    end)
end

-- 1.0 (A21): a weather chosen in Options > Effects > Weather (Automatic
-- takes turns by the hour, as before)
local CHOSEN = { CLEAR = "clear", RAIN = "rain", FOG = "fog", SNOW = "snow" }
function M.ChosenWeather()
    return CHOSEN[ns.Get("roomWeather")]
end
function M.WeatherNow()
    if M.forced then return M.forced end
    return M.ChosenWeather() or M.picked or "clear"
end

-- Tests and the curious: "rain", "wet", "fog", "snow", "snowy", "clear",
-- or nil to follow the clock again
function M.SetWeather(kind)
    M.forced = kind
    if not kind then M.picked = M.PickWeather() end
    M.Sync()
end

-- =========================================================
-- Show what the weather has, fading; returns the weather that shows
-- (M.Sync calls it with whether the room moves and is shown, and the light)
-- =========================================================
function M.SyncWeather(move, visible, light)
    -- (0.8.1 fix: while the room is hidden its weather is kept as it is;
    -- it faded to clear and came back in on every return to the study)
    if not visible and M.weatherSeen then return M.weatherSeen end
    -- (Automatic needs the room to move, as before; a chosen weather shows
    -- with a still room too, as its still town: rain leaves it wet, snow
    -- lies on it)
    local chosen = not M.forced and M.ChosenWeather()
    local weather = (visible and (chosen or M.On())) and M.WeatherNow() or "clear"
    if weather ~= M.weatherShown and visible then
        local season = R.Season()
        ns.Debug("info", "room weather: " .. weather .. " (" .. tostring(light) .. ", " .. season
            .. ((W.town and W.town[weather]) and (", " .. W.town[weather] .. " town") or "") .. ")")
        if ns.SelfCheckSeen then ns.SelfCheckSeen("room weather", weather .. " at " .. tostring(light) .. ", " .. season) end
    end
    M.weatherShown = weather
    local seen = move and weather or (chosen and STILL[weather]) or "clear"
    local same = seen == M.weatherSeen
    M.weatherSeen = seen
    local layers = LAYERS[seen] or {}
    -- (the same weather again: nothing fades out and back in)
    local fade = same and 0 or (W.fade or 2.5)
    for key, f in pairs(wx) do
        if layers[key] then
            f:Show()
            M.Run(f.groups, true)
            M.FadeTo(f, f.strength, fade)
        else
            M.FadeTo(f, 0, fade, function()
                f:Hide()
                M.Run(f.groups, false)
            end)
        end
    end
    -- the painted town of this weather over the dry one, and the light
    -- from outside dimmed
    local town = W.town and W.town[seen]
    for name, f in pairs(R.towns or {}) do M.FadeTo(f, (name == town) and 1 or 0, fade) end
    local dim = W.dim and W.dim[seen] and true or false
    M.FadeTo(M.outdoor, dim and (1 - (T.light.overcast or 0)) or 1, fade)
    return seen
end

M.PlaceWeather()
