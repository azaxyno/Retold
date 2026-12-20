local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE LIBRARY SHELF'S GROUPS (0.8.3): the marker that stands before each
-- group of books on a board (a place, a friend or a day, with how many
-- books: a block of wood with a paper label in a brass edge), and the
-- contents list down the left, one sheet of paper that names every group
-- and scrolls the shelf to it (a folded one opens); the first group in
-- view is marked. The groups come from ns.GroupBooks
-- (Stories/ShelfFind.lua) as plain facts; this file words them. In
-- character later: the same names, and the kind lines become "Below
-- ground", "Abroad" and so on.
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local R = UI.room
local T = UI.ROOM_THEME
local CU = T.closeup
local C = S.close

local GOLD = "|cffffd100"
local KIND_WORD = { dungeon = "Dungeon", raid = "Raid", world = "The world" }
local KIND_HEAD = { dungeon = "Dungeons", raid = "Raids", world = "Out in the world" }

local function Count(n) return n .. (n == 1 and " book" or " books") end


-- What a group's marker says: its small kind line, its name, its count
function C.GroupWords(g, mode)
    local n = #(g.items or {})
    -- (My own order keeps the place markers: its groups are runs of books
    -- from one place)
    if mode == "PLACE" or mode == "MANUAL" then
        return KIND_WORD[g.kind] or KIND_WORD.world, (g.name ~= "" and g.name or "Somewhere"), Count(n)
    elseif mode == "FRIEND" then
        if g.alone then return "", "On your own", Count(n) end
        return "With", g.name, Count(n)
    elseif mode == "DATE" then
        -- (Round B1: this week, then a month)
        return "", C.WhenName(g), Count(n)
    end
    return "", g.name or "", Count(n)
end

-- 1.4 (Build 3): a bookend in the window says its kind in a crimson
-- kicker (DUNGEON, RAID, PARTY, WORLD; COMPANION when the books stand by
-- who was there), its name upright in the book's face, its count
function C.Kicker(g, mode)
    if mode == "FRIEND" then return g.alone and "" or "Companion" end
    if mode == "DATE" then return (C.GroupWords(g, mode)) end
    if g.kind == "dungeon" then return "Dungeon" end
    if g.kind == "raid" then return "Raid" end
    local solo = false
    for _, st in ipairs(g.items or {}) do
        if ns.SoloStory and ns.SoloStory(st) then solo = true break end
    end
    return solo and "World" or "Party"
end

-- (Round B1) a When group's name: "This week", else its month, with the
-- year when it is not this year ("December", "November 2025")
function C.WhenName(g)
    if g.week then return "This week" end
    if not g.time or not date then return "Earlier" end
    local d, n = date("*t", g.time), date("*t", time())
    local month = date("%B", g.time) or "Earlier"
    if d and n and d.year ~= n.year then month = month .. " " .. d.year end
    return month
end

-- (Round B1) the words stacked on a When divider, upright, short: THIS over
-- WEEK; the month whole when it fits, else its first three letters; the
-- year under it when it is not this year. `fits(word)` says whether a word
-- fits the strip.
function C.WhenWords(g, fits)
    if g.week then return { "THIS", "WEEK" } end
    if not g.time or not date then return { "EARLIER" } end
    local month = tostring(date("%B", g.time) or ""):upper()
    if fits and not fits(month) then month = month:sub(1, 3) end
    local out = { month }
    local d, n = date("*t", g.time), date("*t", time())
    if d and n and d.year ~= n.year then out[2] = tostring(d.year) end
    return out
end

-- The heading a group stands under in the contents list
function C.GroupHead(g, mode)
    if mode == "PLACE" then return KIND_HEAD[g.kind] or KIND_HEAD.world end
    if mode == "MANUAL" then return "In your order" end
    if mode == "FRIEND" then return g.alone and "On your own" or "Friends" end
    if mode == "DATE" then return C.WhenName(g) end
    return ""
end

