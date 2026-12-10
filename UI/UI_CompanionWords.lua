local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The words of a companion's page (1.1.0, companions overhaul 2.1).
-- All of it is worded from plain facts (Bonds.lua, the road, the saved
-- companion) and from Dev/COMPANION_COPY_1.10.md; nothing here is saved.
--   ns.BuildCompanionStory(key, opts)  "Our story": the letter's sentences
--       for the evenings up to the day they joined, then one sentence per
--       evening since (the three newest). opts.facts (LetterFacts) and
--       opts.upTo are optional. Returns { text, base, added = { ... },
--       short, state = "story" | "books" | "empty" }. The same builder
--       tells a waiting letter through LW.Story.
--   ns.DefaultEpithet(key)             the line under a name when the
--       player wrote none: a phrase from their strongest moment, or nil
--   ns.CompanionCopy                   interface words that hold a figure
--       (level, books, counts, last seen). Only the everyday "with game
--       details" telling ships in 1.1.0; a Full RP telling would be a
--       second branch here, and no screen needs to change.
-- In character later: every sentence holds no game term and no figure.
-- =========================================================

local LW = UI.letterWindow
local S = LW.story
local Cap = function(s) return LW.Cap(s) end
local The = function(n) return LW.The(n) end

local DAY = 86400

-- ---------------------------------------------------------
-- Auto-epithets (copy 1)
-- ---------------------------------------------------------
local EPITHET_MAX = 50
local EPITHET = {
    hardClear = { "Beaten back in {place}, and stayed", "Would not leave {place} unfinished", "Stood up again in {place}", "Went back in every time" },
    raidSave = { "Kept you standing in {place}", "Pulled back from the edge in {place}", "Would not let you fall" },
    raidBreakthrough = { "There when {place} gave way", "Beside you when it fell at last in {place}", "There when it fell at last" },
    raidFullSet = { "There for the last piece in {place}", "Saw the gathering finished" },
    longNight = { "Stayed late in {place}", "Saw {place} through to the end", "Still there when {place} fell quiet", "Stayed the whole long night" },
    talk = { "Talked all the way through {place}", "More talk than trouble in {place}", "Good talk on the way through {place}", "Never short of a word" },
    byTheFire = { "Shared a fire in {place}", "Kept a seat by the fire in {place}", "Sat a while by a fire in {place}", "Good company by the embers" },
    whole = { "Start to finish through {place}", "Through {place} without a stumble", "A clean road through {place}", "There from the first step to the last" },
    keptGoing = { "Would not call it a night in {place}", "One more road, and then another" },
    shortHanded = { "Stood with too few in {place}", "Stood when there were too few" },
    laugh = { "Laughed all the way through {place}", "Quick to laugh" },
    midnight = { "Past midnight in {place}, still there", "Still there past midnight" },
    errands = { "Ran errands together in {place}", "Good company on small errands" },
    fallback = { "Travelled together in {place}", "Met on the road in {place}", "A road shared in {place}", "A fellow traveller" },
}
ns.COMPANION_EPITHETS = EPITHET

-- A variant that fits: its slot filled, within the length. The last one
-- of a group needs nothing, so a group always gives a line.
local function Fit(list, place, seed)
    local n = #list
    for i = 0, n - 1 do
        local line = list[((seed + i) % n) + 1]
        if line:find("{place}", 1, true) then
            if place then
                local filled = line:gsub("{place}", place)
                if #filled <= EPITHET_MAX then return filled end
            end
        else
            return line
        end
    end
    return list[n]
end

function ns.DefaultEpithet(key)
    local b = ns.Bond and ns.Bond(key)
    if type(b) ~= "table" or not ns.moments then return nil end
    local trigger, where
    for _, k in ipairs(ns.moments.ORDER) do
        if EPITHET[k] then
            for _, t in ipairs(b.times or {}) do
                if type(t.kinds) == "table" and t.kinds[k] and (not where or (tonumber(t.at) or 0) >= (tonumber(where.at) or 0)) then
                    trigger, where = k, t
                end
            end
            if trigger then break end
        end
    end
    local place = where and where.where and The(where.where) or nil
    if not trigger then
        -- (no moment: the last place you were together, else nothing to say)
        local last
        for _, list in ipairs({ b.dungeons or {}, b.places or {} }) do
            for _, x in ipairs(list) do if not last or (x.at or 0) >= (last.at or 0) then last = x end end
        end
        place = last and last.name and The(last.name) or nil
    end
    return Fit(EPITHET[trigger or "fallback"], place, S.Seed(tostring(key)))
end

-- ---------------------------------------------------------
-- Living Chronicle: what is added after the letter (copy 2)
-- ---------------------------------------------------------
S.ADDED = {
    reunion = {
        function(c) return "For a while your roads ran apart. Then came " .. c.p .. ", and it was as if no time had passed." end,
        function(c) return "It had been a while. " .. c.P .. " put that right." end,
        function(c) return "After a quiet stretch, you found each other again in " .. c.p .. "." end,
        function(c) return "The page stood still for a time, and then " .. c.who .. " was back on it, in " .. c.p .. "." end,
    },
    newPlace = {
        function(c) return "Then came " .. c.p .. ", where the two of you had never been together." end,
        function(c) return c.P .. " is new on this page: you went in together for the first time." end,
        function(c) return "Since then you have added " .. c.p .. " to the places you know together." end,
        function(c) return "Later you took on " .. c.p .. " side by side, a first for the two of you." end,
    },
    again = {
        function(c) return "Since then there has been another evening in " .. c.p .. "." end,
        function(c) return "The story did not stop at the letter: you met again in " .. c.p .. "." end,
        function(c) return "You went back to " .. c.p .. " together, and it felt like picking up a thread." end,
        function(c) return c.P .. " again, and " .. c.who .. " beside you again." end,
    },
    grew = {
        function(c) return c.who .. " has grown stronger since this was first written." end,
        function(c) return "The road has taught " .. c.who .. " a thing or two since you met." end,
        function(c) return c.who .. " has come a long way since that first evening." end,
    },
}
S.ADDED_KEPT = 3            -- the newest added sentences a page keeps
S.REUNION_DAYS = 21         -- apart this long, the next evening is a reunion
S.MORE_LINE = "There have been more evenings since than this page can hold."
S.QUIET = {
    books = "You have travelled together. The page is still waiting for its first story.",
    empty = "Nothing is written here yet. The first evening together will start it.",
}

