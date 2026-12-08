local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- First-run setup (0.6.1 redesign): two privacy sentences and a few
-- simple choices, with one button to start.
-- Shown once after install (0.8.2: and the whole new letter once to every
-- player who signed an older one), and again only when a later version adds a
-- new choice (each choice has a "since" setup version; only the new ones
-- are listed then). Never shown in combat: it waits until you leave
-- combat. Re-open with /rp setup or Options > Privacy.
-- Everything here can be changed later in Options.
--
-- 0.8.0, part 7: the setup is a letter. The first time it comes sealed
-- (click the wax seal to open it); the choices are lines to tick, and
-- "Sign with the quill" starts. While it waits, the same letter lies on
-- the table in the study. The first signing opens the study and starts
-- the guide (UI_Guide.lua). Its paper and inks: the theme's `sheet`.
-- =========================================================
local SETUP_VERSION = 6   -- 0.8.2: everyone signs the new letter once;
-- 0.8.3.1: a short letter asks once about reading by the fire
-- 0.8.2: a player who signed a letter before this one gets the whole new
-- letter once (sealed, every choice ticked as it is now, so signing it
-- unchanged keeps everything), and the guide again after it
-- (step 14 in SavedData.lua). Later versions list only their new choices.
local RENEWED = 5
-- 0.6.4: the setup stays basic, 4 choices at most (0.8.1: dungeon
-- recording, screenshots, RP button). Everything else that is on
-- by default (party gear, update notices, error reports) is named in one
-- line under the choices and switched in Options, never added here.
ns.SETUP_VERSION = SETUP_VERSION

local R = UI.room
local T = UI.ROOM_THEME
local SH = T.sheet

local W = 460              -- frame width
local TEXT_W = W - 56      -- wrapped text width

-- Each choice: a switch with a label, a one-line why, and how it reads
-- and writes the settings. (0.8.1: the "What do you want to use? RP Copy /
-- Stories / Both" row is gone, so the letter no longer steers new players
-- to RP Copy. RP Copy stays on as a quiet page and Ctrl+C is the game's
-- until a player turns it on in Options > General.)
local CHOICES = {
    -- 1.0.4: one switch for both kinds of silent recording: dungeons
    -- (instanceRecord) and party outings (partyNote). Options keeps them apart.
    { since = 4, key = "instanceRecord", label = "Record adventures by themselves",
      why = "The quill watches dungeons and party outings by itself, binds the ones with something in them into books, and offers a one-click Forget on the note. Raids: coming soon.",
      get = function() return ns.Get("instanceRecord") ~= "OFF" and ns.Get("partyNote") ~= false end,
      set = function(v)
          if not v then
              ns.Set("instanceRecord", "OFF")
              ns.Set("partyNote", false)
          else
              if ns.Get("instanceRecord") == "OFF" then ns.Set("instanceRecord", "AUTO") end
              ns.Set("partyNote", true)
          end
      end },
    { since = 2, key = "shots", label = "Screenshots in dungeons",
      why = "On boss kills and level ups.",
      get = function() return ns.Get("autoShots") ~= "OFF" end,
      set = function(v)
          if not v then ns.Set("autoShots", "OFF")
          elseif ns.Get("autoShots") == "OFF" then ns.Set("autoShots", "INSTANCE") end
      end },
    -- 0.6.4: the RP button's place. 1.0.1 (the author 5 Dec): a new player's
    -- button stands on the screen; the letter says how to move it and
    -- how to tuck it onto the minimap
    { since = 4, key = "iconMode", label = "Retold button on your screen",
      why = "Drag it anywhere. Right-click it and pick Put button on minimap to tuck it away. Not ticked: it sits on the minimap.",
      get = function() return UI.setup.WillFloat() end,
      set = function(v) ns.Set("iconMode", v and "FLOAT" or "MINIMAP") end },
    -- 0.8.4: reading by the fire while you're away, off unless ticked.
    -- `try`: a "Test" beside it opens the view until a key or a click.
    -- `hint`: a word after the name (the author, 3 Dec: not ticked, but recommended)
    -- (since 6, the author 3 Dec: a player who signed before gets a short letter
    -- once with only this line, not ticked; signing it unticked is the No,
    -- and putting it away is never a yes)
    { since = 6, key = "awayReading", label = "Read by the fire when you're away",
      why = "When you step away, the study opens by the fire and your latest book's words drift across the room. Any key closes it. Your character in the armchair (! experimental) starts off in Options > Reading by the fire.",
      get = function() return ns.Get("awayReading") == true end,
      set = function(v) ns.Set("awayReading", v and true or false) end,
      try = function() if UI.AwayExample then UI.AwayExample() end end },
}

