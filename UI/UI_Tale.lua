local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The short tale's two pages (1.0.1, SHORT-TALE-DESIGN.txt and the
-- approved mockup v5): one folded parchment sheet, no cover.
-- Left: the tale, scene by scene, on a ribbon scroll. Coloured words open
-- a card at the foot of the page (what happened, what was said).
-- Right: the way map inside a scroll (the real map of the run, walking as
-- the reading goes), the reckoning so far, the spoils and who was there.
-- The reading moves only while the mouse is on a scene, or with
-- "Read along" (the author 5 Dec). Opening it marks the tale read; the reading
-- stand in the Study (UI_TaleStand.lua) keeps it, without the badge.
-- The words come from ns.BuildTale (Stories/TaleBuild.lua); the map is
-- the way map (UI_MapWindow.lua) put inside the scroll (Mp.host).
-- =========================================================
local TL = {}
UI.tale = TL
local function N(v, d) return tonumber(v) or d or 0 end

local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Tale\\"
TL.ART = ART
TL.W, TL.H = 1100, 821              -- the folio at 1x (the art's own shape)
TL.LEFT = { x = 84, y = 62, w = 410, bottom = 58, card = 138, foot = 22 }
TL.RIGHT = { x = 606, y = 50, w = 412, h = 717 }
TL.INK = { 0.18, 0.12, 0.08 }       -- #2f2014
TL.RED = "8a2a1a"                   -- headings, links, the drop capital
TL.MUTED = "6b5236"
TL.EMBER = "8e3a14"                 -- a level-up beat
TL.HOVER_SECS = 0.25                -- the mouse rests this long on a scene before the map goes there
TL.SCENE_SECS = { 8, 15 }           -- read along: each scene stays this long, by its length

local function Font(fs, kind, size) UI.BookFont(fs, kind, size) return fs end
local function Text(parent, kind, size, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Font(fs, kind, size)
    fs:SetTextColor(TL.INK[1], TL.INK[2], TL.INK[3])
    fs:SetJustifyH(justify or "LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    return fs
end
local function Tex(parent, file, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    t:SetTexture(ART .. file)
    return t
end
local function Plain(text)
    text = tostring(text or ""):gsub("|H.-|h", ""):gsub("|h", "")
    return ns.StripColors(text)
end
local function Fade(frame, delay)
    local g = frame:CreateAnimationGroup()
    local a = g:CreateAnimation("Alpha")
    a:SetFromAlpha(0)
    a:SetToAlpha(1)
    a:SetDuration(0.8)
    a:SetStartDelay(delay or 0)
    g:SetScript("OnPlay", function() frame:SetAlpha(0) end)
    g:SetScript("OnFinished", function() frame:SetAlpha(1) end)
    g.alpha = a
    return g
end

-- ---------------------------------------------------------
-- The sheet
-- ---------------------------------------------------------
local f = CreateFrame("Frame", "RetoldTale", UIParent)
f:SetSize(TL.W, TL.H)
f:SetPoint("CENTER")
f:SetFrameStrata("FULLSCREEN_DIALOG")
f:SetToplevel(true)
f:EnableMouse(true)
f:SetMovable(true)
f:SetClampedToScreen(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "RetoldTale") end
ns.WatchFrame(f, "tale")
TL.frame = f
-- 1.0.2: the tale has its own x, so the study's waits while it is open
UI.AddInsideView(function() return f:IsShown() end)
f:HookScript("OnShow", function() UI.SyncCloseButton() end)
f:HookScript("OnHide", function() UI.SyncCloseButton() end)

local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -2)
shadow:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Room\\glow.png")
shadow:SetVertexColor(0, 0, 0, 0.55)
shadow:SetPoint("TOPLEFT", -40, 20)
shadow:SetPoint("BOTTOMRIGHT", 50, -60)
local folio = Tex(f, "tale-folio.png", "BACKGROUND")
folio:SetAllPoints()

local close = CreateFrame("Button", nil, f)
close:SetSize(30, 30)
close:SetPoint("TOPRIGHT", -46, -30)
close:SetNormalTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Book\\icon-close.png")
close.tipAnchor = "ANCHOR_BOTTOMLEFT"
close:SetScript("OnClick", function() f:Hide() end)
close:SetScript("OnEnter", function(self) UI.Tooltip(self, "Close") end)
close:SetScript("OnLeave", UI.HideTooltip)

-- ---------------------------------------------------------
-- The left page: the tale on a ribbon scroll
-- ---------------------------------------------------------
local L = TL.LEFT
-- (PAD: room left of the text for the current scene's red edge, which
-- the scroll would cut off at its own edge)
local PAD = 10
local scroll = CreateFrame("ScrollFrame", nil, f)
scroll:SetPoint("TOPLEFT", L.x - PAD, -L.y)
scroll:SetSize(L.w + PAD, TL.H - L.y - L.bottom - L.card - L.foot - 8)
local body = CreateFrame("Frame", nil, scroll)
body:SetSize(L.w + PAD, 10)
scroll:SetScrollChild(body)
TL.scroll, TL.body = scroll, body

-- the ribbon: a red ribbon track, brass caps, a brass bead to drag
local rib = CreateFrame("Frame", nil, f)
rib:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 10, -8)
rib:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 10, 8)
rib:SetWidth(14)
local track = Tex(rib, "scrollbar-ribbon.png")
track:SetAllPoints()
local capUp = Tex(rib, "scrollbar-cap-up.png", "OVERLAY")
capUp:SetSize(18, 21)
capUp:SetPoint("BOTTOM", rib, "TOP", 0, -6)
local capDown = Tex(rib, "scrollbar-cap-down.png", "OVERLAY")
capDown:SetSize(18, 21)
capDown:SetPoint("TOP", rib, "BOTTOM", 0, 6)
local bead = CreateFrame("Button", nil, rib)
bead:SetSize(18, 24)
local beadTex = Tex(bead, "scrollbar-bead.png", "OVERLAY")
beadTex:SetAllPoints()
TL.rib, TL.bead = rib, bead

function TL.Range() return math.max(0, N(body:GetHeight()) - N(scroll:GetHeight())) end
function TL.PlaceBead()
    local range = TL.Range()
    rib:SetShown(range > 2)
    local h = N(rib:GetHeight()) - 24
    local v = range > 0 and N(scroll:GetVerticalScroll()) / range or 0
    bead:ClearAllPoints()
    bead:SetPoint("TOP", rib, "TOP", 0, -v * h)
end
function TL.ScrollTo(y)
    y = math.max(0, math.min(TL.Range(), y or 0))
    scroll:SetVerticalScroll(y)
    TL.PlaceBead()
end
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(_, d) TL.ScrollTo(N(scroll:GetVerticalScroll()) - d * 40) end)
bead:RegisterForDrag("LeftButton")
bead:SetScript("OnDragStart", function(self) self.dragging = true end)
bead:SetScript("OnDragStop", function(self) self.dragging = false end)
bead:SetScript("OnUpdate", function(self)
    if not self.dragging then return end
    local _, y = GetCursorPosition()
    local s = N(rib:GetEffectiveScale(), 1)
    local top, h = tonumber(rib:GetTop()), N(rib:GetHeight()) - 24
    if not (y and top) or h <= 0 then return end
    TL.ScrollTo(((top - y / s - 12) / h) * TL.Range())
end)

-- coloured words open their card
if body.SetHyperlinksEnabled then pcall(body.SetHyperlinksEnabled, body, true) end
local function LinkEnter(_, link)
    local key = tostring(link or ""):match("^rpctale:(.+)$")
    if key then
        TL.ShowCard(key)
        if TL.ShowCardTip then TL.ShowCardTip(key) end
        if TL.pop:IsShown() and TL.pop.key == key then TL.pop.fromBody = true end
    end
