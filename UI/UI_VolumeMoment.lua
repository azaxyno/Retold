local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The solo book's right page, one moment (1.4, milestone 4, package P;
-- split from UI_VolumeMargin.lua by package P2): the way back, the title
-- with "the first of its kind", where and when, the picture (the ladder of
-- UI_VolumePicture.lua, the plate whole at its own 512 x 256), what was
-- said beside the stranger's likeness, the fact rows across the page's
-- full width (a score's every stored fall among them), and "Leave this
-- out" with its real No. (1.4, wave 2, package 2E: one clean column; the
-- small map that stood beside the fact rows is gone, the zone's map lives
-- on the overview.)
-- Laid with the right page's pieces (VD.R, UI_VolumeMargin.lua).
-- Data only through ns.VolumeMoment, ns.VolumeOverview (through VD.ov),
-- ns.VolumeLeaveOut and ns.VolumeSealSeen / VolumeSealDown.
-- =========================================================
local VD, VP = UI.volume, UI.volumePicture
local N, Text, Tex = TL.N, TL.Text, TL.Tex
local f = TL.frame
local Cap = VD.Cap
local RR = VD.R
local Block, Words, Link = RR.Block, RR.Words, RR.Link
local Inked, Muted, MUTED, W = RR.Inked, RR.Muted, RR.MUTED, RR.W
local body = VD.rBody

-- ---------------------------------------------------------
-- One moment
-- ---------------------------------------------------------
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
function VD.When(at)
    at = tonumber(at)
    if not (at and date) then return nil end
    local ok, t = pcall(date, "*t", at)
    if not ok or type(t) ~= "table" then return nil end
    local h = tonumber(t.hour) or 12
    local part = (h >= 5 and h < 12) and "morning" or (h >= 12 and h < 17) and "afternoon" or (h >= 17 and h < 22) and "evening" or "night"
    return t.day .. " " .. MONTHS[t.month] .. ", " .. part
end

