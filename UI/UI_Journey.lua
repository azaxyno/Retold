local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- My Journey, the host around the solo pages (1.4 window, wave 2, package
-- 2F). What the rail's My Journey tab opens, on the open book (the tale
-- desk's "volume" layout):
--   * the book of the zone the character stands in; or, for a character
--     above the first step with no moment yet, the prologue (ns.Prologue's
--     lines) on the left page; with neither, one quiet line;
--   * the header on the cream paper at y 52 to 80: the zone picker (the
--     character's zones, a sealed one marked with a small seal, then "The
--     months at sixty", then "All zones"), the quiet ink links of
--     UI_VolumeDesk.lua after it, and over the right page the ink tabs
--     Overview | Zone map (UI_JourneyMap.lua; only for a zone with a drawing);
--   * the pills at the top of the left page: All | Grudges | Highlights |
--     Your Road (the Road's page, UI_Road.lua, lies here now);
--   * "All zones": every zone's cards under its name, newest zone first, no
--     numbers; a click opens the card in its own zone.
-- The pages themselves are UI_VolumeDesk / UI_VolumeMargin / UI_VolumeMoment.
-- Data only through ns.ActiveVolume (by UI.OpenCurrentVolume), ns.Prologue,
-- ns.VolumeCardsAll, ns.VolumeOverview (VD.ov) and the "journey" bank.
-- Nothing here is saved.
--   UI.journey.Open()          the rail tab's door: "volume" | "prologue" | "quiet"
--   UI.journey.ShowAll()       the All zones page
-- =========================================================
local J = {}
UI.journey = J
local VD, JM, VP = UI.volume, UI.journeyMap, UI.volumePicture
local N, Text = TL.N, TL.Text
local f = TL.frame
local L, R = VD.LEFT, VD.RIGHT
local MUTED = { 0.42, 0.32, 0.21 }

J.PICKER = { w = 180, h = 24, seal = 16 }
J.PILL = { h = 24, pad = 12, gap = 8, size = 14 }
J.PILLS = {
    { key = "all", label = "All" },
    { key = "grudges", label = "Grudges" },
    { key = "highlights", label = "Highlights" },
    { key = "road", label = "Your Road" },
}
-- which cards each pill keeps (by the card's arc; an ember or a line as
-- typed makes a card a highlight too)
J.PILL_ARCS = {
    grudges = { debt = true, settled = true },
    highlights = { named = true, edge = true, mark = true, kept = true, tale = true, stranger = true, company = true,
        errand = true, settled = true },
}
J.MONTHS = "The months at sixty"
J.ALL = "All zones"
J.ALL_ROW = { head = 34, gap = 2, pad = 8 }

J.view, J.pill, J.right = "zone", "all", "overview"

local function First(name) return (tostring(name or ""):match("^(%S+)")) or tostring(name or "") end
local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end
local function Number(n)
    local VN = ns.narratorVolume
    return VN and VN.Number and VN.Number(n) or tostring(n)
end

-- ---------------------------------------------------------
-- Which cards a pill keeps
-- ---------------------------------------------------------
function J.Keeps(key, card)
    if key == "all" or key == "road" or key == nil then return true end
    local arcs = J.PILL_ARCS[key]
    if not arcs then return true end
    if arcs[card.arc] then return true end
    if key == "highlights" and (card.ember or card.quote or card.preview) and not card.epilogue then return true end
    return false
end
function J.Filter()
    local key = J.pill
    if key == "all" or key == "road" then return nil end
    return function(card) return J.Keeps(key, card) end
end

-- ---------------------------------------------------------
-- The picker's entries: this character's zones (newest first, a sealed one
-- marked), then the months at sixty, then All zones
-- ---------------------------------------------------------
function J.Entries()
    local out, zones, months = {}, {}, {}
    if ns.VolumeCardsAll then
        local ok, z = pcall(ns.VolumeCardsAll, { mode = "zone", withPreview = true })
        zones = ok and z or {}
        local okM, m = pcall(ns.VolumeCardsAll, { mode = "endgame", withPreview = true })
        months = okM and m or {}
    end
    for _, g in ipairs(zones) do
        out[#out + 1] = { text = g.title, vol = g.vol, sealed = g.vol.state == "bound" }
    end
    if #months > 0 then
        out[#out + 1] = { text = J.MONTHS, head = true }
        for _, g in ipairs(months) do
            out[#out + 1] = { text = g.title, vol = g.vol, sealed = g.vol.state == "bound", month = true }
        end
    end
    if #zones + #months > 0 then out[#out + 1] = { text = J.ALL, all = true } end
    J.entryCounts = { zones = #zones, months = #months }
    return out
end

function J.Pick(e)
    if not e or e.head then return false end
    if e.all then return J.ShowAll() end
    if e.vol and UI.OpenVolume then
        J.HandPick(e.vol)
        return UI.OpenVolume(e.vol)
    end
    return false
end

-- ---------------------------------------------------------
-- The header: the picker and the right page's two ink tabs
-- ---------------------------------------------------------
local head = VD.header
VD.HEAD_X = J.PICKER.w + 12

-- (Build 5) The zone picker is the addon's one parchment dropdown,
-- UI.PaperDropdown (cream paper, sepia edge, dark ink, an ink arrow): no
-- grey game dropdown, closed or open. Its list is the book's own small
-- menu (UI.OpenMenu, parchment too), opened by J.OpenPickerMenu so the
-- months heading and the sealed zones' small seals stay.
local function BuildPicker()
    local b = UI.PaperDropdown(head, J.PICKER.w, J.PICKER.h)
    b:ClearAllPoints()
    b:SetPoint("LEFT", head, "LEFT", 0, 0)
    b.kind = "paper"
    b.text = b.words
    -- room for the small seal of a sealed zone, before the arrow
    b.words:ClearAllPoints()
    b.words:SetPoint("LEFT", b, "LEFT", 8, 0)
    b.words:SetPoint("RIGHT", b, "RIGHT", -(20 + J.PICKER.seal + 4), 0)
    b.words:SetJustifyV("MIDDLE")
    b:SetScript("OnClick", function(self)
        if J.menuOpenFrom == self and UI.menu and UI.menu:IsShown() then
            UI.CloseMenu()
            return
        end
        J.OpenPickerMenu(self)
    end)
    return b
end
-- (UI_PaperDropdown.lua loads after this file: the picker is made the first
-- time the header is laid, before anything of it is shown)
local picker
function J.EnsurePicker()
    if picker then return picker end
    if not UI.PaperDropdown then
        if TL.Loud then TL.Loud("My Journey's zone picker: the parchment dropdown is missing") end
        return nil
    end
    picker = BuildPicker()
    J.picker = picker
    ns.WatchFrame(picker, "journey zone picker")
    J.pickerSeal:ClearAllPoints()
    J.pickerSeal:SetPoint("RIGHT", picker, "RIGHT", -22, 0)
    return picker
end

-- the small seal of a sealed zone, beside the picker's words
local function MakeSeal(parent, size)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(size, size)
    s.dot = VP.Disc(s, nil, "ARTWORK", 0)
    s.dot:SetAllPoints(s)
    s.dot:SetVertexColor(JM.WAX[1], JM.WAX[2], JM.WAX[3], 1)
    s.wax = s:CreateTexture(nil, "ARTWORK", nil, 1)
    s.wax:SetAllPoints(s)
    local _, level = ns.Art.Place(s.wax, "ui", "wax-blank")
    s.artLevel = level
    s.dot:SetShown(level ~= "art")
    local ph = ns.Art.PlaceholderOf and ns.Art.PlaceholderOf(s.wax)
    if ph and ph.label then ph.label:Hide() end
    s:Hide()
    return s
end
J.pickerSeal = MakeSeal(head, J.PICKER.seal)

-- The fallback's menu: the book's own small menu, the sealed lines marked
-- with the same small seal at their right end
J.menuSeals = {}
function J.OpenPickerMenu(anchor)
    local items = {}
    local sealedAt = {}
    for _, e in ipairs(J.Entries()) do
        if e.head then
            items[#items + 1] = { text = e.text, head = true }
        else
            items[#items + 1] = { text = e.text, fn = function() J.Pick(e) end }
            if e.sealed then sealedAt[#items] = true end
        end
    end
    if #items == 0 or not UI.OpenMenu then return false end
    local menu = UI.OpenMenu(anchor, items, { width = J.PICKER.w + 30 })
    J.menuOpenFrom = anchor
    if anchor and anchor.Paint then anchor:Paint(true) end
    for _, s in ipairs(J.menuSeals) do s:Hide() end
    local n = 0
    for i in pairs(sealedAt) do
        n = n + 1
        local s = J.menuSeals[n]
        if not s then
            s = MakeSeal(menu, 14)
            pcall(s.SetFrameLevel, s, (menu:GetFrameLevel() or 0) + 10)
            J.menuSeals[n] = s
        end
        s:ClearAllPoints()
        s:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -12, -9 - (i - 1) * 22)
        s:Show()
    end
    if not J.menuHooked and menu.HookScript then
        J.menuHooked = true
        menu:HookScript("OnHide", function()
            for _, s in ipairs(J.menuSeals) do s:Hide() end
            local was = J.menuOpenFrom
            J.menuOpenFrom = nil
            if was and was.Paint then was:Paint(false) end
        end)
    end
    J.menuSealsShown = n
    ns.Debug("ui", string.format("journey picker menu: %d lines, %d sealed marked", #items, n))
    return true
end

-- what the picker says: the open book's name, All zones, or nothing
function J.PickerLabel()
    if J.view == "all" then return J.ALL end
    if J.view == "zone" and VD.head then return tostring(VD.head.place or "") end
    return "My Journey"
end
function J.LayPicker()
    local label = J.PickerLabel()
    J.pickerLabel = label
    if not J.EnsurePicker() then return false end
    picker:SetLabel(label)
    local sealed = J.view == "zone" and VD.head and VD.head.state == "bound" and VD.head.mode == "zone"
    J.pickerSeal:SetShown(sealed and true or false)
    local any = #J.Entries() > 0
    picker:SetShown(any)
    return any
end

-- the right page's two views, as ink tabs over it
J.tabOverview = TL.TabButton(head, "Overview", nil, "ink")
J.tabMap = TL.TabButton(head, "Zone map", nil, "ink")
for _, t in ipairs({ J.tabOverview, J.tabMap }) do
    t:SetScript("OnEnter", nil)
    t:SetScript("OnLeave", nil)
end
J.tabOverview:SetScript("OnClick", function() J.HandPick(VD.vol, "overview") J.ShowRight("overview") end)
J.tabMap:SetScript("OnClick", function() J.HandPick(VD.vol, "map") J.ShowRight("map") end)
function J.LayTabs(hasMap)
    local on = VD.sel == nil
    J.tabOverview.SetActive(on and J.right == "overview")
    J.tabMap.SetActive(on and J.right == "map")
    J.tabOverview.Refresh()
    J.tabMap.Refresh()
    J.tabMap:SetShown(hasMap and true or false)
    local G = TL.INK_TAB.gap
    local wo, wm = N(J.tabOverview:GetWidth()), hasMap and N(J.tabMap:GetWidth()) or 0
    local both = wo + (hasMap and (G + wm) or 0)
    local mid = (R.x - L.x) + R.w / 2
    J.tabOverview:ClearAllPoints()
    J.tabOverview:SetPoint("LEFT", head, "LEFT", math.floor(mid - both / 2 + 0.5), 0)
    J.tabMap:ClearAllPoints()
    J.tabMap:SetPoint("LEFT", J.tabOverview, "RIGHT", G, 0)
end

-- (the tale's head strip comes back by itself after the Full Book: while
-- the solo layout is shown, it stands down again)
TL.head:HookScript("OnShow", function(self)
    if TL.layout == "volume" and TL.headWhere ~= "full" and f:IsShown() then self:Hide() end
end)

-- ---------------------------------------------------------
-- The pills, at the top of the left page
-- ---------------------------------------------------------
local pillRow = TL.Part("volume", CreateFrame("Frame", nil, TL.pageL))
pillRow:SetPoint("TOPLEFT", TL.pageL, "TOPLEFT", 0, 0)
pillRow:SetSize(L.w, J.PILL.h)
pillRow:Hide()
J.pillRow = pillRow
J.pills = {}
-- (1.4, wave 3, package 3C: the same pill builder for the Adventures place,
-- J.MakePill(def, parent, onClick); the defaults are My Journey's own row)
-- (1.4 fix round 1: style = { pad, size } for a tighter row, the Adventures one)
local function MakePill(def, parent, onClick, style)
    local b = CreateFrame("Button", nil, parent or pillRow)
    b:SetHeight(J.PILL.h)
    b.pad = style and style.pad or J.PILL.pad
    b.size = style and style.size or J.PILL.size
    b.key = def.key
    b.fill = b:CreateTexture(nil, "BACKGROUND")
    b.fill:SetAllPoints()
    b.fill:SetTexture(UI.SOLID_TEX)
    b.edge = {}
    for k = 1, 4 do
        local t = b:CreateTexture(nil, "BORDER")
        t:SetTexture(UI.SOLID_TEX)
        b.edge[k] = t
    end
    b.edge[1]:SetPoint("TOPLEFT") b.edge[1]:SetPoint("TOPRIGHT") b.edge[1]:SetHeight(1)
    b.edge[2]:SetPoint("BOTTOMLEFT") b.edge[2]:SetPoint("BOTTOMRIGHT") b.edge[2]:SetHeight(1)
    b.edge[3]:SetPoint("TOPLEFT") b.edge[3]:SetPoint("BOTTOMLEFT") b.edge[3]:SetWidth(1)
    b.edge[4]:SetPoint("TOPRIGHT") b.edge[4]:SetPoint("BOTTOMRIGHT") b.edge[4]:SetWidth(1)
    b.text = Text(b, "title", b.size, "CENTER")
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.text:SetWordWrap(false)
    b.label = def.label
    function b.SetOn(on)
        b.on = on and true or false
        -- (ink-bordered paper: the chosen pill is the paper warmed, its edge darker)
        if on then b.fill:SetVertexColor(0.85, 0.71, 0.47, 0.45) else b.fill:SetVertexColor(0.96, 0.92, 0.83, 0.85) end
        for _, t in ipairs(b.edge) do t:SetVertexColor(TL.INK[1], TL.INK[2], TL.INK[3], on and 0.85 or 0.45) end
        TL.Font(b.text, "title", b.size)
        b.text:SetText("|cff" .. (on and TL.RED or TL.MUTED) .. b.label .. "|r")
        local tw = TL.Unbounded(b.text)
        if not (tw and tw > 0) then tw = b.size * 0.55 * #b.label end
        b:SetWidth(math.ceil(tw + 2 * b.pad))
    end
    b:SetScript("OnEnter", function(self) if not self.on then self.fill:SetVertexColor(0.90, 0.80, 0.62, 0.6) end end)
    b:SetScript("OnLeave", function(self) self.SetOn(self.on) end)
    b:SetScript("OnClick", function(self) if onClick then onClick(self.key, self) else J.SetPill(self.key) end end)
    b.SetOn(false)
    return b
end
J.MakePill = MakePill
for i, def in ipairs(J.PILLS) do J.pills[i] = MakePill(def) end
function J.LayPills()
    local x = 0
    for _, b in ipairs(J.pills) do
        b.SetOn(b.key == J.pill)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", pillRow, "TOPLEFT", x, 0)
        x = x + N(b:GetWidth()) + J.PILL.gap
    end
    J.pillsEnd = x - J.PILL.gap
end
-- (the header's links keep their second line clear of the pills)
function VD.PillsEnd()
    if not J.pillsEnd then J.LayPills() end
    return J.pillsEnd
end

-- ---------------------------------------------------------
-- The left page's other faces: All zones, Your Road, the prologue
-- ---------------------------------------------------------
local function Body(name)
    local p = TL.Part("volume", CreateFrame("Frame", nil, TL.pageL))
    p:SetPoint("TOPLEFT", TL.pageL, "TOPLEFT", 0, -VD.TOP)
    p:SetSize(L.w, L.h - VD.TOP)
    p:Hide()
    ns.WatchFrame(p, name)
    return p
end
J.allPage = Body("journey all zones")
-- (Your Road's page: UI_Road.lua builds into it)
J.roadHost = Body("journey road")

local prol = TL.Part("volume", CreateFrame("Frame", nil, TL.pageL))
prol:SetPoint("TOPLEFT", TL.pageL, "TOPLEFT", 0, -VD.TOP)
prol:SetSize(L.w, L.h - VD.TOP)
prol:Hide()
ns.WatchFrame(prol, "journey prologue")
J.prolPage = prol
prol.title = Text(prol, "title", 26)
prol.title:SetPoint("TOPLEFT", 0, -24)
prol.title:SetWidth(L.w)
prol.sub = Text(prol, "italic", 15)
prol.sub:SetPoint("TOPLEFT", 0, -62)
prol.sub:SetWidth(L.w)
prol.sub:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
prol.rule = prol:CreateTexture(nil, "ARTWORK")
prol.rule:SetTexture(UI.SOLID_TEX)
prol.rule:SetVertexColor(TL.INK[1], TL.INK[2], TL.INK[3], 0.25)
prol.rule:SetHeight(1)
prol.rule:SetPoint("TOPLEFT", prol, "TOPLEFT", 0, -90)
prol.rule:SetPoint("TOPRIGHT", prol, "TOPRIGHT", 0, -90)
prol.body = Text(prol, "body", 15)
prol.body:SetPoint("TOPLEFT", 0, -106)
prol.body:SetWidth(L.w - 20)
if prol.body.SetSpacing then prol.body:SetSpacing(6) end

-- the right page's quiet line, beside a page that is not a zone's
local note = TL.Part("volume", CreateFrame("Frame", nil, TL.pageR))
note:SetPoint("TOPLEFT", TL.pageR, "TOPLEFT", 0, 0)
note:SetSize(R.w, R.h)
note:Hide()
J.note = note
note.text = Text(note, "italic", 15, "CENTER")
note.text:SetPoint("TOP", note, "TOP", 0, -60)
note.text:SetWidth(R.w - 80)
note.text:SetTextColor(MUTED[1], MUTED[2], MUTED[3])

-- All zones: a scroll of zone names with their cards under them
do
    local A = J.allPage
    -- (Build 5) no game template: the warm ribbon bar (UI.WarmScroll) sits
    -- in the 24 units at the right, the wheel scrolls through it
    local sc = CreateFrame("ScrollFrame", nil, A)
    sc:SetPoint("TOPLEFT", A, "TOPLEFT", 0, -4)
    sc:SetPoint("BOTTOMRIGHT", A, "BOTTOMRIGHT", -24, 18)
    local body = CreateFrame("Frame", nil, sc)
    body:SetSize(L.w - 24, 10)
    sc:SetScrollChild(body)
    J.allScroll, J.allBody = sc, body
    -- (UI_WarmScroll.lua loads after this file: the bar is laid at the
    -- first draw of All zones, J.WarmAll; the wheel works before it)
    sc:EnableMouseWheel(true)
    sc:SetScript("OnMouseWheel", function(self, d)
        local range = math.max(0, N(body:GetHeight()) - N(self:GetHeight()))
        self:SetVerticalScroll(math.max(0, math.min(range, N(self:GetVerticalScroll()) - d * 40)))
    end)
    J.allBarKind = "wheel only"
    J.allW = L.w - 24
end
J.allHeads, J.allCards = {}, {}
local function AllHead(i)
    local h = J.allHeads[i]
    if not h then
        h = CreateFrame("Frame", nil, J.allBody)
        h:SetSize(J.allW, J.ALL_ROW.head)
        h.text = Text(h, "title", 18)
        h.text:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 6)
        h.text:SetWidth(J.allW - 30)
        h.text:SetWordWrap(false)
        h.seal = MakeSeal(h, 16)
        h.rule = h:CreateTexture(nil, "ARTWORK")
        h.rule:SetTexture(UI.SOLID_TEX)
        h.rule:SetVertexColor(TL.INK[1], TL.INK[2], TL.INK[3], 0.25)
        h.rule:SetHeight(1)
        h.rule:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 2)
        h.rule:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 2)
        J.allHeads[i] = h
    end
    h:ClearAllPoints()
    h:Show()
    return h
end
local function AllCard(i)
    local b = J.allCards[i]
    if not b then
        b = CreateFrame("Button", nil, J.allBody)
        b:SetWidth(J.allW)
        b.wash = b:CreateTexture(nil, "BACKGROUND")
        b.wash:SetAllPoints()
        b.wash:SetTexture(UI.SOLID_TEX)
        b.wash:SetVertexColor(VD.HOVER[1], VD.HOVER[2], VD.HOVER[3], VD.HOVER[4])
        b.wash:Hide()
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(24, 24)
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -6)
        b.title = Text(b, "title", 16)
        b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 36, -6)
        b.title:SetWidth(J.allW - 44)
        b.line = Text(b, "body", 15)
        b.line:SetWidth(J.allW - 44)
        b:SetScript("OnEnter", function(self) self.wash:Show() end)
        b:SetScript("OnLeave", function(self) self.wash:Hide() end)
        b:SetScript("OnClick", function(self) J.OpenCard(self.vol, self.card) end)
        J.allCards[i] = b
    end
    b:ClearAllPoints()
    b:Show()
    return b
end

-- a card of All zones opens in its own zone, chosen there
function J.OpenCard(vol, card)
    if not (vol and card and UI.OpenVolume) then return false end
    J.pillAfterOpen = J.pill
    local ok, shown = pcall(UI.OpenVolume, vol, card.id)
    J.pillAfterOpen = nil
    if not ok then ns.Debug("error", "all zones card: " .. tostring(shown)) return false end
    ns.Debug("ui", "all zones: a card opened in its own zone (" .. tostring(vol.id) .. ", card " .. tostring(VD.sel) .. ")")
    return shown and true or false
end

function J.DrawAll()
    local groups = {}
    for _, mode in ipairs({ "zone", "endgame" }) do
        local ok, list = pcall(ns.VolumeCardsAll, { mode = mode, withPreview = true })
        for _, g in ipairs(ok and list or {}) do groups[#groups + 1] = g end
    end
    -- (newest place first, the months at sixty among them by their time)
    table.sort(groups, function(a, b)
        local ta, tb = tonumber(a.vol.lastAt) or tonumber(a.vol.firstAt) or 0, tonumber(b.vol.lastAt) or tonumber(b.vol.firstAt) or 0
        if ta ~= tb then return ta > tb end
        return tostring(a.vol.id) > tostring(b.vol.id)
    end)
    local filter = J.Filter()
    local y, nh, nc = 0, 0, 0
    for _, g in ipairs(groups) do
        local keep = {}
        for _, card in ipairs(g.cards) do
            if not filter or filter(card) then keep[#keep + 1] = card end
        end
        if #keep > 0 then
            nh = nh + 1
            local h = AllHead(nh)
            h:SetPoint("TOPLEFT", J.allBody, "TOPLEFT", 0, -y)
            TL.Font(h.text, "title", 18)
            h.text:SetText("|cff" .. TL.RED .. tostring(g.title) .. "|r")
            h.seal:ClearAllPoints()
            h.seal:SetPoint("LEFT", h.text, "LEFT", math.min(TL.Unbounded(h.text), J.allW - 50) + 8, 0)
            h.seal:SetShown(g.vol.state == "bound")
            y = y + J.ALL_ROW.head + 4
            for _, card in ipairs(keep) do
                nc = nc + 1
                local b = AllCard(nc)
                b.vol, b.card = g.vol, card
                VP.SetTex(b.icon, (VP.Icon(card)), "all zones icon")
                TL.Font(b.title, "title", 16)
                b.title:SetText("|cff" .. (card.epilogue and TL.MUTED or TL.RED) .. tostring(card.title or "") .. "|r")
                TL.Font(b.line, "body", 15)
                b.line:SetText(tostring((card.lines or {})[1] or ""))
                local th = math.ceil(N(b.title:GetStringHeight(), 18))
                b.line:ClearAllPoints()
                b.line:SetPoint("TOPLEFT", b, "TOPLEFT", 36, -(6 + th + 3))
                local hgt = math.max(40, math.ceil(6 + th + 3 + N(b.line:GetStringHeight(), 18) + J.ALL_ROW.pad))
                b:SetHeight(hgt)
                b:SetPoint("TOPLEFT", J.allBody, "TOPLEFT", 0, -y)
                y = y + hgt + J.ALL_ROW.gap
            end
            y = y + 10
        end
    end
    for i = nh + 1, #J.allHeads do J.allHeads[i]:Hide() end
    for i = nc + 1, #J.allCards do J.allCards[i]:Hide() end
    J.allBody:SetHeight(math.max(10, y))
    J.allScroll:SetVerticalScroll(0)
    if not J.allBar and UI.WarmScroll then
        J.allBar = UI.WarmScroll(J.allScroll, { gap = 4, step = 40 })
        J.allBarKind = J.allBar and "warm ribbon" or "wheel only"
    end
    if J.allBar and J.allBar.Sync then J.allBar:Sync() end
    J.allSeen = { zones = nh, cards = nc }
    if nh == 0 then
        nh = 1
        local h = AllHead(1)
        h:SetPoint("TOPLEFT", J.allBody, "TOPLEFT", 0, 0)
        TL.Font(h.text, "italic", 15)
        h.text:SetText("|cff" .. TL.MUTED .. (filter and "No moment of this kind yet." or "Nothing is written yet.") .. "|r")
        h.seal:Hide()
    end
    return J.allSeen
end

-- ---------------------------------------------------------
-- The overview's one sentence about the journey (VD.JourneyLine, read by
-- UI_VolumeMargin.lua): how far up the road, the old scores settled, the
-- strangers met and the deep places told in books of their own, each only
-- when it is there, in words
-- ---------------------------------------------------------
function J.Facts(ov)
    local r, co = ov.roads or {}, ov.company or {}
    local settled = 0
    for _, g in ipairs(ov.grudges or {}) do if g.status == "settled" then settled = settled + 1 end end
    local seen, strangers = {}, 0
    for _, s in ipairs(co.strangers or {}) do
        if s.how ~= "pug" then
            local key = s.name or ("~" .. tostring(s.beatId))
            if not seen[key] then seen[key] = true strangers = strangers + 1 end
        end
    end
    return { steps = tonumber(r.levelsGained) or 0, scores = settled, strangers = strangers, deeps = #(ov.tales or {}) }
end
J.CLAUSES = { "steps", "scores", "strangers", "deeps" }
function VD.JourneyLine(ov)
    if not (ov and ov.head and ns.BankSay) then return nil end
    local facts = J.Facts(ov)
    local seed = "journey:" .. tostring(VD.vol and VD.vol.id or ov.head.place)
    local parts = {}
    for _, key in ipairs(J.CLAUSES) do
        local n = facts[key]
        if n > 0 then
            local one = n == 1
            local s = ns.BankSay("journey", key .. (one and ".one" or ".many"), { [key] = true, one = one or nil, many = (not one) or nil },
                { n = Number(n) }, seed .. ":" .. key)
            if s then parts[#parts + 1] = s end
        end
    end
    local place = tostring(ov.head.place or "")
    local inPlace = place:gsub("^The ", "the ")
    local who = (VD.IsGift() and VD.gift and VD.gift.from) or (ns.Me and ns.Me()) or ""
    local slots = { place = inPlace, Place = Cap(place), who = First(who) }
    local line
    if #parts > 0 then
        slots.list = #parts == 1 and parts[1] or (table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts])
        line = ns.BankSay("journey", "frame.some", { place = true, list = true }, slots, seed)
    else
        line = ns.BankSay("journey", "frame.none", { place = true, none = true }, slots, seed)
    end
    J.lineFacts = facts
    return line and Cap(line) or nil
end

-- ---------------------------------------------------------
-- Which faces show (the layout shows every part: this puts away those the
-- view does not use, each time the pages are drawn)
-- ---------------------------------------------------------
function J.HasMap()
    if J.view ~= "zone" or not VD.ov then return false end
    local has = JM.Has(VD.ov)
    return has
end

function J.Apply()
    if TL.layout ~= "volume" then return end
    local zone = J.view == "zone" and VD.vol ~= nil
    local road = J.pill == "road"
    TL.head:Hide()
    head:Show()
    J.LayPicker()
    -- the links belong to an open book
    if not zone then for _, l in ipairs(VD.HEAD_LINKS) do l:Hide() end end
    local hasMap = zone and J.HasMap()
    if not hasMap and J.right == "map" then J.right = "overview" end
    J.tabOverview:SetShown(zone)
    if zone then J.LayTabs(hasMap) else J.tabMap:Hide() end
    -- the left page
    pillRow:Show()
    J.LayPills()
    VD.left:SetShown(zone and not road)
    J.roadHost:SetShown(road)
    J.allPage:SetShown(J.view == "all" and not road)
    prol:SetShown((J.view == "prologue" or J.view == "quiet") and not road)
    if road and UI.road and UI.road.Fill then pcall(UI.road.Fill) end
    -- the right page
    local mapNow = zone and hasMap and VD.sel == nil and J.right == "map"
    VD.rightPage:SetShown(zone and not mapNow)
    JM.page:SetShown(mapNow)
    if mapNow then JM.Draw() end
    note:SetShown(not zone)
    if not zone then
        local key = J.view == "all" and "all" or (J.view == "prologue" and "beside.prologue" or nil)
        local facts = key == "all" and { all = true } or { prologue = true }
        local words = key and ns.BankSay and ns.BankSay("journey", key, facts, {}, "journey:" .. J.view) or ""
        TL.Font(note.text, "italic", 15)
        note.text:SetText(words)
    end
    J.Seen()
end

-- ---------------------------------------------------------
-- Changing what shows
-- ---------------------------------------------------------
function J.SetPill(key)
    local was = J.pill
    J.pill = key
    if J.view == "zone" and VD.vol then
        VD.only = J.Filter()
        if VD.sel and VD.cards[VD.sel] and VD.only and not VD.only(VD.cards[VD.sel]) then
            VD.sel = nil
            if VD.DrawRight then VD.DrawRight(true) end
        end
        if key ~= "road" then
            VD.ScrollTo(0)
            VD.LayCards()
        end
    elseif J.view == "all" and key ~= "road" then
        J.DrawAll()
    end
    J.Apply()
    if was ~= key and ns.FX and ns.FX.Sound then ns.FX.Sound("page_turn") end
    ns.Debug("ui", string.format("journey pill %s: %s cards shown", key, tostring(J.view == "all" and (J.allSeen and J.allSeen.cards) or VD.cardsShown)))
    return true
end

function J.ShowRight(which)
    J.right = which == "map" and "map" or "overview"
    if VD.sel then VD.Choose(nil) else J.Apply() end
    return J.right
end

-- the host on the book with no zone's book in it ("all", "prologue", "quiet")
function J.ShowHost(view)
    if UI.HideTooltip then UI.HideTooltip() end
    if f:IsShown() and TL.layout ~= "volume" then TL.Fire("closed") end
    if VD.Closed then VD.Closed() end
    if VD.HideAsk then VD.HideAsk() end
    TL.id, TL.tale, TL.st = nil, nil, nil
    TL.multiNote, TL.playing = false, false
    VD.vol, VD.cards, VD.sel, VD.ov, VD.head, VD.only = nil, {}, nil, nil, nil, nil
    J.view = view
    TL.Refont()
    TL.Present()
    TL.SetLayout("volume")
    TL.LayTabs()
    J.Apply()
    return view
end

function J.ShowAll()
    if J.pill ~= "road" then J.pill = "all" end
    J.ShowHost("all")
    J.DrawAll()
    J.Apply()
    if ns.SelfCheckSeen then ns.SelfCheckSeen("journey view", "all zones") end
    return true
end

-- the prologue (or, with none, the one quiet line) on the left page
function J.ShowPrologue(p)
    J.ShowHost(p and "prologue" or "quiet")
    TL.Font(prol.title, "title", 26)
    TL.Font(prol.sub, "italic", 15)
    TL.Font(prol.body, "body", 15)
    if p then
        local fa = p.facts or {}
        prol.title:SetText("|cff" .. TL.RED .. "Prologue|r")
        prol.sub:SetText(fa.name and First(fa.name) or "")
        prol.body:SetText(table.concat(p.lines or {}, "\n\n"))
        prol.rule:Show()
    else
        prol.title:SetText("|cff" .. TL.RED .. "My Journey|r")
        prol.sub:SetText("")
        prol.body:SetText(ns.BankSay and ns.BankSay("journey", "quiet", { quiet = true }, {}, "journey:quiet") or "")
        prol.rule:Hide()
    end
    J.Apply()
    return true
end

-- The rail tab's door: the zone you stand in, else the prologue, else the
-- quiet line. Returns "volume", "prologue" or "quiet".
-- (Build 5) Which page the right side opens on is decided BEFORE anything
-- is drawn (VD.Opening reads J.openRight ahead of TL.Present): the Zone Map
-- when the zone has a map with pins on it, else the overview. A zone or a
-- page the player picked by hand is kept for the session, as long as they
-- still stand where they picked it.
function J.PinsOf(vol)
    if not (vol and VD.OverviewOf) then return false, 0 end
    local ok, ov = pcall(VD.OverviewOf, vol)
    if not (ok and type(ov) == "table") then return false, 0 end
    local has, mapId = JM.Has(ov)
    if not has then return false, 0 end
    local n = 0
    for _, pin in ipairs(ov.pins or {}) do
        local on = pin.mapId == nil or tonumber(pin.mapId) == tonumber(mapId)
        if on and tonumber(pin.x) and tonumber(pin.y) then n = n + 1 end
    end
    return true, n
end
function J.RightFor(vol)
    local hand = J.hand
    if hand and vol and hand.vol == vol.id and hand.right then return hand.right, "kept from a hand pick" end
    local has, pins = J.PinsOf(vol)
    if has and pins > 0 then return "map", pins .. " pins" end
    return "overview", has and "a map with no pins" or "no map"
end
-- the volume to open: the hand-picked one while the player still stands
-- in the zone they picked it from, else the zone they stand in
function J.OpenTarget()
    local cur = ns.ActiveVolume and ns.ActiveVolume() or nil
    local hand = J.hand
    if hand and cur and hand.at == cur.id and hand.vol ~= cur.id and ns.VolumeOf then
        local v = ns.VolumeOf(hand.vol)
        if type(v) == "table" and not v.deleted then return v, "hand" end
    end
    return cur, "current"
end
function J.HandPick(vol, right)
    local cur = ns.ActiveVolume and ns.ActiveVolume() or nil
    if not (vol and cur) then return end
    J.hand = J.hand or {}
    if J.hand.vol ~= vol.id then J.hand.right = nil end
    J.hand.vol, J.hand.at = vol.id, cur.id
    if right then J.hand.right = right end
end

function J.Open()
    J.onCurrent = false
    local ok, shown, why = false, false, nil
    local blocked = (ns.Dormant and ns.Dormant()) or ns.Get("soloVolumes") == false
    local vol, from = nil, nil
    if not blocked then vol, from = J.OpenTarget() end
    if vol then
        local right, reason = J.RightFor(vol)
        J.openRight, J.openDecided = right, nil
        J.openFrom, J.openReason = from, reason
    end
    if from == "hand" and UI.OpenVolumeOf then
        ok, shown = pcall(UI.OpenVolumeOf, vol)
        if not ok then why = shown shown = false end
    elseif UI.OpenCurrentVolume then
        -- (the zone you stand in: the same door as before, its right page
        -- now chosen ahead)
        ok, shown, why = pcall(UI.OpenCurrentVolume)
    end
    J.openRight = nil
    if ok and shown then
        J.onCurrent = from ~= "hand"
        J.NoteStranger("opened")
        if vol then J.NoteOpened() end
        return "volume"
    end
    local p
    if ns.Dormant and ns.Dormant() then p = nil
    elseif ns.Prologue then
        local okP, res = pcall(ns.Prologue)
        p = okP and res or nil
    end
    J.ShowPrologue(p)
    local facts = {}
    for _, k in ipairs({ "name", "race", "class", "level", "zone", "quests", "deaths", "kills" }) do
        if p and p.facts and p.facts[k] ~= nil then facts[#facts + 1] = k end
    end
    local line = p and ("shown, " .. #(p.lines or {}) .. " lines, facts " .. table.concat(facts, " ")) or ("not shown (" .. tostring(ok and why or "no door") .. ")")
    J.prologueSeen = line
    ns.Debug("ui", "journey prologue: " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("stranger:2_prologue", line) end
    return p and "prologue" or "quiet"
end

-- ---------------------------------------------------------
-- The solo pages tell the host what they open and draw
-- ---------------------------------------------------------
function VD.Opening(vol, again)
    J.view = "zone"
    if not again then
        local keep = J.pillAfterOpen
        J.pill = (keep and keep ~= "road") and keep or "all"
        J.right = "overview"
    end
    -- (Build 5) the door's choice, made before the pages are shown
    if J.openRight then
        J.right = J.openRight
        J.openDecided = "yes"
    end
    VD.only = J.Filter()
end
function VD.AfterDraw()
    if J.view ~= "zone" then J.view = "zone" end
    J.Apply()
end
-- choosing a card (or putting it down) lays the right page's face again
local choose = VD.Choose
function VD.Choose(i)
    local r = choose(i)
    if TL.layout == "volume" then J.Apply() end
    if VD.sel then J.NoteStranger("moment") end
    return r
end

-- ---------------------------------------------------------
-- What the game really drew (self-check)
-- ---------------------------------------------------------
function J.NoteStranger(why)
    if J.view ~= "zone" then return end
    local m = VD.mapSeen or {}
    local hasMap = J.HasMap()
    local px = "no map"
    if hasMap then
        if not m.map then JM.Draw() m = VD.mapSeen or {} end
        local _, p = JM.Seen()
        px = p
    end
    local col = VD.factsW and (VD.factsW >= R.w - 0.5 and "one column" or ("two columns (" .. math.floor(VD.factsW) .. ")")) or "no moment opened yet"
    local line = string.format("%s: on the current zone %s, map %s, %d pins, %d labels, moment page %s",
        tostring(why), tostring(J.onCurrent and true or false), px, m.pins or 0, m.labels or 0, col)
    J.strangerSeen = line
    ns.Debug("ui", "journey stranger 4: " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("stranger:4_map_moment", line) end
end

-- (Build 5) the opening, as the game drew it: the zone, the right page's
-- face, whether that face was the one chosen before the pages were shown,
-- and the last moment page's picture space (UI_VolumeMoment.lua)
function J.OpenedLine()
    local face = JM.page:IsShown() and "map" or "overview"
    local decided = (J.openDecided == "yes" and face == J.right) and "yes" or "no"
    local m = VD.momentFit or {}
    return string.format("opened on %s (%s, %s), right page %s, decided before show %s, picture space %s, empty under text %s",
        tostring(VD.head and VD.head.place or "?"), tostring(J.openFrom or "?"), tostring(J.openReason or "?"), face, decided,
        tostring(m.space or "no moment yet"), m.emptyPct and (m.emptyPct .. "%") or "-"), decided
end
function J.NoteOpened()
    local line, decided = J.OpenedLine()
    J.openedLine = line
    ns.Debug("ui", "my journey: " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("my journey", line) end
    if decided ~= "yes" and TL.Loud then TL.Loud("My Journey opened on one page and then drew another (" .. line .. ")") end
    J.openDecided = nil
    return line
end

function J.Seen()
    local e = J.entryCounts or {}
    local mapState = JM.page:IsShown() and "zone map" or (VD.rightPage:IsShown() and (VD.sel and "moment" or "overview") or "note")
    local line = string.format("view %s, picker %s %q (%d zones, %d months%s), pill %s, right %s, header links end at %d of %d, pills end at %d%s",
        tostring(J.view), tostring(picker and picker.kind or "not made"), tostring(J.pickerLabel), e.zones or 0, e.months or 0,
        ((e.zones or 0) + (e.months or 0)) > 0 and ", All zones" or "", tostring(J.pill), mapState,
        math.floor(N(VD.linksEnd) + 0.5), L.w, math.floor(N(J.pillsEnd) + 0.5),
        (VD.linksRow2 or 0) > 0 and string.format(", %d link(s) on a second line from %d", VD.linksRow2, math.floor(N(VD.linksRow2From) + 0.5))
            or (VD.linksShort and ", the new count left out to fit" or ""))
    if line ~= J.seenLine then
        J.seenLine = line
        ns.Debug("ui", "journey: " .. line .. string.format("; header %s, picker shown %s, seal %s",
            TL.ScreenRect and TL.ScreenRect(head) or "?", tostring(picker and picker:IsShown() or false), tostring(J.pickerSeal:IsShown())))
    end
    if ns.SelfCheckNote then ns.SelfCheckNote("journey", line) end
    return line
end

-- ---------------------------------------------------------
-- (1.4 fix round 1, package F2) My Journey once showed an empty open book
-- in the game while every piece said "drawn". The door now makes sure the
-- way up from both pages to the window is really seen (shown, alpha over
-- 0, the tale's frame over the book's paper) and says what it mended; and
-- half a second after it opened, "journey shown" says what the game really
-- shows on both pages, with "EMPTY" when nothing is.
-- ---------------------------------------------------------
local PP = UI.pageProof
local SP = UI.spread

local function Up(page)
    local list, fr, n = {}, page, 0
    while fr and n < 20 do
        list[#list + 1] = fr
        if fr == UI.frame then break end
        local ok, p = pcall(fr.GetParent, fr)
        if not ok or type(p) ~= "table" or not p.IsShown then break end
        fr, n = p, n + 1
    end
    return list
end

-- mends what stands between the pages and the reader; returns the list of
-- what it mended (empty when all was well)
function J.Ensure()
    local mended = {}
    if not (SP and SP.OpenKey and SP.OpenKey() == "tale" and f:IsShown()) then return mended end
    for _, page in ipairs({ TL.pageL, TL.pageR }) do
        for _, fr in ipairs(Up(page)) do
            if not fr:IsShown() and not (page == TL.pageR and TL.drawerOpen) then
                fr:Show()
                mended[#mended + 1] = PP.Name(fr) .. " was hidden"
            end
            local ok, a = pcall(fr.GetAlpha, fr)
            if ok and tonumber(a) and tonumber(a) < 0.05 then
                fr:SetAlpha(1)
                mended[#mended + 1] = PP.Name(fr) .. " was at alpha 0"
            end
        end
    end
    -- the tale's frame stands over the book's paper (the canvas holds it)
    local paper = SP.canvas and PP.Level(SP.canvas) or 0
    if TL.host and PP.Level(TL.host) <= paper then
        pcall(TL.host.SetFrameLevel, TL.host, paper + 2)
        mended[#mended + 1] = "the tale's host was under the paper"
    end
    if PP.Level(f) <= paper then
        pcall(f.SetFrameLevel, f, paper + 3)
        mended[#mended + 1] = "the tale was under the paper"
    end
    for _, m in ipairs(mended) do ns.Debug("ui", "journey mended: " .. m) end
    J.mended = mended
    return mended
end

local function Visible(fr) return fr and fr.IsVisible and fr:IsVisible() and true or false end

-- what the game really shows on both pages, after My Journey opened
function J.Shown(case)
    local host = TL.host or f
    local paper = SP.canvas and PP.Level(SP.canvas) or 0
    local left, right = PP.Count(TL.pageL), PP.Count(TL.pageR)
    local links = 0
    for _, l in ipairs(VD.HEAD_LINKS or {}) do if Visible(l) then links = links + 1 end end
    local cards = VD.body and Visible(VD.body) and PP.Count(VD.body) or 0
    local pins = Visible(JM.page) and ((VD.mapSeen or {}).pins or 0) or 0
    local why = PP.Chain(TL.pageL, UI.frame) or PP.Chain(TL.pageR, UI.frame)
    if not why and PP.Level(f) <= paper then why = "the tale under the book's paper" end
    if not why and left == 0 then why = "nothing readable on the left page" end
    if not why and right == 0 then why = "nothing readable on the right page" end
    local empty = (left + right) == 0
    local line = string.format("%s%s, host %s visible %s, left page %s %s level %d, right page %s %s level %d, paper level %d, "
        .. "%d readable left, %d right, %d card pieces, %d pins, %d header links, picker %s, first reason %s%s",
        empty and "EMPTY: " or "", tostring(case or J.view), PP.Name(host), tostring(Visible(host)),
        tostring(Visible(TL.pageL)), PP.Px(TL.pageL), PP.Level(TL.pageL), tostring(Visible(TL.pageR)), PP.Px(TL.pageR),
        PP.Level(TL.pageR), paper, left, right, cards, pins, links, tostring(Visible(picker)), tostring(why or "none"),
        (J.mended and #J.mended > 0) and (", mended: " .. table.concat(J.mended, "; ")) or "")
    J.shownLine = line
    J.shownCounts = { left = left, right = right, empty = empty }
    ns.Debug("ui", "journey shown: " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("journey shown", line) end
    return line, left, right
end

-- the door, wrapped: mends and then proves, half a second later
do
    local open = J.Open
    function J.Open(...)
        local what = open(...)
        J.Ensure()
        if ns.SelfCheckSeen then ns.SelfCheckSeen("place shown", "journey") end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.5, function() if f:IsShown() and TL.layout == "volume" then J.Ensure() J.Shown(what) end end)
        else
            J.Shown(what)
        end
        return what
    end
end
