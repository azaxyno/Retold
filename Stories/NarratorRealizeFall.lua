-- Retold - NarratorRealizeFall.lua (1.2, split from NarratorRealize.lua)
-- A fall of the party, told from the walk (NarratorTale.lua): who went
-- down, in which order, who finished the fight, the talk about why.
-- One entry in Tale.WALK (fall). Split from NarratorRealize.lua (phase 2).
-- 1.2 (readability phase 3): a fall of the party is told in order: what
-- went wrong (the line said before it, the cause someone saw, how the
-- fight grew), how fast it fell apart (two names at most, then the rest),
-- the way back, then what they said. Local only.
local _, ns = ...
local Talk = ns.narratorTalk
local People = ns.narratorPeople
local Tale = ns.narratorTale
local Cards = ns.narratorCards
local WALK = Tale.WALK
local FOLLOWS, MINOR = Tale.FOLLOWS, Tale.MINOR
local Shared = ns.narratorRealize   -- helpers shared with NarratorRealize.lua
local Lean, DependsOn, Glue, Weigh = Shared.Lean, Shared.DependsOn, Shared.Glue, Shared.Weigh
local Falls = ns.narratorFalls     -- (1.3) the chronicler's fall lookup, plan.voice == 2 only
local Stitch = ns.narratorStitch   -- (1.3, pass 2b) the joins of one moment, the chronicler only

-- =========================================================
-- A fall of the party
-- =========================================================
-- (1.3) on the open road a known elite (a row in BossWords.lua) is told by
-- its look, like a lord, and never "a Hogger"
local function Known(w, name)
    return w.P.boss[name] or (w.world and Tale.RoadHasRow and Tale.RoadHasRow(name)) or false
end
local function Killers(w, grp)
    local pen, W = w.pen, w.W
    if grp.boss then return pen.Boss(grp.boss.foe) end
    local list = grp.fight and Tale.Foes(grp.fight.foes) or {}
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    local top = list[1]
    if not top then
        local foe = grp.deaths[1].foe
        return foe and foe ~= "" and (Known(w, foe) and pen.Boss(foe) or W.A(foe)) or nil
    end
    if Known(w, top.name) then return pen.Boss(top.name) end
    return top.n > 1 and ("the " .. W.Plural(top.name)) or W.A(top.name)
