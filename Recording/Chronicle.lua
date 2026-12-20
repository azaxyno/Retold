local ADDON_NAME, ns = ...

-- =========================================================
-- Chronicle (0.4.0): the story-level lines of a run, for every run type
-- (open world, dungeon, raid). Never uses the combat log. This file holds
-- the shared state and helpers, and the travel lines:
--  * [LEVEL]      level ups      * [PLACE]   subzone changes
--  * [MILESTONE]  new spells, pets, mounts, achievements, reputation
-- The other kinds live with their feature (0.8.0):
--  * [FIGHT] [FIGHTS] [KILL]      Features/Fights/FightTracker.lua
--  * [QUEST] [QUEST TEXT] [NPC]   Features/Quests/Quests.lua
--  * loot sources                 Features/Loot/LootSource.lua
-- Each kind belongs to a Full Log group with a switch in Options >
-- Recording (ns.LogOn).
-- =========================================================

local C = {
    fight = nil,          -- the fight in progress
    killSeen = {},        -- unit key -> true once counted
    enemySeen = {},       -- unit key -> enemy info while the fight lasts
    ctx = {},             -- loot context: merchant, mail, trade, loot window ...
    lastSub = nil, subAt = {},
    lastZone = nil,
    quest = {},           -- pending quest text from the quest window
    questDone = {},       -- title -> time logged
    npcAt = {}, npcSaid = {},
    petName = nil, tameAt = 0,
    streak = nil,         -- 0.5.0: the trash streak being folded into one line
    subPending = nil,     -- the subzone waiting to settle
    objDone = {}, objSeeded = false, objPending = false,
}

local function Run()
    local run = ns.GetActiveAdventure()
    if not run or run.paused then return nil end
    return run
end

local function Line(cat, text)
    if cat and not ns.LogOn(cat) then return end
    return ns.RecordAdventureLine(text)
end

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

local function Clock(t)
    return (date and t) and date("%H:%M", t) or "?"
end

local function Me()
    local n = ns.StripRealm(UnitName("player")) or "You"
    return (ns.ResolveCanonicalPlayerName(n)) or n
end

local function InInstance()
    local _, inside = ns.InstanceKind()
    return inside
end

local function Trim(s, max)
    s = tostring(s or ""):gsub("[\r\n]+", " "):gsub("%s%s+", " ")
    s = s:match("^%s*(.-)%s*$")
    if max and #s > max then
        local cut = s:sub(1, max)
        -- end on a sentence or a word
        local dot = cut:match("^(.*[%.!%?])%s")
        s = (dot and #dot > max * 0.5) and dot or (cut:match("^(.*)%s") or cut) .. "..."
    end
    return s
end
C.Trim = Trim

local function Pattern(globalName)
    local fmt = _G[globalName]
    return type(fmt) == "string" and ns.FormatToPattern(fmt) or nil
end

local function Times(n)
    if n == 1 then return "once" elseif n == 2 then return "twice" end
    return n .. " times"
end

-- The feature files share this state and these helpers
C.Run, C.Line, C.Later, C.Clock, C.Me, C.InInstance, C.Pattern, C.Times = Run, Line, Later, Clock, Me, InInstance, Pattern, Times
ns.ChronicleState = C

-- The Full Log lines this file's feature writes: their groups (one switch
-- each in Options > Recording) and their tags (explained to the story AI)
ns.RegisterLogGroup(40, { key = "travel", label = "Travel and progress", cats = { "levels", "places", "milestones" },
    tip = "Level ups, new places, and milestones: new spells, pets, mounts, achievements and reputation." })
ns.RegisterLogTag(110, "[MILESTONE]", "a new spell (learned from a trainer), pet, mount, achievement or reputation standing.")
ns.RegisterLogTag(150, "[LEVEL]", "someone grew stronger (\"Name reached level N\", the player's or a friend's): tell it as a moment with a level mark, never the number (see GROWING STRONGER).")
ns.RegisterLogTag(160, "[PLACE]", "a new place reached.")

-- =========================================================
-- Places, levels, milestones
-- =========================================================
-- 0.8.0: a place line says the time of day when it changed since the
-- last one (" at dusk"); the run's start is in the Full Log header
local function WhenText()
    local run = Run()
    local part = ns.DayPart and ns.DayPart()
    if not run or not part or part == run.dayPartLast then return "" end
    run.dayPartLast = part
    return part == "day" and ", by day" or (" at " .. part)
