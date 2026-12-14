local ADDON_NAME, ns = ...

-- =========================================================
-- Companion import core (1.2, Part 1): the people other addons on this PC
-- already know (Social Diary, Total RP 3, Road to Sixty) can come onto the
-- Companions wall, link to a companion who is already there, or count as
-- times together. This file holds everything the sources share; each
-- source is one small read-only adapter (ImportSocialDiary.lua,
-- ImportTRP3.lua, ImportRoadToSixty.lua) that plugs itself in with
-- ns.RegisterImportSource and never writes to its addon's data.
-- Dev/ADDON_INTEROP_SCHEMAS.md is the contract the adapters read against.
--
-- What the core does with what the adapters hand it:
--   - names become "First Last" (ns.ShareFullName); a name with several
--     hyphens and no space ("Ann-Le-Roux") is only kept when another
--     source or a companion names the same id;
--   - your own characters are never offered;
--   - someone already a companion is linked and enriched (empty fields
--     only, tags only when the link is new), never overwritten;
--   - someone hidden or removed (importDismissed, per character, beside
--     metPassed) is never offered or added again until the list is cleared
--     in Options;
--   - everyone else waits on the Ready to Pull list (in memory only), or
--     is added by themselves when Add curated people by themselves is on
--     and the source's mode is a curated one;
--   - runs become bond receipts (BondReceipts.lua), once each, in time
--     order, never over a run Retold recorded itself. No letter, no book
--     and no Full Log is made from an import.
--
-- An adapter (the later threads build them):
--   ns.RegisterImportSource({
--     id = "socialdiary",            -- "socialdiary" | "trp3" | "rts"
--     order = 10,                    -- reading order; the first source of a person is its importSource
--     label = "Social Diary",        -- the staging badge reads "[" .. label .. "]"
--     addon = "social_diary",        -- the addon folder (C_AddOns.IsAddOnLoaded)
--     loaded = function() end,       -- optional: a source may say itself whether it is there
--     setting = "importSocialDiary", -- a choice in ns.SETTINGS; "OFF" = never read
--     curated = { INKED = true },    -- modes whose people may be added by themselves
--     Read = function(mode, ctx) return result end,   -- or nil, "why" (logged)
--   })
-- ctx = { now, minRuns (ns.Get("importRepeatRuns")), companions = { [key] = entry },
--         sourceOn = function(id) end, Clean = ns.CleanRpText }
-- result = {
--   candidates = { {
--     name = "Maren-Holloway" | "Maren Holloway",   -- as the source spells it
--     id = "Player-93-0A1B2C3D" | "1205101530AbCdE",  -- the source's own id (the link)
--     tags = { "friend", "rival", "family" },        -- Retold tag keys only
--     note, relationship,                            -- cleaned, capped text or nil
--     relation, relationName,                        -- Total RP 3 only
--     level, race, class, classFile, guild,          -- plain facts or nil
--     firstMet = "YYYY-MM-DD HH:MM", firstMetPlace, lastSeen,
--     runs = 3,                                      -- runs shared, for the list
--     avoid = true,                                  -- never added by itself (Social Diary "avoid")
--     curated = true|false,                          -- this person was picked by hand in the source; when an
--                                                    -- adapter sets it, it wins over the mode's curated table
--     enrichOnly = true,                             -- link to a companion only, never offered
--   }, ... },
--   receipts = { {                                   -- Road to Sixty runs
--     at, secs, zone, raid = true|nil,
--     people = { { name = "Maren-Holloway", id = "Player-..." }, ... },
--     journeyId, instanceId,
--   }, ... },
--   names = { [id] = "First Last" },                 -- ids this source can name (Social Diary GUIDs)
--   skipped = 0,                                     -- rows left out, for the debug log
-- }
-- In character later: none of this is told as such; an imported companion
-- reads like any other, and an imported run like a quiet evening together.
-- =========================================================

ns.IMPORT_NOTE_MAX = 300    -- letters of an imported note or relationship
ns.IMPORT_DEFER = 8         -- seconds after entering the world before the first quiet read

local SOURCES, BY_ID = {}, {}
local stage = { list = {}, at = nil }   -- the Ready to Pull list (never saved)
local lastReport = {}                   -- what the last read found, source by source (never saved, never a name)
local pending, ran = false, false

local function Now() return time and time() or 0 end

