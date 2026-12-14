local ADDON_NAME, ns = ...

-- =========================================================
-- Runs: a run's life (start, pause, resume, end, restore after /reload),
-- its timeline, chat lines, Run IDs, shots, highlights and notes. What a
-- feature records lives with the feature (Features/Fights, Loot, People,
-- Quests); the Summary and Full Log are in RunReport.lua.
-- =========================================================

local activeRun = nil

-- 0.8.3: code that reads each line as it is written (the automatic
-- marks, Recording/Marks.lua): fn(run, entryText)
local lineWatchers = {}
function ns.OnTimelineLine(fn)
    if type(fn) == "function" then table.insert(lineWatchers, fn) end
end

local RESUME_WINDOW = 120 -- seconds: a run seen this recently resumes after /reload or disconnect

-- The Full Log lines the run itself writes: their groups (one switch
-- each in Options > Recording) and their tags (explained to the story AI)
ns.RegisterLogGroup(60, { key = "chat", label = "Group chat", cats = { "chat", "guildmates" },
    tip = "Say, yell, emotes, whispers and group chat, and which party members are your guildmates. Guild and world channels and OOC never go in." })
ns.RegisterLogGroup(70, { key = "notes", label = "Your notes", cats = { "notes" },
    tip = "The words you add to a mark with /retold mark [words] while a run records." })
ns.RegisterLogTag(180, "[HIGHLIGHT]", "a marked moment. \"yours\": the player marked it; \"auto, boss\" (or fall, wipe, level, epic, laugh): it marked itself. \"from 21:13:35\" is where it starts: the lines from then to this one are the moment. Give it a scene from what was really said and done in them, the player's own marks first. Words after the colon are the player's own, about that moment.")
ns.RegisterLogTag(190, "[NOTE]", "the player character's own thought at that moment: their inner voice, never spoken aloud.")
ns.RegisterLogTag(200, "[SHOT ID]", "a screenshot with its ID (e.g. [SHOT TPX8OK-2]); the \"Screenshots\" header list says what each shows. Pick only the ones that fit, and put each marker on its own line where it fits, copied exactly (e.g. [Shot TPX8OK-2], each once, in order), outside any color code. Retold hides markers in game; the story viewer shows the pictures.")
ns.RegisterLogTag(210, "[Party] [Say] [Emote] [Whisper]", "real chat quotes: weave them in verbatim.")

local function PreciseStamp()
    return (date and date("%H:%M:%S")) or ns.TimeOnlyStamp()
end
ns.PreciseStamp = PreciseStamp

-- Run hooks (0.8.0): a feature that keeps its own state for the live run
-- registers here, so this file never names a feature. Hooks run in the
-- order they were added (toc load order), each in a pcall.
--   "start"    a new run is about to begin (no live run yet)
--   "started"  the new run is live, before its first line
--   "resumed"  an interrupted run is live again
--   "flush"    write what you are still holding: fn(run, why), why is
--              "end", "pause" or "logout" (a logout may be a /reload that
--              goes on with the same run)
--   "ending"   the live run is closing (still live)
--   "ended"    it was saved (fn(run))
--   "restore"  a run kept through /reload or a logout is being read back:
--              fn(run, goesOn), goesOn = true when it records on, false
--              when it is closed as interrupted (it is not live yet)
local runHooks = { start = {}, started = {}, resumed = {}, flush = {}, ending = {}, ended = {}, restore = {} }
function ns.OnRun(event, fn)
    if runHooks[event] and type(fn) == "function" then table.insert(runHooks[event], fn) end
end
local function RunHooks(event, run, extra)
    for _, fn in ipairs(runHooks[event]) do
        local ok, err = pcall(fn, run, extra)
        if not ok then ns.Debug("error", "run hook " .. event .. ": " .. tostring(err)) end
    end
end

-- 1.1.0: while a cut-short run is closed at the next login its hooks read
-- "now" through this: the run's own end time, not the login's
local closingAt = nil
function ns.RunClosingAt() return closingAt end

function ns.GetActiveAdventure()
    return activeRun
end

-- /rp wipe: forget the live run without saving it
function ns.DropActiveAdventure()
    activeRun = nil
    ns.Notify("runChanged")
end

-- Seconds a run has lasted: stored for ended runs, live for the active one.
-- (0.3.x showed "0m 00s" for live runs because duration starts at 0.)
function ns.GetRunDuration(adv)
    if not adv then return 0 end
    if adv.duration and adv.duration > 0 then return adv.duration end
    if adv.startTime then
        return math.max(0, (adv.endTime or time()) - adv.startTime)
    end
    return 0
end

