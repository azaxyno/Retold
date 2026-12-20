-- Retold - BookOffer.lua (0.8.0; 0.8.3 new words; 0.8.3.1 books
-- by themselves)
-- What happens to an adventure when its recording stops. It is saved in
-- the Journal as always, and then:
--  * 0.8.3.1, "autoBook" on (the default, so nobody forgets): an
--    open-world adventure becomes a book by itself (the built-in writer,
--    Narrator.lua) and a short note says so, with Open it.
--  * A dungeon run (it ends when you leave) asks once: Make the book, or
--    Not now (nothing is written; Read the book on the run's page in the
--    Journal makes it later). Off with "quickBookAsk": with autoBook on
--    the book is then written without asking, with both off nothing is.
--  * autoBook off: every adventure asks, as before 0.8.3.1.
--  * A run still recording when you logged out, back more than an hour
--    later (a forgotten Stop): it is closed, written as a book, and a note
--    on login says so (ns.WriteForgottenRun, from Recording/Events.lua).
-- Never for a run that already has a story or where nothing happened. The
-- run stays in the Journal either way, so a telling from the player's own
-- AI can replace the book later. Asked after the loading screen.
local _, ns = ...

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

-- 1.1.0: the decision about a run (judged, kept or quiet, its counters and
-- audit line) is made the moment it ends; only the note on screen waits
local NOTE_DELAY = 4

-- a run still recording at logout is a forgotten one after this long away
ns.FORGOTTEN_AFTER = 60 * 60

ns.RegisterMessage("storyReady", { head = "Your adventure", pose = "book", exempt = true,
    dontAsk = { label = "Don't ask about books", key = "quickBookAsk", value = false,
        word = "book questions", where = "Options > Notifications" } })
ns.RegisterMessage("bookWritten", { head = "A new book", pose = "book", switch = "bookNotes" })
ns.RegisterMessage("forgottenRun", { head = "Welcome back", pose = "book", exempt = true })

