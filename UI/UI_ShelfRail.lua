local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE LIBRARY SHELF'S RAILS (0.8.3): on top your shelves as paper tabs
-- standing behind the rail's wooden lip (Finished tales, Unfinished,
-- Gifts, your own) with how many books each holds, Select and the search
-- line; at the foot Show (All, Dungeons, World: the Journal's tabs) and
-- Arrange by (Where, Who was there, When, My own order: the `shelfSort`
-- setting); at the right edge the thin brass bar that scrolls the boards.
-- While books are picked (Select), the foot says how many and offers
-- Delete and Pick all.
--
-- The search line narrows the shelf as you type and offers the places,
-- titles and friends you really have (ns.FindHints): a place or a friend
-- fills the line, a title opens its book.
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local R = UI.room
local T = UI.ROOM_THEME
local CU = T.closeup
local C = S.close
local Word, SetWord = C.Word, C.SetWord

local GOLD = "|cffffd100"
-- (the words; in character later: "Below ground", "Abroad")
local SHOW_NAMES = { ALL = "All", DUNGEON = "Dungeons", WORLD = "World" }
local SHOW_TIPS = { ALL = "Every book on the shelf.", DUNGEON = "Only the books from dungeons.", WORLD = "Only the books from the open world." }
local ARRANGE_TIPS = {
    PLACE = "By dungeon or zone, each after its marker. Dungeons first.",
    FRIEND = "By the friends in each book, most books together first. A book with two friends stands under both.",
    DATE = "By day, newest first.",
    MANUAL = "As you put them: drag a book to where it should stand.",
}

do
    local f = C.frame
    for i, key in ipairs(S.SORT_KEYS) do
        local b = Word(f, function() ns.Set("shelfSort", key) end)
        b.key = key
        b.tip = "Arrange by: " .. S.SORT_NAMES[key]
        b.tip2 = ARRANGE_TIPS[key]
        C.sorts[i] = b
    end
    for i, key in ipairs(ns.SHELF_SHOWS) do
        local b = Word(f, function()
            C.show = key
            C.page, C.open = 1, nil
            C.Refresh()
        end)
        b.key = key
        b.tip = SHOW_NAMES[key] == "All" and "All books" or SHOW_NAMES[key]
        b.tip2 = SHOW_TIPS[key]
        C.shows[i] = b
    end
    -- the plain words in front of them
    C.showLabel = Word(f, nil)
    C.showLabel.plain = true
    C.sortLabel = Word(f, nil)
    C.sortLabel.plain = true

    -- 0.8.3: Select: pick several books, then delete them with one question
    C.selBtn = Word(f, function()
        C.picking = not C.picking
        for k in pairs(C.picked) do C.picked[k] = nil end
        C.Refresh()
    end)
    C.selBtn.tip, C.selBtn.tip2 = "Select", "Pick several books, then delete them at once."
    C.delBtn = Word(f, function() C.DeletePicked() end)
    C.delBtn.tip, C.delBtn.tip2 = "Delete the books you picked", "Asks once. Their recordings stay in your Journal."
    C.allBtn = Word(f, function()
        for _, t in ipairs(C.tiles) do
            if t:IsShown() and t.st and not t.st.example then C.picked[t.st.id] = true end
        end
        C.Refresh()
    end)
    C.allBtn.tip = "Pick every book in view"
end

-- =========================================================
-- The brass bar at the right edge: where the boards in view are among
-- all the boards. A click above or under its thumb scrolls a view's
-- worth; the mouse wheel scrolls a board at a time.
-- =========================================================
do
    local f = C.frame
    local bar = CreateFrame("Button", nil, f)
    bar:SetFrameLevel(f:GetFrameLevel() + 4)
    bar.track = bar:CreateTexture(nil, "BACKGROUND")
    bar.track:SetColorTexture(0.08, 0.05, 0.03, 0.62)
    bar.thumb = bar:CreateTexture(nil, "ARTWORK")
    bar.thumb:SetColorTexture(CU.brass[1], CU.brass[2], CU.brass[3], 1)
    bar.lit = bar:CreateTexture(nil, "OVERLAY")
    bar.lit:SetColorTexture(1, 0.90, 0.62, 0.35)
    bar:RegisterForClicks("LeftButtonUp")
    -- `up`: tests say which way; the game reads the mouse
    function bar.Step(up)
        if up == nil then
            local _, cy = GetCursorPosition and GetCursorPosition()
            local sc = bar:GetEffectiveScale() or 1
            local mid = bar.thumb:GetTop() and (bar.thumb:GetTop() + bar.thumb:GetBottom()) / 2
            if not (cy and mid) then return end
            up = cy / sc > mid
        end
        local to = math.max(1, math.min(C.pages or 1, (C.page or 1) + (up and -CU.rows or CU.rows)))
        if to ~= C.page then C.TurnTo(to) end
    end
    bar:SetScript("OnClick", function() bar.Step() end)
    bar:SetScript("OnEnter", function(self)
        UI.Tooltip(self, GOLD .. "More boards|r", "Turn the mouse wheel over the shelf, or click here above or under the brass.")
    end)
    bar:SetScript("OnLeave", function() UI.HideTooltip() end)
    bar.tipAnchor = "ANCHOR_LEFT"
    bar:Hide()
    C.bar = bar
end

-- =========================================================
-- The search line
-- =========================================================
-- (its hint, from the whole one to the shortest)
local HINTS = { "Find a place, a friend, a word", "Find a place or a friend", "Search" }
do
    local f = C.frame
    local box = CreateFrame("EditBox", nil, f)
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box:SetFrameLevel(f:GetFrameLevel() + 6)
    if box.SetTextInsets then box:SetTextInsets(22, 40, 0, 0) end
    -- (a strip of paper lying on the rail)
    box.bg = C.Paper(box, true)
    -- the game's magnifying glass, in ink
    box.glass = box:CreateTexture(nil, "ARTWORK")
    box.glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    box.glass:SetVertexColor(CU.paperDim[1], CU.paperDim[2], CU.paperDim[3])
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    box.hint:SetTextColor(CU.paperDim[1], CU.paperDim[2], CU.paperDim[3])
    box.hint:SetText(HINTS[1])
    box.clear = CreateFrame("Button", nil, box)
    box.clear.fs = box.clear:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    box.clear.fs:SetPoint("CENTER")
    box.clear.fs:SetTextColor(CU.red[1], CU.red[2], CU.red[3])
    box.clear.fs:SetText("clear")
    box.clear:SetScript("OnClick", function() C.ClearFind() end)
    box.clear.tipTitle = "|cffffd100Clear|r"
    box.clear.tipText = "Every book comes back. Escape does the same."
    box.clear:Hide()

    function C.SyncBox()
        local text = box:GetText() or ""
        box.hint:SetShown(text == "" and not (box.HasFocus and box:HasFocus()))
        box.clear:SetShown(text ~= "")
    end

    -- What the line offers while you type: the places, titles and friends
    -- on this shelf that hold the letters
    function C.ShowHints(text)
        local base = C.Base()
        local h = ns.FindHints(ns.ShelfFilter(base, C.show), text, 3)
        local items = {}
        local function Head(s) items[#items + 1] = { text = s, head = true } end
        local function Count(n) return "  |cff8f7f68" .. n .. (n == 1 and " book" or " books") .. "|r" end
        if #h.places > 0 then
            Head("A place")
            for _, p in ipairs(h.places) do
                items[#items + 1] = { text = p.name .. Count(p.count), fn = function() C.SetFind(p.name) end }
            end
        end
        if #h.titles > 0 then
            Head("A title")
            for _, t in ipairs(h.titles) do
                items[#items + 1] = { text = B.Cut(t.name, 34), fn = function()
                    local it = t.item
                    if it.story and B.OpenFromShelf then
                        B.OpenFromShelf({ kind = "story", id = it.id })
                    elseif UI.OpenRecording then
                        S.CloseCloseup()
                        UI.OpenRecording(it.id)
                    end
                end }
            end
        end
        if #h.friends > 0 then
            Head("A friend")
            for _, p in ipairs(h.friends) do
                items[#items + 1] = { text = p.name .. Count(p.count), fn = function() C.SetFind(p.name) end }
            end
        end
        C.hints = h
        if #items == 0 then
            UI.CloseMenu()
            return
        end
        UI.OpenMenu(box, items, { width = math.max(220, box:GetWidth() or 220), right = true })
    end

    -- Puts `text` in the line and narrows the shelf to it
    function C.SetFind(text)
        box:SetText(text or "")
        C.Find(text)
        C.SyncBox()
    end

    -- Empties the line; every book comes back. `quiet`: no redraw (the
    -- shelf is about to draw itself)
    function C.ClearFind(quiet)
        box:SetText("")
        if box.ClearFocus then box:ClearFocus() end
        UI.CloseMenu()
        if quiet then C.find = nil else C.Find("") end
        C.SyncBox()
    end

    box:SetScript("OnTextChanged", function(self, user)
        C.SyncBox()
        if not user then return end
        local text = self:GetText() or ""
        C.Find(text)
        C.ShowHints(text)
    end)
    box:SetScript("OnEditFocusGained", function() C.SyncBox() end)
    box:SetScript("OnEditFocusLost", function() C.SyncBox() end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        UI.CloseMenu()
    end)
    -- Escape empties the line first, then lets go of it
    box:SetScript("OnEscapePressed", function(self)
        if (self:GetText() or "") ~= "" then C.ClearFind() else self:ClearFocus() end
    end)
    box:SetScript("OnEnter", function(self)
        UI.Tooltip(self, GOLD .. "Find a book|r", "Type a place, a friend, a boss or a word from a title.",
            "|cff8f9ba8The shelf narrows as you type.|r")
    end)
    box:SetScript("OnLeave", function() UI.HideTooltip() end)
    C.box = box
    C.SyncBox()
end

-- =========================================================
-- A shelf's tab: a paper index card standing behind the rail's lip, its
-- name in the engraver's capitals and its count after it
-- =========================================================
local function MakeTab()
    local b = CreateFrame("Button", nil, C.frame)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.isTab = true
    b.paper = C.Paper(b, true)
    b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.fs:SetWordWrap(false)
    b.count = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.tipAnchor = "ANCHOR_BOTTOM"
    function b:Paint(over)
        local c = (self.on or over) and CU.paperInk or CU.paperDim
        self.fs:SetTextColor(c[1], c[2], c[3])
        c = self.on and CU.red or CU.paperDim
        self.count:SetTextColor(c[1], c[2], c[3])
        self.paper:Tone((self.on or over) and 1 or CU.paperOff)
    end
    b:SetScript("OnEnter", function(self)
        self:Paint(true)
        if self.tip then UI.Tooltip(self, GOLD .. self.tip .. "|r", self.tip2, self.tip3) end
    end)
    b:SetScript("OnLeave", function(self) self:Paint(false) UI.HideTooltip() end)
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then S.OpenShelfMenu(self, self.shelfId, nil) return end
        C.ClearFind(true)
        C.shelfId, C.open = self.shelfId, nil
        C.TurnTo(1)
    end)
    return b
end

-- =========================================================
-- Where the words stand
-- =========================================================
function C.LayoutRails(W, H, u)
    local f = C.frame
    local size = C.Pt(CU.sizes.rail, u, 8)
    local top, lip = CU.top * H, CU.lip * u
    local footY = (CU.foot * H) / 2
    local mode = C.mode or ns.Get("shelfSort")
    local canPick = C.what ~= "runs" and #(C.items or {}) > 0
    if not canPick then C.picking = false end
    local nPicked = 0
    for id in pairs(C.picked) do
        if ns.FindStory(id) then nPicked = nPicked + 1 else C.picked[id] = nil end
    end

    -- the top rail: your shelves as tabs, with their counts. The chosen
    -- one stands a little higher, the others are dimmed.
    for _, b in ipairs(C.tabs) do b:Hide() end
    local x = CU.post * W + 14 * u
    local ts, cs = C.Pt(CU.sizes.tab, u, 9), C.Pt(CU.sizes.tabCount, u, 10)
    local th = math.max(18, 28 * u)
    local base = top - lip * 0.5
    for i, sh in ipairs(C.Shelves()) do
        local b = C.tabs[i] or MakeTab()
        C.tabs[i] = b
        b.shelfId, b.runs = sh.id, sh.runs
        b.tip = sh.name
        b.tip2 = sh.runs and "Your recordings that have no story yet." or "Click to see this shelf. Right-click to rename or delete it, or to add a new one."
        b.tip3 = (not sh.runs) and "|cff8f9ba8Drop a book here to move it to this shelf.|r" or nil
        b.on = sh.id == C.shelfId and not (C.find and C.what == "found")
        local name = B.Cut(sh.name, 22):upper()
        UI.BookFont(b.fs, "label", ts)
        UI.BookFont(b.count, "body", cs)
        b.fs:SetText(name)
        b.count:SetText(tostring(sh.count))
        local nw, cw = S.TextWidth(b.fs, name), S.TextWidth(b.count, tostring(sh.count))
        local pad = 12 * u
        local w = pad + nw + 8 * u + cw + pad
        local h = th + (b.on and 6 * u or 0)
        b:SetSize(w, h)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", f, "TOPLEFT", x, -base)
        b.paper:Fit(math.max(2, 5 * u), math.max(2, 3 * u))
        b.fs:ClearAllPoints()
        b.fs:SetPoint("LEFT", b, "TOPLEFT", pad, -(h - lip * 0.5) / 2)
        b.count:ClearAllPoints()
        b.count:SetPoint("LEFT", b.fs, "RIGHT", 8 * u, 0)
        b:Paint(false)
        b:Show()
        x = x + w + 6 * u
    end
    -- 1.0: a "+" card after the tabs makes a new shelf (the same as
    -- a tab's right-click "+ New shelf...")
    local add = C.addTab
    if not add then
        add = MakeTab()
        add.tip, add.tip2 = "New shelf", "Make a shelf of your own and name it. Drop books on its tab to move them there."
        add:SetScript("OnClick", function()
            if S.NewShelf then
                S.NewShelf(nil, function(sh)
                    C.ClearFind(true)
                    C.shelfId, C.open = sh.id, nil
                    C.TurnTo(1)
                end)
            end
        end)
        C.addTab = add
    end
    add.on = false
    UI.BookFont(add.fs, "label", ts + 4)
    add.fs:SetText("+")
    add.count:SetText("")
    do
        local pad = 11 * u
        local w = pad + S.TextWidth(add.fs, "+") + pad
        add:SetSize(w, th)
        add:ClearAllPoints()
        add:SetPoint("BOTTOMLEFT", f, "TOPLEFT", x, -base)
        add.paper:Fit(math.max(2, 5 * u), math.max(2, 3 * u))
        add.fs:ClearAllPoints()
        add.fs:SetPoint("CENTER", add, "TOPLEFT", w / 2, -(th - lip * 0.5) / 2)
        add:Paint(false)
        add:Show()
        x = x + w + 6 * u
    end
    local tabsEnd = x
    local railY = -(top - lip - (th - lip * 0.5) / 2)

    -- the search line, left of the brass x; Select after the last tab
    local box = C.box
    local bw = math.floor(math.min(W * 0.26, 250 * u))
    local bh = math.max(18, math.floor(28 * u))
    box:SetSize(bw, bh)
    local rim = 8 * u
    box.bg:Fit(math.max(2, 4 * u), math.max(2, 3 * u))
    box.glass:ClearAllPoints()
    box.glass:SetPoint("LEFT", box, "LEFT", rim, -1)
    box.hint:ClearAllPoints()
    box.hint:SetPoint("LEFT", box, "LEFT", rim + bh * 0.45 + 4 * u, 0)
    if box.SetTextInsets then box:SetTextInsets(rim + bh * 0.45 + 4 * u, rim + 34 * u, 0, 0) end
    box.clear:ClearAllPoints()
    box.clear:SetPoint("RIGHT", box, "RIGHT", -rim, 0)
    box:ClearAllPoints()
    box:SetPoint("RIGHT", f, "TOPRIGHT", -math.max(CU.post * W + 14 * u, T.leaf.frame.closeSize + 16), railY)
    local ss = C.Pt(CU.sizes.search, u, 10)
    UI.BookFont(box, "body", ss)
    if box.SetTextColor then box:SetTextColor(CU.paperInk[1], CU.paperInk[2], CU.paperInk[3]) end
    UI.BookFont(box.hint, "italic", ss)
    UI.BookFont(box.clear.fs, "italic", math.max(9, ss - 2))
    box.clear:SetSize(S.TextWidth(box.clear.fs, "clear") + 6, bh)
    box.glass:SetSize(bh * 0.45, bh * 0.45)
    -- (a narrow window: the hint gives way before it runs off the paper)
    local hintRoom = math.max(10, bw - 2 * rim - bh * 0.45 - 6 * u)
    box.hint:SetWidth(0)
    box.hint:SetWordWrap(false)
    box.hint:SetJustifyH("LEFT")
    -- (the whole hint or a shorter one, never cut with "...")
    local hint = HINTS[#HINTS]
    for _, h in ipairs(HINTS) do
        if S.TextWidth(box.hint, h) <= hintRoom then hint = h break end
    end
    box.hint:SetText(hint)
    box.hint:SetWidth(hintRoom)
    box:Show()
    C.selBtn:SetShown(canPick)
    SetWord(C.selBtn, C.picking and "DONE" or "SELECT", C.Pt(CU.sizes.select, u, 8), C.picking and true or false)
    C.selBtn:ClearAllPoints()
    C.selBtn:SetPoint("LEFT", f, "TOPLEFT", tabsEnd + 12 * u, railY)
    -- (a narrow window: Select gives way to the search line)
    local boxLeft = W - math.max(CU.post * W + 14 * u, T.leaf.frame.closeSize + 16) - bw
    if canPick and tabsEnd + 12 * u + (C.selBtn:GetWidth() or 0) + 10 * u > boxLeft then
        C.selBtn:Hide()
    end

    -- the foot rail: Show and Arrange by, or what Select does
    x = CU.post * W + 14 * u
    local function Put(b, text, on, gap)
        local w = SetWord(b, text, size, on)
        b:ClearAllPoints()
        b:SetPoint("LEFT", f, "BOTTOMLEFT", x, footY)
        b:Show()
        x = x + w + (gap or 20) * u
    end
    for _, b in ipairs(C.shows) do b:Hide() end
    for _, b in ipairs(C.sorts) do b:Hide() end
    C.showLabel:Hide()
    C.sortLabel:Hide()
    C.delBtn:SetShown(C.picking and true or false)
    C.allBtn:SetShown(C.picking and true or false)
    if C.picking then
        Put(C.delBtn, nPicked > 0 and string.format("DELETE %d %s", nPicked, nPicked == 1 and "BOOK" or "BOOKS") or "PICK THE BOOKS TO DELETE", nPicked > 0, 24)
        Put(C.allBtn, "PICK ALL IN VIEW", false)
    else
        Put(C.showLabel, "SHOW", false, 16)
        for _, b in ipairs(C.shows) do Put(b, SHOW_NAMES[b.key]:upper(), b.key == (C.show or "ALL")) end
        x = x + 6 * u
        Put(C.sortLabel, "ARRANGE BY", false, 16)
        for _, b in ipairs(C.sorts) do Put(b, S.SORT_NAMES[b.key]:upper(), b.key == mode) end
    end

    -- the brass bar: only when there are more boards than fit
    local bar = C.bar
    local boards = #(C.boards or {})
    if boards > CU.rows and #(C.items or {}) > 0 then
        local wide = CU.scroll * u
        local y0 = top + 8 * u
        local long = H - CU.foot * H - 6 * u - y0
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(CU.post * W + 3 * u), -y0)
        bar:SetSize(wide + 4 * u, long)
        bar.track:ClearAllPoints()
        bar.track:SetPoint("TOP", bar, "TOP", 0, 0)
        bar.track:SetSize(math.max(2, wide * 0.6), long)
        local from, to = (C.page - 1) / boards, (C.page - 1 + CU.rows) / boards
        bar.thumb:ClearAllPoints()
        bar.thumb:SetPoint("TOP", bar, "TOP", 0, -long * from)
        bar.thumb:SetSize(wide, math.max(12 * u, long * (to - from)))
        bar.lit:ClearAllPoints()
        bar.lit:SetPoint("TOPRIGHT", bar.thumb, "TOPRIGHT", 0, 0)
        bar.lit:SetPoint("BOTTOMRIGHT", bar.thumb, "BOTTOMRIGHT", 0, 0)
        bar.lit:SetWidth(math.max(1, u))
        bar.from, bar.to = from, to
        bar:Show()
    else
        bar:Hide()
    end
    C.SyncBox()
end
