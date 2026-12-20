local ADDON_NAME, ns = ...

-- =========================================================
-- Fights (0.8.0: split out of Runs.lua): what a run records about
-- combat: aggro, bosses, danger, saves, deaths. The [FIGHT] lines are in
-- FightTracker.lua, the game events in CombatEvents.lua.
-- =========================================================
local PushTimeline, PreciseStamp = ns.PushTimeline, ns.PreciseStamp

-- The Full Log lines this file's feature writes: their groups (one switch
-- each in Options > Recording) and their tags (explained to the story AI)
ns.RegisterLogGroup(10, { key = "combat", label = "Fights and kills", cats = { "fights", "fightStreaks", "kills", "aggro", "spells", "cc", "pets" },
    tip = "One line per fight (easy trash fights folded into one) with the moves each person used most, elite and named kills, interrupts, aggro swaps, big spells, crowd control and pets." })
ns.RegisterLogGroup(20, { key = "bosses", label = "Bosses and danger", cats = { "bossCasts", "danger" },
    tip = "What bosses cast and at whom, near deaths and saves. Boss pulls, kills and wipes are always kept." })
ns.RegisterLogTag(10, "[FIGHT]", "one line per fight: foes, length, the moves each person used most (\"used Raptor Strike x6; Snips: Claw\"), fleeing, aggro, who got low or fell, and, if someone fell, whom foes went for first and late joiners (seen, never blame), who landed the killing blows (\"killing blows: Thal 3, Mira 1\", only when the player turned the detailed combat log on), the outcome.")
ns.RegisterLogTag(20, "[FIGHTS]", "a streak of easy fights against one foe (\"14x Windsong Crawler\"): one sentence of travel color.")
ns.RegisterLogTag(30, "[KILL]", "an elite, rare or named foe defeated; a rare may end with who finished it, worded as for a boss.")
ns.RegisterLogTag(40, "[BOSS ENGAGED] [BOSS KILL] [BOSS RESET] [WIPE #N]", "a boss fight: its length, the attempt (\"attempt 2\"), how low the boss got (\"at 14%\"), who fell, was saved, interrupted or cried for help, the moves used, and at the end who finished it (\"Thal and Mira brought it down\" is a guess from who had it targeted, worded as shared; \"Mira struck the last blow\" is sure). Nearby [NPC] lines are its yells.")
ns.RegisterLogTag(50, "[BOSS CAST]", "what a boss cast and at whom.")
ns.RegisterLogTag(60, "[SPELL]", "a big cooldown or crowd control cast.")
ns.RegisterLogTag(70, "[CC]", "mind control, fear, stun, polymorph.")
ns.RegisterLogTag(80, "[AGGRO]", "a foe turning on someone else.")
ns.RegisterLogTag(85, "[INTERRUPT]", "a party member cut off a boss's or elite's spell.")
ns.RegisterLogTag(90, "[DANGER] [SAVED] [DEATH] [REZ]", "near death; a save (how low, who saved them and with what, or their own potion or shield); a death and its foe (\"fell to Twilight Reaver's Arcing Smash\" or \"fell to a blow from ...\" names the last blow when the game tells it, \"(a player)\" when the foe was another player); a resurrection.")
ns.RegisterLogTag(100, "[PET] [PET DEATH]", "pets shown as \"Name (Family)\": \"Snips (Crab)\" is a crab named Snips. Use the name, write the creature.")

local recentDeathTimes = {}
local lastWipeTime = 0
local lastBossKillName = ""
local lastBossKillTime = 0

-- Combat & Encounter Telemetry State
local activeBossName = nil
local activeBossPct = nil
local bossThresholdsHit = {}
local vitalsCooldowns = {}
local bossPullEngaged = {}
-- 0.7.1: when each boss pull began (how many pulls: run.bossTries)
local bossPullAt = {}
local brink = {} -- party member -> time they dropped under 10% HP
local brinkLow = {} -- party member -> the lowest health seen while on the brink
-- 1.1.0 (Page 2 ledger): party member -> { low, foe, by } while under
-- ns.NEAR_PCT health; kept as run.nearest once they recover, never
-- when they fall (the closest call is one who stood)
local near = {}
local helpCast = {} -- 0.8.0: party member -> { by, spell, at }: the last spell cast on them
local lastHP = {} -- party member -> last health percent seen above 0
local deadNow = {} -- party member -> true while dead (death lines for party1-4)
-- 0.8.0: one [DANGER] / [SAVED] line per person per fight; later dips in
-- the same fight fold into that line ("3 times this fight")
local dangerLine = {} -- party member -> { fight, handle, n, low }
local savedLine = {} -- party member -> fight id of their last [SAVED] line
local diedAt = {} -- party member -> GetTime() of their last [DEATH] line

