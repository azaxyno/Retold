local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- WHAT MOVES IN THE ROOM (0.8.0, part 7; 0.8.1 from the new painting):
-- the fire burns in the firebox, under the hearth's stones (a layer of
-- the painting drawn over it), each candle flame flickers on its own
-- time, the light from the window and the fire's glow breathe, a few
-- sparks rise and dust drifts in the window's light. 0.8.1: it crackles
-- and patters softly, and rests while covered or in combat. The weather
-- at the window is UI_RoomWeather.lua.
--
-- 0.8.1 fix part 3: the fire, the candles and the rain are painted loops
-- (M.Flip): a sheet of painted frames shown one after another, each
-- fading into the next, drawn as light. One OnUpdate on the room (which
-- only runs while the window is shown) steps them, and only while the
-- room moves. 0.8.2: it steps them on every frame the game draws (not
-- 30 times a second), and each loop keeps its own time and its own pace,
-- which wanders a little, so the fades are smooth and nothing keeps step.
-- A thing that hangs (the key) sways a very little from its nail
-- (R.sways). Everything else uses Alpha and Translation animations (the
-- two kinds seen to play on this client), each looping group watched
-- (ns.WatchLoop: its first loop is logged). All of it sits behind the
-- Animations and Room motion switches. With them off the room simply
-- stands still: the first frame of each loop, the light as it is.
--
-- Where things are and which pictures they use: UI_RoomTheme.lua.
-- =========================================================
local R = UI.room
local T = UI.ROOM_THEME
local M = { groups = {}, lit = {}, always = {}, weather = {}, flips = {}, fades = {} }
UI.roomMotion = M

function M.On()
    return ns.Get("bookMotion") and ns.Get("roomMotion") and true or false
end

-- A looping group on `owner`, built by fn(ag); nil when the client can't
function M.Group(owner, name, list, looping, fn)
    if not owner.CreateAnimationGroup then return nil end
    local ag
    local ok = pcall(function()
        ag = owner:CreateAnimationGroup()
        fn(ag)
        ag:SetLooping(looping or "REPEAT")
    end)
    if not ok or not ag then return nil end
    ns.WatchLoop(ag, name)
    table.insert(list, ag)
    table.insert(M.groups, ag)
    return ag
end

function M.Alpha(ag, target, from, to, secs, startDelay, endDelay, order)
    local a = ag:CreateAnimation("Alpha")
    a:SetTarget(target)
    a:SetFromAlpha(from)
    a:SetToAlpha(to)
    a:SetDuration(secs)
    if startDelay and startDelay > 0 then a:SetStartDelay(startDelay) end
    if endDelay and endDelay > 0 then a:SetEndDelay(endDelay) end
    if order then a:SetOrder(order) end
    return a
end

function M.Move(ag, target, dx, dy, secs, startDelay)
    local a = ag:CreateAnimation("Translation")
    a:SetTarget(target)
    a:SetOffset(dx, dy)
    a:SetDuration(secs)
    if startDelay and startDelay > 0 then a:SetStartDelay(startDelay) end
    return a
end

-- a stable "random" share (0 to 1) for the n-th thing of a kind
function M.Rnd(n, salt)
    return ((n * 7919 + (salt or 0) * 104729) % 1000) / 1000
end

local Group, Alpha, Move, Rnd = M.Group, M.Alpha, M.Move, M.Rnd

