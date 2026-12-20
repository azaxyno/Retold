local ADDON_NAME, ns = ...

-- =========================================================
-- Stories you can trust (0.8.2 plan, part 8): the "Edited" and "Not
-- recorded" notes on a book.
--
-- When a story comes in (an import, a built-in book, a shared book) it gets
-- a seal: a short fingerprint of its words and one of the recorded facts
-- it keeps (bosses, loot, foes, deaths, times ...).
--   st.trust = { v = 1, words = "<16 hex>", facts = "<16 hex>", at = time,
--                from = { rec = true | false | nil, edited = true | nil, free = n },
--                free = { n = n, list = { "kind:text" } } }
-- `from` only on a shared book: what the sender's book said. `free` (1.0)
-- only on an AI story the player kept although it strays from the
-- recording (StoryStrays.lua): "Told freely". A new seal has no `free`,
-- so a truer import clears it.
--
-- The book says "Edited" when its words or facts no longer match the seal,
-- when a recorded detail was changed by hand (date, length, the numbers,
-- or a party with more people than were there), or when the sender's
-- book was edited. Renaming people, the title or the place, fixing a
-- role, and the addon's own upgrades (colors, old notes) never mark it.
-- It says "Not recorded" when no recording stands behind the story.
--
-- Anyone can rewrite a saved file, so this is honest marking, not proof.
-- The fingerprint is not secret and needs no strength: it only notices
-- a change.
-- =========================================================
local TRUST_V = 1

-- Two rolling hashes over the bytes, each modulo a prime under 2^32, so
-- every step stays exact in Lua's numbers. 16 hex digits.
local function Hash(s)
    local a, b = 7, 11
    for i = 1, #s do
        local c = s:byte(i)
        a = (a * 31 + c) % 4294967291
        b = (b * 131 + c) % 4294967279
    end
    return string.format("%08x%08x", a, b)
end
ns.TrustHash = Hash

-- The story's words, as letters and digits only: colors, icons, links,
-- shot and emblem marks, the "Title:" label, cover lines, spaces and
-- punctuation do not count, so the addon's own care of the text (colors,
-- the reader's marks, a shared copy's cleaning) never changes them.
function ns.StoryWords(text)
    local s = ns.NormalizeStoryText(text or "")
    if ns.StripTitleLabel then s = ns.StripTitleLabel(s) end
    if ns.StripCoverLines then s = ns.StripCoverLines(s) end
    if ns.StripEmblemLines then s = ns.StripEmblemLines(s) end
    if ns.StripShotMarkers then s = ns.StripShotMarkers(s) end
    s = s:gsub("|[Tt].-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", ""):gsub("|H.-|h(.-)|h", "%1")
    s = ns.StripColors(s):gsub("|.", "")
    return (s:lower():gsub("[^%w]", ""))
end

function ns.StoryFingerprint(text)
    return Hash(ns.StoryWords(text))
end

-- The recorded facts a story keeps, in one fixed order (lists sorted, so
-- a reordering is no change; numbers rounded, so a save file's float
-- rounding is none either)
local NUMBERS = { "wipes", "deaths", "foesDefeated", "questsDone", "levelStart", "levelEnd", "coin",
    "pvpKills", "pvpDeaths", "startTime", "endTime", "duration" }

local function Sorted(list)
    table.sort(list)
    return table.concat(list, ",")
end

local function ItemKey(it)
    if type(it) ~= "table" then return tostring(it) end
    local name = it.name or (type(it.colored) == "string" and ns.StripColors(it.colored)) or ""
    return tostring(tonumber(it.id) or 0) .. ":" .. tostring(name):lower()
end

