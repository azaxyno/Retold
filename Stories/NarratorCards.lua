-- Retold - NarratorCards.lua (1.1.0)
-- The talk behind a telling. Where the built-in writer quotes a friend,
-- tells the answer a chant got, or says that two friends had words,
-- Page 1 of the short tale lets those words open what was really said:
-- the lines of that exchange from the log, in the order they were said.
--  * Cards.Note(pen, words, kind, u, ex): the writer notes, while it
--    tells, which words of a sentence stand for which line (u) or which
--    exchange (ex). kind: "chant", "quote", "words" (hard words) or
--    "told" (1.2: Tier 1, a routine line the narrator tells in its own fixed
--    words, NarratorTier1.lua: the sentence is the card's link, the typed
--    lines are in the card or the sentence leaves Page 1).
--  * Cards.Attach(scenes, pen, read): once Page 1 is laid out, a scene
--    keeps the notes whose words it still holds:
--        scene.talk = { { w, kind, lines = { { who, text } } } }
--    saved with the book in st.taleScenes; TaleBuild.lua makes the cards
--    and the links from it. A book's own pages stay as they are. (9 Dec:
--    talk Page 1 no longer quotes joins a card of its scene; a scene that
--    quotes someone but has no card takes its strongest cut exchange.)
-- The lines are the speakers' own, as typed (NarratorSpeech Clean takes
-- only the game's codes out). 1.1.0 (the author): a card is the record of
-- the exchange, so every line of it is there, a bare "yes" or "lol" too;
-- nothing is left out as noise. A long line is cut at a word. A card is made only
-- when it has more to show than the words it opens from; one card an
-- exchange a scene, PER_SCENE a scene and PER_TALE a tale at most. Nothing is
-- added to what was said. Local only: a shared book carries no scenes.
local _, ns = ...
local S = ns.narratorSpeech

local Cards = {}
ns.narratorCards = Cards

