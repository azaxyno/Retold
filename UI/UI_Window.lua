local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The main window (0.8.0: split out of UI_Shell.lua). Part 7: the window
-- is one room (the study, UI_Study.lua), so this file keeps only the frame
-- itself: its place and size (always the painting's shape), the views
-- that open in it, the status line, Escape, and opening and closing.
-- =========================================================

-- =========================================================
-- Main window
-- =========================================================
-- the window keeps the painting's shape at every size
-- (DEFAULT_W: the width the room was drawn for, and the size of a window
-- on a screen that can't be measured. 0.8.3: a new window takes
-- DEFAULT_SHARE of the screen's width instead, UI.DefaultSize, so it is
-- the same share of a large screen as of a small one.)
-- 1.4 (the new window): a window nobody has sized is WINDOW_W wide (or
-- its share of a large screen, whichever is wider), never under MIN_W.
-- DEFAULT_W stays the width the room was drawn for: the room's own scale
-- counts from it (UI_ShelfRoom.lua R.Unit), so it is not the window's size.
-- RAIL_REACH: how far the bookmark rail (UI_BookmarkRail.lua) stands out
-- ABOVE the window's top edge, a raised tab included: clamp, drag, resize
-- and the saved place count it. (Pass 1: the six tabs lie in one row
-- along the top edge, 40 high with 12 of it under the window's frame and
-- 6 more when raised; at most 132 wide, narrower on a small window; the
-- rail file reads these.)
UI.ASPECT = (UI.ROOM_THEME and UI.ROOM_THEME.aspect) or 1.6
UI.DEFAULT_W, UI.MIN_W = 928, 864
UI.WINDOW_W = 1040
UI.DEFAULT_SHARE = 0.47
-- (Pass 1b: the painted top tabs sit 4 units behind the frame, plus the
-- raise, so a raised tab still hides its painted foot line; RAIL_TAB_W is
-- only the narrowest a tab is laid out at before its word is measured)
UI.RAIL_TAB_W, UI.RAIL_TAB_H, UI.RAIL_TUCK, UI.RAIL_RAISE = 132, 40, 10, 6
UI.RAIL_SIDE = "top"
UI.RAIL_REACH = UI.RAIL_TAB_H - UI.RAIL_TUCK + UI.RAIL_RAISE
UI.DEFAULT_H, UI.MIN_H = math.floor(UI.DEFAULT_W / UI.ASPECT + 0.5), math.floor(UI.MIN_W / UI.ASPECT + 0.5)
UI.WINDOW_H = math.floor(UI.WINDOW_W / UI.ASPECT + 0.5)

local copyFrame = CreateFrame("Frame", "RetoldFrame", UIParent, UI.BACKDROP)
ns.WatchFrame(copyFrame, "window")
UI.frame = copyFrame
copyFrame:SetSize(UI.WINDOW_W, UI.WINDOW_H)
copyFrame:SetPoint("CENTER")
copyFrame:SetFrameStrata("DIALOG")
-- 0.6.4: always drawn over the quest tracker and other HUD frames, and
-- raised when clicked (the tracker showed through the Story Book cover)
copyFrame:SetFrameLevel(40)
if copyFrame.SetToplevel then copyFrame:SetToplevel(true) end
copyFrame:SetMovable(true)
copyFrame:EnableMouse(true)
copyFrame:RegisterForDrag("LeftButton")
copyFrame:Hide()
UI.Skin(copyFrame, "copy")

-- Pin the window by its top-left corner (also what stops the resize jump)
function UI.PinTopLeft()
    local left, top = copyFrame:GetLeft(), copyFrame:GetTop()
    if left and top then
        copyFrame:ClearAllPoints()
        copyFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    return left, top
end

function UI.SavePosition()
    local left, top = UI.PinTopLeft()
    if RetoldDB and left and top then
        RetoldDB.frameX, RetoldDB.frameY = math.floor(left + 0.5), math.floor(top + 0.5)
    end
end

-- 0.5.0 (resize jumps): Retold saves the place itself, so the client's own
-- layout cache must not restore an older one on top of it
if copyFrame.SetDontSavePosition then pcall(copyFrame.SetDontSavePosition, copyFrame, true) end

-- 0.8.1: the window moves by its frame, by the room (any part of the
-- painting that is not an object), by the open book's top bar and the
-- room around it, and from anywhere with Alt held. Each move says how in
-- the log, so the session report shows which ways are used.
function UI.StartMove(how)
    if UI.sizing or UI.moving then return end
    copyFrame:StartMoving()
    UI.moving = how or "room"
end

function UI.StopMove()
    if not UI.moving then return end
    local how = UI.moving
    copyFrame:StopMovingOrSizing()
    UI.moving = false
    if copyFrame.SetUserPlaced then pcall(copyFrame.SetUserPlaced, copyFrame, false) end
    UI.SavePosition()
    ns.Debug("ui", "window moved by: " .. tostring(how))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("window moved by", how) end
    -- (1.4: where the rail's right edge ended up against the screen's)
    if UI.rail and UI.rail.LogEdge then pcall(UI.rail.LogEdge, "drag") end
end

-- 1.0: a small window of its own (a dialog, a note, a page) that the
-- player can drag by itself; it stays on the screen. onStop(frame):
-- optional, after it was put down (to keep where it was put).
function UI.Movable(frame, onStop)
    if not (frame and frame.SetMovable) then return end
    frame:SetMovable(true)
    frame:EnableMouse(true)
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function() frame:StartMoving() end)
    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        if onStop then onStop(frame) end
    end)
