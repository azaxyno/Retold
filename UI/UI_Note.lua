local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The note (0.8.3, in place of Archie): every question and notice the
-- addon starts by itself shows as a small slip of the book's parchment
-- just above the chat, with a red ribbon down its left edge, a small
-- heading, one line and its choices as ink words (the main one in red).
-- Core/Messenger.lua sends ns.Notify("ask", m) and ns.Notify("tell", m);
-- this file only shows them.
--
-- Rules: one at a time, up to 4 waiting, questions before notices; never
-- in a fight or on a loading screen (a question waits, a notice that
-- waited a minute goes its plain way); a question waits 25 seconds (a
-- thin ink line under it shrinks; the mouse over the note stops it) and
-- then counts as its "no" (the button marked notNow), never as yes. A
-- question marked stay waits for an answer. Escape never answers a note.
-- Just before a question shows, its still() is asked again: a question
-- that no longer fits (you left the dungeon, a run started) goes unseen.
-- Drag the note to move it; the spot is kept (Options > Notifications
-- puts it back). Motion follows Options > Effects > Animations: a short
-- fade in and out, or none.
-- =========================================================
local N = {}
UI.note = N

N.LOOK = {
    width = 300,
    pad = { l = 22, r = 14, t = 10, b = 10 },
    ribbon = { w = 5, color = { 0.56, 0.16, 0.14, 1 } },
    -- (1.4 Round A: the heading and the quiet link at the small-word floor)
    headSize = 12, textSize = 14, choiceSize = 13, linkSize = 12,
    choiceGap = 14, choiceH = 18,
    -- the main choice (red ink), the others (dark ink), the quiet link
    red = { 0.56, 0.16, 0.14 },
    line = { 0.42, 0.29, 0.16, 0.85 },       -- the timer's thin ink line
}
N.TIME = {
    fadeIn = 0.25, fadeOut = 0.3,
    wait = 25, tell = 6, waited = 60,     -- a notice older than this goes its plain way
    gap = 1.0,
}
local L, TM = N.LOOK, N.TIME
local P = UI.PAPER
local MAX_WAITING = 4

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end
local function Now() return GetTime and GetTime() or 0 end
local function Moving() return ns.Get("bookMotion") and true or false end
local function InFight()
    return (InCombatLockdown and InCombatLockdown()) or ns.SafeBool(UnitAffectingCombat and UnitAffectingCombat("player")) or false
end
local function Font(fs, kind, size)
    if UI.BookFont then UI.BookFont(fs, kind, size) else pcall(fs.SetFont, fs, UI.GOLD_FONT, size, "") end
end
local function Color(fs, c)
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetShadowColor(0, 0, 0, 0)
end

-- =========================================================
-- The frame
-- =========================================================
local f = CreateFrame("Frame", "RetoldNote", UIParent, UI.BACKDROP)
ns.WatchFrame(f, "note")
f:SetSize(L.width, 80)
f:SetFrameStrata("HIGH")
f:Hide()
UI.Skin(f, "notice")
N.frame = f

-- a soft shadow under it, so it lies on the screen and does not float
local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
shadow:SetTexture(UI.SOLID_TEX)
shadow:SetVertexColor(0, 0, 0, 0.28)
shadow:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -3)
shadow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -4)

-- the red ribbon down the left edge
local ribbon = f:CreateTexture(nil, "ARTWORK")
ribbon:SetTexture(UI.SOLID_TEX)
ribbon:SetVertexColor(L.ribbon.color[1], L.ribbon.color[2], L.ribbon.color[3], L.ribbon.color[4])
ribbon:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3)
ribbon:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 3, 3)
ribbon:SetWidth(L.ribbon.w)
N.ribbon = ribbon

