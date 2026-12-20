local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE AWAY VIEW (0.8.4; rebuilt in 1.4.0 to the locked design of 19 Dec):
-- reading by the fire while you're away. Features/Away/Away.lua says when
-- ("away": "open" / "close"); UI_AwayStage.lua draws the veil and the stage
-- (the chair by the fire, your own figure standing before it, the open book
-- in front); this file tells the story in the dark column on the right, a
-- word at a time, up to three sentences, on a wisp of hearth smoke; then
-- that page floats up and fades and the next begins (theme `away.flow`).
-- The book's name, who wrote it and when stay small in the top left.
--
-- The main window is never borrowed: if it was open it is put away while
-- the view shows and comes back as it was. A click on the book opens that
-- story; the first key, moving, Escape, a click anywhere else, a fight or
-- coming back closes it. Closing is never a yes.
--
--   UI.AwayExample()   "Test": the view until a key or a click, from the
--                      first letter or Options, then back where you were
-- =========================================================
local AW = UI.away
local T = UI.ROOM_THEME.away
local AT = UI.AWAY_THEME
local stage = AW.stage
local Font, Px = AW.Font, AW.Px

local FL, MI, SM = T.flow, T.mist, T.smoke
local WT = AT.words
local F = UI.BOOK_THEME and UI.BOOK_THEME.fonts or {}
local function Ease(u) u = math.max(0, math.min(1, u)) return u * u * (3 - 2 * u) end

-- 1.0 (A20, Options > Reading by the fire): the player's own look. Each
-- is a share of the first look (100 = as it was), so untouched it stays
-- exactly as before. Letters: the book's (as before), the old print of
-- the book's titles, or the game's own.
local GAME_FONT = { file = "Fonts\\FRIZQT__.TTF" }
local function Share(key) return (tonumber(ns.Get(key)) or 100) / 100 end
local function Faces()
    local pick = ns.Get("fireLetters")
    if pick == "OLDPRINT" then return F.title or F.body, F.italic end
    if pick == "GAME" then return GAME_FONT, GAME_FONT end
    return F.body, F.italic
end
AW.Share, AW.Faces = Share, Faces

-- =========================================================
-- The story in the column
-- =========================================================
local words = CreateFrame("Frame", nil, AW.front)
words:SetAllPoints(stage)
words:SetFrameLevel(AW.LEVELS.words)
AW.words = words

-- the mist under the page, and the smoke it comes in on (two steps of
-- the smoke at once, so one melts into the next)
local mist = words:CreateTexture(nil, "BACKGROUND")
mist:SetTexture(MI.file)
mist:SetVertexColor(MI.color[1], MI.color[2], MI.color[3])
mist:SetAlpha(0)
local smoke = {}
for i = 1, 2 do
    local t = words:CreateTexture(nil, "ARTWORK", nil, i)
    t:SetTexture(SM.file)
    t:SetVertexColor(SM.color[1], SM.color[2], SM.color[3])
    t:SetAlpha(0)
    smoke[i] = t
end
local function Step(t, n)
    n = math.max(0, math.min(SM.steps - 1, n))
    local cx, cy = n % SM.cols, math.floor(n / SM.cols)
    t:SetTexCoord(cx * SM.cell[1], (cx + 1) * SM.cell[1], cy * SM.cell[2], (cy + 1) * SM.cell[2])
end

-- one FontString a word, kept for the next page
local pool, used = {}, 0
local function Word()
    used = used + 1
    local fs = pool[used]
    if not fs then
        fs = UI.BookText(words, "OVERLAY", "body", 20)
        fs:SetJustifyH("LEFT")
        fs:SetTextColor(T.ink[1], T.ink[2], T.ink[3])
        fs:SetShadowColor(0.03, 0.02, 0.01, 0.95)
        fs:SetShadowOffset(1, -1)
        pool[used] = fs
    end
    return fs
end
local function Clear()
    for i = 1, #pool do pool[i]:Hide() end
    used = 0
    mist:SetAlpha(0)
    smoke[1]:SetAlpha(0); smoke[2]:SetAlpha(0)
end