local function Evenings(times, after)
    local byEv, list = {}, {}
    for _, t in ipairs(times) do
        local at = tonumber(t.at)
        if at and at > after then
            local ev = ns.MetEvening and ns.MetEvening(at) or math.floor(at / DAY)
            if not byEv[ev] then
                byEv[ev] = t
                list[#list + 1] = t
            end
        end
    end
    table.sort(list, function(a, b) return a.at < b.at end)
    return list
end

function ns.BuildCompanionStory(key, opts)
    opts = opts or {}
    local f = opts.facts or (ns.LetterFacts and ns.LetterFacts(key)) or nil
    local data = type(RetoldDB) == "table" and RetoldDB.players and RetoldDB.players[key] or nil
    local b = f and f.bond
    local cutoff = tonumber(opts.upTo) or (data and tonumber(data.addedAt)) or math.huge
    local out = { added = {}, state = "empty" }
    local base = f and LW.Story(f, cutoff < math.huge and { upTo = cutoff } or nil)
    out.base = base and base.text
    out.short = base and base.short
    if type(b) == "table" and type(b.times) == "table" and cutoff < math.huge then
        local name = tostring(key):match("^(%S+)") or "they"
        local seed = S.Seed(tostring(key))
        -- where you had been together, and when last, before the page's day
        local seen, prev = {}, nil
        for _, t in ipairs(b.times) do
            if (tonumber(t.at) or 0) <= cutoff then
                if t.where then seen[t.where] = true end
                if not prev or t.at > prev then prev = t.at end
            end
        end
        local list = {}
        for i, t in ipairs(Evenings(b.times, cutoff)) do
            local place = t.where and The(t.where) or "the road"
            local c = { p = place, P = Cap(place), who = name }
            local kind = "again"
            if prev and (t.at - prev) >= S.REUNION_DAYS * DAY then kind = "reunion"
            elseif t.where and not seen[t.where] then kind = "newPlace" end
            if t.where then seen[t.where] = true end
            prev = t.at
            list[#list + 1] = { at = t.at, text = S.Pick(S.ADDED[kind], seed + i)(c) }
        end
        -- they grew: the newest step of ten on their road since the page's day
        local top
        for _, st in ipairs(ns.RoadOf and ns.RoadOf(key) or {}) do
            local at = tonumber(st.entry and st.entry.t)
            if at and at > cutoff and ns.IsMilestone and ns.IsMilestone(st.level) and (not top or at > top) then top = at end
        end
        if top then
            list[#list + 1] = { at = top, text = S.Pick(S.ADDED.grew, seed)({ who = name }) }
        end
        table.sort(list, function(x, y) return x.at < y.at end)
        local drop = #list - S.ADDED_KEPT
        if drop > 0 then
            out.added[1] = S.MORE_LINE
            out.dropped = drop
        end
        for i = math.max(1, drop + 1), #list do out.added[#out.added + 1] = list[i].text end
    end
    if out.base or #out.added > 0 then
        out.state = "story"
        local parts = {}
        if out.base then parts[1] = out.base end
        if #out.added > 0 then parts[#parts + 1] = table.concat(out.added, " ") end
        out.text = table.concat(parts, " ")
    elseif b and ((b.books or 0) > 0 or (b.runs or 0) > 0 or #(b.times or {}) > 0) then
        out.state = "books"
        out.text = S.QUIET.books
    else
        out.text = S.QUIET.empty
    end
    return out
end

-- ---------------------------------------------------------
-- Interface words that hold a figure (copy 5, "with game details")
-- ---------------------------------------------------------
local C = {}
ns.CompanionCopy = C
C.BESIDE = 2    -- "beside you" means within this many levels of yours

local NUM = { [0] = "no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten" }

function C.Books(n)
    n = tonumber(n) or 0
    return n .. (n == 1 and " book" or " books")
end
function C.Count(n)
    n = tonumber(n) or 0
    if n == 0 then return "No companions yet" end
    return n .. (n == 1 and " companion" or " companions")
end
-- "Level 24, a little ahead of you" (mine: the player's level, or nil)
function C.Level(theirs, mine)
    theirs, mine = tonumber(theirs), tonumber(mine)
    if not theirs or theirs <= 0 then return nil end
    local s = "Level " .. theirs
    if mine and mine > 0 then
        if theirs > mine + C.BESIDE then s = s .. ", a little ahead of you"
        elseif theirs < mine - C.BESIDE then s = s .. ", a little behind you"
        else s = s .. ", beside you" end
    end
    return s
end
-- "Last seen 3 days ago in the Barrens" from the met record's words
function C.Seen(text)
    if type(text) ~= "string" or text == "" then return nil end
    return text:sub(1, 1):upper() .. text:sub(2)
end
-- "29 November" from a time
function C.Day(at)
    at = tonumber(at)
    if not at or at <= 0 then return nil end
    local ok, s = pcall(date, "%d %B", at)
    if not ok or type(s) ~= "string" then return nil end
    return (s:gsub("^0", ""))
end
C.NUM = NUM
