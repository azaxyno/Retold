local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- READING BY THE FIRE, THE LIVE STUDY UNDER THE STAGE (1.4.0).
-- The view has no painting of a room of its own: it shows the Study itself,
-- live, behind the figure. While the stage is up:
--   * the Study's room frame (UI.study.frame) is lent to the stage: it moves
--     under it, fills it, and takes the stage's strata and levels (every
--     frame under it is set again, in order, and remembered), so the painted
--     room, the window's weather, the candles and the hearth fire run as they
--     do in the window, and still follow Animate the study;
--   * what a hand would use is put away: the bookcase's spines, the desk (the
--     folio, the stand, the letters, the quill) and the Pure Room View button,
--     and anything else of the room that is not part of the picture;
--   * a warm dark reading scrim lies over the room (UI.AWAY_THEME.scrim): a
--     soft vignette on the left so the lit room glows behind the figure, a
--     smooth ramp to a deep sepia-black across the text's side (the foot is
--     the stage's own foot fade, AW.edges in UI_AwayStage.lua).
-- On closing the room goes home exactly as it was (parent, anchors, strata,
-- levels, every shown or hidden part) and the window shows it again.
--
--   AW.RoomUp()          AW.RoomDown(why)       AW.RoomLayout()
--   AW.RoomArt(on)       the room and the scrim fade with the stage's curtain
--   AW.room.Prove(why)   self-check lines "away room", "away room home"
--   AW.room.ScrimState() / AW.room.ProveScrim()   what the game reports of
--                        the scrim (shown on every open, 0.6 s after)
-- Self-check: "away room", "away room home", "away scrim".
-- =========================================================
local AW, T = UI.away, UI.AWAY_THEME
local ST = UI.study
if not (AW and AW.stage and T and T.scrim) then return end
local stage = AW.stage
local RM = {}
AW.room = RM

local function N(v) return math.floor((tonumber(v) or 0) + 0.5) end

-- ---------------------------------------------------------
-- The reading scrim
-- ---------------------------------------------------------
local SC = T.scrim
local scrim = CreateFrame("Frame", nil, stage)
scrim:SetAllPoints(stage)
scrim:SetFrameLevel(AW.LEVELS.scrim)
if scrim.EnableMouse then scrim:EnableMouse(false) end
ns.WatchFrame(scrim, "away scrim")
RM.scrim = scrim

