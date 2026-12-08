local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- A BOOK'S COVER FACE (0.8.3, the author: "when you open a book it looks
-- like this, it should be the same exactly"): what lies on the painted
-- front cover at any size, for the open book (UI_BookCovers.lua) and for
-- a book standing on the Library shelf (UI_ShelfClose.lua):
--  * the place's picture pressed in gold under the title plate (not a
--    colour picture laid on top);
--  * under the iron bands, the plate set a little lower so the title
--    stands clear of the band.
-- The numbers are the book theme's `plateDrop`, `plateText` and `stamp`.
-- Clients without mask textures keep the plate where it is painted and
-- show the stamp unmasked.
-- =========================================================
local F = {}
UI.coverFace = F
local T = UI.BOOK_THEME

local function Tint(tex, r, g, b)
    -- (a piece lit with the room goes through the room's light)
    if tex.rpcZone and UI.room and UI.room.Tint then UI.room.Tint(tex, r, g, b) else tex:SetVertexColor(r, g, b) end
end

local function Mask(parent, file, tex)
    if not parent.CreateMaskTexture or not tex.AddMaskTexture then return nil end
    local ok, m = pcall(parent.CreateMaskTexture, parent)
    if not ok or not m then return nil end
    if not pcall(m.SetTexture, m, UI.BookArt(file), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then return nil end
    if not pcall(tex.AddMaskTexture, tex, m) then return nil end
    return m
end

-- Creates the face's pieces on `parent` (the cover's own frame).
-- o.under = { layer, sub }: just over the leather and under the look;
-- o.over = { layer, sub }: over the look; o.zone: lit with the room.
function F.Make(parent, o)
    local face = { parent = parent, zone = o.zone }
    local ul, us = o.under[1], o.under[2]
    local ol, os_ = o.over[1], o.over[2]
    face.patch = parent:CreateTexture(nil, ul, nil, us)
    face.plate = parent:CreateTexture(nil, ul, nil, us + 1)
    face.patchMask = Mask(parent, T.plateDrop.mask, face.patch)
    face.plateMask = face.patchMask and Mask(parent, T.plateDrop.mask, face.plate)
    face.halo = parent:CreateTexture(nil, ol, nil, os_)
    face.halo:SetTexture(T.stamp.halo)
    face.under = parent:CreateTexture(nil, ol, nil, os_ + 1)
    face.under:SetTexture(UI.BookArt(T.stamp.mask))
    face.icon = parent:CreateTexture(nil, ol, nil, os_ + 2)
    face.iconMask = Mask(parent, T.stamp.mask, face.icon)
    face.shade = parent:CreateTexture(nil, ol, nil, os_ + 3)
    face.shade:SetTexture(UI.BookArt(T.stamp.shade))
    face.rim = parent:CreateTexture(nil, ol, nil, os_ + 4)
    face.rim:SetTexture(UI.BookArt(T.stamp.rim))
    face.all = { face.patch, face.plate, face.halo, face.under, face.icon, face.shade, face.rim }
    -- what fades with the cover's words (the stamp; the plate is leather)
    face.stamp = { face.halo, face.under, face.icon, face.shade, face.rim }
    if o.zone and UI.room and UI.room.Shade then
        for _, t in ipairs(face.all) do UI.room.Shade(t, o.zone) end
    end
    F.Hide(face)
    return face
end

function F.Hide(face)
    for _, t in ipairs(face.all) do t:Hide() end
    face.dropped, face.stamped = false, false
end

-- Fades the face with its cover's words (`a`: 1 at rest, 0 gone): each
-- piece keeps its own strength
function F.Fade(face, a)
    local St = T.stamp
    for _, t in ipairs(face.all) do t:SetAlpha(a) end
    face.halo:SetVertexColor(0, 0, 0, St.haloAlpha * a)
    face.icon:SetAlpha(St.alpha * a)
end

-- Is the plate set lower under this look (a look's picture name)?
function F.Drops(face, look)
    return (look and T.plateDrop.looks[look] and face.plateMask) and true or false
end

-- Lays the face on a cover `w` by `h`: `cover` an entry of the theme's
-- covers, `look` the picture lying over it (or nil), `icon` the place's
-- picture (nil: no stamp). `o` (the open book's large cover): o.size, the
-- stamp's size as a share of the usual; o.minTop, how far down the cover
-- (pixels) the stamp's top may start, clear of the words above it.
-- Returns where the title's box is: its middle (from the cover's left,
-- from its top), its width and its height.
function F.Dress(face, cover, look, icon, w, h, o)
    local P, D, St = T.plate, T.plateDrop, T.stamp
    local drop = F.Drops(face, look) and D.by or 0
    face.dropped = drop > 0
    if face.dropped and cover.back then
        local c = D.cut
        local function Lay(tex, file, mask, dy)
            tex:SetTexture(UI.BookArt(file))
            tex:SetTexCoord(c[1], c[3], c[2], c[4])
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", face.parent, "TOPLEFT", w * c[1], -h * (c[2] + dy))
            tex:SetSize(w * (c[3] - c[1]), h * (c[4] - c[2]))
            mask:ClearAllPoints()
            mask:SetAllPoints(tex)
            tex:Show()
        end
        Lay(face.patch, cover.back, face.patchMask, 0)
        Lay(face.plate, cover.file, face.plateMask, drop)
    else
        face.patch:Hide()
        face.plate:Hide()
        face.dropped = false
        drop = 0
    end
    if icon then
        local size = w * St.size * (o and o.size or 1)
        local cy = h * (St.y + (face.dropped and St.lowY or 0))
        if o and o.minTop then cy = math.max(cy, o.minTop + size / 2) end
        local function At(tex, k)
            tex:ClearAllPoints()
            tex:SetSize(size * k, size * k)
            tex:SetPoint("CENTER", face.parent, "TOPLEFT", w / 2, -cy)
            tex:Show()
        end
        At(face.halo, St.haloSize)
        face.halo:SetVertexColor(0, 0, 0, St.haloAlpha)
        At(face.under, 1)
        local col = cover.color or { 0.2, 0.12, 0.08 }
        Tint(face.under, col[1] * St.under * 1.6, col[2] * St.under * 1.6, col[3] * St.under * 1.6)
        At(face.icon, 1)
        face.icon:SetTexture(icon)
        -- (our own pictures carry a gold frame: only their inside is pressed)
        local l, r, t, b = ns.IconCoords(icon)
        if l == 0 and r == 1 then l, r, t, b = St.crop[1], St.crop[2], St.crop[1], St.crop[2] end
        face.icon:SetTexCoord(l, r, t, b)
        if face.icon.SetDesaturation then pcall(face.icon.SetDesaturation, face.icon, 1) end
        Tint(face.icon, St.gold[1] * 1.25, St.gold[2] * 1.25, St.gold[3] * 1.25)
        face.icon:SetAlpha(St.alpha)
        if face.iconMask then
            face.iconMask:ClearAllPoints()
            face.iconMask:SetAllPoints(face.icon)
        end
        At(face.shade, 1)
        At(face.rim, St.rimSize)
        face.stamped = true
    else
        for _, t in ipairs(face.stamp) do t:Hide() end
        face.stamped = false
    end
    local X = T.plateText
    return w * (P[1] + P[3] / 2), h * (P[2] + drop + P[4] / 2), w * P[3] * X[1], h * P[4] * X[2]
end

-- Writes `text` in the plate's own face into a box `bw` by `bh`: as large
-- as fits in two lines, from `big` down to `small`; below that the title
-- keeps its first whole words (ns.ShortWords), never with "...". Returns the size and the text shown.
function F.FitTitle(fs, text, bw, bh, big, small)
    text = tostring(text or "")
    fs:SetWidth(bw)
    if fs.SetMaxLines then fs:SetMaxLines(2) end
    fs:SetWordWrap(true)
    local Width = UI.shelf and UI.shelf.TextWidth
    local function Lines(size)
        UI.BookFont(fs, "title", size)
        if not Width then return 1 end
        local lines, cur = 1, ""
        for word in text:gmatch("%S+") do
            local try = (cur == "") and word or (cur .. " " .. word)
            if Width(fs, try) <= bw then
                cur = try
            else
                if cur ~= "" then lines = lines + 1 end
                cur = word
                if Width(fs, word) > bw then return 99 end
            end
        end
        return lines
    end
    big = math.max(small, math.floor(big))
    for size = big, small, -1 do
        local n = Lines(size)
        if n <= 2 and n * size * 1.08 <= bh + 1 then
            fs:SetText(text)
            return size, text
        end
    end
    -- too long even at the smallest size: its whole words that fit
    -- (never "...")
    text = ns.ShortWords(text, function(t) text = t return Lines(small) <= 2 end)
    UI.BookFont(fs, "title", small)
    fs:SetText(text)
    return small, text
end
