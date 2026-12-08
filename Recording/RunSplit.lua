local ADDON_NAME, ns = ...

-- =========================================================
-- RunSplit (0.8.3): a run that went on as another character. Up to 0.8.2
-- a recording could be picked up by another character of the account
-- (a quick character switch looked like a /reload, and "Resume writing"
-- asked no one whose run it was). Seen: Elaini's Dun Morogh run went on
-- with Aloria's quests in the Barrens and Thunder Bluff.
--
-- Saved-data step 17 calls ns.SplitMixedRuns(db). A run is mixed when its
-- party holds another character of this account who was never grouped
-- with it (no group time: the account plays one character at a time), and
-- the run was picked up again ([RESUMED] or [RELOAD]) just before that
-- character first shows in its timeline. It is cut there: the first part
-- stays the recorder's run (cut short there), the rest becomes a new run
-- of the other character. Only a clean cut is made: when the second part
-- holds fights, kills, deaths, levels or bosses (counted in the run's
-- totals, which can't be split), the run is left as it is.
-- =========================================================

local MESSY = { "%[FIGHTS?%]", "%[KILL%]", "%[DEATH%]", "%[LEVEL%]", "%[BOSS", "%[WIPE%]", "%[PVP" }

local function Lines(run)
    return type(run.fullTimeline) == "table" and run.fullTimeline or {}
end

-- seconds of the day a timeline line was stamped at ("[09:30:07] ...")
local function Clock(line)
    local h, m, s = tostring(line):match("^%[(%d+):(%d+):(%d+)%]")
    if not h then return nil end
    return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)
end

-- Seconds after the run's first line, for each line (a clock that goes
-- back means the next day)
local function Offsets(lines)
    local out, base, day, last = {}, nil, 0, nil
    for i, line in ipairs(lines) do
        local c = Clock(line)
        if c then
            base = base or c
            if last and c < last then day = day + 1 end
            last = c
            out[i] = day * 86400 + c - base
        else
            out[i] = out[i - 1] or 0
        end
    end
    return out
end

