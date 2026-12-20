local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The way map, the window (0.8.1, the living map). One paper window in
-- two sizes:
--  * full (1.0): the map fills the window. "Places, in order" and "The
--    party" are drawers on its edges, closed until pulled; brass +, - and
--    Fit and a "?" card sit in its corners (UI_MapDrawers.lua). Above the
--    map one tab per floor or zone the way crossed, under it Play, the
--    time bar, the time and the speed.
--  * small, beside the open book: just the map and a slim strip (Play,
--    grow, close). It follows the book's pages (UI_MapBook.lua).
-- The corner button and a double click on the ribbon switch the size;
-- the window grows and shrinks, it never jumps. The size chosen beside
-- the book and the small map's spot are remembered (RetoldDB.mapView,
-- a remembered view, not a setting).
--
-- UI.OpenWay(adv, opts): opts.lit = text whose places are lit (the
-- book's open pages), opts.story = the story being read (its chapter
-- emblems go in the boss medallions), opts.beside = opened from the book.
-- The map layer is UI_MapDraw.lua, what is drawn UI_MapView.lua, the
-- replay and every motion UI_MapReplay.lua; all share UI.wayMap (Mp).
-- The window has ONE OnUpdate (Mp.Wake), set only while something plays,
-- eases or is watched live.
-- =========================================================
local Mp = UI.wayMap or {}
UI.wayMap = Mp