-- the hero: one, kept
local hero = CreateFrame("Frame", nil, body)
hero:SetSize(VP.HERO.w, VP.HERO.h)
hero:Hide()
hero.seal = CreateFrame("Frame", nil, hero)
hero.seal:SetSize(76, 76)
-- (inside the picture's corner: the plate is as wide as the page now)
hero.seal:SetPoint("BOTTOMRIGHT", hero, "BOTTOMRIGHT", -8, -14)
VD.hero = hero

local function MakeTitle()
    local b = CreateFrame("Frame", nil, body)
    b.text = Text(b, "title", 22)
    b.text:SetPoint("TOPLEFT", 0, 0)
    b.text:SetWidth(W - TL.CURL - 54)
    b.stamp = CreateFrame("Frame", nil, b)
    b.stamp:SetSize(46, 46)
    b.star = b.stamp:CreateTexture(nil, "OVERLAY", nil, 7)
    b.star:SetSize(22, 22)
    b.star:SetPoint("CENTER")
    b.star:SetTexture(TL.ART .. "ink-star.png")
    b.star:SetVertexColor(0.30, 0.20, 0.12, 0.8)
    return b
end

-- An ink stamp beside the title, lying level (straight-on, 19 Dec): "first"
-- (the first of its kind) or "marked" (a moment the player marked by
-- hand); nil for none
local function FirstStamp(b, style)
    if not style or not (ns.FX and ns.FX.InkStamp) then b.stamp:Hide() return "none" end
    b.stamp:ClearAllPoints()
    local w = math.min(TL.Unbounded(b.text), N(b.text:GetWidth(), 300))
    b.stamp:SetPoint("LEFT", b.text, "TOPLEFT", w + 6, -12)
    b.stamp:Show()
    b.stamp:SetFrameLevel(b:GetFrameLevel() + 4)
    ns.FX.InkStamp(b.stamp, style, { size = 46 })
    local level
    if ns.Art and ns.Art.Stamp then
        local ok, _, l = pcall(ns.Art.Stamp, style)
        level = ok and l or nil
    end
    -- (the built-in rim is an empty ring: a small star sits in it)
    b.star:SetShown(level ~= "stamp")
    return style .. " " .. (level or "builtin")
end

-- the stranger's likeness beside what they said: the class, race and sex
-- the beat kept while they were in sight (read, never written)
VD.LIKE = { w = 92, h = 140 }
VD.LIKE_GAP = 12
function VD.StrangerLook(vol, beatIds)
    local want = {}
    for _, id in ipairs(beatIds or {}) do want[id] = true end
    for _, b in ipairs(type(vol) == "table" and type(vol.beats) == "table" and vol.beats or {}) do
        if want[b.id] and b.kind == "stranger" and (b.race or b.class) then
            return { race = tonumber(b.race) or b.race, sex = tonumber(b.sex), class = b.class, name = b.who }
        end
    end
    return nil
end

local function MakeVoices()
    local b = CreateFrame("Frame", nil, body)
    b.like = CreateFrame("Frame", nil, b)
    b.like:SetSize(VD.LIKE.w, VD.LIKE.h)
    b.like:SetPoint("TOPRIGHT", b, "TOPRIGHT", -4, -6)
    VD.figHolders[#VD.figHolders + 1] = b.like
    b.bg = Tex(b, "scene-wash.png", "BACKGROUND")
    b.bg:SetAllPoints(b)
    b.qm = Tex(b, "ink-speech.png", "ARTWORK")
    b.qm:SetSize(20, 20)
    b.qm:SetPoint("TOPLEFT", b, "TOPLEFT", -4, 8)
    b.qm:SetAlpha(0.8)
    b.lines = {}
    return b
end
local CH = { Party = "in the party", PARTY = "in the party", Yell = "yelled", YELL = "yelled", Emote = "", EMOTE = "",
    mark = "wrote", Raid = "in the raid", RAID = "in the raid" }
-- the owner's name and class, for a line the owner typed
local function Me(vol)
    -- (a friend's gift: the lines marked theirs are the giver's)
    if vol and vol.giftStory then return (VD.gift and VD.gift.from) or "The writer", nil end
    local VN = ns.narratorVolume
    local who, class = "You", nil
    if VN and VN.Person then
        local ok, p = pcall(VN.Person, vol)
        if ok and p and p.full then who = p.full end
    end
    if VN and VN.Owner then
        local ok, _, _, me = pcall(VN.Owner, vol)
        if ok and me and UnitClass then
            local okC, _, file = pcall(UnitClass, "player")
            class = okC and ns.SafeStr(file) or nil
        end
    end
    return who, class
end
local function DrawVoices(y, m, card)
    VD.likeSeen = "none"
    VD.emoteSeen = 0
    if not (m.voices and #m.voices > 0) then return y, 0 end
    local b = Block("voices", MakeVoices, y + 10)
    local myName, myClass = Me(VD.vol)
    -- (a stranger who spoke stands beside their words)
    local look
    for _, v in ipairs(m.voices) do if not v.mine then look = VD.StrangerLook(VD.vol, card and card.beatIds) break end end
    local textW = W - 28
    if look then
        b.like:Show()
        VD.likeSeen = VP.Figure(b.like, { race = look.race, sex = look.sex, look = { race = look.race, sex = look.sex } })
            .. " " .. tostring(look.race or "no race") .. "/" .. tostring(look.sex or "-")
        textW = W - 28 - VD.LIKE.w - 6
    else
        VP.ReleaseFigure(b.like)
        b.like:Hide()
    end
    local yy = 9
    for k, v in ipairs(m.voices) do
        local fs = b.lines[k]
        if not fs then fs = Text(b, "body", 15) b.lines[k] = fs end
        TL.Font(fs, "body", 15)
        fs:SetWidth(textW)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", b, "TOPLEFT", 14, -yy)
        local who = v.mine and myName or (v.who or "A stranger")
        local class = v.mine and myClass or v.class
        local said = CH[v.ch or ""]
        if said == nil then said = "said" end
        if v.ch == "Emote" or v.ch == "EMOTE" then
            -- (1.4: an emote as it arrived, never in quotation marks; a built-in
            -- one already opens with its sender, a /emote follows the name)
            local text = tostring(v.text or "")
            if v.emoteKind == "standard" then fs:SetText(Muted(text))
            else fs:SetText(Inked(who, class) .. " " .. Muted(text)) end
            VD.emoteSeen = (VD.emoteSeen or 0) + 1
        else
            fs:SetText(Inked(who, class) .. (said ~= "" and (" " .. Muted(said)) or "") .. "\n\"" .. tostring(v.text or "") .. "\"")
        end
        fs:Show()
        yy = yy + math.ceil(N(fs:GetStringHeight(), 36)) + 4
    end
    for k = #m.voices + 1, #b.lines do b.lines[k]:Hide() end
    -- (Build 5) the likeness stands close beside the words it said, not at
    -- the page's far edge: just after the widest line, the lines' own width
    VD.likeGap = nil
    if look then
        yy = math.max(yy, VD.LIKE.h + 10)
        local widest = 0
        for k = 1, #m.voices do
            local fs = b.lines[k]
            widest = math.max(widest, math.min(TL.Unbounded(fs), textW))
        end
        local x = math.min(14 + math.ceil(widest) + VD.LIKE_GAP, W - 4 - VD.LIKE.w)
        b.like:ClearAllPoints()
        b.like:SetPoint("TOPLEFT", b, "TOPLEFT", x, -6)
        VD.likeGap = math.floor(x - 14 - widest + 0.5)
    end
    b:SetSize(W, yy + 5)
    VD.voicesBlock, VD.voicesY = b, y + 10
    return y + 10 + yy + 5 + 4, #m.voices
end

local function MakeFacts()
    local b = CreateFrame("Frame", nil, body)
    b.labels, b.values = {}, {}
    b.open = TL.WordLink(b, 80, 18, "Open it", nil)
    b.open.text:ClearAllPoints()
    b.open.text:SetPoint("LEFT", 2, 0)
    b.open.text:SetJustifyH("LEFT")
    return b
end

-- (the mockup's bug 1) a moment made of several meetings says how once:
-- "A blessing and a few words", never two "How you met" rows
VD.MERGE = { ["How you met"] = true }
function VD.MergeRows(list)
    local out, at = {}, {}
    for _, r in ipairs(list or {}) do
        local k = VD.MERGE[r.label] and at[r.label]
        if k then
            local row = out[k]
            local v = tostring(r.value)
            if not row.parts[v] then
                row.parts[v] = true
                row.list[#row.list + 1] = v
                local words = { row.list[1] }
                for j = 2, #row.list do words[#words + 1] = VD.Low(row.list[j]) end
                row.value = #words == 2 and (words[1] .. " and " .. words[2])
                    or (table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words])
            end
        else
            local row = { label = r.label, value = r.value, n = r.n }
            if VD.MERGE[r.label] then
                row.parts, row.list = { [tostring(r.value)] = true }, { tostring(r.value) }
                at[r.label] = #out + 1
            end
            out[#out + 1] = row
        end
    end
    return out
end

-- (the mockup's bug 4) a score's moment lists every stored fall: where,
-- at what level, and the blow or the world's cause
VD.FALL_ORD = { "First", "Second", "Third", "Fourth", "Fifth" }
function VD.ScoreOf(card, m)
    if not (card and (card.arc == "debt" or card.arc == "settled" or card.arc == "fall")) then return nil end
    local foe = m and m.foe and m.foe.name
    for _, g in ipairs(VD.ov and VD.ov.grudges or {}) do
        if card.grudgeId ~= nil and g.id ~= nil and tostring(card.grudgeId) == tostring(g.id) then return g end
    end
    if card.arc == "fall" then return nil end
    for _, g in ipairs(VD.ov and VD.ov.grudges or {}) do
        if foe and g.foe == foe then return g end
    end
    return nil
end
function VD.FallRows(g)
    local out = {}
    local list = g and (type(g.deathList) == "table" and g.deathList or g.lastDeaths) or {}
    for k, d in ipairs(list) do
        if type(d) == "table" then
            local bits = {}
            local place = d.place or d.sub or d.zone
            if type(place) == "string" and place ~= "" then bits[#bits + 1] = Cap(place) end
            if tonumber(d.lv) then bits[#bits + 1] = "level " .. d.lv end
            local how = d.blow or d.causeLabel or d.cause
            if type(how) == "string" and how ~= "" then bits[#bits + 1] = how end
            if #bits > 0 then
                out[#out + 1] = { label = (VD.FALL_ORD[k] or ("Fall " .. k)) .. " fall", value = table.concat(bits, ", ") }
            end
        end
    end
    return out
end

-- ---------------------------------------------------------
-- A retired piece of gear (Round B2): picture, quality ink, tooltip
-- ---------------------------------------------------------
-- (1.4 polish, B2-2) the picture is ALWAYS drawn: the game's own icon for
-- the id (C_Item.GetItemIconByID answers even for an item not yet cached),
-- else a plain gear icon for its slot; the name is ALWAYS in its quality's
-- ink (a missing quality reads as common); the row ALWAYS has a hover: the
-- game's item tip for a real id, else the parchment tip with the name,
-- where it was first worn and how long it served.
VD.GEAR_ICON = {
    weapon = "Interface\\Icons\\INV_Sword_04", shoulder = "Interface\\Icons\\INV_Shoulder_02",
    head = "Interface\\Icons\\INV_Helmet_01", chest = "Interface\\Icons\\INV_Chest_Chain",
    any = "Interface\\Icons\\INV_Chest_Cloth_17",
}
local SLOT_KIND = { mainhand = "weapon", offhand = "weapon", ["main hand"] = "weapon", ["off hand"] = "weapon", weapon = "weapon",
    ranged = "weapon", twohand = "weapon", ["two-hand"] = "weapon", shoulder = "shoulder", shoulders = "shoulder",
    head = "head", chest = "chest", robe = "chest" }
-- (the road keeps the inventory slot's number: 1 head, 3 shoulder, 5 chest, 16-18 weapons)
local SLOT_NUM = { [1] = "head", [3] = "shoulder", [5] = "chest", [16] = "weapon", [17] = "weapon", [18] = "weapon" }
function VD.GearFallback(item)
    local raw = item and item.slot
    local kind = SLOT_NUM[tonumber(raw) or -1]
    if not kind then
        local slot = tostring(raw or ""):lower():gsub("^invtype_", ""):gsub("slot$", "")
        kind = SLOT_KIND[slot]
    end
    return VD.GEAR_ICON[kind or "any"]
end
-- the picture and where it came from ("game" or "fallback")
function VD.ItemPicture(item)
    if not item then return nil end
    local id = tonumber(item.id)
    if id and id > 0 and UI.Native and UI.Native.ItemIcon then
        local ok, icon = pcall(UI.Native.ItemIcon, id)
        if ok and icon ~= nil and icon ~= UI.Native.QUESTION then return icon, "game" end
    end
    return VD.GearFallback(item), "fallback"
end
-- the quality's hex (common where the quality is not known), and the name
-- in it, darkened by the book until it reads on cream
function VD.ItemHex(item)
    local q = item and tonumber(item.q) or 1
    return ns.QUALITY_HEX and (ns.QUALITY_HEX[q] or ns.QUALITY_HEX[1]) or nil
end
function VD.ItemName(item)
    local name = tostring(item and item.name or "")
    local hex = VD.ItemHex(item)
    if not hex or name == "" then return name end
    local text = "|cff" .. hex .. name .. "|r"
    return (UI.book and UI.book.Inked) and UI.book.Inked(text) or text
end
-- the parchment tip's lines for a piece the game cannot show
function VD.GearTipLines(item)
    local lines = {}
    if item.eqZone and item.eqZone ~= "" then lines[#lines + 1] = "First worn in " .. tostring(item.eqZone) end
    local n = tonumber(item.servedLevels)
    if n then lines[#lines + 1] = "Served " .. (n == 1 and "1 level" or (n .. " levels")) end
    return lines
end
function VD.DressItem(b, item, pic, lw, top, v, from)
    local box = b.item
    if not box then
        box = CreateFrame("Frame", nil, b)
        box.edge = box:CreateTexture(nil, "ARTWORK", nil, 1)
        box.icon = box:CreateTexture(nil, "ARTWORK", nil, 2)
        box.hover = CreateFrame("Button", nil, b)
        b.item = box
    end
    local hex = VD.ItemHex(item) or "6e5438"
    local inked = (UI.book and UI.book.Ink) and UI.book.Ink(hex) or hex
    local r, g, bl = tonumber(inked:sub(1, 2), 16) / 255, tonumber(inked:sub(3, 4), 16) / 255, tonumber(inked:sub(5, 6), 16) / 255
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", b, "TOPLEFT", lw, -(top + 1))
    box:SetSize(20, 20)
    box.edge:SetAllPoints(box)
    box.edge:SetColorTexture(r, g, bl, 1)
    box.icon:ClearAllPoints()
    box.icon:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
    box.icon:SetSize(18, 18)
    if pic then
        box.icon:SetTexture(pic)
        box.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        box:Show()
    else
        box:Hide()
    end
    local hover = box.hover
    hover:ClearAllPoints()
    hover:SetPoint("TOPLEFT", b, "TOPLEFT", lw, -top)
    hover:SetSize(math.min(N(v and v.GetStringWidth and v:GetStringWidth(), 120) + (pic and 22 or 0) + 4, W - lw), 20)
    -- (over the row's words and picture, and taking the mouse)
    pcall(hover.SetFrameLevel, hover, (b:GetFrameLevel() or 0) + 6)
    if hover.EnableMouse then hover:EnableMouse(true) end
    local id = tonumber(item.id)
    local link = (id and id > 0) and ("item:" .. tostring(id)) or nil
    hover:SetScript("OnEnter", function(self)
        local tip = link and UI.ItemTip and UI.ItemTip(self, "ANCHOR_RIGHT", link)
        VD.gearTip = tip and "item" or "paper"
        if not tip and UI.Tooltip then UI.Tooltip(self, VD.ItemName(item), unpack(VD.GearTipLines(item))) end
        if ns.SelfCheckSeen then ns.SelfCheckSeen("gear moment hover", VD.gearTip) end
    end)
    hover:SetScript("OnLeave", function()
        if UI.HideItemTip then UI.HideItemTip() end
        if UI.HideTooltip then UI.HideTooltip() end
    end)
    hover:Show()
    VD.gearSeen = string.format("picture %s (%s), colour %s (q %s), tip %s, hover %dx%d at level %s, served %s",
        pic and "yes" or "no", tostring(from or "?"), inked, tostring(item.q or "unknown, common"),
        link and "item link" or "parchment name", math.floor((hover:GetWidth() or 0) + 0.5), math.floor((hover:GetHeight() or 0) + 0.5),
        tostring(hover.GetFrameLevel and hover:GetFrameLevel() or "?"), tostring(item.servedLevels))
    ns.Debug("ui", "gear moment: " .. VD.gearSeen)
    if ns.SelfCheckNote then ns.SelfCheckNote("gear moment", VD.gearSeen) end
end

local function DrawFacts(y, m, card)
    local b = Block("facts", MakeFacts, y + 10)
    local rows = {}
    for _, r in ipairs(VD.MergeRows(m.facts)) do
        if r.label ~= "Book" then rows[#rows + 1] = r end
    end
    local falls = VD.FallRows(VD.ScoreOf(card, m))
    for _, r in ipairs(falls) do rows[#rows + 1] = r end
    VD.fallsSeen = #falls
    local story
    for _, r in ipairs(m.facts or {}) do if r.label == "Book" then story = r.value end end
    -- (one clean column: the rows take the page's full width)
    local colW = W
    -- the label column: as wide as its widest label
    local lw = 0
    for k, r in ipairs(rows) do
        local l = b.labels[k]
        if not l then
            l = Text(b, "italic", 13.5)
            l:SetWordWrap(false)
            b.labels[k] = l
        end
        TL.Font(l, "italic", 13.5)
        l:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
        l:SetText(tostring(r.label))
        lw = math.max(lw, TL.Unbounded(l))
    end
    lw = math.min(math.ceil(lw) + 10, 130)
    local yy = 0
    local function Row(k, value, indent)
        local l, v = b.labels[k], b.values[k]
        if not v then v = Text(b, "body", 15) b.values[k] = v end
        TL.Font(v, "body", 15)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -(yy + 2))
        l:SetWidth(lw - 6)
        l:Show()
        v:ClearAllPoints()
        v:SetPoint("TOPLEFT", b, "TOPLEFT", lw + (indent or 0), -yy)
        v:SetWidth(colW - lw - (indent or 0))
        v:SetText(value or "")
        v:Show()
        local top = yy
        yy = yy + math.max(19, math.ceil(N(v:GetStringHeight(), 19))) + 2
        return top
    end
    -- a retired piece: its picture, its name in its quality's ink, the game's tooltip on hover
    local item = m.item
    if b.item then b.item:Hide() if b.item.hover then b.item.hover:Hide() end end
    VD.gearSeen = nil
    for k, r in ipairs(rows) do
        if r.label == "Put away" and not VD.gearDone then
            VD.gearDone = true
            -- (1.4 polish) a moment with no item of its own (a friend's gift)
            -- still shows the piece from its rows
            if not item then
                item = { name = tostring(r.value or "") }
                for _, o in ipairs(rows) do
                    if o.label == "Served" then item.servedLevels = tonumber(o.n) end
                    if o.label == "First worn in" then item.eqZone = o.value end
                    if o.label == "Worn on" then item.slot = o.value end
                end
            end
            local pic, from = VD.ItemPicture(item)
            local top = Row(k, VD.ItemName(item), pic and 22 or 0)
            VD.DressItem(b, item, pic, lw, top, b.values[k], from)
        else
            Row(k, tostring(r.value))
        end
    end
    VD.gearDone = nil
    local n = #rows
    b.open:Hide()
    if story then
        n = n + 1
        local l = b.labels[n]
        if not l then l = Text(b, "italic", 13.5) l:SetWordWrap(false) b.labels[n] = l end
        TL.Font(l, "italic", 13.5)
        l:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
        l:SetText("The book")
        Row(n, "")
        b.open:ClearAllPoints()
        b.open:SetPoint("TOPLEFT", b, "TOPLEFT", lw - 2, -(yy - 21))
        b.open:SetScript("OnClick", function() if UI.OpenChronicle then UI.OpenChronicle(story) end end)
        b.open:Show()
    end
    for k = n + 1, #b.labels do b.labels[k]:Hide() end
    for k = n + 1, #b.values do b.values[k]:Hide() end
    local h = yy
    b:SetSize(W, h)
    VD.factsBlock, VD.factsY = b, y + 10
    VD.factsW = colW
    return y + 10 + h + 8, n
end

-- (Build 5) the picture steps that draw no picture: the page's own paper
VD.NO_PICTURE = { paper = true, parchment = true }
-- the most of the right page that may stand empty under a text-only card
VD.EMPTY_MAX = 1 / 3

function VD.DrawMoment(i)
    local card = VD.cards[i]
    local m = card and VD.MomentOf(card) or { facts = {}, voices = {}, where = {} }
    local month = VD.head.mode == "endgame"
    local y = 0
    local back
    y, back = Link(y, month and "Back to the month" or "Back to zone overview", function() VD.Choose(nil) end, true)
    VD.backLink = back and back.link
    local t = Block("title", MakeTitle, y + 4)
    TL.Font(t.text, "title", 22)
    t.text:SetText(tostring(card.title or ""))
    local th = math.ceil(N(t.text:GetStringHeight(), 24))
    local stampStyle = card.first and "first" or (card.arc == "mark" and "marked") or nil
    t:SetSize(W, math.max(th, stampStyle and 30 or th))
    local stamp = FirstStamp(t, stampStyle)
    y = y + 4 + math.max(th, stampStyle and 30 or th) + 2
    local w = m.where or {}
    local whereLine = {}
    if w.sub then whereLine[#whereLine + 1] = Cap(w.sub) end
    local when = VD.When(w.at or card.at)
    if when then whereLine[#whereLine + 1] = when end
    local visitLine
    local lv = tonumber(w.lv or card.lv)
    if month then
        visitLine = lv and ("Level " .. lv) or nil
    else
        local v = tonumber(w.visit or card.visit) or 1
        visitLine = Cap(VD.ORD[v] or ("visit " .. v)) .. " visit" .. (lv and (", level " .. lv) or "")
    end
    y = Words(y, table.concat(whereLine, ", ") .. (visitLine and ("\n" .. visitLine) or ""), "italic", 15, "LEFT") + 8
    -- the picture
    hero:ClearAllPoints()
    hero:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
    hero:Show()
    RR.AddBlock(hero)
    hero.mapId = VD.head.mapId
    local step = VP.Hero(hero, card, m, VD.vol)
    local noPicture = VD.NO_PICTURE[tostring(step)] and true or false
    -- a settled score's seal comes down the first time its moment is opened
    -- (on a picture: with no picture there is nowhere for it to land, and it
    -- waits for a moment that has one)
    local seal = "none"
    if card.arc == "settled" and not noPicture and ns.FX and ns.FX.WaxSeal then
        hero.seal:Show()
        local key = "card:" .. tostring(card.id)
        local seen = VD.IsGift() or (ns.VolumeSealSeen and ns.VolumeSealSeen(VD.vol, key))
        hero.seal:SetFrameLevel(hero:GetFrameLevel() + 10)
        ns.FX.WaxSeal(hero.seal, "revenge", nil, { size = 76, still = seen and true or nil })
        if not seen and ns.VolumeSealDown then ns.VolumeSealDown(VD.vol, key) end
        seal = seen and "still" or "came down"
    else
        hero.seal:Hide()
    end
    -- (Build 5) a moment with no picture closes the picture's space: the
    -- words move up and take the room
    local heroAt = y
    if noPicture then
        hero:Hide()
        hero.seal:Hide()
        VP.ReleaseHero(hero)
    else
        y = y + VP.HERO.h + 4
    end
    local nv, nf
    VD.voicesBlock, VD.factsBlock = nil, nil
    y, nv = DrawVoices(y, m, card)
    y, nf = DrawFacts(y, m, card)
    -- (Build 5) under a text-only card the page is never left more than
    -- about a third empty: the words come down from the head into the room
    -- the picture left, as much as it takes and no more than half of it
    local pageH = N(VD.rightPage:GetHeight(), TL.RIGHT.h)
    local after = VD.IsGift() and 0 or 30
    local empty = pageH - (y + after)
    local pad = 0
    if noPicture and empty > pageH * VD.EMPTY_MAX then
        pad = math.floor(math.min(empty - pageH * VD.EMPTY_MAX, empty / 2) + 0.5)
        for _, pair in ipairs({ { VD.voicesBlock, VD.voicesY }, { VD.factsBlock, VD.factsY } }) do
            local b, by = pair[1], pair[2]
            if b and by then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(by + pad))
            end
        end
        y = y + pad
        empty = empty - pad
    end
    -- "Leave this out": a real No first (VD.AskLeaveOut)
    if not VD.IsGift() then
        y = Link(y + 6, "Leave this out", function() VD.AskLeaveOut() end, true) + 4
    end
    local emptyPct = math.max(0, math.floor((pageH - y) / math.max(1, pageH) * 100 + 0.5))
    VD.momentFit = { space = noPicture and "closed" or "open", emptyPct = emptyPct, pad = pad, heroAt = heroAt,
        likeGap = VD.likeGap }
    ns.Debug("ui", string.format("volume moment fit: card %s, picture %s (%s), space %s, words down %d, empty under text %d%%, likeness gap %s",
        tostring(card.id), tostring(step), noPicture and "none" or "drawn", VD.momentFit.space, pad, emptyPct, tostring(VD.likeGap or "-")))
    if ns.SelfCheckNote then
        ns.SelfCheckNote("volume moment fit", string.format("picture space %s, empty under text %d%%", VD.momentFit.space, emptyPct))
    end
    local hows = 0
    for _, r in ipairs(m.facts or {}) do if r.label == "How you met" then hows = hows + 1 end end
    VD.rightSeen = string.format("moment card %s (%s): picture %s %dx%d, seal %s, title stamp %s, %d lines said (%d emotes as actions), %d facts %d wide, no mini map; likeness %s; %d falls listed; how-you-met rows %d -> %d; %s",
        tostring(card.id), tostring(card.arc), tostring(step), N(hero:GetWidth()), N(hero:GetHeight()), seal, tostring(stamp),
        nv, VD.emoteSeen or 0, nf, N(VD.factsW), tostring(VD.likeSeen), VD.fallsSeen or 0, hows, math.min(hows, 1),
        VD.IsGift() and "a gift, read only" or "leave-out link")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("volume moment", string.format("%s: picture %s, seal %s", tostring(card.arc), tostring(step), seal)) end
    return y
end


-- ---------------------------------------------------------
-- "Leave this out" (the mockup's bug 2): a small ask in the right page with
-- a real No; yes takes the moment's beats out of the volume through
-- ns.VolumeLeaveOut, and its card with them. Escape closes the desk, which
-- leaves everything in.
-- ---------------------------------------------------------
local rp = VD.rightPage
local leave = CreateFrame("Frame", nil, rp)
leave:SetSize(W - 20, 92)
leave:SetPoint("BOTTOM", rp, "BOTTOM", 0, 24)
leave:SetFrameLevel(rp:GetFrameLevel() + 30)
leave:EnableMouse(true)
leave:Hide()
Tex(leave, "slip-long.png", "BACKGROUND"):SetAllPoints()
leave.text = Text(leave, "italic", 15, "CENTER")
leave.text:SetPoint("TOP", 0, -14)
leave.text:SetWidth(W - 70)
leave.text:SetText("Leave this moment out of the book? It is taken out for good.")
leave.yes = TL.WordLink(leave, 120, 18, "Leave it out", function() VD.AnswerLeaveOut(true) end)
leave.yes:SetPoint("BOTTOMRIGHT", leave, "BOTTOM", -12, 14)
leave.no = TL.WordLink(leave, 110, 18, "Keep it", function() VD.AnswerLeaveOut(false) end)
leave.no:SetPoint("BOTTOMLEFT", leave, "BOTTOM", 12, 14)
leave.no.text:ClearAllPoints()
leave.no.text:SetPoint("LEFT", 2, 0)
leave.no.text:SetJustifyH("LEFT")
VD.leaveAsk = leave
ns.WatchFrame(leave, "volume leave-out ask")

function VD.HideLeaveOut() leave:Hide() leave.card = nil end
function VD.AskLeaveOut()
    local card = VD.sel and VD.cards and VD.cards[VD.sel]
    if not card or VD.IsGift() then return false end
    leave.card = card
    leave:Show()
    leave:Raise()
    ns.Debug("ui", string.format("volume leave-out ask: card %s (%s), %dx%d, shown %s", tostring(card.id), tostring(card.arc),
        N(leave:GetWidth()), N(leave:GetHeight()), tostring(leave:IsVisible())))
    return true
end
function VD.AnswerLeaveOut(yes)
    local card, vol = leave.card, VD.vol
    VD.HideLeaveOut()
    if not (yes and card and vol and ns.VolumeLeaveOut) then
        ns.Debug("ui", "volume leave-out ask: no, " .. tostring(card and card.id))
        return false
    end
    -- (the card goes; the page opens on the overview, drawn again by
    -- volumeChanged)
    VD.sel = nil
    local n = ns.VolumeLeaveOut(vol, card.beatIds) or 0
    ns.Debug("ui", string.format("volume leave-out ask: yes, card %s, %d beats left out", tostring(card.id), n))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("volume leave out", tostring(card.arc) .. ", " .. n .. " beats") end
    if UI.VolumeShown() and VD.vol == vol then
        if #(ns.VolumeCards(vol) or {}) == 0 then f:Hide() else VD.Draw(true) end
    end
    return n > 0
end
