local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The short tale's Page 1 (1.1.0, the two-page overhaul): the tale scene
-- by scene on a ribbon scroll, the words that open a card at the page's
-- foot, a level-up told as an interlude, and the reading.
-- The reading moves only while the mouse is on a scene, or with "Read
-- along" (UI_TaleSideScroll.lua); this file only says which scene it is
-- at, with TL.Fire("scene", i, now), and the other pieces follow it.
-- =========================================================
local N, Text, Tex, Font, Plain = TL.N, TL.Text, TL.Tex, TL.Font, TL.Plain
local ART, f = TL.ART, TL.frame

-- ---------------------------------------------------------
-- The left page: the tale on a ribbon scroll
-- ---------------------------------------------------------
-- (1.4, wave 2: every piece of the page is a child of TL.pageL, the left
-- page's body on the book, and takes its width from TL.LEFT and its top
-- from the body's start; no number of this file places the page)
local L = TL.LEFT
local pageL = TL.pageL
-- (PAD: room left of the text for the current scene's red edge, which
-- the scroll would cut off at its own edge; it hangs in the page's margin)
local PAD = 10
-- (Blackfathom review, 9 Dec: scrolling cut a line in half at the top
-- edge.) The page's room is `view`; the scroll inside it stops on whole
-- lines at the top and is cut short at the bottom to the last line that
-- shows whole, so no line is ever cut in half at either edge.
local VIEW_H = pageL.rect.h - L.card - 8
local view = TL.Part("folio", CreateFrame("Frame", nil, pageL))
view:SetPoint("TOPLEFT", pageL, "TOPLEFT", -PAD, 0)
view:SetSize(L.w + PAD, VIEW_H)
local scroll = TL.Part("folio", CreateFrame("ScrollFrame", nil, pageL))
scroll:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
scroll:SetSize(L.w + PAD, VIEW_H)
local body = CreateFrame("Frame", nil, scroll)
body:SetSize(L.w + PAD, 10)
scroll:SetScrollChild(body)
TL.scroll, TL.body, TL.view = scroll, body, view
TL.VIEW_H = VIEW_H

-- the ribbon: a red ribbon track, brass caps, a brass bead to drag
local rib = TL.Part("folio", CreateFrame("Frame", nil, pageL))
rib:SetPoint("TOPLEFT", view, "TOPRIGHT", 10, -8)
rib:SetPoint("BOTTOMLEFT", view, "BOTTOMRIGHT", 10, 8)
rib:SetWidth(14)
local track = Tex(rib, "scrollbar-ribbon.png")
track:SetAllPoints()
local capUp = Tex(rib, "scrollbar-cap-up.png", "OVERLAY")
capUp:SetSize(18, 21)
capUp:SetPoint("BOTTOM", rib, "TOP", 0, -6)
local capDown = Tex(rib, "scrollbar-cap-down.png", "OVERLAY")
capDown:SetSize(18, 21)
capDown:SetPoint("TOP", rib, "BOTTOM", 0, 6)
local bead = CreateFrame("Button", nil, rib)
bead:SetSize(18, 24)
local beadTex = Tex(bead, "scrollbar-bead.png", "OVERLAY")
beadTex:SetAllPoints()
TL.rib, TL.bead = rib, bead

-- The lines on the page: TL.lines[k] = { top, bottom } in the body,
-- from the top (TL.LayLeft fills it). LINE_AIR: room kept above a line
-- at the top edge, so its tall letters are never cut.
TL.lines = {}
local LINE_AIR = 3
-- (the page's room shrinks while a long exchange needs a taller card:
-- TL.cardGrow px are given from the foot of the view to the card)
TL.cardGrow = 0
-- (10 Dec, the approved spread: a dungeon's Page 1 has no card at its foot;
-- the page takes that room, TL.SetSpread)
-- (1.4) the foot of the page keeps TL.footRoom px for the Tell it anew pill
-- while it shows (UI_TaleRetell.lua, TL.SetFootRoom)
TL.footRoom = 0
local viewH = VIEW_H
local function ViewH() return viewH - (TL.cardGrow or 0) end
TL.ViewH = ViewH
local function RawRange() return math.max(0, N(body:GetHeight()) - ViewH()) end
-- the line top a scroll to y stops on: the nearest one, never past the
-- first line top that already shows the end of the page
local function Snap(y)
    local raw = RawRange()
    if raw <= 0 then return 0 end
    local best, bestD, last = 0, math.abs(y), nil
    for _, ln in ipairs(TL.lines) do
        local t = math.max(0, ln.top - LINE_AIR)
        if t > 0 then
            if t >= raw then last = t break end
            local d = math.abs(y - t)
            if d < bestD then best, bestD = t, d end
        end
    end
    -- (the last stop shows the end; no line top: plain scrolling)
    if #TL.lines == 0 then return math.max(0, math.min(raw, y)) end
    local endStop = last or raw
    if math.abs(y - endStop) < bestD or y >= endStop then return endStop end
    return best
end
-- The bottom edge: the scroll ends under the last line that shows whole
local function TrimBottom(at)
    local vh = ViewH()
    local h = vh
    for k, ln in ipairs(TL.lines) do
        if ln.bottom > at + vh then
            if ln.top >= at then
                -- (1.3, UI_TaleFold.lua) never inside a quote or a staged block
                local j = TL.FoldLine and TL.FoldLine(TL.lines, k, at, vh) or k
                h = math.max(20, TL.lines[j].top - at)
            end
            break
        end
    end
    scroll:SetHeight(h)
end
TL.TrimBottom = TrimBottom
function TL.Range()
    local raw = RawRange()
    if raw <= 0 then return 0 end
    return Snap(raw + 1e6)
end
function TL.PlaceBead()
    local range = TL.Range()
    rib:SetShown(range > 2)
    local h = N(rib:GetHeight()) - 24
    local v = range > 0 and math.min(1, N(scroll:GetVerticalScroll()) / range) or 0
    bead:ClearAllPoints()
    bead:SetPoint("TOP", rib, "TOP", 0, -v * h)
end
function TL.ScrollTo(y)
    y = Snap(math.max(0, y or 0))
    scroll:SetVerticalScroll(y)
    TrimBottom(y)
    TL.PlaceBead()
end
-- (the wheel moves at least one whole line either way)
local function Step(d)
    local at = N(scroll:GetVerticalScroll())
    local want = at - d * 40
    local y = Snap(want)
    if y == at then
        for _, ln in ipairs(TL.lines) do
            local t = math.max(0, ln.top - LINE_AIR)
            if d < 0 and t > at then y = Snap(t) break end
            if d > 0 and t < at then y = t end
        end
    end
    TL.ScrollTo(y)
end
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(_, d) Step(d) end)
-- (the strip under a trimmed bottom edge still scrolls the page)
view:EnableMouseWheel(true)
view:SetScript("OnMouseWheel", function(_, d) Step(d) end)
bead:RegisterForDrag("LeftButton")
bead:SetScript("OnDragStart", function(self) self.dragging = true end)
bead:SetScript("OnDragStop", function(self) self.dragging = false end)
bead:SetScript("OnUpdate", function(self)
    if not self.dragging then return end
    local _, y = GetCursorPosition()
    local s = N(rib:GetEffectiveScale(), 1)
    local top, h = tonumber(rib:GetTop()), N(rib:GetHeight()) - 24
    if not (y and top) or h <= 0 then return end
    TL.ScrollTo(((top - y / s - 12) / h) * TL.Range())
end)


-- coloured words open their card (the page's body, and a field note's)
function TL.EnableLinks(frame)
    if frame.SetHyperlinksEnabled then pcall(frame.SetHyperlinksEnabled, frame, true) end
    pcall(frame.SetScript, frame, "OnHyperlinkEnter", function(_, link)
        local key = tostring(link or ""):match("^rpctale:(.+)$")
        if key then
            TL.ShowCard(key)
            if TL.ShowCardTip then TL.ShowCardTip(key) end
            if TL.pop:IsShown() and TL.pop.key == key then TL.pop.fromBody = true end
        end
    end)
    pcall(frame.SetScript, frame, "OnHyperlinkClick", function(_, link)
        local key = tostring(link or ""):match("^rpctale:(.+)$")
        if key and not TL.OpenPerson(key) then TL.ShowCard(key) end
    end)
    pcall(frame.SetScript, frame, "OnHyperlinkLeave", function(_, link)
        local key = link and tostring(link):match("^rpctale:(.+)$") or nil
        TL.LeavePerson(key)
        UI.HideItemTip()
    end)
end
TL.EnableLinks(body)
TL.EnableLinks(TL.noteBody)
scroll:HookScript("OnLeave", function() TL.LeavePerson() UI.HideItemTip() end)
scroll:HookScript("OnMouseWheel", function() TL.LeavePerson() UI.HideItemTip() end)

-- pools of the left page's lines and pictures
TL.fs, TL.tex = {}, {}
local function PoolFS(i, kind, size)
    local fs = TL.fs[i]
    if not fs then
        fs = Text(body, kind, size)
        TL.fs[i] = fs
    end
    Font(fs, kind, size)
    fs:SetWidth(L.w)
    fs:SetJustifyH("LEFT")
    fs:ClearAllPoints()
    fs:Show()
    return fs
end
local function PoolTex(i, file, layer)
    local t = TL.tex[i]
    if not t then
        t = body:CreateTexture(nil, layer or "ARTWORK")
        TL.tex[i] = t
    end
    t:SetTexture(ART .. file)
    t:SetVertexColor(1, 1, 1, 1)
    t:SetDrawLayer(layer or "ARTWORK")
    t:ClearAllPoints()
    t:Show()
    return t
end

-- the current scene: a feathered warm wash behind it (the author 10 Dec: no hard
-- edge; the wash a little wider and taller than the words). scene-wash.png,
-- else ink-wash.png tinted gold-sepia.
-- (the author 10 Dec, second look: still a dark patch; a soft warm tint at 0.17.
-- Options > Short tales > Scene highlight: WASH, BAR (a thin edge) or NONE.)
TL.WASH = { file = "scene-wash.png", fallback = "ink-wash.png", tint = { 0.86, 0.72, 0.46, 0.34 }, padX = 14, padY = 8, alpha = 0.17,
    barW = 2, barColor = { 0.54, 0.16, 0.10, 0.85 } }
TL.bar = body:CreateTexture(nil, "BORDER")
TL.bar:SetTexture(UI.SOLID_TEX)
TL.bar:SetWidth(TL.WASH.barW)
TL.bar:SetVertexColor(unpack(TL.WASH.barColor))
TL.bar:Hide()
TL.mark = body:CreateTexture(nil, "BACKGROUND")
if not TL.mark:SetTexture(ART .. TL.WASH.file) then
    TL.mark:SetTexture(ART .. TL.WASH.fallback)
    local c = TL.WASH.tint
    TL.mark:SetVertexColor(c[1], c[2], c[3], c[4])
    TL.washArt = "fallback"
else
    TL.washArt = "scene-wash"
end
-- (a tint of its own colour keeps the fallback's alpha; the art takes the soft one)
function TL.HighlightMode()
    local m = ns.Get and ns.Get("taleHighlight")
    return (m == "BAR" or m == "NONE") and m or "WASH"
end

-- 1.0.1 (the author 5 Dec: hard to see what can be read more of): each word
-- that opens a card ends in a small ink mark inside its link, a speech
-- mark when something was said, a quill otherwise (hidden if no hover data)
TL.LINK_MARK = { say = "ink-speech.png", other = "ink-quill.png", size = 13 }
-- (1.3) a fight row of Page 2 under the chronicler wears the bold sepia skull: one to three of
-- them, or one and "xN"; no mark anywhere on Page 1 or in the book
TL.GRAVE = { art = "ink-death.png", rowSize = 13 }
function TL.GraveFile() return TL.GRAVE.art end
function TL.HasCardData(c)
    if type(c) ~= "table" then return false end
    return c.say ~= nil or (type(c.all) == "table" and #c.all > 0)
        or (type(c.f) == "table" and #c.f > 0) or c.link ~= nil
        or (type(c.road) == "table" and #c.road > 0)
end
function TL.Marked(text, cards)
    local s = tostring(text or ""):gsub("|Hrpctale:([%w_%-]+)|h(.-)|h", function(key, inner)
        local c = cards and cards[key]
        if not c or key:find("^p_") or not TL.HasCardData(c) then
            return "|Hrpctale:" .. key .. "|h" .. inner .. "|h"
        end
        local M = TL.LINK_MARK
        local file = (c.say or (type(c.all) == "table" and #c.all > 0)) and M.say or M.other
        return "|Hrpctale:" .. key .. "|h" .. inner .. " |T" .. ART .. file .. ":" .. M.size .. ":" .. M.size .. ":0:-1|t|h"
    end)
    -- (a space after the mark only before a word: never before "'s" or a comma)
    return (s:gsub("|t|h([%w])", "|t|h %1"))
end

-- (the author 5 Dec: "users can change the font and its size for the 2 pager,
-- the left side only") Options > Short tales: the left page's words a
-- size larger or smaller, in the book's type or the game's own
TL.TEXT_STEP = { SMALL = -2, NORMAL = 0, LARGE = 2, LARGER = 4 }
-- (1.4, wave 2) the page is drawn smaller on the main window's book than on
-- the old tale window: every word of the left page goes up LIFT units, so it
-- reads on screen as it did; no caption under FLOOR units
TL.LEFT_TYPE = { lift = 1, floor = 12 }
function TL.LeftType(kind, size)
    local k = kind
    if ns.Get("taleFont") == "GAME" and (kind == "body" or kind == "italic") then k = "journal" end
    local T = TL.LEFT_TYPE
    return k, math.max(T.floor, size + T.lift + (TL.TEXT_STEP[ns.Get("taleText")] or 0))
end


-- The scenes, laid out from the top: TL.scenes[i] = { top, bottom }
-- A level-up that earned a place in the prose is an interlude: a line of
-- its own, set in from the margin, with air above and below and a thin
-- ember rule after it (the playbook's "Illuminated Interlude").
TL.INTER = { gap = 13, indent = 14, star = 18 }
-- (1.3) a level-up block's air: above, below with its rule, below without
TL.LV = { before = 4, after = 12, afterBare = 4 }
TL.BEAT = { indent = 21, rule = 12 }
-- (19 Dec: the gap between the capital and its lines is measured from the
-- capital's own width, at least w, plus gap)
TL.CAP = { size = 50, w = 34, lines = 3, gap = 10 }
TL.hair = body:CreateTexture(nil, "ARTWORK")
TL.hair:SetTexture(UI.SOLID_TEX)
TL.hair:SetVertexColor(0.18, 0.12, 0.08, 0.55)
TL.hair:SetHeight(1)
TL.hair:Hide()
-- a tale whose Page 2 is the run ledger reads as the approved spread (1.1.0:
-- every kind, and books whose run is no longer kept)
function TL.IsSpread(tale)
    return type(tale) == "table" and type(tale.ledger) == "table" and not tale.isFieldNote or false
end
-- The words of a paragraph cut for a drop capital: the first letter, the
-- first TL.CAP.lines lines set in beside it, and the rest. A link, a colour
-- or a picture is never cut. nil: no plain letter to open on.
local probe = body:CreateFontString(nil, "OVERLAY")
UI.BookFont(probe, "body", 12)
probe:Hide()
local function Whole(tok)
    local opens = select(2, tok:gsub("|c%x%x%x%x%x%x%x%x", ""))
    local closes = select(2, tok:gsub("|r", ""))
    local hs = select(2, tok:gsub("|h", ""))
    return opens <= closes and hs % 2 == 0
end
function TL.DropCap(text)
    text = tostring(text or "")
    local cap, after = text:match("^(%a)(%S.*)$")
    if not cap then return nil end
    local tokens, buf = {}, nil
    for w in after:gmatch("%S+") do
        buf = buf and (buf .. " " .. w) or w
        if Whole(buf) then tokens[#tokens + 1] = buf buf = nil end
    end
    if buf then tokens[#tokens + 1] = buf end
    if #tokens < 4 then return nil end
    Font(probe, "title", TL.CAP.size)
    probe:SetText(cap)
    local capW = math.max(TL.CAP.w, math.min(TL.CAP.w + 14, math.ceil(N(TL.Unbounded(probe), 0))))
    local kind, size = TL.LeftType("body", 17.5)
    Font(probe, kind, size)
    local room = L.w - capW - TL.CAP.gap
    local lines, cur, k = {}, nil, 1
    while k <= #tokens and #lines < TL.CAP.lines do
        local try = cur and (cur .. " " .. tokens[k]) or tokens[k]
        probe:SetText(try)
        if cur and TL.Unbounded(probe) > room then
            lines[#lines + 1] = cur
            cur = nil
        else
            cur = try
            k = k + 1
        end
    end
    if cur and #lines < TL.CAP.lines then lines[#lines + 1] = cur cur = nil end
    local rest = {}
    for j = k, #tokens do rest[#rest + 1] = tokens[j] end
    if #lines == 0 then return nil end
    -- (the opening word keeps its letter: "F" + "ive stepped" reads as "Five")
    return { cap = cap, lines = lines, rest = table.concat(rest, " "), capW = capW }
end
function TL.LayLeft(tale)
    for _, x in ipairs(TL.fs) do x:Hide() end
    for _, x in ipairs(TL.tex) do x:Hide() end
    local nfs, ntex, y = 0, 0, 0
    TL.lines = {}
    -- (the first whole line of the last Line laid; an ornament beside it
    -- reaches as low as its own foot, so the scroll's trim never cuts it)
    local lineAt
    local function Reach(bottom)
        local ln = lineAt and TL.lines[lineAt]
        if ln and bottom > ln.bottom then ln.bottom = bottom end
    end
    -- (1.3) only a scene the chronicler told keeps its quotes whole at the fold
    local tieOn = false
    local function Line(kind, size, text, gap, indent)
        nfs = nfs + 1
        kind, size = TL.LeftType(kind, size)
        local fs = PoolFS(nfs, kind, size)
        fs:SetWidth(L.w - (indent or 0))
        fs:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + (indent or 0), -y)
        -- (19 Dec: nothing the faces cannot draw reaches the page)
        text = ns.narratorTale.InkSafe(text)
        fs:SetText(text)
        local h = N(fs:GetStringHeight(), size)
        -- (each line of it, for the scroll's whole-line stops)
        local n = math.max(1, math.floor(N(fs:GetNumLines(), 1) + 0.5))
        local step = h / n
        lineAt = #TL.lines + 1
        for k = 0, n - 1 do
            TL.lines[#TL.lines + 1] = { top = y + k * step, bottom = y + (k + 1) * step }
        end
        if tieOn and TL.TieQuotes then TL.TieQuotes(text, kind, size, L.w - (indent or 0), lineAt, n) end
        TL.lastLine = tieOn and { text = text, kind = kind, size = size, width = L.w - (indent or 0), first = lineAt, n = n } or nil
        y = y + h + (gap or 6)
        return fs
    end
    local spread = TL.IsSpread(tale)
    TL.SetSpread(spread)
    TL.beatSeen, TL.capSeen, TL.longestPara, TL.lvSeen, TL.headSeen = 0, nil, 0, 0, nil
    TL.stageSeen = {}
    if TL.foldSeen then TL.foldSeen = { ties = 0, paras = 0, missed = 0, blocks = 0, leads = 0 } end
    if spread then
        -- (10 Dec, the approved spread) the place and the night in capitals
        -- over a hairline; the company stands on the other page
        -- (14 Dec) the head is the book's own name; the place and the night
        -- stand under it as a quiet line, unless they only repeat it
        local head, sub = tostring(tale.title or ""), tostring(tale.kicker or "")
        if head == "" then head, sub = sub, "" end
        if sub:lower() == head:lower() then sub = "" end
        TL.headSeen = head:upper() .. (sub ~= "" and (" / " .. sub) or "")
        Line("title", 14, "|cff" .. TL.MUTED .. head:upper() .. "|r", sub ~= "" and 2 or 7)
        if sub ~= "" then Line("italic", 12, "|cff" .. TL.MUTED .. sub .. "|r", 7) end
        TL.hair:ClearAllPoints()
        TL.hair:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, -y)
        TL.hair:SetWidth(L.w)
        TL.hair:Show()
        y = y + 13
    else
        TL.hair:Hide()
    end
    -- (a quiet line above the title: what happened between the books)
    if not spread and (tale.epigraph or "") ~= "" then Line("italic", 16, "|cff" .. TL.MUTED .. tale.epigraph .. "|r", 6) end
    if not spread then Line("italic", 16, "|cff" .. TL.MUTED .. tale.top .. "|r", 6) end
    local names = {}
    for _, p in ipairs(tale.party) do
        local key = "p_" .. p.first:lower():gsub("%W", "")
        names[#names + 1] = (tale.cards and tale.cards[key]) and ("|Hrpctale:" .. key .. "|h" .. p.colored .. "|h") or p.colored
    end
    local cast = tale.cast or (#names > 0 and ("In this tale: " .. table.concat(names, ", ") .. ".")) or nil
    if cast and not spread then
        ntex = ntex + 1
        local rule = PoolTex(ntex, "ink-orn-flourish-long.png")
        rule:SetSize(L.w * 0.6, 12)
        rule:SetPoint("TOP", body, "TOPLEFT", PAD + L.w / 2, -y)
        y = y + 14
        Line("body", 15, cast, 6)
        ntex = ntex + 1
        local rule2 = PoolTex(ntex, "ink-orn-flourish-long.png")
        rule2:SetSize(L.w * 0.6, 12)
        rule2:SetPoint("TOP", body, "TOPLEFT", PAD + L.w / 2, -y)
        y = y + 18
    end
    TL.scenes = {}
    local I = TL.INTER
    for i, sc in ipairs(tale.scenes) do
        local top = y
        tieOn = sc.v2 == true
        if spread then
            Line("title", 15.5, "|cff" .. TL.RED .. sc.head .. "|r", 6)
        else
            ntex = ntex + 1
            local leaf = PoolTex(ntex, "ink-orn-leaf.png")
            leaf:SetSize(30, 18)
            leaf:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, -(y + 1))
            local leafTop = y + 1
            Line("title", 15, "|cff" .. TL.RED .. sc.head .. "|r", 4, 36)
            Reach(leafTop + 18)
        end
        -- (1.3) a staged block of the new Page 1 stands where its lead line
        -- ends (NarratorScenesV2.lua V.MARK); the rest of the scene follows it
        local beat = type(sc.beat) == "table" and type(sc.beat.say) == "table" and #sc.beat.say > 0 and sc.beat or nil
        local before, after = sc.text or "", nil
        if beat and beat.kind == "stage" then
            local at = before:find("|n", 1, true)
            if at then before, after = before:sub(1, at - 1), before:sub(at + 2):gsub("^%s+", "") end
        end
        -- (1.3, 13 Dec) a level-up block of the chronicler's page: the star at the margin, one line
        -- or two of italic ember ink that opens the card of every ding in it, and a thin rule after
        -- it unless the scene ends there or another divider follows. Never a quill: only lords,
        -- finds and quotes wear one.
        local function LayBlock(blk, rule)
            if type(blk) ~= "table" or (blk.words or "") == "" then return end
            y = y + TL.LV.before
            ntex = ntex + 1
            local star = PoolTex(ntex, "ink-star.png")
            star:SetSize(I.star, I.star)
            star:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + I.indent, -(y + 2))
            local words = "|cff" .. TL.EMBER .. blk.words .. "|r"
            if blk.key then words = "|Hrpctale:" .. blk.key .. "|h" .. words .. "|h" end
            local starTop = y + 2
            Line("italic", 17.5, words, 3, I.indent + I.star + 4)
            Reach(starTop + I.star)
            TL.lvSeen = (TL.lvSeen or 0) + 1
            if rule then
                ntex = ntex + 1
                local r = PoolTex(ntex, "ink-orn-flourish-short.png")
                r:SetSize(L.w * 0.42, 10)
                r:SetVertexColor(0.78, 0.45, 0.24, 0.6)
                r:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + I.indent, -y)
                y = y + TL.LV.after
            else
                y = y + TL.LV.afterBare
            end
        end
        local LayText
        function LayText(text, opening)
        -- (1.3) the blocks stand where their marker is: the prose before it, the block, the prose after it
        if (text or ""):find("\2B%d+\3") then
            local from, firstSeg = 1, true
            while true do
                local a, b, id = text:find("\2B(%d+)\3", from)
                local seg = text:sub(from, (a or #text + 1) - 1):gsub("^%s+", ""):gsub("%s+$", "")
                if seg ~= "" then LayText(seg, opening and firstSeg) firstSeg = false end
                if not a then break end
                local blk = sc.lvBlocks and sc.lvBlocks[tonumber(id)]
                LayBlock(blk, blk and blk.fl)
                from = b + 1
            end
            return
        end
        if (text or "") ~= "" then
            -- (12 Dec) a long scene is laid as short paragraphs (Scenes.Paragraphs)
            local paras = opening and sc.paras or nil
            if type(paras) ~= "table" or #paras == 0 then
                paras = (ns.narratorScenes and ns.narratorScenes.Paragraphs) and ns.narratorScenes.Paragraphs(text) or { text }
            end
            for pi, ptext in ipairs(paras) do
                local inked = (UI.book and UI.book.Inked) and UI.book.Inked(ptext) or ptext
                local text = TL.Marked(inked, tale.cards)
                local words = select(2, ns.StripColors(text):gsub("|H[^|]*|h", ""):gsub("|T[^|]*|t", ""):gsub("|h", ""):gsub("%S+", ""))
                TL.longestPara = math.max(TL.longestPara or 0, words)
                -- (the first scene of the spread opens on a drop capital)
                local split = opening and spread and i == 1 and pi == 1 and TL.DropCap(text)
                if split then
                    nfs = nfs + 1
                    local cap = PoolFS(nfs, "title", TL.CAP.size)
                    -- (a width AND a height: a text with no height is not painted)
                    cap:SetWidth(split.capW + 4)
                    cap:SetHeight(TL.CAP.size + 8)
                    cap:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, -(y - 2))
                    cap:SetText("|cff" .. TL.RED .. split.cap .. "|r")
                    local capTop = y
                    for k, ln in ipairs(split.lines) do
                        Line("body", 17.5, ln, (k == #split.lines and split.rest == "") and 6 or 0, split.capW + TL.CAP.gap)
                    end
                    -- (the line after the capital starts clear of its foot)
                    Reach(capTop + TL.CAP.size + 4)
                    if y < capTop + TL.CAP.size + 4 then y = capTop + TL.CAP.size + 4 end
                    if split.rest ~= "" then Line("body", 17.5, split.rest, 6) end
                    TL.capSeen = split.cap .. " over " .. #split.lines .. " lines"
                else
                    Line("body", 17.5, text, 6)
                end
            end
        end
        end
        LayText(before, true)
        -- (13 Dec) the lead sentence of a staged block goes with the block at the fold
        if tieOn and beat and beat.kind == "stage" and TL.TieLead and (before or "") ~= "" then TL.TieLead(TL.lastLine) end
        -- (10 Dec) the talk lifted out of the scene: two lines, indented
        -- behind an ember rule, "+N lines" opens every line of it
        if beat then
            y = y + 2
            local beatTop = y
            local beatFirst = #TL.lines + 1
            for _, say in ipairs(beat.say) do Line("body", 16.5, say, 1, TL.BEAT.indent) end
            if tieOn and beat.kind == "stage" and TL.TieBlock then TL.TieBlock(beatFirst, #TL.lines) end
            if N(beat.more, 0) > 0 and beat.key then
                local M = TL.LINK_MARK
                Line("italic", 14, "|Hrpctale:" .. beat.key .. "|h|T" .. ART .. M.say .. ":13:13:0:-1|t |cff" .. TL.RED
                    .. "+" .. beat.more .. " " .. (beat.more == 1 and "line" or "lines") .. "|r|h", 2, TL.BEAT.indent)
            end
            ntex = ntex + 1
            local rule = PoolTex(ntex, "ink-wash.png")
            rule:SetTexture(UI.SOLID_TEX)
            rule:SetVertexColor(0.56, 0.23, 0.08, 0.7)
            rule:SetWidth(2)
            rule:SetHeight(math.max(4, y - beatTop - 2))
            rule:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + TL.BEAT.rule, -beatTop)
            y = y + 4
            TL.beatSeen = TL.beatSeen + 1
            -- (1.3) a staged block of the new Page 1: what the game drew, for the next logout
            if beat.kind == "stage" then
                local h = y - beatTop
                TL.stageSeen[#TL.stageSeen + 1] = string.format("scene %d, %d lines said, %d px, %s, text after it %s", i, #beat.say, math.floor(h),
                    h > ViewH() and "clipped (taller than the view)" or "fits the view", after and "yes" or "no")
            end
        end
        LayText(after, false)
        for _, b in ipairs(sc.levels or {}) do
            -- (a routine step is told by its star on the map, the ribbon and the company only;
            -- 1.3: a step told inside the prose, where it happened, has no banner under the scene)
            if b.tier ~= "routine" and not b.inline then
                y = y + I.gap - 6
                ntex = ntex + 1
                local star = PoolTex(ntex, "ink-star.png")
                star:SetSize(I.star, I.star)
                star:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + I.indent, -(y + 2))
                local words = "|cff" .. TL.EMBER .. b.words .. "|r"
                if b.key then words = "|Hrpctale:" .. b.key .. "|h" .. words .. "|h" end
                local starTop = y + 2
                Line("italic", 17.5, words, 5, I.indent + I.star + 4)
                Reach(starTop + I.star)
                ntex = ntex + 1
                local rule = PoolTex(ntex, "ink-orn-flourish-short.png")
                rule:SetSize(L.w * 0.42, 10)
                rule:SetVertexColor(0.78, 0.45, 0.24, 0.6)
                rule:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + I.indent, -y)
                y = y + I.gap
            end
        end
        -- (1.1.0: a set made whole on this run is an interlude too, with the
        -- ink find mark where a level has its star; Stories/TaleSets.lua)
        for _, b in ipairs(type(sc.sets) == "table" and sc.sets or {}) do
            if (b.words or "") ~= "" then
                y = y + I.gap - 6
                ntex = ntex + 1
                local mark = PoolTex(ntex, "ink-loot.png")
                mark:SetSize(I.star, I.star)
                mark:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + I.indent, -(y + 2))
                local markTop = y + 2
                Line("italic", 17.5, "|cff" .. TL.EMBER .. b.words .. "|r", 5, I.indent + I.star + 4)
                Reach(markTop + I.star)
                ntex = ntex + 1
                local rule = PoolTex(ntex, "ink-orn-flourish-short.png")
                rule:SetSize(L.w * 0.42, 10)
                rule:SetVertexColor(0.78, 0.45, 0.24, 0.6)
                rule:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + I.indent, -y)
                y = y + I.gap
            end
        end
        y = y + (spread and 14 or 10)
        TL.scenes[i] = { top = top - 5, bottom = y - 4 }
    end
    if #tale.scenes > 0 then
        ntex = ntex + 1
        local orn = PoolTex(ntex, "ink-orn-end.png")
        orn:SetSize(26, 30)
        orn:SetPoint("TOP", body, "TOPLEFT", PAD + L.w / 2, -(y + 4))
        -- (the end ornament is a line of its own for the scroll)
        TL.lines[#TL.lines + 1] = { top = y + 4, bottom = y + 34, art = true }
        y = y + 40
    end
    -- (room under the last line, so it never sits against the scroll's edge)
    body:SetHeight(math.max(10, y + 12))
    TL.ScrollTo(0)
    TL.SeePage1(tale, y + 12)
    if TL.SeeFold then TL.SeeFold(0, ViewH()) end
    if TL.SeeLeft then TL.SeeLeft() end
    -- (and once more after the game has laid the page out: its real rect)
    if C_Timer and C_Timer.After then
        local id = TL.id
        C_Timer.After(0.5, function()
            if TL.id == id and TL.frame:IsShown() and TL.layout == "folio" then TL.SeeLeft("drawn") end
        end)
    end
end
-- what Page 1 laid, for the next logout
function TL.SeePage1(tale, used)
    local line = string.format("%s, used %d of %d px, scenes %d, beats %d, drop cap %s, wash %s, longest paragraph %d words, level blocks %d (star and ember ink, no quill)",
        TL.spread and "spread" or "classic", math.floor(used or 0), math.floor(ViewH()), #(tale.scenes or {}),
        TL.beatSeen or 0, tostring(TL.capSeen or "none"), tostring(TL.washArt), TL.longestPara or 0, TL.lvSeen or 0)
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("tale page1", line)
        ns.SelfCheckSeen("tale page1 header", tostring(TL.spread and TL.headSeen or "none") .. " (book: " .. tostring(tale.title) .. ", kind " .. tostring(tale.kind) .. ")")
        ns.SelfCheckSeen("tale page1 longest paragraph", tostring(TL.longestPara or 0) .. " words")
        -- (1.3) the new Page 1's staged talk: blocks drawn, lines, height, clipped or not
        if TL.stageSeen and #TL.stageSeen > 0 then
            ns.SelfCheckSeen("tale page1 staged talk", #TL.stageSeen .. " block(s): " .. table.concat(TL.stageSeen, "; "))
        end
        ns.SelfCheckSeen("tale scene mark", TL.HighlightMode() .. ", " .. tostring(TL.washArt) .. ", alpha " .. tostring(TL.WASH.alpha))
    end
    if ns.Debug then ns.Debug("ui", "tale page 1: " .. line) end
    TL.SeeTalk(tale)
end
-- (1.2) what Page 1's talk was made of, counts only: the talk cards, the
-- Tier 1 tellings (routine talk told in the narrator's own words) that have
-- their typed lines in a card of their scene and those that have not, and
-- the lords the run killed that Page 1 does not name
function TL.SeeTalk(tale)
    local cards, withCard, without, names, unnamed = 0, 0, 0, 0, 0
    local all = {}
    for _, sc in ipairs(type(tale.scenes) == "table" and tale.scenes or {}) do
        all[#all + 1] = tostring(sc.text or "")
        local held = {}
        for _, tk in ipairs(type(sc.talk) == "table" and sc.talk or {}) do
            cards = cards + 1
            for _, l in ipairs(type(tk.lines) == "table" and tk.lines or {}) do
                if type(l) == "table" and type(l.text) == "string" then held[l.text:gsub("[%.!%?]+$", ""):lower()] = true end
            end
        end
        if type(sc.beat) == "table" then cards = cards + 1 end
        for _, t in ipairs(type(sc.tier1) == "table" and sc.tier1 or {}) do
            local ok = type(t.raw) == "table" and #t.raw > 0
            for _, raw in ipairs(ok and t.raw or {}) do
                if not held[tostring(raw):gsub("[%.!%?]+$", ""):lower()] then ok = false end
            end
            if ok then withCard = withCard + 1 else without = without + 1 end
        end
    end
    local whole = table.concat(all, " ")
    for key, c in pairs(type(tale.cards) == "table" and tale.cards or {}) do
        if type(c) == "table" and c.kind == "boss" then
            names = names + 1
            if not whole:find("rpctale:" .. key .. "|", 1, true) then unnamed = unnamed + 1 end
        end
    end
    local said = string.format("cards %d, Tier 1 tellings with a card %d, without %d, lords killed %d, not named on Page 1 %d",
        cards, withCard, without, names, unnamed)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("tale talk", said) end
    if ns.Debug then ns.Debug("ui", "tale talk: " .. said) end
end
TL.LayStory = TL.LayLeft

-- The card at the foot of the left page (mockup v5): what a coloured
-- word stands for, one line said, the whole exchange, a road walked
-- ---------------------------------------------------------
local cardBox = TL.Part("folio", CreateFrame("Frame", nil, pageL))
cardBox:SetPoint("TOPLEFT", view, "BOTTOMLEFT", PAD, -8)
cardBox:SetSize(L.w, L.card)
-- (Blackfathom review A5, 9 Dec: a long exchange was cut off mid-joke.
-- The card shows every line it is given, up to CARD_ROWS rows, and grows
-- up into the page's room when it must; the page's scroll ends higher.)
TL.CARD_ROWS = 12
-- (1.4: one unit up with the rest of the page; the card is the page's whole
-- width, so its words take longer lines rather than more of them)
TL.CARD_SIZES = { 15, 14 }
TL.cardBox = cardBox
local cardRule = Tex(cardBox, "ink-orn-flourish-long.png")
cardRule:SetSize(L.w * 0.8, 12)
cardRule:SetPoint("TOP", 0, 2)
TL.cardTitle = Text(cardBox, "italic", 18)
TL.cardTitle:SetPoint("TOPLEFT", 4, -14)
TL.cardTitle:SetWidth(L.w - 8)
TL.cardText = Text(cardBox, "body", TL.CARD_SIZES[1])
TL.cardText:SetPoint("TOPLEFT", TL.cardTitle, "BOTTOMLEFT", 0, -3)
TL.cardText:SetWidth(L.w - 8)
if TL.cardText.SetMaxLines then TL.cardText:SetMaxLines(TL.CARD_ROWS) end
-- (the author 5 Dec, last look: a "the whole exchange" link sat under the card
-- and did nothing; the card now shows the whole exchange itself when
-- there is one, so there is no link to follow)
TL.cardHint = Text(cardBox, "italic", 15, "CENTER")
TL.cardHint:SetPoint("CENTER", 0, 0)
TL.cardHint:SetWidth(L.w - 40)
TL.cardHint:SetText("|cff" .. TL.MUTED .. "Coloured words open more: what happened, and what was said.|r")

local function SayLine(s)
    if type(s) ~= "table" or not s.text then return nil end
    local who = s.who and (s.who:find("|c", 1, true) and s.who or ("|cff" .. TL.RED .. s.who .. "|r")) or nil
    return (who and (who .. ": ") or "") .. '"' .. s.text .. '"'
end

-- Fills the card for a word's key; full: the whole exchange
function TL.ShowCard(key, full)
    local c = TL.tale and TL.tale.cards and TL.tale.cards[key]
    if not c then return end
    -- (the author 5 Dec: a person never fills the card box; a card that names a
    -- person, as the showcase's do, is a person's even without its kind)
    local isPerson = c.kind == "person" or c.person ~= nil
    if type(c.all) == "table" and #c.all > 0 and not isPerson then full = true end
    local slip = isPerson and not full
    if not slip then TL.cardKey = key end
    local lines = {}
    local say = SayLine(c.say)
    if full then
        -- (the author 5 Dec: the whole exchange alone, in the order it was said;
        -- the sample line first unless the exchange already holds it)
        local all, has = {}, false
        for _, l in ipairs(c.all or {}) do
            all[#all + 1] = SayLine(l)
            if c.say and l.text == c.say.text then has = true end
        end
        if say and not has then lines[#lines + 1] = say end
        for _, l in ipairs(all) do lines[#lines + 1] = l end
    else
        -- (the line said comes first: what followed is told after it)
        if say then lines[#lines + 1] = say end
        for _, l in ipairs(c.f or {}) do lines[#lines + 1] = l end
    end
    -- (the author 5 Dec) a person: what the Companions book knows of them, read
    -- now (a companion's page, or only the meeting for someone met)
    local glance = slip and c.person and ns.PersonGlance and ns.PersonGlance(c.person) or nil
    if glance then
        for _, l in ipairs(glance.lines) do
            if #lines < 8 then lines[#lines + 1] = "|cff" .. TL.MUTED .. l .. "|r" end
        end
    elseif (not full) and isPerson and #lines == 0 then
        lines[#lines + 1] = "Met that night."
    end
    if type(c.road) == "table" and #c.road > 0 then
        lines[#lines + 1] = "|cff" .. TL.EMBER .. "His road with you:|r"
        -- (one short line a book: when, which book, how strong then; the
        -- whole road is on hover in the Journal, the card has six lines)
        for _, r in ipairs(c.road) do
            local book = tostring(r.book or ""):gsub("%.$", "")
            lines[#lines + 1] = "|cff" .. TL.MUTED .. (r.when or "") .. ":|r " .. book
                .. (r.lv and (" |cff" .. TL.EMBER .. "(" .. r.lv .. ")|r") or "")
        end
        if c.roadEnd and #lines < 6 then lines[#lines + 1] = "|cff" .. TL.MUTED .. c.roadEnd .. "|r" end
    end
    if slip then return TL.ShowPersonSlip(key, c.t, lines, nil, view) end
    if TL.spread then
        -- (no card at the foot: an item shows its own look beside the page)
        if c.link then UI.ItemTip(view, "ANCHOR_RIGHT", c.link) end
        return
    end
    TL.cardHint:Hide()
    TL.cardTitle:SetText("|cff" .. TL.RED .. (c.t or "") .. "|r")
    TL.cardText:SetText(table.concat(lines, "\n"))
    TL.cardTitle:Show()
    TL.cardText:Show()
    TL.FitCard()
    if c.link then
        -- (an item's own look, as from a bag, beside the card; never the
        -- comparison with what you wear)
        UI.ItemTip(cardBox, "ANCHOR_RIGHT", c.link)
    end
end
function TL.ShowCardTip(key)
    local c = TL.tale and TL.tale.cards and TL.tale.cards[key]
    if not c then return end
    local isPerson = c.kind == "person" or c.person ~= nil
    if isPerson or not TL.HasCardData(c) then return end
    -- (1.3 polish) several dings in one block: the shared moment once, then
    -- each one under their own head (Tale.SplitShared)
    if type(c.blocks) == "table" and TL.BlockLines then
        local bl = TL.BlockLines(c.blocks)
        if #bl > 0 then return TL.ShowPersonSlip(key, c.t or "", bl, "", view) end
    end
    local lines = {}
    local say = SayLine(c.say)
    if say then lines[#lines + 1] = say end
    -- (on the spread the slip is the whole card: every line of an exchange;
    -- a lord's card holds its look and the fight's facts, up to six)
    local most = TL.spread and 12 or (c.kind == "boss" and 6 or 4)
    for _, l in ipairs(c.all or {}) do
        if #lines >= most then break end
        if not (c.say and l.text == c.say.text) then lines[#lines + 1] = SayLine(l) end
    end
    for _, l in ipairs(c.f or {}) do
        if #lines >= most then break end
        lines[#lines + 1] = l
    end
    if #lines == 0 and type(c.road) == "table" and c.road[1] then
        local r = c.road[1]
        lines[1] = "|cff" .. TL.MUTED .. (r.when or "") .. ":|r " .. tostring(r.book or ""):gsub("%.$", "")
    end
    if #lines == 0 then return end
    -- (kept on the left page, so it never covers the map)
    TL.ShowPersonSlip(key, c.t or "", lines, "", view)
end
function TL.ClearCard()
    TL.cardKey = nil
    TL.cardTitle:Hide()
    TL.cardText:Hide()
    TL.cardHint:Show()
    TL.SizeCard(0)
end
-- The card at grow px taller than its own room (0: its own size)
function TL.SizeCard(grow)
    grow = math.max(0, math.floor((grow or 0) + 0.5))
    if grow == TL.cardGrow then return end
    TL.cardGrow = grow
    cardBox:ClearAllPoints()
    cardBox:SetPoint("TOPLEFT", view, "BOTTOMLEFT", PAD, grow - 8)
    cardBox:SetSize(L.w, L.card + grow)
    TL.ScrollTo(N(scroll:GetVerticalScroll()))
end
-- The card's text in the size that holds it (smaller first), and the card
-- as tall as its rows need, never more than CARD_ROWS rows
TL.CARD_MAX_GROW = 120
function TL.FitCard()
    local room = L.card - 14 - N(TL.cardTitle:GetStringHeight(), 18) - 3 - 8
    local need
    for _, size in ipairs(TL.CARD_SIZES) do
        Font(TL.cardText, "body", size)
        need = N(TL.cardText:GetStringHeight(), 0)
        if need <= room then break end
    end
    TL.SizeCard(math.min(TL.CARD_MAX_GROW, math.max(0, (need or 0) - room)))
end
-- The spread (a dungeon, 10 Dec) gives the card's room to the page; the
-- words' cards then show as slips beside them
-- (19 Dec) air kept at the page's foot, so the last line never sits on the
-- paper's edge
TL.FOOT_AIR = 14
local function ApplyHeights()
    viewH = (TL.spread and (VIEW_H + L.card + 8) or VIEW_H) - (TL.footRoom or 0) - TL.FOOT_AIR
    view:SetHeight(viewH)
    scroll:SetHeight(viewH)
end
function TL.SetSpread(on)
    on = on and true or false
    TL.spread = on
    if on then TL.SizeCard(0) end
    ApplyHeights()
    cardBox:SetShown(not on)
end
-- (1.4) h px kept free at the page's foot (0: none); the page and its card
-- end higher, the scroll keeps its place and the fold is measured again
function TL.SetFootRoom(h)
    h = math.max(0, math.floor((h or 0) + 0.5))
    if h == TL.footRoom then return end
    TL.footRoom = h
    ApplyHeights()
    local at = N(scroll:GetVerticalScroll())
    TL.ScrollTo(at)
    if TL.tale and TL.layout == "folio" then
        if TL.SeeFold then TL.SeeFold(N(scroll:GetVerticalScroll()), ViewH()) end
        if TL.SeeLeft then TL.SeeLeft() end
    end
end
cardBox:EnableMouse(true)
cardBox:SetScript("OnLeave", function() UI.HideItemTip() end)

-- ---------------------------------------------------------
-- Reading: the mouse on a scene, or read along
-- ---------------------------------------------------------
-- Marks scene i on the page and tells the other pieces it is the one
-- being read ("scene": the drawer's map walks there and its slips show,
-- the page's footer follows). Same scene again: nothing, unless `now`.
function TL.Show(i, now)
    local sc = TL.scenes and TL.scenes[i]
    if not sc then return end
    local changed = TL.at ~= i
    TL.at = i
    local W, mode = TL.WASH, TL.HighlightMode()
    TL.mark:ClearAllPoints()
    TL.mark:SetPoint("TOPLEFT", body, "TOPLEFT", PAD - W.padX, -(sc.top - W.padY))
    TL.mark:SetPoint("BOTTOMRIGHT", body, "TOPLEFT", PAD + L.w + W.padX, -(sc.bottom + W.padY))
    TL.mark:SetAlpha(TL.washArt == "scene-wash" and W.alpha or 1)
    TL.mark:SetShown(mode == "WASH")
    TL.bar:ClearAllPoints()
    TL.bar:SetPoint("TOPLEFT", body, "TOPLEFT", PAD - 6, -sc.top)
    TL.bar:SetPoint("BOTTOMLEFT", body, "TOPLEFT", PAD - 6, -sc.bottom)
    TL.bar:SetShown(mode == "BAR")
    -- keep it in view while reading along
    -- (and when the other page asks for it: the ribbon's hover)
    if TL.playing or TL.reveal then
        local at = N(scroll:GetVerticalScroll())
        if sc.top < at or sc.bottom > at + ViewH() then TL.ScrollTo(sc.top) end
    end
    if not changed and not now then return end
    TL.Fire("scene", i, now)
end

function TL.SceneSecs(i)
    local sc = TL.tale and TL.tale.scenes[i]
    local words = sc and select(2, Plain(sc.text or ""):gsub("%S+", "")) or 0
    return math.max(TL.SCENE_SECS[1], math.min(TL.SCENE_SECS[2], 4 + words * 0.12))
end

function TL.Play(on)
    TL.playing = on and true or false
    TL.left = TL.SceneSecs(TL.at or 1)
    TL.Fire("play", TL.playing)
end
-- "Read along" asks (the drawer's link): start, or pause
function TL.TogglePlay()
    if TL.playing then TL.Play(false) return end
    if TL.tale and (TL.at or 1) >= #TL.tale.scenes then TL.Show(1) end
    TL.Play(true)
end

-- the scene under the mouse, or nil
function TL.SceneAtCursor()
    if not body:IsMouseOver() then return nil end
    local _, y = GetCursorPosition()
    local s = N(body:GetEffectiveScale(), 1)
    local top = tonumber(body:GetTop())
    if not (y and top) then return nil end
    local at = top - y / s
    for i, sc in ipairs(TL.scenes or {}) do
        if at >= sc.top and at <= sc.bottom then return i end
    end
    return nil
end

f:SetScript("OnUpdate", function(_, dt)
    if TL.pop:IsShown() and TL.pop.fromBody and not scroll:IsMouseOver() then TL.LeavePerson() end
    if not TL.tale or TL.layout ~= "folio" then return end
    dt = dt or 0
    -- (the map moves only while you read: the mouse resting on a scene
    -- takes it there, and stops a read-along)
    local i = TL.SceneAtCursor()
    if i and i ~= TL.at then
        if TL.hoverAt ~= i then TL.hoverAt, TL.hoverT = i, 0 end
        TL.hoverT = (TL.hoverT or 0) + dt
        if TL.hoverT >= TL.HOVER_SECS then
            if TL.playing then TL.Play(false) end
            TL.Show(i)
        end
        return
    end
    TL.hoverAt = nil
    if not TL.playing then return end
    TL.left = (TL.left or 0) - dt
    if TL.left > 0 then return end
    local nxt = TL.at and (TL.at + 1) or 1
    if nxt > #TL.tale.scenes then TL.Play(false) return end
    TL.Show(nxt)
    TL.left = TL.SceneSecs(nxt)
end)

-- the first scene stays marked for reading; the drawer's map waits at the door
function TL.StartReading()
    TL.ClearCard()
    TL.Play(false)
    TL.Show(1, true)
end