-- Keeps the 70 newest runs of each character (0.8.3: one character's
-- runs never push out another's). 1.1.0 (the author, 10 Dec): a run that has a
-- book is never removed, even past the cap (the book's Write again, Tell it
-- richer and memories read its Full Log), and neither is a run that just
-- ended and may still get its book. When the cap is passed, every thin run
-- (under 20 minutes, or with almost nothing in it) goes in one sweep, so
-- the cap is not met again for a while; then quiet runs, oldest first; then
-- the oldest run with no book, said in chat by name (0.6.3).
local RUN_CAP = 70
ns.RUN_TRIM = { cap = RUN_CAP, thinSecs = 20 * 60, thinLines = 15, thinFoes = 5, freshSecs = 2 * 86400 }

local function HasData(r)
    local T = ns.RUN_TRIM
    if type(r.bossKills) == "table" and #r.bossKills > 0 then return true end
    if (tonumber(r.questsDone) or 0) > 0 or (tonumber(r.deaths) or 0) > 0 or (tonumber(r.wipes) or 0) > 0 then return true end
    if (tonumber(r.foesDefeated) or 0) >= T.thinFoes then return true end
    return type(r.fullTimeline) == "table" and #r.fullTimeline >= T.thinLines
end

-- thin: under 20 minutes, or almost nothing in it
local function Thin(r)
    local secs = tonumber(r.duration) or 0
    if secs <= 0 and r.startTime and r.endTime then secs = (tonumber(r.endTime) or 0) - (tonumber(r.startTime) or 0) end
    if secs > 0 and secs < ns.RUN_TRIM.thinSecs then return true end
    return not HasData(r)
end

function ns.TrimRuns()
    local list = RetoldDB and RetoldDB.adventures
    if type(list) ~= "table" then return end
    local count = {}
    for i = 1, #list do
        local who = (ns.OwnerOf(list[i]) or "?"):lower()
        count[who] = (count[who] or 0) + 1
    end
    local over = false
    for _, n in pairs(count) do if n > RUN_CAP then over = true break end end
    if not over then return end
    local booked = {}
    for _, st in pairs(RetoldDB.stories or {}) do
        if type(st) == "table" and st.runId and (st.story or "") ~= "" then booked[st.runId] = true end
    end
    local now = time()
    local live = ns.GetActiveAdventure and ns.GetActiveAdventure()
    local function Kept(r)
        if type(r) ~= "table" then return false end
        if r == live or booked[r.id] or r.story then return true end
        -- (just ended and not judged yet: its book may still come)
        local ended = tonumber(r.endTime) or tonumber(r.startTime) or 0
        return not r.judged and now - ended < ns.RUN_TRIM.freshSecs
    end
    local removed = 0
    local function Sweep(pick, say)
        for i = #list, 1, -1 do
            local old = list[i]
            local who = (ns.OwnerOf(old) or "?"):lower()
            if count[who] > RUN_CAP and not Kept(old) and pick(old) then
                table.remove(list, i)
                count[who] = count[who] - 1
                removed = removed + 1
                if say and ns.IsMine(old) then
                    print(string.format("|cffffd100Retold|r Your oldest run (%s, %s) had no story and was removed to keep the newest %d.",
                        tostring(old.title or "Adventure"), tostring(old.startDate or "?"), RUN_CAP))
                end
                ns.Debug("run", "run cap: removed " .. tostring(old.title))
            end
        end
    end
    -- the thin ones in one sweep: every one of the character's, not just enough
    local thinOf = {}
    for i = #list, 1, -1 do
        local old = list[i]
        local who = (ns.OwnerOf(old) or "?"):lower()
        if count[who] > RUN_CAP and not Kept(old) and Thin(old) then thinOf[#thinOf + 1] = i end
    end
    for _, i in ipairs(thinOf) do
        local old = list[i]
        local who = (ns.OwnerOf(old) or "?"):lower()
        table.remove(list, i)
        count[who] = count[who] - 1
        removed = removed + 1
    end
    if #thinOf > 0 then ns.Debug("run", "run cap: swept " .. #thinOf .. " thin runs") end
    Sweep(function(r) return r.capture == "quiet" end)
    Sweep(function() return true end, true)
    if removed > 0 then ns.Notify("runChanged") end
end

local RUN_KIND_LABEL = { dungeon = "Dungeon", raid = "Raid", world = "Open world adventure" }
function ns.GetRunKindLabel(adv)
    return RUN_KIND_LABEL[(adv and adv.kind) or "world"] or "Adventure"
end


-- 0.6.3: story lines a full timeline never drops (bosses, wipes, deaths,
-- quests, levels, places, shots, notes, highlights, pauses, and the run's
-- first and last lines).
local KEEP_TAGS = { "BOSS ENGAGED", "BOSS KILL", "BOSS RESET", "WIPE", "DEATH", "QUEST", "LEVEL", "PLACE",
    "SHOT", "NOTE", "HIGHLIGHT", "MILESTONE", "PAUSED", "RESUMED", "RELOAD" }
local function LineTag(line)
    local body = tostring(line):gsub("^%[[^%]]*%]%s*", "")
    return body:match("^%[([%u ]+)"), body
end
local function KeepLine(line)
    local tag, body = LineTag(line)
    if body:find("^Adventure began") or body:find("^Adventure ended") then return true end
    -- 0.8.0: the road becomes a dungeon run, and its door crossings (the
    -- Full Log header points the AI at these lines)
    if body:find("^Entered .+: the adventure goes on as a dungeon run$") or body:find("^Entered .+: the adventure goes on as a raid run$") or body:find("^Entered .+ again$") or body:find("^Left ") then return true end
    if not tag then return false end
    for _, t in ipairs(KEEP_TAGS) do
        if tag == t or tag:sub(1, #t + 1) == t .. " " or tag:find("^" .. t .. " #") then return true end
    end
    return false
end

-- 0.8.0: over the cap, a long run thins out evenly instead of losing its
-- beginning. The weakest kind of line goes first (plain fights, spells,
-- boss HP; then warnings and plain loot; then plain chat), every other
-- one at a time, across the whole run. Chat that names a party member,
-- an item or a boss, hard fights, saves, interrupts and rare loot go last.
local WEAK = { FIGHTS = 1, SPELL = 1, AGGRO = 1, ["BOSS HP"] = 1, ["BOSS CAST"] = 1,
    DANGER = 2, ["LOW MANA"] = 2, CC = 2, PET = 2, ["PET DEATH"] = 3, NPC = 3, ["NPC EMOTE"] = 3, ["QUEST TEXT"] = 3,
    KILL = 4, SAVED = 4, INTERRUPT = 4, PARTY = 4, REZ = 4, PVP = 4 }
local function NamesOf(adv)
    local names = {}
    local function Add(n)
        n = type(n) == "string" and ns.StripColors(n):gsub("[%[%]]", ""):match("^%s*(.-)%s*$") or nil
        if n and #n >= 3 then names[#names + 1] = n:lower() end
    end
    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
        Add(p.name)
        Add(ns.SplitFullName(p.name or ""))
    end
    for _, b in ipairs(type(adv.bossKills) == "table" and adv.bossKills or {}) do Add(b) end
    for _, it in ipairs(type(adv.keyLoot) == "table" and adv.keyLoot or {}) do if type(it) == "table" then Add(it.plain) end end
    return names
end
local function Weight(line, names)
    if KeepLine(line) then return nil end
    local tag, body = LineTag(line)
    if not tag then return 3 end
    if tag == "FIGHT" then
        return (body:find(" fell", 1, true) or body:find("got low", 1, true) or body:find("brink", 1, true)) and 4 or 1
    end
    if tag == "LOOT" then
        return (body:find("(epic", 1, true) or body:find("(rare", 1, true) or body:find("(legendary", 1, true)
            or body:find("left ", 1, true) or body:find(" roll", 1, true) or body:find("put it on", 1, true)) and 4 or 2
    end
    local w = WEAK[tag] or WEAK[tag:match("^(%u+)")]
    if w then return w end
    -- chat: kept longer when it names someone or something of the run
    local said = (body:match("^%[[^%]]*%]%s*[^:]+:%s*(.*)$") or body):lower()
    for _, n in ipairs(names) do
        if said:find(n, 1, true) then return 4 end
    end
    return 3
end
local weightCache, weightSig, weightCount = {}, nil, 0
-- Thins `tl` to `cap` lines. onDrop(index) is told about each line that goes.
function ns.ThinTimeline(tl, cap, adv, onDrop)
    if #tl <= cap then return end
    local names = NamesOf(adv or {})
    adv = adv or {}
    -- a line's weight is worked out once per run (the names it looks for
    -- only grow): the cache starts again when they change
    local sig = table.concat(names, "\001")
    if weightSig ~= sig or weightCount > 4000 then weightCache, weightSig, weightCount = {}, sig, 0 end
    local cache = weightCache
    while #tl > cap do
        local low, w = 99, {}
        for i = 2, #tl - 1 do
            local line = tl[i]
            local c = cache[line]
            if c == nil then c = Weight(line, names) or false cache[line] = c weightCount = weightCount + 1 end
            w[i] = c or nil
            if w[i] and w[i] < low then low = w[i] end
        end
        local drop
        if low == 99 then
            drop = 2 -- every line is a story line: the oldest after the first
        else
            -- every other line of the weakest kind, from where the last pass stopped
            local from = adv.tlThinAt or 2
            local skip = adv.tlThinSkip
            for pass = 1, 2 do
                for i = (pass == 1 and from or 2), #tl - 1 do
                    if w[i] == low then
                        if skip then skip = false else drop = i break end
                    end
                end
                if drop then break end
                skip = false
            end
            drop = drop or 2
            adv.tlThinAt, adv.tlThinSkip = drop, true
        end
        table.remove(tl, drop)
        if onDrop then onDrop(drop) end
    end
end

-- The line each live handle points at (this session only), so a handle
-- still finds its line after a line before or after it was dropped
local handleLine = setmetatable({}, { __mode = "k" })

-- 1.1.0: a kind of run may reword or drop a line before it is written (a
-- raid night never names the strangers of its company):
-- ns.RegisterLineGate(fn), fn(run, text) -> nil (as it is), a new text, or
-- false (not written).
local lineGates = {}
function ns.RegisterLineGate(fn)
    if type(fn) == "function" then lineGates[#lineGates + 1] = fn end
end
local function Gated(adv, text)
    for _, fn in ipairs(lineGates) do
        local ok, out = pcall(fn, adv, text)
        if not ok then ns.Debug("error", "line gate: " .. tostring(out))
        elseif out == false then return nil
        elseif type(out) == "string" then text = out end
    end
    return text
end

local function PushTimeline(adv, stamp, entryText, force)
    if not adv then return end
    -- A paused run records nothing except its own pause/resume markers
    if adv.paused and not force then return end
    if #lineGates > 0 and type(entryText) == "string" then
        entryText = Gated(adv, entryText)
        if not entryText then return end
    end
    adv.lastSeen = time()
    adv.lastEventAt = time()
    adv.fullTimeline = adv.fullTimeline or {}
    local tl = adv.fullTimeline
    local line = string.format("[%s] %s", stamp or PreciseStamp(), entryText)
    table.insert(tl, line)
    ns.ThinTimeline(tl, ns.Limit("timelineMax"), adv, function()
        adv.tlRemoved = (adv.tlRemoved or 0) + 1
    end)
    -- A handle that survives trimming: the line's absolute position
    local handle = (adv.tlRemoved or 0) + #tl
    handleLine[adv] = handleLine[adv] or {}
    handleLine[adv][handle] = line
    for _, fn in ipairs(lineWatchers) do
        local ok, err = pcall(fn, adv, entryText)
        if not ok then ns.Debug("error", "line watcher: " .. tostring(err)) end
    end
    return handle
end
ns.PushTimeline = PushTimeline

-- 0.5.0: rewrites a timeline line in place (trash streaks, repeated loot).
-- Keeps the line's original time stamp. False when the line is gone.
local function UpdateTimeline(adv, handle, entryText)
    if not adv or not handle or not adv.fullTimeline then return false end
    local idx = handle - (adv.tlRemoved or 0)
    local want = handleLine[adv] and handleLine[adv][handle]
    if want and adv.fullTimeline[idx] ~= want then
        -- a line was dropped after this one: look a little further on
        idx = nil
        for i = math.max(1, handle - (adv.tlRemoved or 0)), #adv.fullTimeline do
            if adv.fullTimeline[i] == want then idx = i break end
        end
        if not idx then handleLine[adv][handle] = nil return false end
    end
    local old = idx and adv.fullTimeline[idx]
    if not old then return false end
    if #lineGates > 0 and type(entryText) == "string" then
        entryText = Gated(adv, entryText)
        if not entryText then return false end
    end
    local stamp = old:match("^(%[[^%]]*%])") or ("[" .. PreciseStamp() .. "]")
    adv.fullTimeline[idx] = stamp .. " " .. entryText
    if handleLine[adv] then handleLine[adv][handle] = adv.fullTimeline[idx] end
    adv.lastSeen = time()
    return true
end
ns.UpdateTimeline = UpdateTimeline

-- 1.1.0: where a run came from. "door": started at a dungeon's door;
-- "party": the silent open-world party run (Recording/PartyNote.lua);
-- "hand": started by the player. Runs saved before 1.1.0 carry none, so
-- it is read from the flags they had.
function ns.RunOrigin(run)
    if type(run) ~= "table" then return nil end
    if run.origin == "door" or run.origin == "party" or run.origin == "hand" then return run.origin end
    if run.autoParty then return "party" end
    if run.isAuto then return "door" end
    return "hand"
end

-- 1.1.0: whether a run feeds bonds, letters and a companion's shared
-- list: kept ones, older ones (no field) and a live run the player began
-- (a silent party run counts only once it is kept)
function ns.RunCounts(run)
    if type(run) ~= "table" then return false end
    local c = run.capture
    if c == nil or c == "kept" then return true end
    return c == "pending" and ns.RunOrigin(run) ~= "party"
end

-- past (1.0, optional): { since = time, lines = { "[HH:MM:SS] ...", ... } }:
-- the run begins earlier, at `since`, with the lines kept in memory while
-- nothing recorded (Recording/PartyNote.lua)
-- origin (1.1.0, optional): "door" | "party" | "hand", set before the
-- "started" hooks run (default: "door" when isAuto, else "hand")
function ns.StartAdventure(customTitle, isAuto, past, origin)
    ns.EnsureDB()
    -- 1.1.0: nothing records until the chronicle is begun (Characters.lua)
    if ns.Dormant() then
        ns.Debug("info", "no run: Retold is dormant until Begin my chronicle")
        return nil
    end
    if origin ~= "door" and origin ~= "party" and origin ~= "hand" then
        origin = isAuto and "door" or "hand"
    end
    if origin == "party" then isAuto = true end
    if activeRun then
        ns.EndAdventure("Started New Adventure")
    end

    -- 0.6.4: inside an instance the run is named after it, never after
    -- the zone text (which can still say Orgrimmar in Ragefire Chasm)
    local instName, instID = ns.InstanceInfo()
    local zone = instName or ns.GetCurrentWhere()
    local title = (customTitle and customTitle ~= "") and customTitle or zone
    RunHooks("start")

    activeRun = {
        id = tostring(time()) .. "_" .. tostring(math.random(100, 999)),
        code = ns.MakeRunCode(time()),   -- 0.6.3: the Run ID the story carries back
        title = title,
        zone = zone,
        isAuto = isAuto and true or false,
        origin = origin,
        autoParty = origin == "party" or nil,
        capture = "pending",
        state = origin == "party" and "RECORDING" or "INSIDE",
        startTime = time(),
        startDate = ns.NowStamp(),
        endDate = "",
        duration = 0,
        participants = {},
        wipes = 0,
        deaths = 0,
        bossKills = {},
        keyLoot = {},
        highlights = {},
        fullTimeline = {},
        shots = {},
        reloads = 0,
        instanceName = instName or ns.SafeStr(GetRealZoneText()) or zone,
        instanceID = instID,
        ejInstance = instName and ns.JournalInstance() or nil, -- 0.6.4: scene backdrop
        lastSeen = time(),
        paused = false,
        aggroHeld = {},
        aggroSamples = 0,
        kind = (ns.InstanceKind()),
        kills = {},          -- notable kills (elites, rares, bosses)
        foesDefeated = 0,    -- every kill, trash included
        coin = 0,            -- copper you looted during the run
        bossInfo = {},
        -- 0.5.0: open-world summary stats
        killCounts = {},     -- foe name -> kills
        levelStart = ns.SafeNum(UnitLevel("player")),
        questsDone = 0,
        places = {},
        milestones = {},
        pvpKills = 0,
        pvpDeaths = 0,
        -- 0.6.3: who recorded it, what they wore (story cover and Full
        -- Log) and which addon and client made it (version stamp)
        char = ns.PlayerName(),
        realm = ns.MyRealm and ns.MyRealm() or nil,   -- 1.2: two of one name on two realms are two
        gear = ns.EquippedGear(),
        addonVersion = ns.VERSION,
        clientBuild = ns.ClientBuild(),
    }
    -- Persist the live run in SavedVariables so /reload or a disconnect can't lose it
    RetoldDB.activeRun = activeRun
    ns.CaptureRunLook()
    ns.NoteRunPlace(instName or ns.SafeStr(GetRealZoneText()) or zone)
    local startSub = ns.SafeStr(GetSubZoneText())
    if startSub and startSub ~= "" then ns.NoteRunPlace(startSub) end

    RunHooks("started", activeRun)
    local since = type(past) == "table" and tonumber(past.since)
    if since and since < activeRun.startTime then
        activeRun.startTime = since
        activeRun.code = ns.MakeRunCode(since)
        if date then activeRun.startDate = date("%Y-%m-%d %H:%M", since) end
        -- (a dungeon's run that begins outside with the party: where they gathered)
        local began = type(past.where) == "string" and past.where ~= "" and past.where or zone
        PushTimeline(activeRun, date and date("%H:%M:%S", since) or PreciseStamp(), "Adventure began in " .. began)
        for _, line in ipairs(type(past.lines) == "table" and past.lines or {}) do
            local stamp, text = tostring(line):match("^%[(%d+:%d+:%d+)%] (.+)$")
            if stamp then PushTimeline(activeRun, stamp, text) end
        end
        -- (1.0: where the time outside ends and the dungeon begins, for the
        -- book's gathering chapter)
        if began ~= zone then PushTimeline(activeRun, PreciseStamp(), "[PLACE] Entered " .. zone .. " (" .. zone .. ")") end
    else
        PushTimeline(activeRun, PreciseStamp(), "Adventure began in " .. zone)
    end
    ns.Debug("run", string.format("start %s (%s, %s)", title, activeRun.kind, isAuto and "auto" or "manual"))
    return activeRun
end

function ns.EndAdventure(reason, endTime)
    if not activeRun then return nil end
    ns.EnsureDB()
    RunHooks("ending", activeRun)
    RetoldDB.activeRun = nil
    activeRun.paused = false

    RunHooks("flush", activeRun, "end")
    local dur = math.max(0, (endTime or time()) - (activeRun.startTime or time()))
    activeRun.duration = dur
    activeRun.endTime = endTime or time()
    activeRun.endDate = ns.NowStamp()

    local hasActivity = (#(activeRun.bossKills or {}) > 0)
        or (#(activeRun.keyLoot or {}) > 0)
        or ((activeRun.wipes or 0) > 0)
        or (#(activeRun.highlights or {}) > 0)
        or (#(activeRun.fullTimeline or {}) > 2)

    -- 0.8.1: any run under 30 seconds with nothing in it is not kept, one
    -- you started yourself too (seen in the Journal: runs of 2 and 7 seconds
    -- that held nothing)
    if dur < 30 and not hasActivity then
        ns.Debug("run", "discarded an empty short run: " .. tostring(activeRun.title))
        activeRun = nil
        ns.Notify("runChanged")
        return nil
    end
    ns.Debug("run", string.format("end %s (%s, %s)", tostring(activeRun.title), reason or "Completed", ns.FormatDuration(dur)))

    PushTimeline(activeRun, PreciseStamp(), "Adventure ended (" .. (reason or "Completed") .. ")")
    activeRun.exportText = ns.BuildAdventureFullLog(activeRun)

    table.insert(RetoldDB.adventures, 1, activeRun)
    ns.TrimRuns()

    local saved = activeRun
    activeRun = nil
    RunHooks("ended", saved)
    return saved
end

-- =========================================================
-- Pause / Resume and restoring a run after /reload or disconnect
-- =========================================================
function ns.IsAdventurePaused()
    return activeRun and activeRun.paused and true or false
end

function ns.PauseAdventure()
    if not activeRun then return false, "No active adventure running." end
    if activeRun.paused then return false, "Recording is already paused." end
    PushTimeline(activeRun, PreciseStamp(), "[PAUSED] Recording paused", true)
    activeRun.paused = true
    RunHooks("flush", activeRun, "pause")
    ns.Debug("run", "paused")
    ns.Notify("runChanged", activeRun)
    return true, "Recording paused. Type /retold resume to continue."
end

function ns.ResumeAdventure()
    if not activeRun then return false, "No active adventure running." end
    if not activeRun.paused then return false, "Recording is not paused." end
    activeRun.paused = false
    PushTimeline(activeRun, PreciseStamp(), "[RESUMED] Recording resumed", true)
    ns.Debug("run", "resumed")
    if ns.SwitchRunIfInside then ns.SwitchRunIfInside("resumed inside") end
    ns.Notify("runChanged", activeRun)
    return true, "Recording resumed: " .. (activeRun.title or "Adventure")
end

-- Called once per session at the first PLAYER_ENTERING_WORLD.
-- Returns "resumed", "paused", "interrupted", "elsewhere" or nil, plus
-- the run.
--  * A /reload (back within 2 minutes) continues the run, as it was.
--  * After a logout or disconnect the run is closed and saved, marked
--    interrupted, so it is never lost. The UI then offers to resume it.
--  * 0.8.3: a run belongs only to the character that recorded it. Logged
--    in as another character, it is never continued: it is closed and
--    saved the same way ("elsewhere") and the offer to resume it waits
--    for its own character's next login (run.offerBack).
function ns.RestoreSavedAdventure()
    ns.EnsureDB()
    local saved = RetoldDB.activeRun
    if activeRun then return nil end
    if type(saved) ~= "table" then
        -- a run of yours that another character's login closed
        for _, adv in ipairs(RetoldDB.adventures or {}) do
            if type(adv) == "table" and adv.offerBack and ns.IsMine(adv) then
                adv.offerBack = nil
                -- 1.1.0: its ending was skipped where another character
                -- closed it (that one's gear and group say nothing about
                -- it); it is closed now, once, on its own character, at its
                -- own end time, with no live group read (no run is recording)
                closingAt = tonumber(adv.endTime) or time()
                RunHooks("ending", adv)
                adv.exportText = ns.BuildAdventureFullLog(adv)
                RunHooks("ended", adv)
                closingAt = nil
                ns.Debug("run", "your run waits to be resumed: " .. tostring(adv.title))
                return "interrupted", adv
            end
        end
        return nil
    end

    local mine = ns.IsMine(saved)
    local gap = math.max(0, time() - (saved.lastSeen or saved.startTime or time()))
    local goesOn = mine and gap <= RESUME_WINDOW
    -- 1.1.0: a silent party run has its own grace: it goes on silently when
    -- the logout was short and someone of its core is grouped again; else it
    -- is closed where it was cut and judged without a question
    -- (a plain /reload always goes on: at the first moment the game may not
    -- show the party yet, so the run waits in GRACE and the next tick decides)
    local partyWait
    if mine and ns.RunOrigin(saved) == "party" then
        local since = time() - (saved.interruptedAt or saved.lastSeen or time())
        goesOn = since <= (ns.PARTY_GRACE or 300)
        partyWait = goesOn and (saved.interruptedAt or saved.lastSeen or time()) or nil
    end
    -- 1.1.0: a night at an instance's door outlives a longer disconnect: back
    -- inside the same dungeon or raid within the door wait, the same run goes
    -- on (else the night would be split in two)
    if mine and not goesOn and ns.BackInSameInstance and ns.BackInSameInstance(saved, gap) then goesOn = true end
    -- a door run in its grace outlives a longer logout only if the grace is left
    if goesOn and saved.state == "DOOR_GRACE" and time() > (tonumber(saved.graceUntil) or 0) then goesOn = false end
    saved.aggroHeld = saved.aggroHeld or {}
    saved.aggroSamples = saved.aggroSamples or 0
    saved.kind = saved.kind or "world"
    RunHooks("restore", saved, goesOn)

    if goesOn then
        activeRun = saved
        activeRun.reloads = (activeRun.reloads or 0) + 1
        activeRun.interruptedAt = nil
        if partyWait and type(saved.core) == "table" and ns.MarkRunTail then
            local now = time()
            if saved.state ~= "GRACE" then
                saved.state = "GRACE"
                saved.apartFrom, saved.apartTickAt, saved.newSince = nil, nil, nil
                ns.MarkRunTail(saved)
            elseif not saved.tailMark then
                ns.MarkRunTail(saved)
            end
            saved.graceUntil = math.max(now + 60, partyWait + (ns.PARTY_GRACE or 300))
            saved.reloadGrace = true
        end
        if not saved.paused then
            PushTimeline(activeRun, PreciseStamp(), "[RELOAD] Recording continued after a " .. ns.FormatDuration(gap) .. " break", true)
        end
        ns.Debug("run", "continued after /reload: " .. tostring(saved.title))
        return saved.paused and "paused" or "resumed", saved
    end

    -- Close and keep it, marked interrupted
    RetoldDB.activeRun = nil
    saved.paused = false
    saved.interrupted = true
    local lastSeen = saved.interruptedAt or saved.lastSeen or time()
    -- (1.1.0: what was recorded in a wait after the run was left is not its)
    if saved.tailMark then
        if saved.state == "GRACE" and tonumber(saved.lastCoreSeenAt) and saved.lastCoreSeenAt < lastSeen then
            lastSeen = saved.lastCoreSeenAt
        end
        ns.DropRunTail(saved)
    end
    -- 0.7.1: a run left idle (in the instance, then logged out) ends at
    -- its last real event
    if saved.lastEventAt and lastSeen - saved.lastEventAt > 600 then lastSeen = saved.lastEventAt end
    -- (1.1.0: a dungeon left alive ends where it was left)
    if saved.state == "DOOR_GRACE" and tonumber(saved.leftAt) and saved.leftAt < lastSeen then lastSeen = saved.leftAt end
    saved.endTime = lastSeen
    saved.duration = math.max(0, lastSeen - (saved.startTime or lastSeen))
    saved.endDate = saved.endDate ~= "" and saved.endDate or ns.NowStamp()
    -- 0.7.1: stamped when the run was last alive, not at the next login
    local endStamp = (date and date("%H:%M:%S", lastSeen)) or PreciseStamp()
    -- 1.1.0: the end of a cut-short run is an end like any other: what is
    -- told at a run's ending (the raid's company, set pieces, the road, the
    -- roster) is closed now, at the run's own end time (ns.RunClosingAt).
    -- Only for this character's run: another character's gear and group
    -- say nothing about it.
    if mine then
        closingAt = lastSeen
        RunHooks("ending", saved)
    end
    PushTimeline(saved, endStamp, "Adventure ended (interrupted by a logout or disconnect)", true)
    saved.exportText = ns.BuildAdventureFullLog(saved)
    if not mine then saved.offerBack = true end
    table.insert(RetoldDB.adventures, 1, saved)
    ns.TrimRuns()
    if mine then
        RunHooks("ended", saved)
        closingAt = nil
    end
    if not mine then
        ns.Debug("run", "closed " .. tostring(saved.char) .. "'s run, logged in as another character: " .. tostring(saved.title))
        return "elsewhere", saved
    end
    ns.Debug("run", "closed an interrupted run: " .. tostring(saved.title))
    return "interrupted", saved
end

-- "Resume" on the interrupted-run prompt: the saved run becomes live
-- again (0.8.3: only for the character that recorded it)
function ns.ResumeInterruptedRun(runId)
    if activeRun then return false, "Another run is recording." end
    for i, adv in ipairs(RetoldDB.adventures or {}) do
        if adv.id == runId then
            if not ns.IsMine(adv) then
                return false, "That run is " .. tostring(ns.OwnerOf(adv)) .. "'s: it can go on only on that character."
            end
            table.remove(RetoldDB.adventures, i)
            activeRun = adv
            adv.interrupted = nil
            adv.offerBack = nil
            adv.duration = 0
            adv.endTime = nil
            adv.endDate = ""
            adv.lastSeen = time()
            adv.reloads = (adv.reloads or 0) + 1
            RetoldDB.activeRun = adv
            RunHooks("resumed", adv)
            PushTimeline(adv, PreciseStamp(), "[RESUMED] Recording resumed after a logout or disconnect", true)
            ns.Debug("run", "resumed an interrupted run: " .. tostring(adv.title))
            return true, "Recording resumed: " .. (adv.title or "Adventure")
        end
    end
    return false, "That run is gone."
end

function ns.TouchActiveAdventure(isLogout)
    if activeRun and not activeRun.paused then activeRun.lastSeen = time() end
    if activeRun and isLogout then
        -- Saved with the run, in case this is a logout and not a /reload
        activeRun.interruptedAt = time()
        activeRun.lastSeen = time()
        RunHooks("flush", activeRun, "logout")
    end
end

-- 0.8.0: an open-world recording that is running when you enter a
-- dungeon becomes that dungeon's run, so the talk and setup on the way
-- there are its opening. It was started by hand, so it keeps recording
-- after you leave (the way back is its ending) until you end it.
-- Returns the run when it switched.
function ns.SwitchRunToInstance(instName, instID)
    local run = activeRun
    -- (a paused run is not recording: it stays as it was, and becomes the
    -- dungeon's run only once it is resumed inside)
    if not run or run.kind ~= "world" or run.paused or not instName then return nil end
    local kind = ns.InstanceKind()
    if kind ~= "dungeon" and kind ~= "raid" then return nil end
    run.startZone = run.zone
    -- a run named after its zone takes the dungeon's name; a name you gave it stays
    if run.title == run.zone then run.title = instName end
    run.zone = instName
    run.kind = kind
    run.instanceName = instName
    run.instanceID = instID
    run.ejInstance = ns.JournalInstance()
    run.switchedAt = time()
    run.switchedFrom = "world"
    ns.NoteRunPlace(instName)
    PushTimeline(run, PreciseStamp(), "Entered " .. instName .. ": the adventure goes on as a " .. (kind == "raid" and "raid" or "dungeon") .. " run", true)
    ns.Debug("run", "switched to a " .. kind .. " run: " .. tostring(instName))
    return run
end

-- 1.1.0: a silent party run that walks into a dungeon the player records
-- (Options > Recording: Always, or Record on the question) becomes its
-- door run: leaving alive starts the door grace, and the writer knows the
-- run began as a party's road
function ns.SwitchPartyRunToDoor(instName, instID)
    local run = ns.SwitchRunToInstance(instName, instID)
    if not run then return nil end
    run.origin = "door"
    run.autoParty = nil
    run.fromParty = true
    run.state = "INSIDE"
    run.graceUntil, run.leftAt = nil, nil
    return run
end

-- A switched run is still recording outside or back inside its dungeon:
-- one line for each crossing. Returns true when the line was written.
function ns.NoteRunInstanceDoor(isInside)
    local run = activeRun
    if not run or run.paused or not (run.switchedFrom or ns.RunOrigin(run) == "door") then return false end
    if (not run.leftInstance) == (isInside and true or false) then return false end
    run.leftInstance = not isInside or nil
    local name = run.instanceName or "the dungeon"
    PushTimeline(run, PreciseStamp(), (isInside and "Entered " .. name .. " again" or "Left " .. name))
    return true
end

-- Generic timeline line from the run trackers in
-- Features/Fights/RunTrackers.lua ([SPELL], [BOSS CAST], [CC], [PET] ...).
-- They do their own throttling.
-- Returns a handle for ns.UpdateAdventureLine.
function ns.RecordAdventureLine(text)
    if not activeRun or activeRun.paused or not text or text == "" then return end
    if text:find("^%[MILESTONE%]") then
        activeRun.milestones = activeRun.milestones or {}
        if #activeRun.milestones < 30 then table.insert(activeRun.milestones, (text:gsub("^%[MILESTONE%]%s*", ""))) end
    end
    return PushTimeline(activeRun, PreciseStamp(), text)
end

function ns.UpdateAdventureLine(handle, text)
    if not activeRun or activeRun.paused or not text or text == "" then return false end
    return UpdateTimeline(activeRun, handle, text)
end

-- Places visited during the run, in order (for the Summary and the story)
function ns.NoteRunPlace(name)
    if not activeRun or activeRun.paused or not name or name == "" then return end
    activeRun.places = activeRun.places or {}
    for _, p in ipairs(activeRun.places) do if p == name then return end end
    if #activeRun.places < 40 then table.insert(activeRun.places, name) end
end

-- Companions you chatted with during the run (open world has no roster)
function ns.NoteRunCompanion(key)
    if not activeRun or activeRun.paused or not key then return end
    local e = RetoldDB and RetoldDB.players and RetoldDB.players[key]
    if type(e) ~= "table" or not ns.Get("runCompanions") then return end
    activeRun.metCompanions = activeRun.metCompanions or {}
    local m = activeRun.metCompanions[key] or {}
    m.cid, m.note, m.relationship, m.tone = e.cid, e.note, e.relationship, e.tone
    m.epithet, m.tags = e.epithet, type(e.tags) == "table" and { unpack(e.tags) } or nil
    m.kind = e.kind
    m.traits = type(e.traits) == "table" and { unpack(e.traits) } or nil
    m.pinned = e.pinned and true or nil
    activeRun.metCompanions[key] = m
end

-- 1.0: while nothing records, a feature may keep the chat a run would
-- have written, in memory only (Recording/PartyNote.lua: the last minutes
-- in a party, written down only if the player says yes):
-- fn(line, channelLabel, speaker), line as the timeline would hold it
local chatKeepers = {}
function ns.OnChatNotRecorded(fn)
    if type(fn) == "function" then table.insert(chatKeepers, fn) end
end

-- 1.0: a line that is not chat, kept the same way while nothing records
-- (the party's joins while it gathers outside a dungeon, PartyChanges.lua)
function ns.KeepNotRecorded(entry)
    if activeRun or type(entry) ~= "string" or entry == "" then return end
    local line = string.format("[%s] %s", PreciseStamp(), entry)
    for _, fn in ipairs(chatKeepers) do
        local ok, err = pcall(fn, line)
        if not ok then ns.Debug("error", "line keeper: " .. tostring(err)) end
    end
end

-- 1.0: what a feature adds to a chat line's tag while a run records
-- ("Party | in combat"); fn(who, text) returns words for the tag or nil
-- (the fights add the fight, and note a cry for help). This file names
-- no feature.
local chatTaggers = {}
function ns.OnChatTag(fn)
    if type(fn) == "function" then table.insert(chatTaggers, fn) end
end
local function ChatTag(who, text)
    for _, fn in ipairs(chatTaggers) do
        local ok, tag = pcall(fn, who, text)
        if not ok then ns.Debug("error", "chat tag: " .. tostring(tag))
        elseif type(tag) == "string" and tag ~= "" then return tag end
    end
    return nil
end

-- 1.1: the same speaker saying the exact same line again within a few
-- seconds (spam, a macro pressed twice) is written once. In memory only.
local REPEAT_SECONDS = 5
local lastChatBySpeaker = {}
-- 1.1.0: keyed by speaker and channel; the clock moves only when a line is
-- written, so a callout repeated every few seconds is still recorded every
-- fifth second; old entries are pruned
local chatKeys = 0
local function IsRepeatLine(speaker, msg, channelLabel)
    local now = (GetTime and GetTime()) or time()
    local key = tostring(speaker or "") .. "\001" .. tostring(channelLabel or "")
    local last = lastChatBySpeaker[key]
    if last ~= nil and last.msg == msg and (now - last.t) <= REPEAT_SECONDS then return true end
    if not last then chatKeys = chatKeys + 1 end
    lastChatBySpeaker[key] = { msg = msg, t = now }
    if chatKeys > 200 then
        for k, e in pairs(lastChatBySpeaker) do
            if now - e.t > 60 then lastChatBySpeaker[k] = nil chatKeys = chatKeys - 1 end
        end
    end
    return false
end
function ns._ChatRepeatKeys() return chatKeys end

function ns.RecordAdventureChat(channelLabel, speaker, cleanMsg, isEmote)
    if (activeRun and activeRun.paused) or not cleanMsg or cleanMsg == "" then return end
    if ns.IsOocText(cleanMsg) or ns.IsOocText(channelLabel) or ns.IsAddonChatMessage(cleanMsg) then return end
    local isNpc = isEmote or channelLabel == "NPC"
    if isNpc and not ns.LogOn("npcDialogue") then return end
    if not isNpc and not ns.LogOn("chat") then return end
    if IsRepeatLine(speaker, cleanMsg, channelLabel) then return end
    local function Write(entry)
        if activeRun then return PushTimeline(activeRun, PreciseStamp(), entry) end
        local line = string.format("[%s] %s", PreciseStamp(), entry)
        for _, fn in ipairs(chatKeepers) do
            local ok, err = pcall(fn, line, channelLabel, speaker)
            if not ok then ns.Debug("error", "chat keeper: " .. tostring(err)) end
        end
    end
    if isEmote then
        -- NPC emotes already name the NPC ("Hungry Bandit attempts to run away in fear!")
        Write(string.format("[%s] %s", channelLabel or "Emote", cleanMsg))
        return
    end
    local who = ns.ResolveCanonicalPlayerName(ns.StripRealm(speaker)) or "Unknown"
    local combatTag = activeRun and ChatTag(who, cleanMsg) or nil
    local tagStr = combatTag and string.format("%s | %s", channelLabel or "Chat", combatTag) or (channelLabel or "Chat")
    Write(string.format("[%s] %s: %s", tagStr, who, cleanMsg))
end

-- =========================================================
-- Run IDs (0.6.3): every recording has a short, stable ID (its start
-- time in base 36, e.g. "TPX8OK"). The Full Log header shows it, the AI
-- copies it into the story's last line, and import links the story to
-- its recording by it. Shots get run-qualified IDs ("TPX8OK-2"), so a
-- marker always points at the right run's picture.
-- =========================================================
local B36 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
function ns.MakeRunCode(t)
    t = math.floor(tonumber(t) or time())
    local s = ""
    repeat
        local d = t % 36
        s = B36:sub(d + 1, d + 1) .. s
        t = math.floor(t / 36)
    until t <= 0
    return s
end

-- The run's ID; older runs get the same one from their start time
function ns.RunCode(adv)
    if type(adv) ~= "table" then return nil end
    if type(adv.code) == "string" and adv.code ~= "" then return adv.code end
    if tonumber(adv.startTime) then return ns.MakeRunCode(adv.startTime) end
    return nil
end

function ns.ShotId(adv, sh, i)
    return (ns.RunCode(adv) or "RUN") .. "-" .. tostring((type(sh) == "table" and sh.n) or i or 1)
end

-- The game's own file name for a shot taken at this time, without the
-- extension: WoWScrnShot_MMDDYY_HHMMSS in the computer's local time
function ns.ShotFileStem(at)
    if not date or not at then return nil end
    local ok, s = pcall(date, "%m%d%y_%H%M%S", math.floor(at))
    return ok and s and ("WoWScrnShot_" .. s) or nil
end

-- The live or saved run with this Run ID (any case)
function ns.FindAdventureByCode(code)
    if type(code) ~= "string" or code == "" then return nil end
    code = code:upper()
    if activeRun and ns.RunCode(activeRun) == code then return activeRun end
    for _, adv in ipairs((RetoldDB and RetoldDB.adventures) or {}) do
        if ns.RunCode(adv) == code then return adv end
    end
    return nil
end

-- 0.5.0: one shape for every shot { n, at, kind, description, zone }.
-- 0.6.3: plus file, the game's file name for it.
-- Returns false when the run's shot cap is reached (new shots stop).
function ns.RecordAdventureScreenshot(kind, description)
    if not activeRun or activeRun.paused then return false end
    activeRun.shots = activeRun.shots or {}
    local cap = ns.Limit("shotCap")
    if #activeRun.shots >= cap then return false end
    local n = #activeRun.shots + 1
    local desc = ns.SafeStr(description) or "Captured moment"
    local now = time()
    local sh = { n = n, at = now, file = ns.ShotFileStem(now), kind = kind or "manual", description = desc, zone = ns.GetCurrentWhere() }
    table.insert(activeRun.shots, sh)
    PushTimeline(activeRun, PreciseStamp(), string.format("[SHOT %s] %s", ns.ShotId(activeRun, sh), desc))
    return true
end

-- The game saved the shot Retold asked for: keep the time it was
-- really written, so the file name matches exactly
function ns.ConfirmLastShot()
    local list = activeRun and activeRun.shots
    local sh = list and list[#list]
    if not sh or not sh.at or (time() - sh.at) > 6 then return end
    sh.at = time()
    sh.file = ns.ShotFileStem(sh.at)
end

-- The run with this id: the live one or a saved one
function ns.FindAdventure(advId)
    if activeRun and activeRun.id == advId then return activeRun end
    for _, adv in ipairs((RetoldDB and RetoldDB.adventures) or {}) do
        if adv.id == advId then return adv end
    end
    return nil
end

-- Deletes a saved recording (never the live one). Its story stays in the
-- Story Book. Returns true, or false and why.
function ns.DeleteRun(advId)
    local active = ns.GetActiveAdventure()
    if active and active.id == advId then return false, "End the live run before deleting it." end
    for i, adv in ipairs(RetoldDB.adventures or {}) do
        if adv.id == advId then
            table.remove(RetoldDB.adventures, i)
            adv.storyId = nil
            ns.Debug("run", "deleted run " .. tostring(adv.title))
            ns.Notify("runChanged")
            return true
        end
    end
    return false, "Pick a recording first."
end

-- 0.8.3: deletes several saved recordings at once (the Journal's Select),
-- never the live one. Their books stay in the Library. Returns how many went.
function ns.DeleteRuns(ids)
    local want = {}
    for _, id in ipairs(type(ids) == "table" and ids or {}) do want[id] = true end
    local active = ns.GetActiveAdventure()
    if active then want[active.id] = nil end
    local list, n = RetoldDB.adventures or {}, 0
    for i = #list, 1, -1 do
        if want[list[i].id] then
            list[i].storyId = nil
            table.remove(list, i)
            n = n + 1
        end
    end
    if n > 0 then
        ns.Debug("run", "deleted " .. n .. " runs")
        ns.Notify("runChanged")
    end
    return n
end

-- 0.8.3: throws a saved run away for good (the cut-short note's Discard):
-- the recording, its log and any book made from it, so nothing of it is
-- left in the Journal or on the shelf. Returns true, or false and why.
function ns.DiscardRun(advId)
    local adv = ns.FindAdventure(advId)
    if not adv then return false, "That run is gone." end
    local ok, why = ns.DeleteRun(advId)
    if not ok then return false, why end
    local books = 0
    while ns.DeleteAdventureStory and ns.DeleteAdventureStory(advId) do books = books + 1 end
    -- (an open Library lets the deleted book go at once)
    if books > 0 then ns.Notify("shelfChanged") end
    ns.Debug("run", "discarded run " .. tostring(adv.title))
    -- (1.1.0: the party's recording stays handled after a Discard or Forget)
    ns.Notify("runDiscarded", advId)
    return true
end

-- 0.8.3 test fix (the author): the live run thrown away (the quill's "End this
-- adventure?" Discard): it stops, and nothing of it is kept (no run, no
-- log, no book). Returns true and its title, or false and why.
function ns.DiscardActiveRun()
    local run = activeRun
    if not run then return false, "No adventure is recording." end
    local title = tostring(run.title or "Adventure")
    local saved = ns.EndAdventure("Discarded")
    -- (a short empty run is not kept at all: nothing more to throw away)
    if saved then
        local ok, why = ns.DiscardRun(saved.id)
        if not ok then return false, why end
    end
    ns.Notify("runChanged")
    return true, title
end

-- The one way to start a run by hand (button, keybind, menu, prompt).
-- Returns the run, or nil and why.
function ns.StartRun()
    local active = ns.GetActiveAdventure()
    if active then return nil, "Already recording " .. (active.title or "an adventure") .. ". End it first." end
    if ns.Dormant() then return nil, "Retold is off until you begin your chronicle. Click the Retold button or type /retold." end
    local run = ns.StartAdventure(nil, false)
    if run then ns.Notify("runChanged", run) end
    return run
end

-- 0.7.0: your look on the live run (at its start and at each boss start)
function ns.CaptureRunLook()
    if not activeRun or not ns.CapturePlayerLook then return end
    local run = activeRun
    ns.CapturePlayerLook(function(look)
        if run == activeRun then run.look = look end
    end)
end
