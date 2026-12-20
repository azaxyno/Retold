local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The tale's Full Book, and the proof of the tale on the window's book
-- (1.4, wave 2, package 2A; split from UI_TaleDesk.lua, which keeps the
-- frame, the head strip and the step back).
--   * Full Book: the chapter book shown inside the main window, on the
--     book's unscaled layer, one click from the Chronicle
--     (TL.OpenFull, TL.BackFromFull, TL.LeaveFull);
--   * what the game really drew, for the self-check: "tale host",
--     "tale head", "drawer clip", "full book", "full book scale" and
--     "click landed" (TL.LogHost, TL.LogFull, TL.WatchClick).
-- =========================================================
local SP = UI.spread
local f = TL.frame
local N = TL.N
local function Note(key, line)
    if ns.SelfCheckNote then ns.SelfCheckNote(key, line) end
    ns.Debug("ui", key .. ": " .. line)
end

-- ---------------------------------------------------------
-- Full Book: the chapter book SEATED on the spread's two pages
-- ---------------------------------------------------------
-- (Pass 1e, 19 Dec) The chapter book (UI_Book.lua) is lent to the
-- spread's flat host "fullbook" (scale 1.0, so nothing is scaled twice)
-- and seated (UI_BookSeat.lua): only its pages are drawn, on the rects of
-- the open book's left and right pages, under the reader's one head strip
-- (UI_TaleReader.lua). No veil, no leather, no top bar, no closed cover.
-- It is given back as it was when the reader leaves. If the seat cannot
-- be made, the reader stays on the Short Tale and the log says why: there
-- is no way back to the old book in the room from here.
TL.FULL_PATH = "seat"
local function BookOf() local K = UI.book return K and K.frame and K.Seat and K or nil end

local function MountBook(flat)
    local K = BookOf()
    if not K then return false end
    if not TL.bookHome then
        TL.bookHome = { parent = K.frame:GetParent(), level = K.frame:GetFrameLevel() }
        -- the reader put the book away (Escape inside the book): back to
        -- the Short Tale
        K.frame:HookScript("OnHide", function()
            if TL.restoring or not TL.bookMounted then return end
            if K.frame:IsShown() then return end
            TL.BackFromFull()
        end)
    end
    K.frame:SetParent(flat)
    K.frame:ClearAllPoints()
    K.frame:SetAllPoints(flat)
    pcall(K.frame.SetFrameLevel, K.frame, (flat:GetFrameLevel() or 0) + 2)
    local l, r = TL.SeatRects()
    local ok, err = pcall(K.Seat, "spread", l, r)
    if not ok or not K.seat then
        ns.Debug("ui", "full book seat failed: " .. tostring(err))
        pcall(K.Seat, nil)
        K.frame:SetParent(TL.bookHome.parent)
        K.frame:ClearAllPoints()
        K.frame:SetAllPoints(TL.bookHome.parent)
        return false, tostring(err or "no seat")
    end
    TL.bookMounted = true
    return true
end

-- the reader's drawer and the map it hosts, put away (leaving Full Book)
local function PutDrawerAway()
    if TL.drawerOpen and TL.CloseDrawer then pcall(TL.CloseDrawer, true, true) end
    local Mp = UI.wayMap
    if Mp and TL.mapHost and Mp.host == TL.mapHost and UI.CloseWay then pcall(UI.CloseWay) end
end

-- gives the chapter book back as it was, put away at once
local function UnmountBook()
    if not TL.bookMounted then return end
    TL.bookMounted = false
    local K, home = BookOf(), TL.bookHome
    if not (K and home) then return end
    TL.restoring = true
    local ok, err = pcall(function()
        if K.menu and K.menu:IsShown() and K.CloseSpread then K.CloseSpread() end
        if K.frame:IsShown() then
            ns.state.bookView = "SHELF"
            if UI.storyBook and UI.storyBook.HideBook then UI.storyBook.HideBook() else K.frame:Hide() end
        end
        K.Seat(nil)
        K.frame:SetParent(home.parent)
        K.frame:ClearAllPoints()
        K.frame:SetAllPoints(home.parent)
        pcall(K.frame.SetFrameLevel, K.frame, home.level)
    end)
    TL.restoring = nil
    if not ok then ns.Debug("ui", "full book given back: " .. tostring(err)) end