local W = ns.way
local floor, min, max = math.floor, math.min, math.max
local PAD, TOP, FOOT = 16, 70, 50
Mp.BIG_MOST = 1.5      -- 1.0: the large map grows up to this many times its drawing's size
local ASPECT = Mp.BASE_W / Mp.BASE_H
Mp.SMALL_W = 380
Mp.BESIDE_W = 300      -- 0.8.2: the map beside the book, inside the window
Mp.BESIDE_FOOT = 50    -- ... its caption (two lines) under the map
Mp.ASPECT = ASPECT
-- 1.0.1: Mp.host, a frame of another window the small map lies inside
-- (the short tale's scroll, UI_Tale.lua): no window of its own around it,
-- no buttons, no moving, no enlarging; the host leads where it stands.

-- 0.8.2: the full map has a party page only when the run has snapshots of
-- the party (or there is no run: here and now); a finished story without
-- them shows no live column
function Mp.HasPartyPage()
    return not Mp.adv or (Mp.snaps and #Mp.snaps > 0) or false
end

local f, playBtn, track, thumb, timeText, speedBtn, sizeBtn, closeBtn
Mp.tabs = {}

-- the remembered view
local function View()
    if not RetoldDB then return {} end
    if type(RetoldDB.mapView) ~= "table" then RetoldDB.mapView = {} end
    return RetoldDB.mapView
end
Mp.SavedView = View

-- =========================================================
-- The layout of a size: every measure of the window
-- =========================================================
local function Screen()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if not (w and w > 200) then w = GetScreenWidth and GetScreenWidth() or 1366 end
    if not (h and h > 200) then h = floor(w / 1.78) end
    return w, h
end

-- Where the small map goes: its remembered spot, else beside the main
-- window on the side with more room, else over its lower corner
local function Dock(w, h)
    local sw, sh = Screen()
    -- 0.8.2: beside the book the map sits inside the window, in the room
    -- the book leaves on its left (UI_MapBook.lua makes it)
    -- (0.8.3: by the book's room, K.area, not the book itself: a closed
    -- book or one made smaller to keep its shape no longer fills it)
    local tome = UI.book and (UI.book.area or UI.book.tome)
    if Mp.beside and tome and tome:IsVisible() and tome:GetLeft() then
        local k = (tome:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        local top, bottom = tome:GetTop() * k, tome:GetBottom() * k
        return tome:GetLeft() * k - 10 - w / 2, (top + bottom) / 2
    end
    local v = View()
    if tonumber(v.sx) and tonumber(v.sy) and v.sx > 0 and v.sx < sw and v.sy > 0 and v.sy < sh then return v.sx, v.sy end
    local m = UI.frame
    if m and m.IsShown and m:IsShown() and m:GetLeft() then
        local k = (m:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        local left, right, bottom = m:GetLeft() * k, m:GetRight() * k, m:GetBottom() * k
        local cy = max(h / 2 + 10, bottom + h / 2 + 24)
        if sw - right >= w + 14 then return right + 8 + w / 2, cy end
        if left >= w + 14 then return left - 8 - w / 2, cy end
        return right - w / 2 - 18, cy
    end
    return sw - w / 2 - 30, h / 2 + 60
end

function Mp.Layout(size)
    local sw, sh = Screen()
    local L = { size = size }
    if size == "small" and Mp.host then
        L.stageW = floor((Mp.host:GetWidth() or 400) + 0.5)
        L.stageH = floor((Mp.host:GetHeight() or (L.stageW / ASPECT)) + 0.5)
        L.left, L.top, L.foot = 0, 0, 0
        L.w, L.h, L.cx, L.cy = L.stageW, L.stageH, 0, 0
        return L
    end
    if size == "small" then
        L.stageW = min(Mp.beside and (Mp.BESIDE_W - 16) or Mp.SMALL_W, sw - 40)
        L.stageH = floor(L.stageW / ASPECT + 0.5)
        L.left, L.top, L.foot = 8, 8, Mp.beside and Mp.BESIDE_FOOT or 34
        L.w, L.h = L.stageW + 16, L.stageH + L.top + L.foot
        L.cx, L.cy = Dock(L.w, L.h)
        return L
    end
    local availW, availH = sw - 30, sh - 50
    local maxH = availH - TOP - FOOT
    L.stageW = floor(max(320, min(Mp.BASE_W * Mp.BIG_MOST, availW - 2 * PAD, maxH * ASPECT)))
    L.stageH = floor(L.stageW / ASPECT + 0.5)
    L.left, L.top, L.foot = PAD, TOP, FOOT
    L.w, L.h = L.stageW + 2 * PAD, L.stageH + TOP + FOOT
    L.cx, L.cy = Mp.fullX or sw / 2, Mp.fullY or (sh / 2 + 10)
    -- (0.8.3 test: made large from the book, it lies over the book's
    -- window, not beside it with the pages showing past its edge)
    local m = UI.frame
    if Mp.beside and not Mp.fullX and m and m.IsVisible and m:IsVisible() and m:GetLeft() then
        local k = (m:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        local mx, my = (m:GetLeft() + m:GetRight()) / 2 * k, (m:GetTop() + m:GetBottom()) / 2 * k
        L.cx = max(L.w / 2 + 10, min(sw - L.w / 2 - 10, mx))
        L.cy = max(L.h / 2 + 10, min(sh - L.h / 2 - 10, my))
    end
    return L
end

-- Puts the window as a layout says (a tween passes layouts in between)
local function Arrange(L, moving)
    local small = L.size == "small"
    f:SetSize(L.w, L.h)
    f:ClearAllPoints()
    if Mp.host then
        f:SetPoint("TOPLEFT", Mp.host, "TOPLEFT", 0, 0)
    else
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", L.cx, L.cy)
    end
    Mp.stage:ClearAllPoints()
    Mp.stage:SetPoint("TOPLEFT", f, "TOPLEFT", L.left, -L.top)
    Mp.SizeStage(L.stageW, L.stageH, small and not Mp.host)
    if moving then return end
    Mp.small, Mp.L = small, L
    f.title:SetShown(not small)
    if not small and Mp.clickHint then Mp.ShowClickHint(false) end
    local book = small and Mp.beside
    timeText:SetShown(not small)
    speedBtn:SetShown(not small)
    track:SetShown(not small and Mp.adv ~= nil)
    -- (0.8.2: beside the book no Play: one caption says where we are)
    playBtn:SetShown(Mp.adv ~= nil and not book and not Mp.host)
    f.cap1:SetShown(book and true or false)
    f.cap2:SetShown(book and true or false)
    Mp.over.north:SetShown(not small or Mp.host ~= nil)
    Mp.ArrangeDrawers(small)
    playBtn:ClearAllPoints()
    playBtn:SetPoint("TOPLEFT", Mp.stage, "BOTTOMLEFT", 0, small and -6 or -10)
    playBtn:SetSize(small and 56 or 70, 22)
    closeBtn:ClearAllPoints()
    sizeBtn:ClearAllPoints()
    if book then
        f.cap1:ClearAllPoints()
        f.cap1:SetPoint("TOP", Mp.stage, "BOTTOM", 0, -5)
        f.cap1:SetWidth(L.stageW - 8)
        closeBtn:SetPoint("TOPRIGHT", Mp.stage, "BOTTOMRIGHT", 0, -24)
        sizeBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
        f.cap2:ClearAllPoints()
        f.cap2:SetPoint("LEFT", Mp.stage, "BOTTOMLEFT", 4, -34)
        f.cap2:SetPoint("RIGHT", sizeBtn, "LEFT", -6, 0)
    elseif small then
        closeBtn:SetPoint("TOPRIGHT", Mp.stage, "BOTTOMRIGHT", 0, -6)
        sizeBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    else
        closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -8)
        sizeBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    end
    closeBtn:SetShown(not Mp.host)
    sizeBtn:SetShown(not Mp.host)
    -- 0.8.2: a plate that says what it does
    local label = small and "Enlarge" or (Mp.beside and "Beside the book" or "Make small")
    UI.SetButtonLabels(sizeBtn, label)
    sizeBtn:SetSize(max(70, UI.ButtonWidth(sizeBtn) + 8), 22)
    sizeBtn.tipTitle = "|cffffd100" .. label .. "|r"
    sizeBtn.tipText = small and "The map large, with the party and the places beside it. A click anywhere on the small map does the same."
        or Mp.beside and "The map small again, beside the open book." or "Just the map, small. A double click on the ribbon does the same."
    track:ClearAllPoints()
    track:SetPoint("LEFT", playBtn, "RIGHT", 12, 0)
    track:SetSize(max(60, L.stageW - 70 - 12 - 118 - 10 - 44 - 8), 16)
    Mp.Tabs()
    Mp.Places()
    -- (what a size shows differs: the written moments are for the full map)
    if Mp.way and Mp.tab then
        Mp.tab.shownT = nil
        Mp.Show(Mp.T or 0, true)
    end
    Mp.Thumb()
end

-- 0.8.3: Enlarge from beside the book opens on the same spot: the party,
-- a little closer; back beside the book, the small map's own view again
local function Focus(from, to)
    local v = Mp.view
    if not (Mp.beside and from and from.size ~= to.size) then return end
    if to.size == "full" then
        Mp.smallView = { z = v.tz or v.z, fx = v.ox / Mp.cw, fy = v.oy / Mp.ch }
        if Mp.qx and Mp.qtab == Mp.tab then
            local r = 0.17
            Mp.ShowBox(Mp.qx - r, Mp.qy - r, Mp.qx + r, Mp.qy + r, 2)
        end
    elseif Mp.smallView then
        local sv = Mp.smallView
        Mp.smallView = nil
        v.tz, v.tox, v.toy, v.anchor, v.vx, v.vy = sv.z, sv.fx * Mp.cw, sv.fy * Mp.ch, nil, 0, 0
        Mp.Wake()
    end
end

-- Grows or shrinks to a size (0.3 s), then shows what that size has
function Mp.SetSize(size, now)
    local from, to = Mp.L, Mp.Layout(size)
    if not from or now or from.size == to.size then
        Arrange(to)
        Focus(from, to)
        return
    end
    -- what only the old size has leaves at once
    for _, b in ipairs(Mp.tabs) do b:Hide() end
    local keys = { "w", "h", "cx", "cy", "left", "top", "stageW", "stageH" }
    local mid = { size = to.size }
    Mp.Tween("size", 0.3, function(u)
        local e = Mp.EaseOut(u)
        for _, k in ipairs(keys) do mid[k] = from[k] + (to[k] - from[k]) * e end
        Arrange(mid, true)
    end, function()
        Arrange(to)
        Focus(from, to)
        if Mp.OnSize then Mp.OnSize(to.size) end
    end, to.size == "small" and "map shrinks" or "map grows")
end

function Mp.ToggleSize()
    Mp.SetSize(Mp.small and "full" or "small")
end

-- =========================================================
-- The one OnUpdate
-- =========================================================
local function Tick(self, dt)
    dt = min(dt or 0, 0.1)
    local busy = Mp.StepPlay(dt)
    busy = Mp.StepView(dt) or busy
    busy = Mp.StepTweens(dt) or busy
    if track.dragging then
        busy = true
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
            track.dragging = false
        else
            local s = track:GetEffectiveScale()
            if GetCursorPosition and s and s > 0 then
                local cx = GetCursorPosition() / s
                local left, w = track:GetLeft() or 0, track:GetWidth() or 1
                local u = max(0, min(1, (cx - left) / max(1, w)))
                if u ~= track.at then
                    track.at = u
                    Mp.Seek(Mp.RunOf(u * (Mp.way and Mp.way.len or 0)))
                end
            end
        end
    end
    if Mp.live and Mp.side:IsVisible() then
        busy = true
        self.wait = (self.wait or 0) - dt
        if self.wait <= 0 then
            self.wait = 2
            Mp.Side()
        end
    end
    -- (a tween's end may have started the replay, another tween or a view
    -- that eases somewhere)
    local v = Mp.view
    if v.tox or v.anchor or math.abs((v.tz or v.z) - v.z) > 0.002 then busy = true end
    if not busy and not Mp.playing and next(Mp.tweens) == nil then
        self.ticking = false
        self:SetScript("OnUpdate", nil)
    end
end

function Mp.Wake()
    if f and not f.ticking and f:IsShown() then
        f.ticking = true
        f:SetScript("OnUpdate", Tick)
    end
end

-- =========================================================
-- Making the window
-- =========================================================
local function Make()
    f = CreateFrame("Frame", "RetoldWayFrame", UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "way map")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetFrameLevel(50)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    local function DragStop(self)
        f:StopMovingOrSizing()
        local x, y = f:GetCenter()
        if not x then return end
        if Mp.small then
            local v = View()
            v.sx, v.sy = floor(x + 0.5), floor(y + 0.5)
        else
            Mp.fullX, Mp.fullY = x, y
        end
        if Mp.L then Mp.L.cx, Mp.L.cy = x, y end
    end
    f:SetScript("OnDragStart", function() if not Mp.host then f:StartMoving() end end)
    f:SetScript("OnDragStop", DragStop)
    UI.Skin(f, "tome")
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldWayFrame") end
    f.title = Mp.Text(f, "title", 20)
    f.title:SetPoint("TOP", 0, -12)
    f.title:SetJustifyH("CENTER")
    f.title:SetWordWrap(false)

    Mp.MakeStage(f)
    -- the ribbon moves the window, and a double click changes its size
    Mp.ribbon:RegisterForDrag("LeftButton")
    Mp.ribbon:SetScript("OnDragStart", function() if not Mp.host then f:StartMoving() end end)
    Mp.ribbon:SetScript("OnDragStop", DragStop)
    Mp.ribbon:SetScript("OnDoubleClick", function() if not Mp.host then Mp.ToggleSize() end end)

    closeBtn = UI.CloseButton(f)
    closeBtn:SetScript("OnClick", function() f:Hide() end)
    sizeBtn = UI.CreateSleekButton(f, 80, 22, "Enlarge", "tool")
    sizeBtn:SetScript("OnClick", function() Mp.ToggleSize() end)
    Mp.sizeBtn = sizeBtn

    -- 0.8.2: the caption beside the book: the chapter and its place, then
    -- its boss
    f.cap1 = Mp.Text(f, "title", 12)
    f.cap1:SetJustifyH("CENTER")
    f.cap1:SetWordWrap(false)
    f.cap2 = Mp.Text(f, "italic", 13)
    f.cap2:SetWordWrap(false)
    f.cap2:SetTextColor(0.43, 0.33, 0.23)
    Mp.cap1, Mp.cap2 = f.cap1, f.cap2

    playBtn = UI.CreateSleekButton(f, 70, 22, "Play", "tool")
    Mp.playBtn = playBtn
    playBtn.tipTitle, playBtn.tipText = "|cffffd100Play the way|r", "The quill writes the way again, from the start of the run to its end."
    playBtn:SetScript("OnClick", function() if Mp.playing then Mp.Pause() else Mp.Play() end end)
    track = CreateFrame("Button", nil, f)
    Mp.track = track
    local line = track:CreateTexture(nil, "ARTWORK")
    line:SetPoint("LEFT", 0, 0)
    line:SetHeight(2)
    line:SetColorTexture(0.23, 0.14, 0.08, 0.7)
    track.line = line
    -- 0.8.3: beside the book, the part of the run the pages have not
    -- reached yet is pencil (Play stops where the reading is)
    track.ahead = track:CreateTexture(nil, "ARTWORK")
    track.ahead:SetPoint("LEFT", line, "RIGHT", 0, 0)
    track.ahead:SetPoint("RIGHT", 0, 0)
    track.ahead:SetHeight(1)
    track.ahead:SetColorTexture(0.23, 0.14, 0.08, 0.25)
    thumb = track:CreateTexture(nil, "OVERLAY")
    Mp.Tile(thumb, "marks", "seal")
    thumb:SetSize(16, 16)
    track:SetScript("OnMouseDown", function(self) self.dragging, self.at = true, nil Mp.Pause() Mp.Wake() end)
    track:SetScript("OnMouseUp", function(self) self.dragging = false end)
    timeText = Mp.Text(f, "body", 13)
    timeText:SetPoint("LEFT", track, "RIGHT", 10, 0)
    timeText:SetWidth(118)
    speedBtn = UI.CreateSleekButton(f, 44, 22, "1x", "tool")
    Mp.speedBtn = speedBtn
    speedBtn:SetPoint("LEFT", timeText, "RIGHT", 8, 0)
    speedBtn.tipTitle, speedBtn.tipText = "|cffffd100Speed|r", "How fast the way is written: 1x, 2x or 4x."
    speedBtn:SetScript("OnClick", function()
        local at = 1
        for i, s in ipairs(Mp.SPEEDS) do if s == (Mp.speed or 1) then at = i end end
        Mp.speed = Mp.SPEEDS[at % #Mp.SPEEDS + 1]
        UI.SetButtonLabels(speedBtn, Mp.speed .. "x")
    end)
    -- 1.0: the drawers on the map's edges and the brass in its corners
    Mp.MakeDrawers(f)

    f:SetScript("OnHide", function()
        Mp.EndTweens(true)
        Mp.Pause()
        f.ticking = false
        f:SetScript("OnUpdate", nil)
        f:SetAlpha(1)
        UI.HideTooltip()
        Mp.ShowKey(false)
        if Mp.OnClosed then Mp.OnClosed() end
    end)
end

-- =========================================================
-- Tabs: one per floor or zone, in the order first reached
-- =========================================================
function Mp.Tabs()
    local way = Mp.way
    for _, b in ipairs(Mp.tabs) do b:Hide() end
    if not way or Mp.small or #way.tabs < 2 then return end
    local x = 0
    for i, t in ipairs(way.tabs) do
      -- (the book's map shows no floor the pages have not reached)
      if not (Mp.upTo and t.first and t.first > Mp.upTo) then
        local b = Mp.tabs[i]
        if not b then
            b = UI.CreateSleekButton(f, 120, 20, "", "tool")
            Mp.tabs[i] = b
        end
        UI.SetButtonLabels(b, t.name)
        local w = max(80, min(170, UI.ButtonWidth(b)))
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", Mp.stage, "TOPLEFT", x, 4)
        x = x + w + 6
        b.tipTitle = "|cffffd100" .. tostring(t.name) .. "|r"
        b.tipText = (t.kind == "floor") and "This floor of the dungeon. The line goes from boss to boss in the order you fought them (inside a dungeon the game does not tell where you stand)."
            or (t.kind == "sketch") and "The run's places in order." or "The way you went on this map."
        b:SetScript("OnClick", function() Mp.PickTab(i) end)
        if t == Mp.tab then b:LockHighlight() else b:UnlockHighlight() end
        b:Show()
      end
    end
end

function Mp.PickTab(i)
    local way = Mp.way
    local t = way and way.tabs[i]
    if not t then return end
    Mp.Pause()
    Mp.SetTab(t, true)
    Mp.Show(Mp.T or way.dur, true)
end

Mp.OnTab = function(tab)
    for i, b in ipairs(Mp.tabs) do
        if Mp.way and Mp.way.tabs[i] == tab then b:LockHighlight() else b:UnlockHighlight() end
    end
    Mp.note:SetShown(#tab.strokes == 0 and #tab.seals == 0)
end

-- =========================================================
-- The time bar, and what follows the moment
-- =========================================================
function Mp.Thumb()
    if not thumb then return end
    local way = Mp.way
    local w = track:GetWidth() or 1
    local u = (way and way.len and way.len > 0) and min(1, (Mp.S or 0) / way.len) or 1
    thumb:ClearAllPoints()
    thumb:SetPoint("CENTER", track, "LEFT", u * w, 0)
    timeText:SetText(Mp.Stamp(Mp.T or 0) .. " / " .. Mp.Stamp(way and way.dur or 0))
    local read = (Mp.upTo and way and way.len and way.len > 0) and min(1, Mp.EndS() / way.len) or 1
    track.line:SetWidth(max(1, read * w))
    track.ahead:SetShown(read < 1)
    playBtn.tipText = read < 1 and "The quill writes the way again, from the start of the run up to the pages you have read."
        or "The quill writes the way again, from the start of the run to its end."
end

Mp.OnMoment = function(T)
    if not Mp.playing then Mp.S = Mp.StoryOf(T) end
    Mp.Thumb()
    local seals = Mp.way and Mp.way.seals or {}
    local at = 0
    for i, s in ipairs(seals) do if s.t <= T then at = i end end
    if at ~= Mp.placeAt then
        Mp.placeAt = at
        for _, r in ipairs(Mp.placeRows) do if r:IsShown() then Mp.PlaceLook(r) end end
        -- (1.0: the party page's "Finished ..." follows the stop)
        if not Mp.live and Mp.side:IsShown() and Mp.way and Mp.way.finished and #Mp.way.finished > 0 then Mp.Side() end
    end
    -- the party page is written again only when its snapshot changes
    -- (the replay calls this on every frame)
    local hasSnaps = Mp.snaps and #Mp.snaps > 0
    if not Mp.live and Mp.side:IsShown() and (not hasSnaps or W.SnapAt(Mp.snaps, T) ~= Mp.sideSnap) then Mp.Side() end
end

Mp.OnPlay = function(on)
    if playBtn then UI.SetButtonLabels(playBtn, on and "Pause" or "Play") end
end

-- =========================================================
-- Opening
-- =========================================================
local function StoryOf(adv)
    if not (adv and adv.id and ns.GetStories) then return nil end
    for _, st in ipairs(ns.GetStories() or {}) do
        if type(st) == "table" and st.runId == adv.id then return st end
    end
    return nil
end

function UI.OpenWay(adv, opts)
    opts = opts or {}
    if not f then Make() end
    Mp.EndTweens(true)
    Mp.Pause()
    Mp.adv = type(adv) == "table" and adv or nil
    Mp.story = opts.story or StoryOf(Mp.adv)
    Mp.beside = opts.beside and true or false
    -- 1.0.1: inside another window (the short tale), or a window again
    local host = opts.host
    if host ~= Mp.host then
        Mp.host = host
        f:SetParent(host or UIParent)
        -- (1.4, wave 2: laid inside the book's drawer, the map takes the
        -- book's layer and is no popup of its own, so Escape puts the
        -- drawer away instead of wiping the map out of it)
        local strata = host and host.GetFrameStrata and host:GetFrameStrata()
        f:SetFrameStrata(strata or "FULLSCREEN_DIALOG")
        f.hostedIn = host
        if type(UISpecialFrames) == "table" then
            for i = #UISpecialFrames, 1, -1 do if UISpecialFrames[i] == "RetoldWayFrame" then table.remove(UISpecialFrames, i) end end
            if not host then table.insert(UISpecialFrames, "RetoldWayFrame") end
        end
        -- (1.0.1: inside a host the map is drawn on the host's own paper)
        if Mp.stage and Mp.stage.paper then Mp.stage.paper:SetShown(not host) end
        if host then
            f:SetFrameLevel((host:GetFrameLevel() or 1) + 4)
            if f.SetBackdropColor then f:SetBackdropColor(0, 0, 0, 0) end
            if f.SetBackdropBorderColor then f:SetBackdropBorderColor(0, 0, 0, 0) end
        else
            f:SetFrameLevel(50)
            UI.Skin(f, "tome")
        end
    end
    local way = Mp.BuildWay(Mp.adv, Mp.story)
    Mp.way = way
    -- 1.0: each stop's number, the same on the map and in its drawer
    for _, st in ipairs(Mp.Stops(way)) do st.m.stopN = st.n end
    Mp.BuildClock(way)
    Mp.lit = type(opts.lit) == "string" and (Mp.Named(way, opts.lit)) or nil
    -- opts.readText (the book's map): only what the pages read so far
    -- reach is shown; opts.readAll: the whole story has been read
    -- (0.8.3: opts.readT, the moment the pages read reach, when the book knows it)
    Mp.upTo = (type(opts.readText) == "string" and not opts.readAll) and (tonumber(opts.readT) or Mp.ReadT(way, opts.readText)) or nil
    Mp.snaps = Mp.adv and W.Snaps(Mp.adv) or {}
    Mp.roster = Mp.adv and ns.MergedRoster and ns.MergedRoster(Mp.adv.participants) or {}
    Mp.live = (not Mp.adv) or #Mp.snaps == 0
    Mp.pencil, Mp.told, Mp.tab, Mp.placeAt, Mp.partyLook, Mp.smallView = false, false, nil, nil, false, nil
    Mp.qx, Mp.qy, Mp.qtab, Mp.qtilt, Mp.qbob = nil, nil, nil, 0, 0
    Mp.speed = Mp.speed or 1
    for _, t in ipairs(way.tabs) do t.timeline, t.shownT, t.drawnT = nil, nil, nil end
    Mp.note:SetText(Mp.adv and "This run has no places or way to draw." or "Record a run, and its way is drawn here.")
    Mp.note:SetShown(#way.tabs == 0)
    f.title:SetText("The way" .. (Mp.adv and (": " .. ns.StripColors(tostring(Mp.adv.title or Mp.adv.instanceName or Mp.adv.zone or ""))) or ""))
    Mp.ribbon.text:SetText(Mp.adv and ns.StripColors(tostring(Mp.adv.instanceName or Mp.adv.zone or "")) or "")
    Mp.FitRibbon()
    f:Show()
    -- (1.0, the author: a book always opens with its map small beside it, even
    -- when the map was made large the last time; large only by a click)
    local size = opts.size or ((Mp.beside or Mp.host) and "small") or "full"
    Mp.L = nil
    Mp.SetSize(size, true)
    Mp.canvas.art:Hide()
    Mp.canvas.wash:Hide()
    if way.tabs[1] then Mp.SetTab(way.tabs[1]) else Mp.DrawTab({ kind = "plain", strokes = {}, seals = {}, medals = {}, marks = {}, notes = {} }) Mp.tab = nil end
    Mp.Tabs()
    Mp.Places()
    Mp.S, Mp.T = way.len, way.dur
    local motion = UI.motion.On()
    local play = Mp.adv ~= nil and motion and way.dur > 0 and #way.samples > 0 and not opts.still
    if play then
        -- it opens, then writes itself once
        Mp.S, Mp.T = 0, 0
        Mp.Show(0, true)
        Mp.quill:Hide()
        Mp.OpenMotion(f, function() if f:IsShown() and Mp.way == way then Mp.Play() end end)
    else
        Mp.pencil = true
        Mp.Soak(1)
        Mp.Unroll(1)
        f:SetAlpha(1)
        -- opts.atLit (the book's map): at the last place the pages name,
        -- the way drawn up to it; else the whole way
        local at
        if Mp.upTo then
            at = Mp.upTo
        elseif opts.atLit and Mp.lit then
            for m in pairs(Mp.lit) do at = math.max(at or 0, tonumber(m.t) or 0) end
        end
        if at then Mp.Seek(at, true) else Mp.Show(way.dur, true) end
        if motion then Mp.OpenMotion(f) end
    end
    Mp.Side()
    Mp.Thumb()
    if size == "full" and Mp.adv then Mp.TellZoom() end
    if Mp.live then Mp.Wake() end
    local seals, marks, medals = #way.seals, 0, 0
    for _, t in ipairs(way.tabs) do marks, medals = marks + #t.marks, medals + #t.medals end
    ns.Debug("ui", string.format("way map: %d tabs (%s), %d places, %d bosses, %d marks, %d pieces on the first tab, %d snapshots, %s",
        #way.tabs, way.tabs[1] and way.tabs[1].kind or "none", seals, medals, marks, Mp.tab and Mp.tab.drawn or 0, #Mp.snaps, size))
    return f
end

-- The last moment a text's places and bosses reach (0: it names none)
function Mp.ReadT(way, text)
    local named = Mp.Named(way, text)
    local T = 0
    for m in pairs(named) do T = max(T, tonumber(m.t) or 0) end
    return T
end

function UI.CloseWay() if f then f:Hide() end end
function Mp.Frame() return f end
