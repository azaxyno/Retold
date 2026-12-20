local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- READING BY THE FIRE, THE LIFE IN THE ROOM (1.4.0).
-- What makes the painted room feel lived in, on top of UI_AwayStage.lua:
--   * the shadow behind the figure's head and shoulders, so it reads
--     against the lit room;
--   * the hearth's fire is the live Study's own (UI_AwayRoom.lua lends the
--     room to the stage), so it follows Animate the study by itself;
--   * the firelight breathing: two slow sines on the warm wash's strength;
--   * the fade-in: a dark curtain over the figure (a 3D model does not fade
--     with its frame) that lifts while the veil and the 2D layers come up,
--     so the room and the figure appear together;
--   * the small open book's warm light under the pointer (only where a click
--     opens a story; never a tooltip).
-- Everything here sleeps while the stage is hidden (no OnUpdate left
-- running) and when Book animations is off. Numbers: UI.AWAY_THEME.
-- Self-check: "away hearth", "away glow", "away life", seen "away book hover".
-- =========================================================
local AW = UI.away
local T = UI.AWAY_THEME
if not (AW and T and AW.stage) then return end
local stage, M = AW.stage, UI.roomMotion
local LF = {}
AW.life = LF
local TAU = 2 * math.pi
local function N(v) return math.floor((tonumber(v) or 0) + 0.5) end
local function Motion() return ns.Get("bookMotion") ~= false end

-- ---------------------------------------------------------
-- The shadow behind the shoulders
-- ---------------------------------------------------------
local SH = T.figure.shadow
local shadow = stage:CreateTexture(nil, "ARTWORK", nil, 0)
shadow:SetTexture(UI.ROOM_THEME.ground and UI.ROOM_THEME.ground.file or UI.SOLID_TEX)
if SH then shadow:SetVertexColor(SH.color[1], SH.color[2], SH.color[3], SH.alpha) end
LF.shadow = shadow

-- ---------------------------------------------------------
-- The curtain and the open book's warm light
-- ---------------------------------------------------------
local curtain = CreateFrame("Frame", nil, stage)
curtain:SetAllPoints(stage)
curtain:SetFrameLevel(AW.LEVELS.curtain)
if curtain.EnableMouse then curtain:EnableMouse(false) end
curtain.tex = curtain:CreateTexture(nil, "ARTWORK")
curtain.tex:SetAllPoints(curtain)
curtain.tex:SetTexture(UI.SOLID_TEX)
local cc = T.life.curtain
curtain.tex:SetVertexColor(cc[1], cc[2], cc[3], 1)
curtain:SetAlpha(0)
ns.WatchFrame(curtain, "away curtain")
LF.curtain = curtain

local hover = AW.book:CreateTexture(nil, "OVERLAY")
hover:SetAllPoints(AW.book)
pcall(hover.SetBlendMode, hover, "ADD")
hover:SetAlpha(0)
LF.hover = hover
local hoverAg = hover.CreateAnimationGroup and hover:CreateAnimationGroup()
local hoverFade
if hoverAg and hoverAg.CreateAnimation then
    hoverFade = hoverAg:CreateAnimation("Alpha")
    ns.WatchAnim(hoverAg, "away book hover")
end
local function CanOpen() return AW.story and not AW.example end
local function HoverTo(on)
    if hoverAg and hoverFade and hoverAg.Stop then
        pcall(hoverAg.Stop, hoverAg)
        hover:SetAlpha(0)
        if on then
            pcall(hoverFade.SetFromAlpha, hoverFade, 0)
            pcall(hoverFade.SetToAlpha, hoverFade, T.life.hover)
            pcall(hoverFade.SetDuration, hoverFade, T.life.hoverSecs)
            if hoverAg.SetToFinalAlpha then pcall(hoverAg.SetToFinalAlpha, hoverAg, true) end
            local ok = pcall(hoverAg.Play, hoverAg)
            if not ok then hover:SetAlpha(T.life.hover) end
        end
    else
        hover:SetAlpha(on and T.life.hover or 0)
    end
end
AW.book:HookScript("OnEnter", function(self)
    if not CanOpen() then return end
    hover:SetTexture(self.tex and self.tex.GetTexture and self.tex:GetTexture() or UI.SOLID_TEX)
    HoverTo(true)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("away book hover", "lit") end
end)
AW.book:HookScript("OnLeave", function() HoverTo(false) end)

