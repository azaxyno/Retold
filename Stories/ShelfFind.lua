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
function ns.BookFacts(item)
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
--   DATE   - a group per day, newest first
--   MANUAL - the order the list came in, a group for each run of books
--            side by side from the same place (so the shelf keeps its
--            markers and contents list); a place can come back later
--            as a group of its own
-- Each group: { key, name, kind, time, alone, items } with the newest
-- book first (MANUAL keeps the list's order). `facts` (optional) maps an
-- item to its ns.BookFacts, so a caller can share them.
-- =========================================================
local KIND_RANK = { dungeon = 1, raid = 2, world = 3 }

local function DayKey(t)
    if not t or not date then return "0" end
    local d = date("*t", t)
    if type(d) ~= "table" then return "0" end
    return string.format("%04d%02d%02d", d.year, d.month, d.day)
end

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
            Put(DayKey(f.time), it, function() return { name = "", time = f.time } end)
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
        -- a day's group keeps the time of its newest book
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
