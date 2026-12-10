local ADDON_NAME, ns = ...

-- =========================================================
-- Apart (1.1.0): a friend of a silent party run's core who is still in your
-- group and online but not close to you is "apart". The run goes on (see
-- Recording/RunGrace.lua); what they do out there is kept as plain facts for
-- the book's "Meanwhile" (Stories/NarratorMeanwhile.lua), as the game shows
-- it for your own group (place, level, fallen or not, away from keyboard):
--   [APART] Grim Stonefist went to Ironforge
--   [APART] Grim Stonefist reached level 32
--   [APART] Grim Stonefist fell
--   [APART] Grim Stonefist is up again
--   [APART] Grim Stonefist came back
-- Every line carries the tag. A line is written only when one of these
-- changes, at most one per friend per two minutes; a friend who is away from
-- the keyboard, or who does nothing worth a line, leaves none. Someone who is
-- dead or a ghost when they go out of sight (the walk back from a graveyard)
-- is never apart. While a friend is apart the other files do not write their
-- own level or death line (ns.MemberApart), and a fall out there is not added
-- to the run's deaths. Nothing here is sent anywhere.
-- Saved on the run: apartMem (short lowercase name -> what was last seen).
-- =========================================================
ns.RegisterLogTag(166, "[APART]", "a friend in your party who is away from you: where they went, a level, a fall, or that they came back.")

local LINE_GAP = 120   -- seconds between two lines about one friend

local function Now() return time and time() or 0 end

local function ShortKey(name)
    if type(name) ~= "string" then return nil end
    name = ns.StripColors and ns.StripColors(name) or name
    local first = ns.StripRealm(name):match("^(%S+)")
    return first and first:lower() or nil
end

-- Whether a friend of this run is apart right now (for the files that would
-- otherwise write their own level or death line)
function ns.MemberApart(name, run)
    run = run or (ns.GetActiveAdventure and ns.GetActiveAdventure())
    if type(run) ~= "table" or type(run.apartMem) ~= "table" then return false end
    local mem = run.apartMem[ShortKey(name)]
    return mem ~= nil and not mem.ignore
end

local function Say(run, mem, text, free)
    if not (ns.LogOn and ns.LogOn("party")) then return false end
    local now = Now()
    if not free and now - (mem.lineAt or 0) < LINE_GAP then return false end
    ns.RecordAdventureLine("[APART] " .. mem.full .. " " .. text)
    mem.lineAt, mem.wrote = now, true
    return true
end

-- Every tick of a party run: read each friend of the core who is away
function ns.ApartTick(run)
    if type(run) ~= "table" or type(run.core) ~= "table" then return end
    run.apartMem = type(run.apartMem) == "table" and run.apartMem or {}
    local mems, zones = run.apartMem, nil
    local seen = {}
    ns.ForEachGroupUnit(function(u)
        if not ns.SafeBool(UnitIsPlayer and UnitIsPlayer(u)) then return end
        local key = ShortKey(ns.SafeStr(UnitName and UnitName(u)))
        if not key or not run.core[key] then return end
        seen[key] = true
        zones = zones or ns.GroupRosterZones()
        local mem = mems[key]
        if not ns.GroupUnitConnected(u) then mems[key] = nil return end
        if ns.GroupUnitHere(u, zones) then
            if mem and mem.wrote and not mem.ignore then Say(run, mem, "came back", true) end
            mems[key] = nil
            return
        end
        -- away from you, online
        local dead = ns.SafeBool(UnitIsDeadOrGhost and UnitIsDeadOrGhost(u))
        local afk = ns.SafeBool(UnitIsAFK and UnitIsAFK(u))
        local zone = ns.GroupUnitZone(u, zones)
        local level = ns.SafeNum(UnitLevel and UnitLevel(u))
        if not mem then
            mem = { full = ns.GetUnitFullName(u) or ns.SafeStr(UnitName(u)) or key, level = level }
            if dead then mem.ignore = true end
            mems[key] = mem
        end
        if mem.ignore then return end
        if afk then return end
        if zone and zone ~= mem.zone then
            if Say(run, mem, "went to " .. zone) then mem.zone = zone end
        end
        if level and mem.level and level > mem.level then
            if Say(run, mem, "reached level " .. level) then mem.level = level end
        elseif level and not mem.level then
            mem.level = level
        end
        if dead and not mem.dead then
            if Say(run, mem, "fell") then mem.dead = true end
        elseif not dead and mem.dead then
            if Say(run, mem, "is up again") then mem.dead = nil end
        end
    end)
    -- friends who left the group are no longer tracked
    for key in pairs(mems) do if not seen[key] then mems[key] = nil end end
end

-- What the game says about each group member, written on each state change
-- so the self-check can show whether "close" works on the real client
function ns.ApartDebug(why)
    local parts = {}
    local zones = ns.GroupRosterZones()
    ns.ForEachGroupUnit(function(u)
        local name = ns.SafeStr(UnitName and UnitName(u)) or "?"
        local vis = ns.SafeBool(UnitIsVisible and UnitIsVisible(u))
        local mineMap, theirMap
        if C_Map and C_Map.GetBestMapForUnit then
            local okA, idA = pcall(C_Map.GetBestMapForUnit, "player")
            local okB, idB = pcall(C_Map.GetBestMapForUnit, u)
            mineMap, theirMap = okA and ns.SafeNum(idA), okB and ns.SafeNum(idB)
        end
        parts[#parts + 1] = string.format("%s connected=%s visible=%s sameMap=%s zone=%s",
            name, tostring(ns.GroupUnitConnected(u)), tostring(vis),
            tostring(mineMap ~= nil and mineMap == theirMap), tostring(ns.GroupUnitZone(u, zones)))
    end)
    ns.Debug("run", "party roster (" .. tostring(why) .. "): " .. (#parts > 0 and table.concat(parts, "; ") or "alone"))
end
