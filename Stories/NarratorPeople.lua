-- Retold - NarratorPeople.lua (0.8.3)
-- The built-in writer and the people in a book: what the addon already
-- knows about the friends of a run, read into a few plain facts the
-- tale can use.
--  * Who they are to you: the relationship and tags you gave a companion
--    (a lens: childhood friend, family, rival...), and the words you used
--    about them (tone, epithet, note) read into a few families (wild,
--    joker, caring...) through NarratorLexicon's L.people tables.
--  * Your history together, automatic: when and where you first met,
--    the runs you did together, the places you went back to, and what
--    earlier runs showed about them (asked the way, ran dry, forgot
--    something, fell first, made everyone laugh).
--  * Their RP title (Total RP 3 / MyRolePlay, read only, when on).
-- What the player wrote (notes, history) is never printed: it only
-- chooses how a moment is told. Books are shared with the friends they
-- describe, so what a beat says is fond and general ("it was just like
-- him"). Every wording is in NarratorWords.lua (who.*, beat.*,
-- verb.tone.*), every word list in NarratorLexicon.lua (L.people).
-- Room to grow: a new family, relationship or moment is one more row in
-- those tables; Pe.Report(pen) lists what was used and what was not, so
-- a review of real books shows what to teach next.
local _, ns = ...
ns.narratorPeople = ns.narratorPeople or {}
local Pe = ns.narratorPeople
local M = ns.narratorMoments

local HISTORY_RUNS = 4     -- earlier runs together read for habits
local INTRO_MAX = 2        -- sentences about people in the opening
local BEAT_MAX = 3         -- beats in a book (one a person)
local POV_MAX = 2          -- 1.0: moments felt from a friend's side, a book
local TITLE_MAX = 32       -- 1.0: an RP title or epithet short enough to introduce someone

local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
-- " words like this " (lower case, letters and digits), for cue matching
-- (1.0: letters of any language stay: a player may write "יוזמה")
local function Words(s)
    local w = tostring(s or ""):lower():gsub("[^%w'\128-\255]+", " "):gsub("'", "")
    return " " .. Trim(w) .. " "
end
local NEG = { "not", "never", "isnt", "no", "hardly", "less" }
local function HasCue(words, cue)
    cue = Trim(Words(cue))
    if cue == "" then return false end
    local at = words:find(" " .. cue .. " ", 1, true)
    while at do
        local before = words:sub(1, at):match("(%w+)%s*$")
        local negated = false
        for _, n in ipairs(NEG) do if before == n then negated = true end end
        if not negated then return true end
        at = words:find(" " .. cue .. " ", at + 1, true)
    end
    return false
end

local function Day(t) return date and tonumber(t) and date("%Y-%m-%d", tonumber(t)) or nil end
local function RunEnd(a)
    local s = tonumber(a.startTime) or 0
    return tonumber(a.endTime) or (s + (tonumber(ns.GetRunDuration and ns.GetRunDuration(a)) or 0))
end
local function PlaceOf(a) return a.instanceName or a.zone or a.title end
-- "The Barrens - Gold Road" -> "The Barrens" (the zone reads right after
-- "in"; a little place inside it often does not)
local function Zone(name)
    name = Trim(name)
    return name ~= "" and Trim(name:match("^(.-)%s+%-%s+") or name) or nil
end
local function Dungeon(a)
    return a.kind ~= "world"
end

-- ---------------------------------------------------------
-- What the player wrote about someone
-- ---------------------------------------------------------
local function TagText(tags)
    local out = {}
    for _, k in ipairs(type(tags) == "table" and tags or {}) do out[#out + 1] = tostring(k) end
    return table.concat(out, " ")
end

-- 1.1.0: what the player tagged them (Friend, Rival, Kin, Guild), one,
-- the closest first; nil when untagged
local TAG_ORDER = { "family", "friend", "rival", "guild" }
local TAG_LINE = { family = "kin", friend = "friend", rival = "rival", guild = "guild" }
local function Tag(tags)
    if type(tags) ~= "table" then return nil end
    local has = {}
    for _, k in ipairs(tags) do has[tostring(k):lower()] = true end
    for _, k in ipairs(TAG_ORDER) do if has[k] then return TAG_LINE[k] end end
    return nil
end

-- the companion as the run saw them (adv.metCompanions), filled in from
-- what is saved now; nil when they are not a companion
local FIELDS = { "relationship", "tone", "note", "history", "epithet", "tags", "pinned", "kind", "firstMet", "firstMetPlace" }
local function Companion(adv, full)
    local snap = type(adv.metCompanions) == "table" and adv.metCompanions[full] or nil
    local key = ns.CompanionByName and ns.CompanionByName(full)
    local players = RetoldDB and RetoldDB.players
    local live = key and type(players) == "table" and players[key] or nil
    if type(snap) ~= "table" and type(live) ~= "table" then return nil end
    local c = {}
    for _, k in ipairs(FIELDS) do
        local v = type(snap) == "table" and snap[k] or nil
        if v == nil or v == "" then v = type(live) == "table" and live[k] or nil end
        c[k] = v
    end
    return c
end

-- 1.0: words the book can print as written. The game's book font draws
-- only plain Latin letters, so a word in another script (Hebrew,
-- Russian, Japanese) is understood through the lexicon and told in the
-- book's own words, never printed as it stands (it stays, as written,
-- in the Companions book and the Full Log)
local function Printable(s)
    s = Trim(s)
    if s == "" or s:find("[\128-\255]") then return nil end
    return s