local head = UI.BookText(f, "OVERLAY", "label", L.headSize)
head:SetPoint("TOPLEFT", L.pad.l, -L.pad.t)
head:SetJustifyH("LEFT")
-- (1.4 Round A: the heading has the note's inner width and wraps)
head:SetWidth(L.width - L.pad.l - L.pad.r)
head:SetWordWrap(true)
local text = UI.BookText(f, "OVERLAY", "body", L.textSize)
text:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -3)
text:SetWidth(L.width - L.pad.l - L.pad.r)
text:SetJustifyH("LEFT")
text:SetJustifyV("TOP")
text:SetWordWrap(true)
pcall(text.SetSpacing, text, 1)
N.head, N.text = head, text

-- A choice: ink words with a thin underline
local function InkWord(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(L.choiceH)
    b.label = UI.BookText(b, "OVERLAY", "body", size)
    b.label:SetPoint("LEFT")
    b.under = b:CreateTexture(nil, "ARTWORK")
    b.under:SetTexture(UI.SOLID_TEX)
    b.under:SetHeight(1)
    b.under:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -1)
    b.under:SetPoint("TOPRIGHT", b.label, "BOTTOMRIGHT", 0, -1)
    b.size = size
    function b:SetWords(words, c, quiet)
        Font(self.label, "body", self.size)
        self.color = c
        Color(self.label, c)
        self.label:SetText(words or "")
        self.under:SetVertexColor(c[1], c[2], c[3], quiet and 0.45 or 0.8)
        self:SetWidth(math.ceil(self.label:GetStringWidth() or 40) + 2)
    end
    -- the mouse over it: the line darkens
    b:SetScript("OnEnter", function(self) self.under:SetHeight(2) end)
    b:SetScript("OnLeave", function(self) self.under:SetHeight(1) end)
    -- (GetText, for the tests and the debug log)
    function b:GetText() return self.label:GetText() end
    return b
end

local btns = {}
for i = 1, 3 do
    local b = InkWord(f, L.choiceSize)
    b:SetScript("OnClick", function() N.Answer(i) end)
    btns[i] = b
end
N.buttons = btns

-- "Don't ask about ...": quiet, on the right of the choices
local link = InkWord(f, L.linkSize)
link:SetScript("OnClick", function() N.DontAsk() end)
N.link = link

local bar = f:CreateTexture(nil, "ARTWORK")
bar:SetTexture(UI.SOLID_TEX)
bar:SetVertexColor(L.line[1], L.line[2], L.line[3], L.line[4])
bar:SetHeight(1)
N.bar = bar

-- a short fade in, watched for the self-check
local fade
if f.CreateAnimationGroup then
    pcall(function()
        fade = f:CreateAnimationGroup()
        local a = fade:CreateAnimation("Alpha")
        a:SetFromAlpha(0)
        a:SetToAlpha(1)
        a:SetDuration(TM.fadeIn)
        fade:SetScript("OnFinished", function() f:SetAlpha(1) end)
        ns.WatchAnim(fade, "note fades in")
    end)
end

-- =========================================================
-- Laying out one message
-- =========================================================
-- The note's small heading ("A DUNGEON"), from the message or its kind
function N.HeadOf(m)
    local def = (m and m.def) or (m and ns.MESSAGE_KINDS and ns.MESSAGE_KINDS[m.kind or ""]) or {}
    return string.upper(tostring((m and m.head) or def.head or "A note"))
end