-- The name a group has in the contents list
function C.GroupRowName(g, mode)
    if mode == "DATE" then return C.WhenName(g) end
    if mode == "FRIEND" and g.alone then return "Just you" end
    if (mode == "PLACE" or mode == "MANUAL") and g.name == "" then return "Somewhere" end
    return g.name or ""
end

-- =========================================================
-- A group's marker on the board: a block of wood, the group's words on
-- its paper label and its count on the wood under it
-- =========================================================
local CONTACT = "Interface\\AddOns\\Retold\\Media\\Shelf\\contact.png"

local function MakeMarker()
    local m = CreateFrame("Button", nil, C.frame)
    m:SetFrameLevel(C.frame:GetFrameLevel() + 2)
    m.contact = m:CreateTexture(nil, "BACKGROUND", nil, 1)
    m.contact:SetTexture(CONTACT)
    m.shadow = m:CreateTexture(nil, "BACKGROUND")
    m.shadow:SetTexture(T.bookcase.shadow.file)
    m.shadow:SetVertexColor(0, 0, 0, 0.7)
    m.wood = m:CreateTexture(nil, "ARTWORK", nil, 1)
    C.Upright(m.wood, CU.woodTint)
    -- (lit from the right, darker toward its foot)
    m.lit = m:CreateTexture(nil, "ARTWORK", nil, 2)
    m.lit:SetColorTexture(1, 0.86, 0.63, 0.24)
    m.foot = m:CreateTexture(nil, "ARTWORK", nil, 2)
    C.Fade(m.foot, "VERTICAL", 0, 0.35)
    -- the label: paper in a thin brass edge, its own small shadow
    m.labelShade = m:CreateTexture(nil, "ARTWORK", nil, 3)
    m.labelShade:SetColorTexture(0, 0, 0, 0.45)
    m.brass = m:CreateTexture(nil, "ARTWORK", nil, 4)
    m.brass:SetColorTexture(CU.brass[1], CU.brass[2], CU.brass[3], 1)
    m.label = CreateFrame("Frame", nil, m)
    m.label:SetFrameLevel(m:GetFrameLevel() + 1)
    m.label.paper = C.Paper(m.label, false)
    m.kind = m.label:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.kind:SetTextColor(CU.red[1], CU.red[2], CU.red[3])
    m.kind:SetWordWrap(false)
    m.name = m.label:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.name:SetTextColor(CU.paperInk[1], CU.paperInk[2], CU.paperInk[3])
    m.name:SetJustifyH("CENTER")
    m.name:SetWordWrap(true)
    if m.name.SetMaxLines then m.name:SetMaxLines(2) end
    -- (the count on the wood under the label, in gold)
    m.count = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.count:SetTextColor(CU.ink[1], CU.ink[2], CU.ink[3])
    m.count:SetShadowColor(0, 0, 0, 0.9)
    m.count:SetShadowOffset(1, -1)
    m.count:SetWordWrap(false)
    -- "FOLD" on the board's face under an open place's marker
    m.act = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.act:SetTextColor(CU.ink[1], CU.ink[2], CU.ink[3])
    m.act:SetShadowColor(0, 0, 0, 0.9)
    m.act:SetShadowOffset(1, -1)
    m.actLine = m:CreateTexture(nil, "OVERLAY")
    m.actLine:SetTexture(UI.SOLID_TEX)
    m.actLine:SetVertexColor(CU.ink[1], CU.ink[2], CU.ink[3], 0.9)
    m.actLine:SetHeight(1)
    m.actLine:SetPoint("TOPLEFT", m.act, "BOTTOMLEFT", 0, -1)
    m.actLine:SetPoint("TOPRIGHT", m.act, "BOTTOMRIGHT", 0, -1)
    -- (a short glow on the label: the place a list click went to)
    m.glow = m.label:CreateTexture(nil, "OVERLAY", nil, 7)
    m.glow:SetAllPoints(m.label)
    m.glow:SetColorTexture(1, 0.86, 0.55, 1)
    if m.glow.SetBlendMode then m.glow:SetBlendMode("ADD") end
    m.glow:SetAlpha(0)
    if m.glow.CreateAnimationGroup then
        pcall(function()
            local ag = m.glow:CreateAnimationGroup()
            local a1 = ag:CreateAnimation("Alpha")
            a1:SetFromAlpha(0) a1:SetToAlpha(0.45) a1:SetDuration(0.18) a1:SetOrder(1)
            local a2 = ag:CreateAnimation("Alpha")
            a2:SetFromAlpha(0.45) a2:SetToAlpha(0) a2:SetDuration(0.7) a2:SetOrder(2)
            ag:SetScript("OnFinished", function() m.glow:SetAlpha(0) end)
            m.glowAnim = ag
            ns.WatchAnim(ag, "library place marker glows")
        end)
    end
    m.tipAnchor = "ANCHOR_RIGHT"
    m:SetScript("OnEnter", function(self)
        if self.words then UI.Tooltip(self, GOLD .. self.words[2] .. "|r") end
    end)
    m:SetScript("OnLeave", function() UI.HideTooltip() end)
    -- (a click opens a folded place or folds the open one; on any other
    -- marker it only lets go of the search line)
    m:SetScript("OnClick", function(self)
        UI.HideTooltip()
        if not C.Toggle(self.group) then C.LetGo() end
    end)
    return m
