local ADDON_NAME, ns = ...

-- =========================================================
-- Who finished each boss and named foe (1.0, the author's wording B). The
-- combat log stays off (Forever blocks it), so this is what the game
-- still tells:
--  * Sure: your own kill, from the game's "You have slain X!" line
--    (CHAT_MSG_COMBAT_HOSTILE_DEATH). Only its name is read.
--  * A guess: for the party, who had the foe targeted as it fell (its
--    health at 0, else the moment the kill is written). A guess is worded
--    as shared, never as one person's sure blow.
-- Only bosses and named foes (rares) get it; trash fights say nothing.
-- It is one more " - " part at the end of their line:
--   [BOSS KILL] Aku'mai after 3:12 - Thal Ironhide and Mira Dawn brought it down
--   [BOSS KILL] Kelris after 2:40 - Aloria Sunwhisper struck the last blow
-- The line is the one record of it: the Full Log's header and the map read
-- it back with ns.FinishersOf. Nothing is counted, so it can never become
-- a meter. In character it reads the same ("Aku'mai fell; Thal and Mira
-- brought it down"): no game words.
-- =========================================================
local L = {}
ns.lastBlow = L

L.OWN_WINDOW = 5      -- s: your "You have slain X!" this close to the kill makes it yours
L.SNAP_WINDOW = 6     -- s: who targeted a foe as its health reached 0 is good this long
L.MAX_NAMES = 3       -- more than this many is "the party"
local BOSS_UNITS = { "boss1", "boss2", "boss3", "boss4", "boss5" }
local PARTY = { "player", "party1", "party2", "party3", "party4" }

local function Now() return GetTime and GetTime() or 0 end
local function Seen(v) if ns.SelfCheckSeen then ns.SelfCheckSeen("last blow", v) end end

local own = {}    -- lower name -> when your slain line came
local snaps = {}  -- lower name (or "?" for a hidden name) -> { t, names }
local lines = setmetatable({}, { __mode = "k" })   -- run -> { lower foe -> { handle, base } } (this session)

local function Name(unit)
    local full = ns.GetUnitFullName and ns.GetUnitFullName(unit) or ns.SafeStr(UnitName(unit))
    if not full then return nil end
    return (ns.ResolveCanonicalPlayerName and ns.ResolveCanonicalPlayerName(full)) or full
end

-- Who of the party has `unit` targeted (a dead foe, by unit or by name)
local function Targeters(match)
    local out = {}
    for _, u in ipairs(PARTY) do
        local tu = u .. "target"
        if UnitExists and UnitExists(u) and UnitExists(tu) and ns.SafeBool(UnitIsDead(tu)) and not ns.SafeBool(UnitIsPlayer(tu)) and match(tu) then
            local n = Name(u)
            if n then out[#out + 1] = n end
        end
    end
    return out
end

local function ByUnit(unit)
    return function(tu) return UnitIsUnit and ns.SafeBool(UnitIsUnit(tu, unit)) end
end
local function ByName(name)
    local want = tostring(name or ""):lower()
    return function(tu)
        local n = ns.SafeStr(UnitName(tu))
        return n ~= nil and n:lower() == want
    end
end

-- A boss frame or a target at 0 health: note who had it targeted then
-- (inside a dungeon its name may be hidden; "?" keeps it for the kill)
local function Watch(unit)
    if not (UnitExists and UnitExists(unit)) or not ns.SafeBool(UnitIsDead(unit)) or ns.SafeBool(UnitIsPlayer(unit)) then return end
    local names = Targeters(ByUnit(unit))
    if #names == 0 then return end
    local key = (ns.SafeStr(UnitName(unit)) or "?"):lower()
    snaps[key] = { t = Now(), names = names }
end
ns.On("UNIT_HEALTH", function(_, unit)
    unit = ns.SafeStr(unit)
    if unit and (unit == "target" or unit:match("^boss%d$")) then Watch(unit) end
end)

-- The guess for a foe that just fell: who had it targeted
local function Guess(foe, unit)
    local key = tostring(foe):lower()
    for _, k in ipairs({ key, "?" }) do
        local s = snaps[k]
        if s and Now() - s.t <= L.SNAP_WINDOW then
            snaps[k] = nil
            return s.names
        end
    end
    if unit then
        local names = Targeters(ByUnit(unit))
        if #names > 0 then return names end
    end
    local names = Targeters(ByName(foe))
    if #names == 0 then
        for _, u in ipairs(BOSS_UNITS) do
            if UnitExists and UnitExists(u) and ns.SafeBool(UnitIsDead(u)) then
                names = Targeters(ByUnit(u))
                if #names > 0 then break end
            end
        end
    end
    return names
end

-- "Thal Ironhide", "Thal Ironhide and Mira Dawn", "A, B and C"
local function Join(names)
    if #names == 1 then return names[1] end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

local function Words(names, sure)
    if sure then return names[1] .. " struck the last blow" end
    if #names > L.MAX_NAMES then return "the party brought it down" end
    return Join(names) .. " brought it down"
end

local function OwnKill(foe)
    local at = own[tostring(foe):lower()]
    return at and Now() - at <= L.OWN_WINDOW
end

-- The end of a kill line for a boss or a named foe, or nil when nobody can
-- be named. `unit`: the dead foe's unit when the caller has one.
function ns.LastBlowTail(foe, unit)
    if type(foe) ~= "string" or foe == "" then return nil end
    if OwnKill(foe) then
        Seen("your own blow")
        return Words({ ns.PlayerName and ns.PlayerName() or "You" }, true)
    end
    local names = Guess(foe, unit)
    if #names == 0 then return nil end
    -- (with only you there, it is yours: nobody else could have)
    if #names == 1 and (not IsInGroup or not IsInGroup()) then return Words(names, true) end
    Seen("a guess from targets")
    return Words(names)
end

-- The kill line was written: kept for this session, so your own slain
-- line that comes a moment after the kill still makes it yours
function ns.LastBlowWritten(run, handle, base, foe)
    if not (run and handle and base and foe) then return end
    lines[run] = lines[run] or {}
    lines[run][foe:lower()] = { handle = handle, base = base, t = Now() }
end

ns.On("CHAT_MSG_COMBAT_HOSTILE_DEATH", function(_, msg)
    local text = ns.SafeStr(msg)
    local foe = text and (text:match("^You have slain (.+)!$") or text:match("^You have slain (.+)$"))
    if not foe then return end
    own[foe:lower()] = Now()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    local kept = run and lines[run] and lines[run][foe:lower()]
    if kept and Now() - kept.t <= L.OWN_WINDOW and ns.UpdateTimeline then
        lines[run][foe:lower()] = nil
        ns.UpdateTimeline(run, kept.handle, kept.base .. " - " .. Words({ ns.PlayerName and ns.PlayerName() or "You" }, true))
        Seen("your own blow, a moment after")
    end
end)

-- =========================================================
-- Reading it back (the header, the map)
-- =========================================================
-- Who finished the foe of a line: a list of names and whether it is sure
-- (the struck-the-last-blow form), or nil
function ns.FinishersOf(text)
    text = tostring(text or "")
    local sure = text:match("%- ([^%-]-) struck the last blow")
    if sure then return { sure }, true end
    local list = text:match("%- ([^%-]-) brought it down")
    if not list or list == "the party" then return nil end
    local out = {}
    list = list:gsub(" and ", ", ")
    for n in (list .. ","):gmatch("%s*([^,]+),") do out[#out + 1] = n end
    return #out > 0 and out or nil, false
end

-- The foe of a [BOSS KILL] or [KILL] line, or nil
function ns.FinishedFoeOf(text)
    text = ns.StripColors and ns.StripColors(tostring(text or "")) or tostring(text or "")
    local body = text:gsub("^%[[%d:]+%]%s*", "")
    local rest = body:match("^%[BOSS KILL%] (.+)$")
    if rest then return (rest:match("^(.-) after ") or rest:match("^(.-) %- ") or rest:match("^(.-),") or rest) end
    rest = body:match("^%[KILL%] .- defeats (.+)$")
    if rest then return (rest:match("^(.-) %(") or rest) end
    return nil
end

local function First(name) return tostring(name):match("^(%S+)") or tostring(name) end

-- The Full Log's header: "Who finished the bosses: Thal (Aku'mai), Aloria
-- (Kelris), Mira and Thal (Gelihast)"
ns.RegisterLogHeader(23, function(adv)
    if not ns.LogOn("fights") then return nil end
    local order, by = {}, {}
    for _, line in ipairs(type(adv.fullTimeline) == "table" and adv.fullTimeline or {}) do
        if line:find("[BOSS KILL]", 1, true) then
            local who = ns.FinishersOf(line)
            local foe = who and ns.FinishedFoeOf(line)
            if foe then
                local names = {}
                for i, n in ipairs(who) do names[i] = First(n) end
                local key = Join(names)
                if not by[key] then by[key] = {} order[#order + 1] = key end
                table.insert(by[key], foe)
            end
        end
    end
    if #order == 0 then return nil end
    local parts = {}
    for _, key in ipairs(order) do parts[#parts + 1] = key .. " (" .. table.concat(by[key], ", ") .. ")" end
    return { "Who finished the bosses: " .. table.concat(parts, ", ") }
end)
