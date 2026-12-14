local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The short tale's desk (1.1.0, the two-page overhaul; approved mockup
-- mockups/two-pager.html): the window, its tabs, what is shown (the two
-- pages on their desk, or one field note), opening and closing.
--   UI_TaleDesk.lua      this file: the desk, the tabs, the field note,
--                        the small slips and the person window, opening
--   UI_TaleStory.lua     Page 1, the tale, and the reading
--   UI_TaleLedger.lua    Page 2, the keepsakes (the way of it, the lords,
--                        the company, the spoils)
--   UI_TaleSideScroll.lua the drawer: the map scroll and the companion
--   UI_TaleWiring.lua    what one page does when the other is touched
-- The pieces talk through TL.On(name, fn) / TL.Fire(name, ...):
--   "opened"   (tale, st)  the pages are laid, the reading is at the start
--   "scene"    (i, now)    the reading is at scene i
--   "closed"               the desk was put away
--   "ribbon:enter" / "ribbon:leave" / "ribbon:click" (beat, index)
--   "pin:enter" / "pin:leave" (pin)         a mark on the drawer's map
--   "level:click" (first)                   a star beside a name or a stamp
-- (what crosses a page is wired in UI_TaleWiring.lua.)
-- The words come from ns.BuildTale (Stories/TaleBuild.lua); the map is
-- the way map (UI_MapWindow.lua) put inside the drawer's scroll.
-- Opening it marks the tale read; the reading stand in the Study
-- (UI_TaleStand.lua) keeps it, without the badge.
-- =========================================================
local TL = {}
UI.tale = TL
local function N(v, d) return tonumber(v) or d or 0 end
TL.N = N

