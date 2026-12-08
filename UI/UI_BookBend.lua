local ADDON_NAME, ns = ...
-- =========================================================
-- THE TURNING SHEET (0.8.1 part 4). A page that turns is a sheet of
-- paper bent over the spine: its outer edge lifts first, the sheet
-- arches, goes over and lies down on the other side. It carries no
-- words (the game can't bend text): UI_BookMotion.lua takes the words
-- off a page before its sheet lifts and writes them where it landed.
--
-- K.BendModel(t) is the sheet at the moment t (0 lying on its page, 1
-- lying on the other): where each of its strips is, how high, how lit,
-- and the shadows it throws. Every number comes from the theme (`turn`
-- in UI_BookTheme.lua). Dev/book/make_page_turn.py holds the same model
-- line for line and draws the frames from it.
--
-- K.NewSheet() makes one sheet. It is drawn in one of two ways
-- (K.TurnMode, Options > Effects > Turning page):
--   BEND    live, as strips of the page's own paper. A strip is placed
--           by its anchors, so the bend never depends on anything new;
--           the lifted edge's curve and the slant of a sheet turned by
--           its corner are the strip's corners moved (SetVertexOffset)
--           and its shading a gradient (SetGradient).
--           A client without the first plays FRAMES; without the
--           second each strip has one shade.
--   FRAMES  the same sheet drawn ahead as 14 pictures of the whole
--           spread (Media/Book/turn.png), shown one after the other.
-- Both follow the same t, so a turn, a riffle of several sheets and a
-- page dragged by its edge look alike in both.
-- =========================================================
local UI = ns.UI
local B = UI.storyBook
local K = UI.book
local BT = UI.BOOK_THEME
local TT = BT.turn

local N = math.min(16, TT.strips)

-- =========================================================
-- The model
-- =========================================================
local function Smooth(a)
    if a <= 0 then return 0 elseif a >= 1 then return 1 end
    return a * a * (3 - 2 * a)
end

-- The sheet at the moment t. Returns m (or fills the one given):
--   m.x[0..N], m.z[0..N]  each strip border, spine first: how far from
--                         the spine and how high (shares of the page's
--                         width; x is negative past the spine)
--   m.s[0..N]             the paper's brightness there (0 to 1)
--   m.shadow[1], [2]      the shadow right and left of the spine: far
--                         (where the sheet ends over the page), reach
--                         (how far it fades out past that) and alpha
function K.BendModel(t, m)
    m = m or { x = {}, z = {}, s = {}, phi = {}, shadow = { {}, {} } }
    local lag = TT.lag
    local lx, lz = -TT.light[1], TT.light[2]
    local F, S = TT.fold, TT.shadow
    local phi, x, z, s = m.phi, m.x, m.z, m.s
    for i = 0, N do
        phi[i] = math.pi * Smooth((1 + lag) * t - lag * (1 - i / N))
    end
    x[0], z[0] = 0, 0
    for i = 1, N do
        local mid = (phi[i - 1] + phi[i]) / 2
        x[i] = x[i - 1] + math.cos(mid) / N
        z[i] = z[i - 1] + math.sin(mid) / N
    end
    for i = 0, N do
        local p = phi[i]
        local b = lx * math.sin(p) + lz * math.cos(p)
        if p > math.pi / 2 then b = -b end      -- past the top its back shows
        local lit = TT.shadeLow + (1 - TT.shadeLow) * math.max(0, math.min(1, b / lz))
        -- the sheet dips into the fold at the spine, like the pages do
        local f = math.max(0, 1 - (i / N) / F.reach)
        s[i] = lit * (1 - F.dark * f * f)
    end
    for side = 1, 2 do
        local sign = side == 1 and 1 or -1
        local far, zz = 0, 0
        for i = 0, N do
            if x[i] * sign > far then far, zz = x[i] * sign, z[i] end
        end
        local sh = m.shadow[side]
        sh.far, sh.reach = far, S.min + S.reach * zz
        sh.alpha = S.alpha * math.min(1, zz * S.rise) * math.min(1, far * S.rise) * (1 - S.thin * zz)
    end
    return m
end

-- The moment at which the sheet's outer edge is `x` from the spine (1:
-- lying on its page, -1: lying on the other), for a page that follows
-- the mouse. The edge only ever moves one way, so a table read backward
-- answers it.
do
    local STEPS = 120
    local edge
    function K.BendMoment(x)
        if not edge then
            edge = {}
            local m
            for i = 0, STEPS do
                m = K.BendModel(i / STEPS, m)
                edge[i] = m.x[N]
            end
        end
        if x >= edge[0] then return 0 end
        if x <= edge[STEPS] then return 1 end
        for i = 1, STEPS do
            if edge[i] <= x then
                local a, b = edge[i - 1], edge[i]
                return (i - 1 + ((a - b) > 0 and (a - x) / (a - b) or 0)) / STEPS
            end
        end
        return 1
    end
