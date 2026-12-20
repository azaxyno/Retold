local ADDON_NAME, ns = ...
local UI = ns.UI
local R = UI.recall

-- =========================================================
-- MEMORIES FROM OLD BOOKS (1.1.0): the floating thought (the default look)
-- No window and no box: a soft dark patch behind the words, a small
-- heading, the memory, and who / where / when. It fades by itself.
-- With the mouse over it the fade and the drift stop and three ink words
-- appear below (Open the book / Not tonight / ...). A click on the memory
-- opens the book; a right click anywhere on it opens the small menu; a
-- left drag moves it and the spot is kept (Options puts it back).
-- A flight shows the short form, higher, with a stronger patch and a
-- slight drift upward. Escape does nothing to it.
-- Clicks are taken only after the mouse has rested on it for a moment,
-- so a camera drag passing over it is not eaten.
-- Motion follows Options > Effects > Animations: none means no fade and
-- no drift.
-- Every number is in T.LOOK.
-- =========================================================
local T = {}
R.thought = T

T.LOOK = {
    width = 520,
    headSize = 11, lineSize = 20, whoSize = 14, linkSize = 13, attrSize = 12, attrAlpha = 0.72, attrGap = 7,
    -- the strength of the dark patch: a third dark is too weak over snow
    night = 0.34, day = 0.50, flightMore = 0.10,
    -- where the top-left of the words sits, as a share of the screen
    at = { campfire = { 0.24, 0.24 }, reunion = { 0.24, 0.24 }, preview = { 0.24, 0.24 }, flight = { 0.22, 0.19 } },
    -- { fade in, held, fade out } seconds
    life = { campfire = { 0.8, 20, 1.2 }, preview = { 0.8, 20, 1.2 }, reunion = { 0.8, 18, 1.2 }, flight = { 0.6, 12.4, 1.0 } },
    drift = 12,                -- units a flight's memory rises over its life
    clickAfter = 0.25,         -- the mouse rests this long before a click is taken
    linksFade = 0.25, linksLeave = 1.0,
    cut = 0.5,
    shade = "Interface\\AddOns\\Retold\\Media\\Recall\\shade.png",
}
local L = T.LOOK

local f = CreateFrame("Button", "RetoldRecallThought", UIParent)
ns.WatchFrame(f, "memory thought")
T.frame = f
f:SetFrameStrata("MEDIUM")
f:SetSize(L.width, 60)
f:SetClampedToScreen(true)
f:SetMovable(true)
f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
f:RegisterForDrag("LeftButton")
f:Hide()

-- the soft patch behind the words (white picture, tinted black)
local shade = f:CreateTexture(nil, "BACKGROUND", nil, -8)
shade:SetTexture(L.shade)
shade:SetVertexColor(0, 0, 0, L.night)
shade:SetPoint("TOPLEFT", f, "TOPLEFT", -110, 60)
shade:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 110, -60)

local function Font(fs, kind, size)
    if UI.BookFont then UI.BookFont(fs, kind, size) end
end
local function Ink(fs, c)
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetShadowOffset(1, -1)
end

local head = UI.BookText(f, "OVERLAY", "body", 12)
head:SetTextColor(1, 0.82, 0)
head:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
head:SetJustifyH("LEFT")
local line = UI.BookText(f, "OVERLAY", "body", 12)
line:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
line:SetJustifyH("LEFT")
line:SetJustifyV("TOP")
line:SetWordWrap(true)
if line.SetMaxLines then pcall(line.SetMaxLines, line, 2) end
local who = UI.BookText(f, "OVERLAY", "body", 12)
who:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -3)
who:SetJustifyH("LEFT")
-- (1.4, Recall 2.0, A-Q3, noticed 638) the who-line may wrap to a second
-- line (a tail made it run past one); a line still cut is logged
who:SetWordWrap(true)
if who.SetMaxLines then pcall(who.SetMaxLines, who, 2) end
-- the book it came from: small, muted, a little apart
local attr = UI.BookText(f, "OVERLAY", "body", 12)
attr:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -L.attrGap)
attr:SetJustifyH("LEFT")
attr:SetWordWrap(false)
T.head, T.line, T.who, T.shade, T.attr = head, line, who, shade, attr