local S = { rows = {} }
UI.setup = S
S.CHOICES = CHOICES   -- (the smoke test reads them)

local f = CreateFrame("Frame", "RetoldSetupFrame", UIParent, UI.BACKDROP)
ns.WatchFrame(f, "setup")
f:SetSize(W, 420)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
f:SetFrameStrata("FULLSCREEN_DIALOG")
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:SetClampedToScreen(true)
f:Hide()
R.Sheet(f)
S.frame = f
-- Escape puts the letter aside unsigned: it waits on the table in the study
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldSetupFrame") end

-- A line of the letter
local function Line(template, width, justify)
    local fs = f:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    return R.OnSheet(fs, width or TEXT_W, justify or "CENTER")
end

-- A line to tick: a small box, a check mark and its words. row:SetOn(v)
local function Tick(width)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(width or TEXT_W, 18)
    b.box = b:CreateTexture(nil, "ARTWORK")
    b.box:SetTexture(UI.SOLID_TEX)
    b.box:SetVertexColor(SH.ink[1], SH.ink[2], SH.ink[3], 0.85)
    b.box:SetSize(14, 14)
    b.box:SetPoint("LEFT", 0, 0)
    b.fill = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.fill:SetTexture(UI.SOLID_TEX)
    b.fill:SetVertexColor(0.93, 0.87, 0.72, 1)
    b.fill:SetPoint("TOPLEFT", b.box, "TOPLEFT", 1, -1)
    b.fill:SetPoint("BOTTOMRIGHT", b.box, "BOTTOMRIGHT", -1, 1)
    b.check = b:CreateTexture(nil, "OVERLAY")
    b.check:SetTexture(SH.check)
    b.check:SetVertexColor(0.45, 0.08, 0.04)
    b.check:SetSize(20, 20)
    b.check:SetPoint("CENTER", b.box, "CENTER", 1, 1)
    b.text = R.OnSheet(b:CreateFontString(nil, "OVERLAY", "GameFontNormal"), nil, "LEFT")
    b.text:SetPoint("LEFT", b.box, "RIGHT", 7, 0)
    b.over = b:CreateTexture(nil, "BACKGROUND")
    b.over:SetTexture(UI.SOLID_TEX)
    b.over:SetVertexColor(SH.ink[1], SH.ink[2], SH.ink[3], 0.08)
    b.over:SetAllPoints(b)
    b.over:Hide()
    b:SetScript("OnEnter", function(self) if self:IsEnabled() then self.over:Show() end end)
    b:SetScript("OnLeave", function(self) self.over:Hide() end)
    function b:SetOn(v)
        self.on = v and true or false
        if self.on then self.check:Show() else self.check:Hide() end
    end
    function b:SetWords(text) self.text:SetText(R.Ink(text)) end
    function b:SetUsable(v)
        if v then self:Enable() else self:Disable() end
        self:SetAlpha(v and 1 or 0.4)
    end
    return b
end

