local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- My Journey's zone map (1.4 window, wave 2, package 2F): the right page's
-- second view, "Zone map", beside the Overview. The zone's own drawing
-- (Media/Map/z, 1152 x 768, and its colour wash) is laid large and unfaded
-- across the right page (512 wide, 341 high), with:
--   * a numbered wax pin for each card shown on the left that has a place
--     on this map, in the cards' order (the number written by the game, 1
--     to 9; a tenth pin and on is plain wax), level, never turned;
--   * hover both ways: a card lights its pin (VD.LightPin), a pin lights
--     its card; a click on a pin opens its moment;
--   * the names of the zone's parts from ns.WayLabels(mapId), written by
--     the game in small ink and never over a pin; none known, none shown.
-- A month at sixty shows the zone with the most moments ("Most moments
-- in ..."), the other places named beneath. A zone with no drawing has no
-- map view (UI_Journey.lua leaves the tab out).
-- Data only through VD.ov (ns.VolumeOverview), VD.cards and ns.WayLabels.
-- Nothing here is saved.
-- =========================================================
local JM = {}
UI.journeyMap = JM
local VD, VP = UI.volume, UI.volumePicture
local N, Text = TL.N, TL.Text
local R = TL.pageR.rect

JM.HEAD_H = 32
JM.MAP = { w = VD.MAP.w, h = VD.MAP.h }
JM.PIN = { size = 26, lit = 32, numbered = 9 }
JM.LABEL = { size = 12, clear = 18 }
JM.WAX = { 0.50, 0.11, 0.08 }       -- a plain round of dark red wax where no painting stands
JM.NUMBER = { 0.97, 0.91, 0.78 }    -- the pin's number on the wax
local MUTED = { 0.42, 0.32, 0.21 }

local page = TL.Part("volume", CreateFrame("Frame", nil, TL.pageR))
page:SetPoint("TOPLEFT", TL.pageR, "TOPLEFT", 0, 0)
page:SetSize(R.w, R.h)
page:Hide()
JM.page = page
ns.WatchFrame(page, "journey zone map")

local head = Text(page, "title", 14, "CENTER")
head:SetPoint("TOP", page, "TOP", 0, -10)
head:SetWidth(R.w)
JM.head = head

local box = CreateFrame("Frame", nil, page)
box:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -JM.HEAD_H)
box:SetSize(JM.MAP.w, JM.MAP.h)
box.wash = box:CreateTexture(nil, "BACKGROUND", nil, 1)
box.wash:SetAllPoints(box)
box.ink = box:CreateTexture(nil, "BACKGROUND", nil, 2)
box.ink:SetAllPoints(box)
JM.box = box

local under = Text(page, "italic", 15, "CENTER")
under:SetPoint("TOP", box, "BOTTOM", 0, -10)
under:SetWidth(R.w - 20)
under:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
JM.under = under

JM.pins, JM.labels = {}, {}

-- ---------------------------------------------------------
-- The drawing, large and unfaded (no soft edge, full strength)
-- ---------------------------------------------------------
function JM.Drawing(mapId)
    local zone = mapId and VP.Zone(mapId)
    if not (zone and zone.file) then
        box.wash:Hide()
        box.ink:Hide()
        return false
    end
    if zone.wash then
        box.wash:SetTexture(VP.ZonePath(zone.wash))
        box.wash:SetAlpha(1)
        box.wash:Show()
    else
        box.wash:Hide()
    end
    box.ink:SetTexture(VP.ZonePath(zone.file))
    box.ink:SetVertexColor(0.62, 0.46, 0.30, 1)
    box.ink:SetAlpha(1)
    box.ink:Show()
    return true
end

