local ADDON_NAME, ns = ...

-- =========================================================
-- MY CHARACTER'S JOURNAL (0.8.2): entries the player writes in their
-- character's own voice (thoughts, fears, hopes, what happened today),
-- one journal per character, kept in RetoldDB.journals.
--
--   journals[key] = { name = "Aloria Sunwhisper", realm = "...",
--       nextId = 4, entries = { { id = 1, at = time, text = "..." }, ... } }
--
-- The key is the character's GUID (names can change and first names
-- repeat on Forever), else "Name-Realm". Entries are kept oldest first.
-- Your AI gets the newest entries up to about ns.JOURNAL_AI_LETTERS
-- letters: in the copy (each copy tab's "My character" switch) and in the
-- Full Log (Options > Recording > My character's journal), where only
-- the entries written before the run ended count. Older ones stay here.
-- The UI changes a journal only through these functions and listens for
-- "journalChanged".
-- =========================================================

ns.JOURNAL_ENTRY_MAX = 500   -- letters in one entry
ns.JOURNAL_AI_LETTERS = 600  -- about this much of the newest entries goes to the AI
ns.JOURNAL_MAX = 300         -- entries kept per character

local function Trim(s)
    return ((tostring(s or "")):gsub("||", "|"):gsub("\r", ""):match("^%s*(.-)%s*$"))
end

-- (no ns.EnsureDB here: the Full Log header below runs while EnsureDB
-- rebuilds old Full Logs)
local function DB()
    RetoldDB = RetoldDB or {}
    RetoldDB.journals = type(RetoldDB.journals) == "table" and RetoldDB.journals or {}
    return RetoldDB.journals
end

local function Realm()
    local r = GetRealmName and ns.SafeStr(GetRealmName()) or nil
    return (r and r ~= "") and r or nil
end

-- The key of the character you play now (nil before the game knows you)
function ns.MyJournalKey()
    local guid = UnitGUID and ns.SafeStr(UnitGUID("player")) or nil
    if guid and guid ~= "" then return guid end
    local name = UnitName and ns.SafeStr(UnitName("player")) or nil
    if not name or name == "" or name == "Unknown" then return nil end
    return name .. "-" .. (Realm() or "?")
end

-- A journal by key. create: make it (named after you) when it is missing.
function ns.GetJournal(key, create)
    if not key then return nil end
    local all = DB()
    local j = all[key]
    if type(j) ~= "table" and create then
        j = { nextId = 1, entries = {} }
        all[key] = j
    end
    if type(j) ~= "table" then return nil end
    j.entries = type(j.entries) == "table" and j.entries or {}
    if create and key == ns.MyJournalKey() then
        -- the name it is shown and found by follows the character
        local name = ns.PlayerName and ns.PlayerName() or nil
        if name and name ~= "You" then j.name = name end
        j.realm = Realm() or j.realm
    end
    return j
end

function ns.MyJournal(create)
    return ns.GetJournal(ns.MyJournalKey(), create)
end

local function Find(j, id)
    for i, e in ipairs(j and j.entries or {}) do
        if e.id == id then return i, e end
    end
end

local function Clean(text)
    local t = Trim(text)
    if t == "" then return nil, "Write something first." end
    if #t > ns.JOURNAL_ENTRY_MAX then t = t:sub(1, ns.JOURNAL_ENTRY_MAX) end
    return t
end

-- Writes a new entry in your journal. Returns the entry, or nil and why.
function ns.AddJournalEntry(text, at)
    local t, why = Clean(text)
    if not t then return nil, why end
    local key = ns.MyJournalKey()
    local j = key and ns.GetJournal(key, true)
    if not j then return nil, "Your character is not known yet. Try again in a moment." end
    if #j.entries >= ns.JOURNAL_MAX then
        return nil, "Your journal is full (" .. ns.JOURNAL_MAX .. " entries). Delete an old entry first."
    end
    local e = { id = tonumber(j.nextId) or (#j.entries + 1), at = tonumber(at) or time(), text = t }
    j.nextId = e.id + 1
    table.insert(j.entries, e)
    ns.Debug("journal", "entry written (" .. #t .. " letters, " .. #j.entries .. " in the journal)")
    ns.Notify("journalChanged", key)
    return e
end

-- Changes an entry's words (its day stays). Returns the entry, or nil and why.
function ns.EditJournalEntry(key, id, text)
    local t, why = Clean(text)
    if not t then return nil, why end
    local _, e = Find(ns.GetJournal(key), id)
    if not e then return nil, "That entry is gone." end
    e.text, e.edited = t, time()
    ns.Notify("journalChanged", key)
    return e
end

function ns.DeleteJournalEntry(key, id)
    local j = ns.GetJournal(key)
    local i = Find(j, id)
    if not i then return false end
    table.remove(j.entries, i)
    ns.Notify("journalChanged", key)
    return true
end

-- The entries, newest first (a new table; the entries are the saved ones)
function ns.JournalEntries(key)
    local out = {}
    local j = ns.GetJournal(key)
    for i = #(j and j.entries or {}), 1, -1 do out[#out + 1] = j.entries[i] end
    return out
end

-- The newest entries your AI gets: newest first, up to about
-- ns.JOURNAL_AI_LETTERS letters (the newest one always, it is never
-- longer than that). before: only entries written by then (a run's end).
-- Returns the list and how many entries the journal holds then.
function ns.JournalForAI(key, before)
    local picked, used, total, full = {}, 0, 0, false
    for _, e in ipairs(ns.JournalEntries(key)) do
        local len = #(e.text or "")
        if len > 0 and (not before or (tonumber(e.at) or 0) <= before) then
            total = total + 1
            if not full and (#picked == 0 or used + len <= ns.JOURNAL_AI_LETTERS) then
                picked[#picked + 1] = e
                used = used + len
            else
                full = true
            end
        end
    end
    return picked, total
end

-- How the AI is told who writes (first and last name when known)
local function Who(j)
    local n = j and Trim(j.name) or ""
    return n ~= "" and n or "My character"
end

-- The copy's block: "[My Character: Aloria Sunwhisper]" and the newest
-- entries as lines. Nothing when the journal is empty.
-- 0.8.3: with your RP profile first (title and the start of your
-- description, read only from Total RP 3 or MyRolePlay), when there is one.
function ns.MyJournalLines()
    local key = ns.MyJournalKey()
    local j = ns.GetJournal(key)
    local list = ns.JournalForAI(key)
    local profile = ns.MyRpLine and ns.MyRpLine() or nil
    if #list == 0 and not profile then return {} end
    local name = j and Who(j) or (ns.PlayerName and ns.PlayerName()) or "My character"
    local lines = { ns.ColorText("[My Character:", ns.COLORS.gold) .. " " .. ns.ColorText(name, ns.COLORS.speaker)
        .. ns.ColorText("]", ns.COLORS.gold) .. " "
        .. ns.ColorText(#list > 0 and "their journal, in their own words, newest first" or "who they are, as played", ns.COLORS.muted) }
    if profile then
        lines[#lines + 1] = ns.ColorText("RP profile:", ns.COLORS.lootType) .. " " .. ns.ColorText(profile, ns.COLORS.softWhite)
    end
    for _, e in ipairs(list) do
        lines[#lines + 1] = ns.ColorText(ns.FriendlyDay(e.at) .. ":", ns.COLORS.lootType) .. " " .. ns.ColorText(e.text, ns.COLORS.softWhite)
    end
    return lines
end

-- In every copy whose tab has "My character" on (0.8.3: through the copy
-- block registry, so the snapshot never names this feature)
ns.RegisterCopyBlock(10, function(_, tabCfg)
    if not (tabCfg and tabCfg.incJournal) then return nil end
    return ns.MyJournalLines()
end)

-- ---------------------------------------------------------
-- The Full Log: a run remembers whose journal it is; the header gets the
-- entries written before the run ended (a run saved before 0.8.2 is
-- matched by its character's name).
-- ---------------------------------------------------------
-- (its Full Log switch is the "Who people are, as played" group, which
-- Features/Profiles/ProfileKeep.lua registers with the RP profile lines)

ns.OnRun("started", function(run)
    if type(run) == "table" then run.journalKey = ns.MyJournalKey() end
end)

function ns.RunJournalKey(adv)
    if type(adv) ~= "table" then return nil end
    local all = DB()
    if adv.journalKey and type(all[adv.journalKey]) == "table" then return adv.journalKey end
    local char = Trim(ns.StripRealm and ns.StripRealm(adv.char or "") or adv.char):lower()
    if char == "" then return nil end
    for key, j in pairs(all) do
        if type(j) == "table" and Trim(j.name):lower() == char then return key end
    end
    return nil
end

-- 0.8.3: what your character wrote about a run, for the end of your own
-- copy of its book: the entries written after it began and before your
-- next run (at most ns.JOURNAL_AFTER_RUN after it ended), oldest first.
-- Returns the list and the journal's name ("" when it has none).
ns.JOURNAL_AFTER_RUN = 86400
function ns.RunJournalAfter(adv)
    local key = ns.RunJournalKey(adv)
    local j = key and ns.GetJournal(key)
    if not j then return {}, "" end
    local from = tonumber(adv.startTime) or 0
    local stop = (tonumber(adv.endTime) or from) + ns.JOURNAL_AFTER_RUN
    local owner = ns.OwnerOf and ns.OwnerOf(adv) or adv.char
    for _, a in ipairs((RetoldDB and RetoldDB.adventures) or {}) do
        local s = type(a) == "table" and a ~= adv and tonumber(a.startTime)
        if s and s > from and s < stop and owner and ns.SameCharacter(ns.OwnerOf(a) or a.char, owner) then stop = s end
    end
    local out = {}
    for _, e in ipairs(j.entries or {}) do
        local at = tonumber(e.at) or 0
        if at >= from and at < stop and Trim(e.text) ~= "" then out[#out + 1] = e end
    end
    return out, Trim(j.name)
end

ns.RegisterLogHeader(30, function(adv)
    if not ns.LogOn("journal") then return nil end
    local key = ns.RunJournalKey(adv)
    if not key then return nil end
    local list = ns.JournalForAI(key, tonumber(adv.endTime) or nil)
    if #list == 0 then return nil end
    local lines = { "Journal (" .. Who(ns.GetJournal(key)) .. ", in their own words, newest first):" }
    for _, e in ipairs(list) do
        lines[#lines + 1] = "- " .. ((date and date("%d %b %Y", e.at)) or "") .. ": " .. e.text:gsub("\n+", " ")
    end
    return lines
end)
