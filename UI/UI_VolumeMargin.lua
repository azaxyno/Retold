local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The solo book's right page (1.4, milestone 4, package P): the margin
-- beside the moment cards, in two modes.
--   Overview (no card chosen): where it happened (the zone map, a pin a
--   moment), the scores to settle, the road and its company, the tales told
--   in their own books.
--   Moment (a card chosen): the way back, the title, where and when, the
--   picture (UI_VolumePicture.lua's ladder), what was said, the fact rows
--   in one clean column (package 2E took the small map beside them away).
-- (package 2F) The overview opens on one quiet sentence about the journey;
-- the zone map is the page's other view (UI_JourneyMap.lua).
-- Each block is laid from a running top, so a block with nothing to show
-- leaves no gap; a change of mode fades the blocks in one after another
-- (ns.FX.InkReveal). The pieces are kept in pools and laid again.
-- The moment's page is UI_VolumeMoment.lua (package P2 split it off).
-- 1.4 rulings (package P2): a month's map is headed "Most moments in
-- <zone>" with the other places beneath (Q5); a score's mark in the list is
-- an ink stamp, "settled" or "unfinished" (Q6: wax stays for the bound
-- book and the revenge's picture); "You, then and now": the first and the
-- newest look the volume holds, as small figures under the company.
-- =========================================================
local VD, VP = UI.volume, UI.volumePicture
local N, Text, Tex = TL.N, TL.Text, TL.Tex
local f = TL.frame
local Cap = VD.Cap

-- (1.4, wave 2, package 2E) The right page is the book's own right page
-- body (TL.pageR, UI_TaleDesk.lua: 512 wide, from y 86); every place is
-- measured from it. The overview's zone map keeps the drawings' own shape
-- (the atlas's zone size, 3 to 2) at the page's width; package 2F makes it
-- large and unfaded.
local R = TL.pageR.rect
VD.RIGHT = R
do
    local Z = ns.wayAtlas and ns.wayAtlas.ZONE_SIZE or { 3, 2 }
    VD.MAP = { w = R.w, h = math.floor(R.w * Z[2] / Z[1] + 0.5), pin = 24 }
end
VD.ROW_H = 42
VD.STAGGER = 0.06
local MUTED = { 0.42, 0.32, 0.21 }
local W = R.w

local rp = TL.Part("volume", CreateFrame("Frame", nil, TL.pageR))
rp:SetPoint("TOPLEFT", TL.pageR, "TOPLEFT", 0, 0)
rp:SetSize(R.w, R.h)
rp:Hide()
VD.rightPage = rp
ns.WatchFrame(rp, "volume right page")
local scroll = CreateFrame("ScrollFrame", nil, rp)
scroll:SetAllPoints(rp)
local body = CreateFrame("Frame", nil, scroll)
body:SetSize(W, 10)
scroll:SetScrollChild(body)
VD.rScroll, VD.rBody = scroll, body
local function RRange() return math.max(0, N(body:GetHeight()) - N(scroll:GetHeight())) end
scroll:EnableMouseWheel(true)
-- (a 3D figure is not cut by the scroll: it shows only when wholly in view)
VD.figHolders = {}
function VD.FiguresInView()
    local shown = 0
    for _, h in ipairs(VD.figHolders) do
        if h:IsShown() and VP.InView(h, scroll) then shown = shown + 1 end
    end
    local hero = VD.hero
    if hero and hero:IsShown() and hero.model and hero.model:IsShown() then VP.InView(hero, scroll, hero.model) end
    return shown
end
scroll:SetScript("OnMouseWheel", function(_, d)
    TL.LeavePerson()
    scroll:SetVerticalScroll(math.max(0, math.min(RRange(), N(scroll:GetVerticalScroll()) - d * 40)))
    VD.FiguresInView()
end)

-- ---------------------------------------------------------
-- Pools: a kind of piece is made once and laid again on every draw
-- ---------------------------------------------------------
local pools = {}
local function Get(kind, make)
    local p = pools[kind]
    if not p then p = { n = 0 } pools[kind] = p end
    p.n = p.n + 1
    local o = p[p.n]
    if not o then o = make() p[p.n] = o end
    o:ClearAllPoints()
    o:Show()
    return o
end
local function ReleaseAll()
    for _, p in pairs(pools) do
        for i = 1, #p do
            local o = p[i]
            o:Hide()
            if o.glow and o.glow.rpcEmber and ns.FX then ns.FX.Ember(o.glow, false) end
        end
        p.n = 0
    end
end

-- a block: one frame on the page, laid at y, `h` high
local blocks
local function Block(kind, make, y, h)
    local b = Get(kind, make)
    b:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
    if h then b:SetSize(W, h) end
    blocks[#blocks + 1] = b
    return b
end

local function MakeHeading()
    local b = CreateFrame("Frame", nil, body)
    b.text = Text(b, "title", 14, "CENTER")
    b.text:SetPoint("TOP", 0, -12)
    b.text:SetWidth(W)
    return b
end
local function Heading(y, words)
    local b = Block("heading", MakeHeading, y, 32)
    TL.Font(b.text, "title", 14)
    b.text:SetText("|cff" .. TL.RED .. "~ " .. words .. " ~|r")
    return y + 32
end

-- a line of words
local function MakeWords()
    local b = CreateFrame("Frame", nil, body)
    b.text = Text(b, "italic", 15, "CENTER")
    b.text:SetPoint("TOPLEFT", 0, 0)
    b.text:SetWidth(W)
    return b
end
local function Words(y, text, kind, size, justify, color, x, width)
    local b = Block("words", MakeWords, y)
    TL.Font(b.text, kind or "italic", size or 15)
    b.text:SetJustifyH(justify or "CENTER")
    b.text:ClearAllPoints()
    b.text:SetPoint("TOPLEFT", x or 0, 0)
    b.text:SetWidth(width or W)
    local c = color or MUTED
    b.text:SetTextColor(c[1], c[2], c[3])
    b.text:SetText(text)
    local h = math.ceil(N(b.text:GetStringHeight(), size or 15))
    b:SetSize(W, h)
    return y + h, b
end

-- a link in words, centred or at the left
local function MakeLinkBlock()
    local b = CreateFrame("Frame", nil, body)
    b.link = TL.WordLink(b, 300, 18, "", nil)
    return b
end
local function Link(y, label, onClick, left)
    local b = Block("link", MakeLinkBlock, y, 22)
    local l = b.link
    l.SetLabel(label)
    l:SetScript("OnClick", onClick)
    l.text:ClearAllPoints()
    l.text:SetPoint("LEFT", 2, 0)
    l.text:SetJustifyH("LEFT")
    local w = math.ceil(TL.Unbounded(l.text) + 8)
    l:SetWidth(w)
    l:ClearAllPoints()
    if left then l:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0) else l:SetPoint("TOP", b, "TOP", 0, 0) end
    return y + 22, b
end

-- ---------------------------------------------------------
-- (package 2F) The zone map is no block of the overview any more: it is the
-- right page's second view, "Zone map", drawn large by UI_JourneyMap.lua
-- with a numbered pin for each card shown on the left. These two helpers
-- stay here, where the overview and the moment read them too.
-- ---------------------------------------------------------
-- the card index of a beat
function VD.CardOfBeat(beatId)
    for i, c in ipairs(VD.cards or {}) do
        for _, b in ipairs(c.beatIds or {}) do if b == beatId then return i end end
    end
    return nil
end

-- The map a volume shows: a zone's own; a month's, the zone with the most
-- moments (the other places stay as names under it)
function VD.MapOf(ov)
    local h = ov.head
    if h.mode ~= "endgame" then return h.mapId, {} end
    local count, order = {}, {}
    for _, p in ipairs(ov.pins or {}) do
        local id = tonumber(p.mapId)
        if id and VP.Zone(id) then
            if not count[id] then order[#order + 1] = id end
            count[id] = (count[id] or 0) + 1
        end
    end
    table.sort(order, function(a, b) return count[a] > count[b] or (count[a] == count[b] and a < b) end)
    local others = {}
    for k = 2, #order do others[#others + 1] = VP.Zone(order[k]).name end
    return order[1], others
end

-- ---------------------------------------------------------
-- The scores to settle
-- ---------------------------------------------------------
local function MakeScore()
    local b = CreateFrame("Button", nil, body)
    b:SetSize(W, VD.ROW_H)
    b.wash = b:CreateTexture(nil, "BACKGROUND")
    b.wash:SetAllPoints(b)
    b.wash:SetTexture(UI.SOLID_TEX)
    b.wash:SetVertexColor(VD.HOVER[1], VD.HOVER[2], VD.HOVER[3], VD.HOVER[4])
    b.wash:Hide()
    b.mark = CreateFrame("Frame", nil, b)
    b.mark:SetSize(34, 34)
    b.mark:SetPoint("LEFT", b, "LEFT", 2, 0)
    b.glow = CreateFrame("Frame", nil, b)
    b.glow:SetSize(44, 44)
    b.glow:SetPoint("CENTER", b.mark, "CENTER")
    b.glow:SetFrameLevel(b:GetFrameLevel())
    b.mark:SetFrameLevel(b:GetFrameLevel() + 2)
    b.icon = b.mark:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b.mark)
    b.icon:SetTexture(TL.ART .. "ink-fight.png")
    b.foe = Text(b, "title", 15)
    b.foe:SetPoint("TOPLEFT", b, "TOPLEFT", 45, -5)
    b.foe:SetWidth(W - 45 - 70)
    b.foe:SetWordWrap(false)
    b.line = Text(b, "italic", 13)
    b.line:SetPoint("TOPLEFT", b.foe, "BOTTOMLEFT", 0, -1)
    b.line:SetWidth(W - 45 - 40)
    b.line:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    b.stamp = CreateFrame("Frame", nil, b)
    b.stamp:SetSize(30, 30)
    b.stamp:SetPoint("RIGHT", b, "RIGHT", -44, 0)
    b.stamp:SetFrameLevel(b:GetFrameLevel() + 3)
    -- (the built-in stamp is an empty rim: a small ink mark sits in it
    -- until the drawn stamps are shipped)
    b.stampInk = b.stamp:CreateTexture(nil, "OVERLAY", nil, 7)
    b.stampInk:SetSize(16, 16)
    b.stampInk:SetPoint("CENTER")
    b.stampInk:SetVertexColor(0.30, 0.20, 0.12, 0.8)
    b.tally = {}
    for k = 1, 5 do
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetTexture(UI.SOLID_TEX)
        t:SetVertexColor(TL.INK[1], TL.INK[2], TL.INK[3], 0.72)
        t:SetSize(3, k % 2 == 0 and 14 or 15)
        t:SetPoint("RIGHT", b, "RIGHT", -(4 + (5 - k) * 6), 0)
        b.tally[k] = t
    end
    b:SetScript("OnEnter", function(self) self.wash:Show() end)
    b:SetScript("OnLeave", function(self) self.wash:Hide() end)
    b:SetScript("OnClick", function(self) if self.cardIndex then VD.Choose(self.cardIndex) end end)
    return b
end

-- where a stamp's picture comes from: "stamp" (drawn) or "builtin" (the rim)
function VD.StampLevel(key)
    if not (ns.Art and ns.Art.Stamp) then return "builtin" end
    local ok, _, level = pcall(ns.Art.Stamp, key)
    return ok and level or "builtin"
end

local TIMES = { "once", "twice" }
local function Times(n) n = tonumber(n) or 0 return TIMES[n] or (VD.Num(n) .. " times") end
function VD.ScoreLine(g)
    if g.status == "settled" then
        local gap = tonumber(g.lvGap)
        local on = (gap and gap > 0) and (", " .. VD.Num(gap) .. (gap == 1 and " level on" or " levels on")) or ", at the same level"
        return "Settled" .. on .. ". Fell to it " .. Times(g.deaths) .. "."
    end
    local last = g.lastDeaths and g.lastDeaths[#g.lastDeaths]
    return tostring(g.kindLabel or "A foe") .. ". Fell to it " .. Times(g.deaths)
        .. ((last and last.place) and (", last at " .. last.place) or "") .. "."
end

-- the card of a score: a settled one's revenge, else the fall that opened
-- it. A card that carries its grudge's id is matched by it (package N2);
-- else by the foe's name.
local function CardOfScore(g)
    local want = g.status == "settled" and "settled" or "debt"
    local fallback
    for i, c in ipairs(VD.cards or {}) do
        if c.grudgeId ~= nil and g.id ~= nil and tostring(c.grudgeId) == tostring(g.id) then
            if c.arc == want then VD.scoreBy = "id" return i end
            fallback = fallback or i
        end
    end
    if fallback then VD.scoreBy = "id" return fallback end
    VD.scoreBy = "name"
    for i, c in ipairs(VD.cards or {}) do
        if c.arc == want or c.arc == "settled" or c.arc == "debt" then
            local m = VD.MomentOf(c)
            if m and m.foe and m.foe.name == g.foe then
                if c.arc == want then return i end
                fallback = fallback or i
            end
        end
    end
    return fallback
end

-- a card under the mouse lights its pin on the zone map (UI_JourneyMap.lua)
function VD.LightPin(i, on)
    local JM = UI.journeyMap
    if JM and JM.LightPin then JM.LightPin(i, on) end
end

local function DrawScores(y, ov)
    -- (D2) a score whose moments were all left out has no card to open:
    -- it leaves this list (the grudge itself stays remembered)
    local list = {}
    for _, g in ipairs(ov.grudges or {}) do
        if CardOfScore(g) then list[#list + 1] = g end
    end
    VD.scoreMarks = {}
    if #list == 0 then return y, 0 end
    y = Heading(y, "Scores to settle")
    local bound = ov.head.state == "bound"
    for _, g in ipairs(list) do
        local b = Block("score", MakeScore, y, VD.ROW_H)
        TL.Font(b.foe, "title", 15)
        b.foe:SetText(tostring(g.foe or ""))
        TL.Font(b.line, "italic", 13)
        b.line:SetText(VD.ScoreLine(g))
        b.cardIndex = CardOfScore(g)
        local settled = g.status == "settled"
        local FX = ns.FX
        -- (Q6) the left mark is the score's ink icon: ember while it is
        -- open, plain ink once settled; the ledger's mark at the right is an
        -- ink stamp: "settled", or "unfinished" for a score a bound book
        -- left open. No wax in the list.
        b.icon:Show()
        b.mark:Show()
        local iconPath, _, painted = VP.Icon({ arc = settled and "settled" or "debt", art = settled and "revenge" or "grudge" })
        VP.SetTex(b.icon, iconPath, "scores row")
        if b.mark.rpcFX and b.mark.rpcFX.seal then b.mark.rpcFX.seal.frame:Hide() end
        if settled then
            b.icon:SetVertexColor(1, 1, 1, 0.85)
            if FX then FX.Ember(b.glow, false) end
        else
            -- a painted picture keeps its own colours; only the plain ink stand-in takes the ember
            if painted then b.icon:SetVertexColor(1, 1, 1, 1)
            else b.icon:SetVertexColor(VP.EMBER[1], VP.EMBER[2], VP.EMBER[3], 1) end
            if FX then FX.Ember(b.glow, true) end
        end
        local stamp = settled and "settled" or (bound and "unfinished") or nil
        if stamp and FX and FX.InkStamp then
            b.stamp:Show()
            -- (straight-on, 19 Dec: the stamp lies level, never tilted)
            FX.InkStamp(b.stamp, stamp, { size = 30 })
            local level = VD.StampLevel(stamp)
            b.stampInk:SetTexture(TL.ART .. (settled and "ink-boss-comeback" or "ink-time") .. ".png")
            b.stampInk:SetShown(level ~= "stamp")
        else
            b.stamp:Hide()
        end
        VD.scoreMarks = VD.scoreMarks or {}
        VD.scoreMarks[#VD.scoreMarks + 1] = stamp or "ember"
        local n = tonumber(g.deaths) or 0
        for k = 1, 5 do b.tally[k]:SetShown(k > 5 - math.min(5, n)) end
        y = y + VD.ROW_H
    end
    return y + 2, #list
end

-- ---------------------------------------------------------
-- The road and its company, and the tales
-- ---------------------------------------------------------
local function MakePerson()
    local b = CreateFrame("Frame", nil, body)
    b.dot = VP.Disc(b, 9)
    b.dot:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -6)
    b.text = Text(b, "body", 15)
    b.text:SetPoint("TOPLEFT", b, "TOPLEFT", 18, 0)
    b.text:SetWidth(W - 20)
    return b
end
local function Person(y, class, words)
    local b = Block("person", MakePerson, y)
    local hex = VP.ClassInk(class)
    if hex then
        b.dot:SetVertexColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 1)
    else
        b.dot:SetVertexColor(MUTED[1], MUTED[2], MUTED[3], 0.45)
    end
    TL.Font(b.text, "body", 15)
    b.text:SetText(words)
    local h = math.ceil(N(b.text:GetStringHeight(), 18)) + 3
    b:SetSize(W, h)
    return y + h
end
local function Inked(name, class)
    local hex = VP.ClassInk(class)
    return hex and ("|cff" .. hex .. name .. "|r") or name
end
local function Muted(s) return "|cff" .. TL.MUTED .. s .. "|r" end

local function DrawCompany(y, ov)
    local co = ov.company or {}
    local people = 0
    y = Heading(y, "The road and its company")
    -- a stranger met more than one way is one row
    local rows, byName = {}, {}
    for _, s in ipairs(co.strangers or {}) do
        if s.how ~= "pug" then
            local key = s.name or ("~" .. tostring(s.beatId))
            local r = byName[key]
            if not r then
                r = { s = s, hows = {} }
                byName[key] = r
                rows[#rows + 1] = r
            end
            local how = VD.Low(s.howLabel or "")
            if s.how == "duel" and s.won ~= nil then how = how .. (s.won and ", you won" or ", they won") end
            r.hows[#r.hows + 1] = how
        end
    end
    for _, r in ipairs(rows) do
        local name = r.s.name and Inked(r.s.name, r.s.class) or Muted("A stranger,")
        y = Person(y, r.s.class, name .. " " .. Muted(table.concat(r.hows, ", ")))
        people = people + 1
    end
    for _, p in ipairs(co.parties or {}) do
        local names = {}
        for _, m in ipairs(p.members or {}) do names[#names + 1] = m.name and Inked(m.name, m.class) or Muted("a stranger") end
        if #names > 0 then
            y = Person(y, nil, Muted("A short party with ") .. table.concat(names, Muted(" and ")))
            people = people + 1
        end
    end
    for _, fr in ipairs(co.friends or {}) do
        y = Person(y, fr.class, (fr.name and Inked(fr.name, fr.class) or Muted("A friend")) .. " " .. Muted("an old friend"))
        people = people + 1
    end
    return y + 2, people
end

local function DrawTales(y, ov)
    local list = ov.tales or {}
    if #list == 0 then return y, 0 end
    y = Heading(y, "Told in their own books")
    for _, t in ipairs(list) do
        local words = tostring(t.place or "A tale") .. ", " .. VD.Low(t.kindLabel or "a dungeon")
        if t.storyId then
            y = Link(y, words, function() if UI.OpenChronicle then UI.OpenChronicle(t.storyId) end end)
        else
            y = Words(y, words, "italic", 15, "CENTER") + 4
        end
    end
    return y, #list
end

-- ---------------------------------------------------------
-- You, then and now: the first and the newest look the volume holds (the
-- Road keeps how the character looked at each level), as two small
-- figures. One look: one figure. None: no block.
-- ---------------------------------------------------------
VD.FIG = { w = 96, h = 150, gap = 70 }
function VD.Looks(vol, head)
    local VN = ns.narratorVolume
    local name
    if VN and VN.Owner then
        local ok, _, n = pcall(VN.Owner, vol)
        name = ok and n or nil
    end
    name = name or (ns.Me and ns.Me())
    if not (name and ns.RoadOf) then return {} end
    local from, to = tonumber(head.lvFrom) or 0, tonumber(head.lvTo) or tonumber(head.lvFrom) or 0
    local first, last
    local ok, road = pcall(ns.RoadOf, name)
    for _, step in ipairs(ok and road or {}) do
        local e = step.entry
        if step.level >= from and step.level <= to and type(e) == "table" and type(e.look) == "table" then
            first = first or step
            last = step
        end
    end
    if not first then return {} end
    if first == last then return { first } end
    return { first, last }
end

local function MakeThen()
    local b = CreateFrame("Frame", nil, body)
    b.holders, b.caps = {}, {}
    for k = 1, 2 do
        local h = CreateFrame("Frame", nil, b)
        h:SetSize(VD.FIG.w, VD.FIG.h)
        b.holders[k] = h
        VD.figHolders[#VD.figHolders + 1] = h
        local c = Text(b, "italic", 13, "CENTER")
        c:SetPoint("TOP", h, "BOTTOM", 0, -2)
        c:SetWidth(VD.FIG.w + 40)
        c:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
        b.caps[k] = c
    end
    return b
end
local function DrawThen(y, ov)
    -- (a friend's gift: their looks are not on your Road)
    local looks = VD.IsGift() and {} or VD.Looks(VD.vol, ov.head)
    VD.thenSeen = "none"
    VD.thenHeading = nil
    if #looks == 0 then return y end
    -- (Round B2) the figures are laid first, under the heading's place; the
    -- heading stands only when at least one figure is really drawn
    local top = y
    y = y + 32
    local b = Block("then", MakeThen, y, VD.FIG.h + 24)
    local n = #looks
    local total = n * VD.FIG.w + (n - 1) * VD.FIG.gap
    local hows = {}
    for k = 1, 2 do
        local h, c = b.holders[k], b.caps[k]
        local step = looks[k]
        if step then
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", b, "TOPLEFT", (W - total) / 2 + (k - 1) * (VD.FIG.w + VD.FIG.gap), 0)
            h:Show()
            local look = step.entry.look
            hows[#hows + 1] = "level " .. step.level .. " " .. VP.Figure(h, { race = look.race, sex = look.sex, look = look })
            c:SetText((n == 2 and (k == 1 and "Then, level " or "Now, level ") or "Level ") .. step.level)
            c:Show()
        else
            VP.ReleaseFigure(h)
            h:Hide()
            c:Hide()
        end
    end
    local drawn = 0
    for _, how in ipairs(hows) do if not how:find(" none$") then drawn = drawn + 1 end end
    if drawn == 0 then
        for k = 1, 2 do VP.ReleaseFigure(b.holders[k]) b.holders[k]:Hide() b.caps[k]:Hide() end
        b:Hide()
        if blocks[#blocks] == b then blocks[#blocks] = nil end
        VD.thenSeen = "none drawn (" .. table.concat(hows, ", ") .. "), no heading"
        return top
    end
    VD.thenHeading = #looks == 2 and "You, then and now" or "You on this road"
    Heading(top, VD.thenHeading)
    -- (the heading is revealed before its figures)
    if blocks[#blocks - 1] == b then blocks[#blocks - 1], blocks[#blocks] = blocks[#blocks], b end
    VD.thenSeen = table.concat(hows, ", ")
    return y + VD.FIG.h + 24
end
function VD.ReleaseFigures()
    for _, h in ipairs(VD.figHolders) do VP.ReleaseFigure(h) end
end

function VD.DrawOverview()
    local ov = VD.ov
    if not ov then return 0 end
    -- (package 2F) one quiet sentence about the journey heads the page, in
    -- place of the old row of counts (UI_Journey.lua words it from the bank)
    local y = 6
    local line = VD.JourneyLine and VD.JourneyLine(ov) or nil
    VD.journeyLine = line
    if line then y = Words(y, line, "italic", 15, "CENTER") + 10 end
    local nScores, nPeople, nTales
    y, nScores = DrawScores(y, ov)
    y, nPeople = DrawCompany(y, ov)
    y, nTales = DrawTales(y, ov)
    y = DrawThen(y + 4, ov)
    VD.rightSeen = string.format("overview: journey line %s, %d scores, %d people, %d tales",
        line and "shown" or "none", nScores, nPeople, nTales)
    -- (1.4 rulings) the ledger's marks and the figures
    VD.rightSeen = VD.rightSeen .. string.format("; score marks %s (matched by %s); you then and now: %s",
        #(VD.scoreMarks or {}) > 0 and table.concat(VD.scoreMarks, " ") or "none", tostring(VD.scoreBy or "none"), tostring(VD.thenSeen))
    return y
end

-- what the moment's page (UI_VolumeMoment.lua) lays with
VD.R = { Block = Block, Heading = Heading, Words = Words, Link = Link,
    Inked = Inked, Muted = Muted, MUTED = MUTED, W = W, AddBlock = function(b) blocks[#blocks + 1] = b end }

-- ---------------------------------------------------------
-- The page
-- ---------------------------------------------------------
function VD.DrawRight(reveal)
    if not VD.vol then return end
    TL.LeavePerson("vpin")
    ReleaseAll()
    blocks = {}
    local mode = VD.sel and "moment" or "overview"
    if mode == "overview" and VD.hero then VD.hero:Hide() VP.ReleaseHero(VD.hero) end
    if VD.HideLeaveOut then VD.HideLeaveOut() end
    local y = mode == "moment" and VD.DrawMoment(VD.sel) or VD.DrawOverview()
    body:SetHeight(math.max(10, y + 20))
    if reveal or VD.rightMode ~= mode then scroll:SetVerticalScroll(0) end
    scroll:SetVerticalScroll(math.min(N(scroll:GetVerticalScroll()), RRange()))
    local inView = VD.FiguresInView()
    local changed = VD.rightMode ~= mode
    VD.rightMode = mode
    local faded = 0
    if (reveal or changed) and ns.FX and ns.FX.InkReveal then faded = ns.FX.InkReveal(blocks, VD.STAGGER) end
    ns.Debug("ui", string.format("volume right page: %dx%d shown %s, %s; %d blocks, %d high, %d faded in, %d figures in view",
        N(rp:GetWidth()), N(rp:GetHeight()), tostring(rp:IsVisible() and true or false), tostring(VD.rightSeen),
        #blocks, math.floor(y), faded or 0, inView or 0))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("volume right page", mode .. ", " .. #blocks .. " blocks") end
    if VD.SeePages then VD.SeePages() end
end

function VD.Closed()
    TL.LeavePerson("vpin")
    if VD.hero then VP.ReleaseHero(VD.hero) end
    if VD.HideLeaveOut then VD.HideLeaveOut() end
    VD.ReleaseFigures()
    VD.rightMode = nil
end

-- ---------------------------------------------------------
-- (1.4, wave 2, package 2E) 3D figures are not hidden or faded with the
-- right page the way words are: when the page is put away (the map drawer
-- lies over it, or the desk changes layout) each figure is put out of
-- sight by hand, and set right again when the page comes back.
-- ---------------------------------------------------------
local function FigureTargets()
    local list = {}
    for _, h in ipairs(VD.figHolders) do if h:IsShown() then list[#list + 1] = h end end
    local hero = VD.hero
    if hero and hero:IsShown() and hero.model and hero.model:IsShown() then list[#list + 1] = hero.model end
    return list
end
TL.pageR:HookScript("OnHide", function()
    if TL.layout ~= "volume" then return end
    local n = 0
    for _, t in ipairs(FigureTargets()) do pcall(t.SetAlpha, t, 0) n = n + 1 end
    ns.Debug("ui", "volume right page put away: " .. n .. " figures hidden by hand")
end)
-- (package 2F) the same when the right page's own view steps aside for the
-- zone map (UI_JourneyMap.lua), and when it comes back
rp:HookScript("OnHide", function()
    if TL.layout ~= "volume" then return end
    local n = 0
    for _, t in ipairs(FigureTargets()) do pcall(t.SetAlpha, t, 0) n = n + 1 end
    VD.figuresPutAway = n
    ns.Debug("ui", "volume overview put away for the zone map: " .. n .. " figures hidden by hand")
end)
rp:HookScript("OnShow", function()
    if TL.layout ~= "volume" then return end
    local n = VD.FiguresInView()
    ns.Debug("ui", "volume overview back: " .. tostring(n) .. " small figures in view again")
end)
TL.pageR:HookScript("OnShow", function()
    if TL.layout ~= "volume" or not rp:IsShown() then return end
    local n = VD.FiguresInView()
    ns.Debug("ui", "volume right page back: " .. tostring(n) .. " small figures in view again")
end)

-- The proof for the next logout: both pages as the game drew them (each
-- page's real rect on screen and its scale, the plate's shown size, how
-- many cards fit whole, the text sizes in pixels, and that no mini map
-- was drawn)
local function Px(fs)
    if not (fs and fs.GetFont) then return "?" end
    local ok, _, size = pcall(fs.GetFont, fs)
    size = ok and tonumber(size) or nil
    if not size then return "?" end
    -- (the size times the words' effective scale: pixels as a 768-line
    -- screen shows them; the self-check's screen line gives the rest)
    local es = N(fs.GetEffectiveScale and fs:GetEffectiveScale(), 1)
    return string.format("%d units %.1f px", math.floor(N(fs.taleSize, size) + 0.5), size * es)
end
VD.Px = Px
function VD.CardsFit()
    local fit, at, vh = 0, N(VD.scroll:GetVerticalScroll()), N(VD.scroll:GetHeight())
    for i = 1, 99 do
        local b = VD.CardButton(i)
        if not b then break end
        if b:IsShown() and b.top and b.top >= at - 0.5 and b.bottom <= at + vh + 0.5 then fit = fit + 1 end
    end
    return fit
end
function VD.SeePages()
    if not VD.vol then return end
    local lp = VD.left
    local hero = VD.hero
    local plate = (hero and hero:IsShown()) and string.format("%dx%d", N(hero:GetWidth()), N(hero:GetHeight())) or "not shown"
    local card = VD.CardButton(1)
    local line = string.format("left %d wide (%s, scale %.2f), right %d wide (%s, scale %.2f); banner %dx%d; plate %s; %d cards fit whole of %d; body %s, card title %s, captions %s; mini map none",
        N(lp:GetWidth()), TL.ScreenRect and TL.ScreenRect(lp) or "?", N(lp:GetEffectiveScale(), 1),
        N(rp:GetWidth()), TL.ScreenRect and TL.ScreenRect(rp) or "?", N(rp:GetEffectiveScale(), 1),
        N(VD.banner:GetWidth()), N(VD.banner:GetHeight()), plate, VD.CardsFit(), VD.cardsShown or 0,
        card and Px(card.lines) or "?", card and Px(card.title) or "?", Px(VD.sub))
    ns.Debug("ui", "volume pages: " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("volume pages", line) end
    VD.pagesSeen = line
    return line
end
