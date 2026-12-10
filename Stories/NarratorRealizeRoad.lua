-- Retold - NarratorRealizeRoad.lua (1.1.0, from NarratorTale.lua)
-- The built-in writer tells the quieter things of a run, one moment at
-- a time, into the paragraphs the walk keeps (NarratorTale.lua):
--  * the gathering before a dungeon and the way in;
--  * quests as errands (NarratorErrands.lua) and the trouble behind them;
--  * places, finds, things left behind, steps (NarratorLevels.lua);
--  * strangers and fights of the road (NarratorRoad.lua), and from the
--    story plan (NarratorPlan.lua) the fighting of each place of a day
--    on the road (a leg) and the parting at its end;
--  * the player's own notes and marks, and the pictures.
-- Each is one entry in Tale.WALK. A sentence may carry a mark for the
-- page that tells it short (Tale.FOLLOWS, Tale.MINOR). Every sentence
-- is worded in NarratorWords.lua and NarratorPlanWords.lua; this file
-- holds no wording and no numbers reach the page (they stay data).
-- Local only.
local _, ns = ...
local S = ns.narratorSpeech
local Talk = ns.narratorTalk
local Levels = ns.narratorLevels
local Stakes = ns.narratorStakes
local Tale = ns.narratorTale
local WALK = Tale.WALK
local FOLLOWS, MINOR, FILL = Tale.FOLLOWS, Tale.MINOR, Tale.FILL

