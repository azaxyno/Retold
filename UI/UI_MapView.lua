local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The way map, what is drawn (0.8.1, the living map). No frames here:
-- Mp.BuildWay(adv, story) turns a run into tabs (one per dungeon floor
-- or zone the way crossed, in the order first reached), each with
--   strokes  the quill's line: { style = "ink" | "flight", pts = { { x, y, t, w } } }
--   seals    the places, numbered in order (way.seals holds them all)
--   medals   the bosses, at their spots
--   marks    the small marks (a fall, loot, a spoken line, a rest, ...)
--   notes    at most two moments written out on the map
-- x and y are shares of the drawing (0..1), t seconds into the run, w
-- how heavy the pen is there.
--
--  * Outdoors the way is the recorded pieces (roads, stops, flights),
--    joined unless the pen lifted.
--  * Inside a dungeon the game hides positions: the line goes from the
--    door to each boss in the order fought, along the floor's walking
--    lines; places, falls and loot sit on it by their time.
--  * A run with nothing to place is a sketch: its places in order on
--    plain paper.
-- way.samples is every point of every stroke in time order: Mp.PosAt(T)
-- says where the quill is at any moment, on which tab.
-- =========================================================
local Mp = UI.wayMap or {}
UI.wayMap = Mp

local W, R, A = ns.way, ns.narrator, ns.wayAtlas
local floor, sqrt, min, max, abs = math.floor, math.sqrt, math.min, math.max, math.abs

Mp.MAX_PIECES = 1500    -- line pieces drawn on one tab, at most
Mp.MAX_SEALS = 30       -- places sealed on one way
Mp.CAMP_SEC = 300       -- a stay this long gets a campfire on the map
Mp.MAX_SAID = 6         -- spoken lines marked on one way
Mp.NOTES_PER_TAB = 2    -- moments written out on one tab

-- A small mark: its tile on the kit's sheet, its size and what it is called
Mp.MARKS = {
    death = { "drop", 18, "Fell" },
    loot = { "chest", 20, "Loot" },
    left = { "chest", 16, "Left behind" },
    chat = { "words", 22, "Said" },
    level = { "star", 18, "Level up" },
    note = { "leaf", 20, "A thought" },
    highlight = { "leaf", 20, "A moment" },
    quest = { "pencil", 12, "Quest done" },
    wipe = { "splash", 22, "Wipe" },
    rest = { "campfire", 20, "A rest" },
    bird = { "bird", 18, "A flight" },
    stairs = { "stairs", 20, "The way goes on" },
    door = { "door", 20, "The way in" },
    -- (0.8.2: these have a chess piece only; without the pieces they are
    -- not marked)
    rez = { false, 20, "Brought back" },
    saved = { false, 20, "Saved" },
    party = { false, 20, "Joins the party" },
}

-- =========================================================
-- Reading the run: events with their second of the run
-- =========================================================
local function Clock(line)
    local h, m, s = tostring(line):match("^%[(%d+):(%d+):(%d+)%]")
    if not h then return nil end
    return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)
end

local KEEP = { bosskill = true, wipe = true, engage = true, reset = true, death = true, left = true, quest = true,
    level = true, note = true, highlight = true, rez = true, saved = true, party = true }

-- 0.8.2: words the map may quote: in character, and written the way a
-- roleplayer writes (a capital somewhere, never a lowercase "i" on its
-- own: "sorry i still need to do the quest" is chat, not a line)
function Mp.Quotable(text)
    if type(text) ~= "string" or not R.InCharacter(text) then return false end
    if not text:find("%u") then return false end
    local low = " " .. text .. " "
    if low:find("[%s%p]i[%s%p']") then return false end
    -- (0.8.3 test: a quest or item link said in chat is not something
    -- someone said: what is left without the [links] must be real words)
    local rest = text:gsub("|H.-|h", ""):gsub("|h", ""):gsub("%[.-%]", "")
    if select(2, rest:gsub("%a%a+", "")) < 3 then return false end
    return true
end

