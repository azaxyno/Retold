local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.3, Recall R4): the shape of a run
-- One job: the writer's own reading of a run (NarratorMoments M.Read and
-- the signals of NarratorSignals) made available to memories, and the
-- memories that stand on it.
--
--   Rc.Shape(story, run)  what the signals read of the run, or nil: only
--                         with the switch on (Rc.On) and the recording
--                         still on this PC. Read once a session a book
--                         (Rc.shapes, cleared with Rc.Reset); the cost of
--                         each read is kept in Rc.shapeCost and said in
--                         the debug log.
--   Rc.WallWon(m, story, run, ctx)
--                         a lord who turned you back and fell after
--                         (the "wall" kind's wall.won, RecallKinds.lua)
--                         told with the grudge's facts: how many tries
--                         (two or more), a clean win, talk on the way
--                         back before a clean win.
--
-- The kinds:
--   "clutch"   a lord fell with two of the party down or more in that
--              fight, or half the party by count ("clutch.half"). Never
--              from a party under RECALL.clutchMinParty (one down of two is
--              no "half the company"); a raid night only as clutch.half
--              (two of twenty down is an ordinary night there).
--   "marathon" a dungeon of the slowest pace (the pace signal), told up
--              to the last lord who fell. Never a raid night (every
--              raid night is long).
--   "step"     a step up within two minutes before a lord's fight: the
--              player's own, or a companion's.
-- Each foe here is a lord (a fight the game opened as an encounter), so
-- it is said by his bare name, as the wall's memory says it.
-- Facts only, counted from the log; nothing is saved or sent. Off, each
-- returns nothing and wall.won is the 1.2.0 memory byte for byte.
-- =========================================================
local RECALL = ns.RECALL
local Rc = ns.recall
local First = Rc.First

-- how many tries, as the memory says it ({n} of wall.won.tries); past
-- the list, the last word
RECALL.times = { [2] = "twice", [3] = "three times", [4] = "four times", [5] = "five times", more = "many times" }
-- (the author 13 Dec, 362) the smallest party a clutch memory is told of
RECALL.clutchMinParty = 3

Rc.shapes = {}                                  -- story id -> { n = lines, shape = table | false }
Rc.shapeCost = { books = 0, ms = 0, max = 0 }   -- the reads of this session

local function Clock()
    local fn = debugprofilestop
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn)
    return ok and tonumber(v) or nil
end

local function Lines(run)
    return #(type(run.fullTimeline) == "table" and run.fullTimeline or {})
end