-- =========================================================
-- The gathering: who came, one by one, strangers as strangers (1.0)
-- =========================================================
function WALK.join(w, e)
    local pen, P, gather = w.pen, w.P, w.gather
    local para = w.Into({ gather = true }, e.t, 1800) or w.Open("gather", e.t)
    para.title = para.title or "chapter.gather"
    local n = 0
    for i, j in ipairs(gather.joins) do if j == e then n = i end end
    local key = (n == 1 and "gather.first") or (n == #gather.joins and n > 1 and "gather.last") or "gather.next"
    w.Put(pen.Raw(key, { who = pen.Name(P.Full(e.who)) }), key == "gather.next" and MINOR or nil)
    if n == #gather.joins then
        -- who of them were strangers, said once
        local folk, comps, strangers = pen.folk, {}, 0
        for _, f in ipairs(folk and folk.list or {}) do
            if f.comp or f.runs + f.roads > 0 then comps[#comps + 1] = f.name else strangers = strangers + 1 end
        end
        if strangers >= 2 and #comps == 1 then w.Put(pen.Raw("gather.strangersBut", { comp = pen.Name(comps[1]), you = pen.Name(w.you) }), MINOR)
        elseif strangers >= 2 and #comps == 0 then w.Put(pen.Raw("gather.strangers", { you = pen.Name(w.you) }), MINOR) end
    end
end

function WALK.enter(w, g)
    local para = w.Open("enter", g.t)
    para.enter, para.chapterStart, para.rank = true, true, 3
end

-- =========================================================
-- Quests as errands
-- =========================================================
function WALK.errand(w, f)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    local you = w.you
    local para = w.Into({ errand = true, boss = true, talk = true, misc = true, place = true }, f.t, 150) or w.Open("errand", f.t)
    st.errands = st.errands + 1
    local me = P.Full(you)
    local wasSubj = pen.subj == me and not pen.blur and not pen.Ambiguous(me)
    local t = pen.Slots(you)
    local subject = t.S
    local giver, to = f.giver, f.to
    -- the boss whose end this paragraph has just told
    local here = para.kind == "boss" and para.killed and para.foe or nil
    t.S, t.O, t.giver, t.to = "\1", "\2", "\3", "\4"
    t.target = f.target and (P.boss[f.target] and pen.Boss(f.target) or (f.common and W.A(f.target) or f.target))
    t.part, t.of = f.part, f.of and pen.Boss(f.of)
    local targets = {}
    for _, name in ipairs(f.targets or {}) do targets[#targets + 1] = W.Plural(name) end
    t.targets = W.List(Tale.Pair(targets))
    t.item, t.it = nil, "it"
    if f.item then t.item, t.it = Tale.Thing(W, f.item, f.kind == "gather" and f.n or 1) end
    t.foe = f.foe and (P.boss[f.foe] and pen.Boss(f.foe) or f.foe)
    t.foes = f.foe and W.Plural(f.foe)
    local key
    if f.kind == "hunt" then
        key = (f.goal and "errand.huntGoal") or (giver and "errand.hunt") or (to and "errand.huntTo") or "errand.huntPlain"
    elseif f.kind == "slay" then
        if f.goal then
            key = (here and here == f.target and "errand.slayBoss") or (st.killed[f.target] and "errand.slayGoalAfter") or "errand.slayGoal"
        else
            key = (giver and "errand.slay") or (to and "errand.slayTo") or "errand.slayPlain"
        end
    elseif f.kind == "trophy" then key = (f.whole and to) and "errand.trophyFor" or "errand.trophy"
    elseif f.kind == "gather" then
        key = (giver and f.foe and "errand.gather") or (giver and "errand.gatherFor") or (f.whole and to and "errand.gatherTo")
            or (f.foe and "errand.gatherFoes") or "errand.gatherPlain"
    elseif f.kind == "takeBack" then
        key = ((f.whole and to) and "errand.takeBack") or ((here and here == f.foe) and "errand.takeBackBoss") or "errand.takeBackPlain"
    elseif f.kind == "found" then key = (f.whole and to) and "errand.foundFor" or "errand.found"
    elseif f.kind == "deed" then
        t.deed = f.past or W.Deed(f.deed)
        key = t.deed and not tostring(f.deed or ""):lower():find("buff", 1, true) and "errand.deed" or nil
    elseif f.kind == "deliver" then key = (giver and to) and (t.item and "errand.deliver" or "errand.deliverPlain") or nil
    elseif f.kind == "word" then key = to and w.world and "errand.word" or nil
    end
    -- each name as it comes: "she" only where the sentence opens on
    -- her, people of the world in full the first time
    local function Names(s)
        local opens, others = s:find("^\1"), false
        return (s:gsub("[\1\2\3\4]", function(c)
            if c == "\1" then
                if opens then opens = false return subject end
                if wasSubj and not others then return t.he end
                return pen.Name(me)
            elseif c == "\2" then return wasSubj and t.him or pen.Name(me)
            elseif c == "\3" then others = true return pen.Npc(giver)
            end
            others = true
            return pen.Npc(to)
        end))
    end
    -- (phase 3 wrap-up: in a delve an errand is the run's bookkeeping,
    -- the first thing the short page drops; on the road it is the day)
    -- (phase 6: on a road of many errands the first few are the day and
    -- the rest are its bookkeeping too: Plan.ERRANDS_TOLD)
    local told = ns.narratorPlan.ERRANDS_TOLD
    local many = w.world and w.plan and #(w.plan.errands or {}) > told and st.errands > told
    -- (9 Dec: an errand done that the book would not tell, though the
    -- party spoke of it, is told plainly once, so the line has its end)
    local fallback = false
    if not key and (f.whole or f.goal) and f.quest then
        for _, u in ipairs(w.read.utts or {}) do
            if u.kind == "chat" and ns.narratorErrands.About(f.quest, u.text) then fallback = true break end
        end
    end
    if key or fallback then
        local s = key and Names(pen.Raw(key, t)) or pen.Raw("errand.done")
        w.Put(s, (not w.world or many) and FILL or nil)
        para.giver = para.giver or giver or to
        -- (what Page 1 pins when a line about the errand stays: NarratorScenes.lua)
        pen.errandsTold = pen.errandsTold or {}
        pen.errandsTold[#pen.errandsTold + 1] = { s = W.Cap(s), q = f.quest }
    end
    -- 1.0: the giver's words only when they weigh (NarratorStakes):
    -- the turn when the same person asks for more right away ("As I
    -- had feared, the cure does not work"), else the news it brought.
    -- "Are you prepared for your next task?" is never quoted.
    if key and to and (para.thanks or 0) < 1 and st.npcQuotes < w.QUOTES_MAX then
        local thanks, tw = Stakes.Best(f.thanks)
        local turn, nw = Stakes.Best(f.nextAsk)
        local words, lead
        if turn and not st.quoted[turn] and (nw or 0) >= (tw or 0) then
            words, lead = turn, (giver and giver == to) and "errand.turn" or "errand.next"
            st.turnAt = f.t
            -- the first turn is the back cover's teaser
            st.teaser = st.teaser or { who = to, words = Stakes.Sentences(turn)[1] }
        elseif thanks and not st.quoted[thanks] then words, lead = thanks, "errand.news" end
        if words then
            st.npcQuotes, st.quoted[words], para.thanks = st.npcQuotes + 1, true, 1
            w.Put(Names(pen.Raw(lead, t)) .. " " .. w.NpcQuote(words), FOLLOWS)
        end
    end
end

-- 1.0: the trouble behind the errands, where they were taken
function WALK.ask(w, g)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    local best
    for _, a in ipairs(g.asks) do
        if a.words and a.weight >= 3 and not st.quoted[a.words] and (not best or a.weight > best.weight) then best = a end
    end
    if not best or st.npcQuotes >= w.QUOTES_MAX then return end
    local _ = w.Into({ place = true, misc = true }, g.t, 60) or w.Open("errand", g.t)
    local me = P.Full(w.you)
    st.npcQuotes, st.quoted[best.words] = st.npcQuotes + 1, true
    w.Put(pen.Raw("errand.why", { giver = pen.Npc(best.q.giver), O = pen.Name(me) }) .. " " .. w.NpcQuote(best.words))
    local others, seen = {}, { [best.q.giver] = true }
    for _, a in ipairs(g.asks) do
        if not seen[a.q.giver] and #others < 2 then seen[a.q.giver] = true others[#others + 1] = pen.Npc(a.q.giver) end
    end
    if #others > 0 then w.Put(pen.Raw("errand.whyMore", { others = W.List(others), O = pen.Slots(me).him or pen.Name(me) }), FOLLOWS) end
end

-- =========================================================
-- Finds, steps and places
-- =========================================================
function WALK.loot(w, e)
    local pen, W, P = w.pen, w.W, w.P
    local para = w.Into({ boss = true, misc = true, errand = true, talk = true }, e.t, 120) or w.Open("misc", e.t)
    local who = P.Full(e.who or w.you)
    -- (1.0: alone, the find is told by the foe that dropped it)
    local key = e.worn and "loot.worn" or ((w.solo and e.from and e.from ~= "") and "loot.from") or "loot.rare"
    -- (9 Dec: the best prize of the run is told as such, once)
    local best = w.bestItem
    if best and not w.st.bestTold and Tale.Bare(e.item) == best.name then
        key = "loot.best"
        w.st.bestTold = true
    end
    -- (1.1.0: someone the paragraph has named already is "she" / "her")
    local known = pen.Known(who)
    local name = pen.Name(who)
    w.Put(pen.Raw(key, { who = known and pen.Ref(who, "sub") or name, whom = known and pen.Ref(who, "obj") or name, name = name, item = Tale.Item(e.item), foe = e.from and W.A(e.from) }), FILL)
    para.loot = true
end

function WALK.left(w, e)
    local st = w.st
    if not st.leftSaid then
        st.leftSaid = true
        local _ = w.Into({ boss = true, misc = true, errand = true }, e.t, 120) or w.Open("misc", e.t)
        w.Put(w.pen.Raw("loot.left", { item = Tale.Item(e.item) }), FILL)
    end
end

function WALK.level(w, e)
    local pen = w.pen
    -- 1.0: a beat of its own words in a level mark (NarratorLevels);
    -- every tenth step stands as its own paragraph
    local beat, alone = Levels.Beat(pen, w.read, e, w.st)
    if beat then
        if alone then
            w.Open("level", e.t)
        else
            local _ = w.Into({ boss = true, misc = true, errand = true, talk = true, place = true }, e.t, 300) or w.Open("misc", e.t)
        end
        -- (phase 5: a step that is not a tenth is the run's mechanics on
        -- Page 1: it goes before a line someone really said)
        w.Put(beat, alone and MINOR or FILL)
        pen.subj, pen.blur = nil, nil
    end
end

function WALK.milestone(w, e)
    local paid = Levels.Trainer(w.pen, w.read, e, w.st)
    if paid then
        local _ = w.Into({ misc = true, errand = true, talk = true, place = true }, e.t, 300) or w.Open("misc", e.t)
        w.Put(paid, MINOR)
    end
end

function WALK.place(w, e)
    local st = w.st
    -- 1.0: a place waits for the next thing told there (Open); a
    -- place already told is "back to"; the third time, nothing (the to
    -- and fro around one village is no journey)
    -- (a place passed through, where nothing was told, is forgotten
    -- when the next one comes)
    if e.place ~= st.place then
        local first = st.place == nil
        st.place = e.place
        if first and e.t <= 60 then st.visits[e.place], st.toldPlace = 1, e.place return end
        if e.place == st.toldPlace then st.pendingPlace = nil return end
        st.pendingPlace = { place = e.place, night = e.night }
    end
end

-- =========================================================
-- The road: strangers and fights (NarratorRoad.lua)
-- =========================================================
function WALK.stranger(w, g)
    local _ = w.Into({ misc = true, errand = true, talk = true }, g.t, 120) or w.Open("misc", g.t)
    w.Put(w.pen.Raw("stranger." .. g.how, { who = w.pen.Name(w.you), first = g.first, family = g.family }))
end

function WALK.roadfight(w, g)
    local pen, W, st = w.pen, w.W, w.st
    local _ = w.Into({ misc = true, errand = true }, g.t, 120) or w.Open("misc", g.t)
    local t = pen.Slots(w.you)
    if g.how == "fled" and st.fledSaid then return end
    st.fledSaid = st.fledSaid or g.how == "fled"
    local key = g.how == "left" and "fight.left" or (g.many and "fight.fled" or "fight.fledOne")
    local cur = w.cur
    st.foughtTold[W.Plural(g.foe)] = cur
    cur.last = math.max(cur.last, g.t)
    w.Put(pen.Raw(key, { who = pen.Name(w.you), foes = W.Plural(g.foe), foe = W.A(g.foe), his = t.his }))
end

-- 1.1.0: the fighting of one place on the open road (a leg of the plan):
-- whom they fought there, the recorder's own moves, foes that ran,
-- fights broken off, quest things taken, and someone caught by the same
-- trick again and again. A new place is named by the paragraph it opens.
function WALK.roadleg(w, leg)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    local you = w.you
    -- (a place they have just come to opens a paragraph of its own)
    local para = (not st.pendingPlace and w.Into({ road = true }, leg.t, 60)) or w.Open("road", leg.t)
    para.rank = math.max(para.rank or 0, 2)
    local names = {}
    for i, f in ipairs(leg.foes) do names[i] = W.Plural(f) end
    if #names == 0 then return end
    local t = pen.Slots(you)
    local they, them = w.solo and t.he or "they", w.solo and t.him or "them"
    local first = not st.legSaid
    st.legSaid = true
    w.Put(pen.Raw((first and #para.s == 0) and "road.foesFirst" or "road.foes", { foes = W.List(Tale.Pair(names)), them = them }))
    if #leg.moves > 0 then w.Put(pen.Raw("road.moves", { who = pen.Name(you), moves = W.List(leg.moves) }), FOLLOWS) end
    -- (alone, the foes that ran and the fights left are told by NarratorRoad.lua)
    -- (each is said once in a book: the same thing in the next place is no news)
    if not w.solo then
        if leg.flee >= 2 and not st.fledSaid then
            st.fledSaid = true
            w.Put(pen.Raw("road.fled"), FOLLOWS)
        end
        if leg.left >= 1 and not st.leftSaid then
            st.leftSaid = true
            w.Put(pen.Raw(leg.left == 1 and "road.leftOnce" or "road.left", { they = they }), MINOR)
        end
    end
    if leg.longest then
        local each = {}
        for i, f in ipairs(leg.longest) do
            local n = f.n or 1
            each[i] = (n > 4 and ("many " .. W.Plural(f.name))) or (n > 1 and (W.Number(n) .. " " .. W.Plural(f.name))) or W.A(f.name)
        end
        w.Put(pen.Raw("road.longest", { foes = W.List(each) }))
    end
    -- quest things taken there, unless an errand of the run tells them
    local took = {}
    for _, name in ipairs(leg.took) do
        local told = false
        for _, f in ipairs(w.plan and w.plan.errands or {}) do
            if f.item and Tale.Bare(f.item) == name then told = true end
        end
        if not told then took[#took + 1] = (Tale.Thing(W, name, 2)) end
    end
    if #took > 0 then w.Put(pen.Raw("road.took", { who = pen.Name(you), items = W.List(took) })) end
    if leg.cc and not st.ccSaid then
        st.ccSaid = true
        w.Put(pen.Raw("road.cc", { who = pen.Name(P.Full(leg.cc.who)), what = leg.cc.what }), MINOR)
    end
    para.last = math.max(para.last, leg.to or leg.t)
    w.fightMark = math.max(w.fightMark, leg.to or leg.t)
    pen.subj, pen.blur = nil, nil
end

-- 1.1.0: the party breaking up at the end of a day on the road
function WALK.parting(w, e)
    local pen, P = w.pen, w.P
    local _ = w.Into({ road = true, misc = true, errand = true, talk = true }, e.t, 120) or w.Open("misc", e.t)
    local who = P.Full(e.who)
    if #P.list == 2 then w.Put(pen.Raw("road.parted", { a = pen.Name(w.you), b = pen.Name(who) }))
    else w.Put(pen.Raw("road.partedOne", { who = pen.Name(who) })) end
end

-- =========================================================
-- The player's own notes and marks, and the pictures
-- =========================================================
function WALK.note(w, e)
    local pen = w.pen
    local words = Talk.QuoteOf(e.text, pen)
    if words then
        w.Open("note", e.t)
        w.Put(pen.Raw("note.own", { who = pen.Name(w.you) }) .. " \"" .. words:gsub("^%l", string.upper) .. "\"")
    end
end

function WALK.highlight(w, e)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    local you, blocks = w.you, w.blocks
    -- 0.8.3: a mark is told by what happened and was said in it
    -- (the paragraph that holds it gets the ribbon below); only
    -- the words you added to it are written here, as your own
    local words = e.note and Talk.QuoteOf(e.note, pen)
    -- 0.8.3: its heart. What was said in it comes first, and how
    -- the party stood is only the backdrop ("they talked on,
    -- though Bramble was barely standing"); with nothing said the
    -- danger is the moment; with neither, the quiet (yours only)
    local states = {}
    for _, ps in ipairs(e.party or {}) do
        local who = P.Full(ps.who)
        if P.Is(who) and #states < 3 then states[#states + 1] = pen.Raw("state." .. ps.state, { who = pen.Name(who) }) end
    end
    local talkPara
    if e.own or e.why == "laugh" then
        local from = e.fromT or math.max(0, e.t - 30)
        local function Holds(b)
            for _, u in ipairs(b and b.us or {}) do
                if u.told and u.t >= from - 2 and u.t <= e.t + 1 then return true end
            end
            return false
        end
        if Holds(w.cur) then talkPara = w.cur end
        for b = #blocks, math.max(1, #blocks - 3), -1 do
            if not talkPara and Holds(blocks[b]) then talkPara = blocks[b] end
        end
    end
    if talkPara and #states > 0 then
        talkPara.s[#talkPara.s + 1] = FOLLOWS .. W.Cap(pen.Raw("mark.backdrop", { states = W.List(states) }))
    elseif e.own and #states > 0 and not words then
        local _ = w.Into({ boss = true, misc = true, fall = true }, e.t, 90) or w.Open("misc", e.t)
        w.cur.mark = "own"
        w.Put(pen.Raw("mark.close", { states = W.List(states) }))
    elseif e.own and e.from and not talkPara and not words and w.FightIn(e.fromT or math.max(0, e.t - 30), e.t) then
        -- 1.0: a mark in the middle of a fight is the fight, never "the quiet"
        local foes = w.FightIn(e.fromT or math.max(0, e.t - 30), e.t)
        local told = st.foughtTold[foes]
        if told and e.t - told.last <= 300 then
            told.mark = "own"
        else
            local _ = w.Into({ misc = true, errand = true }, e.t, 90) or w.Open("misc", e.t)
            w.cur.mark = "own"
            local t = pen.Slots(you)
            w.Put(pen.Raw("mark.fight", { who = pen.Name(you), foes = foes, him = t.him }))
        end
    elseif e.own and e.from and not talkPara and not words and not st.quiet and (e.allWell or #states == 0) and not w.BossSoon(e.t - 60, 120) then
        st.quiet = true
        local para = w.Open("misc", e.t)
        para.mark = "own"
        w.Put(pen.Raw("mark.quiet", { who = pen.Name(you) }))
    end
    if words then
        local para = w.Open("note", e.t)
        para.mark = "own"
        w.Put(pen.Raw("note.own", { who = pen.Name(you) }) .. " \"" .. words:gsub("^%l", string.upper) .. "\"")
    end
end

function WALK.shot(w, e)
    local cur = w.cur
    if cur and cur.kind == "boss" and cur.killed and e.t - cur.last <= 20 then
        cur.shots = cur.shots or {}
        cur.shots[#cur.shots + 1] = e.id
    else
        w.Close()
        w.blocks[#w.blocks + 1] = { kind = "shot", shot = e.id, s = {}, t = e.t, last = e.t, gems = {} }
    end
end
