local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE BOOKCASE (0.8.0, part 7; it was a wall of drawn shelves before):
-- your books stand on the boards of the painted bookcase. Each board is
-- one of your shelves, with its name on a small brass plate; the lowest
-- board holds the unfinished books (recordings that have no story yet). A
-- shelf with more books than a board holds runs on to the next board,
-- and when the bookcase is full two brass arrows turn to the next one.
-- The brass knob on top sorts the books, or finds one (its menus:
-- UI_ShelfMenus.lua); dragging a book (UI_ShelfDrag.lua)
-- puts it where you drop it ("Your order"), also on another shelf.
-- A spine lifts under the mouse and its title shows on a strip of
-- parchment over it; click opens the book (UI_Book.lua), right-click its
-- menu. 0.8.2: the books are slim and uneven, their titles stamped
-- sideways on the leather with a small stamp of the place at the foot
-- (UI_SpineStamp.lua); the close-up shelf (UI_ShelfClose.lua) shows them
-- cover out and opens from the bookcase's crest, a shelf's tag or the
-- wood itself.
--
-- Where the boards are, how big a book is and which spine pictures
-- exist: UI_RoomTheme.lua. Saved data changes only through the shelf
-- functions in Stories/Shelves.lua.
-- =========================================================
local B = UI.storyBook
local S = {}
UI.shelf = S
local R = UI.room
local T = UI.ROOM_THEME
local BC = T.bookcase

local GOLD = "|cffffd100"

function B.Art(name) return UI.BookArt(name) end

-- A small stable number from a story or chronicle id (heights, shades)
function B.Hash(s)
    local h = 7
    s = tostring(s or "")
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 100003 end
    return h
end

