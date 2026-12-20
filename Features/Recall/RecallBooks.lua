local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.1.0): which books, the rests and the draw
--
--   Rc.Shelf(now, st) -> { { story, age }, ... }   the books that can be
--        remembered now, oldest first. Its length is E.
--   Rc.Draw(shelf, st, now, o) -> memory, story, pool size   or nil
--
-- A book can be remembered when it is this character's own (its owner,
-- else its recorder; a book nobody can place is nobody's), a dungeon or
-- an open-world book, its run ended three days ago or more, it is not the
-- example, not a simulated run, not set aside by the player, and its run
-- is counted once (a friend's copy of a run already on the shelf is
-- skipped; a shared book of a run the player was not in gives nothing).
--
-- The draw reads at most three books: one by weight (older books and
-- books that fit the moment weigh more), its best memory that passes
-- every rest; else the next book. When all three give nothing, one more
-- pass may show a gold memory last shown long ago. Then silence.
-- The same character, the same day, the same count: the same pick.
--
-- Never repeating, at every size of shelf (RECALL.rest):
--   the same book not within 7 days, at most 3 memories of a book in 30
--   days, the same memory not within 60 days (gold: 21, fallback only),
--   never the same kind twice running, never the same person within 3
--   days, and with two books or more never the same book twice running.
-- =========================================================
local RECALL = ns.RECALL
local Rc = ns.recall

Rc.dry = {}         -- books that gave nothing this session
Rc.cache = {}       -- a book's memories, read once a session
Rc.previewSeen = {} -- memories the Preview button showed this session (never saved); it walks the shelf

-- What was read is read anew after the shelf changes
function Rc.Reset()
    Rc.dry, Rc.cache = {}, {}
    Rc.shapes = {}      -- (1.3, RecallShape.lua) the writer's reading of each run
end
ns.Listen("shelfChanged", Rc.Reset)
ns.Listen("storyAdded", Rc.Reset)

local function BaseRun(id)
    id = tostring(id or "")
    return id:match("^(%d+_%d+)") or id
end

local function PlayerWasThere(story, me)
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        if type(p) == "table" and ns.SameCharacter(p.name, me) then return true end
    end
    return false
end

-- Is this book of a run the player was in? A book that names no party
-- counts as the player's own; a friend's copy of a run they were not in
-- does not (Rc.Shelf and Rc.SavedBooks)
function Rc.WasThere(story, me)
    if type(story) ~= "table" then return false end
    if type(story.participants) ~= "table" or #story.participants == 0 then return true end
    return PlayerWasThere(story, me)
end

