local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The short tale's Page 2 (1.1.0, the two-page overhaul): keepsakes
-- instead of a table. From the top: the title and its one-line verdict,
--   * the way of it: a hand-inked ribbon with a stamp at each beat
--     (tale.ribbon, worded in Stories/TaleLabels.lua);
--   * the lords of the place: a round ink stamp and a line for each;
--   * the company: a dot, a name (and a star if they grew stronger), what
--     they were on this road, and ink strokes for how much they said;
--   * the spoils: the best find large, three beside it (or the words kept,
--     the moments or the road when no find was worth a place);
--   * "Remembered from before" at the foot.
-- Each block is laid from a running top, so a block with nothing to show
-- leaves no gap. Nothing here is saved. What the pieces do when the mouse
-- crosses to another page is the wiring thread's: they only say it with
-- TL.Fire ("ribbon:enter", "level:click", ...).
-- =========================================================
local N, Text, Tex, Font = TL.N, TL.Text, TL.Tex, TL.Font
local ART = TL.ART
local R = TL.RIGHT
-- (1.4, wave 2, package 2C) the page is the book's right column: a child
-- of TL.pageR (TL.RIGHT, 512 x 675 from y 86), so it goes when a drawer
-- hides that page, and it takes the column's place and size, never numbers
-- of its own
local right = TL.Part("folio", CreateFrame("Frame", nil, TL.pageR))
right:SetAllPoints(TL.pageR)
right:SetSize(R.w, R.h)
TL.right = right

