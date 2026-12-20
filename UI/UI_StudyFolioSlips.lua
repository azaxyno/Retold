local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The desk journal's slips, their dress (Build 2, split from
-- UI_StudyFolio.lua by job): the cream fill, the 1-pixel edges and shadow,
-- the NEW pill on the left page, and on the right page each memory's
-- bronze accent bar and its round kind badge. The journal (UI_StudyFolio)
-- lays the words; this file only dresses the slip they lie on.
-- (Build 2b) The slip is one rounded 9-slice picture (Media/UI/folio-slip,
-- its 2-unit shadow outside the slip), a second copy over it under the
-- pointer; the flat fill, edges and shadow stay as the fallback when the
-- game refuses the slicing (said loud in a test build). Also here: the
-- left slips' ink icons, the hairline under each page's head and the
-- flourish that ends a quiet right page.
-- =========================================================
local ST = UI.study
local D = ST and ST.desk_
local FO = D and D.folio
if not FO then return end

-- (Build 2b) the left slips' ink icons, by the slip's kind (drawn by
-- Dev/art/make_recall_kinds.py; the zone takes the compass in sepia)
FO.ICONS = {
    run = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-book.png",
    grudge = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-grudge.png",
    find = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-find.png",
    moment = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-moment.png",
    zone = "Interface\\AddOns\\Retold\\Media\\Recall\\kind-zone.png",
}

function FO.Dress(b, side)
    b.fill = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.fill:SetAllPoints(b)
    b.edges = {}
    for i = 1, 4 do b.edges[i] = b:CreateTexture(nil, "BORDER", nil, 1) end
    b.edges[1]:SetPoint("TOPLEFT", b, "TOPLEFT") b.edges[1]:SetPoint("TOPRIGHT", b, "TOPRIGHT")
    b.edges[2]:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT") b.edges[2]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT")
    b.edges[3]:SetPoint("TOPLEFT", b, "TOPLEFT") b.edges[3]:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT")
    b.edges[4]:SetPoint("TOPRIGHT", b, "TOPRIGHT") b.edges[4]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT")
    -- the soft shadow: one pixel under the bottom edge, outside the slip
    b.shadow = b:CreateTexture(nil, "BACKGROUND", nil, 0)
    b.shadow:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 1, 0)
    b.shadow:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 1, 0)
    b.shadow:SetColorTexture(FO.SHADOW[1], FO.SHADOW[2], FO.SHADOW[3], FO.SHADOW[4])
    FO.Round(b)
    if side == "left" then
        b.pill = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.pill:Hide()
        -- (Build 2b) the slip's small ink icon before its lead
        b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.icon:Hide()
    elseif side == "right" then
        -- (Build 2) a memory's bronze accent bar, inside the border, the
        -- slip's full height
        b.bar = b:CreateTexture(nil, "BORDER", nil, 2)
        b.bar:SetColorTexture(FO.BAR[1], FO.BAR[2], FO.BAR[3], FO.BAR[4])
        b.bar:Hide()
        -- and its round kind badge, at the left of the head row
        b.badge = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.badge:Hide()
    end
end

-- (Build 2b) the rounded slip: one 9-slice picture laid 2 units past the
-- slip's right and bottom (its shadow), and its lit copy; b.rounded says
-- whether the game took it, else the flat dress stays
local function Slice(t)
    local ok, took = pcall(t.SetTexture, t, FO.SLICE)
    if not ok or took == false then return false, "picture did not load" end
    if not t.SetTextureSliceMargins then return false, "no slicing in this client" end
    local m = FO.SLICE_MARGINS
    local ok2, err = pcall(t.SetTextureSliceMargins, t, m[1], m[2], m[3], m[4])
    if not ok2 then return false, "slicing refused: " .. tostring(err) end
    if t.SetTextureSliceMode then pcall(t.SetTextureSliceMode, t, 0) end
    t:ClearAllPoints()
    return true
