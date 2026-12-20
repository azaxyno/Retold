local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE DESK JOURNAL'S PROOF (Pass 1e; split from UI_StudyFolio.lua).
-- What the game really drew, written at logout:
--   "desk folio"   the head (tonight, last or quiet) and the counts
--   "folio cards"  READABLE only with no text NOT PAINTED, none CUT and none
--                  EMPTY; else the verdict names each. Then the paper's
--                  tone, what lies over the paper, the colours as painted
--                  with their contrast, every journal text (its length,
--                  face, units, ref px and physical px, its rect on the
--                  screen, the height the game measures, its lines, alpha
--                  and colour), the left page (head lines, name and level
--                  lines, the My Journey link, slips N of 3 with heights
--                  and lines), the right page (subtitle lines, memories,
--                  the "from" lines left off), any two pieces that overlap,
--                  what was dropped and why, the floor.
-- A text is NOT PAINTED when it is shown and the game gives it no rect, a
-- height under 0.8 of its size, or a rect outside its page; it is CUT when
-- the game says truncated or its words end in dots (a typed quote that
-- holds dots ends in its closing mark, not in dots).
-- =========================================================
local ST = UI.study
local D = ST and ST.desk_
local FO = D and D.folio
if not (FO and FO.frame) then return end

local function Es(fr)
    local ok, es = pcall(function() return fr:GetEffectiveScale() end)
    return ok and tonumber(es) or 1
end
local function Num(x) return (string.format("%.1f", tonumber(x) or 0):gsub("%.0$", "")) end
local function Hex(c)
    if type(c) ~= "table" then return "?" end
    return string.format("#%02x%02x%02x", math.floor((c[1] or 0) * 255 + 0.5), math.floor((c[2] or 0) * 255 + 0.5),
        math.floor((c[3] or 0) * 255 + 0.5))
end

-- a region's rect in units of UIParent: left, top, width, height (nil
-- when the game gives none)
local function Rect(r)
    local ok, l, t, w, h = pcall(function() return r:GetLeft(), r:GetTop(), r:GetWidth(), r:GetHeight() end)
    if not (ok and tonumber(l) and tonumber(t) and tonumber(w) and tonumber(h)) then return nil end
    return l, t, w, h
end
FO.ProofRect = Rect