-- the three ink words under it (shown while the mouse is on it)
local links = CreateFrame("Frame", nil, f)
links:SetHeight(20)
links:Hide()
T.links = links
local open = R.InkWord(links, L.linkSize)
local tonight = R.InkWord(links, L.linkSize)
local more = R.InkWord(links, L.linkSize)
open:SetPoint("LEFT", links, "LEFT", 0, 0)
tonight:SetPoint("LEFT", open, "RIGHT", 16, 0)
more:SetPoint("LEFT", tonight, "RIGHT", 16, 0)
open:SetScript("OnClick", function() R.Open() end)
tonight:SetScript("OnClick", function() R.NotTonight() end)
more:SetScript("OnClick", function() R.Menu(f) end)
T.open, T.tonight, T.more = open, tonight, more

-- ---------------------------------------------------------
-- The fades (watched for the self-check)
-- ---------------------------------------------------------
local function Fade(parent, name, from, to)
    local g = parent:CreateAnimationGroup()
    local a = g:CreateAnimation("Alpha")
    a:SetFromAlpha(from)
    a:SetToAlpha(to)
    a:SetDuration(0.3)
    g.alpha = a
    ns.WatchAnim(g, name)
    return g
end
local fadeIn = Fade(f, "memory thought fades in", 0, 1)
local fadeOut = Fade(f, "memory thought fades out", 1, 0)
local linksIn = Fade(links, "memory thought links appear", 0, 1)
fadeIn:SetScript("OnFinished", function() f:SetAlpha(1) end)
linksIn:SetScript("OnFinished", function() links:SetAlpha(1) end)

local S = {}            -- what is going on: c, base, life, hover ...

-- ---------------------------------------------------------
-- Where it sits
-- ---------------------------------------------------------
local function Where(trigger)
    local x, y = ns.RecallSpot()
    local scale = R.Scale()
    if x then return x / scale, y / scale end
    local at = L.at[trigger] or L.at.campfire
    local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
    return (at[1] * w) / scale, ((1 - at[2]) * h) / scale
end

function T.Place()
    local c = S.c
    f:ClearAllPoints()
    local x, y = Where(c and c.m.trigger or "campfire")
    S.baseX, S.baseY = x, y
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y + (S.rise or 0))
end

local function Rise(units)
    S.rise = units
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", S.baseX or 0, (S.baseY or 0) + units)
end

-- the patch is darker by day and over a flight
local function ShadeStrength(trigger)
    local hour = 12
    if GetGameTime then
        local ok, h = pcall(GetGameTime)
        if ok and tonumber(h) then hour = tonumber(h) end
    end
    local s = (hour >= 6 and hour < 18) and L.day or L.night
    if trigger == "flight" then s = s + L.flightMore end
    return s
end

-- ---------------------------------------------------------
-- Showing
-- ---------------------------------------------------------
local function Split(m)
    -- a quote's short form comes with its two parts: the quote, then who and where
    if m.shortQuote and m.shortWho then return tostring(m.shortQuote), tostring(m.shortWho) end
    return tostring(m.short), ""
end

local function Reveal(on)
    S.linksOn = on
    if on then
        links:SetAlpha(R.Moving() and 0 or 1)
        links:Show()
        if R.Moving() then linksIn.alpha:SetDuration(L.linksFade) linksIn:Play() end
    else
        links:Hide()
    end
end

local function Stop()
    fadeIn:Stop()
    fadeOut:Stop()
    linksIn:Stop()
    f:SetScript("OnUpdate", nil)
end

local function Finish(c)
    Stop()
    f:Hide()
    f:SetAlpha(1)
    links:Hide()
    S.c = nil
    R.Done(c)
end

local function Clicks(on)
    -- (a boxless frame feels hover but takes clicks only after a moment)
    if S.clicks == on then return end
    S.clicks = on
    if f.SetMouseClickEnabled then pcall(f.SetMouseClickEnabled, f, on) end
end

local function Tick(_, dt)
    local c = S.c
    if not c then return end
    dt = tonumber(dt) or 0
    -- (a drag whose button-up never reached the frame ends here: the left
    -- button is up, so the memory stops following the cursor)
    if S.dragging and IsMouseButtonDown then
        local ok, down = pcall(IsMouseButtonDown, "LeftButton")
        if ok and not down then T.EndDrag("button up") end
    end
    local over = R.IsOver(f) or (S.linksOn and R.IsOver(links)) or S.dragging
    local menu = UI.menu and UI.menu.IsShown and UI.menu:IsShown()
    if over then
        S.hoverFor, S.leaveFor = (S.hoverFor or 0) + dt, 0
        if not S.hovering then
            S.hovering = true
            R.Report("hovered")
            if S.fading then
                -- it had begun to go: it stays a little longer
                fadeOut:Stop()
                f:SetAlpha(1)
                S.fading = false
                S.t = math.max(0, S.life[1] + S.life[2] - 4)
            end
            Reveal(true)
        end
        Clicks(S.hoverFor >= L.clickAfter)
    else
        S.hoverFor, S.leaveFor = 0, (S.leaveFor or 0) + dt
        if S.hovering then S.hovering = false end
        Clicks(false)
        if S.linksOn and S.leaveFor >= L.linksLeave and not menu then Reveal(false) end
    end
    if S.fading or c.ended then return end
    -- time runs only while the mouse is away (and no menu is open)
    if not over and not menu then S.t = S.t + dt end
    if S.drift and not S.dragging then Rise(L.drift * math.min(1, S.t / (S.life[1] + S.life[2] + S.life[3]))) end
    if S.t >= S.life[1] + S.life[2] then
        S.fading = true
        if R.Moving() then
            fadeOut.alpha:SetDuration(S.life[3])
            fadeOut:SetScript("OnFinished", function()
                R.Report("faded")
                Finish(c)
            end)
            fadeOut:Play()
        else
            R.Report("faded")
            Finish(c)
        end
    end
