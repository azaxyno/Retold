local ADDON_NAME, ns = ...

-- =========================================================
-- The Road (1.0): every step your characters grew, and the companions
-- you kept, as plain facts (RoadEvents.lua sees them happen). Kept also
-- while nothing records, unless Options turns "Keep my road" off.
--
--   RetoldDB.road[name] = {
--     mine = true             one of your own characters (else a companion,
--                             kept under the companion's key)
--     seen = 31, seenAt = t   a companion's last known level (never counted
--                             the first time it is seen)
--     levels = { [20] = entry, ... }
--   }
--   entry = { t, zone, sub, with = { names }, run = run id, after =
--             { kind = "quest" | "boss" | "fall" | "place" | "fight",
--               name }, look = (your look, as a run keeps it),
--             apart = true and from = 30 (a companion who grew while you
--             were apart: only the level and the day are known) }
--
-- Nothing here is worded for a reader: the book (the built-in writer),
-- the card, the map and the Journal word it, through ns.Say for a level.
-- =========================================================

ns.ROAD_STEP = 10      -- every tenth level is a milestone
ns.ROAD_LOOKBACK = 30 * 86400  -- a first book looks this far back for
                               -- growth while nothing recorded

local function Now() return time and time() or 0 end

local function Store()
    if type(RetoldDB) ~= "table" then return {} end
    RetoldDB.road = type(RetoldDB.road) == "table" and RetoldDB.road or {}
    return RetoldDB.road
end

function ns.IsMilestone(level)
    level = tonumber(level)
    return level ~= nil and level > 0 and level % ns.ROAD_STEP == 0
end

-- The chapter emblem of each milestone (a key of Media/Emblems): the
-- Road page, the book's milestone beat and the map read it from here
ns.MILESTONE_EMBLEMS = { [10] = "travel", [20] = "map", [30] = "mountains", [40] = "flight", [50] = "victory", [60] = "crown" }
function ns.MilestoneEmblem(level)
    level = tonumber(level)
    if not ns.IsMilestone(level) then return nil end
    return ns.MILESTONE_EMBLEMS[level] or "default"
end

-- The key someone's road is kept under: the name as given for your own
-- character, the companion's key for a companion; any case
local function Find(name)
    if type(name) ~= "string" or name == "" then return nil end
    local road = Store()
    if road[name] then return name end
    local low = name:lower()
    for k in pairs(road) do if type(k) == "string" and k:lower() == low then return k end end
    return nil
end

-- Someone's road table (made when `create`), and its key
function ns.RoadTable(name, create)
    local key = Find(name)
    local road = Store()
    if not key and create and type(name) == "string" and name ~= "" then
        key = name
        road[key] = { levels = {} }
    end
    local r = key and road[key]
    if type(r) == "table" then r.levels = type(r.levels) == "table" and r.levels or {} end
    return r, key
end

-- Keeps one step of someone's road. info: the entry's facts. Returns the
-- entry, or nil when the road is off or the step is already kept.
function ns.KeepRoadStep(name, level, info, mine)
    level = tonumber(level)
    if not ns.Get("keepRoad") or not level or level < 2 then return nil end
    local r, key = ns.RoadTable(name, true)
    if not r then return nil end
    if mine then r.mine = true end
    if r.levels[level] then return nil end
    local e = {}
    for k, v in pairs(info or {}) do e[k] = v end
    e.t = tonumber(e.t) or Now()
    r.levels[level] = e
    if not r.seen or level > r.seen then r.seen, r.seenAt = level, e.t end
    ns.Debug("info", string.format("road: %s grew to %d%s", tostring(key), level, e.apart and " (apart)" or ""))
    ns.Notify("roadChanged", key, level)
    return e
end

