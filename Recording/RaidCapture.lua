local ADDON_NAME, ns = ...

-- =========================================================
-- Raid nights (1.1.0; Dev/RAID_CONTRACT.md). A raid is recorded like a
-- dungeon at its door, one run per night, but it is not a bigger dungeon:
--  * the people: only the inner circle (companions, friends, people met
--    before, your old party, whoever whispered to you, saved you or raised
--    you) are on the roster, up to a cap by size. Everyone else in the raid
--    is the company: counted, never named, never kept (the guids live in
--    memory only, for the count);
--  * the waits: the door waits RAID_DOOR_GRACE, the door of a night that
--    already felled a lord RAID_BREAK_GRACE (a long break, a summon), and
--    a party that became a raid outside waits RAID_CONVERT_GRACE for its
--    door (a party run is not ended by the group changing shape);
--  * the fights: a raid wipe is an encounter that ended without a kill and
--    lasted 15 seconds or more, or cost a fifth of the raid. A shorter,
--    lighter reset is a false pull (counted apart, not a try). The
--    dungeon rule of three falls does not apply (Features/Fights);
--  * the talk: the company's chat is never written; up to five lines of
--    /rw or the raid leader are kept as companyQuotes.
-- It plugs in through ns.OnInstanceKind, ns.RegisterRosterHook,
-- ns.RegisterGraceRule, ns.RegisterChatGate, ns.OnBossPullEnd and ns.OnRun.
-- Every saved fact is plain (ids, counts, names of the inner circle).
-- =========================================================
ns.RAID_DOOR_GRACE = 1200
ns.RAID_CONVERT_GRACE = 180
ns.RAID_BREAK_GRACE = 2400
ns.RAID_INNER_CAP = { [10] = 6, [20] = 7, [40] = 8 }
local FALSE_PULL_SECS, FALSE_PULL_DEAD = 15, 0.2
local BREAK_SECS = 600
local LATE_JOIN_SECS = 300
local QUOTE_MAX, QUOTE_LEN = 5, 200

-- (a night closed late, at the next login, is read at its own end time)
local function Now() return (ns.RunClosingAt and ns.RunClosingAt()) or (time and time() or 0) end
local function Low(s) return tostring(s or ""):lower() end
local function FirstOf(name) return tostring(name or ""):match("^(%S+)") or "" end

local function InRaid() return IsInRaid and ns.SafeBool(IsInRaid()) and true or false end

-- the raid you stand in: name, instance id, size (10, 20 or 40)
local function RaidInfo()
    local name, id, size
    if GetInstanceInfo then
        local ok, n, _, _, _, maxPlayers, _, _, instID = pcall(GetInstanceInfo)
        if ok then
            name, id = ns.SafeStr(n), ns.SafeNum(instID)
            size = ns.SafeNum(maxPlayers)
        end
    end
    if not size or size <= 0 then size = (GetNumGroupMembers and tonumber(GetNumGroupMembers())) or 10 end
    size = size > 20 and 40 or (size > 10 and 20 or 10)
    return name, id, size
end

-- ---------------------------------------------------------
-- The inner circle
-- ---------------------------------------------------------
local companySeen = {}   -- run id -> { [guid or name] = true }: the count only, never saved
local companyNames = {}  -- run id -> { [full name, lower case] = the name }: memory only, to keep them out of the log

-- Why someone is of the inner circle, from a table keyed by lower-case
-- names. Only first and last name together are one person: a full name is
-- matched whole, and its first name alone counts only when nobody else's
-- full name in the table owns that first name (a whisper or a save that
-- gave a first name only).
local function Known(t, name)
    if type(t) ~= "table" or not name then return nil end
    local key = Low(name)
    if t[key] then return t[key] end
    local first = Low(FirstOf(name))
    if first == "" or not t[first] then return nil end
    if key == first then return t[first] end
    for k in pairs(t) do
        if k ~= first and k:match("^(%S+)") == first then return nil end
    end
    return t[first]
end

local function Friend(short)
    if C_FriendList and C_FriendList.GetFriendInfo then
        local ok, info = pcall(C_FriendList.GetFriendInfo, short)
        if ok and info then return true end
    end
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendNumGameAccounts and C_BattleNet.GetFriendGameAccountInfo then
        local ok, n = pcall(BNGetNumFriends)
        for i = 1, (ok and tonumber(n) or 0) do
            local okc, c = pcall(C_BattleNet.GetFriendNumGameAccounts, i)
            for j = 1, (okc and tonumber(c) or 0) do
                local oki, gi = pcall(C_BattleNet.GetFriendGameAccountInfo, i, j)
                if oki and type(gi) == "table" and gi.characterName == short then return true end
            end
        end
    end
    return false
