local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The solo book on the tale desk (1.4, Solo Living Volumes, milestone 4,
-- package P; the approved mockup Retold-1.4/mockups/volume-spread). A third
-- layout of the tale desk (UI_TaleDesk.lua: "folio", "note", "volume"): the
-- same desk, folio, tabs, close button and Escape, with its own two pages.
--   UI_VolumePicture.lua  the pictures: banner, zone maps, a moment's ladder
--   UI_VolumeDesk.lua     this file: opening, the left page (banner, title,
--                         binding, the moment cards), the doors
--   UI_VolumeMargin.lua   the right page: the overview, or one moment
-- Data only through ns.VolumeCards / VolumeOverview / VolumeMoment /
-- VolumeBookFresh / VolumeMomentsSince, ns.Art, ns.FX, ns.BindVolume /
-- ns.ReopenVolume and ns.VolumeSealSeen / VolumeSealDown. Drawn again on
-- "volumeChanged" only while it is shown. Nothing here is saved.
-- 1.4 rulings (package P2): beyond seven cards the visits before the newest
-- fold into one line each that opens on a click (Q4); the list scrolls from
-- one card's top to the next and a card the page's foot would cut is left
-- out of sight until it is scrolled to, so no line is ever cut in half; a
-- card's icon comes from the art registry's icon keys, and a card with
-- typed lines shows its one-line preview.
-- The doors (milestone 5 wires the buttons and commands to them):
--   UI.OpenVolume(volOrId, cardId) -> true when shown
--   UI.OpenActiveVolume()          -> the volume of ns.ActiveVolume(), or false
--   UI.VolumeShown()
-- =========================================================
local VD = {}
UI.volume = VD
local VP = UI.volumePicture
local N, Text, Tex = TL.N, TL.Text, TL.Tex
local f = TL.frame

-- (1.4, wave 2, package 2E) The left page is the book's own left page body
-- (TL.pageL, UI_TaleDesk.lua: 512 wide, from y 86 of the open book); every
-- place below is measured from it, never from a number of this file's own.
-- (package 2F) The header band above it (y 52 to 80) is the My Journey
-- host's: the zone picker (UI_Journey.lua) and this file's quiet ink links
-- (VD.header). The pills lie at the top of the page body (VD.TOP units),
-- so the page's own pieces start under them.
VD.LEFT = TL.pageL.rect
VD.TOP = 34
-- the banner takes the page's whole width, the plate's middle band at the
-- plate's own size (a 512 x 256 plate: its middle 125 rows, 512 x 125)
VD.BANNER_H = math.floor(VD.LEFT.w * VP.BANNER_ROWS / VP.PLATE.w + 0.5)
-- (2F: the links moved up to the header, so the list starts where their row was)
VD.TITLE_Y, VD.SUB_Y, VD.LIST_Y = VD.BANNER_H + 6, VD.BANNER_H + 40, VD.BANNER_H + 66
VD.SEAL = { size = 64 }
VD.SEAL.x, VD.SEAL.y = VD.LEFT.w - VD.SEAL.size - 10, VD.BANNER_H - 12
-- the card list: from the page's left edge less the ribbon's room, its
-- scrollbar at the page's right edge; a card as wide as the page less 20
VD.LIST = { left = -26, cardX = 20, textX = 46, icon = 30, glow = 58, minH = 40, gap = 2 }
VD.LIST.cardW = VD.LEFT.w - 20
VD.LIST.w = VD.LEFT.w - VD.LIST.left - 20
VD.LIST.h = VD.LEFT.h - VD.TOP - VD.LIST_Y
VD.HOVER = { 0.85, 0.71, 0.47, 0.12 }
-- more cards than this and the older visits fold (Q4)
VD.FOLD_AT = 7
VD.FOLD_H = 30
VD.NUM = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten" }
VD.ORD = { "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth" }
function VD.Num(n) n = tonumber(n) or 0 return VD.NUM[n] or tostring(n) end
local function Cap(s) s = tostring(s or "") return (s:gsub("^%l", string.upper)) end
local function Low(s) s = tostring(s or "") return (s:gsub("^%u", string.lower)) end
VD.Cap, VD.Low = Cap, Low

-- ---------------------------------------------------------
-- The left page
-- ---------------------------------------------------------
local L = VD.LEFT
local lp = TL.Part("volume", CreateFrame("Frame", nil, TL.pageL))
lp:SetPoint("TOPLEFT", TL.pageL, "TOPLEFT", 0, -VD.TOP)
lp:SetSize(L.w, L.h - VD.TOP)
lp:Hide()
VD.left = lp
ns.WatchFrame(lp, "volume left page")

local banner = CreateFrame("Frame", nil, lp)
banner:SetPoint("TOPLEFT", 0, 0)
banner:SetSize(L.w, VD.BANNER_H)
banner.tex = banner:CreateTexture(nil, "BACKGROUND", nil, 2)
banner.tex:SetAllPoints(banner)
VD.banner = banner

local title = Text(lp, "title", 26)
title:SetPoint("TOPLEFT", 0, -VD.TITLE_Y)
title:SetWidth(VD.SEAL.x - 6)
title:SetWordWrap(false)
VD.title = title
local sub = Text(lp, "italic", 15)
sub:SetPoint("TOPLEFT", 0, -VD.SUB_Y)
sub:SetWidth(L.w)
sub:SetTextColor(0.42, 0.32, 0.21)
VD.sub = sub

-- the seal of a bound book, beside its title
local sealHost = CreateFrame("Frame", nil, lp)
sealHost:SetSize(VD.SEAL.size, VD.SEAL.size)
sealHost:SetPoint("TOPLEFT", VD.SEAL.x, -VD.SEAL.y)
sealHost:SetFrameLevel(lp:GetFrameLevel() + 6)
VD.sealHost = sealHost

