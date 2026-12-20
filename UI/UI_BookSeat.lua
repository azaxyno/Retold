local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The chapter book's seat on the 1.4 spread (Pass 1e, 19 Dec).
-- Full Book is the chapter book's PAGES laid on the open spread's two
-- pages, and nothing else of the old book: no dark veil or vignette, no
-- leather, ledger, page-edge stacks or shadow, no top bar (title, close,
-- menu, contents, music, page count), no page paper of its own (the
-- spread's paper shows) and never a closed cover.
--   K.Seat("spread", leftRect, rightRect)  seats the book; the rects are in
--       the units of the frame the book fills ({ x, y, w, h } from its top
--       left), so nothing is scaled twice
--   K.Seat(nil)  gives the book its old self back, as it was
--   K.SeatPieces()  every old piece by name with shown yes or no (proof)
-- The book's engine (K.Paginate, K.DrawPage, K.Render, the boss panels,
-- the figures, the title page, the chapters, the end page) is untouched:
-- it measures at the page size the seat gives it. In the seat the pages
-- turn at once (the bent sheet is the old book's paper), the first and
-- last pages never close the book, and the way map never opens beside it
-- (the reader's drawer holds it).
-- Nothing of the old book is deleted: the seat only hides it.
-- =========================================================
local K = UI.book
if not (K and K.frame and K.tome) then return end
local BT = UI.BOOK_THEME

K.seat = nil
local hidden = {}         -- [region] = true: what the seat hid, to give back

local function HideRegions(frame, why)
    if not (frame and frame.GetRegions) then return end
    for _, r in ipairs({ frame:GetRegions() }) do
        local okT, kind = pcall(r.GetObjectType, r)
        if okT and kind == "Texture" and r:IsShown() then
            r:Hide()
            hidden[r] = why
        end
    end
end

-- the old book's buttons and words that stand outside the pages
local function BarPieces()
    local mapTab = UI.wayMap and UI.wayMap.book and UI.wayMap.book.tab
    return { K.closeBtn, K.menuBtn, K.tocBtn, K.musicBtn, K.pageText, K.title, mapTab }
end

-- Where the pages lie in the seat
local function SeatLayout()
    local s = K.seat
    local L, R = s.left, s.right
    local tome = K.tome
    tome:ClearAllPoints()
    tome:SetPoint("TOPLEFT", K.frame, "TOPLEFT", L.x, -L.y)
    tome:SetSize((R.x + R.w) - L.x, math.max(L.h, R.h))
    tome:Show()
    K.single = false
    local l, r = K.pages[1], K.pages[2]
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", tome, "TOPLEFT", 0, 0)
    l:SetSize(L.w, L.h)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", tome, "TOPLEFT", R.x - L.x, -(R.y - L.y))
    r:SetSize(R.w, R.h)
    r:Show()
    K.padX = BT.pad.x
    K.pageW = math.floor(L.w + 0.5)
    K.pageH = math.floor(L.h + 0.5)
    K.cw = K.pageW - K.padX - BT.pad.gutter
    K.ch = K.pageH - BT.pad.top - BT.pad.bottom
    K.size = BT.type.body
    for _, at in ipairs(BT.type.grow) do if K.cw > at then K.size = K.size + 1 end end
    K.size = K.size + (BT.type.larger[ns.Get("bookText")] or 0)
    -- (the spread's own paper shows: no page picture, no fold shade, no number)
    for _, p in ipairs(K.pages) do
        p.bg:Hide()
        p.light:Hide()
        p.num:SetText("")
        p.num:Hide()
    end
    for _, t in ipairs({ K.leather, K.ledger, K.edgeL, K.edgeR }) do if t then t:Hide() end end
    for _, b in ipairs({ K.prevBtn, K.nextBtn }) do b:Hide() end
    local m = (K.Style().muted or "43290f")
    for _, p in ipairs(K.pages) do
        p.num:SetTextColor(tonumber(m:sub(1, 2), 16) / 255, tonumber(m:sub(3, 4), 16) / 255, tonumber(m:sub(5, 6), 16) / 255)
    end
end

-- Seats the book on the spread (where = "spread", two rects) or gives it
-- back (where = nil)
function K.Seat(where, left, right)
    if where and left and right then
        K.seat = { where = where, left = left, right = right }
        -- (once: the old frame's and the book's own pictures go)
        if not K.seatHid then
            K.seatHid = true
            HideRegions(K.frame, "frame")
            HideRegions(K.tome, "book")
            for _, c in ipairs({ K.front, K.back }) do if c then c:Hide() end end
            for _, b in ipairs(BarPieces()) do if b then b:Hide() end end
        end
        if K.menu and K.menu:IsShown() and K.CloseSpread then K.CloseSpread() end
        SeatLayout()
        return true
    end
    if not K.seat then return false end
    K.seat = nil
    K.seatHid = nil
    for r in pairs(hidden) do r:Show() end
    hidden = {}
    for _, p in ipairs(K.pages) do
        p.bg:Show()
        p.light:Show()
        p.num:Show()
    end
    if K.leather then K.leather:Show() end
    if K.menu and K.menu:IsShown() and K.CloseSpread then K.CloseSpread() end
    -- (laid the old way again the next time it shows)
    K.sig = nil
    if K.AnchorArea then K.AnchorArea() end
    if K.PlaceTome then K.PlaceTome() end
    return true
end

-- Every old piece by name, shown yes or no (for "tale reader")
function K.SeatPieces()
    local function Shown(o) return o and o.IsShown and o:IsShown() and "yes" or "no" end
    local veil = "no"
    for r, why in pairs(hidden) do if why == "frame" and r:IsShown() then veil = "yes" end end
    if K.desk and K.desk:IsShown() then veil = "yes" end
    local edges = (K.edgeL and K.edgeL:IsShown() or K.edgeR and K.edgeR:IsShown()) and "yes" or "no"
    local bar = "no"
    for _, b in ipairs(BarPieces()) do if b and b:IsShown() then bar = "yes" end end
    local paper = (K.pages[1].bg:IsShown() or K.pages[2].bg:IsShown()) and "yes" or "no"
    local cover = ((K.front and K.front:IsShown()) or (K.back and K.back:IsShown())) and "yes" or "no"
    local arrows = (K.prevBtn:IsShown() or K.nextBtn:IsShown()) and "yes" or "no"
    local list = {
        { "veil", veil }, { "leather", Shown(K.leather) }, { "ledger", Shown(K.ledger) }, { "edges", edges },
        { "old bar buttons", bar }, { "old paper", paper }, { "old arrows", arrows }, { "cover", cover },
    }
    local any = false
    local words = {}
    for _, e in ipairs(list) do
        words[#words + 1] = e[1] .. " " .. e[2]
        if e[2] == "yes" then any = true end
    end
    return table.concat(words, ", "), any
end

-- ---------------------------------------------------------
-- What the old book does that the seat does not
-- ---------------------------------------------------------
do
    local layout, place, style, motion = K.Layout, K.PlaceTome, K.Style, K.Motion
    function K.Layout(...) if K.seat then return SeatLayout() end return layout(...) end
    function K.PlaceTome(...) if K.seat then return SeatLayout() end return place(...) end
    -- (paper and ink are the parchment style in the seat, whatever Options says)
    function K.Style(...) if K.seat then return BT.pages.PARCHMENT end return style(...) end
    -- (the bent sheet is the old book's paper: in the seat a page turns at once)
    function K.Motion(...) if K.seat then return false end return motion(...) end

    local closed = K.ShowClosed
    function K.ShowClosed(which, ...)
        if K.seat then return K.ShowOpen(which == "BACK" and #(K.list or {}) or 1) end
        return closed(which, ...)
    end
    local closeCover = K.CloseCover
    function K.CloseCover(which, ...)
        if K.seat then return end
        return closeCover(which, ...)
    end
    local turn = K.Turn
    function K.Turn(d, ...)
        if K.seat then
            if not K.list then return end
            if K.state ~= "OPEN" then K.ShowOpen(1) return end
            local target = K.at + d * 2
            if target < 1 or target > #K.list then return end
            return K.Show(target, d)
        end
        return turn(d, ...)
    end
    local arrows = K.Arrows
    function K.Arrows(first, last, ...)
        if K.seat then
            K.prevBtn:Hide()
            K.nextBtn:Hide()
            K.seatEnds = { first = first, last = last }
            return
        end
        return arrows(first, last, ...)
    end
    local bar = K.SyncBar
    function K.SyncBar(...)
        if K.seat then
            for _, b in ipairs(BarPieces()) do if b then b:Hide() end end
            return
        end
        if bar then return bar(...) end
    end
    local beside = K.ClickBeside
    function K.ClickBeside(...)
        if K.seat then return false end
        return beside(...)
    end
    -- the book's menu lies over the pages on the spread's own paper: the
    -- pages under it step aside while it is open
    local openMenu = K.OpenMenu
    if openMenu then
        function K.OpenMenu(...)
            local a, b = openMenu(...)
            if K.seat then
                local M = K.spreadParts
                for _, p in ipairs({ M and M.left, M and M.right }) do
                    if p then p.bg:Hide() p.light:Hide() end
                end
                if M and M.back then M.back:Hide() end
                for _, p in ipairs(K.pages) do p:Hide() end
                K.seatMenu = true
                if K.onSeatRender then pcall(K.onSeatRender) end
            end
            return a, b
        end
        K.menu:HookScript("OnHide", function()
            if not K.seatMenu then return end
            K.seatMenu = nil
            for _, p in ipairs(K.pages) do p:Show() end
            if K.seat then K.prevBtn:Hide() K.nextBtn:Hide() end
            if K.seat and K.Render and K.state == "OPEN" and K.list then K.Render() end
        end)
    end
    -- (what the pages draw tells the reader's foot)
    local render = K.Render
    function K.Render(...)
        local a, b = render(...)
        if K.seat and K.onSeatRender then pcall(K.onSeatRender) end
        return a, b
    end
end

-- the way map never opens beside a seated book: the reader's drawer holds it
do
    local MB = UI.wayMap and UI.wayMap.book
    if MB then
        local run, away = MB.Run, MB.Away
        if run then MB.Run = function(...) if K.seat then return nil end return run(...) end end
        if away then MB.Away = function(...) if K.seat then return true end return away(...) end end
    end
end