end

-- Why this person is of the inner circle: "companion", "friend", "party"
-- (your party before it became a raid), "met", or a hint the run noted
-- ("whisper", "save", "rez"); nil for the company
local function WhyInner(name, run)
    local hints = type(run.innerHints) == "table" and run.innerHints or {}
    local hint = Known(hints, ns.StripRealm and ns.StripRealm(name) or name)
    if hint then return hint end
    if ns.CompanionByName and ns.CompanionByName(name) then return "companion" end
    local short = ns.StripRealm and ns.StripRealm(name) or name
    if Friend(FirstOf(short)) then return "friend" end
    if type(run.core) == "table" and run.core[Low(FirstOf(short))] then return "party" end
    if ns.MetRecord and ns.MetRecord(name) then return "met" end
    return nil
end

local function Cap(run)
    local by = ns.RAID_INNER_CAP[tonumber(run.raidSize) or 10] or 6
    local lim = ns.Limit and ns.Limit("raidInner") or 0
    if lim > 0 and lim < by then by = lim end
    return by
end

local function InnerCount(run)
    local n = 0
    for _ in pairs(type(run.raidInner) == "table" and run.raidInner or {}) do n = n + 1 end
    return n
end

-- The roster hook: keeps the company off the roster and counts it
local function Skip(unit, name, guid, run)
    if not run.isRaid then
        -- a night that begins at a raid's door looks at the whole raid once
        -- before it is marked: the strangers are kept off from that first look
        local atDoor = InRaid() and ns.RunOrigin and ns.RunOrigin(run) == "door" and ns.InstanceKind and (ns.InstanceKind()) == "raid"
            and (ns.Get and ns.Get("raidRecord") or "AUTO") ~= "OFF" and run.kind ~= "dungeon"
        if not atDoor then
            -- (bug hunt C8: a run of the open world, begun by hand or as a party
            -- that grew into a raid group, names the raid's friends and nobody
            -- else; a stranger is never written)
            if run.kind == "world" and unit and tostring(unit):match("^raid%\d+$") then
                for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
                    if type(p) == "table" and Low(p.name) == Low(name) then return false end
                end
                return WhyInner(name, run) == nil
            end
            return false
        end
    end
    run.raidInner = type(run.raidInner) == "table" and run.raidInner or {}
    local key = Low(name)
    if run.raidInner[key] then return false end
    local why = WhyInner(name, run)
    if why and InnerCount(run) < Cap(run) then
        run.raidInner[key] = why
        run.raidInner[Low(FirstOf(name))] = why
        return false
    end
    local set = companySeen[run.id]
    if not set then set = {} companySeen[run.id] = set end
    set[guid or key] = true
    if name and name:find(" ", 1, true) then
        companyNames[run.id] = companyNames[run.id] or {}
        companyNames[run.id][key] = name
    end
    local n = 0
    for _ in pairs(set) do n = n + 1 end
    -- (strangers come and go over a night: the count never passes what the raid holds)
    local room = (tonumber(run.raidSize) or 40) - 1
    if n > room then n = room end
    if n > (tonumber(run.companyCount) or 0) then run.companyCount = n end
    return true
end

-- After a sync: tier and why on the roster, who came late or left early
local function Done(run)
    if not run.isRaid then return end
    local started = tonumber(run.startTime) or Now()
    for i, p in ipairs(run.participants or {}) do
        p.tier = "inner"
        if i == 1 then
            p.why = "you"
        else
            local key = Low(p.name)
            p.why = Known(run.raidInner, p.name) or p.why or "met"
            -- a late join or an early leave, in run seconds
            if p.inGroup then
                if not p.joinedAt then
                    p.joinedAt = Now()
                    if Now() - started > LATE_JOIN_SECS then
                        run.innerAttendance = type(run.innerAttendance) == "table" and run.innerAttendance or {}
                        run.innerAttendance[p.name] = { joinT = Now() - started }
                    end
                end
            elseif p.joinedAt then
                run.innerAttendance = type(run.innerAttendance) == "table" and run.innerAttendance or {}
                local a = run.innerAttendance[p.name] or {}
                a.leaveT = a.leaveT or (Now() - started)
                run.innerAttendance[p.name] = a
            end
        end
    end