function ns.StoryFacts(st)
    if type(st) ~= "table" then return "" end
    local out = {}
    for _, k in ipairs(NUMBERS) do
        local n = tonumber(st[k])
        out[#out + 1] = k .. "=" .. (n and string.format("%d", math.floor(n + 0.5)) or "")
    end
    local function List(key, fn)
        local t = {}
        for _, v in ipairs(type(st[key]) == "table" and st[key] or {}) do t[#t + 1] = fn and fn(v) or tostring(v):lower() end
        out[#out + 1] = key .. "=" .. Sorted(t)
    end
    List("bossKills")
    List("kills")
    List("keyLoot", ItemKey)
    local counts = {}
    for name, n in pairs(type(st.killCounts) == "table" and st.killCounts or {}) do
        counts[#counts + 1] = tostring(name):lower() .. "*" .. tostring(tonumber(n) or 0)
    end
    out[#out + 1] = "killCounts=" .. Sorted(counts)
    out[#out + 1] = "milestones=" .. tostring(type(st.milestones) == "table" and #st.milestones or 0)
    return table.concat(out, ";")
end

-- The fingerprint of a story's words, remembered while its text stays the
-- same (the title page asks on every redraw)
local seen = setmetatable({}, { __mode = "k" })
local function WordsOf(st)
    local text = st.story or ""
    local c = seen[st]
    if c and c.text == text then return c.fp end
    local fp = ns.StoryFingerprint(text)
    seen[st] = { text = text, fp = fp }
    return fp
end

-- Seals a story as it is now (a new import, a shared book, a story first
-- seen by this version). `from`: what a shared book's sender said.
function ns.SealStory(st, from)
    if type(st) ~= "table" or type(st.story) ~= "string" then return nil end
    st.trust = { v = TRUST_V, words = WordsOf(st), facts = Hash(ns.StoryFacts(st)),
        at = time and time() or 0, from = from }
    return st.trust
end

-- The book details that are recorded facts: changing one by hand marks
-- the book (the title, the place and the cover words are names, and stay
-- free)
local FACT_FIELDS = { "duration", "date", "kills", "wipes", "deaths", "foes", "quests", "levels", "highlights" }
ns.TRUST_FACT_FIELDS = FACT_FIELDS

local function NameCount(s)
    local n = 0
    for piece in (tostring(s or "") .. ","):gmatch("([^,]*),") do
        if piece:match("%S") then n = n + 1 end
    end
    return n
end

-- A hand-written party with more people than the recording had
local function PartyAdded(st, book)
    if not (book.edited or {}).party or (book.party or "") == "" then return false end
    local recorded = ns.MergedRoster and ns.MergedRoster(st.participants) or st.participants
    local had = type(recorded) == "table" and #recorded or 0
    if had == 0 then return false end
    return NameCount(ns.StripColors(book.party)) > had
end

-- Whether a recording stands behind the story: true, false, or nil when
-- it can't be told (a book shared by an older version). 1.4: a season's
-- book and a volume's book stand on recorded facts too, even once their
-- owner put in a telling of their own (it clears `quick`): they were
-- stamped "Not recorded" before.
function ns.StoryRecorded(st)
    if type(st) ~= "table" then return nil end
    if type(st.shared) == "table" then
        local from = type(st.trust) == "table" and st.trust.from or nil
        if type(from) == "table" and from.rec ~= nil then return from.rec and true or false end
        return nil
    end
    return (st.runId ~= nil or st.quick or st.seasonId ~= nil or st.volumeId ~= nil) and true or false
end

-- What the book says about itself:
--   { recorded = true | false | nil, edited = bool, why = "words" | "facts"
--     | "details" | "sender" | "sent" | nil }
-- nil for the guide's example book.
function ns.StoryTrust(st)
    if type(st) ~= "table" or st.example then return nil end
    local t = { recorded = ns.StoryRecorded(st), edited = false }
    local seal = type(st.trust) == "table" and st.trust or nil
    local from = seal and type(seal.from) == "table" and seal.from or nil
    local function Mark(why) if not t.edited then t.edited, t.why = true, why end end
    if from and from.edited then Mark(from.sent and "sent" or "sender") end
    if seal then
        if seal.words and seal.words ~= WordsOf(st) then Mark("words") end
        if seal.facts and seal.facts ~= Hash(ns.StoryFacts(st)) then Mark("facts") end
    end
    local book = type(st.book) == "table" and st.book or nil
    if book and type(book.edited) == "table" then
        for _, k in ipairs(FACT_FIELDS) do
            if book.edited[k] then Mark("details") end
        end
        if PartyAdded(st, book) then Mark("details") end
    end
    return t
end

-- The small notes for the book's title page (plain words, no colors)
local WHY = {
    words = "Edited: its words changed after the story came in.",
    facts = "Edited: its recorded facts changed after the story came in.",
    details = "Edited: a recorded detail (date, length, numbers or party) was changed by hand.",
    sender = "Edited before it was shared with you.",
    sent = "Edited: its words differ from the book that was sent.",
}
-- 1.0 (the author): "Told freely" is a short red mark; what it means shows when
-- the mouse is over it
ns.TOLD_FREELY_MARK = "(!) Told freely"
ns.TOLD_FREELY_TIP = "Some numbers in this telling differ from what was recorded."
function ns.StoryTrustNotes(st)
    local t = ns.StoryTrust(st)
    local out = {}
    if not t then return out end
    if t.recorded == false then out[#out + 1] = "Not recorded: written without a recording." end
    if t.edited then out[#out + 1] = WHY[t.why] or "Edited." end
    -- 1.0 (A28): an AI telling kept although it strays from the recording
    local free = ns.StoryToldFreely and ns.StoryToldFreely(st)
    if free then out[#out + 1] = ns.TOLD_FREELY_MARK end
    local older = ns.OlderRecordingNote(st)
    if older then out[#out + 1] = older end
    return out
end

-- =========================================================
-- 0.8.3: old recordings say so. A run, or a book made from one, recorded
-- before ns.FULL_DETAIL_SINCE (or with no version saved: older still)
-- lacks what later versions record (foes defeated, what felled someone,
-- close calls...), so its Journal entry and its book carry one quiet line.
-- Facts: the version saved with the record (addonVersion; a friend's book:
-- the version it was sent with). The words are only here.
-- (In character it would read: "These pages were set down in an older
-- hand, and some of the road is missing from them.")
-- Every new version decides (ARCHITECTURE.md section 8): raise this to the
-- new version only when it changed what a run records or how a book is
-- made from it; a version that changed neither leaves it, so a recording
-- is never called older for a number alone. 1.0.0: who finished each
-- boss, friends' level ups, the people met on how many evenings. 1.1.0
-- (the author, 10 Dec): where a run began and how it ended, the fight facts, the
-- new writer and the two pages.
-- =========================================================
ns.FULL_DETAIL_SINCE = "1.1.0"

-- true and the version (nil when none was saved) for an older recording;
-- false for a current one, a book written without a recording, the live
-- run, a volume's book and the guide's example book
function ns.OlderRecording(rec)
    if type(rec) ~= "table" or rec.example then return false end
    if rec.story ~= nil and ns.StoryRecorded(rec) == false then return false end
    -- (1.4: a volume's book is written again from today's facts)
    if rec.volumeId ~= nil then return false end
    if ns.GetActiveAdventure and ns.GetActiveAdventure() == rec then return false end
    local v = rec.addonVersion
    if v == nil and type(rec.shared) == "table" then v = rec.shared.version end
    if type(v) ~= "string" or not v:match("^%d+%.%d+") then return true, nil end
    -- (only the first three numbers count: "1.0.0a" is 1.0.0, "0.8.3.1" is 0.8.3)
    if ns.CompareVersions(v:match("^%d+%.%d+%.?%d*"), ns.FULL_DETAIL_SINCE) < 0 then return true, v end
    return false
end

-- The quiet line for the Journal entry and the book's small print, or nil
function ns.OlderRecordingNote(rec)
    local older, v = ns.OlderRecording(rec)
    if not older then return nil end
    if v then return "Recorded with an older version (" .. v .. "), so it may hold less detail." end
    return "Recorded with an older version, so it may hold less detail."
end

-- For a shared book: what the sender's side says (Share.lua sends it)
function ns.StoryTrustForShare(st)
    local t = ns.StoryTrust(st) or {}
    local free = ns.StoryToldFreely and ns.StoryToldFreely(st)
    return { rec = t.recorded, edited = t.edited or false, words = type(st) == "table" and WordsOf(st) or nil,
        free = free and free.n or nil }
end
