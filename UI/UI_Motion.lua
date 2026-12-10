local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- 0.8.1 part 6: the small motions of paper. A leaf slides up from the
-- desk and settles, and slides back down when it closes; a menu drops
-- open; the rows of a list fade in one after another; the lines of a page
-- write themselves in; the first letter's wax seal cracks before the
-- letter unfolds; a new story's spine shimmers once; a book pulled from
-- the shelf leaves a puff of dust. All of it follows Options > Effects >
-- Animations (bookMotion), and every group is given to ns.WatchAnim so
-- the self-check says whether it really played.
--
-- Where a motion starts hidden (a row, a line), it is shown again by a
-- timer after the motion's own time, so a client that never plays it
-- still shows everything.
-- =========================================================
local Mo = {}
UI.motion = Mo

Mo.ENTER = {
    leaf = { dy = -22, secs = 0.45, over = 3, name = "leaf slides in" },
    menu = { dy = 8, secs = 0.22, name = "menu drops" },
}
Mo.LEAVE = {
    leaf = { dy = -18, secs = 0.30, name = "leaf slides out" },
}
Mo.FILL = { gap = 0.03, secs = 0.16, most = 14 }
Mo.WRITE = { gap = 0.12, secs = 0.30, most = 1.2 }
Mo.SEAL = { frame = 0.11, fade = 0.15, unfold = 0.25 }
Mo.SHIMMER = { secs = 0.8, band = 0.35 }
Mo.DUST = { motes = 7, secs = 0.7, rise = 26, spread = 22 }

local MEDIA = "Interface\\AddOns\\Retold\\Media\\"
Mo.SEAL_FRAMES = MEDIA .. "Paper\\sealcrack.png"
Mo.MOTE = MEDIA .. "Scene\\glow.png"

function Mo.On()
    return ns.Get("bookMotion") and true or false
end

local function Group(owner, name)
    if not (owner and owner.CreateAnimationGroup) then return nil end
    local ok, ag = pcall(owner.CreateAnimationGroup, owner)
    if not ok or not ag then return nil end
    if name then ns.WatchAnim(ag, name) end
    return ag
end

-- One animation of a group; `set` gives it its values. nil when the
-- client refuses any part of it.
local function Add(ag, kind, target, set)
    local ok, a = pcall(ag.CreateAnimation, ag, kind)
    if not ok or not a then return nil end
    local fine = pcall(function()
        if target then a:SetTarget(target) end
        set(a)
    end)
    return fine and a or nil
end

local function After(secs, fn)
    if C_Timer and C_Timer.After then C_Timer.After(secs, fn) else fn() end
end

local function Finished(ag, fn)
    pcall(ag.HookScript, ag, "OnFinished", function(self)
        local done = self.rpcDone
        self.rpcDone = nil
        if done then done() end
        if fn then fn(self) end
    end)
end

-- =========================================================
-- A frame that just showed plays in: it starts `dy` away and moves home
-- while it fades in (a leaf overshoots a little and settles).
-- =========================================================
function Mo.Enter(f, kind)
    local k = Mo.ENTER[kind]
    if not (f and k) then return false end
    if not Mo.On() then
        -- (a frame that last closed with a fade is whole again)
        Mo.CancelLeave(f)
        f:SetAlpha(1)
        return false
    end
    f.rpcIn = f.rpcIn or {}
    local ag = f.rpcIn[kind]
    if ag == nil then
        ag = Group(f, k.name) or false
        if ag then
            local o = (k.over or 0) * (k.dy < 0 and 1 or -1)
            Add(ag, "Translation", nil, function(a) a:SetOffset(0, k.dy) a:SetDuration(0.001) a:SetOrder(1) end)
            Add(ag, "Translation", nil, function(a)
                a:SetOffset(0, -k.dy + o) a:SetDuration(k.secs) a:SetOrder(2) a:SetSmoothing("OUT")
            end)
            if o ~= 0 then
                Add(ag, "Translation", nil, function(a) a:SetOffset(0, -o) a:SetDuration(0.08) a:SetOrder(3) a:SetSmoothing("IN_OUT") end)
            end
            Add(ag, "Alpha", nil, function(a) a:SetFromAlpha(0) a:SetToAlpha(1) a:SetDuration(k.secs * 0.8) a:SetOrder(2) end)
            if ag.SetToFinalAlpha then pcall(ag.SetToFinalAlpha, ag, true) end
            Finished(ag)
        end
        f.rpcIn[kind] = ag
    end
    if not ag then f:SetAlpha(1) return false end
    Mo.CancelLeave(f)
    f:SetAlpha(0)
    ag.rpcDone = function() f:SetAlpha(1) end
    ag:Stop()
    ag:Play()
    After(k.secs + 0.6, function() if not ag:IsPlaying() then f:SetAlpha(1) end end)
    return true