end

local function OnZone(newArea)
    if not Run() then return end
    local zone = ns.SafeStr(GetRealZoneText()) or ns.SafeStr(GetZoneText())
    local sub = ns.SafeStr(GetSubZoneText())
    local now = GetTime()
    if newArea and zone and zone ~= C.lastZone then
        local first = C.lastZone == nil
        C.lastZone = zone
        C.lastSub = sub
        if not first then
            ns.NoteRunPlace(zone)
            Line("places", "[PLACE] Travelled to " .. zone .. WhenText())
        end
        return
    end
    if sub and sub ~= "" and sub ~= zone and sub ~= C.lastSub then
        C.lastSub = sub
        -- 0.5.0: a subzone must hold for 20s (no Lake <-> Highlands ping-pong)
        -- and is logged again at most every 10 minutes
        local token = {}
        C.subPending = token
        Later(20, function()
            if C.subPending ~= token then return end
            C.subPending = nil
            if not Run() or ns.SafeStr(GetSubZoneText()) ~= sub then return end
            local t = GetTime()
            if (t - (C.subAt[sub] or -9999)) < 600 then return end
            C.subAt[sub] = t
            ns.NoteRunPlace(sub)
            Line("places", string.format("[PLACE] Entered %s (%s)%s", sub, zone or "?", WhenText()))
        end)
    elseif sub == "" or sub == zone then
        C.lastSub = sub
    end
end

local SYSTEM_MILESTONES = {
    { g = "ERR_LEARN_SPELL_S",     fmt = "%s learned a new spell: %s" },
    { g = "ERR_LEARN_ABILITY_S",   fmt = "%s learned a new ability: %s" },
    { g = "ERR_LEARN_RECIPE_S",    fmt = "%s learned a new recipe: %s" },
    { g = "FACTION_STANDING_CHANGED", fmt = "%s is now %s with %s" },
}

local function OnSystem(msg)
    if not Run() or not ns.LogOn("milestones") then return end
    for _, m in ipairs(SYSTEM_MILESTONES) do
        local pat = Pattern(m.g)
        if pat then
            local a, b = msg:match(pat)
            if a or msg:match(pat) then
                if m.g == "FACTION_STANDING_CHANGED" then
                    Line(nil, "[MILESTONE] " .. string.format(m.fmt, Me(), a or "?", b or "?"))
                else
                    Line(nil, "[MILESTONE] " .. string.format(m.fmt, Me(), a or ""))
                end
                return
            end
        end
    end
end

local function OnPetChange()
    local name = UnitExists("pet") and ns.SafeStr(UnitName("pet")) or nil
    local now = GetTime()
    if name and (now - C.tameAt) < 20 and name ~= C.petName then
        C.tameAt = 0
        -- (1.4) told with or without a recording: { name, species, at }
        local species = ns.GetPetSpecies and ns.GetPetSpecies("pet") or nil
        ns.Notify("petTamed", { name = name, species = species, at = time and time() or nil })
        if Run() then
            Line("milestones", string.format("[MILESTONE] %s tamed a new pet: %s", Me(), ns.FormatPet(name, species)))
        end
    end
    C.petName = name or C.petName
end

local function OnPetName()
    if not Run() then return end
    local name = UnitExists("pet") and ns.SafeStr(UnitName("pet")) or nil
    if name and C.petName and name ~= C.petName and name ~= (UNKNOWNOBJECT or "Unknown") then
        Line("milestones", string.format("[MILESTONE] %s renamed a pet: %s is now %s", Me(), C.petName, name))
    end
    C.petName = name or C.petName
end

local GATHER_SPELLS = { ["Mining"] = "Mining", ["Herb Gathering"] = "Herbalism", ["Skinning"] = "Skinning",
    ["Fishing"] = "Fishing", ["Disenchant"] = "Disenchanting", ["Pick Lock"] = "lockpicking",
    ["Opening"] = "opened", ["Pick Pocket"] = "pickpocketed" }