-- the title strip
TL.emblemRim = Tex(right, "rim-small.png", "OVERLAY")
TL.emblemRim:SetSize(46, 46)
TL.emblemRim:SetPoint("TOPLEFT", 0, -2)
TL.emblem = right:CreateTexture(nil, "ARTWORK")
TL.emblem:SetSize(30, 30)
TL.emblem:SetPoint("CENTER", TL.emblemRim, "CENTER", 0, 0)
TL.title = Text(right, "title", 26)
TL.title:SetPoint("TOPLEFT", 54, -2)
-- (the line ran into the page's curl: both wrap short of it)
TL.CURL = 80
TL.title:SetWidth(R.w - 54 - TL.CURL)
TL.TITLE_SIZES = { 26, 24, 22, 20 }
TL.fact = Text(right, "italic", 16)
TL.fact:SetPoint("TOPLEFT", TL.title, "BOTTOMLEFT", 0, -3)
TL.fact:SetWidth(R.w - 54 - TL.CURL)

local function Header(text)
    local h = Text(right, "label", 12, "CENTER")
    h:SetWidth(R.w)
    h:SetText("|cff" .. TL.RED .. text .. "|r")
    return h
end
local function Place(h, y)
    h:ClearAllPoints()
    h:SetPoint("TOP", right, "TOP", 0, -y)
end

-- how the blocks stand (top of the first block, gaps between them)
TL.LEDGER = { top = 86, gap = 10, extra = 7, ribbonH = 116, lordH = 44, rowH = 24, lordsMax = 6, companyMax = 6 }
local G = TL.LEDGER

-- ---------------------------------------------------------
-- The way of it: the ribbon
-- ---------------------------------------------------------
TL.rbHead = Header("~ THE WAY OF IT ~")
local rbBox = CreateFrame("Frame", nil, right)
rbBox:SetSize(R.w, G.ribbonH)
TL.rbBox = rbBox
local rbLines, rbStamps, rbLabels, rbTicks = {}, {}, {}, {}
-- (1.1.0 polish) the way of it is a straight ink line drawn to the run's
-- true length: each stamp stands at its own moment. The lords stand on
-- the line; a fall or a time they were driven back hangs under it (a
-- dip), a step in growing over it. 0m at one end, the run's length at
-- the other, a small tick every quarter hour (every five minutes on a
-- short run).
TL.RB_LINE_Y = 58
TL.RIBBON_Y = { start = 0, ["end"] = 0, boss = 0, fight = 0, treasure = 0, level = -16, wipe = 16, fall = 16 }
local RB_M, RB_LW = 18, 100
-- a stamp and the brass ring that marks it under the mouse or while its
-- scene is read (a ring on the stamp, never a square); the last lord to
-- fall stands a size larger and wears its ring always. Dips and steps
-- are a little smaller than the lords.
TL.RB_STAMP = { size = 32, ring = 42, last = 40, lastRing = 52, dip = 26, dipRing = 34 }
TL.RB_RING_LIT = { 0.98, 0.66, 0.38, 1 }
TL.RB_RING_REST = { 0.80, 0.62, 0.36, 0.75 }
local SZ = TL.RB_STAMP

local function Ring(s)
    local lit = s.lit == true or s.hover == true
    local c = lit and TL.RB_RING_LIT or TL.RB_RING_REST
    s.ring:SetVertexColor(c[1], c[2], c[3])
    s.ring:SetAlpha(c[4])
    s.ring:SetShown(lit or s.isLast == true)
end
TL.RbRing = Ring

-- what a beat says under the mouse: its own lines when the run's events
-- were read (never its label again), else its one line
function TL.BeatTip(key, beat)
    if type(beat.lines) == "table" and #beat.lines > 0 then
        TL.TipLines(key, beat.title or beat.label or "", beat.lines)
    else
        TL.Tip(key, beat.label or "", beat.tip or "")
    end
end

local function Stamp(i)
    local b = rbStamps[i]
    if b then return b end
    b = CreateFrame("Button", nil, rbBox)
    b:SetSize(SZ.size, SZ.size)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.ring = Tex(b, "rim-small.png", "BACKGROUND")
    b.ring:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.ring:SetSize(SZ.ring, SZ.ring)
    b.ring:Hide()
    b:SetScript("OnEnter", function(self)
        -- (one stamp at a time: the one under the mouse)
        for _, o in ipairs(rbStamps) do o.hover = false end
        self.hover = true
        TL.rbLastHover = self
        TL.LightRibbon(TL.at)
        local beat = self.beat
        if not beat then return end
        TL.BeatTip("ribbon:" .. self.i, beat)
        TL.Fire("ribbon:enter", beat, self.i)
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        TL.LightRibbon(TL.at)
        TL.LeavePerson("ribbon:" .. self.i)
        TL.Fire("ribbon:leave", self.beat, self.i)
    end)
    b:SetScript("OnClick", function(self)
        if not self.beat then return end
        if self.beat.kind == "level" and self.beat.who then TL.Fire("level:click", self.beat.who) end
        TL.Fire("ribbon:click", self.beat, self.i)
    end)
    b.i = i
    rbStamps[i] = b
    return b
end
TL.rbStamps = rbStamps
local function RbLabel(i)
    local fs = rbLabels[i]
    if not fs then
        fs = Text(rbBox, "italic", 12.5, "CENTER")
        fs:SetWidth(RB_LW)
        -- (a lord's whole name may take two lines; it is never cut)
        if fs.SetMaxLines then fs:SetMaxLines(2) end
        rbLabels[i] = fs
    end
    return fs
end
-- the two ends' times: "0m" and the run's length, small, under the line
TL.rbFrom = Text(rbBox, "italic", 12, "LEFT")
TL.rbTo = Text(rbBox, "italic", 12, "RIGHT")

-- A stroke of ink between two points: a pooled line (where the game has
-- lines at all; without them the stamps stand alone)
local function RbSegment(pool, i, x1, y1, x2, y2, thick, alpha)
    if not rbBox.CreateLine then return end
    local ln = pool[i]
    if not ln then
        ln = rbBox:CreateLine(nil, "BACKGROUND")
        pool[i] = ln
    end
    ln:SetThickness(thick or 1.7)
    ln:SetColorTexture(0.23, 0.15, 0.09, alpha or 0.85)
    ln:SetStartPoint("TOPLEFT", rbBox, x1, -y1)
    ln:SetEndPoint("TOPLEFT", rbBox, x2, -y2)
    ln:Show()
end

-- the tick step for a run of this length, in seconds
function TL.TickStep(secs)
    secs = N(secs, 0)
    if secs <= 0 then return nil end
    if secs <= 30 * 60 then return 5 * 60 end
    if secs <= 2 * 3600 then return 15 * 60 end
    return 30 * 60
end

-- Draws the ribbon; false when there is too little of a road for one
function TL.LayRibbon(beats, secs)
    for _, b in ipairs(rbStamps) do b:Hide() b.hover, b.lit = false, false end
    TL.rbLastHover = nil
    for _, fs in ipairs(rbLabels) do fs:Hide() end
    for _, ln in ipairs(rbLines) do ln:Hide() end
    for _, ln in ipairs(rbTicks) do ln:Hide() end
    TL.rbFrom:Hide()
    TL.rbTo:Hide()
    if type(beats) ~= "table" or #beats < 2 then return false end
    local W = R.w
    local LY = TL.RB_LINE_Y
    local lo, hi = RB_M, W - RB_M
    local pts = {}
    for i, b in ipairs(beats) do
        local at = b.at or ((i - 1) / math.max(1, #beats - 1))
        pts[i] = { x = lo + at * (hi - lo), y = LY + (TL.RIBBON_Y[b.kind] or 0) }
    end
    TL.SpreadRibbon(pts, W)
    -- the line itself, straight, end to end
    RbSegment(rbLines, 1, lo, LY, hi, LY, 1.8, 0.85)
    local seg = 1
    -- a dip or a step hangs from the line on a thin stroke
    for i, b in ipairs(beats) do
        local p = pts[i]
        if p.y ~= LY then
            seg = seg + 1
            RbSegment(rbLines, seg, p.x, LY, p.x, p.y, 1.1, 0.6)
        end
    end
    -- the quarter hours (or five minutes) along the line, and its two ends
    secs = N(secs or beats.dur, 0)
    local step = TL.TickStep(secs)
    local nt = 0
    if step then
        local t = step
        while t < secs - step / 3 and nt < 16 do
            nt = nt + 1
            local x = lo + (t / secs) * (hi - lo)
            RbSegment(rbTicks, nt, x, LY - 3, x, LY + 3, 1.1, 0.55)
            t = t + step
        end
        TL.rbFrom:ClearAllPoints()
        TL.rbFrom:SetPoint("TOPLEFT", rbBox, "TOPLEFT", lo - 4, -(LY + 18))
        TL.rbFrom:SetText("|cff" .. TL.MUTED .. "0m|r")
        TL.rbFrom:Show()
        TL.rbTo:ClearAllPoints()
        TL.rbTo:SetPoint("TOPRIGHT", rbBox, "TOPLEFT", hi + 4, -(LY + 18))
        TL.rbTo:SetText("|cff" .. TL.MUTED .. (ns.tale.Span and ns.tale.Span(secs) or "") .. "|r")
        TL.rbTo:Show()
    end
    local placed = { up = {}, dn = {} }
    -- (the two ends' labels stand over the line: under it are the times)
    if step then placed.dn = { { x = lo, w = 30 }, { x = hi, w = 50 } } end
    for i, b in ipairs(beats) do
        local p = pts[i]
        local s = Stamp(i)
        s.beat = b
        s.tex:SetTexture(ART .. (b.mark or "ink-quill.png"))
        s.isLast, s.hover, s.lit = b.last == true, false, false
        local dip = p.y ~= LY
        local size = (s.isLast and SZ.last) or (dip and SZ.dip) or SZ.size
        local ring = (s.isLast and SZ.lastRing) or (dip and SZ.dipRing) or SZ.ring
        s:SetSize(size, size)
        s.ring:SetSize(ring, ring)
        Ring(s)
        -- (a step in growing is written in the ember ink)
        if b.ember then s.tex:SetVertexColor(1, 0.62, 0.40) else s.tex:SetVertexColor(1, 1, 1) end
        s:ClearAllPoints()
        s:SetPoint("CENTER", rbBox, "TOPLEFT", p.x, -p.y)
        s:Show()
        local side = ((b.kind == "wipe" or b.kind == "fall") and "dn") or (b.kind == "level" and "up")
            or ((b.kind == "start" or b.kind == "end") and "up") or (i % 2 == 0 and "up" or "dn")
        -- (1.1.0: labels are measured and kept apart by their real width, at
        -- the place they will stand, edges included; one that fits on
        -- neither side is left to the stamp's hover)
        local fs = RbLabel(i)
        fs:SetText("|cff" .. TL.MUTED .. (b.label or "") .. "|r")
        local lw = math.min(RB_LW, math.max(20, N(fs:GetStringWidth(), RB_LW)))
        local lx = math.max(lw / 2 - 6, math.min(W - lw / 2 + 6, p.x))
        local function Free(sd)
            for _, o in ipairs(placed[sd]) do
                if math.abs(o.x - lx) < (o.w + lw) / 2 + 6 then return false end
            end
            return true
        end
        if not Free(side) then side = side == "up" and "dn" or "up" end
        if Free(side) then
            table.insert(placed[side], { x = lx, w = lw })
            fs:ClearAllPoints()
            -- (a label under the line stands on the box's foot, so a second line grows up, not out)
            if side == "up" then
                fs:SetPoint("TOP", rbBox, "TOPLEFT", lx, 0)
            else
                fs:SetPoint("BOTTOM", rbBox, "TOPLEFT", lx, -G.ribbonH)
            end
            fs:Show()
        else
            fs:Hide()
        end
    end
    return true
end
-- a stamp that a scene stands for
function TL.StampOfScene(i)
    for _, s in ipairs(rbStamps) do
        if s:IsShown() and s.beat and s.beat.scene == i then return s end
    end
end
-- Lights the stamp of the scene being read (nil: none), or the one of a
-- kind (a pin under the mouse): one stamp only, the first of that scene;
-- a stamp under the mouse is the one lit while it is there
function TL.LightRibbon(i, kind)
    local hovered
    for _, s in ipairs(rbStamps) do
        if s.hover and s:IsShown() then hovered = s end
    end
    local chosen = hovered
    -- (the stamp last under the mouse stays the one lit while its scene is read)
    local last = TL.rbLastHover
    if not chosen and i ~= nil and last and last:IsShown() and last.beat and last.beat.scene == i
        and (kind == nil or last.beat.kind == kind) then chosen = last end
    if not chosen and i ~= nil then
        for _, s in ipairs(rbStamps) do
            local b = s.beat
            if s:IsShown() and b ~= nil and b.scene == i and (kind == nil or b.kind == kind) then chosen = s break end
        end
    end
    for _, s in ipairs(rbStamps) do
        s.lit = (s == chosen)
        Ring(s)
    end
end

-- Spreads the stamps' x so none sits on another (38 px apart, closer only
-- when a long road has more stamps than fit), and none runs past the edge
function TL.SpreadRibbon(pts, W)
    local n = #pts
    if n < 2 then return pts end
    local lo, hi = RB_M, W - RB_M
    local gap = math.min(38, (hi - lo) / (n - 1))
    for i = 2, n do
        if pts[i].x - pts[i - 1].x < gap then pts[i].x = pts[i - 1].x + gap end
    end
    if pts[n].x > hi then
        pts[n].x = hi
        for i = n - 1, 1, -1 do
            if pts[i + 1].x - pts[i].x < gap then pts[i].x = pts[i + 1].x - gap end
        end
    end
    return pts
end

-- ---------------------------------------------------------
-- The stamps of the middle block (a day's roads and errands). 1.1.0,
-- Ledger v2: a dungeon's lords of the place are no longer a block of
-- their own (the pace chart and the vital strip carry them).
-- ---------------------------------------------------------
local lords = {}
local LORD_W = math.floor((R.w - 10) / 2)
local function Lord(i)
    local l = lords[i]
    if l then return l end
    l = CreateFrame("Frame", nil, right)
    l:SetSize(LORD_W, G.lordH)
    -- (an ink stamp in a brass ring for the roads; a lord's outcome stamp,
    -- Tale.STAMP, carries its own ring: TL.LordMark sets which)
    l.ring = Tex(l, "rim-small.png", "OVERLAY")
    l.ring:SetSize(44, 44)
    l.ring:SetPoint("LEFT", 0, 0)
    l.ring:SetVertexColor(0.85, 0.52, 0.30)
    l.mark = Tex(l, "ink-crown.png", "ARTWORK")
    l.mark:SetSize(24, 24)
    l.mark:SetPoint("CENTER", l.ring, "CENTER", 0, 0)
    l.name = Text(l, "title", 15.5)
    l.name:SetPoint("TOPLEFT", 50, -3)
    l.name:SetWidth(LORD_W - 54)
    l.name:SetWordWrap(false)
    l.sub = Text(l, "italic", 14)
    l.sub:SetPoint("TOPLEFT", l.name, "BOTTOMLEFT", 0, -1)
    l.sub:SetWidth(LORD_W - 54)
    if l.sub.SetMaxLines then l.sub:SetMaxLines(2) end
    l:EnableMouse(true)
    l:SetScript("OnEnter", function(self)
        local d = self.data
        if not d then return end
        -- (never the name and the line again: what is behind them)
        if type(d.lines) == "table" and #d.lines > 0 then TL.TipLines("lord:" .. i, d.name, d.lines)
        elseif d.tip then TL.Tip("lord:" .. i, d.name, d.tip) end
    end)
    l:SetScript("OnLeave", function() TL.LeavePerson("lord:" .. i) end)
    lords[i] = l
    return l
end
-- A row's mark: an outcome stamp (whole, 40 px, its own ring) or an ink
-- stamp inside the brass ring (24 px in 44)
TL.LORD_STAMP = 40
function TL.LordMark(l, file, outcome)
    l.mark:SetTexture(ART .. file)
    l.mark:SetSize(outcome and TL.LORD_STAMP or 24, outcome and TL.LORD_STAMP or 24)
    l.mark:SetAlpha(outcome and 1 or 0.92)
    l.mark:SetVertexColor(1, 1, 1)
    l.ring:SetAlpha(1)
    l.ring:SetShown(not outcome)
end

-- A lord's whole name on one line, a little smaller when it must be
-- (never cut to its first word; the author, 9 Dec)
TL.LORD_SIZES = { 15.5, 14, 12.5 }
local function FitName(l, name)
    for _, size in ipairs(TL.LORD_SIZES) do
        Font(l.name, "title", size)
        l.name:SetText(name)
        if TL.Unbounded(l.name) <= LORD_W - 54 then return end
    end
    -- still too wide at the smallest size: cut at a letter with "..." (the hover shows the whole name)
    local room, full = LORD_W - 54, name
    local lo, hi = 1, #full
    while lo < hi do
        local mid = math.ceil((lo + hi) / 2)
        l.name:SetText(full:sub(1, mid):gsub("%s+$", "") .. "...")
        if TL.Unbounded(l.name) <= room then lo = mid else hi = mid - 1 end
    end
    l.name:SetText(full:sub(1, lo):gsub("%s+$", "") .. "...")
end
TL.FitLordName = FitName
-- ---------------------------------------------------------
-- Roads and errands: the middle block of a day out in the world (the
-- places crossed, the errands seen through, the close calls), in the
-- same stamps as the lords
-- ---------------------------------------------------------
TL.roadHead = Header("~ ROADS & ERRANDS ~")
TL.ROAD_MARK = { post = "ink-door.png", errand = "ink-flag.png", close = "ink-down.png" }
local function LayRoads(tale, y)
    for _, l in ipairs(lords) do l:Hide() end
    local list = tale.roads or {}
    if #list == 0 then TL.roadHead:Hide() return 0 end
    Place(TL.roadHead, y)
    TL.roadHead:Show()
    local top = y + 16
    local shown = math.min(#list, G.lordsMax)
    for i = 1, shown do
        local d = list[i]
        local l = Lord(i)
        l.data = d
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", right, "TOPLEFT", col * (LORD_W + 10), -(top + row * G.lordH))
        TL.LordMark(l, TL.ROAD_MARK[d.kind] or "ink-door.png", false)
        FitName(l, d.name)
        l.sub:SetText("|cff" .. TL.MUTED .. d.sub .. "|r")
        l:Show()
    end
    return 16 + math.ceil(shown / 2) * G.lordH
end
-- The middle block by the kind of run (tale.kind); a kind with no layer
-- of its own has none. Every other kind's block is put away first (laid
-- with nothing to show), so a raid's ledger never stays under a day out.
TL.Middle = TL.Middle or { world = LayRoads }
function TL.ClearMiddles(keep)
    for kind, fn in pairs(TL.Middle) do
        if kind ~= keep then pcall(fn, { kind = kind }, 0) end
    end
end
local function LayMiddle(tale, y)
    TL.ClearMiddles(tale.kind)
    local fn = TL.Middle[tale.kind]
    if not fn then return 0 end
    return fn(tale, y)
end

-- ---------------------------------------------------------
-- The company
-- ---------------------------------------------------------
TL.companyHead = Header("~ THE COMPANY ~")
TL.TALLY = { "said little.", "had a few words to say.", "talked along the way.", "had plenty to say.", "talked the most." }
local people = {}
local NAME_W = 150
TL.TALK_W = 44
TL.TALK_RANK = { "the most of anyone", "the second most", "the third most" }
local function Row(i)
    local r = people[i]
    if r then return r end
    r = CreateFrame("Button", nil, right)
    r:SetSize(R.w, G.rowH)
    r.hl = r:CreateTexture(nil, "BACKGROUND")
    r.hl:SetAllPoints()
    r.hl:SetTexture(UI.SOLID_TEX)
    r.hl:SetVertexColor(0.85, 0.62, 0.20, 0.14)
    r.hl:Hide()
    r.dot = r:CreateTexture(nil, "ARTWORK")
    r.dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    r.dot:SetSize(10, 10)
    r.dot:SetPoint("LEFT", 2, 0)
    r.name = Text(r, "italic", 17)
    r.name:SetPoint("LEFT", 17, 1)
    r.name:SetWordWrap(false)
    r.star = CreateFrame("Button", nil, r)
    r.star:SetSize(16, 16)
    r.star:SetPoint("LEFT", r.name, "RIGHT", 3, 0)
    r.star.tex = Tex(r.star, "ink-star.png", "ARTWORK")
    r.star.tex:SetAllPoints()
    r.star.tex:SetVertexColor(1, 0.62, 0.40)
    r.star:SetScript("OnEnter", function(self)
        r.hl:Show()
        -- (the level card: the words of the step and the road together, UI_TaleWiring.lua)
        if r.who and TL.ShowLevelSlip then TL.ShowLevelSlip("star:" .. i, r.who)
        else TL.Tip("star:" .. i, "Grew stronger", (r.who or "They") .. " grew stronger on this road.") end
    end)
    r.star:SetScript("OnLeave", function() TL.LeavePerson("star:" .. i) end)
    r.star:SetScript("OnClick", function() if r.who then TL.Fire("level:click", r.who) end end)
    r.ep = Text(r, "italic", 15)
    r.ep:SetPoint("LEFT", 17 + NAME_W + 20, 0)
    r.ep:SetWidth(R.w - (17 + NAME_W + 20) - (TL.TALK_W + 12))
    r.ep:SetWordWrap(false)
    r.ep:SetTextColor(0.42, 0.32, 0.21)
    -- how much they said: one thin ink stroke, as long as their share of
    -- the talk beside the one who said the most (1.1.0 polish: no tally)
    r.tally = CreateFrame("Frame", nil, r)
    r.tally:SetSize(TL.TALK_W + 4, 16)
    r.tally:SetPoint("RIGHT", -4, 0)
    r.tally.base = r.tally:CreateTexture(nil, "BACKGROUND")
    r.tally.base:SetColorTexture(0.42, 0.32, 0.21, 0.18)
    r.tally.base:SetSize(TL.TALK_W, 1)
    r.tally.base:SetPoint("RIGHT", r.tally, "RIGHT", 0, 0)
    r.tally.stroke = r.tally:CreateTexture(nil, "ARTWORK")
    r.tally.stroke:SetColorTexture(0.18, 0.12, 0.08, 0.80)
    r.tally.stroke:SetHeight(2.5)
    r.tally.stroke:SetPoint("LEFT", r.tally.base, "LEFT", 0, 0)
    r.tally:EnableMouse(true)
    r.tally:SetScript("OnEnter", function()
        local p = r.person
        if not p then return end
        local lines = {}
        if (p.said or 0) > 0 then
            lines[#lines + 1] = p.said .. (p.said == 1 and " line" or " lines") .. " said"
                .. ((p.saidRank and TL.TALK_RANK[p.saidRank] and (TL.rowsShown or 0) > 1) and (", " .. TL.TALK_RANK[p.saidRank]) or "")
            if p.bestLine then lines[#lines + 1] = "|cff" .. TL.MUTED .. p.bestLine .. "|r" end
        else
            local k = r.quill
            lines[#lines + 1] = (r.who or "They") .. " " .. (TL.TALLY[k or 1] or TL.TALLY[1])
        end
        TL.TipLines("tally:" .. i, r.who or "Talk", lines)
    end)
    r.tally:SetScript("OnLeave", function() TL.LeavePerson("tally:" .. i) end)
    r.ep:EnableMouse(false)
    r:SetScript("OnEnter", function(self)
        self.hl:Show()
        if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
        if self.key then TL.ShowCard(self.key) end
    end)
    r:SetScript("OnLeave", function(self)
        self.hl:Hide()
        if ResetCursor then pcall(ResetCursor) end
        if self.key then TL.LeavePerson(self.key) end
    end)
    r:SetScript("OnClick", function(self) if self.key then TL.OpenPerson(self.key) end end)
    people[i] = r
    return r
end
local function LayCompany(tale, y)
    for _, r in ipairs(people) do r:Hide() end
    local party = tale.party or {}
    if TL.CompanyFoot then TL.CompanyFoot(nil, 0) end
    if #party == 0 or tale.showCompany == false then TL.companyHead:Hide() return 0 end
    Place(TL.companyHead, y)
    TL.companyHead:Show()
    local top = y + 16
    local shown = math.min(#party, G.companyMax)
    TL.rowsShown = shown
    for i = 1, shown do
        local p = party[i]
        local r = Row(i)
        r.who, r.quill, r.key, r.person = p.first, p.quill, "p_" .. p.first:lower():gsub("%W", ""), p
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -(top + (i - 1) * G.rowH))
        Font(r.name, "italic", 17)
        r.name:SetWidth(0)
        r.name:SetText(p.ink and ("|cff" .. p.ink .. p.first .. "|r") or p.first)
        if TL.Unbounded(r.name) > NAME_W - 14 then r.name:SetWidth(NAME_W - 14) end
        local c = ns.CLASS_COLORS and ns.CLASS_COLORS[ns.ClassToken and ns.ClassToken(p.class) or ""]
        local cr, cg, cb = 0.5, 0.4, 0.3
        if c then cr, cg, cb = tonumber(c:sub(1, 2), 16) / 255, tonumber(c:sub(3, 4), 16) / 255, tonumber(c:sub(5, 6), 16) / 255 end
        r.dot:SetVertexColor(cr, cg, cb, 1)
        r.star:SetShown(p.grew == true)
        r.ep:SetText(p.epithet or "")
        -- (the share of the talk; an older book without the count: its marks, as a share)
        local share = tonumber(p.share) or ((tonumber(p.quill) or 0) / 5)
        r.tally.stroke:SetWidth(math.max(3, math.floor(TL.TALK_W * math.min(1, share) + 0.5)))
        r.tally:SetShown(share > 0)
        r.hl:Hide()
        r:Show()
    end
    local foot = TL.CompanyFoot and TL.CompanyFoot(tale, top + shown * G.rowH) or 0
    return 16 + shown * G.rowH + foot
end

-- ---------------------------------------------------------
-- The longest fights: two or three hand-inked bars, side by side in
-- length (1.1.0 polish). Only where the page has room for them; a run
-- with fewer than two timed fights has none.
-- ---------------------------------------------------------
TL.fightHead = Header("~ THE LONGEST FIGHTS ~")
TL.FIGHTS = { rowH = 18, nameW = 168, timeW = 56, stamp = 18 }
local fightRows = {}
local function FightRow(i)
    local r = fightRows[i]
    if r then return r end
    local F = TL.FIGHTS
    r = CreateFrame("Frame", nil, right)
    r:SetSize(R.w - 24, F.rowH)
    r.name = Text(r, "italic", 14)
    r.name:SetPoint("LEFT", 0, 0)
    r.name:SetWidth(F.nameW)
    r.name:SetWordWrap(false)
    r.stamp = r:CreateTexture(nil, "ARTWORK")
    r.stamp:SetSize(F.stamp, F.stamp)
    r.stamp:SetPoint("LEFT", F.nameW + 4, 0)
    -- (the bar: a firm stroke over a faint one, as a pen goes over its guide)
    r.guide = r:CreateTexture(nil, "BACKGROUND")
    r.guide:SetColorTexture(0.42, 0.32, 0.21, 0.16)
    r.guide:SetHeight(1)
    r.guide:SetPoint("LEFT", F.nameW + F.stamp + 10, 0)
    r.guide:SetPoint("RIGHT", -F.timeW, 0)
    r.bar = r:CreateTexture(nil, "ARTWORK")
    r.bar:SetColorTexture(0.23, 0.15, 0.09, 0.82)
    r.bar:SetHeight(3)
    r.bar:SetPoint("LEFT", r.guide, "LEFT", 0, 0)
    r.time = Text(r, "italic", 13.5, "RIGHT")
    r.time:SetPoint("RIGHT", 0, 0)
    r.time:SetWidth(F.timeW - 4)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if self.data and self.data.lines then TL.TipLines("fight:" .. i, self.data.name, self.data.lines) end
    end)
    r:SetScript("OnLeave", function() TL.LeavePerson("fight:" .. i) end)
    fightRows[i] = r
    return r
end
-- the height the block would take (0: none)
function TL.FightsH(tale)
    local list = tale and tale.fights or {}
    if #list < 2 then return 0 end
    return 16 + #list * TL.FIGHTS.rowH + 2
end
function TL.LayFights(tale, y)
    for _, r in ipairs(fightRows) do r:Hide() end
    TL.fightHead:Hide()
    local list = tale and tale.fights or {}
    if y == nil or #list < 2 then return 0 end
    local F = TL.FIGHTS
    Place(TL.fightHead, y)
    TL.fightHead:Show()
    local most = N(list[1].dur, 1)
    local full = (R.w - 24) - F.nameW - F.stamp - 10 - F.timeW
    for i, d in ipairs(list) do
        local r = FightRow(i)
        r.data = d
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", right, "TOPLEFT", 12, -(y + 16 + (i - 1) * F.rowH))
        r.name:SetText(d.name or "")
        r.stamp:SetTexture(ART .. ((ns.tale.STAMP and ns.tale.STAMP[d.outcome or ""]) or "ink-boss-clean.png"))
        r.bar:SetWidth(math.max(4, math.floor(full * N(d.dur, 0) / most + 0.5)))
        r.time:SetText("|cff" .. TL.MUTED .. (ns.tale.Span and ns.tale.Span(d.dur) or "") .. "|r")
        r:Show()
    end
    return TL.FightsH(tale)
end

-- ---------------------------------------------------------
-- The spoils
-- ---------------------------------------------------------
-- The best find large, in the big rim: its name in its rarity's ink, whose
-- it is and which lord it came from, the handwritten words under them; the
-- next three side by side under it; "and N more finds" under them, right.
-- (A FontString given a height lower than its font's line draws nothing,
-- so no line here has a set height: only a width, one line, cut with dots.)
TL.SPOILS = { big = 52, size = 26, bigH = 60, smallH = 46 }
TL.spoilsHead = Header("~ SPOILS ~")
TL.spoils = {}
local function SpoilLine(s, kind, size, x, w)
    local fs = Text(s, kind, size)
    fs:SetWordWrap(false)
    fs:SetWidth(w)
    fs.x = x
    return fs
end
for i = 1, 4 do
    local s = CreateFrame("Button", nil, right)
    local big = i == 1
    local SP = TL.SPOILS
    local size = big and SP.big or SP.size
    if big then s:SetSize(R.w - 24, SP.bigH) else s:SetSize(math.floor(R.w / 3) - 6, SP.smallH) end
    s.big = big
    -- (the square icon never shows past its ring: a round cut, the icon's
    -- own border trimmed, inside the ring's opening)
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetSize(size * 0.74, size * 0.74)
    if big then s.icon:SetPoint("CENTER", s, "LEFT", size / 2 + 2, 0)
    else s.icon:SetPoint("CENTER", s, "TOPLEFT", size / 2 + 2, -(size / 2 + 2)) end
    s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if s.CreateMaskTexture then
        pcall(function()
            local m = s:CreateMaskTexture()
            m:SetAllPoints(s.icon)
            m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            s.icon:AddMaskTexture(m)
            s.round = true
        end)
    end
    -- (with no round cut, the whole square fits inside the ring's opening)
    if not s.round then s.icon:SetSize(size * 0.42, size * 0.42) end
    s.rim = Tex(s, big and "rim-large.png" or "rim-small.png", "OVERLAY")
    s.rim:SetSize(size, size)
    s.rim:SetPoint("CENTER", s.icon, "CENTER")
    local x = size + (big and 14 or 6)
    local w = s:GetWidth() - x - 2
    s.name = SpoilLine(s, "body", big and 20 or 14, x, w)
    s.name:SetPoint("TOPLEFT", s, "TOPLEFT", x, big and -2 or -1)
    -- (1.1.0 polish: a side find's name is never cut to a few letters; it
    -- may take two lines, its owner under it)
    if not big then
        s.name:SetWordWrap(true)
        if s.name.SetMaxLines then s.name:SetMaxLines(2) end
    end
    s.who = SpoilLine(s, "italic", big and 14.5 or 13.5, x, w)
    s.who:SetPoint("TOPLEFT", s.name, "BOTTOMLEFT", 0, big and -1 or 0)
    if big then
        -- (a third line only for a fact: put on at once, a roll you
        -- needed too, how far its set has come; Ledger v2, never a slogan)
        s.words = SpoilLine(s, "italic", 15, x, w)
        s.words:SetPoint("TOPLEFT", s.who, "BOTTOMLEFT", 0, -1)
        s.words:SetTextColor(0.557, 0.227, 0.078)
    end
    -- while the game looks an icon up: the item's first letter in its ink
    s.letter = Text(s, "title", big and 22 or 14, "CENTER")
    s.letter:SetPoint("CENTER", s.icon, "CENTER", 0, 0)
    s:SetScript("OnEnter", function(self)
        local it = self.item
        if not it then return end
        local extra = it.who and { it.who .. "'s" } or nil
        -- (19 Dec: on the book's own parchment, never the game's dark tooltip)
        UI.PaperItemTip(self, it.link, extra, it.name)
    end)
    s:SetScript("OnLeave", function() UI.HideItemTip() end)
    -- shift-click puts the item in your own chat box, as from a bag
    s:SetScript("OnClick", function(self)
        local link = self.item and self.item.link
        if link and link:find("|Hitem:", 1, true) and HandleModifiedItemClick then pcall(HandleModifiedItemClick, link) end
    end)
    s:Hide()
    TL.spoils[i] = s
end
TL.moreSpoils = CreateFrame("Button", nil, right)
TL.moreSpoils:SetSize(200, 16)
TL.moreSpoils.text = Text(TL.moreSpoils, "italic", 14, "RIGHT")
TL.moreSpoils.text:SetPoint("TOPRIGHT")
TL.moreSpoils.text:SetWidth(200)
TL.moreSpoils.text:SetWordWrap(false)
TL.moreSpoils:SetScript("OnEnter", function(self)
    local rest = TL.tale and TL.tale.restSpoils
    if not (rest and #rest > 0) then return end
    -- (19 Dec: on the book's own parchment slip)
    local most, lines = ns.tale.SPOILS_LIST, {}
    for i = 1, math.min(#rest, most) do
        local it = rest[i]
        lines[#lines + 1] = tostring(it.name) .. (it.who and (" - " .. it.who) or "")
    end
    if #rest > most then lines[#lines + 1] = ns.tale.More(#rest - most) end
    UI.Tooltip(self, "The rest of the spoils", unpack(lines))
end)
TL.moreSpoils:SetScript("OnLeave", function() UI.HideTooltip() end)
-- a run with no finds worth showing: the words kept, the moments
-- remembered or the road taken stand here instead (Stories/TaleFailover.lua
-- chooses and words the rows; this only draws them). No set height: a
-- width, and six lines at most.
TL.lower = Text(right, "body", 15)
TL.lower:SetWidth(R.w - 28)
if TL.lower.SetSpacing then TL.lower:SetSpacing(3) end
if TL.lower.SetMaxLines then TL.lower:SetMaxLines(6) end
TL.lower:Hide()

local INK = ns.QUALITY_INK
-- Lays the spoils block with its head at y; returns the height it took
function TL.LaySpoils(tale, y)
    y = y or TL.spoilsY or 400
    TL.spoilsY = y
    local SP = TL.SPOILS
    TL.CONTESTED = TL.CONTESTED or "you rolled for it too"
    for i, s in ipairs(TL.spoils) do
        local it = tale.spoils[i]
        s:ClearAllPoints()
        if s.big then
            s:SetPoint("TOPLEFT", right, "TOPLEFT", 12, -(y + 16))
        else
            local colW = math.floor(R.w / 3)
            s:SetPoint("TOPLEFT", right, "TOPLEFT", (i - 2) * colW + 4, -(y + 16 + SP.bigH + 4))
        end
        if it then
            local ink = INK[it.q] or INK[1]
            s.icon:SetTexture(it.icon or (ART .. "ink-wash.png"))
            if ns.SelfCheckSeen then
                ns.SelfCheckSeen("spoil icon in ring", string.format("%s icon %d %s, ring %d", s.big and "big" or "small",
                    math.floor(tonumber(s.icon:GetWidth()) or 0), s.round and "round" or "square", math.floor(tonumber(s.rim:GetWidth()) or 0)))
            end
            -- (the ring in the item's rarity colour; plain and poor items keep the brass)
            local hex = (tonumber(it.q) or 1) >= 2 and ns.QUALITY_HEX[it.q] or nil
            if s.rim.SetDesaturated then s.rim:SetDesaturated(hex ~= nil) end
            if hex then
                s.rim:SetVertexColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255)
            else
                s.rim:SetVertexColor(1, 1, 1)
            end
            -- (never an icon with no title: the recorded name stands in)
            local title = tostring(it.name or "")
            if title == "" or title == "?" then title = "A find from the road" end
            it.name = title
            s.letter:SetText(it.icon and "" or ("|cff" .. ink .. (title:match("%a") or "?"):upper() .. "|r"))
            s.name:SetText("|cff" .. ink .. title .. "|r")
            local who = it.who
            if s.big and who then
                who = who .. "'s" .. ((it.source or "") ~= "" and (", " .. it.source) or "")
            end
            -- (1.1.0: a roll you needed too and lost to them)
            if who and it.contested then who = who .. (s.big and "; " or ", ") .. TL.CONTESTED end
            -- (how far the set has come with it; a set made whole says so)
            local sp = it.setProgress
            if type(sp) == "table" and sp.whole then
                who = (who and (who .. ", ") or "") .. "the set made whole"
            elseif type(sp) == "table" and tonumber(sp.count) and tonumber(sp.total) then
                who = (who and (who .. ", ") or "") .. sp.count .. " of " .. sp.total .. " of the set"
            end
            s.who:SetText(who and ("|cff" .. TL.MUTED .. who .. "|r") or "")
            if s.words then s.words:SetText(ns.tale.HeroFact and ns.tale.HeroFact(it) or "") end
            s.item = it
            s:Show()
        else
            s.item = nil
            s:Hide()
        end
    end
    -- with no finds the head and the rows are the block the tale chose
    local lines = {}
    if #tale.spoils == 0 then
        for _, r in ipairs(type(tale.page2Rows) == "table" and tale.page2Rows or {}) do
            if type(r) == "table" and type(r.line) == "string" and r.line ~= "" then lines[#lines + 1] = r.line end
        end
    end
    local head = (#tale.spoils > 0 and tale.spoilsHead) or (#lines > 0 and tale.page2Head) or nil
    TL.spoilsHead:SetText("|cff" .. TL.RED .. "~ " .. tostring(head or "Spoils"):upper() .. " ~|r")
    Place(TL.spoilsHead, y)
    TL.spoilsHead:SetShown(head ~= nil)
    TL.lower:ClearAllPoints()
    TL.lower:SetPoint("TOPLEFT", right, "TOPLEFT", 14, -(y + 20))
    TL.lower:SetText(table.concat(lines, "\n"))
    TL.lower:SetShown(#lines > 0 and head ~= nil)
    TL.moreSpoils:ClearAllPoints()
    TL.moreSpoils:SetPoint("TOPRIGHT", right, "TOPRIGHT", -6, -(y + 16 + SP.bigH + 4 + SP.smallH))
    TL.moreSpoils.text:SetText((tale.moreText or "") ~= "" and ("|cff" .. TL.MUTED .. tale.moreText .. "|r") or "")
    TL.moreSpoils:SetShown((tale.moreSpoils or 0) > 0)
    if head == nil then return 0 end
    if #tale.spoils > 0 then return 16 + SP.bigH + 4 + SP.smallH + ((tale.moreSpoils or 0) > 0 and 18 or 0) end
    return 20 + N(TL.lower:GetStringHeight(), 0) + 4
end

-- ---------------------------------------------------------
-- Remembered from before, at the foot
-- ---------------------------------------------------------
TL.BEFORE_TOP = 40
TL.before = Text(right, "body", 14.5, "CENTER")
TL.before:SetPoint("TOP", right, "BOTTOM", 0, TL.BEFORE_TOP)
TL.before:SetWidth(R.w - 30)
TL.beforeRule = right:CreateTexture(nil, "ARTWORK")
TL.beforeRule:SetColorTexture(0.60, 0.48, 0.23, 0.6)
TL.beforeRule:SetSize(math.floor(R.w * 0.7), 1)
TL.beforeRule:SetPoint("BOTTOM", right, "BOTTOM", 0, TL.BEFORE_TOP + 4)
TL.On("scene", function(i)
    TL.LightRibbon(i)
    local before = TL.tale and TL.tale.scenes[i] and TL.tale.scenes[i].before
    TL.before:SetText(before and ("|cff" .. TL.MUTED .. "Remembered from before:|r |cff" .. TL.MUTED .. before .. "|r") or "")
    TL.beforeRule:SetShown(before ~= nil)
end)

-- ---------------------------------------------------------
-- The page, laid from the top
-- ---------------------------------------------------------
-- the pieces of the older page, put away under the run ledger
function TL.ShowOldLedger(on)
    if on then return end
    TL.rbHead:Hide()
    rbBox:Hide()
    TL.roadHead:Hide()
    TL.companyHead:Hide()
    for _, r in ipairs(people) do r:Hide() end
    if TL.CompanyFoot then TL.CompanyFoot(nil, 0) end
    TL.LayFights(nil)
    for _, sp in ipairs(TL.spoils) do sp:Hide() end
    TL.spoilsHead:Hide()
    TL.lower:Hide()
    TL.moreSpoils:Hide()
end
function TL.LayLedger(tale, st)
    -- (1.1.0, Ledger v2: every two-page tale's Page 2 is the run ledger,
    -- UI_TalePace.lua: a dungeon, a day in the world, a raid night, an old
    -- book; its pieces and these never stand together. This page stays for a
    -- tale whose ledger could not be read.)
    local v2 = type(tale.ledger) == "table" and not tale.isFieldNote and TL.LayLedgerV2 ~= nil
    TL.ShowOldLedger(not v2)
    if v2 then
        TL.ClearMiddles(nil)
        return TL.LayLedgerV2(tale, st)
    end
    if TL.HideLedgerV2 then TL.HideLedgerV2() end
    TL.fact:Show()
    -- the title on one line, a little smaller if it must; a long one on
    -- two lines at the smallest size, and then the line under it keeps to
    -- one line; never into the page's curl
    local tw = R.w - 54 - TL.CURL
    local one = false
    if TL.title.SetMaxLines then TL.title:SetMaxLines(2) end
    for _, size in ipairs(TL.TITLE_SIZES) do
        Font(TL.title, "title", size)
        TL.title:SetText(tale.title)
        if TL.Unbounded(TL.title) <= tw then one = true break end
    end
    if TL.fact.SetMaxLines then TL.fact:SetMaxLines(one and 3 or 2) end
    TL.fact:SetText("|cff" .. TL.MUTED .. tale.fact .. "|r")
    local icon = ns.GetAdventureIcon and ns.GetAdventureIcon(st)
    TL.emblem:SetTexture(icon)
    TL.emblem:SetShown(icon ~= nil)
    -- (1.1.0: a verdict of two or three lines is never cut; the page below
    -- moves down by what it takes beyond the room kept for it)
    local head = math.ceil(2 + N(TL.title:GetStringHeight(), 30) + 3 + N(TL.fact:GetStringHeight(), 18) + 10)
    local y = math.max(G.top, math.min(head, G.top + 40))
    local ribbonTop = y
    local ok = TL.LayRibbon(tale.ribbon, tale.runSecs)
    TL.rbHead:SetShown(ok)
    rbBox:SetShown(ok)
    if ok then
        Place(TL.rbHead, y)
        rbBox:ClearAllPoints()
        rbBox:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -(y + 16))
        -- (6 to 8 px more air before the lords' label than between the rest)
        y = y + 16 + G.ribbonH + G.gap + G.extra
    end
    local h = LayMiddle(tale, y)
    if h > 0 then y = y + h + G.gap end
    -- (the longest fights stand under the lords when the page has room
    -- for them above "Remembered from before"; laid once without them to
    -- see)
    local afterMiddle = y
    TL.LayFights(nil)
    -- (1.4, package 2C: the column is 34 shorter than the old page. What
    -- does not fit above "Remembered from before" folds: fewer company rows,
    -- down to three; the longest fights only where there is room)
    local limit = R.h - TL.BEFORE_TOP - 8
    local blocks = {}
    local function Rest(top)
        blocks = {}
        local yy = top
        local hh = LayCompany(tale, yy)
        if hh > 0 then blocks[#blocks + 1] = { name = "company", y = yy, h = hh } yy = yy + hh + G.gap end
        hh = TL.LaySpoils(tale, yy)
        if hh > 0 then blocks[#blocks + 1] = { name = "spoils", y = yy, h = hh } end
        return yy + hh
    end
    local keepRows = G.companyMax
    TL.rightFolded = {}
    local bottom = Rest(afterMiddle)
    while bottom > limit and G.companyMax > 3 and #(tale.party or {}) > G.companyMax - 1 do
        G.companyMax = G.companyMax - 1
        TL.rightFolded[#TL.rightFolded + 1] = "company to " .. G.companyMax .. " rows"
        bottom = Rest(afterMiddle)
    end
    local fh = TL.FightsH(tale)
    if fh > 0 and bottom + fh + G.gap <= limit then
        TL.LayFights(tale, afterMiddle)
        bottom = Rest(afterMiddle + fh + G.gap)
        table.insert(blocks, 1, { name = "fights", y = afterMiddle, h = fh })
    end
    G.companyMax = keepRows
    TL.before:SetText("")
    TL.beforeRule:Hide()
    -- (what was laid, for the self-check: "tale right short")
    TL.rightBlocks = {}
    local function Add(name, yy, hh) TL.rightBlocks[#TL.rightBlocks + 1] = { name = name, y = math.floor(yy), h = math.ceil(hh) } end
    Add("title", 0, math.min(head, ribbonTop))
    if ok then Add("way of it", ribbonTop, 16 + G.ribbonH) end
    if h > 0 then Add("middle", afterMiddle - h - G.gap, h) end
    for _, b in ipairs(blocks) do Add(b.name, b.y, b.h) end
    TL.ledgerUsed = math.ceil(bottom)
    if TL.SeeRight then TL.SeeRight("short", { body = 15, name = 17, caption = 12, kicker = 12 }) end
end
