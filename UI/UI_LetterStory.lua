local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The story of you two (1.0, the author 4 Dec): a companion letter tells, in a
-- few sentences and in time order, how the bond grew: the evenings that
-- stood out, each by its strongest moment and where it happened. It is
-- worded here only, from the plain moments Bonds.lua keeps for each time
-- together (Features/People/Moments.lua). No boss names, no counts as
-- digits, no rez, save or loot. Openings vary by the moment and the
-- person, so two letters rarely start alike.
-- In character later: the same sentences hold no game terms; "wipes"
-- are already told as being turned back.
-- =========================================================

local LW = UI.letterWindow
local S = {}
LW.story = S

S.MOST = 3   -- evenings told at most

local function Cap(s) return LW.Cap(s) end
local function The(n) return LW.The(n) end

-- a small steady number from a name, so a person's letter keeps its words
local function Seed(s)
    local n = 0
    for i = 1, #s do n = (n * 31 + s:byte(i)) % 100003 end
    return n
end
local function Pick(list, seed) return list[(seed % #list) + 1] end
S.Seed, S.Pick = Seed, Pick

local function TimesWord(n)
    if n == 2 then return "twice" end
    return LW.Num(n) .. " times"
end

-- The opening sentence for a moment: fn(ctx) with ctx = { p = the place,
-- P = the place at a sentence's start, name, pron, obj, poss, n = wipes }
-- What beat you back, worded: "the trogg chief Oggleflint", "the Twilight Acolytes"
function S.Foe(foe, isBoss)
    if isBoss then
        local short = ns.BossWords and select(2, ns.BossWords(foe))
        local noun = short and short:match("(%a+)$")
        if short and not foe:lower():find(noun:lower(), 1, true) then return short .. " " .. foe end
        return foe
    end
    return "the " .. foe .. (foe:find("s$") and "" or "s")
end
S.FOE = {
    function(c) return Cap(c.foe) .. " turned you back " .. TimesWord(c.n) .. " in " .. c.p .. ", and you went in again together until it was done" end,
    function(c) return Cap(c.foe) .. " turned you back " .. TimesWord(c.n) .. " in " .. c.p .. ", and " .. c.name .. " stayed for every try" end,
}
S.MAIN = {
    hardClear = {
        function(c) return c.P .. " turned you back " .. TimesWord(c.n) .. ", and you went in again together until it was done" end,
        function(c) return "It took " .. LW.Num(c.n + 1) .. " tries at " .. c.p .. ", and " .. c.name .. " was there for every one" end,
        function(c) return "Nobody walked away from " .. c.p .. " when it turned you back, and in the end it fell quiet" end,
    },
    -- 1.1.0, a raid night (Repeats/RaidKeepsakes.lua): only these three
    raidSave = {
        function(c) return "In " .. c.p .. " one of you pulled the other back from the very edge" end,
        function(c) return "There was a moment in " .. c.p .. " when it was nearly over for one of you, and the other would not have it" end,
        function(c) return "Among all the company in " .. c.p .. ", it was " .. c.name .. " and you who kept each other standing" end,
    },
    raidBreakthrough = {
        function(c) return "A lord of " .. c.p .. " fell for the first time, after turning you all back, and " .. c.name .. " was beside you when it did" end,
        function(c) return "You and " .. c.name .. " were both there the night " .. c.p .. " gave way at last" end,
        function(c) return c.P .. " had turned you back before. The night it did not, " .. c.name .. " was there" end,
    },
    raidFullSet = {
        function(c) return "The last piece came to you in " .. c.p .. ", and " .. c.name .. " was there to see it" end,
        function(c) return c.name .. " was there in " .. c.p .. " the night your long gathering was finished" end,
    },
    longNight = {
        function(c) return c.P .. " took twice as long as it usually does, and " .. c.name .. " stayed for all of it" end,
        function(c) return "You spent most of a night in " .. c.p .. " together" end,
        function(c) return "It was a long, slow night in " .. c.p .. ", and " .. c.name .. " saw it through with you" end,
    },
    talk = {
        function(c) return "In " .. c.p .. " you two talked more than you fought" end,
        function(c) return "You talked the whole way through " .. c.p end,
        function(c) return "By the end of " .. c.p .. " you knew more about " .. c.obj .. " than " .. c.poss .. " name" end,
    },
    shortHanded = {
        function(c) return "You finished " .. c.p .. " with only " .. LW.Num(c.few) .. " of you" end,
        function(c) return c.P .. " fell to a short-handed party, " .. LW.Num(c.few) .. " of you against all of it" end,
    },
    keptGoing = {
        function(c) return "After " .. c.p .. " you didn't part ways, and kept going together" end,
        function(c) return c.P .. " wasn't the end of the night: you went on together" end,
    },
    laugh = {
        function(c) return "You laughed your way through " .. c.p end,
        function(c) return c.P .. " was more laughter than fighting" end,
    },
    midnight = {
        function(c) return "You were still in " .. c.p .. " together past midnight" end,
        function(c) return "Midnight found you both still in " .. c.p end,
    },
    -- 1.1.0: a fire shared (Dev/COMPANION_COPY_1.10.md, 3a)
    byTheFire = {
        function(c) return "You shared a fire with " .. c.name .. " in " .. c.p end,
        function(c) return "There was a fire in " .. c.p .. ", and " .. c.name .. " sat down at it with you" end,
        function(c) return "In " .. c.p .. " you and " .. c.name .. " let the fire burn low together" end,
        function(c) return "You and " .. c.name .. " stopped by a fire in " .. c.p .. " and were in no hurry to leave" end,
        function(c) return "Somewhere in " .. c.p .. " there was a fire, and room at it for both of you" end,
    },
    names = { function(c) return "Somewhere in " .. c.p .. " you two were on first names" end },
    emotes = { function(c) return "In " .. c.p .. " there were waves and bows between you" end },
    levelUp = { function(c) return "One of you came out of " .. c.p .. " stronger than you went in" end },
    firstClear = { function(c) return "It was your first time through " .. c.p .. ", and " .. c.name .. " was there" end },
    whole = {
        function(c) return "You went through " .. c.p .. " together" end,
        function(c) return "You saw " .. c.p .. " through together" end,
    },
    errands = {
        function(c) return "You ran errands together in " .. c.p end,
        function(c) return "You worked through the errands of " .. c.p .. " side by side" end,
    },
}

-- A second moment the same time, as a short sentence of its own
S.TAIL = {
    hardClear = function(c) return "It turned you back " .. TimesWord(c.n) .. " before it was done" end,
    raidSave = function() return "One of you pulled the other back from the edge" end,
    raidBreakthrough = function() return "A lord fell there for the first time that night" end,
    raidFullSet = function() return "Your long gathering was finished that night" end,
    longNight = function() return "It took twice as long as it usually does" end,
    talk = function() return "You talked most of the way" end,
    shortHanded = function(c) return "There were only " .. LW.Num(c.few) .. " of you" end,
    keptGoing = function() return "Afterwards you kept going together" end,
    laugh = function() return "There was a lot of laughing" end,
    midnight = function() return "It ran well past midnight" end,
    names = function() return "By the end you were on first names" end,
    emotes = function() return "There were waves and bows between you" end,
    levelUp = function() return "One of you came out of it stronger" end,
    byTheFire = function() return "Afterwards you sat by a fire a while" end,
}

-- When the next evening came, after the one before
local function Later(a, b)
    local days = math.floor((b - a) / 86400 + 0.5)
    if ns.MetEvening(a) == ns.MetEvening(b) then return "Later that night" end
    if days <= 1 then return "The next night" end
    if days == 2 then return "Two nights later" end
    if days <= 6 then return "A few days later" end
    if days <= 13 then return "A week later" end
    return "Weeks later"
end

-- words that start a sentence in lower case after "Two nights later, "
local LOWER = { You = true, It = true, Nobody = true, In = true, After = true, By = true, One = true, Your = true,
    Somewhere = true, Midnight = true, There = true, A = true, Among = true, The = true }
local function After(lead, sentence)
    local w = sentence:match("^(%a+)")
    if w and LOWER[w] then sentence = sentence:sub(1, 1):lower() .. sentence:sub(2) end
    return lead .. ", " .. sentence
end

-- The strongest kinds of one time, in order
local function Ranked(kinds)
    local out = {}
    for _, k in ipairs(ns.moments.ORDER) do if kinds[k] then out[#out + 1] = k end end
    return out
end

-- The short line under a name in the side list
local SHORT = { hardClear = "Beaten back, cleared anyway", longNight = "A long night together", talk = "Talked the whole way",
    shortHanded = "Short-handed, and won", keptGoing = "Kept going together", laugh = "Laughed the whole way",
    byTheFire = "Shared a fire", raidSave = "Kept each other standing", raidBreakthrough = "There when it fell at last",
    raidFullSet = "There for the last piece" }

-- { text, short } or nil when the runs tell no story yet.
-- opts.upTo (1.1.0): only the times together up to then (a companion's page
-- tells the letter's part this way, then adds the evenings after it)
function LW.Story(f, opts)
    local b = f and f.bond
    if type(b) ~= "table" or type(b.times) ~= "table" or not ns.moments then return nil end
    local upTo = opts and tonumber(opts.upTo)
    -- one entry per evening: its time with the strongest moments
    local byEv, evs = {}, {}
    for _, t in ipairs(b.times) do
        local r = Ranked(t.kinds or {})
        if r[1] and (not upTo or (tonumber(t.at) or 0) <= upTo) then
            local ev = ns.MetEvening(t.at)
            local cur = byEv[ev]
            local score = #r + (ns.moments.BIG[r[1]] and 10 or 0)
            if not cur then
                byEv[ev] = { t = t, r = r, score = score }
                evs[#evs + 1] = ev
            elseif score > cur.score then
                cur.t, cur.r, cur.score = t, r, score
            end
        end
    end
    if #evs == 0 then return nil end
    table.sort(evs)
    -- too many evenings: the first, then the strongest
    if #evs > S.MOST then
        local keep, rest = { evs[1] }, {}
        for i = 2, #evs do rest[#rest + 1] = evs[i] end
        table.sort(rest, function(x, y) return byEv[x].score > byEv[y].score end)
        for i = 1, S.MOST - 1 do keep[#keep + 1] = rest[i] end
        table.sort(keep)
        evs = keep
    end
    local name = tostring(f.name or b.key or ""):match("^(%S+)") or "they"
    local pron = LW.Pron(f)
    local obj = LW.Obj(f)
    local poss = (f.sex == 2 and "his") or (f.sex == 3 and "her") or "their"
    local seed = Seed(tostring(b.key or name))
    local parts, prev, used = {}, nil, {}
    for i, ev in ipairs(evs) do
        local e = byEv[ev]
        local place = e.t.where and The(e.t.where) or "the road"
        local c = { p = place, P = Cap(place), name = name, pron = pron, obj = obj, poss = poss,
            n = math.max(2, tonumber(e.t.wipes) or 2), few = e.t.few or 4 }
        -- (a moment already told opens no second evening, when another can)
        local at = 1
        for j, k in ipairs(e.r) do if not used[k] then at = j break end end
        local first = e.r[at]
        used[first] = true
        local second
        for _, k in ipairs(e.r) do if not used[k] and S.TAIL[k] then second = k break end end
        if second then used[second] = true end
        -- (the author 4 Dec: what turned you back is named when it did so again and
        -- again: a boss by what it is and its name, a pack by its kind)
        local s
        if first == "hardClear" and e.t.foe then
            c.foe, c.n = S.Foe(e.t.foe, e.t.foeBoss), e.t.foeN or c.n
            s = Pick(S.FOE, seed + i)(c)
        else
            s = Pick(S.MAIN[first], seed + i)(c)
        end
        s = s .. "."
        -- (a second moment of the same time, when few evenings are told)
        if second and #evs <= 2 then s = s .. " " .. S.TAIL[second](c) .. "." end
        if prev then s = After(Later(prev, e.t.at), s) end
        parts[#parts + 1] = s
        prev = e.t.at
    end
    local strongest
    for _, ev in ipairs(evs) do
        local k = byEv[ev].r[1]
        if ns.moments.BIG[k] and (not strongest or byEv[ev].score > strongest.score) then strongest = { k = k, score = byEv[ev].score } end
    end
    -- (no big moment: a fire shared still has its own short line)
    if not strongest then
        for _, ev in ipairs(evs) do
            for _, k in ipairs(byEv[ev].r) do if k == "byTheFire" then strongest = { k = k } end end
        end
    end
    local short = (#evs == 2 and "Twice together") or (#evs > 2 and (Cap(LW.Num(#evs)) .. " times together")) or (strongest and SHORT[strongest.k]) or "Together on the road"
    return { text = table.concat(parts, " "), short = short }
end
