-- Retold - NarratorRealize.lua (1.0.4, from NarratorTale.lua)
-- The built-in writer tells the fights and the talk of a run, one
-- moment at a time, into the paragraphs the walk keeps (NarratorTale.lua):
--  * what was said (NarratorTalk.lua), a scene to a paragraph;
--  * a boss, as the story plan weighs it (NarratorPlan.lua): in the
--    spotlight (the way to it, the kill, what the recording itself saw
--    of the fight, what came of it), told plainly, or in a montage (the
--    routine bosses in a row, in one sentence);
--  * a fall of the party: the last thing said before it, who went down
--    in which order, who finished the fight, and the talk about why;
--  * hard words between friends, in the narrator's own words;
--  * a boss that reset, its shout, a close save, a raising.
-- Each is one entry in Tale.WALK. A sentence may carry a mark for the
-- page that tells it short (Tale.FOLLOWS, Tale.MINOR), and a paragraph
-- its rank. Every sentence is worded in NarratorWords.lua and
-- NarratorPlanWords.lua; this file holds no wording and no numbers
-- reach the page (they stay data). Local only.
local _, ns = ...
local Talk = ns.narratorTalk
local People = ns.narratorPeople
local Stakes = ns.narratorStakes
local Plan = ns.narratorPlan
local Tale = ns.narratorTale
local Cards = ns.narratorCards
local Combat = ns.NARRATOR_BANKS.combat           -- Banks/Bank_Combat.lua
local Exchanges = ns.NARRATOR_BANKS.exchanges     -- Banks/Bank_Exchanges.lua
local Atmosphere = ns.NARRATOR_BANKS.atmosphere   -- Banks/Bank_Atmosphere.lua
local WALK = Tale.WALK
local FOLLOWS, MINOR = Tale.FOLLOWS, Tale.MINOR

-- the sentences one telling added after its first lean on it
local function Lean(list, from, to)
    for i = from, to do list[i] = FOLLOWS .. list[i] end
end
-- a paragraph is as heavy as the heaviest moment told in it
local function Weigh(para, m)
    if not m then return end
    local rank = (m.mode == "spotlight" or (m.mode == "with" and m.host)) and 3 or 2
    para.rank = math.max(para.rank or 0, rank)
    para.weight = math.max(para.weight or 0, m.weight or 0)
end

