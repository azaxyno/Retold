-- Retold - NarratorScenes.lua (1.0.4, writer overhaul phase 3)
-- Page 1 of the short tale, written from the story plan instead of cut
-- out of the finished book afterwards. Narrator.lua hands over the
-- book's own paragraphs as it put them together (every sentence whole,
-- with its mark: Tale.CUT before each, Tale.FOLLOWS when it leans on the
-- one before, Tale.MINOR when it is the first to go) with each
-- paragraph's rank from the plan; this lays them out as the few scenes
-- of Page 1, { head, text } each, saved with the book as st.taleScenes:
--  * the chapters (the plan's acts) are the scenes, joined or split to
--    the plan's number of scenes;
--  * when the book is longer than Page 1 may be (plan.budget), the least
--    of it goes first: sentences in passing, then what only leans on
--    another sentence, then whole paragraphs told in passing, then plain
--    ones; a spotlight and the first words of a scene always stay;
--  * a sentence that leans on another is never kept without it, and no
--    sentence is ever cut: Page 1 is made of whole sentences of the book;
--  * when the book is shorter than Page 1 could be, that is all there
--    is: nothing is added that the run does not hold.
-- Data in, data out; no wording of its own. Local only.
local _, ns = ...
local Tale = ns.narratorTale

local Scenes = {}
ns.narratorScenes = Scenes

local FOLLOWS, MINOR, CUT = Tale.FOLLOWS, Tale.MINOR, Tale.CUT
Scenes.SPLIT_MIN = 90       -- words: a shorter tale is never cut into more scenes

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- the words a sentence puts on the page (a level mark is drawn as a
-- beat of its own, an item mark reads as its name)
function Scenes.Words(s)
    s = ns.StripColors(tostring(s or "")):gsub("%[level:[^%]]*%]", ""):gsub("%[item:%s*[^=%]]-%s*=%s*([^%]]-)%s*%]", "%1")
    return select(2, s:gsub("%S+", ""))
end
local Words = Scenes.Words

-- a sentence with no mark that still opens on a word for the sentence
-- before it ("She ...", "Then ...", "There ...")
local LEAN = {}
for w in ("he she it they his her its their him them then but there"):gmatch("%S+") do LEAN[w] = true end
function Scenes.Leans(s)
    local first = ns.StripColors(tostring(s or "")):lower():match("^%s*([%a']+)")
    return first ~= nil and LEAN[first] == true
end

-- The sentences of a paragraph as units: one sentence that stands on
-- its own, and the ones that lean on it after it
local function Units(text, para, into)
    local last
    for piece in tostring(text or ""):gmatch("[^" .. CUT .. "]+") do
        local mark = piece:sub(1, 1)
        local s = piece
        if mark == FOLLOWS or mark == MINOR then s = piece:sub(2) else mark = nil end
        s = Trim(Tale.Unmark(s))
        if s ~= "" then
            -- (a sentence in passing that opens on "she" leans too: it is
            -- never kept without the one before it, and still goes first)
            if last and (mark == FOLLOWS or ((not mark or mark == MINOR) and Scenes.Leans(s))) then
                last.s[#last.s + 1] = s
                last.words[#last.words + 1] = Words(s)
                -- (a sentence of the tale's heart keeps the one it leans on)
                if not mark then last.minor, last.held = false, #last.s end
            else
                last = { s = { s }, words = { Words(s) }, minor = mark == MINOR, rank = para.rank or 2, weight = para.weight or 0, held = 1 }
                into[#into + 1] = last
            end
        end
    end
end

local function UnitWords(u)
    local n = 0
    for _, w in ipairs(u.words) do n = n + w end
    return n
end
local function SceneWords(sc)
    local n = 0
    for _, u in ipairs(sc.units) do if not u.gone then n = n + UnitWords(u) end end
    return n
end

-- =========================================================
-- Scenes.Build(chapters, plan, Head) -> { { head, text } }, words
--   chapters: { { head, pri, paras = { { text, rank, weight } } } }
--   Head(isLast): a title for the second half of a scene cut in two
-- =========================================================
function Scenes.Build(chapters, plan, Head)
    local budget = plan and plan.budget or { min = 160, max = 240, scenesMin = 2, scenesMax = 3 }
    local scenes = {}
    for _, ch in ipairs(chapters or {}) do
        local sc = { head = ch.head, pri = ch.pri, units = {} }
        for pi, p in ipairs(ch.paras or {}) do
            local from = #sc.units + 1
            Units(p.text, p, sc.units)
            for k = from, #sc.units do sc.units[k].para = pi end
        end
        if #sc.units > 0 then scenes[#scenes + 1] = sc end
    end
    if #scenes == 0 then return nil, 0 end

    -- too many scenes: the two neighbours that are lightest together
    -- become one, under the name of the one the story turns on
    while #scenes > budget.scenesMax do
        local at, least
        for i = 1, #scenes - 1 do
            local n = SceneWords(scenes[i]) + SceneWords(scenes[i + 1])
            if not least or n < least then at, least = i, n end
        end
        local a, b = scenes[at], table.remove(scenes, at + 1)
        local pa, pb = a.pri or SceneWords(a), b.pri or SceneWords(b)
        local shift = 0
        for _, u in ipairs(a.units) do shift = math.max(shift, u.para or 0) end
        for _, u in ipairs(b.units) do
            u.para = (u.para or 0) + shift
            a.units[#a.units + 1] = u
        end
        if pb > pa then a.head, a.pri = b.head, b.pri end
    end
    local total = 0
    for _, sc in ipairs(scenes) do total = total + SceneWords(sc) end
    -- too few for a tale with this much in it: the longest scene is cut
    -- in two between the paragraphs nearest its middle (a tale of a few
    -- lines stays one scene)
    while #scenes < budget.scenesMin and total >= Scenes.SPLIT_MIN do
        local at, most = nil, 0
        for i, sc in ipairs(scenes) do
            local n = SceneWords(sc)
            if n > most and sc.units[1].para ~= sc.units[#sc.units].para then at, most = i, n end
        end
        if not at then break end
        local sc, run, cut, best = scenes[at], 0, nil, nil
        for k = 1, #sc.units - 1 do
            run = run + UnitWords(sc.units[k])
            if sc.units[k].para ~= sc.units[k + 1].para then
                local off = math.abs(run - most / 2)
                if not best or off < best then cut, best = k, off end
            end
        end
        if not cut then break end
        local second = { head = Head and Head(at == #scenes) or sc.head, pri = sc.pri, units = {} }
        for k = cut + 1, #sc.units do second.units[#second.units + 1] = sc.units[k] end
        for k = #sc.units, cut + 1, -1 do table.remove(sc.units, k) end
        table.insert(scenes, at + 1, second)
    end

    -- over the budget: the least of it goes first, one piece at a time,
    -- from the scene that is longest just then (so no scene is emptied
    -- while another keeps everything)
    if total > budget.max then
        local cands = {}
        local pos = 0
        for _, sc in ipairs(scenes) do
            sc.words = SceneWords(sc)
            -- (a scene keeps its opening: the first sentence that is not
            -- one in passing)
            local opens = 1
            for k, u in ipairs(sc.units) do
                if not u.minor then opens = k break end
            end
            local seen = {}
            for k, u in ipairs(sc.units) do
                pos = pos + 1
                local first = k == opens
                local leads = not seen[u.para]
                seen[u.para] = true
                -- (what only leans on another sentence, from the last one
                -- back; a spotlight keeps such words as long as a plain
                -- paragraph keeps its own)
                for i = #u.s, 2, -1 do
                    if i > u.held and u.words[i] > 0 then
                        cands[#cands + 1] = { tier = u.rank >= 3 and 4 or 2, rank = u.rank, weight = u.weight, pos = pos + i / 100, unit = u, at = i, scene = sc }
                    end
                end
                if UnitWords(u) > 0 and not first then
                    local tier
                    if u.minor then tier = 1
                    elseif u.rank <= 1 then tier = 3
                    elseif u.rank == 2 then tier = 4
                    -- (a spotlight is cut into only when nothing else is left,
                    -- and never its first words)
                    elseif not leads then tier = 5 end
                    if tier then cands[#cands + 1] = { tier = tier, rank = u.rank, weight = u.weight, pos = pos, unit = u, scene = sc } end
                end
            end
        end
        local function Size(c)
            local u = c.unit
            if u.gone then return 0 end
            if not c.at then return UnitWords(u) end
            local n = 0
            for i = c.at, #u.s do n = n + (u.words[i] or 0) end
            return n
        end
        local function Sooner(a, b)
            if a.tier ~= b.tier then return a.tier < b.tier end
            if a.scene.words ~= b.scene.words then return a.scene.words > b.scene.words end
            if a.rank ~= b.rank then return a.rank < b.rank end
            if a.weight ~= b.weight then return a.weight < b.weight end
            return a.pos > b.pos
        end
        -- first only what leaves Page 1 at its least length or more (and
        -- no spotlight cut), then whatever it takes
        for pass = 1, 2 do
            while total > budget.max do
                local best, size
                for _, c in ipairs(cands) do
                    if not c.done then
                        local n = Size(c)
                        if n <= 0 then c.done = true
                        elseif (pass == 2 or (c.tier < 5 and total - n >= budget.min)) and (not best or Sooner(c, best)) then best, size = c, n end
                    end
                end
                if not best then break end
                local u = best.unit
                if best.at then
                    -- (and what leaned on it in turn)
                    for i = #u.s, best.at, -1 do
                        table.remove(u.s, i)
                        table.remove(u.words, i)
                    end
                else
                    u.gone = true
                end
                best.done = true
                best.scene.words = best.scene.words - size
                total = total - size
            end
        end
    end

    local out = {}
    for _, sc in ipairs(scenes) do
        local parts = {}
        for _, u in ipairs(sc.units) do
            if not u.gone then
                for _, s in ipairs(u.s) do parts[#parts + 1] = s end
            end
        end
        if #parts > 0 then out[#out + 1] = { head = sc.head, text = table.concat(parts, " ") } end
    end
    return (#out > 0 and out or nil), total
end