local function Layout(m)
    Font(head, "label", L.headSize)
    Font(text, "body", L.textSize)
    Color(head, L.red)
    Color(text, P.ink)
    head:SetText(N.HeadOf(m))
    text:SetText(UI.InkText and UI.InkText(m.say or "") or (m.say or ""))
    local inner = L.width - L.pad.l - L.pad.r
    -- (1.4 Round A: the heading's real height, one line or more)
    head:SetWidth(inner)
    local headH = math.max(L.headSize, math.ceil(tonumber(head:GetStringHeight()) or L.headSize))
    N.headH, N.headLines = headH, math.max(1, math.floor(headH / L.headSize + 0.5))
    local y = L.pad.t + headH + 3 + math.ceil(text:GetStringHeight() or 14)
    -- the choices, in one row (a row too long goes on to a second one)
    local x, rowY = 0, y + 8
    local shown = 0
    for i, b in ipairs(btns) do
        local def = m.buttons and m.buttons[i]
        if def then
            b:SetWords(def.label, (i == 1 and not def.notNow) and L.red or P.ink)
            local w = b:GetWidth() or 40
            if x > 0 and x + w > inner then x, rowY = 0, rowY + L.choiceH + 2 end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f, "TOPLEFT", L.pad.l + x, -rowY)
            x = x + w + L.choiceGap
            b:Show()
            shown = shown + 1
        else
            b:Hide()
        end
    end
    -- the "Don't ask" link: right of the choices, or under them
    local d = m.def and m.def.dontAsk
    if d then
        link:SetWords(d.label, P.muted, true)
        local w = link:GetWidth() or 100
        link:ClearAllPoints()
        if shown > 0 and x + w <= inner then
            link:SetPoint("TOPRIGHT", f, "TOPLEFT", L.pad.l + inner, -(rowY + 2))
        else
            if shown > 0 then rowY = rowY + L.choiceH + 2 end
            link:SetPoint("TOPLEFT", f, "TOPLEFT", L.pad.l, -rowY)
            shown = shown + 1
        end
        link:Show()
    else
        link:Hide()
    end
    if shown > 0 then y = rowY + L.choiceH end
    -- the timer's thin line, under the choices
    local waits = m.wait and m.wait > 0 and true or false
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", f, "TOPLEFT", L.pad.l, -(y + 4))
    bar:SetWidth(inner)
    N.barW = inner
    bar:SetShown(waits)
    if waits then y = y + 5 end
    f:SetHeight(y + L.pad.b)
end

-- =========================================================
-- Where it sits: above the chat window and its tabs, or where dragged
-- (never stuck inside the chat box itself)
-- =========================================================
function N.Place()
    f:ClearAllPoints()
    local x, y = ns.NoteSpot()
    if x then
        local chat, extra, cLeft, cBot, cRight, cTop
        if UI.ChatBoxBounds then chat, extra, cLeft, cBot, cRight, cTop = UI.ChatBoxBounds() end
        local overlaps = false
        if chat and type(cLeft) == "number" and type(cBot) == "number" and type(cRight) == "number" and type(cTop) == "number" then
            local cScale = (chat.GetEffectiveScale and select(2, pcall(chat.GetEffectiveScale, chat))) or 1
            local fScale = (f.GetEffectiveScale and select(2, pcall(f.GetEffectiveScale, f))) or 1
            local ratio = ((type(fScale) == "number" and fScale > 0) and fScale or 1)
                / ((type(cScale) == "number" and cScale > 0) and cScale or 1)
            local sx, sy = x * ratio, y * ratio
            overlaps = sx >= cLeft - 40 and sx <= cRight and sy >= cBot - 20 and sy < cTop + (extra or 30) + 6
        end
        if not overlaps then
            f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
            return
        end
        ns.SaveNoteSpot(nil)
    end
    if UI.AboveChat then
        UI.AboveChat.Layout()
    else
        f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 28, 300)
    end
end

-- (1.1.0) the note is first in the stack above the chat; a spot it was
-- dragged to takes it out of the stack
if UI.AboveChat then UI.AboveChat.Add(f, 1, { free = function() return ns.NoteSpot() ~= nil end }) end

-- 1.0.1 (players asked): Options > Notifications > Note size. The spot
-- you put it on stays where it is on the screen.
N.SCALES = { NORMAL = 1, LARGE = 1.2, LARGER = 1.4 }
function N.ApplySize()
    local new = N.SCALES[ns.Get("noteSize")] or 1
    local old = N.scale or 1
    if math.abs(new - old) < 0.001 then return end
    local x, y = ns.NoteSpot()
    N.scale = new
    f:SetScale(new)
    if x then ns.SaveNoteSpot(x * old / new, y * old / new) end
    N.Place()
    if UI.ScaleScreenNotes then UI.ScaleScreenNotes(new) end
end
ns.On("PLAYER_LOGIN", function() N.ApplySize() end)
ns.Listen("setting", function(key) if key == "noteSize" then N.ApplySize() end end)

