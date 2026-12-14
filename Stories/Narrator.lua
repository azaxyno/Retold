-- Retold - Narrator.lua (0.6.4; 0.8.3 the built-in writer, rebuilt)
-- The built-in writer: a book written in game from the run's own
-- timeline, with no AI. 0.8.3: a narrator who understands what was said
-- and tells it in its own words, checked against what happened, and
-- quotes only the few lines that landed.
--  * NarratorRead.lua turns the timeline into events; NarratorSpeech.lua
--    reads one line (what kind of line it is); NarratorMoments.lua finds
--    the moments of the run; NarratorPlan.lua plans the story before a
--    word of it is written (1.1.0: its spine, what is told in full and
--    what in passing, where the chapters turn); NarratorTalk.lua,
--    NarratorTale.lua and NarratorRealize*.lua lay out the paragraphs,
--    NarratorChapters.lua the chapters; every sentence is worded in
--    NarratorWords.lua (and NarratorPlanWords.lua), per language.
--  * 1.1.0: Page 1 of the short tale is written from the same plan and
--    the same sentences (NarratorScenes.lua) and saved with the book.
--  * This file makes the book of it: the title, the covers, the card,
--    the chapters with their names and emblems, the footer and Run ID.
--  * It never says what is not in the log, never filters what a player said, never
--    reads whispers, and keeps numbers out of the prose (they stay data
--    for the map and the card).
-- The result has the same header, footer and Run ID as an AI story, so
-- the Story Book, the covers, sharing and StoryViewer.html show it
-- unchanged. A telling from the player's AI replaces the whole book; the
-- built-in telling can be written again at any time. Local only: it
-- reads the saved run and adds no new data.
local _, ns = ...
local R = ns.narrator
local M = ns.narratorMoments
local Talk = ns.narratorTalk
local Tale = ns.narratorTale
local People = ns.narratorPeople
local Levels = ns.narratorLevels
local Plan = ns.narratorPlan
local Scenes = ns.narratorScenes

local GOLD, MUTED = "ffd100", "9e9e9e"
-- (1.3) THE CHRONICLER'S SWITCH, read here and nowhere else: OFF for
-- players until it is reviewed. On, an instance run is told by the 1.3
-- chronicler (plan.voice = 2, pen.voice = 2): the frame (NarratorFrame.lua)
-- in the book and on Page 1, the fall and kill lookup (NarratorFalls.lua),
-- the new Page 1 (NarratorScenesV2.lua). The open road keeps 1.2.0 with it
-- on too. Off, every book is byte for byte the 1.2.0 book.
ns.CHRONICLER = true
local INTRO_AT = "\1"
-- (1.1.0: every sentence of a paragraph is put down with a mark before
-- it, so Page 1 of the short tale is made of the book's own whole
-- sentences; the marks never reach the book: Tale.Unmark)
local CUT, MINOR = Tale.CUT, Tale.MINOR
-- how much a chapter's name is worth when two scenes of Page 1 become one
local ACT_PRI = { climax = 5, laststand = 5, setback = 4, turn = 3, comeback = 3, descent = 2, gather = 1 }

local function C(hex, s) return "|cff" .. hex .. tostring(s) .. "|r" end
local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end

-- A tiny stable hash, so the same run always picks the same wordings
local function Seed(s)
    local h = 5381
    s = tostring(s or "")
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
    return h
end

-- The label of a book from the built-in writer (the title page shows it;
-- the pages leave it out). The older wordings are still read, so a book
-- written before 0.8.3 keeps its label off its pages.
ns.BOOK_LABEL = ns.NarratorWords().lines["label"]
ns.BOOK_LABELS_OLD = { "A Quick Book, written by RP Chronicler without AI." }

function ns.IsBookLabel(line)
    local low = ns.StripColors(tostring(line or "")):lower()
    if low:find(ns.BOOK_LABEL:lower(), 1, true) then return true end
    for _, old in ipairs(ns.BOOK_LABELS_OLD) do
        if low:find(old:lower(), 1, true) then return true end
    end
    return false
end

-- =========================================================
-- The shape of the tale: a dungeon is a delve; in the open world an
-- evening mostly of in-character talk is "talk", a run with 3 or more
-- quests done is "quests", and the rest is "road"
-- =========================================================
local function Shape(kind, events)
    if kind ~= "world" then return "delve" end
    local said, fights, quests = 0, 0, 0
    for _, e in ipairs(events) do
        if e.kind == "chat" and M.InCharacter(e.text) then said = said + 1
        elseif e.kind == "fight" or e.kind == "kill" or e.kind == "engage" then fights = fights + 1
        elseif e.kind == "quest" then quests = quests + 1 end
    end
    if said >= 4 and fights <= 2 and said >= quests then return "talk" end
    if quests >= 3 then return "quests" end
    return "road"
end
ns.narrator.Shape = Shape

