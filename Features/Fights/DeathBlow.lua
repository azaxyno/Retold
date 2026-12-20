local ADDON_NAME, ns = ...

-- =========================================================
-- What you fell to (0.8.1): the foe and the blow of your own death,
-- from the game's death recap (the list behind its Recap button). The
-- combat log is closed to addons here, so this is the one place that
-- names the last blow. Nothing is kept but the two names, in the
-- [DEATH] line of the run (FightRecord.lua writes it).
--   ns.DeathBlow() -> { foe = "Twilight Reaver", blow = "Arcing Smash" },
--                     { env = "a long fall" }, or nil when the game
--                     gives no recap (or only the one of an older death)
--
-- 1.4: this file is the one owner of the recap and of your own death.
-- At PLAYER_DEAD it sends ns.Notify("playerDeath", info), with or
-- without a recording, and when the recap is late a second
-- ns.Notify("playerDeathBlow", info) about a second after. The fields
-- are written in Dev/SOLO_VOLUMES_M1_SPEC.md ("The signals"). A
-- recording writes its [DEATH] line from them (CombatEvents.lua).
-- ns.FoeFacts / ns.FoeUnitByName read a foe in sight (KillWatch.lua
-- uses them too).
-- =========================================================
local ENV = { FALLING = "a long fall", DROWNING = "deep water", FATIGUE = "exhaustion",
    FIRE = "fire", LAVA = "lava", SLIME = "slime" }
-- (1.4) the death line's word for each cause: the book reads it back (Stories/NarratorRead.lua)
ns.DEATH_ENV = ENV

local lastUsed -- the recap already told: its time, or its foe and blow

local function Num(v) return ns.SafeNum(v) end
local function Str(v)
    local s = ns.SafeStr(v)
    return s and s ~= "" and s or nil
end

local function Seen(value) if ns.SelfCheckSeen then ns.SelfCheckSeen("death recap", value) end end

-- The killing blow among the recap's events: the one that went past
-- zero, else the latest
local function LastBlow(events)
    local best, bestAt
    for _, e in ipairs(events) do
        if type(e) == "table" then
            local over, at = Num(e.overkill), Num(e.timestamp)
            if over and over > 0 then return e end
            if not best or (at and (not bestAt or at > bestAt)) then best, bestAt = e, at end
        end
    end
    return best
end

-- The newest recap: what it names, and a mark to know it by
local function Latest()
    if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then
        Seen("the game has no death recap")
        return nil
    end
    local ok, events = pcall(C_DeathRecap.GetRecapEvents)
    if not ok then
        Seen("the recap cannot be read: " .. tostring(events))
        return nil
    end
    if type(events) ~= "table" or #events == 0 then return nil end
    local e = LastBlow(events)
    if not e then return nil end
    local kind = Str(e.event) or ""
    local out = {}
    if kind:find("ENVIRONMENTAL", 1, true) then
        local cause = (Str(e.environmentalType) or ""):upper()
        out.env = ENV[cause]
        if out.env then out.cause = cause end
    else
        out.foe = Str(e.sourceName)
        if not kind:find("^SWING") then
            out.blow = Str(e.spellName) or (Num(e.spellId) and ns.SpellName and Str(ns.SpellName(Num(e.spellId)))) or nil
        end
    end
    local mark = Num(e.timestamp)
        or ((out.env or "") .. "|" .. (out.foe or "") .. "|" .. (out.blow or "") .. "|" .. tostring(Num(e.amount)))
    if not (out.env or out.foe or out.blow) then
        Seen("a recap with hidden names")
        return nil, mark
    end
    return out, mark
end

-- (one caller: the death signal below)
function ns.DeathBlow()
    local out, mark = Latest()
    -- a recap is told once: the same one again is an older death's
    if not out or mark == lastUsed then return nil end
    lastUsed = mark
    Seen("the recap names the blow")
    return out
end

