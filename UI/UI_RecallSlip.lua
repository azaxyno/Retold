local ADDON_NAME, ns = ...
local UI = ns.UI
local R = UI.recall

-- =========================================================
-- MEMORIES FROM OLD BOOKS (1.1.0): the parchment slip
-- The same slip of the book's parchment the notes use, above the chat
-- (fourth in UI.AboveChat). The source book's cover (and its first
-- chapter's emblem) stands at its left, then the heading in book red, the
-- memory, who / where / when, and the two ink words "Open the book" (red)
-- and "Not tonight". A small brass x closes it; a right click anywhere
-- on it opens the same small menu as the floating thought. It stays 20
-- seconds; the mouse over it holds it. Drag it to move it for now.
-- =========================================================
local S = {}
R.slip = S

S.LOOK = {
    width = 380, cover = { 40, 56 }, pad = { l = 64, r = 44, t = 10, b = 10 },
    headSize = 10, lineSize = 14, whoSize = 12, wordSize = 13,
    attrSize = 10, attrAlpha = 0.75, attrGap = 6,
    hold = 20, fadeIn = 0.25, fadeOut = 0.4,
}
local L = S.LOOK

local f = CreateFrame("Button", "RetoldRecallSlip", UIParent, UI.BACKDROP)
ns.WatchFrame(f, "memory slip")
S.frame = f
f:SetSize(L.width, 90)
f:SetFrameStrata("HIGH")
f:RegisterForClicks("RightButtonUp")
f:Hide()
UI.Skin(f, "notice")

local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
shadow:SetTexture(UI.SOLID_TEX)
shadow:SetVertexColor(0, 0, 0, 0.28)
shadow:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -3)
shadow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -4)

-- the book it came from: its cover, with its first emblem on it
local cover = f:CreateTexture(nil, "ARTWORK")
cover:SetSize(L.cover[1], L.cover[2])
cover:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
local emblem = f:CreateTexture(nil, "OVERLAY")
emblem:SetSize(22, 22)
emblem:SetPoint("CENTER", cover, "CENTER", 0, 0)

local head = UI.BookText(f, "OVERLAY", "body", 12)
head:SetTextColor(1, 0.82, 0)
head:SetPoint("TOPLEFT", f, "TOPLEFT", L.pad.l, -L.pad.t)
head:SetJustifyH("LEFT")
local line = UI.BookText(f, "OVERLAY", "body", 12)
line:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -3)
line:SetWidth(L.width - L.pad.l - L.pad.r)
line:SetJustifyH("LEFT")
line:SetJustifyV("TOP")
line:SetWordWrap(true)
local who = UI.BookText(f, "OVERLAY", "body", 12)
who:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -3)
who:SetWidth(L.width - L.pad.l - L.pad.r)
who:SetJustifyH("LEFT")
who:SetWordWrap(true)
-- the book it came from: small, muted
local attr = UI.BookText(f, "OVERLAY", "body", 12)
attr:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -L.attrGap)
attr:SetWidth(L.width - L.pad.l - L.pad.r)
attr:SetJustifyH("LEFT")
attr:SetWordWrap(false)
S.head, S.line, S.who, S.attr = head, line, who, attr

local open = R.InkWord(f, L.wordSize)
local tonight = R.InkWord(f, L.wordSize)
open:SetScript("OnClick", function() R.Open() end)
tonight:SetScript("OnClick", function() R.NotTonight() end)
S.open, S.tonight = open, tonight

-- the brass close: a click closes, a right click is the menu
local close = CreateFrame("Button", nil, f)
close:SetSize(18, 18)
close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
close:RegisterForClicks("LeftButtonUp", "RightButtonUp")
close.x = UI.BookText(close, "OVERLAY", "body", 12)
close.x:SetPoint("CENTER")
close.x:SetText("x")
close.x:SetTextColor(0.72, 0.52, 0.22)
close:SetScript("OnEnter", function(self) self.x:SetTextColor(0.95, 0.75, 0.35) end)
close:SetScript("OnLeave", function(self) self.x:SetTextColor(0.72, 0.52, 0.22) end)
close:SetScript("OnClick", function(_, button)
    if button == "RightButton" then R.Menu(f) else R.Close() end
end)
S.close = close

-- a small "..." beside it: the same menu for those who do not right click
local more = CreateFrame("Button", nil, f)
more:SetSize(18, 18)
more:SetPoint("RIGHT", close, "LEFT", 0, 0)
more.x = UI.BookText(more, "OVERLAY", "body", 12)
more.x:SetPoint("CENTER", 0, 3)
more.x:SetText("...")
more.x:SetTextColor(0.72, 0.52, 0.22, 0.8)
more:SetScript("OnEnter", function(self) self.x:SetTextColor(0.95, 0.75, 0.35, 1) end)
more:SetScript("OnLeave", function(self) self.x:SetTextColor(0.72, 0.52, 0.22, 0.8) end)
more:SetScript("OnClick", function() R.Menu(f) end)
S.more = more

f:SetScript("OnClick", function(_, button)
    if button == "RightButton" then R.Menu(f) end
end)

local function Fade(name, from, to)
    local g = f:CreateAnimationGroup()
    local a = g:CreateAnimation("Alpha")
    a:SetFromAlpha(from)
    a:SetToAlpha(to)
    a:SetDuration(0.3)
    g.alpha = a
    ns.WatchAnim(g, name)
    return g
