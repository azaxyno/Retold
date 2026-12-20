local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES FROM OLD BOOKS (1.1.0): the engine
-- In a quiet moment Retold shows ONE short true memory from one of the
-- player's own old books. This file holds every number of it (RECALL),
-- what it keeps so nothing repeats, and the way in:
--
--   ns.RecallShow(trigger, opts)   a memory, or nil and why not.
--        trigger: "campfire" | "flight" | "reunion" | "preview"
--        opts: { preview = true    outside every rule, counts for nothing,
--                                  never kept
--                person = name     reunion: a book shared with them
--                short = true      only a memory that has its short form }
--   ns.RecallOutcome(key, out, secs)   what the player did with it:
--        opened / hovered / faded / closed / notTonight / fewer / barred /
--        quiet / cut (a closed within a few seconds is kept as closedFast)
--   ns.RecallStatus()              how many books can be remembered now,
--                                  and that as one honest line
--   ns.RecallSpot() / ns.RecallSaveSpot(x, y)   where the floating thought
--        was put (nil = the screen's own place)
--   ns.RecallForget()              clears what it learned (taste and the
--                                  books set aside), never what was shown
--   Tells: ns.Notify("recall", "show", memory); RecallWhen.lua adds
--   ("recall", "hide", "cut", key) when a fight or a landing cuts one
--
-- A memory handed on: { key, kind, storyId, title, trigger, head, line,
-- who, quote, names = { { text, classFile } }, short, tier, example,
-- again, thought }. (thought is the inner thought already added to the
-- words, kept apart so the log knows; nothing of it is saved but a flag)
-- The words are made here from the bank (Stories/Banks/Bank_Recall.lua);
-- a screen never words anything.
--
-- The other parts: RecallWords.lua (the memory in words: place, time,
-- the wording, its tail and its short form),
-- RecallTalk.lua (which spoken lines are worth showing),
-- RecallKinds.lua (the kinds of memory and how each is read from a book),
-- RecallBooks.lua (which books, the rests and the draw).
--
-- It reads the player's own saved books and their recordings. It keeps
-- (RetoldDB.chars[name].recall) only keys, times and outcomes, never a
-- word of a memory. To word a find it looks at what the player wears and
-- carries at that moment and keeps none of it. Nothing is sent.
-- In character a memory reads the same: only the bank's wording changes.
-- =========================================================
local DAY = 86400

local RECALL = {
    v = 3,                      -- raised when the data tables are tuned
    minAge = 3 * DAY,           -- a book can be remembered this long after its run ended
    draws = 3,                  -- books read for one memory, at most
    young = 5,                  -- up to this many books the shelf is "young": one memory a day
    dayTurn = 5,                -- a day turns at 05:00 local
    rest = {
        memory = 60 * DAY,      -- the same memory
        book = 7 * DAY,         -- the same book
        person = 3 * DAY,       -- the same person
        gold = 21 * DAY,        -- a gold memory, in the fallback pass only
        cut = 1 * DAY,          -- one that was cut short may come back
        frames = 6,             -- the same wording not within the last 6
        tails = 4,              -- (1.4) the same tail not within the last 4 tails
        hook = 60 * DAY,        -- (1.4, A-Q6) a reunion never repeats a hook shown this lately
        budget = 3,             -- memories of one book ...
        budgetSpan = 30 * DAY,  -- ... in this long
    },
    pace = {
        RARELY = { day = 1, gap = 45 * 60 },
        SOMETIMES = { day = 3, gap = 45 * 60 },
        OFTEN = { day = 6, gap = 15 * 60 },
    },
    weight = { silver = 1, gold = 2, score = 0.03, oldest = 3, newest = 1, reunion = 4, zone = 2 },
    taste = { min = 0.2, max = 2.0, opened = 0.15, closedFast = -0.10, fewer = -0.40, fastSecs = 3,
        drift = 0.02 },         -- a week brings every kind this far back toward 1 (never by a fade)
    -- when it shows (RecallWhen.lua): the campfire, a flight, a reunion
    when = {
        settle = 2,             -- seconds after the campfire's buff turns up
        flightAfter = 20,       -- seconds on the wing before a flight memory
        reunionAfter = 38,      -- seconds after "met again" (its note is 8 s, then 30 s of quiet)
        fireStill = 60,         -- fallback: seconds standing still after lighting a fire
        fireLock = 15 * 60,     -- one memory a rest: no second one this long (or until the buff is gone)
        hold = { campfire = 22, flight = 14, reunion = 20 },   -- how long a memory stays (the screen's own fade included)
        -- THE CAMPFIRE'S BUFF. By spell id (from the game's own save) or by name (lowercase, the whole name).
        -- 1229741 Camp Benefits and 1229739 Welcoming Campfire come from sitting at a fire.
        -- 1283391 Campfire Nearby is left out on purpose: it is on you just for passing a fire.
        fireNames = { "camp benefits", "welcoming campfire" },
        fireIds = { 1229741, 1229739 },
        -- the fallback reads the player's own cast of a campfire (UNIT_SPELLCAST_SUCCEEDED)
        castNames = { "basic campfire", "campfire" },
        castIds = { [818] = true },
        -- the game's own windows that mean the player is busy (the first that is shown says no)
        windows = { "MerchantFrame", "GossipFrame", "QuestFrame", "MailFrame", "SendMailFrame", "BankFrame",
            "AuctionHouseFrame", "AuctionFrame", "ClassTrainerFrame", "TrainerFrame", "TradeFrame", "LootFrame",
            "WorldMapFrame", "GameMenuFrame", "CinematicFrame", "MovieFrame", "TaxiFrame", "FlightMapFrame" },
    },
    -- a character with no book yet (cold start): two looks ahead in all, never nearer than this
    empty = { max = 2, gap = 48 * 3600, grace = 60 * 60 },
    -- a find that is gone from the player's things is remembered only if it was worth it:
    -- rare or better (item quality), a boss's drop, or a book this old
    goneAge = 30 * DAY,
    goneQuality = 3,
    seenMax = 400,
    logMax = 150,
    shortMax = 90,              -- letters of the short form (flights)
    status = {
        none = "No book is old enough yet: memories begin three days after a book is written.",
        one = "1 book can be remembered now.",
        many = "%d books can be remembered now.",
    },
}
ns.RECALL = RECALL

local Rc = { kinds = {}, kindOrder = {} }
ns.recall = Rc

function Rc.Hash(s) return ns.BankHash(s) end

-- The day a moment belongs to (it turns at 05:00): a number that grows
function Rc.DayOf(t)
    local d = date("*t", (t or time()) - RECALL.dayTurn * 3600)
    return d.year * 1000 + d.yday
end

-- ---------------------------------------------------------
-- What is kept, per character
-- ---------------------------------------------------------
function Rc.Fresh(r)
    r = type(r) == "table" and r or {}
    r.v = tonumber(r.v) or RECALL.v
    for _, k in ipairs({ "seen", "books", "barred", "taste", "people", "log", "didLast" }) do
        if type(r[k]) ~= "table" then r[k] = {} end
    end
    r.emptyNudgeCount = tonumber(r.emptyNudgeCount) or 0
    r.emptyNudgeAt = tonumber(r.emptyNudgeAt) or 0
    -- when Retold first saw this character (the cold-start grace runs from here)
    r.firstSeen = tonumber(r.firstSeen) or time()
    if type(r.day) ~= "table" then r.day = { n = 0, count = 0 } end
    return r
end

function Rc.State()
    local c = ns.CharState()
    c.recall = Rc.Fresh(c.recall)
    return c.recall
end

local function RollDay(st, now)
    local n = Rc.DayOf(now)
    if st.day.n ~= n then st.day = { n = n, count = 0 } end
    if st.quietUntil and st.quietUntil < n then st.quietUntil = nil end
end

-- The last memory that was really shown, from the log
local function LastShown(st)
    return st.log[#st.log]
end

-- The wordings said lately, newest last ("recall.group#n")
function Rc.FrameRing(st)
    local ring = {}
    for i = math.max(1, #st.log - RECALL.rest.frames + 1), #st.log do
        if st.log[i].frame then ring[#ring + 1] = st.log[i].frame end
    end
    return ring
end

-- A value drifts back toward 1 by RECALL.taste.drift a week, never past it
local function Drifted(t, since, now)
    local weeks = math.max(0, ((now or time()) - (tonumber(since) or now or time()))) / (7 * DAY)
    local d = RECALL.taste.drift * weeks
    if t > 1 then return math.max(1, t - d) end
    if t < 1 then return math.min(1, t + d) end
    return t
end

function Rc.Taste(st, kind)
    local t = tonumber(st.taste[kind]) or 1
    t = Drifted(t, st.tasteAt, time())
    return math.max(RECALL.taste.min, math.min(RECALL.taste.max, t))
end

-- Writes the drift into the saved values (before an explicit action moves one)
local function BakeDrift(st, now)
    for k, v in pairs(st.taste) do
        local t = Drifted(tonumber(v) or 1, st.tasteAt, now)
        if math.abs(t - 1) < 0.0005 then st.taste[k] = nil else st.taste[k] = t end
    end
    st.tasteAt = now
end

-- ---------------------------------------------------------
-- The pace: the day's cap and the time between two
-- ---------------------------------------------------------
function Rc.Pace()
    return RECALL.pace[ns.Get("recallPace")] or RECALL.pace.SOMETIMES
end

-- true, or false and the word. E: the books that can be remembered now.
function Rc.PaceMay(st, now, E)
    RollDay(st, now)
    if st.quietUntil then return false, "quiet" end
    if st.day.none then return false, "dry" end
    local pace = Rc.Pace()
    local cap = pace.day
    if E and E <= RECALL.young then cap = 1 end
    if (st.day.count or 0) >= cap then return false, "cap" end
    if st.lastAt and now - st.lastAt < pace.gap then return false, "gap" end
    return true
end

-- (the words of a memory: RecallWords.lua)
local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
Rc.First = First

-- ---------------------------------------------------------
-- Showing one
-- ---------------------------------------------------------
local function Keep(st, m, story, shown, now, trigger, pool)
    local seen = st.seen[m.key] or { n = 0 }
    seen.at, seen.n, seen.out = now, (seen.n or 0) + 1, nil
    st.seen[m.key] = seen
    -- the oldest go once the list is full
    local count = 0
    for _ in pairs(st.seen) do count = count + 1 end
    while count > RECALL.seenMax do
        local oldKey, oldAt
        for k, v in pairs(st.seen) do
            if not oldAt or (v.at or 0) < oldAt then oldKey, oldAt = k, v.at or 0 end
        end
        st.seen[oldKey] = nil
        count = count - 1
    end
    local b = st.books[story.id] or { month = {} }
    b.at = now
    b.month = type(b.month) == "table" and b.month or {}
    local keep = {}
    for _, t in ipairs(b.month) do
        if now - t < RECALL.rest.budgetSpan then keep[#keep + 1] = t end
    end
    keep[#keep + 1] = now
    b.month = keep
    st.books[story.id] = b
    if m.person then
        st.people[tostring(Rc.Hash(m.person:lower()))] = now
        if shown.didFrame then st.didLast[tostring(Rc.Hash(m.person:lower()))] = shown.didFrame end
    end
    st.day.count = (st.day.count or 0) + 1
    st.lastAt = now
    st.v = RECALL.v
    st.log[#st.log + 1] = { at = now, key = m.key, kind = m.kind, storyId = story.id, trigger = trigger,
        look = ns.Get("recallLook"), tier = m.tier, pool = pool, frame = shown.frame, thought = shown.thought and true or nil, v = RECALL.v,
        -- (1.4, Recall 2.0) the tail's wording (no tail twice running, none
        -- of the last few again), the hook told as a key (a reunion never
        -- tells it again within RECALL.rest.hook), the familiarity tier and
        -- the ladder's rung: keys and numbers only, never a word
        tail = shown.tailFrame, hook = m.hookKey, fam = m.fam, rung = m.rung }
    while #st.log > RECALL.logMax do table.remove(st.log, 1) end
end

-- All the books of this character's own runs, whatever their age or state
-- (a friend's copy of a run the character was not in is not one of them)
function Rc.SavedBooks()
    local me, n = ns.Me(), 0
    if not me or type(RetoldDB) ~= "table" or type(RetoldDB.stories) ~= "table" then return 0 end
    for _, story in ipairs(RetoldDB.stories) do
        if type(story) == "table" and not story.example and not story.isSimulated then
            local owner = ns.OwnerOf(story)
            if owner and ns.SameCharacter(owner, me) and Rc.WasThere(story, me) then n = n + 1 end
        end
    end
    return n
end

function ns.RecallShow(trigger, opts)
    opts = opts or {}
    trigger = trigger or (opts.preview and "preview") or "campfire"
    local preview = opts.preview and true or false
    local now = time()
    local st = Rc.State()
    RollDay(st, now)
    -- (opts.call: the player's own key. Free of the day's pace and of the
    -- switches like a preview, counts for nothing, but every quiet reason holds
    -- except their own open window, which UI_RecallGuards.lua lets by)
    if opts.call then
        local ok, why = ns.QuietMay("recall", "call")
        if not ok then return nil, why end
    end
    if not preview then
        if not ns.Get("recall") or ns.Dormant() then return nil, "off" end
        if trigger == "flight" and not ns.Get("recallFlight") then return nil, "off" end
        if trigger == "reunion" and not ns.Get("recallReunion") then return nil, "off" end
        local ok, why = ns.QuietMay("recall", trigger)
        if not ok then return nil, why end
    end
    local shelf = Rc.Shelf(now, st)
    -- (a tester command in an "a" build: no day's cap, no gap, no closed day,
    -- no resting book or memory, and nothing it shows is kept; the switch and
    -- the quiet reasons still apply)
    local test = opts.test and ns.IsTestBuild and ns.IsTestBuild() and true or false
    -- (a tester command or the player's own key with books on the shelf that
    -- are only too young to be remembered yet: those books are read)
    if #shelf == 0 and (test or opts.call) then shelf = Rc.Shelf(now, st, true) end
    if not preview and not test then
        local ok, why = Rc.PaceMay(st, now, #shelf)
        if not ok then return nil, why end
    end
    local example = false
    if #shelf == 0 then
        if not preview and not test then
            -- cold start: a look ahead twice at most, 48 hours apart, then silence
            -- until a book is written (a reunion has no book to name: no look ahead)
            -- campfire only; not in the first hour after Retold first saw the character;
            -- and only when the character has no saved book at all (a book still waiting
            -- for its minimum age is a story told, never "no stories")
            if trigger ~= "campfire" or opts.person or st.emptyNudgeCount >= RECALL.empty.max
                or now - st.emptyNudgeAt < RECALL.empty.gap
                or now - st.firstSeen < RECALL.empty.grace or Rc.SavedBooks() > 0 then
                return nil, "no books"
            end
            local shown = Rc.EmptyWord(trigger, st.emptyNudgeCount + 1, st.emptyLast,
                (ns.Me() or "?") .. ":empty:" .. (st.emptyNudgeCount + 1))
            if not shown then return nil, "no books" end
            st.emptyNudgeCount, st.emptyNudgeAt, st.emptyLast = st.emptyNudgeCount + 1, now, shown.frame
            if not test then
                st.day.count = (st.day.count or 0) + 1
                st.lastAt = now
            end
            ns.Notify("recall", "show", shown)
            return shown
        end
        -- the look of it, from the example book, and it says so
        local ex = ns.ExampleStory and ns.ExampleStory()
        if not ex and ns.BuildExampleStory then
            local ok, built = pcall(ns.BuildExampleStory)
            ex = ok and type(built) == "table" and built or nil
        end
        if not ex then return nil, "no books" end
        shelf, example = { { story = ex, age = 1 } }, true
    end
    local me = ns.Me() or "?"
    local seed = me .. ":" .. st.day.n .. ":" .. (st.day.count or 0) .. (preview and (":p" .. tostring(opts.n or 0) .. ":" .. tostring(time())) or "")
    local o = { trigger = trigger, person = opts.person, short = opts.short, preview = preview, seed = seed, last = LastShown(st) }
    local m, story, pool, again = Rc.Draw(shelf, st, now, o)
    if not m and preview and next(Rc.previewSeen) then
        -- the whole shelf has been walked: begin again
        Rc.previewSeen = {}
        m, story, pool, again = Rc.Draw(shelf, st, now, o)
    end
    if not m and (test or opts.call) then
        -- a tester command or the key always shows one when any book can give
        -- one: the best memory of any book, rested or not (why the real draw
        -- was dry is noted for the debug log)
        local real = Rc.DryWhy and Rc.DryWhy(shelf, st, now, o) or "?"
        ns.Debug("recall", trigger .. ": the real draw was dry (" .. real .. "); a test or key call takes the best memory of any book")
        if ns.SelfCheckNote then ns.SelfCheckNote("memory dry reason", real) end
        -- (walked = false: this call may read the whole shelf, it must find one)
        local any = setmetatable({ preview = true, seed = seed .. ":any", walked = false }, { __index = o })
        Rc.previewSeen = {}
        m, story, pool, again = Rc.Draw(shelf, st, now, any)
        if not m and o.short then
            -- (nothing short enough for a flight: the full form is shown)
            any.short = false
            m, story, pool, again = Rc.Draw(shelf, st, now, any)
        end
        if m then Rc.previewSeen[m.key] = true end
    end
    if not m then
        -- nothing left worth showing today: it stays silent, it never loops.
        -- Only a full draw may say so: a flight asks only for a short form, and
        -- a dry flight must not take the campfire's day away
        if not preview and not test and not opts.person and not opts.short then st.day.none = true end
        return nil, "dry"
    end
    if preview then Rc.previewSeen[m.key] = true end
    local keep = not preview and not test
    local shown = Rc.Word(m, story, trigger, keep and st or nil, now, seed .. ":" .. m.key)
    if not shown then return nil, "no words" end
    shown.example = example or nil
    shown.again = again or nil      -- (a gold memory come back after its long rest)
    -- (1.1.0) the first real campfire or flight memory of the account
    -- carries one quiet line, once (UI_Recall.lua words it)
    if keep and not example and (trigger == "campfire" or trigger == "flight")
        and ns.TakeMemoryHint and ns.TakeMemoryHint() then
        shown.firstReal = true
    end
    if keep then Keep(st, m, story, shown, now, trigger, pool) end
    -- (1.4.0) a memory of the solo road: which kind, and whether its moment
    -- can still be opened, proved at the next logout
    if type(shown.volume) == "table" and ns.SelfCheckSeen then
        ns.SelfCheckSeen("memory of the road shown", tostring(m.kind) .. " " .. tostring(trigger))
        ns.Debug("recall", string.format("memory of the road: %s, %s, volume %s, moment %s", tostring(m.kind), tostring(trigger),
            tostring(shown.volume.volId), tostring(shown.volume.cardId)))
    end
    ns.Notify("recall", "show", shown)
    return shown
end

-- ---------------------------------------------------------
-- What the player did with it. Taste moves only on what they chose to
-- do; a memory that faded by itself is kept in the log and means nothing.
-- ---------------------------------------------------------
local OUTS = { opened = true, hovered = true, faded = true, closed = true, closedFast = true, notTonight = true, fewer = true,
    barred = true, quiet = true, cut = true }

function ns.RecallOutcome(key, out, secs)
    if not OUTS[out] then return false end
    local st = Rc.State()
    local now = time()
    secs = tonumber(secs)
    if out == "closed" and secs and secs < RECALL.taste.fastSecs then out = "closedFast" end
    local entry
    for i = #st.log, 1, -1 do
        if st.log[i].key == key then entry = st.log[i] break end
    end
    if not entry then return false end
    entry.out, entry.secs = out, secs
    if st.seen[key] then st.seen[key].out = out end
    local step = RECALL.taste[out]
    if step then
        BakeDrift(st, now)
        st.taste[entry.kind] = math.max(RECALL.taste.min, math.min(RECALL.taste.max, (tonumber(st.taste[entry.kind]) or 1) + step))
    end
    if out == "barred" then st.barred[entry.storyId] = true end
    if out == "quiet" or out == "notTonight" then st.quietUntil = Rc.DayOf(now) end
    return true
end

-- The log as plain lines for the research bundle (Share books): numbers
-- and keys only, no book, no name, no word of a memory. nil when empty.
function ns.RecallLogText()
    local st = Rc.State()
    if #st.log == 0 and not next(st.taste) then return nil end
    local now = time()
    local out = { "RECALL LOG (memories from old books; numbers only)",
        string.format("rules v%s | look %s | pace %s | log rows %d", tostring(st.v or RECALL.v), tostring(ns.Get("recallLook")),
            tostring(ns.Get("recallPace")), #st.log) }
    local kinds = {}
    for k in pairs(st.taste) do kinds[#kinds + 1] = k end
    table.sort(kinds)
    local t = {}
    for _, k in ipairs(kinds) do t[#t + 1] = string.format("%s=%.2f", k, Rc.Taste(st, k)) end
    out[#out + 1] = "taste: " .. (#t > 0 and table.concat(t, " ") or "none")
    local barred = 0
    for _ in pairs(st.barred) do barred = barred + 1 end
    out[#out + 1] = "books set aside: " .. barred
    out[#out + 1] = "days_ago | kind | trigger | look | tier | pool | frame | thought | outcome | secs"
    for _, e in ipairs(st.log) do
        out[#out + 1] = string.format("%d | %s | %s | %s | %s | %s | %s | %s | %s | %s",
            math.max(0, math.floor((now - (tonumber(e.at) or now)) / DAY)), tostring(e.kind), tostring(e.trigger), tostring(e.look),
            tostring(e.tier), tostring(e.pool), tostring(e.frame), e.thought and "yes" or "no", tostring(e.out or "-"),
            e.secs and string.format("%.0f", e.secs) or "-")
    end
    return table.concat(out, "\n")
end

function ns.RecallForget()
    local st = Rc.State()
    st.taste, st.barred, st.tasteAt = {}, {}, nil
end

-- Where the player put the floating thought (the top-left of its words, in
-- screen units from the bottom left), or nil: the screen's own place
function ns.RecallSpot()
    local s = Rc.State().spot
    if type(s) == "table" and tonumber(s.x) and tonumber(s.y) then return s.x, s.y end
    return nil
end

function ns.RecallSaveSpot(x, y)
    local st = Rc.State()
    if x and y then st.spot = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) } else st.spot = nil end
end

function ns.RecallStatus()
    local st = Rc.State()
    local E = #Rc.Shelf(time(), st)
    local S = RECALL.status
    return E, (E == 0 and S.none) or (E == 1 and S.one) or string.format(S.many, E)
end
