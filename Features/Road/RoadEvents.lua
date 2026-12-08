local ADDON_NAME, ns = ...

-- =========================================================
-- The Road's events (1.0): who grew, when and where (Road.lua keeps it).
--  * Your own level up (PLAYER_LEVEL_UP), recording or not: one step of
--    your road with where you were, who was with you, what it came right
--    after and how you looked.
--  * A friend's level up (UNIT_LEVEL on party and raid units): only when a
--    level we already knew goes up by one. A first sighting, someone who
--    just joined, a drop or a secret value is never counted. While a run
--    records (and its "levels" lines are on) it is a [LEVEL] line like
--    your own; a companion you kept also gets the step on their road.
--  * A kept companion's level seen elsewhere (your group, friends list or
--    guild list): read locally, nothing asked or sent. A level higher
--    than the one last seen means they grew while you were apart: only the
--    new level and the day are kept.
-- =========================================================

local AFTER_SPAN = 180     -- seconds: what a step "came right after"
local FIGHT_SPAN = 20      -- a fight that just ended counts as mid-fight

local E = { known = {}, recent = nil }
ns.roadState = E   -- for the harness

local function Now() return time and time() or 0 end

local function Recent(kind, name)
    E.recent = { kind = kind, name = name, t = Now() }
end

-- What the step came right after, when it was close
local function After()
    if InCombatLockdown and InCombatLockdown() then return { kind = "fight" } end
    local r = E.recent
    if not r then return nil end
    local span = r.kind == "fight" and FIGHT_SPAN or AFTER_SPAN
    if Now() - r.t > span then return nil end
    return { kind = r.kind, name = r.name }
end

local function Recording()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if run and not run.paused then return run end
    return nil
end

local function GroupNames(except)
    local out = {}
    ns.ForEachGroupUnit(function(u)
        if ns.SafeBool(UnitIsPlayer(u)) then
            local n = ns.GetUnitFullName(u)
            if n and n ~= "" and n ~= except and #out < 40 then out[#out + 1] = n end
        end
    end)
    return out
end

local function Facts()
    local run = Recording()
    local zone = ns.SafeStr(GetRealZoneText()) or ns.SafeStr(GetZoneText())
    local sub = ns.SafeStr(GetSubZoneText())
    return {
        t = Now(),
        zone = zone,
        sub = (sub and sub ~= "" and sub ~= zone) and sub or nil,
        run = run and run.id or nil,
        after = After(),
    }
end

-- A kept companion (never a stranger): their key, or nil
local function Companion(name)
    local key = ns.CompanionByName and ns.CompanionByName(name)
    local e = key and RetoldDB and RetoldDB.players and RetoldDB.players[key]
    if type(e) ~= "table" or (e.kind or "player") ~= "player" then return nil end
    return key
end

-- ---------------------------------------------------------
-- Your own step
-- ---------------------------------------------------------
local function OwnStep(level)
    local me = ns.Me and ns.Me()
    if not me or not level then return end
    local info = Facts()
    info.with = GroupNames(me)
    local _, cf = UnitClass("player")
    info.class = ns.SafeStr(cf)
    local e = ns.KeepRoadStep(me, level, info, true)
    -- how you looked at that step (the same look a run keeps; the card's
    -- small portrait)
    if e and ns.CapturePlayerLook then
        ns.CapturePlayerLook(function(look) e.look = look end)
    end
end

ns.On("PLAYER_LEVEL_UP", function(_, level)
    OwnStep(ns.SafeNum(level))
end)

-- ---------------------------------------------------------
-- A friend's step, seen in your group
-- ---------------------------------------------------------
local function GroupUnit(unit)
    return type(unit) == "string" and (unit:match("^party%d$") or unit:match("^raid%d+$")) and not UnitIsUnit(unit, "player")
end