-- a texture lying over a share of the stage's width (x0 to x1), dark at
-- `a0` on its left to `a1` on its right
local parts = {}
local function Part(name, dir)
    local t = scrim:CreateTexture(nil, "ARTWORK", nil, 0)
    t:SetTexture(UI.SOLID_TEX)
    t.name, t.dir = name, dir
    parts[#parts + 1] = t
    return t
end
local pEdge, pLeft, pRamp, pRight = Part("edge", "H"), Part("left", "H"), Part("ramp", "H"), Part("right", "H")

-- the colour a strip takes at one alpha, a gradient between two when the
-- client has one (SetGradient takes colour objects here; an older client
-- takes numbers; with neither, the strip is a plain band at the mean)
local function Shade(t, a0, a1)
    local c = SC.color
    t.a0, t.a1 = a0, a1
    local ok = false
    if a0 ~= a1 and t.SetGradient and CreateColor then
        local dir = t.dir == "V" and "VERTICAL" or "HORIZONTAL"
        t:SetVertexColor(1, 1, 1, 1)
        ok = pcall(t.SetGradient, t, dir, CreateColor(c[1], c[2], c[3], a0), CreateColor(c[1], c[2], c[3], a1))
    end
    if not ok then t:SetVertexColor(c[1], c[2], c[3], (a0 + a1) / 2) end
    t.gradient = ok
end

local function Across(t, x0, x1)
    local w = stage:GetWidth() or 1
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", stage, "TOPLEFT", x0 * w, 0)
    t:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", x0 * w, 0)
    t:SetWidth(math.max(1, (x1 - x0) * w))
end

function AW.RoomLayout()
    local e, r = SC.edge, SC.ramp
    Across(pEdge, e[1], e[2]); Shade(pEdge, e[3], e[4])
    Across(pLeft, e[2], r[1]); Shade(pLeft, SC.left, SC.left)
    Across(pRamp, r[1], r[2]); Shade(pRamp, r[3], r[4])
    Across(pRight, r[2], 1); Shade(pRight, r[4], r[4])
    if RM.hosted and ST and ST.Reflow then pcall(ST.Reflow) end
end

-- ---------------------------------------------------------
-- Lending the Study's room to the stage, and giving it back
-- ---------------------------------------------------------
-- (the room's own layers of the picture: everything else is chrome)
local function PictureLayers()
    return { [ST.sky] = "sky", [ST.weather] = "weather", [ST.frost] = "frost", [ST.room] = "room", [ST.hearth] = "hearth", [ST.keeps] = "keeps" }
end

-- every frame under `fr`, parents before children (the order a level is set in)
local function Below(fr, out, depth)
    out = out or {}
    depth = depth or 0
    if depth > 14 then return out end
    local kids = { fr:GetChildren() }
    for _, c in ipairs(kids) do
        out[#out + 1] = c
        Below(c, out, depth + 1)
    end
    return out
end

local function Name(fr)
    if not ST then return "?" end
    for key, v in pairs({ spines = ST.spines, desk = ST.desk, top = ST.top }) do
        if v == fr then return key end
    end
    return (fr.GetName and fr:GetName()) or "a frame"
end

function RM.Hosted() return RM.hosted ~= nil end

function AW.RoomUp()
    if not (ST and ST.frame and ST.Sync) then
        RM.note = "the Study is not loaded"
        return false
    end
    if RM.hosted then return true end
    local f = ST.frame
    local home = { parent = f:GetParent(), strata = f:GetFrameStrata(), level = f:GetFrameLevel() or 0,
        alpha = f:GetAlpha() or 1, chrome = {}, below = {} }
    for _, c in ipairs(Below(f)) do
        home.below[#home.below + 1] = { fr = c, strata = c:GetFrameStrata(), level = c:GetFrameLevel() or 0 }
    end
    -- what a hand would use goes away: every direct part that is not the picture
    local keep = PictureLayers()
    for _, c in ipairs({ f:GetChildren() }) do
        if not keep[c] then
            home.chrome[#home.chrome + 1] = { fr = c, shown = c:IsShown(), name = Name(c) }
            c:Hide()
        end
    end
    -- lend the room: under the stage, filling it, on its strata, its levels set
    -- again from the top down (the same distance apart as at home)
    f:SetParent(stage)
    f:ClearAllPoints()
    f:SetAllPoints(stage)
    f:SetFrameStrata("FULLSCREEN")
    f:SetFrameLevel(AW.LEVELS.study)
    for _, b in ipairs(home.below) do
        pcall(b.fr.SetFrameStrata, b.fr, "FULLSCREEN")
        pcall(b.fr.SetFrameLevel, b.fr, math.max(1, AW.LEVELS.study + (b.level - home.level)))
    end
    RM.hosted = home
    ST.hosted = true
    ST.Sync("away")
    pcall(ST.Reflow)
    RM.note = nil
    if C_Timer and C_Timer.After then
        C_Timer.After(0.1, function() if RM.hosted == home then pcall(ST.Reflow) end end)
        C_Timer.After(0.6, function() if RM.hosted == home then RM.Prove("shown") end end)
    end
    return true
end

function AW.RoomDown(why)
    local home = RM.hosted
    if not home then return false end
    local f = ST.frame
    -- (the order matters: the room's own state first, then its parts, then
    -- the window's pieces as the window left them)
    f:SetParent(home.parent)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", home.parent, "TOPLEFT", 1, -1)
    f:SetPoint("BOTTOMRIGHT", home.parent, "BOTTOMRIGHT", -1, 1)
    f:SetFrameStrata(home.strata)
    f:SetFrameLevel(home.level)
    for _, b in ipairs(home.below) do
        pcall(b.fr.SetFrameStrata, b.fr, b.strata)
        pcall(b.fr.SetFrameLevel, b.fr, b.level)
    end
    local back = 0
    for _, c in ipairs(home.chrome) do
        if c.shown then c.fr:Show() end
        back = back + 1
    end
    f:SetAlpha(home.alpha)
    RM.hosted = nil
    ST.hosted = nil
    ST.Sync("away closed")
    pcall(ST.Reflow)
    RM.Prove("home", home, back, why)
    return true
end

-- the room and the scrim come and go with the stage's curtain
function AW.RoomArt(on)
    if ST and ST.frame and RM.hosted then ST.frame:SetAlpha(on and 1 or 0) end
    scrim:SetAlpha(on and 1 or 0)
end

-- ---------------------------------------------------------
-- What the game shows, for the self-check
-- ---------------------------------------------------------
function RM.Prove(why, home, back, closing)
    local ok, line = pcall(function()
        if why == "home" then
            local f = ST.frame
            local wrong = 0
            for _, b in ipairs(home.below) do
                if (b.fr:GetFrameLevel() or 0) ~= b.level then wrong = wrong + 1 end
            end
            local hidden = {}
            for _, c in ipairs(home.chrome) do
                local now = c.fr:IsShown()
                if now ~= c.shown then hidden[#hidden + 1] = c.name end
            end
            return string.format("given back (%s): parent %s, strata %s, level %d (was %d), %d parts back as they were, %d level(s) off, %s",
                tostring(closing), f:GetParent() == home.parent and "the window" or "NOT THE WINDOW", tostring(f:GetFrameStrata()),
                N(f:GetFrameLevel()), N(home.level), back or 0, wrong, #hidden == 0 and "chrome restored" or ("CHROME NOT RESTORED: " .. table.concat(hidden, ", ")))
        end
        local f = ST.frame
        local sl, st = stage:GetLeft() or 0, stage:GetTop() or 0
        local function Box(fr)
            return string.format("%d,%d %dx%d", N((fr:GetLeft() or 0) - sl), N(st - (fr:GetTop() or 0)), N(fr:GetWidth()), N(fr:GetHeight()))
        end
        local function Vis(fr) local okv, v = pcall(fr.IsVisible, fr) return okv and v and "visible" or "NOT VISIBLE" end
        local chrome = {}
        for _, c in ipairs(RM.hosted and RM.hosted.chrome or {}) do
            chrome[#chrome + 1] = c.name .. (c.fr:IsShown() and " STILL SHOWN" or " hidden")
        end
        local lv = function(fr) return N(fr:GetFrameLevel()) end
        local mine = string.format("room %s, parent the stage %s, strata %s, level %d (scrim %d, figure %d, book %d); sky %s, weather %s, room %s, hearth %s; away: %s",
            Box(f), f:GetParent() == stage and "yes" or "NO", tostring(f:GetFrameStrata()), lv(f), lv(scrim),
            (UI.reader and UI.reader.holder and lv(UI.reader.holder) or -1), lv(AW.book),
            Vis(ST.sky), Vis(ST.weather), Vis(ST.room), Vis(ST.hearth), table.concat(chrome, ", "))
        local light = ST.Light and ST.Light() or "?"
        local weather = ST.weatherKind or "?"
        mine = mine .. string.format("; light %s, weather kind %s, animate the study %s", tostring(light), tostring(weather), ns.Get("roomMotion") ~= false and "on" or "off")
        return mine
    end)
    line = ok and line or ("could not read: " .. tostring(line))
    local key = why == "home" and "away room home" or "away room"
    if ns.SelfCheckNote then ns.SelfCheckNote(key, line) end
    ns.Debug("ui", key .. " " .. line)
    return line
end

-- The scrim as the game draws it (not as it was asked): shown and visible,
-- its own alpha and the alpha it takes from its parents, its level, and for
-- each part its strength and whether the gradient was taken ("flat" when
-- not), and which open showed it (away, example, shots, target)
function RM.ScrimState()
    local ok, line = pcall(function()
        local sl, st = stage:GetLeft() or 0, stage:GetTop() or 0
        local box = string.format("%d,%d %dx%d", N((scrim:GetLeft() or 0) - sl), N(st - (scrim:GetTop() or 0)), N(scrim:GetWidth()), N(scrim:GetHeight()))
        local okv, vis = pcall(scrim.IsVisible, scrim)
        local eff = "n/a"
        if scrim.GetEffectiveAlpha then
            local oke, v = pcall(scrim.GetEffectiveAlpha, scrim)
            eff = oke and string.format("%.2f", tonumber(v) or 0) or "refused"
        end
        local s = {}
        for _, p in ipairs(parts) do
            s[#s + 1] = string.format("%s %.2f-%.2f%s%s", p.name, p.a0 or 0, p.a1 or 0, p.gradient and "" or " (flat)", p:IsShown() and "" or " HIDDEN")
        end
        return string.format("opened by: %s; %s, alpha %.2f, effective %s, level %d, box %s; %s",
            tostring(AW.openedBy or "?"), (okv and vis) and "visible" or "NOT VISIBLE", scrim:GetAlpha() or 0, eff,
            N(scrim:GetFrameLevel()), box, table.concat(s, ", "))
    end)
    return ok and line or ("could not read: " .. tostring(line))
end
function RM.ProveScrim()
    local line = RM.ScrimState()
    RM.scrimProof = line
    if ns.SelfCheckNote then ns.SelfCheckNote("away scrim", line) end
    ns.Debug("ui", "away scrim " .. line)
    return line
end
