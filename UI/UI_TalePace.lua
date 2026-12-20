local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- A dungeon's Page 2 as the run ledger (1.1.0, Ledger v2, Neon's spec of
-- 10 Dec, laid out as the approved spread mockups/two-pager-spread-v2.html,
-- trimmed about 30 px). No title here: the left page's kicker names the
-- place and the night. From the top, each block laid from a running top:
--   * the vital strip: five cells, a big number over a small word (1h 47m
--     in the place, 6/6 bosses down, 1 wipe, 5 falls, 3 level-ups);
--   * The pace of it: a row for each boss that fell and each wipe, in order:
--     the name, an inked bar as long as the fight, its length, falls, an
--     ember star for a step in growing at that fight, the crown on the last
--     lord; a wipe is a red row with the crimson spike;
--   * Run highlights: up to six, one a row, with a dotted leader;
--   * The company: a role mark, the name in class ink, one factual tag and
--     small counts (level, falls, finds, lines said);
--   * Spoils: the best find on its pinned slip, three more under it with a
--     dotted leader, "and N more finds".
-- Plain numbers on this page only (Page 1 keeps the in-character telling).
-- Nothing here is saved. The data is tale.ledger (Stories/TaleReckoning.lua);
-- since 1.1.0 every two-page tale has it: a day in the world (a bar for each
-- place), a raid night (a lord still standing is an open bar, "14% left";
-- "and N others of the host" under the company) and a book whose run is no
-- longer kept (even bars, no times; an empty count column is left out).
-- What the pieces do on the other page is UI_TaleWiring.lua's: they fire
-- the ribbon's hooks ("ribbon:enter" / "ribbon:leave").
-- =========================================================
local N, Text, Tex, Font = TL.N, TL.Text, TL.Tex, TL.Font
local ART = TL.ART
local R = TL.RIGHT
local right = TL.right
local T = ns.tale