function ns.RegisterImportSource(def)
    if type(def) ~= "table" or type(def.id) ~= "string" or type(def.Read) ~= "function" then return false end
    if BY_ID[def.id] then
        for i, d in ipairs(SOURCES) do if d.id == def.id then table.remove(SOURCES, i) break end end
    end
    BY_ID[def.id] = def
    SOURCES[#SOURCES + 1] = def
    table.sort(SOURCES, function(a, b) return (a.order or 99) < (b.order or 99) end)
    return true
end

function ns.ImportSources() return SOURCES end
function ns.ImportSource(id) return BY_ID[id] end

-- ---------------------------------------------------------
-- Presence: the addon is loaded for this character (never loaded by us)
-- ---------------------------------------------------------
function ns.ImportAddonLoaded(folder)
    if type(folder) ~= "string" or folder == "" then return false end
    local fn = C_AddOns and C_AddOns.IsAddOnLoaded or rawget(_G, "IsAddOnLoaded")
    if type(fn) ~= "function" then return false end
    local ok, a, b = pcall(fn, folder)
    -- (the modern call answers loadedOrLoading, loaded)
    return ok and (a == true or b == true) or false
end

-- Is the source there: its own answer when it gives one, else the addon folder
function ns.ImportSourceThere(def)
    if type(def) == "string" then def = BY_ID[def] end
    if type(def) ~= "table" then return false end
    if type(def.loaded) == "function" then
        local ok, v = pcall(def.loaded)
        return ok and v == true
    end
    if def.addon and not ns.ImportAddonLoaded(def.addon) then return false end
    return true
end

-- The mode a source is read in, or nil when it is off or not there
function ns.ImportMode(id)
    local def = BY_ID[id]
    if not def or ns.Dormant() then return nil end
    local mode = def.setting and ns.Get(def.setting) or nil
    if not mode or mode == "OFF" then return nil end
    if not ns.ImportSourceThere(def) then return nil end
    return mode
end

function ns.ImportSourceOn(id) return ns.ImportMode(id) ~= nil end

-- ---------------------------------------------------------
-- Names. "First-Last" (Road to Sixty, the game's link form) and
-- "First Last" both become "First Last"; a name with no family name is
-- not a key. ambiguous: several hyphens and no space, so the split is a
-- guess (ruling on noticed 143).
-- ---------------------------------------------------------
function ns.ImportKey(name)
    name = ns.SafeStr(name)
    if not name then return nil end
    name = name:match("^%s*(.-)%s*$")
    if name == "" then return nil end
    local _, hyphens = name:gsub("%-", "")
    local ambiguous = hyphens >= 2 and not name:find("%s")
    local key = ns.ShareFullName(name)
    if not key or not key:find("%S%s+%S") then return nil end
    if ns.StripHonorRank then key = ns.StripHonorRank(key) end
    return key, ambiguous
end

-- The person behind a source id, as a companion's link or another
-- source's own name map says it
-- The companions' links by id, built once a read (thousands of rows meet
-- hundreds of companions): byId[id] and bySource[source .. "|" .. id]
local idx
local function LinkIndex()
    if idx then return idx end
    local t = { byId = {}, bySource = {} }
    for key, e in pairs(type(RetoldDB) == "table" and RetoldDB.players or {}) do
        for src, l in pairs(type(e) == "table" and type(e.linked) == "table" and e.linked or {}) do
            if type(l) == "table" and type(l.id) == "string" then
                t.byId[l.id] = t.byId[l.id] or key
                t.bySource[tostring(src) .. "|" .. l.id] = key
            end
        end
    end
    return t
end

local function NameById(id, maps)
    if type(id) ~= "string" or id == "" then return nil end
    local key = LinkIndex().byId[id]
    if key and RetoldDB.players[key] then return key end
    for _, m in ipairs(maps or {}) do
        local n = type(m) == "table" and m[id]
        local key, odd = ns.ImportKey(n)
        if key and not odd then return key end
    end
    return nil
end

-- A name and an id as a key, or nil
local function Resolve(name, id, maps)
    local key, ambiguous = ns.ImportKey(name)
    if key and not ambiguous then return key end
    return NameById(id, maps)
end

local function Mine(key)
    if ns.SameCharacter(key, ns.Me and ns.Me()) then return true end
    for name in pairs(type(RetoldDB) == "table" and type(RetoldDB.chars) == "table" and RetoldDB.chars or {}) do
        if ns.SameCharacter(name, key) then return true end
    end
    return false
end

-- ---------------------------------------------------------
-- Hidden and removed: importDismissed (this character's, swapped at login
-- with the other people tables, Core/Characters.lua)
-- ---------------------------------------------------------
local function Dismissed()
    if type(RetoldDB) ~= "table" then return {} end
    RetoldDB.importDismissed = type(RetoldDB.importDismissed) == "table" and RetoldDB.importDismissed or {}
    return RetoldDB.importDismissed
end

local function DismissedKey(key)
    local d = Dismissed()
    if d[key] then return key end
    local low = type(key) == "string" and key:lower()
    for k in pairs(d) do if k:lower() == low then return k end end
    return nil
end

function ns.ImportIsDismissed(key) return DismissedKey(key) ~= nil end

-- Hide (the list's row, or a removed companion). Escape and closing never
-- call this.
function ns.ImportHide(key, source)
    local k = ns.ImportKey(key) or key
    if type(k) ~= "string" or k == "" then return false end
    Dismissed()[DismissedKey(k) or k] = { at = Now(), source = source }
    for i = #stage.list, 1, -1 do
        if stage.list[i].key:lower() == k:lower() then table.remove(stage.list, i) end
    end
    ns.Notify("importStaged", #stage.list)
    return true
end

-- Options > Companions & People: the hidden people, by name
function ns.ImportDismissedList()
    local out = {}
    for k, v in pairs(Dismissed()) do
        out[#out + 1] = { key = k, at = type(v) == "table" and tonumber(v.at) or 0, source = type(v) == "table" and v.source or nil }
    end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end

-- One back (key) or all of them (nil); the next read may offer them again
function ns.ImportClearDismissed(key)
    local d = Dismissed()
    if key then
        local k = DismissedKey(key)
        if not k then return false end
        d[k] = nil
    else
        for k in pairs(d) do d[k] = nil end
    end
    ns.Notify("importStaged", #stage.list)
    return true
end

-- A companion removed is not brought back by an import; the wall's Undo
-- takes that back again
ns.Listen("companionRemoved", function(key, entry)
    if type(key) ~= "string" then return end
    ns.ImportHide(key, type(entry) == "table" and entry.importSource or "removed")
end)
ns.Listen("companionRestored", function(key)
    local k = type(key) == "string" and DismissedKey(key)
    local v = k and Dismissed()[k]
    if v and (type(v) ~= "table" or v.source == "removed" or (RetoldDB.players[key] and RetoldDB.players[key].importSource == v.source)) then
        Dismissed()[k] = nil
    end
end)

-- ---------------------------------------------------------
-- Merge rules: a companion gains what was empty, never loses what the
-- player wrote (note, relationship, epithet, tags, pinned). Tags come
-- only when the link to that source is new, so a tag the player took off
-- stays off.
-- ---------------------------------------------------------
local TAG_OK = { friend = true, guild = true, rival = true, family = true }
local FILL = { "level", "race", "class", "classFile", "guild", "lastSeen" }

local function Empty(v) return v == nil or v == "" end

local function Text(s)
    s = ns.CleanRpText and ns.CleanRpText(s, ns.IMPORT_NOTE_MAX) or nil
    return s
end

local function AddTags(entry, tags)
    if type(tags) ~= "table" then return 0 end
    entry.tags = type(entry.tags) == "table" and entry.tags or {}
    local have, n = {}, 0
    for _, t in ipairs(entry.tags) do have[t] = true end
    for _, t in ipairs(tags) do
        t = tostring(t):lower()
        if TAG_OK[t] and not have[t] then
            have[t] = true
            entry.tags[#entry.tags + 1] = t
            n = n + 1
        end
    end
    if #entry.tags == 0 then entry.tags = nil end
    return n
end

-- Puts one source's facts on a companion; true when anything changed
function ns.ImportMerge(entry, cand, source)
    if type(entry) ~= "table" or type(cand) ~= "table" or type(source) ~= "string" then return false end
    local changed = false
    entry.linked = type(entry.linked) == "table" and entry.linked or {}
    local link = entry.linked[source]
    local newLink = type(link) ~= "table"
    if newLink then
        link = {}
        entry.linked[source] = link
        changed = true
    end
    if cand.id and link.id ~= cand.id then link.id = cand.id changed = true end
    if cand.relation ~= link.relation then link.relation = cand.relation changed = true end
    if cand.relationName ~= link.relationName then link.relationName = cand.relationName changed = true end
    if Empty(entry.note) then
        local n = Text(cand.note)
        if n then entry.note = n changed = true end
    end
    if Empty(entry.relationship) then
        local r = Text(cand.relationship)
        if r then entry.relationship = r changed = true end
    end
    for _, f in ipairs(FILL) do
        if Empty(entry[f]) and not Empty(cand[f]) then
            local v = ns.SafeStr(tostring(cand[f]))
            if v then entry[f] = Text(v) or nil changed = changed or entry[f] ~= nil end
        end
    end
    if newLink and AddTags(entry, cand.tags) > 0 then changed = true end
    -- 1.2: a personality read from the source fills an empty one only; what the
    -- person picked (or an earlier read) is never overwritten
    if entry.traits == nil and type(cand.traits) == "table" and #cand.traits > 0 then
        local out, seen = {}, {}
        for _, k in ipairs(cand.traits) do
            if ns.COMPANION_TRAIT_OK and ns.COMPANION_TRAIT_OK[k] and not seen[k] and #out < 2 then
                seen[k] = true
                out[#out + 1] = k
            end
        end
        if #out > 0 then
            entry.traits, entry.traitsFrom = out, { source }
            changed = true
        end
    end
    link.at = Now()   -- (when it was last read)
    return changed
end

-- The companion a candidate is: by a link to the same id first, then by name
local function CompanionOf(key, source, id)
    local players = type(RetoldDB) == "table" and RetoldDB.players or {}
    if id and source then
        local k = LinkIndex().bySource[source .. "|" .. tostring(id)]
        if k and players[k] then return k end
    end
    return ns.CompanionByName and ns.CompanionByName(key) or nil
end

-- A new companion from the import (the Ready to Pull row's Add, or Add
-- curated people by themselves). Facts the sources did not give stay
-- empty: no first meeting is made up.
local function Promote(row)
    if type(row) ~= "table" or CompanionOf(row.key) then return nil end
    local entry = ns.NewCompanionEntry("player")
    entry.firstMet, entry.firstMetPlace, entry.lastSeen = "", "", ""
    entry.added, entry.addedAt, entry.importSource = "import", Now(), row.source
    for _, c in ipairs(row.cands) do
        ns.ImportMerge(entry, c, c.source)
        if Empty(entry.firstMet) and not Empty(c.firstMet) then
            entry.firstMet = ns.SafeStr(c.firstMet) or ""
            entry.firstMetPlace = Text(c.firstMetPlace) or ""
        end
    end
    RetoldDB.players[row.key] = entry
    if ns.CarryMetHistory then ns.CarryMetHistory(row.key) end
    ns.Notify("companionChanged", row.key)
    return row.key
end

local function StageIndex(key)
    local low = type(key) == "string" and key:lower()
    for i, r in ipairs(stage.list) do if r.key:lower() == low then return i end end
    return nil
end

-- The row's Add; key, or nil and why
function ns.ImportAdd(key)
    local i = StageIndex(key)
    if not i then return nil, "not on the list" end
    local row = table.remove(stage.list, i)
    if ns.ImportIsDismissed(row.key) then return nil, "hidden" end
    local k = Promote(row)
    ns.Notify("importStaged", #stage.list)
    return k
end

-- Add all shown; how many came
function ns.ImportAddAll()
    local n = 0
    local kept = {}
    for i = #stage.list, 1, -1 do
        local row = stage.list[i]
        if row.avoid and not ns.ImportIsDismissed(row.key) then
            table.insert(kept, 1, row)   -- (marked "avoid" in Social Diary: left out of Add all)
        elseif not ns.ImportIsDismissed(row.key) and Promote(row) then n = n + 1 end
    end
    stage.list = kept
    ns.Notify("importStaged", 0)
    return n
end

-- The Ready to Pull list, for the right page: { key, source, sources =
-- { "socialdiary", ... }, badges = { "[Social Diary]", ... }, tags,
-- preview (relation or note, short), runs }, sorted by name
function ns.ImportStaged() return stage.list end
function ns.ImportStagedCount() return #stage.list end

-- ---------------------------------------------------------
-- Receipts from imported runs: one per run (journey id + instance id +
-- start time), in time order, never over a run of the same place that
-- Retold recorded or kept a receipt of
-- ---------------------------------------------------------
local function ReceiptKey(r)
    return tostring(r.journeyId or "") .. "|" .. tostring(r.instanceId or "") .. "|" .. tostring(r.at or "")
end

local function Overlaps(zone, at, secs, bAt, bSecs)
    if type(zone) ~= "string" then return false end
    bAt = tonumber(bAt) or 0
    if bAt <= 0 then return false end
    return at <= bAt + math.max(tonumber(bSecs) or 0, 60) and bAt <= at + math.max(secs, 60)
end

local function AlreadyHeld(list, zone, at, secs)
    local low = zone:lower()
    for _, r in ipairs(list) do
        if type(r) == "table" and type(r.zone) == "string" and r.zone:lower() == low and Overlaps(zone, at, secs, r.at, r.secs) then
            return true
        end
    end
    for _, run in ipairs(ns.MyRuns and ns.MyRuns() or {}) do
        local z = type(run) == "table" and (run.instanceName or run.zone)
        if type(z) == "string" and z:lower() == low and Overlaps(zone, at, secs, run.startTime, run.duration) then
            return true
        end
    end
    return false
end

-- Keeps one imported run as a receipt; true when it is new
function ns.ImportReceipt(src, r, maps)
    if type(r) ~= "table" or not ns.Get("metRemember") or ns.Dormant() then return false end
    local at, secs, zone = tonumber(r.at) or 0, math.max(tonumber(r.secs) or 0, 0), ns.SafeStr(r.zone)
    if at <= 0 or not zone or zone == "" then return false end
    zone = Text(zone) or zone
    local list = ns.BondReceipts and ns.BondReceipts() or {}
    local key = ReceiptKey(r)
    for _, x in ipairs(list) do
        if type(x) == "table" and x.source == src and ReceiptKey(x) == key then return false end
    end
    if AlreadyHeld(list, zone, at, secs) then return false end
    -- (a full list keeps the newest: an older import would only push out a
    -- newer receipt and come back at the next read)
    if #list >= ns.BOND_RECEIPTS_MAX and type(list[1]) == "table" and at <= (tonumber(list[1].at) or 0) then return false end
    local people, moments, seen = {}, {}, {}
    for _, p in ipairs(type(r.people) == "table" and r.people or {}) do
        local name = Resolve(type(p) == "table" and p.name or p, type(p) == "table" and p.id or nil, maps)
        if name and not Mine(name) and not seen[name:lower()] then
            seen[name:lower()] = true
            people[#people + 1] = name
            moments[name] = { "whole" }
        end
    end
    if #people == 0 then return false end
    table.sort(people)
    local rec = { at = at, secs = secs, zone = zone, evening = ns.MetEvening and ns.MetEvening(at) or nil,
        kind = r.raid and "raid" or "dungeon", people = people, moments = moments, source = src,
        journeyId = r.journeyId, instanceId = r.instanceId }
    if ns.AddBondReceipt then return ns.AddBondReceipt(rec) ~= nil end
    return false
end

-- ---------------------------------------------------------
-- The read: every source that is on, then the list, the links, the
-- curated adds and the receipts. Counts go to the debug log, never a name.
-- ---------------------------------------------------------
local function Preview(c)
    -- (the second is the next different thing there is to say, for when the first only repeats a tag)
    local first, second
    local pool = { c.relationName, c.relation, c.relationship, c.note }
    for i = 1, 4 do
        local s = pool[i] and Text(pool[i])
        if s and s ~= "" then
            s = ns.ClipWords(s, 60)
            if not first then first = s elseif not second and s ~= first then second = s end
        end
    end
    return first, second
end

local function Refresh(why)
    local now = Now()
    local ctx = { now = now, minRuns = ns.Get("importRepeatRuns") or 2, companions = RetoldDB.players or {},
        sourceOn = ns.ImportSourceOn, Clean = ns.CleanRpText }
    local results, maps, report = {}, {}, {}
    -- per source, for the page and the debug log: counts and reasons only
    local per, perList = {}, {}
    idx = LinkIndex()
    for _, def in ipairs(SOURCES) do
        local mode = ns.ImportMode(def.id)
        local p = { id = def.id, label = tostring(def.label or def.id), mode = mode, read = 0, waiting = 0, known = 0,
            linked = 0, hidden = 0, own = 0, unnamed = 0, linkOnly = 0, added = 0, runs = 0, runsKept = 0 }
        per[def.id] = p
        perList[#perList + 1] = p
        if mode then
            local ok, res, err = pcall(def.Read, mode, ctx)
            if not ok or type(res) ~= "table" then
                -- (another addon's broken file is not our error: info, not an error report)
                p.why = tostring(ok and err or res)
                ns.Debug("info", "import " .. def.id .. ": nothing read (" .. p.why .. ")")
            else
                results[#results + 1] = { def = def, mode = mode, res = res }
                if type(res.names) == "table" then maps[#maps + 1] = res.names end
                p.read = type(res.candidates) == "table" and #res.candidates or 0
                p.runs = type(res.receipts) == "table" and #res.receipts or 0
                p.left = type(res.left) == "table" and res.left or nil
                p.more = tonumber(res.more) or 0
                p.skipped = tonumber(res.skipped) or 0
            end
        else
            -- why it was not read at all
            local set = def.setting and ns.Get(def.setting) or nil
            p.off = (not set or set == "OFF") and "switched off"
                or (not ns.ImportSourceThere(def)) and "addon not loaded" or "not read"
        end
    end
    -- people: one row per person, sources in reading order
    local rows, order = {}, {}
    local linked, added, hidden, own, dropped = 0, 0, 0, 0, 0
    local enrich = ns.Get("importEnrich")
    for _, r in ipairs(results) do
        local src, curated = r.def.id, r.def.curated and r.def.curated[r.mode] or false
        local p = per[src]
        for _, c in ipairs(type(r.res.candidates) == "table" and r.res.candidates or {}) do
            local key = type(c) == "table" and Resolve(c.name, c.id, maps)
            if not key then
                dropped = dropped + 1
                p.unnamed = p.unnamed + 1
            elseif Mine(key) then
                own = own + 1
                p.own = p.own + 1
            else
                c.source = src
                local comp = CompanionOf(key, src, c.id)
                if comp then
                    p.known = p.known + 1
                    -- (Total RP 3's facts follow Read RP profiles too)
                    if enrich and (src ~= "trp3" or ns.RpProfilesOn()) and ns.ImportMerge(RetoldDB.players[comp], c, src) then
                        linked = linked + 1
                        p.linked = p.linked + 1
                        ns.Notify("companionChanged", comp)
                    end
                elseif ns.ImportIsDismissed(key) then
                    hidden = hidden + 1
                    p.hidden = p.hidden + 1
                elseif c.enrichOnly then
                    p.linkOnly = p.linkOnly + 1
                else
                    local row = rows[key:lower()]
                    if not row then
                        row = { key = key, source = src, sources = {}, badges = {}, cands = {}, runs = 0, curated = false, avoid = false, from = {} }
                        rows[key:lower()] = row
                        order[#order + 1] = row
                    end
                    if not row.from[src] then
                        row.from[src] = true
                        row.sources[#row.sources + 1] = src
                        row.badges[#row.badges + 1] = "[" .. tostring(r.def.label or src) .. "]"
                    end
                    row.cands[#row.cands + 1] = c
                    row.runs = math.max(row.runs, tonumber(c.runs) or 0)
                    -- (a person the adapter marks by hand counts as curated; one it says
                    -- nothing about follows the mode's table)
                    local by = c.curated
                    if by == nil then by = curated end
                    row.curated = row.curated or by == true
                    if row.classFile == nil and type(c.classFile) == "string" and c.classFile ~= "" then row.classFile = c.classFile end
                    row.avoid = row.avoid or c.avoid == true
                    if not row.preview then row.preview, row.preview2 = Preview(c) end
                    if type(c.tags) == "table" then
                        row.tags = row.tags or {}
                        for _, t in ipairs(c.tags) do if TAG_OK[t] then row.tags[t] = true end end
                    end
                end
            end
        end
    end
    -- curated adds (Add curated people by themselves); the rest wait
    local list = {}
    local auto = ns.Get("importAutoAdd")
    for _, row in ipairs(order) do
        if auto and row.curated and not row.avoid and Promote(row) then
            added = added + 1
            for _, src in ipairs(row.sources) do per[src].added = per[src].added + 1 end
        else
            list[#list + 1] = row
            for _, src in ipairs(row.sources) do per[src].waiting = per[src].waiting + 1 end
        end
    end
    table.sort(list, function(a, b) return a.key < b.key end)
    if ns.Get("importStage") or why == "open" then
        stage.list, stage.at = list, now
    end
    -- runs as receipts
    local receipts = 0
    for _, r in ipairs(results) do
        for _, x in ipairs(type(r.res.receipts) == "table" and r.res.receipts or {}) do
            local ok, new = pcall(ns.ImportReceipt, r.def.id, x, maps)
            if ok and new then
                receipts = receipts + 1
                per[r.def.id].runsKept = per[r.def.id].runsKept + 1
            end
        end
        report[#report + 1] = string.format("%s %s %d", r.def.id, r.mode,
            type(r.res.candidates) == "table" and #r.res.candidates or 0)
    end
    ns.Debug("info", string.format("import (%s): %s; %d on the list, %d linked, %d added, %d hidden, %d own, %d unnamed, %d runs kept",
        tostring(why or "read"), #report > 0 and table.concat(report, ", ") or "no source", #stage.list,
        linked, added, hidden, own, dropped, receipts))
    -- each source by itself: what it gave and why each person is not on the
    -- list (counts and reasons, never a name)
    for _, p in ipairs(perList) do
        local line
        if p.off then
            line = p.off
        elseif p.why then
            line = "nothing read (" .. p.why .. ")"
        else
            local left = {}
            for reason, n in pairs(p.left or {}) do left[#left + 1] = tostring(reason) .. " " .. tostring(n) end
            table.sort(left)
            line = string.format("%s: %d read; %d wait on the list, %d already companions (%d newly linked), %d hidden or removed, %d own characters, %d without a full name, %d link only, %d added; %d runs read, %d kept; %d more met often but not offered in this mode; left out by the source: %s",
                tostring(p.mode), p.read, p.waiting, p.known, p.linked, p.hidden, p.own, p.unnamed, p.linkOnly, p.added,
                p.runs, p.runsKept, p.more or 0, #left > 0 and table.concat(left, ", ") or "none")
        end
        ns.Debug("info", "import source " .. p.id .. " (" .. tostring(why or "read") .. "): " .. line)
    end
    lastReport = perList
    ns.Notify("importStaged", #stage.list)
    return #stage.list, linked, added, receipts
end

-- What the last read found, source by source, for the Ready to Pull page:
-- { { id, label, mode, read, waiting, known, linked, hidden, own, unnamed,
--     linkOnly, added, runs, runsKept, more, left = { [reason] = n },
--     why (the read failed), off (not read: why) }, ... }. Counts only.
function ns.ImportReport() return lastReport end

-- Returns how many wait on the list, linked, added, runs kept; nil when
-- nothing may be read (an account that has not begun)
function ns.ImportRefresh(why)
    if type(RetoldDB) ~= "table" or ns.Dormant() then return nil end
    idx = nil
    local ok, a, b, c, d = pcall(Refresh, why)
    idx = nil
    if not ok then
        ns.Debug("error", "import: " .. tostring(a))
        return nil
    end
    return a, b, c, d
end

-- ---------------------------------------------------------
-- When it reads: once after entering the world (deferred, never in
-- combat), and each time the Import page opens (ns.ImportRefresh("open")).
-- Nothing in chat, nothing opens by itself.
-- ---------------------------------------------------------
local function InCombat()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player"))) or false
end

local function QuietRead()
    if ran then return end
    if InCombat() then pending = true return end
    pending, ran = false, true
    local ok, err = pcall(ns.ImportRefresh, "login")
    if not ok then ns.Debug("error", "import: " .. tostring(err)) end
end

ns.On("PLAYER_ENTERING_WORLD", function()
    if ran or #SOURCES == 0 then return end
    if C_Timer and C_Timer.After then C_Timer.After(ns.IMPORT_DEFER, QuietRead) else QuietRead() end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
    if pending then QuietRead() end
end)

local repeatGen = 0
-- (a source switched in Options reads again at once)
ns.Listen("setting", function(key)
    if type(key) ~= "string" or not key:find("^import") or not ran or InCombat() then return end
    -- (the number of runs together is changed in steps: it reads once, when the
    -- steps stop, not at each one)
    if key == "importRepeatRuns" and C_Timer and C_Timer.After then
        repeatGen = repeatGen + 1
        local mine = repeatGen
        C_Timer.After(0.8, function()
            if mine == repeatGen and ran and not InCombat() then pcall(ns.ImportRefresh, "option") end
        end)
        return
    end
    pcall(ns.ImportRefresh, "option")
end)
