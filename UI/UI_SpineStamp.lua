local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- TITLES STAMPED ON THE SPINES (0.8.2 fix): a book in the room says
-- which book it is, like an old book on a real shelf. Its title is
-- pressed sideways into the leather (read from top to bottom), gold in
-- the engraver's capitals on dark leather, dark ink in the old print on
-- pale leather; at its foot a small stamp of its place (a ring with a
-- tower, a cave, a flame...). The whole title and the day stay on the
-- tag over a book under the mouse (UI_Shelf.lua).
--
-- The spine pictures have a clear stretch for the title
-- (Dev/book/make_stamped_spines.py); where it is, the stamps and the
-- inks: UI_StudyTheme.lua (`spines`, `spineStamp`).
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local R = UI.room
local T = UI.ROOM_THEME
local SS = T.spineStamp

-- The letters (the gold, and the light on the hollow's lower edge) and
-- the place stamp (with the hollow it is pressed into) on a spine button
function S.MakeStamp(b)
    b.lip = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall", 1)
    b.words = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall", 2)
    for _, fs in ipairs({ b.lip, b.words }) do
        fs:SetJustifyH("CENTER")
        fs:SetJustifyV("MIDDLE")
        fs:SetWordWrap(false)
        if fs.SetMaxLines then fs:SetMaxLines(1) end
        fs:Hide()
    end
    b.ringHollow = b:CreateTexture(nil, "OVERLAY", nil, 1)
    b.ring = b:CreateTexture(nil, "OVERLAY", nil, 2)
    R.Shade(b.ring, "bookcase")
    b.ringHollow:Hide()
    b.ring:Hide()
end

-- The stamp's picture for a story's place (its icon's kind of place)
function S.PlaceStamp(st)
    local icon = ns.GetAdventureIcon and ns.GetAdventureIcon(st)
    local key = type(icon) == "string" and icon:match("([%w_]+)%.png$")
    return SS.stamps .. (SS.places[key or ""] or SS.other) .. ".png", key
end

-- The title's words: all of them; without the small ones; then its
-- name alone (its longest word that starts with a capital: "Into
-- Gnomeregan" is "Gnomeregan", never "Into"). The first that fits.
local function Tries(text)
    local all = S.SpineWords(text)
    local out = { { table.concat(all, " "), "whole" } }
    local short = {}
    for _, w in ipairs(all) do
        if not SS.skip[w:lower()] then short[#short + 1] = w end
    end
    if #short < #all and #short > 0 then out[#out + 1] = { table.concat(short, " "), "short" } end
    local name
    for _, w in ipairs(short) do
        local capital = w:match("^%u") ~= nil
        if not name or (capital and not name.capital) or (capital == name.capital and #w > #name.w) then
            name = { w = w, capital = capital }
        end
    end
    if name and #short > 1 then out[#out + 1] = { name.w, "short" } end
    return out
end

-- The title in `room` pixels at `big` (one of the two sizes), else at
-- the small size; else the last try at the small size, cut ("...").
-- Returns the text, the size and how it fit ("whole", "short" or "cut").
local function Fit(fs, text, room, big, face)
    local small = SS.size[2]
    local tries = Tries(text)
    for _, size in ipairs(big > small and { big, small } or { small }) do
        UI.BookFont(fs, face, size)
        for _, t in ipairs(tries) do
            if S.TextWidth(fs, t[1]) <= room then return t[1], size, t[2] end
        end
    end
    local last = tries[#tries][1]
    local cut = S.FitLine(fs, last, room, small, small, face)
    return cut, small, "cut"
end

-- How rubbed each letter is (0 = whole, up to SS.wear): a slow swell
-- along the word and a little from letter to letter, the same for the
-- same title every time
function S.Wear(text)
    local seed = 0
    for i = 1, #text do seed = (seed * 31 + text:byte(i)) % 9973 end
    local out = {}
    for i = 1, #text do
        local wave = 0.5 + 0.5 * math.sin(i * 0.7 + seed)
        local jitter = ((seed * 7 + i * 131) % 97) / 97
        out[i] = SS.wear * math.min(1, 0.65 * wave + 0.35 * jitter)
    end
    return out
end

local function Hex(v)
    return string.format("%02x", math.floor(math.max(0, math.min(1, v)) * 255 + 0.5))
end

-- The ink of a spine (its leather: dark or light), dimmed with the room
-- at night as the leather is; each letter rubbed a little towards the
-- leather by its wear
local function Paint(b)
    local look = b.stampLook
    if not look then return end
    local r, g, bl = 1, 1, 1
    if R.ShadeColor then r, g, bl = R.ShadeColor("bookcase") end
    local c, l, h, hide = look.ink, look.lip, look.shadow, b.stampLeather
    b.words:SetTextColor(c[1] * r, c[2] * g, c[3] * bl)
    b.words:SetShadowColor(h[1], h[2], h[3], h[4])
    b.lip:SetTextColor(l[1] * r, l[2] * g, l[3] * bl, l[4])
    R.Tint(b.ring, c[1], c[2], c[3])
    local text = b.stampText
    if text and hide and not text:find("|", 1, true) then
        local wear, parts = S.Wear(text), {}
        for i = 1, #text do
            local w = wear[i]
            parts[i] = "|cff" .. Hex((c[1] + (hide[1] - c[1]) * w) * r) .. Hex((c[2] + (hide[2] - c[2]) * w) * g)
                .. Hex((c[3] + (hide[3] - c[3]) * w) * bl) .. text:sub(i, i)
        end
        b.words:SetText(table.concat(parts) .. "|r")
    end
end

S.stamped = {}
R.OnMix(function()
    for b in pairs(S.stamped) do Paint(b) end
end)

-- Stamps a story's title and place on its spine button of `bw` x `bh`
-- (pixels), standing upright (`a` = 0; a leaning book shows none).
-- A long title: its small words go, then all but its name, then it is cut.
-- `said` counts the titles: stamped, shortened, cut.
function S.Stamp(b, st, bw, bh, a, said)
    if not b.words then S.MakeStamp(b) end
    local spine = B.SpineOf(st)
    local look = spine.light and SS.light or SS.dark
    b.stampLook = look
    b.stampLeather = spine.color
    b.stampText = nil
    S.stamped[b] = true
    Paint(b)
    -- the place stamp at the foot (a gift's ribbon is tied over it)
    local ring = spine.ring
    if ring and not st.shared then
        local size = bw * math.max(ring[2], SS.ringMin)
        local file = S.PlaceStamp(st)
        for _, t in ipairs({ b.ringHollow, b.ring }) do
            t:SetTexture(file)
            t:SetSize(size, size)
            t:ClearAllPoints()
        end
        b.ring:SetPoint("CENTER", b, "TOP", 0, -bh * ring[1])
        b.ringHollow:SetPoint("CENTER", b.ring, "CENTER", -0.8, 0.8)
        b.ringHollow:SetVertexColor(look.shadow[1], look.shadow[2], look.shadow[3], look.shadow[4] * 0.7)
        b.ring:Show()
        b.ringHollow:Show()
    else
        b.ring:Hide()
        b.ringHollow:Hide()
    end
    -- the title, along the clear stretch
    local stretch = spine.stamp
    if not (stretch and B.canRotate and a == 0) then
        b.words:Hide()
        b.lip:Hide()
        return
    end
    local info = ns.GetBookInfo(st)
    local text = ns.StripColors(tostring(info.name or info.title or ""))
    local room = bh * (stretch[2] - stretch[1] - 2 * SS.pad)
    local big = (bw * SS.fill / 0.75 >= SS.size[1]) and SS.size[1] or SS.size[2]
    local words, size, how = Fit(b.words, text, room, big, T.nameFace)
    local mid = bh * (stretch[1] + stretch[2]) / 2
    for i, fs in ipairs({ b.lip, b.words }) do
        UI.BookFont(fs, T.nameFace, size)
        fs:SetText(words)
        fs:SetWidth(0)
        pcall(fs.SetRotation, fs, -math.pi / 2)
        fs:ClearAllPoints()
        -- (the light on the hollow's edge is a hair below and right of the letters)
        local d = (i == 1) and 0.7 or 0
        -- (the game turns the title about its line's edge, not its middle,
        -- so it is set `across` of its size to the right to stand in the
        -- spine's middle; 0.8.3, from the author's screenshot)
        fs:SetPoint("CENTER", b, "TOP", d + size * (SS.across or 0), -mid - d)
        fs:Show()
    end
    b.stampText = words
    b.stampSize = size
    Paint(b)
    b.words:SetShadowOffset(-1, 1)
    if said then
        said.titled = (said.titled or 0) + 1
        if how ~= "whole" then said.shortened = (said.shortened or 0) + 1 end
        if how == "cut" then said.cut = (said.cut or 0) + 1 end
    end
end