end

-- A frame that closes plays out first; `done` (which hides it) runs at
-- the end, or at once when motion is off.
function Mo.Leave(f, kind, done)
    local k = Mo.LEAVE[kind]
    if not (f and k and f:IsShown()) or not Mo.On() then
        if done then done() end
        return false
    end
    if f.rpcOut == nil then
        local ag = Group(f, k.name) or false
        if ag then
            Add(ag, "Translation", nil, function(a) a:SetOffset(0, k.dy) a:SetDuration(k.secs) a:SetSmoothing("IN") end)
            Add(ag, "Alpha", nil, function(a) a:SetFromAlpha(1) a:SetToAlpha(0) a:SetDuration(k.secs) end)
            if ag.SetToFinalAlpha then pcall(ag.SetToFinalAlpha, ag, true) end
            Finished(ag)
        end
        f.rpcOut = ag
    end
    local ag = f.rpcOut
    if not ag then
        if done then done() end
        return false
    end
    for _, g in pairs(f.rpcIn or {}) do if g then g:Stop() end end
    local mine
    mine = function()
        if done then done() end
        f:SetAlpha(1)
        -- (once more a moment later, in case the game sets the fade's
        -- last alpha after it says the fade is over)
        After(0.05, function()
            if ag.rpcDone or ag:IsPlaying() then return end
            for _, g in pairs(f.rpcIn or {}) do if g and g:IsPlaying() then return end end
            f:SetAlpha(1)
        end)
    end
    ag.rpcDone = mine
    ag:Play()
    -- a client that never says the motion is over still closes the frame
    After(k.secs + 0.4, function()
        if ag.rpcDone ~= mine then return end
        ag.rpcDone = nil
        pcall(ag.Stop, ag)
        mine()
    end)
    return true
end

-- A frame shown again while it was playing out stays: its close is
-- dropped and it is whole again.
function Mo.CancelLeave(f)
    local ag = f and f.rpcOut
    if ag and ag.rpcDone then
        ag.rpcDone = nil
        ag:Stop()
        f:SetAlpha(1)
    end
end

function Mo.Leaving(f)
    return (f and f.rpcOut and f.rpcOut.rpcDone) and true or false
end

-- =========================================================
-- Regions (rows, lines) that fade in one after another: each waits its
-- turn hidden, then fades in and stays.
-- =========================================================
local function FadeIn(r, delay, secs, name)
    if r.rpcFade == nil then
        local owner = r.CreateAnimationGroup and r or (r.GetParent and r:GetParent())
        local ag = Group(owner, name) or false
        if ag then
            r.rpcFadeA = Add(ag, "Alpha", r ~= owner and r or nil, function(a) a:SetFromAlpha(0) a:SetToAlpha(1) end)
            if ag.SetToFinalAlpha then pcall(ag.SetToFinalAlpha, ag, true) end
            Finished(ag, function() r:SetAlpha(1) end)
            if not r.rpcFadeA then ag = false end
        end
        r.rpcFade = ag
    end
    local ag = r.rpcFade
    if not ag then return false end
    ag:Stop()
    pcall(r.rpcFadeA.SetDuration, r.rpcFadeA, secs)
    pcall(r.rpcFadeA.SetStartDelay, r.rpcFadeA, delay)
    r:SetAlpha(0)
    ag:Play()
    return true
end

local function ShowAllLater(list, secs)
    After(secs + 0.5, function()
        for _, r in ipairs(list) do if r.GetAlpha and (r:GetAlpha() or 1) < 1 and not (r.rpcFade and r.rpcFade:IsPlaying()) then r:SetAlpha(1) end end
    end)
end

-- The shown rows of a list, top to bottom (only the first few wait their
-- turn; the rest come with the last of them)
function Mo.FillIn(rows, name)
    if not Mo.On() or type(rows) ~= "table" then return false end
    local F, i, played = Mo.FILL, 0, {}
    for n, r in ipairs(rows) do
        if r:IsShown() then
            i = i + 1
            local delay = math.min(i - 1, F.most) * F.gap
            if FadeIn(r, delay, F.secs, n == 1 and (name or "list fills") or nil) then table.insert(played, r) end
        end
    end
    ShowAllLater(played, F.most * F.gap + F.secs)
    return #played > 0
end

