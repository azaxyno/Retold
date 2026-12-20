local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE LIBRARY SHELF UP CLOSE (0.8.2; 0.8.3: the author's approved picture of
-- 3 Dec): the books of a shelf standing cover out on two boards, three
-- to a board, every book the same size and each the open book's own
-- front cover made small (UI_CoverFace.lua). It opens from the bookcase
-- in the room (its wood, its crest or a shelf's parchment tag) and
-- closes with Escape, a click on the wood or the brass x.
--
-- The books stand in groups, each after its marker (a place, a friend or
-- a day: "Arrange by", the `shelfSort` setting); two small groups share
-- a board with a slim upright between them. A group with more than three
-- books is folded: its two newest and a pile of the rest lying flat; a
-- click on the pile (or the marker, or its line in the list) opens it
-- over as many boards as it needs and pushes the rest down. More boards
-- than fit are scrolled (the mouse wheel, the brass bar on the right).
--
-- This file: the frame and its woodwork, what stands on which board
-- (C.Arrange) and the drawing of the boards in view (C.Refresh).
-- UI_ShelfBooks.lua: a book, a pile, the upright, drag and drop.
-- UI_ShelfIndex.lua: the markers and the contents list on the left.
-- UI_ShelfRail.lua: the tabs, the search line, the foot rail, the bar.
-- The numbers are the theme's `closeup` (UI_StudyTheme.lua); saved data
-- changes only through the shelf functions in Stories/Shelves.lua, and
-- the groups and the search come from Stories/ShelfFind.lua.
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local R = UI.room
local T = UI.ROOM_THEME
local CU = T.closeup

local GOLD = "|cffffd100"

local C = { tiles = {}, tabs = {}, sorts = {}, shows = {}, markers = {}, rows = {}, piles = {}, dividers = {},
    page = 1, picked = {}, show = "ALL" }
S.close = C

-- =========================================================
-- The frame and its words
-- =========================================================
-- A word on a rail that is clicked (the chosen one underlined in gold)
local function Word(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.fs:SetPoint("CENTER")
    b.fs:SetShadowColor(0, 0, 0, 0.9)
    b.fs:SetShadowOffset(1, -1)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetTexture(UI.SOLID_TEX)
    b.line:SetHeight(1)
    b.line:SetPoint("TOPLEFT", b.fs, "BOTTOMLEFT", 0, -2)
    b.line:SetPoint("TOPRIGHT", b.fs, "BOTTOMRIGHT", 0, -2)
    b.line:Hide()
    b.tipAnchor = "ANCHOR_BOTTOM"
    function b:Paint(over)
        local c = (self.on or over) and CU.ink or CU.dim
        if self.plain then c = CU.label end
        self.fs:SetTextColor(c[1], c[2], c[3])
        self.line:SetVertexColor(CU.ink[1], CU.ink[2], CU.ink[3])
        self.line:SetShown((self.on or self.always) and not self.noLine and true or false)
    end
    b:SetScript("OnEnter", function(self)
        if self.plain then return end
        self:Paint(true)
        if self.tip then UI.Tooltip(self, GOLD .. self.tip .. "|r") end
    end)
    b:SetScript("OnLeave", function(self) self:Paint(false) UI.HideTooltip() end)
    b:SetScript("OnClick", onClick)
    return b
end

-- Sets a word button's text and size (in the engraver's capitals unless
-- another `face` is named); returns its width
local function SetWord(b, text, size, on, face)
    UI.BookFont(b.fs, face or "label", size)
    b.fs:SetText(text)
    b.on = on
    b:Paint(false)
    local w = S.TextWidth(b.fs, text)
    b:SetSize(w + 4, size + 10)
    return w + 4
end
C.Word, C.SetWord = Word, SetWord

-- A size of type in the room's steps, never under `least`
function C.Pt(size, u, least)
    return math.max(least or 7, math.floor(size * u + 0.5))
end

-- A shade of a colour (black unless `col`) over what lies under it, `a0`
-- to `a1` strong: left to right ("HORIZONTAL") or top to bottom
-- ("VERTICAL"); flat in between where the client takes no gradient
function C.Fade(tex, dir, a0, a1, col)
    local r, g, b = 0, 0, 0
    if col then r, g, b = col[1], col[2], col[3] end
    tex:SetColorTexture(r, g, b, 1)
    local ok = CreateColor and tex.SetGradient and pcall(function()
        if dir == "VERTICAL" then
            tex:SetGradient("VERTICAL", CreateColor(r, g, b, a1), CreateColor(r, g, b, a0))
        else
            tex:SetGradient("HORIZONTAL", CreateColor(r, g, b, a0), CreateColor(r, g, b, a1))
        end
    end)
    if ok then tex:SetAlpha(1) else tex:SetAlpha((a0 + a1) / 2) end
end

-- A sheet of paper filling `parent` (a tab, a tag, the contents list):
-- the book's own paper, a little darker toward its edges, with a soft
-- shadow falling left and down when `shadow`; never an outline.
-- p:Fit(edge, shadow) sizes the darker edge and the shadow (pixels);
-- p:Tone(k) dims it (a tab that is not the chosen one).
function C.Paper(parent, shadow)
    local p = { edges = {}, shadows = {} }
    p.tex = parent:CreateTexture(nil, "BACKGROUND", nil, 0)
    p.tex:SetAllPoints(parent)
    p.tex:SetTexture(UI.BookArt(CU.paper))
    local fades = { { "HORIZONTAL", 0.22, 0 }, { "HORIZONTAL", 0, 0.22 }, { "VERTICAL", 0.16, 0 }, { "VERTICAL", 0, 0.26 } }
    for i, fd in ipairs(fades) do
        local e = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
        C.Fade(e, fd[1], fd[2], fd[3], { 0.35, 0.22, 0.10 })
        p.edges[i] = e
    end
    if shadow then
        for i = 1, 2 do
            local s = parent:CreateTexture(nil, "BACKGROUND", nil, -1)
            C.Fade(s, i == 1 and "HORIZONTAL" or "VERTICAL", i == 1 and 0 or 0.55, i == 1 and 0.55 or 0)
            p.shadows[i] = s
        end
    end
    function p:Fit(edge, sh)
        local e = self.edges
        for _, t in ipairs(e) do t:ClearAllPoints() end
        e[1]:SetPoint("TOPLEFT", parent, "TOPLEFT") e[1]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT") e[1]:SetWidth(edge)
        e[2]:SetPoint("TOPRIGHT", parent, "TOPRIGHT") e[2]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT") e[2]:SetWidth(edge)
        e[3]:SetPoint("TOPLEFT", parent, "TOPLEFT") e[3]:SetPoint("TOPRIGHT", parent, "TOPRIGHT") e[3]:SetHeight(edge)
        e[4]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT") e[4]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT") e[4]:SetHeight(edge)
        local s = self.shadows
        if s[1] then
            sh = sh or edge
            s[1]:ClearAllPoints()
            s[1]:SetPoint("TOPRIGHT", parent, "TOPLEFT", 0, -sh)
            s[1]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", 0, 0)
            s[1]:SetWidth(sh)
            s[2]:ClearAllPoints()
            s[2]:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", -sh * 0.5, 0)
            s[2]:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", -sh, 0)
            s[2]:SetHeight(sh)
        end
    end
    function p:Tone(k)
        local c = CU.paperTint
        self.tex:SetVertexColor(c[1] * k, c[2] * k, c[3] * k)
    end
    p:Tone(1)
    return p
