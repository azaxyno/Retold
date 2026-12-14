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
        if s.beforeLord and s.beforeLord ~= "" and s.who then
            local mine = ctx.me and (ns.SameCharacter(s.who, ctx.me) or First(s.who) == First(ctx.me))
            local who = (not mine) and Rc.Member(story, s.who) or nil
            -- (the player's own first; a friend only a companion, kept or in two books or more)
            if mine and not (pick and pick.mine) then pick = { s = s, mine = true }
            elseif who and not pick and ctx.known(who) then pick = { s = s, who = who } end
        end
    end
    if not pick then return {} end
    local s = pick.s
    local m = { tier = "silver", id = "step|" .. tostring(pick.who or "me"):lower() .. "|" .. tostring(s.n), group = pick.mine and "step.before.own" or "step.before",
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
