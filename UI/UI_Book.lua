local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE OPEN BOOK (0.6.7): opening a story or a chronicle fills the
-- Story Book with an open book on a dark desk. A story's first page is
-- its title page (the party scene, title, place, date, run, party, tally
-- and its chapters); each chapter then starts on a new page, a boss's
-- panel at the top of the chapter that first names it. A chronicle opens
-- on its cover and contents, then its stories in order, each with its
-- own title page on a left-hand page.
--
-- Pages are measured, not scrolled: K.Paginate lays every item out with
-- the real fonts at the real page size (again after a resize), and
-- K.Render draws the two pages on show. Turn with the Previous / Next
-- arrows under the pages, the mouse wheel, Contents, or a page pulled
-- over by its outer edge. The covers open and close on a clock
-- (UI_BookCovers.lua) and a page turns as a bent sheet
-- (UI_BookMotion.lua; Options: Animations); without them everything
-- simply happens at once.
-- On the paper, story colors are inked darker so they read.
-- 0.8.1 part 3: the book is painted: leather covers with the title on a
-- brass plate, cream paper with its fold and sag, page edges that move
-- as you read, and painted icon buttons. (The ribbons at the foot of the
-- spine of 0.8.1 part 3 are gone again: too like another addon's book.)
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local K = { at = 1, last = {} }
UI.book = K

local GOLD = "|cffffd100"
-- 0.8.1: sizes, type, paper and leather come from the book's theme
local BT = UI.BOOK_THEME
local PAD_X, PAD_GUTTER, PAD_TOP, PAD_BOTTOM = BT.pad.x, BT.pad.gutter, BT.pad.top, BT.pad.bottom
local BORDER = BT.pad.border     -- the leather around the pages
local SPACING = BT.type.spacing  -- between lines of a paragraph
local PARA_GAP = BT.type.paraGap -- between paragraphs
-- shared with the other UI_Book*.lua files
K.GOLD, K.SPACING, K.PARA_GAP, K.PAD_TOP = GOLD, SPACING, PARA_GAP, PAD_TOP
-- (part 4) the ways to turn a page, under the arrows
K.TURN_TIP = "Or click the page, turn the mouse wheel over the book, or take the page by its outer edge and pull it over."
-- (0.8.1 fix: the long slip only the first few times; after that the
-- arrow just says "Next page")
K.TURN_TIP_SHOWS = 3
function K.TurnTip()
    return ns.HintWanted("bookTurn") and K.TURN_TIP or nil
end

-- =========================================================
-- Ink: story colors darkened until they read on parchment
-- =========================================================
do
    local cache = {}
    local function Lin(c) return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
    -- the luminance every colored word is inked to (0.8.1 fix part 4:
    -- darker, 0.03 before; the hue stays)
    local INK_LUM = 0.02
    -- 0.8.3: people, bosses and what the world's people say read a little
    -- brighter than the rest, so a page shows at a glance who is in it
    -- (the author's pick "A, quiet"); everything else stays dark ink
    local BRIGHT_LUM, bright = 0.09, nil
    local function Bright(hex)
        if not bright then
            bright = {}
            for _, c in pairs(ns.CLASS_COLORS or {}) do bright[c:lower()] = true end
            if ns.COLORS then
                if ns.COLORS.boss then bright[ns.COLORS.boss:lower()] = true end
                if ns.COLORS.npcSaid then bright[ns.COLORS.npcSaid:lower()] = true end
            end
        end
        return bright[hex]
    end
    -- 1.0: inks set by hand in the theme are used as they are (the level
    -- beat's ember; what the world's people say)
    local exact
    local function Exact(hex)
        if not exact then
            exact = {}
            local lv = BT.level and BT.level.ember
            if lv then exact[lv:lower()] = lv:lower() end
            if ns.COLORS and ns.COLORS.npcSaid and BT.inks and BT.inks.npcSaid then
                exact[ns.COLORS.npcSaid:lower()] = BT.inks.npcSaid
            end
        end
        return exact[hex]
    end
    function K.Ink(hex)
        hex = hex:lower()
        if cache[hex] then return cache[hex] end
        if Exact(hex) then
            cache[hex] = Exact(hex)
            return cache[hex]
        end
        local lum = Bright(hex) and BRIGHT_LUM or INK_LUM
        local R = tonumber(hex:sub(1, 2), 16) / 255
        local G = tonumber(hex:sub(3, 4), 16) / 255
        local Bl = tonumber(hex:sub(5, 6), 16) / 255
        local hi, lo = math.max(R, G, Bl), math.min(R, G, Bl)
        local sat = hi > 0 and (hi - lo) / hi or 0
        -- 0.6.7, third pass (still hard to see): grays keep their
        -- meaning. Near-whites (prose, spoken words) are the body ink, the
        -- Priest's gray a slate that still stands apart, darker grays a
        -- faded brown.
        if sat < 0.2 then
            local out = (Lin(hi) > 0.7 and "140d05") or (Lin(hi) > 0.42 and "2f3846") or "47372a"
            cache[hex] = out
            return out
        end
        -- every other color keeps its hue at full strength, as dark ink
        -- (yellows turn amber: a dark yellow reads as mud)
        local hue
        if hi == R then hue = ((G - Bl) / (hi - lo)) % 6
        elseif hi == G then hue = (Bl - R) / (hi - lo) + 2
        else hue = (R - G) / (hi - lo) + 4 end
        hue = hue * 60
        if hue >= 40 and hue <= 75 then hue = 32 + (hue - 40) * 0.3 end
        -- (the brighter inks keep some of their own softness)
        sat = lum == INK_LUM and math.max(sat, 0.9) or math.min(math.max(sat, 0.65), 0.92)
        local function Rgb(v)
            local c = v * sat
            local x = c * (1 - math.abs((hue / 60) % 2 - 1))
            local m = v - c
            local r, g, b
            if hue < 60 then r, g, b = c, x, 0
            elseif hue < 120 then r, g, b = x, c, 0
            elseif hue < 180 then r, g, b = 0, c, x
            elseif hue < 240 then r, g, b = 0, x, c
            elseif hue < 300 then r, g, b = x, 0, c
            else r, g, b = c, 0, x end
            return r + m, g + m, b + m
        end
        local v0, v1 = 0, 1
        for _ = 1, 24 do
            local mid = (v0 + v1) / 2
            local r, g, b = Rgb(mid)
            if 0.2126 * Lin(r) + 0.7152 * Lin(g) + 0.0722 * Lin(b) < lum then v0 = mid else v1 = mid end
        end
        local r, g, b = Rgb(v0)
        local out = string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
        cache[hex] = out
        return out
    end
end

    function K.Night() return K.Style().night and true or false end

-- Text in this page style: inked on parchment, as written at night
function K.Inked(text)
    if K.Night() or type(text) ~= "string" then return text end
    return (text:gsub("|c(%x%x)(%x%x%x%x%x%x)", function(a, hex) return "|c" .. a .. K.Ink(hex) end))
end

-- The paper and ink of the page style in Options (the theme's pages; a
-- style a client still has saved that is gone is the first one)
function K.Style()
    return BT.pages[ns.Get("bookPages") or ""] or BT.pages.PARCHMENT
end

-- The paper of a page: the style's picture at its tone (`flip` for a
-- right-hand page)
-- (1.0: the thick book's pages are the ledger's own paper, cut where
-- each page lies on it; `right` is a right-hand page, and one page alone
-- is a right-hand one)
function K.Paper(tex, flip)
    local style = K.Style()
    local tone = style.tone or 1
    local LG = BT.ledger
    if LG then
        tex:SetTexture(LG.tex)
        tex:SetVertexColor(1, 1, 1)
        local x = LG.pages
        if flip or K.single then tex:SetTexCoord(x[2], x[3], 0, 1) else tex:SetTexCoord(x[1], x[2], 0, 1) end
        return
    end
    tex:SetTexture(UI.BookArt(style.tex))
    tex:SetVertexColor(tone, tone * 0.97, tone * 0.92)
    if flip then tex:SetTexCoord(1, 0, 0, 1) else tex:SetTexCoord(0, 1, 0, 1) end
end

-- 1.0: the turning sheet's paper at u (0 at the spine, 1 at its outer
-- edge), as a coordinate across the page's picture
function K.SheetU(u)
    local LG = BT.ledger
    if LG then return LG.pages[2] + u * (LG.pages[3] - LG.pages[2]) end
    return 1 - u