-- the wax seal with the quill on it (it is the button of a sealed letter)
S.seal = CreateFrame("Button", nil, f)
S.seal:SetSize(64, 64)
S.seal:SetPoint("TOP", 0, -14)
S.seal.wax = S.seal:CreateTexture(nil, "ARTWORK")
S.seal.wax:SetAllPoints(S.seal)
S.seal.wax:SetTexture(T.seal)
S.seal.wax:SetVertexColor(SH.sealColor[1], SH.sealColor[2], SH.sealColor[3])
S.seal.quill = S.seal:CreateTexture(nil, "OVERLAY")
S.seal.quill:SetTexture(SH.quill)
S.seal.quill:SetVertexColor(0.98, 0.86, 0.55)
S.seal.quill:SetSize(30, 30)
S.seal.quill:SetPoint("CENTER", 0, 0)
if not SH.sealMark then S.seal.quill:Hide() end
S.seal.glow = S.seal:CreateTexture(nil, "BACKGROUND")
S.seal.glow:SetTexture(T.hover.glow)
S.seal.glow:SetBlendMode("ADD")
S.seal.glow:SetVertexColor(1, 0.80, 0.35, 0.8)
S.seal.glow:SetPoint("TOPLEFT", -18, 18)
S.seal.glow:SetPoint("BOTTOMRIGHT", 18, -18)
S.seal.glow:Hide()
S.seal:SetScript("OnEnter", function(self) if S.sealed then self.glow:Show() end end)
S.seal:SetScript("OnLeave", function(self) self.glow:Hide() end)

S.title = Line("GameFontNormalLarge")
S.title:SetPoint("TOP", S.seal, "BOTTOM", 0, -8)
pcall(S.title.SetFont, S.title, UI.GOLD_FONT, 18, "")

S.privacy = Line()
S.privacy:SetPoint("TOP", S.title, "BOTTOM", 0, -8)
S.privacy:SetText(R.Ink("Everything stays on your PC: Retold has no internet access and never sends your chat or recordings. " ..
    "They only leave when you copy them out yourself, and a story only goes to a friend you choose to share it with."))

-- what a sealed letter says under its seal
S.sealedLine = Line()
S.sealedLine:SetText(R.Ink("A letter for you. Click the seal to open it.", "muted"))

S.later = Line()
-- 0.8.2: the "Also on" line names only what is really on (a returning
-- player may have turned some of it off in Options)
-- 1.0.1 (the author 5 Dec): a new player's Retold button stands on the
-- screen after the first signing, not on the minimap
function S.WillFloat()
    if ns.Get("iconMode") == "FLOAT" then return true end
    return (tonumber(ns.CharGet("setupVersion")) or 0) < 1 and ns.FreshInstall() and true or false