end
pcall(body.SetScript, body, "OnHyperlinkEnter", LinkEnter)
-- (the author 5 Dec, second look: "their info in a new tiny window like where
-- we see boss models") A click on a person of the party opens the figure
-- window (UI_FigureWindow.lua), smaller, beside the tale: their figure,
-- what the Companions book knows of them, what they won, and their page.
-- (third look) A click on the same name again closes it, and it closes
-- by itself after TL.PERSON_SECS with the mouse away from it.
TL.PERSON_SECS = 10
function TL.PersonWindow(key)
    local c = key and TL.tale and TL.tale.cards and TL.tale.cards[key]
    local st = TL.st
    if not (c and c.person and st and UI.OpenFigure) then return false end
    local p
    for _, m in ipairs(ns.StoryParty and ns.StoryParty(st) or st.participants or {}) do
        if type(m) == "table" and m.name == c.person then p = m break end
    end
    p = p or { name = c.person }
    local glance = ns.PersonGlance and ns.PersonGlance(c.person) or nil
    local about = glance and {
        head = glance.kind == "companion" and "From your Companions book" or "Met on the road",
        lines = glance.lines } or nil
    UI.OpenFigure(st, p, st.char ~= nil and p.name == st.char, false, {
        about = about, compact = true, beside = TL.frame,
        companion = glance and glance.kind == "companion" and glance.key or nil,
        onPage = function() TL.frame:Hide() end,
        onHide = function() TL.personShown, TL.personAway = nil, nil end })
    -- (after it opened: opening ran the last opener's farewell)
    TL.personShown, TL.personAway = key, 0
    return true
end
TL.OpenPerson = function(key)
    if TL.personShown == key and UI.HideFigure then UI.HideFigure() return true end
    return TL.PersonWindow(key)
end
-- (the window's own clock: TL.PERSON_SECS away from it and it goes)
TL.personClock = CreateFrame("Frame", nil, f)
TL.personClock:SetScript("OnUpdate", function(_, elapsed)
    if not TL.personShown then return end
    local w = UI.FigureFrame and UI.FigureFrame()
    if not (w and w:IsShown()) then TL.personShown = nil return end
    if w:IsMouseOver() then TL.personAway = 0 return end
    TL.personAway = (TL.personAway or 0) + (elapsed or 0)
    if TL.personAway >= TL.PERSON_SECS and UI.HideFigure then UI.HideFigure() end
end)

-- (the author 5 Dec, third look: "the info on Mushram is in a new small popup")
-- Under the mouse a person's name shows what is known of them in a small
-- slip beside the mouse; the card at the page's foot is for words, items
-- and lines said, never for a person.
TL.pop = CreateFrame("Frame", nil, UIParent, UI.BACKDROP)
TL.pop:SetFrameStrata("TOOLTIP")
TL.pop:SetClampedToScreen(true)
TL.pop:SetWidth(300)
TL.pop:EnableMouse(false)
if TL.pop.SetMouseClickEnabled then pcall(TL.pop.SetMouseClickEnabled, TL.pop, false) end
if TL.pop.SetMouseMotionEnabled then pcall(TL.pop.SetMouseMotionEnabled, TL.pop, false) end
TL.pop:Hide()
if UI.Skin then UI.Skin(TL.pop, "prompt") elseif UI.ApplyPanelLook then UI.ApplyPanelLook(TL.pop) end
ns.WatchFrame(TL.pop, "tale person slip")
TL.pop.title = Text(TL.pop, "italic", 16)
TL.pop.title:SetPoint("TOPLEFT", 14, -12)
TL.pop.title:SetWidth(272)
TL.pop.text = Text(TL.pop, "body", 13)
TL.pop.text:SetPoint("TOPLEFT", TL.pop.title, "BOTTOMLEFT", 0, -4)
TL.pop.text:SetWidth(272)
if TL.pop.text.SetSpacing then TL.pop.text:SetSpacing(2) end
TL.pop.foot = Text(TL.pop, "italic", 12)
TL.pop.foot:SetPoint("TOPLEFT", TL.pop.text, "BOTTOMLEFT", 0, -6)
TL.pop.foot:SetWidth(272)
function TL.ShowPersonSlip(key, title, lines, foot)
    local pop = TL.pop
    pop.key = key
    pop.fromBody = nil
    pop.title:SetText("|cff" .. TL.RED .. (title or "") .. "|r")
    pop.text:SetText(table.concat(lines, "\n"))
    if foot == nil then foot = "Click the name to see them." end
    pop.foot:SetText(foot ~= "" and ("|cff" .. TL.MUTED .. foot .. "|r") or "")
    local h = 12 + (pop.title:GetStringHeight() or 18) + 4 + (pop.text:GetStringHeight() or 14) + 6 + (pop.foot:GetStringHeight() or 12) + 14
    h = math.max(60, math.ceil(h))
    local w = 300
    pop:SetHeight(h)
    local x, y = 0, 0
    if GetCursorPosition then x, y = GetCursorPosition() end
    local sc = UIParent:GetEffectiveScale() or 1
    local cx, cy = (x or 0) / sc, (y or 0) / sc
    local sw = N(UIParent and UIParent:GetWidth(), 1600)
    local sh = N(UIParent and UIParent:GetHeight(), 900)
    local minL, maxR, minB, maxT = 8, sw - 8, 8, sh - 8
    if f and f:IsShown() and f.GetLeft and f:GetLeft() then
        local fs = (f.GetEffectiveScale and f:GetEffectiveScale()) or sc
        local ratio = fs / sc
        minL = math.max(minL, N(f:GetLeft()) * ratio + 8)
        maxR = math.min(maxR, N(f:GetRight()) * ratio - 8)
        minB = math.max(minB, N(f:GetBottom()) * ratio + 8)
        maxT = math.min(maxT, N(f:GetTop()) * ratio - 8)
    end
    local px = cx + 16
    if px + w > maxR then px = cx - w - 16 end
    local py = cy - 18
    if py - h < minB then py = cy + h + 14 end
    px = math.max(minL, math.min(maxR - w, px))
    py = math.max(minB + h, math.min(maxT, py))
    pop:ClearAllPoints()
    pop:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", px, py)
    pop:Show()
    pop:Raise()
end
function TL.LeavePerson(key)
    if not key or TL.pop.key == key then
        TL.pop:Hide()
        TL.pop.key = nil
        TL.pop.fromBody = nil
    end
end
pcall(body.SetScript, body, "OnHyperlinkClick", function(_, link)
    local key = tostring(link or ""):match("^rpctale:(.+)$")
    if key and not TL.OpenPerson(key) then TL.ShowCard(key) end
end)
pcall(body.SetScript, body, "OnHyperlinkLeave", function(_, link)
    local key = link and tostring(link):match("^rpctale:(.+)$") or nil
    TL.LeavePerson(key)
    UI.HideItemTip()
end)
scroll:HookScript("OnLeave", function() TL.LeavePerson() UI.HideItemTip() end)
scroll:HookScript("OnMouseWheel", function() TL.LeavePerson() UI.HideItemTip() end)

-- pools of the left page's lines and pictures
TL.fs, TL.tex = {}, {}
local function PoolFS(i, kind, size)
    local fs = TL.fs[i]
    if not fs then
        fs = Text(body, kind, size)
        TL.fs[i] = fs
    end
    Font(fs, kind, size)
    fs:SetWidth(L.w)
    fs:SetJustifyH("LEFT")
    fs:ClearAllPoints()
    fs:Show()
    return fs
end
local function PoolTex(i, file, layer)
    local t = TL.tex[i]
    if not t then
        t = body:CreateTexture(nil, layer or "ARTWORK")
        TL.tex[i] = t
    end
    t:SetTexture(ART .. file)
    t:SetVertexColor(1, 1, 1, 1)
    t:SetDrawLayer(layer or "ARTWORK")
    t:ClearAllPoints()
    t:Show()
    return t
end

-- the current scene: a soft warm wash behind it and a red line at its edge
TL.mark = body:CreateTexture(nil, "BACKGROUND")
TL.mark:SetColorTexture(0.90, 0.83, 0.69, 0.42)
TL.edge = body:CreateTexture(nil, "BORDER")
TL.edge:SetColorTexture(0.54, 0.16, 0.10, 0.9)
TL.edge:SetWidth(3)

-- 1.0.1 (the author 5 Dec: hard to see what can be read more of): each word
-- that opens a card ends in a small ink mark inside its link, a speech
-- mark when something was said, a quill otherwise (hidden if no hover data)
TL.LINK_MARK = { say = "ink-speech.png", other = "ink-quill.png", size = 13 }
function TL.HasCardData(c)
    if type(c) ~= "table" then return false end
    return c.say ~= nil or (type(c.all) == "table" and #c.all > 0)
        or (type(c.f) == "table" and #c.f > 0) or c.link ~= nil
        or (type(c.road) == "table" and #c.road > 0)
end
function TL.Marked(text, cards)
    local s = tostring(text or ""):gsub("|Hrpctale:([%w_%-]+)|h(.-)|h", function(key, inner)
        local c = cards and cards[key]
        if not c or key:find("^p_") or not TL.HasCardData(c) then
            return "|Hrpctale:" .. key .. "|h" .. inner .. "|h"
        end
        local M = TL.LINK_MARK
        local file = (c.say or (type(c.all) == "table" and #c.all > 0)) and M.say or M.other
        return "|Hrpctale:" .. key .. "|h" .. inner .. " |T" .. ART .. file .. ":" .. M.size .. ":" .. M.size .. ":0:-1|t|h"
    end)
    return (s:gsub("|t|h([^%s|])", "|t|h %1"))
end

-- (the author 5 Dec: "users can change the font and its size for the 2 pager,
-- the left side only") Options > Short tales: the left page's words a
-- size larger or smaller, in the book's type or the game's own
TL.TEXT_STEP = { SMALL = -2, NORMAL = 0, LARGE = 2, LARGER = 4 }
function TL.LeftType(kind, size)
    local k = kind
    if ns.Get("taleFont") == "GAME" and (kind == "body" or kind == "italic") then k = "journal" end
    return k, size + (TL.TEXT_STEP[ns.Get("taleText")] or 0)
end

-- The scenes, laid out from the top: TL.scenes[i] = { top, bottom }
function TL.LayLeft(tale)
    for _, x in ipairs(TL.fs) do x:Hide() end
    for _, x in ipairs(TL.tex) do x:Hide() end
    local nfs, ntex, y = 0, 0, 0
    local function Line(kind, size, text, gap, indent)
        nfs = nfs + 1
        kind, size = TL.LeftType(kind, size)
        local fs = PoolFS(nfs, kind, size)
        fs:SetWidth(L.w - (indent or 0))
        fs:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + (indent or 0), -y)
        fs:SetText(text)
        y = y + N(fs:GetStringHeight(), size) + (gap or 6)
        return fs
    end
    Line("italic", 15, "|cff" .. TL.MUTED .. tale.top .. "|r", 6)
    local names = {}
    for _, p in ipairs(tale.party) do
        local key = "p_" .. p.first:lower():gsub("%W", "")
        names[#names + 1] = (tale.cards and tale.cards[key]) and ("|Hrpctale:" .. key .. "|h" .. p.colored .. "|h") or p.colored
    end
    local cast = tale.cast or (#names > 0 and ("In this tale: " .. table.concat(names, ", ") .. ".")) or nil
    if cast then
        ntex = ntex + 1
        local rule = PoolTex(ntex, "ink-orn-flourish-long.png")
        rule:SetSize(L.w * 0.6, 12)
        rule:SetPoint("TOP", body, "TOPLEFT", PAD + L.w / 2, -y)
        y = y + 14
        Line("body", 14, cast, 6)
        ntex = ntex + 1
        local rule2 = PoolTex(ntex, "ink-orn-flourish-long.png")
        rule2:SetSize(L.w * 0.6, 12)
        rule2:SetPoint("TOP", body, "TOPLEFT", PAD + L.w / 2, -y)
        y = y + 18
    end
    TL.scenes = {}
    for i, sc in ipairs(tale.scenes) do
        local top = y
        ntex = ntex + 1
        local leaf = PoolTex(ntex, "ink-orn-leaf.png")
        leaf:SetSize(30, 18)
        leaf:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, -(y + 1))
        Line("title", 14, "|cff" .. TL.RED .. sc.head .. "|r", 4, 36)
        if (sc.text or "") ~= "" then
            local inked = (UI.book and UI.book.Inked) and UI.book.Inked(sc.text) or sc.text
            Line("body", 16, TL.Marked(inked, tale.cards), 6)
        end
        for _, b in ipairs(sc.levels or {}) do
            ntex = ntex + 1
            local star = PoolTex(ntex, "ink-star.png")
            star:SetSize(18, 18)
            star:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, -(y + 1))
            local words = "|cff" .. TL.EMBER .. b.words .. "|r"
            if b.key then words = "|Hrpctale:" .. b.key .. "|h" .. words .. "|h" end
            Line("italic", 15, words, 6, 22)
        end
        y = y + 10
        TL.scenes[i] = { top = top - 5, bottom = y - 4 }
    end
    if #tale.scenes > 0 then
        ntex = ntex + 1
        local orn = PoolTex(ntex, "ink-orn-end.png")
        orn:SetSize(26, 30)
        orn:SetPoint("TOP", body, "TOPLEFT", PAD + L.w / 2, -(y + 4))
        y = y + 40
    end
    body:SetHeight(math.max(10, y))
    TL.ScrollTo(0)
end

-- ---------------------------------------------------------
-- The card at the foot of the left page (mockup v5): what a coloured
-- word stands for, one line said, the whole exchange, a road walked
-- ---------------------------------------------------------
local cardBox = CreateFrame("Frame", nil, f)
cardBox:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", PAD, -8)
cardBox:SetSize(L.w, L.card)
TL.cardBox = cardBox
local cardRule = Tex(cardBox, "ink-orn-flourish-long.png")
cardRule:SetSize(L.w * 0.8, 12)
cardRule:SetPoint("TOP", 0, 2)
TL.cardTitle = Text(cardBox, "italic", 17)
TL.cardTitle:SetPoint("TOPLEFT", 4, -14)
TL.cardTitle:SetWidth(L.w - 8)
TL.cardText = Text(cardBox, "body", 14)
TL.cardText:SetPoint("TOPLEFT", TL.cardTitle, "BOTTOMLEFT", 0, -3)
TL.cardText:SetWidth(L.w - 8)
if TL.cardText.SetMaxLines then TL.cardText:SetMaxLines(6) end
-- (the author 5 Dec, last look: a "the whole exchange" link sat under the card
-- and did nothing; the card now shows the whole exchange itself when
-- there is one, so there is no link to follow)
TL.cardHint = Text(cardBox, "italic", 14, "CENTER")
TL.cardHint:SetPoint("CENTER", 0, 0)
TL.cardHint:SetWidth(L.w - 40)
TL.cardHint:SetText("|cff" .. TL.MUTED .. "Coloured words open more: what happened, and what was said.|r")

local foot = CreateFrame("Button", nil, f)
foot:SetSize(160, 18)
foot:SetPoint("TOPRIGHT", cardBox, "BOTTOMRIGHT", 0, -4)
foot.hl = foot:CreateTexture(nil, "BACKGROUND")
foot.hl:SetAllPoints()
foot.hl:SetTexture(UI.SOLID_TEX)
foot.hl:SetVertexColor(0.85, 0.62, 0.20, 0.14)
foot.hl:Hide()
foot.text = Text(foot, "italic", 14, "RIGHT")
foot.text:SetPoint("RIGHT", -2, 0)
foot.text:SetText("|cff" .. TL.RED .. "Read the whole tale|r")
foot.under = foot:CreateTexture(nil, "ARTWORK")
foot.under:SetTexture(UI.SOLID_TEX)
foot.under:SetVertexColor(0.72, 0.35, 0.12, 0.80)
foot.under:SetHeight(1)
foot.under:SetPoint("TOPLEFT", foot.text, "BOTTOMLEFT", 0, -1)
foot.under:SetPoint("TOPRIGHT", foot.text, "BOTTOMRIGHT", 0, -1)
foot.under:Hide()
foot:SetScript("OnEnter", function(self)
    self.text:SetText("|cffb84a18Read the whole tale|r")
    self.hl:Show()
    self.under:Show()
    if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
end)
foot:SetScript("OnLeave", function(self)
    self.text:SetText("|cff" .. TL.RED .. "Read the whole tale|r")
    self.hl:Hide()
    self.under:Hide()
    if ResetCursor then pcall(ResetCursor) end
end)
foot:SetScript("OnClick", function()
    local id = TL.id
    f:Hide()
    if id and UI.OpenStoryBook then UI.OpenStoryBook(id, true) end
end)
TL.wholeTale = foot

local function SayLine(s)
    if type(s) ~= "table" or not s.text then return nil end
    local who = s.who and (s.who:find("|c", 1, true) and s.who or ("|cff" .. TL.RED .. s.who .. "|r")) or nil
    return (who and (who .. ": ") or "") .. '"' .. s.text .. '"'
end

-- Fills the card for a word's key; full: the whole exchange
function TL.ShowCard(key, full)
    local c = TL.tale and TL.tale.cards and TL.tale.cards[key]
    if not c then return end
    -- (the author 5 Dec: a person never fills the card box; a card that names a
    -- person, as the showcase's do, is a person's even without its kind)
    local isPerson = c.kind == "person" or c.person ~= nil
    if type(c.all) == "table" and #c.all > 0 and not isPerson then full = true end
    local slip = isPerson and not full
    if not slip then TL.cardKey = key end
    local lines = {}
    local say = SayLine(c.say)
    if full then
        -- (the author 5 Dec: the whole exchange alone, in the order it was said;
        -- the sample line first unless the exchange already holds it)
        local all, has = {}, false
        for _, l in ipairs(c.all or {}) do
            all[#all + 1] = SayLine(l)
            if c.say and l.text == c.say.text then has = true end
        end
        if say and not has then lines[#lines + 1] = say end
        for _, l in ipairs(all) do lines[#lines + 1] = l end
    else
        -- (the line said comes first: what followed is told after it)
        if say then lines[#lines + 1] = say end
        for _, l in ipairs(c.f or {}) do lines[#lines + 1] = l end
    end
    -- (the author 5 Dec) a person: what the Companions book knows of them, read
    -- now (a companion's page, or only the meeting for someone met)
    local glance = slip and c.person and ns.PersonGlance and ns.PersonGlance(c.person) or nil
    if glance then
        for _, l in ipairs(glance.lines) do
            if #lines < 5 then lines[#lines + 1] = "|cff" .. TL.MUTED .. l .. "|r" end
        end
    elseif (not full) and isPerson and #lines == 0 then
        lines[#lines + 1] = "Met that night."
    end
    if type(c.road) == "table" and #c.road > 0 then
        lines[#lines + 1] = "|cff" .. TL.EMBER .. "His road with you:|r"
        -- (one short line a book: when, which book, how strong then; the
        -- whole road is on hover in the Journal, the card has six lines)
        for _, r in ipairs(c.road) do
            local book = tostring(r.book or ""):gsub("%.$", "")
            lines[#lines + 1] = "|cff" .. TL.MUTED .. (r.when or "") .. ":|r " .. book
                .. (r.lv and (" |cff" .. TL.EMBER .. "(" .. r.lv .. ")|r") or "")
        end
        if c.roadEnd and #lines < 6 then lines[#lines + 1] = "|cff" .. TL.MUTED .. c.roadEnd .. "|r" end
    end
    if slip then return TL.ShowPersonSlip(key, c.t, lines) end
    TL.cardHint:Hide()
    TL.cardTitle:SetText("|cff" .. TL.RED .. (c.t or "") .. "|r")
    TL.cardText:SetText(table.concat(lines, "\n"))
    TL.cardTitle:Show()
    TL.cardText:Show()
    if c.link then
        -- (an item's own look, as from a bag, beside the card; never the
        -- comparison with what you wear)
        UI.ItemTip(cardBox, "ANCHOR_RIGHT", c.link)
    end
end
function TL.ShowCardTip(key)
    local c = TL.tale and TL.tale.cards and TL.tale.cards[key]
    if not c then return end
    local isPerson = c.kind == "person" or c.person ~= nil
    if isPerson or not TL.HasCardData(c) then return end
    local lines = {}
    local say = SayLine(c.say)
    if say then lines[#lines + 1] = say end
    for _, l in ipairs(c.all or {}) do
        if #lines >= 4 then break end
        if not (c.say and l.text == c.say.text) then lines[#lines + 1] = SayLine(l) end
    end
    for _, l in ipairs(c.f or {}) do
        if #lines >= 4 then break end
        lines[#lines + 1] = l
    end
    if #lines == 0 and type(c.road) == "table" and c.road[1] then
        local r = c.road[1]
        lines[1] = "|cff" .. TL.MUTED .. (r.when or "") .. ":|r " .. tostring(r.book or ""):gsub("%.$", "")
    end
    if #lines == 0 then return end
    TL.ShowPersonSlip(key, c.t or "", lines, "")
end
function TL.ClearCard()
    TL.cardKey = nil
    TL.cardTitle:Hide()
    TL.cardText:Hide()
    TL.cardHint:Show()
end
cardBox:EnableMouse(true)
cardBox:SetScript("OnLeave", function() UI.HideItemTip() end)

-- ---------------------------------------------------------
-- The right page
-- ---------------------------------------------------------
local R = TL.RIGHT
local right = CreateFrame("Frame", nil, f)
right:SetPoint("TOPLEFT", R.x, -R.y)
right:SetSize(R.w, R.h)
TL.right = right

TL.emblemRim = Tex(right, "rim-small.png", "OVERLAY")
TL.emblemRim:SetSize(46, 46)
TL.emblemRim:SetPoint("TOPLEFT", 0, -2)
TL.emblem = right:CreateTexture(nil, "ARTWORK")
TL.emblem:SetSize(30, 30)
TL.emblem:SetPoint("CENTER", TL.emblemRim, "CENTER", 0, 0)
TL.title = Text(right, "title", 26)
TL.title:SetPoint("TOPLEFT", 54, -2)
-- (the author 5 Dec: the line ran into the page's curl: both wrap short of it)
TL.CURL = 80
TL.title:SetWidth(R.w - 54 - TL.CURL)
TL.TITLE_SIZES = { 26, 24, 22, 20 }
-- a line's whole width, as if it never wrapped
function TL.Unbounded(fs)
    if fs.GetUnboundedStringWidth then
        local ok, v = pcall(fs.GetUnboundedStringWidth, fs)
        if ok and tonumber(v) then return tonumber(v) end
    end
    return N(fs:GetStringWidth(), 0)
end
TL.fact = Text(right, "italic", 14)
TL.fact:SetPoint("TOPLEFT", TL.title, "BOTTOMLEFT", 0, -3)
TL.fact:SetWidth(R.w - 54 - TL.CURL)

-- "Read along" / "Pause reading", in words
TL.playLink = CreateFrame("Button", nil, right)
TL.playLink:SetSize(110, 18)
TL.playLink:SetPoint("TOPRIGHT", -30, -6)    -- (set again beside the reckoning)
TL.playLink.hl = TL.playLink:CreateTexture(nil, "BACKGROUND")
TL.playLink.hl:SetAllPoints()
TL.playLink.hl:SetTexture(UI.SOLID_TEX)
TL.playLink.hl:SetVertexColor(0.85, 0.62, 0.20, 0.14)
TL.playLink.hl:Hide()
TL.playLink.text = Text(TL.playLink, "italic", 14, "RIGHT")
TL.playLink.text:SetPoint("RIGHT", -2, 0)
TL.playLink.under = TL.playLink:CreateTexture(nil, "ARTWORK")
TL.playLink.under:SetTexture(UI.SOLID_TEX)
TL.playLink.under:SetVertexColor(0.72, 0.35, 0.12, 0.80)
TL.playLink.under:SetHeight(1)
TL.playLink.under:SetPoint("TOPLEFT", TL.playLink.text, "BOTTOMLEFT", 0, -1)
TL.playLink.under:SetPoint("TOPRIGHT", TL.playLink.text, "BOTTOMRIGHT", 0, -1)
TL.playLink.under:Hide()
TL.playLink.tipAnchor = "ANCHOR_BOTTOMLEFT"
TL.playLink:SetScript("OnEnter", function(self)
    self.text:SetText("|cffb84a18" .. (TL.playing and "Pause reading" or "Read along") .. "|r")
    self.hl:Show()
    self.under:Show()
    if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
    TL.ShowPersonSlip("playLink", TL.playing and "Pause reading" or "Read along",
        { TL.playing and "Pauses the automatic scene-by-scene walkthrough."
            or "Walks through each scene in turn while the map follows along." }, "")
end)
TL.playLink:SetScript("OnLeave", function(self)
    self.text:SetText("|cff" .. TL.RED .. (TL.playing and "Pause reading" or "Read along") .. "|r")
    self.hl:Hide()
    self.under:Hide()
    if ResetCursor then pcall(ResetCursor) end
    TL.LeavePerson("playLink")
end)

-- the map: the run's own way map, inside a scroll between two rollers
-- (the author 5 Dec: as big as the page allows)
TL.MAP = { y = 92, h = 342 }  -- (1.0.1: 30 less, for spoils look B)
local M = TL.MAP
local mapBox = CreateFrame("Frame", nil, right)
mapBox:SetPoint("TOPLEFT", 0, -M.y)
mapBox:SetSize(R.w, M.h)
TL.mapBox = mapBox
-- (the author 5 Dec, look C: "it looks pasted, the map should be inside the
-- scroll") one paper: the scroll's paper is the map's own mottled paper,
-- shaded where it rolls under the rods and at its sides; the hosted map
-- draws no paper of its own over it (UI_MapWindow.lua)
local sheet = Tex(mapBox, "scroll-paper.png", "BACKGROUND")
sheet:SetAllPoints(mapBox)
TL.mapHost = CreateFrame("Frame", nil, mapBox)
-- (the rollers' wood hides about 36 px at the top and the bottom)
TL.mapHost:SetPoint("TOPLEFT", 14, -36)
TL.mapHost:SetPoint("BOTTOMRIGHT", -14, 36)
TL.noMap = Text(mapBox, "italic", 15, "CENTER")
TL.noMap:SetPoint("CENTER")
TL.noMap:SetWidth(R.w - 80)
TL.noMap:SetText("|cff" .. TL.MUTED .. "No map was kept of this one.|r")
-- the rollers and what lies on the map stand over the map itself
local over = CreateFrame("Frame", nil, mapBox)
over:SetAllPoints()
over:SetFrameLevel(mapBox:GetFrameLevel() + 120)
TL.over = over
local rollTop = Tex(over, "scroll-roller-top.png", "OVERLAY")
rollTop:SetSize(R.w + 12, (R.w + 12) * 180 / 1082)
rollTop:SetPoint("TOP", 0, 14)
local rollBottom = Tex(over, "scroll-roller-bottom.png", "OVERLAY")
rollBottom:SetSize(R.w + 12, (R.w + 12) * 180 / 1082)
rollBottom:SetPoint("BOTTOM", 0, -14)

-- on the map: the scene's line said (speaker in their colour) and its two
-- pins (an ink mark, what, one line); they fade in as the scene opens
TL.quote = CreateFrame("Frame", nil, over)
TL.quote:SetSize(236, 56)
TL.quote:SetPoint("BOTTOMLEFT", 16, 40)
TL.quote.paper = Tex(TL.quote, "slip-long.png", "ARTWORK")
TL.quote.paper:SetAllPoints()
TL.quote.text = Text(TL.quote, "italic", 15, "CENTER")
TL.quote.text:SetPoint("TOP", 0, -9)
TL.quote.text:SetWidth(208)
TL.quote.who = Text(TL.quote, "body", 12, "CENTER")
TL.quote.who:SetPoint("TOP", TL.quote.text, "BOTTOM", 0, -1)
TL.quote.fade = Fade(TL.quote, 1.2)
ns.WatchAnim(TL.quote.fade, "tale quote")
TL.quote:Hide()

TL.pins = {}
for i = 1, 2 do
    local p = CreateFrame("Button", nil, over)
    p:SetSize(176, 50)
    p:SetPoint("TOPRIGHT", -12, -(30 + (i - 1) * 54))
    p.paper = Tex(p, "slip-short.png", "ARTWORK")
    p.paper:SetAllPoints()
    p.mark = p:CreateTexture(nil, "OVERLAY")
    p.mark:SetSize(22, 22)
    p.mark:SetPoint("LEFT", 10, 0)
    p.t = Text(p, "italic", 14)
    p.t:SetPoint("TOPLEFT", 38, -9)
    p.t:SetWidth(130)
    p.t:SetWordWrap(false)
    p.b = Text(p, "body", 12)
    p.b:SetPoint("TOPLEFT", p.t, "BOTTOMLEFT", 0, -1)
    p.b:SetWidth(130)
    p.b:SetWordWrap(false)
    p.fade = Fade(p, 0.6 + i * 1.0)
    p:SetScript("OnEnter", function(self) if self.key then TL.ShowCard(self.key) end end)
    p:SetScript("OnLeave", function(self) if self.key then TL.LeavePerson(self.key) end end)
    p:Hide()
    TL.pins[i] = p
end
ns.WatchAnim(TL.pins[1].fade, "tale pin")

function TL.ShowSlips(sc)
    local q = sc and sc.quote
    if q and q.text then
        TL.quote.text:SetText('"' .. q.text .. '"')
        TL.quote.who:SetText(q.who or "")
        TL.quote:Show()
        TL.quote.fade:Stop()
        TL.quote.fade:Play()
    else
        TL.quote:Hide()
    end
    -- (the author 5 Dec: "we have twice the pow pow pow") a note that only
    -- repeats the line on the quote slip is left out
    local function Plain(t) return tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[^%w]", ""):lower() end
    local said = q and q.text and Plain(q.text) or nil
    local notes = {}
    for _, n in ipairs(sc and sc.notes or {}) do
        local b = Plain(n.b)
        if not (said and said ~= "" and b ~= "" and (said:find(b, 1, true) or b:find(said, 1, true))) then notes[#notes + 1] = n end
    end
    for i, p in ipairs(TL.pins) do
        local n = notes[i]
        if n then
            p.mark:SetTexture(ART .. "ink-" .. (n.mark or "quill") .. ".png")
            p.t:SetText(n.t or "")
            p.b:SetText("|cff" .. TL.MUTED .. (n.b or "") .. "|r")
            p.key = n.key
            p:Show()
            p.fade:Stop()
            p.fade:Play()
        else
            p.key = nil
            p:Hide()
        end
    end
end

-- the reckoning, so far, under the map
local function Header(y, text)
    local h = Text(right, "label", 10, "CENTER")
    h:SetPoint("TOP", right, "TOP", 0, -y)
    h:SetWidth(R.w)
    h:SetText("|cff" .. TL.RED .. text .. "|r")
    return h
end
TL.ROWS = { y = M.y + M.h + 10, h = 18, colW = R.w / 2 - 8, n = 8 }
TL.rowsHead = Header(TL.ROWS.y, "~ THE RECKONING, SO FAR ~")
-- read along sits on the reckoning's line, right (the top right is the
-- page's curl)
TL.playLink:ClearAllPoints()
TL.playLink:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, -(TL.ROWS.y - 4))
TL.rows = {}
for i = 1, TL.ROWS.n do
    local r = CreateFrame("Frame", nil, right)
    r:SetSize(TL.ROWS.colW, TL.ROWS.h)
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    r:SetPoint("TOPLEFT", col * (TL.ROWS.colW + 16), -(TL.ROWS.y + 14 + row * TL.ROWS.h))
    r.glow = r:CreateTexture(nil, "BACKGROUND")
    r.glow:SetAllPoints()
    -- (the row that changed in this scene: a faint wash, not a box)
    r.glow:SetColorTexture(0.86, 0.72, 0.45, 0.28)
    r.glow:Hide()
    r.mark = r:CreateTexture(nil, "ARTWORK")
    r.mark:SetSize(16, 16)
    r.mark:SetPoint("LEFT", 2, 0)
    r.label = Text(r, "body", 12)
    r.label:SetPoint("LEFT", 22, 0)
    r.label:SetWordWrap(false)
    r.value = Text(r, "italic", 13, "RIGHT")
    r.value:SetPoint("RIGHT", -2, 0)
    r.value:SetWordWrap(false)
    -- (the author 5 Dec: "hover each one of the stats to get more info") the
    -- row tells more in the small slip under the mouse
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if not self.key then return end
        local more = TL.st and ns.tale.RowMore and ns.tale.RowMore(TL.st, self.key, TL.tale) or nil
        local own = TL.tale and TL.tale.rowMore
        if own and type(own[self.key]) == "table" then more = own[self.key] end
        if not more then return end
        TL.ShowPersonSlip("row:" .. self.key, self.label:GetText(), more, "")
    end)
    r:SetScript("OnLeave", function(self) TL.LeavePerson("row:" .. tostring(self.key)) end)
    r.leader = r:CreateTexture(nil, "ARTWORK")
    r.leader:SetColorTexture(0.63, 0.54, 0.38, 0.55)
    r.leader:SetHeight(1)
    r:Hide()
    TL.rows[i] = r
end

-- the spoils
-- (the author 5 Dec, look B, as in the mockup) The best find large, in the big
-- rim, across the page: its name in its rarity's ink, whose it is and
-- which lord it came from, and the handwritten words under them; the next
-- three side by side under it, each its name over whose; "and N more
-- finds" under them, right.
-- (the author 5 Dec in game: the names never showed. A FontString given a
-- height lower than its font's line draws nothing, so no line here has a
-- set height: only a width, one line, cut with dots.)
TL.SPOILS = { y = TL.ROWS.y + 14 + (TL.ROWS.n / 2) * TL.ROWS.h + 6, big = 54, size = 26, bigH = 58, smallH = 30 }
TL.spoilsHead = Header(TL.SPOILS.y, "~ SPOILS ~")
TL.spoils = {}
local function SpoilLine(s, kind, size, x, w)
    local fs = Text(s, kind, size)
    fs:SetWordWrap(false)
    fs:SetWidth(w)
    fs.x = x
    return fs
end
for i = 1, 4 do
    local s = CreateFrame("Button", nil, right)
    local big = i == 1
    local SP = TL.SPOILS
    local size = big and SP.big or SP.size
    if big then
        s:SetSize(R.w - 24, SP.bigH)
        s:SetPoint("TOPLEFT", 12, -(SP.y + 16))
    else
        local colW = math.floor(R.w / 3)
        s:SetSize(colW - 6, SP.smallH)
        s:SetPoint("TOPLEFT", (i - 2) * colW + 4, -(SP.y + 16 + SP.bigH + 4))
    end
    s.big = big
    -- (the author 5 Dec: the square icon showed past its ring: a round cut,
    -- the icon's own border trimmed, inside the ring's opening)
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetSize(size * 0.74, size * 0.74)
    s.icon:SetPoint("CENTER", s, "LEFT", size / 2 + 2, 0)
    s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if s.CreateMaskTexture then
        pcall(function()
            local m = s:CreateMaskTexture()
            m:SetAllPoints(s.icon)
            m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            s.icon:AddMaskTexture(m)
        end)
    end
    s.rim = Tex(s, big and "rim-large.png" or "rim-small.png", "OVERLAY")
    s.rim:SetSize(size, size)
    s.rim:SetPoint("CENTER", s.icon, "CENTER")
    local x = size + (big and 14 or 6)
    local w = s:GetWidth() - x - 2
    s.name = SpoilLine(s, "body", big and 18 or 13, x, w)
    s.name:SetPoint("TOPLEFT", s, "TOPLEFT", x, big and -2 or -1)
    s.who = SpoilLine(s, "italic", big and 14 or 11, x, w)
    s.who:SetPoint("TOPLEFT", s.name, "BOTTOMLEFT", 0, big and -1 or 0)
    if big then
        s.words = SpoilLine(s, "sign", 20, x, w)
        s.words:SetPoint("TOPLEFT", s.who, "BOTTOMLEFT", 0, 0)
        s.words:SetTextColor(0.56, 0.23, 0.08)
    end
    -- while the game looks an icon up: the item's first letter in its ink
    s.letter = Text(s, "title", big and 22 or 14, "CENTER")
    s.letter:SetPoint("CENTER", s.icon, "CENTER", 0, 0)
    s:SetScript("OnEnter", function(self)
        local it = self.item
        if not it then return end
        local extra = it.who and { it.who .. "'s" } or nil
        if it.link and UI.ItemTip(self, "ANCHOR_RIGHT", it.link, extra) then return end
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("|cff" .. (ns.QUALITY_HEX[it.q] or "ffffff") .. it.name .. "|r")
        if it.who then GameTooltip:AddLine(it.who .. "'s", 0.62, 0.62, 0.62) end
        GameTooltip:Show()
    end)
    s:SetScript("OnLeave", function() UI.HideItemTip() if GameTooltip then GameTooltip:Hide() end end)
    -- shift-click puts the item in your own chat box, as from a bag
    s:SetScript("OnClick", function(self)
        local link = self.item and self.item.link
        if link and link:find("|Hitem:", 1, true) and HandleModifiedItemClick then pcall(HandleModifiedItemClick, link) end
    end)
    s:Hide()
    TL.spoils[i] = s
end
TL.moreSpoils = CreateFrame("Button", nil, right)
-- (the author 5 Dec: on the header line it read as more Reckoning rows: now
-- under the finds, "and five more finds")
TL.moreSpoils:SetSize(200, 16)
-- (the author 5 Dec: it ran into the party's names; a little closer under the
-- three now, and the party's line a little lower)
TL.moreSpoils:SetPoint("TOPRIGHT", right, "TOPRIGHT", -6, -(TL.SPOILS.y + 16 + TL.SPOILS.bigH + 4 + TL.SPOILS.smallH))
TL.moreSpoils.text = Text(TL.moreSpoils, "italic", 12, "RIGHT")
TL.moreSpoils.text:SetPoint("TOPRIGHT")
TL.moreSpoils.text:SetWidth(200)
TL.moreSpoils.text:SetWordWrap(false)
TL.moreSpoils:SetScript("OnEnter", function(self)
    local rest = TL.tale and TL.tale.restSpoils
    if not (rest and #rest > 0 and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("The rest of the spoils")
    local most = ns.tale.SPOILS_LIST
    for i = 1, math.min(#rest, most) do
        local it = rest[i]
        GameTooltip:AddDoubleLine("|cff" .. (ns.QUALITY_HEX[it.q] or "ffffff") .. it.name .. "|r", it.who or "", 1, 1, 1, 0.62, 0.62, 0.62)
    end
    if #rest > most then GameTooltip:AddLine(ns.tale.More(#rest - most), 0.62, 0.62, 0.62) end
    GameTooltip:Show()
end)
TL.moreSpoils:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

-- who was there: a dot in their class colour and their name; and what is
-- remembered from before
TL.PARTY_SIZES = { 19, 17, 15, 13 }
-- (the party's names and the line under them stand at fixed heights, the
-- same in every scene)
TL.PARTY_Y, TL.BEFORE_TOP = 36, 32
TL.partyRow = CreateFrame("Frame", nil, right)
TL.partyRow:SetSize(R.w, 24)
TL.partyRow:SetPoint("BOTTOM", right, "BOTTOM", 0, TL.PARTY_Y)
TL.people = {}
TL.before = Text(right, "body", 12, "CENTER")
TL.before:SetPoint("TOP", right, "BOTTOM", 0, TL.BEFORE_TOP)
TL.before:SetWidth(R.w - 30)

local function Person(i)
    local p = TL.people[i]
    if p then return p end
    p = CreateFrame("Button", nil, TL.partyRow)
    p:SetHeight(24)
    p.hl = p:CreateTexture(nil, "BACKGROUND")
    p.hl:SetAllPoints()
    p.hl:SetTexture(UI.SOLID_TEX)
    p.hl:SetVertexColor(0.85, 0.62, 0.20, 0.14)
    p.hl:Hide()
    p.dot = p:CreateTexture(nil, "ARTWORK")
    p.dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    p.dot:SetSize(11, 11)
    p.dot:SetPoint("LEFT", 0, 0)
    p.name = Text(p, "italic", 19)
    p.name:SetPoint("LEFT", 15, 1)
    p.name:SetWordWrap(false)
    p.under = p:CreateTexture(nil, "ARTWORK")
    p.under:SetTexture(UI.SOLID_TEX)
    p.under:SetVertexColor(0.72, 0.35, 0.12, 0.78)
    p.under:SetHeight(1)
    p.under:SetPoint("TOPLEFT", p.name, "BOTTOMLEFT", 0, -1)
    p.under:SetPoint("TOPRIGHT", p.name, "BOTTOMRIGHT", 0, -1)
    p.under:Hide()
    p:SetScript("OnEnter", function(self)
        self.hl:Show()
        self.under:Show()
        if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
        if self.key then TL.ShowCard(self.key) end
    end)
    p:SetScript("OnLeave", function(self)
        self.hl:Hide()
        self.under:Hide()
        if ResetCursor then pcall(ResetCursor) end
        if self.key then TL.LeavePerson(self.key) end
    end)
    p:SetScript("OnClick", function(self) if self.key then TL.OpenPerson(self.key) end end)
    TL.people[i] = p
    return p
end

local INK = ns.QUALITY_INK
function TL.LaySpoils(tale)
    for i, s in ipairs(TL.spoils) do
        local it = tale.spoils[i]
        if it then
            local ink = INK[it.q] or INK[1]
            s.icon:SetTexture(it.icon or (ART .. "ink-wash.png"))
            -- (the author 5 Dec: the ring in the item's rarity colour; plain and
            -- poor items keep the brass)
            local hex = (tonumber(it.q) or 1) >= 2 and ns.QUALITY_HEX[it.q] or nil
            if s.rim.SetDesaturated then s.rim:SetDesaturated(hex ~= nil) end
            if hex then
                s.rim:SetVertexColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255)
            else
                s.rim:SetVertexColor(1, 1, 1)
            end
            -- (1.0.4: never an icon with no title: the recorded name stands in)
            local title = tostring(it.name or "")
            if title == "" or title == "?" then title = "A find from the road" end
            it.name = title
            s.letter:SetText(it.icon and "" or ("|cff" .. ink .. (title:match("%a") or "?"):upper() .. "|r"))
            -- (a small one is one line: its name, then whose)
            s.name:SetText("|cff" .. ink .. title .. "|r")
            -- (whose it is; the big one also which lord it came from)
            local who = it.who
            if s.big and who then
                who = who .. "'s" .. ((it.source or "") ~= "" and (", " .. it.source) or "")
            end
            s.who:SetText(who and ("|cff" .. TL.MUTED .. who .. "|r") or "")
            if s.words then s.words:SetText(tale.findWords or "") end
            s.item = it
            s:Show()
        else
            s.item = nil
            s:Hide()
        end
    end
    TL.spoilsHead:SetText("|cff" .. TL.RED .. "~ " .. (tale.spoilsHead or "Spoils"):upper() .. " ~|r")
    TL.spoilsHead:SetShown(#tale.spoils > 0)
    TL.moreSpoils.text:SetText((tale.moreText or "") ~= "" and ("|cff" .. TL.MUTED .. tale.moreText .. "|r") or "")
    TL.moreSpoils:SetShown((tale.moreSpoils or 0) > 0)
end

local MARK = { time = "ink-time.png", crown = "ink-crown.png", flag = "ink-flag.png", death = "ink-death.png",
    down = "ink-down.png", up = "ink-up.png", quill = "ink-quill.png",
    fight = "ink-fight.png", close = "ink-death.png", said = "ink-speech.png", back = "ink-bond.png",
    roads = "ink-people.png", foes = "ink-down.png", new = "ink-door.png", finds = "ink-loot.png" }

-- The reckoning as it stands after scene i: lords fallen so far, who has
-- grown so far, the hour; the rows that changed in this scene glow
function TL.SoFar(i)
    local tale = TL.tale
    local out = {}
    if not tale then return out end
    local last = i >= #tale.scenes
    local T = TL.times and TL.times[i] or 0
    local sc = tale.scenes[i] or {}
    for _, row in ipairs(tale.rows) do
        local v = row.value
        if not last and row.key == "time" and TL.st then
            v = ns.tale.HourAt(TL.st.startDate, T) or v
        elseif not last and row.key == "crown" and TL.way then
            local fell, all = 0, 0
            for _, tab in ipairs(TL.way.tabs or {}) do
                for _, m in ipairs(tab.medals or {}) do
                    all = all + 1
                    if m.killed and (tonumber(m.t) or 0) <= T + 1 then fell = fell + 1 end
                end
            end
            if all > 0 then v = ns.tale.Count(fell) .. " of " .. ns.tale.Count(all) end
        elseif not last and row.key == "up" then
            local who = {}
            for k = 1, i do
                for _, b in ipairs(tale.scenes[k].levels or {}) do who[#who + 1] = ns.StripRealm(tostring(b.who or "")):match("^(%S+)") end
            end
            v = #who > 0 and table.concat(who, ", ") or "-"
        end
        if type(sc.sofar) == "table" and sc.sofar[row.key] then v = sc.sofar[row.key] end
        out[#out + 1] = { key = row.key, label = row.label, value = v }
    end
    return out
end

function TL.LayRows(i)
    local now = TL.SoFar(i)
    local before = i > 1 and TL.SoFar(i - 1) or {}
    local was = {}
    for _, r in ipairs(before) do was[r.key] = r.value end
    for k, r in ipairs(TL.rows) do
        local row = now[k]
        if row then
            r.key = row.key
            r.mark:SetTexture(ART .. (MARK[row.key] or "ink-quill.png"))
            r.label:SetText(row.label)
            -- (the author 5 Dec: the wash behind the rows that changed looked like
            -- a fault; a value that changed in this scene is written in
            -- the ember ink instead)
            local changed = i > 1 and was[row.key] ~= nil and was[row.key] ~= row.value
            r.value:SetText("|cff" .. (changed and TL.EMBER or TL.MUTED) .. row.value .. "|r")
            local lw = N(r.label:GetStringWidth(), 60)
            local vw = N(r.value:GetStringWidth(), 40)
            -- (a long value never runs over its label: smaller, then cut)
            Font(r.value, "italic", 13)
            if 22 + lw + vw + 8 > TL.ROWS.colW then
                Font(r.value, "italic", 11)
                vw = N(r.value:GetStringWidth(), 40)
            end
            r.value:SetWidth(math.max(20, math.min(vw + 2, TL.ROWS.colW - 22 - lw - 8)))
            r.leader:ClearAllPoints()
            r.leader:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 22 + lw + 4, 5)
            r.leader:SetWidth(math.max(4, TL.ROWS.colW - 22 - lw - vw - 10))
            r.glow:Hide()
            r:Show()
        else
            r:Hide()
        end
    end
end

function TL.LayRight(tale, st)
    -- (the author 5 Dec: every name, every screen) the title on one line, a
    -- little smaller if it must; a long one on two lines at the smallest
    -- size, and then the line under it keeps to one line; never into the map
    local tw = R.w - 54 - TL.CURL
    local one = false
    if TL.title.SetMaxLines then TL.title:SetMaxLines(2) end
    for _, size in ipairs(TL.TITLE_SIZES) do
        Font(TL.title, "title", size)
        TL.title:SetText(tale.title)
        if TL.Unbounded(TL.title) <= tw then one = true break end
    end
    if TL.fact.SetMaxLines then TL.fact:SetMaxLines(one and 2 or 1) end
    TL.fact:SetText("|cff" .. TL.MUTED .. tale.fact .. "|r")
    local icon = ns.GetAdventureIcon and ns.GetAdventureIcon(st)
    TL.emblem:SetTexture(icon)
    TL.emblem:SetShown(icon ~= nil)
    TL.LaySpoils(tale)
    -- who was there, centred
    for _, p in ipairs(TL.people) do p:Hide() end
    -- (the author 5 Dec: long names on any screen) the names a little smaller
    -- until they fit on the line; at the smallest, each keeps its share
    -- and a name too long for it is cut with dots
    local total, list = 0, {}
    local size, gap = TL.PARTY_SIZES[1], 14
    for _, sz in ipairs(TL.PARTY_SIZES) do
        size = sz
        local sum = 0
        for i, who in ipairs(tale.party) do
            local p = Person(i)
            Font(p.name, "italic", sz)
            p.name:SetWidth(0)
            p.name:SetText(who.first)
            sum = sum + 15 + TL.Unbounded(p.name) + gap
        end
        if sum - gap <= R.w then break end
        gap = 10
    end
    -- (a short name keeps its width; the longest are cut to a shared cap)
    local widths, room = {}, R.w - #tale.party * (15 + gap) + gap
    for i, who in ipairs(tale.party) do
        local p = Person(i)
        Font(p.name, "italic", size)
        p.name:SetWidth(0)
        p.name:SetText(who.first)
        widths[i] = TL.Unbounded(p.name)
    end
    local cap = math.huge
    local sum = 0
    for _, w in ipairs(widths) do sum = sum + w end
    if sum > room then
        local sorted = {}
        for i, w in ipairs(widths) do sorted[i] = w end
        table.sort(sorted)
        local used, left = 0, #sorted
        for _, w in ipairs(sorted) do
            if used + w * left <= room then used, left = used + w, left - 1
            else cap = math.max(20, (room - used) / left) break end
        end
    end
    for i, who in ipairs(tale.party) do
        local p = Person(i)
        Font(p.name, "italic", size)
        p.name:SetWidth(0)
        p.name:SetText(who.ink and ("|cff" .. who.ink .. who.first .. "|r") or who.first)
        local nw = widths[i]
        if nw > cap then
            nw = cap
            p.name:SetWidth(nw)
        end
        local c = ns.CLASS_COLORS and ns.CLASS_COLORS[ns.ClassToken and ns.ClassToken(who.class) or ""]
        local r, g, b = 0.5, 0.4, 0.3
        if c then r, g, b = tonumber(c:sub(1, 2), 16) / 255, tonumber(c:sub(3, 4), 16) / 255, tonumber(c:sub(5, 6), 16) / 255 end
        p.dot:SetVertexColor(r, g, b, 1)
        p.key = "p_" .. who.first:lower():gsub("%W", "")
        local w = 15 + nw
        p:SetWidth(w)
        p.hl:Hide()
        p.under:Hide()
        total = total + w + gap
        list[#list + 1] = p
        p:Show()
    end
    local x = math.max(0, (R.w - total + gap) / 2)
    for _, p in ipairs(list) do
        p:ClearAllPoints()
        p:SetPoint("LEFT", TL.partyRow, "LEFT", x, 0)
        x = x + p:GetWidth() + gap
    end
end

-- ---------------------------------------------------------
-- The map follows the reading: scene i stands at the farthest boss its
-- words name, else at its share of the run (never past a boss not named)
-- ---------------------------------------------------------
function TL.SceneTimes(way, scenes)
    local dur = (way and way.dur) or 0
    local out, last = {}, 0
    for i, sc in ipairs(scenes) do
        local T
        local named = TL.Mp and TL.Mp.ReadT and way and TL.Mp.ReadT(way, Plain(sc.head .. " " .. (sc.text or ""))) or 0
        local share = dur * i / math.max(1, #scenes)
        T = named > 0 and named or share
        -- (never into a boss its words do not name)
        for _, tab in ipairs((way and way.tabs) or {}) do
            for _, m in ipairs(tab.medals or {}) do
                local t = tonumber(m.t) or 0
                if named == 0 and t > last and t - 1 < T then T = math.max(last, t - 1) end
            end
        end
        T = math.max(T, last)
        -- (the author 5 Dec: a short or cut-short telling still shows the whole
        -- road: the last scene walks on to the run's end, through what the
        -- words skipped)
        if i == #scenes and dur > 0 then T = dur end
        out[i] = T
        last = T
    end
    return out
end

-- Which small marks the tale's map keeps (Mp.KeepInBook)
function TL.KeepMark(m)
    if m.kind == "death" then return true end
    return m.kind == "loot" and m.words ~= nil and TL.spoilNames ~= nil and TL.spoilNames[m.words] == true
end

-- The map walks to scene i (the way map's own walk, as beside the book)
function TL.MoveMap(i, now)
    local Mp, way = TL.Mp, TL.way
    if not (Mp and way and Mp.host == TL.mapHost and Mp.GlideTo) then return end
    local T = TL.times[i] or 0
    local sc = TL.tale.scenes[i]
    Mp.upTo = math.max(Mp.upTo or 0, T)
    if Mp.Tabs then Mp.Tabs() end
    if Mp.Places then Mp.Places() end
    T = TL.DrawnT(way, T)
    local named = Mp.Named and Mp.Named(way, Plain((sc.head or "") .. " " .. (sc.text or ""))) or nil
    -- (the author 5 Dec, second look: "it jumped there with no animation" and
    -- "still too fast". The map goes to the scene the mouse is on, but
    -- always walks there from where it stands, forward or back, through
    -- the floors between, at an unhurried pace (Mp.TravelSecs). It still
    -- never walks the road by itself.)
    -- (the author 5 Dec, third look: walking back looked as if the road rubbed
    -- itself out. Back to an earlier scene the map is at its start at
    -- once; it only walks on to a later one.)
    local back = (Mp.T or 0) > T + 0.01
    pcall(Mp.GlideTo, T, named, (now or back) and 0.01 or Mp.TravelSecs(T), true, not (now or back))
end

-- (the author 5 Dec: "some areas we can't see the map") A moment on a plain
-- sheet (a continent with no drawing) shows nothing in the scroll: the
-- map stays on the last drawn sheet before it, else the next one
function TL.DrawnT(way, T)
    local Mp = TL.Mp
    return Mp and Mp.DrawnT and Mp.DrawnT(way, T) or T
end

-- 1.0.1 (the author 5 Dec: a dungeon's tale is about the dungeon): on opening,
-- the map shows the dungeon's own sheet at its door, even when the run
-- began outside. Returns the moment, or nil (no dungeon sheet).
function TL.DoorT(way)
    for _, tab in ipairs((way and way.tabs) or {}) do
        if tab.kind == "floor" or tab.kind == "sketch" then
            local t
            for _, m in ipairs(tab.marks or {}) do
                if m.kind == "door" then t = math.min(t or m.t, tonumber(m.t) or 0) end
            end
            for _, m in ipairs(tab.medals or {}) do t = math.min(t or m.t, (tonumber(m.t) or 1) - 1) end
            if t then return math.max(0, t) end
        end
    end
    return nil
end
function TL.OpenOnDungeon()
    local Mp, way = TL.Mp, TL.way
    local T = TL.DoorT(way)
    if not (T and Mp and Mp.host == TL.mapHost and Mp.GlideTo) then return false end
    Mp.upTo = math.max(Mp.upTo or 0, T)
    if Mp.Tabs then Mp.Tabs() end
    pcall(Mp.GlideTo, T, nil, 0.01, true)
    return true
end

-- ---------------------------------------------------------
-- Reading: the mouse on a scene, or read along
-- ---------------------------------------------------------
function TL.Show(i, now)
    local sc = TL.scenes and TL.scenes[i]
    if not sc then return end
    local changed = TL.at ~= i
    TL.at = i
    TL.mark:ClearAllPoints()
    TL.mark:SetPoint("TOPLEFT", body, "TOPLEFT", PAD - 8, -sc.top)
    TL.mark:SetPoint("BOTTOMRIGHT", body, "TOPRIGHT", 4, -sc.bottom)
    TL.mark:Show()
    TL.edge:ClearAllPoints()
    TL.edge:SetPoint("TOPLEFT", body, "TOPLEFT", PAD - 8, -sc.top)
    TL.edge:SetPoint("BOTTOMLEFT", body, "TOPLEFT", PAD - 8, -sc.bottom)
    TL.edge:Show()
    -- keep it in view while reading along
    if TL.playing then
        local view, at = N(scroll:GetHeight()), N(scroll:GetVerticalScroll())
        if sc.top < at or sc.bottom > at + view then TL.ScrollTo(sc.top - 10) end
    end
    if not changed and not now then return end
    TL.MoveMap(i, now)
    TL.ShowSlips(TL.tale and TL.tale.scenes[i])
    TL.LayRows(i)
    local before = TL.tale and TL.tale.scenes[i] and TL.tale.scenes[i].before
    TL.before:SetText(before and ("|cff" .. TL.MUTED .. "Remembered from before:|r |cff" .. TL.MUTED .. before .. "|r") or "")
    -- (the author 5 Dec: the names jumped between scenes as this line grew to two
    -- lines and back: the names stay put and the line hangs under them)
end

function TL.SceneSecs(i)
    local sc = TL.tale and TL.tale.scenes[i]
    local words = sc and select(2, Plain(sc.text or ""):gsub("%S+", "")) or 0
    return math.max(TL.SCENE_SECS[1], math.min(TL.SCENE_SECS[2], 4 + words * 0.12))
end

function TL.Play(on)
    TL.playing = on and true or false
    TL.playLink.text:SetText("|cff" .. TL.RED .. (TL.playing and "Pause reading" or "Read along") .. "|r")
    TL.left = TL.SceneSecs(TL.at or 1)
end
TL.playLink:SetScript("OnClick", function()
    if TL.playing then TL.Play(false) return end
    if TL.tale and (TL.at or 1) >= #TL.tale.scenes then TL.Show(1) end
    TL.Play(true)
end)

-- the scene under the mouse, or nil
function TL.SceneAtCursor()
    if not body:IsMouseOver() then return nil end
    local _, y = GetCursorPosition()
    local s = N(body:GetEffectiveScale(), 1)
    local top = tonumber(body:GetTop())
    if not (y and top) then return nil end
    local at = top - y / s
    for i, sc in ipairs(TL.scenes or {}) do
        if at >= sc.top and at <= sc.bottom then return i end
    end
    return nil
end

f:SetScript("OnUpdate", function(_, dt)
    if TL.pop:IsShown() and TL.pop.fromBody and not scroll:IsMouseOver() then TL.LeavePerson() end
    if not TL.tale then return end
    dt = dt or 0
    -- (the author: the map moves only while you read: the mouse resting on a
    -- scene takes it there, and stops a read-along)
    local i = TL.SceneAtCursor()
    if i and i ~= TL.at then
        if TL.hoverAt ~= i then TL.hoverAt, TL.hoverT = i, 0 end
        TL.hoverT = (TL.hoverT or 0) + dt
        if TL.hoverT >= TL.HOVER_SECS then
            if TL.playing then TL.Play(false) end
            TL.Show(i)
        end
        return
    end
    TL.hoverAt = nil
    if not TL.playing then return end
    TL.left = (TL.left or 0) - dt
    if TL.left > 0 then return end
    local nxt = TL.at and (TL.at + 1) or 1
    if nxt > #TL.tale.scenes then TL.Play(false) return end
    TL.Show(nxt)
    TL.left = TL.SceneSecs(nxt)
end)

-- ---------------------------------------------------------
-- Opening
-- ---------------------------------------------------------
function TL.Fit()
    local sh = N(UIParent and UIParent:GetHeight(), 900)
    local sw = N(UIParent and UIParent:GetWidth(), 1600)
    local scale = math.min(1, (sh * 0.92) / TL.H, (sw * 0.95) / TL.W)
    f:SetScale(math.max(0.5, scale))
end

-- The run's own map, inside the scroll
function TL.OpenMap(st)
    TL.Mp, TL.way = UI.wayMap, nil
    local run = ns.StoryMapRun and ns.StoryMapRun(st)
    local Mp = TL.Mp
    if Mp then Mp.KeepInBook = TL.KeepMark end
    if run and Mp and UI.OpenWay then
        local ok = pcall(UI.OpenWay, run, { story = st, host = TL.mapHost, still = true, readText = "", readT = 0.001 })
        if ok and Mp.host == TL.mapHost and Mp.way and #(Mp.way.tabs or {}) > 0 then TL.way = Mp.way end
    end
    TL.noMap:SetShown(TL.way == nil)
    if not TL.way and Mp and Mp.host == TL.mapHost and UI.CloseWay then UI.CloseWay() end
end

-- Opens the two pages of a book's tale; false when it has none
function UI.OpenTale(storyId)
    if UI.HideTooltip then UI.HideTooltip() end
    if UI.HideItemTip then UI.HideItemTip() end
    local st = ns.FindStory(storyId)
    local tale = st and ns.BuildTale(st)
    if not tale or #tale.scenes == 0 then return false end
    TL.id, TL.tale, TL.st = st.id, tale, st
    -- (the author 5 Dec: "the map didn't show where loot was got") the map marks
    -- where the spoils on this page were found, and the falls; no other drop
    TL.spoilNames = {}
    for _, it in ipairs(tale.spoils or {}) do if it.name then TL.spoilNames[it.name] = true end end
    TL.at = nil
    TL.Fit()
    f:Show()
    f:Raise()
    TL.LayLeft(tale)
    TL.LayRight(tale, st)
    TL.ClearCard()
    TL.OpenMap(st)
    TL.times = TL.SceneTimes(TL.way, tale.scenes)
    TL.Play(false)
    TL.Show(1, true)
    -- (the first scene stays marked for reading; the map waits at the door)
    if TL.OpenOnDungeon() then TL.at = nil end
    ns.MarkTaleRead(st.id)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("tale shown", tale.from) end
    ns.Debug("ui", string.format("tale %s: %d scenes from the %s, map %s", tostring(st.id), #tale.scenes, tale.from,
        TL.way and (#TL.way.tabs .. " sheets") or "none"))
    return true
end

f:HookScript("OnHide", function()
    if TL.personShown and UI.HideFigure then UI.HideFigure() end
    TL.pop:Hide()
    UI.HideItemTip()
    if TL.Mp and TL.Mp.KeepInBook == TL.KeepMark then TL.Mp.KeepInBook = nil end
    TL.playing = false
    if GameTooltip then GameTooltip:Hide() end
    local Mp = TL.Mp
    if Mp and Mp.host == TL.mapHost and UI.CloseWay then UI.CloseWay() end
end)
-- an icon the game had to look up: the open pages draw their spoils again
ns.Listen("itemLoaded", function()
    if f:IsShown() and TL.id then
        local st = ns.FindStory(TL.id)
        local tale = st and ns.BuildTale(st)
        if tale then TL.tale.spoils, TL.tale.restSpoils = tale.spoils, tale.restSpoils TL.LaySpoils(TL.tale) end
    end
end)

-- Options > Short tales changed the left page's type: the open tale is
-- laid again
function UI.RelayTale()
    if f:IsShown() and TL.id then UI.OpenTale(TL.id) end
end
