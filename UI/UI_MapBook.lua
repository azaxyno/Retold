local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The way map and the book (0.8.2). A story whose run is still known
-- opens its map small, beside the book, as the story opens. Put away
-- (its x), a big rolled map sticks out of the book's left edge; a click
-- on it brings the map back. A story with no run has neither: never a
-- dead button.
--
-- No spoilers: the book's map shows only what the pages read so far
-- reach (the last place or boss named from the story's first page to
-- the end of the open spread; its title page, whose highlight card names
-- the hardest fight, and a chronicle's other stories are not counted). It moves on only when a page turn reaches
-- further: the quill glides there, and nothing later is drawn, not even
-- in pencil. Paging back keeps what was read. On the last pages the
-- whole way is there. The places the open pages name light.
-- 0.8.2 (the author's pick): beside the book the map says only where we are:
-- the road walked so far, the party pawn (it walks there in about a
-- second when a page reaches further), this chapter's boss and one
-- caption (B.Caption). The book makes room on its left (B.SetRoom), so
-- the map sits whole inside the window. Each book page knows its
-- chapter (UI_BookPages.lua); otherwise this file only adds its tab to
-- the book's frame and listens to its pages being drawn.
-- =========================================================
local K, Mp, A = UI.book, UI.wayMap, ns.wayAtlas
if not (K and K.frame and Mp) then return end
local GOLD = "|cffffd100"
local B = {}
Mp.book = B
B.away = {}     -- stories whose map was put away while the book was open (false: opened by hand)

-- Is this story's map away? Put away by its x, or never opened while
-- "Map beside the book" (Options > Map) is "Only when I open it"
function B.Away(id)
    local a = B.away[id]
    if a == nil then return ns.Get("mapBeside") == "MANUAL" end
    return a
end

-- The run of the story being read, and the story
function B.Run()
    local st = K.CurrentStory and K.CurrentStory()
    if not st or st.example then return nil end
    -- (1.0.1: a friend's book shows the map it came with)
    local run = ns.StoryMapRun(st)
    return run, st
end

-- (0.8.3: a chapter's heading is left out: the built-in writer names a
-- chapter after the boss that falls at its end)
local function PageText(n)
    local out = {}
    local pg = (K.list or {})[n]
    for _, it in ipairs(pg and pg.items or {}) do
        if type(it.text) == "string" and not (it.center and it.font == "title") then out[#out + 1] = ns.StripColors(it.text) end
    end
    return table.concat(out, " ")
end

-- A page of the open story's tale: not its title page or its Contents
-- (chapter names name bosses ahead) (its fact lines
-- and highlight card name the hardest fight before it is read), not
-- another story of a chronicle
local function StoryPage(n, id)
    local pg = (K.list or {})[n]
    return pg and (id == nil or pg.storyId == id) and not pg.titlePage and not pg.contentsPage
end

local function CurrentId()
    local st = K.CurrentStory and K.CurrentStory()
    return st and st.id
end

-- What has been read: the open story's pages from its first to the end
-- of the open spread, and whether that is the whole story
function B.ReadText()
    local last = (K.at or 1) + (K.single and 0 or 1)
    local list = K.list or {}
    local id = CurrentId()
    local first, final = nil, 0
    for i, pg in ipairs(list) do
        if id == nil or pg.storyId == id then
            first = first or i
            final = i
        end
    end
    local out = {}
    for i = first or 1, math.min(last, #list) do
        if StoryPage(i, id) then out[#out + 1] = PageText(i) end
    end
    return table.concat(out, " "), final > 0 and last >= final
end

-- What the open spread names (the places that light), its title page left out
function B.SpreadText()
    local id = CurrentId()
    local out = {}
    for _, n in ipairs({ K.at or 1, (K.at or 1) + 1 }) do
        if StoryPage(n, id) then out[#out + 1] = PageText(n) end
        if K.single then break end
    end
    return table.concat(out, " ")
end

-- =========================================================
-- 0.8.3: each page's moment of the run (the author: the book and the map stay in
-- sync). A built-in book keeps the moments its paragraphs tell
-- (ns.StorySpans). The story's pages are matched to those paragraphs by
-- their words, in order, so a page knows how far into the run it reads:
-- the first moment of a paragraph it begins, the last of one it ends.
-- The moments only go forward with the pages. A book
-- from the player's AI (or an older one) has none: there the bosses and
-- places the pages name say how far they reach (Mp.ReadT).
-- =========================================================
-- the words of a line, nothing else: no colours, icons, links or marks
local function Bare(s)
    s = tostring(s or ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h", ""):gsub("|h", "")
    return (ns.StripColors(s):lower():gsub("[^%w]", ""))
end

-- The open story's pages and their moments: { [page] = seconds }, or nil
function B.PageTimes()
    local st = K.CurrentStory and K.CurrentStory()
    local spans = st and ns.StorySpans and ns.StorySpans(st)
    local list = K.list or {}
    if not spans then return nil end
    local c = B.times
    if c and c.list == list and c.n == #list and c.id == st.id and c.spans == st.spans then return c.at end
    -- the paragraphs the pages were laid out from (the chapters' own)
    local paras = {}
    for _, ch in ipairs(K.StoryBody(st, ns.GetBookInfo(st)) or {}) do
        if ch.head then
            for _, p in ipairs(ch.paras) do paras[#paras + 1] = Bare(p) end
        end
    end
    -- (your journal's last chapter, UI_StoryBook.lua, has no moments)
    local SBk = UI.storyBook
    local extra = SBk and SBk.coda and SBk.coda[st.id or ""] or 0
    if extra > 0 and #paras - extra == #spans then
        for _ = 1, extra do paras[#paras] = nil end
    end
    local at
    if #paras == #spans then
        at = {}
        local j, pos, reach = 1, 0, 0
        for n, pg in ipairs(list) do
            if StoryPage(n, st.id) then
                for _, it in ipairs(pg.items or {}) do
                    -- (headings and a chapter's large first letter are not its words)
                    local words = it.type == "text" and not it.center and it.font ~= "title" and Bare(it.text) or ""
                    if #words >= 2 then
                        local k, from = j, pos
                        while k <= math.min(#paras, j + 2) do
                            local _, e = paras[k]:find(words, from + 1, true)
                            if e then
                                -- (a paragraph begun reaches its first moment, one
                                -- read to its end its last: never a moment ahead
                                -- of the words that tell it)
                                j, pos = k, e
                                reach = math.max(reach, e >= #paras[k] and spans[k][2] or spans[k][1])
                                break
                            end
                            k, from = k + 1, 0
                        end
                    end
                end
                at[n] = reach
            end
        end
    else
        ns.Debug("ui", string.format("way map: the book's %d paragraphs and its %d moments differ (edited?): the pages' names lead", #paras, #spans))
    end
    B.times = { list = list, n = #list, id = st.id, spans = st.spans, at = at }
    return at
end

-- How far into the run the pages read so far reach (from the story's
-- first page to the end of the open spread), or nil without page times
function B.ReachT()
    local at = B.PageTimes()
    if not at then return nil end
    local last = (K.at or 1) + (K.single and 0 or 1)
    local T = 0
    for n = 1, math.min(last, #(K.list or {})) do
        if at[n] then T = math.max(T, at[n]) end
    end
    return T
end

-- How far into the story the open spread is: pages of the story read
-- (to the end of the spread) over all its pages, 0..1
function B.ReadShare()
    local list = K.list or {}
    local id = CurrentId()
    local last = (K.at or 1) + (K.single and 0 or 1)
    local all, read = 0, 0
    for n = 1, #list do
        if StoryPage(n, id) then
            all = all + 1
            if n <= last then read = read + 1 end
        end
    end
    return all > 0 and read / all or 1
end

-- How far the text read reaches: the pages' moments, else what they name.
-- (1.0.1, the author: an AI book names its last boss in its first chapter, and
-- the map ran to him at once: without page moments, the names may lead
-- only as far as the share of the book read, and never hold the party
-- back far behind it)
function B.ReadT(text)
    local T = B.ReachT()
    if T then return T end
    local dur = (Mp.way and Mp.way.dur) or 0
    local share = dur * B.ReadShare()
    local named = Mp.ReadT(Mp.way, text)
    -- 1.0.1: the party walks on with the reading, but never into a boss
    -- the pages have not named yet
    local floor = share * 0.5
    for _, tab in ipairs((Mp.way and Mp.way.tabs) or {}) do
        for _, m in ipairs(tab.medals or {}) do
            local t = tonumber(m.t) or 0
            if t > named and t - 1 < floor then floor = math.max(named, t - 1) end
        end
    end
    return math.max(math.min(named, share), floor)
end

-- The words on the open spread's pages of the story (the walk takes as
-- long as they take to read, within Mp.WALK_MIN..Mp.WALK_MAX)
function B.SpreadWords()
    return select(2, B.SpreadText():gsub("%S+", ""))
end

-- 0.8.2: the chapter of the open spread, and its text (every page of it)
function B.Chapter()
    local list = K.list or {}
    local last = math.min(#list, (K.at or 1) + (K.single and 0 or 1))
    local ch
    for n = last, (K.at or 1), -1 do
        if list[n] and list[n].chapter then ch = list[n].chapter break end
    end
    if not ch then return nil, "" end
    local out = {}
    for n, pg in ipairs(list) do
        if pg.chapter == ch then out[#out + 1] = PageText(n) end
    end
    return ch, table.concat(out, " ")
end

-- The caption beside the book: the chapter and where the story is, then
-- the chapter's boss (the one its pages name last, in the run's order)
function B.Caption()
    if not (Mp.way and Mp.cap1) then return end
    local ch, text = B.Chapter()
    local T = Mp.upTo or Mp.way.dur or 0
    -- (1.0.1: the boss the party has reached of those the chapter names,
    -- else the next one ahead; a boss only spoken of early waits)
    local boss, ahead
    for m in pairs((Mp.Named(Mp.way, text))) do
        if m.wipes ~= nil then
            if m.t <= T then
                if not boss or m.t > boss.t then boss = m end
            elseif not ahead or m.t < ahead.t then
                ahead = m
            end
        end
    end
    boss = boss or ahead
    Mp.chapterBoss = boss
    local place
    for _, s in ipairs(Mp.way.seals) do if s.t <= T then place = s.place end end
    local head = ch and ch.head or nil
    local line1
    if head and head:find(":", 1, true) then line1 = head
    elseif head and place then line1 = head .. ": " .. place
    else line1 = head or place or "" end
    local line2 = ""
    if boss then
        if boss.tk and boss.tk <= T then line2 = boss.name .. " has fallen."
        elseif boss.t <= T then line2 = "The party faces " .. boss.name .. "."
        else line2 = boss.name .. " waits ahead." end
    end
    Mp.cap1:SetText(line1)
    Mp.cap2:SetText(line2)
end

-- 0.8.2: while the map is beside the book, the book makes room for it on
-- its left, so the map sits whole inside the window. 0.8.3: the book
-- keeps its shape in the room left (K.SetRoom, K.Fit in UI_Book.lua)
function B.SetRoom(on)
    local tome = K.tome
    if not tome then return end
    local k = (tome:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local want = on and math.floor((Mp.BESIDE_W + 14) / math.max(0.1, k) + 0.5) or 0
    if not K.SetRoom(want) then return end
    B.room = want
    ns.Debug("ui", "book makes room for the map: " .. want)
    -- the pages are laid out again for the new width (drawing them again is
    -- not enough: every line, figure and title is measured for a width)
    if C_Timer and C_Timer.After and K.frame:IsShown() and not B.quiet then
        C_Timer.After(0, B.Relayout)
    end
end

function B.Relayout()
    local SB = UI.storyBook
    if not (SB and SB.ShowBook and K.frame:IsVisible() and ns.state.bookView == "BOOK") then return end
    ns.Debug("ui", "book laid out again for the map beside it")
    SB.ShowBook()
end

-- A story that opens with its map beside it makes room before its pages
-- are laid out, so they are measured once, for the narrower book
do
    local SB = UI.storyBook
    local show = SB and SB.ShowBook
    if show then
        SB.ShowBook = function(...)
            local o = ns.state.bookOpen
            local st = o and o.kind == "story" and ns.FindStory and ns.FindStory(o.id) or nil
            if st and not st.example and ns.StoryMapRun(st) and not B.Away(st.id) then
                B.quiet = true
                B.SetRoom(true)
                B.quiet = nil
            end
            return show(...)
        end
    end
end

local function MapOpen()
    local frame = Mp.Frame and Mp.Frame()
    return frame and frame:IsShown() and Mp.beside
end
-- (a closed book lies in the middle of the whole window until the map is
-- really there: K.Fit)
K.RoomInUse = function() return MapOpen() and true or false end

-- 0.8.3 test (the author: Play must work whatever page is open): the map
-- made large shows the whole run and plays it all; made small again, it
-- goes back to the pages read (no spoilers beside the book)
local function Grown()
    if not Mp.beside or not Mp.way then return end
    Mp.upTo = nil
    if Mp.tab then Mp.tab.shownT, Mp.tab.drawnT = nil, nil end
    Mp.Tabs()
    Mp.Places()
    Mp.Show(Mp.T or 0, true)
    Mp.Thumb()
end
local function Shrunk()
    if not Mp.beside or not Mp.way then return end
    Mp.Pause()
    B.lastKey = nil
    local text, all = B.ReadText()
    Mp.upTo = (not all) and B.ReadT(text) or nil
    B.lastKey = text .. "|" .. tostring(K.at) .. "|" .. tostring(all)
    Mp.lit = Mp.Named(Mp.way, B.SpreadText())
    Mp.Tabs()
    Mp.Places()
    Mp.Seek(Mp.upTo or Mp.way.dur, true)
    B.Caption()
    Mp.Thumb()
end
do
    local was = Mp.OnSize
    Mp.OnSize = function(size)
        if was then was(size) end
        if size == "full" then Grown() else Shrunk() end
    end
end

local function Open()
    local run, st = B.Run()
    if not run then return end
    B.away[st.id] = false
    local text, all = B.ReadText()
    B.SetRoom(true)
    UI.OpenWay(run, { lit = B.SpreadText(), story = st, beside = true, still = true, readText = text, readAll = all, readT = B.ReachT() })
    B.storyId = st.id
    B.lastKey = text .. "|" .. tostring(K.at) .. "|" .. tostring(all)
    if B.tab then B.tab:SetShown(not MapOpen()) end
    B.Caption()
    -- (the chapter's boss stands from the first moment)
    if Mp.tab then Mp.Show(Mp.T or 0, true) end
    -- (it opens small beside the book; made large only by a click)
    if not Mp.small then Grown() end
end
B.Open = Open

-- The map button in the book's top bar (cleanly above the pages so flipping
-- pages never clip or cross over it), opening the side map when needed.
local mapIcon = (UI.BookArt and UI.BOOK_THEME and UI.BOOK_THEME.icons and UI.BOOK_THEME.icons.map)
    and UI.BookArt(UI.BOOK_THEME.icons.map) or (A.FOLDER .. A.kit.tab)
local tab = CreateFrame("Button", nil, K.frame)
B.tab = tab
tab:SetFrameLevel((K.frame:GetFrameLevel() or 1) + 4)
local IS = (UI.BOOK_THEME and UI.BOOK_THEME.iconSize) or 28
tab:SetSize(IS, IS)
tab.tex = tab:CreateTexture(nil, "ARTWORK")
tab.tex:SetAllPoints(tab)
tab.tex:SetTexture(mapIcon)
tab.glow = tab:CreateTexture(nil, "OVERLAY")
tab.glow:SetAllPoints(tab)
tab.glow:SetTexture(mapIcon)
if tab.glow.SetBlendMode then tab.glow:SetBlendMode("ADD") end
tab.glow:SetAlpha(0)
if K.musicBtn then
    tab:SetPoint("RIGHT", K.musicBtn, "LEFT", -8, 0)
else
    tab:SetPoint("TOPRIGHT", K.frame, "TOPRIGHT", -140, -5)
end
tab:SetScript("OnEnter", function(self)
    self.glow:SetAlpha(0.28)
    if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
    UI.Tooltip(self, GOLD .. "The map of this adventure|r", "Where the party went and what happened where, up to the pages you have read.")
end)
tab:SetScript("OnLeave", function(self)
    self.glow:SetAlpha(0)
    if ResetCursor then pcall(ResetCursor) end
    UI.HideTooltip()
end)
tab:SetScript("OnClick", Open)
tab:Hide()

-- The pages were drawn: open the map (unless it was put away), show or
-- hide the top-bar map button, and let an open map follow what has been read
function B.Update()
    local run, st = B.Run()
    local open = MapOpen()
    if run and not open and not B.Away(st.id) and (K.state or "OPEN") == "OPEN" and not (Mp.Frame and Mp.Frame() and Mp.Frame():IsShown()) then
        Open()
        open = MapOpen()
    end
    local taleOn = UI.tale and UI.tale.frame and UI.tale.frame:IsShown()
    tab:SetShown(run ~= nil and not open and not taleOn)
    if K.PlacePageText then K.PlacePageText() end
    if not open then return end
    if not run then UI.CloseWay() return end
    if Mp.adv ~= run then
        -- another story of the book: its own map
        Open()
        return
    end
    local text, all = B.ReadText()
    local key = text .. "|" .. tostring(K.at) .. "|" .. tostring(all)
    if key == B.lastKey then return end
    -- (0.8.3 test: the map made large is the whole run, to play at any
    -- page; the pages lead it again when it is small beside the book)
    if not Mp.small then return end
    B.lastKey = key
    local named = Mp.Named(Mp.way, B.SpreadText())
    local before = Mp.upTo
    if all then
        Mp.upTo = nil
    else
        Mp.upTo = math.max(before or 0, B.ReadT(text))
        if before == nil then Mp.upTo = nil end
    end
    local T = Mp.upTo or Mp.way.dur
    local further = (before ~= nil) and (Mp.upTo == nil or Mp.upTo > before)
    ns.Debug("ui", string.format("way map: pages read reach t %.0f%s", T, further and " (further)" or ""))
    if further then
        Mp.Tabs()
        Mp.Places()
    end
    B.Caption()
    if further then
        -- (0.8.2: the party walks there, in both sizes; 0.8.3: as calmly
        -- as the pages read)
        Mp.GlideTo(T, named, Mp.WalkSecs(B.SpreadWords()))
    else
        Mp.lit = named
        if Mp.tab then Mp.tab.shownT = nil end
        Mp.Show(Mp.T or T, true)
    end
end

do
    local render = K.Render
    K.Render = function(...)
        local a, b = render(...)
        local ok, err = pcall(B.Update)
        if not ok then ns.Debug("error", "Retold book map: " .. tostring(err)) end
        return a, b
    end
end

K.frame:HookScript("OnHide", function()
    B.lastKey = nil
    B.SetRoom(false)
    if MapOpen() then UI.CloseWay() end
end)
-- (0.8.3 test: a book closed to its back cover put its map away too: the
-- small map stayed beside the cover. Not "put away by hand": it comes back
-- when the book is opened again)
do
    local closed = K.ShowClosed
    if closed then
        K.ShowClosed = function(which, ...)
            local a, b = closed(which, ...)
            if which ~= "OPEN" and MapOpen() then
                B.closing = true
                UI.CloseWay()
                B.closing = nil
            end
            return a, b
        end
    end
end

-- the map put away while its story is open stays away for that story
Mp.OnClosed = function()
    B.lastKey = nil
    if B.closing then
        B.SetRoom(false)
        return
    end
    local _, st = B.Run()
    if K.frame:IsShown() and st and st.id == B.storyId and Mp.beside then
        B.away[st.id] = true
        tab:Show()
    end
    B.SetRoom(false)
end
