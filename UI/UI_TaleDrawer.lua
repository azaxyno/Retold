local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The tale's drawer inside the book (1.4, wave 2, package 2D): how it
-- opens and closes. What it holds (the map scroll, the companion's card,
-- the rolled map of a field note) is made in UI_TaleSideScroll.lua.
--   * (19 Dec) It lies OUTSIDE the book: a child of TL.drawerDock, the
--     clipping frame on the outside of the window's right edge. Closed it
--     stands at x TL.DRAWER.closed (-404, behind the book's edge, clipped
--     away) and is hidden; open at x TL.DRAWER.open (6), beside the book.
--     Both pages stay whole and uncovered. When the open drawer would pass
--     the screen's right edge, the window steps left while it is open and
--     back when it closes (unless the player moved it meanwhile).
--   * Its tabs (Map, Companion) are its handles: a click opens it on that
--     view, a click on the open one closes it. A hover that only peeks
--     (a raid's "and N others") fills the card without opening it.
--   * It slides (the room motion switch: off, it snaps) and is re-anchored
--     where it ends, so its buttons are where they are drawn.
--   * (19 Dec) No page is hidden: the drawer lies beside the book. TL.CoverRight
--     stays for older callers but the drawer never asks it to cover.
--   * Open or closed is remembered per book for this session (nothing saved).
--   * Escape and the book's x put it away first.
-- Self-check: "drawer", "drawer covered", "drawer uncovered", "drawer
-- remembered", "click landed".
-- =========================================================
local Plain = TL.Plain
local D = TL.DRAWER
local drawer, card, mapView, tabs = TL.drawer, TL.cardView, TL.mapBox, TL.drawerTabs
local PlaceTabs = TL.PlaceDrawerTabs
local N = TL.N
-- (19 Dec: out of the book's own clip, into the dock beside the book)
drawer:SetParent(TL.drawerDock)
drawer:ClearAllPoints()
drawer:SetPoint("TOPLEFT", TL.drawerDock, "TOPLEFT", D.closed, 0)
TL.drawerX = D.closed

-- ---------------------------------------------------------
-- The drawer opens and closes (1.4, package 2D)
-- ---------------------------------------------------------
-- The proof for the next logout ("drawer" and its kin in the self-check)
local function Note(key, line, seen)
    if seen then
        if ns.SelfCheckSeen then ns.SelfCheckSeen(key, line) end
    elseif ns.SelfCheckNote then
        ns.SelfCheckNote(key, line)
    end
    ns.Debug("ui", key .. ": " .. line)
end

-- Which view the drawer shows (no opening: TL.ShowDrawer opens)
local function SetView(view)
    TL.drawerView = view
    local map = view == "map"
    mapView:SetShown(map)
    card:SetShown(not map)
    for v, b in pairs(tabs) do
        b.SetActive(TL.drawerOpen and v == view)
        b.Refresh()
    end
    PlaceTabs()
end
TL.SetDrawerView = SetView

-- 3D figures do not clip or fade with their parent in this client: the
-- companion card's figure is shown only while the drawer stands still and
-- open on the card, never while it slides
function TL.DrawerFigureSync()
    local s = card.fig
    if not s then return end
    local want = TL.drawerOpen and not TL.drawerSliding and TL.drawerView == "company"
    if not want and s:IsShown() then
        s:Hide()
        TL.drawerFigHid = true
    elseif want and TL.drawerFigHid then
        TL.drawerFigHid = nil
        s:Show()
    end
end

-- The 3D figures under a frame that are showing (a model of any kind)
local MODEL = { PlayerModel = true, Model = true, DressUpModel = true, CinematicModel = true, TabardModel = true, ModelScene = true }
local function ShownFigures(root, out, depth)
    if not (root and root.GetChildren) or (depth or 0) > 8 then return out end
    for _, c in ipairs({ root:GetChildren() }) do
        local okT, kind = pcall(c.GetObjectType, c)
        if okT and MODEL[kind] and c:IsShown() then out[#out + 1] = c end
        ShownFigures(c, out, (depth or 0) + 1)
    end
    return out
end
local function Within(fr, root)
    local p = fr and fr.GetParent and fr:GetParent()
    for _ = 1, 12 do
        if not p or type(p) ~= "table" then return false end
        if p == root then return true end
        p = p.GetParent and p:GetParent()
    end
    return false
end

-- The right page goes away whole while the drawer lies over it (nothing
-- half-covered beside the drawer), with its figures; and comes back as it was
function TL.CoverRight(on)
    if on then
        if TL.rightHid then return end
        local hid = { figs = {} }
        for _, root in ipairs({ TL.pageR, TL.right }) do
            ShownFigures(root, hid.figs)
        end
        for _, m in ipairs(hid.figs) do m:Hide() end
        hid.pageR = TL.pageR and TL.pageR:IsShown() or false
        if hid.pageR then TL.pageR:Hide() end
        -- (Page 2 itself, until it lives inside TL.pageR)
        local r = TL.right
        if r and r ~= TL.pageR and not Within(r, TL.pageR) and r:IsShown() then
            hid.right = true
            r:Hide()
        end
        TL.rightHid = hid
        Note("drawer covered", string.format("right page %s, page 2 %s, %d figures hidden", hid.pageR and "hidden" or "was not shown",
            hid.right and "hidden" or "inside it", #hid.figs), true)
        return
    end
    local hid = TL.rightHid
    if not hid then return end
    TL.rightHid = nil
    if hid.pageR and TL.pageR then TL.pageR:Show() end
    -- (Page 2 comes back only where it belongs: the two pages)
    if hid.right and TL.right and TL.layout == "folio" then TL.right:Show() end
    local back = 0
    for _, m in ipairs(hid.figs) do
        m:Show()
        back = back + 1
    end
    Note("drawer uncovered", string.format("right page %s, page 2 %s, %d of %d figures shown again", hid.pageR and "shown" or "untouched",
        hid.right and (TL.layout == "folio" and "shown" or "left away") or "inside it", back, #hid.figs), true)
end

local function Anchor(x)
    drawer:ClearAllPoints()
    drawer:SetPoint("TOPLEFT", TL.drawerDock, "TOPLEFT", x, 0)
    TL.drawerX = x
end

-- the slide: a translation, then the drawer is re-anchored where it ended
local slide = drawer:CreateAnimationGroup()
local move = slide:CreateAnimation("Translation")
move:SetDuration(TL.DRAWER_SECS)
if move.SetSmoothing then move:SetSmoothing("OUT") end
ns.WatchAnim(slide, "tale drawer slide")
TL.drawerSlide = slide

local function Motion()
    local M = UI.roomMotion
    if not (M and M.On) then return false end
    local ok, on = pcall(M.On)
    return ok and on and true or false
end

-- The drawer has come to rest at x
local function Rest(x, how)
    TL.drawerSliding = nil
    Anchor(x)
    if x == D.closed then
        drawer:Hide()
        TL.CoverRight(false)
    end
    for v, b in pairs(tabs) do b.SetActive(TL.drawerOpen and v == TL.drawerView) end
    TL.DrawerFigureSync()
    if TL.WatchDrawerClicks then TL.WatchDrawerClicks() end
    local function Log()
        Note("drawer", string.format("%s by %s: closed x %d, open x %d, at x %d, on screen %s, view %s", x == D.open and "open" or "closed",
            how, D.closed, D.open, x, x == D.open and drawer:IsVisible() and TL.ScreenRect and TL.ScreenRect(drawer) or "out of sight",
            tostring(TL.drawerView)))
    end
    if x == D.open and C_Timer and C_Timer.After then C_Timer.After(0.1, Log) else Log() end
end
slide:SetScript("OnFinished", function() Rest(TL.drawerTo or TL.drawerX, "slide") end)

-- Moves the drawer to x (D.open or D.closed); snap: no slide
local function Slide(to, snap)
    if slide:IsPlaying() then slide:Stop() end
    TL.drawerTo = to
    local from = TL.drawerX
    if snap or from == to or not Motion() or not drawer:IsVisible() then
        Rest(to, "snap")
        return "snap"
    end
    TL.drawerSliding = true
    TL.DrawerFigureSync()
    move:SetOffset(to - from, 0)
    slide:Play()
    return "slide"
end

-- How far the open drawer would reach past the screen's right edge, in
-- screen pixels (0: it fits)
local function Overflow()
    local ok, px = pcall(function()
        local dock, edge = TL.drawerDock, UIParent:GetRight()
        if not (edge and edge > 0) then return 0 end    -- (no screen measured yet)
        local right = (dock:GetLeft() + D.open + D.w) * dock:GetEffectiveScale()
        return right - edge * UIParent:GetEffectiveScale()
    end)
    return ok and N(px, 0) or 0
end
-- The window steps left while the drawer is open, when it must, and back
-- when it closes (only if it still stands where it was stepped to)
function TL.NudgeWindow(on)
    local wf = UI.frame
    if not wf then return end
    if on then
        if TL.nudge or UI.moving or UI.sizing then return end
        local over = Overflow()
        if over <= 0.5 then return end
        local left, top = wf:GetLeft(), wf:GetTop()
        if not (left and top) then return end
        local dx = math.min(over / N(wf:GetEffectiveScale(), 1) + 4, left)
        if dx <= 0 then
            Note("drawer nudge", "the open map passes the screen's edge by " .. math.floor(over + 0.5) .. " px; the window is already at the left edge")
            return
        end
        wf:ClearAllPoints()
        wf:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left - dx, top)
        TL.nudge = { left = left, top = top, at = left - dx }
        Note("drawer nudge", string.format("window stepped left %d units so the map fits (it passed the screen by %d px)",
            math.floor(dx + 0.5), math.floor(over + 0.5)))
        return
    end
    local n = TL.nudge
    TL.nudge = nil
    if not n then return end
    local l = wf:GetLeft()
    if l and math.abs(l - n.at) < 1 then
        wf:ClearAllPoints()
        wf:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", n.left, n.top)
        Note("drawer nudge", "window back where it was")
    end
end
if UI.frame then UI.frame:HookScript("OnHide", function() TL.NudgeWindow(false) end) end

-- Opens the drawer (on a view, if given)
function TL.OpenDrawer(view, snap)
    if view then SetView(view) end
    if TL.id then TL.drawerMemory[TL.id] = true end
    if TL.drawerOpen then return end
    TL.drawerOpen = true
    if TL.layout == "note" and TL.tube then TL.tube:Hide() end
    -- (19 Dec: the drawer lies beside the book; no page is covered)
    TL.NudgeWindow(true)
    drawer:Show()
    SetView(TL.drawerView)
    -- (the map stands where the reading is, at once)
    if TL.drawerView == "map" and TL.at and TL.layout == "folio" then pcall(TL.MoveMap, TL.at, true) end
    Slide(D.open, snap)
    if UI.SyncCloseButton then pcall(UI.SyncCloseButton) end
end

-- Closes it. keep: the book's memory is left as it was (the tale put away)
function TL.CloseDrawer(snap, keep)
    if not keep and TL.id then TL.drawerMemory[TL.id] = false end
    if not TL.drawerOpen then
        if TL.drawerX ~= D.closed or drawer:IsShown() then Rest(D.closed, "snap") end
        return
    end
    TL.drawerOpen = false
    if TL.layout == "note" and TL.tube then TL.tube:Show() end
    SetView(TL.drawerView)
    Slide(D.closed, snap)
    TL.NudgeWindow(false)
    if UI.SyncCloseButton then pcall(UI.SyncCloseButton) end
end

-- A drawer tab clicked: open on it, close it, or turn to it
function TL.DrawerTab(view)
    -- (a field note: the Map tab is the rolled map's twin)
    if TL.layout == "note" then
        if TL.ToggleNoteMap then TL.ToggleNoteMap() end
        return
    end
    if not TL.drawerOpen then
        TL.ShowDrawer(view)
    elseif view == TL.drawerView then
        TL.CloseDrawer()
    else
        TL.ShowDrawer(view)
    end
end

-- Shows a view of the drawer, opening it when it is closed (a hover that
-- only peeks, TL.drawerPeek, fills it without opening)
function TL.ShowDrawer(view)
    SetView(view)
    if view ~= "map" and not card.key then TL.ShowCompanion(TL.companion) end
    if not TL.drawerOpen and not TL.drawerPeek then TL.OpenDrawer(view) end
    TL.DrawerFigureSync()
end

-- (a raid's "and N others" fills the card when the mouse rests on it; only
-- a click opens the drawer over the page it stands on)
local function MouseFocus()
    if GetMouseFoci then
        local ok, list = pcall(GetMouseFoci)
        if ok and type(list) == "table" then return list[1] end
    end
    if GetMouseFocus then
        local ok, fr = pcall(GetMouseFocus)
        if ok then return fr end
    end
    return nil
end
local function WrapRaidCompany()
    local orig = TL.ShowRaidCompany
    if not orig or TL.raidCompanyWrapped == orig then return end
    local wrapped = function(...)
        if TL.drawerOpen then return orig(...) end
        TL.drawerPeek = true
        local ok, err = pcall(orig, ...)
        TL.drawerPeek = nil
        if not ok then ns.Debug("ui", "raid company: " .. tostring(err)) end
        local fr = MouseFocus()
        if type(fr) == "table" and fr.HookScript and not fr.drawerOpener then
            fr.drawerOpener = true
            fr:HookScript("OnMouseUp", function() if not TL.drawerOpen then TL.OpenDrawer("company") end end)
        end
    end
    TL.ShowRaidCompany = wrapped
    TL.raidCompanyWrapped = wrapped
end
TL.WrapRaidCompany = WrapRaidCompany

-- Escape (and the book's x) puts an open drawer away first
TL.OnEscapeFirst(function()
    if TL.drawerOpen and TL.frame:IsShown() then
        TL.CloseDrawer()
        return true
    end
    return false
end)
UI.AddInsideView(function() return TL.drawerOpen and TL.frame:IsShown() or false end)

-- "click landed" for every button the open drawer holds (its own, and the
-- way map's inside the scroll), so the next logout shows whether the clip
-- moved them
function TL.WatchDrawerClicks()
    if not TL.WatchClick then return end
    local n = 0
    local function Walk(root, path, depth)
        if not (root and root.GetChildren) or depth > 8 then return end
        for _, c in ipairs({ root:GetChildren() }) do
            n = n + 1
            local okT, kind = pcall(c.GetObjectType, c)
            if okT and (kind == "Button" or kind == "CheckButton") and not c.clickWatched then
                local label = c.label or (c.text and c.text.GetText and Plain(c.text:GetText() or "")) or ""
                label = tostring(label):sub(1, 24)
                TL.WatchClick(c, "drawer " .. path .. " " .. n .. (label ~= "" and (" " .. label) or ""))
            end
            Walk(c, path, depth + 1)
        end
    end
    Walk(drawer, "button", 0)
end

function TL.LayDrawer(tale, st)
    TL.companion, card.key = nil, nil
    TL.Mp = UI.wayMap
    WrapRaidCompany()
    TL.FitScroll()
    TL.OpenMap(st)
    TL.times = TL.SceneTimes(TL.way, tale.scenes)
    TL.SceneMaps(TL.way, tale.scenes, TL.times)
    TL.ShowSlips(nil)
    SetView("map")
end

-- A book opens with its drawer as it was left this session (closed the
-- first time), snapped, never sliding in by itself
local function Remembered()
    local open = TL.id and TL.drawerMemory[TL.id] == true
    if open then TL.OpenDrawer("map", true) else TL.CloseDrawer(true, true) end
    Note("drawer remembered", (open and "open" or "closed") .. " for this book", true)
end

-- (the first scene is marked and the map waits at the door)
TL.On("opened", function()
    if TL.layout ~= "folio" then return end
    if TL.OpenOnDungeon() then TL.at = nil end
    Remembered()
end)
-- the tale put away, or another layout on the book: the drawer goes
-- (the book's memory stays) and the right page comes back
local function PutAway()
    TL.CloseDrawer(true, true)
    TL.CoverRight(false)
end
TL.On("layout", function(layout)
    PutAway()
    for _, b in pairs(tabs) do b:SetShown(layout == "folio") end
end)
TL.On("closed", function()
    PutAway()
    if TL.Mp and TL.Mp.KeepInBook == TL.KeepMark then TL.Mp.KeepInBook = nil end
    local Mp = TL.Mp
    if Mp and Mp.host == TL.mapHost and UI.CloseWay then UI.CloseWay() end
end)

