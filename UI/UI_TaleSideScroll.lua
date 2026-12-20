local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The short tale's drawer (1.1.0, the two-page overhaul): the map scroll
-- and the companion's card beside the folio, and the rolled map a field
-- note keeps on the desk. The map is the run's own way map
-- (UI_MapWindow.lua) put inside the scroll (Mp.host); it walks with the
-- reading ("scene"), and its two slips (the line said, two marks) show
-- what the scene names. "Read along" lives here, under the map.
-- The map is drawn at its own shape: the scroll is cut to fit it, never
-- the map stretched to fit the scroll.
-- (1.4) How the drawer opens, closes and slides inside the book, and what
-- it hides while it is open: UI_TaleDrawer.lua.
-- =========================================================
local N, Text, Tex, Font, Plain, Fade = TL.N, TL.Text, TL.Tex, TL.Font, TL.Plain, TL.Fade
local ART = TL.ART
local D = TL.DRAWER
local BODY = { top = 0, bottom = 0 }            -- the drawer is as tall as the folio; the tabs stand on its top edge
local INSET = 14                                -- the map's margin inside the paper
local RH = math.floor((D.w + 12) * 180 / 1082)   -- a roller's drawn height (the picture is 1082x180)
TL.FOLIO_BOTTOM = math.floor(TL.H * 910 / 926)     -- where the folio's art ends (its picture is 1241x926, drawn 1100x821)
TL.ROLLER_FOOT = 16                          -- art rows under the roller's wood (of 180)
local WOOD = 40                                 -- what the rollers' wood hides, top and bottom

-- (1.4, wave 2, package 2D) The drawer lies INSIDE the book: a child of
-- TL.drawerClip (the one clipping frame of the book, UI_TaleDesk.lua) and
-- of nothing else. Closed it stands at x D.closed (1312, past the book's
-- right edge, clipped away, hidden); open at x D.open (762), centred over
-- the right page with clean paper on both sides. It slides between the
-- two (the room motion switch: off, it snaps) and is re-anchored where it
-- ends, so its buttons are where they are drawn. While it is open the
-- right page is hidden whole, and any 3D figure on it, and shown again
-- when it closes. Open or closed is remembered per book for the session.
local drawer = CreateFrame("Frame", nil, TL.drawerClip)
drawer:SetPoint("TOPLEFT", TL.drawerClip, "TOPLEFT", D.closed, 0)
drawer:SetSize(D.w, TL.H)
drawer:Hide()
TL.drawer = drawer
TL.drawerX = D.closed
TL.drawerOpen = false
TL.drawerMemory = {}          -- [story id] = true (open) / false; this session only, nothing saved
TL.DRAWER_SECS = 0.35

-- the two tabs: Map | Companion. They are the drawer's handles: they hang
-- from the book's top edge over the right page, where the open drawer's
-- roller lies, and stay there open or closed (outside the clip, so their
-- click areas never move). One click on a tab opens the drawer on it; a
-- click on the tab that is open closes it.
TL.drawerView = "map"
local tabs = {}
local function DTab(i, label, tip, view)
    local b = TL.Part({ "folio", "note" }, TL.TabButton(TL.frame, label, tip, "drawer"))
    b.slot = i
    b.view = view
    b:SetScript("OnClick", function(self) TL.DrawerTab(self.view) end)
    if TL.WatchClick then TL.WatchClick(b, "drawer tab " .. view) end
    tabs[view] = b
    return b
end
TL.drawerTabs = tabs
-- (1.1.0: both views hang from the same line, level with the folio: the
-- paper's top is PAPER_TOP, the roller's wood bar starts 17 art rows into
-- the roller's picture (180 rows tall, drawn RH), and the tabs' feet stand
-- drawerTuck px behind that wood. One place, so the tabs never jump when
-- the view changes.)
TL.DRAWER_TAB_X = 46       -- the tabs start over the roller's wood, past its knob
local PAPER_TOP = 50
TL.PAPER_TOP = PAPER_TOP
local function BarTop() return (PAPER_TOP - 14) + 17 * RH / 180 end
TL.DrawerTabBottom = function() return BarTop() + TL.TAB.drawerTuck end
local function PlaceTabs()
    local bottom = BarTop() + TL.TAB.drawerTuck
    for _, b in pairs(tabs) do
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", TL.frame, "TOPLEFT", D.open + TL.DRAWER_TAB_X + (b.slot - 1) * (TL.TAB.w - 4), -bottom)
        -- (over the drawer's paper, under its roller's wood)
        b:SetFrameLevel(drawer:GetFrameLevel() + 2)
    end
