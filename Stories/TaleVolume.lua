local _, ns = ...

-- =========================================================
-- The solo book's right page (1.4, milestone 3, package D). Plain data for
-- the pages, built when asked and never saved. No sentence of the narrator's
-- lives here, only labels in the manner of TaleWorld.lua and TaleLabels.lua:
--  * ns.VolumeOverview(vol): the page's head, the pins of the little map,
--    this volume's grudges, the company met, the road's counts, the tales;
--  * ns.VolumeMoment(vol, beatIds): the detail of one card (where, the typed
--    lines, the fact rows, the foe), read from the beats alone.
-- A volume is read through its own fields only, and nothing is ever written.
-- Typed lines are kept as typed (zero censorship). With "Name other players
-- in volumes" off, a stranger shows as unnamed.
-- =========================================================
local TV = {}
ns.taleVolume = TV

-- ---------------------------------------------------------
-- Labels (one place). In character each is a line in a friend's margin.
-- ---------------------------------------------------------
-- how a stranger came into the road ("Met in a short party", "Crossed swords")
TV.HOW = { pug = "Met in a short party", duel = "A duel", trade = "A trade", gift = "A gift", craft = "A piece made for you",
    buff = "A blessing", save = "A rescue", res = "A return from death", talk = "A few words", friend = "An old friend" }
-- the order several meetings with one person are said in, weightiest first
-- ("A blessing and a few words"; one "How you met" row for the card)
TV.HOW_ORDER = { "res", "save", "duel", "gift", "craft", "trade", "buff", "talk", "pug", "friend" }
-- the world's own causes ("The ground took her")
TV.CAUSE = { fall = "A fall", falling = "A fall", drowning = "Deep water", drown = "Deep water", fatigue = "Exhaustion",
    exhaustion = "Exhaustion", fire = "Fire", lava = "Lava", slime = "Slime" }
-- how a foe is ranked ("The one with a name")
TV.FOEKIND = { mob = "A creature", elite = "An elite", rare = "A rare one", pvp = "A player" }
-- a milestone's sort ("Her own mount")
TV.MILESTONE = { mount = "A new mount", tame = "A tamed beast", mark = "Your own mark" }
-- the run behind a tale ("A dungeon", "A raid")
TV.RUNKIND = { dungeon = "A dungeon", raid = "A raid", world = "A day out" }
TV.STATE = { active = "Still being written", bound = "Bound" }
TV.WHY = { manual = "Bound by hand", level60 = "Reached level sixty", outleveled = "The road moved on", month = "The month ended",
    sixty = "Reached level sixty" }