-- the few facts memories need, copied out so the writer's whole reading
-- is not kept for the session
local function Copy(read, sig)
    local H = read.happened or {}
    local kills = {}
    for _, k in ipairs(H.kills or {}) do kills[#kills + 1] = { foe = k.foe, t = tonumber(k.t) } end
    local enc = {}
    for _, s in ipairs(sig.ctx and sig.ctx.enc or {}) do enc[#enc + 1] = { foe = s.foe, from = tonumber(s.from), to = tonumber(s.to), won = s.won } end
    local deaths = {}
    for _, d in ipairs(sig.ctx and sig.ctx.deaths or {}) do deaths[#deaths + 1] = { who = d.who, t = tonumber(d.t) or 0 } end
    local f = sig.facts or {}
    return { on = sig.on or {}, grudge = f.grudge or {}, pace = f.pace or {}, steps = f.steps or {},
        kills = kills, enc = enc, deaths = deaths, world = read.world and true or false }
end

function Rc.Shape(story, run)
    if not (Rc.On() and type(story) == "table" and type(run) == "table") then return nil end
    local M, Sig = ns.narratorMoments, ns.narratorSignals
    if not (M and M.Read and Sig and Sig.Read) then return nil end
    local key, n = tostring(story.id), Lines(run)
    local c = Rc.shapes[key]
    if c and c.n == n then return c.shape or nil end
    local t0 = Clock()
    local ok, shape = pcall(function()
        local read = M.Read(run)
        return Copy(read, Sig.Read(read))
    end)
    if not ok then ns.Debug("error", "memory shape of a book: " .. tostring(shape)) end
    Rc.shapes[key] = { n = n, shape = ok and type(shape) == "table" and shape or false }
    local t1 = Clock()
    if t0 and t1 then
        local ms = t1 - t0
        local cost = Rc.shapeCost
        cost.books, cost.ms = cost.books + 1, cost.ms + ms
        if ms > cost.max then cost.max = ms end
        -- (said once a draw, not once a book: Rc.ShapeNote)
        cost.walk, cost.walkMs = (cost.walk or 0) + 1, (cost.walkMs or 0) + ms
        if ms > (cost.walkMax or 0) then cost.walkMax = ms end
    end
    return Rc.shapes[key].shape or nil
end

-- One line in the debug log for a whole draw, however many books it read
-- (a Preview on a long shelf reads many): counts and milliseconds, no names.
function Rc.ShapeNote()
    local cost = Rc.shapeCost
    if (cost.walk or 0) > 0 then
        ns.Debug("recall", string.format("memory shapes read: %d books in %.1f ms, the slowest %.1f ms (%d books this session, %.0f ms in all)",
            cost.walk, cost.walkMs or 0, cost.walkMax or 0, cost.books, cost.ms))
    end
    cost.walk, cost.walkMs, cost.walkMax = nil, nil, nil
end

-- (the shapes are read anew with the memories: Rc.Reset, RecallBooks.lua)

local function NumberWord(n)
    local num = ns.NarratorLexicon and ns.NarratorLexicon().numberWord or {}
    return num[tonumber(n) or 0] or tostring(n)
end

-- ---------------------------------------------------------
-- wall.won with the grudge's facts
-- ---------------------------------------------------------
function Rc.WallWon(m, story, run, ctx)
    local sh = Rc.Shape(story, run)
    local g = sh and sh.on.grudge and sh.grudge
    if not (g and g.foe and g.foe == m.slots.foe) then return end
    -- (the tries the memory tells are the falls of the whole party to him
    -- in this log: the signal's count also holds resets, where nobody fell)
    local lost = 0
    for _, e in ipairs(ctx.events or {}) do
        if e.kind == "wipe" and e.foe == m.slots.foe then lost = lost + 1 end
    end
    if g.clean and (tonumber(g.wayTalk) or 0) > 0 then
        m.group = "wall.won.talk"
        m.facts.clean, m.facts.wayTalk = true, true
    elseif lost >= 2 then
        m.group = "wall.won.tries"
        m.facts.n, m.slots.n = true, RECALL.times[lost] or RECALL.times.more
    elseif g.clean then
        m.group = "wall.won.clean"
        m.facts.clean = true
    end
end

-- ---------------------------------------------------------
-- clutch: a lord fell with the party half down
-- ---------------------------------------------------------
ns.RegisterRecallKind("clutch", { read = function(story, run, ctx)
    local sh = Rc.Shape(story, run)
    local size = ctx.size or 0
    if not sh or sh.world or size < RECALL.clutchMinParty then return {} end
    -- (361) a raid night: only half the company down counts
    local raid = ns.IsRaidNight and ns.IsRaidNight(story) and true or false
    local best
    for _, s in ipairs(sh.enc) do
        if s.won and s.foe and s.foe ~= "" and s.from and s.to then
            -- (who was down when it fell: a fall inside the fight, each person once)
            local fell, n = {}, 0
            for _, d in ipairs(sh.deaths) do
                local who = tostring(d.who or ""):lower()
                if who ~= "" and d.t >= s.from - 5 and d.t <= s.to and not fell[who] then fell[who], n = true, n + 1 end
            end
            local half = n * 2 >= size
            if (half or (n >= 2 and not raid)) and (not best or n >= best.n) then best = { foe = s.foe, n = n, half = half } end
        end
    end
    if not best then return {} end
    local m = { tier = best.half and "gold" or "silver", id = "clutch|" .. best.foe, group = best.half and "clutch.half" or "clutch.some",
        facts = { foe = true, clutch = true, half = best.half or nil, n = best.n >= 2 or nil },
        slots = { foe = best.foe, n = NumberWord(best.n) }, moment = { words = { best.foe } } }
    return { m }
end })

-- ---------------------------------------------------------
-- marathon: the slowest road through a dungeon, to the last lord
-- ---------------------------------------------------------
ns.RegisterRecallKind("marathon", { read = function(story, run, ctx)
    if story.kind ~= "dungeon" or (ns.IsRaidNight and ns.IsRaidNight(story)) then return {} end
    local sh = Rc.Shape(story, run)
    if not (sh and sh.on.pace and sh.pace.pace == "marathon") then return {} end
    local last = sh.kills[#sh.kills]
    local foe = last and last.foe
    if not foe or foe == "" then return {} end
    return { { tier = "silver", id = "marathon", group = "marathon", facts = { long = true, foe = true },
        slots = { foe = foe }, moment = { words = { foe } } } }
end })

-- ---------------------------------------------------------
-- step: a step up right before a lord's fight
-- ---------------------------------------------------------
ns.RegisterRecallKind("step", { read = function(story, run, ctx)
    local sh = Rc.Shape(story, run)
    if not sh then return {} end
    local pick
    for _, s in ipairs(sh.steps.list or {}) do
        -- (1.4, Recall 2.0, A-Q7) a step taken between a lord's pull and his
        -- fall counts too ("during"); any other step is no memory of its own
        local during
        if not (s.beforeLord and s.beforeLord ~= "") and tonumber(s.t) then
            for _, e in ipairs(sh.enc or {}) do
                if e.foe and e.foe ~= "" and e.from and e.to and s.t >= e.from and s.t <= e.to then during = e.foe break end
            end
        end
        if (s.beforeLord and s.beforeLord ~= "" or during) and s.who then
            s = setmetatable({ during = during, beforeLord = s.beforeLord ~= "" and s.beforeLord or during }, { __index = s })
            local mine = ctx.me and (ns.SameCharacter(s.who, ctx.me) or First(s.who) == First(ctx.me))
            local who = (not mine) and Rc.Member(story, s.who) or nil
            -- (the player's own first; a friend only a companion, kept or in two books or more)
            if mine and not (pick and pick.mine) then pick = { s = s, mine = true }
            elseif who and not pick and ctx.known(who) then pick = { s = s, who = who } end
        end
    end
    if not pick then return {} end
    local s = pick.s
    local m = { tier = "silver", id = "step|" .. tostring(pick.who or "me"):lower() .. "|" .. tostring(s.n),
        group = (s.during and (pick.mine and "step.during.own" or "step.during")) or (pick.mine and "step.before.own" or "step.before"),
        facts = { step = true, foe = true, who = (not pick.mine) or nil }, who = pick.who, person = pick.who,
        slots = { foe = s.beforeLord }, moment = { words = { s.beforeLord }, level = tonumber(s.n) } }
    return { m }
end })

-- the thoughts and the short forms these share with another group
RECALL.thoughtOf = RECALL.thoughtOf or {}
for _, g in ipairs({ "wall.won.clean", "wall.won.tries", "wall.won.talk" }) do RECALL.thoughtOf[g] = "wall.won" end
RECALL.thoughtOf["clutch.some"], RECALL.thoughtOf["clutch.half"] = "clutch", "clutch"
RECALL.shortBack = RECALL.shortBack or {}
for _, g in ipairs({ "wall.won.clean", "wall.won.tries", "wall.won.talk" }) do RECALL.shortBack[g] = "wall.won" end

-- ---------------------------------------------------------
-- closest (1.4, Recall 2.0, A-Q8 with the tank addendum): someone came
-- within a breath of falling against a lord and stood. Read from the
-- run's Full Log ([DANGER] and [SAVED], ns.narrator.Events); only when
-- the log is gone, from the run's own fact run.nearest. No recording
-- change. Keyed "closest" (the solo road's "close_call" is another thing).
--   * a lord's fight only: the foe is a lord, or the moment falls between
--     a lord's pull and his end;
--   * role-aware: whoever holds the front (the TANK role, or a warrior
--     when the book knows no role) must drop to RECALL.closest.tank or
--     lower, everyone else to RECALL.closest.other (a tank's routine dip
--     is never a memory, and never hides a real save of someone else);
--   * one who fell later in that fight came back from nothing: no memory;
--   * "extreme": at RECALL.closest.extreme or lower, or saved while some
--     of the party already lay down in that fight (the reunion's rung two);
--   * a save with a healer's name is told around the healer.
-- Facts only; nothing is saved or sent.
-- ---------------------------------------------------------
RECALL.closest = { tank = 6, other = 12, extreme = 5 }

local function IsMeIn(ctx, name)
    return ctx.me and name and (ns.SameCharacter(name, ctx.me) or First(name) == First(ctx.me)) or false
end

function Rc.Closest(story, run, ctx)
    if ctx.closest then return ctx.closest end
    local out = {}
    ctx.closest = out
    if not Rc.On() then return out end
    local ev = ctx.events or {}
    -- the lords' fights of the run: pull to fall, a fall of the party or a reset
    local fights, open = {}, {}
    for _, e in ipairs(ev) do
        if e.kind == "engage" and e.foe and e.foe ~= "" and e.t then
            open[e.foe] = { foe = e.foe, from = e.t }
        elseif (e.kind == "bosskill" or e.kind == "wipe" or e.kind == "reset") and e.foe and open[e.foe] and e.t then
            open[e.foe].to = e.t
            fights[#fights + 1] = open[e.foe]
            open[e.foe] = nil
        end
    end
    local function FightAt(t, foe)
        for _, f in ipairs(fights) do
            if t and t >= f.from - 1 and t <= (f.to or t) + 1 and (not foe or foe == f.foe) then return f end
        end
        if foe and Rc.IsLord(foe, story, ev) then return { foe = foe, from = (t or 0) - 600, to = (t or 0) + 60 } end
        return nil
    end
    -- who holds the front
    local tanks, roles = {}, false
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        if type(p) == "table" and type(p.name) == "string" then
            local r = tostring(p.role or ""):upper()
            if r == "TANK" then tanks[p.name:lower()] = true end
            if r == "TANK" or r == "HEALER" or r == "DAMAGER" then roles = true end
        end
    end
    if not roles then
        for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
            if type(p) == "table" and type(p.name) == "string" and tostring(p.classFile or ""):upper() == "WARRIOR" then tanks[p.name:lower()] = true end
        end
    end
    local function Full(name) return name and (Rc.Member(story, name) or name) or nil end
    local B = RECALL.closest
    local byWho = {}
    local function Note(who, pct, by, foe, t, saved)
        who = Full(who)
        if not who or not pct then return end
        local f = FightAt(t, foe)
        if not f then return end
        local tank = tanks[who:lower()] and true or false
        if pct > (tank and B.tank or B.other) then return end
        -- (stood: no fall of theirs later in that fight)
        local down = 0
        for _, e in ipairs(ev) do
            if e.kind == "death" and e.t and t and e.t >= f.from - 1 and e.t <= (f.to or e.t) + 1 then
                local d = Full(e.who)
                if d and d:lower() == who:lower() and e.t >= t then return end
                if d and d:lower() ~= who:lower() and e.t < t then down = down + 1 end
            end
        end
        by = Full(by)
        if by and by:lower() == who:lower() then by = nil end
        local c = { who = who, pct = pct, by = by, foe = f.foe, t = t, tank = tank, saved = saved or nil,
            extreme = (pct <= B.extreme or down > 0) or nil }
        -- one call a person a fight: the save over the dip, the lower over the higher
        local key = who:lower() .. "|" .. f.foe .. "|" .. tostring(f.from)
        local had = byWho[key]
        if not had or (c.by and not had.by) or ((c.by ~= nil) == (had.by ~= nil) and c.pct < had.pct) then
            if had then for i, x in ipairs(out) do if x == had then table.remove(out, i) break end end end
            byWho[key] = c
            out[#out + 1] = c
        end
    end
    for _, e in ipairs(ev) do
        if e.kind == "saved" then Note(e.who, tonumber(e.pct), e.by, e.foe, e.t, true)
        elseif e.kind == "danger" then Note(e.who, tonumber(e.pct), nil, nil, e.t, false) end
    end
    -- (no Full Log: the run's own fact, the same bars)
    if #ev == 0 and type(run) == "table" and type(run.nearest) == "table" then
        local n = run.nearest
        if n.foe and Rc.IsLord(n.foe, story, ev) then
            local who = Full(n.who)
            local tank = who and tanks[who:lower()] or false
            local pct = tonumber(n.pct)
            if who and pct and pct <= (tank and B.tank or B.other) then
                local by = Full(n.by)
                out[#out + 1] = { who = who, pct = pct, by = (by and by:lower() ~= who:lower()) and by or nil, foe = n.foe, tank = tank,
                    extreme = pct <= B.extreme or nil }
            end
        end
    end
    -- the strongest first: an extreme one, a save with a healer's name, a non-tank, the lowest
    table.sort(out, function(a, b)
        if (a.extreme ~= nil) ~= (b.extreme ~= nil) then return a.extreme ~= nil end
        if (a.by ~= nil) ~= (b.by ~= nil) then return a.by ~= nil end
        if a.tank ~= b.tank then return not a.tank end
        if a.pct ~= b.pct then return a.pct < b.pct end
        return (a.t or 0) < (b.t or 0)
    end)
    return out
end

-- The memory of one close call: its group, facts, slots and whose it is
function Rc.ClosestMemory(c, story, ctx, idPrefix)
    local meWho, meBy = IsMeIn(ctx, c.who), c.by and IsMeIn(ctx, c.by)
    local group, slots = nil, { foe = c.foe }
    local facts = { foe = true, closest = true }
    local person
    if c.by and meWho then
        group, slots.saver, facts.saver, person = "closest.savedYou", First(c.by), true, c.by
    elseif c.by and meBy then
        group, facts.who, person = "closest.youSaved", true, c.who
    elseif c.by then
        group, slots.saver, facts.saver, facts.who, person = "closest.saved", First(c.by), true, true, c.by
    elseif meWho then
        group = "closest.own"
    else
        group, facts.who, person = "closest.plain", true, c.who
    end
    return { tier = c.extreme and "gold" or "silver", id = (idPrefix or "closest") .. "|" .. tostring(c.who):lower() .. "|" .. tostring(c.foe),
        who = (not meWho) and c.who or nil, person = person, group = group, facts = facts, slots = slots,
        extreme = c.extreme, moment = { words = { c.foe, First(c.who) } } }
end

ns.RegisterRecallKind("closest", { read = function(story, run, ctx)
    if not Rc.On() then return {} end
    local c = Rc.Closest(story, run, ctx)[1]
    if not c then return {} end
    return { Rc.ClosestMemory(c, story, ctx) }
end })