-- Whether a book has a map view at all: a zone (or a month's busiest zone)
-- with a drawing
function JM.Has(ov)
    if not (ov and ov.head and VD.MapOf) then return false end
    local ok, mapId = pcall(VD.MapOf, ov)
    local zone = ok and mapId and VP.Zone(mapId)
    return (zone and zone.file) and true or false, ok and mapId or nil
end

-- ---------------------------------------------------------
-- The pins
-- ---------------------------------------------------------
local function SetLit(p, on)
    local s = on and JM.PIN.lit or JM.PIN.size
    p:SetSize(s, s)
    p.lit = on and true or false
    pcall(p.SetFrameLevel, p, box:GetFrameLevel() + (on and 8 or 4))
end

local function MakePin()
    local p = CreateFrame("Button", nil, box)
    p:SetSize(JM.PIN.size, JM.PIN.size)
    p.shade = VP.Disc(p, nil, "BACKGROUND")
    p.shade:SetPoint("TOPLEFT", p, "TOPLEFT", -1, 0)
    p.shade:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 1, -2)
    p.shade:SetVertexColor(0.16, 0.08, 0.04, 0.45)
    -- (where the wax painting is still pending: a round of dark red wax)
    p.dot = VP.Disc(p, nil, "ARTWORK", 0)
    p.dot:SetAllPoints(p)
    p.dot:SetVertexColor(JM.WAX[1], JM.WAX[2], JM.WAX[3], 1)
    p.wax = p:CreateTexture(nil, "ARTWORK", nil, 1)
    p.wax:SetAllPoints(p)
    p.num = Text(p, "title", 13, "CENTER")
    p.num:SetPoint("CENTER", p, "CENTER", 0, 0)
    p.num:SetTextColor(JM.NUMBER[1], JM.NUMBER[2], JM.NUMBER[3])
    p.num:SetWordWrap(false)
    local _, level = ns.Art.Place(p.wax, "ui", "wax-blank")
    p.artLevel = level
    p.dot:SetShown(level ~= "art")
    local ph = ns.Art.PlaceholderOf and ns.Art.PlaceholderOf(p.wax)
    if ph and ph.label then ph.label:Hide() end
    p:SetScript("OnEnter", function(self)
        SetLit(self, true)
        JM.LightCard(self.index, true)
        local c = VD.cards and VD.cards[self.index]
        TL.Tip("jpin", c and c.title or "", "", false)
    end)
    p:SetScript("OnLeave", function(self)
        SetLit(self, VD.sel == self.index)
        JM.LightCard(self.index, false)
        TL.LeavePerson("jpin")
    end)
    p:SetScript("OnClick", function(self)
        TL.LeavePerson("jpin")
        JM.LightCard(self.index, false)
        VD.Choose(self.index)
    end)
    return p
end

-- a pin under the mouse lights its card on the left page (the card's own
-- hover wash), and brings it into sight
function JM.LightCard(i, on)
    local b = i and VD.CardButton(i)
    if not (b and b:IsShown()) then return false end
    if on and VD.sel ~= i then b.wash:Show() else b.wash:Hide() end
    if on and VD.ShowCard then VD.ShowCard(i) end
    JM.cardLit = on and i or nil
    return true
end

