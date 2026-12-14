local ADDON_NAME, ns = ...

-- =========================================================
-- What a raid is, learned while you stand in it (1.1.0, raids in Alpha).
-- No raid is known ahead of time: nothing here is a table of places or
-- of lords. For the raid night that records (Recording/RaidCapture.lua
-- starts one in any place the game calls a raid), this asks the game's
-- own Encounter Journal which lords the place holds and writes two plain
-- facts on the run (Dev/RAID_CONTRACT.md):
--   run.totalBosses   how many lords the place holds, only when the
--                     journal said so. It is never guessed: an unknown
--                     count stays nil (never 0, never 1), and everything
--                     that reads it treats nil as "not known";
--   run.raidBosses    the place's lords in the journal's order,
--                     { encId, name, wing }, only when every lord's
--                     encounter id (the one ENCOUNTER_START gives) is
--                     known, so a lord met and a lord listed are one row.
-- A lord's own name comes from ENCOUNTER_START (RaidCapture); a journal
-- that lists names without ids is matched to the fights by name.
-- Read only, never while the player's journal is open or in a fight (it
-- is tried again), and the journal's own choice is put back. Nothing is
-- shown or sent. What it found is kept for the quiet report at the
-- night's end (Recording/RaidLastSeen.lua).
-- =========================================================
local TRIES_MAX = 8
local found = {}     -- [instance id or name] = { list =, jid =, why =, tries = }

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local r = { pcall(fn, ...) }
    if not r[1] then return nil end
    return r[2], r[3], r[4], r[5], r[6], r[7], r[8]
end

local function Busy()
    return UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player")) and true or false
end