-- Opening, in two phases (T.open seconds, k 0 to 1):
--   k 0 to 0.20: only the dark curtain (above everything) fades 0 -> 1; the
--     live room and its scrim, the figure, the warm wash, the edges, the words, the book and
--     the envelope stay hidden;
--   k 0.20: the curtain is fully dark; all of those are shown behind it;
--   k 0.20 to 1: the curtain fades 1 -> 0, easing out, then hides for good.
local REVEAL = 0.20
local revealed = true
local function Layers() return { AW.glow, AW.edges, AW.front, AW.book, AW.links, UI.fireLetter and UI.fireLetter.envelope } end
local function StageArt(on)
    if AW.RoomArt then AW.RoomArt(on) end
    if AW.ground and AW.ground.SetAlpha then AW.ground:SetAlpha(on and 1 or 0) end
    if shadow then shadow:SetAlpha(on and 1 or 0) end
    for _, f in ipairs(Layers()) do if f and f.SetAlpha then f:SetAlpha(on and 1 or 0) end end
end
local function CurtainAt(k)
    if k >= 1 then return 0 end
    if k < REVEAL then return k / REVEAL end
    local u = (k - REVEAL) / (1 - REVEAL)
    return (1 - u) * (1 - u)
end
function AW.LifeLook(k)
    if k >= 1 then
        if not revealed then revealed = true StageArt(true) if AW.FigureUp then AW.FigureUp() end end
        curtain:SetAlpha(0)
        curtain:Hide()
        return
    end
    local a = CurtainAt(k)
    if k < REVEAL then
        if revealed then revealed = false StageArt(false) end
    elseif not revealed then
        -- (the curtain is fully dark on this frame: show everything behind it)
        revealed = true
        a = 1
        StageArt(true)
        if AW.FigureUp then AW.FigureUp() end
        LF.revealedAt = k
    end
    curtain:Show()
    curtain:SetAlpha(a)
end

-- the proof of the opening: the curtain and the figure's box on the first
-- and the tenth frame, and at the reveal
function AW.LifeFrame(n, k)
    if n ~= 1 and n ~= 10 then return end
    local ok, line = pcall(function()
        local RD = UI.reader
        return string.format("frame %d (k %.2f): curtain alpha %.2f, level %d over the stage's %d, figure box %s, stage art %s",
            n, k, curtain:GetAlpha() or 0, curtain:GetFrameLevel() or 0, stage:GetFrameLevel() or 0,
            (RD and RD.Shown and RD.Shown()) and "shown" or "hidden", revealed and "shown" or "hidden")
    end)
    line = ok and line or ("could not read: " .. tostring(line))
    if ns.SelfCheckNote then ns.SelfCheckNote("away curtain frame " .. n, line) end
    ns.Debug("ui", "away curtain " .. line)
end

-- ---------------------------------------------------------
-- Layout: the shadow and the fire on their places
-- ---------------------------------------------------------
function AW.LifeLayout()
    local w, h = stage:GetWidth() or 1, stage:GetHeight() or 1
    if SH then
        local r = SH.rect
        shadow:ClearAllPoints()
        shadow:SetPoint("TOPLEFT", stage, "TOPLEFT", r[1] * w, -r[2] * h)
        shadow:SetSize(math.max(1, r[3] * w), math.max(1, r[4] * h))
    end
end

-- ---------------------------------------------------------
-- Alive: one OnUpdate on a hidden driver, only while the stage shows, motion
-- is on and there is something to move
-- ---------------------------------------------------------
local driver = CreateFrame("Frame")
driver:Hide()
local clock = 0
local lastBreath
-- the hearth's flicker on the figure (UI.reader.Flicker): while the view
-- shows and Animate the study (and Book animations) are on, a slow organic curve of three sines
-- moves the diffuse light's strength round its base, set at most every
-- `every` seconds
local flickNext = 0
local function RoomMotion() return ns.Get("roomMotion") ~= false end
local function Flickering()
    -- (Book animations off keeps every loop of the view asleep, this too)
    return stage:IsShown() and RoomMotion() and Motion() and T.figure and T.figure.light and T.figure.light.flicker and true or false
end
driver:SetScript("OnUpdate", function(_, dt)
    clock = clock + dt
    local FL = AW.flickerOn and T.figure.light.flicker
    if FL and clock >= flickNext and UI.reader and UI.reader.Flicker then
        flickNext = clock + (FL.every or 0.05)
        local P = FL.periods
        local s = (math.sin(clock * TAU / P[1]) + 0.7 * math.sin(clock * TAU / P[2] + 0.9) + 0.5 * math.sin(clock * TAU / P[3] + 2.1)) / 2.2
        UI.reader.Flicker(1 + (FL.share or 0) * s)
    end
    local B = T.glow.breathe
    if AW.glowOn and B and AW.glowBase and AW.glow and AW.glow.tex then
        local p1, p2 = B.periods[1], B.periods[2]
        local s = (math.sin(clock * TAU / p1) + math.sin(clock * TAU / p2 + 1.3)) / 2
        lastBreath = AW.glowBase * (1 + B.share * s)
        AW.glow.tex:SetAlpha(math.max(0, math.min(0.5, lastBreath)))
    end
end)
LF.driver = driver

