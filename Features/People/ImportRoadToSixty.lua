local ADDON_NAME, ns = ...

-- =========================================================
-- Companion import, source 3: Road to Sixty (read only).
-- Its group runs of this character become times together (bond receipts)
-- with the people who stood in them; no book, no letter and no boss tale
-- is made from them, because it keeps places, times and parties only
-- (Dev/ADDON_INTEROP_SCHEMAS.md, section 3).
--   RECEIPTS  the runs only
--   PARTNERS  the runs, and people met in several runs as candidates
-- In character later: an imported run reads like a quiet evening
-- together at that place.
-- Layout read: version 4 and below. Not proven on a real saved file yet.
-- =========================================================

local MAX_VERSION = 4
local JOIN_GAP = 1800   -- an old split run: two ends of one place this close, nothing between

local function G(name) return rawget(_G, name) end
local function T(v) return type(v) == "table" and v or nil end

local function Stamp(t)
    t = tonumber(t)
    if not t or t <= 0 or not date then return nil end
    local ok, s = pcall(date, "%Y-%m-%d %H:%M", t)
    return ok and s or nil
end

-- a tally by PC (layout 3 and up) or a plain number (older)
local function Sum(v)
    if type(v) == "number" then return v end
    if type(v) ~= "table" then return 0 end
    local n = 0
    for _, x in pairs(v) do if type(x) == "number" then n = n + x end end
    return n
end

local function ClassName(file)
    file = ns.SafeStr(file)
    if not file or file == "" then return nil, nil end
    local names = T(rawget(_G, "LOCALIZED_CLASS_NAMES_MALE"))
    local name = names and ns.SafeStr(names[file]) or nil
    return name or (file:sub(1, 1):upper() .. file:sub(2):lower()), file
end

-- the runs: an "out" event whose summary is a party or a raid; old split
-- runs are joined; sorted copy, their list is never touched
local function Runs(events)
    local list = {}
    for _, e in ipairs(events) do
        if type(e) == "table" and type(e[1]) == "number" and type(e[2]) == "string" then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local runs, lastByPlace = {}, {}
    local groupAt = 0   -- time of the latest group start/end event
    for _, e in ipairs(list) do
        local kind = e[2]
        if kind == "grp" or kind == "grpx" then
            groupAt = e[1]
        elseif kind == "out" then
            local s = T(e[7])
            if s and (s.type == "party" or s.type == "raid") then
                local dur = math.max(tonumber(s.duration) or 0, 0)
                local prev = lastByPlace[e[6]]
                if prev and e[1] - prev.at < JOIN_GAP and groupAt <= prev.at and prev.type == s.type then
                    prev.secs = prev.secs + dur
                    prev.at = e[1]
                    for _, g in ipairs(T(s.party) or {}) do prev.party[g] = true end
                else
                    local run = { at = e[1], secs = dur, zone = ns.SafeStr(s.name), type = s.type,
                        instanceId = e[6], party = {} }
                    for _, g in ipairs(T(s.party) or {}) do if type(g) == "string" then run.party[g] = true end end
                    runs[#runs + 1] = run
                    lastByPlace[e[6]] = run
                end
            end
        end
    end
    return runs
end

local function Read(mode, ctx)
    local j = T(G("RoadToSixtyCharDB"))
    if not j then return nil, "no journey saved yet" end
    if type(j.version) == "number" and j.version > MAX_VERSION then
        return nil, "layout " .. j.version .. " is newer than we know"
    end
    if j.seeded == true then return nil, "a made-up journey" end
    local events = T(j.events)
    if not events then return nil, "no events" end
    local people = T(j.people) or {}
    local me = ns.SafeStr(UnitGUID and UnitGUID("player") or nil)
    local journeyId = ns.SafeStr(j.journeyId or j.id)
    if not journeyId then
        local first = events[1]
        journeyId = (me or "?") .. ":" .. tostring(type(first) == "table" and first[1] or j.start or j.started or 0)
    end

    local names, skipped = {}, 0
    local function Named(guid)
        if names[guid] then return names[guid] end
        local p = T(people[guid])
        local raw = p and ns.SafeStr(p.name)
        local key = raw and ns.ImportKey(raw)
        if key then names[guid] = key end
        return key
    end

    local receipts = {}
    for _, run in ipairs(Runs(events)) do
        local who = {}
        for guid in pairs(run.party) do
            if guid ~= me then
                local key = Named(guid)
                if key then who[#who + 1] = { name = ns.SafeStr(people[guid].name), id = guid }
                else skipped = skipped + 1 end
            end
        end
        table.sort(who, function(a, b) return a.id < b.id end)
        if #who > 0 then
            receipts[#receipts + 1] = { at = run.at, secs = run.secs, zone = run.zone,
                raid = run.type == "raid" or nil, people = who,
                journeyId = journeyId, instanceId = run.instanceId }
        end
    end

    local candidates = {}
    if mode == "PARTNERS" then
        local minRuns = ctx and ctx.minRuns or 2
        local guids = {}
        for guid in pairs(people) do if type(guid) == "string" and guid ~= me then guids[#guids + 1] = guid end end
        table.sort(guids)
        for _, guid in ipairs(guids) do
            local p = people[guid]
            local n = type(p) == "table" and (Sum(p.dungeons) + Sum(p.raidRuns)) or 0
            if n >= minRuns then
                local key = Named(guid)
                if key then
                    local c = { name = ns.SafeStr(p.name), id = guid, runs = n, level = tonumber(p.level),
                        guild = ns.SafeStr(p.guild), firstMet = Stamp(p.first), lastSeen = Stamp(p.last) }
                    c.class, c.classFile = ClassName(p.class)
                    candidates[#candidates + 1] = c
                else
                    skipped = skipped + 1
                end
            end
        end
    end
    return { candidates = candidates, receipts = receipts, names = names, skipped = skipped }
end

ns.RegisterImportSource({
    id = "rts", order = 30, label = "Road to Sixty", addon = "RoadToSixty",
    setting = "importRoadToSixty", curated = {}, Read = Read,
})
