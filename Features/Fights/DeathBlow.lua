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
-- =========================================================
local ENV = { FALLING = "a long fall", DROWNING = "deep water", FATIGUE = "exhaustion",
    FIRE = "fire", LAVA = "lava", SLIME = "slime" }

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
        out.env = ENV[(Str(e.environmentalType) or ""):upper()]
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
