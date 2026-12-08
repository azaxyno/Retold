local _, ns = ...

-- =========================================================
-- The short tale, the reckoning (1.0.4, from TaleBuild.lua): the rows of
-- the right page ({ key, label, value }, values in words, never a
-- figure), what each tells under the mouse, the rows a player can choose
-- in Options, and the one italic line under the title.
-- =========================================================
local Tale = ns.tale
local Count, Cap, First, BossFirst = Tale.Count, Tale.Cap, Tale.First, Tale.BossFirst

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
-- choose in Options > Effects > The reckoning in a short tale; the first
-- four are on at first. Each gives its value in words, or nil (no row).
ns.TALE_ROWS = {
    { key = "fight", label = "Hardest fight", on = true, tip = "The lord who held out longest, or was tried again." },
    { key = "close", label = "Closest call", on = true, tip = "Who came nearest to falling and did not." },
    { key = "flag", label = "The errand", on = true, tip = "The errands done along the way." },
    { key = "said", label = "Most to say", on = true, tip = "Who said the most in character." },
    { key = "back", label = "Brought back", on = false, tip = "How often someone was brought back to life, and by whom." },
    { key = "roads", label = "Roads together", on = false, tip = "The friend you have shared the most books with." },
    { key = "foes", label = "Foes beaten", on = false, tip = "How many foes fell, in words." },
    { key = "new", label = "New ground", on = false, tip = "A place you had never been before." },
    { key = "finds", label = "Finds kept", on = false, tip = "How many finds were worth keeping." },
}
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
        local b = ev and R and R.Hardest and R.Hardest((R.Bosses(ev)))
        if not b then return nil end
        return BossFirst(b.foe) .. ((b.failed or 0) > 0 and ", tried again" or ", the longest")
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
        for _, e in ipairs(ev or {}) do if e.kind == "bosskill" and e.foe then names[#names + 1] = BossFirst(e.foe) end end
        if #names == 0 then
            for _, b in ipairs(type(st.bossKills) == "table" and st.bossKills or {}) do
                local n = type(b) == "table" and (b.name or b.foe) or b
                if type(n) == "string" then names[#names + 1] = First(n) end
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
        if #out == 0 then out[1] = (tonumber(st.deaths) or 0) > 0 and "Some fell, and rose again." or "Nobody fell." end
        return out
    end,
    down = function(st, ev)
        local out = {}
        for _, e in ipairs(ev or {}) do
            if (e.kind == "reset" or (e.kind == "wipe" and e.foe)) and e.foe and #out < 3 then
                out[#out + 1] = "Driven back by " .. BossFirst(e.foe) .. ", and they came again."
            end
        end
        if #out == 0 then out[1] = "Driven back, and they came again." end
        return out
    end,
    up = function(st, ev, tale)
        local out, last = {}, nil
        for _, e in ipairs(ev or {}) do
            if e.kind == "bosskill" and e.foe then last = BossFirst(e.foe) end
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
        local b = ev and R and R.Hardest and R.Hardest((R.Bosses(ev)))
        if not b then return nil end
        local out = { BossFirst(b.foe) .. " held out the longest of them." }
        if (b.failed or 0) > 0 then out[#out + 1] = "They were driven back " .. Times(b.failed) .. " before it fell." end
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
    local ev
    local run = ns.StoryRun and ns.StoryRun(st) or nil
    if run and ns.narrator and ns.narrator.Events then
        local ok, list = pcall(ns.narrator.Events, run)
        ev = ok and list or nil
    end
    local ok, out = pcall(fn, st, ev, tale)
    if not ok or type(out) ~= "table" then return nil end
    local clean = {}
    for _, l in ipairs(out) do if type(l) == "string" and l ~= "" then clean[#clean + 1] = (l:gsub("%d+", function(d) return Count(tonumber(d)) end)) end end
    return #clean > 0 and clean or nil
end
Tale.ROWS_MAX = 8
function Tale.Reckoning(st)
    local rows = {}
    local hour, long = Tale.Hour(st.startDate), Tale.Length(st.duration)
    local deep = st.kind == "dungeon" or st.kind == "raid"
    -- (the author 5 Dec: "why it changed": it showed the hour while reading and
    -- the length at the end. It is the hour, always: as it stood while
    -- reading, when they came out at the end. How long is on hover.)
    rows[#rows + 1] = { key = "time", label = PartOfDay(st.startDate), value = Tale.HourAt(st.startDate, st.duration) or hour or long or "unknown" }
    local kills = #(type(st.bossKills) == "table" and st.bossKills or {})
    if deep then
        rows[#rows + 1] = { key = "crown", label = "Lords of the place", value = kills > 0 and (Count(kills) .. " fell") or "none fell", total = kills }
    end
    local deaths = tonumber(st.deaths) or 0
    rows[#rows + 1] = { key = "death", label = "Falls", value = (deaths == 0 and "none") or (deaths == 1 and "one") or Count(deaths) }
    -- (the author 5 Dec: a row with nothing to say is left out: driven back only
    -- after a wipe)
    local wipes = tonumber(st.wipes) or 0
    if wipes > 0 then
        rows[#rows + 1] = { key = "down", label = "Driven back", value = (wipes == 1 and "once") or (Count(wipes) .. " times") }
    end
    local grew = {}
    for _, sc in ipairs((Tale.Scenes(st))) do
        for _, b in ipairs(sc.levels or {}) do
            local f = First(b.who)
            local dup = false
            for _, g in ipairs(grew) do if g == f then dup = true end end
            if not dup then grew[#grew + 1] = f end
        end
    end
    if #grew > 0 then rows[#rows + 1] = { key = "up", label = "Grew stronger", value = table.concat(grew, ", ") } end
    -- the chosen rows, from the run's lines when its recording is kept
    local run = ns.StoryRun and ns.StoryRun(st) or nil
    local ev
    if run and ns.narrator and ns.narrator.Events then
        local ok, list = pcall(ns.narrator.Events, run)
        ev = ok and list or nil
    end
    local picked = 0
    for _, d in ipairs(ns.TALE_ROWS) do
        if #rows >= Tale.ROWS_MAX or picked >= ns.TALE_ROWS_PICK then break end
        if ns.TaleRowOn(d.key) then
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
}
local function Pick(list, seed)
    local h = 0
    for c in tostring(seed or ""):gmatch(".") do h = (h * 31 + c:byte()) % 100003 end
    return list[(h % #list) + 1]
end
function Tale.Fact(st, party)
    if type(st.taleScenes) == "table" and type(st.taleScenes.line) == "string" and st.taleScenes.line ~= "" then
        return st.taleScenes.line
    end
    local F, seed = Tale.FACT, st.id or st.title or ""
    local n = #party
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
    local deaths, wipes = tonumber(st.deaths) or 0, tonumber(st.wipes) or 0
    local last = Pick((wipes > 0 and F.wipe) or (deaths == 0 and F.safe) or (deaths == 1 and F.one) or F.some, seed .. "d")
    if #bits == 0 then return last end
    return table.concat(bits, "; ") .. ". " .. last
end