-- ---------------------------------------------------------
-- The header (package 2F): on the cream paper at y 52 to 80, from the left
-- page's edge. The picker (UI_Journey.lua) stands at its left; these quiet
-- ink links follow it, never brass buttons, and the AI is named in none:
-- "Tell it richer", "Share", and "Reopen" only on a sealed zone.
-- (Build 5: no "Read it through". Full books are for dungeons and group
-- adventures; a My Journey volume never opens chapter pages.)
-- ---------------------------------------------------------
local head = TL.Part("volume", CreateFrame("Frame", nil, f))
head:SetPoint("TOPLEFT", f, "TOPLEFT", TL.LEFT.x, -TL.HEADSTRIP.y)
head:SetSize(TL.HEAD_W, TL.HEADSTRIP.h)
pcall(head.SetFrameLevel, head, (f:GetFrameLevel() or 0) + 20)
head:Hide()
VD.header = head
-- where the links start (the picker's room; UI_Journey sets it)
VD.HEAD_X = 0
local function HeadLink(label, onClick)
    local l = TL.WordLink(head, 150, TL.HEADSTRIP.h - 4, label, onClick)
    l.text:ClearAllPoints()
    l.text:SetPoint("LEFT", 2, 0)
    l.text:SetJustifyH("LEFT")
    return l
end
local richLink = HeadLink("Tell it richer", function() if VD.TellRicher then VD.TellRicher() end end)
VD.richLink = richLink
local shareLink = HeadLink("Share", function() if VD.AskShare then VD.AskShare() end end)
VD.shareLink = shareLink
local reopenLink = HeadLink("Reopen", function() VD.Ask() end)
VD.reopenLink = reopenLink
VD.HEAD_LINKS = { richLink, shareLink, reopenLink }
VD.LINK_GAP = 12
-- lays the links one after another after the picker, each as wide as its
-- words, all on the left page's paper. (1.4 fix round 1) When they would
-- run past the page, the links that do not fit drop to a second line, at
-- the right end of the pill row under the header (VD.ROW2_Y below the
-- header's middle); only when that line would touch the pills is the
-- "(three new)" of Tell it richer left out instead.
VD.ROW2_Y = -32
VD.ROW2_GAP = 10
function VD.LayLinks()
    local room = VD.LEFT.w - VD.HEAD_X
    local function Lay(wrap)
        local x, row2 = VD.HEAD_X, {}
        for _, l in ipairs(VD.HEAD_LINKS) do
            if l:IsShown() then
                l:SetWidth(math.ceil(TL.Unbounded(l.text) + 8))
                local w = N(l:GetWidth())
                l:ClearAllPoints()
                if wrap and (#row2 > 0 or x + w > VD.LEFT.w + 0.5) and x > VD.HEAD_X then
                    row2[#row2 + 1] = l
                else
                    l:SetPoint("LEFT", head, "LEFT", x, 0)
                    x = x + w + VD.LINK_GAP
                end
            end
        end
        -- the second line, from the page's right edge leftwards
        local rx = VD.LEFT.w
        for i = #row2, 1, -1 do
            local l = row2[i]
            rx = rx - N(l:GetWidth())
            l:SetPoint("LEFT", head, "LEFT", rx, VD.ROW2_Y)
            rx = rx - VD.LINK_GAP
        end
        return x - VD.LINK_GAP, #row2, rx + VD.LINK_GAP
    end
    VD.linksShort, VD.linksRow2, VD.linksRow2From = nil, 0, nil
    local ends, n2, from = Lay(false)
    if ends > VD.LEFT.w + 0.5 then
        ends, n2, from = Lay(true)
        -- (the pills end where the host laid them: the second line keeps clear)
        local pills = tonumber(VD.PillsEnd and VD.PillsEnd()) or 0
        if n2 > 0 and from < pills + VD.ROW2_GAP and (VD.momentsSince or 0) > 0 then
            richLink.SetLabel("Tell it richer")
            VD.linksShort = true
            ends, n2, from = Lay(false)
            if ends > VD.LEFT.w + 0.5 then ends, n2, from = Lay(true) end
        end
        VD.linksRow2 = n2
        VD.linksRow2From = n2 > 0 and from or nil
    end
    VD.linksEnd = ends
    VD.linksFit = ends <= VD.LEFT.w + 0.5
    return ends, room
end

-- ---------------------------------------------------------
-- The cards on their scroll
-- ---------------------------------------------------------
local LI = VD.LIST
local scroll = CreateFrame("ScrollFrame", nil, lp)
scroll:SetPoint("TOPLEFT", lp, "TOPLEFT", LI.left, -VD.LIST_Y)
scroll:SetSize(LI.w, LI.h)
local body = CreateFrame("Frame", nil, scroll)
body:SetSize(LI.w, 10)
scroll:SetScrollChild(body)
VD.scroll, VD.body = scroll, body

-- the tale's scrollbar: the red ribbon, brass caps, the bead
local rib = CreateFrame("Frame", nil, lp)
rib:SetPoint("TOPRIGHT", lp, "TOPRIGHT", -1, -(VD.LIST_Y + 18))
rib:SetPoint("BOTTOMRIGHT", lp, "BOTTOMRIGHT", -1, 18)
rib:SetWidth(14)
Tex(rib, "scrollbar-ribbon.png"):SetAllPoints()
local capUp = Tex(rib, "scrollbar-cap-up.png", "OVERLAY")
capUp:SetSize(18, 21)
capUp:SetPoint("BOTTOM", rib, "TOP", 0, -6)
local capDown = Tex(rib, "scrollbar-cap-down.png", "OVERLAY")
capDown:SetSize(18, 21)
capDown:SetPoint("TOP", rib, "BOTTOM", 0, 6)
local bead = CreateFrame("Button", nil, rib)
bead:SetSize(18, 24)
Tex(bead, "scrollbar-bead.png", "OVERLAY"):SetAllPoints()
VD.rib, VD.bead = rib, bead

function VD.Range() return math.max(0, N(body:GetHeight()) - N(scroll:GetHeight())) end
function VD.PlaceBead()
    local range = VD.Range()
    rib:SetShown(range > 2)
    local h = N(rib:GetHeight()) - 24
    local v = range > 0 and math.min(1, N(scroll:GetVerticalScroll()) / range) or 0
    bead:ClearAllPoints()
    bead:SetPoint("TOP", rib, "TOP", 0, -v * h)
end

-- (Q4, the clipped lines) the list stops only at the top of a card, a
-- heading or a folded visit, so the page's top edge never cuts a line; a
-- piece the page's foot would cut waits out of sight until it is in view.
-- VD.items: { frame, top, bottom } of everything laid, in order.
VD.items = {}
function VD.Stop(y)
    y = math.max(0, math.min(VD.Range(), N(y)))
    local best = 0
    for _, it in ipairs(VD.items) do
        if it.top <= y + 0.5 and it.top > best then best = it.top end
    end
    return math.min(best, VD.Range())
end
function VD.Cut()
    local at, vh = N(scroll:GetVerticalScroll()), N(scroll:GetHeight())
    local cut = 0
    for _, it in ipairs(VD.items) do
        local out = it.bottom > at + vh + 0.5 and it.top > at + 0.5
        it.frame:SetAlpha(out and 0 or 1)
        if it.frame.EnableMouse then it.frame:EnableMouse(not out) end
        if out then cut = cut + 1 end
    end
    VD.cutAtFoot = cut
    return cut
end
function VD.ScrollTo(y)
    scroll:SetVerticalScroll(VD.Stop(y))
    VD.PlaceBead()
    VD.Cut()
end
-- the wheel goes one piece up or down
function VD.Step(d)
    local at = N(scroll:GetVerticalScroll())
    local to
    if d > 0 then
        for _, it in ipairs(VD.items) do if it.top < at - 0.5 then to = it.top end end
        to = to or 0
    else
        for _, it in ipairs(VD.items) do
            if it.top > at + 0.5 then to = it.top break end
        end
        to = math.min(to or VD.Range(), VD.Range())
    end
    VD.ScrollTo(to)
end
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(_, d)
    TL.LeavePerson()
    VD.Step(d)
end)
-- the bead is dragged along the ribbon (its own clock runs only while held)
local function BeadDrag()
    if not (GetCursorPosition and rib:GetTop()) then return end
    local _, y = GetCursorPosition()
    local s = rib:GetEffectiveScale() or 1
    local top, h = N(rib:GetTop()), N(rib:GetHeight()) - 24
    if h <= 0 then return end
    local v = math.max(0, math.min(1, (top - y / s - 12) / h))
    VD.ScrollTo(v * VD.Range())
end
bead:SetScript("OnMouseDown", function(self) self:SetScript("OnUpdate", BeadDrag) end)
bead:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
bead:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)

-- a heading between visits ("~ The second visit ~", "~ Later on ~")
-- (an older visit's heading, while folding is on, folds it again)
local heads = {}
local function Heading(i)
    local h = heads[i]
    if not h then
        h = CreateFrame("Button", nil, body)
        h:SetSize(LI.cardW, 30)
        h.text = Text(h, "title", 13, "CENTER")
        h.text:SetPoint("TOP", 0, -10)
        h.text:SetWidth(LI.cardW)
        h:SetScript("OnClick", function(self) if self.visit then VD.Fold(self.visit, true) end end)
        h:SetScript("OnEnter", function(self) if self.visit and SetCursor then pcall(SetCursor, "POINT_CURSOR") end end)
        h:SetScript("OnLeave", function() if ResetCursor then pcall(ResetCursor) end end)
        heads[i] = h
    end
    h:ClearAllPoints()
    h.visit = nil
    h:Show()
    return h
end

-- a folded visit: one line ("The first visit: four moments, levels 20 to
-- 22") that opens on a click
local folds = {}
local function FoldRow(i)
    local r = folds[i]
    if not r then
        r = CreateFrame("Button", nil, body)
        r:SetSize(LI.cardW, VD.FOLD_H)
        r.wash = r:CreateTexture(nil, "BACKGROUND")
        r.wash:SetAllPoints(r)
        r.wash:SetTexture(UI.SOLID_TEX)
        r.wash:SetVertexColor(VD.HOVER[1], VD.HOVER[2], VD.HOVER[3], VD.HOVER[4])
        r.wash:Hide()
        r.rule = r:CreateTexture(nil, "ARTWORK")
        r.rule:SetTexture(UI.SOLID_TEX)
        r.rule:SetVertexColor(TL.INK[1], TL.INK[2], TL.INK[3], 0.18)
        r.rule:SetHeight(1)
        r.rule:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 6, 2)
        r.rule:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -6, 2)
        r.text = Text(r, "italic", 15)
        r.text:SetPoint("LEFT", r, "LEFT", LI.textX, 0)
        r.text:SetWidth(LI.cardW - LI.textX - 8)
        r.text:SetWordWrap(false)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(20, 20)
        r.icon:SetPoint("LEFT", r, "LEFT", 11, 0)
        r.icon:SetTexture(TL.ART .. "ink-time.png")
        r.icon:SetVertexColor(1, 1, 1, 0.75)
        r:SetScript("OnEnter", function(self) self.wash:Show() end)
        r:SetScript("OnLeave", function(self) self.wash:Hide() end)
        r:SetScript("OnClick", function(self) VD.HideAsk() VD.Fold(self.visit, false) end)
        folds[i] = r
    end
    r:ClearAllPoints()
    r:Show()
    return r
end

local cards = {}
local function NewCard()
    local b = CreateFrame("Button", nil, body)
    b:SetWidth(LI.cardW)
    b.wash = b:CreateTexture(nil, "BACKGROUND", nil, 0)
    b.wash:SetAllPoints(b)
    b.wash:SetTexture(UI.SOLID_TEX)
    b.wash:SetVertexColor(VD.HOVER[1], VD.HOVER[2], VD.HOVER[3], VD.HOVER[4])
    b.wash:Hide()
    b.chosen = Tex(b, "scene-wash.png", "BACKGROUND", 1)
    b.chosen:SetAllPoints(b)
    b.chosen:SetAlpha(0.85)
    b.chosen:Hide()
    -- the crimson ribbon hanging in the margin (a piece of the scrollbar's)
    b.ribbon = Tex(b, "scrollbar-ribbon.png", "OVERLAY")
    b.ribbon:SetSize(12, 48)
    b.ribbon:SetPoint("TOPLEFT", b, "TOPLEFT", -17, 2)
    b.ribbon:SetTexCoord(0, 1, 0, 0.6)
    b.ribbon:Hide()
    b.glow = CreateFrame("Frame", nil, b)
    b.glow:SetSize(LI.glow, LI.glow)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(LI.icon, LI.icon)
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -8)
    b.glow:SetPoint("CENTER", b.icon, "CENTER", 0, 0)
    b.glow:SetFrameLevel(b:GetFrameLevel())
    b.title = Text(b, "title", 16)
    b.title:SetPoint("TOPLEFT", b, "TOPLEFT", LI.textX, -8)
    b.title:SetWidth(LI.cardW - LI.textX - 26)
    b.title:SetWordWrap(true)
    b.qq = Tex(b, "ink-speech.png", "ARTWORK")
    b.qq:SetSize(15, 15)
    b.qq:SetAlpha(0.85)
    b.lines = Text(b, "body", 15)
    b.lines:SetWidth(LI.cardW - LI.textX - 8)
    if b.lines.SetSpacing then b.lines:SetSpacing(3) end
    -- the one-line preview of what was typed (cut with dots when long)
    b.preview = Text(b, "italic", 15)
    b.preview:SetWidth(LI.cardW - LI.textX - 8)
    b.preview:SetWordWrap(false)
    b.preview:SetTextColor(0.30, 0.20, 0.12)
    b:SetScript("OnEnter", function(self)
        if VD.sel ~= self.index then self.wash:Show() end
        if VD.LightPin then VD.LightPin(self.index, true) end
    end)
    b:SetScript("OnLeave", function(self)
        self.wash:Hide()
        if VD.LightPin then VD.LightPin(self.index, false) end
    end)
    b:SetScript("OnClick", function(self)
        VD.HideAsk()
        VD.Choose(VD.sel == self.index and nil or self.index)
    end)
    return b
end

local INK, MUTED = TL.INK, { 0.42, 0.32, 0.21 }
-- one card's words and size; returns its height
local function FillCard(b, card)
    local later = card.epilogue and true or false
    local icon, from, painted = VP.Icon(card)
    VP.SetTex(b.icon, icon, "card icon")
    b.iconFrom = from
    -- a painted picture keeps its own colours; only the plain ink stand-in takes the ember
    if card.ember and not painted then
        b.icon:SetVertexColor(VP.EMBER[1], VP.EMBER[2], VP.EMBER[3], 1)
    else
        b.icon:SetVertexColor(1, 1, 1, later and 0.7 or 1)
    end
    TL.Font(b.title, "title", 16)
    b.title:SetText("|cff" .. (later and TL.MUTED or TL.RED) .. tostring(card.title or "") .. "|r")
    TL.Font(b.lines, later and "italic" or "body", 15)
    if later then b.lines:SetTextColor(MUTED[1], MUTED[2], MUTED[3]) else b.lines:SetTextColor(INK[1], INK[2], INK[3]) end
    b.lines:SetText(table.concat(card.lines or {}, "\n"))
    local th = N(b.title:GetStringHeight(), 18)
    b.lines:ClearAllPoints()
    b.lines:SetPoint("TOPLEFT", b, "TOPLEFT", LI.textX, -(8 + th + 3))
    b.qq:ClearAllPoints()
    if card.quote then
        local w = math.min(TL.Unbounded(b.title), N(b.title:GetWidth(), 300))
        b.qq:SetPoint("LEFT", b.title, "TOPLEFT", w + 5, -9)
        b.qq:Show()
    else
        b.qq:Hide()
    end
    local h = math.ceil(8 + th + 3 + N(b.lines:GetStringHeight(), 18) + 9)
    local pv = type(card.preview) == "string" and card.preview ~= "" and card.preview or nil
    if pv then
        TL.Font(b.preview, "italic", 15)
        b.preview:SetText("\"" .. pv .. "\"")
        b.preview:ClearAllPoints()
        b.preview:SetPoint("TOPLEFT", b, "TOPLEFT", LI.textX, -(h - 6))
        b.preview:Show()
        h = h + math.ceil(N(b.preview:GetStringHeight(), 17)) + 2
    else
        b.preview:Hide()
    end
    b.hasPreview = pv ~= nil
    h = math.max(LI.minH, h)
    b:SetHeight(h)
    return h
end

function VD.CardButton(i) return cards[i] end

function VD.Chosen()
    for _, b in ipairs(cards) do
        if b:IsShown() then
            local on = VD.sel ~= nil and b.index == VD.sel
            b.chosen:SetShown(on)
            b.ribbon:SetShown(on)
            if on then b.wash:Hide() end
        end
    end
end

-- The visits of a zone book and which of them fold: beyond VD.FOLD_AT
-- cards (Later on not counted) and with more than one visit, every visit
-- before the newest folds unless it was opened. Returns { [visit] = { n,
-- lvFrom, lvTo } }, the newest visit, and whether folding is on.
function VD.Visits(list)
    local by, n, newest = {}, 0, nil
    for _, card in ipairs(list) do
        if not card.epilogue then
            n = n + 1
            local v = card.visit or 1
            local g = by[v]
            if not g then g = { n = 0 } by[v] = g end
            g.n = g.n + 1
            local lv = tonumber(card.lv)
            if lv then
                g.lvFrom = math.min(g.lvFrom or lv, lv)
                g.lvTo = math.max(g.lvTo or lv, lv)
            end
            if newest == nil or v > newest then newest = v end
        end
    end
    local count = 0
    for _ in pairs(by) do count = count + 1 end
    local month = VD.head and VD.head.mode == "endgame"
    return by, newest, (not month) and n > VD.FOLD_AT and count > 1
end
function VD.Folded(visit)
    return VD.folding and visit ~= nil and visit ~= VD.newestVisit and not (VD.unfolded and VD.unfolded[visit])
end
-- folds (or opens) one visit and lays the list again
function VD.Fold(visit, fold)
    if visit == nil then return end
    VD.unfolded = VD.unfolded or {}
    VD.unfolded[visit] = (not fold) or nil
    if fold and VD.sel and VD.cards[VD.sel] and VD.cards[VD.sel].visit == visit and not VD.cards[VD.sel].epilogue then
        VD.sel = nil
        if VD.DrawRight then VD.DrawRight(true) end
    end
    VD.LayCards()
    ns.Debug("ui", string.format("volume visit %s %s: %d cards shown, %d folded rows", tostring(visit), fold and "folded" or "opened",
        VD.cardsShown or 0, VD.foldsShown or 0))
end
function VD.VisitWords(v)
    local n = tonumber(v) or 0
    return VD.ORD[n] and ("The " .. VD.ORD[n] .. " visit") or ("Visit " .. n)
end
function VD.FoldWords(v, g)
    local lv = ""
    if g.lvFrom and g.lvTo then
        lv = g.lvFrom == g.lvTo and (", level " .. g.lvFrom) or (", levels " .. g.lvFrom .. " to " .. g.lvTo)
    end
    return "|cff" .. TL.RED .. VD.VisitWords(v) .. ":|r |cff" .. TL.MUTED .. VD.Num(g.n) .. (g.n == 1 and " moment" or " moments") .. lv .. "|r"
end

-- Lays the cards from the top; the headings between visits come with them
function VD.LayCards()
    local list = VD.cards or {}
    local month = VD.head and VD.head.mode == "endgame"
    local groups
    groups, VD.newestVisit, VD.folding = VD.Visits(list)
    -- (package 2F) a pill of My Journey shows only its own cards, in one
    -- plain run: no visit headings and nothing folded
    local only = VD.only
    if only then VD.folding = false end
    local y, nh, nf, visit, later = 4, 0, 0, nil, false
    local shown, previews = 0, 0
    VD.items = {}
    local function Item(fr, top, h) VD.items[#VD.items + 1] = { frame = fr, top = top, bottom = top + h } end
    for i, card in ipairs(list) do
        local text, headVisit
        local fold = false
        if only then
            fold = not only(card)
        elseif card.epilogue then
            if not later then later, text = true, "|cff" .. TL.MUTED .. "~ Later on ~|r" end
        elseif not month and card.visit ~= visit then
            local first = visit == nil
            visit = card.visit
            if VD.Folded(visit) then
                nf = nf + 1
                local r = FoldRow(nf)
                r.visit = visit
                r.text:SetText(VD.FoldWords(visit, groups[visit] or { n = 0 }))
                r:SetPoint("TOPLEFT", body, "TOPLEFT", LI.cardX, -y)
                Item(r, y, VD.FOLD_H)
                y = y + VD.FOLD_H + LI.gap
            elseif VD.folding or not first then
                text = "|cff" .. TL.RED .. "~ " .. VD.VisitWords(visit) .. " ~|r"
                if VD.folding and visit ~= VD.newestVisit then headVisit = visit end
            end
        end
        if not only and not card.epilogue and VD.Folded(card.visit) then fold = true end
        if text then
            nh = nh + 1
            local h = Heading(nh)
            TL.Font(h.text, later and "italic" or "title", 13)
            h.text:SetText(text)
            h.visit = headVisit
            h:SetPoint("TOPLEFT", body, "TOPLEFT", LI.cardX, -y)
            Item(h, y, 30)
            y = y + 30
        end
        local b = cards[i]
        if not b then b = NewCard() cards[i] = b end
        b.index, b.card = i, card
        b:ClearAllPoints()
        if fold then
            b:Hide()
            b.top, b.bottom = nil, nil
            if ns.FX and ns.FX.Ember and b.glow.rpcEmber then ns.FX.Ember(b.glow, false) end
        else
            b:SetPoint("TOPLEFT", body, "TOPLEFT", LI.cardX, -y)
            b:Show()
            local h = FillCard(b, card)
            b.top, b.bottom = y, y + h
            Item(b, y, h)
            y = y + h + LI.gap
            shown = shown + 1
            if b.hasPreview then previews = previews + 1 end
            if ns.FX and ns.FX.Ember then ns.FX.Ember(b.glow, card.ember and true or false) end
        end
    end
    for i = #list + 1, #cards do
        cards[i]:Hide()
        if ns.FX and ns.FX.Ember and cards[i].glow.rpcEmber then ns.FX.Ember(cards[i].glow, false) end
    end
    for i = nh + 1, #heads do heads[i]:Hide() end
    for i = nf + 1, #folds do folds[i]:Hide() end
    -- (room below the last piece, so the list can stop at a piece's top and
    -- still show the end)
    local vh = N(scroll:GetHeight())
    local endY = y + 20
    local last = 0
    for _, it in ipairs(VD.items) do if it.top <= endY - vh + 0.5 then last = it.top end end
    for _, it in ipairs(VD.items) do
        if it.top >= endY - vh - 0.5 then last = it.top break end
    end
    body:SetHeight(endY <= vh and math.max(10, endY) or math.max(endY, last + vh))
    VD.ScrollTo(N(scroll:GetVerticalScroll()))
    VD.Chosen()
    VD.cardsShown, VD.headsShown, VD.foldsShown, VD.listH, VD.previewsShown = shown, nh, nf, y, previews
    return shown
end

-- the chosen card comes into sight when it is chosen from the other page
function VD.ShowCard(i)
    local c = VD.cards and VD.cards[i]
    if c and not c.epilogue and VD.Folded(c.visit) then
        VD.unfolded = VD.unfolded or {}
        VD.unfolded[c.visit] = true
        VD.LayCards()
    end
    local b = cards[i]
    if not (b and b:IsShown() and b.top) then return end
    local at, vh = N(scroll:GetVerticalScroll()), N(scroll:GetHeight())
    if b.top < at or b.bottom > at + vh then VD.ScrollTo(b.top - 40) end
    VD.Cut()
end

-- ---------------------------------------------------------
-- Opening a bound zone book again: a small ask in the page, with a real No
-- (Escape closes the desk, which changes nothing)
-- ---------------------------------------------------------
local ask = CreateFrame("Frame", nil, lp)
ask:SetSize(L.w - 20, 86)
ask:SetPoint("TOPLEFT", lp, "TOPLEFT", 0, -(VD.LIST_Y - 4))
ask:SetFrameLevel(lp:GetFrameLevel() + 20)
ask:EnableMouse(true)
ask:Hide()
Tex(ask, "slip-long.png", "BACKGROUND"):SetAllPoints()
ask.text = Text(ask, "italic", 15, "CENTER")
ask.text:SetPoint("TOP", 0, -14)
ask.text:SetWidth(L.w - 70)
ask.yes = TL.WordLink(ask, 110, 18, "Open it", function() VD.Answer(true) end)
ask.yes:SetPoint("BOTTOMRIGHT", ask, "BOTTOM", -12, 14)
ask.no = TL.WordLink(ask, 110, 18, "Not now", function() VD.Answer(false) end)
ask.no:SetPoint("BOTTOMLEFT", ask, "BOTTOM", 12, 14)
ask.no.text:ClearAllPoints()
ask.no.text:SetPoint("LEFT", 2, 0)
ask.no.text:SetJustifyH("LEFT")
VD.ask = ask
ns.WatchFrame(ask, "volume reopen ask")

VD.WORDS = {
    reopen = { link = "Reopen", ask = "Open this book again? It takes new moments until it is bound again.", yes = "Open it" },
}
-- which ask the book has: "reopen" or nil (never a binding by hand)
function VD.BindKind()
    local h = VD.head
    if not h or VD.IsGift() then return nil end
    if h.state == "bound" and h.mode == "zone" then return "reopen" end
    return nil
end
function VD.HideAsk() ask:Hide() end
function VD.Ask()
    local kind = VD.BindKind()
    if not kind then return end
    local w = VD.WORDS[kind]
    if VD.HideShare then VD.HideShare() end
    ask.kind = kind
    ask.text:SetText(w.ask)
    ask.yes.SetLabel(w.yes)
    ask.no.SetLabel("Not now")
    ask:Show()
    ask:Raise()
    ns.Debug("ui", string.format("volume ask %s: %dx%d, shown %s", kind, N(ask:GetWidth()), N(ask:GetHeight()), tostring(ask:IsVisible())))
end
function VD.Answer(yes)
    local kind = ask.kind
    ask:Hide()
    if not (yes and VD.vol) then
        ns.Debug("ui", "volume ask " .. tostring(kind) .. ": no")
        return false
    end
    local done
    if kind == "reopen" then done = ns.ReopenVolume and ns.ReopenVolume(VD.vol) end
    ns.Debug("ui", "volume ask " .. tostring(kind) .. ": yes, " .. tostring(done and "done" or "refused"))
    -- (the change says so with volumeChanged, which draws the pages again)
    return done and true or false
end

-- ---------------------------------------------------------
-- The head of the left page
-- ---------------------------------------------------------
function VD.SubLine(h)
    local lv = (h.lvFrom and h.lvTo and h.lvFrom ~= h.lvTo) and ("Levels " .. h.lvFrom .. " to " .. h.lvTo)
        or ("Level " .. tostring(h.lvTo or h.lvFrom or "?"))
    local month = h.mode == "endgame"
    local n = month and (tonumber(h.evenings) or 0) or (tonumber(h.visits) or 0)
    n = math.max(1, n)
    local unit = month and (n == 1 and "evening" or "evenings") or (n == 1 and "visit" or "visits")
    local base = lv .. ", " .. VD.Num(n) .. " " .. unit
    if h.state == "bound" then
        return base .. ". Bound: " .. Low(h.whyLabel or "by hand") .. "."
    end
    return base .. ", still being written"
end

local function LayHead()
    local h, vol = VD.head, VD.vol
    TL.Font(title, "title", 26)
    title:SetText(tostring(h.place or ""))
    TL.Font(sub, "italic", 15)
    sub:SetText(VD.SubLine(h))
    VD.bannerStep = VP.Banner(banner, banner.tex, vol, h)
    -- the seal of a bound book: down once per binding, then still
    VD.sealState = "none"
    if h.state == "bound" and ns.FX and ns.FX.WaxSeal then
        sealHost:Show()
        -- (a friend's gift is read, never written: its seal rests)
        local gift = VD.IsGift()
        local seen = gift or (ns.VolumeSealSeen and ns.VolumeSealSeen(vol, "bound"))
        ns.FX.WaxSeal(sealHost, "bound", nil, { size = VD.SEAL.size, still = seen and true or nil })
        if not seen and ns.VolumeSealDown then ns.VolumeSealDown(vol, "bound") end
        VD.sealState = seen and "still" or "came down"
    else
        sealHost:Hide()
    end
    -- the links
    local kind = VD.BindKind()
    if kind then
        reopenLink.SetLabel(VD.WORDS[kind].link)
        reopenLink:Show()
    else
        reopenLink:Hide()
    end
    local gift = VD.IsGift()
    shareLink:SetShown(not gift and ns.ShareVolumeWith ~= nil)
    richLink:SetShown(not gift and UI.OpenTellRicherVolume ~= nil)
    local n = (not gift) and ns.VolumeMomentsSince and ns.VolumeMomentsSince(vol) or 0
    VD.momentsSince = n
    richLink.SetLabel(n > 0 and ("Tell it richer (" .. VD.Num(n) .. " new)") or "Tell it richer")
    VD.LayLinks()
    if gift then
        local from = VD.gift and VD.gift.from
        sub:SetText(VD.SubLine(h) .. (from and (" |cff" .. TL.MUTED .. "From " .. tostring(from) .. ".|r") or ""))
    end
end

-- ---------------------------------------------------------
-- Where the pages read from: the player's own volume, or (P2) a volume a
-- friend gave, read through ns.GiftVolume / ns.GiftVolumeMoment and never
-- written. A gift's stand-in table carries giftStory.
-- ---------------------------------------------------------
function VD.IsGift() return VD.vol ~= nil and VD.vol.giftStory ~= nil end
function VD.CardsOf(vol)
    if type(vol) ~= "table" then return {} end
    if vol.giftStory then
        local g = ns.GiftVolume and ns.GiftVolume(vol.giftStory)
        return g and g.cards or {}
    end
    return ns.VolumeCards(vol) or {}
end
function VD.OverviewOf(vol)
    if vol and vol.giftStory then
        VD.gift = ns.GiftVolume and ns.GiftVolume(vol.giftStory) or nil
        return VD.gift
    end
    VD.gift = nil
    return ns.VolumeOverview(vol)
end
function VD.MomentOf(card)
    if not card then return nil end
    if VD.IsGift() then return ns.GiftVolumeMoment and ns.GiftVolumeMoment(VD.vol.giftStory, card.beatIds) or nil end
    return ns.VolumeMoment(VD.vol, card.beatIds)
end

-- ---------------------------------------------------------
-- Drawing, choosing, the Full book
-- ---------------------------------------------------------
function VD.Draw(reveal)
    local vol = VD.vol
    if not vol then return false end
    VD.cards = VD.CardsOf(vol)
    VD.ov = VD.OverviewOf(vol)
    VD.head = VD.ov and VD.ov.head or { place = "", mode = vol.mode, state = vol.state }
    if VD.sel and not VD.cards[VD.sel] then VD.sel = nil end
    VD.HideAsk()
    LayHead()
    VD.LayCards()
    if VD.DrawRight then VD.DrawRight(reveal) end
    -- (package 2F) the My Journey host lays its header, pills and map
    if VD.AfterDraw then pcall(VD.AfterDraw, reveal) end
    VD.SeeLeft()
    -- (the words are measured again once the book's fonts are drawn)
    if not VD.again and C_Timer and C_Timer.After then
        VD.again = true
        C_Timer.After(0, function()
            VD.again = nil
            if UI.VolumeShown() and VD.vol == vol then
                VD.LayCards()
                if VD.DrawRight then VD.DrawRight(false) end
            end
        end)
    end
    return true
end

function VD.Choose(i)
    if i ~= nil and not (VD.cards and VD.cards[i]) then i = nil end
    local changed = VD.sel ~= i
    VD.sel = i
    VD.Chosen()
    if i then VD.ShowCard(i) end
    if VD.DrawRight then VD.DrawRight(changed) end
    if changed and ns.FX and ns.FX.Sound then ns.FX.Sound("page_turn") end
    return true
end

function VD.IndexOf(cardId)
    if cardId == nil then return nil end
    for i, c in ipairs(VD.cards or {}) do
        if c.id == cardId or tostring(c.id) == tostring(cardId) then return i end
        for _, b in ipairs(c.beatIds or {}) do if b == cardId then return i end end
    end
    return nil
end

-- (Build 5) A My Journey volume has no chapter pages. Should anything ever
-- hand the volume layout to the reader's "Full Book" door, the volume
-- refuses it here, out loud, instead of letting the reader fall back to
-- TL.OpenFull: the door is the volume's own, so the reader is not touched.
function VD.RefuseFull()
    VD.fullRefused = (VD.fullRefused or 0) + 1
    local msg = "a My Journey volume was asked for its chapter pages (" .. tostring(VD.vol and VD.vol.id) .. "): refused, volumes have no Full Book"
    ns.Debug("ui", "volume full book: " .. msg)
    if TL.Loud then TL.Loud(msg) end
    return false
end
TL.layoutFull.volume = VD.RefuseFull

-- The proof for the next logout: what the left page really drew
function VD.SeeLeft()
    local h = VD.head or {}
    local line = string.format("volume left page %s: %dx%d shown %s; banner %s; title %q %d wide; %d cards, %d headings, list %d of %d high, bar %s; seal %s; ask %s; since %d",
        tostring(VD.vol and VD.vol.id), N(lp:GetWidth()), N(lp:GetHeight()), tostring(lp:IsVisible() and true or false),
        tostring(VD.bannerStep), tostring(h.place or ""), math.floor(TL.Unbounded(title) + 0.5), VD.cardsShown or 0,
        VD.headsShown or 0, math.floor(VD.listH or 0), math.floor(N(scroll:GetHeight())), tostring(rib:IsShown() and true or false),
        tostring(VD.sealState), tostring(VD.BindKind()), VD.momentsSince or 0)
    ns.Debug("ui", line)
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("volume left page", string.format("%s %s, %d cards, banner %s, seal %s", tostring(h.mode), tostring(h.state),
            VD.cardsShown or 0, tostring(VD.bannerStep), tostring(VD.sealState)))
    end
    local b = cards[1]
    if b and b:IsShown() then
        ns.Debug("ui", string.format("volume first card: %dx%d, title %d wide, icon %dx%d", N(b:GetWidth()), N(b:GetHeight()),
            math.floor(TL.Unbounded(b.title) + 0.5), N(b.icon:GetWidth()), N(b.icon:GetHeight())))
    end
    -- (1.4 rulings) the folds, the previews, the icons' source and the
    -- foot of the list, as the game drew them
    local fromKey, fromArc = 0, 0
    for _, c in ipairs(cards) do
        if c:IsShown() then
            if tostring(c.iconFrom):find("^icon ") then fromKey = fromKey + 1 else fromArc = fromArc + 1 end
        end
    end
    local at, vh = N(scroll:GetVerticalScroll()), N(scroll:GetHeight())
    local cutTop = 0
    for _, it in ipairs(VD.items) do
        if it.top < at - 0.5 and it.bottom > at + 0.5 then cutTop = cutTop + 1 end
    end
    local fold = string.format("folding %s (newest visit %s), %d folded rows, %d previews, icons %d from keys %d from arcs, at %d: %d pieces cut at the top, %d waiting below the foot",
        tostring(VD.folding and true or false), tostring(VD.newestVisit), VD.foldsShown or 0, VD.previewsShown or 0,
        fromKey, fromArc, math.floor(at + 0.5), cutTop, VD.cutAtFoot or 0)
    ns.Debug("ui", "volume list: " .. fold .. ", view " .. math.floor(vh + 0.5) .. " high")
    ns.Debug("ui", string.format("volume header links: tell it richer %s (%q), share %s, reopen %s; from %d they end at %d of %d%s%s",
        tostring(richLink:IsShown()), tostring(richLink.label), tostring(shareLink:IsShown()),
        tostring(reopenLink:IsShown()), VD.HEAD_X, math.floor((VD.linksEnd or 0) + 0.5), VD.LEFT.w,
        VD.linksShort and ", the new count left out to fit" or "", VD.IsGift() and ", a gift" or ""))
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("volume list", string.format("%d folded, %d previews, icons %d/%d from keys, %d cut at the top",
            VD.foldsShown or 0, VD.previewsShown or 0, fromKey, fromKey + fromArc, cutTop))
    end
end

-- ---------------------------------------------------------
-- The doors
-- ---------------------------------------------------------
function UI.VolumeShown() return f:IsShown() and TL.layout == "volume" end

function UI.OpenVolume(volOrId, cardId)
    local vol = type(volOrId) == "table" and volOrId or (ns.VolumeOf and volOrId ~= nil and ns.VolumeOf(volOrId)) or nil
    -- (P2) a volume a friend gave: its book (or the book's id), read only
    if VD.GiftOf then vol = VD.GiftOf(vol, volOrId) or vol end
    if type(vol) ~= "table" or vol.deleted then return false end
    local list = VD.CardsOf(vol)
    if #list == 0 then
        ns.Debug("ui", "volume not opened, no cards: " .. tostring(vol.id))
        return false
    end
    if UI.HideTooltip then UI.HideTooltip() end
    if UI.HideItemTip then UI.HideItemTip() end
    -- (another layout on the desk lets go of its pieces first)
    if f:IsShown() and TL.layout ~= "volume" then TL.Fire("closed") end
    local again = UI.VolumeShown() and VD.vol == vol
    TL.id, TL.tale, TL.st = nil, nil, nil
    TL.multiNote, TL.playing = false, false
    VD.vol = vol
    VD.cards = list
    -- (package 2F) the host learns which book is open before it is drawn
    if VD.Opening then pcall(VD.Opening, vol, again) end
    VD.sel = VD.IndexOf(cardId)
    if not again then
        VD.unfolded = nil
        VD.ScrollTo(0)
    end
    TL.Refont()
    TL.Present()
    TL.SetLayout("volume")
    TL.LayTabs()
    TL.SeeWords()
    VD.Draw(true)
    if VD.sel then VD.ShowCard(VD.sel) end
    if not again and ns.FX and ns.FX.Sound then ns.FX.Sound("volume_open") end
    -- (the quiet "N new moments" on the reading stand counts from here)
    if ns.VolumeSeen and not vol.giftStory then pcall(ns.VolumeSeen, vol) end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("volume shown", tostring(vol.mode) .. " " .. tostring(vol.state) .. (vol.giftStory and " gift" or "")) end
    ns.Debug("ui", string.format("volume %s opened: %d cards, card %s, desk %dx%d at scale %.2f", tostring(vol.id), #list,
        tostring(VD.sel), N(f:GetWidth()), N(f:GetHeight()), N(f:GetScale(), 1)))
    return true
end

function UI.OpenActiveVolume()
    local vol = ns.ActiveVolume and ns.ActiveVolume()
    if not vol then return false end
    return UI.OpenVolume(vol)
end

-- drawn again when its volume changes, only while it is shown
ns.Listen("volumeChanged", function(vol)
    if not (UI.VolumeShown() and vol ~= nil and vol == VD.vol) then return end
    if vol.deleted then f:Hide() return end
    VD.Draw(false)
end)
TL.On("closed", function()
    VD.HideAsk()
    if VD.Closed then VD.Closed() end
end)
TL.On("layout", function(layout)
    -- (package 2F) the solo layout's header is its own: the tale's head
    -- strip (Chronicle, Full Book) stands down while it is shown
    if layout == "volume" and TL.headWhere ~= "full" then TL.head:Hide() end
    if layout ~= "volume" then
        VD.HideAsk()
        if VD.Closed then VD.Closed() end
    end
end)
