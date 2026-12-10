local ADDON_NAME, ns = ...

-- =========================================================
-- The way (0.8.1): where a run went and how the party was.
-- While a run records (and "Record the way" is on), every few seconds:
--  * a look at your place on the map, outside dungeons, out of combat
--    and alive. WayShape.lua turns the looks into the run's way
--    (run.way): roads down to their shape, the stops where you stayed
--    and what you did there, flights, and a lifted pen across a death,
--    a teleport or a hearth. The open end lives in run.wayOpen.
--  * inside a dungeon the game hides your place: only the floor it
--    names and each boss pull (its encounter ID, start, end and result)
--    are kept.
--  * every 15 seconds outdoors, where your party members are on your
--    map (run.wayParty, names in run.wayWho): "with you" or their spot.
--  * once a minute and at each boss pull and its end, a snapshot of the
--    party (run.snaps, "seconds|place|fatigue|Name:health:mana;..."):
--    health and mana in rough steps (never numbers), the party's
--    fatigue from how long it has gone without rest.
-- Nothing here is sent anywhere. The map window draws all of it.
-- =========================================================
local W = {}
ns.way = W
local S = ns.wayShape

local SAMPLE, SNAP_EVERY, PARTY_EVERY = 3, 60, 15
local MAX_SNAPS, MAX_PARTY, PARTY_NEAR, PARTY_MAX = 150, 160, 40, 9
W.MAX_SNAPS, W.MAX_PARTY = MAX_SNAPS, MAX_PARTY

function W.On() return ns.Get("recordWay") ~= false end

local function Elapsed(run)
    -- (a cut-short run closed at a later login ends at its own end time)
    local now = (ns.RunClosingAt and ns.RunClosingAt()) or (time and time() or 0)
    return math.max(0, now - (tonumber(run.startTime) or now))
end

-- The open end of a run's way and the list its pieces go to
local function State(run)
    if type(run.wayOpen) ~= "table" then run.wayOpen = {} end
    return run.wayOpen
end
local function Lines(run)
    if type(run.way) ~= "table" then run.way = {} end
    return run.way
end

-- What the game gave or kept back, once a login in the session report
local function Seen(what, value) if ns.SelfCheckSeen then ns.SelfCheckSeen(what, value) end end

local function XY(pos)
    if type(pos) ~= "table" then return nil end
    local x, y = pos.x, pos.y
    if pos.GetXY then
        local ok, a, b = pcall(pos.GetXY, pos)
        if ok then x, y = a, b end
    end
    x, y = ns.SafeNum(x), ns.SafeNum(y)
    if not x or not y or (x <= 0 and y <= 0) or x > 1 or y > 1 then return nil end
    return x, y
end

local function BestMap()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    return ok and ns.SafeNum(map) or nil
end

