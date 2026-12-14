local ADDON_NAME, ns = ...

-- =========================================================
-- Saved data (0.8.0: split out of Core.lua). ns.EnsureDB makes the saved
-- file (RetoldDB) fit this version:
--   1. the upgrade steps below, each run once, in order;
--   2. the checks that run every login (defaults, missing fields).
--
-- UPGRADE STEPS. One numbered list replaces the old migratedV... flags.
-- RetoldDB.dataVersion is the number of the last step that ran.
-- Rules:
--   * Add a new step at the END, with the next number. Never reorder,
--     renumber or delete a step: players' files remember the number.
--   * A step gets the saved table and must be safe on data that is
--     missing anything (a new player's file runs every step once).
--   * Steps run BEFORE the every-login checks, so a step can't count on
--     defaults being filled in. Use the Normalize* helpers when it needs
--     them (step 7 does).
--   * Every step has a test on old-shaped data in
--     Dev/harness/scenarios/upgrades.lua.
-- Steps 1-8 are the old flags, in the order the old code ran them (not
-- by version). `legacy` names the flag a file from before 0.8.0 carries:
-- such a file has no dataVersion yet, so a step runs when its flag is
-- missing. The flags stay in old files (an older addon version still
-- reads them); new files never get them.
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

-- Slice tabs: the default tabs for a new file, else every field a tab needs
local function NormalizeTabs(db)
    if type(db.tabs) ~= "table" or #db.tabs == 0 then
        db.tabs = ns.CloneDefaultTabs()
        return
    end
    for idx, t in ipairs(db.tabs) do
        t.id = t.id or ("CUSTOM_" .. tostring(idx) .. "_" .. tostring(time()))
        t.label = (t.label and t.label ~= "") and t.label or ("Tab " .. idx)
        if t.incOoc == nil then t.incOoc = false end
        if t.incPartySay == nil then t.incPartySay = false end
        if t.incWorld == nil then t.incWorld = false end
        if t.incGuild == nil then t.incGuild = false end
        -- 0.8.2: your character's journal is on in every tab until turned off
        if t.incJournal == nil then t.incJournal = true end
        -- 0.3.1: deaths and level ups moved into the Status line
        t.incCombat = nil
        t.prefix = t.prefix or ""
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
    -- Add new steps here: { n = 47, name = "1.x: ...", run = function(db) ... end },
}

-- Runs the steps this file has not had yet. False when one failed: it is
-- in the debug log and the session's self-check, later steps wait, and the
-- next login tries again. The number of the step that failed is the
-- second value.
function ns.RunDataUpgrades(db)
    local function Try(step)
        local ok, err = pcall(step.run, db)
        if ok then
            ns.Debug("info", "saved data: step " .. step.n .. " done (" .. step.name .. ")")
        else
            ns.Debug("error", "saved data: step " .. step.n .. " failed (" .. step.name .. "): " .. tostring(err))
            -- (the saved file's report says it too: the addon carries on
            -- with data that is not fully upgraded until the next login)
            if ns.SelfCheckSeen then ns.SelfCheckSeen("data step failed", "step " .. step.n .. ": " .. tostring(err)) end
        end
        return ok
    end
    local have = tonumber(db.dataVersion)
    if not have then
        -- a file from before 0.8.0 (or a new one): the old flags say
        -- which of the first steps it already had
        local oldFile = false
        for _, step in ipairs(ns.DATA_UPGRADES) do
            if step.legacy and db[step.legacy] then oldFile = true end
        end
        have = 0
        for _, step in ipairs(ns.DATA_UPGRADES) do
            if step.legacy then
                if not db[step.legacy] then
                    if not Try(step) then return false, step.n end
                    -- an old file keeps its flags complete, so a retry
                    -- after a failed step never repeats this one
                    if oldFile then db[step.legacy] = true end
                end
                have = step.n
            end
        end
        db.dataVersion = have
    end
    for _, step in ipairs(ns.DATA_UPGRADES) do
        if step.n > have then
            if not Try(step) then return false, step.n end
            have = step.n
            db.dataVersion = have
        end
    end
    return true
end

-- The full check runs once per RetoldDB table (it also runs the
-- upgrade steps and rebuilds old Full Logs). Later calls return at once:
-- EnsureDB is called on every copy, and a slow copy was one lead in the
-- 0.4.0 Ctrl+C bug.
local LEGACY_ADDON = "RPChronicler"
local dupWarned, dupPopped = false, false

local function HasSavedContent(db)
    if type(db) ~= "table" then return false end
    if db.wipedAt then return true end
    if type(db.stories) == "table" and next(db.stories) ~= nil then return true end
    if type(db.adventures) == "table" and next(db.adventures) ~= nil then return true end
    return false
end

local pendingImportMsg = nil

local function FlushImportMsg()
    if pendingImportMsg then
        print(pendingImportMsg)
        pendingImportMsg = nil
    end
end

