local ADDON_NAME, ns = ...

-- =========================================================
-- The way's shape (0.8.1): turns the places you stood at into what a
-- map can draw. No game calls in this file: it is given looks at where
-- you are (WayRecord.lua takes them) and writes the pieces of a run's
-- way, each one short line of text in run.way:
--
--   R|t|map|thin|x,y;dx,dy,dt;...       a road you walked or rode
--   S|t|map|x|y|sec|yards|what|place    a stop: where you stayed, how
--                                       long, how far you strayed, what
--                                       happened (f fights, q quests,
--                                       r rest, d deaths) and its name
--   F|t|map|x|y|t1|map1|x1|y1|ax|ay|bx|by   a flight, from and to (a: the
--                                       landing as the first map sees
--                                       it, b: the start as the second)
--   G|t|why                             the pen lifts: ghost, port,
--                                       inside, lost
--   L|t|map                             inside a dungeon: the floor
--   B|t|t1|encounter|result|name        a boss pull: k won, w lost, ? open
--
-- t counts seconds into the run; x and y are ten-thousandths of the
-- map. Pieces that follow each other are joined when drawn, unless a G
-- stands between them. A run of 0.8.1's first builds kept bare points
-- ("t,map,x,y" in thousandths); S.FromPoints turns them into roads.
-- =========================================================
local S = {}
ns.wayShape = S

S.RADIUS = 60       -- yards: staying within this is one place
S.STAY = 180        -- seconds in one place that make a stop
S.STAY_BUSY = 30    -- ... or this long where something happened
S.MOVE = 7          -- yards moved before a road gets a new point
S.TOL = 5           -- yards a road may stray from its true shape
S.NEAR = 80         -- yards: this close after a break, the pen never lifted
S.SPEED = 40        -- yards a second: nothing travels faster
S.LOST = 30         -- seconds without a look: further than NEAR, the way between is unknown
S.OPEN_MAX = 150    -- points an open road holds before it is written
S.CAP = 30000       -- letters of way a run keeps
S.EDGE = 0.06       -- this close to a map's edge, a new map is a border crossed
S.MAP_W, S.MAP_H = 4500, 3000 -- a zone in yards, when the game gives no size

local floor, sqrt = math.floor, math.sqrt
local function Q(v) return floor(v * 10000 + 0.5) end
local function Clean(s) return (tostring(s or ""):gsub("[|\r\n]", " ")) end

function S.Yards(x1, y1, x2, y2, w, h)
    local dx, dy = (x2 - x1) * (w or S.MAP_W), (y2 - y1) * (h or S.MAP_H)
    return sqrt(dx * dx + dy * dy)
end
local Yards = S.Yards

-- =========================================================
-- Writing a piece
-- =========================================================
-- pts: { { t, x, y } } with x and y from 0 to 1; thin: how often the cap
-- has thinned this road
function S.Road(pts, map, thin)
    local p = pts[1]
    local lx, ly, lt = Q(p.x), Q(p.y), floor(p.t)
    local parts = { lx .. "," .. ly }
    for i = 2, #pts do
        p = pts[i]
        local x, y, t = Q(p.x), Q(p.y), floor(p.t)
        parts[i] = (x - lx) .. "," .. (y - ly) .. "," .. (t - lt)
        lx, ly, lt = x, y, t
    end
    return "R|" .. floor(pts[1].t) .. "|" .. map .. "|" .. (thin or 0) .. "|" .. table.concat(parts, ";")
end

local WHAT = { "f", "q", "r", "d" }
-- c: the place { t, t1, x, y, rad, f, q, r, d, place }
function S.Stop(c, map)
    local what = ""
    for _, k in ipairs(WHAT) do
        local n = c[k] or 0
        if n > 0 then what = what .. k .. (n > 1 and n or "") end
    end
    return table.concat({ "S", floor(c.t), map, Q(c.x), Q(c.y), floor(c.t1 - c.t), floor((c.rad or 0) + 0.5), what, Clean(c.place) }, "|")
end

function S.Flight(f)
    local function N(v) return v and Q(v) or "" end
    return table.concat({ "F", floor(f.t), f.map, Q(f.x), Q(f.y), floor(f.t1), f.map1, Q(f.x1), Q(f.y1),
        N(f.ax), N(f.ay), N(f.bx), N(f.by) }, "|")
end

function S.Gap(t, why) return "G|" .. floor(t) .. "|" .. Clean(why) end
function S.Floor(t, map) return "L|" .. floor(t) .. "|" .. map end
function S.Pull(t, t1, id, result, name)
    return table.concat({ "B", floor(t), floor(t1), tonumber(id) or 0, result or "?", Clean(name) }, "|")
