local ADDON_NAME, ns = ...

-- =========================================================
-- Run grace (1.1.0): a run does not end the moment its company or its
-- dungeon is out of sight.
--  * A silent open-world party run (origin "party", Recording/PartyNote.lua)
--    keeps its core: the people who were with you for a minute early on.
--    With no core member online and close (a teleport, a re-invite, a
--    reconnect), it waits in GRACE for PARTY_GRACE seconds and goes on
--    when one comes back. Only new faces for CORE_MIN_SECS, or the grace
--    running out, close it, at the last moment a core member was seen.
--    A loading screen or /reload never ends it.
--  * A dungeon run started at the door (origin "door") that leaves the
--    instance alive (repair, reset, the way home) waits in DOOR_GRACE for
--    DOOR_GRACE seconds. The same dungeon again goes on with the same run;
--    a different one, the grace running out, or the party gone for good
--    closes it at the moment it was left.
--  * A party run with a friend of its core grouped and online but far away is
--    APART: it goes on with no time limit (Recording/RunApart.lua keeps what
--    the friend does there); GRACE is only for a core with nobody grouped and
--    online. Half an hour with nothing at all closes it at its last event.
--  * Entering a wait takes a tail mark; a wait that ends in a close rolls the
--    run back to it, so a book ends where its company or its dungeon was left.
-- The state sits on the run (state, core, lastCoreSeenAt, graceUntil,
-- leftAt, tailMark), so it survives a /reload.
-- =========================================================
ns.PARTY_GRACE = 300
ns.CORE_MIN_SECS = 60
ns.DOOR_GRACE = 600
ns.DOOR_GRACE_DONE = 120   -- the dungeon's last boss is down: nothing left to fetch
ns.IDLE_CLOSE = 1800       -- friends apart, and nothing at all happens for this long
local CORE_WINDOW = 300   -- the core forms in the first five minutes

local function Now() return time and time() or 0 end

-- 1.1.0: a kind of run may set its own waits. ns.RegisterGraceRule(fn):
-- fn(run, what) returns seconds or nil; what is "door" (a run that left its
-- instance alive) or "party" (the group changed shape under a party run).
local graceRules = {}
function ns.RegisterGraceRule(fn)
    if type(fn) == "function" then graceRules[#graceRules + 1] = fn end
end
local function GraceFor(run, what, default)
    for _, fn in ipairs(graceRules) do
        local ok, secs = pcall(fn, run, what)
        if ok and tonumber(secs) then return tonumber(secs) end
    end
    return default
end

-- who is online and close, by short lowercase name; and how many
function ns.HereNames()
    local set, n = {}, 0
    ns.ForEachHereUnit(function(u)
        local name = ns.SafeStr(UnitName and UnitName(u))
        name = name and ns.StripRealm(name)
        if name and name ~= "" and name ~= "Unknown" and not set[name:lower()] then
            set[name:lower()] = name
            n = n + 1
        end
    end)
    return set, n
end

local function InRaid() return IsInRaid and ns.SafeBool(IsInRaid()) and true or false end
local function Grouped() return IsInGroup and IsInGroup() and true or false end

-- The core of a party run, from who was present for CORE_MIN_SECS while it
-- gathered (seen: name -> first seen); with nobody that long, who is here now
function ns.InitPartyCore(run, seen)
    local now = Now()
    local core = {}
    for name, at in pairs(type(seen) == "table" and seen or {}) do
        if now - at >= ns.CORE_MIN_SECS then core[name] = true end
    end
    if next(core) == nil then
        local here = ns.HereNames()
        for name in pairs(here) do core[name] = true end
    end
    run.core = core
    run.joinSeen = {}
    run.partyAt = now
    run.lastCoreSeenAt = now
    run.state = "RECORDING"
end

-- Whether someone of the run's core is grouped with you and close now
function ns.PartyCoreGrouped(run)
    if type(run) ~= "table" or type(run.core) ~= "table" then return false end
    if not Grouped() or InRaid() then return false end
    local here = ns.HereNames()
    for name in pairs(run.core) do if here[name] then return true, here end end
    return false, here
end

-- ---------------------------------------------------------
-- The tail mark (1.1.0): while a run waits (GRACE, DOOR_GRACE) recording goes
-- on, but if the wait ends in a close, what came after the moment the run was
-- left belongs to somebody else's story (solo play after the friend left, the
-- city after the dungeon). The mark keeps, for every top-level number and
-- every list of the run, its size then; a close rolls back to it.
-- Known limit: tables keyed by name (killCounts, bossInfo) stay as they are.
-- ---------------------------------------------------------
local KEEP_NUMBERS = {   -- clocks and state, never rolled back
    startTime = true, lastSeen = true, lastEventAt = true, lastCoreSeenAt = true,
    graceUntil = true, leftAt = true, apartSince = true, apartFrom = true, partyAt = true,
    reloads = true, interruptedAt = true, newSince = true, endTime = true, duration = true,
    earnedAt = true, apartSecs = true, levelStart = true, aggroSamples = true,
}

