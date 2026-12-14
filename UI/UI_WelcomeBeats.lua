local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WELCOME'S STUDY BEATS (1 to 3): the second half of the welcome,
-- split from UI_Welcome.lua (which holds the contract, the cover, Start,
-- End and the ways in). It plugs its beats in through Wf.Beat / Wf.OnEnd.
-- Beats 1 to 3: the ribbon at the foot of the study, the quill under a
-- spot of light and the party's line, the example book open at the party
-- facing Chapter 1 with a caption under it, then the same book as its
-- two-page tale with its own caption, then the tale back to the shelf and
-- a memory rising from the fire.
-- =========================================================
local Wf = UI.welcome
local A = UI.onbAnim
local R = UI.room
local host = R.frame or UI.frame
local cover = Wf.cover

-- =========================================================
-- THE STUDY'S BEATS (1 to 3). Every piece is a child of the study
-- window, above the room and the cover; every place comes from the room's
-- theme (shares of the painting, kept through a resize). Nothing here is
-- the room's own: the quill is the welcome's button over the painted
-- one, the party's line is drawn in the study (never chat).
-- =========================================================
local Kt = UI.welcomeKit
local T = UI.ROOM_THEME
local P = { placed = {} }   -- the beats' pieces
Wf.pieces = P

Wf.WORDS = {
    ribbonTitle = "Welcome to your Study.",
    ribbonLine = "Play as you always do -- Retold turns your adventures with friends into living books.",
    seeHow = "See how it works",
    notNow = "Not now",
    notNowTip = "Keeps Retold completely off until you open /retold and begin.",
    -- (an account that has begun: Retold stays on, nothing changes)
    closeTip = "Closes the welcome. Retold keeps going as before, and nothing changes.",
    clickQuill = "Click the quill",
    caption = "Your dungeons, raids (Alpha), and party outings bind themselves into chapters like this. Talk, banter, and live the run -- your words shape the story.",
    short = "See the short version",
    taleTitle = "Or just read the summary.",
    taleLine = "Every book also opens as this two-page tale: the run at a glance, its best moments and what you brought home. Read it here, and turn to the full book whenever you like.",
    later = "Watch what happens later",
    memory = "\"...remember when the healer forgot to cure poison, and you laughed all the way back?\"",
    fireTitle = "Memories find you by the fire.",
    fireBody = "Rest at a campfire or take a flight path, and moments from your old books -- and the Companions you travel with -- will drift back to you.",
    prefs = "Continue",
}
-- sizes in pixels at the default window width, shares of the painting,
-- and the timings (seconds)
Wf.LOOK = {
    ribbonH = 78, captionPad = 10, footGap = 14, fireCardW = 370, memoryW = 300,
    ring = 150, button = { 210, 30 },
    -- the spot of light: how wide (a share of the window's width)
    spot = { quill = 0.30, bookcase = 0.55, fire = 0.48 },
    -- the memory's top and the fire card's top left (shares)
    memory = { 0.8255, 0.35 }, fireCard = { 0.0625, 0.27 },
    toastUp = 0.10,     -- the party's line: this far over the quill's top
    glow = { 1.00, 0.60, 0.25, size = 2.2, low = 0.25, high = 0.55, secs = 2.6 },
    flash = { 1.00, 0.78, 0.42, peak = 0.8, secs = 0.4 },
    -- (the author 9 Dec: the party's line stays about 2.9 s before the book opens)
    toastIn = 0.3, toastHold = 2.6, sweep = 0.65, sweepBook = 0.28, ringOut = 0.25,
    -- the two-page tale: the book closes, the ink sweeps, the tale rises in
    -- over the dimmed study and its caption follows; later it glides back
    -- toward the bookcase (pixels and seconds)
    taleAfter = 0.45, taleRise = 18, taleIn = 0.45, taleCapAfter = 0.3, taleAway = 0.4, taleGap = 12,
    shelve = 0.4, glide = 0.7, rise = 28, riseSecs = 1.2, noteIn = 0.3,
}
local LOOK = Wf.LOOK
local WORDS = Wf.WORDS

-- A frame on a share of the painting around (cx, cy), `size` a share of
-- the width (square), or on a rect; placed again on every resize
local function Around(frame, cx, cy, size)
    P.placed[frame] = { cx, cy, size }
    local w, h = R.Size()
    frame:ClearAllPoints()
    if size then frame:SetSize(size * w, size * w) end
    frame:SetPoint("CENTER", R.frame, "TOPLEFT", cx * w, -cy * h)
end
local function OnRect(frame, rect)
    P.placed[frame] = { rect = rect }
    R.Place(frame, rect)
    R.placed[#R.placed] = nil   -- (kept in our own list, not the room's)
end
local function Replace()
    for frame, p in pairs(P.placed) do
        if p.rect then OnRect(frame, p.rect) else Around(frame, p[1], p[2], p[3]) end
    end
end

-- Where things are in the painting
local function QuillMid()
    local q = T.objects.quill.rect
    return q[1] + q[3] / 2, q[2] + q[4] / 2, q
end
local function FireMid()
    local F = T.fire
    return F.at[1], F.at[2] - F.height / 2
end
local function BookcaseMid()
    local b = T.layers.bookcase.rect
    return b[1] + b[3] / 2, b[2] + b[4] / 2
end
-- How far a window over the screen must move to reach the bookcase's
-- middle, in that window's own units (0, 0 when the game cannot say)
local function TowardBookcase(frame)
    local ok, dx, dy = pcall(function()
        local bx, by = BookcaseMid()
        local w, h = R.Size()
        local rs, fs = R.frame:GetEffectiveScale(), frame:GetEffectiveScale()
        local cx, cy = frame:GetCenter()
        local tx, ty = (R.frame:GetLeft() + bx * w) * rs, (R.frame:GetTop() - by * h) * rs
        return (tx - cx * fs) / fs, (ty - cy * fs) / fs
    end)
    if ok and tonumber(dx) and tonumber(dy) then return dx, dy end
    return 0, 0
end
-- one step at the default width
local function U(px) return math.floor(px * R.Unit() + 0.5) end

-- the layer the beats' pieces lie on: over the cover, clipped to the window
local base = (UI.frame:GetFrameLevel() or 40) + 100
local layer = CreateFrame("Frame", nil, host)
layer:SetAllPoints(host)
layer:SetFrameLevel(base + 4)
layer:EnableMouse(false)
if layer.SetClipsChildren then pcall(layer.SetClipsChildren, layer, true) end
layer:Hide()
P.layer = layer
ns.WatchFrame(layer, "welcome study beats")

local embers = A.NewEmbers(layer, 10, base + 5)
P.embers = embers
-- (where the fire's sparks rise: the embers' anchor)
local sparks = CreateFrame("Frame", nil, layer)
sparks:SetSize(4, 4)
P.sparks = sparks
local function EmberDrift(n, gap)
    local s = T.fire.sparks
    Around(sparks, s[1] + s[3] / 2, s[2])
    local w, h = R.Size()
    embers:Drift(sparks, "CENTER", A.Spots(n, s[3] * w, { y = 0, size = { 10, 16 },
        rise = { s[4] * h * 0.8, s[4] * h * 1.4 }, secs = { 3.0, 4.5 }, sway = 10, peak = 0.85, gap = gap }))
end

-- ---------------------------------------------------------
-- The spot of light: a soft hole in the dark, with four dark sheets
-- reaching past the window from its sides (the cover clips them)
-- ---------------------------------------------------------
local hole = CreateFrame("Frame", nil, cover)
hole:EnableMouse(false)
hole.light = hole:CreateTexture(nil, "BACKGROUND")
hole.light:SetAllPoints(hole)
hole.light:SetTexture(Kt.ART.hole)
hole.light:SetVertexColor(1, 1, 1, Wf.COVER)
hole.sides = {}
do
    local FAR = 4000
    local function Side(p1, r1, p2, r2, w, h)
        local t = hole:CreateTexture(nil, "BACKGROUND")
        t:SetColorTexture(0, 0, 0, Wf.COVER)
        t:SetPoint(p1, hole, r1)
        t:SetPoint(p2, hole, r2)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        hole.sides[#hole.sides + 1] = t
    end
    Side("TOPRIGHT", "TOPLEFT", "BOTTOMRIGHT", "BOTTOMLEFT", FAR)
    Side("TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", FAR)
    -- (top and bottom reach past the left and right sheets too)
    local top = hole:CreateTexture(nil, "BACKGROUND")
    top:SetColorTexture(0, 0, 0, Wf.COVER)
    top:SetPoint("BOTTOM", hole, "TOP")
    top:SetSize(2 * FAR, FAR)
    local bottom = hole:CreateTexture(nil, "BACKGROUND")
    bottom:SetColorTexture(0, 0, 0, Wf.COVER)
    bottom:SetPoint("TOP", hole, "BOTTOM")
    bottom:SetSize(2 * FAR, FAR)
    hole.sides[3], hole.sides[4] = top, bottom
end
hole:Hide()
cover.hole = hole
P.hole = hole

-- The cover's third look: dark but for a spot of light around (cx, cy)
local plainCover = Wf.Cover
function Wf.Cover(look, cx, cy, size)
    if look ~= "spot" then
        hole:Hide()
        return plainCover(look)
    end
    plainCover("clear")
    Around(hole, cx, cy, size)
    hole:Show()
end

-- ---------------------------------------------------------
-- Pieces of paper in the dark wood (the ribbon, the caption, the fire's
-- card): a frame with its words, a button and a Not now
-- ---------------------------------------------------------
local function NotNowLink(parent, kind)
    local l = Kt.Link(parent, WORDS.notNow, kind or "muted", 14)
    l.tipTitle = "|cffffd100" .. WORDS.notNow .. "|r"
    l.tipText = WORDS.notNowTip
    Wf.notNows[#Wf.notNows + 1] = l
    l:SetScript("OnClick", function() Wf.End("no") end)
    return l
end

local function Note(name, level, w)
    local f = CreateFrame("Frame", nil, UI.frame)
    f:SetFrameLevel(level)
    f:EnableMouse(true)
    if w then f:SetWidth(w) end
    Kt.Wood(f)
    f:Hide()
    ns.WatchFrame(f, name)
    return f
end

-- Beat 1: the ribbon along the foot of the window
local ribbon = Note("welcome ribbon", base + 10)
ribbon:SetPoint("BOTTOMLEFT", UI.frame, "BOTTOMLEFT", 1, 1)
ribbon:SetPoint("BOTTOMRIGHT", UI.frame, "BOTTOMRIGHT", -1, 1)
ribbon:SetHeight(LOOK.ribbonH)
ribbon.title = Kt.Line(ribbon, "title", 19, nil, "LEFT")
ribbon.title:SetText(Kt.Ink(WORDS.ribbonTitle, "head"))
ribbon.line = Kt.Line(ribbon, "body", 16, nil, "LEFT")
ribbon.line:SetText(Kt.Ink(WORDS.ribbonLine))
ribbon.go = Kt.Button(ribbon, LOOK.button[1], LOOK.button[2], WORDS.seeHow)
ribbon.go:SetScript("OnClick", function() Wf.Go(2) end)
ribbon.no = NotNowLink(ribbon)
ribbon.no:SetPoint("RIGHT", ribbon, "RIGHT", -22, 0)
ribbon.go:SetPoint("RIGHT", ribbon.no, "LEFT", -18, 0)
P.ribbon = ribbon
local function LayoutRibbon()
    local w = (ribbon:GetWidth() or 900)
    local textW = math.max(200, w - 22 - (ribbon.no:GetWidth() or 60) - 18 - LOOK.button[1] - 24 - 22)
    for _, fs in ipairs({ ribbon.title, ribbon.line }) do fs:SetWidth(textW) end
    ribbon.title:ClearAllPoints()
    ribbon.title:SetPoint("BOTTOMLEFT", ribbon, "LEFT", 22, 2)
    ribbon.line:ClearAllPoints()
    ribbon.line:SetPoint("TOPLEFT", ribbon, "LEFT", 22, -2)
end

-- Beat 2, before the book: the ring, its words, the welcome's own button
-- over the painted quill, a pale Not now in the corner, the party's line
-- and the sweep of ink light
local ring = CreateFrame("Frame", nil, layer)
ring:SetFrameLevel(base + 6)
ring:EnableMouse(false)
ring.tex = ring:CreateTexture(nil, "ARTWORK")
ring.tex:SetAllPoints(ring)
ring.tex:SetTexture(Kt.ART.ring)
ring.tex:SetBlendMode("ADD")
ring.ag = A.Pulse(ring, "welcome quill ring")
ring:Hide()
P.ring = ring

local label = CreateFrame("Frame", nil, layer)
label:SetFrameLevel(base + 7)
label:SetSize(220, 24)
label:SetPoint("BOTTOM", ring, "TOP", 0, 0)
label.text = label:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
pcall(label.text.SetFont, label.text, UI.GOLD_FONT, 15, "")
label.text:SetPoint("CENTER")
label.text:SetText("|cff" .. Kt.INK.cream .. WORDS.clickQuill .. "|r")
label.text:SetShadowColor(0, 0, 0, 1)
label.text:SetShadowOffset(1, -1)
label:Hide()
P.label = label

local quill = CreateFrame("Button", nil, UI.frame)
quill:SetFrameLevel(base + 12)
quill:Hide()
quill.tipTitle = "|cffffd100" .. WORDS.clickQuill .. "|r"
P.quill = quill
ns.WatchFrame(quill, "welcome quill")

local corner = Kt.Link(UI.frame, WORDS.notNow, "pale", 14)
corner:SetFrameLevel(base + 12)
corner.tipTitle = "|cffffd100" .. WORDS.notNow .. "|r"
corner.tipText = WORDS.notNowTip
Wf.notNows[#Wf.notNows + 1] = corner
corner:SetScript("OnClick", function() Wf.End("no") end)
corner:SetPoint("BOTTOMRIGHT", UI.frame, "BOTTOMRIGHT", -18, 14)
corner:Hide()
P.corner = corner

-- the party's line: the game's chat face, party blue, on a dark pill
local toast = CreateFrame("Frame", nil, layer)
toast:SetFrameLevel(base + 8)
toast:EnableMouse(false)
toast.pill = toast:CreateTexture(nil, "BACKGROUND")
toast.pill:SetAllPoints(toast)
toast.pill:SetColorTexture(0, 0, 0, 0.62)
toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
if ChatFontNormal then pcall(toast.text.SetFontObject, toast.text, ChatFontNormal) end
toast.text:SetPoint("CENTER")
toast.text:SetShadowColor(0, 0, 0, 1)
toast.text:SetShadowOffset(1, -1)
toast:Hide()
P.toast = toast
ns.WatchFrame(toast, "welcome party line")
-- "[Party] Name: "line"", from the one place both are written
function P.ToastText()
    local name, line = ns.ExampleLine()
    return "|cffaaaaff[Party] " .. tostring(name) .. ": \"" .. tostring(line) .. "\"|r"
end

local sweep = CreateFrame("Frame", nil, layer)
sweep:SetFrameLevel(base + 9)
sweep:EnableMouse(false)
sweep.tex = sweep:CreateTexture(nil, "OVERLAY")
sweep.tex:SetAllPoints(sweep)
sweep.tex:SetTexture(Kt.ART.sweep)
sweep.tex:SetBlendMode("ADD")
sweep:Hide()
P.sweep = sweep

-- Beat 2 with the book: the caption under it
local caption = Note("welcome book caption", base + 10)
caption.text = Kt.Line(caption, "body", 15, nil, "LEFT")
caption.text:SetText(Kt.Ink(WORDS.caption))
caption.go = Kt.Button(caption, LOOK.button[1] + 30, LOOK.button[2], WORDS.short)
caption.go:SetScript("OnClick", function() P.ShowTale() end)
caption.no = NotNowLink(caption)
caption.go:SetPoint("TOPRIGHT", caption, "RIGHT", -16, 18)
caption.no:SetPoint("TOP", caption.go, "BOTTOM", 0, -4)
P.caption = caption
-- Lays the caption out across the window's foot; its height
local function LayoutCaption()
    local W = (UI.frame:GetWidth() or UI.DEFAULT_W) - 24
    caption:ClearAllPoints()
    caption:SetPoint("BOTTOMLEFT", UI.frame, "BOTTOMLEFT", 12, 12)
    caption:SetWidth(W)
    local pad = LOOK.captionPad
    local textW = math.max(200, W - 2 * pad - 16 - (LOOK.button[1] + 30) - 16)
    caption.text:SetWidth(textW)
    caption.text:ClearAllPoints()
    caption.text:SetPoint("LEFT", caption, "LEFT", pad + 10, 0)
    local h = math.max(Kt.H(caption.text, 36), LOOK.button[2] + 24) + 2 * pad + 8
    caption:SetHeight(h)
    return h
end
P.LayoutCaption = LayoutCaption

-- Beat 2 with the tale: its caption under the two pages. The tale is its
-- own window over the screen (UI_TaleDesk.lua), so its caption is too,
-- in the same layer, just above it.
local TLd = UI.tale
local taleCap = CreateFrame("Frame", nil, UIParent)
taleCap:SetFrameStrata("FULLSCREEN_DIALOG")
taleCap:EnableMouse(true)
Kt.Wood(taleCap)
taleCap:Hide()
ns.WatchFrame(taleCap, "welcome tale caption")
taleCap.title = Kt.Line(taleCap, "title", 19, nil, "LEFT")
taleCap.title:SetText(Kt.Ink(WORDS.taleTitle, "head"))
taleCap.line = Kt.Line(taleCap, "body", 15, nil, "LEFT")
taleCap.line:SetText(Kt.Ink(WORDS.taleLine))
taleCap.go = Kt.Button(taleCap, LOOK.button[1] + 30, LOOK.button[2], WORDS.later)
taleCap.go:SetScript("OnClick", function() Wf.Go(3) end)
taleCap.no = NotNowLink(taleCap)
taleCap.go:SetPoint("TOPRIGHT", taleCap, "RIGHT", -16, 18)
taleCap.no:SetPoint("TOP", taleCap.go, "BOTTOM", 0, -4)
P.taleCap = taleCap
local function LayoutTaleCap(W)
    local pad = LOOK.captionPad
    taleCap:SetWidth(W)
    local textW = math.max(200, W - 2 * pad - 16 - (LOOK.button[1] + 30) - 16)
    taleCap.title:SetWidth(textW)
    taleCap.line:SetWidth(textW)
    local th, lh = Kt.H(taleCap.title, 22), Kt.H(taleCap.line, 18)
    local h = math.max(th + 4 + lh, LOOK.button[2] + 24) + 2 * pad + 8
    taleCap:SetHeight(h)
    taleCap.title:ClearAllPoints()
    taleCap.title:SetPoint("TOPLEFT", taleCap, "LEFT", pad + 10, (th + 4 + lh) / 2)
    taleCap.line:ClearAllPoints()
    taleCap.line:SetPoint("TOPLEFT", taleCap.title, "BOTTOMLEFT", 0, -4)
    return h
end
-- The tale inside the study window, like the book: the caption across the
-- window's foot, the desk centred in the room above it, made smaller to
-- fit (the author 9 Dec: it opened too large and too low, over the action bar)
local function PlaceTale()
    local tf = TLd and TLd.frame
    if not tf then return end
    local gap = LOOK.taleGap
    -- (the study's size in the screen's units, where the tale lives)
    local k = (tonumber(UI.frame:GetEffectiveScale()) or 1) / (tonumber(UIParent:GetEffectiveScale()) or 1)
    local fw = (tonumber(UI.frame:GetWidth()) or UI.DEFAULT_W) * k
    local fh = (tonumber(UI.frame:GetHeight()) or 700) * k
    local capH = LayoutTaleCap(fw - 24)
    taleCap:ClearAllPoints()
    taleCap:SetPoint("BOTTOM", UI.frame, "BOTTOM", 0, 12 * k)
    taleCap:SetFrameLevel((tf:GetFrameLevel() or 0) + 60)
    -- the room left above the caption
    local roomH = fh - 12 * k - capH - 2 * gap
    local full = TLd.H + (TLd.HEAD or 0)
    local scale = math.max(0.3, math.min(tonumber(tf:GetScale()) or 1, roomH / full, (fw - 2 * gap) / TLd.DESK_W))
    tf:SetScale(scale)
    -- (centred in that room; the tabs' head stands above the frame)
    local midY = gap + roomH / 2
    tf:ClearAllPoints()
    tf:SetPoint("CENTER", UI.frame, "TOP", 0, (-midY - (TLd.HEAD or 0) * scale / 2) / scale)
end
P.PlaceTale = PlaceTale

-- Beat 3: the shelf's warm flash, the hearth's glow, the memory and the
-- fire's card on the left
local flash = CreateFrame("Frame", nil, layer)
flash:SetFrameLevel(base + 6)
flash:EnableMouse(false)
flash.tex = flash:CreateTexture(nil, "OVERLAY")
flash.tex:SetAllPoints(flash)
flash.tex:SetTexture(Kt.ART.ember)
flash.tex:SetBlendMode("ADD")
flash.tex:SetVertexColor(LOOK.flash[1], LOOK.flash[2], LOOK.flash[3])
flash:Hide()
P.flash = flash

local glow = CreateFrame("Frame", nil, layer)
glow:SetFrameLevel(base + 5)
glow:EnableMouse(false)
glow.tex = glow:CreateTexture(nil, "ARTWORK")
glow.tex:SetAllPoints(glow)
glow.tex:SetTexture(Kt.ART.ember)
glow.tex:SetBlendMode("ADD")
glow.tex:SetVertexColor(LOOK.glow[1], LOOK.glow[2], LOOK.glow[3])
glow.ag = A.Breath(glow, "welcome hearth glow", LOOK.glow.low, LOOK.glow.high, LOOK.glow.secs)
glow:Hide()
P.glow = glow

local memory = CreateFrame("Frame", nil, layer)
memory:SetFrameLevel(base + 8)
memory:EnableMouse(false)
memory.text = memory:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
if UI.BookFont then UI.BookFont(memory.text, "italic", 18) end
memory.text:SetPoint("TOP")
memory.text:SetJustifyH("CENTER")
memory.text:SetText("|cff" .. Kt.INK.cream .. WORDS.memory .. "|r")
memory.text:SetShadowColor(0, 0, 0, 1)
memory.text:SetShadowOffset(1, -1)
memory:Hide()
P.memory = memory
ns.WatchFrame(memory, "welcome memory by the fire")

local fireCard = Note("welcome fire card", base + 10, LOOK.fireCardW)
fireCard.title = Kt.Line(fireCard, "title", 19, LOOK.fireCardW - 40, "LEFT")
fireCard.title:SetText(Kt.Ink(WORDS.fireTitle, "head"))
fireCard.title:SetPoint("TOPLEFT", 20, -18)
fireCard.body = Kt.Line(fireCard, "body", 15, LOOK.fireCardW - 40, "LEFT")
fireCard.body:SetText(Kt.Ink(WORDS.fireBody))
fireCard.go = Kt.Button(fireCard, LOOK.button[1], LOOK.button[2], WORDS.prefs)
fireCard.go:SetScript("OnClick", function() Wf.Go(4) end)
fireCard.no = NotNowLink(fireCard)
fireCard.no:SetPoint("LEFT", fireCard.go, "RIGHT", 14, 0)
P.fireCard = fireCard
local function LayoutFireCard()
    local w, h = R.Size()
    fireCard:ClearAllPoints()
    fireCard:SetPoint("TOPLEFT", R.frame, "TOPLEFT", LOOK.fireCard[1] * w, -LOOK.fireCard[2] * h)
    local th = Kt.H(fireCard.title, 22)
    fireCard.body:ClearAllPoints()
    fireCard.body:SetPoint("TOPLEFT", fireCard.title, "BOTTOMLEFT", 0, -9)
    local bh = Kt.H(fireCard.body, 40)
    fireCard.go:ClearAllPoints()
    fireCard.go:SetPoint("TOPLEFT", fireCard.body, "BOTTOMLEFT", 0, -12)
    fireCard:SetHeight(18 + th + 9 + bh + 12 + LOOK.button[2] + 16)
end

-- ---------------------------------------------------------
-- The example book: open at the party facing Chapter 1 (no cover, no
-- Contents), and put away again
-- ---------------------------------------------------------
-- (the book back on its shelf at once, the example gone (kept with
-- `keep`: the tale reads it), the foot given back)
function P.ShutBook(keep)
    local K = UI.book
    if not K then return end
    if ns.ExampleStory() then
        P.shutting = true
        if K.leaving and K.Settle then K.Settle() end
        local o = ns.state.bookOpen
        if ns.state.bookView == "BOOK" and o and o.id == ns.EXAMPLE_ID then
            ns.state.bookView = "SHELF"
            if UI.frame:IsShown() then UI.RefreshStoryBook() elseif K.frame:IsShown() then K.frame:Hide() end
        end
        P.shutting = nil
        if not keep then ns.ShowExample(false) end
    end
    if K.SetFoot then K.SetFoot(0) end
end

-- the player put the book away himself while it was the beat: on to the fire
if UI.book and UI.book.frame then
    UI.book.frame:HookScript("OnHide", function()
        if Wf.active and not Wf.ending and Wf.beat == "book" and not P.shutting and UI.frame:IsShown() then
            Wf.Go(3)
        end
    end)
end

-- (a timer still for this step?)
local function Still(mine) return Wf.active and Wf.step == mine end

-- (the author 9 Dec: in the welcome the tale is only read: a clear sheet over
-- the whole desk catches every click, hover and wheel, so no name, map or
-- tab leads off the way; the caption below it is the way on)
local taleLock
if TLd and TLd.frame then
    taleLock = CreateFrame("Frame", nil, TLd.frame)
    taleLock:SetAllPoints(TLd.frame)
    taleLock:EnableMouse(true)
    if taleLock.EnableMouseWheel then taleLock:EnableMouseWheel(true) end
    taleLock:SetScript("OnMouseWheel", function() end)
    taleLock:Hide()
    P.taleLock = taleLock
end

-- Escape over the tale: the game hides every frame in UISpecialFrames,
-- and the tale's map counts as a popup there, so the study's own step back
-- stops at it. This hidden guard is listed after the tale and is shown
-- only while the welcome shows the tale: hidden by Escape, it is the No.
local taleEsc = CreateFrame("Frame", "RetoldWelcomeTaleEsc", UIParent)
taleEsc:Hide()
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldWelcomeTaleEsc") end
taleEsc:SetScript("OnHide", function()
    if P.taleEscQuiet then return end
    if Wf.active and not Wf.ending then Wf.End("no") end
end)
P.taleEsc = taleEsc
local function TaleEscOff()
    P.taleEscQuiet = true
    taleEsc:Hide()
    P.taleEscQuiet = nil
end

-- (the tale away at once, its caption too; only the tale the welcome opened)
function P.ShutTale()
    local tf = TLd and TLd.frame
    taleCap:Hide()
    if taleLock then taleLock:Hide() end
    if TLd and TLd.WelcomeHover then TLd.WelcomeHover(false) end
    TaleEscOff()
    if P.taleOpen and tf then
        P.shutting = true
        if tf:IsShown() then tf:Hide() end
        P.shutting = nil
        tf:SetAlpha(1)
    end
    P.taleOpen = nil
end

-- the player put the tale away himself: on to the fire (Escape also
-- ends the welcome through the study's step back)
if TLd and TLd.frame then
    TLd.frame:HookScript("OnHide", function()
        if Wf.active and not Wf.ending and Wf.beat == "tale" and not P.shutting and UI.frame:IsShown() then
            P.taleOpen = nil
            Wf.Go(3)
            -- (the guard waits a moment: Escape hides it right after the
            -- tale, and that is the No; closed any other way, it goes quietly)
            A.After(0.05, TaleEscOff)
        end
    end)
end

-- the ink's light across the whole window (the quill's and the tale's)
local function SweepAcross()
    local w, h = R.Size()
    local sh = math.floor(h / 3)
    sweep:SetSize(sh * 4, sh)
    sweep:ClearAllPoints()
    sweep:SetPoint("CENTER", R.frame, "LEFT", -sh * 2, 0)
    A.Sweep(sweep, w + sh * 4, LOOK.sweep, 1)
end

-- "See the short version": the book closes, the study dims and the ink
-- sweeps across, then the same book rises in as its two-page tale, the
-- caption saying you can just read the summary. A book with no tale goes
-- on to the fire.
function P.ShowTale()
    if Wf.beat ~= "book" then return end
    local mine = Wf.step
    local K = UI.book
    local moving = A.Moving()
    Wf.beat = "tale"
    A.Fade(caption, 0, 0.25)
    if K and K.frame:IsShown() and not K.leaving then
        P.shutting = true
        K.Close()
        P.shutting = nil
    end
    Wf.Cover("flat")
    SweepAcross()
    A.After(moving and LOOK.taleAfter or 0, function()
        if not Still(mine) or Wf.beat ~= "tale" then return end
        P.ShutBook(true)
        caption:Hide()
        local opened = UI.OpenTale and ns.ExampleStory() and UI.OpenTale(ns.EXAMPLE_ID)
        if not opened then
            ns.Debug("ui", "welcome: the example book has no tale; on to the fire")
            return Wf.Go(3)
        end
        P.taleOpen = true
        -- (one way on in the welcome: the caption's button, not the tab
        -- back to the full book)
        if TLd.tabFull then TLd.tabFull:Hide() end
        if taleLock then
            taleLock:SetFrameLevel((TLd.frame:GetFrameLevel() or 0) + 50)
            taleLock:Show()
            -- (hovers only: the ledger's pieces show their slips above the sheet)
            if TLd.WelcomeHover then TLd.WelcomeHover(true, taleLock:GetFrameLevel() + 10) end
        end
        taleEsc:Show()
        Kt.Refont(taleCap.title, taleCap.line)
        PlaceTale()
        Kt.Sound("seal")
        A.Rise(TLd.frame, LOOK.taleRise, LOOK.taleIn)
        A.After(moving and LOOK.taleCapAfter or 0, function()
            if Still(mine) and Wf.beat == "tale" then A.Fade(taleCap, 1, LOOK.noteIn) end
        end)
        ns.SelfCheckSeen("welcome", "the example as its two-page tale")
    end)
end

local function OpenBook(mine)
    if not Still(mine) then return end
    Wf.beat = "book"
    corner:Hide()
    Wf.Cover(nil)
    ns.ShowExample(true)
    local capH = LayoutCaption()
    if UI.book.SetFoot then UI.book.SetFoot(capH + LOOK.footGap) end
    UI.OpenStoryBook(ns.EXAMPLE_ID, function() return 1 end)
    -- (the caption over the book's own level)
    caption:SetFrameLevel(math.max(base + 10, (UI.book.frame:GetFrameLevel() or 0) + 60))
    A.Fade(caption, 1, LOOK.noteIn)
    ns.SelfCheckSeen("welcome", "the example book open at the party and Chapter 1")
end

-- the quill is clicked: the line in the party's chat, then the ink's
-- light sweeps across and the book opens
local function QuillClicked()
    if Wf.beat ~= 2 or P.quillDone then return end
    P.quillDone = true
    local mine = Wf.step
    Kt.Sound("quill")
    quill:Hide()
    A.Play(ring.ag, false)
    A.Fade(ring, 0, LOOK.ringOut)
    A.Fade(label, 0, LOOK.ringOut)
    toast.text:SetText(P.ToastText())
    toast:SetSize(math.ceil((toast.text:GetStringWidth() or 300) + 28), 30)
    local qx, _, q = QuillMid()
    Around(toast, qx, q[2] - LOOK.toastUp)
    A.Fade(toast, 1, LOOK.toastIn)
    ns.SelfCheckSeen("welcome", "the party's line drawn in the study")
    local moving = A.Moving()
    A.After(moving and (LOOK.toastIn + LOOK.toastHold) or 0, function()
        if not Still(mine) then return end
        A.Fade(toast, 0, 0.25)
        SweepAcross()
        A.After(moving and LOOK.sweepBook or 0, function() OpenBook(mine) end)
    end)
end
quill:SetScript("OnClick", QuillClicked)

-- ---------------------------------------------------------
-- The beats
-- ---------------------------------------------------------
local function Stop()
    embers:Stop()
    A.Play(ring.ag, false)
    A.Play(glow.ag, false)
end

Wf.Beat(1, {
    show = function()
        layer:Show()
        LayoutRibbon()
        A.Fade(ribbon, 1, LOOK.noteIn)
        EmberDrift(4, 0.9)
        ns.SelfCheckSeen("welcome", "the study's ribbon")
    end,
    hide = function()
        ribbon:Hide()
        embers:Stop()
    end,
})

Wf.Beat(2, {
    show = function()
        P.quillDone = nil
        layer:Show()
        local qx, qy, q = QuillMid()
        Wf.Cover("spot", qx, qy, LOOK.spot.quill)
        local size = LOOK.ring / (UI.DEFAULT_W - 2)
        Around(ring, qx, qy, size)
        ring:SetAlpha(1)
        ring:Show()
        A.Play(ring.ag, true)
        label:SetAlpha(1)
        label:Show()
        OnRect(quill, q)
        quill:Show()
        corner:Show()
        EmberDrift(4, 0.9)
        ns.SelfCheckSeen("welcome", "the quill in its ring")
    end,
    hide = function()
        Stop()
        for _, f in ipairs({ ring, label, quill, corner, toast, sweep, caption, taleCap }) do f:Hide() end
        -- (on to the fire: the book or its tale goes back to its shelf
        -- there, slowly)
        if Wf.next ~= 3 then P.ShutTale() P.ShutBook() end
    end,
})

-- The book closes and goes back to the bookcase as the shelf glows; the
-- light glides to the fire, the hearth glows, embers rise and a memory
-- comes up out of the flames; the fire's card on the left
local function FireScene(mine)
    if not Still(mine) then return end
    local fx, fy = FireMid()
    Wf.Cover("spot", fx, fy, LOOK.spot.fire)
    local w, h = R.Size()
    local gs = LOOK.glow.size * T.fire.height * h
    glow:ClearAllPoints()
    glow:SetSize(gs, gs)
    glow:SetPoint("CENTER", R.frame, "TOPLEFT", fx * w, -fy * h)
    P.placed[glow] = nil
    glow:SetAlpha(LOOK.glow.low)
    glow:Show()
    A.Play(glow.ag, true)
    EmberDrift(8, 0.35)
    memory:SetWidth(U(LOOK.memoryW))
    memory.text:SetWidth(U(LOOK.memoryW))
    memory:SetHeight(Kt.H(memory.text, 40))
    memory:ClearAllPoints()
    memory:SetPoint("TOP", R.frame, "TOPLEFT", LOOK.memory[1] * w, -LOOK.memory[2] * h)
    A.Rise(memory, LOOK.rise, LOOK.riseSecs)
    LayoutFireCard()
    A.Fade(fireCard, 1, LOOK.noteIn)
    ns.SelfCheckSeen("welcome", "a memory by the fire")
end

Wf.Beat(3, {
    show = function()
        local mine = Wf.step
        local K = UI.book
        layer:Show()
        local moving = A.Moving()
        local bookUp = K and K.frame:IsShown() and ns.state.bookView == "BOOK" and not K.leaving
        local tf = TLd and TLd.frame
        local taleUp = P.taleOpen and tf and tf:IsShown()
        if taleUp then
            -- (the study stays dim under the tale while it goes)
            Wf.Cover("flat")
            taleCap:Hide()
            local dx, dy = TowardBookcase(tf)
            if moving then
                A.Glide(tf, { dx = dx, dy = dy, scale = 0.3, alpha = 0, secs = LOOK.taleAway }, function() P.ShutTale() end)
            else
                P.ShutTale()
            end
            bookUp = true
        elseif bookUp then
            -- (the book's own close: it shrinks and fades toward the shelf)
            P.shutting = true
            K.Close()
            P.shutting = nil
        end
        if bookUp then
            if moving then
                OnRect(flash, T.layers.bookcase.rect)
                local ag = A.Shot(flash, "onbFlash", "welcome shelf glows", function(g)
                    local up = A.Add(g, "Alpha", function(a) a:SetFromAlpha(0) a:SetToAlpha(LOOK.flash.peak) a:SetDuration(LOOK.flash.secs * 0.4) a:SetOrder(1) end)
                    local down = A.Add(g, "Alpha", function(a) a:SetFromAlpha(LOOK.flash.peak) a:SetToAlpha(0) a:SetDuration(LOOK.flash.secs * 0.6) a:SetOrder(2) end)
                    if not (up and down) then return false end
                end)
                if ag then
                    flash:SetAlpha(0)
                    flash:Show()
                    A.Run(ag, LOOK.flash.secs, function() flash:Hide() end)
                end
            end
        end
        A.After((bookUp and moving) and LOOK.shelve or 0, function()
            if not Still(mine) then return end
            P.ShutBook()
            local bx, by = BookcaseMid()
            local fx, fy = FireMid()
            if not (bookUp and moving) then return FireScene(mine) end
            Wf.Cover("spot", bx, by, LOOK.spot.bookcase)
            local w, h = R.Size()
            A.Glide(hole, { dx = (fx - bx) * w, dy = -(fy - by) * h, secs = LOOK.glide }, function() FireScene(mine) end)
        end)
    end,
    hide = function()
        Stop()
        for _, f in ipairs({ caption, taleCap, flash, glow, memory, fireCard }) do f:Hide() end
        if Wf.next ~= 3 then P.ShutTale() P.ShutBook() end
    end,
})

-- Every end: the book and the foot back as they were, the pieces gone
Wf.OnEnd(function()
    Stop()
    P.ShutTale()
    P.ShutBook()
    hole:Hide()
    layer:Hide()
    P.quillDone = nil
end)

UI.AddReflow(function()
    if not Wf.active then return end
    Replace()
    if ribbon:IsShown() then LayoutRibbon() end
    if fireCard:IsShown() then LayoutFireCard() end
    if taleCap:IsShown() then PlaceTale() end
    if caption:IsShown() then
        local capH = LayoutCaption()
        if UI.book.SetFoot then UI.book.SetFoot(capH + LOOK.footGap) end
    end
end)
