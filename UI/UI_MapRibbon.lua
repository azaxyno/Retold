local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The way map's title ribbon (split from UI_MapDraw.lua): fitting the
-- name onto it (Mp.FitRibbon, Mp.RibbonLay) and where it lies on the
-- page (Mp.PlaceRibbon). It only needs Mp.ribbon, Mp.stage and the
-- window's own state, so it loads right after UI_MapDraw.lua.
-- =========================================================
local Mp = UI.wayMap or {}
UI.wayMap = Mp

local floor, min, max, abs = math.floor, math.min, math.max, math.abs

-- The ribbon fits its name. Its art (4:1) is a flat band of paper between
-- two curls; the band's rolled ends stand at 0.22 and 0.735 of the art's
-- width, so it is drawn in three pieces cut at RIBBON_CUT, and only the
-- middle piece stretches. The name stays on that middle. (1.1.0: the old
-- fit counted 0.53 of the width as flat and the short tale's slip let the
-- name run to its very ends, so "Blackfathom Deeps" lay on the curls.)
-- A long name first widens the ribbon a little (RIBBON_GROW), then is set
-- smaller down to a readable least, then the ribbon widens as far as the
-- page allows, then the name takes two lines; it is cut only when even
-- that cannot hold it.
Mp.RIBBON_CUT = { 0.24, 0.72 }
Mp.RIBBON_ART, Mp.RIBBON_BAND, Mp.RIBBON_GROW = 4, 0.44, 1.3
Mp.RIBBON_LEAST = { large = 12, small = 9 }
-- the curls' widths for a ribbon h high
function Mp.RibbonCaps(h)
    local c = Mp.RIBBON_CUT
    return h * Mp.RIBBON_ART * c[1], h * Mp.RIBBON_ART * (1 - c[2])
end
-- lays the three pieces over `cur` of the ribbon's width, from its middle
function Mp.RibbonLay(cur)
    local rb = Mp.ribbon
    local h = rb:GetHeight() or 75
    local cl, cr = Mp.RibbonCaps(h)
    cur = max(cur or rb:GetWidth() or 300, cl + cr)
    rb.capL:ClearAllPoints()
    rb.capL:SetSize(cl, h)
    rb.capL:SetPoint("LEFT", rb, "CENTER", -cur / 2, 0)
    rb.capR:ClearAllPoints()
    rb.capR:SetSize(cr, h)
    rb.capR:SetPoint("RIGHT", rb, "CENTER", cur / 2, 0)
    rb.tex:ClearAllPoints()
    rb.tex:SetPoint("TOPLEFT", rb.capL, "TOPRIGHT", 0, 0)
    rb.tex:SetPoint("BOTTOMRIGHT", rb.capR, "BOTTOMLEFT", 0, 0)
end

