local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The run ledger's spoils (1.1.0, Ledger v2; split from UI_TalePace.lua by
-- job): the best find on its pinned slip (1.4: it lies level, as every
-- overlay does; the slip is as wide as the column and keeps its picture's
-- shape: TL.SlipArt), its two facts (who and from where; Tale.HeroFact's
-- third, a small inked stamp at the corner), up to three more finds with a
-- dotted leader, "and N more finds"; with no find, the failover block
-- (words kept, moments remembered) under its own head. Every kind of
-- two-page tale. Nothing here is saved. In character the slip is a note
-- pinned in the margin of the clerk's ledger.
-- =========================================================
local N, Text, Tex = TL.N, TL.Text, TL.Tex
local ART = TL.ART
local R = TL.RIGHT
local right = TL.right
local T = ns.tale
local V = TL.V2
local v2 = TL.v2
local W = R.w - 8 - (TL.WAY_LANE or 0)  -- (Pass 1e: short of the Way Map tab's lane)
local Kicker, Solid, Leader, Width, HOT = TL.V2Kicker, TL.V2Solid, TL.V2Leader, TL.V2Width, TL.V2HOT
-- ---------------------------------------------------------
-- Zone 5: the spoils
-- ---------------------------------------------------------
local hero = CreateFrame("Button", nil, v2)
hero:SetSize(W, V.hero)
TL.heroSlip = hero
-- (1.4, package 2C) The slip lies level (the straight-on rule: no tilt
-- for looks). Its picture (512 x 128, a pin at the middle of its top) is
-- drawn in five pieces so it can be as wide as the column without
-- stretching: the two torn ends and the pin keep their own shape at the
-- slip's height, the plain paper between them takes up the rest.
TL.SLIP_TILT = 0
TL.SLIP_ART = { w = 512, h = 128, cut = { 0, 0.06, 0.44, 0.56, 0.94, 1 } }
hero.bg = {}
for i = 1, 5 do
    local t = hero:CreateTexture(nil, "BACKGROUND")
    t:SetTexCoord(TL.SLIP_ART.cut[i], TL.SLIP_ART.cut[i + 1], 0, 1)
    hero.bg[i] = t
end
-- lays the five pieces over the slip's box (inset 2); the ends and the pin
-- are as wide as their share of the picture at this height
function TL.SlipArt(file, w, h)
    local A = TL.SLIP_ART
    local k = h / A.h
    local endW = math.floor((A.cut[2] - A.cut[1]) * A.w * k + 0.5)
    local pinW = math.floor((A.cut[4] - A.cut[3]) * A.w * k + 0.5)
    local midW = math.max(0, (w - 2 * endW - pinW) / 2)
    local x = 0
    for i, wd in ipairs({ endW, midW, pinW, midW, endW }) do
        local t = hero.bg[i]
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", hero, "TOPLEFT", 2 + x, -2)
        t:SetSize(math.max(1, wd), h)
        if file then t:SetTexture(file) end
        t:SetShown(file ~= nil and wd > 0)
        x = x + wd
    end
    return { ends = endW, pin = pinW, paper = midW * 2, k = k }
end
hero.icon = hero:CreateTexture(nil, "ARTWORK")
hero.icon:SetSize(28, 28)
hero.icon:SetPoint("LEFT", 24, -2)
hero.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
-- (1.1.0: the square icon's corners stuck out past its ring: it is cut
-- round, and the round cut ends under the ring's brass, never past it;
-- the ring's opening is 0.65 of its width and its brass reaches 0.91)
hero.round = false
if hero.CreateMaskTexture and hero.icon.AddMaskTexture then
    pcall(function()
        local m = hero:CreateMaskTexture()
        m:SetAllPoints(hero.icon)
        m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        hero.icon:AddMaskTexture(m)
        hero.round = true
    end)
end
-- (with no round cut, the whole square fits inside the opening)
if not hero.round then hero.icon:SetSize(17, 17) end
hero.rim = Tex(hero, "rim-small.png", "OVERLAY")
hero.rim:SetSize(38, 38)
hero.rim:SetPoint("CENTER", hero.icon, "CENTER")
hero.letter = Text(hero, "title", 17, "CENTER")
hero.letter:SetPoint("CENTER", hero.icon, "CENTER")
hero.name = Text(hero, "title", 17)
hero.name:SetPoint("TOPLEFT", 70, -14)
hero.name:SetWidth(W - 70 - 22)
hero.name:SetWordWrap(false)
hero.from = Text(hero, "body", 15)
hero.from:SetPoint("TOPLEFT", hero, "TOPLEFT", 70, -35)
hero.from:SetHeight(19)
hero.from:SetWordWrap(false)
-- (the one fact, as a small inked stamp at the slip's corner)
hero.fact = Text(hero, "italic", 13.5, "CENTER")
hero.fact:SetPoint("BOTTOMRIGHT", hero, "BOTTOMRIGHT", -24, 10)
hero.fact:SetWordWrap(false)
hero.fact:SetTextColor(0.557, 0.227, 0.078)
hero.box = {}
for i = 1, 4 do
    local t = Solid(hero, "ARTWORK", { 0.557, 0.227, 0.078, 0.6 })
    hero.box[i] = t
end
hero.box[1]:SetPoint("BOTTOMLEFT", hero.fact, "TOPLEFT", -5, 2)
hero.box[1]:SetPoint("BOTTOMRIGHT", hero.fact, "TOPRIGHT", 5, 2)
hero.box[1]:SetHeight(1)
hero.box[2]:SetPoint("TOPLEFT", hero.fact, "BOTTOMLEFT", -5, -2)
hero.box[2]:SetPoint("TOPRIGHT", hero.fact, "BOTTOMRIGHT", 5, -2)
hero.box[2]:SetHeight(1)
hero.box[3]:SetPoint("TOPRIGHT", hero.box[1], "TOPLEFT", 0, 0)
hero.box[3]:SetPoint("BOTTOMRIGHT", hero.box[2], "BOTTOMLEFT", 0, 0)
hero.box[3]:SetWidth(1)
hero.box[4]:SetPoint("TOPLEFT", hero.box[1], "TOPRIGHT", 0, 0)
hero.box[4]:SetPoint("BOTTOMLEFT", hero.box[2], "BOTTOMRIGHT", 0, 0)
hero.box[4]:SetWidth(1)
local function ItemEnter(self)
    local it = self.item
    if not it then return end
    if it.link and UI.ItemTip(self, "ANCHOR_RIGHT", it.link, it.who and { it.who .. "'s" } or nil) then return end
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("|cff" .. (ns.QUALITY_HEX[it.q] or "ffffff") .. tostring(it.name) .. "|r")
    if it.who then GameTooltip:AddLine(it.who .. "'s", 0.62, 0.62, 0.62) end
    GameTooltip:Show()
end
local function ItemLeave() UI.HideItemTip() if GameTooltip then GameTooltip:Hide() end end
local function ItemClick(self)
    local link = self.item and self.item.link
    if link and link:find("|Hitem:", 1, true) and HandleModifiedItemClick then pcall(HandleModifiedItemClick, link) end
end
hero:SetScript("OnEnter", ItemEnter)
hero:SetScript("OnLeave", ItemLeave)
hero:SetScript("OnClick", ItemClick)
TL.ItemEnter, TL.ItemLeave, TL.ItemClick = ItemEnter, ItemLeave, ItemClick
TL.smallSpoils = {}
for i = 1, V.smallMax do
    local sp = CreateFrame("Button", nil, v2)
    sp:SetSize(W - 4, V.small)
    sp.hl = Solid(sp, "BACKGROUND", HOT)
    sp.hl:SetAllPoints()
    sp.hl:Hide()
    sp.name = Text(sp, "title", 14.5)
    sp.name:SetPoint("LEFT", 0, 0)
    sp.name:SetWordWrap(false)
    sp.from = Text(sp, "italic", 14, "RIGHT")
    sp.from:SetPoint("RIGHT", 0, 0)
    sp.from:SetWordWrap(false)
    sp.leader = Leader(sp)
    sp.leader:SetPoint("LEFT", sp.name, "RIGHT", 4, -2)
    sp.leader:SetPoint("RIGHT", sp.from, "LEFT", -4, -2)
    sp:SetScript("OnEnter", function(self) self.hl:Show() TL.ItemEnter(self) end)
    sp:SetScript("OnLeave", function(self) self.hl:Hide() TL.ItemLeave(self) end)
    sp:SetScript("OnClick", function(self) TL.ItemClick(self) end)
    sp:Hide()
    TL.smallSpoils[i] = sp
end
TL.v2Lower = Text(v2, "body", 15)
TL.v2Lower:SetWidth(R.w - 20)
if TL.v2Lower.SetSpacing then TL.v2Lower:SetSpacing(3) end
if TL.v2Lower.SetMaxLines then TL.v2Lower:SetMaxLines(6) end
local INK = ns.QUALITY_INK
local function ItemName(it)
    local title = tostring(it.name or "")
    if title == "" or title == "?" then title = "A find from the road" end
    it.name = title
    return title
end
function TL.LayHero(tale, y)
    y = y or TL.heroY or 400
    TL.heroY = y
    local k = Kicker("spoils", "Spoils")
    hero:Hide()
    for _, s in ipairs(TL.smallSpoils) do s:Hide() end
    TL.v2Lower:Hide()
    TL.heroSeen = nil
    local spoils = tale.spoils or {}
    if #spoils == 0 then
        local lines = {}
        for _, r in ipairs(type(tale.page2Rows) == "table" and tale.page2Rows or {}) do
            if type(r) == "table" and type(r.line) == "string" and r.line ~= "" then lines[#lines + 1] = r.line end
        end
        if #lines == 0 or not tale.page2Head then k.Hide() return 0 end
        k.Place(y, tostring(tale.page2Head))
        TL.v2Lower:ClearAllPoints()
        TL.v2Lower:SetPoint("TOPLEFT", v2, "TOPLEFT", 8, -(y + V.kicker + 2))
        TL.v2Lower:SetText(table.concat(lines, "\n"))
        TL.v2Lower:Show()
        TL.heroSeen = "words " .. #lines
        return V.kicker + 2 + N(TL.v2Lower:GetStringHeight(), 0) + 2
    end
    k.Place(y)
    local it = spoils[1]
    local art = TL.V2Art("slip")
    hero:SetSize(W, V.hero)
    local cut = TL.SlipArt(art, W - 4, V.hero - 4)
    hero.item = it
    hero.icon:SetTexture(it.icon or (ART .. "ink-wash.png"))
    local hex = (tonumber(it.q) or 1) >= 2 and ns.QUALITY_HEX[it.q] or nil
    if hero.rim.SetDesaturated then hero.rim:SetDesaturated(hex ~= nil) end
    if hex then hero.rim:SetVertexColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255)
    else hero.rim:SetVertexColor(1, 1, 1) end
    local ink = INK[it.q] or INK[1]
    local title = ItemName(it)
    hero.letter:SetText(it.icon and "" or ("|cff" .. ink .. (title:match("%a") or "?"):upper() .. "|r"))
    hero.name:SetText("|cff" .. ink .. title .. "|r")
    local from = T.HeroFrom(it)
    hero.from:SetText(from and ("|cff" .. TL.MUTED .. from .. "|r") or "")
    -- (a third fact only when there is one; never a slogan)
    local fact = T.HeroFact(it)
    hero.fact:SetText(fact or "")
    hero.fact:SetShown(fact ~= nil)
    for _, t in ipairs(hero.box) do t:SetShown(fact ~= nil) end
    hero.from:SetWidth(W - 70 - 22 - (fact and (Width(hero.fact) + 34) or 0))
    hero:ClearAllPoints()
    hero:SetPoint("TOPLEFT", v2, "TOPLEFT", 0, -(y + V.kicker))
    hero:Show()
    local yy = y + V.kicker + V.hero + 4
    local smalls = 0
    for i = 2, math.min(#spoils, V.smallMax + 1) do
        local s = TL.smallSpoils[i - 1]
        local o = spoils[i]
        s.item = o
        s.name:SetText("|cff" .. (INK[o.q] or INK[1]) .. ItemName(o) .. "|r")
        local f = T.HeroFrom(o)
        s.from:SetText(f and ("|cff" .. TL.MUTED .. f .. "|r") or "")
        -- (Pass 1e: never dots. The find's name whole first; where it
        -- comes from takes what is left, or stands down whole)
        local nw = Width(s.name) + 2
        s.name:SetWidth(nw)
        local fw = Width(s.from) + 2
        local fits = f and (W - 4 - nw - 16) >= fw
        if not fits then s.from:SetText("") fw = 0 end
        s.from:SetWidth(math.max(fw, 1))
        s.leader:SetShown(fits and (W - 4 - nw - fw) > 16 or false)
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", v2, "TOPLEFT", 4, -yy)
        s:Show()
        yy = yy + V.small
        smalls = smalls + 1
    end
    -- (1.4: finds the page folded away are counted in "and N more finds")
    local folded = math.max(0, math.min(#spoils - 1, #TL.smallSpoils) - smalls)
    local more = N(tale.moreSpoils, 0) + folded
    local m = TL.moreSpoils
    m:SetParent(more > 0 and v2 or right)
    m:ClearAllPoints()
    m:SetPoint("TOPRIGHT", v2, "TOPRIGHT", -4, -yy)
    m.text:SetText(more > 0 and ("|cff" .. TL.MUTED .. "and " .. more .. " more " .. (more == 1 and "find" or "finds") .. "|r") or "")
    m:SetShown(more > 0)
    if more > 0 then yy = yy + 15 end
    TL.heroSeen = string.format("hero %s tilt %s, slip %dx%d (ends %d, pin %d at x%.2f), from '%s' %s w%d, %d more, %d linked, fact %s", tostring(it.q), (N(TL.SLIP_TILT, 0) == 0 and "level" or tostring(TL.SLIP_TILT)),
        math.floor(N(hero:GetWidth(), 0)), math.floor(N(hero:GetHeight(), 0)), cut.ends, cut.pin, cut.k, tostring(from or "none"),
        hero.from:IsShown() and "shown" or "hidden", math.floor(N(hero.from:GetWidth(), 0)), smalls, more, tostring(fact or "none"))
    TL.heroSeen = TL.heroSeen .. string.format(", icon %dpx %s in ring %dpx", math.floor(N(hero.icon:GetWidth(), 0)),
        hero.round and "cut round" or "square", math.floor(N(hero.rim:GetWidth(), 0)))
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("spoil icon in ring", string.format("hero icon %d %s, ring %d (opening %d)", math.floor(N(hero.icon:GetWidth(), 0)),
            hero.round and "round" or "square", math.floor(N(hero.rim:GetWidth(), 0)), math.floor(N(hero.rim:GetWidth(), 0) * 0.646)))
    end
    return yy - y
end


-- an icon the game looked up late draws the spoils again: on the run
-- ledger that is the hero slip, never the older page's finds
do
    local LayOld = TL.LaySpoils
    function TL.LaySpoils(tale, y)
        if v2:IsShown() and type(tale) == "table" and tale.ledger then return TL.LayHero(tale) end
        return LayOld(tale, y)
    end
end