function ns.MarkRunTail(run)
    if type(run) ~= "table" then return end
    local nums, lens = {}, {}
    for k, v in pairs(run) do
        if type(v) == "number" and not KEEP_NUMBERS[k] then
            nums[k] = v
        elseif type(v) == "table" and k ~= "tailMark" and #v > 0 then
            lens[k] = #v
        end
    end
    run.tailMark = { at = Now(), nums = nums, lens = lens }
end

function ns.ClearRunTail(run)
    if type(run) == "table" then run.tailMark = nil end
end

-- Rolls the run back to its mark (if any) and clears it
function ns.DropRunTail(run)
    local m = type(run) == "table" and run.tailMark
    if type(m) ~= "table" then return false end
    for k, n in pairs(m.nums or {}) do run[k] = n end
    for k, v in pairs(run) do
        if type(v) == "table" and k ~= "tailMark" and #v > 0 then
            local keep = tonumber((m.lens or {})[k]) or 0
            for i = #v, keep + 1, -1 do v[i] = nil end
        end
    end
    run.tailMark = nil
    return true
end

local function Close(run, why, at)
    if ns.GetActiveAdventure() ~= run then return end
    ns.DropRunTail(run)
    ns.EndAdventure(why, at)
    ns.Notify("runChanged")
end

-- ---------------------------------------------------------
-- The party run
-- ---------------------------------------------------------
function ns.PartyRunTick()
    local run = ns.GetActiveAdventure()
    if not run or run.paused or ns.RunOrigin(run) ~= "party" or type(run.core) ~= "table" then return end
    local now = Now()
    local here, n = ns.HereNames()
    local ok = Grouped() and not InRaid()
    if not ok then here, n = {}, 0 end
    -- the core forms early on: people present for CORE_MIN_SECS
    run.joinSeen = type(run.joinSeen) == "table" and run.joinSeen or {}
    for name in pairs(run.joinSeen) do if not here[name] then run.joinSeen[name] = nil end end
    for name in pairs(here) do
        if not run.core[name] then
            run.joinSeen[name] = run.joinSeen[name] or now
            if now - run.joinSeen[name] >= ns.CORE_MIN_SECS and now - (run.partyAt or now) <= CORE_WINDOW then
                run.core[name] = true
            end
        end
    end
    local coreName
    for name in pairs(run.core) do if here[name] then coreName = here[name] break end end
    if coreName then
        run.lastCoreSeenAt = now
        local was = run.state
        if was == "GRACE" or was == "APART" then
            run.state, run.graceUntil, run.newSince, run.apartFrom, run.apartTickAt = "RECORDING", nil, nil, nil, nil
            ns.ClearRunTail(run)
            -- (a plain /reload is not a rejoining)
            if was == "GRACE" and not run.reloadGrace and ns.RecordAdventureLine then
                ns.RecordAdventureLine("[PARTY] " .. coreName .. " rejoined")
            end
            run.reloadGrace = nil
            ns.Debug("run", "party run: " .. coreName .. " is back")
            ns.ApartDebug("recording again")
        end
        ns.ApartTick(run)
        return
    end
    -- nobody of the core is close. Is one still grouped and online? Then
    -- they are only apart: no time limit
    local away = false
    if ok then
        ns.ForEachGroupUnit(function(u)
            local key = ns.SafeBool(UnitIsPlayer and UnitIsPlayer(u)) and ns.SafeStr(UnitName and UnitName(u))
            key = key and ns.StripRealm(key):lower()
            if key and run.core[key] and ns.GroupUnitConnected(u) then away = true end
        end)
    end
    if away then
        if run.state ~= "APART" then
            run.state, run.graceUntil, run.newSince, run.apartFrom, run.apartTickAt = "APART", nil, nil, now, now
            run.reloadGrace = nil
            ns.ClearRunTail(run)
            ns.Debug("run", "party run: a friend is apart, going on")
            ns.ApartDebug("apart")
        end
        run.apartSecs = (run.apartSecs or 0) + math.min(60, math.max(0, now - (run.apartTickAt or now)))
        run.apartTickAt = now
        ns.ApartTick(run)
        -- nothing at all for half an hour: it ends at its last event
        local lastEvent = tonumber(run.lastEventAt) or tonumber(run.lastSeen) or run.startTime or now
        if now - lastEvent >= ns.IDLE_CLOSE then
            ns.Debug("run", "party run: nothing for a long while, closing it at its last event")
            Close(run, "Party Ended", lastEvent)
        end
        return
    end
    if run.state ~= "GRACE" then
        run.state = "GRACE"
        local wait = GraceFor(run, "party", ns.PARTY_GRACE)
        run.graceUntil = now + wait
        run.newSince = n > 0 and now or nil
        run.apartFrom, run.apartTickAt = nil, nil
        ns.MarkRunTail(run)
        ns.Debug("run", "party run: nobody of the core here, waiting " .. wait .. "s")
        ns.ApartDebug("grace")
        return
    end
    if n > 0 then run.newSince = run.newSince or now else run.newSince = nil end
    if run.newSince and now - run.newSince >= ns.CORE_MIN_SECS then
        ns.Debug("run", "party run: a new party, closing the old one")
        Close(run, "Party Ended", run.lastCoreSeenAt)
    elseif now >= (tonumber(run.graceUntil) or now) then
        ns.Debug("run", "party run: grace is over")
        Close(run, "Party Ended", run.lastCoreSeenAt)
    end
