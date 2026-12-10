local ADDON_NAME, ns = ...

-- =========================================================
-- A gifted book's map (1.0.1, the author 4 Dec: gifts arrived without their
-- map). A book you give carries the map of its run: the way you walked
-- (roads, stops, flights, boss pulls, the floors of a dungeon) and the
-- run's moments the map pins (places, bosses, deaths, quests, levels,
-- marked moments, fine loot). Never what was said: no chat, no notes,
-- no whispers. A friend's book shows it through "See the way" and beside
-- the book, like your own.
--
-- In the share payload, before "@story":
--   @w <way line>     the way's lines (WayShape.lua), "|" sent as "~"
--   @t <moment line>  the run's timeline lines the map pins, plain text
-- On a gifted book: st.map = { way = { lines }, tl = { lines } }.
-- ns.StoryMapRun(st) gives the run the map is drawn from: yours, or one
-- made from st.map for a gift.
-- =========================================================
local SM = {}
ns.shareMap = SM

SM.WAY_CAP = 12000       -- letters of way lines a gift carries at most
SM.MOMENTS = 300         -- timeline lines at most
SM.LINE = 4000           -- letters in one way line at most
SM.MOMENT_LINE = 240     -- ... in one timeline line

-- the moments a gift's map may carry (UI_MapView's KEEP, the places, fine
-- loot; never chat, notes or whispers)
local KINDS = { begin = true, place = true, bosskill = true, wipe = true, engage = true, reset = true, death = true,
    left = true, quest = true, level = true, highlight = true, rez = true, saved = true, party = true, loot = true }

local function Copy(list)
    local out = {}
    for _, l in ipairs(type(list) == "table" and list or {}) do
        if type(l) == "string" and l ~= "" then out[#out + 1] = l end
    end
    return out
end

-- The map a book carries: its run's (yours) or the one it came with (a
-- gift given on). Returns way lines, moment lines.
local function Source(st)
    local run = ns.StoryRun and ns.StoryRun(st)
    if run then
        local tl = {}
        local R = ns.narrator
        for _, line in ipairs(type(run.fullTimeline) == "table" and run.fullTimeline or {}) do
            if #tl >= SM.MOMENTS then break end
            local ok, e = pcall(R and R.Parse or function() return nil end, line)
            if ok and type(e) == "table" and KINDS[e.kind] then
                local plain = ns.ShareClean(ns.StripColors(tostring(line)))
                if #plain <= SM.MOMENT_LINE then tl[#tl + 1] = plain end
            end
        end
        return Copy(run.way), tl
    end
    local m = type(st.map) == "table" and st.map or nil
    if m then return Copy(m.way), Copy(m.tl) end
    return {}, {}
end

-- The payload lines of a book's map, within `room` letters (nil = none)
function SM.Lines(st, room)
    if type(st) ~= "table" or st.example then return {} end
    room = math.max(0, tonumber(room) or 0)
    local way, tl = Source(st)
    local L, used = {}, 0
    for _, line in ipairs(tl) do
        local s = "@t " .. line
        if used + #s + 1 > room / 3 then break end
        L[#L + 1] = s
        used = used + #s + 1
    end
    local cap = math.min(SM.WAY_CAP, room - used)
    if #way > 0 and cap > 200 and ns.wayShape and ns.wayShape.Fit then
        pcall(ns.wayShape.Fit, way, cap)
        for _, line in ipairs(way) do
            if #line <= SM.LINE and used + #line + 4 <= room then
                L[#L + 1] = "@w " .. line:gsub("[~\n]", ""):gsub("|", "~")
                used = used + #line + 4
            end
        end
    end
    return L
end

-- Reading them back: d.way and d.tl (each line checked)
function SM.ReadWay(d, raw)
    d.way = d.way or {}
    if type(raw) ~= "string" or #raw > SM.LINE then return end
    -- (a way line is numbers, a few letters and place names; nothing that
    -- could turn into a link or a picture on the page)
    local line = raw:gsub("|", ""):gsub("~", "|")
    if line:find("[%c]") or not line:match("^[RSFGLBP]|") then return end
    d.wayLetters = (d.wayLetters or 0) + #line
    if d.wayLetters > SM.WAY_CAP * 2 then return end
    d.way[#d.way + 1] = line
end
function SM.ReadMoment(d, raw)
    d.tl = d.tl or {}
    if type(raw) ~= "string" or #raw > SM.MOMENT_LINE or #d.tl >= SM.MOMENTS then return end
    local line = ns.StripColors(ns.ShareClean(raw)):gsub("|", "")
    if line:find("%c") or not line:match("^%[%d+:%d+:%d+%]") then return end
    d.tl[#d.tl + 1] = line
end

-- What a gift keeps (st.map), or nil
function SM.Keep(d)
    if type(d) ~= "table" then return nil end
    local way, tl = d.way or {}, d.tl or {}
    if #way == 0 and #tl == 0 then return nil end
    return { way = way, tl = tl }
end

-- The run a book's map is drawn from: your own run, or for a gift the
-- one it carried (made once per book, never saved)
local made = setmetatable({}, { __mode = "k" })
function ns.StoryMapRun(st)
    if type(st) ~= "table" then return nil end
    -- (the example book brings its own made-up run, FirstVisit.lua)
    if st.example then return type(st.mapRun) == "table" and st.mapRun or nil end
    local run = ns.StoryRun and ns.StoryRun(st)
    if run then return run end
    local m = st.shared and type(st.map) == "table" and st.map or nil
    if not m or (#(m.way or {}) == 0 and #(m.tl or {}) == 0) then return nil end
    local r = made[st]
    if r and r.way == m.way then return r end
    r = { id = "gift:" .. tostring(st.id), gift = true, kind = st.kind, zone = st.zone, instanceName = st.instanceName,
        instanceID = st.instanceID, title = st.title, participants = st.participants, bossKills = st.bossKills,
        bossInfo = st.bossInfo, startTime = st.startTime, endTime = st.endTime, duration = st.duration,
        startDate = st.startDate, endDate = st.endDate, way = m.way, fullTimeline = m.tl, status = "Completed" }
    made[st] = r
    return r
end
