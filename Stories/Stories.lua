local ADDON_NAME, ns = ...

-- =========================================================
-- Stories: story storage (RetoldDB.stories) and import. 0.8.0 split
-- the rest out: StoryMeta.lua (the details read from a story's text),
-- StoryDecor.lua (boss icons, items, auto-color, emblems), Shelves.lua
-- (chronicles and shelves) and Features/Sharing/SharedStories.lua. The
-- story templates the AI follows are in Templates.lua.
-- =========================================================
local BOOK_FIELDS = { "title", "instance", "duration", "zone", "date", "party", "kills", "wipes", "deaths", "chapters",
    "foes", "quests", "levels", "cover", "back", "highlights" }

-- =========================================================
-- Stories (0.5.0): RetoldDB.stories, kept apart from the recordings, so
-- deleting a recording never deletes its story. Each story keeps its own
-- copy of the run's details (title, zone, roster, bosses, shots ...) at
-- its top level, so every helper that reads a run reads a story too.
--   { id, runId, story, book, importedAt, title, zone, kind, ... }
-- 0.8.2 plan, part 8: plus format, original and trust (StoryFormat.lua,
-- StoryTrust.lua)
-- =========================================================
local STORY_META = { "code", "title", "zone", "instanceName", "kind", "startDate", "endDate", "startTime", "endTime",
    "participants", "bossKills", "bossInfo", "wipes", "deaths", "foesDefeated", "killCounts", "kills", "shots",
    "places", "levelStart", "levelEnd", "questsDone", "coin", "keyLoot", "highlights", "metCompanions",
    "pvpKills", "pvpDeaths", "skills", "milestones", "lastSeen",
    -- 0.6.3: the cover (who and what they wore), name fixes, version stamp
    "char", "gear", "fixes", "addonVersion", "clientBuild",
    -- 1.2: the recorder's realm (two characters of one name on two realms)
    "realm",
    -- 0.6.4: the story scene (dungeon art)
    "ejInstance",
    -- 1.4: the game's instance id (a book made from an open-world run has none: Recording/RunReport.lua)
    "instanceID",
    -- 0.7.0: your look on the run (for shared books)
    "look",
    -- 1.1.0: a raid night's facts (Dev/RAID_CONTRACT.md)
    "isRaid", "raidSize", "legacyRaid", "companyCount", "companyQuotes", "bosses", "totalBosses", "raidBosses", "breaks",
    "innerAttendance", "lockout", "setMilestones", "lootHighlight", "pendingMilestones",
    -- 1.1.0: a set made whole on the run, yours or a friend's (Recording/SetGrind.lua)
    "setGrindEnd", "friendSets" }

local function DeepCopy(v, depth)
    if type(v) ~= "table" then return v end
    depth = depth or 0
    if depth > 6 then return nil end
    local t = {}
    for k, x in pairs(v) do t[k] = DeepCopy(x, depth + 1) end
    return t
end

local function CopyRunMeta(st, adv)
    for _, k in ipairs(STORY_META) do
        if adv[k] ~= nil then st[k] = DeepCopy(adv[k]) end
    end
    st.duration = ns.GetRunDuration(adv)
    -- 0.6.3: the story's copy of the run reads the fixed names
    if ns.FixRunCopy then pcall(ns.FixRunCopy, st) end
end

local function Stories()
    RetoldDB.stories = type(RetoldDB.stories) == "table" and RetoldDB.stories or {}
    return RetoldDB.stories
end

-- This character's books, newest import first (0.8.3: each character
-- keeps its own; `who` asks for another character's, Characters.lua)
function ns.GetStories(who)
    if not RetoldDB then return {} end
    local list = {}
    for _, st in ipairs(Stories()) do
        if type(st) == "table" and (st.story or "") ~= "" and ns.BelongsTo(st, who) then table.insert(list, st) end
    end
    -- the first visit's example book stands with them while the guide
    -- runs; it is never in the saved data (FirstVisit.lua)
    local ex = ns.state and ns.state.example
    if ex then table.insert(list, ex) end
    table.sort(list, function(x, y) return (x.importedAt or 0) > (y.importedAt or 0) end)
    return list
end

function ns.FindStory(id)
    if not id or not RetoldDB then return nil end
    local ex = ns.state and ns.state.example
    if ex and ex.id == id then return ex end
    for _, st in ipairs(Stories()) do
        if st.id == id then return st end
    end
    return nil
end

-- 1.0 (the author): a book a friend gave you. It stands on your shelf to read,
-- and never counts as yours: no companion, letter, look, place, title or
-- tally of yours is ever taken from it.
function ns.IsGift(st)
    return type(st) == "table" and st.shared ~= nil
end

-- The story written from a run, or nil
function ns.StoryForRun(runId)
    if not runId or not RetoldDB then return nil end
    for _, st in ipairs(Stories()) do
        if st.runId == runId and (st.story or "") ~= "" then return st end
    end
    return nil
end

function ns.RunHasStory(adv)
    return adv and ns.StoryForRun(adv.id) ~= nil or false
end

-- The recording a story came from, if it still exists
function ns.StoryRun(st)
    return st and st.runId and ns.FindAdventure(st.runId) or nil
end

local function NewStoryId()
    return "s" .. tostring(time()) .. "_" .. tostring(math.random(100, 999))
end

local function ApplyBook(st, cleaned)
    -- 1.0.1: the AI's short tale (TaleBuild.lua) is for the two pages, not
    -- the book; a book without one keeps none from before
    local tale
    st.story, tale = ns.TakeShortTale(st.story)
    cleaned = st.story
    st.taleScenes = tale
    local okMeta, meta = pcall(ns.ParseStoryMeta, cleaned)
    if not okMeta or type(meta) ~= "table" then meta = {} end
    local old = type(st.book) == "table" and st.book or {}
    local edited = type(old.edited) == "table" and old.edited or {}
    local book = { edited = edited, importedAt = time() }
    for _, k in ipairs(BOOK_FIELDS) do
        if edited[k] then book[k] = old[k] else book[k] = meta[k] end
    end
    st.book = book
    -- 0.6.1: the "Title:" label is for Retold; the reader shows the title alone
    if meta.title then st.story = ns.StripTitleLabel(st.story) end
    -- 1.0: a capital on each main word, and no title two of your books
    -- share (BookTitles.lua); a friend's gift and a title written by hand
    -- stay as they are
    if book.title and not edited.title and not st.shared and not st.example and ns.UniqueBookTitle then
        local was = book.title
        book.title = ns.UniqueBookTitle(was, ns.TakenBookTitles(st.id))
        if book.title ~= was then
            st.story = ns.ReplaceBookTitle(st.story, was, book.title)
            meta.title = book.title
        end
    end
    -- 0.8.0: the cover lines are for the covers, not the pages
    if meta.cover or meta.back then st.story = ns.StripCoverLines(st.story) end
    -- 0.8.2 plan, part 8: a story that comes in is in today's format and
    -- gets its seal (StoryFormat.lua, StoryTrust.lua); a shared book adds
    -- what its sender said after this
    ns.StampStoryFormat(st)
    ns.SealStory(st)
    return meta
end

-- For the other story files (shared stories)
ns.storyStore = { List = Stories, NewId = NewStoryId, ApplyBook = ApplyBook }

-- Imports (or re-imports) the story of a run. Returns true and the story id.
function ns.SetAdventureStory(advId, rawStoryText)
    ns.EnsureDB()
    -- Normalizes || -> |, strips code fences and Markdown, maps non-ASCII
    -- glyphs to ASCII, and auto-closes dangling color escapes (see Text.lua)
    local cleaned = ns.CleanStoryHeader(ns.StripRunIdLine(ns.NormalizeStoryText(rawStoryText)))
    local adv = ns.FindAdventure(advId)
    if not adv then return false end
    local st = ns.StoryForRun(adv.id)
    if not st then
        st = { id = NewStoryId(), runId = adv.id }
        table.insert(Stories(), 1, st)
    end
    CopyRunMeta(st, adv)
    -- (0.8.3: the book belongs to the run's character)
    st.owner = ns.OwnerOf(adv) or st.owner
    local ok, colored = pcall(ns.AutoColorStory, cleaned, st)
    if ok and type(colored) == "string" then cleaned = colored; st.autoColored = ns.AUTOCOLOR_VERSION end
    st.story = cleaned
    st.quick = nil   -- 0.6.4: a story from an AI replaces a Quick Chronicle
    st.voice, st.prevTell = nil, nil   -- (1.3: no chronicler mark on an AI telling; SaveBuiltBook sets it again)
    st.taleRead, st.taleTold = nil, nil   -- 1.0.1: its short tale is new again
    st.importedAt = time()
    st.importedWith = ns.VERSION
    adv.storyId = st.id
    local meta = ApplyBook(st, cleaned)
    ns.Debug("run", string.format("story imported for %s (%d chars, %d chapters)", tostring(meta.title or adv.title), #cleaned, #(meta.chapters or {})))
    return true, st.id
end

-- 1.1.0: the book of a season of the same road (Features/Repeats/
-- Seasons.lua): one book over many quiet runs, so it is tied to none of
-- them (each run keeps its own Make the book). `meta` holds the facts a
-- book keeps at its top level: owner, char, kind, zone, instanceName,
-- instanceID, ejInstance, participants, startTime, endTime, startDate,
-- wipes, deaths, look, gear. Written again with each new entry; a title
-- the player changed by hand stays. Returns ok, storyId.
local SEASON_META = { "char", "kind", "zone", "instanceName", "instanceID", "ejInstance", "participants",
    "startTime", "endTime", "startDate", "endDate", "wipes", "deaths", "look", "gear" }
function ns.SetSeasonStory(seasonId, rawStoryText, meta)
    ns.EnsureDB()
    if not seasonId or type(rawStoryText) ~= "string" or rawStoryText == "" then return false end
    local st
    for _, s in ipairs(Stories()) do
        if type(s) == "table" and s.seasonId == seasonId then st = s break end
    end
    if not st then
        st = { id = NewStoryId(), seasonId = seasonId }
        table.insert(Stories(), 1, st)
    end
    meta = type(meta) == "table" and meta or {}
    for _, k in ipairs(SEASON_META) do st[k] = DeepCopy(meta[k]) end
    st.owner = meta.owner or meta.char or st.owner
    -- (1.4: stamped with the version when made or rebuilt, so the Journal and
    -- a shared bundle never call a season's book "from an older version")
    st.addonVersion = ns.VERSION
    -- a telling the player put in (SetStoryText clears `quick`) stays: only
    -- the facts above follow the road
    if st.quick ~= true and (st.story or "") ~= "" then return true, st.id end
    st.title = meta.title or st.title
    local cleaned = ns.CleanStoryHeader(ns.NormalizeStoryText(rawStoryText))
    local ok, colored = pcall(ns.AutoColorStory, cleaned, st)
    if ok and type(colored) == "string" then cleaned = colored; st.autoColored = ns.AUTOCOLOR_VERSION end
    st.story = cleaned
    st.quick = true
    st.taleRead, st.taleTold = nil, nil
    st.importedAt = st.importedAt or time()
    st.importedWith = ns.VERSION
    ApplyBook(st, cleaned)
    return true, st.id
end

-- 1.4: the book of a living volume (a character's road through one zone,
-- or one month at level 60). Like a season's book it stands on no run:
-- it carries `volumeId` and never a `runId`. The differences:
--  * it is written again whenever the volume asks (lazily: on open and at
--    logout), and a rebuild never makes it "new" again: its read mark
--    and its first day on the shelf stay;
--  * a telling the owner put in (SetStoryText clears `quick`) keeps its
--    words and its scenes; only the small facts in `meta` follow the road;
--  * "storyAdded" is told once, when the book is first made.
-- vol: the volume (its `id` is the key; a plain id is taken too). scenes:
-- the volume's cards for the pages, kept as given (a copy). meta: the
-- facts a book keeps at its top level (owner, char, kind, zone, place,
-- mapId, startTime, endTime, startDate, endDate, levelStart, levelEnd,
-- deaths, look, gear, title). Returns ok, storyId, made (true the first time).
local VOLUME_META = { "char", "kind", "zone", "place", "mapId", "startTime", "endTime", "startDate", "endDate",
    "levelStart", "levelEnd", "deaths", "look", "gear" }
function ns.SetVolumeStory(vol, rawStoryText, scenes, meta)
    ns.EnsureDB()
    local volumeId = type(vol) == "table" and vol.id or vol
    if volumeId == nil or volumeId == "" or type(rawStoryText) ~= "string" or rawStoryText == "" then return false end
    local st
    for _, s in ipairs(Stories()) do
        if type(s) == "table" and s.volumeId == volumeId then st = s break end
    end
    local made = false
    if not st then
        st = { id = NewStoryId(), volumeId = volumeId, quick = true }
        table.insert(Stories(), 1, st)
        made = true
    end
    st.runId = nil
    meta = type(meta) == "table" and meta or {}
    for _, k in ipairs(VOLUME_META) do
        if meta[k] ~= nil then st[k] = DeepCopy(meta[k]) end
    end
    st.kind = st.kind or "world"
    st.owner = meta.owner or meta.char or st.owner
    st.addonVersion = ns.VERSION
    if type(vol) == "table" then vol.storyId = st.id end
    -- a telling the player put in stays, with its scenes
    if not made and st.quick ~= true and (st.story or "") ~= "" then
        ns.Debug("info", "volume book: facts refreshed, the owner's telling kept (" .. tostring(volumeId) .. ")")
        return true, st.id, false
    end
    st.title = meta.title or st.title
    local cleaned = ns.CleanStoryHeader(ns.NormalizeStoryText(rawStoryText))
    local ok, colored = pcall(ns.AutoColorStory, cleaned, st)
    if ok and type(colored) == "string" then cleaned = colored; st.autoColored = ns.AUTOCOLOR_VERSION end
    st.story = cleaned
    st.scenes = type(scenes) == "table" and DeepCopy(scenes) or nil
    st.quick = true
    st.importedAt = st.importedAt or time()
    st.importedWith = ns.VERSION
    ApplyBook(st, cleaned)
    ns.Debug("info", string.format("volume book %s: %s, %d scenes", made and "made" or "written again",
        tostring(volumeId), type(st.scenes) == "table" and #st.scenes or 0))
    if made then ns.Notify("storyAdded", st.id) end
    return true, st.id, made
end

-- =========================================================
-- Run ID in the story (0.6.3): the AI ends the story with "Run ID: X".
-- Import links the story by it; the line itself is not kept in the text.
-- =========================================================
function ns.ReadStoryRunCode(text)
    local plain = ns.StripColors(tostring(text or "")):gsub("||", "|")
    local code
    for c in plain:gmatch("[Rr][Uu][Nn]%s*[Ii][Dd]%s*:%s*%[?([%w]+)") do code = c end
    return code and code:upper() or nil
end

function ns.StripRunIdLine(text)
    if type(text) ~= "string" then return text end
    local out = {}
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        if not ns.StripColors(line):match("^%s*[Rr][Uu][Nn]%s*[Ii][Dd]%s*:") then table.insert(out, line) end
    end
    while #out > 0 and ns.StripColors(out[#out]):match("^%s*$") do table.remove(out) end
    return table.concat(out, "\n")
end

-- The story already saved with this Run ID (its recording may be gone)
local function StoryByCode(code)
    if not code then return nil end
    for _, st in ipairs(Stories()) do
        if (st.story or "") ~= "" and not ns.IsGift(st) and ns.RunCode(st) == code then return st end
    end
    return nil
end

-- One way in for every import. The recording is found from the story's
-- Run ID, else the run the player picked (advId); with neither, the story
-- is kept on its own (no recording needed). storyId: a story to replace.
-- Returns ok, storyId, linked (the run it was linked to, or nil).
-- 1.0: the run a pasted story would be linked to, without saving anything
-- (the import page shows it as the story is pasted): the replaced story's
-- run, the run picked, the story's Run ID, or (no Run ID, older template)
-- the run that started at the story's "Date:". Returns the run (or nil)
-- and how it was found: "story", "picked", "code" or "date".
function ns.ImportRun(rawStoryText, advId, storyId)
    local text = ns.NormalizeStoryText(tostring(rawStoryText or ""))
    local code = ns.ReadStoryRunCode(text)
    local target = storyId and ns.FindStory(storyId) or nil
    if target and target.example then target = nil end
    local adv = target and ns.StoryRun(target)
    if adv then return adv, "story" end
    adv = advId and ns.FindAdventure(advId)
    if adv then return adv, "picked" end
    adv = code and ns.FindAdventureByCode(code)
    if adv then return adv, "code" end
    if not code and not target then
        adv = ns.FindAdventureByDate(ns.ParseStoryMeta(text).date)
        if adv then return adv, "date" end
    end
    return nil
end

function ns.ImportStory(rawStoryText, advId, storyId)
    ns.EnsureDB()
    if type(rawStoryText) ~= "string" or rawStoryText:match("^%s*$") then return false end
    local code = ns.ReadStoryRunCode(ns.NormalizeStoryText(rawStoryText))
    local target = storyId and ns.FindStory(storyId) or nil
    if target and target.example then target = nil end
    local adv = ns.ImportRun(rawStoryText, advId, storyId)
    if adv then
        -- 1.4 (Build 3): a pasted telling never makes a NEW book for solo
        -- play (My Journey keeps it); a book that already stands, and a
        -- zone volume's Tell it richer, are written as before
        if ns.MintsBook and not ns.MintsBook(adv) and not ns.StoryForRun(adv.id) then
            ns.Debug("run", "pasted telling refused: no book for solo play")
            return false, nil, nil
        end
        local ok, id = ns.SetAdventureStory(adv.id, rawStoryText)
        return ok, id, ok and adv or nil
    end
    target = target or StoryByCode(code)
    if target then
        local ok, id = ns.SetStoryText(target.id, rawStoryText)
        return ok, id, nil
    end
    -- Unlinked: a story with no recording behind it
    local st = { id = NewStoryId(), code = code, owner = ns.Me() }
    table.insert(Stories(), 1, st)
    local cleaned = ns.CleanStoryHeader(ns.StripRunIdLine(ns.NormalizeStoryText(rawStoryText)))
    local ok, colored = pcall(ns.AutoColorStory, cleaned, st)
    if ok and type(colored) == "string" then cleaned = colored; st.autoColored = ns.AUTOCOLOR_VERSION end
    st.story = cleaned
    st.importedAt = time()
    st.importedWith = ns.VERSION
    local meta = ApplyBook(st, cleaned)
    st.title = meta.title or "Story"
    st.zone = meta.zone or meta.instance
    st.startDate = meta.date
    ns.Debug("run", string.format("story imported without a recording (%d chars)", #cleaned))
    return true, st.id, nil
end

-- The one run (live or saved) that started at this "YYYY-MM-DD HH:MM", or nil
function ns.FindAdventureByDate(stamp)
    stamp = type(stamp) == "string" and stamp:match("(%d%d%d%d%-%d%d%-%d%d %d%d:%d%d)") or nil
    if not stamp then return nil end
    local found
    local function Check(adv)
        if type(adv) == "table" and adv.startDate == stamp then
            if found then found = false else found = found == nil and adv or found end
        end
    end
    Check(ns.GetActiveAdventure and ns.GetActiveAdventure())
    for _, adv in ipairs((RetoldDB and RetoldDB.adventures) or {}) do Check(adv) end
    return found or nil
end

-- 0.6.3: stories imported unlinked (no Run ID, older template) get their
-- title from the first line and their recording from the header date.
-- Runs at login; a story already linked or renamed by hand is left alone.
function ns.RelinkStories()
    for _, st in ipairs(Stories()) do
        if type(st) == "table" and (st.story or "") ~= "" then
            local book = type(st.book) == "table" and st.book or nil
            local wantTitle = book and not book.title and not (book.edited or {}).title
            -- (a friend's book is theirs: never tied to a run of yours that
            -- began the same minute)
            -- (1.1.0: a season's book stands on many runs, never one;
            -- 1.4: a volume's book on none)
            local wantRun = not st.runId and not st.shared and not st.example and not st.seasonId and not st.volumeId
            -- (1.0: a book that needs neither is not read again at every
            -- login; with a few hundred books that was most of the login)
            local meta = {}
            if wantTitle or wantRun then
                local okMeta, m = pcall(ns.ParseStoryMeta, st.story)
                meta = okMeta and type(m) == "table" and m or {}
            end
            if wantTitle and meta.title then
                book.title = meta.title
            end
            if wantRun then
                local adv = ns.FindAdventureByDate(meta.date)
                -- (0.8.3: only a run of the book's own character)
                if adv and not ns.StoryForRun(adv.id) and (not ns.OwnerOf(st) or ns.BelongsTo(adv, ns.OwnerOf(st))) then
                    -- its facts come from the recording now: sealed again
                    -- (the words keep their seal)
                    local words = type(st.trust) == "table" and st.trust.words or nil
                    local free = type(st.trust) == "table" and st.trust.free or nil
                    CopyRunMeta(st, adv)
                    st.owner = ns.OwnerOf(adv) or st.owner
                    st.runId = adv.id
                    adv.storyId = st.id
                    local seal = ns.SealStory(st)
                    if seal and words then seal.words = words end
                    if seal then seal.free = free end
                end
            end
        end
    end
end

-- Re-import onto a story whose recording may be gone
function ns.SetStoryText(storyId, rawStoryText)
    local st = ns.FindStory(storyId)
    if not st or st.example then return false end
    local run = ns.StoryRun(st)
    if run then return ns.SetAdventureStory(run.id, rawStoryText) end
    local cleaned = ns.StripRunIdLine(ns.NormalizeStoryText(rawStoryText))
    local ok, colored = pcall(ns.AutoColorStory, cleaned, st)
    if ok and type(colored) == "string" then cleaned = colored; st.autoColored = ns.AUTOCOLOR_VERSION end
    st.story = cleaned
    st.importedAt = time()
    -- (1.1.0: a season's book told by hand or by an AI is the player's
    -- now; the next repeat of the road no longer writes it over; 1.4: a
    -- volume's book the same)
    if st.seasonId or st.volumeId then st.quick = nil end
    ApplyBook(st, cleaned)
    -- (1.4: the moments a volume gathers after this telling are counted
    -- from here, on every telling put in, so the pages can say how many)
    if st.volumeId and ns.VolumeOf and ns.VolumeToldAt then
        local vol = ns.VolumeOf(st.volumeId)
        if vol then ns.VolumeToldAt(vol) end
    end
    return true, st.id
end

-- Edit one Story Book field by hand ("" clears it back to the run's data)
function ns.SetBookField(storyId, field, value)
    local st = ns.FindStory(storyId)
    if not st or st.example then return false end
    st.book = type(st.book) == "table" and st.book or {}
    st.book.edited = st.book.edited or {}
    if value == nil or value == "" then
        st.book[field] = nil
        st.book.edited[field] = nil
    else
        if field == "kills" or field == "wipes" or field == "deaths" then value = tonumber(value) or value end
        st.book[field] = value
        st.book.edited[field] = true
    end
    return true
end

function ns.DeleteStory(storyId)
    local list = Stories()
    for i = #list, 1, -1 do
        if list[i].id == storyId then
            local run = ns.StoryRun(list[i])
            if run then run.storyId = nil end
            ns.Debug("run", "story deleted: " .. tostring(list[i].title))
            -- 0.6.6: it leaves its chronicle too
            if ns.RemoveStoryFromChronicle then ns.RemoveStoryFromChronicle(storyId) end
            local shelf = list[i].shelf
            local gone = { id = storyId, runId = list[i].runId, seasonId = list[i].seasonId, volumeId = list[i].volumeId }
            table.remove(list, i)
            -- 1.4: data code hears which book went (a volume's facts go with
            -- its book)
            ns.Notify("storyDeleted", gone)
            -- (1.0.1, the author: a deleted gift stayed on the shelf until the
            -- window was opened again: the shelves hear of it at once)
            ns.Notify("shelfChanged", shelf)
            -- the run that told it no longer has a book: the Journal's
            -- rows (Read / Create) are read again from the data
            ns.Notify("runChanged")
            return true
        end
    end
    return false
end

-- 0.8.3: deletes several books at once (the Library's Select). Their
-- recordings stay in the Journal. Returns how many went.
function ns.DeleteStories(ids)
    local n = 0
    for _, id in ipairs(type(ids) == "table" and ids or {}) do
        if ns.DeleteStory(id) then n = n + 1 end
    end
    return n
end

-- 0.8.0: a smaller save file. Once a run has its story, the copy of its
-- Full Log text kept at the run's end goes: the Full Log is built again
-- from the run whenever it is opened, so nothing you see is lost.
-- Returns how many runs got smaller.
function ns.ShrinkOldRuns()
    ns.EnsureDB()
    local n = 0
    local live = ns.GetActiveAdventure and ns.GetActiveAdventure()
    for _, adv in ipairs((RetoldDB and RetoldDB.adventures) or {}) do
        if adv ~= live and adv.exportText and ns.StoryForRun(adv.id) then
            adv.exportText = nil
            n = n + 1
        end
    end
    if n > 0 then ns.Debug("info", "smaller save file: " .. n .. " runs with a story dropped their stored log copy") end
    return n
end
ns.On("PLAYER_LOGIN", function() ns.ShrinkOldRuns() end)

-- Old name: removes the story of a run (the recording stays)
function ns.DeleteAdventureStory(advId)
    local st = ns.StoryForRun(advId)
    return st and ns.DeleteStory(st.id) or false
end

-- 0.5.0 migration: stories that lived inside their runs move to
-- RetoldDB.stories with a copy of the run's details
function ns.MigrateStories()
    local list = Stories()
    local moved = 0
    local function Move(adv)
        if type(adv) ~= "table" then return end
        if type(adv.story) == "string" and adv.story ~= "" and not ns.StoryForRun(adv.id) then
            local st = { id = NewStoryId() .. "_" .. moved, runId = adv.id, story = adv.story, book = adv.book,
                importedAt = (type(adv.book) == "table" and adv.book.importedAt) or adv.lastSeen or time() }
            CopyRunMeta(st, adv)
            table.insert(list, st)
            adv.storyId = st.id
            moved = moved + 1
        end
        adv.story = nil
        adv.book = nil
    end
    for _, adv in ipairs(RetoldDB.adventures or {}) do Move(adv) end
    Move(RetoldDB.activeRun)
    if moved > 0 then ns.Debug("info", "moved " .. moved .. " stories into the Story Book") end
    return moved
end
