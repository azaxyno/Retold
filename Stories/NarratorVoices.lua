-- Retold - NarratorVoices.lua (1.1.0, Run B fixes)
-- What ONE voice kept doing through a run: the tank calling the way and
-- the targets, a friend asking the way again, one pressing everyone to go
-- faster, one calling for mana. NarratorExchanges.lua reads what friends
-- said to each other; this reads what a single friend said again and
-- again, so a trait is told with its setup and a later line is not quoted
-- out of the blue.
--   Voices.Choose(read) -> { { kind, who, n, moments, t, from, share,
--       answered }, ... } (at most L.voiceMax, one per person), best first
--       kind: "leading", "lost", "hurrying" or "mana" (L.voices)
--       n: the lines of that kind; moments: the spells they came in
--       t / from: the time of the last / first such line
--       answered: the line in character that answered the last one
-- The kinds are one table in NarratorLexicon.lua (L.voices): an order
-- table, the speech acts, cue words and phrases, and a floor. A trait
-- needs its floor of lines, and for orders also a share of the party's
-- orders (or the tank's role), so a quiet helper is never painted as
-- bossy. Reads the run only, stores nothing, never random.
local _, ns = ...

local Voices = {}
ns.narratorVoices = Voices

local function WordsOf(text)
    local out = {}
    for w in tostring(text or ""):lower():gmatch("[%a']+") do out[#out + 1] = w end
    return out
end

-- an order: the line opens on one (after a name, a class or "all")
local function IsOrder(part, P)
    local L = ns.NarratorLexicon()
    local low = tostring(part or ""):lower()
    if low:find("?", 1, true) then return false end
    for _, ph in ipairs(L.voiceOrderPhrases) do if low:find(ph, 1, true) then return true end end
    local words = WordsOf(low)
    for i = 1, math.min(3, #words) do
        local w = words[i]
        if L.voiceOrder[w] then return true end
        -- (only a name, a class or a small word may stand before it)
        if not (L.voiceAddress[w] or L.class[w] or (P and P.Person and P.Person(w))) then return false end
    end
    return false
end

-- how many of an utterance's lines are of this kind
local function Lines(def, u, P)
    local L = ns.NarratorLexicon()
    local byAct = 0
    for _, a in ipairs(u.acts or {}) do
        if def.acts and def.acts[a.act] then byAct = byAct + 1 end
        if def.orders and a.act == "tell" then byAct = byAct + 1 end
    end
    local byPart = 0
    for _, part in ipairs(u.parts or {}) do
        local hit = false
        if def.orders and IsOrder(part, P) then hit = true end
        local low = tostring(part):lower()
        if def.cues then for _, w in ipairs(WordsOf(low)) do if def.cues[w] then hit = true end end end
        if def.phrases then for _, ph in ipairs(def.phrases) do if low:find(ph, 1, true) then hit = true end end end
        if hit then byPart = byPart + 1 end
    end
    return math.max(byAct, byPart)
end

function Voices.Choose(read)
    local L = ns.NarratorLexicon()
    local P = read.people
    local counts = {}   -- [kind][who] = { n, times = { t... }, lastU }
    local totals = {}   -- [kind] = lines the whole party said
    for _, def in ipairs(L.voices) do counts[def.kind], totals[def.kind] = {}, 0 end
    for _, u in ipairs(read.utts or {}) do
        if u.kind == "chat" and u.party and not u.meme and not u.cheer then
            for _, def in ipairs(L.voices) do
                local n = Lines(def, u, P)
                if n > 0 then
                    local c = counts[def.kind][u.who]
                    if not c then c = { n = 0, times = {} } counts[def.kind][u.who] = c end
                    c.n = c.n + n
                    c.times[#c.times + 1] = u.t
                    c.lastU, c.firstT = u, c.firstT or u.t
                    totals[def.kind] = totals[def.kind] + n
                end
            end
        end
    end
    local found = {}
    for order, def in ipairs(L.voices) do
        for who, c in pairs(counts[def.kind]) do
            -- (the spells of the run it came in: lines a few minutes apart are two)
            local moments, last = 0, nil
            for _, t in ipairs(c.times) do
                if not last or t - last >= L.voiceGap then moments = moments + 1 end
                last = t
            end
            local share = totals[def.kind] > 0 and c.n / totals[def.kind] or 0
            local p = P.by and P.by[who]
            local ok = c.n >= (def.floor or 3) and moments >= (def.moments or 1)
            if ok and def.share then
                ok = share >= def.share or (def.tank and p and p.role == "TANK" or false)
            end
            if ok then
                local th = { kind = def.kind, who = who, n = c.n, moments = moments, t = c.lastU.t, from = c.firstT, share = share,
                    order = order, lastU = c.lastU }
                -- the line in character that answered the last one: the
                -- joke the thread sets up
                for _, v in ipairs(read.utts or {}) do
                    if v.t > c.lastU.tEnd + L.voiceAnswer then break end
                    if v.kind == "chat" and v.party and v.who ~= who and v.t >= c.lastU.t and (v.inCharacter or v.landed or v.punchline) then
                        th.answered = v
                        break
                    end
                end
                th.score = th.n + (th.answered and 2 or 0)
                found[#found + 1] = th
            end
        end
    end
    table.sort(found, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if a.order ~= b.order then return a.order < b.order end
        return a.who < b.who
    end)
    local out, taken = {}, {}
    for _, th in ipairs(found) do
        if #out < L.voiceMax and not taken[th.who] then
            taken[th.who] = true
            out[#out + 1] = th
        end
    end
    return out
end

function Voices.Describe(th)
    return string.format("voice %s %s n=%d moments=%d t=%d%s", th.kind, tostring(th.who), th.n, th.moments, th.t, th.answered and " answered" or "")
end
