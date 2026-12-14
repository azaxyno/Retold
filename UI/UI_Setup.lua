local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE FINAL CARD (1.1.0, beat 4 of the welcome; UI_Welcome.lua runs the
-- whole). "Before You Set Out": the ink stamp with the hearth's glow, three
-- choices of taste (one line each), the campfire divider, a short privacy
-- note with a link to Options > Privacy, a closing line, a line to sign
-- the chronicle under its own heading, Begin My Chronicle, and Not now
-- (only when the card shows alone; in the welcome its earlier beats carry
-- Not now and Escape is the No here). It must fit without scrolling.
--
-- Until Begin, Retold is dormant (Characters.lua: ns.Dormant): nothing
-- records, nobody is inspected, no screenshot, no party note, nothing
-- sent. Not now, Escape and closing the card are the real No: the
-- welcome ends, the study closes, Retold stays dormant, nothing printed.
--
-- Begin: an empty line signs itself by name (ns.DefaultSignature, written
-- letter by letter), a soft light crosses the signature with a chime,
-- the stamp is pressed, embers rise, then Finish: the ticks are kept,
-- the account wakes up, one quiet line in chat, and the study closes.
-- A signature drawn on the line is kept for this character (signDrawn,
-- as Options keeps it); an empty line changes nothing. With Room motion
-- off it all happens at once.
--
-- For a begun account (Options > Privacy, /retold setup) the card shows
-- alone, centred on the screen: Begin then only keeps the ticks.
-- Its paper: the welcome's wood frame (UI_WelcomeKit.lua).
-- =========================================================
-- 1.1.0: 7, the account's welcome (data step 39 marks every account that
-- had begun before as begun, with its settings as they were)
local SETUP_VERSION = 7
ns.SETUP_VERSION = SETUP_VERSION

local Kt = UI.welcomeKit
local A = UI.onbAnim
local T = UI.ROOM_THEME
local SH = T.sheet
local WEL = SH.welcome

local W = 580              -- card width
local PAD = 30             -- the paper's side margin
local TEXT_W = W - 2 * PAD -- wrapped text width
local STAMP = 52           -- the stamp at the top
local SIGN_H = 46          -- the signature line's height

-- The choices of taste (CHOICES, at most 4). Recording is not one of
-- them: Begin is the yes to it, Not now the no. Each: a switch with a
-- label, a short why on the same line, and how it reads and writes the
-- settings.
local CHOICES = {
    { key = "shots", label = "Dungeon screenshots",
      why = "Boss kills and level ups",
      get = function() return ns.Get("autoShots") ~= "OFF" end,
      set = function(v)
          if not v then ns.Set("autoShots", "OFF")
          elseif ns.Get("autoShots") == "OFF" then ns.Set("autoShots", "INSTANCE") end
      end },
    -- (1.0.1, the author 5 Dec: a new player's button stands on the screen)
    { key = "iconMode", label = "Floating Retold button",
      why = "Untick to tuck on your minimap",
      get = function() return UI.setup.WillFloat() end,
      set = function(v) ns.Set("iconMode", v and "FLOAT" or "MINIMAP") end },
    -- (0.8.4: off unless ticked; the armchair and its test stay in
    -- Options > Reading by the fire)
    { key = "awayReading", label = "Read by the fire when away",
      why = "Your study opens softly when you step away",
      get = function() return ns.Get("awayReading") == true end,
      set = function(v) ns.Set("awayReading", v and true or false) end },
}

-- The card's words (ASCII only; raids carry "(Alpha)", CLAUDE.md)
local WORDS = {
    title = "Before You Set Out",
    privacy = "Everything stays on your PC -- no internet access, never speaks in chat. Only your version number, a short note to your group when a run becomes a book, and stories you offer travel to other Retold players.",
    link = "[What is kept & Privacy]",
    closer = "This study grows with every mile you walk. Speak in the dark of a dungeon, laugh on a long road, and live the run -- the ink remembers, and the more you adventure, the more you will find waiting on your shelves and by the fire.",
    -- (the author 9 Dec, after the in-game look: the line must say plainly that
    -- it is there to be signed)
    signHead = "Sign Your Chronicle",
    sign = "Draw your name on the line below, or leave it blank to sign by name.",
    clear = "Clear",
    clearTip = "Wipes the line, to sign again or leave it blank.",
    begin = "Begin My Chronicle",
    beginTip = "Keeps your ticks and your signature, and Retold begins keeping watch. Change any of it later in Options.",
    beginAgainTip = "Keeps your ticks. Change any of it later in Options.",
    notNow = "Not now",
    notNowTip = "Keeps Retold completely off until you open /retold and begin.",
    closeTip = "Closes this card. Nothing changes.",
    said = "Retold is keeping watch. Type /retold any time to visit your study.",
}

-- Begin's small ceremony (seconds; the sweep's brightest)
local BEGIN = { write = 0.45, sweep = 0.45, sweepPeak = 0.8, finish = 0.5, lift = 10, mote = 0.07 }

