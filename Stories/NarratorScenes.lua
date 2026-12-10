-- Retold - NarratorScenes.lua (1.1.0, writer overhaul phase 3)
-- Page 1 of the short tale, written from the story plan instead of cut
-- out of the finished book afterwards. Narrator.lua hands over the
-- book's own paragraphs as it put them together (every sentence whole,
-- with its mark: Tale.CUT before each, Tale.FOLLOWS when it leans on the
-- one before, Tale.MINOR when it is the first to go) with each
-- paragraph's rank from the plan; this lays them out as the few scenes
-- of Page 1, { head, text, startT, endT } each (the span of the run a
-- scene tells, in seconds from its first line), saved with the book as
-- st.taleScenes:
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
-- 1.1.0 (9 Dec, Page 1 balance): what was said no longer outlasts what
-- happened. Before anything is cut:
--  * lines one who had left the party said alone afterwards are not on
--    Page 1 (the book keeps them): the page closes on the run's end;
--  * the core beats are pinned: every lord named once, a step in
--    growing that earns its interlude (Tale.LevelTiers, read before the
--    roll is cut), the best prize, and an errand's payoff when a line
--    that set it up stays;
--  * a scene keeps Scenes.QUOTES quoted moments at most (a line and the
--    reply glued to it are one), the ones that landed most; a lone word
--    or two with nothing around it goes first, unless a fall followed.
-- Pins are kept and the rest is cut around them to the budget.
-- Data in, data out; no wording of its own. Local only.
local _, ns = ...
local Tale = ns.narratorTale

local Scenes = {}
ns.narratorScenes = Scenes

