local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The way map, the map layer (0.8.1, the living map): the old page, our
-- ink drawing of the floor or zone on it, the gold corners, the ribbon
-- with the name, the north pointer, and on top the way itself: the
-- quill's line in pieces, wax seals for places, gold medallions for
-- bosses, small marks and the moments written out.
--
--  * The drawing and the line live on one canvas whose scale is the zoom
--    (and the fit of the window's size): a zoom or a resize is one scale
--    change, never a re-placing of every piece.
--  * Seals, medallions, marks and written moments are pins: they keep
--    their size, on a layer of their own that moves with the canvas.
--  * Everything comes from pools: nothing is created during a replay.
--  * The wheel zooms at the cursor, a drag moves the map and glides to a
--    stop, a double click zooms in. Mp.StepView(dt) eases the view.
-- =========================================================
local Mp = UI.wayMap or {}
UI.wayMap = Mp

local A = ns.wayAtlas
local floor, min, max, abs, exp = math.floor, math.min, math.max, math.abs, math.exp

local BASE_W, BASE_H = 860, 575       -- the canvas at zoom 1 in the full window
Mp.BASE_W, Mp.BASE_H = BASE_W, BASE_H
Mp.EDGE = 0.022                        -- the page's ruled border, as a share of its width
Mp.ZOOM_MAX = 3     -- 1.0: the floors are drawn at 1536 px, sharp up to 3x (0.8.3: 2.5, blurry closer)
Mp.ZOOM_GROW = 0.5  -- 1.0: zoomed in, the pieces grow half as fast as the drawing
Mp.INK = { 0.50, 0.13, 0.09 }          -- the quill's red-brown
Mp.PENCIL = { 0.36, 0.30, 0.25 }
-- the way's width in px at full scale (1.0, the author: the crossing roads read
-- as a tangle; a finer pen, 3.4 before)
Mp.LINE_W = 2.6
Mp.STROKE = A.FOLDER .. "kit/stroke.png"
Mp.SWEEP = A.FOLDER .. "kit/sweep.png"
Mp.GLOW = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Scene\\glow.png"
local TEXT = { 0.16, 0.10, 0.05 }
local MUTED = { 0.40, 0.30, 0.20 }

Mp.pool = { lines = {}, seals = {}, medals = {}, marks = {}, notes = {}, stamps = {} }
local pool = Mp.pool

local function Tile(tex, sheet, name)
    local file, l, r, t, b = A.Tile(sheet, name)
    if not file then return false end
    tex:SetTexture(file)
    tex:SetTexCoord(l, r, t, b)
    return true
end
Mp.Tile = Tile