local S = { rows = {} }
UI.setup = S
S.CHOICES = CHOICES   -- (the smoke test reads them)
S.WORDS = WORDS
S.BEGIN = BEGIN

local f = CreateFrame("Frame", "RetoldSetupFrame", UIParent)
ns.WatchFrame(f, "setup")
f:SetSize(W, 560)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
f:SetFrameStrata("FULLSCREEN_DIALOG")
f:SetFrameLevel(20)   -- (room under it for the embers behind the card)
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:SetClampedToScreen(true)
f:Hide()
Kt.Wood(f)
S.frame = f
-- Escape is Not now: the card closes and nothing is begun
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldSetupFrame") end

-- A line to tick: a small box, a check mark, the label and its why on
-- one line. row:SetOn(v)
local function Tick(item)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(TEXT_W, 20)
    b.box = b:CreateTexture(nil, "ARTWORK")
    b.box:SetColorTexture(SH.ink[1], SH.ink[2], SH.ink[3], 0.85)
    b.box:SetSize(14, 14)
    b.box:SetPoint("LEFT", 0, 0)
    b.fill = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.fill:SetColorTexture(0.96, 0.91, 0.78, 1)
    b.fill:SetPoint("TOPLEFT", b.box, "TOPLEFT", 2, -2)
    b.fill:SetPoint("BOTTOMRIGHT", b.box, "BOTTOMRIGHT", -2, 2)
    b.check = b:CreateTexture(nil, "OVERLAY")
    b.check:SetTexture(SH.check)
    b.check:SetVertexColor(0.45, 0.08, 0.04)
    b.check:SetSize(20, 20)
    b.check:SetPoint("CENTER", b.box, "CENTER", 1, 1)
    b.text = Kt.Line(b, "body", 15, nil, "LEFT")
    b.text:SetPoint("LEFT", b.box, "RIGHT", 10, 0)
    b.text:SetText(Kt.Ink(item.label))
    b.why = Kt.Line(b, "italic", 15, nil, "LEFT")
    b.why:SetPoint("LEFT", b.text, "RIGHT", 0, 0)
    b.why:SetText(Kt.Ink(" -- " .. item.why, "muted"))
    b.over = b:CreateTexture(nil, "BACKGROUND")
    b.over:SetColorTexture(SH.ink[1], SH.ink[2], SH.ink[3], 0.08)
    b.over:SetAllPoints(b)
    b.over:Hide()
    b:SetScript("OnEnter", function(self) self.over:Show() end)
    b:SetScript("OnLeave", function(self) self.over:Hide() end)
    function b:SetOn(v)
        self.on = v and true or false
        if self.on then self.check:Show() else self.check:Hide() end
    end
    return b
end

-- =========================================================
-- The card, top to bottom
-- =========================================================
-- the ink stamp (the author's art: book, quill and flame in a double
-- ring), with the hearth's glow behind it
do
    local g = WEL.glow
    S.hearth = CreateFrame("Frame", nil, f)
    S.hearth:SetSize(math.floor(STAMP * 1.8), math.floor(STAMP * 1.8))
    S.hearth.tex = S.hearth:CreateTexture(nil, "ARTWORK")
    S.hearth.tex:SetAllPoints(S.hearth)
    S.hearth.tex:SetTexture(WEL.ember)
    S.hearth.tex:SetVertexColor(g.color[1], g.color[2], g.color[3])
    S.hearth:SetAlpha(g.rest)
    S.stamp = CreateFrame("Frame", nil, f)
    S.stamp:SetSize(STAMP, STAMP)
    S.stamp:SetPoint("TOP", 0, -12)
    S.stamp:SetFrameLevel(S.hearth:GetFrameLevel() + 1)
    S.hearth:SetPoint("CENTER", S.stamp, "CENTER", 0, 0)
    S.stamp.art = S.stamp:CreateTexture(nil, "ARTWORK")
    S.stamp.art:SetAllPoints(S.stamp)
    S.stamp.art:SetTexture(WEL.stamp)
    -- (a stamp pressed by hand is never quite straight; guarded: an
    -- engine without SetRotation shows it straight)
    if S.stamp.art.SetRotation then pcall(S.stamp.art.SetRotation, S.stamp.art, math.rad(WEL.turn or 0)) end