end
ns.RegisterRosterHook({ skip = Skip, done = Done })

-- Whether this group unit is the company of a raid night in progress (a
-- stranger of the host): what a recording keeps of the group (where they
-- stand, how they fare) leaves them out. False outside a raid night.
function ns.UnitIsCompany(unit)
    local run = ns.GetActiveAdventure()
    if not (run and run.isRaid) or unit == "player" then return false end
    local name = ns.GetUnitFullName and ns.GetUnitFullName(unit) or ns.SafeStr(UnitName and UnitName(unit))
    if not name then return true end
    return not Known(run.raidInner, name)
end

-- Whether this name is a stranger of the raid night in progress: in the
-- raid group and not of the inner circle. What a recording keeps by name
-- (a fall, a find) leaves them out. False outside a raid night.
function ns.NameIsCompany(name)
    local run = ns.GetActiveAdventure()
    if not (run and run.isRaid) or type(name) ~= "string" or name == "" then return false end
    name = ns.StripRealm and ns.StripRealm(name) or name
    if Known(run.raidInner, name) then return false end
    local set = companyNames[run.id]
    if set and set[Low(name)] then return true end
    return (UnitInRaid and UnitInRaid(FirstOf(name)) ~= nil) and name ~= (ns.PlayerName and ns.PlayerName()) or false
end

-- No line of a raid night names a stranger: a fall or a find of theirs is
-- not written, and anywhere else their name reads "one of the company"
ns.RegisterLineGate(function(run, text)
    if not run.isRaid then return nil end
    local set = companyNames[run.id]
    if not set then return nil end
    local low, hit = nil, false
    for key, name in pairs(set) do
        if not Known(run.raidInner, name) then
            low = low or text:lower()
            local a, b = low:find(key, 1, true)
            while a do
                text = text:sub(1, a - 1) .. "one of the company" .. text:sub(b + 1)
                low, hit = text:lower(), true
                a, b = low:find(key, 1, true)
            end
        end
    end
    if not hit then return nil end
    if text:find("^%[DEATH%]") or text:find("^%[LOOT%]") then return false end
    return text
end)

-- Someone did something that makes them close: ns.RunPersonHint(name, why)
function ns.RunPersonHint(name, why)
    local run = ns.GetActiveAdventure()
    if not run or not run.isRaid or type(name) ~= "string" or name == "" or not why then return end
    run.innerHints = type(run.innerHints) == "table" and run.innerHints or {}
    local key = Low(ns.StripRealm and ns.StripRealm(name) or name)
    if not run.innerHints[key] then run.innerHints[key] = why end
    if not run.innerHints[Low(FirstOf(key))] then run.innerHints[Low(FirstOf(key))] = why end
end
ns.On("CHAT_MSG_WHISPER", function(_, _, author)
    local name = ns.SafeStr(author)
    if name then ns.RunPersonHint(name, "whisper") end
end)
ns.On("CHAT_MSG_WHISPER_INFORM", function(_, _, recipient)
    local name = ns.SafeStr(recipient)
    if name then ns.RunPersonHint(name, "whisper") end
end)

