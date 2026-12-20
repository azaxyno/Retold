local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE TOME ON SHOW (1.4 UI overhaul, wave 3, package 3B; fix round 1;
-- Build 2c).
-- A book lies open-faced on its stand on the desk (the cover at
-- desk-blank-tome's rect, the stand's lip, desk-stand-lip, over its foot).
-- The stand steps through up to eight group adventures (SH.Books): the
-- unread ones first (ns.NewTales, newest first), then the latest read ones
-- (ns.GetStories), never a gift, the example, a simulated or a solo book.
-- The shown book wears its PLAIN leather (Build 3b: plain-<colour>.png, no
-- plate, no straps, no pressed stamp, spine on the left), drawn as painted
-- (vertex colour 1, 1, 1, no grey, not turned), no kind's look over it, and
-- from the top down, centred on the board (the theme's plainMid):
--   * the painted NEW TALE corner wrap (desk-ribbon-new, its words painted,
--     none written in code) laid over the cover's top right corner, only
--     while the shown book is unread;
--   * the place's emblem in burnished gold on a darkened centre, set into
--     its kind's open bezel (UI_CoverFace.lua, o.ground and o.bezel);
--   * the title in Cinzel capitals, cream with a dark shadow, straight on
--     the leather under the emblem, as large as fits in two lines;
--   * a faint gold rule and the run line ("Party of 5 - 1h 47m - 7 falls"
--     in the book's bold face, the party in the bookcase's own words,
--     ns.PartyWords; a part left out when its fact is unknown, whole parts
--     dropped from the end when they do not fit), above the stand's brass
--     lip. (Build 3b: no dark band behind it; the cream reads at 9.3 to 1 or
--     more on the lower leather of all seven plain covers.)
-- With two books or more, "<", "n / N" and ">" stand in three brass-edged
-- boxes under the lip (N: the books, not the unread count); a click opens
-- the shown book on the open book and an unread one is then read. No book
-- at all: the blank tome (desk-blank-tome), no click, no marks.
-- Every text here is set with UI.BookFont, never left in the game's font.
-- Every piece is built through D.Try, so one failing piece never stops the
-- rest (fix round 1: a sublevel the game refused stopped this whole file).
-- Texture sublevels on the cover stay inside the game's -8 to 7: blank -8,
-- leather -6, the face's plate pieces -5 and -4 (unused on a plain cover),
-- the face's stamp 0 to 5 (the bezel in the rim's place at 5), the rule 7.
-- Self-check "desk show": unread N, books N, at n, showing ID|blank, the
-- title (face, size, lines, fitted whole, box), "leather plain-<colour>
-- untinted", the bezel and whether it drew, the emblem, the order of
-- ribbon, emblem, title and line with the gaps, the run line, "footer band
-- none", "ribbon painted, not turned", the marks, the file each text really
-- carries, the cover's rect in px and "built whole yes|no" (set by the
-- setup's last line).
-- In character the run line reads the same; only its words would change.
-- =========================================================
local ST = UI.study
local D = ST and ST.desk_
if not D then return end
local Face = UI.coverFace
local FILE = "UI_StudyShow.lua"
local function Try(piece, fn) return D.Try(FILE, piece, fn) end

local SH = { at = 1 }
D.show = SH
SH.MOST = 8
SH.SEP = "  -  "
SH.SEP_TIGHT = " - "
-- (Pass 1e) the small line: its face, size before the floor, colour and
-- shadow; the stand's brass lip (its posts) starts at this share of the
-- cover's height (measured on desk-stand-lip.png)
SH.FACTS = { face = "bold", size = 12, color = { 0.949, 0.902, 0.812 }, shadow = { 0.05, 0.03, 0.01, 0.85 } }   -- cream #f2e6cf (Build 2)
SH.LIP_TOP = 0.88
-- (Build 2) the run line's footer at the cover's foot, above the brass lip:
-- a faint gold rule over the line. (Build 3b: the dark band behind it is
-- gone; the cream against the mean of the lower 12 percent of each plain
-- cover reads 9.3 to 1 at the lowest, green, well past 4.5 to 1.)
SH.FOOTER = { rule = { 0.788, 0.604, 0.286, 0.35 }, ruleW = 0.84, pad = 3, lineW = 0.92 }
-- (Build 2) "<", "1 / N", ">" under the lip: three dark walnut boxes with a
-- brass edge and gold-cream words in the book's face
SH.STEP = { fill = { 0.141, 0.086, 0.051, 1 }, edge = { 0.788, 0.604, 0.286, 1 }, text = { 0.949, 0.851, 0.635 },
    lit = 1.25, face = "label", minW = 20, gap = 4 }
