local _, ns = ...

-- =========================================================
-- The short tale, the facts for the keepsakes of Page 2 (1.1.0, the
-- two-page overhaul). Plain facts only, built when the tale is opened
-- and never saved; the pages word and draw them.
--  * Tale.Ribbon: the run's key beats in order (the start, the lords of
--    the place, the hardest fight, a fall or a time the party was driven
--    back, someone growing stronger, the best find), each with its moment
--    and the scene of Page 1 that tells it;
--  * Tale.QuillTally: how much each of the party had to say, as one to
--    five marks beside their name (never a count of lines);
--  * Tale.IsFieldNote: a thin outing in the open world, which is a single
--    note and not a spread; Tale.SameDayNotes: the other small outings of
--    its day.
-- In character a beat reads as a stamp on the road ("here Thal fell",
-- "here the lord of the mines was beaten"); the marks as strokes of the
-- quill ("had much to say that night").
-- =========================================================
local Tale = ns.tale
local First, BossName = Tale.First, Tale.BossName

-- (the author, 9 Dec: a dungeon of six lords filled all seven places with
-- crowns and the wipe and the growing between them were lost; the ribbon
-- now holds eleven, and the arc keeps one beat of every kind it had)
Tale.RIBBON_MAX = 11
-- (which beats stay when a long run has more than the ribbon holds: the
-- lowest goes first, the latest of them before the earliest; the last
-- lord to fall and the only beat of its kind count as LONE_KEEP)
Tale.RIBBON_KEEP = { start = 9, boss = 7, wipe = 6, treasure = 5, level = 4, fight = 3, fall = 2 }
Tale.LONE_KEEP = 8
Tale.FALL_GROUP = 45        -- seconds: falls this close together are one beat

-- the scene whose span holds moment t (else the nearest one before it)
local function SceneAt(scenes, t)
    if not t then return nil end
    local best
    for i, sc in ipairs(scenes or {}) do
        if sc.startT and sc.endT then
            if t >= sc.startT and t <= sc.endT then return i end
            if sc.startT <= t then best = i end
            best = best or i
        end
    end
    return best
end