-- ---------------------------------------------------------
-- Marking a run as a raid night
-- ---------------------------------------------------------
-- The raid's own list of lords (the Encounter Journal's), when known:
-- { { encId =, name =, wing =, locked = true|nil }, ... }. Filled in from
-- the raid probe; without it only the lords that were fought are kept.
function ns.RaidBossList(instanceID)
    local lists = ns.RAID_BOSSES
    local list = type(lists) == "table" and instanceID and lists[instanceID] or nil
    -- (the game's own journal is asked by Recording/RaidDiscovery.lua, the one place that reads it)
    return type(list) == "table" and #list > 0 and list or nil
end

local function SavedReset(name)
    if not (GetNumSavedInstances and GetSavedInstanceInfo) then return nil end
    local okN, n = pcall(GetNumSavedInstances)
    for i = 1, (okN and tonumber(n) or 0) do
        local ok, sName, _, reset, _, locked = pcall(GetSavedInstanceInfo, i)
        if ok and ns.SafeStr(sName) == name and locked then
            local secs = ns.SafeNum(reset)
            if secs and secs > 0 then return Now() + secs end
        end
    end
    return nil
end

function ns.RaidMarkRun(run, name, id, converted)
    if type(run) ~= "table" then return end
    local _, _, size = RaidInfo()
    run.kind = "raid"
    run.isRaid, run.raidSize = true, size
    run.legacyRaid = nil
    run.companyCount = tonumber(run.companyCount) or 0
    run.companyQuotes = type(run.companyQuotes) == "table" and run.companyQuotes or {}
    run.bosses = type(run.bosses) == "table" and run.bosses or {}
    run.breaks = type(run.breaks) == "table" and run.breaks or {}
    run.raidInner = type(run.raidInner) == "table" and run.raidInner or {}
    run.falsePulls = tonumber(run.falsePulls) or 0
    -- who is on the roster: a run that began outside keeps the people who were with
    -- it (they are its party); a run that began at this door was filled by the game's
    -- first look at the whole raid, so only the inner circle stays
    local kept = {}
    for i, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
        local why = i == 1 and "you" or (converted and "party") or WhyInner(p.name, run)
        if why and (i == 1 or InnerCount(run) < Cap(run)) then
            kept[#kept + 1] = p
            if i > 1 then
                run.raidInner[Low(p.name)] = why
                run.raidInner[Low(FirstOf(p.name))] = why
            end
        end
    end
    run.participants = kept
    run.candidates = {}
    if not converted then
        -- (what the first look at the whole raid wrote about the company: nothing of it stays)
        run.snaps, run.wayParty, run.wayWho = nil, nil, nil
    end
    -- (the rest of the lockout, the visit and the book before it, is Features/Repeats: ns.RaidStampLockout)
    run.lockout = { resetT = SavedReset(name or run.instanceName) }
    -- the raid's lords, when the journal told them: still standing until fought
    local list = ns.RaidBossList(id or run.instanceID)
    -- the whole place, in the journal's order, kept with the night: the ledger
    -- reads it from the book, so a rebuilt or shared book shows the same lords
    if type(list) == "table" and #list > 0 and type(run.raidBosses) ~= "table" then
        run.raidBosses = {}
        for i, b in ipairs(list) do
            if b.encId then run.raidBosses[#run.raidBosses + 1] = { encId = b.encId, name = b.name, wing = b.wing } end
        end
        run.totalBosses = #run.raidBosses
    end
    for _, b in ipairs(type(list) == "table" and list or {}) do
        if b.encId and not run.bosses[b.encId] then
            run.bosses[b.encId] = { encId = b.encId, name = b.name, wing = b.wing, tries = 0, killed = false,
                locked = b.locked and true or nil, companyDeaths = 0, innerFalls = {} }
        end
    end
    ns.Debug("run", string.format("raid night: %s (%d)", tostring(name), size))
end

-- ---------------------------------------------------------
-- The door
-- ---------------------------------------------------------
local function Mode() return ns.Get and ns.Get("raidRecord") or "AUTO" end

local function SameRaid(run, name, id)
    if id and run.instanceID then return id == run.instanceID end
    return name == (run.instanceRecorded or run.instanceName)
end

-- A run the player started by hand, standing in a raid: it is a raid night
-- (the inner circle, the company only counted, the raid's own wipe rule),
-- whatever the Raids setting says. Never only stops a night from starting
-- by itself at the door.
local function HandRunInRaid(run, name, id)
    if not run or run.paused or run.isRaid or not (ns.RunOrigin and ns.RunOrigin(run) == "hand") then return false end
    -- (a run that came in from the road keeps its party; one begun inside is filled by the inner circle only)
    local fromRoad = run.kind == "world"
    if ns.SwitchRunToInstance then ns.SwitchRunToInstance(name, id) end
    ns.RaidMarkRun(run, name, id, fromRoad)
    ns.SyncAdventureRoster()
    ns.Notify("runChanged", run)
    ns.Notify("runSwitched", run, "raid")
    return true
end

local function Enter(active)
    local name, id = RaidInfo()
    name = name or ns.SafeStr(GetRealZoneText and GetRealZoneText()) or ns.GetCurrentWhere()
    if Mode() == "OFF" then
        -- a quiet party run from the road would become this raid's door run:
        -- Never stops that, so it ends at the door (as a dungeon's Never does)
        if active and not active.paused and not active.isRaid and ns.RunOrigin(active) == "party" and active.kind == "world" then
            ns.EndAdventure("Entered " .. tostring(name))
            if ns.DropPartyLeadUp then ns.DropPartyLeadUp() end
            ns.Notify("runChanged")
            return true
        end
        -- (a night that is already a raid night goes on by the raid's rules below)
        if not (active and active.isRaid) then return HandRunInRaid(active, name, id) end
    end
    if active and active.paused then return true end
    if active and active.isRaid then
        if SameRaid(active, name, id) then
            if active.state == "DOOR_GRACE" then ns.RunBackAtDoor(active) else ns.NoteRunInstanceDoor(true) end
            ns.SyncAdventureRoster()
            return true
        end
        -- a different raid: this night is over, where it was left
        local at = active.state == "DOOR_GRACE" and tonumber(active.leftAt) or nil
        ns.EndAdventure("Entered " .. tostring(name), at)
        ns.Notify("runChanged")
        active = nil
    end
    if active and ns.RunOrigin(active) == "party" and active.kind == "world" then
        if ns.SwitchPartyRunToDoor(name, id) then
            ns.RaidMarkRun(active, name, id, true)
            ns.SyncAdventureRoster()
            ns.Notify("runChanged", active)
            ns.Notify("runSwitched", active, "raid")
        end
        return true
    end
    if active and ns.SwitchRunToInstance(name, id) then
        ns.RaidMarkRun(active, name, id, true)
        ns.SyncAdventureRoster()
        ns.Notify("runChanged", active)
        ns.Notify("runSwitched", active, "raid")
        return true
    end
    if active and (active.isAuto or active.switchedFrom) then
        -- a door run of a dungeon, now at a raid's door: that one ends
        local at = active.state == "DOOR_GRACE" and tonumber(active.leftAt) or nil
        ns.EndAdventure("Entered " .. tostring(name), at)
        ns.Notify("runChanged")
        active = nil
    elseif active then
        ns.SyncAdventureRoster()
        return true
    end
    local run = ns.StartAdventure(name, true, ns.TakePartyLeadUp and ns.TakePartyLeadUp(), "door")
    if run then
        ns.RaidMarkRun(run, name, id)
        ns.SyncAdventureRoster()
        ns.Notify("runChanged", run)
    end
    return true
end
ns.OnInstanceKind("raid", Enter)
ns.OnRun("started", function(run)
    if type(run) ~= "table" or run.isRaid or not (ns.InstanceKind and (ns.InstanceKind()) == "raid") then return end
    local name, id = RaidInfo()
    HandRunInRaid(run, name or ns.SafeStr(GetRealZoneText and GetRealZoneText()) or ns.GetCurrentWhere(), id)
end)

-- the waits
ns.RegisterGraceRule(function(run, what)
    if what == "door" and run.isRaid then
        local killed = false
        for _, b in pairs(type(run.bosses) == "table" and run.bosses or {}) do if b.killed then killed = true end end
        return killed and ns.RAID_BREAK_GRACE or ns.RAID_DOOR_GRACE
    end
    if what == "party" and InRaid() then return ns.RAID_CONVERT_GRACE end
    return nil
end)

-- ---------------------------------------------------------
-- The fights
-- ---------------------------------------------------------
local cur, ticker   -- the encounter in progress, and the dead-count ticker

local function Clock(sec)
    sec = math.floor(sec or 0)
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

-- who is down right now: the count, how many of the company, and the inner circle's names
local function Sample()
    local run = ns.GetActiveAdventure()
    if not (cur and run and run.isRaid) then return end
    local dead, innerDown, size = 0, {}, 1
    local function Look(u, name)
        if UnitExists and not UnitExists(u) then return end
        size = size + 1
        if ns.SafeBool(UnitIsDeadOrGhost and UnitIsDeadOrGhost(u)) then
            dead = dead + 1
            if name and Known(run.raidInner, name) then
                innerDown[#innerDown + 1] = name
            end
        end
    end
    ns.ForEachGroupUnit(function(u)
        local n = ns.GetUnitFullName and ns.GetUnitFullName(u) or ns.SafeStr(UnitName and UnitName(u))
        Look(u, n)
    end)
    -- (you are not in the group list; you are counted once)
    if ns.SafeBool(UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then dead = dead + 1 end
    local total = math.max(size, (GetNumGroupMembers and tonumber(GetNumGroupMembers())) or size)
    local company = math.max(0, dead - #innerDown)
    if dead > cur.dead then cur.dead = dead end
    if company > cur.companyDown then cur.companyDown = company end
    cur.total = total
    for _, n in ipairs(innerDown) do cur.inner[n] = true end
end

local function Stop()
    if ticker and ticker.Cancel then pcall(ticker.Cancel, ticker) end
    ticker = nil
end

local function Boss(run, id, name)
    run.bosses = type(run.bosses) == "table" and run.bosses or {}
    local b = run.bosses[id]
    if not b then
        b = { encId = id, tries = 0, killed = false, companyDeaths = 0, innerFalls = {} }
        run.bosses[id] = b
    end
    -- (a fight that began without a name takes the one an earlier night learned for it)
    -- (a raw or internal name from the game is never kept: the journal's name, or a learned one, stands in)
    if b.name and ns.LooksInternalName and ns.LooksInternalName(b.name) then b.name = nil end
    b.name = b.name or (ns.LordName and ns.LordName(run, id, name)) or nil
    return b
end

-- was this lord ever felled before, in a saved run or book?
local function FelledBefore(id, run)
    local db = RetoldDB or {}
    for _, list in ipairs({ type(db.adventures) == "table" and db.adventures or {}, type(db.stories) == "table" and db.stories or {} }) do
        for _, r in ipairs(list) do
            local b = type(r) == "table" and r ~= run and type(r.bosses) == "table" and r.bosses[id]
            if b and b.killed then return true end
        end
    end
    return false
end

ns.On("ENCOUNTER_START", function(_, id, name)
    local run = ns.GetActiveAdventure()
    if not run or run.paused or not run.isRaid then return end
    id = ns.SafeNum(id)
    if not id then return end
    cur = { id = id, name = ns.SafeStr(name), at = GetTime and GetTime() or 0, dead = 0, companyDown = 0, total = 1, inner = {}, saves = {} }
    local first = Boss(run, id, cur.name)
    -- when the first pull began, in run seconds (the planner and the ribbon place the lord in the night)
    first.firstT = first.firstT or math.max(0, Now() - (tonumber(run.startTime) or Now()))
    Stop()
    if C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(3, Sample) end
    Sample()
end)

ns.On("ENCOUNTER_END", function(_, id, name, _, _, success)
    local run = ns.GetActiveAdventure()
    if not run or run.paused or not run.isRaid or not cur then return end
    Sample()
    Stop()
    local c = cur
    cur = nil
    id = ns.SafeNum(id) or c.id
    local b = Boss(run, id, ns.SafeStr(name) or c.name)
    local dur = math.max(0, math.floor((GetTime and GetTime() or 0) - c.at + 0.5))
    if c.companyDown > (b.companyDeaths or 0) then
        -- the unnamed company's falls count in the night's falls too (the log header, the ledger)
        run.deaths = (tonumber(run.deaths) or 0) + (c.companyDown - (tonumber(b.companyDeaths) or 0))
        b.companyDeaths = c.companyDown
    end
    -- when the kill, or the last counted try, ended (run seconds, like firstT)
    local endT = math.max(0, Now() - (tonumber(run.startTime) or Now()))
    b.saves = type(b.saves) == "table" and b.saves or {}
    for _, who in ipairs(c.saves) do
        local seen = false
        for _, x in ipairs(b.saves) do if x == who then seen = true end end
        if not seen and #b.saves < 8 then b.saves[#b.saves + 1] = who end
    end
    for n in pairs(c.inner) do
        local seen = false
        for _, x in ipairs(b.innerFalls) do if x == n then seen = true end end
        if not seen and #b.innerFalls < 8 then b.innerFalls[#b.innerFalls + 1] = n end
    end
    if ns.SafeNum(success) == 1 then
        b.tries = b.tries + 1
        if not b.killed then b.firstKill = not FelledBefore(id, run) end
        b.killed = true
        b.dur = dur
        b.lastT = endT
        -- (a kill is what saves you to the raid: the game's reset time is known from here on)
        run.lockout = type(run.lockout) == "table" and run.lockout or {}
        if not run.lockout.resetT then run.lockout.resetT = SavedReset(run.instanceRecorded or run.instanceName) end
        return
    end
    local heavy = c.total > 0 and (c.dead / c.total) >= FALSE_PULL_DEAD
    if dur >= FALSE_PULL_SECS or heavy then
        b.tries = b.tries + 1
        if not b.killed then b.lastT = endT end
        if dur > (tonumber(b.dur) or 0) and not b.killed then b.dur = dur end
        run.wipes = (run.wipes or 0) + 1
        local pct = ns.GetActiveBossPct and ns.GetActiveBossPct()
        local low = (pct and pct > 0 and pct < 100) and (" at " .. pct .. "%") or ""
        if ns.RecordAdventureLine then
            ns.RecordAdventureLine(string.format("[WIPE #%d] The raid wiped on %s%s after %s", run.wipes,
                tostring(b.name or "a lord"), low, Clock(dur)))
        end
    else
        run.falsePulls = (run.falsePulls or 0) + 1
    end
end)

-- a save in the fight (someone pulled a friend back): the friend's name, kept on the lord
function ns.RunFightSave(who)
    local run = ns.GetActiveAdventure()
    if not (cur and run and run.isRaid and who) then return end
    if Known(run.raidInner, who) then cur.saves[#cur.saves + 1] = who end
end

-- a boss that stood after its pull: the lines above say it, not the dungeon's
ns.OnBossPullEnd(function(run) return run and run.isRaid and true or false end)

-- ---------------------------------------------------------
-- The talk
-- ---------------------------------------------------------
-- The company's talk is not written. A /rw or the raid leader's line may be
-- kept as one of up to five quotes.
ns.RegisterChatGate(function(_, author, msg, event)
    local run = ns.GetActiveAdventure()
    if not run or not run.isRaid then return false end
    local short = ns.StripRealm and ns.StripRealm(author) or author
    if not short or short == "" then return false end
    -- someone near who is not in the raid group is not the company
    if not (UnitInRaid and UnitInRaid(FirstOf(short)) ~= nil) then return false end
    if Known(run.raidInner, short) then return false end
    if (event == "CHAT_MSG_RAID_WARNING" or event == "CHAT_MSG_RAID_LEADER") and #run.companyQuotes < QUOTE_MAX then
        local text = tostring(msg or ""):sub(1, QUOTE_LEN)
        if text ~= "" and not ns.IsOocText(text) then
            -- (a stranger's call is kept with no name at all: only when, what and how it was called)
            run.companyQuotes[#run.companyQuotes + 1] = { t = math.max(0, Now() - (tonumber(run.startTime) or Now())),
                text = text, chan = event == "CHAT_MSG_RAID_WARNING" and "rw" or "rl" }
        end
    end
    return true
end)

-- ---------------------------------------------------------
-- A rescue or a raising makes someone close; breaks; the end of the night
-- ---------------------------------------------------------
local breakFrom
local function BreakTick()
    local run = ns.GetActiveAdventure()
    if not run or not run.isRaid or run.paused then breakFrom = nil return end
    local last = tonumber(run.lastEventAt) or tonumber(run.lastSeen)
    if not last then return end
    local started = tonumber(run.startTime) or last
    if breakFrom then
        if last > breakFrom + BREAK_SECS - 1 or last > breakFrom then
            -- something happened again: the break was from breakFrom to now
            if last > breakFrom then
                run.breaks[#run.breaks + 1] = { startT = breakFrom - started, endT = last - started }
                breakFrom = nil
            end
        end
    elseif Now() - last >= BREAK_SECS then
        breakFrom = last
    end
end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(30, BreakTick) end
ns.RaidBreakTick = BreakTick

ns.OnRun("ending", function(run)
    cur = nil
    Stop()
    if not run.isRaid then return end
    -- a break that is still open when the night ends is cut where it began (the wait outside is not a book's)
    if breakFrom then breakFrom = nil end
    Done(run)
    run.innerHints, run.raidInner = nil, nil
    -- (the participants hold the inner circle; the company was never kept)
    companySeen[run.id], companyNames[run.id] = nil, nil
end)
ns.OnRun("restore", function(run)
    cur = nil
    Stop()
    breakFrom = nil
    if type(run) == "table" and run.isRaid then
        -- the inner circle is read back from the roster
        run.raidInner = type(run.raidInner) == "table" and run.raidInner or {}
        for _, p in ipairs(run.participants or {}) do
            if p.tier == "inner" and p.name then run.raidInner[Low(p.name)] = p.why or "met" end
        end
    end
end)