-- what the note says about the run ("3 bosses, 41 minutes")
local function RunFacts(run)
    local parts = {}
    local bosses = 0
    for _ in pairs(type(run.bossKills) == "table" and run.bossKills or {}) do bosses = bosses + 1 end
    if bosses > 0 then parts[#parts + 1] = bosses .. (bosses == 1 and " boss" or " bosses") end
    local mins = math.floor((tonumber(ns.GetRunDuration(run)) or 0) / 60 + 0.5)
    if mins > 0 then parts[#parts + 1] = mins .. (mins == 1 and " minute" or " minutes") end
    return #parts > 0 and (": " .. table.concat(parts, ", ")) or ""
end

local function Title(run)
    return ns.StripColors(tostring(run.title or run.instanceName or run.zone or "this run"))
end

-- A dungeon or raid run, asked as you leave; an open-world one is not
local function Asked(run)
    return run.kind == "dungeon" or run.kind == "raid"
end

-- The question's words and its two choices, written once: the guide's
-- example note shows the same (UI_Guide.lua)
ns.BOOK_ASK = { yes = "Make the book", no = "Not now" }
function ns.BookAskSay(run)
    return "|cffeceff1" .. Title(run) .. "|r is saved" .. RunFacts(run) .. ". Make it a book now? You can also do it later from the Journal."
end

-- Writes the run's book; true and its id when it did
local function Write(run)
    local adv = ns.FindAdventure(run.id)
    if not adv or ns.RunHasStory(adv) then return false end
    -- 1.4 (Build 3): the one writer every book offer goes through never
    -- makes a book for solo play, asked or not (My Journey keeps it)
    if not ns.MintsBook(adv) then return false end
    local ok, id = ns.SaveBuiltBook(adv)
    if not ok then return false end
    print("|cffffd100Retold|r |cff5cb85cBook written:|r |cffeceff1" .. Title(run) .. "|r |cff9aa5b4(in the Library)|r")
    ns.Notify("storyAdded", id)
    ns.Notify("runChanged")
    return true, id
end

-- A run that may get a book: kept, worth one and without one yet
local function Bookable(run)
    if type(run) ~= "table" or not run.id then return false end
    if ns.RunHasStory(run) or not ns.BookWorthy(run) then return false end
    -- (a run thrown away as it ended is not offered)
    return ns.FindAdventure and ns.FindAdventure(run.id) ~= nil
end

-- =========================================================
-- 1.4 Pass 1b (the author's rule, 19 Dec): solo play lives only in My
-- Journey (zone feed, grudges, road moments, zone map). A solo session
-- never becomes a book by itself: no stand book, no NEW ribbon, no Tonight's
-- Chronicle entry, no spine, no Adventures row, no unread count. Solo
-- books saved before stay readable in Adventures with their spines, but
-- are never news again. Recording itself is untouched.
-- ONE gate, asked by every caller: ns.MintsBook(run). The story side asks
-- ns.SoloStory(st) / ns.BookIsNews(st).
-- =========================================================
-- The others in a run or a book's roster (never the owner)
local function Others(list, owner)
    local me = type(owner) == "string" and owner:lower() or ""
    local n = 0
    for _, p in ipairs(type(list) == "table" and list or {}) do
        local name = type(p) == "table" and p.name or p
        if type(name) == "string" and name ~= "" and name:lower() ~= me then n = n + 1 end
    end
    return n
end

-- (Round B1, audit A10) whose record it is: its own name, else the owner
-- the record names, else the one playing now. A very old recording saved
-- no name, and its owner then counted as a second person. Nothing is
-- written to the record.
local function OwnerName(rec)
    if type(rec.char) == "string" and rec.char ~= "" then return rec.char end
    local o = ns.OwnerOf and ns.OwnerOf(rec) or nil
    if type(o) == "string" and o ~= "" then return o end
    return ns.Me and ns.Me() or nil
end

-- A solo session: an open-world run that is not a party's, with nobody
-- else in its roster
function ns.SoloRun(run)
    if type(run) ~= "table" then return false end
    if run.kind ~= nil and run.kind ~= "world" then return false end
    if run.autoParty or ns.RunOrigin(run) == "party" then return false end
    if type(run.participants) ~= "table" then return false end
    return Others(run.participants, OwnerName(run)) == 0
end

-- Whether a run may become a book by itself (false: a solo session, which
-- My Journey keeps)
function ns.MintsBook(run)
    if type(run) ~= "table" then return false end
    return not ns.SoloRun(run)
end

-- A book of solo play: a zone volume's book, or a book of a solo session
-- (an open-world book of your own with nobody else in it). A friend's gift
-- and the first visit's example are never solo books here.
function ns.SoloStory(st)
    if type(st) ~= "table" or st.example then return false end
    if st.volumeId ~= nil then return true end
    if ns.IsGift and ns.IsGift(st) then return false end
    if st.kind ~= "world" or st.seasonId ~= nil then return false end
    if type(st.participants) ~= "table" then return false end
    return Others(st.participants, OwnerName(st)) == 0
end

-- Whether a book may stand as news: on the stand, in Tonight's Chronicle, in
-- the unread counts (never a solo book, new or old)
function ns.BookIsNews(st)
    return type(st) == "table" and not ns.SoloStory(st)
end

-- the self-check line: "solo books: N old kept, new minted 0, last solo
-- session went to My Journey"
ns.soloSeen = { minted = 0 }
function ns.SoloBooksLine()
    local old = 0
    for _, st in ipairs(ns.GetStories and ns.GetStories() or {}) do
        if type(st) == "table" and st.volumeId == nil and ns.SoloStory(st) then old = old + 1 end
    end
    local last = ns.soloSeen.last
    local line = string.format("solo books: %d old kept, new minted %d, %s", old, ns.soloSeen.minted or 0,
        last and ("last solo session went to My Journey (" .. tostring(last) .. ")") or "no solo session ended yet")
    if ns.SelfCheckNote then ns.SelfCheckNote("solo books", line) end
    return line
end

-- A solo session ended: kept quietly for My Journey, no book, no row
local function KeepSolo(run, why)
    ns.LogCaptureDecision(run, "skipped", "solo_journey")
    run.capture, run.judged, run.captureWhy = "quiet", true, "solo_journey"
    local adv = ns.FindAdventure and ns.FindAdventure(run.id)
    if adv and adv ~= run then adv.capture, adv.judged, adv.captureWhy = "quiet", true, "solo_journey" end
    ns.soloSeen.last = why or "ended"
    ns.Debug("run", "solo session kept for My Journey, no book: " .. tostring(run.title or run.zone))
    pcall(ns.SoloBooksLine)
end
ns.KeepSoloRun = KeepSolo
-- (the line is written once a session after login too, so every logout has it)
ns.On("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.After then C_Timer.After(5, function() pcall(ns.SoloBooksLine) end) else pcall(ns.SoloBooksLine) end
end)

-- "Make it a book now?" (true when asked)
function ns.OfferBook(run)
    -- 1.1.0: a book is never asked for: worthy runs become books by themselves
    -- (autoBook) and the rest wait in the Journal
    do return false end
    if not ns.Get("quickBookAsk") or not Bookable(run) then return false end
    local title = Title(run)
    Later(NOTE_DELAY, function()
        ns.Ask({ kind = "storyReady",
            say = ns.BookAskSay(run),
            box = "|cffffd100Retold|r Recording stopped: |cffeceff1" .. title .. "|r.\n" ..
                "Make it a book now? It goes on your shelf; the run stays in your Journal.",
            buttons = {
                { label = ns.BOOK_ASK.yes, boxLabel = "Make it", fn = function() Write(run) end },
                { label = ns.BOOK_ASK.no, boxLabel = "Not now", notNow = true },
            } })
    end)
    return true
end

-- 1.1: dungeon repeat-drama bar, open-world party quality gate, and
-- lightweight auto-capture decision ledger (counts only, no chat text)
local AUDIT_CAP = 50

local function DungeonMapKey(run)
    return tostring(run.instanceID or run.instanceName or run.zone or "")
end

-- 1.1.0: who may speak in a run's count: you and the people recorded with
-- you. Chat from anyone else (a city's /say, a stranger's emote) is not
-- the party's.
local function PartySpeakers(run)
    local set = {}
    local function Add(n)
        if type(n) ~= "string" or n == "" then return end
        n = ns.StripColors and ns.StripColors(n) or n
        local low = n:lower()
        set[low] = true
        set[(low:match("^(%S+)") or low)] = true
    end
    Add(run.char)
    if ns.PlayerName then Add(ns.PlayerName()) end
    for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
        Add(type(p) == "table" and p.name or p)
    end
    return set
end
-- the speaker of a timeline line: "[12:00:01] [Say] Name Surname: words"
local function LineSpeaker(line)
    local who = line:match("^%[[^%]]*%]%s*%[[^%]]*%]%s*([^:]-):%s")
    if not who then who = line:match("^%[[^%]]*%]%s*([^:]-):%s") end
    return who
end

local function CountRunSignals(run)
    local rareLoot, levels, clutch, chat = 0, 0, 0, 0
    local speakers = PartySpeakers(run)
    for _, it in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        if type(it) == "table" and (tonumber(it.q) or 0) >= 3 then rareLoot = rareLoot + 1 end
    end
    for _, line in ipairs(type(run.fullTimeline) == "table" and run.fullTimeline or {}) do
        if type(line) == "string" then
            if line:find("[LEVEL]", 1, true) then levels = levels + 1 end
            if line:find("[SAVED]", 1, true) or line:find("[DANGER]", 1, true) or line:find("[HIGHLIGHT]", 1, true) then
                clutch = clutch + 1
            end
            if line:find("[Party", 1, true) then
                chat = chat + 1
            elseif line:find("[Say]", 1, true) or line:find("[Say |", 1, true)
                or line:find("[Emote]", 1, true) or line:find("[Emote |", 1, true)
                or line:find("[Yell]", 1, true) or line:find("[Yell |", 1, true) then
                local who = LineSpeaker(line)
                who = who and (ns.StripColors and ns.StripColors(who) or who):lower()
                -- (a line whose speaker cannot be read counts as before)
                if not who or speakers[who] or speakers[who:match("^(%S+)") or who] then chat = chat + 1 end
            end
        end
    end
    return rareLoot, levels, clutch, chat
end

function ns.LogCaptureDecision(run, decision, reason)
    if type(run) ~= "table" or type(RetoldDB) ~= "table" then return nil end
    local list = type(RetoldDB.captureAudit) == "table" and RetoldDB.captureAudit or {}
    RetoldDB.captureAudit = list
    local bosses = 0
    for _ in pairs(type(run.bossKills) == "table" and run.bossKills or {}) do bosses = bosses + 1 end
    local rareLoot, levels, clutch, chat = CountRunSignals(run)
    local entry = {
        id = run.id,
        at = time(),
        kind = run.kind or "world",
        place = Title(run),
        dur = math.floor(tonumber(ns.GetRunDuration(run)) or 0),
        decision = tostring(decision or "skipped"),
        reason = tostring(reason or "unknown"),
        bosses = bosses,
        wipes = tonumber(run.wipes) or 0,
        deaths = tonumber(run.deaths) or 0,
        foes = tonumber(run.foesDefeated) or 0,
        quests = tonumber(run.questsDone) or 0,
        rareLoot = rareLoot,
        levels = levels,
        clutch = clutch,
        chat = chat,
        forgotten = false,
    }
    table.insert(list, 1, entry)
    while #list > AUDIT_CAP do table.remove(list) end
    return entry
end

function ns.MarkCaptureForgotten(runId)
    if not runId or type(RetoldDB) ~= "table" then return false end
    for _, entry in ipairs(type(RetoldDB.captureAudit) == "table" and RetoldDB.captureAudit or {}) do
        if type(entry) == "table" and entry.id == runId then
            entry.forgotten = true
            return true
        end
    end
    return false
end

function ns.BuildCaptureAuditText()
    local list = RetoldDB and RetoldDB.captureAudit
    if type(list) ~= "table" or #list == 0 then
        return "Retold Auto-Capture Audit (0 entries)\nNo automatic dungeon or party decisions recorded yet."
    end
    local lines = { string.format("Retold Auto-Capture Audit (%d %s, newest first)", #list, #list == 1 and "entry" or "entries") }
    for _, e in ipairs(list) do
        if type(e) == "table" then
            local durSec = tonumber(e.dur) or 0
            local durStr = durSec >= 60 and (math.floor(durSec / 60 + 0.5) .. "m") or (durSec .. "s")
            local stats = string.format("bosses=%d wipes=%d deaths=%d foes=%d quests=%d rare=%d lvl=%d clutch=%d chat=%d",
                tonumber(e.bosses) or 0, tonumber(e.wipes) or 0, tonumber(e.deaths) or 0,
                tonumber(e.foes) or 0, tonumber(e.quests) or 0, tonumber(e.rareLoot) or 0,
                tonumber(e.levels) or 0, tonumber(e.clutch) or 0, tonumber(e.chat) or 0)
            lines[#lines + 1] = string.format("[%s:%s] %s | %s | %s | %s%s",
                tostring(e.decision or "?"), tostring(e.reason or "?"),
                tostring(e.kind or "world"), tostring(e.place or "?"),
                durStr, stats, e.forgotten and " | FORGOTTEN" or "")
        end
    end
    return table.concat(lines, "\n")
end

-- 1.1.0: on a repeat (inside the day) a rare (blue) drop alone no longer
-- makes a book: only an epic or a set piece does (ns.DungeonPrize, asked
-- before this). Wipes, deaths, a close call, levels and party talk stay.
local function IsDramaticDungeon(run)
    if (tonumber(run.wipes) or 0) >= 1 then return true end
    if (tonumber(run.deaths) or 0) >= 2 then return true end
    if run.closest ~= nil then return true end
    local _, levels, clutch, chat = CountRunSignals(run)
    return levels >= 1 or clutch >= 1 or chat >= 4
end

-- 1.2: what makes a run worth a book, in one table (Dev/CAPTURE_AUDIT.md
-- says how to calibrate it). A new player's first books are easy to earn
-- and the bar rises in three stages, counted apart for dungeons
-- (totalAutoSavedDungeons) and open-world parties (totalAutoSavedParty):
-- books 1-2 hook, books 3-5 ramp, book 6 on is the baseline.
ns.WORTHY = {
    hookBooks = 2,      -- fewer saved than this: stage 1 (the hook)
    baselineBooks = 5,  -- this many saved or more: stage 3 (the baseline)
    DUNGEON = {
        peekSecs = 600,       -- no boss, no wipe and under this inside: a peek
        rampWindow = 21600,   -- stage 2: a visit within 6 hours is a repeat
        repeatWindow = 86400, -- stage 3: a visit within 24 hours is a repeat
        thinDeaths = 2,       -- stage 3, first visit: deaths that, with time inside, are a story
        rampRepeatChat = 2,   -- stage 2 repeat: party lines that make a book
    },
    PARTY = {
        warmup = 90,          -- seconds before a party run begins
        deleteBelow = 300,    -- together under this: nothing is kept
        deedFoes = 5,         -- (a deed: this many foes)
        deedParty = 4,        -- (a deed: this many party lines)
        stage1 = { talkLines = 2, deedKinds = 1 },
        stage2 = { talkLines = 4, talkSpeakers = 2, deedKinds = 2, roadSecs = 900, roadMinutes = 8 },
        stage3 = { talkLines = 6, talkSpeakers = 2, deedKinds = 3, roadSecs = 1500, roadMinutes = 12 },
    },
}

-- The baseline (stage 3) as the flat table older code reads: the writer asks
-- whether a hand-made party book sits below it (Stories/NarratorPlan.lua).
do
    local P, S3 = ns.WORTHY.PARTY, ns.WORTHY.PARTY.stage3
    ns.PARTY_GATE = {
        warmup = P.warmup, deleteBelow = P.deleteBelow,
        talkLines = S3.talkLines, talkSpeakers = S3.talkSpeakers,
        deedKinds = S3.deedKinds, deedFoes = P.deedFoes, deedParty = P.deedParty,
        roadSecs = S3.roadSecs, roadMinutes = S3.roadMinutes,
    }
end

-- 1 (hook), 2 (ramp) or 3 (baseline), from how many books of this kind
-- were written by themselves
local function WorthyStage(counter)
    local n = (type(RetoldDB) == "table" and tonumber(RetoldDB[counter])) or 0
    if n < ns.WORTHY.hookBooks then return 1 end
    if n < ns.WORTHY.baselineBooks then return 2 end
    return 3
end

function ns.PartyTogetherSecs(run)
    if type(run) ~= "table" then return 0 end
    local G = ns.WORTHY.PARTY
    return (tonumber(ns.GetRunDuration(run)) or 0) - G.warmup
        - (tonumber(run.afkSecs) or 0) - (tonumber(run.apartSecs) or 0)
end

-- What a party run holds, for the gate: talk lines and speakers, the kinds of
-- deeds, the minutes with an event. [APART] lines and whispers never count.
function ns.PartyGateFacts(run)
    local speakers, talk, partyLines = {}, 0, 0
    local minutes, minuteCount = {}, 0
    local own = PartySpeakers(run)
    local rareLoot, levels = 0, 0
    local danger = false
    for _, it in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        if type(it) == "table" and (tonumber(it.q) or 0) >= 3 then rareLoot = rareLoot + 1 end
    end
    for _, line in ipairs(type(run.fullTimeline) == "table" and run.fullTimeline or {}) do
        if type(line) == "string" and not line:find("[APART]", 1, true) then
            if line:find("[LEVEL]", 1, true) then levels = levels + 1 end
            if line:find("[SAVED]", 1, true) or line:find("[DANGER]", 1, true) then danger = true end
            local isParty = line:find("[Party", 1, true) ~= nil
            local countable = true
            local isOpen = line:find("[Say", 1, true) or line:find("[Yell", 1, true) or line:find("[Emote", 1, true)
            if isParty or isOpen then
                countable = false
                local who = LineSpeaker(line)
                who = who and (ns.StripColors and ns.StripColors(who) or who):lower() or nil
                local mine = who and (own[who] or own[who:match("^(%S+)") or who])
                if isParty or mine or not who then
                    countable = true
                    talk = talk + 1
                    if isParty then partyLines = partyLines + 1 end
                    speakers[who and (who:match("^(%S+)") or who) or "?"] = true
                end
            end
            -- (a busy minute: something the party did; a stranger's /say is not)
            local h, m = line:match("^%[(%d+):(%d+):%d+%]")
            if h and countable then
                local key = tonumber(h) * 60 + tonumber(m)
                if not minutes[key] then minutes[key] = true minuteCount = minuteCount + 1 end
            end
        end
    end
    local nSpeakers = 0
    for _ in pairs(speakers) do nSpeakers = nSpeakers + 1 end
    local G = ns.WORTHY.PARTY
    local kinds = 0
    if (tonumber(run.foesDefeated) or 0) >= G.deedFoes then kinds = kinds + 1 end
    if (tonumber(run.questsDone) or 0) >= 1 then kinds = kinds + 1 end
    if (tonumber(run.deaths) or 0) >= 1 or (tonumber(run.wipes) or 0) >= 1 then kinds = kinds + 1 end
    if danger then kinds = kinds + 1 end
    if levels >= 1 then kinds = kinds + 1 end
    if rareLoot >= 1 then kinds = kinds + 1 end
    if partyLines >= G.deedParty then kinds = kinds + 1 end
    return { talk = talk, speakers = nSpeakers, kinds = kinds, minutes = minuteCount }
end

-- Whether a party run's time and contents earn a book, by stage (see
-- ns.WORTHY). Returns true, "party_saved" or false, "party_short" /
-- "party_thin". (Bookable is asked by the caller.)
local function PartyGate(run)
    local W = ns.WORTHY.PARTY
    local stage = WorthyStage("totalAutoSavedParty")
    local S = W["stage" .. stage]
    local together = ns.PartyTogetherSecs(run)
    -- stage 1 keeps the five-minute bar only while the wait setting still has
    -- its default; a value the player chose wins at every stage
    local wait = tonumber(ns.Get("partyNoteWait")) or 10
    local minSecs = W.deleteBelow
    if stage ~= 1 or wait ~= (ns.SETTING.partyNoteWait and ns.SETTING.partyNoteWait.default) then minSecs = math.max(W.deleteBelow, wait * 60) end
    if together < W.deleteBelow or together < minSecs then return false, "party_short" end
    local f = ns.PartyGateFacts(run)
    if stage == 1 then
        if f.kinds >= S.deedKinds or f.talk >= S.talkLines then return true, "party_saved" end
        return false, "party_thin"
    end
    if f.talk >= S.talkLines and f.speakers >= S.talkSpeakers then return true, "party_saved" end
    if f.kinds >= S.deedKinds then return true, "party_saved" end
    if together >= S.roadSecs and f.minutes >= S.roadMinutes then return true, "party_saved" end
    return false, "party_thin"
end

function ns.AutoPartyWorthSaving(run)
    if type(run) ~= "table" then return false, "party_short" end
    local ok, why = PartyGate(run)
    if why == "party_short" and not run.earnedAt then return false, why end
    if not Bookable(run) then return false, "party_afk" end
    if run.earnedAt then return true, "party_saved" end
    return ok, why
end

-- Every minute on a recording party run (Recording/RunGrace.lua): the first
-- time it passes the gate its time is written on it (earnedAt) and told
-- ("partyEarned": the party book note goes out while the party is still there).
function ns.PartyGateTick(run)
    if type(run) ~= "table" or run.earnedAt or run.paused or ns.RunOrigin(run) ~= "party" then return end
    if not PartyGate(run) then return end
    run.earnedAt = time()
    ns.Debug("run", "party run earned its book: " .. tostring(run.title))
    ns.Notify("partyEarned", run)
end

function ns.AutoDungeonWorthSaving(run, now)
    if type(run) ~= "table" or run.kind ~= "dungeon" or not Bookable(run) then return false, "empty" end
    -- a dungeon you started by hand is a book you asked for
    if run.origin == "hand" then return true, "dungeon_hand" end
    local db = RetoldDB
    local W = ns.WORTHY.DUNGEON
    -- 1.1.0: a peek is not a book: a boss kill, a wipe or ten minutes inside
    local inside = (tonumber(ns.GetRunDuration(run)) or 0) - (tonumber(run.afkSecs) or 0)
    -- a run that switched in from the road counts only the time since it
    -- stepped in (the party's minutes outside are not time inside)
    if tonumber(run.switchedAt) and tonumber(run.startTime) then
        inside = inside - math.max(0, run.switchedAt - run.startTime)
    end
    local bosses = #(type(run.bossKills) == "table" and run.bossKills or {})
    local wipes = tonumber(run.wipes) or 0
    local deaths = tonumber(run.deaths) or 0
    if bosses == 0 and wipes == 0 and inside < W.peekSecs then return false, "door_peek" end
    local stage = WorthyStage("totalAutoSavedDungeons")
    -- the hook: anything past a peek binds, first visit or repeat
    if stage == 1 then return true, "honeymoon" end
    local mapKey = DungeonMapKey(run)
    local byMap = db and type(db.lastDungeonSaveByMap) == "table" and db.lastDungeonSaveByMap or nil
    local last = byMap and tonumber(byMap[mapKey]) or nil
    -- 1.1.0: the visit that was saved is never its own repeat
    local byRun = db and type(db.lastDungeonRunByMap) == "table" and db.lastDungeonRunByMap or nil
    if last and byRun and byRun[mapKey] ~= nil and byRun[mapKey] == run.id then last = nil end
    local t = tonumber(now) or time()
    local window = stage == 2 and W.rampWindow or W.repeatWindow
    if last and (t - last) >= 0 and (t - last) <= window then
        -- 1.1.0 (Features/Repeats): a new crew is a new story, and an epic
        -- or a set piece for you or a friend makes the book by itself
        if ns.DungeonNewCrew and ns.DungeonNewCrew(run, byRun and byRun[mapKey]) then return true, "repeat_new_crew" end
        local prize = ns.DungeonPrize and ns.DungeonPrize(run)
        if prize then
            run.prize = prize
            return true, "repeat_prize"
        end
        if IsDramaticDungeon(run) then return true, "repeat_dramatic" end
        if stage == 2 then
            -- while the ramp lasts a rare drop or a little company is enough
            local rareLoot, _, _, chat = CountRunSignals(run)
            if rareLoot >= 1 or chat >= W.rampRepeatChat then return true, "ramp_repeat" end
            -- (its own code: only a baseline repeat folds into a season)
            return false, "ramp_quiet"
        end
        return false, "repeat_quiet"
    end
    if stage == 2 then return true, "ramp_standard" end
    -- the baseline: a first visit needs a real story beat, not just time
    if bosses >= 1 or wipes >= 1 or (deaths >= W.thinDeaths and inside >= W.peekSecs) then return true, "standard" end
    return false, "dungeon_thin"
end

-- 1.1: bookbinder-voice lines for the new-book parchment slip, mixing
-- timeless all-purpose phrasing with subtle hints of what earned the ink
local saySeq = 0
function ns.BookWrittenSay(run, titleOverride)
    local isInst = type(run) == "table" and (run.kind == "dungeon" or run.kind == "raid")
    local t = "|cffeceff1" .. tostring(titleOverride or (type(run) == "table" and Title(run)) or "Your adventure") .. "|r"
    local pool = {}
    if type(run) == "table" then
        local rareLoot, levels, clutch, chat = CountRunSignals(run)
        if isInst then
            if (tonumber(run.wipes) or 0) >= 1 or (tonumber(run.deaths) or 0) >= 2 then
                pool[#pool + 1] = t .. " did not come easily, and earned its place on your shelf."
            end
            if run.closest ~= nil or clutch >= 1 then
                pool[#pool + 1] = t .. " ran near enough to the edge to earn its binding."
            end
            if chat >= 4 then
                pool[#pool + 1] = "The company kept in " .. t .. " was worth the ink; a new book waits."
            end
            if rareLoot >= 1 then
                pool[#pool + 1] = "Rare spoils among the deeds of " .. t .. " earned it a spine."
            end
            if levels >= 1 then
                pool[#pool + 1] = "You left " .. t .. " stronger than you entered; it is bound now."
            end
        else
            if run.autoParty then
                pool[#pool + 1] = "A long road in good company earned its place in ink."
            end
            if chat >= 8 then
                pool[#pool + 1] = "The company you kept was worth the ink; a new book waits."
            end
            if (tonumber(run.wipes) or 0) >= 1 or (tonumber(run.deaths) or 0) >= 2 then
                pool[#pool + 1] = "The road did not come easily, and earned its place on your shelf."
            end
            if run.closest ~= nil or clutch >= 1 then
                pool[#pool + 1] = "The road ran near enough to the edge to earn its binding."
            end
            if rareLoot >= 1 then
                pool[#pool + 1] = "Rare spoils along the road earned this journey a spine."
            end
            if levels >= 1 then
                pool[#pool + 1] = "You came off the road stronger than you began; it is bound now."
            end
        end
    end
    local general
    if isInst then
        general = {
            t .. " earned its binding, and now stands on your shelf.",
            "There was a tale in " .. t .. "; it is bound and shelved.",
            t .. " was worth the ink, and waits now in the Library.",
        }
    else
        general = {
            "There was a story on the road today; it is bound and shelved.",
            "Your time on the road earned a spine on your bookcase.",
            "This journey was worth the ink, and waits now in your Study.",
        }
    end
    saySeq = saySeq + 1
    if #pool == 0 then
        return general[((saySeq - 1) % #general) + 1]
    end
    -- Mix one all-purpose line into the matching reasons so it never feels rigid
    pool[#pool + 1] = general[((saySeq - 1) % #general) + 1]
    return pool[((saySeq - 1) % #pool) + 1]
end

-- a party book was saved: the ramp's open-world counter moves (never for a
-- simulated run, never for a run you started by hand)
local function CountPartySave(run)
    if run.rampCounted then return end
    if run.kind ~= "world" or run.isSimulated or type(RetoldDB) ~= "table" then return end
    if ns.RunOrigin(run) ~= "party" then return end
    run.rampCounted = true
    if run.rampSkip then return end   -- (a quiet run made into a book by hand: not the ramp's business)
    RetoldDB.totalAutoSavedParty = (tonumber(RetoldDB.totalAutoSavedParty) or 0) + 1
end

-- a dungeon book was saved: the honeymoon and repeat counters move
local function CountDungeonSave(run)
    -- (1.1.0: a simulated run, /retold simdungeon, never uses up the first
    -- two dungeons or sets a dungeon's last save)
    if run.rampCounted then return end
    if run.kind ~= "dungeon" or run.isSimulated or type(RetoldDB) ~= "table" then return end
    run.rampCounted = true
    -- 1.2: a dungeon started by hand does not move the ramp (its place's
    -- marks below still move: a book of that place exists, a visit soon after is a repeat)
    if ns.RunOrigin(run) ~= "hand" and not run.rampSkip then
        RetoldDB.totalAutoSavedDungeons = (tonumber(RetoldDB.totalAutoSavedDungeons) or 0) + 1
    end
    RetoldDB.lastDungeonSaveByMap = type(RetoldDB.lastDungeonSaveByMap) == "table" and RetoldDB.lastDungeonSaveByMap or {}
    RetoldDB.lastDungeonRunByMap = type(RetoldDB.lastDungeonRunByMap) == "table" and RetoldDB.lastDungeonRunByMap or {}
    RetoldDB.lastDungeonSaveByMap[DungeonMapKey(run)] = time()
    RetoldDB.lastDungeonRunByMap[DungeonMapKey(run)] = run.id
end

-- 1.2: a run judged kept with Automatic books off moves the same counters
-- at the judgement (once: run.rampCounted); the book is written later, by hand
function ns.CountKeptRun(run)
    if type(run) ~= "table" then return end
    CountDungeonSave(run)
    CountPartySave(run)
end

-- Every reason the gates give for a run kept quiet (the Journal words each:
-- UI/UI_JournalRun.lua WHY_LINES; Dev/harness/scenarios/dungeonrepeats.lua checks)
ns.QUIET_CODES = { "door_peek", "dungeon_thin", "repeat_quiet", "ramp_quiet", "empty",
    "party_short", "party_thin", "party_afk", "raid_same_lockout", "raid_repeat_quiet", "solo_journey" }

-- 0.8.3.1: the book written by itself, and a note that says so (true
-- when written). 1.1.0: the book and its counters are written at once;
-- the note comes a few seconds later.
function ns.AutoBook(run, chosen, auditReason)
    if not (chosen or ns.Get("autoBook")) or not Bookable(run) then return false end
    -- (never for a solo session, by itself or asked for: My Journey keeps it)
    if not ns.MintsBook(run) then KeepSolo(run, chosen and "book by hand refused" or "auto book refused") return false end
    local ok, id = Write(run)
    if not ok then return false end
    CountDungeonSave(run)
    CountPartySave(run)
    if auditReason then ns.LogCaptureDecision(run, "saved", auditReason) end
    local title = Title(run)
    Later(NOTE_DELAY, function()
        ns.Tell({ kind = "bookWritten", secs = 10,
            say = ns.BookWrittenSay(run, title),
            buttons = {
                { label = "Open it", fn = function() ns.Notify("openBook", id) end },
                -- 1.0: the Tell it richer page on this run (UI_CopyForAI.lua)
                { label = "Tell it richer", fn = function() ns.Notify("tellRicher", run.id) end },
                { label = "Forget", fn = function()
                    ns.MarkCaptureForgotten(run.id)
                    ns.DiscardRun(run.id)
                    print("|cffffd100Retold|r Forgot " .. title .. ".")
                end },
            } })
    end)
    return true
end

-- 1.1.0: the run's verdict. "kept": it counts (bonds, letters, a
-- companion's shared list); "quiet": judged not worth a book, it stays in
-- the Journal and counts for nobody, and goes first when the cap is hit.
-- The verdict is written on the run at once and told to anyone listening
-- ("runJudged": the party book note).
local function Judge(run, capture, why)
    run.capture = capture
    run.judged = true
    -- why it was judged so, as a code the Journal words for the player
    run.captureWhy = why
    local adv = ns.FindAdventure and ns.FindAdventure(run.id)
    if adv and adv ~= run then adv.capture, adv.judged, adv.captureWhy = capture, true, why end
    ns.Notify("runJudged", run, capture, why)
end

-- 1.1.0: a feature that judges one kind of run registers its gate here:
-- fn(run) returns true or false, and why. (Features/Repeats: raids.)
local gates = {}
function ns.RegisterBookGate(kind, fn)
    if type(kind) == "string" and type(fn) == "function" then gates[kind] = fn end
end

-- The gate a run must pass to become a book by itself: "party" for the
-- silent open-world party run, "dungeon" for a dungeon (open-world and
-- hand runs have none). Returns true, why or false, why.
local function Gate(run)
    if not ns.MintsBook(run) then return false, "solo_journey", "solo" end
    if ns.RunOrigin(run) == "party" and run.kind == "world" then
        local ok, why = ns.AutoPartyWorthSaving(run)
        return ok, why, "party"
    end
    if run.kind == "dungeon" and Bookable(run) then
        local ok, why = ns.AutoDungeonWorthSaving(run)
        return ok, why, "dungeon"
    end
    if gates[run.kind] and Bookable(run) then
        local ok, why = gates[run.kind](run)
        return ok, why, run.kind
    end
    return true, nil, nil
end

-- 1.1.0: a run judged "quiet" (not worth a book by itself) becomes a kept
-- one when the player asks for its book (the Journal's "Make the book").
-- Returns the book's id, or nil and why.
function ns.MakeQuietBook(runId)
    local run = ns.FindAdventure and ns.FindAdventure(runId)
    if type(run) ~= "table" then return nil, "That run is gone." end
    if not ns.RunHasStory(run) and not ns.MintsBook(run) then return nil, "Solo play stays in My Journey." end
    if ns.RunHasStory(run) then
        if run.capture == "quiet" then run.capture = "kept" end
        local st = ns.StoryForRun and ns.StoryForRun(run.id)
        return st and st.id or nil
    end
    -- 1.1.0: a repeat that sits in a season already has its telling there: the
    -- season's book opens, the same road is not told twice
    local season = run.seasonId and ns.SeasonOf and ns.SeasonOf(run.id)
    if season and season.storyId and ns.FindStory and ns.FindStory(season.storyId) then return season.storyId end
    if not Bookable(run) then return nil, "That run has too little in it for a book yet." end
    -- (a run the gate kept quiet, made into a book by hand, does not move the ramp)
    if run.capture == "quiet" then run.rampSkip = true end
    local made = ns.AutoBook(run, true)
    run.rampSkip = nil
    if not made then return nil, "The book could not be written." end
    run.capture = "kept"
    ns.Notify("runChanged")
    local st = ns.StoryForRun and ns.StoryForRun(run.id)
    return st and st.id or nil
end

-- 1.4: a party run too short to keep ("short", deleted right after) or
-- judged quiet and kept in the Journal with no book ("quiet") leaves the
-- same small note as a company that parted before the warm-up
-- (Recording/PartyNote.lua tells it: "shortPartyCameo"). Read from the run
-- before it goes: the others' names, what was said (never a whisper), the
-- seconds together, the place. A run that becomes a book tells nothing here.
local function LineAt(run, clock)
    local h, m, sec = tostring(clock or ""):match("^(%d+):(%d+):(%d+)$")
    local start = tonumber(run.startTime)
    if not h or not start or not date then return nil end
    local ok, t = pcall(date, "*t", start)
    if not ok or type(t) ~= "table" then return nil end
    local delta = (tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(sec)) - ((t.hour or 0) * 3600 + (t.min or 0) * 60 + (t.sec or 0))
    return start + (delta % 86400)
end
local function RunCameo(run, from)
    if type(run) ~= "table" or not ns.TellPartyCameo then return end
    if not (ns.RunOrigin(run) == "party" and run.kind == "world") then return end
    local own = PartySpeakers({ char = run.char })
    local names, named = {}, {}
    local function Add(n, classFile)
        local low = type(n) == "string" and n:lower() or ""
        local first = low:match("^(%S+)") or low
        if low == "" or own[low] or named[first] then return end
        named[first] = true
        names[#names + 1] = { name = n, classFile = classFile }
    end
    for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
        Add(type(p) == "table" and p.name or p, type(p) == "table" and p.classFile or nil)
    end
    local lines, groupSpeakers = {}, {}
    for _, line in ipairs(type(run.fullTimeline) == "table" and run.fullTimeline or {}) do
        local ch, who, text, clock = ns.CameoLineOf(line)
        if ch then
            lines[#lines + 1] = { at = LineAt(run, clock), ch = ch, who = who, text = text }
            if ch ~= "Say" and ch ~= "Yell" and ch ~= "Emote" then groupSpeakers[#groupSpeakers + 1] = who end
        end
    end
    -- (a company together only a minute or two is left out of the run's
    -- roster at its end: its core names them, in full where the party's
    -- memory or their own group talk still has it)
    for low in pairs(type(run.core) == "table" and run.core or {}) do
        local w = ns.PartyWho and ns.PartyWho(low)
        local full
        for _, who in ipairs(groupSpeakers) do
            if (who:lower():match("^(%S+)") or "") == low then full = who break end
        end
        Add((w and w.name) or full or (tostring(low):gsub("^%l", string.upper)), w and w.classFile or nil)
    end
    for _, who in ipairs(groupSpeakers) do Add(who) end
    local secs = (tonumber(ns.GetRunDuration(run)) or 0) - (tonumber(run.afkSecs) or 0) - (tonumber(run.apartSecs) or 0)
    ns.TellPartyCameo({ from = from, names = names, lines = lines, secs = secs, where = run.zone,
        at = tonumber(run.endTime) or time(), runId = from == "quiet" and run.id or nil })
end

-- When a recording stops: "asked", "written" or nil (nothing happened).
-- Judged at once (its counters and audit line too); only the notes wait.
function ns.BookForEndedRun(run)
    if type(run) ~= "table" or not run.id then return nil end
    if run.judged then return nil end
    if ns.RunHasStory(run) or not (ns.FindAdventure and ns.FindAdventure(run.id)) then
        if ns.FindAdventure and ns.FindAdventure(run.id) then Judge(run, "kept") end
        return nil
    end
    -- 1.0: "Finish the book" as you left (Recording/Events.lua) already said yes
    if ns.FinishChosen and ns.FinishChosen(run.id) then
        Judge(run, "kept")
        return Bookable(run) and ns.AutoBook(run, true) and "written" or nil
    end
    -- 1.4 Pass 1b: a solo session goes to My Journey, never a book by itself
    if not ns.MintsBook(run) then
        KeepSolo(run, "ended")
        return nil
    end
    if ns.RunOrigin(run) == "party" and run.kind == "world" then
        local ok, why = Gate(run)
        if not ok then
            ns.LogCaptureDecision(run, "skipped", why)
            -- a party that was together under five minutes leaves nothing;
            -- a longer one stays in the Journal, quiet
            if why == "party_short" and ns.PartyTogetherSecs(run) < ns.WORTHY.PARTY.deleteBelow then
                run.capture, run.judged = "quiet", true
                pcall(RunCameo, run, "short")
                ns.DeleteRun(run.id)
                return nil
            end
            Judge(run, "quiet", why)
            pcall(RunCameo, run, "quiet")
            return nil
        end
        Judge(run, "kept", why)
        if ns.Get("autoBook") then return ns.AutoBook(run, false, why) and "written" or nil end
        ns.CountKeptRun(run)
        ns.LogCaptureDecision(run, "kept", why)
        return ns.OfferBook(run) and "asked" or nil
    end
    if not Bookable(run) then Judge(run, "kept") return nil end
    local autoBook = ns.Get("autoBook")
    -- 1.2: the gate runs the same with Automatic books on or off; with it
    -- off only the WRITING waits (the Journal's "Make the book")
    if run.kind == "dungeon" or gates[run.kind] then
        local ok, why
        if run.kind == "dungeon" then ok, why = ns.AutoDungeonWorthSaving(run) else ok, why = gates[run.kind](run) end
        if not ok then
            ns.LogCaptureDecision(run, "skipped", why)
            Judge(run, "quiet", why)
            return nil
        end
        Judge(run, "kept", why)
        if autoBook then return ns.AutoBook(run, false, why) and "written" or nil end
        ns.CountKeptRun(run)
        ns.LogCaptureDecision(run, "kept", why)
        return ns.OfferBook(run) and "asked" or nil
    end
    Judge(run, "kept")
    if autoBook then return ns.AutoBook(run) and "written" or nil end
    return ns.OfferBook(run) and "asked" or nil
end

-- 0.8.3.1: a run cut short by a logout, read back more than an hour later.
-- With autoBook on it is the player's forgotten Stop: the book is written
-- and a note on login says so (true; Recording/Events.lua then does not
-- offer to resume it). Otherwise false, and the usual welcome back asks.
-- How long ago, in words, for a time away of more than an hour
function ns.AwayWords(secs)
    secs = tonumber(secs) or 0
    local h = math.floor(secs / 3600)
    if h < 2 then return "over an hour ago" end
    if h < 24 then return "about " .. h .. " hours ago" end
    local d = math.floor(h / 24)
    if d < 2 then return "a day ago" end
    return d .. " days ago"
end

function ns.WriteForgottenRun(run, now)
    if type(run) ~= "table" or not ns.Get("autoBook") then return false end
    if ns.IsMine and not ns.IsMine(run) then return false end
    local last = tonumber(run.interruptedAt or run.lastSeen or run.endTime)
    if not last or (now or time()) - last <= ns.FORGOTTEN_AFTER then return false end
    if not Bookable(run) then return false end
    -- 1.1.0: the same gate as a run that ended in front of you; a run that
    -- fails it stays in the Journal, quiet, and no question is asked
    local pass, why = Gate(run)
    if not pass and why == "solo_journey" then
        KeepSolo(run, "a logout")
        return true
    end
    if not pass then
        ns.LogCaptureDecision(run, "skipped", why)
        Judge(run, "quiet", why)
        pcall(RunCameo, run, "quiet")
        return true
    end
    local ok, id = Write(run)
    if not ok then return false end
    CountDungeonSave(run)
    CountPartySave(run)
    Judge(run, "kept", why)
    -- (10 Dec: the note says how long ago it really was, and "left the
    -- game" is not said: a disconnect or a change of character is a leaving too)
    local ago = ns.AwayWords((now or time()) - last)
    -- (asked a moment after the loading screen, as the usual welcome back is)
    Later(3, function() ns.Ask({ kind = "forgottenRun", stay = true,
        say = "Welcome back. |cffeceff1" .. Title(run) .. "|r was still being written when you left, " .. ago .. ". It is finished now, and a book on your shelf.",
        buttons = {
            { label = "Open it", fn = function() ns.Notify("openBook", id) end },
            { label = "Thank you", notNow = true },
        } }) end)
    return true
end

ns.OnRun("ended", function(run)
    -- (a run cut short by a logout is judged by the login, which knows how
    -- long the player was away: Recording/Events.lua)
    if type(run) == "table" and run.interrupted then return end
    pcall(ns.BookForEndedRun, run)
end)

-- A run that ended but was never judged (the game closed in the moment
-- between): judged at the next login. Only runs that carry a pending
-- verdict (1.1.0 and later) and ended within the last day.
ns.On("PLAYER_LOGIN", function()
    ns.EnsureDB()
    local now = time()
    for _, run in ipairs(RetoldDB.adventures or {}) do
        if type(run) == "table" and run.capture == "pending" and not run.judged and tonumber(run.endTime)
            and now - run.endTime < 86400 and not run.interrupted and ns.IsMine(run) then
            pcall(ns.BookForEndedRun, run)
        end
    end
end)
