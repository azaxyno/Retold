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
local _, ns = ...
local Talk = ns.narratorTalk
local Tale = ns.narratorTale
local Scenes = ns.narratorScenes
local RP = ns.narratorRaidPlan
local RT = ns.narratorRaidTalk

local RZ = {}
ns.narratorRaidRealize = RZ

RZ.FRIENDS = 4          -- friends named in the opening; more are "others besides"
RZ.MONTAGE_NAMES = 3    -- lords named in one sentence of quiet lords
RZ.LONG = 300           -- seconds: a fight this long is "a long one"
RZ.QUICK = 90           -- a kill under this is "over quickly"
RZ.HEAVY = 0.2          -- this share of the company down is "many fell"
RZ.HEAVY_MIN = 3
RZ.MANY_LORDS = 8       -- a place with this many lords is "a place of many lords"
RZ.HOURS = 3 * 3600     -- a night this long is "hours"
RZ.BRIEF = 3600         -- and one under this "had not taken long"
RZ.COVER_FRIENDS = 2    -- friends named on the cover
RZ.SHARE = 0.8          -- Page 1 is at most this share of its book (a raid's book is its acts and little else)
RZ.CROWD = { band = { "the band", "a small company" }, warband = { "the warband", "a company" }, host = { "the host", "a host" } }
RZ.EMBLEM = { ["act.climb"] = "cave", ["act.deep"] = "battle", ["act.wall"] = "storm", ["act.breakthrough"] = "victory", ["act.dawn"] = "boss" }
RZ.PRI = { ["act.breakthrough"] = 5, ["act.wall"] = 4, ["act.dawn"] = 3, ["act.deep"] = 2, ["act.climb"] = 2 }

local CUT, MINOR, FILL, FOLLOWS = Tale.CUT, Tale.MINOR, Tale.FILL, Tale.FOLLOWS
local GOLD, MUTED = "ffd100", "9e9e9e"

local function C(hex, s) return "|cff" .. hex .. tostring(s) .. "|r" end
local function Num(v, d) v = tonumber(v) return v or d end
local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function First(n) return tostring(n or ""):match("^(%S+)") or tostring(n or "") end
local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end
local function Inside(name) return (tostring(name or ""):gsub("^The ", "the ")) end
local function Lang(t) return t and (t[ns.NarratorLanguage and ns.NarratorLanguage() or "enUS"] or t.enUS) or {} end

-- ---------------------------------------------------------------
-- Who the book may name: the recorder and the inner circle, as the
-- pen's people (so a name is whole once, then the first name, in its
-- class's ink, like in every book)
-- ---------------------------------------------------------------
local function People(raid)
    local P = { list = {}, by = {}, firsts = {} }
    local persons = ns.NarratorLexicon and ns.NarratorLexicon().report.person or {}
    local function Add(name, p)
        if type(name) ~= "string" or name == "" or P.by[name] then return end
        local one = { name = name, class = p and p.class, classFile = p and p.classFile, role = p and p.role, sex = p and p.sex }
        P.by[name] = one
        P.list[#P.list + 1] = one
    end
    local me = type(raid.me) == "string" and raid.me ~= "" and raid.me or nil
    for _, p in ipairs(raid.inner or {}) do
        if me and p.who == me then Add(me, p) end
    end
    if me then Add(me) end
    for _, p in ipairs(raid.inner or {}) do Add(p.who, p) end
    P.you = me or (P.list[1] and P.list[1].name) or "the traveller"
    local count = {}
    for _, p in ipairs(P.list) do
        local f = First(p.name):lower()
        count[f] = (count[f] or 0) + 1
        P.firsts[f] = p.name
    end
    for f, n in pairs(count) do if n > 1 then P.firsts[f] = nil end end
    function P.Full(name)
        name = tostring(name or "")
        if P.by[name] then return name end
        return P.firsts[name:lower()] or name
    end
    function P.Pron(name)
        local p = P.by[P.Full(name)]
        return p and persons[tonumber(p.sex) or 0] or nil
    end
    return P
end

-- A raid leader's kept call, fit to quote (the rule is the one for a
-- friend's line, NarratorRaidTalk.lua); nil when it is not, and the
-- call is then not told at all
local function Quote(q) return RT and type(q) == "table" and RT.Quote(q.text) or nil end

-- ---------------------------------------------------------------
-- The quill: the pen, the facts of the night and the slots every line
-- may use
-- ---------------------------------------------------------------
local function NewQuill(raid, plan, o)
    local P = People(raid)
    local pen = Talk.NewPen({ people = P }, o.seed)
    local W = pen.W
    local crowd = RZ.CROWD[plan.crowd or ""] or RZ.CROWD.warband
    local q = { raid = raid, plan = plan, pen = pen, W = W, P = P, me = P.you }
    q.place = Inside(raid.place or "the place")
    q.acts = o.acts or plan.acts
    -- the place as the place bank knows it (lower case, no leading "the")
    local pkey = "place:" .. Trim(tostring(raid.place or ""):lower():gsub("^the%s+", ""))
    q.placeKey = pkey:sub(7)
    local bossInk = ns.COLORS and ns.COLORS.boss
    -- a lord in a sentence: its name in ink ("the Candle Twins"), or
    -- plain words when the night kept no name for it
    function q.Lord(b, cap)
        local name = b and type(b.name) == "string" and b.name ~= "" and b.name or nil
        if not name then return cap and "A lord of the place" or "a lord of the place" end
        return pen.Ink(bossInk, cap and name or Inside(name))
    end
    function q.Slots(extra)
        local s = { me = pen.Name(q.me), crowd = crowd[1], Crowd = Cap(crowd[1]), acrowd = crowd[2], Acrowd = Cap(crowd[2]),
            place = q.place }
        for k, v in pairs(extra or {}) do s[k] = v end
        return s
    end
    function q.LordSlots(b, extra)
        local s = q.Slots(extra)
        s.lord, s.Lord = q.Lord(b), q.Lord(b, true)
        return s
    end
    -- one line of the raid bank, or nil when the bank has none for
    -- these facts (the sentence is then simply not told)
    function q.Say(group, facts, slots)
        local s = pen.Bank("raid", group, facts, slots or q.Slots())
        return s and Cap(s) or nil
    end
    -- one line of what the place is like: the place's own where the bank
    -- knows it by name, else the line for any great place
    function q.Place(kind, facts, slots)
        facts = facts or {}
        facts[kind], facts[pkey] = true, true
        local s = pen.Bank("raidplace", "place." .. q.placeKey .. "." .. kind, facts, slots or q.Slots())
        return s and Cap(s) or nil
    end
    function q.Anywhere(group, facts, slots)
        local s = pen.Bank("raidplace", group, facts, slots or q.Slots())
        return s and Cap(s) or nil
    end
    function q.Names(list, most)
        local names = {}
        for i, n in ipairs(list) do
            if most and i > most then break end
            names[#names + 1] = pen.Name(n)
        end
        return names
    end
    return q
end

-- the friends beside the recorder: pinned first, then who did most
-- (the order of Page 2's portraits), so both pages name the same ones
local function Friends(q)
    local raid, out = q.raid, {}
    local pf = ns.taleRaid and ns.taleRaid.Portraits and ns.taleRaid.Portraits(raid, q.plan)
    local function Add(p) if p and p.who and p.who ~= q.me then out[#out + 1] = p.who end end
    if pf then
        for _, p in ipairs(pf.picks) do Add(p) end
        for _, p in ipairs(pf.more) do Add(p) end
    else
        for _, p in ipairs(raid.inner or {}) do Add(p) end
    end
    return out
end

local function FriendsText(q, friends)
    local names = q.Names(friends, RZ.FRIENDS)
    if #friends > RZ.FRIENDS then return table.concat(names, ", ") .. " and others besides" end
    return q.W.List(names)
end

-- ---------------------------------------------------------------
-- Paragraphs: sentences with the marks Page 1 reads (Tale.CUT before
-- each, MINOR / FILL on what goes first)
-- ---------------------------------------------------------------
local function NewPara(q, rank, weight, t0, t1)
    q.pen.NewPara()
    return { s = {}, rank = rank or 2, weight = weight or 0, t0 = Num(t0, 0), t1 = Num(t1, Num(t0, 0)) }
end
-- (1.1.0 wrap-up) A lord named again in the same paragraph is called by
-- a plain word instead (RZ.AGAIN, in turn): lords are never "he", "she"
-- or "it", and a name said three or four times running reads like a
-- list. Only while the paragraph holds one lord (two would make the word
-- unclear), and only after the name stood in a sentence Page 1 keeps
-- (the heart of the paragraph, or the sentence just before, which the
-- word then leans on), so Page 1 never tells the word alone.
RZ.AGAIN = { "the warden", "that foe", "the hall's keeper", "their enemy" }
local function Again(para, sentence, mark)
    local hex = ns.COLORS and ns.COLORS.boss
    if not hex then return sentence, mark end
    local pat = "|cff" .. hex .. "(.-)|r"
    local names = {}
    for name in sentence:gmatch(pat) do names[#names + 1] = name end
    para.lords = para.lords or {}
    para.core = para.core or {}
    for _, name in ipairs(names) do
        local key = name:lower()
        if not para.lords[key] then para.lords[key] = true para.nLords = (para.nLords or 0) + 1 end
    end
    local key = #names == 1 and names[1]:lower() or nil
    local last = para.lastLord
    para.lastLord = key
    local held = key and para.nLords == 1 and (para.core[key] or last == key)
    if not held then
        if key and (not mark or mark == FOLLOWS) then para.core[key] = true end
        return sentence, mark
    end
    para.again = (para.again or 0) + 1
    local word = RZ.AGAIN[(para.again - 1) % #RZ.AGAIN + 1]
    if sentence:find("|cff" .. hex, 1, true) == 1 then word = Cap(word) end
    local plain = names[1]:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    sentence = sentence:gsub("|cff" .. hex .. plain .. "|r", (word:gsub("%%", "%%%%")), 1)
    -- (a word that leans on the sentence just before goes with it)
    if not para.core[key] and not mark then mark = FOLLOWS end
    return sentence, mark
end
local function Put(para, sentence, mark)
    if sentence and sentence ~= "" then
        sentence, mark = Again(para, sentence, mark)
        para.s[#para.s + 1] = CUT .. (mark or "") .. sentence
    end
end
local function Close(chapter, para)
    if para and #para.s > 0 then
        para.text = table.concat(para.s, " ")
        chapter.paras[#chapter.paras + 1] = para
    end
end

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
    if look then Put(para, q.Anywhere("lord.look", { lord = true, look = true }, q.LordSlots(b, { look = look })), mark)
    else Put(para, q.Anywhere("lord.plain", { lord = true }, q.LordSlots(b)), mark) end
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
    if key == "once" then
        Put(para, q.Say(b.killed and "tries.once" or "tries.onceStands", { wipes = true, once = true, killed = b.killed or nil }, q.LordSlots(b)))
    elseif key then
        Put(para, q.Say("tries." .. key, { wipes = true, [key] = true }, q.LordSlots(b)))
        if key == "wall" then Put(para, q.Say("tries.wall.on", { wipes = true, wall = true }), MINOR) end
    end
    return key
end

-- what it cost the company, and which friends fell or held
local function Cost(q, para, b, spot)
    local company = Num(q.raid.companyCount, 0)
    local down = Num(b.companyDeaths, 0)
    if company > 0 and down >= RZ.HEAVY_MIN and down >= company * RZ.HEAVY then
        Put(para, q.Say("cost.heavy", { heavy = true }), MINOR)
    elseif down > 0 and b.killed and b.wipes == 0 then
        Put(para, q.Say("cost.few", { few = true }), MINOR)
    end
    local mine = spot and spot.boss == b
    if #b.innerFalls > 0 then
        Put(para, q.Say("inner.fall", { fall = true, who = true }, q.LordSlots(b, { who = q.W.List(q.Names(b.innerFalls)) })),
            not (mine and spot.kind == "innerFall") and MINOR or nil)
    end
    if #b.saves > 0 then
        Put(para, q.Say("inner.save", { save = true, who = true }, q.LordSlots(b, { who = q.W.List(q.Names(b.saves)) })),
            not (mine and spot.kind == "innerSave") and MINOR or nil)
    end
end

local function Outcome(q, para, b, key, isSpot, state, act)
    local slots = q.LordSlots(b)
    local total = state.total
    local told
    if b.firstKill then
        local after = b.wipes >= 1
        told = q.Say(after and "spot.firstKill.after" or "spot.firstKill.clean", { firstKill = true, after = after or nil, clean = not after or nil }, slots)
    elseif b.killed and b.wipes >= RP.WALL then
        told = q.Say("spot.wallBreak", { wallBreak = true }, slots)
    elseif not b.killed and b.wipes >= RP.WALL then
        told = q.Say("spot.wallStand", { wallStand = true }, slots)
    elseif b.killed and key == "once" then
        told = nil                      -- "threw them back once before giving way" has said it
    elseif b.killed and (b.final or (Num(b.order, 0) > 0 and b.order == total and total > 1)) then
        told = q.Say("spot.final", { final = true, killed = true }, slots)
    elseif b.killed then
        -- (the longest fight of its act, when the act has others to set it against)
        local longest = #act.bosses > 1 and Num(b.dur, 0) > 0
        for _, x in ipairs(act.bosses) do
            if x ~= b and Num(x.dur, 0) >= Num(b.dur, 0) then longest = false end
        end
        told = (longest and q.Say("spot.longest", { lord = true, killed = true, longest = true }, slots))
            or q.Say("spot.lord", { lord = true, killed = true }, slots)
    elseif key ~= "once" then
        told = q.Say("spot.lordStands", { lord = true, stands = true }, slots)
    end
    Put(para, told)
    -- the texture of the fight an act turns on: only what the night holds
    if isSpot and b.killed then
        local dur = Num(b.dur, 0)
        if dur >= RZ.LONG and b.wipes == 0 then Put(para, q.Say("fight.long", { long = true }), MINOR)
        elseif dur > 0 and dur < RZ.QUICK then Put(para, q.Say("fight.quick", { quick = true, killed = true }), MINOR) end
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
local function WingName(b)
    local w = b and b.wing
    if type(w) ~= "string" or w == "" or w:find("%d") then return nil end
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

    -- how the act opens
    local lead = NewPara(q, 2, 0, act.from, act.from)
    local first = act.bosses[1]
    local wing = WingName(first)
    if single then
        Put(lead, q.Say(k == 1 and "single.meet" or "single.again", { single = true, again = k > 1 or nil }, q.LordSlots(first)))
    elseif k == 1 then
        if wing then Put(lead, q.Say("enter.wing", { wing = true }, q.Slots({ wing = Inside(wing), Wing = Cap(wing) }))) end
    else
        local prev = acts[k - 1]
        if Rested(raid, prev.to, act.from) then Put(lead, q.Say("rest", { rest = true })) end
        local before = WingName(prev.bosses[#prev.bosses])
        if wing and wing ~= before then
            Put(lead, q.Say("next.wing", { wing = true, later = true }, q.Slots({ wing = Inside(wing), Wing = Cap(wing) })))
        elseif #lead.s == 0 then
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
        if k == 1 then Look(q, cur, b)
        elseif k == 2 then Put(cur, q.Place("deeper") or q.Anywhere("deeper", { deeper = true }), MINOR)
        else Put(cur, q.Anywhere("lord.only", { lord = true, only = true }, q.LordSlots(b)), MINOR) end
        if k == 1 and b.wipes >= 1 and not last then
            Put(cur, q.Say("single.first", { single = true, wipes = true }, q.LordSlots(b)))
            state.key[b] = WipeKey(b)
            if #acts == 2 then Cost(q, cur, b, spot) state.struggled[b] = true end
        elseif not last or not state.struggled[b] then
            if not state.struggled[b] then
                state.struggled[b] = true
                if not state.key[b] or b.wipes >= 2 then state.key[b] = Tries(q, cur, b) end
                if b.wipes >= 2 then Put(cur, q.Anywhere("lord.between", { lord = true, between = true }, q.LordSlots(b)), MINOR) end
                Cost(q, cur, b, spot)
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
                if cur ~= lead or montageDone then
                    Close(chapter, cur)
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
                local key = Tries(q, cur, b)
                if b.wipes >= 2 then Put(cur, q.Anywhere("lord.between", { lord = true, between = true }, q.LordSlots(b)), MINOR) end
                Cost(q, cur, b, spot)
                local mine = said and said.boss == b
                if mine and said.near == "wipe" then Said(q, cur, said) end
                Outcome(q, cur, b, key, isSpot, state, act)
                if isSpot and b.killed and b.wipes >= 1 then Put(cur, q.Anywhere("lord.fell", { lord = true, fell = true }, q.LordSlots(b)), MINOR) end
                if mine then Said(q, cur, said) end
            end
        end
        if allFell and k < #acts and #cur.s > 0 then Put(cur, q.Say("act.done", { done = true }), MINOR) end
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
        Put(para, q.Say((plan.ending or "end.smooth"), { ["end"] = true, [arch] = true }))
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

-- ---------------------------------------------------------------
-- The title and the covers
-- ---------------------------------------------------------------
local function Title(q, o)
    local plan, raid = q.plan, q.raid
    local most = ns.BOOK_TITLE_MAX or 24
    local place = tostring(raid.place or "The Place")
    local b = plan.climaxBoss or plan.wall
    local lord = b and type(b.name) == "string" and b.name ~= "" and b.name or nil
    local fit = {}
    for _, tpl in ipairs(Lang(ns.NARRATOR_BANKS.raid and ns.NARRATOR_BANKS.raid.TITLES)[o.quiet and "none" or tostring(plan.archetype)] or {}) do
        local needsLord = tpl:find("{lord}", 1, true)
        local killed = b and b.killed
        -- (a lord "falls" in a title only when it fell)
        if not (needsLord and (not lord or (tpl:find("Fall", 1, true) and not killed))) then
            local t = tpl:gsub("^{place}", place):gsub("^{lord}", lord or ""):gsub("{place}", Inside(place)):gsub("{lord}", Inside(lord or ""))
            if #t <= most then fit[#fit + 1] = t end
        end
    end
    local pick = fit[1] or place
    if ns.UniqueBookTitle then return ns.UniqueBookTitle(pick, o.taken or {}, fit) end
    return pick
end

local function Covers(q, friends, quiet)
    local pen, plan = q.pen, q.plan
    local names = {}
    for i, n in ipairs(friends) do
        if i > RZ.FRIENDS then break end
        names[#names + 1] = First(n)
    end
    local list = #friends > RZ.FRIENDS and (table.concat(names, ", ") .. " and others besides") or q.W.List(names)
    local slots = q.Slots({ me = First(q.me), friends = list })
    local short = {}
    for i = 1, math.min(RZ.COVER_FRIENDS, #names) do short[i] = names[i] end
    local cover = #friends > 0 and q.Say("cover.circle", { circle = true }, q.Slots({ me = First(q.me), friends = q.W.List(short) }))
        or q.Say("cover.alone", { noCircle = true }, slots)
    local arch = quiet and "none" or tostring(plan.archetype)
    local bits = { q.Say("back." .. arch, { back = true, [arch] = true }, slots) }
    if #friends > 0 then bits[#bits + 1] = q.Say("back.friends", { circle = true }, slots) end
    return cover, table.concat(bits, " ")
end

-- ---------------------------------------------------------------
-- RZ.Compose
-- ---------------------------------------------------------------
function RZ.Compose(raid, plan, o)
    if type(raid) ~= "table" or type(plan) ~= "table" then return nil end
    o = o or {}
    o.seed = Num(o.seed, plan.seed or 0)
    -- a night on which no lord was met is one short act of its own (the
    -- plan keeps none: its ledger and its linter read it as it is)
    local acts = type(plan.acts) == "table" and plan.acts or {}
    local quiet = #acts == 0
    if quiet then acts = { { n = 1, key = "act.none", from = 0, to = Num(raid.secs, 0), bosses = {}, quiet = true } } end
    o.acts, o.quiet = acts, quiet
    local q = NewQuill(raid, plan, o)
    local friends = Friends(q)
    local total = #(raid.journal or {})
    if total == 0 then total = Num(raid.totalBosses, 0) end
    -- (a set made stronger or whole away from the halls since the last
    -- night: one quiet sentence of the opening, the strongest of them)
    for _, ms in ipairs(type(raid.pendingMilestones) == "table" and raid.pendingMilestones or {}) do
        if type(ms) == "table" and (ms.kind == "full" or (ms.kind == "bonus" and not o.away)) then o.away = ms.kind end
    end
    local state = { o = o, friends = friends, used = {}, struggled = {}, key = {}, lastAct = {}, total = total, quiet = quiet,
        attendance = Attendance(q, acts), talk = RT and RT.Pick(raid, plan, acts) or {} }
    for _, act in ipairs(acts) do
        for _, b in ipairs(act.bosses) do state.lastAct[b] = act end
    end
    -- the one call of the raid's leader the book tells (the heaviest the
    -- plan weighed that is fit to quote), before the lord it came before;
    -- and the recorder's set, where it came together
    local function ActAt(t)
        local at = acts[1]
        for _, a in ipairs(acts) do if t >= a.from then at = a end end
        return at
    end
    for _, m in ipairs(plan.moments or {}) do
        local quote = m.kind == "raidCallout" and Quote(m.quote)
        if quote then
            local t = Num(m.t, 0)
            state.callout = { quote = quote, t = t }
            for _, b in ipairs(plan.visited or {}) do
                if t > 0 and Num(b.t, 0) >= t then state.callout.before = b break end
            end
            if not state.callout.before then state.callout.act = t > 0 and ActAt(t) or acts[#acts] end
            break
        end
    end
    for _, ms in ipairs(type(raid.setMilestones) == "table" and raid.setMilestones or {}) do
        if type(ms) == "table" and (ms.kind == "bonus" or ms.kind == "full") and type(ms.setName) == "string" and ms.setName ~= "" then
            local t = Num(ms.t, nil)
            local grind = ms.kind == "full" and type(raid.setGrindEnd) == "table" and raid.setGrindEnd.setName == ms.setName and raid.setGrindEnd or nil
            state.set = { kind = ms.kind, setName = ms.setName, t = t or 0, act = t and ActAt(t) or acts[#acts], grind = grind }
            break
        end
    end
    -- a night on which nobody fell at all, and whether a friend left early
    state.clean = true
    for _, b in ipairs(plan.visited or {}) do
        if b.wipes > 0 or Num(b.companyDeaths, 0) > 0 or #b.innerFalls > 0 then state.clean = false end
    end
    for _, a in pairs(type(raid.innerAttendance) == "table" and raid.innerAttendance or {}) do
        if type(a) == "table" and a.leaveT then state.left = true end
    end
    -- (the covers first: they name people by the first name, in no ink,
    -- before the book's own first naming of them)
    local title = Title(q, o)
    local cover, back = Covers(q, friends, quiet)
    local chapters = {}
    for k, act in ipairs(acts) do chapters[k] = TellAct(q, act, k, state) end
    Ending(q, chapters[#chapters], state)

    local out = {}
    local place = tostring(raid.place or "The Place")
    out[#out + 1] = C(GOLD, "Title: " .. title)
    out[#out + 1] = C(MUTED, place .. (o.duration and (" | " .. o.duration) or ""))
    local party = { q.me }
    for _, n in ipairs(friends) do party[#party + 1] = n end
    out[#out + 1] = C(MUTED, "Date: " .. tostring(o.date or "-") .. (#party > 1 and (" | Party: " .. table.concat(party, ", ")) or ""))
    out[#out + 1] = C(MUTED, ns.BOOK_LABEL or "")
    if cover then out[#out + 1] = C(MUTED, "Cover: " .. cover) end
    if back and back ~= "" then out[#out + 1] = C(MUTED, "Back cover: " .. back) end
    out[#out + 1] = ""
    local spans, page = {}, {}
    for i, ch in ipairs(chapters) do
        out[#out + 1] = C(GOLD, "Chapter " .. i .. ": " .. ch.head)
        out[#out + 1] = "[emblem:" .. ch.emblem .. "]"
        local sc = { head = ch.head, pri = ch.pri, paras = {} }
        for _, p in ipairs(ch.paras) do
            out[#out + 1] = Tale.Unmark(p.text)
            spans[#spans + 1] = { math.floor(p.t0), math.floor(math.max(p.t0, p.t1)) }
            sc.paras[#sc.paras + 1] = { text = p.text, rank = p.rank, weight = p.weight, t0 = math.floor(p.t0), t1 = math.floor(math.max(p.t0, p.t1)),
                soul = p.soul, fill = p.fill }
        end
        page[#page + 1] = sc
        out[#out + 1] = ""
    end
    -- Page 1: the acts as its scenes, under their headings, inside the
    -- plan's budget (a scene cut in two takes a heading no act has)
    local words = 0
    for _, ch in ipairs(chapters) do
        for _, p in ipairs(ch.paras) do words = words + Scenes.Words(Tale.Unmark(p.text)) end
    end
    local b = plan.budget or {}
    if quiet then b = { floor = 0, lo = RP.BUDGET.short.lo, hi = RP.BUDGET.short.hi, scenesMin = 1, scenesMax = 2 } end
    -- Page 1 is a share of its book, but never cut below the middle of
    -- the plan's own target (240 to 320 words, or 160 to 240) while the
    -- book holds that much: a shorter book is shown whole, like a note
    local lo, hi = Num(b.lo, Num(b.floor, 0)), Num(b.hi, 320)
    local most = math.min(hi, math.max(math.floor(words * RZ.SHARE + 0.5), math.min(words, math.floor((lo + hi) / 2))))
    b.max, b.min = most, math.min(most, lo)
    local scenes = Scenes.Build(page, { budget = { min = b.min, max = b.max, scenesMin = b.scenesMin or 2, scenesMax = b.scenesMax or 4 } }, function(isLast)
        return ActTitle({ key = quiet and "act.none" or (isLast and "act.dawn" or "act.deep") }, state.used, o.endHour)
    end)

    -- the footer, as the story templates write it (counts live here)
    local killed, wipes, deaths = 0, 0, 0
    for _, b in ipairs(plan.visited or {}) do
        if b.killed then killed = killed + 1 end
        wipes = wipes + (b.wipes or 0)
        deaths = deaths + Num(b.companyDeaths, 0) + #(b.innerFalls or {})
    end
    out[#out + 1] = C(MUTED, string.format("Bosses: %d | Wipes: %d | Deaths: %d", killed, Num(o.wipes, wipes), deaths))
    if o.code then out[#out + 1] = C(MUTED, "Run ID: " .. tostring(o.code)) end
    return table.concat(out, "\n"), spans, scenes, { title = title, chapters = chapters, friends = friends, me = q.me }
end

-- ---------------------------------------------------------------
-- From a saved night
-- ---------------------------------------------------------------
-- the planner's facts of a saved run, with what the words need on top:
-- each lord's name where the run kept one (bossInfo is keyed by the
-- encounter's own name), the recorder, the place
function RZ.Facts(adv)
    local raid = RP and RP.Facts and RP.Facts(adv)
    if not raid then return nil end
    raid.me = raid.me or adv.char
    raid.place = adv.instanceName or raid.place or adv.title
    local names = {}
    for name, info in pairs(type(adv.bossInfo) == "table" and adv.bossInfo or {}) do
        if type(name) == "string" and type(info) == "table" and info.encounter then names[tostring(info.encounter)] = name end
    end
    -- (the place's own list of lords saved with the night, raidBosses,
    -- stands in when the planner's facts carry no journal; a lord's own
    -- saved name and times come first)
    local saved = type(adv.raidBosses) == "table" and adv.raidBosses or {}
    if #raid.journal == 0 and #saved > 0 then
        raid.journal = {}
        for i, j in ipairs(saved) do
            if type(j) == "table" then raid.journal[#raid.journal + 1] = { encId = j.encId, name = j.name, wing = j.wing, order = i, locked = j.locked } end
        end
    end
    raid.totalBosses = raid.totalBosses or tonumber(adv.totalBosses)
    -- (the end of a set's long wait, Recording/SetGrind.lua)
    raid.setGrindEnd = type(adv.setGrindEnd) == "table" and adv.setGrindEnd or nil
    -- what friends said, and when the tries were lost (never saved: read
    -- from the night's own log each time the book is made)
    if RT and RT.FromRun then raid.talk, raid.marks = RT.FromRun(adv) end
    for _, j in ipairs(raid.journal) do
        if type(j.name) == "string" and j.encId ~= nil and not names[tostring(j.encId)] then names[tostring(j.encId)] = j.name end
    end
    local raw = type(adv.bosses) == "table" and adv.bosses or {}
    for _, b in ipairs(raid.bosses) do
        local r = raw[b.encId] or raw[tostring(b.encId)]
        b.name = b.name or names[tostring(b.encId)]
        if b.name and ns.SafeStr then b.name = ns.SafeStr(b.name) end
        if not b.tEnd and type(r) == "table" and tonumber(r.lastT) then b.tEnd = tonumber(r.lastT) end
    end
    return raid
end

-- the hour, by the recorder's own clock, at which the night ended; nil
-- when the run kept no end
function RZ.EndHour(adv)
    local t = type(adv) == "table" and tonumber(adv.endTime) or nil
    if not t or t <= 0 or not date then return nil end
    local ok, h = pcall(date, "%H", t)
    return ok and tonumber(h) or nil
end

function RZ.Book(adv)
    if type(adv) ~= "table" or not adv.isRaid or adv.legacyRaid then return nil end
    local raid = RZ.Facts(adv)
    if not raid then return nil end
    local seed = ns.BookSeed and ns.BookSeed(adv) or 0
    local plan = RP.Build(raid, seed)
    if not plan then return nil end
    -- (the Return's words by sentence, so Page 1 takes them whole)
    local RR = ns.narratorRaidReturn
    local opening
    local d = RR and RR.ForRun and RR.ForRun(adv)
    if d and RR.Opening then
        local words, parts = RR.Opening(d, { place = d.place, crowd = plan.crowd, seed = seed })
        opening = (type(parts) == "table" and #parts > 0) and parts or words
    end
    local mine = ns.StoryForRun and adv.id and ns.StoryForRun(adv.id)
    local dur = ns.GetRunDuration and ns.FormatDuration and ns.FormatDuration(ns.GetRunDuration(adv)):gsub(" 00s$", "") or nil
    local text, spans, scenes = RZ.Compose(raid, plan, {
        seed = seed, opening = opening, date = adv.startDate, duration = dur,
        code = ns.RunCode and ns.RunCode(adv), taken = ns.TakenBookTitles and ns.TakenBookTitles(mine and mine.id) or {},
        wipes = adv.wipes, endHour = RZ.EndHour(adv),
    })
    if not text then return nil end
    return text, spans, nil, scenes, plan
end

-- A raid night with the raid facts is told here, not by the dungeon writer
if ns.RegisterBookWriter then ns.RegisterBookWriter("raid", RZ.Book) end
