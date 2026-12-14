-- Retold - NarratorSeason.lua (1.1.0, endgame ruling B3)
-- The built-in writer of "A Season of the Same Road": the one book that
-- quiet repeats of a dungeon with the same crew fold into. The facts are
-- the season's own (Features/Repeats/Seasons.lua); the words come from
-- Banks/Bank_Season.lua. One chapter a visit, named for its day, each a
-- few short sentences: who went, how it went, what came home.
--   ns.BuildSeasonBook(season)   -> text, meta (nil when it holds too little)
--   ns.SaveSeasonBook(season)    writes it to the shelf -> storyId
-- The same season, the same words: every pick is seeded by the season's
-- id and the entry's run. Nothing here is saved but through
-- ns.SetSeasonStory (Stories.lua).
local _, ns = ...

local NS = {}
ns.narratorSeason = NS

NS.CREW_NAMES = 3      -- friends named in {crew}; more are "the old crew"

local GOLD, MUTED = "ffd100", "9aa5b4"
local function C(hex, s) return "|cff" .. hex .. s .. "|r" end
local function First(n) return tostring(n or ""):match("^(%S+)") or tostring(n or "") end
local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end

local function Bank()
    local b = ns.SEASON_DATE_WORDS
    return b and (b[ns.NarratorLanguage and ns.NarratorLanguage() or "enUS"] or b.enUS) or {}
end

