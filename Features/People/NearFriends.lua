local ADDON_NAME, ns = ...

-- =========================================================
-- Near-friends (1.0): the people you met who are not companions, read
-- from the met record (MetPeople.lua) as the way into the Companions
-- book. Nothing new is recorded from the game here: only what the met
-- record already counts, and the player's own choices.
--
-- 1.0 (the author, 4 Dec): the people in your own books and runs count too
-- (Bonds.lua), and the letters come in the order of how much you shared
-- (books together first), not who you saw last.
-- The hidden bar (never shown, never worded, no numbers in Options):
--   close   on the list: a boss killed together, 10 minutes grouped, a
--           real conversation, a big trade, a gift, a duel, crafting, or
--           any book or run together
--   ready   a letter (1.0, the author 4 Dec): three different kinds of moment
--           from your runs together add up, over two evenings or more, or
--           in one evening with two big ones (Moments.lua). One ordinary
--           dungeon, a rez, a save, a boss or loot is never enough.
-- Words the player never sees: requirement, almost, score, qualified.
--
-- Each character's own (Core/Characters.lua swaps them at login):
--   RetoldDB.metPassed[key] = { at = time, evenings = evenings together
--     then (nil after step 32), permanent = true|false }
--     passed over: "Not this one" puts them aside for a while (they come
--     back after two new evenings together or one new big moment, or when
--     you meet again a month later); "Never suggest again" is for good
--   RetoldDB.metLetters = {
--     ready = { [key] = time first ready }, read = { [key] = time read },
--     remindAt = time of the last reminder, reminded = how many shown,
--     introduced = true once the first-letter note was told }
-- Data only: the Companions wall, the study table and the note listen
-- (signals metChanged and lettersChanged; "openLetters" asks the UI to
-- open the letters).
-- =========================================================

local DAY = 86400
ns.LETTER_REMIND_COUNT = 3      -- this many letters or more unread ...
ns.LETTER_REMIND_AGE = 2 * DAY  -- ... for this long, and at most once in it (1.1.0: two days, from three letters)
ns.LETTER_LINK_SHOWS = 5        -- the reminder's "don't remind me" link, the first times

ns.PASS_REST_DAYS = 30          -- "Not this one": after this long, meeting again brings them back ...
ns.PASS_REST_EVENINGS = 2       -- ... or this many new evenings together ...
ns.PASS_REST_BIG = 1            -- ... or this many new big moments (Moments.lua)

local function Now() return time and time() or 0 end

local function Passed()
    if type(RetoldDB) ~= "table" then return {} end
    RetoldDB.metPassed = type(RetoldDB.metPassed) == "table" and RetoldDB.metPassed or {}
    return RetoldDB.metPassed
end

-- One passed-over entry as a table (a bare time is from before step 32,
-- when Not this one was for good)
local function PassEntry(v)
    if type(v) == "table" then return v end
    local at = tonumber(v)
    if not at then return nil end
    return { at = at, permanent = true }
end

-- Evenings together, as the met record and the books count them
local function EveningsWith(rec, bond)
    return math.max(type(rec) == "table" and tonumber(rec.evenings) or 0, type(bond) == "table" and tonumber(bond.evenings) or 0)
end

-- Is someone still passed over? Nil when not (never passed, or put aside
-- and since come back), else "aside" (Not this one) or "never"
function ns.PassedState(key, rec, bond, now)
    local p = PassEntry(type(key) == "string" and Passed()[key])
    if not p then return nil end
    if p.permanent then return "never" end
    local at = tonumber(p.at) or 0
    if rec == nil then rec = ns.MetRecord and ns.MetRecord(key) or nil end
    if bond == nil then bond = ns.Bond and ns.Bond(key) or nil end
    -- what you shared since: new evenings, a big moment
    local nights, newEv, big = {}, 0, 0
    for _, t in ipairs(type(bond) == "table" and type(bond.times) == "table" and bond.times or {}) do
        local tat = tonumber(t.at) or 0
        if tat > at then
            local ev = ns.MetEvening(tat)
            if not nights[ev] then nights[ev] = true newEv = newEv + 1 end
            for kind in pairs(t.kinds or {}) do
                if ns.moments and ns.moments.BIG[kind] then big = big + 1 break end
            end
        end
    end
    if tonumber(p.evenings) then newEv = math.max(newEv, EveningsWith(rec, bond) - p.evenings) end
    if newEv >= ns.PASS_REST_EVENINGS or big >= ns.PASS_REST_BIG then return nil end
    -- a month on, and you met again after it
    local last = math.max(type(rec) == "table" and tonumber(rec.last) or 0, type(bond) == "table" and tonumber(bond.last) or 0)
    local rest = ns.PASS_REST_DAYS * DAY
    if (now or Now()) - at >= rest and last >= at + rest then return nil end
    return "aside"