end
TL.UnmountBook = UnmountBook

-- leaves the Full Book without opening the tale again
function TL.LeaveFull()
    PutDrawerAway()
    TL.fullOpen, TL.fullReturn = nil, nil
    UnmountBook()
    TL.PlaceHead("tale")
end

-- the whole book, on the spread, at its Title Page
-- (atPages: a function(pages) giving the page, as a memory's Open asks;
-- anything else opens on the Title Page)
function TL.OpenFull(id, atPages)
    if not (id and UI.OpenStoryBook) then
        TL.Loud("Full Book did not open: " .. (id and "no book opener" or "no book chosen"))
        return
    end
    local flat = SP.HostFlat and SP.HostFlat("fullbook")
    if not (flat and BookOf()) then
        TL.FULL_PATH = "none"
        Note("tale reader", "full book not opened: " .. (flat and "no chapter book" or "no flat host") .. "; stays on Short Tale")
        TL.Loud("Full Book did not open: " .. (flat and "no chapter book" or "no flat host"))
        return
    end
    TL.HookEscape()
    if not TL.fullHooked then
        TL.fullHooked = true
        flat:HookScript("OnHide", function()
            if TL.bookMounted then PutDrawerAway() TL.fullOpen, TL.fullReturn = nil, nil UnmountBook() end
            if TL.headWhere == "full" then TL.PlaceHead("tale") end
        end)
    end
    local back = TL.id or id
    -- the drawer of the tale goes away; Full Book lays its own
    if TL.drawerOpen and TL.CloseDrawer then pcall(TL.CloseDrawer, true, true) end
    local ok, why = MountBook(flat)
    if not ok then
        TL.FULL_PATH = "none"
        Note("tale reader", "full book not opened: seat failed (" .. tostring(why) .. "); stays on Short Tale")
        TL.Loud("Full Book did not open: the seat failed (" .. tostring(why) .. ")")
        return
    end
    TL.FULL_PATH = "seat"
    TL.fullReturn = back
    TL.fullOpen = id
    -- the tale steps aside, keeping where it came from
    TL.toFull = true
    if f:IsShown() then f:Hide() end
    TL.toFull = nil
    SP.Open("fullbook")
    TL.PlaceHead("full")
    TL.LayTabs()
    local want = type(atPages) == "function" and atPages or function() return 1 end
    TL.openedAt = type(atPages) == "function" and "asked page" or "title page"
    UI.OpenStoryBook(id, want)
    if TL.SyncReader then TL.SyncReader() end
    if UI.rail and UI.rail.Refresh then UI.rail.Refresh() end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() if TL.fullOpen then TL.LogFull() end end)
    else
        TL.LogFull()
    end
end

-- back to the Short Tale (the tab, Escape, the book put away). True when it did.
function TL.BackFromFull()
    local back = TL.fullReturn or TL.fullOpen
    if not TL.fullOpen then return false end
    PutDrawerAway()
    TL.fullOpen, TL.fullReturn = nil, nil
    UnmountBook()
    TL.PlaceHead("tale")
    if not (back and UI.OpenTale(back)) then
        local from, sec = TL.from, TL.fromSection
        TL.from, TL.fromSection = nil, nil
        if SP.OpenKey() == "fullbook" then SP.Close() end
        if sec and UI.sections and UI.sections[sec] and ns.state.section ~= sec then UI.ShowSection(sec) end
        if from and SP.hosts[from] then SP.Open(from) end
    end
    return true
end