local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Tale\\"
TL.ART = ART
TL.W, TL.H = 1100, 821              -- the folio at 1x (the art's own shape)
TL.DESK_W = 1480                    -- the desk: the folio and the drawer beside it
TL.CLAMP = 0.92                     -- never wider than this share of the screen
-- (1.1.0: the drawer starts 16 px inside the folio's right edge, which is
-- only shadow, so the gap between the pages and the scroll is 28 px tighter)
TL.DRAWER = { x = TL.W - 16 }
TL.DRAWER.w = TL.DESK_W - TL.DRAWER.x - 12
TL.LEFT = { x = 84, y = 62, w = 410, bottom = 58, card = 138, foot = 22 }
TL.RIGHT = { x = 606, y = 52, w = 412, h = 709 }
TL.INK = { 0.18, 0.12, 0.08 }       -- #2f2014
TL.RED = "8a2a1a"                   -- headings, links, the drop capital
TL.MUTED = "6b5236"
TL.EMBER = ns.tale.EMBER or "8e3a14" -- a level-up beat (Stories/TaleLevels.lua)
TL.HOVER_SECS = 0.25                -- the mouse rests this long on a scene before the map goes there
TL.SCENE_SECS = { 8, 15 }           -- read along: each scene stays this long, by its length

-- (the book's faces may be refused while the game loads, and are right only
-- when asked again: every word's face is remembered here and TL.Refont()
-- asks for them all again on each open)
local fonted = setmetatable({}, { __mode = "k" })
function TL.Font(fs, kind, size)
    UI.BookFont(fs, kind, size)
    if fs then
        fs.taleKind, fs.taleSize = kind, size
        fonted[fs] = true
    end
    return fs
end
local Font = TL.Font
function TL.Refont()
    for fs in pairs(fonted) do
        if fs.taleKind then UI.BookFont(fs, fs.taleKind, fs.taleSize) end
    end
end
function TL.Text(parent, kind, size, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Font(fs, kind, size)
    fs:SetTextColor(TL.INK[1], TL.INK[2], TL.INK[3])
    fs:SetJustifyH(justify or "LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    return fs
end
local Text = TL.Text
function TL.Tex(parent, file, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    t:SetTexture(ART .. file)
    return t
end
local Tex = TL.Tex
function TL.Plain(text)
    text = tostring(text or ""):gsub("|H.-|h", ""):gsub("|h", "")
    return ns.StripColors(text)
end
function TL.Fade(frame, delay)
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
-- a line's whole width, as if it never wrapped
function TL.Unbounded(fs)
    if fs.GetUnboundedStringWidth then
        local ok, v = pcall(fs.GetUnboundedStringWidth, fs)
        if ok and tonumber(v) then return tonumber(v) end
    end
    return N(fs:GetStringWidth(), 0)
end
-- a link in words: red, underlined and lit under the mouse
function TL.WordLink(parent, w, h, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.hl = b:CreateTexture(nil, "BACKGROUND")
    b.hl:SetAllPoints()
    b.hl:SetTexture(UI.SOLID_TEX)
    b.hl:SetVertexColor(0.85, 0.62, 0.20, 0.14)
    b.hl:Hide()
    b.text = Text(b, "italic", 14, "RIGHT")
    b.text:SetPoint("RIGHT", -2, 0)
    b.under = b:CreateTexture(nil, "ARTWORK")
    b.under:SetTexture(UI.SOLID_TEX)
    b.under:SetVertexColor(0.72, 0.35, 0.12, 0.80)
    b.under:SetHeight(1)
    b.under:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -1)
    b.under:SetPoint("TOPRIGHT", b.text, "BOTTOMRIGHT", 0, -1)
    b.under:Hide()
    function b.SetLabel(label, hot)
        b.label = label
        b.text:SetText("|cff" .. (hot and "b84a18" or TL.RED) .. label .. "|r")
    end
    b.SetLabel(text)
    b:SetScript("OnEnter", function(self)
        self.SetLabel(self.label, true)
        self.hl:Show()
        self.under:Show()
        if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
        if self.onEnter then self.onEnter(self) end
    end)
    b:SetScript("OnLeave", function(self)
        self.SetLabel(self.label)
        self.hl:Hide()
        self.under:Hide()
        if ResetCursor then pcall(ResetCursor) end
        if self.onLeave then self.onLeave(self) end
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-- the pieces talk through names
local hooks = {}
function TL.On(name, fn)
    hooks[name] = hooks[name] or {}
    table.insert(hooks[name], fn)
end
function TL.Fire(name, ...)
    for _, fn in ipairs(hooks[name] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok and ns.Debug then ns.Debug("ui", "tale hook " .. name .. ": " .. tostring(err)) end
    end
end

-- ---------------------------------------------------------
-- The desk
-- ---------------------------------------------------------
local f = CreateFrame("Frame", "RetoldTale", UIParent)
f:SetSize(TL.DESK_W, TL.H)
f:SetPoint("CENTER")
f:SetFrameStrata("FULLSCREEN_DIALOG")
f:SetToplevel(true)
f:EnableMouse(true)
f:SetMovable(true)
f:SetClampedToScreen(true)
if f.SetClampRectInsets then f:SetClampRectInsets(0, 0, 24, 0) end   -- (TL.HEAD: the tabs' head stays on screen)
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

-- what each layout shows: TL.Part("folio" | "note", frame or texture)
local parts = { folio = {}, note = {} }
function TL.Part(layout, obj) table.insert(parts[layout], obj) return obj end
function TL.SetLayout(layout)
    TL.layout = layout
    for name, list in pairs(parts) do
        for _, o in ipairs(list) do
            if name == layout then o:Show() else o:Hide() end
        end
    end
    TL.Fire("layout", layout)
end

local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -2)
shadow:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Room\\glow.png")
shadow:SetVertexColor(0, 0, 0, 0.55)
shadow:SetPoint("TOPLEFT", -40, 20)
shadow:SetPoint("BOTTOMRIGHT", 50, -60)
-- the study behind the desk: the painting at its own shape and full height,
-- its right edge on the desk's right edge (the bookcase and the window's dark
-- hole lie under the folio, the fireplace in the drawer column), by day and
-- by night as the room is lit. It reaches TL.HEAD above the frame, so the
-- book's tabs stand on it.
TL.HEAD = 24
do
    local s = (TL.H + TL.HEAD) / 1024
    local u0 = 1 - (TL.DESK_W / s) / 2048
    TL.BACK = { s = s, u0 = u0, coords = { u0, 1, 0, 1 } }
    -- (where the painting's firebox, {1597..1802, 625..870}, lands on the
    -- desk, in desk px from the frame's top left)
    TL.FIREBOX = {
        x0 = (1597 - u0 * 2048) * s, x1 = (1802 - u0 * 2048) * s,
        y0 = 625 * s - TL.HEAD, y1 = 870 * s - TL.HEAD,
    }
    local R = UI.room
    local base = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Room\\"
    local pair = {}
    for i, when in ipairs({ "day", "night" }) do
        local t = f:CreateTexture(nil, "BACKGROUND", nil, -2 + i - 1)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", 0, TL.HEAD)
        t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
        t:SetTexture(base .. "study8-" .. when .. ".png")
        t:SetTexCoord(u0, 1, 0, 1)
        TL.BACK[when] = t
        t:SetVertexColor(0.78, 0.74, 0.72, 1)
        pair[when] = t
    end
    pair.night:SetAlpha((R and R.night) or 0)
    if R and R.OnMix then R.OnMix(function(night) pair.night:SetAlpha(night or 0) end) end
end
local glow = f:CreateTexture(nil, "BACKGROUND", nil, 0)
glow:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Room\\glow.png")
glow:SetVertexColor(1, 0.62, 0.30, 0.16)
glow:SetPoint("TOPLEFT", TL.W - 120, 0)
glow:SetPoint("BOTTOMRIGHT", 0, 0)
local folio = TL.Part("folio", Tex(f, "tale-folio.png", "BACKGROUND", 1))
folio:SetPoint("TOPLEFT", 0, 0)
folio:SetSize(TL.W, TL.H)

local close = CreateFrame("Button", nil, f)
close:SetSize(30, 30)
close:SetPoint("TOPRIGHT", -16, -14)
close:SetNormalTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Book\\icon-close.png")
close.tipAnchor = "ANCHOR_BOTTOMLEFT"
close:SetScript("OnClick", function() f:Hide() end)
close:SetScript("OnEnter", function(self) UI.Tooltip(self, "Close") end)
close:SetScript("OnLeave", UI.HideTooltip)

-- ---------------------------------------------------------
-- The tabs: Chronicle (this) and Full book (the whole book)
-- ---------------------------------------------------------
-- A bookmark tab: four pictures (256x128, art bottom-aligned) fill the
-- button, so new art drops in under the same names. The book's own tabs
-- (Chronicle, Full book) wear a crimson ribbon when chosen; the drawer's
-- (Map, Companion) an ember edge. Both rest in muted sepia.
-- (tab-book-active.png is a stand-in made by Dev/tale/make_tabs.py
-- --crimson until the hand-painted crimson ribbon is cut.) The label sits
-- on its own frame above the picture, so nothing under it can hide it.
TL.TAB_ART = {
    book = { on = "tab-book-active.png", off = "tab-inactive.png" },
    drawer = { on = "tab-active.png", off = "tab-inactive.png" },
}
-- (the art is 256x128 with its picture in the lower rows: the top 44 rows
-- are cropped away, so the button box is the picture. The active tab's
-- picture starts at the box top, the resting one 4 px lower; the last
-- `foot` px are the flared foot, tucked behind the page or roller it
-- stands on: bookTuck of them on the folio, drawerTuck on a roller)
TL.TAB = { w = 150, h = 38, foot = 9, bookTuck = 11, drawerTuck = 6 }
-- where the folio picture's top edge runs under the tabs (its flat stretch,
-- desk y 14..19.5 for x 650..944), in desk px
TL.FOLIO_TOP = 18
TL.TAB_X = 650
-- kind: "book" (default) or "drawer"
function TL.TabButton(parent, label, tip, kind)
    local T = TL.TAB
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(T.w, T.h)
    b.art = TL.TAB_ART[kind or "book"] or TL.TAB_ART.book
    b.bg = Tex(b, b.art.off, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetTexCoord(0, 1, 44 / 128, 1)
    b.text = Text(b, "title", 15, "CENTER")
    b.text:SetWidth(T.w - 30)
    b.text:SetWordWrap(false)
    b.label = label
    b.tip = tip
    -- the label is centred in the part of the tab that shows (px of the
    -- foot are hidden behind what the tab stands on)
    function b.SetTuck(px)
        b.tuck = px
        b.text:ClearAllPoints()
        b.text:SetPoint("CENTER", b, "TOP", 0, -math.floor((5 + T.h - px) / 2 + 0.5))
    end
    b.SetTuck(kind == "drawer" and T.drawerTuck or T.bookTuck)
    function b.SetActive(on)
        b.on = on and true or false
        b.bg:SetTexture(ART .. (on and b.art.on or b.art.off))
        b.bg:SetTexCoord(0, 1, 44 / 128, 1)
        b.text:SetText("|cff" .. (on and TL.RED or TL.MUTED) .. b.label .. "|r")
    end
    -- the book's face may have been refused when this was made: asked again
    -- on every open
    function b.Refresh()
        Font(b.text, "title", 15)
        b.text:SetText("")
        b.SetActive(b.on)
    end
    b.SetActive(false)
    b:SetScript("OnEnter", function(self) UI.Tooltip(self, self.label) end)
    b:SetScript("OnLeave", UI.HideTooltip)
    return b
end
local Tab = TL.TabButton
TL.tabChron = Tab(f, "Chronicle", "The tale in two pages.")
TL.tabFull = Tab(f, "Full book", "The whole book, every chapter.")
-- (1.1.0: the tabs stand on the desk's head; a strip of the folio's own top
-- edge is drawn over their feet, so they look tucked behind the page)
TL.tabStrip = TL.Part("folio", CreateFrame("Frame", nil, f))
TL.tabStrip:EnableMouse(false)
TL.tabStrip.tex = TL.tabStrip:CreateTexture(nil, "ARTWORK")
TL.tabStrip.tex:SetAllPoints()
TL.tabStrip.tex:SetTexture(ART .. "tale-folio.png")
-- the tabs' feet end this far below the folio's top edge (desk y)
TL.TAB_BOTTOM = TL.FOLIO_TOP + 8
do
    local x0, x1 = TL.TAB_X, TL.TAB_X + 2 * TL.TAB.w - 6
    local y0, y1 = TL.FOLIO_TOP - 4, TL.TAB_BOTTOM + 2
    TL.tabStrip:SetSize(x1 - x0, y1 - y0)
    TL.tabStrip:SetPoint("TOPLEFT", f, "TOPLEFT", x0, -y0)
    TL.tabStrip.tex:SetTexCoord(x0 / TL.W, x1 / TL.W, y0 / TL.H, y1 / TL.H)
end
function TL.LayTabs()
    TL.tabChron:ClearAllPoints()
    TL.tabFull:ClearAllPoints()
    local tuck = TL.layout ~= "note"
    if not tuck then
        TL.tabChron:SetPoint("TOPLEFT", f, "TOPLEFT", (TL.NoteX or 300) + TL.NOTE.w - 290, -2)
        TL.tabChron.SetTuck(0)
        TL.tabFull.SetTuck(0)
    else
        TL.tabChron:SetPoint("BOTTOMLEFT", f, "TOPLEFT", TL.TAB_X, -TL.TAB_BOTTOM)
        TL.tabChron.SetTuck(TL.TAB.bookTuck)
        TL.tabFull.SetTuck(TL.TAB.bookTuck)
    end
    TL.tabFull:SetPoint("LEFT", TL.tabChron, "RIGHT", -6, 0)
    TL.tabChron.SetActive(true)
    TL.tabFull.SetActive(false)
    TL.tabChron.Refresh()
    TL.tabFull.Refresh()
    -- (a field note of several outings has a link for each; no tab for them all)
    TL.tabChron:Show()
    TL.tabFull:SetShown(not TL.multiNote)
    local lvl = f:GetFrameLevel() + 12
    TL.tabChron:SetFrameLevel(lvl)
    TL.tabFull:SetFrameLevel(lvl)
    TL.tabStrip:SetFrameLevel(lvl + 1)
end
TL.tabFull:SetScript("OnClick", function() TL.OpenFull(TL.id) end)
TL.tabChron:SetScript("OnClick", function() end)

-- the whole book, at its pages
function TL.OpenFull(id)
    f:Hide()
    if id and UI.OpenStoryBook then UI.OpenStoryBook(id, true) end
end

-- ---------------------------------------------------------
-- Small slips under the mouse and the person window
-- ---------------------------------------------------------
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

-- Under the mouse a name, a stamp or a row tells what is known in a small
-- slip beside the mouse; the card at Page 1's foot is for words, items and
-- lines said, never for a person.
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
-- (1.1.0 polish: every slip fits its words; a short one is a small slip,
-- never a half-empty box. A hidden line measures each one unwrapped.)
TL.POP_W = { min = 150, max = 300, pad = 28 }
TL.POP_PIC_MIN = 200
TL.pop.measure = Text(TL.pop, "body", 13)
TL.pop.measure:SetWordWrap(false)
TL.pop.measure:SetAlpha(0)
TL.pop.measure:SetPoint("TOPLEFT", 0, 0)
local function Widest(kind, size, list)
    local m, w = TL.pop.measure, 0
    Font(m, kind, size)
    for _, line in ipairs(list) do
        for part in (tostring(line or "") .. "\n"):gmatch("(.-)\n") do
            m:SetWidth(0)
            m:SetText(part)
            w = math.max(w, TL.Unbounded(m))
        end
    end
    m:SetText("")
    return w
end
-- within (optional): a frame the slip must stay beside, left to right
-- (the left page's words: Blackfathom review, 9 Dec, a quote's slip sat
-- over the map on the other page)
function TL.ShowPersonSlip(key, title, lines, foot, within)
    local pop = TL.pop
    pop.key = key
    pop.args = { key, title, lines, foot, within }
    pop.fromBody = nil
    pop.title:SetText("|cff" .. TL.RED .. (title or "") .. "|r")
    pop.text:SetText(table.concat(lines, "\n"))
    -- (1.3 polish) a slip may carry a picture above its title: a lord's
    -- (TL.SlipPicture, UI_TaleWiring.lua); its height is kept clear
    local top = 0
    if TL.SlipPicture then
        local okP, hP = pcall(TL.SlipPicture, pop, key)
        top = okP and tonumber(hP) or 0
    end
    pop.title:ClearAllPoints()
    pop.title:SetPoint("TOPLEFT", 14, -(12 + top))
    if foot == nil then foot = "Click the name to see them." end
    pop.foot:SetText(foot ~= "" and ("|cff" .. TL.MUTED .. foot .. "|r") or "")
    local P = TL.POP_W
    local inner = math.max(Widest("italic", 16, { pop.title:GetText() }), Widest("body", 13, lines),
        foot ~= "" and Widest("italic", 12, { pop.foot:GetText() }) or 0)
    local w = math.floor(math.max(top > 0 and TL.POP_PIC_MIN or P.min, math.min(P.max, inner + P.pad + 2)))
    pop:SetWidth(w)
    pop.title:SetWidth(w - P.pad)
    pop.text:SetWidth(w - P.pad)
    pop.foot:SetWidth(w - P.pad)
    local hasText = #lines > 0 and table.concat(lines, "") ~= ""
    local h = 12 + top + N(pop.title:GetStringHeight(), 18) + (hasText and (4 + N(pop.text:GetStringHeight(), 14)) or 0)
        + (foot ~= "" and (6 + N(pop.foot:GetStringHeight(), 12)) or 0) + 12
    h = math.max(40, math.ceil(h))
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
    if within and within.GetLeft and within:GetLeft() and within:GetRight() then
        local ws = (within.GetEffectiveScale and within:GetEffectiveScale()) or sc
        local ratio = ws / sc
        local l, r = N(within:GetLeft()) * ratio, N(within:GetRight()) * ratio
        if r - l >= w then minL, maxR = math.max(minL, l), math.min(maxR, r) end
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
-- a plain line of words under the mouse (title, then what it means);
-- within: the page it stays on (Blackfathom review C2, 9 Dec: a slip of
-- the pages never covers the map in the drawer). Default: the page under
-- the mouse, the left (TL.view) or the right (TL.right); none in the drawer.
function TL.PageUnderMouse()
    local x = GetCursorPosition and GetCursorPosition() or nil
    local r = TL.right
    if x and r and r.GetLeft and r:GetLeft() then
        local sc = (UIParent and UIParent:GetEffectiveScale()) or 1
        local rs = (r.GetEffectiveScale and r:GetEffectiveScale()) or sc
        local cx = x / sc
        -- (in the drawer itself: no page to keep to)
        if r.GetRight and r:GetRight() and cx > N(r:GetRight()) * rs / sc then return nil end
        if cx >= N(r:GetLeft()) * rs / sc then return r end
    end
    return TL.view
end
function TL.Tip(key, title, text, within)
    if within == nil then within = TL.PageUnderMouse() end
    TL.ShowPersonSlip(key, title, { text }, "", within)
end
-- the same with several lines, each its own fact
function TL.TipLines(key, title, lines, within)
    if within == nil then within = TL.PageUnderMouse() end
    TL.ShowPersonSlip(key, title, lines, "", within)
end

-- ---------------------------------------------------------
-- The field note: a thin outing is one parchment sheet on the desk with
-- its map rolled beside it; the small outings of one day share one sheet
-- ---------------------------------------------------------
TL.NOTE = { w = 640, h = 730, top = 50, inL = 62, inT = 114, inR = 64, inB = 96 }
TL.NOTE_TOP_AIR, TL.NOTE_FOOT_AIR = 16, 60
TL.NoteX = math.floor((TL.DESK_W - TL.NOTE.w) / 2) - 60
local NT = TL.NOTE
local sheet = CreateFrame("Frame", nil, f)
TL.Part("note", sheet)
sheet:SetSize(NT.w, NT.h)
sheet:SetPoint("TOPLEFT", TL.NoteX, -NT.top)
Tex(sheet, "scroll-paper.png", "BACKGROUND"):SetAllPoints()
local nScroll = CreateFrame("ScrollFrame", nil, sheet)
nScroll:SetPoint("TOPLEFT", NT.inL, -NT.inT)
nScroll:SetSize(NT.w - NT.inL - NT.inR, NT.h - NT.inT - NT.inB)
local nBody = CreateFrame("Frame", nil, nScroll)
nBody:SetSize(NT.w - NT.inL - NT.inR, 10)
nScroll:SetScrollChild(nBody)
TL.noteBody, TL.noteScroll = nBody, nScroll
local function NoteRange() return math.max(0, N(nBody:GetHeight()) - N(nScroll:GetHeight())) end
nScroll:EnableMouseWheel(true)
nScroll:SetScript("OnMouseWheel", function(_, d)
    nScroll:SetVerticalScroll(math.max(0, math.min(NoteRange(), N(nScroll:GetVerticalScroll()) - d * 40)))
end)
nScroll:HookScript("OnMouseWheel", function() TL.LeavePerson() end)
nScroll:HookScript("OnLeave", function() TL.LeavePerson() end)

local noteFS, noteTex, noteBtn = {}, {}, {}
local function NoteLine(i, kind, size, justify)
    local fs = noteFS[i]
    if not fs then fs = Text(nBody, kind, size, justify) noteFS[i] = fs end
    Font(fs, kind, size)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWidth(nBody:GetWidth() - 12)
    fs:ClearAllPoints()
    fs:Show()
    return fs
end
local function NoteTex(i, file)
    local t = noteTex[i]
    if not t then t = nBody:CreateTexture(nil, "ARTWORK") noteTex[i] = t end
    t:SetTexture(ART .. file)
    t:ClearAllPoints()
    t:Show()
    return t
end
local function NoteButton(i, label, onClick)
    local b = noteBtn[i]
    if not b then b = TL.WordLink(nBody, 160, 18, label, nil) noteBtn[i] = b end
    b.SetLabel(label)
    b:SetScript("OnClick", onClick)
    b:ClearAllPoints()
    b:Show()
    return b
end

-- one outing's block of the sheet. Returns the new y.
local function NoteOuting(state, tale, id, withLink, single)
    local y = state.y
    local W = nBody:GetWidth() - 12
    local function Put(kind, size, text, gap, justify, color)
        state.n = state.n + 1
        local fs = NoteLine(state.n, kind, size, justify)
        fs:SetPoint("TOPLEFT", nBody, "TOPLEFT", 6, -y)
        fs:SetText(color and ("|cff" .. color .. text .. "|r") or text)
        y = y + N(fs:GetStringHeight(), size) + (gap or 4)
        return fs
    end
    if single then
        Put("italic", 15, "From the road", 2, "CENTER", TL.MUTED)
        Put("title", 31, tale.title, 2, "CENTER")
        Put("italic", 16, tale.noteSub or "", 6, "CENTER", TL.RED)
    else
        Put("title", 18, tale.title, 0)
        Put("italic", 14.5, tale.noteSub or "", 2, "LEFT", TL.RED)
    end
    local words, quote = {}, nil
    for _, sc in ipairs(tale.scenes) do
        if (sc.text or "") ~= "" then
            local inked = (UI.book and UI.book.Inked) and UI.book.Inked(sc.text) or sc.text
            words[#words + 1] = single and TL.Marked(inked, tale.cards) or TL.Plain(inked)
        end
        quote = quote or (sc.quote and sc.quote.text and sc.quote) or nil
    end
    Put("body", single and 17.5 or 16.5, table.concat(words, "\n\n"), 6)
    if quote and TL.Plain(quote.text):gsub("[^%w]", "") ~= "" then
        state.ntex = state.ntex + 1
        local clip = NoteTex(state.ntex, "slip-long.png")
        local cw, ch = math.floor(W * 0.92), 100
        clip:SetPoint("TOP", nBody, "TOPLEFT", 6 + W / 2, -(y + 6))
        state.n = state.n + 1
        local k = NoteLine(state.n, "label", 12, "CENTER")
        k:SetWidth(cw - 40)
        k:SetPoint("TOP", nBody, "TOPLEFT", 6 + W / 2, -(y + 14))
        k:SetText("|cff" .. TL.RED .. "Words kept|r")
        state.n = state.n + 1
        local q = NoteLine(state.n, "italic", 16, "CENTER")
        q:SetWidth(cw - 52)
        q:SetPoint("TOP", k, "BOTTOM", 0, -2)
        q:SetText('"' .. quote.text .. '"')
        -- (the speaker's name under the line, always)
        state.n = state.n + 1
        local who = NoteLine(state.n, "body", 13, "CENTER")
        who:SetWidth(cw - 52)
        who:SetPoint("TOP", q, "BOTTOM", 0, -1)
        who:SetText(quote.who and ("|cff" .. TL.MUTED .. quote.who .. "|r") or "")
        -- (the slip grows with its words, so the speaker's name always
        -- stands inside it, never under its edge)
        local need = 14 + 14 + N(q:GetStringHeight(), 16) + ((quote.who or "") ~= "" and N(who:GetStringHeight(), 13) or 0) + 22
        ch = math.max(ch, math.ceil(need))
        clip:SetSize(cw, ch)
        y = y + ch + 12
    end
    if single then
        local names = {}
        for _, p in ipairs(tale.party) do
            local key = "p_" .. p.first:lower():gsub("%W", "")
            names[#names + 1] = (tale.cards and tale.cards[key]) and ("|Hrpctale:" .. key .. "|h" .. p.colored .. "|h") or p.colored
        end
        if #names > 0 then Put("body", 14, "In this tale: " .. table.concat(names, ", ") .. ".", 6, "CENTER") end
    end
    if withLink then
        state.nbtn = state.nbtn + 1
        local b = NoteButton(state.nbtn, "Read this one", function() TL.OpenFull(id) end)
        b:SetPoint("TOPRIGHT", nBody, "TOPLEFT", 6 + W, -y)
        y = y + 22
    end
    state.y = y
end

function TL.LayNote(tale, st)
    for _, x in ipairs(noteFS) do x:Hide() end
    for _, x in ipairs(noteTex) do x:Hide() end
    for _, x in ipairs(noteBtn) do x:Hide() end
    -- (1.1.0 polish: the first line starts below the sheet's top shadow)
    local state = { y = TL.NOTE_TOP_AIR, n = 0, ntex = 0, nbtn = 0 }
    local day = {}
    for _, id in ipairs(tale.sameDay or {}) do
        local o = ns.FindStory(id)
        local t = o and ns.BuildTale(o)
        if t and #t.scenes > 0 then day[#day + 1] = { id = id, tale = t, date = tostring(o.startDate or "") } end
    end
    TL.multiNote = #day > 0
    if not TL.multiNote then
        NoteOuting(state, tale, tale.id, false, true)
    else
        day[#day + 1] = { id = tale.id, tale = tale, date = tostring(st.startDate or "") }
        table.sort(day, function(a, b) return a.date < b.date end)
        local T = ns.tale
        local place = T.Place(st.zone, st.instanceName)
        local same = true
        for _, d in ipairs(day) do
            local o = ns.FindStory(d.id)
            if o and T.Place(o.zone, o.instanceName) ~= place then same = false end
        end
        local o1, o2 = ns.FindStory(day[1].id), ns.FindStory(day[#day].id)
        local a, b = T.NotePart(o1 and o1.startDate), T.NotePart(o2 and o2.startDate)
        state.n = state.n + 1
        local l = NoteLine(state.n, "italic", 15, "CENTER")
        l:SetPoint("TOPLEFT", nBody, "TOPLEFT", 6, -state.y)
        l:SetText("|cff" .. TL.MUTED .. "From the road|r")
        state.y = state.y + N(l:GetStringHeight(), 15) + 2
        state.n = state.n + 1
        local ttl = NoteLine(state.n, "title", 31, "CENTER")
        ttl:SetPoint("TOPLEFT", nBody, "TOPLEFT", 6, -state.y)
        ttl:SetText(same and ("A Day in " .. place) or "A Day on the Road")
        state.y = state.y + N(ttl:GetStringHeight(), 31) + 2
        state.n = state.n + 1
        local sub = NoteLine(state.n, "italic", 16, "CENTER")
        sub:SetPoint("TOPLEFT", nBody, "TOPLEFT", 6, -state.y)
        local span = (a and b and a ~= b) and (a .. " to " .. b:lower()) or (a or "")
        sub:SetText("|cff" .. TL.RED .. span .. (span ~= "" and ", " or "") .. T.Count(#day) .. " small outings|r")
        state.y = state.y + N(sub:GetStringHeight(), 16) + 8
        for i, d in ipairs(day) do
            if i > 1 then
                state.ntex = state.ntex + 1
                local sep = NoteTex(state.ntex, "ink-orn-leaf.png")
                sep:SetSize(40, 18)
                sep:SetPoint("TOP", nBody, "TOPLEFT", 6 + (nBody:GetWidth() - 12) / 2, -state.y)
                state.y = state.y + 24
            end
            NoteOuting(state, d.tale, d.id, true, false)
        end
    end
    -- (room under the last line, so it never sits against the sheet's edge)
    nBody:SetHeight(math.max(10, state.y + TL.NOTE_FOOT_AIR))
    nScroll:SetVerticalScroll(0)
    TL.noteState = state
    -- (the words' heights are measured again once the fonts are drawn, so
    -- a long day's sheet scrolls to its last outing, never past it)
    if not TL.noteAgain and C_Timer and C_Timer.After then
        TL.noteAgain = true
        C_Timer.After(0, function()
            TL.noteAgain = nil
            if f:IsShown() and TL.layout == "note" and TL.tale == tale then
                local at = nScroll:GetVerticalScroll()
                TL.LayNote(tale, st)
                nScroll:SetVerticalScroll(math.min(N(at), NoteRange()))
            end
        end)
    end
end

-- ---------------------------------------------------------
-- Opening
-- ---------------------------------------------------------
-- (the desk is never wider than TL.CLAMP of the screen, nor taller than
-- 92%: it shrinks to fit on a small screen or a large interface scale)
function TL.Fit()
    local sh = N(UIParent and UIParent:GetHeight(), 900)
    local sw = N(UIParent and UIParent:GetWidth(), 1600)
    local scale = math.min(1, (sh * 0.92) / (TL.H + TL.HEAD), (sw * TL.CLAMP) / TL.DESK_W)
    f:SetScale(math.max(0.4, scale))
    -- (always the middle of the screen: a drag or an old anchor never leaves
    -- half of Page 1 off the edge)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

-- The proof for the next logout: each tab's label, how wide its words are and
-- which face they wear (a width of 0 or another face means the words did not
-- draw as meant). Read as "tale tab words" in the self-check.
function TL.SeeWord(fs, label)
    if not (ns.SelfCheckSeen and fs) then return end
    local okW, w = pcall(fs.GetStringWidth, fs)
    local okF, file = pcall(fs.GetFont, fs)
    local face = okF and tostring(file or "?"):match("([^\\/]+)$") or "?"
    ns.SelfCheckSeen("tale tab words", tostring(label) .. " " .. tostring(okW and math.floor(N(w) + 0.5) or "?") .. " " .. face)
end
function TL.SeeWords()
    for _, b in ipairs({ TL.tabChron, TL.tabFull }) do TL.SeeWord(b.text, b.label) end
    if TL.drawerTabs then
        for _, b in pairs(TL.drawerTabs) do TL.SeeWord(b.text, b.label) end
    end
end

-- Opens the tale of a book (the two pages, or a field note); false when
-- it has none
function UI.OpenTale(storyId)
    if UI.HideTooltip then UI.HideTooltip() end
    if UI.HideItemTip then UI.HideItemTip() end
    local st = ns.FindStory(storyId)
    local tale = st and ns.BuildTale(st)
    if not tale or #tale.scenes == 0 then return false end
    TL.id, TL.tale, TL.st = st.id, tale, st
    TL.multiNote = false
    -- (the map marks where the spoils on this page were found, and the
    -- falls; no other drop)
    TL.spoilNames = {}
    for _, it in ipairs(tale.spoils or {}) do if it.name then TL.spoilNames[it.name] = true end end
    TL.at = nil
    TL.Fit()
    TL.Refont()
    f:Show()
    f:Raise()
    local note = tale.isFieldNote and true or false
    TL.SetLayout(note and "note" or "folio")
    if note then
        TL.LayNote(tale, st)
        TL.LayRolled(tale, st)
    else
        TL.LayStory(tale)
        TL.LayLedger(tale, st)
        TL.LayDrawer(tale, st)
        TL.StartReading()
    end
    TL.LayTabs()
    TL.SeeWords()
    TL.Fire("opened", tale, st)
    ns.MarkTaleRead(st.id)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("tale shown", tale.from) end
    ns.Debug("ui", string.format("tale %s: %d scenes from the %s, %s, map %s", tostring(st.id), #tale.scenes, tale.from,
        note and "a field note" or "two pages", TL.way and (#TL.way.tabs .. " sheets") or "none"))
    return true
end

f:HookScript("OnHide", function()
    if TL.personShown and UI.HideFigure then UI.HideFigure() end
    TL.pop:Hide()
    UI.HideItemTip()
    TL.playing = false
    if GameTooltip then GameTooltip:Hide() end
    -- 1.1.0: the companion card's figure lets go of its model, so a
    -- kept likeness it held is free for the book's party scene
    local F = UI.figures
    if TL.cardView and TL.cardView.fig and F and F.ClearSlotModel then pcall(F.ClearSlotModel, TL.cardView.fig) end
    TL.Fire("closed")
end)
-- an icon the game had to look up: the open pages draw their spoils again
ns.Listen("itemLoaded", function()
    if f:IsShown() and TL.id and TL.layout == "folio" then
        local st = ns.FindStory(TL.id)
        local tale = st and ns.BuildTale(st)
        if tale then TL.tale.spoils, TL.tale.restSpoils = tale.spoils, tale.restSpoils TL.LaySpoils(TL.tale) end
    end
end)

-- 1.1.0, the default way in: a story opens as its Chronicle (the two
-- pages, or a field note); the "Full book" tab opens the book. A book with
-- no tale opens as the book. Used by the shelf, the reading stand, the
-- Journal and the Road, the Companions book, and the notices.
function UI.OpenChronicle(storyId)
    if storyId and UI.OpenTale and ns.FindStory(storyId) and UI.OpenTale(storyId) then return true end
    if UI.OpenStoryBook then UI.OpenStoryBook(storyId) end
    return false
end

-- Options > Short tales changed the left page's type: the open tale is
-- laid again
function UI.RelayTale()
    if f:IsShown() and TL.id then UI.OpenTale(TL.id) end
end
