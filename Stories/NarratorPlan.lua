-- Retold - NarratorPlan.lua (1.0.4, writer overhaul phase 3)
-- The built-in writer plans a story before it words one. From the
-- reading of NarratorMoments.lua (what happened, read.combats, what
-- friends said to each other, read.exchanges) this makes the Story
-- Blueprint of a run, data only:
--  * archetype: the spine of the run. clean_sweep (a dungeon or raid
--    with no wipe), gritty_comeback (a wipe or a boss that reset, and
--    boss kills after it), unfinished_delve (it ended on a defeat, or no
--    lord of the place fell), social_or_errand_road (the open world;
--    plan.lean says whether talk, errands or the road itself led);
--  * moments: every boss, fall, reset, close save and exchange with its
--    dramatic weight (Plan.WEIGHT: a wipe over a close call over the
--    last lord over a long or repeated fight over talk that mattered
--    over a routine boss or errand);
--  * spotlight and montage: the two or three heaviest moments are told
--    in full (mode "spotlight"; a moment inside another one's time joins
--    it, mode "with"); routine bosses in a row are one montage group,
--    told in one sentence;
--  * acts: where the chapters turn (the gathering, the way in, the
--    setback or the shift, the climax), each with what its title is
--    made of; the open road keeps its chapters by place;
--  * budget: how long Page 1 of the short tale may be (words, scenes);
--  * meanwhile: the spells a friend spent away from the party that are
--    worth a short passage (NarratorMeanwhile.lua chooses; they are no
--    moments and carry no weight).
-- Nothing here is random: the plan is seeded by the Run ID (two moments
-- of the same weight are ranked by the seed, then by time), so a run
-- always gets the same plan. It reads the run only, writes no sentence
-- and stores nothing; NarratorTale.lua walks the plan, NarratorRealize*.lua word
-- it, NarratorChapters.lua cuts by its acts, NarratorScenes.lua lays out
-- Page 1 from it.
local _, ns = ...

local Plan = {}
ns.narratorPlan = Plan

Plan.WEIGHT = {
    wipe = 100,
    closeCall = 78,     -- a fall of two or more that the rest saw through, a boss that reset when nearly beaten
    save = 72,          -- pulled back from the very edge
    finalBoss = 70,     -- the last lord of the place (or the last boss of the run)
    tries = 62,         -- a boss that took more than one attempt
    longest = 56,       -- the longest of the great fights
    dispute = 55, friction = 52, laugh = 44, rp = 46, chant = 44,
    fall = 38,          -- one of them down
    counsel = 34, cheer = 30,
    boss = 20, roadfight = 18, errand = 10,
}
Plan.SPOT_MIN = 40          -- a lighter moment is never a spotlight
Plan.JOIN_REACH = 150       -- seconds: a moment this close to a spotlight is part of it
Plan.FULL_KILLS = 4         -- a dungeon with this many lords down gets the long Page 1
Plan.AFTERMATH = 120        -- seconds after a boss fell that still belong to its act
-- (phase 4) talk told in one plain sentence: how much each kind is worth
Plan.ASIDE = { afterWipe = 40, panic = 35, route_debate = 30, strategy = 30, celebration = 25, lore_rp = 20, banter = 15 }
Plan.ASIDES = 2
Plan.ASIDE_SURE = 0.75      -- how sure the reading of the talk must be (banter, read at 0.65, never is)
Plan.MONTAGE_GAP = 600      -- seconds between two routine bosses of one montage
Plan.LONG_ROADFIGHT = 30    -- seconds: a road fight this long may be "the longest fight of the road"
Plan.BUDGET = {
    full = { min = 280, max = 380, scenesMin = 3, scenesMax = 4, spots = 3 },
    short = { min = 160, max = 240, scenesMin = 2, scenesMax = 3, spots = 2 },
}
-- things the recorder "used" in a fight that are no part of fighting it
Plan.NOT_A_MOVE = { ["opening"] = true, ["fishing"] = true, ["mining"] = true, ["skinning"] = true, ["herb gathering"] = true,
    ["herbalism"] = true, ["disenchant"] = true, ["pick lock"] = true, ["first aid"] = true, ["no text"] = true }

