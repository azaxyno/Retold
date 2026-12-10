local ADDON_NAME, ns = ...
-- The closed book (0.8.0: split out of UI_Book.lua): the front and back
-- covers, opening and closing. The page turn is in UI_BookMotion.lua.
local UI = ns.UI
local B = UI.storyBook
local K = UI.book


-- =========================================================
-- Animations (guarded; Options: Book animations)
-- =========================================================
do
    local function ScaleAnim(ag, fromX, fromY, toX, toY, dur, origin, smooth, order, delay)
        local a = ag:CreateAnimation("Scale")
        a:SetScaleFrom(fromX, fromY)
        a:SetScaleTo(toX, toY)
        a:SetDuration(dur)
        a:SetOrigin(origin, 0, 0)
        if smooth then a:SetSmoothing(smooth) end
        if order then a:SetOrder(order) end
        if delay then a:SetStartDelay(delay) end
        return a
    end
    local function AlphaAnim(ag, from, to, dur, order, delay)
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(from)
        a:SetToAlpha(to)
        a:SetDuration(dur)
        if order then a:SetOrder(order) end
        if delay then a:SetStartDelay(delay) end
        return a
    end
    -- 0.6.7 (tested in game): a little slower than the first build (fast,
    -- but with time to see the page move); 0.8.1: slower again
    local ok = K.tome.CreateAnimationGroup and pcall(function()
        -- (part 7: the pages fade in and out with the cover's own move,
        -- below, instead of a fade of their own that ran out of step)
        -- 0.8.0: a book taken from the shelf lifts in, and one put back
        -- fades and shrinks a little while the Library shows under it
        K.liftIn = K.frame:CreateAnimationGroup()
        AlphaAnim(K.liftIn, 0, 1, 0.35)
        if K.liftIn.SetToFinalAlpha then K.liftIn:SetToFinalAlpha(true) end
        K.leave = K.frame:CreateAnimationGroup()
        AlphaAnim(K.leave, 1, 0, 0.4)
        ScaleAnim(K.leave, 1, 1, 0.96, 0.96, 0.4, "CENTER", "IN")
        if K.leave.SetToFinalAlpha then K.leave:SetToFinalAlpha(true) end
    end)
    K.canAnimate = ok and true or false
    if ok and ns.WatchAnim then
        ns.WatchAnim(K.liftIn, "book lifts in")
        ns.WatchAnim(K.leave, "book goes back to the shelf")
    end
    -- a move of dx over `dur` seconds (the offset is set before each play:
    -- it depends on the window's size)
    function K.MoveAnim(ag, dur, order, smooth)
        local a = ag:CreateAnimation("Translation")
        a:SetOffset(0, 0)
        a:SetDuration(dur)
        if order then a:SetOrder(order) end
        if smooth then a:SetSmoothing(smooth) end
        return a
    end
    K.ScaleAnim, K.AlphaAnim = ScaleAnim, AlphaAnim
end

function K.Motion()
    return K.canAnimate and ns.Get("bookMotion") and not K.noMotion and true or false
end

-- =========================================================
-- 0.6.7: the closed book. A book taken from the shelf lies closed
-- with its front cover up: its title, where it happened, its emblem and
-- its party. It opens with a click on the cover, Next or the wheel.
-- Previous on the first pages closes it to the front cover again, and
-- Next on the last pages to its back cover, with a few lines from the
-- story, as on the back of a real book. K.state: FRONT, OPEN or BACK.
-- =========================================================
-- =========================================================
-- 1.0: a closed book is shorter than its page (theme `coverCut`). A
-- picture that lies over the whole cover (the leather, its look, a gift's
-- ribbon) is drawn in two parts that leave a band of plain leather out
-- (`seam` down), so the brass keeps its shape, and a third part blends
-- the leather under the seam in over the one above it.
-- K.CutTwins(tex, layer, sub) makes the parts; K.CoverArt(tex, file) sets
-- a picture on all three; K.CutCover(c, short, full) lays them out for a
-- cover `short` of its full height `full` shorter (0: whole).
-- =========================================================
function K.CutTwins(tex, layer, sub)
    local parent = tex:GetParent()
    tex:SetDrawLayer(layer, sub)
    tex.lower = parent:CreateTexture(nil, layer, nil, sub)
    tex.blend = parent:CreateTexture(nil, layer, nil, sub + 1)
    tex.lower:Hide()
    tex.blend:Hide()
    -- (the leather under the seam fades in from nothing: needs a client
    -- that fades a texture's alpha; else the parts just meet)
    local okC, top = pcall(CreateColor, 1, 1, 1, 0)
    local okB, bottom = pcall(CreateColor, 1, 1, 1, 1)
    tex.canBlend = okC and okB and tex.blend.SetGradient
        and pcall(tex.blend.SetGradient, tex.blend, "VERTICAL", bottom, top) or false
    return tex
end

function K.CoverArt(tex, file)
    tex:SetTexture(file)
    if tex.lower then tex.lower:SetTexture(file) tex.blend:SetTexture(file) end
end

function K.CutCover(c, short, full)
    local CC = UI.BOOK_THEME.coverCut
    for _, tex in ipairs({ c.leather, c.look, c.gift }) do
        if tex and tex.lower then
            local shown = tex:IsShown()
            tex:ClearAllPoints()
            if (short or 0) <= 0.001 or not shown then
                tex:SetAllPoints(c)
                tex:SetTexCoord(0, 1, 0, 1)
                tex.lower:Hide()
                tex.blend:Hide()
            else
                local s, d, b = CC.seam, short, CC.blend
                tex:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
                tex:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, 0)
                tex:SetHeight(math.max(1, s * full))
                tex:SetTexCoord(0, 1, 0, s)
                local lo = tex.lower
                lo:ClearAllPoints()
                lo:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -s * full)
                lo:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
                lo:SetTexCoord(0, 1, s + d, 1)
                lo:Show()
                local bl = tex.blend
                bl:ClearAllPoints()
                bl:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(s - b) * full)
                bl:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -(s - b) * full)
                bl:SetHeight(math.max(1, b * full))
                bl:SetTexCoord(0, 1, s + d - b, s + d)
                bl:SetShown(tex.canBlend and true or false)
            end
        end
    end