end

S.title = Kt.Line(f, "title", 21, TEXT_W)
S.title:SetText(Kt.Ink(WORDS.title, "head"))

for i, item in ipairs(CHOICES) do
    local row = { btn = Tick(item), choice = item }
    row.why = row.btn.why
    row.btn:SetScript("OnClick", function()
        row.on = not row.on
        row.btn:SetOn(row.on)
    end)
    S.rows[i] = row
end

-- the campfire divider under the ticks
S.divider = f:CreateTexture(nil, "ARTWORK")
S.divider:SetTexture(WEL.divider)
S.divider:SetSize(WEL.dividerW, WEL.dividerH)
S.divider:SetAlpha(WEL.dividerAlpha)

S.privacy = Kt.Line(f, "body", 13, TEXT_W)
S.privacy:SetText(Kt.Ink(WORDS.privacy))

-- the whole list stays in Options > Privacy (ns.PRIVACY_TEXT); the
-- welcome ends there, still dormant
S.privacyLink = Kt.Link(f, WORDS.link, "link", 13)
S.privacyLink.tipTitle = "|cffffd100What is kept|r"
S.privacyLink.tipText = "Opens Options > Privacy & About: everything Retold keeps, and the switch for each."
S.privacyLink:SetScript("OnClick", function()
    S.Close(true)
    local Wf = UI.welcome
    if Wf and Wf.active then Wf.End("link") end
    UI.OpenOptionsPage("PRIVACY")
end)

S.closer = Kt.Line(f, "italic", 14, TEXT_W)
S.closer:SetText(Kt.Ink(WORDS.closer, "warm"))

S.signHead = Kt.Line(f, "title", 18, TEXT_W, "LEFT")
S.signHead:SetText(Kt.Ink(WORDS.signHead, "head"))
S.signLabel = Kt.Line(f, "italic", 14, TEXT_W, "LEFT")
S.signLabel:SetText(Kt.Ink(WORDS.sign, "warm"))

-- the line to sign: bare (no box), the ink glowing over an amber layer
-- (light added alone is lost on pale paper)
S.SIGN_GLOW = { { 0.88, 0.59, 0.16, 0.34, width = 9 }, { 1.00, 0.82, 0.49, 0.70, width = 5, add = true } }
S.signPad = UI.NewSignPad(f, TEXT_W, SIGN_H, true, S.SIGN_GLOW)
local pad = S.signPad
local over = (pad:GetFrameLevel() or 20) + 10

S.clear = Kt.Link(f, WORDS.clear, "muted", 12)
S.clear:SetFrameLevel(over)
S.clear.tipTitle = "|cffffd100" .. WORDS.clear .. "|r"
S.clear.tipText = WORDS.clearTip

-- the name that writes itself when the line is left blank
local signTop = CreateFrame("Frame", nil, f)
signTop:SetAllPoints(pad)
signTop:SetFrameLevel(over)
signTop:EnableMouse(false)
S.autoSign = signTop:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
if UI.BookFont then UI.BookFont(S.autoSign, "sign", 30) end
S.autoSign:SetJustifyH("LEFT")
S.autoSign:SetPoint("BOTTOMLEFT", pad, "BOTTOMLEFT", 16, math.floor(SIGN_H * 0.22) - 2)
if S.autoSign.SetShadowColor then
    S.autoSign:SetShadowColor(1.00, 0.82, 0.49, 0.9)
    S.autoSign:SetShadowOffset(0, 0)
end
S.autoSign:Hide()

-- the band of light that crosses the signature (BLEND, the ink sweep)
S.sweep = CreateFrame("Frame", nil, signTop)
S.sweep:SetSize(160, SIGN_H + 16)
S.sweep:SetPoint("LEFT", pad, "LEFT", -160, 0)
S.sweep.tex = S.sweep:CreateTexture(nil, "OVERLAY")
S.sweep.tex:SetAllPoints(S.sweep)
S.sweep.tex:SetTexture(Kt.ART.sweep)
if S.sweep.tex.SetBlendMode then S.sweep.tex:SetBlendMode("BLEND") end
S.sweep:Hide()

