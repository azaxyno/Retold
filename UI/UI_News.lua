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
-- what Show me around tells (it plays the welcome again)
local AROUND_TIP = "Plays the welcome again: your study, the quill, an example book and the fire."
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
-- 1.1.0: a letter (a title of its own, as the 1.1.0 news) has the
-- campfire divider under its title instead of the thin line
do
    local wel = UI.ROOM_THEME.sheet.welcome
    news.divider = news:CreateTexture(nil, "ARTWORK")
    news.divider:SetTexture(wel.divider)
    news.divider:SetSize(wel.dividerW * 0.85, wel.dividerH * 0.85)
    news.divider:SetAlpha(wel.dividerAlpha)
    news.divider:Hide()
end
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
-- 1.0 (O3): a letter's line under its title, and its ink stamp
news.sub = R.OnSheet(news:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), nil, "CENTER")
news.sub:SetPoint("TOP", news.title, "BOTTOM", 0, -4)
news.sub:Hide()
-- (1.1.0: no wax; the welcome card's own ink stamp, a little turned)
do
    local wel = UI.ROOM_THEME.sheet.welcome
    news.seal = CreateFrame("Frame", nil, news)
    news.seal:SetSize(52, 52)
    news.seal:SetPoint("TOPRIGHT", -12, -8)
    news.seal.art = news.seal:CreateTexture(nil, "ARTWORK")
    news.seal.art:SetAllPoints(news.seal)
    news.seal.art:SetTexture(wel.stamp)
    if news.seal.art.SetRotation then pcall(news.seal.art.SetRotation, news.seal.art, math.rad(wel.turn or 0)) end
    news.seal:Hide()
end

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
news.devWash:Hide()  -- shown only with the button (switch: ns.DEV_NOTE_ON)
news.dev:HookScript("OnShow", function() news.devWash:Show() end)
news.dev:HookScript("OnHide", function() news.devWash:Hide() end)
news.tour = UI.CreateSleekButton(news, 130, 24, "Show me around")
news.tour:SetPoint("BOTTOMLEFT", 16, 14)
news.tour.tipTitle = "|cffffd100Show me around|r"
news.tour.tipText = AROUND_TIP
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
-- 1.1.0: "Try the new intro". A returning player is not walked through the
-- welcome by itself: the 1.1.0 letter holds this one button, and only a
-- click starts it. Brass plate (the button art), the welcome's ink stamp,
-- a warm breathing wash, a slow band of light, a few embers. All motion
-- follows Room motion (UI.onbAnim); with it off the plate is just still.
-- =========================================================
local INTRO = { w = 210, h = 46, wash = { 1.00, 0.70, 0.42 }, low = 0.22, high = 0.5, breath = 3.2,
    sweepEvery = 6, sweepSecs = 1.1, embers = 5 }
news.INTRO = INTRO
local intro = CreateFrame("Button", nil, news)
intro:SetSize(INTRO.w, INTRO.h)
intro:SetPoint("BOTTOM", 0, 10)
intro:SetFrameLevel(news:GetFrameLevel() + 6)
intro:Hide()
ns.WatchFrame(intro, "news intro button")
news.intro = intro
-- the warm wash behind the plate (its own frame, so it can breathe)
intro.washF = CreateFrame("Frame", nil, news)
intro.washF:SetFrameLevel(news:GetFrameLevel() + 5)
intro.washF:SetPoint("CENTER", intro, "CENTER", 0, 0)
intro.washF:SetSize(INTRO.w + 90, INTRO.h + 54)
intro.washF:EnableMouse(false)
intro.wash = intro.washF:CreateTexture(nil, "BACKGROUND")
intro.wash:SetAllPoints(intro.washF)
intro.wash:SetTexture("Interface\\AddOns\\Retold\\Media\\Scene\\glow.png")
intro.wash:SetBlendMode("ADD")
intro.wash:SetVertexColor(INTRO.wash[1], INTRO.wash[2], INTRO.wash[3], 1)
intro.washF:SetAlpha(INTRO.low + 0.1)
intro.washF:Hide()
-- the brass plate (no box behind it: a flat shade showed as a dark rectangle in game)
intro.plate = intro:CreateTexture(nil, "ARTWORK")
intro.plate:SetTexture("Interface\\AddOns\\Retold\\Media\\Paper\\button.png")
intro.plate:SetAllPoints(intro)
-- the stamp at the plate's left end
do
    local wel = UI.ROOM_THEME.sheet.welcome
    intro.stamp = intro:CreateTexture(nil, "OVERLAY")
    intro.stamp:SetTexture(wel.stamp)
    intro.stamp:SetSize(INTRO.h - 6, INTRO.h - 6)
    intro.stamp:SetPoint("LEFT", 8, 0)
    if intro.stamp.SetRotation then pcall(intro.stamp.SetRotation, intro.stamp, math.rad(wel.turn or 0)) end
end
intro.label = intro:CreateFontString(nil, "OVERLAY", "GameFontNormal")
intro.label:SetPoint("LEFT", intro.stamp, "RIGHT", 6, 0)
intro.label:SetPoint("RIGHT", -16, 0)
intro.label:SetJustifyH("CENTER")
intro.label:SetWordWrap(false)
pcall(intro.label.SetFont, intro.label, UI.GOLD_FONT, 15, "")
intro.label:SetTextColor(0.24, 0.10, 0.04)
intro.label:SetShadowColor(1, 0.9, 0.65, 0.35)
intro.label:SetShadowOffset(0, -1)
intro.label:SetText("Try the new intro")
-- the band of light crosses inside the plate only
intro.clip = CreateFrame("Frame", nil, intro)
intro.clip:SetPoint("TOPLEFT", 6, -5)
intro.clip:SetPoint("BOTTOMRIGHT", -6, 5)
if intro.clip.SetClipsChildren then intro.clip:SetClipsChildren(true) end
intro.clip:SetFrameLevel(intro:GetFrameLevel() + 2)
intro.clip:EnableMouse(false)
intro.band = CreateFrame("Frame", nil, intro.clip)
intro.band:SetSize(90, INTRO.h - 10)
intro.band:SetPoint("LEFT", intro.clip, "LEFT", -90, 0)
intro.band:SetAlpha(0)
intro.band:EnableMouse(false)
intro.band:Hide()
intro.band.tex = intro.band:CreateTexture(nil, "OVERLAY")
intro.band.tex:SetAllPoints(intro.band)
intro.band.tex:SetTexture("Interface\\AddOns\\Retold\\Media\\Paper\\retold-ink-sweep.png")
intro.band.tex:SetBlendMode("ADD")
intro.tipTitle = "|cffffd100Try the new intro|r"
intro.tipText = "A short walk through your study, the quill, an example book and the fire. Only if you want it: nothing else changes."
intro.tipAnchor = "ANCHOR_TOP"
intro:SetScript("OnEnter", function(self)
    self.washF:SetAlpha(INTRO.high + 0.2)
    if GameTooltip and GameTooltip.SetOwner then
        GameTooltip:SetOwner(self, self.tipAnchor or "ANCHOR_TOP")
        GameTooltip:SetText(self.tipTitle, 1, 1, 1)
        GameTooltip:AddLine(self.tipText, 1, 1, 1, true)
        GameTooltip:Show()
    end
    local A = UI.onbAnim
    if A and not intro.sweeping then A.Sweep(intro.band, INTRO.w - 12 + 90, INTRO.sweepSecs, 0.55) end
end)
intro:SetScript("OnLeave", function(self)
    self.washF:SetAlpha(INTRO.low + 0.1)
    if GameTooltip then GameTooltip:Hide() end
end)
intro:SetScript("OnClick", function()
    local A = UI.onbAnim
    local function Go()
        news:Hide()
        ns.Debug("news", "intro button clicked: the welcome starts")
        if UI.ShowWelcome then UI.ShowWelcome() end
    end
    if A and A.Press then A.Press(intro.plate, Go) else Go() end
end)

-- The loop: the wash breathes, a band crosses every few seconds, embers rise
local function IntroLoop(on)
    local A = UI.onbAnim
    if not A then return end
    intro.breath = intro.breath or A.Breath(intro.washF, "news intro wash", INTRO.low, INTRO.high, INTRO.breath) or false
    A.Play(intro.breath or nil, on)
    if not intro.embers and A.NewEmbers then
        intro.embers = A.NewEmbers(intro, INTRO.embers, intro:GetFrameLevel() + 4)
    end
    if intro.embers then
        if on and A.Moving() then
            intro.embers:Drift(intro, "TOP", A.Spots(INTRO.embers, INTRO.w - 70, { y = -6, size = { 8, 13 },
                rise = { 36, 70 }, secs = { 3.2, 5 }, sway = 7, peak = 0.85, gap = 0.9 }))
        else
            intro.embers:Stop()
        end
    end
    -- (a band every few seconds, only while the letter shows)
    intro.sweepRun = (intro.sweepRun or 0) + 1
    local run = intro.sweepRun
    if on and A.Moving() and C_Timer and C_Timer.After then
        local function Tick()
            if run ~= intro.sweepRun or not intro:IsShown() then return end
            A.Sweep(intro.band, INTRO.w - 12 + 90, INTRO.sweepSecs, 0.5)
            C_Timer.After(INTRO.sweepEvery, Tick)
        end
        C_Timer.After(1.2, Tick)
    end
end

-- Shown or hidden with the letter: the button of a begun account only
function news.ShowIntro(on)
    on = on and true or false
    intro:SetShown(on)
    intro.washF:SetShown(on)
    IntroLoop(on)
    if on then
        local A = UI.onbAnim
        ns.SelfCheckSeen("news intro button", string.format("shown %dx%d, motion %s", INTRO.w, INTRO.h,
            (A and A.Moving()) and "on" or "off"))
        -- (what is really drawn, for the next logout: every layer of the button)
        local layers = {}
        for _, t in ipairs({ { "plate", intro.plate }, { "stamp", intro.stamp }, { "wash", intro.wash }, { "band", intro.band.tex } }) do
            local tex = t[2]
            layers[#layers + 1] = t[1] .. "=" .. ((tex.IsShown and tex:IsShown()) and "shown" or "hidden")
                .. "/" .. tostring(tex.GetBlendMode and tex:GetBlendMode() or "?")
        end
        ns.SelfCheckSeen("news intro layers", table.concat(layers, " "))
        ns.Debug("news", "intro button layers: " .. table.concat(layers, " ") .. " (no dark box behind the plate)")
        ns.Debug("news", string.format("intro button shown (%dx%d, wash %s, embers %s, motion %s)", INTRO.w, INTRO.h,
            tostring(intro.breath and "breathing" or "still"), tostring(intro.embers and "yes" or "no"),
            (A and A.Moving()) and "on" or "off"))
    end
end
news:HookScript("OnHide", function() news.ShowIntro(false) end)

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

-- 1.3.0 (the author): a section with compare = true is a book comparison,
-- not a list: each of its lines "Label: excerpt" stands in a parchment
-- quote panel of its own, side by side (the first on the left in quiet
-- ink, the next on the right in the heading's warm ink), the excerpt in
-- the books' serif letters. Older letters never set it and read as before.
local CMP = { gap = 14, pad = 10, label = 13, body = 14, minWidth = 680,
    bodyFont = "Interface\\AddOns\\Retold\\Media\\Fonts\\EBGaramond-Regular.ttf",
    fallback = "Fonts\\FRIZQT__.TTF",
    tint = { 0.62, 0.44, 0.20, 0.10 }, edge = { 0.42, 0.30, 0.14, 0.45 } }
news.CMP = CMP

-- one quote panel (made once, kept on the section's part)
local function ComparePanel(pt, k)
    pt.cmp = pt.cmp or {}
    local c = pt.cmp[k]
    if c then return c end
    c = CreateFrame("Frame", nil, news.inner)
    c.tint = c:CreateTexture(nil, "BACKGROUND")
    c.tint:SetTexture(UI.SOLID_TEX)
    c.tint:SetVertexColor(CMP.tint[1], CMP.tint[2], CMP.tint[3], CMP.tint[4])
    c.tint:SetAllPoints(c)
    c.edges = {}
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = c:CreateTexture(nil, "BORDER")
        t:SetTexture(UI.SOLID_TEX)
        t:SetVertexColor(CMP.edge[1], CMP.edge[2], CMP.edge[3], CMP.edge[4])
        t:SetPoint(e[1]); t:SetPoint(e[2])
        if e[1] == "TOPLEFT" and e[2] == "BOTTOMLEFT" or e[1] == "TOPRIGHT" then t:SetWidth(1) else t:SetHeight(1) end
        c.edges[#c.edges + 1] = t
    end
    c.label = R.OnSheet(c:CreateFontString(nil, "OVERLAY", "GameFontNormal"), nil, "LEFT")
    pcall(c.label.SetFont, c.label, UI.GOLD_FONT, CMP.label, "")
    c.label:SetPoint("TOPLEFT", CMP.pad, -CMP.pad)
    c.body = R.OnSheet(c:CreateFontString(nil, "OVERLAY", "GameFontHighlight"), nil, "LEFT")
    local ok, set = pcall(c.body.SetFont, c.body, CMP.bodyFont, CMP.body, "")
    if not ok or set == false then pcall(c.body.SetFont, c.body, CMP.fallback, CMP.body - 1, "") end
    if c.body.SetSpacing then c.body:SetSpacing(3) end
    c:Hide()
    pt.cmp[k] = c
    return c
end

-- fills a compare section's panels from its lines; returns them
local function CompareFill(pt, sec)
    local shown = {}
    for k, l in ipairs(sec) do
        local c = ComparePanel(pt, k)
        local label, rest = tostring(l):match("^([^:]+):%s+(.+)$")
        c.label:SetText(R.Ink(label or "", k == 1 and "muted" or "head"))
        c.body:SetText(R.Ink(rest or l))
        c:Show()
        shown[#shown + 1] = c
    end
    for k = #sec + 1, #(pt.cmp or {}) do pt.cmp[k]:Hide() end
    return shown
end

-- lays a section's panels side by side from the top y at width w;
-- every panel takes the tallest one's height; returns that height
local function CompareLayout(pt, y, w)
    local n = 0
    for _, c in ipairs(pt.cmp or {}) do if c:IsShown() then n = n + 1 end end
    if n == 0 then return 0 end
    local cw = math.floor((w - CMP.gap * (n - 1)) / n)
    local tall = 0
    for _, c in ipairs(pt.cmp) do
        if c:IsShown() then
            c.label:SetWidth(cw - 2 * CMP.pad)
            c.body:SetWidth(cw - 2 * CMP.pad)
            c.body:ClearAllPoints()
            c.body:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -5)
            local h = math.floor((c.label:GetStringHeight() or 14) + 5 + (c.body:GetStringHeight() or 40) + 2 * CMP.pad + 0.5)
            tall = math.max(tall, h)
        end
    end
    local x = 0
    for _, c in ipairs(pt.cmp) do
        if c:IsShown() then
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", news.inner, "TOPLEFT", x, -y)
            c:SetSize(cw, tall)
            x = x + cw + CMP.gap
        end
    end
    pt.cmpW, pt.cmpH = cw, tall
    return tall
end

-- what the comparison really draws, for the next logout: panel sizes,
-- column widths, the body font, the letter's height against what it needs,
-- whether the words scroll, and whether a panel runs under the buttons
local function CompareReport(v)
    for i, pt in ipairs(news.parts) do
        if pt.used and pt.compare then
            local cols = {}
            for k, c in ipairs(pt.cmp or {}) do
                if c:IsShown() then
                    local file, size = c.body:GetFont()
                    local lh, bh = c.label:GetStringHeight() or 0, c.body:GetStringHeight() or 0
                    cols[#cols + 1] = string.format("%d '%s' %dx%d label %d body %d font %s %s%s", k,
                        tostring(c.label:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""),
                        math.floor(tonumber(c:GetWidth()) or 0), math.floor(tonumber(c:GetHeight()) or 0),
                        math.floor(lh + 0.5), math.floor(bh + 0.5), tostring(file or "?"):match("([^\\]+)$") or "?", tostring(size or "?"),
                        (lh + 5 + bh + 2 * CMP.pad > (tonumber(c:GetHeight()) or 0) + 1) and " CLIPS" or "")
                end
            end
            local range = tonumber(news.scroll:GetVerticalScrollRange()) or 0
            local sb = news.scroll:GetBottom() or 0
            local ct = news.close:GetTop() or 0
            local info = string.format("section %d | columns %d, width %d, gap %d | %s | letter %dx%d, words %d, scroll %s | close top %d vs words bottom %d %s",
                i, #cols, pt.cmpW or 0, CMP.gap, table.concat(cols, " ; "),
                math.floor(tonumber(news:GetWidth()) or 0), math.floor(tonumber(news:GetHeight()) or 0),
                math.floor(tonumber(news.inner:GetHeight()) or 0), range > 1 and string.format("%d px", math.floor(range)) or "none",
                math.floor(ct), math.floor(sb), (ct > 0 and sb > 0 and ct > sb) and "OVERLAP" or "clear")
            ns.Debug("news", "letter " .. tostring(v) .. " comparison: " .. info)
            ns.SelfCheckSeen("news comparison", info)
        end
    end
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
            if pt.compare then
                y = y + 4 + CompareLayout(pt, y + 4, w)
            else
                pt.body:SetWidth(w)
                pt.body:ClearAllPoints()
                pt.body:SetPoint("TOPLEFT", news.inner, "TOPLEFT", 0, -y)
                y = y + math.floor((pt.body:GetStringHeight() or 40) + 0.5)
            end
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
    local top = (news.sub:IsShown() and 74 or 56) + (news.divider:IsShown() and 18 or 0)
    local width = math.max(440, math.min(620, math.floor(w * 0.6)))
    -- (1.3.0: two columns side by side need the wider page)
    for _, pt in ipairs(news.parts) do
        if pt.used and pt.compare then width = math.max(width, math.min(CMP.minWidth, w - 60)) end
    end
    local need
    for _ = 1, 4 do
        need = top + Layout(width - 68) + 64 + (news.intro:IsShown() and 22 or 0)
        if need <= h - 40 or width >= math.min(720, w - 60) then break end
        width = math.min(w - 60, width + 100)
    end
    news:SetSize(width, math.min(need, h - 20))
    news.scroll:ClearAllPoints()
    news.scroll:SetPoint("TOPLEFT", 28, -top)
    news.scroll:SetPoint("BOTTOMRIGHT", -40, 56 + (news.intro:IsShown() and 22 or 0))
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
            if pt.compare then
                for _, c in ipairs(pt.cmp or {}) do
                    if c:IsShown() then out[#out + 1] = (c.label:GetText() or "") .. "\n" .. (c.body:GetText() or "") end
                end
            else
                out[#out + 1] = pt.body:GetText() or ""
            end
        end
    end
    return table.concat(out, "\n")
end

-- Puts a letter on the page: the version's news, or (1.0) the author's
-- note. A section with plain = true is paragraphs, not a list.
local function ShowLetter(v, lines)
    for _, pt in ipairs(news.parts) do
        pt.used, pt.sign, pt.compare = false, nil, nil
        pt.head:Hide(); pt.rule:Hide(); pt.body:Hide()
        for _, c in ipairs(pt.cmp or {}) do c:Hide() end
    end
    news.sign:Hide()
    local words = { news.title }
    for i, sec in ipairs(Sections(lines)) do
        local pt = Part(i)
        pt.used = true
        local panels
        if sec.compare then
            pt.compare = true
            pt.body:SetText("")
            panels = CompareFill(pt, sec)
        else
            local out = {}
            for _, l in ipairs(sec) do out[#out + 1] = sec.plain and R.Ink(l) or Line(l) end
            pt.body:SetText(table.concat(out, sec.plain and "\n\n" or "\n"))
            pt.body:Show()
        end
        local has = type(sec.head) == "string" and sec.head ~= ""
        pt.head:SetText(has and R.Ink(sec.head, "head") or "")
        pt.head:SetShown(has)
        pt.rule:SetShown(has)
        if sec.sign and SignShow() then pt.sign = true end
        if has then words[#words + 1] = pt.head end
        if panels then
            for _, c in ipairs(panels) do words[#words + 1] = c end
        else
            words[#words + 1] = pt.body
        end
    end
    -- a letter (1.0): its own title, a line under it and the stamp; its
    -- Show me walks through what it names (else the guide, as before)
    news.title:SetText(R.Ink(lines.title or ("What's new in " .. v), "head"))
    news.sub:SetText(lines.sub and R.Ink(lines.sub, "muted") or "")
    news.sub:SetShown(lines.sub ~= nil)
    news.seal:SetShown(lines.title ~= nil)
    news.steps = lines.tour and UI.NEWS_TOURS[lines.tour] or nil
    news.tour:SetText(news.steps and "Show me" or "Show me around")
    news.tour.tipTitle = news.steps and "|cffffd100Show me|r" or "|cffffd100Show me around|r"
    news.tour.tipText = news.steps and "One small note for each new thing, where it is in the study." or AROUND_TIP
    news.rule:ClearAllPoints()
    news.rule:SetPoint("TOPLEFT", 28, lines.sub and -62 or -44)
    news.rule:SetPoint("TOPRIGHT", -28, lines.sub and -62 or -44)
    news.divider:ClearAllPoints()
    news.divider:SetPoint("TOP", 0, lines.sub and -56 or -38)
    news.divider:SetShown(lines.title ~= nil)
    news.rule:SetShown(lines.title == nil)
    news.close:SetText(lines.closeText or "Close")
    news.tour:SetShown(not lines.noTour and not lines.noGuide)
    news.dev:SetShown(ns.DEV_NOTE_ON == true and not lines.noTour)
    news:Show()
    -- (1.1.0: a begun account is offered the new intro here; it starts only on a click)
    news.intro:SetShown(lines.intro == true and not ns.Dormant())
    news.intro.washF:SetShown(news.intro:IsShown())
    Fit()
    news.ShowIntro(news.intro:IsShown())
    -- (what the letter really shows, for the next logout: its title, line and first heading)
    do
        local pt = news.parts[1]
        local info = string.format("title %s '%s' | sub %s | first heading %s '%s' | width %d",
            news.title:IsShown() and "shown" or "hidden", tostring(news.title:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""),
            news.sub:IsShown() and "shown" or "hidden",
            (pt and pt.head:IsShown()) and "shown" or "hidden", pt and tostring(pt.head:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "-",
            math.floor(tonumber(news:GetWidth()) or 0))
        ns.Debug("news", "letter " .. tostring(v) .. ": " .. info)
        ns.SelfCheckSeen("news letter heads", info)
        CompareReport(v)
    end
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
    if ns.DEV_NOTE_ON ~= true or type(ns.DEV_NOTE) ~= "table" then return false end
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
local NEWS_NOTE_AFTER = 6   -- (1.1.0) after the setup letter is offered at 5 s
local loginAlerted = false
ns.Listen("loginHold", function()
    local again = UI.news_waitingNote
    if again and not (UI.LoginHold and UI.LoginHold()) then again() end
end)
ns.On("PLAYER_ENTERING_WORLD", function()
    if loginAlerted then return end
    loginAlerted = true
    local function CheckNote()
        -- (1.1.0) the setup letter goes first and alone: the news waits
        -- for it to be signed or put aside
        if UI.LoginHold and UI.LoginHold() then
            UI.news_waitingNote = CheckNote
            return
        end
        UI.news_waitingNote = nil
        -- (1.1.0: like the welcome, never in a fight, a dungeon, a flight or a loading screen: it waits)
        local may, quiet = ns.QuietMay("welcome", "news")
        if not may then
            ns.Debug("news", "login note waits: " .. tostring(quiet))
            if C_Timer and C_Timer.After then C_Timer.After(10, CheckNote) end
            return
        end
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
