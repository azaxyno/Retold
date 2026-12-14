-- Retold - NarratorExchanges.lua (1.1.0, writer overhaul phase 2)
-- The built-in writer's ear for a conversation. NarratorMoments.lua reads
-- each thing said on its own; this reads what a few friends said TO EACH
-- OTHER: consecutive party chat within EX_GAP seconds is one exchange
-- (two voices, or one voice in a burst), with
--     { t, tEnd, speakers, utts, turns, intent, confidence, trigger,
--       bestQuote, playful, thin, tongue }
--  * intent: dispute, strategy, panic, banter, celebration, lore_rp,
--    route_debate, or the neutral "discussion". Conservative on purpose:
--    a label is given only above CONFIDENCE_BAR, and a "dispute" only for
--    two or more voices with clear blame cues and nothing playful in it
--    (friendly teasing is never told as a fight).
--  * friction (1.1.0, phase 3): hard words between two voices whatever
--    the tone (blame cues from both, three or more in all), with voices
--    (who they were) and topic ("pace" when the lines were about how
--    fast to go). The story plan tells it as a beat in its own words.
--  * trigger: the nearest wipe, death, boss kill, fight or loot within
--    TRIGGER_REACH seconds ({ kind, e, dt }), or nil.
--  * bestQuote: only a line that may be quoted (said in character, a
--    chant or cheer, or another tongue). Table talk ("pull", "adds",
--    "oom") feeds the intent and is never quoted.
--  * reply (1.1.0): the answer a chant or a cheer got from the next
--    voice ({ who, to, u, brush, kind, noun, hurry }): a brush-off ("shut
--    up"), whom to fight instead, said as an order ("grind some gnolls":
--    kind is a creature word of the language, noun any other word, which
--    counts only when the run met such a foe), and whether the line
--    pressed for time. Never a question, never part of hard words. The
--    tale tells it in the narrator's own words (talk.reply.*), unquoted.
-- One pass over the utterances (O(N)). Reads the run, stores nothing.
-- Cue words are one table per language (CUES), like the phrase banks.
local _, ns = ...

local Ex = {}
ns.narratorExchanges = Ex

local EX_GAP = 40          -- seconds between two lines of one exchange
local EX_MAX = 150         -- an exchange never runs longer than this
local TRIGGER_REACH = 45
local CONFIDENCE_BAR = 0.6
local REPLY_WITHIN = 30    -- seconds: an answer to a chant comes at once

local function Set(list) local s = {} for _, w in ipairs(list) do s[w] = true end return s end
-- creature words as they are told ("gnolls"), found by either number
-- ("gnoll", "gnolls"; "wolf=wolves" names the one that is not the other
-- without its s)
local function Kinds(list)
    local s = {}
    for token in list:gmatch("%S+") do
        local one, many = token:match("^(.-)=(.+)$")
        many = many or token
        s[many:lower()] = many
        s[(one or many:gsub("s$", "")):lower()] = many
    end
    return s
end