-- back on your feet (or a ghost): that death's recap is told or too
-- late, whether a run was recording or not
ns.On({ "PLAYER_ALIVE", "PLAYER_UNGHOST" }, function()
    local _, mark = Latest()
    if mark then lastUsed = mark end
end)

-- =========================================================
-- A foe in sight (1.4): the units a name may stand on, and what one of
-- them tells. Every value through the safe readers; nil when unreadable.
-- =========================================================
local SIGHT = { "target", "focus", "mouseover", "pettarget" }
local MAX_PLATES = 40

local function Exists(u) return UnitExists and ns.SafeBool(UnitExists(u)) == true end

-- The id of a creature from its GUID ("Creature-0-1-48-1-4810-1" -> 4810)
local function CreatureId(u)
    local guid = UnitGUID and ns.SafeStr(UnitGUID(u))
    if not guid then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
    return nil
end

-- The facts of the unit `u`, written into `t` (a new table when nil)
function ns.FoeFacts(u, t)
    t = t or {}
    if not (u and Exists(u)) then return t end
    t.isPlayer = UnitIsPlayer and ns.SafeBool(UnitIsPlayer(u)) == true or false
    if not t.isPlayer then t.creatureId = CreatureId(u) end
    local lv = UnitLevel and ns.SafeNum(UnitLevel(u))
    t.foeLv = (lv and lv ~= 0) and lv or nil
    t.kind = UnitClassification and Str(UnitClassification(u)) or nil
    t.foeType = UnitCreatureType and Str(UnitCreatureType(u)) or nil
    return t
end

-- Each unit in sight once: target, focus, mouseover, pet's target, nameplates
local function EachInSight(fn)
    for _, u in ipairs(SIGHT) do
        if Exists(u) and fn(u) then return u end
    end
    for i = 1, MAX_PLATES do
        local u = "nameplate" .. i
        if Exists(u) and fn(u) then return u end
    end
    return nil
end
ns.EachFoeInSight = EachInSight

-- A unit in sight that bears `name` (and is not you), or nil
function ns.FoeUnitByName(name)
    if type(name) ~= "string" or name == "" then return nil end
    local want = name:lower()
    return EachInSight(function(u)
        if UnitIsUnit and ns.SafeBool(UnitIsUnit(u, "player")) then return false end
        local n = Str(UnitName(u))
        return n ~= nil and n:lower() == want
    end)
end

local function Hostile(u)
    if UnitCanAttack and ns.SafeBool(UnitCanAttack("player", u)) then return true end
    local r = UnitReaction and ns.SafeNum(UnitReaction(u, "player"))
    return r ~= nil and r <= 3
end
ns.FoeHostile = Hostile

-- =========================================================
-- Your own death (1.4): playerDeath now, playerDeathBlow a moment after
-- =========================================================
local lastHp, lastHpAt         -- your last health percent above zero, and when
local lastDeathAt              -- GetTime() of the last death told (one per death)
local HP_FRESH = 30            -- s: a health reading older than this is not "last seen"
local DUP_WINDOW = 3           -- s: a second PLAYER_DEAD this close is the same death
local LATE = 1                 -- s: how long the recap may take

ns.On("UNIT_HEALTH", function(_, unit)
    if unit ~= "player" then return end
    local pct = ns.HealthPct and ns.HealthPct("player")
    if pct and pct > 0 then lastHp, lastHpAt = pct, GetTime() end
end)

local function Pin()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local okM, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = okM and ns.SafeNum(map) or nil
    if not map or map <= 0 then return nil end
    local okP, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    local x, y
    if okP and type(pos) == "table" then
        if pos.GetXY then
            local okXY, px, py = pcall(pos.GetXY, pos)
            if okXY then x, y = ns.SafeNum(px), ns.SafeNum(py) end
        else
            x, y = ns.SafeNum(pos.x), ns.SafeNum(pos.y)
        end
    end
    if x and y and x == 0 and y == 0 then x, y = nil, nil end
    return map, x, y
end