end
local ALSO_ON = {
    { on = function() return ns.RpCopyOn() end, text = "recent chat for the Copy page (in memory only, never saved)" },
    -- 0.8.3.1: on by default, named here (setup keeps its 4 choices)
    { on = function() return ns.Get("autoBook") end, text = "your adventures becoming books by themselves (with Forget on the note)" },
    { on = function() return ns.Get("partyGear") end, text = "party gear (each member inspected once while you record)" },
    { on = function() return ns.Get("recordWay") end, text = "the way you and your party went and how the party was (for each run's map)" },
    { on = function() return ns.LogOn("professions") end, text = "your time at professions in open-world recordings" },
    { on = function() return ns.Get("metRemember") end, text = function() return "the people you really meet (for " .. tostring(ns.Get("metDays")) .. " days, never their chat)" end },
    { on = function() return ns.Get("readRpProfiles") and ns.RpSourceName and ns.RpSourceName() ~= nil end,
      text = function() return "the RP profiles " .. ns.RpSourceName() .. " already has, read only, for your companions and the people you meet" end },
    { on = function() return ns.Get("versionCheck") end, text = "update notices (only the version number is sent)" },
    { on = function() return ns.Get("partyBookNote") end, text = "party book notes (your group's Retold hears only that you started a book)" },
    { on = function() return ns.Get("keepErrors") end, text = "error reports" },
    { on = function() return ns.Get("storySharing") ~= "OFF" end, text = function()
          return "story offers from " .. (ns.Get("storySharing") == "ANYONE" and "anyone" or "friends") .. " (you accept each one)" end },
}
function S.AlsoOnText()
    local parts = {}
    for _, item in ipairs(ALSO_ON) do
        local ok, on = pcall(item.on)
        if ok and on then parts[#parts + 1] = type(item.text) == "function" and item.text() or item.text end
    end
    if #parts == 0 then return "Nothing else is on. Change any of this later in Options." end
    local list = parts[#parts]
    if #parts > 1 then list = table.concat(parts, ", ", 1, #parts - 1) .. ", and " .. parts[#parts] end
    return "Also on, all kept on your PC: " .. list .. ". Change any of this later in Options."
end
S.later:SetText(R.Ink(S.AlsoOnText(), "muted"))

-- 0.8.2: one offer under that line (not one of the choices): the
-- detailed combat log, off unless ticked here or in Options > Recording
S.offer = Tick()
S.offer:SetWords("Detailed combat log (off unless you tick it)")
S.offer:SetScript("OnClick", function(self) self:SetOn(not self.on) end)
S.offerWhy = Line(nil, TEXT_W - 21, "LEFT")
S.offerWhy:SetText(R.Ink("Shows who landed each killing blow, in your story and on each stop of its map. It is off by default because some game versions block addons from the combat log; if yours does, it turns itself off again.", "muted"))

-- 0.8.3 (the author, 3 Dec): Hardcore mode is shown on the letter, greyed
-- out, until it is built: a tick that can't be ticked, not one of the
-- choices (CHOICES)
S.hardcore = Tick()
S.hardcore:SetWords("Hardcore mode")
S.hardcore:SetOn(false)
S.hardcore:SetUsable(false)
S.hardcoreWhy = Line(nil, TEXT_W - 21, "LEFT")
S.hardcoreWhy:SetText(R.Ink("Coming soon.", "muted"))
S.hardcoreWhy:SetAlpha(0.6)

-- 1.0.1 (the author 5 Dec): above the button, a pad to sign by hand with the
-- mouse (UI_SignPad.lua); the line under it shows the name the books
-- are signed with when the pad stays empty
S.SIGN_H = 40 + 74
S.sign = CreateFrame("Frame", nil, f)
S.sign:SetSize(260, 26)
S.sign:SetPoint("BOTTOM", 0, 14 + 28 + 8)
S.signPad = UI.NewSignPad(S.sign, 300, 64, true)
S.signPad:SetPoint("BOTTOM", S.sign, "TOP", 0, 6)
S.sign.label = R.OnSheet(S.sign:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), nil, "RIGHT")
S.sign.label:SetPoint("BOTTOMRIGHT", S.signPad, "BOTTOMLEFT", -6, 64 * 0.22 + 2)
S.sign.label:SetText(R.Ink("Signed,", "muted"))
S.signPadHint = S.sign:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
UI.BookFont(S.signPadHint, "italic", 13)
S.signPadHint:SetPoint("CENTER", S.signPad, "CENTER", 0, 6)
S.signPadHint:SetTextColor(SH.ink[1], SH.ink[2], SH.ink[3], 0.45)
S.signPadHint:SetText("sign here by hand, holding the mouse button")
S.signClear = UI.CreateSleekButton(S.sign, 54, 18, "Clear", "line")
S.signClear:SetPoint("BOTTOMLEFT", S.signPad, "BOTTOMRIGHT", 4, 2)
S.signClear:SetScript("OnClick", function() S.signPad:Clear() end)
function S.SyncPad()
    local any = #S.signPad.strokes > 0
    S.signPadHint:SetShown(not any)
    S.signClear:SetShown(any)
end
S.signPad.onInk = S.SyncPad
S.sign.rule = S.sign:CreateTexture(nil, "ARTWORK")
S.sign.rule:SetTexture(UI.SOLID_TEX)
S.sign.rule:SetVertexColor(SH.ink[1], SH.ink[2], SH.ink[3], 0.55)
S.sign.rule:SetHeight(1)
S.sign.rule:SetPoint("BOTTOMLEFT", 0, 3)
S.sign.rule:SetPoint("BOTTOMRIGHT", 0, 3)
-- 1.0.1 (the author 5 Dec): no name is typed any more. Under the pad, faint, in
-- the same hand: the name the books are signed with while the pad is
-- empty (the first name and the last name's first letter)
S.signHint = S.sign:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
UI.BookFont(S.signHint, "sign", 24)
S.signHint:SetPoint("CENTER", S.sign, "CENTER", 0, 2)
S.signHint:SetTextColor(SH.ink[1], SH.ink[2], SH.ink[3], 0.45)
S.signHint:SetText("")
local function SignHint()
    S.signHint:SetText(ns.DefaultSignature(ns.Me()) or "")
end
S.SignHint = SignHint

S.start = UI.CreateSleekButton(f, 190, 28, "Sign with the quill", "gold")
S.start:SetPoint("BOTTOM", 0, 14)
S.start.tipTitle = "|cffffd100Sign with the quill|r"
S.start.tipText = "Saves your choices and starts Retold. You can change them any time in Options."

-- 0.8.3: a real way out. "Not now" (or Escape) puts the letter on the
-- table in the study unsigned; it opens by itself once more at most (the
-- next time you play), then only waits on the table. Nothing is signed.
S.notNow = CreateFrame("Button", nil, f)
S.notNow:SetHeight(16)
S.notNow:SetPoint("BOTTOMRIGHT", -24, 20)
S.notNow.label = R.OnSheet(S.notNow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), nil, "RIGHT")
S.notNow.label:SetPoint("RIGHT")
S.notNow.label:SetText(R.Ink("Not now", "muted"))
S.notNow:SetWidth(math.ceil(S.notNow.label:GetStringWidth() or 50) + 4)
S.notNow.under = S.notNow:CreateTexture(nil, "ARTWORK")
S.notNow.under:SetTexture(UI.SOLID_TEX)
S.notNow.under:SetVertexColor(SH.ink[1], SH.ink[2], SH.ink[3], 0.45)
S.notNow.under:SetHeight(1)
S.notNow.under:SetPoint("TOPLEFT", S.notNow.label, "BOTTOMLEFT", 0, -1)
S.notNow.under:SetPoint("TOPRIGHT", S.notNow.label, "BOTTOMRIGHT", 0, -1)
S.notNow.tipTitle = "|cffffd100Not now|r"
S.notNow.tipText = "Puts the letter on the table in the study, unsigned. It opens by itself once more at most; click it on the table any time."
S.notNow:SetScript("OnEnter", function(self) UI.Tooltip(self, self.tipTitle, self.tipText) end)
S.notNow:SetScript("OnLeave", UI.HideTooltip)
S.notNow:SetScript("OnClick", function() f:Hide() end)
f:HookScript("OnHide", function()
    if S.Pending() then ns.Debug("info", "setup letter put aside unsigned") end
end)

local function TextH(fs, min)
    return math.max(min or 12, math.floor((fs:GetStringHeight() or min or 12) + 0.5))
end

-- 0.6.3: the letter widens when its lines need it (big fonts or UI
-- scale), so no line clips its words
S.measure = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
S.measure:Hide()
local function FitWidth(list)
    local need = 0
    for _, item in ipairs(list) do
        if item.label then
            S.measure:SetText(item.label .. (item.hint and ("  " .. item.hint) or ""))
            need = math.max(need, (S.measure:GetStringWidth() or 0) + 30 + (item.try and 50 or 0))
        end
    end
    local textW = math.max(TEXT_W, math.min(760, math.ceil(need)))
    f:SetWidth(textW + 56)
    for _, fs in ipairs({ S.title, S.privacy, S.later, S.sealedLine }) do fs:SetWidth(textW) end
    for _, r in ipairs(S.rows) do r.btn:SetWidth(textW); r.why:SetWidth(textW - 21) end
    S.offer:SetWidth(textW)
    S.offerWhy:SetWidth(textW - 21)
    S.hardcore:SetWidth(textW)
    S.hardcoreWhy:SetWidth(textW - 21)
    S.textW = textW
    return textW
end

-- Lays out the shown choices under the privacy text and sizes the letter
local function Layout(list)
    for _, r in ipairs(S.rows) do r.btn:Hide(); r.why:Hide(); if r.try then r.try:Hide() end end
    local textW = FitWidth(list)
    local left = 28
    local y = -14 - 64 - 8 - TextH(S.title, 18) - 8 - TextH(S.privacy, 26) - 16
    local n = 0
    for _, item in ipairs(list) do
        n = n + 1
        local row = S.rows[n]
        if not row then
            row = { btn = Tick(textW), why = Line(nil, textW - 21, "LEFT") }
            row.btn:SetScript("OnClick", function()
                row.on = not row.on
                row.btn:SetOn(row.on)
            end)
            S.rows[n] = row
        end
        -- "Test" at the row's end, for a choice that can be tried
        if item.try and not row.try then
            local t = CreateFrame("Button", nil, f)
            t:SetFrameLevel(row.btn:GetFrameLevel() + 2)
            t.label = R.OnSheet(t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), nil, "RIGHT")
            t.label:SetPoint("RIGHT")
            t.label:SetText(R.Ink("Test", "head"))
            t.under = t:CreateTexture(nil, "ARTWORK")
            t.under:SetTexture(UI.SOLID_TEX)
            t.under:SetVertexColor(SH.ink[1], SH.ink[2], SH.ink[3], 0.45)
            t.under:SetHeight(1)
            t.under:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -1)
            t.under:SetPoint("TOPRIGHT", t.label, "BOTTOMRIGHT", 0, -1)
            t:SetSize(math.ceil(t.label:GetStringWidth() or 50) + 4, 16)
            t:SetScript("OnEnter", function(self) UI.Tooltip(self, "|cffffd100Test|r", "Shows it with an example book until you press a key or click, then brings this letter back. Nothing is switched on.") end)
            t:SetScript("OnLeave", UI.HideTooltip)
            t:SetScript("OnClick", function() if row.choice and row.choice.try then row.choice.try() end end)
            row.try = t
        end
        if row.try then
            row.try:ClearAllPoints()
            row.try:SetPoint("RIGHT", row.btn, "RIGHT", 0, 0)
            row.try:SetShown(item.try and true or false)
        end
        row.choice, row.on = item, item.get() and true or false
        row.btn:SetWords(item.label .. (item.hint and ("  " .. R.Ink(item.hint, "head")) or ""))
        row.btn:SetOn(row.on)
        row.btn:ClearAllPoints()
        row.btn:SetPoint("TOPLEFT", left, y)
        row.why:ClearAllPoints()
        row.why:SetPoint("TOPLEFT", left + 21, y - 19)
        row.why:SetText(R.Ink(item.why, "muted"))
        row.btn:Show()
        row.why:Show()
        y = y - 19 - TextH(row.why, 12) - 10
    end
    S.hardcore:ClearAllPoints()
    S.hardcore:SetPoint("TOPLEFT", left, y)
    S.hardcoreWhy:ClearAllPoints()
    S.hardcoreWhy:SetPoint("TOPLEFT", left + 21, y - 19)
    y = y - 19 - TextH(S.hardcoreWhy, 12) - 10
    S.later:ClearAllPoints()
    S.later:SetPoint("TOP", 0, y - 4)
    y = y - 4 - TextH(S.later, 12) - 10
    -- (0.8.1: the combat log offer is gone while the switch is retired,
    -- Features/Fights/CombatLog.lua: Forever blocks the combat log)
    if not ns.combatLogRetired then
        S.offer:ClearAllPoints()
        S.offer:SetPoint("TOPLEFT", left, y)
        S.offerWhy:ClearAllPoints()
        S.offerWhy:SetPoint("TOPLEFT", left + 21, y - 19)
        y = y - 19 - TextH(S.offerWhy, 12) - 12
    end
    f:SetHeight(-y + 28 + 14 + S.SIGN_H)
