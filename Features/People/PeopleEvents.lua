local ADDON_NAME, ns = ...

-- =========================================================
-- People (0.8.0: split out of Events.lua): the game events that keep the
-- run's roster, people's looks and your companions up to date.
-- =========================================================

ns.On("PLAYER_ENTERING_WORLD", function()
    ns.LearnLooks("player")
end)

-- 0.6.4: role changes update the roster
ns.On({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED" }, function(event)
    ns.SyncAdventureRoster()
    -- 0.6.4: fill in race and sex for older runs' shadows
    if event == "GROUP_ROSTER_UPDATE" and ns.ForEachGroupUnit then
        ns.ForEachGroupUnit(function(u) ns.LearnLooks(u) end)
    end
end)

ns.On({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT" }, function(event)
    local unit = (event == "PLAYER_TARGET_CHANGED") and "target" or "mouseover"
    ns.LearnLooks(unit)
    if UnitExists(unit) and ns.SafeBool(UnitIsPlayer(unit)) and ns.Get("autoUpdateKnown") then
        local fullName = ns.GetUnitFullName(unit)
        local key = fullName and ns.FindPlayerKey(fullName, true)
        if key and RetoldDB.players[key] then
            ns.CaptureVisibleUnitFields(unit, RetoldDB.players[key])
        end
    end
end)

-- 0.6.4: a pull is when the group is together, so the roster sees who is
-- really in the run
ns.On({ "PLAYER_REGEN_DISABLED", "ENCOUNTER_START" }, function()
    ns.SyncAdventureRoster()
end)

-- 1.1.0: a probe for the self-check. Inside a dungeon a friend is
-- sometimes kept under a first name alone; the full name is remembered by
-- GUID, so this notes whether a party member's GUID, "is a player" and
-- full name can be read at the instance door (at once and 3 s later).
-- One "door names" line per member and moment; the report lists them.
local function ReadShape(val)
    if val == nil then return "nil" end
    return ns.IsSecret(val) and "secret" or "read"
end
local function ProbeDoor(when)
    if not ns.SelfCheckSeen or not ns.ForEachGroupUnit then return end
    ns.ForEachGroupUnit(function(u)
        if u == "player" or not UnitExists(u) then return end
        local okG, guid = pcall(UnitGUID, u)
        local okP, isPlayer = pcall(UnitIsPlayer, u)
        local full = ns.GetUnitFullName(u)
        ns.SelfCheckSeen("door names", string.format("%s %s: guid %s, player %s, name %s", when, u,
            okG and ReadShape(guid) or "error", okP and ReadShape(isPlayer) or "error",
            (full and full:find("%s")) and "full" or (full and "first only" or "none")))
    end)
end
ns.On("PLAYER_ENTERING_WORLD", function()
    local okI, inInstance = pcall(IsInInstance)
    if not okI or not ns.SafeBool(inInstance) then return end
    ProbeDoor("door")
    if C_Timer and C_Timer.After then C_Timer.After(3, function() ProbeDoor("door+3s") end) end
end)