-- 1.0.4: the answer a chant got from the next voice (u.reply, read in
-- NarratorExchanges.lua), right after the chant and leaning on it. Only
-- what the line holds: that it brushed the chant off, and whom it said to
-- fight (a creature word of its own, or a word for a foe the run met).
local function Reply(w, para, u, r)
    local pen, W, P = w.pen, w.W, w.P
    local target = r.kind and ("the " .. r.kind) or nil
    if not target and r.noun then
        -- (the line's own word, spelled the way the run names that foe)
        local stem = r.noun:gsub("s$", "")
        for _, f in ipairs(w.H.fights) do
            for _, foe in ipairs(Tale.Foes(f.foes)) do
                for word in foe.name:gmatch("[%a']+") do
                    if not target and word:lower() == stem then
                        target = P.boss[foe.name] and word or ("the " .. W.Plural(word))
                    end
                end
            end
        end
    end
    if not (r.brush or target) then return end
    local t = pen.Slots(r.who, u.who)
    t.target = target
    local key = (r.brush and target and "both") or (r.brush and "brush") or "target"
    para.s[#para.s + 1] = FOLLOWS .. W.Cap(pen.Raw("talk.reply." .. key .. (P.Pron(u.who) and "" or "Plain"), t))
    if r.hurry then para.s[#para.s + 1] = FOLLOWS .. W.Cap(pen.Raw("talk.reply.hurry", t)) end
    -- (the line is told now: it is not walked again as a line of its own)
    r.u.told, r.u.inReply, r.told = true, true, true
    para.last = math.max(para.last, r.u.tEnd or r.u.t)
    pen.toldAt, pen.toldWho, pen.toldQuote = r.u.tEnd or r.u.t, r.who, false
end

-- =========================================================
-- One thing said
-- =========================================================
function WALK.say(w, u)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    if u.inReply then return end
    -- 1.0: banter is told as a joke between friends, never quoted
    if u.meme then
        local para = w.Into({ talk = true }, u.t, 75) or w.Open("talk", u.t)
        local key = (u.at and u.playedAlong and "talk.banterAlong") or (u.at and "talk.banterAt") or "talk.banter"
        local s = pen.Raw(key, { who = pen.Name(u.who), to = u.at and pen.Name(u.at) })
        if u.landed then s = s .. " " .. pen.Raw("talk.banterLaugh") end
        w.Put(s)
        u.told = true
        para.last = math.max(para.last, u.tEnd or u.t)
        para.us = para.us or {}
        para.us[#para.us + 1] = u
        return
    end
    if u.playAlong then return end
    -- a sorry that follows no fall is small talk
    -- (0.8.3: unless it fits who they are, NarratorPeople.lua)
    if u.act == "ownup" and not u.afterFall and not u.landed and not u.inArc and not u.forPeople then return end
    -- 1.0: an emote to or from a stranger is no line of its own (a
    -- stranger who mattered gets one line, NarratorRoad.lua)
    if u.kind == "emote" and (not P.Is(u.who) or (u.own and w.Stranger(u.text))) then return end
    local cur = w.cur
    if u.kind == "emote" then
        -- a deed at nobody ("cheered") is told only right after something
        local deed = W.Emote(u.text, u.own)
        if not deed then return end
        if not deed:find("%s") and not (cur and cur.kind ~= "fall" and u.t - cur.last <= 45) then return end
    end
    local para = w.Into({ talk = true }, u.t, 75) or w.Into({ misc = true }, u.t, 45)
    local later
    if not para then
        local gap = cur and cur.kind == "talk" and (u.t - cur.last) or nil
        para = w.Open("talk", u.t)
        local n, foes = w.Stretch(u.t, false)
        if n >= 2 and w.BossSoon(u.t, 100) then
            -- the way to a boss, told before what was said at its door
            n, foes = w.Stretch(u.t, true)
            w.Put(pen.Raw(foes and "stretch.near" or "stretch.nearPlain", { fights = W.Fights(n), foes = foes }), MINOR)
        elseif n >= 6 and u.kind == "chat" then
            n, foes = w.Stretch(u.t, true)
            if w.solo then w.Put(pen.Raw("stretch.solo", { fights = W.Fights(n), foes = foes, who = pen.Name(w.you) }))
            else w.Put(pen.Raw(foes and "stretch.own" or "stretch.ownPlain", { fights = W.Fights(n), foes = foes })) end
        elseif gap and gap >= 90 then
            later = gap
        elseif pen.toldWho == u.who and pen.toldAt and u.t - pen.toldAt >= 90 and u.t - pen.toldAt <= 1800 then
            -- the same voice again, after a while
            later = u.t - pen.toldAt
        end
    end
    if u.kind == "emote" then later = nil end
    local o = { later = later, near = #para.s > 0, after = st.wanted[u.who] and (u.t - st.wanted[u.who]) <= 900,
        must = u.inArc and true or nil }
    local lastTongue = w.lastTongue
    if u.kind == "chat" and lastTongue and u.t - lastTongue.t <= 90 then
        if u.tongue and u.tongue.lang == lastTongue.lang and u.who ~= lastTongue.who then o.sameTongue = true
        elseif not u.tongue and u.who == lastTongue.who and u.t - lastTongue.t <= 45 then o.plain = true end
    end
    -- "he'll be up ahead": whom a line that opens on he, she or it means
    local opens = tostring(u.text):lower():match("^%s*([%a']+)")
    if opens and (opens:find("^he") or opens:find("^she") or opens:find("^it")) and #opens <= 6 and not u.afterSoon and not u.tooSoon then
        o.about = w.About(u)
    end
    local n0 = #para.s
    local added, gem = Talk.Tell(u, pen, para.s, o)
    if added > 0 then
        Lean(para.s, n0 + 2, n0 + added)
        -- (a line of an exchange the plan put in the spotlight)
        Weigh(para, w.plan and w.plan.uttSpot[u])
        -- (0.8.3: a line about who they are that waited for this)
        local early = People.Before(pen, u.who)
        if early then table.insert(para.s, n0 + 1, MINOR .. early) end
        u.told = true
        para.last = math.max(para.last, u.tEnd or u.t)
        para.us = para.us or {}
        para.us[#para.us + 1] = u
        para.arc = u.inArc or para.arc
        if gem then para.gems[#para.gems + 1] = { text = gem, u = u } end
        if u.act == "request" or u.act == "need" or u.act == "ask" or u.act == "askhave" or u.act == "plan" then st.wanted[u.who] = u.t end
        if u.tongue then w.lastTongue = { lang = u.tongue.lang, who = u.who, t = u.tEnd or u.t } end
        -- (1.0.4: the words a quote stands in open what was really said;
        -- a chant's answer follows it in the narrator's words, unless that
        -- line is one the tale quotes for its own sake: it landed, or was
        -- said in character or in another tongue)
        local said = pen.said
        if said then Cards.Note(pen, said, u.cheer and "chant" or "quote", u) end
        local r = u.reply
        if r and said and not r.u.told and not (r.u.landed or r.u.inCharacter or r.u.tongue) then Reply(w, para, u, r) end
        local beat = People.Beat(pen, u.who, People.MomentOf(u))
        if beat then para.s[#para.s + 1] = MINOR .. beat end
    end
end

-- =========================================================
-- 1.0.4: hard words between friends (an exchange the plan weighed, none
-- of whose lines the tale tells): who had them and, when the lines say
-- so, over what, in the narrator's own words. What was said at the
-- table is never quoted. Then what the log shows came of it.
-- =========================================================
-- what an exchange is known to be, for the bank (Exchanges.Facts)
local function ExFacts(w, ex)
    local times = {}
    for _, e in ipairs(w.H.engages or {}) do times[#times + 1] = e.t end
    return Exchanges.Facts(ex, w.world, times)
end

-- (phase 4) one plain sentence for talk of another kind: a plan made,
-- the way argued over, shouting in a bad moment, a cheer, jokes. Who
-- talked and what kind of talk it was; never what was said.
function WALK.aside(w, ex)
    local pen, W, st = w.pen, w.W, w.st
    if st.exTold[ex] then return end
    for _, u in ipairs(ex.utts) do if u.told then return end end
    local names, voices = {}, ex.voices or ex.speakers or {}
    for i = 1, math.min(3, #voices) do names[i] = pen.Name(voices[i]) end
    if #names < 2 then return end
    local f = ExFacts(w, ex)
    local intent = tostring(ex.intent or "discussion")
    local slots = { who = W.List(names), a = "\5", z = "\6" }
    local lastKill
    for _, k in ipairs(w.H.kills) do if k.t <= ex.t and ex.t - k.t <= Exchanges.AFTER then lastKill = k end end
    if lastKill then slots.foe = pen.Boss(lastKill.foe) else f["after:bosskill"] = nil end
    local s = (f["after:wipe"] and pen.Bank("exchanges", intent .. ".after:wipe", f, slots))
        or (f["after:loot"] and pen.Bank("exchanges", intent .. ".after:loot", f, slots))
        or (f["after:bosskill"] and pen.Bank("exchanges", intent .. ".after:bosskill", f, slots))
        or pen.Bank("exchanges", intent, f, slots)
    if not s then return end
    st.exTold[ex] = true
    local para = w.Into({ talk = true, boss = true, fall = true, misc = true }, ex.t, 75) or w.Open("talk", ex.t)
    Cards.Note(pen, s:match("\5(.-)\6"), "words", nil, ex)
    w.Put(s:gsub("[\5\6]", ""), MINOR)
    para.last = math.max(para.last, ex.tEnd or ex.t)
end

function WALK.exchange(w, m)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    local ex = m.ref
    if st.exTold[ex] then return end
    for _, u in ipairs(ex.utts) do if u.told then return end end
    st.exTold[ex] = true
    local para = w.Into({ talk = true }, ex.t, 75) or w.Open("talk", ex.t)
    Weigh(para, m)
    local names = {}
    for i = 1, math.min(3, #(ex.voices or {})) do names[i] = pen.Name(ex.voices[i]) end
    if #names < 2 then return end
    -- (phase 4: worded from Banks/Bank_Exchanges.lua by what the
    -- exchange is known to be; "argued" only for a dispute)
    local f = ExFacts(w, ex)
    f.friction = true
    -- right after a boss it is told as what followed
    local lead, lastKill = "", nil
    for _, k in ipairs(w.H.kills) do if k.t <= ex.t and ex.t - k.t <= 240 then lastKill = k end end
    if lastKill then
        f["after:bosskill"] = true
        lead = pen.Bank("exchanges", "lead.after:bosskill", f, { foe = pen.Boss(lastKill.foe) }) or ""
    elseif f["after:wipe"] then lead = pen.Bank("exchanges", "lead.after:wipe", f) or ""
    elseif f["before:boss"] then lead = pen.Bank("exchanges", "lead.before:boss", f) or "" end
    -- (the words between {a} and {z} open the lines themselves on Page 1)
    local slots = { who = W.List(names), topic = "", a = "\5", z = "\6" }
    local words = ex.topic and pen.Raw("talk.topic." .. ex.topic) or ""
    local s
    if f["intent:dispute"] then
        slots.topic = words
        s = pen.Bank("exchanges", "dispute", f, slots)
    else
        s = pen.Bank("exchanges", "friction." .. tostring(ex.topic), f, slots)
        if not s then
            slots.topic = words
            s = pen.Bank("exchanges", "friction", f, slots)
        end
    end
    Cards.Note(pen, s:match("\5(.-)\6"), "words", nil, ex)
    s = s:gsub("[\5\6]", "")
    w.Put(lead ~= "" and (lead .. W.Small(s)) or s)
    -- what came of it: one of them left, or they went on (a boss fell after it)
    local tEnd = ex.tEnd or ex.t
    local gone, went = nil, false
    for _, e in ipairs(w.events) do
        if e.t > tEnd then
            if e.kind == "party" and not e.joined and e.who and e.t - tEnd <= 300 then
                for _, v in ipairs(ex.voices) do if P.Full(e.who) == P.Full(v) then gone = gone or e end end
            elseif e.kind == "bosskill" then
                went = true
            end
        end
    end
    if gone then w.Put(pen.Raw("talk.frictionLeft", { who = pen.Name(P.Full(gone.who)) }), FOLLOWS)
    elseif went then w.Put(pen.Raw("talk.frictionOn"), FOLLOWS) end
    para.last = math.max(para.last, tEnd)
end

-- =========================================================
-- A fall of the party
-- =========================================================
local function Killers(w, grp)
    local pen, W, P = w.pen, w.W, w.P
    if grp.boss then return pen.Boss(grp.boss.foe) end
    local list = grp.fight and Tale.Foes(grp.fight.foes) or {}
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    local top = list[1]
    if not top then
        local foe = grp.deaths[1].foe
        return foe and foe ~= "" and (P.boss[foe] and pen.Boss(foe) or W.A(foe)) or nil
    end
    if P.boss[top.name] then return pen.Boss(top.name) end
    return top.n > 1 and ("the " .. W.Plural(top.name)) or W.A(top.name)
end

function WALK.fall(w, grp)
    local pen, W, P, H, C, st = w.pen, w.W, w.P, w.H, w.C, w.st
    local para = w.Open("fall", grp.from)
    local moment = w.plan and w.plan.of[grp]
    para.rank = grp.wipe and 3 or 2
    Weigh(para, moment)
    para.wipe = grp.wipe and true or nil
    para.fallOf = grp.deaths[1].who
    -- a fall in the middle of someone's trouble is part of it
    for _, u in ipairs(w.utts) do
        if u.inArc and u.inArc.who == para.fallOf and u.t <= grp.from and u.inArc.t >= grp.from then para.arc = u.inArc end
    end
    local lw = grp.told
    local lead = ""
    if lw and not lw.told then
        local n0 = #para.s
        local added, gem = Talk.Tell(lw, pen, para.s, { must = true })
        if added > 0 then
            Lean(para.s, n0 + 2, n0 + added)
            lw.told = true
            if gem then para.gems[#para.gems + 1] = { text = gem, u = lw } end
            local beat = People.Beat(pen, lw.who, People.MomentOf(lw))
            if beat then para.s[#para.s + 1] = MINOR .. beat end
            if lw.silence and not lw.unanswered and not lw.landed then w.Put(pen.Raw("react.nobody"), FOLLOWS) end
            if grp.from - (lw.tEnd or lw.t) >= 20 then lead = pen.Raw("fall.later", { later = W.Later(grp.from - (lw.tEnd or lw.t)) }) end
        end
    end
    pen.NewPara()
    local deaths, foes = grp.deaths, Killers(w, grp)
    if #deaths == 1 then
        -- (phase 4: someone the paragraph has named already is "she")
        local who = pen.Forms(deaths[1].who).Sub
        -- the same person down again to the same foes, soon after: say
        -- "fell again", never the same sentence twice (Ashenvale)
        local key, prior = P.Full(deaths[1].who), w.fellBefore[P.Full(deaths[1].who)]
        w.fellBefore[key] = { foes = foes or "", t = grp.from }
        if prior and prior.foes == (foes or "") and grp.from - prior.t <= 1800 then
            w.Put(lead .. pen.Raw("fall.again", { who = who }))
        else
            w.Put(lead .. (foes and pen.Raw("fall.one", { who = who, foes = foes }) or pen.Raw("fall.onePlain", { who = who })))
        end
        pen.subj, pen.blur = P.Full(deaths[1].who), nil
    else
        local s = lead .. (foes and pen.Raw("fall.first", { who = pen.Name(deaths[1].who), foes = foes })
            or pen.Raw("fall.firstPlain", { who = pen.Name(deaths[1].who) }))
        local k = 2
        while deaths[k] and deaths[k].t - deaths[k - 1].t <= 20 do
            s = s .. pen.Raw("fall.then", { who = pen.Name(deaths[k].who) })
            k = k + 1
        end
        w.Put(s .. ".")
        for j = k, #deaths do w.Put(pen.Raw("fall.heldOn", { who = pen.Name(deaths[j].who) }), FOLLOWS) end
    end
    -- someone's first fall of the run, when it fits who they are
    local first = P.Full(deaths[1].who)
    if not st.fell[first] and not grp.wipe then
        local beat = People.Beat(pen, first, "firstfall")
        if beat then w.Put(beat, MINOR) end
    end
    for _, d in ipairs(deaths) do st.fell[P.Full(d.who)] = true end
    for _, pet in ipairs(grp.pets or {}) do
        local owner = P.Full(pet.who)
        if P.Is(owner) and pet.pet then
            st.petTold[pet.pet] = true
            w.Put(pen.Raw(pet.family and "fall.pet" or "fall.petPlain", { whose = pen.Forms(owner).Pos, family = pet.family and pet.family:lower(), pet = pet.pet }), FOLLOWS)
        end
    end
    -- who was left, and how it ended
    local standing = {}
    for _, name in ipairs(grp.standing or {}) do
        if w.Present(name, grp.from) then standing[#standing + 1] = name end
    end
    local won = grp.fight and grp.fight.e and grp.fight.e.outcome == "won"
    if #standing == 0 and #P.list > 1 and #deaths > 1 then
        w.Put(pen.Raw("fall.nobody"), FOLLOWS)
    elseif won and #deaths >= 2 and #standing >= 1 and #standing <= 2 then
        local names = {}
        for _, n in ipairs(standing) do names[#names + 1] = pen.Name(n) end
        w.Put(pen.Raw(#standing == 1 and "fall.alone" or "fall.finished", { who = W.List(names) }))
    end
    if grp.fight and C.longest == grp.fight.e and C.fights >= 4 then w.Put(pen.Raw("fall.longest"), FOLLOWS) end
    if grp.fight then w.fightMark = math.max(w.fightMark, grp.fight.to) end
    -- the talk about it
    local talk = {}
    for _, u in ipairs(grp.after or {}) do
        if u.picked and u.picked ~= "farewell" and not u.told and u.inFall == grp then talk[#talk + 1] = u end
    end
    local owned = {}
    if #talk > 0 then
        if #para.s >= 3 then
            local wipe, who = para.wipe, para.fallOf
            para = w.Open("fall", grp.to)
            para.wipe, para.fallOf, para.second = wipe, who, true
            para.rank = wipe and 3 or 2
            Weigh(para, moment)
        end
        for _, u in ipairs(talk) do
            local o = { near = true, after = st.wanted[u.who] and (u.t - st.wanted[u.who]) <= 900 }
            local n0 = #para.s
            local added, gem = Talk.Tell(u, pen, para.s, o)
            if added > 0 then
                Lean(para.s, n0 + 2, n0 + added)
                u.told = true
                para.last = math.max(para.last, u.tEnd or u.t)
                if gem then para.gems[#para.gems + 1] = { text = gem, u = u } end
                if u.act == "ownup" or u.act == "forgot" then owned[u.who] = true end
                local beat = People.Beat(pen, u.who, People.MomentOf(u))
                if beat then para.s[#para.s + 1] = MINOR .. beat end
                if u.act == "request" or u.act == "need" or u.act == "ask" or u.act == "plan" then st.wanted[u.who] = u.t end
            end
        end
    end
    local n = 0
    for _ in pairs(owned) do n = n + 1 end
    if n >= 2 then w.Put(pen.Raw("fall.blame", { n = W.Number(n) }), FOLLOWS) end
    if grp.wipe then
        local nth = 0
        for i, wp in ipairs(H.wipes) do if wp == grp.wipe then nth = i end end
        w.Put(#H.wipes == 1 and pen.Raw("fall.onlyWipe") or pen.Raw("fall.nthWipe", { nth = W.Nth(nth) }), FOLLOWS)
    end
end

-- =========================================================
-- A boss
-- =========================================================
function WALK.engage(w, e)
    w.engaged[e.foe] = (w.engaged[e.foe] or 0) + 1
end

-- What the recording itself saw of a spotlight fight, two things at
-- most: the recorder's own moves, someone caught by the foe's crowd
-- control, a pet that died in it. Never a blow nobody logged.
-- (phase 4: worded from Banks/Bank_Combat.lua. Every group there names
-- the facts it needs and Combat.Facts reads them from the fight's own
-- record, so a sentence whose fact is not in the log cannot be said.
-- Three things at most for the last lord, two for anyone else. `key`:
-- how the kill itself was told, so nothing is said twice.)
local function Texture(w, e, key)
    local pen, W, P, st, plan = w.pen, w.W, w.P, w.st, w.plan
    local c = e.combat or {}
    local moves = Plan.Moves(c.myMoves, 2)
    local f = Combat.Facts(c, moves)
    local climax = plan and plan.climaxKill == e
    local n, most = 0, climax and 3 or 2
    local function Say(group, slots)
        if n >= most then return false end
        local s = pen.Bank("combat", group, f, slots)
        if not s then return false end
        w.Put(s, MINOR)
        n = n + 1
        return true
    end
    -- the recorder's own part, by its school when all of it is of one
    if f.myMoves then
        local you = pen.Forms(w.you)
        local slots = { who = you.Sub, whose = you.Pos, moves = W.List(moves) }
        local school
        for _, row in ipairs(Combat.SCHOOL) do if f[row[1]] then school = row[1] end end
        local _ = (school and Say("moves." .. school, slots)) or Say("moves", slots)
    end
    for _, x in ipairs(c.cc or {}) do
        local who = x.who and P.Full(x.who)
        if who and P.Is(who) and x.what and x.what ~= "mind control" then
            Say("cc", { whom = pen.Name(who), what = x.what })
            break
        end
    end
    for _, pet in ipairs(c.petDeaths or {}) do
        local owner = pet.who and P.Full(pet.who)
        if n < most and owner and P.Is(owner) and pet.pet and not st.petTold[pet.pet] then
            st.petTold[pet.pet] = true
            Say("pet", { owner = pen.Name(owner), pet = pet.pet })
        end
    end
    -- who stood where, once in a book: at the last lord when there is one
    if not st.rolesSaid and (climax or not (plan and plan.climaxKill)) and (f.tank or f.healer) then
        local tank, healer = f.tank and P.Full(f.tankName), f.healer and P.Full(f.healerName)
        if tank and not P.Is(tank) then f.tank, tank = nil, nil end
        if healer and not P.Is(healer) then f.healer, healer = nil, nil end
        local slots = { tank = tank and pen.Name(tank), healer = healer and pen.Name(healer) }
        if Say("roles", slots) or Say("healer", slots) or Say("tank", slots) then st.rolesSaid = true end
    end
    Say(f.fleeMany and "fleeMany" or "flee")
    -- how long, and what it had cost before, where the kill has not said it
    local plain = key == "boss.kill" or key == "boss.killAnother" or key == "boss.killLord" or key == "boss.killAsSaid"
    if plain and w.C.fastest ~= e and w.C.slowest ~= e then Say("long") end
    if key ~= "boss.killTries" then
        local _ = Say("wipes") or Say("resets")
    end
end

-- (phase 4) the talk before a spotlight fight, or the cheering after
-- it, in a sentence that names who talked (Banks/Bank_Exchanges.lua);
-- its words open the lines themselves on the short tale's page
local function Told(w, ex, group, foe)
    local pen, W = w.pen, w.W
    local names, voices = {}, ex.voices or ex.speakers or {}
    for i = 1, math.min(3, #voices) do names[i] = pen.Name(voices[i]) end
    if #names < 2 then return nil end
    local f = { ["intent:" .. group] = true }
    if foe then f["after:bosskill"] = true end
    local slots = { who = W.List(names), foe = foe, a = "\5", z = "\6" }
    local s = (foe and pen.Bank("exchanges", group .. ".after:bosskill", f, slots)) or pen.Bank("exchanges", group, f, slots)
    if not s then return nil end
    Cards.Note(pen, s:match("\5(.-)\6"), "words", nil, ex)
    return (s:gsub("[\5\6]", ""))
end

-- A montage: the routine bosses in a row are told once, when the first
-- of them falls (the plan knows the rest); the others only keep the
-- paragraph's time, so its picture and its spoils still find it
local function Montage(w, e, m, para)
    local pen, W, st = w.pen, w.W, w.st
    local group = m.group
    para.montage = group
    st.montaged, st.montagePara = group, para
    st.lastKill = nil
    local n, foes = w.Stretch(e.from or e.t, true)
    local way = n >= 2 and foes or nil
    local names = {}
    for i, k in ipairs(group.kills) do names[i] = pen.Boss(k.foe, #group.kills > 1) end
    local key
    if #names > 1 then
        key = way and "boss.montageWay" or "boss.montage"
    else
        -- (the last boss of the run, after the last lord: a coda)
        local plan, kills = w.plan, w.H.kills
        local last = kills[#kills]
        for _, k in ipairs(kills) do if k.t > last.t then last = k end end
        local coda = plan.climaxKill and plan.climaxKill ~= e and e == last and e.t > plan.climaxKill.t
        key = (coda and "boss.coda") or (way and "boss.montageOneWay") or "boss.montageOne"
    end
    -- (phase 4: a word of the place going on, then the bosses, both
    -- from the banks; the coda keeps its own line)
    local slots = { foe = names[1], list = W.List(names), foes = way }
    local said
    if key ~= "boss.coda" then
        if #names > 1 and #para.s > 0 then
            local air = Atmosphere.Bridge(pen, w.placeName)
            if air then w.Put(air, MINOR) end
        end
        said = pen.Bank("combat", (key:gsub("^boss%.", "")), { montage = true, way = way and true or nil }, slots)
    end
    w.Put(said or pen.Raw(key, slots))
end

function WALK.bosskill(w, e)
    local pen, W, C, st, plan = w.pen, w.W, w.C, w.st, w.plan
    local m = plan and plan.of[e]
    local mode = m and m.mode or "normal"
    local cur = w.cur
    local before, beforeT = cur and cur.s[#cur.s], cur and cur.last
    local prevKill = st.lastKill
    st.killed[e.foe] = true
    -- a later boss of a montage already told: only its paragraph keeps pace
    if mode == "montage" and m.nth > 1 and st.montaged == m.group then
        -- (whatever was put down since: the paragraph that told it)
        local told = st.montagePara
        if told and told.montage == m.group then told.foe, told.last = e.foe, math.max(told.last, e.t) end
        w.fightMark = math.max(w.fightMark, e.t)
        return
    end
    local para = w.Into({ boss = true }, e.t, 600)
    if not (para and para.foe == e.foe) then
        -- (0.8.3: another boss's paragraph keeps its own last moment,
        -- the map beside the book reads it)
        if para then para.last = beforeT end
        para = w.Open("boss", e.t)
        para.foe = e.foe
    else
        w.ActBridge(e.t)
    end
    para.killed, para.at = true, e.t
    Weigh(para, m)
    if mode == "montage" then
        Montage(w, e, m, para)
        w.fightMark = math.max(w.fightMark, e.t)
        return
    end
    local spot = mode == "spotlight"
    -- (the talk before a spotlight fight, when they stopped for it)
    local counsel = spot and plan.counsel[e]
    if counsel and not st.exTold[counsel] then
        st.exTold[counsel] = true
        w.Put(Told(w, counsel, "strategy") or pen.Raw("boss.spotCounsel"), MINOR)
    end
    local lead = w.StretchLead(e.from or e.t)
    local tries = math.max(tonumber(e.attempt) or 1, w.engaged[e.foe] or 1)
    local key = "boss.kill"
    if tries > 1 then key = "boss.killTries"
    elseif e.dur and e.dur >= 150 then key = "boss.killLong"
    elseif e.dur and e.dur > 0 and e.dur <= 45 and (not w.quickSaid or C.fastest == e) then
        key, w.quickSaid = "boss.killQuick", true
    end
    -- the talk just before named this boss: the kill answers it
    local prev = before and e.t - (beforeT or 0) <= 300 and Tale.Unmark(before):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower() or ""
    local named = false
    for word in tostring(e.foe):gsub("'", ""):gmatch("%a+") do
        if #word >= 5 and prev:gsub("'", ""):find(word:lower(), 1, true) and (prev:find(" could ") or prev:find("need") or prev:find("go after")
            or prev:find("wanted") or prev:find(" kill")) then named = true end
    end
    if named and lead == "" and key ~= "boss.killTries" and not prev:find("\"") then key = "boss.killAsSaid" end
    -- (1.0: a plain kill right after another plain one reads as more of
    -- the same, not a second "X fell.")
    if key == "boss.kill" and lead == "" and prevKill == "boss.kill" and e.t - (st.lastKillT or 0) <= 900 then key = "boss.killAnother" end
    -- (1.0.4: the last lord of the place never falls as one more of the same)
    if spot and plan.climaxKill == e and (key == "boss.kill" or key == "boss.killAnother") then key = "boss.killLord" end
    st.lastKill, st.lastKillT = key, e.t
    local said = pen.Raw(key, { foe = pen.Boss(e.foe), nth = W.Nth(tries) })
    -- ("One fight later, they brought down ...": a plain word after the lead goes small)
    if lead ~= "" then said = W.Small(said) end
    w.Put(lead .. said)
    if C.fastest == e and key ~= "boss.killTries" then w.Put(pen.Raw("boss.fastest"), FOLLOWS)
    elseif C.slowest == e and (e.dur or 0) >= 50 then w.Put(pen.Raw("boss.slowest"), FOLLOWS) end
    if spot then
        Texture(w, e, key)
        -- (the last lord of the place, when the plan knows it is)
        if plan.lastLord and plan.climaxKill == e then
            w.Put(pen.Raw("boss.spotMaster", { place = W.Place(w.placeName) }))
        end
        local cheer = plan.cheer[e]
        if cheer and not st.exTold[cheer] then
            st.exTold[cheer] = true
            w.Put(Told(w, cheer, "celebration", pen.Boss(e.foe)) or pen.Raw("boss.spotCheer"), MINOR)
        end
    end
    w.fightMark = math.max(w.fightMark, e.t)
end

function WALK.reset(w, e)
    local pen = w.pen
    local para = w.Open("boss", e.t)
    para.foe = e.foe
    Weigh(para, w.plan and w.plan.of[e])
    w.Put(pen.Raw((tonumber(e.pct) or 100) <= 15 and "boss.resetClose" or "boss.reset", { foe = pen.Boss(e.foe) }))
end

function WALK.npc(w, e)
    local pen, P, st = w.pen, w.P, w.st
    local yelled = w.yelled
    -- a boss's shout before it falls; in the open world a voice now and then
    local isBoss = P.boss[e.who]
    -- (1.0: in the open world only a line that weighs: "Be cleansed!"
    -- said at every bear is no story)
    local words = isBoss and Tale.NpcWords(e.text, 110) or (w.world and Stakes.Best(e.text, 110)) or nil
    if words and st.quoted[words] then words = nil end
    if words and not yelled[e.who] and not yelled[words] and ((isBoss and st.npcQuotes < 4) or (w.world and st.npcQuotes < 2 and not e.combat)) then
        yelled[e.who], yelled[words], st.quoted[words] = true, true, true
        st.npcQuotes = st.npcQuotes + 1
        local para
        if isBoss then
            para = w.Open("boss", e.t)
            para.foe, para.yell = e.who, true
        else
            para = w.Into({ errand = true, misc = true, place = true }, e.t, 120) or w.Open("misc", e.t)
        end
        w.Put(pen.Raw(isBoss and "boss.yell" or "npc.said", { who = isBoss and pen.Boss(e.who) or pen.Npc(e.who) }) .. " " .. w.NpcQuote(words))
    end
end

function WALK.saved(w, e)
    local pen, P = w.pen, w.P
    local _ = w.Into({ boss = true, misc = true, fall = true }, e.t, 90) or w.Open("misc", e.t)
    local who, by = P.Full(e.who), P.Full(e.by)
    local t = pen.Slots(who)
    w.Put(pen.Raw(by ~= who and "saved.by" or "saved.own", { who = pen.Name(who), by = pen.Name(by), spell = e.spell, him = t.him }))
end

function WALK.rez(w, e)
    local pen, P = w.pen, w.P
    local _ = w.Into({ fall = true, misc = true }, e.t, 240) or w.Open("misc", e.t)
    -- (phase 4: "Mira raised her", when the paragraph is about who fell)
    local who = pen.Name(P.Full(e.who))
    w.Put(pen.Raw("fall.raised", { who = who, target = pen.Forms(P.Full(e.target)).obj }))
end