end
function K.SheetArt()
    return BT.ledger and BT.ledger.tex or UI.BookArt(K.Style().tex)
end

-- The color code still open at the end of `text` (to carry over a split)
local function OpenColor(text)
    local open, i = nil, 1
    while true do
        local s = text:find("|", i, true)
        if not s then break end
        local nx = text:sub(s + 1, s + 1)
        if nx == "c" and text:sub(s + 2, s + 9):match("^%x%x%x%x%x%x%x%x$") then
            open = text:sub(s, s + 9)
            i = s + 10
        elseif nx == "r" then
            open = nil
            i = s + 2
        else
            i = s + 1
        end
    end
    return open
end

-- 1.0: the link still open at the end of `text` ("|H...|h" whose words
-- go on past it), so a split carries it over: a level beat or an item's
-- words cut by a page stay one link on both pages
local function OpenLink(text)
    local open, i = nil, 1
    while true do
        local s = text:find("|H", i, true)
        if not s then break end
        local d = text:find("|h", s + 2, true)
        if not d then break end
        local e = text:find("|h", d + 2, true)
        if not e then open = text:sub(s, d + 1) break end
        i = e + 2
    end
    return open
end
K.OpenLink = OpenLink

-- The room the book has: the window under its top bar, less what stands
-- beside it (K.room, the small map) and what lies under it (K.foot, the
-- welcome's caption: K.SetFoot)
function K.AnchorArea()
    K.area:ClearAllPoints()
    K.area:SetPoint("TOPLEFT", K.frame, "TOPLEFT", 12 + (K.room or 0), -38)
    K.area:SetPoint("BOTTOMRIGHT", K.frame, "BOTTOMRIGHT", -12, 12 + (K.foot or 0))
end

-- (the painted icon button, UI.BookIconButton, is in UI_BookTheme.lua:
-- the study's pages use it too)

-- =========================================================
-- The desk, the top bar and the book itself
-- =========================================================
do
    local f = CreateFrame("Frame", nil, B.root)
    f:SetAllPoints(B.root)
    f:SetFrameLevel((B.root:GetFrameLevel() or 1) + 20)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:Hide()
    K.frame = f
    ns.WatchFrame(f, "book")
    -- 0.8.1: the room rests behind an open book
    f:HookScript("OnShow", function() UI.roomMotion.SetCovered("book", true) end)
    f:HookScript("OnHide", function() UI.roomMotion.SetCovered("book", false) end)
    -- 0.8.2: an open book has its own x, so the window's waits
    UI.AddInsideView(function() return f:IsShown() end)
    f:HookScript("OnShow", function()
        UI.SyncCloseButton()
        if K.SyncBar then K.SyncBar() end
    end)
    f:HookScript("OnHide", function() UI.SyncCloseButton() end)
    -- part 7: the book lies in front of the dimmed room (it was a desk)
    K.desk = f:CreateTexture(nil, "BACKGROUND")
    K.desk:SetAllPoints(f)
    K.desk:SetTexture(UI.SOLID_TEX)
    do
        local v = UI.ROOM_THEME.veil
        K.desk:SetVertexColor(v[1], v[2], v[3], v[4])
    end
    B.Vignette(f, 110, 0.80)
    f:SetScript("OnMouseWheel", function(_, delta) K.Wheel(delta) end)
    -- 0.8.1: the top bar and the room around the book move the window
    -- when dragged, and a click in the room beside the book puts it back
    -- (not the pages: Alt + drag moves the window from there)
    UI.DragsWindow(f, "book", function()
        return not ((K.state or "OPEN") == "OPEN" and K.tome:IsShown() and K.tome:IsMouseOver())
    end)
    f:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        if not GetCursorPosition then return end
        self.downX, self.downY = GetCursorPosition()
    end)
    f:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" or not self.downX then return end
        local x, y = GetCursorPosition()
        local moved = math.abs((x or 0) - self.downX) + math.abs((y or 0) - (self.downY or 0))
        self.downX = nil
        if moved > 6 or UI.moving then return end
        if K.ClickBeside() then K.PutAway("click beside the book") end
    end)

    -- 0.8.1 part 3: the top bar is painted icons
    local IS = BT.iconSize
    -- 1.0.2: the top-right x closes Retold at once; a quiet
    -- arrow + "Study" on the left steps back to the study (Escape
    -- still steps back one place at a time)
    K.closeBtn = UI.BookIconButton(f, "close", BT.closeSize or IS)
    K.closeBtn:SetPoint("TOPRIGHT", -6, 0)
    K.closeBtn.tipTitle = GOLD .. "Close|r"
    K.closeBtn.tipText = "Closes Retold. The book button opens it again."
    K.closeBtn:SetScript("OnClick", function() UI.frame:Hide() end)

    do
        local sb = CreateFrame("Button", nil, f)
        sb:SetHeight(32)
        sb:SetPoint("TOPLEFT", f, "TOPLEFT", 36, -5)
        sb.art = sb:CreateTexture(nil, "ARTWORK")
        sb.art:SetTexture(UI.BookArt(BT.icons.prev))
        sb.art:SetSize(22, 22)
        sb.art:SetPoint("LEFT", 4, 0)
        sb.glow = sb:CreateTexture(nil, "OVERLAY")
        sb.glow:SetTexture(UI.BookArt(BT.icons.prev))
        sb.glow:SetAllPoints(sb.art)
        if sb.glow.SetBlendMode then sb.glow:SetBlendMode("ADD") end
        sb.glow:SetAlpha(0)
        sb.text = sb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        UI.BookFont(sb.text, "italic", 17)
        sb.text:SetPoint("LEFT", sb.art, "RIGHT", 6, 0)
        sb.text:SetText("Study")
        sb.text:SetTextColor(0.84, 0.74, 0.54)
        if sb.text.SetShadowOffset then sb.text:SetShadowOffset(1, -1) end
        if sb.text.SetShadowColor then sb.text:SetShadowColor(0, 0, 0, 0.9) end
        local tw = sb.text.GetStringWidth and sb.text:GetStringWidth() or 48
        sb:SetWidth(math.max(92, math.ceil(4 + 22 + 6 + tw + 10)))
        sb.tipTitle = GOLD .. "Back to the study|r"
        sb.tipText = "Puts the book away and goes back to the study. Escape, or a click in the room beside the book, puts it on its shelf."
        local function Rest(self)
            self.art:ClearAllPoints()
            self.art:SetPoint("LEFT", 4, 0)
            self.art:SetVertexColor(1, 1, 1)
            self.text:ClearAllPoints()
            self.text:SetPoint("LEFT", self.art, "RIGHT", 6, 0)
            self.text:SetTextColor(0.84, 0.74, 0.54)
        end
        sb:SetScript("OnEnter", function(self)
            self.glow:SetAlpha(0.35)
            self.text:SetTextColor(1, 0.88, 0.62)
            if self.tipTitle then UI.Tooltip(self, self.tipTitle, self.tipText) end
        end)
        sb:SetScript("OnLeave", function(self)
            self.glow:SetAlpha(0)
            Rest(self)
            UI.HideTooltip()
        end)
        sb:SetScript("OnMouseDown", function(self)
            self.art:ClearAllPoints()
            self.art:SetPoint("LEFT", 5, -1)
            self.art:SetVertexColor(0.82, 0.82, 0.82)
            self.text:SetTextColor(0.72, 0.62, 0.44)
        end)
        sb:SetScript("OnMouseUp", Rest)
        sb:SetScript("OnClick", function() K.PutAway("back to the study", true) end)
        K.studyBtn = sb
    end

    K.menuBtn = UI.BookIconButton(f, "menu", IS)
    K.menuBtn:SetPoint("RIGHT", K.closeBtn, "LEFT", -10, 0)
    K.menuBtn.tipTitle = GOLD .. "Book|r"
    K.menuBtn.tipText = "Share, read outside the game, details, re-import and delete."
    K.tocBtn = UI.BookIconButton(f, "contents", IS)
    K.tocBtn:SetPoint("RIGHT", K.menuBtn, "LEFT", -8, 0)
    K.tocBtn.tipTitle = GOLD .. "Contents|r"
    K.tocBtn.tipText = "Opens the book at its first pages: the story's title page and its chapters."
    K.tocBtn:SetScript("OnClick", function() K.GoTo(1) end)
    -- 0.8.0: the dungeon music, on the book itself (off by default);
    -- 0.8.1 part 3: a speaker, with its waves while the music is on
    K.musicBtn = UI.BookIconButton(f, "mute", IS)
    K.musicBtn:SetPoint("RIGHT", K.tocBtn, "LEFT", -8, 0)
    function K.MusicLabel()
        local on = ns.Get("bookMusic") and true or false
        K.musicBtn:SetIcon(on and "music" or "mute")
        K.musicBtn.tipTitle = GOLD .. "Music: " .. (on and "on" or "off") .. "|r"
        -- 0.8.1: a speaker that is on but can't be heard says why
        local off = on and UI.GameMusicOff and UI.GameMusicOff()
        K.musicBtn.tipText = "Plays the game's own music for the story's place while its book is open: the dungeon's music,"
            .. " or the music of the land it happened in. Click to turn it " .. (on and "off." or "on.")
            .. (off and ("\n|cffff8080You won't hear it: " .. off .. " (System > Sound).|r") or "")
    end
    K.musicBtn:SetScript("OnClick", function(self)
        ns.Set("bookMusic", not ns.Get("bookMusic"))
        K.MusicLabel()
        if self:IsMouseOver() and self.tipTitle then UI.Tooltip(self, self.tipTitle, self.tipText) end
        local st = K.CurrentStory and K.CurrentStory()
        if UI.BookMusic then UI.BookMusic(st) end
    end)
    ns.Listen("setting", function(key) if key == "bookMusic" then K.MusicLabel() end end)
    -- 1.0.1: a new text size lays the open book's pages out again
    ns.Listen("setting", function(key)
        if key == "bookText" and UI.Reflow then pcall(UI.Reflow) end
    end)
    K.pageText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    K.pageText:SetPoint("RIGHT", K.musicBtn, "LEFT", -10, 0)
    K.pageText:SetJustifyH("RIGHT")

    -- 1.0.2: when the two-page short tale stands in front of the book,
    -- the book's own top-bar buttons wait behind it so there is one x
    function K.PlacePageText()
        local mapBtn = UI.wayMap and UI.wayMap.book and UI.wayMap.book.tab
        local anchor = (mapBtn and mapBtn:IsShown()) and mapBtn or K.musicBtn
        K.pageText:ClearAllPoints()
        K.pageText:SetPoint("RIGHT", anchor, "LEFT", -10, 0)
    end
    function K.SyncBar()
        local taleOn = UI.tale and UI.tale.frame and UI.tale.frame:IsShown() and true or false
        local mapBtn = UI.wayMap and UI.wayMap.book and UI.wayMap.book.tab
        if mapBtn and taleOn then mapBtn:Hide() end
        for _, btn in ipairs({ K.studyBtn, K.closeBtn, K.menuBtn, K.tocBtn, K.musicBtn, K.pageText }) do
            if btn then btn:SetShown(not taleOn) end
        end
        K.PlacePageText()
    end

    K.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    K.title:SetPoint("LEFT", K.studyBtn, "RIGHT", 12, 0)
    K.title:SetPoint("RIGHT", K.pageText, "LEFT", -12, 0)
    K.title:SetJustifyH("CENTER")
    K.title:SetWordWrap(false)
    UI.BookFont(K.title, "title", 18)
    K.title:SetShadowOffset(1, -2)
    K.title:SetShadowColor(0, 0, 0, 1)

    -- the book: leather cover, gold corners, two pages
    -- (0.8.3: the room the book has: the window under its top bar, less
    -- what stands beside the book, K.SetRoom. The book lies in it, K.PlaceTome)
    local area = CreateFrame("Frame", nil, f)
    K.area = area
    K.AnchorArea()
    local tome = CreateFrame("Frame", nil, f)
    tome:SetAllPoints(area)
    K.tome = tome
    ns.WatchFrame(tome, "book pages")
    -- (0.8.1 part 3: cut from the book's painted cover, B.ShowBook)
    K.leather = tome:CreateTexture(nil, "BACKGROUND")
    K.leather:SetAllPoints(tome)
    K.leather:SetTexture(B.Art("cover"))
    -- 1.0: the ledger the pages lie on (K.Layout places it)
    if BT.ledger then
        K.ledger = tome:CreateTexture(nil, "BACKGROUND", nil, 2)
        K.ledger:SetTexture(BT.ledger.tex)
    end
    -- the stacks of page edges at the outer sides (K.Edges)
    K.edgeL = tome:CreateTexture(nil, "ARTWORK")
    K.edgeR = tome:CreateTexture(nil, "ARTWORK")
    for _, e in ipairs({ K.edgeL, K.edgeR }) do e:SetTexture(UI.BookArt(BT.edges.tex)) end
    K.edgeL:SetTexCoord(1, 0, 0, 1)
    local shadow = tome:CreateTexture(nil, "BACKGROUND", nil, -2)
    shadow:SetTexture(UI.SOLID_TEX)
    shadow:SetVertexColor(0, 0, 0, 0.55)
    shadow:SetPoint("TOPLEFT", 4, -6)
    shadow:SetPoint("BOTTOMRIGHT", 6, -8)
    -- corners: one texture, turned by its coordinates
    local coords = { { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }
    for _, c in ipairs(coords) do
        local t = tome:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture(B.Art("corner"))
        t:SetSize(36, 36)
        t:SetPoint(c[1], 0, 0)
        t:SetTexCoord(c[2], c[3], c[4], c[5])
    end
    -- a page: its paper, its number and the pools its items are drawn
    -- from (the plain page of UI_BookMotion.lua is one more of these)
    function K.MakePage(level)
        local p = CreateFrame("Frame", nil, tome)
        p:SetFrameLevel((tome:GetFrameLevel() or 1) + level)
        p.bg = p:CreateTexture(nil, "BACKGROUND")
        p.bg:SetAllPoints(p)
        -- 0.8.1 part 3: the fold's shadow, the sag and the light across it
        p.light = p:CreateTexture(nil, "BORDER")
        p.light:SetAllPoints(p)
        p.light:SetTexture(UI.BookArt(BT.pageShade))
        p.num = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.num:SetPoint("BOTTOM", 0, 9)
        UI.BookFont(p.num, "title", BT.type.pageNumber)
        p.fs, p.tex, p.links = {}, {}, {}
        return p
    end
    K.pages = { K.MakePage(2), K.MakePage(2) }
    -- 0.6.7: clear arrows at the bottom of the pages (the dog-eared
    -- corners of the first build went unnoticed); the wheel still turns
    local function Arrow(d)
        local b = UI.BookIconButton(tome, d < 0 and "prev" or "next", BT.arrowSize)
        -- over the pages and the plain page of a turn (38), under the
        -- turning sheets (40 and up), which pass over them (a sheet
        -- takes no clicks, so a click during a turn still lands)
        b:SetFrameLevel((tome:GetFrameLevel() or 1) + 39)
        b.tipTitle = GOLD .. (d < 0 and "Previous page" or "Next page") .. "|r"
        b.tipText = K.TurnTip()
        b:HookScript("OnEnter", function(self)
            if self.tipText ~= K.TURN_TIP then return end
            K.turnTipShows = (K.turnTipShows or 0) + 1
            if K.turnTipShows >= K.TURN_TIP_SHOWS then
                ns.HintDone("bookTurn")
                for _, a in ipairs({ K.prevBtn, K.nextBtn }) do
                    if a and a.tipText == K.TURN_TIP then a.tipText = nil end
                end
            end
        end)
        b:SetScript("OnClick", function() K.Turn(d) end)
        return b
    end
    K.prevBtn, K.nextBtn = Arrow(-1), Arrow(1)

    -- a hidden FontString that measures text for the page layout
    K.measure = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    K.measure:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    K.measure:SetAlpha(0)
    K.measure:SetJustifyH("LEFT")
end

-- The arrows under the pages: on the first and last pages they close
-- the book to its front or back cover (0.6.7)
function K.Arrows(first, last)
    K.prevBtn.tipTitle = GOLD .. (first and "Front cover" or "Previous page") .. "|r"
    K.prevBtn.tipText = first and "Closes the book on its front cover." or K.TurnTip()
    K.nextBtn.tipTitle = GOLD .. (last and "Back cover" or "Next page") .. "|r"
    K.nextBtn.tipText = last and "Closes the book on its back cover." or K.TurnTip()
    K.prevBtn:Enable()
    K.nextBtn:Enable()
    -- 0.8.1 last test: the arrows were missing in game; they show with
    -- every page unless the Book menu lies over it, and the first ones of
    -- a session say in the debug log whether they really showed
    local menu = K.menu and K.menu:IsShown()
    for _, b in ipairs({ K.prevBtn, K.nextBtn }) do b:SetShown(not menu) end
    if not K.arrowsTold and not menu and C_Timer and C_Timer.After then
        K.arrowsTold = true
        C_Timer.After(1, function()
            local b = K.nextBtn
            if not (K.tome and K.tome:IsVisible()) then K.arrowsTold = nil return end
            local seen = b:IsVisible() and "shown" or "NOT shown"
            ns.Debug("ui", string.format("page arrows: %s (level %s over the book's %s, alpha %.2f, %dx%d)", seen,
                tostring(b:GetFrameLevel()), tostring(K.tome:GetFrameLevel()), tonumber(b.GetEffectiveAlpha and b:GetEffectiveAlpha() or 1) or 1,
                math.floor(tonumber(b:GetWidth()) or 0), math.floor(tonumber(b:GetHeight()) or 0)))
            if ns.SelfCheckSeen then ns.SelfCheckSeen("page arrows", seen) end
        end)
    end
end

-- 0.8.1 part 3: the stacks of page edges. The left one grows and the
-- right one shrinks as the reader goes on, like a real book. at: a place
-- between two spreads, for a page on its way over (part 4)
function K.Edges(at)
    local E = BT.edges
    local max = math.max(E.min + 1, math.min(E.max, math.floor((K.pageH or 400) * E.perHeight + 0.5)))
    local n = K.list and #K.list or 1
    local read = n > 1 and math.max(0, math.min(1, ((at or K.at or 1) - 1) / (n - 1))) or 0
    local wl = math.floor(E.min + (max - E.min) * read + 0.5)
    local wr = math.floor(max - (max - E.min) * read + 0.5)
    local l = K.pages[1]
    local r = K.single and l or K.pages[2]
    -- 1.1.0 (seen in game: a pale grey strip stood on the leather at both
    -- outer sides of the open book). The ledger paints its own stacked page
    -- edges, so the extra grey stack drawn beside it is not drawn.
    if K.ledger then
        K.edgeL:Hide()
        K.edgeR:Hide()
        return
    end
    K.edgeL:Show()
    K.edgeR:Show()
    -- (1.0: beside the ledger, on the leather rim, a little in from its
    -- top and bottom)
    local lo, ro, inset = l, r, 1
    if K.ledger then
        lo, ro = K.ledger, K.ledger
        inset = math.floor((K.pageH or 400) * (BT.ledger.edgeInset or 0) + 0.5)
    end
    K.edgeL:ClearAllPoints()
    K.edgeL:SetPoint("TOPRIGHT", lo, "TOPLEFT", 0, -inset)
    K.edgeL:SetPoint("BOTTOMRIGHT", lo, "BOTTOMLEFT", 0, inset)
    K.edgeL:SetWidth(K.single and E.min or wl)
    K.edgeR:ClearAllPoints()
    K.edgeR:SetPoint("TOPLEFT", ro, "TOPRIGHT", 0, -inset)
    K.edgeR:SetPoint("BOTTOMLEFT", ro, "BOTTOMRIGHT", 0, inset)
    K.edgeR:SetWidth(wr)
end

-- =========================================================
-- 0.8.3: the book keeps its shape. Something may stand beside it (the
-- small map: K.SetRoom keeps `px` of the window's left for it). The room
-- left is narrower, and the book is never squeezed into it: the open book
-- is made smaller as a whole until its two pages fit, and a closed book,
-- half as wide, is as large as fits (so it fills the height again).
-- K.Fit says where things lie, from the top left of the room (K.area):
--   x, y, w, h      the open book
--   cx, cy, cw, ch  a closed book (one cover)
-- A page's shape is the one it has with nothing beside the book.
-- =========================================================
function K.Fit()
    local room, foot = K.room or 0, K.foot or 0
    -- (with nothing beside or under it the book is the room itself)
    local src = (room > 0 or foot > 0) and K.area or K.tome
    local aw, ah = src:GetWidth() or 800, src:GetHeight() or 500
    if aw < 2 or ah < 2 then aw, ah = 800, 500 end
    local fullW = aw + room
    local two = (fullW - 2 * BORDER) >= BT.singleBelow
    local shape = (two and fullW / 2 or fullW) / (ah + foot)
    local f = { aw = aw, ah = ah, room = room }
    if room <= 0 and foot <= 0 then
        f.x, f.y, f.w, f.h = 0, 0, aw, ah
    elseif room <= 0 then
        -- (1.1.0: the foot kept free: as tall as the room left, as wide
        -- as that shape allows)
        local per = two and 2 or 1
        f.w = math.min(aw, math.floor(per * shape * ah + 0.5))
        f.h = math.min(ah, math.floor(f.w / per / shape + 0.5))
        f.x, f.y = math.floor((aw - f.w) / 2), 0
    else
        if two and (aw - 2 * BORDER) >= BT.singleBelow then
            f.w = aw
            f.h = math.floor(aw / 2 / shape + 0.5)
            -- (with the foot kept free too: never squeezed)
            if f.h > ah then f.h, f.w = ah, math.floor(2 * shape * ah + 0.5) end
        else
            f.w = math.floor(math.min(aw, shape * ah) + 0.5)
            f.h = math.floor(f.w / shape + 0.5)
        end
        f.h = math.min(ah, f.h)
        f.x, f.y = math.floor((aw - f.w) / 2), math.floor((ah - f.h) / 2)
    end
    -- a closed book lies in the middle of the room it has: beside what
    -- stands there, or in the whole window while the room kept is still
    -- empty (the map only comes as the book opens)
    local left = (room > 0 and not (K.RoomInUse and K.RoomInUse())) and -room or 0
    f.cw = math.floor(math.min(aw - left, shape * ah))
    if room <= 0 and foot <= 0 and two then f.cw = math.floor(aw / 2) end
    f.ch = math.min(ah, math.floor(f.cw / shape + 0.5))
    f.cx, f.cy = left + math.floor((aw - left - f.cw) / 2), math.floor((ah - f.ch) / 2)
    if room <= 0 and foot <= 0 and two then f.cx = math.floor(aw / 4) end
    return f
end

-- Lays the book in its room
function K.PlaceTome()
    local tome = K.tome
    tome:ClearAllPoints()
    if (K.room or 0) <= 0 and (K.foot or 0) <= 0 then
        tome:SetAllPoints(K.area)
        return
    end
    local f = K.Fit()
    tome:SetPoint("TOPLEFT", K.area, "TOPLEFT", f.x, -f.y)
    tome:SetSize(f.w, f.h)
end

-- Keeps `px` of the window's left free beside the book (0: none). Returns
-- whether that changed. The pages are for the caller to lay out again.
function K.SetRoom(px)
    px = math.max(0, math.floor(tonumber(px) or 0))
    if px == (K.room or 0) then return false end
    K.room = px
    K.AnchorArea()
    K.PlaceTome()
    if K.state and K.state ~= "OPEN" and not K.busy and K.PlaceCovers then K.PlaceCovers() end
    return true
end

-- 1.1.0: keeps `px` of the window's foot free under the book (the
-- welcome's caption lies there; 0 gives it back). The book keeps its
-- shape: it is made smaller as a whole, never squeezed. Laid out again
-- at once when it is open.
function K.SetFoot(px)
    px = math.max(0, math.floor(tonumber(px) or 0))
    if px == (K.foot or 0) then return false end
    K.foot = px
    K.AnchorArea()
    K.PlaceTome()
    if K.frame:IsVisible() and ns.state.bookView == "BOOK" and not K.leaving and B.ShowBook then B.ShowBook() end
    return true
end

-- Where the pages sit: two side by side, or one when the window is narrow
function K.Layout()
    K.PlaceTome()
    local w = (K.tome:GetWidth() or 600) - 2 * BORDER
    local h = (K.tome:GetHeight() or 400) - 2 * BORDER
    K.single = w < BT.singleBelow
    local l, r = K.pages[1], K.pages[2]
    l:ClearAllPoints()
    r:ClearAllPoints()
    local LG = BT.ledger
    K.padX = PAD_X
    if LG and K.ledger then
        -- 1.0: the thick book. The ledger lies inside the leather rim,
        -- with room at its sides for the stacks of page edges; each page
        -- is where its paper lies on the ledger (one page: the right one)
        local side = BT.edges.max + 2
        local lw = w - 2 * side
        local x = LG.pages
        local c0 = K.single and x[2] or 0
        local scale = lw / (1 - c0)
        K.ledger:ClearAllPoints()
        K.ledger:SetPoint("TOPLEFT", BORDER + side, -BORDER)
        K.ledger:SetPoint("BOTTOMRIGHT", -(BORDER + side), BORDER)
        K.ledger:SetTexCoord(c0, 1, 0, 1)
        K.ledger:Show()
        local function Page(p, a, b)
            local x0 = BORDER + side + math.floor((a - c0) * scale + 0.5)
            local x1 = BORDER + side + math.floor((b - c0) * scale + 0.5)
            p:SetPoint("TOPLEFT", x0, -BORDER)
            p:SetPoint("BOTTOMLEFT", x0, BORDER)
            p:SetWidth(x1 - x0)
            return x0, x1 - x0
        end
        if K.single then
            local x0, pw = Page(l, x[2], x[3])
            r:Hide()
            K.pageW = pw
            K.turnSpot = { x0, BORDER, pw, h }
        else
            local _, pw = Page(l, x[1], x[2])
            local x0 = Page(r, x[2], x[3])
            r:Show()
            K.pageW = pw
            K.turnSpot = { x0, BORDER, pw, h }
        end
        K.padX = PAD_X + math.floor((LG.padOuter or 0) * lw + 0.5)
        if not K.ledgerTold then
            K.ledgerTold = true
            local said = string.format("%s, pages %dx%d, ledger %dx%d", K.single and "one page" or "two pages", K.pageW, h, lw, h)
            ns.Debug("ui", "thick book: " .. said)
            if ns.SelfCheckSeen then ns.SelfCheckSeen("thick book", said) end
        end
    elseif K.single then
        l:SetPoint("TOPLEFT", BORDER, -BORDER)
        l:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
        r:Hide()
        K.pageW = w
        K.turnSpot = nil
    else
        l:SetPoint("TOPLEFT", BORDER, -BORDER)
        l:SetPoint("BOTTOMRIGHT", K.tome, "BOTTOM", 0, BORDER)
        r:SetPoint("TOPLEFT", K.tome, "TOP", 0, -BORDER)
        r:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
        r:Show()
        K.pageW = math.floor(w / 2)
        K.turnSpot = nil
    end
    K.pageH = h
    K.prevBtn:ClearAllPoints()
    K.prevBtn:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", 10, 5)
    K.nextBtn:ClearAllPoints()
    K.nextBtn:SetPoint("BOTTOMRIGHT", K.single and l or r, "BOTTOMRIGHT", -10, 5)
    -- the text area of a page and its type size
    K.cw = K.pageW - K.padX - PAD_GUTTER
    K.ch = K.pageH - PAD_TOP - PAD_BOTTOM
    K.size = BT.type.body
    for _, at in ipairs(BT.type.grow) do if K.cw > at then K.size = K.size + 1 end end
    -- 1.0.1: Options > Effects > Book text size (the pages flow again)
    K.size = K.size + (BT.type.larger[ns.Get("bookText")] or 0)
    local style = K.Style()
    K.Paper(l.bg)
    K.Paper(r.bg, true)
    -- the fold is at the left page's right side and the right page's left
    if K.single then l.light:SetTexCoord(0, 1, 0, 1) else l.light:SetTexCoord(1, 0, 0, 1) end
    r.light:SetTexCoord(0, 1, 0, 1)
    local lightA = (LG and K.ledger) and (LG.light or 1) or 1
    l.light:SetAlpha((K.single and 0.6 or 1) * lightA)
    r.light:SetAlpha(lightA)
    K.Edges()
    if K.PlaceTurnZones then K.PlaceTurnZones() end
    -- page numbers in a faded ink
    local m = style.muted
    for _, p in ipairs(K.pages) do
        p.num:SetTextColor(tonumber(m:sub(1, 2), 16) / 255, tonumber(m:sub(3, 4), 16) / 255, tonumber(m:sub(5, 6), 16) / 255)
    end
end

-- The x where text starts on a page (the gutter side gets more room)
function K.TextX(side)
    if K.single or side == 2 then return PAD_GUTTER end
    return K.padX or PAD_X
end

-- =========================================================
-- Measuring
-- =========================================================
function K.Measure(text, size, font, width)
    local m = K.measure
    UI.BookFont(m, font or "body", size or K.size)
    m:SetSpacing(SPACING)
    m:SetWidth(width or K.cw)
    m:SetWordWrap(true)
    m:SetText(text or "")
    return math.ceil(m:GetStringHeight() or 0)
end

-- 0.8.1: how wide `text` is on one line
function K.MeasureWidth(text, size, font)
    local m = K.measure
    UI.BookFont(m, font or "body", size or K.size)
    m:SetWidth(0)
    m:SetWordWrap(false)
    m:SetText(text or "")
    local get = m.GetUnboundedStringWidth or m.GetStringWidth
    local ok, w = pcall(get, m)
    return (ok and tonumber(w)) or 0
end

-- The longest start of `text` (whole words) that fits `avail` high (at
-- `width`, or the page's, in `font` or the body face), and the rest;
-- colors carry over the cut
function K.SplitToFit(text, avail, width, font)
    local words = {}
    for w in text:gmatch("%S+") do table.insert(words, w) end
    if #words < 2 then return nil, text end
    local lo, hi = 0, #words - 1
    while lo < hi do
        local mid = math.floor((lo + hi + 1) / 2)
        if K.Measure(table.concat(words, " ", 1, mid), nil, font, width) <= avail then lo = mid else hi = mid - 1 end
    end
    if lo == 0 then return nil, text end
    local head = table.concat(words, " ", 1, lo)
    local tail = table.concat(words, " ", lo + 1)
    local open = OpenColor(head)
    local link = OpenLink(head)
    if open then head = head .. "|r"; tail = open .. tail end
    if link then head = head .. "|h"; tail = link .. tail end
    return head, tail
end

-- =========================================================
-- Showing the book (every Story Book refresh while it is open)
-- =========================================================
local function Signature()
    local o = ns.state.bookOpen
    -- (0.8.3: the room the book lies in too: beside the map the book's own
    -- size is worked out from it, K.Fit)
    local parts = { K.Key(), math.floor(K.tome:GetWidth() or 0), math.floor(K.tome:GetHeight() or 0),
        math.floor(K.area:GetWidth() or 0), math.floor(K.area:GetHeight() or 0), K.room or 0,
        ns.Get("bookPages"), tostring(ns.Get("storyCover")) }
    local stories
    if o.kind == "chronicle" then
        local c = ns.FindChronicle(o.id)
        stories = c and ns.ChronicleStories(c) or {}
        table.insert(parts, c and (c.title .. tostring(c.color) .. tostring(c.cover)) or "")
    else
        stories = { ns.FindStory(o.id) }
    end
    for _, st in ipairs(stories) do
        local info = ns.GetBookInfo(st)
        table.insert(parts, st.id .. ":" .. #(st.story or "") .. ":" .. tostring(info.name) .. tostring(info.party) .. tostring(info.date))
    end
    return table.concat(parts, "|")
end

function B.ShowBook()
    if UI.HideTooltip then UI.HideTooltip() end
    if UI.HideItemTip then UI.HideItemTip() end
    local f = K.frame
    -- opened again while the last book was still going back to the shelf
    if K.leaving then K.Settle() end
    local wasShown = f:IsShown()
    f:Show()
    -- 0.8.1 part 3: the leather around the pages is the book's own
    -- painted cover
    local cover = UI.BookCover(B.BookRawColor(ns.state.bookOpen))
    local cut = BT.leatherCut
    K.leather:SetTexture(UI.BookArt(cover.file))
    K.leather:SetTexCoord(cut[1], cut[2], cut[3], cut[4])
    K.leather:SetVertexColor(1, 1, 1)
    local o = ns.state.bookOpen
    local name
    if o.kind == "chronicle" then
        local c = ns.FindChronicle(o.id)
        name = c and c.title or ""
    else
        local st = ns.FindStory(o.id)
        name = st and ns.StripColors(ns.GetBookInfo(st).name or "") or ""
    end
    K.title:SetText(GOLD .. name .. "|r")
    K.MusicLabel()
    K.Layout()
    local sig = Signature()
    local keyChanged = K.openKey ~= K.Key()
    local changed = sig ~= K.sig or not K.list
    if changed then
        -- keep the reader on the same page through a re-layout
        -- (0.8.0: at the same place in its story, so a resize reopens the
        -- book at the chapter being read)
        local keepStory, keepFirst, keepPart = nil, nil, nil
        if not keyChanged and K.list and K.list[K.at] then
            keepStory = K.list[K.at].storyId
            keepFirst = K.list[K.at].titlePage
            local first, count = K.storyPage and K.storyPage[keepStory], 0
            for _, pg in ipairs(K.list) do if pg.storyId == keepStory then count = count + 1 end end
            if first and count > 1 then keepPart = (K.at - first) / count end
        end
        K.Settle()
        K.Paginate()
        K.sig = sig
        if keyChanged then
            K.at = K.SpreadOf(K.last[K.Key()] or 1)
        elseif keepStory and K.storyPage[keepStory] then
            local to = math.min(K.at, #K.list)
            if keepPart then
                local count = 0
                for _, pg in ipairs(K.list) do if pg.storyId == keepStory then count = count + 1 end end
                to = K.storyPage[keepStory] + math.floor(keepPart * count + 0.5)
            end
            K.at = K.SpreadOf(keepFirst and K.storyPage[keepStory] or to)
        else
            K.at = K.SpreadOf(math.min(K.at, #K.list))
        end
    end
    K.openKey = K.Key()
    -- a story asked for by name (an import, a Story button): its first page
    local jumped = false
    if B.jumpTo and K.storyPage[B.jumpTo] then
        local to = K.SpreadOf(K.storyPage[B.jumpTo])
        jumped = to ~= K.at
        K.at = to
    end
    B.jumpTo = nil
    -- sizes can settle a frame later on the first show: check once more
    if C_Timer and C_Timer.After and not K.recheck then
        K.recheck = true
        C_Timer.After(0, function()
            K.recheck = nil
            if K.frame:IsVisible() and ns.state.bookView == "BOOK" and Signature() ~= K.sig then B.ShowBook() end
        end)
    end
    -- 0.6.7: a book just taken from the shelf (or asked for by
    -- name) lies closed, front cover up; back in the Story Book it stays
    -- as it was left
    if K.animateOpen or keyChanged or not K.state then
        local lift = K.animateOpen
        K.animateOpen = nil
        local want = B.openAtPages
        local page
        if type(want) == "function" and K.list then
            -- 1.1.0: a memory opens at its moment (not found: the front cover)
            local ok, n = pcall(want, K.list)
            page = ok and tonumber(n) or nil
        end
        if want == true and K.list then
            -- 1.0.2: opened from the short tale: straight to the pages
            B.openAtPages = nil
            K.ShowOpen(K.at)
        elseif page then
            B.openAtPages = nil
            K.ShowOpen(page)
        else
            B.openAtPages = nil
            K.ShowClosed("FRONT")
        end
        -- 0.8.1: a soft rustle as the book is taken from its shelf
        if lift then B.Sound("IG_ABILITY_PAGE_TURN") end
        if lift and K.LiftIn then K.LiftIn() end
    elseif K.state ~= "OPEN" then
        if changed then K.ShowClosed(K.state) end
    elseif not wasShown then
        K.Settle()
        K.Render()
    elseif (changed or jumped) and not K.busy then
        K.Render()
    end
    if K.state == "FRONT" and UI.taleStand and UI.taleStand.SyncChoice then
        UI.taleStand.SyncChoice()
    end
end

function B.HideBook()
    -- a book on its way back to the shelf fades out by itself (K.Close)
    if K.leaving then
        if K.menu then K.menu:Hide() end
        return
    end
    if K.frame:IsShown() then K.Settle() end
    K.frame:Hide()
    if K.menu then K.menu:Hide() end
end

-- 0.8.1: is the mouse in the room beside the book (not on its pages,
-- its covers, the top bar or an open menu)?
function K.ClickBeside()
    if K.menu and K.menu:IsShown() then return false end
    if K.busy or K.leaving then return false end
    local tome = K.tome
    if (K.state or "OPEN") == "OPEN" then
        if tome:IsShown() and tome:IsMouseOver() then return false end
    else
        for _, c in ipairs({ K.front, K.back }) do
            if c:IsShown() and c:IsMouseOver() then return false end
        end
    end
    -- the top bar (its title and buttons) is for moving the window
    local top = K.frame:GetTop()
    local y = GetCursorPosition and select(2, GetCursorPosition())
    local scale = K.frame:GetEffectiveScale() or 1
    if top and y and (y / scale) > (K.area:GetTop() or tome:GetTop() or top) then return false end
    return true
end

-- part 7: Escape closes an open book to the shelf (the window stays);
-- a second Escape closes the study
UI.OnEscape(function()
    if ns.state.section == "BOOK" and ns.state.bookView == "BOOK" and K.frame:IsShown() and not K.leaving then
        K.PutAway("Escape")
        return true
    end
end)

-- 0.8.0: while the window's corner is dragged an open book shows only
-- its paper; the pages are laid out once, when the drag ends
UI.AddReflow(function()
    if not (K.frame:IsVisible() and ns.state.bookView == "BOOK") then return end
    if UI.sizing and K.state == "OPEN" and K.list then
        K.Settle()
        K.Layout()
        K.Blank()
        return
    end
    B.ShowBook()
end)
