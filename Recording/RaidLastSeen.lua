local ADDON_NAME, ns = ...

-- =========================================================
-- The quiet report of the last raid night (1.1.0, raids in Alpha). No
-- raid of Forever is written into the addon yet, so the first real
-- nights tell it what the game calls things. When a raid night ends,
-- one small table of ids is left in the self-check
-- (RetoldDB.selfCheck.lastRaid, written with the saved file at logout,
-- only while Keep error reports is on):
--   the place: its name, instance id, size and difficulty as the game
--     gives them, the journal's id for it and how many lords the journal
--     listed (and how many of those carried an encounter id);
--   each lord fought: encounter id, the game's name for the fight,
--     tries, whether it fell;
--   each armor set the recorder's finds belonged to: set id, the game's
--     name for it, pieces held, its size, its bonus steps and whether
--     the game showed them or they were guessed (Recording/SetScanner.lua);
--   what the addon had no picture for: the place's icon, its map.
-- Game ids and game names only: no player, no chat, nothing of the
-- company. Nothing is shown, said in chat or sent; the work is done once,
-- as the night closes. It is replaced by the next raid night.
-- =========================================================
local CAP = 40

local function Info()
    if not GetInstanceInfo then return {} end
    local ok, name, kind, diff, diffName, maxPlayers, _, _, id = pcall(GetInstanceInfo)
    if not ok then return {} end
    return { name = ns.SafeStr(name), kind = ns.SafeStr(kind), difficulty = ns.SafeNum(diff), difficultyName = ns.SafeStr(diffName),
        maxPlayers = ns.SafeNum(maxPlayers), id = ns.SafeNum(id) }
end

local function Build(run)
    local out = { v = tostring(ns.VERSION or "?"), at = date and date("%Y-%m-%d %H:%M") or nil,
        place = ns.SafeStr(run.instanceRecorded or run.instanceName), instanceID = tonumber(run.instanceID),
        raidSize = tonumber(run.raidSize), totalBosses = tonumber(run.totalBosses),
        listSaved = type(run.raidBosses) == "table" and #run.raidBosses or 0,
        wipes = tonumber(run.wipes) or 0, falsePulls = tonumber(run.falsePulls) or 0,
        encounters = {}, sets = {}, unknown = {}, idlessSets = {} }
    -- what the game says right now (only when you still stand in that place)
    local now = Info()
    if now.kind == "raid" and (not out.instanceID or now.id == out.instanceID) then
        out.maxPlayers, out.difficulty, out.difficultyName = now.maxPlayers, now.difficulty, now.difficultyName
        out.instanceID = out.instanceID or now.id
    end
    -- whether this client has the journal calls at all, and how many lords of this place the fights have taught so far
    out.hasEJ = ns.HasEncounterJournal and ns.HasEncounterJournal() or false
    local learned = ns.RaidLearned and ns.RaidLearned(out.instanceID)
    out.learnedLords = learned and type(learned.order) == "table" and #learned.order or 0
    local state = ns.RaidDiscoveryState and ns.RaidDiscoveryState(run)
    if state then
        out.journalID, out.journalListed, out.journalWithIds, out.journalNote = state.journalID, state.listed, state.withIds, state.why
    end
    local ids = {}
    for id, b in pairs(type(run.bosses) == "table" and run.bosses or {}) do
        if type(b) == "table" then ids[#ids + 1] = { id = tonumber(b.encId) or tonumber(id) or 0, b = b } end
    end
    table.sort(ids, function(a, b)
        local ta, tb = tonumber(a.b.firstT) or 1e9, tonumber(b.b.firstT) or 1e9
        if ta ~= tb then return ta < tb end
        return a.id < b.id
    end)
    for _, e in ipairs(ids) do
        if #out.encounters < CAP then
            out.encounters[#out.encounters + 1] = string.format("encounter=%d name=%s tries=%d killed=%s first=%s",
                e.id, tostring(ns.SafeStr(e.b.name) or "nil"), tonumber(e.b.tries) or 0, tostring(e.b.killed and true or false),
                tostring(e.b.firstKill and true or false))
        end
    end
    for _, s in ipairs(ns.RaidSetsSeen and ns.RaidSetsSeen(run) or {}) do
        if #out.sets < CAP then
            out.sets[#out.sets + 1] = string.format("set=%s name=%s held=%s of=%s item=%s steps=%s from=%s", tostring(s.setID), tostring(s.setName or "nil"),
                tostring(s.count or "?"), tostring(s.total or "?"), tostring(s.itemId or "?"), tostring(s.steps ~= "" and s.steps or "?"),
                tostring(s.stepsFrom or "?"))
        end
    end
    out.idlessSets = ns.RaidIdlessSeen and ns.RaidIdlessSeen(run) or {}
    if not out.totalBosses then out.unknown[#out.unknown + 1] = "count of lords" end
    if out.listSaved == 0 then out.unknown[#out.unknown + 1] = "list of lords" end
    if ns.InstanceIconKey and not ns.InstanceIconKey(out.instanceID, out.place) then out.unknown[#out.unknown + 1] = "place icon" end
    if not (type(run.way) == "table" and #run.way > 0) then out.unknown[#out.unknown + 1] = "map" end
    return out
end

-- (for the tests and the session report)
function ns.RaidLastSeen(run)
    local ok, out = pcall(Build, run)
    return ok and out or nil
end

ns.OnRun("ending", function(run)
    if type(run) ~= "table" or not run.isRaid or run.legacyRaid then return end
    local out = ns.RaidLastSeen(run)
    if not out then return end
    if ns.SelfCheckNote then ns.SelfCheckNote("lastRaid", out) end
    if RetoldDB and ns.Get and ns.Get("keepErrors") then
        RetoldDB.selfCheck = type(RetoldDB.selfCheck) == "table" and RetoldDB.selfCheck or {}
        RetoldDB.selfCheck.lastRaid = out
    end
end)