end

-- Finds the active chat window and how far its tabs/editbox reach above
-- its TOPLEFT so notifications sit cleanly above the entire chat area.
local CHAT_TOP_BARS = {
    "GeneralDockManager", "ChatFrame1Tab", "ChatFrame1EditBox",
    "ChatFrame1Background", "LeftChatPanel",
}
function UI.ChatBoxBounds()
    local chat = DEFAULT_CHAT_FRAME or _G["ChatFrame1"] or _G["SELECTED_CHAT_FRAME"]
    if not (chat and chat.IsShown and chat:IsShown()) then return nil, 0 end
    local okT, cTop = pcall(chat.GetTop, chat)
    local _, cLeft = pcall(chat.GetLeft, chat)
    local _, cRight = pcall(chat.GetRight, chat)
    local _, cBot = pcall(chat.GetBottom, chat)
    if not (okT and type(cTop) == "number") then return chat, 30 end
    local extra = 30
    local function CheckBar(bar)
        if not (bar and bar.IsShown and bar:IsShown() and bar.GetTop) then return end
        local ok, top = pcall(bar.GetTop, bar)
        if ok and type(top) == "number" and top >= cTop - 10 and top <= cTop + 120 then
            extra = math.max(extra, math.ceil(top - cTop))
        end
    end
    CheckBar(chat.editBox)
    for _, name in ipairs(CHAT_TOP_BARS) do CheckBar(_G[name]) end
    return chat, extra, cLeft, cBot, cRight, cTop
end

function UI.PlaceAboveChat(frame, gap, fallbackX, fallbackY)
    frame:ClearAllPoints()
    local chat, extra = UI.ChatBoxBounds()
    if chat then
        local cScale = (chat.GetEffectiveScale and select(2, pcall(chat.GetEffectiveScale, chat))) or 1
        local fScale = (frame.GetEffectiveScale and select(2, pcall(frame.GetEffectiveScale, frame))) or 1
        cScale = (type(cScale) == "number" and cScale > 0) and cScale or 1
        fScale = (type(fScale) == "number" and fScale > 0) and fScale or 1
        local yOff = math.ceil(extra * cScale / fScale) + (gap or 38)
        local ok = pcall(frame.SetPoint, frame, "BOTTOMLEFT", chat, "TOPLEFT", 0, yOff)
        if ok then return true end
    end
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", fallbackX or 28, fallbackY or 300)
    return false
end

-- 1.1.0: the one owner of the corner above the chat. The note, the
-- met-again note and the run notice used to place themselves, and could
-- sit on top of each other. Now each one is added here with its place in
-- the stack (1 the note, 2 met again, 3 run notice): the lowest one shown
-- sits just above the chat, each next one 6 pixels over the one below.
-- A frame the player dragged to their own spot (free() true) is not in
-- the stack. A frame marked secure (it carries a secure button) is never
-- moved in a fight: its move waits for the fight to end.
local AC = { list = {}, pending = false }
UI.AboveChat = AC
AC.GAP, AC.STEP, AC.FALLBACK_X, AC.FALLBACK_Y = 38, 6, 28, 300

function AC.Add(frame, order, opts)
    if not frame then return end
    for _, e in ipairs(AC.list) do
        if e.frame == frame then e.order = order return end
    end
    opts = opts or {}
    table.insert(AC.list, { frame = frame, order = order, free = opts.free, secure = opts.secure })
    table.sort(AC.list, function(a, b) return a.order < b.order end)
    if frame.HookScript then
        for _, ev in ipairs({ "OnShow", "OnHide", "OnSizeChanged" }) do
            frame:HookScript(ev, function() AC.Layout() end)
        end
    end
end

-- the frames that stand in the stack now, lowest first
function AC.Stack()
    local out = {}
    for _, e in ipairs(AC.list) do
        local shown = e.frame.IsShown and e.frame:IsShown()
        local free = false
        if e.free then
            local ok, v = pcall(e.free)
            free = ok and v and true or false
        end
        if shown and not free then table.insert(out, e) end
    end
    return out
end