end
function FO.Round(b)
    b.slice = b:CreateTexture(nil, "BACKGROUND", nil, 2)
    b.sliceLit = b:CreateTexture(nil, "BACKGROUND", nil, 3)
    local ok, why = Slice(b.slice)
    if ok then ok, why = Slice(b.sliceLit) end
    b.rounded = ok and true or false
    b.roundWhy = why
    if ok then
        for _, t in ipairs({ b.slice, b.sliceLit }) do
            t:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
            t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", FO.SLICE_SHADOW, -FO.SLICE_SHADOW)
        end
        b.fill:Hide() b.shadow:Hide()
        for _, t in ipairs(b.edges) do t:Hide() end
        b.sliceLit:Hide()
    else
        b.slice:Hide() b.sliceLit:Hide()
        FO.flatWhy = why
        if D.Loud and not FO.flatSaid then
            FO.flatSaid = true
            D.Loud("desk journal: the rounded slip fell back to the flat one (" .. tostring(why) .. ")")
        end
    end
end

-- one real (physical) pixel in units for a region
function FO.OnePx(region)
    local k = ST.RealK and ST.RealK(region or FO.frame) or 1
    return 1 / math.max(0.05, k)
end

-- the slip's look: lit (under the pointer) or not
function FO.Tone(b, lit)
    if b.rounded then
        -- the picture holds its own fill and border; under the pointer its
        -- copy lies over it, so both read fuller and stay rounded
        if lit then b.sliceLit:Show() else b.sliceLit:Hide() end
        b.fillA = lit and 1 - (1 - FO.SLIP[4]) ^ 2 or FO.SLIP[4]
        b.edgeA = lit and 1 - (1 - FO.EDGE[4]) ^ 2 or FO.EDGE[4]
        return
    end
    local fa = lit and FO.SLIP_HOVER or FO.SLIP[4]
    local ea = lit and FO.EDGE_HOVER or FO.EDGE[4]
    local dk = lit and FO.EDGE_DARK or 1
    b.fill:SetColorTexture(FO.SLIP[1], FO.SLIP[2], FO.SLIP[3], fa)
    for _, t in ipairs(b.edges) do t:SetColorTexture(FO.EDGE[1] * dk, FO.EDGE[2] * dk, FO.EDGE[3] * dk, ea) end
    b.fillA, b.edgeA = fa, ea
end

-- the edges and the shadow at one real pixel (never 2, never half)
function FO.Edges(b)
    local px = FO.OnePx(b)
    if b.rounded then b.edgePx = px return end
    b.edges[1]:SetHeight(px) b.edges[2]:SetHeight(px)
    b.edges[3]:SetWidth(px) b.edges[4]:SetWidth(px)
    if b.shadow then
        b.shadow:SetHeight(px)
        b.shadow:ClearAllPoints()
        b.shadow:SetPoint("TOPLEFT", b, "BOTTOMLEFT", px, 0)
        b.shadow:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", px, 0)
    end
    b.edgePx = px
    for _, t in ipairs(b.edges) do
        if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, true) end
    end
end

-- ---------------------------------------------------------
-- The left page's NEW pill
-- ---------------------------------------------------------
-- the NEW pill (or none); returns the lead's indent
-- (Build 2b) the lead's indent: the NEW pill where it leads, else the
-- slip's ink icon (none for an unknown kind or a picture that did not load)
function FO.LeadIndent(b, s)
    local indent = FO.Pill(b, s)
    if indent > 0 or not b.icon then
        if b.icon then b.icon:Hide() b.iconKind = nil end
        return indent
    end
    return FO.Icon(b, s.kind, FO.PADX, (FO.padY or FO.PADY) + 1)
end

function FO.Pill(b, s)
    local _, _, pill = FO.Sizes()
    if s.new then
        FO.Set(b.new, FO.FACE.pill, pill, FO.CREAM, FO.WORDS.new, 200, 1)
        local nw = math.floor(FO.OneLineWidth(b.new) + 8 + 0.5)
        b.new:SetWidth(nw)
        b.pill:ClearAllPoints()
        b.pill:SetPoint("TOPLEFT", b, "TOPLEFT", FO.PADX, -((FO.padY or FO.PADY) + 1))
        b.pill:SetSize(nw, (b.new.units or pill) * 1.2)
        b.pill:SetColorTexture(FO.PILL[1], FO.PILL[2], FO.PILL[3], FO.PILL[4])
        b.new:ClearAllPoints()
        b.new:SetPoint("CENTER", b.pill, "CENTER", 0, 0)
        b.pill:Show() b.new:Show()
        return nw + 5
    end
    b.pill:Hide() b.new:Hide()
    return 0
