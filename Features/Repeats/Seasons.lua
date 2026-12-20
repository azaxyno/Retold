local ADDON_NAME, ns = ...

-- =========================================================
-- Seasons (1.1.0, endgame ruling B3): "A Season of the Same Road".
-- A dungeon repeat that waits under Not bound because nothing in it was
-- new (Stories/BookOffer.lua, "repeat_quiet") folds into one living book
-- per place and crew: each such run adds one short dated entry. The run
-- itself stays in the Journal, quiet, and keeps its own Make the book.
--   RetoldDB.seasons[id] = { id, char, key, place, core = { names },
--       firstAt, lastAt, entries = { { runId, at, secs, kills, wipes,
--       deaths, dayPart, finds = { { item, who, q } }, joined = { names },
--       missing = { names }, fell = name, quote = { who, text },
--       lords = { names } (1.4, optional: older entries hold the count only) } },
--       storyId, closed }                      (saved-data step 41)
--   ns.SeasonFor(run)    the open season this run belongs to, or nil
--   ns.SeasonFold(run)   adds the run's entry (once) and writes the book;
--                        returns the season, or nil
--   ns.SeasonOf(runId)   the season a run was folded into, or nil
-- The book is worded by Stories/NarratorSeason.lua (ns.SaveSeasonBook)
-- once a season holds SEASON.minEntries entries, and again with each one
-- after; nothing is ever asked or shown for it. A season whose book the
-- player threw away is closed: the next quiet repeat begins another.
-- Facts only (names, places, times, counts): words live in the writer.
-- =========================================================

ns.SEASON = {
    gapDays = 14,       -- a season with no entry for this long is over
    minEntries = 2,     -- the book is written from this many entries on
    maxEntries = 30,    -- a full season closes; the next repeat begins another
    finds = 2,          -- finds kept per entry
    findQuality = 2,    -- uncommon and above (a rare one makes the run a book by itself)
    quoteMin = 12,      -- the shortest line of talk kept as an entry's quote
    quoteMax = 160,     -- and the longest
}

local function Low(n)
    if type(n) ~= "string" then return nil end
    n = ns.StripRealm and ns.StripRealm(n) or n
    n = n:match("^%s*(.-)%s*$")
    return n ~= "" and n:lower() or nil
end

local function All()
    if type(RetoldDB) ~= "table" then return {} end
    RetoldDB.seasons = type(RetoldDB.seasons) == "table" and RetoldDB.seasons or {}
    return RetoldDB.seasons
end

local function PlaceKey(run)
    local k = run.instanceID or run.instanceName or run.zone
    return k ~= nil and k ~= "" and tostring(k) or nil
end

local function CoreSet(names)
    local set = {}
    for _, n in ipairs(type(names) == "table" and names or {}) do
        local k = Low(n)
        if k then set[k] = true end
    end
    return set
end

