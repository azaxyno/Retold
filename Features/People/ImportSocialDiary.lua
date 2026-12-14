local ADDON_NAME, ns = ...

-- =========================================================
-- Companion import, source 1: Social Diary (read only).
-- Reads the diary of this character (or the shared one when Social Diary
-- shares it) and hands the core the people the player inked in by hand.
-- Never reads strangers, never writes, never copies a chat excerpt.
-- Layout known: diary schema 10 (Dev/ADDON_INTEROP_SCHEMAS.md, section 2).
--   INKED     people inked in by hand (not by its auto-add rules)
--   FREQUENT  those, and anyone met often (groups, trades, talks, runs)
-- In character later: a name in someone else's diary reads as a person
-- the player already knew; nothing here is told as an import.
-- =========================================================

local MAX_SCHEMA = 10
local AUTO = { auto_group = true, auto_seen = true, sample = true }
local PRESET = { friend = "friend", helper = "friend", foe = "rival" }   -- "avoid" has no Retold tag
local MEANINGFUL = { group_join = true, trade = true }

local function G(name) return rawget(_G, name) end
local function T(v) return type(v) == "table" and v or nil end

local function Stamp(t)
    t = tonumber(t)
    if not t or t <= 0 or not date then return nil end
    local ok, s = pcall(date, "%Y-%m-%d %H:%M", t)
    return ok and s or nil
end

local function ClassName(file)
    file = ns.SafeStr(file)
    if not file or file == "" then return nil, nil end
    local names = T(rawget(_G, "LOCALIZED_CLASS_NAMES_MALE"))
    local name = names and ns.SafeStr(names[file]) or nil
    return name or (file:sub(1, 1):upper() .. file:sub(2):lower()), file
end

-- The diary in use for this character, or nil, "why"
local function PickDiary()
    local acc, chr = T(G("SocialDiaryDB")), T(G("SocialDiaryCharDB"))
    if not acc and not chr then return nil, "no saved variables" end
    local settings = acc and T(acc.settings)
    local shared = settings and settings.shareDiary == true
    local diary = shared and acc.shared or (chr and chr.data)
    if type(diary) ~= "table" then return nil, "no diary" end
    local schema = diary.schema
    if type(schema) ~= "number" or schema > MAX_SCHEMA then
        return nil, "diary layout " .. tostring(schema) .. " is not one we know"
    end
    return diary, nil, shared, acc
end

