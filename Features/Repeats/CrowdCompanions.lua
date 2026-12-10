local ADDON_NAME, ns = ...

-- =========================================================
-- Crowd companions (1.1.0): a raid night names only a few people. Being in
-- the same raid is never a bond. Of a night's inner circle:
--   - people you already hold as companions always count;
--   - in a raid of 20 or 40 anyone else counts only after saying something
--     in the party's own lines, and at most 3 (2 in a raid of 40) a night;
--   - in a raid of 10 anyone else counts only once they were with you on 3
--     nights of 10-player raids (a static crew), and at most 3 a night.
-- 1.1.0 (D1, D2): a deed also counts like speech, inside the same cap: a
-- save from the edge or a raise between you and them (ns.RaidDeeds). And a
-- group of more than 10 that is not a raid (a battleground, a world event,
-- a gathering) is held to the same rule as a raid of 20 (3 a night, 2 once
-- it passes 30): a silent stranger never bonds there either.
-- Hooks into Bonds (ns.RegisterRosterFilter), so letters, receipts and
-- the companion bars all see the same short list. Older raids and every
-- dungeon are left alone.
-- =========================================================

ns.CROWD_NIGHT_CAP = { [10] = 3, [20] = 3, [40] = 2 }
ns.CROWD_STATIC_NIGHTS = 3
-- a non-raid group counts as a crowd past this many people
ns.CROWD_GROUP_OVER = 10
-- ...and as a 40-strong crowd (smaller cap) past this many
ns.CROWD_GROUP_HUGE = 30

local function Low(n)
    if type(n) ~= "string" then return nil end
    n = ns.StripRealm and ns.StripRealm(n) or n
    n = ns.StripHonorRank and ns.StripHonorRank(n) or n
    n = n:match("^%s*(.-)%s*$")
    return n ~= "" and n:lower() or nil
end

-- lines each person said in the night's own log
local function Said(run)
    local said = {}
    for _, line in ipairs(type(run.fullTimeline) == "table" and run.fullTimeline or {}) do
        local who = tostring(line or ""):match("^%[[%d:]+%] %[[^%]]+%] (.-): .+$")
        who = Low(who)
        if who then said[who] = (said[who] or 0) + 1 end
    end
    return said
end

-- nights (evenings) each person stood in a raid of this size with you
local staticCache = {}
local function Nights(size, run)
    local runs = ns.MyRuns and ns.MyRuns() or {}
    local stamp = size .. ":" .. #runs .. ":" .. tostring(runs[1] and runs[1].id) .. ":" .. tostring(run.id)
    local c = staticCache[size]
    if c and c.stamp == stamp then return c.map end
    local map, seen = {}, {}
    local function Count(adv)
        local night = ns.MetEvening and ns.MetEvening(adv.startTime) or 0
        for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
            local nm = Low(type(p) == "table" and p.name or p)
            if nm and not (type(p) == "table" and p.tier == "company") then
                seen[nm] = seen[nm] or {}
                if not seen[nm][night] then seen[nm][night] = true map[nm] = (map[nm] or 0) + 1 end
            end
        end
    end
    local counted = false
    for _, adv in ipairs(runs) do
        if adv.kind == "raid" and adv.isRaid and tonumber(adv.raidSize) == size then
            Count(adv)
            if adv == run or adv.id == run.id then counted = true end
        end
    end
    if not counted then Count(run) end
    staticCache[size] = { stamp = stamp, map = map }
    return map
end

-- how big a crowd this telling is: a raid's size, a big group's stand-in
-- size (20 or 40), or nil (a dungeon, a small group: left alone)
local function CrowdSize(run, parts)
    if run.kind == "raid" and run.isRaid == true then return tonumber(run.raidSize) or 20 end
    if run.kind == "dungeon" or run.isRaid then return nil end
    local n = #parts
    if n > ns.CROWD_GROUP_HUGE then return 40 end
    if n > ns.CROWD_GROUP_OVER then return 20 end
    return nil
end

-- who pulled you back or was raised by you / raised you: { [first, lower] = true }
local function Deeds(run, me)
    local out = {}
    if ns.RaidDeeds then
        local ok, d = pcall(ns.RaidDeeds, run, me)
        if ok and type(d) == "table" then out = d end
    end
    return out
end

function ns.CrowdRoster(run, parts)
    if type(run) ~= "table" then return parts end
    local size = CrowdSize(run, parts)
    if not size then return parts end
    local cap = ns.CROWD_NIGHT_CAP[size] or 3
    local said = Said(run)
    local deeds = size ~= 10 and Deeds(run, run.char or (ns.Me and ns.Me())) or {}
    local nights = size == 10 and Nights(size, run) or nil
    local out, fresh = {}, {}
    local me = Low(run.char) or (ns.Me and Low(ns.Me()))
    for _, p in ipairs(parts) do
        local name = type(p) == "table" and p.name or p
        local key = Low(name)
        if key and not (type(p) == "table" and p.tier == "company") then
            if key == me or (ns.CompanionByName and ns.CompanionByName(name)) then
                out[#out + 1] = p
            else
                local score = said[key] or 0
                local ok
                if size == 10 then ok = ((nights[key] or 0) >= ns.CROWD_STATIC_NIGHTS)
                else
                    local deed = deeds[(key:match("^(%S+)"))] and true or false
                    ok = score > 0 or deed
                    -- (a deed ranks above any amount of talk)
                    if deed then score = score + 1000 end
                end
                if ok then fresh[#fresh + 1] = { p = p, score = score, i = #fresh } end
            end
        end
    end
    table.sort(fresh, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.i < b.i end)
    for i = 1, math.min(cap, #fresh) do out[#out + 1] = fresh[i].p end
    return out
end

if ns.RegisterRosterFilter then ns.RegisterRosterFilter(ns.CrowdRoster) end
