local ADDON_NAME, ns = ...

-- =========================================================
-- Repeats (1.1.0): is this raid night a return worth a book?
-- A raid is booked on a first visit, on a new crew, or when the night paid
-- off. The same crew back in the same raid with nothing new waits in the
-- Journal under Not bound (Make the book is still there). Plain facts only:
--   ns.RaidKey(run)             "instance:size", the raid a night belongs to
--   ns.RaidCore(run)            the inner circle of a night, a set of names
--   ns.RaidCoreOverlap(a, b)    0..1, the share of the larger core kept
--   ns.RaidLockoutId(run)       which lockout a night fell in
--   ns.RaidHistory(run)         earlier nights in the same raid, oldest first
--   ns.RaidDelta(run)           what the night added (see below), or nil
--   ns.RaidStampLockout(run)    writes run.lockout (Dev/RAID_CONTRACT.md)
--   ns.RaidWorthBooking(run)    true or false, and why (the book gate)
--   ns.NotBoundFolds()          the Journal's Not bound folds, by place
-- Dungeons (1.1.0): the day's repeat rule lives in Stories/BookOffer.lua;
-- these two are asked inside it, before a repeat is called quiet:
--   ns.DungeonNewCrew(run, savedRunId)   true when less than 75% of the
--                               crew of the visit that set the day is here
--   ns.DungeonPrize(run)        an epic or a set piece won by the recorder
--                               or a friend of the run: { kind = "epic" |
--                               "set", item, who, itemId }, or nil
-- Words for any of it live in the writer and the Journal, never here.
-- =========================================================

-- the share of the larger core that must be the same people for a night
-- to be "the same crew"
ns.RAID_SAME_CREW = 0.75
-- a lockout lasts a week until the raid probe says otherwise (Dev/TIER1_FACTS.md)
ns.RAID_LOCKOUT_SECS = 7 * 86400
ns.RAID_RESET_SLACK = 600      -- two readings of one reset time may differ by this much
-- the inner circle changing by this many people is a payoff on its own
ns.RAID_CORE_CHANGE = 2

local function Low(n)
    if type(n) ~= "string" then return nil end
    n = ns.StripRealm and ns.StripRealm(n) or n
    n = ns.StripHonorRank and ns.StripHonorRank(n) or n
    n = n:match("^%s*(.-)%s*$")
    return n ~= "" and n:lower() or nil
end

local function IsRaidNight(run)
    return type(run) == "table" and run.kind == "raid" and run.isRaid == true
end

function ns.RaidKey(run)
    if type(run) ~= "table" then return nil end
    local where = run.instanceID or run.instanceName or run.zone or run.title
    if where == nil or where == "" then return nil end
    return tostring(where) .. ":" .. tostring(tonumber(run.raidSize) or 0)
end

-- the people a night names: everyone on the roster not held as company
function ns.RaidCore(run)
    local set, n = {}, 0
    local me = Low(run.char) or (ns.Me and Low(ns.Me()))
    for _, p in ipairs(type(run) == "table" and type(run.participants) == "table" and run.participants or {}) do
        local name = Low(type(p) == "table" and p.name or p)
        if name and name ~= me and not (type(p) == "table" and p.tier == "company") and not set[name] then
            set[name] = true
            n = n + 1
        end
    end
    return set, n
end

function ns.RaidCoreOverlap(a, b)
    local na, nb, shared = 0, 0, 0
    for k in pairs(a or {}) do na = na + 1 if b and b[k] then shared = shared + 1 end end
    for _ in pairs(b or {}) do nb = nb + 1 end
    local most = math.max(na, nb)
    if most == 0 then return 1 end   -- two nights alone in the crowd: you are the crew
    return shared / most
end

function ns.RaidLockoutId(run)
    if type(run) ~= "table" then return nil end
    local lk = type(run.lockout) == "table" and run.lockout or nil
    if lk and tonumber(lk.resetT) and tonumber(lk.resetT) > 1000000000 then return tonumber(lk.resetT) end
    local t = tonumber(run.startTime)
    if not t then return nil end
    return math.floor(t / ns.RAID_LOCKOUT_SECS)
end

-- The game's own reset time, when the night kept one (a clock time; an
-- older build wrote a week's number there, which is not one)
local function RealReset(run)
    local lk = type(run) == "table" and type(run.lockout) == "table" and run.lockout or nil
    local r = lk and tonumber(lk.resetT) or nil
    return r and r > 1000000000 and r or nil
end

