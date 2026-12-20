local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE NEW STUDY'S HEARTH AND MANTEL (1.4, package 3A).
-- The fire (the kept painted loops fire-high and fire-low) stands in the
-- firebox on its floor line (A.ROOM_MARKS.fireX, fireFloor): low by day,
-- lit at dusk and by night (A.ROOM_LIGHTS; the night painting has the glow
-- painted in).
-- Pass 1d: six flames (four mantel candles, the lantern, the wall sconce)
-- stand on the places of ONE list (A.FLAMES) at dusk and night only, each
-- with a faint warm halo; four embers rise inside the firebox; a warm dark
-- strip grounds the desk; the banner of the player's faction hangs on the
-- chimney breast, tinted by the light (ST.TapestryKey chooses it).
-- Motion off (the Animations or Room motion setting) and combat: one still
-- frame, no pulse, no embers.
-- The study steps the loops itself with the old room's helpers
-- (UI.roomMotion.Show / Still); nothing is added to the old room's list.
--
-- The mantel stands bare in 1.4.0 (fix round 1): no keepsake is drawn.
-- The data door ns.SetTrophies() and the trophy places stay for
-- hand-painted props later.
-- Self-check: "study fire", "study halos", "study embers", "study tapestry",
-- "study desk shadow", "study keepsakes".
-- =========================================================
local ST = UI.study
local M = UI.roomMotion
local T = UI.ROOM_THEME
if not (ST and M and T) then return end
local A = ns.Art
local K = { flips = {}, candles = {}, pieces = {}, clock = 0 }
ST.hearth_ = K