-- The recap's facts on `info`: the foe and blow, or the world's cause
local function TakeRecap(info, fell)
    if not fell then return end
    if fell.env then
        info.env, info.cause = fell.env, fell.cause
        info.foe, info.foeFrom = nil, nil
        return
    end
    if fell.foe then info.foe, info.foeFrom = fell.foe, "recap" end
    info.blow = fell.blow
end

-- The facts of the foe on `info`, from a unit in sight bearing its name
local function TakeFoeUnit(info)
    for _, k in ipairs({ "isPlayer", "creatureId", "foeLv", "kind", "foeType" }) do info[k] = nil end
    local u = info.foe and ns.FoeUnitByName(info.foe)
    if u then ns.FoeFacts(u, info) end
end

local FIELDS = { "foe", "foeFrom", "blow", "cause", "isPlayer", "creatureId", "foeLv", "kind", "foeType", "hp", "mapId", "x", "y", "zone", "sub", "instType" }
local function Fields(info)
    local have = {}
    for _, k in ipairs(FIELDS) do if info[k] ~= nil then have[#have + 1] = k end end
    return table.concat(have, ",")
end

local function Copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

local function Feigned()
    return UnitIsFeignDeath and ns.SafeBool(UnitIsFeignDeath("player")) == true
end

-- What is known of the death right now
local function DeathFacts()
    local now = GetTime()
    local inside, instType = false, nil
    if IsInInstance then
        local okI, a, b = pcall(IsInInstance)
        if okI then inside, instType = ns.SafeBool(a) == true, Str(b) end
    end
    local mapId, x, y = Pin()
    local info = {
        at = time(),
        where = ns.GetCurrentWhere(),
        zone = Str(GetRealZoneText and GetRealZoneText()) or Str(GetZoneText and GetZoneText()),
        sub = Str(GetSubZoneText and GetSubZoneText()),
        mapId = mapId, x = x, y = y,
        lv = UnitLevel and ns.SafeNum(UnitLevel("player")) or nil,
        inside = inside, instType = instType,
        hp = (lastHp and lastHpAt and now - lastHpAt <= HP_FRESH) and lastHp or nil,
    }
    local fell = ns.DeathBlow()
    TakeRecap(info, fell)
    -- no word from the recap on a foe: the hostile target you had
    if not info.foe and not info.cause and Exists("target") and Hostile("target")
        and not (UnitIsUnit and ns.SafeBool(UnitIsUnit("target", "player"))) then
        local n = Str(UnitName("target"))
        if n then info.foe, info.foeFrom = n, "target" end
    end
    TakeFoeUnit(info)
    return info, fell
end

ns.On("PLAYER_DEAD", function()
    if Feigned() then return end
    local now = GetTime()
    if lastDeathAt and now - lastDeathAt <= DUP_WINDOW then return end
    lastDeathAt = now
    local info, fell = DeathFacts()
    lastHp, lastHpAt = nil, nil
    -- (a recap told now is the one of this death: no second word comes)
    info.pending = (not fell and C_Timer and C_Timer.After) and true or false
    ns.Debug("info", "playerDeath: " .. Fields(info) .. (info.pending and " (recap pending)" or ""))
    local keep = info.pending and Copy(info) or nil
    ns.Notify("playerDeath", info)
    if not keep then return end
    C_Timer.After(LATE, function()
        local blowInfo = keep
        blowInfo.pending = false
        local fell = ns.DeathBlow()
        if fell then
            -- (the foe's unit is read again only when the recap names another
            -- foe than the target you had: a second later the first one may
            -- be out of sight, and what was read of it at the death stands)
            local had = blowInfo.foe
            TakeRecap(blowInfo, fell)
            if blowInfo.foe ~= had then TakeFoeUnit(blowInfo) end
        end
        ns.Debug("info", "playerDeathBlow: " .. Fields(blowInfo) .. (fell and " (recap came)" or " (no recap)"))
        ns.Notify("playerDeathBlow", blowInfo)
    end)
end)
