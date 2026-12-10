local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WELCOME'S MOTIONS (1.1.0). Small helpers for the welcome tour
-- (UI_WelcomeLetter.lua, UI_Welcome.lua, UI_Setup.lua): drifting and
-- bursting embers, a pulsing ring, fades, a glide, a sweep of light and
-- the stamp's press. Everything is an AnimationGroup of the game's own
-- (no OnUpdate), each is guarded, and each follows Room motion
-- (UI.roomMotion.On): with it off nothing drifts, pulses or sweeps and
-- every change is made at once. A motion that the client never finishes
-- still ends: a timer calls its `done` a moment after it should have.
--   A.Moving()                          Room motion is on
--   A.After(secs, fn)                   fn later (at once without a timer)
--   A.Fade(frame, to, secs, done)       alpha to 1 (shown) or 0 (hidden)
--   A.Loop(owner, name, build)          a looping group, for the self-check
--   A.Play(ag, on)                      starts or stops a loop
--   A.Pulse(frame, name, def)           scale and alpha breathing (the ring)
--   A.Breath(frame, name, low, high, secs)   alpha breathing (a glow)
--   A.Shot(frame, key, name, build)     a one-shot group, built once
--   A.Run(ag, secs, done)               plays a one-shot; done() once
--   A.Glide(frame, def, done)           moves, shrinks and fades a frame
--   A.Sweep(frame, dx, secs, peak)      a band of light crosses once
--   A.Rise(frame, dy, secs, done)       rises into place while it fades in
--   A.Press(frame, done)                the stamp's press (1.15 -> 0.95 -> 1)
--   A.NewEmbers(parent, n, level)       a pool of embers:
--     pool:Drift(anchor, point, spots)  they rise in a slow loop
--     pool:Burst(anchor, n, x, y)       n fly out from a point, once
--     pool:Lift(anchor, n, w)           n rise once along a line
--     pool:Stop()
-- =========================================================
local A = {}
UI.onbAnim = A

A.EMBER = "Interface\\AddOns\\Retold\\Media\\Paper\\retold-ember-particle.png"
A.PULSE = { low = 0.95, high = 1.08, dim = 0.5, bright = 0.9, secs = 2.2 }
A.BURST = { secs = 0.55, near = 40, far = 80, from = 1.2, to = 0.3 }
A.PRESS = { from = 1.15, low = 0.95, secs = 0.2 }

function A.Moving()
    local M = UI.roomMotion
    return (M and M.On and M.On()) and true or false
end

function A.After(secs, fn)
    if secs and secs > 0 and C_Timer and C_Timer.After then C_Timer.After(secs, fn) else fn() end
end

-- One animation of a group; nil when the client refuses any part of it
local function Add(ag, kind, set)
    local ok, a = pcall(ag.CreateAnimation, ag, kind)
    if not ok or not a then return nil end
    return pcall(set, a) and a or nil
end
A.Add = Add

local function Scale(a, fromX, toX)
    if a.SetScaleFrom then
        a:SetScaleFrom(fromX, fromX)
        a:SetScaleTo(toX, toX)
    else
        a:SetScale(toX / fromX, toX / fromX)
    end
end

-- (bounce: there and back again, for a breath; else it starts over)
function A.Loop(owner, name, build, bounce)
    if not (owner and owner.CreateAnimationGroup) then return nil end
    local ag
    local ok = pcall(function()
        ag = owner:CreateAnimationGroup()
        build(ag)
        ag:SetLooping(bounce and "BOUNCE" or "REPEAT")
    end)
    if not ok or not ag then return nil end
    ns.WatchLoop(ag, name)
    return ag
end

function A.Play(ag, on)
    if not ag then return end
    if on and A.Moving() then
        if not ag:IsPlaying() then ag:Play() end
    else
        ag:Stop()
    end
end