function AC.Layout()
    if AC.busy then return end
    AC.busy = true
    local stack = AC.Stack()
    local combat = InCombatLockdown and InCombatLockdown()
    for _, e in ipairs(stack) do
        if not (combat and e.secure) then pcall(e.frame.ClearAllPoints, e.frame) end
    end
    local below
    for _, e in ipairs(stack) do
        if combat and e.secure then
            AC.pending = true
        elseif not below then
            UI.PlaceAboveChat(e.frame, AC.GAP, AC.FALLBACK_X, AC.FALLBACK_Y)
        else
            pcall(e.frame.SetPoint, e.frame, "BOTTOMLEFT", below, "TOPLEFT", 0, AC.STEP)
        end
        below = e.frame
    end
    AC.busy = false
end
ns.On("PLAYER_REGEN_ENABLED", function()
    if AC.pending then
        AC.pending = false
        AC.Layout()
    end
end)

-- frame: a frame that takes the mouse but should still move the window
-- when dragged (its clicks keep working). allow(): optional, false where
-- a drag on it should not move the window.
function UI.DragsWindow(frame, how, allow)
    if not (frame and frame.RegisterForDrag) then return end
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function()
        if allow and not allow() then return end
        UI.StartMove(how)
    end)
    frame:SetScript("OnDragStop", function() UI.StopMove() end)
end
UI.DragsWindow(copyFrame, "room")

-- the move hand over a part that moves the window
local function MoveCursor(on)
    if on then
        if SetCursor then pcall(SetCursor, "UI_MOVE_CURSOR") end
    elseif ResetCursor then
        pcall(ResetCursor)
    end
end

-- =========================================================
-- The status line: messages show for a while, then the view's hint
-- returns. It sits on its own frame above every view, at the window's foot
-- (UI_StudyLight.lua places it).
-- =========================================================
do
    local bar = CreateFrame("Frame", nil, copyFrame)
    bar:SetFrameLevel(copyFrame:GetFrameLevel() + 150)
    bar:SetHeight(16)
    bar:SetPoint("BOTTOMLEFT", 28, 8)
    bar:SetPoint("BOTTOMRIGHT", -28, 8)
    UI.statusBar = bar
    local shade = bar:CreateTexture(nil, "BACKGROUND")
    shade:SetTexture(UI.SOLID_TEX)
    shade:SetVertexColor(0, 0, 0, 0.55)
    shade:SetPoint("TOPLEFT", -6, 3)
    shade:SetPoint("BOTTOMRIGHT", 6, -3)
    shade:Hide()
    bar.shade = shade
    local status = UI.BookText(bar, "OVERLAY", "body", 12)
    -- (1.0.1: on a ledger the line keeps to the left page, so a long
    -- one wraps upward to a second line instead of running on)
    status:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    status:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("BOTTOM")
    status:SetWordWrap(true)
    if status.SetMaxLines then status:SetMaxLines(2) end
    status:SetShadowOffset(1, -1)
    status:SetShadowColor(0, 0, 0, 1)
    UI.statusText = status
end

