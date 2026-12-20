-- Retold - NarratorVolumeBook.lua (1.4, Solo Living Volumes)
-- The full telling of a living volume ("Read full book"): one short chapter a
-- visit (a month's volume: one an evening), made of the cards' sentences read
-- as prose and saved through ns.SetVolumeStory with the cards as its scenes.
-- Split out of Stories/NarratorVolume.lua with no change of output; the cards
-- and the shared helpers stay there (fields of ns.narratorVolume).
--   ns.BuildVolumeBook(vol)      -> ok, storyId
--   ns.VolumeBookFresh(vol)      -> storyId (builds only when needed)
--   ns.VolumeMomentsSince(vol)   -> moments added since the owner's own telling
local _, ns = ...
local VN = ns.narratorVolume

local C, GOLD, MUTED = VN.C, VN.GOLD, VN.MUTED
local Fill, Slots, Has, PlaceOf = VN.Fill, VN.Slots, VN.Has, VN.PlaceOf
local function Words() return ns.NarratorWords() end
local function Cap(s) return Words().Cap(s) end

-- =========================================================
-- The book: one short chapter a visit (a month's volume: one an evening)
-- =========================================================
local EMBLEM = { { "settled", "victory" }, { "debt", "death" }, { "fall", "death" }, { "named", "battle" },
    { "stranger", "meeting" }, { "company", "meeting" }, { "tale", "cave" }, { "kept", "discovery" } }

local function DayOf(at)
    if not date or not tonumber(at) then return nil end
    local ok, t = pcall(date, "*t", tonumber(at) - 6 * 3600)
    return ok and type(t) == "table" and t or nil
end

-- the chapters: { key, cards = { i... } } in order; the moments after the
-- book was closed are a chapter of their own, last
function VN.Chapters(vol, cards)
    local out, by, later = {}, {}, nil
    for i, card in ipairs(cards) do
        local key
        if card.epilogue then
            later = later or { key = "later", later = true, cards = {} }
            later.cards[#later.cards + 1] = i
        else
            if vol.mode == "endgame" then
                local t = DayOf(card.at)
                key = t and string.format("%04d%02d%02d", t.year, t.month, t.day) or "1"
            else
                key = tostring(card.visit)
            end
            local ch = by[key]
            if not ch then
                ch = { key = key, cards = {}, visit = card.visit, at = card.at }
                by[key] = ch
                out[#out + 1] = ch
            end
            ch.cards[#ch.cards + 1] = i
        end
    end
    if later then out[#out + 1] = later end
    return out
end

local function ChapterName(cx, vol, ch, n)
    local f = { chapter = true }
    local extra = {}
    if ch.later then f.later = true
    elseif vol.mode == "endgame" then
        local t = DayOf(ch.at)
        local B = ns.SEASON_DATE_WORDS and (ns.SEASON_DATE_WORDS[ns.NarratorLanguage()] or ns.SEASON_DATE_WORDS.enUS)
        f.day = true
        extra.Day = t and B and B.dayWords and B.dayWords[t.day] or Cap(VN.Nth(n) or "next")
    elseif n == 1 then f.first = true
    else
        f.again = true
        local nth = VN.Nth(ch.visit)
        if nth then f.nth, extra.Nth = true, Cap(nth) end
    end
    cx.seed = tostring(vol.id) .. "|chapter|" .. ch.key
    return VN.Title(cx, "chapter", f, extra) or (vol.mode == "endgame" and cx.Place) or ("Chapter " .. VN.Number(n))
end

local function Emblem(vol, cards, ch, n)
    local has = {}
    for _, i in ipairs(ch.cards) do has[cards[i].arc] = true end
    for _, e in ipairs(EMBLEM) do if has[e[1]] then return e[2] end end
    if n == 1 then return vol.mode == "endgame" and "crown" or "travel" end
    return "map"
end

-- the quote of a mark: as typed, a capital and a closing mark where none stood
local function AsTyped(s)
    s = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^%l", string.upper)
    if not s:find("[%.!%?\"]$") then s = s .. "." end
    return s
end

-- =========================================================
-- Stitches (the full telling only, while it is written; nothing is saved,
-- so "Leave this out" on either half of a pair leaves the other plain)
-- =========================================================
-- A unit is one card read as sentences: { card, x (its extra), raw, sub,
-- arc, sents = { { text, level, people } }, glue (stays in its neighbour's
-- paragraph), fallIdx (where its fall line stands) }
local function Named() return ns.Get("volumeStrangers") ~= false end
local function Bare(n) n = tostring(n or "") return ns.StripRealm and ns.StripRealm(n) or n end
local function FirstName(n) return Bare(n):match("^(%S+)") or Bare(n) end

-- the beats of a card, the plain level-ups folded into it too
local function BeatsOf(u, kind)
    local out = {}
    for _, list in ipairs({ u.raw.beats or {}, u.raw.folded or {} }) do
        for _, b in ipairs(list) do if b.kind == kind then out[#out + 1] = b end end
    end
    return out
end
local function Latest(list, before)
    local at
    for _, b in ipairs(list) do
        local t = tonumber(b.at)
        if t and (not before or t <= before) and (not at or t > at) then at = t end
    end
    return at
end

-- the beat that leads a stranger's card, and what passed (VN.LEAD's order)
local function LeadOf(u)
    if u.arc ~= "stranger" then return nil end
    local by = {}
    for _, b in ipairs(u.raw.beats or {}) do
        if b.kind == "stranger" then by[b.how or "talk"] = by[b.how or "talk"] or b end
    end
    for _, how in ipairs(VN.LEAD) do if by[how] then return by[how], how end end
    return nil
end

local function UnitOf(cx, vol, cards, extra, i)
    local card, x = cards[i], extra[i] or {}
    local u = { card = card, x = x, raw = x.raw or { beats = {} }, sub = card.sub, arc = card.arc, sents = {}, fallIdx = 1 }
    for li, l in ipairs(card.lines) do
        local lv = (x.levelLine == li and x.level and x.level > 0) and x.level or nil
        u.sents[#u.sents + 1] = { text = l, level = lv, people = x.people }
    end
    if x.markWords then
        cx.seed = tostring(vol.id) .. "|" .. tostring(card.id) .. "|quote"
        local q = VN.Say(cx, "mark.quote", { mark = true, quote = true }, { words = "QQWORDSQQ" })
        local a, z
        if q then a, z = q:find("QQWORDSQQ", 1, true) end
        if a then u.sents[#u.sents + 1] = { text = q:sub(1, a - 1) .. AsTyped(x.markWords) .. q:sub(z + 1) } end
    end
    for _, q in ipairs(x.quotes or {}) do
        u.sents[#u.sents + 1] = { text = q.text, people = x.people, talk = q.talk, verbatim = q.verbatim }
    end
    return u
end

-- the spot said again where the last sentence stood there already: left out
local function Unspot(u)
    local sp, s1 = u.x.spot, u.sents[1]
    if not (sp and s1) then return false end
    local t = s1.text
    if sp.front and t:sub(1, #sp.front + 1) == Cap(sp.front) .. " " then
        s1.text = Cap(t:sub(#sp.front + 2))
        return true
    end
    if sp.tail then
        local a = t:find(" " .. sp.tail .. ".", 1, true)
        if a and a + #sp.tail + 1 == #t then
            s1.text = t:sub(1, a - 1) .. "."
            return true
        end
    end
    return false
end

local FALLS = { fall = true, debt = true }

-- a fall, and a step up the road just before it: the narrator's dry word between them
local function StepThenFall(cx, prev, u)
    if not FALLS[u.arc] then return false end
    local deathAt
    for _, b in ipairs(BeatsOf(u, "death")) do
        local t = tonumber(b.at)
        if t and (not deathAt or t < deathAt) then deathAt = t end
    end
    if not deathAt then return false end
    local own = Latest(BeatsOf(u, "level"), deathAt)
    local before = prev and Latest(BeatsOf(prev, "level"), deathAt)
    local at = own or before
    if before and own and before > own then at = before end
    if not at or deathAt - at > VN.LEVEL_WINDOW then return false end
    cx.seed = tostring(cx.vol.id) .. "|" .. tostring(u.card.id) .. "|irony"
    local s = VN.Say(cx, "irony.level", { irony = true, level = true })
    if not s then return false end
    table.insert(u.sents, 1, { text = s })
    u.fallIdx = 2
    u.glue = (at == before) or u.glue
    return true
end

-- a stranger's raise soon after a fall, at the same spot: one arc of two
-- sentences (the fall line untouched, a vow after it kept)
local function FallThenRaise(cx, prev, u, lead, how)
    if how ~= "res" or not (prev and FALLS[prev.arc]) then return false end
    local deaths = BeatsOf(prev, "death")
    local last
    for _, b in ipairs(deaths) do if not last or (tonumber(b.at) or 0) >= (tonumber(last.at) or 0) then last = b end end
    if not last then return false end
    local dt = (tonumber(lead.at) or 0) - (tonumber(last.at) or 0)
    if dt < 0 or dt > VN.RAISE_WINDOW or lead.sub ~= last.sub then return false end
    local who = Named() and type(lead.who) == "string" and lead.who ~= "" and Bare(lead.who) or "a stranger"
    cx.seed = tostring(cx.vol.id) .. "|" .. tostring(u.card.id) .. "|raised"
    local s = VN.Say(cx, "fall.raised", { fall = true, raised = true }, { name = who })
    if not s then return false end
    local e = { text = s, people = u.x.people }
    table.insert(prev.sents, math.min(prev.fallIdx + 1, #prev.sents + 1), e)
    table.remove(u.sents, 1)
    u.glue = true
    u.raised = { unit = prev, entry = e }
    return true
end

-- the same person in the very next moment: a bridge, not a second introduction
local function SamePerson(cx, prev, u, lead, how)
    if not prev or type(lead.who) ~= "string" or lead.who == "" or u.sub ~= prev.sub then return false end
    if not Has(prev.x.people or {}, Bare(lead.who)) then return false end
    local lastAt = 0
    for _, list in ipairs({ prev.raw.beats or {}, prev.raw.folded or {} }) do
        for _, b in ipairs(list) do lastAt = math.max(lastAt, tonumber(b.at) or 0) end
    end
    if (tonumber(lead.at) or 0) - lastAt > VN.HOUR then return false end
    -- (a book that names nobody: "the stranger", or one of the band just met)
    local first = Named() and FirstName(lead.who) or (prev.arc == "company" and "one of them") or "the stranger"
    cx.seed = tostring(cx.vol.id) .. "|" .. tostring(u.card.id) .. "|bridge"
    local s = VN.Say(cx, "bridge." .. how, { bridge = true, [how] = true, won = (how == "duel" and lead.won) and true or nil }, { first = first })
    if not s then return false end
    u.sents[1] = { text = s, people = u.x.people }
    u.glue = true
    u.bridged = true
    return true
end

-- the units of one chapter, stitched
function VN.Stitch(cx, vol, cards, extra, ch, tally)
    tally = tally or {}
    local units, lastSub, prev = {}, nil, nil
    for _, i in ipairs(ch.cards) do
        local u = UnitOf(cx, vol, cards, extra, i)
        if u.sub and lastSub == u.sub and Unspot(u) then tally.spot = (tally.spot or 0) + 1 end
        if StepThenFall(cx, prev, u) then tally.step = (tally.step or 0) + 1 end
        local lead, how = LeadOf(u)
        if lead then
            if FallThenRaise(cx, prev, u, lead, how) then tally.raise = (tally.raise or 0) + 1
            elseif SamePerson(cx, prev, u, lead, how) then tally.bridge = (tally.bridge or 0) + 1 end
        end
        if u.sub then lastSub = u.sub end
        units[#units + 1] = u
        prev = u
    end
    return units
end

-- =========================================================
-- The connected world (the narrator pass of 18 Dec, spec section 5 as ruled)
-- =========================================================
-- What the character's other volumes, scores and books already hold, woven
-- into the full telling only (never a card), from ns.WorldMemory: a person
-- met before, a score carried from another zone, a score still waiting on a
-- return, the road walked just before, a dungeon's book with its party.
-- Backward only (each look stops at its moment), names only while the book
-- may name strangers (an anonymous share has none), and sparing: two memory
-- lines a chapter at most, one per person a chapter, any past event once a
-- book, one to a moment. The telling keeps which people and moments it
-- cited (book.cites) so forgetting them retells it.
VN.MEMORY_CHAPTER = 2
local function Low(n)
    local s = Bare(n)
    if ns.StripHonorRank then s = ns.StripHonorRank(s) or s end
    return tostring(s or ""):lower()
end

-- the key the world memory knows the volume's owner by
function VN.OwnerKey(vol)
    local c = VN.Owner(vol)
    if type(c) ~= "table" then return nil end
    if ns.CharState and ns.MyCharKey and c == ns.CharState() then return ns.MyCharKey() end
    local chars = type(RetoldDB) == "table" and type(RetoldDB.chars) == "table" and RetoldDB.chars or {}
    for k, x in pairs(chars) do if x == c then return k end end
    return nil
end

-- a grudge by its ledger key or its moments' id: the world memory's one mapping
local function GrudgeById(c, id, key)
    if type(c) ~= "table" or id == nil or key == nil or not (ns.WorldMemory and ns.WorldMemory.Grudge) then return nil end
    local g, k = ns.WorldMemory.Grudge(key, id)
    if type(g) ~= "table" then return nil end
    return k, g
end

local function SameZone(a, b) return type(a) == "string" and type(b) == "string" and a:lower() == b:lower() end

-- one memory sentence, if the caps allow it (ev: the past event's key)
local function Recall(cx, mem, group, facts, extra, ev, person, why)
    if mem.chapter.n >= VN.MEMORY_CHAPTER or (ev and mem.book.events[ev]) then return nil end
    if person and mem.chapter.persons[person] then return nil end
    cx.seed = tostring(cx.vol.id) .. "|memory|" .. tostring(ev or group)
    local s = VN.Say(cx, group, facts, extra)
    if not s then return nil end
    mem.chapter.n = mem.chapter.n + 1
    if ev then mem.book.events[ev] = true mem.book.cites[ev] = true end
    if person then mem.chapter.persons[person] = true mem.book.cites["p:" .. person] = true end
    mem.book.used[#mem.book.used + 1] = why
    return s
end

-- someone met before, on the road or in a book of the party's
local function PersonMemory(cx, mem, who, at)
    local W = ns.WorldMemory
    if not (W and Named() and type(who) == "string" and who ~= "" and mem.key) then return nil end
    local h = W.PersonHistory(mem.key, who, at, { names = true, excludeVolId = cx.vol.id })
    if type(h) ~= "table" then return nil end
    local first, low = FirstName(who), Low(who)
    local how = h.priorRoadHow
    local high = how == "res" or how == "save" or how == "revenge"
    -- (a moment of a month's volume has no zone to name: its "place" is the month)
    local zone = type(h.priorRoadZone) == "string" and not h.priorRoadZone:find("^%d+%-%d+$") and h.priorRoadZone or nil
    if zone and h.priorVolId ~= nil and (high or #(h.sharedDungeons or {}) == 0) then
        local group = (how == "res" or how == "save") and how or ((how == "revenge" and h.priorRoadFoe) and "revenge") or "road"
        local ev = "m:" .. tostring(h.priorVolId) .. "#" .. tostring(h.priorBeatId)
        return Recall(cx, mem, "memory.person." .. group, { memory = true, person = true, [group] = true },
            { first = first, zone = Words().Place(zone), foe = h.priorRoadFoe }, ev, low, "person " .. group)
    elseif h.lastDungeon then
        local ev = "d:" .. low .. ":" .. tostring(h.lastDungeon)
        return Recall(cx, mem, "memory.person.dungeon", { memory = true, person = true, dungeon = true },
            { first = first, dungeon = Words().Place(h.lastDungeon) }, ev, low, "person dungeon")
    end
    return nil
end

-- a score settled far from where it began
local function FarScore(cx, mem, u)
    if cx.vol.mode == "endgame" then return nil end
    for _, b in ipairs(BeatsOf(u, "revenge")) do
        local key, g = GrudgeById(mem.owner, b.grudgeId, mem.key)
        local o = key and ns.WorldMemory.GrudgeOrigin(mem.key, key, b.at, { names = Named() })
        if o then
            -- (o.zone is where the first fall was, never the last one's)
            local zone = o.zone
            if type(zone) == "string" and zone ~= "" and not SameZone(zone, cx.vol.place) then
                return Recall(cx, mem, "memory.grudge.far", { memory = true, grudge = true, far = true },
                    { zone = Words().Place(zone) }, "g:" .. tostring(g.id or key), nil, "score from afar")
            end
        end
    end
    return nil
end

-- back in a place where a score still waits
local function WaitingScore(cx, mem, card)
    local W = ns.WorldMemory
    if not (W and mem.key and cx.vol.place) then return nil end
    for _, o in ipairs(W.OpenGrudgesIn(mem.key, cx.vol.place, card.at, { names = Named() }) or {}) do
        local _, g = GrudgeById(mem.owner, o.id, mem.key)
        local ev = "g:" .. tostring(type(g) == "table" and g.id or o.id)
        local kind = type(g) == "table" and g.kind == "mob" and not o.isPlayer and type(o.foe) == "string"
        local f, x = { memory = true, grudge = true, open = true }, {}
        if kind then f.kind, x.foes = true, Words().Plural(o.foe)
        elseif type(o.foe) == "string" and o.foe ~= "" then x.foe = Words().Place(o.foe)
        else f.unnamed = true end
        -- (not a score this very chapter settles)
        local s = not mem.book.events[ev] and not mem.chapter.settles[ev] and Recall(cx, mem, "memory.grudge.open", f, x, ev, nil, "score waiting")
        if s then return s end
    end
    return nil
end

-- the road walked just before this place
local function Trail(cx, mem, card)
    local W = ns.WorldMemory
    if not (W and mem.key) or cx.vol.mode == "endgame" then return nil end
    local prev = W.PreviousVolume(mem.key, cx.vol, card.at)
    if type(prev) ~= "table" or type(prev.place) ~= "string" or SameZone(prev.place, cx.vol.place) then return nil end
    return Recall(cx, mem, "memory.trail", { memory = true, trail = true }, { prev = Words().Place(prev.place) },
        "v:" .. tostring(prev.volId), nil, "trail")
end

-- a dungeon's own book, its party and how it went: the tale card said richer
local function TaleTold(cx, mem, u)
    local b = u.raw.beats and u.raw.beats[1]
    local W = ns.WorldMemory
    if not (W and b and b.storyId and Named() and u.sents[1]) then return false end
    local t = W.LinkedStorySummary(b.storyId, { names = true })
    if type(t) ~= "table" or type(t.companions) ~= "table" or #t.companions == 0 then return false end
    local names = {}
    for _, n in ipairs(t.companions) do names[#names + 1] = Bare(n) end
    local fell = (tonumber(t.deaths) or 0) > 0 or (tonumber(t.wipes) or 0) > 0
    local group = fell and "falls" or "clean"
    local place = Words().Place(tostring(b.place or t.place))
    local s = Recall(cx, mem, "tale.party." .. group, { tale = true, party = true, [group] = true },
        { place = place, names = Words().List(names) }, "s:" .. tostring(b.storyId), nil, "tale " .. group)
    if not s then return false end
    local people = {}
    for _, n in ipairs(u.x.people or {}) do people[#people + 1] = n end
    for _, n in ipairs(names) do
        people[#people + 1] = n
        people[#people + 1] = FirstName(n)
        mem.book.cites["p:" .. Low(n)] = true
        mem.chapter.persons[Low(n)] = true   -- (one memory a person a chapter)
    end
    u.sents[1] = { text = s, people = people }
    return true
end

-- weave the chapter's memory lines into its stitched units
function VN.Remember(cx, vol, units, mem)
    mem.chapter = { n = 0, persons = {}, settles = {} }
    for _, u in ipairs(units) do
        for _, b in ipairs(BeatsOf(u, "revenge")) do if b.grudgeId then mem.chapter.settles["g:" .. tostring(b.grudgeId)] = true end end
    end
    for _, u in ipairs(units) do
        local line, into, at
        if u.arc == "tale" then
            TaleTold(cx, mem, u)
        elseif u.arc == "stranger" and not u.bridged then
            local lead = LeadOf(u)
            if lead then
                line = PersonMemory(cx, mem, lead.who, lead.at)
                if line and u.raised then
                    into = u.raised.unit
                    for i, e in ipairs(into.sents) do if e == u.raised.entry then at = i + 1 end end
                end
            end
        elseif u.arc == "company" then
            local b = u.raw.beats and u.raw.beats[1]
            if b and b.how == "friend" then line = PersonMemory(cx, mem, b.who, b.at) end
        elseif u.arc == "settled" then
            line = FarScore(cx, mem, u)
        elseif u.arc == "return" then
            line = WaitingScore(cx, mem, u.card) or Trail(cx, mem, u.card)
        elseif u.arc == "arrival" then
            line = Trail(cx, mem, u.card)
        end
        if line then
            into = into or u
            local people = u.x.people
            table.insert(into.sents, math.min(at or 2, #into.sents + 1), { text = line, people = people })
        end
    end
    return units
end

-- Paragraphs of two to four sentences, by spot and by arc: a new one where
-- the spot or the kind of moment changes, or the next card would run past
-- VN.PARA_MOST; a stitched card stays with its neighbour; a lone sentence
-- joins the paragraph before it. A card with a talk (the lines said or emoted)
-- stands as a paragraph of its own, whole: never broken inside, even past
-- VN.PARA_MOST.
local CLUSTER = { fall = "fight", debt = "fight", edge = "fight", settled = "fight", named = "fight",
    stranger = "people", company = "people" }
VN.CLUSTER = CLUSTER
function VN.Paragraphs(units)
    local paras, cur, curSub, curKind = {}, nil, nil, nil
    local function Close()
        if not cur then return end
        local last = paras[#paras]
        if #cur == 1 and last and not last.talk and #last < VN.PARA_MOST then last[#last + 1] = cur[1] else paras[#paras + 1] = cur end
        cur = nil
    end
    local function Flow(u, sents)
        if #sents == 0 then return end
        local kind = CLUSTER[u.arc] or "road"
        if cur and not u.glue and #cur >= 2
            and (#cur + #sents > VN.PARA_MOST or (u.sub and curSub and u.sub ~= curSub) or kind ~= curKind) then
            paras[#paras + 1] = cur
            cur = nil
        end
        cur = cur or {}
        for _, e in ipairs(sents) do cur[#cur + 1] = e end
        curSub, curKind = u.sub or curSub, kind
        -- (a full one closes, so a long talk is never followed by more)
        if #cur >= VN.PARA_MOST then
            paras[#paras + 1] = cur
            cur = nil
        end
    end
    for _, u in ipairs(units) do
        local at
        for i, e in ipairs(u.sents) do if e.talk then at = i break end end
        if not at then
            Flow(u, u.sents)
        else
            -- a card is never broken inside: the whole card, its lead-in sentence
            -- and its talk, is the paragraph (even past VN.PARA_MOST)
            Close()
            local talk = { talk = true }
            for _, e in ipairs(u.sents) do talk[#talk + 1] = e end
            paras[#paras + 1] = talk
            curSub, curKind = u.sub or curSub, CLUSTER[u.arc] or "road"
        end
    end
    Close()
    return paras
end

function VN.Build(vol)
    if type(vol) ~= "table" or type(vol.beats) ~= "table" or #vol.beats == 0 then return nil end
    local cards = ns.VolumeCards(vol)
    local extra = VN.Extra(vol)
    if #cards == 0 then return nil end
    local W = Words()
    local p = VN.Person(vol)
    local place, Place = PlaceOf(vol)
    local month = vol.mode == "endgame"
    local cx = { vol = vol, p = p, place = place, Place = W.Title(Place), seed = tostring(vol.id), ring = {}, state = { fallVerbs = {} }, used = {} }
    local zf = month and "month" or "zone"

    -- the title: a wording that fits a cover's plate, never one of your others
    local most = ns.BOOK_TITLE_MAX or 24
    local fit = {}
    local first = VN.Title(cx, "title", { title = true, [zf] = true })
    if first and #first <= most then fit[#fit + 1] = first end
    for _, l in ipairs(ns.BankLines("volume", "title." .. zf, { title = true, [zf] = true }) or {}) do
        local t = W.Title(Fill(l, Slots(cx)))
        if #t <= most and not Has(fit, t) then fit[#fit + 1] = t end
    end
    local mine = vol.storyId and ns.FindStory and ns.FindStory(vol.storyId)
    local taken = ns.TakenBookTitles and ns.TakenBookTitles(mine and mine.id) or {}
    local title = fit[1] or W.Title(Place)
    if ns.UniqueBookTitle then title = ns.UniqueBookTitle(title, taken, fit) end

    -- (the volume's running counts: old cards pruned away still count)
    local totals = ns.soloVol.TotalsOf(vol)
    local deaths, foes = totals.deaths, totals.foes
    local evenings = math.max(tonumber(vol.evenings) or 1, 1)
    local out = {}
    out[#out + 1] = C(GOLD, "Title: " .. title)
    out[#out + 1] = C(MUTED, Place .. " | " .. evenings .. (evenings == 1 and " evening" or " evenings"))
    local startDate = date and vol.firstAt and date("%Y-%m-%d %H:%M", vol.firstAt) or "-"
    out[#out + 1] = C(MUTED, "Date: " .. tostring(startDate))
    if ns.BOOK_LABEL then out[#out + 1] = C(MUTED, ns.BOOK_LABEL) end
    cx.seed = tostring(vol.id) .. "|cover"
    out[#out + 1] = C(MUTED, "Cover: " .. (VN.Say(cx, "cover", { cover = true, [zf] = true }) or Place))
    cx.seed = tostring(vol.id) .. "|back"
    local back = { (VN.Say(cx, "back", { back = true, [zf] = true })) }
    local ev = VN.Number(evenings) .. (evenings == 1 and " evening" or " evenings")
    back[#back + 1] = VN.Say(cx, "back.count", { back = true, count = true }, { evenings = ev, Evenings = Cap(ev) })
    for _, b in ipairs(vol.beats) do
        if b.kind == "revenge" and not b.isEpilogue then back[#back + 1] = VN.Say(cx, "back.settled", { back = true, settled = true }) break end
    end
    out[#out + 1] = C(MUTED, "Back cover: " .. table.concat(back, " "))
    out[#out + 1] = ""

    local chapters = VN.Chapters(vol, cards)
    local tally = { raise = 0, bridge = 0, step = 0, spot = 0, paras = 0 }
    local mem = { key = VN.OwnerKey(vol), owner = (VN.Owner(vol)), book = { events = {}, cites = {}, used = {} } }
    local lastPlain = 0
    for n, ch in ipairs(chapters) do if not ch.later then lastPlain = n end end
    for n, ch in ipairs(chapters) do
        out[#out + 1] = C(GOLD, "Chapter " .. n .. ": " .. ChapterName(cx, vol, ch, n))
        out[#out + 1] = "[emblem:" .. Emblem(vol, cards, ch, n) .. "]"
        -- the chapter's cards as units of sentences, stitched, then in paragraphs
        local paras = VN.Paragraphs(VN.Remember(cx, vol, VN.Stitch(cx, vol, cards, extra, ch, tally), mem))
        if n == 1 then
            cx.seed = tostring(vol.id) .. "|open"
            local open = VN.Say(cx, "open", { open = true, [zf] = true })
            if open then
                paras[1] = paras[1] or {}
                table.insert(paras[1], 1, { text = open })
            end
        end
        if n == lastPlain and vol.state == "bound" and vol.boundReason and #paras > 0 then
            cx.seed = tostring(vol.id) .. "|bound"
            local why = vol.boundReason == "month_rollover" and "month" or vol.boundReason
            local s = VN.Say(cx, "bound", { bound = true, [why] = true })
            if s then table.insert(paras[#paras], { text = s }) end
        end
        -- one name to a chapter, then she / he / they (VN.OneName, st.book)
        local st = { book = true }
        for pi, list in ipairs(paras) do
            local texts = {}
            for _, e in ipairs(list) do
                local one = { e.text }
                if e.verbatim then
                    -- (a player's own /emote words: no name rule touches them)
                    if one[1]:find(p.who, 1, true) then st.named, st.since = true, 0 end
                else
                    VN.OneName(one, p, e.people, st)
                end
                local t = one[1]
                if e.level and ns.narratorLevels and ns.narratorLevels.Mark then t = ns.narratorLevels.Mark(p.full, e.level, t) end
                texts[#texts + 1] = t
            end
            paras[pi] = table.concat(texts, " ")
        end
        for _, para in ipairs(paras) do out[#out + 1] = (para:gsub("^%s+", "")) end
        out[#out + 1] = ""
    end
    out[#out + 1] = C(MUTED, "Foes: " .. foes .. " | Deaths: " .. deaths)
    VN.lastTally = tally
    -- (what the telling remembered: the keys it cited, and for the log what kind)
    local cites = {}
    for k in pairs(mem.book.cites) do cites[#cites + 1] = k end
    table.sort(cites)
    VN.lastCites, VN.lastMemory = cites, mem.book.used

    local meta = {
        owner = p.full, char = p.full, kind = "world", title = title,
        zone = month and Place or vol.place, place = month and Place or vol.place, mapId = vol.mapId,
        startTime = vol.firstAt, endTime = vol.lastAt, startDate = startDate,
        endDate = date and vol.lastAt and date("%Y-%m-%d %H:%M", vol.lastAt) or nil,
        levelStart = vol.lvFrom, levelEnd = vol.lvTo, deaths = deaths,
    }
    return table.concat(out, "\n"), cards, meta
end

-- the story of a volume, if one is on the shelf
local function StoryOf(vol)
    local list = type(RetoldDB) == "table" and type(RetoldDB.stories) == "table" and RetoldDB.stories or {}
    for _, st in ipairs(list) do
        if type(st) == "table" and st.volumeId == vol.id then return st end
    end
    return nil
end

-- (the owner's own telling, first seen: the count of moments starts there)
local function NoteTelling(vol)
    local st = StoryOf(vol)
    if st and st.quick ~= true and (st.story or "") ~= "" and vol.toldBeat == nil and ns.VolumeToldAt then ns.VolumeToldAt(vol) end
    return st
end

function ns.BuildVolumeBook(vol)
    if type(vol) ~= "table" or vol.deleted then return false end
    NoteTelling(vol)
    local ok, text, cards, meta = pcall(VN.Build, vol)
    if not ok then
        ns.Debug("error", "volume book: " .. tostring(text))
        return false
    end
    if not text then return false end
    local done, id = ns.SetVolumeStory(vol, text, cards, meta)
    -- (what the stitches did, so one logout shows them on a real road)
    local t = VN.lastTally or {}
    ns.Debug("info", string.format("volume telling stitches: %d raise, %d same person, %d step then fall, %d spot left out",
        t.raise or 0, t.bridge or 0, t.step or 0, t.spot or 0))
    local used = VN.lastMemory or {}
    ns.Debug("info", string.format("volume telling memory: %d lines%s", #used, #used > 0 and (" (" .. table.concat(used, ", ") .. ")") or ""))
    if done and ns.VolumeSetCites then ns.VolumeSetCites(vol, VN.lastCites or {}) end
    if done and ns.VolumeBookMade then ns.VolumeBookMade(vol) end
    local chapters = select(2, text:gsub("Chapter %d+: ", ""))
    ns.Debug("info", string.format("volume book built: %s, %d cards, %d chapters", tostring(vol.id), #cards, chapters))
    return done and true or false, id
end

function ns.VolumeBookFresh(vol)
    if type(vol) ~= "table" then return nil end
    if ns.VolumeNeedsBook and ns.VolumeNeedsBook(vol) then
        local _, id = ns.BuildVolumeBook(vol)
        return id or vol.storyId
    end
    NoteTelling(vol)
    return vol.storyId
end

function ns.VolumeMomentsSince(vol)
    if type(vol) ~= "table" then return 0 end
    local st = NoteTelling(vol)
    if not st or st.quick == true or vol.toldBeat == nil then return 0 end
    local n = 0
    for _, b in ipairs(type(vol.beats) == "table" and vol.beats or {}) do
        if (tonumber(b.id) or 0) > vol.toldBeat then n = n + 1 end
    end
    return n
end