end
TL.PlaceDrawerTabs = PlaceTabs
-- (Pass 1e, 19 Dec: the drawer has no folder tabs on its top any more;
-- TL.drawerTabs stays an empty table for older callers. Its one handle is
-- the Way Map pull-tab on the right page's inside edge, UI_TaleWayTab.lua.
-- The companion's card view below is left in place, unreachable: the
-- delete step after Pass 3 takes it out.)

-- the body of the drawer: the map scroll
local mapView = CreateFrame("Frame", nil, drawer)
mapView:SetPoint("TOPLEFT", 0, -BODY.top)
mapView:SetPoint("BOTTOMRIGHT", 0, BODY.bottom)
TL.mapBox = mapView
local sheet = Tex(mapView, "scroll-paper.png", "BACKGROUND")
TL.mapSheet = sheet
TL.mapPaper = {}
for i, rows in ipairs({ { 0, 150 / 684 }, { 150 / 684, 540 / 684 }, { 540 / 684, 1 } }) do
    local t = Tex(mapView, "scroll-paper.png", "BACKGROUND")
    t:SetTexCoord(0, 1, rows[1], rows[2])
    TL.mapPaper[i] = t
end
TL.mapHost = CreateFrame("Frame", nil, mapView)
TL.noMap = Text(mapView, "italic", 15, "CENTER")
TL.noMap:SetPoint("CENTER")
TL.noMap:SetWidth(D.w - 80)
TL.NO_MAP = "No map was kept of this one."
TL.noMap:SetText("|cff" .. TL.MUTED .. TL.NO_MAP .. "|r")
-- the rollers and what lies on the map stand over the map itself
local over = CreateFrame("Frame", nil, mapView)
over:SetAllPoints()
over:SetFrameLevel(mapView:GetFrameLevel() + 120)
TL.over = over
local rollTop = Tex(over, "scroll-roller-top.png", "OVERLAY")
local rollBottom = Tex(over, "scroll-roller-bottom.png", "OVERLAY")

rollTop:SetSize(D.w + 12, RH)
rollBottom:SetSize(D.w + 12, RH)
TL.rollTop, TL.rollBottom = rollTop, rollBottom

-- "Read along" / "Pause reading", under the map, on the paper
TL.playLink = TL.WordLink(over, 110, 18, "Read along", function() TL.TogglePlay() end)
TL.playLink.onEnter = function(self)
    TL.Tip("playLink", TL.playing and "Pause reading" or "Read along",
        TL.playing and "Pauses the automatic scene-by-scene walkthrough." or "Follow the tale on the map, scene by scene.")
end
TL.playLink.onLeave = function() TL.LeavePerson("playLink") end
TL.On("play", function(on) TL.playLink.SetLabel(on and "Pause reading" or "Read along") end)

-- on the map: the scene's line said (speaker in their colour) and its two
-- pins (an ink mark, what, one line); they fade in as the scene opens
TL.quote = CreateFrame("Frame", nil, over)
TL.quote:SetSize(236, 62)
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
-- shown only while the mouse is over the map scroll, and only when the scene has a line
function TL.quote.hover()
    local q = TL.quote
    local want = q.has and TL.mapBox:IsShown() and TL.mapBox:IsMouseOver() or false
    if want and not q:IsShown() then
        q:Show()
        q.fade:Stop()
        q.fade:Play()
    elseif not want and q:IsShown() then
        q:Hide()
    end
end
TL.quote.clock = CreateFrame("Frame", nil, over)
TL.quote.clock:SetScript("OnUpdate", function() TL.quote.hover() end)

TL.pins = {}
for i = 1, 2 do
    local p = CreateFrame("Button", nil, over)
    p:SetSize(216, 50)
    p.paper = Tex(p, "slip-short.png", "ARTWORK")
    p.paper:SetAllPoints()
    p.mark = p:CreateTexture(nil, "OVERLAY")
    p.mark:SetSize(22, 22)
    p.mark:SetPoint("LEFT", 10, 0)
    p.t = Text(p, "italic", 14)
    p.t:SetPoint("TOPLEFT", 38, -9)
    p.t:SetWidth(168)
    p.t:SetWordWrap(false)
    p.b = Text(p, "body", 12)
    p.b:SetPoint("TOPLEFT", p.t, "BOTTOMLEFT", 0, -1)
    p.b:SetWidth(168)
    p.b:SetWordWrap(false)
    p.fade = Fade(p, 0.6 + i * 1.0)
    p:SetScript("OnEnter", function(self)
        if self.key then TL.ShowCard(self.key) end
        TL.Fire("pin:enter", self)
    end)
    p:SetScript("OnLeave", function(self)
        if self.key then TL.LeavePerson(self.key) end
        TL.Fire("pin:leave", self)
    end)
    p:Hide()
    TL.pins[i] = p