-- Someone's road in order: { { level, entry }, ... }
function ns.RoadOf(name)
    local r = ns.RoadTable(name)
    local out = {}
    for lv, e in pairs(r and r.levels or {}) do
        if tonumber(lv) and type(e) == "table" then out[#out + 1] = { level = tonumber(lv), entry = e } end
    end
    table.sort(out, function(a, b) return a.level < b.level end)
    return out
end

function ns.RoadEntry(name, level)
    local r = ns.RoadTable(name)
    return r and r.levels[tonumber(level) or -1] or nil
end

-- =========================================================
-- What the road says about one step, for the card and the Road page:
-- ns.LevelSummary(name, level) -> {
--   level, entry, prev (the level before, if kept),
--   since = { runs, evenings, errands, foes, bosses = { names }, falls,
--             people = { names } }  (the recorded runs between the two
--             steps; play that was not recorded only shows where and when)
--   learned = { { what, where } }   (what came from a trainer after it,
--                                    before the next step)
-- } or nil
-- =========================================================
local function RunsOf(name)
    local out = {}
    for _, adv in ipairs(type(RetoldDB) == "table" and type(RetoldDB.adventures) == "table" and RetoldDB.adventures or {}) do
        if type(adv) == "table" and tonumber(adv.startTime) then out[#out + 1] = adv end
    end
    local live = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if live then out[#out + 1] = live end
    table.sort(out, function(a, b) return a.startTime < b.startTime end)
    return out
end

local function Took(adv, name)
    if ns.SameCharacter(ns.OwnerOf(adv), name) then return true end
    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
        local n = type(p) == "table" and p.name or p
        if ns.SameCharacter(n, name) then return true end
    end
    return false
end

local function Day(t) return date and date("%Y-%m-%d", t) or tostring(math.floor(t / 86400)) end

function ns.LevelSummary(name, level)
    level = tonumber(level)
    local r = ns.RoadTable(name)
    local e = r and level and r.levels[level]
    if not e then return nil end
    local road = ns.RoadOf(name)
    local prev, nextT
    for _, s in ipairs(road) do
        if s.level < level then prev = s end
        if s.level > level and not nextT then nextT = s.entry.t end
    end
    local t0 = prev and prev.entry.t or 0
    local since = { runs = 0, evenings = 0, errands = 0, foes = 0, bosses = {}, falls = 0, people = {} }
    local days, seenBoss, seenWho = {}, {}, {}
    local learned = {}
    for _, adv in ipairs(RunsOf(name)) do
        local s = adv.startTime
        if Took(adv, name) and s >= t0 and s <= e.t then
            since.runs = since.runs + 1
            local d = Day(s)
            if not days[d] then days[d] = true since.evenings = since.evenings + 1 end
            since.errands = since.errands + (tonumber(adv.questsDone) or 0)
            since.foes = since.foes + (tonumber(adv.foesDefeated) or 0)
            since.falls = since.falls + (tonumber(adv.deaths) or 0)
            for _, b in ipairs(type(adv.bossKills) == "table" and adv.bossKills or {}) do
                if type(b) == "string" and not seenBoss[b] then seenBoss[b] = true since.bosses[#since.bosses + 1] = b end
            end
            for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
                local n = type(p) == "table" and p.name or p
                if type(n) == "string" and not ns.SameCharacter(n, name) and not seenWho[n:lower()] then
                    seenWho[n:lower()] = true
                    since.people[#since.people + 1] = n
                end
            end
        end
        -- what a trainer taught after this step (Classic and Forever teach
        -- new spells at the trainer, not with the level)
        if r.mine and ns.SameCharacter(ns.OwnerOf(adv), name) and s >= e.t and (not nextT or s < nextT) then
            for _, m in ipairs(type(adv.milestones) == "table" and adv.milestones or {}) do
                local what = type(m) == "string" and (m:match("learned a new spell: (.+)$") or m:match("learned a new ability: (.+)$"))
                if what and #learned < 6 then learned[#learned + 1] = { what = what, where = adv.zone or adv.title } end
            end
        end
    end
    return { level = level, entry = e, prev = prev and prev.level or nil, since = since, learned = learned }
end

-- =========================================================
-- Growth while nothing recorded: for a run, the steps its owner and its
-- companions took since the run before it (yours) or since you were last
-- together (a companion, whose steps apart are all that is known).
-- ns.RoadOffRecord(adv) -> { { who, mine, from, to, milestones = { 20 } } }
-- The Full Log header says it for the AI (rule 6 of GROWING STRONGER),
-- and the built-in writer opens the book with it.
-- =========================================================
local function Before(adv, test)
    local start = tonumber(adv.startTime) or 0
    local best
    for _, a in ipairs(RunsOf(nil)) do
        if a ~= adv and a.startTime < start and test(a) then
            local stop = tonumber(a.endTime) or (a.startTime + (tonumber(a.duration) or 0))
            if not best or stop > best then best = stop end
        end
    end
    return best
end

local function Steps(name, from, to, onlyApart)
    local out, low, high = {}, nil, nil
    for _, s in ipairs(ns.RoadOf(name)) do
        local e = s.entry
        if e.t > from and e.t < to and not e.run and (not onlyApart or e.apart) then
            out[#out + 1] = s.level
            low = math.min(low or s.level, (tonumber(e.from) or (s.level - 1)))
            high = math.max(high or s.level, s.level)
        end
    end
    return out, low, high
end

-- The steps someone took in a row while nothing was recording, ending
-- at `level` (the step an off-record mark of a book names), for its card:
-- ns.RoadStretch(name, level) -> { from, to, steps, days, first, last,
--   places = { zones, in the order walked }, with = { names }, apart,
--   learned = { { what, where } } } or nil when that step was recorded
-- in a run or is not kept. Plain facts; the card words them.
function ns.RoadStretch(name, level)
    level = tonumber(level)
    local r = ns.RoadTable(name)
    local e = r and level and r.levels[level]
    if type(e) ~= "table" or e.run or not tonumber(e.t) then return nil end
    -- (back to the end of the recorded run before it)
    local t0 = e.t - ns.ROAD_LOOKBACK
    for _, a in ipairs(RunsOf(name)) do
        if Took(a, name) and a.startTime < e.t then
            local stop = tonumber(a.endTime) or (a.startTime + (tonumber(a.duration) or 0))
            if stop > t0 and stop <= e.t then t0 = stop end
        end
    end
    local steps = {}
    for _, s in ipairs(ns.RoadOf(name)) do
        local x = s.entry
        if s.level <= level and tonumber(x.t) and x.t > t0 and x.t <= e.t and not x.run then steps[#steps + 1] = s end
    end
    table.sort(steps, function(a, b) return a.level < b.level end)
    if #steps == 0 then return nil end
    local out = { to = level, steps = #steps, days = 0, places = {}, with = {}, learned = {}, apart = e.apart and true or nil,
        first = steps[1].entry.t, last = e.t }
    out.from = tonumber(steps[1].entry.from) or (steps[1].level - 1)
    local days, seenPlace, seenWho = {}, {}, {}
    for _, s in ipairs(steps) do
        local x = s.entry
        local d = Day(x.t)
        if not days[d] then days[d] = true out.days = out.days + 1 end
        if type(x.zone) == "string" and x.zone ~= "" and not seenPlace[x.zone] then
            seenPlace[x.zone] = true
            out.places[#out.places + 1] = x.zone
        end
        for _, n in ipairs(type(x.with) == "table" and x.with or {}) do
            if type(n) == "string" and not seenWho[n:lower()] then
                seenWho[n:lower()] = true
                out.with[#out.with + 1] = n
            end
        end
        local sum = s.level < level and ns.LevelSummary(name, s.level)
        for _, l in ipairs(sum and sum.learned or {}) do
            if #out.learned < 6 then out.learned[#out.learned + 1] = l end
        end
    end
    return out
end

local function Milestones(from, to)
    local m = {}
    for lv = (from or 0) + 1, to or 0 do if ns.IsMilestone(lv) then m[#m + 1] = lv end end
    return m
end

function ns.RoadOffRecord(adv)
    if type(adv) ~= "table" or not tonumber(adv.startTime) then return {} end
    local out = {}
    local start = adv.startTime
    local owner = ns.OwnerOf(adv)
    if owner and ns.RoadTable(owner) then
        local since = Before(adv, function(a) return ns.SameCharacter(ns.OwnerOf(a), owner) end) or (start - ns.ROAD_LOOKBACK)
        local steps, low, high = Steps(owner, since, start, false)
        if #steps > 0 then
            out[#out + 1] = { who = owner, mine = true, from = low, to = high, milestones = Milestones(low, high) }
        end
    end
    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
        local n = type(p) == "table" and p.name or p
        local key = type(n) == "string" and ns.CompanionByName and ns.CompanionByName(n)
        local r = key and ns.RoadTable(key)
        if r and not r.mine and not ns.SameCharacter(n, owner) then
            local since = Before(adv, function(a) return Took(a, n) end) or (start - ns.ROAD_LOOKBACK)
            local steps, low, high = Steps(key, since, start, true)
            if #steps > 0 then
                out[#out + 1] = { who = n, from = low, to = high, milestones = Milestones(low, high), apart = true }
            end
        end
    end
    return out
end

-- =========================================================
-- Data step 24: the road begins with the steps your runs recorded (your
-- own [LEVEL] lines; when they were not recorded they are not known)
-- =========================================================
local function Sec(line)
    local h, m, s = tostring(line):match("^%[(%d+):(%d+):(%d+)%]")
    return h and (tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)) or nil
end

function ns.SeedRoad(db)
    if db.keepRoad == false then return end
    db.road = type(db.road) == "table" and db.road or {}
    local runs = {}
    for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do runs[#runs + 1] = adv end
    if type(db.activeRun) == "table" then runs[#runs + 1] = db.activeRun end
    local n = 0
    for _, adv in ipairs(runs) do
        local owner = type(adv) == "table" and ns.OwnerOf(adv)
        local tl = owner and type(adv.fullTimeline) == "table" and adv.fullTimeline or {}
        local start = Sec(tl[1])
        local first = owner and owner:match("^(%S+)")
        for _, line in ipairs(tl) do
            local who, lv = tostring(line):match("%[LEVEL%] (.-) reached level (%d+)")
            lv = tonumber(lv)
            if who and lv and (ns.SameCharacter(who, owner) or who == first) then
                local key
                for k in pairs(db.road) do if ns.SameCharacter(k, owner) then key = k end end
                key = key or owner
                local r = type(db.road[key]) == "table" and db.road[key] or { levels = {} }
                r.levels = type(r.levels) == "table" and r.levels or {}
                r.mine = true
                db.road[key] = r
                if not r.levels[lv] then
                    local at = Sec(line)
                    local t = (tonumber(adv.startTime) or 0) + ((at and start) and ((at - start) % 86400) or 0)
                    local with = {}
                    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
                        local name = type(p) == "table" and p.name or p
                        if type(name) == "string" and not ns.SameCharacter(name, owner) and #with < 40 then with[#with + 1] = name end
                    end
                    local zone = tostring(adv.zone or ""):match("^(.-)%s+%-%s+") or adv.zone
                    r.levels[lv] = { t = t, zone = zone, run = adv.id, with = with }
                    if not r.seen or lv > r.seen then r.seen = lv end
                    n = n + 1
                end
            end
        end
    end
    if ns.Debug then ns.Debug("info", "saved data: " .. n .. " steps of the road from recorded runs") end
end

-- The Full Log header line (plain facts; the AI tells it in one short line)
ns.RegisterLogHeader(45, function(adv)
    local list = ns.RoadOffRecord(adv)
    if #list == 0 then return nil end
    local parts = {}
    for _, g in ipairs(list) do
        parts[#parts + 1] = string.format("%s %d -> %d (%s)", g.who, g.from or 0, g.to or 0,
            g.mine and "since the last book" or "while apart")
    end
    return { "Grew while nothing was recording: " .. table.concat(parts, "; ") }
end)
