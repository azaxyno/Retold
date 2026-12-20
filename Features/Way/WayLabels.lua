local _, ns = ...

-- =========================================================
-- Place names on a zone's map (1.4 window, package 1C): where My Journey's
-- big map writes the names of the parts of a zone ("Raven Hill"). Read-only.
-- REAL OVER INVENTED: no spot is typed from memory. Two sources only:
--  (a) the player's own steps: every recorded moment of a solo volume and
--      every stop of a run's way that carries a part's name and a place on
--      this map gives that name its spot, the middle of where it was seen
--      (the median of the spots, so one stray look does not drag it);
--  (b) WAY_LABELS below, which starts EMPTY, for the author to fill from a
--      source he trusts (the play probe in UI_Probes.lua writes what the
--      game's own map points say for each zone walked in a test build).
-- A name in the table wins over the same name learned.
--
--   ns.WayLabels(mapId) -> a list of { name, x, y, from = "table" | "steps" }
--     x and y are fractions of the zone's map, 0 to 1 from its top left,
--     as the game gives a place on a map.
-- With "Record the way" off only the table's names are given.
-- In character a label is a hand-lettered name on the map.
-- =========================================================

-- [mapId] = { { name, x, y }, ... }   (x, y fractions of the map, 0 to 1)
local WAY_LABELS = {}
ns.WAY_LABELS = WAY_LABELS

local WL = {
    LEAST = 1,          -- sightings that place a name
    RUNS = 200,         -- runs read, at most
}
ns.wayLabels = WL

local function Fraction(v)
    v = tonumber(v)
    if not v or v ~= v or v <= 0 or v >= 1 then return nil end
    return v
end

local function Median(list)
    table.sort(list)
    local n = #list
    if n % 2 == 1 then return list[(n + 1) / 2] end
    return (list[n / 2] + list[n / 2 + 1]) / 2
end

local function Seen(seen, name, x, y, zone)
    name = ns.SafeStr(name)
    if not name then return end
    name = name:gsub("|", ""):match("^%s*(.-)%s*$")
    if name == "" or (zone and name:lower() == tostring(zone):lower()) then return end
    x, y = Fraction(x), Fraction(y)
    if not (x and y) then return end
    local key = name:lower()
    local s = seen[key]
    if not s then s = { name = name, xs = {}, ys = {} } seen[key] = s end
    s.xs[#s.xs + 1], s.ys[#s.ys + 1] = x, y
end

-- The moments of the solo road on this map
local function FromVolumes(seen, mapId)
    local V = ns.soloVol
    for _, vol in ipairs(ns.VolumesOf and ns.VolumesOf() or {}) do
        if type(vol) == "table" and not (V and V.Preview and V.Preview(vol)) and type(vol.beats) == "table" then
            for _, b in ipairs(vol.beats) do
                if type(b) == "table" and b.sub and tonumber(b.mapId or vol.mapId) == mapId then
                    Seen(seen, b.sub, b.x, b.y, vol.place)
                end
            end
        end
    end
end

-- The stops of the runs' ways on this map
local function FromRuns(seen, mapId)
    local S = ns.wayShape
    if not (S and S.Parse and ns.MyRuns) then return end
    local runs = ns.MyRuns() or {}
    for i = #runs, math.max(1, #runs - WL.RUNS + 1), -1 do
        local run = runs[i]
        for _, line in ipairs(type(run) == "table" and type(run.way) == "table" and run.way or {}) do
            if type(line) == "string" and line:sub(1, 2) == "S|" then
                local ok, seg = pcall(S.Parse, line)
                if ok and type(seg) == "table" and seg.map == mapId and seg.place then
                    Seen(seen, seg.place, seg.x, seg.y, run.zone)
                end
            end
        end
    end
end

function ns.WayLabels(mapId)
    mapId = tonumber(mapId)
    local out = {}
    if not mapId then return out end
    local taken = {}
    for _, row in ipairs(type(WAY_LABELS[mapId]) == "table" and WAY_LABELS[mapId] or {}) do
        local name, x, y = row[1] or row.name, Fraction(row[2] or row.x), Fraction(row[3] or row.y)
        if type(name) == "string" and name ~= "" and x and y and not taken[name:lower()] then
            taken[name:lower()] = true
            out[#out + 1] = { name = name, x = x, y = y, from = "table" }
        end
    end
    if ns.Get and ns.Get("recordWay") == false then return out end
    local seen = {}
    local ok, err = pcall(FromVolumes, seen, mapId)
    if not ok then ns.Debug("error", "way labels, volumes: " .. tostring(err)) end
    ok, err = pcall(FromRuns, seen, mapId)
    if not ok then ns.Debug("error", "way labels, runs: " .. tostring(err)) end
    local learned = {}
    for key, s in pairs(seen) do
        if not taken[key] and #s.xs >= WL.LEAST then
            learned[#learned + 1] = { name = s.name, x = Median(s.xs), y = Median(s.ys), from = "steps" }
        end
    end
    table.sort(learned, function(a, b) return a.name < b.name end)
    for _, l in ipairs(learned) do out[#out + 1] = l end
    return out
end