end

-- The marker of the place `key` in view glows a moment
function C.GlowMarker(key)
    for _, m in ipairs(C.markers) do
        if m:IsShown() and m.group and m.group.key == key then
            if m.glowAnim then m.glowAnim:Stop() m.glowAnim:Play() end
            return true
        end
    end
    return false
end

function C.HideMarkers()
    for _, m in ipairs(C.markers) do m:Hide() end
    for _, w in ipairs(C.whens or {}) do w:Hide() end
end

-- How many lines `text` takes in `fs` at its face, `width` wide (99: a
-- word alone is too wide)
local function Lines(fs, text, width)
    local lines, cur = 1, ""
    for word in text:gmatch("%S+") do
        local try = (cur == "") and word or (cur .. " " .. word)
        if S.TextWidth(fs, try) <= width then
            cur = try
        else
            if cur ~= "" then lines = lines + 1 end
            cur = word
            if S.TextWidth(fs, word) > width then return 99 end
        end
    end
    return lines
end

-- Stands the `i`th marker in view on its cell of board `r`
function C.PlaceMarker(i, cell, r, M)
    -- (Round B1) under When, a slim upright divider (UI_ShelfStack.lua)
    if cell.slim and C.PlaceWhen then
        if C.markers[i] then C.markers[i]:Hide() end
        return C.PlaceWhen(i, cell, r, M)
    end
    local m = C.markers[i] or MakeMarker()
    C.markers[i] = m
    local g, mode, u = cell.marker, C.mode, M.u
    local mw, mh = cell.w, M.mh
    local by = C.BoardY(M, r)
    m.group = g
    m:SetSize(mw, mh + M.boardH)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", C.frame, "TOPLEFT", cell.x, -(by - mh))
    m.wood:ClearAllPoints()
    m.wood:SetPoint("TOPLEFT", m, "TOPLEFT", 0, 0)
    m.wood:SetSize(mw, mh)
    m.lit:ClearAllPoints()
    m.lit:SetPoint("TOPRIGHT", m.wood, "TOPRIGHT", 0, -2 * u)
    m.lit:SetPoint("BOTTOMRIGHT", m.wood, "BOTTOMRIGHT", 0, 0)
    m.lit:SetWidth(math.max(1, 1.2 * u))
    m.foot:ClearAllPoints()
    m.foot:SetPoint("BOTTOMLEFT", m.wood, "BOTTOMLEFT", 0, 0)
    m.foot:SetPoint("BOTTOMRIGHT", m.wood, "BOTTOMRIGHT", 0, 0)
    m.foot:SetHeight(mh * 0.3)
    m.shadow:ClearAllPoints()
    m.shadow:SetPoint("TOPLEFT", m.wood, "TOPLEFT", -mw * 0.22, -mh * 0.06)
    m.shadow:SetPoint("BOTTOMRIGHT", m.wood, "BOTTOMRIGHT", -mw * 0.04, 0)
    m.contact:ClearAllPoints()
    m.contact:SetSize(mw * 1.08, math.max(4, 9 * u))
    m.contact:SetPoint("CENTER", m.wood, "BOTTOM", 0, 1)
    -- the label on the upper two thirds
    local lx, ly0, ly1 = 7 * u, 9 * u, mh * 0.66
    local edge = math.max(2, 3 * u)
    m.label:ClearAllPoints()
    m.label:SetPoint("TOPLEFT", m, "TOPLEFT", lx, -ly0)
    m.label:SetPoint("BOTTOMRIGHT", m, "TOPRIGHT", -lx, -ly1)
    m.label.paper:Fit(math.max(2, 3 * u))
    m.brass:ClearAllPoints()
    m.brass:SetPoint("TOPLEFT", m.label, "TOPLEFT", -edge, edge)
    m.brass:SetPoint("BOTTOMRIGHT", m.label, "BOTTOMRIGHT", edge, -edge)
    m.labelShade:ClearAllPoints()
    m.labelShade:SetPoint("TOPLEFT", m.brass, "TOPLEFT", -1.5 * u, -1.5 * u)
    m.labelShade:SetPoint("BOTTOMRIGHT", m.brass, "BOTTOMRIGHT", -1 * u, -2 * u)
    local kind, name, count = C.GroupWords(g, mode)
    if C.in14 then kind = C.Kicker(g, mode) end
    m.words, m.cont = { kind, name, count }, false
    local n = #(g.items or {})
    m.tip = (cell.fold == "folded" and "|cff8f9ba8Click to show every book of it.|r")
        or (cell.fold == "open" and "|cff8f9ba8Click to fold it again.|r")
        or (mode == "PLACE" and "|cff8f9ba8The list on the left goes to any place.|r")
        or (mode == "FRIEND" and "|cff8f9ba8A book with more friends stands under each of them.|r")
        or (mode == "MANUAL" and "|cff8f9ba8Drag a book to give it another place on the shelf.|r") or nil
    local inner = mw - 2 * lx - 8 * u
    local ks = C.in14 and C.Pt(12, u, 12) or C.Pt(CU.sizes.kind, u, 6)
    UI.BookFont(m.kind, "label", ks)
    local kindText = kind:upper()
    m.kind:SetText(kindText)
    m.kind:SetShown(kind ~= "")
    -- (a long kind line, a weekday's date, gets smaller until it fits)
    while ks > (C.in14 and 10 or 6) and S.TextWidth(m.kind, kindText) > inner do
        ks = ks - 1
        UI.BookFont(m.kind, "label", ks)
    end
    -- the name in capitals, two lines at most, smaller until it fits:
    -- never cut
    local caps = C.in14 and name or name:upper()
    local nameFace = C.in14 and "strong" or "label"
    m.name:SetWidth(inner + 2 * u)
    local big, small = C.Pt(CU.sizes.name[1], u, 7), C.Pt(CU.sizes.name[2], u, 6)
    if C.in14 then big, small = C.Pt(CU.sizes.name[1] + 2, u, 12), 12 end
    local size, lines = big, 1
    for sz = big, math.min(small, 6), -1 do
        UI.BookFont(m.name, nameFace, sz)
        size, lines = sz, Lines(m.name, caps, inner)
        if lines <= 2 then break end
    end
    lines = math.min(lines, 2)
    m.name:SetText(caps)
    m.nameSize = size
    local kh = kind ~= "" and (ks + 4 * u) or 0
    local free = (ly1 - ly0) - kh - lines * (size + 2)
    m.kind:ClearAllPoints()
    m.kind:SetPoint("TOP", m.label, "TOP", 0, -math.max(2, 4 * u))
    m.name:ClearAllPoints()
    m.name:SetPoint("TOP", m.label, "TOP", 0, -(kh + math.max(1, free / 2)))
    m.name:SetHeight(lines * (size + 2) + 2)
    UI.BookFont(m.count, C.in14 and "body" or "italic", C.Pt(CU.sizes.count, u, C.in14 and 12 or 9))
    C.markerFace = nameFace
    m.count:SetText(count)
    m.count:ClearAllPoints()
    m.count:SetPoint("CENTER", m, "TOP", 0, -mh * 0.83)
    local act = cell.fold == "open" and "FOLD" or nil
    UI.BookFont(m.act, "label", C.Pt(CU.sizes.act, u, 7))
    m.act:SetText(act or "")
    m.act:ClearAllPoints()
    m.act:SetPoint("CENTER", m, "BOTTOM", 0, M.boardH / 2 + 1)
    m.act:SetShown(act ~= nil)
    m.actLine:SetShown(act ~= nil)
    m.fold = cell.fold
    m.label:Show()
    m:Show()
end

-- =========================================================
-- The contents list: one sheet of paper
-- =========================================================
do
    local f = C.frame
    local ix = CreateFrame("Frame", nil, f)
    ix:SetFrameLevel(f:GetFrameLevel() + 3)
    ix.paper = C.Paper(ix, true)
    ix:Hide()
    ix.heads = {}
    ix.top = 0
    -- the mouse wheel scrolls a long list (and not the boards)
    if ix.EnableMouseWheel then
        ix:EnableMouseWheel(true)
        ix:SetScript("OnMouseWheel", function(_, delta)
            local most = math.max(0, (ix.lines or 0) - (ix.fits or 0))
            local to = math.max(0, math.min(most, (ix.top or 0) - (delta or 0) * 2))
            if to ~= ix.top then
                ix.top = to
                ix.scrolled = true
                C.LayoutIndex(C.Size())
            end
        end)
    end
    C.index = ix
    ns.WatchFrame(ix, "shelf contents list")
end

local function Row(i)
    local ix = C.index
    local b = C.rows[i]
    if b then return b end
    b = CreateFrame("Button", nil, ix)
    b.here = b:CreateTexture(nil, "BACKGROUND", nil, 2)
    b.here:SetAllPoints(b)
    b.here:SetTexture(UI.SOLID_TEX)
    b.here:SetVertexColor(CU.here[1], CU.here[2], CU.here[3], 0.9)
    b.rule = b:CreateTexture(nil, "BACKGROUND", nil, 3)
    b.rule:SetTexture(UI.SOLID_TEX)
    b.rule:SetVertexColor(CU.rule[1], CU.rule[2], CU.rule[3], 0.9)
    b.rule:SetHeight(1)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.name:SetTextColor(CU.paperInk[1], CU.paperInk[2], CU.paperInk[3])
    b.count = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.count:SetTextColor(CU.paperDim[1], CU.paperDim[2], CU.paperDim[3])
    b:SetScript("OnClick", function(self) C.ShowGroup(self.group) end)
    b:SetScript("OnEnter", function(self)
        self.name:SetTextColor(CU.red[1], CU.red[2], CU.red[3])
        if self.full then UI.Tooltip(self, GOLD .. self.full .. "|r", self.countText) end
    end)
    b:SetScript("OnLeave", function(self)
        self.name:SetTextColor(CU.paperInk[1], CU.paperInk[2], CU.paperInk[3])
        UI.HideTooltip()
    end)
    C.rows[i] = b
    return b
end

local function Head(i)
    local ix = C.index
    local h = ix.heads[i]
    if h then return h end
    h = ix:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetTextColor(CU.red[1], CU.red[2], CU.red[3])
    h:SetJustifyH("LEFT")
    h:SetWordWrap(false)
    ix.heads[i] = h
    return h
end

-- Lays the contents list out for the groups of C.Refresh
function C.LayoutIndex(W, H, u)
    local ix = C.index
    for _, b in ipairs(C.rows) do b:Hide() end
    for _, h in ipairs(ix.heads) do h:Hide() end
    if not C.indexShown then
        ix:Hide()
        return
    end
    u = u or C.Unit()
    -- (the sheet ends a little before the first board's books start)
    local share, indexW = C.IndexShare()
    local width = indexW * u
    local left = math.max(4 * u, (CU.post + share) * W - 10 * u - width)
    local top = CU.top * H + 8 * u
    local height = (1 - CU.top - CU.foot) * H - 18 * u
    ix:ClearAllPoints()
    ix:SetPoint("TOPLEFT", C.frame, "TOPLEFT", left, -top)
    ix:SetSize(width, height)
    ix.paper:Fit(math.max(6, 14 * u), math.max(3, 6 * u))
    local inX = 8 * u
    ix:Show()

    -- the lines: a heading when it changes, then a row per group
    local mode = C.mode
    local lines = {}
    local lastHead
    for _, g in ipairs(C.groups or {}) do
        local head = C.GroupHead(g, mode)
        if head ~= lastHead then
            lines[#lines + 1] = { head = head }
            lastHead = head
        end
        lines[#lines + 1] = { group = g }
    end
    local big, small = C.Pt(CU.sizes.index[1], u, 11), C.Pt(CU.sizes.index[2], u, 10)
    local hs = C.Pt(CU.sizes.head, u, 8)
    local rowH = math.max(big + 6, CU.sizes.row * u)
    local fits = math.max(CU.minIndexRows or 6, math.floor((height - 2 * inX - 4 * u) / rowH))
    ix.lines, ix.fits = #lines, fits
    -- the first group in view stays in the list's view (unless the list
    -- was scrolled by hand since the boards moved)
    local key = tostring(C.page) .. "|" .. tostring(C.here and C.here.key)
    if C.indexAt ~= key then
        C.indexAt = key
        ix.scrolled = false
    end
    if not ix.scrolled then
        for li, line in ipairs(lines) do
            if line.group and line.group == C.here then
                if li - 1 < ix.top or li > ix.top + fits then ix.top = math.max(0, li - 2) end
                break
            end
        end
    end
    ix.top = math.max(0, math.min(ix.top or 0, math.max(0, #lines - fits)))
    local y = -inX
    local nRow, nHead = 0, 0
    for li = ix.top + 1, math.min(#lines, ix.top + fits) do
        local line = lines[li]
        if line.head then
            nHead = nHead + 1
            local h = Head(nHead)
            -- (a long heading steps down until it lies inside the paper)
            local caps = line.head:upper()
            h:SetText((S.FitLine(h, caps, width - 2 * inX - 16 * u, hs, math.max(7, hs - 3), "label")))
            h:ClearAllPoints()
            h:SetPoint("BOTTOMLEFT", ix, "TOPLEFT", inX + 8 * u, y - rowH + 7 * u)
            h:Show()
        else
            nRow = nRow + 1
            local b = Row(nRow)
            local g = line.group
            b.group = g
            b:SetSize(width - 2 * inX, rowH - 3 * u)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", ix, "TOPLEFT", inX, y)
            b.rule:ClearAllPoints()
            b.rule:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 6 * u, -1)
            b.rule:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", -6 * u, -1)
            UI.BookFont(b.count, "body", big)
            local n = #(g.items or {})
            b.count:SetText(tostring(n))
            b.count:ClearAllPoints()
            b.count:SetPoint("RIGHT", b, "RIGHT", -8 * u, 0)
            -- (a long name steps down a size; it is cut only when even
            -- the smallest type cannot hold it)
            local full = C.GroupRowName(g, mode)
            local room = width - 2 * inX - 30 * u - S.TextWidth(b.count, tostring(n))
            local shown, size = S.FitLine(b.name, full, room, big, big, "body")
            if shown ~= full then shown, size = S.FitLine(b.name, full, room, small, math.max(9, small - 2), "body") end
            b.name:SetText(shown)
            b.name:ClearAllPoints()
            b.name:SetPoint("LEFT", b, "LEFT", 8 * u, 0)
            b.full, b.countText, b.nameSize = full, Count(n), size
            b.here:SetShown(C.here == g)
            b:Show()
        end
        y = y - rowH
    end
end