end

-- the relationship: a lens and how it reads ("childhood friend"); a
-- relationship the lexicon does not know reads as written when it is
-- short and plain ("sworn shield")
local function Lens(c)
    local L = ns.NarratorLexicon().people
    local rel = Words(c.relationship)
    local tags = Words(TagText(c.tags))
    for _, l in ipairs(L.lens) do
        for _, cue in ipairs(l.cues) do
            if HasCue(rel, cue) then
                local plain = Trim(rel)
                local word = l.word or ((#plain <= 30 and select(2, plain:gsub("%S+", "")) <= 3) and Printable(plain) or nil)
                return l.lens, word
            end
        end
    end
    local plain = Trim(rel)
    if Printable(plain) and #plain <= 30 and select(2, plain:gsub("%S+", "")) <= 3 and not plain:find("%d") then return "friend", plain end
    for _, l in ipairs(L.lens) do
        for _, cue in ipairs(l.cues) do
            if HasCue(tags, cue) then return l.lens, nil end
        end
    end
    return nil
end

-- the families the player's words fall into, best first; and the one
-- their tone names first (it picks how they talk)
local function Traits(c)
    local L = ns.NarratorLexicon().people
    local all = Words(table.concat({ c.tone or "", c.tone or "", c.epithet or "", c.note or "", c.history or "",
        c.relationship or "", TagText(c.tags) }, " "))
    local tone = Words(c.tone)
    local score, toneAt, toneFam = {}, nil, nil
    for fam, cues in pairs(L.traits) do
        for _, cue in ipairs(cues) do
            if HasCue(all, cue) then score[fam] = (score[fam] or 0) + 1 end
            if HasCue(tone, cue) then
                local at = tone:find(" " .. Trim(Words(cue)) .. " ", 1, true) or 1e9
                if not toneAt or at < toneAt or (at == toneAt and fam < toneFam) then toneAt, toneFam = at, fam end
            end
        end
    end
    local list = {}
    for fam in pairs(score) do list[#list + 1] = fam end
    table.sort(list, function(a, b) if score[a] ~= score[b] then return score[a] > score[b] end return a < b end)
    return list, score, toneFam
end

-- (1.0: the level-up lines read the same families, NarratorLevels.lua)
Pe.TraitsOf = Traits

-- "a gnome warrior", "a Windshaper Skyborne druid" (never a level)
local function Looks(p)
    local L = ns.NarratorLexicon().people
    local race = Trim(p and p.raceName)
    local class = Trim(p and p.class):lower()
    if race == "" or class == "" then return nil end
    local words = {}
    for w in race:gmatch("%S+") do words[#words + 1] = L.properRace[w:lower()] and w or w:lower() end
    return ns.NarratorWords().A(table.concat(words, " ") .. " " .. class)
end

-- ---------------------------------------------------------
-- Your history together (automatic)
-- ---------------------------------------------------------
-- is this friend in that run? (an old run may know them by first name)
local function InRun(a, full)
    local first = First(full)
    for _, p in ipairs(type(a.participants) == "table" and a.participants or {}) do
        if type(p) == "table" and (p.name == full or (p.name == first and not tostring(p.name):find(" "))) then return true end
    end
    return false
end

-- the earlier runs of the same character, oldest first, a run that
-- began inside another one (a split recording) not counted again
-- whose run it is: its owner, else the first of its party (a run from
-- before runs had owners)
local function Owner(a)
    local o = ns.OwnerOf and ns.OwnerOf(a) or a.char
    if o then return o end
    local p = type(a.participants) == "table" and a.participants[1]
    return type(p) == "table" and p.name or nil
end
local function Earlier(adv)
    local out, me = {}, Owner(adv)
    local start = tonumber(adv.startTime) or 0
    for _, a in ipairs(type(RetoldDB) == "table" and type(RetoldDB.adventures) == "table" and RetoldDB.adventures or {}) do
        local owner = type(a) == "table" and Owner(a)
        if type(a) == "table" and a ~= adv and a.id ~= adv.id and (tonumber(a.startTime) or 0) < start
            and RunEnd(a) <= start + 60
            and (not me or not owner or ns.SameCharacter(owner, me)) then
            out[#out + 1] = a
        end
    end
    table.sort(out, function(x, y) return (tonumber(x.startTime) or 0) < (tonumber(y.startTime) or 0) end)
    local kept, lastEnd = {}, nil
    for _, a in ipairs(out) do
        local s = tonumber(a.startTime) or 0
        if not lastEnd or s >= lastEnd then kept[#kept + 1] = a end
        lastEnd = math.max(lastEnd or 0, RunEnd(a))
    end
    return kept
end

-- what one earlier run showed about each friend: { [first name] = { habit = true } }
local shown = setmetatable({}, { __mode = "k" })
local function Showed(a)
    if shown[a] then return shown[a] end
    local out = {}
    local ok, read = pcall(M.Read, a)
    if ok and type(read) == "table" then
        local C, P = read.counts, read.people
        local function Mark(who, habit)
            local f = First(P.Full(who)):lower()
            out[f] = out[f] or {}
            out[f][habit] = true
        end
        for who, n in pairs(C.way or {}) do if n > 0 then Mark(who, "askway") end end
        for who, n in pairs(C.mana or {}) do if n > 0 then Mark(who, "mana") end end
        for _, u in ipairs(C.forgot or {}) do Mark(u.who, "forgot") end
        for who, n in pairs(C.firstDown or {}) do if n > 0 then Mark(who, "firstfall") end end
        for who, n in pairs(C.landed or {}) do if n > 0 then Mark(who, "joke") end end
    end
    shown[a] = out
    return out
end

-- ---------------------------------------------------------
-- Everyone of a run: Pe.Read(read) -> { by = { [full] = friend }, list }
-- ---------------------------------------------------------
function Pe.Read(read)
    local adv, P = read.adv, read.people
    local out = { by = {}, list = {}, you = P.you }
    local earlier = Earlier(adv)
    local here = read.place
    local start = tonumber(adv.startTime) or 0
    out.beenHere = false
    for _, a in ipairs(earlier) do
        if Dungeon(a) and PlaceOf(a) == here then out.beenHere = true end
    end
    for _, p in ipairs(P.list) do
        local full = p.name
        -- (your own other characters are not your friends)
        local alt = type(RetoldDB) == "table" and type(RetoldDB.chars) == "table" and RetoldDB.chars[full]
        if full ~= P.you and not alt then
            local f = { name = full, first = First(full), p = p, habits = {}, facts = {} }
            local c = Companion(adv, full)
            if c and (c.kind == nil or c.kind == "player") then
                f.comp = true
                f.lens, f.rel = Lens(c)
                f.traits, f.score, f.tone = Traits(c)
                f.epithet = Printable(c.epithet)
                f.tag, f.pinned = Tag(c.tags), c.pinned == true
                f.firstMet, f.firstMetPlace = c.firstMet, c.firstMetPlace
            else
                f.traits, f.score = {}, {}
            end
            local prof = ns.RpProfile and ns.RpProfile(full)
            f.title = type(prof) == "table" and Printable(prof.title) or nil
            f.looks = Looks(p)
            -- when and where you first met
            local rec = ns.MetRecord and ns.MetRecord(full)
            local metDay = f.firstMet and tostring(f.firstMet):match("^(%d+%-%d+%-%d+)") or (rec and rec.first and rec.first > 0 and Day(rec.first))
            f.metZone = Zone(f.firstMetPlace or (rec and rec.firstZone))
            -- the runs before this one together, and what they showed
            f.runs, f.roads, f.withHere = 0, 0, false
            local together = {}
            for _, a in ipairs(earlier) do
                if InRun(a, full) then
                    together[#together + 1] = a
                    if Dungeon(a) then f.runs = f.runs + 1 else f.roads = f.roads + 1 end
                    if Dungeon(a) and PlaceOf(a) == here then f.withHere = true end
                end
            end
            local sameDayBefore = false
            for _, a in ipairs(together) do if Day(a.startTime) ~= Day(start) then sameDayBefore = true end end
            f.metToday = metDay ~= nil and metDay == Day(start) and not sameDayBefore
            for k = #together, math.max(1, #together - HISTORY_RUNS + 1), -1 do
                local a = together[k]
                local s = Showed(a)[f.first:lower()]
                for habit in pairs(s or {}) do
                    if not f.habits[habit] and PlaceOf(a) ~= here then f.habits[habit] = PlaceOf(a) end
                end
            end
            -- 1.1.0: where they last walked with the owner (a light callback)
            local lastRun = together[#together]
            f.lastPlace = lastRun and Dungeon(lastRun) and Zone(PlaceOf(lastRun)) or nil
            f.sharedBefore = #together > 0
            out.by[full] = f
            out.list[#out.list + 1] = f
        end
    end
    -- companions first, then the party's order
    local order = {}
    for i, f in ipairs(out.list) do order[f] = i end
    table.sort(out.list, function(a, b)
        if (a.comp or false) ~= (b.comp or false) then return a.comp == true end
        return order[a] < order[b]
    end)
    return out
end

-- ---------------------------------------------------------
-- Words for a person, and for the book's owner
-- ---------------------------------------------------------
local function Slots(pen, f)
    local W, P = pen.W, pen.P
    local t = {}
    local you = pen.folk.you
    local op = P.Pron(you)
    local oname = First(you)
    t.O = pen.Name(you)
    t.oshe, t.ohim, t.ohis, t.oself = op and op.sub or oname, op and op.obj or oname, op and op.pos or W.Possessive(oname), op and op.refl or oname
    if f then
        local pr = P.Pron(f.name)
        t.name, t.first = pen.Name(f.name), pen.Name(f.name)
        t.he, t.him, t.his = pr and pr.sub or f.first, pr and pr.obj or f.first, pr and pr.pos or W.Possessive(f.first)
        t.himself = pr and pr.refl or f.first
        t.He = W.Cap(t.he)
        t.rel, t.title, t.epithet, t.looks = f.rel, f.title, f.epithet, f.looks
    end
    return t
end

local function Note(pen, s) local log = pen.folkLog if log then log[#log + 1] = s end end

-- ---------------------------------------------------------
-- Pe.Prepare(read, pen): reads the people once for a book, and lets a
-- line that fits who someone is into the tale (a moment the run alone
-- would have passed over, like owning up to a forgotten thing)
-- ---------------------------------------------------------
local MOMENT_ACTS = { askway = "askway", mana = "mana", giveup = "giveup", thanks = "thanks", tell = "tell", praise = "praise", ownup = "ownup",
    plan = "plan", way = "way", request = "request" }
-- the moments worth letting a line in for (the others get a beat only
-- when the run already tells them)
local LET_IN = { forgot = true, ownup = true, askway = true, mana = true, giveup = true }
-- the moment a line is, for a beat: what it did, else what it was
function Pe.MomentOf(u)
    if type(u) ~= "table" then return nil end
    if u.landed then return "joke" end
    if u.isComeback then return "comeback" end
    for _, a in ipairs(u.acts or {}) do if a.forgot then return "forgot" end end
    return MOMENT_ACTS[u.act]
end

-- the trait of a friend a moment fits, else nil
local function Fit(f, moment)
    local L = ns.NarratorLexicon().people
    for _, fam in ipairs(L.fits[moment] or {}) do
        if f.score[fam] then return fam end
    end
    return nil
end

function Pe.Prepare(read, pen)
    pen.folk = Pe.Read(read)
    pen.folkLog = {}
    pen.beats, pen.beaten, pen.povs, pen.calledBack = 0, {}, 0, false
    -- (1.0: what each friend's introduction will say, so the opening's
    -- lines about them don't say it twice)
    for _, f in ipairs(pen.folk.list) do f.apposKind = select(2, Pe.Appositive(pen, f.name)) end
    local promoted, seen = 0, {}
    -- 1.1.0: a pinned companion's moments are looked at first
    local utts = {}
    for _, pass in ipairs({ true, false }) do
        for _, u in ipairs(read.utts) do
            local f = pen.folk.by[read.people.Full(u.who)]
            if (f and f.pinned == true) == pass then utts[#utts + 1] = u end
        end
    end
    for _, u in ipairs(utts) do
        local f = pen.folk.by[read.people.Full(u.who)]
        if f and not u.picked and u.party and u.kind == "chat" and not u.throwaway and not seen[f.name] and promoted < BEAT_MAX then
            local moment = Pe.MomentOf(u)
            local hit = moment and (Fit(f, moment) or (f.habits[moment] and "habit"))
            if hit and LET_IN[moment] then
                u.picked, u.forPeople = "people", true
                f.letIn = hit ~= "habit"
                seen[f.name], promoted = true, promoted + 1
                Note(pen, "let in: " .. f.first .. " " .. moment .. " (" .. hit .. ")")
            end
        end
    end
    return pen.folk
end

-- ---------------------------------------------------------
-- Pe.Intro(pen, read): one or two sentences after the opening: who
-- someone is to you (what you wrote comes first), else, now and then,
-- something of your history together. nil when there is nothing.
-- ---------------------------------------------------------
function Pe.Intro(pen, read)
    local folk = pen.folk
    if not folk or #folk.list == 0 then return nil end
    local W = pen.W
    local place = W.Place(read.place or "")
    -- everything that could be said, from every friend: what the player
    -- gave them weighs more than the history, which is automatic
    local pool = {}
    local function Can(f, key, weight, extra, anywhere)
        if W.lines[key] then pool[#pool + 1] = { f = f, key = key, weight = weight, extra = extra, anywhere = anywhere } end
    end
    for _, f in ipairs(folk.list) do
        -- (a moment that tells who they are is coming: it says enough)
        if not f.letIn then
            -- (1.0: what their introduction already says is not said again)
            local said = f.apposKind
            if said == "rel" then
                -- their introduction names what they are to the author
            elseif f.lens and W.lines["who.lens." .. f.lens] then Can(f, "who.lens." .. f.lens, 2, nil, true)
            elseif f.rel then
                Can(f, "who.rel", 1, nil, true)
                Can(f, "who.relOpen", 1)
            end
            -- 1.1.0: what the two are to each other (the player's tag, as the
            -- run saw it); a pinned companion weighs more
            if f.tag and said ~= "rel" and not f.lens then Can(f, "who.tier." .. f.tag, f.pinned and 3 or 2, nil, true) end
            if f.comp and f.sharedBefore and not pen.calledBack then
                Can(f, f.lastPlace and "who.callback.last" or "who.callback", f.pinned and 2 or 1, { last = f.lastPlace and W.Place(f.lastPlace) or nil }, true)
            end
            if f.title and said ~= "title" then Can(f, "who.title", 2) end
            if f.epithet and said ~= "epithet" then Can(f, "who.epithet", 1) end
            local nth = f.runs + 1
            if f.metToday and not f.lens then Can(f, (f.looks and said ~= "looks") and "who.metTodayLooks" or "who.metToday", 2, nil, true) end
            -- (what a familiar face's introduction says of the history is
            -- not said again; someone met once or twice before always
            -- gets the nod)
            local known, n0 = said == "known" and f.knownKey, #pool
            if not read.world and f.runs >= 1 and nth <= 10 then Can(f, "who.runs", 1, { nth = W.Nth(nth), times = W.Times(f.runs) }, true) end
            if not read.world and f.withHere then Can(f, "who.againWith", 1, { place = place }, true) end
            if read.world and (f.roads + f.runs) >= 1 and not (known == "many" or known == "before") then Can(f, "who.runsWorld", 1, nil, true) end
            if f.metZone and not f.lens and not f.metToday and known ~= "met" then Can(f, "who.metAt", 1, { place = W.Place(f.metZone) }, true) end
            if Pe.Tier(f) == "met" then
                for k = n0 + 1, #pool do pool[k].must = true end
            end
        end
    end
    if not read.world and folk.beenHere then Can(nil, "who.again", 1, { place = place }) end
    -- how much this book says: often nothing, mostly one line, now and
    -- then two (the same run always picks the same), so no two books
    -- start alike
    local roll = pen.Roll(10)
    local want = roll <= 4 and 0 or (roll <= 9 and 1 or INTRO_MAX)
    -- 1.0 (the author): a companion is the heart of a run with strangers: who
    -- they are to the author is always said, and said first
    local heart, strangers = false, 0
    for _, f in ipairs(folk.list) do
        if f.comp then heart = true elseif f.runs + f.roads == 0 then strangers = strangers + 1 end
    end
    if heart and strangers >= 2 then
        want = math.max(want, 1)
        for _, c in ipairs(pool) do if c.f and c.f.comp then c.weight = c.weight * 4 end end
    end
    -- (who has words the tale will tell, outside a fall)
    local speaks = {}
    for _, u in ipairs(read.utts) do
        if u.picked and u.picked ~= "farewell" and not u.inFall and u.kind == "chat" then speaks[read.people.Full(u.who)] = true end
    end
    local out, used, said = {}, {}, 0
    pen.folkLater = {}
    local nods = 0
    while (said < want or nods < Pe.NODS) and #pool > 0 do
        local pick
        -- (first the nods the book owes, in the party's order)
        if nods < Pe.NODS then
            for i, c in ipairs(pool) do
                if c.must and not used[c.f.name] then pick = table.remove(pool, i) break end
            end
            if pick then nods = nods + 1 else nods = Pe.NODS end
        end
        if not pick and said >= want then break end
        if not pick then
            local total = 0
            for _, c in ipairs(pool) do total = total + c.weight end
            local at = pen.Roll(total)
            for i, c in ipairs(pool) do
                at = at - c.weight
                if at <= 0 then pick = table.remove(pool, i) break end
            end
        end
        if not pick then break end
        local f = pick.f
        if not (f and used[f.name]) then
            local t = Slots(pen, f)
            for k, v in pairs(pick.extra or {}) do t[k] = v end
            local s = pen.Line(pick.key, t)
            if s then
                if f then used[f.name] = true end
                if pick.key:find("^who%.callback") then pen.calledBack = true end
                -- half of what reads anywhere waits for that friend's
                -- first words in the tale, so it is not always the opening
                if f and pick.anywhere and speaks[f.name] and not f.comp and pen.Roll(2) == 1 then
                    pen.folkLater[f.name] = s
                    Note(pen, "later: " .. pick.key .. " " .. f.first)
                else
                    out[#out + 1] = s
                    Note(pen, "intro: " .. pick.key .. (f and (" " .. f.first) or ""))
                end
                said = said + 1
            end
        end
    end
    if want == 0 and #out == 0 then Note(pen, "intro: none this time") end
    if #out == 0 then return nil end
    return table.concat(out, " ")
end

-- the line about a friend that waited for their first words (nil once
-- it is told, or when there is none)
function Pe.Before(pen, who)
    local later = pen.folkLater
    local full = pen.P.Full(who)
    local s = later and later[full]
    if s then later[full] = nil end
    return s
end

-- ---------------------------------------------------------
-- Pe.Beat(pen, who, moment): a sentence after a moment that fits who
-- someone is, in the owner's eyes ("Aloria bit back a smile: they had
-- grown up together, and it was just like him."), or one from your
-- history ("He had asked the way in Blackfathom Deeps too."). At most
-- BEAT_MAX a book, one a person; never about the owner. nil when none.
-- ---------------------------------------------------------
-- (1.1.0: only what the log shows from their side: a fall watched from
-- the ground, a healer spent. A feeling or a thought nobody logged, "she
-- hated letting the others down", "every turn looked the same", is
-- never written)
local POV = { firstfall = true, mana = true }
function Pe.Beat(pen, who, moment)
    local folk = pen.folk
    if not folk or not moment or (pen.beats or 0) >= BEAT_MAX then return nil end
    local f = folk.by[pen.P.Full(who)]
    if not f or pen.beaten[f.name] then return nil end
    local trait = Fit(f, moment)
    -- (1.0: what their introduction already said of them is not said again)
    if trait and f.apposKind == "trait" and trait == f.traits[1] then trait = nil end
    local s
    -- 1.0 (A24): the author is the most common point of view, never the
    -- only one. The author's warm lines stay wherever they fit (a trait
    -- or a habit the author knows); a friend's moment that the author
    -- has nothing to say about is, now and then, felt from the friend's
    -- own side (one in two, two a book)
    if not trait and not f.habits[moment] and POV[moment] and (pen.povs or 0) < POV_MAX and pen.Roll(2) == 1 then
        local t = Slots(pen, f)
        s = pen.Line("pov." .. moment, t)
        if s then
            pen.povs = (pen.povs or 0) + 1
            Note(pen, "pov: " .. f.first .. " " .. moment)
        end
    end
    if s then
        -- (told from their side)
    elseif trait then
        local t = Slots(pen, f)
        -- (a fall is no time for smiles)
        local react = (moment == "firstfall" and pen.Raw("beat.react.fall", t)) or pen.Raw("beat.react." .. trait, t) or pen.Raw("beat.react", t)
        local says = pen.Raw("beat.trait." .. trait, t) or pen.Raw("beat.trait", t)
        local lens = f.lens and pen.Raw("beat.lens." .. f.lens, t)
        if not lens and f.metToday then lens = pen.Raw("beat.lens.new", t) end
        if lens then s = pen.Line("beat.withLens", { react = react, lens = lens, trait = says })
        else s = pen.Line("beat.plain", { react = react, trait = says }) end
        Note(pen, "beat: " .. f.first .. " " .. moment .. " -> " .. trait .. (f.lens and (" / " .. f.lens) or ""))
    elseif f.habits[moment] then
        local t = Slots(pen, f)
        t.place = pen.W.Place(f.habits[moment])
        s = pen.Line("beat.habit." .. moment, t)
        Note(pen, "habit: " .. f.first .. " " .. moment .. " (also in " .. tostring(f.habits[moment]) .. ")")
    end
    if not s then return nil end
    pen.beats, pen.beaten[f.name] = pen.beats + 1, true
    return s
end

-- ---------------------------------------------------------
-- Pe.LeadIn(pen, who, moment): the few words before a friend's moment,
-- by what the two are to each other ("It was just like him:"), the
-- sentence then opening on the moment itself. Once a book; never on a
-- fall, a mistake or the owner; a stranger only when they are the one
-- stranger of the party. nil when none.
-- ---------------------------------------------------------
local NO_LEAD = { firstfall = true, ownup = true, giveup = true, forgot = true }
function Pe.LeadIn(pen, who, moment)
    local folk = pen.folk
    if not folk or pen.leadIn or (moment and NO_LEAD[moment]) then return nil end
    local full = pen.P.Full(who)
    local f = folk.by[full]
    if not f or full == folk.you then return nil end
    local kind = f.tag or (f.comp and "companion") or nil
    if not kind and Pe.Tier(f) == "stranger" then
        local n = 0
        for _, o in ipairs(folk.list) do if Pe.Tier(o) == "stranger" then n = n + 1 end end
        if n == 1 then kind = "stranger" end
    end
    if not kind then return nil end
    local s = pen.Raw("beat.tier." .. kind, Slots(pen, f))
    if not s then return nil end
    pen.leadIn = true
    Note(pen, "lead-in: " .. f.first .. " " .. kind)
    return s
end

-- the verb of a line from someone whose tone the player set ("teased",
-- "grumbled"), every other time at most; nil for the plain verb
function Pe.ToneVerb(pen, who)
    local folk = pen.folk
    local f = folk and folk.by[pen.P.Full(who)]
    if not f or not f.tone then return nil end
    f.toneTurn = not f.toneTurn
    if not f.toneTurn then return nil end
    return pen.Raw("verb.tone." .. f.tone)
end

-- ---------------------------------------------------------
-- 1.0 (A26): introductions for a reader who was not there. Every book
-- says once who each person is, so a friend's friend can follow it.
-- ---------------------------------------------------------
-- Pe.Appositive(pen, full) -> the few words, and what they come from
-- ("rel", "title", "epithet", "looks"), or nil. A companion from an
-- earlier day is introduced from the Companions book (what they are to
-- the author, their RP title or epithet); someone met that day, a
-- stranger and the author by how they look ("a tauren shaman").
-- (phase 3 wrap-up, the architect's ruling) How well the book's owner
-- knows someone, counted by the recorded runs and roads together:
--   "stranger"  none before (or met today): told by their look;
--   "met"       one or two before: their look once, and a nod to it;
--   "familiar"  Pe.FAMILIAR or more, or a saved companion: never
--               "X was a <race> <class>": told by what they are to the
--               owner or by the history; the look stays on the cast
--               line and the person card.
Pe.FAMILIAR = 3
Pe.NODS = 2                -- nods to a shared history one opening holds
function Pe.Tier(f)
    if not f then return "stranger" end
    local shared = (f.runs or 0) + (f.roads or 0)
    if (f.comp and not f.metToday) or shared >= Pe.FAMILIAR then return "familiar" end
    if shared >= 1 and not f.metToday then return "met" end
    return "stranger"
end

-- a familiar face in the words of the history: where they met, the
-- roads shared, or that the owner keeps them among the companions
local function Known(pen, f)
    local W = pen.W
    local t = Slots(pen, f)
    t.owner = First(pen.P.you)
    local shared = (f.runs or 0) + (f.roads or 0)
    local key = (f.metZone and "met") or (shared >= Pe.FAMILIAR and "many") or (shared >= 1 and "before") or "comp"
    t.place = f.metZone and W.Place(f.metZone) or nil
    f.knownKey = key
    return pen.Raw("appos.known." .. key, t), "known"
end

function Pe.Appositive(pen, full, cast)
    local P, W = pen.P, pen.W
    full = P.Full(full)
    local f = pen.folk and pen.folk.by[full]
    if f and f.comp and not f.metToday then
        if f.rel then return W.Fill(W.lines["intro.rel"], { owner = First(P.you), rel = f.rel }), "rel" end
        if f.title and #f.title <= TITLE_MAX then return f.title, "title" end
        if f.epithet and #f.epithet <= TITLE_MAX then return f.epithet, "epithet" end
        -- 1.0: else what the player's words say they are like ("always
        -- the first to lead the way"), in the book's words
        local top = f.traits and f.traits[1]
        local phrase = top and W.lines["appos.trait." .. top] and pen.Raw("appos.trait." .. top, Slots(pen, f))
        if phrase then return phrase, "trait" end
    end
    -- (cast: the cast line of the back cover keeps the look)
    if f and not cast and Pe.Tier(f) == "familiar" then return Known(pen, f) end
    local looks = (f and f.looks) or Looks(P.by[full])
    if looks then return looks, "looks" end
    return nil
end

-- where an introduction reads well: the name opens a sentence and a
-- verb follows it ("Oshan laughed."), never inside a list or after "of"
local function GoodSpot(text, a, b)
    -- (the opening's place for introduction lines is no word)
    -- (1.1.0: nor are the marks the sentences of a paragraph carry)
    local before, after = text:sub(1, a - 1):gsub("[\1-\4]", ""), text:sub(b + 1)
    -- (1.0: or at the end of a sentence, "Then came Booms Baby.")
    if after:find("^[%.!]") and before:find("%a%s+$") and not before:find("[%.!%?:;]%s+$") then return "end" end
    if not after:find("^ %l") or after:find("^ and ") or after:find("^ or ") then return false end
    -- (1.0: also right after a tag that opens the paragraph, "[level: ...] ")
    return before == "" or before:find("[%.!%?:;]%s+$") ~= nil or before:find("[%.!%?]\"%s+$") ~= nil
        or before:find("^%[[^%]]*%]%s+$") ~= nil
end

local function FindName(text, toks, from)
    local best, bestEnd, bestTok
    for _, tok in ipairs(toks) do
        local a, b = text:find(tok, from, true)
        if a and (not best or a < best) then best, bestEnd, bestTok = a, b, tok end
    end
    return best, bestEnd, bestTok
end

-- Pe.Introduce(pen, out, paras): puts each person's few words at their
-- first good spot in the book's paragraphs (out[i] for i in paras, in
-- order). Returns the sentences for the opening about anyone who has no
-- such spot ("Toa Ra, a troll priest, was with them too.").
function Pe.Introduce(pen, out, paras)
    local P = pen.P
    local extra, unseen = {}, {}
    for _, p in ipairs(P.list) do
        local full = p.name
        local appos = Pe.Appositive(pen, full)
        if appos then
            local hex = pen.ClassInk and pen.ClassInk(full)
            local done, named = false, false
            if hex then
                local fullTok, firstTok = pen.Ink(hex, full), pen.Ink(hex, First(full))
                local toks = { fullTok }
                if firstTok ~= fullTok then toks[2] = firstTok end
                local fullSeen = false
                for _, i in ipairs(paras) do
                    local text, at = out[i], 1
                    while true do
                        local a, b, tok = FindName(text, toks, at)
                        if not a then break end
                        named = true
                        local spot = GoodSpot(text, a, b)
                        if spot then
                            local shown = (tok == fullTok or not fullSeen) and fullTok or firstTok
                            out[i] = text:sub(1, a - 1) .. shown .. ", " .. appos .. (spot == "end" and "" or ",") .. text:sub(b + 1)
                            done = true
                            break
                        end
                        if tok == fullTok then fullSeen = true end
                        at = b + 1
                    end
                    if done then break end
                end
            end
            if not done then
                local name = pen.Ink(hex, full)
                local f = pen.folk and pen.folk.by[P.Full(full)]
                if named and f and f.apposKind == "known" then
                    -- (a familiar face is never "X was a <race> <class>")
                    extra[#extra + 1] = pen.Line("intro.known." .. (f.knownKey or "comp"),
                        { name = name, owner = First(P.you), place = f.metZone and pen.W.Place(f.metZone) or nil })
                elseif named then extra[#extra + 1] = pen.Line("intro.was", { name = name, who = appos })
                else unseen[#unseen + 1] = { name = name, who = appos } end
                Note(pen, "intro line: " .. First(full))
            else
                Note(pen, "introduced: " .. First(full))
            end
        end
    end
    -- the ones the tale never names: one line each, or one cast line
    if #unseen == 1 then
        table.insert(extra, 1, pen.Line("intro.withThem", unseen[1]))
    elseif #unseen > 1 then
        local each = {}
        for _, u in ipairs(unseen) do each[#each + 1] = u.name .. ", " .. u.who end
        local list = table.concat(each, "; ", 1, #each - 1) .. "; and " .. each[#each]
        table.insert(extra, 1, pen.Line(#unseen == #P.list and "intro.cast" or "intro.withThemAll", { list = list }))
    end
    return extra
end

-- ---------------------------------------------------------
-- Pe.Report(pen): what a book used and passed over, for reviewing real
-- books (Dev/writer_review.py): { log, known, untold } (lists of lines)
-- ---------------------------------------------------------
function Pe.Report(pen)
    local unused = {}
    for _, f in ipairs(pen.folk and pen.folk.list or {}) do
        local has = {}
        if f.rel then has[#has + 1] = "relationship" end
        if #f.traits > 0 then has[#has + 1] = "traits " .. table.concat(f.traits, "+") end
        if f.tone then has[#has + 1] = "tone " .. f.tone end
        if f.title then has[#has + 1] = "rp title" end
        if f.runs + f.roads > 0 then has[#has + 1] = (f.runs + f.roads) .. " runs before" end
        local habits = {}
        for h in pairs(f.habits) do habits[#habits + 1] = h end
        table.sort(habits)
        if #habits > 0 then has[#has + 1] = "habits " .. table.concat(habits, "+") end
        if f.metToday then has[#has + 1] = "met today" end
        unused[#unused + 1] = f.first .. ": " .. (#has > 0 and table.concat(has, ", ") or "nothing known")
            .. (pen.beaten[f.name] and " (beat told)" or "")
    end
    -- the lines the moments picked that the tale did not tell
    local untold = {}
    for _, u in ipairs(pen.read and pen.read.utts or {}) do
        if u.picked and not u.told and u.picked ~= "farewell" then
            untold[#untold + 1] = First(u.who) .. " (" .. tostring(u.act) .. "): " .. tostring(u.text or ""):sub(1, 80)
        end
    end
    return { log = pen.folkLog or {}, known = unused, untold = untold }
end
