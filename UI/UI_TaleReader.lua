local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The one reader (Pass 1e, 19 Dec): the layer of the open book that
-- shows in BOTH modes, Short Tale and Full Book.
--   * TL.reader: a frame on the spread's canvas, above the tale's pages
--     and above the chapter book's seat; it takes no mouse itself. It
--     shows while the book is open on the tale or on Full Book.
--   * the head strip (TL.head) lies on it at y 52 to 80 and never moves
--     or changes parent: "<- Library" at the far left of the left
--     page, "Short Tale" and "Full Book" at the right end of the left
--     page's head (the chosen one crimson and underlined), and in Full
--     Book "Contents" and "Book" at the right end of the right page's head;
--   * the drawer's clipping frame (TL.drawerClip) lies on it, so the
--     map drawer and the Way Map pull-tab (UI_TaleWayTab.lua) serve both
--     modes;
--   * the foot of Full Book: "<" at the left page's bottom left, ">" at
--     the right page's bottom right, "pages N-M of T" in the middle.
--   * TL.SeatRects(): the two page rects the chapter book is seated on
--     (UI_BookSeat.lua), in the flat host's own units.
-- No hover sentences on any of these words.
-- =========================================================
local SP = UI.spread
local f = TL.frame
local N, Text, Font = TL.N, TL.Text, TL.Font

-- the ink of the reader's words
TL.INK_ON = "781717"      -- crimson: the chosen mode, a link under the mouse
TL.INK_OFF = "2a1d15"     -- espresso: the rest
TL.INK_MUTED = "745c48"
-- the Full Book's pages on the spread: the page rects from y 86, ending
-- where the foot begins; the foot's words sit under them
TL.SEAT = { top = 86, bottom = 730, footY = 734, footH = 26 }
-- the Way Map pull-tab's size (it hangs outside the book's right edge)
TL.WAY_TAB = { w = 40, h = 150, top = 120 }
-- (19 Dec: the Way Map opens outside the book, so the right page keeps its
-- whole width: no lane)
TL.WAY_LANE = 0

-- ---------------------------------------------------------
-- The layer
-- ---------------------------------------------------------
local reader = CreateFrame("Frame", nil, SP.canvas or f)
reader:SetAllPoints(SP.canvas or f)
reader:EnableMouse(false)
pcall(reader.SetFrameLevel, reader, ((SP.canvas and SP.canvas:GetFrameLevel()) or 0) + 200)
reader:Hide()
TL.reader = reader
ns.WatchFrame(reader, "tale reader")
-- (19 Dec) items on the tale's pages and in Full Book are told on the
-- book's parchment slip, not the game's dark tooltip (UI_Tip.lua)
if UI.PaperItemRoot then
    UI.PaperItemRoot(f)
    UI.PaperItemRoot(reader)
    UI.PaperItemRoot(SP.HostFlat and SP.HostFlat("fullbook"))
end

-- The one clipping frame of the book (the engine addendum, 19 Dec): the
-- map drawer slides in it, so nothing of it shows past the book's edge.
-- It covers the whole canvas, takes no mouse, and holds the drawer only.
TL.drawerClip = CreateFrame("Frame", nil, reader)
TL.drawerClip:SetPoint("TOPLEFT", reader, "TOPLEFT", 0, 0)
TL.drawerClip:SetSize(TL.W, TL.H)
TL.drawerClip:EnableMouse(false)
pcall(TL.drawerClip.SetFrameLevel, TL.drawerClip, (reader:GetFrameLevel() or 0) + 2)
TL.drawerClips = false
if TL.drawerClip.SetClipsChildren then TL.drawerClips = pcall(TL.drawerClip.SetClipsChildren, TL.drawerClip, true) end

-- The map drawer's dock (19 Dec): a clipping frame on the OUTSIDE of the
-- book's right edge (the canvas fills RetoldFrame, so this is the window's
-- right edge). The drawer slides out of it beside the book; both pages stay
-- uncovered. It takes no mouse itself.
TL.drawerDock = CreateFrame("Frame", nil, reader)
TL.drawerDock:SetPoint("TOPLEFT", reader, "TOPRIGHT", 0, 0)
TL.drawerDock:SetSize(TL.DRAWER.gap + TL.DRAWER.w, TL.H)
TL.drawerDock:EnableMouse(false)
pcall(TL.drawerDock.SetFrameLevel, TL.drawerDock, (reader:GetFrameLevel() or 0) + 2)
if TL.drawerDock.SetClipsChildren then pcall(TL.drawerDock.SetClipsChildren, TL.drawerDock, true) end

