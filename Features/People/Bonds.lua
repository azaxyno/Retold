local ADDON_NAME, ns = ...

-- =========================================================
-- Bonds (1.0): what you went through with each person in your own books
-- and runs, as plain facts. It reads the saved books (ns.GetStories) and
-- runs (ns.MyRuns) of this character and records nothing new: who was in
-- the party, the dungeons, the bosses that fell, the evenings, the item
-- they came home with, and a line they really said (party, say or yell
-- in the run's Full Log, or a line the book quotes them saying).
-- The letters (NearFriends.lua) read it to find who to suggest, in what
-- order, and what a letter holds. Words live in the UI files.
--   ns.Bonds()       { [key] = bond } for everyone in your books and runs
--   ns.Bond(name)    one bond, or nil
--   ns.Bonds(true)   the same over every character's books and runs on
--                    this account (the test build's letters preview)
--   ns.BondWeight(b) how much you shared (hidden, never shown or worded)
-- A bond:
--   { key, books, runs, dungeons = { names, oldest first, once each },
--     visits = { [dungeon] = times }, bosses, evenings, first, last,
--     classFile, race, raceId, sex, level, role,
--     item = { name, quality, where }, quote = { text, where, at },
--     titles = { book titles, newest first }, clean = { dungeons where
--     nobody fell }, fell = { dungeons where someone fell }, whole,
--     finals = { [dungeon] = the last boss that fell there },
--     deeds = { { text, where, book }: a sentence a book tells about
--     them, best first, one per book }, places = { open-world places,
--     oldest first }, errands (quests done on the road together),
--     1.0 (the author, 4 Dec): what made a run together stand out:
--     epic (runs that were: much longer than most, wipes and still
--     cleared, a save or a raise between you, a lot said), raisedYou /
--     savedYou / youSaved = { [place] = true }, wipedCleared = { [place]
--     = wipes before it was cleared }, longRun = { [place] = true },
--     talked = { [place] = lines said },
--     1.1.0: lastBookAt (when the newest shared book or run began) and
--     lastBookId (that book's id, or the run's id when it has no book),
--     receipts (times together that made no book: BondReceipts.lua) }
-- 1.1.0 (companions overhaul): a run judged too thin for a book
-- (capture "quiet") is read only through its receipt, so it builds the
-- bond (its evening, its moments) but tells nothing a book would (no
-- quote, deed, item, boss or dungeon count). A fire shared is a receipt
-- too. Runs not judged yet (a party run still "pending") count for no one.
-- =========================================================

local B = { cache = nil, stamp = nil }
ns.bonds = B

local PASSING_SECS = 600
-- moments that belong to the whole run (Moments.lua): someone there for
-- only a small part of it did not share them
local RUN_WIDE = { hardClear = true, longNight = true, shortHanded = true, firstClear = true, keptGoing = true }
-- 1.0 (the author, 4 Dec): one run together is a letter only when it stood
-- out: this many wipes and still two bosses down, this long, or this
-- many lines said by them (a save or a raise between you counts too)
ns.LETTER_EPIC_WIPES = 2
ns.LETTER_EPIC_SECS = 5400
ns.LETTER_EPIC_LINES = 25
local CHAT = { Party = true, ["Party Leader"] = true, Raid = true, ["Raid Leader"] = true, Instance = true,
    ["Instance Leader"] = true, Say = true, Yell = true }

local function Trim(s) return ((tostring(s or "")):match("^%s*(.-)%s*$")) end

-- 1.1.0: a feature may narrow who a telling counts (a crowd's night names
-- only a few). fn(src, parts) returns the list to use; it never adds anyone.
local rosterFilters = {}
function ns.RegisterRosterFilter(fn)
    if type(fn) == "function" then rosterFilters[#rosterFilters + 1] = fn end
end
local function FilterRoster(src, parts)
    for _, fn in ipairs(rosterFilters) do
        local ok, out = pcall(fn, src, parts)
        if ok and type(out) == "table" then parts = out end
    end
    return parts
end

-- A name as a key: no realm, no honor rank. A lone first name is not
-- enough (only first and last together are unique on Forever).
local function NameOf(p)
    local n = type(p) == "table" and p.name or p
    if type(n) ~= "string" then return nil end
    n = ns.StripRealm and ns.StripRealm(n) or n
    n = ns.StripHonorRank and ns.StripHonorRank(Trim(n)) or Trim(n)
    if not n or not n:find("%S%s+%S") then return nil end
    return n
end

local FRAGMENT = { ["or"] = true, ["and"] = true, ["but"] = true, ["so"] = true, ["of"] = true, ["to"] = true,
    ["left"] = true, ["right"] = true, ["then"] = true, ["because"] = true, ["cause"] = true, ["like"] = true }

-- Words a letter never quotes: the writer's own lists (NarratorRead.lua)
local function Quotable(text)
    if type(text) ~= "string" then return 0 end
    text = Trim(text)
    if #text < 8 or #text > 110 then return 0 end
    if ns.IsOocText and ns.IsOocText(text) then return 0 end
    if text:find("[|%[%*<>]") then return 0 end
    -- (the tail of a longer chat line reads as nothing on its own)
    local w1 = text:lower():match("^([%a']+)")
    if w1 and FRAGMENT[w1] then return 0 end
    local R = ns.narrator
    if R and R.InCharacter and R.InCharacter(text) then return 2 end
    local words = 0
    for w in text:lower():gmatch("[%a']+") do
        if R and R.JARGON and R.JARGON[w] then return 0 end
        words = words + 1
    end
    if words < 3 or text:find("%u%u%u%u") then return 0 end
    return 1
end
B.Quotable = Quotable

-- How much a line is worth quoting in a letter (the author 4 Dec: only lines
-- with some weight to them). Feeling, a picture, a real question count;
-- table talk (directions, loot, pulls, "guys") and chat shorthand count
-- against. A letter quotes nothing below IMPACT.
local IMPACT = 3
local VIVID = {}
for w in ([[fire flame flames burn dark darkness shadow shadows death dead die dying blood bones grave cage chains
    water dry thirst cold storm wind sea deep abyss beast monster serpent dragon wolf spider rats goblins lazy
    never always forever again finally together home friend friends brother sister heart soul fear afraid scared
    brave glory glorious swear promise legend hero doom cursed curse ghost ghosts nightmare dream dreams
    love hate laugh cry tears lost alone wild sing song light holy gods spirits ancestors honor oath]]):gmatch("%a+") do
    VIVID[w] = true
end
local TABLE_TALK = {}
for w in ([[left right go pull pulling wait loot roll rolls need greed mana drink buff buffs inv invite summon
    follow ready start kill body pickup upgrade dungeon run runs guys help find mob mobs boss quest quests
    group party heal heals tank dps afk brb sec min gear item items drop drops bag bags rez res escort later]]):gmatch("%a+") do
    TABLE_TALK[w] = true
end
local SHORTHAND = { u = true, ur = true, th = true, im = true, dont = true, doesnt = true, cant = true, pls = true,
    plz = true, lol = true, ok = true, k = true, ya = true, yea = true, yeah = true, ty = true, np = true, idk = true }

local function Impact(text)
    if text:find(" [%?!%.,]") then return 0 end
    local score = 0
    if text:find("^%u") then score = score + 1 end
    if text:find("[%.!%?]$") then score = score + 1 end
    if text:find("!") then score = score + 1 end
    local low = text:lower()
    if low:find("^how ") or low:find("^why ") or low:find("^what ") or low:find("^who ") then
        if text:find("%?") then score = score + 1 end
    end
    if low:find("%f[%a]i am%f[%A]") or low:find("%f[%a]i'm%f[%A]") or low:find("%f[%a]we%f[%A]") or low:find("%f[%a]our%f[%A]") then
        score = score + 1
    end
    for w in low:gmatch("[%a']+") do
        if VIVID[w] then score = score + 1 end
        if TABLE_TALK[w] or SHORTHAND[w] then score = score - 2 end
    end
    return score
end
B.Impact = Impact

local function Quality(text)
    local q = Quotable(text)
    if q == 0 then return 0 end
    local impact = Impact(Trim(text))
    if impact < IMPACT then return 0 end
    -- (a full sentence of a few words reads best: not a word, not a speech)
    local len = #text
    local score = q * 100 + impact * 25 + math.min(len, 70) - math.max(0, len - 80)
    -- (a line that starts like a sentence, or says something with feeling)
    if text:find("^%u") then score = score + 15 else score = score - 20 end
    if text:find(" [%?!%.,]") then score = score - 40 end
    if text:find("[!?]") then score = score + 10 end
    return score
end

local function Bond(map, key)
    local b = map[key]
    if not b then
        b = { key = key, books = 0, runs = 0, dungeons = {}, visits = {}, bosses = 0, evenings = 0, nights = {},
            first = nil, last = nil, titles = {}, clean = {}, fell = {}, whole = 0, finals = {}, deeds = {},
            epic = 0, raisedYou = {}, savedYou = {}, youSaved = {}, wipedCleared = {}, longRun = {}, talked = {},
            places = {}, placeSeen = {}, errands = 0, times = {} }
        map[key] = b
    end
    return b
end

local function Plain(s) return ns.StripColors and ns.StripColors(tostring(s or "")) or tostring(s or "") end

-- The book's title as the book keeps it (never parsed again here)
local function TitleOf(st)
    local t = st and type(st.book) == "table" and st.book.title or nil
    t = t and Trim(Plain(t)) or ""
    return t ~= "" and t or nil
end

-- A line the book itself quotes them saying: "Bonii muttered, "How did
-- it get out of the cage?"" (stories kept without their run)
local function QuoteInBook(text, key)
    if type(text) ~= "string" then return nil end
    local first = key:match("^(%S+)")
    if not first then return nil end
    local plain = Plain(text)
    local best, bestQ
    local from = 1
    while true do
        local s, e = plain:find(first, from, true)
        if not s then break end
        -- the quote must follow the name within a few words, with no other
        -- sentence or quote between
        local tail = plain:sub(e + 1, e + 180)
        local gap, said = tail:match('^([^"%.%?!\n]-)"([^"\n]+)"')
        -- (or one short sentence about them, then their words: "Tavish's
        -- spirit well ran dry. "Give me a moment."")
        if not said then gap, said = tail:match('^([^"%.%?!\n]-[%.!%?]%s+)"([^"\n]+)"') end
        if said and #gap <= 45 then
            local q = Quality(said)
            if q > 0 and (not bestQ or q > bestQ) then best, bestQ = Trim(said), q end
        end
        from = e + 1
    end
    return best, bestQ
end

-- A sentence the book tells about them: "In Wailing Caverns Tavish swore
-- he remembered the way, then ran straight into Lady Anacondra." The
-- book's own words, never a quote (that is the line above) and never
-- the book's header lines.
local function DeedInBook(text, key, bosses)
    if type(text) ~= "string" then return nil end
    local first = key:match("^(%S+)")
    if not first or #first < 3 then return nil end
    local plain = Plain(text):gsub("%[[^%]]*%]", "")
    local best, bestQ
    local n = 0
    for line in plain:gmatch("[^\n]+") do
        n = n + 1
        -- (the title, the place line, the date and party line, a chapter's name)
        if n > 3 and not line:find(" | ", 1, true) and not line:find("^%s*Chapter") and not line:find("^%s*Date:") then
            for sentence in (line .. " "):gmatch("(.-[%.!?])%s+") do
                sentence = Trim(sentence)
                local len = #sentence
                local s, e = sentence:find(first, 1, true)
                -- (whole words only, and nothing an item link left behind:
                -- "took  and", "picked up .")
                if s and len >= 45 and len <= 170 and not sentence:find('"', 1, true)
                    and not sentence:sub(e + 1, e + 1):find("%a") and not sentence:find("  ", 1, true)
                    and not sentence:find(" [%.,;!?]") then
                    local q = 100 - math.abs(len - 110) / 2
                    if s <= 30 then q = q + 20 end
                    -- (the writer's road line only says who was there)
                    if sentence:find(" on the road ", 1, true) then q = q - 60 end
                    for _, boss in ipairs(bosses or {}) do
                        if sentence:find(boss, 1, true) then q = q + 40 break end
                    end
                    if q >= 60 and (not bestQ or q > bestQ) then best, bestQ = sentence, q end
                end
            end
        end
    end
    return best, bestQ
end

local function BossName(x)
    if type(x) == "table" then x = x.name or x.boss end
    x = type(x) == "string" and Trim(Plain(x)) or ""
    return x ~= "" and x or nil
end

-- One telling: a run, its book, or both. Adds what it holds to every
-- person in its party. bookOnly is true when a second book refers to an
-- adventure already counted, so its run stats are not doubled.
local function Read(map, me, run, st, bookOnly)
    local src = run or st
    local parts = type(src.participants) == "table" and src.participants or (st and st.participants) or {}
    parts = FilterRoster(src, parts)
    local dungeon = src.kind == "dungeon" or src.kind == "raid"
    local bossNames = {}
    for _, x in ipairs(type(src.bossKills) == "table" and src.bossKills or {}) do
        local nm = BossName(x)
        if nm then bossNames[#bossNames + 1] = nm end
    end
    local where = (st and type(st.book) == "table" and st.book.instance) or (dungeon and (src.instanceName or src.title))
    -- (a run named after the city at the door, or one that began outside:
    -- its bosses tell the real place, as the book's header does)
    local real = bossNames[1] and ns.JournalInstanceOfBoss and ns.JournalInstanceOfBoss(bossNames[1]) or nil
    if real and real ~= "" and (not where or where == src.zone or not dungeon) then where, dungeon = real, true end
    if not dungeon then where = src.zone or src.title end
    where = where and Trim(Plain(where)) or nil
    if where == "" then where = nil end
    -- (an open-world place by its zone: "Dun Morogh", not its corner)
    local place = (not dungeon and where) and (where:match("^(.-)%s+%-%s+") or where) or nil
    local errands = (not dungeon) and tonumber(src.questsDone) or 0
    local at = tonumber(src.startTime) or tonumber(st and st.startTime) or 0
    local bosses = type(src.bossKills) == "table" and #src.bossKills or 0
    local deaths = src.deaths
    local duration = tonumber(src.duration) or 0
    local title = st and TitleOf(st) or nil
    local loot = type(src.keyLoot) == "table" and src.keyLoot or {}
    -- the lines each person said in the run (its Full Log: party, raid,
    -- say and yell; never a whisper)
    local said, lines = {}, {}
    -- 1.0: who raised or saved whom (the run's own lines)
    local raised, saved, rescued = {}, {}, {}
    if run and ns.narrator and ns.narrator.Events and me then
        local myFirst = tostring(me):match("^(%S+)")
        local function Me(n) return n and (ns.SameCharacter(n, me) or tostring(n):match("^(%S+)") == myFirst) end
        for _, e in ipairs(ns.narrator.Events(run)) do
            if e.kind == "rez" and Me(e.target) and e.who then raised[tostring(e.who):match("^(%S+)")] = true
            elseif e.kind == "saved" and e.by and Me(e.who) then saved[tostring(e.by):match("^(%S+)")] = true
            elseif e.kind == "saved" and e.who and Me(e.by) then rescued[tostring(e.who):match("^(%S+)")] = true end
        end
    end
    if run and type(run.fullTimeline) == "table" then
        for _, line in ipairs(run.fullTimeline) do
            local tag, who, text = tostring(line or ""):match("^%[[%d:]+%] %[([^%]]+)%] (.-): (.+)$")
            local chan = tag and Trim(tag:match("^([^|]+)") or tag)
            if chan and CHAT[chan] then
                local k = NameOf(who)
                local q = k and Quality(text) or 0
                if k and not ns.IsOocText(text) then lines[k:lower()] = (lines[k:lower()] or 0) + 1 end
                if q > 0 then
                    local cur = said[k:lower()]
                    if not cur or q > cur.q then said[k:lower()] = { text = Trim(text), q = q } end
                end
            end
        end
    end
    -- 1.0 (the author 4 Dec): what made this time together stand out, for each
    -- person in it (Moments.lua; a rez, a save, a boss or loot never does)
    local function Passing(p)
        local secs = type(p) == "table" and tonumber(p.groupSecs) or nil
        return secs and duration > 0 and secs < PASSING_SECS and secs < duration * 0.3
    end
    local mom, few = {}, nil
    if run and ns.moments then
        local present = {}
        for _, p in ipairs(parts) do
            local key = NameOf(p)
            if key and not Passing(p) and not (me and ns.SameCharacter(key, me)) then present[#present + 1] = key:match("^(%S+)") end
        end
        few = #present + 1
        local runWhere = Trim(Plain(run.instanceName or run.title or ""))
        local ok, r = pcall(ns.moments.Read, run, { me = me, where = where, dungeon = dungeon, bosses = bosses,
            duration = duration, present = present,
            usual = dungeon and ns.moments.Usual(B.durations and B.durations[runWhere], where, duration) or nil,
            firstClear = dungeon and B.firstAt ~= nil and B.firstAt[runWhere] == run })
        if ok and type(r) == "table" then mom = r end
    end
    for _, p in ipairs(parts) do
        local key = NameOf(p)
        -- (someone who only passed through the group, a minute or two of a
        -- long evening, shared nothing yet: the telling leaves them out)
        local secs = type(p) == "table" and tonumber(p.groupSecs) or nil
        local passing = secs and duration > 0 and secs < PASSING_SECS and secs < duration * 0.3
        if key and not passing and not (me and ns.SameCharacter(key, me)) then
            local b = Bond(map, key)
            if run and not bookOnly then
                local kinds = {}
                local most = not secs or duration <= 0 or secs >= duration * 0.6
                for k in pairs(mom[key:match("^(%S+)"):lower()] or {}) do
                    -- (1.1.0: what the whole run was, only for who was there for most of it)
                    if most or not RUN_WIDE[k] then kinds[k] = true end
                end
                if dungeon and bosses > 0 and most then kinds.whole = true end
                if place and (errands or 0) > 0 then kinds.errands = true end
                -- (1.1.0: a feature's own bar for this kind of time together)
                if ns.moments.Settle then kinds = ns.moments.Settle(run, key, kinds, { most = most, me = me }) end
                local foe, foeN, foeBoss
                if kinds.hardClear and ns.moments.WipeFoe then foe, foeN, foeBoss = ns.moments.WipeFoe(run) end
                table.insert(b.times, { at = at, secs = duration, where = (dungeon and where) or place or where, dungeon = dungeon,
                    wipes = tonumber(run.wipes) or 0, few = few, kinds = kinds, foe = foe, foeN = foeN, foeBoss = foeBoss })
            end
            if st then
                b.books = b.books + 1
                if title then table.insert(b.titles, { t = title, at = at }) end
            end
            if not bookOnly then
                if dungeon then
                    b.runs = b.runs + 1
                    if where then
                        if not b.visits[where] then table.insert(b.dungeons, { name = where, at = at }) end
                        b.visits[where] = (b.visits[where] or 0) + 1
                    end
                    -- (there for most of the run, or the run never said)
                    if not secs or duration <= 0 or secs >= duration * 0.6 then b.whole = b.whole + 1 end
                    if deaths ~= nil and where then
                        if (tonumber(deaths) or 0) > 0 then b.fell[where] = true elseif bosses > 0 then b.clean[where] = true end
                    end
                    -- 1.0: a run that stood out, for them (only a run's own data)
                    if run and where then
                        local first = key:match("^(%S+)")
                        local wipes = tonumber(run.wipes) or 0
                        local n = lines[key:lower()] or 0
                        local stood = false
                        if raised[first] then b.raisedYou[where], stood = true, true end
                        if saved[first] then b.savedYou[where], stood = true, true end
                        if rescued[first] then b.youSaved[where], stood = true, true end
                        if wipes >= ns.LETTER_EPIC_WIPES and bosses >= 2 then
                            b.wipedCleared[where], stood = math.max(b.wipedCleared[where] or 0, wipes), true
                        end
                        if duration >= ns.LETTER_EPIC_SECS then b.longRun[where], stood = true, true end
                        if n >= ns.LETTER_EPIC_LINES then b.talked[where], stood = math.max(b.talked[where] or 0, n), true end
                        if stood and (not secs or duration <= 0 or secs >= duration * 0.6) then b.epic = b.epic + 1 end
                    end
                    -- (the last boss of the fullest visit)
                    if where and bossNames[1] and #bossNames >= ((b.finalOf or {})[where] or 0) then
                        b.finalOf = b.finalOf or {}
                        b.finalOf[where] = #bossNames
                        b.finals[where] = bossNames[#bossNames]
                    end
                elseif place then
                    if not b.placeSeen[place] then
                        b.placeSeen[place] = true
                        table.insert(b.places, { name = place, at = at })
                    end
                    b.errands = b.errands + (errands or 0)
                end
                b.bosses = b.bosses + bosses
            end
            local night = ns.MetEvening and ns.MetEvening(at) or at
            if at > 0 and not b.nights[night] then b.nights[night] = true b.evenings = b.evenings + 1 end
            if at > 0 then
                b.first = (b.first and math.min(b.first, at)) or at
                b.last = (b.last and math.max(b.last, at)) or at
                -- 1.1.0: the newest book (or run, when it has no book) you shared
                if not b.lastBookAt or at >= b.lastBookAt then
                    b.lastBookAt = at
                    b.lastBookId = (st and st.id) or (run and run.id) or nil
                end
            end
            if type(p) == "table" then
                -- (the newest telling knows them best)
                if not b.seenAt or at >= b.seenAt then
                    b.seenAt = at
                    b.classFile = p.classFile or b.classFile
                    b.race = p.raceName or b.race
                    b.raceId = tonumber(p.race) or b.raceId
                    b.sex = (p.sex == 2 or p.sex == 3) and p.sex or b.sex
                    b.level = tonumber(p.level) or b.level
                    local role = p.role
                    if role == "TANK" or role == "HEALER" or role == "DAMAGER" then b.role = role end
                end
            end
            -- the best thing they came home with
            for _, l in ipairs(loot) do
                if type(l) == "table" and NameOf(l.looter) and ns.SameCharacter(NameOf(l.looter), key) then
                    local q = tonumber(l.q) or 0
                    local name = Trim(Plain(l.plain or ""):gsub("^%[", ""):gsub("%]$", ""))
                    if name ~= "" and (not b.item or q > b.item.quality) then
                        b.item = { name = name, quality = q, where = where }
                    end
                end
            end
            -- a line they said: the run's own words first, the book's next
            -- (the book's quote first: the book chose it as worth telling)
            local line = said[key:lower()]
            local text, q = line and line.text, line and line.q
            if st then
                local bt, bq = QuoteInBook(st.story, key)
                if bt and (not q or bq + 40 > q) then text, q = bt, bq + 40 end
            end
            if text and (not b.quote or q > b.quote.q) then b.quote = { text = text, q = q, where = where, at = at } end
            -- a sentence the book tells about them
            if st then
                local deed, dq = DeedInBook(st.story, key, bossNames)
                if deed then table.insert(b.deeds, { text = deed, q = dq, where = where, book = title }) end
            end
        end
    end
end

-- Everyone in your books and runs (cached until either changes)
-- (every character's, for the preview: all runs and books on the account,
-- and none of your own characters is ever a letter)
local function Everyone()
    local db = RetoldDB
    local runs, books, mine = {}, {}, {}
    for _, a in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
        if type(a) == "table" and not a.shared then runs[#runs + 1] = a end
    end
    for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
        if type(st) == "table" and (st.story or "") ~= "" then books[#books + 1] = st end
    end
    for name in pairs(type(db.chars) == "table" and db.chars or {}) do mine[#mine + 1] = name end
    for _, x in ipairs(runs) do if ns.OwnerOf and ns.OwnerOf(x) then mine[#mine + 1] = ns.OwnerOf(x) end end
    return runs, books, mine, ns.BondReceipts and ns.BondReceipts(true) or {}
end

-- A receipt read into the bonds: only the time together and its moments
local function ReadReceipt(map, me, r)
    local at = tonumber(r.at) or 0
    if at <= 0 or type(r.people) ~= "table" then return end
    local moments = type(r.moments) == "table" and r.moments or {}
    for _, name in ipairs(r.people) do
        local key = NameOf(name)
        if key and not (me and ns.SameCharacter(key, me)) then
            local b = Bond(map, key)
            local kinds = {}
            for _, k in ipairs(type(moments[name]) == "table" and moments[name] or {}) do kinds[k] = true end
            table.insert(b.times, { at = at, secs = tonumber(r.secs) or 0, where = r.zone, dungeon = r.kind == "dungeon",
                wipes = tonumber(r.wipes) or 0, few = tonumber(r.few), kinds = kinds, foe = r.foe, foeN = r.foeN,
                foeBoss = r.foeBoss, receipt = true })
            b.receipts = (b.receipts or 0) + 1
            local night = ns.MetEvening and ns.MetEvening(at) or at
            if not b.nights[night] then b.nights[night] = true b.evenings = b.evenings + 1 end
            b.first = (b.first and math.min(b.first, at)) or at
            b.last = (b.last and math.max(b.last, at)) or at
        end
    end
end
B.Read = function(map, me, run) return Read(map, me, run, nil) end

function ns.Bonds(everyone)
    if type(RetoldDB) ~= "table" then return {} end
    local runs, books, mine, receipts
    if everyone then
        runs, books, mine, receipts = Everyone()
    else
        runs = ns.MyRuns and ns.MyRuns() or {}
        books = ns.GetStories and ns.GetStories() or {}
        receipts = ns.BondReceipts and ns.BondReceipts() or {}
    end
    local me = ns.Me and ns.Me() or nil
    local lastR = receipts[#receipts]
    local stamp = (everyone and "all:" or "") .. tostring(me) .. ":" .. #runs .. ":" .. #books .. ":"
        .. tostring(books[1] and books[1].importedAt) .. ":" .. tostring(runs[1] and runs[1].id) .. ":"
        .. #receipts .. ":" .. tostring(lastR and lastR.at) .. ":" .. tostring(lastR and lastR.people and #lastR.people)
        .. ":" .. tostring(B.gen or 0)
    local slot = everyone and "all" or "mine"
    B.caches = B.caches or {}
    local c = B.caches[slot]
    if c and c.stamp == stamp then return c.map end
    local map, used, seenRunId = {}, {}, {}
    -- (each dungeon's run times and your first clear there, for Moments.lua)
    B.durations, B.firstAt = {}, {}
    for _, run in ipairs(runs) do
        if type(run) == "table" and (run.kind == "dungeon" or run.kind == "raid") then
            local w = Trim(Plain(run.instanceName or run.title or ""))
            local d = tonumber(run.duration) or 0
            if d > 0 then
                B.durations[w] = B.durations[w] or {}
                table.insert(B.durations[w], d)
            end
            local cur = B.firstAt[w]
            if type(run.bossKills) == "table" and #run.bossKills >= 2 and (not cur or (tonumber(run.startTime) or 0) < (tonumber(cur.startTime) or 0)) then
                B.firstAt[w] = run
            end
        end
    end
    for _, st in ipairs(books) do
        if type(st) == "table" and not st.example and not ns.IsGift(st) then
            local run = st.runId and ns.FindAdventure and ns.FindAdventure(st.runId) or nil
            local dup = (run and used[run]) or (st.runId and seenRunId[st.runId]) or false
            if run then used[run] = true end
            if st.runId then seenRunId[st.runId] = true end
            pcall(Read, map, me, dup and nil or run, st, dup)
        end
    end
    -- (a run that counts is read in full; a quiet one through its receipt,
    -- saved or, while the run is still in the Journal, made here)
    local counted, saved = {}, {}
    for _, run in ipairs(runs) do
        if type(run) == "table" and run.id and (used[run] or ns.RunCounts(run)) then counted[run.id] = true end
    end
    for _, st in ipairs(books) do
        if type(st) == "table" and st.runId then counted[st.runId] = true end
    end
    for _, r in ipairs(receipts) do
        if type(r) == "table" and not (r.runId and counted[r.runId]) then
            if r.runId then saved[r.runId] = true end
            pcall(ReadReceipt, map, me, r)
        end
    end
    for _, run in ipairs(runs) do
        if not used[run] and ns.RunCounts(run) then
            pcall(Read, map, me, run, nil)
        elseif not used[run] and type(run) == "table" and run.capture == "quiet" and run.id and not saved[run.id]
            and ns.BondReceiptOf then
            local ok, r = pcall(ns.BondReceiptOf, run, me)
            if ok and r then pcall(ReadReceipt, map, me, r) end
        end
    end
    for _, other in ipairs(mine or {}) do
        for k in pairs(map) do if ns.SameCharacter(k, other) then map[k] = nil end end
    end
    for _, b in pairs(map) do
        table.sort(b.dungeons, function(x, y) return x.at < y.at end)
        table.sort(b.titles, function(x, y) return x.at > y.at end)
        table.sort(b.places, function(x, y) return x.at < y.at end)
        table.sort(b.deeds, function(x, y) return x.q > y.q end)
        if ns.moments then ns.moments.Link(b.times) end
        b.nights, b.placeSeen, b.finalOf = nil, nil, nil
    end
    B.caches[slot] = { map = map, stamp = stamp }
    return map
end

function ns.Bond(name, everyone)
    if type(name) ~= "string" then return nil end
    local all = ns.Bonds(everyone)
    if all[name] then return all[name] end
    for k, b in pairs(all) do if ns.SameCharacter(k, name) then return b end end
    return nil
end

-- How much you shared (only for the order; never shown or worded)
function ns.BondWeight(b)
    if type(b) ~= "table" then return 0 end
    return (b.books or 0) * 100 + (b.runs or 0) * 30 + (b.whole or 0) * 20 + (b.evenings or 0) * 15
        + (b.bosses or 0) * 2 + (b.quote and 10 or 0)
end

function B.Forget() B.caches = nil B.gen = (B.gen or 0) + 1 end
-- (a book kept, renamed or thrown away; the counts in the stamp catch the rest)
ns.Listen("storyAdded", B.Forget)
ns.Listen("shelfChanged", B.Forget)
ns.Listen("bondReceipt", B.Forget)
ns.Listen("runJudged", B.Forget)