-- Whether two nights fell in the same lockout. The game's reset time
-- decides where it is known: two nights that share it (it is worked out
-- from "seconds left", so a few minutes apart is the same reset), or a
-- night with none that began in the week before the other's reset. Only
-- where neither kept one, the same seven-day window.
function ns.RaidSameLockout(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    local ra, rb = RealReset(a), RealReset(b)
    if ra and rb then return math.abs(ra - rb) <= ns.RAID_RESET_SLACK end
    local ta, tb = tonumber(a.startTime), tonumber(b.startTime)
    if not (ta and tb) then return false end
    if ra or rb then
        local reset, t = ra or rb, ra and tb or ta
        return t <= reset and t > reset - ns.RAID_LOCKOUT_SECS
    end
    return math.floor(ta / ns.RAID_LOCKOUT_SECS) == math.floor(tb / ns.RAID_LOCKOUT_SECS)
end

-- earlier nights in the same raid (runs and their quiet kin), oldest first
function ns.RaidHistory(run)
    local key, out = ns.RaidKey(run), {}
    if not key then return out end
    local at = tonumber(run.startTime) or math.huge
    for _, adv in ipairs(ns.MyRuns and ns.MyRuns() or {}) do
        if adv ~= run and adv.id ~= run.id and adv.kind == "raid" and not adv.isSimulated
            and (tonumber(adv.startTime) or 0) < at and ns.RaidKey(adv) == key then
            out[#out + 1] = adv
        end
    end
    table.sort(out, function(x, y) return (tonumber(x.startTime) or 0) < (tonumber(y.startTime) or 0) end)
    return out
end

-- the lords a night put down, as a set. By encounter id (a name is secret
-- inside an instance); older runs by the name they kept.
local function Killed(run)
    local set, n = {}, 0
    for id, b in pairs(type(run.bosses) == "table" and run.bosses or {}) do
        if type(b) == "table" and b.killed then set["e" .. tostring(b.encId or id)] = true n = n + 1 end
    end
    if n == 0 then
        for _, x in ipairs(type(run.bossKills) == "table" and run.bossKills or {}) do
            local nm = type(x) == "table" and (x.name or x.boss) or x
            if type(nm) == "string" and nm ~= "" then set["n" .. nm] = true n = n + 1 end
        end
    end
    return set, n
end

-- what a night added over every earlier night in the same raid:
-- { newKill = lords never put down before, further = the lords put down
--   beat the best earlier night, coreChange = people who came or went
--   against the last night, set = a set milestone }. nil when it added nothing.
function ns.RaidDelta(run)
    local history = ns.RaidHistory(run)
    local mine, count = Killed(run)
    local seen, best = {}, 0
    for _, h in ipairs(history) do
        local k, n = Killed(h)
        for id in pairs(k) do seen[id] = true end
        if n > best then best = n end
    end
    local d = { newKill = 0, further = count > best and #history > 0, coreChange = 0,
        set = type(run.setMilestones) == "table" and #run.setMilestones > 0 }
    for id in pairs(mine) do if not seen[id] then d.newKill = d.newKill + 1 end end
    local last = history[#history]
    if last then
        local a, b = ns.RaidCore(run), ns.RaidCore(last)
        for k in pairs(a) do if not b[k] then d.coreChange = d.coreChange + 1 end end
        for k in pairs(b) do if not a[k] then d.coreChange = d.coreChange + 1 end end
    end
    if d.newKill == 0 and not d.further and d.coreChange < ns.RAID_CORE_CHANGE and not d.set then return nil end
    d.coreChange = d.coreChange >= ns.RAID_CORE_CHANGE and d.coreChange or 0
    return d
end

-- run.lockout = { resetT, visitNum, prevBookId, prevFurthestBoss } (the
-- Return opening reads it). Fills only what is missing; safe to repeat.
function ns.RaidStampLockout(run)
    if type(run) ~= "table" then return nil end
    local lk = type(run.lockout) == "table" and run.lockout or {}
    run.lockout = lk
    -- (resetT is only ever the game's own reset time, written at capture; it is never made up here)
    local history = ns.RaidHistory(run)
    local same = 0
    for _, h in ipairs(history) do
        if ns.RaidSameLockout(h, run) then same = same + 1 end
    end
    lk.visitNum = lk.visitNum or (same + 1)
    local prev = history[#history]
    if prev then
        local st = ns.StoryForRun and ns.StoryForRun(prev.id)
        lk.prevBookId = lk.prevBookId or (st and st.id) or nil
        if lk.prevFurthestBoss == nil then
            local _, n = Killed(prev)
            lk.prevFurthestBoss = n
        end
    end
    return lk
end

-- the book gate (Stories/BookOffer.lua ns.RegisterBookGate)
function ns.RaidWorthBooking(run)
    if not IsRaidNight(run) then return true, "raid_told" end   -- older raids keep their telling
    if ns.RunOrigin and ns.RunOrigin(run) == "hand" then return true, "raid_hand" end
    ns.RaidStampLockout(run)
    local history = ns.RaidHistory(run)
    if #history == 0 then return true, "raid_first" end
    local mine = ns.RaidCore(run)
    local best = 0
    for _, h in ipairs(history) do best = math.max(best, ns.RaidCoreOverlap(mine, (ns.RaidCore(h)))) end
    if best < ns.RAID_SAME_CREW then return true, "raid_new_crew" end
    if ns.RaidDelta(run) then return true, "raid_payoff" end
    if ns.RaidSameLockout(history[#history], run) then return false, "raid_same_lockout" end
    return false, "raid_repeat_quiet"
end
if ns.RegisterBookGate then ns.RegisterBookGate("raid", ns.RaidWorthBooking) end

-- ---------------------------------------------------------------
-- Dungeons: a repeat inside the day is still a book with a new crew, or
-- when a prize dropped (the endgame rulings B1 and B4)
-- ---------------------------------------------------------------
-- the visit whose book set the day's clock, or that book when the run is gone
local function SavedVisit(runId)
    if not runId then return nil end
    return (ns.FindAdventure and ns.FindAdventure(runId)) or (ns.StoryForRun and ns.StoryForRun(runId)) or nil
end

function ns.DungeonNewCrew(run, savedRunId)
    local prev = SavedVisit(savedRunId)
    if type(run) ~= "table" or type(prev) ~= "table" or prev == run then return false end
    return ns.RaidCoreOverlap((ns.RaidCore(run)), (ns.RaidCore(prev))) < ns.RAID_SAME_CREW
end

ns.PRIZE_QUALITY = 4    -- epic and above

-- whether a looter's name is the recorder or one of the run's people (a
-- loot line may name only the first name)
local function OfTheRun(run, who)
    who = Low(who)
    if not who then return false end
    local me = Low(run.char) or (ns.Me and Low(ns.Me()))
    local core = ns.RaidCore(run)
    if core[who] or who == me then return true end
    local first = who:match("^(%S+)")
    if me and me:match("^(%S+)") == first and not who:find(" ", 1, true) then return true end
    if not who:find(" ", 1, true) then
        for k in pairs(core) do if k:match("^(%S+)") == first then return true end end
    end
    return false
end

local function IsSetPiece(e)
    if e.isSetPiece then return true end
    if not ns.ItemSetOf then return false end
    local ok, id = pcall(ns.ItemSetOf, e.link or e.id)
    return ok and id ~= nil
end

function ns.DungeonPrize(run)
    if type(run) ~= "table" then return nil end
    local epic
    for _, e in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        if type(e) == "table" and OfTheRun(run, e.looter) then
            local item = type(e.plain) == "string" and e.plain:gsub("^%[", ""):gsub("%]$", "") or nil
            if (e.id or e.link) and IsSetPiece(e) then
                return { kind = "set", item = item, who = e.looter, itemId = e.id }
            end
            if not epic and (tonumber(e.q) or 0) >= ns.PRIZE_QUALITY then
                epic = { kind = "epic", item = item, who = e.looter, itemId = e.id }
            end
        end
    end
    return epic
end

-- The Journal's Not bound folds: this character's quiet recordings with no
-- book, by place, newest fold first: { place, count, lastAt, ids, kind }.
-- (The Journal words it: "Stratholme, 11 quiet runs, last 2 hours ago".)
-- 1.1.0: a repeat that a prize made a book stands in its place's fold
-- too: made = { { id, at, kind, who, item } }, newest first (a fold may
-- hold only these, count 0).
function ns.NotBoundFolds()
    local by, order = {}, {}
    local function Fold(adv)
        local place = adv.instanceName or adv.zone or adv.title or ""
        local f = by[place]
        if not f then
            f = { place = place, count = 0, lastAt = 0, ids = {}, kind = adv.kind, made = {} }
            by[place] = f
            order[#order + 1] = f
        end
        return f
    end
    for _, adv in ipairs(ns.MyRuns and ns.MyRuns() or {}) do
        local at = tonumber(adv.endTime) or tonumber(adv.startTime) or 0
        if adv.capture == "quiet" and not (ns.RunHasStory and ns.RunHasStory(adv)) then
            local f = Fold(adv)
            f.count = f.count + 1
            f.ids[#f.ids + 1] = adv.id
            f.lastAt = math.max(f.lastAt, at)
        elseif type(adv.prize) == "table" and adv.capture == "kept" and ns.RunHasStory and ns.RunHasStory(adv) then
            local f = Fold(adv)
            f.made[#f.made + 1] = { id = adv.id, at = at, kind = adv.prize.kind, who = adv.prize.who, item = adv.prize.item }
            f.lastAt = math.max(f.lastAt, at)
        end
    end
    for _, f in ipairs(order) do table.sort(f.made, function(a, b) return a.at > b.at end) end
    table.sort(order, function(a, b) return a.lastAt > b.lastAt end)
    return order
end
