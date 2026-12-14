local ADDON_NAME, ns = ...

-- =========================================================
-- Fights (0.8.0: split out of Events.lua): what counts as a boss, the
-- combat poller and the combat events. What they record is in
-- FightRecord.lua.
-- =========================================================

local function IsBossUnit(unit)
    if not UnitExists(unit) then return false end
    if unit:match("^boss%d+$") then return true end
    local cls = ns.SafeStr(UnitClassification(unit))
    local lvl = ns.SafeNum(UnitLevel(unit))
    if (cls == "worldboss") or (lvl ~= nil and lvl < 0) then return true end
    local name = ns.SafeStr(UnitName(unit))
    if name and RetoldDB and RetoldDB.knownBosses and RetoldDB.knownBosses[name] then return true end
    local activeBoss = ns.GetActiveBossName()
    if name and activeBoss and activeBoss == name then return true end
    -- Classic dungeon bosses are plain elites (no skull, often no boss frames).
    -- Inside an instance, an elite with several times your max health counts.
    if cls == "elite" or cls == "rareelite" then
        local _, inInstance = ns.InstanceKind()
        if inInstance then
            local hpMax = ns.SafeNum(UnitHealthMax(unit))
            local myMax = ns.SafeNum(UnitHealthMax("player"))
            if hpMax and myMax and myMax > 0 and hpMax >= myMax * 4 then return true end
        end
    end
    return false
end
ns.IsBossUnit = IsBossUnit