end

-- A length of the wood standing upright (the picture's grain runs
-- along; turned a quarter where the client can), in `tint`
function C.Upright(tex, tint)
    tex:SetTexture(UI.BookArt(CU.wood))
    pcall(tex.SetTexCoord, tex, 1, 0, 0, 0, 1, 1, 0, 1)
    tex:SetVertexColor(tint[1], tint[2], tint[3])
end

-- =========================================================
-- The measures of the boards for a shelf W x H (pixels; `u`: one of the
-- room's steps). A board holds two markers, one upright and three
-- books, so three books always fit, whoever shares the board.
-- =========================================================
function C.Metrics(W, H, u)
    local M = { W = W, H = H, u = u }
    M.top, M.foot, M.post = CU.top * H, CU.foot * H, CU.post * W
    M.rowH = (H - M.top - M.foot) / CU.rows
    M.boardH = CU.board * H
    -- (with the contents list shown, the boards start right of it)
    M.left = M.post + (C.indexShown and C.IndexShare() * W or 0)
    M.gap, M.mk, M.dv = CU.gap * u, CU.marker.w * u, CU.divider * u
    M.x0 = M.left + 12 * u
    M.x1 = W - M.post - (CU.scroll + 12) * u
    M.per = CU.per
    if C.in14 then return C.Metrics14(M, W, H, u) end
    M.slot = math.max(20, (M.x1 - M.x0 - 2 * (M.mk + M.gap) - (M.dv + M.gap) - CU.per * M.gap) / CU.per)
    M.ch = math.min((M.rowH - M.boardH) * CU.coverFit, M.slot / CU.aspect)
    M.cw = M.ch * CU.aspect
    M.mh = math.min((M.rowH - M.boardH) * CU.marker.fit, CU.marker.h * u)
    return M
end

-- 1.4 (Build 3): the bookcase in the window. A book keeps one size in
-- the shelf's steps; how many stand on a board comes from the width; the
-- two caption lines under each book have their own room (the foot rail
-- grows by what they hang under the last board), and the books of the
-- board below never come nearer than `gapMin`.
-- The quick-jump slip's share of the width and its own width in steps
-- (a little narrower in the window, so three books stand beside it)
function C.IndexShare()
    if C.in14 then return CU.win.index, CU.win.indexW end
    return CU.index, CU.indexW
end

-- (Round B1) one caption line under a book: the title is on the leather
function C.CapH(u)
    local WN = CU.win
    local l = C.Pt(WN.cap.line, u, 12)
    return l + 2 * WN.capPad * math.max(0.5, u) + 4
end

-- The top of the `r`th board in view (pixels down the shelf)
function C.BoardY(M, r)
    return M.top + r * M.rowH - M.boardH
end

-- Where each cell of a board stands: sets cell.x (from the shelf's
-- left) and cell.w. A board a place goes on to starts under its first
-- book, not under its marker.
function C.LayCells(board, M)
    local x = M.x0 + (board.cont and (M.mk + M.gap) or 0)
    for _, cell in ipairs(board.cells) do
        local w = cell.marker and (cell.slim and M.when or M.mk) or (cell.div and M.dv or M.slot)
        cell.x, cell.w = x, w
        x = x + w + M.gap
    end
end

-- Lays the woodwork out: the planks repeat a tile `tile` of the width
-- wide; each board's front, and the rails, repeat the painted board at
-- least `boardTile` of the width long; a post is one plank cut from the
-- tile. Each board has a lit top edge, a shadow under it, and throws a
-- shade on the wall below.
function C.LayoutWood(M)
    local f, wd = C.frame, C.wood
    local W, H, u = M.W, M.H, M.u
    if not wd or W <= 0 or H <= 0 then return end
    local tw = CU.tile * W
    B.Tile(f.bg, CU.back, W, H, tw, tw)
    local function Board(tex, x, y, h)
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
        tex:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y)
        tex:SetHeight(h)
        B.Tile(tex, CU.front, W - x, h, math.max(h * 8, CU.boardTile * W), h)
    end
    local function Strip(tex, x, y, h)
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
        tex:SetPoint("TOPRIGHT", f, "TOPRIGHT", -M.post, -y)
        tex:SetHeight(h)
    end
    Board(wd.boards[1], 0, 0, M.top)
    Board(wd.boards[2], 0, H - M.foot, M.foot)
    wd.boards[2]:SetVertexColor(CU.footTint[1], CU.footTint[2], CU.footTint[3])
    local x = C.indexShown and (M.left + 2 * u) or M.post
    for r = 1, CU.rows do
        local by = C.BoardY(M, r)
        Board(wd.boards[r + 2], x, by, M.boardH)
        Strip(wd.shades[r], M.post, M.top + (r - 1) * M.rowH, CU.shadow * H)
        Strip(wd.lits[r], x, by, math.max(1, u))
        Strip(wd.unders[r], x, by + M.boardH, 7 * u)
        wd.unders[r]:SetShown(r < CU.rows)
    end
    -- the wooden lip along the top rail's foot (the tabs stand behind it)
    local lip = C.lip
    lip:ClearAllPoints()
    lip:SetPoint("TOPLEFT", f, "TOPLEFT", M.post, -(M.top - CU.lip * u))
    lip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -M.post, -(M.top - CU.lip * u))
    lip:SetHeight(CU.lip * u)
    B.Tile(lip.tex, CU.front, W - 2 * M.post, CU.lip * u, math.max(CU.lip * u * 8, CU.boardTile * W), CU.lip * u)
    lip.lit:SetHeight(math.max(1, u))
    -- one light over the boards: cool from the left, warm from the right
    local light = C.light
    light:ClearAllPoints()
    light:SetPoint("TOPLEFT", f, "TOPLEFT", M.post, -M.top)
    light:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -M.post, M.foot)
    light.cool:SetWidth((W - 2 * M.post) * 0.55)
    light.warm:SetWidth((W - 2 * M.post) * 0.55)
    local cut = M.post / tw
    for i, p in ipairs(wd.posts) do
        p:ClearAllPoints()
        p:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT", f, i == 1 and "TOPLEFT" or "TOPRIGHT", 0, 0)
        p:SetPoint(i == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT", f, i == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, 0)
        p:SetWidth(M.post)
        B.Tile(p, CU.back, M.post, H, tw, tw)
        local u0, u1 = CU.postAt, CU.postAt + cut
        if i == 2 then u0, u1 = u1, u0 end
        p:SetTexCoord(u0, u1, 0, H / tw)
        local e = wd.edges[i]
        e:ClearAllPoints()
        e:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT", p, i == 1 and "TOPRIGHT" or "TOPLEFT", 0, -M.top)
        e:SetPoint(i == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT", p, i == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, M.foot)
        e:SetWidth(math.max(3, M.post * 0.35))
    end
end

-- 0.8.3 (the author: "it should have the same feeling as we open the
-- journal"): the shelf opens where the Journal lies (R.LedgerRect), at
-- its size, with the ribbon and the brass corners of its frame, over the
-- room dimmed behind it. C.Size() is the shelf's own size: every share
-- of the painting (CU) is of it.
function C.Size()
    return C.placedW or 1, C.placedH or 1
end

-- The shelf's own step: its width over the width the approved screen was
-- drawn at, so the type, the markers and the gaps keep the drawn
-- proportions at any window size
function C.Unit()
    local W = C.Size()
    return math.max(0.3, W / CU.refW)
end

local FR = T.leaf.frame
function C.Place()
    local f = C.frame
    if C.in14 then
        C.placedW, C.placedH = C.host:GetWidth() or 1, C.host:GetHeight() or 1
        return
    end
    local l, t, r, b, rw, rh = R.LedgerRect()
    local w, h = R.Size()
    -- (the ribbon stands on the top edge, so the rail under it stays free)
    local hang = math.floor(rh * CU.ribbonHang + 0.5)
    t = t + (rh - FR.lap) - hang
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", R.frame, "TOPLEFT", l, -t)
    f:SetPoint("BOTTOMRIGHT", R.frame, "BOTTOMRIGHT", -r, b)
    C.placedW, C.placedH = w - l - r, h - t - b
    C.ribbon:SetSize(rw, rh)
    C.ribbon:ClearAllPoints()
    C.ribbon:SetPoint("BOTTOM", f, "TOP", 0, -hang)
    -- the word stands in the middle of the ribbon's front band, both
    -- ways, and its face is set each time (a face refused while it was
    -- still loading left the ribbon blank)
    local tx, band = FR.text, CU.ribbonBand
    local title = C.ribbon.title
    UI.BookFont(title, "title", math.max(FR.titleSize, math.min(24, math.floor(rh * 0.32))))
    title:SetText("Library")
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", C.ribbon, "TOPLEFT", tx[1] * rw, -(band - 0.24) * rh)
    title:SetPoint("BOTTOMRIGHT", C.ribbon, "TOPLEFT", tx[3] * rw, -(band + 0.24) * rh)
    title:Show()
    for _, c in ipairs(C.corners) do c:SetSize(FR.ledgerCorner, FR.ledgerCorner) end
end

do
    local f = CreateFrame("Button", nil, B.root)
    -- over the bookcase and its brass, under an open book: a book
    -- opened from here lies in front of it, and closes back to it
    f:SetFrameLevel(S.front:GetFrameLevel() + 4)
    f:Hide()
    C.frame = f
    -- the room behind, dimmed; a click there goes back to it. (It is the
    -- shelf's own child, so it can never stay behind without it: seen in
    -- game, a shelf closed while the window was shut left it over the
    -- room, and nothing could be clicked)
    local shade = CreateFrame("Button", nil, f)
    shade:SetAllPoints(R.frame)
    shade:SetFrameLevel(S.front:GetFrameLevel() + 3)
    shade.tex = shade:CreateTexture(nil, "BACKGROUND")
    shade.tex:SetAllPoints(shade)
    shade.tex:SetTexture(UI.SOLID_TEX)
    shade.tex:SetVertexColor(0, 0, 0, CU.shade)
    shade:RegisterForClicks("LeftButtonUp")
    shade:SetScript("OnClick", function() S.CloseCloseup() end)
    shade:Show()
    C.shade = shade
    -- the Journal's ribbon, with the Library's name, and its corners
    local ribbon = CreateFrame("Frame", nil, f)
    ribbon.rpcNoInk = true
    ribbon:SetFrameLevel(f:GetFrameLevel() + 22)
    ribbon.tex = ribbon:CreateTexture(nil, "ARTWORK")
    ribbon.tex:SetAllPoints(ribbon)
    ribbon.tex:SetTexture(FR.ribbon)
    ribbon.title = ribbon:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    UI.BookFont(ribbon.title, "title", FR.titleSize)
    ribbon.title:SetTextColor(FR.titleInk[1], FR.titleInk[2], FR.titleInk[3])
    ribbon.title:SetShadowColor(0.10, 0.02, 0.01, 0.9)
    ribbon.title:SetShadowOffset(1, -1)
    ribbon.title:SetJustifyH("CENTER")
    if ribbon.title.SetJustifyV then ribbon.title:SetJustifyV("MIDDLE") end
    ribbon.title:SetWordWrap(false)
    ribbon.title:SetText("Library")
    ribbon:Show()
    C.ribbon = ribbon
    C.corners = {}
    local over = CreateFrame("Frame", nil, f)
    over:SetAllPoints(f)
    over:SetFrameLevel(f:GetFrameLevel() + 21)
    over:Show()
    for _, c in ipairs({ { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }) do
        local t = over:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture(FR.corner)
        t:SetPoint(c[1], 0, 0)
        t:SetTexCoord(c[2], c[3], c[4], c[5])
        C.corners[#C.corners + 1] = t
    end
    ns.WatchFrame(f, "close-up shelf")
    -- Escape goes back to the room (after an open book has closed)
    UI.OnEscape(function() return S.CloseCloseup() end)

    -- the woodwork: planks at the back, the boards' fronts, the rails
    -- and the posts, laid out by C.LayoutWood
    f.bg = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    f.bg:SetAllPoints(f)
    f.dim = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    f.dim:SetAllPoints(f)
    C.Fade(f.dim, "HORIZONTAL", 1 - CU.backShade[1], 1 - CU.backShade[2])
    C.wood = { shades = {}, boards = {}, posts = {}, edges = {}, lits = {}, unders = {} }
    for r = 1, CU.rows do
        local sh = f:CreateTexture(nil, "BACKGROUND", nil, 3)
        C.Fade(sh, "VERTICAL", 0.62, 0)
        C.wood.shades[r] = sh
        local lit = f:CreateTexture(nil, "BORDER", nil, 3)
        lit:SetColorTexture(1, 0.89, 0.67, 0.28)
        C.wood.lits[r] = lit
        local un = f:CreateTexture(nil, "BACKGROUND", nil, 4)
        C.Fade(un, "VERTICAL", 0.65, 0)
        C.wood.unders[r] = un
    end
    for r = 1, CU.rows + 2 do
        local b = f:CreateTexture(nil, "BORDER", nil, 0)
        C.wood.boards[r] = b
    end
    for i = 1, 2 do
        local p = f:CreateTexture(nil, "BORDER", nil, 1)
        C.wood.posts[i] = p
        local e = f:CreateTexture(nil, "BORDER", nil, 2)
        C.Fade(e, "HORIZONTAL", i == 1 and 0.55 or 0, i == 1 and 0 or 0.55)
        C.wood.edges[i] = e
    end
    -- the lip the tabs stand behind, over them
    local lip = CreateFrame("Frame", nil, f)
    lip:SetFrameLevel(f:GetFrameLevel() + 5)
    lip.tex = lip:CreateTexture(nil, "ARTWORK")
    lip.tex:SetAllPoints(lip)
    lip.lit = lip:CreateTexture(nil, "OVERLAY")
    lip.lit:SetColorTexture(1, 0.89, 0.67, 0.30)
    lip.lit:SetPoint("TOPLEFT")
    lip.lit:SetPoint("TOPRIGHT")
    lip:Show()
    C.lip = lip
    -- the light, over the books and the list (it takes no clicks)
    local light = CreateFrame("Frame", nil, f)
    light:SetFrameLevel(f:GetFrameLevel() + 8)
    light.cool = light:CreateTexture(nil, "OVERLAY")
    light.cool:SetPoint("TOPLEFT")
    light.cool:SetPoint("BOTTOMLEFT")
    C.Fade(light.cool, "HORIZONTAL", CU.light.cool[4], 0, CU.light.cool)
    light.warm = light:CreateTexture(nil, "OVERLAY")
    light.warm:SetPoint("TOPRIGHT")
    light.warm:SetPoint("BOTTOMRIGHT")
    C.Fade(light.warm, "HORIZONTAL", 0, CU.light.warm[4], CU.light.warm)
    light:Show()
    C.light = light
    -- a click on the wood goes back to the room
    f:RegisterForClicks("LeftButtonUp")
    f:SetScript("OnClick", function() if C.in14 then C.LetGo() else S.CloseCloseup() end end)
    f:SetScript("OnHide", function()
        C.dragging = nil
        if C.ghost then C.ghost:Hide() end
        if C.box and C.box.ClearFocus then C.box:ClearFocus() end
    end)
    -- it covers the whole room, the desk quill too (UI_DeskQuill.lua;
    -- after its own OnHide, as SetScript would drop the hook)
    -- 0.8.2: the brass x in the top-right corner, as on every page of the
    -- study; the window's own x waits until you are back in the room
    C.closeX = UI.BookIconButton(f, "close", T.leaf.frame.closeSize)
    C.closeX:SetPoint("TOPRIGHT", -6, -6)
    C.closeX:SetFrameLevel(f:GetFrameLevel() + 20)
    C.closeX.tipTitle = "|cffffd100Back to the study|r"
    C.closeX.tipText = "Closes the shelf. Escape, or a click on the wood, does the same."
    C.closeX:SetScript("OnClick", function() S.CloseCloseup() end)
    S.closeX = C.closeX
    UI.AddInsideView(function() return f:IsShown() and not C.in14 end)
    f:HookScript("OnShow", function() UI.SyncCloseButton() end)
    f:HookScript("OnHide", function() UI.SyncCloseButton() end)
    -- the mouse wheel scrolls the boards, one at a time (over the
    -- contents list it scrolls the list, UI_ShelfIndex.lua)
    if f.EnableMouseWheel then
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel", function(_, delta)
            local to = (C.page or 1) - (delta or 0)
            if to >= 1 and to <= (C.pages or 1) and to ~= C.page then C.TurnTo(to) end
        end)
    end
    -- a line across the boards when there is nothing to show
    C.empty = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    C.empty:SetTextColor(0.91, 0.86, 0.75)
    C.empty:SetJustifyH("CENTER")
end

-- =========================================================
-- What stands on the boards
-- =========================================================
-- Your shelves, for the tabs on the top rail: { id, name, count }
-- (1.0.0a, the author: the unfinished books are not a Library shelf; they wait on
-- the study's lowest board and in the Journal)
function C.Shelves()
    if C.in14 then return C.Shelves14() end
    local out = {}
    for _, sh in ipairs(ns.GetShelves()) do
        if not sh.runs then
            out[#out + 1] = { id = sh.id, name = sh.name, count = #ns.ShelfStories(sh.id), runs = false }
        end
    end
    return out
end

-- The books the shelf starts from: the recordings with no story yet, or a
-- shelf's stories; while a search is typed on a story shelf, every story
-- (a book is found on whichever shelf it stands). Returns the list and
-- what it is ("runs", "stories" or "found").
function C.Base()
    local sh = ns.FindShelf(C.shelfId)
    if C.in14 then
        -- (the window: the unfinished books are rows on a sheet, never
        -- the boards; Gifts stands even before the first gift)
        if C.find then return ns.GetStories(), "found" end
        if sh and sh.runs then return {}, "runs" end
        if not sh and C.shelfId == "gifts" then return {}, "stories" end
    end
    if not sh or sh.runs then
        C.shelfId = "tales"
        sh = ns.FindShelf(C.shelfId)
    end
    if sh and sh.runs then return ns.RunsWithoutStory(), "runs" end
    if C.find then return ns.GetStories(), "found" end
    return ns.ShelfStories(C.shelfId), "stories"
end

-- The books to show: the base, kept by Show, narrowed by the search.
-- Returns the list, what it is, why each matched (search) and the facts.
function C.Items()
    local list, what = C.Base()
    if C.in14 then
        -- (World stands only while the shelf holds a book of solo play)
        C.worldShown = ns.ShelfHasSolo(list)
        if C.show == "WORLD" and not C.worldShown then C.show = "ALL" end
        list = ns.AdventureFilter(list, C.show)
    else
        list = ns.ShelfFilter(list, C.show)
    end
    local facts, why = {}, {}
    if C.find then list, why, facts = ns.FindBooks(list, C.find, facts) end
    return list, what, why, facts
end

-- The boards: the groups' books in order, three book places to a board
-- (CU.per), never more.
--  * A group with up to CU.fold books shows them all after its marker.
--    If they fit in the places left on the board before, it shares that
--    board behind a slim upright (two groups a board at most); else it
--    starts the next board.
--  * A bigger group is folded: its marker, its CU.pileShow newest books
--    and a pile for the rest; it starts a board and fills it.
--  * The group whose key is `open` (or every group, with `all`: a
--    search folds nothing) stands whole: three books a board over as
--    many boards as it needs, the marker on the first only.
-- Returns the boards ({ cells, cont }: cells are { marker = group, fold =
-- "folded" | "open" | nil }, { div = true }, { item, group, at } or
-- { pile = group, n, items }; `at` is a book's place in the whole list,
-- hidden books counted) and the board each group's marker is on.
-- (Round B1) `stack`: a folded group is its marker and ONE stack cell
-- ({ pile = group, stack = true }), taking one book place, and may share a
-- board as a small group does (UI_ShelfStack.lua draws it)
function C.Arrange(groups, open, all, per, fold, pileShow, stack)
    per, fold, pileShow = per or CU.per, fold or CU.fold, pileShow or CU.pileShow
    local boards, at = {}, {}
    local cur
    local count = 0
    local function New(cont)
        cur = { cells = {}, slots = 0, places = 0, cont = cont or nil }
        boards[#boards + 1] = cur
        return cur
    end
    local function Put(cell) cur.cells[#cur.cells + 1] = cell end
    for _, g in ipairs(groups or {}) do
        local items = g.items or {}
        local n = #items
        local first = count
        count = count + n
        if stack and n > fold and not (all or (open ~= nil and open == g.key)) then
            if cur and not cur.full and cur.places < 2 and cur.slots + 1 <= per then Put({ div = true }) else New() end
            at[g] = #boards
            Put({ marker = g, fold = "folded" })
            Put({ pile = g, n = n, items = items, at = first + 1, stack = true })
            cur.slots, cur.places = cur.slots + 1, cur.places + 1
        elseif n > fold and not (all or (open ~= nil and open == g.key)) then
            New()
            at[g] = #boards
            Put({ marker = g, fold = "folded" })
            for i = 1, pileShow do Put({ item = items[i], group = g, at = first + i }) end
            local rest = {}
            for i = pileShow + 1, n do rest[#rest + 1] = items[i] end
            Put({ pile = g, n = #rest, items = rest, at = first + pileShow + 1 })
            cur.slots, cur.places, cur.full = per, 1, true
        elseif n > fold then
            for i = 1, n, per do
                New(i > 1)
                if i == 1 then
                    at[g] = #boards
                    Put({ marker = g, fold = (not all) and "open" or nil })
                end
                for k = i, math.min(n, i + per - 1) do Put({ item = items[k], group = g, at = first + k }) end
                cur.slots, cur.places, cur.full = per, 1, true
            end
        elseif n > 0 then
            if cur and not cur.full and cur.places < 2 and cur.slots + n <= per then
                Put({ div = true })
            else
                New()
            end
            at[g] = #boards
            Put({ marker = g })
            for i = 1, n do Put({ item = items[i], group = g, at = first + i }) end
            cur.slots, cur.places = cur.slots + n, cur.places + 1
        end
    end
    if #boards == 0 then New() end
    return boards, at
end

-- The search line lets go of the keys (a click elsewhere on the shelf)
function C.LetGo()
    if C.box and C.box.ClearFocus then C.box:ClearFocus() end
end

-- Scrolls to the `n`th board (it becomes the top one)
function C.TurnTo(n)
    C.LetGo()
    C.page = n
    B.Sound("IG_ABILITY_PAGE_TURN")
    C.Refresh()
end

-- Opens a folded group (its books over as many boards as they need,
-- the rest pushed down), or folds the open one; one group is open at a
-- time. The shelf scrolls to it.
function C.Toggle(g)
    if not g or #(g.items or {}) <= (C.foldAt or CU.fold) or C.find or C.noFold then return false end
    C.LetGo()
    C.open = (C.open ~= g.key) and g.key or nil
    C.goTo = g.key
    B.Sound("IG_ABILITY_PAGE_TURN")
    C.Refresh()
    return true
end

-- Scrolls to a group (the contents list); a folded one opens
function C.ShowGroup(g)
    if not g then return end
    C.LetGo()
    if #(g.items or {}) > (C.foldAt or CU.fold) and not C.find and not C.noFold then C.open = g.key end
    C.goTo = g.key
    -- (a place already in view, with nothing to scroll to, is marked in
    -- the list and its marker glows, so a click always shows something)
    C.goneTo = g.key
    B.Sound("IG_ABILITY_PAGE_TURN")
    C.Refresh()
    if C.GlowMarker then C.GlowMarker(g.key) end
end

-- Narrows the shelf to what is typed (two letters at least; less shows
-- every book again)
function C.Find(text)
    text = tostring(text or ""):gsub("||", "|")
    text = text:match("^%s*(.-)%s*$") or ""
    local was = C.find
    C.find = (#text >= 2) and text or nil
    if C.find ~= was then
        C.page = 1
        C.Refresh()
    end
end

function C.Refresh()
    local f = C.frame
    if not f:IsShown() then return end
    C.Place()
    local W, H = C.Size()
    local u = C.Unit()
    for _, t in ipairs(C.tiles) do t:Hide() end
    for _, p in ipairs(C.piles) do p:Hide() end
    for _, d in ipairs(C.dividers) do d:Hide() end
    if C.HideMarkers then C.HideMarkers() end

    local items, what, why, facts = C.Items()
    local mode = ns.Get("shelfSort")
    local groups
    groups, facts = ns.GroupBooks(items, mode, facts)
    -- (every arrangement, My own order too, has its markers and list;
    -- in the window the list stands only for Where and Who was there
    -- with two groups or more, and only Where and Who was there fold)
    local M
    if C.in14 then
        C.unread = ns.UnreadBookIds and ns.UnreadBookIds() or {}
        C.noFold = mode ~= "PLACE" and mode ~= "FRIEND"
        C.indexShown = not C.noFold and #groups >= 2 and not C.find
        M = C.Metrics(W, H, u)
        -- (Round B1: Where and Who was there stack a place of three books)
        C.foldAt = 2
    else
        C.noFold, C.foldAt = nil, nil
        C.indexShown = #items > 0
        M = C.Metrics(W, H, u)
    end
    local boards, at
    if C.in14 then
        boards, at = C.Arrange(groups, C.open, C.find ~= nil or C.noFold, M.per, 2, 0, true)
        if C.MarkSlim then C.MarkSlim(boards, mode, M) end
    else
        boards, at = C.Arrange(groups, C.open, C.find ~= nil)
    end
    C.pages = math.max(1, #boards - CU.rows + 1)
    if C.goTo then
        for g, n in pairs(at) do
            if g.key == C.goTo then C.page = n end
        end
        C.goTo = nil
    end
    C.page = math.max(1, math.min(C.page or 1, C.pages))
    C.items, C.what, C.groups, C.groupPage, C.mode, C.why, C.facts, C.boards =
        items, what, groups, at, mode, why, facts, boards
    -- which groups stand on the boards in view (the contents list marks
    -- the first), and the cells of each board in view (drops)
    C.onPage, C.here, C.shown = {}, nil, {}
    local wentTo
    C.M = M
    local shown, markers, piles, dividers, gifts = 0, 0, 0, 0, 0
    local smallest
    for r = 1, CU.rows do
        local board = boards[C.page + r - 1]
        if board and #items > 0 then
            C.LayCells(board, M)
            C.shown[r] = board
            for _, cell in ipairs(board.cells) do
                local g = cell.marker or cell.group or cell.pile
                if g then
                    C.onPage[g] = true
                    C.here = C.here or g
                    if C.goneTo and g.key == C.goneTo then wentTo = g end
                end
                if cell.marker then
                    markers = markers + 1
                    if C.PlaceMarker then C.PlaceMarker(markers, cell, r, M) end
                elseif cell.div then
                    dividers = dividers + 1
                    C.PlaceDivider(dividers, cell, r, M)
                elseif cell.pile and cell.stack then
                    shown = shown + 1
                    C.PlaceStack(shown, cell, r, M, what, facts, mode, why)
                elseif cell.pile then
                    piles = piles + 1
                    C.PlacePile(piles, cell, r, M)
                elseif cell.item then
                    shown = shown + 1
                    local it = cell.item
                    local fit = C.PlaceBook(shown, cell, r, M, what, facts[it] or ns.BookFacts(it), mode, why)
                    if fit and (not smallest or fit < smallest) then smallest = fit end
                    if it.shared then gifts = gifts + 1 end
                end
            end
        end
    end

    if wentTo then C.here = wentTo else C.goneTo = nil end
    C.LayoutWood(M)
    if C.LayDepth then C.LayDepth(M) end
    if C.LayoutIndex then C.LayoutIndex(W, H, u) end
    if C.LayoutRails then C.LayoutRails(W, H, u) end

    if shown == 0 then
        UI.BookFont(C.empty, "italic", C.Pt(17, u, 11))
        local word = C.show == "DUNGEON" and "dungeon " or (C.show == "WORLD" and "open-world " or "")
        if C.in14 then
            word = ({ DUNGEON = "dungeon ", RAID = "raid ", PARTY = "party ", WORLD = "open-world " })[C.show or "ALL"] or ""
        end
        C.empty:SetText(C.find and ("No " .. word .. "book matches \"" .. tostring(C.find) .. "\".")
            or (what == "runs" and (word ~= "" and ("No unfinished " .. word .. "books.") or "No unfinished books: every recording has its story.")
            or (word ~= "" and ("No " .. word .. "books on this shelf.") or "No books on this shelf yet.")))
        C.empty:ClearAllPoints()
        C.empty:SetPoint("CENTER", f, "TOP", 0, -(M.top + M.rowH * 0.5))
        C.empty:Show()
    else
        C.empty:Hide()
    end

    local folded, opened = 0, nil
    for _, b in ipairs(boards) do
        local m = b.cells[1]
        if m and m.fold == "folded" then folded = folded + 1 end
        if m and m.fold == "open" then opened = m.marker end
    end
    local line = string.format("library shelf: %s, show %s, arranged %s, board %d of %d in view, %d of %d books shown with %d markers, %d uprights, %d piles (%d places folded%s), %d gifts, a book %d x %d, smallest title %s pt",
        C.find and ("found \"" .. tostring(C.find) .. "\"") or tostring(C.shelfId), tostring(C.show), tostring(mode), C.page, #boards, shown, #items,
        markers, dividers, piles, folded, opened and (", open: " .. tostring(opened.name)) or "", gifts,
        math.floor(M.cw + 0.5), math.floor(M.ch + 0.5), tostring(smallest or "-"))
    if line ~= C.lastSaid then
        C.lastSaid = line
        ns.Debug("ui", line)
        if ns.SelfCheckSeen then
            ns.SelfCheckSeen("close-up shelf", string.format("%d books and %d markers shown, board %d of %d", shown, markers, C.page, #boards))
            ns.SelfCheckSeen("shelf boards", string.format("%d boards, %d in view, %d books a board at most", #boards, CU.rows, CU.per))
            if folded > 0 then ns.SelfCheckSeen("place folded", folded .. " folded, " .. piles .. " piles in view") end
            if opened then ns.SelfCheckSeen("place opened", tostring(opened.name) .. ": " .. #opened.items .. " books") end
            if not C.in14 then
                local word = C.ribbon.title:GetText()
                ns.SelfCheckSeen("ribbon title shown", tostring(word) .. (C.ribbon.title:IsShown() and "" or " (hidden)"))
            end
        end
    end
    C.shownBooks, C.shownSmallest = shown, smallest
    if C.OnLaid then C.OnLaid(shown, M) end
end

-- =========================================================
-- Opening and closing
-- =========================================================
-- Opens the close-up on a shelf (none: the one last seen, or the first)
function S.OpenCloseup(shelfId)
    -- (1.4: with the new window the bookcase is the Adventures place)
    if UI.OpenAdventuresPlace then
        if shelfId then C.shelfId = shelfId end
        return UI.OpenAdventuresPlace(shelfId == "waiting" and "drafts" or nil)
    end
    if C.in14 then C.Unmount() end
    local want = shelfId and ns.FindShelf(shelfId)
    if want and want.runs then
        -- (the unfinished books are seen in the Journal, not up close)
        if UI.ShowSection then UI.ShowSection("ADVENTURES") end
        return true
    end
    if want then
        if shelfId ~= C.shelfId then C.page, C.open = 1, nil end
        C.shelfId = shelfId
        if C.ClearFind then C.ClearFind(true) else C.find = nil end
    end
    C.shelfId = C.shelfId or "tales"
    UI.HideTooltip()
    S.HideTag()
    UI.CloseMenu()
    C.frame:Show()
    B.Sound("IG_ABILITY_PAGE_TURN")
    C.Refresh()
    return true
end

-- Select > Delete: the picked books go after one question; their
-- recordings stay in the Journal
function C.DeletePicked()
    local ids = {}
    for id in pairs(C.picked) do if ns.FindStory(id) then ids[#ids + 1] = id end end
    if #ids == 0 then UI.SetStatus("Pick the books to delete first.", "error") return end
    local n = #ids
    UI.ShowPrompt("|cffffd100Delete " .. n .. (n == 1 and " book?" or " books?") .. "|r\n|cffd7c4a3" ..
        "Their recordings stay in your Journal, so a story can be made again. This can't be undone.|r",
        "|cffa0302aDelete " .. n .. "|r", function()
            local open = ns.state.bookOpen
            for _, id in ipairs(ids) do
                if ns.state.bookStoryId == id then ns.state.bookStoryId = nil end
                if open and open.kind == "story" and open.id == id then ns.state.bookView = "SHELF" end
            end
            local gone = ns.DeleteStories(ids)
            for k in pairs(C.picked) do C.picked[k] = nil end
            C.picking = false
            UI.SetStatus(gone .. (gone == 1 and " book deleted." or " books deleted.") .. " Their recordings are still in your Journal.", "good")
            ns.Notify("shelfChanged")
            if UI.RefreshStoryBook then UI.RefreshStoryBook() end
            C.Refresh()
        end, "Keep", nil)
end

function S.CloseCloseup()
    if not C.frame:IsShown() or C.in14 then return false end
    C.picking = false
    for k in pairs(C.picked) do C.picked[k] = nil end
    C.frame:Hide()
    UI.HideTooltip()
    return true
end

local function RefreshIfShown()
    if C.frame:IsVisible() then C.Refresh() end
end
ns.Listen("shelfChanged", RefreshIfShown)
ns.Listen("storyAdded", RefreshIfShown)
ns.Listen("setting", function(key) if key == "shelfSort" then C.page, C.open = 1, nil RefreshIfShown() end end)
UI.AddReflow(RefreshIfShown)