local CUES = {
    en = {
        dispute = Set({ "stop", "fault", "blame", "idiot", "noob", "stupid", "wtf", "ffs", "annoying", "useless", "terrible", "incompetent" }),
        disputePhrases = { "your fault", "not my fault", "gotta stop", "stop pulling", "stop with", "taking so long", "dont care", "don't care",
            "told you", "shut up", "why did you", "why are you", "why do you", "you keep", "you always", "stop it" },
        strategy = Set({ "pull", "pulls", "pulling", "pulled", "add", "adds", "tank", "aggro", "cc", "sheep", "trap", "stun", "kite", "oom",
            "drink", "drinks", "heal", "healer", "dps", "interrupt", "kick", "focus", "skull", "patrol", "pack", "mob", "mobs", "boss",
            "careful", "wait", "los", "mana", "cooldown", "cd",
            -- (phase 6: a warning about what a foe does, and where to stand)
            "silence", "silences", "immune", "stand", "spread", "stack", "range", "behind" }),
        route = Set({ "left", "right", "stairs", "ramp", "door", "tunnel", "path", "route", "skip", "shortcut", "upstairs", "downstairs", "where", "corridor" }),
        routePhrases = { "this way", "which way", "go back", "wrong way", "that way", "the way" },
        panic = Set({ "help", "run", "dying", "dead", "die", "omg", "rez", "res", "fleeing", "wipe", "wiped" }),
        celebrate = Set({ "gg", "wp", "grats", "congrats", "nice", "yay", "woo", "whoo", "woohoo", "finally", "gj", "hooray" }),
        celebratePhrases = { "well done", "lets go", "let's go", "we did it", "good job", "nice one" },
        cheer = Set({ "yay", "yaay", "woo", "whoo", "woohoo", "hooray", "hurray", "huzzah", "hooah", "hoorah", "hurrah", "pow", "ya", "tada" }),
        pace = Set({ "time", "long", "slow", "slower", "slowly", "fast", "faster", "hurry", "quick", "quicker", "finished", "late" }),
        pacePhrases = { "taking so long", "by now", "mass pull", "stop pulling", "without stopping", "too fast", "too slow", "wait for" },
        cheerPhrases = { "lok'tar", "lok tar", "for the horde", "for the alliance", "for azeroth", "for the light", "for the king", "for the queen", "victory" },
        -- the answer a chant got: a brush-off, an order to fight something, a push for time
        brush = Set({ "stfu", "hush", "shush", "shh", "shhh" }),
        brushPhrases = { "shut up", "shut it", "zip it", "be quiet", "quiet down", "pipe down", "stop singing", "no singing", "less singing",
            "quit singing", "enough singing", "save your breath", "knock it off", "cut it out", "stop that" },
        order = Set({ "grind", "kill", "farm", "hunt", "fight", "slay", "smash", "focus", "pull" }),
        orderLead = Set({ "and", "then", "just", "go", "now", "lets", "let's" }),
        orderFill = Set({ "some", "the", "those", "these", "that", "this", "more", "a", "few", "on", "all", "your", "our" }),
        hurryPhrases = { "losing xp", "losing exp", "losing time", "wasting time", "waste of time", "no time", "hurry up", "get moving", "get going" },
        kinds = Kinds("gnolls kobolds murlocs boars wolf=wolves bears spiders bandits thief=thieves Defias pirates ogres trolls orcs goblins "
            .. "undead skeletons zombies ghouls ghosts demons imps elementals harpy=harpies centaurs quilboars naga satyrs furbolgs raptors "
            .. "crocolisks tigers panthers gorillas basilisks scorpids hyenas vultures buzzards yetis whelps drakes worgs worgen cultists "
            .. "troggs oozes slimes bats lions crabs turtles makrura silithid=silithids giants golems treants wisps"),
    },
}
local C = CUES.en