end

-- =========================================================
-- What this client can do (asked once, on a picture nobody sees)
-- =========================================================
K.bend = { corners = false, gradient = false }
do
    local probe = K.tome:CreateTexture(nil, "BACKGROUND")
    probe:SetAlpha(0)
    if probe.SetVertexOffset then
        local ok = pcall(probe.SetVertexOffset, probe, 1, 0, 0)
        K.bend.corners = ok and true or false
    end
    -- a gradient is two colors (the modern way), or eight numbers
    if probe.SetGradient and type(CreateColor) == "function" then
        local ok, c = pcall(CreateColor, 1, 1, 1, 1)
        if ok and type(c) == "table" and pcall(probe.SetGradient, probe, "HORIZONTAL", c, c) then
            K.bend.gradient = "colors"
        end
    end
    if not K.bend.gradient and probe.SetGradientAlpha then
        if pcall(probe.SetGradientAlpha, probe, "HORIZONTAL", 1, 1, 1, 1, 1, 1, 1, 1) then
            K.bend.gradient = "numbers"
        end
    end
    probe:Hide()
end

-- BEND where the setting asks for it and the client can; else FRAMES
-- (K.bend.failed: a bent page that threw an error is not tried again
-- this session, UI_BookMotion.lua)
function K.TurnMode()
    if ns.Get("bookTurn") == "BEND" and K.bend.corners and not K.bend.failed then return "BEND" end
    return "FRAMES"
end

-- Where a sheet turns, from the book's top left corner: the spine's x,
-- the page's top (down), a page's width and height. One page: its left
-- edge is the spine.
function K.TurnSpot()
    -- (1.0: on the thick book the page is where its paper lies on the
    -- ledger, K.Layout)
    local ts = K.turnSpot
    if ts then return ts[1], ts[2], ts[3], ts[4] end
    local tw, th = K.tome:GetWidth() or 800, K.tome:GetHeight() or 500
    local border = BT.pad.border
    if K.single then return border, border, tw - 2 * border, th - 2 * border end
    return tw / 2, border, tw / 2 - border, th - 2 * border
end

-- =========================================================
-- A sheet
-- =========================================================
local function NewColor()
    if type(CreateColor) == "function" then
        local ok, c = pcall(CreateColor, 1, 1, 1, 1)
        if ok and type(c) == "table" then return c end
    end
    return { r = 1, g = 1, b = 1, a = 1 }
end

-- A picture shaded from (r1, g1, b1, a1) on its left to the second
-- color on its right; without gradients, the one between them
local function Shade(tex, c1, c2, r1, g1, b1, a1, r2, g2, b2, a2)
    local how = K.bend.gradient
    if how == "colors" then
        c1.r, c1.g, c1.b, c1.a = r1, g1, b1, a1
        c2.r, c2.g, c2.b, c2.a = r2, g2, b2, a2
        tex:SetGradient("HORIZONTAL", c1, c2)
    elseif how == "numbers" then
        tex:SetGradientAlpha("HORIZONTAL", r1, g1, b1, a1, r2, g2, b2, a2)
    else
        tex:SetVertexColor((r1 + r2) / 2, (g1 + g2) / 2, (b1 + b2) / 2, (a1 + a2) / 2)
    end
end

-- (a strip that snaps to whole pixels would leave hair lines between
-- itself and the next)
local function NoSnap(tex)
    if tex.SetSnapToPixelGrid then pcall(tex.SetSnapToPixelGrid, tex, false) end
    if tex.SetTexelSnappingBias then pcall(tex.SetTexelSnappingBias, tex, 0) end
end

local Sheet = {}
Sheet.__index = Sheet

function K.NewSheet()
    local tome = K.tome
    local s = setmetatable({}, Sheet)
    local f = CreateFrame("Frame", nil, tome)
    f:SetAllPoints(tome)
    f:SetFrameLevel((tome:GetFrameLevel() or 1) + 40)
    f:Hide()
    s.frame = f
    s.strips = {}
    for i = 1, N do
        local t = f:CreateTexture(nil, "ARTWORK", nil, i - 9)
        NoSnap(t)
        t.c1, t.c2 = NewColor(), NewColor()
        s.strips[i] = t
    end
    s.shadows = {}
    for side = 1, 2 do
        local body = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        body:SetTexture(UI.SOLID_TEX)
        local pen = f:CreateTexture(nil, "BACKGROUND", nil, 2)
        pen:SetTexture(B.Art("shade"))
        pen:SetVertexColor(0, 0, 0, 1)
        s.shadows[side] = { body = body, pen = pen, c1 = NewColor(), c2 = NewColor() }
    end
    -- the drawn sheet (its picture is asked for when first needed)
    s.drawn = f:CreateTexture(nil, "ARTWORK", nil, 7)
    s.drawn:Hide()
    return s
