local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.1.0, companions overhaul 3.1): a companion at the fire
-- One more kind (RecallKinds.lua explains the plug). For a book, it looks
-- at the people of its party who are companions now, and at what the
-- bonds say you went through together in that book's hours (Bonds.lua:
-- plain moments such as a hard clear, a long night, a shared fire). The
-- strongest moment of each companion in the book is one memory, worded
-- from the bank group "companion.memory" (copy 3b in
-- Dev/COMPANION_COPY_1.10.md), its moment as a clause "companion.did.*".
--   gold    a pinned companion's big moment, or a fire shared with them
--   silver  anything else the bank can say
-- A companion's own words are added only when the run's log kept a line
-- of theirs worth showing (the same judging every quote goes through),
-- never from a book's text. Nothing here is saved or sent.
-- In character later: only the bank's wording changes.
-- =========================================================
local Rc = ns.recall
local RECALL = ns.RECALL
local First = Rc.First

local SLACK = 600       -- seconds either side of a book's hours

local function Window(story)
    local hi = tonumber(story.endTime) or tonumber(story.lastSeen) or tonumber(story.startTime)
    local lo = tonumber(story.startTime) or hi
    if not (lo and hi) then return nil end
    return lo - SLACK, hi + SLACK
end

-- The strongest moment this companion had inside the window: its name and
-- the clause, or nil
local function Strongest(bond, lo, hi)
    if type(bond) ~= "table" or type(bond.times) ~= "table" or not (ns.moments and ns.moments.ORDER) then return nil end
    for _, kind in ipairs(ns.moments.ORDER) do
        if ns.BankLines("recall", "companion.did." .. kind, { did = true }) then
            for _, t in ipairs(bond.times) do
                local at = tonumber(t.at)
                if at and at >= lo and at <= hi and type(t.kinds) == "table" and t.kinds[kind] then return kind end
            end
        end
    end
    return nil
end

-- Their best line of this run: judged like every other (RecallTalk.lua)
local function BestLine(ctx, name)
    local best
    for _, x in ipairs(ctx.judged) do
        local j, u = x.j, x.u
        if j.tier and not j.own and not j.owned and not j.chant and u.who
            and (ns.SameCharacter(u.who, name) or First(u.who) == First(name))
            and (not best or (tonumber(j.score) or 0) > (tonumber(best.j.score) or 0)) then
            best = x
        end
    end
    return best
end

