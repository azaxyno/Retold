local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The short tale's desk (1.1.0, the two-page overhaul; approved mockup
-- mockups/two-pager.html): its frame on the open book of the main window
-- (1.4), the head strip and its tabs, what is shown (the two pages, or one
-- field note), opening and closing, and "Full Book".
--   UI_TaleDesk.lua      this file: the frame, the head strip, the field
--                        note, the small slips and the person window, opening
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
-- (1.4, wave 2, package 2A) The tale is no window of its own any more: it
-- is laid on the open book of the main window (UI_Spread.lua, a canvas of
-- 1312 x 820 units). Every number the page files read is here, in canvas
-- units. The pages keep the old folio's heights and get wider (410 -> 512);
-- an open adventure's head strip lies on the cream paper at y 52 to 80, so
-- both pages' bodies start at y 86.
local SP = UI.spread
TL.W, TL.H = SP.UNITS.w, SP.UNITS.h  -- 1312, 820: the whole book
TL.HEADSTRIP = { y = 52, y1 = 80, h = 28 }
TL.LEFT = { x = SP.LEFT.x, y = 86, w = SP.LEFT.w, bottom = 58, card = 138, foot = 22 }
TL.RIGHT = { x = SP.RIGHT.x, y = 86, w = SP.RIGHT.w, h = 675 }
-- the map drawer (19 Dec): it slides OUT of the book's right edge and lies
-- beside the book, never over a page. x is in its dock (TL.drawerDock, on
-- the outside of the window's right edge): open at x `gap`, closed at x -w
-- (behind the book's edge, clipped away, hidden).
TL.DRAWER = { w = 404, gap = 6, open = 6, closed = -404 }
TL.DRAWER.x = TL.DRAWER.open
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
-- A test build (a letter in the version) says a broken reader at once, in
-- red in the chat window (only there: nothing is sent), and the log keeps it
-- in every build. Each message once a session.
local loudSaid = {}
function TL.Loud(msg)
    msg = tostring(msg)
    ns.Debug("error", "book reader: " .. msg)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("reader error", msg) end
    if loudSaid[msg] or not (ns.IsTestBuild and ns.IsTestBuild()) then return end
    loudSaid[msg] = true
    local cf = DEFAULT_CHAT_FRAME
    if cf and cf.AddMessage then pcall(cf.AddMessage, cf, "|cffff2020Retold test build - book reader: " .. msg .. "|r") end
end
function TL.Text(parent, kind, size, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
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
-- The frame on the book
-- ---------------------------------------------------------
-- (1.4: a child of the book's "tale" host, filling it. It keeps its global
-- name; it has no scale, drag, clamp, strata or backdrop of its own any
-- more: the book is the window, and Escape and the book's x take the step
-- back: TL.EscapeStep)
TL.host = SP.Host("tale")
local f = CreateFrame("Frame", "RetoldTale", TL.host or UIParent)
f:SetAllPoints(TL.host or UIParent)
f:EnableMouse(true)
f:Hide()
ns.WatchFrame(f, "tale")
TL.frame = f
f:HookScript("OnShow", function() UI.SyncCloseButton() end)
f:HookScript("OnHide", function() UI.SyncCloseButton() end)

-- what each layout shows: TL.Part("folio" | "note" | "volume", frame or
-- texture), or a list of layouts for a piece several of them share (1.4:
-- the solo book's pages, UI_VolumeDesk.lua, lie on the same folio)
local parts, partOf = {}, {}
function TL.Part(layout, obj)
    local set = partOf[obj]
    if not set then
        set = {}
        partOf[obj] = set
        parts[#parts + 1] = obj
    end
    for _, l in ipairs(type(layout) == "table" and layout or { layout }) do set[l] = true end
    return obj
end
function TL.SetLayout(layout)
    TL.layout = layout
    for _, o in ipairs(parts) do
        if partOf[o][layout] then o:Show() else o:Hide() end
    end
    TL.Fire("layout", layout)
end
-- (1.4) what the Full book tab opens in a layout of its own: TL.layoutFull[layout] = fn
TL.layoutFull = {}

-- The two pages' bodies, the containers everything of a page is made in
-- (packages 2B to 2E move their pieces into them). TL.pageR is the one
-- frame the drawer hides while it is open.
local function PageBox(rect, h, name)
    local b = CreateFrame("Frame", nil, f)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", rect.x, -rect.y)
    b:SetSize(rect.w, h)
    b.rect = { x = rect.x, y = rect.y, w = rect.w, h = h }
    b.pageName = name
    return b
end
TL.pageL = PageBox(TL.LEFT, TL.H - TL.LEFT.y - TL.LEFT.bottom, "left")
TL.pageR = PageBox(TL.RIGHT, TL.RIGHT.h, "right")

-- (Pass 1e: the drawer's clipping frame, TL.drawerClip, lies on the
-- reader's own layer, UI_TaleReader.lua, so it shows in both modes)

-- ---------------------------------------------------------
-- Tab buttons (the head strip itself, "<- Adventures", Short Tale and
-- Full Book, lives on the reader's layer since Pass 1e: UI_TaleReader.lua)
-- ---------------------------------------------------------
-- A bookmark tab (the drawer's Map and Companion): four pictures (256x128,
-- art bottom-aligned) fill the button, so new art drops in under the same
-- names; an ember edge when chosen, muted sepia at rest. The label sits on
-- its own frame above the picture, so nothing under it can hide it.
-- (1.4) The book's own tabs (Chronicle, Full Book) are ink words on the
-- head strip ("ink" kind): dark red and underlined when chosen, muted
-- sepia at rest, level, no picture.
TL.TAB_ART = {
    book = { on = "tab-book-active.png", off = "tab-inactive.png" },
    drawer = { on = "tab-active.png", off = "tab-inactive.png" },
}
-- (the art is 256x128 with its picture in the lower rows: the top 44 rows
-- are cropped away, so the button box is the picture. The last `foot` px
-- are the flared foot, tucked behind the roller it stands on: drawerTuck)
TL.TAB = { w = 150, h = 38, foot = 9, bookTuck = 11, drawerTuck = 6 }
-- the ink tabs: height (the strip's), side air, face size, gap between two
TL.INK_TAB = { h = 26, pad = 12, size = 16, gap = 10 }
-- kind: "ink" (the head strip), "book" or "drawer"
function TL.TabButton(parent, label, tip, kind)
    local T = TL.TAB
    local ink = kind == "ink"
    local b = CreateFrame("Button", nil, parent)
    b.ink = ink
    b:SetSize(ink and 120 or T.w, ink and TL.INK_TAB.h or T.h)
    b.art = TL.TAB_ART[kind or "book"] or TL.TAB_ART.book
    b.bg = Tex(b, b.art.off, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetTexCoord(0, 1, 44 / 128, 1)
    if ink then
        b.bg:Hide()
        b.under = b:CreateTexture(nil, "ARTWORK")
        b.under:SetTexture(UI.SOLID_TEX)
        b.under:SetVertexColor(0.47, 0.09, 0.09, 1)
        b.under:SetHeight(2)
        b.under:Hide()
    end
    b.fontSize = ink and TL.INK_TAB.size or 15
    b.text = Text(b, "title", b.fontSize, "CENTER")
    -- (19 Dec: a text with a width and no height is not painted by the game:
    -- the ink tab's words fill the button's own rect, the others have both)
    if not ink then
        b.text:SetWidth(T.w - 30)
        b.text:SetHeight(b.fontSize + 8)
    end
    b.text:SetJustifyV("MIDDLE")
    b.text:SetWordWrap(false)
    b.label = label
    b.tip = tip
    -- the label is centred in the part of the tab that shows (px of the
    -- foot are hidden behind what the tab stands on)
    function b.SetTuck(px)
        b.tuck = px
        b.text:ClearAllPoints()
        if b.ink then
            b.text:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 1)
            b.text:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 1)
        else
            b.text:SetPoint("CENTER", b, "TOP", 0, -math.floor((5 + T.h - px) / 2 + 0.5))
        end
    end
    b.SetTuck(kind == "drawer" and T.drawerTuck or (ink and 0 or T.bookTuck))
    function b.SetActive(on)
        b.on = on and true or false
        if not b.ink then
            b.bg:SetTexture(ART .. (on and b.art.on or b.art.off))
            b.bg:SetTexCoord(0, 1, 44 / 128, 1)
        end
        b.text:SetText("|cff" .. (on and (b.ink and TL.INK_ON or TL.RED) or (b.ink and TL.INK_OFF or TL.MUTED)) .. b.label .. "|r")
        if b.ink then
            -- (as wide as its words, and the chosen one underlined)
            local w = math.floor(TL.Unbounded(b.text) + 0.5)
            if w <= 0 then w = 8 * #tostring(b.label) end
            b:SetWidth(w + 2 * TL.INK_TAB.pad)
            b.under:ClearAllPoints()
            b.under:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -1)
            b.under:SetPoint("TOPRIGHT", b.text, "BOTTOMRIGHT", 0, -1)
            b.under:SetShown(b.on)
        end
    end
    -- the book's face may have been refused when this was made: asked again
    -- on every open
    function b.Refresh()
        Font(b.text, "title", b.fontSize)
        b.text:SetText("")
        b.SetActive(b.on)
    end
    b.SetActive(false)
    b:SetScript("OnEnter", function(self) UI.Tooltip(self, self.label) end)
    b:SetScript("OnLeave", UI.HideTooltip)
    return b
end
local Tab = TL.TabButton

-- (Pass 1e: the head strip itself, its words and the two modes are made
-- in UI_TaleReader.lua, on the reader's own layer)

-- ---------------------------------------------------------
-- Where the tale came from, and the step back
-- ---------------------------------------------------------
-- TL.from: the book's host that was open before the tale (nil: the room);
-- TL.fromSection: the view that was shown then. Closing the tale returns
-- there; the Full Book and back keeps them.
function TL.StepBack()
    local from, sec = TL.from, TL.fromSection
    TL.from, TL.fromSection = nil, nil
    local key = SP.OpenKey and SP.OpenKey()
    if key == "tale" or key == "fullbook" then
        if from and SP.hosts[from] and from ~= "fullbook" then SP.Open(from) else SP.Close() end
    end
    if sec and ns.state.section ~= sec and UI.sections and UI.sections[sec] then UI.ShowSection(sec) end
    ns.Debug("ui", "tale closed: back to " .. tostring(from or "the room") .. ", view " .. tostring(sec))
end

-- Closes the tale and takes the step back
function TL.Close()
    if TL.fullOpen then TL.LeaveFull() end
    if f:IsShown() then f:Hide() else TL.StepBack() end
end

-- Puts the tale away without the step back (a rail tab goes somewhere else)
function TL.Leave()
    if TL.fullOpen then TL.LeaveFull() end
    TL.quiet = true
    if f:IsShown() then f:Hide() end
    TL.quiet = nil
    TL.from, TL.fromSection = nil, nil
end

-- (1.4 Build 4) One way back set by the place that opens a book, the
-- Companions place: TL.ReturnTo(word, fn) just before the open. It holds
-- only for the book opened from that same place (the open asks), is used once by
-- the word link or the last Escape step, and is forgotten when another
-- book is opened from anywhere else. TL.ReturnTo() answers the one that
-- holds ({ word, fn }) or nil; TL.ReturnTo(true) leaves the tale and takes
-- it (true when there was one).
function TL.ReturnTo(word, fn)
    if type(word) == "string" then
        TL.returnTo = type(fn) == "function" and { word = word, fn = fn, from = SP.OpenKey and SP.OpenKey() } or nil
        return TL.returnTo ~= nil
    end
    local r = TL.returnTo
    if not r or word ~= true then return r end
    TL.returnTo = nil
    TL.Leave()
    local ok, err = pcall(r.fn)
    if not ok then TL.Loud("the way back failed: " .. tostring(err)) end
    return true
end

-- "<- Adventures"
function TL.ToAdventures()
    if TL.ReturnTo(true) then return end
    TL.Leave()
    local key = SP.OpenKey and SP.OpenKey()
    if key == "tale" or key == "fullbook" then SP.Close() end
    if UI.sections and UI.sections.ADVENTURES then UI.ShowSection("ADVENTURES") end
end

-- One step back, as Escape and the book's x take it: an open slip, then
-- what the drawer added (TL.OnEscapeFirst, package 2D), then the Full
-- Book back to the Chronicle, then the tale itself. True when it took it.
TL.escapeFirst = {}
function TL.OnEscapeFirst(fn) table.insert(TL.escapeFirst, 1, fn) end
function TL.EscapeStep()
    if TL.fullOpen then
        if TL.drawerOpen then TL.CloseDrawer() return true end
        return TL.BackFromFull()
    end
    if not f:IsShown() then return false end
    if TL.pop and TL.pop:IsShown() then TL.LeavePerson() return true end
    for _, fn in ipairs(TL.escapeFirst) do
        local ok, done = pcall(fn)
        if ok and done then return true end
    end
    TL.Close()
    return true
end
SP.OnBack(TL.EscapeStep)
-- (Escape: asked before every step added at load, so a chapter book left
-- open in the room behind the tale is not put away first; made once, on
-- the first open)
function TL.HookEscape()
    if TL.escHooked then return end
    TL.escHooked = true
    UI.OnEscape(TL.EscapeStep)
end

-- Shows the tale on the book: remembers where it was opened from (unless
-- it is open already, or comes back from the Full Book) and opens the
-- book on the tale's host
function TL.Present()
    TL.HookEscape()
    -- (the window opens the plain way first, as any other way in does,
    -- unless it is waiting for the welcome: then only the book shows)
    if UI.frame and not UI.frame:IsShown() and Retold_Open and not (ns.Dormant and ns.Dormant()) then
        pcall(Retold_Open, "", "BOOK")
    end
    if not f:IsShown() and SP.OpenKey() ~= "tale" and SP.OpenKey() ~= "fullbook" then
        TL.from, TL.fromSection = SP.OpenKey(), ns.state.section
    end
    -- (the way back is only for a book opened from the place that asked for it)
    if TL.returnTo and SP.OpenKey() ~= TL.returnTo.from and SP.OpenKey() ~= "tale" and SP.OpenKey() ~= "fullbook" then TL.returnTo = nil end
    TL.PlaceHead("tale")
    SP.Open("tale")
    f:Show()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() if f:IsVisible() then TL.LogHost("open") end end)
    else
        TL.LogHost("open")
    end
end

-- the host put away (a rail tab, the book closed): the tale goes with it
if TL.host then
    TL.host:HookScript("OnHide", function()
        if not f:IsShown() then return end
        TL.quiet, TL.hidRan = true, false
        f:Hide()
        if not TL.hidRan and TL.Cleanup then TL.Cleanup(true) end
        TL.quiet = nil
    end)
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
        about = about, compact = true, beside = TL.pageL,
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
-- (1.4: the sheet lies on the left page, as wide as the page and at the
-- paper's own shape, 640 x 730 drawn 512 x 584; its margins with it)
TL.NOTE = { w = 512, h = 584, top = 0, inL = 50, inT = 91, inR = 51, inB = 77 }
TL.NOTE_TOP_AIR, TL.NOTE_FOOT_AIR = 16, 60
TL.NoteX = TL.LEFT.x                -- the sheet's left edge on the book
local NT = TL.NOTE
local sheet = CreateFrame("Frame", nil, TL.pageL)
TL.Part("note", sheet)
TL.noteSheet = sheet
sheet:SetSize(NT.w, NT.h)
sheet:SetPoint("TOPLEFT", TL.pageL, "TOPLEFT", 0, -NT.top)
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
    if not b then
        b = TL.WordLink(nBody, 160, 18, label, nil)
        noteBtn[i] = b
        -- (a button on a scrolled page: where its clicks land, for the self-check)
        TL.WatchClick(b, "note link " .. i)
    end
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
        text = ns.narratorTale.InkSafe(text)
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
-- The proof for the next logout: each tab's label, how wide its words are and
-- which face they wear (a width of 0 or another face means the words did not
-- draw as meant). Read as "tale tab words" in the self-check.
function TL.SeeWord(fs, label)
    if not (ns.SelfCheckSeen and fs) then return end
    local okW, w = pcall(fs.GetStringWidth, fs)
    local okF, file = pcall(fs.GetFont, fs)
    local face = okF and tostring(file or "?"):match("([^\\/]+)$") or "?"
    local okH, h = pcall(fs.GetHeight, fs)
    ns.SelfCheckSeen("tale tab words", tostring(label) .. " " .. tostring(okW and math.floor(N(w) + 0.5) or "?") .. " " .. face
        .. " h " .. tostring(okH and math.floor(N(h) + 0.5) or "?"))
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
    TL.Refont()
    TL.Present()
    local note = tale.isFieldNote and true or false
    TL.SetLayout(note and "note" or "folio")
    TL.PlaceHead("tale") -- (shown again now the layout is the tale's: My Journey's rule put it away while "volume" stood)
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
    ns.MarkTaleRead(st.id)
    if UI.rail and UI.rail.Refresh then UI.rail.Refresh() end
    TL.Fire("opened", tale, st)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("tale shown", tale.from) end
    ns.Debug("ui", string.format("tale %s: %d scenes from the %s, %s, map %s", tostring(st.id), #tale.scenes, tale.from,
        note and "a field note" or "two pages", TL.way and (#TL.way.tabs .. " sheets") or "none"))
    return true
end

-- What a closing tale lets go of. full: the pieces hear "closed" (not when
-- only the window went out of sight with the tale still open on the book)
function TL.Cleanup(full)
    if TL.personShown and UI.HideFigure then UI.HideFigure() end
    TL.pop:Hide()
    UI.HideItemTip()
    if GameTooltip then GameTooltip:Hide() end
    if not full then return end
    TL.playing = false
    -- 1.1.0: the companion card's figure lets go of its model, so a
    -- kept likeness it held is free for the book's party scene
    local F = UI.figures
    if TL.cardView and TL.cardView.fig and F and F.ClearSlotModel then pcall(F.ClearSlotModel, TL.cardView.fig) end
    TL.Fire("closed")
end
f:HookScript("OnHide", function()
    -- (the window closed with the tale open on its book: the tale stays open)
    if f:IsShown() then TL.Cleanup(false) return end
    TL.hidRan = true
    TL.Cleanup(true)
    if TL.quiet or TL.toFull or TL.stepping then return end
    -- put away by itself (its x, Escape, a link that leads elsewhere): the
    -- step back to where it was opened from
    TL.stepping = true
    local ok, err = pcall(TL.StepBack)
    TL.stepping = nil
    if not ok then ns.Debug("ui", "tale step back: " .. tostring(err)) end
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