-- (what a Glow call changes: fireGlow and Book animations both decide)
function AW.LifeGlow()
    local k = (tonumber(ns.Get("fireGlow")) or 100) / 100
    AW.glowOn = stage:IsShown() and Motion() and k > 0
    if not AW.glowOn and AW.glow and AW.glow.tex and AW.glowBase then AW.glow.tex:SetAlpha(AW.glowBase) end
    LF.Sync("glow")
end

function LF.Sync(why)
    local shown = stage:IsShown()
    local fight = (M and M.Resting and M.Resting() == "combat") and true or false
    -- (the fire itself is the live Study's: it follows Animate the study there)
    local runs = shown and Motion() and not fight
    -- the glow's breathing follows the book's switch alone
    local wasFlicker = AW.flickerOn
    AW.flickerOn = shown and not fight and Flickering()
    if wasFlicker and not AW.flickerOn and UI.reader and UI.reader.Flicker then UI.reader.Flicker(1) end
    local needs = shown and not fight and ((Motion() and AW.glowOn) or AW.flickerOn)
    if needs then
        if not driver:IsShown() then driver:Show() end
    elseif driver:IsShown() then
        driver:Hide()
    end
    LF.state = { shown = shown, runs = runs, why = why }
    return runs
end

local function Prove(why)
    local ok, line = pcall(function()
        local sl, st = stage:GetLeft() or 0, stage:GetTop() or 0
        local function Box(f)
            return string.format("%d,%d %dx%d", N((f:GetLeft() or 0) - sl), N(st - (f:GetTop() or 0)), N(f:GetWidth()), N(f:GetHeight()))
        end
        local fire = string.format("the study's own fire (live, in the room under the stage), animate the study %s, book animations %s",
            ns.Get("roomMotion") ~= false and "on" or "off", Motion() and "on" or "off")
        ns.SelfCheckNote("away hearth", fire)
        ns.SelfCheckNote("away flicker on", string.format("%s (animate the study %s, driver %s)",
            AW.flickerOn and "yes" or "no", RoomMotion() and "on" or "off", driver:IsShown() and "running" or "asleep"))
        ns.SelfCheckNote("away glow", string.format("breathing %s (%s), base %.2f",
            (AW.glowOn and LF.state and LF.state.runs) and "yes" or "no",
            not Motion() and "Book animations off" or ((tonumber(ns.Get("fireGlow")) or 100) <= 0 and "fireGlow 0" or "on"),
            AW.glowBase or 0))
        local sr = SH and string.format("shadow %s", Box(shadow)) or "no shadow"
        return string.format("%s, %s, curtain %.2f, figure box %s", sr, why, curtain:GetAlpha() or 0, AW.stage and AW.stage.GetWidth and "laid" or "?")
    end)
    if ns.SelfCheckNote then ns.SelfCheckNote("away life", ok and line or ("could not read: " .. tostring(line))) end
end

function AW.LifeShow()
    clock = 0
    flickNext = 0
    revealed = true   -- (ShowStage's first Look(0) hides the art again when the view fades in)
    AW.LifeGlow()
    LF.Sync("shown")
    Prove("shown")
    -- (the view's own check a moment later reads where the fire really stands)
    if C_Timer and C_Timer.After then C_Timer.After(1.5, function() if stage:IsShown() then LF.Sync("shown") Prove("after 1.5 s") end end) end
end

function AW.LifeHide(why)
    AW.glowOn = false
    if AW.flickerOn and UI.reader and UI.reader.Flicker then UI.reader.Flicker(1) end
    AW.flickerOn = false
    if UI.reader and UI.reader.FlickerProve and UI.reader.flick and (UI.reader.flick.n or 0) > 0 then
        pcall(UI.reader.FlickerProve, "closed (" .. tostring(why) .. ")")
    end
    if AW.glow and AW.glow.tex and AW.glowBase then AW.glow.tex:SetAlpha(AW.glowBase) end
    hover:SetAlpha(0)
    curtain:SetAlpha(0)
    curtain:Hide()
    revealed = true
    StageArt(true)
    driver:Hide()
    LF.state = { shown = false, runs = false, why = tostring(why) }
end

ns.Listen("setting", function(key)
    if key == "bookMotion" or key == "fireGlow" or key == "roomMotion" then AW.LifeGlow() end
end)
ns.On({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function() if stage:IsShown() then LF.Sync("a fight") end end)
