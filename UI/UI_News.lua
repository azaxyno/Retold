local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- WHAT'S NEW (0.8.0, part 7): a page of paper over the room with the few
-- lines of this version (ns.WHATS_NEW in Core/Updates.lua). It shows
-- once per version, the first time the window opens after an update:
-- never on a fresh install, and never over the letter or the guide.
-- Options > About opens it again. "Show me around" starts the guide.
-- Its paper and inks: the theme's `sheet`.
--   UI.ShowNews(again)   again = the player asked for it
-- =========================================================
local R = UI.room
local base = UI.frame:GetFrameLevel() or 40

local news = CreateFrame("Frame", nil, UI.frame, UI.BACKDROP)
news:SetFrameLevel(base + 125)
news:SetPoint("CENTER", UI.frame, "CENTER", 0, 0)
news:SetSize(480, 320)
news:EnableMouse(true)
news:Hide()
R.Sheet(news)
ns.WatchFrame(news, "what's new")
UI.news = news

news.title = R.OnSheet(news:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"), nil, "CENTER")
news.title:SetPoint("TOP", 0, -16)
pcall(news.title.SetFont, news.title, UI.GOLD_FONT, 20, "")
news.rule = news:CreateTexture(nil, "ARTWORK")
news.rule:SetTexture(UI.SOLID_TEX)
news.rule:SetVertexColor(0.37, 0.07, 0.03, 0.45)
news.rule:SetHeight(1)
news.rule:SetPoint("TOPLEFT", 28, -44)
news.rule:SetPoint("TOPRIGHT", -28, -44)
-- 1.0.0a (the author): the letter is a changelog, a section for each part of
-- the study, and it scrolls when it is longer than the page
news.scroll = CreateFrame("ScrollFrame", nil, news)
news.scroll:SetPoint("BOTTOMRIGHT", -30, 48)
news.inner = CreateFrame("Frame", nil, news.scroll)
news.inner:SetSize(400, 10)
news.scroll:SetScrollChild(news.inner)
news.scroll:EnableMouseWheel(true)
news.parts = {}
-- the thin ink line at the right that says how far down you are
news.track = news:CreateTexture(nil, "ARTWORK")
news.track:SetTexture(UI.SOLID_TEX)
news.track:SetVertexColor(0.37, 0.07, 0.03, 0.12)
news.track:SetWidth(3)
news.thumb = news:CreateTexture(nil, "OVERLAY")
news.thumb:SetTexture(UI.SOLID_TEX)
news.thumb:SetVertexColor(0.37, 0.07, 0.03, 0.55)
news.thumb:SetWidth(3)
news.more = R.OnSheet(news:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), nil, "CENTER")
news.more:SetPoint("BOTTOM", 0, 40)  -- (above the Dev note button)
-- 1.0 (O3): a letter's line under its title, and its red wax seal
news.sub = R.OnSheet(news:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), nil, "CENTER")
news.sub:SetPoint("TOP", news.title, "BOTTOM", 0, -4)
news.sub:Hide()
news.seal = news:CreateTexture(nil, "OVERLAY")
news.seal:SetTexture(UI.ROOM_THEME.seal)
news.seal:SetSize(44, 44)
news.seal:SetPoint("TOPRIGHT", -14, -10)
news.seal:Hide()