local function FriendStep(unit)
    if not GroupUnit(unit) or not UnitExists(unit) or not ns.SafeBool(UnitIsPlayer(unit)) then return end
    local name = ns.GetUnitFullName(unit)
    local level = ns.SafeNum(UnitLevel(unit))
    if not name or name == "" or not level or level <= 0 then return end
    local old = E.known[name]
    E.known[name] = level
    local key = Companion(name)
    local r = key and ns.RoadTable(key)
    if not old or level ~= old + 1 then
        -- (only noted: the level they are at now, never a step)
        if r then r.seen, r.seenAt = level, Now() end
        return
    end
    -- grew with you
    local run = Recording()
    -- (a friend who is apart from you: the party's "apart" facts tell it)
    if run and ns.LogOn("levels") and not (ns.MemberApart and ns.MemberApart(name, run)) then
        ns.RecordAdventureLine(string.format("[LEVEL] %s reached level %d", name, level))
    end
    if key then
        local info = Facts()
        info.with = GroupNames(name)
        local me = ns.Me and ns.Me()
        if me then table.insert(info.with, 1, me) end
        local _, cf = UnitClass(unit)
        info.class = ns.SafeStr(cf)
        ns.KeepRoadStep(key, level, info)
    end
end

ns.On("UNIT_LEVEL", function(_, unit) FriendStep(unit) end)

-- ---------------------------------------------------------
-- A kept companion's level seen anywhere: the first sighting is only
-- noted; a higher level means they grew while you were apart
-- ---------------------------------------------------------
function ns.RoadSaw(name, level)
    level = tonumber(level)
    if not level or level <= 0 or not ns.Get("keepRoad") then return end
    local key = Companion(name)
    if not key then return end
    local r = ns.RoadTable(key, true)
    if r.mine then return end
    if not r.seen then
        r.seen, r.seenAt = level, Now()
        return
    end
    if level > r.seen then
        ns.KeepRoadStep(key, level, { t = Now(), apart = true, from = r.seen })
    elseif level < r.seen then
        r.seen = level
    end
end

-- your group: who joined (their level now is only a sighting, or the
-- steps they took while apart)
ns.On({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }, function()
    local now = {}
    ns.ForEachGroupUnit(function(u)
        if ns.SafeBool(UnitIsPlayer(u)) then
            local name = ns.GetUnitFullName(u)
            local level = ns.SafeNum(UnitLevel(u))
            if name and level and level > 0 then
                now[name] = true
                if not E.known[name] then
                    E.known[name] = level
                    ns.RoadSaw(name, level)
                end
            end
        end
    end)
    for name in pairs(E.known) do if not now[name] then E.known[name] = nil end end
end)

-- your friends list and guild list (only what the game already shows)
ns.On("FRIENDLIST_UPDATE", function()
    local F = C_FriendList
    if not (F and F.GetNumFriends and F.GetFriendInfoByIndex) then return end
    local ok, n = pcall(F.GetNumFriends)
    for i = 1, (ok and tonumber(n) or 0) do
        local ok2, info = pcall(F.GetFriendInfoByIndex, i)
        if ok2 and type(info) == "table" and info.connected then
            ns.RoadSaw(ns.StripRealm(ns.SafeStr(info.name)), ns.SafeNum(info.level))
        end
    end
end)

ns.On("GUILD_ROSTER_UPDATE", function()
    if not (GetNumGuildMembers and GetGuildRosterInfo) then return end
    local ok, n = pcall(GetNumGuildMembers)
    for i = 1, (ok and tonumber(n) or 0) do
        local ok2, name, _, _, level = pcall(GetGuildRosterInfo, i)
        if ok2 then ns.RoadSaw(ns.StripRealm(ns.SafeStr(name)), ns.SafeNum(level)) end
    end
end)

-- ---------------------------------------------------------
-- What a step came right after
-- ---------------------------------------------------------
ns.On("QUEST_TURNED_IN", function(_, questID)
    local id = ns.SafeNum(questID)
    local title
    if id and C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
        title = ok and ns.SafeStr(t) or nil
    end
    Recent("quest", title)
end)
ns.On("ENCOUNTER_END", function(_, _, name, _, _, success)
    if ns.SafeNum(success) == 1 then Recent("boss", ns.SafeStr(name)) end
end)
ns.On("PLAYER_DEAD", function() Recent("fall") end)
ns.On("PLAYER_REGEN_ENABLED", function()
    if not (E.recent and E.recent.kind ~= "fight" and Now() - E.recent.t < 5) then Recent("fight") end
end)
ns.On("ZONE_CHANGED_NEW_AREA", function()
    Recent("place", ns.SafeStr(GetRealZoneText()))
end)
