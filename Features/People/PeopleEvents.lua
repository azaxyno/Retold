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