-- A one-shot group kept on the frame under `key` (false: the client can't)
function A.Shot(frame, key, name, build)
    if not frame then return nil end
    if frame[key] == nil then
        local ag = false
        if frame.CreateAnimationGroup then
            local ok, g = pcall(frame.CreateAnimationGroup, frame)
            local built, res
            if ok and g then built, res = pcall(build, g) end
            -- (a build that could not make a part says so with false)
            if built and res ~= false then
                ag = g
                ns.WatchAnim(ag, name)
            end
        end
        frame[key] = ag
    end
    return frame[key] or nil
end

-- Plays a one-shot; done() runs once, at its end or a moment after it
-- should have ended
function A.Run(ag, secs, done)
    local fired = false
    local function Once()
        if fired then return end
        fired = true
        if done then done() end
    end
    if not ag then Once() return false end
    ag:Stop()
    pcall(ag.SetScript, ag, "OnFinished", Once)
    ag:Play()
    A.After((secs or 0) + 0.15, Once)
    return true
end

-- A frame fades to shown (1) or to hidden (0). With Room motion off, or
-- no seconds, it is simply shown or hidden.
function A.Fade(frame, to, secs, done)
    if not frame then return end
    local show = (to or 0) > 0
    frame.onbFadeTo = to
    local function End()
        if frame.onbFadeTo ~= to then return end
        frame:SetAlpha(1)
        frame:SetShown(show)
        if done then done() end
    end
    local ag = (A.Moving() and secs and secs > 0) and A.Shot(frame, "onbFade", "welcome fade", function(g)
        frame.onbFadeA = Add(g, "Alpha", function(a) a:SetFromAlpha(0) a:SetToAlpha(1) end)
        if not frame.onbFadeA then return false end
        if g.SetToFinalAlpha then g:SetToFinalAlpha(true) end
    end) or nil
    if not ag then End() return false end
    if show and frame:IsShown() and (frame:GetAlpha() or 1) >= 0.99 and not ag:IsPlaying() then End() return false end
    if not show and not frame:IsShown() then End() return false end
    ag:Stop()
    local a = frame.onbFadeA
    pcall(function()
        a:SetFromAlpha(show and 0 or 1)
        a:SetToAlpha(show and 1 or 0)
        a:SetDuration(secs)
    end)
    frame:SetAlpha(show and 0 or 1)
    frame:Show()
    return A.Run(ag, secs, End)
end

function A.Pulse(frame, name, def)
    def = def or A.PULSE
    return A.Loop(frame, name, function(ag)
        local half = def.secs / 2
        local up = ag:CreateAnimation("Scale")
        Scale(up, def.low, def.high)
        up:SetDuration(half) up:SetSmoothing("IN_OUT")
        local a1 = ag:CreateAnimation("Alpha")
        a1:SetFromAlpha(def.dim) a1:SetToAlpha(def.bright)
        a1:SetDuration(half) a1:SetSmoothing("IN_OUT")
    end, true)
end

function A.Breath(frame, name, low, high, secs)
    return A.Loop(frame, name, function(ag)
        local up = ag:CreateAnimation("Alpha")
        up:SetFromAlpha(low) up:SetToAlpha(high)
        up:SetDuration(secs / 2) up:SetSmoothing("IN_OUT")
    end, true)
end

-- The frame moves by (dx, dy), shrinks to `scale` and fades to `alpha`
-- over `secs`; done() at the end (at once with Room motion off). The
-- frame is left as it was: the caller hides or places it in done().
function A.Glide(frame, def, done)
    local ag = A.Moving() and A.Shot(frame, "onbGlide", "welcome glide", function(g)
        frame.onbGlideT = Add(g, "Translation", function(a) a:SetSmoothing("IN_OUT") end)
        frame.onbGlideS = Add(g, "Scale", function(a) Scale(a, 1, 1) a:SetSmoothing("IN_OUT") end)
        frame.onbGlideA = Add(g, "Alpha", function(a) a:SetFromAlpha(1) a:SetToAlpha(1) end)
        if not frame.onbGlideT then return false end
    end) or nil
    if not ag then if done then done() end return false end
    ag:Stop()
    pcall(function()
        frame.onbGlideT:SetOffset(def.dx or 0, def.dy or 0)
        frame.onbGlideT:SetDuration(def.secs)
        if frame.onbGlideS then
            Scale(frame.onbGlideS, 1, def.scale or 1)
            frame.onbGlideS:SetDuration(def.secs)
        end
        if frame.onbGlideA then
            frame.onbGlideA:SetFromAlpha(1)
            frame.onbGlideA:SetToAlpha(def.alpha or 1)
            frame.onbGlideA:SetDuration(def.secs)
        end
    end)
    return A.Run(ag, def.secs, done)
end

-- A band of light (the frame, hidden at rest) crosses by dx once: it
-- brightens over the first third of the way and fades over the rest
function A.Sweep(frame, dx, secs, peak)
    if not frame then return false end
    local ag = A.Moving() and A.Shot(frame, "onbSweep", "welcome sweep of light", function(g)
        frame.onbSweepT1 = Add(g, "Translation", function(a) a:SetOrder(1) end)
        frame.onbSweepIn = Add(g, "Alpha", function(a) a:SetFromAlpha(0) a:SetToAlpha(1) a:SetOrder(1) end)
        frame.onbSweepT2 = Add(g, "Translation", function(a) a:SetOrder(2) end)
        frame.onbSweepOut = Add(g, "Alpha", function(a) a:SetFromAlpha(1) a:SetToAlpha(0) a:SetOrder(2) end)
        if not (frame.onbSweepT1 and frame.onbSweepT2 and frame.onbSweepIn and frame.onbSweepOut) then return false end
    end) or nil
    if not ag then frame:Hide() return false end
    ag:Stop()
    pcall(function()
        frame.onbSweepT1:SetOffset(dx * 0.35, 0) frame.onbSweepT1:SetDuration(secs * 0.35)
        frame.onbSweepIn:SetToAlpha(peak or 1) frame.onbSweepIn:SetDuration(secs * 0.35)
        frame.onbSweepT2:SetOffset(dx * 0.65, 0) frame.onbSweepT2:SetDuration(secs * 0.65)
        frame.onbSweepOut:SetFromAlpha(peak or 1) frame.onbSweepOut:SetDuration(secs * 0.65)
    end)
    frame:SetAlpha(0)
    frame:Show()
    return A.Run(ag, secs, function() frame:Hide() end)
end

-- The frame is shown where it belongs, coming up `dy` while it fades in
function A.Rise(frame, dy, secs, done)
    if not frame then return false end
    frame:SetAlpha(1)
    frame:Show()
    local ag = A.Moving() and A.Shot(frame, "onbRise", "welcome memory rises", function(g)
        frame.onbRiseT = Add(g, "Translation", function(a) a:SetSmoothing("OUT") end)
        frame.onbRiseA = Add(g, "Alpha", function(a) a:SetFromAlpha(0) a:SetToAlpha(1) end)
        if not (frame.onbRiseT and frame.onbRiseA) then return false end
        if g.SetToFinalAlpha then g:SetToFinalAlpha(true) end
    end) or nil
    if not ag then if done then done() end return false end
    ag:Stop()
    -- (it starts dy lower: the frame is put there and brought home)
    local p, rel, rp, x, y = frame:GetPoint(1)
    if not p then if done then done() end return false end
    frame.onbHome = { p, rel, rp, x or 0, y or 0 }
    frame:ClearAllPoints()
    frame:SetPoint(p, rel, rp, x or 0, (y or 0) - dy)
    pcall(function()
        frame.onbRiseT:SetOffset(0, dy)
        frame.onbRiseT:SetDuration(secs)
        frame.onbRiseA:SetDuration(secs)
    end)
    frame:SetAlpha(0)
    return A.Run(ag, secs, function()
        local h = frame.onbHome
        if h then
            frame:ClearAllPoints()
            frame:SetPoint(h[1], h[2], h[3], h[4], h[5])
            frame.onbHome = nil
        end
        frame:SetAlpha(1)
        if done then done() end
    end)
end

-- The ink stamp is pressed: it comes down from a little large to a
-- little small, and springs back to its size as the press ends
function A.Press(frame, done)
    local P = A.PRESS
    local ag = A.Moving() and A.Shot(frame, "onbPress", "welcome stamp pressed", function(g)
        if not Add(g, "Scale", function(a) Scale(a, P.from, P.low) a:SetDuration(P.secs) a:SetSmoothing("IN") end) then return false end
    end) or nil
    if not ag then if done then done() end return false end
    return A.Run(ag, P.secs, done)
end

-- =========================================================
-- Embers. A pool of small lights on `parent`; each is a frame of its own
-- so it can move by itself.
-- =========================================================
local Pool = {}
Pool.__index = Pool

function A.NewEmbers(parent, n, level)
    local pool = setmetatable({ motes = {}, parent = parent }, Pool)
    for i = 1, n or 12 do
        local m = CreateFrame("Frame", nil, parent)
        m:SetSize(16, 16)
        if level then m:SetFrameLevel(level) end
        m:EnableMouse(false)
        m.tex = m:CreateTexture(nil, "OVERLAY")
        m.tex:SetAllPoints(m)
        m.tex:SetTexture(A.EMBER)
        m.tex:SetBlendMode("ADD")
        m:SetAlpha(0)
        m:Hide()
        pool.motes[i] = m
    end
    return pool
end

local function DriftGroup(m)
    if m.drift == nil then
        m.drift = A.Loop(m, "welcome embers drift", function(ag)
            m.d1 = ag:CreateAnimation("Translation") m.d1:SetOrder(1)
            m.a1 = ag:CreateAnimation("Alpha") m.a1:SetFromAlpha(0) m.a1:SetOrder(1)
            m.d2 = ag:CreateAnimation("Translation") m.d2:SetOrder(2) m.d2:SetSmoothing("OUT")
            m.a2 = ag:CreateAnimation("Alpha") m.a2:SetToAlpha(0) m.a2:SetOrder(2)
        end) or false
    end
    return m.drift or nil
end

-- spots: { { x, y, size, rise, secs, sway, peak, delay }, ... } from
-- `point` of `anchor`. Fewer motes than spots: the first ones.
function Pool:Drift(anchor, point, spots)
    self:Stop()
    if not A.Moving() then return false end
    for i, s in ipairs(spots) do
        local m = self.motes[i]
        if not m then break end
        local ag = DriftGroup(m)
        if ag then
            m:ClearAllPoints()
            m:SetSize(s.size, s.size)
            m:SetPoint("CENTER", anchor, point, s.x, s.y)
            local half = s.secs / 2
            pcall(function()
                m.d1:SetOffset(s.sway, s.rise / 2) m.d1:SetDuration(half) m.d1:SetStartDelay(s.delay)
                m.a1:SetToAlpha(s.peak) m.a1:SetDuration(half * 0.6) m.a1:SetStartDelay(s.delay)
                m.d2:SetOffset(-s.sway * 1.5, s.rise / 2) m.d2:SetDuration(half)
                m.a2:SetFromAlpha(s.peak) m.a2:SetDuration(half)
            end)
            m:SetAlpha(0)
            m:Show()
            ag:Play()
        end
    end
    self.drifting = true
    return true
end

-- Spots along a line `w` wide: a steady scatter (the same every time)
function A.Spots(n, w, def)
    local out = {}
    for i = 1, n do
        local r1 = ((i * 37) % 17) / 16
        local r2 = ((i * 53) % 13) / 12
        local r3 = ((i * 29) % 11) / 10
        out[i] = {
            x = (r1 - 0.5) * w, y = def.y or 0,
            size = def.size[1] + (def.size[2] - def.size[1]) * r2,
            rise = def.rise[1] + (def.rise[2] - def.rise[1]) * r3,
            secs = def.secs[1] + (def.secs[2] - def.secs[1]) * r2,
            sway = (r3 - 0.5) * 2 * (def.sway or 8),
            peak = def.peak or 0.85,
            delay = (def.gap or 0.5) * (i - 1) * (0.7 + 0.6 * r1),
        }
    end
    return out
end

local function BurstGroup(m)
    return A.Shot(m, "burst", "welcome embers burst", function(g)
        m.bT = Add(g, "Translation", function(a) a:SetSmoothing("OUT") end)
        m.bS = Add(g, "Scale", function(a) Scale(a, A.BURST.from, A.BURST.to) end)
        m.bA = Add(g, "Alpha", function(a) a:SetFromAlpha(1) a:SetToAlpha(0) end)
        if not (m.bT and m.bA) then return false end
    end)
end

local function Fly(m, anchor, x, y, dx, dy, secs, size)
    local ag = BurstGroup(m)
    if not ag then return end
    if m.drift then m.drift:Stop() end
    m:ClearAllPoints()
    m:SetSize(size, size)
    m:SetPoint("CENTER", anchor, "CENTER", x, y)
    pcall(function()
        m.bT:SetOffset(dx, dy) m.bT:SetDuration(secs)
        if m.bS then m.bS:SetDuration(secs) end
        m.bA:SetDuration(secs)
    end)
    m:SetAlpha(0)
    m:Show()
    A.Run(ag, secs, function() m:SetAlpha(0) m:Hide() end)
end

-- n embers fly out from (x, y) of the anchor's middle, all round, once
function Pool:Burst(anchor, n, x, y)
    if not A.Moving() then return false end
    self:Stop()
    local B = A.BURST
    n = math.min(n or 10, #self.motes)
    for i = 1, n do
        local ang = (i / n) * 2 * math.pi + ((i * 37) % 7) * 0.06
        local d = B.near + (B.far - B.near) * (((i * 53) % 9) / 8)
        Fly(self.motes[i], anchor, x or 0, y or 0, math.cos(ang) * d, math.sin(ang) * d, B.secs, 14 + (i % 3) * 4)
    end
    return true
end

-- n embers rise once from a line `w` wide through the anchor's middle
function Pool:Lift(anchor, n, w)
    if not A.Moving() then return false end
    self:Stop()
    n = math.min(n or 8, #self.motes)
    for i = 1, n do
        local r1 = ((i * 37) % 17) / 16
        local r2 = ((i * 53) % 13) / 12
        Fly(self.motes[i], anchor, (r1 - 0.5) * w, 0, (r2 - 0.5) * 24, 40 + 50 * r2, 0.9 + 0.5 * r1, 12 + (i % 3) * 4)
    end
    return true
end

-- One small light at (x, y) from the anchor's top left, rising a little
-- (the quill's tip while a name is written)
function Pool:Mote(anchor, x, y)
    if not A.Moving() then return false end
    self.next = ((self.next or 0) % #self.motes) + 1
    local m = self.motes[self.next]
    local ag = BurstGroup(m)
    if not ag or ag:IsPlaying() then return false end
    m:ClearAllPoints()
    m:SetSize(10, 10)
    m:SetPoint("CENTER", anchor, "TOPLEFT", x, y)
    pcall(function()
        m.bT:SetOffset(((self.next * 37) % 9) - 4, 14 + (self.next * 53) % 14) m.bT:SetDuration(0.7)
        if m.bS then m.bS:SetDuration(0.7) end
        m.bA:SetDuration(0.7)
    end)
    m:SetAlpha(0)
    m:Show()
    A.Run(ag, 0.7, function() m:SetAlpha(0) m:Hide() end)
    return true
end

function Pool:Stop()
    for _, m in ipairs(self.motes) do
        if m.drift then m.drift:Stop() end
        if m.burst then m.burst:Stop() end
        m:SetAlpha(0)
        m:Hide()
    end
    self.drifting = nil
end