UI.Movable(f, function()
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end
    local x, y = f:GetLeft(), f:GetBottom()
    if type(x) == "number" and type(y) == "number" then
        ns.SaveNoteSpot(x, y)
        N.Place()
        ns.Debug("note", string.format("moved to %d, %d", x, y))
    end
end)

-- =========================================================
-- Showing, answering, the queue
-- =========================================================
local queue = {}
local cur                   -- the message shown
local state = "hidden"      -- hidden, shown, out
local clock = 0
local waited = 0
local loading = false
local Pump

local function SetState(s) state, clock = s, 0 end

local function Finish()
    f:Hide()
    f:SetAlpha(1)
    cur = nil
    SetState("hidden")
    Later(TM.gap, function() Pump() end)
end

local function Leave()
    if not Moving() then Finish() return end
    SetState("out")
end

f:SetScript("OnUpdate", function(_, elapsed)
    elapsed = math.min(tonumber(elapsed) or 0, 0.1)
    clock = clock + elapsed
    if state == "shown" and cur and cur.answered then
        Leave()
    elseif state == "shown" and cur and cur.wait and cur.wait > 0 then
        if not (f.IsMouseOver and f:IsMouseOver()) then waited = waited + elapsed end
        local left = math.max(0, 1 - waited / cur.wait)
        bar:SetWidth(math.max(1, (N.barW or 1) * left))
        if waited >= cur.wait then N.Answer("timeout") end
    elseif state == "out" then
        local p = math.min(1, clock / TM.fadeOut)
        f:SetAlpha(1 - p)
        if p >= 1 then Finish() end
    end
end)

local function Show(m)
    cur = m
    m.shownAt = Now()
    m.wait = m.ask and not m.stay and TM.wait or (not m.ask and (m.secs or TM.tell)) or nil
    Layout(m)
    N.Place()
    waited = 0
    f:SetAlpha(1)
    f:Show()
    SetState("shown")
    if Moving() and fade and (not f.IsVisible or f:IsVisible()) then
        f:SetAlpha(0)
        fade:Play()
    end
    ns.Debug("note", string.format("shows %s (%s)", tostring(m.kind), m.ask and "question" or "notice"))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("note", tostring(m.kind)) end
    -- (1.4 Round A) the last note's heading and size, as the game measured them
    if ns.SelfCheckNote then
        local hf = select(2, pcall(head.GetFont, head))
        ns.SelfCheckNote("note look", string.format("%s: heading %d line(s), %d high, face %s; note %d high",
            tostring(m.kind), N.headLines or 1, N.headH or 0, tostring(hf), math.floor((tonumber(f:GetHeight()) or 0) + 0.5)))
    end
    local sound = SOUNDKIT and (SOUNDKIT.IG_ABILITY_PAGE_TURN or SOUNDKIT.IG_SPELLBOOK_OPEN)
    if PlaySound and sound and ns.Get("noteSound") ~= false then pcall(PlaySound, sound) end
end

local function Busy()
    return loading or InFight()
end

-- Whether a waiting question still fits (asked just before it shows)
local function Still(m)
    if type(m.still) ~= "function" then return true end
    local ok, yes = pcall(m.still)
    return not ok or yes and true or false
end

-- 1.1.0: nothing shows while the setup letter is being offered or open
-- (UI_Setup.lua); the line goes on when it is put away or signed
local function Held()
    return UI.LoginHold and UI.LoginHold() and true or false
end
ns.Listen("loginHold", function() Later(0.5, function() Pump() end) end)
-- (1.4 Round A) a book face the game took late: the shown note is laid out again
ns.Listen("fontLoaded", function() if cur and f:IsShown() then Layout(cur) end end)

function Pump()
    if state ~= "hidden" or Busy() or Held() then return end
    while queue[1] do
        local m = table.remove(queue, 1)
        if not m.answered then
            if not m.ask and Now() - (m.queuedAt or 0) > TM.waited then
                ns.MessageAnswer(m, "unseen")
            elseif m.ask and not Still(m) then
                ns.Debug("note", tostring(m.kind) .. ": no longer fits, let go")
                ns.MessageAnswer(m, "unseen")
            else
                Show(m)
                return
            end
        end
    end