-- shown while the open book holds the tale or Full Book
function TL.SyncReader()
    local key = SP.OpenKey and SP.OpenKey()
    local on = (key == "tale" and f:IsShown()) or (key == "fullbook" and TL.fullOpen ~= nil)
    reader:SetShown(on and true or false)
    if TL.SyncFoot then TL.SyncFoot() end
    if TL.SyncWayTab then TL.SyncWayTab() end
end
f:HookScript("OnShow", function() TL.SyncReader() end)
f:HookScript("OnHide", function() TL.SyncReader() end)
if TL.host then
    TL.host:HookScript("OnShow", function() TL.SyncReader() end)
    TL.host:HookScript("OnHide", function() TL.SyncReader() end)
end
TL.fullHost = SP.HostFlat and SP.HostFlat("fullbook")
if TL.fullHost then
    TL.fullHost:HookScript("OnShow", function() TL.SyncReader() end)
    TL.fullHost:HookScript("OnHide", function() TL.SyncReader() end)
end

-- ---------------------------------------------------------
-- A word link in ink: dark at rest, crimson and underlined under the
-- mouse, no box, no tooltip
-- ---------------------------------------------------------
function TL.InkLink(parent, label, size, onClick, kind)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(TL.HEADSTRIP.h - 2)
    b.text = Text(b, kind or "body", size or 16, "LEFT")
    b.text:SetWordWrap(false)
    b.text:SetPoint("LEFT", b, "LEFT", 2, 0)
    b.under = b:CreateTexture(nil, "ARTWORK")
    b.under:SetTexture(UI.SOLID_TEX)
    b.under:SetVertexColor(0.47, 0.09, 0.09, 1)
    b.under:SetHeight(1)
    b.under:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -1)
    b.under:SetPoint("TOPRIGHT", b.text, "BOTTOMRIGHT", 0, -1)
    b.under:Hide()
    b.fontKind, b.fontSize = kind or "body", size or 16
    function b.SetLabel(l, hot)
        b.label = l
        b.text:SetText("|cff" .. ((hot or b.on) and TL.INK_ON or (b.ink or TL.INK_OFF)) .. l .. "|r")
        local w = math.floor(TL.Unbounded(b.text) + 0.5)
        if w <= 0 then w = 8 * #tostring(l) end
        b:SetWidth(w + 6)
    end
    function b.Refresh()
        Font(b.text, b.fontKind, b.fontSize)
        b.text:SetText("")
        b.SetLabel(b.label)
    end
    b:SetScript("OnEnter", function(self)
        self.SetLabel(self.label, true)
        self.under:Show()
        if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
    end)
    b:SetScript("OnLeave", function(self)
        self.SetLabel(self.label)
        self.under:SetShown(self.on and true or false)
        if ResetCursor then pcall(ResetCursor) end
    end)
    b:SetScript("OnClick", onClick)
    b.SetLabel(label)
    return b
end

-- ---------------------------------------------------------
-- The head strip
-- ---------------------------------------------------------
TL.head = CreateFrame("Frame", nil, reader)
TL.HEAD_W = TL.RIGHT.x + TL.RIGHT.w - TL.LEFT.x
TL.head:SetSize(TL.HEAD_W, TL.HEADSTRIP.h)
TL.head:SetPoint("TOPLEFT", reader, "TOPLEFT", TL.LEFT.x, -TL.HEADSTRIP.y)
pcall(TL.head.SetFrameLevel, TL.head, (reader:GetFrameLevel() or 0) + 40)
-- (the old cream slip of the Full Book's strip is gone: kept as a hidden
-- texture for older callers)
TL.head.slip = TL.head:CreateTexture(nil, "BACKGROUND")
TL.head.slip:Hide()
TL.tabChron = TL.TabButton(TL.head, "Short Tale", nil, "ink")
TL.tabFull = TL.TabButton(TL.head, "Full Book", nil, "ink")
TL.tabShort = TL.tabChron
for _, t in ipairs({ TL.tabChron, TL.tabFull }) do
    t:SetScript("OnEnter", nil)
    t:SetScript("OnLeave", nil)
