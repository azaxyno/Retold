local ADDON_NAME, ns = ...

-- =========================================================
-- People (0.8.0: split out of Runs.lua): the party roster of a run,
-- party gear and member roles.
-- =========================================================

-- =========================================================
-- Party roster (0.6.4). Each group member is one entry, found again by
-- their GUID or name. A member only joins the roster once you have seen
-- them near you during the run (inside the instance for a dungeon or
-- raid), so someone invited by mistake and removed, or who never zoned
-- in, is left out. Members in the group for under a minute in all are
-- dropped when the run ends. The role kept is the one each member ended
-- the run with (people fix their roles mid-run), unless they held it only
-- briefly; then it is the role they held longest.
-- =========================================================
local ROSTER_MIN_SECS = 60    -- shorter group time: dropped at the end
local ROLE_FINAL_SECS = 120   -- a last role held this long wins

local function FirstOf(name)
    return (tostring(name or ""):match("^(%S+)") or ""):lower()
end
local function HasLastName(name)
    return tostring(name or ""):find("%S%s+%S") ~= nil
end

-- The entry for this member in list, or nil. "Tavish" and "Tavish Ironbrook"
-- are one member when nobody else in the list is a Tavish: first names
-- repeat on Forever, only first and last name together are unique.
local function FindMember(list, guid, name)
    local low = name:lower()
    for _, p in ipairs(list) do
        if guid and p.guid == guid then return p end
    end
    for _, p in ipairs(list) do
        if (p.name or ""):lower() == low and not (guid and p.guid and p.guid ~= guid) then return p end
    end
    local first, hit, hits = FirstOf(name), nil, 0
    for _, p in ipairs(list) do
        if FirstOf(p.name) == first and not (guid and p.guid and p.guid ~= guid) then
            hit, hits = p, hits + 1
        end
    end
    if hits == 1 and (not HasLastName(name) or not HasLastName(hit.name)) then return hit end
    return nil
end

-- Seen near you: you, or a member your client can see (about 100 yards),
-- and for a dungeon or raid only while you are inside it
local function MemberHere(unit, run)
    if unit == "player" then return true end
    if run.kind ~= "world" then
        local _, inside = ns.InstanceKind()
        if not inside then return false end
    end
    if not UnitIsVisible then return true end
    local ok, vis = pcall(UnitIsVisible, unit)
    return ok and vis == true
end

-- Adds the time since the last check to the member's current role
local function CountRoleTime(p, now)
    if p.roleNow and p.roleAt then
        p.roleTime = p.roleTime or {}
        p.roleTime[p.roleNow] = (p.roleTime[p.roleNow] or 0) + math.max(0, now - p.roleAt)
    end
    p.roleAt = now
end

-- The role to show: the last assigned one while it is held (live) or if
-- it was held long enough, else the assigned one held longest, else the
-- guess
local function ChooseRole(p, final)
    -- 0.6.5: a role the player set by hand wins until they undo it
    if p.roleByHand then
        p.role, p.roleGuessed = p.roleByHand, false
        return
    end
    local times = p.roleTime or {}
    local last = p.roleLast
    if last and ((not final and p.roleNow == last) or (times[last] or 0) >= ROLE_FINAL_SECS) then
        p.role, p.roleGuessed = last, false
        return
    end
    local best, bestT = nil, -1
    for r, t in pairs(times) do
        if t > bestT then best, bestT = r, t end
    end
    best = best or last
    if best then
        p.role, p.roleGuessed = best, false
    elseif p.guessRole then
        p.role, p.roleGuessed = p.guessRole, true
    end
end

-- Adds the time since the last check to the member's group time
local function CountGroupTime(p, now, inGroup)
    if p.inGroup and p.groupAt then
        p.groupSecs = (p.groupSecs or 0) + math.max(0, now - p.groupAt)
    end
    p.inGroup = inGroup or nil
    p.groupAt = inGroup and now or nil
end

-- 1.0: whether anyone besides you was in the run's party (for "Finish
-- the book here?" when the party breaks up)
function ns.RunHadCompany(run)
    local me = ns.StripRealm(UnitName and UnitName("player")) or ""
    me = me:match("^(%S+)") or me
    for _, p in ipairs(type(run) == "table" and type(run.participants) == "table" and run.participants or {}) do
        local first = type(p.name) == "string" and p.name:match("^(%S+)")
        if first and ns.StripRealm(first) ~= me then return true end
    end
    return false
