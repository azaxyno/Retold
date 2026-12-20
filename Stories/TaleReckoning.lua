local _, ns = ...

-- =========================================================
-- The short tale, the reckoning (1.1.0, from TaleBuild.lua): the rows of
-- the right page ({ key, label, value }, values in words, never a
-- figure), what each tells under the mouse, the rows a player can choose
-- in Options, and the one italic line under the title.
-- =========================================================
local Tale = ns.tale
local Count, Cap, First, BossName = Tale.Count, Tale.Cap, Tale.First, Tale.BossName
local Trim = Tale.Trim

-- The reckoning: rows of { key, label, value } (values in words), laid
-- out two by two as in the design (the author 5 Dec: all of it, as the mockup):
-- the night, the lords, falls, driven back, errands, grew stronger, firsts,
-- moments kept
local function FirstTimeHere(st)
    local place = st.instance or st.title
    if not place or not ns.GetStories then return nil end
    for _, o in ipairs(ns.GetStories() or {}) do
        if o ~= st and not o.example and o.instance == place and tostring(o.startDate or "") < tostring(st.startDate or "")
            and not (ns.IsGift and ns.IsGift(o)) then
            return false
        end
    end
    return true
end
Tale.FirstTimeHere = FirstTimeHere
-- (the author 5 Dec: "it wasn't night always") the first row's name by the hour
local function PartOfDay(stamp)
    local h = tonumber(tostring(stamp or ""):match("%s(%d+):%d+"))
    if not h then return "The night" end
    return ((h >= 20 or h < 5) and "The night") or (h < 12 and "The morning") or (h < 17 and "The day") or "The evening"
end
Tale.PartOfDay = PartOfDay

