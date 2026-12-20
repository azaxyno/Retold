local ADDON_NAME, ns = ...

-- =========================================================
-- FINDING A BOOK (0.8.3): what the Library's close-up shelf groups its
-- books by, and how it searches them. A book is found by what people
-- remember of an adventure: where it was, who was there, roughly when,
-- and something that happened (a title word, a boss).
--
-- Plain facts only (the place's name, the kind of place, the friends'
-- names, the time in seconds, the writer's name, the bosses); the shelf
-- words them where it shows them (UI_ShelfIndex.lua), so the in-character
-- telling can word them its own way later. Works for stories and for
-- recordings with no story yet (the Unfinished shelf): both carry the
-- run's fields.
-- =========================================================

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- True when `name` is one of Forever's dungeons (ns.DUNGEONS)
local dungeonNames
function ns.IsDungeonName(name)
    if type(name) ~= "string" or name == "" then return false end
    if not dungeonNames then
        dungeonNames = {}
        for _, d in ipairs(ns.DUNGEONS or {}) do
            if type(d) == "table" and type(d[1]) == "string" then dungeonNames[d[1]:lower()] = true end
        end
    end
    return dungeonNames[name:lower()] == true
end

-- The plain facts of a story or a run:
-- { title, place, kind ("dungeon" | "raid" | "world"), friends = { names },
--   time (seconds or nil), author (or nil), bosses = { names } }
-- (1.4 polish) A saved book's facts and ledger numbers are kept by
-- (st.id, length of its story): a tab switch read them again for every
-- book on the shelf. A run or anything without an id and a story is read
-- fresh every time. Forgotten when a book is made, deleted, read, given,
-- renamed or a companion changes (the friends' names follow the roster).
local FactsCache = { facts = {}, ledger = {} }
ns.bookFactsCache = FactsCache
local function CacheKey(item)
    if type(item) ~= "table" or item.id == nil or type(item.story) ~= "string" then return nil end
    -- (the id and the story's length, and the few plain facts a book may
    -- change in place without its story: title, time, roster, lords, falls)
    return table.concat({ tostring(item.id), #item.story, tostring(item.title), tostring(item.startTime),
        tostring(item.startDate), tostring(item.duration), tostring(item.endTime), tostring(item.deaths), tostring(item.kind),
        type(item.participants) == "table" and #item.participants or -1, type(item.bossKills) == "table" and #item.bossKills or -1,
        type(item.shared) == "table" and tostring(item.shared.author or item.shared.from) or "-", tostring(item.char) }, "\001")
end
function FactsCache.Forget() FactsCache.facts, FactsCache.ledger = {}, {} end
if ns.Listen then
    for _, sig in ipairs({ "storyAdded", "storyDeleted", "talesChanged", "shareReceived", "shelfChanged",
                           "charRenamed", "companionChanged", "metChanged", "chronicleChanged" }) do
        ns.Listen(sig, FactsCache.Forget)
    end
end
local function Cached(which, item, make, label)
    local key = CacheKey(item)
    local PF = ns.perf
    local t0 = PF and PF.cur and PF.Clock()
    local hit = key and FactsCache[which][key]
    local was = hit ~= nil
    if not hit then
        hit = make(item)
        if key then FactsCache[which][key] = hit end
    end
    if t0 then PF.Add(label, (PF.Clock() or t0) - t0, was) end
    return hit
end

local BookFactsRead
function ns.BookFacts(item)
    return Cached("facts", item, BookFactsRead, "BookFacts")
end
BookFactsRead = function(item)
    if type(item) ~= "table" then return { title = "", place = "", kind = "world", friends = {}, bosses = {} } end
    local info = ns.GetBookInfo(item)
    local place = Trim(info.instance)
    if place == "" then place = Trim(info.zone) end
    local kind = item.kind
    if kind ~= "dungeon" and kind ~= "raid" then kind = "world" end
    -- (a recording that started outside and walked in is saved as the
    -- open world; a place that is one of the dungeons is shelved with
    -- the dungeons all the same)
    if kind == "world" and ns.IsDungeonName and ns.IsDungeonName(place) then kind = "dungeon" end
    -- the friends: everyone in the roster but the book's own character
    -- (a friend's gift: but you, the reader; the giver is a friend)
    local me = ns.OwnerOf(item) or (ns.Me and ns.Me()) or nil
    local friends = {}
    for _, p in ipairs(ns.MergedRoster and ns.MergedRoster(item.participants or {}) or (item.participants or {})) do
        local name = type(p) == "table" and ns.StripColors(tostring(p.name or "")) or ""
        name = Trim(name)
        if name ~= "" and not (me and ns.SameCharacter(name, me)) then friends[#friends + 1] = name end
    end
    -- (a book saved only with its party line: the names from it)
    if #friends == 0 and info.party and info.party ~= "" and type(item.participants) ~= "table" then
        for n in tostring(info.party):gmatch("[^,]+") do
            n = Trim(n)
            if n ~= "" and not (me and ns.SameCharacter(n, me)) then friends[#friends + 1] = n end
        end
    end
    local bosses = {}
    for _, b in ipairs(type(item.bossKills) == "table" and item.bossKills or {}) do
        if type(b) == "string" and b ~= "" then bosses[#bosses + 1] = b end
    end
    local t = tonumber(item.startTime) or ns.StampTime(item.startDate) or ns.StampTime(info.date)
    -- who wrote it: the friend who gave it, or the character it belongs to
    local author = type(item.shared) == "table" and (item.shared.author or item.shared.from) or ns.OwnerOf(item) or item.char
    if type(item.shared) == "table" and type(author) == "string" and ns.ShortName then author = ns.ShortName(author) end
    author = type(author) == "string" and Trim(ns.StripColors(author)) or nil
    if author == "" then author = nil end
    return {
        title = ns.StripColors(tostring(info.name or info.title or "")),
        place = place,
        kind = kind,
        friends = friends,
        time = t,
        author = author,
        bosses = bosses,
    }
end

-- =========================================================
-- Show: All, Dungeons or World (the Journal's tabs, same words). Raids
-- stand with the dungeons until raids are supported.
-- =========================================================
ns.SHELF_SHOWS = { "ALL", "DUNGEON", "WORLD" }

function ns.ShelfShows(item, show)
    if show == nil or show == "ALL" then return true end
    local kind = type(item) == "table" and item.kind or "world"
    if show == "DUNGEON" then return kind == "dungeon" or kind == "raid" end
    if show == "WORLD" then return kind ~= "dungeon" and kind ~= "raid" end
    return true
end

-- The items of `list` that `show` keeps, in the same order
function ns.ShelfFilter(list, show)
    if show == nil or show == "ALL" then return list end
    local out = {}
    for _, it in ipairs(list or {}) do
        if ns.ShelfShows(it, show) then out[#out + 1] = it end
    end
    return out
end

-- =========================================================
-- Groups: the shelf's arrangement ("shelfSort")
--   PLACE  - a group per place: dungeons, then raids, then the open
--            world, each A to Z
--   FRIEND - a group per friend (a book with two friends stands under
--            both), most books together first; the books with no friend
--            last ({ alone = true })
--   DATE   - (Round B1) this week (the last 7 days), then a group per
--            month, newest first ({ week = true } for this week)
--   MANUAL - the order the list came in, a group for each run of books
--            side by side from the same place (so the shelf keeps its
--            markers and contents list); a place can come back later
--            as a group of its own
-- Each group: { key, name, kind, time, alone, items } with the newest
-- book first (MANUAL keeps the list's order). `facts` (optional) maps an
-- item to its ns.BookFacts, so a caller can share them.
-- =========================================================
local KIND_RANK = { dungeon = 1, raid = 2, world = 3 }

-- (Round B1, audit A7) When groups by "this week" (the last 7 days) and
-- then by month, not by day: one plaque a day filled the boards. The
-- week's key sorts before every month's ("w" > any digit).
ns.WHEN_WEEK = 7 * 86400
local function WhenKey(t)
    if not t or not date then return "0" end
    local now = time and time() or 0
    if now - t < ns.WHEN_WEEK then return "week" end
    local d = date("*t", t)
    if type(d) ~= "table" then return "0" end
    return string.format("%04d%02d", d.year, d.month)
end
ns.WhenKey = WhenKey

function ns.GroupBooks(list, mode, facts)
    list = list or {}
    facts = facts or {}
    local function F(it)
        local f = facts[it]
        if not f then f = ns.BookFacts(it) facts[it] = f end
        return f
    end
    if mode ~= "PLACE" and mode ~= "FRIEND" and mode ~= "DATE" then
        local runs, last = {}, nil
        for _, it in ipairs(list) do
            local f = F(it)
            local key = f.kind .. ":" .. f.place:lower()
            if key ~= last then
                runs[#runs + 1] = { key = #runs + 1 .. "|" .. key, name = f.place, kind = f.kind, items = {} }
                last = key
            end
            local items = runs[#runs].items
            items[#items + 1] = it
        end
        return runs, facts
    end
    local groups, byKey = {}, {}
    local function Put(key, it, make)
        local g = byKey[key]
        if not g then
            g = make()
            g.key, g.items = key, {}
            byKey[key] = g
            groups[#groups + 1] = g
        end
        g.items[#g.items + 1] = it
    end
    for _, it in ipairs(list) do
        local f = F(it)
        if mode == "PLACE" then
            Put(f.kind .. ":" .. f.place:lower(), it, function() return { name = f.place, kind = f.kind } end)
        elseif mode == "DATE" then
            local key = WhenKey(f.time)
            Put(key, it, function() return { name = "", time = f.time, week = key == "week" or nil } end)
        else
            if #f.friends == 0 then
                Put("", it, function() return { name = "", alone = true } end)
            end
            local seen = {}
            for _, name in ipairs(f.friends) do
                local low = name:lower()
                if not seen[low] then
                    seen[low] = true
                    Put("@" .. low, it, function() return { name = name } end)
                end
            end
        end
    end
    local function Newer(a, b)
        local ta, tb = F(a).time or 0, F(b).time or 0
        if ta ~= tb then return ta > tb end
        return tostring(a.id) < tostring(b.id)
    end
    for _, g in ipairs(groups) do
        table.sort(g.items, Newer)
        -- a week's or a month's group keeps the time of its newest book
        if mode == "DATE" then g.time = F(g.items[1]).time end
    end
    table.sort(groups, function(a, b)
        if mode == "PLACE" then
            local ra, rb = KIND_RANK[a.kind] or 9, KIND_RANK[b.kind] or 9
            if ra ~= rb then return ra < rb end
            -- (a book with no place known goes last in its kind)
            if (a.name == "") ~= (b.name == "") then return b.name == "" end
            return a.name:lower() < b.name:lower()
        elseif mode == "DATE" then
            return a.key > b.key
        end
        if (a.alone and true or false) ~= (b.alone and true or false) then return b.alone and true or false end
        if #a.items ~= #b.items then return #a.items > #b.items end
        return a.name:lower() < b.name:lower()
    end)
    return groups, facts
end

-- =========================================================
-- Search: every word typed must be found in the book's title, its place,
-- a friend's name, a boss or its day (any order, any case). Returns the
-- books that match, in the list's order, and for each the first thing
-- it matched that is not its title or place ({ field = "friend" |
-- "boss", value = the name }), so the shelf can say why.
-- =========================================================
local function Words(text)
    local words = {}
    for w in tostring(text or ""):gsub("||", "|"):lower():gmatch("%S+") do words[#words + 1] = w end
    return words
end

function ns.FindBooks(list, text, facts)
    local words = Words(text)
    facts = facts or {}
    if #words == 0 then return {}, {}, facts end
    local out, why = {}, {}
    for _, it in ipairs(list or {}) do
        local f = facts[it]
        if not f then f = ns.BookFacts(it) facts[it] = f end
        local info = ns.GetBookInfo(it)
        local c = ns.ChronicleOf and it.id and ns.ChronicleOf(it.id) or nil
        local plain = table.concat({ f.title, f.place, Trim(info.zone), tostring(info.date or ""),
            ns.ShortDay and ns.ShortDay(info.date) or "", c and c.title or "" }, " "):lower()
        local all, reason = true, nil
        for _, w in ipairs(words) do
            if not plain:find(w, 1, true) then
                local hit
                for _, name in ipairs(f.friends) do
                    if name:lower():find(w, 1, true) then hit = { field = "friend", value = name } break end
                end
                if not hit then
                    for _, name in ipairs(f.bosses) do
                        if name:lower():find(w, 1, true) then hit = { field = "boss", value = name } break end
                    end
                end
                if not hit then all = false break end
                reason = reason or hit
            end
        end
        if all then
            out[#out + 1] = it
            why[it] = reason
        end
    end
    return out, why, facts
end

-- What the search line offers while you type: the places, titles and
-- friends among `list` that hold `text` (two letters at least), each
-- { name, count } (a title: { name, item }), most books first, at most
-- `max` of each (default 3)
function ns.FindHints(list, text, max, facts)
    local s = Trim(tostring(text or ""):gsub("||", "|")):lower()
    local out = { places = {}, titles = {}, friends = {} }
    if #s < 2 then return out end
    max = tonumber(max) or 3
    facts = facts or {}
    local places, friends = {}, {}
    for _, it in ipairs(list or {}) do
        local f = facts[it]
        if not f then f = ns.BookFacts(it) facts[it] = f end
        if f.place ~= "" and f.place:lower():find(s, 1, true) then
            local low = f.place:lower()
            places[low] = places[low] or { name = f.place, count = 0 }
            places[low].count = places[low].count + 1
        end
        if f.title ~= "" and f.title:lower():find(s, 1, true) then
            out.titles[#out.titles + 1] = { name = f.title, item = it, time = f.time or 0 }
        end
        for _, name in ipairs(f.friends) do
            if name:lower():find(s, 1, true) then
                local low = name:lower()
                friends[low] = friends[low] or { name = name, count = 0 }
                friends[low].count = friends[low].count + 1
            end
        end
    end
    local function Ranked(map)
        local l = {}
        for _, v in pairs(map) do l[#l + 1] = v end
        table.sort(l, function(a, b)
            if a.count ~= b.count then return a.count > b.count end
            return a.name:lower() < b.name:lower()
        end)
        return l
    end
    out.places, out.friends = Ranked(places), Ranked(friends)
    table.sort(out.titles, function(a, b) return a.time > b.time end)
    for _, key in ipairs({ "places", "titles", "friends" }) do
        for i = #out[key], max + 1, -1 do table.remove(out[key], i) end
    end
    return out
end

-- =========================================================
-- 1.4 (the new study's bookcase): the newest `max` group adventures that
-- are books, newest first. Not a solo zone book (a living volume), not a
-- recording with no story yet (those are no stories), not a friend's gift
-- unless it was kept (moved off the Gifts shelf onto a shelf of its own).
-- =========================================================
function ns.CaseBooks(max)
    max = tonumber(max) or 36
    local out = {}
    for _, st in ipairs(ns.GetStories and ns.GetStories() or {}) do
        local gift = ns.IsGift and ns.IsGift(st)
        local kept = not gift or (st.shelf ~= nil and st.shelf ~= (ns.GIFT_SHELF and ns.GIFT_SHELF.id or "gifts"))
        if type(st) == "table" and st.volumeId == nil and kept then out[#out + 1] = st end
    end
    if ns.SortStories then ns.SortStories(out, "DATE") end
    local total = #out
    for i = #out, max + 1, -1 do out[i] = nil end
    return out, total
end

-- =========================================================
-- (1.4 window, wave 3, package 3C) The Adventures place's lists: every
-- group adventure in one place, read here so the screen only words them.
--
--   ns.AdventureBooks(kind, shelfId) -> the books, newest first
--     kind     "all" | "dungeon" | "raid" | "party" | "gifts"
--              (all: dungeons, raids and the open world; party: the open
--              world with someone else there; gifts: books friends shared)
--     shelfId  nil or "all": every shelf; else only the books on it
--     Left out always: a solo zone's book (it carries volumeId: My
--     Journey keeps it) and the first visit's example. A gift stands only
--     under "gifts".
--   ns.AdventureDrafts() -> { writing = { {adv, live} ... }, notBound = { {adv} ... } }
--     writing   the run being recorded (live = true), then this
--               character's saved runs with no book yet that were not kept
--               quiet: they wait to be written
--     notBound  the runs kept quiet with no book (the Journal's Not bound)
--     Each newest first. Plain facts; nothing is written.
-- In character later: the same lists, worded as a shelf and a writing desk.
-- =========================================================
ns.ADVENTURE_KINDS = { "all", "dungeon", "raid", "party", "gifts" }

local function KindKeeps(kind, st, f)
    if kind == "gifts" then return ns.IsGift(st) end
    if ns.IsGift(st) then return false end
    if kind == nil or kind == "all" then return true end
    if kind == "party" then return f.kind == "world" and #f.friends > 0 end
    return f.kind == kind
end

function ns.AdventureBooks(kind, shelfId)
    local out, at = {}, {}
    local ok, list = pcall(ns.GetStories)
    for _, st in ipairs(ok and list or {}) do
        if type(st) == "table" and not st.example and st.volumeId == nil then
            local okF, f = pcall(ns.BookFacts, st)
            local onShelf = shelfId == nil or shelfId == "all" or ns.StoryShelf(st) == shelfId
            if okF and f and onShelf and KindKeeps(kind, st, f) then
                out[#out + 1] = st
                at[st] = tonumber(f.time) or 0
            end
        end
    end
    table.sort(out, function(a, b)
        if at[a] ~= at[b] then return at[a] > at[b] end
        local ia, ib = tonumber(a.importedAt) or 0, tonumber(b.importedAt) or 0
        if ia ~= ib then return ia > ib end
        return tostring(a.id) < tostring(b.id)
    end)
    return out
end

local function RunTime(adv)
    return tonumber(adv.startTime) or ns.StampTime(adv.startDate) or tonumber(adv.endTime) or 0
end

-- (Round B1, audit A16) out.solo: saved solo recordings of this character
-- that have no book (My Journey's own volumes are not recordings), newest
-- first, never the one being recorded. Before 1.4 they had no home; now
-- they can be seen and thrown away, never bound.
function ns.AdventureDrafts()
    local out = { writing = {}, notBound = {}, solo = {} }
    local active = ns.GetActiveAdventure and ns.GetActiveAdventure() or nil
    local saved = {}
    -- (1.4 Pass 1b: a solo session has no row here: My Journey keeps it)
    if type(active) == "table" and ns.SoloRun and ns.SoloRun(active) then active = nil end
    local liveId = ns.GetActiveAdventure and ns.GetActiveAdventure()
    liveId = type(liveId) == "table" and liveId.id or nil
    for _, adv in ipairs(ns.MyRuns and ns.MyRuns() or {}) do
        if type(adv) == "table" and adv.id ~= liveId and (not active or adv.id ~= active.id)
            and not (ns.RunHasStory and ns.RunHasStory(adv)) then
            if ns.SoloRun and ns.SoloRun(adv) then
                out.solo[#out.solo + 1] = adv
            else
                saved[#saved + 1] = adv
            end
        end
    end
    local function Newest(a, b)
        local ta, tb = RunTime(a), RunTime(b)
        if ta ~= tb then return ta > tb end
        return tostring(a.id) > tostring(b.id)
    end
    table.sort(saved, Newest)
    table.sort(out.solo, Newest)
    if type(active) == "table" then out.writing[1] = { adv = active, live = true } end
    for _, adv in ipairs(saved) do
        if adv.capture == "quiet" then
            out.notBound[#out.notBound + 1] = { adv = adv }
        else
            out.writing[#out.writing + 1] = { adv = adv }
        end
    end
    return out
end

-- =========================================================
-- (1.4 window, Build 3) The walnut bookcase under the Adventures tab: the
-- plain facts its words are made of. Read only; nothing is written.
--
--   ns.SHELF_SHOWS_14            the foot rail's Show in the 1.4 window
--   ns.AdventureShows(st, show)  ALL | DUNGEON | RAID | PARTY | WORLD
--       PARTY  an open-world book that is not a book of solo play
--       WORLD  a book of solo play (ns.SoloStory: an old solo book or a
--              bound My Journey volume)
--   ns.BookKindWord(st)          dungeon | raid | world | party (the same split)
--   ns.AdventureFilter(list, show), ns.ShelfHasSolo(list)
--   ns.PartyWords(st)    "party of 4" | "alone" | nil (lower case: the
--                        caller capitalises a line that starts with it)
--   ns.ShelfCaption(st)  "2 Dec, party of 4" | "2 Dec, alone" | "2 Dec"
--   ns.ShelfSlipFacts(st) { title, quote, party, names, spoil } for the
--                        hover slip; the quote is the back cover's own,
--                        as typed (only the game's codes taken out)
--   ns.UnreadBookIds()   { [storyId] = true } as ns.UnreadCounts counts
-- In character later: the same facts, worded as a shelf's tags.
-- =========================================================
ns.SHELF_SHOWS_14 = { "ALL", "DUNGEON", "RAID", "PARTY", "WORLD" }

-- (Build 3b) the one split of a book by its kind, written once: "dungeon",
-- "raid", "world" (a book of solo play, ns.SoloStory) or "party" (every other
-- one). The bookcase's Show and the cover's bezel both read it.
function ns.BookKindWord(st)
    if type(st) ~= "table" then return nil end
    local kind = st.kind or "world"
    if kind == "dungeon" or kind == "raid" then return kind end
    if ns.SoloStory and ns.SoloStory(st) then return "world" end
    return "party"
end

function ns.AdventureShows(st, show)
    if show == nil or show == "ALL" then return true end
    if type(st) ~= "table" then return false end
    local word = ns.BookKindWord(st)
    if show == "DUNGEON" or show == "RAID" or show == "WORLD" or show == "PARTY" then return word == show:lower() end
    return true
end

function ns.AdventureFilter(list, show)
    if show == nil or show == "ALL" then return list or {} end
    local out = {}
    for _, st in ipairs(list or {}) do
        if ns.AdventureShows(st, show) then out[#out + 1] = st end
    end
    return out
end

function ns.ShelfHasSolo(list)
    for _, st in ipairs(list or {}) do
        if ns.SoloStory and ns.SoloStory(st) then return true end
    end
    return false
end

function ns.PartyWords(st)
    if type(st) ~= "table" then return nil end
    if ns.SoloStory and ns.SoloStory(st) then return "alone" end
    local n = 0
    if ns.tale and ns.tale.Party then
        local ok, party = pcall(ns.tale.Party, st)
        n = ok and type(party) == "table" and #party or 0
    end
    if n <= 0 then return nil end
    if n == 1 then return "alone" end
    return "party of " .. n
end

local function DayOf(st)
    local ok, f = pcall(ns.BookFacts, st)
    local t = ok and type(f) == "table" and f.time or nil
    if not (t and date and ns.ShortDay) then return nil end
    local okD, day = pcall(function() return ns.ShortDay(date("%Y-%m-%d %H:%M", t)) end)
    return okD and day ~= "" and day or nil
end

function ns.ShelfCaption(st)
    local day, party = DayOf(st), ns.PartyWords(st)
    if day and party then return day .. ", " .. party end
    if day then return day end
    if party then return (party:gsub("^%l", string.upper)) end
    return ""
end

-- the first quoted line of the back cover's own words, as typed
local function BackQuote(st)
    local back = type(st.book) == "table" and st.book.back or nil
    if type(back) ~= "string" or back == "" then return nil end
    local plain = ns.StripColors and ns.StripColors(back) or back
    for q in plain:gmatch('"([^"]+)"') do
        local line = Trim(q)
        -- (a line the game's fonts cannot draw is left out, never changed)
        if line ~= "" and #line <= 160 and not line:find("[\128-\255]") then return line end
    end
    return nil
end

function ns.ShelfSlipFacts(st)
    if type(st) ~= "table" then return nil end
    local okF, f = pcall(ns.BookFacts, st)
    f = okF and type(f) == "table" and f or {}
    local names = {}
    if ns.tale and ns.tale.Party and not (ns.SoloStory and ns.SoloStory(st)) then
        local ok, party = pcall(ns.tale.Party, st)
        for _, p in ipairs(ok and party or {}) do names[#names + 1] = p.first or p.name end
    end
    local spoil
    if ns.tale and ns.tale.Spoils then
        local ok, top = pcall(ns.tale.Spoils, st, 1)
        local it = ok and type(top) == "table" and top[1] or nil
        if it and type(it.name) == "string" then spoil = ns.StripColors and ns.StripColors(it.name) or it.name end
    end
    return { title = f.title or tostring(st.title or ""), quote = BackQuote(st), party = ns.PartyWords(st),
        names = names, spoil = spoil, day = DayOf(st), place = f.place }
end

function ns.UnreadBookIds()
    local out = {}
    local ok, list = pcall(function() return ns.NewTales and ns.NewTales() or {} end)
    for _, st in ipairs(ok and list or {}) do
        if type(st) == "table" and st.id and (not ns.BookIsNews or ns.BookIsNews(st)) and not st.isSimulated then out[st.id] = true end
    end
    return out
end

-- =========================================================
-- (Round B1) The List view's plain numbers of a book, read only, from the
-- book alone: { secs, bosses, falls, friends }. A part that is not known is
-- nil (a gift or an old bare book shows what it has). The falls follow the
-- stand's "known" rule: no fall is a fact only where the run was kept.
-- The List view words them ("1h 47m, 6 bosses, 7 falls"); in character it
-- would read "six lords fell, seven times someone went down".
-- =========================================================
local LedgerRead
function ns.BookLedgerNumbers(st)
    return Cached("ledger", st, LedgerRead, "BookLedgerNumbers")
end
LedgerRead = function(st)
    if type(st) ~= "table" then return {} end
    local secs = tonumber(st.duration)
    if not secs and tonumber(st.endTime) and tonumber(st.startTime) then secs = st.endTime - st.startTime end
    secs = secs and math.floor(secs) or nil
    if secs and secs < 60 then secs = nil end
    local bosses
    if type(st.bossKills) == "table" and #st.bossKills > 0 then bosses = #st.bossKills end
    local falls
    if ns.tale and ns.tale.Falls then
        local ok, f = pcall(ns.tale.Falls, st)
        local n = ok and type(f) == "table" and tonumber(f.n) or nil
        if n and (n > 0 or tonumber(st.deaths) ~= nil or (ns.StoryRun and ns.StoryRun(st) ~= nil)) then falls = n end
    end
    local okF, f = pcall(ns.BookFacts, st)
    local friends = okF and type(f) == "table" and f.friends or {}
    return { secs = secs, bosses = bosses, falls = falls, friends = friends }
end