end

-- ---------------------------------------------------------
-- The right page's bar and badge (Build 2)
-- ---------------------------------------------------------
-- the bar inside the slip's left border, its full height
function FO.Bar(b)
    if not b.bar then return 0 end
    local px = b.edgePx or FO.OnePx(b)
    b.bar:ClearAllPoints()
    -- (Build 2b) its ends inset, inside the rounded edge
    b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", px, -FO.BAR_INSET)
    b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", px, FO.BAR_INSET)
    b.barInset = FO.BAR_INSET
    b.bar:SetWidth(FO.BAR_W)
    b.bar:Show()
    return FO.BAR_W
end

-- the round badge of a memory's kind at (x, -y) of the slip; returns the
-- room it takes on the head row (0 when there is no badge: an unknown kind,
-- or a picture the game could not load, said loud in a test build)
-- one small picture of a slip (badge or icon), guarded; returns the room
-- it takes on its row, or 0
local function Pic(t, path, size, kind, what, b, x, y)
    if not path then t:Hide() return 0 end
    local ok, took = pcall(t.SetTexture, t, path)
    if not ok or took == false then
        t:Hide()
        if D.Loud then D.Loud("desk journal: the " .. tostring(kind) .. " " .. what .. " picture did not load (" .. path .. ")") end
        return 0
    end
    t:SetVertexColor(1, 1, 1, 1)
    t:SetSize(size, size)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", b, "TOPLEFT", x, -y)
    t:Show()
    return size + 4
end
function FO.Badge(b, kind, x, y)
    if not b.badge then return 0 end
    local room = Pic(b.badge, kind and FO.BADGES[kind] or nil, FO.BADGE, kind, "badge", b, x, y)
    b.badgeKind = room > 0 and kind or nil
    return room
end
-- (Build 2b) a left slip's ink icon, by its kind
function FO.Icon(b, kind, x, y)
    local room = Pic(b.icon, kind and FO.ICONS[kind] or nil, FO.ICON, kind, "icon", b, x, y)
    b.iconKind = room > 0 and kind or nil
    return room
end

-- ---------------------------------------------------------
-- The hairline under a page's head, and the quiet page's flourish (Build 2b)
-- ---------------------------------------------------------
-- one real pixel, flat, the column's width at `y`; returns the y under it
function FO.Rule(page, margin, y, w)
    local t = page.rule
    if not t then
        t = page:CreateTexture(nil, "ARTWORK", nil, 1)
        page.rule = t
    end
    local px = FO.OnePx(page)
    t:SetColorTexture(FO.RULE[1], FO.RULE[2], FO.RULE[3], FO.RULE[4])
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", page, "TOPLEFT", margin, -y)
    t:SetSize(math.max(1, w), px)
    if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, true) end
    t:Show()
    page.ruleShown = true
    return y + px
end

-- the flourish centred in the column at `y` when it fits above `bottom`;
-- returns the y under it, or nil and why
function FO.Flourish(page, margin, y, w, bottom)
    local t = page.flourish
    if not t then
        t = page:CreateTexture(nil, "ARTWORK", nil, 1)
        page.flourish = t
    end
    t:Hide()
    local fw, fh = FO.FLOURISH_SIZE[1], FO.FLOURISH_SIZE[2]
    if y + fh > bottom then return nil, "no room" end
    local ok, took = pcall(t.SetTexture, t, FO.FLOURISH)
    if not ok or took == false then
        if D.Loud then D.Loud("desk journal: the flourish picture did not load (" .. FO.FLOURISH .. ")") end
        return nil, "picture did not load"
    end
    fw = math.min(fw, w)
    t:SetVertexColor(1, 1, 1, FO.FLOURISH_A)
    t:SetSize(fw, fh)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", page, "TOPLEFT", margin + math.floor((w - fw) / 2), -y)
    t:Show()
    FO.Box(page == FO.left and "left" or "right", "flourish", margin + math.floor((w - fw) / 2), y, fw, fh)
    return y + fh
end
