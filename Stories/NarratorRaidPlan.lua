-- Retold - NarratorRaidPlan.lua (1.1.0, raid writer, phase 2A)
-- The raid's own Story Blueprint. A raid is never told by the dungeon
-- planner (NarratorPlan.lua): ten, twenty or forty people, bosses told
-- in wings, a wall that took many tries, a company of strangers who are
-- only a crowd. This reads the facts of the night (RP.Facts turns a
-- saved run into them; the contract is Dev/RAID_CONTRACT.md) and makes,
-- data only:
--  * archetype: the_breakthrough (a first kill after two tries or more),
--    the_long_night (a wall that stood), the_short_wing, the_clean_clear,
--    the_single_foe (one lord in the place: Onyxia), the_steady_road (a
--    long clean night of several lords where the count is not known);
--  * acts: three or four, never one for each boss; cut where the wing
--    changes, where the raid rested ten minutes, where the friends
--    changed, and around the wall (before it, the struggle, after it);
--  * moments, weighed by RP.WEIGHT, one spotlight in each act, the
--    climax first (a first kill, else the last lord, else the hardest
--    wall); routine lords of an act are one montage sentence (no gap
--    limit); every try on one lord is one escalating beat (the count is
--    for Page 2's ledger, never for prose);
--  * the crowd's word (band, warband, host) and the page's budget.
-- Nothing is random (the Run ID seeds ties), nothing is worded and
-- nothing is stored. The words are NarratorRaidRealize.lua's and
-- Banks/Bank_Raid.lua's; Page 2's ledger, ribbon, portraits and spoils
-- are TaleRaid.lua's. Raid logic stays out of the dungeon files.
local _, ns = ...

local RP = {}
ns.narratorRaidPlan = RP

RP.WEIGHT = {
    firstKill = 100,
    setMilestone = 88,      -- a bonus or the whole set, the recorder's own
    wallBreak = 85,         -- the wall fell at last
    innerSave = 75,         -- a friend of the inner circle pulled someone back
    wallStand = 72,         -- the wall that did not fall tonight
    raidCallout = 55,       -- a raid leader's word that the night kept
    innerFall = 40,         -- one of the inner circle down
    singleWipe = 25,
}
RP.WALL = 4                 -- tries lost on one lord that make it a wall
RP.BREAK_SECS = 600         -- a rest this long cuts an act
RP.SHORT_SECS = 3600        -- a visit shorter than this, or of three lords or fewer, is a short wing
RP.SHORT_LORDS = 3
RP.CLEAN_WIPES = 1          -- a clean clear lost at most this many tries in all
RP.CALLOUTS = 5
RP.ACTS_MAX = 4
RP.ACT_STEP = 8             -- eight lords or more are told in four acts
-- Page 1's length in words (the architect, Q12/Q13)
RP.BUDGET = {
    full = { floor = 150, lo = 240, hi = 320, scenesMin = 3, scenesMax = 4 },
    short = { floor = 100, lo = 160, hi = 240, scenesMin = 2, scenesMax = 3 },
}
-- the crowd's word, by the size of the raid (never a figure in prose)
RP.CROWD = { { upTo = 10, word = "band" }, { upTo = 20, word = "warband" }, { upTo = 99, word = "host" } }
-- how each shape ends (the tone, as a bank key)
-- (a short visit that lost a try is never "walked cleanly": it takes the
-- hard-fought title and ending, RP.HARD_ENDING)
RP.HARD_ENDING = "end.hardvisit"
RP.ENDING = { the_breakthrough = "end.breakthrough", the_long_night = "end.held", the_short_wing = "end.crisp",
    the_clean_clear = "end.smooth", the_single_foe = "end.single", the_steady_road = "end.steady" }

-- the act titles as they read (the bank may word them again; Bank_Raid).
-- None names an hour: "Before Dawn" is the bank's, and only for a night
-- that really ended before dawn (RP.DAWN, the hours it may stand for)
RP.ACT_TITLES = { ["act.climb"] = "The Climb", ["act.wall"] = "The Wall", ["act.breakthrough"] = "The Breakthrough",
    ["act.dawn"] = "The Final Push", ["act.deep"] = "The Deep" }
RP.DAWN = { from = 3, to = 6 }      -- the night's last hour is from 3, and before 6

local function Num(v, d) v = tonumber(v) return v or d end

function RP.Crowd(size)
    size = Num(size, 10)
    for _, c in ipairs(RP.CROWD) do if size <= c.upTo then return c.word end end
    return "host"
end

-- ---------------------------------------------------------------
-- The facts of the night, from a saved run (or a made-up one: tests
-- hand over a table of the same shape and skip this)
-- ---------------------------------------------------------------
local function Boss(id, b)
    b = type(b) == "table" and b or {}
    local tries = Num(b.tries, 0)
    local killed = b.killed and true or false
    local out = {
        encId = b.encId or id, name = b.name, wing = b.wing, order = Num(b.order, 0),
        t = Num(b.firstT, Num(b.t, 0)), tEnd = Num(b.lastT, Num(b.tEnd, nil)), tries = tries, killed = killed,
        firstKill = b.firstKill and true or false, dur = Num(b.dur, 0), companyDeaths = Num(b.companyDeaths, 0),
        innerFalls = type(b.innerFalls) == "table" and b.innerFalls or {},
        saves = type(b.saves) == "table" and b.saves or {},
        locked = b.locked and true or false, final = b.final and true or false,
    }
    out.wipes = math.max(0, killed and tries - 1 or tries)
    return out
end

function RP.Facts(adv)
    if type(adv) ~= "table" then return nil end
    local function List(v) return type(v) == "table" and v or {} end
    local me = adv.me or adv.char
    local raid = {
        size = Num(adv.raidSize, 10), place = adv.place or adv.zone, me = me,
        companyCount = Num(adv.companyCount, 0), companyQuotes = List(adv.companyQuotes),
        breaks = List(adv.breaks), innerAttendance = List(adv.innerAttendance),
        setMilestones = List(adv.setMilestones), pendingMilestones = List(adv.pendingMilestones), loot = {},
        lockout = adv.lockout, journal = List(adv.raidBosses or adv.raidJournal), totalBosses = Num(adv.totalBosses, nil), secs = Num(adv.raidSecs, Num(adv.duration, nil)),
        bosses = {}, inner = {},
    }
    -- the finds: the saved highlight (the recorder's own pick, so each is
    -- worth showing: the contract keeps no quality there), else a run's
    -- whole list. The recorder's own finds are known by name; the saved
    -- run is never changed.
    local picked = type(adv.lootHighlight) == "table"
    for _, it in ipairs(picked and adv.lootHighlight or List(adv.lootAll)) do
        if type(it) == "table" then
            local c = {}
            for k, v in pairs(it) do c[k] = v end
            if c.mine == nil and me ~= nil and c.who == me then c.mine = true end
            if c.mine and c.tier == nil then c.tier = "inner" end
            if c.q == nil then c.q = tonumber(c.quality) or (picked and 4 or nil) end
            raid.loot[#raid.loot + 1] = c
        end
    end
    -- (a lord met carries firstT and lastT; one that was never met keeps
    -- the journal's order, or its encounter id)
    local jorder = {}
    for i, j in ipairs(raid.journal) do jorder[j.encId] = Num(j.order, i) end
    for id, b in pairs(type(adv.bosses) == "table" and adv.bosses or {}) do
        local boss = Boss(id, b)
        if boss.order == 0 then boss.order = jorder[boss.encId] or Num(boss.encId, 0) end
        raid.bosses[#raid.bosses + 1] = boss
    end
    for _, r in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
        if type(r) == "table" and r.tier == "inner" then
            raid.inner[#raid.inner + 1] = { who = r.name, class = r.class, classFile = r.classFile, sex = r.sex, role = r.role, tag = r.tag or r.bond,
                pinned = r.pinned and true or false, lines = Num(r.lines, 0), saves = Num(r.saves, 0), spots = Num(r.spots, 0) }
        end
    end
    table.sort(raid.inner, function(a, b) return tostring(a.who) < tostring(b.who) end)
    return raid
end

-- ---------------------------------------------------------------
-- Reading the facts
-- ---------------------------------------------------------------
-- the visited lords in the order they were met (ties by the journal's
-- order, then the id, so the order never depends on a table's layout)
local function Visited(raid)
    local list = {}
    for _, b in ipairs(raid.bosses or {}) do
        if (b.tries or 0) > 0 then
            -- (facts handed over by hand may not have counted the lost tries)
            if b.wipes == nil then b.wipes = math.max(0, b.killed and b.tries - 1 or b.tries) end
            b.innerFalls, b.saves = b.innerFalls or {}, b.saves or {}
            b.t = Num(b.t, 0)       -- (and may not know when a lord was met)
            list[#list + 1] = b
        end
    end
    table.sort(list, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
        return tostring(a.encId) < tostring(b.encId)
    end)
    return list
end

-- How many lords the place holds, when that is known (the saved count,
-- else the saved list); 0 when it is not
local function KnownLords(raid)
    local n = Num(raid.totalBosses, 0)
    if n <= 0 then n = #(raid.journal or {}) end
    return n
end

local function TotalLords(raid)
    local n = KnownLords(raid)
    if n == 0 then n = #(raid.bosses or {}) end
    return n
end

-- the last lord of the place: only where the place's count is known (a
-- place of unknown size has no known last lord, however many were met)
local function IsFinal(raid, b, total)
    if b.final then return true end
    local known = KnownLords(raid)
    return known > 0 and (b.order or 0) > 0 and (b.order or 0) == known
end

local function Wall(visited)
    local wall
    for _, b in ipairs(visited) do
        if b.wipes >= RP.WALL and (not wall or b.wipes > wall.wipes) then wall = b end
    end
    return wall
end

local function Archetype(raid, visited, wall, total)
    local newKill, finalKilled, wipes, standing = false, false, 0, nil
    for _, b in ipairs(visited) do
        wipes = wipes + b.wipes
        if b.firstKill and b.wipes >= 1 then newKill = true end
        if b.killed and IsFinal(raid, b, total) then finalKilled = true end
        if b.wipes >= RP.WALL and not b.killed then standing = b end
    end
    local secs = raid.secs
    if not secs and #visited > 0 then
        local last = visited[#visited]
        secs = (last.tEnd or last.t) - visited[1].t
    end
    -- one great foe only where the place holds one lord; one lord met in a
    -- place of many (or of a number not known) is a short visit
    local known = KnownLords(raid)
    if known == 1 then return "the_single_foe", newKill end
    if known > 1 and #visited == 1 then return "the_short_wing", newKill end
    if newKill then return "the_breakthrough", newKill end
    if standing then return "the_long_night", newKill end
    -- a place whose count of lords is not known (a raid the journal does
    -- not list yet): the night is never told as the whole place walked.
    -- It is a short visit, or a long night when it was hard-fought
    -- (a long night of many lords that cost little is a steady road: it
    -- is not short, and not the whole place walked either)
    if known == 0 then
        if wall or wipes > RP.CLEAN_WIPES then return "the_long_night", newKill end
        local brief0 = secs and secs > 0 and secs < RP.SHORT_SECS
        if not brief0 and #visited > RP.SHORT_LORDS then return "the_steady_road", newKill end
        return "the_short_wing", newKill
    end
    -- (a night whose length is not known is short only by its lords)
    local brief = secs and secs > 0 and secs < RP.SHORT_SECS
    if not finalKilled and not wall and (brief or #visited <= RP.SHORT_LORDS) then return "the_short_wing", newKill end
    if wipes <= RP.CLEAN_WIPES then return "the_clean_clear", newKill end
    return "the_long_night", newKill
end

-- ---------------------------------------------------------------
-- Acts: units are the lords met (the tries of one lord when it is the
-- only lord); a gap between two units is cut by what it is worth
-- ---------------------------------------------------------------
local function Units(visited, archetype)
    local units = {}
    if archetype == "the_single_foe" then
        local b = visited[1]
        local n = b and math.max(1, b.tries) or 0
        for i = 1, n do
            units[i] = { boss = b, t = b.t + (i - 1) * Num(b.dur, 0), tEnd = b.t + i * Num(b.dur, 0), try = i, last = i == n, wall = false, wing = b.wing }
        end
        return units
    end
    for i, b in ipairs(visited) do
        units[i] = { boss = b, t = b.t, tEnd = b.tEnd or b.t, wing = b.wing, wall = false }
    end
    return units
end

local function Between(list, a, b)
    for _, x in ipairs(list or {}) do
        local s = Num(x.startT, Num(x.t, nil))
        if s and s >= a and s <= b then return true end
    end
    return false
end

local function GapScore(raid, u, v, wall)
    local s = 0
    if u.wing and v.wing and u.wing ~= v.wing then s = s + 3 end
    local lo, hi = u.tEnd or u.t, v.t
    -- a rest: one the recorder marked, or ten minutes and more between the
    -- end of one lord and the first pull of the next
    local rest = u.boss ~= v.boss and (u.boss and u.boss.tEnd) and (v.t or 0) > 0 and (v.t - u.boss.tEnd) >= RP.BREAK_SECS
    if Between(raid.breaks, lo, hi) or rest then s = s + 3 end
    if wall and ((v.boss == wall) ~= (u.boss == wall)) and u.boss ~= v.boss then s = s + 4 end
    if Between(raid.innerAttendance, lo, hi) then s = s + 2 end
    return s
end

local function Cut(raid, units, wall, short)
    local n = #units
    if n < 1 then return {} end
    -- a fourth act only where the night gives a reason to cut it (a wing,
    -- a rest, the wall's edge, a change of friends); three otherwise
    local most = short and 2 or ((n >= RP.ACT_STEP or (wall and n >= 6)) and RP.ACTS_MAX or 3)
    local least = short and 2 or 3
    most, least = math.min(most, n), math.min(least, n)
    local gaps = {}
    for i = 1, n - 1 do
        local score = GapScore(raid, units[i], units[i + 1], wall)
        if score > 0 then
            local ideal = i / n * most
            gaps[#gaps + 1] = { i = i, score = score, off = math.abs(ideal - math.floor(ideal + 0.5)) }
        end
    end
    -- the best gaps; where they are worth the same, the one that makes the
    -- acts most even, then the earlier one
    table.sort(gaps, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if a.off ~= b.off then return a.off < b.off end
        return a.i < b.i
    end)
    local at, count = {}, 0
    for k = 1, math.min(most - 1, #gaps) do at[gaps[k].i] = true count = count + 1 end
    -- too few reasons for three acts: with none at all the night is cut
    -- evenly; else the longest act is halved (never an act of one lord
    -- beside a long one)
    if count == 0 then
        for k = 1, least - 1 do
            local i = math.max(1, math.min(n - 1, math.floor(k * n / least + 0.5)))
            if not at[i] then at[i] = true count = count + 1 end
        end
    end
    while count < least - 1 do
        local from, bestA, bestLen = 1, nil, 1
        for i = 1, n do
            if at[i] or i == n then
                local len = i - from + 1
                if len > bestLen then bestA, bestLen = from, len end
                from = i + 1
            end
        end
        if not bestA then break end
        at[bestA + math.ceil(bestLen / 2) - 1] = true
        count = count + 1
    end
    local cuts = {}
    for i = 1, n - 1 do if at[i] then cuts[#cuts + 1] = i end end
    local acts, from = {}, 1
    for _, c in ipairs(cuts) do acts[#acts + 1] = { a = from, b = c } from = c + 1 end
    acts[#acts + 1] = { a = from, b = n }
    return acts
end

local function BuildActs(raid, units, archetype, wall, visited, plan)
    local single = archetype == "the_single_foe"
    local short = archetype == "the_short_wing" or (single and #units < 3)
    -- (one lord's tries are every act of the night: none of them is "the
    -- wall's act", the last one is where it ends)
    for _, u in ipairs(units) do u.wall = (not single) and wall and u.boss == wall or false end
    local spans = Cut(raid, units, wall, short)
    local acts = {}
    for k, sp in ipairs(spans) do
        local act = { n = k, from = units[sp.a].t, to = units[sp.b].tEnd or units[sp.b].t, bosses = {}, units = {} }
        local seen = {}
        for i = sp.a, sp.b do
            local u = units[i]
            act.units[#act.units + 1] = u
            if not seen[u.boss] then seen[u.boss] = true act.bosses[#act.bosses + 1] = u.boss end
            if u.wall then act.hasWall = true end
        end
        -- the act's title key (the words are Bank_Raid's)
        local foe = single and units[1].boss or nil
        if foe and k == #spans and k > 1 and (foe.firstKill or foe.wipes >= RP.WALL) then
            act.hasWall = foe.wipes >= RP.WALL or nil
            act.key = foe.killed and "act.breakthrough" or "act.wall"
        elseif act.hasWall then
            act.key = (wall.killed) and "act.breakthrough" or "act.wall"
        elseif k == 1 then act.key = "act.climb"
        elseif k == #spans then act.key = "act.dawn"
        else act.key = "act.deep" end
        act.title = RP.ACT_TITLES[act.key]
        acts[k] = act
    end
    -- a first act that is also the last has no climb, only its own title
    if #acts == 1 and not acts[1].hasWall then acts[1].key = "act.climb" acts[1].title = RP.ACT_TITLES["act.climb"] end
    plan.acts = acts
end

-- ---------------------------------------------------------------
-- Moments
-- ---------------------------------------------------------------
local function Moments(raid, visited, plan, total)
    local W = RP.WEIGHT
    local list = {}
    local function Add(m) m.seq = #list + 1 list[#list + 1] = m end
    for _, b in ipairs(visited) do
        if b.firstKill then Add({ kind = "firstKill", weight = W.firstKill, t = b.tEnd or b.t, boss = b }) end
        if b.wipes >= RP.WALL then
            if b.killed then Add({ kind = "wallBreak", weight = W.wallBreak, t = b.tEnd or b.t, boss = b })
            else Add({ kind = "wallStand", weight = W.wallStand, t = b.tEnd or b.t, boss = b }) end
        elseif b.wipes >= 1 then
            Add({ kind = "singleWipe", weight = W.singleWipe, t = b.t, boss = b })
        end
        for _, who in ipairs(b.saves) do Add({ kind = "innerSave", weight = W.innerSave, t = b.t, boss = b, who = who }) end
        for _, who in ipairs(b.innerFalls) do Add({ kind = "innerFall", weight = W.innerFall, t = b.t, boss = b, who = who }) end
    end
    for _, ms in ipairs(raid.setMilestones or {}) do
        if ms.kind == "bonus" or ms.kind == "full" then
            local last = visited[#visited]
            Add({ kind = "setMilestone", weight = W.setMilestone, t = Num(ms.t, last and (last.tEnd or last.t) or 0), ms = ms })
        end
    end
    for i, q in ipairs(raid.companyQuotes or {}) do
        if i <= RP.CALLOUTS then Add({ kind = "raidCallout", weight = W.raidCallout, t = Num(q.t, 0), quote = q }) end
    end
    -- the order of equal weights is the seed's, then time, then the way they were found
    local seed = plan.seed
    table.sort(list, function(a, b)
        if a.weight ~= b.weight then return a.weight > b.weight end
        local ra, rb = (a.seq * 31 + seed) % 97, (b.seq * 31 + seed) % 97
        if ra ~= rb then return ra < rb end
        return a.t < b.t
    end)
    return list
end

-- the climax: a first kill, else the last lord, else the hardest wall
local function Climax(raid, visited, wall, total)
    local best
    for _, b in ipairs(visited) do
        if b.firstKill then
            local better = not best or (IsFinal(raid, b, total) and not IsFinal(raid, best, total))
                or (IsFinal(raid, b, total) == IsFinal(raid, best, total) and b.wipes > best.wipes)
                or (IsFinal(raid, b, total) == IsFinal(raid, best, total) and b.wipes == best.wipes and b.t > best.t)
            if better then best = b end
        end
    end
    if best then return best, "firstKill" end
    for _, b in ipairs(visited) do
        if b.killed and IsFinal(raid, b, total) then return b, "finalLord" end
    end
    if wall then return wall, "wall" end
    local last = visited[#visited]
    return last, last and "last" or nil
end

-- the act a lord is told in: where it ended (one lord's tries may run
-- through every act), or where it began with `first`
local function ActOf(acts, boss, first)
    local found
    for _, a in ipairs(acts) do
        for _, b in ipairs(a.bosses) do
            if b == boss then
                if first then return a end
                found = a
            end
        end
    end
    return found
end

local function ActAtTime(acts, t)
    local at = acts[1]
    for _, a in ipairs(acts) do if t >= a.from then at = a end end
    return at
end

-- a moment's act: its lord's (a saved lord may carry no time at all, so
-- time alone cannot place it); the end of a lord where it ended, a fall
-- or a save where it began; a moment with no lord by its time
local ENDS = { firstKill = true, wallBreak = true, wallStand = true, lord = true }
local function MomentAct(acts, m)
    if m.boss then return ActOf(acts, m.boss, not ENDS[m.kind]) end
    return ActAtTime(acts, m.t or 0)
end

local Build
-- The plan of a night; nil (never an error) when its facts cannot be planned
function RP.Build(raid, seed)
    if type(raid) ~= "table" then return nil end
    local ok, plan = pcall(Build, raid, seed)
    if ok then return plan end
    if ns.Debug then ns.Debug("info", "raid plan: " .. tostring(plan)) end
    return nil
end

Build = function(raid, seed)
    local plan = { seed = Num(seed, 0), raid = true, beats = {}, montages = {}, wipes = {} }
    local visited = Visited(raid)
    local total = TotalLords(raid)
    plan.visited = visited
    plan.wall = Wall(visited)
    plan.archetype, plan.newKill = Archetype(raid, visited, plan.wall, total)
    plan.crowd = RP.Crowd(raid.size)
    plan.size = Num(raid.size, 10)
    plan.ending = RP.ENDING[plan.archetype]
    -- a short visit that lost any try is hard-fought, not crisp: its title
    -- and closing come from the hard banks (the shape stays a short wing)
    local lost = 0
    for _, b in ipairs(visited) do lost = lost + (b.wipes or 0) end
    if plan.archetype == "the_short_wing" and lost > 0 then
        plan.hard = true
        plan.ending = RP.HARD_ENDING
    end
    -- (one great foe felled for the first time after being driven back
    -- ends as a breakthrough does)
    if plan.archetype == "the_single_foe" and plan.newKill then plan.ending = RP.ENDING.the_breakthrough end
    local short = plan.archetype == "the_short_wing" or plan.archetype == "the_single_foe"
    plan.budget = {}
    for k, v in pairs(short and RP.BUDGET.short or RP.BUDGET.full) do plan.budget[k] = v end
    plan.budget.min, plan.budget.max = plan.budget.lo, plan.budget.hi

    plan.totalKnown = KnownLords(raid) > 0
    local units = Units(visited, plan.archetype)
    -- (raids are in Alpha: a night's facts may hold what nobody foresaw.
    -- Cutting the acts never throws: a night that cannot be cut is one act)
    local okActs, errActs = pcall(BuildActs, raid, units, plan.archetype, plan.wall, visited, plan)
    if not okActs or type(plan.acts) ~= "table" then
        if ns.Debug then ns.Debug("info", "raid acts: " .. tostring(errActs)) end
        plan.guarded = true
        plan.acts = {}
        if #units > 0 then
            local act = { n = 1, from = Num(units[1].t, 0), to = Num(units[#units].tEnd, Num(units[#units].t, 0)), bosses = {}, units = units,
                key = "act.climb", title = RP.ACT_TITLES["act.climb"] }
            local seen = {}
            for _, u in ipairs(units) do
                if u.boss and not seen[u.boss] then seen[u.boss] = true act.bosses[#act.bosses + 1] = u.boss end
            end
            plan.acts[1] = act
        end
    end
    local okM, moments = pcall(Moments, raid, visited, plan, total)
    plan.moments = okM and moments or {}
    if not okM then plan.guarded = true if ns.Debug then ns.Debug("info", "raid moments: " .. tostring(moments)) end end
    plan.climaxBoss, plan.climaxWhy = Climax(raid, visited, plan.wall, total)
    plan.climaxAct = plan.climaxBoss and ActOf(plan.acts, plan.climaxBoss) or nil

    -- one spotlight in each act: the climax in its own act, else the
    -- heaviest moment there, else the act's last lord
    plan.spots = {}
    local taken = {}
    for _, act in ipairs(plan.acts) do
        local pick
        if act == plan.climaxAct then
            for _, m in ipairs(plan.moments) do
                if m.boss == plan.climaxBoss and (m.kind == "firstKill" or m.kind == "wallBreak" or not pick) then pick = m end
                if pick and pick.kind == "firstKill" then break end
            end
            pick = pick or { kind = "lord", weight = 20, t = plan.climaxBoss.t, boss = plan.climaxBoss }
            pick.climax = true
        else
            for _, m in ipairs(plan.moments) do
                if not taken[m] and MomentAct(plan.acts, m) == act then pick = m break end
            end
            if not pick then
                local lastBoss = act.bosses[#act.bosses]
                if lastBoss then pick = { kind = "lord", weight = 20, t = lastBoss.t, boss = lastBoss } end
            end
        end
        if pick then
            taken[pick] = true
            pick.act = act.n
            act.spot = pick
            plan.spots[#plan.spots + 1] = pick
        end
    end

    -- routine lords of one act (one try, no fall, no first kill, not a
    -- spotlight) are one sentence, however far apart they were met
    local spotBoss = {}
    for _, s in ipairs(plan.spots) do if s.boss then spotBoss[s.boss] = true end end
    for _, act in ipairs(plan.acts) do
        local group = {}
        for _, b in ipairs(act.bosses) do
            if not spotBoss[b] and b.killed and b.wipes == 0 and not b.firstKill and #b.innerFalls == 0 and #b.saves == 0 then
                group[#group + 1] = b
            end
        end
        if #group > 0 then plan.montages[#plan.montages + 1] = { act = act.n, bosses = group } end
        act.montage = #group > 0 and group or nil
    end
    -- every try on one lord is one beat that grows, never a try for each
    for _, b in ipairs(visited) do
        if b.wipes >= 2 then
            plan.wipes[#plan.wipes + 1] = { boss = b, many = b.wipes >= RP.WALL, killed = b.killed, wall = b == plan.wall }
        end
    end
    return plan
end

-- one line per act, for the eval tool and the tests
function RP.Describe(plan)
    local out = { string.format("raid %s: %s, %d acts, %d spotlights, %d montages", plan.crowd or "?", plan.archetype or "?", #plan.acts, #plan.spots, #plan.montages) }
    for _, a in ipairs(plan.acts) do
        local names = {}
        for _, b in ipairs(a.bosses) do names[#names + 1] = tostring(b.name or b.encId) end
        out[#out + 1] = string.format("  act %d %s: %s%s", a.n, a.key, table.concat(names, ", "), a.spot and (" [" .. a.spot.kind .. (a.spot.climax and ", climax" or "") .. "]") or "")
    end
    return table.concat(out, "\n")
end