-- (Build 3b) the cover from the top: the emblem's middle and the title's
-- box as shares of the cover's height (the title box 0.80 x 0.20 of the
-- cover), the emblem's disc as a share of the width (`disc`; its bezel is
-- the theme's bezelSize discs across and the lion's reaches bezelReach
-- radii, so the title starts below it), all centred on the theme's plainMid
SH.LAYOUT = { emblemY = 0.31, titleY = 0.62, titleW = 0.80, titleH = 0.20, disc = 0.26, big = 17 }
SH.JUDGE_H = 100
SH.TITLE = { face = "label", color = { 1.000, 0.965, 0.890 }, shadow = { 0, 0, 0, 0.9 } }   -- cream #fff6e3
-- (Build 3b) the painted NEW TALE corner wrap: a square `side` of the
-- cover's width, laid on its top right corner `out` of the width past it to
-- the right and up (the cloth wraps the corner). Not turned: the diagonal
-- is painted. `foot` is where the cloth ends, from the square's top, in each
-- of its 16 columns from the left (read from desk-ribbon-new.png's alpha),
-- so the overlap check judges the cloth and not its empty lower left.
SH.RIBBON = { side = 0.40, out = 0.03,
    foot = { 0.086, 0.086, 0.125, 0.184, 0.246, 0.309, 0.371, 0.383, 0.488, 0.551, 0.609, 0.992, 0.988, 0.953, 1.0, 0.996 } }

-- ---------------------------------------------------------
-- The books
-- ---------------------------------------------------------
local function Plain(st)
    -- (1.4 Pass 1b: a book of solo play never stands here, old or new)
    return type(st) == "table" and (not ns.BookIsNews or ns.BookIsNews(st)) and not st.isSimulated and not st.example
        and not (ns.IsGift and ns.IsGift(st))
end

-- (Build 2c) the books the stand steps through: the unread ones first
-- (newest first), then the latest read ones, no book twice, at most
-- SH.MOST; SH.unreadIds holds the unread ones
function SH.Books()
    local out, seen, unread = {}, {}, {}
    for _, st in ipairs(ns.NewTales and ns.NewTales() or {}) do
        if #out >= SH.MOST then break end
        local key = Plain(st) and (st.id or st)
        if key and not seen[key] then
            seen[key], unread[key] = true, true
            out[#out + 1] = st
        end
    end
    for _, st in ipairs(ns.GetStories and ns.GetStories() or {}) do
        if #out >= SH.MOST then break end
        local key = Plain(st) and (st.story or "") ~= "" and (st.id or st)
        if key and not seen[key] then
            seen[key] = true
            out[#out + 1] = st
        end
    end
    SH.unreadIds = unread
    return out
end

function SH.Count()
    local ok, c = pcall(ns.UnreadCounts)
    return ok and type(c) == "table" and tonumber(c.adventures) or 0
end

-- (Build 6A: the old room's tale stand left; its title rule is kept here)
function SH.Title(st)
    local ok, info = pcall(function() return ns.GetBookInfo and ns.GetBookInfo(st) or {} end)
    info = ok and type(info) == "table" and info or {}
    local t = info.name or (type(st.book) == "table" and st.book.title) or st.title
    if type(t) == "string" and t ~= "" then return (ns.StripColors and ns.StripColors(t) or t) end
    return "A tale"
end

-- ---------------------------------------------------------
-- The facts under the title, from saved facts only
-- ---------------------------------------------------------
function SH.Duration(st)
    local secs = tonumber(st.duration)
    if not secs and tonumber(st.endTime) and tonumber(st.startTime) then secs = st.endTime - st.startTime end
    secs = math.floor(tonumber(secs) or 0)
    if secs < 60 then return nil end
    local m = math.floor(secs / 60)
    if m < 60 then return m .. "m" end
    return math.floor(m / 60) .. "h" .. (m % 60 > 0 and (" " .. (m % 60) .. "m") or "")
end

function SH.FactParts(st)
    local parts = {}
    local Tale = ns.tale
    -- (Build 3b) the party in the bookcase's own words ("party of 4" |
    -- "alone", ns.PartyWords), capitalised at the line's start
    local party = ns.PartyWords and ns.PartyWords(st)
    if party then parts[#parts + 1] = (party:gsub("^%l", string.upper)) end
    local dur = SH.Duration(st)
    if dur then parts[#parts + 1] = dur end
    if Tale and Tale.Falls then
        local ok, f = pcall(Tale.Falls, st)
        local n = ok and type(f) == "table" and tonumber(f.n) or nil
        -- (no fall is a fact only where the run was kept: an old or bare
        -- book with no record leaves the part out)
        local known = n and (n > 0 or tonumber(st.deaths) ~= nil or (ns.StoryRun and ns.StoryRun(st) ~= nil))
        if known then
            parts[#parts + 1] = (n == 0 and "No falls") or (n == 1 and "1 fall") or (n .. " falls")
        end
    end
    return parts
end

-- ---------------------------------------------------------
-- The pieces
-- ---------------------------------------------------------
local tome = Try("tome", function()
    local b = D.Station("tome", "desk-blank-tome", "Button")
    b:RegisterForClicks("LeftButtonUp")
    return b
end)
SH.tome = tome
if tome then
    Try("blank cover", function() SH.blank = D.Paint(tome, "desk-blank-tome", -8) end)
    Try("leather", function()
        SH.leather = tome:CreateTexture(nil, "ARTWORK", nil, -6)
        SH.leather:SetAllPoints(tome)
        SH.leather:Hide()
    end)
    Try("cover face", function()
        if Face and Face.Make then
            SH.face = Face.Make(tome, { under = { "ARTWORK", -5 }, over = { "ARTWORK", 0 } })
        end
    end)
    Try("title", function()
        SH.title = tome:CreateFontString(nil, "OVERLAY")
        UI.BookFont(SH.title, SH.TITLE.face, 12)
        SH.title:SetJustifyH("CENTER")
        if SH.title.SetJustifyV then SH.title:SetJustifyV("MIDDLE") end
        SH.title:Hide()
        SH.facts = tome:CreateFontString(nil, "OVERLAY")
        UI.BookFont(SH.facts, SH.FACTS.face, 12)
        SH.facts:SetJustifyH("CENTER")
        SH.facts:SetWordWrap(false)
        SH.facts:Hide()
        -- (Build 2) the footer's rule over the run line
        SH.rule = tome:CreateTexture(nil, "ARTWORK", nil, 7)
        SH.rule:Hide()
    end)
    Try("highlight", function()
        -- (hover: the cover's own leather laid over itself, warmed; Pass 1e)
        SH.warm = ST.Warm(tome, function() return (SH.leather and SH.leather:IsShown()) and SH.leather or SH.blank end, "stand book")
        if UI.WatchClick then UI.WatchClick(tome, "desk tome") end
    end)
end

-- the stand's lip over the book's foot (no mouse: the click is the book's)
Try("stand lip", function()
    local lip = D.Station("stand lip", "desk-stand-lip")
    lip:SetFrameLevel(D.OVER)
    if lip.EnableMouse then lip:EnableMouse(false) end
    SH.lip = lip
    SH.lipArt = D.Paint(lip, "desk-stand-lip", 0)
end)

-- the painted NEW TALE corner wrap (Build 3b): desk-ribbon-new.png, its
-- words painted (no text is written on it), laid by SH.PlaceRibbon
Try("ribbon", function()
    local tab = CreateFrame("Frame", nil, tome or D.root)
    tab:SetFrameLevel(D.OVER)
    if tab.EnableMouse then tab:EnableMouse(false) end
    local art = tab:CreateTexture(nil, "ARTWORK", nil, 0)
    art:SetAllPoints(tab)
    local path = ns.Art and ns.Art.SpacePath and ns.Art.SpacePath("study", "desk-ribbon-new")
    local loaded = false
    if path then
        loaded = (Face and Face.SetArt) and Face.SetArt(art, path, "desk ribbon") or (pcall(art.SetTexture, art, path))
    end
    if not loaded then D.Loud("stand: the NEW TALE ribbon (desk-ribbon-new) did not load (" .. FILE .. ")") end
    SH.ribbonLoaded = loaded and true or false
    SH.ribbonArt = art
    tab:Hide()
    ns.WatchFrame(tab, "desk ribbon")
    SH.ribbon = tab
end)

-- "<", "1 / N" and ">" under the stand's lip (Build 2): three dark walnut
-- boxes with a 1-pixel brass edge, gold-cream words in the book's face;
-- hover brightens the edge and the words (no flat highlight)
local function Box(parent, name)
    local b = CreateFrame("Button", nil, parent)
    b:SetFrameLevel(D.TOP)
    b.fill = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.fill:SetAllPoints(b)
    b.fill:SetColorTexture(SH.STEP.fill[1], SH.STEP.fill[2], SH.STEP.fill[3], SH.STEP.fill[4])
    b.edges = {}
    for i = 1, 4 do b.edges[i] = b:CreateTexture(nil, "BORDER", nil, 1) end
    b.edges[1]:SetPoint("TOPLEFT", b, "TOPLEFT") b.edges[1]:SetPoint("TOPRIGHT", b, "TOPRIGHT")
    b.edges[2]:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT") b.edges[2]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT")
    b.edges[3]:SetPoint("TOPLEFT", b, "TOPLEFT") b.edges[3]:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT")
    b.edges[4]:SetPoint("TOPRIGHT", b, "TOPRIGHT") b.edges[4]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT")
    b.word = b:CreateFontString(nil, "OVERLAY")
    UI.BookFont(b.word, SH.STEP.face, 12)
    b.word:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.word:SetJustifyH("CENTER")
    b.word:SetWordWrap(false)
    b.word:SetShadowOffset(0, 0)
    function b.Lit(on)
        local k = on and SH.STEP.lit or 1
        local e, t = SH.STEP.edge, SH.STEP.text
        for _, x in ipairs(b.edges) do x:SetColorTexture(math.min(1, e[1] * k), math.min(1, e[2] * k), math.min(1, e[3] * k), 1) end
        b.word:SetTextColor(math.min(1, t[1] * k), math.min(1, t[2] * k), math.min(1, t[3] * k), 1)
        b.lit = on and true or false
    end
    b.Lit(false)
    ns.WatchFrame(b, name)
    return b
end
local function Arrow(which, d)
    local b = Box(SH.step, "desk tome " .. which)
    b:RegisterForClicks("LeftButtonUp")
    b.word:SetText(which == "prev" and "<" or ">")
    b:SetScript("OnEnter", function(self) self.Lit(true) end)
    b:SetScript("OnLeave", function(self) self.Lit(false) end)
    b:SetScript("OnClick", function() SH.Step(d) end)
    if UI.WatchClick then UI.WatchClick(b, "desk tome " .. which) end
    b:Show()
    return b
end
Try("steps", function()
    local step = CreateFrame("Frame", nil, D.root)
    step:SetFrameLevel(D.TOP)
    if step.EnableMouse then step:EnableMouse(false) end
    step:Hide()
    ns.WatchFrame(step, "desk tome steps")
    SH.step = step
    SH.countBox = Box(step, "desk tome count")
    if SH.countBox.EnableMouse then SH.countBox:EnableMouse(false) end
    SH.count = SH.countBox.word
    SH.prev = Arrow("prev", -1)
    SH.next = Arrow("next", 1)
end)

-- (every small text here keeps the small-word floor: 12 units or 11 real
-- pixels, ST.FloorUnits)
local function Floor(size, fs)
    if ST.FloorUnits then return ST.FloorUnits(size, fs or ST.frame) end
    return size
end
SH.Floor = Floor
-- (Build 2c: the face is named every time, so a text never keeps a game
-- font it was given before the world loaded)
local function SetSize(fs, kind, size, name)
    local units = size
    size = Floor(size, fs)
    if ST.FloorNote and name then ST.FloorNote(name, units, size) end
    if ST.floored then ST.floored[fs] = size end
    UI.BookFont(fs, kind, size)
    return size
end

-- one real pixel in units, for a region
local function OnePx(r) return (ST.RealK and 1 / math.max(0.05, ST.RealK(r or ST.frame))) or 1 end

-- a box's four edges at one real pixel
local function Edges(b)
    local px = OnePx(b)
    b.edges[1]:SetHeight(px) b.edges[2]:SetHeight(px)
    b.edges[3]:SetWidth(px) b.edges[4]:SetWidth(px)
    b.edgePx = px
end

function SH.PlaceStep()
    local W, H = ST.Size()
    local r = D.Rect("desk-blank-tome")
    if not r then return end
    local fs = math.max(12, math.floor(H * 0.020 + 0.5))
    if SH.step then
        -- (the words in the book's face first, at the floor; the boxes fit them)
        for _, b in ipairs({ SH.prev, SH.countBox, SH.next }) do
            UI.BookFont(b.word, SH.STEP.face, Floor(fs, b.word))
            if ST.floored then ST.floored[b.word] = Floor(fs, b.word) end
        end
        if ST.FloorNote then ST.FloorNote("stand 1 / N", fs, Floor(fs, SH.count)) end
        local size = Floor(fs, SH.count)
        local h = math.ceil(size * 1.2 + 6)
        local function W1(b) return math.max(SH.STEP.minW, math.ceil((tonumber(b.word:GetStringWidth()) or 0) + 12)) end
        local pw, cw2, nw = W1(SH.prev), W1(SH.countBox), W1(SH.next)
        pw = math.max(pw, h) nw = math.max(nw, h)
        local total = pw + cw2 + nw + SH.STEP.gap * 2
        local cx = (r[1] + r[3] / 2) * W
        local cy = (r[2] + r[4]) * H + h * 0.5 + 4
        SH.step:ClearAllPoints()
        SH.step:SetPoint("CENTER", ST.frame, "TOPLEFT", cx, -cy)
        SH.step:SetSize(total, h)
        SH.prev:SetSize(pw, h) SH.countBox:SetSize(cw2, h) SH.next:SetSize(nw, h)
        SH.prev:ClearAllPoints()
        SH.prev:SetPoint("LEFT", SH.step, "LEFT", 0, 0)
        SH.countBox:ClearAllPoints()
        SH.countBox:SetPoint("LEFT", SH.prev, "RIGHT", SH.STEP.gap, 0)
        SH.next:ClearAllPoints()
        SH.next:SetPoint("LEFT", SH.countBox, "RIGHT", SH.STEP.gap, 0)
        for _, b in ipairs({ SH.prev, SH.countBox, SH.next }) do Edges(b) b.Lit(b.lit) end
    end
end

-- lays the painted corner wrap on a cover `cw` by `ch` (units): a square
-- SH.RIBBON.side of the width, SH.RIBBON.out of the width past the cover's
-- top right corner to the right and up. Returns nothing; SH.tabAt is where
-- it lies (from the cover's top left, units).
function SH.PlaceRibbon(cw, ch)
    local tab, R = SH.ribbon, SH.RIBBON
    if not (tab and tome) then return nil end
    local side, out = cw * R.side, cw * R.out
    tab:ClearAllPoints()
    tab:SetPoint("TOPRIGHT", tome, "TOPLEFT", cw + out, out)
    tab:SetSize(side, side)
    SH.tabAt = { x = cw + out - side, y = -out, w = side, h = side }
    return SH.tabAt
end

-- the least air (units) between the wrap's cloth and a circle (the bezel's
-- widest outline) at cx, cy of radius r, over the columns the circle spans;
-- nil where they share no column. Below 0: they overlap.
function SH.RibbonGap(cx, cy, r)
    local at, foot = SH.tabAt, SH.RIBBON.foot
    if not (at and cx and cy and r) then return nil end
    local n, gap = #foot, nil
    for i = 1, n do
        local x0, x1 = at.x + at.w * (i - 1) / n, at.x + at.w * i / n
        local dx = (cx < x0 and x0 - cx) or (cx > x1 and cx - x1) or 0
        if dx < r then
            local top = cy - math.sqrt(r * r - dx * dx)
            local g = top - (at.y + at.h * foot[i])
            if gap == nil or g < gap then gap = g end
        end
    end
    return gap
end

-- ---------------------------------------------------------
-- Dressing the cover
-- ---------------------------------------------------------
local function Width(fs, text)
    local W = UI.shelf and UI.shelf.TextWidth
    if W then
        local ok, w = pcall(W, fs, text)
        if ok and tonumber(w) then return w end
    end
    fs:SetText(text)
    return tonumber(fs:GetStringWidth()) or 0
end

-- the facts line under the title, as many whole parts as fit in `bw`
function SH.WriteFacts(st, bw, size)
    local fs = SH.facts
    if not fs then return nil end
    local units = size
    size = Floor(size, fs)
    if ST.FloorNote then ST.FloorNote("stand small line", units, size) end
    UI.BookFont(fs, SH.FACTS.face, size)
    if ST.floored then ST.floored[fs] = size end
    SH.factsSize = size
    local parts = SH.FactParts(st)
    while #parts > 0 do
        -- (the wide gaps first, then narrow ones, then one part fewer)
        for _, sep in ipairs({ SH.SEP, SH.SEP_TIGHT }) do
            local text = table.concat(parts, sep)
            if Width(fs, text) <= bw then
                fs:SetText(text)
                return text
            end
        end
        parts[#parts] = nil
    end
    fs:SetText("")
    return nil
end

-- The emblem on the stand's book (Build 2c, as the mockup): a brass ring
-- #e2be74, inside it the leather darkened (`dark` of its own colour), the
-- place's emblem in burnished gold #e8c982 over it, lifted (UI_CoverFace)
SH.GROUND = { dark = 0.55, ink = { 0.910, 0.788, 0.510 }, brass = { 0.886, 0.745, 0.455 } }
function SH.Ground(col)
    col = type(col) == "table" and col or { 0.2, 0.12, 0.08 }
    local k = SH.GROUND.dark
    return { paper = { (tonumber(col[1]) or 0) * k, (tonumber(col[2]) or 0) * k, (tonumber(col[3]) or 0) * k },
        ink = SH.GROUND.ink, brass = SH.GROUND.brass }
end
SH.KIND_MARK = {
    dungeon = "Interface\\AddOns\\Retold\\Media\\Emblems\\cave.png",
    raid = "Interface\\AddOns\\Retold\\Media\\Emblems\\siege.png",
    world = "Interface\\AddOns\\Retold\\Media\\Emblems\\travel.png",
}
function SH.Dress(st)
    local W, H = ST.Size()
    local r = D.Rect("desk-blank-tome") or { 0, 0, 0.1, 0.2 }
    local cw, ch = r[3] * W, r[4] * H
    SH.coverH = ch
    local B, BT = UI.storyBook, UI.BOOK_THEME
    if not (st and tome and SH.leather and SH.title and B and B.SpineOf and UI.BookCover and BT) then return false end
    local spine = B.SpineOf(st).color
    local cover = UI.BookCover(spine)
    -- (Build 3b) the plain leather, drawn as painted: not turned, vertex
    -- colour 1, 1, 1, no grey
    local file = cover.plain or cover.file
    local loaded = (Face and Face.SetArt) and Face.SetArt(SH.leather, UI.BookArt(file), "stand cover")
        or (SH.leather:SetTexture(UI.BookArt(file)) ~= false)
    SH.leather:SetTexCoord(0, 1, 0, 1)
    SH.leather:SetVertexColor(1, 1, 1, 1)
    if SH.leather.SetDesaturation then pcall(SH.leather.SetDesaturation, SH.leather, 0) end
    SH.leather:Show()
    SH.leatherKind, SH.leatherLoaded = file, loaded and true or false
    if not cover.plain then
        D.Loud("stand: cover " .. tostring(cover.file) .. " has no plain leather, the plated cover shows (" .. FILE .. ")")
    elseif not loaded then
        D.Loud("stand: " .. tostring(file) .. " did not load (" .. FILE .. ")")
    end
    -- from the top: the wrap, the emblem in its bezel, the title
    local L, St = SH.LAYOUT, BT.stamp
    local mid = BT.plainMid or 0.5
    SH.PlaceRibbon(cw, ch)
    local esize = cw * L.disc
    local ehalf = esize * (BT.bezelReach or 2) / 2
    local ey = L.emblemY
    SH.emblemY, SH.titleY = ey, L.titleY
    SH.emblemMid = { cw * mid, ch * ey, ehalf }
    local tx, ty, bw, bh = cw * mid, ch * SH.titleY, cw * L.titleW, ch * L.titleH
    SH.icon = nil
    local stampTop, stampBottom
    if SH.face then
        local icon = ns.GetAdventureIcon and ns.GetAdventureIcon(st) or nil
        -- (never an empty disc: a place with no emblem takes its kind's mark)
        if not icon or icon == "" then icon = SH.KIND_MARK[st.kind] or SH.KIND_MARK.world end
        SH.icon = icon
        -- (no look passed: the stand's leather carries no plate to lower;
        -- the emblem set into its kind's bezel, on the board's middle)
        SH.bezelKind = ns.BookKindWord and ns.BookKindWord(st) or nil
        Face.Dress(SH.face, cover, nil, icon, cw, ch, { ground = SH.Ground(cover.color or spine), y = ey,
            size = L.disc / ((St and St.size) or 0.30), bezel = SH.bezelKind, x = mid })
        if SH.face.stamped then stampTop, stampBottom = ch * ey - ehalf, ch * ey + ehalf end
    end
    -- the title: Cinzel capitals (by the face, the saved title is unchanged),
    -- cream with a dark shadow one real pixel down-right
    local TT = SH.TITLE
    local px1 = OnePx(tome)
    SH.title:SetTextColor(TT.color[1], TT.color[2], TT.color[3])
    SH.title:SetShadowColor(TT.shadow[1], TT.shadow[2], TT.shadow[3], TT.shadow[4])
    SH.title:SetShadowOffset(px1, -px1)
    SH.title:ClearAllPoints()
    SH.title:SetPoint("CENTER", tome, "TOPLEFT", tx, -ty)
    local small = Floor(12, SH.title)
    local big = math.max(small, L.big)
    if Face and Face.FitTitle then
        SH.titleSize, SH.titleText, SH.titleWhole = Face.FitTitle(SH.title, SH.Title(st), bw, bh, big, small, TT.face)
    else
        UI.BookFont(SH.title, TT.face, small)
        SH.titleSize, SH.titleText, SH.titleWhole = small, SH.Title(st), nil
        SH.title:SetText(SH.titleText)
        D.Loud("stand: the cover face is missing, the title is not fitted (" .. FILE .. ")")
    end
    if ST.floored then ST.floored[SH.title] = SH.titleSize end
    SH.title:SetHeight(bh + 2)
    SH.title:Show()
    SH.titleBox = { w = bw, h = bh }
    -- (the lines the title takes: what the game drew, else its own count)
    local okL, nl = pcall(function() return SH.title:GetNumLines() end)
    nl = okL and tonumber(nl) or 0
    if nl < 1 or nl > 2 then nl = (Face and Face.FitTitle and #(SH.titleText or "") > 0) and 1 or 0 end
    SH.titleLines = nl
    local textH = math.min(bh, math.max(1, nl) * SH.titleSize * ((Face and Face.LINE) or 1.18))
    -- (Build 2) the run line in a footer at the cover's foot: a faint gold
    -- rule over it, the cream line centred under the rule on the board's
    -- middle, all ending above the stand's brass lip (Build 3b: no band)
    SH.factsAt, SH.factsAir, SH.lineTop = nil, nil, nil
    if SH.facts then
        local F = SH.FOOTER
        local lineW = cw * math.min(mid, 1 - mid) * 2 * F.lineW
        local text = SH.WriteFacts(st, lineW, SH.FACTS.size)
        SH.factsText = text
        local fsize = SH.factsSize or SH.FACTS.size
        local lh = fsize * 1.2
        local lip = ch * SH.LIP_TOP
        local px = OnePx(tome)
        if text then
            local y = lip - F.pad - lh / 2                 -- the line's centre
            local ruleY = y - lh / 2 - F.pad               -- the rule's top
            SH.facts:SetTextColor(SH.FACTS.color[1], SH.FACTS.color[2], SH.FACTS.color[3])
            SH.facts:SetShadowColor(SH.FACTS.shadow[1], SH.FACTS.shadow[2], SH.FACTS.shadow[3], SH.FACTS.shadow[4])
            SH.facts:SetShadowOffset(px, -px)
            SH.facts:ClearAllPoints()
            SH.facts:SetPoint("CENTER", tome, "TOPLEFT", tx, -y)
            SH.facts:SetWidth(lineW)
            SH.facts:SetHeight(lh + 1)
            SH.facts:Show()
            if SH.rule then
                SH.rule:ClearAllPoints()
                SH.rule:SetPoint("TOP", tome, "TOPLEFT", tx, -ruleY)
                SH.rule:SetSize(cw * F.ruleW, px)
                SH.rule:SetColorTexture(F.rule[1], F.rule[2], F.rule[3], F.rule[4])
                SH.rule:Show()
            end
            SH.factsAt = "footer above the lip"
            SH.factsAir = { ruleY - (ty + textH / 2), lip - (y + lh / 2) }
            SH.lineTop = ruleY
        else
            SH.facts:Hide()
            if SH.rule then SH.rule:Hide() end
            SH.lineTop = lip
        end
    end
    -- the order from the top and the gaps between (units)
    SH.order = { emblemTop = stampTop, emblemBottom = stampBottom,
        titleTop = ty - textH / 2, titleBottom = ty + textH / 2, line = SH.lineTop }
    if SH.blank then
        SH.blank:Hide()
        if SH.blank.rtPlaceholder then SH.blank.rtPlaceholder:Hide() end
    end
    return true
end

function SH.Undress()
    if SH.leather then SH.leather:Hide() end
    if SH.title then SH.title:Hide() end
    if SH.facts then SH.facts:Hide() end
    if SH.rule then SH.rule:Hide() end
    SH.titleText, SH.titleSize, SH.factsText, SH.icon = nil, nil, nil, nil
    SH.titleWhole, SH.titleLines, SH.order, SH.leatherKind, SH.tabAt = nil, nil, nil, nil, nil
    SH.bezelKind, SH.emblemMid, SH.leatherLoaded = nil, nil, nil
    if SH.face then Face.Hide(SH.face) end
    if SH.blank then ns.Art.Place(SH.blank, "study", "desk-blank-tome") end
end

-- ---------------------------------------------------------
-- What lies on the stand
-- ---------------------------------------------------------
function SH.Sync()
    local list = SH.Books()
    local n = SH.Count()
    SH.list = list
    SH.unread = n
    SH.at = math.max(1, math.min(SH.at, math.max(1, #list)))
    local st = list[SH.at]
    local unread = st and SH.unreadIds and SH.unreadIds[st.id or st] or false
    SH.mode = st and (unread and "unread" or "latest") or "blank"
    SH.st = st
    local ok, dressed = pcall(SH.Dress, st)
    if not ok then
        ns.Debug("error", FILE .. ": dress: " .. tostring(dressed))
        D.Loud("stand: the book's cover could not be dressed, the blank tome shows (" .. FILE .. ")")
    end
    if not (st and ok and dressed) then
        SH.st = nil
        SH.mode = "blank"
        SH.Undress()
    end
    -- (the shown book decides: the tab only on an unread one)
    local ribbonOn = SH.mode == "unread"
    if SH.ribbon then SH.ribbon:SetShown(ribbonOn) end
    local many = SH.st ~= nil and #list >= 2
    if SH.step then
        if many then SH.count:SetText(SH.at .. " / " .. #list) end
        SH.step:SetShown(many and true or false)
    end
    SH.PlaceStep()
    if tome and tome.EnableMouse then tome:EnableMouse(SH.st ~= nil) end
    local line = string.format("unread %d, books %d, at %d, showing %s, ribbon %s", n, #list, SH.st and SH.at or 0,
        SH.st and tostring(SH.st.id) or "blank", ribbonOn and "yes" or "no")
    if line ~= SH.line then
        SH.line = line
        ns.Debug("ui", "desk show: " .. line)
    end
    return SH.mode
end

-- steps through the books on the stand (round)
function SH.Step(d)
    local list = SH.list or SH.Books()
    if #list < 2 then return end
    SH.at = ((SH.at - 1 + d) % #list) + 1
    SH.Sync()
end

-- opens the book on show on the open book; an unread one is then read
function SH.Open()
    local st = SH.st
    if not st then return false end
    local id = st.id
    local was = SH.mode
    local shown = D.Open({ type = "story", id = id })
    if was == "unread" and ns.MarkTaleRead then ns.MarkTaleRead(id) end
    SH.opened = id
    SH.at = 1
    if ST.IsShown() then SH.Sync() end
    return shown
end
if tome then tome:SetScript("OnClick", function() SH.Open() end) end

-- ---------------------------------------------------------
-- What the game really drew (self-check)
-- ---------------------------------------------------------
local function Px(fs, size)
    local ok, es = pcall(function() return fs:GetEffectiveScale() end)
    es = ok and tonumber(es) or 1
    return math.floor((tonumber(size) or 0) * es + 0.5)
end

-- a piece is drawn when it and every parent up to the window show
local function Drawn(r)
    if not (r and r.IsVisible) then return false end
    local ok, v = pcall(r.IsVisible, r)
    return ok and v and true or false
end

-- (Build 2c) the file a text really carries, and a loud word in a test
-- build when it is one of the game's own fonts
SH.GAME_FONTS = { "FRIZQT", "ARIALN", "MORPHEUS", "SKURRI" }
function SH.FaceOf(fs, name)
    if not (fs and fs.GetFont) then return "none" end
    local ok, file = pcall(fs.GetFont, fs)
    local face = (ok and type(file) == "string" and file:match("([^\\/]+)%.[tToO][tT][fF]$")) or "unread"
    for _, g in ipairs(SH.GAME_FONTS) do
        if face:upper():find(g, 1, true) then
            -- (1.4.0) a text still waiting for its book face (the game had not
            -- loaded it yet) is told as waiting, not shouted as an error: it
            -- asks again by itself and the later proof shows the real face
            if UI.BookFontIsPending and UI.BookFontIsPending(fs) then
                return face .. " (waiting for the book face)"
            end
            D.Loud("stand: " .. tostring(name) .. " is in the game's font " .. face .. " (" .. FILE .. ")")
            return face .. " (GAME FONT)"
        end
    end
    return face
end

function SH.Proof()
    local parts = { SH.line or "not laid" }
    local size = SH.title and select(2, SH.title:GetFont()) or 0
    local ptReal = function(fs, sz) return ST.PtReal and ST.PtReal(sz, fs) or (Px(fs, sz) .. " pt") end
    local k = (ST.RealK and tome and ST.RealK(tome)) or 1
    local function P(u) return u and string.format("%.0f", u * k) or "?" end
    parts[#parts + 1] = string.format("title %d chars at %s", SH.titleText and #SH.titleText or 0, SH.titleText and ptReal(SH.title, size) or "0 pt")
    if SH.titleText and SH.titleBox then
        parts[#parts + 1] = string.format("title face %s, %d lines, fitted whole %s, box %sx%s px", SH.FaceOf(SH.title, "the title"),
            SH.titleLines or 0, SH.titleWhole and "yes" or "no", P(SH.titleBox.w), P(SH.titleBox.h))
    end
    if SH.facts and SH.factsSize then
        -- (Pass 1e: face, units, ref px, physical px, the words, where it
        -- stands and the air above and below it in physical px)
        local face = SH.FaceOf(SH.facts, "the run line")
        local air = SH.factsAir
        parts[#parts + 1] = string.format("small line %s, %s, \"%s\", %s, air above %s px, below %s px", face, ptReal(SH.facts, SH.factsSize),
            tostring(SH.factsText or ""), tostring(SH.factsAt or "not laid"),
            air and string.format("%.1f", air[1] * k) or "?", air and string.format("%.1f", air[2] * k) or "?")
        -- (Build 2) the footer as drawn
        parts[#parts + 1] = string.format("footer band none, rule %s", (SH.rule and Drawn(SH.rule)) and "drawn" or "NOT DRAWN")
    end
    local face = SH.face
    local emblem = face and face.stamped and Drawn(face.icon) and face.icon:GetTexture() ~= nil
    parts[#parts + 1] = "emblem drawn " .. (emblem and "yes" or "no") .. (face and "" or " (no face)")
    -- (Build 3b) the plain leather as painted, and the bezel the emblem sits in
    parts[#parts + 1] = "leather " .. (SH.st and (tostring(SH.leatherKind or "?") .. " untinted"
        .. (SH.leatherLoaded == false and " (NOT LOADED)" or "")) or "none")
    local bz = face and face.bezel
    parts[#parts + 1] = "bezel " .. (bz and (tostring(bz) .. " drawn " .. ((emblem and face.bezelLoaded ~= false and Drawn(face.rim)) and "yes" or "no"))
        or "none")
    parts[#parts + 1] = "emblem ground drawn " .. ((emblem and face.grounded and Drawn(face.under)) and "yes, gold on dark" or "no")
    parts[#parts + 1] = "lift drawn " .. ((emblem and face.lift and Drawn(face.lift)) and "yes" or "no")
    -- (Build 2c) the order from the top: ribbon, emblem, title, line (Build
    -- 3b: the ribbon is judged by its painted cloth against the bezel's widest
    -- outline, column by column)
    local O = SH.order
    if SH.st and O then
        local M = SH.emblemMid
        local g1 = (SH.mode == "unread" and M and O.emblemTop) and SH.RibbonGap(M[1], M[2], M[3]) or nil
        local g2 = O.emblemBottom and (O.titleTop - O.emblemBottom) or nil
        local g3 = O.line and (O.line - O.titleBottom) or nil
        local okOrder = (g1 == nil or g1 >= 0) and (g2 == nil or g2 >= 0) and (g3 == nil or g3 >= 0)
        parts[#parts + 1] = string.format("order ribbon, emblem, title, line: %s (gaps %s/%s/%s px)", okOrder and "yes" or "no",
            g1 and P(g1) or "-", g2 and P(g2) or "-", g3 and P(g3) or "-")
        -- (a cover under SH.JUDGE_H units, a window smaller than the game
        -- allows, cannot hold the tab's floor-sized words: said, not loud)
        local small = (SH.coverH or 0) < SH.JUDGE_H
        if small then parts[#parts] = parts[#parts] .. " (cover too small to judge)" end
        if not okOrder and not small then D.Loud("stand: the cover's pieces overlap (ribbon, emblem, title, line) (" .. FILE .. ")") end
    end
    parts[#parts + 1] = "facts " .. ((SH.factsText and SH.facts and SH.facts:IsShown()) and ("yes, " .. #SH.factsText .. " chars") or "no")
    local tabDrawn = SH.ribbon and Drawn(SH.ribbon)
    parts[#parts + 1] = "ribbon drawn " .. (tabDrawn and "yes" or "no")
    if tabDrawn then
        local turned = rawget(SH.ribbon, "_rotation") ~= nil or (SH.ribbonArt and rawget(SH.ribbonArt, "_rotation") ~= nil)
        parts[#parts + 1] = string.format("ribbon painted%s, %s %s", SH.ribbonLoaded and "" or " (NOT LOADED)",
            turned and "(TURNED)" or "not turned", D.ScreenRect(SH.ribbon))
    end
    -- (Build 2) the page marks under the lip
    if SH.step and SH.step:IsShown() then
        parts[#parts + 1] = string.format("page marks \"< %s >\" in %s, boxes %s/%s/%s u wide, %s", tostring(SH.count:GetText()),
            SH.FaceOf(SH.count, "the page marks"),
            math.floor(SH.prev:GetWidth() + 0.5), math.floor(SH.countBox:GetWidth() + 0.5), math.floor(SH.next:GetWidth() + 0.5),
            Drawn(SH.countBox) and "drawn" or "NOT DRAWN")
    else
        parts[#parts + 1] = "page marks none"
    end
    parts[#parts + 1] = "cover " .. (tome and D.ScreenRect(tome) or "none") .. (tome and Drawn(tome) and "" or " (not drawn)")
    local bad = D.failed[FILE]
    parts[#parts + 1] = "built whole " .. ((SH.built and not bad) and "yes" or ("no" .. (bad and (": " .. table.concat(bad, ", ")) or "")))
    return table.concat(parts, ", ")
end

D.OnSync(function() SH.Sync() end)
D.OnLog(function()
    SH.proof = SH.Proof()
    if ns.SelfCheckNote then ns.SelfCheckNote("desk show", SH.proof) end
    ns.Debug("ui", "desk show: " .. SH.proof)
end)

-- (the setup's last line: a file stopped half-way never says this)
SH.built = true
D.Built("show")
