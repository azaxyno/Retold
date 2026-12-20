local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WALNUT BOOKCASE'S DEPTH, WHEN DIVIDERS AND STACKS (1.4, Round B1).
-- Only in the window (C.in14); the old study's Library keeps its own look.
--  * depth: a soft shade under each upper board's lip, fading downwards
--    (the contact shadow under each book's foot is the tile's own,
--    UI_ShelfBooks.lua);
--  * When: before each week or month a slim upright strip of parchment in
--    a brass edge, its words stacked short and upright ("THIS" over
--    "WEEK", "DEC"), taking no book place;
--  * Where and Who was there: a place or a friend with three books or more
--    stands as ONE stack, the newest book's cover on top, one or two
--    straight book edges peeking up and right behind it, and a small
--    badge "3 books"; its bookend stays in front. A click opens the group
--    (C.Toggle). My own order and When never stack.
-- In character later: the badge's count and the month's name are the only
-- words here, and they read the same.
-- =========================================================
local S = UI.shelf
local T = UI.ROOM_THEME
local CU = T.closeup
local C = S.close
local B = UI.storyBook

C.whens = C.whens or {}

-- ---------------------------------------------------------
-- Depth: the shade under each upper board's lip
-- ---------------------------------------------------------
C.lips = {}
function C.LayDepth(M)
    local f = C.frame
    local WN = CU.win
    for r = 1, CU.rows do
        local tex = C.lips[r]
        if not tex then
            tex = f:CreateTexture(nil, "BACKGROUND", nil, 6)
            C.Fade(tex, "VERTICAL", WN.lip, 0)
            C.lips[r] = tex
        end
        if C.in14 then
            -- (the top rail is the first row's upper board)
            local y0 = r == 1 and M.top or (C.BoardY(M, r - 1) + M.boardH)
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", f, "TOPLEFT", M.post, -y0)
            tex:SetPoint("TOPRIGHT", f, "TOPRIGHT", -M.post, -y0)
            tex:SetHeight(math.max(4, WN.lipH * M.rowH))
            tex:Show()
        else
            tex:Hide()
        end
    end
    C.lipsShown = C.in14 and CU.rows or 0
end

-- ---------------------------------------------------------
-- When: the slim divider
-- ---------------------------------------------------------
-- A probe to measure words at the label face
local probe = UI.BookText(C.frame, "OVERLAY", "label", 12)
probe:Hide()
local function WordW(word, size)
    UI.BookFont(probe, "label", size)
    probe:SetText(word)
    local get = probe.GetUnboundedStringWidth or probe.GetStringWidth
    local ok, w = pcall(get, probe)
    return (ok and tonumber(w)) or (#word * size * 0.62)
end
C.WhenWordW = WordW

-- The strip's width in pixels at step `u`: about 40 to 44 units, wide
-- enough for the widest short label at the 12-unit floor with its air
-- each side, never more than a third of a book's slot
function C.WhenWidth(M)
    local WH, u = CU.win.when, M.u
    local size = C.Pt(12, u, 12)
    local need = 0
    for _, word in ipairs({ "THIS", "WEEK", "DEC", "NOV", "MAY", "2025" }) do
        need = math.max(need, WordW(word, size))
    end
    local w = math.max(WH.w * u, need + 2 * WH.air * math.max(1, u))
    return math.min(w, M.slot / 3 - 1), size
end

-- Under When every marker of the window is a slim divider
function C.MarkSlim(boards, mode, M)
    M.when = nil
    if mode ~= "DATE" then return end
    M.when, M.whenSize = C.WhenWidth(M)
    for _, b in ipairs(boards) do
        for _, cell in ipairs(b.cells) do
            if cell.marker then cell.slim = true end
        end
    end
end

local function MakeWhen()
    local w = CreateFrame("Button", nil, C.frame)
    w:SetFrameLevel(C.frame:GetFrameLevel() + 2)
    w.shadow = w:CreateTexture(nil, "BACKGROUND")
    w.shadow:SetTexture(T.bookcase.shadow.file)
    w.shadow:SetVertexColor(0, 0, 0, 0.6)
    w.brass = w:CreateTexture(nil, "BORDER")
    w.brass:SetColorTexture(CU.brass[1], CU.brass[2], CU.brass[3], 1)
    w.strip = CreateFrame("Frame", nil, w)
    w.strip.paper = C.Paper(w.strip, false)
    w.words = {}
    w:SetScript("OnClick", function() C.LetGo() end)
    return w
end

-- Stands the `i`th When divider on its cell of board `r`
function C.PlaceWhen(i, cell, r, M)
    local w = C.whens[i] or MakeWhen()
    C.whens[i] = w
    local g, u = cell.marker, M.u
    local WH = CU.win.when
    local sw, sh = cell.w, M.mh
    local by = C.BoardY(M, r)
    w.group = g
    w:SetSize(sw, sh)
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT", C.frame, "TOPLEFT", cell.x, -(by - sh))
    local edge = math.max(1, 1.5 * u)
    w.brass:ClearAllPoints()
    w.brass:SetAllPoints(w)
    w.strip:ClearAllPoints()
    w.strip:SetPoint("TOPLEFT", w, "TOPLEFT", edge, -edge)
    w.strip:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -edge, edge)
    w.strip.paper:Fit(math.max(2, 2 * u))
    w.shadow:ClearAllPoints()
    w.shadow:SetPoint("TOPLEFT", w, "TOPLEFT", -sw * 0.30, -sh * 0.04)
    w.shadow:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -sw * 0.05, 0)
    local size = M.whenSize or C.Pt(12, u, 12)
    local room = sw - 2 * WH.air * math.max(1, u)
    local words = C.WhenWords(g, function(word) return WordW(word, size) <= room end)
    local top = WH.pad * math.max(1, u)
    local widest = 0
    for k = 1, math.max(#words, #w.words) do
        local fs = w.words[k]
        if not fs and words[k] then
            fs = UI.BookText(w.strip, "OVERLAY", "label", 12)
            fs:SetJustifyH("CENTER")
            fs:SetWordWrap(false)
            w.words[k] = fs
        end
        if fs then
            if words[k] then
                UI.BookFont(fs, "label", size)
                fs:SetTextColor(CU.paperInk[1], CU.paperInk[2], CU.paperInk[3])
                fs:SetText(words[k])
                widest = math.max(widest, WordW(words[k], size))
                fs:ClearAllPoints()
                fs:SetPoint("TOP", w.strip, "TOP", 0, -(top + (k - 1) * (size + 3)))
                fs:Show()
            else
                fs:Hide()
            end
        end
    end
    w.label, w.labelW, w.size = table.concat(words, " "), widest, size
    C.whenSeen = { w = sw, units = sw / math.max(0.01, u), widest = widest, air = (sw - widest) / 2, label = w.label }
    w:Show()
end

-- ---------------------------------------------------------
-- Stacks
-- ---------------------------------------------------------
local function Darken(tex, k) tex:SetVertexColor(k, k, k, 1) end

-- Takes a tile's stack dress off (a tile is reused for a plain book)
function C.Unstack(t)
    t.stackGroup = nil
    for _, e in ipairs(t.edges or {}) do e:Hide() if e.lit then e.lit:Hide() end end
    if t.badge then t.badge:Hide() end
end

local function Badge(t)
    if t.badge then return t.badge end
    local b = CreateFrame("Frame", nil, t)
    b:SetFrameLevel(t.art:GetFrameLevel() + 4)
    b.paper = C.Paper(b, true)
    b.fs = UI.BookText(b, "OVERLAY", "body", 12)
    b.fs:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.fs:SetWordWrap(false)
    t.badge = b
    return b
end

-- Stands the stack of a folded group as the `i`th tile: the newest book's
-- cover (C.PlaceBook), the edges of the next books behind it and the badge
function C.PlaceStack(i, cell, r, M, what, facts, mode, why)
    local g = cell.pile
    local items = cell.items or g.items or {}
    local top = items[1]
    if not top then return nil end
    local fit = C.PlaceBook(i, { item = top, group = g, at = cell.at, x = cell.x, w = cell.w }, r, M, what,
        (facts and facts[top]) or ns.BookFacts(top), mode, why)
    local t = C.tiles[i]
    if not t then return fit end
    local SK, u = CU.win.stack, M.u
    local cw, ch = M.cw, M.ch
    t.stackGroup = g
    -- the edges: the next books' leather, darker, up and a little right,
    -- never above the air the row leaves over the books
    t.edges = t.edges or {}
    local free = math.max(0, (M.capGap or 0) - M.boardH)
    local n = math.min(SK.edges, #items - 1)
    local dy = math.min(SK.up * ch, free * 0.8 / math.max(1, n))
    local dx = SK.right * cw
    local x0 = (cell.w - cw) / 2
    for k = 1, SK.edges do
        local e = t.edges[k]
        if not e then
            e = t:CreateTexture(nil, "BORDER", nil, 2 - k)
            e.lit = t:CreateTexture(nil, "BORDER", nil, 3 - k)
            e.lit:SetColorTexture(1, 0.89, 0.67, 0.30)
            t.edges[k] = e
        end
        local st = items[k + 1]
        if st and k <= n then
            local cover = UI.BookCover(B.SpineOf(st).color)
            e:SetTexture(UI.BookArt(cover.plain or cover.file))
            e:SetTexCoord(0, 1, 0, 1)
            Darken(e, 0.62 - 0.12 * k)
            e:ClearAllPoints()
            e:SetSize(cw, ch)
            e:SetPoint("BOTTOMLEFT", t, "TOPLEFT", x0 + k * dx, -ch + k * dy)
            e:Show()
            e.lit:ClearAllPoints()
            e.lit:SetPoint("TOPLEFT", e, "TOPLEFT", 0, 0)
            e.lit:SetPoint("TOPRIGHT", e, "TOPRIGHT", 0, 0)
            e.lit:SetHeight(math.max(1, u))
            e.lit:Show()
        else
            e:Hide()
            e.lit:Hide()
        end
    end
    t.edgesShown = n
    -- the badge, straight, at the cover's bottom right corner
    local b = Badge(t)
    UI.BookFont(b.fs, "body", C.Pt(SK.badge, u, 12))
    b.fs:SetTextColor(CU.paperInk[1], CU.paperInk[2], CU.paperInk[3])
    local words = #items .. " books"
    b.fs:SetText(words)
    local get = b.fs.GetUnboundedStringWidth or b.fs.GetStringWidth
    local ok, tw = pcall(get, b.fs)
    tw = (ok and tonumber(tw)) or (#words * 6)
    b:SetSize(tw + 10 * math.max(1, u), C.Pt(SK.badge, u, 12) + 6 * math.max(1, u))
    b.paper:Fit(math.max(2, 2 * u), math.max(2, 2 * u))
    b:ClearAllPoints()
    b:SetPoint("BOTTOMRIGHT", t, "TOPLEFT", x0 + cw - 3 * u, -ch + 4 * u)
    b:Show()
    t.badgeText = words
    -- an unread book anywhere in the stack puts the NEW TALE ribbon on it
    local unread = false
    for _, st in ipairs(items) do if C.unread and C.unread[st.id] then unread = true break end end
    t.unread:SetShown(unread)
    t.stackUnread = unread
    return fit
end

-- The slip over a stack: its place or friend and how many books (the
-- group's own name, no sentence)
function C.StackSlip(t)
    local g = t.stackGroup
    if not g then return end
    local _, name, count = C.GroupWords(g, C.mode)
    UI.Tooltip(t, "|cff781717" .. tostring(name or "") .. "|r", "|cff4e392b" .. tostring(count or "") .. "|r")
end

-- What the window shows now, for the self-check: stacks in view, titles
-- on leather drawn whole and cut, the When divider's width
function C.StackFacts()
    local stacks, whole, cut, bare = 0, 0, 0, 0
    for _, t in ipairs(C.tiles or {}) do
        if t:IsShown() and t.st then
            if t.stackGroup then stacks = stacks + 1 end
            if t.plain then
                if (t.leatherText or "") == "" then bare = bare + 1
                elseif t.leatherWhole then whole = whole + 1
                else cut = cut + 1 end
            end
        end
    end
    local wh = C.M and C.M.when
    return { stacks = stacks, whole = whole, cut = cut, bare = bare,
        when = wh and math.floor(wh / math.max(0.01, C.M.u) + 0.5) or nil,
        whenAir = C.whenSeen and math.floor((C.whenSeen.air or 0) + 0.5) or nil,
        lips = C.lipsShown or 0 }
end