end

-- ---------------------------------------------------------
-- The dungeon door
-- ---------------------------------------------------------
-- How long a dungeon left alive waits: a short while when every boss of the
-- Dungeon Journal is down, else the long wait of a repair trip (also when the
-- journal does not say how many there are)
function ns.DoorWait(run)
    local ruled = GraceFor(run, "door", nil)
    if ruled then return ruled end
    local have = #(type(run.bossKills) == "table" and run.bossKills or {})
    local total = ns.JournalBossCount and ns.JournalBossCount(run.instanceName)
    if total and have >= total then return ns.DOOR_GRACE_DONE end
    return ns.DOOR_GRACE
end

-- A door run left its dungeon alive: it waits instead of ending
function ns.RunLeftDoor(run)
    if type(run) ~= "table" or run.paused or ns.RunOrigin(run) ~= "door" then return false end
    if run.state == "DOOR_GRACE" then return true end
    run.state = "DOOR_GRACE"
    run.leftAt = Now()
    local wait = ns.DoorWait(run)
    run.graceUntil = run.leftAt + wait
    run.apartSince = nil
    ns.NoteRunInstanceDoor(false)
    -- (after the "Left ..." line: that one is the book's last)
    ns.MarkRunTail(run)
    ns.Debug("run", "left the dungeon, waiting " .. wait .. "s: " .. tostring(run.instanceName))
    return true
end

-- Back inside the same dungeon: the same run goes on
function ns.RunBackAtDoor(run)
    if type(run) ~= "table" or run.state ~= "DOOR_GRACE" then return false end
    run.state = "INSIDE"
    run.leftAt, run.graceUntil, run.apartSince = nil, nil, nil
    ns.ClearRunTail(run)
    ns.NoteRunInstanceDoor(true)
    return true
end

-- A door run in its grace ends where it was left
function ns.CloseDoorRun(run, why)
    if type(run) ~= "table" then return end
    Close(run, why or "Left Instance", tonumber(run.leftAt))
end

local lastTick, gateAt
function ns.DoorRunTick(timed)
    local run = ns.GetActiveAdventure()
    if not run or run.paused or ns.RunOrigin(run) ~= "door" then return end
    local now = Now()
    local _, inside = ns.InstanceKind()
    local ghost = ns.SafeBool(UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))
    if run.state ~= "DOOR_GRACE" then
        -- alive outside without a loading screen (released, then walked
        -- or was resurrected outside); only the timer looks, the game's
        -- instance info can lag a moment behind a loading screen
        if timed and (run.kind == "dungeon" or run.isRaid) and not inside and not ghost then ns.RunLeftDoor(run) end
        return
    end
    if now >= (tonumber(run.graceUntil) or now) then
        Close(run, "Left Instance", tonumber(run.leftAt))
        return
    end
    -- the party gone for good, longer than the party grace
    -- (a raid is not bound to a party: the people near it come and go)
    if not run.isRaid and (run.fromParty or (ns.RunHadCompany and ns.RunHadCompany(run))) then
        local _, n = ns.HereNames()
        if not Grouped() or n == 0 then
            run.apartSince = run.apartSince or now
            if now - run.apartSince >= ns.PARTY_GRACE then Close(run, "Party Ended", tonumber(run.leftAt)) end
        else
            run.apartSince = nil
        end
    end
end

-- ---------------------------------------------------------
-- One tick for both (every 15 seconds and on group changes)
-- ---------------------------------------------------------
function ns.RunGraceTick(timed)
    local run = ns.GetActiveAdventure()
    if not run then lastTick, gateAt = nil, nil return end
    local now = Now()
    -- minutes spent away from the keyboard do not count for a book's worth
    if lastTick and not run.paused and ns.SafeBool(UnitIsAFK and UnitIsAFK("player")) then
        run.afkSecs = (run.afkSecs or 0) + math.min(60, math.max(0, now - lastTick))
    end
    lastTick = now
    ns.PartyRunTick()
    ns.DoorRunTick(timed)
    -- every minute a party run asks whether it has earned its book
    if run.earnedAt == nil and (not gateAt or now - gateAt >= 60) and ns.PartyGateTick then
        gateAt = now
        ns.PartyGateTick(run)
    end
end

ns.On({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_UNGHOST", "PLAYER_ALIVE" }, function()
    ns.RunGraceTick()
end)
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(15, function() ns.RunGraceTick(true) end)
end
