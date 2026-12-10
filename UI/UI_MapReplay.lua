local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The way map, the replay and the motion (0.8.1, the living map).
--
--  * The story clock: the quill moves at an even pace along its line.
--    A stretch where nothing moved shrinks to a short beat, a boss fight
--    to a held breath, so a long run plays in well under a minute.
--    Mp.RunOf(s) / Mp.StoryOf(T) turn replay seconds into seconds of the
--    run and back.
--  * Mp.Show(T, jump) draws the moment T: the line up to the quill, the
--    pins that had happened, the party. Going forward, each new pin
--    plays its small motion (a seal is pressed, a medallion glints, an
--    ink drop lands, a moment is written); a jump (a scrub) shows the
--    moment at once.
--  * Every motion is a tween on the window's one OnUpdate (Mp.Tween,
--    Mp.StepTweens) and is counted in the self-check under its name.
--    With Options > Effects > Animations off a tween ends at once.
-- =========================================================
local Mp = UI.wayMap or {}
UI.wayMap = Mp

local floor, min, max, abs, sin, cos, pi = math.floor, math.min, math.max, math.abs, math.sin, math.cos, math.pi

-- (0.8.2, the author: calmer; the party pawn's scarf keeps its own pace,
-- Mp.PARTY_FPS in UI_MapPieces.lua, whatever the map's speed)
Mp.PACE = 14         -- replay seconds for a line as long as the map is wide
Mp.BEAT = 0.6        -- ... for a stretch where nothing moved, or a lifted pen
Mp.HOLD = 1.0        -- ... for a boss fight or a long stop
Mp.SHORTEST, Mp.LONGEST = 8, 60
Mp.SLOW = 1.5        -- every pin's motion takes this much longer than in 0.8.1
-- 0.8.3 (the author: the small map moved far too fast): a page turn's walk
-- takes about as long as the eye needs on the new pages, calm and even
-- along the road, never a dash
-- (1.0.1, the author: "moves way too fast": the walk now takes about as long
-- as the spread takes to read, so the party is still on its way while
-- the words are read)
Mp.WALK_MIN, Mp.WALK_MAX = 14, 45 -- seconds a page turn's walk takes
Mp.WALK_WORDS = 300               -- ... the words that make the longest walk
Mp.WALK_JUMP = 0.6                -- ... a click on a place in the list
Mp.SPEEDS = { 1, 2, 4 }

-- =========================================================
-- Tweens
-- =========================================================
Mp.tweens = {}
local keys = {}

local function EaseOut(u) return 1 - (1 - u) * (1 - u) end
Mp.EaseOut = EaseOut

-- fn(u) runs each frame with u from 0 to 1; one tween per key (a new one
-- replaces the old, which ends at once)
function Mp.Tween(key, secs, fn, done, name)
    local old = Mp.tweens[key]
    if old then
        Mp.tweens[key] = nil
        old.fn(1)
        if old.done then old.done() end
        -- (a walk replaced by a newer one is a stopped animation, still reported)
        if old.name then ns.AnimDone({ rpcPlayAt = old.at }, old.name, true) end
    end
    if not UI.motion.On() or secs <= 0 then
        fn(1)
        if done then done() end
        return false
    end
    Mp.tweens[key] = { t = 0, secs = secs, fn = fn, done = done, name = name, at = GetTime() }
    fn(0)
    Mp.Wake()
    return true
end

function Mp.StepTweens(dt)
    local n = 0
    for key in pairs(Mp.tweens) do n = n + 1 keys[n] = key end
    for i = 1, n do
        local key = keys[i]
        keys[i] = nil
        local tw = Mp.tweens[key]
        if tw then
            tw.t = tw.t + dt
            local u = min(1, tw.t / tw.secs)
            tw.fn(u)
            if u >= 1 and Mp.tweens[key] == tw then
                Mp.tweens[key] = nil
                if tw.done then tw.done() end
                if tw.name then ns.AnimDone({ rpcPlayAt = tw.at }, tw.name) end
            end
        end
    end
    return next(Mp.tweens) ~= nil
end

-- Ends tweens at once: the pins' own (a scrub, a new tab), or with
-- `all` every one (the window closes)
function Mp.EndTweens(all)
    local n = 0
    for key in pairs(Mp.tweens) do
        if all or type(key) ~= "string" then n = n + 1 keys[n] = key end
    end
    for i = 1, n do
        local tw = Mp.tweens[keys[i]]
        Mp.tweens[keys[i]] = nil
        keys[i] = nil
        if tw then
            tw.fn(1)
            if tw.done then tw.done() end
        end
    end
end

-- =========================================================
-- The story clock
-- =========================================================
function Mp.BuildClock(way)
    local knots, s, prev = { { T = 0, s = 0 } }, 0, nil
    for _, sm in ipairs(way.samples or {}) do
        if not prev then
            if sm.t > 5 then s = s + Mp.BEAT end
        elseif sm.stroke == prev.stroke then
            local dx, dy = sm.x - prev.x, (sm.y - prev.y) * 0.667
            local d = math.sqrt(dx * dx + dy * dy)
            if d > 0 then s = s + max(0.01, d * Mp.PACE)
            elseif sm.t > prev.t then s = s + ((sm.t - prev.t) >= 60 and Mp.HOLD or Mp.BEAT) end
        else
            s = s + Mp.BEAT + (sm.tab ~= prev.tab and 0.4 or 0)
        end
        knots[#knots + 1] = { T = sm.t, s = s }
        prev = sm
    end
    local dur = way.dur or 0
    if dur > knots[#knots].T then
        s = s + (prev and Mp.BEAT or Mp.SHORTEST)
        knots[#knots + 1] = { T = dur, s = s }
    end
    local total = knots[#knots].s
    if total > 0 then
        local k = max(Mp.SHORTEST, min(Mp.LONGEST, total)) / total
        for _, kn in ipairs(knots) do kn.s = kn.s * k end
    end
    way.knots, way.len = knots, knots[#knots].s
    return knots
end

local function Find(knots, v, key)
    local lo, hi = 1, #knots
    while lo < hi do
        local mid = floor((lo + hi + 1) / 2)
        if knots[mid][key] <= v then lo = mid else hi = mid - 1 end
    end
    return lo
end

-- Replay seconds to seconds of the run
function Mp.RunOf(s)
    local k = Mp.way and Mp.way.knots
    if not k then return 0 end
    if s >= k[#k].s then return k[#k].T end
    local i = Find(k, s, "s")
    local a, b = k[i], k[i + 1]
    if not b or b.s <= a.s then return a.T end
    return a.T + (b.T - a.T) * (s - a.s) / (b.s - a.s)
end

function Mp.StoryOf(T)
    local k = Mp.way and Mp.way.knots
    if not k then return 0 end
    if T >= k[#k].T then return k[#k].s end
    local i = Find(k, T, "T")
    local a, b = k[i], k[i + 1]
    if not b or b.T <= a.T then return a.s end
    return a.s + (b.s - a.s) * (T - a.T) / (b.T - a.T)
end

-- =========================================================
-- Pins by time, and their motions
-- =========================================================
local function Timeline(tab)
    if tab.timeline then return tab.timeline end
    local list = {}
    for _, m in ipairs(tab.seals) do list[#list + 1] = { t = m.t, m = m, kind = "seal" } end
    for _, m in ipairs(tab.medals) do
        list[#list + 1] = { t = m.t, m = m, kind = "medal" }
        if m.tw then list[#list + 1] = { t = m.tw, m = m, kind = "crack" } end
        if m.tk and m.pin and m.pin.piece then list[#list + 1] = { t = m.tk, m = m, kind = "kill" } end
    end
    for _, m in ipairs(tab.marks) do list[#list + 1] = { t = m.t, m = m, kind = "mark" } end
    for _, m in ipairs(tab.notes) do list[#list + 1] = { t = m.t + 0.01, m = m, kind = "note" } end
    table.sort(list, function(a, b) return a.t < b.t end)
    tab.timeline = list
    return list
end

local function Lit(m)
    return Mp.lit ~= nil and Mp.lit[m] == true
end

-- 0.8.2: a boss piece standing, fallen ("boss_down") or chipped after
-- beating the party ("boss_survived"); its foot stays on the way
local function BossPiece(p, name)
    if not p.piece then return end
    p.piece = name
    Mp.Tile(p.tex, "pieces", name)
    local size = Mp.PIECE.boss
    p.texDY = (Mp.Rise(name, size) - Mp.Rise("boss", size)) * (Mp.pinScale or 1)
    p.tex:ClearAllPoints()
    p.tex:SetPoint("CENTER", 0, p.texDY)
    -- (a beaten boss lies pale)
    p.tex:SetAlpha(name == "boss_down" and Mp.BEATEN_ALPHA or 1)
end
Mp.BEATEN_ALPHA = 0.55

-- A pin as it rests: shown or not, whole
local function Rest(it, on)
    local m = it.m
    if it.kind == "note" then
        local n = m.note
        if not n then return end
        -- (the small map stays calm: no written moments)
        on = on and not Mp.small
        n.busy = nil
        n:SetShown(on)
        n.line:SetShown(on)
        n.leaf:SetShown(on)
        n.words:SetAlpha(1)
        n.sub:SetAlpha(1)
        if on then Mp.NoteLine(n, 1) end
        return
    end
    local p = m.pin
    if not p then return end
    if it.kind == "crack" and p.piece then BossPiece(p, on and "boss_survived" or "boss") return end
    if it.kind == "kill" then BossPiece(p, on and "boss_down" or "boss") return end
    if it.kind == "crack" then p.crack:SetShown(on) return end
    -- 0.8.2: a place has no piece on the map; beside the book only the
    -- chapter's boss stands (where we are is the road and the party)
    if p.off then on = false end
    -- (1.0.1, the author 5 Dec: the short tale's map also shows where its spoils
    -- were found and where someone fell: its host says which marks stay,
    -- Mp.KeepInBook(m))
    if Mp.BookView() then
        on = (it.kind == "medal" and m == Mp.chapterBoss)
            or (on and it.kind == "mark" and Mp.KeepInBook ~= nil and Mp.KeepInBook(m) and true) or false
    end
    p.busy = nil
    p:SetShown(on)
    p:SetAlpha(1)
    p:EnableMouse(true)
    p.tex:ClearAllPoints()
    p.tex:SetPoint("CENTER", 0, p.texDY or 0)
    Mp.PinSize(p, p.lift and 1.25 or 1)
    if p.ring then p.ring:SetAlpha(0) end
    if p.glint then p.glint:SetAlpha(0) end
    if p.splash then p.splash:SetAlpha(0) end
    if p.glow then p.glow:SetShown(on and Lit(m)) end
end

-- A pin's moment has come: its motion
local function Arrive(it)
    local m = it.m
    if it.kind == "note" then
        local n = m.note
        if not n or Mp.small then return end
        Rest(it, true)
        n.busy = true
        n.words:SetAlpha(0)
        n.sub:SetAlpha(0)
        Mp.Tween(n, 0.5 * Mp.SLOW, function(u)
            Mp.NoteLine(n, min(1, u / 0.4))
            n.words:SetAlpha(max(0, min(1, (u - 0.4) / 0.35)))
            n.sub:SetAlpha(max(0, min(1, (u - 0.65) / 0.35)))
        end, function() n.busy = nil end, "map moment written")
        return
    end
    local p = m.pin
    if not p then return end
    if p.off or (Mp.BookView() and it.kind ~= "kill" and it.kind ~= "crack") then Rest(it, true) return end
    if (it.kind == "crack" and p.piece) or it.kind == "kill" then
        -- the boss piece topples (or is chipped): a short dip as it changes
        Mp.Tween(p.tex, 0.4 * Mp.SLOW, function(u)
            if u >= 0.5 and p.piece == "boss" then BossPiece(p, it.kind == "kill" and "boss_down" or "boss_survived") end
            p.tex:SetAlpha(0.35 + 0.65 * abs(1 - 2 * u))
        end, function() p.tex:SetAlpha(p.piece == "boss_down" and Mp.BEATEN_ALPHA or 1) end, it.kind == "kill" and "map boss falls" or "map medallion cracks")
        return
    end
    if it.kind == "crack" then
        -- the crack comes a breath after the fall
        p.crack:SetAlpha(0)
        p.crack:Show()
        Mp.Tween(p.crack, 0.45 * Mp.SLOW, function(u) p.crack:SetAlpha(max(0, (u - 0.5) * 2)) end, nil, "map medallion cracks")
        return
    end
    Rest(it, true)
    p.busy = true
    if it.kind == "seal" then
        -- pressed: drops in large, settles with a tiny squash, an ink ring spreads
        Mp.Tween(p, 0.22 * Mp.SLOW, function(u)
            local k = u < 0.7 and (1.35 - 0.35 * (u / 0.7)) or 1
            local squash = u < 0.7 and 1 or (1 - 0.10 * sin(pi * (u - 0.7) / 0.3))
            Mp.PinSize(p, k, squash)
            local s = (p.size or p.base)
            p.ring:SetSize(s * (1 + 1.3 * u), s * (1 + 1.3 * u))
            p.ring:SetAlpha(0.55 * (1 - u))
        end, function() p.busy = nil Mp.PinSize(p, p.lift and 1.25 or 1) end, "map seal pressed")
    elseif it.kind == "medal" then
        -- fades in while one gold glint passes over it
        Mp.Tween(p, 0.35 * Mp.SLOW, function(u)
            p:SetAlpha(EaseOut(u))
            local s = (p.size or p.base)
            p.glint:ClearAllPoints()
            p.glint:SetPoint("CENTER", p, "CENTER", (u - 0.5) * s, 0)
            p.glint:SetAlpha(0.8 * sin(pi * u))
        end, function() p.busy = nil p.glint:SetAlpha(0) end, "map medallion glints")
    elseif m.kind == "death" then
        -- an ink drop lands with a small splash that settles
        Mp.Tween(p, 0.25 * Mp.SLOW, function(u)
            local fall = u < 0.5 and (1 - u / 0.5) or 0
            p.tex:ClearAllPoints()
            p.tex:SetPoint("CENTER", p, "CENTER", 0, 12 * fall * fall)
            p:SetAlpha(min(1, u * 4))
            local s = (p.size or p.base)
            local k = u < 0.5 and 0 or (u - 0.5) / 0.5
            p.splash:SetSize(s * (0.8 + 0.9 * k), s * (0.8 + 0.9 * k))
            p.splash:SetAlpha(u < 0.5 and 0 or 0.7 * (1 - k * 0.6))
        end, function() p.busy = nil p.splash:SetAlpha(0.28) end, "map ink drop")
    else
        Mp.Tween(p, 0.2 * Mp.SLOW, function(u) p:SetAlpha(u) end, function() p.busy = nil end, "map mark")
    end
end

-- A place (or boss) is lifted while the mouse is on its line of the list
function Mp.Lift(m, on)
    local p = m and m.pin
    if not p or m.pin.data ~= m then return end
    p.lift = on or nil
    if p.busy or not p:IsShown() then return end
    local from, to = on and 1 or 1.25, on and 1.25 or 1
    Mp.Tween(p, 0.12, function(u) Mp.PinSize(p, from + (to - from) * EaseOut(u)) end, nil, nil)
end

-- =========================================================
-- The quill and the party walking with it
-- =========================================================
-- (the nib is at the picture's lower left: 8% from the left, 95% down)
local NIB_X, NIB_Y = 0.08 - 0.5, 0.5 - 0.95

function Mp.PlaceQuill()
    local q = Mp.quill
    -- (beside the book the party pawn alone says where we are)
    if not (Mp.qx and Mp.tab and Mp.qtab == Mp.tab) or Mp.BookView() then q:Hide() return end
    local s = Mp.unit * Mp.view.z
    local x, y = Mp.qx * Mp.BASE_W * s, Mp.qy * Mp.BASE_H * s
    local size = 44 * (Mp.pinScale or 1)
    local a = (Mp.qtilt or 0) + (Mp.qbob or 0)
    local nx, ny = NIB_X * size, NIB_Y * size
    local rx, ry = nx * cos(a) - ny * sin(a), nx * sin(a) + ny * cos(a)
    q:SetSize(size, size)
    q:ClearAllPoints()
    q:SetPoint("CENTER", Mp.pins, "TOPLEFT", x - rx, -(y + ry))
    if q.SetRotation then pcall(q.SetRotation, q, a) end
    q:Show()
end

-- =========================================================
-- A moment of the run
-- =========================================================
local function SetTab(tab, fade)
    if not tab or tab == Mp.tab then return false end
    Mp.EndTweens()
    Mp.DrawTab(tab)
    Mp.partyLook = false
    if Mp.OnTab then Mp.OnTab(tab) end
    if fade then
        Mp.Tween("tab", 0.4, function(u)
            Mp.canvas:SetAlpha(u)
            Mp.pins:SetAlpha(u)
        end, nil, "map changes floor")
    else
        Mp.canvas:SetAlpha(1)
        Mp.pins:SetAlpha(1)
    end
    return true
end
Mp.SetTab = SetTab

-- Draws the moment T. jump: at once (a scrub, a new tab); else what
-- happened since the last call plays its motion. follow: the tab follows
-- the quill.
function Mp.Show(T, jump, follow)
    local way = Mp.way
    if not way then return end
    -- (0.8.2: the book's map never runs ahead of the pages read)
    T = max(0, min(Mp.upTo or way.dur or 0, way.dur or 0, T or 0))
    local qtab, qx, qy = Mp.PosAt(way, T)
    if follow and qtab and qtab ~= Mp.tab then
        SetTab(qtab, not jump)
        jump = true
    end
    local tab = Mp.tab
    Mp.T = T
    if not tab then
        if Mp.OnMoment then Mp.OnMoment(T) end
        return
    end
    if tab.shownT == nil or T < tab.shownT then jump = true end
    Mp.DrawTo(T, jump)
    local list = Timeline(tab)
    if jump then
        Mp.EndTweens()
        for _, it in ipairs(list) do Rest(it, it.t <= T) end
        tab.at = 1
        while list[tab.at] and list[tab.at].t <= T do tab.at = tab.at + 1 end
    else
        while list[tab.at] and list[tab.at].t <= T do
            Arrive(list[tab.at])
            tab.at = tab.at + 1
        end
    end
    tab.shownT = T
    -- the quill
    local was = Mp.qx
    if qtab == tab and was and Mp.qtab == tab and not jump then
        local dx = qx - was
        if abs(dx) > 0.00005 then
            local want = dx > 0 and -0.22 or 0.22
            Mp.qtilt = (Mp.qtilt or 0) + (want - (Mp.qtilt or 0)) * 0.12
        end
    end
    Mp.qtab, Mp.qx, Mp.qy = qtab, qx, qy
    Mp.PlaceQuill()
    Mp.ShowParty(T)
    if jump or tab.crowdAt ~= tab.at then
        tab.crowdAt = tab.at
        Mp.Crowd()
    end
    if Mp.playing and qtab == tab and qx then Mp.Follow(qx, qy) end
    if Mp.OnMoment then Mp.OnMoment(T) end
end

-- The slider: straight to that moment, the rest of the way in pencil
function Mp.Seek(T, keep)
    Mp.pencil = true
    if not keep then Mp.live = not (Mp.snaps and #Mp.snaps > 0) end
    Mp.S = Mp.StoryOf(T or 0)
    if Mp.tab then Mp.tab.shownT = nil Mp.tab.drawnT = nil end
    Mp.Show(T, true, true)
end

-- where the replay ends: the run's end, or the pages read
function Mp.EndS()
    local way = Mp.way
    if Mp.upTo then return min(way.len, Mp.StoryOf(Mp.upTo)) end
    return way.len
end

function Mp.Play()
    local way = Mp.way
    if not (way and way.len) then return end
    if (Mp.S or 0) >= Mp.EndS() - 0.001 then
        Mp.S = 0
        if Mp.tab then Mp.tab.shownT = nil Mp.tab.drawnT = nil end
    end
    Mp.playing, Mp.live = true, not (Mp.snaps and #Mp.snaps > 0)
    Mp.slowest, Mp.frames = 0, 0
    if Mp.OnPlay then Mp.OnPlay(true) end
    Mp.Show(Mp.RunOf(Mp.S or 0), true, true)
    Mp.Wake()
end

function Mp.Pause()
    if not Mp.playing then return end
    Mp.playing = false
    if Mp.OnPlay then Mp.OnPlay(false) end
end

-- One frame of the replay. Returns true while it plays.
function Mp.StepPlay(dt)
    if not Mp.playing then return false end
    local way = Mp.way
    Mp.frames = (Mp.frames or 0) + 1
    -- (the first frames after a window opens are the client's, not ours)
    if Mp.frames > 3 then Mp.slowest = max(Mp.slowest or 0, dt) end
    local stop = Mp.EndS()
    Mp.S = min(stop, (Mp.S or 0) + dt * (Mp.speed or 1))
    Mp.qbob = UI.motion.On() and sin(GetTime() * 7) * 0.035 or 0
    Mp.Show(Mp.RunOf(Mp.S), false, true)
    if Mp.S >= stop then
        Mp.Pause()
        Mp.qbob = 0
        -- from now on the way stays whole: a scrub back leaves it in pencil
        Mp.pencil = true
        if not Mp.told then
            Mp.told = true
            ns.Debug("ui", string.format("way map replay: %d pieces on the last tab, slowest frame %.0f ms over %d frames",
                Mp.tab and Mp.tab.drawn or 0, (Mp.slowest or 0) * 1000, Mp.frames or 0))
            ns.SelfCheckSeen("map replay", string.format("%d pieces, slowest frame %.0f ms", Mp.tab and Mp.tab.drawn or 0, (Mp.slowest or 0) * 1000))
        end
        return false
    end
    return true
end

-- =========================================================
-- The window opens: the paper fades in, the drawing soaks in from the
-- left, the ribbon unrolls from its middle, the corners glint once
-- =========================================================
function Mp.Unroll(u)
    local rb = Mp.ribbon
    u = max(0.08, min(1, u))
    -- (1.1.0: the curls roll outward from the middle; unrolled, the pieces
    -- lie over the ribbon's whole width, and Mp.FitRibbon lays them again
    -- whenever the ribbon changes size)
    Mp.RibbonLay((rb:GetWidth() or 300) * u)
    rb.text:SetAlpha(max(0, min(1, (u - 0.7) / 0.3)))
end

function Mp.OpenMotion(frame, done)
    local glints = Mp.over.glints
    return Mp.Tween("open", 0.6 * Mp.SLOW, function(u)
        frame:SetAlpha(min(1, u / 0.3))
        Mp.Soak(u >= 1 and 1 or EaseOut(u) * 0.999)
        Mp.Unroll(EaseOut(min(1, u / 0.7)))
        local g = u > 0.55 and sin(pi * (u - 0.55) / 0.45) * 0.7 or 0
        for _, t in ipairs(glints) do t:SetAlpha(g) end
    end, function()
        for _, t in ipairs(glints) do t:SetAlpha(0) end
        if done then done() end
    end, "map opens")
end

-- How long a page turn's walk takes for the words on the new pages
function Mp.WalkSecs(words)
    local u = min(1, max(0, (tonumber(words) or 0) / Mp.WALK_WORDS))
    return Mp.WALK_MIN + (Mp.WALK_MAX - Mp.WALK_MIN) * u
end

-- (slow out of the start, slow into the end)
local function Ease(u) return u * u * (3 - 2 * u) end

-- The moment on the nearest sheet that is drawn: a sheet with no drawing (a
-- continent the road only crosses) is never shown, the map stays on the last
-- drawn one before it, else the next. 1.0.2: the short tale's walk uses it
-- on every step, so the header and the pin never land on an empty sheet.
function Mp.DrawnT(way, T)
    local s = way and way.samples
    if type(s) ~= "table" or #s == 0 then return T end
    local function Drawn(x) return x and x.tab and x.tab.kind ~= "plain" end
    local here
    for i = 1, #s do
        if s[i].t <= T then here = i else break end
    end
    if Drawn(s[here or 1]) then return T end
    for i = (here or 1), 1, -1 do
        if Drawn(s[i]) then return s[i].t end
    end
    for i = (here or 1) + 1, #s do
        if Drawn(s[i]) then return s[i].t end
    end
    return T
end

-- The book's pages turned (the small map): the party walks the road to
-- where those pages reach (in `secs`, Mp.WalkSecs for a page), at an even
-- pace along the line and through the floors it passes, their seals
-- light, the view eases to them. hop (a click on a place in the list):
-- a place on another floor or zone is shown at once, not walked to.
-- travel (1.0.1, the short tale): the walk starts where the party stands
-- now, backward too, and never jumps: it goes through the floors between.
function Mp.GlideTo(T, named, secs, hop, travel)
    local way = Mp.way
    if not way then return end
    Mp.Pause()
    Mp.lit, Mp.pencil = named, true
    local from = min(Mp.T or 0, T)
    if travel then from = Mp.T or T end
    if hop and not travel and Mp.PosAt(way, T) ~= Mp.tab then from = T end
    local tab = Mp.PosAt(way, from)
    if tab and tab ~= Mp.tab then SetTab(tab, hop) end
    tab = Mp.tab
    if tab and Mp.PosAt(way, T) == tab then
        tab.shownT, tab.drawnT = nil, nil
        local x0, y0, x1, y1
        for m in pairs(named or {}) do
            if m.pin and m.pin.data == m then
                x0, y0 = min(x0 or m.x, m.x), min(y0 or m.y, m.y)
                x1, y1 = max(x1 or m.x, m.x), max(y1 or m.y, m.y)
            end
        end
        if x0 and (tab.kind == "zone" or tab.kind == "plain") then Mp.ShowBox(x0 - 0.08, y0 - 0.08, x1 + 0.08, y1 + 0.08, 2.5) end
    end
    if tab then tab.shownT, tab.drawnT = nil, nil end
    local s0, s1 = Mp.StoryOf(from), Mp.StoryOf(T)
    Mp.S = s1
    Mp.Show(from, true)
    Mp.walk = { from = from, to = T, secs = tonumber(secs) or Mp.WALK_MIN }
    -- (1.1.0a) the walk is a watched animation only where it can be seen:
    -- the map is shown, the party has a floor to walk on and the walk is
    -- longer than a blink. Otherwise it lands at once and is not counted
    -- (a hidden window never ticks, so it used to "finish" late or at once).
    local fr = Mp.Frame and Mp.Frame()
    local seen = fr and fr:IsShown() and tab and Mp.walk.secs >= 0.1
    if not seen then Mp.walk.secs = 0 end
    Mp.Tween("glide", Mp.walk.secs, function(u)
        -- (even along the road: the story clock, not the run's seconds)
        local at = u >= 1 and T or Mp.RunOf(s0 + (s1 - s0) * Ease(u))
        local shown = max(min(from, T), min(max(from, T), at))
        if travel then shown = Mp.DrawnT(way, shown) end
        Mp.Show(shown, u >= 1 and T == from, true)
        if Mp.qx and Mp.qtab == Mp.tab then Mp.Follow(Mp.qx, Mp.qy) end
    end, nil, seen and "map follows the pages" or nil)
end

-- How long the short tale's map takes to walk from where it stands to T:
-- a pace for the share of the whole road between them, never a blink
Mp.TRAVEL = { min = 1.6, whole = 16, most = 9 }
function Mp.TravelSecs(T)
    local k = Mp.way and Mp.way.knots
    local total = k and k[#k] and k[#k].s or 0
    if total <= 0 then return Mp.TRAVEL.min end
    local d = math.abs(Mp.StoryOf(T) - Mp.StoryOf(Mp.T or T)) / total
    return max(Mp.TRAVEL.min, min(Mp.TRAVEL.most, d * Mp.TRAVEL.whole))
end
