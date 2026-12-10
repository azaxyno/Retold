local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- 1.0.1 (the author 5 Dec: "so I can add my real hand signature"): a signature
-- drawn with the mouse on a small sheet of paper, kept as strokes
-- (ns.SignStrokes, Core/Characters.lua) and drawn back in ink at the end
-- of the books (UI.DrawInk). The pad opens from Options > General and
-- from the line on the first letter.
-- =========================================================
local SP = {}
UI.signPad = SP

SP.W, SP.H = 360, 120              -- the drawing box (the strokes' 1000 x 1000 grid fits it)
SP.INK = { 0.11, 0.14, 0.25 }      -- iron-gall ink, as the typed signature (UI_BookPages K.SIGN_INK)
SP.MIN_PX = 2                      -- px between two drawn points at least
SP.STEP = 1                        -- px the pen moves before a new point (every move)

-- 1.0.1 (the author 5 Dec: "a small touch up making it like a real quill
-- sign"): how a stroke is drawn, never what was drawn. The points stay
-- as the hand put them; the line between them is smoothed (corner
-- cutting, ends kept), swells where the pen went slowly and thins where
-- it flew, and tapers where the nib touched down and lifted.
SP.QUILL = {
    steps = 6,           -- most curve steps between two points ...
    every = 6,           -- ... one for each this many grid units apart
    slow = 1.30,         -- width where the pen went slowest ...
    fast = 0.55,         -- ... and fastest (shares of the base width)
    taper = 0.14,        -- share of a stroke's length that swells in and fades out
    tip = 0.35,          -- width at the very ends
    ease = 0.35,         -- how much each width leans on its neighbours
}

-- A stroke as the quill draws it: { {x, y, k}, ... } on the same grid,
-- k the width (share of the base width)
function UI.QuillStroke(st)
    local Q = SP.QUILL
    local n = #st
    if n < 2 then return { { st[1][1], st[1][2], 1.1 } } end
    -- the pen's pace between points: farther apart = faster
    local pts, lens = {}, {}
    for i = 1, n do pts[i] = { st[i][1], st[i][2], 0 } end
    local sum = 0
    for i = 1, n - 1 do
        local dx, dy = st[i + 1][1] - st[i][1], st[i + 1][2] - st[i][2]
        lens[i] = math.sqrt(dx * dx + dy * dy)
        sum = sum + lens[i]
    end
    local mean = math.max(1, sum / (n - 1))
    for i = 1, n do
        local a, b = lens[i - 1] or lens[i], lens[i] or lens[i - 1]
        local pace = ((a + b) / 2) / mean
        pts[i][3] = math.max(Q.fast, math.min(Q.slow, Q.slow - (Q.slow - Q.fast) * (pace - 0.5)))
    end
    -- (eased so the line breathes, not jumps)
    for _ = 1, 2 do
        local w = {}
        for i = 1, n do
            local a, b = pts[i - 1] or pts[i], pts[i + 1] or pts[i]
            w[i] = pts[i][3] * (1 - Q.ease) + (a[3] + b[3]) / 2 * Q.ease
        end
        for i = 1, n do pts[i][3] = w[i] end
    end
    -- (the author 5 Dec: the strokes came out as straight jagged lines) a curve
    -- through every point the hand put down (Catmull-Rom), never cutting
    -- across them, with more steps where the points lie far apart
    do
        local out = { pts[1] }
        for i = 1, #pts - 1 do
            local p0, p1, p2, p3 = pts[i - 1] or pts[i], pts[i], pts[i + 1], pts[i + 2] or pts[i + 1]
            local dx, dy = p2[1] - p1[1], p2[2] - p1[2]
            local steps = math.max(1, math.min(Q.steps, math.floor(math.sqrt(dx * dx + dy * dy) / Q.every)))
            for s = 1, steps do
                local t = s / steps
                local t2, t3 = t * t, t * t * t
                local function C(k)
                    return 0.5 * ((2 * p1[k]) + (-p0[k] + p2[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
                        + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3)
                end
                out[#out + 1] = { C(1), C(2), p1[3] + (p2[3] - p1[3]) * t }
            end
        end
        pts = out
    end
    -- the nib touching down and lifting
    local along, total = { 0 }, 0
    for i = 2, #pts do
        local dx, dy = pts[i][1] - pts[i - 1][1], pts[i][2] - pts[i - 1][2]
        total = total + math.sqrt(dx * dx + dy * dy)
        along[i] = total
    end
    local edge = math.max(1, total * Q.taper)
    for i = 1, #pts do
        local d = math.min(along[i], total - along[i])
        if d < edge then
            local t = d / edge
            pts[i][3] = pts[i][3] * (Q.tip + (1 - Q.tip) * t * (2 - t))
        end
    end
    return pts
end

-- Draws strokes (lists of {x, y} in 0..1000) into `host`, `w` x `h`, from
-- its pool of lines; returns how many lines it used. `plain`: the line as
-- the pen goes (while drawing), not the quill's
function UI.DrawInk(host, strokes, w, h, color, width, plain)
    host.inkLines = host.inkLines or {}
    local pool = host.inkLines
    local n = 0
    color = color or SP.INK
    width = width or 2
    if host.CreateLine then
        for _, s in ipairs(strokes or {}) do
            -- (the author 5 Dec, last: "just keep it the same writing") the
            -- strokes as written, plain, never touched up; points closer
            -- than SP.MIN_PX on screen are joined into one, as a line under
            -- a pixel long is not drawn at all (the gaps the author saw)
            plain = true
            local pts, last = {}, nil
            for i, p in ipairs(s) do
                local x, y = p[1] / 1000 * w, p[2] / 1000 * h
                if not last or i == #s or math.abs(x - last[1]) + math.abs(y - last[2]) >= SP.MIN_PX then
                    last = { x, y }
                    pts[#pts + 1] = { p[1], p[2] }
                end
            end
            for i = 1, #pts do
                local a, b = pts[i], pts[i + 1] or pts[i]
                if i < #pts or #pts == 1 then
                    n = n + 1
                    local l = pool[n]
                    if not l then
                        l = host:CreateLine(nil, "OVERLAY")
                        pool[n] = l
                    end
                    local k = plain and 1 or ((a[3] or 1) + (b[3] or 1)) / 2
                    l:SetColorTexture(color[1], color[2], color[3], (color[4] or 0.92) * (plain and 1 or math.min(1, 0.80 + 0.2 * k)))
                    l:SetThickness(math.max(0.8, width * k))
                    l:SetStartPoint("TOPLEFT", host, a[1] / 1000 * w, -a[2] / 1000 * h)
                    l:SetEndPoint("TOPLEFT", host, b[1] / 1000 * w + (a == b and 1 or 0), -b[2] / 1000 * h)
                    l:Show()
                end
            end
        end
    end
    for i = n + 1, #pool do pool[i]:Hide() end
    return n
end

-- ---------------------------------------------------------------
-- The pad: a sheet with a baseline; the pen writes while the button is held
-- ---------------------------------------------------------------
local f = CreateFrame("Frame", "RetoldSignPad", UIParent, "BackdropTemplate")
f:SetSize(SP.W + 40, SP.H + 118)
f:SetPoint("CENTER", 0, 60)
f:SetFrameStrata("DIALOG")
f:SetToplevel(true)
f:EnableMouse(true)
f:SetMovable(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:Hide()
if UI.Skin then UI.Skin(f, "prompt") end
if UISpecialFrames then table.insert(UISpecialFrames, "RetoldSignPad") end
ns.WatchFrame(f, "signature pad")
SP.frame = f

local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
UI.BookFont(title, "title", 17)
title:SetPoint("TOP", 0, -14)
title:SetText("Sign by hand")
local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
UI.BookFont(hint, "italic", 13)
hint:SetPoint("TOP", title, "BOTTOM", 0, -2)
hint:SetText("Hold the mouse button and write your name on the line.")

-- A pad on `parent`, w x h: a sheet with a baseline; the pen writes
-- while the left button is held. pad.strokes, pad:SetStrokes(list),
-- pad:Clear(); pad.onInk() runs after each new point.
-- 1.1.0 (the welcome card): `glow` lays light under the ink, one layer
-- for each { r, g, b, a, width = px, add = true for added light }, drawn
-- from the same strokes. Without it the pad is as it always was.
function UI.NewSignPad(parent, w, h, bare, glow)
    local pad = CreateFrame("Frame", nil, parent)
    pad:SetSize(w, h)
    pad:EnableMouse(true)
    if not bare then
        local sheet = pad:CreateTexture(nil, "BACKGROUND")
        sheet:SetAllPoints()
        sheet:SetColorTexture(0.96, 0.91, 0.80, 1)
    end
    local base = pad:CreateTexture(nil, "BORDER")
    base:SetColorTexture(0.36, 0.23, 0.10, 0.45)
    base:SetHeight(1)
    base:SetPoint("BOTTOMLEFT", 12, h * 0.22)
    base:SetPoint("BOTTOMRIGHT", -12, h * 0.22)
    pad.strokes = {}
    -- (the light lies under the ink: each layer on a frame of its own,
    -- the ink on one above them)
    local hosts, ink = {}, pad
    if type(glow) == "table" and #glow > 0 then
        local lvl = pad:GetFrameLevel() or 1
        for i, g in ipairs(glow) do
            local host = CreateFrame("Frame", nil, pad)
            host:SetAllPoints(pad)
            host:SetFrameLevel(lvl + i)
            host:EnableMouse(false)
            hosts[i] = { frame = host, def = g }
        end
        ink = CreateFrame("Frame", nil, pad)
        ink:SetAllPoints(pad)
        ink:SetFrameLevel(lvl + #glow + 1)
        ink:EnableMouse(false)
    end
    pad.glowHosts, pad.inkHost = hosts, ink
    local function Blend(host)
        if not host.def.add then return end
        for _, l in ipairs(host.frame.inkLines or {}) do
            if l.SetBlendMode and not l.rpcAdd then
                pcall(l.SetBlendMode, l, "ADD")
                l.rpcAdd = true
            end
        end
    end
    local function Points()
        local n = 0
        for _, st in ipairs(pad.strokes) do n = n + #st end
        return n
    end
    -- (as the pen goes while the button is held; touched up by the
    -- quill when it lifts)
    function pad.Draw()
        for _, host in ipairs(hosts) do
            UI.DrawInk(host.frame, pad.strokes, w, h, host.def, host.def.width, true)
            Blend(host)
        end
        pad.used = UI.DrawInk(ink, pad.strokes, w, h, SP.INK, 2.4, pad.drawing)
    end
    local function Piece(host, n, a, b, color, alpha, width, add)
        host.inkLines = host.inkLines or {}
        local l = host.inkLines[n]
        if not l then
            l = host:CreateLine(nil, "OVERLAY")
            host.inkLines[n] = l
            if add and l.SetBlendMode then pcall(l.SetBlendMode, l, "ADD") l.rpcAdd = true end
        end
        l:SetColorTexture(color[1], color[2], color[3], alpha)
        l:SetThickness(width)
        l:SetStartPoint("TOPLEFT", host, a[1] / 1000 * w, -a[2] / 1000 * h)
        l:SetEndPoint("TOPLEFT", host, b[1] / 1000 * w + (a == b and 1 or 0), -b[2] / 1000 * h)
        l:Show()
    end
    -- (while the pen is down only its newest piece is drawn: redrawing
    -- every line each move slowed the game, and the pen with it)
    function pad.DrawLast()
        local st = pad.strokes[#pad.strokes]
        local a, b = st and st[#st - 1], st and st[#st]
        if not (b and pad.CreateLine) then return pad.Draw() end
        a = a or b
        pad.used = (pad.used or 0) + 1
        for _, host in ipairs(hosts) do
            Piece(host.frame, pad.used, a, b, host.def, host.def[4] or 0.5, host.def.width or 6, host.def.add)
        end
        Piece(ink, pad.used, a, b, SP.INK, 0.92, 2.4)
    end
    function pad:SetStrokes(list) self.strokes = list or {} self.Draw() end
    function pad:Clear() self:SetStrokes({}) if self.onInk then self.onInk() end end
    local function Cursor()
        local x, y = GetCursorPosition()
        local scale = pad:GetEffectiveScale() or 1
        local l, t = pad:GetLeft(), pad:GetTop()
        if not (x and l and t) then return nil end
        x, y = x / scale - l, t - y / scale
        x = math.max(0, math.min(w, x))
        y = math.max(0, math.min(h, y))
        return math.floor(x / w * 1000 + 0.5), math.floor(y / h * 1000 + 0.5)
    end
    -- the pen: a point when it has moved far enough (the caps keep a
    -- signature small enough to send with a book)
    function pad.Pen(x, y, new)
        if not x then return end
        if new then
            if #pad.strokes >= ns.SIGN_MAX_STROKES then return end
            table.insert(pad.strokes, {})
        end
        local st = pad.strokes[#pad.strokes]
        if not st or Points() >= (ns.SIGN_PAD_POINTS or ns.SIGN_MAX_POINTS) then return end
        local last = st[#st]
        if not last or math.abs(last[1] - x) + math.abs(last[2] - y) >= SP.STEP / w * 1000 then
            table.insert(st, { x, y })
            pad.DrawLast()
            if pad.onInk then pad.onInk() end
        end
    end
    pad:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        pad.drawing = true
        local x, y = Cursor()
        pad.Pen(x, y, true)
    end)
    pad:SetScript("OnMouseUp", function() pad.drawing = false pad.Draw() end)
    pad:SetScript("OnUpdate", function()
        if not pad.drawing then return end
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then pad.drawing = false pad.Draw() return end
        pad.Pen(Cursor())
    end)
    return pad
end

local pad = UI.NewSignPad(f, SP.W, SP.H)
pad:SetPoint("TOP", 0, -52)
SP.pad = pad

function SP.Clear() pad:Clear() end

local save = UI.CreateSleekButton(f, 110, 24, "Sign", "gold")
save:SetPoint("BOTTOMRIGHT", -18, 14)
local clear = UI.CreateSleekButton(f, 90, 24, "Clear")
clear:SetPoint("RIGHT", save, "LEFT", -6, 0)
local cancel = UI.CreateSleekButton(f, 90, 24, "Cancel")
cancel:SetPoint("BOTTOMLEFT", 18, 14)
SP.save, SP.clear, SP.cancel = save, clear, cancel
clear:SetScript("OnClick", SP.Clear)
cancel:SetScript("OnClick", function() f:Hide() end)

-- Keeps the drawing as this character's signature (nothing drawn: the
-- hand-drawn one is taken away and the written name signs again)
function SP.Save()
    local code = ns.EncodeSignStrokes(pad.strokes)
    ns.CharSet("signDrawn", code)
    f:Hide()
    ns.Notify("shelfChanged")
    if SP.onSave then pcall(SP.onSave, code) end
    if UI.SetStatus then UI.SetStatus(code and "Your books are signed by your own hand now." or "Your books are signed with your written name.", "good") end
    return code
end
save:SetScript("OnClick", SP.Save)

-- Opens the pad with this character's drawn signature on it; onSave(code)
-- runs after Sign
function UI.OpenSignPad(onSave)
    SP.onSave = onSave
    f:Show()
    f:Raise()
    pad:SetStrokes(ns.SignStrokes(ns.CharGet("signDrawn")) or {})
end