end

-- Sealed: only the seal, the title and one line. Open: everything.
local function ShowSealed(sealed)
    S.sealed = sealed and true or false
    local parts = { S.privacy, S.later, S.offer, S.offerWhy, S.start, S.hardcore, S.hardcoreWhy, S.sign }
    if S.sealed then
        for _, p in ipairs(parts) do p:Hide() end
        for _, r in ipairs(S.rows) do r.btn:Hide(); r.why:Hide(); if r.try then r.try:Hide() end end
        S.sealedLine:ClearAllPoints()
        S.sealedLine:SetPoint("TOP", S.title, "BOTTOM", 0, -10)
        S.sealedLine:Show()
        f:SetSize(W, 14 + 64 + 8 + TextH(S.title, 18) + 10 + TextH(S.sealedLine, 12) + 22)
    else
        S.sealedLine:Hide()
        S.seal.glow:Hide()
        S.privacy:Show()
        S.later:Show()
        S.offer:SetShown(not ns.combatLogRetired)
        S.offerWhy:SetShown(not ns.combatLogRetired)
        S.start:Show()
        S.sign:Show()
        SignHint()
        S.signPad:SetStrokes(ns.SignStrokes(ns.CharGet("signDrawn")) or {})
        S.SyncPad()
        S.hardcore:Show()
        S.hardcoreWhy:Show()
        Layout(S.list or {})
    end