local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Norm(x) return (tostring(x or ""):lower():gsub("%s+%-%s+.*$", ""):gsub("^the%s+", "")) end
Plan.Norm = Norm

-- (nor what is put on before a fight or called to one's side: an
-- armor, a blessing, a summoned pet, conjured bread are no part of how
-- the fight was fought)
Plan.NOT_A_BLOW = { "^opening", "^blink$", " armor$", " intellect$", " brilliance$", "^conjure ", "^summon ", "^call ", "^create ", "^aspect of ",
    "^blessing of ", "^greater blessing of ", "^mark of the wild", "^gift of the wild", "^power word: fortitude", "^prayer of ",
    " aura$", "^ritual of ", "^find ", "^track ", "^sense ", "^detect ", "^teleport", "^portal", "^hearthstone", "^dampen magic",
    "^amplify magic", "^inner fire", "^demon skin", "^thorns$", "^revive pet", "^mend pet", "^feed pet", "^dismiss pet", " bandage$",
    "^food$", "^drink$" }

-- the recorder's own moves worth a word: no chest opened, no herb picked
function Plan.Moves(list, most)
    local out = {}
    for _, m in ipairs(list or {}) do
        local low = tostring(m):lower()
        local blow = not Plan.NOT_A_MOVE[low]
        for _, pat in ipairs(Plan.NOT_A_BLOW) do
            if blow and low:find(pat) then blow = false end
        end
        if blow and #out < (most or 2) then out[#out + 1] = m end
    end
    return out
end

-- =========================================================
-- The spine
-- =========================================================
local function Archetype(read, kills, setbacks)
    if read.world then return "social_or_errand_road" end
    local lastKill = -1
    for _, k in ipairs(kills) do lastKill = math.max(lastKill, tonumber(k.t) or 0) end
    -- it ended on a defeat: a wipe, a reset or a boss met and never
    -- beaten after the last one that fell
    local defeat
    for _, e in ipairs(read.events) do
        if e.t > lastKill and (e.kind == "wipe" or e.kind == "reset" or e.kind == "engage") then defeat = defeat or e end
    end
    if #kills == 0 or defeat then return "unfinished_delve" end
    if setbacks > 0 then return "gritty_comeback" end
    return "clean_sweep"
end

-- the open road: did talk, errands or the road itself lead?
local function Lean(read, plan)
    local talk, errands = 0, #(plan.errands or {})
    for _, ex in ipairs(read.exchanges or {}) do
        if not ex.thin and #ex.speakers >= 2 then talk = talk + 2 end
    end
    for _, u in ipairs(read.utts or {}) do
        if u.picked and u.picked ~= "farewell" then talk = talk + 1 end
    end
    if talk >= 4 and talk >= errands * 2 then return "social" end
    if errands >= 2 then return "errand" end
    return "road"
end

-- the last lord of the place when it fell, else the last boss of the run
local function Climax(read, kills)
    local lord = ns.LastLord and ns.LastLord(read.place)
    local last
    for _, k in ipairs(kills) do
        if lord and tostring(k.foe):lower() == lord then return k, true end
        if not last or k.t > last.t then last = k end
    end
    return last, false
end

