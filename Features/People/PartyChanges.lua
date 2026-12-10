local ADDON_NAME, ns = ...

-- =========================================================
-- People (0.8.0): who joins and leaves the group while a run records.
-- "[PARTY] Thal joined" / "[PARTY] Mira left", mid-run only (the group a
-- run starts with is its roster; 1.0: a dungeon's run that begins with
-- the party's time outside also has who joined while it gathered).
-- =========================================================
ns.RegisterLogCat("travel", "party")
ns.RegisterLogTag(165, "[PARTY]", "someone joined or left the group mid-run.")

local members -- key -> name, the group as it was last seen (nil until the run's first look)

-- 1.1.0: one key and one name per person. The key is the GUID where the
-- game lets us read it, else the name. The name is the full one: a first
-- name alone becomes the run's full name for it, and once a person's full
-- name is known it is kept when the game falls back to the first name
-- (session only, nothing saved).
local fullByKey = {}
local function FirstOf(name) return (tostring(name or ""):match("^(%S+)") or ""):lower() end
local function HasLast(name) return tostring(name or ""):find("%S%s+%S") ~= nil end
local function BestName(key, name)
    name = ns.ResolveCanonicalPlayerName(ns.StripRealm(name)) or name
    if not HasLast(name) and ns.RunMemberName then name = ns.RunMemberName(name) or name end
    if not key then return name end
    local kept = fullByKey[key]
    if HasLast(name) then fullByKey[key] = name
    elseif kept and FirstOf(kept) == FirstOf(name) then name = kept end
    return name
end

-- The group now (you left out), or nil while a member's name is not known yet
local function Current()
    local now, ok = {}, true
    ns.ForEachGroupUnit(function(u)
        local name = ns.GetUnitFullName(u) or ns.SafeStr(UnitName(u))
        if not name or name == "" or name == UNKNOWNOBJECT or name == "Unknown" then ok = false return end
        local guid = UnitGUID and ns.SafeStr(UnitGUID(u)) or nil
        name = BestName(guid, name)
        now[guid or ("name:" .. name:lower())] = name
    end)
    return ok and now or nil
end

-- Who joined and who left between two looks. With no GUID to go by, a
-- "left" and a "joined" with the same first name, one of them without a
-- last name, are one person whose name the game wrote two ways: neither
-- is said.
local function Changes(before, now)
    local joined, left = {}, {}
    for key, name in pairs(now) do if not before[key] then joined[#joined + 1] = name end end
    for key, name in pairs(before) do if not now[key] then left[#left + 1] = name end end
    for i = #joined, 1, -1 do
        local j = joined[i]
        for k = #left, 1, -1 do
            local l = left[k]
            if (j == l or FirstOf(j) == FirstOf(l)) and (j == l or not HasLast(j) or not HasLast(l)) then
                table.remove(joined, i)
                table.remove(left, k)
                break
            end
        end
    end
    table.sort(joined)
    table.sort(left)
    return joined, left
end

-- 1.0: with nothing recording, who joins a party while it gathers is
-- kept with its chat in memory (Recording/PartyNote.lua), so a dungeon's
-- book can tell the strangers coming one by one. Nothing is saved unless
-- a run takes the minutes.
local outside -- key -> name, the group while nothing records
local function SyncOutside()
    if not (IsInGroup and IsInGroup()) then outside = nil return end
    local now = Current()
    if not now then return end
    if outside and ns.LogOn("party") then
        local joined = Changes(outside, now)
        for _, name in ipairs(joined) do ns.KeepNotRecorded("[PARTY] " .. name .. " joined") end
    end
    outside = now
end

local function Sync(quiet)
    local run = ns.GetActiveAdventure()
    if not run then return SyncOutside() end
    outside = nil
    if run.paused then return end
    local now = Current()
    if not now then return end
    if members and not quiet and ns.LogOn("party") then
        local joined, left = Changes(members, now)
        for _, name in ipairs(joined) do ns.RecordAdventureLine("[PARTY] " .. name .. " joined") end
        for _, name in ipairs(left) do ns.RecordAdventureLine("[PARTY] " .. name .. " left") end
    end
    members = now
end

ns.On("GROUP_ROSTER_UPDATE", function() Sync(false) end)
ns.OnRun("started", function() members = nil Sync(true) end)
ns.OnRun("resumed", function() members = nil Sync(true) end)
ns.OnRun("restore", function() members = nil end)
ns.OnRun("ended", function() members = nil fullByKey = {} end)

-- 1.1.0: runs recorded before 1.1.0 can hold a "joined" and a "left" in
-- the same second for one person, once by the first name alone and once by
-- the full name (the game gave both). Such a pair is left out of the Full
-- Log and the AI copy when they are read; the saved lines stay.
local function PartyLine(line)
    local stamp, rest = ns.StripColors(tostring(line or "")):match("^%[([^%]]*)%]%s*%[PARTY%]%s*(.-)%s*$")
    if not rest then return nil end
    local who, what = rest:match("^(.-) (joined)$")
    if not who then who, what = rest:match("^(.-) (left)$") end
    if not who or who == "" then return nil end
    return stamp, who, what
end
function ns.PartyNameFlips(tl)
    local hide, open = {}, {}
    for i, line in ipairs(type(tl) == "table" and tl or {}) do
        local stamp, who, what = PartyLine(line)
        if stamp then
            local key = stamp .. "\0" .. FirstOf(who)
            local list = open[key]
            if not list then list = {} open[key] = list end
            local pair
            for k, o in ipairs(list) do
                if o.what ~= what and o.who ~= who and HasLast(o.who) ~= HasLast(who) then pair = k break end
            end
            if pair then
                hide[list[pair].i], hide[i] = true, true
                table.remove(list, pair)
            else
                list[#list + 1] = { i = i, who = who, what = what }
            end
        end
    end
    return hide
end
ns.RegisterLogFold(function(tl) return ns.PartyNameFlips(tl) end)
