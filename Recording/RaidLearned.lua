local ADDON_NAME, ns = ...

-- =========================================================
-- What the game itself has said of each raid, kept (1.1.0, raids in
-- Alpha). No raid of Forever is written into the addon, and the game's
-- Encounter Journal may not answer here, so every fight of a raid night
-- that records teaches one small thing, kept between sessions:
--   RetoldDB.discoveredRaids[instanceID] = {
--     name = the place, size = 10 | 20 | 40, firstAt, lastAt,
--     journal = true | false   -- whether the journal calls existed
--     order = { encId, ... }   -- the lords in the order first met
--     bosses = { [encId] = { name, n = fights seen, kills } } }
-- Game ids and the game's own names only: no player, no chat, no time of
-- a fight. Nothing is shown or sent. It is read back for a lord's name
-- when a fight begins without one (ns.RaidLearnedName) and by the quiet
-- report of the last raid night (Recording/RaidLastSeen.lua). It never
-- says how many lords a place holds: that is only ever the journal's
-- word (Recording/RaidDiscovery.lua).
-- =========================================================
local PLACES_MAX, LORDS_MAX = 40, 40

-- Whether the client has the journal calls at all (each one is still
-- called guarded where it is used)
function ns.HasEncounterJournal()
    return type(EJ_GetEncounterInfoByIndex) == "function" and type(EJ_SelectInstance) == "function"
end

local function Store()
    if type(RetoldDB) ~= "table" then return nil end
    if type(RetoldDB.discoveredRaids) ~= "table" then RetoldDB.discoveredRaids = {} end
    return RetoldDB.discoveredRaids
end

function ns.RaidLearned(instanceID)
    local db = type(RetoldDB) == "table" and type(RetoldDB.discoveredRaids) == "table" and RetoldDB.discoveredRaids or nil
    instanceID = tonumber(instanceID)
    return db and instanceID and type(db[instanceID]) == "table" and db[instanceID] or nil
end

function ns.RaidLearnedName(instanceID, encId)
    local place = ns.RaidLearned(instanceID)
    local b = place and type(place.bosses) == "table" and place.bosses[tonumber(encId) or false] or nil
    return type(b) == "table" and type(b.name) == "string" and b.name or nil
end

local function Place(run)
    local id = tonumber(run.instanceID)
    local db = id and Store()
    if not db then return nil end
    local place = db[id]
    if type(place) ~= "table" then
        local n = 0
        for _ in pairs(db) do n = n + 1 end
        if n >= PLACES_MAX then return nil end
        place = { firstAt = time and time() or 0, order = {}, bosses = {} }
        db[id] = place
    end
    place.order = type(place.order) == "table" and place.order or {}
    place.bosses = type(place.bosses) == "table" and place.bosses or {}
    place.name = ns.SafeStr(run.instanceRecorded or run.instanceName) or place.name
    place.size = tonumber(run.raidSize) or place.size
    place.lastAt = time and time() or place.lastAt
    place.journal = ns.HasEncounterJournal()
    return place
end

local function Lord(place, encId, name)
    encId = ns.SafeNum(encId)
    if not encId then return nil end
    local b = place.bosses[encId]
    if type(b) ~= "table" then
        if #place.order >= LORDS_MAX then return nil end
        b = { n = 0, kills = 0 }
        place.bosses[encId] = b
        place.order[#place.order + 1] = encId
    end
    name = ns.SafeStr(name)
    if name and name ~= "" then b.name = name end
    return b
end

local function Learn(what, encId, name)
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if not (run and run.isRaid and not run.legacyRaid and not run.paused) then return end
    local place = Place(run)
    if not place then return end
    local b = Lord(place, encId, name)
    if not b then return end
    if what == "start" then b.n = (tonumber(b.n) or 0) + 1 end
    if what == "kill" then b.kills = (tonumber(b.kills) or 0) + 1 end
end

local function Safely(what, encId, name)
    local ok, err = pcall(Learn, what, encId, name)
    if not ok and ns.Debug then ns.Debug("info", "raid learned: " .. tostring(err)) end
end
ns.On("ENCOUNTER_START", function(_, id, name) Safely("start", id, name) end)
ns.On("BOSS_KILL", function(_, id, name) Safely("kill", id, name) end)