end

do
    local function Text(c, template, size, font, r, g, b)
        local fs = c:CreateFontString(nil, "OVERLAY", template)
        if size then UI.BookFont(fs, font or "body", size) end
        fs:SetJustifyH("CENTER")
        fs:SetTextColor(r, g, b)
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 0.9)
        return fs
    end
    local function Cover(back)
        -- part 7: the cover lies in a window that clips it. Opening, the
        -- window narrows to the spine while the cover stays put, so its
        -- words are never squeezed or drawn outside it
        local clip = CreateFrame("Frame", nil, K.frame)
        clip:SetFrameLevel((K.tome:GetFrameLevel() or 1) + 44)
        if clip.SetClipsChildren then pcall(clip.SetClipsChildren, clip, true) end
        local c = CreateFrame("Button", nil, clip)
        c.clip = clip
        c:SetFrameLevel((K.tome:GetFrameLevel() or 1) + 45)
        -- 0.8.1 part 3: the painted cover (K.FillCovers picks its leather;
        -- fix part 4: the back has its own picture, plain, with no plate)
        c.leather = c:CreateTexture(nil, "BACKGROUND")
        c.leather:SetAllPoints(c)
        K.CutTwins(c.leather, "BACKGROUND", -3)
        K.CoverArt(c.leather, B.Art("cover"))
        -- 0.8.1 fix part 4: what lies over the front: the kind's look (iron
        -- bands, wear) and a gift's ribbon
        if not back then
            c.look = c:CreateTexture(nil, "BACKGROUND", nil, 4)
            c.look:SetAllPoints(c)
            K.CutTwins(c.look, "BACKGROUND", 4)
            c.look:Hide()
            -- (1.0, in-game test: the ribbon's bow lies over the cover's medallion,
            -- as on the Library's shelf, never under it)
            c.gift = c:CreateTexture(nil, "ARTWORK", nil, 5)
            c.gift:SetAllPoints(c)
            K.CutTwins(c.gift, "ARTWORK", 5)
            c.gift:Hide()
        end
        -- part 7: a light cover (light blue, green) is deepened under its
        -- words, so the gold lettering always reads
        c.dim = c:CreateTexture(nil, "BORDER", nil, -1)
        c.dim:SetAllPoints(c)
        c.dim:SetTexture(UI.SOLID_TEX)
        c.dim:SetVertexColor(0, 0, 0, 0)
        c.shade = c:CreateTexture(nil, "BORDER")
        c.shade:SetAllPoints(c)
        c.shade:SetTexture(B.Art("shade"))
        if back then c.shade:SetTexCoord(1, 0, 0, 1) end
        c.shade:SetAlpha(0.30)
        -- 0.8.1: the cover darkens as it swings toward the spine
        c.turn = c:CreateTexture(nil, "OVERLAY", nil, 7)
        c.turn:SetAllPoints(c)
        c.turn:SetTexture(UI.SOLID_TEX)
        c.turn:SetVertexColor(0, 0, 0, 1)
        c.turn:SetAlpha(0)
        -- 0.8.1 part 3: the inside of the cover, marbled endpaper, seen
        -- once the cover has swung past upright (two pages only)
        local inner = CreateFrame("Frame", nil, K.frame)
        inner:SetFrameLevel((K.tome:GetFrameLevel() or 1) + 46)
        inner.paper = inner:CreateTexture(nil, "BACKGROUND")
        inner.paper:SetAllPoints(inner)
        inner.paper:SetTexture(UI.BookArt(UI.BOOK_THEME.endpaper))
        inner.shade = inner:CreateTexture(nil, "ARTWORK")
        inner.shade:SetAllPoints(inner)
        inner.shade:SetTexture(UI.SOLID_TEX)
        inner.shade:SetVertexColor(0, 0, 0, 1)
        inner:Hide()
        c.inner = inner
        ns.WatchFrame(inner, back and "back cover inside" or "front cover inside")
        -- (0.8.1 part 3: the painted cover has its own gold frame and
        -- brass corners)
        -- the title is engraved on the brass plate (K.PlaceCovers sizes it)
        c.title = Text(c, "GameFontNormalLarge", back and 21 or 29, "title", 1, 0.82, 0.25)
        c.title:SetSpacing(2)
        if c.title.SetMaxLines then c.title:SetMaxLines(2) end
        c.sub = Text(c, "GameFontNormal", back and 12 or 14, nil, 0.93, 0.84, 0.62)
        c.flour = c:CreateTexture(nil, "OVERLAY")
        c.flour:SetTexture(B.Art("flourish"))
        c.flour:SetVertexColor(1, 0.86, 0.45)
        c.line = Text(c, "GameFontHighlight", back and 12 or 13, nil, 0.90, 0.82, 0.66)
        c.line:SetSpacing(3)
        c.foot = Text(c, "GameFontHighlightSmall", 11, nil, 0.80, 0.70, 0.52)
        c.hint = Text(c, "GameFontHighlightSmall", 10, nil, 0.72, 0.62, 0.45)
        if not back then
            -- 0.8.0: the story's own line for the front cover
            c.tag = Text(c, "GameFontHighlight", 12, nil, 0.95, 0.88, 0.72)
            c.tag:SetSpacing(3)
            -- 1.0: the cover's few words stand on a small paper card
            -- (a bookplate pasted on the leather), so they read over the
            -- iron bands: the story's line, who penned it and its day
            c.card = c:CreateTexture(nil, "OVERLAY", nil, -4)
            c.card:SetTexture(B.Art("paper"))
            c.card:SetVertexColor(0.96, 0.90, 0.78)
            c.cardShadow = c:CreateTexture(nil, "OVERLAY", nil, -5)
            c.cardShadow:SetTexture(UI.SOLID_TEX)
            c.cardShadow:SetVertexColor(0, 0, 0, 0.45)
            local ink = UI.BOOK_THEME.plateInk or { 0.24, 0.16, 0.09 }
            for _, fs in ipairs({ c.tag, c.line }) do
                fs:SetTextColor(ink[1], ink[2], ink[3])
                fs:SetShadowOffset(0, 0)
            end
            UI.BookFont(c.tag, "italic", 13)
            UI.BookFont(c.line, "body", 12)
            -- 0.8.3: the place's picture pressed in gold under the plate,
            -- and the plate set lower under the iron bands: the same
            -- face a book shows on the Library shelf (UI_CoverFace.lua)
            c.face = UI.coverFace.Make(c, { under = { "BACKGROUND", 1 }, over = { "ARTWORK", 0 } })
        end
        -- what fades as the cover starts to swing
        c.words = { c.title, c.sub, c.flour, c.line, c.foot, c.hint, c.tag, c.gift, c.card, c.cardShadow }
        -- (the face fades with them, each piece at its own strength)
        c:RegisterForClicks("LeftButtonUp")
        -- 0.8.1: the closed back cover is the end of the book: a click puts
        -- it back on its shelf ("Read again" opens it once more)
        if back then
            c:SetScript("OnClick", function() K.PutAway("back cover clicked") end)
            -- (0.8.1 last test: it waits while the mouse is on it, so its
            -- summary can be read)
            c:SetScript("OnEnter", function() K.HoldPutAway() end)
            c:SetScript("OnLeave", function()
                if K.state == "BACK" then K.ArmPutAway(UI.BOOK_THEME.cover.readAgain) end
            end)
            local again = CreateFrame("Button", nil, c)
            again:SetFrameLevel(c:GetFrameLevel() + 2)
            again:SetSize(150, 22)
            again.fs = Text(again, "GameFontHighlight", 13, nil, 1, 0.86, 0.45)
            again.fs:SetPoint("CENTER")
            again.fs:SetText("Read again")
            again:RegisterForClicks("LeftButtonUp")
            again:SetScript("OnEnter", function(self)
                self.fs:SetTextColor(1, 1, 1)
                K.HoldPutAway()
            end)
            again:SetScript("OnLeave", function(self)
                self.fs:SetTextColor(1, 0.86, 0.45)
                if K.state == "BACK" then K.ArmPutAway(UI.BOOK_THEME.cover.readAgain) end
            end)
            again:SetScript("OnClick", function()
                K.HoldPutAway()
                K.OpenCover("BACK")
            end)
            c.again = again
            -- (it fades with the cover's other words as the cover swings)
            c.words.again = again
        else
            c:SetScript("OnClick", function() K.OpenCover("FRONT") end)
        end
        c:EnableMouseWheel(true)
        c:SetScript("OnMouseWheel", function(_, delta) K.Wheel(delta) end)
        -- one move each way: a clock (an Alpha step of 1 to 1, which plays
        -- in game) whose OnUpdate places the cover (K.CoverStep)
        if K.canAnimate then
            for _, k in ipairs({ "fold", "unfold" }) do
                local ag = clip:CreateAnimationGroup()
                local a = ag:CreateAnimation("Alpha")
                a:SetFromAlpha(1)
                a:SetToAlpha(1)
                a:SetDuration(UI.BOOK_THEME.cover.swing)
                -- the time since the play, not GetProgress (seen in game:
                -- a step that never moved)
                ag:SetScript("OnPlay", function() ag.t0 = GetTime() end)
                a:SetScript("OnUpdate", function()
                    local p = math.min(1, (GetTime() - (ag.t0 or GetTime())) / UI.BOOK_THEME.cover.swing)
                    if K.CoverStep then K.CoverStep(c, k == "fold", p) end
                end)
                c[k] = ag
            end
            local side = back and "back cover " or "front cover "
            ns.WatchAnim(c.fold, side .. "opens")
            ns.WatchAnim(c.unfold, side .. "closes")
        end
        c.back = back
        c:Hide()
        return c
    end
    K.front = ns.WatchFrame(Cover(false), "book front cover")
    K.back = ns.WatchFrame(Cover(true), "book back cover")
end

-- A few plain lines from the story's opening (the back cover's summary
-- when the story wrote none of its own)
function K.Blurb(st, info)
    local chapters = K.StoryBody(st, info)
    local para
    for _, ch in ipairs(chapters) do
        if ch.paras[1] then para = ch.paras[1] break end
    end
    if not para then return "" end
    local t = ns.StripColors(para):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("%s+", " ")
    t = t:match("^%s*(.-)%s*$") or ""
    return K.WholeSentences(t, 260)
end

-- 1.0: a text cut into its sentences ("Not all of them meant to stay.")
function K.Sentences(text)
    local out = {}
    text = tostring(text or ""):gsub("%s+", " ")
    local i, from = 1, 1
    while i <= #text do
        local s, e = text:find("[%.!?]+[\"')]*%s+", from)
        -- (a sentence goes on after a quote's own mark: "Run?" said he.)
        while s and not text:sub(e + 1, e + 1):match("[%u%d\"']") do
            s, e = text:find("[%.!?]+[\"')]*%s+", e + 1)
        end
        if not s then
            local rest = text:sub(i):match("^%s*(.-)%s*$")
            if rest ~= "" then out[#out + 1] = rest end
            break
        end
        local piece = text:sub(i, e):match("^%s*(.-)%s*$")
        if piece ~= "" then out[#out + 1] = piece end
        i, from = e + 1, e + 1
    end
    return out
end

-- The first whole sentences of `text`, at most `max` letters (the first
-- one always, cut at a word with a full stop when it alone is longer)
function K.WholeSentences(text, max)
    local out, n = {}, 0
    for _, s in ipairs(K.Sentences(text)) do
        if #out > 0 and n + 1 + #s > max then break end
        out[#out + 1] = s
        n = n + #s + 1
    end
    local t = table.concat(out, " ")
    if #t > max then
        t = (t:sub(1, max):match("^(.*%w)[^%w]*%s") or t:sub(1, max)):gsub("[,;:%-%s]+$", "") .. "."
    end
    return t
end

-- The summary on the back cover: the story's own back-cover words (its
-- AI wrote them), else a few lines from its opening; "" when it has none
function K.BackSummary(st)
    local book = type(st.book) == "table" and st.book or {}
    local text = (book.back or "") ~= "" and ns.StripColors(book.back) or K.Blurb(st, ns.GetBookInfo(st))
    text = (text or ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
    if ns.LevelMarkers then text = ns.LevelMarkers(text) end
    return K.WholeSentences(text, UI.BOOK_THEME.backSummary.maxChars)
end

-- The words on both covers of the open book
function K.FillCovers()
    local o = ns.state.bookOpen or {}
    -- 0.8.1 part 3: the painted cover nearest the book's colour, its
    -- title in dark ink on the brass plate (gold on a dark plate); fix
    -- part 4: its own plain back
    local cover = UI.BookCover(B.BookRawColor(o))
    local T = UI.BOOK_THEME
    local ink = cover.darkPlate and T.plateGold or T.plateInk
    K.CoverArt(K.front.leather, UI.BookArt(cover.file))
    K.CoverArt(K.back.leather, UI.BookArt(cover.back or cover.file))
    K.coverNow = cover
    for _, c in ipairs({ K.front, K.back }) do
        c.leather:SetVertexColor(1, 1, 1)
        c.dim:SetVertexColor(0, 0, 0, 0)
        c.title:SetTextColor(ink[1], ink[2], ink[3])
        if cover.darkPlate then
            c.title:SetShadowColor(0, 0, 0, 0.9)
            c.title:SetShadowOffset(1, -1)
        else
            -- engraved: a little light under the cut
            c.title:SetShadowColor(1, 0.93, 0.70, 0.45)
            c.title:SetShadowOffset(0, -1)
        end
    end
    local F, Bk = K.front, K.back
    local st = o.kind ~= "chronicle" and ns.FindStory(o.id)
    -- 0.8.1 fix part 4: the front's look by the story's kind, and a
    -- gift's ribbon
    local kind = st and ((st.kind == "dungeon" or st.kind == "raid") and st.kind or "world")
    local look = kind and T.looks[kind]
    if look then K.CoverArt(F.look, UI.BookArt(look)) F.look:Show() else F.look:Hide() end
    -- (K.PlaceCovers lays the face out: it knows the cover's size)
    F.faceCover, F.faceLook, F.faceIcon = cover, look, nil
    local gift = st and st.shared and T.looks.gift
    if gift then K.CoverArt(F.gift, UI.BookArt(gift)) F.gift:Show() else F.gift:Hide() end
    local key = cover.file .. "|" .. tostring(look) .. "|" .. tostring(gift)
    if K.coverKey ~= key then
        ns.Debug("ui", "book cover: " .. cover.file .. (cover.darkPlate and " (gold title)" or "") ..
            ", back " .. tostring(cover.back) .. ", look " .. tostring(look or "none") .. (gift and ", gift ribbon" or ""))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("book cover", cover.file .. " / " .. tostring(cover.back) .. " / " .. tostring(look or "none") .. (gift and " / gift" or "")) end
    end
    K.coverKey = key
    -- the back cover: the story's summary in gold over the pressed stamp
    -- (0.8.1 last test: it was only on the last page), and its way out
    Bk.title:SetText("")
    for _, fs in ipairs({ Bk.sub, Bk.line, Bk.foot }) do fs:SetText("") end
    Bk.flour:Hide()
    Bk.hint:SetText("Click to put it back on its shelf")
    local back = st and K.BackSummary(st)
    -- (1.0: in the cover's own quiet ink; K.PlaceCovers fits it at the top)
    local sc = cover.summary or { 0.90, 0.82, 0.66 }
    Bk.line:SetTextColor(sc[1], sc[2], sc[3])
    Bk.line:SetShadowColor(0, 0, 0, 0.75)
    Bk.summary = back
    if back and back ~= "" then
        Bk.line:SetText(back)
        Bk.flour:Show()
    end
    if not st then
        local ch = o.kind == "chronicle" and ns.FindChronicle and ns.FindChronicle(o.id)
        local name = ch and ch.title or ""
        F.title:SetText(name)
        for _, fs in ipairs({ F.sub, F.line, F.foot, F.tag }) do fs:SetText("") end
        return
    end
    local info = ns.GetBookInfo(st)
    local name = ns.StripColors(info.name or "")
    local place = ns.BookPlace(info)
    F.title:SetText(name)
    F.sub:SetText(place)
    local icon = ns.GetAdventureIcon(st)
    F.faceIcon = icon
    if F.iconShown ~= icon then
        F.iconShown = icon
        ns.Debug("ui", "cover stamp: " .. tostring(icon):gsub("^.*\\", ""))
    end
    -- 1.0 (in-game test: "remove this for good, keep it clean"): no card,
    -- no cover line and no day on the front: only the title, the place and
    -- the cover's own art (who penned a gift is on its title page).
    F.line:SetText("")
    F.foot:SetText("")
    F.hint:SetText("")
    F.tag:SetText("")
    if K.PlaceCard then K.PlaceCard() end
end

-- 1.0: the front's paper card, fitted round its words (none: no card)
function K.PlaceCard()
    local F = K.front
    if not (F and F.card) then return end
    local tagT, lineT = F.tag:GetText() or "", F.line:GetText() or ""
    if tagT == "" and lineT == "" then
        F.card:Hide() F.cardShadow:Hide()
        return
    end
    local function H(fs, t) return t ~= "" and ((fs.GetStringHeight and tonumber(fs:GetStringHeight())) or 14) or 0 end
    local function W(fs, t)
        if t == "" then return 0 end
        local w = fs.GetUnboundedStringWidth and tonumber(fs:GetUnboundedStringWidth()) or 0
        return math.min(w, tonumber(fs:GetWidth()) or w)
    end
    local padX, padY, gap = 16, 9, (tagT ~= "" and lineT ~= "") and 6 or 0
    local w = math.max(W(F.tag, tagT), W(F.line, lineT)) + padX * 2
    local h = H(F.tag, tagT) + H(F.line, lineT) + gap + padY * 2
    F.card:ClearAllPoints()
    F.card:SetPoint("BOTTOM", F.line, "BOTTOM", 0, -padY - (lineT == "" and 0 or 0))
    F.card:SetSize(math.max(60, w), math.max(20, h))
    F.cardShadow:ClearAllPoints()
    F.cardShadow:SetPoint("TOPLEFT", F.card, "TOPLEFT", 2, -2)
    F.cardShadow:SetPoint("BOTTOMRIGHT", F.card, "BOTTOMRIGHT", 2, -3)
    F.card:Show() F.cardShadow:Show()
end

-- Where the covers lie: the front over the right-hand page, the back over
-- the left (one page: over the whole book), and their words
-- Lays cover `c` at x, y (from the top left of the book's room, K.area),
-- w wide and h high, and its window `vis` wide, pinned at its spine side
-- (front: left, back: right)
function K.CoverRect(c, x, w, vis, y, h, short)
    local clip = c.clip
    y, h = y or 0, math.max(1, h or K.tome:GetHeight() or 400)
    -- (1.0: a closed book is shorter than its page, the same middle)
    local full = h
    short = short or 0
    if short > 0 then
        y = y + h * short / 2
        h = math.max(1, h * (1 - short))
    end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", K.area, "TOPLEFT", x, -y)
    c:SetSize(math.max(1, w), h)
    clip:ClearAllPoints()
    local pinX = (c.back and not K.single) and (x + w) or x
    local pin = (c.back and not K.single) and "RIGHT" or "LEFT"
    clip:SetPoint("TOP" .. pin, K.area, "TOPLEFT", pinX, -y)
    clip:SetSize(math.max(1, vis or w), h)
    K.CutCover(c, short, full)
end

-- Where a cover lies: x, width, y and height (from the top left of the
-- book's room) for a closed book (in the middle of its room, in its own
-- shape: K.Fit) or an open one (its own half of the book; one page: over
-- the whole book)
function K.CoverSpot(c, closed)
    local f = K.Fit()
    if closed then
        -- (a closed front may lie a little right: K.FrontNudge, from the
        -- short tale's card beside it)
        local dx = (not c.back and K.FrontNudge) and (tonumber(K.FrontNudge()) or 0) or 0
        -- (never past the window's right edge)
        dx = math.max(0, math.min(dx, (f.aw or 0) - f.cx - f.cw))
        return f.cx + dx, f.cw, f.cy, f.ch
    end
    if K.single then return f.x, f.w, f.y, f.h end
    local half = math.floor(f.w / 2)
    return f.x + (c.back and 0 or half), half, f.y, f.h
end

-- 1.0 (the author's pick): the back cover's summary at the top, never over
-- the round stamp in the middle. It fits between the theme's `top` and
-- `bottom` (with its flourish): the largest size that holds all of it,
-- else one sentence less, and so on; the flourish goes when even one
-- sentence needs its room. cw, h: the closed cover's full size.
function K.PlaceSummary(cw, h, w)
    local Bk = K.back
    local BS = UI.BOOK_THEME.backSummary
    local fs = Bk.line
    if fs.SetMaxLines then fs:SetMaxLines(0) end
    fs:ClearAllPoints()
    fs:SetPoint("TOP", Bk, "TOP", 0, -math.floor(h * BS.top))
    fs:SetWidth(math.min(w, cw * BS.width))
    Bk.flour:ClearAllPoints()
    Bk.flour:SetPoint("TOP", fs, "BOTTOM", 0, -10)
    local text = Bk.summary or ""
    local room = h * (BS.bottom - BS.top)
    local sentences = K.Sentences(text)
    if text == "" or #sentences == 0 then
        fs:SetText("")
        Bk.flour:Hide()
        Bk.fit = nil
        return
    end
    local function Height(t, size)
        UI.BookFont(fs, "italic", size)
        fs:SetText(t)
        return tonumber(fs.GetStringHeight and fs:GetStringHeight()) or 0
    end
    local flourH = 26
    for n = #sentences, 1, -1 do
        local t = table.concat(sentences, " ", 1, n)
        for _, size in ipairs(BS.sizes) do
            local th = Height(t, size)
            if th + flourH <= room or (n == 1 and th <= room) then
                Bk.flour:SetShown(th + flourH <= room)
                Bk.fit = { sentences = n, of = #sentences, size = size, room = math.floor(room) }
                return
            end
        end
    end
    -- (one sentence too long even at the smallest size: its first words)
    local smallest = BS.sizes[#BS.sizes]
    local t = sentences[1]
    while #t > 20 and Height(t, smallest) > room do
        t = (t:match("^(.*%w)[^%w]*%s+%S+$") or t:sub(1, #t - 8)):gsub("[,;:%-%s]+$", "") .. "."
    end
    Height(t, smallest)
    Bk.flour:Hide()
    Bk.fit = { sentences = 1, of = #sentences, size = smallest, room = math.floor(room), cut = true }
end

function K.PlaceCovers()
    local F, Bk = K.front, K.back
    local closed = K.state == "FRONT" or K.state == "BACK"
    local short = closed and UI.BOOK_THEME.coverCut.short or 0
    for _, c in ipairs({ F, Bk }) do
        local x, w, y, h = K.CoverSpot(c, closed)
        K.CoverRect(c, x, w, nil, y, h, short)
    end
    -- (0.8.3: the words are set for the closed cover's own size, which is
    -- no longer always half the open book's: K.Fit)
    local _, cw, _, h = K.CoverSpot(F, true)
    local w = math.max(120, cw - 70)
    for _, c in ipairs({ F, Bk }) do
        for _, fs in ipairs({ c.title, c.sub, c.line, c.foot, c.hint, c.tag }) do
            if fs then fs:SetWidth(w) end
        end
        c.flour:SetSize(math.min(200, w * 0.7), 16)
        c.foot:ClearAllPoints()
        c.foot:SetPoint("BOTTOM", c, "BOTTOM", 0, 50)
        c.hint:ClearAllPoints()
        c.hint:SetPoint("BOTTOM", c, "BOTTOM", 0, 28)
    end
    Bk.again:ClearAllPoints()
    Bk.again:SetPoint("BOTTOM", Bk.hint, "TOP", 0, 2)
    -- 0.8.1 part 3: the title on the brass plate, as large as fits in
    -- two lines; what follows hangs under the plate
    local P = UI.BOOK_THEME.plate
    -- (the front's plate sits lower under the iron bands; the stamp is
    -- laid once the words above it are placed)
    local drop = (F.face and F.faceCover and UI.coverFace.Drops(F.face, F.faceLook)) and UI.BOOK_THEME.plateDrop.by or 0
    for _, c in ipairs({ F, Bk }) do
        local px = c.back and (1 - P[1] - P[3]) or P[1]
        local py = P[2] + (c.back and 0 or drop)
        local pw, ph = cw * P[3] * 0.86, h * P[4] * 0.78
        c.title:ClearAllPoints()
        c.title:SetPoint("CENTER", c, "TOPLEFT", cw * (px + P[3] / 2), -h * (py + P[4] / 2))
        c.title:SetWidth(pw)
        local size = math.floor(math.max(12, math.min(c.back and 22 or 28, ph * 0.62)))
        while size > 11 do
            UI.BookFont(c.title, "title", size)
            local sh = c.title.GetStringHeight and tonumber(c.title:GetStringHeight()) or 0
            local sw = c.title.GetUnboundedStringWidth and tonumber(c.title:GetUnboundedStringWidth()) or 0
            -- one line that fits, or two that fit the plate's height
            -- (0.8.2: and none of it cut. The two lines break between
            -- words, so a long last word could still run off the plate
            -- and end in "...": the type goes on shrinking while it does)
            local cut = c.title.IsTruncated and c.title:IsTruncated()
            if sh <= ph and (sw <= pw * 2 - size or sw == 0) and not cut then break end
            size = size - 1
        end
        c.plateBottom = h * (py + P[4])
    end
    F.sub:ClearAllPoints()
    F.sub:SetPoint("TOP", F, "TOP", 0, -(F.plateBottom + 10))
    K.PlaceSummary(cw, h, w)
    F.flour:ClearAllPoints()
    F.flour:SetPoint("TOP", F.sub, "BOTTOM", 0, -12)

    -- 0.8.3: the place pressed in gold under the plate, clear of the
    -- place's name and the flourish above it
    if F.face and F.faceCover then
        local subH = (F.sub.GetStringHeight and tonumber(F.sub:GetStringHeight())) or 16
        UI.coverFace.Dress(F.face, F.faceCover, F.faceLook, F.faceIcon, cw, h,
            { size = 0.78, minTop = F.plateBottom + 10 + subH + 12 + 16 + 10 })
    end
    F.line:ClearAllPoints()
    F.line:SetPoint("BOTTOM", F, "BOTTOM", 0, 76)
    -- 0.8.0: the cover line sits above the party line, under the icon
    F.tag:ClearAllPoints()
    F.tag:SetPoint("BOTTOM", F.line, "TOP", 0, 6)
    if F.tag.SetMaxLines then F.tag:SetMaxLines(2) end
    -- (the card's words keep inside it, narrower than the cover's)
    for _, fs in ipairs({ F.tag, F.line }) do fs:SetWidth(math.max(100, w - 60)) end
    K.PlaceCard()
    -- a cover at rest: its words shown, no swing shade
    for _, c in ipairs({ F, Bk }) do
        for _, r in pairs(c.words) do r:SetAlpha(1) end
        if c.face then UI.coverFace.Fade(c.face, 1) end
        c.turn:SetAlpha(0)
    end
end

local COVER_ANIMS = { "fold", "unfold" }

-- Stops whatever is moving and shows the book as it should be
function K.Settle()
    -- (the lift-in is left to play out: it ends as the settled book)
    for _, ag in ipairs({ K.leave }) do
        if ag and ag:IsPlaying() then ag:Stop() end
    end
    for _, c in ipairs({ K.front, K.back }) do
        for _, k in ipairs(COVER_ANIMS) do
            if c[k] and c[k]:IsPlaying() then c[k]:Stop() end
        end
        c:SetAlpha(1)
        c.from = nil
        if c.inner then c.inner:Hide() end
    end
    if K.SettleLeaf then K.SettleLeaf() end
    K.frame:SetAlpha(1)
    -- a book stopped on its way back to the shelf is back on the shelf
    if K.leaving then
        K.leaving, K.busy, K.noModels = nil, nil, nil
        K.state = "OPEN"
        K.frame:Hide()
        return
    end
    K.tome:SetAlpha(1)
    local state = K.state or "OPEN"
    -- a cover stopped mid-swing lies where its state says
    if K.sliding then
        K.sliding = nil
        K.PlaceCovers()
    end
    if state == "FRONT" then K.front:Show() else K.front:Hide() end
    if state == "BACK" then K.back:Show() else K.back:Hide() end
    if state == "OPEN" then K.tome:Show() else K.tome:Hide() end
    if K.busy or K.noModels then
        K.busy, K.noModels = nil, nil
        if state == "OPEN" then K.Render() end
    end
end

-- a book hidden mid-animation (the window closed) never hears its
-- animation finish: settle it so it is never left half turned
K.frame:HookScript("OnHide", function()
    if K.busy then K.Settle() end
    if UI.BookMusic then UI.BookMusic(nil) end
end)

-- 0.7.0: the animation check (ns.WatchAnim) logs each run; a handler
-- set here replaces the hook, so it logs too
local function OnDone(ag, fn)
    if not ag then return end
    ag:SetScript("OnFinished", function(self, ...)
        local took = ns.AnimDone and ns.AnimDone(self)
        -- a turn that "finished" at once never played: from then on the
        -- book changes at once instead of half-moving (until /reload)
        if took and took < 0.03 then K.noMotion = true end
        fn(self, ...)
    end)
end

K.OnDone = OnDone

-- One step of a cover's move. p runs 0 to 1 over the clock.
-- Opening: the closed cover slides from the middle to its half, then
-- swings open on the spine (0.8.1: it narrows toward the spine as it
-- turns, darkening, its words fading first) while the pages appear under
-- it. Closing is the same played backward: the cover swings shut over the
-- pages, never a pale sheet fading over them. It no longer leans on a
-- clipping window, which this client did not honour. The 3D scenes wait
-- for the end (K.noModels), so they appear last.
local function Ease(t) return t * t * (3 - 2 * t) end
function K.CoverStep(c, opening, p)
    if not opening then p = 1 - p end
    local CT = UI.BOOK_THEME.cover
    -- (0.8.3: closed, the cover has its own place and size, K.Fit: on its
    -- way to its half of the open book it slides and changes size as one.
    -- c.from: where it lay as the move began; the room may change under it,
    -- the map coming in as the book opens)
    local cx, cw, cy, ch = K.CoverSpot(c, true)
    if c.from then cx, cw, cy, ch = c.from[1], c.from[2], c.from[3], c.from[4] end
    local ox, ow, oy, oh = K.CoverSpot(c, false)
    -- (1.0: closed, the book is shorter than its page: it grows as it opens)
    local cut = UI.BOOK_THEME.coverCut.short or 0
    local resized = math.abs(ow - cw) > 1 or math.abs(oh - ch) > 1 or cut > 0
    local still = K.single and not resized and math.abs(ox - cx) < 1
    local slide = still and 1 or Ease(math.min(1, p / CT.slide))
    local fold = still and Ease(p) or Ease(math.max(0, (p - CT.slide) / (1 - CT.slide)))
    local x = cx + (ox - cx) * slide
    local flat = cw + (ow - cw) * slide
    local y, h = cy + (oy - cy) * slide, ch + (oh - ch) * slide
    -- 0.8.1 part 3: with two pages the cover turns all the way over, its
    -- marbled inside landing on the other half and fading into the pages;
    -- one page: it narrows away to the spine
    local angle = fold * math.pi * (K.single and 0.5 or 1)
    -- 1.0.2: closing two pages, the cover swings shut from upright: played
    -- backward the marbled inside would flash on the left page while the
    -- right page still stands (it only belongs to the opening)
    if not opening and not K.single then angle = angle * 0.5 end
    local w = math.max(1, flat * math.cos(math.min(angle, math.pi / 2)))
    -- the back cover's spine is on its right
    if c.back and not K.single then x = x + (flat - w) end
    K.CoverRect(c, x, w, nil, y, h, cut * (1 - slide))
    local a = math.max(0, 1 - fold * 4)
    -- (a cover that changes size on the way: its words, set for the closed
    -- cover, go as it leaves its place and come as it reaches it)
    if resized then a = a * math.max(0, 1 - slide * 2) end
    for _, r in pairs(c.words) do r:SetAlpha(a) end
    if c.face then UI.coverFace.Fade(c.face, a) end
    c.turn:SetAlpha(math.min(1, fold * 2) * CT.swingShade)
    local inner = c.inner
    if inner then
        if K.single or angle <= math.pi / 2 then
            inner:Hide()
        else
            local iw = math.max(1, ow * -math.cos(angle))
            local spine = c.back and (ox + ow) or ox
            inner:ClearAllPoints()
            inner:SetPoint("TOPLEFT", K.area, "TOPLEFT", c.back and spine or (spine - iw), -oy)
            inner:SetSize(iw, math.max(1, oh))
            -- dark as it rises past upright, lit as it lies down, then
            -- it gives way to the page under it
            inner.shade:SetAlpha(CT.swingShade * (1 - (angle - math.pi / 2) / (math.pi / 2)))
            inner:SetAlpha(math.max(0, math.min(1, (1 - fold) / CT.innerFade)))
            inner:Show()
        end
    end
    K.tome:SetAlpha(math.min(1, fold * 2))
end

-- Shows the book closed, its front or back cover up (no animation)
function K.ShowClosed(which)
    K.state = which
    K.FillCovers()
    K.PlaceCovers()
    K.Settle()
    K.pageText:SetText("|cffd7c4a3" .. (which == "FRONT" and "Cover" or "Back cover") .. "|r")
    -- 0.6.8: a closed story book plays its music too
    local o = ns.state.bookOpen
    if UI.BookMusic then UI.BookMusic(o and o.kind == "story" and ns.FindStory(o.id) or nil) end
    if which == "FRONT" and UI.taleStand and UI.taleStand.SyncChoice then
        UI.taleStand.SyncChoice()
    end
end

-- Shows the pages at once (Contents, a story asked for by name)
function K.ShowOpen(n)
    K.state = "OPEN"
    K.Settle()
    K.at = K.SpreadOf(n or K.at or 1)
    K.Render()
    -- (1.1.0: the party figures on these pages wait until the book has
    -- faded in, see Scene:WaitStep in UI_Scenes.lua)
end

-- From a closed cover to the pages: the cover slides to its side and
-- swings open, the pages fade in under it and the party appears last
function K.OpenCover(which)
    if not K.list or K.state ~= which then return end
    -- (a back cover opened again is not put away a moment later)
    if K.HoldPutAway then K.HoldPutAway() end
    local c = (which == "BACK") and K.back or K.front
    K.Settle()
    K.at = K.SpreadOf(which == "BACK" and #K.list or 1)
    B.Sound("IG_SPELLBOOK_OPEN")
    if not K.Motion() or not c.fold then
        K.state = "OPEN"
        K.PlaceCovers()
        return K.Settle() or K.Render()
    end
    K.state = "OPEN"
    K.sliding = true
    K.busy, K.noModels, K.busySince = true, true, GetTime()
    -- the pages are drawn (without their 3D) but not seen yet
    K.tome:SetAlpha(0)
    K.tome:Show()
    -- (where the closed cover lies now: drawing the pages may bring the
    -- map in beside the book)
    c.from = { K.CoverSpot(c, true) }
    K.Render()
    K.CoverStep(c, true, 0)
    c:Show()
    OnDone(c.fold, function()
        c:Hide()
        if c.inner then c.inner:Hide() end
        K.sliding, c.from = nil, nil
        K.PlaceCovers()
        K.tome:SetAlpha(1)
        K.busy, K.noModels = nil, nil
        K.Render()
    end)
    c.fold:Play()
end

-- From the pages to a closed cover: the pages fade under the cover as it
-- swings shut over them, then it slides to the middle
function K.CloseCover(which, after)
    local c = (which == "BACK") and K.back or K.front
    B.Sound("IG_SPELLBOOK_CLOSE")
    K.Settle()
    K.FillCovers()
    if not K.Motion() or not c.unfold then
        K.ShowClosed(which)
        if which == "BACK" then K.ArmPutAway() end
        if after then after() end
        return
    end
    K.busy, K.noModels, K.busySince = true, true, GetTime()
    K.Render()
    K.sliding = true
    K.CoverStep(c, false, 0)
    c:SetAlpha(1)
    c:Show()
    OnDone(c.unfold, function()
        K.sliding = nil
        K.busy, K.noModels = nil, nil
        K.tome:SetAlpha(1)
        K.ShowClosed(which)
        if which == "BACK" then K.ArmPutAway() end
        if after then after() end
    end)
    c.unfold:Play()
end

-- Closes the book to the shelf in one move: the Library shows under it
-- at once, and the book fades and shrinks a little over it
function K.Close()
    if K.HoldPutAway then K.HoldPutAway() end
    if K.menu then K.menu:Hide() end
    if B.ClosePopups then B.ClosePopups() end
    B.Sound("IG_SPELLBOOK_CLOSE")
    local moving = K.Motion() and K.leave and K.frame:IsVisible()
    K.Settle()
    if K.liftIn and K.liftIn:IsPlaying() then K.liftIn:Stop() end
    if moving then K.leaving = true end
    ns.state.bookView = "SHELF"
    UI.RefreshStoryBook()
    if not moving then return end
    K.busy, K.busySince = true, GetTime()
    OnDone(K.leave, function()
        K.busy, K.leaving = nil, nil
        K.frame:Hide()
        K.frame:SetAlpha(1)
        K.state = "OPEN"
    end)
    K.leave:Play()
    -- part 7: a leave that never hears its end (seen in game: a clear
    -- layer left over the shelf) is ended a moment later
    if C_Timer and C_Timer.After then
        C_Timer.After(0.6, function() if K.leaving then K.Settle() end end)
    end
end

-- A book taken from the shelf lifts in (called when it is first shown)
function K.LiftIn()
    if not K.Motion() or not K.liftIn then return end
    -- part 7: hidden before the first frame, so nothing flashes at full
    -- strength before the fade starts; the book fades in as one piece
    K.frame:SetAlpha(0)
    OnDone(K.liftIn, function() K.frame:SetAlpha(1) end)
    K.liftIn:Play()
end

-- =========================================================
-- 0.8.1: leaving a book. Closed on its back cover it rests a moment
-- (the theme's putAway), then goes back to its shelf by itself, unless
-- the mouse is on "Read again". Each way out is one line in the log.
-- =========================================================
do
    local token = 0
    function K.HoldPutAway()
        token = token + 1
    end

    -- toStudy (1.0.2, the book's x): the close-up shelf under the book
    -- steps aside too, so one click leads back to the study
    function K.PutAway(why, toStudy)
        K.HoldPutAway()
        if not K.frame:IsShown() or K.leaving then return end
        ns.Debug("ui", "book put away: " .. tostring(why or "closed"))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("book put away", why or "closed") end
        K.Close()
        local S = toStudy and UI.shelf
        if S and S.CloseCloseup then S.CloseCloseup() end
    end

    function K.ArmPutAway(secs)
        token = token + 1
        local mine = token
        secs = secs or UI.BOOK_THEME.cover.putAway
        if not (C_Timer and C_Timer.After) then return end
        C_Timer.After(secs, function()
            if mine ~= token or K.state ~= "BACK" or not K.frame:IsVisible() then return end
            local again = K.back and K.back.again
            if again and again:IsVisible() and again:IsMouseOver() then return end
            if K.back:IsVisible() and K.back:IsMouseOver() then return end
            K.PutAway("after its back cover")
        end)
    end
end
