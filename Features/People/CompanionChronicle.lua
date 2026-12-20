local ADDON_NAME, ns = ...

-- =========================================================
-- A companion's shared chronicle (1.2): every book and every quieter
-- time you have with one person, newest first, as plain facts. Nothing is
-- recorded for it; it reads the books and runs you share
-- (ns.CompanionSharedAdventures), the stories they point at, and the bond
-- receipts that name the person (BondReceipts.lua, imported runs too).
--   ns.CompanionChronicle(key) -> { row, ... } newest first, or {}
-- A row: { kind = "book" (has a story) | "run" (a recording, no story) |
--   "quiet" (a time together that made no book), at, secs, place, title,
--   storyId, runId, live, source (nil, or "rts" for an imported run),
--   fell (times this person fell, nil when the run keeps no such fact),
--   partyFell (times anyone fell, nil when unknown) }
-- 1.4: a row of kind "road" is a moment of the solo road with this person
--   (ns.WorldMemory.CompanionRoadMoments, the weightiest few): { kind = "road",
--   at, place, sub, how (res, save, revenge, duel, gift ...), foe, volId, beatId }.
--   None while "Name other players in volumes" is off; a person forgotten or a
--   moment left out is gone because the lookup reads the volumes live.
-- A receipt that sits in the time and place of a row already listed is
-- not listed twice. An imported row never carries a fall: that addon
-- keeps none. Words live in UI_CompanionChronicle.lua.
-- In character later: a book row reads as a chapter title and where it
-- happened; a quiet row as an evening in a place.
-- =========================================================

local C = { gen = 0, cache = {}, ROAD_MOST = 5 }
ns.companionChronicle = C

local function Plain(s) return ns.StripColors and ns.StripColors(tostring(s or "")) or tostring(s or "") end
local function Clean(s)
    s = type(s) == "string" and Plain(s):match("^%s*(.-)%s*$") or ""
    return s ~= "" and s or nil
end

local function FindStory(id)
    if not id then return nil end
    for _, st in ipairs(RetoldDB.stories or {}) do if st.id == id then return st end end
    return nil
end

-- What the run keeps about falls: this person's and everyone's
local function Falls(run, key)
    if type(run) ~= "table" then return nil, nil end
    -- (a run that counted its falls and found none: nobody fell)
    if (type(run.deathsBy) ~= "table" or next(run.deathsBy) == nil) then
        if run.deaths ~= nil and tonumber(run.deaths) == 0 then return 0, 0 end
        return nil, nil
    end
    local counts = ns.FoldNameCounts and ns.FoldNameCounts(run.deathsBy, run) or run.deathsBy
    local mine, all = 0, 0
    for who, n in pairs(counts) do
        n = tonumber(n) or 0
        all = all + n
        if ns.SameCharacter(who, key) then mine = mine + n end
    end
    return mine, all
end

local function PlaceOf(run, st)
    local where = st and type(st.book) == "table" and st.book.instance or nil
    where = Clean(where) or Clean(run and (run.instanceName or run.zone or run.title))
    -- (a place line "Zone - corner": the zone alone)
    return where and (where:match("^(.-)%s+%-%s+") or where) or nil
end

local function Overlaps(a, b)
    if (a.place or ""):lower() ~= (b.place or ""):lower() then return false end
    local sa, sb = math.max(a.secs or 0, 60), math.max(b.secs or 0, 60)
    return a.at <= b.at + sb and b.at <= a.at + sa
end

local function Build(key)
    local rows, runIds = {}, {}
    for _, s in ipairs(ns.CompanionSharedAdventures and ns.CompanionSharedAdventures(key) or {}) do
        local run = s.runId and ns.FindAdventure(s.runId) or nil
        local st = s.storyId and FindStory(s.storyId) or nil
        local at = tonumber(run and run.startTime) or tonumber(st and st.startTime) or 0
        local secs = tonumber(run and run.duration) or tonumber(st and st.duration) or 0
        if secs <= 0 and run and run.startTime and run.endTime then secs = tonumber(run.endTime) - tonumber(run.startTime) end
        local fell, party = Falls(run, key)
        rows[#rows + 1] = { kind = s.storyId and "book" or "run", at = at, secs = math.max(0, secs), place = PlaceOf(run, st),
            title = Clean(s.title) or "Adventure", storyId = s.storyId, runId = s.runId, live = s.live,
            fell = fell, partyFell = party }
        if s.runId then runIds[s.runId] = true end
    end
    local held = #rows
    for _, r in ipairs(ns.BondReceipts and ns.BondReceipts() or {}) do
        local them = false
        for _, p in ipairs(type(r.people) == "table" and r.people or {}) do
            if ns.SameCharacter(p, key) then them = true break end
        end
        local at = tonumber(r.at) or 0
        if them and at > 0 and not (r.runId and runIds[r.runId]) then
            local row = { kind = "quiet", at = at, secs = tonumber(r.secs) or 0, place = Clean(r.zone), source = r.source }
            local dup = false
            for i = 1, held do
                if rows[i].at > 0 and Overlaps(row, rows[i]) then dup = true break end
            end
            if not dup then rows[#rows + 1] = row end
        end
    end
    -- (1.4) the solo road: a few weighty moments with this person
    local WM = ns.WorldMemory
    for _, m in ipairs(WM and WM.CompanionRoadMoments and WM.CompanionRoadMoments(nil, key, C.ROAD_MOST) or {}) do
        rows[#rows + 1] = { kind = "road", at = tonumber(m.at) or 0, place = Clean(m.place), sub = Clean(m.sub), how = m.how,
            foe = Clean(m.foe), volId = m.volId, beatId = m.beatId }
    end
    table.sort(rows, function(a, b) return (a.at or 0) > (b.at or 0) end)
    return rows
end

function ns.CompanionChronicle(key)
    if type(key) ~= "string" or type(RetoldDB) ~= "table" or not RetoldDB.players or not RetoldDB.players[key] then return {} end
    local stamp = table.concat({ C.gen, #(RetoldDB.stories or {}), #(RetoldDB.adventures or {}),
        #(RetoldDB.bondReceipts or {}) }, ":")
    local hit = C.cache[key]
    if hit and hit.stamp == stamp then return hit.rows end
    local ok, rows = pcall(Build, key)
    if not ok then rows = {} end
    C.cache[key] = { stamp = stamp, rows = rows }
    return rows
end

function C.Forget() C.gen = C.gen + 1 C.cache = {} end
for _, what in ipairs({ "companionChanged", "bondReceipt", "storyAdded", "shelfChanged", "runJudged", "runEnded", "companionRemoved",
    "companionRestored", "volumeChanged", "volumeBound", "personForgotten", "metForgotten" }) do
    ns.Listen(what, C.Forget)
end
