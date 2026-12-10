local ADDON_NAME, ns = ...

-- =========================================================
-- Met again (1.1.0, companions overhaul 3.1): the words of a reunion.
-- MetEvents.lua says WHEN (a companion comes near after 18 hours apart,
-- or sooner when they have grown); this says what the note reads, from
-- plain facts and from Dev/COMPANION_COPY_1.10.md section 4. Only the
-- everyday telling ships in 1.1.0 (the game-details one: it may hold the
-- level). A Full RP telling would be one more table here and nothing
-- else would change.
--   ns.ReunionText(key, info)
--       info = { seen = when they were last near you, now, where = the
--       place you are in, level = their level now, grew = true when it
--       is higher than when last seen }
--       Returns one sentence that holds their full name.
--   ns.ReunionGap(secs)   the time apart as words ("a few days")
-- Nothing here is saved, and nothing is sent to anyone.
-- =========================================================

local DAY = 86400

local COPY = {
    standard = { "{full}, again. You last walked together in {last}.", "{full} crosses your road again. It has been {gap} since {last}.",
        "There is {full}. The last page you shared was {last}." },
    standardBare = "{full} crosses your road again.",
    grew = { "{full}, again, and level {level} now.", "{full} has grown since {last}: level {level} now.",
        "Well met again, {full}. Level {level} now, and {gap} since {last}." },
    grewBare = "{full}, again, and level {level} now.",
    zone = { "A familiar face in a new place: {full}, here in {place}.", "{full}, in {place} of all places. Last time it was {last}.",
        "You had not thought to find {full} in {place}." },
    zoneBare = "{full}, here in {place}.",
}
ns.REUNION_COPY = COPY

-- The time apart, in words
function ns.ReunionGap(secs)
    local d = (tonumber(secs) or 0) / DAY
    if d < 2 then return "a day" end
    if d < 7 then return "a few days" end
    if d < 14 then return "a week" end
    if d < 28 then return "a few weeks" end
    if d < 90 then return "a month or more" end
    return "a long while"
end

-- "the Barrens" inside a sentence (a zone named "Stranglethorn Vale - Booty Bay" is its zone)
local function The(name)
    name = tostring(name or ""):match("^(.-)%s+%-%s+") or tostring(name or "")
    if name == "" or name == "Unknown" then return nil end
    local t = ns.RECALL_PLACES and (ns.RECALL_PLACES.enUS or {})
    local low = name:lower():gsub("^the%s+", "")
    return (t and t[low]) or (name:gsub("^The ", "the "))
end

-- Where the newest book or run with them was set, as it reads in a sentence
local function LastPlace(bond)
    local id = type(bond) == "table" and bond.lastBookId
    if not id then return nil end
    local story = ns.FindStory and ns.FindStory(id)
    local t = story
    if story and not (story.instanceName or story.zone) and story.runId and type(RetoldDB) == "table" then
        for _, r in ipairs(type(RetoldDB.adventures) == "table" and RetoldDB.adventures or {}) do
            if r.id == story.runId then t = r break end
        end
    end
    if not t and type(RetoldDB) == "table" then
        for _, r in ipairs(type(RetoldDB.adventures) == "table" and RetoldDB.adventures or {}) do
            if r.id == id then t = r break end
        end
    end
    if not t then return nil end
    return The(t.instanceName or t.zone)
end

-- Have you been in this place together (a book, a dungeon, a road)?
local function KnownPlace(bond, where)
    local zone = tostring(where or ""):match("^(.-)%s+%-%s+") or tostring(where or "")
    if zone == "" then return true end
    local low = zone:lower()
    if type(bond) ~= "table" then return false end
    for _, list in ipairs({ bond.dungeons or {}, bond.places or {} }) do
        for _, x in ipairs(list) do
            local n = type(x) == "table" and x.name or x
            if type(n) == "string" and (n:lower() == low or n:lower():find(low, 1, true)) then return true end
        end
    end
    for n in pairs(type(bond.visits) == "table" and bond.visits or {}) do
        if tostring(n):lower() == low then return true end
    end
    local last = LastPlace(bond)
    if last and last:lower():gsub("^the%s+", "") == low then return true end
    return false
end

function ns.ReunionText(key, info)
    info = info or {}
    local bond = ns.Bond and ns.Bond(key) or nil
    local slots = { full = key, gap = ns.ReunionGap((info.now or time()) - (info.seen or 0)),
        last = LastPlace(bond), level = tonumber(info.level) }
    local set
    if info.grew and slots.level then
        set = { list = COPY.grew, bare = COPY.grewBare }
    else
        local place = The(info.where)
        if place and bond and not KnownPlace(bond, info.where) then
            slots.place = place
            set = { list = COPY.zone, bare = COPY.zoneBare }
        else
            set = { list = COPY.standard, bare = COPY.standardBare }
        end
    end
    -- (the first variant, from this person's own number, whose facts we have)
    local n = #set.list
    local start = ns.BankHash(tostring(key)) % n
    local line = set.bare
    for i = 0, n - 1 do
        local cand = set.list[((start + i) % n) + 1]
        local ok = true
        for slot in cand:gmatch("{(%w+)}") do
            if slots[slot] == nil then ok = false break end
        end
        if ok then line = cand break end
    end
    return (line:gsub("{(%w+)}", function(k) return tostring(slots[k] or "") end))
end