local function ShowStatus(text)
    -- over the bare room a line gets a dark strip behind it; a leaf has
    -- its own paper, so there the line is the page's ink, with no shadow
    -- (1.0.0a: it was the room's light letters on the paper)
    local onRoom = UI.statusOnRoom and true or false
    local fs = UI.statusText
    fs:SetText((not onRoom and UI.InkText) and UI.InkText(text or "") or (text or ""))
    fs:SetShadowOffset(onRoom and 1 or 0, onRoom and -1 or 0)
    fs:SetShadowColor(0, 0, 0, onRoom and 1 or 0)
    if onRoom and text and text ~= "" then UI.statusBar.shade:Show() else UI.statusBar.shade:Hide() end
    -- (a page with a foot of its own makes room for the line: UI.statusWatch)
    for _, fn in ipairs(UI.statusWatch) do pcall(fn) end
end
UI.statusWatch = {}

function UI.SetStatus(msg, kind)
    local color = (kind == "error" and "ff6b6b") or (kind == "good" and "5cb85c") or "d8dee9"
    ShowStatus("|cff" .. color .. (msg or "") .. "|r")
    UI.statusUntil = GetTime() + 8
end

function UI.SetHint(msg)
    UI.hintText = msg or ""
    if not UI.statusUntil or GetTime() > UI.statusUntil then
        ShowStatus(UI.hintText ~= "" and ("|cff8f9ba8" .. UI.hintText .. "|r") or "")
    end
end

-- =========================================================
-- Views: the old pages that the 1.4 places lend (UI.content, the hidden
-- holder of UI_StudyLight.lua, is their home). `host`: another frame to fill.
-- =========================================================
UI.sections = {}

function UI.NewSection(key, title, hint, onShow, host)
    host = host or UI.content
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(host)
    f:Hide()
    ns.WatchFrame(f, "page " .. tostring(key))
    UI.sections[key] = { frame = f, title = title, hint = hint, onShow = onShow }
    return f
end

function UI.SetSectionOnShow(key, fn)
    if UI.sections[key] then UI.sections[key].onShow = fn end
end

-- An open book says so here (tests and other views read UI.bookMode)
function UI.SetBookMode(on)
    UI.bookMode = on and true or false
end
UI.SetBookMode(false)

function UI.ShowSection(key)
    local sec = UI.sections[key]
    if not sec then return end
    ns.state.section = key
    if key ~= "OPTIONS" then UI.lastNonOptions = key end
    -- the bookcase is part of the room: it stays behind an open leaf
    for k, s in pairs(UI.sections) do
        if k ~= key and k ~= "BOOK" then s.frame:Hide() end
    end
    local changed = not sec.frame:IsShown()
    if key ~= "BOOK" then
        UI.SetBookMode(false)
        -- (an open book goes back on its shelf first)
        if UI.ShelveBook then UI.ShelveBook() end
    end
    sec.frame:Show()
    -- 0.6.3: a short fade-in when you switch views (guarded)
    if changed and UIFrameFadeIn and ns.Get("bookMotion") then pcall(UIFrameFadeIn, sec.frame, 0.2, 0, 1) end
    UI.statusUntil = nil
    UI.SetHint(key ~= "BOOK" and sec.hint or "")
    if sec.onShow then sec.onShow() end
    -- (the first visit's guide and the one-time hints follow the views)
    ns.Notify("section", key)
end

-- =========================================================
-- Escape goes one step back: an open book closes to the shelf, a leaf
-- goes back to the study, and the bare room closes the window. The game
-- hides every shown frame listed in UISpecialFrames when Escape is
-- pressed, so a hidden helper frame is listed instead of the window, and
-- its OnHide decides. Nothing here is protected: it works in combat too.
-- =========================================================
UI.escapeSteps = {}
-- fn() returns true when it handled the key (first added, last asked)
function UI.OnEscape(fn) table.insert(UI.escapeSteps, 1, fn) end

-- Retold's own menus and popups that Escape closes by itself (they
-- are in UISpecialFrames too, listed after the helper frame below, so
-- they are still shown when it asks). When Escape closes one of them,
-- that is the whole step: nothing behind it moves.
local ESC_POPUPS = { "RetoldMenu", "RetoldBookMenu", "RetoldCopyBoxFrame", "RetoldFigureFrame",
    "RetoldFixNamesFrame", "RetoldSceneFrame", "RetoldViewerPathFrame", "RetoldWayFrame",
    "RetoldAskLineFrame", "RetoldPromptFrame", "RetoldSkillTemplateFrame", "RetoldStoryImportFrame",
    "RetoldTellRicherFrame", "RetoldLetters" }
local function PopupClosing()
    for _, name in ipairs(ESC_POPUPS) do
        local f = _G[name]
        -- (a popup laid inside another frame, the way map in the book's drawer, is none)
        if f and f.IsShown and f:IsShown() and not f.hostedIn then return true end
    end
    return false
end

function UI.EscapeBack()
    if PopupClosing() then return true end
    for _, fn in ipairs(UI.escapeSteps) do
        local ok, handled = pcall(fn)
        if ok and handled then return true end
    end
    if ns.state.section and ns.state.section ~= "BOOK" and not UI.openedDirect then
        UI.ShowSection("BOOK")
        return true
    end
    return false
end

do
    local esc = CreateFrame("Frame", "RetoldEscFrame", UIParent)
    esc:Hide()
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldEscFrame") end
    copyFrame:HookScript("OnShow", function() esc:Show() end)
    copyFrame:HookScript("OnHide", function() esc:Hide() end)
    esc:SetScript("OnHide", function(self)
        -- hidden with the whole interface (Alt+Z), or by the window closing
        if self:IsShown() or not copyFrame:IsShown() then return end
        if UI.EscapeBack() then
            C_Timer.After(0, function() if copyFrame:IsShown() then esc:Show() end end)
        else
            copyFrame:Hide()
        end
    end)
    UI.escFrame = esc
end

-- =========================================================
-- 0.8.2: one x at a time. A page, an open book and the close-up shelf
-- each have their own brass x that steps back, as Escape does; the
-- window's own x (the rail's, UI_BookmarkRail.lua) shows only in the bare study. A view
-- that stands in front of the study says so with UI.AddInsideView(fn),
-- fn() true while it is open, and calls UI.SyncCloseButton() when it
-- opens or closes.
-- =========================================================
UI.insideViews = {}
function UI.AddInsideView(fn) table.insert(UI.insideViews, fn) end

function UI.InsideView()
    if ns.state.section and ns.state.section ~= "BOOK" then return true end
    for _, fn in ipairs(UI.insideViews) do
        local ok, open = pcall(fn)
        if ok and open then return true end
    end
    return false
end

function UI.SyncCloseButton()
    local x = UI.closeBtn
    if not x then return end
    local inside = UI.InsideView()
    -- (Pass 1e: on every place and open book too, over the book, and it
    -- closes Retold; the spread has no close of its own any more)
    local SP = UI.spread
    local onBook = SP and SP.IsShown and SP.IsShown() or false
    x:SetShown(onBook or not inside)
    if onBook and SP.frame then
        pcall(x.SetFrameLevel, x, math.max(x.homeLevel or x:GetFrameLevel(), (SP.frame:GetFrameLevel() or 0) + 900))
    elseif x.homeLevel then
        pcall(x.SetFrameLevel, x, x.homeLevel)
    end
    x.homeLevel = x.homeLevel or (not onBook and x:GetFrameLevel()) or nil
    if x.lastInside ~= inside then
        x.lastInside = inside
        ns.Debug("ui", "window x " .. (inside and "hidden: a page or book is open" or "shown: the study"))
    end
    if UI.book and UI.book.SyncBar then UI.book.SyncBar() end
end
ns.Listen("section", function() UI.SyncCloseButton() end)

-- (1.4 Round A) The window is never without a close: the rail makes the
-- brass x on its row (UI_BookmarkRail.lua); if the rail did not build, the
-- old corner x is made here at `level`, and a test build says so.
function UI.EnsureCloseButton(level)
    if UI.closeBtn then return UI.closeBtn end
    local R = UI.rail
    if R and R.Build then pcall(R.Build) end
    if UI.closeBtn then return UI.closeBtn end
    local x = UI.CloseButton(UI.frame)
    if level then pcall(x.SetFrameLevel, x, level) end
    x:SetPoint("TOPRIGHT", -8, -8)
    x.tipTitle = "Close Retold"
    x.tipText = nil
    x:SetScript("OnClick", function() UI.frame:Hide() end)
    UI.closeBtn = x
    if UI.Loud then UI.Loud("window close", "the rail did not build: the corner x") end
    if ns.SelfCheckNote then ns.SelfCheckNote("window close", "corner (no rail)") end
    UI.SyncCloseButton()
    return x
end
UI.frame:HookScript("OnShow", function() UI.EnsureCloseButton((UI.frame:GetFrameLevel() or 40) + 170) end)
copyFrame:HookScript("OnShow", function() UI.SyncCloseButton() end)

-- Close shortly after a copy so the game's own Ctrl+C finishes first
copyFrame:SetScript("OnUpdate", function(self, elapsed)
    if self.closeDelay then
        self.closeDelay = self.closeDelay - elapsed
        if self.closeDelay <= 0 then
            self.closeDelay = nil
            self:Hide()
        end
    end
    if UI.statusUntil and GetTime() > UI.statusUntil then
        UI.statusUntil = nil
        UI.SetHint(UI.hintText)
    end
end)

-- =========================================================
-- Resizable, remembered window
-- Drag the corner grip to resize; right-click it to reset size and place.
-- copyFrame is a plain (non-secure) frame, so this is safe in combat.
-- =========================================================
UI.reflowHooks = {}
function UI.AddReflow(fn) table.insert(UI.reflowHooks, fn) end
-- (1.4 Round A) a book face the game took late changes every word's width:
-- the shown window lays its rows out again
ns.Listen("fontLoaded", function()
    if UI.frame and UI.frame:IsShown() then for _, fn in ipairs(UI.reflowHooks) do pcall(fn) end end
end)

do
    -- 1.4 (package 2G): the window's own scale. On a small screen or at a
    -- high interface scale even the smallest window and its rail may not
    -- fit: the window is then drawn smaller, just enough, never above 1.
    -- Every size and place below is in the window's own units, so the
    -- screen is measured in them too (Room).
    UI.FIT_MARGIN = 20
    UI.windowScale = 1
    local function ScreenSize()
        local w = UIParent and UIParent:GetWidth()
        local h = UIParent and UIParent:GetHeight()
        w, h = tonumber(w), tonumber(h)
        if not w or w <= 0 then w = 1600 end
        if not h or h <= 0 then h = 1000 end
        return w, h
    end
    function UI.FitScale()
        local sw, sh = ScreenSize()
        -- (a screen that can't really be measured, under any real game's
        -- smallest, leaves the window at its own size)
        if sw < 400 or sh < 300 then return 1 end
        local s = math.min(1, sw / (UI.MIN_W + UI.FIT_MARGIN), sh / (UI.MIN_H + UI.RAIL_REACH + UI.FIT_MARGIN))
        return math.floor(s * 1000) / 1000
    end
    local function ApplyScale()
        local s = UI.FitScale()
        if s ~= UI.windowScale then
            local was = UI.windowScale
            UI.windowScale = s
            if copyFrame.SetScale then pcall(copyFrame.SetScale, copyFrame, s) end
            local sw, sh = ScreenSize()
            ns.Debug("ui", string.format("window scale %.3f (was %.3f): screen %dx%d", s, was, math.floor(sw + 0.5), math.floor(sh + 0.5)))
        end
        return s
    end
    UI.ApplyWindowScale = ApplyScale
    local function Room()
        local sw, sh = ScreenSize()
        local s = UI.windowScale or 1
        return sw / s, sh / s
    end

    -- (1.4: the biggest window is the screen less the rail; Pass 1: the
    -- rail stands above the top edge, so it is taken off the height)
    local function MaxSize()
        local w, h = Room()
        return math.max(UI.MIN_W, math.floor(w - 40)), math.max(UI.MIN_H, math.floor(h - 40 - UI.RAIL_REACH))
    end

    local function ApplyBounds()
        local mw, mh = MaxSize()
        if copyFrame.SetResizeBounds then
            copyFrame:SetResizeBounds(UI.MIN_W, UI.MIN_H, mw, mh)
        end
    end

    copyFrame:SetResizable(true)
    ApplyBounds()
    if copyFrame.SetClampedToScreen then copyFrame:SetClampedToScreen(true) end
    -- 1.4: the clamp counts the rail outside the window (Pass 1: above the
    -- top edge; a positive top inset reaches past the frame, as the tale's
    -- 24 on top does; the "rail edge" self-check line proves it after a drag)
    if copyFrame.SetClampRectInsets then pcall(copyFrame.SetClampRectInsets, copyFrame, 0, 0, UI.RAIL_REACH, 0) end

    local function ReflowNow()
        for _, fn in ipairs(UI.reflowHooks) do pcall(fn) end
    end
    -- 0.5.0: OnSizeChanged fires for every pixel while you drag; lay the
    -- window out once per frame (and once more when the drag ends)
    local reflowFrame = CreateFrame("Frame")
    reflowFrame:Hide()
    reflowFrame:SetScript("OnUpdate", function(self)
        self:Hide()
        ReflowNow()
    end)
    local function Reflow() reflowFrame:Show() end
    UI.Reflow = ReflowNow
    -- 0.8.2: while you drag the corner the window is laid out in the same
    -- frame it changes size in (the drag sets the size once a frame), so
    -- the painting and what lies on it never show one frame apart
    local function ReflowAtOnce()
        reflowFrame:Hide()
        ReflowNow()
    end

    -- the height always follows the width (the painting's shape)
    local function ClampSize(w)
        local mw, mh = MaxSize()
        w = math.min(math.max(tonumber(w) or UI.WINDOW_W, UI.MIN_W), mw, mh * UI.ASPECT)
        w = math.max(w, UI.MIN_W)
        return math.floor(w), math.floor(w / UI.ASPECT + 0.5)
    end

    -- The size of a window nobody has sized yet: its share of the screen's
    -- width (never under the smallest window, never over the screen)
    -- (1.4: WINDOW_W, or the share where that is wider)
    function UI.DefaultSize()
        local sw = UIParent and UIParent:GetWidth()
        if type(sw) ~= "number" or sw <= 200 then return ClampSize(UI.WINDOW_W) end
        return ClampSize(math.max(UI.WINDOW_W, sw * UI.DEFAULT_SHARE))
    end

    local function SaveSize()
        if not RetoldDB then return end
        RetoldDB.frameW, RetoldDB.frameH = ClampSize(copyFrame:GetWidth(), copyFrame:GetHeight())
    end

    -- A saved place that is off screen now (another resolution or UI
    -- scale) is pulled back so the whole title bar can be reached
    local function ClampPlace(x, y, w, h)
        local sw, sh = Room()
        x = math.min(math.max(tonumber(x) or 0, 0), math.max(0, sw - w))
        -- (a window saved against the screen's top comes down by the row of
        -- tabs above it)
        y = math.min(math.max(tonumber(y) or sh, h), sh - UI.RAIL_REACH)
        return math.floor(x), math.floor(y)
    end

    local function StopSizing()
        if not UI.sizing then return end
        UI.sizing = false
        if copyFrame.SetUserPlaced then pcall(copyFrame.SetUserPlaced, copyFrame, false) end
        SaveSize()
        UI.SavePosition()
        ReflowNow()
        if UI.rail and UI.rail.LogEdge then pcall(UI.rail.LogEdge, "resize") end
    end
    UI.StopSizing = StopSizing

    copyFrame:HookScript("OnSizeChanged", Reflow)
    copyFrame:HookScript("OnHide", function()
        StopSizing()
        if UI.moving then UI.StopMove() end
    end)
    -- The size and place a window is shown at (on open, and again when the
    -- screen's size or the interface scale changes). A size saved by 1.3
    -- below the new floor comes back at the floor in the 1.6 shape; a place
    -- near an edge comes back with the whole rail on the screen. The saved
    -- size is left as it was until the player resizes. Writes the
    -- "window restored" line: what was saved, what is shown, and where the
    -- rail's right edge lands on the screen.
    local function Restore(why)
        ApplyScale()
        ApplyBounds()
        local w, h = copyFrame:GetWidth(), copyFrame:GetHeight()
        local savedW, savedH = RetoldDB and RetoldDB.frameW, RetoldDB and RetoldDB.frameH
        local savedX, savedY = RetoldDB and RetoldDB.frameX, RetoldDB and RetoldDB.frameY
        if savedW and savedH then
            w, h = ClampSize(savedW, savedH)
            copyFrame:SetSize(w, h)
        elseif not UI.sizing then
            -- (a size you chose is kept as it is; only a window never sized
            -- follows the screen)
            w, h = UI.DefaultSize()
            copyFrame:SetSize(w, h)
        else
            w, h = ClampSize(w)
            copyFrame:SetSize(w, h)
        end
        local rw, rh = Room()
        local x, y
        if savedX and savedY then
            x, y = ClampPlace(savedX, savedY, w, h)
            RetoldDB.frameX, RetoldDB.frameY = x, y
            copyFrame:ClearAllPoints()
            copyFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        else
            -- (never placed: centred, as the window opens)
            x, y = math.floor((rw - w) / 2), math.floor((rh + h) / 2)
        end
        local s = UI.windowScale or 1
        local sh = select(2, ScreenSize())
        local railTop = math.floor((y + UI.RAIL_REACH) * s + 0.5)
        local line = string.format("%s: saved %s at %s, shown %dx%d at %d,%d, rail top edge %d of screen %d, scale %.3f",
            tostring(why), (savedW and savedH) and string.format("%dx%d", savedW, savedH) or "none",
            (savedX and savedY) and string.format("%d,%d", savedX, savedY) or "none",
            w, h, x, y, railTop, math.floor(sh + 0.5), s)
        UI.restoreLine = line
        ns.Debug("ui", "window restored " .. line)
        if ns.SelfCheckNote then ns.SelfCheckNote("window restored", line) end
        ReflowNow()
    end
    UI.RestoreWindow = Restore
    copyFrame:HookScript("OnShow", function() Restore("open") end)
    -- the same clamp when the screen changes under an open window
    ns.On({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }, function(event)
        if copyFrame:IsShown() then
            Restore(event == "UI_SCALE_CHANGED" and "interface scale" or "screen size")
        else
            ApplyScale()
            ApplyBounds()
        end
    end)

    function UI.ResetWindow()
        copyFrame:SetSize(UI.DefaultSize())
        copyFrame:ClearAllPoints()
        copyFrame:SetPoint("CENTER")
        if RetoldDB then
            RetoldDB.frameW, RetoldDB.frameH = nil, nil
            RetoldDB.frameX, RetoldDB.frameY = nil, nil
        end
        ReflowNow()
        UI.SetStatus("Window size and position reset.", "good")
    end

    local grip = CreateFrame("Button", "RetoldResizeGrip", copyFrame)
    UI.resizeGrip = grip
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(copyFrame:GetFrameLevel() + 160)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:RegisterForClicks("RightButtonUp")
    -- 0.6.1: the window follows the cursor itself instead of the engine's
    -- StartSizing, which jumped (to the max size, or by the clamp offset)
    -- on the first frame. The top-left stays pinned; only the bottom-right
    -- corner moves, by exactly as far as the cursor moved.
    local drag
    local function Cursor()
        local x, y = GetCursorPosition()
        local scale = copyFrame:GetEffectiveScale() or 1
        return (x or 0) / scale, (y or 0) / scale
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or UI.moving then return end
        UI.PinTopLeft()
        local cx, cy = Cursor()
        drag = { x = cx, y = cy, w = copyFrame:GetWidth(), h = copyFrame:GetHeight() }
        UI.sizing = true
    end)
    grip:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then drag = nil; StopSizing() end
    end)
    grip:SetScript("OnUpdate", function()
        if not UI.sizing or not drag then return end
        -- A release the grip never saw (mouse let go over another frame or
        -- outside the game) must not leave the window stuck to the cursor
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
            drag = nil
            StopSizing()
            return
        end
        local cx, cy = Cursor()
        local w, h = ClampSize(math.max(drag.w + (cx - drag.x), (drag.h + (drag.y - cy)) * UI.ASPECT))
        if math.abs(w - copyFrame:GetWidth()) >= 1 or math.abs(h - copyFrame:GetHeight()) >= 1 then
            copyFrame:SetSize(w, h)
            ReflowAtOnce()
        end
    end)
    grip:SetScript("OnClick", function() UI.ResetWindow() end)
    grip:SetScript("OnEnter", function(self)
        UI.Tooltip(self, "|cffffd100Resize|r")
    end)
    grip:SetScript("OnLeave", UI.HideTooltip)
end

-- =========================================================
-- 0.8.1: a frame you can grab. A band of `edge` pixels all round the
-- window, drawn as dark wood with a thin brass line, takes the mouse
-- over everything but the close and resize buttons and moves the window
-- (the move hand shows over it). With Alt held, a cover over the whole
-- window does the same, even over pages and buttons.
-- =========================================================
do
    local EDGE = 10
    UI.EDGE = EDGE
    local level = copyFrame:GetFrameLevel() + 149
    -- top, bottom, left, right
    local sides = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }
    UI.edges = {}
    for i, sd in ipairs(sides) do
        local b = CreateFrame("Frame", nil, copyFrame)
        b:SetFrameLevel(level)
        if i <= 2 then
            b:SetPoint(sd[1], copyFrame, sd[1], 0, 0)
            b:SetPoint(sd[2], copyFrame, sd[2], 0, 0)
            b:SetHeight(EDGE)
        else
            b:SetPoint(sd[1], copyFrame, sd[1], 0, -EDGE)
            b:SetPoint(sd[2], copyFrame, sd[2], 0, EDGE)
            b:SetWidth(EDGE)
        end
        local wood = b:CreateTexture(nil, "BACKGROUND")
        wood:SetAllPoints(b)
        wood:SetTexture(UI.SOLID_TEX)
        wood:SetVertexColor(0.10, 0.065, 0.04, 1)
        -- the brass line on the inner side
        local line = b:CreateTexture(nil, "ARTWORK")
        line:SetTexture(UI.SOLID_TEX)
        line:SetVertexColor(0.62, 0.48, 0.24, 0.85)
        if i == 1 then
            line:SetPoint("BOTTOMLEFT", EDGE - 1, 0); line:SetPoint("BOTTOMRIGHT", -(EDGE - 1), 0); line:SetHeight(1)
        elseif i == 2 then
            line:SetPoint("TOPLEFT", EDGE - 1, 0); line:SetPoint("TOPRIGHT", -(EDGE - 1), 0); line:SetHeight(1)
        elseif i == 3 then
            line:SetPoint("TOPRIGHT"); line:SetPoint("BOTTOMRIGHT"); line:SetWidth(1)
        else
            line:SetPoint("TOPLEFT"); line:SetPoint("BOTTOMLEFT"); line:SetWidth(1)
        end
        UI.DragsWindow(b, "frame")
        b:SetScript("OnEnter", function() MoveCursor(true) end)
        b:SetScript("OnLeave", function() MoveCursor(false) end)
        UI.edges[i] = b
    end

    -- Alt + drag: shown only while Alt is held over the window
    local alt = CreateFrame("Frame", nil, copyFrame)
    alt:SetAllPoints(copyFrame)
    alt:SetFrameLevel(copyFrame:GetFrameLevel() + 165)
    alt:Hide()
    alt:EnableMouse(true)
    alt:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then UI.StartMove("Alt") end
    end)
    alt:SetScript("OnMouseUp", function() UI.StopMove() end)
    alt:SetScript("OnHide", function() if UI.moving == "Alt" then UI.StopMove() end end)
    UI.altMover = alt
    local watch = CreateFrame("Frame", nil, copyFrame)
    watch:SetScript("OnUpdate", function()
        local held = IsAltKeyDown and IsAltKeyDown() and true or false
        if held and not alt:IsShown() and copyFrame:IsMouseOver() then
            alt:Show()
            MoveCursor(true)
        elseif not held and alt:IsShown() then
            -- a move under way ends when the mouse lets go, not with Alt
            if UI.moving ~= "Alt" then
                alt:Hide()
                MoveCursor(false)
            end
        end
        -- a release the cover never saw must not leave the window stuck
        if UI.moving == "Alt" and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
            UI.StopMove()
            if not held then alt:Hide() MoveCursor(false) end
        end
    end)
