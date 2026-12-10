-- Retold - NarratorMeanwhile.lua (1.1.0, writer overhaul)
-- "Meanwhile": what a friend did while away from the party. A friend who
-- stays grouped and online is still part of the adventure; the recording
-- keeps what changed for them as plain [APART] facts (went to a place,
-- reached a level, fell, is up again, came back: NarratorRead.lua reads
-- them). Now and then the book tells a short passage from that friend's
-- side. Three jobs, one subject:
--  * Mw.Spans(events, people): the facts gathered per friend into spells
--    apart { who, from, to, places, steps, level, fell, up, back }. A
--    [LEVEL] or [DEATH] line of that friend inside the spell is theirs
--    too (it becomes an apart fact), so the party's own story never says
--    someone fell in its fight who was a zone away.
--  * Mw.Choose(read, plan): which spells are told. Smart on purpose: a
--    spell is told only from Mw.MIN points (a step or a fall alone, or a
--    journey of two places and the way back; going somewhere and coming
--    back is nothing special, and neither is standing still or being
--    AFK, for which the recording writes no fact at all); at most
--    Mw.MOST of them in a book, the richest first (ties by the Run-ID
--    seed); a walk back after dying with the party (Mw.CORPSE) is no
--    journey. It gives the plan no moment, no weight, no spotlight and
--    no words to count, and a run with next to nothing of its own
--    (Mw.OWN_MIN, Mw.RUN_MIN) tells none: a thin run stays thin
--    (Narrator.lua also leaves the passage out of a brief book and
--    never counts it as told).
--  * Tale.WALK.meanwhile: the passage itself, a paragraph of its own at
--    the time the friend came back (or of their last fact), worded in
--    NarratorPlanWords.lua. Only the facts: where, a step (never its
--    number), a fall, getting up, coming back. No reason, no mood, no
--    fight, no company is ever added.
-- Nothing here is random and nothing is stored. Local only.
local _, ns = ...
local Tale = ns.narratorTale
local Levels = ns.narratorLevels
local WALK = Tale.WALK
local FOLLOWS = Tale.FOLLOWS

local Mw = {}
ns.narratorMeanwhile = Mw

Mw.MIN = 3                                  -- points a spell apart needs to be told
Mw.SCORE = { place = 1, journey = 1, back = 1, step = 3, fell = 3 }
Mw.MOST = { full = 2, short = 1 }           -- passages in one book (a full dungeon, anything shorter)
Mw.OWN_MIN = 3                              -- things of the party's own (moments, fights, errands, lines told) a run needs first
Mw.RUN_MIN = 300                            -- seconds: a shorter run tells no Meanwhile
Mw.CORPSE = 300                             -- seconds: apart this soon after their own death is the walk back
Mw.SAME_FALL = 150                          -- seconds: a [DEATH] and an [APART] fall this close are one fall
-- seen acting in a fight beside the recorder: they are back, whatever the log forgot to say
Mw.HERE = { cc = true, interrupt = true, kill = true }

local function Low(s) return (tostring(s or ""):lower():gsub("^the%s+", "")) end

