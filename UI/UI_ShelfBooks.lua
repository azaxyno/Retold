local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- WHAT STANDS ON THE LIBRARY'S BOARDS (0.8.3, the author's approved picture
-- of 3 Dec; the boards themselves: UI_ShelfClose.lua):
--  * a book: the open book's own front cover made small (the painted
--    cover, its look, the title on the plate, the place pressed in gold:
--    UI_CoverFace.lua), every book the same size, with who wrote it and
--    its day on the board's face under it;
--  * a pile: the books a folded place does not show, lying flat, each
--    its own spine from the room turned on its side (title along it,
--    the place's stamp near the foot), with a paper tag saying how many;
--  * the slim upright between two places that share a board;
--  * drag and drop: in "My own order" a book goes where it is dropped,
--    in any order onto a shelf's tab.
-- Every piece stands in the scene: a short dark line where it meets the
-- board, a shadow cast to the left, no outline.
-- A click opens a book, a right-click its menu. Unfinished books are
-- the recordings with no story yet: a click opens one in the Journal.
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local R = UI.room
local T = UI.ROOM_THEME
local CU = T.closeup
local C = S.close
local Face = UI.coverFace

local GOLD = "|cffffd100"
local CONTACT = "Interface\\AddOns\\Retold\\Media\\Room\\contact.png"

-- =========================================================
-- The words on the board under a book
-- =========================================================
-- True when a title already names its place (one holds the other:
-- "Quarry Mine" in "Gol'Bolar Quarry Mine"), so it is said once
function C.SaysPlace(title, place)
    local t, p = tostring(title or ""):lower(), tostring(place or ""):lower()
    if t == "" or p == "" then return false end
    return t:find(p, 1, true) ~= nil or p:find(t, 1, true) ~= nil
end

-- What is said under a book, by the arrangement: where (unless the
-- markers are places; a search match that is not in the title or the
-- place says why instead: "with Kethra"), then who wrote it and its day
-- (no day when the markers are days). In character later: the same
-- names, no game words.
function C.SlipLines(it, f, mode, why)
    local lines = {}
    local w = why and why[it]
    if w and w.field == "friend" then
        lines[#lines + 1] = "with " .. w.value
    elseif w and w.field == "boss" then
        lines[#lines + 1] = w.value
    elseif mode ~= "PLACE" and mode ~= "MANUAL" and f.place ~= "" and not C.SaysPlace(f.title, f.place) then
        lines[#lines + 1] = f.place
    end
    local day = (mode ~= "DATE" and f.time and date) and ns.ShortDay(date("%Y-%m-%d %H:%M", f.time)) or ""
    local by = (f.author and not it.example) and ("by " .. (ns.ShortName(f.author):match("^(%S+)") or f.author)) or ""
    local last = by .. ((by ~= "" and day ~= "") and ", " or "") .. day
    if last ~= "" then lines[#lines + 1] = last end
    return lines
end

-- The one line under a book: the first visit's example says what it is
function C.ByLine(it, f, mode, why)
    if it.example then return "An example book" end
    return table.concat(C.SlipLines(it, f, mode, why), ", ")
end

-- =========================================================
-- A book, cover out
-- =========================================================
local function TileLift(t, by)
    if not t.coverH then return end
    t.art:ClearAllPoints()
    t.art:SetPoint("BOTTOM", t, "TOP", 0, -t.coverH + by)
end

local function MakeTile()
    local t = CreateFrame("Button", nil, C.frame)
    t:SetFrameLevel(C.frame:GetFrameLevel() + 2)
    t.tipAnchor = "ANCHOR_RIGHT"
    t.contact = t:CreateTexture(nil, "BACKGROUND", nil, 1)
    t.contact:SetTexture(CONTACT)
    -- the cover and what lies on it move together (under the mouse)
    t.art = CreateFrame("Frame", nil, t)
    t.shadow = t.art:CreateTexture(nil, "BACKGROUND")
    t.shadow:SetTexture(T.bookcase.shadow.file)
    t.shadow:SetVertexColor(0, 0, 0, 0.75)
    t.cover = t.art:CreateTexture(nil, "ARTWORK", nil, -6)
    t.cover:SetAllPoints(t.art)
    -- (the plate set lower under the iron bands, and the gilt stamp)
    t.face = Face.Make(t.art, { under = { "ARTWORK", -5 }, over = { "ARTWORK", 0 } })
    t.look = t.art:CreateTexture(nil, "ARTWORK", nil, -3)
    t.look:SetAllPoints(t.art)
    t.gift = t.art:CreateTexture(nil, "ARTWORK", nil, 5)
    t.gift:SetAllPoints(t.art)
    t.shine = t.art:CreateTexture(nil, "ARTWORK", nil, 6)
    t.shine:SetAllPoints(t.art)
    t.shine:SetTexture(UI.SOLID_TEX)
    t.shine:SetBlendMode("ADD")
    t.shine:SetVertexColor(1, 0.85, 0.5, 0.10)
    t.shine:Hide()
    -- the title on the cover's plate
    t.title = t.art:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.title:SetJustifyH("CENTER")
    if t.title.SetJustifyV then t.title:SetJustifyV("MIDDLE") end
    -- (Select: a box on the cover, ticked when picked)
    t.box = t.art:CreateTexture(nil, "OVERLAY", nil, 6)
    t.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    t.box:SetSize(22, 22)
    t.box:SetPoint("TOPRIGHT", t.art, "TOPRIGHT", 2, 2)
    t.box:Hide()
    t.tick = t.art:CreateTexture(nil, "OVERLAY", nil, 7)
    t.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    t.tick:SetAllPoints(t.box)
    t.tick:Hide()
    -- who wrote it and its day, on the board's face
    t.by = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.by:SetJustifyH("CENTER")
    t.by:SetTextColor(CU.by[1], CU.by[2], CU.by[3])
    t.by:SetShadowColor(0, 0, 0, 0.9)
    t.by:SetShadowOffset(1, -1)
    -- 1.0.1 (the author: deleting a gift took a menu): a small paper tag on the
    -- book under the mouse, Delete, with the same question as the menu
    t.del = CreateFrame("Button", nil, t.art)
    t.del:SetFrameLevel(t:GetFrameLevel() + 6)
    t.del.paper = C.Paper(t.del, true)
    t.del.fs = t.del:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.del.fs:SetPoint("CENTER")
    t.del.fs:SetTextColor(0.55, 0.12, 0.08)
    t.del:SetPoint("TOPLEFT", t.art, "TOPLEFT", 4, -4)
    t.del:Hide()
    local function DelGone()
        if not (t:IsMouseOver() or t.del:IsMouseOver()) then t.del:Hide() end
    end
    t.del:SetScript("OnEnter", function(self)
        self.fs:SetTextColor(0.80, 0.16, 0.10)
        UI.Tooltip(self, "|cffff8a8aDelete this book|r", "|cffd7c4a3Asks first. Its recording, if it has one, stays in your Journal.|r")
    end)
    t.del:SetScript("OnLeave", function(self)
        self.fs:SetTextColor(0.55, 0.12, 0.08)
        UI.HideTooltip()
        DelGone()
    end)
    t.del:SetScript("OnClick", function(self)
        UI.HideTooltip()
        self:Hide()
        if t.st and not t.st.example then B.DeleteStory(t.st) end
    end)
    t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    t:RegisterForDrag("LeftButton")
    t:SetScript("OnEnter", function(self)
        if C.dragging then return end
        TileLift(self, math.max(2, 4 * R.Unit()))
        self.shine:Show()
        if self.st and not self.st.example and not C.picking then
            UI.BookFont(self.del.fs, "title", C.Pt(11, R.Unit(), 9))
            self.del.fs:SetText("Delete")
            self.del:SetSize(self.del.fs:GetStringWidth() + 14, self.del.fs:GetStringHeight() + 8)
            self.del:Show()
        end
        if self.st then
            B.StoryTip(self, self.st)
        elseif self.adv then
            local adv = self.adv
            local place = adv.instanceName or adv.zone or ""
            UI.Tooltip(self, GOLD .. tostring(adv.title or "Adventure") .. "|r",
                (place ~= "" and (place .. "  -  ") or "") .. (adv.dateStr or adv.startDate or adv.date or ""),
                "|cffd7c4a3No story yet.|r",
                "|cff8f9ba8Click: open it in the Journal and create its story.|r")
        end
    end)
    t:SetScript("OnLeave", function(self)
        TileLift(self, 0)
        self.shine:Hide()
        UI.HideTooltip()
        DelGone()
    end)
    t:SetScript("OnClick", function(self, button)
        UI.HideTooltip()
        C.LetGo()
        if self.adv then
            S.CloseCloseup()
            if UI.OpenRecording then UI.OpenRecording(self.adv.id) end
            return
        end
        local st = self.st
        if not st then return end
        if C.picking then
            if not st.example then
                C.picked[st.id] = (not C.picked[st.id]) or nil
                C.Refresh()
            end
            return
        end
        if button == "RightButton" then
            -- (the first visit's example book has no menu: it is not yours to keep)
            if not st.example then S.OpenShelfMenu(self, nil, st.id) end
            return
        end
        if B.OpenFromShelf then B.OpenFromShelf({ kind = "story", id = st.id }) end
    end)
    t:SetScript("OnDragStart", function(self) C.BeginDrag(self) end)
    t:SetScript("OnDragStop", function(self) C.EndDrag(self) end)
    return t
end

-- Stands the `i`th book in view on its cell of board `r`. Returns the
-- size its title is written at (nil for an unfinished book).
function C.PlaceBook(i, cell, r, M, what, f, mode, why)
    local t = C.tiles[i] or MakeTile()
    C.tiles[i] = t
    local it, u = cell.item, M.u
    local id = tostring(it.id)
    local cw, ch = M.cw, M.ch
    local by = C.BoardY(M, r)
    t.index, t.st, t.adv = cell.at, nil, nil
    t:SetSize(cell.w, ch + M.boardH)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", C.frame, "TOPLEFT", cell.x, -(by - ch))
    local fit, title, line
    if what == "runs" then
        -- an unfinished book is the same piece as on the study's board
        -- (a scroll or a tied bundle by its length, dimmer when old:
        -- UI_ShelfPieces.lua); its name is on the board under it
        t.adv = it
        local file, tint, share, aspect = UI.unfinished.ForLibrary(it)
        cw = cw * T.unfinished.library * share
        ch = cw * aspect
        t.cover:SetTexture(file)
        t.cover:SetVertexColor(tint[1], tint[2], tint[3])
        t.cover:SetTexCoord(0, 1, 0, 1)
        Face.Hide(t.face)
        t.look:Hide()
        t.gift:Hide()
        t.title:Hide()
        title = tostring(it.title or "Adventure")
        line = title
    else
        t.st = it
        -- the open book's own front cover: the painted leather with its
        -- plate, the kind's look over it, a gift's ribbon
        local cover = UI.BookCover(B.SpineOf(it).color)
        local BT = UI.BOOK_THEME
        t.cover:SetTexture(UI.BookArt(cover.file))
        t.cover:SetVertexColor(1, 1, 1)
        t.cover:SetTexCoord(0, 1, 0, 1)
        local look = BT.looks[(it.kind == "dungeon" or it.kind == "raid") and it.kind or "world"]
        if look then t.look:SetTexture(UI.BookArt(look)) t.look:Show() else t.look:Hide() end
        if it.shared then
            t.gift:SetTexture(UI.BookArt(BT.looks.gift))
            t.gift:Show()
        else
            t.gift:Hide()
        end
        local tx, ty, bw, bh = Face.Dress(t.face, cover, look, ns.GetAdventureIcon(it), cw, ch)
        local ink = cover.darkPlate and BT.plateGold or BT.plateInk
        t.title:SetTextColor(ink[1], ink[2], ink[3])
        if cover.darkPlate then
            t.title:SetShadowColor(0, 0, 0, 0.9)
            t.title:SetShadowOffset(1, -1)
        else
            -- engraved: a little light under the cut
            t.title:SetShadowColor(1, 0.93, 0.70, 0.45)
            t.title:SetShadowOffset(0, -1)
        end
        title = f.title
        t.title:ClearAllPoints()
        t.title:SetPoint("CENTER", t.art, "TOPLEFT", tx, -ty)
        local k = cw / (178 * u)
        -- (the whole title when it fits, at a smaller size if need be;
        -- else its first whole words)
        fit = Face.FitTitle(t.title, title, bw, bh,
            math.max(7, CU.sizes.title[1] * u * k), math.max(6, math.floor(CU.sizes.title[2] * u * k)))
        t.title:SetHeight(bh + 2)
        t.title:Show()
        line = C.ByLine(it, f, mode, why)
    end
    t.coverH = ch
    t.art:SetSize(cw, ch)
    TileLift(t, 0)
    t.shadow:ClearAllPoints()
    t.shadow:SetPoint("TOPLEFT", t.art, "TOPLEFT", -cw * 0.20, -ch * 0.03)
    t.shadow:SetPoint("BOTTOMRIGHT", t.art, "BOTTOMRIGHT", -cw * 0.02, 0)
    t.contact:ClearAllPoints()
    t.contact:SetSize(cw * 1.06, math.max(4, 9 * u))
    t.contact:SetPoint("CENTER", t, "TOP", 0, -ch + 1)
    -- the line on the board's face: smaller before it is cut
    local size = C.Pt(CU.sizes.by, u, 9)
    local shown = S.FitLine(t.by, line or "", cell.w + M.gap - 6 * u, size, math.max(8, size - 3), "italic")
    t.by:SetText(shown)
    t.by:ClearAllPoints()
    t.by:SetPoint("CENTER", t, "BOTTOM", 0, M.boardH / 2)
    t.by:SetShown(shown ~= "")
    t.fullTitle, t.line = title, line
    t:SetAlpha(1)
    local pickable = C.picking and t.st and not t.st.example
    t.box:SetShown(pickable and true or false)
    t.tick:SetShown((pickable and C.picked[t.st.id]) and true or false)
    t:Show()
    return fit
end

-- =========================================================
-- A pile: the books a folded place keeps back, lying flat
-- =========================================================
local function MakePile()
    local p = CreateFrame("Button", nil, C.frame)
    p:SetFrameLevel(C.frame:GetFrameLevel() + 2)
    p.tipAnchor = "ANCHOR_RIGHT"
    p.contact = p:CreateTexture(nil, "BACKGROUND", nil, 1)
    p.contact:SetTexture(CONTACT)
    p.books = {}
    for k = 1, CU.pileMost do
        local b = {}
        -- (each book over the one under it: its shadow, its spine, its stamp)
        b.shadow = p:CreateTexture(nil, "ARTWORK", nil, k * 3 - 11)
        b.shadow:SetTexture(CONTACT)
        b.tex = p:CreateTexture(nil, "ARTWORK", nil, k * 3 - 10)
        b.stamp = p:CreateTexture(nil, "ARTWORK", nil, k * 3 - 9)
        b.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.title:SetJustifyH("LEFT")
        b.title:SetWordWrap(false)
        p.books[k] = b
    end
    -- the paper tag standing on the pile: how many more
    p.tag = CreateFrame("Frame", nil, p)
    p.tag:SetFrameLevel(p:GetFrameLevel() + 1)
    p.tag.paper = C.Paper(p.tag, true)
    p.tag.fs = p.tag:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.tag.fs:SetPoint("CENTER")
    p.tag.fs:SetTextColor(CU.paperInk[1], CU.paperInk[2], CU.paperInk[3])
    -- "SHOW ALL" on the board's face under it
    p.act = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.act:SetTextColor(CU.ink[1], CU.ink[2], CU.ink[3])
    p.act:SetShadowColor(0, 0, 0, 0.9)
    p.act:SetShadowOffset(1, -1)
    p.act:SetText("SHOW ALL")
    p.line = p:CreateTexture(nil, "OVERLAY")
    p.line:SetTexture(UI.SOLID_TEX)
    p.line:SetVertexColor(CU.ink[1], CU.ink[2], CU.ink[3], 0.9)
    p.line:SetHeight(1)
    p.line:SetPoint("TOPLEFT", p.act, "BOTTOMLEFT", 0, -1)
    p.line:SetPoint("TOPRIGHT", p.act, "BOTTOMRIGHT", 0, -1)
    p.shine = p:CreateTexture(nil, "OVERLAY", nil, 6)
    p.shine:SetTexture(UI.SOLID_TEX)
    p.shine:SetBlendMode("ADD")
    p.shine:SetVertexColor(1, 0.85, 0.5, 0.08)
    p.shine:Hide()
    p:RegisterForClicks("LeftButtonUp")
    p:SetScript("OnEnter", function(self)
        self.shine:Show()
        local g = self.group
        if g then
            UI.Tooltip(self, GOLD .. self.n .. " more " .. (self.n == 1 and "book" or "books") .. "|r",
                (g.name and g.name ~= "") and ("From " .. g.name .. ".") or nil,
                "|cff8f9ba8Click to show them all.|r")
        end
    end)
    p:SetScript("OnLeave", function(self) self.shine:Hide() UI.HideTooltip() end)
    p:SetScript("OnClick", function(self) UI.HideTooltip() C.Toggle(self.group) end)
    return p
end

-- Stands the `i`th pile in view on its cell of board `r`
function C.PlacePile(i, cell, r, M)
    local p = C.piles[i] or MakePile()
    C.piles[i] = p
    local u = M.u
    local SS = T.spineStamp
    local w = M.slot * CU.pileW
    local by = C.BoardY(M, r)
    p.group, p.n = cell.pile, cell.n
    local n = math.min(#cell.items, CU.pileMost)
    -- (a lying book is its spine's picture turned: as thick as the
    -- picture is wide for its length)
    local bh = w * (96 / 512) * CU.pileLift
    local tagH = math.max(14, 24 * u)
    local high = n * (bh - 1) + tagH + 2 * u
    p:SetSize(cell.w, high + M.boardH)
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", C.frame, "TOPLEFT", cell.x, -(by - high))
    local x0 = (cell.w - w) / 2
    local size = C.Pt(CU.sizes.pile, u, 7)
    for k, b in ipairs(p.books) do
        local it = cell.items[k]
        if k <= n and it then
            local sp = B.SpineOf(it)
            local off = (CU.pileOff[k] or 0) * u
            local y = M.boardH + (k - 1) * (bh - 1)
            b.tex:SetTexture(sp.file)
            -- (turned a quarter: the top of the book to the left)
            pcall(b.tex.SetTexCoord, b.tex, 1, 0, 0, 0, 1, 1, 0, 1)
            b.tex:ClearAllPoints()
            b.tex:SetSize(w, bh)
            b.tex:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", x0 + off, y)
            b.tex:Show()
            b.shadow:ClearAllPoints()
            b.shadow:SetSize(w * 1.04, math.max(4, 8 * u))
            b.shadow:SetPoint("CENTER", b.tex, "BOTTOM", -2 * u, 1)
            b.shadow:Show()
            -- its title pressed along the spine, its place's stamp near
            -- the foot: dull gold on dark leather, ink on pale
            local ink = (sp.light and SS.light or SS.dark)
            local facts = (C.facts and C.facts[it]) or ns.BookFacts(it)
            local from, to = (sp.stamp and sp.stamp[1] or 0.04) + SS.pad, (sp.stamp and sp.stamp[2] or 0.75) - SS.pad
            local words = table.concat(S.SpineWords(facts.title), " ")
            local shown = S.FitLine(b.title, words, w * (to - from), size, math.max(7, size - 2), T.nameFace)
            b.title:SetText(shown)
            b.title:SetTextColor(ink.ink[1], ink.ink[2], ink.ink[3])
            b.title:SetShadowColor(ink.shadow[1], ink.shadow[2], ink.shadow[3], ink.shadow[4])
            b.title:SetShadowOffset(1, -1)
            b.title:ClearAllPoints()
            b.title:SetPoint("LEFT", b.tex, "LEFT", w * from, 0)
            b.title:Show()
            b.stamp:Hide()
            if C.what ~= "runs" then
                local ring = sp.ring or { 0.88, 0.5 }
                local rs = bh * math.max(SS.ringMin, 0.62)
                b.stamp:SetTexture((S.PlaceStamp(it)))
                b.stamp:SetVertexColor(ink.ink[1], ink.ink[2], ink.ink[3])
                b.stamp:ClearAllPoints()
                b.stamp:SetSize(rs, rs)
                b.stamp:SetPoint("CENTER", b.tex, "LEFT", w * ring[1], 0)
                b.stamp:Show()
            end
        else
            b.tex:Hide() b.shadow:Hide() b.stamp:Hide() b.title:Hide()
        end
    end
    p.contact:ClearAllPoints()
    p.contact:SetSize(w * 1.06, math.max(4, 9 * u))
    p.contact:SetPoint("CENTER", p, "BOTTOMLEFT", cell.w / 2, M.boardH + 1)
    -- the tag stands on the top book
    p.tag:ClearAllPoints()
    p.tag:SetSize(w * 0.6, tagH)
    p.tag:SetPoint("BOTTOM", p, "BOTTOM", 0, M.boardH + n * (bh - 1) + 1)
    p.tag.paper:Fit(math.max(2, 4 * u), math.max(2, 3 * u))
    UI.BookFont(p.tag.fs, "label", C.Pt(CU.sizes.tag, u, 8))
    p.tag.fs:SetText(cell.n .. " MORE")
    UI.BookFont(p.act, "label", C.Pt(CU.sizes.act, u, 7))
    p.act:ClearAllPoints()
    p.act:SetPoint("CENTER", p, "BOTTOM", 0, M.boardH / 2 + 1)
    p.shine:ClearAllPoints()
    p.shine:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", x0, M.boardH)
    p.shine:SetSize(w, n * (bh - 1))
    p:Show()
end

-- =========================================================
-- The slim upright between two places on one board
-- =========================================================
local function MakeDivider()
    local f = C.frame
    local d = { tex = f:CreateTexture(nil, "ARTWORK", nil, 1), shadow = f:CreateTexture(nil, "ARTWORK", nil, 0),
        lit = f:CreateTexture(nil, "ARTWORK", nil, 2) }
    C.Upright(d.tex, { CU.woodTint[1] * 1.25, CU.woodTint[2] * 1.25, CU.woodTint[3] * 1.25 })
    C.Fade(d.shadow, "HORIZONTAL", 0, 0.6)
    d.lit:SetColorTexture(1, 0.86, 0.63, 0.28)
    function d:Hide() self.tex:Hide() self.shadow:Hide() self.lit:Hide() end
    function d:IsShown() return self.tex:IsShown() end
    return d
end

function C.PlaceDivider(i, cell, r, M)
    local d = C.dividers[i] or MakeDivider()
    C.dividers[i] = d
    local f, u = C.frame, M.u
    local top = M.top + (r - 1) * M.rowH + 6 * u
    local by = C.BoardY(M, r)
    d.tex:ClearAllPoints()
    d.tex:SetPoint("TOPLEFT", f, "TOPLEFT", cell.x, -top)
    d.tex:SetSize(cell.w, by - top)
    d.shadow:ClearAllPoints()
    d.shadow:SetPoint("TOPRIGHT", d.tex, "TOPLEFT", 0, -8 * u)
    d.shadow:SetPoint("BOTTOMRIGHT", d.tex, "BOTTOMLEFT", 0, 0)
    d.shadow:SetWidth(9 * u)
    d.lit:ClearAllPoints()
    d.lit:SetPoint("TOPRIGHT", d.tex, "TOPRIGHT", 0, 0)
    d.lit:SetPoint("BOTTOMRIGHT", d.tex, "BOTTOMRIGHT", 0, 0)
    d.lit:SetWidth(math.max(1, u))
    d.tex:Show() d.shadow:Show() d.lit:Show()
end

-- =========================================================
-- Drag and drop: in "My own order" a book goes where it is dropped,
-- before the book it is dropped on; in any order it goes onto the shelf
-- whose tab it is dropped on
-- =========================================================
do
    local function Ghost()
        if C.ghost then return C.ghost end
        local g = CreateFrame("Frame", nil, UIParent)
        g:SetFrameStrata("TOOLTIP")
        g.tex = g:CreateTexture(nil, "ARTWORK")
        g.tex:SetAllPoints()
        g:SetScript("OnUpdate", function(self)
            if not GetCursorPosition then return end
            local x, y = GetCursorPosition()
            local sc = UIParent:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / sc, y / sc)
        end)
        g:Hide()
        C.ghost = g
        return g
    end

    -- Where the mouse is in the painting (shares of its width and height)
    local function CursorShare()
        if not GetCursorPosition then return nil end
        local cx, cy = GetCursorPosition()
        local sc = C.frame:GetEffectiveScale() or 1
        local left, top = C.frame:GetLeft(), C.frame:GetTop()
        local W, H = C.Size()
        if not (cx and cy and left and top) then return nil end
        return (cx / sc - left) / W, (top - cy / sc) / H
    end

    -- What lies under a point (shares of the shelf): a shelf's tab on the
    -- top rail ("shelf", its id), or, in "My own order", a place among
    -- the books in view ("place", the index in the shelf the book would
    -- take: before the book it is dropped on; on a pile, before the
    -- pile's first book; past a board's last book, after it)
    function C.DropTarget(x, y)
        if not x then return nil end
        local W, H = C.Size()
        if y < CU.top then
            for _, b in ipairs(C.tabs) do
                local left = b:IsShown() and b:GetLeft()
                local root = C.frame:GetLeft()
                if left and root and not b.runs then
                    local l = (left - root) / W
                    if x >= l and x <= l + (b:GetWidth() or 0) / W then return "shelf", b.shelfId end
                end
            end
            return nil
        end
        if C.mode ~= "MANUAL" or C.what ~= "stories" then return nil end
        local M = C.M
        if not M or y > 1 - CU.foot or x * W < M.left or x > 1 - CU.post then return nil end
        local r = math.max(1, math.min(CU.rows, math.floor((y * H - M.top) / M.rowH) + 1))
        local board
        for k = r, 1, -1 do
            if C.shown[k] then board = C.shown[k] break end
        end
        local total = #(C.items or {})
        if not board then return "place", total + 1 end
        local index
        for _, cell in ipairs(board.cells) do
            if cell.at then
                index = cell.at + (cell.pile and cell.n or 1)
                if x * W < cell.x + cell.w / 2 then index = cell.at break end
            end
        end
        return "place", math.max(1, math.min(index or (total + 1), total + 1))
    end

    function C.BeginDrag(t)
        if (C.what ~= "stories" and C.what ~= "found") or C.picking or not t.st or t.st.example then return end
        UI.HideTooltip()
        UI.CloseMenu()
        local g = Ghost()
        g:SetSize(t.art:GetWidth() or 60, t.art:GetHeight() or 80)
        g.tex:SetTexture(UI.BookArt(UI.BookCover(B.SpineOf(t.st).color).file))
        g:SetAlpha(0.9)
        g:Show()
        TileLift(t, 0)
        t.shine:Hide()
        t:SetAlpha(0.3)
        C.dragging = t.st.id
    end

    -- x, y: where it was dropped (tests pass them; the game reads the mouse)
    function C.EndDrag(t, x, y)
        if C.ghost then C.ghost:Hide() end
        t:SetAlpha(1)
        local sid = C.dragging
        C.dragging = nil
        if not sid then return false end
        if not x then x, y = CursorShare() end
        local kind, where = C.DropTarget(x, y)
        if kind == "shelf" then
            if where == C.shelfId or not ns.MoveStoryToShelf(sid, where) then return false end
            local sh = ns.FindShelf(where)
            B.Sound("IG_ABILITY_PAGE_TURN")
            UI.SetStatus("Moved to " .. tostring(sh and sh.name or "the shelf") .. ".", "good")
            return true
        elseif kind == "place" then
            local index = where
            -- dropped after itself: the gap it left closes
            if t.index and index > t.index then index = index - 1 end
            if index == t.index then return false end
            if not ns.PlaceStory(sid, C.shelfId, index) then return false end
            B.Sound("IG_ABILITY_PAGE_TURN")
            return true
        end
        return false
    end
end