end
-- back to the Adventures place (a tale, a field note and Full Book; the
-- solo layout has a header of its own, package 2F)
-- (Build 4: the way back a place asked for, "<- Companions", comes first)
TL.crumb = TL.InkLink(TL.head, "<- Library", 16, function() if not TL.ReturnTo(true) then TL.ToAdventures() end end)
-- Full Book's own words on the right page's head
TL.linkContents = TL.InkLink(TL.head, "Contents", 16, function()
    local K = UI.book
    if K and K.GoTo then K.GoTo(1) end
end)
TL.linkBook = TL.InkLink(TL.head, "Book", 16, function()
    local K = UI.book
    if not (K and K.OpenMenu and K.menu) then return end
    if K.menu:IsShown() then K.CloseSpread() else K.OpenMenu() end
end)

-- The mode the strip shows: "tale" (Short Tale) or "full" (Full Book).
-- It never moves and never changes parent.
function TL.PlaceHead(where)
    TL.headWhere = where
    local h = TL.head
    if h:GetParent() ~= reader then h:SetParent(reader) end
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", reader, "TOPLEFT", TL.LEFT.x, -TL.HEADSTRIP.y)
    pcall(h.SetScale, h, 1)
    h:Show()
end

function TL.LayTabs()
    local full = TL.headWhere == "full"
    TL.tabChron.SetActive(not full)
    TL.tabFull.SetActive(full)
    TL.tabChron.Refresh()
    TL.tabFull.Refresh()
    -- (a field note of several outings has a link for each; no tab for them all)
    TL.tabChron:Show()
    TL.tabFull:SetShown(full or not TL.multiNote)
    -- (Build 4: the crumb says where its way back goes, TL.ReturnTo)
    local back = TL.ReturnTo and TL.ReturnTo()
    TL.crumb.label = back and back.word or "<- Library"
    TL.crumb.Refresh()
    TL.crumb:SetShown(full or TL.layout ~= "volume")
    TL.linkContents.Refresh()
    TL.linkBook.Refresh()
    TL.linkContents:SetShown(full)
    TL.linkBook:SetShown(full)
    local G = TL.INK_TAB.gap
    local leftEnd = TL.LEFT.w - 4
    TL.tabFull:ClearAllPoints()
    TL.tabChron:ClearAllPoints()
    if TL.tabFull:IsShown() then
        TL.tabFull:SetPoint("RIGHT", TL.head, "LEFT", leftEnd, 0)
        TL.tabChron:SetPoint("RIGHT", TL.tabFull, "LEFT", -G, 0)
    else
        TL.tabChron:SetPoint("RIGHT", TL.head, "LEFT", leftEnd, 0)
    end
    TL.crumb:ClearAllPoints()
    TL.crumb:SetPoint("LEFT", TL.head, "LEFT", 0, 0)
    TL.linkBook:ClearAllPoints()
    TL.linkBook:SetPoint("RIGHT", TL.head, "RIGHT", -4, 0)
    TL.linkContents:ClearAllPoints()
    TL.linkContents:SetPoint("RIGHT", TL.linkBook, "LEFT", -18, 0)
    TL.CheckHead()
end

-- The head's mode words must be drawn: shown, with words, a width and a
-- rect of their own (two points). Anything less is said out loud.
function TL.CheckHead()
    for _, b in ipairs({ TL.tabChron, TL.tabFull }) do
        if b:IsShown() then
            local fs = b.text
            local why
            if (fs:GetText() or "") == "" then why = "no words"
            elseif N(TL.Unbounded(fs), 0) <= 0 then why = "no width"
            elseif N(fs.GetNumPoints and fs:GetNumPoints(), 2) < 2 then why = "no rect"
            elseif b:GetParent() ~= TL.head then why = "not on the head strip" end
            if why then TL.Loud("the \"" .. tostring(b.label) .. "\" tab is not drawn (" .. why .. ")") end
        end
    end
end
TL.PlaceHead("tale")

TL.tabFull:SetScript("OnClick", function()
    if TL.fullOpen then return end
    local door = TL.layoutFull[TL.layout or ""]
    if door then door() else TL.OpenFull(TL.id) end
end)
TL.tabChron:SetScript("OnClick", function()
    if TL.fullOpen then TL.BackFromFull() end
end)