-- what an exchange weighs, and why (nil: it is no moment of its own)
function Plan.ExchangeWeight(ex, world)
    local WT = Plan.WEIGHT
    if ex.thin then return nil end
    local w, why
    if ex.friction then w, why = (ex.intent == "dispute") and WT.dispute or WT.friction, "friction"
    elseif ex.intent == "lore_rp" then
        if ex.bestQuote and ex.bestQuote.kind == "chant" then w, why = WT.chant, "chant" else w, why = WT.rp, "rp" end
    elseif ex.intent == "celebration" then w, why = WT.cheer, "cheer"
    elseif (ex.intent == "route_debate" or ex.intent == "strategy") and (ex.confidence or 0) >= 0.7
        and (#ex.speakers >= 3 or #ex.utts >= 8) then w, why = WT.counsel, "counsel"
    elseif ex.intent == "banter" then
        for _, u in ipairs(ex.utts) do if u.landed then w, why = WT.laugh, "laugh" end end
    end
    -- on the open road what friends said to each other weighs more
    if w and world and (why == "rp" or why == "laugh" or why == "friction" or why == "chant") then w = w + 10 end
    return w, why
end

-- =========================================================
-- The moments, each with its weight
-- =========================================================
local function Moments(read, plan)
    local WT = Plan.WEIGHT
    local H, C = read.happened, read.counts
    local list = {}
    local function Add(kind, from, t, weight, ref, why)
        local m = { kind = kind, from = tonumber(from) or 0, t = tonumber(t) or 0, weight = weight, ref = ref, why = why,
            mode = "normal", with = {}, seq = #list + 1 }
        list[#list + 1] = m
        plan.of[ref] = m
        return m
    end
    for _, grp in ipairs(H.groups or {}) do
        local w, why = WT.fall, "fall"
        if grp.wipe then w, why = WT.wipe, "wipe"
        elseif #grp.deaths >= 2 then w, why = WT.closeCall, "closeCall" end
        local m = Add("fall", grp.from, grp.to, w, grp, why)
        -- (the talk about a fall is part of it)
        local last = grp.to
        for _, u in ipairs(grp.after or {}) do last = math.max(last, tonumber(u.tEnd or u.t) or last) end
        m.tail = last
    end
    for _, e in ipairs(H.kills or {}) do
        local c = e.combat or {}
        local tries = math.max(tonumber(e.attempt) or 1, 1 + (c.wipes or 0) + (c.resets or 0))
        local w, why = WT.boss, "boss"
        if (C.slowest == e or (e.dur or 0) >= 150) then w, why = WT.longest, "longest" end
        if tries > 1 then w, why = WT.tries, "tries" end
        if e == plan.climaxKill then
            w, why = WT.finalBoss + (tries > 1 and 8 or 0), "finalBoss"
        end
        if #(c.fell or {}) > 0 then w = w + 6 end
        local m = Add("boss", e.from or e.t, e.t, w, e, why)
        m.tries = tries
    end
    local saved
    for _, e in ipairs(read.events) do
        if e.kind == "reset" then
            local close = (tonumber(e.pct) or 100) <= 15
            Add("reset", e.t, e.t, close and WT.closeCall - 4 or WT.tries - 4, e, close and "closeCall" or "reset")
        elseif e.kind == "saved" and e.who and e.by and e.spell and tonumber(e.pct) and (not saved or e.pct < saved.pct) then
            saved = e
        end
    end
    if saved and saved.pct <= 10 then Add("save", saved.t, saved.t, WT.save, saved, "closeCall") end
    for _, ex in ipairs(read.exchanges or {}) do
        local w, why = Plan.ExchangeWeight(ex, read.world)
        if w then Add("exchange", ex.t, ex.tEnd or ex.t, w, ex, why) end
    end
    table.sort(list, function(a, b) if a.from ~= b.from then return a.from < b.from end return a.seq < b.seq end)
    return list
end

-- The heaviest moments are told in full; one that falls inside another's
-- time is told with it
local function Spotlights(plan, most)
    local cands = {}
    for _, m in ipairs(plan.moments) do
        if m.weight >= Plan.SPOT_MIN then cands[#cands + 1] = m end
    end
    -- (the same weight: the run's seed says which comes first, so two
    -- runs do not always favour the earlier moment; one run always
    -- ranks them the same way)
    local seed = tonumber(plan.seed) or 0
    local function Tie(m) return (seed % 9973 + m.seq * 7919) % 104729 end
    table.sort(cands, function(a, b)
        if a.weight ~= b.weight then return a.weight > b.weight end
        if Tie(a) ~= Tie(b) then return Tie(a) < Tie(b) end
        return a.seq < b.seq
    end)
    local spots = {}
    local function Take(m)
        m.mode = "spotlight"
        spots[#spots + 1] = m
    end
    local function Host(m)
        for _, s in ipairs(spots) do
            local from, to = s.from - Plan.JOIN_REACH, (s.tail or s.t) + Plan.JOIN_REACH
            if s ~= m and m.t >= from and m.from <= to then return s end
        end
    end
    if plan.climax then Take(plan.climax) end
    if plan.lastStand then Take(plan.lastStand) end
    for _, m in ipairs(cands) do
        if m.mode ~= "spotlight" then
            local host = Host(m)
            if host then
                m.mode, m.host = "with", host
                host.with[#host.with + 1] = m
            elseif #spots < most then
                Take(m)
            end
        end
    end
    table.sort(spots, function(a, b) if a.from ~= b.from then return a.from < b.from end return a.seq < b.seq end)
    return spots
end

-- =========================================================
-- The acts of a delve: where its chapters turn
-- =========================================================
local function TitleOf(m, place)
    if not m then return place and { place = place } or nil end
    if m.kind == "boss" or m.kind == "reset" then return { boss = m.ref.foe } end
    if m.kind == "fall" then
        if m.why == "wipe" then return { key = "chapter.wipe" } end
        return { key = "chapter.fall", who = First(m.ref.deaths[1].who) }
    end
    if m.kind == "exchange" and m.why == "friction" then return { key = "act.words" } end
    return place and { place = place } or nil
end

local function Acts(read, plan)
    local H = read.happened
    local Tale = ns.narratorTale
    local here = Norm(read.place)
    local gather = Tale and Tale.Gathered and #read.people.list > 1 and Tale.Gathered(read) or nil
    local t0 = gather and gather.t or 0
    local acts = {}
    if gather then acts[#acts + 1] = { key = "gather", from = 0, title = { key = "chapter.gather" } } end
    acts[#acts + 1] = { key = "descent", from = t0, title = { key = "chapter.first" } }

    -- the rooms inside: a place named after they were in
    local rooms, inside, door = {}, false, false
    for _, e in ipairs(read.events) do
        if e.kind == "place" and Norm(e.place) == here then door = true end
    end
    for _, e in ipairs(read.events) do
        if e.kind == "place" then
            if Norm(e.place) == here then inside = true end
            rooms[#rooms + 1] = { t = e.t, place = e.place, room = (inside or not door) and Norm(e.place) ~= here and e.t > t0 }
        end
    end
    -- where the act that leads up to a moment begins: at the last room
    -- they came into before it (when not much fell in that room first),
    -- else right after the boss before it
    local function StartBefore(m)
        local from = m.from
        local floor = t0
        -- (what comes right after a boss fell, its spoils, someone
        -- raised, still belongs to the act it fell in)
        for _, k in ipairs(H.kills) do
            if k.t < from then floor = math.max(floor, math.min(k.t + Plan.AFTERMATH, from)) end
        end
        local last
        for _, r in ipairs(rooms) do if r.t <= from then last = r end end
        if last and last.room and last.t > t0 + 1 then
            local fell = 0
            for _, k in ipairs(H.kills) do if k.t > last.t and k.t < from then fell = fell + 1 end end
            if fell <= 2 then return last.t, last.place end
        end
        return floor, nil
    end

    local climax = plan.climax
    local cStart, cPlace
    if climax then cStart, cPlace = StartBefore(climax) end
    local limit = cStart or math.huge
    -- the setback: the first wipe or reset before the climax's own act
    local setback
    for _, m in ipairs(plan.moments) do
        if not setback and (m.why == "wipe" or m.kind == "reset") and m.from < limit and m ~= plan.lastStand then setback = m end
    end
    if setback then
        if setback.from > t0 + 1 then
            acts[#acts + 1] = { key = "setback", from = setback.from, lead = setback,
                title = setback.kind == "reset" and { key = "act.reset" } or { key = "chapter.wipe" } }
        end
        -- they pick themselves up: from the next boss, or when the talk about it is over
        local back = (setback.tail or setback.t) + 300
        for _, k in ipairs(H.kills) do
            if k.t > setback.t then back = math.min(back, math.max(setback.t + 1, (k.from or k.t) - 1)) break end
        end
        if back < limit and back < (tonumber(read.duration) or math.huge) then
            local lead
            for _, m in ipairs(plan.spots) do
                if m ~= climax and m ~= setback and m.from >= back and m.from < limit and (not lead or m.weight > lead.weight) then lead = m end
            end
            acts[#acts + 1] = { key = "comeback", from = back, lead = lead, title = (lead and lead.kind == "boss") and TitleOf(lead) or { key = "act.comeback" } }
        end
    else
        -- no setback: the shift is the heaviest moment that is not the climax
        local lead
        for _, m in ipairs(plan.spots) do
            if m ~= climax and m ~= plan.lastStand and m.from < limit and (not lead or m.weight > lead.weight) then lead = m end
        end
        if lead then
            local from, place = StartBefore(lead)
            if from > t0 + 60 and from < limit - 60 then
                acts[#acts + 1] = { key = "turn", from = from, place = place, lead = lead, title = TitleOf(lead, place) }
            end
        end
    end
    if climax and cStart > t0 + 1 then
        acts[#acts + 1] = { key = "climax", from = cStart, place = cPlace, lead = climax, title = TitleOf(climax) }
    elseif climax then
        acts[#acts].lead = acts[#acts].lead or climax
    end
    -- a delve that ended on a defeat: its last stand
    if plan.lastStand and plan.lastStand.from > t0 + 1 then
        acts[#acts + 1] = { key = "laststand", from = plan.lastStand.from, lead = plan.lastStand, title = { key = "act.lastStand" } }
    end
    table.sort(acts, function(a, b) return a.from < b.from end)
    -- two acts never begin together: the later one named keeps the place
    for i = #acts, 2, -1 do
        if acts[i].from - acts[i - 1].from < 1 then table.remove(acts, i - 1) end
    end
    for i, a in ipairs(acts) do a.n, a.to = i, acts[i + 1] and acts[i + 1].from or math.huge end
    return acts, gather
end

-- Routine bosses in a row, with no fall, reset or new act between them,
-- are one montage: told in one sentence when the first of them falls
local function Montage(read, plan)
    local group
    local kills = {}
    for _, k in ipairs(read.happened.kills or {}) do kills[#kills + 1] = k end
    table.sort(kills, function(a, b) return a.t < b.t end)
    -- (a boss's shout between two of them keeps its place in time: the
    -- one who shouts has not fallen yet)
    local told = {}
    local boss = read.people.boss or {}
    for _, e in ipairs(read.events) do
        if e.kind == "npc" and boss[e.who] then told[#told + 1] = e.t end
    end
    local function Broken(from, to)
        for _, m in ipairs(plan.moments) do
            if (m.kind == "fall" or m.kind == "reset") and m.t > from and m.t < to then return true end
        end
        for _, t in ipairs(told) do
            if t > from and t < to then return true end
        end
        return plan.ActAt(from) ~= plan.ActAt(to)
    end
    -- (a boss someone fell to is told on its own, with that fall)
    local bloody = {}
    for _, grp in ipairs(read.happened.groups or {}) do
        if grp.boss then bloody[grp.boss] = true end
    end
    for _, k in ipairs(kills) do
        local m = plan.of[k]
        local fell = bloody[k] or #((k.combat or {}).fell or {}) > 0
        if m and m.mode == "normal" and m.why == "boss" and not fell then
            m.mode = "montage"
            local last = group and group.kills[#group.kills]
            if not (last and k.t - last.t <= Plan.MONTAGE_GAP and not Broken(last.t, k.t)) then
                group = { kills = {} }
                plan.montages[#plan.montages + 1] = group
            end
            group.kills[#group.kills + 1] = k
            m.group, m.nth = group, #group.kills
        else
            group = nil
        end
    end
end

-- =========================================================
-- The open road: its legs. A leg is the fighting done in one place:
-- { place, t, to, fights, foes = { names, most met first }, moves,
--   flee, left, took = { quest things taken }, cc = { who, what, n },
--   longest = { { name, n } } (the foes of the road's longest fight) }
-- =========================================================
local function Legs(read)
    local Tale = ns.narratorTale
    local P = read.people
    local legs, cur = {}, nil
    -- the longest single fight of the road, against two or more at once,
    -- when nobody fell in it (a fall is told on its own)
    local longest
    local function Fell(from, to)
        for _, d in ipairs(read.happened.deaths or {}) do
            if d.t >= from - 3 and d.t <= to + 3 then return true end
        end
        return false
    end
    local function Open(place, t)
        cur = { place = place, from = t, fights = 0, tally = {}, order = {}, moveN = {}, moveOrder = {}, flee = 0, left = 0, took = {},
            ccN = {}, ccOrder = {} }
        legs[#legs + 1] = cur
    end
    Open(tostring(read.adv and read.adv.zone or ""):match(" %- (.+)$"), 0)
    for _, e in ipairs(read.events) do
        if e.kind == "place" and e.place ~= cur.place then
            Open(e.place, e.t)
        elseif e.kind == "fight" then
            local from = e.dur and (e.t - e.dur) or e.t
            -- (a fight that began before they crossed into the place is told there)
            cur.t = cur.t or math.max(from, cur.from)
            cur.to = e.t
            -- (a roll-up line counts its own fights; a single one is one)
            cur.fights = cur.fights + (e.n or 1)
            for _, f in ipairs(Tale.Foes(e.foes)) do
                if not cur.tally[f.name] then cur.tally[f.name] = 0 cur.order[#cur.order + 1] = f.name end
                cur.tally[f.name] = cur.tally[f.name] + (e.n or f.n)
            end
            for _, m in ipairs(e.moves or {}) do
                if m.who == "you" then
                    for _, mv in ipairs(Plan.Moves(m.moves, 6)) do
                        if not cur.moveN[mv] then cur.moveN[mv] = 0 cur.moveOrder[#cur.moveOrder + 1] = mv end
                        cur.moveN[mv] = cur.moveN[mv] + 1
                    end
                end
            end
            if e.dur then
                cur.flee = cur.flee + (tonumber(e.flee) or 0)
                if e.outcome == "left" then cur.left = cur.left + 1 end
                local foes, heads = Tale.Foes(e.foes), 0
                for _, f in ipairs(foes) do heads = heads + (f.n or 1) end
                if e.dur >= Plan.LONG_ROADFIGHT and heads >= 2 and e.outcome ~= "left" and (not longest or e.dur > longest.dur)
                    and not Fell(from, e.t) then
                    longest = { dur = e.dur, foes = foes, leg = cur, t = e.t }
                end
            end
        elseif e.kind == "loot" and e.questItem and e.item and cur.t then
            local name = Tale.Bare(e.item)
            local seen = false
            for _, x in ipairs(cur.took) do if x == name then seen = true end end
            if not seen and #cur.took < 2 then cur.took[#cur.took + 1] = name end
        elseif e.kind == "cc" and e.who and P.Is(e.who) and e.what and not e.mind then
            local key = e.who .. "\1" .. e.what
            if not cur.ccN[key] then cur.ccN[key] = 0 cur.ccOrder[#cur.ccOrder + 1] = { who = e.who, what = e.what, key = key } end
            cur.ccN[key] = cur.ccN[key] + 1
        end
    end
    local out = {}
    for _, leg in ipairs(legs) do
        if leg.fights > 0 and leg.t then
            table.sort(leg.order, function(a, b) if leg.tally[a] ~= leg.tally[b] then return leg.tally[a] > leg.tally[b] end return a < b end)
            table.sort(leg.moveOrder, function(a, b) if leg.moveN[a] ~= leg.moveN[b] then return leg.moveN[a] > leg.moveN[b] end return a < b end)
            leg.foes, leg.moves = {}, {}
            for i = 1, math.min(2, #leg.order) do leg.foes[i] = leg.order[i] end
            for i = 1, math.min(2, #leg.moveOrder) do leg.moves[i] = leg.moveOrder[i] end
            for _, c in ipairs(leg.ccOrder) do
                if leg.ccN[c.key] >= 3 and (not leg.cc or leg.ccN[c.key] > leg.cc.n) then leg.cc = { who = c.who, what = c.what, n = leg.ccN[c.key] } end
            end
            if longest and longest.leg == leg then leg.longest = longest.foes end
            out[#out + 1] = leg
        end
    end
    return out
end

-- =========================================================
-- Plan.Build(read, seed) -> the Story Blueprint (seed: of the Run ID)
-- =========================================================
function Plan.Build(read, seed)
    local H = read.happened
    local plan = { seed = tonumber(seed) or 0, of = {}, montages = {}, counsel = {}, cheer = {}, beats = {}, uttSpot = {} }
    local kills = H.kills or {}
    local resets = 0
    for _, e in ipairs(read.events) do if e.kind == "reset" then resets = resets + 1 end end
    plan.archetype = Archetype(read, kills, #(H.wipes or {}) + resets)
    plan.world = read.world and true or false
    plan.full = not read.world and #kills >= Plan.FULL_KILLS
    plan.budget = plan.full and Plan.BUDGET.full or Plan.BUDGET.short

    -- (the errands are read once, here; the walk tells them)
    plan.errands, plan.quests = ns.narratorErrands.Read(read.events, read.people)

    local finished = plan.archetype ~= "unfinished_delve"
    if not read.world and finished then plan.climaxKill, plan.lastLord = Climax(read, kills) end
    plan.moments = Moments(read, plan)
    plan.climax = plan.climaxKill and plan.of[plan.climaxKill] or nil
    -- a delve that ended on a defeat has no victory to end on: its last
    -- stand is the wipe or the reset it ended with
    if not finished then
        local lastKill = -1
        for _, k in ipairs(kills) do lastKill = math.max(lastKill, k.t) end
        for _, m in ipairs(plan.moments) do
            if m.t > lastKill and (m.why == "wipe" or m.kind == "reset") then plan.lastStand = m end
        end
        if plan.lastStand then plan.lastStand.weight = math.max(plan.lastStand.weight, Plan.WEIGHT.wipe) end
        -- (the foe that still stood when they left)
        for _, e in ipairs(read.events) do
            if e.t > lastKill and (e.kind == "engage" or e.kind == "reset") and e.foe then plan.unbeaten = e.foe end
        end
    end
    plan.spots = Spotlights(plan, plan.budget.spots)

    if read.world then
        plan.acts = {}
        plan.lean = Lean(read, plan)
        plan.legs = Legs(read)
    else
        plan.acts, plan.gather = Acts(read, plan)
    end
    function plan.ActAt(t)
        local at
        for _, a in ipairs(plan.acts) do if (tonumber(t) or 0) >= a.from then at = a end end
        return at
    end
    Montage(read, plan)
    -- what a friend did while away from the party, when it is worth a
    -- passage (it is no moment of the plan: no weight, no spotlight)
    plan.meanwhile = ns.narratorMeanwhile and ns.narratorMeanwhile.Choose(read, plan) or {}
    plan.apart = read.apart

    -- what friends said to each other, where the tale has room for it:
    --  * hard words between two of them are a beat of their own, unless
    --    the lines themselves are already told (plan.beats);
    --  * talk before a spotlight boss and cheering after it are part of
    --    that boss (plan.counsel[kill], plan.cheer[kill]).
    for _, m in ipairs(plan.moments) do
        if m.kind == "exchange" then
            local ex, picked = m.ref, false
            for _, u in ipairs(ex.utts) do
                if u.picked and u.picked ~= "farewell" then picked = true end
                if m.mode == "spotlight" or m.mode == "with" then plan.uttSpot[u] = m end
            end
            if m.why == "friction" and not picked and #plan.beats < 2 then
                plan.beats[#plan.beats + 1] = m
            elseif (m.why == "counsel" or m.why == "cheer") and not picked then
                for _, s in ipairs(plan.spots) do
                    if s.kind == "boss" then
                        if m.why == "counsel" and m.t <= s.from and s.from - m.t <= 180 then plan.counsel[s.ref] = plan.counsel[s.ref] or ex end
                        if m.why == "cheer" and m.from >= s.t and m.from - s.t <= 120 then plan.cheer[s.ref] = plan.cheer[s.ref] or ex end
                    end
                end
            end
        end
    end
    -- (phase 4) other talk worth one plain sentence, where none of its
    -- lines is told and it is no beat above: two at most, never two of
    -- one kind (worded from Banks/Bank_Exchanges.lua by its intent)
    local taken = {}
    for _, m in ipairs(plan.beats) do taken[m.ref] = true end
    for _, ex in pairs(plan.counsel) do taken[ex] = true end
    for _, ex in pairs(plan.cheer) do taken[ex] = true end
    local cands = {}
    for i, ex in ipairs(read.exchanges or {}) do
        local base = Plan.ASIDE[ex.intent or ""]
        local tr = ex.trigger
        local afterWipe = tr and tr.kind == "wipe" and (tr.dt or 0) <= 45
        if ex.intent == "discussion" then base = afterWipe and Plan.ASIDE.afterWipe or nil
        elseif base and ex.intent == "strategy" and afterWipe then base = Plan.ASIDE.afterWipe end
        local picked = false
        for _, u in ipairs(ex.utts) do if u.picked and u.picked ~= "farewell" then picked = true end end
        -- (most of its lines must be of that kind: a long talk about many
        -- things is no one kind of talk)
        local of = ex.linesOf and ex.linesOf[ex.intent] or 0
        local sure = ex.intent == "discussion" or ((ex.confidence or 0) >= Plan.ASIDE_SURE and of * 2 >= #ex.utts)
        if base and sure and not ex.thin and not ex.friction and not taken[ex] and not picked and #(ex.speakers or {}) >= 2 and #ex.utts >= 3 then
            cands[#cands + 1] = { ex = ex, score = base + math.floor((ex.confidence or 0) * 10), seq = i }
        end
    end
    table.sort(cands, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.seq < b.seq end)
    plan.asides = {}
    local kinds = {}
    for _, c in ipairs(cands) do
        if #plan.asides < Plan.ASIDES and not kinds[c.ex.intent] then
            kinds[c.ex.intent] = true
            plan.asides[#plan.asides + 1] = c.ex
        end
    end
    return plan
end

-- A plan in a few plain lines, for the evaluation tool and the tests
function Plan.Describe(plan)
    local out = { "archetype=" .. tostring(plan.archetype) .. (plan.lean and (" lean=" .. plan.lean) or "") .. " full=" .. tostring(plan.full) }
    for _, m in ipairs(plan.moments) do
        local what = (m.kind == "boss" or m.kind == "reset") and tostring(m.ref.foe) or (m.kind == "exchange" and m.ref.intent) or m.why
        out[#out + 1] = string.format("moment t=%d %s/%s w=%d %s%s", m.t, m.kind, m.why, m.weight, m.mode, what and (" " .. what) or "")
    end
    for _, a in ipairs(plan.acts or {}) do
        local t = a.title or {}
        out[#out + 1] = string.format("act %s from=%d title=%s", a.key, a.from, tostring(t.boss or t.key or t.place or "-"))
    end
    for i, g in ipairs(plan.montages or {}) do
        local names = {}
        for _, k in ipairs(g.kills) do names[#names + 1] = k.foe end
        out[#out + 1] = "montage " .. i .. ": " .. table.concat(names, ", ")
    end
    for _, leg in ipairs(plan.legs or {}) do
        out[#out + 1] = string.format("leg %s fights=%d foes=%s", tostring(leg.place), leg.fights, table.concat(leg.foes, ", "))
    end
    for _, sp in ipairs(plan.apart or {}) do out[#out + 1] = ns.narratorMeanwhile.Describe(sp) end
    for i, ex in ipairs(plan.asides or {}) do
        out[#out + 1] = "aside " .. i .. ": " .. tostring(ex.intent) .. " (" .. #ex.utts .. " lines)"
    end
    return out
end