-- the run's events, and who finished its bosses and named foes, by time
-- ({ t, foe, who = { names }, sure }: Features/Fights/LastBlow.lua)
function Mp.Events(adv)
    local out, base, lastPlace = {}, nil, nil
    local finished = {}
    -- (the lines carry the time of day only: each time the clock falls
    -- back by half a day or more, a midnight has passed)
    local days, lastT = 0, 0
    for _, line in ipairs(type(adv.fullTimeline) == "table" and adv.fullTimeline or {}) do
        local c = Clock(line)
        if c then
            base = base or c
            local t = c - base + days
            if t < lastT - 43200 then days = days + 86400 t = t + 86400 end
            lastT = max(lastT, t)
            local who, sure = ns.FinishersOf and ns.FinishersOf(line)
            local foe = who and ns.FinishedFoeOf(line)
            if foe then finished[#finished + 1] = { t = t, foe = foe, who = who, sure = sure } end
            local ok, e = pcall(R.Parse, line)
            if ok and e then
                e.t = t
                e.line = ns.StripColors(tostring(line)):gsub("^%[%d+:%d+:%d+%]%s*", "")
                if e.kind == "begin" or e.kind == "place" then
                    if e.place and e.place ~= lastPlace then
                        e.stop = true
                        lastPlace = e.place
                        out[#out + 1] = e
                    end
                elseif e.kind == "loot" then
                    if e.rarity == "epic" or e.rarity == "legendary" or e.rarity == "rare" or e.worn then out[#out + 1] = e end
                elseif e.kind == "chat" then
                    if Mp.Quotable(e.text) then out[#out + 1] = e end
                elseif KEEP[e.kind] then
                    out[#out + 1] = e
                end
            end
        end
    end
    return out, finished
end

-- Who finished a foe, in words for a reader (wording B): "Thal and Mira
-- brought it down", or a sure blow "Mira struck the last blow". 1.0 (A23):
-- your own blow is told by your name too, so a shared map reads the same
-- to a friend
function Mp.FinishWords(fz)
    local names = {}
    for i, n in ipairs(fz.who) do names[i] = n:match("^(%S+)") or n end
    if fz.sure then return names[1] .. " struck the last blow" end
    local text = #names == 1 and names[1] or (table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names])
    return (text:gsub("^%l", string.upper)) .. " brought it down"
end

function Mp.Stamp(t)
    t = floor(tonumber(t) or 0)
    local h, m = floor(t / 3600), floor(t % 3600 / 60)
    return h > 0 and string.format("%dh %02dm", h, m) or string.format("%dm %02ds", m, t % 60)
end
local Stamp = Mp.Stamp

-- =========================================================
-- Lines: length, a point along one, a smoother one
-- =========================================================
local function Dist(a, b)
    local dx, dy = a.x - b.x, (a.y - b.y) * 0.667
    return sqrt(dx * dx + dy * dy)
end

local function Smooth(pts)
    if #pts < 3 then return pts end
    local out = { pts[1] }
    for i = 1, #pts - 1 do
        local a, b = pts[i], pts[i + 1]
        out[#out + 1] = { x = a.x * 0.75 + b.x * 0.25, y = a.y * 0.75 + b.y * 0.25 }
        out[#out + 1] = { x = a.x * 0.25 + b.x * 0.75, y = a.y * 0.25 + b.y * 0.75 }
    end
    out[#out + 1] = pts[#pts]
    return out
end

-- Gives each point its time, by the share of the line walked: t0 at the
-- first, t1 at the last
local function Timed(pts, t0, t1)
    local total, len = 0, { 0 }
    for i = 2, #pts do
        total = total + Dist(pts[i - 1], pts[i])
        len[i] = total
    end
    for i, p in ipairs(pts) do
        p.t = t0 + (t1 - t0) * (total > 0 and len[i] / total or (i - 1) / max(1, #pts - 1))
    end
    return pts
end

-- A gentle bow between two points (a flight, a leg with no walking lines)
local function Bow(a, b, lift, n)
    local mx, my = (a.x + b.x) / 2, (a.y + b.y) / 2
    local dx, dy = b.x - a.x, b.y - a.y
    local cx, cy = mx + dy * lift, my - abs(dx) * lift - abs(dy) * lift * 0.3
    local out = {}
    for k = 0, n do
        local u = k / n
        out[#out + 1] = { x = (1 - u) * (1 - u) * a.x + 2 * (1 - u) * u * cx + u * u * b.x,
            y = (1 - u) * (1 - u) * a.y + 2 * (1 - u) * u * cy + u * u * b.y }
    end
    return out
end

-- =========================================================
-- A dungeon floor's walking lines as a graph, and the way along them
-- =========================================================
local function Graph(fl)
    if fl.rpcGraph ~= nil then return fl.rpcGraph or nil end
    local points, links = A.Walk(fl)
    if #points < 2 or #links == 0 then fl.rpcGraph = false return nil end
    local g = { pts = {}, adj = {} }
    for i, p in ipairs(points) do g.pts[i] = { x = p[1] / 1000, y = p[2] / 1000 } g.adj[i] = {} end
    for _, l in ipairs(links) do
        local a, b = l[1], l[2]
        if g.pts[a] and g.pts[b] then
            local d = Dist(g.pts[a], g.pts[b])
            table.insert(g.adj[a], { b, d })
            table.insert(g.adj[b], { a, d })
        end
    end
    fl.rpcGraph = g
    return g
end

local function Nearest(g, p)
    local best, bd = nil, math.huge
    for i, q in ipairs(g.pts) do
        local d = Dist(p, q)
        if d < bd then best, bd = i, d end
    end
    return best
end

-- The shortest way from one point of the graph to another: a list of
-- point numbers, or nil when no line joins them
local function Shortest(g, from, to)
    local dist, prev, done = { [from] = 0 }, {}, {}
    while true do
        local u, ud = nil, math.huge
        for i, d in pairs(dist) do
            if not done[i] and d < ud then u, ud = i, d end
        end
        if not u then return nil end
        if u == to then break end
        done[u] = true
        for _, e in ipairs(g.adj[u]) do
            local nd = ud + e[2]
            if not done[e[1]] and nd < (dist[e[1]] or math.huge) then dist[e[1]], prev[e[1]] = nd, u end
        end
    end
    local path, at = {}, to
    while at do
        table.insert(path, 1, at)
        at = prev[at]
    end
    return path
end

-- The line from a to b on a floor: along its walking lines when they join
-- the two, else a gentle bow
function Mp.Route(fl, a, b)
    local g = fl and Graph(fl)
    if g then
        local path = Shortest(g, Nearest(g, a), Nearest(g, b))
        if path then
            local pts = { { x = a.x, y = a.y } }
            for _, i in ipairs(path) do pts[#pts + 1] = { x = g.pts[i].x, y = g.pts[i].y } end
            pts[#pts + 1] = { x = b.x, y = b.y }
            return Smooth(Smooth(pts)), true
        end
    end
    return Bow(a, b, 0.12, 10), false
end

-- Where a floor is entered: its door, else the end of its walking lines
-- that lies farthest from where the way is going
local function WayIn(fl, toward)
    local door = A.Points(fl.doors)[1]
    if door then return { x = door[1] / 1000, y = door[2] / 1000 }, true end
    local g = Graph(fl)
    if not g then return nil end
    local best, bd
    for i, links in ipairs(g.adj) do
        if #links == 1 then
            local d = Dist(g.pts[i], toward)
            if not bd or d > bd then best, bd = i, d end
        end
    end
    return best and { x = g.pts[best].x, y = g.pts[best].y } or nil
end

-- =========================================================
-- The bosses of a run, in the order first fought
-- =========================================================
local function Bosses(pieces, events)
    local list, by = {}, {}
    local function Node(name, id, t)
        local key = (id and id > 0) and id or tostring(name):lower()
        local b = by[key] or by[tostring(name):lower()]
        if not b then
            b = { name = name, id = id, t = t, t1 = t, wipes = 0, pulls = {} }
            list[#list + 1] = b
        end
        by[key], by[tostring(name):lower()] = b, b
        return b
    end
    for _, p in ipairs(pieces) do
        if p.k == "pull" and (p.name or "") ~= "" then
            local b = Node(p.name, p.id, p.t)
            b.t1 = max(b.t1, p.t1 or p.t)
            b.pulls[#b.pulls + 1] = { t = p.t, t1 = p.t1 or p.t, wiped = p.result == "w" or nil }
            if p.result == "k" then b.killed = true b.tk = p.t1 elseif p.result == "w" then b.wipes = b.wipes + 1 b.tw = b.tw or p.t1 end
        end
    end
    local fromWay = #list > 0
    for _, e in ipairs(events) do
        if (e.kind == "engage" or e.kind == "bosskill" or e.kind == "reset" or e.kind == "wipe") and (e.foe or "") ~= "" then
            local b = by[e.foe:lower()]
            -- (a run with recorded pulls takes only the words of these lines)
            if not b and not fromWay then b = Node(e.foe, nil, e.t) end
            if b then
                b.lines = b.lines or {}
                b.lines[#b.lines + 1] = e.line
                if not fromWay then
                    b.t1 = max(b.t1, e.t)
                    if e.kind == "bosskill" then b.killed = true b.tk = e.t
                    elseif e.kind == "wipe" then b.wipes = b.wipes + 1 b.tw = b.tw or e.t end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.t < b.t end)
    return list
end

-- The emblem of the chapter that tells of a name (the story's own
-- [emblem:key] lines), or nil
local function ChapterEmblem(story, name)
    local text = type(story) == "table" and type(story.story) == "string" and story.story or nil
    if not text or not name or name == "" then return nil end
    local want, cur = name:lower(), nil
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        local key = line:find("mblem:", 1, true) and ns.EmblemLine(line)
        if key then cur = key
        elseif cur and ns.StripColors(line):lower():find(want, 1, true) then return cur end
    end
    return nil
end

-- =========================================================
-- Building
-- =========================================================
local function NewTab(way, key, def)
    local t = way.byKey[key]
    if t then return t end
    t = def
    t.key, t.strokes, t.seals, t.medals, t.marks, t.notes = key, {}, {}, {}, {}, {}
    way.byKey[key] = t
    way.tabs[#way.tabs + 1] = t
    return t
end

local function ZoneTab(way, map)
    local z = A.zones[map]
    if not z and ns.Unknown then ns.Unknown("zone map", (W.MapName(map) or "?") .. " (" .. tostring(map) .. ")") end
    return NewTab(way, "z" .. tostring(map), z and { kind = "zone", map = map, name = z.name, zone = z }
        or { kind = "plain", map = map, name = W.MapName(map) or "The road" })
end

local function AddStroke(tab, pts, style)
    if #pts < 2 then return nil end
    local s = { pts = pts, style = style or "ink", tab = tab }
    tab.strokes[#tab.strokes + 1] = s
    return s
end

-- The outdoor way: the recorded pieces, joined unless the pen lifted
local function Outdoors(way, pieces)
    local cur, curTab
    local function End()
        if cur and curTab then AddStroke(curTab, (Mp.Calm and Mp.BookView and Mp.BookView()) and Mp.Calm(cur) or cur) end
        cur, curTab = nil, nil
    end
    local function Put(map, x, y, t, hold)
        local tab = ZoneTab(way, map)
        if tab ~= curTab then End() curTab, cur = tab, {} end
        cur[#cur + 1] = { x = x, y = y, t = t, hold = hold }
        way.outT[#way.outT + 1] = t
    end
    for _, p in ipairs(pieces) do
        if p.k == "road" then
            for _, q in ipairs(p.pts) do Put(p.map, q.x, q.y, q.t) end
        elseif p.k == "stop" then
            Put(p.map, p.x, p.y, p.t)
            Put(p.map, p.x, p.y, p.t1, true)
            way.stops[#way.stops + 1] = p
        elseif p.k == "point" then
            local last = cur and cur[#cur]
            -- (a first build's bare points: a leap across the map was a flight or a port)
            if last and curTab and curTab.map == p.map and abs(last.x - p.x) + abs(last.y - p.y) > 0.1 then End() end
            Put(p.map, p.x, p.y, p.t)
        elseif p.k == "flight" then
            End()
            way.outT[#way.outT + 1] = p.t1
            local tm = (p.t + p.t1) / 2
            if p.map == p.map1 then
                local tab = ZoneTab(way, p.map)
                local arc = Timed(Bow({ x = p.x, y = p.y }, { x = p.x1, y = p.y1 }, 0.18, 14), p.t, p.t1)
                AddStroke(tab, arc, "flight")
                tab.marks[#tab.marks + 1] = { kind = "bird", x = arc[8].x, y = arc[8].y, t = tm, tip = "A flight" }
            else
                if p.ax then
                    local tab = ZoneTab(way, p.map)
                    local arc = Timed(Bow({ x = p.x, y = p.y }, { x = p.ax, y = p.ay }, 0.18, 14), p.t, tm)
                    AddStroke(tab, arc, "flight")
                    tab.marks[#tab.marks + 1] = { kind = "bird", x = arc[8].x, y = arc[8].y, t = (p.t + tm) / 2, tip = "A flight" }
                end
                if p.bx then
                    local tab = ZoneTab(way, p.map1)
                    AddStroke(tab, Timed(Bow({ x = p.bx, y = p.by }, { x = p.x1, y = p.y1 }, 0.18, 14), tm, p.t1), "flight")
                end
            end
        elseif p.k == "gap" then
            End()
            if p.why == "inside" and not way.tin then way.tin = p.t end
        end
    end
    End()
    table.sort(way.outT)
end

-- When the way last came in before a moment: a leg indoors starts after the
-- last step outdoors, so the two never share a minute (a road that walks
-- into a dungeon and out by the same door has no line that says when)
local function CameIn(way, t0, t1)
    for _, t in ipairs(way.outT) do
        if t >= t1 then break end
        if t > t0 then t0 = t end
    end
    return t0
end

-- 1.0: a dungeon whose bosses nobody has placed: they are laid out along
-- the first floor's longest walk from its door, in the order fought (a
-- fair picture of "deeper in", never a claimed spot)
local function LayOut(d, bosses)
    local fl = d.floors[1]
    local g = fl and Graph(fl)
    if not g or #bosses == 0 then return false end
    local door = WayIn(fl, { x = 0.5, y = 0.5 })
    local from = door and Nearest(g, door) or 1
    -- the walk's end farthest from the door
    local far, fd = nil, -1
    for i in ipairs(g.pts) do
        local path = (#g.adj[i] == 1) and Shortest(g, from, i) or nil
        if path then
            local len = 0
            for k = 2, #path do len = len + Dist(g.pts[path[k - 1]], g.pts[path[k]]) end
            if len > fd then far, fd = path, len end
        end
    end
    if not far or fd <= 0 then return false end
    local n = #bosses
    for i, b in ipairs(bosses) do
        local want, walked = fd * (i / n) * 0.92 + fd * 0.06, 0
        for k = 2, #far do
            local a, c = g.pts[far[k - 1]], g.pts[far[k]]
            local d1 = Dist(a, c)
            if walked + d1 >= want or k == #far then
                local u = d1 > 0 and min(1, (want - walked) / d1) or 0
                b.floor, b.x, b.y, b.laid = 1, a.x + (c.x - a.x) * u, a.y + (c.y - a.y) * u, true
                break
            end
            walked = walked + d1
        end
    end
    return true
end

-- A ghost's walk back (1.0): a thin broken line, cut into short dashes
local DASH = 0.014
local function Dashed(pts)
    local out = { { x = pts[1].x, y = pts[1].y, t = pts[1].t } }
    for i = 2, #pts do
        local a, b = pts[i - 1], pts[i]
        local d = Dist(a, b)
        local n = max(1, floor(d / DASH + 0.5))
        for k = 1, n do
            local u = k / n
            out[#out + 1] = { x = a.x + (b.x - a.x) * u, y = a.y + (b.y - a.y) * u, t = a.t + (b.t - a.t) * u }
        end
    end
    for i = 2, #out, 2 do out[i].gap = true end
    return out
end

-- The way inside a dungeon (1.0, "the honest route by stations"): from
-- the door, each boss in the order fought, a place the party walked back
-- to, and after each wipe a ghost's dashed walk back to the door. What
-- the game hides is never invented: a place is only gone back to once the
-- way has learned where it is (the door for the first place, the boss
-- fought there for the rest).
local function Inside(way, adv, pieces, bosses, events)
    local d = A.Dungeon(tonumber(adv.instanceID), adv.instanceName or adv.zone)
    way.dungeon = d
    if not (d and #d.floors > 0) then
        -- 0.8.2: a dungeon the atlas has no drawing of: the places in order on plain paper
        if ns.Unknown and adv.kind ~= "world" then ns.Unknown("dungeon map", tostring(adv.instanceName or adv.zone or "?") .. " (" .. tostring(adv.instanceID or "?") .. ")") end
        return false
    end
    local placed = {}
    for _, b in ipairs(bosses) do
        local f, x, y = A.BossSpot(d, b.id, b.name)
        if f and d.floors[f] then
            b.floor, b.x, b.y = f, x / 1000, y / 1000
            placed[#placed + 1] = b
        elseif ns.Unknown then
            ns.Unknown("boss spot", tostring(b.name or "?") .. " in " .. tostring(d.name or "?"))
        end
    end
    if #placed == 0 and LayOut(d, bosses) then
        for _, b in ipairs(bosses) do placed[#placed + 1] = b end
        way.laidOut = true
    end
    if #placed == 0 then return false end
    local function FloorTab(i)
        local fl = d.floors[i]
        return NewTab(way, "f" .. i, { kind = "floor", name = fl.name or d.name, fl = fl, title = d.name, order = i })
    end
    -- (a stair mark once per spot: walking back and forth adds no more)
    local function Stair(tab, x, y, t, tip, dx, dy)
        for _, m in ipairs(tab.marks) do
            if m.kind == "stairs" and abs(m.x - x) < 0.02 and abs(m.y - y) < 0.02 then return end
        end
        tab.marks[#tab.marks + 1] = { kind = "stairs", x = x, y = y, t = t, tip = tip, dx = dx, dy = dy }
    end
    local tin = CameIn(way, way.tin or 0, placed[1].t)
    -- the door: on the first floor that has one, else where the first boss's floor is entered
    local door
    for i, fl in ipairs(d.floors) do
        local p = A.Points(fl.doors)[1]
        if p then door = { floor = i, x = p[1] / 1000, y = p[2] / 1000 } break end
    end
    if not door then
        local p = WayIn(d.floors[placed[1].floor], placed[1])
        door = p and { floor = placed[1].floor, x = p.x, y = p.y } or nil
    end
    local at = door and { floor = door.floor, x = door.x, y = door.y, t = tin } or nil
    if door then
        local tab = FloorTab(door.floor)
        tab.marks[#tab.marks + 1] = { kind = "door", x = door.x, y = door.y, t = tin, tip = "Where you came in", dy = 14 }
    end

    -- the stations, in time order
    local st = {}
    for _, b in ipairs(placed) do
        for _, p in ipairs((b.pulls and #b.pulls > 0) and b.pulls or { { t = b.t, t1 = b.t1 } }) do
            st[#st + 1] = { kind = "boss", t = p.t, t1 = max(p.t, p.t1 or p.t), floor = b.floor, x = b.x, y = b.y, b = b }
        end
    end
    local wipeAt = {}
    for _, e in ipairs(events) do
        if e.t >= tin and e.kind == "wipe" then wipeAt[#wipeAt + 1] = e.t end
    end
    -- (a pull that ended in a wipe with no wipe line of its own still sends the ghost back)
    for _, b in ipairs(placed) do
        for _, p in ipairs(b.pulls or {}) do
            local t = p.t1 or p.t
            local seen = false
            for _, w in ipairs(wipeAt) do if abs(w - t) <= 30 then seen = true break end end
            if p.wiped and not seen and t >= tin then st[#st + 1] = { kind = "wipe", t = t, t1 = t } end
        end
    end
    for _, e in ipairs(events) do
        if e.t >= tin and e.kind == "wipe" then st[#st + 1] = { kind = "wipe", t = e.t, t1 = e.t }
        elseif e.t >= tin and e.stop and e.place then st[#st + 1] = { kind = "place", t = e.t, t1 = e.t, place = e.place:lower() } end
    end
    table.sort(st, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return (a.kind == "boss" and 0 or a.kind == "place" and 1 or 2) < (b.kind == "boss" and 0 or b.kind == "place" and 1 or 2)
    end)

    -- the way from where the quill is to a spot, over [t0, t1]
    local function Go(to, t0, t1, style)
        if not at then
            at = { floor = to.floor, x = to.x, y = to.y, t = t1 }
            return
        end
        t0 = CameIn(way, t0, t1)
        t1 = max(t1, t0)
        local tab = FloorTab(to.floor)
        if at.floor ~= to.floor then
            -- the way goes on on another floor: a stair mark where it leaves
            -- and where it comes in
            local from = FloorTab(at.floor)
            Stair(from, at.x, at.y, t0, "On to " .. (tab.name or "the next floor"), 16, -12)
            local p = WayIn(d.floors[to.floor], to)
            if not p then at = { floor = to.floor, x = to.x, y = to.y, t = t1 } return end
            Stair(tab, p.x, p.y, t0, "From " .. (from.name or "the floor before"), -14, -12)
            at = { floor = to.floor, x = p.x, y = p.y, t = t0 }
        end
        if abs(at.x - to.x) + abs(at.y - to.y) > 0.004 then
            local pts = Timed(Mp.Route(d.floors[to.floor], at, to), t0, t1)
            if style == "ghost" then
                local s = AddStroke(tab, Dashed(pts), "ghost")
                if s then s.ghost = true end
            else
                AddStroke(tab, pts)
            end
        end
        at = { floor = to.floor, x = to.x, y = to.y, t = t1 }
    end

    local known, cur = {}, nil
    for i, s in ipairs(st) do
        if s.kind == "place" then
            local spot = known[s.place]
            -- (gone back to a place the way already knows: walk there)
            if spot and at and (spot.floor ~= at.floor or abs(spot.x - at.x) + abs(spot.y - at.y) > 0.02) then
                Go(spot, at.t, s.t)
            elseif not spot and not cur and at then
                known[s.place] = { floor = at.floor, x = at.x, y = at.y }
            end
            cur = s.place
        elseif s.kind == "boss" then
            if cur and not known[cur] then known[cur] = { floor = s.floor, x = s.x, y = s.y } end
            Go(s, at and at.t or tin, s.t)
            -- the quill rests at the boss while the fight lasts
            local tab = FloorTab(s.floor)
            AddStroke(tab, { { x = s.x, y = s.y, t = s.t }, { x = s.x, y = s.y, t = s.t1, hold = true } })
            at.t = max(at.t, s.t1)
        elseif s.kind == "wipe" and door and at then
            -- a ghost walks back to the door: a short while, at most half
            -- the time to what comes next
            local nxt = st[i + 1]
            local gap = nxt and (nxt.t - s.t) or 240
            local back = max(1, min(120, gap * 0.4))
            Go({ floor = door.floor, x = door.x, y = door.y }, max(at.t, s.t), max(at.t, s.t) + back, "ghost")
            cur = nil
        end
    end
    return true
end

-- A way with nothing to place: its places in order on plain paper
local function Sketch(way, adv, events, from)
    local stops = {}
    for _, e in ipairs(events) do if e.stop and e.t >= from then stops[#stops + 1] = e end end
    if #stops == 0 then return end
    local d = way.dungeon
    local tab = NewTab(way, "sketch", { kind = "sketch", name = (d and d.name) or adv.instanceName or adv.zone or "By places" })
    local n = #stops
    local cols = min(n, 5)
    local rows = math.ceil(n / cols)
    local seed = 7
    local function Jit()
        seed = (seed * 1103515245 + 12345) % 2147483648
        return (seed % 1000) / 1000 - 0.5
    end
    local spots = {}
    for i, e in ipairs(stops) do
        local r, c = floor((i - 1) / cols), (i - 1) % cols
        if r % 2 == 1 then c = cols - 1 - c end
        spots[i] = { x = 0.14 + (cols == 1 and 0.36 or (c / (cols - 1)) * 0.72) + Jit() * 0.05,
            y = (rows == 1 and 0.52 or (0.26 + r / (rows - 1) * 0.52)) + Jit() * 0.08, t = e.t }
    end
    if n == 1 then
        AddStroke(tab, { { x = spots[1].x, y = spots[1].y, t = spots[1].t }, { x = spots[1].x, y = spots[1].y, t = max(way.dur, spots[1].t + 1), hold = true } })
        return
    end
    for i = 2, n do
        local a, b = spots[i - 1], spots[i]
        AddStroke(tab, Timed(Bow(a, b, 0.10 + Jit() * 0.08, 10), a.t, b.t))
    end
end

-- Where the quill is at a moment: tab, x, y, and whether the way has a
-- point within five minutes of it
function Mp.PosAt(way, T)
    local s = way and way.samples
    if not s or #s == 0 then return nil end
    local lo, hi = 1, #s
    if T <= s[1].t then return s[1].tab, s[1].x, s[1].y, s[1].t - T <= 300 end
    while lo < hi do
        local mid = floor((lo + hi + 1) / 2)
        if s[mid].t <= T then lo = mid else hi = mid - 1 end
    end
    local a, b = s[lo], s[lo + 1]
    if b and b.stroke == a.stroke and b.t > a.t then
        local u = (T - a.t) / (b.t - a.t)
        return a.tab, a.x + (b.x - a.x) * u, a.y + (b.y - a.y) * u, true
    end
    return a.tab, a.x, a.y, (T - a.t) <= 300 or (b ~= nil and b.t - T <= 300)
end

-- Pins on one spot fan out a little (px), the first keeps its place
local function Fan(tab)
    local spot = {}
    local function Do(list, r0)
        for _, m in ipairs(list) do
            local key = floor(m.x * 60) .. ":" .. floor(m.y * 40)
            local k = spot[key] or 0
            spot[key] = k + 1
            if k > 0 and not m.dx then
                local ang = -math.pi / 2 + (k - 1) * 0.9
                local rad = r0 + floor((k - 1) / 7) * 12
                m.dx, m.dy = math.cos(ang) * rad, math.sin(ang) * rad
            end
            m.dx, m.dy = m.dx or 0, m.dy or 0
        end
    end
    Do(tab.medals, 28)
    Do(tab.seals, 20)
    Do(tab.marks, 20)
end

local RARITY = { legendary = 10, epic = 9, rare = 6 }

local function Bare(name)
    return (tostring(name or ""):gsub("^%[", ""):gsub("%]$", ""))
end
local function First(name)
    return tostring(name or ""):match("^(%S+)") or ""
end

-- (0.8.3 test, the author: a marked moment read "yours 21:39:29" on the
-- map. It is named for a reader: why it matters and its words; never
-- that someone marked it, the author 5 Dec: that breaks the spell)
local MOMENT_WHY = { boss = "A boss fight", fall = "A close call", wipe = "The party fell",
    level = "A new level", epic = "A rare find", laugh = "A laugh" }
local function MomentTip(e)
    local head = e.own and "A moment to remember" or (MOMENT_WHY[e.why or ""] or "A moment worth telling")
    local lines = { Stamp(e.t) .. " into the run" }
    if e.note and e.note ~= "" then lines[#lines + 1] = "\"" .. e.note .. "\"" end
    return head, lines
end

local function MarkTip(e)
    if e.kind == "highlight" and e.from then return MomentTip(e) end
    local look = Mp.MARKS[e.kind]
    local head = look and look[3] or "Moment"
    local name = Bare(e.item or e.name or e.who or e.text or "")
    if e.kind == "chat" then name = First(e.who) end
    if e.kind == "wipe" then name = e.foe or e.pack or "" end
    if e.kind == "party" and e.joined == false then head = "Leaves the party" end
    if e.kind == "rez" then name = Bare(e.target or e.who or "") end
    return head .. (name ~= "" and (": " .. name) or ""), { Stamp(e.t) .. " into the run", tostring(e.line or "") }
end

function Mp.BuildWay(adv, story)
    local way = { tabs = {}, byKey = {}, stops = {}, seals = {}, samples = {}, outT = {}, adv = adv, story = story }
    if type(adv) ~= "table" then way.dur = 0 way.events = {} return way end
    local events, finished = Mp.Events(adv)
    way.finished = finished
    local pieces = W.Segments(adv)
    way.events = events
    local dur = tonumber(ns.GetRunDuration(adv)) or 0
    for _, e in ipairs(events) do dur = max(dur, e.t) end
    for _, p in ipairs(pieces) do dur = max(dur, p.t1 or p.t or 0) end
    way.dur = dur

    Outdoors(way, pieces)
    local bosses = Bosses(pieces, events)
    local inside = false
    if adv.kind ~= "world" or #bosses > 0 or way.tin then inside = Inside(way, adv, pieces, bosses, events) end
    -- zone tabs the way only touched are left out when there is more to show
    if #way.tabs > 1 then
        for i = #way.tabs, 1, -1 do
            local tab, n = way.tabs[i], 0
            for _, s in ipairs(tab.strokes) do n = n + #s.pts end
            if tab.kind ~= "floor" and n < 3 then
                table.remove(way.tabs, i)
                way.byKey[tab.key] = nil
            end
        end
    end
    local hasWay = false
    for _, tab in ipairs(way.tabs) do if #tab.strokes > 0 then hasWay = true end end
    if not hasWay or (adv.kind ~= "world" and not inside) then Sketch(way, adv, events, way.tin or 0) end

    -- every point in time order, and each tab in the order first reached
    for _, tab in ipairs(way.tabs) do
        local n = 0
        for _, s in ipairs(tab.strokes) do n = n + #s.pts end
        local every = math.ceil(n / Mp.MAX_PIECES)
        for si, s in ipairs(tab.strokes) do
            if every > 1 and #s.pts > 3 then
                local thin = {}
                for i, p in ipairs(s.pts) do
                    if i == 1 or i == #s.pts or p.hold or i % every == 0 then thin[#thin + 1] = p end
                end
                s.pts = thin
            end
            s.id = tab.key .. ":" .. si
            for _, p in ipairs(s.pts) do
                way.samples[#way.samples + 1] = { t = p.t, x = p.x, y = p.y, tab = tab, stroke = s, hold = p.hold, p = p }
            end
            tab.first = min(tab.first or math.huge, s.pts[1].t)
        end
    end
    local order = {}
    for i, sm in ipairs(way.samples) do order[sm] = i end
    table.sort(way.samples, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return order[a] < order[b]
    end)
    for i, tab in ipairs(way.tabs) do tab.first, tab.made = tab.first or math.huge, i end
    table.sort(way.tabs, function(a, b)
        if a.first ~= b.first then return a.first < b.first end
        return a.made < b.made
    end)

    -- the pen is heavier where the way was slow (and swells a little as it goes)
    for _, tab in ipairs(way.tabs) do
        local speeds = {}
        for _, s in ipairs(tab.strokes) do
            for i = 2, #s.pts do
                local a, b = s.pts[i - 1], s.pts[i]
                local dt = b.t - a.t
                b.v = dt > 0 and Dist(a, b) / dt or nil
                if b.v and b.v > 0 then speeds[#speeds + 1] = b.v end
            end
        end
        table.sort(speeds)
        local mid = speeds[floor(#speeds / 2) + 1] or 1
        for _, s in ipairs(tab.strokes) do
            local len, w = 0, 1
            for i, p in ipairs(s.pts) do
                if i > 1 then len = len + Dist(s.pts[i - 1], p) end
                local want = p.v and max(0.8, min(1.35, 1.35 - 0.35 * (p.v / mid))) or 1
                w = w + (want - w) * 0.5
                p.w = (s.style == "flight" and 0.5 or w) * (1 + 0.10 * math.sin(len * 60))
            end
        end
    end

    -- places: the Full Log's place lines where the way has a point for
    -- them, and the stops that were places of their own
    local seals = {}
    for _, e in ipairs(events) do
        if e.stop then
            local tab, x, y, near = Mp.PosAt(way, e.t)
            if tab and (near or tab.kind ~= "zone") then
                seals[#seals + 1] = { tab = tab, x = x, y = y, t = e.t, place = e.place, tips = {} }
            end
        end
    end
    local WHAT = { f = { "a fight", "%d fights" }, q = { "a quest", "%d quests" }, r = { "a rest", "a rest" }, d = { "a fall", "%d falls" } }
    for _, st in ipairs(way.stops) do
        local tab = way.byKey["z" .. tostring(st.map)]
        if tab and (st.place or st.sec >= 180) then
            local bits = {}
            for _, k in ipairs({ "f", "q", "r", "d" }) do
                local n = st.what[k]
                if n then bits[#bits + 1] = n > 1 and WHAT[k][2]:format(n) or WHAT[k][1] end
            end
            local tip = "Stayed " .. Stamp(st.sec) .. (#bits > 0 and (": " .. table.concat(bits, ", ")) or "")
            local had
            for _, s in ipairs(seals) do
                if s.tab == tab and st.place and s.place == st.place and s.t >= st.t - 600 and s.t <= st.t1 + 600 then had = s break end
            end
            local stay = st.sec >= Mp.CAMP_SEC or nil
            if had then
                had.x, had.y, had.own = st.x, st.y, true
                had.stay = had.stay or stay
                had.tips[#had.tips + 1] = tip
            else
                seals[#seals + 1] = { tab = tab, x = st.x, y = st.y, t = st.t, place = st.place or "A long stop", tips = { tip }, own = true, stay = stay }
            end
            if st.what.r then
                tab.marks[#tab.marks + 1] = { kind = "rest", x = st.x, y = st.y, t = st.t, tip = "A rest", lines = { tip }, dx = 14, dy = 12 }
            end
        end
    end
    table.sort(seals, function(a, b) return a.t < b.t end)
    if #seals > Mp.MAX_SEALS then
        local loose = 0
        for _, s in ipairs(seals) do if not s.own then loose = loose + 1 end end
        local keep = max(0, Mp.MAX_SEALS - (#seals - loose))
        local every, k, out = loose / max(1, keep), 0, {}
        for _, s in ipairs(seals) do
            if s.own then out[#out + 1] = s
            else
                k = k + 1
                if keep > 0 and floor(k / every) > floor((k - 1) / every) then out[#out + 1] = s end
            end
        end
        seals = out
    end
    -- (0.8.3 test, the author: a campfire only where the party stayed a
    -- while, never for a place they passed. Each place keeps one number,
    -- its place in the Places list; a place with several stays on one
    -- floor or zone has one campfire, and s.again marks the later stays,
    -- which still count for the book, the clock and the tooltips)
    local numOf, drawn, count = {}, {}, 0
    for _, s in ipairs(seals) do
        local key = tostring(s.place or ""):lower()
        if not numOf[key] then count = count + 1 numOf[key] = count end
        s.n = numOf[key]
        if s.stay then
            local where = tostring(s.tab.key) .. "|" .. key
            if drawn[where] then
                s.again = drawn[where]
                for _, tip in ipairs(s.tips or {}) do drawn[where].tips[#drawn[where].tips + 1] = tip end
            else
                drawn[where] = s
            end
        end
        s.tab.seals[#s.tab.seals + 1] = s
    end
    way.seals = seals
    -- bosses
    for _, b in ipairs(bosses) do
        local tab, x, y = nil, b.x, b.y
        if b.floor then tab = way.byKey["f" .. b.floor] end
        if not tab then tab, x, y = Mp.PosAt(way, b.t) end
        if tab then
            local lines = { Stamp(b.t) .. " into the run" }
            if b.killed then lines[#lines + 1] = b.wipes > 0 and ("Defeated, after " .. b.wipes .. (b.wipes == 1 and " wipe" or " wipes")) or "Defeated"
            elseif b.wipes > 0 then lines[#lines + 1] = "The party fell here " .. (b.wipes == 1 and "once" or (b.wipes .. " times")) .. ", and the boss still stands"
            else lines[#lines + 1] = "Fought, and left standing" end
            for _, fz in ipairs(finished) do
                if fz.foe == b.name then lines[#lines + 1] = Mp.FinishWords(fz) break end
            end
            for i, l in ipairs(b.lines or {}) do if i <= 3 then lines[#lines + 1] = l end end
            tab.medals[#tab.medals + 1] = { x = x, y = y, t = b.t, tw = (not b.killed and b.wipes > 0) and (b.tw or b.t1) or nil,
                tk = b.killed and b.tk or nil, name = b.name, killed = b.killed, wipes = b.wipes, lines = lines,
                emblem = ChapterEmblem(story, b.name) or "boss", placed = b.floor ~= nil and not b.laid }
        end
    end
    way.bosses = bosses

    -- the small marks, and the moments worth writing out
    local items = ns.RunItems and ns.RunItems(adv) or {}
    local said, notes = {}, {}
    for _, e in ipairs(events) do
        local look = Mp.MARKS[e.kind]
        -- (a wipe on a boss is its medallion's crack; a pack's wipe is a mark)
        if look and (look[1] or Mp.UsePieces()) and not e.stop and not (e.kind == "wipe" and e.foe) then
            local tab, x, y, near = Mp.PosAt(way, e.t)
            if tab and (near or tab.kind ~= "zone") then
                local title, lines = MarkTip(e)
                local m = { kind = e.kind, x = x, y = y, t = e.t, tip = title, lines = lines, e = e, tab = tab }
                if e.kind == "loot" or e.kind == "left" then
                    local it = items[e.item] or items[Bare(e.item)]
                    m.item = it and it.id or nil
                end
                if e.kind == "chat" then
                    m.score = 5 + min(3, #e.text / 40)
                    said[#said + 1] = m
                else
                    tab.marks[#tab.marks + 1] = m
                end
                if e.kind == "loot" then
                    m.score = (RARITY[e.rarity] or 4) + (e.worn and 1 or 0)
                    m.words, m.sub = Bare(e.item), (e.who and e.who ~= "") and ("to " .. First(e.who)) or nil
                    if not way.bestLoot or m.score > way.bestLoot.score then way.bestLoot = m end
                elseif e.kind == "wipe" then
                    m.score, m.words, m.sub = 8, "The party fell", e.pack and ("fighting " .. e.pack) or nil
                    notes[#notes + 1] = m
                elseif e.kind == "note" or (e.kind == "highlight" and not e.from) then
                    m.score, m.words = 7, tostring(e.text or "")
                    notes[#notes + 1] = m
                elseif e.kind == "highlight" and e.note and e.note ~= "" then
                    -- (a marked moment is written out only with the player's
                    -- own words; without them its leaf and tooltip tell it)
                    m.score, m.words = 7, e.note
                    notes[#notes + 1] = m
                end
            end
        end
    end
    if way.bestLoot then notes[#notes + 1] = way.bestLoot end
    -- a wipe on a boss is written at its medallion
    for _, tab in ipairs(way.tabs) do
        for _, md in ipairs(tab.medals) do
            if md.wipes > 0 then
                notes[#notes + 1] = { tab = tab, x = md.x, y = md.y, t = md.tw or md.t, score = 8, medal = md,
                    words = "Wiped at " .. md.name, sub = md.wipes == 1 and "once" or (md.wipes .. " times") }
            end
        end
    end
    table.sort(said, function(a, b) return a.score > b.score end)
    for i, m in ipairs(said) do
        if i > Mp.MAX_SAID then break end
        m.words, m.sub = "\"" .. m.e.text .. "\"", "said " .. First(m.e.who)
        m.tab.marks[#m.tab.marks + 1] = m
        notes[#notes + 1] = m
    end
    table.sort(notes, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.t < b.t
    end)
    for _, m in ipairs(notes) do
        if #m.tab.notes < Mp.NOTES_PER_TAB then
            if #m.words > 64 then m.words = m.words:sub(1, 61):gsub("%s+%S*$", "") .. "..." .. (m.e and m.e.kind == "chat" and "\"" or "") end
            m.tab.notes[#m.tab.notes + 1] = m
        end
    end
    for _, tab in ipairs(way.tabs) do
        table.sort(tab.marks, function(a, b) return a.t < b.t end)
        Fan(tab)
    end
    way.party = W.Party(adv)
    way.who = adv.participants
    return way
end

-- The seals and medallions a text names (the book's open pages)
function Mp.Named(way, text)
    local out, n = {}, 0
    if type(text) ~= "string" or text == "" or not way then return out, 0 end
    local low = text:lower()
    for _, tab in ipairs(way.tabs) do
        for _, s in ipairs(tab.seals) do
            if s.place and #s.place > 3 and low:find(s.place:lower(), 1, true) then out[s] = true n = n + 1 end
        end
        for _, m in ipairs(tab.medals) do
            -- (1.0: the built-in writer tells a boss by its look, Stories/BossWords.lua)
            local look = m.name and ns.BossWords and ns.BossWords(m.name)
            if m.name and #m.name > 3 and (low:find(m.name:lower(), 1, true) or (look and low:find(look:lower(), 1, true))) then
                out[m] = true n = n + 1
            end
        end
    end
    return out, n
end