-- ---------------------------------------------------------
-- Full Book's seat: the two page rects in the flat host's units
-- ---------------------------------------------------------
function TL.SeatRects()
    local s = N(SP.scale, 1)
    if s <= 0 then s = 1 end
    local W, H = N(SP.frame and SP.frame:GetWidth(), TL.W * s), N(SP.frame and SP.frame:GetHeight(), TL.H * s)
    local ox, oy = (W - TL.W * s) / 2, (H - TL.H * s) / 2
    local h = TL.SEAT.bottom - TL.SEAT.top
    local function R(x) return { x = ox + x * s, y = oy + TL.SEAT.top * s, w = SP.LEFT.w * s, h = h * s } end
    return R(SP.LEFT.x), R(SP.RIGHT.x)
end

-- ---------------------------------------------------------
-- Full Book's foot: "<", ">" and the page count, in ink on the paper
-- ---------------------------------------------------------
local foot = CreateFrame("Frame", nil, reader)
foot:SetAllPoints(reader)
pcall(foot.SetFrameLevel, foot, (reader:GetFrameLevel() or 0) + 30)
foot:Hide()
TL.foot = foot
local function TurnMark(label, d)
    local b = TL.InkLink(foot, label, 26, function()
        local K = UI.book
        if K and K.Turn then K.Turn(d) end
    end, "title")
    b:SetHeight(TL.SEAT.footH)
    return b
end
TL.footPrev = TurnMark("<", -1)
TL.footNext = TurnMark(">", 1)
TL.footPrev:SetPoint("TOPLEFT", foot, "TOPLEFT", TL.LEFT.x + 14, -TL.SEAT.footY)
TL.footNext:SetPoint("TOPRIGHT", foot, "TOPLEFT", TL.RIGHT.x + TL.RIGHT.w - 14, -TL.SEAT.footY)
TL.footCount = Text(foot, "body", 13, "CENTER")
TL.footCount:SetWordWrap(false)
TL.footCount:SetPoint("TOP", foot, "TOPLEFT", SP.GUTTER, -(TL.SEAT.footY + 6))
TL.footCount:SetWidth(240)

-- the page count's words: "pages 3-4 of 20" (one page: "page 21 of 21")
function TL.PageWords(at, n)
    at, n = N(at, 1), N(n, 0)
    if n <= 0 then return "" end
    if at + 1 <= n then return "pages " .. at .. "-" .. (at + 1) .. " of " .. n end
    return "page " .. at .. " of " .. n
end

function TL.SyncFoot()
    local K = UI.book
    local on = reader:IsShown() and TL.fullOpen ~= nil and K and K.seat ~= nil and not K.seatMenu
    foot:SetShown(on and true or false)
    if not on then return end
    local n = #(K.list or {})
    local at = N(K.at, 1)
    TL.footPrev.Refresh()
    TL.footNext.Refresh()
    TL.footPrev:SetShown(K.state == "OPEN" and at > 1)
    TL.footNext:SetShown(K.state == "OPEN" and at + 1 < n)
    TL.footCount:SetText("|cff" .. TL.INK_MUTED .. TL.PageWords(at, n) .. "|r")
end
if UI.book then
    UI.book.onSeatRender = function()
        TL.SyncFoot()
        if TL.SyncWayTab then TL.SyncWayTab() end
    end
    if UI.book.menu then UI.book.menu:HookScript("OnShow", function() TL.SyncFoot() end) end
end
-- (the book's menu put away: the foot again, a frame later, after the pages)
if UI.book and UI.book.menu then
    UI.book.menu:HookScript("OnHide", function()
        if C_Timer and C_Timer.After then C_Timer.After(0, TL.SyncFoot) else TL.SyncFoot() end
    end)
end

-- The window resized while the book is seated: the seat follows
if SP.frame then
    SP.frame:HookScript("OnSizeChanged", function()
        local K = UI.book
        if not (K and K.seat and TL.fullOpen) then return end
        K.seat.left, K.seat.right = TL.SeatRects()
        if UI.sizing then return end
        if K.Layout then K.Layout() end
        if UI.storyBook and UI.storyBook.ShowBook and K.frame:IsVisible() then pcall(UI.storyBook.ShowBook) end
    end)
end