local FOLLOWS, MINOR, CUT, FILL, ECHO = Tale.FOLLOWS, Tale.MINOR, Tale.CUT, Tale.FILL, Tale.ECHO
Scenes.SPLIT_MIN = 90       -- words: a shorter tale is never cut into more scenes
Scenes.FLOOR = 50           -- words: a scene is not cut under this while another scene can still give
Scenes.TOLD = 5.5           -- how much a told sentence with no quote in it counts beside a quoted line (Spark)
-- (9 Dec, Page 1 balance)
Scenes.QUOTES = 2           -- quoted moments a scene keeps at most (a line and the reply glued to it are one)
Scenes.BARE = 2             -- words: a lone line this short, said with nothing around it, is the first quote to go
-- (10 Dec) one-word chat shorthand never takes a quote slot on Page 1 (the
-- "oom" mana voice epithet still reads the lines themselves)
Scenes.SHORTHAND = { oom = true, r = true, mb = true, sry = true, afk = true, brb = true, ty = true, gg = true }
Scenes.SETUP_FALL = 30      -- seconds: a line said this soon before a fall of the party sets it up, however short
Scenes.THREAD = 2           -- how much more a line counts when the book tells the errand it speaks of coming true

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- the words a sentence puts on the page (a level mark and an item mark
-- read as the words after their "="; a mark with no words reads as none)
function Scenes.Words(s)
    s = ns.StripColors(tostring(s or "")):gsub("%[level:[^=%]]*=%s*([^%]]-)%s*%]", "%1"):gsub("%[level:[^%]]*%]", "")
        :gsub("%[item:%s*[^=%]]-%s*=%s*([^%]]-)%s*%]", "%1")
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
        if mark == FOLLOWS or mark == MINOR or mark == FILL then s = piece:sub(2) else mark = nil end
        -- (Tale.ECHO stays inside the piece until Page 1 is put down)
        s = Trim(s:gsub("[" .. FOLLOWS .. MINOR .. CUT .. FILL .. "]", ""))
        if s ~= "" then
            -- (a sentence in passing that opens on "she" leans too: it is
            -- never kept without the one before it, and still goes first)
            if last and (mark == FOLLOWS or ((not mark or mark == MINOR or mark == FILL) and Scenes.Leans(s))) then
                last.s[#last.s + 1] = s
                last.words[#last.words + 1] = Words(s)
                last.fills[#last.s] = mark == FILL
                last.pins[#last.s] = false
                -- (a sentence of the tale's heart keeps the one it leans on)
                if not mark then last.minor, last.fill, last.held = false, false, #last.s end
            else
                -- (soul: a paragraph with a line someone really said, or
                -- hard words between friends; fill: the run's mechanics)
                last = { s = { s }, words = { Words(s) }, fills = { mark == FILL }, pins = { false }, minor = mark == MINOR or mark == FILL, fill = mark == FILL or para.fill or false,
                    soul = para.soul and mark ~= FILL, rank = para.rank or 2, weight = para.weight or 0, held = 1 }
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

-- a sentence that holds words someone really said, in quote marks
local function Said(s) return tostring(s or ""):find('"', 1, true) ~= nil end

-- (9 Dec) A piece of a unit that must stay on Page 1 just now. A pin is
-- why it stays ("lord", "level", "prize"), or for an errand's payoff the
-- lines that set it up: it holds while one of them is still on the page.
-- (Scenes.YIELD: when the pins alone would hold Page 1 over its budget,
-- they let go in this order, the errand's payoff first; Released says
-- which have let go while one page is laid out)
Scenes.YIELD = { "errand", "prize", "lord", "level" }
local Released = {}
local function Holds(u, i)
    local p = u.pins[i]
    if type(p) == "string" then return not Released[p] end
    if type(p) ~= "table" then return false end
    if Released.errand then return false end
    for _, need in ipairs(p) do
        if not need.u.gone then
            for _, s in ipairs(need.u.s) do if s == need.s then return true end end
        end
    end
    return false
end
local function PinFrom(u, i)
    for k = i, #u.s do if Holds(u, k) then return true end end
    return false
end
local function Pin(u, i, why, need)
    if not need then
        -- (of two reasons, the one that holds longest)
        local at = {}
        for k, y in ipairs(Scenes.YIELD) do at[y] = k end
        if type(u.pins[i]) ~= "string" or at[why] > at[u.pins[i]] then u.pins[i] = why end
        return
    end
    if type(u.pins[i]) == "string" then return end
    if type(u.pins[i]) ~= "table" then u.pins[i] = {} end
    table.insert(u.pins[i], need)
end
-- a piece and what leaned on it after it leave the unit
local function CutFrom(u, i)
    for k = #u.s, i, -1 do
        table.remove(u.s, k)
        table.remove(u.words, k)
        table.remove(u.fills, k)
        table.remove(u.pins, k)
    end
    if #u.s == 0 then u.gone = true end
    u.held = math.max(1, math.min(u.held, #u.s))
end
-- the words inside quote marks, and how many quotes
local function Quoted(s)
    local n, words = 0, 0
    for q in tostring(s or ""):gmatch('"([^"]*)"') do
        n = n + 1
        words = words + select(2, q:gsub("%S+", ""))
    end
    return n, words
end
-- a sentence whose one quote is only shorthand: "oom", "brb", "mb sry"
-- (three words at most, every one of them on the list)
function Scenes.Shorthand(s)
    local q = tostring(s or ""):match('"([^"]*)"')
    if not q then return false end
    local n = 0
    for w in q:lower():gmatch("[^%s%p]+") do
        n = n + 1
        if n > 3 or not Scenes.SHORTHAND[w] then return false end
    end
    return n > 0
end
-- How much the quoted lines of some sentences are worth keeping: the
-- best of them, from Spark (the book's own measure of each line it
-- quoted: said in character, laughed at, answered, shouted); a told
-- sentence with no quote counts Scenes.TOLD.
local function SparkOf(list, from, Spark)
    local best
    for i = from, #list do
        if Said(list[i]) then
            local n = (Spark and Spark(list[i])) or Scenes.TOLD
            if not best or n > best then best = n end
        end
    end
    return best or Scenes.TOLD
end

-- =========================================================
-- (9 Dec, Page 1 balance) Scenes.Settle(scenes, Look, Spark): the clean
-- close, the pins and the quote cap, on the scenes as Page 1 lays them
-- out, before the budget cuts anything. Look is Scenes.Look's table:
--   Said(sentence) -> { spark, late, sets, errands = { [quest] = true } }
--   lords = { names }, prize = the best prize's name,
--   Payoff(sentence) -> the quest whose errand the sentence tells,
--   Levels(scenes): sets b.tier on { { levels = { { who, n } } } }
-- =========================================================
local function Plain(s)
    return ns.StripColors(tostring(s or "")):gsub("%[level:[^%]]*%]", " "):gsub("%[item:%s*[^=%]]-%s*=%s*([^%]]-)%s*%]", "%1")
end

function Scenes.Settle(scenes, Look, Spark)
    local function Info(s) return Said(s) and Look.Said and Look.Said(s) or nil end
    -- 1. what one who had left the party said alone stays in the book
    for _, sc in ipairs(scenes) do
        for _, u in ipairs(sc.units) do
            for i = 1, #u.s do
                local info = not u.gone and Info(u.s[i])
                if info and info.late then CutFrom(u, i) break end
            end
        end
    end
    -- 2. the core beats
    local all = {}
    for si, sc in ipairs(scenes) do
        for _, u in ipairs(sc.units) do
            if not u.gone then
                for i = 1, #u.s do all[#all + 1] = { u = u, i = i, si = si, s = u.s[i] } end
            end
        end
    end
    --  * every lord named once: a sentence that tells, before one that
    --    only passes by, before one that leans on a quote (never a quote,
    --    never a level's own words)
    for _, lord in ipairs(Look.lords or {}) do
        local best, class
        for _, p in ipairs(all) do
            if not Said(p.s) and Plain(p.s):find(lord, 1, true) then
                local c = (p.u.fills[p.i] or (p.i == 1 and p.u.minor)) and 2 or 1
                for k = 1, p.i - 1 do if Said(p.u.s[k]) then c = 3 end end
                if not best or c < class then best, class = p, c end
            end
        end
        if best then Pin(best.u, best.i, "lord") end
    end
    --  * a step in growing that earns its interlude, read now from every
    --    level mark of the book (the same rule the tale reads later, so
    --    the step it chooses is still there to choose)
    if Look.Levels then
        local fake, marks = {}, {}
        for si = 1, #scenes do fake[si] = { levels = {} } end
        for _, p in ipairs(all) do
            for who, n in p.s:gmatch("%[level:%s*([^=%]]-)%s+(%d+)%s*=") do
                local b = { who = Trim(who), n = tonumber(n) }
                table.insert(fake[p.si].levels, b)
                marks[b] = p
            end
        end
        Look.Levels(fake)
        for b, p in pairs(marks) do
            if b.tier == "earned" then Pin(p.u, p.i, "level") end
        end
    end
    --  * the best prize, told once in the book
    if Look.prize and Look.prize ~= "" then
        for _, p in ipairs(all) do
            if p.s:find("[item: " .. Look.prize .. " =", 1, true) then Pin(p.u, p.i, "prize") break end
        end
    end
    --  * where the book tells an errand come true (the last time it does)
    local payoff = {}
    if Look.Payoff then
        for _, p in ipairs(all) do
            local q = not Said(p.s) and Look.Payoff(p.s)
            if q then payoff[q] = p end
        end
    end
    -- 3. the quoted moments of each scene: Scenes.QUOTES at most. A
    -- moment is a quoted piece and the quoted pieces leaning on it right
    -- after; a word or two another voice only added (behind Tale.ECHO) is
    -- a moment of its own, and may go while its answer stays.
    local function Moment(m, text)
        local n, w = Quoted(text)
        m.n, m.words = m.n + n, m.words + w
        local info = Info(text)
        local spark = (info and info.spark) or (Spark and Spark(text)) or Scenes.TOLD
        if not m.spark or spark > m.spark then m.spark = spark end
        if info and info.sets then m.sets = true end
        for q in pairs(info and info.errands or {}) do
            if payoff[q] then m.errands[q] = true m.thread = true end
        end
    end
    for _, sc in ipairs(scenes) do
        local moments = {}
        local function New(u, i, pos, part)
            local m = { u = u, from = i, to = i, pos = pos, n = 0, words = 0, errands = {}, part = part }
            moments[#moments + 1] = m
            return m
        end
        for k, u in ipairs(sc.units) do
            local m
            for i = 1, (u.gone and 0 or #u.s) do
                if Said(u.s[i]) then
                    local parts = {}
                    for part in (u.s[i] .. ECHO):gmatch("(.-)" .. ECHO) do parts[#parts + 1] = part end
                    if m and m.to == i - 1 then m.to = i else m = New(u, i, k + i / 100) end
                    Moment(m, parts[1])
                    for j = 2, #parts do
                        if Said(parts[j]) then Moment(New(u, i, k + i / 100 + j / 10000, parts[j]), parts[j]) end
                    end
                end
            end
        end
        for _, m in ipairs(moments) do
            m.pinned = not m.part and PinFrom(m.u, m.from)
            m.bare = m.n == 1 and m.words <= Scenes.BARE and not m.sets
            m.shorthand = m.n == 1 and m.words <= 3 and Scenes.Shorthand(m.part or m.u.s[m.from])
            m.score = (m.spark or Scenes.TOLD) + (m.thread and Scenes.THREAD or 0)
            if m.bare and m.from == 1 and not m.part then m.u.bare = true end
        end
        local order = {}
        for k, m in ipairs(moments) do order[k] = m end
        table.sort(order, function(a, b)
            if a.pinned ~= b.pinned then return a.pinned end
            if a.bare ~= b.bare then return b.bare end
            if a.score ~= b.score then return a.score > b.score end
            return a.pos < b.pos
        end)
        -- (a part another voice only added leaves its piece first; then
        -- whole moments, the latest first, so the pieces before stay put)
        local drop, kept = {}, 0
        for _, m in ipairs(order) do
            if m.shorthand and not m.pinned then drop[#drop + 1] = m
            else
                kept = kept + 1
                if kept > Scenes.QUOTES then drop[#drop + 1] = m end
            end
        end
        for _, m in ipairs(drop) do
            local u, i = m.u, m.from
            if m.part and not u.gone and u.s[i] then
                local at = u.s[i]:find(ECHO .. m.part, 1, true)
                if at then
                    u.s[i] = Trim((u.s[i]:sub(1, at - 1) .. u.s[i]:sub(at + #ECHO + #m.part)):gsub("%s%s+", " "))
                    u.words[i] = Words(u.s[i])
                end
            end
        end
        table.sort(drop, function(a, b) return a.pos > b.pos end)
        for _, m in ipairs(drop) do
            if not m.part and not m.pinned and not m.u.gone and m.u.s[m.from] then CutFrom(m.u, m.from) end
        end
        -- 4. a line about an errand that stays keeps the errand's payoff
        for k = 1, math.min(Scenes.QUOTES, #order) do
            local m = order[k]
            local s = not m.shorthand and not m.u.gone and m.u.s[m.from]
            if s then
                for q in pairs(m.errands) do
                    local p = payoff[q]
                    if p and not p.u.gone then
                        for i = 1, #p.u.s do
                            if p.u.s[i] == p.s then Pin(p.u, i, "errand", { u = m.u, s = s }) end
                        end
                    end
                end
            end
        end
    end
end

-- What the book knows of its own sentences, for Scenes.Settle: the lines
-- it quoted (pen.quoted: who, when, how much they landed), the lords of
-- the run, the best prize (the one Page 2 puts first, R.BestItem), the
-- errands it told (pen.errandsTold) and the run's lines for the steps in
-- growing (the tale's own Tale.LevelTiers). Data only.
function Scenes.Look(pen, read, adv)
    local Talk, E, R = ns.narratorTalk, ns.narratorErrands, ns.narrator
    local H = read.happened or {}
    local falls = {}
    for _, d in ipairs(H.deaths or {}) do falls[#falls + 1] = tonumber(d.t) end
    for _, w in ipairs(H.wipes or {}) do falls[#falls + 1] = tonumber(w.t) end
    local told, names = pen.errandsTold or {}, {}
    local look = { lords = {} }
    for _, b in ipairs(R.Bosses(read.events or {})) do look.lords[#look.lords + 1] = b.foe end
    local best = R.BestItem(adv)
    look.prize = best and best.name or nil
    -- (the quoted lines a sentence holds: a quote is the same words, or
    -- begins with them where the book set a closing mark)
    local function Lines(sentence)
        local out = {}
        for q in sentence:gmatch('"([^"]*)"') do
            for _, g in ipairs(pen.quoted or {}) do
                local t = tostring(g.text or "")
                if t ~= "" and (q == t or q:sub(1, #t) == t or (#t >= 8 and q:find(t, 1, true))) then out[#out + 1] = g end
            end
        end
        return out
    end
    function look.Said(sentence)
        local list = Lines(sentence)
        if #list == 0 then return nil end
        local info = { errands = {} }
        for _, g in ipairs(list) do
            local u = g.u or {}
            local n = Talk.Spark(u)
            if not info.spark or n > info.spark then info.spark = n end
            if u.parting then info.late = true end
            for _, ft in ipairs(falls) do
                local d = ft - (tonumber(u.tEnd or u.t) or -1e9)
                if d >= 0 and d <= Scenes.SETUP_FALL then info.sets = true end
            end
            for _, e in ipairs(told) do
                if e.q then
                    names[e.q] = names[e.q] or E.Names(e.q)
                    if E.About(e.q, u.text, names[e.q]) then info.errands[e.q] = true end
                end
            end
        end
        return info
    end
    function look.Payoff(sentence)
        local plain = ns.StripColors(sentence)
        local q
        for _, e in ipairs(told) do
            if e.s ~= "" and plain:find(ns.StripColors(e.s), 1, true) then q = e.q end
        end
        return q
    end
    -- (read.events are the run's own lines as the tale reads them, R.Events)
    function look.Levels(scenes)
        local Tl = ns.tale
        if Tl and Tl.LevelTiers then Tl.LevelTiers(adv, scenes, read.events or {}) end
    end
    return look
end

-- =========================================================
-- Scenes.Build(chapters, plan, Head, Spark, Look) -> { { head, text } }, words
--   chapters: { { head, pri, paras = { { text, rank, weight } } } }
--   Head(isLast): a title for the second half of a scene cut in two
--   Spark(sentence): how much the line quoted in it landed (nil: unknown)
--   Look (9 Dec, optional; Scenes.Look): what the book knows of its
--     sentences, for the pins, the quote cap and the clean close
-- =========================================================
function Scenes.Build(chapters, plan, Head, Spark, Look)
    Released = {}
    local budget = plan and plan.budget or { min = 160, max = 240, scenesMin = 2, scenesMax = 3 }
    local scenes = {}
    for _, ch in ipairs(chapters or {}) do
        local sc = { head = ch.head, pri = ch.pri, units = {} }
        for pi, p in ipairs(ch.paras or {}) do
            local from = #sc.units + 1
            Units(p.text, p, sc.units)
            for k = from, #sc.units do
                local u = sc.units[k]
                -- (the moments of the run the paragraph tells, from the plan)
                u.para, u.t0, u.t1 = pi, tonumber(p.t0), tonumber(p.t1)
            end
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
    -- (how long Page 1 of this book may be: about half of it)
    if plan and plan.budget and ns.narratorPlan and ns.narratorPlan.Page1 then budget = ns.narratorPlan.Page1(plan, total) end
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

    -- (9 Dec, Page 1 balance) before anything is cut: the clean close,
    -- the core beats pinned, the quoted moments capped
    if Look then
        Scenes.Settle(scenes, Look, Spark)
        total = 0
        for _, sc in ipairs(scenes) do total = total + SceneWords(sc) end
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
                        local said = false
                        for j = i, #u.s do said = said or Said(u.s[j]) end
                        -- (9 Dec: the narrator's words for the answer a quoted
                        -- line got are that moment's, and weigh what it does)
                        local from = i
                        for k = i - 1, 1, -1 do
                            if said then break end
                            if Said(u.s[k]) then from = k break end
                        end
                        cands[#cands + 1] = { tier = (u.fills[i] and 0) or ((u.soul or said) and 5) or (u.rank >= 3 and 4) or 2, rank = u.rank, weight = u.weight,
                            spark = SparkOf(u.s, from, Spark), pos = pos + i / 100, unit = u, at = i, scene = sc }
                    end
                end
                -- (1.1.0: a sentence of the way there that a told one only
                -- leans on by its "They ..." can go by itself: "From there
                -- the way led into ..." before "They brought down ...")
                -- (the sentence told before it in the same paragraph then
                -- stays, so the "They" still follows what it followed)
                if u.fills[1] and #u.s > 1 and not u.fills[2] and not first and Scenes.Leans(u.s[2]) == true
                    and tostring(u.s[2]):find("^They ") then
                    cands[#cands + 1] = { tier = 1, rank = u.rank, weight = u.weight, spark = 0, pos = pos, unit = u, head = true, free = true, scene = sc,
                        before = sc.units[k - 1] and sc.units[k - 1].para == u.para and sc.units[k - 1] or nil }
                end
                if UnitWords(u) > 0 and not first then
                    local tier
                    local said = false
                    for _, s in ipairs(u.s) do said = said or Said(s) end
                    -- (the run's mechanics go first of all, then what is told
                    -- in passing. 1.1.0: a line someone really said stays
                    -- longest wherever it stands, also in a paragraph of
                    -- lords summed up, and inside a spotlight the told
                    -- sentence with no quote goes before the quoted one)
                    if u.fill then tier = 0
                    elseif u.minor then tier = 1
                    elseif said then tier = (u.rank >= 3 and 6) or 5
                    elseif u.soul then tier = 5
                    elseif u.rank <= 1 then tier = 3
                    elseif u.rank == 2 then tier = 4
                    -- (a spotlight is cut into only when nothing else is left,
                    -- and never its first words)
                    elseif not leads then tier = 6 end
                    if tier then
                        cands[#cands + 1] = { tier = tier, rank = u.rank, weight = u.weight, spark = SparkOf(u.s, 1, Spark), pos = pos, unit = u, scene = sc,
                            bare = u.bare,
                            -- (what is only told in passing never holds a quote back: the floor of a scene is not for it)
                            free = tier == 1 }
                    end
                end
            end
        end
        -- (nil: pinned just now, so not yet; 9 Dec)
        local function Size(c)
            local u = c.unit
            if u.gone or u.pinned then return 0 end
            if c.head then
                if Holds(u, 1) then return nil end
                return (u.fills[1] and not (c.before and c.before.gone) and u.words[1]) or 0
            end
            if PinFrom(u, c.at or 1) then return nil end
            if not c.at then return UnitWords(u) end
            local n = 0
            for i = c.at, #u.s do n = n + (u.words[i] or 0) end
            return n
        end
        local function Sooner(a, b)
            if a.tier ~= b.tier then return a.tier < b.tier end
            -- (among lines really said, a lone word or two goes first, then
            -- the flat one before the one that landed)
            if a.tier >= 5 and (a.bare or false) ~= (b.bare or false) then return a.bare == true end
            if a.tier >= 5 and a.spark ~= b.spark then return a.spark < b.spark end
            if a.scene.words ~= b.scene.words then return a.scene.words > b.scene.words end
            if a.rank ~= b.rank then return a.rank < b.rank end
            if a.weight ~= b.weight then return a.weight < b.weight end
            return a.pos > b.pos
        end
        -- first only what leaves Page 1 at its least length or more (and
        -- no spotlight cut), then whatever it takes
        -- (1.1.0: and no scene is starved while another is still full: a
        -- cut that would leave its scene under Scenes.FLOOR words waits
        -- until every scene is down to that, so a first hour of lords and
        -- finds is not told in a line beside three long scenes of talk)
        -- (and what is only told in passing, the air of a place and the
        -- way there, goes before any line someone said, floor or no floor)
        -- (9 Dec: and when the pins alone are more than the page holds,
        -- they let go one kind at a time, Scenes.YIELD)
        for stage = 0, #Scenes.YIELD do
            if total <= budget.max then break end
            if stage > 0 then Released[Scenes.YIELD[stage]] = true end
            for pass = 1, 4 do
                while total > budget.max do
                    local best, size
                    for _, c in ipairs(cands) do
                        local n = not c.done and Size(c)
                        if n and n <= 0 then c.done = true
                        elseif n then
                            local roomy = c.scene.words - n >= Scenes.FLOOR
                            local may
                            if pass == 1 then may = c.tier < 5 and total - n >= budget.min and roomy
                            elseif pass == 2 then may = c.free
                            elseif pass == 3 then may = roomy
                            else may = true end
                            if may and (not best or Sooner(c, best)) then best, size = c, n end
                        end
                    end
                    if not best then break end
                    local u = best.unit
                    if best.head then
                        if best.before then best.before.pinned = true end
                        table.remove(u.s, 1)
                        table.remove(u.words, 1)
                        table.remove(u.fills, 1)
                        table.remove(u.pins, 1)
                        u.held = math.max(1, u.held - 1)
                        for _, c in ipairs(cands) do if c.unit == u and c.at then c.at = c.at - 1 end end
                    elseif best.at then
                        -- (and what leaned on it in turn)
                        for i = #u.s, best.at, -1 do
                            table.remove(u.s, i)
                            table.remove(u.words, i)
                            table.remove(u.fills, i)
                            table.remove(u.pins, i)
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
    end

    -- (a sentence of the run's mechanics that opens on a word for the
    -- one before it, "Then came ...", goes with the sentence it leaned on)
    local before
    for _, sc in ipairs(scenes) do
        for _, u in ipairs(sc.units) do
            if not u.gone and u.minor and before and before.gone and Scenes.Leans(u.s[1]) and not PinFrom(u, 1) then
                u.gone = true
                total = total - UnitWords(u)
            end
            before = u
        end
    end

    local out = {}
    for _, sc in ipairs(scenes) do
        local parts = {}
        -- (the two-page overhaul) the span of the run the scene's kept
        -- words tell, so the map and the ribbon stand on the moment itself
        -- instead of guessing it from the names in the prose
        local t0, t1
        for _, u in ipairs(sc.units) do
            if not u.gone then
                for _, s in ipairs(u.s) do parts[#parts + 1] = (s:gsub(ECHO, "")) end
                if u.t0 and u.t1 then
                    t0 = t0 and math.min(t0, u.t0) or u.t0
                    t1 = t1 and math.max(t1, u.t1) or u.t1
                end
            end
        end
        if #parts > 0 then out[#out + 1] = { head = sc.head, text = table.concat(parts, " "), startT = t0, endT = t1 } end
    end
    return (#out > 0 and out or nil), total
end
