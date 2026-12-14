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
        ok = ok and not aside[story.runId and BaseRun(story.runId) or story.id] and not Rc.dry[story.id]
        local ended = ok and (tonumber(story.endTime) or tonumber(story.lastSeen) or tonumber(story.startTime))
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
    for _, c in ipairs(cands) do
        if c.gold == gold then top[#top + 1] = c end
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
    local drawn = {}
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
        local cands = {}
        for _, m in ipairs(list) do
            if MemoryMay(m, st, now, o, false, x.b.story) then
                local score = ((W[m.tier] or 1) + math.min(tonumber(m.score) or 0, 10) * RECALL.weight.score) * Rc.Taste(st, m.kind)
                if o.person and m.kind == "person" then score = score + 10 end
                cands[#cands + 1] = { m = m, score = score, gold = m.tier == "gold" }
            end
        end
        local best = Pick(cands, rand)
        if best then return best, x.b.story, size end
    end
    if o.preview then return nil end
    -- the fallback: a gold memory last shown long ago, from the same books
    for _, x in ipairs(drawn) do
        for _, m in ipairs(Memories(x.b, x.o)) do
            if MemoryMay(m, st, now, o, true, x.b.story) then return m, x.b.story, size, true end
        end
    end
    return nil
end

function Rc.Draw(shelf, st, now, o)
    local m, story, size, again = DrawOnce(shelf, st, now, o)
    if Rc.ShapeNote then Rc.ShapeNote() end
    return m, story, size, again
end