-- one fact into its spell
local function Fact(sp, e, here)
    sp.to = math.max(sp.to, e.t)
    sp.facts[#sp.facts + 1] = e
    e.span = sp
    local what = e.what
    if what == "went" then
        local place = tostring(e.place or "")
        -- (after a death with the party the first place is only where
        -- they woke; the party's own place is no journey either)
        if sp.corpse and not sp.woke then
            sp.woke = true
        elseif place ~= "" and Low(place) ~= Low(here) and not sp.known[Low(place)] then
            sp.known[Low(place)] = true
            sp.places[#sp.places + 1] = place
        end
    elseif what == "level" then
        local n = tonumber(e.n)
        if n and not sp.known["step" .. n] then
            sp.known["step" .. n] = true
            sp.steps, sp.level = sp.steps + 1, math.max(sp.level or 0, n)
            sp.stepAt = sp.stepAt or e.t
        end
    elseif what == "fell" then
        if not sp.corpse and (not sp.lastFall or e.t - sp.lastFall > Mw.SAME_FALL) then
            sp.fell, sp.up = sp.fell + 1, nil
            sp.fellAt = sp.fellAt or e.t
        end
        sp.lastFall = e.t
    elseif what == "up" then
        if sp.fell > 0 then sp.up = true end
    end
end

-- =========================================================
-- Mw.Spans(events, people) -> { spells apart in order, falls = n }
-- (called before the falls of a run are grouped: NarratorMoments.lua)
-- =========================================================
function Mw.Spans(events, P)
    local spans, open, died = { falls = 0 }, {}, {}
    local here
    local function Friend(name)
        local full = name and P.Full(name)
        if not full or not P.by[full] or full == P.you then return nil end
        return full
    end
    local function Close(sp, how)
        sp[how] = true
        open[sp.who] = nil
    end
    for _, e in ipairs(events) do
        local k = e.kind
        if k == "place" or k == "begin" then
            here = e.place or here
        elseif k == "apart" then
            local who = Friend(e.who)
            local sp = who and open[who]
            if who and not sp and e.what ~= "back" and e.what ~= "up" then
                sp = { who = who, from = e.t, to = e.t, places = {}, facts = {}, known = {}, steps = 0, fell = 0, seq = #spans + 1 }
                if died[who] and e.t - died[who] <= Mw.CORPSE then sp.corpse = true end
                died[who] = nil
                spans[#spans + 1] = sp
                open[who] = sp
            end
            if sp then
                e.who = who
                Fact(sp, e, here)
                if e.what == "back" then Close(sp, "back") end
            end
        elseif k == "death" then
            local who = Friend(e.who)
            local sp = who and open[who]
            if sp and not sp.corpse then
                e.kind, e.what, e.was, e.who = "apart", "fell", "death", who
                Fact(sp, e, here)
            elseif who then
                died[who] = e.t
            end
        elseif k == "rez" then
            local who = Friend(e.target)
            if who then died[who] = nil end
        elseif k == "level" then
            local who = Friend(e.who)
            local sp = who and open[who]
            if sp and not sp.corpse then
                e.kind, e.what, e.was, e.who = "apart", "level", "level", who
                Fact(sp, e, here)
            end
        elseif k == "party" then
            local who = not e.joined and Friend(e.who)
            if who and open[who] then Close(open[who], "left") end
        elseif Mw.HERE[k] then
            local who = Friend(e.who)
            if who and open[who] then Close(open[who], "seen") end
        end
    end
    for _, sp in ipairs(spans) do
        sp.known = nil
        spans.falls = spans.falls + sp.fell
    end
    return spans
end

-- how much a spell apart holds (Mw.SCORE)
function Mw.Score(sp)
    local S = Mw.SCORE
    return (#sp.places >= 1 and S.place or 0) + (#sp.places >= 2 and S.journey or 0) + (sp.back and S.back or 0)
        + (sp.steps > 0 and S.step or 0) + (sp.fell > 0 and S.fell or 0)
end

-- =========================================================
-- Mw.Choose(read, plan) -> the spells apart this book tells, in order
-- =========================================================
function Mw.Choose(read, plan)
    local out = {}
    if #(read.apart or {}) == 0 then return out end
    -- a run with next to nothing of its own tells no Meanwhile: the
    -- passage adds to a story, it never is one
    local own = #(plan and plan.moments or {})
    for _, e in ipairs(read.events or {}) do
        if e.kind == "fight" or e.kind == "quest" then own = own + 1 end
    end
    for _, u in ipairs(read.utts or {}) do
        if u.picked and u.picked ~= "farewell" then own = own + 1 end
    end
    if own < Mw.OWN_MIN or (tonumber(read.duration) or 0) < Mw.RUN_MIN then return out end
    for _, sp in ipairs(read.apart or {}) do
        sp.score = Mw.Score(sp)
        if sp.score >= Mw.MIN then out[#out + 1] = sp end
    end
    local seed = tonumber(plan and plan.seed) or 0
    local function Tie(sp) return (seed % 9973 + sp.seq * 7919) % 104729 end
    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        local ta, tb = Tie(a), Tie(b)
        if ta ~= tb then return ta < tb end
        return a.seq < b.seq
    end)
    for n = #out, (plan and plan.full and Mw.MOST.full or Mw.MOST.short) + 1, -1 do out[n] = nil end
    table.sort(out, function(a, b) if a.to ~= b.to then return a.to < b.to end return a.seq < b.seq end)
    for _, sp in ipairs(out) do sp.told = true end
    return out
end

-- a spell apart in one plain line, for the evaluation tool and the tests
function Mw.Describe(sp)
    return string.format("meanwhile %s from=%d to=%d places=%s steps=%d fell=%d%s%s%s score=%d %s", tostring(sp.who), sp.from, sp.to,
        #sp.places > 0 and table.concat(sp.places, ">") or "-", sp.steps, sp.fell, sp.up and " up" or "", sp.back and " back" or "",
        sp.corpse and " corpse" or "", sp.score or Mw.Score(sp), sp.told and "told" or "silent")
end

-- =========================================================
-- The passage: a paragraph of its own that never opens a chapter and
-- is the first thing Page 1 lets go (rank 1). Its first sentence names
-- the friend; the others lean on it.
-- =========================================================
function WALK.meanwhile(w, sp)
    local pen, W = w.pen, w.W
    local para = w.Open("meanwhile", sp.to)
    para.rank, para.weight, para.second = 1, 0, true
    local slots = pen.Slots(sp.who)
    local places = sp.places
    slots.place = places[1] and pen.Place(places[1], #places >= 2) or nil
    slots.last = #places >= 2 and pen.Place(places[#places]) or nil
    -- (a second passage in a book opens without the word "meanwhile")
    local st = w.st
    st.meanwhileTold = (st.meanwhileTold or 0) + 1
    local more = st.meanwhileTold > 1 and "2" or ""
    w.Put(pen.Raw(((#places >= 2 and "meanwhile.far") or (#places == 1 and "meanwhile.went") or "meanwhile.off") .. more, slots))
    -- the step and the fall in the order they happened
    local told = {}
    if sp.steps > 0 then
        told[#told + 1] = { t = sp.stepAt or sp.to, n = 1, say = function()
            local s = pen.Raw(sp.steps > 1 and "meanwhile.steps" or "meanwhile.step", slots)
            return Levels and Levels.Mark and Levels.Mark(sp.who, sp.level, W.Cap(s)) or s
        end }
    end
    if sp.fell > 0 then
        told[#told + 1] = { t = sp.fellAt or sp.to, n = 2, say = function()
            return pen.Raw((sp.fell > 1 and "meanwhile.fellMore") or (sp.up and "meanwhile.fellUp") or "meanwhile.fell", slots)
        end }
    end
    table.sort(told, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.n < b.n end)
    for _, x in ipairs(told) do w.Put(x.say(), FOLLOWS) end
    if sp.back then w.Put(pen.Raw("meanwhile.back", slots), FOLLOWS) end
    para.last = sp.to
    pen.subj, pen.blur = nil, nil
end