end
N.Pump = Pump

-- The answer: button i, or "timeout"
function N.Answer(i)
    local m = cur
    if not m or state ~= "shown" then return false end
    -- the answer runs first (it may ask the next question)
    ns.MessageAnswer(m, m.ask and i or (i == "timeout" and "drop" or i))
    if cur ~= m or state == "hidden" then return true end
    Leave()
    return true
end

-- Is a note showing or waiting? (1.1.0: a memory never comes over one)
function N.Busy()
    if cur and state ~= "hidden" then return true end
    for _, m in ipairs(queue) do
        if not m.answered then return true end
    end
    return false
end

function N.DontAsk()
    local m = cur
    if not m or state ~= "shown" then return false end
    ns.MessageDontAsk(m)
    if cur ~= m or state == "hidden" then return true end
    Leave()
    return true
end

local function Add(m)
    m.queuedAt = Now()
    -- (one answered another way leaves the line)
    for i = #queue, 1, -1 do
        if queue[i].answered then table.remove(queue, i) end
    end
    if #queue >= MAX_WAITING then
        -- a question pushes out the last notice; else it can't wait
        local dropped = false
        if m.ask then
            for i = #queue, 1, -1 do
                if not queue[i].ask then
                    ns.MessageAnswer(table.remove(queue, i), "unseen")
                    dropped = true
                    break
                end
            end
        end
        if not dropped then
            ns.Debug("note", "too many waiting, " .. tostring(m.kind) .. " dropped")
            ns.MessageAnswer(m, "unseen")
            return
        end
    end
    local at = #queue + 1
    if m.ask then
        for i, q in ipairs(queue) do
            if not q.ask then at = i break end
        end
    end
    table.insert(queue, at, m)
    Pump()
end

ns.Listen("ask", Add)
ns.Listen("tell", Add)

-- 1.1.0: the old RPChronicler folder is still installed (Core/SavedData.lua
-- only says so): a plain note with one button, never a question
ns.RegisterMessage("duplicateAddon", { head = "Two copies", exempt = true })
ns.Listen("duplicateAddon", function(say)
    ns.Tell({ kind = "duplicateAddon", say = "|cffff6b6b" .. tostring(say) .. "|r", secs = 20,
        buttons = { { label = "OK" } } })
end)

-- A fight: what it holds goes back to the front of the line. A question
-- waits for the fight to end; a notice is shown again after it if it has
-- waited less than a minute (an older one goes the plain way, if it has one)
ns.On("PLAYER_REGEN_DISABLED", function()
    if state == "hidden" or not cur then return end
    local m = cur
    cur = nil
    if not m.answered then
        local at = 1
        if not m.ask then
            at = #queue + 1
            for i, q in ipairs(queue) do
                if not q.ask then at = i break end
            end
        end
        table.insert(queue, at, m)
    end
    f:Hide()
    f:SetAlpha(1)
    SetState("hidden")
end)
ns.On("PLAYER_REGEN_ENABLED", function() Later(1.5, function() Pump() end) end)
ns.On("LOADING_SCREEN_ENABLED", function() loading = true end)
ns.On({ "LOADING_SCREEN_DISABLED", "PLAYER_ENTERING_WORLD" }, function()
    loading = false
    Later(2, function() Pump() end)
end)

-- (the tests read these, and start it over)
function N.State() return state, cur, #queue end
function N.Reset()
    queue, cur = {}, nil
    f:Hide()
    f:SetAlpha(1)
    SetState("hidden")
end
function N.Step(sec) f:GetScript("OnUpdate")(f, sec) end