-- the run's crew by their full names as recorded (not you)
local function CoreNames(run)
    local set, out = ns.RaidCore(run), {}
    for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
        local name = type(p) == "table" and p.name or p
        local k = Low(name)
        if k and set[k] then
            set[k] = nil
            out[#out + 1] = ns.StripRealm and ns.StripRealm(name) or name
        end
    end
    table.sort(out)
    return out
end

local function Owner(run)
    return (ns.OwnerOf and ns.OwnerOf(run)) or run.char
end

-- a season whose book was thrown away, or that is full, takes no more
local function StillOpen(s, now)
    if s.closed then return false end
    if s.storyId and ns.FindStory and not ns.FindStory(s.storyId) then
        s.closed = true
        return false
    end
    if #(s.entries or {}) >= ns.SEASON.maxEntries then
        s.closed = true
        return false
    end
    return (now - (tonumber(s.lastAt) or 0)) <= ns.SEASON.gapDays * 86400
end

function ns.SeasonFor(run)
    if type(run) ~= "table" or run.kind ~= "dungeon" then return nil end
    local key, owner = PlaceKey(run), Owner(run)
    if not key then return nil end
    local now = tonumber(run.startTime) or time()
    local mine = ns.RaidCore(run)
    local best, bestAt
    for _, s in pairs(All()) do
        if type(s) == "table" and s.key == key and ns.SameCharacter and ns.SameCharacter(s.char, owner)
            and StillOpen(s, now) and ns.RaidCoreOverlap(mine, CoreSet(s.core)) >= ns.RAID_SAME_CREW then
            if not bestAt or (tonumber(s.lastAt) or 0) > bestAt then best, bestAt = s, tonumber(s.lastAt) or 0 end
        end
    end
    return best
end

-- Seasons that are over are not kept for ever (bug hunt C3): one with no
-- book that has had no entry for SEASON.keepDays is dropped (its runs keep
-- their own Make the book); one with a book that is over for that long keeps
-- its book and a thin line per visit. Runs on every fold.
ns.SEASON.keepDays = 90
function ns.SeasonsPrune(now)
    now = tonumber(now) or time()
    local cut = ns.SEASON.keepDays * 86400 + ns.SEASON.gapDays * 86400
    for id, s in pairs(All()) do
        if type(s) ~= "table" then
            All()[id] = nil
        elseif now - (tonumber(s.lastAt) or 0) > cut then
            local living = s.storyId and ns.FindStory and ns.FindStory(s.storyId)
            if not living then
                All()[id] = nil
            elseif not s.thin then
                local thin = {}
                for _, e in ipairs(s.entries or {}) do thin[#thin + 1] = { runId = e.runId, at = e.at } end
                s.entries, s.thin, s.closed = thin, true, true
            end
        end
    end
end

function ns.SeasonOf(runId)
    if not runId then return nil end
    for _, s in pairs(All()) do
        if type(s) == "table" then
            for _, e in ipairs(s.entries or {}) do if e.runId == runId then return s end end
        end
    end
    return nil
end

-- one entry: the plain facts of one visit
local function Entry(run, season)
    local inner = CoreSet(season.core)
    local joined = {}
    for _, n in ipairs(CoreNames(run)) do
        if not inner[Low(n)] then joined[#joined + 1] = n end
    end
    local people = ns.RaidCore(run)
    local me = Low(run.char) or (ns.Me and Low(ns.Me()))
    local finds = {}
    for _, e in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        local who = type(e) == "table" and Low(e.looter) or nil
        local ours = who and (who == me or people[who] or (me and not who:find(" ", 1, true) and me:match("^(%S+)") == who))
        if not ours and who and not who:find(" ", 1, true) then
            for k in pairs(people) do if k:match("^(%S+)") == who then ours = true break end end
        end
        if ours and (tonumber(e.q) or 0) >= ns.SEASON.findQuality and #finds < ns.SEASON.finds then
            local item = type(e.plain) == "string" and e.plain:gsub("^%[", ""):gsub("%]$", "") or nil
            if item and item ~= "" then finds[#finds + 1] = { item = item, who = e.looter, q = tonumber(e.q) } end
        end
    end
    local missing = {}
    for _, n in ipairs(type(season.core) == "table" and season.core or {}) do
        if not people[Low(n)] then missing[#missing + 1] = n end
    end
    -- who fell (a fall that did not take the whole party), and the
    -- longest line one of the crew said in the party's hearing
    local fell, quote
    for _, line in ipairs(type(run.fullTimeline) == "table" and run.fullTimeline or {}) do
        if type(line) == "string" then
            local who = not fell and line:match("%[DEATH%]%s+(.-)%s+[fd]") or nil
            if who and (people[Low(who)] or Low(who) == me) then fell = who end
            local speaker, words = line:match("^%[[^%]]*%]%s*%[Party[^%]]*%]%s*([^:]-):%s(.+)$")
            if not speaker then speaker, words = line:match("^%[[^%]]*%]%s*%[Say[^%]]*%]%s*([^:]-):%s(.+)$") end
            if speaker and words and (people[Low(speaker)] or Low(speaker) == me) then
                local clean = ns.narratorSpeech and ns.narratorSpeech.Clean and ns.narratorSpeech.Clean(words) or words
                if type(clean) == "string" and #clean >= ns.SEASON.quoteMin and #clean <= ns.SEASON.quoteMax
                    and (not quote or #clean > #quote.text) then
                    quote = { who = speaker, text = clean }
                end
            end
        end
    end
    -- (1.4) which lords fell, by name; kept short
    local lords = {}
    for _, n in ipairs(type(run.bossKills) == "table" and run.bossKills or {}) do
        if type(n) == "string" and n ~= "" and #lords < 12 then lords[#lords + 1] = n end
    end
    return {
        runId = run.id,
        lords = lords,
        at = tonumber(run.startTime) or time(),
        secs = math.floor(tonumber(ns.GetRunDuration and ns.GetRunDuration(run)) or 0),
        kills = #(type(run.bossKills) == "table" and run.bossKills or {}),
        wipes = tonumber(run.wipes) or 0,
        deaths = tonumber(run.deaths) or 0,
        dayPart = run.dayPart,
        finds = finds,
        joined = joined,
        missing = missing,
        fell = fell,
        quote = quote,
    }
end

local function NewId()
    return "season" .. tostring(time()) .. "_" .. tostring(math.random(100, 999))
end

function ns.SeasonFold(run)
    if ns.Get and not ns.Get("endgameBooks") then return nil end
    if type(run) ~= "table" or not run.id or run.kind ~= "dungeon" or run.isSimulated then return nil end
    if ns.SeasonOf(run.id) then return ns.SeasonOf(run.id) end
    ns.SeasonsPrune(tonumber(run.startTime))
    local season = ns.SeasonFor(run)
    if not season then
        local key = PlaceKey(run)
        if not key then return nil end
        season = { id = NewId(), char = Owner(run), key = key,
            place = run.instanceName or run.zone or run.title, core = CoreNames(run),
            firstAt = tonumber(run.startTime) or time(), lastAt = 0, entries = {} }
        All()[season.id] = season
    end
    local e = Entry(run, season)
    table.insert(season.entries, e)
    table.sort(season.entries, function(a, b) return (a.at or 0) < (b.at or 0) end)
    season.lastAt = math.max(tonumber(season.lastAt) or 0, e.at)
    run.seasonId = season.id
    local adv = ns.FindAdventure and ns.FindAdventure(run.id)
    if adv and adv ~= run then adv.seasonId = season.id end
    ns.Debug("run", "season of the same road: " .. tostring(season.place) .. " now holds " .. #season.entries .. " entries")
    if #season.entries >= ns.SEASON.minEntries and ns.SaveSeasonBook then
        local ok, id = pcall(ns.SaveSeasonBook, season)
        if ok and id then
            season.storyId = id
            ns.Notify("storyAdded", id)
        elseif not ok then
            ns.Debug("error", "season book: " .. tostring(id))
        end
    end
    return season
end

-- a dungeon repeat judged quiet because nothing was new joins its season
ns.Listen("runJudged", function(run, capture, why)
    if capture == "quiet" and why == "repeat_quiet" and type(run) == "table" and run.kind == "dungeon" then
        local ok, err = pcall(ns.SeasonFold, run)
        if not ok then ns.Debug("error", "season fold: " .. tostring(err)) end
    end
end)

-- =========================================================
-- The season's Full Log (1.1.0, "Tell it richer" for a season book): the
-- same plain facts the entries hold, set out as a short digest for the
-- player's own AI (the fourth storyteller, Stories/Templates.lua). Nothing
-- here is saved or sent; it reads the season as it is now.
--   ns.BuildSeasonFullLog(season)           -> text
--   ns.BuildSeasonAiText(season, withRules) -> text (the rules in front)
-- =========================================================
local function Stamp(at, fmt)
    if not date or not tonumber(at) then return "?" end
    local ok, s = pcall(date, fmt, tonumber(at))
    return ok and type(s) == "string" and s or "?"
end

local function Joined(list)
    local out = {}
    for _, n in ipairs(type(list) == "table" and list or {}) do
        if type(n) == "string" and n ~= "" then out[#out + 1] = n end
    end
    return table.concat(out, ", ")
end

function ns.BuildSeasonFullLog(season)
    if type(season) ~= "table" or type(season.entries) ~= "table" or #season.entries == 0 then return nil end
    local out = {}
    local function Add(s) out[#out + 1] = s end
    local entries = season.entries
    local secs, kills, wipes, deaths = 0, 0, 0, 0
    for _, e in ipairs(entries) do
        secs = secs + (tonumber(e.secs) or 0)
        kills = kills + (tonumber(e.kills) or 0)
        wipes = wipes + (tonumber(e.wipes) or 0)
        deaths = deaths + (tonumber(e.deaths) or 0)
    end
    local me = ns.StripRealm and ns.StripRealm(tostring(season.char or "")) or tostring(season.char or "")
    local crew = Joined(season.core)
    Add("use " .. ns.STORY_SKILLS.season)
    Add("Template version: " .. tostring(ns.TEMPLATE_VERSION or "?"))
    Add("Run type: Season (one place, the same friends, visit after visit)")
    Add("Place: " .. tostring(season.place or "?"))
    Add("Character: " .. me)
    Add("Crew (the same each visit): " .. (crew ~= "" and crew or "none, always alone"))
    Add("Visits: " .. #entries .. ", from " .. Stamp(season.firstAt, "%Y-%m-%d") .. " to " .. Stamp(season.lastAt, "%Y-%m-%d"))
    Add("Date: " .. Stamp(season.firstAt, "%Y-%m-%d %H:%M"))
    Add("Duration (all visits): " .. ((ns.FormatDuration and ns.FormatDuration(secs):gsub(" 00s$", "")) or tostring(secs) .. "s"))
    local mine
    for _, st in ipairs(type(RetoldDB) == "table" and type(RetoldDB.stories) == "table" and RetoldDB.stories or {}) do
        if type(st) == "table" and st.seasonId == season.id then mine = st break end
    end
    local taken = ns.TakenBookTitles and ns.TakenBookTitles(mine and mine.id) or nil
    if type(taken) == "table" then
        local names = {}
        for k, v in pairs(taken) do
            local t = type(k) == "string" and k or (type(v) == "string" and v or nil)
            if t and #names < 8 then names[#names + 1] = "\"" .. t .. "\"" end
        end
        table.sort(names)
        if #names > 0 then Add("Titles taken: " .. table.concat(names, ", ")) end
    end
    Add("Story plan: " .. #entries .. " chapters, one per visit, in this order. Footer: Bosses: " .. kills .. " | Wipes: " .. wipes
        .. " | Deaths: " .. deaths .. ". Never invent a lord, a find, a fall or a quote. Keep the exact \"Short tale:\", \"Line:\", \"Scene:\" and \"End of short tale\" lines and the footer Retold reads.")
    Add("")
    for i, e in ipairs(entries) do
        Add("Visit " .. i .. " (" .. Stamp(e.at, "%Y-%m-%d") .. (e.dayPart and (", " .. tostring(e.dayPart)) or "") .. "):")
        if e.kills ~= nil or e.secs ~= nil then
            Add("- Lords fell: " .. (tonumber(e.kills) or 0) .. "; wipes: " .. (tonumber(e.wipes) or 0) .. "; falls: " .. (tonumber(e.deaths) or 0)
                .. "; " .. ((ns.FormatDuration and ns.FormatDuration(tonumber(e.secs) or 0):gsub(" 00s$", "")) or "?"))
        end
        if type(e.lords) == "table" and #e.lords > 0 then Add("- Lords: " .. table.concat(e.lords, ", ")) end
        local joined, missing = Joined(e.joined), Joined(e.missing)
        if joined ~= "" then Add("- Joined (new to the crew): " .. joined) end
        if missing ~= "" then Add("- Missing (of the crew): " .. missing) end
        if e.fell then Add("- First to fall: " .. tostring(e.fell)) end
        for _, f in ipairs(type(e.finds) == "table" and e.finds or {}) do
            if f.item then Add("- Find: " .. tostring(f.item) .. (f.who and (" (" .. tostring(f.who) .. ")") or "")) end
        end
        if type(e.quote) == "table" and e.quote.who and e.quote.text then
            Add("- Said: " .. tostring(e.quote.who) .. ": \"" .. tostring(e.quote.text) .. "\"")
        end
    end
    return table.concat(out, "\n")
end

-- the text the player copies: the story rules in front, always (the season
-- storyteller has no Options button, so a skill is never assumed)
function ns.BuildSeasonAiText(season, withRules)
    local log = ns.BuildSeasonFullLog(season)
    if not log then return nil end
    if withRules == false then return log end
    local first, rest = log:match("^([^\n]*)\n?(.*)$")
    return "Write a story from the Retold season Full Log at the end of this message. Follow the story rules below; " ..
        "they come with Retold " .. tostring(ns.VERSION or "") .. ", so they always match it, and they replace any older skill of the same name.\n\n" ..
        "---- STORY RULES ----\n" .. tostring(ns.StoryTemplate("season") or "") .. "\n\n---- FULL LOG ----\n" .. rest
end