-- This state follows the live run (ns.OnRun in Runs.lua)
ns.OnRun("start", function()
    recentDeathTimes = {}
    lastWipeTime = 0
    lastBossKillName = ""
    lastBossKillTime = 0
    activeBossName = nil
    activeBossPct = nil
    bossThresholdsHit = {}
    vitalsCooldowns = {}
    bossPullEngaged = {}
    brink, brinkLow, helpCast, near = {}, {}, {}, {}
    deadNow, dangerLine, savedLine, diedAt = {}, {}, {}, {}
end)
ns.OnRun("ended", function()
    activeBossName = nil
    activeBossPct = nil
    bossThresholdsHit = {}
    bossPullEngaged = {}
end)
ns.OnRun("restore", function()
    activeBossName, activeBossPct = nil, nil
    bossThresholdsHit, bossPullEngaged, vitalsCooldowns, brink = {}, {}, {}, {}
    brinkLow, helpCast, near = {}, {}, {}
    lastHP, deadNow = {}, {}
    dangerLine, savedLine, diedAt = {}, {}, {}
end)

function ns.GetActiveBossName()
    return activeBossName
end
-- how low the boss in the fight stood (percent) at the last look, or nil
function ns.GetActiveBossPct()
    return activeBossPct
end

-- 1.1.0: a kind of run may tell a boss that survived its own way (a raid
-- counts its tries and wipes by the encounter, not by who fell): fn(run,
-- bossName) returns true when it wrote the line and the default one is not
-- wanted.
local pullEndHooks = {}
function ns.OnBossPullEnd(fn)
    if type(fn) == "function" then pullEndHooks[#pullEndHooks + 1] = fn end
end

-- "3:12" for the boss lines (the story never says it in prose)
local function Clock(sec)
    sec = math.floor(sec or 0)
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

-- 0.8.0: numbers for the "Run facts:" header line (the AI decides what
-- matters): the longest boss fight, the closest call, deaths per person
local function NoteBossFight(run, boss, dur)
    if not run or not boss or not dur or dur <= 0 then return end
    if not run.longestBoss or dur > (run.longestBoss.dur or 0) then run.longestBoss = { name = boss, dur = dur } end
end
local function NoteCloseCall(run, who, pct, foe)
    if not run or not who or not pct or pct <= 0 then return end
    local c = run.closest
    if not c or pct < (c.pct or 101) then run.closest = { who = who, pct = pct, foe = foe } end
end

-- 1.1.0 (Page 2 ledger, "Closest call"): the lowest health anyone came
-- back from, under ns.NEAR_PCT (25%). run.closest keeps its own 10% line
-- for the prose and the book offer; this is a plain fact beside it:
-- run.nearest = { who, pct, foe, by }. Kept only once they recovered.
ns.NEAR_PCT = 25
local function NoteNearCall(run, who, n)
    if not run or not who or not n or not n.low or n.low <= 0 then return end
    local c = run.nearest
    if not c or n.low < (tonumber(c.pct) or 101) then
        run.nearest = { who = who, pct = n.low, foe = n.foe, by = n.by }
    end
end

-- 0.8.0: a spell a party member cast on someone (RunTrackers.lua), so a
-- save can name who pulled them back and with what
function ns.NoteHelpCast(target, by, spell)
    if target and by and spell then helpCast[target] = { by = by, spell = spell, at = GetTime() } end
end
local function SavedBy(who)
    local h = helpCast[who]
    if not h or (GetTime() - h.at) > 6 then return nil end
    helpCast[who] = nil
    if ns.RunFightSave and h.by ~= who then ns.RunFightSave(who) end
    if h.by == who then return "with their own " .. h.spell end
    if ns.RunPersonHint and who == ns.PlayerName() then ns.RunPersonHint(h.by, "save") end
    return "by " .. h.by .. "'s " .. h.spell
end
local function CurrentFoe()
    local foe = ns.FightCurrentFoe and ns.FightCurrentFoe()
    if (not foe or foe == "") and activeBossName then foe = activeBossName end
    return (foe and foe ~= "") and foe or nil
end

-- =========================================================
-- Aggro bookkeeping (fed by the combat poller in CombatEvents.lua)
-- =========================================================
function ns.RecordAdventureAggroSample(holderName)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or not holderName then return end
    activeRun.aggroHeld = activeRun.aggroHeld or {}
    activeRun.aggroHeld[holderName] = (activeRun.aggroHeld[holderName] or 0) + 1
    activeRun.aggroSamples = (activeRun.aggroSamples or 0) + 1
end

function ns.GetAggroShare(name)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or not name or not activeRun.aggroHeld then return 0, 0 end
    local total = activeRun.aggroSamples or 0
    if total <= 0 then return 0, 0 end
    local low = name:lower()
    local mine = 0
    for k, v in pairs(activeRun.aggroHeld) do
        local kLow = k:lower()
        if kLow == low or ns.SplitFullName(kLow) == low then mine = mine + v end
    end
    return mine / total, total
end

function ns.RecordAdventureAggroSwap(mobName, fromName, toName)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or not mobName or not fromName or not toName then return end
    ns.FightNoteAggro(mobName, fromName, toName)
    if not ns.LogOn("aggro") then return end
    PushTimeline(activeRun, PreciseStamp(), string.format("[AGGRO] %s turns from %s to %s", mobName, fromName, toName))
end

-- 0.4.0: no more [COMBAT START] / [COMBAT END] pairs. Each fight becomes one
-- [FIGHT] line (FightTracker.lua) when the whole group has left combat.
function ns.RecordAdventureCombatState(inCombat)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused then return end
    if inCombat then ns.FightBegin() end
end

-- The whole group has left combat, so the pull is over. A boss that is still
-- alive means a wipe, reset or evade: its HP milestones start fresh next pull.
function ns.EndAdventureBossPull()
    local activeRun = ns.GetActiveAdventure()
    if activeRun and activeBossName and bossPullEngaged[activeBossName] then
        -- 0.7.1: how long it held them off, and what happened in the fight
        local at = bossPullAt[activeBossName]
        local dur = at and math.floor(GetTime() - at + 0.5) or nil
        local detail = ns.FightDetail()
        ns.FightMarkBoss()
        NoteBossFight(activeRun, activeBossName, dur)
        for _, fn in ipairs(pullEndHooks) do
            local ok, done = pcall(fn, activeRun, activeBossName)
            if ok and done then
                activeBossName, activeBossPct, bossThresholdsHit, bossPullEngaged = nil, nil, {}, {}
                return
            end
        end
        local low = (activeBossPct and activeBossPct < 100 and activeBossPct > 0) and (" at " .. activeBossPct .. "%") or ""
        local tries = activeRun.bossTries and activeRun.bossTries[activeBossName] or 1
        PushTimeline(activeRun, PreciseStamp(), "[BOSS RESET] " .. activeBossName .. " survived the pull" .. low
            .. (dur and dur > 0 and (" after " .. Clock(dur)) or "") .. (tries > 1 and (", attempt " .. tries) or "")
            .. (detail ~= "" and (" - " .. detail) or ""))
    end
    activeBossName = nil
    activeBossPct = nil
    bossThresholdsHit = {}
    bossPullEngaged = {}
end

function ns.ResetAdventureBossMilestones(bossName)
    if bossName then
        bossThresholdsHit[bossName] = nil
        bossPullEngaged[bossName] = nil
    else
        bossThresholdsHit = {}
        bossPullEngaged = {}
    end
end

-- Boss look for the Story reader icons: skull (worldboss or level ??),
-- gold dragon (elite), silver dragon (rare). Read once per boss per run.
local function BossKind(cls, lvl)
    if cls == "worldboss" or (lvl and lvl < 0) then return "skull" end
    if cls == "rare" or cls == "rareelite" then return "rare" end
    if cls == "elite" then return "elite" end
    return "skull"
end

-- 0.6.4: also the boss's NPC id (from its GUID) and the encounter id,
-- so the Story Book can show the boss in its story scene
local function NpcIdOf(unit)
    local guid = UnitGUID and ns.SafeStr(UnitGUID(unit))
    local id = guid and guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    return tonumber(id)
end

-- 0.6.4: what each boss looks like, kept across runs
-- (RetoldDB.bossLooks[name] = { npc, display }), so older stories
-- can show a boss you meet again.
-- 0.6.8: also the fight's encounter ID, which the game never hides
function ns.RememberBossLooks(name, npc, display, encounter)
    if type(name) ~= "string" or name == "" or not (npc or display or encounter) or type(RetoldDB) ~= "table" then return end
    RetoldDB.bossLooks = RetoldDB.bossLooks or {}
    local e = RetoldDB.bossLooks[name] or {}
    e.npc, e.display, e.encounter = e.npc or npc, e.display or display, e.encounter or encounter
    RetoldDB.bossLooks[name] = e
end

-- A boss you target or point at: remembered when it is a boss of one of
-- your runs and its look is not known yet
local bossSeen = {}
function ns.LearnBossLooks(unit)
    if not unit or not UnitExists(unit) or ns.SafeBool(UnitIsPlayer(unit)) ~= false then return end
    local name = ns.SafeStr(UnitName(unit))
    if not name or bossSeen[name] or type(RetoldDB) ~= "table" then return end
    local looks = RetoldDB.bossLooks and RetoldDB.bossLooks[name]
    if looks and looks.display then bossSeen[name] = true return end
    if not (RetoldDB.knownBosses and RetoldDB.knownBosses[name]) then return end
    bossSeen[name] = true
    ns.RememberBossLooks(name, NpcIdOf(unit), ns.UnitDisplayId(unit))
end

local function RecordBossInfo(bossName, unit, encounterID)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or not bossName then return end
    activeRun.bossInfo = activeRun.bossInfo or {}
    local info = activeRun.bossInfo[bossName]
    if info and info.npc and (info.encounter or not encounterID) then return end
    if info and encounterID then info.encounter = info.encounter or encounterID end
    local units = unit and { unit } or { "boss1", "boss2", "boss3", "boss4", "boss5", "target", "focus" }
    for _, u in ipairs(units) do
        if UnitExists(u) and ns.SafeStr(UnitName(u)) == bossName then
            if not info then
                local cls = ns.SafeStr(UnitClassification(u)) or "normal"
                local lvl = ns.SafeNum(UnitLevel(u))
                info = { cls = cls, level = lvl or 0, kind = BossKind(cls, lvl) }
                activeRun.bossInfo[bossName] = info
            end
            info.npc = info.npc or NpcIdOf(u)
            -- 0.6.4: its look, so the story scene can show it later
            info.display = info.display or ns.UnitDisplayId(u)
            ns.RememberBossLooks(bossName, info.npc, info.display)
            break
        end
    end
    if not info and encounterID then
        activeRun.bossInfo[bossName] = { cls = "worldboss", level = 0, kind = "skull", encounter = encounterID }
    end
    if encounterID then ns.RememberBossLooks(bossName, nil, nil, encounterID) end
end


-- Last-ditch moves: health is hidden in dungeons, so these say "near death"
local SAVE_SPELLS = {
    ["lay on hands"] = true, ["divine shield"] = true, ["divine protection"] = true,
    ["blessing of protection"] = true, ["ice block"] = true, ["shield wall"] = true,
    ["last stand"] = true, ["feign death"] = true, ["vanish"] = true, ["evasion"] = true,
    ["frenzied regeneration"] = true, ["barkskin"] = true, ["deterrence"] = true,
}
local SAVE_WORDS = { "healing potion", "healthstone", "healing draught" }
function ns.IsSaveSpell(spell)
    local low = tostring(spell or ""):lower()
    if SAVE_SPELLS[low] then return true end
    for _, w in ipairs(SAVE_WORDS) do
        if low:find(w, 1, true) then return true end
    end
    return false
end

local saveAt = {}
function ns.RecordAdventureSave(who, spell)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or not who or not ns.LogOn("danger") then return end
    local now = GetTime()
    if (now - (saveAt[who] or -999)) < 20 then return end
    saveAt[who] = now
    ns.FightNoteSave(who, spell)
    local foe = CurrentFoe()
    PushTimeline(activeRun, PreciseStamp(), string.format("[SAVED] %s pulled back from the brink (%s)%s", who, spell,
        foe and (", fighting " .. foe) or ""))
end

function ns.RecordAdventureBossEngage(bossName, unit, encounterID)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or not bossName or bossName == "" then return end
    RecordBossInfo(bossName, unit, ns.SafeNum(encounterID))
    if not bossPullEngaged[bossName] then
        bossPullEngaged[bossName] = true
        bossPullAt[bossName] = GetTime()
        activeRun.bossTries = activeRun.bossTries or {}
        activeRun.bossTries[bossName] = (activeRun.bossTries[bossName] or 0) + 1
        activeBossPct = 100
        bossThresholdsHit[bossName] = {}
        PushTimeline(activeRun, PreciseStamp(), "[BOSS ENGAGED] " .. bossName)
        -- Remember confirmed bosses so later runs recognize them right away
        if RetoldDB then
            RetoldDB.knownBosses = RetoldDB.knownBosses or {}
            RetoldDB.knownBosses[bossName] = true
        end
    end
    activeBossName = bossName
end

function ns.RecordAdventureBossHP(bossName, pct)
    local activeRun = ns.GetActiveAdventure()
    local safePct = ns.SafeNum(pct)
    if not activeRun or activeRun.paused or not bossName or bossName == "" or not safePct then return end
    safePct = math.floor(safePct)
    activeBossName = bossName
    activeBossPct = safePct
    bossThresholdsHit[bossName] = bossThresholdsHit[bossName] or {}
    local hit = bossThresholdsHit[bossName]

    if safePct <= 50 and safePct > 20 and not hit[50] then
        hit[50] = true
        PushTimeline(activeRun, PreciseStamp(), string.format("[BOSS HP] %s at %d%% HP", bossName, safePct))
    elseif safePct <= 20 and safePct > 5 and not hit[20] then
        hit[20] = true
        PushTimeline(activeRun, PreciseStamp(), string.format("[BOSS HP] %s dropped to %d%% HP!", bossName, safePct))
    elseif safePct <= 5 and safePct > 0 and not hit[5] then
        hit[5] = true
        PushTimeline(activeRun, PreciseStamp(), string.format("[BOSS HP] %s critical at %d%% HP!", bossName, safePct))
    end
end

function ns.GetAdventureCombatTag()
    if not (UnitAffectingCombat and UnitAffectingCombat("player")) then
        return nil
    end
    if activeBossName and activeBossPct then
        return string.format("vs %s %d%% HP", activeBossName, activeBossPct)
    elseif activeBossName then
        return "vs " .. activeBossName
    elseif UnitExists("target") and ns.SafeBool(UnitCanAttack("player", "target")) and not ns.SafeBool(UnitIsDead("target")) then
        local tName = ns.SafeStr(UnitName("target"))
        local hp = ns.SafeNum(UnitHealth("target"))
        local hpMax = ns.SafeNum(UnitHealthMax("target"))
        if tName and hp and hpMax and hpMax > 0 then
            return string.format("vs %s %d%% HP", tName, math.floor((hp / hpMax) * 100))
        elseif tName then
            return "vs " .. tName
        end
    end
    return "In Combat"
end

-- Last health percent seen for a name (used for [DEATH] context)
function ns.GetLastHP(name)
    return name and lastHP[name] or nil
end

-- 0.8.0: the fight a line belongs to (a fight id, or a one-minute window
-- outside a tracked fight)
local function FightKey()
    local id = ns.FightId and ns.FightId()
    if id then return id end
    return "t" .. math.floor((GetTime() or 0) / 60)
end

-- A dip under 10%: the first in a fight is a line, the rest fold into it
local function NoteDanger(run, who, hpPct)
    local key = FightKey()
    local d = dangerLine[who]
    if d and d.fight == key then
        d.n, d.low = d.n + 1, math.min(d.low, hpPct)
        if d.handle then
            ns.UpdateAdventureLine(d.handle, string.format("[DANGER] %s dropped to %d%% HP (%d times this fight)", who, d.low, d.n))
        end
        return
    end
    local handle = PushTimeline(run, PreciseStamp(), string.format("[DANGER] %s dropped to %d%% HP!", who, hpPct))
    dangerLine[who] = { fight = key, handle = handle, n = 1, low = hpPct }
end

-- 0.8.0: a hunter's Feign Death is not a death (guarded: older clients)
local function Feigning(unit)
    return UnitIsFeignDeath and ns.SafeBool(UnitIsFeignDeath(unit)) == true
end

function ns.RecordAdventureUnitVitals(unit)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or not UnitExists(unit) or not ns.SafeBool(UnitIsPlayer(unit)) then return end
    local who = ns.GetUnitFullName(unit) or ns.SafeStr(ns.StripRealm(ns.SafeStr(UnitName(unit))))
    if not who or who == "" then return end
    if ns.RunMemberName then who = ns.RunMemberName(who) or who end -- one name per member
    -- (1.1.0: a stranger of a raid night is counted with the company, never named: Recording/RaidCapture.lua)
    if ns.UnitIsCompany and ns.UnitIsCompany(unit) then return end
    if Feigning(unit) then return end
    local rawDead = UnitIsDeadOrGhost(unit)
    if ns.IsSecret(rawDead) then return end -- hidden right now: change nothing
    local dead = rawDead and true or false
    if dead then
        brink[who], brinkLow[who], near[who] = nil, nil, nil -- not saved
        -- Party members' deaths (your own come from PLAYER_DEAD). One death
        -- is one line: never twice while they stay dead, nor within 20 s.
        local isMe = UnitIsUnit and ns.SafeBool(UnitIsUnit(unit, "player"))
        if unit ~= "player" and not isMe and not deadNow[who] and ns.SafeBool(UnitIsDead(unit)) then
            deadNow[who] = true
            local now = GetTime()
            if not diedAt[who] or (now - diedAt[who]) > 20 then
                diedAt[who] = now
                ns.RecordAdventureDeath(who, false)
            end
        end
        return
    end
    -- alive again only when the game shows health above 0
    local alivePct = ns.HealthPct(unit)
    if not alivePct or alivePct > 0 then deadNow[who] = nil end
    -- A recovery after the fight still counts as saved; new danger needs combat
    if not brink[who] and not near[who] and not (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player"))) then return end
    local now = GetTime()

    local hpPct = alivePct
    if hpPct and hpPct > 0 then lastHP[who] = hpPct end
    -- (1.1.0: the closest call of the ledger, under 25%; kept when they
    -- are back over 40%, with who helped them when the game said so)
    if hpPct and hpPct > 0 and hpPct < ns.NEAR_PCT then
        local n = near[who]
        if not n then n = {} near[who] = n end
        if not n.low or hpPct < n.low then n.low, n.foe = hpPct, CurrentFoe() or n.foe end
        local h = helpCast[who]
        if h and h.by ~= who and (now - (h.at or 0)) <= 6 then n.by = h.by end
    elseif hpPct and hpPct >= 40 and near[who] then
        local h = helpCast[who]
        if h and h.by ~= who and (now - (h.at or 0)) <= 6 then near[who].by = h.by end
        NoteNearCall(activeRun, who, near[who])
        near[who] = nil
    end
    if hpPct then
        local hpKey = who .. "_HP"
        if hpPct > 0 and hpPct <= 10 and not brink[who] and (not vitalsCooldowns[hpKey] or (now - vitalsCooldowns[hpKey]) > 20) then
            vitalsCooldowns[hpKey] = now
            brink[who] = now
            brinkLow[who] = hpPct
            NoteCloseCall(activeRun, who, hpPct, CurrentFoe())
            ns.FightNoteLow(who)
            if ns.LogOn("danger") then NoteDanger(activeRun, who, hpPct) end
        elseif brink[who] and hpPct > 0 and hpPct < (brinkLow[who] or 101) then
            brinkLow[who] = hpPct
            NoteCloseCall(activeRun, who, hpPct, CurrentFoe())
        elseif brink[who] and hpPct >= 40 then
            -- Back from the brink: someone healed, shielded or pulled them out.
            -- 0.8.0: who did it, how low they got and what they fought; one
            -- [SAVED] line per person per fight (tanks and healers dip often)
            local low = brinkLow[who]
            brink[who], brinkLow[who] = nil, nil
            local by, foe = SavedBy(who), CurrentFoe()
            if by then ns.FightNoteSave(who, (by:gsub("^by ", ""):gsub("^with their own ", ""))) end
            local key = FightKey()
            if ns.LogOn("danger") and savedLine[who] ~= key then
                savedLine[who] = key
                PushTimeline(activeRun, PreciseStamp(), string.format("[SAVED] %s pulled back from %s%s%s", who,
                    low and (low .. "% HP") or "the brink", by and (" " .. by) or "", foe and (", fighting " .. foe) or ""))
            end
        end
    end

    local pType = UnitPowerType and ns.SafeNum(UnitPowerType(unit))
    if pType == 0 then
        local mp = ns.SafeNum(UnitPower(unit, 0))
        local mpMax = ns.SafeNum(UnitPowerMax(unit, 0))
        if mp and mpMax and mpMax > 0 then
            local mpPct = math.floor((mp / mpMax) * 100)
            local mpKey = who .. "_MP"
            if mpPct <= 8 and (not vitalsCooldowns[mpKey] or (now - vitalsCooldowns[mpKey]) > 45) then
                vitalsCooldowns[mpKey] = now
                if ns.LogOn("danger") then
                    PushTimeline(activeRun, PreciseStamp(), string.format("[LOW MANA] %s at %d%% mana!", who, mpPct))
                end
            end
        end
    end
end

-- The [DEATH] line. With the game's death recap (fell = { foe, blow } or
-- { env }, your own deaths only):
--   "Maren fell to Twilight Reaver's Arcing Smash (last seen at 12% HP)"
--   "Maren fell to a blow from Twilight Reaver (last seen at 12% HP)"
--   "Maren died (a long fall)"
-- (1.4) a foe that was another player adds "a player" to the brackets:
--   "Maren fell to a blow from Grizzek Varn (a player, last seen at 12% HP)"
-- Without it, as before: "Maren died (fighting Twilight Reaver, last
-- seen at 12% HP)". NarratorRead.lua reads all of them: in the first
-- form the foe is what stands before the last "'s ", so a blow with one
-- in its own name goes into the brackets of the second form.
local function DeathText(who, fell, foe, hp)
    local seen = hp and string.format("last seen at %d%% HP", hp) or nil
    local function Tail(...)
        local parts = {}
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            if v and v ~= "" then parts[#parts + 1] = v end
        end
        return #parts > 0 and (" (" .. table.concat(parts, ", ") .. ")") or ""
    end
    local fought = foe and foe ~= "" and ("fighting " .. foe) or nil
    if fell and fell.env then return "[DEATH] " .. who .. " died" .. Tail(fell.env) end
    if fell and fell.foe then
        local blow, by = fell.blow, fell.foe:gsub("[%(%)]", "")
        local player = fell.player and "a player" or nil
        if blow and not blow:find("'s ", 1, true) and not blow:find("[%(%),]") then
            return "[DEATH] " .. who .. " fell to " .. by .. "'s " .. blow .. Tail(player, seen)
        end
        return "[DEATH] " .. who .. " fell to a blow from " .. by .. Tail(player, blow and blow:gsub("[%(%),]", ""), seen)
    end
    if fell and fell.blow then
        return "[DEATH] " .. who .. " died" .. Tail(fought, "struck by " .. fell.blow:gsub("[%(%),]", ""), seen)
    end
    return "[DEATH] " .. who .. " died" .. Tail(fought, seen)
end

-- 1.1.0: one name per member: a first name alone the game gave becomes the
-- run's full name for it (Features/People/Roster.lua), so a fall is never
-- counted under two names
local function MemberName(name)
    local who = ns.ResolveCanonicalPlayerName(ns.StripRealm(name)) or name
    if who and ns.RunMemberName then who = ns.RunMemberName(who) or who end
    return who
end

-- 1.4: the recap's part of a death signal (DeathBlow.lua) as the line
-- reads it: { foe, blow } or { env }, or nil when the recap said nothing
local function Fell(info)
    if type(info) ~= "table" then return nil end
    if info.env then return { env = info.env } end
    local foe = info.foeFrom == "recap" and info.foe or nil
    if foe or info.blow then return { foe = foe, blow = info.blow, player = foe and info.isPlayer == true or nil } end
    return nil
end

-- your death whose recap is late: the line to mend when it comes
local lateDeath

local fellWhere, fellAt
-- `death`: the playerDeath signal's info, for your own death
function ns.RecordAdventureDeath(unitName, isSelf, killerInfo, death)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused then return end
    local who = MemberName(unitName) or "Unknown"
    if not isSelf and ns.NameIsCompany and ns.NameIsCompany(who) then return end
    -- 1.1.0: a friend's fall far from you is an "apart" fact (Recording/RunApart.lua);
    -- it is not a death of the party's
    if not isSelf and ns.MemberApart and ns.MemberApart(who, activeRun) then return end
    activeRun.deaths = (activeRun.deaths or 0) + 1
    -- 1.1.0: where you fell; once you are a ghost the game's "where" is the graveyard
    if isSelf then fellWhere, fellAt = ns.GetCurrentWhere(), GetTime() end
    activeRun.deathsBy = activeRun.deathsBy or {}
    activeRun.deathsBy[who] = (activeRun.deathsBy[who] or 0) + 1
    -- Context without the combat log: what the fight was against and the
    -- last health seen before the death
    local foe = killerInfo
    if (not foe or foe == "") then foe = ns.FightCurrentFoe() end
    if (not foe or foe == "") and activeBossName then foe = activeBossName end
    local hp = lastHP[who] or lastHP[unitName or ""]
    if not hp and isSelf then hp = lastHP[ns.GetUnitFullName("player") or ""] end
    lastHP[who] = nil
    ns.FightNoteDeath(who, isSelf)
    -- 0.8.1: your own death names the foe and the blow when the game's
    -- death recap gives them (now, or a moment after the death: then the
    -- playerDeathBlow signal mends the line, ns.MendAdventureDeath)
    local fell = isSelf and Fell(death) or nil
    local handle = PushTimeline(activeRun, PreciseStamp(), DeathText(who, fell, foe, hp))
    lateDeath = nil
    if isSelf and not fell and type(death) == "table" and death.pending then
        lateDeath = { run = activeRun, handle = handle, who = who, foe = foe, hp = hp }
    end

    local now = GetTime()
    table.insert(recentDeathTimes, now)
    while #recentDeathTimes > 0 and (now - recentDeathTimes[1]) > 45 do
        table.remove(recentDeathTimes, 1)
    end

    local allDead = ns.SafeBool(UnitIsDeadOrGhost("player"))
    for i = 1, 4 do
        local u = "party" .. i
        if UnitExists(u) and not ns.SafeBool(UnitIsDeadOrGhost(u)) then
            allDead = false
            break
        end
    end

    -- (1.1.0: a raid's wipe is the encounter's end, not three falls: Recording/RaidCapture.lua)
    if not activeRun.isRaid and (now - lastWipeTime) > 60 and (#recentDeathTimes >= 3 or (allDead and GetNumGroupMembers and GetNumGroupMembers() > 1)) then
        lastWipeTime = now
        recentDeathTimes = {}
        activeRun.wipes = (activeRun.wipes or 0) + 1
        -- 0.8.0: how low the boss got and how long the pull lasted
        local wipeBoss = ""
        if activeBossName then
            local at = bossPullAt[activeBossName]
            local dur = at and math.floor(GetTime() - at + 0.5) or nil
            wipeBoss = " on " .. activeBossName
                .. ((activeBossPct and activeBossPct < 100 and activeBossPct > 0) and (" at " .. activeBossPct .. "%") or "")
                .. ((dur and dur > 0) and (" after " .. Clock(dur)) or "")
        elseif foe and foe ~= "" then
            -- 0.8.1: no boss, so the pack that did it
            wipeBoss = " fighting " .. foe
        end
        local where = ns.GetCurrentWhere()
        if fellWhere and fellAt and (now - fellAt) <= 600 and ns.SafeBool(UnitIsDeadOrGhost("player")) then where = fellWhere end
        PushTimeline(activeRun, PreciseStamp(), string.format("[WIPE #%d] Party wiped%s in %s", activeRun.wipes, wipeBoss, where))
        if activeBossName then
            bossThresholdsHit[activeBossName] = {}
        end
    end
end

-- The late recap of your last death (the playerDeathBlow signal): the
-- same [DEATH] line, now naming the blow; nothing when the recap stayed silent
function ns.MendAdventureDeath(info)
    local d = lateDeath
    lateDeath = nil
    local late = d and Fell(info)
    if late and d.handle then ns.UpdateTimeline(d.run, d.handle, DeathText(d.who, late, d.foe, d.hp)) end
end

function ns.RecordAdventureRez(casterName, targetName)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or not targetName then return end
    local who = MemberName(targetName) or targetName
    local by = casterName and MemberName(casterName) or nil
    -- (someone who raised you is close to you: a raid names them, Recording/RaidCapture.lua)
    if by and by ~= "" and ns.RunPersonHint and who == ns.PlayerName() then ns.RunPersonHint(by, "rez") end
    if by and by ~= "" then
        PushTimeline(activeRun, PreciseStamp(), string.format("[REZ] %s resurrected %s", by, who))
    else
        PushTimeline(activeRun, PreciseStamp(), string.format("[REZ] %s was resurrected", who))
    end
end

function ns.RecordAdventureBossKill(bossName)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or not bossName or bossName == "" then return end
    local now = GetTime()
    if bossName:lower() == lastBossKillName:lower() and (now - lastBossKillTime) < 30 then
        return
    end
    lastBossKillName = bossName
    lastBossKillTime = now
    if activeBossName and activeBossName:lower() == bossName:lower() then
        activeBossName = nil
        activeBossPct = nil
    end
    bossThresholdsHit[bossName] = nil
    bossPullEngaged[bossName] = nil
    if RetoldDB then
        RetoldDB.knownBosses = RetoldDB.knownBosses or {}
        RetoldDB.knownBosses[bossName] = true
    end

    activeRun.bossKills = activeRun.bossKills or {}
    table.insert(activeRun.bossKills, bossName)
    -- 0.7.1: one rich line: how long, who fell, saves, cries, CC, moves
    local at = bossPullAt[bossName]
    bossPullAt[bossName] = nil
    local dur = at and math.floor(GetTime() - at + 0.5) or nil
    local bits = {}
    local detail = ns.FightDetail()
    if detail ~= "" then table.insert(bits, detail) end
    local tries = activeRun.bossTries and activeRun.bossTries[bossName] or 1
    ns.FightMarkBoss()
    NoteBossFight(activeRun, bossName, dur)
    -- 0.8.0: "[BOSS KILL] Arugal after 3:12, attempt 2 - Thal fell - ..."
    local text = "[BOSS KILL] " .. bossName
        .. (dur and dur > 0 and (" after " .. Clock(dur)) or "")
        .. (tries > 1 and (((dur and dur > 0) and ", " or " ") .. "attempt " .. tries) or "")
        .. (#bits > 0 and (" - " .. table.concat(bits, " - ")) or "")
    -- 1.0: who finished it, last (Features/Fights/LastBlow.lua)
    local finish = ns.LastBlowTail and ns.LastBlowTail(bossName) or nil
    local handle = PushTimeline(activeRun, PreciseStamp(), text .. (finish and (" - " .. finish) or ""))
    if not finish and ns.LastBlowWritten then ns.LastBlowWritten(activeRun, handle, text, bossName) end
    ns.NoteBossLootSource(bossName)
    return true
end

-- 0.8.0: the "Run facts:" header line of the Full Log, numbers only
ns.RegisterLogHeader(20, function(adv)
    local bits = {}
    local lb = type(adv.longestBoss) == "table" and adv.longestBoss
    if lb and lb.name then table.insert(bits, "longest boss fight " .. lb.name .. " (" .. Clock(lb.dur) .. ")") end
    local c = type(adv.closest) == "table" and adv.closest
    if c and c.who and ns.LogOn("danger") then
        table.insert(bits, "closest call " .. c.who .. " at " .. tostring(c.pct) .. "% HP" .. (c.foe and (" vs " .. c.foe) or ""))
    end
    local d = {}
    -- (runs recorded before 1.1.0 may hold one person under two names: read as one)
    local deathsBy = type(adv.deathsBy) == "table" and adv.deathsBy or {}
    if ns.FoldNameCounts then deathsBy = ns.FoldNameCounts(deathsBy, adv) end
    for who, n in pairs(deathsBy) do table.insert(d, { who = who, n = n }) end
    table.sort(d, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.who < b.who end)
    if #d > 0 then
        local t = {}
        for _, x in ipairs(d) do t[#t + 1] = x.who .. " " .. x.n end
        table.insert(bits, "deaths: " .. table.concat(t, ", "))
    end
    if adv.kind ~= "world" and (adv.wipes or 0) > 0 then table.insert(bits, "wipes: " .. adv.wipes) end
    if #bits == 0 then return nil end
    return { "Run facts: " .. table.concat(bits, " | ") }
end)