end
local fadeIn = Fade("memory slip fades in", 0, 1)
local fadeOut = Fade("memory slip fades out", 1, 0)
fadeIn:SetScript("OnFinished", function() f:SetAlpha(1) end)

-- dragged by the player: it leaves the stack above the chat for now
if UI.AboveChat then UI.AboveChat.Add(f, 4, { free = function() return S.dragged end }) end
UI.Movable(f, function()
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end
    S.dragged = true
end)

local cur, t = nil, 0

local function Finish(c)
    f:SetScript("OnUpdate", nil)
    fadeIn:Stop()
    fadeOut:Stop()
    f:Hide()
    f:SetAlpha(1)
    S.dragged = false
    cur = nil
    R.Done(c)
end

local look = {}
function look.Show(c)
    local m = c.m
    cur, t, S.dragged = c, 0, false
    R.Stage(f, m.trigger == "flight" and "FULLSCREEN_DIALOG" or "HIGH")
    -- the cover of its book, and its first emblem
    local story = ns.FindStory and ns.FindStory(m.storyId) or nil
    local art
    if story and UI.shelf and UI.shelf.SpineOf and UI.BookCover and UI.BookArt then
        local ok, spine = pcall(UI.shelf.SpineOf, story)
        local col = ok and spine and spine.color or nil
        local ok2, cv = pcall(UI.BookCover, col)
        if ok2 and cv and cv.file then art = UI.BookArt(cv.file) end
    end
    if art then
        cover:SetTexture(art)
        cover:SetVertexColor(1, 1, 1)
    else
        cover:SetTexture(UI.SOLID_TEX)
        cover:SetVertexColor(0.30, 0.20, 0.12)
    end
    local list = story and ns.StoryEmblems and ns.StoryEmblems(story) or nil
    if list and list[1] and ns.EmblemPath then
        emblem:SetTexture(ns.EmblemPath(list[1]))
        emblem:SetVertexColor(1, 1, 1)
        emblem:Show()
    else
        emblem:Hide()
    end
    if UI.BookFont then
        UI.BookFont(head, "title", L.headSize)
        UI.BookFont(line, m.quote and "italic" or "body", L.lineSize)
        UI.BookFont(who, "body", L.whoSize)
    end
    local ink, red = R.COLOR.ink, R.COLOR.red
    head:SetTextColor(red[1], red[2], red[3])
    head:SetText(tostring(m.head or ""))
    line:SetTextColor(ink[1], ink[2], ink[3])
    -- (1.4, A-Q3) a banter: the answer on its own line under the first voice
    line:SetText(ns.StripColors(tostring(m.line or "") .. (m.line2 and ("\n" .. tostring(m.line2)) or "")))
    who:SetTextColor(ink[1] + 0.12, ink[2] + 0.12, ink[3] + 0.1)
    local whoText = ns.StripColors(tostring(m.who or ""))
    if m.example then whoText = (whoText ~= "" and (whoText .. " ") or "") .. "(from the example book)" end
    who:SetText(whoText)
    local attrText = R.AttrOf(m)
    local hasAttr = attrText ~= ""
    if UI.BookFont then UI.BookFont(attr, "italic", L.attrSize) end
    attr:SetTextColor(ink[1] + 0.12, ink[2] + 0.12, ink[3] + 0.1, L.attrAlpha)
    attr:SetText(attrText)
    attr:SetShown(hasAttr)
    local hasBook = R.HasBook(m)
    open:SetShown(hasBook)
    open:SetWords("Open the book", red)
    tonight:SetWords("Not tonight", ink)
    local below = hasAttr and attr or who
    open:ClearAllPoints()
    open:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -4)
    tonight:ClearAllPoints()
    if hasBook then tonight:SetPoint("LEFT", open, "RIGHT", 16, 0) else tonight:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -4) end
    local h = L.pad.t + 12 + (line:GetStringHeight() or 16) + 3
        + ((whoText ~= "") and ((who:GetStringHeight() or 14) + 3) or 0)
        + (hasAttr and (L.attrGap + 12) or 0) + 4 + 18 + L.pad.b
    f:SetFrameStrata((m.trigger == "flight" or R.previewing) and "FULLSCREEN_DIALOG" or "HIGH")
    f:SetHeight(math.max(L.cover[2] + 24, math.ceil(h)))
    f:Show()
    if UI.AboveChat then UI.AboveChat.Layout() end
    if R.Moving() then
        f:SetAlpha(0)
        fadeIn.alpha:SetDuration(L.fadeIn)
        fadeIn:Play()
    else
        f:SetAlpha(1)
    end
    f:SetScript("OnUpdate", function(_, dt)
        if not cur then return end
        local menu = UI.menu and UI.menu.IsShown and UI.menu:IsShown()
        if R.IsOver(f) then
            R.Report("hovered")
        elseif not menu then
            t = t + (tonumber(dt) or 0)
        end
        if t >= L.hold and not cur.ended then
            local c2 = cur
            R.Report("faded")
            c2.ended = true
            look.Hide(c2, L.fadeOut)
        end
    end)
end

function look.Hide(c, secs)
    if cur ~= c then return end
    fadeIn:Stop()
    if secs and secs > 0 and R.Moving() and f:IsShown() then
        fadeOut:Stop()
        fadeOut.alpha:SetDuration(secs)
        fadeOut:SetScript("OnFinished", function() Finish(c) end)
        fadeOut:Play()
    else
        Finish(c)
    end
end
R.looks.SLIP = look