local function Plain(s)
    return (ns.StripColors(tostring(s or "")):gsub("^%[(.-)%]$", "%1"):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Returns { { kind, t, at, scene, who, name, hardest, last } } in the run's
-- order. kind: start, boss, fight, wipe, fall, level, treasure. t:
-- seconds from the run's first line (nil when the recording is not
-- kept); at: the same as a share of the run, 0 to 1; scene: the index of
-- the Page 1 scene that tells it (nil when the scenes carry no moments).
-- A wipe beat may carry count: how many times in a row the same lord drove them back.
-- name: a lord's whole name, never shortened. last: the last lord to fall.
function Tale.Ribbon(st, scenes, spoils, ev)
    if type(st) ~= "table" then return {} end
    local beats = {}
    local party, open = {}, true
    for _, p in ipairs(Tale.Party(st)) do party[p.first], open = true, false end
    local function Ours(who) return who and (open or party[First(who)]) end
    local function Add(b)
        b.order = #beats + 1
        beats[#beats + 1] = b
        return b
    end
    Add({ kind = "start", t = ev and 0 or nil, name = Tale.Place(st.zone, st.instanceName) })
    local best = type(spoils) == "table" and spoils[1] or nil
    if ev then
        local R = ns.narrator
        -- (pass 2d) the same hardest lord as Page 1 and Page 2 (R.HardestLord)
        local hard = R and R.HardestLord and R.Bosses and R.HardestLord((R.Bosses(ev))) or nil
        local hardKilled = false
        local lastFall, found
        for idx, e in ipairs(ev) do
            if e.kind == "bosskill" and e.foe then
                local isHard = hard and hard.foe == e.foe or nil
                hardKilled = hardKilled or isHard == true
                Add({ kind = "boss", t = e.t, name = BossName(e.foe), full = e.foe, hardest = isHard, i = idx })
            elseif e.kind == "wipe" then
                Add({ kind = "wipe", t = e.t, name = e.foe and e.foe ~= "" and BossName(e.foe) or nil,
                    full = e.foe, pct = e.pct, i = idx, lastI = idx })
                lastFall = e.t
            elseif e.kind == "death" and Ours(e.who) then
                -- (falls close together are one beat; a wipe's own falls are the wipe)
                if not lastFall or e.t - lastFall > Tale.FALL_GROUP then
                    Add({ kind = "fall", t = e.t, who = First(e.who), foe = e.foe, blow = e.blow, i = idx })
                end
                lastFall = e.t
            elseif e.kind == "level" and Ours(e.who) then
                Add({ kind = "level", t = e.t, who = First(e.who), n = tonumber(e.n), i = idx })
            elseif e.kind == "loot" and best and not found and Plain(e.item) == Plain(best.name) then
                found = Add({ kind = "treasure", t = e.t, name = best.name, who = best.who, from = e.from, i = idx })
            end
        end
        -- (a fall just before the party was driven back is that same beat)
        for i = #beats, 1, -1 do
            local b = beats[i]
            if b.kind == "fall" then
                for _, w in ipairs(beats) do
                    if w.kind == "wipe" and w.t >= b.t and w.t - b.t <= Tale.FALL_GROUP then table.remove(beats, i) break end
                end
            end
        end
        -- (the same lord driving them back again and again, with nothing
        -- between, is one dip on the way, counted: "Driven back three times")
        for i = #beats, 2, -1 do
            local b, prev = beats[i], beats[i - 1]
            if b.kind == "wipe" and prev.kind == "wipe" and (b.name or "") == (prev.name or "") then
                prev.count = (prev.count or 1) + (b.count or 1)
                prev.lastI = b.lastI or prev.lastI
                table.remove(beats, i)
            end
        end
        -- the hardest fight when it was not a lord who fell (one who
        -- drove them back and was left standing)
        -- (when the ribbon already has the time it drove them back, that
        -- beat is the hardest fight)
        if hard and not hardKilled and (hard.failed or 0) > 0 then
            local drove
            for _, b in ipairs(beats) do
                if b.kind == "wipe" and b.name == BossName(hard.foe) then drove = b end
            end
            if drove then
                drove.hardest = true
            else
                local e = ev[hard.last]
                Add({ kind = "fight", t = e and e.t or nil, name = BossName(hard.foe), full = hard.foe, hardest = true })
            end
        end
        if best and not found then Add({ kind = "treasure", name = best.name, who = best.who }) end
    else
        -- no recording: what the book itself keeps, in the order of its telling
        for _, name in ipairs(type(st.bossKills) == "table" and st.bossKills or {}) do
            if type(name) == "string" and name ~= "" then Add({ kind = "boss", name = BossName(name), full = name }) end
        end
        for si, sc in ipairs(scenes or {}) do
            for _, b in ipairs(sc.levels or {}) do Add({ kind = "level", who = First(b.who), scene = si }) end
        end
        if best then Add({ kind = "treasure", name = best.name, who = best.who }) end
    end
    -- in the run's order (a beat with no moment keeps its place in the list)
    local dur = tonumber(st.duration) or 0
    for _, b in ipairs(beats) do
        if b.t then dur = math.max(dur, b.t) end
    end
    table.sort(beats, function(a, b)
        if a.t and b.t and a.t ~= b.t then return a.t < b.t end
        return a.order < b.order
    end)
    -- the last lord to fall closes the arc: its own, larger mark
    for i = #beats, 1, -1 do
        if beats[i].kind == "boss" then beats[i].last = true break end
    end
    while #beats > Tale.RIBBON_MAX do
        local at, least
        local per = {}
        for _, b in ipairs(beats) do per[b.kind] = (per[b.kind] or 0) + 1 end
        for i, b in ipairs(beats) do
            local k = Tale.RIBBON_KEEP[b.kind] or 0
            if b.hardest then k = k + 1 end
            if b.last or per[b.kind] == 1 then k = math.max(k, Tale.LONE_KEEP) end
            if not least or k <= least then at, least = i, k end
        end
        table.remove(beats, at)
    end
    -- (the ribbon is drawn to the run's true length: Page 2 marks 0m
    -- at one end and this at the other)
    beats.dur = dur > 0 and dur or nil
    for _, b in ipairs(beats) do
        b.order = nil
        b.at = b.t and dur > 0 and math.min(1, b.t / dur) or nil
        b.scene = b.scene or SceneAt(scenes, b.t)
    end
    return beats
end

-- How much each of the party had to say in character, beside the one who
-- said the most: p.quill = 1 to 5 marks, 0 for someone who said nothing,
-- nil when the recording is not kept. A quiet evening never shows five
-- marks for two lines: the most marks grow with how much was said.
Tale.QUILL_FULL = { { 12, 5 }, { 6, 4 }, { 3, 3 }, { 2, 2 }, { 1, 1 } }
function Tale.QuillTally(party, ev)
    if type(party) ~= "table" or not ev then return party end
    local n, top = {}, 0
    for _, e in ipairs(ev) do
        if e.kind == "chat" and e.who then
            local f = First(e.who)
            n[f] = (n[f] or 0) + 1
        end
    end
    for _, p in ipairs(party) do top = math.max(top, n[p.first] or 0) end
    local most = 0
    for _, step in ipairs(Tale.QUILL_FULL) do
        if top >= step[1] then most = step[2] break end
    end
    for _, p in ipairs(party) do
        local k = n[p.first] or 0
        p.quill = k > 0 and math.max(1, math.floor(most * k / top + 0.5)) or 0
    end
    return party
end

-- A thin outing in the open world: no lord of the place, nobody driven
-- back, Page 1 under NOTE_WORDS words, and a road of NOTE_PLACES places
-- at most (when the recording is kept). A dungeon or a raid is never a
-- note, however short.
Tale.NOTE_WORDS, Tale.NOTE_PLACES = 60, 2
local function PageWords(scenes)
    local n = 0
    for _, sc in ipairs(scenes or {}) do
        local text = tostring(sc.text or ""):gsub("|H.-|h", ""):gsub("|h", "")
        n = n + select(2, ns.StripColors(text):gsub("%S+", ""))
        for _, b in ipairs(sc.levels or {}) do n = n + select(2, ns.StripColors(tostring(b.words or "")):gsub("%S+", "")) end
    end
    return n
end
Tale.PageWords = PageWords
function Tale.IsFieldNote(st, scenes, ev)
    if type(st) ~= "table" or st.kind == "dungeon" or st.kind == "raid" then return false end
    if #(type(st.bossKills) == "table" and st.bossKills or {}) > 0 or (tonumber(st.wipes) or 0) > 0 then return false end
    if PageWords(scenes) >= Tale.NOTE_WORDS then return false end
    local places, n = {}, 0
    for _, e in ipairs(ev or {}) do
        if e.kind == "bosskill" then return false end
        if e.kind == "place" and e.place and not places[e.place] then
            places[e.place] = true
            n = n + 1
        end
    end
    return n <= Tale.NOTE_PLACES
end

-- The other small outings of the same day (same calendar day, open
-- world, no lord fallen, under NOTE_DAY_SECS each): their ids, oldest
-- first. Nothing is merged: each stays its own book (a saved book never
-- changes); the pages may show them as one day's sheet.
Tale.NOTE_DAY_SECS = 1200
function Tale.SameDayNotes(st)
    local out = {}
    local day = tostring(st.startDate or ""):match("^(%d+%-%d+%-%d+)")
    if not (day and ns.GetStories) then return out end
    local list = {}
    for _, o in ipairs(ns.GetStories() or {}) do
        if o ~= st and not o.example and not (ns.IsGift and ns.IsGift(o)) and (o.story or "") ~= ""
            and o.kind ~= "dungeon" and o.kind ~= "raid" and tostring(o.startDate or ""):sub(1, #day) == day
            and #(type(o.bossKills) == "table" and o.bossKills or {}) == 0
            and (tonumber(o.duration) or 0) < Tale.NOTE_DAY_SECS then
            list[#list + 1] = o
        end
    end
    table.sort(list, function(a, b) return tostring(a.startDate or "") < tostring(b.startDate or "") end)
    for _, o in ipairs(list) do out[#out + 1] = o.id end
    return out
end
