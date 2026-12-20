local _, ns = ...

-- =========================================================
-- The prologue (1.4 window, package 1C): the first page of My Journey for
-- a character who comes to Retold already some way up the road, before
-- the road has given a single moment of its own. Read-only, nothing saved.
--
--   ns.Prologue() -> { lines = { ... }, facts = { ... } } or nil
--     nil for a character on the first step (level 1), or once any solo
--     volume holds a moment.
--     facts: name, race, class, level, zone, and quests, deaths, kills only
--     where the client really returned a number. Nothing else is claimed.
--     lines: two or three whole sentences from the "prologue" bank: who and
--     which step of the road, where they stand, and the road's own count
--     (each clause only when its number is there; the graveyard only from
--     PROLOGUE.graveyard deaths on), or a closing line when there is none.
--
-- Every game call is guarded and read through ns.SafeStr / ns.SafeNum.
-- Which counts the client answered is written to the self-check once a
-- session ("prologue counts": source names and yes or no, never a value),
-- so a logout shows what Forever really gives. Nothing is sent.
-- In character the page reads the same: only the bank's wording changes.
-- =========================================================

local PROLOGUE = {
    graveyard = 10,     -- deaths from which the graveyard is named at all
    least = 2,          -- a count is said from this many on (never "one errands")
    -- the game's own statistics, tried in order for each count
    stats = { quests = { 98 }, deaths = { 60 }, kills = { 1197 } },
}
ns.PROLOGUE = PROLOGUE

local noted = false

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then return nil end
    return a, b, c
end

-- "1,234" or "1234" -> 1234; "--" or anything else -> nil
local function Count(v)
    if type(v) == "number" then return ns.SafeNum(v) end
    local s = ns.SafeStr(v)
    if not s then return nil end
    s = s:gsub("[%s,%.]", "")
    if not s:match("^%d+$") then return nil end
    return tonumber(s)
end

local function Statistic(ids)
    if type(GetStatistic) ~= "function" then return nil end
    for _, id in ipairs(ids) do
        local n = Count((Call(GetStatistic, id)))
        if n then return n, "statistic " .. id end
    end
    return nil
end

local function Quests()
    if C_QuestLog and type(C_QuestLog.GetAllCompletedQuestIDs) == "function" then
        local list = Call(C_QuestLog.GetAllCompletedQuestIDs)
        if type(list) == "table" then return #list, "completed quest ids" end
    end
    if type(GetQuestsCompleted) == "function" then
        local t = Call(GetQuestsCompleted)
        if type(t) == "table" then
            local n = 0
            for _ in pairs(t) do n = n + 1 end
            return n, "quests completed"
        end
    end
    return Statistic(PROLOGUE.stats.quests)
end

-- What the game reports now, and which sources answered
function PROLOGUE.Facts()
    local f, src = {}, {}
    f.name = ns.SafeStr((Call(UnitName, "player")))
    f.race = ns.SafeStr((Call(UnitRace, "player")))
    f.class = ns.SafeStr((Call(UnitClass, "player")))
    f.level = ns.SafeNum((Call(UnitLevel, "player")))
    f.zone = ns.SafeStr((Call(GetRealZoneText))) or ns.SafeStr((Call(GetZoneText)))
    if f.zone == "" then f.zone = nil end
    local how
    f.quests, how = Quests()
    src[#src + 1] = "quests=" .. (how or "no")
    f.deaths, how = Statistic(PROLOGUE.stats.deaths)
    src[#src + 1] = "deaths=" .. (how or "no")
    f.kills, how = Statistic(PROLOGUE.stats.kills)
    src[#src + 1] = "kills=" .. (how or "no")
    return f, table.concat(src, ", ")
end

-- Any moment of the solo road at all (a test build's preview volume is not the road)
local function HasMoment()
    local V = ns.soloVol
    for _, vol in ipairs(ns.VolumesOf and ns.VolumesOf() or {}) do
        if not (V and V.Preview and V.Preview(vol)) and type(vol.beats) == "table" and #vol.beats > 0 then return true end
    end
    return false
end

local ORD = { one = "first", two = "second", three = "third", five = "fifth", eight = "eighth", nine = "ninth", twelve = "twelfth" }
function PROLOGUE.Nth(n)
    local VN = ns.narratorVolume
    local w = VN and VN.Number and VN.Number(n) or tostring(n)
    local head, last = w:match("^(.-)(%a+)$")
    if not last then return w end
    if ORD[last] then return head .. ORD[last] end
    if last:sub(-1) == "y" then return head .. last:sub(1, -2) .. "ieth" end
    return head .. last .. "th"
end

local function Words(n)
    local VN = ns.narratorVolume
    return VN and VN.Number and VN.Number(n) or tostring(n)
end
local function Times(n)
    local VN = ns.narratorVolume
    return VN and VN.Times and VN.Times(n) or (tostring(n) .. " times")
end
local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end

local function Say(group, facts, slots, seed)
    local s = ns.BankSay and ns.BankSay("prologue", group, facts, slots, seed)
    return s and Cap(s) or nil
end

function ns.Prologue()
    local ok, res = pcall(function()
        local f, src = PROLOGUE.Facts()
        if not noted then
            noted = true
            if ns.SelfCheckNote then ns.SelfCheckNote("prologue counts", src) end
            ns.Debug("info", "prologue counts: " .. src)
        end
        if not f.level or f.level <= 1 or not f.name then return nil end
        if HasMoment() then return nil end
        local who = f.name:match("^(%S+)") or f.name
        local race = f.race
        local slots = { who = who, nth = PROLOGUE.Nth(f.level), race = race, class = f.class and f.class:lower() or nil,
            a = race and (race:match("^[AEIOUaeiou]") and "an" or "a") or "a" }
        local facts = { who = true, step = true, race = race and true or nil, class = f.class and true or nil }
        local seed = "prologue:" .. who .. ":" .. f.level
        local lines = {}
        lines[#lines + 1] = Say((facts.race and facts.class) and "open.full" or "open.plain", facts, slots, seed)
        if f.zone then
            slots.place = f.zone
            lines[#lines + 1] = Say("place", { place = true }, slots, seed .. ":place")
        end
        local q = f.quests and f.quests >= PROLOGUE.least and f.quests or nil
        local k = f.kills and f.kills >= PROLOGUE.least and f.kills or nil
        local d = f.deaths and f.deaths >= PROLOGUE.graveyard and f.deaths or nil
        local key = (q and "q" or "") .. (k and "k" or "") .. (d and "d" or "")
        if key ~= "" then
            slots.quests, slots.kills, slots.deaths, slots.walks = q and Words(q), k and Words(k), d and Times(d), d and Words(d)
            lines[#lines + 1] = Say("record." .. key, { quests = q and true, kills = k and true, deaths = d and true }, slots, seed .. ":record")
        else
            lines[#lines + 1] = Say("close", { close = true }, slots, seed .. ":close")
        end
        local out = {}
        for _, l in ipairs(lines) do if l then out[#out + 1] = l end end
        return { lines = out, facts = f }
    end)
    if not ok then
        ns.Debug("error", "prologue: " .. tostring(res))
        return nil
    end
    return res
end