-- who is who: a name keeps its colour, softened into the cream ink so it
-- glows rather than shouts; bosses a soft ember. Returns r, g, b.
local bossHex = (ns.COLORS and ns.COLORS.boss or "dc143c"):lower()
local function NameInk(hex)
    local NM = FL.names
    if hex == bossHex then return NM.boss[1], NM.boss[2], NM.boss[3] end
    local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
    if not (r and g and b) then return T.ink[1], T.ink[2], T.ink[3] end
    local k = NM.mix
    r = (r / 255) * k + T.ink[1] * (1 - k)
    g = (g / 255) * k + T.ink[2] * (1 - k)
    b = (b / 255) * k + T.ink[3] * (1 - k)
    local l = 0.299 * r + 0.587 * g + 0.114 * b
    if l < NM.least and l > 0 then
        local f = NM.least / l
        r, g, b = math.min(1, r * f), math.min(1, g * f), math.min(1, b * f)
    end
    return r, g, b
end
AW.NameInk = NameInk

-- the face and ink of one word of a line: the story upright, what was said
-- in italic (warmer when the world's people said it), names in colour.
-- `quote` is whether the word before left a quote open; returns it for
-- the next word.
function AW.Ink(fs, l, wd, quote, size)
    local opens = wd:sub(1, 1) == '"'
    local inQuote = quote or opens
    local body, italic = Faces()
    Font(fs, inQuote and italic or body, size)
    local key = wd:gsub('^"', ""):gsub("'s$", ""):gsub("[%p]+$", "")
    local hex = not inQuote and l.names and l.names[key]
    if hex then
        fs:SetTextColor(NameInk(hex))
    elseif inQuote and l.npcSaid then
        fs:SetTextColor(FL.said[1], FL.said[2], FL.said[3])
    else
        fs:SetTextColor(T.ink[1], T.ink[2], T.ink[3])
    end
    local _, marks = wd:gsub('"', "")
    if marks % 2 == 1 then return not quote end
    return quote
end

-- The column now: left, top, width, height in the stage's units
local function Column()
    local w, h = stage:GetWidth() or 1000, stage:GetHeight() or 600
    local r = WT.rect
    return r[1] * w, r[2] * h, r[3] * w, r[4] * h, w, h
end
AW.Column = Column

-- the next page: up to `sentences` whole sentences that fit in the
-- column's rows, laid out word by word from the left, each with its moment
local function Page()
    local cx, cy, cw, ch, w, h = Column()
    local grow = Share("fireWords")
    local size = math.max(WT.least or 12, math.floor(h * WT.size * grow + 0.5))
    local lh, maxw = math.max(size + 2, h * WT.line * grow), cw
    local most = math.max(1, math.min(FL.rows, math.floor(ch / lh)))
    Clear()
    for i = 1, 2 do smoke[i]:SetSize(cw * 0.9, ch * 0.6) end
    local page = { words = {}, rows = 1, from = AW.at, lines = AW.lines, most = most }
    local probe = Word()
    Font(probe, select(2, Faces()), size)
    probe:SetText("x x"); local two = probe:GetStringWidth() or 0
    probe:SetText("xx"); local space = math.max(3, two - (probe:GetStringWidth() or 0))
    used = 0
    local x, row, t, n = 0, 0, 0, 0
    page.w, page.h, page.lh, page.maxw, page.cx, page.cy, page.size = w, h, lh, maxw, cx, cy, size
    while n < FL.sentences and AW.lines and #AW.lines > 0 do
        -- the book is over: the next older one (a page never runs from one
        -- book into the next)
        if AW.at >= #AW.lines then
            if n > 0 or not (AW.NextBook and AW.NextBook()) then break end
        end
        local l = AW.lines[AW.at + 1]
        -- a new chapter: its title alone on a page of its own
        if l.chapter then
            if n > 0 then break end
            local fs = Word()
            Font(fs, F.title, math.max(WT.least or 12, math.floor(h * WT.size * 1.2 * grow + 0.5)))
            fs:SetTextColor(T.ink[1], T.ink[2], T.ink[3])
            fs:SetWidth(maxw)
            fs:SetText(l.text or "")
            page.words[1] = { fs = fs, x = 0, y = 0, t = 0 }
            page.chapter = true
            AW.at = AW.at + 1
            page.rows = 1
            page.done = FL.settle + FL.chapter.read
            return page
        end
        local list = {}
        for wd in (l.text or ""):gmatch("%S+") do list[#list + 1] = wd end
        -- a sentence is never cut between two pages
        local need, fsl, quote = 0, {}, false
        for i, wd in ipairs(list) do
            local fs = Word()
            quote = AW.Ink(fs, l, wd, quote, size)
            fs:SetText(wd)
            fsl[i] = fs
            need = need + (fs:GetStringWidth() or 0) + space
        end
        if n > 0 and row + math.floor((x + need) / math.max(1, maxw)) >= most then
            used = used - #list
            break
        end
        for _, fs in ipairs(fsl) do
            local ww = fs:GetStringWidth() or 0
            if x > 0 and x + ww > maxw then x, row = 0, row + 1 end
            page.words[#page.words + 1] = { fs = fs, x = x, y = row * lh, t = t }
            x, t = x + ww + space, t + FL.word
        end
        t = t + FL.breath
        n, AW.at = n + 1, AW.at + 1
    end
    page.rows = row + 1
    page.done = t + FL.read
    return page
end

-- every frame while the view is up: the words of the page come in, the
-- page floats, and when it has been read it floats up and goes
local motion = true
words:SetScript("OnUpdate", function(self, dt)
    local p = AW.page
    if not p then return end
    p.t = p.t + dt
    local t = p.t
    local w, h = p.w, p.h
    local out = 1
    if t > p.done then out = 1 - Ease((t - p.done) / FL.away) end
    local bx = p.cx + (motion and (w * FL.drift[1] * t + w * FL.sway * 0.7 * math.sin(0.35 * t + AW.pages)) or 0)
    local by = p.cy - (motion and (h * FL.drift[2] * t + (t > p.done and h * 0.02 * (t - p.done) or 0)) or 0)
    -- the mist grows with the words, never ahead of them (the author, 3 Dec: it
    -- was dark before the words came)
    local reach, rows = 0, 0
    for _, wd in ipairs(p.words) do
        if t >= wd.t then
            local r = math.floor(wd.y / math.max(1, p.lh) + 0.5)
            local right = wd.x + (wd.fs:GetStringWidth() or 0)
            if r > rows then rows, reach = r, right elseif r == rows then reach = math.max(reach, right) end
        end
    end
    local pad = p.maxw * 0.10
    local tw = (rows > 0 and p.maxw or reach) + 2 * pad
    local th = (rows + 1) * p.lh + h * 0.06
    p.mw = (p.mw or pad * 2) + (tw - (p.mw or pad * 2)) * math.min(1, dt * 2.5)
    p.mh = (p.mh or th) + (th - (p.mh or th)) * math.min(1, dt * 2.5)
    mist:SetSize(math.max(1, p.mw), math.max(1, p.mh))
    mist:ClearAllPoints()
    mist:SetPoint("TOPLEFT", stage, "TOPLEFT", bx - pad, -(by - h * 0.03))
    mist:SetAlpha(math.min(1, MI.alpha * Share("fireShade")) * out * Ease(t / 1.6) * Ease(p.mw / math.max(1, p.maxw * 0.45)))
    -- the smoke, ahead of the first words
    local k = math.min(SM.steps - 1, math.max(0, (t + 0.5) / SM.play * (SM.steps - 1)))
    local a0 = math.floor(k)
    Step(smoke[1], a0); Step(smoke[2], a0 + 1)
    local m = k - a0
    local fade = (k >= SM.steps - 1) and SM.linger or 1
    for i = 1, 2 do
        smoke[i]:ClearAllPoints()
        smoke[i]:SetPoint("TOPLEFT", stage, "TOPLEFT", bx - pad, -(by - h * 0.02))
    end
    smoke[1]:SetAlpha(SM.alpha * out * fade * (1 - m))
    smoke[2]:SetAlpha(SM.alpha * out * fade * m)
    for i, wd in ipairs(p.words) do
        local u = t - wd.t
        if u < 0 then
            wd.fs:Hide()
        else
            local e = Ease(u / FL.settle)
            local sway = motion and (h * 0.002 * math.sin(0.9 * t + i * 0.7)) or 0
            wd.fs:ClearAllPoints()
            wd.fs:SetPoint("TOPLEFT", stage, "TOPLEFT", bx + wd.x, -(by + wd.y + (1 - e) * h * FL.drop + sway))
            wd.fs:SetAlpha(FL.strength * e * out)
            wd.fs:Show()
        end
    end
    if t > p.done + FL.away then
        AW.pages = AW.pages + 1
        AW.page = Page()
        AW.page.t = 0
        if ns.SelfCheckSeen then ns.SelfCheckSeen("away view", "a page of the story came up") end
    end
end)

-- the quiet line of an empty shelf, in the words' column
do
    local r = WT.rect
    AW.empty = UI.BookText(AW.front, "OVERLAY", "italic", 16)
    AW.empty:SetJustifyH("LEFT")
    AW.empty:SetJustifyV("TOP")
    AW.empty:SetTextColor(T.ink[1], T.ink[2], T.ink[3], 0.7)
    AW.empty:SetShadowColor(0.03, 0.02, 0.01, 0.95); AW.empty:SetShadowOffset(1, -1)
    AW.empty:SetText("Your shelf is still quiet. Your first adventure will wait here by the fire.")
    AW.empty:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    AW.empty:Hide()
    function AW.PlaceEmpty()
        local w, h = stage:GetWidth() or 1, stage:GetHeight() or 1
        AW.empty:ClearAllPoints()
        AW.empty:SetPoint("TOPLEFT", stage, "TOPLEFT", r[1] * w, -(r[2] + 0.04) * h)
        AW.empty:SetWidth(r[3] * w)
    end
end

-- the book's name, who wrote it and when (top left), and what a click and a
-- key do (top right)
local function Title(story)
    local f = (story and ns.BookFacts) and ns.BookFacts(story) or {}
    -- (20 Dec: a book with an empty name left the corner with only the
    -- byline; the place stands in for it, never nothing)
    local name = tostring(f.title or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local placeAsName = false
    if name == "" or name == "Untitled Story" then
        local pl = tostring(f.place or "")
        if pl ~= "" then name, placeAsName = pl, true end
    end
    AW.title:SetText(name)
    local parts = {}
    if story and story.example then
        parts[1] = "An example book"
    else
        if f.author then parts[#parts + 1] = "by " .. ((ns.ShortName and ns.ShortName(f.author) or f.author):match("^(%S+)") or f.author) end
        if f.time and date and ns.ShortDay then parts[#parts + 1] = ns.ShortDay(date("%Y-%m-%d %H:%M", f.time)) end
    end
    if f.place and f.place ~= "" and not placeAsName then parts[#parts + 1] = f.place end
    AW.byline:SetText(table.concat(parts, ", "))
    if AW.ProveTitle and C_Timer and C_Timer.After then
        C_Timer.After(0.6, function() pcall(AW.ProveTitle, placeAsName and "the place stands in for an empty name" or "the book's name") end)
    end
    local opens = story and not story.example
    AW.hint:SetText(opens and "Click the book to open it, Escape to close" or "Escape to close")
end

-- after the last page of a book, the next older one (after the oldest the
-- newest again); the example book reads itself again
function AW.NextBook()
    local st = AW.story
    if st and not st.example and ns.AwayNextStory then st = ns.AwayNextStory(st) end
    local lines = st and ns.AwayLines(st) or {}
    if #lines == 0 then return false end
    AW.at, AW.lines = 0, lines
    if st ~= AW.story then
        AW.story = st
        Title(st)
        ns.Debug("ui", "away view: the next book, " .. tostring(st.title))
    end
    return true
end

local function Start(token)
    if token ~= AW.token or not stage:IsShown() or not AW.lines or #AW.lines == 0 then return end
    motion = ns.Get("bookMotion") ~= false
    AW.pages = 0
    AW.page = Page()
    AW.page.t = 0
    if ns.SelfCheckSeen then ns.SelfCheckSeen("away view", "a page of the story came up") end
end
AW.Start = Start

-- 1.0: a change of the look shows at once: the glow, and the page that
-- is up laid out again with the new words, as far as it had come
function AW.Restyle()
    AW.Glow()
    local p = AW.page
    if not (stage:IsShown() and p and p.lines == AW.lines and p.from) then return end
    AW.at = p.from
    local again = Page()
    again.t = math.min(p.t or 0, again.done)
    AW.page = again
end
ns.Listen("setting", function(key)
    if key == "fireWords" or key == "fireLetters" or key == "fireGlow" or key == "fireShade" then AW.Restyle() end
end)

-- Other addons' away screens we know by name: hidden while ours shows
-- (only hidden, never turned off; their own settings stay as they are).
-- One we don't know is simply covered, since ours sits over the whole game
-- UI. (ElvUI's hides the whole game UI, ours with it, so it never opens
-- then: see Away.lua.)
local OTHERS = { "DaylightUIAfkScreen" }
local function Others()
    for _, name in ipairs(OTHERS) do
        local f = _G[name]
        if type(f) == "table" and f.Hide and f.IsShown then
            if not AW.hooked then AW.hooked = {} end
            if not AW.hooked[name] and f.HookScript then
                AW.hooked[name] = true
                f:HookScript("OnShow", function(self)
                    if stage:IsShown() then self:Hide() end
                end)
            end
            if f:IsShown() then
                f:Hide()
                ns.Debug("ui", "away view: " .. name .. " hidden while ours shows")
            end
        end
    end
end

-- (the author, 3 Dec) with reading by the fire on, ours takes the place of a
-- known away screen: when one comes up as you go away, ours opens at once
-- instead of after the usual wait
ns.On("PLAYER_FLAGS_CHANGED", function(_, unit)
    if unit ~= nil and unit ~= "player" then return end
    if not C_Timer then return end
    C_Timer.After(0.5, function()
        if stage:IsShown() or not ns.AwayOn() or not (ns.away and ns.away.away) then return end
        for _, name in ipairs(OTHERS) do
            local f = _G[name]
            if type(f) == "table" and f.IsShown and f:IsShown() then
                ns.Debug("ui", "away view: " .. name .. " came up, ours takes its place")
                ns.AwayOpen()
                return
            end
        end
    end)
end)

-- =========================================================
-- Open and close
-- =========================================================
local function Keys(on, example)
    if not stage.EnableKeyboard then return end
    if InCombatLockdown and InCombatLockdown() then
        -- (a combat-forced close cannot let go of the keyboard now: it does so
        -- when the fight ends)
        if not on then AW.dirtyKeys = true end
        return
    end
    AW.dirtyKeys = nil
    pcall(stage.EnableKeyboard, stage, on and true or false)
    AW.keysSwallowed = example and true or false
    if on and stage.SetPropagateKeyboardInput then pcall(stage.SetPropagateKeyboardInput, stage, not example) end
end

local function Open(info)
    AW.before = { shown = UI.frame:IsShown(), setup = UI.setup and UI.setup.frame:IsShown() or false }
    if AW.before.setup then UI.setup.Close(true) end
    -- the main window is put away untouched (never moved or resized) and
    -- comes back as it was
    if AW.before.shown then UI.frame:Hide() end
    AW.story, AW.example = info.story, info.example
    -- (who opened it, for the scrim's self-check line: a tester command names
    -- itself in AW.openAs before it opens the example)
    AW.openedBy = AW.openAs or (info.example and "example" or "away")
    AW.openAs = nil
    AW.lines, AW.at = info.lines, 0
    AW.token = AW.token + 1
    AW.never:SetShown(not info.example)
    AW.look:Show()
    AW.speaker:Show()
    AW.page = nil
    Clear()
    Title(info.story)
    AW.ShowStage(AW.poseOpts)
    AW.PlaceEmpty()
    -- an empty shelf: one quiet line where the story would drift
    local none = not info.example and #(info.lines or {}) == 0
    AW.empty:SetShown(none)
    if none and ns.SelfCheckSeen then ns.SelfCheckSeen("away view", "empty shelf line shown") end
    Keys(true, info.example)
    Others()
    local token = AW.token
    C_Timer.After(info.example and 0.6 or AT.first, function() Start(token) end)
    if UI.setup and UI.setup.SyncLetter then UI.setup.SyncLetter() end
    if UI.fireLetter then UI.fireLetter.Sync() end
    AW.ProvePieces()
    ns.Debug("ui", "away view shown" .. (info.example and " (example)" or "") .. ", " .. #(info.lines or {}) .. " lines")
end

local function Close(why)
    if not stage:IsShown() then return end
    AW.empty:Hide()
    AW.token = AW.token + 1
    AW.page = nil
    Clear()
    Keys(false)
    AW.HideStage(why)
    local before, story = AW.before or {}, AW.story
    AW.before, AW.story, AW.lines = nil, nil, nil
    AW.closing = true
    if why == "open story" and story and not story.example then
        UI.OpenStoryBook(story.id)
    elseif why == "open letters" then
        if UI.OpenNewFaces then UI.OpenNewFaces()
        elseif UI.OpenLetters then UI.OpenLetters() end
    elseif before.shown then
        UI.frame:Show()
    end
    AW.closing = nil
    if before.setup then UI.setup.frame:Show() end
    if UI.setup and UI.setup.SyncLetter then UI.setup.SyncLetter() end
    AW.lastClosed = tostring(why)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("away closed", tostring(why)) end
    if ns.SelfCheckNote then ns.SelfCheckNote("away closed", tostring(why)) end
    ns.Debug("ui", "away view closed: " .. tostring(why))
end

ns.Listen("away", function(what, x)
    if what == "open" then Open(x) else Close(x) end
end)

-- closes through the feature when it is open, else the screen alone
local function Shut(why)
    if ns.AwayIsOpen() then ns.AwayClose(why) else Close(why) end
end
AW.Shut = Shut

-- a click on the book opens the story; anywhere else on the stage or the
-- veil closes. While AW.holdOpen is set (a tester's screenshot run holds the
-- view open), a click does nothing.
AW.book:SetScript("OnClick", function()
    if AW.holdOpen then return end
    if AW.story and not AW.example then Shut("open story") else Shut("clicked") end
end)
if UI.tale and UI.tale.WatchClick then UI.tale.WatchClick(AW.book, "away open book") end
stage:SetScript("OnClick", function() if not AW.holdOpen then Shut("clicked") end end)
AW.veil:SetScript("OnClick", function() if not AW.holdOpen then Shut("clicked the veil") end end)

-- the first key closes it (Escape too). The example swallows that key; away
-- for real, every key but Escape goes on to the game as well. While
-- AW.holdOpen is set, every key but Escape is swallowed and does not close
-- (Escape, a fight, moving and a game popup still do).
stage:SetScript("OnKeyDown", function(self, key)
    if AW.holdOpen and key ~= "ESCAPE" then
        if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
            pcall(self.SetPropagateKeyboardInput, self, false)
        end
        AW.heldKey = key
        return
    end
    -- Escape in two steps: the look page first, then the view
    local look = UI.fireLook
    if key == "ESCAPE" and look and look.sheet and look.sheet:IsShown() then
        if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
            pcall(self.SetPropagateKeyboardInput, self, false)
        end
        look.HideSheet("escape")
        return
    end
    if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
        pcall(self.SetPropagateKeyboardInput, self, not AW.keysSwallowed and key ~= "ESCAPE")
    end
    Shut(key == "ESCAPE" and "escape" or "a key")
end)

-- a keyboard left on by a combat-forced close is let go when the fight ends
ns.On("PLAYER_REGEN_ENABLED", function()
    if AW.dirtyKeys and not stage:IsShown() then Keys(false) end
end)

-- moving closes it at once
ns.On("PLAYER_STARTED_MOVING", function()
    if stage:IsShown() then Shut("moved") end
end)

-- one of the game's own popups comes up: the view gives way to it
if type(hooksecurefunc) == "function" and type(StaticPopup_Show) == "function" then
    hooksecurefunc("StaticPopup_Show", function()
        if stage:IsShown() then Shut("a game popup") end
    end)
end

-- it never opens over a window of ours that is in use (the example may:
-- it comes back to where you were)
ns.QuietGuard(function(context, trigger)
    if context ~= "away" or trigger == "example" then return nil end
    if UI.frame:IsShown() then return "our window is open" end
    if UI.setup and UI.setup.frame:IsShown() then return "the letter is open" end
    if UI.welcome and UI.welcome.active then return "the welcome is open" end
end)

-- "Test" (the first letter, Options): the view until a key or a click
function UI.AwayExample()
    if ns.AwayIsOpen() then return ns.AwayClose("clicked") end
    local ok, why = ns.AwayOpen(true)
    if not ok then
        print("|cffffd100Retold|r " .. (why == "combat" and "The example waits until you are out of combat."
            or "The example can't be shown right now."))
    end
    return ok
end