-- ---------------------------------------------------------
-- What the game really drew (self-check: "tale host", "tale head",
-- "full book", "full book scale", "drawer clip", "click landed")
-- ---------------------------------------------------------
-- a frame's rect on the screen in real px ("x,y WxH px", from the top left)
function TL.ScreenRect(fr)
    if not (fr and fr.GetLeft) then return "none" end
    local ok, l, t, w, h, es = pcall(function()
        return fr:GetLeft(), fr:GetTop(), fr:GetWidth(), fr:GetHeight(), fr:GetEffectiveScale()
    end)
    if not ok or not (l and t and w and h and es) then return "unread" end
    return string.format("%d,%d %dx%d px", math.floor(l * es + 0.5), math.floor(t * es + 0.5),
        math.floor(w * es + 0.5), math.floor(h * es + 0.5))
end
-- Sizes three ways (Pass 1e): units, pixels on a 1080-high screen, and
-- the screen's own physical pixels (units x effective scale x H / 768)
function TL.PhysH()
    local GPS = _G.GetPhysicalScreenSize
    if GPS then
        local ok, _, h = pcall(GPS)
        h = ok and tonumber(h)
        if h and h > 0 then return h end
    end
    return 768
end
function TL.Sizes(units, region)
    local es = 1
    pcall(function() es = region:GetEffectiveScale() end)
    es = N(es, 1)
    return string.format("%.1fu / %.1fpx@1080 / %.1fpx@%d", N(units), N(units) * es * 1080 / 768,
        N(units) * es * TL.PhysH() / 768, TL.PhysH())
end
-- a word's face, size, place on the canvas and whether it is the chosen one
local function WordLook(b)
    local fs = b.text
    local okF, file, size = pcall(fs.GetFont, fs)
    local face = okF and tostring(file or "?"):match("([^\\/]+)$") or "?"
    local x, y = "?", "?"
    local c = SP.canvas or f
    pcall(function()
        x = tostring(math.floor(b:GetLeft() - c:GetLeft() + 0.5))
        y = tostring(math.floor(c:GetTop() - b:GetTop() + 0.5))
    end)
    return string.format("%s: %s %s, x %s y %s%s", tostring(b.label), face, TL.Sizes(okF and size or 0, fs), x, y,
        (b.on and ", active" or ""))