end

-- 1.1.0: one name per member. The game gives a member's first name alone
-- at times (out of sight, inside a dungeon) and the full name a second
-- later, so "Corvin" and "Corvin Tinkerfoot" are one person. A first
-- name alone becomes the run's full name for it when exactly one member
-- (or candidate) of the run has that first name; otherwise it is kept.
local function RosterLists(run)
    return { type(run.participants) == "table" and run.participants or {},
             type(run.candidates) == "table" and run.candidates or {} }
end
function ns.RunMemberName(name, run)
    run = run or ns.GetActiveAdventure()
    if type(name) ~= "string" or name == "" or HasLastName(name) or type(run) ~= "table" then return name end
    local first, hit, hits = FirstOf(name), nil, 0
    for _, list in ipairs(RosterLists(run)) do
        for _, p in ipairs(list) do
            local n = type(p) == "table" and p.name
            if type(n) == "string" and n ~= hit and HasLastName(n) and FirstOf(n) == first then hit, hits = n, hits + 1 end
        end
    end
    return hits == 1 and hit or name
end

-- The run's name for a member found by GUID (live runs only: a finished
-- run keeps no GUIDs), or nil
function ns.RunMemberByGuid(guid, run)
    run = run or ns.GetActiveAdventure()
    if not guid or type(run) ~= "table" then return nil end
    for _, list in ipairs(RosterLists(run)) do
        for _, p in ipairs(list) do
            if type(p) == "table" and p.guid == guid and type(p.name) == "string" then return p.name end
        end
    end
    return nil
end

-- A count per name (deathsBy) with a first name alone folded into the
-- full name it stands for: the one full name in the counts with that first
-- name, else the run's roster. Read time only: the saved counts stay as
-- they are, so runs recorded before 1.1.0 read right too. A new table.
function ns.FoldNameCounts(counts, run)
    local out, firsts = {}, {}
    if type(counts) ~= "table" then return out end
    for who in pairs(counts) do
        if type(who) == "string" and HasLastName(who) then
            local f = FirstOf(who)
            firsts[f] = (firsts[f] == nil) and who or false -- false: two full names share it
        end
    end
    for who, n in pairs(counts) do
        local to = who
        if type(who) == "string" and not HasLastName(who) then
            local f = firsts[FirstOf(who)]
            if f then to = f elseif f == nil then to = ns.RunMemberName(who, type(run) == "table" and run or {}) end
        end
        out[to] = (out[to] or 0) + (tonumber(n) or 0)
    end
    return out
end