end

-- Dresses the sheet for a turn: its paper in the page style's tone, and
-- the way it is drawn
function Sheet:Dress()
    local style = K.Style()
    -- (1.0: the ledger's paper is drawn as painted)
    local tone = BT.ledger and 1 or (style.tone or 1)
    self.tone = self.tone or {}
    self.tone[1], self.tone[2], self.tone[3] = tone, tone * 0.97, tone * 0.92
    self.mode = K.TurnMode()
    local bend = self.mode == "BEND"
    if bend then
        local file = K.SheetArt and K.SheetArt() or UI.BookArt(style.tex)
        if self.paper ~= file then
            self.paper = file
            for _, t in ipairs(self.strips) do t:SetTexture(file) end
        end
    else
        if not self.drawnSet then
            self.drawnSet = true
            self.drawn:SetTexture(UI.BookArt(TT.frames.tex))
        end
        self.drawn:SetVertexColor(self.tone[1], self.tone[2], self.tone[3])
    end
    for _, t in ipairs(self.strips) do t:SetShown(bend) end
    for _, sh in ipairs(self.shadows) do
        sh.body:SetShown(bend)
        sh.pen:SetShown(bend)
    end
    self.drawn:SetShown(not bend)
end

-- The sheet at the moment t, at `alpha`. back: a page turning back (it
-- comes from the left page). lead: 1 its bottom corner leads (as when
-- turned from the arrow under the page), -1 its top corner (a page
-- taken by the upper part of its edge); the drawn frames always lead
-- with the bottom.
function Sheet:Set(t, back, alpha, lead)
    t = math.max(0, math.min(1, t))
    self.t, self.back = t, back and true or false
    self.frame:SetAlpha(alpha or 1)
    if self.mode == "BEND" then self:Bend(t, back, lead or 1) else self:Frame(t, back) end
    self.frame:Show()
    self.steps = (self.steps or 0) + 1
end

function Sheet:Hide()
    self.frame:Hide()
end

-- BEND: the strips and the two shadows. The sheet is turned by a
-- corner: the corner that leads is a little further on than the other
-- (TT.skew, most in the middle of the turn), so its edges slant. The
-- strips stand where the middle of the sheet is, and their corners are
-- moved from there to the leading and the trailing side (and up, for
-- the lift); a client that moves no corners still sees the bend.
function Sheet:Bend(t, back, lead)
    local tome = K.tome
    local spine, top, W, H = K.TurnSpot()
    local skew = TT.skew * math.sin(math.pi * t) * lead
    local m = K.BendModel(t, self.m)
    -- the sheet along its top edge and along its bottom edge
    local mt = K.BendModel(math.max(0, math.min(1, t - skew)), self.mt)
    local mb = K.BendModel(math.max(0, math.min(1, t + skew)), self.mb)
    self.m, self.mt, self.mb = m, mt, mb
    local sgn = back and -1 or 1
    local up, low = H * (TT.tilt + TT.grow), H * (TT.tilt - TT.grow)
    local r, g, b = self.tone[1], self.tone[2], self.tone[3]
    local corners = K.bend.corners
    for i = 1, N do
        local tex = self.strips[i]
        local a, c = i - 1, i
        local ua, uc = a / N, c / N
        -- (always laid out left to right: a strip seen from its back is
        -- the same strip with its sides changed over)
        if sgn * m.x[a] > sgn * m.x[c] then a, c, ua, uc = c, a, uc, ua end
        local xa, xc = spine + sgn * m.x[a] * W, spine + sgn * m.x[c] * W
        tex:SetPoint("TOPLEFT", tome, "TOPLEFT", xa - 0.35, -top)
        tex:SetPoint("BOTTOMRIGHT", tome, "TOPLEFT", xc + 0.35, -(top + H))
        if corners then
            tex:SetVertexOffset(1, sgn * (mt.x[a] - m.x[a]) * W, mt.z[a] * up)
            tex:SetVertexOffset(2, sgn * (mb.x[a] - m.x[a]) * W, mb.z[a] * low)
            tex:SetVertexOffset(3, sgn * (mt.x[c] - m.x[c]) * W, mt.z[c] * up)
            tex:SetVertexOffset(4, sgn * (mb.x[c] - m.x[c]) * W, mb.z[c] * low)
        end
        -- the paper as it lies on a page: its spine side is the
        -- picture's right
        if K.SheetU then tex:SetTexCoord(K.SheetU(ua), K.SheetU(uc), 0, 1) else tex:SetTexCoord(1 - ua, 1 - uc, 0, 1) end
        local sa, sc = m.s[a], m.s[c]
        Shade(tex, tex.c1, tex.c2, r * sa, g * sa, b * sa, 1, r * sc, g * sc, b * sc, 1)
    end
    -- the shadows on the pages under it, never past a page's outer edge
    for side = 1, 2 do
        local sh, d = self.shadows[side], m.shadow[side]
        local dir = (side == 1 and 1 or -1) * sgn
        if d.alpha < 0.004 or (K.single and dir < 0) then
            sh.body:Hide()
            sh.pen:Hide()
        else
            local x0, x1 = spine, spine + dir * d.far * W
            local reach = math.min(d.reach, math.max(0, 1 - d.far))
            local x2 = x1 + dir * reach * W
            local near = d.alpha * TT.shadow.near
            -- (its far edge slants with the sheet's)
            local dt = corners and dir * (math.min(1, mt.shadow[side].far) - d.far) * W or 0
            local db = corners and dir * (math.min(1, mb.shadow[side].far) - d.far) * W or 0
            sh.body:Show()
            sh.body:SetPoint("TOPLEFT", tome, "TOPLEFT", math.min(x0, x1), -top)
            sh.body:SetPoint("BOTTOMRIGHT", tome, "TOPLEFT", math.max(x0, x1), -(top + H))
            if dir > 0 then
                Shade(sh.body, sh.c1, sh.c2, 0, 0, 0, near, 0, 0, 0, d.alpha)
            else
                Shade(sh.body, sh.c1, sh.c2, 0, 0, 0, d.alpha, 0, 0, 0, near)
            end
            if corners then
                -- the far edge is the picture's right (1, 2: left corners; 3, 4: right)
                sh.body:SetVertexOffset(1, dir > 0 and 0 or dt, 0)
                sh.body:SetVertexOffset(2, dir > 0 and 0 or db, 0)
                sh.body:SetVertexOffset(3, dir > 0 and dt or 0, 0)
                sh.body:SetVertexOffset(4, dir > 0 and db or 0, 0)
            end
            if reach * W < 1 then
                sh.pen:Hide()
            else
                sh.pen:Show()
                sh.pen:SetPoint("TOPLEFT", tome, "TOPLEFT", math.min(x1, x2), -top)
                sh.pen:SetPoint("BOTTOMRIGHT", tome, "TOPLEFT", math.max(x1, x2), -(top + H))
                -- (the picture fades from its left; cut short at a page's edge)
                local part = d.reach > 0 and reach / d.reach or 1
                if dir > 0 then sh.pen:SetTexCoord(0, part, 0, 1) else sh.pen:SetTexCoord(part, 0, 0, 1) end
                sh.pen:SetAlpha(math.min(1, d.alpha / 0.78))
                if corners then
                    sh.pen:SetVertexOffset(1, dt, 0)
                    sh.pen:SetVertexOffset(2, db, 0)
                    sh.pen:SetVertexOffset(3, dt, 0)
                    sh.pen:SetVertexOffset(4, db, 0)
                end
            end
        end
    end
end

-- FRAMES: the cell of the moment t. A cell is the whole spread and the
-- room above it; one page shows the right half of it.
function Sheet:Frame(t, back)
    local tome = K.tome
    local F = TT.frames
    local spine, top, W, H = K.TurnSpot()
    local k = math.max(0, math.min(F.count - 1, math.floor(t * F.count)))
    local col, row = k % F.cols, math.floor(k / F.cols)
    -- (half a point in from the cell's sides, so its neighbours never
    -- bleed in)
    local px, py = 0.5 / (F.cols * F.cell[1]), 0.5 / (F.rows * F.cell[2])
    local u0, u1 = col / F.cols + px, (col + 1) / F.cols - px
    local v0, v1 = row / F.rows + py, (row + 1) / F.rows - py
    local d = self.drawn
    d:SetPoint("TOPLEFT", tome, "TOPLEFT", K.single and spine or (spine - W), -(top - F.top * H))
    d:SetPoint("BOTTOMRIGHT", tome, "TOPLEFT", spine + W, -(top + H))
    if K.single then
        d:SetTexCoord((u0 + u1) / 2, u1, v0, v1)
    elseif back then
        d:SetTexCoord(u1, u0, v0, v1)
    else
        d:SetTexCoord(u0, u1, v0, v1)
    end
    self.cell = k
end

-- What the debug log says about the turning page, once a session
function K.TurnSaid()
    local mode = K.TurnMode()
    if mode == "BEND" then
        return string.format("bent live (%d strips, shading: %s)", N, K.bend.gradient or "one shade a strip")
    end
    return string.format("drawn frames (%d)%s", TT.frames.count,
        (K.bend.failed and ", the bent page failed on this client")
        or (not K.bend.corners and ", this client can't move a picture's corners") or "")
end