end

-- (1.4, noticed 638) what the game really drew: a line the font cut short
-- is said in the debug log and kept in the self-check (kind and trigger
-- only, never a word of the memory), and the lines drawn are noted
function T.Measure(m, banter)
    local function Cut(fs)
        if not (fs and fs.IsTruncated) then return nil end
        local ok, v = pcall(fs.IsTruncated, fs)
        return ok and v and true or false
    end
    local function Rows(fs, size)
        local h = fs and fs.GetStringHeight and (fs:GetStringHeight() or 0) or 0
        return math.max(1, math.floor(h / math.max(1, size) + 0.5))
    end
    local lineCut, whoCut = Cut(line), Cut(who)
    local what = string.format("%s %s: memory %d lines, who %d lines%s", tostring(m.trigger), tostring(m.kind),
        Rows(line, L.lineSize), Rows(who, L.whoSize), banter and " (banter)" or "")
    if lineCut or whoCut then
        ns.Debug("recall", "memory cut short on screen: " .. what .. (lineCut and ", the memory" or "") .. (whoCut and ", the who-line" or ""))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("memory line cut", tostring(m.trigger) .. " " .. tostring(m.kind) .. (whoCut and " who" or "") .. (lineCut and " memory" or "")) end
    else
        ns.Debug("verbose", "memory drawn: " .. what)
    end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("memory drawn", what) end
    return lineCut, whoCut
end

local look = {}
function look.Show(c)
    Stop()
    local m = c.m
    S = { c = c, t = 0, life = L.life[m.trigger] or L.life.campfire, rise = 0, clicks = nil }
    local moving = R.Moving()
    R.Stage(f, m.trigger == "flight" and "FULLSCREEN_DIALOG" or "MEDIUM")
    -- the words
    local quoteLine, whoLine
    if m.trigger == "flight" and m.short then
        quoteLine, whoLine = Split(m)
    else
        quoteLine, whoLine = tostring(m.line or ""), tostring(m.who or "")
    end
    if m.example then
        whoLine = (whoLine ~= "" and (whoLine .. " ") or "") .. "(from the example book)"
    end
    Font(head, "title", L.headSize)
    Ink(head, R.COLOR.ember)
    head:SetText(tostring(m.head or ""))
    Font(line, m.quote and "italic" or "body", L.lineSize)
    Ink(line, R.COLOR.cream)
    line:SetWidth(L.width)
    -- (1.4, A-Q3) a banter: one voice a line, three lines in all at most
    local banter = m.line2 and m.trigger ~= "flight"
    if line.SetMaxLines then pcall(line.SetMaxLines, line, banter and 3 or 2) end
    if banter then quoteLine = quoteLine .. "\n" .. tostring(m.line2) end
    line:SetText(R.Dress(quoteLine, m.names))
    Font(who, "body", L.whoSize)
    Ink(who, R.COLOR.who)
    who:SetWidth(L.width)
    who:SetText(R.Dress(whoLine, m.names))
    -- the book line: small, muted, italic where the book font has one
    local attrText = R.AttrOf(m)
    S.hasAttr = attrText ~= ""
    Font(attr, "italic", L.attrSize)
    attr:SetTextColor(R.COLOR.who[1], R.COLOR.who[2], R.COLOR.who[3], L.attrAlpha)
    attr:SetShadowColor(0, 0, 0, 0.9)
    attr:SetShadowOffset(1, -1)
    attr:SetWidth(L.width)
    attr:SetText(attrText)
    attr:SetShown(S.hasAttr)
    local w = math.min(L.width, math.max(160, math.ceil(math.max(line:GetStringWidth() or 0, who:GetStringWidth() or 0,
        head:GetStringWidth() or 0, S.hasAttr and (attr:GetStringWidth() or 0) or 0))))
    f:SetWidth(w)
    local lh = math.max(line:GetStringHeight() or 0, L.lineSize + 4)
    local wh = whoLine ~= "" and math.max(18, (who:GetStringHeight() or 0) + 2) or 0
    f:SetHeight(math.ceil(14 + 4 + lh + 3 + wh + (S.hasAttr and (L.attrGap + 14) or 0)))
    T.Measure(m, banter)
    -- a flight is often flown with the map open: stand above it then
    -- (a preview is asked for with the Options window open, which stands at DIALOG: it must show above it)
    f:SetFrameStrata((m.trigger == "flight" or R.previewing) and "FULLSCREEN_DIALOG" or "MEDIUM")
    shade:SetVertexColor(0, 0, 0, ShadeStrength(m.trigger))
    -- the ink words
    open:SetWords("Open the book", R.COLOR.link, true)
    tonight:SetWords("Not tonight", R.COLOR.cream, true)
    more:SetWords("...", R.COLOR.cream, true)
    -- (an empty shelf has no book to open: that word is not offered)
    local hasBook = R.HasBook(m)
    open:SetShown(hasBook)
    tonight:ClearAllPoints()
    if hasBook then tonight:SetPoint("LEFT", open, "RIGHT", 16, 0) else tonight:SetPoint("LEFT", links, "LEFT", 0, 0) end
    links:ClearAllPoints()
    links:SetPoint("TOPLEFT", S.hasAttr and attr or who, "BOTTOMLEFT", 0, -4)
    links:SetWidth(math.max((hasBook and open:GetWidth() + 16 or 0) + tonight:GetWidth() + more:GetWidth() + 16, 100))
    links:Hide()
    S.linksOn = false
    S.drift = moving and m.trigger == "flight"
    T.Place()
    Clicks(false)
    f:Show()
    if moving then
        f:SetAlpha(0)
        fadeIn.alpha:SetDuration(S.life[1])
        fadeIn:Play()
    else
        f:SetAlpha(1)
    end
    f:SetScript("OnUpdate", Tick)
