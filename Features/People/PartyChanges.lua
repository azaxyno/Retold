local ADDON_NAME, ns = ...

-- =========================================================
-- People (0.8.0): who joins and leaves the group while a run records.
-- "[PARTY] Thal joined" / "[PARTY] Mira left", mid-run only (the group a
-- run starts with is its roster; 1.0: a dungeon's run that begins with
-- the party's time outside also has who joined while it gathered).
-- =========================================================
ns.RegisterLogCat("travel", "party")
ns.RegisterLogTag(165, "[PARTY]", "someone joined or left the group mid-run.")

local members -- name -> true, the group as it was last seen (nil until the run's first look)

-- The group now (you left out), or nil while a member's name is not known yet
local function Current()
    local now, ok = {}, true
    ns.ForEachGroupUnit(function(u)
        local name = ns.GetUnitFullName(u) or ns.SafeStr(UnitName(u))
        if not name or name == "" or name == UNKNOWNOBJECT or name == "Unknown" then ok = false return end
        now[ns.ResolveCanonicalPlayerName(ns.StripRealm(name)) or name] = true
    end)
    return ok and now or nil
end

-- 1.0: with nothing recording, who joins a party while it gathers is
-- kept with its chat in memory (Recording/PartyNote.lua), so a dungeon's
-- book can tell the strangers coming one by one. Nothing is saved unless
-- a run takes the minutes.
local outside -- name -> true, the group while nothing records
local function SyncOutside()
    if not (IsInGroup and IsInGroup()) then outside = nil return end
    local now = Current()
    if not now then return end
    if outside and ns.LogOn("party") then
        local joined = {}
        for name in pairs(now) do if not outside[name] then joined[#joined + 1] = name end end
        table.sort(joined)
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
        local joined, left = {}, {}
        for name in pairs(now) do if not members[name] then joined[#joined + 1] = name end end
        for name in pairs(members) do if not now[name] then left[#left + 1] = name end end
        table.sort(joined)
        table.sort(left)
        for _, name in ipairs(joined) do ns.RecordAdventureLine("[PARTY] " .. name .. " joined") end
        for _, name in ipairs(left) do ns.RecordAdventureLine("[PARTY] " .. name .. " left") end
    end
    members = now
end

ns.On("GROUP_ROSTER_UPDATE", function() Sync(false) end)
ns.OnRun("started", function() members = nil Sync(true) end)
ns.OnRun("resumed", function() members = nil Sync(true) end)
ns.OnRun("restore", function() members = nil end)
ns.OnRun("ended", function() members = nil end)