end
-- 0.8.1 part 6: the wax cracks, the letter unfolds from its top and its
-- lines write themselves in
S.seal:SetScript("OnClick", function()
    if not S.sealed or S.cracking then return end
    S.cracking = true
    UI.motion.SealCrack(S.seal, S.seal.wax, function()
        S.cracking = nil
        if not S.sealed then return end
        ShowSealed(false)
        UI.motion.Unfold(f)
        UI.motion.WriteIn({ S.title, S.privacy, S.later, S.offerWhy }, "letter writes itself")
    end)
end)

local function Finish()
    local seen = tonumber(ns.CharGet("setupVersion")) or 0
    local first = seen < 1 and ns.FreshInstall()
    for _, row in ipairs(S.rows) do
        if row.btn:IsShown() then pcall(row.choice.set, row.on) end
    end
    if S.offer:IsShown() then ns.Set("combatLog", S.offer.on and true or false) end
    -- (0.8.3: each character signs its own letter; the choices it holds
    -- are the account's settings)
    ns.CharSet("setupVersion", SETUP_VERSION)
    ns.CharSet("signDrawn", ns.EncodeSignStrokes(S.signPad.strokes))
    ns.CharSet("setupOffers", nil)
    -- (a new player has nothing "new" to read)
    if first then ns.MarkWhatsNewSeen() end
    f:Hide()
    S.SyncLetter()
    UI.SyncCopyChip()
    UI.UpdateOverrideBindings()
    print("|cffffd100Retold|r Setup saved. |cff9aa5b4Change it any time in Options (/retold setup shows this again).|r")
    -- 0.6.3: the next step (0.8.1: stories only; RP Copy is not pushed)
    print("|cffffd100Retold|r |cff9aa5b4Stories, next:|r the quill watches dungeons and longer party roads by itself, or type /retold and click the quill on the table for a solo tale. Worthy runs become books on your shelf, with Open it and Forget on the note.")
    ns.Debug("info", "setup saved (v" .. SETUP_VERSION .. "; RP Copy " .. (ns.RpCopyOn() and "on" or "off") .. ", Ctrl+C " .. (ns.Get("quickCtrlC") and "on" or "off") .. ")")
    -- (then the study offers the guide)
    -- (a returning player's guide was made new again by step 14)
    if seen < RENEWED and UI.OfferGuide then pcall(UI.OfferGuide) end
end
S.start:SetScript("OnClick", Finish)
S.Finish = Finish

-- True while the letter still waits to be signed
function S.Pending()
    return RetoldDB and (tonumber(ns.CharGet("setupVersion")) or 0) < SETUP_VERSION or false
end

-- force: show every choice, already open (from Options or /rp setup).
-- open: skip the seal (the letter on the table was clicked)
function UI.OpenSetup(force, open, sealed)
    ns.EnsureDB()
    if InCombatLockdown and InCombatLockdown() then
        S.waitForce, S.waitOpen = force, open
        S.waiting = true
        print("|cffffd100Retold|r Setup opens when you leave combat.")
        return
    end
    local seen = tonumber(ns.CharGet("setupVersion")) or 0
    local list = {}
    for _, c in ipairs(CHOICES) do
        if force or seen < RENEWED or (c.since or 1) > seen then
            table.insert(list, c)
        end
    end
    if #list == 0 then return end
    S.list = list
    S.offer:SetOn(ns.Get("combatLog") == true)
    S.later:SetText(R.Ink(S.AlsoOnText(), "muted"))
    if seen < 1 or force then
        S.title:SetText(R.Ink("Welcome to Retold", "head"))
    elseif seen < RENEWED then
        S.title:SetText(R.Ink("A new letter from Retold", "head"))
    else
        S.title:SetText(R.Ink("Retold " .. tostring(ns.VERSION) .. ": a few new choices", "head"))
    end
    if UI.frame:IsShown() then UI.frame:Hide() end
    f:Show()
    -- the very first letter and the renewed one come sealed
    -- (1.0.1: sealed asks for the welcome letter as a new player meets it)
    ShowSealed(sealed or (seen < RENEWED and not force and not open))
end

-- The letter on the table in the study, while it waits to be signed
S.letter = R.AddSpot("letter", { label = "A sealed letter", tip = "Your first choices. Click to open it.",
    onClick = function() UI.OpenSetup(false, true) end })
function S.SyncLetter()
    if not S.letter then return end
    if UI.away and UI.away.scene and UI.away.scene:IsShown() then
        S.letter:Hide()
        return
    end
    if S.Pending() then S.letter:Show() else S.letter:Hide() end
end
if S.letter then S.letter:Hide() end
UI.frame:HookScript("OnShow", function() S.SyncLetter() end)

-- 0.8.3: the unsigned letter opens by itself at login at most twice (the
-- first time and once more); after that it only waits on the table
S.MAX_OFFERS = 2
function S.OfferOnLogin()
    ns.EnsureDB()
    -- (1.0.4) the offer is made now: the wait for it is over, win or lose
    S.offerWait = false
    local made = false
    if S.Pending() then
        local n = tonumber(ns.CharGet("setupOffers")) or 0
        if n < S.MAX_OFFERS then
            ns.CharSet("setupOffers", n + 1)
            UI.OpenSetup(false)
            made = true
        end
    end
    if not f:IsShown() then ns.Notify("loginHold") end
    return made
end

-- 1.0.4: what shows at login, in order. The setup letter comes first and
-- alone: while it waits to be offered, or is open, no note shows (UI_Note).
-- Once it is signed or put aside: the questions about a run, then the
-- news note (UI_News), then the reminders.
function UI.LoginHold()
    return (S.offerWait or S.waiting or f:IsShown()) and true or false
end
f:HookScript("OnHide", function() ns.Notify("loginHold") end)

ns.On({ "PLAYER_REGEN_ENABLED", "PLAYER_LOGIN" }, function(event)
    if event == "PLAYER_REGEN_ENABLED" then
        if S.waiting then
            S.waiting = false
            UI.OpenSetup(S.waitForce, S.waitOpen)
        end
    elseif C_Timer and C_Timer.After then
        ns.EnsureDB()
        S.offerWait = S.Pending() and (tonumber(ns.CharGet("setupOffers")) or 0) < S.MAX_OFFERS
        C_Timer.After(5, function() S.OfferOnLogin() end)
    end
end)