-- Legacy SavedVariables migration: if the user renamed WTF RPChronicler.lua
-- to Retold.lua (or upgrades with RPChroniclerDB still loaded), copy all data
-- cleanly into RetoldDB once when RetoldDB has no saved books/runs yet, then clear it.
function ns.MigrateLegacyDB()
    local ok, err = pcall(function()
        local legacy = _G.RPChroniclerDB
        if type(legacy) == "table" and next(legacy) ~= nil then
            local current = _G.RetoldDB
            if not HasSavedContent(current) then
                _G.RetoldDB = legacy
                ns._dbChecked = nil
                local nBooks = type(legacy.stories) == "table" and #legacy.stories or 0
                local msg = "Retold: Imported " .. nBooks .. (nBooks == 1 and " book" or " books") .. " from your RPChronicler save."
                pendingImportMsg = "|cffffd100Retold:|r Imported " .. nBooks .. (nBooks == 1 and " book" or " books") .. " from your RPChronicler save."
                if ns.Debug then ns.Debug("info", msg) end
            else
                if ns.Debug then ns.Debug("info", "skipped RPChroniclerDB migration: RetoldDB already has saved books/runs or wipedAt") end
            end
            _G.RPChroniclerDB = nil
        elseif legacy ~= nil then
            _G.RPChroniclerDB = nil
        end
        if type(_G.RetoldDB) ~= "table" then _G.RetoldDB = {} end
    end)
    if not ok then
        if ns.Debug then ns.Debug("error", "MigrateLegacyDB: " .. tostring(err)) end
        if type(_G.RetoldDB) ~= "table" then _G.RetoldDB = {} end
    end
end

local function LegacyAddOnLoaded()
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, LEGACY_ADDON)
        if ok then return loaded and true or false end
    end
    if IsAddOnLoaded then
        local ok, loaded = pcall(IsAddOnLoaded, LEGACY_ADDON)
        if ok then return loaded and true or false end
    end
    return false
end

local function DisableLegacyAddOn()
    if C_AddOns and C_AddOns.DisableAddOn then
        pcall(C_AddOns.DisableAddOn, LEGACY_ADDON)
    elseif DisableAddOn then
        pcall(DisableAddOn, LEGACY_ADDON)
    end
end

local DUP_MSG = "The old RPChronicler folder is still installed, so it was switched off for your next login. You can delete Interface\\AddOns\\RPChronicler once your books show in Retold."

function ns.CheckDuplicateLegacyAddOn(canPopup)
    if not LegacyAddOnLoaded() then return false end
    DisableLegacyAddOn()
    if not dupWarned then
        dupWarned = true
        print("|cffffd100Retold|r |cffff6b6b" .. DUP_MSG .. "|r")
    end
    -- (1.1.0: this file says so; the note itself is the UI's: UI_Note.lua)
    if canPopup and not dupPopped then
        dupPopped = true
        ns.Notify("duplicateAddon", DUP_MSG)
    end
    return true
end

ns.On("ADDON_LOADED", function(_, name)
    if name == ADDON_NAME then
        ns.MigrateLegacyDB()
        ns.EnsureDB()
        ns.CheckDuplicateLegacyAddOn(false)
    elseif name == LEGACY_ADDON then
        ns.CheckDuplicateLegacyAddOn(false)
    end
end)

ns.On("VARIABLES_LOADED", function()
    ns.MigrateLegacyDB()
    ns.EnsureDB()
end)

ns.On("PLAYER_LOGIN", function()
    ns.MigrateLegacyDB()
    ns.EnsureDB()
    FlushImportMsg()
    ns.CheckDuplicateLegacyAddOn(true)
end)

function ns.EnsureDB()
    ns.MigrateLegacyDB()
    if RetoldDB and ns._dbChecked == RetoldDB then return end
    RetoldDB = RetoldDB or {}
    local db = RetoldDB
    db.players = db.players or {}
    db.adventures = db.adventures or {}

    ns.RunDataUpgrades(db)

    -- (1.1.0: a player's own quickBookAsk and newsLetter are never
    -- rewritten; the defaults of those two are for new files only)

    -- Every login: settings hold a valid value, and nothing is missing
    for _, d in ipairs(ns.SETTINGS) do
        db[d.key] = ns.CoerceSetting(d, db[d.key])
    end
    if not db.lastSliceId or db.lastSliceId == "" then
        db.lastSliceId = "CHAT"
    end
    NormalizeTabs(db)
    db.logGroups = type(db.logGroups) == "table" and db.logGroups or {}
    for _, g in ipairs(ns.LOG_GROUPS) do
        if db.logGroups[g.key] == nil then db.logGroups[g.key] = true end
    end
    db.capture = type(db.capture) == "table" and db.capture or {}
    for _, c in ipairs(ns.CAPTURE_TYPES) do
        if db.capture[c.key] == nil then db.capture[c.key] = true end
    end
    -- 1.0.1: which rows the short tale's reckoning shows (Options > Short tales)
    db.taleRows = type(db.taleRows) == "table" and db.taleRows or {}
    for _, r in ipairs(ns.TALE_ROWS or {}) do
        if db.taleRows[r.key] == nil then db.taleRows[r.key] = r.on and true or false end
    end
    db.stories = type(db.stories) == "table" and db.stories or {}
    -- 0.8.2: one journal per character (Features/People/Journal.lua)
    db.journals = type(db.journals) == "table" and db.journals or {}
    -- 0.8.3: short copies of RP profiles (Features/Profiles/ProfileKeep.lua)
    db.rpProfiles = type(db.rpProfiles) == "table" and db.rpProfiles or {}
    -- (1.1 dungeons saved by themselves, the capture audit and the met
    -- live table are created by data step 28)
    NormalizePlayers(db)
    NormalizeRuns(db)
    -- 0.6.3: link stories imported without a Run ID to their recording
    if ns.RelinkStories and not ns.storiesRelinked then
        ns.storiesRelinked = true
        pcall(ns.RelinkStories)
    end
    ns._dbChecked = db
end
