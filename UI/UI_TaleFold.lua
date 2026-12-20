local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The fold of Page 1 (1.3): the foot of what the page shows never falls
-- inside a line that was said. A quote that runs over two lines or more,
-- and a staged block of talk, stay whole: when the foot of the view would
-- cut one, the view ends above it and the scroll brings it up whole.
--
--   TL.QuoteTies(lines)      for the wrapped lines of one paragraph (plain
--                            text), which lines end inside an open quote
--   TL.WrapLines(text, kind, size, width)
--                            the paragraph as the page wraps it, word by
--                            word on a hidden line (nil when it cannot)
--   TL.TieQuotes(text, kind, size, width, first, n)
--                            marks TL.lines[first .. first + n - 1] (the
--                            lines UI_TaleStory.lua just laid) with `tie`
--                            where the next line belongs to the same quote
--   TL.TieBlock(first, last) a staged block: every line tied to the next
--   TL.TieLead(p)            the lines of a staged block's lead sentence,
--                            tied to the block
--   TL.FoldLine(lines, k, at)
--                            the first line the view hides, moved up past
--                            every tied line (k: the first line that does
--                            not fit; at: the scroll's place)
--
-- Only a page the 1.3 chronicler told is tied (a scene marked v2); every
-- older page is laid and cut as before. What the game really did is kept
-- for the next logout: the self-check line "tale page1 fold".
-- (1.4, wave 2) the page's column is TL.LEFT.w (512) and its words a unit
-- larger: every paragraph is measured again at that width and size when it
-- is laid. TL.SeeLeft() keeps "tale left" for the next logout (the
-- column and the body text in pixels, the scenes before the fold, whether
-- the foot cut anything); TL.LeftFootCut() answers the last part.
-- =========================================================
local N, Font = TL.N, TL.Font

-- a tied run is never chased higher than this share of the view: a quote
-- taller than that is cut where the page ends, as before
TL.FOLD = { keep = 0.5 }
TL.foldSeen = { ties = 0, paras = 0, missed = 0, blocks = 0, leads = 0 }

local function Bare(s)
    s = tostring(s or "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H[^|]*|h", ""):gsub("|h", ""):gsub("|T[^|]*|t", "")
    return s
end

function TL.QuoteTies(lines)
    local total = 0
    for _, l in ipairs(lines) do total = total + select(2, Bare(l):gsub('"', "")) end
    local ties = {}
    -- (an odd count: a quote mark stands alone somewhere, so nothing is said of this paragraph)
    if total == 0 or total % 2 == 1 then return ties, 0 end
    local open, n = false, 0
    for k, l in ipairs(lines) do
        local marks = select(2, Bare(l):gsub('"', ""))
        if marks % 2 == 1 then open = not open end
        if open and k < #lines then ties[k] = true n = n + 1 end
    end
    -- (13 Dec) and the words of the sentence before a quote that runs on: the
    -- view never ends between "Twilight Lord" and "Kelris ... said: "..."
    local plain, starts = {}, {}
    for k, l in ipairs(lines) do
        starts[k] = #table.concat(plain, " ") + (k > 1 and 2 or 1)
        plain[k] = Bare(l)
    end
    local joined = table.concat(plain, " ")
    local function LineOf(pos)
        for k = #lines, 1, -1 do if pos >= starts[k] then return k end end
        return 1
    end
    local inside, from = false, 1
    for pos = 1, #joined do
        local ch = joined:sub(pos, pos)
        if ch == '"' then
            if not inside then
                local qk, sk = LineOf(pos), LineOf(from)
                -- (a quote that runs onto the next line: the lines its sentence began on go with it)
                if ties[qk] then
                    for k = sk, qk - 1 do if not ties[k] then ties[k] = true n = n + 1 end end
                end
            end
            inside = not inside
        elseif not inside and ch:find("[%.!%?]") and joined:sub(pos + 1, pos + 1) == " " then
            from = pos + 2
        end
    end
    return ties, n
end

-- a link, a colour or a picture is one word (as the drop capital cuts them)
local function Whole(tok)
    local opens = select(2, tok:gsub("|c%x%x%x%x%x%x%x%x", ""))
    local closes = select(2, tok:gsub("|r", ""))
    local hs = select(2, tok:gsub("|h", ""))
    return opens <= closes and hs % 2 == 0
end

local probe
function TL.WrapLines(text, kind, size, width)
    if not (TL.body and TL.Unbounded) then return nil end
    if not probe then
        local ok, fs = pcall(TL.body.CreateFontString, TL.body, nil, "OVERLAY", "GameFontNormal")
        if not ok or not fs then return nil end
        probe = fs
        probe:Hide()
    end
    local tokens, buf = {}, nil
    for w in tostring(text or ""):gmatch("%S+") do
        buf = buf and (buf .. " " .. w) or w
        if Whole(buf) then tokens[#tokens + 1] = buf buf = nil end
    end
    if buf then tokens[#tokens + 1] = buf end
    if #tokens == 0 then return nil end
    Font(probe, kind, size)
    local lines, cur = {}, nil
    for _, tok in ipairs(tokens) do
        local try = cur and (cur .. " " .. tok) or tok
        probe:SetText(try)
        if cur and N(TL.Unbounded(probe), 0) > width then
            lines[#lines + 1] = cur
            cur = tok
        else
            cur = try
        end
    end
    if cur then lines[#lines + 1] = cur end
    return lines
end

function TL.TieQuotes(text, kind, size, width, first, n)
    if n < 2 or not tostring(text or ""):find('"', 1, true) then return end
    local seen = TL.foldSeen
    seen.paras = seen.paras + 1
    local ok, wrapped = pcall(TL.WrapLines, text, kind, size, width)
    -- (the hidden line must wrap as the page did, line for line, or nothing is tied)
    if not ok or type(wrapped) ~= "table" or #wrapped ~= n then
        seen.missed = seen.missed + 1
        return
    end
    local ties, count = TL.QuoteTies(wrapped)
    for k in pairs(ties) do
        local ln = TL.lines[first + k - 1]
        if ln then ln.tie = true end
    end
    seen.ties = seen.ties + count
end

function TL.TieBlock(first, last)
    if not (first and last) or last <= first then return end
    for k = first, last - 1 do
        if TL.lines[k] then TL.lines[k].tie = true end
    end
    TL.foldSeen.blocks = TL.foldSeen.blocks + 1
end

-- (13 Dec) the lead of a staged block goes with it: the wrapped lines of its
-- paragraph from the one where the lead sentence starts are tied to the
-- block, so the view never ends inside a name the lead holds ("Twilight
-- Lord | Kelris"). `p` is the paragraph's last laid line call (UI_TaleStory.lua)
function TL.TieLead(p)
    if type(p) ~= "table" or not p.first or (p.n or 0) < 1 then return end
    local seen = TL.foldSeen
    local ok, wrapped = pcall(TL.WrapLines, p.text, p.kind, p.size, p.width)
    if not ok or type(wrapped) ~= "table" or #wrapped ~= p.n then
        seen.missed = seen.missed + 1
        return
    end
    local plain = {}
    for k, l in ipairs(wrapped) do plain[k] = Bare(l) end
    local joined = table.concat(plain, " ")
    -- (where the last sentence starts: after the last stop that has more after it)
    local from, i = 1, 1
    while true do
        local _, b = joined:find('[%.!%?]"?%s+', i)
        if not b or b >= #joined then break end
        from, i = b + 1, b + 1
    end
    local at, off = p.n, 0
    for k, l in ipairs(plain) do
        if from <= off + #l then at = k break end
        off = off + #l + 1
    end
    for k = at, p.n do
        local ln = TL.lines[p.first + k - 1]
        if ln then ln.tie = true end
    end
    seen.leads = (seen.leads or 0) + (p.n - at + 1)
end

function TL.FoldLine(lines, k, at, vh)
    local j = k
    while j > 1 and lines[j - 1].tie and lines[j - 1].top >= at do j = j - 1 end
    if j == k then return k end
    -- (too much of the view would stand empty: the old cut)
    if lines[j].top - at < (vh or 0) * TL.FOLD.keep then return k end
    return j
end

-- what the fold did on the page just laid, for the next logout
function TL.SeeFold(at, vh)
    local seen = TL.foldSeen
    local cut, moved
    for k, ln in ipairs(TL.lines) do
        if ln.bottom > at + vh then
            if ln.top >= at then
                cut = k
                moved = k - TL.FoldLine(TL.lines, k, at, vh)
            end
            break
        end
    end
    local line = string.format("%d line(s) tied inside a quote in %d paragraph(s), %d paragraph(s) not measured, %d staged block(s), %d lead line(s) tied to a block; the first view %s",
        seen.ties, seen.paras, seen.missed, seen.blocks, seen.leads or 0,
        cut and (moved > 0 and ("ends " .. moved .. " line(s) early, above a quote") or "ends on a whole line outside any quote") or "shows the whole page")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("tale page1 fold", line) end
    if ns.Debug then ns.Debug("ui", "tale page 1 fold: " .. line) end
    return line
end

-- (1.4, wave 2) what the left page really is on the book, for the next
-- logout: the column's width and the body text's size in pixels, the
-- page's rect, how many scenes show before the fold, whether the foot cut
-- a quote, and which of the page's pieces show
local function Px(fr)
    local ok, es = pcall(function() return fr:GetEffectiveScale() end)
    return (ok and tonumber(es)) or 1
end
function TL.LeftFootCut()
    local at, vh = N(TL.scroll:GetVerticalScroll()), TL.ViewH()
    for k, ln in ipairs(TL.lines) do
        if ln.bottom > at + vh then
            if ln.top < at then return "no" end
            local j = TL.FoldLine and TL.FoldLine(TL.lines, k, at, vh) or k
            if j < k then return "no (ends " .. (k - j) .. " line(s) early, above a quote)" end
            if k > 1 and TL.lines[k - 1].tie then return "yes (a quote taller than half the view)" end
            return "no"
        end
    end
    return "no (the whole page shows)"
end
function TL.SeeLeft(why)
    local es = Px(TL.pageL)
    local _, bodySize = TL.LeftType("body", 17.5)
    local vh = TL.ViewH()
    local at = N(TL.scroll:GetVerticalScroll())
    local fit = 0
    for _, sc in ipairs(TL.scenes or {}) do
        if sc.bottom <= at + vh then fit = fit + 1 end
    end
    local rect = "not placed yet"
    local okR, l, t, w, h = pcall(function() return TL.pageL:GetLeft(), TL.pageL:GetTop(), TL.pageL:GetWidth(), TL.pageL:GetHeight() end)
    if okR and l and t and w and h then
        rect = string.format("%d,%d %dx%d px", math.floor(l * es + 0.5), math.floor(t * es + 0.5), math.floor(w * es + 0.5), math.floor(h * es + 0.5))
    end
    local line = string.format("%s: column %d px (%d units), body text %.1f px (%.1f units), scale %.3f, page %s, view %d units, scenes before the fold %d of %d, foot cut %s, card %s, ribbon %s, foot room %d, retell %s",
        tostring(why or "laid"), math.floor(TL.LEFT.w * es + 0.5), TL.LEFT.w, bodySize * es, bodySize, es, rect, math.floor(vh + 0.5),
        fit, #(TL.scenes or {}), TL.LeftFootCut(), (TL.cardBox and TL.cardBox:IsShown()) and "shown" or "hidden", TL.rib:IsShown() and "shown" or "hidden",
        TL.footRoom or 0, (TL.retell and TL.retell:IsShown()) and "shown" or "hidden")
    TL.leftSeen = line
    if ns.SelfCheckNote then ns.SelfCheckNote("tale left", line) end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("tale left column", string.format("%d px, body %.1f px, foot cut %s", math.floor(TL.LEFT.w * es + 0.5), bodySize * es, TL.LeftFootCut())) end
    if ns.Debug then ns.Debug("ui", "tale left " .. line) end
    return line
end
