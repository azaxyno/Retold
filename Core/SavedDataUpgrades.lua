local ADDON_NAME, ns = ...

-- =========================================================
-- The upgrade steps (1.4: split out of SavedData.lua, the steps themselves
-- unchanged). The rules for steps are written in SavedData.lua. This file
-- loads right before it and fills ns.DATA_UPGRADES and the Normalize* helpers
-- that the every-login checks share.
-- =========================================================

local function ParseLegacyInfo(infoStr)
    local lvl, race, class, guild = "", "", "", ""
    if not infoStr or infoStr == "" then return lvl, race, class, guild end
    lvl = infoStr:match("Lvl%s+(%d+)") or ""
    guild = infoStr:match("Guild:%s*<([^>]+)>") or ""
    for part in infoStr:gmatch("[^|]+") do
        local p = part:match("^%s*(.-)%s*$")
        if not p:match("^Lvl%s+") and not p:match("^Guild:") then
            local matchedClass = nil
            for _, cls in ipairs(ns.KNOWN_CLASSES) do
                if p:sub(-#cls):lower() == cls:lower() then
                    matchedClass = p:sub(-#cls)
                    race = p:sub(1, #p - #cls):match("^%s*(.-)%s*$") or ""
                    class = matchedClass
                    break
                end
            end
            if not matchedClass then race = p end
        end
    end
    return lvl, race, class, guild
end

-- The copy tabs as Copy for RP last made them (1.4: the live copy is gone;
-- only the old steps 4 to 6 below still read this shape, on an old file)
ns.DEFAULT_TRIGGER = "use my-character"
ns.TAB_FLAGS = { "incDirect", "incTarget", "incParty", "incStatus", "incQuest", "incJournal",
    "incSocial", "incPartySay", "incPartyChat", "incNpc", "incLoot", "incOoc", "incWorld", "incGuild" }
local function OldTab(id, label, on)
    local t = { id = id, label = label, prefix = ns.DEFAULT_TRIGGER }
    for _, k in ipairs(ns.TAB_FLAGS) do t[k] = on[k] and true or false end
    t.incJournal = on.incJournal ~= false
    return t
end
ns.DEFAULT_TABS = {
    OldTab("CHAT", "Chat", { incDirect = true, incTarget = true, incStatus = true, incSocial = true }),
    OldTab("WORLD", "World", { incStatus = true, incWorld = true }),
    OldTab("PARTY", "Party", { incParty = true, incPartySay = true, incPartyChat = true }),
    OldTab("GUILD", "Guild", { incGuild = true }),
    OldTab("QUEST", "Quest", { incTarget = true, incStatus = true, incQuest = true, incNpc = true }),
    OldTab("LOOT", "Loot", { incParty = true, incStatus = true, incLoot = true }),
}

-- What Copy for RP saved, by name (step 53 takes them out of the file):
-- its settings (rpCopy, quickCtrlC, copyMode, messages, knownPlayerBlocks,
-- rpReplyLength, quickNote), its tabs and the tab last used, and the three
-- key settings of 0.6.0 (quickCopyKey, quickCapture, captureTargetKey).
-- The whisper switch inside `capture` goes too (step 53 itself).
ns.COPY_LEFTOVER_KEYS = {
    "rpCopy", "quickCtrlC", "copyMode", "messages", "knownPlayerBlocks", "rpReplyLength", "quickNote",
    "tabs", "lastSliceId", "quickCopyKey", "quickCapture", "captureTargetKey",
}

-- A tab list that exists and has tabs in it (steps leave a missing or
-- empty list alone: the every-login check fills in the default tabs)
local function Tabs(db)
    if type(db.tabs) == "table" and #db.tabs > 0 then return db.tabs end
    return {}
end

-- Companions: old shapes become one record each
local function NormalizePlayers(db)
    for k, v in pairs(db.players) do
        if type(v) == "string" then
            db.players[k] = {
                note = v, level = "", race = "", class = "", guild = "",
                chatHistory = {}, lastSeen = "",
            }
        elseif type(v) == "table" then
            if v.info and v.info ~= "" and (not v.level or v.level == "") and (not v.class or v.class == "") then
                local l, r, c, g = ParseLegacyInfo(v.info)
                v.level, v.race, v.class, v.guild = l, r, c, g
            end
            v.info = nil
            v.level = v.level or ""
            v.race = v.race or ""
            v.class = v.class or ""
            v.guild = v.guild or ""
            v.note = v.note or ""
            if type(v.chatHistory) ~= "table" then
                v.chatHistory = {}
                if v.lastChat and v.lastChat ~= "" then
                    table.insert(v.chatHistory, v.lastChat)
                end
            end
            v.lastChat = nil
            v.lastSeen = v.lastSeen or ""
        end
    end
end

-- Runs: numbered shots, a reload count and a Full Log
local function NormalizeRuns(db)
    for _, adv in ipairs(db.adventures or {}) do
        adv.shots = adv.shots or {}
        -- 0.5.0: every shot is a numbered table
        for i, sh in ipairs(adv.shots) do
            if type(sh) ~= "table" then adv.shots[i] = { n = i, description = "Captured moment" }
            elseif not sh.n then sh.n = i end
        end
        adv.reloads = adv.reloads or 0
        -- 0.8.0: a run with its story keeps no stored copy (ns.ShrinkOldRuns);
        -- its Full Log is built again whenever it is opened
        if (not adv.exportText or adv.exportText == "") and not (ns.StoryForRun and ns.StoryForRun(adv.id)) then
            adv.exportText = ns.BuildAdventureFullLog(adv)
        end
    end
end

ns.DATA_UPGRADES = {
    { n = 1, legacy = "migratedV061", name = "0.6.1: fewer settings, one companion note",
      run = function(db)
        -- Merged settings keep your choice; removed ones are cleared, so
        -- their default behavior comes back.
        if db.defaultMessages ~= nil and db.messages == nil then db.messages = db.defaultMessages end
        if db.copyMode == "TWOPRESS" then db.copyMode = "INSTANT" end
        if db.autoScreenshots ~= nil and db.autoShots == nil then
            db.autoShots = (db.autoScreenshots and (db.worldAutoShots and "ALL" or "INSTANCE")) or "OFF"
        end
        if type(db.logCats) == "table" and db.logGroups == nil then
            -- a group stays on while any of its old categories was on
            db.logGroups = {}
            for _, g in ipairs(ns.LOG_GROUPS) do
                local on = false
                for _, c in ipairs(g.cats) do if db.logCats[c] ~= false then on = true end end
                db.logGroups[g.key] = on
            end
        end
        pcall(ns.MergeCompanionNotes)
        for _, k in ipairs(ns.REMOVED_SETTINGS) do db[k] = nil end
      end },
    { n = 2, legacy = "migratedV064", name = "0.6.4: dungeon recording is Ask / Always / Never",
      run = function(db)
        -- "Auto-record dungeons and raids" off stays off; on becomes Ask.
        -- The group-join prompt is gone.
        if db.autoRecord == false and db.instanceRecord == nil then db.instanceRecord = "OFF" end
        db.autoRecord, db.promptOnGroup = nil, nil
      end },
    { n = 3, legacy = "migratedV065", name = "0.6.5: Party tab without Target and Status",
      run = function(db)
        db.aiHasSkill, db.logWarnChars = nil, nil
        -- once; a player can switch them back on in Slice Tabs
        for _, t in ipairs(Tabs(db)) do
            if t.id == "PARTY" then t.incTarget, t.incStatus = false, false end
        end
      end },
    { n = 4, legacy = "migratedV32", name = "3.2: every tab has a Skill Call",
      run = function(db)
        for _, t in ipairs(Tabs(db)) do
            if t.prefix == nil or t.prefix == "" then t.prefix = ns.DEFAULT_TRIGGER end
        end
      end },
    { n = 5, legacy = "migratedV031", name = "0.3.1: new contents for the built-in tabs",
      run = function(db)
        -- Names and Skill Calls stay.
        for _, def in ipairs(ns.DEFAULT_TABS) do
            for _, t in ipairs(Tabs(db)) do
                if t.id == def.id then
                    for _, k in ipairs(ns.TAB_FLAGS) do t[k] = def[k] end
                end
            end
        end
      end },
    { n = 6, legacy = "migratedV040", name = "0.4.0: Smart tab gone, World and Guild tabs added",
      run = function(db)
        local tabs = Tabs(db)
        if #tabs > 0 then
            for i = #tabs, 1, -1 do
                if tabs[i].id == "SMART" then table.remove(tabs, i) end
            end
            for idx, def in ipairs(ns.DEFAULT_TABS) do
                local found = false
                for _, t in ipairs(tabs) do
                    if t.id == def.id then found = true end
                end
                if not found then
                    local item = {}
                    for k, v in pairs(def) do item[k] = v end
                    table.insert(tabs, math.min(idx, #tabs + 1), item)
                end
            end
        end
        if db.lastSliceId == "SMART" then db.lastSliceId = "CHAT" end
      end },
    { n = 7, legacy = "migratedV050", name = "0.5.0: companion records, stories in the Story Book",
      run = function(db)
        -- the Status line is back in Chat and World (it lived in Smart)
        for _, t in ipairs(Tabs(db)) do
            if t.id == "CHAT" or t.id == "WORLD" then t.incStatus = true end
        end
        -- these two live with their modules (Companions.lua, Stories.lua)
        -- and read companions and runs in today's shape
        NormalizePlayers(db)
        NormalizeRuns(db)
        pcall(ns.MigrateCompanions)
        pcall(ns.MigrateStories)
      end },
    { n = 8, legacy = "migratedV060", name = "0.6.0: saved Full Logs call the story skill by name",
      run = function(db)
        for _, adv in ipairs(db.adventures or {}) do
            local log = adv.exportText
            if type(log) == "string" then
                local skill = (adv.kind == "world") and ns.STORY_SKILLS.world or ns.STORY_SKILLS.dungeon
                adv.exportText = log:gsub("^use adventure story\n", "use " .. skill .. "\n", 1):gsub("^use story\n", "use " .. skill .. "\n", 1)
            end
        end
      end },
    { n = 9, name = "0.8.1: a recording that walked into a dungeon and fought its bosses is a dungeon run",
      run = function(db)
        -- (seen: a Blackfathom Deeps story that said "Open world
        -- adventure"; the run started in Ashenvale and walked in). A run
        -- or story saved as open world whose killed bosses all belong to
        -- one dungeon (the boss list in SceneData.lua) becomes that
        -- dungeon's run; its title and words stay as they are.
        local looks = ns.BOSS_LOOKS or {}
        local function Fix(rec)
            if type(rec) ~= "table" or rec.kind ~= "world" or type(rec.bossKills) ~= "table" then return end
            local where
            for _, boss in ipairs(rec.bossKills) do
                local known = type(boss) == "string" and looks[boss]
                local d = type(known) == "table" and known[3] or nil
                if not d then return end
                if where and where ~= d then return end
                where = d
            end
            if not where then return end
            rec.kind = "dungeon"
            if rec.instanceName == nil or rec.instanceName == "" or rec.instanceName == rec.zone then
                rec.startZone = rec.startZone or rec.zone
                rec.instanceName = where
            end
            rec.switchedFrom = rec.switchedFrom or "world"
        end
        for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do Fix(adv) end
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do Fix(st) end
      end },
    { n = 10, name = "0.8.1: the waiting shelf is the unfinished books",
      run = function(db)
        -- The recordings with no story yet stand on the last board as
        -- unfinished books tied with a cord. The shelf's old default name
        -- follows; a name the player chose stays.
        for _, sh in ipairs(type(db.shelves) == "table" and db.shelves or {}) do
            if type(sh) == "table" and sh.id == "waiting" and sh.name == "Waiting for their story" then
                sh.name = "Unfinished books"
            end
        end
      end },
    { n = 11, name = "0.8.1: the book's pages are cream paper",
      run = function(db)
        -- The book is printed on one light cream paper now; the dark
        -- night pages are gone, so a book set to them opens on the
        -- default paper.
        if db.bookPages == "NIGHT" then db.bookPages = nil end
      end },
    { n = 12, name = "0.8.1: a run's way is roads and stops",
      run = function(db)
        -- The first builds of the way map kept a bare point every few
        -- steps ("seconds,map,x,y"). They become roads down to their
        -- shape, the stops where you stayed and a lifted pen across a
        -- jump (WayShape.lua); a way already in that shape stays as it is.
        -- (without WayShape.lua this fails and is tried again next login)
        local shape = ns.wayShape
        local function Fix(run)
            if type(run) == "table" and type(run.way) == "table" and #run.way > 0 then
                run.way = shape.FromPoints(run.way)
            end
        end
        for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do Fix(adv) end
        Fix(db.activeRun)
      end },
    { n = 13, name = "0.8.1: every story gets its seal",
      run = function(db)
        -- 0.8.2 plan, part 8: a story is sealed as it is now (a fingerprint
        -- of its words and of its recorded facts, StoryTrust.lua), so a later
        -- change shows "Edited" on the book. Its text stays as it is: an old
        -- format is brought up to date when the book opens, with the
        -- original kept (StoryFormat.lua). A story already sealed stays.
        -- (without StoryTrust.lua this fails and is tried again next login)
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
            if type(st) == "table" and type(st.story) == "string" and st.story ~= "" and type(st.trust) ~= "table" then
                ns.SealStory(st)
            end
        end
      end },
    { n = 14, name = "0.8.2: everyone who set up before gets the guide again",
      run = function(db)
        -- The new letter (UI_Setup.lua, setup version 5) comes once to
        -- every player who signed an older one, with their choices as they
        -- are; after it the guide shows where everything is. A guide that
        -- was done, skipped or put off before is made new again for that.
        -- (A new player has signed nothing yet: nothing to do.)
        if (tonumber(db.setupVersion) or 0) >= 1 then
            db.guideDone, db.guideOffers = nil, nil
        end
      end },
    { n = 15, name = "0.8.2: a friend's book is let go of your own run",
      run = function(db)
        -- Before 0.8.2 the login relinking could tie a friend's shared book
        -- to your own run that began the same minute (and your own story
        -- could then overwrite it). A shared book never belongs to a run of
        -- yours: the link is undone on both sides, its words stay.
        local runs = {}
        for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
            if type(adv) == "table" and adv.id then runs[adv.id] = adv end
        end
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
            if type(st) == "table" and st.shared and st.runId then
                local adv = runs[st.runId]
                if adv and adv.storyId == st.id then adv.storyId = nil end
                st.runId = nil
            end
        end
      end },
    { n = 16, name = "0.8.3: Archie and the story moments are gone",
      run = function(db)
        -- Archie's switch and the three story moments (party scene, long
        -- talk, quiet recording) have no setting any more; the spot he was
        -- dragged to becomes the note's spot (UI/UI_Note.lua).
        db.archie, db.storyParty, db.storyTalk, db.storyQuiet = nil, nil, nil, nil
        if type(db.archieSpot) == "table" and db.noteSpot == nil then db.noteSpot = db.archieSpot end
        db.archieSpot = nil
      end },
    { n = 17, name = "0.8.3: each character keeps its own adventures",
      run = function(db)
        -- (Characters.lua, RunSplit.lua) A run that went on as another
        -- character of the account is split in two where that character
        -- came in. A run or book that never saved who recorded it goes to
        -- the character whose own record is nearest in time (none known:
        -- the first character to log in). Each character the file knows
        -- gets its own first run, as the account had it; with none known
        -- the first character to log in takes it (db.firstRunInherit).
        ns.SplitMixedRuns(db)
        ns.GuessOwners(db)
        local state = {}
        for _, k in ipairs(ns.FIRST_RUN_KEYS) do
            local v = db[k]
            if type(v) == "table" then
                local copy = {}
                for a, b in pairs(v) do copy[a] = b end
                v = copy
            end
            state[k] = v
        end
        local chars = ns.AccountCharacters(db)
        db.chars = type(db.chars) == "table" and db.chars or {}
        if #chars > 0 then
            for _, name in ipairs(chars) do
                if type(db.chars[name]) ~= "table" then
                    local t = {}
                    for k, v in pairs(state) do t[k] = type(v) == "table" and {} or v end
                    if type(state.hints) == "table" then for a, b in pairs(state.hints) do t.hints[a] = b end end
                    db.chars[name] = t
                end
            end
        elseif next(state) then
            db.firstRunInherit = state
        end
        for _, k in ipairs(ns.FIRST_RUN_KEYS) do db[k] = nil end
      end },
    { n = 18, name = "0.8.3: a marked moment is kept as facts",
      run = function(db)
        -- a run's (and its story's) highlights were lines of text,
        -- "[21:14:05] [Party] Bramwell Hollis: Told you." or the player's own
        -- words; each becomes a mark (Recording/Marks.lua): your own, at
        -- that time, with the line it pointed at or the words as a note
        local CHAT = { Say = true, Yell = true, Party = true, ["Party Leader"] = true, Raid = true, ["Raid Leader"] = true,
            Instance = true, ["Instance Leader"] = true, Emote = true }
        local function Mark(old)
            if type(old) ~= "string" then return old end
            local stamp, rest = old:match("^%[(%d+:%d+:%d+)%]%s*(.*)$")
            rest = rest or old
            local m = { own = true, stamp = stamp }
            local tag, who, text = rest:match("^%[([^%]]+)%]%s*(.-): (.+)$")
            local base = tag and (tag:match("^(.-)%s*|") or tag)
            if base and CHAT[base] then
                m.lines = { { who = who, text = text:sub(1, 200), ch = base } }
            elseif tag or rest:match("^%[") then
                -- (a whisper or any other kind of line: nothing of it is kept)
            elseif rest:match("^Memorable moment in ") then
                m.where = rest:match("^Memorable moment in (.+)$")
            elseif rest ~= "" then
                m.note = rest:sub(1, 200)
            end
            return m
        end
        local function Fix(owner)
            if type(owner) ~= "table" or type(owner.highlights) ~= "table" then return end
            for i, h in ipairs(owner.highlights) do owner.highlights[i] = Mark(h) end
        end
        for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do Fix(adv) end
        Fix(db.activeRun)
        for _, st in pairs(type(db.stories) == "table" and db.stories or {}) do Fix(st) end
      end },
    { n = 19, name = "0.8.3: a shelf writes only a book's name under it",
      run = function(db)
        -- the two switches for the "by" and the day under a book went
        db.shelfBy, db.shelfDate = nil, nil
      end },
    { n = 20, name = "0.8.3: the Library arranges books by where, who or when",
      run = function(db)
        -- "By character" went (a shelf holds one character's books);
        -- those shelves are arranged by where the books happened
        if db.shelfSort == "CHARACTER" then db.shelfSort = "PLACE" end
      end },
    { n = 21, name = "0.8.3: the Library opens arranged by where, once",
      run = function(db)
        -- the new Library is first seen as it was designed: by place,
        -- with its markers and contents list; "My own order" is kept and
        -- one click away
        db.shelfSort = nil
      end },
    { n = 22, name = "0.8.3: companions and the people met belong to one character",
      run = function(db)
        -- each goes to the character who met them (Core/Characters.lua);
        -- the character who logs in gets theirs back at once
        ns.SplitPeople(db)
      end },
    { n = 23, name = "0.8.3: the Library opens arranged by where again, once",
      run = function(db)
        -- a book moved between shelves in the room no longer turns on "My
        -- own order", so a shelf that was turned to it that way goes back
        -- to where the books happened; the order stays one click away
        db.shelfSort = nil
      end },
    { n = 24, name = "1.0: the Road begins with the level ups your runs recorded",
      run = function(db)
        -- each of your characters' own [LEVEL] lines becomes a step of
        -- their road (Features/Road/Road.lua); steps taken while nothing
        -- recorded were never known, so none are made up
        ns.SeedRoad(db)
      end },
    { n = 25, name = "1.0: the people you met remember on how many evenings",
      run = function(db)
        -- four new facts at the end of each met line (bosses together,
        -- whole dungeons together, evenings, the last evening); the
        -- evenings are read from the first and the last meeting
        ns.SeedMetEvenings(db)
      end },
    { n = 26, name = "1.0: the window's weather is a choice",
      run = function(db)
        -- "Weather at the window" was on or off; it is now Automatic,
        -- Clear, Rain, Fog or Snow. Off showed a clear sky, so it becomes
        -- Clear; on is Automatic, as it always took turns by the hour
        if db.roomWeather == false then db.roomWeather = "CLEAR"
        elseif db.roomWeather == true then db.roomWeather = "AUTO" end
      end },
    -- 1.0.1: the short tale (Stories/TaleBuild.lua) waits on the reading
    -- stand until it is read; every book from before stays off the stand
    { n = 27, name = "1.0.1: the tales of older books count as read",
      run = function(db)
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
            if type(st) == "table" then st.taleRead = true end
        end
      end },
    -- 1.1.0: the keys the 1.0.3 and 1.1.0 builds added, written once here
    -- (they used to be patched in on every login), and the new fields on
    -- the runs you already have: where each began, kept (they counted before),
    -- judged. A player's own choices are never touched.
    { n = 28, name = "1.1.0: saved-dungeon counters, capture audit, run origin and capture",
      run = function(db)
        db.totalAutoSavedDungeons = tonumber(db.totalAutoSavedDungeons) or 0
        if type(db.lastDungeonSaveByMap) ~= "table" then db.lastDungeonSaveByMap = {} end
        if type(db.lastDungeonRunByMap) ~= "table" then db.lastDungeonRunByMap = {} end
        if type(db.captureAudit) ~= "table" then db.captureAudit = {} end
        if type(db.metLive) ~= "table" then db.metLive = {} end
        for _, run in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
            if type(run) == "table" then
                if run.origin == nil then
                    run.origin = (run.autoParty and "party") or (run.isAuto and "door") or "hand"
                end
                if run.capture == nil then run.capture = "kept" end
                if run.judged == nil then run.judged = true end
            end
        end
      end },
    -- 1.1.0: the keys of the old action names are carried over once
    -- (UI/UI_Commands.lua); a player's own answer is never reset
    { n = 29, name = "1.1.0: old key bindings are carried over once",
      run = function(db)
        if db.bindingsCarried == nil then db.bindingsCarried = false end
      end },
    -- 1.1.0: memories from old books (Features/Recall) keep, for each
    -- character, which were shown and what the player did with them, so
    -- none repeats: keys, times and outcomes, never a word of a memory
    { n = 30, name = "1.1.0: what memories were shown, per character",
      run = function(db)
        db.chars = type(db.chars) == "table" and db.chars or {}
        for _, c in pairs(db.chars) do
            if type(c) == "table" then
                local r = type(c.recall) == "table" and c.recall or {}
                r.v = tonumber(r.v) or 1
                for _, k in ipairs({ "seen", "books", "barred", "taste", "people", "log" }) do
                    if type(r[k]) ~= "table" then r[k] = {} end
                end
                if type(r.day) ~= "table" then r.day = { n = 0, count = 0 } end
                c.recall = r
            end
        end
      end },
    -- 1.1.0 (companions overhaul): the receipts of times together that made
    -- no book (Features/People/BondReceipts.lua), one list per character:
    -- the loaded character's in db.bondReceipts, the others' beside their
    -- other people tables (chars[name].people). Nothing to carry over.
    { n = 31, name = "1.1.0: receipts of times together that made no book",
      run = function(db)
        if type(db.bondReceipts) ~= "table" then db.bondReceipts = {} end
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" and type(c.people) == "table" and type(c.people.bondReceipts) ~= "table" then
                c.people.bondReceipts = {}
            end
        end
      end },
    -- 1.1.0 (companions overhaul): "Not this one" puts someone aside for a
    -- while instead of for good (Features/People/NearFriends.lua). A pass
    -- made before it was a no for good, so each old passed-over time
    -- becomes { at, permanent = true } (Never suggest again), for the
    -- loaded character and the others (chars[name].people.metPassed).
    { n = 32, name = "1.1.0: older passes become Never suggest again",
      run = function(db)
        local function Fix(list)
            if type(list) ~= "table" then return end
            for k, v in pairs(list) do
                if type(v) ~= "table" then
                    local at = tonumber(v)
                    list[k] = at and { at = at, permanent = true } or nil
                end
            end
        end
        Fix(db.metPassed)
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" and type(c.people) == "table" then Fix(c.people.metPassed) end
        end
      end },
    -- 1.1.0 (companions overhaul): a companion's page tells the story of the
    -- evenings up to the day they joined as the letter did, then adds each
    -- later evening (UI_CompanionWords.lua). Someone who joined before has
    -- no such day, so today is it: only evenings from now on are added.
    { n = 33, name = "1.1.0: the day a companion joined",
      run = function(db)
        local function Fix(list)
            if type(list) ~= "table" then return end
            for _, e in pairs(list) do
                if type(e) == "table" and tonumber(e.addedAt) == nil then e.addedAt = time() end
            end
        end
        Fix(db.players)
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" and type(c.people) == "table" then Fix(c.people.players) end
        end
      end },
    { n = 34, name = "1.1.0: raids: older roster lists are the inner circle, hand-started raids keep the dungeon telling",
      run = function(db)
        -- (Dev/RAID_CONTRACT.md) Every person on an older run's roster was
        -- named by the five-player rules, so they are the inner circle.
        -- A run or book that was already a raid was recorded by hand under
        -- the dungeon rules: legacyRaid keeps it told by the dungeon writer.
        local function Fix(r)
            if type(r) ~= "table" then return end
            if type(r.participants) == "table" then
                for _, p in ipairs(r.participants) do
                    if type(p) == "table" and p.tier == nil then p.tier = "inner" end
                end
            end
            if r.kind == "raid" and r.legacyRaid == nil and r.isRaid == nil then r.legacyRaid = true end
        end
        for _, r in ipairs(type(db.adventures) == "table" and db.adventures or {}) do Fix(r) end
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do Fix(st) end
        Fix(db.activeRun)
      end },
    { n = 35, name = "1.1.0: raids: the early-raid slip has not been put away yet",
      run = function(db)
        if db.raidEarlyNote == nil then db.raidEarlyNote = false end
      end },
    { n = 36, name = "1.1.0: raids: a lord keeps when its first pull began and when its last try ended",
      run = function(db)
        -- (Dev/RAID_CONTRACT.md) The first raid builds wrote these two times
        -- as t and tEnd; they are firstT and lastT (seconds from the start
        -- of the night). The place's own list of lords (raidBosses,
        -- totalBosses) cannot be made up for an older night: it stays
        -- absent, and the writer then tells only the lords that were met.
        local function Fix(r)
            if type(r) ~= "table" or not r.isRaid or type(r.bosses) ~= "table" then return end
            for _, b in pairs(r.bosses) do
                if type(b) == "table" then
                    if b.firstT == nil and tonumber(b.t) then b.firstT = tonumber(b.t) end
                    if b.lastT == nil and tonumber(b.tEnd) then b.lastT = tonumber(b.tEnd) end
                    b.t, b.tEnd = nil, nil
                end
            end
        end
        for _, r in ipairs(type(db.adventures) == "table" and db.adventures or {}) do Fix(r) end
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do Fix(st) end
        Fix(db.activeRun)
      end },
    { n = 37, name = "1.1.0: raids: a stranger's call keeps no name; the raids learned so far",
      run = function(db)
        -- A raid warning or raid leader line was kept with the speaker's
        -- first name. A stranger's name is never kept: it is dropped unless
        -- it is one of the night's own inner circle. discoveredRaids is what
        -- the game itself said of each raid (ids and names of lords only).
        local function Fix(r)
            if type(r) ~= "table" or type(r.companyQuotes) ~= "table" then return end
            local inner = {}
            for _, p in ipairs(type(r.participants) == "table" and r.participants or {}) do
                local n = type(p) == "table" and p.tier ~= "company" and type(p.name) == "string" and p.name:match("^(%S+)")
                if n then inner[n:lower()] = true end
            end
            for _, q in ipairs(r.companyQuotes) do
                if type(q) == "table" and q.who ~= nil and not inner[tostring(q.who):lower()] then q.who = nil end
            end
        end
        for _, r in ipairs(type(db.adventures) == "table" and db.adventures or {}) do Fix(r) end
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do Fix(st) end
        Fix(db.activeRun)
        if type(db.discoveredRaids) ~= "table" then db.discoveredRaids = {} end
      end },
    { n = 38, name = "1.1.0: raids: set milestones earned away from a raid wait for the next raid night",
      run = function(db)
        -- (Recording/SetPending.lua) Each character keeps the most pieces of
        -- each armor set seen worn (setBest) and the set steps reached away
        -- from a raid (pendingMilestones), which the next raid night takes.
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" then
                if type(c.setBest) ~= "table" then c.setBest = {} end
                if type(c.pendingMilestones) ~= "table" then c.pendingMilestones = {} end
            end
        end
      end },
    { n = 39, name = "1.1.0: the welcome is the account's, done once",
      run = function(db)
        -- (Characters.lua: setupDone, setupShown, welcomeDone) Before
        -- 1.1.0 each character signed its own letter. An account where
        -- any character signed one, or that already keeps runs or books,
        -- has begun: it never sees the new welcome card or the example
        -- book, and its settings stay as they are. Anyone else starts
        -- dormant and meets the card at the next login.
        local began = (tonumber(db.setupVersion) or 0) >= 1
        if type(db.firstRunInherit) == "table" and (tonumber(db.firstRunInherit.setupVersion) or 0) >= 1 then began = true end
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" and (tonumber(c.setupVersion) or 0) >= 1 then began = true end
        end
        if type(db.adventures) == "table" and #db.adventures > 0 then began = true end
        if type(db.stories) == "table" and #db.stories > 0 then began = true end
        if began and tonumber(db.setupDone) == nil then
            db.setupDone = 7
            db.setupShown = true
            db.welcomeDone = true
        end
      end },
    { n = 40, name = "1.1.0: a Told freely mark stands only on a count",
      run = function(db)
        -- (Stories/StoryStrays.lua) From 1.1.0 an AI telling is marked
        -- "Told freely" only where a number differs from the recording.
        -- A mark kept before for names, bosses, items or quotes alone is
        -- cleared; one with a count keeps only its counts. A friend's
        -- book (trust.from.free, a number only) is left as it is.
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
            local free = type(st) == "table" and type(st.trust) == "table" and st.trust.free or nil
            if type(free) == "table" then
                local kept = {}
                for _, e in ipairs(type(free.list) == "table" and free.list or {}) do
                    if tostring(e):match("^count:") then kept[#kept + 1] = e end
                end
                st.trust.free = #kept > 0 and { n = #kept, list = kept } or nil
            end
        end
      end },
    { n = 41, name = "1.1.0: a season of the same road; how long a set piece was missing",
      run = function(db)
        -- (Features/Repeats/Seasons.lua) seasons[id] is one living book for
        -- quiet repeats of one dungeon with the same crew: { id, char, key,
        -- place, core = { names }, firstAt, lastAt, entries = { { runId, at,
        -- secs, kills, wipes, deaths, finds, joined } }, storyId }.
        -- (Recording/SetPending.lua) chars[name].setGrind[setKey] =
        -- { missingSinceT, sourceKills }: since when a set had a piece
        -- missing and how many kills of its source came meanwhile (and,
        -- optional, places = { [instance] = true }, doneAt, doneItem,
        -- setName). Both
        -- start empty: keys, times and counts only.
        if type(db.seasons) ~= "table" then db.seasons = {} end
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" and type(c.setGrind) ~= "table" then c.setGrind = {} end
        end
      end },
    { n = 42, name = "1.1.0: an account with companion notes has begun",
      run = function(db)
        -- (Characters.lua: setupDone) Step 39 counted a signed letter, a
        -- run or a book. A 1.0.3 account that only copied scenes and kept
        -- notes on companions has begun as well: it stays on.
        if tonumber(db.setupDone) == nil and type(db.players) == "table" and next(db.players) ~= nil then
            db.setupDone = 7
            db.setupShown = true
            db.welcomeDone = true
        end
      end },
    { n = 43, name = "1.2: characters are kept by name and realm",
      run = function(db)
        -- (Core/Characters.lua, B5) chars["First Last"] becomes
        -- chars["First Last-Realm"], bound to the realm of this login (the
        -- author's ruling: an account's old keys belong to the realm it
        -- plays). When the game can't name the realm yet, nothing moves
        -- here: ns.CharState binds each bare key at its character's next
        -- login. A realm key already there keeps its own values; the bare
        -- one only fills what it lacks. db.peopleOf follows. Runs and books
        -- are not touched (an old one goes by the name alone). The keys a
        -- character's table may hold from 1.2 (guid, class, level, name,
        -- seenAt, renameAsked) start empty and are written at login.
        local realm = ns.MyRealm and ns.MyRealm() or nil
        if not realm or type(db.chars) ~= "table" then return end
        local bare = {}
        for k, t in pairs(db.chars) do
            if type(k) == "string" and type(t) == "table" and not k:find("-", 1, true) then bare[#bare + 1] = k end
        end
        table.sort(bare)
        for _, k in ipairs(bare) do
            local nk, t = k .. "-" .. realm, db.chars[k]
            local have = db.chars[nk]
            if type(have) == "table" then
                for f, v in pairs(t) do if have[f] == nil then have[f] = v end end
            else
                db.chars[nk] = t
            end
            db.chars[k] = nil
        end
        if type(db.peopleOf) == "string" and db.peopleOf ~= "" and not db.peopleOf:find("-", 1, true) then
            db.peopleOf = db.peopleOf .. "-" .. realm
        end
      end },
    -- 1.2 (Features/People/ImportCore.lua): whom each character hid from
    -- the import list or removed after an import, so no import brings
    -- them back. Per character beside metPassed: the loaded one's in
    -- db.importDismissed, the others' in chars[name].people.importDismissed.
    -- Starts empty: { ["First Last"] = { at, source } }.
    { n = 44, name = "1.2: people hidden from imports",
      run = function(db)
        if type(db.importDismissed) ~= "table" then db.importDismissed = {} end
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" and type(c.people) == "table" and type(c.people.importDismissed) ~= "table" then
                c.people.importDismissed = {}
            end
        end
      end },
    -- 1.2 (Stories/BookOffer.lua, ns.WORTHY): open-world party books are
    -- counted apart from dungeon books, so the onboarding ramp (books 1-2
    -- easy, 3-5 a little more, 6 on the baseline) runs once per kind. A
    -- player who already has party books starts at what they have, so a
    -- veteran does not go back to the first stage.
    { n = 45, name = "1.2: party books are counted for the onboarding ramp",
      run = function(db)
        if tonumber(db.totalAutoSavedParty) then return end
        local n = 0
        for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
            if type(st) == "table" and st.runId then
                for _, run in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
                    if type(run) == "table" and run.id == st.runId then
                        if run.origin == "party" and run.kind == "world" and not run.isSimulated then n = n + 1 end
                        break
                    end
                end
            end
        end
        db.totalAutoSavedParty = n
      end },
    -- 1.2 (Stories/BookOffer.lua Judge): a run judged quiet before 1.2 has no
    -- captureWhy. The capture audit (the ring of 50) still holds the reason
    -- for the recent ones: copy it onto the run. A run the ring no longer
    -- holds keeps the generic line. Nothing else changes.
    { n = 46, name = "1.2: quiet runs keep their reason",
      run = function(db)
        local ring = type(db.captureAudit) == "table" and db.captureAudit or {}
        local why = {}
        for _, e in ipairs(ring) do
            if type(e) == "table" and e.decision == "skipped" and e.id ~= nil
                and type(e.reason) == "string" and e.reason ~= "" and why[e.id] == nil then
                why[e.id] = e.reason   -- (newest first: the latest verdict wins)
            end
        end
        for _, run in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
            if type(run) == "table" and run.capture == "quiet" and run.captureWhy == nil
                and run.id ~= nil and why[run.id] then
                run.captureWhy = why[run.id]
            end
        end
      end },
    -- 1.4 (Solo Living Volumes): every character gets empty places for its
    -- volumes, grudges and signature gear, and the account counts the solo
    -- volumes it has kept. A place that already holds a table is left alone,
    -- so the step is safe to run twice.
    { n = 47, name = "1.4: volumes, grudges and signature gear per character",
      run = function(db)
        if type(db.chars) == "table" then
            for _, c in pairs(db.chars) do
                if type(c) == "table" then
                    if type(c.volumes) ~= "table" then c.volumes = {} end
                    if type(c.grudges) ~= "table" then c.grudges = {} end
                    if type(c.sigGear) ~= "table" then c.sigGear = {} end
                end
            end
        end
        if type(db.totalSoloVolumes) ~= "number" then db.totalSoloVolumes = 0 end
      end },
    -- 1.4: whispers leave the saved file. A recording loses its whisper
    -- lines (the timeline and the Full Log text), a companion loses the
    -- whispers kept in its chat history, and a raid night's person who was
    -- close only for a whisper is just someone met. Books already written
    -- keep their words. Safe to run twice.
    { n = 48, name = "1.4: whispers leave the saved file",
      run = function(db)
        -- a whisper line as the timeline or a log writes it: "[21:14:05] [Whisper] ..."
        local function IsWhisper(line)
            return type(line) == "string" and line:match("^%[[^%]]*%]%s*%[Whisper[%s|%]%-]") ~= nil
        end
        local function Strip(list)
            if type(list) ~= "table" then return end
            local n = #list
            local j = 0
            for i = 1, n do
                local v = list[i]
                if not IsWhisper(v) then j = j + 1; list[j] = v end
            end
            for i = j + 1, n do list[i] = nil end
        end
        for _, run in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
            if type(run) == "table" then
                Strip(run.fullTimeline)
                if type(run.exportText) == "string" and run.exportText:find("[Whisper", 1, true) then
                    local out = {}
                    for line in (run.exportText .. "\n"):gmatch("(.-)\n") do
                        if not IsWhisper(line) then out[#out + 1] = line end
                    end
                    run.exportText = table.concat(out, "\n")
                end
                for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
                    if type(p) == "table" and p.why == "whisper" then p.why = "met" end
                end
            end
        end
        for _, p in pairs(type(db.players) == "table" and db.players or {}) do
            if type(p) == "table" and type(p.chatHistory) == "table" then
                local n = #p.chatHistory
                local j = 0
                for i = 1, n do
                    local v = p.chatHistory[i]
                    if not (type(v) == "string" and v:match("^%[Whisper[%s|%]]")) then j = j + 1; p.chatHistory[j] = v end
                end
                for i = j + 1, n do p.chatHistory[i] = nil end
            end
        end
      end },
    -- 1.4: the character's sex (the game's 2 or 3) is kept on its table, so
    -- a book of another character on the account says she or he. It is
    -- written at every login (Core/CharRename.lua); this step fills the
    -- character logged in now when the game can tell, and cleans a stray
    -- value. A character not played again keeps no sex: its books say they.
    { n = 49, name = "1.4: the character's sex",
      run = function(db)
        if type(db.chars) ~= "table" then return end
        for _, c in pairs(db.chars) do
            if type(c) == "table" and c.sex ~= nil and c.sex ~= 2 and c.sex ~= 3 then c.sex = nil end
        end
        local me = ns.MyCharKey and ns.MyCharKey()
        local c = me and db.chars[me]
        if type(c) == "table" and c.sex == nil and UnitSex then
            local ok, v = pcall(UnitSex, "player")
            v = ok and ns.SafeNum(v) or nil
            if v == 2 or v == 3 then c.sex = v end
        end
      end },
    -- 1.4: every volume keeps true running counts (deaths, foes, quests,
    -- levels) beside its cards, so pruning old cards never lowers the totals
    -- a book prints. A volume that has none starts from the cards it still
    -- holds; one that has them is only lifted to at least that. A stranger's
    -- raise with no fall beside it counts as the fall. Safe to run twice.
    { n = 50, name = "1.4: running counts on each volume",
      run = function(db)
        if type(db.chars) ~= "table" then return end
        local FIELD = { death = "deaths", elite = "foes", rare = "foes", revenge = "foes", quest_turn = "quests", level = "levels" }
        for _, c in pairs(db.chars) do
            for _, vol in pairs(type(c) == "table" and type(c.volumes) == "table" and c.volumes or {}) do
                if type(vol) == "table" then
                    local own = { deaths = 0, foes = 0, quests = 0, levels = 0 }
                    for _, b in ipairs(type(vol.beats) == "table" and vol.beats or {}) do
                        local f = type(b) == "table" and (FIELD[b.kind] or (b.countsDeath and "deaths")) or nil
                        if f then own[f] = own[f] + 1 end
                    end
                    if type(vol.totals) ~= "table" then vol.totals = {} end
                    for k, n in pairs(own) do
                        local have = tonumber(vol.totals[k]) or 0
                        vol.totals[k] = math.max(have, n)
                    end
                end
            end
        end
      end },
    -- 1.4: a zone book opened again is bound again like any other, twelve
    -- levels after the level it was opened again at (reopenLv). A book opened
    -- again before this build has none: the character logged in now counts
    -- from the level it has at this step; another character's books get it at
    -- its next login (the bind check fills it). A stray value is cleaned.
    { n = 51, name = "1.4: the level a book was opened again at",
      run = function(db)
        if type(db.chars) ~= "table" then return end
        local me = ns.MyCharKey and ns.MyCharKey()
        local lv
        if UnitLevel then
            local ok, v = pcall(UnitLevel, "player")
            lv = ok and ns.SafeNum(v) or nil
            if lv and lv <= 0 then lv = nil end
        end
        for key, c in pairs(db.chars) do
            for _, vol in pairs(type(c) == "table" and type(c.volumes) == "table" and c.volumes or {}) do
                if type(vol) == "table" then
                    if vol.reopenLv ~= nil and (vol.reopened ~= true or not tonumber(vol.reopenLv)) then vol.reopenLv = nil end
                    if vol.reopened == true and vol.reopenLv == nil and key == me and lv then vol.reopenLv = lv end
                end
            end
        end
      end },
    -- 1.4 (the book button): "The book button opens" offers the Study, My
    -- Journey or Adventures. A saved VOLUME (the current volume) is now
    -- JOURNEY, a saved LIBRARY is ADVENTURES; anything else is the Study.
    -- Safe to run twice.
    { n = 52, name = "1.4: the book button opens the Study, My Journey or Adventures",
      run = function(db)
        local v = db.openTo
        if v == nil then return end
        if v == "VOLUME" or v == "JOURNEY" then db.openTo = "JOURNEY"
        elseif v == "LIBRARY" or v == "ADVENTURES" then db.openTo = "ADVENTURES"
        else db.openTo = "STUDY" end
      end },
    -- 1.4: Copy for RP is gone (package 1B), and what it saved goes too:
    -- its settings, its tabs and the tab last used, and the whisper switch
    -- of the chat it kept. Nothing reads any of these since 1.4.0 (the
    -- keys were found in the 1.3 code: Core/Core.lua, Core/Tabs.lua,
    -- UI/UI_Copy.lua, Recording/Snapshot.lua, UI/UI_OptionsCopy.lua). The
    -- three oldest key names were cleared by step 1 already; a file that
    -- somehow still holds one loses it here too. Every character's table
    -- is cleaned of the same names (none was ever written there). The
    -- story templates and the plain copy box are not Copy for RP: they stay.
    -- Only names are noted (self-check "data step 53"), never a value.
    -- Safe to run twice.
    { n = 53, name = "1.4: Copy for RP's saved keys leave the file",
      run = function(db)
        local KEYS = ns.COPY_LEFTOVER_KEYS
        local gone = {}
        local function Take(t, where)
            for _, k in ipairs(KEYS) do
                if t[k] ~= nil then
                    t[k] = nil
                    gone[#gone + 1] = where .. k
                end
            end
        end
        Take(db, "")
        if type(db.capture) == "table" and db.capture.whisper ~= nil then
            db.capture.whisper = nil
            gone[#gone + 1] = "capture.whisper"
        end
        local chars = 0
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" then
                local before = #gone
                Take(c, "char.")
                if #gone > before then chars = chars + 1 end
            end
        end
        ns.copyLeftoversRemoved = gone
        local line = #gone .. " removed" .. (#gone > 0 and (": " .. table.concat(gone, ", ")) or "")
            .. (chars > 0 and (" (" .. chars .. " characters)") or "")
        if ns.SelfCheckNote then ns.SelfCheckNote("data step 53", line:sub(1, 240)) end
        if ns.Debug then ns.Debug("info", "data step 53: " .. line) end
      end },
    -- 1.4: step 48 cleaned the whispers of the character logged in then;
    -- a companion under any other character on the account (the people kept
    -- per character) could still hold whisper lines in its chat history. This
    -- step walks every character and strips them the same way. Safe to run twice.
    { n = 54, name = "1.4: whispers leave every character's companions",
      run = function(db)
        local function Clean(people)
            if type(people) ~= "table" then return end
            for _, p in pairs(type(people.players) == "table" and people.players or {}) do
                if type(p) == "table" and type(p.chatHistory) == "table" then
                    local n = #p.chatHistory
                    local j = 0
                    for i = 1, n do
                        local v = p.chatHistory[i]
                        if not (type(v) == "string" and v:match("^%[Whisper[%s|%]]")) then j = j + 1; p.chatHistory[j] = v end
                    end
                    for i = j + 1, n do p.chatHistory[i] = nil end
                end
            end
        end
        for _, c in pairs(type(db.chars) == "table" and db.chars or {}) do
            if type(c) == "table" then Clean(c.people) end
        end
      end },
    -- Add new steps here: { n = 55, name = "1.x: ...", run = function(db) ... end },
}

-- Shared with the every-login checks in SavedData.lua
ns.SavedDataNormalize = { Players = NormalizePlayers, Runs = NormalizeRuns }