-- =========================================================
-- Painted loops (0.8.1 fix part 3). M.Flip(owner, def, name, opts) lays
-- the loop `def` of the theme (file, size, cell, cols, count, fps) over
-- all of `owner`: two textures, this frame and the next, whose alphas
-- trade as the moment passes, so the frames fade into each other.
-- opts: start (the frame it starts on), rate (its own pace, 1 = the
-- theme's fps), drift and driftSecs (0.8.2: the pace wanders by that
-- share, up and down, over that many seconds; the loop's own by
-- default), crisp (no fade between frames), blend ("ADD" by default:
-- drawn as light), over (0.8.1: the frame under stays whole while the
-- next fades in over it, for a picture drawn as it is, so it never turns
-- see-through), layer, sub. The owner's alpha is the loop's strength;
-- an owner at alpha 0 or hidden is not stepped.
-- =========================================================
local function Cell(tex, def, i)
    local c, r = i % def.cols, math.floor(i / def.cols)
    local u, v = def.cell[1] / def.size[1], def.cell[2] / def.size[2]
    -- (1.1.1: half a texel in from each side, so the filter never reads
    -- the next cell of the sheet: no thin line along a flame's box)
    local du, dv = 0.5 / def.size[1], 0.5 / def.size[2]
    tex:SetTexCoord(c * u + du, (c + 1) * u - du, r * v + dv, (r + 1) * v - dv)
end

function M.Flip(owner, def, name, opts)
    opts = opts or {}
    local fb = { owner = owner, def = def, name = name, t = opts.start or 0, rate = opts.rate or 1,
        drift = opts.drift or def.drift, driftSecs = opts.driftSecs or def.driftSecs or 8,
        -- (where its pace is in its wandering: its own, by where it starts)
        phase = ((opts.start or 0) * 0.37 + #M.flips * 0.21) % 1,
        crisp = opts.crisp, over = opts.over, frame = -1, shown = 0 }
    for i, key in ipairs({ "a", "b" }) do
        local t = owner:CreateTexture(nil, opts.layer or "ARTWORK", nil, (opts.sub or 0) + i - 1)
        t:SetAllPoints(owner)
        t:SetTexture(def.file)
        pcall(t.SetBlendMode, t, opts.blend or "ADD")
        R.Steady(t)
        fb[key] = t
    end
    table.insert(M.flips, fb)
    M.Still(fb)
    return fb
end

-- a loop shown at the moment `t` (in frames, any number: it wraps)
local function Show(fb, t)
    local def = fb.def
    fb.t = t % def.count
    local i = math.floor(fb.t)
    if i ~= fb.frame then
        fb.frame = i
        Cell(fb.a, def, i)
        Cell(fb.b, def, (i + 1) % def.count)
        fb.shown = fb.shown + 1
    end
    local k = fb.crisp and 0 or (fb.t - i)
    fb.a:SetAlpha(fb.over and 1 or (1 - k))
    fb.b:SetAlpha(k)
end
M.Show = Show

-- one step of a loop, `dt` seconds on, at its own pace (or by its own
-- `driver`, the pet's)
local function Step(fb, dt)
    if fb.driver then return fb.driver(fb, dt) end
    local def = fb.def
    local rate = fb.rate
    if fb.drift then
        fb.phase = (fb.phase + dt / fb.driftSecs) % 1
        rate = rate * (1 + fb.drift * math.sin(fb.phase * 2 * math.pi))
    end
    Show(fb, fb.t + dt * def.fps * rate)
end

-- the loop standing still on its first frame (motion off, or resting)
function M.Still(fb)
    fb.frame = -1
    Cell(fb.a, fb.def, math.floor(fb.t) % fb.def.count)
    fb.a:SetAlpha(1)
    fb.b:SetAlpha(0)
end

-- A frame's alpha eased to `to` over `secs` while the room moves (at
-- once while it rests or is closed); done() is called when it gets there
function M.FadeTo(frame, to, secs, done)
    if not frame then return end
    local now = frame:GetAlpha() or 0
    local f = M.fades[frame]
    if f and f.to == to then return end
    if not M.moving or not secs or secs <= 0 or math.abs(now - to) < 0.005 then
        M.fades[frame] = nil
        frame:SetAlpha(to)
        if done then done() end
        return
    end
    M.fades[frame] = { to = to, speed = math.max(0.01, math.abs(to - now) / secs), done = done }
end

-- A thing that hangs (R.sways, from the theme's `sway`) swings a very
-- little about its nail: the picture is turned about its middle and moved
-- so the nail stays where it is. The swing dies down and picks up again,
-- so it is no metronome. `still`: hanging straight.
local function Sway(s, dt, still)
    local tex, def = s.tex, s.def
    if not tex.SetRotation then return end
    s.t = still and 0 or ((s.t or 0) + dt)
    local a = 0
    if not still then
        local swing = math.sin(s.t / def.secs * 2 * math.pi)
        local breath = 0.65 + 0.35 * math.sin(s.t / (def.secs * 3.3) * 2 * math.pi)
        a = math.rad(def.angle or 1) * swing * breath
    end
    if not pcall(tex.SetRotation, tex, a) then return end
    -- (the nail, from the picture's middle, y up; pivotX: 0.8.2, the key's
    -- tag hangs from a cord at its left end)
    local w, h = s.owner:GetWidth() or 0, s.owner:GetHeight() or 0
    local ux, uy = w * ((def.pivotX or 0.5) - 0.5), h * (0.5 - (def.pivot or 0))
    local c, sn = math.cos(a), math.sin(a)
    local dx, dy = ux - (ux * c - uy * sn), uy - (ux * sn + uy * c)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", s.owner, "TOPLEFT", dx, dy)
    tex:SetPoint("BOTTOMRIGHT", s.owner, "BOTTOMRIGHT", dx, dy)
    s.swung = (s.swung or 0) + 1
end

-- The one OnUpdate: a step on every frame the game draws, only while the
-- window is shown (an OnUpdate does not run on a hidden frame) and the
-- room moves
do
    local noted, steps = 0, 0
    local function Visible(f)
        return f:IsShown() and (f:GetAlpha() or 0) > 0.001
    end
    R.fx:HookScript("OnUpdate", function(_, elapsed)
        if not M.moving then return end
        -- (a hitch is not played back as a jump)
        local dt = math.min(elapsed or 0, 0.25)
        steps = steps + 1
        for _, fb in ipairs(M.flips) do
            if Visible(fb.owner) then Step(fb, dt) end
        end
        for _, s in ipairs(R.sways) do Sway(s, dt) end
        if M.FollowFire then M.FollowFire(dt) end
        for frame, f in pairs(M.fades) do
            local now = frame:GetAlpha() or 0
            local d = f.speed * dt
            if math.abs(f.to - now) <= d then
                frame:SetAlpha(f.to)
                M.fades[frame] = nil
                if f.done then pcall(f.done) end
            else
                frame:SetAlpha(now + (f.to > now and d or -d))
            end
        end
        -- the session report: how many painted frames the fire showed,
        -- how often the room is stepped and whether the key swings
        noted = noted + dt
        if noted >= 10 and ns.SelfCheckNote and M.fireFlips then
            local high, low = M.fireFlips.high.shown, M.fireFlips.low.shown
            ns.SelfCheckNote("room fire frames", string.format("%d shown (high %d, low %d)", high + low, high, low))
            if M.pet then
                ns.SelfCheckNote("room pet frames", string.format("%d shown, %d rounds", M.pet.flip.shown, M.pet.rounds or 0))
            end
            if M.fireSeen then ns.SelfCheckNote("room fire light", string.format("follows the flames (%.2f to %.2f)", M.fireSeen[1], M.fireSeen[2])) end
            ns.SelfCheckNote("room motion steps", string.format("%.0f a second", steps / noted))
            local swung = 0
            for _, s in ipairs(R.sways) do swung = swung + (s.swung or 0) end
            ns.SelfCheckNote("room sway", #R.sways .. " hanging, " .. (swung > 0 and "swinging" or "not turning on this client"))
            noted, steps = 0, 0
        end
    end)
end

-- =========================================================
-- The fire (0.8.1 fix part 3): two painted loops of the same fire, high
-- (dusk and night) and low (day, smaller and calmer), one fading into
-- the other when the light changes. The hearth's stones are drawn again
-- over it, then the fire's glow over both.
-- =========================================================
do
    local F = T.fire
    local holder = CreateFrame("Frame", nil, R.fx)
    holder:SetAllPoints(R.fx)
    holder:SetFrameLevel(R.fx:GetFrameLevel() + 1)
    M.fire = holder
    M.fireFlips = {}
    for _, key in ipairs({ "high", "low" }) do
        local def = F[key]
        local k = def.scale or 1
        local h = F.height * k
        local w = h * F.aspect / (T.aspect or 1.6)
        local f = CreateFrame("Frame", nil, holder)
        f:SetFrameLevel(holder:GetFrameLevel())
        R.Place(f, { F.at[1] - w / 2, F.at[2] - h * F.foot, w, h })
        f:SetAlpha(0)
        f:Show()
        M.fireFlips[key] = M.Flip(f, def, "room fire " .. key)
        M.fireFlips[key].frameOf = f
    end
    -- how strong it burns in a light, and which loop (0.8.1: in every
    -- light, low by day); false when it is out
    function M.FireFor(light)
        local l = T.lights[light]
        local strength = l and l.fire or 0
        local flames = l and l.flames or "high"
        for key, fb in pairs(M.fireFlips) do
            M.FadeTo(fb.frameOf, key == flames and strength or 0, F.change)
        end
        M.flames = flames
        return strength > 0
    end

    -- the hearth's stones, over the flames
    local front = CreateFrame("Frame", nil, R.fx)
    front:SetAllPoints(R.fx)
    front:SetFrameLevel(holder:GetFrameLevel() + 1)
    R.Painted(front, T.layers.hearth.rect, T.layers.hearth, "hearth")
    M.hearth = front

    -- sparks rise from the logs and fade
    local s = F.sparks
    holder.sparks = {}
    for i = 1, s.count or 0 do
        local t = R.fx:CreateTexture(nil, "OVERLAY")
        t:SetTexture(T.mote)
        t:SetBlendMode("ADD")
        t:SetVertexColor(1, 0.62, 0.20)
        t:SetAlpha(0)
        holder.sparks[i] = t
        Group(R.fx, "room sparks", M.lit, "REPEAT", function(ag)
            -- it rises and fades, then waits unseen: the wait is after
            -- the rise (never before it), so a spark is never seen
            -- standing still, and each one's own length sets them apart
            local secs = 2.6 + Rnd(i, 1) * 2.0
            t.move = Move(ag, t, 0, 60, secs)
            Alpha(ag, t, 0.95, 0, secs, nil, Rnd(i, 2) * 3.5)
        end)
    end
end

-- =========================================================
-- Candle flames: one painted loop, its foot on each wick of the
-- painting; each candle starts on its own frame and keeps its own pace,
-- which wanders in its own time, so no two flicker alike
-- =========================================================
M.candles = {}
do
    local C = T.candles
    for i, at in ipairs(C.at) do
        local c = CreateFrame("Frame", nil, R.fx)
        local k0 = at[3] or 1
        local bw, bh = C.box[1] * k0, C.box[2] * k0
        R.Place(c, { at[1] - bw / 2, at[2] - bh * (C.wick or 0.8), bw, bh })
        local pace, secs = C.pace or { 0.65, 1.35 }, C.driftSecs or { 5, 11 }
        c.flip = M.Flip(c, C.flame, "room candle", {
            start = math.floor(Rnd(i, 3) * C.flame.count),
            rate = pace[1] + Rnd(i, 4) * (pace[2] - pace[1]),
            drift = C.drift, driftSecs = secs[1] + Rnd(i, 5) * (secs[2] - secs[1]) })
        M.candles[i] = c
    end
end

-- =========================================================
-- Light (0.8.1 fix part 3): painted light, drawn as light. The sun's
-- shafts by day, the window's patch on the floor at dusk (warm) and by
-- the moon (pale blue), the fire's glow on the walls, chair and rug in
-- every light, and the small warm lights (lantern, chandelier). Each
-- one's frame carries its strength; its texture breathes.
-- =========================================================
local function Light(def, level, parent)
    local f = CreateFrame("Frame", nil, parent or R.fx)
    f:SetFrameLevel(level or R.fx:GetFrameLevel())
    R.Place(f, def.rect)
    local t = f:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(f)
    t:SetTexture(def.file)
    pcall(t.SetBlendMode, t, "ADD")
    R.Steady(t)
    f.tex = t
    f:SetAlpha(0)
    return f
end

M.light = {}
do
    local L = T.light
    -- the light from outside, dimmed as one while the weather is wet
    -- (UI_RoomWeather fades this frame)
    local outdoor = CreateFrame("Frame", nil, R.fx)
    outdoor:SetAllPoints(R.fx)
    outdoor:SetFrameLevel(R.fx:GetFrameLevel())
    M.outdoor = outdoor
    M.light.sun = Light(L.sun, nil, outdoor)
    M.light.window = Light(L.window, nil, outdoor)
    -- (over the hearth's stones: it is light on them)
    M.light.fire = Light(L.fire, M.hearth:GetFrameLevel() + 1)
    M.light.fire.tex:SetVertexColor(L.fire.color[1], L.fire.color[2], L.fire.color[3])
    for key, f in pairs(M.light) do
        local def = L[key]
        -- (0.8.2: the fire's light follows the flames, M.FollowFire)
        if not def.follow then
            Group(f, "room light " .. key, key == "fire" and M.lit or M.always, "BOUNCE", function(ag)
                Alpha(ag, f.tex, 1, def.breathe or 0.8, def.secs or 6)
            end)
        end
    end
end

-- 0.8.2: the fire's light on the room rises and falls with the flames: the
-- brightness of the frame the fire shows (the theme's `lum`), caught up
-- with softly, sets the strength of its glow on the walls and dims the
-- pieces near the hearth a little as it dies down (R.FireLight)
function M.FollowFire(dt)
    local fl = T.light.fire.follow
    local fb = M.fireFlips and M.fireFlips[M.flames or "high"]
    if not (fl and fb and fb.def.lum) then return end
    local lum, n = fb.def.lum, #fb.def.lum
    local i = math.floor(fb.t)
    local a, b = lum[i % n + 1] or 1, lum[(i + 1) % n + 1] or 1
    local want = a + (b - a) * (fb.t - i)
    local level = M.fireLevel or want
    level = level + (want - level) * math.min(1, dt / math.max(0.01, fl[2]))
    M.fireLevel = level
    M.light.fire.tex:SetAlpha(fl[1] + (1 - fl[1]) * level)
    R.SetFire(level)
    local seen = M.fireSeen or { level, level }
    seen[1], seen[2] = math.min(seen[1], level), math.max(seen[2], level)
    M.fireSeen = seen
end

-- How strong each light is now, from the room's night and warmth and the
-- light's name (the fire's glow)
function M.SyncLight(night, warm)
    local L = T.light
    night, warm = night or R.night or 0, warm or R.warm or 0
    local sun = (1 - night) * (1 - warm) * L.sun.strength
    M.light.sun:SetAlpha(sun)
    -- the window's patch: warm at dusk, the moon at night
    local d, n = L.window.dusk, L.window.night
    local ds, ns_ = warm, night * (1 - warm)
    local sum = ds + ns_
    if sum > 0.001 then
        local r = (d[1] * ds + n[1] * ns_) / sum
        local g = (d[2] * ds + n[2] * ns_) / sum
        local b = (d[3] * ds + n[3] * ns_) / sum
        M.light.window.tex:SetVertexColor(r, g, b)
    end
    M.light.window:SetAlpha(ds * d[4] + ns_ * n[4])
    local glow = (T.lights[R.light or R.LightNow()] or {}).glow or 1
    M.light.fire:SetAlpha(L.fire.color[4] * glow)
end
R.OnMix(function(night, warm) M.SyncLight(night, warm) end)

-- the small warm lights that breathe (the lantern, the chandelier)
M.glows = {}
for i, g in ipairs(T.glows.at) do
    local c = CreateFrame("Frame", nil, R.fx)
    c:SetFrameLevel(M.hearth:GetFrameLevel() + 1)
    R.PlaceAround(c, g[1], g[2], g[3])
    local t = c:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(c)
    t:SetTexture(T.glows.file)
    t:SetBlendMode("ADD")
    -- its strength is its alpha, and the breathing moves that same alpha
    t:SetVertexColor(g.color[1], g.color[2], g.color[3])
    t:SetAlpha(g.color[4])
    c.tex, c.strength = t, g.color[4]
    M.glows[i] = c
    Group(c, "room glow", M.lit, "BOUNCE", function(ag)
        Alpha(ag, t, g.color[4], g.color[4] * 0.55, 1.6 + Rnd(i, 3) * 1.2)
    end)
end

-- =========================================================
-- The pet: a faerie dragon asleep on the fur carpet by the hearth,
-- the painted loop drawn as it is, in the light of its part of the
-- room, in every light. It lies in front of the hearth's stones, with a
-- soft shadow where it touches the fur. It sleeps on (stands still)
-- while the room rests. No sound.
-- =========================================================
-- The pet's pace, in real seconds (the loop steps by dt, so it is the
-- same at 60 or 165 FPS). The fire loops in 4 to 5.3 s; the pet is a little slower still. Its painted clip was cut with three times the
-- frames and kept the old 9 to 12 a second, so a round took 8 to 11 s.
-- `roundSecs`: how long one round (the clip played through) takes, a time
-- of its own each round. The lying still between rounds is the theme's
-- `pet.rest.secs`. Hover (1.1.0): when the cursor comes near the sleeping pet it stirs: its next round starts after `stirSecs` instead of the rest of its pause. Never a click, never a sound, never a faster round.
M.ROOM_PET = { roundSecs = { 4.8, 6.2 }, stirSecs = 1.6, stirCooldown = 25 }

if T.pet then
    local P = T.pet
    local f = CreateFrame("Frame", nil, R.fx)
    f:SetFrameLevel(M.hearth:GetFrameLevel() + 2)
    local w = P.width
    local h = w * (T.aspect or 1.6) * P.cell[2] / P.cell[1]
    R.Place(f, { P.at[1] - w / 2, P.at[2] - h, w, h })
    if P.shadow then
        local sh = P.shadow
        local t = f:CreateTexture(nil, "BACKGROUND")
        t:SetTexture(T.glows.file)
        t:SetVertexColor(0, 0, 0)
        t:SetAlpha(sh.alpha or 0.4)
        R.Place(t, { P.at[1] + (sh.dx or 0) - sh.w / 2, P.at[2] + (sh.dy or 0) - sh.h / 2, sh.w, sh.h })
        R.Steady(t)
        f.shadow = t
    end
    local rest = P.rest or { frames = { 0 }, secs = { 6, 6 } }
    local play = P.play or { fps = { P.fps, P.fps } }
    f.flip = M.Flip(f, P, "room pet", { blend = "BLEND", over = true, start = rest.frames[1] })
    local tone = P.tone
    for _, t in ipairs({ f.flip.a, f.flip.b }) do
        R.Shade(t, P.shade)
        if tone then
            if tone.tint then R.Tint(t, tone.tint[1], tone.tint[2], tone.tint[3]) end
            if tone.desaturate and t.SetDesaturation then
                f.toned = pcall(t.SetDesaturation, t, tone.desaturate) and "calmed" or "desaturation refused"
            end
        end
        -- (it lies in the fire's light: it dims a little as the fire does)
        R.FireLight(t, P.fire)
    end
    M.pet = f
    -- 0.8.2: the clip plays in rounds, from one calm frame to the next,
    -- with a still pause on each. `seq` is the clip's frames in order
    -- without the skipped ones; `calm` the places of the rest frames in it.
    local skip = {}
    for _, r in ipairs(play.skip or {}) do
        for i = r[1], r[2] do skip[i] = true end
    end
    local seq, calm = {}, {}
    for i = 0, P.count - 1 do
        if not skip[i] then
            table.insert(seq, i)
            for _, r in ipairs(rest.frames) do
                if r == i then table.insert(calm, #seq) end
            end
        end
    end
    if #calm == 0 then calm = { 1 } end
    -- (the frames past the last calm one lead round to the first)
    f.rounds, f.calm = 0, 1
    local function Pause()
        local s = rest.secs or { 6, 6 }
        return s[1] + Rnd(f.rounds + 1, 31) * (s[2] - s[1])
    end
    f.wait = Pause()
    f.seq, f.skipped = seq, P.count - #seq
    -- a place in the clip (a share between two of its frames)
    local function At(fb, pos)
        local n = #seq
        local i = math.floor(pos)
        local k = pos - i
        -- (1.0.1, the author 5 Dec, twice: "flickers when it's in animation".
        -- Two frames laid over each other add up where the painting is
        -- see-through (the wings, the soft edge): half way between them
        -- those parts were darker than in either frame, then light again
        -- at the next frame, ten times a second. However the two are
        -- faded, the overlap does that. The painted loop is shown one
        -- whole frame at a time, as it was painted; the nearest one.)
        local fa = seq[(i - 1 + (k >= 0.5 and 1 or 0)) % n + 1]
        if fa ~= fb.frame then
            fb.frame = fa
            Cell(fb.a, fb.def, fa)
            fb.shown = fb.shown + 1
        end
        fb.a:SetAlpha(1)
        fb.b:SetAlpha(0)
        fb.t = fa
    end
    f.flip.driver = function(fb, dt)
        local now = f.now
        if now then
            -- a round eases in and out (half smoothstep, half even), so the
            -- clip never starts or stops at a sudden speed; its length in
            -- real seconds stays what `roundSecs` says
            now.t = (now.t or 0) + dt
            local u = math.min(1, now.t / now.secs)
            local e = 0.5 * u + 0.5 * u * u * (3 - 2 * u)
            now.pos = now.from + (now.to - now.from) * e
            if u >= 1 then
                f.calm = now.calm
                f.now = nil
                f.wait = Pause()
                At(fb, calm[f.calm])
            else
                At(fb, now.pos)
            end
            return
        end
        -- (hover: the cursor over the resting pet wakes its next round early,
        -- once per visit and not more often than the cooldown)
        f.cool = math.max(0, (f.cool or 0) - dt)
        local over = f:IsVisible() and MouseIsOver and MouseIsOver(f) and true or false
        if over and not f.hover and f.cool <= 0 and f.wait > M.ROOM_PET.stirSecs then
            f.wait, f.cool = M.ROOM_PET.stirSecs, M.ROOM_PET.stirCooldown
            f.stirs = (f.stirs or 0) + 1
            if ns.SelfCheckNote and f.stirs <= 3 then
                ns.SelfCheckNote("room pet stir " .. f.stirs, string.format("cursor over the pet at frame %d: its next round in %.1f s", fb.frame or -1, f.wait))
            end
            if ns.SelfCheckSeen then ns.SelfCheckSeen("room pet hover", f.stirs .. " stirs") end
            ns.Debug("info", string.format("room pet: stirred by the cursor (%d), next round in %.1f s", f.stirs, f.wait))
        end
        f.hover = over
        f.wait = f.wait - dt
        if f.wait <= 0 then
            f.rounds = f.rounds + 1
            local nxt = f.calm % #calm + 1
            local from, to = calm[f.calm], calm[nxt]
            if to <= from then to = to + #seq end
            local rs = M.ROOM_PET.roundSecs
            local secs = rs[1] + Rnd(f.rounds, 37) * (rs[2] - rs[1])
            local fps = (to - from) / secs
            f.now = { pos = from, from = from, to = to, fps = fps, secs = secs, t = 0, calm = nxt }
            if f.rounds <= 3 and ns.SelfCheckNote then
                ns.SelfCheckNote("room pet restart " .. f.rounds, string.format("from frame %d (place %d) to place %d, %d frames in %.2f s", seq[from], from, to, to - from, secs))
            end
            if f.rounds == 1 then ns.Debug("info", string.format("room pet: first round (%d frames at %.1f a second)", to - from, fps)) end
            if f.rounds == 1 and ns.SelfCheckSeen then
                ns.SelfCheckSeen("room pet first round", string.format("%d frames, %.1f fps, %.2f s", to - from, fps, secs))
            end
        elseif fb.frame ~= seq[calm[f.calm]] then
            At(fb, calm[f.calm])
        end
    end
    if ns.SelfCheckSeen then
        local rs = M.ROOM_PET.roundSecs
        ns.SelfCheckSeen("room pet", string.format("round %.1f to %.1f s", rs[1], rs[2]))
    end
    ns.Debug("info", string.format("room pet: %d frames (%d skipped), rests on %d frames for %d to %d s, colors %s",
        #seq, f.skipped, #calm, rest.secs[1], rest.secs[2], tostring(f.toned or "as painted")))
end

-- =========================================================
-- Dust: a few motes drift out and back in the window's light
-- =========================================================
M.dust = {}
for i = 1, T.dust.count or 0 do
    local t = R.fx:CreateTexture(nil, "OVERLAY")
    t:SetTexture(T.mote)
    t:SetBlendMode("ADD")
    t:SetVertexColor(1, 0.92, 0.75)
    t:SetAlpha(0)
    M.dust[i] = t
    Group(R.fx, "room dust", M.always, "BOUNCE", function(ag)
        local secs = 5 + Rnd(i, 4) * 5
        t.move = Move(ag, t, 20 + Rnd(i, 5) * 30, 10 + Rnd(i, 6) * 26, secs)
        Alpha(ag, t, 0, 0.28, secs)
    end)
end

-- sparks and dust are placed in pixels, so they are placed again when
-- the window changes size
local function PlaceMotes()
    local w, h = R.Size()
    local s = T.fire.sparks
    for i, t in ipairs(M.fire.sparks) do
        local size = math.max(2, (2 + Rnd(i, 7) * 2) * R.Unit())
        t:SetSize(size, size)
        t:ClearAllPoints()
        t:SetPoint("CENTER", R.frame, "TOPLEFT", (s[1] + Rnd(i, 8) * s[3]) * w, -s[2] * h)
        if t.move then pcall(t.move.SetOffset, t.move, (Rnd(i, 9) - 0.5) * 14, s[4] * h * (0.6 + Rnd(i, 10) * 0.4)) end
    end
    local d = T.dust.rect
    for i, t in ipairs(M.dust) do
        local size = math.max(2, (2 + Rnd(i, 11) * 2) * R.Unit())
        t:SetSize(size, size)
        t:ClearAllPoints()
        t:SetPoint("CENTER", R.frame, "TOPLEFT", (d[1] + Rnd(i, 12) * d[3]) * w, -(d[2] + Rnd(i, 13) * d[4]) * h)
    end
    if M.PlaceWeather then M.PlaceWeather() end
end
UI.AddReflow(PlaceMotes)

-- =========================================================
-- Play or rest, by the switches, the light and the weather
-- =========================================================
local function Run(list, on)
    for _, ag in ipairs(list) do
        if on then
            if not ag:IsPlaying() then ag:Play() end
        elseif ag:IsPlaying() then
            ag:Stop()
        end
    end
end
M.Run = Run

local function Shown(list, on)
    for _, x in ipairs(list) do
        if on then x:Show() else x:Hide() end
    end
end
M.Shown = Shown

-- 0.8.1: the speed guard. Everything that moves rests while the study is
-- hidden, covered (an open book or leaf: M.SetCovered) or in combat; the
-- weather it had comes back when it is uncovered.
M.covered = {}
function M.SetCovered(key, on)
    on = on and true or nil
    if M.covered[key] == on then return end
    M.covered[key] = on
    M.Sync()
end

function M.Resting()
    if next(M.covered) then return "covered" end
    -- (the fight's own events say so first: the game's lockdown starts
    -- only after PLAYER_REGEN_DISABLED has been heard)
    if M.fighting then return "combat" end
    if InCombatLockdown then
        local ok, c = pcall(InCombatLockdown)
        if ok and c then return "combat" end
    end
    return nil
end

function M.Sync()
    local visible = UI.frame:IsShown()
    local resting = M.Resting()
    if resting ~= M.rested and visible then
        ns.Debug("info", "room motion: " .. (resting and ("resting (" .. resting .. ")") or "moving"))
        -- (kept in the session report too: the log rolls past a fight)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("room motion", resting and ("resting (" .. resting .. ")") or "moving") end
    end
    M.rested = resting
    local move = M.On() and visible and not resting
    M.moving = move and true or false
    local light = R.light or R.LightNow()
    local lit = R.Lit() and M.FireFor(light)
    -- the fire and the flames show whenever the light is lit; they only
    -- move while motion is on
    if lit then M.fire:Show() else M.fire:Hide() end
    Shown(M.fire.sparks, lit and move)
    Shown(M.candles, lit)
    Shown(M.glows, lit)
    Shown(M.dust, move)
    -- the warm glows are weaker by day (each glow frame's own alpha, so
    -- the breathing on its picture goes on as it is)
    local glow = (T.lights[light] or {}).glow or 1
    for _, c in ipairs(M.glows) do c:SetAlpha(glow) end
    if not move then
        for _, fb in ipairs(M.flips) do M.Still(fb) end
        for _, sw in ipairs(R.sways) do Sway(sw, 0, true) end
        for frame, f in pairs(M.fades) do
            frame:SetAlpha(f.to)
            M.fades[frame] = nil
            if f.done then pcall(f.done) end
        end
        for _, c in ipairs(M.glows) do c.tex:SetAlpha(c.strength) end
        for _, f in pairs(M.light) do f.tex:SetAlpha(1) end
        M.fireLevel = nil
        R.SetFire(1)
    end
    Run(M.lit, move and lit)
    Run(M.always, move)
    -- (the weather the study has; while it rests it is hidden, not changed)
    local seen = M.SyncWeather and M.SyncWeather(move, visible, light) or "clear"
    M.SyncLight()
    if M.SyncSound then M.SyncSound(move, seen) end
end

-- =========================================================
-- 0.8.1: the room's quiet sounds (theme `sounds`): the fire crackles and
-- the rain patters while the room moves, on the ambience channel. A sound
-- is played again as it ends; each start and stop is one log line.
-- =========================================================
do
    local S = T.sounds or {}
    local live = {}
    local function Playing(h)
        if not h then return false end
        if C_Sound and C_Sound.IsPlaying then
            local ok, on = pcall(C_Sound.IsPlaying, h)
            if ok then return on and true or false end
        end
        return nil
    end
    -- why the game would not play an ambience sound, as far as its own
    -- settings tell (nil: they all allow it)
    function M.SoundOff()
        if not GetCVar then return nil end
        local function cv(k) local okC, v = pcall(GetCVar, k) return okC and v or nil end
        if cv("Sound_EnableAllSound") == "0" then return "the game's sound is off" end
        if cv("Sound_EnableAmbience") == "0" then return "the game's ambient sound is off" end
        local vol = tonumber(cv("Sound_AmbienceVolume") or "")
        if vol and vol <= 0 then return "the ambience volume is at zero" end
        return nil
    end
    local function Start(key, id)
        local l = live[key]
        if not l then l = {} live[key] = l end
        if not PlaySoundFile or not id then return end
        local ok, will, handle = pcall(PlaySoundFile, id, "Ambience")
        if l.handle and StopSound then pcall(StopSound, l.handle, S.fade) end
        l.handle, l.at = (ok and will) and handle or nil, GetTime()
        if not l.said then
            l.said = true
            -- (0.8.1 last test: and why, when the client says no)
            local why = not (ok and will) and M.SoundOff() or nil
            ns.Debug("info", "room sound: " .. key .. (ok and will and " playing" or (" refused by the client" ..
                (why and (" (" .. why .. ")") or (" (sound on: file " .. tostring(id) .. " not in this client?)")))))
            if ns.SelfCheckSeen then ns.SelfCheckSeen("room sound", key .. ((ok and will) and " played" or (" refused" .. (why and (", " .. why) or ", file?")))) end
        end
    end
    local function Stop(key)
        local l = live[key]
        if not l or not l.on then return end
        if l.handle and StopSound then pcall(StopSound, l.handle, S.fade) end
        l.handle, l.on, l.said = nil, nil, nil
        ns.Debug("info", "room sound: " .. key .. " stopped")
    end
    local function Want(key, id, on)
        local l = live[key]
        if on then
            if not (l and l.on) then
                Start(key, id)
                live[key].on = true
            end
        else
            Stop(key)
        end
    end
    function M.SyncSound(move, weather)
        -- (0.8.3.1, the author: the speaker in the corner while you're away mutes them)
        local on = move and UI.frame:IsShown() and ns.Get("roomSound") ~= false
        Want("fire", S.fire, on)
        Want("rain", S.rain, on and S.rainWith and S.rainWith[weather] or false)
    end
    -- a sound that ended is played again (a client that can't tell: every
    -- few seconds, the old one fading under the new)
    local acc = 0
    R.fx:HookScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.5 then return end
        acc = 0
        for key, l in pairs(live) do
            if l.on then
                local p = Playing(l.handle)
                if p == false or (p == nil and GetTime() - (l.at or 0) >= (S.every or 9)) then
                    Start(key, S[key])
                end
            end
        end
    end)
end

-- 0.8.1: the frame rate with the study open and closed, sampled every
-- few seconds, for the session report (a slowdown shows up in the log)
do
    local fps = { open = { n = 0, sum = 0 }, closed = { n = 0, sum = 0 } }
    M.fps = fps
    function M.SampleFps()
        if not GetFramerate then return end
        local ok, f = pcall(GetFramerate)
        f = ok and tonumber(f)
        if not f or f <= 0 then return end
        local k = UI.frame:IsShown() and "open" or "closed"
        fps[k].n, fps[k].sum = fps[k].n + 1, fps[k].sum + f
        if ns.SelfCheckNote then
            ns.SelfCheckNote("fps study " .. k, string.format("%.0f (%d samples)", fps[k].sum / fps[k].n, fps[k].n))
        end
    end
    if C_Timer and C_Timer.NewTicker then pcall(C_Timer.NewTicker, 15, M.SampleFps) end
end

-- 0.8.1 fix part 3: the big painted sheets are let go a minute after the
-- study closes (so the game can free them) and set again when it opens
do
    local closedAt
    local function Sheets(on)
        if M.sheetsOn == on then return end
        M.sheetsOn = on
        for _, fb in ipairs(M.flips) do
            for _, t in ipairs({ fb.a, fb.b }) do pcall(t.SetTexture, t, on and fb.def.file or nil) end
            if on then M.Still(fb) end
        end
        ns.Debug("info", "room sheets " .. (on and "loaded" or "let go"))
    end
    M.sheetsOn = true
    function M.Sheets(on) Sheets(on) end
    UI.frame:HookScript("OnShow", function() closedAt = nil Sheets(true) end)
    UI.frame:HookScript("OnHide", function()
        local at = GetTime()
        closedAt = at
        if C_Timer and C_Timer.After then
            pcall(C_Timer.After, 60, function()
                if closedAt == at and not UI.frame:IsShown() then Sheets(false) end
            end)
        end
    end)
end

R.OnLight(function() M.Sync() end)
ns.On({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function(event)
    M.fighting = (event == "PLAYER_REGEN_DISABLED") or nil
    if UI.frame:IsShown() then M.Sync() end
end)
ns.Listen("setting", function(key)
    if key == "bookMotion" or key == "roomMotion" or key == "roomWeather" or key == "roomSound" then M.Sync() end
end)
UI.frame:HookScript("OnShow", function()
    if M.PickWeather then M.picked = M.PickWeather() end
    PlaceMotes()
    M.Sync()
end)
UI.frame:HookScript("OnHide", function() M.Sync() end)
PlaceMotes()
