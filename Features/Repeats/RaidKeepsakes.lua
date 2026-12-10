local ADDON_NAME, ns = ...

-- =========================================================
-- Raid keepsakes (1.1.0): what a raid night must have held before it
-- counts toward a companion letter or a memory by the fire. Standing in
-- the same raid is never enough, and the dungeon moments (beaten back and
-- cleared anyway, a long night, a whole run together) mean nothing in a
-- crowd. A night keeps something only when it held one of three things:
--   breakthrough  a lord fell for the first time, after being lost to
--   fullSet       the recorder's own set was made whole that night
--   save          one of you pulled the other back from the edge
-- and then only for the inner circle (the company is never a name).
--   ns.IsRaidNight(src)          a run or book told as a raid night
--   ns.RaidKeepsake(src)         { breakthrough, fullSet, lord } of a run
--                                or a book (plain facts, nothing saved)
--   ns.RaidSaves(run, me)        { [first name, lower] = true }: who
--                                saved you or was saved by you, low enough
--   ns.RaidInner(src)            the inner circle, a set of lower names
-- The letter bar plugs in below (Moments.lua ns.RegisterMomentRule); the
-- bar for memories is Features/Recall/RecallRaid.lua. Words for the three
-- moments live with the other moments' words.
-- In character later: nothing here is worded.
-- =========================================================

-- a save is a keepsake when the one saved was at this share of their
-- health or under (a line that kept no figure counts)
ns.RAID_SAVE_PCT = 30
-- a lord's first fall is a breakthrough from this many tries on
ns.RAID_BREAK_TRIES = 2

local function Low(n)
    if type(n) ~= "string" then return nil end
    n = ns.StripRealm and ns.StripRealm(n) or n
    n = n:match("^%s*(.-)%s*$")
    return n ~= "" and n:lower() or nil
end
local function First(n) return n and tostring(n):match("^(%S+)") or nil end

function ns.IsRaidNight(src)
    return type(src) == "table" and src.kind == "raid" and src.isRaid == true and not src.legacyRaid
end

function ns.RaidKeepsake(src)
    if not ns.IsRaidNight(src) then return nil end
    local k = { breakthrough = false, fullSet = false }
    local most = 0
    for id, b in pairs(type(src.bosses) == "table" and src.bosses or {}) do
        local tries = type(b) == "table" and tonumber(b.tries) or 0
        if type(b) == "table" and b.killed and b.firstKill and tries >= ns.RAID_BREAK_TRIES then
            k.breakthrough = true
            -- (the one that cost the most, for whoever words it)
            if tries > most then most, k.lord = tries, (b.encId or id) end
        end
    end
    for _, m in ipairs(type(src.setMilestones) == "table" and src.setMilestones or {}) do
        if type(m) == "table" and m.kind == "full" then k.fullSet = true end
    end
    return k
end

function ns.RaidInner(src)
    local set = {}
    for _, p in ipairs(type(src) == "table" and type(src.participants) == "table" and src.participants or {}) do
        local name = Low(type(p) == "table" and p.name or p)
        if name and not (type(p) == "table" and p.tier == "company") then set[name] = true end
    end
    return set
end

-- who pulled you back, or whom you pulled back (the run's own log)
function ns.RaidSaves(run, me)
    local out = {}
    if type(run) ~= "table" or not me or not (ns.narrator and ns.narrator.Events) then return out end
    local ok, events = pcall(ns.narrator.Events, run)
    if not ok or type(events) ~= "table" then return out end
    local mine = First(me)
    local function Me(n) return n and (ns.SameCharacter(n, me) or First(n) == mine) end
    for _, e in ipairs(events) do
        if e.kind == "saved" and e.who and e.by and (not tonumber(e.pct) or tonumber(e.pct) <= ns.RAID_SAVE_PCT) then
            local other = (Me(e.who) and e.by) or (Me(e.by) and e.who) or nil
            other = other and not Me(other) and First(other)
            if other then out[other:lower()] = true end
        end
    end
    return out
end

-- 1.1.0: a deed between you and someone: a save from the edge, or a raise
-- either way (the crowd's cap lets a doer in as a speaker). Plain facts.
function ns.RaidDeeds(run, me)
    local out = ns.RaidSaves(run, me)
    if type(run) ~= "table" or not me or not (ns.narrator and ns.narrator.Events) then return out end
    local ok, events = pcall(ns.narrator.Events, run)
    if not ok or type(events) ~= "table" then return out end
    local mine = First(me)
    local function Me(n) return n and (ns.SameCharacter(n, me) or First(n) == mine) end
    for _, e in ipairs(events) do
        if e.kind == "rez" and e.who and e.target then
            local other = (Me(e.who) and e.target) or (Me(e.target) and e.who) or nil
            other = other and not Me(other) and First(other)
            if other then out[other:lower()] = true end
        end
    end
    return out
end

-- ---------------------------------------------------------
-- The letter bar: one raid night, one person
-- ---------------------------------------------------------
-- what two people did between themselves still counts on a night that paid off
local PERSONAL = { talk = true, laugh = true, names = true, emotes = true }
-- (one run's facts are asked once for everyone in it)
local last = setmetatable({}, { __mode = "k" })

local function Night(run, me)
    local n = last[run]
    if n and n.me == me then return n end
    n = { me = me, keep = ns.RaidKeepsake(run) or {}, saves = ns.RaidSaves(run, me), inner = ns.RaidInner(run) }
    last[run] = n
    return n
end

function ns.RaidMomentRule(run, name, kinds, info)
    if not ns.IsRaidNight(run) then return nil end
    local n = Night(run, info and info.me)
    local out = {}
    local key = Low(name)
    if not key or not n.inner[key] then return out end
    local first = First(key)
    if n.saves[first] then out.raidSave = true end
    if info and info.most then
        if n.keep.breakthrough then out.raidBreakthrough = true end
        if n.keep.fullSet then out.raidFullSet = true end
    end
    if next(out) then
        for k in pairs(PERSONAL) do if kinds[k] then out[k] = true end end
    end
    return out
end

if ns.RegisterMomentRule then ns.RegisterMomentRule(ns.RaidMomentRule) end