local function Say(group, facts, slots, seed, ring)
    if not ns.BankSay then return nil end
    local text, at = ns.BankSay("season", group, facts, slots, seed, ring)
    if text and ring and ns.BankFrameKey then ring[#ring + 1] = ns.BankFrameKey("season", group, at) end
    return text
end

local function List(items)
    local W = ns.NarratorWords and ns.NarratorWords()
    if W and W.List then return W.List(items) end
    if #items <= 1 then return items[1] or "" end
    return table.concat(items, ", ", 1, #items - 1) .. " and " .. items[#items]
end

local function Number(n)
    local W = ns.NarratorWords and ns.NarratorWords()
    return W and W.Number and W.Number(n) or tostring(n)
end

local function Times(n)
    local W = ns.NarratorWords and ns.NarratorWords()
    return W and W.Times and W.Times(n) or tostring(n)
end

-- the newest run of the season still saved, for the book's look and roster
local function LatestRun(season)
    for i = #season.entries, 1, -1 do
        local run = ns.FindAdventure and ns.FindAdventure(season.entries[i].runId)
        if run then return run end
    end
    return nil
end

local function DayOf(at)
    if not date or not tonumber(at) then return nil end
    local ok, t = pcall(date, "*t", tonumber(at))
    return ok and type(t) == "table" and t or nil
end

local function Crew(season)
    local me = First(season.char)
    local names = { me ~= "" and me or "they" }
    local core = type(season.core) == "table" and season.core or {}
    if #core > NS.CREW_NAMES then return "the old crew", false end
    for _, n in ipairs(core) do names[#names + 1] = First(n) end
    return List(names), #core == 0
end

-- (1.3) the clean-visit line of an entry: the wordings that do not fit are
-- dropped before the draw (night only at night, day only by day, the crowd
-- ones never on a solo season). Returns the text and whether it names the
-- crew and the place (then it stands in place of the entry's go line).
local function CleanLine(e, solo, slots, seed, ring)
    local lines = ns.BankLines and ns.BankLines("season", "entry.clean", { clean = true })
    if type(lines) ~= "table" or #lines == 0 then return nil end
    local part = tostring(e.dayPart or "")
    local drop = { crowd = solo or nil, night = part ~= "night" or nil, day = part ~= "day" or nil }
    local use = ns.BankUnclaimed("season", "entry.clean", lines, drop)
    local at = (ns.BankHash(seed) % #use) + 1
    if ring and #use > 1 then
        local warm = {}
        for _, key in ipairs(ring) do warm[key] = true end
        for step = 0, #use - 1 do
            local cand = ((at - 1 + step) % #use) + 1
            local orig = 1
            for k, l in ipairs(lines) do if l == use[cand] then orig = k break end end
            if not warm[ns.BankFrameKey("season", "entry.clean", orig)] then at = cand break end
        end
    end
    local line = use[at]
    local orig = 1
    for k, l in ipairs(lines) do if l == line then orig = k break end end
    if ring and ns.BankFrameKey then ring[#ring + 1] = ns.BankFrameKey("season", "entry.clean", orig) end
    local text = line:gsub("{(%w+)}", function(k)
        local v = slots and slots[k]
        return v ~= nil and tostring(v) or ""
    end)
    return text, orig >= 4
end

function NS.Entry(season, i, ring)
    local e = season.entries[i]
    local seed = tostring(season.id) .. "|" .. tostring(e.runId or i)
    local crew, solo = Crew(season)
    local placeName = tostring(season.place or "the place")
    local place = placeName:gsub("^The ", "the ")
    local slots = { place = place, Place = Cap(place), crew = crew, Crew = Cap(crew) }
    local out = {}
    local function Add(s) if s then out[#out + 1] = s end end
    local isClean = (tonumber(e.wipes) or 0) == 0 and not e.fell and (tonumber(e.deaths) or 0) == 0 and (tonumber(e.kills) or 0) > 0
    local cleanText, replacesGo
    if isClean then cleanText, replacesGo = CleanLine(e, solo, slots, seed .. "|clean", ring) end
    if replacesGo then Add(cleanText)
    else Add(Say(solo and "entry.go.solo" or "entry.go", { go = true, solo = solo or nil }, slots, seed .. "|go", ring)) end
    if type(e.joined) == "table" and #e.joined > 0 then
        local who = {}
        for _, n in ipairs(e.joined) do who[#who + 1] = First(n) end
        slots.who = List(who)
        Add(Say("entry.joined", { joined = true }, slots, seed .. "|joined", ring))
    end
    if type(e.missing) == "table" and #e.missing > 0 and #e.missing < #(season.core or {}) then
        local gone = {}
        for _, n in ipairs(e.missing) do gone[#gone + 1] = First(n) end
        slots.gone = List(gone)
        Add(Say("entry.missing", { missing = true }, slots, seed .. "|missing", ring))
    end
    if (tonumber(e.wipes) or 0) > 0 then
        slots.times = Times(e.wipes)
        Add(Say("entry.wipe", { wipe = true }, slots, seed .. "|wipe", ring))
    elseif e.fell then
        slots.who = First(e.fell)
        Add(Say("entry.fell", { fell = true }, slots, seed .. "|fell", ring))
    elseif (tonumber(e.deaths) or 0) > 0 then
        Add(Say("entry.fall", { fall = true }, slots, seed .. "|fall", ring))
    elseif (tonumber(e.kills) or 0) > 0 then
        if not replacesGo then Add(cleanText) end
    else
        Add(Say("entry.short", { short = true }, slots, seed .. "|short", ring))
    end
    -- the quickest or the longest visit of the season so far (a comparison, never a time)
    local secs, quick, slow, others = tonumber(e.secs) or 0, true, true, 0
    for j = 1, i - 1 do
        local o = tonumber(season.entries[j].secs) or 0
        if o > 0 then
            others = others + 1
            if o <= secs then quick = false end
            if o >= secs then slow = false end
        end
    end
    if secs > 0 and others >= 2 and quick then Add(Say("entry.quickest", { quickest = true }, slots, seed .. "|pace", ring))
    elseif secs > 0 and others >= 2 and slow then Add(Say("entry.longest", { longest = true }, slots, seed .. "|pace", ring)) end
    if type(e.quote) == "table" and e.quote.who and e.quote.text then
        -- (as typed: only a capital and a closing mark where none stood)
        local words = tostring(e.quote.text):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^%l", string.upper)
        if not words:find("[%.!%?]$") then words = words .. "." end
        slots.who, slots.words = First(e.quote.who), words
        Add(Say("entry.quote", { quote = true }, slots, seed .. "|quote", ring))
    end
    for k, f in ipairs(type(e.finds) == "table" and e.finds or {}) do
        if f.item and f.who then
            slots.item, slots.who = f.item, First(f.who)
            Add(Say("entry.find", { find = true }, slots, seed .. "|find" .. k, ring))
        end
    end
    if i >= 3 and i <= 12 then
        slots.n, slots.N = Number(i), Cap(Number(i))
        Add(Say("entry.count", { count = true }, slots, seed .. "|count", ring))
    elseif i > 12 and i % 5 == 0 then
        Add(Say("entry.many", { many = true }, slots, seed .. "|many", ring))
    end
    return table.concat(out, " ")
end

function NS.ChapterName(season, i, used)
    local e = season.entries[i]
    local B = Bank()
    local t, prev = DayOf(e.at), i > 1 and DayOf(season.entries[i - 1].at) or nil
    local seed = tostring(season.id) .. "|ch" .. tostring(e.runId or i)
    local name
    if t and prev and t.year == prev.year and t.yday == prev.yday then
        name = Say("chapter.again", { again = true }, {}, seed)
    elseif t and B.dayWords and B.monthWords then
        name = Say("chapter.day", { day = true }, { Day = B.dayWords[t.day], Month = B.monthWords[t.month] }, seed)
    end
    name = name or Cap(tostring(season.place or "The Road"))
    -- (two chapters never share a name)
    local base, k = name, 1
    while used[name] do
        k = k + 1
        name = (k == 2 and Say("chapter.again", { again = true }, {}, seed .. "|" .. k)) or base
        if used[name] then name = base .. ", " .. (B.dayWords and B.dayWords[k] or Number(k)) .. " Time" end
    end
    used[name] = true
    return name
end

function NS.Build(season)
    if type(season) ~= "table" or type(season.entries) ~= "table" or #season.entries == 0 then return nil end
    local ring = {}
    local crew, solo = Crew(season)
    local placeName = tostring(season.place or "the place")
    local place = placeName:gsub("^The ", "the ")
    local slots = { place = place, Place = Cap(place), crew = crew, Crew = Cap(crew) }
    local n = #season.entries
    local seed = tostring(season.id)
    local run = LatestRun(season)

    -- the title, fitted to a cover's plate and never one of your others
    local most = ns.BOOK_TITLE_MAX or 24
    local fit = {}
    for _, l in ipairs(ns.BankLines and ns.BankLines("season", "title", { title = true }) or {}) do
        local t = ns.BankFill and ns.BankFill(l, slots) or (l:gsub("{(%w+)}", function(k) return slots[k] or "" end))
        if #t <= most then fit[#fit + 1] = t end
    end
    local first = Say("title", { title = true }, slots, seed .. "|title")
    if first and #first <= most then table.insert(fit, 1, first) end
    local mine
    for _, st in ipairs(type(RetoldDB) == "table" and type(RetoldDB.stories) == "table" and RetoldDB.stories or {}) do
        if type(st) == "table" and st.seasonId == season.id then mine = st break end
    end
    local taken = ns.TakenBookTitles and ns.TakenBookTitles(mine and mine.id) or {}
    local title = fit[1] or "The Same Road"
    if ns.UniqueBookTitle then title = ns.UniqueBookTitle(title, taken, fit) end

    local out = {}
    out[#out + 1] = C(GOLD, "Title: " .. title)
    local secs = 0
    local kills, wipes, deaths = 0, 0, 0
    for _, e in ipairs(season.entries) do
        secs = secs + (tonumber(e.secs) or 0)
        kills = kills + (tonumber(e.kills) or 0)
        wipes = wipes + (tonumber(e.wipes) or 0)
        deaths = deaths + (tonumber(e.deaths) or 0)
    end
    local dur = ns.FormatDuration and ns.FormatDuration(secs):gsub(" 00s$", "") or ""
    out[#out + 1] = C(MUTED, placeName .. " | " .. dur)
    local party = { ns.StripRealm and ns.StripRealm(tostring(season.char or "")) or tostring(season.char or "") }
    for _, nm in ipairs(type(season.core) == "table" and season.core or {}) do party[#party + 1] = nm end
    local startDate = run and run.startDate
    if date and season.firstAt then
        local ok, s = pcall(date, "%Y-%m-%d %H:%M", season.firstAt)
        if ok and type(s) == "string" then startDate = s end
    end
    out[#out + 1] = C(MUTED, "Date: " .. tostring(startDate or "-") .. (#party > 1 and (" | Party: " .. table.concat(party, ", ")) or ""))
    if ns.BOOK_LABEL then out[#out + 1] = C(MUTED, ns.BOOK_LABEL) end
    out[#out + 1] = C(MUTED, "Cover: " .. (Say(solo and "cover.solo" or "cover", { cover = true, solo = solo or nil }, slots, seed .. "|cover", ring) or placeName))
    local back = { Say("back", { back = true }, slots, seed .. "|back", ring) }
    if n <= 12 then
        slots.n, slots.N = Number(n), Cap(Number(n))
        back[#back + 1] = Say("back.count", { back = true, count = true }, slots, seed .. "|backcount", ring)
    end
    out[#out + 1] = C(MUTED, "Back cover: " .. table.concat(back, " "))
    out[#out + 1] = ""

    local used = {}
    for i = 1, n do
        local e = season.entries[i]
        out[#out + 1] = C(GOLD, "Chapter " .. i .. ": " .. NS.ChapterName(season, i, used))
        local emblem = (tonumber(e.wipes) or 0) > 0 and "storm"
            or (type(e.finds) == "table" and #e.finds > 0 and "loot")
            or (i == 1 and "travel") or "cave"
        out[#out + 1] = "[emblem:" .. emblem .. "]"
        local para = NS.Entry(season, i, ring)
        if i == 1 then
            local open = Say("open", { open = true }, slots, seed .. "|open", ring)
            if open then para = open .. " " .. para end
        end
        out[#out + 1] = para
        out[#out + 1] = ""
    end
    out[#out + 1] = C(MUTED, "Bosses: " .. kills .. " | Wipes: " .. wipes .. " | Deaths: " .. deaths)

    local meta = {
        owner = season.char, char = season.char, kind = "dungeon", title = title,
        zone = run and run.zone or placeName, instanceName = run and run.instanceName or placeName,
        instanceID = run and run.instanceID, ejInstance = run and run.ejInstance,
        startTime = season.firstAt, endTime = season.lastAt, startDate = startDate,
        wipes = wipes, deaths = deaths, look = run and run.look, gear = run and run.gear,
    }
    -- the roster: the recorder and the season's crew, as the newest run kept them
    local roster, keep = {}, {}
    for _, nm in ipairs(type(season.core) == "table" and season.core or {}) do keep[nm:lower()] = true end
    for _, p in ipairs(run and type(run.participants) == "table" and run.participants or {}) do
        local nm = type(p) == "table" and p.name or p
        local short = type(nm) == "string" and (ns.StripRealm and ns.StripRealm(nm) or nm) or nil
        if short and (keep[short:lower()] or (ns.SameCharacter and ns.SameCharacter(short, season.char))) then
            roster[#roster + 1] = p
        end
    end
    meta.participants = roster
    return table.concat(out, "\n"), meta
end

function ns.BuildSeasonBook(season) return NS.Build(season) end

function ns.SaveSeasonBook(season)
    local text, meta = NS.Build(season)
    if not text then return nil end
    local ok, id = ns.SetSeasonStory(season.id, text, meta)
    if not ok then return nil end
    ns.Debug("run", "season book written: " .. tostring(season.place) .. " (" .. #season.entries .. " entries)")
    return id
end