end

-- =========================================================
-- Opening and closing
-- =========================================================
-- The study is home (the RP button and /rp open on it); "BOOK" is the
-- room with its bookcase
function UI.DefaultSection()
    return "BOOK"
end

function Retold_Open(note, section)
    -- 1.1.0: while Retold is dormant the study waits for Begin my
    -- chronicle: the welcome's card comes instead (Options stay reachable)
    -- (1.4: Options as a place on the open book opens the window under
    -- them, UI_WaysIn.lua: the same pass as the old Options page)
    if ns.Dormant() and section ~= "OPTIONS"
        and not (UI.waysIn and UI.waysIn.passDormant) and UI.OpenSetup then
        UI.OpenSetup()
        return
    end
    UI.EnsureOptions()
    copyFrame.closeDelay = nil
    copyFrame.openedAt = GetTime()
    -- (1.4: a leaf that is gone, such as the old Copy page, opens the default)
    if section and not UI.sections[section] then section = nil end
    copyFrame:Show()
    UI.ShowSection(section or UI.DefaultSection())
end

function Retold_Toggle()
    if copyFrame:IsShown() then
        copyFrame:Hide()
    else
        -- 1.4: "The book button opens" (Options > General) decides the first view
        if UI.OpenFirstView and UI.OpenFirstView() then return end
        Retold_Open("")
    end
end