-- a text that is cut: it ends in dots, or the game says it is truncated
function FO.Cut(fs)
    if not (fs and fs:IsShown()) then return false end
    local t = tostring(fs.GetText and fs:GetText() or "")
    if t:sub(-#FO.TOO) == FO.TOO or t:sub(-3) == "\226\128\166" then return true end
    if fs.IsTruncated then
        local ok, cut = pcall(fs.IsTruncated, fs)
        if ok and cut == true then return true end
    end
    return false
end

-- Whether a shown text is really painted: (true) or (false, why)
function FO.Painted(fs, page)
    local l, t, w, h = Rect(fs)
    if not l then return false, "no rect" end
    local size = tonumber(fs.units) or select(2, fs:GetFont()) or 12
    if h < 0.8 * size then return false, "height " .. Num(h) .. " of size " .. Num(size) end
    if page then
        local pl, pt, pw, ph = Rect(page)
        if pl and (l < pl - 1 or l + w > pl + pw + 1 or t > pt + 1 or t - h < pt - ph - 1) then
            return false, "outside its page"
        end
    end
    return true
end

-- one text's line, and whether it reads, is painted and is cut
FO.READ_PX = 20
function FO.TextInfo(name, fs, page)
    if not (fs and fs:IsShown()) then return nil end
    local txt = fs.GetText and fs:GetText() or ""
    local okF, file, size = pcall(fs.GetFont, fs)
    local face = okF and type(file) == "string" and (file:match("([^\\/]+)$") or file):gsub("%.[TtOo][Tt][Ff]$", "") or "none"
    local es = Es(fs)
    local okW, sw = pcall(fs.GetStringWidth, fs)
    local wpx = math.floor((okW and tonumber(sw) or 0) * es + 0.5)
    local okV, vis = pcall(fs.IsVisible, fs)
    vis = okV and vis and true or false
    local alpha = 1
    local okA, ea = pcall(function() return fs.GetEffectiveAlpha and fs:GetEffectiveAlpha() or fs:GetAlpha() end)
    if okA and tonumber(ea) then alpha = tonumber(ea) end
    local okC, cr, cg, cb, ca = pcall(fs.GetTextColor, fs)
    if okC and tonumber(ca) then alpha = alpha * tonumber(ca) end
    local reads = vis and alpha > 0.05 and wpx > FO.READ_PX and #txt > 0
    local why
    if not reads then
        why = (#txt == 0 and "no text") or (not vis and "not visible") or (alpha <= 0.05 and "see-through")
            or ("only " .. wpx .. " px wide")
    end
    local painted, pwhy = FO.Painted(fs, page)
    local units = tonumber(size) or 0
    local l, t, w, h = Rect(fs)
    local rect = l and string.format("at %d,%d %dx%d px", math.floor(l * es + 0.5), math.floor(t * es + 0.5),
        math.floor(w * es + 0.5), math.floor(h * es + 0.5)) or "no rect"
    local okH, gh = pcall(fs.GetStringHeight, fs)
    local okN, gn = pcall(function() return fs.GetNumLines and fs:GetNumLines() end)
    local line = string.format("%s %dch %s %su %s ref px %s phys px, %s, measured %s, %s game lines, %d/%s lines, a%.2f %s%s%s%s",
        name, #txt, face, Num(units), Num(units * (ST.RefK and ST.RefK(fs) or es)), Num(units * (ST.RealK and ST.RealK(fs) or es)),
        rect, okH and Num(gh) or "?", okN and tonumber(gn) and tostring(gn) or "?", fs.linesUsed or 1, tostring(fs.linesAllowed or "any"),
        alpha, okC and Hex({ cr, cg, cb }) or "?", fs.fell and (" fell back (" .. fs.fell .. ")") or "",
        painted and "" or (" NOT PAINTED (" .. tostring(pwhy) .. ")"), FO.Cut(fs) and " CUT" or "")
    return line, reads, why, painted, pwhy
end

local function OpensWhat(open)
    if type(open) ~= "table" then return "nothing" end
    if open.type == "story" then return "book " .. tostring(open.id) end
    if open.type == "volume" then return "My Journey" .. (open.cardId and (" card " .. tostring(open.cardId)) or "") end
    return tostring(open.type)
end

-- one page's part of the proof; returns the line and the faults found
function FO.PageLine(side)
    local page = FO[side]
    local bad = { empty = {}, cut = {}, unpainted = {} }
    if not page then return side .. ": not built", { empty = { side .. " not built" }, cut = {}, unpainted = {} } end
    local function Look(label, fs, needed)
        local info, reads, why, painted, pwhy = FO.TextInfo(label, fs, page)
        if not info then
            if needed then bad.unpainted[#bad.unpainted + 1] = side .. " " .. label .. " (hidden)" end
            return nil
        end
        if not reads then bad.empty[#bad.empty + 1] = side .. " " .. label .. " (" .. tostring(why) .. ")" end
        if not painted then bad.unpainted[#bad.unpainted + 1] = side .. " " .. label .. " (" .. tostring(pwhy) .. ")" end
        if FO.Cut(fs) then bad.cut[#bad.cut + 1] = side .. " " .. label end
        return info
    end
    local parts = {}
    parts[#parts + 1] = string.format("%s: head %d line%s [%s]", side, page.headLines or 1, (page.headLines or 1) > 1 and "s" or "",
        tostring(Look("head", page.head, true)))
    if side == "left" then
        local ni = page.name and page.name:IsShown() and Look("name", page.name) or nil
        local ii = page.info and page.info:IsShown() and Look("level", page.info) or nil
        parts[#parts + 1] = "name line " .. (ni and ("[" .. ni .. "]") or "no") .. ", level line "
            .. (ii and ("[" .. ii .. (page.infoBeside and ", beside the name" or ", under the name") .. "]") or "no")
        local lk = FO.link
        local li = lk and lk:IsShown() and Look("link", lk.word, true) or nil
        local okL, ll, lt, lw, lh = pcall(Rect, lk)
        parts[#parts + 1] = "My Journey link " .. (li and ("[" .. li .. "; button "
            .. ((okL and ll) and string.format("%dx%d px", math.floor(lw * Es(lk) + 0.5), math.floor(lh * Es(lk) + 0.5)) or "no rect")
            .. ", click " .. (lk:GetScript("OnClick") and "wired" or "none") .. "]") or "NOT SHOWN")
        if not li then bad.unpainted[#bad.unpainted + 1] = "left My Journey link (not shown)" end
    else
        local si = page.sub and page.sub:IsShown() and Look("sub", page.sub, true) or nil
        parts[#parts + 1] = string.format("sub %s line%s [%s]", tostring(page.subLines or 0), (page.subLines or 0) == 1 and "" or "s", tostring(si))
    end
    local slips, shown, offs = {}, 0, {}
    for i, b in ipairs(FO.lines[side]) do
        if b:IsShown() then
            shown = shown + 1
            local bits = {}
            for _, piece in ipairs({ { "lead", b.lead }, { "name", b.name }, { "second", b.text }, { "from", b.from }, { "new", b.new } }) do
                local fs = piece[2]
                if fs and fs:IsShown() then
                    local label = (side == "right" and piece[1] == "lead") and "head" or (side == "right" and piece[1] == "second") and "memory" or piece[1]
                    bits[#bits + 1] = Look(i .. " " .. label, fs)
                end
            end
            local okW, bw = pcall(b.GetWidth, b)
            local okH, bh = pcall(b.GetHeight, b)
            local k = ST.RealK and ST.RealK(b) or 1
            local s = b.slip or {}
            local kind = side == "right" and ("memory " .. tostring(s.head or "")) or tostring(s.kind or "?")
            local wording = side == "left" and b.choice and (", " .. tostring(b.choice.form) .. " wording"
                .. (b.choice.mode and (", name " .. b.choice.mode .. " its label") or "")) or (side == "right" and b.form and (", " .. b.form .. " form")) or ""
            -- (Build 2) a memory's bar and badge, as the game holds them
            if side == "right" then
                local bar = (b.bar and b.bar:IsShown()) and string.format("bar %s u inset %s", Num(b.bar:GetWidth()), Num(b.barInset or 0)) or "NO BAR"
                local badge = (b.badge and b.badge:IsShown()) and string.format("badge %s %sx%s u", tostring(b.badgeKind), Num(b.badge:GetWidth()), Num(b.badge:GetHeight()))
                    or ("no badge (" .. tostring(s.badge or "unknown kind") .. ")")
                wording = wording .. ", " .. bar .. ", " .. badge
            end
            slips[#slips + 1] = string.format("[%s%s; %s; slip %sx%s u, %dx%d phys px, border %.1f px, %s; opens %s]", kind, wording,
                table.concat(bits, ", "), Num(okW and bw or 0), Num(okH and bh or 0),
                math.floor((okW and tonumber(bw) or 0) * k + 0.5), math.floor((okH and tonumber(bh) or 0) * k + 0.5),
                (b.edgePx or 1) * k, (b:GetScript("OnClick") ~= nil and b.mouseOn) and "click" or "no click", OpensWhat(b.open))
            if side == "right" and b.fromLeftOff then offs[#offs + 1] = tostring(i) end
        end
    end
    local quiet = page.quiet and page.quiet:IsShown()
    if quiet then slips[#slips + 1] = "[" .. tostring(Look("quiet", page.quiet)) .. "]" end
    local okV, vis = pcall(page.IsVisible, page)
    if not (okV and vis) then bad.empty[#bad.empty + 1] = side .. " page not drawn" end
    parts[#parts + 1] = string.format("%s %d of %d%s", side == "left" and "slips" or "memories", shown, FO.SLIPS, quiet and ", quiet line" or "")
    if side == "right" then parts[#parts + 1] = "from lines left off: " .. (#offs > 0 and table.concat(offs, ", ") or "none") end
    local line = table.concat(parts, ", ")
    if #slips > 0 then line = line .. " " .. table.concat(slips, " ") end
    return line, bad
end

-- any two pieces of one page the layout put over each other
function FO.Overlaps()
    local out = {}
    for _, side in ipairs({ "left", "right" }) do
        local list = FO.boxes[side] or {}
        for i = 1, #list do
            for j = i + 1, #list do
                local a, b = list[i], list[j]
                if a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5 then
                    out[#out + 1] = a.name .. " / " .. b.name
                end
            end
        end
    end
    return out
end

-- contrast of two colours (0..255 each), WCAG
local function Lum(r, g, b)
    local function C(x) x = x / 255 return x <= 0.03928 and x / 12.92 or ((x + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * C(r) + 0.7152 * C(g) + 0.0722 * C(b)
end
local function Ratio(a, b)
    local la, lb = Lum(a[1], a[2], a[3]), Lum(b[1], b[2], b[3])
    if la < lb then la, lb = lb, la end
    return (la + 0.05) / (lb + 0.05)
end
function FO.ColourLine()
    local pr, pg, pb = FO.PaperRGB()
    local a = FO.SLIP[4]
    local slip = { FO.SLIP[1] * 255 * a + pr * (1 - a), FO.SLIP[2] * 255 * a + pg * (1 - a), FO.SLIP[3] * 255 * a + pb * (1 - a) }
    local ink = { FO.INK[1] * 255, FO.INK[2] * 255, FO.INK[3] * 255 }
    local muted = { (FO.SECOND or FO.MUTED)[1] * 255, (FO.SECOND or FO.MUTED)[2] * 255, (FO.SECOND or FO.MUTED)[3] * 255 }
    local head = { FO.INK_HEAD[1] * 255, FO.INK_HEAD[2] * 255, FO.INK_HEAD[3] * 255 }
    return string.format("colours: paper %s, slip %s at %d%% (as painted %s), border %s at %d%%, shadow %d%%; contrast paper to slip %.2f, "
        .. "text to slip %.1f, seconds to slip %.1f, heads to slip %.1f",
        FO.PaperHex(), Hex(FO.SLIP), math.floor(a * 100 + 0.5),
        string.format("#%02x%02x%02x", math.floor(slip[1] + 0.5), math.floor(slip[2] + 0.5), math.floor(slip[3] + 0.5)),
        Hex(FO.EDGE), math.floor(FO.EDGE[4] * 100 + 0.5), math.floor(FO.SHADOW[4] * 100 + 0.5),
        Ratio({ pr, pg, pb }, slip), Ratio(ink, slip), Ratio(muted, slip), Ratio(head, slip))
end

-- What lies over the paper: every frame of the study (not the journal's
-- own) that is shown, overlaps the journal's rect and stands at its level
-- or above, with its textures' blend mode and alpha
local function ScreenRect(fr)
    local ok, l, b, w, h = pcall(function() return fr:GetLeft(), fr:GetBottom(), fr:GetWidth(), fr:GetHeight() end)
    if not (ok and tonumber(l) and tonumber(b) and tonumber(w) and tonumber(h)) then return nil end
    local es = Es(fr)
    return l * es, b * es, (l + w) * es, (b + h) * es
end
local function Mine(fr)
    local p, n = fr, 0
    while p and n < 30 do
        if p == FO.frame then return true end
        local ok, q = pcall(p.GetParent, p)
        p = ok and q or nil
        n = n + 1
    end
    return false
end
function FO.OverPaper()
    local out = {}
    if not (FO.frame and ST.frame) then return "unread" end
    local l1, b1, r1, t1 = ScreenRect(FO.frame)
    if not l1 then return "unread" end
    local okL, lvl = pcall(FO.frame.GetFrameLevel, FO.frame)
    lvl = okL and tonumber(lvl) or 0
    -- (the journal's own parents hold it; they are never over it)
    local seen, n = {}, 0
    local up, k = FO.frame, 0
    while up and k < 30 do
        local ok, q = pcall(up.GetParent, up)
        up = ok and q or nil
        if up then seen[up] = "parent" end
        k = k + 1
    end
    local function Walk(fr, depth)
        if seen[fr] == "parent" then
            seen[fr] = true
            for _, c in ipairs({ pcall(fr.GetChildren, fr) }) do
                if type(c) == "table" and c.GetObjectType then Walk(c, depth + 1) end
            end
            return
        end
        if not fr or seen[fr] or depth > 8 or n > 4000 then return end
        seen[fr] = true
        n = n + 1
        if fr ~= ST.frame and not Mine(fr) then
            local okV, vis = pcall(fr.IsVisible, fr)
            local okF, fl = pcall(fr.GetFrameLevel, fr)
            if okV and vis and okF and (tonumber(fl) or 0) >= lvl then
                local l2, b2, r2, t2 = ScreenRect(fr)
                if l2 and l2 < r1 and r2 > l1 and b2 < t1 and t2 > b1 then
                    local bits = {}
                    for _, rg in ipairs({ pcall(fr.GetRegions, fr) }) do
                        if type(rg) == "table" and rg.GetObjectType and rg:GetObjectType() == "Texture" and rg:IsShown() then
                            local okB, blend = pcall(rg.GetBlendMode, rg)
                            local okA, a = pcall(rg.GetAlpha, rg)
                            a = okA and tonumber(a) or 1
                            if a > 0 then
                                local okT, file = pcall(rg.GetTexture, rg)
                                file = okT and type(file) == "string" and (file:match("([^\\/]+)$") or file) or "colour"
                                bits[#bits + 1] = string.format("%s %s a%.2f", file, okB and type(blend) == "string" and blend or "?", a)
                            end
                        end
                    end
                    -- (a frame with nothing drawn cannot wash the paper out)
                    if #bits > 0 then
                        out[#out + 1] = tostring(fr.rpcWatch or (fr.GetName and fr:GetName()) or "unnamed frame")
                            .. " (" .. table.concat(bits, ", ") .. ")"
                    end
                end
            end
        end
        for _, c in ipairs({ pcall(fr.GetChildren, fr) }) do
            if type(c) == "table" and c.GetObjectType then Walk(c, depth + 1) end
        end
    end
    Walk(ST.frame, 0)
    return #out == 0 and "none" or table.concat(out, "; ")
end

-- "floor 11 ref px, applied to M texts (heads 14, body 16, seconds 15 units)"
function FO.FloorLine()
    local n = 0
    for _, side in ipairs({ "left", "right" }) do
        for _, b in ipairs(FO.lines[side] or {}) do
            for _, fs in ipairs({ b.lead, b.name, b.text, b.from, b.new }) do
                if fs and fs:IsShown() then n = n + 1 end
            end
        end
    end
    local body, second, pill = FO.Sizes()
    return string.format("floor %d ref px, applied to %d texts (heads %s, body %s, seconds %s, pill %s units; laid %d, again %d)",
        ST.FLOOR_PX or 11, n, Num(FO.headUnits), Num(body), Num(second), Num(pill), FO.synced or 0, FO.laidAgain or 0)
end

-- (Build 2) "gaps: head to slip 8, slip to slip 8, slip to link 8 u"
function FO.GapLine()
    local list = FO.boxes.left or {}
    local slips, link = {}, nil
    for _, bx in ipairs(list) do
        if bx.name:find("^left slip") then slips[#slips + 1] = bx elseif bx.name == "left link" then link = bx end
    end
    if #slips == 0 then return "gaps: no slips" end
    table.sort(slips, function(a, b) return a.y < b.y end)
    local first, last = slips[1], slips[#slips]
    local between = #slips > 1 and Num(slips[2].y - (first.y + first.h)) or "none"
    return string.format("gaps: head to slip %s, slip to slip %s, slip to link %s u (even gap %s)",
        Num(first.y - (FO.leftTop or first.y)), between, link and Num(link.y - (last.y + last.h)) or "no link", Num(FO.gap))
end

-- (Build 2b) "slips rounded yes; left icons 2; rules left yes right yes; flourish no (why)"
function FO.DressLine()
    local rounded, flat, icons = 0, 0, 0
    for _, side in ipairs({ "left", "right" }) do
        for _, b in ipairs(FO.lines[side] or {}) do
            if b:IsShown() then
                if b.rounded then rounded = rounded + 1 else flat = flat + 1 end
                if b.icon and b.icon:IsShown() then icons = icons + 1 end
            end
        end
    end
    local function Rule(page) return (page and page.rule and page.rule:IsShown()) and "yes" or "no" end
    return string.format("slips rounded %s; left icons %d; rules left %s right %s; flourish %s (%s)",
        flat > 0 and ("no, " .. flat .. " flat (" .. tostring(FO.flatWhy) .. ")") or (rounded > 0 and "yes" or "none shown"),
        icons, Rule(FO.left), Rule(FO.right), FO.flourishShown and "yes" or "no", tostring(FO.flourishWhy or "not laid"))
end

function FO.Log()
    FO.line = string.format("%d tonight lines (head %s), %d thoughts", FO.tonight or 0, tostring(FO.head or "none"), FO.thoughts or 0)
    if ns.SelfCheckNote then ns.SelfCheckNote("desk folio", FO.line) end
    ns.Debug("ui", "desk folio: " .. FO.line)
    local fail = D.failed[FO.FILE]
    local l, lb = FO.PageLine("left")
    local r, rb = FO.PageLine("right")
    local function Join(k)
        local out = {}
        for _, x in ipairs(lb[k]) do out[#out + 1] = x end
        for _, x in ipairs(rb[k]) do out[#out + 1] = x end
        return out
    end
    local unpainted, cut, empty = Join("unpainted"), Join("cut"), Join("empty")
    local overlaps = FO.Overlaps()
    FO.readable = #unpainted == 0 and #cut == 0 and #empty == 0
    FO.cut = #cut > 0
    local verdict = {}
    if #unpainted > 0 then verdict[#verdict + 1] = "NOT PAINTED: " .. table.concat(unpainted, ", ") end
    if #cut > 0 then verdict[#verdict + 1] = "CUT TEXT: " .. table.concat(cut, ", ") end
    if #empty > 0 then verdict[#verdict + 1] = "EMPTY TEXT: " .. table.concat(empty, ", ") end
    local dropped = FO.dropped or {}
    FO.cardsLine = (#verdict > 0 and table.concat(verdict, "; ") or "READABLE")
        .. "; paper tone " .. FO.PaperHex() .. " (brightest " .. FO.PaperHex(true) .. ")"
        .. "; over the paper: " .. FO.OverPaper()
        .. "; " .. FO.ColourLine()
        .. "; " .. l .. "; " .. r
        .. "; overlaps: " .. (#overlaps > 0 and table.concat(overlaps, ", ") or "none")
        .. "; " .. FO.GapLine()
        .. "; " .. FO.DressLine()
        .. "; dropped: " .. #dropped .. (#dropped > 0 and (" (" .. table.concat(dropped, ", ") .. ")") or "")
        .. "; built whole " .. ((FO.built and not fail) and "yes" or ("no" .. (fail and (": " .. table.concat(fail, ", ")) or "")))
        .. "; " .. FO.FloorLine()
    if ns.SelfCheckNote then ns.SelfCheckNote("folio cards", FO.cardsLine) end
    ns.Debug("ui", "folio cards: " .. FO.cardsLine)
end
D.OnLog(FO.Log)

-- (the setup's last line: a file stopped half-way never says this)
D.Built("folio")