end

-- secs: fade out over this long (none: gone at once)
function look.Hide(c, secs)
    if S.c ~= c then return end
    fadeIn:Stop()
    Reveal(false)
    S.fading = true
    if secs and secs > 0 and R.Moving() and f:IsShown() then
        fadeOut:Stop()
        fadeOut.alpha:SetDuration(secs)
        fadeOut:SetScript("OnFinished", function() Finish(c) end)
        fadeOut:Play()
    else
        Finish(c)
    end
end
R.looks.THOUGHT = look

-- ---------------------------------------------------------
-- Click, menu, drag
-- ---------------------------------------------------------
f:SetScript("OnMouseDown", function() S.moved = false end)
f:SetScript("OnClick", function(_, button)
    if not S.c or S.moved then return end
    if button == "RightButton" then
        R.Menu(f)
    else
        R.Open()   -- (nothing happens for a look-ahead with no book)
    end
end)
f:SetScript("OnDragStart", function()
    if not S.c then return end
    S.dragging, S.moved = true, true
    f:StartMoving()
    ns.Debug("recall", "memory drag: start")
end)
-- Every way a drag can end comes here: the drag's own stop, a button-up,
-- the frame hiding, the interface hiding or showing (Alt+Z moves the
-- frame to another parent), or the left button found up while it moves.
-- Only a drag that ended by the player's hand keeps its new spot.
function T.EndDrag(why)
    if not S.dragging then return false end
    S.dragging = false
    f:StopMovingOrSizing()
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end
    ns.Debug("recall", "memory drag: stop (" .. tostring(why) .. ")")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("memory drag stopped", tostring(why)) end
    if why == "hidden" or why == "interface" then return true end
    local scale = R.Scale()
    local x, y = f:GetLeft(), f:GetTop()
    if type(x) == "number" and type(y) == "number" then
        ns.RecallSaveSpot(x * scale, y * scale)
        if S.c then
            -- (the spot is where the words now are, drift and all)
            S.rise = 0
            T.Place()
        end
    end
    return true
end
f:SetScript("OnDragStop", function() T.EndDrag("drag stop") end)
f:SetScript("OnMouseUp", function() T.EndDrag("mouse up") end)
f:SetScript("OnHide", function() T.EndDrag("hidden") end)

-- Options > Reset position
function T.Reset()
    ns.RecallSaveSpot(nil)
    if S.c then T.Place() end
end
