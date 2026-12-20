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

-- (1.3, #486) a road line is drawn from the wordings that may follow the
-- sentence before it: none that ends in "there." after one that does (all of
-- them when none is left). `extra`: wordings added to the key's own.
local function Plain(s)
    return (Tale.Unmark(tostring(s or "")):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function EndsThere(s) return Plain(s):lower():find("there%.%s*$") ~= nil end
local function HeadVerb(tpl)
    for word in tostring(tpl or ""):gmatch("%S+") do
        if not word:find("{", 1, true) then return word:lower() end
    end
    return nil
end
local function Wordings(w, key, drop, extra)
    local base = w.W.lines[key]
    if type(base) == "string" then base = { base } end
    local all = {}
    for _, l in ipairs(base or {}) do all[#all + 1] = l end
    for _, l in ipairs(extra or {}) do all[#all + 1] = l end
    local keep = {}
    for _, l in ipairs(all) do if not drop(l) then keep[#keep + 1] = l end end
    return #keep > 0 and keep or all
end
local function LastSaid(para) return para and para.s and para.s[#para.s] end
-- (1.3) a foe with a row in BossWords.lua (a known elite of the road) is
-- told on its own, by WALK.namedkill, and never inside a list of foes
local function HasRow(name) return ns.BossWords and ns.BossWords(name) ~= nil or false end
Tale.RoadHasRow = HasRow
-- (1.3) the party's pronouns on the road, or the one traveller's own
local function RoadSlots(W, t, solo)
    local they = solo and t.he or "they"
    return { they = they, They = W.Cap(they), them = solo and t.him or "them", their = solo and t.his or "their" }
end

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
-- (1.3, quest batching) on the open road, the errands a book does not tell
-- one by one (NarratorErrands.lua E.Pick) are one sentence, at the end of the day's
-- last errand paragraph (or where the last errand stands); a FILL line
local function LandNow(w)
    local st = w.st
    if st.land ~= nil then return st.land end
    local z = tostring(w.read.adv and w.read.adv.zone or "")
    local land = z:match("^(.-) %- ") or z
    return land ~= "" and land or false
end
local function Batch(w)
    local st, pen, W = w.st, w.pen, w.W
    local b = st.batch
    if not b or b.n < 2 or b.said then return end
    b.said = true
    local they = "they"
    if w.solo then
        local pr = w.P.Pron(w.you)
        they = pr and pr.sub or pen.Name(w.you)
    end
    local key = b.land and "errand.batchPlace" or "errand.batch"
    local para = st.lastErrandPara
    local s = pen.Raw(key, { they = they, place = b.land and W.Place(b.land) or nil })
    if not s then return end
    if not para then
        para = w.Into({ errand = true, misc = true, place = true, talk = true }, b.t, 300) or w.Open("errand", b.t)
    end
    if para == w.cur then w.Put(s, FILL) else para.s[#para.s + 1] = FILL .. W.Cap(s) end
end
function WALK.errand(w, f)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    local pick = w.world and w.plan and w.plan.errandPick
    local last = pick and (st.errands + 1) >= #(w.plan.errands or {})
    if pick and not pick[f] then
        st.errands = st.errands + 1
        st.batch = st.batch or { n = 0 }
        local b = st.batch
        local land = LandNow(w)
        if b.n == 0 then b.land = land elseif b.land ~= land then b.land = false end
        b.n, b.t = b.n + 1, f.t
        if last then Batch(w) end
        return
    end
    local you = w.you
    local para = w.Into({ errand = true, boss = true, talk = true, misc = true, place = true }, f.t, 150) or w.Open("errand", f.t)
    st.errands = st.errands + 1
    local me = P.Full(you)
    local wasSubj = pen.subj == me and not pen.blur and not pen.Ambiguous(me)
    -- (pass 2c, the chronicler) "she" only where the sentence just before was
    -- the reader's own: "She took the head ..." after a sentence about others reads wrong
    local lastSen = w.cur and w.cur.s and w.cur.s[#w.cur.s]
    if w.plan and w.plan.voice == 2 and wasSubj then
        local open = ns.narratorTale.Unmark(lastSen or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(%S+)") or ""
        local pr = P.Pron(me)
        local mine = open:gsub("[^%a']", "") == tostring(me):match("^(%S+)") or (pr and open:lower() == pr.sub)
        if not mine then wasSubj = false pen.subj = nil end
    end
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
    -- (1.3: the three a book picked are its highlights, never its bookkeeping)
    local many = not pick and w.world and w.plan and #(w.plan.errands or {}) > told and st.errands > told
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
    if pick then st.lastErrandPara = para end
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
    if last then Batch(w) end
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
    para.finds = (para.finds or 0) + 1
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
            -- (1.2: one step in growing a paragraph at most, and none in a paragraph
            -- that already holds two finds: it opens the next one, in its own time)
            local para = w.Into({ boss = true, misc = true, errand = true, talk = true, place = true }, e.t, 300)
            if para and ((para.steps or 0) >= 1 or (para.finds or 0) >= 2) then para = nil end
            para = para or w.Open("misc", e.t)
            para.steps = (para.steps or 0) + 1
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
    -- (1.3) the land the road is in, for the errands summed up (false: not known)
    st.land = e.land or false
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
    -- (1.3) a known elite is not one of the leg's foes: WALK.namedkill tells it
    local names = {}
    for _, f in ipairs(leg.order or leg.foes) do
        if #names < 2 and not HasRow(f) then names[#names + 1] = W.Plural(f) end
    end
    local rs = RoadSlots(W, pen.Slots(you), w.solo)
    local they = rs.they
    if #names > 0 then
        local first = not st.legSaid
        st.legSaid = true
        local key = (first and #para.s == 0) and "road.foesFirst" or "road.foes"
        local after = EndsThere(LastSaid(para))
        local lines = Wordings(w, key, function(l)
            return (after and EndsThere(l)) or (first and l:find("further on", 1, true) ~= nil)
        end)
        w.Put(pen.Raw(key, { foes = W.List(Tale.Pair(names)), them = rs.them, They = rs.They, their = rs.their }, lines))
        if #leg.moves > 0 and (leg.movesBest or not (w.plan and w.plan.roadKinds)) then
            local last = st.movesVerb
            lines = Wordings(w, "road.moves", function(l) return last ~= nil and HeadVerb(l) == last end)
            w.Put(pen.Raw("road.moves", { who = pen.Name(you), moves = W.List(leg.moves) }, lines), FOLLOWS)
            st.movesVerb = HeadVerb(pen.ring[#pen.ring] and pen.ring[#pen.ring].tpl)
        end
    end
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
        -- (1.4) one foe once: two rows of the same name are one row with both counts
        local merged, order = {}, {}
        for _, f in ipairs(leg.longest) do
            local row = merged[f.name]
            if row then row.n = (row.n or 1) + (f.n or 1)
            else row = { name = f.name, n = f.n or 1 } merged[f.name] = row order[#order + 1] = row end
        end
        for _, f in ipairs(order) do
            local n = f.n or 1
            if not HasRow(f.name) then
                each[#each + 1] = (n > 4 and ("many " .. W.Plural(f.name))) or (n > 1 and (W.Number(n) .. " " .. W.Plural(f.name))) or W.A(f.name)
            end
        end
        if #each > 0 then
            -- (1.3) "put down" only where that fight was won
            local after = EndsThere(LastSaid(w.cur))
            local lines = Wordings(w, "road.longest", function(l) return after and EndsThere(l) end, leg.longestWon and w.W.lines["road.longestWon"] or nil)
            w.Put(pen.Raw("road.longest", { foes = W.List(each), them = rs.them }, lines))
        end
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
-- (12 Dec) a named foe of the road (a rare, an elite killed once) is
-- told by its name, unless the fighting of its place told it already
-- (1.3) a known elite of the road (a row in BossWords.lua) is told this way
-- too, by its look the first time (pen.Boss), and never in a leg's list of
-- foes; a fall in its fight follows it in the same paragraph (WALK.fall)
function Tale.NamedKill(w, foe, t, inPara)
    local pen, st = w.pen, w.st
    st.namedTold = st.namedTold or {}
    if st.namedTold[foe] or st.foughtTold[foe] then return false end
    -- (the fighting of its place named it already)
    local paras = { w.cur }
    for _, b in ipairs(w.blocks or {}) do paras[#paras + 1] = b end
    for _, b in ipairs(paras) do
        for _, x in ipairs(b and b.s or {}) do if tostring(x):find(foe, 1, true) then return false end end
    end
    st.namedTold[foe] = true
    local row = HasRow(foe)
    if not inPara then
        local _ = w.Into({ misc = true, errand = true, talk = true, road = row or nil }, t, 90) or w.Open("misc", t)
    end
    w.Put(pen.Raw(w.solo and "kill.namedSolo" or "kill.named", { foe = row and pen.Boss(foe) or foe, who = pen.Name(w.you) }))
    w.cur.rank = math.max(w.cur.rank or 2, 3)
    return true
end
function WALK.namedkill(w, e)
    Tale.NamedKill(w, e.foe, e.t)
end

-- (12 Dec) the party changed in the middle of the run: who left, and who
-- came in after them (NarratorTale.lua pairs them)
function WALK.swap(w, g)
    local pen, st = w.pen, w.st
    st.swapTold = st.swapTold or {}
    if g.back then return end
    local who = g.who or g.joined
    if st.swapTold[who] then
        -- (the leaving told already, with the hard words before it)
        if not g.by or st.swapTold[g.by] then return end
        g = { t = g.t, joined = g.by }
        who = g.by
    end
    st.swapTold[who] = true
    local _ = w.Into({ talk = true, misc = true, fall = true, boss = true }, g.t, 120) or w.Open("misc", g.t)
    if g.joined then
        w.Put(pen.Raw("swap.joined", { who = pen.Name(g.joined) }))
    elseif g.by then
        w.Put(pen.Raw("swap.replaced", { who = pen.Name(g.who), by = pen.Name(g.by) }))
    else
        w.Put(pen.Raw("swap.left", { who = pen.Name(g.who) }))
    end
    -- (12 Dec) a friend who came in is named on Page 1 from then on: the
    -- change that brought them holds its place before any single fall
    if g.joined or g.by then w.Tag(Tale.KEEP) end
    w.cur.rank, w.cur.swap = math.max(w.cur.rank or 2, 3), true
end

-- (12 Dec) a fire shared on the open road (R.Fire): a scene of its own,
-- who sat there, then the lines said by it (picked "fire", told as talk)
function WALK.fire(w, f)
    local pen, P = w.pen, w.P
    local para = w.Open("talk", f.t)
    para.chapterStart, para.title, para.rank, para.soul, para.fire = true, "chapter.fire", 3, true, true
    local names = {}
    for _, n in ipairs(f.people or {}) do
        local full = P.Full(n)
        if full and P.Is(full) and full ~= w.you then names[#names + 1] = pen.Name(full) end
    end
    if #names >= 1 and #names <= 3 then
        names[#names + 1] = pen.Name(w.you)
        w.Put(pen.Raw("fire.sat", { who = w.W.List(names) }))
    else
        w.Put(pen.Raw("fire.satAll"))
    end
end

function WALK.parting(w, e)
    local pen, P = w.pen, w.P
    local _ = w.Into({ road = true, misc = true, errand = true, talk = true }, e.t, 120) or w.Open("misc", e.t)
    local who = P.Full(e.who)
    if #P.list == 2 then w.Put(pen.Raw("road.parted", { a = pen.Name(w.you), b = pen.Name(who) }))
    else w.Put(pen.Raw("road.partedOne", { who = pen.Name(who) })) end
    pen.roadParted = true
end

-- (1.3) the road set out on, after the book's first lines (Narrator.lua): a
-- wording that says "set out" is not drawn after an opening that did
function Tale.RoadOpen(pen, W, you, solo, opening)
    local rs = RoadSlots(W, pen.Slots(you), solo)
    pen.subj, pen.blur = nil, nil
    local said = Plain(opening):lower()
    local lines = W.lines["road.open"]
    local keep = {}
    for _, l in ipairs(lines or {}) do
        if not (said:find("set out", 1, true) and l:find("set out", 1, true)) then keep[#keep + 1] = l end
    end
    if #keep == 0 then keep = lines end
    return pen.Raw("road.open", rs, keep)
end
-- (1.3) the day's end, as the last sentence of the book's last paragraph,
-- only where nobody parted ways (WALK.parting); a FILL line
function Tale.RoadClose(pen, W, you, solo, blocks)
    -- (nor where the book ends on work still waiting or on getting up again)
    if pen.roadParted or pen.last["end.ahead"] or pen.last["end.getUp"] then return end
    local last
    for n = #blocks, 1, -1 do
        local b = blocks[n]
        if b.kind ~= "shot" and b.kind ~= "meanwhile" and b.s and #b.s > 0 then last = b break end
    end
    -- (a tenth step or the player's own note stands as a paragraph of its own: the book ends on it)
    if not last or last.kind == "level" or last.kind == "note" then return end
    local rs = RoadSlots(W, pen.Slots(you), solo)
    pen.subj, pen.blur = nil, nil
    local after = EndsThere(last.s[#last.s])
    local lines = {}
    for _, l in ipairs(W.lines["road.close"] or {}) do if not (after and EndsThere(l)) then lines[#lines + 1] = l end end
    if #lines == 0 then lines = W.lines["road.close"] end
    local s = pen.Raw("road.close", rs, lines)
    if s then last.s[#last.s + 1] = FILL .. W.Cap(s) end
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