end

local function Letters()
    if type(RetoldDB) ~= "table" then return { ready = {}, read = {} } end
    local l = type(RetoldDB.metLetters) == "table" and RetoldDB.metLetters or {}
    l.ready = type(l.ready) == "table" and l.ready or {}
    l.read = type(l.read) == "table" and l.read or {}
    RetoldDB.metLetters = l
    return l
end

-- one of your own characters is never a near-friend
local function Mine(key)
    local chars = type(RetoldDB) == "table" and type(RetoldDB.chars) == "table" and RetoldDB.chars or {}
    for name in pairs(chars) do if ns.SameCharacter(name, key) then return true end end
    return ns.SameCharacter(ns.Me and ns.Me(), key)
end

-- How close someone was: "ready" (a letter), "close" (on the list) or nil
function ns.NearFriendBar(rec)
    if type(rec) ~= "table" then return nil end
    local close = (rec.bosses or 0) > 0 or (rec.groups or 0) > 0 or (rec.talks or 0) > 0 or (rec.trades or 0) > 0
        or (rec.gifts or 0) > 0 or (rec.duels or 0) > 0 or (rec.crafts or 0) > 0 or (rec.whole or 0) > 0
    if not close then return nil end
    -- (1.0, the author 4 Dec: a letter comes only from what your runs show,
    -- Moments.lua; the met record alone puts someone on the list)
    return "close"
end

-- How close the books and runs say someone was (Bonds.lua)
function ns.BondBar(b)
    if type(b) ~= "table" then return nil end
    if ns.MomentsReady(b) then return "ready" end
    if (b.books or 0) > 0 or (b.runs or 0) > 0 or (b.evenings or 0) > 0 then return "close" end
    return nil
end