Cards.LINES = 12        -- lines of one card at most (the card's box grows with them: UI_TaleLinks.lua)
Cards.BEFORE = 2        -- lines shown before the quoted one, so the question that started it is there
Cards.LINE_MAX = 150    -- letters of one line
Cards.PER_SCENE = 3
Cards.PER_TALE = 8
Cards.CUT_MORE = 8      -- (9 Dec) lines of talk Page 1 no longer quotes that a card of its scene may take on

local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end

function Cards.Note(pen, words, kind, u, ex)
    -- (a link opens and closes on a letter or a number)
    words = tostring(words or ""):gsub("^[^%w]+", ""):gsub("[^%w]+$", "")
    if words == "" or words:find("[|%[%]]") or not (u or ex) then return end
    pen.talk = pen.talk or {}
    pen.talk[#pen.talk + 1] = { w = words, kind = kind, u = u, ex = ex }
end

local function ExchangeOf(read, u)
    local map = read.exOf
    if not map then
        map = {}
        for _, ex in ipairs(read.exchanges or {}) do
            for _, v in ipairs(ex.utts) do map[v] = ex end
        end
        read.exOf = map
    end
    return map[u]
end

-- one line of the log, fit to show, or nil
local function Line(part, v, P)
    local text = S.Clean(part)
    if not text or text == "" then return nil end
    if #text > Cards.LINE_MAX then
        text = text:sub(1, Cards.LINE_MAX):gsub("%s+%S*$", "") .. "..."
    elseif not text:find("[%.!%?]$") then
        text = text .. "."
    end
    return (text:gsub("^%l", string.upper))
end

-- The lines of an exchange, LINES at most, around the line the tale
-- quotes (u), or nil when there is nothing more to show than that line
function Cards.Lines(ex, u, P, most)
    most = most or Cards.LINES
    local all, at, others = {}, nil, 0
    for _, v in ipairs(ex.utts) do
        local who = First(P.Full(v.who))
        for _, part in ipairs(v.parts or { v.text }) do
            local text = Line(part, v, P)
            if text then
                all[#all + 1] = { who = who, text = text }
                if v == u then at = at or #all else others = others + 1 end
            end
        end
    end
    if #all < 2 or (u and others == 0) then return nil end
    local from = 1
    if #all > most then from = math.max(1, math.min((at or 1) - Cards.BEFORE, #all - most + 1)) end
    local out = {}
    for k = from, math.min(#all, from + most - 1) do out[#out + 1] = all[k] end
    return out
end

-- the time a note stands at: its line's, else its exchange's
local function TimeOf(note)
    return tonumber(note.u and note.u.t) or tonumber(note.ex and note.ex.t)
end

-- (9 Dec) the lines of one line said, as a card shows them
local function OwnLines(u, P)
    local out = {}
    for _, part in ipairs(u.parts or { u.text }) do
        local text = Line(part, u, P)
        if text then out[#out + 1] = { who = First(P.Full(u.who)), text = text } end
    end
    return out
end

-- how strong an exchange is: the spark of its lines (Talk.Spark)
local function Strength(ex)
    local Talk, n = ns.narratorTalk, 0
    for _, v in ipairs(ex.utts or {}) do n = n + (Talk and Talk.Spark and Talk.Spark(v) or 0) end
    return n
end

-- (9 Dec) does a scene still hold a note's words: a quote's words where
-- the quote opens, so a bare "why" never opens from the narrator's own
local function Holds(sc, note)
    local text = tostring(sc.text or "")
    if note.kind == "words" or note.kind == "told" then return text:find(note.w, 1, true) ~= nil end
    return text:find('"' .. note.w, 1, true) ~= nil
end

function Cards.Attach(scenes, pen, read)
    if type(scenes) ~= "table" or not pen.talk then return 0 end
    -- shown: an exchange some card holds; done[sc]: one card an exchange a scene
    local total, shown, done, when = 0, {}, {}, {}
    local function Add(sc, w, kind, lines, t, ex)
        sc.talk = sc.talk or {}
        sc.talk[#sc.talk + 1] = { w = w, kind = kind, lines = lines }
        when[sc.talk[#sc.talk]] = t
        done[sc] = done[sc] or {}
        done[sc][ex] = true
        shown[ex], total = true, total + 1
    end
    -- (9 Dec) every kept quote whose exchange has another line opens it,
    -- in each scene that quotes it
    for _, note in ipairs(pen.talk) do
        local ex = note.ex or ExchangeOf(read, note.u)
        if ex and total < Cards.PER_TALE then
            for _, sc in ipairs(scenes) do
                if not (done[sc] and done[sc][ex]) and #(sc.talk or {}) < Cards.PER_SCENE
                    and Holds(sc, note) then
                    local lines = Cards.Lines(ex, note.u, pen.P)
                    if lines then Add(sc, note.w, note.kind, lines, note.u and note.u.t or nil, ex) end
                    break
                end
            end
        end
    end
    -- (9 Dec) a scene that quotes someone, has talk Page 1 no longer
    -- quotes and no card at all: its strongest cut exchange opens from
    -- the kept quote nearest to it, with that quote's own line, in the
    -- order said. A scene that quotes nobody gets no card.
    for _, sc in ipairs(scenes) do
        local a, b = tonumber(sc.startT), tonumber(sc.endT)
        if #(sc.talk or {}) == 0 and a and b and total < Cards.PER_TALE then
            local best, bestN
            for _, note in ipairs(pen.talk) do
                local ex = note.ex or ExchangeOf(read, note.u)
                local t = TimeOf(note)
                if ex and not shown[ex] and #ex.utts >= 2 and t and t >= a and t <= b and Cards.Lines(ex, nil, pen.P) then
                    local n = Strength(ex)
                    if not bestN or n > bestN then best, bestN = ex, n end
                end
            end
            local at, gap
            if best then
                local bt = tonumber(best.t) or tonumber(best.utts[1] and best.utts[1].t) or a
                for _, note in ipairs(pen.talk) do
                    local t = note.u and tonumber(note.u.t)
                    if t and note.kind ~= "words" and Holds(sc, note) then
                        local d = math.abs(t - bt)
                        if not gap or d < gap then at, gap = note, d end
                    end
                end
            end
            if at then
                local own2 = at.ex or ExchangeOf(read, at.u)
                local own = own2 ~= best and OwnLines(at.u, pen.P) or {}
                local lines = Cards.Lines(best, nil, pen.P, math.max(2, Cards.LINES - #own))
                local bt = tonumber(best.t) or tonumber(best.utts[1] and best.utts[1].t) or at.u.t
                local first, second = own, lines
                if bt < at.u.t then first, second = lines, own end
                local merged = {}
                for _, l in ipairs(first) do merged[#merged + 1] = l end
                for _, l in ipairs(second) do merged[#merged + 1] = l end
                Add(sc, at.w, at.kind, merged, at.u.t, best)
                if own2 then shown[own2] = true end
            end
        end
    end
    -- (9 Dec, Page 1 balance) talk Page 1 no longer quotes is not lost
    -- from the cards: its lines join the card of the scene that tells
    -- that stretch of the run, the one nearest in time, in the order they
    -- were said (Cards.CUT_MORE lines more at most)
    for _, note in ipairs(pen.talk) do
        local ex = note.ex or ExchangeOf(read, note.u)
        local t = note.u and tonumber(note.u.t)
        if ex and not shown[ex] and t then
            local into, gap
            for _, sc in ipairs(scenes) do
                local a, b = tonumber(sc.startT), tonumber(sc.endT)
                for _, tk in ipairs(sc.talk or {}) do
                    local d = when[tk] and a and b and ((t >= a and t <= b) and math.abs(t - when[tk]) or nil)
                    if d and (not gap or d < gap) then into, gap = tk, d end
                end
            end
            local room = into and Cards.LINES + Cards.CUT_MORE - #into.lines or 0
            local lines = room >= 2 and Cards.Lines(ex, note.u, pen.P, math.min(room, Cards.CUT_MORE)) or nil
            if lines then
                local merged = {}
                local first, second = into.lines, lines
                if t < when[into] then first, second = lines, into.lines end
                for _, l in ipairs(first) do merged[#merged + 1] = l end
                for _, l in ipairs(second) do merged[#merged + 1] = l end
                into.lines = merged
                shown[ex] = true
            end
        end
    end
    -- (1.2, Tier 1) a routine line the narrator told in its own words: its typed
    -- lines must be in a card of its own scene. A card of its own while the caps
    -- allow; else the lines join the card nearest in time; if that is impossible
    -- the sentence leaves Page 1 (the book keeps it). Never a told sentence
    -- without its lines (Lint.Invariants).
    local told, left = 0, 0
    for _, note in ipairs(pen.talk) do
        if note.kind == "told" and note.u then
            local u = note.u
            local sc
            -- (the scene whose sentence is this speaker's: two people may have the same words)
            local first = tostring(pen.P and pen.P.Full and pen.P.Full(u.who) or u.who or ""):match("^(%S+)") or ""
            local function Spoken(c)
                local text = tostring(c.text or "")
                local a = text:find(note.w, 1, true)
                while a do
                    if first == "" or text:sub(math.max(1, a - #first - 40), a - 1):find(first, 1, true) then return true end
                    a = text:find(note.w, a + 1, true)
                end
                return false
            end
            for _, c in ipairs(scenes) do if Holds(c, note) and Spoken(c) then sc = c break end end
            if not sc then for _, c in ipairs(scenes) do if Holds(c, note) then sc = c break end end end
            if sc then
                local mine = OwnLines(u, pen.P)
                local ex = ExchangeOf(read, u)
                local function Has(tk)
                    local have = {}
                    for _, l in ipairs(tk.lines or {}) do have[l.text] = true end
                    for _, l in ipairs(mine) do if not have[l.text] then return false end end
                    return true
                end
                local ok = #mine > 0
                if ok then
                    local own = false
                    for _, tk in ipairs(sc.talk or {}) do if tk.w == note.w and Has(tk) then own = true end end
                    if not own then
                        if #(sc.talk or {}) < Cards.PER_SCENE and total < Cards.PER_TALE then
                            local lines = ex and Cards.Lines(ex, u, pen.P) or nil
                            local hold = lines
                            if hold then
                                local seen = {}
                                for _, l in ipairs(hold) do seen[l.text] = true end
                                for _, l in ipairs(mine) do if not seen[l.text] then hold = nil break end end
                            end
                            Add(sc, note.w, "told", hold or mine, u.t, ex or {})
                        else
                            local into, gap
                            local t = tonumber(u.t)
                            for _, tk in ipairs(sc.talk or {}) do
                                local d = when[tk] and t and math.abs(t - when[tk]) or 0
                                if not gap or d < gap then into, gap = tk, d end
                            end
                            local have = {}
                            if into then for _, l in ipairs(into.lines) do have[l.text] = true end end
                            local add = {}
                            for _, l in ipairs(mine) do if not have[l.text] then add[#add + 1] = l end end
                            if into and #into.lines + #add <= Cards.LINES + Cards.CUT_MORE then
                                local merged = {}
                                local first, second = into.lines, add
                                if t and when[into] and t < when[into] then first, second = add, into.lines end
                                for _, l in ipairs(first) do merged[#merged + 1] = l end
                                for _, l in ipairs(second) do merged[#merged + 1] = l end
                                into.lines = merged
                            else
                                ok = false
                            end
                        end
                    end
                end
                if ok then
                    sc.tier1 = sc.tier1 or {}
                    local raw = {}
                    for _, part in ipairs(u.parts or { u.text }) do
                        local c = S.Clean(part)
                        if c and c ~= "" then raw[#raw + 1] = c end
                    end
                    sc.tier1[#sc.tier1 + 1] = { w = note.w, raw = raw }
                    told = told + 1
                else
                    -- the sentence leaves Page 1
                    local text = tostring(sc.text or "")
                    local a, b = text:find(note.w, 1, true)
                    if a then
                        local from, to = 1, #text
                        for i = a - 1, 1, -1 do
                            local ch = text:sub(i, i)
                            if ch == "\n" or (ch == " " and text:sub(i - 1, i - 1):find("[%.!%?\"]")) then from = i + 1 break end
                        end
                        for i = b + 1, #text do
                            local ch = text:sub(i, i)
                            if ch == "\n" then to = i - 1 break end
                            if ch:find("[%.!%?]") and (i == #text or text:sub(i + 1, i + 1):find("[%s\"]")) then to = i break end
                        end
                        sc.text = (text:sub(1, from - 1) .. text:sub(to + 1)):gsub("  +", " "):gsub("^ +", ""):gsub(" +$", "")
                        left = left + 1
                    end
                end
            end
        end
    end
    Cards.lastTold, Cards.lastLeft = told, left
    return total
end