end
-- (1.3) the known elite of the road brought down in the fight of this fall,
-- or nil: its kill is told first, in the fall's paragraph (Tale.NamedKill)
local function EliteKilled(w, grp)
    if not w.world or not Tale.RoadHasRow then return nil end
    local fe = grp.fight and grp.fight.e
    local t1 = fe and tonumber(fe.t) or grp.from
    local t0 = fe and fe.dur and (t1 - fe.dur) or grp.from
    local names = {}
    for _, f in ipairs(grp.fight and Tale.Foes(grp.fight.foes) or {}) do names[#names + 1] = f.name end
    if #names == 0 and grp.deaths[1] and grp.deaths[1].foe then names[1] = grp.deaths[1].foe end
    for _, name in ipairs(names) do
        if Tale.RoadHasRow(name) then
            for _, e in ipairs(w.events) do
                if e.kind == "kill" and e.foe == name and e.t >= t0 - 5 and e.t <= t1 + 120 then return name end
            end
        end
    end
    return nil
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
    local lwHere
    if lw and not lw.told then
        local n0 = #para.s
        local added, gem = Talk.Tell(lw, pen, para.s, { must = true })
        if added > 0 then
            Lean(para.s, n0 + 2, n0 + added)
            lw.told = true
            lwHere = true
            -- (9 Dec: a line told before a fall opens its talk too)
            if pen.said then Cards.Note(pen, pen.said, "quote", lw) end
            if gem then para.gems[#para.gems + 1] = { text = gem, u = lw } end
            local beat = People.Beat(pen, lw.who, People.MomentOf(lw))
            if beat then para.s[#para.s + 1] = MINOR .. beat end
            if lw.silence and not lw.unanswered and not lw.landed then w.Put(pen.Raw("react.nobody"), FOLLOWS) end
            if grp.from - (lw.tEnd or lw.t) >= 20 then lead = pen.Raw("fall.later", { later = W.Later(grp.from - (lw.tEnd or lw.t)) }) end
        end
    end
    -- (1.2) the talk about it: what was said after, and what of it says
    -- why it went wrong (told first, before the falls)
    local talk, causes = {}, {}
    for _, u in ipairs(grp.after or {}) do
        if u.picked and u.picked ~= "farewell" and not u.told and u.inFall == grp then
            local cause = u.act == "cause"
            for _, a in ipairs(u.acts or {}) do if a.act == "cause" then cause = true end end
            if cause then causes[#causes + 1] = u else talk[#talk + 1] = u end
        end
    end
    local owned, prevTold = {}, nil
    -- one line of the talk into the paragraph; returns the sentence index
    -- range it took (nil when nothing was told)
    local function TellOne(u, cause)
        local o = { near = true, after = st.wanted[u.who] and (u.t - st.wanted[u.who]) <= 900 }
        local n0 = #para.s
        local lone = Stitch.LoneLine(w, u)
        -- (pass 2c) a lone line of the talk after a fall, tied to no beat, leaves
        -- the prose like any other (the talk card and the Full Log keep it)
        if lone and not lone.lead and not cause then return nil end
        local added, gem = Talk.Tell(u, pen, para.s, o)
        if added <= 0 then return nil end
        -- (1.3, pass 2b) a line said alone right after a fall says so ("From the floor, ...")
        if lone and lone.lead and pen.said then
            para.s[n0 + 1] = Stitch.Led(para.s[n0 + 1], lone.lead)
        end
        Lean(para.s, n0 + 2, n0 + added)
        local glued = DependsOn(u, prevTold)
        if glued then Glue(para.s, n0, added, u) end
        prevTold = u
        u.told = true
        -- (9 Dec: and so does the talk about a fall, asked and answered)
        if pen.said then Cards.Note(pen, pen.said, "quote", u) end
        para.last = math.max(para.last, u.tEnd or u.t)
        if gem then para.gems[#para.gems + 1] = { text = gem, u = u } end
        if u.act == "ownup" or u.act == "forgot" then owned[u.who] = true end
        local beat = People.Beat(pen, u.who, People.MomentOf(u))
        if beat then para.s[#para.s + 1] = MINOR .. beat end
        if u.act == "request" or u.act == "need" or u.act == "ask" or u.act == "plan" then st.wanted[u.who] = u.t end
        return glued and math.max(1, n0) or n0 + 1, #para.s
    end
    local causeAt = #causes > 0 and #para.s + 1 or nil
    for _, u in ipairs(causes) do TellOne(u, true) end
    if causeAt and causeAt > #para.s then causeAt = nil end
    prevTold = nil
    -- (12 Dec) a wall: the tries a lord cost after the first are not
    -- listed one by one (Plan.DWALL; the first reset names their count)
    -- (the falls of a lost try on it, a wipe or a fall in a try that ended
    -- in one; the try it fell on is told as it was)
    local wallFoe = (grp.wipe and grp.wipe.foe) or (grp.deaths[1] and grp.deaths[1].foe)
    local folded = wallFoe and w.plan and w.plan.walls and w.plan.walls[wallFoe] and st.wallTold and st.wallTold[wallFoe]
    if folded and not grp.wipe then
        local lost = false
        for _, e in ipairs(w.events) do
            if (tonumber(e.t) or 0) >= grp.from and e.foe == wallFoe then
                if e.kind == "reset" or e.kind == "wipe" then lost = true break end
                if e.kind == "bosskill" then break end
            end
        end
        folded = lost
    end
    for _, d in ipairs(folded and grp.deaths or {}) do st.fell[P.Full(d.who)] = true end
    if not folded then
    local elite = EliteKilled(w, grp)
    if elite then Tale.NamedKill(w, elite, grp.from, true) end
    local deaths, foes = grp.deaths, Killers(w, grp)
    -- (1.3, pass 2b) one name once in a list of falls: someone down twice
    -- in one fight is not "X fell first. X fell soon after."
    if w.plan and w.plan.voice == 2 and #deaths >= 2 then
        local seen, one = {}, {}
        for _, d in ipairs(deaths) do
            local key = P.Full(d.who)
            if not seen[key] then seen[key] = true one[#one + 1] = d end
        end
        deaths = one
    end
    -- 1.1.0: how it began and grew, when two or more fell in it (1.2:
    -- told before the falls, as the cause the log holds)
    local fe = grp.fight and grp.fight.e
    if fe and #deaths >= 2 then
        local owner = fe.firstOwner and P.Full(fe.firstOwner)
        -- (not when someone's own words about a pet are told with this fall:
        -- one pet line, and theirs wins)
        local saidPet = false
        for _, u in ipairs(causes) do
            for _, a in ipairs(u.acts or {}) do if a.act == "cause" and a.pet then saidPet = true end end
        end
        if fe.firstPet and owner and P.Is(owner) and not saidPet then
            w.Put(pen.Raw("fall.firstPet", { pet = fe.firstPet, whose = W.Possessive(pen.Name(owner)) }))
        end
        if (fe.joined or 0) > 0 then w.Put(pen.Raw(fe.joinFled and "fall.grewFled" or "fall.grew")) end
    end
    -- who was left, and how it ended
    local standing = {}
    for _, name in ipairs(grp.standing or {}) do
        if w.Present(name, grp.from) then standing[#standing + 1] = name end
    end
    local won = grp.fight and grp.fight.e and grp.fight.e.outcome == "won"
    pen.NewPara()
    -- (12 Dec, item 170) a friend's fall to a lord outlasts the run's
    -- filler on Page 1 ("A few fights later ...", "fell quickly")
    local toLord
    do
        local d1 = deaths[1] and deaths[1].foe
        if grp.boss or grp.wipe or (d1 and P.boss[d1]) then toLord = Tale.KEEPFALL end
        -- (12 Dec) one fall beat a lord holds Page 1, the first: the
        -- falls after it in the same fight go when the page is full
        local foeKey = (grp.boss and grp.boss.foe) or (grp.wipe and grp.wipe.foe) or d1
        if toLord and foeKey then
            st.fallPinned = st.fallPinned or {}
            if st.fallPinned[foeKey] then toLord = nil else st.fallPinned[foeKey] = true end
        end
    end
    local multiAnchor, allAgain
    local v2 = w.plan and w.plan.voice == 2
    local fallAt, allJoined
    -- (1.3) the chronicler's line for one fall: the lord, the kind of foe,
    -- the situation (nil: the 1.2.0 sentence stands)
    -- (pass 2c) the book's few lord and kind lines (Falls.Slots): this fall's slot, if any
    local fslots = v2 and w.plan.frame and w.plan.frame.falls and w.plan.frame.falls.of[grp]
    -- (13 Dec) "the others finished it without them" only where the fight was
    -- won (379) and the fallen's first-fall beat will not watch it from the
    -- ground (decided now, before the fall is worded: People.Pov)
    local noFinish
    -- (396) "could only watch the others fight on" needs a fight line (or a lord's) the fall belongs to
    local hasFight = (grp.fight and grp.fight.e) or grp.boss or nil
    if v2 then
        local f0 = P.Full(deaths[1].who)
        local watch = not st.fell[f0] and not grp.wipe and People.Pov(pen, f0, "firstfall", not hasFight)
        noFinish = watch or not won
    end
    local notOnly = v2 and #(H.deaths or {}) > 1 or nil
    local function V2One(who, again)
        if not v2 then return nil end
        local pr = P.Pron(deaths[1].who)
        local slot = fslots and fslots.A or nil
        local s = Falls.One(w, grp, who, { foes = foes, won = won, again = again, slot = slot, noFinish = noFinish, notOnly = notOnly,
            them = pr and pr.obj or "them", their = pr and pr.pos or "their", they = pr and pr.sub or "they", were = pr and "was" or "were" })
        if s and lead ~= "" then s = W.Small(s) end
        s = s and (lead .. s) or nil
        -- (a line that is not one of Page 1's own is told there by its situation)
        if s and slot and not slot.page then
            local alt = Falls.One(w, grp, who, { foes = foes, won = won, again = again, noFinish = noFinish, notOnly = notOnly,
                them = pr and pr.obj or "them", their = pr and pr.pos or "their", they = pr and pr.sub or "they", were = pr and "was" or "were" })
            if alt then s = s .. "\20" .. (lead ~= "" and (lead .. W.Small(alt)) or alt) .. "\20" end
        end
        return s
    end
    -- (1.3, W-2) a road fall told by its kind of foe, the chronicler's switch on
    -- (plan.roadKinds); nil: told as it always was
    -- (1.4) a road fall the solo writer's fall sources know: the world's own cause, another
    -- player, or no word of the cause at all (never "died"). Lines that say "alone" are left
    -- out: a party was there. nil: the kind's line or the old wording tells it.
    local function RoadFact(who)
        if v2 or not (w.world and w.plan and w.plan.roadKinds) then return nil end
        local d = deaths[1]
        if not d then return nil end
        local fact
        if d.cause then fact = { cause = d.cause }
        elseif d.isPlayer and d.foe and d.foe ~= "" then fact = { foe = ns.StripRealm(d.foe) or d.foe, isPlayer = true }
        elseif not foes and not d.foe then fact = {} end
        if not fact then return nil end
        local _, _, lines, said = Falls.SoloSource(fact)
        local keep = {}
        for _, t in ipairs(type(lines) == "table" and lines or {}) do
            if not t:find(" alone", 1, true) then keep[#keep + 1] = t end
        end
        if #keep == 0 then return nil end
        local at = (ns.BankHash(who .. "|" .. tostring(grp.from)) % #keep) + 1
        if w.roadFallLast == keep[at] then at = (at % #keep) + 1 end
        w.roadFallLast = keep[at]
        local pr = P.Pron(d.who)
        local s = W.Fill(keep[at], { who = who, foe = said or "", them = pr and pr.obj or "them", their = pr and pr.pos or "their",
            they = pr and pr.sub or "they", were = pr and "was" or "were" })
        s = ns.PossessiveS(s):gsub("(%a)s's(%A)", "%1s'%2")
        s = W.Cap(s)
        if lead ~= "" then s = lead .. W.Small(s) end
        return s
    end
    local function RoadKind(who)
        local fact = RoadFact(who)
        if fact then return fact end
        if v2 or not (w.world and w.plan and w.plan.roadKinds and foes) then return nil end
        local s = Falls.One(w, grp, who, { road = true, foes = foes, won = won })
        if s and lead ~= "" then s = lead .. W.Small(s) end
        return s
    end
    if #deaths == 1 then
        w.lastWhole = nil
        -- (phase 4: someone the paragraph has named already is "she")
        local who = pen.Forms(deaths[1].who).Sub
        -- the same person down again to the same foes, soon after: say
        -- "fell again", never the same sentence twice (Ashenvale)
        local key, prior = P.Full(deaths[1].who), w.fellBefore[P.Full(deaths[1].who)]
        w.fellBefore[key] = { foes = foes or "", t = grp.from }
        -- (phase 3 wrap-up: down again within Plan.FELL_AGAIN is told as
        -- one rough stretch, whatever the foes)
        local again = moment and moment.again and prior and moment.again
        local same = prior and prior.foes == (foes or "")
        -- (the two-page overhaul) a friend down to the same foes right
        -- after another's fall is told as the same trouble going on
        local lf = w.lastFall
        local too = lf and foes and lf.foes == foes and lf.who ~= key and grp.from - lf.t <= Tale.FALL_TOO
        -- (12 Dec, item 171: "fell again" and "the same way" refer back to
        -- the fall they follow, and Page 1 keeps them only with it)
        local anchor = w.NewAnchor()
        w.fellBefore[key].anchor = anchor
        if prior and same and grp.from - prior.t <= 1800 then
            w.Put(V2One(who, true) or (lead .. pen.Raw("fall.again", { who = who })))
            w.Tag(toLord, anchor, prior.anchor)
        elseif too and not again then
            -- (1.3, pass 2b: the chronicler paints each fall; "the same way" leaned on a plain one)
            w.Put(V2One(who) or (lead .. pen.Raw("fall.too", { who = who })))
            w.Tag(toLord, anchor, lf.anchor, true)
        elseif again and foes then
            w.Put(V2One(who, true) or (lead .. pen.Raw("fall.againTo", { who = who, foes = foes })))
            w.Tag(toLord, anchor, prior and prior.anchor)
        else
            w.Put(V2One(who) or RoadKind(who) or (lead .. (foes and pen.Raw("fall.one", { who = who, foes = foes }) or pen.Raw("fall.onePlain", { who = who }))))
            w.Tag(toLord, anchor)
        end
        fallAt = #para.s
        w.NoIntro()
        -- (1.3, pass 2b: a streak of falls is remarked on once a run)
        -- (1.3, task 4b: the remark counts the falls the book told of this person,
        -- never the ones the log holds that no sentence shows: "the third time" after one)
        st.toldFalls = st.toldFalls or {}
        st.toldFalls[key] = (st.toldFalls[key] or 0) + 1
        local told = st.toldFalls[key]
        if again and v2 and (st.streakSaid or told < 2) then again = nil end
        if again and v2 then st.streakSaid = true end
        if again then
            local f = pen.Forms(deaths[1].who)
            local line = (again.n >= 3 and (not v2 or told >= 3) and "fall.stretchMore") or (same and foes and "fall.stretchSame") or "fall.stretch"
            w.Put(pen.Raw(line, { whom = f.obj, whose = f.pos }), FOLLOWS)
        end
        pen.subj, pen.blur = P.Full(deaths[1].who), nil
    else
        local k = 2
        while deaths[k] and deaths[k].t - deaths[k - 1].t <= 20 do k = k + 1 end
        -- (1.3, pass 2b) the whole party down, however spread out: one chain,
        -- told as one sentence below ("..., then the rest, until nobody ...")
        if v2 and #standing == 0 and #P.list > 1 then k = #deaths + 1 end
        -- (pass 2c) two or more falls of one fight are one sentence, whatever the
        -- seconds between them: "first" is never said without the next
        if v2 then k = #deaths + 1 end
        -- (12 Dec) the same ones down in the same order to the same foes as
        -- the last time: told as the same thing happening again, never the
        -- same list twice ("Lysa went down, then Corin" ... and again)
        local sig = (foes or "") .. "|"
        for j = 1, k - 1 do sig = sig .. P.Full(deaths[j].who) .. "|" end
        local repeated = w.lastFallSig == sig and k > 2
        local sameAnchor = w.lastFallAnchor
        w.lastFallSig = sig
        -- (1.2) the collapse is short: two named at most, in order, and
        -- the others told together ("then the rest" when none stood, else
        -- their count in words; "one more" where the rest is one)
        local whole = #standing == 0 and k - 1 == #deaths and #P.list > 1
        local function Rest()
            local n = k - 3
            if n <= 0 then return "" end
            if whole and n >= 2 then return pen.Raw("fall.thenRest") end
            return pen.Raw("fall.thenMore", { n = W.Number(n) })
        end
        local s, grouped
        if whole and grp.wipe and w.lastWhole then
            -- two falls of the whole party in a row: the second is shorter
            allAgain = w.lastWhole
            s = pen.Raw((foes and foes ~= allAgain.foes) and "fall.allAgainTo" or "fall.allAgain", { who = pen.Name(deaths[1].who), foes = foes })
            s = lead ~= "" and (lead .. W.Small(s)) or s
        elseif repeated then
            local rest = pen.Name(deaths[2].who) .. Rest()
            s = pen.Raw("fall.sameOrder", { first = pen.Name(deaths[1].who), rest = rest })
            s = lead ~= "" and (lead .. W.Small(s)) or s
        else
            s = lead .. (foes and pen.Raw("fall.first", { who = pen.Name(deaths[1].who), foes = foes })
                or pen.Raw("fall.firstPlain", { who = pen.Name(deaths[1].who) }))
            if k - 1 >= 2 then s = s .. pen.Raw("fall.then", { who = pen.Name(deaths[2].who) }) end
            s = s .. Rest() .. "."
            -- (1.3, pass 2b) all of them in the chain and nobody left: one sentence
            if v2 and k - 1 == #deaths and #standing == 0 and #P.list > 1 then
                local s2 = Stitch.AllInto(w, s)
                if s2 then s, allJoined = s2, true end
            end
            -- (pass 2c) the fight's foe, and the foe the reader's own recap named:
            -- the book's few lord and kind lines, the rest stitched on (Falls.Group)
            if v2 then
                grouped = Falls.Group(w, grp, deaths, { foes = foes, whole = whole and #P.list > 1,
                    plainChain = W.Cap(Tale.Unmark(s)) })
                if grouped and lead ~= "" then grouped.s1 = lead .. W.Small(grouped.s1) end
            end
        end
        if grouped then
            local s1 = grouped.s1
            if grouped.alt1 then s1 = s1 .. "\20" .. grouped.alt1 .. "\20" end
            w.Put(s1)
            fallAt = #para.s
            if grouped.s2 then
                local s2 = grouped.s2
                if grouped.alt2 then s2 = s2 .. "\20" .. grouped.alt2 .. "\20" end
                w.Put(s2, FOLLOWS)
            end
            allJoined = grouped.whole or nil
        else
            w.Put(s)
        end
        fallAt = fallAt or #para.s
        w.NoIntro()
        -- (1.3) who it began with, when they stood in front or kept them up
        local began = v2 and not allAgain and not repeated and Falls.Began(w, grp)
        if began then w.Put(began, FOLLOWS) end
        local anchor = w.NewAnchor()
        w.lastFallAnchor = anchor
        w.Tag(toLord, anchor, (allAgain and allAgain.anchor) or (repeated and sameAnchor) or nil)
        multiAnchor = anchor
        w.lastWhole = (whole and grp.wipe) and { foes = foes or "", anchor = anchor } or nil
        -- (1.2) the ones who held on longer: where none was left standing,
        -- two are named in all and the others follow together
        local named = allAgain and 2 or math.min(k - 1, 2)
        local spreadAll = #standing == 0 and #P.list > 1 and #deaths >= 3
        -- (1.2, B3: "held on" is for one who did not fall; these did, a little after the others,
        -- so the first two named are told by name and any more together, never a third name)
        for j = k, #deaths do
            if named >= 2 then
                local more = #deaths - j + 1
                local cascade = v2 and (more >= 2 or spreadAll) and Falls.After(w, "cascade")
                w.Put(cascade or pen.Raw((more >= 2 or spreadAll) and "fall.restFollowed" or "fall.followedOne"), FOLLOWS)
                w.NoIntro()
                break
            end
            w.Put(pen.Raw("fall.followed", { who = pen.Name(deaths[j].who) }), FOLLOWS)
            w.NoIntro()
            named = named + 1
        end
    end
    w.lastFall = { foes = foes or "", who = P.Full(deaths[#deaths].who), t = grp.to or grp.from,
        anchor = multiAnchor or (#deaths == 1 and w.fellBefore[P.Full(deaths[1].who)].anchor) or nil }
    -- someone's first fall of the run, when it fits who they are
    local first = P.Full(deaths[1].who)
    if not st.fell[first] and not grp.wipe then
        local beat = People.Beat(pen, first, "firstfall", v2 and not hasFight or nil)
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
    if allJoined then
        if toLord then
            -- (the one fall beat a lord holds on Page 1: the sentence that now says none stood)
            para.s[fallAt] = Tale.Tag(para.s[fallAt], toLord)
        end
    elseif #standing == 0 and #P.list > 1 and #deaths > 1 and not allAgain then
        w.Put((v2 and Falls.After(w, "all")) or pen.Raw("fall.nobody"), FOLLOWS)
        -- (the one fall beat a lord holds on Page 1 is the whole of it: who went down and that none stood)
        if toLord then w.Tag(toLord) end
    elseif won and #deaths >= 2 and #standing >= 1 and #standing <= 2 then
        local names = {}
        for _, n in ipairs(standing) do names[#names + 1] = pen.Name(n) end
        w.Put(pen.Raw(#standing == 1 and "fall.alone" or "fall.finished", { who = W.List(names) }))
    end
    if grp.fight and C.longest == grp.fight.e and C.fights >= 4 then w.Put(pen.Raw("fall.longest"), FOLLOWS) end
    -- (1.3, pass 2b) the pause asked for, and the fall that came first: "It never came: ..."
    local never = v2 and lwHere and lead == "" and fallAt and Stitch.Never(w, lw, deaths[1] and deaths[1].t)
    local at = never and (causeAt or fallAt)
    if at and para.s[at] then para.s[at] = Stitch.Led(para.s[at], never) end
    end
    if grp.fight then w.fightMark = math.max(w.fightMark, grp.fight.to)
    -- (12 Dec) a fall in a lord's fight is told: the fights before that
    -- fight are behind the story now, so its kill gets no "A few fights
    -- later" lead for them
    -- (12 Dec, item 170: the lord's own engage read from the log, not the
    -- last one walked: a line said just before the pull walks the fall
    -- ahead of its engage)
    else
        local eng
        for _, e in ipairs(w.events) do
            local t = tonumber(e.t)
            if t and t > grp.from then break end
            if e.kind == "engage" and t then eng = t end
            if e.kind == "bosskill" and eng and t then eng = nil end
        end
        eng = eng or (w.engageT and w.engageT <= grp.from and w.engageT) or nil
        if eng then w.fightMark = math.max(w.fightMark, eng) end
    end
    -- the talk about it: what was said while it fell apart, then (1.2) the
    -- way back, where the talk on it begins, then what was said after: a
    -- line about the walk has its setup
    local wb = w.plan and w.plan.wayBack
    local wbLine = wb and wb.grp == grp and not st.wbTold and Shared.WayBackLine(w, wb) or nil
    local during, later = {}, {}
    for _, u in ipairs(talk) do
        if wbLine and (u.t or 0) > (grp.to or grp.from) + 5 then later[#later + 1] = u else during[#during + 1] = u end
    end
    if #talk > 0 and #para.s >= 3 then
        local wipe, who = para.wipe, para.fallOf
        para = w.Open("fall", grp.to)
        para.wipe, para.fallOf, para.second = wipe, who, true
        para.rank = wipe and 3 or 2
        Weigh(para, moment)
    end
    local saidAt = {}
    local function TellAll(list)
        for _, u in ipairs(list) do
            local from, to = TellOne(u)
            if from and pen.said then
                for i = from, to do
                    if para.s[i] and para.s[i]:lower():find(tostring(pen.said):lower(), 1, true) then saidAt[u] = { para = para, i = i } break end
                end
            end
        end
    end
    TellAll(during)
    local wbAnchor
    if wbLine then
        st.wbTold = true
        w.Put(wbLine, MINOR)
        para.last = math.max(para.last, wb.t)
        wbAnchor = w.NewAnchor()
        w.Tag(nil, wbAnchor)
    end
    -- (1.2, W3: the line of the walk back worth keeping is the scene's
    -- kept quote on Page 1, and the way back its setup: Scenes.Settle)
    local pairU
    if wbAnchor then
        local best
        for _, u in ipairs(later) do
            local words = select(2, tostring(u.text or ""):gsub("%S+", ""))
            if (u.t or 0) <= wb.t and words > ns.narratorScenes.BARE
                and not ns.narratorScenes.Shorthand("\"" .. tostring(u.text or "") .. "\"") then
                local n = Talk.Spark(u)
                if n >= ns.narratorScenes.TOLD and (not best or n > best) then pairU, best = u, n end
            end
        end
    end
    TellAll(later)
    -- (the line and the one it answers are one piece: the need goes on
    -- the first of them, so Page 1 keeps the setup with both)
    local setup = pairU and ((pairU.qaQ and pairU.qaSetup) or pairU.qaA or pairU.replyKept or (pairU.reaction and pairU.answers)) or nil
    local at = pairU and saidAt[pairU] and ((setup and saidAt[setup] and saidAt[setup].para == saidAt[pairU].para) and saidAt[setup] or saidAt[pairU])
    if at and at.para == para then
        para.s[at.i] = Tale.Tag(para.s[at.i], nil, nil, wbAnchor)
        pairU.runbackPin = true
        if at ~= saidAt[pairU] then setup.runbackPin = true end
    end
    local n = 0
    for _ in pairs(owned) do n = n + 1 end
    if n >= 2 then w.Put(pen.Raw("fall.blame", { n = W.Number(n) }), FOLLOWS) end
    -- (a lord that is a wall says how often it threw them back: no "first wipe" besides)
    if grp.wipe and not folded and not (wallFoe and w.plan and w.plan.walls and w.plan.walls[wallFoe]) then
        local nth = 0
        for i, wp in ipairs(H.wipes) do if wp == grp.wipe then nth = i end end
        w.Put(#H.wipes == 1 and pen.Raw("fall.onlyWipe") or pen.Raw("fall.nthWipe", { nth = W.Nth(nth) }), FOLLOWS)
    end
end