-- a card under the mouse lights its pin (VD.LightPin's door)
function JM.LightPin(i, on)
    local hit = false
    for _, p in ipairs(JM.pins) do
        if p:IsShown() and p.index == i then
            SetLit(p, on or VD.sel == i)
            hit = true
        end
    end
    JM.pinLit = (on and hit) and i or nil
    return hit
end

-- The places of the cards on this map: card index -> { x, y }, for the
-- cards shown on the left now (folded or left out by a pill: no pin)
function JM.Spots(ov, mapId)
    local byBeat = {}
    for _, pin in ipairs(ov.pins or {}) do
        local on = pin.mapId == nil or tonumber(pin.mapId) == tonumber(mapId)
        if on and pin.beatId ~= nil and tonumber(pin.x) and tonumber(pin.y) then byBeat[pin.beatId] = pin end
    end
    local list, off = {}, 0
    for i, card in ipairs(VD.cards or {}) do
        local b = VD.CardButton(i)
        if b and b:IsShown() then
            local at
            for _, id in ipairs(card.beatIds or {}) do
                if byBeat[id] then at = byBeat[id] break end
            end
            if at then list[#list + 1] = { index = i, x = tonumber(at.x), y = tonumber(at.y) } end
        end
    end
    for _, pin in ipairs(ov.pins or {}) do
        if not (pin.mapId == nil or tonumber(pin.mapId) == tonumber(mapId)) then off = off + 1 end
    end
    return list, off
end

-- ---------------------------------------------------------
-- The names of the zone's parts, in small ink, never over a pin
-- ---------------------------------------------------------
local function Label(i)
    local l = JM.labels[i]
    if not l then
        l = Text(box, "italic", JM.LABEL.size, "CENTER")
        l:SetWordWrap(false)
        l:SetTextColor(0.30, 0.20, 0.12)
        JM.labels[i] = l
    end
    TL.Font(l, "italic", JM.LABEL.size)
    l:ClearAllPoints()
    l:Show()
    return l
end

-- true when a name of width w centred at (x, y) would lie over a pin
local function OverPin(x, y, w, placed)
    local hw, hh = w / 2 + 4, JM.LABEL.clear / 2
    for _, s in ipairs(placed) do
        local r = JM.PIN.lit / 2
        if math.abs(s.px - x) < hw + r and math.abs(s.py - y) < hh + r then return true end
    end
    return false
end

function JM.Labels(mapId, placed)
    local list = {}
    if ns.WayLabels then
        local ok, res = pcall(ns.WayLabels, mapId)
        if ok and type(res) == "table" then list = res end
    end
    local n, skipped = 0, 0
    for _, lab in ipairs(list) do
        local x, y = tonumber(lab.x), tonumber(lab.y)
        local name = ns.SafeStr and ns.SafeStr(lab.name) or lab.name
        if x and y and type(name) == "string" and name ~= "" then
            local l = Label(n + 1)
            l:SetText(name)
            local w = math.max(20, TL.Unbounded(l))
            local px, py = x * JM.MAP.w, y * JM.MAP.h
            local spot
            -- (its own spot, else just above or below it; never over a pin
            -- and never past the drawing's edge)
            for _, dy in ipairs({ 0, -JM.LABEL.clear, JM.LABEL.clear }) do
                local cy = py + dy
                local inside = px - w / 2 >= 2 and px + w / 2 <= JM.MAP.w - 2 and cy >= 8 and cy <= JM.MAP.h - 8
                if inside and not OverPin(px, cy, w, placed) then spot = cy break end
            end
            if spot then
                n = n + 1
                l:SetPoint("CENTER", box, "TOPLEFT", px, -spot)
            else
                l:Hide()
                skipped = skipped + 1
            end
        end
    end
    for i = n + 1, #JM.labels do JM.labels[i]:Hide() end
    return n, skipped
end

-- ---------------------------------------------------------
-- The view
-- ---------------------------------------------------------
function JM.Draw()
    local ov = VD.ov
    VD.mapSeen = { drawn = false, pins = 0, off = 0, labels = 0 }
    if not (ov and ov.head) then
        box:Hide()
        return false
    end
    local mapId, others = VD.MapOf(ov)
    local month = ov.head.mode == "endgame"
    local drawn = JM.Drawing(mapId)
    local zone = mapId and VP.Zone(mapId)
    local words = month and (zone and ("Most moments in " .. tostring(zone.name)) or "Where the month went") or "Where it happened"
    TL.Font(head, "title", 14)
    head:SetText("|cff" .. TL.RED .. "~ " .. words .. " ~|r")
    VD.mapSeen = { map = mapId, drawn = drawn, pins = 0, off = 0, labels = 0, heading = words, others = #others }
    box:SetShown(drawn)
    local spots, off = {}, 0
    if drawn then spots, off = JM.Spots(ov, mapId) end
    local placed = {}
    for k, s in ipairs(spots) do
        local p = JM.pins[k]
        if not p then p = MakePin() JM.pins[k] = p end
        p.index = s.index
        p.num:SetText(k <= JM.PIN.numbered and tostring(k) or "")
        TL.Font(p.num, "title", 13)
        p:ClearAllPoints()
        local px, py = s.x * JM.MAP.w, s.y * JM.MAP.h
        p:SetPoint("CENTER", box, "TOPLEFT", px, -py)
        p:Show()
        SetLit(p, VD.sel == s.index)
        placed[#placed + 1] = { px = px, py = py }
    end
    for k = #spots + 1, #JM.pins do JM.pins[k]:Hide() end
    local nLabels, skipped = 0, 0
    if drawn then nLabels, skipped = JM.Labels(mapId, placed) else JM.Labels(nil, {}) end
    VD.mapSeen.pins, VD.mapSeen.off, VD.mapSeen.labels, VD.mapSeen.labelsSkipped = #spots, off, nLabels, skipped
    -- under the drawing: no marks, or the month's other places
    local line
    if drawn and #spots == 0 then
        line = (ns.Get and ns.Get("recordWay") == false) and "Record the way was off, so no marks were kept on the map."
            or "No marks were kept on this map."
    end
    if #others > 0 then
        line = (line and (line .. " ") or "") .. "Also in this month: " .. table.concat(others, ", ")
    end
    TL.Font(under, "italic", 15)
    under:SetText(line or "")
    under:SetShown(line ~= nil)
    JM.Seen()
    return drawn
end

-- the self-check: the map as the game drew it
function JM.Seen()
    local m = VD.mapSeen or {}
    local es = N(box.GetEffectiveScale and box:GetEffectiveScale(), 1)
    local px = string.format("%dx%d px", math.floor(N(box:GetWidth()) * es + 0.5), math.floor(N(box:GetHeight()) * es + 0.5))
    local wax = JM.pins[1] and JM.pins[1].artLevel or "none"
    local line = string.format("map %s %s, %s units %dx%d (%s), %d pins numbered to %d (%d on another map), wax %s, %d labels (%d kept off a pin), shown %s",
        tostring(m.map), m.drawn and "drawn" or "not drawn", m.drawn and "unfaded" or "-", JM.MAP.w, JM.MAP.h, px,
        m.pins or 0, math.min(m.pins or 0, JM.PIN.numbered), m.off or 0, tostring(wax), m.labels or 0, m.labelsSkipped or 0,
        tostring(page:IsVisible() and true or false))
    JM.seen = line
    ns.Debug("ui", "journey zone map: " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("journey map", line) end
    return line, px
end
