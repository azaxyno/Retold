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

S.MOST = 3   -- strong evenings told at most
-- an evening that holds only these is a plain one: told in one places-and-times line
S.PLAIN = { whole = true, errands = true }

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

-- a count in words, never digits ("twice", "three times"); when the
-- writer's words are missing LW.Num gives digits, so then "many times"
local function TimesWord(n)
    n = tonumber(n) or 2
    if n <= 1 then return "once" end
    if n == 2 then return "twice" end
    local w = LW.Num(n)
    if type(w) ~= "string" or w:find("%d") then return "many times" end
    return w .. " times"
end
S.TimesWord = TimesWord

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
        function(c) return "Side by side, you saw " .. c.p .. " through to its end" end,
        function(c) return "The two of you walked " .. c.p .. " from one end to the other" end,
        function(c) return c.P .. " was a road you walked end to end together" end,
    },
    errands = {
        function(c) return "You ran errands together in " .. c.p end,
        function(c) return "Side by side, you worked through the errands of " .. c.p end,
        function(c) return "There were errands to run in " .. c.p .. ", and you ran them together" end,
        function(c) return c.P .. " kept you busy with small errands, and you shared them" end,
    },
}

-- One plain kind, told as one line (the places and times of a kind).
-- c.p / c.P one place; c.times in words; c.list the places named, c.rep
-- what repeats ("" or ", X more than once" or ", some of them more than once")
S.PLAIN_AGAIN = {
    whole = {
        function(c) return "You went through " .. c.p .. " together " .. c.times end,
        function(c) return "Together you saw " .. c.p .. " through to its end " .. c.times end,
        function(c) return c.P .. " was walked through together " .. c.times end,
    },
    errands = {
        function(c) return "You ran errands together in " .. c.p .. " " .. c.times end,
        function(c) return "Together you worked through the errands of " .. c.p .. " " .. c.times end,
        function(c) return "You were at the errands of " .. c.p .. " side by side " .. c.times end,
    },
}
S.PLAIN_MANY = {
    whole = {
        function(c) return "You went through " .. c.list .. " together" .. c.rep end,
        function(c) return "Together you saw " .. c.list .. " through" .. c.rep end,
        function(c) return "The two of you walked " .. c.list .. " end to end" .. c.rep end,
    },
    errands = {
        function(c) return "You ran errands together in " .. c.list .. c.rep end,
        function(c) return "Side by side, you worked through the errands of " .. c.list .. c.rep end,
        function(c) return "There were errands to run in " .. c.list .. ", and you ran them together" .. c.rep end,
    },
}
S.PLAIN_ORDER = { "whole", "errands" }
S.PLAIN_PLACES = 3   -- places named in one plain line, then "and other places besides"
S.PLAIN_OTHERS = "other places besides"
-- how a plain line joins after strong sentences: { lead, joiner }
S.JOIN = {
    { "Besides that", ", " },
    { "There were quieter evenings too", ": " },
    { "Other evenings were quieter", ", and " },
}
-- the same fact again, told short (a count in words)
S.REPEAT = {
    function(c) return "It was not the only night like it there." end,
    function(c) return "That happened there " .. c.times .. "." end,
    function(c) return "It went that way there " .. c.times .. "." end,
    function(c) return "There, the same night came round " .. c.times .. "." end,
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


-- When the next evening came, after the one before: two wordings, so the
-- same lead is never used twice in a row (their first words differ)
local function Later(a, b)
    local days = math.floor((b - a) / 86400 + 0.5)
    if ns.MetEvening(a) == ns.MetEvening(b) then return { "Later that night", "Before the night was out" } end
    if days <= 1 then return { "The next night", "On the next evening" } end
    if days == 2 then return { "Two nights later", "After two nights" } end
    if days <= 6 then return { "A few days later", "Some days on" } end
    if days <= 13 then return { "A week later", "About a week on" } end
    return { "Weeks later", "Some weeks on" }
end

-- words that start a sentence in lower case after "Two nights later, "
local LOWER = { You = true, It = true, Nobody = true, In = true, After = true, By = true, One = true, Your = true,
    Somewhere = true, Midnight = true, There = true, A = true, Among = true, The = true, Side = true, Together = true }
local function After(lead, sentence, joiner)
    local w = sentence:match("^(%a+)")
    if w and LOWER[w] then sentence = sentence:sub(1, 1):lower() .. sentence:sub(2) end
    return lead .. (joiner or ", ") .. sentence
end

-- The first word of a sentence as shown, in lower case
function S.Opener(text)
    local w = tostring(text or ""):match("^%W*(%a+)")
    return w and w:lower() or ""
end
-- A text as its sentences (a variant may hold two), joined by one space again
function S.Sentences(text)
    local out, from = {}, 1
    while true do
        local a = text:find("[%.!?] %u", from)
        if not a then break end
        out[#out + 1] = text:sub(from, a)
        from = a + 2
    end
    out[#out + 1] = text:sub(from)
    return out
end
-- The first candidate whose opener differs from the one before; if none does, the first
function S.Choose(cands, prevOpen)
    for i, c in ipairs(cands) do
        if S.Opener(c.text) ~= prevOpen then return c, i end
    end
    return cands[1], 1
end
-- A new told state (what a story has already said)
function S.NewTold()
    return { places = {}, pairs = {}, kinds = {}, lastPlace = nil, lastOpen = nil }
end
-- Add a text to the told lines. place/kind name what it tells (place nil when
-- it names none); force puts the place on the first sentence even when the
-- words do not hold it ("back there"). Returns the text.
function S.Push(st, text, place, kind, force)
    local given = false
    for _, s in ipairs(S.Sentences(text)) do
        local here
        if place and not given and (force or s:find(place, 1, true)) then here = place given = true end
        st.lines[#st.lines + 1] = { text = s, place = here, kind = kind, open = S.Opener(s) }
        st.told.lastOpen = S.Opener(s)
        if here then
            st.told.places[here] = true
            st.told.pairs[here .. "|" .. kind] = true
            st.told.lastPlace = here
        end
    end
    st.told.kinds[kind] = true
    return text
end

-- Variants of one group as candidates: variant order from seed, each with
-- the lead wordings that are not the lead just used (alts: a lead list or nil)
local function Cands(list, seed, c, alts, prevLead, joiner, usedVar)
    local use = alts
    if alts then
        use = {}
        for _, w in ipairs(alts) do if w ~= prevLead then use[#use + 1] = w end end
        if #use == 0 then use = alts end
    end
    local out = {}
    -- (a wording the same kind already used comes last, so two evenings of
    -- one kind are not told in the same words when there is another)
    for pass = 1, 2 do
        for v = 0, #list - 1 do
            local at = ((seed + v) % #list) + 1
            local taken = usedVar and usedVar[list[at]]
            if (pass == 1) ~= (taken and true or false) then
                local s = list[at](c) .. "."
                if use then
                    for _, w in ipairs(use) do out[#out + 1] = { text = After(w, s, joiner), lead = w, fn = list[at] } end
                else
                    out[#out + 1] = { text = s, fn = list[at] }
                end
            end
        end
    end
    return out
end
S.Cands = Cands

-- The strongest kinds of one time, in order
local function Ranked(kinds)
    local out = {}
    for _, k in ipairs(ns.moments.ORDER) do if kinds[k] then out[#out + 1] = k end end
    return out
end
local function IsPlain(r)
    for _, k in ipairs(r) do if not S.PLAIN[k] then return false end end
    return true
end

-- The short line under a name in the side list
local SHORT = { hardClear = "Beaten back, cleared anyway", longNight = "A long night together", talk = "Talked the whole way",
    shortHanded = "Short-handed, and won", keptGoing = "Kept going together", laugh = "Laughed the whole way",
    byTheFire = "Shared a fire", raidSave = "Kept each other standing", raidBreakthrough = "There when it fell at last",
    raidFullSet = "There for the last piece" }

-- "A", "A and B", "A, B and C", "A, B, C and other places besides"
local function ListOf(places)
    local n = #places
    local named = {}
    for i = 1, math.min(n, S.PLAIN_PLACES) do named[i] = places[i] end
    if n > S.PLAIN_PLACES then named[#named + 1] = S.PLAIN_OTHERS end
    if #named == 1 then return named[1] end
    return table.concat(named, ", ", 1, #named - 1) .. " and " .. named[#named]
end

-- { text, short, told, lines, stats } or nil when the runs tell no story yet.
-- opts.upTo (1.1.0): only the times together up to then (a companion's page
-- tells the letter's part this way, then adds the evenings after it).
-- 1.2: a plain evening (only "whole" or "errands") is never told one by one:
-- all of them become one places-and-times line per kind. Strong evenings
-- keep their sentence (at most S.MOST); two with the same place and kind
-- are one sentence and a short "again" tail. told is what the story has
-- said (places, place+kind pairs, last place, last opener) so the part
-- that follows (UI_CompanionWords.lua) never repeats it.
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
    local total = #evs
    local function PlaceOf(e) return e.t.where and The(e.t.where) or "the road" end
    local strong, plain = {}, {}
    for _, ev in ipairs(evs) do
        local list = IsPlain(byEv[ev].r) and plain or strong
        list[#list + 1] = ev
    end
    -- strong evenings: the first, then the strongest; the same place and
    -- kind is one group (told with its count), so it frees a slot
    local order, rest = {}, {}
    if strong[1] then order[1] = strong[1] end
    for i = 2, #strong do rest[#rest + 1] = strong[i] end
    table.sort(rest, function(x, y)
        local a, c = byEv[x].score, byEv[y].score
        if a ~= c then return a > c end
        return x < y
    end)
    for _, ev in ipairs(rest) do order[#order + 1] = ev end
    local groups, byKey = {}, {}
    for _, ev in ipairs(order) do
        local e = byEv[ev]
        local key = PlaceOf(e) .. "|" .. e.r[1]
        local g = byKey[key]
        if g then
            g.n = g.n + 1
            if ev < g.ev then g.ev = ev end
        elseif #groups < S.MOST then
            g = { ev = ev, n = 1 }
            byKey[key] = g
            groups[#groups + 1] = g
        end
    end
    table.sort(groups, function(x, y) return x.ev < y.ev end)

    local name = tostring(f.name or b.key or ""):match("^(%S+)") or "they"
    local pron = LW.Pron(f)
    local obj = LW.Obj(f)
    local poss = (f.sex == 2 and "his") or (f.sex == 3 and "her") or "their"
    local seed = Seed(tostring(b.key or name))
    local st = { lines = {}, told = S.NewTold() }
    local stats = { strong = #groups, plain = #plain, places = 0, openSwaps = 0, leadSwaps = 0 }
    local told = st.told
    local used, usedVar, prevAt, prevLead = {}, {}, nil, nil
    for i, g in ipairs(groups) do
        local e = byEv[g.ev]
        local place = PlaceOf(e)
        local c = { p = place, P = Cap(place), name = name, pron = pron, obj = obj, poss = poss,
            n = math.max(2, tonumber(e.t.wipes) or 2), few = e.t.few or 4 }
        -- a kind not told yet opens an evening (when the evening has another),
        -- and never the place+kind a sentence already holds
        local kinds = {}
        for _, k in ipairs(e.r) do if not S.PLAIN[k] then kinds[#kinds + 1] = k end end
        local first
        for _, k in ipairs(kinds) do if not used[k] and not told.pairs[place .. "|" .. k] then first = k break end end
        if not first then for _, k in ipairs(kinds) do if not told.pairs[place .. "|" .. k] then first = k break end end end
        first = first or kinds[1] or e.r[1]
        used[first] = true
        local second
        for _, k in ipairs(kinds) do if k ~= first and not used[k] and S.TAIL[k] then second = k break end end
        local list = S.MAIN[first]
        -- (the author 4 Dec: what turned you back is named when it did so again and
        -- again: a boss by what it is and its name, a pack by its kind)
        if first == "hardClear" and e.t.foe then
            c.foe, c.n = S.Foe(e.t.foe, e.t.foeBoss), e.t.foeN or c.n
            list = S.FOE
        end
        local alts = prevAt and Later(prevAt, e.t.at) or nil
        local cands = Cands(list, seed + i, c, alts, prevLead, nil, usedVar)
        local pick, idx = S.Choose(cands, told.lastOpen)
        if pick.fn then usedVar[pick.fn] = true end
        if idx > 1 then stats.openSwaps = stats.openSwaps + 1 end
        if alts and pick.lead ~= alts[1] then stats.leadSwaps = stats.leadSwaps + 1 end
        S.Push(st, pick.text, place, first)
        prevLead = pick.lead
        prevAt = e.t.at
        if g.n > 1 then
            -- the same place, the same moment, more than once: told, short
            local rc = { times = TimesWord(g.n) }
            local tails = {}
            for v = 0, #S.REPEAT - 1 do tails[#tails + 1] = { text = S.REPEAT[((seed + i + v) % #S.REPEAT) + 1](rc) } end
            S.Push(st, (S.Choose(tails, told.lastOpen)).text, nil, "repeat")
            stats.merged = (stats.merged or 0) + g.n - 1
        elseif second and #groups <= 2 then
            local tail = S.TAIL[second](c) .. "."
            if S.Opener(tail) ~= told.lastOpen then
                S.Push(st, tail, nil, second)
                used[second] = true
            end
        end
    end
    -- plain evenings: one line per kind, the places in the order of their first evening
    local byKind = {}
    for _, ev in ipairs(plain) do
        local e = byEv[ev]
        local k = e.r[1]
        local rec = byKind[k]
        if not rec then rec = { order = {}, count = {} } byKind[k] = rec end
        local place = PlaceOf(e)
        if not rec.count[place] then rec.order[#rec.order + 1] = place rec.count[place] = 0 end
        rec.count[place] = rec.count[place] + 1
    end
    local joined = false
    for _, k in ipairs(S.PLAIN_ORDER) do
        local rec = byKind[k]
        if rec then
            local c, list = { name = name }, nil
            local single
            if #rec.order == 1 then
                local place = rec.order[1]
                c.p, c.P = place, Cap(place)
                if rec.count[place] == 1 then list = S.MAIN[k]
                else list = S.PLAIN_AGAIN[k] c.times = TimesWord(rec.count[place]) end
                single = place
            else
                list = S.PLAIN_MANY[k]
                c.list = ListOf(rec.order)
                local again = {}
                for i = 1, math.min(#rec.order, S.PLAIN_PLACES) do
                    if rec.count[rec.order[i]] > 1 then again[#again + 1] = rec.order[i] end
                end
                c.rep = ""
                if #again == 1 then c.rep = ", " .. again[1] .. " more than once"
                elseif #again > 1 then c.rep = ", some of them more than once" end
                stats.places = stats.places + math.min(#rec.order, S.PLAIN_PLACES)
            end
            local cands
            if #st.lines > 0 and not joined then
                -- after strong sentences: no "next night" lead; a joining lead instead
                cands = {}
                local sentences = Cands(list, seed + #k, c, nil, nil)
                for v = 0, #S.JOIN - 1 do
                    local jn = S.JOIN[((seed + v) % #S.JOIN) + 1]
                    for _, s in ipairs(sentences) do cands[#cands + 1] = { text = After(jn[1], s.text, jn[2]) } end
                end
                joined = true
            else
                cands = Cands(list, seed + #k, c, nil, nil)
            end
            local pick, idx = S.Choose(cands, told.lastOpen)
            if idx > 1 then stats.openSwaps = stats.openSwaps + 1 end
            S.Push(st, pick.text, single, k)
            for _, p in ipairs(rec.order) do told.places[p] = true end
            if not single then told.lastPlace = nil end
        end
    end
    -- the short line: evenings counted before merging, at most S.MOST
    local nEv = math.min(total, S.MOST)
    local strongest
    for _, g in ipairs(groups) do
        local e = byEv[g.ev]
        local k = e.r[1]
        if ns.moments.BIG[k] and (not strongest or e.score > strongest.score) then strongest = { k = k, score = e.score } end
    end
    -- (no big moment: a fire shared still has its own short line)
    if not strongest then
        for _, g in ipairs(groups) do
            for _, k in ipairs(byEv[g.ev].r) do if k == "byTheFire" then strongest = { k = k } end end
        end
    end
    local short = (nEv == 2 and "Twice together") or (nEv > 2 and (Cap(LW.Num(nEv)) .. " times together")) or (strongest and SHORT[strongest.k]) or "Together on the road"
    local texts = {}
    for i, l in ipairs(st.lines) do texts[i] = l.text end
    return { text = table.concat(texts, " "), short = short, told = told, lines = st.lines, stats = stats }
end