end
ns.WatchAnim(TL.pins[1].fade, "tale pin")

-- the scroll cut to the map's own shape, hanging from PAPER_TOP so the
-- study's fire shows under it
function TL.FitScroll()
    local hw = D.w - 2 * INSET
    local aspect = (TL.Mp and TL.Mp.ASPECT) or 0.87
    local hh = math.floor(hw / aspect + 0.5)
    -- (1.1.0: the scroll hangs from PAPER_TOP down to the folio's own bottom
    -- edge, its lower roller's wood flush with it; the map keeps its own
    -- shape, at the most the scroll's width allows, in the middle of the
    -- paper)
    -- (then a fifth shorter, as played: 1.1.0a look. Map and Companion share
    -- this one rect, so the paper, the rollers and the tabs never move.)
    local sh = math.floor((TL.FOLIO_BOTTOM - PAPER_TOP - 14 + TL.ROLLER_FOOT * RH / 180) * 0.8 + 0.5)
    sh = math.max(sh, hh + 2 * WOOD)
    TL.scrollH = sh
    if TL.cardView then
        TL.cardView:ClearAllPoints()
        TL.cardView:SetPoint("TOPLEFT", drawer, "TOPLEFT", 0, -PAPER_TOP)
        TL.cardView:SetSize(D.w, sh)
    end
    local room = sh - 2 * WOOD
    if hh > room then
        hh = room
        hw = math.floor(hh * aspect + 0.5)
    end
    local top = PAPER_TOP
    local mapTop = top + WOOD + math.floor((room - hh) / 2)
    sheet:ClearAllPoints()
    sheet:SetPoint("TOPLEFT", mapView, "TOPLEFT", 0, -top)
    sheet:SetSize(D.w, sh)
    sheet:SetAlpha(0)           -- (the rect only; the paper is drawn in three pieces so its shadows stay at the edges)
    local sx = D.w / 824
    local th, bh = math.floor(150 * sx), math.floor(144 * sx)
    TL.mapPaper[1]:ClearAllPoints()
    TL.mapPaper[1]:SetPoint("TOPLEFT", mapView, "TOPLEFT", 0, -top)
    TL.mapPaper[1]:SetSize(D.w, th)
    TL.mapPaper[3]:ClearAllPoints()
    TL.mapPaper[3]:SetPoint("TOPLEFT", mapView, "TOPLEFT", 0, -(top + sh - bh))
    TL.mapPaper[3]:SetSize(D.w, bh)
    TL.mapPaper[2]:ClearAllPoints()
    TL.mapPaper[2]:SetPoint("TOPLEFT", TL.mapPaper[1], "BOTTOMLEFT", 0, 0)
    TL.mapPaper[2]:SetPoint("BOTTOMRIGHT", TL.mapPaper[3], "TOPRIGHT", 0, 0)
    TL.mapHost:ClearAllPoints()
    TL.mapHost:SetPoint("TOPLEFT", mapView, "TOPLEFT", math.floor((D.w - hw) / 2), -mapTop)
    TL.mapHost:SetSize(hw, hh)
    rollTop:ClearAllPoints()
    rollTop:SetPoint("TOP", mapView, "TOP", 0, -(top - 14))
    rollBottom:ClearAllPoints()
    rollBottom:SetPoint("TOP", mapView, "TOP", 0, -(top + sh - RH + 14))
    TL.quote:ClearAllPoints()
    TL.quote:SetPoint("BOTTOMLEFT", mapView, "TOPLEFT", 16, -(top + sh - WOOD - 6))
    for i, p in ipairs(TL.pins) do
        p:ClearAllPoints()
        p:SetPoint("TOPRIGHT", mapView, "TOPLEFT", D.w - 12, -(top + WOOD + 8 + (i - 1) * 54))
    end
    TL.playLink:ClearAllPoints()
    TL.playLink:SetPoint("BOTTOMRIGHT", mapView, "TOPLEFT", D.w - 34, -(top + sh - RH - 2))
    PlaceTabs()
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
        -- (1.1.0: a scene that knows its own moments, sc.endT from the
        -- story plan, stands there; only an older or an AI's scene is
        -- still placed by the names in its words)
        local own = tonumber(sc.endT)
        if own and dur > 0 then own = math.min(own, dur) end
        local named = own or (TL.Mp and TL.Mp.ReadT and way and TL.Mp.ReadT(way, Plain((sc.head or "") .. " " .. (sc.text or ""))) or 0)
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