-- The Forever client runs on the modern (secret-values) engine, where
-- COMBAT_LOG_EVENT_UNFILTERED is protected. Registering it from an addon
-- raises ADDON_ACTION_FORBIDDEN ("blocked from an action only available to
-- the Blizzard UI"), so Retold never registers it. Boss HP, pull ends and
-- aggro come from the combat poller below; boss kills from ENCOUNTER_END
-- and dead units; your own deaths from PLAYER_DEAD.
ns.combatLogAvailable = false


-- =========================================================
-- Combat poller (no combat log needed)
--  * live [BOSS HP] milestones from boss / target / focus / party targets
--  * pull end: the whole group out of combat -> boss milestones reset
--  * [AGGRO] when an enemy's target moves from one party member to another
-- Plain frame + OnUpdate: never touches protected functions.
-- =========================================================
do
    local POLL_EVERY = 0.4
    local PULL_END_GRACE = 2.5
    local AGGRO_MOB_COOLDOWN = 4
    local AGGRO_GLOBAL_COOLDOWN = 1.5

    local poller = CreateFrame("Frame")
    local acc = 0
    local groupInCombat = false
    local lastCombatSeen = 0
    local mobTargets = {}   -- mob key -> { name = holder, t = time }
    local mobSwapAt = {}    -- mob key -> last logged swap time
    local lastSwapLog = 0
    local seen = {}

    local function ClearTable(t)
        for k in pairs(t) do t[k] = nil end
    end

    local BOSS_UNITS = { "boss1", "boss2", "boss3", "boss4", "boss5", "target", "focus",
        "party1target", "party2target", "party3target", "party4target" }

    local function IsTrue(v)
        return v == true and not ns.IsSecret(v)
    end

    local function AnyGroupInCombat()
        if UnitAffectingCombat and IsTrue(UnitAffectingCombat("player")) then return true end
        for i = 1, 4 do
            local u = "party" .. i
            if UnitExists(u) and UnitAffectingCombat and IsTrue(UnitAffectingCombat(u)) then return true end
        end
        return false
    end

    -- Name of the party member (or party pet) a unit token points at, else nil
    local function GroupHolderName(u)
        if not UnitExists(u) or not UnitIsUnit then return nil end
        local function Is(other)
            local ok, r = pcall(UnitIsUnit, u, other)
            return ok and IsTrue(r)
        end
        -- (1.1.0: a pet comes with its owner's name as a second value, a
        -- party member with their unit token as a third)
        if Is("player") then return ns.StripRealm(UnitName("player")), nil, "player" end
        if Is("pet") then return ns.SafeStr(UnitName("pet")), ns.StripRealm(UnitName("player")) end
        for i = 1, 4 do
            if Is("party" .. i) then return ns.StripRealm(UnitName("party" .. i)), nil, "party" .. i end
            if Is("partypet" .. i) then return ns.SafeStr(UnitName("partypet" .. i)), ns.StripRealm(UnitName("party" .. i)) end
        end
        return nil
    end

    local function DisplayName(short)
        if not short then return nil end
        return (ns.ResolveCanonicalPlayerName(short)) or short
    end

    local function PollBossHP()
        if not ns.RecordAdventureBossHP then return end
        ClearTable(seen)
        local activeBoss = ns.GetActiveBossName()
        for _, u in ipairs(BOSS_UNITS) do
            if activeBoss and UnitExists(u) and ns.SafeBool(UnitIsDead(u)) and not ns.SafeBool(UnitIsPlayer(u))
                and ns.SafeStr(UnitName(u)) == activeBoss then
                -- The boss died on someone's target or a boss frame (kills are de-duplicated)
                if ns.RecordAdventureBossKill(activeBoss) then
                    ns.RequestScreenshot("boss", "Defeated " .. activeBoss)
                end
                activeBoss = nil
            elseif UnitExists(u) and not ns.SafeBool(UnitIsDead(u)) and ns.SafeBool(UnitCanAttack("player", u)) and not ns.SafeBool(UnitIsPlayer(u)) and IsBossUnit(u) then
                local bName = ns.SafeStr(UnitName(u))
                if bName and not seen[bName] then
                    seen[bName] = true
                    ns.RecordAdventureBossEngage(bName, u)
                    local pct = ns.HealthPct(u)
                    if pct then ns.RecordAdventureBossHP(bName, pct) end
                end
            end
        end
    end

    local function ScanMob(u, now)
        ns.FightSeeUnit(u)
        if not UnitExists(u) or ns.SafeBool(UnitIsPlayer(u)) or ns.SafeBool(UnitIsDead(u)) then return end
        if not ns.SafeBool(UnitCanAttack("player", u)) then return end
        if UnitAffectingCombat and not IsTrue(UnitAffectingCombat(u)) then return end
        local mobName = ns.SafeStr(UnitName(u))
        if not mobName then return end
        local key = (UnitGUID and ns.SafeStr(UnitGUID(u))) or (mobName .. ":" .. u)
        if seen[key] then return end
        seen[key] = true

        local holder, owner, holderUnit = GroupHolderName(u .. "target")
        if not holder then return end -- fleeing, stunned or targeting nobody: keep the last holder
        -- a foe going for the tank is the tank's work, not a fact worth a line
        local tank = holderUnit and ns.GetUnitRole and ns.GetUnitRole(holderUnit) == "TANK" or false
        ns.FightNoteHolder(key, owner and holder or DisplayName(holder), owner and DisplayName(owner) or nil, tank)
        ns.RecordAdventureAggroSample(DisplayName(holder))

        local prev = mobTargets[key]
        mobTargets[key] = { name = holder, t = now }
        if prev and prev.name ~= holder then
            if (now - (mobSwapAt[key] or 0)) >= AGGRO_MOB_COOLDOWN and (now - lastSwapLog) >= AGGRO_GLOBAL_COOLDOWN then
                mobSwapAt[key] = now
                lastSwapLog = now
                ns.RecordAdventureAggroSwap(mobName, DisplayName(prev.name), DisplayName(holder))
            end
        end
    end

    local function PollAggro(now)
        ClearTable(seen)
        ScanMob("target", now)
        ScanMob("focus", now)
        ScanMob("mouseover", now)
        for i = 1, 4 do ScanMob("party" .. i .. "target", now) end
        for i = 1, 5 do ScanMob("boss" .. i, now) end
        for i = 1, 40 do
            local u = "nameplate" .. i
            if UnitExists(u) then ScanMob(u, now) end
        end
    end

    local function Tick()
        local run = ns.GetActiveAdventure()
        if not run then
            -- (1.1.1: with no run the poller sleeps; a run wakes it)
            groupInCombat = false
            poller:Hide()
            return
        end
        if run.paused then
            groupInCombat = false
            return
        end
        local now = GetTime()
        if AnyGroupInCombat() then
            ns.FightBegin()
            groupInCombat = true
            lastCombatSeen = now
            PollBossHP()
            PollAggro(now)
        elseif groupInCombat and (now - lastCombatSeen) >= PULL_END_GRACE then
            groupInCombat = false
            ClearTable(mobTargets)
            ClearTable(mobSwapAt)
            ns.EndAdventureBossPull()
            ns.FightFlush()
        end
    end

    poller:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < POLL_EVERY then return end
        acc = 0
        local ok, err = pcall(Tick)
        if not ok and not poller.reported then
            poller.reported = true
            ns.Debug("error", "combat poller: " .. tostring(err))
            print("|cffffd100Retold|r |cffff6b6bcombat poller error:|r " .. tostring(err) .. " |cff9aa5b4(/retold debug for a report)|r")
        end
    end)

    -- 1.1.1: it runs only while a run is live (it hides itself when
    -- none is); a run that starts, goes on or comes back wakes it
    poller:Hide()
    local function Wake() poller:Show() end
    ns.OnRun("started", Wake)
    ns.OnRun("resumed", Wake)
    ns.OnRun("restore", function(_, goesOn) if goesOn then Wake() end end)
    function ns.CombatPollerOn() return poller:IsShown() and true or false end

    -- Threat events just make the next poll happen right away
    function ns.PollCombatSoon()
        acc = POLL_EVERY
    end

    -- PLAYER_REGEN_* hooks (called from the main handler)
    function ns.NoteCombatStarted()
        groupInCombat = true
        lastCombatSeen = GetTime()
        acc = POLL_EVERY
    end
end