TV.MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local TIMES = { "once", "twice", "three times", "four times", "five times", "many times" }
local function Times(n) return TIMES[math.max(1, math.min(#TIMES, tonumber(n) or 1))] end

-- ---------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------
local function Cap(s) s = tostring(s or "") return (s:gsub("^%l", string.upper)) end
local function NamesOn() return ns.Get and ns.Get("volumeStrangers") ~= false end
local function WayOn() return not (ns.Get and ns.Get("recordWay") == false) end
local function Beats(vol) return type(vol) == "table" and type(vol.beats) == "table" and vol.beats or {} end
local function Art(kind)
    local def = ns.soloVol and ns.soloVol.kinds and ns.soloVol.kinds[kind]
    return def and def.art or kind
end
local function Str(v) return type(v) == "string" and v ~= "" and v or nil end

-- The character table that holds a volume (its grudges live there)
local function OwnerOf(vol)
    local mine = ns.soloVol and ns.soloVol.Mine and ns.soloVol.Mine()
    if mine and mine[vol.id] == vol then return ns.CharState() end
    local found
    if ns.soloVol and ns.soloVol.EachVolume then
        ns.soloVol.EachVolume(function(v, c) if v == vol then found = c end end)
    end
    return found
end

-- "December" for a month volume ("YYYY-MM"), nil otherwise
function TV.MonthWord(month)
    local m = tonumber(type(month) == "string" and month:match("^%d+%-(%d%d)$") or nil)
    return m and TV.MONTHS[m] or nil
end

local function CauseLabel(c)
    c = Str(c)
    if not c then return nil end
    return TV.CAUSE[c:lower()] or Cap(c)
end

-- A stranger's shown name: nil (unnamed) when the switch is off
local function ShownName(who) return NamesOn() and Str(who) or nil end

-- The names a beat carries (strings or { name, classFile })
local function NamesOf(list)
    local out = {}
    for _, n in ipairs(type(list) == "table" and list or {}) do
        local s = type(n) == "table" and (n.name or n.who) or n
        if type(s) == "string" and s ~= "" then
            out[#out + 1] = { name = ShownName(s), class = type(n) == "table" and (n.classFile or n.class) or nil }
        end
    end
    return out
end

-- ---------------------------------------------------------
-- The overview
-- ---------------------------------------------------------
local function Head(vol)
    local word = vol.mode == "endgame" and TV.MonthWord(vol.month) or nil
    local subs = {}
    for _, s in ipairs(type(vol.subzones) == "table" and vol.subzones or {}) do subs[#subs + 1] = s end
    return {
        id = vol.id, mode = vol.mode, mapId = tonumber(vol.mapId),
        place = vol.mode == "endgame" and (word or Str(vol.month)) or Str(vol.place),
        month = vol.month, monthWord = word,
        lvFrom = vol.lvFrom, lvTo = vol.lvTo, visits = vol.visits or 0, evenings = vol.evenings or 0,
        state = vol.state or "active", stateLabel = TV.STATE[vol.state or "active"],
        why = vol.boundReason, whyLabel = vol.boundReason and (TV.WHY[vol.boundReason] or Cap(vol.boundReason)) or nil,
        reopened = vol.reopened and true or nil,
        subzones = subs, firstAt = vol.firstAt, lastAt = vol.lastAt,
    }
end

local function Pins(vol)
    local out = {}
    if not WayOn() then return out end
    for _, b in ipairs(Beats(vol)) do
        if type(b.x) == "number" and type(b.y) == "number" then
            out[#out + 1] = { beatId = b.id, kind = b.kind, art = Art(b.kind), x = b.x, y = b.y, mapId = b.mapId }
        end
    end
    return out
end

-- every death a grudge keeps (five at most, oldest first): when, where, the level, the blow
local function DeathList(g)
    local deaths = {}
    for _, d in ipairs(type(g) == "table" and type(g.deathList) == "table" and g.deathList or {}) do
        if type(d) == "table" then
            deaths[#deaths + 1] = { at = d.at, place = Str(d.sub) or Str(d.zone), zone = d.zone, lv = d.lv, blow = Str(d.blow) }
        end
    end
    while #deaths > 5 do table.remove(deaths, 1) end
    return deaths
end

-- a grudge of the volume's owner by its id
local function GrudgeById(vol, id)
    if id == nil then return nil end
    local c = OwnerOf(vol)
    for _, g in pairs(c and type(c.grudges) == "table" and c.grudges or {}) do
        if type(g) == "table" and g.id == id then return g end
    end
    return nil
end

local function GrudgeRow(g)
    local deaths = DeathList(g)
    local status = g.status
    if status ~= "open" and status ~= "unfinished" and status ~= "settled" then return nil end
    return { id = g.id, foe = g.foe, kind = g.kind or "mob", kindLabel = TV.FOEKIND[g.kind or "mob"],
        status = status, deaths = g.deaths or 0, lastDeaths = deaths, deathList = deaths, openedAt = g.openedAt, settledAt = g.settledAt,
        lvGap = g.settledLvDiff, foeLv = g.foeLv, isPlayer = g.isPlayer and true or nil, creatureId = g.creatureId }
end

local function Grudges(vol)
    local out = {}
    local c = OwnerOf(vol)
    for _, g in pairs(c and type(c.grudges) == "table" and c.grudges or {}) do
        if type(g) == "table" and g.volumeId == vol.id then
            local row = GrudgeRow(g)
            if row then out[#out + 1] = row end
        end
    end
    table.sort(out, function(a, b) return (a.openedAt or 0) < (b.openedAt or 0) or ((a.openedAt or 0) == (b.openedAt or 0) and tostring(a.id) < tostring(b.id)) end)
    return out
end

local function Company(vol)
    local strangers, friends, parties = {}, {}, {}
    for _, b in ipairs(Beats(vol)) do
        if b.kind == "stranger" then
            if b.how == "friend" then
                friends[#friends + 1] = { beatId = b.id, name = ShownName(b.who), class = b.class }
            else
                strangers[#strangers + 1] = { beatId = b.id, name = ShownName(b.who), unnamed = ShownName(b.who) == nil or nil,
                    how = b.how, howLabel = TV.HOW[b.how] or Cap(b.how), class = b.class, won = b.won }
                if b.how == "pug" then
                    parties[#parties + 1] = { beatId = b.id, members = NamesOf(b.names), secs = b.secs }
                end
            end
        end
    end
    return { strangers = strangers, friends = friends, parties = parties }
end

local function Roads(vol)
    local r = { levels = 0, errands = 0, gear = 0, closeCalls = 0, mounts = 0, pets = 0, marks = 0, elites = 0, rares = 0 }
    for _, b in ipairs(Beats(vol)) do
        local k = b.kind
        if k == "level" then r.levels = r.levels + 1
        elseif k == "quest_turn" then r.errands = r.errands + 1
        elseif k == "gear" then r.gear = r.gear + 1
        elseif k == "close_call" then r.closeCalls = r.closeCalls + 1
        elseif k == "elite" then r.elites = r.elites + 1
        elseif k == "rare" then r.rares = r.rares + 1
        elseif k == "milestone" then
            if b.how == "mount" then r.mounts = r.mounts + 1
            elseif b.how == "tame" then r.pets = r.pets + 1
            else r.marks = r.marks + 1 end
        end
    end
    r.levelsGained = (vol.lvFrom and vol.lvTo) and math.max(0, vol.lvTo - vol.lvFrom) or 0
    return r
end

local function Tales(vol)
    local out = {}
    for _, b in ipairs(Beats(vol)) do
        if b.kind == "dungeon_link" and b.storyId and ns.FindStory and ns.FindStory(b.storyId) then
            out[#out + 1] = { beatId = b.id, storyId = b.storyId, place = b.place, runKind = b.runKind,
                kindLabel = TV.RUNKIND[b.runKind or "dungeon"] }
        end
    end
    return out
end

function ns.VolumeOverview(vol)
    if type(vol) ~= "table" then return nil end
    local ok, res = pcall(function()
        return { head = Head(vol), pins = Pins(vol), grudges = Grudges(vol), company = Company(vol), roads = Roads(vol),
            tales = Tales(vol) }
    end)
    if not ok then
        ns.Debug("error", "volume overview: " .. tostring(res))
        return nil
    end
    return res
end

-- ---------------------------------------------------------
-- One card's detail
-- ---------------------------------------------------------
local function Row(rows, label, value, n)
    if value == nil or value == "" then return end
    rows[#rows + 1] = { label = label, value = tostring(value), n = n }
end

local FACTS = {}   -- kind -> fn(rows, beat, ctx)
FACTS.death = function(rows, b, ctx)
    if b.foe then Row(rows, "Fell to", b.foe) end
    local cause = CauseLabel(b.cause)
    if cause then Row(rows, "The world", cause) end
    Row(rows, "The blow", b.blow)
    if b.foeLv then Row(rows, "Its level", b.foeLv, tonumber(b.foeLv)) end
    ctx.deaths = (ctx.deaths or 0) + 1
end
FACTS.grudge = function(rows, b, ctx)
    Row(rows, "Against", b.foe)
    Row(rows, "What it is", TV.FOEKIND[b.foeKind or "mob"])
    Row(rows, "Fell to it", Times(b.deaths), tonumber(b.deaths))
    ctx.grudgeId = ctx.grudgeId or b.grudgeId
end
FACTS.revenge = function(rows, b, ctx)
    ctx.grudgeId = ctx.grudgeId or b.grudgeId
    Row(rows, "Settled with", b.foe)
    Row(rows, "Fell before", b.deaths and Times(b.deaths), tonumber(b.deaths))
    if b.lvDiff then Row(rows, "Levels since", b.lvDiff, tonumber(b.lvDiff)) end
    local with = NamesOf(b.with)
    if #with > 0 then
        local names = {}
        for _, w in ipairs(with) do names[#names + 1] = w.name or "a stranger" end
        Row(rows, "Stood with you", table.concat(names, ", "))
    elseif tonumber(b.withCount) then
        Row(rows, "Stood with you", b.withCount, tonumber(b.withCount))
    end
end
FACTS.stranger = function(rows, b, ctx)
    -- (the "How you met" row is one for the whole card, said after all its beats)
    ctx.hows = ctx.hows or {}
    ctx.hows[b.how or "talk"] = true
    Row(rows, "Who", ShownName(b.who) or "A stranger")
    Row(rows, "Class", Str(b.class) and Cap(b.class:lower()) or nil)
    if b.how == "duel" and b.won ~= nil then Row(rows, "The duel", b.won and "You won" or "They won") end
end
-- A retired piece: the item itself rides on the moment (m.item) so the page can
-- show its picture, its quality colour and the game's own tooltip. Read in
-- character, "Served 6 levels" is "it served you through six seasons of the
-- road", and "First worn in" is "you first buckled it on in the Wetlands".
FACTS.gear = function(rows, b, ctx)
    Row(rows, "Put away", b.name)
    local n = tonumber(b.levelsWorn)
    if n then Row(rows, "Served", n == 1 and "1 level" or (tostring(n) .. " levels"), n) end
    Row(rows, "Worn on", Str(b.slot) and Cap(b.slot:lower()) or nil)
    Row(rows, "First worn in", Str(b.eqZone))
    if ctx and not ctx.item and (Str(b.name) or tonumber(b.itemId)) then
        ctx.item = { id = tonumber(b.itemId), name = Str(b.name), q = tonumber(b.q), slot = Str(b.slot), eqZone = Str(b.eqZone),
            servedLevels = n, servedSecs = tonumber(b.wornSecs) }
    end
end
FACTS.level = function(rows, b) Row(rows, "Level", b.level or b.lv, tonumber(b.level or b.lv)) end
FACTS.quest_turn = function(rows, b) Row(rows, "Errand", b.title) end
FACTS.close_call = function(rows, b)
    Row(rows, "Down to", b.low and (tostring(b.low) .. "%"), tonumber(b.low))
    Row(rows, "By", Str(b.by) ~= "unknown" and Str(b.by) or nil)
end
FACTS.milestone = function(rows, b)
    Row(rows, "What", TV.MILESTONE[b.how] or Cap(b.how))
    Row(rows, "Name", b.name)
end
FACTS.dungeon_link = function(rows, b)
    Row(rows, "Place", b.place)
    Row(rows, "Kind", TV.RUNKIND[b.runKind or "dungeon"])
    if b.storyId and ns.FindStory and ns.FindStory(b.storyId) then Row(rows, "Book", b.storyId) end
end
FACTS.elite = function(rows, b)
    Row(rows, "Brought down", b.foe)
    if b.foeLv then Row(rows, "Its level", b.foeLv, tonumber(b.foeLv)) end
end
FACTS.rare = FACTS.elite
FACTS.arrive = function(rows, b) Row(rows, "Came to", b.sub) end

-- A built-in emote shows as the game sent it ("Maelis waves at you."). With
-- names off its sender is "A stranger", and a line that names anyone else
-- is not shown (the narrator pass of 18 Dec).
local function NamesAnyone(s)
    local first = true
    for w in tostring(s or ""):gmatch("%a[%w']*") do
        if not first and w:match("^%u") and w ~= "I" then return true end
        first = false
    end
    return false
end
local function Shown(l, b)
    if l.ch ~= "Emote" or l.emoteKind ~= "standard" or NamesOn() then return l.text end
    if l.mine then return not NamesAnyone(l.text) and l.text or nil end
    local full = Str(l.who) or Str(b.who)
    full = full and (ns.StripRealm and ns.StripRealm(full) or full) or nil
    for _, n in ipairs(full and { full, full:match("^(%S+)") } or {}) do
        if l.text:sub(1, #n + 1) == n .. " " then
            local rest = l.text:sub(#n + 2)
            return not NamesAnyone("x " .. rest) and ("A stranger " .. rest) or nil
        end
    end
    return nil
end

local function Voices(b, out)
    -- (1.4: a talk's lines, and on any moment an emote made nearby just before or after it)
    local talk = b.kind == "stranger"
    if type(b.lines) == "table" then
        for _, l in ipairs(b.lines) do
            -- (a whisper is never kept, an out-of-character line never shown)
            if type(l) == "table" and (talk or l.reactive) and type(l.text) == "string" and l.text ~= "" and l.ch ~= "Whisper"
                and not (ns.IsOocText and ns.IsOocText(l.text)) then
                local text = Shown(l, b)
                if not text then
                    -- (left out: it would name someone)
                elseif l.mine then
                    out[#out + 1] = { mine = true, ch = l.ch, emoteKind = l.emoteKind, text = text, at = l.at }
                else
                    out[#out + 1] = { who = ShownName(l.who), ch = l.ch, emoteKind = l.emoteKind, text = text, reactive = l.reactive,
                        class = talk and b.class or nil, at = l.at }
                end
            end
        end
    end
    if b.kind == "milestone" and b.how == "mark" and Str(b.text) then
        out[#out + 1] = { mine = true, ch = "mark", text = b.text, at = b.at }
    end
end

function ns.VolumeMoment(vol, beatIds)
    if type(vol) ~= "table" or type(beatIds) ~= "table" then return nil end
    local ok, res = pcall(function()
        local byId = {}
        for _, b in ipairs(Beats(vol)) do byId[b.id] = b end
        local beats = {}
        for _, id in ipairs(beatIds) do if byId[id] then beats[#beats + 1] = byId[id] end end
        if #beats == 0 then return nil end
        local first = beats[1]
        local m = { beatIds = {}, where = { visit = first.visit, lv = first.lv, sub = first.sub, at = first.at, mapId = first.mapId },
            voices = {}, facts = {} }
        for _, b in ipairs(beats) do m.beatIds[#m.beatIds + 1] = b.id end
        if WayOn() then
            for _, b in ipairs(beats) do
                if type(b.x) == "number" and type(b.y) == "number" then m.pin = { mapId = b.mapId, x = b.x, y = b.y } break end
            end
        end
        local ctx = {}
        for _, b in ipairs(beats) do
            Voices(b, m.voices)
            local fn = FACTS[b.kind]
            if fn then fn(m.facts, b, ctx) end
            -- a stranger's look for their likeness (class, race, sex as the beat kept them)
            if not m.stranger and b.kind == "stranger" and (b.race or b.class) then
                m.stranger = { name = ShownName(b.who), class = b.class, race = tonumber(b.race) or b.race, sex = tonumber(b.sex) }
            end
            if not m.foe and Str(b.foe) then
                m.foe = { name = b.foe, creatureId = b.creatureId, isPlayer = b.isPlayer and true or nil, kind = b.foeKind }
            end
        end
        m.item = ctx.item
        -- how you met, once for the card ("A blessing and a few words")
        if ctx.hows then
            local said = {}
            for _, how in ipairs(TV.HOW_ORDER) do
                if ctx.hows[how] then said[#said + 1] = TV.HOW[how] end
            end
            for how in pairs(ctx.hows) do
                if not TV.HOW[how] then said[#said + 1] = Cap(how) end
            end
            for i = 2, #said do said[i] = said[i]:gsub("^%u", string.lower) end
            local text = said[1]
            if #said == 2 then text = said[1] .. " and " .. said[2]
            elseif #said > 2 then text = table.concat(said, ", ", 1, #said - 1) .. " and " .. said[#said] end
            if text then table.insert(m.facts, 1, { label = "How you met", value = text }) end
        end
        -- a grudge's moment: every death it keeps (blow, level, place), as rows and as a list
        local g = GrudgeById(vol, ctx.grudgeId)
        if g then
            m.grudgeId = g.id
            m.deathList = DeathList(g)
            for _, d in ipairs(m.deathList) do
                local parts = {}
                if d.blow then parts[#parts + 1] = d.blow end
                if d.lv then parts[#parts + 1] = "level " .. tostring(d.lv) end
                if d.place then parts[#parts + 1] = d.place end
                if #parts > 0 then m.facts[#m.facts + 1] = { label = "A fall", value = table.concat(parts, ", "), n = tonumber(d.lv) } end
            end
        end
        -- how many times this card's foe brought you down
        if ctx.deaths and ctx.deaths > 1 then
            table.insert(m.facts, 1, { label = "Fell here", value = Times(ctx.deaths), n = ctx.deaths })
        end
        -- one row per fact: a card of several beats says a thing once (the foe
        -- of a fall is not named again as the foe of the score it opened, and
        -- the count of a score gives way to the falls of this very card)
        local seen, fellTo, out = {}, nil, {}
        for _, r in ipairs(m.facts) do
            if r.label == "Fell to" then fellTo = r.value end
        end
        local fellHere = ctx.deaths and ctx.deaths > 1
        for _, r in ipairs(m.facts) do
            local key = tostring(r.label) .. "\0" .. tostring(r.value)
            local again = (seen[key] and r.label ~= "A fall")
                or (r.label == "Against" and fellTo ~= nil and r.value == fellTo)
                or (r.label == "Fell to it" and fellHere)
                -- (a grudge's list of falls says each blow and level already)
                or (m.deathList and #m.deathList > 0 and (r.label == "The blow" or r.label == "Its level"))
            if not again then
                seen[key] = true
                out[#out + 1] = r
            end
        end
        m.facts = out
        return m
    end)
    if not ok then
        ns.Debug("error", "volume moment: " .. tostring(res))
        return nil
    end
    return res
end
