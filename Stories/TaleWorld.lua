local _, ns = ...

-- =========================================================
-- The short tale's Page 2 for every kind of run (1.1.0, the two-page
-- overhaul). Plain facts in, a few cozy words out, built when the tale
-- is opened and never saved:
--  * Tale.Mode(st): "dungeon", "world" or "raid", the middle block of
--    Page 2 and the shape of the company and the spoils follow it;
--  * Tale.Roads: the middle block of a day out in the world, never blank:
--    the places crossed (waypost stamps), the errands seen through and
--    the close calls;
--  * Tale.Shapers[mode]: a hook a kind of run may plug in to reshape the
--    finished tale (the raid module fills Tale.Shapers.raid; with none, a
--    raid is drawn as a dungeon).
-- In character each is a line in a friend's margin ("Crossed Goldshire",
-- "An errand done for the baker").
-- =========================================================
local Tale = ns.tale
local Count, Cap = Tale.Count, Tale.Cap

Tale.ROADS_MAX = 6
Tale.Shapers = Tale.Shapers or {}

-- "dungeon" | "world" | "raid". Only a raid that carries the raid facts
-- (isRaid) is told as one, the same rule as ns.StoryKindOf: a raid
-- recorded before raids were told of their own (legacyRaid), or started
-- by hand with no raid facts, is still told as a dungeon.
function Tale.Mode(st)
    if type(st) ~= "table" then return "world" end
    if st.kind == "raid" then return (st.isRaid and not st.legacyRaid) and "raid" or "dungeon" end
    if st.kind == "dungeon" then return "dungeon" end
    return "world"
end

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function PlaceName(p)
    p = Trim(p)
    return Trim(p:match("%s%-%s(.+)$") or p)
end
local TIMES = { "once", "twice", "three times", "four times", "five times", "many times" }

