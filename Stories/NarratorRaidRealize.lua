-- Retold - NarratorRaidRealize.lua (1.1.0, raid writer, phase 2B)
-- The raid night in words. NarratorRaidPlan.lua has planned it (its
-- shape, three or four acts, one spotlight in each, the quiet lords
-- told together, every try on one lord as one beat); this words the
-- plan, with Banks/Bank_Raid.lua, into a book and into Page 1 of the
-- short tale:
--  * the book's chapters are the plan's acts, under the acts' headings;
--    Page 1 is laid out from the same whole sentences by
--    NarratorScenes.lua, inside the plan's budget, one scene an act;
--  * a night that follows an earlier one in the same place opens on
--    what changed (NarratorRaidReturn.lua RR.Open), at the head of the
--    book and of Page 1;
--  * only the recorder and the inner circle are named. Everyone else is
--    the crowd's word (the band, the warband, the host): never a
--    stranger's name, spell or blow. A raid leader's kept call is
--    quoted with no name;
--  * no count is worded: tries are "more than once" or "again and
--    again", the crowd is its word. The counts are Page 2's ledger's
--    (TaleRaid.lua) and the footer's.
--
--   RZ.Compose(raid, plan, o)  the facts of a night (the shape of
--       RP.Facts) and its plan -> book text, spans, scenes, parts.
--       o: { seed, opening (the Return's words), date, duration, code,
--       taken (titles of other books), endHour (the hour the night
--       ended, for the one heading that names an hour) }
--   RZ.Book(adv)               a saved raid night -> what ns.BuildBook
--       returns (text, spans, nil, scenes, plan). A night on which no
--       lord was met is told here too, as a short book of its own (the
--       dungeon writer would name strangers and count falls a raid
--       does not count); only a raid from before 1.1.0 (legacyRaid) is
--       left to the dungeon writer
--  * the place is given a sentence or two of what it is like, and a
--    lord of what it is (Banks/Bank_RaidPlaces.lua, BossWords.lua): by
--    name where the addon knows it, in plain safe words where not;
--  * one exchange between friends in an act at most
--    (NarratorRaidTalk.lua): never a word of the company's.
-- Seeded by the Run ID like every book: the same night, the same words.
-- Nothing is saved here and nothing is random.
--
-- 1.2: split by job. NarratorRaidQuill.lua holds the small tools and the
-- numbers (RZ); this file words the acts (the opening to the ending);
-- NarratorRaidBook.lua holds the title, the covers and RZ.Compose, RZ.Facts,
-- RZ.EndHour and RZ.Book.
local _, ns = ...
local Tale = ns.narratorTale
local RP = ns.narratorRaidPlan
local MINOR, FILL, FOLLOWS = Tale.MINOR, Tale.FILL, Tale.FOLLOWS
local RZ = ns.narratorRaidRealize
local Q = ns.narratorRaidQuill   -- NarratorRaidQuill.lua
local Cap, Close, FriendsText, Inside, Lang, NewPara, Num, Put, Trim = Q.Cap, Q.Close, Q.FriendsText, Q.Inside, Q.Lang, Q.NewPara, Q.Num, Q.Put, Q.Trim

-- ---------------------------------------------------------------
-- The opening: the Return's words when the night follows another, else
-- the crowd before the place; then who the recorder knew among them
-- ---------------------------------------------------------------
local function Opening(q, chapter, o, friends)
    local raid, plan = q.raid, q.plan
    local para = NewPara(q, 2, 0, 0, 0)
    local returned = false
    if type(o.opening) == "table" then
        for _, part in ipairs(o.opening) do Put(para, part) returned = true end
    elseif type(o.opening) == "string" and o.opening ~= "" then
        Put(para, o.opening)
        returned = true
    end
    -- (a set made stronger or whole away from the halls: one quiet line,
    -- right after the Return's words when there are any)
    if returned and o.away then Put(para, q.Say("open.away." .. o.away, { away = true, [o.away] = true }), MINOR) end
    if not returned then
        Put(para, q.Say("open." .. tostring(plan.crowd), { open = true, [tostring(plan.crowd)] = true }))
        if o.away then Put(para, q.Say("open.away." .. o.away, { away = true, [o.away] = true }), MINOR) end
        local lords = #(raid.journal or {})
        if lords >= 2 then
            local size = lords >= RZ.MANY_LORDS and "many" or "several"
            Put(para, q.Say("open.lords." .. size, { lords = true, [size] = true }), MINOR)
        end
    end
    local company = Num(raid.companyCount, 0) > 0
    if #friends > 0 then
        local slots = q.Slots({ friends = FriendsText(q, friends) })
        Put(para, q.Say(company and "open.circle" or "open.circleOnly", { circle = true, company = company or nil, noCompany = not company or nil }, slots))
    else
        Put(para, q.Say("open.alone", { noCircle = true }))
    end
    -- who holds the front and who mends, when the inner circle has
    -- exactly one of each (the company's parts are not known by name)
    local tank, healer, tanks, healers = nil, nil, 0, 0
    for _, p in ipairs(q.P.list) do
        local role = tostring(p.role or ""):upper()
        if role == "TANK" then tank, tanks = p.name, tanks + 1 elseif role == "HEALER" then healer, healers = p.name, healers + 1 end
    end
    if tanks ~= 1 then tank = nil end
    if healers ~= 1 then healer = nil end
    local key = (tank and healer and "open.roles") or (tank and "open.tank") or (healer and "open.healer") or nil
    if key then
        Put(para, q.Say(key, { tank = tank and true or nil, healer = healer and true or nil },
            q.Slots({ tank = tank and q.pen.Name(tank), healer = healer and q.pen.Name(healer) })), FILL)
    end
    Close(chapter, para)
    -- what the place is like, and how the crowd looked going into it
    local crowd = tostring(plan.crowd or "warband")
    para = NewPara(q, 2, 0, 0, 0)
    Put(para, q.Place("arrive"))
    Put(para, q.Anywhere("arrive." .. crowd, { arrive = true, [crowd] = true }), #para.s > 0 and MINOR or nil)
    Close(chapter, para)
end

-- what a friend said, and the answer it got (one exchange an act)
local function Said(q, para, c)
    if not c or c.told then return end
    c.told = true
    local key = (c.near == "wipe" and "afterWipe") or (c.near and c.boss and c.boss.killed and "afterKill") or nil
    local facts = { talk = true }
    if key then facts[key] = true end
    Put(para, q.Say(key and ("talk." .. key) or "talk.one", facts, q.Slots({ who = q.pen.Name(c.who), quote = c.quote })))
    if c.quote2 then
        Put(para, q.Say("talk.answer", { talk = true, answer = true }, q.Slots({ other = q.pen.Name(c.who2), reply = c.quote2 })), FOLLOWS)
    end
    para.soul = true
end

-- what a lord is: its look where BossWords.lua knows it, else a plain
-- line any lord may have
local function Look(q, para, b, mark)
    local look = type(b.name) == "string" and ns.BossWords and ns.BossWords(b.name) or nil
    if look then
        q.looked[b.name:lower()] = true
        Put(para, q.Anywhere("lord.look", { lord = true, look = true }, q.LordSlots(b, { look = look })), mark)
    elseif not (type(b.name) == "string" and b.name ~= "") then
        -- (1.4) no saved name: a line with no lord in it
        Put(para, q.Anywhere("lord.nameless", { lord = true, nameless = true }, q.LordSlots(b)), mark)
    else Put(para, q.Anywhere("lord.plain", { lord = true }, q.LordSlots(b)), mark) end
end
-- (1.3, R-5) a lord whose look BossWords.lua knows is given it once in a
-- book, the first time it has a paragraph of its own (never in a
-- montage); a lord with no row is only named
local function LookOnce(q, para, b)
    if type(b.name) ~= "string" or b.name == "" or q.looked[b.name:lower()] then return end
    if not (ns.BossWords and ns.BossWords(b.name)) then return end
    Look(q, para, b, MINOR)
end

-- ---------------------------------------------------------------
-- One lord's paragraph: how it turned them back, what it cost, which
-- friends fell or held, and how it ended
-- ---------------------------------------------------------------
local function WipeKey(b)
    if b.wipes >= RP.WALL then return "wall" end
    if b.wipes >= 2 then return "some" end
    if b.wipes == 1 then return "once" end
end

-- how the lord turned them back (never a count)
local function Tries(q, para, b)
    local key = WipeKey(b)
    -- (12 Dec: the tries a lord cost are on Page 1, the wall told whole)
    local keep = Tale.KEEP
    if key == "once" then
        Put(para, q.Say(b.killed and "tries.once" or "tries.onceStands", { wipes = true, once = true, killed = b.killed or nil }, q.LordSlots(b)), nil, keep, true)
    elseif key then
        Put(para, q.Say("tries." .. key, { wipes = true, [key] = true }, q.LordSlots(b)), nil, keep, true)
        if key == "wall" then Put(para, q.Say("tries.wall.on", { wipes = true, wall = true }), MINOR, keep, true) end
    end
    return key
end

-- the last lord of the place: the plan's own, or the last of its list
local function LastLord(b, total)
    return b.final or (Num(b.order, 0) > 0 and b.order == total and total > 1) or false
end

-- (1.3, switch on) a friend's fall told by what the night saved of that
-- fight, in this order: the lord's own lines (the first name only; the
-- others in a plain line), else the situation (last, many, kill, wall,
-- one), else nil (the plain inner.fall). Never a kind guessed from the
-- lord's name (13 Dec: "Golemagg" holds "golem").
local function FallV2(q, para, b, heavy, mark, total)
    local names = q.Names(b.innerFalls)
    local Falls = ns.narratorFalls
    local own = type(b.name) == "string" and b.name ~= "" and Falls and Falls.Lord and Falls.Lord(b.name)
    if type(own) == "table" and type(own.fall) == "table" then
        local s = q.LordFall(b, own.fall, names[1])
        if s then
            Put(para, s, mark, Tale.KEEPFALL, true)
            if #names > 1 then
                local rest = {}
                for i = 2, #names do rest[#rest + 1] = names[i] end
                Put(para, q.SayFall("inner.fall", { fall = true, who = true }, q.LordSlots(b, { who = q.W.List(rest) })), MINOR, Tale.KEEPFALL, true)
            end
            return true
        end
    end
    local sit
    if LastLord(b, total) then sit = "lastLord"
    elseif heavy or #names >= 3 then sit = "many"
    elseif b.killed and b.wipes == 0 then sit = "inKill"
    elseif b.wipes >= 1 and #names == 1 then sit = "afterWall"
    else sit = "one" end
    local group = ({ lastLord = "inner.fall.last", many = "inner.fall.many", inKill = "inner.fall.kill", afterWall = "inner.fall.wall", one = "inner.fall.one" })[sit]
    local s = q.SayFall(group, { fall = true, who = true, [sit] = true }, q.LordSlots(b, { who = q.W.List(names) }))
    if not s then return false end
    Put(para, s, mark, Tale.KEEPFALL, true)
    -- (#500) every inner.fall.kill line tells the lord's end: the plain
    -- kill line after it would say it twice in a row
    if sit == "inKill" then
        q.endTold = q.endTold or {}
        q.endTold[b] = true
    end
    return true
end

-- what it cost the company, and which friends fell or held
local function Cost(q, para, b, spot, total)
    local company = Num(q.raid.companyCount, 0)
    local down = Num(b.companyDeaths, 0)
    local heavy = company > 0 and down >= RZ.HEAVY_MIN and down >= company * RZ.HEAVY
    if heavy then
        Put(para, q.Say("cost.heavy", { heavy = true }), MINOR)
    elseif down > 0 and b.killed and b.wipes == 0 then
        Put(para, q.Say("cost.few", { few = true }), MINOR)
    end
    local mine = spot and spot.boss == b
    if #b.innerFalls > 0 then
        local mark = not (mine and spot.kind == "innerFall") and MINOR or nil
        if not (q.v2 and FallV2(q, para, b, heavy, mark, Num(total, 0))) then
            Put(para, q.Say("inner.fall", { fall = true, who = true }, q.LordSlots(b, { who = q.W.List(q.Names(b.innerFalls)) })),
                mark, Tale.KEEPFALL, true)
        end
    end
    if #b.saves > 0 then
        -- (1.3) a lord the night kept no name for: the line without "before" it
        local plain = not (type(b.name) == "string" and b.name ~= "")
        Put(para, q.Say(plain and "inner.save.plain" or "inner.save", { save = true, who = true, noName = plain or nil }, q.LordSlots(b, { who = q.W.List(q.Names(b.saves)) })),
            not (mine and spot.kind == "innerSave") and MINOR or nil, nil, true)
    end
end

-- (12 Dec) the call to go again, told with the tries it was said between
local function During(q, para, b, state)
    local c = state.callout
    if c and c.during == b then
        Put(para, q.Say("callout", { callout = true }, q.Slots({ quote = c.quote })))
        para.soul, state.callout = true, nil
    end
end

-- (1.3) every lord of the place fell this night: the game's list of the
-- place's lords, each met and killed (no list: the count the night kept)
local function AllFell(q)
    local raid = q.raid
    local met, kills = {}, 0
    for _, x in ipairs(raid.bosses or {}) do
        met[tostring(x.encId)] = x
        if x.killed then kills = kills + 1 end
    end
    local journal = raid.journal or {}
    if #journal > 0 then
        for _, j in ipairs(journal) do
            local x = met[tostring(j.encId)]
            if not (x and x.killed) then return false end
        end
        return true
    end
    local n = Num(raid.totalBosses, 0)
    return n > 0 and kills >= n
end

-- (1.3, switch on) a lord's end from the kills bank, where spot.lord,
-- spot.longest or spot.final would be said; nil when the bank gives
-- nothing (the old line stands). Never kill.grudge: a raid counts no try
-- in words. Returns the line and the group it came from.
local function KillV2(q, b, act, total)
    local dur = Num(b.dur, 0)
    local fell = Num(b.companyDeaths, 0) > 0 or #b.innerFalls > 0
    local f = { kill = true }
    if dur > 0 and dur < RZ.QUICK and not fell then f.swift = true end
    if dur >= RZ.LONG then f.long = true end
    if fell then f.costly, f.swift = true, nil end
    local prev
    for i, x in ipairs(act and act.bosses or {}) do
        if x == b then prev = act.bosses[i - 1] break end
    end
    if prev and prev.killed and Num(prev.wipes, 0) == 0 then f.another = true end
    if LastLord(b, total) then f.last = true end
    local g = ns.BankBest("kills", "kill", f)
    if not g or g == "kill.grudge" then return nil end
    local lines = AllFell(q) and ns.BankLines("kills", g, f) or ns.BankFree("kills", g, f, "theirs")
    if not lines then return nil end
    local s = q.Kill(g, lines, q.Slots({ foe = q.Lord(b) }))
    return s, g
end

local function Outcome(q, para, b, key, isSpot, state, act)
    local slots = q.LordSlots(b)
    local total = state.total
    local told, killGroup
    if b.firstKill then
        local after = b.wipes >= 1
        told = q.Say(after and "spot.firstKill.after" or "spot.firstKill.clean", { firstKill = true, after = after or nil, clean = not after or nil }, slots)
    elseif b.killed and b.wipes >= RP.WALL then
        told = q.Say("spot.wallBreak", { wallBreak = true }, slots)
    elseif not b.killed and b.wipes >= RP.WALL then
        told = q.Say("spot.wallStand", { wallStand = true }, slots)
    elseif b.killed and key == "once" then
        told = nil                      -- "threw them back once before giving way" has said it
    elseif b.killed and q.endTold and q.endTold[b] then
        told = nil                      -- (#500) the friend's fall has told the lord's end
    elseif b.killed then
        -- (1.4) a lord with no saved name is not told as "a lord of the place"
        if not (type(b.name) == "string" and b.name ~= "") then
            told = q.Say("spot.nameless", { nameless = true, killed = true }, slots)
        end
        -- (1.3, switch on: the kills bank, where it has a line)
        if not told and q.v2 then told, killGroup = KillV2(q, b, act, total) end
        if told then
            -- (told from the kills bank)
        elseif b.final or (Num(b.order, 0) > 0 and b.order == total and total > 1) then
            told = q.Say("spot.final", { final = true, killed = true }, slots)
        else
            -- (the longest fight of its act, when the act has others to set it against)
            local longest = #act.bosses > 1 and Num(b.dur, 0) > 0
            for _, x in ipairs(act.bosses) do
                if x ~= b and Num(x.dur, 0) >= Num(b.dur, 0) then longest = false end
            end
            told = (longest and q.Say("spot.longest", { lord = true, killed = true, longest = true }, slots))
                or q.Say("spot.lord", { lord = true, killed = true }, slots)
        end
    elseif key ~= "once" then
        told = q.Say("spot.lordStands", { lord = true, stands = true }, slots)
    end
    -- (12 Dec: the night's last lord and a lord that cost a try are told on Page 1)
    Put(para, told, nil, (b == state.finalLord or b.wipes >= 1) and Tale.KEEP or nil)
    -- the texture of the fight an act turns on: only what the night holds
    if isSpot and b.killed then
        local dur = Num(b.dur, 0)
        -- (1.3: not when the kill line has said it)
        if dur >= RZ.LONG and b.wipes == 0 then
            if killGroup ~= "kill.long" then Put(para, q.Say("fight.long", { long = true }), MINOR) end
        elseif dur > 0 and dur < RZ.QUICK then
            if killGroup ~= "kill.swift" then Put(para, q.Say("fight.quick", { quick = true, killed = true }), MINOR) end
        end
        -- (said once in a book, and not at all on a night with no fall:
        -- the ending says that of the whole night)
        if not state.clean and not state.nofall and b.wipes == 0 and Num(b.companyDeaths, 0) == 0 and #b.innerFalls == 0 then
            state.nofall = true
            Put(para, q.Say("fight.nofall", { nofall = true, killed = true }), MINOR)
        end
    end
end

-- the quiet lords of an act, in one sentence
local function Montage(q, group)
    local n = #group
    if n == 1 then return q.Say("montage.one", { montage = true, one = true }, q.LordSlots(group[1])) end
    local names, caps = {}, {}
    for i, b in ipairs(group) do
        if i > RZ.MONTAGE_NAMES and n > RZ.MONTAGE_NAMES + 1 then break end
        names[#names + 1] = q.Lord(b)
        caps[#caps + 1] = q.Lord(b, i == 1)
    end
    local many = #names < n
    local list, clist
    if many then list, clist = table.concat(names, ", "), table.concat(caps, ", ")
    else list, clist = q.W.List(names), q.W.List(caps) end
    return q.Say(many and "montage.many" or "montage.some", { montage = true, some = not many or nil, many = many or nil },
        q.Slots({ lords = list, Lords = clist }))
end

-- ---------------------------------------------------------------
-- The acts
-- ---------------------------------------------------------------
local function WingName(b, q)
    local w = b and b.wing
    if type(w) ~= "string" or w == "" or w:find("%d") then return nil end
    -- (1.3) a wing named like the place itself is no wing ("The Ashen
    -- Terrace" in Ashen Terrace): the place line names it already
    local function Key(x) return Trim(tostring(x or ""):lower():gsub("^%s*the%s+", "")) end
    if q and q.raid and type(q.raid.place) == "string" and Key(w) == Key(q.raid.place) then return nil end
    return w
end

local function Rested(raid, from, to)
    for _, br in ipairs(type(raid.breaks) == "table" and raid.breaks or {}) do
        local s = type(br) == "table" and Num(br.startT, nil)
        if s and s >= from and s <= to then return true end
    end
    return false
end

-- late joins and early leaves of the inner circle, by the act they fell in
local function Attendance(q, acts)
    local by = {}
    local names = {}
    for name in pairs(type(q.raid.innerAttendance) == "table" and q.raid.innerAttendance or {}) do
        if type(name) == "string" and q.P.by[name] and name ~= q.me then names[#names + 1] = name end
    end
    table.sort(names)
    local function ActAt(t)
        local at = acts[1]
        for _, a in ipairs(acts) do if t >= a.from then at = a end end
        return at
    end
    for _, name in ipairs(names) do
        local a = q.raid.innerAttendance[name]
        local join, leave = type(a) == "table" and Num(a.joinT, nil), type(a) == "table" and Num(a.leaveT, nil)
        if join and join > 0 and acts[1] then
            local act = ActAt(join)
            by[act] = by[act] or {}
            table.insert(by[act], { who = name, kind = "join" })
        end
        if leave and acts[1] then
            local act = ActAt(leave)
            by[act] = by[act] or {}
            table.insert(by[act], { who = name, kind = "leave" })
        end
    end
    return by
end

-- (the last act is "Before Dawn" only on a night whose last hour was
-- before dawn, RP.DAWN: no other heading names an hour)
local function ActTitle(act, used, hour)
    local all = Lang(ns.NARRATOR_BANKS.raid and ns.NARRATOR_BANKS.raid.ACTS)
    local bank = all[act.key] or {}
    local tries = {}
    local dawn = RP.DAWN or { from = 3, to = 6 }
    if act.key == "act.dawn" and hour and hour >= dawn.from and hour < dawn.to then
        for _, t in ipairs(all["act.dawn.early"] or {}) do tries[#tries + 1] = t end
    end
    tries[#tries + 1] = act.title
    for _, t in ipairs(bank) do tries[#tries + 1] = t end
    for i = 1, #tries + 1 do
        local t = tries[i]
        if t and t ~= "" and not used[t] then used[t] = true return t end
    end
    return act.title or "The Way On"
end

local function TellAct(q, act, k, state)
    local raid, plan = q.raid, q.plan
    local acts = q.acts
    local single = plan.archetype == "the_single_foe" and not act.quiet
    local spot = act.spot
    local said = state.talk[act]
    local chapter = { head = ActTitle(act, state.used, state.o.endHour), key = act.key, pri = RZ.PRI[act.key] or 2, paras = {},
        emblem = single and "boss" or RZ.EMBLEM[act.key] or "battle" }
    if k == 1 then Opening(q, chapter, state.o, state.friends) end
    if act.quiet then
        -- no lord was met: the going in, what a friend said, and no more
        local para = NewPara(q, 3, 20, act.from, act.to)
        Put(para, q.Say("none.in", { none = true }))
        for _, a in ipairs(state.attendance[act] or {}) do
            Put(para, q.Say(a.kind == "join" and "late.join" or "leave.early", { who = true, [a.kind] = true }, q.Slots({ who = q.pen.Name(a.who) })), MINOR)
        end
        Said(q, para, said)
        Close(chapter, para)
        return chapter
    end

    -- (12 Dec) a line said before the act's first lord was met (a
    -- greeting, "ready") is told before it, never after its fight
    local first = act.bosses[1]
    if said and not said.told and not said.near and first and (not said.boss or said.boss ~= first)
        and Num(said.t, 0) < Num(first.t, 0) and (k == 1 or not said.boss) then
        local para = NewPara(q, 3, 30, said.t, said.t)
        Said(q, para, said)
        Close(chapter, para)
    end
    -- how the act opens
    local lead = NewPara(q, 2, 0, act.from, act.from)
    local wing = WingName(first, q)
    if single then
        Put(lead, q.Say(k == 1 and "single.meet" or "single.again", { single = true, again = k > 1 or nil }, q.LordSlots(first)))
    elseif k == 1 then
        if wing then Put(lead, q.Say("enter.wing", { wing = true }, q.Slots({ wing = Inside(wing), Wing = Cap(wing) }))) end
    else
        local prev = acts[k - 1]
        if Rested(raid, prev.to, act.from) then Put(lead, q.Say("rest", { rest = true })) end
        local before = WingName(prev.bosses[#prev.bosses], q)
        if wing and wing ~= before then
            Put(lead, q.Say("next.wing", { wing = true, later = true }, q.Slots({ wing = Inside(wing), Wing = Cap(wing) })))
        elseif #lead.s == 0 and not state.doneSaid[k - 1] then
            Put(lead, q.Say("next.plain", { later = true }))
        end
        -- what the place was like further in; by the last of three acts
        -- or more, how far in they were
        if k == #acts and k >= 3 then Put(lead, q.Anywhere("last", { last = true }), MINOR)
        else Put(lead, q.Place("deeper") or q.Anywhere("deeper", { deeper = true }), MINOR) end
    end
    for _, a in ipairs(state.attendance[act] or {}) do
        Put(lead, q.Say(a.kind == "join" and "late.join" or "leave.early", { who = true, [a.kind] = true }, q.Slots({ who = q.pen.Name(a.who) })), MINOR)
    end

    local cur = lead
    if single then
        -- one lord, told over the acts its tries were cut into: the first
        -- meeting, the struggle, and how it ended
        local b = first
        local last = state.lastAct[b] == act
        local isSpot = spot and spot.boss == b
        if isSpot then cur.rank, cur.weight = 3, spot.weight or 20 end
        cur.t0, cur.t1 = act.from, act.to
        -- (12 Dec) the call said before the lord's fight is told before it
        if k == 1 and state.callout and state.callout.before == b then
            Put(cur, q.Say("callout", { callout = true }, q.Slots({ quote = state.callout.quote })))
            cur.soul, state.callout = true, nil
        end
        if k == 1 then Look(q, cur, b)
        elseif k == 2 then Put(cur, q.Place("deeper") or q.Anywhere("deeper", { deeper = true }), MINOR)
        else Put(cur, q.Anywhere("lord.only", { lord = true, only = true }, q.LordSlots(b)), MINOR) end
        if k == 1 and b.wipes >= 1 and not last then
            Put(cur, q.Say("single.first", { single = true, wipes = true }, q.LordSlots(b)))
            state.key[b] = WipeKey(b)
            if #acts == 2 then Cost(q, cur, b, spot, state.total) state.struggled[b] = true end
        elseif not last or not state.struggled[b] then
            if not state.struggled[b] then
                state.struggled[b] = true
                if not state.key[b] or b.wipes >= 2 then state.key[b] = Tries(q, cur, b) end
                if b.wipes >= 2 then Put(cur, q.Anywhere("lord.between", { lord = true, between = true }, q.LordSlots(b)), MINOR) end
                Cost(q, cur, b, spot, state.total)
                During(q, cur, b, state)
            elseif b.wipes >= RP.WALL then
                Put(cur, q.Say("single.still", { single = true, wall = true }, q.LordSlots(b)))
            end
        end
        if said and said.near == "wipe" then Said(q, cur, said) end
        if last then
            -- ("the first meeting went badly" has told a single lost try)
            Outcome(q, cur, b, (state.key[b] == "once" and #acts > 1) and "told" or state.key[b], true, state, act)
            if b.killed and b.wipes >= 1 then Put(cur, q.Anywhere("lord.fell", { lord = true, fell = true }, q.LordSlots(b)), MINOR) end
        end
        Said(q, cur, said)
        Close(chapter, cur)
    else
        -- the lords, in the order they were met: the quiet ones together
        -- where the first of them stood, each other one in a paragraph of
        -- its own (the act's opening words lead into the first of them)
        local quiet, montageDone, allFell = {}, false, true
        for _, b in ipairs(act.montage or {}) do quiet[b] = true end
        local busy = 0
        for _, b in ipairs(act.bosses) do
            if not quiet[b] then busy = busy + 1 end
            if not b.killed then allFell = false end
        end
        for _, b in ipairs(act.bosses) do
            if quiet[b] then
                if state.callout and state.callout.before == b then state.callout.before, state.callout.act = nil, act end
                if not montageDone then
                    montageDone = true
                    if cur ~= lead then Close(chapter, cur) cur = NewPara(q, 2, 5, b.t, b.tEnd or b.t) end
                    Put(cur, Montage(q, act.montage), busy > 0 and FILL or nil)
                    if #act.montage >= 2 then Put(cur, q.Anywhere("lords.passed", { passed = true }), busy > 0 and FILL or MINOR) end
                end
            else
                local isSpot = spot and spot.boss == b
                -- (12 Dec) a line said after a lord passed with no trouble and
                -- before this one ("one left") is told before this one
                local early = said and not said.told and not said.near and Num(said.t, 0) < Num(b.t, 0)
                    and (not said.boss or quiet[said.boss])
                if cur ~= lead or montageDone or early then
                    Close(chapter, cur)
                    if early then
                        local para = NewPara(q, 3, 30, said.t, said.t)
                        Said(q, para, said)
                        Close(chapter, para)
                    end
                    cur = NewPara(q, 2, 10, b.t, b.tEnd or b.t)
                end
                if isSpot then cur.rank, cur.weight = 3, spot.weight or 20 else cur.weight = 10 end
                cur.t0, cur.t1 = Num(b.t, 0), Num(b.tEnd, Num(b.t, 0))
                if state.callout and state.callout.before == b then
                    Put(cur, q.Say("callout", { callout = true }, q.Slots({ quote = state.callout.quote })))
                    cur.soul, state.callout = true, nil
                end
                if b.wipes >= 2 and montageDone then
                    Put(cur, q.Say("meet.lord", { meet = true }, q.LordSlots(b)), MINOR)
                elseif isSpot then
                    Look(q, cur, b, MINOR)
                end
                -- (1.3, R-5) its look, once a book, where BossWords.lua has a row
                LookOnce(q, cur, b)
                local key = Tries(q, cur, b)
                if b.wipes >= 2 then Put(cur, q.Anywhere("lord.between", { lord = true, between = true }, q.LordSlots(b)), MINOR) end
                Cost(q, cur, b, spot, state.total)
                During(q, cur, b, state)
                local mine = said and said.boss == b
                if mine and said.near == "wipe" then Said(q, cur, said) end
                Outcome(q, cur, b, key, isSpot, state, act)
                if isSpot and b.killed and b.wipes >= 1 then Put(cur, q.Anywhere("lord.fell", { lord = true, fell = true }, q.LordSlots(b)), MINOR) end
                if mine then Said(q, cur, said) end
            end
        end
        if allFell and k < #acts and #cur.s > 0 then
            Put(cur, q.Say("act.done", { done = true }), MINOR)
            state.doneSaid[k] = true
        end
        Close(chapter, cur)
        -- (a line said by no told lord's side stands at the act's end)
        if said and not said.told then
            local para = NewPara(q, 3, 30, said.t, said.t)
            Said(q, para, said)
            Close(chapter, para)
        end
    end

    -- what is no lord's: the call that carried, when no lord's paragraph
    -- took it, and the recorder's set (one of each in a book; the set's
    -- own telling, its interlude, belongs to the sets thread: the
    -- paragraph is marked for it)
    if state.callout and (state.callout.act == act or k == #acts) then
        local para = NewPara(q, 3, RP.WEIGHT.raidCallout, state.callout.t, state.callout.t)
        Put(para, q.Say("callout", { callout = true }, q.Slots({ quote = state.callout.quote })))
        para.soul, state.callout = true, nil
        Close(chapter, para)
    end
    local ms = state.set
    if ms and (ms.act == act or k == #acts) then
        state.set = nil
        local kind = ms.kind == "full" and "full" or "bonus"
        local para = NewPara(q, 3, RP.WEIGHT.setMilestone, ms.t, ms.t)
        Put(para, q.Say("set." .. kind, { set = true, [kind] = true }, q.Slots({ set = "the " .. Trim(ms.setName:gsub("^[Tt]he ", "")) })))
        -- (the sets thread: how long the last piece was missing, told once,
        -- on the piece that ended it; Stories/SetWords.lua)
        if kind == "full" and ms.grind and ns.SetGrindSpanWords then Put(para, ns.SetGrindSpanWords(ms.grind, ms.setName)) end
        para.interlude = true
        Close(chapter, para)
    end
    return chapter
end

-- ---------------------------------------------------------------
-- The ending: the recorder's best find, the night's shape, and whether
-- anything still stands
-- ---------------------------------------------------------------
local function Ending(q, chapter, state)
    local raid, plan = q.raid, q.plan
    local last = plan.visited[#plan.visited]
    local t = last and (last.tEnd or last.t) or 0
    local para = NewPara(q, 3, 50, t, t)
    local arch = tostring(plan.archetype)
    if state.quiet then
        Put(para, q.Say("none.end", { none = true, ["end"] = true }))
        if #state.friends > 0 and not state.left then Put(para, q.Say("end.together", { together = true }), MINOR) end
        Close(chapter, para)
        return
    end
    if arch == "the_single_foe" then
        local b = plan.visited[1]
        Put(para, q.Say(b.killed and "end.single" or "end.singleStands", { ["end"] = true, the_single_foe = true, killed = b.killed or nil }, q.LordSlots(b)))
    else
        Put(para, q.Say((plan.ending or "end.smooth"), plan.hard and { ["end"] = true, the_hard_visit = true } or { ["end"] = true, [arch] = true }))
        -- every lord open to the recorder, or some still standing (a
        -- lord not yet open is never told as left standing)
        local open, killed = 0, 0
        local met = {}
        for _, b in ipairs(raid.bosses or {}) do met[tostring(b.encId)] = b end
        for _, j in ipairs(raid.journal or {}) do
            local b = met[tostring(j.encId)]
            if b and b.killed then killed = killed + 1 open = open + 1
            elseif not j.locked then open = open + 1 end
        end
        if open > 0 and killed >= open then Put(para, q.Say("end.cleared", { cleared = true }), MINOR)
        elseif open > 0 and arch ~= "the_long_night" then Put(para, q.Say("end.more", { more = true }), MINOR) end
    end
    -- the length of the night, and the friends who saw it through
    local first = plan.visited[1]
    local secs = Num(raid.secs, (first and last) and ((last.tEnd or last.t) - first.t) or 0)
    if secs >= RZ.HOURS then Put(para, q.Say("end.hours", { hours = true }), MINOR)
    elseif secs > 0 and secs < RZ.BRIEF and arch ~= "the_short_wing" and arch ~= "the_single_foe" and not plan.wall then Put(para, q.Say("end.brief", { brief = true }), MINOR) end
    if state.clean then Put(para, q.Say("end.nofall", { nofall = true }), MINOR) end
    local spoils = ns.taleRaid and ns.taleRaid.Spoils and ns.taleRaid.Spoils(raid, plan.seed)
    local top = spoils and spoils.items[1]
    if top and top.mine and type(top.name) == "string" and top.name ~= "" and Num(top.rank, 9) <= 2 then
        Put(para, q.Say("spoils.mine", { find = true }, q.Slots({ item = Tale.Item(top.name) })), FILL)
    end
    if #state.friends > 0 and not state.left then Put(para, q.Say("end.together", { together = true }), MINOR) end
    Close(chapter, para)
end

-- shared with NarratorRaidBook.lua
ns.narratorRaidTell = { ActTitle = ActTitle, Attendance = Attendance, Ending = Ending, TellAct = TellAct }