-- The lines of a page write themselves in, one after another
function Mo.WriteIn(lines, name)
    if not Mo.On() or type(lines) ~= "table" then return false end
    local W = Mo.WRITE
    local shown = {}
    for _, fs in ipairs(lines) do if fs and fs:IsShown() then table.insert(shown, fs) end end
    local gap = (#shown > 1) and math.min(W.gap, W.most / (#shown - 1)) or 0
    local played = {}
    for i, fs in ipairs(shown) do
        if FadeIn(fs, (i - 1) * gap, W.secs, i == 1 and (name or "words write themselves") or nil) then table.insert(played, fs) end
    end
    ShowAllLater(played, (#shown - 1) * gap + W.secs)
    return #played > 0
end

-- =========================================================
-- The wax seal cracks: four drawn frames over the seal, then `done`
-- (which opens the letter); the letter then unfolds from its top.
-- =========================================================
function Mo.SealCrack(seal, wax, done)
    if not (seal and Mo.On()) then if done then done() end return false end
    if seal.rpcCrack == nil then
        local ag = Group(seal, "letter seal cracks") or false
        seal.rpcCrackTex = {}
        if ag then
            local S = Mo.SEAL
            for i = 1, 4 do
                local t = seal:CreateTexture(nil, "OVERLAY", nil, 2)
                t:SetTexture(Mo.SEAL_FRAMES)
                t:SetTexCoord((i - 1) / 4, i / 4, 0, 1)
                t:SetAllPoints(seal)
                if wax and wax.GetVertexColor then pcall(function() t:SetVertexColor(wax:GetVertexColor()) end) end
                t:SetAlpha(0)
                seal.rpcCrackTex[i] = t
                Add(ag, "Alpha", t, function(a) a:SetFromAlpha(1) a:SetToAlpha(1) a:SetDuration(0.001) a:SetStartDelay((i - 1) * S.frame) end)
                if i < 4 then
                    Add(ag, "Alpha", t, function(a) a:SetFromAlpha(1) a:SetToAlpha(0) a:SetDuration(0.001) a:SetStartDelay(i * S.frame) end)
                else
                    Add(ag, "Alpha", t, function(a) a:SetFromAlpha(1) a:SetToAlpha(0) a:SetDuration(S.fade) a:SetStartDelay(i * S.frame) end)
                end
            end
            Finished(ag)
        end
        seal.rpcCrack = ag
    end
    local ag = seal.rpcCrack
    if not ag then if done then done() end return false end
    if wax then wax:SetAlpha(0) end
    local mine = function()
        for _, t in ipairs(seal.rpcCrackTex) do t:SetAlpha(0) end
        if wax then wax:SetAlpha(1) end
        if done then done() end
    end
    ag.rpcDone = mine
    ag:Play()
    -- a client that never says the motion is over still opens the letter
    After(4 * Mo.SEAL.frame + Mo.SEAL.fade + 0.5, function()
        if ag.rpcDone ~= mine then return end
        ag.rpcDone = nil
        pcall(ag.Stop, ag)
        mine()
    end)
    return true
end

function Mo.Unfold(f)
    if not (f and Mo.On()) then return false end
    if f.rpcUnfold == nil then
        local ag = Group(f, "letter unfolds") or false
        if ag then
            local a = Add(ag, "Scale", nil, function(a)
                a:SetDuration(Mo.SEAL.unfold)
                a:SetSmoothing("OUT")
                a:SetOrigin("TOP", 0, 0)
                if a.SetScaleFrom then a:SetScaleFrom(1, 0.6) a:SetScaleTo(1, 1) else a:SetScale(1, 1) end
            end)
            Add(ag, "Alpha", nil, function(x) x:SetFromAlpha(0.4) x:SetToAlpha(1) x:SetDuration(Mo.SEAL.unfold) end)
            if not a then ag = false end
        end
        f.rpcUnfold = ag
    end
    if not f.rpcUnfold then return false end
    f.rpcUnfold:Stop()
    f.rpcUnfold:Play()
    return true
end

-- =========================================================
-- A soft light passes up a spine once
-- =========================================================
function Mo.Shimmer(b)
    if not (b and Mo.On()) then return false end
    local H = b:GetHeight() or 0
    if H < 8 then return false end
    if b.rpcShimmer == nil then
        local band = b:CreateTexture(nil, "ARTWORK", nil, 3)
        band:SetTexture(Mo.MOTE)
        band:SetBlendMode("ADD")
        band:SetVertexColor(1, 0.86, 0.55)
        band:SetAlpha(0)
        b.rpcBand = band
        local ag = Group(b, "new story shimmer") or false
        if ag then
            b.rpcBandMove = Add(ag, "Translation", band, function(a) a:SetDuration(Mo.SHIMMER.secs) a:SetSmoothing("IN_OUT") end)
            Add(ag, "Alpha", band, function(a) a:SetFromAlpha(0) a:SetToAlpha(0.9) a:SetDuration(Mo.SHIMMER.secs * 0.4) end)
            Add(ag, "Alpha", band, function(a) a:SetFromAlpha(0.9) a:SetToAlpha(0) a:SetDuration(Mo.SHIMMER.secs * 0.6) a:SetStartDelay(Mo.SHIMMER.secs * 0.4) end)
            if not b.rpcBandMove then ag = false end
        end
        b.rpcShimmer = ag
    end
    local ag = b.rpcShimmer
    if not ag then return false end
    local bandH = H * Mo.SHIMMER.band
    b.rpcBand:ClearAllPoints()
    b.rpcBand:SetSize((b:GetWidth() or 10) * 1.6, bandH)
    b.rpcBand:SetPoint("BOTTOM", b, "BOTTOM", 0, 0)
    pcall(b.rpcBandMove.SetOffset, b.rpcBandMove, 0, H - bandH)
    ag:Stop()
    ag:Play()
    return true
end

-- =========================================================
-- A puff of dust where a book left the shelf: a few motes rise, spread
-- and fade (drawn over the whole window, so the book opening over the
-- room does not hide it)
-- =========================================================
function Mo.Dust(from)
    if not (from and Mo.On() and UI.frame and from.GetCenter) then return false end
    local x, y = from:GetCenter()
    local l, b = UI.frame:GetLeft(), UI.frame:GetBottom()
    local top = from.GetTop and from:GetTop()
    if not (x and y and l and b) then return false end
    if not Mo.dust then
        local f = CreateFrame("Frame", nil, UI.frame)
        f:SetSize(1, 1)
        f:SetFrameStrata("DIALOG")
        f.motes = {}
        local D = Mo.DUST
        local ag = Group(f, "dust puff") or false
        for i = 1, D.motes do
            local t = f:CreateTexture(nil, "OVERLAY")
            t:SetTexture(Mo.MOTE)
            t:SetVertexColor(0.78, 0.70, 0.58)
            t:SetAlpha(0)
            local s = 5 + (i % 3) * 3
            t:SetSize(s, s)
            local ang = (i - 1) / D.motes * math.pi - math.pi / 2
            t:SetPoint("CENTER", f, "CENTER", math.sin(ang) * 4, 0)
            f.motes[i] = t
            if ag then
                local dx, dy = math.sin(ang) * D.spread, D.rise * (0.6 + (i % 4) * 0.15)
                local delay = (i % 3) * 0.05
                Add(ag, "Translation", t, function(a) a:SetOffset(dx, dy) a:SetDuration(D.secs) a:SetSmoothing("OUT") a:SetStartDelay(delay) end)
                Add(ag, "Alpha", t, function(a) a:SetFromAlpha(0) a:SetToAlpha(0.55) a:SetDuration(D.secs * 0.3) a:SetStartDelay(delay) end)
                Add(ag, "Alpha", t, function(a) a:SetFromAlpha(0.55) a:SetToAlpha(0) a:SetDuration(D.secs * 0.7) a:SetStartDelay(delay + D.secs * 0.3) end)
            end
        end
        f.ag = ag
        Mo.dust = f
    end
    local f = Mo.dust
    if not f.ag then return false end
    f:ClearAllPoints()
    f:SetPoint("CENTER", UI.frame, "BOTTOMLEFT", x - l, (top or y) - b)
    f:Show()
    f.ag:Stop()
    f.ag:Play()
    return true
end

-- =========================================================
-- 1.1.0 (the welcome): a whole frame fades in.
-- It follows Options > Effects > Animations and both always leave the
-- frame fully shown, even where the client never plays them.
--   Mo.FadeFrame(frame, secs, name)   alpha 0 -> 1 (the card 0.25 s, the note 0.3 s)
-- =========================================================
Mo.FRAME_FADE = { card = 0.25, note = 0.3 }

function Mo.FadeFrame(frame, secs, name)
    if not frame then return false end
    frame:SetAlpha(1)
    if not Mo.On() then return false end
    if frame.rpcFrameFade == nil then
        local ag = Group(frame, name or "frame fades in") or false
        if ag then
            local a = Add(ag, "Alpha", nil, function(x) x:SetFromAlpha(0) x:SetToAlpha(1) end)
            if a then
                frame.rpcFrameFadeA = a
                if ag.SetToFinalAlpha then pcall(ag.SetToFinalAlpha, ag, true) end
                Finished(ag, function() frame:SetAlpha(1) end)
            else
                ag = false
            end
        end
        frame.rpcFrameFade = ag
    end
    local ag = frame.rpcFrameFade
    if not ag then return false end
    ag:Stop()
    pcall(frame.rpcFrameFadeA.SetDuration, frame.rpcFrameFadeA, secs or Mo.FRAME_FADE.card)
    frame:SetAlpha(0)
    ag:Play()
    -- a client that never plays it still shows the frame
    if C_Timer and C_Timer.After then
        C_Timer.After((secs or Mo.FRAME_FADE.card) + 0.15, function() frame:SetAlpha(1) end)
    end
    return true
end