local function Escape(s)
    return (s:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

-- the line names this character (full name, or first name as a word)
local function Names(line, full)
    local plain = ns.StripColors and ns.StripColors(line) or line
    if plain:find(full, 1, true) then return true end
    local first = full:match("^(%S+)")
    if not first then return false end
    return plain:find("%f[%w]" .. Escape(first) .. "%f[^%w]") ~= nil
end

local function Stamp(at, fmt)
    if not (date and at) then return nil end
    local ok, s = pcall(date, fmt, at)
    return ok and s or nil
end

-- The place a part of a run went first ("Travelled to The Barrens",
-- "Entered Agama'gor (The Barrens)")
local function FirstPlace(lines, from)
    for i = from, #lines do
        local p = lines[i]:match("%[PLACE%] Travelled to (.-)%s*$")
            or lines[i]:match("%[PLACE%] Entered .- %((.-)%)")
        if p and p ~= "" then return p end
    end
    return nil
end

-- Where to cut `run` because of `alt`, or nil: the index of the line
-- where it was picked up again
local function CutAt(run, alt)
    local lines = Lines(run)
    local first
    for i, line in ipairs(lines) do
        if Names(line, alt) then first = i break end
    end
    if not first then return nil end
    for k = first - 1, 2, -1 do
        if lines[k]:find("%[RESUMED%]") or lines[k]:find("%[RELOAD%]") then
            for i = k + 1, #lines do
                for _, pat in ipairs(MESSY) do
                    if lines[i]:find(pat) then return nil end
                end
            end
            return k
        end
    end
    return nil
end

-- The other character of this account in the run's party, never grouped
-- with it, or nil
local function Intruder(run, accountSet)
    if type(run.participants) ~= "table" or not run.char then return nil end
    for i, p in ipairs(run.participants) do
        local name = type(p) == "table" and p.name
        if name and not ns.SameCharacter(name, run.char) and accountSet[(ns.StripRealm(name) or ""):lower()]
            and (tonumber(p.groupSecs) or 0) == 0 then
            return p, i
        end
    end
    return nil
end

-- Moves the items of `list` that `fn` picks into a new list
local function Take(list, fn)
    local kept, taken = {}, {}
    for _, v in ipairs(type(list) == "table" and list or {}) do
        if fn(v) then taken[#taken + 1] = v else kept[#kept + 1] = v end
    end
    return kept, taken
end

-- way, wayParty and snaps entries start with their second in the run
-- ("R|35666|..." or "35654|..."): the first part keeps those before the cut
local function Before(list, cut, pattern)
    if type(list) ~= "table" then return list end
    local kept = {}
    for _, e in ipairs(list) do
        local s = type(e) == "string" and tonumber(e:match(pattern)) or nil
        if not s or s < cut then kept[#kept + 1] = e end
    end
    return kept
end

-- Splits one run; returns the new run of the other character, or nil
function ns.SplitMixedRun(run, accountSet)
    if type(run) ~= "table" or type(run.fullTimeline) ~= "table" then return nil end
    local p, pi = Intruder(run, accountSet)
    if not p then return nil end
    local alt = p.name
    local k = CutAt(run, alt)
    if not k then return nil end
    local lines = Lines(run)
    local offs = Offsets(lines)
    local start = tonumber(run.startTime) or time()
    local cutAt = start + offs[k]
    local headEnd = start + offs[k - 1]
    local head, tail = {}, {}
    for i = 1, k - 1 do head[#head + 1] = lines[i] end
    for i = k + 1, #lines do tail[#tail + 1] = lines[i] end
    local function InTail(text)
        for _, l in ipairs(tail) do if l:find(text, 1, true) then return true end end
        return false
    end
    local function InHead(text)
        for _, l in ipairs(head) do if l:find(text, 1, true) then return true end end
        return false
    end

    -- the other character's part, as its own run
    local zone = FirstPlace(lines, k + 1) or run.zone or "Adventure"
    local clock = lines[k]:match("^(%[%d+:%d+:%d+%])") or "[00:00:00]"
    table.insert(tail, 1, clock .. " Adventure began in " .. zone)
    local quests = 0
    for _, l in ipairs(tail) do if l:find("%[QUEST%] Completed:") then quests = quests + 1 end end
    local keyLoot
    run.keyLoot, keyLoot = Take(run.keyLoot, function(e) return type(e) == "table" and e.looter and ns.SameCharacter(e.looter, alt) end)
    local milestones
    run.milestones, milestones = Take(run.milestones, function(m) return type(m) == "string" and Names(m, alt) and InTail(m) end)
    local places
    run.places, places = Take(run.places, function(pl) return type(pl) == "string" and not InHead(pl) and InTail(pl) end)
    local shots
    run.shots, shots = Take(run.shots, function(sh) return type(sh) == "table" and tonumber(sh.at) and sh.at >= cutAt end)
    local highlights
    run.highlights, highlights = Take(run.highlights, function(h) return type(h) == "string" and InTail((h:gsub("^%[[%d:]+%]%s*", ""))) end)
    table.remove(run.participants, pi)
    local level = tonumber(p.level)
    local endTime = tonumber(run.endTime) or (start + offs[#lines])
    local other = {
        id = tostring(cutAt) .. "_" .. tostring(math.random(100, 999)),
        code = ns.MakeRunCode and ns.MakeRunCode(cutAt) or nil,
        title = zone, zone = zone, instanceName = zone, kind = "world", isAuto = false,
        startTime = cutAt, startDate = Stamp(cutAt, "%Y-%m-%d %H:%M") or run.startDate,
        endTime = endTime, endDate = run.endDate, duration = math.max(0, endTime - cutAt),
        lastSeen = endTime, lastEventAt = endTime,
        participants = { p }, char = alt, owner = alt,
        fullTimeline = tail, keyLoot = keyLoot, milestones = milestones, places = places,
        shots = shots, highlights = highlights, questsDone = quests,
        wipes = 0, deaths = 0, bossKills = {}, bossInfo = {}, kills = {}, killCounts = {}, foesDefeated = 0,
        coin = 0, pvpKills = 0, pvpDeaths = 0, reloads = 0, paused = false, aggroHeld = {}, aggroSamples = 0,
        levelStart = level, levelEnd = level,
        addonVersion = run.addonVersion, clientBuild = run.clientBuild,
        splitFrom = ns.RunCode and ns.RunCode(run) or run.code,
    }
    p.groupSecs = nil

    -- the recorder's part, cut short where the other character came in
    local cut = cutAt - start
    run.fullTimeline = head
    run.questsDone = math.max(0, (tonumber(run.questsDone) or 0) - quests)
    run.endTime, run.lastSeen, run.lastEventAt, run.interruptedAt = headEnd, headEnd, headEnd, nil
    run.duration = math.max(0, headEnd - start)
    run.endDate = Stamp(headEnd, "%Y-%m-%d %H:%M") or run.endDate
    run.interrupted = true
    run.way = Before(run.way, cut, "^%a|(%d+)|")
    run.wayParty = Before(run.wayParty, cut, "^(%d+)|")
    run.snaps = Before(run.snaps, cut, "^(%d+)|")
    if tonumber(run.wayRest) and run.wayRest >= cut then run.wayRest = nil end
    -- both Full Logs are built again from the runs (SavedData's NormalizeRuns)
    run.exportText, other.exportText = nil, nil
    ns.Debug("info", string.format("saved data: %s's run %s went on as %s; split into two runs",
        tostring(run.char), tostring(run.code or run.title), tostring(alt)))
    return other
end

-- Every mixed run in the saved file; each new run goes in just before the
-- run it came from (the list is newest first). Returns how many.
function ns.SplitMixedRuns(db)
    local runs = type(db.adventures) == "table" and db.adventures or nil
    if not runs then return 0 end
    local _, accountSet = ns.AccountCharacters(db)
    local n = 0
    for i = #runs, 1, -1 do
        local other = ns.SplitMixedRun(runs[i], accountSet)
        if other then
            table.insert(runs, i, other)
            n = n + 1
        end
    end
    return n
end