-- embers at the pen's tip, and rising along the line on Begin
S.sparks = A.NewEmbers(f, 12, over + 2)

pad.onInk = function()
    local st = pad.strokes[#pad.strokes]
    local p = st and st[#st]
    if not p then return end
    local now = GetTime and GetTime() or 0
    if S.lastMote and now - S.lastMote < BEGIN.mote then return end
    S.lastMote = now
    S.sparks:Mote(pad, p[1] / 1000 * TEXT_W, -p[2] / 1000 * SIGN_H)
end

-- Something was drawn on the line
function S.Drawn()
    for _, st in ipairs(pad.strokes or {}) do
        if #st > 0 then return true end
    end
    return false
end

-- The line blank again
local function Blank()
    pad:Clear()
    S.autoSign:SetText("")
    S.autoSign:Hide()
    S.sweep:Hide()
end
S.clear:SetScript("OnClick", function() if not S.busy then Blank() end end)

S.start = Kt.Button(f, 230, 32, WORDS.begin)
S.start.tipTitle = "|cffffd100" .. WORDS.begin .. "|r"
S.start.tipText = WORDS.beginTip

S.notNow = Kt.Link(f, WORDS.notNow, "muted", 14)
S.notNow.tipTitle = "|cffffd100" .. WORDS.notNow .. "|r"
S.notNow.tipText = WORDS.notNowTip
S.notNow:SetScript("OnClick", function() f:Hide() end)

-- Takes the card away; quiet: it is not a No (the welcome's own end,
-- Begin, the privacy link)
function S.Close(quiet)
    S.quiet = quiet and true or nil
    f:Hide()
    S.quiet = nil
end

f:HookScript("OnHide", function()
    S.busy = nil
    if S.quiet then return end
    -- Not now, Escape, anything that closed it: the No
    local Wf = UI.welcome
    if Wf and Wf.active then Wf.End("no") end
    if ns.Dormant() then ns.Debug("info", "welcome card closed: Retold stays dormant") end
end)

-- Lays the card out from the top and sizes it to its words
local function Layout()
    local H = Kt.H
    local y = -12 - STAMP - 4
    S.title:ClearAllPoints()
    S.title:SetPoint("TOP", 0, y)
    y = y - H(S.title, 22) - 8
    for _, row in ipairs(S.rows) do
        row.btn:ClearAllPoints()
        row.btn:SetPoint("TOPLEFT", PAD + 6, y)
        y = y - 20 - 4
    end
    S.divider:ClearAllPoints()
    S.divider:SetPoint("TOP", 0, y + 2)
    y = y - WEL.dividerH + 2
    S.privacy:ClearAllPoints()
    S.privacy:SetPoint("TOP", 0, y)
    y = y - H(S.privacy, 13) - 3
    S.privacyLink:ClearAllPoints()
    S.privacyLink:SetPoint("TOP", 0, y)
    y = y - 16 - 8
    S.closer:ClearAllPoints()
    S.closer:SetPoint("TOP", 0, y)
    y = y - H(S.closer, 14) - 10
    S.signHead:ClearAllPoints()
    S.signHead:SetPoint("TOPLEFT", PAD, y)
    y = y - H(S.signHead, 18) - 2
    S.signLabel:ClearAllPoints()
    S.signLabel:SetPoint("TOPLEFT", PAD, y)
    y = y - H(S.signLabel, 14) - 2
    pad:ClearAllPoints()
    pad:SetPoint("TOPLEFT", PAD, y)
    S.clear:ClearAllPoints()
    S.clear:SetPoint("BOTTOMRIGHT", pad, "BOTTOMRIGHT", -2, math.floor(SIGN_H * 0.22) + 3)
    y = y - SIGN_H - 10
    S.start:ClearAllPoints()
    S.start:SetPoint("TOP", 0, y)
    y = y - 32 - 6
    -- (in the welcome the card has no Not now: the author 9 Dec. Escape and the
    -- earlier beats' Not now stay the real No.)
    if S.notNow:IsShown() then
        S.notNow:ClearAllPoints()
        S.notNow:SetPoint("TOP", 0, y)
        y = y - 16 - 12
    else
        y = y - 8
    end
    f:SetHeight(-y)
end
S.Layout = Layout

-- =========================================================
-- The card's slow motions (the theme's sheet.welcome). A few embers
-- drift up behind the card and the hearth glows slowly behind the stamp
-- (one breath in `glow.secs`). All of it follows Room motion
-- (UI.roomMotion.On, which also needs Animations): with it off there are
-- no embers and the glow stands still. Loops go to ns.WatchLoop.
-- =========================================================
S.Moving = A.Moving

-- the embers: their own frame under the card (same strata, lower level),
-- a little wider and taller than it, each ember rising from its foot
S.embers = CreateFrame("Frame", nil, UIParent)
S.embers:SetFrameStrata("FULLSCREEN_DIALOG")
S.embers:SetFrameLevel(math.max(1, f:GetFrameLevel() - 10))
S.embers:SetPoint("TOPLEFT", f, "TOPLEFT", -80, 40)
S.embers:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 80, -30)
S.embers:EnableMouse(false)
S.embers:Hide()
S.embers.list = {}
for i, e in ipairs(WEL.embers) do
    local m = CreateFrame("Frame", nil, S.embers)
    m:SetSize(e.size, e.size)
    m:SetPoint("BOTTOM", f, "BOTTOMLEFT", math.floor(W * e.x + 0.5), -20)
    m.tex = m:CreateTexture(nil, "ARTWORK")
    m.tex:SetAllPoints(m)
    m.tex:SetTexture(WEL.ember)
    m:SetAlpha(0)   -- (seen only while it drifts)
    m.ag = A.Loop(m, "welcome embers drift", function(ag)
        local half = e.secs / 2
        local up1 = ag:CreateAnimation("Translation")
        up1:SetOffset(e.sway, e.rise / 2)
        up1:SetDuration(half)
        up1:SetOrder(1)
        up1:SetStartDelay(e.delay)
        local fadeIn = ag:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0)
        fadeIn:SetToAlpha(e.peak)
        fadeIn:SetDuration(half * 0.6)
        fadeIn:SetOrder(1)
        fadeIn:SetStartDelay(e.delay)
        local up2 = ag:CreateAnimation("Translation")
        up2:SetOffset(-e.sway * 1.5, e.rise / 2)
        up2:SetDuration(half)
        up2:SetOrder(2)
        up2:SetSmoothing("OUT")
        local fadeOut = ag:CreateAnimation("Alpha")
        fadeOut:SetFromAlpha(e.peak)
        fadeOut:SetToAlpha(0)
        fadeOut:SetDuration(half)
        fadeOut:SetOrder(2)
    end)
    S.embers.list[i] = m