-- (anyAge: books too young to be remembered yet are on it too; only a
-- tester command or the key asks for that)
function Rc.Shelf(now, st, anyAge)
    local me = ns.Me()
    local out, byRun = {}, {}
    Rc.booksWith = {}
    if not me or type(RetoldDB) ~= "table" then return out end
    -- a book set aside takes its run with it (a friend's copy of it too)
    local aside = {}
    for _, story in ipairs(type(RetoldDB.stories) == "table" and RetoldDB.stories or {}) do
        if type(story) == "table" and st and st.barred[story.id] then aside[story.runId and BaseRun(story.runId) or story.id] = true end
    end
    for _, story in ipairs(type(RetoldDB.stories) == "table" and RetoldDB.stories or {}) do
        local ok = type(story) == "table" and story.id and not story.example
        local owner = ok and ns.OwnerOf(story)
        ok = ok and owner and ns.SameCharacter(owner, me)
        ok = ok and (story.kind == "dungeon" or story.kind == "world")
        ok = ok and not tostring(story.runId or ""):find("^sim_") and not story.isSimulated
        -- (1.4, Recall 2.0, noticed 637) a living volume's book is never read
        -- as a road book: its moments are told only by their own kinds
        -- (RecallRoad.lua), and only while the chronicler is on. A volume
        -- grows, so it counts from its first day; each moment keeps its own age.
        ok = ok and (story.volumeId == nil or (Rc.On and Rc.On() and ns.VolumeOf and ns.VolumeOf(story.volumeId) ~= nil))
        ok = ok and not aside[story.runId and BaseRun(story.runId) or story.id] and not Rc.dry[story.id]
        local ended = ok and (story.volumeId ~= nil and tonumber(story.startTime)
            or tonumber(story.endTime) or tonumber(story.lastSeen) or tonumber(story.startTime))
        ok = ok and ended and (anyAge or now - ended >= RECALL.minAge)
        -- a book of a run the player was not in (a friend's gift, a copy)
        -- holds nobody's memory of theirs
        if ok and not Rc.WasThere(story, me) then ok = false end
        if ok then
            local run = story.runId and BaseRun(story.runId) or story.id
            local had = byRun[run]
            if not had then
                byRun[run] = #out + 1
                out[#out + 1] = { story = story, age = now - ended }
            elseif out[had].story.shared and not story.shared then
                -- the player's own book of a run stands before a friend's copy of it
                out[had] = { story = story, age = now - ended }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.age ~= b.age then return a.age > b.age end
        return tostring(a.story.id) < tostring(b.story.id)
    end)
    for _, b in ipairs(out) do
        for _, p in ipairs(type(b.story.participants) == "table" and b.story.participants or {}) do
            if type(p) == "table" and type(p.name) == "string" then
                local k = p.name:lower()
                Rc.booksWith[k] = (Rc.booksWith[k] or 0) + 1
            end
        end
    end
    return out
end

-- A steady run of numbers from a seed
local function Rng(seed)
    local s = (Rc.Hash(seed) % 2147483646) + 1
    return function()
        s = (s * 16807) % 2147483647
        return s / 2147483647
    end
end

local function HasPerson(story, name)
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        if type(p) == "table" and ns.SameCharacter(p.name, name) then return true end
    end
    return false
end

-- Who is in the party now, and where the player stands
local function Moment()
    local here = { party = {} }
    if ns.ForEachGroupUnit and ns.GetUnitFullName then
        pcall(ns.ForEachGroupUnit, function(unit)
            local name = ns.GetUnitFullName(unit)
            if type(name) == "string" then here.party[#here.party + 1] = name end
        end)
    end
    local zone = GetRealZoneText and ns.SafeStr(GetRealZoneText()) or nil
    here.zone = zone and zone:lower() or nil
    return here
end

local function BookMay(b, st, now, o, E)
    local id = b.story.id
    if o.preview then return true end
    if o.person and not HasPerson(b.story, o.person) then return false end
    local k = st.books[id]
    if k and k.at and now - k.at < RECALL.rest.book then return false end
    local n = 0
    for _, t in ipairs(k and type(k.month) == "table" and k.month or {}) do
        if now - t < RECALL.rest.budgetSpan then n = n + 1 end
    end
    if n >= RECALL.rest.budget then return false end
    if E >= 2 and o.last and o.last.storyId == id then return false end
    return true
end

-- Can this memory be said in its short form (a flight)? With the book
-- at hand the real words are tried; without it, a first guess.
function Rc.CanShort(m, story, now)
    if story and Rc.Word then
        local ok, w = pcall(Rc.Word, m, story, "flight", nil, now or time(), m.key)
        return ok and type(w) == "table" and w.short ~= nil
    end
    if m.quote then return #tostring(m.text) + 2 <= RECALL.shortMax - 30 end
    return ns.BankLines("recall", tostring(m.group) .. ".short", m.facts) ~= nil
end

local function MemoryMay(m, st, now, o, fallback, story)
    -- (1.4, Recall 2.0) a banter never on a flight (two voices need room);
    -- a marathon only at a reunion (A-Q7: the campfire leaves it out)
    if m.banter or m.text2 then
        if o.short or o.trigger == "flight" then return false end
    end
    if Rc.On and Rc.On() and m.kind == "marathon" and not o.person then return false end
    if o.short and not Rc.CanShort(m, story, now) then return false end
    if not ns.BankLines("recall", m.group, m.facts) then return false end
    -- what the kind knows of it now (a find long gone, not worth the telling, is dropped)
    local def = Rc.kinds[m.kind]
    if def and def.live and story then
        local ok, g = pcall(def.live, m, story)
        if ok and g == false then return false end
    end
    if o.preview then return not Rc.previewSeen[m.key] end
    if o.last and o.last.kind == m.kind then return false end
    if m.person then
        local at = st.people[tostring(Rc.Hash(m.person:lower()))]
        if at and now - at < RECALL.rest.person and not (o.person and ns.SameCharacter(o.person, m.person)) then return false end
    end
    local s = st.seen[m.key]
    if fallback then
        return m.tier == "gold" and s ~= nil and s.at ~= nil and now - s.at >= RECALL.rest.gold
    end
    if s and s.at then
        local rest = s.out == "cut" and RECALL.rest.cut or RECALL.rest.memory
        if now - s.at < rest then return false end
    end
    return true
end

local function Memories(b, o)
    local story = b.story
    local key = tostring(story.id) .. "|" .. tostring(o.person or "") .. "|" .. tostring(o.personRole or "")
    if not Rc.cache[key] then
        local run = ns.StoryRun and ns.StoryRun(story) or nil
        local ok, list = pcall(Rc.Read, story, run, o)
        Rc.cache[key] = ok and list or {}
        if not ok then ns.Debug("error", "memories of a book: " .. tostring(list)) end
    end
    return Rc.cache[key]
end

-- Among the memories of a book that may be shown: the highest tier
-- first, and of it a draw weighted by score among the best RECALL.pickTop
-- (equal memories take turns instead of the same one winning every time).
-- The same seed gives the same pick.
RECALL.pickTop = 3

-- (1.4, Recall 2.0, A-Q5) a memory's rank in the draw: 2 the moments a
-- player remembers (a fall with its hook, a banter, an owning-up, a close
-- call, a clutch win, a lord who turned you back and fell), 0 the true but
-- flat ones (plain gear, a feat), 1 the rest. Only with the chronicler on.
RECALL.prio = {
    high = { fell = true, banter = true, owned = true, clutch = true, closest = true },
    highGroups = { ["fall.hook"] = true, ["wall.won"] = true, ["wall.won.clean"] = true, ["wall.won.tries"] = true, ["wall.won.talk"] = true },
    boost = 1.5,
    -- (1.4, Round C) the kinds a silver tier makes a weak quote (Pick)
    weakQuote = { quote = true, banter = true },
}
function Rc.Prio(m)
    if not (Rc.On and Rc.On()) then return 1 end
    if m.filler then return 0 end
    local P = RECALL.prio
    if P.high[m.kind] or P.highGroups[m.group] then
        -- (a friend's fall is told plain when the log gives no hook: no lift)
        if m.kind == "fell" and not (m.facts and m.facts.hook) then return 1 end
        return 2
    end
    return 1
end

-- (1.4, Neon sign-off B7, B8) the low filler: a great foe's canned words,
-- a companion's plain stay with no line of theirs, loot left on a body that
-- was no lord. With the chronicler on (not a reunion) it is drawn last of
-- all, and only on a shelf under RECALL.fillerShelf books: on a fuller
-- shelf a draw that finds nothing else says nothing.
RECALL.fillerShelf = 5
function Rc.LowFiller(m)
    if m.kind == "world" then return true end
    if m.kind == "companion" then return not m.quote and m.tier ~= "gold" end
    if m.kind == "left" then return not m.lord end
    -- (1.4, Round C) a stranger's blessing on the road; a friend's food or
    -- drink in a dungeon that answered no ask and saved nobody
    if m.kind == "road_buff" then return true end
    if m.kind == "help" then return m.facts and m.facts.friend or false end
    return false
end

local function Pick(cands, rand)
    if #cands == 0 then return nil end
    -- a reunion's own person memory is never left to chance or to tier
    local own
    for _, c in ipairs(cands) do
        if c.score >= 10 and (not own or c.score > own.score) then own = c end
    end
    if own then return own.m end
    local gold = false
    for _, c in ipairs(cands) do if c.gold then gold = true break end end
    local top = {}
    local lifted = false
    for _, c in ipairs(cands) do
        if c.gold == gold then
            top[#top + 1] = c
            if (c.prio or 1) >= 1 then lifted = true end
        end
    end
    -- (1.4, Round C) a silver quote or banter never wins over a fact of the
    -- same book when both may show: the fact is drawn (gold quotes lead)
    if not gold and Rc.On and Rc.On() then
        local fact, quotes = false, 0
        for _, c in ipairs(top) do
            if RECALL.prio.weakQuote[c.m.kind] then quotes = quotes + 1
            elseif not c.m.quote and (c.prio or 1) >= 1 then fact = true end
        end
        if fact and quotes > 0 then
            local keep = {}
            for _, c in ipairs(top) do if not RECALL.prio.weakQuote[c.m.kind] then keep[#keep + 1] = c end end
            top = keep
            Rc.factOverQuote = true
        end
    end
    -- (1.4) the flat ones only when nothing better stands beside them
    if lifted then
        local keep = {}
        for _, c in ipairs(top) do if (c.prio or 1) >= 1 then keep[#keep + 1] = c end end
        top = keep
    end
    table.sort(top, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return tostring(a.m.key) < tostring(b.m.key)
    end)
    local n = math.min(#top, RECALL.pickTop)
    local total = 0
    for i = 1, n do total = total + top[i].score end
    local r = rand() * total
    for i = 1, n do
        r = r - top[i].score
        if r <= 0 then return top[i].m end
    end
    return top[n].m
end
Rc.PickForTest = Pick   -- (for the harness)

-- Why a real draw found nothing, in counts only (for the debug log):
-- books on the shelf, books resting, memories resting or already shown
function Rc.DryWhy(shelf, st, now, o)
    local E, rested, mems, mayNot, words = #shelf, 0, 0, 0, 0
    for _, b in ipairs(shelf) do
        if not BookMay(b, st, now, o, E) then rested = rested + 1 end
        for _, m in ipairs(Memories(b, o)) do
            mems = mems + 1
            if not ns.BankLines("recall", m.group, m.facts) then words = words + 1
            elseif not MemoryMay(m, st, now, o, false, b.story) then mayNot = mayNot + 1 end
        end
    end
    return string.format("books=%d resting=%d memories=%d resting or shown=%d no words=%d day.none=%s",
        E, rested, mems, mayNot, words, tostring(st.day and st.day.none or false))
end

-- (1.3) A Preview walks the shelf until a book gives a memory. Reading a
-- book's shape costs a few milliseconds, so one click reads the shapes of
-- at most this many books; the next click goes on from there (what was
-- read is kept for the session). Only while the chronicler is on: off,
-- no shape is read and the walk is the 1.2.0 walk.
RECALL.previewWalk = 12

local function DrawOnce(shelf, st, now, o)
    local E = #shelf
    local rand = Rng(o.seed)
    local here = Moment()
    local W = RECALL.weight
    local pool = {}
    for i, b in ipairs(shelf) do
        if BookMay(b, st, now, o, E) then
            -- older books weigh more: evenly from the oldest to the newest
            local w = E > 1 and (W.oldest - (W.oldest - W.newest) * (i - 1) / (E - 1)) or 1
            for _, name in ipairs(here.party) do
                if not ns.SameCharacter(name, ns.Me()) and HasPerson(b.story, name) then w = w * W.reunion break end
            end
            local place = tostring(b.story.instanceName or b.story.zone or ""):lower()
            local land = tostring(b.story.zone or ""):lower():match("^(.-)%s+%-%s+") or tostring(b.story.zone or ""):lower()
            if here.zone and (here.zone == place or here.zone == land) then w = w * W.zone end
            pool[#pool + 1] = { b = b, w = w }
        end
    end
    local size = #pool
    -- a reunion: the newest shared book tells of the last time, the
    -- oldest of the first
    if o.person and size > 0 then
        local newest, oldest = pool[1], pool[1]
        for _, x in ipairs(pool) do
            if x.b.age < newest.b.age then newest = x end
            if x.b.age > oldest.b.age then oldest = x end
        end
        newest.role, newest.w = "last", newest.w * W.reunion
        if oldest ~= newest then oldest.role, oldest.w = "first", oldest.w * W.reunion end
    end
    local drawn, deferred = {}, {}
    -- (the Preview button walks the whole shelf: it may read every book before it runs dry)
    if o.walked == nil then o.walked = { n = 0 } end
    for _ = 1, o.preview and #pool or RECALL.draws do
        if #pool == 0 then break end
        if o.preview and o.walked and o.walked.n >= RECALL.previewWalk then break end
        local total = 0
        for _, x in ipairs(pool) do total = total + x.w end
        local r, at = rand() * total, #pool
        for i, x in ipairs(pool) do
            r = r - x.w
            if r <= 0 then at = i break end
        end
        local x = table.remove(pool, at)
        drawn[#drawn + 1] = x
        local oo = o
        if x.role then
            oo = setmetatable({ personRole = x.role }, { __index = o })
        end
        x.o = oo
        local readBefore = Rc.shapeCost and Rc.shapeCost.books or 0
        local list = Memories(x.b, oo)
        if o.walked then o.walked.n = o.walked.n + ((Rc.shapeCost and Rc.shapeCost.books or 0) - readBefore) end
        if #list == 0 and not o.person then Rc.dry[x.b.story.id] = true end
        local cands, flat, strangers, low = {}, {}, {}, {}
        local on = Rc.On and Rc.On()
        for _, m in ipairs(list) do
            if MemoryMay(m, st, now, o, false, x.b.story) then
                local score = ((W[m.tier] or 1) + math.min(tonumber(m.score) or 0, 10) * RECALL.weight.score) * Rc.Taste(st, m.kind)
                if o.person and m.kind == "person" then score = score + 10 end
                local prio = Rc.Prio(m)
                if prio >= 2 then score = score * RECALL.prio.boost end
                local c = { m = m, score = score, gold = m.tier == "gold", prio = prio }
                -- (1.4, A-Q5) a one-run stranger waits until no better-known
                -- memory is left in the books read; a flat one waits too
                if on and not o.person and Rc.LowFiller(m) then low[#low + 1] = c
                elseif on and not o.person and m.fam == 3 then strangers[#strangers + 1] = c
                elseif on and not o.person and prio == 0 then flat[#flat + 1] = c
                else cands[#cands + 1] = c end
            end
        end
        local best = Pick(cands, rand)
        if best then return best, x.b.story, size end
        if #flat > 0 and not deferred.flat then deferred.flat = { m = Pick(flat, rand), story = x.b.story } end
        if #strangers > 0 and not deferred.stranger then deferred.stranger = { m = Pick(strangers, rand), story = x.b.story } end
        if #low > 0 and not deferred.low then deferred.low = { m = Pick(low, rand), story = x.b.story } end
    end
    -- (1.4) nothing better in the books read: the flat one, then the stranger,
    -- then (a small shelf only) the low filler
    local small = E < RECALL.fillerShelf
    local d = deferred.flat or deferred.stranger or (small and deferred.low) or nil
    if d and d.m then return d.m, d.story, size end
    if deferred.low and not small then
        ns.Debug("recall", string.format("silence over filler: only a %s on a shelf of %d books", tostring(deferred.low.m and deferred.low.m.kind), E))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("memory silence over filler", tostring(deferred.low.m and deferred.low.m.kind)) end
    end
    if o.preview then return nil end
    -- the fallback: a gold memory last shown long ago, from the same books
    -- (never the low filler on a full shelf)
    local onNow = Rc.On and Rc.On()
    for _, x in ipairs(drawn) do
        for _, m in ipairs(Memories(x.b, x.o)) do
            if MemoryMay(m, st, now, o, true, x.b.story) and not (onNow and not o.person and not small and Rc.LowFiller(m)) then
                return m, x.b.story, size, true
            end
        end
    end
    return nil
end

-- ---------------------------------------------------------
-- (1.4, Recall 2.0, A-Q9 with the addendum) a reunion climbs a ladder
-- over EVERY book shared with them and their moments of the solo road,
-- and says the highest rung that is not resting:
--   1 the road: they helped settle a grudge, raised you, saved you
--   2 a shared ordeal (a lord who turned you back and fell after), a
--     banter or an owning-up of theirs, an extreme close call
--   3 a close call, or a find (theirs, or one you also wanted)
--   4 their fall with the blow's hook (never a hook told in the last
--     RECALL.rest.hook)
--   5 the long night, the many roads
--   6 the plain first or last road, only when nothing above may be said
-- The rungs are read in RecallCompanions.lua (Rc.RungsOf, Rc.RoadRungs);
-- every rest holds as ever (the book's, the memory's, the kind's).
-- Within a rung the seeded draw picks, the same seed the same pick.
-- ---------------------------------------------------------
local function HookFree(m, st, now)
    if not m.hookKey then return true end
    for i = #st.log, 1, -1 do
        local e = st.log[i]
        if e.hook == m.hookKey and now - (tonumber(e.at) or 0) < RECALL.rest.hook then return false end
    end
    return true
end
Rc.HookFree = HookFree

function Rc.LadderDraw(shelf, st, now, o)
    local E = #shelf
    local rand = Rng(o.seed .. ":ladder")
    local books = {}
    for _, b in ipairs(shelf) do
        if HasPerson(b.story, o.person) then books[#books + 1] = b end
    end
    local rungs = {}
    local function Offer(m, story)
        if not (m and m.rung) then return end
        if not MemoryMay(m, st, now, o, false, story) then return end
        if not o.preview and not HookFree(m, st, now) then return end
        rungs[m.rung] = rungs[m.rung] or {}
        table.insert(rungs[m.rung], { m = m, story = story })
    end
    -- (the road's own moments: no book, no book's rest)
    if Rc.RoadRungs then
        local ok, list = pcall(Rc.RoadRungs, o.person, now)
        for _, x in ipairs(ok and type(list) == "table" and list or {}) do Offer(x.m, x.story) end
    end
    -- the books: the newest says the last road, the oldest the first
    local newest, oldest
    for _, b in ipairs(books) do
        if not newest or b.age < newest.age then newest = b end
        if not oldest or b.age > oldest.age then oldest = b end
    end
    local places = {}
    for _, b in ipairs(books) do places[Rc.Place(b.story):lower()] = true end
    local nPlaces = 0
    for _ in pairs(places) do nPlaces = nPlaces + 1 end
    local pool = 0
    for _, b in ipairs(books) do
        if BookMay(b, st, now, o, E) then
            pool = pool + 1
            local role = (b == newest and "ladder.last") or (b == oldest and "ladder.first") or "ladder"
            local oo = setmetatable({ personRole = role, ladderBooks = #books, ladderPlaces = nPlaces }, { __index = o })
            for _, m in ipairs(Memories(b, oo)) do Offer(m, b.story) end
        end
    end
    for r = 1, 6 do
        local list = rungs[r]
        if list and #list > 0 then
            table.sort(list, function(a, b) return tostring(a.m.key) < tostring(b.m.key) end)
            local x = list[math.min(#list, math.floor(rand() * #list) + 1)]
            ns.Debug("recall", string.format("reunion ladder: rung %d (%d there, %d shared books, %d may be read)", r, #list, #books, pool))
            return x.m, x.story, pool
        end
    end
    ns.Debug("recall", string.format("reunion ladder: nothing (%d shared books, %d may be read)", #books, pool))
    return nil
end

function Rc.Draw(shelf, st, now, o)
    if o.person and Rc.On and Rc.On() then
        local m, story, size = Rc.LadderDraw(shelf, st, now, o)
        if Rc.ShapeNote then Rc.ShapeNote() end
        return m, story, size
    end
    Rc.factOverQuote = nil
    local m, story, size, again = DrawOnce(shelf, st, now, o)
    if Rc.ShapeNote then Rc.ShapeNote() end
    -- (1.4, Round C) what the draw chose, for the next logout: its kind, its
    -- tier and what was happening around a quote; or that the book's quotes
    -- were all weaker than one of its facts
    if m and not o.preview then
        local what = string.format("%s, %s, anchor %s", tostring(m.kind), tostring(m.tier), m.anchor and tostring(m.anchor.kind) or "none")
        ns.Debug("recall", "drawn: " .. what)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("memory drawn", what) end
        if Rc.factOverQuote and not m.quote then
            ns.Debug("recall", "no quote passed, fact shown (" .. tostring(m.kind) .. ")")
            if ns.SelfCheckSeen then ns.SelfCheckSeen("memory fact over quote", tostring(m.kind)) end
        end
    end
    return m, story, size, again
end