-- ---------------------------------------------------------
-- A painted loop the study steps itself
-- ---------------------------------------------------------
local function Loop(owner, def, start)
    local fb = { owner = owner, def = def, t = start or 0, rate = 1, drift = def.drift, driftSecs = def.driftSecs or 8,
        phase = ((start or 0) * 0.37 + #K.flips * 0.21) % 1, frame = -1, shown = 0 }
    for i, key in ipairs({ "a", "b" }) do
        local t = owner:CreateTexture(nil, "ARTWORK", nil, i - 1)
        t:SetAllPoints(owner)
        t:SetTexture(def.file)
        pcall(t.SetBlendMode, t, "ADD")
        if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
        fb[key] = t
    end
    M.Still(fb)
    K.flips[#K.flips + 1] = fb
    return fb
end

local function Step(fb, dt)
    local rate = fb.rate or 1
    if fb.drift then
        fb.phase = (fb.phase + dt / fb.driftSecs) % 1
        rate = rate * (1 + fb.drift * math.sin(fb.phase * 2 * math.pi))
    end
    M.Show(fb, fb.t + dt * fb.def.fps * rate)
end

-- ---------------------------------------------------------
-- The fire
-- ---------------------------------------------------------
-- its height as a share of the room's height when it burns high (the
-- firebox is 0.160 high; the flame's top stays inside it), and low by day
K.FIRE_HIGH = 0.150
local FD = T.fire or {}
local function FireFrame(name)
    local fr = CreateFrame("Frame", nil, ST.hearth)
    fr:SetFrameLevel(ST.hearth:GetFrameLevel())
    if fr.EnableMouse then fr:EnableMouse(false) end
    fr:Hide()
    ns.WatchFrame(fr, name)
    return fr
end
K.high = FireFrame("study fire high")
K.low = FireFrame("study fire low")
if FD.high then K.high.flip = Loop(K.high, FD.high, 0) end
if FD.low then K.low.flip = Loop(K.low, FD.low, 17) end

-- the fire's rect (shares of the room) for "low" or "lit"
function K.FireRect(state)
    local mk = A.ROOM_MARKS
    local hgt = K.FIRE_HIGH * (state == "low" and ((FD.low and FD.low.scale) or 0.62) or 1)
    local aspect = FD.aspect or 0.75
    -- (the room is 1.6 wide to 1 high: a share of its width is 1.6 of its height)
    local w = hgt * aspect / 1.6
    local foot = FD.foot or 0.90
    return { mk.fireX - w / 2, mk.fireFloor - hgt * foot, w, hgt }
end

-- ---------------------------------------------------------
-- The flames (Pass 1d): six places, one list (A.FLAMES, UI_ArtSpaces.lua)
-- ---------------------------------------------------------
-- Each flame: a halo frame on the hearth's level (glow-amber, drawn as
-- light) and over it the flame's frame one level up (the painted loop
-- candle-flame, four cells). Shown at dusk and night only (A.ROOM_LIGHTS'
-- rule: by day no candle burns). While the room moves each flame plays at
-- its own pace from its own cell, and breathes in size about its foot and in
-- strength, each with its own period and phase, so no two pulse together.
-- One OnUpdate (the hearth's) drives them all.
local FL = A.FLAME_LOOP
-- the halo's strength by the light: faint on purpose (the room reads lit,
-- not glowing); the one number to turn
K.HALO = { dusk = 0.18, night = 0.28 }
K.HALO_BREATH = 0.15
K.flames = {}
local LV = ST.hearth:GetFrameLevel()
local flameDef = { file = A.SpacePath("study", FL.key), size = FL.size, cell = FL.cell,
    cols = FL.cols, count = FL.count, fps = FL.fps }
local TAU = 2 * math.pi
local function Span(r, lo, hi) return lo + r * (hi - lo) end

local function Flame(mark, i)
    local fl = { name = mark[1], x = mark[2], y = mark[3], size = mark[4] or 1, i = i }
    local hf = CreateFrame("Frame", nil, ST.hearth)
    hf:SetFrameLevel(LV)
    if hf.EnableMouse then hf:EnableMouse(false) end
    hf:Hide()
    local glow = hf:CreateTexture(nil, "BACKGROUND")
    glow:SetAllPoints(hf)
    A.Place(glow, "study", "glow-amber")
    pcall(glow.SetBlendMode, glow, "ADD")
    ns.WatchFrame(hf, "study halo " .. i)
    fl.halo, fl.glow = hf, glow
    local fr = CreateFrame("Frame", nil, ST.hearth)
    fr:SetFrameLevel(LV + 1)
    if fr.EnableMouse then fr:EnableMouse(false) end
    fr:Hide()
    ns.WatchFrame(fr, "study flame " .. i)
    fl.frame = fr
    if flameDef.file then
        -- its own cell and moment to start on, its own pace
        fr.flip = Loop(fr, flameDef, ((i - 1) % FL.count) + M.Rnd(i, 17))
        fr.flip.rate = Span(M.Rnd(i, 31), FL.pace[1], FL.pace[2])
    end
    fl.sPeriod = Span(M.Rnd(i, 57), FL.scale[3], FL.scale[4])
    fl.sPhase = M.Rnd(i, 73) * TAU
    fl.aPeriod = Span(M.Rnd(i, 91), FL.alpha[3], FL.alpha[4])
    fl.aPhase = M.Rnd(i, 113) * TAU
    fl.scale, fl.alpha = 1, 1
    K.flames[#K.flames + 1] = fl
    return fl
end
for i, mark in ipairs(A.FLAMES) do Flame(mark, i) end
-- (the names the tests and older lines know)
K.candles = {}
for i, fl in ipairs(K.flames) do K.candles[i] = fl.frame end

-- a flame's cell and its halo, its foot kept on its mark whatever its scale
local function PlaceFlame(fl)
    local W, H = ST.Size()
    local room = ST.frame
    local ch = FL.height * fl.size * H * fl.scale
    local cw = ch * FL.cell[1] / FL.cell[2]
    local fx, fy = fl.x * W, fl.y * H
    local fr = fl.frame
    fr:ClearAllPoints()
    fr:SetPoint("TOPLEFT", room, "TOPLEFT", fx - cw / 2, -(fy - ch * FL.wick))
    fr:SetSize(math.max(1, cw), math.max(1, ch))
    local hs = FL.halo * fl.size * H
    local hy = fy - FL.lift * ch
    fl.halo:ClearAllPoints()
    fl.halo:SetPoint("TOPLEFT", room, "TOPLEFT", fx - hs / 2, -(hy - hs / 2))
    fl.halo:SetSize(math.max(1, hs), math.max(1, hs))
end

-- the pulses at time `t` (seconds); still: size 1, full strength
local function Breathe(fl, t, light)
    local n = 0
    if K.moving then
        local s = (math.sin(t * TAU / fl.sPeriod + fl.sPhase) + 1) / 2
        fl.scale = FL.scale[1] + s * (FL.scale[2] - FL.scale[1])
        local a = (math.sin(t * TAU / fl.aPeriod + fl.aPhase) + 1) / 2
        fl.alpha = FL.alpha[1] + a * (FL.alpha[2] - FL.alpha[1])
        n = a * 2 - 1
    else
        fl.scale, fl.alpha = 1, 1
    end
    fl.frame:SetAlpha(fl.alpha)
    local strength = K.HALO[light] or 0
    fl.glow:SetAlpha(strength * (1 + K.HALO_BREATH * n))
    PlaceFlame(fl)
end

-- ---------------------------------------------------------
-- The embers (Pass 1d): four, rising inside the firebox at dusk and night
-- while the room moves; never outside the firebox's rect
-- ---------------------------------------------------------
K.EMBERS = { count = 4, size = { 4, 6 }, rise = { 0.40, 0.70 }, secs = { 3.5, 6 },
    pause = { 0.5, 3 }, sway = 0.10, peak = 0.85 }
K.embers = {}
local function NewEmber(e, first)
    local E = K.EMBERS
    local r = math.random
    e.units = Span(r(), E.size[1], E.size[2])
    e.at = 0.2 + 0.6 * r()
    e.rise = Span(r(), E.rise[1], E.rise[2])
    e.secs = Span(r(), E.secs[1], E.secs[2])
    e.wait = first and r() * E.pause[2] or Span(r(), E.pause[1], E.pause[2])
    e.swayP = r() * TAU
    e.swaySecs = Span(r(), 1.8, 3.2)
    e.t = 0
    e.tex:Hide()
end
for i = 1, K.EMBERS.count do
    local tex = ST.hearth:CreateTexture(nil, "ARTWORK", nil, 3)
    A.Place(tex, "study", "glow-amber")
    pcall(tex.SetBlendMode, tex, "ADD")
    if tex.SetSnapToPixelGrid then pcall(tex.SetSnapToPixelGrid, tex, false) end
    local e = { tex = tex, i = i }
    NewEmber(e, true)
    K.embers[i] = e
end

-- an ember's rect (shares of the room) at its moment, inside the firebox
function K.EmberRect(e)
    local fb = A.RoomSpot("firebox")
    local W, H = ST.Size()
    local ws, hs = e.units / math.max(1, W), e.units / math.max(1, H)
    local p = math.min(1, math.max(0, e.t / e.secs))
    local floor = math.min(A.ROOM_MARKS.fireFloor, fb[2] + fb[4] - hs / 2)
    local cy = floor - e.rise * fb[4] * p
    local cx = fb[1] + fb[3] * e.at + fb[3] * K.EMBERS.sway * math.sin(e.swayP + e.t * TAU / e.swaySecs)
    cx = math.max(fb[1] + ws / 2, math.min(fb[1] + fb[3] - ws / 2, cx))
    cy = math.max(fb[2] + hs / 2, math.min(fb[2] + fb[4] - hs / 2, cy))
    return { cx - ws / 2, cy - hs / 2, ws, hs }, p
end

local function StepEmber(e, dt)
    if e.wait > 0 then
        e.wait = e.wait - dt
        if e.wait > 0 then e.tex:Hide() return end
        e.t = 0
    end
    e.t = e.t + dt
    if e.t >= e.secs then NewEmber(e) return end
    local r, p = K.EmberRect(e)
    local W, H = ST.Size()
    e.tex:ClearAllPoints()
    e.tex:SetPoint("TOPLEFT", ST.frame, "TOPLEFT", r[1] * W, -r[2] * H)
    e.tex:SetSize(math.max(1, r[3] * W), math.max(1, r[4] * H))
    local a = 1
    if p < 0.2 then a = p / 0.2 elseif p > 2 / 3 then a = (1 - p) * 3 end
    e.tex:SetAlpha(K.EMBERS.peak * a)
    e.tex:Show()
end

-- ---------------------------------------------------------
-- The shadow where the room meets the desk (Pass 1d)
-- ---------------------------------------------------------
-- A warm dark strip just above the desk's top edge, over the room and the
-- hearth and under the desk (on the keeps layer), going from clear at its
-- top to K.SHADE.alpha at the desk line. No painting; takes no mouse.
K.SHADE = { color = { 0.10, 0.06, 0.03 }, alpha = 0.40, flat = 0.16, top = 0.490 }
do
    local t = ST.keeps:CreateTexture(nil, "BACKGROUND")
    local c = K.SHADE.color
    local ok = false
    if t.SetGradient and CreateColor then
        ok = pcall(function()
            t:SetColorTexture(1, 1, 1, 1)
            t:SetGradient("VERTICAL", CreateColor(c[1], c[2], c[3], K.SHADE.alpha), CreateColor(c[1], c[2], c[3], 0))
        end)
    end
    if not ok then t:SetColorTexture(c[1], c[2], c[3], K.SHADE.flat) end
    K.shadeKind = ok and "gradient" or "flat"
    local line = A.ROOM_MARKS.deskLine
    ST.Place(t, 0, K.SHADE.top, 1, line - K.SHADE.top)
    K.shade = t
end

-- ---------------------------------------------------------
-- The banner on the chimney breast (Pass 1d)
-- ---------------------------------------------------------
-- The ONE place that knows which banner hangs: the player's faction
-- ("Alliance" or "Horde", read through the guarded readers), anything else
-- the neutral one. A picker later plugs in here. Returns key, faction word.
function ST.TapestryKey()
    local word
    pcall(function()
        if UnitFactionGroup then word = ns.SafeStr((UnitFactionGroup("player"))) end
    end)
    if word == "Alliance" then return "tapestry-alliance", word end
    if word == "Horde" then return "tapestry-horde", word end
    return "tapestry-neutral", word
end
-- the cloth tinted by the room's light (one texture, never repainted)
K.TAPESTRY_TINT = { day = { 1.00, 1.00, 1.00 }, dusk = { 0.86, 0.74, 0.64 }, night = { 0.72, 0.56, 0.44 } }
do
    -- (on the room's layer over the three paintings (sublevels 0 to 2), so
    -- the flames and their halos, on the hearth's layer, fall over it)
    local t = ST.room:CreateTexture(nil, "ARTWORK", nil, 3)
    if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
    ST.AtRect(t, "study", "tapestry-neutral")
    t:Hide()
    K.tapestry = t
end
function K.SyncTapestry(light)
    local key, word = ST.TapestryKey()
    local t = K.tapestry
    if key ~= K.tapKey then
        local _, level = A.Place(t, "study", key)
        K.tapKey, K.tapLevel = key, level
        if level ~= "art" then t:Hide() end
    end
    K.tapWord = word
    local c = K.TAPESTRY_TINT[light] or K.TAPESTRY_TINT.day
    t:SetVertexColor(c[1], c[2], c[3])
    K.tapTint = c
    if K.tapLevel == "art" then t:Show() end
end

-- the fire, the flames, the embers and the banner as the light says
function K.Sync(light)
    light = light or ST.light or ST.Light()
    local rule = A.ROOM_LIGHTS[light] or A.ROOM_LIGHTS.day
    local state = rule.fire == "lit" and "lit" or "low"
    local show = state == "lit" and K.high or K.low
    local hide = state == "lit" and K.low or K.high
    hide:Hide()
    ST.Place(show, K.FireRect(state))
    show:Show()
    K.state = state
    K.light = light
    local candles = light == "dusk" or light == "night"
    K.candlesLit = candles
    K.moving = (M.On and M.On()) and not (M.Resting and M.Resting() == "combat") or false
    for _, fl in ipairs(K.flames) do
        fl.frame:SetShown(candles)
        fl.halo:SetShown(candles and (K.HALO[light] or 0) > 0)
        Breathe(fl, K.clock, light)
    end
    if not K.moving then
        for _, fb in ipairs(K.flips) do M.Still(fb) end
    end
    if not (candles and K.moving) then
        for _, e in ipairs(K.embers) do e.tex:Hide() end
    end
    K.SyncTapestry(light)
    if C_Timer and C_Timer.After then
        C_Timer.After(0.3, function() if ST.frame:IsShown() then K.Log() end end)
    end
    return state
end
ST.OnReflow(function()
    for _, fl in ipairs(K.flames) do pcall(PlaceFlame, fl) end
end)
ST.OnPure(function(on) if K.shade then K.shade:SetShown(not on) end end)

-- ---------------------------------------------------------
-- The proof lines (each time the study shows)
-- ---------------------------------------------------------
-- left, bottom, width, height of a region in real pixels (ST.RealK)
local function Real(r)
    local k = ST.RealK(r)
    local ok, l, b, w, h = pcall(function() return r:GetLeft(), r:GetBottom(), r:GetWidth(), r:GetHeight() end)
    if not ok then return nil end
    l, b, w, h = tonumber(l), tonumber(b), tonumber(w), tonumber(h)
    if not (l and b and w and h) then return nil end
    return l * k, b * k, w * k, h * k
end
local function Drawn(r)
    local ok, v = pcall(function() return r:IsVisible() end)
    return ok and v and true or false
end
K.MARK_SLACK = 2    -- real pixels a flame's foot may sit from its mark

function K.Log()
    local fr = K.state == "lit" and K.high or K.low
    local es, x, y = 1, 0, 0
    pcall(function()
        es = tonumber(fr:GetEffectiveScale()) or 1
        x = tonumber(fr:GetLeft()) or 0
        y = tonumber(fr:GetBottom()) or 0
    end)
    local light = K.light or ST.light or "day"
    local shown, off, parts = 0, {}, {}
    local rl, rb, rw, rh = Real(ST.frame)
    for _, fl in ipairs(K.flames) do
        if fl.frame:IsShown() then
            shown = shown + 1
            local l, b, w, h = Real(fl.frame)
            if l and rl then
                local fx, fy = l + w / 2, b + h * (1 - FL.wick)
                local mx, my = rl + fl.x * rw, rb + rh - fl.y * rh
                local d = math.sqrt((fx - mx) ^ 2 + (fy - my) ^ 2)
                parts[#parts + 1] = string.format("%s at %d,%d %dx%d real px", fl.name, math.floor(fx + 0.5), math.floor(fy + 0.5),
                    math.floor(w + 0.5), math.floor(h + 0.5))
                if d > K.MARK_SLACK then off[#off + 1] = string.format("%s %.1f px", fl.name, d) end
            else
                parts[#parts + 1] = fl.name .. " (no place read)"
            end
        end
    end
    local candles = light == "dusk" or light == "night"
    local word = candles and string.format("flames %d shown", shown) or "flames 0 (day)"
    if candles and shown < #A.FLAMES then word = word .. " FLAME MISSING" end
    if #off > 0 then word = word .. " FLAME OFF ITS MARK (" .. table.concat(off, ", ") .. ")" end
    local line = string.format("%s at %d,%d %dx%d px; light %s, %s, %s%s", tostring(K.state), math.floor(x * es + 0.5), math.floor(y * es + 0.5),
        math.floor((fr:GetWidth() or 0) * es + 0.5), math.floor((fr:GetHeight() or 0) * es + 0.5),
        light, word, K.moving and "moving" or "still", #parts > 0 and ("; " .. table.concat(parts, "; ")) or "")
    K.line = line
    if ns.SelfCheckNote then ns.SelfCheckNote("study fire", line) end

    local halos = 0
    for _, fl in ipairs(K.flames) do if fl.halo:IsShown() then halos = halos + 1 end end
    K.haloLine = string.format("%s, strength %.2f (breathing %d%%), %d shown", light, K.HALO[light] or 0,
        math.floor(K.HALO_BREATH * 100 + 0.5), halos)
    if ns.SelfCheckNote then ns.SelfCheckNote("study halos", K.haloLine) end

    local alive, outside = 0, 0
    local fb = A.RoomSpot("firebox")
    for _, e in ipairs(K.embers) do
        if e.tex:IsShown() then
            alive = alive + 1
            local l, b, w, h = Real(e.tex)
            if l and rl then
                local fl_, ft = rl + fb[1] * rw, rb + rh - fb[2] * rh
                local fr_, fbt = fl_ + fb[3] * rw, rb + rh - (fb[2] + fb[4]) * rh
                if l < fl_ - 1 or l + w > fr_ + 1 or b < fbt - 1 or b + h > ft + 1 then outside = outside + 1 end
            end
        end
    end
    K.emberLine = string.format("%s, %d alive (%s)%s", light, alive,
        not candles and "none by day" or (K.moving and "rising" or "still: none"),
        outside > 0 and string.format(", %d EMBER OUTSIDE THE FIREBOX", outside) or ", all inside the firebox")
    if ns.SelfCheckNote then ns.SelfCheckNote("study embers", K.emberLine) end

    local t = K.tapestry
    local l, b, w, h = Real(t)
    local drawn = K.tapLevel == "art" and Drawn(t)
    local c = K.tapTint or K.TAPESTRY_TINT.day
    K.tapLine = string.format("faction %s, %s, tint %.2f %.2f %.2f, at %s, drawn %s%s", K.tapWord or "unknown", tostring(K.tapKey),
        c[1], c[2], c[3], l and string.format("%d,%d %dx%d real px", math.floor(l + 0.5), math.floor(b + 0.5), math.floor(w + 0.5), math.floor(h + 0.5)) or "unread",
        drawn and "yes" or "no", drawn and "" or " TAPESTRY NOT DRAWN")
    if ns.SelfCheckNote then ns.SelfCheckNote("study tapestry", K.tapLine) end

    local sd = K.shade and Drawn(K.shade)
    K.shadeLine = string.format("drawn %s, %s%s", sd and "yes" or "no", K.shadeKind or "flat", ST.Pure and ST.Pure() and " (pure room: put away)" or "")
    if ns.SelfCheckNote then ns.SelfCheckNote("study desk shadow", K.shadeLine) end
end

ST.OnLight(function(light) K.Sync(light) end)
ST.OnShown(function() K.Sync() end)
ns.Listen("setting", function(key)
    if (key == "bookMotion" or key == "roomMotion") and ST.frame:IsShown() then K.Sync() end
end)
ns.On({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function()
    if ST.frame:IsShown() then K.Sync() end
end)

-- one loop for the fire, the flames and the embers, while the study shows
-- and the room moves (a hidden hearth gets no OnUpdate)
ST.hearth:SetScript("OnUpdate", function(_, elapsed)
    if not K.moving then return end
    local dt = math.min(elapsed or 0, 0.25)
    K.clock = K.clock + dt
    for _, fb in ipairs(K.flips) do
        if fb.owner:IsShown() then Step(fb, dt) end
    end
    if K.candlesLit then
        local light = K.light or "dusk"
        for _, fl in ipairs(K.flames) do Breathe(fl, K.clock, light) end
        for _, e in ipairs(K.embers) do StepEmber(e, dt) end
    end
end)

-- ---------------------------------------------------------
-- The mantel (1.4.0: bare)
-- ---------------------------------------------------------
-- The round game icons are out for 1.4.0: nothing is drawn on the mantel,
-- nothing answers the mouse there. Kept on purpose for hand-painted props in
-- a later version: the data door ns.SetTrophies() and the trophy places in
-- the art table (A.TrophyRect, A.TROPHIES). The self-check still counts the
-- sets the door holds, so a later version can see what it would stand.
function K.SyncKeepsakes()
    local held = 0
    if ns.SetTrophies then
        local ok, list = pcall(ns.SetTrophies)
        if ok and type(list) == "table" then held = #list end
    end
    K.shown = 0
    K.held = held
    local line = string.format("none drawn (mantel bare in 1.4.0; %d sets held by the data door)", held)
    if line ~= K.keepLine then
        K.keepLine = line
        ns.Debug("ui", "study keepsakes: " .. line)
    end
    if ns.SelfCheckNote then ns.SelfCheckNote("study keepsakes", line) end
    return 0
end

ST.OnShown(function() K.SyncKeepsakes() end)
