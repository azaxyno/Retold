-- Retold - NarratorRaidReturn.lua (1.1.0, raid writer, phase 3B)
-- "The Return": a raid book that follows an earlier night in the same
-- place opens on a factual comparison with that night, never on a
-- retelling of it. This file compares two nights and words the opening;
-- the raid realizer (NarratorRaidRealize.lua) puts it at the head of
-- Page 1 and the full book, and the raid template's "Story plan:" header
-- (TemplateRaid.lua) hands the same facts to the player's own tool.
--
--   RR.Compare(now, prev, o)   two nights' facts (the shape of
--       NarratorRaidPlan.lua RP.Facts) -> the delta, plain facts:
--       { gap = "sameWeek" | "week" | "weeks" | "long" | nil,
--         often = third visit or later,
--         progress = "wallFell" | "further" | "newLord" | "wallStands"
--                  | "less" | "same",
--         lord = the lord the progress is about (a name, or nil),
--         newLords = { names that fell now and not the last time },
--         crew = "same" | "changed" | "many" | "new",
--         came = { first names }, gone = { first names } }
--       o: { gapSecs, sameLockout, visit } (what the saved runs know)
--   RR.Opening(delta, o)       -> text, parts. o: { place, crowd (the
--       planner's word), seed, ring }. Two or three sentences from
--       Banks/Bank_RaidReturn.lua; the same seed, the same words.
--   RR.ForRun(adv)             a saved raid night -> delta, the earlier
--       night it is compared with; nil on a first visit (ns.RaidHistory)
--   RR.Open(adv, plan, seed, ring)   ForRun + Opening, for the realizer
--   RR.Hints(adv)              header lines for the story template
--   RR.ForDungeon(adv)         1.1.0: the same for a dungeon book, with
--       the last bound book of the same dungeon; nil unless something
--       is new (a lord, a further road, a wall met again, other friends,
--       a prize: d.find, a first name)
--   RR.DungeonOpening(adv, seed, ring)   its words (Bank_DungeonReturn.lua)
-- Every comparison is with the night before this one in the same raid
-- ("the last time"), so nothing here claims a first or a last.
-- Nothing is saved and nothing is random.
local _, ns = ...

local RR = {}
ns.narratorRaidReturn = RR

RR.WEEK_DAYS = 10       -- up to this many days since the last night reads as "a week on"
RR.WEEKS_DAYS = 35      -- up to this many as "some weeks"; beyond it, "a long while"
RR.OFTEN = 3            -- from this visit on the road is "familiar"
RR.NAMES = 2            -- friends named on each side; more are "several faces"
RR.CROWD = { band = "the band", warband = "the warband", host = "the host" }

local function Num(v, d) v = tonumber(v) return v or d end
local function Low(n)
    if type(n) ~= "string" then return nil end
    n = ns.StripRealm and ns.StripRealm(n) or n
    n = n:match("^%s*(.-)%s*$")
    return n ~= "" and n:lower() or nil
end
local function First(n) return tostring(n or ""):match("^(%S+)") or tostring(n or "") end
local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end
-- a name inside a sentence: "the Candle Twins", "Orm the Hollow"
local function Inside(name)
    if type(name) ~= "string" or name == "" then return nil end
    return (name:gsub("^The ", "the "))
end
local function List(items)
    local W = ns.NarratorWords and ns.NarratorWords()
    if W and W.List then return W.List(items) end
    if #items <= 1 then return items[1] or "" end
    return table.concat(items, ", ", 1, #items - 1) .. " and " .. items[#items]
end

-- the lords of one night by id: { [id] = { name, tries, killed, order } }
local function Lords(raid)
    local by, killed, last, wall = {}, 0, nil, nil
    for _, b in ipairs(type(raid.bosses) == "table" and raid.bosses or {}) do
        if type(b) == "table" and Num(b.tries, 0) > 0 then
            local id = tostring(b.encId or b.name)
            local x = { id = id, name = b.name, tries = Num(b.tries, 0), killed = b.killed and true or false,
                order = Num(b.order, Num(b.encId, 0)) }
            by[id] = x
            if x.killed then
                killed = killed + 1
                if not last or x.order > last.order then last = x end
            elseif not wall or x.tries > wall.tries or (x.tries == wall.tries and x.order < wall.order) then
                wall = x
            end
        end
    end
    return by, killed, last, wall
end

local function Core(raid)
    local set = {}
    for _, p in ipairs(type(raid.inner) == "table" and raid.inner or {}) do
        local name = type(p) == "table" and (p.who or p.name) or p
        local key = Low(name)
        if key and not (raid.me and Low(raid.me) == key) then set[key] = name end
    end
    return set
end

function RR.Compare(now, prev, o)
    if type(now) ~= "table" or type(prev) ~= "table" then return nil end
    o = o or {}
    local d = { came = {}, gone = {}, newLords = {} }

    -- how long it had been
    local days = o.gapSecs and Num(o.gapSecs, 0) / 86400 or nil
    if o.sameLockout then d.gap = "sameWeek"
    elseif days and days <= RR.WEEK_DAYS then d.gap = "week"
    elseif days and days <= RR.WEEKS_DAYS then d.gap = "weeks"
    elseif days then d.gap = "long" end
    d.often = Num(o.visit, 2) >= RR.OFTEN

    -- the lords
    local mine, nKilled = Lords(now)
    local theirs, pKilled, pLast, pWall = Lords(prev)
    local fresh = {}
    for id, x in pairs(mine) do
        if x.killed and not (theirs[id] and theirs[id].killed) then fresh[#fresh + 1] = x end
    end
    table.sort(fresh, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.id < b.id end)
    for _, x in ipairs(fresh) do d.newLords[#d.newLords + 1] = x.name end
    local met = pWall and mine[pWall.id] or nil
    if met and met.killed then
        d.progress, d.lord = "wallFell", pWall.name or met.name
    elseif nKilled > pKilled and pLast and mine[pLast.id] and mine[pLast.id].killed then
        d.progress, d.lord = "further", pLast.name
    elseif nKilled > pKilled then
        d.progress = "further"
    elseif #fresh > 0 then
        d.progress, d.lord = "newLord", fresh[1].name
    elseif met then
        d.progress, d.lord = "wallStands", pWall.name or met.name
    elseif nKilled < pKilled then
        d.progress = "less"
    else
        d.progress = "same"
    end
    d.killed, d.prevKilled = nKilled, pKilled

    -- the friends
    local a, b = Core(now), Core(prev)
    local na, nb, shared = 0, 0, 0
    for k, name in pairs(a) do
        na = na + 1
        if b[k] then shared = shared + 1 else d.came[#d.came + 1] = First(name) end
    end
    for k, name in pairs(b) do
        nb = nb + 1
        if not a[k] then d.gone[#d.gone + 1] = First(name) end
    end
    table.sort(d.came)
    table.sort(d.gone)
    local most = math.max(na, nb)
    local same = ns.RAID_SAME_CREW or 0.75
    if #d.came + #d.gone == 0 then d.crew = "same"
    elseif most > 0 and shared / most < same then d.crew = "new"
    elseif #d.came > RR.NAMES or #d.gone > RR.NAMES then d.crew = "many"
    else d.crew = "changed" end
    return d
end

-- ---------------------------------------------------------------
-- The words
-- ---------------------------------------------------------------
-- (o.bank: "raidreturn", or "dungeonreturn" for a dungeon book)
local function Say(group, facts, slots, o, n)
    if not ns.BankSay then return nil end
    local bank = o.bank or "raidreturn"
    local text, at = ns.BankSay(bank, group, facts, slots, tostring(o.seed or 0) .. "|" .. group .. "|" .. n, o.ring)
    if text and o.ring and ns.BankFrameKey then o.ring[#o.ring + 1] = ns.BankFrameKey(bank, group, at) end
    return text
end

function RR.Opening(d, o)
    if type(d) ~= "table" then return nil end
    o = o or {}
    local crowd = RR.CROWD[o.crowd or ""] or o.crowd or "the company"
    local place = Inside(o.place) or "the place"
    local lord = Inside(d.lord)
    local slots = { place = place, Place = Cap(place), crowd = crowd, Crowd = Cap(crowd), lord = lord, Lord = lord and Cap(lord) or nil }
    local parts = {}

    -- they came back (a third visit may say so instead, one time in two)
    local back
    if d.often and d.gap ~= "sameWeek" and ns.BankHash and ns.BankHash(tostring(o.seed or 0) .. "|often") % 2 == 0 then
        back = Say("back.often", { back = true, often = true }, slots, o, 1)
    end
    back = back or (d.gap and Say("back." .. d.gap, { back = true, [d.gap] = true }, slots, o, 1))
        or Say("back.plain", { back = true }, slots, o, 1)
    if back then parts[#parts + 1] = back end

    -- what changed
    if d.progress then
        local facts = { progress = true, [d.progress] = true, lord = lord and true or nil }
        local line = (lord and Say("progress." .. d.progress, facts, slots, o, 2))
            or Say("progress." .. d.progress .. ".plain", facts, slots, o, 2)
            or Say("progress." .. d.progress, facts, slots, o, 2)
        if line then parts[#parts + 1] = line end
    end

    -- who was there
    local crew
    if d.crew == "new" or d.crew == "many" then
        crew = Say("crew." .. d.crew, { crew = true, [d.crew] = true }, slots, o, 3)
    elseif d.crew == "changed" then
        slots.who = #d.came > 0 and List(d.came) or nil
        slots.gone = #d.gone > 0 and List(d.gone) or nil
        if slots.who and slots.gone then
            crew = Say("crew.swap", { crew = true, who = true, gone = true }, slots, o, 3)
        elseif slots.who then
            crew = Say("crew.came", { crew = true, who = true }, slots, o, 3)
        elseif #d.gone > 1 then
            crew = Say("crew.goneMany", { crew = true, gone = true, goneMany = true }, slots, o, 3)
        elseif slots.gone then
            crew = Say("crew.gone", { crew = true, gone = true }, slots, o, 3)
        end
    end
    if crew then parts[#parts + 1] = crew end

    -- (a dungeon's: something worth the keeping came home this time)
    if d.find then
        slots.who = d.find
        local line = Say("find", { find = true, who = true }, slots, o, 4)
        if line then parts[#parts + 1] = line end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " "), parts
end

-- ---------------------------------------------------------------
-- From saved runs
-- ---------------------------------------------------------------
-- a saved night as the planner's facts, with each lord's name where the
-- run kept one (bossInfo is keyed by the encounter's own name)
local function Facts(adv)
    local RP = ns.narratorRaidPlan
    local raid = RP and RP.Facts and RP.Facts(adv)
    if not raid then return nil end
    raid.me = raid.me or adv.char
    local names = {}
    for name, info in pairs(type(adv.bossInfo) == "table" and adv.bossInfo or {}) do
        if type(info) == "table" and info.encounter then names[tostring(info.encounter)] = name end
    end
    for _, b in ipairs(raid.bosses) do
        b.name = b.name or names[tostring(b.encId)]
        if b.name and ns.SafeStr then b.name = ns.SafeStr(b.name) end
    end
    return raid
end

function RR.ForRun(adv)
    if type(adv) ~= "table" or not adv.isRaid or adv.legacyRaid or not ns.RaidHistory then return nil end
    -- (a friend's night that came as a gift has no earlier night on this shelf to return from)
    if adv.shared then return nil end
    local history = ns.RaidHistory(adv)
    -- only a night that is a book on the shelf is looked back on: a quiet
    -- visit under Not bound is never what the Return compares with, and
    -- with no earlier book this is told as a first night
    local prev, book
    for i = #history, 1, -1 do
        local st = ns.StoryForRun and ns.StoryForRun(history[i].id) or nil
        if st then prev, book = history[i], st break end
    end
    if not prev then return nil end
    -- (the facts are the book's own, as it saved them; the run's where the book kept none)
    local from = (type(book.bosses) == "table" and next(book.bosses) ~= nil) and book or prev
    local now, before = Facts(adv), Facts(from)
    if not (now and before) then return nil end
    local gap = Num(adv.startTime, nil) and Num(prev.startTime, nil) and (adv.startTime - prev.startTime) or nil
    local same = ns.RaidSameLockout and ns.RaidSameLockout(adv, prev) or false
    local d = RR.Compare(now, before, { gapSecs = gap, sameLockout = same, visit = #history + 1 })
    if d then d.place = adv.instanceName or adv.zone or adv.title end
    return d, prev
end

-- ---------------------------------------------------------------
-- Dungeons (1.1.0, endgame ruling B2): the same comparison, with the
-- last bound book of the same dungeon, told only when something is new
-- ---------------------------------------------------------------
RR.DAY_SECS = 86400     -- up to this since the last book reads as "hours before"
RR.DAYS_DAYS = 10       -- up to this many days as "days before"

-- a dungeon run or book as the comparison's facts: the lords it met
-- (killed or not) and its people
local function DungeonFacts(rec)
    local bosses, order, seen = {}, {}, {}
    for i, name in ipairs(type(rec.bossKills) == "table" and rec.bossKills or {}) do
        local n = type(name) == "table" and (name.name or name.boss) or name
        if type(n) == "string" and n ~= "" and not seen[n] then
            seen[n] = true
            order[n] = i
            bosses[#bosses + 1] = { encId = n, name = n, tries = 1, killed = true, order = i }
        end
    end
    for name in pairs(type(rec.bossInfo) == "table" and rec.bossInfo or {}) do
        if type(name) == "string" and not seen[name] then
            seen[name] = true
            bosses[#bosses + 1] = { encId = name, name = name, tries = 1, killed = false, order = 100 }
        end
    end
    table.sort(bosses, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.name < b.name end)
    local inner = {}
    for _, p in ipairs(type(rec.participants) == "table" and rec.participants or {}) do
        inner[#inner + 1] = { name = type(p) == "table" and p.name or p }
    end
    return { bosses = bosses, inner = inner, me = rec.char }
end

-- the friend's first name a prize of this run went to (ns.DungeonPrize)
local function Prize(adv)
    local p = type(adv.prize) == "table" and adv.prize or (ns.DungeonPrize and ns.DungeonPrize(adv))
    return p and type(p.who) == "string" and p.who ~= "" and First(p.who) or nil
end

-- a saved dungeon run -> the delta, the earlier run (or nil: no bound
-- book before it, or nothing new since)
function RR.ForDungeon(adv)
    if type(adv) ~= "table" or adv.kind ~= "dungeon" or adv.shared or not adv.id then return nil end
    local key = tostring(adv.instanceID or adv.instanceName or adv.zone or "")
    if key == "" then return nil end
    local at = Num(adv.startTime, math.huge)
    local prev, book, visits = nil, nil, 0
    for _, r in ipairs(ns.MyRuns and ns.MyRuns() or {}) do
        if r ~= adv and r.id ~= adv.id and r.kind == "dungeon" and not r.isSimulated
            and tostring(r.instanceID or r.instanceName or r.zone or "") == key and Num(r.startTime, 0) < at then
            visits = visits + 1
            local st = ns.StoryForRun and ns.StoryForRun(r.id)
            if st and (not prev or Num(r.startTime, 0) > Num(prev.startTime, 0)) then prev, book = r, st end
        end
    end
    if not prev then return nil end
    local from = (type(book.bossKills) == "table" and #book.bossKills > 0) and book or prev
    local d = RR.Compare(DungeonFacts(adv), DungeonFacts(from), { visit = visits + 1 })
    if not d then return nil end
    local gap = Num(adv.startTime, nil) and Num(prev.startTime, nil) and (adv.startTime - prev.startTime) or nil
    d.gap = nil
    if gap then
        if gap <= RR.DAY_SECS then d.gap = "day"
        elseif gap <= RR.DAYS_DAYS * 86400 then d.gap = "days"
        elseif gap <= RR.WEEKS_DAYS * 86400 then d.gap = "weeks"
        else d.gap = "long" end
    end
    d.find = Prize(adv)
    -- (told only when something is new: a lord, a further road, a wall
    -- met again, other friends, or a prize)
    local new = d.progress == "wallFell" or d.progress == "further" or d.progress == "newLord"
        or d.progress == "wallStands" or d.crew ~= "same" or d.find ~= nil
    if not new then return nil end
    d.place = adv.instanceName or adv.zone or adv.title
    return d, prev
end

-- the dungeon book's Return, worded: text or nil
function RR.DungeonOpening(adv, seed, ring)
    local d = RR.ForDungeon(adv)
    if not d then return nil end
    return (RR.Opening(d, { place = d.place, crowd = "the party", seed = seed or adv.id, ring = ring, bank = "dungeonreturn" }))
end

function RR.Open(adv, plan, seed, ring)
    local d = RR.ForRun(adv)
    if not d then return nil end
    return RR.Opening(d, { place = d.place, crowd = plan and plan.crowd, seed = seed or adv.id, ring = ring }), d
end

-- The same comparison for the story template's header: plain lines the
-- player's own tool opens on ("Returned:" and "Previously:")
local GAP_HINT = { sameWeek = "in the same week", week = "about a week later", weeks = "some weeks later", long = "after a long while",
    day = "the same day", days = "some days later" }
local PROGRESS_HINT = {
    wallFell = function(d) return (d.lord or "the lord that held the last time") .. " held them the last time and falls tonight" end,
    further = function(d) return "they go further than the last time" .. (d.lord and (", which ended with " .. d.lord) or "") end,
    newLord = function(d) return (d.lord or "a lord") .. " falls tonight and did not the last time" end,
    wallStands = function(d) return (d.lord or "the same lord") .. " held them the last time and holds again" end,
    less = function() return "a shorter visit than the last time" end,
    same = function() return "the same lords as the last time" end,
}
function RR.Hints(adv)
    local d = RR.ForRun(adv)
    -- (1.1.0: a dungeon book that follows an earlier book of the same
    -- dungeon tells the player's own tool what changed too)
    if not d and type(adv) == "table" and adv.kind == "dungeon" then d = RR.ForDungeon(adv) end
    if not d then return nil end
    local out = {}
    local changed = { PROGRESS_HINT[d.progress] and PROGRESS_HINT[d.progress](d) or nil }
    if d.crew == "new" then changed[#changed + 1] = "mostly other friends than the last time"
    elseif d.crew == "many" then changed[#changed + 1] = "several friends changed"
    else
        if #d.came > 0 then changed[#changed + 1] = List(d.came) .. " with them now" end
        if #d.gone > 0 then changed[#changed + 1] = List(d.gone) .. " not with them now" end
    end
    if d.find then changed[#changed + 1] = "a prize for " .. tostring(d.find) .. " this time" end
    out[#out + 1] = "- Returned: the same place again" .. (d.gap and (", " .. GAP_HINT[d.gap]) or "")
        .. "; open on what changed, never a retelling: " .. table.concat(changed, "; ")
    if #d.newLords > 0 then
        local names = {}
        for _, n in ipairs(d.newLords) do names[#names + 1] = tostring(n) end
        out[#out + 1] = "- Previously: these lords did not fall the last time: " .. table.concat(names, ", ")
    end
    return out, d
end
