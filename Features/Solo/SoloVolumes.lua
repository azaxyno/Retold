-- Solo living volumes (1.4, milestone 2, package V): the store and its one
-- door. A volume is a character's road through one zone (levels 1 to 59) or
-- one month at level 60, kept in RetoldDB.chars[char].volumes. Every moment
-- of the road comes in through ns.VolumeBeat, and nothing else writes into a
-- volume. Plain facts only (ids, numbers, names, keys and words a player
-- typed): the writer (milestone 3) words them, the pages (milestone 4) draw them.
--
-- The life of a volume (arrivals and visits, binding, the month, the book
-- hook, a deleted book) is Features/Solo/SoloVolumeLife.lua. The two files
-- share the table ns.soloVol.
--
--   ns.RegisterBeatKind(kind, def)
--   ns.VolumeBeat(kind, facts, opts) -> beat, vol   (or nil, reason[, volumeId])
--   ns.ActiveVolume(), ns.VolumeOf(id), ns.VolumesOf(), ns.VolumeRemoveBeats(fn),
--   ns.VolumeLeaveOut(vol, beatIds)
--   signals: volumeOpened(vol), volumeBeat(vol, beat), volumeChanged(vol)
--
-- A volume (how it would read: "Duskwood, levels 20 to 27, three evenings"):
--   id        "V:<mapId>:<firstAt>" or "V:endgame:<YYYY-MM>:<firstAt>" (unique
--             on the account, so two characters' months never share a book)
--   key       "zone:<mapId>" or "endgame:<YYYY-MM>" (a name can be translated,
--             an id cannot)
--   mode      "zone" | "endgame";  state "active" | "bound"
--   mapId     the zone's map (zone volumes);  month "YYYY-MM" (endgame)
--   place     the zone's name as the game gave it (zone volumes)
--   firstAt, lastAt, evenings, lastEvening, lvFrom, lvTo, subzones (12 at most),
--   visits, currentVisit, storyId (milestone 3), dirty, boundAt, boundReason,
--   reopened, reopenLv (the level it was opened again at; 1.4, data step 51),
--   nextBeatId, beats,
--   totals = { deaths, foes, quests, levels }: running counts, raised when a
--   beat comes in and never lowered when old cards are pruned (1.4, data step 50)
-- A beat: id, kind, at, visit, sub, lv, mapId, x, y, isEpilogue and the facts
-- its kind brings. Its keeping priority lives in its kind, never on the beat.
local ADDON, ns = ...

ns.soloVol = ns.soloVol or {}
local V = ns.soloVol

V.CAP = 80              -- beats a volume keeps
V.BOUND_KEEP = 40       -- beats a volume keeps once bound
V.WAIT_CAP = 12         -- beats that may wait in memory for a volume to open
V.SUBZONES = 12         -- sub-zones a volume remembers

local KINDS = {}
V.kinds = KINDS
local waiting = {}      -- key -> { id, key, mode, mapId, month, place, beats }: not yet opened
V.waiting = waiting
local cooldowns = {}    -- kind .. "|" .. cdKey -> time of the last beat

local function Now() return time and time() or 0 end
local function Seen(what, v) if ns.SelfCheckSeen then ns.SelfCheckSeen(what, v) end end

-- =========================================================
-- The kinds
-- =========================================================
-- def: pri (2 to 6, a number or fn(beat)), weighty (true or fn(beat)),
-- routine, at60, cityOk, ghostOk, instanceOk, cooldown (seconds per
-- facts.cdKey), art (a key for the pages)
function ns.RegisterBeatKind(kind, def)
    if type(kind) ~= "string" or kind == "" or type(def) ~= "table" then return false end
    KINDS[kind] = def
    return true
end

function V.Pri(beat)
    local def = KINDS[beat.kind]
    local p = def and def.pri
    if type(p) == "function" then
        local ok, v = pcall(p, beat)
        p = ok and tonumber(v) or nil
    end
    p = tonumber(p) or 3
    if beat.isEpilogue and p < 5 then p = 5 end
    if p < 2 then p = 2 elseif p > 6 then p = 6 end
    return p
end

function V.Weighty(def, beat)
    local w = def and def.weighty
    if type(w) == "function" then
        local ok, v = pcall(w, beat)
        return ok and v and true or false
    end
    return w and true or false
end

-- =========================================================
-- Where you are
-- =========================================================
function V.Level()
    return ns.SafeNum(UnitLevel and UnitLevel("player")) or 0
end

function V.Month(t) return date and date("%Y-%m", t) or "0000-00" end

function V.CurrentMap()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = ok and ns.SafeNum(map) or nil
    return (map and map > 0) and map or nil
end

-- The zone a map belongs to: the map itself when the zone table has its
-- row, else the nearest parent that has one (a cave or a town map inside a
-- zone). Returns zoneMap, row, or nil.
function V.ZoneOf(map)
    for _ = 1, 5 do
        if type(map) ~= "number" then return nil end
        local row = ns.SoloZone and ns.SoloZone(map)
        if row then return map, row end
        if not (C_Map and C_Map.GetMapInfo) then return nil end
        local ok, info = pcall(C_Map.GetMapInfo, map)
        map = ok and type(info) == "table" and ns.SafeNum(info.parentMapID) or nil
        if map == 0 then return nil end
    end
    return nil
end

function V.MapName(map)
    if C_Map and C_Map.GetMapInfo and map then
        local ok, info = pcall(C_Map.GetMapInfo, map)
        local n = ok and type(info) == "table" and ns.SafeStr(info.name) or nil
        if n and n ~= "" then return n end
    end
    local row = ns.SoloZone and ns.SoloZone(map)
    return row and row.name or nil
end

function V.SubZone()
    local s = GetSubZoneText and ns.SafeStr(GetSubZoneText()) or nil
    return (s and s ~= "") and s or nil
end

-- Your place on the map now (only while "Record the way" is on): map, x, y
local function R3(v) return math.floor(v * 1000 + 0.5) / 1000 end
function V.Pin()
    if ns.Get("recordWay") == false then return nil end
    local map = V.CurrentMap()
    if not (map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    local x, y
    if ok and type(pos) == "table" then
        if pos.GetXY then
            local okXY, px, py = pcall(pos.GetXY, pos)
            if okXY then x, y = ns.SafeNum(px), ns.SafeNum(py) end
        else
            x, y = ns.SafeNum(pos.x), ns.SafeNum(pos.y)
        end
    end
    if not (x and y) or (x == 0 and y == 0) then return map end
    return map, R3(x), R3(y)
end

function V.OnTaxi() return UnitOnTaxi and ns.SafeBool(UnitOnTaxi("player")) or false end
function V.Dead() return UnitIsDeadOrGhost and ns.SafeBool(UnitIsDeadOrGhost("player")) or false end

-- A recording that is live, not paused, and makes a book (1.4 Pass 1b: a
-- solo session never does, so My Journey keeps its moments: ns.MintsBook)
function V.Recording()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    return run ~= nil and not run.paused and (not ns.MintsBook or ns.MintsBook(run))
end

-- "pvp" or "arena" while in one, else true while in any other instance
local function Inside()
    if not IsInInstance then return false end
    local ok, inside, kind = pcall(IsInInstance)
    if not ok then return false end
    kind = ns.SafeStr(kind)
    if kind == "pvp" or kind == "arena" then return kind end
    return ns.SafeBool(inside) or false
end

-- =========================================================
-- The store
-- =========================================================
-- This character's volumes (id -> vol), or nil while it is not known
function V.Mine()
    if not (ns.Me and ns.Me()) or type(RetoldDB) ~= "table" then return nil end
    local c = ns.CharState()
    if type(c.volumes) ~= "table" then c.volumes = {} end
    return c.volumes
end

-- A test build's preview volume (tagged testPreview by its dev-only seeder):
-- the road never writes into it, never binds or folds it, and it never
-- counts as a volume of the character's own road
function V.Preview(vol) return type(vol) == "table" and vol.testPreview == true end

function V.ByKey(key)
    for _, vol in pairs(V.Mine() or {}) do
        if type(vol) == "table" and vol.key == key and not V.Preview(vol) then return vol end
    end
    return nil
end

-- The volume with the newest beat
function V.Newest()
    local best
    for _, vol in pairs(V.Mine() or {}) do
        if type(vol) == "table" and not V.Preview(vol) and (not best or (vol.lastAt or 0) > (best.lastAt or 0)) then best = vol end
    end
    return best
end

-- Every character's volumes: fn(vol, charTable, id)
function V.EachVolume(fn)
    local chars = type(RetoldDB) == "table" and type(RetoldDB.chars) == "table" and RetoldDB.chars or {}
    for _, c in pairs(chars) do
        if type(c) == "table" and type(c.volumes) == "table" then
            for id, vol in pairs(c.volumes) do
                if type(vol) == "table" then fn(vol, c, id) end
            end
        end
    end
end

function ns.VolumeOf(id)
    if id == nil then return nil end
    local mine = V.Mine()
    if mine and type(mine[id]) == "table" then return mine[id] end
    local found
    V.EachVolume(function(vol, _, vid) if vid == id then found = vol end end)
    return found
end

-- This character's volumes, oldest first
function ns.VolumesOf()
    local out = {}
    for _, vol in pairs(V.Mine() or {}) do
        if type(vol) == "table" then out[#out + 1] = vol end
    end
    table.sort(out, function(a, b) return (a.firstAt or 0) < (b.firstAt or 0) end)
    return out
end

-- The volume of the zone you stand in (or this month's, at level 60), else
-- the one with the newest beat
function ns.ActiveVolume()
    -- (a test build's preview asks to stand first while it lasts)
    for _, vol in pairs(V.Mine() or {}) do
        if V.Preview(vol) and vol.previewStand and vol.state == "active" and not vol.deleted then return vol end
    end
    local key
    if V.Level() >= 60 then
        key = "endgame:" .. V.Month(Now())
    else
        local zmap, row = V.ZoneOf(V.CurrentMap())
        if row and row.kind == "zone" then key = "zone:" .. zmap end
    end
    return (key and V.ByKey(key)) or V.Newest()
end

-- Drop the lowest-priority beats, oldest first, until `cap` remain. A beat
-- of priority 4 or more goes only once no lower one is left.
function V.Prune(vol, cap)
    local beats = vol.beats
    local dropped = 0
    while #beats > cap do
        local at, low, old = nil, 99, math.huge
        for i, b in ipairs(beats) do
            local p, t = V.Pri(b), tonumber(b.at) or 0
            if p < low or (p == low and t < old) then at, low, old = i, p, t end
        end
        table.remove(beats, at)
        dropped = dropped + 1
    end
    return dropped
end

-- The volume's running counts (1.4, ruling 580). A beat that is pruned to
-- keep the book short stays counted; a moment the player leaves out does not.
V.COUNTED = { death = "deaths", elite = "foes", rare = "foes", revenge = "foes", quest_turn = "quests", level = "levels" }
V.RES_WINDOW = 900      -- s: a raise by a stranger this soon after a death is the same fall

local function CountField(beat)
    return V.COUNTED[beat.kind] or (beat.countsDeath and "deaths") or nil
end

function V.CountBeat(vol, beat, by)
    local f = CountField(beat)
    if not f then return end
    local t = type(vol.totals) == "table" and vol.totals or {}
    vol.totals = t
    t[f] = math.max((tonumber(t[f]) or 0) + by, 0)
end

-- The counts from the beats a volume still holds (what step 50 starts from)
function V.CountOf(beats)
    local t = { deaths = 0, foes = 0, quests = 0, levels = 0 }
    for _, b in ipairs(beats or {}) do
        local f = type(b) == "table" and CountField(b) or nil
        if f then t[f] = t[f] + 1 end
    end
    return t
end

-- What a book or a log reads: the running counts, or the beats' own where a
-- volume has none yet
function V.TotalsOf(vol)
    local own = V.CountOf(vol.beats)
    local t = type(vol.totals) == "table" and vol.totals or {}
    local out = {}
    for _, k in ipairs({ "deaths", "foes", "quests", "levels" }) do
        out[k] = math.max(tonumber(t[k]) or 0, own[k])
    end
    return out
end

-- A death the game told only through the one who raised the character: if no
-- fall of this volume stands within the window before it, it counts as one
local function ResIsAFall(vol, beat)
    if beat.kind ~= "stranger" or beat.how ~= "res" then return false end
    if beat.countsDeath then return true end
    local at = tonumber(beat.at) or Now()
    for _, b in ipairs(vol.beats) do
        if b ~= beat and b.kind == "death" then
            local t = tonumber(b.at) or 0
            if t <= at and at - t <= V.RES_WINDOW then return false end
        end
    end
    return true
end

local function Copy(v, depth)
    if type(v) ~= "table" or depth > 4 then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = Copy(x, depth + 1) end
    return out
end

local function Evening(t) return ns.MetEvening and ns.MetEvening(t) or nil end

-- Put a beat into a volume (ids, visit, the volume's own facts)
function V.AddBeat(vol, beat, opts)
    if opts and opts.newVisit and not beat.isEpilogue then
        vol.visits = (vol.visits or 0) + 1
        vol.currentVisit = vol.visits
    end
    beat.id = vol.nextBeatId or 1
    vol.nextBeatId = beat.id + 1
    beat.visit = vol.currentVisit or 1
    if ResIsAFall(vol, beat) then beat.countsDeath = true end
    table.insert(vol.beats, beat)
    V.CountBeat(vol, beat, 1)
    local at = tonumber(beat.at) or Now()
    if not vol.firstAt or at < vol.firstAt then vol.firstAt = at end
    if not vol.lastAt or at > vol.lastAt then vol.lastAt = at end
    local merged = opts and opts.merged   -- a beat moved from a folded month: no second telling
    if not beat.isEpilogue then
        local lv = tonumber(beat.lv)
        if lv and lv > 0 then
            if not vol.lvFrom or lv < vol.lvFrom then vol.lvFrom = lv end
            if not vol.lvTo or lv > vol.lvTo then vol.lvTo = lv end
        end
        local e = Evening(at)
        if e and e ~= vol.lastEvening and not merged then
            vol.evenings = (vol.evenings or 0) + 1
            vol.lastEvening = e
        end
        if beat.sub then
            vol.subzones = vol.subzones or {}
            local known = false
            for _, s in ipairs(vol.subzones) do if s == beat.sub then known = true break end end
            if not known and #vol.subzones < V.SUBZONES then vol.subzones[#vol.subzones + 1] = beat.sub end
        end
    end
    vol.dirty = true
    local dropped = V.Prune(vol, V.CAP)
    ns.Debug("info", string.format("volume beat: %s in %s (visit %d%s%s%s)", beat.kind, tostring(vol.id), beat.visit,
        beat.isEpilogue and ", epilogue" or "", beat.x and ", pinned" or "", dropped > 0 and (", " .. dropped .. " pruned") or ""))
    Seen("volume beat", beat.kind)
    if not merged then ns.Notify("volumeBeat", vol, beat) end
    ns.Notify("volumeChanged", vol)
end

-- Open a waiting volume: it becomes saved, with the beats that waited
local function Open(w)
    local mine = V.Mine()
    if not mine then return nil end
    local first = w.beats[1]
    local vol = { id = w.id, key = w.key, mode = w.mode, state = "active", mapId = w.mapId, month = w.month,
        place = w.place, firstAt = first and first.at or Now(), evenings = 0, visits = 1, currentVisit = 1,
        subzones = {}, nextBeatId = 1, beats = {}, dirty = true,
        totals = { deaths = 0, foes = 0, quests = 0, levels = 0 } }
    mine[vol.id] = vol
    waiting[w.key] = nil
    if type(RetoldDB) == "table" then RetoldDB.totalSoloVolumes = (tonumber(RetoldDB.totalSoloVolumes) or 0) + 1 end
    ns.Debug("info", string.format("volume opened: %s (%s, %d waiting beats)", vol.id, vol.mode, #w.beats))
    Seen("volume opened", vol.mode)
    ns.Notify("volumeOpened", vol)
    for _, b in ipairs(w.beats) do V.AddBeat(vol, b) end
    return vol
end

-- A beat for a volume that is not open yet: it waits in memory. The first
-- volume of a character opens on its first weighty beat, later ones on a
-- weighty beat too or on their second beat of any kind (a death in a new
-- zone is never left waiting, so a logout cannot lose it). Returns the
-- volume once it opened.
local function Wait(key, spec, beat, weighty)
    local w = waiting[key]
    if not w then
        w = { key = key, mode = spec.mode, mapId = spec.mapId, month = spec.month, place = spec.place, beats = {} }
        w.id = spec.mode == "endgame" and ("V:endgame:" .. spec.month .. ":" .. tostring(beat.at))
            or ("V:" .. tostring(spec.mapId) .. ":" .. tostring(beat.at))
        waiting[key] = w
    end
    w.beats[#w.beats + 1] = beat
    w.weighty = w.weighty or weighty
    while #w.beats > V.WAIT_CAP do table.remove(w.beats, 1) end
    local first = true
    for _, vol in pairs(V.Mine() or {}) do
        if type(vol) == "table" and not V.Preview(vol) then first = false break end
    end
    if w.weighty or (not first and #w.beats >= 2) then return Open(w) end
    ns.Debug("info", string.format("volume beat waits: %s for %s (%d waiting)", beat.kind, w.id, #w.beats))
    return nil, w.id
end

-- =========================================================
-- The door
-- =========================================================
local function No(kind, why)
    Seen("volume door no", tostring(kind) .. ": " .. why)
    ns.Debug("verbose", "volume door no: " .. tostring(kind) .. ", " .. why)
    return nil, why
end

-- Which volume a beat goes to: vol (saved) or spec (a volume to open), or nil, why
local function Place(kind, def, facts, opts, lv, now)
    if opts.volumeId then
        local vol = (V.Mine() or {})[opts.volumeId]
        if not vol then return nil, nil, "no such volume" end
        return vol
    end
    local zmap, row = V.ZoneOf(opts.mapId or facts.mapId or V.CurrentMap())
    if not row then return nil, nil, "not a volume zone" end
    if row.kind == "bg" then return nil, nil, "battleground" end
    if row.kind == "city" and not def.cityOk then return nil, nil, "city" end
    if lv >= 60 then
        if V.MonthCheck then V.MonthCheck(now) end
        local month = V.Month(tonumber(facts.at) or now)
        local key = "endgame:" .. month
        return V.ByKey(key), { key = key, mode = "endgame", month = month }
    end
    if row.kind == "city" then
        local vol = V.Newest()
        if not vol then return nil, nil, "city, no volume yet" end
        return vol
    end
    local key = "zone:" .. zmap
    return V.ByKey(key), { key = key, mode = "zone", mapId = zmap, place = V.MapName(zmap) }
end

function ns.VolumeBeat(kind, facts, opts)
    opts = type(opts) == "table" and opts or {}
    local def = KINDS[kind]
    if not def then return No(kind, "unknown kind") end
    if ns.Get("soloVolumes") == false then return No(kind, "switched off") end
    if not ns.Dormant or ns.Dormant() then return No(kind, "dormant") end
    if not V.Mine() then return No(kind, "no character yet") end
    local inside = Inside()
    if inside == "pvp" or inside == "arena" then return No(kind, "battleground") end
    if inside and not def.instanceOk then return No(kind, "instance") end
    if V.OnTaxi() then return No(kind, "flight") end
    if V.Dead() and not def.ghostOk then return No(kind, "ghost") end
    if def.routine and V.Recording() then return No(kind, "recording") end
    local lv = V.Level()
    if lv >= 60 and not def.at60 then return No(kind, "level 60") end
    local now = Now()
    facts = Copy(type(facts) == "table" and facts or {}, 1)
    local cdKey = facts.cdKey
    facts.cdKey = nil
    local cd = tonumber(def.cooldown)
    local cdName = cd and cdKey ~= nil and (kind .. "|" .. tostring(cdKey)) or nil
    if cdName and cooldowns[cdName] and now - cooldowns[cdName] < cd then return No(kind, "cooldown") end

    -- a second beat in a zone just arrived in turns the arrival into a beat first
    if not opts.noArrival and V.Judge then
        local zmap = V.ZoneOf(opts.mapId or facts.mapId or V.CurrentMap())
        V.Judge(now, kind, zmap)
    end

    local vol, spec, why = Place(kind, def, facts, opts, lv, now)
    if not vol and not spec then return No(kind, why or "no place") end

    local beat = facts
    beat.kind = kind
    beat.at = tonumber(beat.at) or now
    beat.lv = tonumber(beat.lv) or (lv > 0 and lv or nil)
    if beat.sub == nil and not opts.mapId and not opts.volumeId then beat.sub = V.SubZone() end
    if beat.mapId == nil then
        if opts.mapId then
            beat.mapId = opts.mapId
        else
            beat.mapId, beat.x, beat.y = V.Pin()
        end
    end
    if ns.Get("recordWay") == false then beat.x, beat.y = nil, nil end
    beat.id, beat.visit, beat.isEpilogue = nil, nil, nil

    local weighty = V.Weighty(def, beat)
    if vol and vol.state == "bound" then
        if not weighty then return No(kind, "bound volume") end
        beat.isEpilogue = true
    end
    if cdName then cooldowns[cdName] = now end
    if vol then
        V.AddBeat(vol, beat, opts)
        return beat, vol
    end
    local opened, waitId = Wait(spec.key, spec, beat, weighty)
    if opened then return beat, opened end
    return nil, "waiting", waitId
end

-- One late line on a beat that is already kept (an emote a nearby player
-- made just after the moment). Six lines at most. Returns true when added.
function ns.VolumeAddLine(vol, beat, line)
    if type(vol) ~= "table" or type(beat) ~= "table" or type(line) ~= "table" then return false end
    if type(beat.lines) ~= "table" then beat.lines = {} end
    if #beat.lines >= 6 then return false end
    beat.lines[#beat.lines + 1] = line
    vol.dirty = true
    ns.Notify("volumeChanged", vol)
    return true
end

-- A person taken out of the moments that stay: their lines (an emote kept
-- beside a fall, say) and their place among who stood with you. fn(name)
-- says yes for the person. Returns how many lines and names went.
function ns.VolumeDropPerson(fn)
    if type(fn) ~= "function" then return 0 end
    local n = 0
    local function Yes(name) local ok, y = pcall(fn, name) return ok and y end
    local function Clean(beats)
        local gone = 0
        for _, b in ipairs(type(beats) == "table" and beats or {}) do
            if type(b) == "table" then
                if type(b.lines) == "table" then
                    for i = #b.lines, 1, -1 do
                        local l = b.lines[i]
                        if type(l) == "table" and type(l.who) == "string" and Yes(l.who) then table.remove(b.lines, i) gone = gone + 1 end
                    end
                end
                if type(b.with) == "table" then
                    for i = #b.with, 1, -1 do
                        local w = b.with[i]
                        local s = type(w) == "table" and w.name or w
                        if type(s) == "string" and Yes(s) then table.remove(b.with, i) gone = gone + 1 end
                    end
                end
            end
        end
        return gone
    end
    V.EachVolume(function(vol)
        local gone = Clean(vol.beats)
        if gone > 0 then
            n = n + gone
            vol.dirty = true
            ns.Notify("volumeChanged", vol)
        end
    end)
    for _, w in pairs(waiting) do n = n + Clean(w.beats) end
    if n > 0 then ns.Debug("info", "a forgotten person's lines and places left out: " .. n) end
    return n
end

-- The eraser: removes every beat fn(beat, vol) says yes to, from every
-- volume on the account and every waiting one. Returns how many went.
-- keepCounts: the running counts stay as they were (a person forgotten leaves
-- the fall their raise recorded counted; a moment left out lowers the count).
function ns.VolumeRemoveBeats(fn, keepCounts)
    if type(fn) ~= "function" then return 0 end
    local n = 0
    local removed = {}
    local function Sweep(beats, vol)
        local gone = 0
        for i = #beats, 1, -1 do
            local ok, yes = pcall(fn, beats[i], vol)
            if ok and yes then
                if vol then
                    if not keepCounts then V.CountBeat(vol, beats[i], -1) end
                    removed[#removed + 1] = "m:" .. tostring(vol.id) .. "#" .. tostring(beats[i].id)
                end
                table.remove(beats, i) gone = gone + 1
            end
        end
        return gone
    end
    V.EachVolume(function(vol)
        if type(vol.beats) == "table" then
            local gone = Sweep(vol.beats, vol)
            if gone > 0 then
                n = n + gone
                vol.dirty = true
                ns.Notify("volumeChanged", vol)
            end
        end
    end)
    for _, w in pairs(waiting) do n = n + Sweep(w.beats, nil) end
    if n > 0 then ns.Debug("info", "volume beats left out: " .. n) end
    -- (another volume's telling that remembered one of these moments is told anew)
    if #removed > 0 then
        local set = {}
        for _, k in ipairs(removed) do set[k] = true end
        ns.VolumeRetellCiting(function(k) return set[k] end)
    end
    return n
end

-- The memories a volume's telling cited (the narrator pass of 18 Dec): plain
-- keys only, "p:<name>" a person, "m:<volume>#<moment>" a moment of another
-- volume, "g:<score>", "s:<book>", "v:<volume>". Optional, no upgrade step.
function ns.VolumeSetCites(vol, keys)
    if type(vol) ~= "table" then return false end
    local list = {}
    for _, k in ipairs(type(keys) == "table" and keys or {}) do
        if type(k) == "string" and k ~= "" then list[#list + 1] = k end
    end
    vol.cites = #list > 0 and list or nil
    return true
end

-- Every volume whose telling cited a key fn says yes to is told anew (a
-- person forgotten, a moment left out). Returns how many.
function ns.VolumeRetellCiting(fn)
    if type(fn) ~= "function" then return 0 end
    local n = 0
    V.EachVolume(function(vol)
        if type(vol.cites) == "table" then
            local keep, hit = {}, false
            for _, k in ipairs(vol.cites) do
                local ok, yes = pcall(fn, k)
                if ok and yes then hit = true else keep[#keep + 1] = k end
            end
            if hit then
                -- (the note of what it mentioned is cleared at once; the telling is told anew)
                vol.cites = #keep > 0 and keep or nil
                vol.dirty = true
                n = n + 1
                ns.Notify("volumeChanged", vol)
            end
        end
    end)
    if n > 0 then ns.Debug("info", "volume tellings to tell anew (a memory they cited is gone): " .. n) end
    return n
end

-- "Leave this out" on a moment of the book's pages (1.4, package P2): the
-- given beats of this one volume go, and the card with them. Returns how
-- many went. (A score the moment told of stays in the character's ledger.)
function ns.VolumeLeaveOut(vol, beatIds)
    if type(vol) ~= "table" or type(beatIds) ~= "table" then return 0 end
    local want, any = {}, false
    for _, id in ipairs(beatIds) do
        if id ~= nil then want[id] = true any = true end
    end
    if not any then return 0 end
    local n = ns.VolumeRemoveBeats(function(b, v) return v == vol and type(b) == "table" and want[b.id] == true end)
    ns.Debug("info", string.format("volume %s: a moment left out, %d beats", tostring(vol.id), n))
    return n
end

-- The one kind whose facts are only place and time: the arrival
ns.RegisterBeatKind("arrive", { pri = 2, weighty = false, routine = true, at60 = false, art = "arrive" })