end

-- the hearth's glow breathes, low to high and back
S.hearth.ag = A.Breath(S.hearth, "welcome hearth glow", WEL.glow.low, WEL.glow.high, WEL.glow.secs)

-- Starts or stops the card's motions for what is true now
function S.SyncMotion()
    local on = f:IsShown() and S.Moving()
    for _, m in ipairs(S.embers.list) do
        A.Play(m.ag, on)
        m:SetAlpha(0)
    end
    S.embers:SetShown(on and true or false)
    A.Play(S.hearth.ag, on)
    S.hearth:SetAlpha(on and WEL.glow.low or WEL.glow.rest)
    if not on then S.sparks:Stop() end
    return on
end
f:HookScript("OnShow", S.SyncMotion)
f:HookScript("OnHide", S.SyncMotion)
ns.Listen("setting", function(key)
    if key == "bookMotion" or key == "roomMotion" then S.SyncMotion() end
end)

-- The Retold button stands on the screen for a new player (1.0.1)
function S.WillFloat()
    if ns.Get("iconMode") == "FLOAT" then return true end
    return ns.Dormant() and ns.FreshInstall() and true or false
end

-- =========================================================
-- Begin
-- =========================================================
-- The ticks are kept, a drawn signature too, Retold wakes up, one quiet
-- line, and the welcome ends (the study closes). At once: the checks and
-- a second click use it.
local function Finish()
    local Wt = UI.welcome
    if Wt and Wt.active and Wt.test then
        -- a tester's replay (/retold test welcome): nothing is kept or said
        S.Close(true)
        return Wt.End("begun")
    end
    local first = ns.Dormant()
    local fresh = first and ns.FreshInstall()
    for _, row in ipairs(S.rows) do pcall(row.choice.set, row.on) end
    if S.Drawn() then
        local code = ns.EncodeSignStrokes(pad.strokes)
        if code then
            ns.CharSet("signDrawn", code)
            ns.Notify("shelfChanged")
        end
    end
    ns.BeginChronicle(SETUP_VERSION)
    if fresh then ns.MarkWhatsNewSeen() end
    ns.MarkWelcomeShown()
    S.Close(true)
    UI.SyncCopyChip()
    UI.UpdateOverrideBindings()
    print("|cffffd100Retold|r |cff9aa5b4" .. WORDS.said .. "|r")
    ns.Debug("info", "welcome: " .. (first and "chronicle begun" or "ticks kept") .. " (v" .. SETUP_VERSION .. ")"
        .. (S.Drawn() and ", signed by hand" or ""))
    local Wf = UI.welcome
    if Wf and Wf.active then Wf.End("begun") end