local ribbonTold = {}
function Mp.FitRibbon()
    local rb, small = Mp.ribbon, Mp.stageSmall
    local fs = rb.text
    local w = Mp.stage:GetWidth() or 860
    local TL = UI.tale
    local docked = Mp.host and TL and Mp.host == TL.mapHost
    local base = min(w * (small and 0.64 or 0.46), small and 200 or 360)
    local top = small and 10 or 15
    local least = small and Mp.RIBBON_LEAST.small or Mp.RIBBON_LEAST.large
    -- how wide it may grow before the type shrinks, and at the most
    local most = docked and ((Mp.host:GetWidth() or 300) - 24) or small and max(base, w * 0.92) or min(max(base, w * 0.8), base * 1.8)
    local grow = (docked or small) and most or base * Mp.RIBBON_GROW
    -- the name as given (not the two lines it was last set on)
    local shown = fs:GetText()
    local name = (Mp.ribbonShown and shown == Mp.ribbonShown and Mp.ribbonName) or tostring(shown or "")
    -- a line's width in this type, with a little air at each end
    local function Need(text, size)
        UI.BookFont(fs, "title", size)
        fs:SetText(text)
        local ok, tw = pcall(fs.GetUnboundedStringWidth or fs.GetStringWidth, fs)
        return ((ok and tonumber(tw)) or 0) + size * 0.8
    end
    fs:SetWidth(0)
    fs:SetWordWrap(false)
    local h = floor(base * 0.25 + 0.5)
    local function Caps(hh) local a, b = Mp.RibbonCaps(hh) return a + b end
    -- (docked, a short name's slip is about as wide as its words)
    local least_w = docked and (Caps(h) + 30) or base
    local function Width(n, limit, hh) return max(least_w, min(limit, n + Caps(hh))) end
    local size, lines, text, cut = top, 1, name, false
    local need = Need(name, size)
    local rw = Width(need, grow, h)
    while need > rw - Caps(h) and size > least do
        size = size - 1
        need = Need(name, size)
        rw = Width(need, grow, h)
    end
    if need > rw - Caps(h) then rw = Width(need, most, h) end
    if need > rw - Caps(h) and name:find(" ") then
        -- two lines, broken at the space that evens them best, in the
        -- largest type that fits; two lines need the band's height too
        local best
        for sz = top, least, -1 do
            local hh = max(h, math.ceil(sz * 2.5 / Mp.RIBBON_BAND))
            local pick
            for at in name:gmatch("() ") do
                local a, b = name:sub(1, at - 1), name:sub(at + 1)
                local n = max(Need(a, sz), Need(b, sz))
                if not pick or n < pick.n then pick = { n = n, text = a .. "\n" .. b } end
            end
            local ww = Width(pick.n, most, hh)
            best = { size = sz, h = hh, n = pick.n, text = pick.text, w = ww }
            if pick.n <= ww - Caps(hh) then break end
        end
        size, h, need, text, rw, lines = best.size, best.h, best.n, best.text, best.w, 2
    end
    cut = need > rw - Caps(h) + 0.5
    UI.BookFont(fs, "title", size)
    fs:SetText(text)
    Mp.ribbonName, Mp.ribbonShown = name, text
    rb:SetSize(rw, h)
    local cl, cr = Mp.RibbonCaps(h)
    local band = rw - cl - cr
    fs:SetWordWrap(lines > 1)
    if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, lines) end
    fs:SetWidth(band)
    fs:ClearAllPoints()
    -- (centred on the flat paper, which sits a little left of and above the art's middle)
    fs:SetPoint("CENTER", rb, "CENTER", (cl - cr) / 2, max(1, h * 0.018))
    Mp.RibbonLay(rw)
    local ok, drawn = pcall(fs.GetStringWidth, fs)
    drawn = ok and tonumber(drawn) or 0
    Mp.ribbonFit = { w = rw, h = h, size = size, need = need, base = base, lines = lines, band = band, drawn = drawn, cut = cut, name = name }
    -- (in-game proof: what the ribbon really drew, once per name and size)
    local said = string.format("%s: ribbon %d x %d, flat %d, text %d, %dpt, %d line%s%s", name, floor(rw + 0.5), floor(h + 0.5),
        floor(band + 0.5), floor(drawn + 0.5), size, lines, lines > 1 and "s" or "", cut and ", CUT" or (drawn > band + 0.5 and ", OVER" or ""))
    if name ~= "" and not ribbonTold[said] then
        ribbonTold[said] = true
        if ns.Debug then ns.Debug("ui", "map ribbon " .. (docked and "docked " or small and "small " or "") .. said) end
        if ns.SelfCheckSeen then ns.SelfCheckSeen("map ribbon", said) end
    end
    return rw, size
end

-- The ribbon with the name lies where the drawing leaves room: top
-- middle, else a top corner, else the bottom (the north pointer keeps
-- the bottom right)
Mp.RIBBON_AT = {
    { "TOP", 0.5, 0.09 }, { "TOPRIGHT", 0.76, 0.09 }, { "TOPLEFT", 0.24, 0.09 }, { "BOTTOM", 0.5, 0.91 }, { "BOTTOMLEFT", 0.24, 0.91 },
}
function Mp.PlaceRibbon(busy)
    local rb = Mp.ribbon
    if busy then
        local best, bn
        for _, c in ipairs(Mp.RIBBON_AT) do
            local n = 0
            for _, p in ipairs(busy) do
                if abs(p.x - c[2]) < 0.23 and abs(p.y - c[3]) < 0.085 then n = n + 1 end
            end
            if not bn or n < bn then best, bn = c, n end
            if n == 0 then break end
        end
        Mp.ribbonAt = best
    end
    local c = Mp.ribbonAt or Mp.RIBBON_AT[1]
    -- (docked in the short tale's scroll the slip is centred at the top of the paper)
    local TLd = UI.tale
    if Mp.host and TLd and Mp.host == TLd.mapHost then c = { "TOP", 0.5, 0.04 } end
    local e = (Mp.stage:GetWidth() or 860) * Mp.EDGE
    rb:ClearAllPoints()
    local left, right = c[1]:find("LEFT"), c[1]:find("RIGHT")
    rb:SetPoint(c[1], Mp.stage, c[1], left and (e + 26) or right and -(e + 26) or 0, c[1]:find("TOP") and -e * 0.5 or e * 0.5)
    return c
end