-- the journal's list for the place you stand in: list, why not, journal id
local function ReadJournal(instName)
    if type(EJ_GetEncounterInfoByIndex) ~= "function" then
        Call((C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn, "Blizzard_EncounterJournal")
    end
    -- (every journal call below goes through Call: it is asked only if it is a function, and guarded)
    if not (type(EJ_GetEncounterInfoByIndex) == "function" and type(EJ_SelectInstance) == "function") then return nil, "no journal calls" end
    local ej = _G.EncounterJournal
    if ej and ej.IsShown and ej:IsShown() then return nil, "journal open" end
    local wasTier = Call(EJ_GetCurrentTier)
    local wasInstance = ej and tonumber(ej.instanceID) or nil
    local wasEncounter = ej and tonumber(ej.encounterID) or nil
    -- by the map you stand on; else by the place's own name among the raids
    local jid = ns.JournalInstance and ns.JournalInstance() or nil
    local want = type(instName) == "string" and instName:lower() or nil
    if not jid and want and type(EJ_GetNumTiers) == "function" and type(EJ_SelectTier) == "function" and type(EJ_GetInstanceByIndex) == "function" then
        for tier = 1, tonumber(Call(EJ_GetNumTiers)) or 0 do
            Call(EJ_SelectTier, tier)
            for i = 1, 60 do
                local id, name = Call(EJ_GetInstanceByIndex, i, true)
                if not id then break end
                name = ns.SafeStr(name)
                if name and name:lower() == want then jid = ns.SafeNum(id) break end
            end
            if jid then break end
        end
    end
    local list
    if jid then
        Call(EJ_SelectInstance, jid)
        list = {}
        for i = 1, 40 do
            local name, _, journalEnc, _, _, _, encId = Call(EJ_GetEncounterInfoByIndex, i, jid)
            name = ns.SafeStr(name)
            if not name then break end
            encId = ns.SafeNum(encId)
            list[#list + 1] = { encId = (encId and encId > 0) and encId or nil, journalId = ns.SafeNum(journalEnc), name = name, order = i }
        end
    end
    if tonumber(wasTier) then Call(EJ_SelectTier, wasTier) end
    if wasInstance then
        Call(EJ_SelectInstance, wasInstance)
        if wasEncounter then Call(EJ_SelectEncounter, wasEncounter) end
    end
    if not jid then return nil, "place not in the journal" end
    if not list or #list == 0 then return nil, "journal lists no lords", jid end
    return list, nil, jid
end

local function Key(run)
    return tonumber(run.instanceID) or run.instanceRecorded or run.instanceName
end

-- a journal lord with no id takes the id of the fight that carries its name
local function MatchNames(run, got)
    local byName = {}
    for id, b in pairs(type(run.bosses) == "table" and run.bosses or {}) do
        if type(b) == "table" and type(b.name) == "string" then byName[b.name:lower()] = tonumber(b.encId) or tonumber(id) end
    end
    for _, j in ipairs(got.list) do
        if not j.encId and j.name then j.encId = byName[j.name:lower()] end
    end
end

local function Whole(list)
    local seen = {}
    for _, j in ipairs(list) do
        if not j.encId or seen[j.encId] then return false end
        seen[j.encId] = true
    end
    return #list > 0
end

local function Apply(run, got)
    local n = #got.list
    -- (a count is written only when the journal gave one: never 0)
    if n > 0 and not tonumber(run.totalBosses) then run.totalBosses = n end
    if type(run.raidBosses) == "table" and #run.raidBosses > 0 then return end
    MatchNames(run, got)
    if Whole(got.list) then
        local out = {}
        for i, j in ipairs(got.list) do out[i] = { encId = j.encId, name = j.name, wing = j.wing } end
        run.raidBosses = out
    end
end

-- Learn the place of this raid night, if it is not known yet. True once
-- the count of its lords is on the run.
function ns.RaidDiscover(run)
    if type(run) ~= "table" or not run.isRaid or run.legacyRaid then return false end
    if tonumber(run.totalBosses) and type(run.raidBosses) == "table" and #run.raidBosses > 0 then return true end
    local key = Key(run)
    if key == nil then return false end
    local got = found[key]
    if not got then got = { tries = 0 } found[key] = got end
    if not got.list and got.tries < TRIES_MAX and not Busy() then
        got.tries = got.tries + 1
        local ok, list, why, jid = pcall(ReadJournal, run.instanceRecorded or run.instanceName)
        if ok then
            got.list, got.why, got.jid = list, why, jid or got.jid
        else
            got.why = "journal read failed"
            ns.Debug("info", "raid discovery: " .. tostring(list))
        end
    end
    if not got.list then return tonumber(run.totalBosses) ~= nil end
    local ok, err = pcall(Apply, run, got)
    if not ok then ns.Debug("info", "raid discovery: " .. tostring(err)) end
    return tonumber(run.totalBosses) ~= nil
end

-- What was learned of a run's place, for the quiet report: journal id,
-- how many lords it listed, how many carried an encounter id, why not
function ns.RaidDiscoveryState(run)
    local got = type(run) == "table" and found[Key(run) or false] or nil
    if not got then return nil end
    local ids = 0
    for _, j in ipairs(got.list or {}) do if j.encId then ids = ids + 1 end end
    return { journalID = got.jid, listed = got.list and #got.list or 0, withIds = ids, why = got.why, tries = got.tries }
end

-- The journal's own name for a lord of this night's place, by the fight's
-- encounter id; nil when the journal was not read or does not know it
function ns.RaidJournalName(run, encId)
    encId = tonumber(encId)
    local got = type(run) == "table" and found[Key(run) or false] or nil
    if not (got and encId and type(got.list) == "table") then return nil end
    for _, j in ipairs(got.list) do
        if j.encId == encId and type(j.name) == "string" and j.name ~= "" then return j.name end
    end
    return nil
end

local function Try()
    local run = ns.GetActiveAdventure()
    if run and run.isRaid and not run.paused then ns.RaidDiscover(run) end
end
local function Soon()
    if C_Timer and C_Timer.After then C_Timer.After(4, Try) else Try() end
end
ns.On("PLAYER_ENTERING_WORLD", Soon)
ns.On("ZONE_CHANGED_NEW_AREA", Soon)
ns.On("ENCOUNTER_START", Soon)
ns.On("ENCOUNTER_END", Soon)
ns.On("PLAYER_REGEN_ENABLED", Try)
ns.OnRun("ending", function(run) if run.isRaid then ns.RaidDiscover(run) end end)