end
S.Finish = Finish

-- The name writes itself on the blank line, a letter at a time
local function WriteName(done)
    local name = ns.DefaultSignature(ns.Me()) or ""
    S.autoSign:Show()
    if not A.Moving() or #name < 2 then
        S.autoSign:SetText("|cff7a4a08" .. name .. "|r")
        return done()
    end
    local step = BEGIN.write / #name
    local function Upto(i)
        if not S.busy then return end
        S.autoSign:SetText("|cff7a4a08" .. name:sub(1, i) .. "|r")
        if i >= #name then return done() end
        A.After(step, function() Upto(i + 1) end)
    end
    Upto(1)
end

-- The click: the name (when the line is blank), the light and the
-- chime, the stamp and the embers, then Finish
S.start:SetScript("OnClick", function()
    if S.busy or not f:IsShown() then return end
    S.busy = true
    local function Then()
        if not (S.busy and f:IsShown()) then return end
        if not A.Moving() then S.busy = nil return Finish() end
        Kt.Sound("chime")
        A.Sweep(S.sweep, TEXT_W + 160, BEGIN.sweep, BEGIN.sweepPeak)
        A.After(BEGIN.sweep, function()
            if not (S.busy and f:IsShown()) then return end
            Kt.Sound("stamp")
            A.Press(S.stamp)
            A.Press(S.start)
            S.sparks:Lift(pad, BEGIN.lift, TEXT_W)
            A.After(BEGIN.finish, function()
                if not (S.busy and f:IsShown()) then return end
                S.busy = nil
                Finish()
            end)
        end)
    end
    if S.Drawn() then Then() else WriteName(Then) end
end)

-- True while the account has not begun (the card's Begin is still owed)
function S.Pending()
    return ns.Dormant()
end

-- Shows the card. overStudy: in the welcome, centred on the open study
-- (which stays); else alone in the middle of the screen.
function S.ShowCard(overStudy)
    for _, row in ipairs(S.rows) do
        local ok, on = pcall(row.choice.get)
        row.on = ok and on and true or false
        row.btn:SetOn(row.on)
    end
    S.busy = nil
    Blank()
    local dormant = ns.Dormant()
    S.notNow.tipText = dormant and WORDS.notNowTip or WORDS.closeTip
    S.start.tipText = dormant and WORDS.beginTip or WORDS.beginAgainTip
    S.notNow:SetShown(not overStudy)
    Kt.Refont(S.title, S.privacy, S.closer, S.signHead, S.signLabel)
    f:ClearAllPoints()
    if overStudy and UI.frame:IsShown() then
        f:SetPoint("CENTER", UI.frame, "CENTER", 0, 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        if UI.frame:IsShown() then UI.frame:Hide() end
    end
    f:Show()
    Layout()
    -- (the card fades in, never pops)
    if UI.motion and UI.motion.FadeFrame then UI.motion.FadeFrame(f, UI.motion.FRAME_FADE.card, "welcome card fades in") end
    return true
end

-- The way to the card from anywhere: while dormant the whole welcome
-- (from the letter, UI_Welcome.lua); a begun account gets the card alone,
-- its ticks as they are now. In a fight it waits for the fight's end.
-- (force, open, sealed: older callers; the way is always the same)
function UI.OpenSetup()
    ns.EnsureDB()
    if ns.Dormant() then return UI.welcome.Start() end
    if UI.welcome.active then return true end
    if InCombatLockdown and InCombatLockdown() then
        S.waiting = true
        print("|cffffd100Retold|r The welcome card opens when you leave combat.")
        return false
    end
    return S.ShowCard(false)
end

-- Once, by itself, while the account is dormant (UI_Welcome.lua)
function S.OfferOnLogin()
    return UI.welcome.OfferOnLogin()
end

f:HookScript("OnHide", function() ns.Notify("loginHold") end)

ns.On("PLAYER_REGEN_ENABLED", function()
    if S.waiting then
        S.waiting = false
        UI.OpenSetup()
    end
end)