-- ---------------------------------------------------------
-- The new art (the author's six pictures, in Media/Tale since 10 Dec).
-- ready = false puts every piece back on its shipped stand-in: one table,
-- one switch.
-- ---------------------------------------------------------
TL.V2_ART = {
    ready = true,
    files = { roleTank = "ink-role-tank.png", roleHeal = "ink-role-heal.png", roleDps = "ink-role-dps.png",
        bar = "bar-ink.png", spike = "ink-wipe-spike.png", slip = "slip-spoil.png" },
    -- (nil: a plain ink fill, or the class dot for a role)
    fallback = { bar = nil, spike = "ink-down.png", slip = "slip-long.png" },
}
function TL.V2Art(key)
    local A = TL.V2_ART
    if A.ready and A.files[key] then return ART .. A.files[key] end
    local fb = A.fallback[key]
    return fb and (ART .. fb) or nil
end
TL.ROLE_ART = { TANK = "roleTank", HEALER = "roleHeal", DAMAGER = "roleDps", DPS = "roleDps" }

-- how the page stands (px), after the approved spread (mockups/
-- two-pager-spread-v2.html, 10 Dec) trimmed by about 30 px; the whole must
-- end inside the budget.
-- (1.4, wave 2, package 2C) The page is now the book's right column,
-- TL.RIGHT: 512 wide (was 412) and 675 high (34 less: the head strip moved
-- onto the paper above it). The width goes to the pieces: the vital strip
-- spans the whole column, the pace's names and bars, the company's names
-- and tags get longer; the words are a size larger (body 14 -> 15) and no
-- caption is under 12. The height is the column's, less the foot where
-- "Remembered from before" stands: what does not fit folds (TL.V2_FOLDS).
TL.V2 = {
    top = 4,
    vit = { num = 23, cap = 12.5, h = 46, gap = 8 },
    kicker = 19, kickSize = 14.5, gap = 6,
    pace = { rowH = 21, minRowH = 16, maxH = 190, x0 = 176, barH = 11, barMax = 236, labelSize = 13.5, labelMin = 12 },
    hlRow = 21, hlMax = 6, hlCols = 1, hlColGap = 16,
    row = 23, rowsMax = 5, nameX = 24, nameW = 138, tagX = 168, badgeW = 38,
    hero = 64, small = 19, smallMax = 3,
}
local V = TL.V2
local W = R.w - 8 - (TL.WAY_LANE or 0)  -- short of the right edge and the Way Map tab's lane
V.vit.w = W
-- the page's height for the blocks: the column, less the foot line
V.budget = R.h - (TL.BEFORE_TOP or 40) - 4
local INK_REST = { 0.23, 0.15, 0.09, 0.85 }
local INK_LIT = { 0.86, 0.42, 0.16, 1 }
local CRIMSON = { 0.62, 0.12, 0.08, 1 }
local HOT = { 0.85, 0.62, 0.20, 0.14 }
TL.BAR_ALPHA = 0.5

local v2 = CreateFrame("Frame", nil, right)
v2:SetAllPoints(right)
v2:Hide()
TL.v2 = v2
if ns.WatchFrame then ns.WatchFrame(v2, "tale ledger v2") end

local function Solid(parent, layer, c)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(UI.SOLID_TEX)
    if c then t:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
    return t
end
local function Dot(parent, size, c)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    t:SetSize(size, size)
    if c then t:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
    return t
end
-- a dotted leader between a label and its value (clipped by its anchors)
TL.LEADER = string.rep(". ", 60)
local function Leader(parent)
    local fs = Text(parent, "body", 12)
    fs:SetWordWrap(false)
    fs:SetText("|cff" .. TL.MUTED .. TL.LEADER .. "|r")
    fs:SetAlpha(0.5)
    return fs
end
local function Width(fs) return math.ceil(TL.Unbounded(fs)) end

-- ---------------------------------------------------------
-- A kicker: the heading in the book's small capitals, red, a hairline after
-- ---------------------------------------------------------
local kickers = {}
local function Kicker(key, label)
    local k = kickers[key]
    if k then return k end
    k = {}
    k.text = Text(v2, "title", V.kickSize)
    k.text:SetWordWrap(false)
    k.text:SetText("|cff" .. TL.RED .. label .. "|r")
    k.rule = Solid(v2, "ARTWORK", { 0.60, 0.48, 0.23, 0.55 })
    k.rule:SetHeight(1)
    function k.Place(y, text)
        if text then k.text:SetText("|cff" .. TL.RED .. text .. "|r") end
        k.text:ClearAllPoints()
        k.text:SetPoint("TOPLEFT", v2, "TOPLEFT", 0, -y)
        k.rule:ClearAllPoints()
        k.rule:SetPoint("TOPLEFT", v2, "TOPLEFT", math.min(R.w - 40, Width(k.text) + 8), -(y + 8))
        k.rule:SetPoint("TOPRIGHT", v2, "TOPLEFT", W, -(y + 8))
        k.text:Show()
        k.rule:Show()
    end
    function k.Hide() k.text:Hide() k.rule:Hide() end
    kickers[key] = k
    return k
end

-- a key under the mouse: its slip, and the moment on the other pages
local function Enter(self)
    local d = self.data
    if not d then return end
    if d.lines and #d.lines > 0 and not (d.kind == "level" and d.who) then TL.TipLines(self.slip, d.title or "", d.lines) end
    if (d.t or d.scene) and not d.untimed then TL.Fire("ribbon:enter", d, self.slipN) end
end
local function Leave(self)
    TL.LeavePerson(self.slip)
    local d = self.data
    if d and (d.t or d.scene) and not d.untimed then TL.Fire("ribbon:leave", d, self.slipN) end
end

-- ---------------------------------------------------------
-- Zone 1: the vital strip, a big number over a small italic word in each
-- cell, a hairline between the cells and one under them
-- ---------------------------------------------------------
TL.VITAL_WORDS = { time = { "in the place" }, bosses = { "boss down", "bosses down" }, wipes = { "wipe", "wipes" },
    falls = { "fall", "falls" }, levels = { "level-up", "level-ups" } }
local NUM_INK = { wipes = TL.RED, falls = TL.RED }
local vitals, vSeps = {}, {}
local vRule = Solid(v2, "ARTWORK", { 0.60, 0.48, 0.23, 0.55 })
vRule:SetHeight(1)
local function Vital(i)
    local b = vitals[i]
    if b then return b end
    b = CreateFrame("Button", nil, v2)
    b:SetHeight(V.vit.h - 4)
    b.num = Text(b, "body", V.vit.num, "CENTER")
    b.num:SetPoint("TOP", b, "TOP", 0, 0)
    b.num:SetWordWrap(false)
    b.cap = Text(b, "italic", V.vit.cap, "CENTER")
    b.cap:SetPoint("TOP", b.num, "BOTTOM", 0, -2)
    b.cap:SetWordWrap(false)
    b:SetScript("OnEnter", function(self)
        local d = self.data
        if d and d.lines then TL.TipLines("vital:" .. i, d.title or d.text, d.lines) end
    end)
    b:SetScript("OnLeave", function() TL.LeavePerson("vital:" .. i) end)
    vitals[i] = b
    return b
end
-- "52m" and "in the place"; "4/4 Bosses" and "bosses down"
function TL.VitalParts(d)
    local text = tostring(d.text or "")
    if d.key == "time" then return text, TL.VITAL_WORDS.time[1] end
    local num = text:match("^(%S+)") or text
    local words = TL.VITAL_WORDS[d.key]
    if not words then return num, (text:match("^%S+%s+(.*)$") or ""):lower() end
    local n = tonumber(num) or tonumber(num:match("^(%d+)")) or 2
    return num, (n == 1 and words[1]) or words[2] or words[1]
end
local function LayVitals(list, y)
    for _, b in ipairs(vitals) do b:Hide() end
    for _, s in ipairs(vSeps) do s:Hide() end
    vRule:Hide()
    if type(list) ~= "table" or #list == 0 then return 0, nil end
    local weight = 0
    for i = 1, #list do weight = weight + (i == 1 and 1.35 or 1) end
    -- (a size smaller while a number or a word does not fit its cell)
    local size = V.vit.num
    local x = 0
    for i, d in ipairs(list) do
        local b = Vital(i)
        b.data = d
        local w = math.floor(V.vit.w * (i == 1 and 1.35 or 1) / weight)
        local num, cap = TL.VitalParts(d)
        Font(b.num, "body", V.vit.num)
        b.num:SetText("|cff" .. (NUM_INK[d.key] and N(tonumber(num), 1) > 0 and NUM_INK[d.key] or "2f2014") .. num .. "|r")
        if Width(b.num) > w - 4 then Font(b.num, "body", V.vit.num - 4) size = V.vit.num - 4 end
        b.cap:SetText("|cff" .. TL.MUTED .. cap .. "|r")
        b.num:SetWidth(w)
        b.cap:SetWidth(w)
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", v2, "TOPLEFT", x, -y)
        b:EnableMouse(d.lines ~= nil)
        b:Show()
        if i > 1 then
            local s = vSeps[i] or Solid(v2, "ARTWORK", { 0.42, 0.32, 0.21, 0.35 })
            vSeps[i] = s
            s:SetWidth(1)
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", v2, "TOPLEFT", x, -(y + 5))
            s:SetHeight(V.vit.h - 12)
            s:Show()
        end
        x = x + w
    end
    vRule:ClearAllPoints()
    vRule:SetPoint("TOPLEFT", v2, "TOPLEFT", 0, -(y + V.vit.h - 1))
    vRule:SetWidth(V.vit.w)
    vRule:Show()
    return y + V.vit.h, size
end

-- ---------------------------------------------------------
-- Zone 2: the pace of it. One row for each boss that fell and each wipe,
-- in the order they came: the name, then an inked bar as long as the fight,
-- its length, a red dot for falls, an ember star for a step in growing at
-- that fight, the crown on the last lord. A wipe is a red row with the
-- crimson spike, the foe and how far in.
-- ---------------------------------------------------------
local P = V.pace
local pace = CreateFrame("Frame", nil, v2)
pace:SetSize(W, P.rowH)
TL.paceBox = pace
local axis = Solid(pace, "BACKGROUND", { 0.42, 0.32, 0.21, 0.5 })
axis:SetWidth(1)
axis:SetPoint("TOPLEFT", pace, "TOPLEFT", P.x0, 0)
axis:SetPoint("BOTTOMLEFT", pace, "BOTTOMLEFT", P.x0, 0)
TL.paceBars, TL.paceSpikes, TL.paceStars = {}, {}, {}
local slipSeq = 0
local function Hot(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    slipSeq = slipSeq + 1
    b.slipN = "pace" .. slipSeq
    b.slip = "ribbon:" .. b.slipN
    b:SetScript("OnEnter", function(self)
        self.hover = true
        TL.LightPace(TL.at)
        Enter(self)
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        TL.LightPace(TL.at)
        Leave(self)
    end)
    b:SetScript("OnClick", function(self)
        local d = self.data
        if TL.hoverOnly then return end
        if d and d.kind == "level" and d.who then TL.Fire("level:click", d.who) end
    end)
    return b
end
-- a row: the whole width answers the mouse
local function Row(b)
    b.hl = Solid(b, "BACKGROUND", HOT)
    b.hl:SetAllPoints()
    b.hl:Hide()
    b.label = Text(b, "title", P.labelSize)
    b.label:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.label:SetWidth(P.x0 - 6)
    b.label:SetWordWrap(false)
    b.note = Text(b, "italic", 13.5)
    b.note:SetWordWrap(false)
end
local function Bar(i)
    local b = TL.paceBars[i]
    if b then return b end
    b = Hot(pace, W, P.rowH)
    Row(b)
    b.fill = b:CreateTexture(nil, "ARTWORK")
    b.fill:SetPoint("LEFT", b, "LEFT", P.x0 + 1, 0)
    b.fill:SetHeight(P.barH)
    b.time = Text(b, "body", 14.5)
    b.time:SetWordWrap(false)
    b.dot = Dot(b, 7)
    b.crown = Tex(b, "ink-crown.png", "OVERLAY")
    b.crown:SetSize(15, 15)
    -- (a lord still standing: an open bar, its outline only)
    b.edges = {}
    for k = 1, 4 do b.edges[k] = Solid(b, "ARTWORK", CRIMSON) b.edges[k]:Hide() end
    TL.paceBars[i] = b
    return b
end
-- (the author 10 Dec, second look: a wipe reads as one: the crimson skull, a thin
-- crimson dashed line, then "everyone fell, 55m in")
TL.WIPE_MARK = { skull = 16, dash = 5, gap = 3, dashes = 6 }
local function Spike(i)
    local s = TL.paceSpikes[i]
    if s then return s end
    s = Hot(pace, W, P.rowH)
    Row(s)
    local M = TL.WIPE_MARK
    s.tex = Tex(s, "ink-death.png", "ARTWORK")
    s.tex:SetSize(M.skull, M.skull)
    s.tex:SetPoint("LEFT", s, "LEFT", P.x0 + 4, 0)
    s.dashes = {}
    for k = 1, M.dashes do
        local d = Solid(s, "ARTWORK", CRIMSON)
        d:SetSize(M.dash, 1.5)
        d:SetPoint("LEFT", s.tex, "RIGHT", 4 + (k - 1) * (M.dash + M.gap), 0)
        s.dashes[k] = d
    end
    s.note:SetPoint("LEFT", s.tex, "RIGHT", 4 + M.dashes * (M.dash + M.gap) + 4, 0)
    TL.paceSpikes[i] = s
    return s
end
local function Star(i)
    local s = TL.paceStars[i]
    if s then return s end
    s = Hot(pace, 48, P.rowH)
    s.tex = Tex(s, "ink-star.png", "ARTWORK")
    s.tex:SetSize(14, 14)
    s.tex:SetPoint("LEFT", s, "LEFT", 0, 0)
    s.text = Text(s, "italic", 13.5)
    s.text:SetPoint("LEFT", s.tex, "RIGHT", 2, 0)
    s.text:SetWordWrap(false)
    TL.paceStars[i] = s
    return s
end
-- the colour of a piece: ember while it is under the mouse or its scene is read
local function Paint(b)
    local lit = b.hover or b.lit
    if b.hl then b.hl:SetShown(lit and true or false) end
    if b.fill then
        -- (the author 10 Dec: the inked bar read too dark; it stands at half ink)
        local c = lit and { 1, 0.62, 0.35, 0.85 } or (b.hard and { 1, 0.55, 0.35, 0.7 }) or { 1, 1, 1, TL.BAR_ALPHA }
        if not TL.V2Art("bar") then c = lit and INK_LIT or INK_REST end
        b.fill:SetVertexColor(c[1], c[2], c[3], c[4])
    elseif b.tex and b.data and b.data.kind == "wipe" then
        local c = lit and INK_LIT or CRIMSON
        b.tex:SetVertexColor(c[1], c[2], c[3], c[4])
    elseif b.tex then
        b.tex:SetVertexColor(1, lit and 0.45 or 0.62, lit and 0.18 or 0.40)
    end
end
-- Lights the pieces of the scene being read (nil: none); one under the mouse wins
function TL.LightPace(i, kind)
    if not pace:IsShown() then return end
    local all = {}
    for _, list in ipairs({ TL.paceBars, TL.paceSpikes, TL.paceStars }) do
        for _, b in ipairs(list) do if b:IsShown() then all[#all + 1] = b end end
    end
    local hovered
    for _, b in ipairs(all) do if b.hover then hovered = b end end
    for _, b in ipairs(all) do
        local d = b.data
        b.lit = (hovered == nil) and i ~= nil and d ~= nil and d.scene == i and (kind == nil or d.kind == kind) or false
        Paint(b)
    end
end
-- the rows in the order they came (bars and wipes), each level at the
-- fight nearest its moment
function TL.PaceRows(p)
    local rows = {}
    for _, d in ipairs(p.bars or {}) do rows[#rows + 1] = { kind = "boss", d = d, t = N(d.t, 0), levels = type(d.levels) == "table" and d.levels or {} } end
    for _, d in ipairs(p.wipes or {}) do rows[#rows + 1] = { kind = "wipe", d = d, t = N(d.t, 0) } end
    table.sort(rows, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.kind == "boss" and b.kind ~= "boss" end)
    return rows
end
local STAR_W, FALL_W, CROWN_W = 60, 56, 18
-- (1.1.0, every kind) a bar's kind: "boss" a lord that fell, "wall" a raid's
-- lord still standing (an open bar, "14% left"), "place" a stretch of a day
-- in the world; an untimed bar (an old book) is even, with no time beside it
TL.UNTIMED_W = 90
TL.WALL_FILL = 0.16
local function Note(d)
    local falls, wipes = N(d.falls, 0), N(d.wipes, 0)
    if falls > 0 then return falls .. (falls == 1 and " fall" or " falls") end
    if wipes > 0 then return wipes .. (wipes == 1 and " wipe" or " wipes") end
    return nil
end
local function TimeText(d)
    if d.kind == "wall" then return d.left and (d.left .. "% left") or "standing" end
    return d.dur and T.Span(d.dur) or nil
end
local function Extras(r, timeW)
    local d = r.d
    return 8 + timeW + 8 + (Note(d) and FALL_W or 0) + (#r.levels > 0 and STAR_W or 0) + (d.final and CROWN_W or 0)
end
-- the scale group of a bar: a place's hours never shrink a lord's minutes
local function Group(d) return d.kind == "place" and "place" or "fight" end
-- draws the chart; false when the run has no bar to draw
function TL.LayPace(p, hardest)
    for _, list in ipairs({ TL.paceBars, TL.paceSpikes, TL.paceStars }) do
        for _, b in ipairs(list) do b:Hide() b.hover, b.lit = false, false end
    end
    TL.paceSeen = { bars = 0, wipes = 0, stars = 0, labels = 0, tallest = 0, rows = 0, rowH = 0, places = 0, walls = 0, untimed = 0 }
    if type(p) ~= "table" or type(p.bars) ~= "table" or #p.bars == 0 or (N(p.secs, 0) <= 0 and not p.untimed) then return false, 0 end
    local rows = TL.PaceRows(p)
    local rowH = math.max(P.minRowH, math.min(P.rowH, math.floor(P.maxH / math.max(1, #rows))))
    -- one scale for the bars of a group: the longest and what stands after it fit the row
    local probe = Bar(1)
    local scaleOf = {}
    for _, r in ipairs(rows) do
        if r.kind == "boss" and N(r.d.dur, 0) > 0 and not r.d.untimed then
            probe.time:SetText(TimeText(r.d) or "")
            local room = W - P.x0 - Extras(r, Width(probe.time))
            local s = math.max(1, room) / r.d.dur
            local g = Group(r.d)
            if not scaleOf[g] or s < scaleOf[g] then scaleOf[g] = s end
        end
    end
    local mostOf = {}
    for _, d in ipairs(p.bars) do local g = Group(d) mostOf[g] = math.max(mostOf[g] or 0, N(d.dur, 0)) end
    for g, most in pairs(mostOf) do if most > 0 then scaleOf[g] = math.min(scaleOf[g] or 1, P.barMax / most) end end
    local nb, nw, ns, y = 0, 0, 0, 0
    local art = TL.V2Art("bar")
    for _, r in ipairs(rows) do
        local d = r.d
        if r.kind == "boss" then
            nb = nb + 1
            local b = Bar(nb)
            b.data, b.hard = d, hardest ~= nil and d.name == hardest
            b:SetHeight(rowH)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", pace, "TOPLEFT", 0, -y)
            Font(b.label, "title", P.labelSize)
            b.label:SetText("|cff" .. (d.kind == "place" and TL.MUTED or "2f2014") .. tostring(d.name or "") .. "|r")
            if Width(b.label) > P.x0 - 6 then Font(b.label, "title", P.labelMin) end
            local scale = scaleOf[Group(d)] or 0
            local w = (d.untimed and TL.UNTIMED_W) or (d.dur and math.max(4, math.floor(N(d.dur, 0) * scale + 0.5))) or 4
            if art then b.fill:SetTexture(art) else b.fill:SetTexture(UI.SOLID_TEX) end
            b.fill:SetWidth(w)
            local bh = math.min(P.barH, rowH - 6)
            b.fill:SetHeight(bh)
            local wall = d.kind == "wall"
            b.fill:SetAlpha(wall and TL.WALL_FILL or ((d.dur and not d.untimed) and 1 or 0.6))
            -- (a wall: the bar's outline, left open)
            for k, e in ipairs(b.edges) do
                e:ClearAllPoints()
                if k <= 2 then
                    e:SetSize(w, 1)
                    e:SetPoint(k == 1 and "TOPLEFT" or "BOTTOMLEFT", b.fill, k == 1 and "TOPLEFT" or "BOTTOMLEFT", 0, 0)
                else
                    e:SetSize(1, bh)
                    e:SetPoint(k == 3 and "TOPLEFT" or "TOPRIGHT", b.fill, k == 3 and "TOPLEFT" or "TOPRIGHT", 0, 0)
                end
                e:SetShown(wall)
            end
            local x = P.x0 + 1 + w + 7
            local tt = not d.untimed and TimeText(d) or nil
            b.time:SetText(tt and ("|cff" .. (wall and TL.RED or "2f2014") .. tt .. "|r") or "")
            b.time:ClearAllPoints()
            b.time:SetPoint("LEFT", b, "LEFT", x, 0)
            if tt then x = x + Width(b.time) + 8 end
            local note = Note(d)
            -- (1.3, the death mark) under the chronicler a fight's falls are skulls: one to three
            -- falls that many, four or more one and "x7"; the red dot and "N falls" give way
            local graves = TL.tale and TL.tale.voice == 2 and N(d.falls, 0) > 0 and N(d.falls, 0) or nil
            b.dot:ClearAllPoints()
            b.dot:SetPoint("LEFT", b, "LEFT", x, 0)
            b.dot:SetVertexColor(CRIMSON[1], CRIMSON[2], CRIMSON[3], 1)
            b.dot:SetShown(note ~= nil and not graves)
            b.note:ClearAllPoints()
            b.note:SetPoint("LEFT", b, "LEFT", x + 10, 0)
            b.note:SetText(note and not graves and ("|cff" .. TL.RED .. note .. "|r") or "")
            b.note:SetShown(note ~= nil and not graves)
            b.graves = b.graves or {}
            local shown = graves and (graves >= 4 and 1 or graves) or 0
            local size = TL.GRAVE.rowSize
            for k = 1, math.max(#b.graves, 3) do
                local g = b.graves[k]
                if not g and k <= 3 then
                    g = b:CreateTexture(nil, "OVERLAY")
                    b.graves[k] = g
                end
                if g then
                    g:ClearAllPoints()
                    if k <= shown then
                        g:SetTexture(ART .. TL.GraveFile())
                        g:SetSize(size, size)
                        g:SetPoint("LEFT", b, "LEFT", x + (k - 1) * (size + 1), 0)
                        g:Show()
                    else
                        g:Hide()
                    end
                end
            end
            b.graveCount = b.graveCount or Text(b, "italic", 13.5)
            b.graveCount:SetWordWrap(false)
            if graves and graves >= 4 then
                b.graveCount:ClearAllPoints()
                b.graveCount:SetPoint("LEFT", b, "LEFT", x + size + 3, 0)
                b.graveCount:SetText("|cff" .. TL.RED .. "x" .. graves .. "|r")
                b.graveCount:Show()
            else
                b.graveCount:SetText("")
                b.graveCount:Hide()
            end
            if graves then
                TL.paceSeen.graves = (TL.paceSeen.graves or 0) + 1
                TL.paceSeen.graveRows = TL.paceSeen.graveRows or {}
                TL.paceSeen.graveRows[#TL.paceSeen.graveRows + 1] = tostring(d.name) .. " " .. (graves >= 4 and ("1 and x" .. graves) or tostring(shown))
            end
            if note then x = x + FALL_W end
            local seen = TL.paceSeen
            if d.kind == "place" then seen.places = seen.places + 1 end
            if wall then seen.walls = seen.walls + 1 end
            if d.untimed then seen.untimed = seen.untimed + 1 end
            if #r.levels > 0 then
                -- (one star a lord: "Lv 25", or the names of all who grew there)
                ns = ns + 1
                local s = Star(ns)
                local lv = r.levels[1]
                local words = T.LevelWords(r.levels, math.floor((W - x - 18 - (d.final and CROWN_W or 0)) / 6))
                local lines = {}
                for _, l in ipairs(r.levels) do lines[#lines + 1] = l.who .. (l.n and (" reached level " .. l.n) or " grew") end
                s.data = { t = lv.t, who = #r.levels == 1 and lv.who or nil, n = lv.n, scene = lv.scene, kind = "level",
                    title = #r.levels == 1 and lv.title or (#r.levels .. " grew here"), lines = #r.levels == 1 and lv.lines or lines }
                s:SetHeight(rowH)
                s:SetFrameLevel(b:GetFrameLevel() + 2)
                s:ClearAllPoints()
                s:SetPoint("LEFT", b, "LEFT", x, 0)
                s.text:SetText("|cff" .. TL.MUTED .. words .. "|r")
                local sw = 16 + Width(s.text) + 4
                s:SetWidth(sw)
                Paint(s)
                s:Show()
                x = x + math.max(STAR_W, sw + 4)
            end
            b.crown:ClearAllPoints()
            b.crown:SetPoint("LEFT", b, "LEFT", x, 0)
            b.crown:SetShown(d.final == true)
            if d.final then x = x + CROWN_W end
            TL.paceSeen.tallest = math.max(TL.paceSeen.tallest, math.floor(x))
            TL.paceSeen.labels = TL.paceSeen.labels + 1
            Paint(b)
            b:Show()
        else
            nw = nw + 1
            local s = Spike(nw)
            s.data = d
            s:SetHeight(rowH)
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", pace, "TOPLEFT", 0, -y)
            s.label:SetText("|cff" .. TL.RED .. "Wipe|r")
            local into = T.Into(d.t)
            local where = "everyone fell" .. (d.name and (" to " .. d.name) or "") .. ", " .. (into:sub(1, 1):lower() .. into:sub(2))
            s.note:SetText("|cff" .. TL.RED .. where .. "|r")
            s.note:Show()
            Paint(s)
            s:Show()
        end
        y = y + rowH
    end
    pace:SetHeight(math.max(1, y))
    TL.paceSeen.bars, TL.paceSeen.wipes, TL.paceSeen.stars = nb, nw, ns
    TL.paceSeen.rows, TL.paceSeen.rowH = #rows, rowH
    return true, y
end

-- ---------------------------------------------------------
-- Zone 3: the run highlights, one a row: its mark, the words in small
-- capitals, a dotted leader, "Name - value" at the right
-- ---------------------------------------------------------
TL.hlCells = {}
local function Cell(i)
    local c = TL.hlCells[i]
    if c then return c end
    c = CreateFrame("Button", nil, v2)
    c:SetSize(W, V.hlRow)
    c.hl = Solid(c, "BACKGROUND", HOT)
    c.hl:SetAllPoints()
    c.hl:Hide()
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(18, 18)
    c.icon:SetPoint("LEFT", 0, 0)
    c.icon:SetVertexColor(0.56, 0.23, 0.08)
    c.label = Text(c, "title", 14.5)
    c.label:SetPoint("LEFT", 23, 0)
    c.label:SetWordWrap(false)
    c.value = Text(c, "body", 15.5, "RIGHT")
    c.value:SetPoint("RIGHT", c, "RIGHT", -2, 0)
    c.value:SetWordWrap(false)
    c.leader = Leader(c)
    c.leader:SetPoint("LEFT", c.label, "RIGHT", 4, -2)
    c.leader:SetPoint("RIGHT", c.value, "LEFT", -4, -2)
    c.slip = "hl:" .. i
    c.slipN = "hl" .. i
    c:SetScript("OnEnter", function(self) self.hl:Show() Enter(self) end)
    c:SetScript("OnLeave", function(self) self.hl:Hide() Leave(self) end)
    TL.hlCells[i] = c
    return c
end
function TL.HighlightValue(h)
    local num = h.num and ("|cff" .. TL.EMBER .. h.num .. "|r") or ""
    if h.name and h.name ~= "" then return "|cff2f2014" .. h.name .. "|r" .. (num ~= "" and (" |cff" .. TL.MUTED .. "-|r " .. num) or "") end
    return num
end
-- (1.4) one a row on the whole column; when the page must fold, two a
-- row (V.hlCols = 2), read across: every highlight stays
local function LayHighlights(list, y)
    for _, c in ipairs(TL.hlCells) do c:Hide() end
    local k = Kicker("hl", "Run highlights")
    if type(list) ~= "table" or #list == 0 then k.Hide() return 0 end
    k.Place(y)
    local top = y + V.kicker
    local n = math.min(#list, V.hlMax)
    local cols = math.max(1, math.min(2, V.hlCols or 1))
    local cw = cols == 1 and W or math.floor((W - V.hlColGap) / 2)
    for i = 1, n do
        local h = list[i]
        local c = Cell(i)
        c.data = { title = h.label, lines = h.lines, t = h.t, scene = h.scene, kind = "highlight" }
        c.icon:SetTexture(ART .. (h.icon or "ink-quill.png"))
        c.label:SetText("|cff" .. TL.MUTED .. tostring(h.label) .. "|r")
        c.label:SetWidth(0)
        c:SetWidth(cw)
        TL.FitHighlight(c, h, cw, i) -- (the value whole first: UI_TaleFit.lua)
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", v2, "TOPLEFT", col * (cw + V.hlColGap), -(top + row * V.hlRow))
        c.hl:Hide()
        c:Show()
    end
    return V.kicker + math.ceil(n / cols) * V.hlRow
end

-- ---------------------------------------------------------
-- Zone 4: the company
-- ---------------------------------------------------------
TL.BADGES = { { key = "level", art = "ink-star.png", ember = true }, { key = "falls", art = "ink-death.png", red = true },
    { key = "finds", art = "ink-loot.png" }, { key = "said", art = "ink-speech.png" } }
TL.BADGE_TIPS = { { "Level reached", "The level reached on this run" }, { "Falls", "How often they fell on this run" },
    { "Notable drops", "Notable things they found" }, { "Lines spoken", "Lines they said on this run" } }
local legend = CreateFrame("Frame", nil, v2)
legend:SetSize(4 * V.badgeW, 15)
legend.cells = {}
TL.legendCells = legend.cells
for i, b in ipairs(TL.BADGES) do
    local cell = CreateFrame("Frame", nil, legend)
    cell:SetSize(V.badgeW, 15)
    cell:SetPoint("LEFT", legend, "LEFT", (i - 1) * V.badgeW, 0)
    local t = Tex(cell, b.art, "ARTWORK")
    t:SetSize(15, 15)
    t:SetPoint("RIGHT", cell, "RIGHT", -3, 0)
    t:SetAlpha(0.7)
    cell.icon = t
    cell:EnableMouse(true)
    local key = "legend:" .. i
    cell:SetScript("OnEnter", function() TL.TipLines(key, TL.BADGE_TIPS[i][1], { TL.BADGE_TIPS[i][2] }) end)
    cell:SetScript("OnLeave", function() TL.LeavePerson(key) end)
    legend.cells[i] = cell
end
TL.rosterRows = {}
local BADGES_X = W - 4 * V.badgeW
local TAG_W = BADGES_X - V.tagX - 4
local function RosterRow(i)
    local r = TL.rosterRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, v2)
    r:SetSize(W, V.row)
    r.hl = Solid(r, "BACKGROUND", HOT)
    r.hl:SetAllPoints()
    r.hl:Hide()
    r.role = r:CreateTexture(nil, "ARTWORK")
    r.role:SetSize(20, 20)
    r.role:SetPoint("LEFT", 0, 0)
    r.dot = Dot(r, 9)
    r.dot:SetPoint("CENTER", r.role, "CENTER", 0, 0)
    r.name = Text(r, "title", 16)
    r.name:SetPoint("LEFT", V.nameX + 2, 0)
    r.name:SetWidth(V.nameW)
    r.name:SetWordWrap(false)
    r.tag = Text(r, "italic", 14)
    r.tag:SetPoint("LEFT", V.tagX, 0)
    r.tag:SetWidth(TAG_W)
    r.tag:SetWordWrap(false)
    r.badges = {}
    for k, def in ipairs(TL.BADGES) do
        local fs = Text(r, "body", 14.5, "RIGHT")
        fs:SetWidth(V.badgeW - 3)
        fs:SetJustifyH("RIGHT")
        fs:SetPoint("LEFT", r, "LEFT", BADGES_X + (k - 1) * V.badgeW, 0)
        fs:SetWordWrap(false)
        r.badges[k] = { text = fs }
    end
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
    r:SetScript("OnClick", function(self) if self.key and not TL.hoverOnly then TL.OpenPerson(self.key) end end)
    TL.rosterRows[i] = r
    return r
end
local function ClassRGB(p)
    local c = ns.CLASS_COLORS and ns.CLASS_COLORS[ns.ClassToken and ns.ClassToken(p.class) or ""]
    if not c then return 0.5, 0.4, 0.3 end
    return tonumber(c:sub(1, 2), 16) / 255, tonumber(c:sub(3, 4), 16) / 255, tonumber(c:sub(5, 6), 16) / 255
end
-- (1.1.0, level 60 and old books) the count columns that hold something for
-- someone on the page; an empty one (no step in growing, nothing recorded)
-- is left out and the rest close up to the right
function TL.BadgeColumns(party, shown)
    local cols = {}
    for k, def in ipairs(TL.BADGES) do
        for i = 1, shown do
            local v = type(party[i].badges) == "table" and party[i].badges[def.key] or nil
            if v ~= nil and v ~= 0 and v ~= "0" then cols[#cols + 1] = k break end
        end
    end
    local at = {}
    for j, k in ipairs(cols) do at[k] = W - (#cols - j + 1) * V.badgeW end
    return cols, at
end
local function LayRoster(tale, y)
    for _, r in ipairs(TL.rosterRows) do r:Hide() end
    local k = Kicker("company", "The company")
    local party = tale.party or {}
    legend:Hide()
    if TL.CompanyFoot then TL.CompanyFoot(nil, 0) end
    if #party == 0 or tale.showCompany == false then k.Hide() return 0 end
    k.Place(y)
    local shown = math.min(#party, V.rowsMax)
    local cols, at = TL.BadgeColumns(party, shown)
    local first = W
    legend:ClearAllPoints()
    legend:SetPoint("TOPLEFT", v2, "TOPLEFT", 0, -(y + 2))
    for i, cell in ipairs(legend.cells) do
        cell:ClearAllPoints()
        if at[i] then
            cell:SetPoint("TOPLEFT", v2, "TOPLEFT", at[i], -(y + 2))
            first = math.min(first, at[i])
        end
        cell:SetShown(at[i] ~= nil)
    end
    legend:SetShown(#cols > 0)
    -- (the hairline stops short of the legend)
    k.rule:SetPoint("TOPRIGHT", v2, "TOPLEFT", first - 8, -(y + 8))
    local top = y + V.kicker
    TL.rosterSeen = { rows = shown, roles = 0, badges = 0, columns = #cols }
    for i = 1, shown do
        local p = party[i]
        local r = RosterRow(i)
        r.key, r.person = "p_" .. p.first:lower():gsub("%W", ""), p
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", v2, "TOPLEFT", 0, -(top + (i - 1) * V.row))
        r.name:SetText(p.ink and ("|cff" .. p.ink .. p.first .. "|r") or p.first)
        local roleArt = TL.V2_ART.ready and TL.ROLE_ART[tostring(p.role or "")] and TL.V2Art(TL.ROLE_ART[tostring(p.role)])
        if roleArt then
            r.role:SetTexture(roleArt)
            r.role:SetVertexColor(1, 1, 1)
            r.role:Show()
            r.dot:Hide()
            TL.rosterSeen.roles = TL.rosterSeen.roles + 1
        else
            r.role:Hide()
            r.dot:SetVertexColor(ClassRGB(p))
            r.dot:Show()
        end
        r.tag:SetText(p.tag and ("|cff" .. TL.MUTED .. p.tag .. "|r") or "")
        r.tag:SetWidth(math.max(40, first - V.tagX - 4))
        local bd = type(p.badges) == "table" and p.badges or {}
        for kk, def in ipairs(TL.BADGES) do
            local v = bd[def.key]
            local slot = r.badges[kk]
            local shownV = at[kk] ~= nil and v ~= nil and v ~= 0 and v ~= "0"
            slot.text:ClearAllPoints()
            slot.text:SetPoint("LEFT", r, "LEFT", at[kk] or BADGES_X, 0)
            slot.text:SetText(shownV and ("|cff2f2014" .. tostring(v) .. "|r") or "")
            slot.text:SetShown(shownV)
            if shownV then TL.rosterSeen.badges = TL.rosterSeen.badges + 1 end
        end
        r.hl:Hide()
        r:Show()
    end
    -- (a raid night: everyone else of the host is one quiet line, UI_RaidCompany.lua)
    local foot = TL.CompanyFoot and TL.CompanyFoot(tale, top + shown * V.row) or 0
    TL.rosterSeen.foot = foot > 0
    return V.kicker + shown * V.row + (foot > 0 and 18 or 0)
end

-- ---------------------------------------------------------
-- Hover only (the welcome's lock sheet, UI_Welcome.lua, covers the desk and
-- takes every click): the pace pieces, the highlights and the company's
-- rows are lifted above it to show their slips, and their clicks do
-- nothing while it stands. TL.WelcomeHover(true, level) / (false)
-- ---------------------------------------------------------
local function Lifted()
    local out = {}
    for _, list in ipairs({ TL.paceBars, TL.paceSpikes, TL.paceStars, TL.hlCells, TL.rosterRows }) do
        for _, f in ipairs(list) do out[#out + 1] = f end
    end
    return out
end
function TL.WelcomeHover(on, level)
    TL.hoverOnly = on and true or nil
    for _, f in ipairs(Lifted()) do
        f.baseLevel = f.baseLevel or f:GetFrameLevel()
        f:SetFrameLevel(on and (tonumber(level) or f.baseLevel) or f.baseLevel)
    end
end

-- (the spoils are drawn by UI_TaleSpoilSlip.lua with the same pieces)
TL.V2Kicker, TL.V2Solid, TL.V2Leader, TL.V2Width, TL.V2HOT = Kicker, Solid, Leader, Width, HOT

-- ---------------------------------------------------------
-- The page, laid from the top
-- ---------------------------------------------------------
-- what was laid, for the next logout: the self-check proves the fit
function TL.SeeLedger(tale, used, vitalSize)
    local s = TL.paceSeen or {}
    local hl = {}
    for _, h in ipairs(tale.ledger and tale.ledger.highlights or {}) do hl[#hl + 1] = h.key end
    local rs = TL.rosterSeen or {}
    local mode = tostring(tale.kind or "?") .. ((tale.ledger and tale.ledger.pace and tale.ledger.pace.untimed) and " (old book)" or "")
    local fit = string.format("%s: used %d of %d px (limit %d), vitals %d at %s, art %s", mode, used, R.h, V.budget,
        #(tale.ledger and tale.ledger.vitals or {}), tostring(vitalSize), TL.V2_ART.ready and "new" or "stand-in")
    local paced = string.format("rows %d at %d px, bars %d (places %d, walls %d, untimed %d), wipes %d, stars %d, widest row %d of %d px", s.rows or 0, s.rowH or 0,
        s.bars or 0, s.places or 0, s.walls or 0, s.untimed or 0, s.wipes or 0, s.stars or 0, s.tallest or 0, W)
    local lit = #hl .. ": " .. table.concat(hl, " ")
    local co = string.format("rows %d, role marks %d, badges %d, columns %d, host line %s, art %s", rs.rows or 0, rs.roles or 0, rs.badges or 0,
        rs.columns or 0, rs.foot and "shown" or "none", TL.V2_ART.ready and "new" or "stand-in")
    if ns.SelfCheckSeen then
        -- (each kind keeps its own line too, so one logout proves every kind opened)
        ns.SelfCheckSeen("tale ledger " .. tostring(tale.kind or "?"), fit .. "; " .. paced .. "; highlights " .. lit .. "; " .. co)
        if (s.graves or 0) > 0 then
            ns.SelfCheckSeen("tale death marks page 2", s.graves .. " fight row(s) with marks (" .. tostring(TL.GraveFile()) .. "): " .. table.concat(s.graveRows or {}, "; "))
        end
        ns.SelfCheckSeen("tale ledger fit", fit)
        ns.SelfCheckSeen("tale ledger pace", paced)
        ns.SelfCheckSeen("tale ledger highlights", lit)
        ns.SelfCheckSeen("tale ledger company", co)
        if TL.heroSeen then ns.SelfCheckSeen("tale ledger spoils", TL.heroSeen) end
    end
    if ns.Debug then ns.Debug("ui", "tale ledger v2: " .. fit .. "; " .. paced .. "; highlights " .. lit .. "; " .. co .. "; " .. tostring(TL.heroSeen)) end
end

-- (1.4, package 2C) When the blocks do not fit the column, the page folds,
-- one step at a time and only as far as it must: the highlights two a row
-- (all kept), the pace's rows closer, the smaller finds into "and N more
-- finds", then fewer highlights, then one company row less. Nothing is cut
-- mid-line; what folded is in the self-check ("tale right").
TL.V2_FOLDS = {
    { key = "highlights two a row", set = { hlCols = 2 } },
    { key = "pace closer", pace = { maxH = 150 } },
    { key = "finds counted", set = { smallMax = 1 } },
    { key = "four highlights", set = { hlMax = 4 } },
    { key = "four company rows", set = { rowsMax = 4 } },
    { key = "no smaller finds", set = { smallMax = 0 } },
}
-- the blocks as laid, top and height in page units (the self-check and the
-- harness read them: no two may overlap)
TL.rightBlocks = {}
local function Block(name, y, h)
    if h and h > 0 then TL.rightBlocks[#TL.rightBlocks + 1] = { name = name, y = math.floor(y), h = math.ceil(h) } end
end

local function LayOnce(tale, L)
    TL.rightBlocks = {}
    local y = V.top
    local vBottom, vitalSize = LayVitals(L.vitals, y)
    if vBottom and vBottom > 0 then
        Block("vitals", y, vBottom - y)
        y = vBottom + V.vit.gap
    end
    -- the pace of it
    local pk = Kicker("pace", "The pace of it")
    local hardest
    for _, h in ipairs(L.highlights or {}) do if h.key == "hardest" then hardest = h.name end end
    local ok, ph = TL.LayPace(L.pace, hardest)
    pace:SetShown(ok)
    if ok then
        pk.Place(y)
        pace:ClearAllPoints()
        pace:SetPoint("TOPLEFT", v2, "TOPLEFT", 0, -(y + V.kicker))
        Block("pace", y, V.kicker + ph)
        y = y + V.kicker + ph + V.gap
    else
        pk.Hide()
    end
    local h = LayHighlights(L.highlights, y)
    if h > 0 then Block("highlights", y, h) y = y + h + V.gap end
    h = LayRoster(tale, y)
    if h > 0 then Block("company", y, h) y = y + h + V.gap end
    h = TL.LayHero(tale, y)
    if h > 0 then Block("spoils", y, h) end
    y = y + h
    return y, vitalSize
end

function TL.LayLedgerV2(tale, st)
    v2:Show()
    -- (no title on this page: the left page's kicker names the place and night)
    TL.fact:Hide()
    TL.title:Hide()
    TL.emblem:Hide()
    if TL.emblemRim then TL.emblemRim:Hide() end
    local L = tale.ledger or {}
    local keep, keepPace = {}, P.maxH
    for k, v in pairs(V) do if type(v) ~= "table" then keep[k] = v end end
    TL.rightFolded = {}
    local y, vitalSize = LayOnce(tale, L)
    for _, f in ipairs(TL.V2_FOLDS) do
        if y <= V.budget then break end
        for k, v in pairs(f.set or {}) do V[k] = v end
        if f.pace then P.maxH = f.pace.maxH end
        TL.rightFolded[#TL.rightFolded + 1] = f.key
        y, vitalSize = LayOnce(tale, L)
    end
    for k, v in pairs(keep) do V[k] = v end
    P.maxH = keepPace
    -- (a raid night keeps its quiet notes at the foot: a set made whole away
    -- from the halls, and the Alpha slip until it is put away; only in the room left)
    local RL = UI.raidLedger
    if RL and RL.LayAway and RL.LaySlip then
        if tale.kind == "raid" and y + 6 + 22 <= V.budget then
            local a = RL.LayAway(tale.raid, y + 6)
            Block("away note", y + 6, a > 0 and a - 4 or 0)
            y = y + a
        elseif RL.awayNote then RL.awayNote:Hide() end
        if tale.kind == "raid" and y + 6 + 36 <= V.budget then
            local sh = RL.LaySlip(y + 6)
            Block("alpha slip", y + 6, sh > 0 and sh - 4 or 0)
            y = y + sh
        elseif RL.HideSlip then RL.HideSlip() end
    end
    TL.ledgerUsed = math.ceil(y)
    -- "Remembered from before" keeps its place at the foot
    TL.before:SetText("")
    TL.beforeRule:Hide()
    TL.SeeLedger(tale, TL.ledgerUsed, vitalSize)
    TL.SeeRight(tostring(tale.kind or "?"))
    return TL.ledgerUsed
end

-- (1.4, package 2C) what the right column really drew, for the next logout:
-- its width and height in screen pixels and its scale, each block's top and
-- height, what folded, and the text sizes in pixels.
function TL.SeeRight(kind, sizes)
    local r = TL.right
    local es = N(r.GetEffectiveScale and r:GetEffectiveScale() or 1, 1)
    local ui = N(UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1, 1)
    -- (the UI's units are 768 to the screen's height: a real pixel is that share of it)
    local phys = 768
    local GPS = _G.GetPhysicalScreenSize
    if GPS then
        local ok, _, h = pcall(GPS)
        if ok and N(h, 0) > 0 then phys = N(h, 768) end
    end
    local k = es * phys / 768
    local px = function(v) return math.floor(N(v, 0) * k + 0.5) end
    local parts = {}
    for _, b in ipairs(TL.rightBlocks or {}) do parts[#parts + 1] = string.format("%s y%d h%d", b.name, b.y, b.h) end
    sizes = sizes or { body = 15.5, name = 16, caption = V.vit.cap, kicker = V.kickSize }
    local sz = {}
    for _, key in ipairs({ "body", "name", "caption", "kicker" }) do
        if sizes[key] then sz[#sz + 1] = string.format("%s %.1fpx", key, sizes[key] * k) end
    end
    local line = string.format("%s: column %dx%d px (units %dx%d, scale %.2f of the screen's %.2f), parent %s, shown %s; blocks %s; folded %s; text %s",
        tostring(kind), px(r:GetWidth()), px(r:GetHeight()), math.floor(N(r:GetWidth(), 0)), math.floor(N(r:GetHeight(), 0)), es, ui,
        (r:GetParent() == TL.pageR) and "the right page" or "ELSEWHERE", tostring(r:IsVisible() and true or false),
        #parts > 0 and table.concat(parts, ", ") or "none", (#(TL.rightFolded or {}) > 0) and table.concat(TL.rightFolded, ", ") or "nothing",
        table.concat(sz, ", "))
    TL.rightSeen = line
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("tale right", line)
        ns.SelfCheckSeen("tale right " .. tostring(kind), line)
    end
    if ns.Debug then ns.Debug("ui", "tale right " .. line) end
end
function TL.HideLedgerV2()
    v2:Hide()
    TL.title:Show()
    if TL.emblemRim then TL.emblemRim:Show() end
    if TL.moreSpoils:GetParent() == v2 then TL.moreSpoils:SetParent(right) end
end