-- Returns { { kind = "post" | "errand" | "close", name, sub } } in the
-- order they happened, at most Tale.ROADS_MAX; never empty
function Tale.Roads(st, ev, falls, party)
    local out = {}
    if type(st) ~= "table" then return out end
    local posts, errands, seenP, seenE = {}, {}, {}, {}
    local zone = PlaceName(st.zone or "")
    local function Post(name)
        name = PlaceName(name)
        if name ~= "" and not seenP[name] then seenP[name] = true posts[#posts + 1] = name end
    end
    local wipes = tonumber(st.wipes) or 0
    for _, e in ipairs(ev or {}) do
        if (e.kind == "begin" or e.kind == "place") and e.place then Post(e.place)
        elseif e.kind == "quest" and e.name and not seenE[e.name] then
            seenE[e.name] = true
            errands[#errands + 1] = e.name
        end
    end
    if #posts == 0 then
        for _, p in ipairs(type(st.places) == "table" and st.places or {}) do if type(p) == "string" then Post(p) end end
    end
    -- (the land itself is no waypost when its own places are named)
    if #posts > 1 and zone ~= "" then
        for i = #posts, 1, -1 do
            if posts[i] == zone then table.remove(posts, i) break end
        end
    end
    if #posts == 0 then Post(zone ~= "" and zone or (st.instanceName or "")) end
    for i, name in ipairs(posts) do
        if i > 3 then break end
        out[#out + 1] = { kind = "post", name = name, sub = (i == 1 and #posts > 1) and "Where the road began"
            or (i == #posts and #posts > 1) and "Where it led at last" or "Crossed on the way" }
    end
    local done = #errands
    local total = tonumber(st.questsDone) or 0
    if done == 0 and total > 0 then
        out[#out + 1] = { kind = "errand", name = total == 1 and "An errand done" or "Errands done",
            sub = total == 1 and "Seen through on the way" or (Cap(Count(total)) .. " seen through") }
    else
        for i, name in ipairs(errands) do
            if i > 2 then break end
            out[#out + 1] = { kind = "errand", name = name, sub = "An errand done" }
        end
        if done > 2 then
            out[#out + 1] = { kind = "errand", name = "And " .. Count(done - 2) .. " more", sub = "Seen through as well" }
        end
    end
    local fallen = falls and falls.n or 0
    if fallen > 0 then
        local who = type(falls.who) == "table" and falls.who or {}
        local names = {}
        for k = 1, math.min(2, #who) do names[k] = Tale.First(who[k]) end
        out[#out + 1] = { kind = "close", name = fallen == 1 and "One close call" or (Cap(Count(fallen)) .. " close calls"),
            sub = #names > 0 and ((table.concat(names, " and ")) .. " fell, and the road went on") or "A fall, and the road went on" }
    elseif wipes > 0 then
        out[#out + 1] = { kind = "close", name = "Driven back", sub = "Driven back " .. TIMES[math.min(#TIMES, wipes)] .. ", and went in again" }
    end
    while #out > Tale.ROADS_MAX do table.remove(out) end
    return out
end

-- The company worth a row: on a day out in the world, only when there
-- was company (a solo day hides the block)
function Tale.CompanyShown(mode, party)
    if mode == "world" then return #(party or {}) > 1 end
    return #(party or {}) > 0
end

-- Lets a kind of run reshape the finished tale (never an error to the page)
function Tale.Shape(tale, st, ev)
    local fn = Tale.Shapers[tale.kind]
    if type(fn) ~= "function" then return tale end
    local ok, err = pcall(fn, tale, st, ev)
    if not ok and ns.Debug then ns.Debug("ui", "tale shaper " .. tostring(tale.kind) .. ": " .. tostring(err)) end
    return tale
end

-- ---------------------------------------------------------
-- Page 2's run ledger for a day in the world (1.1.0, the unified
-- two-pager): the vital strip is the time, the places, the falls and the
-- quests; "The pace of it" is a bar for each place, as long as the time
-- spent there (the longest Tale.PLACE_ROWS, in the order they came), beside
-- any lord that fell and any wipe. Plain numbers, Page 2 only; in
-- character a place's bar is the margin's "a long while in the Park".
-- ---------------------------------------------------------
Tale.PLACE_ROWS = 5
-- { { name, t, dur } } in the order first reached; the land itself only
-- when none of its own places were named
function Tale.PlaceStays(st, ev, secs)
    local zone = PlaceName(st.zone or "")
    local list, by, last = {}, {}, nil
    local function Close(t)
        if last then last.dur = last.dur + math.max(0, t - last.at) last = nil end
    end
    for _, e in ipairs(ev or {}) do
        if (e.kind == "begin" or e.kind == "place") and e.place and tonumber(e.t) then
            local name = PlaceName(e.place)
            if name ~= "" then
                Close(e.t)
                local p = by[name]
                if not p then p = { name = name, t = tonumber(e.t), dur = 0 } by[name] = p list[#list + 1] = p end
                p.at = tonumber(e.t)
                last = p
            end
        elseif last and e.kind == "death" and e.who then
            last.falls = (last.falls or 0) + 1
        elseif last and e.kind == "level" and e.who and tonumber(e.t) then
            last.levels = last.levels or {}
            last.levels[#last.levels + 1] = { t = tonumber(e.t), who = Tale.First(e.who), n = tonumber(e.n) }
        end
    end
    Close(tonumber(secs) or 0)
    if #list > 1 and zone ~= "" and by[zone] then
        for i, p in ipairs(list) do if p.name == zone then table.remove(list, i) break end end
    end
    return list
end
Tale.LedgerShapers = Tale.LedgerShapers or {}
Tale.LedgerShapers.world = function(L, c)
    local st, ev = c.st, c.ev
    local secs = tonumber(L.pace and L.pace.secs) or 0
    if secs <= 0 then secs = tonumber(st.duration) or 0 end
    local stays = Tale.PlaceStays(st, ev, secs)
    -- the vital strip: the time, the places, the falls (0 when clean), the quests
    local v = {}
    for _, d in ipairs(L.vitals or {}) do if d.key == "time" then v[#v + 1] = d end end
    if #stays > 0 then
        local names = {}
        for i, p in ipairs(stays) do if i <= 8 then names[#names + 1] = p.name end end
        v[#v + 1] = { key = "places", text = #stays .. (#stays == 1 and " Place" or " Places"), title = "Places", lines = names }
    end
    for _, d in ipairs(L.vitals or {}) do if d.key == "bosses" or d.key == "wipes" then v[#v + 1] = d end end
    local falls = c.tally and c.tally.falls or 0
    v[#v + 1] = { key = "falls", text = falls .. (falls == 1 and " Fall" or " Falls") }
    local q = tonumber(st.questsDone) or 0
    if q > 0 then v[#v + 1] = { key = "quests", text = q .. (q == 1 and " Quest" or " Quests") } end
    for _, d in ipairs(L.vitals or {}) do if d.key == "levels" and #v < 5 then v[#v + 1] = d end end
    while #v > 5 do table.remove(v) end
    L.vitals = v
    -- the pace: the longest stays, in the order they came, then the lords and wipes
    local pace = L.pace or { bars = {}, wipes = {}, levels = {} }
    pace.secs = math.max(tonumber(pace.secs) or 0, secs)
    local keep = {}
    for _, p in ipairs(stays) do if p.dur > 0 then keep[#keep + 1] = p end end
    table.sort(keep, function(a, b) return a.dur > b.dur end)
    while #keep > Tale.PLACE_ROWS do table.remove(keep) end
    table.sort(keep, function(a, b) return a.t < b.t end)
    local bars = {}
    for _, p in ipairs(keep) do
        local b = { kind = "place", name = p.name, short = Tale.ShortName(p.name), dur = p.dur, t = p.t,
            title = p.name, lines = { Tale.Span(p.dur) .. " here", "|cff6b5236" .. Tale.Into(p.t) .. "|r" },
            scene = Tale.LedgerSceneAt(c.scenes, c.ribbon, p.t), falls = p.falls or 0 }
        -- (a step in growing stands on the place it came in)
        for _, l in ipairs(p.levels or {}) do
            local lv = { t = l.t, who = l.who, n = l.n, kind = "level", scene = Tale.LedgerSceneAt(c.scenes, c.ribbon, l.t, "level"),
                title = l.who .. (l.n and (", level " .. l.n) or " grew"), lines = { Tale.Into(l.t) } }
            b.levels = b.levels or {}
            b.levels[#b.levels + 1] = lv
            pace.levels = pace.levels or {}
            pace.levels[#pace.levels + 1] = lv
        end
        bars[#bars + 1] = b
    end
    for _, b in ipairs(pace.bars or {}) do bars[#bars + 1] = b end
    pace.bars = bars
    L.pace = pace
end
