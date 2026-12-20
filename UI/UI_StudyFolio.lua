local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE OPEN JOURNAL ON THE DESK (1.4 UI overhaul, wave 3, package 3B; fix
-- round 1; Pass 1c; Pass 1e, the author's look of 19 Dec: every word
-- really painted, the head never cut, three slips that fit).
-- The open folio lies on the desk at desk-folio's rect. Its two pages are
-- its own page boxes on the painting's paper (ns.Art.FOLIO_PAGES, shares of
-- the desk-folio painting), not the big book's numbers.
--   paper  the painting toned to aged parchment by one vertex colour
--          (FO.PAPER, its middle tone about #e4cfa8), the same by day, dusk
--          and night. Nothing lies over the paper but our ink.
--   ink    one table (FO.INK_*): crimson heads and memory heads (#781717,
--          lit #8b1a1a), espresso text (#1f140d), muted brown seconds and
--          the subtitle (#4e392b). No gold, tan or orange.
--   type   heads in the engraver's capitals (Cinzel Bold, "label"); lead-ins,
--          the name and the My Journey link in Crimson Pro Bold ("bold");
--          bodies, quotes and seconds in Crimson Pro Medium, upright.
--   slip   each entry on its own soft cream slip (#f6eee0 at 88 percent)
--          with a 1-pixel border (#9e8462 at 65 percent) and a 1-pixel soft
--          shadow under it, drawn at one real pixel; the whole slip is the
--          click; hover takes the fill to 100 percent and darkens the
--          border, nothing glows.
--   left   "TONIGHT'S CHRONICLE" alone on its row (one line at 14 or 13
--          units, else two stacked lines, never cut); the name line (the
--          name in bold capitals, "Lv X Class - Zone" muted, one row when
--          both fit); up to 3 slips from ns.TonightPage(...).slips, each a
--          bold lead on ONE line and a muted second line on ONE line (the
--          long wording first, then the short one; a lead takes two lines
--          only when every slip still fits; a second line that fits in
--          neither wording is left off; a slip is dropped whole only as the
--          last resort, logged with its numbers); at the page's foot
--          "Open My Journey ->", a crimson underlined word link.
--   right  "LATEST THOUGHTS" at the left head's size, "Recent memories in
--          case you missed them" (one line, stepping down to the floor;
--          else a fixed break in two), then up to 3 memory slips: a crimson
--          "Campfire - 22m ago" and the memory upright (3 lines at most).
--          To fit three: the slips' padding gives way (6, 5, 4), then the
--          short form of a memory, then the oldest is left off.
-- Every text is set by ONE function (FO.Set): face, size, colour, words,
-- width, then the height the game measures, then its anchor; no line clamp,
-- so the game can never add dots. A sync is laid again on the next frame
-- and once more a second later while the journal shows (a height measured
-- before the face arrived is wrong).
-- The words are shortened where they are made (Stories/Tonight.lua,
-- Features/Recall/RecallRecent.lua), never here. Nothing a player typed is
-- changed. The proof lives in UI_StudyFolioProof.lua.
-- =========================================================
local ST = UI.study
local D = ST and ST.desk_
local A = ns.Art
if not (D and A and A.FOLIO_PAGES) then return end
local FILE = "UI_StudyFolio.lua"
local function Try(piece, fn) return D.Try(FILE, piece, fn) end

local FO = { lines = { left = {}, right = {} }, boxes = { left = {}, right = {} } }
D.folio = FO
FO.FILE = FILE

-- ---------------------------------------------------------
-- The journal's colours (one table; nothing else is used on it)
-- ---------------------------------------------------------
FO.INK_HEAD = { 0.471, 0.090, 0.090 }      -- deep crimson #781717
FO.INK_HEAD_LIT = { 0.545, 0.102, 0.102 }  -- #8b1a1a (under the pointer)
FO.INK = { 0.165, 0.114, 0.082 }           -- (Build 2b) warm espresso #2a1d15: main text
FO.MUTED = { 0.306, 0.224, 0.169 }         -- muted brown #4e392b: the level line and subtitle (bare paper)
FO.SECOND = { 0.455, 0.361, 0.282 }        -- (Build 2) #745c48: second lines ON a slip (5.4 to 1 on the cream)
FO.LIGHT = { 0.306, 0.224, 0.169 }         -- the quiet lines (the seconds' brown)
FO.CREAM = { 0.965, 0.933, 0.878 }         -- the pill's letters
-- the paper's tone: the painting (median #f3e7cd, brightest #faf2dd, read
-- from the file) times this is about #e4cfa8, its brightest #ebd9b5
FO.PAPER = { 0.938, 0.896, 0.820 }
FO.PAPER_MEDIAN = { 243, 231, 205 }
FO.PAPER_TOP = { 250, 242, 221 }
FO.SLIP = { 0.980, 0.949, 0.890, 0.62 }    -- (Build 2b) #faf2e3 at 62%, as the rounded slip is painted
FO.SLIP_HOVER = 1.00
FO.EDGE = { 0.620, 0.518, 0.384, 0.45 }    -- #9e8462 at 45%
FO.EDGE_HOVER = 0.85
FO.EDGE_DARK = 0.82                        -- the border's colour under the pointer
FO.SHADOW = { 0.20, 0.12, 0.06, 0.20 }     -- the 1-pixel shadow under a slip
FO.PILL = { 0.620, 0.137, 0.137, 1 }       -- the NEW pill's crimson #9e2323 (Build 2)
FO.BAR = { 0.561, 0.408, 0.161, 1 }        -- a memory's left accent bar #8f6829 (Build 2)
FO.BAR_W = 3                               -- its width, units
FO.BADGE = 18                              -- a memory's round kind badge, units
-- (Build 2b) the rounded slip (Dev/art/make_recall_kinds.py): its 9-slice
-- margins in pixels and the shadow it lays past the slip, units
FO.SLICE = "Interface\\AddOns\\Retold\\Media\\UI\\folio-slip.png"
FO.SLICE_MARGINS = { 6, 6, 8, 8 }
FO.SLICE_SHADOW = 2
FO.BAR_INSET = 4                           -- the bar's ends, inside the rounded edge
FO.BAR_PAD = 10                            -- a memory's words after the bar
FO.HEAD_GAP = 3                            -- a memory's head row to its quote
FO.ICON = 16                               -- a left slip's ink icon, units
FO.RULE = { 0.620, 0.518, 0.384, 0.35 }    -- the hairline under each page's head
FO.FLOURISH = "Interface\\AddOns\\Retold\\Media\\UI\\folio-flourish.png"
FO.FLOURISH_SIZE = { 96, 12 }
FO.FLOURISH_A = 0.45
-- the badge pictures, by RecentThoughts' `badge` (drawn by Dev/art/make_recall_kinds.py)
FO.BADGES = {
    campfire = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-campfire.png",
    flight = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-flight.png",
    reunion = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-reunion.png",
    road = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-road.png",
}

-- the faces (UI.BOOK_THEME.fonts keys)
FO.FACE = { head = "label", lead = "bold", body = "body", second = "body", pill = "bold", link = "bold", name = "bold",
    slipName = "body" }   -- (Build 2) the name after a bold label ("Open Grudge: [name]") is regular
-- the words of the pages
FO.WORDS = {
    left = "TONIGHT'S CHRONICLE",
    leftTwo = "TONIGHT'S\nCHRONICLE",
    right = "LATEST THOUGHTS",
    rightTwo = "LATEST\nTHOUGHTS",
    rightSub = "Recent memories in case you missed them",
    rightSubTwo = "Recent memories\nin case you missed them",
    link = "Open My Journey ->",
    new = "NEW",
}
FO.LINES = { lead = 1, leadTall = 2, sub = 1, head = 1, quote = 3, sub2 = 2, info = 2, quiet = 3 }
FO.SLIPS = 3
FO.HEAD_SIZES = { 14, 13 }   -- the heads, one line at the first that fits
FO.BODY_PX = 12          -- reference pixels a body aims at
FO.MIN = 12              -- the smallest text, in units
FO.PADX, FO.PADY = 8, 6  -- air inside a slip
FO.PAD_STEPS = { 6, 5, 4 }   -- the slip's top and bottom air gives way before a slip drops
-- (Build 2b) the right page gives back its head gap first, then the air
FO.AIR_STEPS = { { 6, 3 }, { 6, 2 }, { 6, 1 }, { 5, 1 }, { 4, 1 } }
FO.padY = FO.PADY        -- the air the slips are laid with now
FO.GAP = 6               -- between two memories (right page)
FO.GAP_MIN, FO.GAP_MAX = 4, 12   -- (Build 2) the left page's even gaps: head-slip, slip-slip, slip-link
FO.MARGIN = 0.025        -- a page's inner side margin, a share of its width
FO.TOO = "..."           -- what a cut text would end in (never allowed)

Try("folio", function()
    FO.frame = D.Station("folio", "desk-folio")
    if FO.frame.EnableMouse then FO.frame:EnableMouse(false) end
    FO.art = D.Paint(FO.frame, "desk-folio", 0)
    if FO.art and FO.art.SetVertexColor then FO.art:SetVertexColor(FO.PAPER[1], FO.PAPER[2], FO.PAPER[3], 1) end
end)

-- "#e4cfa8": the page's tone as the game draws it (the painting's median
-- times the vertex colour it really carries)
function FO.PaperRGB(top)
    local r, g, b = FO.PAPER[1], FO.PAPER[2], FO.PAPER[3]
    if FO.art and FO.art.GetVertexColor then
        local ok, vr, vg, vb = pcall(FO.art.GetVertexColor, FO.art)
        if ok and tonumber(vr) and tonumber(vg) and tonumber(vb) then r, g, b = vr, vg, vb end
    end
    local m = top and FO.PAPER_TOP or FO.PAPER_MEDIAN
    return m[1] * r, m[2] * g, m[3] * b
end
function FO.PaperHex(top)
    local r, g, b = FO.PaperRGB(top)
    return string.format("#%02x%02x%02x", math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5))
end

local function Text(parent, kind)
    local fs = UI.BookText(parent, "OVERLAY", "body", 12)
    fs:SetJustifyH("LEFT")
    if fs.SetJustifyV then fs:SetJustifyV("TOP") end
    fs:SetShadowOffset(0, 0)
    fs:SetWordWrap(true)
    if fs.SetNonSpaceWrap then pcall(fs.SetNonSpaceWrap, fs, false) end
    fs.kind = kind
    return fs
end
FO.Text = Text

local function Page(side)
    local p = CreateFrame("Frame", nil, FO.frame)
    p:SetFrameLevel(D.OVER)
    if p.EnableMouse then p:EnableMouse(false) end
    p:Show()
    ns.WatchFrame(p, "desk folio " .. side)
    p.head = Text(p, "head")
    p.sub = Text(p, "sub")
    p.sub:Hide()
    return p
end

Try("left page", function()
    FO.left = Page("left")
    FO.left.name = Text(FO.left, "name")
    FO.left.info = Text(FO.left, "info")
end)
Try("right page", function()
    FO.right = Page("right")
end)

-- "Open My Journey ->" at the foot of the left page: a crimson underlined
-- word (the click that was the MY JOURNEY button; the same proof names)
Try("journey link", function()
    local b = CreateFrame("Button", nil, FO.left)
    b:SetFrameLevel(D.OVER + 1)
    b:RegisterForClicks("LeftButtonUp")
    b.word = Text(b, "link")
    b.line = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.line:SetColorTexture(FO.INK_HEAD[1], FO.INK_HEAD[2], FO.INK_HEAD[3], 1)
    local function Lit(on)
        local c = on and FO.INK_HEAD_LIT or FO.INK_HEAD
        b.word:SetTextColor(c[1], c[2], c[3], 1)
        b.line:SetColorTexture(c[1], c[2], c[3], 1)
        b.lit = on
    end
    b.Lit = Lit
    b:SetScript("OnEnter", function() Lit(true) end)
    b:SetScript("OnLeave", function() Lit(false) end)
    b:SetScript("OnClick", function()
        FO.clicked = { type = "journey" }
        local ok, shown = false, false
        if UI.WayIn then ok, shown = pcall(UI.WayIn, "the desk journal", "journey")
        elseif UI.journey and UI.journey.Open then ok, shown = pcall(UI.journey.Open) end
        if not ok then ns.Debug("error", "desk journal, My Journey: " .. tostring(shown)) end
    end)
    ns.WatchFrame(b, "desk folio journey button")
    if UI.WatchClick then UI.WatchClick(b, "desk folio journey button") end
    FO.link = b
end)

-- ---------------------------------------------------------
-- Sizes (units of the window), each through the small-word floor
-- ---------------------------------------------------------
local function FloorPx(units, px)
    units = ST.FloorUnits and ST.FloorUnits(units, FO.frame) or math.max(FO.MIN, units)
    if px and ST.RefK then
        local need = px / math.max(0.05, ST.RefK(FO.frame))
        if need > units then units = math.ceil(need * 2) / 2 end
    end
    return units
end
FO.FloorPx = FloorPx

-- body, second, pill
function FO.Sizes()
    local _, h = ST.Size()
    local want = math.max(FO.MIN, math.floor(h * 0.020 + 0.5))
    local body = FloorPx(want, FO.BODY_PX)
    local second = FloorPx(math.max(FO.MIN, body - 1))
    local pill = FloorPx(FO.MIN)
    if ST.FloorNote then
        ST.FloorNote("journal body", want, body)
        ST.FloorNote("journal NEW pill", FO.MIN, pill)
    end
    return body, second, pill
end

-- a page's box on the folio (units of the window): x, y, w, h from the
-- folio's top left, from the journal's own page shares
function FO.PageBox(side)
    local W, H = ST.Size()
    local r = D.Rect("desk-folio") or { 0, 0, 1, 1 }
    local fw, fh = r[3] * W, r[4] * H
    local P = A.FOLIO_PAGES[side == "right" and "right" or "left"]
    return P[1] * fw, P[2] * fh, P[3] * fw, P[4] * fh
end
function FO.Margin(w) return math.max(2, math.floor(w * FO.MARGIN + 0.5)) end

-- The height of a text as the game wraps it, unclipped. In the game
-- GetStringHeight can say 0 before the width is known: then it is worked
-- out from the text's one-line width.
function FO.Height(fs, size)
    local h = tonumber(fs.GetStringHeight and fs:GetStringHeight()) or 0
    if h > 0 then return h end
    local get = fs.GetUnboundedStringWidth or fs.GetStringWidth
    local ok, uw = pcall(get, fs)
    local w = tonumber(fs.GetWidth and fs:GetWidth()) or 0
    local n = 1
    if ok and tonumber(uw) and uw > 0 and w > 0 then n = math.ceil(uw / w) end
    local _, nl = (fs.GetText and fs:GetText() or ""):gsub("\n", "")
    return (n + nl) * size * 1.2
end
-- the lines a measured height holds
function FO.LinesOf(h, size) return math.max(1, math.floor(h / (size * 1.2) + 0.75)) end

-- the width of a text on one line
function FO.OneLineWidth(fs)
    local get = fs.GetUnboundedStringWidth or fs.GetStringWidth
    local ok, w = pcall(get, fs)
    return ok and tonumber(w) or 0
end

-- A face on a text, then the text, then a check that it really measures:
-- a book face the game has not taken yet (or one another addon swapped
-- out) falls back to the game's own font so the words are never blank.
-- Returns why it fell back, or nil.
FO.FALLBACK = "Fonts\\FRIZQT__.TTF"
function FO.Ink(fs, kind, size, color, text)
    if ST.FloorUnits then size = ST.FloorUnits(size, FO.frame) end
    UI.BookFont(fs, kind, size)
    if ST.floored then ST.floored[fs] = size fs.floorUnits, fs.floorSize = size, size end
    local why
    local okF, file = pcall(fs.GetFont, fs)
    if not (okF and type(file) == "string" and file ~= "") then
        why = "no font"
        pcall(fs.SetFont, fs, FO.FALLBACK, size, "")
    end
    fs:SetTextColor(color[1], color[2], color[3], 1)
    if fs.SetAlpha then fs:SetAlpha(1) end
    fs:SetText(text or "")
    if (text or "") ~= "" then
        local okW, sw = pcall(fs.GetStringWidth, fs)
        if not (okW and tonumber(sw) and sw > 0) then
            why = why or "no width"
            pcall(fs.SetFont, fs, FO.FALLBACK, size, "")
            fs:SetText(text)
        end
    end
    fs.fell, fs.face, fs.units, fs.color = why, kind, size, color
    if why then FO.fellBack = true end
    return why
end

-- THE one way a journal text is set (Pass 1e): face, size, colour, words,
-- width, then its height as the game measures it. Returns the lines it
-- takes and its height, or nil and the lines when it needs more than
-- `most` (the caller decides; nothing is clamped, so nothing gets dots).
-- The text is shown; the caller anchors it.
function FO.Set(fs, kind, size, color, text, w, most)
    fs:SetWidth(math.max(10, w))
    if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, 0) end
    if fs.SetHeight then fs:SetHeight(0) end
    FO.Ink(fs, kind, size, color, text)
    local h = FO.Height(fs, fs.units or size)
    local n = FO.LinesOf(h, fs.units or size)
    fs.linesUsed, fs.linesAllowed, fs.setW = n, most, math.max(10, w)
    if most and n > most then return nil, n end
    h = math.max(h, n * (fs.units or size) * 1.2 * 0.85)
    fs:SetHeight(math.ceil(h) + 1)
    fs.setH = math.ceil(h) + 1
    fs:Show()
    return n, fs.setH
end

-- a box the layout put on a page (for the proof's overlap check)
local function Box(side, name, x, y, w, h)
    local list = FO.boxes[side]
    list[#list + 1] = { name = name, x = x, y = y, w = w, h = h }
end
FO.Box = Box

-- ---------------------------------------------------------
-- A slip
-- ---------------------------------------------------------
local function Slip(side, i)
    local list = FO.lines[side]
    local b = list[i]
    if b then return b end
    b = CreateFrame("Button", nil, FO[side])
    b:SetFrameLevel(D.OVER + 1)
    b:RegisterForClicks("LeftButtonUp")
    FO.Dress(b, side)
    FO.Tone(b, false)
    if side == "left" then
        b.new = Text(b, "new")
        b.new:SetJustifyH("CENTER")
        b.new:Hide()
        b.name = Text(b, "name")
        b.name:Hide()
    else
        b.from = Text(b, "from")
        b.from:Hide()
    end
    b.lead = Text(b, "lead")
    b.text = Text(b, "text")
    b:SetScript("OnEnter", function(self)
        if not self.open then return end
        FO.Tone(self, true)
        if self.side == "right" and self.lead:IsShown() then self.lead:SetTextColor(FO.INK_HEAD_LIT[1], FO.INK_HEAD_LIT[2], FO.INK_HEAD_LIT[3], 1) end
    end)
    b:SetScript("OnLeave", function(self)
        FO.Tone(self, false)
        if self.side == "right" then self.lead:SetTextColor(FO.INK_HEAD[1], FO.INK_HEAD[2], FO.INK_HEAD[3], 1) end
    end)
    b:SetScript("OnClick", function(self)
        if self.open then
            FO.clicked = self.open
            D.Open(self.open)
        end
    end)
    b.side = side
    b:Hide()
    ns.WatchFrame(b, "desk folio " .. side .. " line " .. i)
    if UI.WatchClick then UI.WatchClick(b, "desk folio " .. side .. " line " .. i) end
    list[i] = b
    return b
end
FO.Slip = Slip

-- ---------------------------------------------------------
-- Laying a slip of the left page
-- ---------------------------------------------------------
-- The wording a left slip takes at width `w`: the long one, the short one,
-- then the tightest, each with its lead on `leadMost` lines and its second line on one;
-- a second line that fits in neither wording is left off. Returns
-- { lead, sub, form, leadLines } or nil and why.
function FO.Choose(b, s, w, leadMost)
    local body, second = FO.Sizes()
    local inner = math.max(10, w - FO.PADX * 2)
    local indent = FO.LeadIndent(b, s)
    local cands = {}
    if s.leadLong then cands[#cands + 1] = { lead = s.leadLong, sub = s.subLong, form = "long" } end
    cands[#cands + 1] = { lead = s.lead, sub = s.sub, form = "short" }
    if s.leadTight then cands[#cands + 1] = { lead = s.leadTight, sub = s.subTight, form = "tight" } end
    -- (Build 2) a label and its name ("Open Grudge:" bold, the foe regular):
    -- the name beside the label on one line, else whole on the next line;
    -- a name that fits neither way drops the slip. The name is never the
    -- first thing left off: the second line goes first.
    local mode, leadLines
    if s.label and s.name and s.name ~= "" then
        if not FO.Set(b.lead, FO.FACE.lead, body, FO.INK, s.label .. ":", inner - indent, 1) then
            return nil, "label over 1 line"
        end
        local lw = math.ceil(FO.OneLineWidth(b.lead)) + 1
        local besideW = inner - indent - lw - 4
        if besideW > 20 and FO.Set(b.name, FO.FACE.slipName, body, FO.INK, s.name, besideW, 1) then
            mode, leadLines = "beside", 1
        elseif leadMost >= 2 and FO.Set(b.name, FO.FACE.slipName, body, FO.INK, s.name, inner, 1) then
            mode, leadLines = "under", 2
        else
            return nil, leadMost >= 2 and "name fits neither beside its label nor on the next line" or "name not beside its label"
        end
        cands = {}
        if s.leadLong then cands[#cands + 1] = { sub = s.subLong, form = "long" } end
        cands[#cands + 1] = { sub = s.sub, form = "short" }
        if s.leadTight then cands[#cands + 1] = { sub = s.subTight, form = "tight" } end
        for _, c in ipairs(cands) do
            if c.sub and c.sub ~= "" and FO.Set(b.text, FO.FACE.second, second, FO.SECOND, c.sub, inner, FO.LINES.sub) then
                return { lead = s.lead, sub = c.sub, form = c.form, leadLines = leadLines, mode = mode }
            end
        end
        return { lead = s.lead, sub = nil, form = cands[1].form, leadLines = leadLines, mode = mode,
            subLeftOff = (s.sub and s.sub ~= "") and true or nil }
    end
    local leadOnly
    for _, c in ipairs(cands) do
        local n = c.lead and FO.Set(b.lead, FO.FACE.lead, body, FO.INK, c.lead, inner - indent, leadMost)
        if n then
            if c.sub and c.sub ~= "" and FO.Set(b.text, FO.FACE.second, second, FO.SECOND, c.sub, inner, FO.LINES.sub) then
                return { lead = c.lead, sub = c.sub, form = c.form, leadLines = n }
            end
            leadOnly = leadOnly or { lead = c.lead, sub = nil, form = c.form, leadLines = n,
                subLeftOff = (c.sub and c.sub ~= "") and true or nil }
        end
    end
    if leadOnly then return leadOnly end
    return nil, "lead over " .. leadMost .. " line" .. (leadMost > 1 and "s" or "")
end

-- Lays a left slip with its chosen wording; returns its height
function FO.LayLeft(b, s, c, w)
    local body, second = FO.Sizes()
    local inner = math.max(10, w - FO.PADX * 2)
    local indent = FO.LeadIndent(b, s)
    local y = FO.padY
    b.lead:ClearAllPoints()
    b.name:ClearAllPoints()
    if c.mode then
        -- the bold label, then its name beside it or under it
        local _, lh = FO.Set(b.lead, FO.FACE.lead, body, FO.INK, s.label .. ":", inner - indent, 1)
        local lw = math.ceil(FO.OneLineWidth(b.lead)) + 1
        b.lead:SetWidth(lw)
        b.lead:SetPoint("TOPLEFT", b, "TOPLEFT", FO.PADX + indent, -y)
        if c.mode == "beside" then
            local _, nh = FO.Set(b.name, FO.FACE.slipName, body, FO.INK, s.name, inner - indent - lw - 4, 1)
            b.name:SetPoint("TOPLEFT", b.lead, "TOPRIGHT", 4, 0)
            y = y + math.max(lh or body * 1.2, nh or body * 1.2)
        else
            y = y + (lh or body * 1.2)
            local _, nh = FO.Set(b.name, FO.FACE.slipName, body, FO.INK, s.name, inner, 1)
            b.name:SetPoint("TOPLEFT", b, "TOPLEFT", FO.PADX, -y)
            y = y + (nh or body * 1.2)
        end
    else
        b.name:SetText("") b.name:Hide()
        local _, lh = FO.Set(b.lead, FO.FACE.lead, body, FO.INK, c.lead, inner - indent, c.leadLines)
        b.lead:SetPoint("TOPLEFT", b, "TOPLEFT", FO.PADX + indent, -y)
        y = y + (lh or body * 1.2)
    end
    b.text:ClearAllPoints()
    if c.sub then
        local _, sh = FO.Set(b.text, FO.FACE.second, second, FO.SECOND, c.sub, inner, FO.LINES.sub)
        y = y + 1
        b.text:SetPoint("TOPLEFT", b, "TOPLEFT", FO.PADX, -y)
        y = y + (sh or second * 1.2)
    else
        b.text:SetText("") b.text:Hide()
    end
    return y + FO.padY
end

-- ---------------------------------------------------------
-- Laying a memory slip of the right page
-- ---------------------------------------------------------
-- returns its height, or nil and why. opts.short: the memory's short form where it has one
function FO.LayRight(b, s, w, opts)
    local body = FO.Sizes()
    -- (Build 2b) the quote a step under the body, the head one over it (the
    -- floor wins: the head goes up, the quote never under FO.MIN)
    local qs = FloorPx(math.max(FO.MIN, body - 1))
    local hs = qs + 1
    -- (Build 2) the bronze bar inside the left border; the words start after it
    local bar = FO.Bar and FO.Bar(b) or 0
    local x0 = FO.BAR_PAD + bar
    local inner = math.max(10, w - FO.PADX - FO.BAR_PAD - bar)
    local y = FO.padY
    b.lead:ClearAllPoints()
    b.text:ClearAllPoints()
    b.from:SetText("") b.from:Hide()   -- (polish) no "from" line; the text stays for the lists
    -- the head row: the round kind badge, then the crimson head (the
    -- trigger and its age) beside it
    local bw = FO.Badge and FO.Badge(b, s.badge, x0, y) or 0
    local n, hh = FO.Set(b.lead, FO.FACE.lead, hs, FO.INK_HEAD, s.head, inner - bw, FO.LINES.head)
    if not n then return nil, "head over 1 line" end
    local rowH = math.max(hh, bw > 0 and FO.BADGE or 0)
    b.lead:SetPoint("TOPLEFT", b, "TOPLEFT", x0 + bw, -(y + math.floor((rowH - hh) / 2)))
    y = y + rowH + (FO.headGap or FO.HEAD_GAP)
    -- the memory, upright, whole, at the slip's full inner width (under the
    -- badge), in straight quote marks unless it holds one already
    local quote = (opts.short and s.quoteShort) or s.quote
    if not quote:find('"', 1, true) then quote = '"' .. quote .. '"' end
    local m, qh = FO.Set(b.text, FO.FACE.body, qs, FO.INK, quote, inner, FO.LINES.quote)
    if not m then return nil, "quote over " .. FO.LINES.quote .. " lines" end
    b.text:SetPoint("TOPLEFT", b, "TOPLEFT", x0, -y)
    y = y + qh
    b.form = (opts.short and s.quoteShort) and "short" or "long"
    return y + FO.padY
end

-- ---------------------------------------------------------
-- Writing a page's slips
-- ---------------------------------------------------------
local function Hide(side)
    for _, b in ipairs(FO.lines[side]) do b:Hide() b.open = nil b.slip = nil end
end

-- puts a laid slip on its page at `y`
local function Put(side, i, b, s, x, y, w, h)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", FO[side], "TOPLEFT", x, -y)
    b:SetSize(w, h)
    FO.Edges(b)
    FO.Tone(b, false)
    b.open = s.open
    b.slip = s
    b.entry = s.entry or s
    b.mouseOn = s.open ~= nil
    if b.EnableMouse then b:EnableMouse(b.mouseOn) end
    b:Show()
    FO.heights[side][i] = h
    Box(side, side .. " slip " .. i, x, y, w, h)
end

-- The left page's slips from `top` (directly under the name line) down to
-- the page's foot `foot`, with the link's row of `linkH` under them.
-- (Build 2) The gaps head-to-slip, slip-to-slip and slip-to-link are equal,
-- FO.GAP_MIN to FO.GAP_MAX units; the link follows the last slip up.
-- Returns how many stand and the y the link's row starts at.
function FO.WriteLeft(slips, top, foot, linkH)
    Hide("left")
    FO.heights.left = {}
    local _, _, w = FO.PageBox("left")
    local margin = FO.Margin(w)
    local cw = math.max(20, w - margin * 2)
    local room = foot - top - (linkH or 0)
    -- each slip's wording: one-line lead first, two lines only as a fallback
    local plan = {}
    for _, s in ipairs(slips or {}) do
        if #plan >= FO.SLIPS then break end
        local b = Slip("left", #plan + 1)
        local c, why = FO.Choose(b, s, cw, FO.LINES.lead)
        if not c then c, why = FO.Choose(b, s, cw, FO.LINES.leadTall) end
        if c then
            plan[#plan + 1] = { s = s, c = c, h = FO.LayLeft(b, s, c, cw) }
        else
            FO.dropped[#FO.dropped + 1] = "left " .. tostring(s.kind or "?") .. ": " .. tostring(why)
        end
    end
    local function Sum()
        local t = 0
        for _, p in ipairs(plan) do t = t + p.h end
        return t
    end
    local function Total() return Sum() + (#plan + 1) * FO.GAP_MIN end
    -- the air gives way (6, 5, 4) before any slip is dropped
    for _, pad in ipairs(FO.PAD_STEPS) do
        FO.padY = pad
        for i, p in ipairs(plan) do p.h = FO.LayLeft(Slip("left", i), p.s, p.c, cw) end
        if Total() <= room then break end
    end
    -- over the room: a two-line lead goes first (it may only stand when all
    -- fit), then the last slip; each dropped whole, with its numbers
    while #plan > 0 and Total() > room do
        local at = #plan
        for i = #plan, 1, -1 do if plan[i].c.leadLines > 1 then at = i break end end
        local p = table.remove(plan, at)
        FO.dropped[#FO.dropped + 1] = string.format("left %s: no room (%d of %d)", tostring(p.s.kind or "?"),
            math.floor(Total() + p.h + FO.GAP_MIN), math.floor(math.max(0, room)))
    end
    local gap = FO.GAP_MAX
    if #plan > 0 then gap = math.max(FO.GAP_MIN, math.min(FO.GAP_MAX, math.floor((room - Sum()) / (#plan + 1)))) end
    FO.gap = gap
    local y = top + gap
    for i, p in ipairs(plan) do
        local b = Slip("left", i)
        local h = FO.LayLeft(b, p.s, p.c, cw)
        b.choice = p.c
        Put("left", i, b, p.s, margin, y, cw, h)
        if p.c.subLeftOff then FO.dropped[#FO.dropped + 1] = "left " .. tostring(p.s.kind or "?") .. ": second line left off (no wording fits one line)" end
        y = y + h + gap
    end
    return #plan, (#plan > 0) and y or nil
end

-- the right page's memories from `top`; returns how many stand. Each step
-- is tried with the air of FO.PAD_STEPS before the next one.
FO.FIT_STEPS = {
    { n = 3 }, { n = 3, short = true },
    { n = 2 }, { n = 2, short = true },
    { n = 1 }, { n = 1, short = true },
}
function FO.WriteRight(slips, top, bottom)
    Hide("right")
    FO.heights.right = {}
    local _, _, w = FO.PageBox("right")
    local margin = FO.Margin(w)
    local cw = math.max(20, w - margin * 2)
    local room = bottom - top
    local chosen, step, padY
    local tooLong = {}
    for k, opts in ipairs(FO.FIT_STEPS) do
        for _, air in ipairs(FO.AIR_STEPS) do
            FO.padY, FO.headGap = air[1], air[2]
            local list, total = {}, 0
            for _, s in ipairs(slips or {}) do
                if #list >= opts.n then break end
                local b = Slip("right", #list + 1)
                local h, why = FO.LayRight(b, s, cw, opts)
                if h then
                    total = total + h + (#list > 0 and FO.GAP or 0)
                    list[#list + 1] = { s = s, h = h }
                elseif not opts.short or not s.quoteShort then
                    tooLong[s] = why
                end
            end
            if #list > 0 and total <= room then chosen, step, padY = list, k, air break end
        end
        if chosen then break end
    end
    chosen = chosen or {}
    FO.padY, FO.headGap = padY and padY[1] or FO.PADY, padY and padY[2] or FO.HEAD_GAP
    FO.rightStep = step and FO.FIT_STEPS[step] or nil
    local opts = FO.rightStep or {}
    local y = top
    local stood = {}
    for i, p in ipairs(chosen) do
        local b = Slip("right", i)
        local h = FO.LayRight(b, p.s, cw, opts)
        Put("right", i, b, p.s, margin, y, cw, h)
        stood[p.s] = true
        y = y + h + FO.GAP
    end
    FO.rightBottom = y
    for _, s in ipairs(slips or {}) do
        if not stood[s] then
            FO.dropped[#FO.dropped + 1] = "right " .. tostring(s.kind or "thought") .. ": "
                .. (tooLong[s] and tostring(tooLong[s]) or string.format("no room (%d left)", math.floor(math.max(0, bottom - y))))
        end
    end
    return #chosen
end

-- one quiet line on a page from `top` (no slip)
function FO.Quiet(side, text, top, center)
    local page = FO[side]
    if not page then return 0 end
    Hide(side)
    FO.heights[side] = {}
    local _, _, w = FO.PageBox(side)
    local margin = FO.Margin(w)
    local q = page.quiet
    if not q then
        q = Text(page, "quiet")
        page.quiet = q
    end
    if not text or text == "" then q:Hide() return 0 end
    local body = FO.Sizes()
    local n, h = FO.Set(q, FO.FACE.body, body, FO.LIGHT, text, w - margin * 2, FO.LINES.quiet)
    if not n then
        FO.dropped[#FO.dropped + 1] = side .. " quiet line: over " .. FO.LINES.quiet .. " lines"
        q:Hide()
        return 0
    end
    if q.SetJustifyH then q:SetJustifyH(center and "CENTER" or "LEFT") end
    q:ClearAllPoints()
    q:SetPoint("TOPLEFT", page, "TOPLEFT", margin, -top)
    Box(side, side .. " quiet", margin, top, w - margin * 2, h)
    return 1
end

-- the line of an empty Latest Thoughts (memories off or none yet)
function FO.QuietThought()
    local seed = "thoughts:" .. tostring(ns.DayStart and ns.DayStart() or 0)
    return ns.BankSay and ns.BankSay("thoughts", "quiet", { quiet = true }, {}, seed)
end

-- ---------------------------------------------------------
-- The heads
-- ---------------------------------------------------------
-- the heads' size: the first of FO.HEAD_SIZES at which the left head fits
-- one line of the column, else the first, on two stacked lines
function FO.HeadFit(cw)
    local page = FO.left
    for _, size in ipairs(FO.HEAD_SIZES) do
        local units = FloorPx(size)
        if FO.Set(page.head, FO.FACE.head, units, FO.INK_HEAD, FO.WORDS.left, cw, 1) then return units, 1 end
    end
    return FloorPx(FO.HEAD_SIZES[1]), 2
end

-- places a page on the folio and sets its head; returns the y under it,
-- the margin and the column's width
local function Head(side, units, lines)
    local page = FO[side]
    local x, y, w, h = FO.PageBox(side)
    page:ClearAllPoints()
    page:SetPoint("TOPLEFT", FO.frame, "TOPLEFT", x, -y)
    page:SetSize(math.max(1, w), math.max(1, h))
    local margin = FO.Margin(w)
    local cw = w - margin * 2
    local one = side == "left" and FO.WORDS.left or FO.WORDS.right
    local two = side == "left" and FO.WORDS.leftTwo or FO.WORDS.rightTwo
    local n, hh = FO.Set(page.head, FO.FACE.head, units, FO.INK_HEAD, lines == 1 and one or two, cw, lines)
    if not n then n, hh = FO.Set(page.head, FO.FACE.head, units, FO.INK_HEAD, two, cw, 2) end
    if not n then
        -- (a column too narrow even for one word a line: the head wraps as
        -- the game wraps it, never cut; the proof names it)
        n, hh = FO.Set(page.head, FO.FACE.head, units, FO.INK_HEAD, two, cw, nil)
    end
    page.headLines = n
    page.head:ClearAllPoints()
    page.head:SetPoint("TOPLEFT", page, "TOPLEFT", margin, 0)
    Box(side, side .. " head", margin, 0, cw, hh or units * 1.2)
    return (hh or units * 1.2) + 4, margin, cw, h
end

-- the name line under the left head; returns the y under it
function FO.Who(who, top, margin, cw)
    local L = FO.left
    local body, second = FO.Sizes()
    who = type(who) == "table" and who or {}
    local name = who.name and tostring(who.name):upper() or nil
    L.name:ClearAllPoints()
    L.info:ClearAllPoints()
    L.name:Hide() L.info:Hide()
    if not name and not who.line then return top end
    local y = top
    local nh = 0
    if name then
        local n, h = FO.Set(L.name, FO.FACE.name, body, FO.INK, name, cw, 1)
        if not n then n, h = FO.Set(L.name, FO.FACE.name, body, FO.INK, name, cw, 2) end
        if n then
            -- (one line: as wide as its words, so the info can stand beside it)
            if n == 1 then L.name:SetWidth(math.min(cw, math.ceil(FO.OneLineWidth(L.name)) + 2)) end
            L.name:SetPoint("TOPLEFT", L, "TOPLEFT", margin, -y)
            nh = h
        else
            L.name:Hide()
            FO.dropped[#FO.dropped + 1] = "left name: over 2 lines"
            name = nil
        end
    end
    if who.line then
        local nw = (name and L.name:IsShown() and (L.name.linesUsed or 1) == 1) and FO.OneLineWidth(L.name) or nil
        local beside = nw and (cw - nw - 8) or 0
        if nw and beside > 20 and FO.Set(L.info, FO.FACE.second, second, FO.MUTED, who.line, beside, 1) then
            L.info:SetPoint("BOTTOMLEFT", L.name, "BOTTOMRIGHT", 6, 0)
            Box("left", "left name", margin, y, nw, nh)
            Box("left", "left info", margin + nw + 8, y + nh - L.info.setH, beside, L.info.setH)
            y = y + math.max(nh, L.info.setH)
            L.infoBeside = true
        else
            if nh > 0 then Box("left", "left name", margin, y, cw, nh) end
            y = y + nh
            local n, h = FO.Set(L.info, FO.FACE.second, second, FO.MUTED, who.line, cw, FO.LINES.info)
            if n then
                L.info:SetPoint("TOPLEFT", L, "TOPLEFT", margin, -y)
                Box("left", "left info", margin, y, cw, h)
                y = y + h
            else
                L.info:Hide()
                FO.dropped[#FO.dropped + 1] = "left info: over " .. FO.LINES.info .. " lines"
            end
            L.infoBeside = false
        end
    else
        if nh > 0 then Box("left", "left name", margin, y, cw, nh) end
        y = y + nh
    end
    return y + 4
end

-- (Build 2) the link "Open My Journey ->": its words set, returning its
-- row's width and height; FO.LinkPut lays it at `y` (one even gap under the
-- last slip, bottom-left of the slips)
function FO.LinkSize(cw)
    local b = FO.link
    if not b then return 0, 0 end
    local body = FO.Sizes()
    local n, h = FO.Set(b.word, FO.FACE.link, body, FO.INK_HEAD, FO.WORDS.link, cw, 1)
    if not n then n, h = FO.Set(b.word, FO.FACE.link, body, FO.INK_HEAD, FO.WORDS.link, cw, 2) end
    if not n then n, h = FO.Set(b.word, FO.FACE.link, body, FO.INK_HEAD, FO.WORDS.link, cw, nil) end
    local tw = math.min(cw, math.ceil(FO.OneLineWidth(b.word)) + 2)
    local px = FO.OnePx(b)
    return tw, (h or body * 1.2) + px + 2
end
function FO.LinkPut(margin, y, tw, rowH)
    local b = FO.link
    if not b then return end
    b.word:SetWidth(tw)
    b.word:ClearAllPoints()
    b.word:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    local px = FO.OnePx(b)
    b.line:ClearAllPoints()
    b.line:SetPoint("TOPLEFT", b.word, "BOTTOMLEFT", 0, 0)
    b.line:SetPoint("TOPRIGHT", b.word, "BOTTOMRIGHT", 0, 0)
    b.line:SetHeight(px)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", FO.left, "TOPLEFT", margin, -y)
    b:SetSize(tw, rowH)
    b.Lit(false)
    b:Show()
    FO.linkY = y
    Box("left", "left link", margin, y, tw, rowH)
end

-- ---------------------------------------------------------
-- The sync
-- ---------------------------------------------------------
function FO.Sync()
    if not FO.frame then return end
    FO.fellBack = false
    FO.dropped = {}
    FO.heights = { left = {}, right = {} }
    FO.boxes = { left = {}, right = {} }
    if FO.art and FO.art.SetVertexColor then FO.art:SetVertexColor(FO.PAPER[1], FO.PAPER[2], FO.PAPER[3], 1) end
    local units, lines = 14, 1
    -- the left page
    local L = FO.left
    if L then
        local _, _, w = FO.PageBox("left")
        units, lines = FO.HeadFit(w - FO.Margin(w) * 2)
        FO.headUnits, FO.headLines = units, lines
        local top, margin, cw, pageH = Head("left", units, lines)
        local ok, tp = pcall(ns.TonightPage, FO.SLIPS)
        if not ok or type(tp) ~= "table" then
            if not ok then ns.Debug("error", "desk folio, tonight: " .. tostring(tp)) end
            tp = { head = "quiet", lines = {}, slips = {} }
        end
        FO.head = tp.head
        -- (Who leaves 4 units of air under it; the even gap below replaces it)
        top = FO.Who(tp.who, top, margin, cw) - 4
        -- (Build 2b) the hairline under the head block (name and level line)
        top = FO.Rule(L, margin, top + 3, cw)
        for _, why in ipairs(tp.dropped or {}) do FO.dropped[#FO.dropped + 1] = "left " .. why end
        if L.quiet then L.quiet:Hide() end
        local tw, rowH = FO.LinkSize(cw)
        local foot = pageH - 2
        local slips = type(tp.slips) == "table" and tp.slips or {}
        FO.leftTop, FO.leftBottom = top, foot - rowH
        FO.gap = nil
        local linkY
        if tp.head == "quiet" or #slips == 0 then
            local e = tp.lines and tp.lines[1]
            local quiet = (tp.head == "quiet" and e and e.text) or nil
            if not quiet then
                quiet = ns.BankSay and ns.BankSay("tonight", "quiet", { quiet = true }, {}, "quiet:" .. tostring(ns.DayStart and ns.DayStart() or 0))
                quiet = quiet and (quiet:gsub("^%l", string.upper)) or nil
            end
            FO.tonight = FO.Quiet("left", quiet, top + FO.GAP_MAX)
            FO.leftQuiet = true
        else
            FO.tonight, linkY = FO.WriteLeft(slips, top, foot, rowH)
            FO.leftQuiet = false
            if FO.tonight == 0 then FO.tonight = FO.Quiet("left", nil, top) end
        end
        if not linkY then
            -- (a quiet page: the link one gap under its line, or under the name)
            local q = L.quiet
            local qy = (q and q:IsShown() and (top + FO.GAP_MAX + (q.setH or 0))) or top
            linkY = qy + FO.GAP_MAX
        end
        FO.LinkPut(margin, math.min(linkY, foot - rowH), tw, rowH)
    end
    -- the right page
    local R = FO.right
    if R then
        local top, margin, cw, pageH = Head("right", units, lines)
        local _, second = FO.Sizes()
        -- (polish) one line, stepping down by half units to the floor; only
        -- then a fixed break in two (never the game's own wrap)
        local n, sh
        local low = FO.FloorPx(FO.MIN)
        local size = second
        while size >= low do
            n, sh = FO.Set(R.sub, FO.FACE.second, size, FO.MUTED, FO.WORDS.rightSub, cw, 1)
            if n then break end
            size = size - 0.5
        end
        if not n then n, sh = FO.Set(R.sub, FO.FACE.second, low, FO.MUTED, FO.WORDS.rightSubTwo, cw, FO.LINES.sub2) end
        if n then
            R.sub:ClearAllPoints()
            R.sub:SetPoint("TOPLEFT", R, "TOPLEFT", margin, -top)
            Box("right", "right sub", margin, top, cw, sh)
            top = FO.Rule(R, margin, top + sh + 3, cw) + 4
        else
            top = FO.Rule(R, margin, top, cw) + 4
            R.sub:Hide()
            FO.dropped[#FO.dropped + 1] = "right sub: over 2 lines"
        end
        R.subLines = n
        FO.rightTop = top
        local okR, th = pcall(ns.RecentThoughts, FO.SLIPS + 2)
        if not okR then ns.Debug("error", "desk folio, thoughts: " .. tostring(th)) th = {} end
        th = type(th) == "table" and th or {}
        local slips = {}
        for _, e in ipairs(th) do
            if type(e) == "table" then
                local quote = e.quote
                if quote == nil and e.form == nil then quote = e.text end   -- (an older shape: the whole text)
                if type(quote) == "string" and quote ~= "" and e.head then
                    slips[#slips + 1] = { kind = tostring(e.trigger or e.where or "thought"), head = e.head, quote = quote,
                        quoteShort = e.quoteShort, open = e.open, entry = e, badge = e.badge }
                else
                    FO.dropped[#FO.dropped + 1] = "right " .. tostring(e.trigger or "thought") .. ": " .. (e.head and "too long" or "no head")
                end
            end
        end
        if R.quiet then R.quiet:Hide() end
        if R.flourish then R.flourish:Hide() end
        FO.thoughts = #slips > 0 and FO.WriteRight(slips, top, pageH - 2) or 0
        FO.rightQuiet = FO.thoughts == 0
        -- (Build 2b) a quiet page ends on the flourish: none, then the bank's
        -- line under it; one, the flourish alone (the line would be false)
        local fy, why = nil, "two or more memories"
        if FO.thoughts == 0 then
            fy, why = FO.Flourish(R, margin, top + FO.GAP_MAX, cw, pageH - 2)
            FO.Quiet("right", FO.QuietThought(), (fy or top) + (fy and FO.GAP_MAX or 0), fy ~= nil)
        elseif FO.thoughts == 1 then
            fy, why = FO.Flourish(R, margin, (FO.rightBottom or top) + FO.GAP_MAX, cw, pageH - 2)
        end
        FO.flourishShown, FO.flourishWhy = fy ~= nil, fy and (FO.thoughts == 0 and "no memory" or "one memory") or why
    end
    FO.synced = (FO.synced or 0) + 1
end

-- Laid again: on the next frame, and once more a second later, while the
-- journal shows (heights measured before the face arrived are wrong); a
-- text that fell back to the game's font is tried again too, three times
-- per open at most
FO.retries = 0
local function Visible()
    local ok, vis = pcall(FO.frame.IsVisible, FO.frame)
    return ok and vis
end
function FO.Again()
    if not (C_Timer and C_Timer.After and FO.frame) then return end
    FO.again = (FO.again or 0) + 1
    local ticket = FO.again
    C_Timer.After(0, function()
        if ticket == FO.again and Visible() then FO.Sync() FO.laidAgain = (FO.laidAgain or 0) + 1 end
    end)
    C_Timer.After(1, function()
        if ticket == FO.again and Visible() then
            FO.Sync()
            FO.laidAgain = (FO.laidAgain or 0) + 1
            if FO.fellBack and FO.retries < 3 then FO.retries = FO.retries + 1 FO.Again() end
        end
    end)
end
D.OnSync(function()
    FO.retries = 0
    FO.Sync()
    FO.Again()
end)

-- (the setup's last line: a file stopped half-way never says this; the
-- proof, UI_StudyFolioProof.lua, says D.Built("folio") once it is set up)
FO.built = true