local function Text(parent, kind, size, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontNormal")
    UI.BookFont(fs, kind or "body", size or 12)
    fs:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    fs:SetJustifyH("LEFT")
    return fs
end
Mp.Text = Text

-- =========================================================
-- The stage
-- =========================================================
function Mp.MakeStage(parent)
    local stage = CreateFrame("Frame", nil, parent)
    Mp.stage = stage
    stage.rpcNoInk = true   -- the map keeps its own inks (a seal's number is cream on wax)
    stage.paper = stage:CreateTexture(nil, "BACKGROUND")
    stage.paper:SetAllPoints(stage)
    stage.paper:SetTexture(A.FOLDER .. A.kit.page)

    local clip = CreateFrame("Frame", nil, stage)
    Mp.clip = clip
    if clip.SetClipsChildren then pcall(clip.SetClipsChildren, clip, true) end
    local canvas = CreateFrame("Frame", nil, clip)
    Mp.canvas = canvas
    canvas:SetSize(BASE_W, BASE_H)
    canvas.wash = canvas:CreateTexture(nil, "BACKGROUND", nil, -6)
    canvas.wash:SetAllPoints(canvas)
    canvas.art = canvas:CreateTexture(nil, "BACKGROUND", nil, -4)
    canvas.art:SetAllPoints(canvas)
    canvas.margin = { canvas:CreateTexture(nil, "BORDER"), canvas:CreateTexture(nil, "BORDER") }
    -- the pencil end of the piece being written
    canvas.rest = Mp.NewLine()
    if canvas.CreateMaskTexture then
        local ok, mask = pcall(canvas.CreateMaskTexture, canvas)
        if ok and mask then
            pcall(mask.SetTexture, mask, Mp.SWEEP, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            canvas.mask = mask
        end
    end

    local pins = CreateFrame("Frame", nil, clip)
    Mp.pins = pins
    pins:SetFrameLevel((canvas:GetFrameLevel() or 1) + 4)
    -- the quill, and the party walking with it
    Mp.quill = pins:CreateTexture(nil, "OVERLAY", nil, 6)
    Tile(Mp.quill, "marks", "quill")
    Mp.quill:SetSize(44, 44)
    Mp.quill:Hide()

    -- what stays still over the map: ribbon, north pointer, corner glints
    local over = CreateFrame("Frame", nil, stage)
    Mp.over = over
    over:SetAllPoints(stage)
    over:SetFrameLevel((canvas:GetFrameLevel() or 1) + 8)
    local rb = CreateFrame("Button", nil, over)
    Mp.ribbon = rb
    rb.tex = rb:CreateTexture(nil, "ARTWORK")
    rb.tex:SetAllPoints(rb)
    rb.tex:SetTexture(A.FOLDER .. A.kit.ribbon)
    rb.text = Text(rb, "title", 17)
    rb.text:SetPoint("CENTER", 0, 1)
    rb.text:SetJustifyH("CENTER")
    rb.text:SetWordWrap(false)
    over.north = over:CreateTexture(nil, "ARTWORK")
    over.north:SetTexture(A.FOLDER .. A.kit.north)
    -- (0.8.3 test: the pale gold needle read as a stray line; in ink)
    over.north:SetVertexColor(0.45, 0.32, 0.20, 1)
    -- (0.8.2: no brass corners on the page, so no corner glints)
    over.glints = {}
    for i = 1, 0 do
        local g = over:CreateTexture(nil, "OVERLAY")
        g:SetTexture(A.FOLDER .. A.kit.corner)
        if g.SetBlendMode then g:SetBlendMode("ADD") end
        local right, bottom = (i == 2 or i == 4), i > 2
        g:SetTexCoord(right and 1 or 0, right and 0 or 1, bottom and 1 or 0, bottom and 0 or 1)
        g:SetPoint((bottom and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT"))
        g:SetAlpha(0)
        over.glints[i] = g
    end
    Mp.note = Text(over, "italic", 15)
    Mp.note:SetPoint("CENTER", 0, -10)
    Mp.note:SetJustifyH("CENTER")
    Mp.note:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    -- 0.8.2: the small map says a click makes it large
    Mp.clickHint = Text(over, "italic", 12)
    Mp.clickHint:SetPoint("BOTTOM", 0, 14)
    Mp.clickHint:SetJustifyH("CENTER")
    Mp.clickHint:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    Mp.clickHint:SetText("click the map to see it large")
    Mp.clickHint:Hide()
    -- (0.8.3 test: on a slip of paper, not written over the drawing)
    local slip = over:CreateTexture(nil, "BORDER")
    slip:SetColorTexture(0.94, 0.88, 0.74, 0.92)
    slip:SetPoint("TOPLEFT", Mp.clickHint, "TOPLEFT", -8, 4)
    slip:SetPoint("BOTTOMRIGHT", Mp.clickHint, "BOTTOMRIGHT", 8, -4)
    slip:Hide()
    function Mp.ShowClickHint(on)
        -- (only the small map: the large one is already large)
        on = on and Mp.small and not Mp.host and not (Mp.L and Mp.L.size == "full") and true or false
        Mp.clickHint:SetShown(on)
        slip:SetShown(on)
    end
    stage:SetScript("OnEnter", function() Mp.ShowClickHint(true) end)
    stage:SetScript("OnLeave", function(self) if not self:IsMouseOver() then Mp.ShowClickHint(false) end end)

    -- the mouse: wheel, drag, double click
    stage:EnableMouse(true)
    stage:EnableMouseWheel(true)
    stage:SetScript("OnMouseWheel", function(_, delta) Mp.ZoomAt(delta > 0 and 1.3 or 1 / 1.3) end)
    stage:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not GetCursorPosition then return end
        local cx, cy = GetCursorPosition()
        local v = Mp.view
        self.drag = { cx = cx, cy = cy, ox = v.ox, oy = v.oy, lx = cx, ly = cy, vx = 0, vy = 0, moved = 0 }
        if Mp.HideZoomNote then Mp.HideZoomNote() end
        v.anchor, v.vx, v.vy = nil, 0, 0
        v.tox, v.toy, v.tz = nil, nil, v.z
        Mp.following = false
        Mp.Wake()
    end)
    stage:SetScript("OnMouseUp", function(self)
        local d = self.drag
        self.drag = nil
        if not d then return end
        local v = Mp.view
        if d.moved < 4 and Mp.small and Mp.host then
            -- (1.0.1: inside the short tale it stays where it is)
        elseif d.moved < 4 and Mp.small then
            -- 0.8.2: a click on the small map makes it large
            Mp.ShowClickHint(false)
            Mp.SetSize("full")
        elseif d.moved < 4 then
            -- two quick clicks on one spot zoom in
            local now = GetTime()
            if self.lastClick and now - self.lastClick < 0.35 then
                self.lastClick = nil
                Mp.ZoomAt(1.8)
            else
                self.lastClick = now
            end
        else
            v.vx, v.vy = d.vx, d.vy
        end
        Mp.Wake()
    end)
    return stage
end

-- How large the pieces stand: smaller on the small map, and by "Piece
-- size" (Options > Map, 0.8.3)
Mp.PIECE_SIZES = { SMALL = 0.8, NORMAL = 1, LARGE = 1.25 }
function Mp.PinScale()
    return (Mp.stageSmall and 0.72 or 1) * (Mp.PIECE_SIZES[ns.Get("mapPieceSize")] or 1)
end

-- The stage's size on screen: the canvas is scaled to fit it
function Mp.SizeStage(w, h, small)
    local stage, clip = Mp.stage, Mp.clip
    stage:SetSize(w, h)
    local e = floor(w * Mp.EDGE + 0.5)
    clip:ClearAllPoints()
    clip:SetPoint("TOPLEFT", stage, "TOPLEFT", e, -e)
    clip:SetPoint("BOTTOMRIGHT", stage, "BOTTOMRIGHT", -e, e)
    local oldW, oldH = Mp.cw, Mp.ch
    Mp.cw, Mp.ch = max(1, w - 2 * e), max(1, h - 2 * e)
    -- 0.8.3: growing or shrinking keeps the same part of the drawing in view
    if oldW and oldH then
        local v, kx, ky = Mp.view, Mp.cw / oldW, Mp.ch / oldH
        v.ox, v.oy = v.ox * kx, v.oy * ky
        if v.tox then v.tox, v.toy = v.tox * kx, (v.toy or v.oy) * ky end
        if v.anchor then v.anchor.px, v.anchor.py = v.anchor.px * kx, v.anchor.py * ky end
    end
    Mp.unit = Mp.cw / BASE_W
    Mp.stageSmall = small and true or false
    Mp.pinScale = Mp.PinScale()
    Mp.FitRibbon()
    Mp.PlaceRibbon()
    local over = Mp.over
    over.north:SetSize(small and 11 or 18, small and 44 or 72)
    over.north:ClearAllPoints()
    over.north:SetPoint("BOTTOMRIGHT", stage, "BOTTOMRIGHT", -e - (small and 10 or 20), e + (small and 8 or 14))
    for _, g in ipairs(over.glints) do g:SetSize(w * 0.125, w * 0.125) end
    Mp.note:SetWidth(w * 0.7)
    Mp.ApplyView(true)
end

-- =========================================================
-- Pools
-- =========================================================
function Mp.NewLine()
    local canvas = Mp.canvas
    local l
    if canvas.CreateLine then
        l = canvas:CreateLine(nil, "ARTWORK", nil, 2)
        l:SetTexture(Mp.STROKE)
    else
        l = canvas:CreateTexture(nil, "ARTWORK", nil, 2)
        l:SetTexture(UI.SOLID_TEX)
        l.dot = true
    end
    l:Hide()
    return l
end

local function Tip(self)
    Mp.hover = self.data
    if self.data and self.data.item and UI.ItemTip then
        -- (1.0.1: the item alone, never the comparison with what you wear)
        local extra = {}
        for _, l in ipairs(self.tipLines or {}) do extra[#extra + 1] = l end
        if self.more then extra[#extra + 1] = Mp.MoreLine(self.more) end
        if UI.ItemTip(self, "ANCHOR_RIGHT", "item:" .. self.data.item, extra) then return end
    end
    local lines = {}
    for i, l in ipairs(self.tipLines or {}) do lines[i] = (i == 1 and "|cff8f9ba8" .. l .. "|r") or l end
    if self.more then lines[#lines + 1] = Mp.MoreLine(self.more) end
    UI.Tooltip(self, "|cffffd100" .. tostring(self.tipTitle or "") .. "|r", unpack(lines))
    if self.data and Mp.OnPinHover then Mp.OnPinHover(self.data, true) end
end
local function TipOff(self)
    Mp.hover = nil
    UI.HideTooltip()
    if self.data and Mp.OnPinHover then Mp.OnPinHover(self.data, false) end
end

-- 1.0: a stop's number beside its piece, in an ink ring (the same number
-- as in "Places, in order")
local function StopTag(p, n)
    if not n then
        if p.stopTag then p.stopTag:Hide() end
        return
    end
    local t = p.stopTag
    if not t then
        t = CreateFrame("Frame", nil, p)
        t:SetSize(16, 16)
        t.ring = t:CreateTexture(nil, "ARTWORK")
        t.ring:SetAllPoints(t)
        Tile(t.ring, "marks", "ring")
        t.ring:SetVertexColor(0.25, 0.15, 0.08)
        t.num = Text(t, "body", 10)
        t.num:SetPoint("CENTER", 0, 0)
        t.num:SetJustifyH("CENTER")
        -- (1.0, the author: the numbers said nothing under the mouse) it shows
        -- its piece's own note
        t:EnableMouse(true)
        t:SetScript("OnEnter", function(self) local owner = self:GetParent() if owner and owner:GetScript("OnEnter") then owner:GetScript("OnEnter")(owner) end end)
        t:SetScript("OnLeave", function(self) local owner = self:GetParent() if owner and owner:GetScript("OnLeave") then owner:GetScript("OnLeave")(owner) end end)
        p.stopTag = t
    end
    t:ClearAllPoints()
    t:SetPoint("RIGHT", p, "LEFT", 2, -4)
    t.num:SetText(tostring(n))
    t:Show()
end
Mp.StopTag = StopTag

local function Pin(kind, i)
    local p = pool[kind][i]
    if p then return p end
    p = CreateFrame("Button", nil, Mp.pins)
    p.kind = kind
    p.tex = p:CreateTexture(nil, "ARTWORK")
    p.tex:SetPoint("CENTER")
    p:SetScript("OnEnter", Tip)
    p:SetScript("OnLeave", TipOff)
    -- 1.0: a double click on a piece flies the map to it
    p:SetScript("OnDoubleClick", function(self)
        local m = self.data
        if not m or Mp.small then return end
        local r = 0.08
        Mp.ShowBox(m.x - r, m.y - r, m.x + r, m.y + r, 2.4)
    end)
    if kind == "seals" then
        Tile(p.tex, "marks", "campfire")
        p.ring = p:CreateTexture(nil, "BACKGROUND")
        Tile(p.ring, "marks", "ring")
        p.ring:SetPoint("CENTER")
        p.ring:SetAlpha(0)
        p.glow = p:CreateTexture(nil, "BACKGROUND", nil, -1)
        p.glow:SetTexture(Mp.GLOW)
        p.glow:SetPoint("CENTER")
        p.glow:SetVertexColor(1, 0.80, 0.30)
        p.glow:Hide()
        p.num = Text(p, "body", 11)
        p.num:SetPoint("CENTER", 0, 0)
        p.num:SetJustifyH("CENTER")
        p.num:SetTextColor(1, 0.93, 0.80)
        p.base = 26
    elseif kind == "medals" then
        Tile(p.tex, "marks", "medallion")
        p.emblem = p:CreateTexture(nil, "OVERLAY")
        p.emblem:SetPoint("CENTER")
        p.crack = p:CreateTexture(nil, "OVERLAY", nil, 2)
        Tile(p.crack, "marks", "crack")
        p.crack:SetPoint("CENTER")
        p.glint = p:CreateTexture(nil, "OVERLAY", nil, 3)
        p.glint:SetTexture(Mp.GLOW)
        if p.glint.SetBlendMode then p.glint:SetBlendMode("ADD") end
        p.glint:SetVertexColor(1, 0.86, 0.45)
        p.glint:SetAlpha(0)
        p.glow = p:CreateTexture(nil, "BACKGROUND", nil, -1)
        p.glow:SetTexture(Mp.GLOW)
        p.glow:SetPoint("CENTER")
        p.glow:SetVertexColor(1, 0.80, 0.30)
        p.glow:Hide()
        p.base = 38
    else
        p.splash = p:CreateTexture(nil, "BACKGROUND")
        Tile(p.splash, "marks", "splash")
        p.splash:SetPoint("CENTER")
        p.splash:SetAlpha(0)
        p.base = 18
    end
    pool[kind][i] = p
    return p
end

-- A pin drawn at a share of its size (a seal being pressed, a place lifted)
function Mp.PinSize(p, k, squash)
    local s = (p.size or p.base) * (k or 1)
    p.tex:SetSize(s, s * (squash or 1))
    if p.emblem then p.emblem:SetSize(s * 0.46, s * 0.46) p.crack:SetSize(s * 0.8, s * 0.8) p.glint:SetSize(s * 0.5, s * 1.1) end
    if p.glow then p.glow:SetSize(s * 1.9, s * 1.9) end
end

local NOTE_W, NOTE_H = 182, 40   -- a written moment's box

local function Note(i)
    local n = pool.notes[i]
    if n then return n end
    n = CreateFrame("Frame", nil, Mp.pins)
    n:SetSize(NOTE_W, NOTE_H)
    n.words = Text(n, "italic", 14)
    n.words:SetPoint("TOPLEFT", 0, 0)
    n.words:SetWidth(NOTE_W)
    n.words:SetWordWrap(true)
    if n.words.SetMaxLines then n.words:SetMaxLines(2) end
    n.sub = Text(n, "italic", 11)
    n.sub:SetPoint("TOPLEFT", n.words, "BOTTOMLEFT", 0, -1)
    n.sub:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    n.line = Mp.pins.CreateLine and Mp.pins:CreateLine(nil, "ARTWORK") or Mp.pins:CreateTexture(nil, "ARTWORK")
    n.line:SetColorTexture(TEXT[1], TEXT[2], TEXT[3], 0.55)
    if n.line.SetThickness then n.line:SetThickness(1) end
    n.leaf = Mp.pins:CreateTexture(nil, "ARTWORK", nil, 1)
    Tile(n.leaf, "marks", "leaf")
    n.leaf:SetSize(22, 22)
    pool.notes[i] = n
    return n
end

-- A written moment's leaf-ended line, drawn out to a share u of its way
function Mp.NoteLine(n, u)
    local m = n.data
    if not (m and n.line.SetStartPoint) then return end
    u = max(0.02, min(1, u or 1))
    local s = (Mp.unit or 1) * (Mp.view.z or 1)
    local x0, y0 = m.x * BASE_W * s + (m.dx or 0), m.y * BASE_H * s + (m.dy or 0)
    local x1, y1 = x0 + n.ox * u, y0 + n.oy * u
    n.line:SetStartPoint("TOPLEFT", Mp.pins, x0, -y0)
    n.line:SetEndPoint("TOPLEFT", Mp.pins, x1, -y1)
    n.leaf:ClearAllPoints()
    n.leaf:SetPoint("CENTER", Mp.pins, "TOPLEFT", x1, -y1)
end

-- =========================================================
-- The view: zoom and place, eased
-- =========================================================
Mp.view = { z = 1, ox = 0, oy = 0, tz = 1, vx = 0, vy = 0 }

local function Clamp(v, z)
    v.ox = max(Mp.cw - Mp.cw * z, min(0, v.ox))
    v.oy = max(Mp.ch - Mp.ch * z, min(0, v.oy))
end

-- Puts the canvas and the pins where the view says (pins: also when the
-- zoom changed)
function Mp.ApplyView(force)
    local v, canvas, pins = Mp.view, Mp.canvas, Mp.pins
    if not (canvas and Mp.cw) then return end
    Clamp(v, v.z)
    local s = Mp.unit * v.z
    canvas:SetScale(max(0.01, s))
    canvas:ClearAllPoints()
    canvas:SetPoint("TOPLEFT", Mp.clip, "TOPLEFT", v.ox / s, -v.oy / s)
    pins:ClearAllPoints()
    pins:SetPoint("TOPLEFT", Mp.clip, "TOPLEFT", v.ox, -v.oy)
    pins:SetSize(Mp.cw, Mp.ch)
    if force or s ~= Mp.pinnedAt or Mp.pinScale ~= Mp.pinnedScale then
        Mp.pinnedAt, Mp.pinnedScale = s, Mp.pinScale
        Mp.PlacePins()
    end
end

-- How much larger the pieces stand at this zoom (1 at no zoom)
function Mp.ZoomGrow()
    return 1 + ((Mp.view and Mp.view.z or 1) - 1) * Mp.ZOOM_GROW
end

function Mp.PlacePins()
    local tab = Mp.tab
    if not tab then return end
    local s = Mp.unit * Mp.view.z
    local k = (Mp.pinScale or 1) * Mp.ZoomGrow()
    for _, list in ipairs({ tab.seals, tab.medals, tab.marks }) do
        for _, m in ipairs(list) do
            local p = m.pin
            if p then
                p:ClearAllPoints()
                p:SetPoint("CENTER", Mp.pins, "TOPLEFT", m.x * BASE_W * s + (m.dx or 0) * k, -(m.y * BASE_H * s + (m.dy or 0) * k) + (p.rise or 0) * k)
                p.size = p.base0 * k
                p:SetSize(p.size, p.size)
                if not p.busy then Mp.PinSize(p, p.lift and 1.25 or 1) end
            end
        end
    end
    for _, m in ipairs(tab.notes) do
        local n = m.note
        if n then
            local x, y = m.x * BASE_W * s + (m.dx or 0), m.y * BASE_H * s + (m.dy or 0)
            n:ClearAllPoints()
            n:SetPoint(n.ox < 0 and "RIGHT" or "LEFT", Mp.pins, "TOPLEFT", x + n.ox + (n.ox < 0 and -12 or 12), -(y + n.oy))
            if not n.busy then Mp.NoteLine(n, 1) end
        end
    end
    if Mp.PlaceQuill then Mp.PlaceQuill() end
    if Mp.tab.shownT and Mp.ShowParty then Mp.ShowParty(Mp.T) Mp.Crowd() end
end

-- Where the cursor is on the clip (px from its top left), or its middle
local function CursorOnClip()
    local clip = Mp.clip
    local s = clip:GetEffectiveScale()
    local left, top = clip:GetLeft(), clip:GetTop()
    if GetCursorPosition and left and top and s and s > 0 then
        local cx, cy = GetCursorPosition()
        return max(0, min(Mp.cw, cx / s - left)), max(0, min(Mp.ch, top - cy / s))
    end
    return Mp.cw / 2, Mp.ch / 2
end

-- Zoom by a factor toward the cursor (or the middle: the brass + and -);
-- the spot under it stays under it
function Mp.ZoomAt(by, middle)
    local v = Mp.view
    local tz = max(1, min(Mp.ZOOM_MAX, (v.tz or v.z) * by))
    local px, py = CursorOnClip()
    if middle then px, py = Mp.cw / 2, Mp.ch / 2 end
    if Mp.HideZoomNote then Mp.HideZoomNote() end
    v.anchor = { px = px, py = py, fx = (px - v.ox) / (Mp.cw * v.z), fy = (py - v.oy) / (Mp.ch * v.z) }
    v.tz, v.tox, v.toy, v.vx, v.vy = tz, nil, nil, 0, 0
    Mp.following = false
    if not UI.motion.On() then
        v.z = tz
        v.ox, v.oy = px - v.anchor.fx * Mp.cw * tz, py - v.anchor.fy * Mp.ch * tz
        v.anchor = nil
        Mp.ApplyView()
        return
    end
    Mp.Wake()
end

-- Ease the view to show a box of the drawing (shares), no closer than `most`
function Mp.ShowBox(x0, y0, x1, y1, most, now)
    local v = Mp.view
    local z = max(1, min(most or 3, Mp.ZOOM_MAX, 0.62 / max(x1 - x0, (y1 - y0), 0.05)))
    v.tz = z
    v.tox = Mp.cw / 2 - (x0 + x1) / 2 * Mp.cw * z
    v.toy = Mp.ch / 2 - (y0 + y1) / 2 * Mp.ch * z
    v.tox = max(Mp.cw - Mp.cw * z, min(0, v.tox))
    v.toy = max(Mp.ch - Mp.ch * z, min(0, v.toy))
    v.anchor, v.vx, v.vy = nil, 0, 0
    if now or not UI.motion.On() then
        v.z, v.ox, v.oy, v.tox, v.toy = z, v.tox, v.toy, nil, nil
        Mp.ApplyView()
    else
        Mp.Wake()
    end
end

-- While zoomed in and playing, the view keeps the quill in its middle third
function Mp.Follow(x, y)
    local v = Mp.view
    if v.z <= 1.01 or Mp.stage.drag then return end
    local px, py = v.ox + x * Mp.cw * v.z, v.oy + y * Mp.ch * v.z
    local tox, toy = v.ox, v.oy
    if px < Mp.cw / 3 then tox = tox + (Mp.cw / 3 - px) elseif px > Mp.cw * 2 / 3 then tox = tox - (px - Mp.cw * 2 / 3) end
    if py < Mp.ch / 3 then toy = toy + (Mp.ch / 3 - py) elseif py > Mp.ch * 2 / 3 then toy = toy - (py - Mp.ch * 2 / 3) end
    if tox ~= v.ox or toy ~= v.oy then
        v.tox = max(Mp.cw - Mp.cw * v.z, min(0, tox))
        v.toy = max(Mp.ch - Mp.ch * v.z, min(0, toy))
        v.soft = true
    end
end

-- One frame of the view. Returns true while it still moves.
function Mp.StepView(dt)
    local v, stage = Mp.view, Mp.stage
    if not (stage and Mp.cw) then return false end
    local d = stage.drag
    if d then
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
            stage.drag = nil
            v.vx, v.vy = d.vx, d.vy
        else
            local s = stage:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            if s and s > 0 then
                v.ox, v.oy = d.ox + (cx - d.cx) / s, d.oy - (cy - d.cy) / s
                d.moved = max(d.moved, abs(cx - d.cx) + abs(cy - d.cy))
                if dt > 0 then
                    d.vx = d.vx * 0.6 + ((cx - d.lx) / s / dt) * 0.4
                    d.vy = d.vy * 0.6 - ((cy - d.ly) / s / dt) * 0.4
                end
                d.lx, d.ly = cx, cy
                Mp.ApplyView()
            end
            return true
        end
    end
    local moving = false
    local k = 1 - exp(-dt * (v.soft and 5 or 16))
    if abs((v.tz or v.z) - v.z) > 0.002 then
        v.z = v.z + (v.tz - v.z) * k
        moving = true
    elseif v.tz then
        v.z = v.tz
    end
    if v.anchor then
        v.ox, v.oy = v.anchor.px - v.anchor.fx * Mp.cw * v.z, v.anchor.py - v.anchor.fy * Mp.ch * v.z
        if not moving then v.anchor = nil end
    elseif v.tox then
        v.ox, v.oy = v.ox + (v.tox - v.ox) * k, v.oy + (v.toy - v.oy) * k
        if abs(v.tox - v.ox) + abs(v.toy - v.oy) < 0.5 and not moving then
            v.ox, v.oy, v.tox, v.toy, v.soft = v.tox, v.toy, nil, nil, nil
        else
            moving = true
        end
    elseif abs(v.vx) + abs(v.vy) > 8 then
        -- let go while moving: it glides a little and stops
        v.ox, v.oy = v.ox + v.vx * dt, v.oy + v.vy * dt
        local slow = exp(-dt * 6)
        v.vx, v.vy = v.vx * slow, v.vy * slow
        moving = true
    else
        v.vx, v.vy = 0, 0
    end
    Mp.ApplyView()
    return moving
end

-- =========================================================
-- A tab's drawing and its way
-- =========================================================
local function Hide(list)
    for _, o in ipairs(list) do o:Hide() end
end

-- 0.8.3: the ribbon fits its name. Its art is flat only in the middle
-- (RIBBON_FLAT of its width; the curls take the rest), and the name stays
-- on that. A long name first makes the ribbon wider (the large map: up to
-- RIBBON_GROW times its usual width; the small one: nearly the page's
-- width), then is set in smaller type, and only then cut short.
Mp.RIBBON_FLAT, Mp.RIBBON_GROW = 0.53, 1.15
function Mp.FitRibbon()
    local rb, small = Mp.ribbon, Mp.stageSmall
    local fs = rb.text
    local w = Mp.stage:GetWidth() or 860
    local base = min(w * (small and 0.64 or 0.46), small and 200 or 360)
    local most = small and max(base, w * 0.92) or base * Mp.RIBBON_GROW
    local size, least = small and 10 or 15, small and 8 or 12
    -- the name's width on one line, with a little air at each end
    local function Need()
        UI.BookFont(fs, "title", size)
        local ok, tw = pcall(fs.GetUnboundedStringWidth or fs.GetStringWidth, fs)
        return ((ok and tonumber(tw)) or 0) + size * 0.8
    end
    fs:SetWidth(0)
    local need = Need()
    local rw = max(base, min(most, need / Mp.RIBBON_FLAT))
    while need > rw * Mp.RIBBON_FLAT and size > least do
        size = size - 1
        need = Need()
    end
    rb:SetSize(rw, rw * 0.25)
    fs:SetWidth(rw * Mp.RIBBON_FLAT)
    Mp.ribbonFit = { w = rw, size = size, need = need, base = base }
    return rw, size
end

-- The ribbon with the name lies where the drawing leaves room: top
-- middle, else a top corner, else the bottom (the north pointer keeps
-- the bottom right)
Mp.RIBBON_AT = {
    { "TOP", 0.5, 0.09 }, { "TOPRIGHT", 0.76, 0.09 }, { "TOPLEFT", 0.24, 0.09 }, { "BOTTOM", 0.5, 0.91 }, { "BOTTOMLEFT", 0.24, 0.91 },
}
function Mp.PlaceRibbon(busy)
    local rb = Mp.ribbon
    if busy then
        local best, bn
        for _, c in ipairs(Mp.RIBBON_AT) do
            local n = 0
            for _, p in ipairs(busy) do
                if abs(p.x - c[2]) < 0.23 and abs(p.y - c[3]) < 0.085 then n = n + 1 end
            end
            if not bn or n < bn then best, bn = c, n end
            if n == 0 then break end
        end
        Mp.ribbonAt = best
    end
    local c = Mp.ribbonAt or Mp.RIBBON_AT[1]
    local e = (Mp.stage:GetWidth() or 860) * Mp.EDGE
    rb:ClearAllPoints()
    local left, right = c[1]:find("LEFT"), c[1]:find("RIGHT")
    rb:SetPoint(c[1], Mp.stage, c[1], left and (e + 26) or right and -(e + 26) or 0, c[1]:find("TOP") and -e * 0.5 or e * 0.5)
    return c
end

-- Margin drawings go in corners nothing else uses
local function Margins(tab, busy)
    local canvas = Mp.canvas
    for _, t in ipairs(canvas.margin) do t:Hide() end
    -- 0.8.2: no drawings in the margins (the spider and the rest read as
    -- clutter); the page stays plain
    if not Mp.MARGIN_DRAWINGS then return end
    local names = (tab.kind == "zone") and { "serpent", "ship" } or (tab.kind == "floor") and { "spider", "mushrooms" } or { "vine", "blot" }
    -- left bottom, right top, left top (the ribbon and the north pointer keep theirs)
    local corners = { { 0.04, 0.72, 0.20, 0.96 }, { 0.80, 0.14, 0.96, 0.38 }, { 0.04, 0.14, 0.20, 0.38 } }
    local used = 0
    for _, c in ipairs(corners) do
        local free = true
        for _, p in ipairs(busy) do
            if p.x > c[1] - 0.05 and p.x < c[3] + 0.05 and p.y > c[2] - 0.06 and p.y < c[4] + 0.06 then free = false break end
        end
        if free and used < 2 then
            used = used + 1
            local t = canvas.margin[used]
            if Tile(t, "margin", names[used]) then
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", canvas, "TOPLEFT", c[1] * BASE_W, -c[2] * BASE_H)
                t:SetSize((c[3] - c[1]) * BASE_W, (c[3] - c[1]) * BASE_W)
                t:SetAlpha(0.75)
                t:Show()
            end
        end
    end
end

-- Where a written moment goes: beside its mark, on the side with room
-- 0.8.2: a written moment goes where it covers the least: not over the
-- quill's line, a seal, a medallion, a mark or another moment, and not
-- off the page. Its box is NOTE_W x NOTE_H, beside the end of its line.
local function NoteBox(m, o)
    local x0 = m.x + (o[1] + (o[1] < 0 and -12 - NOTE_W or 12)) / BASE_W
    local y0 = m.y + (o[2] - NOTE_H / 2) / BASE_H
    return x0, y0, x0 + NOTE_W / BASE_W, y0 + NOTE_H / BASE_H
end
Mp.NoteBox = NoteBox
local NOTE_SPOTS = { { 46, -34 }, { -46, -34 }, { 46, 38 }, { -46, 38 }, { 70, 0 }, { -70, 0 },
    { 40, -70 }, { -40, -70 }, { 40, 74 }, { -40, 74 }, { 110, -20 }, { -110, -20 }, { 110, 30 }, { -110, 30 } }
local function PlaceNote(m, taken, tab)
    local best, bs
    local pad = 6 / BASE_W
    for i, o in ipairs(NOTE_SPOTS) do
        local x0, y0, x1, y1 = NoteBox(m, o)
        local score = i * 0.05 + (abs(o[1]) + abs(o[2])) / 400
        if x0 < 0.03 or x1 > 0.97 or y0 < 0.13 or y1 > 0.95 then score = score + 50 end
        for _, p in ipairs(taken) do
            if p.box then
                if p.box[1] < x1 and p.box[3] > x0 and p.box[2] < y1 and p.box[4] > y0 then score = score + 12 end
            elseif p.x and p.x > x0 - pad and p.x < x1 + pad and p.y > y0 - pad and p.y < y1 + pad then
                score = score + 4
            end
        end
        local hit = 0
        for _, st in ipairs(tab and tab.strokes or {}) do
            for _, q in ipairs(st.pts) do
                if q.x > x0 - pad and q.x < x1 + pad and q.y > y0 - pad and q.y < y1 + pad then hit = hit + 1 end
            end
        end
        score = score + min(hit, 20) * 1.5
        if not bs or score < bs then best, bs = o, score end
    end
    local x0, y0, x1, y1 = NoteBox(m, best)
    taken[#taken + 1] = { box = { x0, y0, x1, y1 } }
    return best[1], best[2]
end

function Mp.DrawTab(tab)
    local canvas = Mp.canvas
    Mp.tab = tab
    for _, list in pairs(pool) do Hide(list) end
    for _, n in ipairs(pool.notes) do n.line:Hide() n.leaf:Hide() end
    canvas.rest:Hide()
    Mp.quill:Hide()
    -- the drawing
    local file = (tab.kind == "floor" and tab.fl.file) or (tab.kind == "zone" and tab.zone.file) or nil
    canvas.art:SetShown(file ~= nil)
    if file then canvas.art:SetTexture(A.FOLDER .. file) end
    local wash = tab.kind == "zone" and tab.zone.wash or nil
    canvas.wash:SetShown(wash ~= nil)
    if wash then canvas.wash:SetTexture(A.FOLDER .. wash) end
    local busy = {}
    local ns_ = 0
    if tab.kind == "zone" then
        for _, st in ipairs(A.Stamps(tab.zone)) do
            ns_ = ns_ + 1
            local t = pool.stamps[ns_]
            if not t then
                t = canvas:CreateTexture(nil, "BORDER", nil, 2)
                pool.stamps[ns_] = t
            end
            if Tile(t, "stamps", st[1]) then
                local size = st[4] / 1000 * BASE_W
                t:ClearAllPoints()
                t:SetPoint("BOTTOM", canvas, "TOPLEFT", st[2] / 1000 * BASE_W, -st[3] / 1000 * BASE_H)
                t:SetSize(size, size)
                t:SetAlpha(1)
                t:Show()
                busy[#busy + 1] = { x = st[2] / 1000, y = st[3] / 1000 }
            end
        end
    elseif tab.kind == "floor" then
        for _, p in ipairs((A.Walk(tab.fl))) do busy[#busy + 1] = { x = p[1] / 1000, y = p[2] / 1000 } end
    end
    -- the line, in pieces
    local pieces = {}
    for _, s in ipairs(tab.strokes) do
        for i = 2, #s.pts do
            local a, b = s.pts[i - 1], s.pts[i]
            busy[#busy + 1] = b
            -- (1.0: a ghost's walk back is dashes: every other piece is left out)
            if (a.x ~= b.x or a.y ~= b.y) and not b.gap then
                pieces[#pieces + 1] = { a = a, b = b, t0 = a.t, t1 = b.t, flight = s.style == "flight", ghost = s.style == "ghost",
                    w = s.style == "ghost" and 0.45 or ((a.w or 1) + (b.w or 1)) / 2 }
            end
        end
    end
    table.sort(pieces, function(p, q) return p.t0 < q.t0 end)
    for i, p in ipairs(pieces) do
        local l = pool.lines[i]
        if not l then
            l = Mp.NewLine()
            pool.lines[i] = l
        end
        p.line, p.state = l, nil
        local x1, y1, x2, y2 = p.a.x * BASE_W, p.a.y * BASE_H, p.b.x * BASE_W, p.b.y * BASE_H
        if l.dot then
            l:ClearAllPoints()
            l:SetPoint("CENTER", canvas, "TOPLEFT", (x1 + x2) / 2, -(y1 + y2) / 2)
            l:SetSize(3, 3)
        else
            l:SetStartPoint("TOPLEFT", canvas, x1, -y1)
            l:SetEndPoint("TOPLEFT", canvas, x2, -y2)
            l:SetThickness(Mp.LINE_W * p.w)
        end
    end
    tab.pieces, tab.cur, tab.drawnT, tab.shownT = pieces, 1, nil, nil
    -- the pins
    local taken = {}
    local pieces_ = Mp.UsePieces()
    local P = Mp.PIECE
    for i, m in ipairs(tab.seals) do
        local p = Pin("seals", i)
        p.data, p.base0, p.busy, p.lift, m.pin = m, p.base, nil, nil, p
        -- 0.8.2: a Horde place is a piece, its number in ink at its foot
        p.rise = nil
        p.num:ClearAllPoints()
        -- (0.8.2, the author: no place piece on the map; the places are
        -- listed. 1.0, mockup 7: a place is its number in an ink ring, the
        -- same as in "Places, in order"; a later visit has none)
        if pieces_ then
            p.off = (m.stopN == nil) or nil
            Tile(p.tex, "marks", "ring")
            p.tex:SetVertexColor(0.25, 0.15, 0.08)
            p.base0 = 17
            p.num:SetPoint("CENTER", p, "CENTER", 0, 0)
            p.num:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
        else
            -- (0.8.3 test, the author: where the party stopped, a campfire,
            -- its number in ink beside it; once per place, and only where
            -- they stayed a while)
            Tile(p.tex, "marks", "campfire")
            p.tex:SetVertexColor(1, 1, 1)
            p.num:SetPoint("LEFT", p, "RIGHT", -6, -4)
            p.num:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
            p.off = (m.again or not m.stay) and true or nil
        end
        p.num:SetText(tostring(m.stopN or m.n))
        p.tipTitle, p.tipLines = m.n .. ". " .. tostring(m.place), { Mp.Stamp(m.t) .. " into the run", unpack(m.tips or {}) }
        p.ring:SetAlpha(0)
        busy[#busy + 1] = m
        taken[#taken + 1] = m
    end
    for i, m in ipairs(tab.medals) do
        local p = Pin("medals", i)
        p.data, p.base0, p.busy, p.lift, m.pin = m, p.base, nil, nil, p
        p.emblem:SetTexture(ns.EmblemPath(m.emblem))
        p.emblem:SetVertexColor(0.30, 0.17, 0.06)
        p.crack:Hide()
        -- 0.8.2: a Horde boss is a standing piece; it lies down when the
        -- boss falls, and stands chipped when it beat the party
        p.piece, p.rise, p.texDY = pieces_ and "boss" or nil, nil, nil
        p.emblem:SetShown(not pieces_)
        if pieces_ then
            Tile(p.tex, "pieces", "boss")
            p.base0, p.rise = P.boss, Mp.Rise("boss", P.boss)
        else
            Tile(p.tex, "marks", "medallion")
        end
        p.glint:SetAlpha(0)
        StopTag(p, pieces_ and m.stopN or nil)
        p.tipTitle, p.tipLines = m.name, m.lines
        busy[#busy + 1] = m
        taken[#taken + 1] = m
    end
    for i, m in ipairs(tab.marks) do
        local p = Pin("marks", i)
        local look = Mp.MARKS[m.kind] or Mp.MARKS.quest
        p.data, p.base0, p.busy, p.lift, m.pin = m, look[2], nil, nil, p
        local piece = Mp.PieceOf(m)
        p.rise = nil
        if piece then
            Tile(p.tex, "pieces", piece)
            p.base0, p.rise = P.mark, Mp.Rise(piece, P.mark)
        else
            Tile(p.tex, "marks", look[1] or "leaf")
        end
        p.tex:SetAlpha(m.kind == "left" and 0.6 or 1)
        p.tex:SetVertexColor(1, 1, 1)
        StopTag(p, m.stopN)
        p.splash:SetAlpha(0)
        p.tipTitle, p.tipLines = m.tip or look[3], m.lines or { Mp.Stamp(m.t) .. " into the run" }
        if Mp.StarPin then Mp.StarPin(p, m) end   -- (1.0: a level up is a star, UI_MapStars.lua)
        if Mp.GravePin then Mp.GravePin(p, m) end -- (1.0.1: a fall is a small grave)
        busy[#busy + 1] = m
        taken[#taken + 1] = m
    end
    for i, m in ipairs(tab.notes) do
        local n = Note(i)
        n.data, n.busy, m.note = m, nil, n
        n.ox, n.oy = PlaceNote(m, taken, tab)
        n.words:SetText(m.words or "")
        n.sub:SetText(m.sub or "")
        n.words:SetJustifyH(n.ox < 0 and "RIGHT" or "LEFT")
        n.sub:SetJustifyH(n.ox < 0 and "RIGHT" or "LEFT")
        n.sub:ClearAllPoints()
        n.sub:SetPoint(n.ox < 0 and "TOPRIGHT" or "TOPLEFT", n.words, n.ox < 0 and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, -1)
        n.words:ClearAllPoints()
        n.words:SetPoint(n.ox < 0 and "TOPRIGHT" or "TOPLEFT", 0, 0)
    end
    local at = Mp.PlaceRibbon(busy)
    -- (the margin drawings keep clear of the ribbon too)
    for dx = -0.2, 0.2, 0.1 do busy[#busy + 1] = { x = at[2] + dx, y = at[3] } end
    Margins(tab, busy)
    Mp.ribbon.text:SetText(tostring(tab.title or tab.name or ""))
    Mp.FitRibbon()
    -- start on the part of a zone the way crossed; a floor is shown whole
    Mp.view.z, Mp.view.ox, Mp.view.oy, Mp.view.tz, Mp.view.tox, Mp.view.toy, Mp.view.anchor = 1, 0, 0, 1, nil, nil, nil
    if tab.kind == "zone" or tab.kind == "plain" then
        local x0, y0, x1, y1 = Mp.Bounds(tab)
        if x0 then Mp.ShowBox(x0, y0, x1, y1, 3, true) end
    end
    Mp.ApplyView(true)
    tab.drawn = #pieces
    return #pieces
end

-- The box around a tab's way (shares of the drawing), or nil
function Mp.Bounds(tab, t0, t1)
    local x0, y0, x1, y1
    local function Add(p)
        if (t0 and p.t < t0) or (t1 and p.t > t1) then return end
        x0, y0 = min(x0 or p.x, p.x), min(y0 or p.y, p.y)
        x1, y1 = max(x1 or p.x, p.x), max(y1 or p.y, p.y)
    end
    for _, s in ipairs(tab.strokes) do for _, p in ipairs(s.pts) do Add(p) end end
    for _, m in ipairs(tab.seals) do Add(m) end
    for _, m in ipairs(tab.medals) do Add(m) end
    return x0, y0, x1, y1
end

-- =========================================================
-- The line at a moment
-- =========================================================
local function Style(p, state, hidePencil)
    if state == "pencil" and hidePencil then state = "off" end
    if p.state == state then return end
    local l = p.line
    if p.state == "part" and not l.dot then
        l:SetEndPoint("TOPLEFT", Mp.canvas, p.b.x * BASE_W, -p.b.y * BASE_H)
    end
    p.state = state
    if state == "off" then l:Hide() return end
    local c = (state == "pencil") and Mp.PENCIL or Mp.INK
    l:SetVertexColor(c[1], c[2], c[3], state == "pencil" and 0.38 or (p.ghost and 0.7 or p.flight and 0.75 or 0.92))
    l:Show()
end

-- Draws the line as it stood at T: whole pieces in ink, the piece being
-- written up to the quill, the rest in faint pencil (Mp.pencil, never
-- with Mp.upTo) or not at all. jump: restyle every piece (a scrub); else only what changed
-- since the last call.
function Mp.DrawTo(T, jump)
    local tab = Mp.tab
    if not (tab and tab.pieces) then return end
    -- (the book's map draws no pencil way ahead of the pages read; 1.0,
    -- the author: no spoilers anywhere, so the way ahead of the party is never
    -- drawn, not even in pencil: it appears as it is walked)
    local pieces, hide = tab.pieces, true
    local rest = Mp.canvas.rest
    if tab.drawnT == nil or T < tab.drawnT then jump = true end
    local cur, partial = #pieces + 1, nil
    for i = jump and 1 or (tab.cur or 1), #pieces do
        local p = pieces[i]
        if p.t1 <= T then
            Style(p, "ink")
        else
            cur = min(cur, i)
            if p.t0 < T then
                partial = p
            elseif jump then
                Style(p, "pencil", hide)
            else
                -- (the pieces from here on were styled by the last jump)
                break
            end
        end
    end
    tab.cur, tab.drawnT = cur, T
    if partial and not partial.line.dot then
        local p = partial
        local u = (T - p.t0) / (p.t1 - p.t0)
        local qx, qy = (p.a.x + (p.b.x - p.a.x) * u) * BASE_W, (p.a.y + (p.b.y - p.a.y) * u) * BASE_H
        if p.state ~= "part" then
            Style(p, "ink")
            p.state = "part"
        end
        p.line:SetEndPoint("TOPLEFT", Mp.canvas, qx, -qy)
        if hide then rest:Hide() else
            rest:SetStartPoint("TOPLEFT", Mp.canvas, qx, -qy)
            rest:SetEndPoint("TOPLEFT", Mp.canvas, p.b.x * BASE_W, -p.b.y * BASE_H)
            rest:SetThickness(Mp.LINE_W * p.w)
            rest:SetVertexColor(Mp.PENCIL[1], Mp.PENCIL[2], Mp.PENCIL[3], 0.38)
            rest:Show()
        end
    else
        rest:Hide()
    end
end

-- The drawing soaks into the paper from left to right (u from 0 to 1)
function Mp.Soak(u)
    local canvas = Mp.canvas
    local mask = canvas.mask
    local done = u >= 1
    if mask and canvas.art.AddMaskTexture then
        if done then
            if canvas.masked then
                pcall(canvas.art.RemoveMaskTexture, canvas.art, mask)
                pcall(canvas.wash.RemoveMaskTexture, canvas.wash, mask)
                canvas.masked = nil
            end
            mask:Hide()
        else
            if not canvas.masked then
                local ok = pcall(canvas.art.AddMaskTexture, canvas.art, mask)
                pcall(canvas.wash.AddMaskTexture, canvas.wash, mask)
                canvas.masked = ok or nil
                ns.SelfCheckNote("map soak", ok and "mask" or "fade")
            end
            mask:ClearAllPoints()
            mask:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, 0)
            mask:SetSize(max(1, BASE_W * 1.35 * u), BASE_H)
            mask:Show()
        end
    else
        ns.SelfCheckNote("map soak", "fade")
    end
    local a = done and 1 or u
    if not canvas.masked then canvas.art:SetAlpha(a) canvas.wash:SetAlpha(a) else canvas.art:SetAlpha(1) canvas.wash:SetAlpha(1) end
    for _, t in ipairs(pool.stamps) do if t:IsShown() then t:SetAlpha(done and 1 or max(0, u * 1.6 - 0.6)) end end
    for _, t in ipairs(canvas.margin) do if t:IsShown() then t:SetAlpha(0.75 * a) end end
end

-- "Piece size" (Options > Map) changed while a map is open: its pieces
-- stand at the new size at once
ns.Listen("setting", function(key)
    if key ~= "mapPieceSize" or not (Mp.stage and Mp.view and Mp.tab) then return end
    Mp.pinScale = Mp.PinScale()
    Mp.ApplyView(true)
end)
