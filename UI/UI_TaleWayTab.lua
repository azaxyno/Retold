local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The Way Map pull-tab (Pass 1e, 19 Dec): the drawer's one handle.
--   * TL.RouteOf(st): the one answer to "has this book a route": the
--     book's run (ns.StoryMapRun) and a way with at least one map page
--     (the way map's own Mp.BuildWay). No route: no tab, no link, no drawer.
--   * The tab: a folded slip of parchment hanging OUTSIDE the book's right
--     edge (19 Dec; beside the open drawer's outer edge while it is open,
--     just inside the edge only when the screen has no room for it), its
--     top 120 units under the book's top: cream, a sepia hairline edge, a
--     soft fold line, a small inked pin, and short stacked words ("Way",
--     "Map", "(6)", the places on it), never turned on its side. A click
--     slides the drawer out beside the book; while it is open the tab
--     reads "Close Map" in every mode (the two pages, Full Book, a field
--     note), and a click puts it away. It stands above the drawer.
--   * It serves the Short Tale and Full Book alike: the tab and the
--     drawer's clip lie on the reader's own layer (UI_TaleReader.lua).
--     The drawer lies beside the book in both modes: no page is hidden.
--   * "See route ->": a small crimson link at the right end of the run
--     ledger's "The pace of it" heading, only with a route.
-- No hover sentence. Proof: "way map tab", "drawer tabs".
-- =========================================================
local SP = UI.spread
local N, Text, Tex = TL.N, TL.Text, TL.Tex
local WT = TL.WAY_TAB
local R = TL.RIGHT

local function Note(key, line)
    if ns.SelfCheckNote then ns.SelfCheckNote(key, line) end
    ns.Debug("ui", key .. ": " .. line)
end

-- ---------------------------------------------------------
-- Has this book a route?
-- ---------------------------------------------------------
local routes = setmetatable({}, { __mode = "k" })   -- [story] = { pins = n } or false
function TL.RouteOf(st)
    if type(st) ~= "table" then return nil end
    local known = routes[st]
    if known ~= nil then return known or nil end
    local run = ns.StoryMapRun and ns.StoryMapRun(st)
    local Mp = UI.wayMap
    local found = false
    if run and Mp and Mp.BuildWay then
        local ok, way = pcall(Mp.BuildWay, run, st)
        if ok and type(way) == "table" and #(way.tabs or {}) > 0 then
            local pins = #(way.seals or {})
            if pins == 0 then
                for _, t in ipairs(way.tabs) do pins = pins + #(t.marks or {}) + #(t.medals or {}) end
            end
            found = { pins = pins }
        end
    end
    routes[st] = found
    return found or nil
end
-- a kind of run that keeps no part of its map (TL.MapFilter) has no route
-- after all: the map, laid once, says so
do
    local open = TL.OpenMap
    function TL.OpenMap(st, ...)
        local r = open(st, ...)
        if type(st) == "table" and TL.way == nil and routes[st] then
            routes[st] = false
            if TL.SyncWayTab then TL.SyncWayTab() end
        end
        return r
    end
end

-- the story the open book shows, and its mode
local function Current()
    if TL.fullOpen then return ns.FindStory and ns.FindStory(TL.fullOpen), "full" end
    if TL.frame:IsShown() and (TL.layout == "folio" or TL.layout == "note") then
        return TL.st, TL.layout == "note" and "note" or "short"
    end
    return nil, nil
end

-- ---------------------------------------------------------
-- The tab
-- ---------------------------------------------------------
local tab = CreateFrame("Button", nil, TL.reader)
tab:SetSize(WT.w, WT.h)
tab:SetPoint("TOPLEFT", TL.reader, "TOPRIGHT", 0, -WT.top)
-- where the tab hangs: outside the book's right edge, past the open
-- drawer; just inside the edge only when the screen ends there
local function PlaceTab()
    local D = TL.DRAWER
    local x = TL.drawerOpen and (D.open + D.w) or 0
    local fits = true
    pcall(function()
        local edge = UIParent:GetRight()
        if not (edge and edge > 0) then return end    -- (no screen measured yet)
        local right = (TL.reader:GetRight() + x + WT.w) * TL.reader:GetEffectiveScale()
        fits = right <= edge * UIParent:GetEffectiveScale() + 0.5
    end)
    if not fits then x = TL.drawerOpen and x or -WT.w end
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", TL.reader, "TOPRIGHT", x, -WT.top)
    tab.where = x < 0 and "inside the book's edge" or (TL.drawerOpen and "beside the open map" or "outside the book")
end
pcall(tab.SetFrameLevel, tab, (TL.reader:GetFrameLevel() or 0) + 400)
tab:Hide()
TL.wayTab = tab
ns.WatchFrame(tab, "way map tab")
local function Fill(layer, r, g, b, a)
    local t = tab:CreateTexture(nil, layer)
    t:SetTexture(UI.SOLID_TEX)
    t:SetVertexColor(r, g, b, a)
    return t
end
-- cream paper (#f6eee0), warmer under the mouse
tab.paper = Fill("BACKGROUND", 0.965, 0.933, 0.878, 0.96)
tab.paper:SetAllPoints()
-- sepia hairline edges (#b89f78), one unit
tab.edges = {}
for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local e = Fill("BORDER", 0.722, 0.624, 0.471, 0.85)
    e:SetPoint(pts[1])
    e:SetPoint(pts[2])
    if pts[3] then e:SetWidth(pts[3]) else e:SetHeight(pts[4]) end
    tab.edges[i] = e
end
-- the soft fold: a faint line a little in from the inner edge
tab.fold = Fill("ARTWORK", 0.55, 0.42, 0.28, 0.22)
tab.fold:SetWidth(1)
tab.fold:SetPoint("TOPLEFT", tab, "TOPLEFT", 6, -3)
tab.fold:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 6, 3)
-- the pin: the book's own small inked flag, in one ink
tab.pin = Tex(tab, "ink-flag.png", "OVERLAY")
tab.pin:SetSize(16, 16)
tab.pin:SetPoint("TOP", tab, "TOP", 2, -10)
tab.pin:SetVertexColor(0.47, 0.09, 0.09, 0.9)
tab.lines = {}
for i = 1, 3 do
    local fs = Text(tab, "body", 13, "CENTER")
    fs:SetWordWrap(false)
    fs:SetWidth(WT.w + 8)
    fs:SetHeight(16)    -- (a width with no height is not painted)
    fs:SetPoint("TOP", tab, "TOP", 2, -(32 + (i - 1) * 17))
    tab.lines[i] = fs
end

local function Words(open, mode, pins)
    -- (19 Dec: the map lies beside the book in every mode)
    if open then return { "Close", "Map" } end
    return { "Way", "Map", "(" .. tostring(pins or 0) .. ")" }
end
local function SetWords(list, hot)
    local ink = hot and TL.INK_ON or TL.INK_OFF
    for i, fs in ipairs(tab.lines) do
        local w = list[i]
        fs:SetText(w and ("|cff" .. ink .. w .. "|r") or "")
        fs:SetShown(w ~= nil)
    end
    tab.words = table.concat(list, " / ")
end

-- the book's right page in Full Book goes away whole under the drawer
local MODEL = { PlayerModel = true, Model = true, DressUpModel = true, CinematicModel = true, TabardModel = true, ModelScene = true }
local function Figures(root, out, depth)
    if not (root and root.GetChildren) or depth > 8 then return out end
    for _, c in ipairs({ root:GetChildren() }) do
        local okT, kind = pcall(c.GetObjectType, c)
        if okT and MODEL[kind] and c:IsShown() then out[#out + 1] = c end
        Figures(c, out, depth + 1)
    end
    return out
end
local function CoverFullRight(on)
    local K = UI.book
    local page = K and K.pages and K.pages[2]
    if not page then return end
    if on then
        if not TL.fullHid then TL.fullHid = { figs = Figures(page, {}, 0) } end
        for _, m in ipairs(TL.fullHid.figs) do m:Hide() end
        page:Hide()
        return
    end
    local hid = TL.fullHid
    TL.fullHid = nil
    if not hid then return end
    if K.seat then page:Show() end
    for _, m in ipairs(hid.figs) do m:Show() end
end
do
    local cover = TL.CoverRight
    function TL.CoverRight(on)
        cover(on)
        if on and TL.fullOpen then CoverFullRight(true) elseif not on then CoverFullRight(false) end
    end
end
-- (a page turned under the open drawer draws the right page again: it
-- goes away again)
if UI.book then
    local after = UI.book.onSeatRender
    UI.book.onSeatRender = function()
        if after then after() end
        -- (19 Dec: the drawer lies beside the book, the right page stays)
    end
end

-- Opens or closes the drawer on the map, in the mode the book is in
function TL.ToggleWayMap()
    local st, mode = Current()
    if not (st and TL.RouteOf(st)) then return end
    if mode == "note" then
        if TL.ToggleNoteMap then TL.ToggleNoteMap() end
    elseif TL.drawerOpen then
        TL.CloseDrawer()
    elseif mode == "full" then
        -- (the drawer is laid for the book Full Book shows)
        local tale = ns.BuildTale and ns.BuildTale(st)
        if not tale then return end
        TL.tale, TL.st, TL.id = tale, st, st.id
        local ok, err = pcall(TL.LayDrawer, tale, st)
        if not ok then
            Note("way map tab", "full book drawer not laid: " .. tostring(err))
            return
        end
        TL.OpenDrawer("map")
        pcall(TL.MoveMap, #(tale.scenes or {}), true)
    else
        TL.ShowDrawer("map")
    end
    TL.SyncWayTab()
    TL.LogWayTab("click")
end
tab:SetScript("OnClick", function() TL.ToggleWayMap() end)
tab:SetScript("OnEnter", function(self)
    self.paper:SetVertexColor(1, 0.965, 0.906, 1)
    SetWords(self.wordList or {}, true)
    if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
end)
tab:SetScript("OnLeave", function(self)
    self.paper:SetVertexColor(0.965, 0.933, 0.878, 0.96)
    SetWords(self.wordList or {}, false)
    if ResetCursor then pcall(ResetCursor) end
end)
if TL.WatchClick then TL.WatchClick(tab, "way map tab") end

-- shown only with a route, on the two pages, a field note or Full Book
TL.wayModes = {}
function TL.SyncWayTab()
    local st, mode = Current()
    local K = UI.book
    local route = st and TL.RouteOf(st)
    local on = TL.reader:IsShown() and route and not (mode == "full" and K and K.seatMenu) and true or false
    tab:SetShown(on)
    if TL.SyncRouteLink then TL.SyncRouteLink() end
    if not on then return end
    PlaceTab()
    tab.mode = mode
    tab.wordList = Words(TL.drawerOpen, mode, route.pins)
    SetWords(tab.wordList, tab:IsMouseOver() and true or false)
    if not TL.wayModes[mode] then
        TL.wayModes[mode] = true
        TL.LogWayTab("shown")
    end
end
TL.On("layout", function() TL.SyncWayTab() end)
TL.On("opened", function() TL.SyncWayTab() end)
TL.On("closed", function() TL.SyncWayTab() end)
TL.reader:HookScript("OnShow", function() TL.SyncWayTab() end)
TL.reader:HookScript("OnHide", function() TL.SyncWayTab() end)
-- the drawer at rest, either way: the tab's words follow
do
    local open, close = TL.OpenDrawer, TL.CloseDrawer
    function TL.OpenDrawer(...) local r = open(...) TL.SyncWayTab() return r end
    function TL.CloseDrawer(...) local r = close(...) TL.SyncWayTab() return r end
end

-- ---------------------------------------------------------
-- "See route ->" on the pace heading
-- ---------------------------------------------------------
local LANE_W = R.w - 8 - TL.WAY_LANE
local link = TL.InkLink(TL.v2 or TL.reader, "See route ->", 13, function() TL.ToggleWayMap() end, "body")
link.ink = TL.INK_ON
link.SetLabel("See route ->")
link:SetHeight(18)
link:Hide()
TL.routeLink = link
function TL.SyncRouteLink()
    local k = TL.V2Kicker and TL.V2Kicker("pace", "The pace of it")
    local st, mode = Current()
    local on = k and mode == "short" and TL.v2 and TL.v2:IsShown() and k.text:IsShown() and st and TL.RouteOf(st) and true or false
    link:SetShown(on)
    if not (k and k.text:GetPoint(1)) then return end
    local _, _, _, _, y = k.text:GetPoint(1)
    y = -N(y, 0)
    k.rule:ClearAllPoints()
    k.rule:SetPoint("TOPLEFT", TL.v2, "TOPLEFT", math.min(R.w - 40, math.ceil(TL.Unbounded(k.text)) + 8), -(y + 8))
    if on then
        link.Refresh()
        link:ClearAllPoints()
        link:SetPoint("TOPRIGHT", TL.v2, "TOPLEFT", LANE_W, -(y - 1))
        k.rule:SetPoint("TOPRIGHT", link, "TOPLEFT", -6, -9)
    else
        k.rule:SetPoint("TOPRIGHT", TL.v2, "TOPLEFT", LANE_W, -(y + 8))
    end
end
do
    local lay = TL.LayLedgerV2
    if lay then
        function TL.LayLedgerV2(...)
            local a, b = lay(...)
            TL.SyncRouteLink()
            return a, b
        end
    end
end
if TL.v2 then
    TL.v2:HookScript("OnShow", function() TL.SyncRouteLink() end)
    TL.v2:HookScript("OnHide", function() link:Hide() end)
end

-- ---------------------------------------------------------
-- Proof
-- ---------------------------------------------------------
function TL.LogWayTab(why)
    local st, mode = Current()
    local route = st and TL.RouteOf(st)
    local shown = tab:IsShown()
    local inside, inWin, rectU = "?", "?", "?"
    pcall(function()
        local c = SP.canvas
        local x, y = tab:GetLeft() - c:GetLeft(), c:GetTop() - tab:GetTop()
        local w, h = tab:GetWidth(), tab:GetHeight()
        rectU = string.format("%d,%d %dx%d u", math.floor(x + 0.5), math.floor(y + 0.5), math.floor(w + 0.5), math.floor(h + 0.5))
        inside = (x >= R.x - 0.5 and x + w <= R.x + R.w + 0.5 and y >= R.y - 0.5 and y + h <= R.y + R.h + 0.5) and "YES" or "no"
        local wf = UI.frame
        local es, wes = tab:GetEffectiveScale(), wf:GetEffectiveScale()
        inWin = (tab:GetLeft() * es >= wf:GetLeft() * wes - 1 and tab:GetRight() * es <= wf:GetRight() * wes + 1
            and tab:GetTop() * es <= wf:GetTop() * wes + 1 and tab:GetBottom() * es >= wf:GetBottom() * wes - 1) and "yes" or "NO"
    end)
    local modes = {}
    for m in pairs(TL.wayModes) do modes[#modes + 1] = m end
    table.sort(modes)
    Note("way map tab", string.format("%s: route %s, shown %s, mode %s, rect %s, screen %s, hangs %s, over right page %s, inside window %s, words %s, pins %s, modes seen %s, drawer %s at x %s",
        tostring(why), route and "yes" or "no", shown and "yes" or "no", tostring(mode), rectU, TL.ScreenRect and TL.ScreenRect(tab) or "?", tostring(tab.where or "?"),
        inside, inWin, tostring(tab.words or "-"), tostring(route and route.pins or 0), #modes > 0 and table.concat(modes, ", ") or "none",
        TL.drawerOpen and "open" or "closed", tostring(TL.drawerX)))
end
-- "drawer tabs": none (the folder tabs are gone), each time a tale opens
function TL.LogDrawerTabs()
    local n = 0
    for _ in pairs(TL.drawerTabs or {}) do n = n + 1 end
    Note("drawer tabs", n == 0 and "none" or (n .. " FOUND"))
end
TL.On("opened", function() TL.LogDrawerTabs() end)

-- the book menu's "See the way" in Full Book opens this drawer, never the
-- old map beside the book (UI_BookSpread.lua K.SeeWay)
if UI.book then
    UI.book.seatWay = function()
        if TL.fullOpen and not TL.drawerOpen then TL.ToggleWayMap() end
    end
end