ns.RegisterRecallKind("companion", { read = function(story, run, ctx)
    local out = {}
    if not (ns.CompanionByName and ns.Bond) then return out end
    local lo, hi = Window(story)
    if not lo then return out end
    local had = {}
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        local name = type(p) == "table" and p.name
        local key = type(name) == "string" and ns.CompanionByName(name) or nil
        if key and not had[key] and not (ctx.me and ns.SameCharacter(name, ctx.me)) then
            had[key] = true
            local kind = Strongest(ns.Bond(key), lo, hi)
            if kind then
                local entry = RetoldDB and RetoldDB.players and RetoldDB.players[key]
                local pinned = type(entry) == "table" and entry.pinned and true or false
                local big = (ns.moments.BIG[kind] or kind == "byTheFire") and true or false
                -- (the clause is chosen when the memory is told, RecallWords.lua: it
                -- steps past the one this companion was last told with)
                local m = { tier = (pinned and big) and "gold" or "silver", id = "companion|" .. tostring(key):lower() .. "|" .. kind,
                    who = name, person = name, score = pinned and 6 or (big and 3 or 1),
                    group = "companion.memory", facts = { companion = true, pinned = pinned or nil },
                    slots = { didKind = kind, full = key } }
                local line = BestLine(ctx, name)
                if line then
                    m.group, m.quote, m.text = "companion.memory.quote", true, line.j.text
                    m.moment = { words = { line.j.text } }
                    m.facts.quote = true
                end
                out[#out + 1] = m
            end
        end
    end
    return out
end })

-- =========================================================
-- (1.4, Recall 2.0, A-Q9 with the addendum) the rungs of a reunion's
-- ladder (the climb itself: Rc.LadderDraw, RecallBooks.lua).
--   Rc.RungsOf(story, run, ctx)   every rung one shared book holds for
--        ctx.person; ctx.personRole "ladder.last" / "ladder.first" marks
--        the newest and the oldest shared book (the plain last and first road)
--   Rc.RoadRungs(person, now)     rung one: the solo road's moments with
--        them (Stories/WorldMemory.lua, read only): a grudge they helped
--        settle, a raise, a save. Each opens its volume at that moment.
-- A memory here is of kind "person" and carries its rung (1 to 6; six is
-- the plain first or last road, said only when nothing above it may be).
-- Facts and keys only; nothing is saved or sent.
-- =========================================================
local function NumberWord(n)
    local num = ns.NarratorLexicon and ns.NarratorLexicon().numberWord or {}
    return num[tonumber(n) or 0] or tostring(n)
end
local function ItemWord(name)
    local W = ns.NarratorWords and ns.NarratorWords()
    local item = W and W.The and W.The(name) or name
    return item, (item:gsub("^%l", string.upper))
end
local function Bare(item) return (ns.StripColors(tostring(item or "")):gsub("^%[", ""):gsub("%]$", ""):gsub("%s*[xX]%d+$", "")) end
local function IsMe(ctx, name)
    return ctx.me and name and (ns.SameCharacter(name, ctx.me) or First(name) == First(ctx.me)) or false
end

function Rc.RungsOf(story, run, ctx)
    local out = {}
    if not (Rc.On() and ctx.person) then return out end
    local who = Rc.Member(story, ctx.person)
    if not who then return out end
    local low = who:lower()
    local function Is(name) return type(name) == "string" and (ns.SameCharacter(name, who) or First(name) == First(who)) end
    local function Add(rung, tag, m)
        m.rung = rung
        m.id = "ladder|" .. tag .. "|" .. low .. "|" .. tostring(m.id or "")
        m.who = m.who or who
        m.person = who
        m.facts = m.facts or {}
        m.slots = m.slots or {}
        out[#out + 1] = m
    end
    local ev = ctx.events or {}
    -- rung 2: a lord who turned you back and fell after (item 376)
    for i, e in ipairs(ev) do
        if e.kind == "wipe" and e.foe and e.foe ~= "" then
            local won = false
            for k = i + 1, #ev do
                if ev[k].kind == "bosskill" and ev[k].foe == e.foe then won = true break end
            end
            if won then
                Add(2, "won", { tier = "gold", id = e.foe, group = "person.won", facts = { person = true, foe = true, won = true },
                    slots = { foe = e.foe }, moment = { words = { e.foe } } })
                break
            end
        end
    end
    -- rung 2: a banter with them in it
    for _, x in ipairs(ctx.banters or {}) do
        if Is(x.a.u.who) or Is(x.b.u.who) then
            Add(2, "banter", { tier = "gold", id = x.a.u.text, group = "banter", quote = true, text = x.a.j.text, text2 = x.b.j.text,
                who = x.a.u.who, facts = { quote = true, banter = true },
                slots = { who = IsMe(ctx, x.a.u.who) and "you" or First(x.a.u.who), replier = IsMe(ctx, x.b.u.who) and "you" or First(x.b.u.who) },
                moment = { words = { x.a.j.text, x.b.j.text } } })
        end
    end
    -- rung 2: their owning-up
    for _, x in ipairs(ctx.judged or {}) do
        local j, u = x.j, x.u
        if j.owned and j.tier and not j.own and Is(u.who) then
            local tied = j.tied or "plain"
            Add(2, "owned", { tier = "gold", id = u.text, group = (tied == "wipe" and "owned.wipe") or (tied == "fall" and "owned.fall") or "owned.plain",
                quote = true, text = j.text, who = u.who, facts = { quote = true, [tied] = true }, moment = { words = { j.text } } })
        end
    end
    -- rungs 2 and 3: a close call with them in it (an extreme one is rung 2)
    if Rc.Closest and Rc.ClosestMemory then
        for _, c in ipairs(Rc.Closest(story, run, ctx)) do
            if Is(c.who) or (c.by and Is(c.by)) then
                local m = Rc.ClosestMemory(c, story, ctx, "ladder")
                m.tier = "gold"
                Add(c.extreme and 2 or 3, "closest", m)
            end
        end
    end
    -- rung 3: a find of theirs worth telling, or one you also chose Need on
    for n, it in ipairs(type(story.keyLoot) == "table" and story.keyLoot or {}) do
        if type(it) == "table" and Is(it.looter) then
            local name = Bare(it.plain or it.colored)
            local q = tonumber(it.q) or 0
            local foe = type(it.source) == "string" and it.source:match("^from (.+)$") or nil
            local boss = foe and Rc.IsLord(foe, story, ev) or false
            local lost = Rc.LostNeed and Rc.LostNeed(ctx, it.source) or false
            if name ~= "" and (lost or q >= RECALL.goneQuality or boss) then
                local item, Item = ItemWord(name)
                Add(3, "loot", { tier = "silver", id = name .. "|" .. n, group = lost and "person.lostRoll" or "find.friend",
                    facts = { item = true, person = true, lostRoll = lost or nil, foe = (not lost and foe) and true or nil },
                    slots = { item = item, Item = Item, foe = foe }, moment = { words = { name, foe } } })
            end
        end
    end
    -- rung 4: their fall with the blow's hook, on a won night
    if Rc.Won(ev) then
        local f = Rc.FallsOf(story, ctx, who)[1]
        if f and f.hook then
            Add(4, "fell", { tier = "silver", id = f.foe, group = "person.fell", facts = { person = true, foe = true, hook = true, fell = true },
                slots = { foe = Rc.FoeWord(f.foe, story, ev), hook = f.hook }, hookKey = Rc.HookKey(f.foe, f.hook), moment = { words = { f.foe, First(who) } } })
        end
    end
    -- rung 5: the long night here; the many roads (said of the newest book)
    if story.kind == "dungeon" and not (ns.IsRaidNight and ns.IsRaidNight(story)) and Rc.Shape then
        local sh = Rc.Shape(story, run)
        local last = sh and sh.on.pace and sh.pace.pace == "marathon" and sh.kills[#sh.kills]
        if last and last.foe and last.foe ~= "" then
            Add(5, "marathon", { tier = "silver", id = last.foe, group = "person.marathon", facts = { person = true, long = true, foe = true },
                slots = { foe = last.foe }, moment = { words = { last.foe } } })
        end
    end
    if ctx.personRole == "ladder.last" and (tonumber(ctx.ladderBooks) or 0) >= 3 and (tonumber(ctx.ladderPlaces) or 0) >= 2 then
        -- (a count past the lexicon's words is "many": a memory holds no digit)
        local n = NumberWord(ctx.ladderBooks)
        if n:find("%d") then n = "many" end
        Add(5, "roads", { tier = "silver", id = "roads", group = "person.roads", facts = { person = true, n = true },
            slots = { n = n } })
    end
    -- rung 6: the plain last or first road
    if ctx.personRole == "ladder.last" then
        Add(6, "last", { tier = "silver", id = "last", group = "person.last", facts = { person = true } })
    elseif ctx.personRole == "ladder.first" then
        Add(6, "first", { tier = "silver", id = "first", group = "person.first", facts = { person = true } })
    end
    return out
end

-- Rung one: the road's moments with them. A moment with no place of its
-- own (a month's volume) is not told: a memory always says where.
RECALL.roadRungs = { revenge = "person.road.revenge", res = "person.road.res", save = "person.road.save" }
function Rc.RoadRungs(person, now)
    local out = {}
    local Wm = ns.WorldMemory
    if not (Rc.On() and Wm and Wm.CompanionRoadMoments and person) then return out end
    local ok, list = pcall(Wm.CompanionRoadMoments, nil, person, 8, nil)
    for _, x in ipairs(ok and type(list) == "table" and list or {}) do
        local group = RECALL.roadRungs[x.how]
        -- (a moment younger than RECALL.minAge is not remembered yet, as on the shelf)
        if group and type(x.place) == "string" and x.place ~= "" and tonumber(x.at)
            and (tonumber(now) or time()) - tonumber(x.at) >= RECALL.minAge then
            local story = { id = "road:" .. tostring(x.volId), kind = "world", zone = x.place, endTime = tonumber(x.at),
                participants = { { name = person } } }
            local m = { kind = "person", tier = "gold", rung = 1, group = group, who = person, person = person, fam = 1,
                facts = { person = true, road = true, foe = (x.foe and x.foe ~= "") and true or nil }, slots = { foe = x.foe },
                at = tonumber(x.at), placeName = x.place, volume = { volId = x.volId, cardId = x.beatId }, storyId = story.id,
                moment = nil }
            m.key = story.id .. ":person:" .. Rc.Hash("road|" .. tostring(x.beatId) .. "|" .. tostring(person):lower())
            out[#out + 1] = { m = m, story = story }
        end
    end
    return out
end
