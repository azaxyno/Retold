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
-- 1.4 (Build 3b): a caller may set the emblem into its kind's open bezel
-- (o.bezel, the theme's `bezels`): the bezel takes the brass rim's place
-- (the same texture, no new sublevel), drawn as painted, and the face's
-- own shade is hidden under it (the bezel carries its inner shadow).
-- o.x moves the stamp's middle off the cover's half (a plain cover's board).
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

-- The game takes a texture's sublevel only from -8 to 7 and stops the
-- caller's file on any other (1.4 fix round 1: the stand's book asked for
-- 9). The face asks for up to `sub + 1` under and `sub + 5` over (Build
-- 2c: the emblem's lift), so a caller gives at most 6 under and 2 over;
-- anything past is held inside the range here, and said once in the
-- debug log.
F.SUB_MIN, F.SUB_MAX = -8, 7
F.UNDER_SPAN, F.OVER_SPAN = 1, 5
function F.Sub(n)
    n = math.floor(tonumber(n) or 0)
    local held = math.max(F.SUB_MIN, math.min(F.SUB_MAX, n))
    if held ~= n and not F.saidHeld then
        F.saidHeld = true
        ns.Debug("error", "cover face: sublevel " .. n .. " held at " .. held .. " (UI_CoverFace.lua)")
    end
    return held
end
-- a base `sub` moved down so `sub + span` stays inside the range
local function Base(sub, span)
    sub = math.floor(tonumber(sub) or 0)
    if sub + span > F.SUB_MAX then
        F.Sub(sub + span)
        sub = F.SUB_MAX - span
    end
    return math.max(F.SUB_MIN, sub)
end

-- (Build 3b) sets a picture of the book and says whether the game took it:
-- the game answers false for a file it cannot load; a test build says so in
-- one red chat line (once per file), a release only logs it. No answer at
-- all (the harness) counts as loaded.
local loudSaid = {}
function F.Loud(msg)
    msg = tostring(msg)
    ns.Debug("error", "cover face: " .. msg)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("cover art error", msg) end
    if loudSaid[msg] or not (ns.IsTestBuild and ns.IsTestBuild()) then return end
    loudSaid[msg] = true
    local cf = DEFAULT_CHAT_FRAME
    if cf and cf.AddMessage then pcall(cf.AddMessage, cf, "|cffff2020Retold test build - " .. msg .. "|r") end
end
function F.SetArt(tex, file, what)
    local A, ok, r = ns.Art, nil, nil
    if A and A.SetTex then
        r = A.SetTex(tex, file, what)
        ok = true
    else
        ok, r = pcall(tex.SetTexture, tex, file)
    end
    local loaded = ok and r ~= false
    if not loaded then F.Loud(tostring(what) .. ": " .. tostring(file) .. " did not load (UI_CoverFace.lua)") end
    return loaded
end

-- Creates the face's pieces on `parent` (the cover's own frame).
-- o.under = { layer, sub }: just over the leather and under the look;
-- o.over = { layer, sub }: over the look; o.zone: lit with the room.
function F.Make(parent, o)
    local face = { parent = parent, zone = o.zone }
    local ul, us = o.under[1], Base(o.under[2], F.UNDER_SPAN)
    local ol, os_ = o.over[1], Base(o.over[2], F.OVER_SPAN)
    face.patch = parent:CreateTexture(nil, ul, nil, F.Sub(us))
    face.plate = parent:CreateTexture(nil, ul, nil, F.Sub(us + 1))
    face.patchMask = Mask(parent, T.plateDrop.mask, face.patch)
    face.plateMask = face.patchMask and Mask(parent, T.plateDrop.mask, face.plate)
    face.halo = parent:CreateTexture(nil, ol, nil, F.Sub(os_))
    face.halo:SetTexture(T.stamp.halo)
    face.under = parent:CreateTexture(nil, ol, nil, F.Sub(os_ + 1))
    face.under:SetTexture(UI.BookArt(T.stamp.mask))
    face.icon = parent:CreateTexture(nil, ol, nil, F.Sub(os_ + 2))
    face.iconMask = Mask(parent, T.stamp.mask, face.icon)
    -- (Build 2c) the same emblem again, added on top of itself, so a dark
    -- picture still reads bright under its gold
    face.lift = parent:CreateTexture(nil, ol, nil, F.Sub(os_ + 3))
    if face.lift.SetBlendMode then pcall(face.lift.SetBlendMode, face.lift, "ADD") end
    face.liftMask = Mask(parent, T.stamp.mask, face.lift)
    face.shade = parent:CreateTexture(nil, ol, nil, F.Sub(os_ + 4))
    face.shade:SetTexture(UI.BookArt(T.stamp.shade))
    face.rim = parent:CreateTexture(nil, ol, nil, F.Sub(os_ + 5))
    face.rim:SetTexture(UI.BookArt(T.stamp.rim))
    face.all = { face.patch, face.plate, face.halo, face.under, face.icon, face.lift, face.shade, face.rim }
    -- what fades with the cover's words (the stamp; the plate is leather)
    face.stamp = { face.halo, face.under, face.icon, face.lift, face.shade, face.rim }
    if o.zone and UI.room and UI.room.Shade then
        for _, t in ipairs(face.all) do UI.room.Shade(t, o.zone) end
    end
    F.Hide(face)
    return face
end

function F.Hide(face)
    for _, t in ipairs(face.all) do t:Hide() end
    face.dropped, face.stamped = false, false
    face.bezel, face.bezelLoaded = nil, nil
end

-- Fades the face with its cover's words (`a`: 1 at rest, 0 gone): each
-- piece keeps its own strength
function F.Fade(face, a)
    local St = T.stamp
    for _, t in ipairs(face.all) do t:SetAlpha(a) end
    face.halo:SetVertexColor(0, 0, 0, St.haloAlpha * a)
    face.icon:SetAlpha(St.alpha * a)
    face.lift:SetAlpha((St.lift or 0) * a)
end

-- Is the plate set lower under this look (a look's picture name)?
function F.Drops(face, look)
    return (look and T.plateDrop.looks[look] and face.plateMask) and true or false
end

-- Lays the face on a cover `w` by `h`: `cover` an entry of the theme's
-- covers, `look` the picture lying over it (or nil), `icon` the place's
-- picture (nil: no stamp). `o` (the open book's large cover): o.size, the
-- stamp's size as a share of the usual; o.minTop, how far down the cover
-- (pixels) the stamp's top may start, clear of the words above it; o.y
-- (Build 2c, the stand), the stamp's middle as a share of the height.
-- o.ground (the study's reading stand only): the disc inside the brass
-- ring takes `paper` and the emblem `ink`, the ring `brass` (Build 2c:
-- burnished gold on a darkened centre, as the mockup).
-- (Build 3b) o.bezel, "dungeon" | "raid" | "party" | "world": the emblem set
-- into that open bezel (in the rim's place, vertex colour 1, 1, 1, the
-- shade hidden, the halo grown to the theme's bezelHalo); o.x, the stamp's
-- middle as a share of the width (default the half). Neither given: as
-- before. face.bezel says which bezel lies (nil: the brass rim), and
-- face.bezelLoaded whether the game took its file.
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
        -- (o.y, the stand only: the stamp's middle as a share of the height)
        local cy = h * ((o and o.y) or (St.y + (face.dropped and St.lowY or 0)))
        if o and o.minTop then cy = math.max(cy, o.minTop + size / 2) end
        local cx = w * ((o and tonumber(o.x)) or 0.5)
        local bezelFile = o and o.bezel and T.bezels and T.bezels[o.bezel]
        local function At(tex, k)
            tex:ClearAllPoints()
            tex:SetSize(size * k, size * k)
            tex:SetPoint("CENTER", face.parent, "TOPLEFT", cx, -cy)
            tex:Show()
        end
        At(face.halo, bezelFile and (T.bezelHalo or St.haloSize) or St.haloSize)
        face.halo:SetVertexColor(0, 0, 0, St.haloAlpha)
        At(face.under, 1)
        local col = cover.color or { 0.2, 0.12, 0.08 }
        local G = o and o.ground
        if G then
            Tint(face.under, G.paper[1], G.paper[2], G.paper[3])
        else
            Tint(face.under, col[1] * St.under, col[2] * St.under, col[3] * St.under)
        end
        At(face.icon, 1)
        face.icon:SetTexture(icon)
        -- (our own pictures carry a gold frame: only their inside is pressed)
        local l, r, t, b = ns.IconCoords(icon)
        if l == 0 and r == 1 then l, r, t, b = St.crop[1], St.crop[2], St.crop[1], St.crop[2] end
        face.icon:SetTexCoord(l, r, t, b)
        if face.icon.SetDesaturation then pcall(face.icon.SetDesaturation, face.icon, 1) end
        local ink = G and G.ink or St.gold
        Tint(face.icon, ink[1], ink[2], ink[3])
        face.icon:SetAlpha(G and 1 or St.alpha)
        if G and not bezelFile then Tint(face.rim, G.brass[1], G.brass[2], G.brass[3]) else Tint(face.rim, 1, 1, 1) end
        face.grounded = G and true or false
        if face.iconMask then
            face.iconMask:ClearAllPoints()
            face.iconMask:SetAllPoints(face.icon)
        end
        -- (the lift: the same picture, crop and mask, added over it)
        At(face.lift, 1)
        face.lift:SetTexture(icon)
        face.lift:SetTexCoord(l, r, t, b)
        if face.lift.SetDesaturation then pcall(face.lift.SetDesaturation, face.lift, 1) end
        Tint(face.lift, ink[1], ink[2], ink[3])
        face.lift:SetAlpha(St.lift or 0)
        face.lift:SetShown((St.lift or 0) > 0)
        if face.liftMask then
            face.liftMask:ClearAllPoints()
            face.liftMask:SetAllPoints(face.lift)
        end
        if bezelFile then
            -- (the bezel in the rim's place; its own inner shadow, so no shade)
            face.bezelLoaded = F.SetArt(face.rim, UI.BookArt(bezelFile), "bezel " .. tostring(o.bezel))
            face.bezel = o.bezel
            face.shade:Hide()
            At(face.rim, T.bezelSize or St.rimSize)
        else
            face.rim:SetTexture(UI.BookArt(St.rim))
            face.bezel, face.bezelLoaded = nil, nil
            At(face.shade, 1)
            At(face.rim, St.rimSize)
        end
        face.stamped = true
    else
        for _, t in ipairs(face.stamp) do t:Hide() end
        face.stamped = false
        face.bezel, face.bezelLoaded = nil, nil
    end
    local X = T.plateText
    return w * (P[1] + P[3] / 2), h * (P[2] + drop + P[4] / 2), w * P[3] * X[1], h * P[4] * X[2]
end

-- Writes `text` in the plate's own face (or `face`, a kind of the book
-- theme's fonts) into a box `bw` by `bh`: as large as fits in two lines,
-- from `big` down to `small`; below that the title keeps its first whole
-- words (ns.ShortWords), never with "...". Build 2c: a line takes 1.18 of
-- its size (the tall letters need it), and after the word count the text
-- the game really drew is measured and the size stepped down while it is
-- wider or taller than the box. Returns the size, the text shown and
-- whether the whole title fitted.
F.LINE = 1.18
-- (1.4 polish) the answers kept by (text, box, sizes, face): a tab switch
-- lays the same titles again and measured each one word by word. Cleared
-- when a book face loads late, the UI scale changes, or it grows past
-- F.FIT_MAX answers. Only a whole answer the game drew is kept.
F.fitCache, F.fitCount, F.FIT_MAX = {}, 0, 600
function F.ForgetFits() F.fitCache, F.fitCount = {}, 0 end
if ns.Listen then ns.Listen("fontLoaded", F.ForgetFits) end
if ns.On then ns.On({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }, F.ForgetFits) end
local function Clock() return ns.perf and ns.perf.Clock and ns.perf.Clock() end
local function FitKey(text, bw, bh, big, small, face)
    return string.format("%s\001%.2f\001%.2f\001%s\001%s\001%s", text, tonumber(bw) or 0, tonumber(bh) or 0,
        tostring(big), tostring(small), face)
end
function F.FitTitle(fs, text, bw, bh, big, small, face)
    text = tostring(text or "")
    face = face or "title"
    local t0 = Clock()
    local key = FitKey(text, bw, bh, big, small, face)
    local hit = F.fitCache[key]
    if hit then
        fs:SetWidth(bw)
        if fs.SetMaxLines then fs:SetMaxLines(2) end
        fs:SetWordWrap(true)
        UI.BookFont(fs, face, hit[1])
        fs:SetText(hit[2])
        if t0 and ns.perf.Add then ns.perf.Add("FitTitle", (Clock() or t0) - t0, true) end
        return hit[1], hit[2], hit[3]
    end
    local size, shown, whole = F.FitTitleMeasured(fs, text, bw, bh, big, small, face)
    if F.fitCount >= F.FIT_MAX then F.ForgetFits() end
    F.fitCache[key] = { size, shown, whole }
    F.fitCount = F.fitCount + 1
    if t0 and ns.perf.Add then ns.perf.Add("FitTitle", (Clock() or t0) - t0) end
    return size, shown, whole
end
function F.FitTitleMeasured(fs, text, bw, bh, big, small, face)
    fs:SetWidth(bw)
    if fs.SetMaxLines then fs:SetMaxLines(2) end
    fs:SetWordWrap(true)
    local Helper = UI.shelf and UI.shelf.TextWidth
    local function Width(t)
        if Helper then
            local ok, w = pcall(Helper, fs, t)
            if ok and tonumber(w) then return w end
        end
        -- (no helper: the width the game draws the words at, on one line)
        local was = fs:GetText()
        fs:SetText(t)
        local w = tonumber(fs:GetStringWidth()) or 0
        fs:SetText(was)
        return w
    end
    local function Lines(size, t)
        UI.BookFont(fs, face, size)
        local lines, cur = 1, ""
        for word in t:gmatch("%S+") do
            local try = (cur == "") and word or (cur .. " " .. word)
            if Width(try) <= bw then
                cur = try
            else
                if cur ~= "" then lines = lines + 1 end
                cur = word
                if Width(word) > bw then return 99 end
            end
        end
        return lines
    end
    -- what the game drew, read back (a missing reading passes)
    local function Drawn(size)
        local ok, h = pcall(function() return fs:GetStringHeight() end)
        h = ok and tonumber(h) or 0
        if h > bh + 1 then return false end
        if fs.GetWrappedWidth then
            local okW, w = pcall(fs.GetWrappedWidth, fs)
            if okW and tonumber(w) and w > bw + 0.5 then return false end
        end
        return true
    end
    big = math.max(small, math.floor(big))
    for size = big, small, -1 do
        local n = Lines(size, text)
        if n <= 2 and n * size * F.LINE <= bh + 1 then
            fs:SetText(text)
            if Drawn(size) then return size, text, true end
        end
    end
    -- too long even at the smallest size: its whole words that fit
    -- (never "...")
    local whole = text
    text = ns.ShortWords(text, function(t) return Lines(small, t) <= 2 and Lines(small, t) * small * F.LINE <= bh + 1 end)
    UI.BookFont(fs, face, small)
    fs:SetText(text)
    return small, text, text == whole
end