local function WordsOf(text)
    local out = {}
    for w in tostring(text or ""):lower():gmatch("[%a']+") do out[#out + 1] = w end
    return out
end

local function Count(set, phrases, words, low)
    local n = 0
    for _, w in ipairs(words) do if set[w] then n = n + 1 end end
    for _, p in ipairs(phrases or {}) do if low:find(p, 1, true) then n = n + 1 end end
    return n
end

-- A line that is only a keyboard smash ("asdfgh", "jkljkl") or marks
function Ex.IsSmash(text)
    local low = tostring(text or ""):lower():gsub("[%s%p]", "")
    if low == "" then return true end
    if #low >= 5 and not low:find("[aeiouy]") then return true end
    for _, row in ipairs({ "qwertyuiop", "asdfghjkl", "zxcvbnm" }) do
        if #low >= 4 and #low <= 12 and row:find(low:sub(1, 4), 1, true) and row:find(low:sub(-3), 1, true) then return true end
    end
    return false
end

-- 1.1.0: a warning shouted in capitals ("DONT CLICK IT"): two words or
-- more, nearly all capitals, no smash, no chant, no "GG"
function Ex.IsShout(text)
    text = tostring(text or "")
    local letters = select(2, text:gsub("%a", ""))
    local caps = select(2, text:gsub("%u", ""))
    if letters < 6 or caps / letters <= 0.85 or text:find("[%[%]|/=]") then return false end
    local words, long = 0, 0
    local L = ns.NarratorLexicon()
    for w in text:lower():gmatch("[%a']+") do
        words = words + 1
        if #w >= 3 and not L.laugh[w] and not L.kinds.praise[w] then long = long + 1 end
    end
    return not (words < 2 or long < 1 or Ex.IsSmash(text) or Ex.IsCheer(text))
end

-- A playful chant or battle cry ("assembly party pow pow pow yay ya yay"):
-- a word said three times running, two cheer words, or a known cry. It is
-- never filtered out and is told with a lighter verb (verb.cheer).
function Ex.IsCheer(text)
    text = tostring(text or "")
    if #text > 160 or text:find("[%[%]|/=]") then return false end
    local low = text:lower()
    local words = WordsOf(low)
    if #words == 0 or #words > 16 then return false end
    for _, p in ipairs(C.cheerPhrases) do if low:find(p, 1, true) then return true end end
    local run, hits = 1, 0
    for i, w in ipairs(words) do
        if C.cheer[w] then hits = hits + 1 end
        if i > 1 and w == words[i - 1] and #w >= 2 then
            run = run + 1
            if run >= 3 then return true end
        else
            run = 1
        end
    end
    return hits >= 2
end

-- What the next voice answered a chant with, or nil: read from that
-- line's own words only. An order counts at the head of a line, or after
-- "and" once the line has brushed the chant off; a question is no answer.
local NONE = {}
function Ex.ReplyOf(v)
    local brush, kind, noun, hurry = false, nil, nil, false
    for _, part in ipairs(v.parts or { v.text }) do
        local low = tostring(part or ""):lower()
        if low:find("?", 1, true) then return nil end
        local words = WordsOf(low)
        if Count(C.brush, C.brushPhrases, words, low) > 0 then brush = true end
        if Count(NONE, C.hurryPhrases, words, low) > 0 then hurry = true end
        for k, w in ipairs(words) do
            if C.order[w] and not kind and not noun and (k == 1 or (brush and C.orderLead[words[k - 1]])) then
                local j = k + 1
                while words[j] and C.orderFill[words[j]] and j <= k + 3 do j = j + 1 end
                local what = words[j]
                if what and C.kinds[what] then kind = C.kinds[what]
                elseif what and #what >= 4 and not C.orderFill[what] then noun = what end
            end
        end
    end
    if not (brush or kind or noun) then return nil end
    return { brush = brush, kind = kind, noun = noun, hurry = hurry }
end

-- =========================================================
-- 1.3 (the narrator slice): the shape of an exchange, one name beside its
-- intent (data only; the new Page 1 reads it, behind its switch). From the
-- strictest: panic (a fight going wrong), wayback (talk on the way back
-- after the party fell, Plan.RunBack), chant, rp (in character), volley
-- (Ex.VOLLEY_TURNS turns or more of two voices or more inside
-- Ex.VOLLEY_SECS seconds), questions (a "why" or "how" answered). nil
-- when none. Table talk feeds the shape like any line and is still never
-- quoted; no word list for language, nothing scored for it.
-- =========================================================
Ex.VOLLEY_SECS, Ex.VOLLEY_TURNS = 30, 4
function Ex.Volley(utts)
    for i = 1, #utts do
        local turns, voices, last = 0, {}, nil
        for j = i, #utts do
            local u = utts[j]
            if (u.t or 0) - (utts[i].t or 0) > Ex.VOLLEY_SECS then break end
            if u.who ~= last then turns = turns + 1 last = u.who end
            voices[u.who or ""] = true
            local n = 0
            for _ in pairs(voices) do n = n + 1 end
            if turns >= Ex.VOLLEY_TURNS and n >= 2 then return true end
        end
    end
    return false
end
function Ex.Shape(ex, read)
    if ex.intent == "panic" then return "panic" end
    local Plan = ns.narratorPlan
    if read and not read.world and Plan and Plan.RunBack and Plan.RunBack(read, ex) then return "wayback" end
    for _, u in ipairs(ex.utts) do if u.cheer then return "chant" end end
    if ex.intent == "lore_rp" then return "rp" end
    if Ex.Volley(ex.utts) then return "volley" end
    if ex.qa then return "questions" end
    return nil
end
-- read.talk: how much the party said, as one value. lines (the party's own
-- lines), perHour, density = silent | some | chatty | heavy (bounds in
-- NarratorSignals.lua, Sig.B), shapes (exchanges with a shape) and byShape.
function Ex.Talk(read)
    local B = ns.narratorSignals and ns.narratorSignals.B or {}
    local lines = tonumber((read.counts or {}).said) or 0
    local hours = math.max((tonumber(read.duration) or 0) / 3600, 0.25)
    local per = math.floor(lines / hours + 0.5)
    local d = "silent"
    if lines >= (B.quiet or 8) and per >= (B.heavy or 110) then d = "heavy"
    elseif lines >= (B.quiet or 8) and per >= (B.chatty or 45) then d = "chatty"
    elseif per >= (B.some or 12) or lines >= (B.quiet or 8) then d = "some" end
    local by, n = {}, 0
    for _, ex in ipairs(read.exchanges or {}) do
        if ex.shape then by[ex.shape] = (by[ex.shape] or 0) + 1 n = n + 1 end
    end
    return { lines = lines, perHour = per, density = d, shapes = n, byShape = by }
end

local PRIORITY = { wipe = 1, death = 2, bosskill = 3, fight = 4, loot = 5 }

local function Finish(ex, read, evs, cursor)
    local lines, speakers, seen = 0, {}, {}
    local say = {}
    for _, u in ipairs(ex.utts) do
        lines = lines + #u.parts
        if not seen[u.who] then seen[u.who] = true speakers[#speakers + 1] = u.who end
        say[#say + 1] = table.concat(u.parts, " ")
    end
    ex.speakers = speakers
    -- only talk with two voices, or one voice in a burst, is an exchange
    if not ((#speakers >= 2 and #ex.utts >= 2) or lines >= 3) then return nil end
    ex.turns = 1
    for i = 2, #ex.utts do if ex.utts[i].who ~= ex.utts[i - 1].who then ex.turns = ex.turns + 1 end end
    ex.t, ex.tEnd = ex.utts[1].t, ex.utts[#ex.utts].tEnd

    -- the nearest thing that happened, if any
    while evs[cursor.i] and evs[cursor.i].t < ex.t - TRIGGER_REACH do cursor.i = cursor.i + 1 end
    local best, bestDist
    local k = cursor.i
    while evs[k] and evs[k].t <= ex.tEnd + TRIGGER_REACH do
        local e = evs[k]
        local dist = e.t < ex.t and ex.t - e.t or (e.t > ex.tEnd and e.t - ex.tEnd or 0)
        if not best or dist < bestDist or (dist == bestDist and PRIORITY[e.kind] < PRIORITY[best.kind]) then best, bestDist = e, dist end
        k = k + 1
    end
    ex.trigger = best and { kind = best.kind, e = best, dt = bestDist } or nil

    -- what the voices did
    local disputeBy, disputeHits, strat, route, panic, cele, ic, friendly, cheers = {}, 0, 0, 0, 0, 0, 0, false, 0
    local allThrow, best1, bestScore = true, nil, -1
    local pace, qa = 0, 0
    local on = { strategy = 0, route_debate = 0, panic = 0, celebration = 0, lore_rp = 0 }
    ex.linesOf = on
    for i, u in ipairs(ex.utts) do
        local low = say[i]:lower()
        local words = WordsOf(low)
        local d = Count(C.dispute, C.disputePhrases, words, low)
        if d > 0 then disputeBy[u.who] = true disputeHits = disputeHits + d end
        local s1, r1, p1 = Count(C.strategy, nil, words, low), Count(C.route, C.routePhrases, words, low), Count(C.panic, nil, words, low)
        local c1 = not u.cheer and Count(C.celebrate, C.celebratePhrases, words, low) or 0
        strat, route, panic, cele = strat + s1, route + r1, panic + p1, cele + c1
        pace = pace + Count(C.pace, C.pacePhrases, words, low)
        if u.inCharacter then ic = ic + 1 end
        -- (phase 4: how many of its lines carry each kind's cue, so a long
        -- talk about many things is not told as one kind of talk)
        if s1 > 0 then on.strategy = on.strategy + 1 end
        if r1 > 0 then on.route_debate = on.route_debate + 1 end
        if p1 > 0 then on.panic = on.panic + 1 end
        if c1 > 0 then on.celebration = on.celebration + 1 end
        if u.inCharacter then on.lore_rp = on.lore_rp + 1 end
        if u.banter or u.isBanter or u.laugh or u.hasLaugh or u.landed or u.isComeback or u.comeback then friendly = true end
        if u.cheer then cheers = cheers + 1 end
        -- (1.1.0: a "why" or "how" answered flatly, beside laughter or not)
        if u.qaQ then qa = qa + 1 friendly = true end
        if u.shout and not ex.shout then ex.shout = u end
        if not u.throwaway then allThrow = false end
        if u.tongue and not ex.tongue then ex.tongue = u.tongue.lang end
        -- the one line that may be quoted: a chant, a tongue, a line in character
        local kind = (u.cheer and "chant") or (u.tongue and u.act == "tongue" and "tongue") or (u.inCharacter and "line") or nil
        if kind then
            local score = (u.score or 0) + (kind == "tongue" and 3 or 0)
            if score > bestScore then best1, bestScore = { who = u.who, text = u.text, kind = kind, u = u }, score end
        end
    end
    ex.bestQuote = best1
    ex.qa = qa > 0 and qa or nil
    ex.playful = friendly or cheers > 0
    ex.thin = allThrow and cheers == 0 and cele == 0
    local nDisputers = 0
    for _ in pairs(disputeBy) do nDisputers = nDisputers + 1 end
    if nDisputers >= 2 and (disputeHits >= 3 or (disputeHits >= 2 and not friendly)) then
        ex.friction, ex.voices = true, {}
        for _, who in ipairs(speakers) do if disputeBy[who] then ex.voices[#ex.voices + 1] = who end end
        ex.topic = pace >= 2 and "pace" or nil
    end
    -- the answer a chant got from the next voice (never inside hard words)
    if cheers > 0 and not ex.friction then
        for i, u in ipairs(ex.utts) do
            local v = ex.utts[i + 1]
            if u.cheer and v and v.who ~= u.who and not v.cheer and v.t - (u.tEnd or u.t) <= REPLY_WITHIN then
                local r = Ex.ReplyOf(v)
                if r then
                    r.who, r.to, r.u = v.who, u.who, v
                    u.reply, ex.reply = r, r
                end
                break
            end
        end
    end

    -- the intent, strictest first
    local intent, conf = "discussion", 0.5
    local near = ex.trigger and ex.trigger.kind
    if nDisputers >= 2 and disputeHits >= 2 then
        -- blame between two voices; teasing between friends is only talk
        if not friendly then intent, conf = "dispute", math.min(0.9, 0.55 + 0.1 * disputeHits) end
    elseif panic >= 2 and (near == "death" or near == "wipe" or near == "fight") then
        intent, conf = "panic", math.min(0.9, 0.5 + 0.1 * panic)
    elseif (cele >= 1 and (near == "bosskill" or near == "loot" or near == "wipe")) or cele >= 2
        or (cheers > 0 and not friendly and near == "bosskill") then
        intent, conf = "celebration", math.min(0.9, 0.55 + 0.1 * cele)
    elseif route >= 2 and route >= strat then
        intent, conf = "route_debate", math.min(0.85, 0.5 + 0.1 * route)
    elseif strat >= 2 then
        intent, conf = "strategy", math.min(0.85, 0.5 + 0.1 * strat)
    elseif ic >= 2 or (ic >= 1 and ic * 2 >= #ex.utts and #ex.utts >= 2) then
        intent, conf = "lore_rp", math.min(0.9, 0.5 + 0.15 * ic)
    elseif friendly or cheers > 0 then
        intent, conf = "banter", 0.65
    end
    if conf < CONFIDENCE_BAR then intent = "discussion" end
    ex.intent, ex.confidence = intent, conf
    ex.shape = Ex.Shape(ex, read)
    return ex
end

-- read.exchanges: the exchanges of the run, in order
function Ex.Build(read)
    local out = {}
    local evs = {}
    for _, e in ipairs(read.events or {}) do
        if PRIORITY[e.kind] and tonumber(e.t) then evs[#evs + 1] = e end
    end
    local cursor = { i = 1 }
    local cur
    local function Close()
        if cur then
            local ex = Finish(cur, read, evs, cursor)
            if ex then out[#out + 1] = ex end
            cur = nil
        end
    end
    for _, u in ipairs(read.utts or {}) do
        if u.kind == "chat" and u.party and not Ex.IsSmash(u.text) then
            if cur and u.t - cur.utts[#cur.utts].tEnd <= EX_GAP and u.t - cur.utts[1].t <= EX_MAX then
                cur.utts[#cur.utts + 1] = u
            else
                Close()
                cur = { utts = { u } }
            end
        end
    end
    Close()
    return out
end

-- =========================================================
-- 1.2 (two tiers of chat, Tier 2): in the chapter book an exchange keeps
-- Ex.QUOTES quoted moments at most, the best by Talk.Spark (the earlier
-- one when they tie). A moment is a line with what goes with it: the
-- question and its answer, a line and its punchline, the line a "why" was
-- asked about, a word or two another added, a sorry it drew. Lines of the
-- fall, an arc, a chant, another tongue or a goodbye are not counted;
-- neither is what the narrator tells in its own words (Tier 1). The lines
-- that go are not told; they stay in the Full Log and, on the two pages,
-- in the talk cards. Page 1 keeps one or two as before (Scenes.QUOTES).
-- =========================================================
Ex.QUOTES = 3
local DEPENDENT = { setup = true, echo = true, reply = true }
function Ex.CapQuotes(read)
    local Talk = ns.narratorTalk
    local T1 = ns.narratorTier1
    local dropped = 0
    local ctx = { P = read.people, read = read }
    for _, ex in ipairs(read.exchanges or {}) do
        local cands, at = {}, {}
        for _, u in ipairs(ex.utts or {}) do
            if u.picked and not DEPENDENT[u.picked] and u.picked ~= "farewell" and u.picked ~= "goodbye" and u.kind == "chat" and u.party
                and not u.throwaway and not (u.afterFall or u.inArc or u.lastWords or u.byFire or u.goodbye or u.cheer or u.tongue
                or u.meme or u.stranger or u.parting) and not (T1 and T1.Match(u, ctx)) then
                cands[#cands + 1] = u
                at[u] = #cands
            end
        end
        if #cands > Ex.QUOTES then
            -- moments: the lines that lean on each other are one
            local root = {}
            for i = 1, #cands do root[i] = i end
            local function Find(i) while root[i] ~= i do root[i] = root[root[i]] i = root[i] end return i end
            local function Join(a, b)
                if a and b and at[a] and at[b] then root[Find(at[a])] = Find(at[b]) end
            end
            for _, u in ipairs(cands) do
                Join(u, u.answers) Join(u, u.comeback) Join(u, u.qaSetup) Join(u, u.qaA) Join(u, u.echo) Join(u, u.replyKept)
                Join(u, u.tooSoon) Join(u, u.afterSoon) Join(u, u.banter)
                -- a punchline, a quick answer and a comeback lean on the line before them
                if (u.punchline or u.isBanter or u.isComeback) and u.n then Join(u, (read.utts or {})[u.n - 1]) end
            end
            local best, order, members = {}, {}, {}
            for i, u in ipairs(cands) do
                local r = Find(i)
                local sp = Talk and Talk.Spark and Talk.Spark(u) or 0
                -- (spoke too soon and its word of reply is a moment the book is told for)
                if u.tooSoon or u.afterSoon or u.punchline then sp = sp + 50 end
                if not best[r] then best[r] = { spark = sp, first = i } order[#order + 1] = r members[r] = {}
                else best[r].spark = math.max(best[r].spark, sp) best[r].first = math.min(best[r].first, i) end
                members[r][#members[r] + 1] = { u = u, spark = sp, i = i }
            end
            -- (counted in lines: a moment is taken whole while the lines left allow it; the first
            -- moment alone is cut to its best lines when it is longer than the cap)
            table.sort(order, function(a, b)
                if best[a].spark ~= best[b].spark then return best[a].spark > best[b].spark end
                return best[a].first < best[b].first
            end)
            local keepLine, used = {}, 0
            for _, r in ipairs(order) do
                local m = members[r]
                if used + #m <= Ex.QUOTES then
                    for _, x in ipairs(m) do keepLine[x.u] = true end
                    used = used + #m
                elseif used == 0 then
                    table.sort(m, function(x, y) if x.spark ~= y.spark then return x.spark > y.spark end return x.i < y.i end)
                    -- (a kept line always with its setup: the line it answers goes first)
                    local n, byU = 0, {}
                    for _, x in ipairs(m) do byU[x.u] = true end
                    for k = 1, #m do
                        if n >= Ex.QUOTES then break end
                        local x = m[k]
                        if not keepLine[x.u] then
                            -- the line it cannot stand without: the line a "why" asks about, the line a
                            -- punchline or comeback follows (a plain or quick answer may stand alone, as before)
                            local u, setup = x.u, nil
                            if type(u.qaSetup) == "table" and byU[u.qaSetup] then setup = u.qaSetup end
                            if not setup and (u.punchline or u.isComeback) and u.n then
                                local v = (read.utts or {})[u.n - 1]
                                if v and byU[v] then setup = v end
                            end
                            if setup and not keepLine[setup] then
                                -- (both, or neither: a line never stands without its setup)
                                if n + 2 <= Ex.QUOTES then keepLine[setup] = true keepLine[u] = true n = n + 2 end
                            else
                                keepLine[u] = true n = n + 1
                            end
                        end
                    end
                    used = n
                end
            end
            if used > 0 then
                local gone = {}
                for _, u in ipairs(cands) do
                    if not keepLine[u] then u.picked = nil gone[u] = true dropped = dropped + 1 end
                end
                -- what only went with a line that went
                for _, v in ipairs(ex.utts) do
                    if DEPENDENT[v.picked or ""] then
                        local owner = v.echo or v.replyKept
                        if not owner then
                            for _, u in ipairs(ex.utts) do if u.qaSetup == v then owner = u end end
                        end
                        if owner and gone[owner] then v.picked = nil dropped = dropped + 1 end
                    end
                end
            end
        end
    end
    read.quotesCapped = dropped
    return dropped
end