-- The map (a zone's id) the party stood on at moment T, or nil (a
-- dungeon's floor, or no road kept)
function TL.MapAt(way, T)
    local s = way and way.samples
    if type(s) ~= "table" or #s == 0 or not tonumber(T) then return nil end
    local here
    for k = 1, #s do
        if s[k].t <= T then here = s[k] else break end
    end
    local tab = (here or s[1]).tab
    return tab and tonumber(tab.map) or nil
end

-- (1.1.0) Each scene knows its exact (startT, endT, mapID): the docked
-- map follows a day that crossed several zones, and a raid that crossed
-- several wings. Fills sc.mapID (where the scene ends) and sc.startMap.
function TL.SceneMaps(way, scenes, times)
    for i, sc in ipairs(scenes or {}) do
        sc.mapID = TL.MapAt(way, tonumber(sc.endT) or (times and times[i]))
        sc.startMap = TL.MapAt(way, tonumber(sc.startT))
    end
end

-- When the moment T lies on another map than the scene's own, the last
-- moment inside the scene's span that stands on its map (else T)
function TL.OnSceneMap(way, sc, T)
    local want = sc and sc.mapID
    if not want or TL.MapAt(way, T) == want then return T end
    local t0, t1 = tonumber(sc.startT), tonumber(sc.endT)
    if not (t0 and t1) then return T end
    local best
    for _, p in ipairs(way and way.samples or {}) do
        if p.t >= t0 and p.t <= t1 and p.tab and tonumber(p.tab.map) == want then best = p.t end
    end
    return best or T
end

-- Which small marks the tale's map keeps (Mp.KeepInBook)
function TL.KeepMark(m)
    if m.kind == "death" then return true end
    return m.kind == "loot" and m.words ~= nil and TL.spoilNames ~= nil and TL.spoilNames[m.words] == true
end

-- The map walks to scene i (the way map's own walk, as beside the book).
-- TL.pingT, when set (the ribbon's hover), is the exact moment to stand
-- on instead of the scene's end.
function TL.MoveMap(i, now)
    local Mp, way = TL.Mp, TL.way
    if not (Mp and way and Mp.host == TL.mapHost and Mp.GlideTo) then return end
    local sc = TL.tale and TL.tale.scenes[i]
    local T = tonumber(TL.pingT) or TL.times[i] or 0
    if (way.dur or 0) > 0 then T = math.min(T, way.dur) end
    Mp.upTo = math.max(Mp.upTo or 0, T)
    if Mp.Tabs then Mp.Tabs() end
    if Mp.Places then Mp.Places() end
    if not TL.pingT then T = TL.OnSceneMap(way, sc, T) end
    T = TL.DrawnT(way, T)
    local named = sc and Mp.Named and Mp.Named(way, Plain((sc.head or "") .. " " .. (sc.text or ""))) or nil
    -- (the author 5 Dec, second look: "it jumped there with no animation" and
    -- "still too fast". The map goes to the scene the mouse is on, but
    -- always walks there from where it stands, forward or back, through
    -- the floors between, at an unhurried pace (Mp.TravelSecs). It still
    -- never walks the road by itself.)
    -- (the author 5 Dec, third look: walking back looked as if the road rubbed
    -- itself out. Back to an earlier scene the map is at its start at
    -- once; it only walks on to a later one.)
    local back = (Mp.T or 0) > T + 0.01
    -- (1.1.0: a scene that knows its own span, startT to endT, is walked
    -- from its own start when the reading goes back to it: the map shows
    -- exactly the road that scene tells, never the road rubbed out)
    local from = not TL.pingT and sc and tonumber(sc.startT)
    if back and not now and from and from < T then
        Mp.T = TL.DrawnT(way, from)
        Mp.upTo = math.max(Mp.upTo or 0, Mp.T)
        pcall(Mp.GlideTo, T, named, Mp.TravelSecs(T), true, true)
        return
    end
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
    -- (1.1.0: a kind of run may keep only part of its map: a raid, the road up to the door)
    if TL.darkNote then TL.darkNote:Hide() end
    local keep = TL.MapFilter and TL.tale and TL.MapFilter[TL.tale.kind]
    if keep and TL.way then
        local ok, kept = pcall(keep, TL.way, Mp)
        if ok and TL.darkNote then TL.darkNote:Show() end
        if not (ok and kept) then TL.way = nil end
    end
    -- (a kind of run may word its own rolled map: TL.NoMapText[kind])
    local rolled = TL.NoMapText and TL.tale and TL.NoMapText[TL.tale.kind]
    TL.noMap:SetText("|cff" .. TL.MUTED .. (rolled or TL.NO_MAP) .. "|r")
    TL.noMap:SetShown(TL.way == nil)
    if not TL.way and Mp and Mp.host == TL.mapHost and UI.CloseWay then UI.CloseWay() end
end


function TL.ShowSlips(sc)
    local q = sc and sc.quote
    -- (1.1.0: a slip with nothing to read on it is never shown)
    local function Blank(t) return Plain(t):gsub("[^%w]", "") == "" end
    if q and q.text and not Blank(q.text) then
        TL.quote.text:SetText('"' .. q.text .. '"')
        TL.quote.who:SetText(q.who or "")
        -- (1.1.0: the line's slip shows only while the mouse is on the map)
        TL.quote.has = true
        TL.quote.hover()
    else
        TL.quote.has = false
        TL.quote:Hide()
    end
    -- (the author 5 Dec: "we have twice the pow pow pow") a note that only
    -- repeats the line on the quote slip is left out
    local function Plain(t) return tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[^%w]", ""):lower() end
    local said = q and q.text and Plain(q.text) or nil
    local notes = {}
    for _, n in ipairs(sc and sc.notes or {}) do
        local b = Plain(n.b)
        if not (said and said ~= "" and b ~= "" and (said:find(b, 1, true) or b:find(said, 1, true))) and not Blank(n.t) then notes[#notes + 1] = n end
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


-- the map follows the reading
TL.On("scene", function(i, now)
    if TL.layout ~= "folio" then return end
    TL.MoveMap(i, now)
    TL.ShowSlips(TL.tale and TL.tale.scenes[i])
end)


-- ---------------------------------------------------------
-- The companion: who they are on this road, in the drawer
-- ---------------------------------------------------------
local card = CreateFrame("Frame", nil, drawer)
card:SetPoint("TOPLEFT", drawer, "TOPLEFT", 0, -PAPER_TOP)
card:SetPoint("BOTTOMRIGHT", drawer, "BOTTOMRIGHT", 0, 24)
card:Hide()
TL.cardView = card
-- (1.1.0: the card is the scroll's own paper at the drawer's full height. The
-- paper's two shadow bands are part of its picture, so it is cut in three:
-- the top and bottom keep their shape, only the plain middle stretches.)
local PAPER_H = 684
local SX = D.w / 824
local TOP_ROWS, BOT_ROWS = 150, 144
local topH, botH = math.floor(TOP_ROWS * SX), math.floor(BOT_ROWS * SX)
local pTop = Tex(card, "scroll-paper.png", "BACKGROUND")
pTop:SetTexCoord(0, 1, 0, TOP_ROWS / PAPER_H)
pTop:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
pTop:SetSize(D.w, topH)
local pBot = Tex(card, "scroll-paper.png", "BACKGROUND")
pBot:SetTexCoord(0, 1, (PAPER_H - BOT_ROWS) / PAPER_H, 1)
pBot:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, 0)
pBot:SetSize(D.w, botH)
local pMid = Tex(card, "scroll-paper.png", "BACKGROUND")
pMid:SetTexCoord(0, 1, TOP_ROWS / PAPER_H, (PAPER_H - BOT_ROWS) / PAPER_H)
pMid:SetPoint("TOPLEFT", pTop, "BOTTOMLEFT", 0, 0)
pMid:SetPoint("BOTTOMRIGHT", pBot, "TOPRIGHT", 0, 0)
-- (the rollers stand on a frame above the tabs, so the tabs' feet are
-- tucked behind the wood)
local cardOver = CreateFrame("Frame", nil, card)
cardOver:SetAllPoints(card)
cardOver:SetFrameLevel(card:GetFrameLevel() + 5)
cardOver:EnableMouse(false)
local cardRollTop = Tex(cardOver, "scroll-roller-top.png", "OVERLAY")
local cardRollBottom = Tex(cardOver, "scroll-roller-bottom.png", "OVERLAY")
cardRollTop:SetSize(D.w + 12, RH)
cardRollTop:SetPoint("TOP", card, "TOP", 0, 14)
cardRollBottom:SetSize(D.w + 12, RH)
cardRollBottom:SetPoint("BOTTOM", card, "BOTTOM", 0, -14)
-- (every word stands on its own frame above the paper and the rollers)
local face = CreateFrame("Frame", nil, card)
face:SetAllPoints(card)
face:SetFrameLevel(card:GetFrameLevel() + 6)
face:EnableMouse(false)
local CARD_IN, CARD_TOP = 36, topH + 8     -- below the paper's top shadow, as the field note starts
local CARD_FOOT = botH + 6                 -- above its bottom shadow
local CARD_W = D.w - 2 * CARD_IN
card.name = Text(face, "title", 26)
card.name:SetPoint("TOPLEFT", CARD_IN, -CARD_TOP)
card.name:SetWidth(CARD_W)
card.name:SetWordWrap(false)
card.line = Text(face, "body", 14.5)
card.line:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -4)
card.line:SetWidth(CARD_W)
card.body = Text(face, "body", 14)
card.body:SetPoint("TOPLEFT", card.line, "BOTTOMLEFT", 0, -8)
card.body:SetWidth(CARD_W)
if card.body.SetSpacing then card.body:SetSpacing(1) end
card.figure = TL.WordLink(face, 150, 18, "See them, in full", function()
    if card.key then TL.PersonWindow(card.key) end
end)
card.figure:SetPoint("BOTTOMRIGHT", -CARD_IN, CARD_FOOT)
-- the party, one name each: a click puts that one on the card
card.picks = {}
function TL.LayPicks(tale)
    local x, y = 0, 0
    for i = 1, math.max(#card.picks, #(tale and tale.party or {})) do
        local p = tale and tale.party and tale.party[i]
        local b = card.picks[i]
        if not b then
            b = CreateFrame("Button", nil, face)
            b:SetHeight(18)
            b.text = Text(b, "italic", 14)
            b.text:SetPoint("LEFT")
            b:SetScript("OnClick", function(self) if self.first then TL.ShowCompanion(self.first) end end)
            card.picks[i] = b
        end
        if p and i <= 8 then
            b.first = p.first
            b.text:SetText(p.first)
            local hex = tostring(p.ink or ""):match("^%x%x%x%x%x%x$")
            if hex then b.text:SetTextColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255) end
            local w = math.ceil(N(b.text:GetStringWidth(), 50)) + 12
            b:SetWidth(w)
            if x + w > CARD_W then x, y = 0, y + 20 end
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", face, "BOTTOMLEFT", CARD_IN + x, CARD_FOOT + 22 + y)
            x = x + w
            b:Show()
        else
            b:Hide()
        end
    end
end

-- their figure in the lower half: the live model when the game can draw
-- one (near you, or a likeness), else their race in ink
local FIG_H = 210
local function CardFigure()
    local F = UI.figures
    if not (F and F.NewSlot) then return nil end
    if card.fig then return card.fig end
    local ok, s = pcall(F.NewSlot, card, nil)
    if not (ok and s) then return nil end
    s.cardFrame = true
    s:SetSize(FIG_H * (F.FIG_ASPECT or 0.6), FIG_H)
    s:SetPoint("BOTTOM", card, "BOTTOM", 0, CARD_FOOT + 70)
    s:SetFrameLevel(card:GetFrameLevel() + 2)
    s:EnableMouse(false)
    s.shadow:SetAllPoints(s)
    card.fig = s
    return s
end
function TL.FillCardFigure(who)
    local s = CardFigure()
    if not s then return end
    local F = UI.figures
    local st = TL.st
    local p
    for _, m in ipairs(ns.StoryParty and st and ns.StoryParty(st) or {}) do
        if type(m) == "table" and m.name == who.name then p = m end
    end
    p = p or { name = who.name }
    pcall(function() if F.ClearSlotModel then F.ClearSlotModel(s) end end)
    s.shadow:Hide()
    local shown = false
    local unit = F.NearUnit and F.NearUnit(p.name, true)
    local isYou = st and st.char ~= nil and p.name == st.char
    if isYou then unit = "player" end
    local okR, real = pcall(function() return unit and F.ShowReal(s, unit, (isYou and st.gear) or p.gear) end)
    shown = okR and real or false
    if not shown then
        local okS, stand = pcall(function() return F.ShowStandIn(s, p) end)
        shown = okS and stand or false
    end
    if shown then
        pcall(F.FitModel, s, s:GetWidth(), s:GetHeight())
    else
        local tex, unknown = ns.ShadowTexture(p.race, p.sex)
        s.shadow:SetTexture(tex)
        F.InkFigure(s.shadow, unknown)
        s.shadow:Show()
    end
end

-- Fills the card for the one of the party with this first name
-- (1.1.0) What one won on this run: each find in its quality ink, hovered for
-- the game's own item tooltip, shift-click puts the link in your own chat
-- box (nothing is sent). Without a saved link it falls back to the item id,
-- then to plain coloured words.
local WON_MAX = 5
local wonRows = {}
local function WonLink(it)
    if type(it.link) == "string" and it.link:find("|Hitem:", 1, true) then return it.link end
    local id = tonumber(it.id)
    if id and id > 0 then return "item:" .. id end
    return nil
end
local function WonRow(i)
    local b = wonRows[i]
    if b then return b end
    b = CreateFrame("Button", nil, card)
    b:SetSize(CARD_W, 16)
    b.text = Text(b, "body", 14)
    b.text:SetPoint("TOPLEFT")
    b.text:SetWidth(CARD_W)
    b.text:SetWordWrap(false)
    b:SetScript("OnEnter", function(self)
        local link = self.item and WonLink(self.item)
        if link and UI.ItemTip then UI.ItemTip(self, "ANCHOR_RIGHT", link) end
    end)
    b:SetScript("OnLeave", function() if UI.HideItemTip then UI.HideItemTip() end end)
    b:SetScript("OnClick", function(self)
        local link = self.item and self.item.link
        if type(link) == "string" and link:find("|Hitem:", 1, true) and HandleModifiedItemClick then
            pcall(HandleModifiedItemClick, link)
        end
    end)
    if ns.WatchFrame then pcall(ns.WatchFrame, b, "TaleWonRow" .. i) end
    wonRows[i] = b
    return b
end
function TL.LayWonRows(won)
    for _, b in ipairs(wonRows) do b:Hide() b.item = nil end
    local prev
    for k = 1, math.min(WON_MAX, #won) do
        local it, b = won[k], WonRow(k)
        local q = tonumber(it.q) or 1
        b.item = it
        b.text:SetText("|cff" .. (ns.QUALITY_INK and ns.QUALITY_INK[q] or TL.MUTED) .. tostring(it.name) .. "|r")
        b:ClearAllPoints()
        if prev then b:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2)
        else b:SetPoint("TOPLEFT", card.body, "BOTTOMLEFT", 0, -2) end
        b:EnableMouse(WonLink(it) ~= nil)
        b:Show()
        prev = b
    end
    if #won > WON_MAX then
        local b = WonRow(WON_MAX + 1)
        b.text:SetText("|cff" .. TL.MUTED .. "and " .. (#won - WON_MAX) .. " more|r")
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2)
        b:EnableMouse(false)
        b:Show()
    end
end

function TL.ShowCompanion(first)
    local tale = TL.tale
    if not tale then return end
    local who
    for _, p in ipairs(tale.party or {}) do if p.first == first then who = p end end
    -- (1.1.0: the card opens on a companion, never on you, unless you went alone)
    if not who then
        local me = ns.StripRealm(tostring((TL.st and (TL.st.char or TL.st.owner)) or ""))
        for _, p in ipairs(tale.party or {}) do
            if not who and ns.StripRealm(tostring(p.name or "")) ~= me then who = p end
        end
        who = who or (tale.party or {})[1]
    end
    if not who then card.name:SetText("") card.line:SetText("") card.body:SetText("") TL.LayWonRows({}) return end
    local key = "p_" .. who.first:lower():gsub("%W", "")
    card.key = key
    TL.companion = who.first
    -- (asked again each time: the face may have been refused when this was made)
    Font(card.name, "title", 26)
    card.name:SetText("")
    card.name:SetText(who.first)
    if not TL.cardWordSeen then
        TL.cardWordSeen = true
        if TL.SeeWord then TL.SeeWord(card.name, "card name") end
    end
    local hex = tostring(who.ink or ""):match("^%x%x%x%x%x%x$")
    if hex then
        card.name:SetTextColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255)
    else
        card.name:SetTextColor(TL.INK[1], TL.INK[2], TL.INK[3])
    end
    card.name:Show()
    local glance = ns.PersonGlance and ns.PersonGlance(who.name) or nil
    local lines = {}
    card.line:SetText(glance and glance.lines and glance.lines[1] and ("|cff" .. TL.MUTED .. glance.lines[1] .. "|r") or "")
    local c = tale.cards and tale.cards[key]
    if c and type(c.road) == "table" and #c.road > 0 then
        lines[#lines + 1] = "|cff" .. TL.EMBER .. "His road with you:|r"
        for _, r in ipairs(c.road) do
            local book = tostring(r.book or ""):gsub("%.$", "")
            lines[#lines + 1] = "|cff" .. TL.MUTED .. (r.when or "") .. ":|r " .. book
        end
    end
    if glance and glance.lines then
        for k = 2, #glance.lines do lines[#lines + 1] = "|cff" .. TL.MUTED .. glance.lines[k] .. "|r" end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "|cff" .. TL.RED .. "On this road|r"
    lines[#lines + 1] = who.epithetTip or (who.grew and not (who.levels and #who.levels > 0) and (who.first .. " grew stronger on this road.")) or "There on the road."
    -- (1.1.0: each step in growing this run, with its facts, above the finds)
    for k = 1, math.min(2, #(who.levels or {})) do
        lines[#lines + 1] = ""
        for _, l in ipairs(TL.LevelFactLines(who, k) or {}) do lines[#lines + 1] = l end
    end
    -- (everything this one won: the page's spoils and the rest it left out)
    local won, seen = {}, {}
    for _, list in ipairs({ tale.spoils or {}, tale.restSpoils or {} }) do
        for _, it in ipairs(list) do
            if it.who and it.name and it.who:match("^(%S+)") == who.first and not seen[it.name] then
                seen[it.name] = true
                won[#won + 1] = it
            end
        end
    end
    if #won > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "|cff" .. TL.RED .. "Won on this run|r"
    end
    TL.LayWonRows(won)
    card.body:SetText(table.concat(lines, "\n"))
    card.figure:SetShown(c ~= nil and c.person ~= nil)
    TL.LayPicks(tale)
    TL.ShowDrawer("company")
    pcall(TL.FillCardFigure, who)
    TL.DrawerFigureSync()
end
TL.On("level:click", function(first) TL.ShowCompanion(first) end)

-- ---------------------------------------------------------
-- The rolled map of a field note: two rollers with a band of paper
-- between, on the desk beside the sheet. With a road worth drawing it
-- unrolls into the drawer, as the two pages' map does.
-- ---------------------------------------------------------
local tube = TL.Part("note", CreateFrame("Button", nil, TL.frame))
tube:SetSize(210, 120)
-- (1.4: on the right page, level, in its middle; the field note fills the left)
TL.TUBE = { x = TL.RIGHT.x + math.floor((TL.RIGHT.w - 210) / 2), y = 470 }
tube:SetPoint("TOPLEFT", TL.frame, "TOPLEFT", TL.TUBE.x, -TL.TUBE.y)
local tRollA = Tex(tube, "scroll-roller-top.png", "ARTWORK")
tRollA:SetPoint("TOP", 0, 0)
tRollA:SetSize(210, 35)
local tBand = Tex(tube, "scroll-paper.png", "BACKGROUND")
tBand:SetPoint("TOP", 0, -26)
tBand:SetSize(186, 66)
tBand:SetTexCoord(0, 1, 0.3, 0.5)
local tRollB = Tex(tube, "scroll-roller-bottom.png", "ARTWORK")
tRollB:SetPoint("BOTTOM", 0, 0)
tRollB:SetSize(210, 35)
tube.label = Text(tube, "italic", 13, "CENTER")
tube.label:SetPoint("TOP", tube, "BOTTOM", 0, -4)
tube.label:SetWidth(210)
tube.label:SetText("|cff" .. TL.MUTED .. "the map, rolled|r")
TL.tube = tube
-- (19 Dec: no hover sentence; its own label names it)
tube:SetScript("OnLeave", function() TL.LeavePerson("tube") end)
if TL.WatchClick then TL.WatchClick(tube, "rolled map") end
-- the field note's map unrolls into the drawer (and the drawer's Map tab,
-- or the tube again, rolls it up)
function TL.ToggleNoteMap()
    if not tube.route then return end
    if TL.drawerOpen then
        TL.CloseDrawer()
        TL.noteMapOpen = false
        return
    end
    TL.LayDrawer(TL.tale, TL.st)
    TL.OpenDrawer("map")
    TL.noteMapOpen = true
    TL.MoveMap(#TL.tale.scenes, true)
end
tube:SetScript("OnClick", function() TL.ToggleNoteMap() end)
function TL.LayRolled(tale, st)
    TL.noteMapOpen = false
    local run = ns.StoryMapRun and ns.StoryMapRun(st)
    tube.route = run ~= nil
    if tube.route and TL.id and TL.drawerMemory[TL.id] == true then
        TL.LayDrawer(tale, st)
        TL.OpenDrawer("map", true)
        TL.noteMapOpen = true
        TL.MoveMap(#tale.scenes, true)
    end
end
TL.On("layout", function(layout) if layout ~= "note" then TL.noteMapOpen = false end end)