local function OnPlayerSpell(spellName)
    if not spellName then return end
    local now = GetTime()
    if GATHER_SPELLS[spellName] then
        C.ctx.gather, C.ctx.gatherAt = GATHER_SPELLS[spellName], now
    elseif spellName == "Tame Beast" then
        C.tameAt = now
    elseif spellName == "Dismiss Pet" and C.petName and Run() then
        Line("milestones", string.format("[MILESTONE] %s dismissed %s", Me(), C.petName))
    elseif spellName == "Abandon Pet" and C.petName and Run() then
        Line("milestones", string.format("[MILESTONE] %s released %s into the wild", Me(), C.petName))
        C.petName = nil
    end
end

local function OnAchievement(id)
    if not Run() or not GetAchievementInfo then return end
    local ok, _, name = pcall(GetAchievementInfo, id)
    name = ok and ns.SafeStr(name) or nil
    if name then Line("milestones", string.format("[MILESTONE] %s earned the achievement %s", Me(), name)) end
end

local function OnNewMount(mountID)
    local name
    if C_MountJournal and C_MountJournal.GetMountInfoByID then
        local ok, n = pcall(C_MountJournal.GetMountInfoByID, mountID)
        name = ok and ns.SafeStr(n) or nil
    end
    -- (1.4) told with or without a recording: { name, mountId, at }
    ns.Notify("newMount", { name = name, mountId = ns.SafeNum(mountID), at = time and time() or nil })
    if not Run() then return end
    Line("milestones", string.format("[MILESTONE] %s gained a new mount%s", Me(), name and (": " .. name) or ""))
end

local function OnNewPet(petID)
    if not Run() then return end
    local name
    if C_PetJournal and C_PetJournal.GetPetInfoByPetID then
        local ok, _, custom, _, _, _, _, _, species = pcall(C_PetJournal.GetPetInfoByPetID, petID)
        if ok then name = ns.FormatPet(ns.SafeStr(custom) or ns.SafeStr(species), ns.SafeStr(species)) end
    end
    Line("milestones", string.format("[MILESTONE] %s gained a new pet%s", Me(), name and (": " .. name) or ""))
end

-- =========================================================
-- Events
-- =========================================================
ns.On({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }, function() OnZone(false) end)
ns.On("ZONE_CHANGED_NEW_AREA", function() OnZone(true) end)
ns.On("PLAYER_ENTERING_WORLD", function()
    C.lastZone = ns.SafeStr(GetRealZoneText())
    C.lastSub = ns.SafeStr(GetSubZoneText())
    C.petName = UnitExists("pet") and ns.SafeStr(UnitName("pet")) or nil
end)
ns.On("PLAYER_LEVEL_UP", function(_, level)
    local lvl = ns.SafeNum(level)
    local run = Run()
    if lvl and run then
        run.levelEnd = lvl
        if not run.levelStart then run.levelStart = lvl - 1 end
        Line("levels", string.format("[LEVEL] %s reached level %d", Me(), lvl))
    end
end)
ns.On("CHAT_MSG_SYSTEM", function(_, text)
    local msg = ns.SafeStr(text)
    if msg then OnSystem(msg) end
end)
ns.On("ACHIEVEMENT_EARNED", function(_, id) OnAchievement(id) end)
ns.On("NEW_MOUNT_ADDED", function(_, id) OnNewMount(id) end)
ns.On("NEW_PET_ADDED", function(_, id) OnNewPet(id) end)
ns.On("UNIT_PET", function(_, unit) if unit == "player" then OnPetChange() end end)
ns.On("UNIT_NAME_UPDATE", function(_, unit) if unit == "pet" then OnPetName() end end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
    if unit == "player" then
        OnPlayerSpell(ns.SpellName(ns.SafeNum(spellID)))
    end
end)

-- A new run starts with a clean chronicle (each feature clears its own
-- part the same way)
function ns.ResetChronicle()
    C.subAt = {}
    C.subPending = nil
    C.lastZone = ns.SafeStr(GetRealZoneText())
    C.lastSub = ns.SafeStr(GetSubZoneText())
    -- the place a run starts in is already known: no [PLACE] for a quick return
    if C.lastSub and C.lastSub ~= "" then C.subAt[C.lastSub] = GetTime() end
end
ns.OnRun("started", function(run)
    ns.ResetChronicle()
    -- 0.8.0: the time of day the run began in, for the Full Log header
    local part = ns.DayPart and ns.DayPart()
    if run and part then run.dayPart, run.dayPartLast = part, part end
end)
