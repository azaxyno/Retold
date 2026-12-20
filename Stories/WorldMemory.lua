-- The world memory (1.4, narrator pass): what a character's earlier volumes,
-- grudges, books and companions already know, asked as plain read-only
-- lookups. Nothing here words anything, saves anything or names a window:
-- the solo narrator and the companion pages ask, and say it their way.
--
-- Rules every lookup keeps:
--  * backward only: a lookup that takes `beforeAt` sees only what happened
--    before it, so an old volume told again never knows a later one;
--  * other players' names leave only while opts.names is not false (it
--    follows "Name other players in volumes" when the caller says nothing):
--    with names off a person's history is nil, a book's companions are an
--    empty list and an enemy player's grudge has no foe; places and
--    creatures stay;
--  * a missing book, a forgotten person or a removed beat is never an
--    error, only nil or less;
--  * people are matched by their whole name (the realm taken off), never by
--    a first name alone.
-- One index per character is built when first asked and dropped when a
-- volume, a book, a grudge or a companion changes.
local ADDON, ns = ...

local W = {}
ns.WorldMemory = W

W.ROAD_WEIGHT = { revenge = 5, res = 5, save = 5, duel = 3, gift = 3, trade = 3, craft = 3, friend = 3, buff = 2, pug = 2, talk = 1 }
W.HIGH_BOND = { revenge = true, res = true, save = true }

local cache = {}   -- [charKey] = { stamp, persons, vols }

local function Num(v) return tonumber(v) or 0 end

local function NamesOn(opts)
    if type(opts) == "table" and opts.names ~= nil then return opts.names ~= false end
    return not ns.Get or ns.Get("volumeStrangers") ~= false
end

local function CharKey(charKey)
    if type(charKey) == "string" and charKey ~= "" then return charKey end
    return ns.MyCharKey and ns.MyCharKey() or nil
end

local function CharOf(charKey)
    local chars = type(RetoldDB) == "table" and type(RetoldDB.chars) == "table" and RetoldDB.chars or nil
    local key = CharKey(charKey)
    if not (chars and key) then return nil, key end
    if type(chars[key]) == "table" then return chars[key], key end
    for k, c in pairs(chars) do
        if type(c) == "table" and ns.SameCharacter and ns.SameCharacter(k, key) then return c, k end
    end
    return nil, key
end

-- The whole name with the realm and any honor rank off, lowercase
local function NameKey(name)
    if type(name) ~= "string" or name == "" then return nil end
    local s = ns.StripRealm and ns.StripRealm(name) or name
    if s and ns.StripHonorRank then s = ns.StripHonorRank(s) end
    if type(s) ~= "string" or s == "" then return nil end
    return s:lower(), s
end

local function EveningOf(at)
    if ns.MetEvening then return ns.MetEvening(at) end
    return math.floor(Num(at) / 86400)
end