-- The newest name of a character record, "First Last", or nil
local function NameOf(rec)
    rec = T(rec)
    local names = rec and T(rec.names)
    local n = names and T(names[#names])
    if not n then return nil end
    local first, last = ns.SafeStr(n.first), ns.SafeStr(n.surname)
    if not first or first == "" or not last or last == "" then return nil end
    return first .. " " .. last
end

local function CuratedEntry(e)
    local src = type(e.addedContext) == "table" and e.addedContext.source or nil
    if src and AUTO[src] then return false end
    if src and src ~= "unknown" then return true end
    -- old or odd entry: curated only when the player wrote something
    if type(e.note) == "string" and e.note ~= "" then return true end
    if type(e.relationship) == "string" and e.relationship ~= "" then return true end
    for _, t in ipairs(T(e.tags) or {}) do if PRESET[t] or t == "avoid" then return true end end
    return false
end

local function Read(mode, ctx)
    local diary, why, shared, acc = PickDiary()
    if not diary then return nil, why end
    local me = ns.SafeStr(UnitGUID and UnitGUID("player") or nil)
    if shared and not me then return nil, "shared diary and no character id" end
    local own = {}
    for guid in pairs(T(acc and acc.own) or {}) do own[guid] = true end
    if me then own[me] = true end

    local inked = T(diary.diary) or {}
    local chars = T(diary.characters) or {}
    local declined = T(diary.meta) and T(diary.meta.declined) or {}
    local frequent = mode == "FREQUENT"
    local rtsOn = ctx and ctx.sourceOn and ctx.sourceOn("rts")
    local minRuns = ctx and ctx.minRuns or 2

    -- shared runs per person: visits that ended, not read from Road to Sixty
    -- (counted in every mode: INKED tells how many more FREQUENT would offer)
    local visits, skipped = {}, 0
    local left = {}   -- why a person of the diary is not handed on: reason -> how many
    local function Left(why) left[why] = (left[why] or 0) + 1 end
    do
        for _, v in pairs(T(diary.instances) or {}) do
            if type(v) == "table" and v.endedAt and not (shared and me and v.me ~= me)
               and not (rtsOn and type(v.imported) == "string" and v.imported:sub(1, 5) == "rt60:") then
                for _, m in ipairs(T(v.members) or {}) do
                    local guid = type(m) == "table" and m.guid or nil
                    if guid and guid ~= v.me then visits[guid] = (visits[guid] or 0) + 1 end
                end
            end
        end
    end
    -- meaningful exchanges per person, from the diary's own rows
    local function Count(guid)
        local n = visits[guid] or 0
        local rows = T(diary.interactions) and T(diary.interactions[guid])
        local wi, wo = false, false
        for _, r in ipairs(rows or {}) do
            if type(r) == "table" and not (shared and me and r.me ~= me) then
                if MEANINGFUL[r.type] then n = n + 1
                elseif r.type == "whisper_in" then wi = true
                elseif r.type == "whisper_out" then wo = true end
            end
        end
        if wi and wo then n = n + 1 end
        return n
    end

    local candidates, names, seen = {}, {}, {}
    local function Build(guid, e, curated)
        local rec = rawget(chars, guid)
        local name = NameOf(rec)
        if not name then skipped = skipped + 1 Left("no full name") return end
        local c = { name = name, id = guid, tags = {}, curated = curated == true }
        if e then
            local sawTag = {}
            for _, t in ipairs(T(e.tags) or {}) do
                if type(t) == "string" then
                    local k = PRESET[t:lower()]
                    if k and not sawTag[k] then sawTag[k] = true c.tags[#c.tags + 1] = k end
                    if t:lower() == "avoid" then c.avoid = true end
                end
            end
            c.note = type(e.note) == "string" and e.note or nil
            c.relationship = type(e.relationship) == "string" and e.relationship or nil
            if type(e.guildAtAdd) == "string" and e.guildAtAdd ~= "" then c.guild = e.guildAtAdd end
            local ctxt = T(e.addedContext)
            if ctxt then c.firstMetPlace = ns.SafeStr(ctxt.zone) end
            c.firstMet = Stamp(e.addedAt)   -- (only until the diary's own first-seen date, below)
        end
        if rec then
            c.level = tonumber(rec.level) or c.level
            c.race = ns.SafeStr(rec.race)
            c.class, c.classFile = ClassName(rec.class or (e and e.class))
            c.guild = ns.SafeStr(rec.guild) or c.guild
            c.firstMet = Stamp(rec.firstSeen) or c.firstMet   -- the first time the diary saw them; the inked date only when it has none
            c.lastSeen = Stamp(rec.lastSeen)
            local at = T(rec.seen)
            c.firstMetPlace = c.firstMetPlace or (at and ns.SafeStr(at.zone)) or nil
        end
        if frequent then c.runs = Count(guid) end
        candidates[#candidates + 1] = c
        names[guid] = name
        seen[guid] = true
    end

    -- inked in, by hand
    for guid, e in pairs(inked) do
        if type(guid) ~= "string" or type(e) ~= "table" then Left("odd entry")
        elseif own[guid] then Left("own character")
        elseif declined[guid] then Left("declined in the diary")
        elseif shared and me and e.addedBy and e.addedBy ~= me then Left("inked by another character")
        elseif not seen[guid] then
            if e.addedContext and type(e.addedContext) == "table" and e.addedContext.source == "sample" then
                skipped = skipped + 1
                Left("sample entry")
            elseif CuratedEntry(e) then Build(guid, e, true)
            elseif frequent and Count(guid) >= minRuns then Build(guid, e, false)
            else Left(frequent and "added by the diary itself, met too seldom" or "added by the diary itself") end
        end
    end
    -- met often (everyone who is not a stranger: a record in characters)
    -- (INKED: only counted, so the page can say how many more there are;
    -- someone already a companion is not counted as more)
    local more = 0
    for guid in pairs(chars) do
        if type(guid) == "string" and not seen[guid] and not own[guid] and not declined[guid]
           and not inked[guid] and Count(guid) >= minRuns then
            if frequent then
                Build(guid, nil, false)
            else
                local name = NameOf(rawget(chars, guid))
                if name and not (ctx and type(ctx.companions) == "table" and ctx.companions[name]) then more = more + 1 end
            end
        end
    end
    return { candidates = candidates, names = names, skipped = skipped, left = left, more = more }
end

ns.RegisterImportSource({
    id = "socialdiary", order = 10, label = "Social Diary", addon = "social_diary",
    setting = "importSocialDiary", curated = { INKED = true }, Read = Read,   -- (each person also says it: a hand-inked one is curated in any mode)
})