-- 1.0.1 (the author 5 Dec: "make the sign in the same window, people will miss
-- it"): a section with sign = true has the signature pad right under it,
-- on the letter itself: write with the mouse, Keep it, or Clear
local SIGN = { w = 300, h = 100, row = 26 }
news.SIGN = SIGN
news.sign = CreateFrame("Frame", nil, news.inner)
news.sign:SetSize(SIGN.w, SIGN.h + 6 + SIGN.row)
news.sign:Hide()
function news.MakeSignPad()
    if news.sign.pad or not UI.NewSignPad then return news.sign.pad end
    local box = news.sign
    local pad = UI.NewSignPad(box, SIGN.w, SIGN.h)
    pad:SetPoint("TOPLEFT", 0, 0)
    box.pad = pad
    box.keep = UI.CreateSleekButton(box, 150, 22, "Keep this signature", "gold")
    box.keep:SetPoint("TOPLEFT", pad, "BOTTOMLEFT", 0, -6)
    box.clear = UI.CreateSleekButton(box, 70, 22, "Clear")
    box.clear:SetPoint("LEFT", box.keep, "RIGHT", 6, 0)
    box.said = R.OnSheet(box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), nil, "LEFT")
    box.said:SetPoint("LEFT", box.clear, "RIGHT", 10, 0)
    box.clear:SetScript("OnClick", function() pad:Clear() box.said:SetText("") end)
    pad.onInk = function() box.said:SetText("") end
    box.keep:SetScript("OnClick", function()
        local code = ns.EncodeSignStrokes and ns.EncodeSignStrokes(pad.strokes)
        ns.CharSet("signDrawn", code)
        ns.CharSet("signAsked", true)
        ns.Notify("shelfChanged")
        box.said:SetText(R.Ink(code and "Kept. Your books end with it." or "Your written name signs your books.", "muted"))
    end)
    return pad
end
local function SignShow()
    local pad = news.MakeSignPad()
    if not pad then return false end
    pad:SetStrokes(ns.SignStrokes and ns.SignStrokes(ns.CharGet("signDrawn")) or {})
    news.sign.said:SetText("")
    news.sign:Show()
    return true
end

news.close = UI.CreateSleekButton(news, 90, 24, "Close", "gold")
news.close:SetPoint("BOTTOMRIGHT", -16, 14)
news.close:SetScript("OnClick", function() news:Hide() end)
-- 1.0 (the author): the author's note, for anyone who wants to read it, at the
-- foot of the update letter
news.dev = UI.CreateSleekButton(news, 110, 24, "|cffa86400Dev note|r", "gold")
news.dev:SetPoint("BOTTOM", 0, 14)
news.dev.tipTitle = "|cffffd100Dev note & future updates|r"
news.dev.tipText = "A note from the author, and ideas for future updates."
news.dev:SetScript("OnClick", function() if UI.ShowDevNote then UI.ShowDevNote() end end)
-- (the author: highlight it a bit) a soft warm wash of candlelight behind it, so
-- it stands out on the paper without a box; a little warmer under the mouse
news.devWash = news:CreateTexture(nil, "ARTWORK")
news.devWash:SetTexture("Interface\\AddOns\\Retold\\Media\\Scene\\glow.png")
news.devWash:SetPoint("CENTER", news.dev, "CENTER", 0, 0)
news.devWash:SetSize(190, 46)
local DEV_WASH = { 0.86, 0.55, 0.16 }
local function DevWash(on)
    news.devWash:SetVertexColor(DEV_WASH[1], DEV_WASH[2], DEV_WASH[3], on and 0.42 or 0.26)
end
DevWash(false)
news.dev:HookScript("OnEnter", function() DevWash(true) end)
news.dev:HookScript("OnLeave", function() DevWash(false) end)
news.dev:HookScript("OnShow", function() news.devWash:Show() end)
news.dev:HookScript("OnHide", function() news.devWash:Hide() end)
news.tour = UI.CreateSleekButton(news, 130, 24, "Show me around")
news.tour:SetPoint("BOTTOMLEFT", 16, 14)
news.tour.tipTitle = "|cffffd100Show me around|r"
news.tour.tipText = "A short guide through the study: six small notes, with an example book."
news.tour:SetScript("OnClick", function()
    news:Hide()
    local steps = news.steps
    if steps and UI.guide and UI.guide.Tour then
        UI.guide.Tour(steps)
    elseif UI.StartGuide then
        UI.StartGuide(true)
    end
end)