-- Every name a stranger beat holds (`own`: only the people of the moment
-- itself, never a passer-by whose emote was kept beside it)
local function BeatNames(b, own)
    local out = {}
    if type(b.who) == "string" then out[#out + 1] = b.who end
    for _, n in ipairs(type(b.names) == "table" and b.names or {}) do
        local s = type(n) == "table" and n.name or n
        if type(s) == "string" then out[#out + 1] = s end
    end
    for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do
        if type(l) == "table" and type(l.who) == "string" and not (own and l.reactive) then out[#out + 1] = l.who end
    end
    return out
end

local function WithNames(b)
    local out = {}
    for _, w in ipairs(type(b.with) == "table" and b.with or {}) do
        local s = type(w) == "table" and w.name or w
        if type(s) == "string" then out[#out + 1] = s end
    end
    return out
end

-- What changed, cheap to read (catches a change no signal told)
local function Stamp(c)
    local parts = {}
    for id, vol in pairs(type(c.volumes) == "table" and c.volumes or {}) do
        if type(vol) == "table" then
            parts[#parts + 1] = tostring(id) .. "/" .. #(type(vol.beats) == "table" and vol.beats or {}) .. "/" .. tostring(vol.nextBeatId) .. "/" .. tostring(vol.lastAt)
        end
    end
    table.sort(parts)
    local g, gn = 0, 0
    for _, x in pairs(type(c.grudges) == "table" and c.grudges or {}) do
        if type(x) == "table" then gn = gn + 1 g = g + Num(x.deaths) + Num(x.settledAt) + Num(x.openedAt) end
    end
    return table.concat(parts, ";") .. "|" .. gn .. ":" .. g
end

local function AddMoment(persons, name, m)
    local low, shown = NameKey(name)
    if not low then return end
    local p = persons[low]
    if not p then p = { name = shown, moments = {}, seen = {} } persons[low] = p end
    local dup = tostring(m.volId) .. ":" .. tostring(m.beatId)
    if p.seen[dup] then return end
    p.seen[dup] = true
    p.moments[#p.moments + 1] = m
end

local function Build(c)
    local idx = { stamp = Stamp(c), persons = {}, vols = {} }
    for id, vol in pairs(type(c.volumes) == "table" and c.volumes or {}) do
        if type(vol) == "table" then
            idx.vols[#idx.vols + 1] = vol
            for _, b in ipairs(type(vol.beats) == "table" and vol.beats or {}) do
                if type(b) == "table" and Num(b.at) > 0 then
                    -- (a month's volume has no one place: its moments name none,
                    -- never the month's "2026-12")
                    local place = vol.mode ~= "endgame" and type(vol.place) == "string" and vol.place ~= "" and vol.place or nil
                    local quoted = false
                    for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do
                        if type(l) == "table" and type(l.text) == "string" and l.text ~= "" then quoted = true end
                    end
                    if b.kind == "stranger" then
                        local m = { volId = vol.id or id, beatId = b.id, at = Num(b.at), place = place, sub = b.sub, how = b.how, quoted = quoted, mapId = vol.mapId,
                            preview = (vol.testPreview or b.testPreview) and true or nil }
                        for _, n in ipairs(BeatNames(b, true)) do
                            if not (ns.soloStrangers and ns.soloStrangers.IsMe and ns.soloStrangers.IsMe(n)) then AddMoment(idx.persons, n, m) end
                        end
                    elseif b.kind == "revenge" then
                        local m = { volId = vol.id or id, beatId = b.id, at = Num(b.at), place = place, sub = b.sub, how = "revenge", foe = b.foe, quoted = false, mapId = vol.mapId }
                        for _, n in ipairs(WithNames(b)) do AddMoment(idx.persons, n, m) end
                    end
                end
            end
        end
    end
    table.sort(idx.vols, function(a, b) return Num(a.firstAt) < Num(b.firstAt) end)
    ns.Debug("verbose", string.format("world memory index: %d volumes, %d people", #idx.vols, (function() local n = 0 for _ in pairs(idx.persons) do n = n + 1 end return n end)()))
    return idx
end

local function Index(charKey)
    local c, key = CharOf(charKey)
    if not c then return nil end
    local have = cache[key]
    local stamp = Stamp(c)
    if have and have.stamp == stamp then return have, c end
    have = Build(c)
    cache[key] = have
    return have, c
end

function W.Forget() cache = {} end

for _, sig in ipairs({ "volumeChanged", "volumeBeat", "volumeBound", "storyDeleted", "storyAdded", "personForgotten", "metForgotten",
    "grudgeOpened", "grudgeSettled", "companionChanged", "companionRemoved", "companionRestored" }) do
    ns.Listen(sig, W.Forget)
end

-- opts.excludeVolId alone leaves out a whole volume; with excludeBeatId, that one moment
local function Excluded(m, opts)
    if type(opts) ~= "table" then return false end
    if opts.excludeBeatId ~= nil then
        return m.beatId == opts.excludeBeatId and (opts.excludeVolId == nil or m.volId == opts.excludeVolId)
    end
    return opts.excludeVolId ~= nil and m.volId == opts.excludeVolId
end

local function Heaviest(moments, beforeAt, opts)
    local best
    for _, m in ipairs(moments) do
        if Num(m.at) < beforeAt and not Excluded(m, opts) then
            local w = W.ROAD_WEIGHT[m.how] or 1
            if not best or w > best.w or (w == best.w and m.at > best.m.at) then best = { w = w, m = m } end
        end
    end
    return best and best.m or nil
end

-- Someone met before: what you shared, from the road and from the books
function W.PersonHistory(charKey, personName, beforeAt, opts)
    if not NamesOn(opts) then return nil end
    local low = NameKey(personName)
    if not low then return nil end
    beforeAt = Num(beforeAt) > 0 and Num(beforeAt) or math.huge
    local idx = Index(charKey)
    local p = idx and idx.persons[low]
    local prior, count = nil, 0
    if p then
        prior = Heaviest(p.moments, beforeAt, opts)
        for _, m in ipairs(p.moments) do
            if Num(m.at) < beforeAt and not Excluded(m, opts) then count = count + 1 end
        end
    end
    local shared, last = {}, nil
    local ck = ns.CompanionByName and ns.CompanionByName(personName) or nil
    local bond = ck and ns.Bond and ns.Bond(ck) or nil
    if type(bond) == "table" then
        for _, d in ipairs(type(bond.dungeons) == "table" and bond.dungeons or {}) do
            if type(d) == "table" and type(d.name) == "string" and Num(d.at) < beforeAt then
                shared[#shared + 1] = d.name
                last = d.name
            end
        end
    end
    if not prior and #shared == 0 then return nil end
    return {
        isCompanion = ck ~= nil and (#shared > 0 or prior == nil),
        sharedDungeons = shared,
        lastDungeon = last,
        priorRoadZone = prior and prior.place or nil,
        priorRoadHow = prior and prior.how or nil,
        priorRoadFoe = prior and prior.foe or nil,
        priorRoadAt = prior and prior.at or nil,
        priorVolId = prior and prior.volId or nil,
        priorBeatId = prior and prior.beatId or nil,
        metCount = count,
    }
end

-- The foe's name; an enemy player's only while other players may be named
local function FoeOf(g, opts)
    if g.isPlayer == true and not NamesOn(opts) then return nil end
    return g.foe
end

-- A grudge by its ledger key or by the id its moments carry ("G:<key>:<time>";
-- a settled one moves to "<key>#<time>" in the ledger, its id stays)
function W.Grudge(charKey, grudgeId)
    local c = CharOf(charKey)
    if not (c and type(c.grudges) == "table") or grudgeId == nil then return nil end
    if type(c.grudges[grudgeId]) == "table" then return c.grudges[grudgeId], grudgeId end
    for k, g in pairs(c.grudges) do
        if type(g) == "table" and g.id == grudgeId then return g, k end
    end
    return nil
end

-- Where a grudge began: the zone of its first fall. The ledger's own zone is
-- the last fall's; the first is in deathList while it still holds it (the
-- last five), else in the volume its grudge moment went to.
local function FirstZone(c, g)
    local first = Num(g.firstAt)
    for _, d in ipairs(type(g.deathList) == "table" and g.deathList or {}) do
        if type(d) == "table" and first > 0 and Num(d.at) == first and type(d.zone) == "string" and d.zone ~= "" then return d.zone, d.sub end
    end
    local vol = g.volumeId ~= nil and type(c.volumes) == "table" and c.volumes[g.volumeId] or nil
    if type(vol) == "table" and vol.mode ~= "endgame" and type(vol.place) == "string" and vol.place ~= "" then return vol.place, nil end
    return g.zone, g.sub
end

-- Where a grudge began, and how it stood (grudgeId: the ledger key or the id)
function W.GrudgeOrigin(charKey, grudgeId, beforeAt, opts)
    local c = CharOf(charKey)
    local g = W.Grudge(charKey, grudgeId)
    if type(g) ~= "table" then return nil end
    beforeAt = Num(beforeAt) > 0 and Num(beforeAt) or math.huge
    local first = Num(g.firstAt) > 0 and Num(g.firstAt) or Num(g.openedAt)
    if first <= 0 or first >= beforeAt then return nil end
    local isPlayer = g.isPlayer == true
    local originZone, originSub = FirstZone(c, g)
    local deaths = Num(g.deaths)
    local list = type(g.deathList) == "table" and g.deathList or {}
    if #list > 0 then
        local n = 0
        for _, d in ipairs(list) do if type(d) == "table" and Num(d.at) < beforeAt then n = n + 1 end end
        if n > 0 and n < deaths then deaths = n end
    end
    return {
        foe = FoeOf(g, opts),
        isPlayer = isPlayer,
        zone = originZone, sub = originSub, lastZone = g.zone,
        deaths = deaths, playerLv = g.playerLv, firstAt = first,
    }
end

-- Grudges still waiting in a place at a given time
function W.OpenGrudgesIn(charKey, zone, beforeAt, opts)
    local out = {}
    local c = CharOf(charKey)
    if not c or type(c.grudges) ~= "table" or type(zone) ~= "string" then return out end
    beforeAt = Num(beforeAt) > 0 and Num(beforeAt) or math.huge
    local want = zone:lower()
    for id, g in pairs(c.grudges) do
        if type(g) == "table" and type(g.zone) == "string" and g.zone:lower() == want and Num(g.openedAt) > 0 and Num(g.openedAt) < beforeAt
            and (Num(g.settledAt) == 0 or Num(g.settledAt) >= beforeAt) then
            local isPlayer = g.isPlayer == true
            out[#out + 1] = {
                id = id, gid = g.id, foe = FoeOf(g, opts), isPlayer = isPlayer,
                zone = g.zone, sub = g.sub, deaths = Num(g.deaths), openedAt = Num(g.openedAt),
            }
        end
    end
    table.sort(out, function(a, b) return a.openedAt < b.openedAt end)
    return out
end

-- The volume walked just before this one (nil when that was a month's book)
function W.PreviousVolume(charKey, vol, beforeAt)
    if type(vol) ~= "table" then return nil end
    local idx = Index(charKey)
    if not idx then return nil end
    beforeAt = Num(beforeAt) > 0 and Num(beforeAt) or Num(vol.firstAt)
    if beforeAt <= 0 then return nil end
    local best, bestAt
    for _, other in ipairs(idx.vols) do
        if other.id ~= vol.id then
            local at = 0
            for _, b in ipairs(type(other.beats) == "table" and other.beats or {}) do
                local t = type(b) == "table" and Num(b.at) or 0
                if t < beforeAt and t > at then at = t end
            end
            if at > 0 and (not bestAt or at > bestAt) then best, bestAt = other, at end
        end
    end
    if not best or best.mode == "endgame" or type(best.month) == "string" and not best.mapId then return nil end
    return { volId = best.id, place = best.place, mode = best.mode }
end

-- A dungeon or raid book: what was told, as plain facts
function W.LinkedStorySummary(storyId, opts)
    local st = storyId ~= nil and ns.FindStory and ns.FindStory(storyId) or nil
    if type(st) ~= "table" then return nil end
    local info = ns.GetBookInfo and ns.GetBookInfo(st) or nil
    if type(info) ~= "table" then return nil end
    local place = info.instance ~= "" and info.instance or st.instanceName or st.zone
    if type(place) ~= "string" or place == "" then return nil end
    local names = {}
    if NamesOn(opts) and type(info.party) == "string" then
        for n in info.party:gmatch("[^,]+") do
            n = n:match("^%s*(.-)%s*$")
            if n ~= "" and not (ns.IsMyCharacter and ns.IsMyCharacter(n)) and not (ns.Me and ns.Me() and n == ns.Me()) then names[#names + 1] = n end
        end
    end
    return { place = place, companions = names, deaths = Num(info.deaths), wipes = Num(info.wipes), bosses = Num(info.kills) }
end

-- A companion's moments on the solo road, weightiest first picked, newest first listed
function W.CompanionRoadMoments(charKey, personName, limit, opts)
    local out = {}
    if not NamesOn(opts) then return out end
    local low = NameKey(personName)
    local idx = low and Index(charKey) or nil
    local p = idx and idx.persons[low]
    if not p then return out end
    local picked = {}
    for _, m in ipairs(p.moments) do picked[#picked + 1] = m end
    table.sort(picked, function(a, b)
        local wa, wb = W.ROAD_WEIGHT[a.how] or 1, W.ROAD_WEIGHT[b.how] or 1
        if wa ~= wb then return wa > wb end
        return a.at > b.at
    end)
    limit = math.max(1, math.floor(Num(limit) > 0 and Num(limit) or 5))
    while #picked > limit do table.remove(picked) end
    table.sort(picked, function(a, b) return a.at > b.at end)
    for _, m in ipairs(picked) do
        out[#out + 1] = { volId = m.volId, beatId = m.beatId, place = m.place, sub = m.sub, how = m.how, foe = m.foe, at = m.at }
    end
    return out
end

-- (1.4.0, Recall 2.0, A-Q1) the solo road's own memories: the moments of
-- one volume a memory may tell, as plain facts. Each is keyed by the
-- volume's id and the beat's id. `tag` says what it was:
--   grudge  a grudge settled: foe (nil for an enemy player while names are
--           off), many (it had brought you down more than once), with (the
--           first who stood with you, names on only)
--   raise   someone raised you;  save   someone pulled you back from the edge
--   duel    a duel: won true | false | nil (not known)
--   emote   a fall a passer-by answered with an emote (their name only)
--   gear    a piece put away after long service: item, from (the zone it was
--           first worn in; required)
--   mount   the character's first mount (its name when the game gave one)
--   close   a close call: by "potion" | "heal" | nil
-- `who` is a person's full name, never there while names are off; `named`
-- says a person stood in the moment (so the caller can say "a stranger").
-- A month's volume (no one place) gives none: a memory always says where.
-- Only beats before `beforeAt` (default: all).
W.SOLO_TAGS = { "grudge", "raise", "save", "duel", "emote", "gear", "mount", "close", "buff", "gift", "trade" }

local function FirstMountAt(c)
    local first
    for _, vol in pairs(type(c.volumes) == "table" and c.volumes or {}) do
        if type(vol) == "table" and not vol.deleted then
            for _, b in ipairs(type(vol.beats) == "table" and vol.beats or {}) do
                if type(b) == "table" and b.kind == "milestone" and b.how == "mount" and Num(b.at) > 0 then
                    if not first or Num(b.at) < first then first = Num(b.at) end
                end
            end
        end
    end
    return first
end

local function Reactive(b)
    for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do
        if type(l) == "table" and l.reactive and type(l.who) == "string" and l.who ~= "" then return l end
    end
    return nil
end

local function IsMe(name)
    return ns.soloStrangers and ns.soloStrangers.IsMe and ns.soloStrangers.IsMe(name) or false
end

function W.SoloMoments(charKey, volId, beforeAt, opts)
    local out = {}
    local c = CharOf(charKey)
    local vol = c and type(c.volumes) == "table" and volId ~= nil and c.volumes[volId] or nil
    if type(vol) ~= "table" or vol.deleted or vol.mode == "endgame" then return out end
    local place = type(vol.place) == "string" and vol.place ~= "" and vol.place or nil
    if not place then return out end
    beforeAt = Num(beforeAt) > 0 and Num(beforeAt) or math.huge
    local names = NamesOn(opts)
    local firstMount = FirstMountAt(c)
    for _, b in ipairs(type(vol.beats) == "table" and vol.beats or {}) do
        local at = type(b) == "table" and Num(b.at) or 0
        if at > 0 and at < beforeAt then
            local m
            if b.kind == "revenge" then
                local g = { foe = b.foe, isPlayer = b.isPlayer }
                local with = names and WithNames(b)[1] or nil
                m = { tag = "grudge", foe = FoeOf(g, opts), isPlayer = b.isPlayer == true, foeKind = b.foeKind,
                    many = Num(b.deaths) >= 2 or nil, who = with, named = with ~= nil }
            elseif b.kind == "stranger" and (b.how == "res" or b.how == "save" or b.how == "duel") then
                local who = type(b.who) == "string" and b.who ~= "" and not IsMe(b.who) and b.who or nil
                m = { tag = (b.how == "res" and "raise") or b.how, who = names and who or nil, named = who ~= nil }
                if b.how == "duel" then
                    if not who then m = nil
                    elseif b.won ~= nil then m.won = b.won and true or false end
                end
            elseif b.kind == "stranger" and (b.how == "buff" or b.how == "gift" or b.how == "trade") then
                -- (1.4, Round C) a stranger's blessing, a gift, a trade: who, and
                -- for a blessing the spell (nobody in names-off mode)
                local who = type(b.who) == "string" and b.who ~= "" and not IsMe(b.who) and b.who or nil
                m = { tag = b.how, who = names and who or nil, named = who ~= nil,
                    spellId = b.how == "buff" and Num(b.spellId) > 0 and Num(b.spellId) or nil }
            elseif b.kind == "death" then
                local l = Reactive(b)
                if l and not IsMe(l.who) then m = { tag = "emote", who = names and l.who or nil, named = true, line = l } end
            elseif b.kind == "gear" then
                local from = type(b.eqZone) == "string" and b.eqZone ~= "" and b.eqZone or nil
                local item = type(b.name) == "string" and b.name ~= "" and b.name or nil
                if from and item then m = { tag = "gear", item = item, from = from, levels = Num(b.levelsWorn) > 0 and Num(b.levelsWorn) or nil } end
            elseif b.kind == "milestone" and b.how == "mount" then
                if firstMount and at == firstMount then
                    m = { tag = "mount", mount = type(b.name) == "string" and b.name ~= "" and b.name or nil }
                end
            elseif b.kind == "close_call" then
                m = { tag = "close", by = (b.by == "potion" or b.by == "heal") and b.by or nil }
            end
            if m then
                m.volId, m.beatId, m.at, m.place, m.sub = vol.id or volId, b.id, at, place, b.sub
                out[#out + 1] = m
            end
        end
    end
    return out
end

-- People of the road worth a letter: not companions, not passed over
function W.NotableRoadStrangers(charKey, opts)
    local out = {}
    if not NamesOn(opts) or (ns.Get and ns.Get("soloVolumes") == false) then return out end
    local idx = Index(charKey)
    if not idx then return out end
    for _, p in pairs(idx.persons) do
        local skip = (ns.CompanionByName and ns.CompanionByName(p.name)) ~= nil
        -- (passed over: the letters' own key for that person)
        local mk = ns.MetKey and ns.MetKey(p.name) or p.name
        if not skip and ns.PassedState and (ns.PassedState(mk) or (mk ~= p.name and ns.PassedState(p.name))) then skip = true end
        if not skip and #p.moments > 0 then
            local evenings, places, nEv, nPl, high = {}, {}, 0, 0, false
            for _, m in ipairs(p.moments) do
                local ev = EveningOf(m.at)
                if not evenings[ev] then evenings[ev] = true nEv = nEv + 1 end
                local pl = tostring(m.place or "")
                if not places[pl] then places[pl] = true nPl = nPl + 1 end
                if W.HIGH_BOND[m.how] then high = true end
            end
            local many = #p.moments >= 2 and (nEv >= 2 or nPl >= 2)
            local weighty = false
            if high then
                if #p.moments >= 2 then weighty = true
                else weighty = p.moments[1].quoted == true end
            end
            if many or weighty then
                local reasons = {}
                local sorted = {}
                for _, m in ipairs(p.moments) do sorted[#sorted + 1] = m end
                table.sort(sorted, function(a, b)
                    local wa, wb = W.ROAD_WEIGHT[a.how] or 1, W.ROAD_WEIGHT[b.how] or 1
                    if wa ~= wb then return wa > wb end
                    return a.at > b.at
                end)
                for i = 1, math.min(3, #sorted) do
                    local m = sorted[i]
                    reasons[#reasons + 1] = { how = m.how, place = m.place, foe = m.foe, at = m.at }
                end
                -- (1.4 Pass 1b: every kind of moment, counted, for the New Faces
                -- threshold in Features/People/NearFriends.lua; preview = the test
                -- preview's seeded people)
                local hows, preview = {}, nil
                for _, m in ipairs(p.moments) do
                    if m.how then hows[m.how] = (hows[m.how] or 0) + 1 end
                    if m.preview then preview = true end
                end
                out[#out + 1] = { name = p.name, reasons = reasons, moments = #p.moments, evenings = nEv, hows = hows, preview = preview }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.moments ~= b.moments then return a.moments > b.moments end
        return a.name < b.name
    end)
    return out
end
