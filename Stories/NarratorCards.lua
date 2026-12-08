-- Retold - NarratorCards.lua (1.0.4)
-- The talk behind a telling. Where the built-in writer quotes a friend,
-- tells the answer a chant got, or says that two friends had words,
-- Page 1 of the short tale lets those words open what was really said:
-- the lines of that exchange from the log, in the order they were said.
--  * Cards.Note(pen, words, kind, u, ex): the writer notes, while it
--    tells, which words of a sentence stand for which line (u) or which
--    exchange (ex). kind: "chant", "quote" or "words" (hard words).
--  * Cards.Attach(scenes, pen, read): once Page 1 is laid out, a scene
--    keeps the notes whose words it still holds:
--        scene.talk = { { w, kind, lines = { { who, text } } } }
--    saved with the book in st.taleScenes; TaleBuild.lua makes the cards
--    and the links from it. A book's own pages stay as they are.
-- The lines are the speakers' own, cleaned the way a quote is
-- (NarratorSpeech Tidy): a swear is never printed, noise and keyboard
-- smashes are left out, a long line is cut at a word. A card is made only
-- when it has more to show than the words it opens from; one card an
-- exchange, PER_SCENE a scene and PER_TALE a tale at most. Nothing is
-- added to what was said. Local only: a shared book carries no scenes.
local _, ns = ...
local S = ns.narratorSpeech
local Ex = ns.narratorExchanges

local Cards = {}
ns.narratorCards = Cards

Cards.LINES = 6         -- the card's box holds six lines
Cards.LINE_MAX = 150    -- letters of one line
Cards.PER_SCENE = 3
Cards.PER_TALE = 8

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
    local text = S.Tidy(part, P.Cap)
    -- (a chant is all noise to the quote rules, and is kept)
    if not text and v.cheer and not S.HasSwear(part) then text = S.Clean(part) end
    if not text or text == "" or Ex.IsSmash(text) then return nil end
    if #text > Cards.LINE_MAX then
        text = text:sub(1, Cards.LINE_MAX):gsub("%s+%S*$", "") .. "..."
    elseif not text:find("[%.!%?]$") then
        text = text .. "."
    end
    return (text:gsub("^%l", string.upper))
end

-- The lines of an exchange, LINES at most, around the line the tale
-- quotes (u), or nil when there is nothing more to show than that line
function Cards.Lines(ex, u, P)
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
    if #all > Cards.LINES then from = math.max(1, math.min((at or 1) - 1, #all - Cards.LINES + 1)) end
    local out = {}
    for k = from, math.min(#all, from + Cards.LINES - 1) do out[#out + 1] = all[k] end
    return out
end

function Cards.Attach(scenes, pen, read)
    if type(scenes) ~= "table" or not pen.talk then return 0 end
    local total, done = 0, {}
    for _, note in ipairs(pen.talk) do
        local ex = note.ex or ExchangeOf(read, note.u)
        if ex and not done[ex] and total < Cards.PER_TALE then
            for _, sc in ipairs(scenes) do
                if #(sc.talk or {}) < Cards.PER_SCENE and tostring(sc.text or ""):find(note.w, 1, true) then
                    local lines = Cards.Lines(ex, note.u, pen.P)
                    if lines then
                        sc.talk = sc.talk or {}
                        sc.talk[#sc.talk + 1] = { w = note.w, kind = note.kind, lines = lines }
                        done[ex], total = true, total + 1
                    end
                    break
                end
            end
        end
    end
    return total
end