-- =========================================================
-- A sample of the note (0.8.3, the guide): the same slip, ribbon, inks
-- and choices drawn small inside another frame, with "Example" in its
-- corner. Nothing on it can be clicked or answered.
--   local smp = UI.note.Sample(parent, width)
--   local h = smp:SetMessage({ kind = "dungeon", say = ..., buttons = { { label = ... }, ... } })
-- =========================================================
function N.Sample(parent, width)
    local SL = { pad = { l = 14, r = 10, t = 6, b = 7 }, headSize = 8, textSize = 11, choiceSize = 11, gap = 12 }
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(width, 60)
    s:EnableMouse(false)
    s.bg = s:CreateTexture(nil, "BACKGROUND")
    s.bg:SetAllPoints(s)
    s.bg:SetTexture(P.paper)
    s.shade = s:CreateTexture(nil, "BACKGROUND", nil, -1)
    s.shade:SetTexture(UI.SOLID_TEX)
    s.shade:SetVertexColor(0, 0, 0, 0.22)
    s.shade:SetPoint("TOPLEFT", s, "TOPLEFT", 1, -2)
    s.shade:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 2, -2)
    s.ribbon = s:CreateTexture(nil, "ARTWORK")
    s.ribbon:SetTexture(UI.SOLID_TEX)
    s.ribbon:SetVertexColor(L.ribbon.color[1], L.ribbon.color[2], L.ribbon.color[3], L.ribbon.color[4])
    s.ribbon:SetPoint("TOPLEFT", s, "TOPLEFT", 2, -2)
    s.ribbon:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 2, 2)
    s.ribbon:SetWidth(4)
    s.head = UI.BookText(s, "OVERLAY", "label", SL.headSize)
    s.head:SetPoint("TOPLEFT", SL.pad.l, -SL.pad.t)
    s.mark = UI.BookText(s, "OVERLAY", "italic", SL.headSize + 1)
    s.mark:SetPoint("TOPRIGHT", -SL.pad.r, -SL.pad.t)
    s.text = UI.BookText(s, "OVERLAY", "body", SL.textSize)
    s.text:SetPoint("TOPLEFT", s.head, "BOTTOMLEFT", 0, -2)
    s.text:SetWidth(width - SL.pad.l - SL.pad.r)
    s.text:SetJustifyH("LEFT")
    s.text:SetWordWrap(true)
    s.words = {}
    for i = 1, 2 do
        local w = UI.BookText(s, "OVERLAY", "body", SL.choiceSize)
        local u = s:CreateTexture(nil, "ARTWORK")
        u:SetTexture(UI.SOLID_TEX)
        u:SetHeight(1)
        u:SetPoint("TOPLEFT", w, "BOTTOMLEFT", 0, -1)
        u:SetPoint("TOPRIGHT", w, "BOTTOMRIGHT", 0, -1)
        s.words[i] = { fs = w, under = u }
    end
    -- lays a message out on it; returns its height
    function s:SetMessage(m)
        Font(self.head, "label", SL.headSize)
        Font(self.mark, "italic", SL.headSize + 1)
        Font(self.text, "body", SL.textSize)
        Color(self.head, L.red)
        Color(self.mark, P.muted)
        Color(self.text, P.ink)
        self.head:SetText(N.HeadOf(m))
        self.mark:SetText("Example")
        self.text:SetText(UI.InkText and UI.InkText(m.say or "") or (m.say or ""))
        local y = SL.pad.t + 10 + 2 + math.ceil(self.text:GetStringHeight() or 12) + 6
        local x = SL.pad.l
        for i, wd in ipairs(self.words) do
            local def = m.buttons and m.buttons[i]
            if def then
                local c = (i == 1 and not def.notNow) and L.red or P.ink
                Font(wd.fs, "body", SL.choiceSize)
                Color(wd.fs, c)
                wd.fs:SetText(def.label or "")
                wd.under:SetVertexColor(c[1], c[2], c[3], 0.8)
                wd.fs:ClearAllPoints()
                wd.fs:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
                x = x + math.ceil(wd.fs:GetStringWidth() or 40) + SL.gap
                wd.fs:Show()
                wd.under:Show()
            else
                wd.fs:Hide()
                wd.under:Hide()
            end
        end
        local h = y + 14 + SL.pad.b
        self:SetHeight(h)
        return h
    end
    return s
end