-- =========================================================
-- Combat events
-- =========================================================
local lastKillerByVictim = {}
local recentLoggedDeaths = {}

-- Threat events just make the next poll happen right away
ns.On({ "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE" }, function()
    ns.PollCombatSoon()
end)

ns.On({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT" }, function(event)
    local unit = (event == "PLAYER_TARGET_CHANGED") and "target" or "mouseover"
    ns.LearnBossLooks(unit)
    if event == "PLAYER_TARGET_CHANGED" and UnitExists("target") and not ns.SafeBool(UnitIsPlayer("target"))
        and ns.SafeBool(UnitCanAttack("player", "target")) and not ns.SafeBool(UnitIsDead("target")) then
        if IsBossUnit("target") and UnitAffectingCombat and UnitAffectingCombat("player") then
            local bName = ns.SafeStr(UnitName("target"))
            if bName then
                ns.RecordAdventureBossEngage(bName, "target")
            end
        end
    end
end)

ns.On("PLAYER_REGEN_DISABLED", function()
    -- No "[Combat] Entered combat" line: the [Status] line already says
    -- In Combat / Out of Combat, and the extra lines crowded the slices.
    ns.RecordAdventureCombatState(true)
    ns.NoteCombatStarted()
    if UnitExists("target") and IsBossUnit("target") and ns.SafeBool(UnitCanAttack("player", "target")) then
        local bName = ns.SafeStr(UnitName("target"))
        if bName then
            ns.RecordAdventureBossEngage(bName, "target")
        end
    end
end)

ns.On("PLAYER_REGEN_ENABLED", function()
    ns.RecordAdventureCombatState(false)
end)

-- a raid lord's name as the game gave it, unless it looks internal (Recording/RaidLearned.lua)
local function LordShown(encounterID, encounterName)
    local raw = ns.SafeStr(encounterName)
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if raw and run and run.isRaid and ns.LordName then
        local ok, name = pcall(ns.LordName, run, ns.SafeNum(encounterID), raw)
        if ok and name then return name end
    end
    return raw
end

ns.On("ENCOUNTER_START", function(_, encounterID, encounterName)
    local bName = LordShown(encounterID, encounterName)
    if bName then
        ns.RecordAdventureBossEngage(bName, nil, encounterID)
    end
end)

ns.On("ENCOUNTER_END", function(_, encounterID, encounterName, _, _, success)
    local bName = LordShown(encounterID, encounterName)
    if bName and success == 1 then
        local recorded = ns.RecordAdventureBossKill(bName)
        if recorded then
            ns.RequestScreenshot("boss", "Defeated " .. bName)
        end
    elseif bName then
        -- Wipe or reset: the next attempt logs its milestones again
        ns.EndAdventureBossPull()
    end
end)

ns.On("UNIT_HEALTH", function(_, unit)
    if not unit then return end
    if unit == "target" or unit:match("^boss%d+$") then
        if UnitExists(unit) and ns.SafeBool(UnitIsDead(unit)) then
            -- Boss-kill fallback now that the combat log is off-limits:
            -- a dead boss frame, skull/worldboss, or the boss we were fighting.
            local bName = ns.SafeStr(UnitName(unit))
            local activeBoss = ns.GetActiveBossName()
            local isBoss = unit:match("^boss%d+$") or IsBossUnit(unit)
                or (bName and activeBoss and activeBoss:lower() == bName:lower())
            if bName and isBoss then
                if ns.RecordAdventureBossKill(bName) then
                    ns.RequestScreenshot("boss", "Defeated " .. bName)
                end
            end
        elseif UnitExists(unit) and ns.SafeBool(UnitCanAttack("player", unit)) then
            if IsBossUnit(unit) then
                local bName = ns.SafeStr(UnitName(unit))
                local pct = ns.HealthPct(unit)
                if bName and pct then
                    if UnitAffectingCombat and UnitAffectingCombat("player") then
                        ns.RecordAdventureBossEngage(bName, unit)
                    end
                    ns.RecordAdventureBossHP(bName, pct)
                end
            end
        end
    elseif unit == "player" or unit:match("^party%d+$") then
        ns.RecordAdventureUnitVitals(unit)
    end
end)

ns.On("UNIT_POWER_UPDATE", function(_, unit)
    if unit == "player" or (unit and unit:match("^party%d+$")) then
        ns.RecordAdventureUnitVitals(unit)
    end
end)

ns.On("PLAYER_DEAD", function()
    local selfName = ns.StripRealm(UnitName("player")) or "Player"
    local now = GetTime()
    if not recentLoggedDeaths[selfName] or (now - recentLoggedDeaths[selfName]) > 3 then
        recentLoggedDeaths[selfName] = now
        ns.RecordAdventureDeath(selfName, true, lastKillerByVictim[selfName])
        -- the copy's Status line reads deaths from the combat buffer
        local e = ns.PushLog(ns.logs.combat, ns.ColorText("died", ns.COLORS.death))
        if e then e.at = time() end
    end
end)