end

-- =========================================================
-- Reading a piece: a table with k = road, stop, flight, gap, floor,
-- pull or point (a bare point of the first builds), or nil
-- =========================================================
local function Fields(line)
    local out = {}
    for part in (line .. "|"):gmatch("(.-)|") do out[#out + 1] = part end
    return out
end

function S.Parse(line)
    if type(line) ~= "string" then return nil end
    local k = line:sub(1, 2)
    if k == "R|" then
        local t, map, thin, body = line:match("^R|(%d+)|(%d+)|(%d+)|(.+)$")
        if not t then return nil end
        local seg = { k = "road", t = tonumber(t), map = tonumber(map), thin = tonumber(thin), pts = {} }
        local x, y, at = 0, 0, seg.t
        for a, b, c in body:gmatch("(%-?%d+),(%-?%d+),?(%d*)") do
            x, y, at = x + tonumber(a), y + tonumber(b), at + (tonumber(c) or 0)
            seg.pts[#seg.pts + 1] = { t = at, x = x / 10000, y = y / 10000 }
        end
        if #seg.pts == 0 then return nil end
        seg.t1 = at
        return seg
    elseif k == "S|" then
        local f = Fields(line)
        local t, sec = tonumber(f[2]), tonumber(f[6])
        if not (t and sec and tonumber(f[3]) and tonumber(f[4]) and tonumber(f[5])) then return nil end
        local seg = { k = "stop", t = t, t1 = t + sec, sec = sec, map = tonumber(f[3]), x = f[4] / 10000, y = f[5] / 10000,
            yards = tonumber(f[7]) or 0, what = {}, place = f[9] ~= "" and f[9] or nil }
        for key, n in (f[8] or ""):gmatch("(%a)(%d*)") do seg.what[key] = tonumber(n) or 1 end
        return seg
    elseif k == "F|" then
        local f = Fields(line)
        for i = 2, 9 do if not tonumber(f[i]) then return nil end end
        local seg = { k = "flight", t = tonumber(f[2]), map = tonumber(f[3]), x = f[4] / 10000, y = f[5] / 10000,
            t1 = tonumber(f[6]), map1 = tonumber(f[7]), x1 = f[8] / 10000, y1 = f[9] / 10000 }
        if seg.map == seg.map1 then
            seg.ax, seg.ay, seg.bx, seg.by = seg.x1, seg.y1, seg.x, seg.y
        else
            seg.ax, seg.ay = tonumber(f[10]) and f[10] / 10000, tonumber(f[11]) and f[11] / 10000
            seg.bx, seg.by = tonumber(f[12]) and f[12] / 10000, tonumber(f[13]) and f[13] / 10000
        end
        return seg
    elseif k == "G|" then
        local t, why = line:match("^G|(%d+)|(.*)$")
        return t and { k = "gap", t = tonumber(t), t1 = tonumber(t), why = why } or nil
    elseif k == "L|" then
        local t, map = line:match("^L|(%d+)|(%d+)$")
        return t and { k = "floor", t = tonumber(t), t1 = tonumber(t), map = tonumber(map) } or nil
    elseif k == "B|" then
        local t, t1, id, res, name = line:match("^B|(%d+)|(%d+)|(%d+)|(.-)|(.*)$")
        return t and { k = "pull", t = tonumber(t), t1 = tonumber(t1), id = tonumber(id), result = res, name = name } or nil
    end
    local t, map, x, y = line:match("^(%d+),(%d+),(%d+),(%d+)$")
    if t then return { k = "point", t = tonumber(t), t1 = tonumber(t), map = tonumber(map), x = x / 1000, y = y / 1000 } end
    return nil
end

-- Every piece of a list that can be read, in order
function S.Read(list)
    local out = {}
    for _, line in ipairs(type(list) == "table" and list or {}) do
        local seg = S.Parse(line)
        if seg then out[#out + 1] = seg end
    end
    return out
end

-- The pieces as bare points { t, map, x, y }: a road's points, a stop's
-- middle when it began and ended, a flight's two ends
function S.Points(segs)
    local out = {}
    local function Add(t, map, x, y) out[#out + 1] = { t = t, map = map, x = x, y = y } end
    for _, s in ipairs(segs) do
        if s.k == "road" then
            for _, p in ipairs(s.pts) do Add(p.t, s.map, p.x, p.y) end
        elseif s.k == "stop" then
            Add(s.t, s.map, s.x, s.y)
            if s.t1 > s.t then Add(s.t1, s.map, s.x, s.y) end
        elseif s.k == "flight" then
            Add(s.t, s.map, s.x, s.y)
            Add(s.t1, s.map1, s.x1, s.y1)
        elseif s.k == "point" then
            Add(s.t, s.map, s.x, s.y)
        end
    end
    return out
end

-- =========================================================
-- A road down to its shape: the points a straight line between their
-- neighbours would miss by more than tol yards (Douglas-Peucker). The
-- first and the last always stay.
-- =========================================================
function S.Simplify(pts, tol, w, h)
    local n = #pts
    if n <= 2 then return pts end
    w, h = w or S.MAP_W, h or S.MAP_H
    local keep, stack, tol2 = { [1] = true, [n] = true }, { 1, n }, tol * tol
    while #stack > 0 do
        local b = table.remove(stack)
        local a = table.remove(stack)
        if b - a > 1 then
            local ax, ay = pts[a].x * w, pts[a].y * h
            local dx, dy = pts[b].x * w - ax, pts[b].y * h - ay
            local len2, far, at = dx * dx + dy * dy, -1, nil
            for i = a + 1, b - 1 do
                local px, py = pts[i].x * w - ax, pts[i].y * h - ay
                if len2 > 0 then
                    local u = (px * dx + py * dy) / len2
                    u = u < 0 and 0 or u > 1 and 1 or u
                    px, py = px - u * dx, py - u * dy
                end
                local d2 = px * px + py * py
                if d2 > far then far, at = d2, i end
            end
            if at and far > tol2 then
                keep[at] = true
                stack[#stack + 1], stack[#stack + 2] = a, at
                stack[#stack + 1], stack[#stack + 2] = at, b
            end
        end
    end
    local out = {}
    for i = 1, n do if keep[i] then out[#out + 1] = pts[i] end end
    return out
end

-- Over the cap, the oldest roads lose detail first (each pass doubles
-- how far a road may stray); only a way far beyond that loses pieces.
function S.Fit(list, cap)
    cap = cap or S.CAP
    local total = 0
    for _, l in ipairs(list) do total = total + #l end
    if total <= cap then return total end
    for level = 1, 6 do
        for i, l in ipairs(list) do
            if l:sub(1, 2) == "R|" then
                local seg = S.Parse(l)
                if seg and seg.thin < level and #seg.pts > 2 then
                    local new = S.Road(S.Simplify(seg.pts, S.TOL * 2 ^ level), seg.map, level)
                    total = total - #l + #new
                    list[i] = new
                    if total <= cap then return total end
                end
            end
        end
    end
    while total > cap and #list > 1 do total = total - #table.remove(list, 1) end
    return total
end

-- =========================================================
-- Following you. st is the open end of a way, a plain table (it is
-- saved with the live run, so a reload loses nothing); out is run.way.
--   st.map, st.w, st.h       the map of the last look and its size
--   st.lt, st.lx, st.ly      the last look
--   st.pts                   the open road: t, x, y, t, x, y ...
--   st.c                     the place you linger at (a stop, if you stay)
--   st.gap                   the pen is lifted: { t, why }
--   st.fl                    a flight in the air
-- =========================================================
local function CloseRoad(st, out, covered)
    local flat = st.pts
    st.pts = nil
    if not flat or #flat < 3 or not st.map then return end
    -- one point is no road, but it says you were there (a stop says so itself)
    if #flat == 3 and covered then return end
    local pts = {}
    for i = 1, #flat, 3 do pts[#pts + 1] = { t = flat[i], x = flat[i + 1], y = flat[i + 2] } end
    out[#out + 1] = S.Road(S.Simplify(pts, S.TOL, st.w, st.h), st.map, 0)
    S.Fit(out, S.CAP)
end

-- The place you lingered at is over: a stop if you stayed (or stayed a
-- while and something happened there), else nothing
local function EndPlace(st, out)
    local c = st.c
    st.c = nil
    if not c or not st.map then return false end
    local sec = c.t1 - c.t
    local busy = (c.f or 0) + (c.q or 0) + (c.r or 0) + (c.d or 0) > 0
    if not (sec >= S.STAY or (sec >= S.STAY_BUSY and busy)) then return false end
    -- the road ends where the stop began
    local pts = st.pts
    if pts then
        while #pts >= 3 and pts[#pts - 2] >= c.t do
            pts[#pts], pts[#pts - 1], pts[#pts - 2] = nil, nil, nil
        end
    end
    CloseRoad(st, out, true)
    out[#out + 1] = S.Stop(c, st.map)
    return true
end

local function AtEdge(x, y)
    return x < S.EDGE or x > 1 - S.EDGE or y < S.EDGE or y > 1 - S.EDGE
end

-- Whether the pen lifted between the last look and this one: when, why
local function Lifted(st, s, w, h, proj)
    if not st.map or not st.lt then return nil end
    -- where the last look lies on this look's map
    local lx, ly, known = st.lx, st.ly, st.map == s.map
    if not known and proj then
        local px, py = proj(st.map, lx, ly, s.map)
        if px and py then lx, ly, known = px, py, true end
    end
    local dt = s.t - st.lt
    local d = known and Yards(lx, ly, s.x, s.y, w, h) or nil
    if st.gap then
        -- a death, a loading screen or a dungeon: back where the pen
        -- stopped, it never lifted
        if d and d <= S.NEAR then return nil end
        return st.gap.t, st.gap.why
    end
    local why = dt > S.LOST and "lost" or "port"
    if d then
        if d > S.NEAR and (dt > S.LOST or d > S.SPEED * dt + S.NEAR) then return s.t, why end
        return nil
    end
    -- another map and no way to measure: a walk crosses at an edge
    if dt > S.LOST or not (AtEdge(st.lx, st.ly) or AtEdge(s.x, s.y)) then return s.t, why end
    return nil
end

local function Land(st, out, s, proj)
    local f = st.fl
    st.fl = nil
    if not f then return end
    if s then f.t1, f.map1, f.x1, f.y1 = s.t, s.map, s.x, s.y end
    if not f.t1 then return end
    if f.map1 ~= f.map and proj then
        f.ax, f.ay = proj(f.map1, f.x1, f.y1, f.map)
        f.bx, f.by = proj(f.map, f.x, f.y, f.map1)
    end
    out[#out + 1] = S.Flight(f)
end

-- One look: s = { t, map, x, y, w, h (the map in yards), taxi, place,
-- rest }. proj(mapA, x, y, mapB) says where a spot of one map lies on
-- another, or nil.
function S.Feed(st, out, s, proj)
    local w, h = s.w or S.MAP_W, s.h or S.MAP_H
    if st.fl then
        if s.taxi then
            local f = st.fl
            f.t1, f.map1, f.x1, f.y1 = s.t, s.map, s.x, s.y
            return
        end
        Land(st, out, s, proj)
        st.gap = nil
        st.map, st.w, st.h, st.lt, st.lx, st.ly = s.map, w, h, s.t, s.x, s.y
    end
    local gapAt, why = Lifted(st, s, w, h, proj)
    local crossed = st.map and st.map ~= s.map
    if gapAt or crossed then
        EndPlace(st, out)
        CloseRoad(st, out)
        if gapAt then out[#out + 1] = S.Gap(gapAt, why) end
    end
    st.gap = nil
    if s.taxi then
        -- a flight starts where you last stood
        EndPlace(st, out)
        CloseRoad(st, out)
        local here = st.lt and not gapAt and not crossed
        st.fl = { t = here and st.lt or s.t, map = s.map, x = here and st.lx or s.x, y = here and st.ly or s.y,
            t1 = s.t, map1 = s.map, x1 = s.x, y1 = s.y }
        st.map, st.w, st.h = s.map, w, h
        return
    end
    st.map, st.w, st.h = s.map, w, h
    -- the place you linger at
    local c = st.c
    if c and Yards(c.x, c.y, s.x, s.y, w, h) <= S.RADIUS then
        -- its middle: where you were for most of the time
        local wgt = math.max(1, s.t - c.t1)
        c.n = c.n + wgt
        c.x, c.y = c.x + (s.x - c.x) * wgt / c.n, c.y + (s.y - c.y) * wgt / c.n
        c.t1 = s.t
        local d = Yards(c.x, c.y, s.x, s.y, w, h)
        if d > c.rad then c.rad = d end
    else
        if c then EndPlace(st, out) end
        c = { t = s.t, t1 = s.t, n = 1, x = s.x, y = s.y, rad = 0 }
        st.c = c
    end
    if s.place and s.place ~= "" then c.place = s.place end
    if s.rest then c.r = 1 end
    -- the road: a new point when you have moved
    local pts = st.pts
    if not pts then pts = {} st.pts = pts end
    local n = #pts
    if n == 0 or Yards(pts[n - 1], pts[n], s.x, s.y, w, h) >= S.MOVE then
        pts[n + 1], pts[n + 2], pts[n + 3] = s.t, s.x, s.y
        -- a long road is written in lengths (not in the middle of a stay,
        -- so a stop can still take its own steps back)
        local lingering = (c.t1 - c.t) >= S.STAY_BUSY
        if #pts >= S.OPEN_MAX * (lingering and 6 or 3) then CloseRoad(st, out) end
    end
    st.lt, st.lx, st.ly = s.t, s.x, s.y
end

-- Something happened where you are: "f" a fight, "q" a quest, "d" a death
function S.Note(st, kind)
    local c = st.c
    if c then c[kind] = (c[kind] or 0) + 1 end
end

-- The pen lifts (a death, a loading screen, a dungeon's door): what is
-- open is written, and the next look decides whether a gap is drawn
function S.Lift(st, out, why, t)
    if st.fl then return end
    if why == "ghost" then S.Note(st, "d") end
    EndPlace(st, out)
    CloseRoad(st, out)
    if not st.map or not st.lt then return end
    if not st.gap then
        st.gap = { t = t or st.lt, why = why }
    elseif why == "inside" or why == "ghost" then
        st.gap.why = why
    end
end

-- Write what is open (a pause, a logout, the end). The last look stays,
-- so a way taken up again at the same spot goes on unbroken.
function S.Close(st, out)
    Land(st, out)
    EndPlace(st, out)
    CloseRoad(st, out)
end

-- The open end as pieces, for a map of the run that still records
function S.Open(st)
    local out = {}
    local flat = type(st) == "table" and st.pts
    if flat and #flat >= 3 and st.map then
        local seg = { k = "road", open = true, t = flat[1], t1 = flat[#flat - 2], map = st.map, thin = 0, pts = {} }
        for i = 1, #flat, 3 do seg.pts[#seg.pts + 1] = { t = flat[i], x = flat[i + 1], y = flat[i + 2] } end
        out[1] = seg
    end
    return out
end

-- =========================================================
-- A way of the first builds (bare points, kept only when you moved)
-- as roads, stops and gaps. Lines that are pieces already stay.
-- =========================================================
function S.FromPoints(old)
    local st, out, prev = {}, {}, nil
    for _, line in ipairs(type(old) == "table" and old or {}) do
        local seg = S.Parse(line)
        if seg and seg.k == "point" then
            -- the time until the next point you stood where you were
            if prev and seg.t - prev.t > 6 then
                S.Feed(st, out, { t = seg.t - 3, map = prev.map, x = prev.x, y = prev.y })
            end
            S.Feed(st, out, { t = seg.t, map = seg.map, x = seg.x, y = seg.y })
            prev = seg
        elseif seg then
            S.Close(st, out)
            st, prev = {}, nil
            out[#out + 1] = line
        end
    end
    S.Close(st, out)
    return out
end

-- =========================================================
-- The party outdoors: one line when something changed,
--   t|map|1;2:612,330;3      (the number: who, from the run's list of
--   names; alone: walking with you; with x,y in thousandths: apart)
-- =========================================================
-- who: { [name] = true (with you) or { x, y } }; names: the run's list
function S.PartyBody(who, names)
    local index = {}
    for i, n in ipairs(names) do index[n] = i end
    local ids, parts = {}, {}
    for name in pairs(who) do
        if not index[name] then
            names[#names + 1] = Clean(name)
            index[name] = #names
        end
        ids[#ids + 1] = index[name]
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local v = who[names[id]]
        parts[#parts + 1] = type(v) == "table"
            and (id .. ":" .. floor(v[1] * 1000 + 0.5) .. "," .. floor(v[2] * 1000 + 0.5)) or tostring(id)
    end
    return table.concat(parts, ";")
end

function S.PartyLine(t, map, body) return floor(t) .. "|" .. (map or 0) .. "|" .. body end

-- { t, map, who = { [name] = true or { x, y } } }
function S.ParseParty(line, names)
    local t, map, body = tostring(line):match("^(%d+)|(%d+)|(.*)$")
    if not t then return nil end
    local look = { t = tonumber(t), map = tonumber(map), who = {} }
    for part in body:gmatch("[^;]+") do
        local id, x, y = part:match("^(%d+):(%-?%d+),(%-?%d+)$")
        id = tonumber(id or part)
        local name = id and names and names[id]
        if name then look.who[name] = x and { x / 1000, y / 1000 } or true end
    end
    return look
end