-- 1.1.0: a feature may keep some people off a run's roster and look at it
-- again after every sync (a raid names only the inner circle, and counts the
-- rest). ns.RegisterRosterHook{ skip = fn(unit, name, guid, run) -> true to
-- leave that person out, done = fn(run) }.
local rosterHooks = {}
function ns.RegisterRosterHook(def)
    if type(def) == "table" then rosterHooks[#rosterHooks + 1] = def end
end

function ns.SyncAdventureRoster()
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused then return end
    local run = activeRun
    run.participants = run.participants or {}
    run.candidates = run.candidates or {}
    local now = time()
    local seen = {}

    local function AddOrUpdateUnit(unit)
        if not UnitExists(unit) or not ns.SafeBool(UnitIsPlayer(unit)) then return end
        local fullName = ns.GetUnitFullName(unit) or ns.StripRealm(UnitName(unit))
        if not fullName or fullName == "" then return end
        local guid = UnitGUID and ns.SafeStr(UnitGUID(unit)) or nil
        if unit ~= "player" then
            for _, h in ipairs(rosterHooks) do
                if h.skip then
                    local ok, left = pcall(h.skip, unit, fullName, guid, run)
                    if ok and left then return end
                end
            end
        end

        local p = FindMember(run.participants, guid, fullName)
        if not p then
            p = FindMember(run.candidates, guid, fullName)
            if not p then
                p = { name = fullName }
                table.insert(run.candidates, p)
            end
            -- a candidate joins the roster once seen near you
            if MemberHere(unit, run) then
                for i, c in ipairs(run.candidates) do
                    if c == p then table.remove(run.candidates, i) break end
                end
                table.insert(run.participants, p)
                ns.Debug("run", "roster: " .. fullName)
            end
        end
        seen[p] = true
        -- "Tavish" becomes "Tavish Ironbrook" once the full name is known
        if HasLastName(fullName) and not HasLastName(p.name) then p.name = fullName end
        p.guid = p.guid or guid

        local lvl = ns.SafeNum(UnitLevel(unit))
        if lvl and lvl > 0 then p.level = tostring(lvl) end
        -- 0.6.4: race and sex, for their shadow in the story scenes
        if UnitRace then
            local okR, raceName, _, raceID = pcall(UnitRace, unit)
            raceID = okR and ns.SafeNum(raceID) or nil
            raceName = okR and ns.SafeStr(raceName) or nil
            if raceID then p.race = raceID end
            if raceName and raceName ~= "" then p.raceName = raceName end
        end
        if UnitSex then
            local okS, sex = pcall(UnitSex, unit)
            sex = okS and ns.SafeNum(sex) or nil
            if sex == 2 or sex == 3 then p.sex = sex end
        end
        local clsLoc, clsFile = UnitClass(unit)
        clsLoc = ns.SafeStr(clsLoc) or ""
        clsFile = ns.SafeStr(clsFile) or ""
        if clsLoc ~= "" then p.class = clsLoc end
        if clsFile ~= "" then p.classFile = clsFile end

        local role, guessed = ns.GetUnitRole(unit)
        CountRoleTime(p, now)
        if role and role ~= "NONE" and not guessed then
            p.roleNow, p.roleLast = role, role
        else
            p.roleNow = nil
            if role and role ~= "NONE" then p.guessRole = role end
        end
        ChooseRole(p)
        p.role = p.role or "NONE"
        if p.roleGuessed == nil then p.roleGuessed = guessed end

        -- Guildmates: party members in your own guild
        local myGuild = ns.SafeStr(GetGuildInfo("player"))
        local theirGuild = ns.SafeStr(GetGuildInfo(unit))
        if theirGuild and theirGuild ~= "" then p.guild = theirGuild end
        if unit ~= "player" and myGuild and theirGuild and myGuild ~= "" and myGuild == theirGuild then p.guildmate = true end

        -- 0.5.0: the run keeps its own copy of the companion's notes, so an
        -- old Full Log still reads right after the companion is deleted
        if RetoldDB and RetoldDB.players and unit ~= "player" then
            local pKey = ns.FindPlayerKey(p.name, true)
            local comp = pKey and RetoldDB.players[pKey]
            if comp then
                if (comp.note or "") ~= "" then p.note = comp.note end
                p.cid = comp.cid or p.cid
                p.relationship = (comp.relationship or "") ~= "" and comp.relationship or p.relationship
                p.tone = (comp.tone or "") ~= "" and comp.tone or p.tone
            end
        end
        p.note = p.note or ""
        -- Pet: "Name (Family)", e.g. "Snips (Crab)"
        local petUnit = (unit == "player" and "pet") or (unit:match("^party%d$") and ("partypet" .. unit:sub(6))) or (unit:match("^raid%d+$") and ("raidpet" .. unit:sub(5))) or nil
        local petDesc = petUnit and UnitExists(petUnit) and ns.GetPetDescriptor(petUnit) or nil
        if petDesc then p.pet = petDesc end
    end

    AddOrUpdateUnit("player")
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do AddOrUpdateUnit("raid" .. i) end
    else
        for i = 1, 4 do AddOrUpdateUnit("party" .. i) end
    end
    if ns.InspectPartyGear then ns.InspectPartyGear() end
    -- group time, and the role clock stops for members who left
    for _, list in ipairs({ run.participants, run.candidates }) do
        for _, p in ipairs(list) do
            CountGroupTime(p, now, seen[p])
            if not seen[p] then
                CountRoleTime(p, now)
                p.roleNow = nil
            end
        end
    end
    for _, h in ipairs(rosterHooks) do
        if h.done then
            local ok, err = pcall(h.done, run)
            if not ok then ns.Debug("error", "roster hook: " .. tostring(err)) end
        end
    end
end

-- Run end: closes the clocks, drops members who were in the group under
-- a minute (never you), and clears the working fields (groupSecs stays,
-- so a resumed run keeps counting)
-- 0.6.4: a roster as it should read, for runs and stories recorded
-- before the fix: "Tavish" folds into "Tavish Ironbrook" when only one Tavish
-- is listed, and a name listed twice is listed once. Returns new tables;
-- the saved roster is unchanged.
-- 1.0: a live run (not yet finished) leaves out the same strays the run's
-- end drops: a member who left after under a minute in the group (a stray
-- invite read as "three friends" in a book of a run made alone). The
-- first entry, the one who recorded it, always stays.
function ns.MergedRoster(list)
    local out, byName = {}, {}
    for i, p in ipairs(type(list) == "table" and list or {}) do
        local stray = i > 1 and type(p) == "table" and not p.inGroup and tonumber(p.groupSecs) ~= nil
            and tonumber(p.groupSecs) < ROSTER_MIN_SECS
        if type(p) == "table" and type(p.name) == "string" and p.name ~= "" and not stray then
            local low = p.name:lower()
            local e = byName[low]
            if not e then
                e = {}
                for k, v in pairs(p) do e[k] = v end
                byName[low] = e
                table.insert(out, e)
            else
                for k, v in pairs(p) do if e[k] == nil then e[k] = v end end
            end
        end
    end
    for i = #out, 1, -1 do
        local p = out[i]
        if not HasLastName(p.name) then
            local first, hit, hits = FirstOf(p.name), nil, 0
            for _, q in ipairs(out) do
                if q ~= p and HasLastName(q.name) and FirstOf(q.name) == first then hit, hits = q, hits + 1 end
            end
            if hits == 1 then
                for k, v in pairs(p) do if hit[k] == nil or hit[k] == "" then hit[k] = v end end
                table.remove(out, i)
            end
        end
    end
    return out
end

-- 0.6.4: race and sex for people already in your runs and stories. Older
-- runs never recorded them, so their shadows were unknown; when you see
-- that player again (group, target, mouseover) the gap is filled in.
local learned = {}
function ns.LearnLooks(unit)
    local activeRun = ns.GetActiveAdventure()
    if not unit or not UnitExists(unit) or not ns.SafeBool(UnitIsPlayer(unit)) or not UnitRace or not UnitSex then return end
    local full = ns.GetUnitFullName and ns.GetUnitFullName(unit)
    if not full or full == "" or learned[full] then return end
    local okR, raceName, _, raceID = pcall(UnitRace, unit)
    local okS, sex = pcall(UnitSex, unit)
    raceID, sex = okR and ns.SafeNum(raceID) or nil, okS and ns.SafeNum(sex) or nil
    if not raceID or not (sex == 2 or sex == 3) then return end
    raceName = okR and ns.SafeStr(raceName) or nil
    learned[full] = true
    local low, first = full:lower(), FirstOf(full)
    local function Fill(list)
        if type(list) ~= "table" then return end
        -- a short name counts only when no other "<first> <last>" is listed
        local others = 0
        for _, p in ipairs(list) do
            if type(p) == "table" and HasLastName(p.name) and FirstOf(p.name) == first and (p.name or ""):lower() ~= low then others = others + 1 end
        end
        for _, p in ipairs(list) do
            if type(p) == "table" and not p.race and type(p.name) == "string" then
                local n = p.name:lower()
                if n == low or (others == 0 and not HasLastName(p.name) and FirstOf(p.name) == first) then
                    p.race, p.sex, p.raceName = raceID, sex, p.raceName or raceName
                end
            end
        end
    end
    local db = RetoldDB or {}
    for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do Fill(adv.participants) end
    for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
        if not ns.IsGift(st) then Fill(st.participants) end
    end
    if activeRun then Fill(activeRun.participants) end
end

local function FinishRoster(run)
    -- (a cut-short run closed at a later login counts time up to its own end)
    local now = (ns.RunClosingAt and ns.RunClosingAt()) or time()
    local kept = {}
    for _, p in ipairs(run.participants or {}) do
        CountGroupTime(p, now, false)
        CountRoleTime(p, now)
        p.roleNow = nil
        ChooseRole(p, true)
        p.role = p.role or "NONE"
        local me = p.name == run.char or (p.guid and UnitGUID and p.guid == ns.SafeStr(UnitGUID("player")))
        if me or p.groupSecs == nil or p.groupSecs >= ROSTER_MIN_SECS then
            table.insert(kept, p)
        else
            ns.Debug("run", "roster: dropped " .. tostring(p.name) .. " (" .. tostring(p.groupSecs or 0) .. "s in group)")
        end
        p.guid, p.roleNow, p.roleAt, p.roleLast, p.roleTime = nil, nil, nil, nil, nil
        p.guessRole, p.inGroup, p.groupAt = nil, nil, nil
    end
    run.participants = kept
    run.candidates = nil
end

-- The roster follows the live run (ns.OnRun in Runs.lua)
ns.OnRun("started", function() ns.SyncAdventureRoster() end)
ns.OnRun("ending", function(run)
    ns.SyncAdventureRoster()
    FinishRoster(run)
end)

-- =========================================================
-- 0.6.4: Record party gear. While a run records, each party member
-- is inspected once (the game's own Inspect), out of combat and in range,
-- one at a time every few seconds, and the gear they wore is kept on
-- their roster entry. Never while the player's own Inspect window is
-- open; ClearInspectPlayer after each. Off (partyGear) = nobody inspected.
-- =========================================================
-- 1.0 (the author: more likenesses): a miss is tried again later, further apart
-- each time (15 s, 30 s, 1 min ... at most 5 min, 8 tries a run), an
-- inspect that came back before its items is read once more, and the end
-- of a fight or a resumed run looks again.
do
    local busy, scheduled = nil, false
    local tries, nextAt = {}, {}
    local STEP, WAIT, MOST = 5, 4, 8   -- 0.8.0: 5 s apart, well under the server's limit
    local Step
    local function Now() return (GetTime and tonumber(GetTime())) or time() end
    local function Later(sec)
        if scheduled or not (C_Timer and C_Timer.After) then return end
        scheduled = true
        C_Timer.After(sec, function() scheduled = false Step() end)
    end
    local function InspectOpen() return InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown() end
    local function UnitOf(name)
        local hit
        ns.ForEachGroupUnit(function(u) if not hit and ns.GetUnitFullName(u) == name then hit = u end end)
        return hit
    end
    local function Missed(name)
        local n = tries[name] or 0
        nextAt[name] = Now() + math.min(300, 15 * 2 ^ math.max(0, n - 1))
        if n >= MOST then ns.Debug("run", "party gear: gave up on " .. tostring(name) .. " after " .. n .. " tries") end
    end
    local function Done(got)
        if busy and not got then Missed(busy.p.name) end
        if busy and ClearInspectPlayer and not InspectOpen() then pcall(ClearInspectPlayer) end
        busy = nil
        Later(STEP)
    end
    local function Wanted(p, me)
        return p.name ~= me and not p.gear and (tries[p.name] or 0) < MOST
    end
    Step = function()
        local run = ns.GetActiveAdventure()
        if busy or not run or run.paused or not ns.Get("partyGear") or not NotifyInspect then return end
        if (InCombatLockdown and InCombatLockdown()) or InspectOpen() then Later(STEP) return end
        local me, now = ns.PlayerName(), Now()
        for _, p in ipairs(run.participants or {}) do
            if Wanted(p, me) and (nextAt[p.name] or 0) <= now then
                local u = UnitOf(p.name)
                local can = u and CanInspect and select(2, pcall(CanInspect, u, false))
                local near = u and (not CheckInteractDistance or select(2, pcall(CheckInteractDistance, u, 1)))
                if can and near then
                    tries[p.name] = (tries[p.name] or 0) + 1
                    busy = { p = p, unit = u, guid = UnitGUID and ns.SafeStr(UnitGUID(u)) }
                    local token = busy
                    if ns.NoteServerCall then ns.NoteServerCall("party gear inspect") end
                    if not pcall(NotifyInspect, u) then busy = nil Missed(p.name) Later(STEP) return end
                    C_Timer.After(WAIT, function() if busy == token then Done(false) end end)
                    return
                end
            end
        end
        -- someone may come into range later, or their next try is due
        local soon
        for _, p in ipairs(run.participants or {}) do
            if Wanted(p, me) then
                local wait = math.max(10, (nextAt[p.name] or 0) - now)
                soon = soon and math.min(soon, wait) or wait
            end
        end
        if soon then Later(soon) end
    end
    local function Read(token)
        if ns.GetUnitFullName(token.unit) ~= token.p.name then return false end
        local gear = ns.UnitGear(token.unit)
        if #gear == 0 then return false end
        token.p.gear = gear
        ns.Debug("run", "party gear: " .. token.p.name .. " (" .. #gear .. ", try " .. tostring(tries[token.p.name]) .. ")")
        -- 0.7.0: and how they looked (transmog), for their likeness
        local look = ns.InspectLook and ns.InspectLook(token.unit)
        if look then token.p.look = look end
        return true
    end
    ns.On("INSPECT_READY", function(_, guid)
        if not busy or (busy.guid and guid and ns.SafeStr(guid) ~= busy.guid) then return end
        local token = busy
        -- item links can trail the event by a moment (1.0: and once more)
        C_Timer.After(0.5, function()
            if busy ~= token then return end
            if Read(token) then Done(true) return end
            C_Timer.After(1.5, function()
                if busy ~= token then return end
                Done(Read(token))
            end)
        end)
    end)
    function ns.InspectPartyGear()
        if ns.GetActiveAdventure() and ns.Get("partyGear") then Later(STEP) end
    end
    function ns.ResetPartyGearTries() tries, nextAt = {}, {} end
    ns.OnRun("start", ns.ResetPartyGearTries)
    ns.OnRun("resumed", ns.InspectPartyGear)
    ns.On("PLAYER_REGEN_ENABLED", function() ns.InspectPartyGear() end)
end

-- The roles a class can take. The game's own spec list wins when it has
-- one; Forever's classic classes fall back to this table.
ns.CLASS_ROLES = {
    WARRIOR = { "TANK", "DAMAGER" },
    PALADIN = { "TANK", "HEALER", "DAMAGER" },
    DRUID = { "TANK", "HEALER", "DAMAGER" },
    PRIEST = { "HEALER", "DAMAGER" },
    SHAMAN = { "HEALER", "DAMAGER" },
    HUNTER = { "DAMAGER" }, ROGUE = { "DAMAGER" }, MAGE = { "DAMAGER" }, WARLOCK = { "DAMAGER" },
}
local CLASS_IDS = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
local ROLE_ORDER = { TANK = 1, HEALER = 2, DAMAGER = 3 }
local classRoleCache = {}
function ns.ClassRoles(classFile)
    classFile = tostring(classFile or ""):upper()
    if classRoleCache[classFile] then return classRoleCache[classFile] end
    local found, list = {}, {}
    local id = CLASS_IDS[classFile]
    if id and GetNumSpecializationsForClassID and GetSpecializationInfoForClassID then
        local ok, n = pcall(GetNumSpecializationsForClassID, id)
        for i = 1, (ok and tonumber(n) or 0) do
            local okI, _, _, _, _, role = pcall(GetSpecializationInfoForClassID, id, i)
            role = okI and ns.SafeStr(role) or nil
            if role and ROLE_ORDER[role] and not found[role] then found[role] = true table.insert(list, role) end
        end
    end
    if #list == 0 then list = ns.CLASS_ROLES[classFile] or { "TANK", "HEALER", "DAMAGER" } end
    table.sort(list, function(a, b) return ROLE_ORDER[a] < ROLE_ORDER[b] end)
    classRoleCache[classFile] = list
    return list
end

-- Sets a member's role by hand (it wins over what the game reports later).
-- role nil undoes it: the recorded role comes back.
function ns.SetMemberRole(advId, name, role)
    local activeRun = ns.GetActiveAdventure()
    local adv = ns.FindAdventure(advId)
    if not adv then return false, "Pick a recording first." end
    -- the member, and an older first-name-only entry of the same person
    local hits = {}
    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
        if type(p) == "table" and type(p.name) == "string"
            and (p.name == name or (not HasLastName(p.name) and FirstOf(p.name) == FirstOf(name))) then
            table.insert(hits, p)
        end
    end
    if #hits == 0 then return false, "That member is not in this run." end
    if role then
        local ok = false
        local cls
        for _, h in ipairs(hits) do cls = cls or ns.ClassToken(h.classFile) or ns.ClassToken(h.class) end
        for _, r in ipairs(ns.ClassRoles(cls)) do if r == role then ok = true end end
        if not ok then return false, "A " .. tostring(hits[1].class or "member") .. " can't take that role." end
    end
    for _, h in ipairs(hits) do
        h.roleByHand = role or nil
        ChooseRole(h, adv ~= activeRun)
        h.role = h.role or "NONE"
    end
    if adv.exportText then adv.exportText = ns.BuildAdventureFullLog(adv) end
    ns.Notify("runChanged", adv)
    return true
end
