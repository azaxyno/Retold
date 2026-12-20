local ADDON_NAME, ns = ...

-- =========================================================
-- Foes you brought down (1.4): ns.Notify("playerSlain", info) when a foe
-- that you, your pet or your group killed is seen to die. The combat log
-- is closed to addons here and the "You have slain" line has never been
-- seen in a real run, so three paths, in this order of trust:
--  1. via "unit": a hostile unit seen by name (target, focus, mouseover,
--     the pet's target, nameplates) dies and is not tapped by others.
--     It costs an event in every fight, so it is armed for a fight only
--     when a wanted function (ns.KillWatchWanted) says yes as it starts.
--  2. via "xp": the game's "X dies, you gain experience" line. Silent at
--     the top level and for grey foes.
--  3. via "chat": the "You have slain X" line, if it ever comes.
-- The same unit, or the same name within 5 seconds, is one kill.
--   info = { foe, at, via, isPlayer, creatureId, foeLv, kind, foeType,
--            mapId, x, y, zone, sub, lv }  (unit facts where a unit was seen)
-- Nothing is kept: the listeners decide.
-- =========================================================
local K = {}
ns.killWatch = K

K.SAME_NAME = 5          -- s: the same foe's name again this soon is the same kill
K.DISARM_AFTER = 2       -- s: the unit watch stays on this long after a fight

local wanted = {}        -- functions asked as a fight starts
local armed = false
local byGuid = {}        -- GUID -> GetTime() of its kill
local byName = {}        -- lower name -> GetTime() of its kill

local function Str(v)
    local s = ns.SafeStr(v)
    return s and s ~= "" and s or nil
end
local function Now() return GetTime and GetTime() or 0 end

local function Watched(unit)
    return unit == "target" or unit == "focus" or unit == "mouseover" or unit == "pettarget"
        or unit:match("^nameplate%d+$") ~= nil
end

-- Forget kills older than the window (the tables stay small)
local function Sweep(now)
    for k, t in pairs(byName) do if now - t > K.SAME_NAME then byName[k] = nil end end
    for k, t in pairs(byGuid) do if now - t > 60 then byGuid[k] = nil end end
end

local FIELDS = { "isPlayer", "creatureId", "foeLv", "kind", "foeType", "mapId", "x", "y", "zone", "sub", "lv" }

-- Send one kill, unless it is one already told
local function Slain(foe, via, unit)
    if type(foe) ~= "string" or foe == "" then return false end
    local now = Now()
    Sweep(now)
    local guid = unit and UnitGUID and Str(UnitGUID(unit)) or nil
    -- (a player is remembered by name only: one who feigned death and is
    -- brought down for real a moment later is a new kill)
    if guid and guid:match("^Player%-") then guid = nil end
    if guid and byGuid[guid] then return false end
    local key = foe:lower()
    if byName[key] and now - byName[key] <= K.SAME_NAME then return false end
    byName[key] = now
    if guid then byGuid[guid] = now end
    local info = { foe = foe, at = time(), via = via }
    -- the unit's facts: the one that died, else one in sight by that name
    unit = unit or (ns.FoeUnitByName and ns.FoeUnitByName(foe))
    if unit and ns.FoeFacts then ns.FoeFacts(unit, info) end
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
        local okM, map = pcall(C_Map.GetBestMapForUnit, "player")
        map = okM and ns.SafeNum(map) or nil
        if map and map > 0 then
            info.mapId = map
            local okP, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
            if okP and type(pos) == "table" and pos.GetXY then
                local okXY, x, y = pcall(pos.GetXY, pos)
                if okXY then info.x, info.y = ns.SafeNum(x), ns.SafeNum(y) end
            end
        end
    end
    info.zone = Str(GetRealZoneText and GetRealZoneText()) or Str(GetZoneText and GetZoneText())
    info.sub = Str(GetSubZoneText and GetSubZoneText())
    info.lv = UnitLevel and ns.SafeNum(UnitLevel("player")) or nil
    local have = {}
    for _, k in ipairs(FIELDS) do if info[k] ~= nil then have[#have + 1] = k end end
    ns.Debug("info", "playerSlain via " .. via .. ": foe" .. (#have > 0 and ("," .. table.concat(have, ",")) or ""))
    ns.Notify("playerSlain", info)
    return true
end
K.Slain = Slain

-- =========================================================
-- Path 1: a dead unit in sight (armed only when wanted)
-- =========================================================
local function OnHealth(_, unit)
    unit = ns.SafeStr(unit)
    if not unit or not Watched(unit) then return end
    if not (UnitExists and ns.SafeBool(UnitExists(unit))) or ns.SafeBool(UnitIsDead(unit)) ~= true then return end
    if UnitIsUnit and ns.SafeBool(UnitIsUnit(unit, "player")) then return end
    if not (ns.FoeHostile and ns.FoeHostile(unit)) then return end
    -- tapped by someone outside your group: not yours
    if UnitIsTapDenied and ns.SafeBool(UnitIsTapDenied(unit)) ~= false then return end
    local name = Str(UnitName(unit))
    if name then Slain(name, "unit", unit) end
end

local function Arm(on)
    on = on and true or false
    if on == armed then return end
    armed = on
    if ns.EventSwitch then ns.EventSwitch("UNIT_HEALTH", OnHealth, on) end
end

-- `fn()` returns true when the unit watch is wanted for the fight starting
function ns.KillWatchWanted(fn)
    if type(fn) == "function" then wanted[#wanted + 1] = fn end
end
function ns.KillWatchArmed() return armed end

local function Wanted()
    for _, fn in ipairs(wanted) do
        local ok, yes = pcall(fn)
        if ok and yes then return true end
    end
    return false
end

ns.On("PLAYER_REGEN_DISABLED", function() Arm(Wanted()) end)

-- A foe that joins a fight already running: ask again when the target
-- changes in combat (the watch is never switched off here)
ns.On("PLAYER_TARGET_CHANGED", function()
    if armed then return end
    local fighting = (InCombatLockdown and InCombatLockdown())
        or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player")) == true)
    if fighting and Wanted() then
        ns.Debug("verbose", "kill watch armed on a target change")
        Arm(true)
    end
end)

ns.On("PLAYER_REGEN_ENABLED", function()
    if not armed then return end
    -- (a foe's last health often comes just as the fight ends)
    if C_Timer and C_Timer.After then
        C_Timer.After(K.DISARM_AFTER, function()
            if not (InCombatLockdown and InCombatLockdown()) then Arm(false) end
        end)
    else
        Arm(false)
    end
end)

-- =========================================================
-- Paths 2 and 3: the game's own lines, read through its format strings
-- =========================================================
local XP_FORMATS = { "COMBATLOG_XPGAIN_FIRSTPERSON", "COMBATLOG_XPGAIN_FIRSTPERSON_GROUP",
    "COMBATLOG_XPGAIN_FIRSTPERSON_RAID", "COMBATLOG_XPGAIN_EXHAUSTION1", "COMBATLOG_XPGAIN_EXHAUSTION2",
    "COMBATLOG_XPGAIN_EXHAUSTION4", "COMBATLOG_XPGAIN_EXHAUSTION5", "COMBATLOG_XPGAIN_EXHAUSTION1_GROUP",
    "COMBATLOG_XPGAIN_EXHAUSTION2_GROUP", "COMBATLOG_XPGAIN_EXHAUSTION4_GROUP", "COMBATLOG_XPGAIN_EXHAUSTION5_GROUP",
    "COMBATLOG_XPGAIN_EXHAUSTION1_RAID", "COMBATLOG_XPGAIN_EXHAUSTION2_RAID", "COMBATLOG_XPGAIN_EXHAUSTION4_RAID",
    "COMBATLOG_XPGAIN_EXHAUSTION5_RAID" }

local xpPatterns, slainPattern
local function Patterns()
    if xpPatterns then return end
    xpPatterns = {}
    for _, g in ipairs(XP_FORMATS) do
        local fmt = _G[g]
        -- (only a line whose first word slot is the foe)
        if type(fmt) == "string" and fmt:find("^%%[1$]*s") then
            xpPatterns[#xpPatterns + 1] = ns.FormatToPattern(fmt)
        end
    end
    -- English, as the fallback
    xpPatterns[#xpPatterns + 1] = "^(.+) dies, you gain %d+ experience"
    local fmt = _G.SELFKILLOTHER
    slainPattern = type(fmt) == "string" and ns.FormatToPattern(fmt) or nil
end

-- The foe of an experience line, or nil
function ns.XpKillName(msg)
    local text = Str(msg)
    if not text then return nil end
    Patterns()
    for _, p in ipairs(xpPatterns) do
        local foe = text:match(p)
        if foe and foe ~= "" then return foe end
    end
    return nil
end

-- The foe of a "You have slain X" line, or nil
function ns.SlainName(msg)
    local text = Str(msg)
    if not text then return nil end
    Patterns()
    local foe = slainPattern and text:match(slainPattern)
    return foe or text:match("^You have slain (.+)!$") or text:match("^You have slain (.+)$")
end

ns.On("CHAT_MSG_COMBAT_XP_GAIN", function(_, msg)
    local foe = ns.XpKillName(msg)
    if foe then Slain(foe, "xp") end
end)

ns.On("CHAT_MSG_COMBAT_HOSTILE_DEATH", function(_, msg)
    local foe = ns.SlainName(msg)
    if foe then Slain(foe, "chat") end
end)
