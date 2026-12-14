local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The main window (0.8.0: split out of UI_Shell.lua). Part 7: the window
-- is one room (UI_Room.lua paints it), so this file keeps only the frame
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
UI.ASPECT = (UI.ROOM_THEME and UI.ROOM_THEME.aspect) or 1.6
UI.DEFAULT_W, UI.MIN_W = 928, 768
UI.DEFAULT_SHARE = 0.47
UI.DEFAULT_H, UI.MIN_H = math.floor(UI.DEFAULT_W / UI.ASPECT + 0.5), math.floor(UI.MIN_W / UI.ASPECT + 0.5)

local copyFrame = CreateFrame("Frame", "RetoldFrame", UIParent, UI.BACKDROP)
ns.WatchFrame(copyFrame, "window")
UI.frame = copyFrame
copyFrame:SetSize(UI.DEFAULT_W, UI.DEFAULT_H)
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
-- returns. It sits on its own frame above every view; UI_Room.lua puts it
-- at the foot of the room or of the open leaf.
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
    local status = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
-- Views. The Library ("BOOK") is the room itself; every other view opens
-- as a leaf in front of the dimmed room (UI_Room.lua makes UI.content,
-- the part of the leaf a view fills). `host`: another frame to fill.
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

-- 0.8.1 part 5: the leaf a section is written on ("paper", or "journal":
-- the ledger open on the desk; UI.SetLeafLook in UI_Room.lua)
function UI.SetSectionLook(key, look)
    if UI.sections[key] then UI.sections[key].look = look end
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
    if key == "COPY" and not ns.RpCopyOn() then key = "BOOK" end
    local sec = UI.sections[key]
    if not sec then return end
    ns.state.section = key
    if key ~= "OPTIONS" then UI.lastNonOptions = key end
    -- opened straight on Copy: once you go elsewhere, Escape steps back again
    if key ~= "COPY" then UI.openedDirect = nil end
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
    -- the room dims and the leaf comes forward (or steps aside for the room)
    if UI.ShowLeaf then UI.ShowLeaf(key ~= "BOOK" and sec or nil) end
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
        if f and f.IsShown and f:IsShown() then return true end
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
-- window's own x (UI_Room.lua) shows only in the bare study. A view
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
    x:SetShown(not inside)
    if x.lastInside ~= inside then
        x.lastInside = inside
        ns.Debug("ui", "window x " .. (inside and "hidden: a page or book is open" or "shown: the study"))
    end
    if UI.book and UI.book.SyncBar then UI.book.SyncBar() end
end
ns.Listen("section", function() UI.SyncCloseButton() end)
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

do
    local function MaxSize()
        local w = (UIParent and UIParent:GetWidth()) or 1600
        local h = (UIParent and UIParent:GetHeight()) or 1000
        return math.max(UI.MIN_W, math.floor(w - 40)), math.max(UI.MIN_H, math.floor(h - 40))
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
        w = math.min(math.max(tonumber(w) or UI.DEFAULT_W, UI.MIN_W), mw, mh * UI.ASPECT)
        w = math.max(w, UI.MIN_W)
        return math.floor(w), math.floor(w / UI.ASPECT + 0.5)
    end

    -- The size of a window nobody has sized yet: its share of the screen's
    -- width (never under the smallest window, never over the screen)
    function UI.DefaultSize()
        local sw = UIParent and UIParent:GetWidth()
        if type(sw) ~= "number" or sw <= 200 then return ClampSize(UI.DEFAULT_W) end
        return ClampSize(sw * UI.DEFAULT_SHARE)
    end

    local function SaveSize()
        if not RetoldDB then return end
        RetoldDB.frameW, RetoldDB.frameH = ClampSize(copyFrame:GetWidth(), copyFrame:GetHeight())
    end

    -- A saved place that is off screen now (another resolution or UI
    -- scale) is pulled back so the whole title bar can be reached
    local function ClampPlace(x, y, w, h)
        local sw = (UIParent and UIParent:GetWidth()) or 1600
        local sh = (UIParent and UIParent:GetHeight()) or 1000
        x = math.min(math.max(tonumber(x) or 0, 0), math.max(0, sw - w))
        y = math.min(math.max(tonumber(y) or sh, h), sh)
        return math.floor(x), math.floor(y)
    end

    local function StopSizing()
        if not UI.sizing then return end
        UI.sizing = false
        if copyFrame.SetUserPlaced then pcall(copyFrame.SetUserPlaced, copyFrame, false) end
        SaveSize()
        UI.SavePosition()
        ReflowNow()
    end
    UI.StopSizing = StopSizing

    copyFrame:HookScript("OnSizeChanged", Reflow)
    copyFrame:HookScript("OnHide", function()
        StopSizing()
        if UI.moving then UI.StopMove() end
    end)
    copyFrame:HookScript("OnShow", function()
        ApplyBounds()
        local w, h = copyFrame:GetWidth(), copyFrame:GetHeight()
        if RetoldDB and RetoldDB.frameW and RetoldDB.frameH then
            w, h = ClampSize(RetoldDB.frameW, RetoldDB.frameH)
            copyFrame:SetSize(w, h)
        elseif not UI.sizing then
            -- (a size you chose is kept as it is; only a window never sized
            -- follows the screen)
            w, h = UI.DefaultSize()
            copyFrame:SetSize(w, h)
        end
        if RetoldDB and RetoldDB.frameX and RetoldDB.frameY then
            local x, y = ClampPlace(RetoldDB.frameX, RetoldDB.frameY, w, h)
            RetoldDB.frameX, RetoldDB.frameY = x, y
            copyFrame:ClearAllPoints()
            copyFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        end
        ReflowNow()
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
    -- chronicle: the welcome starts instead (Options stay reachable, and
    -- the welcome itself opens the study: UI.welcome.opening)
    if ns.Dormant() and section ~= "OPTIONS" and not (UI.welcome and UI.welcome.opening) and UI.OpenSetup then
        UI.OpenSetup()
        return
    end
    UI.EnsureOptions()
    UI.DisarmCtrlCopy()
    copyFrame.closeDelay = nil
    copyFrame.openedAt = GetTime()
    ns.state.activeNote = note or ""
    ns.state.isExpanded = false
    if section == "COPY" and not ns.RpCopyOn() then section = nil end
    -- opened straight on Copy (its key): Escape closes the window, as the
    -- quick copy always did. Every other leaf steps back to the study.
    UI.openedDirect = (section == "COPY") or nil
    copyFrame:Show()
    UI.ShowSection(section or UI.DefaultSection())
end

function Retold_Toggle()
    if copyFrame:IsShown() then
        copyFrame:Hide()
    else
        Retold_Open("")
    end
end
