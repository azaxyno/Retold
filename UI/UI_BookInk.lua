local ADDON_NAME, ns = ...
local UI = ns.UI
-- The ink of the book (split from UI_Book.lua, 1.4.0 Wave 0, no change): story colors
-- darkened until they read on parchment, and whether the page style is the night one.
local K = UI.book
local BT = UI.BOOK_THEME

-- =========================================================
-- Ink: story colors darkened until they read on parchment
-- =========================================================
do
    local cache = {}
    local function Lin(c) return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
    -- the luminance every colored word is inked to (0.8.1 fix part 4:
    -- darker, 0.03 before; the hue stays)
    local INK_LUM = 0.02
    -- 0.8.3: people, bosses and what the world's people say read a little
    -- brighter than the rest, so a page shows at a glance who is in it
    -- (the author's pick "A, quiet"); everything else stays dark ink
    local BRIGHT_LUM, bright = 0.09, nil
    local function Bright(hex)
        if not bright then
            bright = {}
            for _, c in pairs(ns.CLASS_COLORS or {}) do bright[c:lower()] = true end
            if ns.COLORS then
                if ns.COLORS.boss then bright[ns.COLORS.boss:lower()] = true end
                if ns.COLORS.npcSaid then bright[ns.COLORS.npcSaid:lower()] = true end
            end
        end
        return bright[hex]
    end
    -- 1.0: inks set by hand in the theme are used as they are (the level
    -- beat's ember; what the world's people say)
    local exact
    local function Exact(hex)
        if not exact then
            exact = {}
            local lv = BT.level and BT.level.ember
            if lv then exact[lv:lower()] = lv:lower() end
            if ns.COLORS and ns.COLORS.npcSaid and BT.inks and BT.inks.npcSaid then
                exact[ns.COLORS.npcSaid:lower()] = BT.inks.npcSaid
            end
        end
        return exact[hex]
    end
    local function RawInk(hex)
        hex = hex:lower()
        if cache[hex] then return cache[hex] end
        if Exact(hex) then
            cache[hex] = Exact(hex)
            return cache[hex]
        end
        local lum = Bright(hex) and BRIGHT_LUM or INK_LUM
        local R = tonumber(hex:sub(1, 2), 16) / 255
        local G = tonumber(hex:sub(3, 4), 16) / 255
        local Bl = tonumber(hex:sub(5, 6), 16) / 255
        local hi, lo = math.max(R, G, Bl), math.min(R, G, Bl)
        local sat = hi > 0 and (hi - lo) / hi or 0
        -- 0.6.7, third pass (still hard to see): grays keep their
        -- meaning. Near-whites (prose, spoken words) are the body ink, the
        -- Priest's gray a slate that still stands apart, darker grays a
        -- faded brown.
        if sat < 0.2 then
            local out = (Lin(hi) > 0.7 and "140d05") or (Lin(hi) > 0.42 and "2f3846") or "47372a"
            cache[hex] = out
            return out
        end
        -- every other color keeps its hue at full strength, as dark ink
        -- (yellows turn amber: a dark yellow reads as mud)
        local hue
        if hi == R then hue = ((G - Bl) / (hi - lo)) % 6
        elseif hi == G then hue = (Bl - R) / (hi - lo) + 2
        else hue = (R - G) / (hi - lo) + 4 end
        hue = hue * 60
        if hue >= 40 and hue <= 75 then hue = 32 + (hue - 40) * 0.3 end
        -- (the brighter inks keep some of their own softness)
        sat = lum == INK_LUM and math.max(sat, 0.9) or math.min(math.max(sat, 0.65), 0.92)
        local function Rgb(v)
            local c = v * sat
            local x = c * (1 - math.abs((hue / 60) % 2 - 1))
            local m = v - c
            local r, g, b
            if hue < 60 then r, g, b = c, x, 0
            elseif hue < 120 then r, g, b = x, c, 0
            elseif hue < 180 then r, g, b = 0, c, x
            elseif hue < 240 then r, g, b = 0, x, c
            elseif hue < 300 then r, g, b = x, 0, c
            else r, g, b = c, 0, x end
            return r + m, g + m, b + m
        end
        local v0, v1 = 0, 1
        for _ = 1, 24 do
            local mid = (v0 + v1) / 2
            local r, g, b = Rgb(mid)
            if 0.2126 * Lin(r) + 0.7152 * Lin(g) + 0.0722 * Lin(b) < lum then v0 = mid else v1 = mid end
        end
        local r, g, b = Rgb(v0)
        local out = string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
        cache[hex] = out
        return out
    end
    -- 1.4 ruling 603: every ink, dungeon books too, reads on the parchment
    -- at a contrast of 4.5 to 1 or more (darkened with the hue kept)
    local PAPER_LUM = 0.2126 * Lin(0.902) + 0.7152 * Lin(0.827) + 0.0722 * Lin(0.678)
    local guarded = {}
    function K.Ink(hex)
        local key = hex:lower()
        if guarded[key] then return guarded[key] end
        local out = RawInk(key)
        local r, g, b = tonumber(out:sub(1, 2), 16) / 255, tonumber(out:sub(3, 4), 16) / 255, tonumber(out:sub(5, 6), 16) / 255
        local function C(k) return (PAPER_LUM + 0.05) / (0.2126 * Lin(r * k) + 0.7152 * Lin(g * k) + 0.0722 * Lin(b * k) + 0.05) end
        local k, c0 = 1, C(1)
        while k > 0.2 and C(k) < 4.5 do k = k - 0.02 end
        if k < 1 then
            out = string.format("%02x%02x%02x", math.floor(r * k * 255 + 0.5), math.floor(g * k * 255 + 0.5), math.floor(b * k * 255 + 0.5))
        end
        guarded[key] = out
        if ns.Debug then ns.Debug("ui", string.format("book ink %s -> %s, contrast %.1f -> %.1f", key, out, c0, C(k))) end
        return out
    end
end

    function K.Night() return K.Style().night and true or false end