-- The spine a story stands in (an entry of the theme's spines): dungeon,
-- world and raid stories pick from their own sets
function B.SpineOf(st)
    local set = T.spineSets[(st and st.kind) or "world"] or T.spineSets.world
    return T.spines[set[(B.Hash(st and st.id) % #set) + 1]] or T.spines[1]
end

-- The color a book is bound in: its spine's (a chronicle: its own).
-- 0.8.1: made deeper and richer for the grey leather it tints (the book
-- theme's leather), so a blue spine is a deep blue book, never a pale
-- blue-grey card (it was lifted by 1.7)
function B.LeatherOf(col)
    local L = UI.BOOK_THEME.leather
    local grey = 0.2126 * col[1] + 0.7152 * col[2] + 0.0722 * col[3]
    local out = {}
    for i = 1, 3 do
        local v = (grey + (col[i] - grey) * L.sat) * L.lift
        out[i] = math.max(0, math.min(L.max, v))
    end
    return out[1], out[2], out[3]
end

-- The colour a book is bound in: its spine's, or its chronicle's
-- (0.8.1 part 3: UI.BookCover picks the painted cover from it)
function B.BookRawColor(open)
    if open and open.kind == "chronicle" then
        local c = ns.FindChronicle(open.id)
        return ns.CHRONICLE_COLORS[tonumber(c and c.color) or 1] or ns.CHRONICLE_COLORS[1]
    end
    return B.SpineOf(open and ns.FindStory(open.id)).color
end

function B.BookColor(open)
    return B.LeatherOf(B.BookRawColor(open))
end

function B.Sound(name)
    if PlaySound and SOUNDKIT and SOUNDKIT[name] then pcall(PlaySound, SOUNDKIT[name]) end
end

-- One line, cut with "..." to fit `n` letters
function B.Cut(text, n)
    text = tostring(text or "")
    if #text <= n then return text end
    return text:sub(1, n - 2):match("^(.-)%s*$") .. "..."
end
local Cut = B.Cut

-- A texture that repeats instead of stretching (guarded: some clients
-- take no wrap modes, then it stretches)
function B.Tile(tex, path, w, h, tw, th)
    local ok = pcall(tex.SetTexture, tex, path, "REPEAT", "REPEAT")
    if not ok then tex:SetTexture(path) end
    if ok and w and h then
        tex:SetTexCoord(0, math.max(1, w / tw), 0, math.max(1, h / th))
    end
end

-- Darkens the edges of a frame (shade.png turned to each side)
function B.Vignette(f, size, alpha)
    local c = {
        { "LEFT", 0, 1, 0, 1 }, { "RIGHT", 1, 0, 0, 1 },
    }
    for _, e in ipairs(c) do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetTexture(B.Art("shade"))
        t:SetTexCoord(e[2], e[3], e[4], e[5])
        t:SetPoint("TOP" .. e[1], 0, 0)
        t:SetPoint("BOTTOM" .. e[1], 0, 0)
        t:SetWidth(size)
        t:SetAlpha(alpha)
    end
    -- top and bottom: the gradient turned a quarter
    local top = f:CreateTexture(nil, "BORDER")
    top:SetTexture(B.Art("shade"))
    top:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
    top:SetPoint("TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", 0, 0)
    top:SetHeight(size * 0.6)
    top:SetAlpha(alpha)
    local bottom = f:CreateTexture(nil, "BORDER")
    bottom:SetTexture(B.Art("shade"))
    bottom:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
    bottom:SetPoint("BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(size * 0.6)
    bottom:SetAlpha(alpha)
end

-- Can this client turn text and pictures? (FontString:SetRotation and
-- Texture:SetRotation; tested once. 0.8.1 fix part 4: a leaning book
-- needs both, so on a client without them every book stands upright)
do
    local probe = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    B.canRotate = probe.SetRotation and pcall(probe.SetRotation, probe, math.pi / 2) and true or false
    probe:Hide()
    local tex = UIParent:CreateTexture(nil, "BACKGROUND")
    B.canLean = B.canRotate and tex.SetRotation and pcall(tex.SetRotation, tex, 0.1) and true or false
    if B.canLean then pcall(tex.SetRotation, tex, 0) end
    -- 0.8.2: the books' tops and feet follow the bookcase's perspective
    -- (Texture:SetVertexOffset); without it they only get smaller
    B.canSlant = tex.SetVertexOffset and pcall(tex.SetVertexOffset, tex, 1, 0, 0) and true or false
    tex:Hide()
end


-- =========================================================
-- The bookcase's frame and its fixed parts
-- =========================================================
do
    local f = CreateFrame("Frame", nil, B.root)
    f:SetAllPoints(B.root)
    -- low in the room: an open book (UI_Book.lua) and the veil behind a
    -- leaf are both drawn over the books on the boards
    f:SetFrameLevel((B.root:GetFrameLevel() or 1) + 2)
    f:Hide()
    S.frame = f
    S.spines, S.plates, S.rows = {}, {}, {}
    S.page = 1

    -- 0.8.1: the bookcase's boards, posts and the globe, drawn again over
    -- the books' feet, so the books stand between the back and the front
    -- edge; the brass on the bookcase stands over it
    S.front = CreateFrame("Frame", nil, f)
    S.front:SetAllPoints(f)
    S.front:SetFrameLevel(f:GetFrameLevel() + 4)
    S.frontPair = R.Painted(S.front, T.layers.bookcase.rect, T.layers.bookcase, "bookcase")
    -- 1.1.1: "A dimmer room" darkens the painting under the books
    -- (R.dimmer); this cut of the same painting stands over them, so it
    -- takes the same shade, or the bookcase shows through lighter
    function S.SyncFrontDim()
        local k = ns.Get("roomDim") and (1 - (T.dimmer[4] or 0)) or 1
        for _, when in ipairs({ "day", "night" }) do
            local t = S.frontPair[when]
            if t then t:SetVertexColor(k, k, k) end
        end
        return k
    end
    S.SyncFrontDim()
    ns.Listen("setting", function(key) if key == "roomDim" then S.SyncFrontDim() end end)
    local over = S.front:GetFrameLevel() + 1

    local function Brass(parent, w, h)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(w or 60, h or 14)
        b:SetFrameLevel(math.max(over, (parent:GetFrameLevel() or 0) + 1))
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.bg = b:CreateTexture(nil, "ARTWORK")
        b.bg:SetAllPoints(b)
        b.bg:SetTexture(T.brass)
        R.Shade(b.bg, "bookcase")
        b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.fs:SetPoint("LEFT", 3, 0)
        b.fs:SetPoint("RIGHT", -3, 0)
        b.fs:SetJustifyH("CENTER")
        b.fs:SetWordWrap(false)
        b.fs:SetTextColor(T.brassInk[1], T.brassInk[2], T.brassInk[3])
        -- engraved: a little light caught under the cut, no dark shadow
        b.fs:SetShadowColor(T.brassCut[1], T.brassCut[2], T.brassCut[3], T.brassCut[4])
        b.fs:SetShadowOffset(0, -1)
        b:HookScript("OnEnter", function(self)
            R.Tint(self.bg, 1, 0.92, 0.70)
            if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
        end)
        b:HookScript("OnLeave", function(self)
            R.Tint(self.bg, 1, 1, 1)
            UI.HideTooltip()
            if ResetCursor then pcall(ResetCursor) end
        end)
        b:HookScript("OnHide", function() if ResetCursor then pcall(ResetCursor) end end)
        return b
    end
    S.Brass = Brass

    -- (0.8.2: the bookcase itself, its wood and crest, opens the close-up
    -- shelf: UI_ShelfClose.lua, "The way in")

    -- 0.8.1 fix part 4: the brass sort knob on the bookcase's crest (it
    -- was a brass label with "Newest first" written on it); the order is
    -- in its tooltip
    S.sortBtn = Brass(f)
    S.sortBtn.bg:SetTexture(BC.knob.file)
    S.sortBtn.fs:Hide()
    R.Place(S.sortBtn, BC.knob.rect)
    R.Ground(S.sortBtn, "knob")
    S.sortBtn.tipAnchor = "ANCHOR_RIGHT"
    S.sortBtn:HookScript("OnEnter", function(self)
        UI.Tooltip(self, GOLD .. "Your books|r")
    end)
    S.sortBtn:SetScript("OnClick", function(self) S.OpenSortMenu(self) end)

    -- the brass arrows at the end of the lowest board, when there is
    -- more than one bookcase (which one is in their tooltips)
    S.pager = CreateFrame("Frame", nil, f)
    S.pager:SetFrameLevel(over)
    R.Place(S.pager, BC.pager)
    S.prevBtn, S.nextBtn = Brass(S.pager), Brass(S.pager)
    S.prevBtn.bg:SetTexture(BC.arrows.prev)
    S.nextBtn.bg:SetTexture(BC.arrows.next)
    S.prevBtn.fs:Hide()
    S.nextBtn.fs:Hide()
    S.prevBtn:SetPoint("LEFT", 0, 0)
    S.nextBtn:SetPoint("RIGHT", 0, 0)
    R.Ground(S.prevBtn, "arrow")
    R.Ground(S.nextBtn, "arrow")
    S.prevBtn:SetScript("OnClick", function() S.TurnTo(S.page - 1) end)
    S.nextBtn:SetScript("OnClick", function() S.TurnTo(S.page + 1) end)
    local function Which() return "Bookcase " .. (S.page or 1) .. " of " .. #(S.pages or { 1 }) .. "." end
    S.prevBtn:HookScript("OnEnter", function(self) UI.Tooltip(self, GOLD .. "The bookcase before|r", Which()) end)
    S.nextBtn:HookScript("OnEnter", function(self) UI.Tooltip(self, GOLD .. "The next bookcase|r") end)

    -- a line across the upper boards when there is nothing to show yet
    S.emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    S.emptyText:SetJustifyH("CENTER")
    S.emptyText:SetJustifyV("MIDDLE")
    S.emptyText:SetWordWrap(true)
    S.emptyText:SetShadowOffset(1, -1)
    S.emptyText:SetShadowColor(0, 0, 0, 1)
    S.emptyBox = CreateFrame("Frame", nil, f)
    local b1, b2 = BC.boards[1], BC.boards[2]
    -- (1.0, seen in game: centred on the upper board its first line hid
    -- behind the board; it now stands in the open space between the two)
    R.Place(S.emptyBox, { b1[1], b1[2] + 0.03, b1[3], math.max(0.05, b2[2] - b1[2] - 0.06) })
    S.emptyText:SetAllPoints(S.emptyBox)
    S.emptyText:Hide()
end

-- =========================================================
-- A book on a board
-- =========================================================
local function Lift(self, by)
    if not self.px then return end
    self:ClearAllPoints()
    self:SetPoint("BOTTOMLEFT", R.frame, "TOPLEFT", self.px, self.py + by)
end
S.Lift = Lift   -- (UI_ShelfDrag.lua lifts a book it picks up)

-- 0.8.2: the title of the book under the mouse, on a strip of parchment
-- over it (the books in the room are too slim to carry it), and under it
-- a line with its day and place
local function HoverTag()
    if S.tag then return S.tag end
    local HT = BC.hoverTag
    local t = CreateFrame("Frame", nil, S.frame)
    t:SetFrameLevel(S.front:GetFrameLevel() + 6)
    t.shade = t:CreateTexture(nil, "BACKGROUND")
    t.shade:SetTexture(HT.file)
    t.shade:SetVertexColor(0, 0, 0, 0.45)
    t.shade:SetPoint("TOPLEFT", 2, -3)
    t.shade:SetPoint("BOTTOMRIGHT", 2, -3)
    t.bg = t:CreateTexture(nil, "ARTWORK")
    t.bg:SetAllPoints(t)
    t.bg:SetTexture(HT.file)
    t.fs = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.fs:SetTextColor(BC.tagInk[1], BC.tagInk[2], BC.tagInk[3])
    t.fs:SetShadowColor(0, 0, 0, 0)
    t.sub = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.sub:SetTextColor(BC.tagInk[1], BC.tagInk[2], BC.tagInk[3], 0.85)
    t.sub:SetShadowColor(0, 0, 0, 0)
    t:Hide()
    ns.WatchFrame(t, "book title tag")
    S.tag = t
    return t
end

-- Shows the tag over `owner` (a spine): `title`, and `sub` under it
function S.ShowTag(owner, title, sub)
    local HT, u = BC.hoverTag, R.Unit()
    local t = HoverTag()
    local W = R.Size()
    title = ns.StripColors(tostring(title or ""))
    local big = math.max(HT.size[2], math.floor(HT.size[1] * u + 0.5))
    local shown = S.FitLine(t.fs, title, W * 0.42, big, HT.size[2], T.nameFace)
    t.fs:SetText(shown)
    local tw = S.TextWidth(t.fs, shown)
    local h = math.max(16, HT.h * u)
    if sub and sub ~= "" then
        UI.BookFont(t.sub, "body", math.max(8, math.floor(HT.sub * u + 0.5)))
        t.sub:SetText(sub)
        tw = math.max(tw, S.TextWidth(t.sub, sub))
        h = h * 1.55
        t.fs:ClearAllPoints()
        t.fs:SetPoint("TOP", t, "TOP", -HT.pad * u * 0.2, -h * 0.16)
        t.sub:ClearAllPoints()
        t.sub:SetPoint("BOTTOM", t, "BOTTOM", -HT.pad * u * 0.2, h * 0.18)
        t.sub:Show()
    else
        t.fs:ClearAllPoints()
        t.fs:SetPoint("CENTER", t, "CENTER", -HT.pad * u * 0.2, 0)
        t.sub:Hide()
    end
    local w = tw + HT.pad * 2 * u
    t:SetSize(w, h)
    -- below the book's foot (or beside it when near the bottom), clamped inside the painting
    local W, H = R.Size()
    local bx, by = owner.px or 0, owner.py or 0
    local bw, bh = owner:GetWidth() or 0, owner:GetHeight() or 0
    local left = bx + bw / 2 - w / 2
    local top = by - 4
    if top - h < -(H - 4) then
        left = bx + bw + 8
        if left + w > W - 4 then left = bx - w - 8 end
        top = by + bh
    end
    left = math.max(4, math.min(left, W - w - 4))
    top = math.max(-(H - h - 4), math.min(-44, top))
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", R.frame, "TOPLEFT", left, top)
    t:SetFrameLevel((owner:GetFrameLevel() or 1) + 12)
    t.title, t.owner = title, owner
    t:Show()
    return t
end

function S.HideTag()
    if S.tag then S.tag:Hide() S.tag.owner = nil end
end

-- What a book's tag says: its title, and its day and place
function S.TagOf(open)
    if open.kind == "chronicle" then
        local c = ns.FindChronicle(open.id)
        if not c then return nil end
        local n = #ns.ChronicleStories(c)
        return c.title, string.format("%d %s", n, n == 1 and "story" or "stories")
    end
    local st = ns.FindStory(open.id)
    if not st then return nil end
    local info = ns.GetBookInfo(st)
    local place = (info.instance ~= "" and info.instance) or info.zone or ""
    return (st.example and "Example: " or "") .. tostring(info.name or info.title or ""),
        (info.date or "") .. ((place ~= "" and info.date and info.date ~= "") and "  -  " or "") .. place
end

local function SpineEnter(self)
    if S.dragging then return end
    Lift(self, math.max(3, 5 * R.Unit()))
    self.shine:Show()
    if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
    local title, sub = S.TagOf(self.open)
    if title then S.ShowTag(self, title, sub) end
end

local function SpineLeave(self)
    Lift(self, 0)
    self.shine:Hide()
    S.HideTag()
    if ResetCursor then pcall(ResetCursor) end
end

-- `parent`: the frame it stands in (the bookcase)
local function MakeSpine(parent)
    local b = CreateFrame("Button", nil, parent or S.frame)
    -- the tooltip stands beside the book, never on the titles
    b.tipAnchor = "ANCHOR_RIGHT"
    -- 0.8.1 fix part 4: the shadow the book casts on the back of the case
    -- (1 Dec fix: drawn on the bookcase itself, under every book and the
    -- covers that show beside them, UI_BookSide.lua; it goes and comes
    -- back with its book)
    b.shadow = (parent or S.frame):CreateTexture(nil, "BACKGROUND", nil, -2)
    b.shadow:SetTexture(BC.shadow.file)
    b.shadow:SetVertexColor(0, 0, 0, BC.shadow.alpha)
    b:SetScript("OnHide", function(self) self.shadow:Hide() if ResetCursor then pcall(ResetCursor) end end)
    b:SetScript("OnShow", function(self) self.shadow:Show() end)
    b.art = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.art:SetAllPoints(b)
    R.Shade(b.art, "bookcase")
    -- a soft light over the spine under the mouse (matches the spine silhouette in S.Dress)
    b.shine = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.shine:SetAllPoints(b)
    b.shine:SetBlendMode("ADD")
    b.shine:SetVertexColor(1, 0.86, 0.52, 0.24)
    b.shine:Hide()
    -- 0.8.1: wear on some books: a sun-faded wash, a frayed head cap
    -- (over the spine) and a ribbon bookmark hanging from the top
    b.faded = b:CreateTexture(nil, "ARTWORK", nil, 3)
    b.faded:SetAllPoints(b)
    b.faded:SetTexture(T.spineWear.faded.file)
    R.Shade(b.faded, "bookcase")
    b.cap = b:CreateTexture(nil, "ARTWORK", nil, 4)
    b.cap:SetTexture(T.spineWear.cap.file)
    R.Shade(b.cap, "bookcase")
    b.ribbon = b:CreateTexture(nil, "ARTWORK", nil, 5)
    b.ribbon:SetTexture(T.spineWear.ribbon.file)
    R.Shade(b.ribbon, "bookcase")
    b:SetScript("OnEnter", SpineEnter)
    b:SetScript("OnLeave", SpineLeave)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self) S.BeginDrag(self) end)
    b:SetScript("OnDragStop", function(self) S.EndDrag(self) end)
    b:SetScript("OnClick", function(self, button)
        S.HideTag()
        if button == "RightButton" then
            local st = self.open.kind == "story" and ns.FindStory(self.open.id)
            -- (the first visit's example book has no menu: it is not yours to keep)
            if st and not st.example then S.OpenShelfMenu(self, nil, self.open.id) end
            return
        end
        -- 0.8.1 part 6: a puff of dust where the book left the shelf
        UI.motion.Dust(self)
        if B.OpenFromShelf then B.OpenFromShelf(self.open) end
    end)
    -- 0.8.1 fix part 4: a gift is tied with a red ribbon round its spine
    -- (it was a small wax seal)
    b.gift = b:CreateTexture(nil, "OVERLAY", nil, 3)
    b.gift:SetTexture(BC.gift.file)
    b.gift:Hide()
    return b
end
S.MakeSpine = MakeSpine


-- 0.8.1: the wear a book has (the same each time, by its story): which
-- of the theme's spineWear it shows, laid on the spine of `bw` x `bh`
local function Wear(b, id, bw, bh, lean, said)
    local Wr = T.spineWear
    local function Has(key) return (B.Hash(tostring(id) .. ":" .. key) % 100) < Wr[key].chance end
    local faded, cap, ribbon = Has("faded"), Has("cap"), Has("ribbon")
    b.faded:SetAlpha(Wr.faded.alpha)
    b.faded:SetShown(faded)
    b.cap:ClearAllPoints()
    b.cap:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.cap:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
    b.cap:SetHeight(bw * Wr.cap.h)
    b.cap:SetShown(cap)
    local r = Wr.ribbon
    b.ribbon:SetSize(bw * r.w, bh * r.h)
    b.ribbon:ClearAllPoints()
    local x, y = bw * (r.x - 0.5), bh / 2 + bh * r.rise - bh * r.h / 2
    if lean and lean ~= 0 then x, y = x * math.cos(lean) - y * math.sin(lean), x * math.sin(lean) + y * math.cos(lean) end
    b.ribbon:SetPoint("CENTER", b, "CENTER", x, y)
    b.ribbon:SetShown(ribbon)
    for _, t in ipairs({ b.faded, b.cap, b.ribbon }) do
        if t.SetRotation then pcall(t.SetRotation, t, lean or 0) end
    end
    if faded then said.faded = said.faded + 1 end
    if cap then said.caps = said.caps + 1 end
    if ribbon then said.ribbons = said.ribbons + 1 end
end

-- A new story (imported this session, not opened yet). 0.8.2: it wears
-- a red ribbon bookmark (it had a gold glow that pulsed behind it), and
-- its spine shimmers once a session (0.8.1 part 6)
local function MarkNew(b, on)
    b.isNew = on and true or nil
    if not on then return end
    b.ribbon:Show()
    local id = b.open and b.open.id
    S.shimmered = S.shimmered or {}
    if id and not S.shimmered[id] and S.frame:IsVisible() and UI.motion.Shimmer(b) then S.shimmered[id] = true end
end

-- A story's book on a spine button of `bw` x `bh`, leaning by `a`
-- (radians): its leather, the shadow it casts on the back of the case
-- (left of it: the light comes from the right), its wear, a gift's
-- ribbon and a new story's bookmark. `said` counts what was drawn.
function S.Dress(b, st, bw, bh, a, said)
    b:SetSize(bw, bh)
    local spineFile = B.SpineOf(st).file
    b.art:SetTexture(spineFile)
    if b.shine then b.shine:SetTexture(spineFile) end
    if a ~= 0 then said.lean = said.lean + 1 end
    for _, t in ipairs({ b.art, b.shine, b.shadow }) do
        if t.SetRotation then pcall(t.SetRotation, t, a) end
    end
    local sx, grow = BC.shadow.dx * bw, BC.shadow.grow
    b.shadow:ClearAllPoints()
    b.shadow:SetPoint("TOPLEFT", b, "TOPLEFT", sx - bw * grow / 2, bh * grow * 0.1)
    b.shadow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", sx + bw * grow / 2, -bh * grow * 0.04)
    Wear(b, st.id, bw, bh, a, said)
    local g = BC.gift
    if st.shared then
        b.gift:SetSize(bw * g.size, bw * g.size)
        b.gift:ClearAllPoints()
        b.gift:SetPoint("CENTER", b, "TOP", bw * g.size * 0.22, -bh * g.at)
        if b.gift.SetRotation then pcall(b.gift.SetRotation, b.gift, a) end
        b.gift:Show()
        said.gifts = said.gifts + 1
    else
        b.gift:Hide()
    end
    -- its title and its place, stamped on the leather
    S.Stamp(b, st, bw, bh, a, said)
    MarkNew(b, B.IsNew(st))
end

local SLANTED = { "art", "shine", "faded" }

-- How far (pixels, up is +) the right corners of a box `w` wide whose
-- left side runs from `top` to `bottom` (pixels from the painting's top)
-- at `left` move so its top and bottom run toward the vanishing point.
-- 0, 0 without one.
function S.ToVanish(left, top, bottom, w)
    local vx, vy = S.Vanish()
    if not vx then return 0, 0 end
    local W, H = R.Size()
    local VX, VY = vx * W, vy * H
    if VX - left <= w then return 0, 0 end
    return -(VY - top) * w / (VX - left), -(VY - bottom) * w / (VX - left)
end

-- Moves the right corners of textures (vertex 3: top right, 4: bottom right)
function S.Corners(texes, top, bottom)
    for _, t in ipairs(texes) do
        if t and t.SetVertexOffset then
            pcall(t.SetVertexOffset, t, 3, 0, top)
            pcall(t.SetVertexOffset, t, 4, 0, bottom)
        end
    end
end

-- 0.8.2: a standing book's top and foot run toward the bookcase's
-- vanishing point: its right corners are moved down or up (a leaning
-- book and a client without vertex offsets keep a plain rectangle).
-- `left`, `floor`: its left foot (pixels from the painting's left and
-- top); `footR`: where its right foot stands.
function S.Slant(b, left, floor, footR, bw, bh, a)
    local texes = {}
    for _, key in ipairs(SLANTED) do texes[#texes + 1] = b[key] end
    b.slant = S.SlantTextures(texes, left, floor, footR, bw, bh, a == 0) or nil
end

-- 0.8.3: the same for any upright thing on a board (a book, a stack of
-- unfinished books): its foot runs from `floor` to `footR` along the
-- board, its top toward the vanishing point. `on` false (or a client
-- without vertex offsets) keeps a plain rectangle. True when slanted.
function S.SlantTextures(texes, left, floor, footR, w, h, on)
    local top, foot = 0, 0
    if B.canSlant and on then
        top = S.ToVanish(left, floor - h, floor, w)
        if top ~= 0 then foot = floor - footR end
    end
    if B.canSlant then S.Corners(texes, top, foot) end
    return top ~= 0 or foot ~= 0
end

-- Stands a book with its left foot at `left`, `floor` (pixels from the
-- painting's left and top). Leaning left by `a`: its top rests on the
-- book before it and its lower left corner on the board (the upright
-- frame is placed round the turned book's middle).
function S.Stand(b, left, floor, bw, bh, a)
    if a ~= 0 then
        local cx = left + bw / 2 * math.cos(a) + bh / 2 * math.sin(a)
        local cy = floor - (bw / 2 * math.sin(a) + bh / 2 * math.cos(a))
        b.px = cx - bw / 2
        b.py = -(cy + bh / 2)
    else
        b.px = left
        b.py = -floor
    end
    b.lean = a
    b:SetAlpha(1)
    Lift(b, 0)
end

-- A shelf's name on a strip of parchment hanging from its board (0.8.2:
-- it was a small brass tag). Click: the close-up of that shelf; right
-- click: rename or delete it, or add a new one.
S.PLATE_IDLE_ALPHA = 0.78

local function Plate(i)
    local p = S.plates[i]
    if p then return p end
    p = S.Brass(S.frame)
    p.bg:SetTexture(BC.tags[(i - 1) % #BC.tags + 1])
    p.ground = R.Ground(p, "tag")
    -- (crisp parchment banner at rest, warming gently on hover)
    local TT = BC.tagTint or { 1, 1, 1 }
    R.Tint(p.bg, TT[1], TT[2], TT[3])
    p:HookScript("OnEnter", function(self)
        R.Tint(self.bg, math.min(1, TT[1] * 1.18), math.min(1, TT[2] * 1.15), math.min(1, TT[3] * 1.08))
    end)
    p:HookScript("OnLeave", function(self)
        R.Tint(self.bg, TT[1], TT[2], TT[3])
    end)
    p.fs:SetTextColor(BC.tagInk[1], BC.tagInk[2], BC.tagInk[3])
    p.fs:SetShadowColor(0, 0, 0, 0)
    p.tipAnchor = "ANCHOR_RIGHT"
    p:HookScript("OnEnter", function(self)
        if not self.shelfId then return end
        local sh = ns.FindShelf(self.shelfId)
        UI.Tooltip(self, GOLD .. tostring(sh and sh.name or "Shelf") .. "|r")
    end)
    p:HookScript("OnEnter", function() if S.LightCase then S.LightCase(true) end end)
    p:HookScript("OnLeave", function() if S.LightCase then S.LightCase(false) end end)
    p:SetScript("OnClick", function(self, button)
        UI.HideTooltip()
        if ResetCursor then pcall(ResetCursor) end
        if not self.shelfId then return end
        if button == "RightButton" or not S.OpenCloseup then S.OpenShelfMenu(self, self.shelfId, nil)
        else
            if R.Used then R.Used("bookcase") end
            S.OpenCloseup(self.shelfId)
        end
    end)
    S.plates[i] = p
    return p
end

-- =========================================================
-- Which book stands where. Returns the bookcases: each a list of rows
-- { board = n, shelf = sh, items = { story... }, from = index of the
-- first one on its shelf, more = true when the shelf runs on }.
-- =========================================================
-- 0.8.1: where a book stands on a board, `along` (a share of the
-- painting's width) from its left end: the board is drawn in perspective,
-- so it is a little lower or higher at its right end (its drop)
-- (0.8.3: on a board seen from above, the books stand `back` behind its
-- front edge, so a strip of the board shows before their feet; that strip
-- narrows toward the vanishing point like everything else)
function S.BoardY(board, along)
    local y = board[2] + (board.drop or 0) * math.max(0, math.min(1, along / board[3]))
    if board.back then y = y - board.back * S.Depth(board, along) end
    return y
end

-- 0.8.2: the bookcase's vanishing point (shares of the painting's width
-- and height): where the lines of the two boards named by `vanish` meet.
-- nil when they are parallel or not named.
function S.Vanish()
    local V = BC.vanish
    local a, b = V and BC.boards[V[1]], V and BC.boards[V[2]]
    if not (a and b) then return nil end
    local function Line(bd) local m = (bd.drop or 0) / bd[3] return m, bd[2] - m * bd[1] end
    local m1, c1 = Line(a)
    local m2, c2 = Line(b)
    if math.abs(m1 - m2) < 1e-6 then return nil end
    local x = (c2 - c1) / (m1 - m2)
    if x <= a[1] + a[3] then return nil end
    return x, m1 * x + c1
end

-- How big a book stands `along` a board (a share of the painting's
-- width from the board's left end), next to one at the bookcase's
-- nearest board end: 1 there, smaller toward the vanishing point (0.8.3:
-- on every board, the unfinished books' too, measured from one place)
function S.Depth(board, along)
    local vx = S.Vanish()
    if not vx then return 1 end
    local near = board[1]
    for _, bd in ipairs(BC.boards) do near = math.min(near, bd[1]) end
    return math.max(0.5, (vx - board[1] - along) / (vx - near))
end

-- 0.8.2: how big a story's book stands where the tallest book is `full`
-- high (a share of the painting's height) and `fat` times its spine's
-- thickness: its width (a share of the painting's width), its height (of
-- the height) and the gap after it. Every book the same each time, by
-- its story.
function S.BookSize(st, full, fat, gap, gapWide)
    local spine = B.SpineOf(st)
    local id = tostring(st and st.id)
    local jitter = 1 + ((B.Hash(id .. "h") % 100) / 50 - 1) * (BC.jitter or 0)
    local h = full * (spine.tall or 1) * math.min(1, jitter)
    local w = full * (spine.wide or 0.13) * fat / T.aspect
    local g = gap + ((B.Hash(id .. "g") % (BC.gapEvery or 5)) == 0 and gapWide or 0)
    return w, h, g
end

-- The books of `items` from the `i`th that fit side by side in `room`
-- (a share of the painting's width): each with where it stands (`at`,
-- from the row's left end), its width and height. At least one.
function S.FillRow(items, i, room, full, fat, gap, gapWide, board)
    -- (0.8.3: `lead`, a board's room before its first book, where the
    -- bookcase's post stands in front of the board's end)
    local row, x = {}, (board and board.lead) or 0
    for k = i, #items do
        local w, h, g = S.BookSize(items[k], full, fat, gap, gapWide)
        -- (0.8.2: farther into the bookcase, smaller)
        local d = board and S.Depth(board, x) or 1
        w, h, g = w * d, h * d, g * d
        if #row > 0 and x + w > room then break end
        row[#row + 1] = { st = items[k], at = x, w = w, h = h }
        x = x + w + g
    end
    return row
end

function S.BuildPages()
    local pages, page, slot = {}, nil, 0
    local function NextBoard()
        while true do
            if not page then
                page = { rows = {} }
                pages[#pages + 1] = page
                slot = 0
            end
            slot = slot + 1
            local board = BC.boards[slot]
            if not board then
                page = nil
            elseif not (board.pages and #pages == 1) then
                return slot, board
            end
        end
    end
    for _, sh in ipairs(ns.GetShelves()) do
        local items = (not sh.runs) and ns.ShelfStories(sh.id) or nil
        -- 0.8.2 fix (the author's 1 Dec video): a shelf with no books takes no
        -- board in the room, so no board stands bare under an empty name
        -- (Gifts with no gifts); the first shelf always stands, and every
        -- shelf is still in the close-up's foot rail to drop books on
        if items and (#items > 0 or #pages == 0) then
            local i = 1
            repeat
                local n, board = NextBoard()
                local row = { board = n, shelf = sh, items = {}, from = i, list = items }
                -- (a little of the board stays free, for a leaning book)
                row.books = S.FillRow(items, i, board[3] * 0.94, board[4] * BC.bookFill, BC.fat, BC.bookGap, BC.gapWide, board)
                for _, bk in ipairs(row.books) do row.items[#row.items + 1] = bk.st end
                i = i + math.max(1, #row.items)
                row.more = i <= #items
                table.insert(pages[#pages].rows, row)
            until i > #items
        end
    end
    if #pages == 0 then pages[1] = { rows = {} } end
    for pn, pg in ipairs(pages) do S.Spread(pg, pn) end
    return pages
end

-- 1 Dec fix (the author): no board stands bare under the last shelf of a page.
-- That shelf's books spread evenly over its boards and the free ones
-- below it, so every board holds books and takes a book dropped on it
-- (an empty shelf stands on each free board, ready for one).
function S.Spread(page, pn)
    local rows = page.rows
    local last = rows[#rows]
    if not (last and last.list) then return end
    local boards = {}
    local first = #rows
    while first > 1 and rows[first - 1].shelf == last.shelf do first = first - 1 end
    for k = first, #rows do boards[#boards + 1] = rows[k].board end
    local free = 0
    for n = last.board + 1, #BC.boards do
        if not (BC.boards[n].pages and pn == 1) then
            boards[#boards + 1] = n
            free = free + 1
        end
    end
    if free == 0 then return end
    local list, from = last.list, rows[first].from
    local stop = last.from + #last.items - 1
    local spread, i = {}, from
    for bi, n in ipairs(boards) do
        local board = BC.boards[n]
        local want = math.ceil((stop - i + 1) / (#boards - bi + 1))
        local books = want > 0 and S.FillRow(list, i, board[3] * 0.94, board[4] * BC.bookFill, BC.fat, BC.bookGap, BC.gapWide, board) or {}
        while #books > want do table.remove(books) end
        local row = { board = n, shelf = last.shelf, items = {}, from = i, list = list, books = books, cont = bi > 1 or nil }
        for _, bk in ipairs(books) do row.items[#row.items + 1] = bk.st end
        i = i + #row.items
        row.more = i <= #list
        spread[#spread + 1] = row
    end
    -- (only when every book still finds its place)
    if i ~= stop + 1 then return end
    for k = #rows, first, -1 do rows[k] = nil end
    for _, row in ipairs(spread) do rows[#rows + 1] = row end
end

function S.TurnTo(n)
    S.page = n
    B.Sound("IG_ABILITY_PAGE_TURN")
    S.Refresh()
end

-- =========================================================
-- Draws the bookcase
-- =========================================================
-- 0.8.3: how the books are arranged (the close-up shelf's "Arrange by")
local SORT_NAMES = { PLACE = "Where", FRIEND = "Who was there", DATE = "When", MANUAL = "My own order" }
S.SORT_KEYS = { "PLACE", "FRIEND", "DATE", "MANUAL" }
S.SORT_NAMES = SORT_NAMES

function S.Refresh()
    if not S.frame:IsShown() then return end
    local W, H = R.Size()
    local u = R.Unit()
    for _, x in ipairs(S.spines) do x:Hide() MarkNew(x, false) end
    for _, x in ipairs(S.plates) do x:Hide() end
    if UI.unfinished then UI.unfinished.HideAll() end
    S.emptyText:Hide()

    local small = math.max(7, math.floor(8 * u + 0.5))

    local pages = S.BuildPages()
    S.pages = pages
    S.page = math.max(1, math.min(S.page or 1, #pages))
    local page = pages[S.page]
    S.rows = page.rows

    local nSpine, nPlate, nLoose = 0, 0, 0
    local said = { lean = 0, slant = 0, sides = 0, tags = 0, stacks = 0, gifts = 0, faded = 0, caps = 0, ribbons = 0, thin = 999, thick = 0 }
    local function PlateFor(board, sh, cont)
        nPlate = nPlate + 1
        local p = Plate(nPlate)
        p.shelfId = sh.id
        local w, h = BC.plate.w * W, math.max(10, BC.plate.h * H)
        p:ClearAllPoints()
        p:SetSize(w, h)
        p:SetPoint("TOPLEFT", R.frame, "TOPLEFT", (board[1] + BC.plate.dx) * W, -(board[2] + (board.tagDy or BC.plate.dy)) * H)
        -- 0.8.1: the name fits its tag: smaller type first, a wider tag
        -- (up to the board's width), then cut with "..."; fix part 4: in
        -- the book's title face, engraved
        local PT = T.plateText
        local big = math.max(PT[2], math.min(math.floor(PT[1] * u + 0.5), math.floor(h * 0.62)))
        local room = math.max(w, board[3] * W * 0.9) - 28
        local shown, size = S.FitLine(p.fs, sh.name, room, big, PT[2], T.nameFace)
        p.fs:SetText(shown)
        local need = S.TextWidth(p.fs, shown) + 28
        if need > w then p:SetWidth(math.min(board[3] * W * 0.9, need)) end
        p.fs:SetWidth(p:GetWidth() - 22)
        p.size = size
        -- 0.8.2: along its board, in the bookcase's perspective: its right
        -- end moves with the board's front, and the words turn with it
        -- (0.8.2 fix: it runs along its own board, as the board is
        -- painted: on the lowest board the vanishing point of the two
        -- above sent it up across the unfinished books)
        -- (0.8.3: its top runs along the painted board and the strip
        -- narrows toward the vanishing point, as the board's front does)
        local up, down = 0, 0
        if B.canSlant and S.Vanish() then
            local pw = p:GetWidth()
            up = -(board.drop or 0) * H * pw / math.max(1, board[3] * W)
            local top = (board[2] + (board.tagDy or BC.plate.dy)) * H
            local t, b = S.ToVanish((board[1] + BC.plate.dx) * W, top, top + h, pw)
            down = up + (b - t)
            S.Corners({ p.bg }, up, down)
            if up ~= 0 then said.tags = said.tags + 1 end
        end
        -- the words sit on the middle of the slanted strip, and turn with it
        local mid = (up + down) / 2
        p.fs:ClearAllPoints()
        p.fs:SetPoint("LEFT", 3, mid / 2)
        p.fs:SetPoint("RIGHT", -3, mid / 2)
        if B.canRotate and p.fs.SetRotation then
            pcall(p.fs.SetRotation, p.fs, math.atan(mid / math.max(1, p:GetWidth())))
        end
        p.fs:SetAlpha((p.IsMouseOver and p.IsMouseOver(p)) and 1 or 0.82)
        p:Show()
    end
    local lean = BC.lean
    for _, row in ipairs(page.rows) do
        local board = BC.boards[row.board]
        -- 0.8.1: a shelf that runs on to the next board has its plate on
        -- its first board only, so no two boards share a name
        if row.from <= 1 and not row.cont then PlateFor(board, row.shelf) end
        -- 0.8.1 fix part 4: the last book of a board with room left leans
        -- on the one before it (on some boards, the same ones each time)
        local last = row.books[#row.books]
        local leanLast = lean and B.canLean and #row.items >= 2 and last and (last.at + last.w * 2.2) < board[3]
            and (B.Hash(row.shelf.id .. ":" .. row.board .. ":" .. #row.items) % 100) < lean.chance
        for k, st in ipairs(row.items) do
            local bk = row.books[k]
            local bw, bh = bk.w * W, bk.h * H
            nSpine = nSpine + 1
            local b = S.spines[nSpine] or MakeSpine()
            S.spines[nSpine] = b
            b.open = { kind = "story", id = st.id }
            b.row, b.index = row, row.from + k - 1
            said.thin = math.min(said.thin, bw)
            said.thick = math.max(said.thick, bw)
            local a = (leanLast and k == #row.items) and math.rad(lean.angle) or 0
            S.Dress(b, st, bw, bh, a, said)
            if B.canSlant and a == 0 and S.Vanish() then
                -- (its left foot on the board; its right foot follows)
                local floor = S.BoardY(board, bk.at) * H
                S.Stand(b, (board[1] + bk.at) * W, floor, bw, bh, a)
                S.Slant(b, (board[1] + bk.at) * W, floor, S.BoardY(board, bk.at + bk.w) * H, bw, bh, a)
                -- (turned with the bookcase: a little of its cover shows, UI_BookSide.lua)
                if S.Side(b, k, (board[1] + bk.at) * W, floor, bw, bh, B.SpineOf(st), b.slant) then said.sides = said.sides + 1 end
            else
                S.Side(b, k, 0, 0, bw, bh, nil, false)
                S.Slant(b, 0, 0, 0, bw, bh, a)
                S.Stand(b, (board[1] + bk.at) * W, S.BoardY(board, bk.at + bk.w / 2) * H, bw, bh, a)
            end
            if b.slant then said.slant = said.slant + 1 end
            b:SetShown(st.id ~= S.away)
        end
    end

    -- the unfinished books on the lowest board of the first bookcase
    -- (1.0: one piece each, UI_ShelfPieces.lua)
    local waiting = ns.RunsWithoutStory()
    for _, board in ipairs(BC.boards) do
        if board.pages and S.page == 1 then
            local sh = ns.FindShelf("waiting")
            if sh then PlateFor(board, sh, false) end
            local n, slanted = UI.unfinished.Stand(board, waiting)
            nLoose = nLoose + n
            said.stacks = said.stacks + slanted
        end
    end

    -- the arrows, only when there is another bookcase
    if #pages > 1 then
        local ph = S.pager:GetHeight() or 16
        S.prevBtn:SetSize(ph * 2, ph)
        S.nextBtn:SetSize(ph * 2, ph)
        if S.page > 1 then S.prevBtn:Show() else S.prevBtn:Hide() end
        if S.page < #pages then S.nextBtn:Show() else S.nextBtn:Hide() end
        S.pager:Show()
    else
        S.pager:Hide()
    end

    -- 0.8.1 fix part 4: one line in the debug log whenever what stands in
    -- the bookcase changes (books, leaning ones, gifts, the titles' type)
    local line = string.format("bookcase %d of %d: %d books (%d to %d wide), %d unfinished, %d tags, %d leaning%s, %d in perspective%s (%d tags, %d stacks, %d covers showing), %d gift ribbons, wear %d faded/%d caps/%d bookmarks, %d titles stamped%s (%d shortened, %d cut), tag font %s, sorted %s",
        S.page, #pages, nSpine, nSpine > 0 and math.floor(said.thin + 0.5) or 0, math.floor(said.thick + 0.5), nLoose, nPlate, said.lean,
        B.canLean and "" or " (this client can't turn them)",
        said.slant, B.canSlant and "" or " (no vertex offsets: only smaller)", said.tags, said.stacks, said.sides,
        said.gifts, said.faded, said.caps, said.ribbons,
        said.titled or 0, B.canRotate and "" or " (this client can't turn text: none)", said.shortened or 0, said.cut or 0,
        UI.BookFontRefused(T.nameFace) and "game (IM Fell refused)" or "IM Fell", tostring(ns.Get("shelfSort")))
    if line ~= S.lastSaid then
        S.lastSaid = line
        ns.Debug("ui", line)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("bookcase", string.format("%d books, %d leaning, %d in perspective, %d covers, %d gifts, %d titles stamped (%d shortened, %d cut)", nSpine, said.lean, said.slant, said.sides, said.gifts, said.titled or 0, said.shortened or 0, said.cut or 0)) end
    end

    if #ns.GetStories() == 0 then
        pcall(S.emptyText.SetFont, S.emptyText, "Fonts\\FRIZQT__.TTF", math.max(9, math.floor(11 * u + 0.5)), "")
        S.emptyText:SetText(#waiting > 0
            and "|cffe8dcc0No books yet.\nThe unfinished books below are recordings waiting for their story: click one.|r"
            or "|cffe8dcc0Your shelves are empty.\nClick the quill on the table to record your first adventure.|r")
        S.emptyText:Show()
    end
end

function B.ShowShelf()
    S.away = nil
    S.frame:Show()
    S.Refresh()
end

-- A book opens: the bookcase stays behind it, dimmed with the room, with
-- only the open book's place empty (0.8.2 fix, the author's 1 Dec video: the
-- whole case went bare). The open book lies over the room and takes its
-- clicks, so the books behind it can't be pointed at.
function B.HideShelf()
    local open = ns.state.bookOpen
    S.away = open and open.kind == "story" and open.id or nil
    if S.frame:IsShown() then S.Refresh() end
    S.HideTag()
    if S.CloseCloseup then S.CloseCloseup() end
    S.dragging = nil
    if S.ghost then S.ghost:Hide() end
end

-- =========================================================
-- Keeping it fresh
-- =========================================================
local function RefreshIfShown()
    if not UI.frame:IsShown() then return end
    -- behind an open leaf only the bookcase is there to redraw
    if ns.state.section == "BOOK" then UI.RefreshStoryBook() else S.Refresh() end
end
ns.Listen("shelfChanged", RefreshIfShown)
ns.Listen("storyAdded", RefreshIfShown)
ns.Listen("chronicleChanged", RefreshIfShown)
ns.Listen("setting", function(key) if key == "shelfSort" then RefreshIfShown() end end)

UI.AddReflow(function()
    if S.frame:IsVisible() then S.Refresh() end
end)