-- =========================================================
-- 1.0: "Show me" on the 1.0 letter, one step for each new thing it names
-- (the guide's note and arrow, UI_Guide.lua: G.Tour)
-- =========================================================
local function RoadLink() return UI.adventures and UI.adventures.roadLink end
local function Bookcase() return UI.shelf and UI.shelf.caseBtn end
UI.NEWS_TOURS = {
    ["1.0.0"] = {
        { section = "ADVENTURES", where = "BELOW", target = RoadLink, title = "Your road",
          text = "Every step your character grows is kept here, with who was there and what it came right after, and every tenth with its emblem. In a book it is told as a small moment of its own." },
        { section = "PLAYERS", title = "Letters from your travels",
          text = "People you were close to, a whole dungeon together, two evenings or two of your books, leave letters on the Companions book in the study. Each says why they wrote: accept them as companions, or pass them over." },
        { section = "ADVENTURES", title = "The map",
          text = "A run's map (See the way, on its page) keeps to the road you really walked, from place to place. A star marks wherever someone grew: point at it for the moment, click it for its page." },
        { section = "BOOK", where = "RIGHT", target = Bookcase, title = "Your books",
          text = "A book opens thicker now and ends on a quiet last page. Unfinished recordings lie on the bottom board, as scrolls and bundles that grow with them." },
        { section = "OPTIONS", title = "Your way",
          text = "Reading by the fire (word size, letters, glow and shade) has its own page here, and the window's time of day and weather are in Effects.",
          open = function() if UI.ShowOptionsPage then UI.ShowOptionsPage("FIRE") end end },
    },
}

-- How far down the letter is read: the ink line and "more below"
local function Scrolled()
    local sc = news.scroll
    local range = tonumber(sc:GetVerticalScrollRange()) or 0
    local h = tonumber(sc:GetHeight()) or 1
    local show = range > 1
    news.track:SetShown(show)
    news.thumb:SetShown(show)
    news.more:SetShown(show)
    if not show then return end
    local at = math.max(0, math.min(range, tonumber(sc:GetVerticalScroll()) or 0))
    local thumbH = math.max(24, h * h / (h + range))
    news.track:ClearAllPoints()
    news.track:SetPoint("TOPRIGHT", sc, "TOPRIGHT", 14, 0)
    news.track:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", 14, 0)
    news.thumb:SetHeight(thumbH)
    news.thumb:ClearAllPoints()
    news.thumb:SetPoint("TOPRIGHT", sc, "TOPRIGHT", 14, -math.floor((h - thumbH) * at / range))
    news.more:SetText(at < range - 2 and R.Ink("scroll for more", "muted") or "")
end
news.scroll:SetScript("OnMouseWheel", function(sc, delta)
    local range = tonumber(sc:GetVerticalScrollRange()) or 0
    sc:SetVerticalScroll(math.max(0, math.min(range, (tonumber(sc:GetVerticalScroll()) or 0) - delta * 48)))
    Scrolled()
end)

-- One section of the letter: its heading in the title's letters, a short
-- rule, and its lines, each with its word up front in the heading's ink
local function Part(i)
    local pt = news.parts[i]
    if pt then return pt end
    pt = {}
    pt.head = R.OnSheet(news.inner:CreateFontString(nil, "OVERLAY", "GameFontNormal"), nil, "LEFT")
    pcall(pt.head.SetFont, pt.head, UI.GOLD_FONT, 16, "")
    pt.rule = news.inner:CreateTexture(nil, "ARTWORK")
    pt.rule:SetTexture(UI.SOLID_TEX)
    pt.rule:SetVertexColor(0.37, 0.07, 0.03, 0.30)
    pt.rule:SetSize(120, 1)
    pt.body = R.OnSheet(news.inner:CreateFontString(nil, "OVERLAY", "GameFontHighlight"), nil, "LEFT")
    if pt.body.SetSpacing then pt.body:SetSpacing(3) end
    news.parts[i] = pt
    return pt
end

-- a line "Lead: the rest" with its lead in the heading's ink
local function Line(l)
    local lead, rest = tostring(l):match("^([^:]+):%s+(.+)$")
    if lead and #lead <= 32 then
        return R.Ink("-  ", "head") .. R.Ink(lead, "head") .. R.Ink(": " .. rest)
    end
    return R.Ink("-  ", "head") .. R.Ink(l)
end

-- the letter's sections: { head = ..., lines... } or, for an older
-- version's plain list, one section with no heading
local function Sections(entry)
    local out, loose = {}, nil
    for _, part in ipairs(entry) do
        if type(part) == "table" then
            out[#out + 1] = part
        else
            if not loose then loose = {}; out[#out + 1] = loose end
            loose[#loose + 1] = part
        end
    end
    return out
end

-- Lays the sections out at width w; returns their height
local function Layout(w)
    local y = 0
    for i, pt in ipairs(news.parts) do
        if pt.used then
            if pt.head:IsShown() then
                pt.head:ClearAllPoints()
                pt.head:SetPoint("TOPLEFT", news.inner, "TOPLEFT", 0, -y)
                y = y + math.floor((pt.head:GetStringHeight() or 16) + 0.5) + 3
                pt.rule:ClearAllPoints()
                pt.rule:SetPoint("TOPLEFT", news.inner, "TOPLEFT", 0, -y)
                y = y + 6
            end
            pt.body:SetWidth(w)
            pt.body:ClearAllPoints()
            pt.body:SetPoint("TOPLEFT", news.inner, "TOPLEFT", 0, -y)
            y = y + math.floor((pt.body:GetStringHeight() or 40) + 0.5)
            if pt.sign then
                news.sign:ClearAllPoints()
                news.sign:SetPoint("TOPLEFT", news.inner, "TOPLEFT", 12, -(y + 8))
                y = y + 8 + SIGN.h + 6 + SIGN.row
            end
            y = y + (i < #news.parts and 14 or 0)
        end
    end
    news.inner:SetSize(w, math.max(10, y))
    return y
end

-- The page fits its words: wider first, when the window is low, and
-- what is still longer scrolls
local function Fit()
    local w, h = R.Size()
    local top = news.sub:IsShown() and 74 or 56
    local width = math.max(440, math.min(620, math.floor(w * 0.6)))
    local need
    for _ = 1, 4 do
        need = top + Layout(width - 68) + 64
        if need <= h - 40 or width >= math.min(720, w - 60) then break end
        width = math.min(w - 60, width + 100)
    end
    news:SetSize(width, math.min(need, h - 20))
    news.scroll:ClearAllPoints()
    news.scroll:SetPoint("TOPLEFT", 28, -top)
    news.scroll:SetPoint("BOTTOMRIGHT", -40, 56)
    if news.scroll.UpdateScrollChildRect then news.scroll:UpdateScrollChildRect() end
    news.scroll:SetVerticalScroll(0)
    Scrolled()
end

-- The words now on the letter, plain (for the checks)
function news.Text()
    local out = {}
    for _, pt in ipairs(news.parts) do
        if pt.used then
            if pt.head:IsShown() then out[#out + 1] = pt.head:GetText() or "" end
            out[#out + 1] = pt.body:GetText() or ""
        end
    end
    return table.concat(out, "\n")
end

-- Puts a letter on the page: the version's news, or (1.0) the author's
-- note. A section with plain = true is paragraphs, not a list.
local function ShowLetter(v, lines)
    for _, pt in ipairs(news.parts) do
        pt.used, pt.sign = false, nil
        pt.head:Hide(); pt.rule:Hide(); pt.body:Hide()
    end
    news.sign:Hide()
    local words = { news.title }
    for i, sec in ipairs(Sections(lines)) do
        local pt = Part(i)
        pt.used = true
        local out = {}
        for _, l in ipairs(sec) do out[#out + 1] = sec.plain and R.Ink(l) or Line(l) end
        pt.body:SetText(table.concat(out, sec.plain and "\n\n" or "\n"))
        pt.body:Show()
        local has = type(sec.head) == "string" and sec.head ~= ""
        pt.head:SetText(has and R.Ink(sec.head, "head") or "")
        pt.head:SetShown(has)
        pt.rule:SetShown(has)
        if sec.sign and SignShow() then pt.sign = true end
        if has then words[#words + 1] = pt.head end
        words[#words + 1] = pt.body
    end
    -- a letter (1.0): its own title, a line under it and the seal; its
    -- Show me walks through what it names (else the guide, as before)
    news.title:SetText(R.Ink(lines.title or ("What's new in " .. v), "head"))
    news.sub:SetText(lines.sub and R.Ink(lines.sub, "muted") or "")
    news.sub:SetShown(lines.sub ~= nil)
    news.seal:SetShown(lines.title ~= nil)
    news.steps = lines.tour and UI.NEWS_TOURS[lines.tour] or nil
    news.tour:SetText(news.steps and "Show me" or "Show me around")
    news.tour.tipTitle = news.steps and "|cffffd100Show me|r" or "|cffffd100Show me around|r"
    news.tour.tipText = news.steps and "One small note for each new thing, where it is in the study." or "A short guide through the study: six small notes, with an example book."
    news.rule:ClearAllPoints()
    news.rule:SetPoint("TOPLEFT", 28, lines.sub and -62 or -44)
    news.rule:SetPoint("TOPRIGHT", -28, lines.sub and -62 or -44)
    news.tour:SetShown(not lines.noTour and not lines.noGuide)
    news.dev:SetShown(not lines.noTour)
    news:Show()
    Fit()
    -- 0.8.1 part 6: the page writes itself in
    UI.motion.WriteIn(words, "news writes itself")
    return true
end

function UI.ShowNews(again)
    local v, lines
    if again then
        v = ns.NewsVersion()
        lines = ns.WHATS_NEW[v]
    else
        v, lines = ns.WhatsNewToShow()
    end
    if not v or type(lines) ~= "table" then return false end
    ShowLetter(v, lines)
    -- shown: it does not come by itself again for this version
    if not again then ns.MarkWhatsNewSeen() end
    -- (the letter offers the signature: the separate question is not asked)
    for _, sec in ipairs(lines) do
        if type(sec) == "table" and sec.sign and ns.CharSet then ns.CharSet("signAsked", true) end
    end
    return true
end

-- 1.0: the author's note and the ideas ahead (Options > About)
function UI.ShowDevNote()
    if type(ns.DEV_NOTE) ~= "table" then return false end
    ns.DEV_NOTE.noTour = true
    return ShowLetter(ns.VERSION, ns.DEV_NOTE)
end
UI.AddReflow(function() if news:IsShown() then Fit() end end)

-- Once per version, when the window opens
UI.frame:HookScript("OnShow", function()
    if (UI.setup and UI.setup.Pending()) or (UI.guide and UI.guide.active) then return end
    if ns.Get("newsLetter") == "OFF" then return end
    if not ns.WhatsNewToShow() then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, function()
            if UI.frame:IsShown() and not (UI.guide and UI.guide.active) then UI.ShowNews(false) end
        end)
    else
        UI.ShowNews(false)
    end
end)
UI.frame:HookScript("OnHide", function() news:Hide() end)

-- 0.8.2: after an update a notification always pops once after entering
-- the world (never yanking open the full Study on its own): Show me
-- opens the book (the page then shows as above). Later or no answer:
-- the page still waits for the next time the window opens.
local NEWS_NOTE_AFTER = 6   -- (1.0.4) after the setup letter is offered at 5 s
local loginAlerted = false
ns.Listen("loginHold", function()
    local again = UI.news_waitingNote
    if again and not (UI.LoginHold and UI.LoginHold()) then again() end
end)
ns.On("PLAYER_ENTERING_WORLD", function()
    if loginAlerted then return end
    loginAlerted = true
    local function CheckNote()
        -- (1.0.4) the setup letter goes first and alone: the news waits
        -- for it to be signed or put aside
        if UI.LoginHold and UI.LoginHold() then
            UI.news_waitingNote = CheckNote
            return
        end
        UI.news_waitingNote = nil
        local v, lines = ns.WhatsNewToShow()
        local why = (not v and ("nothing new (seen " .. tostring(RetoldDB and RetoldDB.newsSeen) .. ")"))
            or (UI.frame:IsShown() and "the book is open")
        why = why or (ns.Get("newsLetter") == "OFF" and "switched off")
        ns.Debug("news", "login note for " .. tostring(ns.NewsVersion()) .. ": " .. (why or "shown"))
        if why then return end
        local say = (type(lines) == "table" and lines.noteSay)
            or ("Retold " .. v .. " is here, with new things in the study. See what's new?")
        ns.Tell({ kind = "news", secs = 25,
            say = say,
            buttons = {
                { label = "Show me", fn = function() if not UI.frame:IsShown() then Retold_Open("", "BOOK") end end },
                { label = "Later", notNow = true },
            } })
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(NEWS_NOTE_AFTER, CheckNote)
    else
        CheckNote()
    end
end)

-- Escape closes the page first
UI.OnEscape(function()
    if news:IsShown() then
        news:Hide()
        return true
    end
end)