-- The account's other characters that keep someone as a companion,
-- read once per login (the other characters' walls do not change while
-- you play this one): { [name, lower] = { first names } }
local altIndex, altFor, altDb, altEpoch
local function AltIndex()
    local db = RetoldDB
    if type(db) ~= "table" then return {} end
    if altIndex and altDb == db and altFor == db.peopleOf and altEpoch == ns.charsEpoch then return altIndex end
    altIndex, altDb, altFor, altEpoch = {}, db, db.peopleOf, ns.charsEpoch
    for char, c in pairs(type(db.chars) == "table" and db.chars or {}) do
        local players = type(c) == "table" and type(c.people) == "table" and c.people.players
        if type(players) == "table" and not ns.SameCharacter(char, db.peopleOf) and not ns.SameCharacter(char, ns.Me and ns.Me()) then
            local first = tostring(ns.StripRealm and ns.StripRealm(char) or char):match("^(%S+)") or char
            for k in pairs(players) do
                local low = tostring(ns.StripRealm and ns.StripRealm(k) or k):lower()
                local list = altIndex[low] or {}
                altIndex[low] = list
                local dup = false
                for _, n in ipairs(list) do if n == first then dup = true end end
                if not dup then list[#list + 1] = first end
            end
        end
    end
    for _, list in pairs(altIndex) do table.sort(list) end
    return altIndex
end

-- Who among your other characters keeps this person as a companion: up
-- to two first names ({ "Maren" }), or nil. Read only: every wall stays
-- its own character's.
function ns.KnownByOtherChars(fullName)
    if type(fullName) ~= "string" or fullName == "" then return nil end
    local list = AltIndex()[tostring(ns.StripRealm and ns.StripRealm(fullName) or fullName):lower()]
    if not list or #list == 0 then return nil end
    return { list[1], list[2] }
end
function ns.ForgetAltIndex() altIndex = nil end

-- A met-record-shaped line for someone only your books know (the list
-- words it like any other face)
local function RecFromBond(b)
    local rec = ns.UnpackMet("") or {}
    rec.first, rec.last = b.first or 0, b.last or 0
    -- (the first and last place you were together, dungeon or road)
    local first, last
    for _, list in ipairs({ b.dungeons, b.places or {} }) do
        for _, x in ipairs(list) do
            if not first or x.at < first.at then first = x end
            if not last or x.at >= last.at then last = x end
        end
    end
    rec.firstZone = first and first.name or ""
    rec.lastZone = last and last.name or ""
    rec.classFile, rec.race, rec.level, rec.role = b.classFile or "", b.race or "", b.level or 0, b.role or ""
    rec.runs = b.runs or 0
    rec.dungeons = {}
    for _, x in ipairs(b.dungeons) do rec.dungeons[#rec.dungeons + 1] = x.name end
    rec.whole, rec.evenings = b.whole or 0, b.evenings or 0
    return rec
end
ns.RecFromBond = RecFromBond

-- What the met record alone weighs (only for the order)
local function MetWeight(rec)
    return (rec.whole or 0) * 50 + (rec.runs or 0) * 30 + (rec.bosses or 0) * 2 + (rec.evenings or 0) * 15
        + ((rec.talks or 0) + (rec.gifts or 0) + (rec.duels or 0) + (rec.trades or 0) + (rec.crafts or 0)) * 10
end

local RANK = { ready = 2, close = 1 }

-- 1.4: people of the solo road worth a letter (ns.WorldMemory), as plain facts:
-- { { name, reasons = { { how, place, foe, at } }, moments, evenings } }. Both
-- switches apply inside the lookup; nothing here is saved.
local function RoadPeople()
    local WM = ns.WorldMemory
    if not (WM and WM.NotableRoadStrangers) then return {} end
    local ok, list = pcall(WM.NotableRoadStrangers)
    return ok and type(list) == "table" and list or {}
end
-- =========================================================
-- 1.4 Pass 1b (the author's rule, 19 Dec): New Faces is only for people
-- you really played with. From the solo road that means grouped with you
-- (a short party), a real talk back and forth in say or party (two lines
-- each way, SoloStrangers' own judge), fought at your side (a save, a
-- score settled together). A wave, an emote, a buff, a raise or a sighting
-- alone keeps them in Everyone Met with no letter, no seal and no count.
-- People from your runs and books are judged by Moments.lua as before.
-- The test preview's seeded people pass by their mark.
-- =========================================================
ns.NEW_FACE_TOGETHER = { pug = true, talk = true, save = true, revenge = true }
function ns.NewFaceWorthy(r)
    if type(r) ~= "table" then return false end
    if r.preview then return true end
    for how, n in pairs(type(r.hows) == "table" and r.hows or {}) do
        if ns.NEW_FACE_TOGETHER[how] and (tonumber(n) or 0) > 0 then return true end
    end
    -- (an older list with no counts: its top reasons)
    if type(r.hows) ~= "table" then
        for _, x in ipairs(type(r.reasons) == "table" and r.reasons or {}) do
            if ns.NEW_FACE_TOGETHER[x.how] then return true end
        end
    end
    return false
end
ns.newFacesSeen = { offered = 0, kept = 0 }
function ns.NewFacesLine()
    local s = ns.newFacesSeen
    local line = string.format("new faces: offered %d, kept back %d as passers-by", s.offered or 0, s.kept or 0)
    if ns.SelfCheckNote then ns.SelfCheckNote("new faces", line) end
    return line
end

function ns.RoadStrangerOf(key)
    if type(key) ~= "string" then return nil end
    for _, r in ipairs(RoadPeople()) do
        if r.name == key or (ns.SameCharacter and ns.SameCharacter(r.name, key)) then return r end
    end
    return nil
end
-- A met-record-shaped line for someone only the road knows
local function RecFromRoad(r)
    local rec = ns.UnpackMet("") or {}
    local first, last
    for _, x in ipairs(r.reasons or {}) do
        if not first or (x.at or 0) < (first.at or 0) then first = x end
        if not last or (x.at or 0) >= (last.at or 0) then last = x end
    end
    rec.first, rec.last = first and first.at or 0, last and last.at or 0
    rec.firstZone, rec.lastZone = first and first.place or "", last and last.place or ""
    rec.evenings = r.evenings or 0
    return rec
end
ns.RecFromRoad = RecFromRoad

-- The near-friends, letters first, then the ones you shared the most with:
-- { { key, rec, bond, ready = true|false, letter = true|false, read = true|false, weight,
--     knownTo = { first names of your other characters who keep them } or nil } }
function ns.NearFriends()
    local out, at = {}, {}
    local passed, letters = Passed(), Letters()
    local suggest = ns.Get("suggestFriends")
    local function Take(key, rec, bond, road)
        if not key or Mine(key) or (ns.CompanionByName and ns.CompanionByName(key)) then return end
        if passed[key] and ns.PassedState(key, rec, bond) then return end
        local bar = ns.NearFriendBar(rec)
        local bb = ns.BondBar(bond)
        if bb and (not bar or RANK[bb] > RANK[bar]) then bar = bb end
        if road then
            -- (1.4 Pass 1b: a passer-by stays on the list, never a letter)
            if ns.NewFaceWorthy(road) then bar = "ready"
            elseif not bar then bar = "close" end
        end
        if not bar then return end
        local ready = bar == "ready"
        local e = at[key:lower()]
        if not e then
            e = { key = key }
            at[key:lower()] = e
            out[#out + 1] = e
        end
        e.rec = e.rec or rec
        e.bond = e.bond or bond
        e.road = e.road or road
        e.ready = e.ready or ready
        e.letter = e.ready and suggest and true or false
        e.read = letters.read[key] ~= nil
        e.weight = (e.rec and MetWeight(e.rec) or 0) + ns.BondWeight(e.bond) + (e.road and (e.road.moments or 0) * 20 or 0)
        e.knownTo = e.knownTo or ns.KnownByOtherChars(key)
    end
    for _, m in ipairs(ns.MetList()) do Take(m.key, m.rec, ns.Bond and ns.Bond(m.key) or nil) end
    for key, b in pairs(ns.Bonds and ns.Bonds() or {}) do
        local mk = ns.MetKey(key)
        if not (mk and at[mk:lower()]) and not at[key:lower()] then Take(key, RecFromBond(b), b) end
    end
    -- (1.4) the solo road: one more source of the same letters
    for _, r in ipairs(RoadPeople()) do
        local key = type(r.name) == "string" and (ns.MetKey and ns.MetKey(r.name) or r.name) or nil
        if key and key ~= "" then
            local mk = at[key:lower()]
            Take(key, mk and mk.rec or ns.MetRecord(key) or RecFromRoad(r), mk and mk.bond or nil, r)
        end
    end
    -- (the proof's counts: letters offered, road passers-by kept back)
    local offered, kept = 0, 0
    for _, e in ipairs(out) do
        if e.letter then offered = offered + 1
        elseif e.road and not ns.NewFaceWorthy(e.road) then kept = kept + 1 end
    end
    ns.newFacesSeen.offered, ns.newFacesSeen.kept = offered, kept
    table.sort(out, function(a, b)
        if a.letter ~= b.letter then return a.letter end
        if a.weight ~= b.weight then return a.weight > b.weight end
        if a.rec.last ~= b.rec.last then return a.rec.last > b.rec.last end
        return a.key < b.key
    end)
    return out
end

-- The letters waiting on the Companions book (none while Suggest new
-- companions is off): a list of keys, and how many are unread
-- (a test build's /retold test letter sets ns.testLetterKeys, never
-- saved: while it is set the window shows only those people, from every
-- character's books, and nothing it shows is stamped or kept)
function ns.WaitingLetters()
    local keys, unread = {}, 0
    if type(ns.testLetterKeys) == "table" then
        for i, k in ipairs(ns.testLetterKeys) do keys[i] = k end
        return keys, 0
    end
    for _, f in ipairs(ns.NearFriends()) do
        if f.letter then
            keys[#keys + 1] = f.key
            if not f.read then unread = unread + 1 end
        end
    end
    return keys, unread
end

-- Stamps when each letter first came (the reminder waits on it). Runs
-- when the met record changes and at login.
function ns.RefreshLetters()
    if not RetoldDB then return 0 end
    if ns.testLetterKeys then return 0 end
    local letters, now = Letters(), Now()
    local keys = ns.WaitingLetters()
    local waiting = {}
    for _, key in ipairs(keys) do
        waiting[key] = true
        if not letters.ready[key] then letters.ready[key] = now end
    end
    -- (someone added, passed over or forgotten takes their stamps along)
    for key in pairs(letters.ready) do if not waiting[key] then letters.ready[key] = nil letters.read[key] = nil end end
    -- (whom Not this one put aside and who has since come back is no
    -- longer passed over)
    local passed = Passed()
    for key in pairs(passed) do
        if not ns.PassedState(key) then passed[key] = nil end
    end
    if #keys > 0 and not letters.introduced then ns.TellFirstLetter(letters) end
    pcall(ns.NewFacesLine)
    ns.Notify("lettersChanged", #keys)
    return #keys
end

-- The very first letter this character gets: one quiet note says where
-- letters wait (Dev/COMPANION_COPY_1.10.md, section 5). Told once; if the
-- note is held back (combat, quiet hours) the next refresh tries again.
-- In a later Full RP telling the line reads: "Someone from the road has
-- left a mark. A letter waits on the purple book in your study."
function ns.TellFirstLetter(letters)
    letters = letters or Letters()
    if letters.introduced then return false end
    local told = ns.Tell({ kind = "firstLetter",
        say = "A letter is waiting on the purple Companions book in your Study. Someone from your travels may be worth remembering.",
        def = { head = "Letters" },
        buttons = { { label = "Open", fn = function() ns.Notify("openLetters") end } } })
    if told then letters.introduced = true end
    return told and true or false
end

-- Opening the letters window counts as read
function ns.ReadLetters()
    if ns.testLetterKeys then return end
    local letters, now = Letters(), Now()
    for _, key in ipairs((ns.WaitingLetters())) do
        if not letters.read[key] then letters.read[key] = now end
    end
    ns.Notify("lettersChanged", #(ns.WaitingLetters()))
end

-- "Not this one": gone from the list and the letters for a while (the
-- book still remembers they were in the run); with forever ("Never
-- suggest again") for good. Options brings both back.
function ns.PassOver(key, forever)
    if type(key) ~= "string" or key == "" then return false end
    local rec = ns.MetRecord and ns.MetRecord(key) or nil
    local bond = ns.Bond and ns.Bond(key) or nil
    Passed()[key] = { at = Now(), evenings = EveningsWith(rec, bond), permanent = forever and true or false }
    ns.Notify("metChanged", key)
    return true
end

function ns.NeverSuggest(key) return ns.PassOver(key, true) end

-- A new companion known only from your books takes what the books knew
-- of them (class, race, body, level), so their portrait is drawn
function ns.FillFromBond(k, key)
    local e = RetoldDB.players and RetoldDB.players[k]
    local b = ns.Bond and ns.Bond(key)
    if type(e) ~= "table" or not b then return end
    if (e.classFile or "") == "" and b.classFile then e.classFile = b.classFile end
    if (e.class or "") == "" and b.classFile and LOCALIZED_CLASS_NAMES_MALE then e.class = LOCALIZED_CLASS_NAMES_MALE[b.classFile] or e.class end
    if (e.race or "") == "" and b.race then e.race = b.race end
    if not tonumber(e.raceId) and b.raceId then e.raceId = b.raceId end
    if not tonumber(e.sex) and b.sex then e.sex = b.sex end
    if (tonumber(e.level) or 0) == 0 and b.level then e.level = tostring(b.level) end
end

-- "Accept" (1.0; was "Hang their portrait"): a near-friend becomes a companion (what you
-- met them through comes along). Returns the companion's key.
-- tags: optional list of relationship tag keys the player toggled beside
-- Accept (friend, guild, rival, family); nil leaves the automatic ones
function ns.HangPortrait(key, tags)
    if type(key) ~= "string" or key == "" or not ns.SaveOrUpdatePlayer then return nil end
    local k = ns.SaveOrUpdatePlayer(key, nil, "letter")
    if k then
        ns.FillFromBond(k, key)
        if type(tags) == "table" and ns.UpdateCompanion then ns.UpdateCompanion(k, { tags = tags }) end
        ns.Debug("info", "near-friends: " .. tostring(k) .. " hung on the wall")
        pcall(ns.RefreshLetters)
    end
    return k
end

-- Is this person in your guild (the letter's Guild tag starts on)
function ns.LetterGuildmate(key)
    local rec = ns.MetRecord and ns.MetRecord(key)
    if type(rec) ~= "table" or (rec.guild or "") == "" then return false end
    local mine = GetGuildInfo and ns.SafeStr(GetGuildInfo("player"))
    return mine ~= nil and mine ~= "" and rec.guild == mine
end

-- "Accept all N": every letter waiting at once; returns the keys added
function ns.HangAllLetters()
    local added = {}
    for _, key in ipairs((ns.WaitingLetters())) do
        local k = ns.SaveOrUpdatePlayer(key, nil, "letter")
        if k then ns.FillFromBond(k, key) added[#added + 1] = k end
    end
    if #added > 0 then
        ns.Debug("info", "near-friends: " .. #added .. " hung on the wall at once")
        pcall(ns.RefreshLetters)
    end
    return added
end

function ns.BringBack(key)
    local passed = Passed()
    if key then passed[key] = nil else for k in pairs(passed) do passed[k] = nil end end
    ns.Notify("metChanged", key)
end

-- The people passed over, newest first: { { key, at, never = true|false } }
-- (who has come back since Not this one is not on it)
function ns.PassedOver()
    local out = {}
    for key in pairs(Passed()) do
        local state = ns.PassedState(key)
        if state then
            local p = PassEntry(Passed()[key])
            out[#out + 1] = { key = key, at = tonumber(p.at) or 0, never = state == "never" }
        end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.key < b.key end)
    return out
end

-- =========================================================
-- What a letter holds, as plain facts (the Companions book words them;
-- in a later Full RP telling the level and role read in character):
-- { key, name, level, race, classFile, role, firstAt, firstZone,
--   lastAt, lastZone, ready, sex, raceId, bond (Bonds.lua, or nil),
--   knownTo (up to two of your other characters who keep them, or nil),
--   moments = { { kind = "dungeon" | "road",
--   where, at, bosses, fell (true when the record says someone fell),
--   whole } }, talks, trades, gifts, duels, crafts }
-- =========================================================
local function InRun(adv, key)
    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
        local n = type(p) == "table" and p.name or p
        if ns.SameCharacter(n, key) then return true end
    end
    return false
end

-- (a test letter reads every character's books and runs on this account)
local function AllRuns()
    local out = {}
    for _, a in ipairs(type(RetoldDB) == "table" and type(RetoldDB.adventures) == "table" and RetoldDB.adventures or {}) do
        if type(a) == "table" and not a.shared then out[#out + 1] = a end
    end
    return out
end

function ns.LetterFacts(key)
    local everyone = ns.testLetterKeys and true or nil
    local bond = ns.Bond and ns.Bond(key, everyone) or nil
    local road = ns.RoadStrangerOf(key)
    local rec = ns.MetRecord(key) or (bond and ns.RecFromBond(bond)) or (road and RecFromRoad(road))
    if not rec then return nil end
    local function Or(a, b) if a == nil or a == "" or a == 0 then return b end return a end
    local f = { key = key, name = key, level = Or(rec.level, bond and bond.level), race = Or(rec.race, bond and bond.race),
        classFile = Or(rec.classFile, bond and bond.classFile), role = Or(rec.role, bond and bond.role),
        sex = bond and bond.sex, raceId = bond and bond.raceId, bond = bond,
        firstAt = rec.first, firstZone = rec.firstZone, lastAt = rec.last, lastZone = rec.lastZone,
        ready = ns.NearFriendBar(rec) == "ready" or ns.BondBar(bond) == "ready" or (road ~= nil and ns.NewFaceWorthy(road)), road = road, talks = rec.talks, trades = rec.trades, gifts = rec.gifts,
        duels = rec.duels, crafts = rec.crafts, dungeons = rec.dungeons, moments = {},
        knownTo = ns.KnownByOtherChars(key) }
    for _, adv in ipairs(everyone and AllRuns() or (ns.MyRuns and ns.MyRuns()) or {}) do
        if InRun(adv, key) and #f.moments < 6 then
            local dungeon = adv.kind == "dungeon" or adv.kind == "raid"
            -- (true or false only when the run says how many fell:
            -- "nobody fell" is never guessed)
            local fell
            if adv.deaths ~= nil then fell = (tonumber(adv.deaths) or 0) > 0 end
            f.moments[#f.moments + 1] = {
                kind = dungeon and "dungeon" or "road",
                where = dungeon and (adv.instanceName or adv.title) or adv.zone,
                at = tonumber(adv.startTime),
                bosses = type(adv.bossKills) == "table" and #adv.bossKills or 0,
                fell = fell,
                wipes = tonumber(adv.wipes) or 0,
            }
        end
    end
    return f
end

-- =========================================================
-- The reminder (the usual note; it asks nothing): three or more letters
-- unread for two days, at most once in two days, out of combat
-- and outside instances. Its "don't remind me" link shows the first five
-- times; after that the switch stays in Options only.
-- =========================================================
local REMIND_DEF = { head = "Letters",
    dontAsk = { label = "Don't remind me about letters", key = "letterReminder", value = false,
        word = "letter reminders", where = "Options > Notifications" } }
ns.RegisterMessage("letters", REMIND_DEF)

function ns.LettersToRemind(now)
    now = now or Now()
    local letters = Letters()
    local n = 0
    for _, key in ipairs((ns.WaitingLetters())) do
        local since = tonumber(letters.ready[key])
        if not letters.read[key] and since and now - since >= ns.LETTER_REMIND_AGE then n = n + 1 end
    end
    return n
end

function ns.CheckLetterReminder()
    if not RetoldDB or not ns.Get("letterReminder") or not ns.Get("suggestFriends") then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    local _, inside = ns.InstanceKind()
    if inside then return false end
    local letters, now = Letters(), Now()
    if now - (tonumber(letters.remindAt) or 0) < ns.LETTER_REMIND_AGE then return false end
    local n = ns.LettersToRemind(now)
    if n < ns.LETTER_REMIND_COUNT then return false end
    letters.remindAt = now
    letters.reminded = (tonumber(letters.reminded) or 0) + 1
    local W = ns.NarratorWords and ns.NarratorWords()
    local count = W and W.Cap(W.Number(n)) or tostring(n)
    ns.Tell({ kind = "letters",
        say = count .. " people from your travels wait on your Companions book.",
        def = letters.reminded <= ns.LETTER_LINK_SHOWS and REMIND_DEF or { head = REMIND_DEF.head },
        buttons = { { label = "Open", fn = function() ns.Notify("openLetters") end } } })
    return true
end

ns.Listen("metChanged", function()
    if RetoldDB and not ns.refreshingLetters then
        ns.refreshingLetters = true
        pcall(ns.RefreshLetters)
        ns.refreshingLetters = nil
    end
end)
ns.Listen("setting", function(key)
    if key == "suggestFriends" and RetoldDB then ns.RefreshLetters() end
end)
