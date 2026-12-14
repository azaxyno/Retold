local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE AWAY VIEW (0.8.4: reading by the fire while you're away).
-- Features/Away/Away.lua says when ("away": "open" / "close"); this file
-- shows it. The study opens big in the middle of the screen with nothing
-- of a window about it: no close button, no grip, no key with its
-- Options tag. The room fades into the dark around the armchair corner,
-- your character sits there with the book of the story being told, and
-- the story itself flows into the air in the upper left, a word at a
-- time, up to three sentences, on a wisp of hearth smoke; then that page
-- floats up and fades and the next begins (theme `away.flow`). The
-- book's name, who wrote it and when stay small in the top left. The
-- world behind dims a little; the game's own bars are left alone.
--
-- A click on the book or the words opens that story; a click anywhere
-- else, Escape, or coming back closes it. Closing is never a yes.
--
--   UI.AwayExample()   "Test": the view until a key or a click, from the
--                      first letter or Options, then back where you were
-- =========================================================
local R = UI.room
local T = UI.ROOM_THEME.away
local AW = { lines = nil, at = 0, token = 0, pages = 0 }
UI.away = AW

local base = UI.frame:GetFrameLevel() or 40

-- the whole screen behind, darker (the author, 3 Dec: the game's bars too, so
-- it sits just under the study and is seen even when the game UI fades)
local veil = CreateFrame("Frame", nil, UIParent)
veil:SetFrameStrata("FULLSCREEN")
if veil.SetIgnoreParentAlpha then veil:SetIgnoreParentAlpha(true) end
veil:SetAllPoints(UIParent)
veil.tex = veil:CreateTexture(nil, "BACKGROUND")
veil.tex:SetAllPoints(veil)
veil.tex:SetTexture(UI.SOLID_TEX)
veil.tex:SetVertexColor(0, 0, 0, T.world)
veil:Hide()

-- the scene: over everything in the window, so nothing under it is
-- pointed at or clicked
local scene = CreateFrame("Button", nil, UI.frame)
scene:SetAllPoints(UI.frame)
scene:SetFrameLevel(base + 170)
scene:RegisterForClicks("LeftButtonUp", "RightButtonUp")
scene:Hide()
ns.WatchFrame(scene, "away view")
AW.scene = scene


-- no frame: the room becomes an oval, solid round the chair and
-- see-through toward its edge (theme `away.oval`, a mask). A mask works
-- on the textures of its own frame, so every frame of the window gets
-- one, all the same shape over the window; they come off on closing.
local masked = {}
local function Oval(on)
    for _, m in ipairs(masked) do pcall(m.tex.RemoveMaskTexture, m.tex, m.mask) end
    for i = #masked, 1, -1 do masked[i] = nil end
    if not on then return end
    local function Each(f)
        -- (not our words, and not the sleeping dragon: its clip swaps its
        -- pictures every moment, and it lies well inside the oval anyway)
        if f == AW.words or f == scene or (UI.roomMotion and f == UI.roomMotion.pet) then return end
        local mask
        for _, r in ipairs({ f:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "Texture" and r.AddMaskTexture then
                if not mask then
                    f.awayMask = f.awayMask or (f.CreateMaskTexture and f:CreateMaskTexture())
                    mask = f.awayMask
                    if not mask then return end
                    mask:SetTexture(T.oval, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                    mask:ClearAllPoints()
                    mask:SetAllPoints(UI.frame)
                end
                if pcall(r.AddMaskTexture, r, mask) then masked[#masked + 1] = { tex = r, mask = mask } end
            end
        end
        for _, c in ipairs({ f:GetChildren() }) do Each(c) end
    end
    Each(UI.frame)
    ns.Debug("ui", "away view: the oval on " .. #masked .. " pictures")
end
AW.Oval = Oval

-- =========================================================
-- The story in the air
-- =========================================================
local FL, MI, SM, TI = T.flow, T.mist, T.smoke, T.title
local F = UI.BOOK_THEME and UI.BOOK_THEME.fonts or {}
local function Font(fs, def, size)
    if not (def and pcall(fs.SetFont, fs, def.file, size, "") and fs:GetFont()) then
        pcall(fs.SetFont, fs, (def and def.fallback) or "Fonts\\FRIZQT__.TTF", size, "")
    end
end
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

local words = CreateFrame("Frame", nil, scene)
words:SetFrameLevel(scene:GetFrameLevel() + 1)
words:SetAllPoints(scene)
-- (the words stay clear while the room behind them is a little see-through)
if words.SetIgnoreParentAlpha then words:SetIgnoreParentAlpha(true) end
AW.words = words

-- the book's name, who wrote it and when
local title = words:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
title:SetJustifyH("LEFT")
title:SetTextColor(T.ink[1], T.ink[2], T.ink[3], TI.alpha)
title:SetShadowColor(0, 0, 0, 0.8); title:SetShadowOffset(1, -1)
local byline = words:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
byline:SetJustifyH("LEFT")
byline:SetTextColor(T.ink[1], T.ink[2], T.ink[3], TI.byAlpha)
byline:SetShadowColor(0, 0, 0, 0.8); byline:SetShadowOffset(1, -1)
byline:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
AW.title, AW.byline = title, byline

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
        fs = words:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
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
local function Ink(fs, l, wd, quote, size)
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

-- the next page: up to `sentences` whole sentences that fit in `rows`
-- lines, laid out word by word from the left, each with its moment
local function Page()
    local w, h = UI.frame:GetWidth() or 1000, UI.frame:GetHeight() or 600
    local grow = Share("fireWords")
    local size = math.max(13, math.floor(h * FL.size * grow + 0.5))
    local lh, maxw = h * FL.line * grow, w * FL.width
    Clear()
    smoke[1]:SetSize(w * SM.size[1], h * SM.size[2])
    smoke[2]:SetSize(w * SM.size[1], h * SM.size[2])
    local page = { words = {}, rows = 1, from = AW.at, lines = AW.lines }
    local probe = Word()
    Font(probe, select(2, Faces()), size)
    probe:SetText("x x"); local two = probe:GetStringWidth() or 0
    probe:SetText("xx"); local space = math.max(3, two - (probe:GetStringWidth() or 0))
    used = 0
    local x, row, t, n = 0, 0, 0, 0
    page.w, page.h, page.lh, page.maxw = w, h, lh, maxw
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
            Font(fs, F.title, math.max(14, math.floor(h * FL.chapter.size * grow + 0.5)))
            fs:SetTextColor(T.ink[1], T.ink[2], T.ink[3])
            fs:SetText(l.text or "")
            page.words[1] = { fs = fs, x = 0, y = 0, t = 0 }
            page.chapter = true
            AW.at = AW.at + 1
            page.rows = 1
            page.done = FL.settle + FL.chapter.read
            mist:SetSize((fs:GetStringWidth() or maxw) + w * 0.12, lh + h * 0.10)
            return page
        end
        local list = {}
        for wd in (l.text or ""):gmatch("%S+") do list[#list + 1] = wd end
        -- a sentence is never cut between two pages
        local need, fsl, quote = 0, {}, false
        for i, wd in ipairs(list) do
            local fs = Word()
            quote = Ink(fs, l, wd, quote, size)
            fs:SetText(wd)
            fsl[i] = fs
            need = need + (fs:GetStringWidth() or 0) + space
        end
        if n > 0 and row + math.floor((x + need) / math.max(1, maxw)) >= FL.rows then
            used = used - #list
            break
        end
        for i, fs in ipairs(fsl) do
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
    mist:ClearAllPoints()
    mist:SetSize(maxw + w * 0.12, page.rows * lh + h * 0.10)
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
    local bx = w * FL.at[1] + (motion and (w * FL.drift[1] * t + w * FL.sway * 0.7 * math.sin(0.35 * t + AW.pages)) or 0)
    local by = h * FL.at[2] - (motion and (h * FL.drift[2] * t + (t > p.done and h * 0.02 * (t - p.done) or 0)) or 0)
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
    local tw = (rows > 0 and p.maxw or reach) + w * 0.12
    local th = (rows + 1) * p.lh + h * 0.10
    p.mw = (p.mw or w * 0.08) + (tw - (p.mw or w * 0.08)) * math.min(1, dt * 2.5)
    p.mh = (p.mh or th) + (th - (p.mh or th)) * math.min(1, dt * 2.5)
    mist:SetSize(math.max(1, p.mw), math.max(1, p.mh))
    mist:SetPoint("TOPLEFT", scene, "TOPLEFT", bx - w * 0.06, -(by - h * 0.04))
    mist:SetAlpha(math.min(1, MI.alpha * Share("fireShade")) * out * Ease(t / 1.6) * Ease(p.mw / (w * 0.25)))
    -- the smoke, ahead of the first words
    local k = math.min(SM.steps - 1, math.max(0, (t + 0.5) / SM.play * (SM.steps - 1)))
    local a0 = math.floor(k)
    Step(smoke[1], a0); Step(smoke[2], a0 + 1)
    local m = k - a0
    local fade = (k >= SM.steps - 1) and SM.linger or 1
    for i = 1, 2 do
        smoke[i]:ClearAllPoints()
        smoke[i]:SetPoint("LEFT", scene, "TOPLEFT", bx - w * SM.size[1] * 0.6, -(by + h * 0.01))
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
            wd.fs:SetPoint("TOPLEFT", scene, "TOPLEFT", bx + wd.x, -(by + wd.y + (1 - e) * h * FL.drop + sway))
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

-- the book's name, who wrote it and when
local function Title(story)
    local w, h = UI.frame:GetWidth() or 1000, UI.frame:GetHeight() or 600
    Font(title, F.title, math.max(11, math.floor(h * TI.size + 0.5)))
    Font(byline, F.italic, math.max(10, math.floor(h * TI.by + 0.5)))
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", scene, "TOPLEFT", w * TI.at[1], -h * TI.at[2])
    local f = (story and ns.BookFacts) and ns.BookFacts(story) or {}
    title:SetText(f.title or "")
    local parts = {}
    if story and story.example then
        parts[1] = "An example book"
    else
        if f.author then parts[#parts + 1] = "by " .. ((ns.ShortName and ns.ShortName(f.author) or f.author):match("^(%S+)") or f.author) end
        if f.time and date and ns.ShortDay then parts[#parts + 1] = ns.ShortDay(date("%Y-%m-%d %H:%M", f.time)) end
    end
    if f.place and f.place ~= "" then parts[#parts + 1] = f.place end
    byline:SetText(table.concat(parts, ", "))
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
        if UI.reader.SetBook then UI.reader.SetBook(st) end
        ns.Debug("ui", "away view: the next book, " .. tostring(st.title))
    end
    return true
end

local function Start(token)
    if token ~= AW.token or not scene:IsShown() or not AW.lines or #AW.lines == 0 then return end
    motion = ns.Get("bookMotion") ~= false
    AW.pages = 0
    AW.page = Page()
    AW.page.t = 0
    if ns.SelfCheckSeen then ns.SelfCheckSeen("away view", "a page of the story came up") end
end
AW.Start = Start

-- "Don't open this when I'm away": the real no, in a corner
local never = CreateFrame("Button", nil, scene)
never:SetFrameLevel(scene:GetFrameLevel() + 2)
never.label = never:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
never.label:SetPoint("RIGHT")
never.label:SetTextColor(T.ink[1], T.ink[2], T.ink[3], 0.7)
never.label:SetText("Don't open this when I'm away")
never.under = never:CreateTexture(nil, "ARTWORK")
never.under:SetTexture(UI.SOLID_TEX)
never.under:SetVertexColor(T.ink[1], T.ink[2], T.ink[3], 0.35)
never.under:SetHeight(1)
never.under:SetPoint("TOPLEFT", never.label, "BOTTOMLEFT", 0, -1)
never.under:SetPoint("TOPRIGHT", never.label, "BOTTOMRIGHT", 0, -1)
never:SetSize(math.ceil(never.label:GetStringWidth() or 170) + 6, 18)
-- (0.8.3.1, the author) a small speaker in the corner: the fire and the rain on
-- or off (the setting `roomSound`, for the study too)
local speaker = CreateFrame("Button", nil, scene)
speaker:SetFrameLevel(scene:GetFrameLevel() + 2)
speaker:SetSize(20, 20)
speaker:SetPoint("BOTTOMRIGHT", scene, "BOTTOMRIGHT", -22, 14)
speaker.icon = speaker:CreateTexture(nil, "ARTWORK")
speaker.icon:SetAllPoints(speaker)
speaker.word = speaker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
speaker.word:SetPoint("RIGHT")
speaker.word:SetTextColor(T.ink[1], T.ink[2], T.ink[3], 0.7)
local function SyncSpeaker()
    local on = ns.Get("roomSound") ~= false
    local ok = speaker.icon.SetAtlas and pcall(speaker.icon.SetAtlas, speaker.icon,
        on and "voicechat-icon-speaker" or "voicechat-icon-speaker-mute")
    if ok and speaker.icon:GetAtlas() then
        speaker.word:SetText("")
        speaker.icon:Show()
    else
        -- (no such picture in this client: a word instead)
        speaker.icon:Hide()
        speaker.word:SetText(on and "Sound on" or "Sound off")
        speaker:SetWidth(math.ceil(speaker.word:GetStringWidth() or 60) + 4)
    end
    speaker.icon:SetVertexColor(T.ink[1], T.ink[2], T.ink[3])
    speaker:SetAlpha(0.7)
end
-- (no tooltip: the author, 3 Dec, the speaker says it all)
speaker:SetScript("OnEnter", function(self) self:SetAlpha(1) end)
speaker:SetScript("OnLeave", function(self) self:SetAlpha(0.7) end)
speaker:SetScript("OnClick", function(self)
    ns.Set("roomSound", ns.Get("roomSound") == false)
    SyncSpeaker()
end)
ns.Listen("setting", function(key) if key == "roomSound" then SyncSpeaker() end end)
SyncSpeaker()
AW.speaker = speaker
never:SetPoint("RIGHT", speaker, "LEFT", -16, 0)
never:SetScript("OnEnter", function(self) self.label:SetAlpha(1) end)
never:SetScript("OnLeave", function(self) self.label:SetAlpha(0.7) end)
never:SetScript("OnClick", function()
    ns.Set("awayReading", false)
    if ns.AwayIsOpen() then ns.AwayClose("turned off") end
    print("|cffffd100Retold|r It won't open while you're away. |cff9aa5b4Turn it on again in Options > Chronicles & Recalls > Reading by the fire.|r")
end)
AW.never = never

-- 1.0 (A20): "Change the look", quiet in the corner: the four controls on
-- a small sheet over the view (UI_FireLook.lua)
local look = CreateFrame("Button", nil, scene)
look:SetFrameLevel(scene:GetFrameLevel() + 2)
look.label = look:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
look.label:SetPoint("RIGHT")
look.label:SetTextColor(T.ink[1], T.ink[2], T.ink[3], 0.7)
look.label:SetText("Change the look")
look:SetSize(math.ceil(look.label:GetStringWidth() or 100) + 6, 18)
look:SetPoint("RIGHT", never, "LEFT", -18, 0)
look:SetScript("OnEnter", function(self) self.label:SetAlpha(1) end)
look:SetScript("OnLeave", function(self) self.label:SetAlpha(0.7) end)
look:SetScript("OnClick", function() if UI.fireLook then UI.fireLook.Float() end end)
AW.look = look

-- the window's own parts, put away and brought back
local function Chrome(show)
    local key = R.spots and R.spots.key
    local lt = UI.shelf and UI.shelf.libraryTag
    if show then
        Oval(false)
        for _, b in ipairs(UI.edges or {}) do b:Show() end
        if AW.border and UI.frame.SetBackdropBorderColor then UI.frame:SetBackdropBorderColor(unpack(AW.border)) end
        if AW.bg and UI.frame.SetBackdropColor then UI.frame:SetBackdropColor(unpack(AW.bg)) end
        AW.border, AW.bg = nil, nil
        if AW.strata then UI.frame:SetFrameStrata(AW.strata) end
        if UI.frame.SetIgnoreParentAlpha then UI.frame:SetIgnoreParentAlpha(false) end
        AW.strata = nil
        if AW.keyWas and key then key:Show() end
        for name, sp in pairs(R.spots or {}) do
            if sp.tag and AW.tagsWas and AW.tagsWas[name] then
                if not (name == "register" and UI.reader and UI.reader.Shown and UI.reader.Shown()) then
                    sp.tag:Show()
                end
            end
        end
        if AW.libTagWas and lt then lt:Show() end
        AW.tagsWas, AW.libTagWas = nil, nil
        if AW.gripWas and UI.resizeGrip then UI.resizeGrip:Show() end
        if AW.barWas and UI.statusBar then UI.statusBar:Show() end
        if UI.closeBtn then UI.closeBtn.lastInside = nil end
        if UI.SyncCloseButton then UI.SyncCloseButton() end
        return
    end
    AW.keyWas = key and key:IsShown() or false
    AW.tagsWas = {}
    for name, sp in pairs(R.spots or {}) do
        if sp.tag then
            AW.tagsWas[name] = sp.tag:IsShown() or false
            sp.tag:Hide()
        end
    end
    AW.libTagWas = lt and lt:IsShown() or false
    if lt then lt:Hide() end
    -- over the game's own bars and frames (they stay where they are, under
    -- it), and seen even when another addon fades the whole game UI away
    AW.strata = UI.frame:GetFrameStrata()
    UI.frame:SetFrameStrata("FULLSCREEN_DIALOG")
    if UI.frame.SetIgnoreParentAlpha then UI.frame:SetIgnoreParentAlpha(true) end
    AW.gripWas = UI.resizeGrip and UI.resizeGrip:IsShown() or false
    AW.barWas = UI.statusBar and UI.statusBar:IsShown() or false
    if key then key:Hide() end
    -- the wooden frame and its brass line go
    for _, b in ipairs(UI.edges or {}) do b:Hide() end
    if UI.frame.GetBackdropBorderColor and UI.frame.SetBackdropBorderColor then
        AW.border = { UI.frame:GetBackdropBorderColor() }
        UI.frame:SetBackdropBorderColor(0, 0, 0, 0)
    end
    -- and the window's dark ground behind the room, so the world shows
    -- through the oval's soft rim
    if UI.frame.GetBackdropColor and UI.frame.SetBackdropColor then
        AW.bg = { UI.frame:GetBackdropColor() }
        UI.frame:SetBackdropColor(0, 0, 0, 0)
    end
    if UI.resizeGrip then UI.resizeGrip:Hide() end
    if UI.statusBar then UI.statusBar:Hide() end
    if UI.closeBtn then UI.closeBtn:Hide() end
end

-- How far the view has come in (0 to 1): the study (solid again, the author
-- 3 Dec: see-through made her legs fade; the soft glow is the dream now)
-- with the reader in it, the glow over them, the words clear, the screen
-- dimmed
-- and the game's own UI gone (the author, 3 Dec: like DaylightUI's away screen).
-- The sleeping dragon stays solid: its clip crossfades two pictures, and
-- see-through they flicker.
local GL = T.glow
local glow = CreateFrame("Frame", nil, UI.frame)
glow:SetPoint("TOPLEFT", 1, -1)
glow:SetPoint("BOTTOMRIGHT", -1, 1)
glow:SetFrameLevel(base + 160)
glow.haze = glow:CreateTexture(nil, "ARTWORK")
glow.haze:SetAllPoints(glow)
glow.haze:SetTexture(UI.SOLID_TEX)
glow.haze:SetVertexColor(GL.haze[1], GL.haze[2], GL.haze[3], GL.haze[4])
glow.tex = glow:CreateTexture(nil, "OVERLAY")
glow.tex:SetAllPoints(glow)
pcall(glow.tex.SetBlendMode, glow.tex, "ADD")
glow.tex:SetAlpha(GL.strength)
glow:Hide()
AW.glow = glow
local function GlowLight()
    glow.tex:SetTexture((UI.room and UI.room.light == "day") and GL.day or GL.night)
    -- (1.0: the player's glow, from none to twice the first look)
    local k = Share("fireGlow")
    glow.tex:SetAlpha(math.min(1, GL.strength * k))
    glow.haze:SetVertexColor(GL.haze[1], GL.haze[2], GL.haze[3], math.min(0.4, GL.haze[4] * k))
    glow.tex:SetShown(k > 0)
end

-- 1.0: a change of the look shows at once: the glow, and the page that
-- is up laid out again with the new words, as far as it had come
function AW.Restyle()
    GlowLight()
    local p = AW.page
    if not (scene:IsShown() and p and p.lines == AW.lines and p.from) then return end
    AW.at = p.from
    local again = Page()
    again.t = math.min(p.t or 0, again.done)
    AW.page = again
end
ns.Listen("setting", function(key)
    if key == "fireWords" or key == "fireLetters" or key == "fireGlow" or key == "fireShade" then AW.Restyle() end
end)
if UI.room and UI.room.OnLight then UI.room.OnLight(function() if glow:IsShown() then GlowLight() end end) end

local function Look(k)
    UI.frame:SetAlpha(k * T.room)
    glow:SetAlpha(k)
    words:SetAlpha(k)
    veil:SetAlpha(k)
    local pet = UI.roomMotion and UI.roomMotion.pet
    if pet then pet:SetAlpha(k) end
    if AW.uiWas then UIParent:SetAlpha(AW.uiWas * (1 - k)) end
end

-- the window fades in (the room, the reader and the shade together)
local fade = CreateFrame("Frame")
fade:Hide()
fade:SetScript("OnUpdate", function(self, dt)
    self.t = (self.t or 0) + dt
    local k = math.min(1, self.t / T.open)
    -- (then it keeps watch while the view shows: the window's own opening
    -- animation sets it whole again once it ends, and the room must stay
    -- as see-through as the reader in it; the author, 3 Dec)
    if k < 1 or math.abs((UI.frame:GetAlpha() or 1) - T.room) > 0.01 then Look(k) end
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
                    if scene:IsShown() then self:Hide() end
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
        if scene:IsShown() or not ns.Get("awayReading") or not (ns.away and ns.away.away) then return end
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

local function Open(info)
    AW.before = { shown = UI.frame:IsShown(), section = ns.state.section,
        setup = UI.setup and UI.setup.frame:IsShown() or false }
    if AW.before.setup then UI.setup.Close(true) end
    -- (1.1.0: the welcome letter is put aside, never answered No)
    AW.before.letter = UI.welcomeLetter and UI.welcomeLetter.Stash() or false
    AW.story, AW.example = info.story, info.example
    AW.lines, AW.at = info.lines, 0
    AW.token = AW.token + 1
    AW.opening = true
    -- the room itself, no book open and no leaf over it
    UI.OpenStoryBook(nil)
    AW.opening = nil
    -- big, in the middle of the screen (the size you gave the window, or
    -- the usual one when yours is smaller)
    local dw, dh = UI.DefaultSize()
    local w = math.max(UI.frame:GetWidth() or 0, dw or 0)
    UI.frame:ClearAllPoints()
    UI.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    UI.frame:SetSize(w, w / (UI.ASPECT or 1.6))
    if UI.Reflow then UI.Reflow() end
    Chrome(false)
    Oval(true)
    never:SetShown(not info.example)
    speaker:Show()
    SyncSpeaker()
    AW.look:Show()
    -- the example ("Test"): any key closes it too (you are not away, so
    -- the game's own flag can't); never in combat, where it never opens
    if info.example and scene.EnableKeyboard and not (InCombatLockdown and InCombatLockdown()) then
        pcall(scene.EnableKeyboard, scene, true)
        if scene.SetPropagateKeyboardInput then pcall(scene.SetPropagateKeyboardInput, scene, false) end
    end
    AW.page = nil
    Clear()
    Title(info.story)
    scene:Show()
    veil:Show()
    GlowLight()
    glow:Show()
    local pose = {}
    for k, v in pairs(UI.reader.DEFAULT) do pose[k] = v end
    pose.story = info.story
    AW.seated = UI.reader.Show(pose)
    Others()
    -- the game's UI goes (back as it was on closing; if another addon had
    -- already faded it away, it comes back whole)
    local ui = UIParent.GetAlpha and UIParent:GetAlpha() or 1
    AW.uiWas = (ui and ui >= 0.5) and ui or 1
    local pet = UI.roomMotion and UI.roomMotion.pet
    if pet and pet.SetIgnoreParentAlpha then pet:SetIgnoreParentAlpha(true) end
    if ns.Get("bookMotion") then
        Look(0)
        fade.t = 0
    else
        Look(1)
        fade.t = T.open
    end
    fade:Show()
    local token = AW.token
    C_Timer.After(info.example and 0.6 or T.first, function() Start(token) end)
    if UI.letterPile then UI.letterPile.Sync() end
    if UI.taleStand then UI.taleStand.Sync() end
    if UI.setup and UI.setup.SyncLetter then UI.setup.SyncLetter() end
    ns.Debug("ui", "away view shown" .. (info.example and " (example)" or "") .. ", " .. #(info.lines or {}) .. " lines")
end

local function Close(why)
    if not scene:IsShown() then return end
    AW.token = AW.token + 1
    AW.page = nil
    Clear()
    if scene.EnableKeyboard and not (InCombatLockdown and InCombatLockdown()) then pcall(scene.EnableKeyboard, scene, false) end
    fade:Hide()
    UI.frame:SetAlpha(1)
    if UI.reader.SetAlpha then UI.reader.SetAlpha(1) end
    local pet = UI.roomMotion and UI.roomMotion.pet
    if pet then
        if pet.SetIgnoreParentAlpha then pet:SetIgnoreParentAlpha(false) end
        pet:SetAlpha(1)
    end
    if AW.uiWas then UIParent:SetAlpha(AW.uiWas) end
    AW.uiWas = nil
    scene:Hide()
    veil:Hide()
    glow:Hide()
    UI.reader.Hide()
    Chrome(true)
    local before, story = AW.before or {}, AW.story
    AW.before, AW.story, AW.lines = nil, nil, nil
    AW.closing = true
    -- the window goes back to the size and place you gave it
    UI.frame:Hide()
    if why == "open story" and story and not story.example then
        UI.OpenStoryBook(story.id)
    elseif why == "open letters" and UI.OpenLetters then
        UI.OpenLetters()
    elseif before.shown then
        Retold_Open("", before.section or "BOOK")
    end
    AW.closing = nil
    if before.setup then UI.setup.frame:Show() end
    if before.letter then UI.welcomeLetter.Unstash() end
    if UI.letterPile then UI.letterPile.Sync() end
    if UI.taleStand then UI.taleStand.Sync() end
    if UI.setup and UI.setup.SyncLetter then UI.setup.SyncLetter() end
    ns.Debug("ui", "away view closed: " .. tostring(why))
end

ns.Listen("away", function(what, x)
    if what == "open" then Open(x) else Close(x) end
end)

-- a click: the book or the words open the story, anywhere else closes
local function OnBook()
    local w, h = UI.frame:GetWidth() or 1, UI.frame:GetHeight() or 1
    local s = UI.frame:GetEffectiveScale() or 1
    if not GetCursorPosition then return false end
    local cx, cy = GetCursorPosition()
    local left, top = UI.frame:GetLeft() or 0, UI.frame:GetTop() or 0
    local u, v = ((cx or 0) / s - left) / w, (top - (cy or 0) / s) / h
    for _, r in ipairs(T.book) do
        if u >= r[1] and u <= r[1] + r[3] and v >= r[2] and v <= r[2] + r[4] then return true end
    end
    return false
end
AW.OnBook = OnBook
scene:SetScript("OnClick", function()
    if not ns.AwayIsOpen() then return Close("clicked") end
    if AW.story and not AW.example and OnBook() then
        ns.AwayClose("open story")
    else
        ns.AwayClose("clicked")
    end
end)

scene:SetScript("OnKeyDown", function()
    if ns.AwayIsOpen() then ns.AwayClose("clicked") else Close("clicked") end
end)

-- Escape or anything else that hides the window closes the view with it
UI.frame:HookScript("OnHide", function()
    if scene:IsShown() and not AW.closing and not AW.opening then
        if ns.AwayIsOpen() then ns.AwayClose("closed") else Close("closed") end
    end
end)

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