-- =========================================================
-- 1.0 (A25): the back cover. The party as one, the place with its line,
-- then the heart of the run: whoever had its big moment (a line with its
-- setup, the last one standing, a save). The author leads only when the
-- moment was theirs, or when they went alone.
-- =========================================================
-- (12 Dec) how many of the party came in only in the middle of the run
-- (in a friend's place): they are not counted among the ones who went in
local function LateJoiners(events, P, names, you)
    return Tale.LateJoiners(events, P.Full, names, you)
end

local function BackIntro(pen, read, world, solo, place, placeName)
    local W, P = pen.W, read.people
    local line = ns.PlaceWords and ns.PlaceWords(placeName)
    local where = line and (place .. ", " .. line) or place
    if solo then
        return pen.Line(world and "back.introWorldSolo" or "back.introSolo", { who = First(P.you), place = where })
    end
    if world and #P.list <= 3 then
        -- a small party on the road, each with a few words
        -- 1.0: with their few words the names are kept apart by
        -- semicolons ("Isolde, a mage; Declan, a warrior; and Lynvex, a
        -- warrior, spent ..."); a doubled comma came from the old join
        local each, any, lastLooks = {}, false, false
        for _, p in ipairs(P.list) do
            local looks = ns.narratorPeople.Appositive(pen, p.name, true)
            each[#each + 1] = First(p.name) .. (looks and (", " .. looks) or "")
            any, lastLooks = any or looks ~= nil, looks ~= nil
        end
        local list
        if any then
            list = table.concat(each, "; ", 1, #each - 1) .. (#each > 2 and "; and " or ", and ") .. each[#each] .. (lastLooks and "," or "")
        else
            list = W.List(each)
        end
        return pen.Line("back.introWorld", { party = list, place = where })
    end
    local names = {}
    for _, p in ipairs(P.list) do names[#names + 1] = p.name end
    local n = #P.list - LateJoiners(read.events, P, names, P.you)
    return pen.Line(world and "back.introWorld" or "back.intro", { n = W.Cap(W.Number(n)), party = W.Cap(W.Number(n)) .. " friends", place = where })
end

local TEASER_MIN, TEASER_MAX, TEASER_BAR = 5, 14, 6
local function Heart(pen, read, chapters)
    local W, P, H = pen.W, read.people, read.happened
    local out = {}
    -- a line that sells the book: one of the lines the book quotes, said
    -- in character, laughed at, or a friend's word on news after a fall.
    -- 1.1.0: never a flat one. A line of under TEASER_MIN words, an
    -- answer that needs its question ("u have a skill"), a question, a
    -- goodbye, or words that name nothing ("it", "that", "skill") is no
    -- teaser; a book with no line worth it has none.
    local best, bestScore
    local L = ns.NarratorLexicon()
    for i, g in ipairs(pen.quoted or {}) do
        local u = g.u
        local words, own = 0, 0
        for w in tostring(g.text):lower():gmatch("[%a']+") do
            words = words + 1
            if #w >= 3 and not L.common[w] and not L.vague[w] then own = own + 1 end
        end
        if u and u.kind == "chat" and words >= TEASER_MIN and words <= TEASER_MAX and own >= 2
            and not (u.question or u.qaA or u.qaQ or u.setupOf or u.echo or u.replyKept or u.goodbye or u.parting or u.stranger) then
            local score = (u.inCharacter and 6 or 0) + (u.landed and 6 or 0) + (u.reaction and 4 or 0) + (u.isComeback and 3 or 0)
                + (u.shout and 2 or 0) + (u.cheer and 2 or 0) + math.min(own, 4)
            if score >= TEASER_BAR and (not best or score > bestScore) then
                best, bestScore = { text = g.text, u = u, fall = u.afterFall and true or false,
                    before = u.lastWords and true or false }, score
            end
        end
    end
    if best then
        local u = best.u
        local key = (best.before and "back.gemBefore") or (best.fall and "back.gemAfter")
            or (u.combat and "back.gemFight") or "back.gemLaugh"
        if key then
            local laughers = {}
            for _, w in ipairs(type(u.landed) == "table" and u.landed or {}) do
                if #laughers < 2 then laughers[#laughers + 1] = First(P.Full(w)) end
            end
            local tail = #laughers > 0 and W.Fill(W.lines["back.gemTail"], { who = W.List(laughers) }) or ""
            out[#out + 1] = pen.Line(key, { who = First(P.Full(u.who)), verb = u.landed and "joked" or "said",
                gem = (best.text:gsub("[%.!%?,]+$", "")), tail = tail })
        end
    end
    -- the last one standing when it nearly ended them all
    if #P.list >= 3 then
        for _, grp in ipairs(H.groups or {}) do
            if #grp.deaths >= 2 and #(grp.standing or {}) == 1 then
                out[#out + 1] = pen.Line("back.alone", { who = First(grp.standing[1]) })
                break
            end
        end
    end
    -- the closest save
    if #out < 2 then
        local saved
        for _, e in ipairs(read.events) do
            if e.kind == "saved" and e.who and e.by and tonumber(e.pct) and (not saved or e.pct < saved.pct) then saved = e end
        end
        if saved and P.Full(saved.by) ~= P.Full(saved.who) then
            local pr = P.Pron(P.Full(saved.who))
            out[#out + 1] = pen.Line("back.saved", { who = First(P.Full(saved.who)), by = First(P.Full(saved.by)),
                him = pr and pr.obj or "them" })
        end
    end
    while #out > 2 do table.remove(out) end
    return out
end

-- The seed of a run's book: every roll and every tie of its telling
-- comes from the Run ID, so one run is always told the same way
function ns.BookSeed(adv)
    local code = ns.RunCode and ns.RunCode(adv)
    return Seed(code or adv.startTime or adv.title)
end

-- =========================================================
-- The whole book
-- =========================================================
-- (1.1.0) A kind of run with a telling of its own plugs its writer in
-- here (ns.StoryKindOf names the kind: a raid night is told by
-- NarratorRaidRealize.lua). A writer that hands back nothing leaves the
-- run to the telling below.
ns.BOOK_WRITERS = ns.BOOK_WRITERS or {}
function ns.RegisterBookWriter(kind, fn)
    if type(kind) == "string" and type(fn) == "function" then ns.BOOK_WRITERS[kind] = fn end
end

function ns.BuildBook(adv)
    if type(adv) ~= "table" then return nil end
    local own = ns.BOOK_WRITERS[ns.StoryKindOf and ns.StoryKindOf(adv) or ""]
    if own then
        -- 1.1.1: a writer of its own (a raid night, Alpha) that throws is
        -- noted and the run is told below, so the night still gets a book
        local ok, text, spans, report, scenes, plan = pcall(own, adv)
        if ok and text then return text, spans, report, scenes, plan end
        if not ok then ns.Debug("error", "book writer " .. tostring(ns.StoryKindOf(adv)) .. ": " .. tostring(text)) end
    end
    local read = M.Read(adv)
    local events, P, H = read.events, read.people, read.happened
    local W = ns.NarratorWords()
    local code = ns.RunCode and ns.RunCode(adv)
    local seed = ns.BookSeed(adv)
    local pen = Talk.NewPen(read, seed)
    -- (13 Dec, the failsafe audit: a lord met on the open road makes the run
    -- read as a delve, read.world false, but it never went inside (a run
    -- that walks into an instance stops being kind "world" there,
    -- Recording/Events.lua): the chronicler's halls and floors are only
    -- for a run the game called an instance)
    local voice2 = ns.CHRONICLER and not read.world and true or false
    if voice2 then pen.voice = 2 end
    -- 0.8.3: who the friends of the run are to you, and your history
    People.Prepare(read, pen)
    local world = read.world
    local kind = world and "world" or "dungeon"
    local placeName = read.place or "the road"
    -- 1.0.1 (the author 5 Dec, the Deadmines night): a dungeon the game names
    -- without its article ("Deadmines") takes it from the places list
    -- ("The Deadmines"), so the title reads "Through the Deadmines"
    for _, p in ipairs(type(adv.places) == "table" and adv.places or {}) do
        if p == "The " .. placeName then placeName = p break end
    end
    -- inside a sentence or a title "The Barrens" is "the Barrens"
    local place = W.Place(placeName)
    local you = P.you
    local names = {}
    for _, p in ipairs(P.list) do names[#names + 1] = p.name end
    local solo = #names <= 1
    local shape = Shape(kind, events)

    -- 1.0 (A25, A26): the opening names the party as one ("Five went
    -- into Blackfathom Deeps, a drowned temple under the Ashenvale
    -- shore"); each of them is introduced at their first moment
    -- (People.Introduce, below). Alone, the author opens it.
    -- (12 Dec) the ones who went in: someone who first came in the middle
    -- of the run (in a friend's place) is not counted at the door
    local late = LateJoiners(events, P, names, you)
    local count = W.Cap(W.Number(#names - late))
    local where = pen.Place(placeName)
    local who1 = solo and pen.Name(you) or nil
    local when = W.lines["when." .. tostring(adv.dayPart or "")] or ""
    -- (1.0: a dungeon's run that began outside says when in its gathering)
    local whenIn = (not world and ns.narratorTale.Gathered and ns.narratorTale.Gathered(read)) and "" or when
    local opening
    if shape == "talk" and not solo then opening = pen.Line("open.talk", { n = count, place = where, when = when })
    elseif world then opening = pen.Line(solo and "open.world" or "open.worldParty", { who = who1, n = count, place = where, when = when })
    else opening = pen.Line(solo and "open.solo" or "open.party", { who = who1, n = count, place = where, when = whenIn }) end
    opening = CUT .. opening
    -- 1.1.0 (endgame ruling B2): a dungeon book after an earlier book of
    -- the same place, with something new, says what changed
    -- (NarratorRaidReturn.lua RR.DungeonOpening)
    if not world then
        local RR = ns.narratorRaidReturn
        local back = RR and RR.DungeonOpening and RR.DungeonOpening(adv, seed)
        if back then opening = opening .. " " .. CUT .. back end
    end
    -- (phase 4: one sentence of the place itself, and of the hour under
    -- the open sky; Banks/Bank_Atmosphere.lua)
    -- (a note, a thin day made into a book by hand, has none of this:
    -- no word of the place, nobody introduced in a sentence of their own)
    local note = Plan.BelowGate(adv, world, P)
    if not note then
        local Atmosphere = ns.NARRATOR_BANKS.atmosphere
        local air = Atmosphere.Line(pen, placeName, world, adv.dayPart)
        if air then opening = opening .. " " .. CUT .. MINOR .. air end
    end
    -- (1.2: the lines introducing anyone the first chapter names where no
    -- introduction fits stand before the roles line, so nobody is named
    -- before they are introduced)
    opening = opening .. INTRO_AT
    if not solo and not world then
        local tank, healer, tanks, healers = nil, nil, 0, 0
        for _, p in ipairs(P.list) do
            if p.role == "TANK" then tank, tanks = p.name, tanks + 1 elseif p.role == "HEALER" then healer, healers = p.name, healers + 1 end
        end
        if tanks ~= 1 then tank = nil end
        if healers ~= 1 then healer = nil end
        local key = (tank and healer and "open.roles") or (tank and "open.tank") or (healer and "open.healer") or nil
        if key then opening = opening .. " " .. CUT .. Tale.FILL .. pen.Line(key, { tank = tank and pen.Name(tank), healer = healer and pen.Name(healer) }) end
    end
    if not solo and not note then
        local who = People.Intro(pen, read)
        if who then opening = opening .. " " .. CUT .. Tale.FILL .. who end
    end

    -- 1.0: the steps taken while nothing was recording open the book
    -- (yours since the last run, a companion's while you were apart)
    local road = Levels.OffRecord(pen, read)

    -- 1.1.0: the story is planned before it is worded (NarratorPlan.lua)
    local plan = Plan.Build(read, seed)
    -- (1.3) a road fall told by its kind of foe waits behind the chronicler's
    -- switch too (NarratorRealizeFall.lua, F.ROAD_KINDS): read here, nowhere else
    if world and ns.CHRONICLER then plan.roadKinds = true end
    -- (1.3) the chronicler's frame, chosen once for the book and Page 1
    if voice2 then
        plan.voice = 2
        ns.narratorFrame.Choose(read, plan, pen)
        -- (pass 2b) the exchanges the book stages, chosen once (NarratorStage.lua)
        ns.narratorStage.Book(read, plan, pen)
    end
    -- (12 Dec) an ordeal says at its door how long it would take (held on Page 1)
    if plan.ordeal and W.Hours(plan.secs) then
        local at = opening:find(INTRO_AT, 1, true)
        local line = CUT .. Tale.Tag(pen.Line("open.ordeal", { hours = W.Hours(plan.secs) }), Tale.KEEP)
        if at then opening = opening:sub(1, at - 1) .. " " .. line .. opening:sub(at) else opening = opening .. " " .. line end
    end
    local blocks = Tale.Build(read, pen, plan)
    local gatherOpen
    if blocks.gather then
        local comp
        for _, f in ipairs(pen.folk and pen.folk.list or {}) do
            if f.comp then comp = comp == nil and f.name or false end
        end
        gatherOpen = CUT .. pen.Line(comp and "gather.openWith" or "gather.open", { where = pen.Place(blocks.gather.where),
            when = when, place = W.Place(placeName), you = pen.Name(you), comp = comp and pen.Name(comp) or nil })
    end
    -- (what a friend did while away never counts as told: it cannot make
    -- a thin run look like more, and a brief book leaves it out)
    local told = 0
    for _, b in ipairs(blocks) do if b.kind ~= "end" and b.kind ~= "meanwhile" then told = told + #b.s end end
    local durSec = tonumber(ns.GetRunDuration and ns.GetRunDuration(adv)) or 0
    local brief = told == 0 or (told < 3 and durSec < 300)
    if brief then
        for n = #blocks, 1, -1 do if blocks[n].kind == "meanwhile" then table.remove(blocks, n) end end
    end
    -- (1.3) on the open road: the road set out on, after the opening, and the
    -- day's end where nobody parted ways (NarratorRealizeRoad.lua); FILL lines,
    -- never in a note or a brief book
    if world and not note and not brief then
        local line = Tale.RoadOpen(pen, W, you, solo, opening)
        if line then
            local at = opening:find(INTRO_AT, 1, true)
            line = CUT .. Tale.FILL .. W.Cap(line)
            if at then opening = opening:sub(1, at - 1) .. " " .. line .. opening:sub(at) else opening = opening .. " " .. line end
        end
        Tale.RoadClose(pen, W, you, solo, blocks)
    end
    local chapters = Tale.Chapters(blocks, (brief or note) and 1 or (world and 4 or 5), world, plan)

    local bosses = R.Bosses(events)
    local hard = not world and R.Hardest(bosses) or nil
    local killed = 0
    for _, b in ipairs(bosses) do if b.killed then killed = killed + 1 end end

    local out = {}
    -- the title: a wording that fits a cover's plate (ns.BOOK_TITLE_MAX
    -- letters); when none does, the place or the foe alone. 1.0: never a
    -- title another of your books has (BookTitles.lua): the other
    -- wordings first, then a second telling of the place, by the time of
    -- day or with a friend, then the title told again
    local mine = ns.StoryForRun and adv.id and ns.StoryForRun(adv.id)
    local taken = ns.TakenBookTitles and ns.TakenBookTitles(mine and mine.id) or {}
    local function Title(key, slots, alone)
        local most = ns.BOOK_TITLE_MAX or 24
        local first = pen.Raw(key, slots)
        local tries = { first }
        local bank = W.lines[key]
        for _, w in ipairs(type(bank) == "table" and bank or {}) do tries[#tries + 1] = W.Fill(w, slots) end
        local friend
        for _, n in ipairs(names) do if n ~= you then friend = First(n) break end end
        local again = { place = place, when = W.lines["title.when." .. tostring(adv.dayPart or "")] or "", friend = friend or "" }
        for _, w in ipairs(W.lines["title.again"] or {}) do
            if not (w:find("{friend}", 1, true) and not friend) and not (w:find("{when}", 1, true) and again.when == "") then
                tries[#tries + 1] = W.Fill(w, again)
            end
        end
        tries[#tries + 1] = alone
        local fit = {}
        for _, t in ipairs(tries) do if t and #t <= most then fit[#fit + 1] = t end end
        local pick = fit[1] or alone
        if ns.UniqueBookTitle then return ns.UniqueBookTitle(pick, taken, fit) end
        return pick
    end
    local title
    if shape == "talk" then title = Title("title.talk", { place = place }, place)
    elseif shape == "quests" then title = Title("title.quests", { place = place }, place)
    elseif world then title = Title("title.world", { place = place }, place)
    elseif hard and hard.killed and hard.failed > 0 then title = Title("title.boss", { foe = pen.BossTitle(hard.foe) }, pen.BossTitle(hard.foe))
    else title = Title("title.dungeon", { place = place }, place) end
    table.insert(out, C(GOLD, "Title: " .. title))
    -- header: place | duration | other places
    local others = {}
    local list = type(adv.places) == "table" and adv.places or {}
    -- (the author 5 Dec: a run that began outside and went on into a dungeon is a
    -- dungeon's book: its header names the rooms inside, not the road there)
    local from = 1
    if adv.switchedFrom and adv.instanceName then
        for i, p in ipairs(list) do
            if p == adv.instanceName or p == "The " .. adv.instanceName then from = i break end
        end
    end
    local bare = tostring(placeName):gsub("^The ", "")
    for i = from, #list do
        local p = list[i]
        local n = type(p) == "table" and (p.name or p.place) or p
        if type(n) == "string" and n ~= placeName and n ~= bare and #others < 3 then table.insert(others, n) end
    end
    local dur = ns.FormatDuration(ns.GetRunDuration(adv)):gsub(" 00s$", "")
    table.insert(out, C(MUTED, (placeName == "the road" and "The road" or placeName) .. " | " .. dur .. (#others > 0 and (" | " .. table.concat(others, ", ")) or "")))
    table.insert(out, C(MUTED, "Date: " .. tostring(adv.startDate or "-") .. (#names > 1 and (" | Party: " .. table.concat(names, ", ")) or "")))
    table.insert(out, C(MUTED, ns.BOOK_LABEL))
    -- the covers and the card (the Story Book takes these lines off the
    -- pages; the card shows on the title page)
    -- 1.0 (the author): friends and the strangers they found are told apart on
    -- the covers ("Isolde, Bramwell and three strangers")
    local friendsList, strangers = { First(you) }, 0
    for _, f in ipairs(pen.folk and pen.folk.list or {}) do
        if f.comp or f.runs + f.roads > 0 then friendsList[#friendsList + 1] = First(f.name) else strangers = strangers + 1 end
    end
    local mixed = not world and not solo and strangers >= 2 and #friendsList >= 2 and table.concat(friendsList, ", ") or nil
    local tag
    local classes = {}
    for _, p in ipairs(P.list) do
        local c = tostring(p.class or ""):lower()
        if c ~= "" then classes[#classes + 1] = W.A(c) end
    end
    if world and not solo and #names <= 4 and #classes == #names then
        tag = pen.Line("cover.classes", { classes = W.Cap(W.List(classes)), place = place })
    elseif world then tag = pen.Line(solo and "cover.world" or "cover.party", { who = First(you), place = place, n = W.Cap(W.Number(#names)) })
    elseif solo then tag = pen.Line("cover.solo", { who = First(you), place = place })
    elseif mixed then tag = pen.Line("cover.mixed", { friends = mixed, k = W.Number(strangers), place = place })
    else tag = pen.Line("cover.party", { n = W.Cap(W.Number(#names)), place = place }) end
    table.insert(out, C(MUTED, "Cover: " .. tag))
    if not brief then
        local bits = { mixed and pen.Line("back.introMixed", { friends = mixed, k = W.Number(strangers),
            place = place .. (ns.PlaceWords and ns.PlaceWords(placeName) and (", " .. ns.PlaceWords(placeName)) or "") })
            or BackIntro(pen, read, world, solo, place, placeName) }
        for _, s in ipairs(Heart(pen, read, chapters)) do bits[#bits + 1] = s end
        if killed == 1 then bits[#bits + 1] = pen.Line("back.boss", { foe = (ns.BossWords and ns.BossWords(bosses[1].foe)) or bosses[1].foe })
        elseif killed > 1 then bits[#bits + 1] = pen.Line("back.bosses", { n = W.Cap(W.Number(killed)) }) end
        if #H.wipes > 0 then bits[#bits + 1] = pen.Line("back.wipes", { times = W.Times(#H.wipes) })
        elseif #H.deaths == 0 and (H.apartFalls or 0) == 0 and killed > 0 then bits[#bits + 1] = pen.Line("back.noDeaths") end
        if world and blocks.teaser and blocks.teaser.words then
            bits[#bits + 1] = pen.Line("back.teaser", { words = (blocks.teaser.words:gsub("[%.!]$", function(c) return c == "!" and "!" or "," end)),
                who = First(blocks.teaser.who) })
        elseif world and (tonumber(adv.questsDone) or 0) >= 3 then bits[#bits + 1] = pen.Line("back.quests") end
        if world and tonumber(adv.levelEnd) and tonumber(adv.levelStart) and adv.levelEnd > adv.levelStart then
            local pr = P.Pron(you)
            bits[#bits + 1] = pen.Line("back.levels", { who = First(you), she = pr and pr.sub or "they" })
        end
        table.insert(out, C(MUTED, "Back cover: " .. table.concat(bits, " ")))
    end
    for _, h in ipairs(R.Highlights(adv, events, function(n) return P.Full(n) end)) do
        table.insert(out, C(MUTED, h[1] .. ": " .. h[2]))
    end
    table.insert(out, "")

    -- the chapters
    local used = {}
    local function ChapterTitle(ch)
        local tries = {}
        -- (1.0: the gathering and the way home are named for what they are)
        if ch.named then tries[#tries + 1] = pen.Raw(ch.named, { place = place }) end
        -- 1.1.0: a chapter the plan cut is named for what its act turns
        -- on (the lord of the place for the climax, never a lesser boss
        -- that fell on the way to him)
        local t = ch.title
        if t then
            if t.boss then tries[#tries + 1] = pen.BossTitle(t.boss)
            elseif t.key then tries[#tries + 1] = pen.Raw(t.key, { place = place, who = t.who })
            elseif t.place then tries[#tries + 1] = t.place end
        end
        if ch.gem then tries[#tries + 1] = W.Title(ch.gem) end
        if ch.wipe then tries[#tries + 1] = pen.Raw("chapter.wipe") end
        if ch.first and not world then tries[#tries + 1] = pen.Raw("chapter.first", { place = place }) end
        if ch.boss then tries[#tries + 1] = pen.BossTitle(ch.boss) end
        if world and ch.place then tries[#tries + 1] = ch.place end
        -- 1.0: in the open world a chapter of errands is named for the
        -- one it was done for ("For Tharnariun Treetender")
        if world and ch.giver then tries[#tries + 1] = pen.Raw("chapter.errand", { giver = ch.giver }) end
        if ch.first then tries[#tries + 1] = pen.Raw("chapter.first", { place = place }) end
        if ch.fallOf then tries[#tries + 1] = pen.Raw("chapter.fall", { who = First(ch.fallOf) }) end
        if ch.talky then tries[#tries + 1] = pen.Raw("chapter.talk", { place = place }) end
        if ch.final then tries[#tries + 1] = pen.Raw(world and "chapter.endWorld" or "chapter.end") end
        tries[#tries + 1] = pen.Raw(world and "chapter.onWorld" or "chapter.on")
        tries[#tries + 1] = pen.Raw(world and "chapter.onWorld" or "chapter.on")
        tries[#tries + 1] = placeName
        for _, t in ipairs(tries) do
            if t and t ~= "" and not used[t] then used[t] = true return t end
        end
        return placeName
    end
    -- 0.8.3: the moments of the run each paragraph tells (seconds from
    -- its start), so the map beside the book keeps pace with the pages
    local spans, paras = {}, {}
    local stageLine = {}   -- (pass 2b) the paragraphs that are a staged line
    -- (1.1.0: and what Page 1 of the short tale is laid out from: each
    -- chapter's name and its paragraphs with their rank in the plan)
    local page, cur = {}, nil
    local function Para(text, t0, t1, b)
        table.insert(out, text)
        paras[#paras + 1] = #out
        spans[#spans + 1] = { math.floor(t0), math.floor(math.max(t0, t1)) }
        cur.paras[#cur.paras + 1] = { at = #out, t0 = math.floor(t0), t1 = math.floor(math.max(t0, t1)),
            rank = b and b.rank or (b == false and 1) or 2, weight = b and b.weight or 0,
            fill = b and b.fill or nil, soul = b and (b.soul or (b.gems and #b.gems > 0)) or nil,
            fire = b and b.fire or nil, kind = b and b.kind or nil }
    end
    local function Marked(list)
        local parts = {}
        for k, s in ipairs(list) do parts[k] = CUT .. s end
        return table.concat(parts, " ")
    end
    for i, ch in ipairs(chapters) do
        local head = ChapterTitle(ch)
        table.insert(out, C(GOLD, "Chapter " .. i .. ": " .. head))
        cur = { head = head, pri = ch.home and 0 or (ch.act and ACT_PRI[ch.act.key]) or nil, paras = {} }
        page[#page + 1] = cur
        local errands = false
        for _, b in ipairs(ch.blocks) do if b.kind == "errand" then errands = true end end
        local emblem
        local entered = false
        for _, b in ipairs(ch.blocks) do if b.enter then entered = true end end
        if ch.named == "chapter.gather" then emblem = "meeting"
        elseif ch.wipe then emblem = "storm"
        elseif entered then emblem = "cave"
        elseif ch.first then emblem = world and "travel" or "cave"
        -- (phase 6: a run that left the place standing does not end under the victory emblem)
        elseif ch.final and not world and #chapters > 1 and killed > 0 and plan.archetype ~= "unfinished_delve" then emblem = "victory"
        elseif ch.boss then emblem = "boss"
        elseif ch.talky then emblem = world and "tavern" or "camp"
        elseif world then emblem = errands and "quest" or "travel"
        else emblem = "battle" end
        if shape == "talk" then emblem = "tavern" end
        table.insert(out, "[emblem:" .. emblem .. "]")
        -- (1.0: a run that began with the party gathering outside opens
        -- on that; the party going in is told where they went in)
        local lead = i == 1 and (gatherOpen or opening) or nil
        if i == 1 and road then
            for _, p in ipairs(road.paras) do Para(CUT .. MINOR .. p, 0, 0, false) end
            if road.line then lead = CUT .. Tale.FILL .. road.line .. " " .. lead end
        end
        -- (one traveller: no "They did not stay long")
        if i == 1 and brief then lead = lead .. " " .. CUT .. pen.Line(solo and "end.briefSolo" or "end.brief", { place = place }) end
        for _, b in ipairs(ch.blocks) do
            -- (a picture, and a tenth step, stand apart from the opening)
            if lead and (b.shot or b.kind == "level") then Para(lead, 0, 0) lead = nil end
            if b.shot then
                table.insert(out, "[Shot " .. b.shot .. "]")
            else
                local text, t0 = Marked(b.s), tonumber(b.t) or 0
                if b.enter and gatherOpen then text = text ~= "" and (opening .. " " .. text) or opening end
                if lead then text, lead, t0 = lead .. " " .. text, nil, 0 end
                -- 0.8.3: a marked moment's paragraph wears a ribbon (yours)
                -- or a ring (automatic) in the margin (no paragraph itself)
                if b.mark then table.insert(out, "[mark:" .. b.mark .. "]") end
                -- (1.3, pass 2b) a staged block: its lead closes the text before it,
                -- then one paragraph a line, as typed (NarratorStage.lua)
                local pieces = voice2 and ns.narratorStage.Split(text)
                if pieces then
                    for _, pc in ipairs(pieces) do
                        if pc.line then
                            Para(pc.text, t0, t0, { kind = "stageLine", rank = 1 })
                            stageLine[#out] = true
                        elseif pc.text:find("%S") then
                            Para(pc.text, t0, tonumber(b.last) or t0, b)
                        end
                    end
                else
                Para(text, t0, tonumber(b.last) or t0, b)
                end
            end
        end
        if lead then Para(lead, 0, 0) end
        if brief and i == #chapters then Para(CUT .. pen.Line("end.little"), durSec, durSec) end
        table.insert(out, "")
    end

    -- 1.0 (A26): who everyone is, once, at their first moment; anyone the
    -- tale never brings forward gets a line of their own in the opening
    local introParas = paras
    if next(stageLine) then
        introParas = {}
        for _, i in ipairs(paras) do if not stageLine[i] then introParas[#introParas + 1] = i end end
    end
    local extra = People.Introduce(pen, out, introParas, select(2, LateJoiners(events, P, names, you)))
    local more = ""
    if note then extra = {} end
    for _, s in ipairs(extra) do more = more .. " " .. CUT .. Tale.FILL .. s end
    local marked = {}
    for _, i in ipairs(paras) do
        local text = out[i]:gsub(INTRO_AT, function() local m = more more = "" return m end)
        -- (a place's or a person's few words before a full stop)
        text = text:gsub(",([%.!%?;:])", "%1")
        marked[i] = text
        out[i] = Tale.Unmark(text)
    end
    -- (1.3) the frame in the book: the turn, the jab, the kicker (no opening hook: the audit of checkpoint 2)
    -- (Page 1 is cut from `marked`, without them, and lays the same lines)
    if voice2 then
        local Fr, info, items = ns.narratorFrame, {}, {}
        for _, c in ipairs(page) do
            for _, p in ipairs(c.paras) do info[p.at] = p end
        end
        for k, i in ipairs(paras) do
            items[k] = { text = marked[i], t0 = info[i] and info[i].t0, kind = info[i] and info[i].kind }
        end
        local book = Fr.Book(plan.frame, items, CUT)
        for k, i in ipairs(paras) do out[i] = Tale.Unmark(ns.narratorScenesV2.TidyBook(book[k], P)) end
    end
    -- 1.1.0: Page 1 of the short tale, from the same sentences (the
    -- book's last paragraph is its ending: Page 1 keeps it)
    for _, c in ipairs(page) do
        for _, p in ipairs(c.paras) do p.text = marked[p.at] end
    end
    -- (pass 2b) Page 1 lays its own block from the book's (NarratorScenesV2.lua):
    -- the book's lead lines and staged lines are not its sentences
    if next(stageLine) then
        for _, c in ipairs(page) do
            local keep = {}
            for _, p in ipairs(c.paras) do
                if not stageLine[p.at] then
                    p.text = ns.narratorStage.DropLeads(p.text, CUT)
                    if Tale.Unmark(p.text):find("%S") then keep[#keep + 1] = p end
                end
            end
            c.paras = keep
        end
    end
    local closing = page[#page] and page[#page].paras[#page[#page].paras]
    if closing then closing.rank = 3 end
    local used2 = {}
    for t in pairs(used) do used2[t] = true end
    local look = Scenes.Look(pen, read, adv)
    local scenes = Scenes.Build(page, plan, function(isLast)
        local t = pen.Raw(isLast and (world and "chapter.endWorld" or "chapter.end") or (world and "chapter.onWorld" or "chapter.on"))
        if used2[t] then t = pen.Raw(world and "chapter.onWorld" or "chapter.on") end
        used2[t] = true
        return t
    end, function(sentence)
        -- (1.1.0: how much a quoted line landed, so that when Page 1 must
        -- choose between two real lines the flat one goes first)
        local best
        for _, g in ipairs(pen.quoted or {}) do
            local u = g.u
            if u and sentence:find(g.text, 1, true) then
                local n = ns.narratorTalk.Spark(u)
                if not best or n > best then best = n end
            end
        end
        return best
    end, look)
    -- (and behind its quotes, what was really said: NarratorCards.lua)
    if ns.narratorCards then ns.narratorCards.Attach(scenes, pen, read) end
    -- (1.3, behind the switch) a staged block's lines become its scene's card
    if plan.voice == 2 and ns.narratorScenesV2 then ns.narratorScenesV2.Seal(scenes) end
    -- (12 Dec) where a long scene breaks into paragraphs on Page 1; the
    -- scene's text itself stays one piece
    for _, sc in ipairs(scenes or {}) do sc.paras = Scenes.Paragraphs(sc.text, look and look.lords) end

    -- footer, as the story templates write it
    local deaths = #H.deaths
    local foot
    if world then
        local parts = {}
        if (tonumber(adv.foesDefeated) or 0) > 0 then table.insert(parts, "Foes: " .. adv.foesDefeated) end
        if (tonumber(adv.questsDone) or 0) > 0 then table.insert(parts, "Quests: " .. adv.questsDone) end
        if tonumber(adv.levelStart) and tonumber(adv.levelEnd) and adv.levelEnd > adv.levelStart then
            table.insert(parts, "Levels: " .. adv.levelStart .. " -> " .. adv.levelEnd)
        end
        if deaths > 0 then table.insert(parts, "Deaths: " .. deaths) end
        foot = table.concat(parts, " | ")
    else
        local seen, n = {}, 0
        for _, b in ipairs(type(adv.bossKills) == "table" and adv.bossKills or {}) do
            if not seen[b] then seen[b] = true n = n + 1 end
        end
        foot = string.format("Bosses: %d | Wipes: %d | Deaths: %d", n, tonumber(adv.wipes) or 0, deaths)
    end
    if foot ~= "" then table.insert(out, C(MUTED, foot)) end
    if code then table.insert(out, C(MUTED, "Run ID: " .. code)) end
    -- (a third value for reviewing real books: what the people reader
    -- used and passed over, Dev/writer_review.py)
    -- then Page 1's scenes and the plan itself (Dev/eval_writer.py, the tests)
    return table.concat(out, "\n"), spans, People.Report(pen), scenes, plan
end

-- =========================================================
-- 0.8.3: your journal at the end of a book. It is added as the book is
-- shown or shared (ns.StoryWithJournal), never saved into your story, so
-- an entry you write later still finds its book (the author: a friend gets the
-- whole book you see). Returns the lines of the last chapter (heading,
-- emblem, one paragraph an entry) and how many paragraphs, or nil.
-- =========================================================
function ns.JournalCoda(adv, chapterN)
    if type(adv) ~= "table" or not ns.RunJournalAfter then return nil end
    local list, name = ns.RunJournalAfter(adv)
    if #list == 0 then return nil end
    local W = ns.NarratorWords()
    local who = First(name ~= "" and name or (adv.char or ""))
    if who == "" then return nil end
    local lines = { C(GOLD, "Chapter " .. (tonumber(chapterN) or 1) .. ": " .. W.Fill(W.lines["journal.chapter"], { who = who })), "[emblem:letter]" }
    local n = 0
    for _, e in ipairs(list) do
        for para in (tostring(e.text):gsub("\r", "") .. "\n"):gmatch("([^\n]*)\n") do
            para = para:gsub("^%s+", ""):gsub("%s+$", "")
            if para ~= "" then
                lines[#lines + 1] = para
                n = n + 1
            end
        end
    end
    return lines, n
end

-- The story's text with your journal as its last chapter, before the
-- closing tally and the Run ID (the Story Book shows it so, and a shared
-- copy goes with it: a friend gets the whole book you see). A friend's
-- book, or a run with no entries, comes back as it is. Returns the text
-- and how many paragraphs were added (nil for none).
function ns.StoryWithJournal(text, st)
    if type(st) ~= "table" or st.shared then return text, nil end
    local adv = ns.StoryRun and ns.StoryRun(st)
    if not adv then return text, nil end
    local lines = {}
    for line in (tostring(text or "") .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    local chapters = 0
    for _, l in ipairs(lines) do
        if ns.StripColors(l):match("^%s*#*%s*[Cc]hapter%s+%d+") then chapters = chapters + 1 end
    end
    local coda, n = ns.JournalCoda(adv, chapters + 1)
    if not coda then return text, nil end
    -- after the last words of the tale: past the tally and the Run ID
    local at, back = #lines, 0
    while at > 0 do
        local pl = ns.StripColors(lines[at]):lower():gsub("^%s+", ""):gsub("%s+$", "")
        if pl == "" then at = at - 1
        elseif back < 3 and (pl:match("^run id:") or pl:match("^bosses:") or (pl:find("|", 1, true) and pl:match("%a+:%s*%d"))
            or pl:match("^%a+:%s*[%d%s%->]+$")) then
            at, back = at - 1, back + 1
        else break end
    end
    local out = {}
    for i = 1, at do out[#out + 1] = lines[i] end
    out[#out + 1] = ""
    for _, l in ipairs(coda) do out[#out + 1] = l end
    out[#out + 1] = ""
    for i = at + 1, #lines do out[#out + 1] = lines[i] end
    return table.concat(out, "\n"), n
end

-- 0.8.3: a built-in book keeps its paragraphs' moments as "t0-t1,t0-t1"
-- (one pair a paragraph, in order). ns.StorySpans(st) reads them back:
-- { { t0, t1 }, ... }, or nil for a book from the player's AI or one
-- written before 0.8.3.
local function PackSpans(spans)
    local out = {}
    for _, s in ipairs(spans or {}) do out[#out + 1] = s[1] .. "-" .. s[2] end
    return table.concat(out, ",")
end

function ns.StorySpans(st)
    if type(st) ~= "table" or not st.quick or type(st.spans) ~= "string" or st.spans == "" then return nil end
    local out = {}
    for a, b in st.spans:gmatch("(%d+)%-(%d+)") do out[#out + 1] = { tonumber(a), tonumber(b) } end
    return #out > 0 and out or nil
end

-- Writes the built-in telling into the Story Book (replacing this run's
-- story, if it has one). Returns ok, storyId.
function ns.SaveBuiltBook(adv)
    local text, spans, _, scenes, plan = ns.BuildBook(adv)
    if not text then return false end
    local ok, id = ns.SetAdventureStory(adv.id, text)
    if ok then
        local st = ns.FindStory and ns.FindStory(id)
        -- 1.1.0: with the book go the scenes of its short tale's first
        -- page, written from the same plan (NarratorScenes.lua)
        if st then st.quick, st.spans, st.taleScenes = true, PackSpans(spans), scenes
            -- 1.3: the mark of a book the chronicler wrote, instance or open road (none = before 1.3)
            st.voice = type(plan) == "table" and (plan.voice == 2 or plan.roadKinds) and 2 or nil
        end
        ns.Debug("run", "built-in book written for " .. tostring(adv.title))
    end
    return ok, id
end

-- Worth a book: something more than the road happened
local TOLD = { engage = true, bosskill = true, wipe = true, reset = true, death = true, rez = true, danger = true,
    saved = true, interrupt = true, kill = true, level = true, quest = true, loot = true, left = true, milestone = true,
    highlight = true, note = true, chat = true, npc = true, emote = true, objective = true }
function ns.BookWorthy(adv)
    if type(adv) ~= "table" then return false end
    for _, e in ipairs(R.Events(adv)) do
        if TOLD[e.kind] then return true end
    end
    return false
end