-- (the author 5 Dec: "keep it all so users can change") The rows a player can
-- choose in Options > Chronicles > Page two highlights; the first four are
-- on at first. A ticked row that is off at first is shown first; an unticked
-- row that is on at first never shows. Each gives its value in words, or nil.
ns.TALE_ROWS = {
    { key = "fight", label = "Hardest fight", on = true, tip = "On: the hardest fight is shown. Off: it is never shown. The lord who held out longest, or was tried again." },
    { key = "close", label = "Closest call", on = true, tip = "On: the closest call is shown. Off: it is never shown. Who came nearest to falling and did not." },
    { key = "flag", label = "The errand", on = true, tip = "On: the errands done are shown. Off: they are never shown." },
    { key = "said", label = "Most to say", on = true, tip = "On: who said the most is shown. Off: it is never shown." },
    { key = "back", label = "Brought back", on = false, tip = "Tick to show first who was brought back to life, and by whom." },
    { key = "roads", label = "Roads together", on = false, tip = "Tick to show first the friend you have shared the most books with." },
    { key = "foes", label = "Foes beaten", on = false, tip = "Tick to show first how many foes fell." },
    { key = "new", label = "New ground", on = false, tip = "Tick to show first a place you had never been before." },
    { key = "finds", label = "Finds kept", on = false, tip = "Tick to show first how many finds were worth keeping." },
    -- (1.2: highlights only, with no line in the reckoning; off at first, a tick puts them first)
    { key = "deadliest", label = "Deadliest Foe", on = false, tip = "Shows the foe that felled the most of your party first, when one did." },
    { key = "quickest", label = "Quickest Kill", on = false, tip = "Shows the fastest lord down first, when the run timed more than one." },
    -- (1.1.0, the endgame highlights: not reckoning rows and not counted in the pick;
    -- on at first and shown first when they hold, unticked they never show)
    { key = "set_full", endgame = true, label = "Set completed", on = true, tip = "On: shown first when it holds. Off: never shown. The armor set you made whole on this run." },
    { key = "first_kill", endgame = true, label = "First kill", on = true, tip = "On: shown first when it holds. Off: never shown. A raid lord your party downed for the first time." },
    { key = "set_piece", endgame = true, label = "Set piece", on = true, tip = "On: shown first when it holds. Off: never shown. A piece of an armor set that dropped on this run." },
    { key = "epic_drop", endgame = true, label = "Epic drop", on = true, tip = "On: shown first when it holds. Off: never shown. The epic find of the run." },
}
-- the reckoning rows a player picks from (endgame = false) or the endgame highlights (true)
function ns.TaleRowsOf(endgame)
    local out = {}
    for _, d in ipairs(ns.TALE_ROWS) do
        if (d.endgame and true or false) == endgame then out[#out + 1] = d end
    end
    return out
end
-- (the author 5 Dec: "what happens if you select all the options") The
-- reckoning holds Tale.ROWS_MAX rows and its own come first, so a player
-- chooses at most this many; Options greys out the rest
ns.TALE_ROWS_PICK = 4
ns.TALE_COUNT_WORDS = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine" }
function ns.TaleRowOn(key)
    local t = RetoldDB and RetoldDB.taleRows
    if type(t) == "table" and t[key] ~= nil then return t[key] ~= false end
    for _, d in ipairs(ns.TALE_ROWS) do if d.key == key then return d.on end end
    return false
end
local ORD = { "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth" }
local function Times(n) return (n == 1 and "once") or (n == 2 and "twice") or (Count(n) .. " times") end
-- what each chosen row says, from the run's own lines when they are kept
Tale.ROW_VALUE = {
    fight = function(st, ev)
        local R = ns.narrator
        -- (pass 2c) the hardest lord by the spans the book uses (R.HardestLord): none
        -- when no try failed and the lords' fights cannot all be compared by time
        local b = ev and R and R.HardestLord and R.HardestLord((R.Bosses(ev)))
        if not b then return nil end
        -- (12 Dec) a lord that threw them back and was left standing is not "tried again"
        return BossName(b.foe) .. ((b.failed or 0) > 0 and (b.killed and ", tried again" or ", still standing") or ", the longest")
    end,
    close = function(st, ev)
        local who, low
        for _, e in ipairs(ev or {}) do
            if e.kind == "danger" and e.who and tonumber(e.pct) and (not low or e.pct < low) then who, low = e.who, e.pct end
        end
        if not who then return nil end
        return First(who) .. ((low <= 5 and ", at a breath") or (low <= 15 and ", at the edge") or ", hard pressed")
    end,
    flag = function(st)
        local q = tonumber(st.questsDone) or 0
        return q > 0 and (Count(q) .. " done") or nil
    end,
    said = function(st, ev)
        local n, best, top = {}, nil, 0
        for _, e in ipairs(ev or {}) do
            if e.kind == "chat" and e.who then
                local f = First(e.who)
                n[f] = (n[f] or 0) + 1
                if n[f] > top then best, top = f, n[f] end
            end
        end
        return top >= 3 and best or nil
    end,
    back = function(st, ev)
        local n, by, top, c = 0, {}, nil, 0
        for _, e in ipairs(ev or {}) do
            if e.kind == "rez" then
                n = n + 1
                local f = First(e.who)
                by[f] = (by[f] or 0) + 1
                if by[f] > c then top, c = f, by[f] end
            end
        end
        return n > 0 and (Times(n) .. (top and top ~= "" and (", by " .. top) or "")) or nil
    end,
    roads = function(st)
        local best, most
        for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
            local key = type(p) == "table" and ns.CompanionByName and ns.CompanionByName(p.name)
            if key and ns.CompanionSharedAdventures then
                local n = 0
                for _, r in ipairs(ns.CompanionSharedAdventures(key)) do if r.storyId then n = n + 1 end end
                if n > 1 and (not most or n > most) then best, most = First(p.name), n end
            end
        end
        return best and (ORD[most] and (ORD[most] .. ", " .. best) or ("many, " .. best)) or nil
    end,
    foes = function(st)
        local n = tonumber(st.foesDefeated) or 0
        if n <= 0 then return nil end
        return (n < 10 and "a handful") or (n < 30 and "a good many") or (n < 80 and "a great many") or "a host"
    end,
    new = function(st)
        if not (st.kind == "dungeon" or st.kind == "raid") or not FirstTimeHere(st) then return nil end
        local me = First(st.owner or st.char or (ns.PlayerName and ns.PlayerName()) or "")
        return me ~= "" and ("a first for " .. me) or "a first"
    end,
    finds = function(st)
        local n = #(type(st.keyLoot) == "table" and st.keyLoot or {})
        return n > 0 and Count(n) or nil
    end,
}
-- (the author 5 Dec: "make sure you can hover each one of the stats here to get
-- more info about it") What each row tells under the mouse: a few lines,
-- in the book's words, never a figure. (st, ev: the run's lines when its
-- recording is kept, row: the row as shown)
local function Quote(t) t = tostring(t or ""):gsub("^%s+", ""):gsub("%s+$", "") return '"' .. t .. '"' end
Tale.ROW_MORE = {
    time = function(st)
        local out = {}
        local from, to = Tale.Hour(st.startDate), Tale.HourAt(st.startDate, st.duration)
        if from then out[#out + 1] = "They set out " .. from .. "." end
        if to and st.duration then out[#out + 1] = "They came out " .. to .. "." end
        local long = Tale.Length(st.duration)
        if long then out[#out + 1] = "All told, " .. long .. "." end
        return out
    end,
    crown = function(st, ev)
        local names = {}
        for _, e in ipairs(ev or {}) do if e.kind == "bosskill" and e.foe then names[#names + 1] = BossName(e.foe) end end
        if #names == 0 then
            for _, b in ipairs(type(st.bossKills) == "table" and st.bossKills or {}) do
                local n = type(b) == "table" and (b.name or b.foe) or b
                if type(n) == "string" then names[#names + 1] = BossName(n) end
            end
        end
        if #names == 0 then return { "No lord of the place fell." } end
        return { "They fell in this order:", table.concat(names, ", ") .. "." }
    end,
    death = function(st, ev)
        local out = {}
        for _, e in ipairs(ev or {}) do
            if e.kind == "death" and e.who and #out < 4 then
                out[#out + 1] = First(e.who) .. (e.foe and e.foe ~= "" and (", to " .. e.foe) or "") .. "."
            end
        end
        -- (no line says to whom: the names alone, from the same count as the row)
        local falls = Tale.Falls(st, ev)
        if #out == 0 then
            for _, f in ipairs(falls.who) do if #out < 4 then out[#out + 1] = f .. "." end end
        end
        if #out == 0 then out[1] = falls.n > 0 and "Some fell, and rose again." or "Nobody fell." end
        return out
    end,
    down = function(st, ev)
        local out = {}
        for _, e in ipairs(ev or {}) do
            if (e.kind == "reset" or (e.kind == "wipe" and e.foe)) and e.foe and #out < 3 then
                out[#out + 1] = "Driven back by " .. BossName(e.foe) .. ", and they came again."
            end
        end
        if #out == 0 then out[1] = "Driven back, and they came again." end
        return out
    end,
    up = function(st, ev, tale)
        local out, last = {}, nil
        for _, e in ipairs(ev or {}) do
            if e.kind == "bosskill" and e.foe then last = BossName(e.foe) end
            if e.kind == "level" and e.who and #out < 4 then
                out[#out + 1] = First(e.who) .. " grew stronger" .. (last and (", after " .. last .. " fell") or ", on the way in") .. "."
            end
        end
        if #out == 0 and tale then
            for _, sc in ipairs(tale.scenes or {}) do
                for _, b in ipairs(sc.levels or {}) do
                    if #out < 4 then out[#out + 1] = First(b.who) .. " grew stronger" .. (sc.head and sc.head ~= "" and (" in " .. sc.head:lower()) or "") .. "." end
                end
            end
        end
        return out
    end,
    fight = function(st, ev)
        local R = ns.narrator
        -- (pass 2c: the same lord as the row, by the one definition)
        local b, longest = nil, false
        if ev and R and R.HardestLord then b, longest = R.HardestLord((R.Bosses(ev))) end
        if not b then return nil end
        local out = { BossName(b.foe) .. (longest and " held out the longest of them." or " asked the most of them.") }
        if (b.failed or 0) > 0 then out[#out + 1] = "They were driven back " .. Times(b.failed) .. (b.killed and " before it fell." or ", and it still stood when they left.") end
        if b.dur then out[#out + 1] = "The fight lasted " .. ((b.dur < 60 and "under a minute") or (b.dur < 180 and "a few minutes") or "a long while") .. "." end
        return out
    end,
    close = function(st, ev)
        local who, low
        for _, e in ipairs(ev or {}) do
            if e.kind == "danger" and e.who and tonumber(e.pct) and (not low or e.pct < low) then who, low = e.who, e.pct end
        end
        if not who then return nil end
        local out = { First(who) .. " came nearer to falling than anyone, and stood." }
        for _, e in ipairs(ev or {}) do
            if e.kind == "saved" and e.who and First(e.who) == First(who) and e.by then
                out[#out + 1] = First(e.by) .. " saved them" .. (e.spell and (" with " .. e.spell) or "") .. "."
                break
            end
        end
        return out
    end,
    flag = function(st, ev)
        local out, seen = {}, {}
        for _, e in ipairs(ev or {}) do
            if e.kind == "quest" and e.name and not seen[e.name] and #out < 4 then
                seen[e.name] = true
                out[#out + 1] = e.name .. "."
            end
        end
        if #out == 0 then return nil end
        table.insert(out, 1, "Errands done along the way:")
        return out
    end,
    said = function(st, ev)
        local n, best, top = {}, nil, 0
        for _, e in ipairs(ev or {}) do
            if e.kind == "chat" and e.who then
                local f = First(e.who)
                n[f] = (n[f] or 0) + 1
                if n[f] > top then best, top = f, n[f] end
            end
        end
        if not best then return nil end
        local line
        for _, e in ipairs(ev or {}) do
            if e.kind == "chat" and e.who and First(e.who) == best and type(e.text) == "string" and (not line or #e.text > #line) and #e.text <= 120 then line = e.text end
        end
        return { best .. " said the most in character.", line and (best .. ": " .. Quote(line)) or nil }
    end,
    back = function(st, ev)
        local out = {}
        for _, e in ipairs(ev or {}) do
            if e.kind == "rez" and e.who and #out < 4 then
                out[#out + 1] = First(e.who) .. " brought " .. (e.target and First(e.target) or "someone") .. " back."
            end
        end
        return out
    end,
    roads = function(st)
        local out = {}
        for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
            local key = type(p) == "table" and ns.CompanionByName and ns.CompanionByName(p.name)
            if key and ns.CompanionSharedAdventures and #out < 4 then
                local n = 0
                for _, r in ipairs(ns.CompanionSharedAdventures(key)) do if r.storyId then n = n + 1 end end
                if n > 0 then out[#out + 1] = First(p.name) .. ": " .. Count(n) .. (n == 1 and " book" or " books") .. " together." end
            end
        end
        return out
    end,
    foes = function(st)
        local n = tonumber(st.foesDefeated) or 0
        if n <= 0 then return nil end
        return { Count(n) .. " foes fell before them, the lords not counted." }
    end,
    new = function(st)
        return { "The first time this one stood in " .. tostring(st.instanceName or st.zone or "this place") .. "." }
    end,
    finds = function(st)
        local out = {}
        for _, it in ipairs(type(st.keyLoot) == "table" and st.keyLoot or {}) do
            local name = type(it) == "table" and (it.name or (it.link and it.link:match("%[(.-)%]"))) or nil
            if name and #out < 4 then out[#out + 1] = name .. (it.who and (", " .. First(it.who) .. "'s") or "") .. "." end
        end
        return out
    end,
}
-- The lines under the mouse for a row of a built tale (nil: nothing more)
function Tale.RowMore(st, key, tale)
    local fn = Tale.ROW_MORE[key]
    if not fn or type(st) ~= "table" then return nil end
    local ev = Tale.Events(st)
    local ok, out = pcall(fn, st, ev, tale)
    if not ok or type(out) ~= "table" then return nil end
    local clean = {}
    for _, l in ipairs(out) do if type(l) == "string" and l ~= "" then clean[#clean + 1] = (l:gsub("%d+", function(d) return Count(tonumber(d)) end)) end end
    return #clean > 0 and clean or nil
end
-- (the two-page overhaul) Who fell, counted once for both pages. Page 1
-- tells a fall from the run's own lines (a [DEATH] line, or a marked
-- moment that found someone lying fallen); the saved count and the
-- book's footer may say less (a fall while the recording was paused, an
-- AI's footer). The pages take the most that any of them knows, so the
-- reckoning never says "none" beside a fall in the prose.
-- Returns { n = how many falls, who = { first names, in the order they fell } }
function Tale.Falls(st, ev)
    if type(st) ~= "table" then return { n = 0, who = {} } end
    if ev == nil then ev = Tale.Events(st) end
    local party, open = {}, true
    for _, p in ipairs(Tale.Party(st)) do party[p.first], open = true, false end
    local who, seen, n = {}, {}, 0
    local function Name(full)
        local f = First(full)
        if f == "" or not (open or party[f]) then return false end
        if not seen[f] then seen[f] = true who[#who + 1] = f end
        return true
    end
    -- (1.1.0: an older log can hold one fall twice in the same second, by
    -- the first name and by the full one. It is one fall; the saved counts
    -- and a footer written from them counted it twice too, so they give
    -- back as many as the lines did.)
    local twice, at = 0, {}
    for _, e in ipairs(ev or {}) do
        if e.kind == "death" and e.who then
            local key = First(e.who) .. "\0" .. tostring(e.t)
            if at[key] then
                if open or party[First(e.who)] then twice = twice + 1 end
            elseif Name(e.who) then n = n + 1 end
            at[key] = true
        elseif e.kind == "highlight" then
            for _, ps in ipairs(type(e.party) == "table" and e.party or {}) do
                if type(ps) == "table" and ps.state == "fallen" and ps.who then Name(ps.who) end
            end
        end
    end
    local run = ns.StoryRun and ns.StoryRun(st) or nil
    local by, extra = {}, 0
    -- (1.1.0: one person under one name, also on runs saved with both shapes)
    local falls = run and type(run.deathsBy) == "table" and run.deathsBy or {}
    if ns.FoldNameCounts then falls = ns.FoldNameCounts(falls, run) or falls end
    for name, k in pairs(falls) do
        by[#by + 1] = tostring(name)
        extra = extra + (tonumber(k) or 0)
    end
    table.sort(by)
    for _, name in ipairs(by) do Name(name) end
    local foot = type(st.book) == "table" and tonumber(st.book.deaths) or 0
    n = math.max(n, #who, extra - twice, (tonumber(st.deaths) or 0) - twice, (foot or 0) - twice)
    return { n = n, who = who }
end

Tale.ROWS_MAX = 8
function Tale.Reckoning(st)
    local rows = {}
    local hour, long = Tale.Hour(st.startDate), Tale.Length(st.duration)
    local deep = st.kind == "dungeon" or st.kind == "raid"
    -- (the author 5 Dec: "why it changed": it showed the hour while reading and
    -- the length at the end. It is the hour, always: as it stood while
    -- reading, when they came out at the end. How long is on hover.)
    local value = Tale.HourAt(st.startDate, st.duration) or hour or long or "unknown"
    -- (12 Dec) a run of two hours or more says how long it was, too
    local W = ns.NarratorWords and ns.NarratorWords()
    local hours = W and W.Hours and W.Hours(st.duration)
    if hours then value = value .. ", " .. hours .. " in" end
    rows[#rows + 1] = { key = "time", label = PartOfDay(st.startDate), value = value }
    local kills = #(type(st.bossKills) == "table" and st.bossKills or {})
    if deep then
        rows[#rows + 1] = { key = "crown", label = "Lords of the place", value = kills > 0 and (Count(kills) .. " fell") or "none fell", total = kills }
    end
    local ev = Tale.Events(st)
    local deaths = Tale.Falls(st, ev).n
    rows[#rows + 1] = { key = "death", label = "Falls", value = (deaths == 0 and "none") or (deaths == 1 and "one") or Count(deaths) }
    -- (the author 5 Dec: a row with nothing to say is left out: driven back only
    -- after a wipe)
    local wipes = tonumber(st.wipes) or 0
    if wipes > 0 then
        rows[#rows + 1] = { key = "down", label = "Driven back", value = (wipes == 1 and "once") or (Count(wipes) .. " times") }
    end
    -- (1.3, the author 13 Dec, for every player) everyone who stepped up on
    -- the run, from its own level lines in the order they stepped; the
    -- scenes' marks (only what Page 1 kept) when the recording is not kept
    local grew, seenGrew = {}, {}
    local function Grew(who)
        local f = First(who)
        if f ~= "" and not seenGrew[f] then seenGrew[f] = true grew[#grew + 1] = f end
    end
    local steps = {}
    for i, e in ipairs(ev or {}) do
        if e.kind == "level" and e.who then steps[#steps + 1] = { e = e, i = i } end
    end
    table.sort(steps, function(a, b)
        local ta, tb = tonumber(a.e.t) or 0, tonumber(b.e.t) or 0
        if ta ~= tb then return ta < tb end
        return a.i < b.i
    end)
    for _, x in ipairs(steps) do Grew(x.e.who) end
    if #steps == 0 then
        for _, sc in ipairs((Tale.Scenes(st))) do
            for _, b in ipairs(sc.levels or {}) do Grew(b.who) end
        end
    end
    if #grew > 0 then
        local list = #grew == 1 and grew[1] or (table.concat(grew, ", ", 1, #grew - 1) .. " and " .. grew[#grew])
        rows[#rows + 1] = { key = "up", label = "Grew stronger", value = list }
    end
    -- the chosen rows, from the run's lines when its recording is kept
    local picked = 0
    for _, d in ipairs(ns.TALE_ROWS) do
        if #rows >= Tale.ROWS_MAX or picked >= ns.TALE_ROWS_PICK then break end
        if not d.endgame and Tale.ROW_VALUE[d.key] and ns.TaleRowOn(d.key) then
            picked = picked + 1
            local ok, v = pcall(Tale.ROW_VALUE[d.key], st, ev)
            if ok and v and v ~= "" then rows[#rows + 1] = { key = d.key, label = d.label, value = v } end
        end
    end
    return rows
end

-- a hand-made tale may name rows its own way and give their last value:
-- show.labels[key], show.values[key]
function Tale.ShowRows(rows, show)
    if type(show) ~= "table" then return rows end
    for _, r in ipairs(rows) do
        if type(show.labels) == "table" and show.labels[r.key] then r.label = show.labels[r.key] end
        if type(show.values) == "table" and show.values[r.key] then r.value = show.values[r.key] end
    end
    return rows
end

-- (the author 5 Dec: "five went down" read as five dead; and many wordings,
-- picked to fit the run, unless the AI wrote its own line) The line under
-- the title. {n} how many ("Five"), {who} one alone, {k} lords overcome.
-- The party ventures in; "fell" only for a real fall.
Tale.FACT = {
    went = { "{n} ventured in together", "{n} went in side by side", "{n} took the road in together", "{n} set foot inside together" },
    wentOut = { "{n} set out together", "{n} took the road together", "{n} went out side by side" },
    alone = { "{who} ventured in alone", "{who} went in alone" },
    aloneOut = { "{who} set out alone", "{who} took the road alone" },
    lords = { "they overcame {k} lords of the place", "{k} lords of the place were overcome", "{k} of its lords met them and lost" },
    lord = { "they overcame one lord of the place", "one of its lords met them and lost" },
    none = { "no lord of the place stood in their way", "they kept clear of its lords" },
    safe = { "Everyone came home.", "Nobody was left behind.", "All of them walked out again." },
    one = { "One fell, and rose again.", "One of them fell, and got up again." },
    some = { "Some fell, and rose again.", "More than one fell; all of them rose again." },
    wipe = { "Once, all of them fell; they rose and went on.", "There was a moment when none were left standing. They went on anyway." },
    -- (1.2, W7) the one fall of the whole party, and the run given up after it (the lord
    -- still stood, or no lord fell): they left it there
    wipeLeft = { "Once, all of them fell, and they left it there.", "There was a moment when none were left standing. They did not go back in." },
    -- (12 Dec) all of them down more than once: how often, in words
    wipes = { "{times}, none were left standing, and each time they got up again.", "{times} all of them fell, and {times2} they rose again." },
    -- (12 Dec) the same, when they left with a lord that threw them back still standing
    wipesLeft = { "{times} all of them fell, and its lord still stood when they left.", "{times}, none were left standing, and they left with the lord still on its feet." },
}
local function Pick(list, seed)
    local h = 0
    for c in tostring(seed or ""):gmatch(".") do h = (h * 31 + c:byte()) % 100003 end
    return list[(h % #list) + 1]
end
-- (wentIn, 12 Dec: how many went in at the door, Tale.WentIn; the party
-- by default)
-- (12 Dec) a lord that threw them back and was never brought down
function Tale.LordStood(ev)
    local R = ns.narrator
    if type(ev) ~= "table" or not (R and R.Bosses) then return false end
    local ok, list = pcall(R.Bosses, ev)
    if not ok then return false end
    for _, b in ipairs(list or {}) do
        if (b.failed or 0) > 0 and not b.killed then return true end
    end
    return false
end

function Tale.Fact(st, party, wentIn, stood)
    if type(st.taleScenes) == "table" and type(st.taleScenes.line) == "string" and st.taleScenes.line ~= "" then
        return st.taleScenes.line
    end
    local F, seed = Tale.FACT, st.id or st.title or ""
    local n = tonumber(wentIn) or #party
    local inside = st.kind == "dungeon" or st.kind == "raid"
    local bits = {}
    if n > 1 then
        bits[#bits + 1] = (Pick(inside and F.went or F.wentOut, seed .. "w"):gsub("{n}", Cap(Count(n))))
    elseif n == 1 then
        bits[#bits + 1] = (Pick(inside and F.alone or F.aloneOut, seed .. "w"):gsub("{who}", party[1].first))
    end
    local kills = #(type(st.bossKills) == "table" and st.bossKills or {})
    if kills > 1 then bits[#bits + 1] = (Pick(F.lords, seed .. "k"):gsub("{k}", Count(kills)))
    elseif kills == 1 then bits[#bits + 1] = Pick(F.lord, seed .. "k")
    elseif inside then bits[#bits + 1] = Pick(F.none, seed .. "k") end
    local deaths, wipes = Tale.Falls(st).n, tonumber(st.wipes) or 0
    local gaveUp = wipes == 1 and (stood or (inside and kills == 0))
    local last = Pick((wipes > 1 and stood and F.wipesLeft) or (wipes > 1 and F.wipes) or (gaveUp and F.wipeLeft) or (wipes > 0 and F.wipe) or (deaths == 0 and F.safe) or (deaths == 1 and F.one) or F.some, seed .. "d")
    if wipes > 1 then
        local times = Count(wipes) .. " times"
        last = last:gsub("{times2}", (wipes == 2 and "twice" or times)):gsub("{times}", Cap(wipes == 2 and "twice" or times))
    end
    if #bits == 0 then return last end
    return table.concat(bits, "; ") .. ". " .. last
end

-- =========================================================
-- The run ledger (1.1.0, Page 2 Ledger v2, Neon's spec of 10 Dec): what
-- Page 2 of a dungeon shows, as plain numbers ("1% HP", "2m 48s",
-- "3 rezzes"): Page 2 keeps real numbers by the approved spec; the
-- in-character telling stays on Page 1. Built when the tale is opened,
-- never saved. In character each would read as a clerk's tally in the
-- margin ("came back from a breath", "the longest of the fights").
--   tale.ledger = { vitals, pace, highlights, hero }, and on each of the
--   company p.tag, p.tagLines and p.badges.
-- =========================================================
local function Nth(n)
    n = tonumber(n) or 0
    local last, tens = n % 10, n % 100
    if tens >= 11 and tens <= 13 then return n .. "th" end
    return n .. ((last == 1 and "st") or (last == 2 and "nd") or (last == 3 and "rd") or "th")
end
local function Num(n, one, many) n = tonumber(n) or 0 return n .. " " .. (n == 1 and one or many) end
local function Span(secs) return Tale.Span(secs) end
-- the scene a moment belongs to: the scene whose time span holds it
-- (sc.startT to sc.endT, the author's ruling of 10 Dec: by time overlap), else
-- the ribbon's beat of that kind at that moment, else the nearest beat
-- before it that has a scene
Tale.SCENE_SLACK = 5
local ledgerScenes
local function SceneAt(ribbon, t, kind)
    t = tonumber(t)
    if not t then return nil end
    for i, sc in ipairs(type(ledgerScenes) == "table" and ledgerScenes or {}) do
        local a, b = tonumber(sc.startT), tonumber(sc.endT)
        if a and b and t >= a - Tale.SCENE_SLACK and t <= b + Tale.SCENE_SLACK then return i end
    end
    local near, gap
    for _, b in ipairs(type(ribbon) == "table" and ribbon or {}) do
        local bt = tonumber(b.t)
        if bt and b.scene then
            if kind and b.kind == kind and math.abs(bt - t) < 1 then return b.scene, b end
            if bt <= t + 1 and (not gap or t - bt < gap) then near, gap = b.scene, t - bt end
        end
    end
    return near
end
Tale.SceneAt = SceneAt
-- the short label under a bar: the whole name when short, else its last word
Tale.SHORT_NAME = 10
function Tale.ShortName(name)
    name = tostring(name or "")
    if #name <= Tale.SHORT_NAME then return name end
    return name:match("(%S+)$") or name
end

-- ---------------------------------------------------------
-- The vital strip: 1h 47m, 6/6 Bosses, 1 Wipe, 5 Falls, 3 Level-Ups
-- ---------------------------------------------------------
-- (1.1.0, level 60 and old books) where no step in growing came, the fifth
-- cell is the next that holds: notable drops, set pieces, quests
function Tale.VitalFill(out, c)
    if #out >= 5 or type(c) ~= "table" then return out end
    for _, v in ipairs(out) do if v.key == "levels" then return out end end
    local drops = #(c.spoils or {}) + #(c.rest or {})
    local sets = 0
    for _, ms in ipairs(type(c.st.setMilestones) == "table" and c.st.setMilestones or {}) do
        if type(ms) == "table" and tonumber(ms.count) then sets = sets + 1 end
    end
    local quests = tonumber(c.st.questsDone) or 0
    for _, v in ipairs(out) do if v.key == "quests" then quests = 0 end end
    if drops > 0 then out[#out + 1] = { key = "drops", text = Num(drops, "Drop", "Drops") }
    elseif sets > 0 then out[#out + 1] = { key = "sets", text = Num(sets, "Set Piece", "Set Pieces") }
    elseif quests > 0 then out[#out + 1] = { key = "quests", text = Num(quests, "Quest", "Quests") } end
    return out
end
function Tale.Vitals(st, ev, fights, tally, secs)
    local out = {}
    secs = tonumber(secs) or tonumber(st.duration)
    if secs and secs > 0 then out[#out + 1] = { key = "time", text = Span(secs) } end
    local killed, order = 0, {}
    for _, f in ipairs(fights or {}) do
        if f.killed then
            killed = killed + 1
            order[#order + 1] = killed .. ". " .. f.name .. ((f.dur or 0) > 0 and (", " .. Span(f.dur)) or "")
        end
    end
    if killed == 0 then
        for i, b in ipairs(type(st.bossKills) == "table" and st.bossKills or {}) do
            local n = type(b) == "table" and (b.name or b.foe) or b
            if type(n) == "string" then killed = killed + 1 order[#order + 1] = i .. ". " .. BossName(n) end
        end
    end
    local total = tonumber(st.totalBosses) or (ns.JournalBossCount and ns.JournalBossCount(st.instanceName)) or nil
    if total and total < killed then total = nil end
    if killed > 0 or total then
        out[#out + 1] = { key = "bosses", text = (total and (killed .. "/" .. total) or tostring(killed)) .. (((total or killed) == 1) and " Boss" or " Bosses"),
            title = "Boss kill order", lines = #order > 0 and order or { "No boss fell." } }
    end
    local wipes = tonumber(st.wipes) or 0
    if wipes == 0 then for _, e in ipairs(ev or {}) do if e.kind == "wipe" then wipes = wipes + 1 end end end
    if wipes > 0 then out[#out + 1] = { key = "wipes", text = Num(wipes, "Wipe", "Wipes") } end
    local falls = tally and tally.falls or 0
    if falls > 0 or killed >= 3 then out[#out + 1] = { key = "falls", text = Num(falls, "Fall", "Falls") } end
    local ups = 0
    for _, e in ipairs(ev or {}) do if e.kind == "level" and e.who then ups = ups + 1 end end
    if ups > 0 then out[#out + 1] = { key = "levels", text = Num(ups, "Level-Up", "Level-Ups") } end
    return out
end

-- ---------------------------------------------------------
-- The encounter pace: a bar for each boss that fell, at its moment
-- ---------------------------------------------------------
Tale.LEVEL_AFTER = 15
-- the words beside a boss row's star: "Lv 25", "Isolde 25, Bramwell 25" or "3 leveled"
function Tale.LevelWords(list, room)
    if type(list) ~= "table" or #list == 0 then return nil end
    if #list == 1 then return list[1].n and ("Lv " .. list[1].n) or "Lv up" end
    local names = {}
    for _, l in ipairs(list) do names[#names + 1] = l.who .. (l.n and (" " .. l.n) or "") end
    local all = table.concat(names, ", ")
    if #all <= (room or 22) then return all end
    return #list .. " leveled"
end
function Tale.Pace(st, ev, fights, secs, ribbon)
    secs = tonumber(secs) or 0
    local pace = { secs = secs, bars = {}, wipes = {}, levels = {} }
    if secs <= 0 then return pace end
    Tale.PaceBars(pace, fights, ribbon)
    Tale.PaceEvents(pace, ev, ribbon, true)
    return pace
end
-- a bar for each boss that fell at a known moment
function Tale.PaceBars(pace, fights, ribbon)
    for _, f in ipairs(fights or {}) do
        if f.killed and tonumber(f.t) then
            local scene = SceneAt(ribbon, f.t, "boss")
            pace.bars[#pace.bars + 1] = { name = f.name, short = Tale.ShortName(f.name), dur = (f.dur or 0) > 0 and f.dur or nil,
                t = tonumber(f.t), outcome = f.outcome, final = f.outcome == "final", falls = f.falls or 0,
                title = f.name, lines = Tale.FightLines(f), scene = scene, kind = "boss" }
        end
    end
end
-- the wipes (when `wipes`) and the steps in growing, each step on the bar
-- of the fight it came in (any kind of bar: a raid's lords, a road's places)
function Tale.PaceEvents(pace, ev, ribbon, wipes)
    for i, e in ipairs(ev or {}) do
        if wipes and e.kind == "wipe" and tonumber(e.t) then
            local scene, beat = SceneAt(ribbon, e.t, "wipe")
            local foe = Tale.WipeFoe(ev, e)
            local lines = beat and type(beat.lines) == "table" and beat.lines
                or { foe and ("By " .. foe) or "Everyone fell", Tale.Into(e.t) }
            pace.wipes[#pace.wipes + 1] = { t = tonumber(e.t), name = foe, title = "Wipe" .. (foe and (": " .. foe) or ""),
                lines = lines, scene = scene, kind = "wipe", i = i }
        elseif e.kind == "level" and e.who and tonumber(e.t) then
            -- (10 Dec) a step in growing stands on a boss row only when it came
            -- in that fight or within LEVEL_AFTER seconds of the kill; the
            -- others are told by the strip, the company and Page 1
            local t, bar = tonumber(e.t), nil
            for k, b in ipairs(pace.bars) do
                if b.t and b.kind ~= "place" and t >= b.t - (b.dur or 5) - 2 and t <= b.t + Tale.LEVEL_AFTER then bar = k break end
            end
            if bar then
                local scene, beat = SceneAt(ribbon, e.t, "level")
                local who = First(e.who)
                local lv = { t = t, who = who, n = tonumber(e.n), scene = scene, kind = "level", bar = bar,
                    title = who .. (tonumber(e.n) and (", level " .. e.n) or " grew"),
                    lines = beat and type(beat.lines) == "table" and beat.lines or { Tale.Into(e.t) } }
                pace.levels[#pace.levels + 1] = lv
                local b = pace.bars[bar]
                b.levels = b.levels or {}
                b.levels[#b.levels + 1] = lv
            end
        end
    end
end

-- ---------------------------------------------------------
-- The run highlights: a pool of nine, in this order; the first six
-- that hold are shown (a stat the player pinned in Options comes first,
-- one they turned off never shows). Each: { key, label, icon, name, num,
-- title, lines, t, scene }
-- ---------------------------------------------------------
Tale.HIGHLIGHTS_MAX = 6
Tale.HIGHLIGHT_TRIGGER = { closest = 25, said = 3, loot = 2, quickest = 2, clean = 3 }
-- the Options row (ns.TALE_ROWS) each stat answers to; a stat with none is always in the pool
Tale.HIGHLIGHT_OPTION = { closest = "close", hardest = "fight", revives = "back", quests = "flag", said = "said",
    deadliest = "deadliest", quickest = "quickest", loot = "finds", roads = "roads", clean = "roads", foes = "foes", new = "new",
    set_full = "set_full", first_kill = "first_kill", set_piece = "set_piece", epic_drop = "epic_drop" }
local function OwnerFirst(st) return First(st.owner or st.char or (ns.PlayerName and ns.PlayerName()) or "") end
local function Shared(st, name)
    local key = ns.CompanionByName and ns.CompanionByName(name)
    if not (key and ns.CompanionSharedAdventures) then return nil end
    local n, upto = 0, tostring(st.startDate or "")
    for _, r in ipairs(ns.CompanionSharedAdventures(key) or {}) do
        if r.storyId or r.runId then
            if upto == "" or tostring(r.date or "") <= upto then n = n + 1 end
        end
    end
    return n, key
end
Tale.LedgerShared = Shared
-- (1.1.0, the endgame pool: thirteen stats in this order; the set, first
-- kill and epic stats register from TaleSets, TaleRaidWire and TaleSpoils,
-- the old-book ones from TaleFailover. Tale.AddHighlight(def) puts one in.)
Tale.HIGHLIGHT_ORDER = { "set_full", "first_kill", "set_piece", "closest", "hardest", "epic_drop", "deadliest", "revives",
    "quickest", "quests", "said", "loot", "clean", "roads", "foes", "new" }
Tale.HIGHLIGHT_STATS = Tale.HIGHLIGHT_STATS or {}
function Tale.AddHighlight(def)
    if type(def) == "table" and def.key and type(def.fn) == "function" then Tale.HIGHLIGHT_STATS[def.key] = def end
end
-- the pool as it stands, in its order (a stat nobody registered is skipped)
function Tale.HighlightPool()
    local out = {}
    for _, key in ipairs(Tale.HIGHLIGHT_ORDER) do
        if Tale.HIGHLIGHT_STATS[key] then out[#out + 1] = Tale.HIGHLIGHT_STATS[key] end
    end
    return out
end
for _, def in ipairs({
    { key = "closest", label = "Closest Call", icon = "ink-down.png", fn = function(c)
        local run = c.run
        local near = run and type(run.nearest) == "table" and run.nearest
            or (run and type(run.closest) == "table" and run.closest) or nil
        local who, pct, foe, by = near and near.who, near and tonumber(near.pct), near and near.foe, near and near.by
        if not who then
            for _, e in ipairs(c.ev or {}) do
                if e.kind == "danger" and e.who and tonumber(e.pct) and (not pct or e.pct < pct) then who, pct = e.who, e.pct end
            end
        end
        if not (who and pct and pct > 0 and pct < Tale.HIGHLIGHT_TRIGGER.closest) then return nil end
        local f = First(who)
        local lines = { f .. " dropped to " .. pct .. "% HP and stood" }
        if foe and foe ~= "" then lines[#lines + 1] = "Fighting " .. BossName(foe) end
        if not by then
            for _, e in ipairs(c.ev or {}) do
                if e.kind == "saved" and e.who and First(e.who) == f and e.by then by = e.by break end
            end
        end
        if by and First(by) ~= f then lines[#lines + 1] = "Saved by " .. First(by) end
        return { name = f, num = pct .. "% HP", lines = lines }
    end },
    { key = "hardest", label = "Hardest Fight", icon = "ink-boss-hardest.png", fn = function(c)
        -- (pass 2c) by the spans the book and Page 1 use (f.span, ns.narrator.KillDur);
        -- with no failed try and a lord's fight that cannot be timed, no row at all
        local best, allTimed = nil, true
        local SPAN = Tale.SPAN or {}
        -- (a fight of a raid night's own list has no span beside it: its own length)
        local SP = setmetatable({}, { __index = function(_, f) return SPAN[f] or tonumber(f.dur) end })
        for _, f in ipairs(c.fights or {}) do
            if f.killed then
                if not ((SP[f] or 0) > 0) then allTimed = false end
                if not best or (f.failed or 0) > (best.failed or 0)
                    or ((f.failed or 0) == (best.failed or 0) and (SP[f] or 0) > (SP[best] or 0)) then best = f end
            end
        end
        if not best then return nil end
        if (best.failed or 0) == 0 and not allTimed then return nil end
        -- (a lord that drove them back twice or more and then fell: the wall broken)
        if (best.failed or 0) >= 2 then
            return { label = "Wall Broken", name = best.name, num = (best.failed + 1) .. " tries", lines = Tale.FightLines(best), t = best.t }
        end
        local num = (SP[best] or 0) > 0 and Span(SP[best]) or ((best.failed or 0) > 0 and Num(best.failed, "wipe", "wipes")) or "1st try"
        return { name = best.name, num = num, lines = Tale.FightLines(best), t = best.t }
    end },
    { key = "deadliest", label = "Deadliest Foe", icon = "ink-death.png", fn = function(c)
        local d = c.tally and c.tally.deadliestFoe
        if not (d and d.n > 0) then return nil end
        return { name = d.foe, num = Num(d.n, "fall", "falls"), t = d.t,
            lines = { "Who fell to it: " .. table.concat(d.who, ", "), d.t and ("First fall: " .. Tale.Into(d.t)) or nil } }
    end },
    { key = "revives", label = "Clutch Revives", icon = "ink-up.png", fn = function(c)
        local r = c.tally and c.tally.topRez
        if not (r and r.n > 0) then return nil end
        return { name = r.who, num = Num(r.n, "rez", "rezzes"),
            lines = { #r.targets > 0 and ("Raised " .. table.concat(r.targets, ", ")) or (r.who .. " raised the fallen") } }
    end },
    { key = "quickest", label = "Quickest Kill", icon = "ink-time.png", fn = function(c)
        local timed, quick, sum = 0, nil, 0
        for _, f in ipairs(c.fights or {}) do
            if f.killed and (f.dur or 0) > 0 then
                timed, sum = timed + 1, sum + f.dur
                if not quick or f.dur < quick.dur then quick = f end
            end
        end
        if timed < Tale.HIGHLIGHT_TRIGGER.quickest then return nil end
        local lines = Tale.FightLines(quick)
        lines[#lines + 1] = "Average boss fight " .. Span(math.floor(sum / timed + 0.5))
        return { name = quick.name, num = Span(quick.dur), lines = lines, t = quick.t }
    end },
    { key = "quests", label = "Quests Done", icon = "ink-flag.png", fn = function(c)
        local n = tonumber(c.st.questsDone) or 0
        if n <= 0 then return nil end
        local lines, seen = {}, {}
        for _, e in ipairs(c.ev or {}) do
            if e.kind == "quest" and e.name and not seen[e.name] and #lines < 6 then seen[e.name] = true lines[#lines + 1] = e.name end
        end
        if #lines == 0 then lines[1] = OwnerFirst(c.st) .. "'s own quests" end
        return { name = nil, num = Num(n, "quest", "quests"), lines = lines }
    end },
    { key = "said", label = "Most to Say", icon = "ink-speech.png", fn = function(c)
        local top
        for _, p in ipairs(c.party or {}) do if (p.said or 0) > 0 and (not top or p.said > top.said) then top = p end end
        if not (top and top.said >= Tale.HIGHLIGHT_TRIGGER.said) then return nil end
        return { name = top.first, num = Num(top.said, "line", "lines"), lines = { top.bestLine or (top.first .. " said the most") } }
    end },
    { key = "loot", label = "Loot Haul", icon = "ink-loot.png", fn = function(c)
        local all = {}
        for _, it in ipairs(c.spoils or {}) do all[#all + 1] = it end
        for _, it in ipairs(c.rest or {}) do all[#all + 1] = it end
        if #all < Tale.HIGHLIGHT_TRIGGER.loot then return nil end
        local by = {}
        for _, it in ipairs(all) do local q = tonumber(it.q) or 1 by[q] = (by[q] or 0) + 1 end
        local NAMES = { [5] = "legendary", [4] = "epic", [3] = "rare", [2] = "uncommon", [1] = "common" }
        local lines = {}
        for q = 5, 1, -1 do
            if by[q] then
                local hex = ns.QUALITY_HEX and ns.QUALITY_HEX[q]
                local w = by[q] .. " " .. NAMES[q]
                lines[#lines + 1] = hex and ("|cff" .. hex .. w .. "|r") or w
            end
        end
        return { name = nil, num = Num(#all, "notable drop", "notable drops"), lines = lines }
    end },
    { key = "clean", label = "Clean Sweep", icon = "ink-boss-clean.png", fn = function(c)
        local killed = 0
        for _, f in ipairs(c.fights or {}) do if f.killed then killed = killed + 1 end end
        if (c.tally and c.tally.falls or 0) > 0 or killed < Tale.HIGHLIGHT_TRIGGER.clean then return nil end
        local total = tonumber(c.st.totalBosses) or (ns.JournalBossCount and ns.JournalBossCount(c.st.instanceName)) or killed
        if total < killed then total = killed end
        return { name = "0 falls", num = killed .. "/" .. total .. " clean", lines = { "Every boss fell and nobody fell with them" } }
    end },
    { key = "roads", label = "Roads Together", icon = "ink-bond.png", fn = function(c)
        local best, most
        local me = OwnerFirst(c.st)
        for _, p in ipairs(c.party or {}) do
            if p.first ~= me then
                local n = Shared(c.st, p.name)
                if n and n > 1 and (not most or n > most) then best, most = p, n end
            end
        end
        if not best then return nil end
        return { name = best.first, num = Nth(most) .. " run", lines = { Nth(most) .. " run together with " .. best.first } }
    end },
}) do Tale.AddHighlight(def) end
-- the Options row's own default (ns.TALE_ROWS)
local function RowDefault(opt)
    for _, d in ipairs(ns.TALE_ROWS) do if d.key == opt then return d.on end end
    return false
end
-- pinned: a row the player turned on that is off at first; off: a row
-- on at first that they turned off. A row off at first and left off is
-- neither: its stat takes its place in the order like any other.
function Tale.HighlightPin(key)
    local opt = Tale.HIGHLIGHT_OPTION[key]
    if not opt then return false, false end
    local on, first = ns.TaleRowOn(opt), RowDefault(opt)
    return on and not first, first and not on
end
function Tale.Highlights(c)
    local pinned, rest = {}, {}
    local cleanShown = false
    for _, d in ipairs(Tale.HighlightPool()) do
        local pin, off = Tale.HighlightPin(d.key)
        -- (slot nine is Clean Sweep or Roads Together, never both)
        if not off and not (d.key == "roads" and cleanShown) then
            local ok, h = pcall(d.fn, c)
            if not ok and ns.Debug then ns.Debug("ui", "tale highlight " .. d.key .. ": " .. tostring(h)) end
            if ok and type(h) == "table" then
                h.key, h.label, h.icon = d.key, h.label or d.label, h.icon or d.icon
                h.short = h.short or (Tale.HIGHLIGHT_SHORT or {})[h.label]
                h.title = h.title or h.label
                if h.t and c.ribbon then h.scene = SceneAt(c.ribbon, h.t) end
                if d.key == "clean" then cleanShown = true end
                table.insert(pin and pinned or rest, h)
            end
        end
    end
    local out = {}
    for _, h in ipairs(pinned) do if #out < Tale.HIGHLIGHTS_MAX then out[#out + 1] = h end end
    for _, h in ipairs(rest) do if #out < Tale.HIGHLIGHTS_MAX then out[#out + 1] = h end end
    return out
end

-- ---------------------------------------------------------
-- The company's rows: one factual tag each, and the small counts
-- ---------------------------------------------------------
local function MetTonight(st, name)
    local key = ns.CompanionByName and ns.CompanionByName(name)
    local e = key and RetoldDB and RetoldDB.players and RetoldDB.players[key]
    local met = e and ns.StampTime and ns.StampTime(e.firstMet)
    local t0 = ns.StampTime and ns.StampTime(st.startDate)
    return met and t0 and met >= t0 - 600 or false
end
function Tale.RosterTags(c)
    local me = OwnerFirst(c.st)
    local found, savedBy = {}, {}
    for _, it in ipairs(c.spoils or {}) do if it.who then found[it.who] = (found[it.who] or 0) + 1 end end
    for _, it in ipairs(c.rest or {}) do if it.who then found[it.who] = (found[it.who] or 0) + 1 end end
    for _, e in ipairs(c.ev or {}) do
        if e.kind == "saved" and e.by and e.who and First(e.by) ~= First(e.who) then
            local b = First(e.by)
            if not savedBy[b] or (tonumber(e.pct) or 101) < (savedBy[b].pct or 101) then savedBy[b] = { who = First(e.who), pct = tonumber(e.pct) } end
        end
    end
    local near = c.run and type(c.run.nearest) == "table" and c.run.nearest
    if near and near.by and near.who and First(near.by) ~= First(near.who) then
        local b = First(near.by)
        if not savedBy[b] or (tonumber(near.pct) or 101) < (savedBy[b].pct or 101) then savedBy[b] = { who = First(near.who), pct = tonumber(near.pct) } end
    end
    local deep = c.st.kind == "dungeon" or c.st.kind == "raid"
    for _, p in ipairs(c.party or {}) do
        local tag, lines
        -- (10 Dec, every row says something: you; a road shared; a deed;
        -- a first meeting or a first run together)
        local n = p.first ~= me and Shared(c.st, p.name) or nil
        local sv = savedBy[p.first]
        local othersFell = (c.tally and c.tally.falls or 0) - (p.falls or 0) > 0
        local function Deed()
            if (p.rezzes or 0) > 0 then return "Rezzed " .. p.rezzes, { "Raised the fallen " .. Num(p.rezzes, "time", "times") } end
            if sv then
                return "Saved " .. sv.who .. (sv.pct and (" at " .. sv.pct .. "%") or ""),
                    { "Pulled " .. sv.who .. " back" .. (sv.pct and (" from " .. sv.pct .. "% HP") or "") }
            end
            -- (10 Dec: a day in the world earns it too)
            if (p.falls or 0) == 0 and othersFell then return "0 falls", { deep and "Never fell on this run" or "Never fell that day" } end
        end
        if p.first == me then
            tag, lines = Deed()
            if not tag then tag, lines = "You", { "The one who kept this book" } end
        elseif n and n >= 2 then
            tag, lines = Nth(n) .. " run together", { Nth(n) .. " run together, counting this one" }
        else
            tag, lines = Deed()
            if not tag and MetTonight(c.st, p.name) then tag, lines = "Met tonight", { "First met on this run" }
            elseif not tag then tag, lines = "First run together", { "The first run you kept together" } end
        end
        p.tag, p.tagLines = tag, lines
        local lv
        for _, l in ipairs(type(p.levels) == "table" and p.levels or {}) do if l.n and (not lv or l.n > lv) then lv = l.n end end
        p.badges = { level = lv, falls = (p.falls or 0) > 0 and p.falls or nil, finds = found[p.first],
            said = (p.said or 0) > 0 and p.said or nil }
    end
    return c.party
end

-- All of it, for a dungeon's Page 2; nil when the run's lines are not kept
function Tale.Ledger(st, ev, party, fights, spoils, rest, falls, ribbon, secs, scenes)
    if type(st) ~= "table" then return nil end
    ledgerScenes = scenes
    local c = { st = st, ev = ev, party = party, fights = fights or {}, spoils = spoils, rest = rest, ribbon = ribbon, scenes = scenes, secs = secs,
        run = ns.StoryRun and ns.StoryRun(st) or nil }
    c.tally = Tale.Tallies(st, ev, party, falls)
    c.mode = Tale.Mode(st)
    Tale.RosterTags(c)
    local out = {
        vitals = Tale.Vitals(st, ev, c.fights, c.tally, secs),
        pace = Tale.Pace(st, ev, c.fights, secs, ribbon),
        tally = c.tally, mode = c.mode,
    }
    -- (1.1.0: a day in the world and an old book reshape it before the
    -- highlights are chosen; TaleWorld.lua, TaleFailover.lua. A raid night
    -- reshapes it later, from its own facts: TaleRaidWire.lua)
    for _, key in ipairs({ c.mode, "any" }) do
        local fn = Tale.LedgerShapers[key]
        if type(fn) == "function" then
            local ok, err = pcall(fn, out, c)
            if not ok and ns.Debug then ns.Debug("ui", "tale ledger " .. key .. ": " .. tostring(err)) end
        end
    end
    Tale.VitalFill(out.vitals, c)
    out.highlights = Tale.Highlights(c)
    out.ctx = c
    ledgerScenes = nil
    return out
end
-- the hooks above (mode -> fn(ledger, c)); "any" runs for every kind
Tale.LedgerShapers = Tale.LedgerShapers or {}
-- the moment a ledger was made for, so a later shaper can place its pieces
function Tale.LedgerSceneAt(scenes, ribbon, t, kind)
    ledgerScenes = scenes
    local a, b = SceneAt(ribbon, t, kind)
    ledgerScenes = nil
    return a, b
end