-- Your map and place on it now, or nil (hidden in instances, unknown
-- while loading)
function W.Position()
    if not (C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local _, inside = ns.InstanceKind()
    if inside then return nil end
    local map = BestMap()
    if not map then return nil end
    local okP, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    local x, y = XY(okP and pos or nil)
    if not x then return nil end
    return map, x, y
end

local function MapInfo(map)
    if not (C_Map and C_Map.GetMapInfo and map) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and type(info) == "table" and info or nil
end

-- The name of a map ("Durotar"), or nil
function W.MapName(map)
    local info = MapInfo(map)
    return info and ns.SafeStr(info.name) or nil
end

-- A map's size in yards (the game's, else a common zone's)
local sizes = {}
function W.MapSize(map)
    local s = sizes[map]
    if not s then
        s = { S.MAP_W, S.MAP_H }
        if C_Map and C_Map.GetMapWorldSize then
            local ok, w, h = pcall(C_Map.GetMapWorldSize, map)
            w, h = ok and ns.SafeNum(w), ok and ns.SafeNum(h)
            if w and h and w > 100 and h > 100 then s = { w, h } end
        end
        sizes[map] = s
    end
    return s[1], s[2]
end

-- Where a spot of one map lies on another (it can be off its edge), or
-- nil when the game cannot say
function W.Project(mapA, x, y, mapB)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
    local ok, continent, world = pcall(function() return C_Map.GetWorldPosFromMapPos(mapA, CreateVector2D(x, y)) end)
    if not ok or not continent or not world then return nil end
    local ok2, _, pos = pcall(C_Map.GetMapPosFromWorldPos, continent, world, mapB)
    if not ok2 or type(pos) ~= "table" then return nil end
    local px, py = pos.x, pos.y
    if pos.GetXY then
        local ok3, a, b = pcall(pos.GetXY, pos)
        if ok3 then px, py = a, b end
    end
    px, py = ns.SafeNum(px), ns.SafeNum(py)
    if not px or not py or px < -3 or px > 4 or py < -3 or py > 4 then return nil end
    return px, py
end

-- Over the cap, the older half keeps every other entry
local function Thin(list, cap)
    if #list <= cap then return end
    local half, out = math.floor(#list / 2), {}
    for i, v in ipairs(list) do
        if i > half or i % 2 == 1 then out[#out + 1] = v end
    end
    for i = 1, #list do list[i] = out[i] end
end

local function UnitShort(u)
    local name = ns.SafeStr(UnitName(u))
    if not name or name == "" or name == UNKNOWNOBJECT or name == "Unknown" then return nil end
    return (ns.StripRealm and ns.StripRealm(name)) or name
end

local function Flag(fn, ...)
    if not fn then return false end
    local ok, v = pcall(fn, ...)
    return ok and ns.SafeBool(v) == true
end

-- =========================================================
-- The party outdoors: who walks with you, who is somewhere else on
-- your map. A line only when that changed.
-- =========================================================
local function PartyLook(run, st, t, map, x, y, w, h)
    st.pt = t
    local who, members, given = {}, 0, 0
    ns.ForEachGroupUnit(function(u)
        if members >= PARTY_MAX then return end
        if ns.UnitIsCompany and ns.UnitIsCompany(u) then return end
        local name = UnitShort(u)
        if not name then return end
        members = members + 1
        local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, u)
        local px, py = XY(ok and pos or nil)
        if px then
            given = given + 1
            who[name] = S.Yards(x, y, px, py, w, h) <= PARTY_NEAR and true or { px, py }
        end
    end)
    if members > 0 then
        Seen("way party", given > 0 and "the game gives party places outdoors" or "no party place given (on another map, or kept back)")
    end
    if type(run.wayWho) ~= "table" then run.wayWho = {} end
    local body = S.PartyBody(who, run.wayWho)
    if body == (st.pb or "") and (body == "" or map == st.pm) then return false end
    st.pb, st.pm = body, map
    if type(run.wayParty) ~= "table" then run.wayParty = {} end
    table.insert(run.wayParty, S.PartyLine(t, map, body))
    Thin(run.wayParty, MAX_PARTY)
    return true
end

-- Inside a dungeon: the floor the game names, when it changes
local function FloorLook(st, out, t)
    local map = BestMap()
    if not map then Seen("way floor", "no map given inside") return end
    if map == st.floor then return end
    st.floor = map
    out[#out + 1] = S.Floor(t, map)
    local info = MapInfo(map)
    local what = string.format("map %d %s (kind %s)", map, info and ns.SafeStr(info.name) or "?", tostring(info and ns.SafeNum(info.mapType) or "?"))
    Seen("way floor", what)
    ns.Debug("run", "the way: inside on " .. what)
end

-- One look at where you are. True when a look was taken.
function W.Sample(run)
    run = run or ns.GetActiveAdventure()
    if not run or run.paused or not W.On() then return false end
    local st, out, t = State(run), Lines(run), Elapsed(run)
    local _, inside = ns.InstanceKind()
    if inside then
        if not (st.gap and st.gap.why == "inside") then S.Lift(st, out, "inside", t) end
        FloorLook(st, out, t)
        return false
    end
    st.floor = nil
    if Flag(UnitIsDeadOrGhost, "player") then
        if not st.gap then S.Lift(st, out, "ghost", t) end
        return false
    end
    -- nothing is read in a fight
    if Flag(InCombatLockdown) or Flag(UnitAffectingCombat, "player") then return false end
    local map, x, y = W.Position()
    if not map then return false end
    local w, h = W.MapSize(map)
    local sub = GetSubZoneText and ns.SafeStr(GetSubZoneText()) or nil
    S.Feed(st, out, { t = t, map = map, x = x, y = y, w = w, h = h, place = sub,
        taxi = Flag(UnitOnTaxi, "player"), rest = Flag(IsResting) }, W.Project)
    if t - (tonumber(st.pt) or -PARTY_EVERY) >= PARTY_EVERY then PartyLook(run, st, t, map, x, y, w, h) end
    return true
end

-- =========================================================
-- The party, now
-- =========================================================
-- health in steps: x fallen, 1 barely standing ... 4 unhurt; ? unknown
-- (0.8.1 last test: UnitHealth came back secret even outdoors, so the
-- percent the client still gives is tried too, and the first unknown of
-- a session says why in the debug log)
local healthTold
local function HealthStep(u)
    if UnitIsDeadOrGhost and ns.SafeBool(UnitIsDeadOrGhost(u)) then return "x" end
    local pct = ns.HealthPct and ns.HealthPct(u)
    if not pct then
        if not healthTold then
            healthTold = true
            local why = not UnitExists(u) and "no such unit" or (UnitHealthPercent and "health and its percent both secret" or "health secret, no percent on this client")
            ns.Debug("run", "the way: party health unknown (" .. why .. ")")
            if ns.SelfCheckSeen then ns.SelfCheckSeen("party health", "unknown: " .. why) end
        end
        return "?"
    end
    local p = pct / 100
    return p >= 0.9 and "4" or p >= 0.6 and "3" or p >= 0.3 and "2" or "1"
end

-- mana in steps (mana users only): 0 spent ... 3 full; "" none
local function ManaStep(u)
    if not (UnitPowerType and UnitPower and UnitPowerMax) then return "" end
    local okT, ptype = pcall(UnitPowerType, u)
    if not okT or ns.SafeNum(ptype) ~= 0 then return "" end
    local mp, max = ns.SafeNum(UnitPower(u, 0)), ns.SafeNum(UnitPowerMax(u, 0))
    if not mp or not max or max <= 0 then return "" end
    local p = mp / max
    return p >= 0.7 and "3" or p >= 0.35 and "2" or p >= 0.05 and "1" or "0"
end

-- Fatigue of the party, 0 fresh ... 3 weary: the time since the last
-- rest (a town or inn, or the run's start), one step more for a wipe or
-- a death in the last ten minutes
function W.Fatigue(run, now)
    if not run then return 0 end
    now = now or Elapsed(run)
    local since = now - (tonumber(run.wayRest) or 0)
    local f = since < 20 * 60 and 0 or since < 50 * 60 and 1 or since < 90 * 60 and 2 or 3
    if run.wayHurt and now - run.wayHurt < 600 then f = f + 1 end
    return math.min(3, f)
end

local function Place()
    local sub = GetSubZoneText and ns.SafeStr(GetSubZoneText()) or nil
    local zone = (ns.InstanceInfo and ns.InstanceInfo()) or (GetRealZoneText and ns.SafeStr(GetRealZoneText())) or nil
    if sub and sub ~= "" and zone and sub ~= zone then return sub .. ", " .. zone end
    return zone or sub or ""
end

-- The party as it is now: { place, f, members = { { name, h, m, unit } } }
function W.Now(run)
    run = run or ns.GetActiveAdventure()
    local snap = { place = Place(), f = W.Fatigue(run), members = {}, live = true }
    local function Add(u)
        local name = UnitShort(u)
        -- 1.1.0: the full name (the one every other part of the run uses)
        if name then name = W.FullName({ name = name, unit = u }, run) end
        if name then table.insert(snap.members, { name = name, h = HealthStep(u), m = ManaStep(u), unit = u }) end
    end
    Add("player")
    ns.ForEachGroupUnit(function(u) if #snap.members < 5 and not (ns.UnitIsCompany and ns.UnitIsCompany(u)) then Add(u) end end)
    return snap
end

-- A snapshot member's full name: the unit's, else the run's one member
-- with that first name, else the name as it was seen
function W.FullName(m, run)
    local full = m.unit and ns.GetUnitFullName(m.unit) or nil
    if not (full and full:find("%s")) then full = m.name end
    return ns.RunMemberName and ns.RunMemberName(full, run) or full
end

-- 0.8.3: a marked moment keeps how everyone stood (Recording/Marks.lua)
ns.RegisterMarkFacts(function(mark, run)
    local snap = W.Now(run)
    local party = {}
    for _, m in ipairs(snap.members) do
        -- 1.1.0: under the run's full name, the name a fall in the same
        -- mark is kept under ("Bram" and "Bram Oakes" are one person)
        if m.h ~= "?" or m.m ~= "" then party[#party + 1] = { who = W.FullName(m, run), h = m.h, m = m.m } end
    end
    if #party > 0 then mark.party = party end
end)

local function Pack(t, snap)
    local who = {}
    for _, m in ipairs(snap.members) do
        who[#who + 1] = (tostring(m.name):gsub("[|:;]", "")) .. ":" .. m.h .. ":" .. m.m
    end
    return string.format("%d|%s|%d|%s", t, (tostring(snap.place):gsub("|", "")), snap.f, table.concat(who, ";"))
end

local lastSnapAt
function W.Snap(run, why)
    run = run or ns.GetActiveAdventure()
    if not run or run.paused or not W.On() then return false end
    if IsResting and ns.SafeBool(IsResting()) then run.wayRest, run.wayHurt = Elapsed(run), nil end
    run.snaps = type(run.snaps) == "table" and run.snaps or {}
    table.insert(run.snaps, Pack(Elapsed(run), W.Now(run)))
    Thin(run.snaps, MAX_SNAPS)
    lastSnapAt = GetTime and GetTime() or 0
    return true
end

-- =========================================================
-- Reading it back
-- =========================================================
-- The run's way as pieces (see WayShape.lua), the open road last
function W.Segments(run)
    if type(run) ~= "table" then return {} end
    local out = S.Read(run.way)
    for _, seg in ipairs(S.Open(run.wayOpen)) do out[#out + 1] = seg end
    return out
end

-- The way as bare points { { t, map, x, y } }, x and y from 0 to 1
function W.Points(run)
    return S.Points(W.Segments(run))
end

-- The party outdoors: { { t, map, who = { [name] = true (with you) or { x, y } } } }
function W.Party(run)
    local out = {}
    if type(run) ~= "table" or type(run.wayParty) ~= "table" then return out end
    for _, line in ipairs(run.wayParty) do
        local look = S.ParseParty(line, run.wayWho)
        if look then out[#out + 1] = look end
    end
    return out
end

-- { { t, place, f, members = { { name, h, m } } } }
function W.Snaps(run)
    local out = {}
    for _, s in ipairs(type(run) == "table" and type(run.snaps) == "table" and run.snaps or {}) do
        local t, place, f, who = tostring(s):match("^(%d+)|(.-)|(%d)|(.*)$")
        if t then
            local snap = { t = tonumber(t), place = place, f = tonumber(f), members = {} }
            for part in who:gmatch("[^;]+") do
                local name, h, m = part:match("^(.-):([%dx?]):(%d?)$")
                -- (snapshots of older runs hold first names: the run's one full name with it)
                if name then table.insert(snap.members, { name = ns.RunMemberName and ns.RunMemberName(name, run) or name, h = h, m = m }) end
            end
            out[#out + 1] = snap
        end
    end
    return out
end

-- The snapshot at a moment of the run: the last one taken by then
function W.SnapAt(snaps, t)
    local best = snaps[1]
    for _, s in ipairs(snaps) do
        if s.t <= t then best = s else break end
    end
    return best
end

-- =========================================================
-- The plugs
-- =========================================================
ns.OnRun("started", function(run)
    if run then run.wayRest, run.wayOpen = 0, {} end
    W.Sample(run)
    W.Snap(run, "start")
end)
ns.OnRun("resumed", function(run) W.Sample(run) end)

-- a pause, a logout and the end write the open road and stop
local function Close(run)
    if type(run) ~= "table" or type(run.wayOpen) ~= "table" then return end
    S.Close(run.wayOpen, Lines(run))
end
ns.OnRun("flush", Close)
ns.OnRun("ending", function(run)
    if type(run) ~= "table" or type(run.wayOpen) ~= "table" then return end
    -- a boss pull still open when the run ends has no result
    local p = run.wayOpen.pull
    if type(p) == "table" then
        run.wayOpen.pull = nil
        table.insert(Lines(run), S.Pull(p.t, Elapsed(run), p.id, "?", p.name))
    end
    Close(run)
end)
ns.OnRun("ended", function(run)
    if type(run) ~= "table" then return end
    run.wayOpen = nil
    if run.way or run.snaps then
        local n, letters = {}, 0
        for _, l in ipairs(run.way or {}) do
            local k = tostring(l):sub(1, 1)
            n[k] = (n[k] or 0) + 1
            letters = letters + #tostring(l)
        end
        ns.Debug("run", string.format("the way: %d roads, %d stops, %d flights, %d gaps, %d floors, %d pulls (%d letters), %d party looks, %d snapshots",
            n.R or 0, n.S or 0, n.F or 0, n.G or 0, n.L or 0, n.B or 0, letters, #(run.wayParty or {}), #(run.snaps or {})))
    end
end)

local function Live()
    local run = ns.GetActiveAdventure()
    if not run or run.paused or not W.On() then return nil end
    return run
end

-- a boss pull and its end are moments worth a snapshot, and the map
-- puts each pull at its boss's spot; a failed pull tires the party
ns.On("ENCOUNTER_START", function(_, id, name)
    W.Snap(nil, "pull")
    local run = Live()
    if run then State(run).pull = { t = Elapsed(run), id = ns.SafeNum(id) or 0, name = ns.SafeStr(name) or "" } end
end)
ns.On("ENCOUNTER_END", function(_, id, name, _, _, success)
    local run = ns.GetActiveAdventure()
    local won = ns.SafeNum(success)
    if run and won == 0 then run.wayHurt = Elapsed(run) end
    W.Snap(run, "end")
    run = Live()
    if not run then return end
    local st, t = State(run), Elapsed(run)
    local p = type(st.pull) == "table" and st.pull or nil
    st.pull = nil
    table.insert(Lines(run), S.Pull(p and p.t or t, t, ns.SafeNum(id) or (p and p.id) or 0,
        won == 1 and "k" or won == 0 and "w" or "?", ns.SafeStr(name) or (p and p.name) or ""))
end)
ns.On("PLAYER_DEAD", function()
    local run = ns.GetActiveAdventure()
    if run then run.wayHurt = Elapsed(run) end
    run = Live()
    if run then S.Lift(State(run), Lines(run), "ghost", Elapsed(run)) end
end)
-- a loading screen: the next look says whether you came out elsewhere
ns.On("PLAYER_ENTERING_WORLD", function()
    local run = Live()
    if run and type(run.wayOpen) == "table" then S.Lift(run.wayOpen, Lines(run), "port", Elapsed(run)) end
end)
-- what you did where you stopped
ns.On("PLAYER_REGEN_ENABLED", function()
    local run = Live()
    if run then S.Note(State(run), "f") end
end)
ns.On({ "QUEST_ACCEPTED", "QUEST_TURNED_IN" }, function()
    local run = Live()
    if run then S.Note(State(run), "q") end
end)

-- one light ticker: nothing happens while no run records
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(SAMPLE, function()
        local run = Live()
        if not run then return end
        W.Sample(run)
        if not lastSnapAt or (GetTime() - lastSnapAt) >= SNAP_EVERY then W.Snap(run, "minute") end
    end)
end