end
TL.WordLook = WordLook
-- the head strip: each word shown, its parent and its y, per mode
function TL.LogHead()
    local words = {}
    for _, b in ipairs({ TL.crumb, TL.tabChron, TL.tabFull, TL.linkContents, TL.linkBook }) do
        if b and b:IsShown() then words[#words + 1] = WordLook(b) end
    end
    local y = "?"
    pcall(function() y = tostring(math.floor((SP.canvas or f):GetTop() - TL.head:GetTop() + 0.5)) end)
    local mode = TL.headWhere == "full" and "full" or "short"
    local line = string.format("%s; strip parent %s, y %s; %s", mode,
        TL.head:GetParent() == TL.reader and "reader" or "ELSEWHERE", y,
        #words > 0 and table.concat(words, "; ") or "no words")
    Note("tale head", line)
    Note("tale head " .. mode, line)
end
function TL.LogHost(why)
    local es = 1
    pcall(function() es = f:GetEffectiveScale() end)
    Note("tale host", string.format("%s: layout %s, book scale %.3f, effective %.3f, left page %s, right page %s",
        tostring(why), tostring(TL.layout), N(SP.scale), N(es), TL.ScreenRect(TL.pageL), TL.ScreenRect(TL.pageR)))
    TL.LogHead()
    local cw, ch = 0, 0
    pcall(function() cw, ch = TL.drawerClip:GetWidth(), TL.drawerClip:GetHeight() end)
    Note("drawer clip", string.format("%s, %dx%d, on the reader %s", TL.drawerClips and "yes" or "no",
        math.floor(N(cw) + 0.5), math.floor(N(ch) + 0.5), TL.drawerClip:GetParent() == TL.reader and "yes" or "no"))
    Note("tale reader", string.format("short tale, host %s, old frame shown: %s", tostring(SP.OpenKey and SP.OpenKey()),
        (UI.book and UI.book.frame and UI.book.frame:IsVisible() and not TL.fullOpen) and "YES" or "no"))
end
-- a page's rect against the spread page it should lie on, in real px
local function PageMatch(page, rect)
    local ok, d = pcall(function()
        local c = SP.canvas
        local ces, pes = c:GetEffectiveScale(), page:GetEffectiveScale()
        local ex, ey = (c:GetLeft() + rect.x) * ces, (c:GetTop() - TL.SEAT.top) * ces
        local ew, eh = rect.w * ces, (TL.SEAT.bottom - TL.SEAT.top) * ces
        local px, py, pw, ph = page:GetLeft() * pes, page:GetTop() * pes, page:GetWidth() * pes, page:GetHeight() * pes
        return math.max(math.abs(px - ex), math.abs(py - ey), math.abs(pw - ew), math.abs(ph - eh))
    end)
    if not ok then return "unread", false end
    return string.format("%s vs spread off by %.1f px", TL.ScreenRect(page), d), d <= 2
end
function TL.LogFull()
    local K = BookOf()
    local line, scale = TL.FULL_PATH, "?"
    if K then
        local es, rs = 1, 1
        pcall(function() es = K.frame:GetEffectiveScale() end)
        pcall(function() rs = (SP.canvas or UI.frame):GetEffectiveScale() end)
        scale = string.format("%.3f", N(es))
        line = string.format("%s: frame %s, pages %s, effective scale %.3f (the spread's %.3f)", TL.FULL_PATH,
            TL.ScreenRect(K.frame), TL.ScreenRect(K.tome), N(es), N(rs))
    end
    Note("full book", line)
    Note("full book scale", scale)
    if not (K and K.seat) then
        TL.Loud("Full Book is not seated on the open book")
        return
    end
    if not K.frame:IsVisible() then TL.Loud("Full Book's pages are not showing") end
    local l, okL = PageMatch(K.pages[1], SP.LEFT)
    local r, okR = PageMatch(K.pages[2], SP.RIGHT)
    local pieces, any = K.SeatPieces()
    local n = #(K.list or {})
    Note("tale reader", string.format(
        "full book, host %s; left page %s (%s); right page %s (%s); old pieces: %s; old frame shown: %s; %s; opened on %s",
        tostring(SP.OpenKey and SP.OpenKey()), l, okL and "ok" or "OFF", r, okR and "ok" or "OFF", pieces,
        any and "YES" or "no", TL.PageWords(K.at, n), tostring(TL.openedAt or "?")))
    TL.LogHead()
end

-- Where a click really landed on a button: its rect next to the cursor
-- ("click landed: name, dx, dy" in real px, 0 inside the button), so a
-- shifted click area under a clipping or scrolled frame shows as a large
-- dx or dy. TL.WatchClick(button, name); also UI.WatchClick.
function TL.WatchClick(btn, name)
    if not (btn and btn.HookScript) or btn.clickWatched then return end
    btn.clickWatched = true
    -- (PostClick: a later SetScript("OnClick") of the button keeps it)
    btn:HookScript("PostClick", function(self)
        local ok, line = pcall(function()
            local cx, cy = GetCursorPosition()
            local es = self:GetEffectiveScale()
            local l, r = self:GetLeft() * es, self:GetRight() * es
            local b, t = self:GetBottom() * es, self:GetTop() * es
            local dx = cx < l and (cx - l) or (cx > r and (cx - r) or 0)
            local dy = cy < b and (cy - b) or (cy > t and (cy - t) or 0)
            return string.format("%s, %d, %d (button %d,%d to %d,%d, cursor %d,%d)", tostring(name), math.floor(dx + 0.5),
                math.floor(dy + 0.5), math.floor(l + 0.5), math.floor(b + 0.5), math.floor(r + 0.5), math.floor(t + 0.5),
                math.floor(cx + 0.5), math.floor(cy + 0.5))
        end)
        if ok and line then Note("click landed", line) end
    end)
end
UI.WatchClick = UI.WatchClick or TL.WatchClick
TL.WatchClick(TL.crumb, "adventures link")
TL.WatchClick(TL.tabChron, "short tale tab")
TL.WatchClick(TL.tabFull, "full book tab")
