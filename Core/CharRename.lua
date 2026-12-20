local ADDON_NAME, ns = ...

-- =========================================================
-- A renamed character (1.2, B4: "this was me"). Books, runs, companions,
-- memories and set progress belong to a character by its name
-- (Characters.lua). After a paid rename the game names the character
-- anew, so all of it waits under a name nobody plays any more.
--
-- Nothing recorded is rewritten. Moving an old name to this character:
--   * its table in RetoldDB.chars (first-run hints, memories, set
--     progress, signature, its people: companions, people met, letters,
--     bond receipts) is folded into this character's; what this one
--     already has stays, the old one only fills what is missing;
--   * RetoldDB.renamed[old name, lower case] = { to = "New Name", realm,
--     at, from = old key, guid, sure, was } makes ns.SameCharacter treat
--     the old name as this character, so the old runs, books, seasons and
--     Full Logs are this character's without changing a word of them
--     (the old name stays in them as it was lived). `was` is a copy of
--     the old table, kept only when the game could not prove it was the
--     same character (no matching GUID).
-- If the old name ever logs in again (ns.RenameLoginCheck, at login): a
-- character renamed back takes its table and names back; another
-- character with that name ends the move: unproven, the old table and
-- records go back to it; proven, the records from before the move stay
-- with the renamed one (rec.owner) and the name is free.
--
-- Who a character is (written at every login and level-up, nothing shown):
--   chars[key].guid, .class (class file), .level, .name, .seenAt, .sex
--   (1.4: sex is the game's 2 or 3, so a book of another character on the
--   account says she or he)
-- A character from before 1.2 is told by its own newest run: its own line
-- in the roster holds its GUID, class and level.
--
-- The question comes by itself once per character, only when (the
-- author's ruling): this character has no book and no companion yet, the
-- account has begun, and an old name fits it: the same GUID, or (no GUID
-- known for it) the same class, a level at or under this one's, and this
-- one at level 10 or more. "No" or Escape never asks again
-- (chars[key].renameAsked). Options > General > "I renamed this
-- character..." opens the same window by hand, with every old name. The
-- note and the window are in UI/UI_CharRename.lua.
-- =========================================================
ns.RENAME_MIN_LEVEL = 10
local IDENT = { guid = true, class = true, level = true, name = true, seenAt = true, renameAsked = true, realm = true, sex = true }

local function DB() return type(RetoldDB) == "table" and RetoldDB or nil end
local function Num(x) return tonumber(x) or 0 end

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

local function IsList(t)
    return type(t) == "table" and (#t > 0 or next(t) == nil)
end

-- dst keeps what it has; src fills what it lacks (an empty table counts
-- as lacking), into nested tables up to `depth`
local function Fill(dst, src, depth)
    for k, v in pairs(src) do
        local d = dst[k]
        if d == nil or (type(d) == "table" and next(d) == nil) then
            dst[k] = v
        elseif depth > 0 and type(d) == "table" and type(v) == "table" and not IsList(d) and not IsList(v) then
            Fill(d, v, depth - 1)
        end
    end
end

-- This character, live: key, display name, GUID, class file, level
function ns.WhoAmI()
    local guid = UnitGUID and ns.SafeStr(UnitGUID("player")) or nil
    local cls
    if UnitClass then
        local ok, _, file = pcall(UnitClass, "player")
        cls = ok and ns.SafeStr(file) or nil
    end
    local lvl = UnitLevel and ns.SafeNum(UnitLevel("player")) or nil
    local sex
    if UnitSex then
        local ok, v = pcall(UnitSex, "player")
        v = ok and ns.SafeNum(v) or nil
        if v == 2 or v == 3 then sex = v end
    end
    return { key = ns.MyCharKey(), name = ns.Me(), realm = ns.MyRealm(), guid = guid ~= "" and guid or nil,
        class = cls ~= "" and cls or nil, level = lvl and lvl > 0 and lvl or nil, sex = sex }
end

local function Stamp()
    local me = ns.WhoAmI()
    if not me.key then return end
    local c = ns.CharState()
    c.name = me.name
    c.guid = me.guid or c.guid
    c.class = me.class or c.class
    c.level = me.level or c.level
    c.sex = me.sex or c.sex
    c.seenAt = time and time() or c.seenAt
end
ns.StampCharacter = Stamp

-- The records that are truly this name's (an owner is written; a record
-- nobody can place is not counted)
local function Owned(rec, key)
    if type(rec) ~= "table" or rec.example then return false end
    local owner = ns.OwnerOf(rec)
    if not owner then return false end
    if type(rec.realm) == "string" and rec.realm ~= "" and not owner:find("-", 1, true) then owner = owner .. "-" .. rec.realm end
    return ns.SameCharacter(owner, key)
end

-- Who an old name was, from its table, else from its own newest run
local function Identity(key, c)
    local id = { guid = c and c.guid, class = c and c.class, level = c and tonumber(c.level) }
    if id.guid and id.class and id.level then return id end
    local best, bestT
    local db = DB()
    for _, adv in ipairs(db and type(db.adventures) == "table" and db.adventures or {}) do
        if Owned(adv, key) and not adv.shared and (not bestT or Num(adv.startTime) > bestT) then best, bestT = adv, Num(adv.startTime) end
    end
    if best then
        local owner = ns.OwnerOf(best)
        for _, p in ipairs(type(best.participants) == "table" and best.participants or {}) do
            if type(p) == "table" and type(p.name) == "string" and ns.SameCharacter(p.name, owner) then
                id.guid = id.guid or (type(p.guid) == "string" and p.guid ~= "" and p.guid or nil)
                id.class = id.class or (type(p.classFile) == "string" and p.classFile ~= "" and p.classFile or nil)
                id.level = id.level or tonumber(p.level)
            end
        end
        id.level = id.level or tonumber(best.levelEnd) or tonumber(best.levelStart)
    end
    return id
end

-- What would move with an old name (counts only)
function ns.RenamePreview(key)
    local db = DB()
    local p = { books = 0, runs = 0, companions = 0, receipts = 0, memories = 0, sets = 0, seasons = 0, total = 0 }
    if not db or type(key) ~= "string" then return p end
    for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
        if (type(st) == "table" and (st.story or "") ~= "") and Owned(st, key) then p.books = p.books + 1 end
    end
    for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
        if Owned(adv, key) then p.runs = p.runs + 1 end
    end
    for _, s in pairs(type(db.seasons) == "table" and db.seasons or {}) do
        if type(s) == "table" and type(s.char) == "string" and ns.SameCharacter(s.char, key) then p.seasons = p.seasons + 1 end
    end
    local c = type(db.chars) == "table" and db.chars[key] or nil
    local people = type(c) == "table" and c.people or nil
    if type(db.peopleOf) == "string" and db.peopleOf == key then people = db end
    if type(people) == "table" then
        for _ in pairs(type(people.players) == "table" and people.players or {}) do p.companions = p.companions + 1 end
        p.receipts = type(people.bondReceipts) == "table" and #people.bondReceipts or 0
    end
    if type(c) == "table" then
        local r = type(c.recall) == "table" and c.recall or nil
        for _ in pairs(r and type(r.books) == "table" and r.books or {}) do p.memories = p.memories + 1 end
        local seen = {}
        for _, f in ipairs({ "setGrind", "setBest" }) do
            for id in pairs(type(c[f]) == "table" and c[f] or {}) do
                if not seen[tostring(id)] then seen[tostring(id)] = true p.sets = p.sets + 1 end
            end
        end
    end
    p.total = p.books + p.runs + p.companions + p.receipts + p.memories + p.sets + p.seasons
    return p
end

-- The old names this character could have had. all: every other
-- character with something to move (the window opened by hand); else
-- only the ones that fit (the question at login). Each:
-- { key, name, class, level, sure, fits, preview }, the surest first.
function ns.RenameCandidates(all)
    local db = DB()
    if not db then return {} end
    local me = ns.WhoAmI()
    if not me.key then return {} end
    local _, myRealm = ns.SplitCharKey(me.key)
    local keys, seen = {}, {}
    local function Add(k)
        if type(k) ~= "string" or k == "" or ns.SameCharacter(k, me.key) then return end
        local n, r = ns.SplitCharKey(k)
        if not n then return end
        local id = n .. "-" .. (r or "")
        if seen[id] or (not r and seen["?" .. n]) then return end
        seen[id], seen["?" .. n] = true, true
        keys[#keys + 1] = k
    end
    local realmKeyed = {}
    for k, t in pairs(type(db.chars) == "table" and db.chars or {}) do
        if type(t) == "table" and type(k) == "string" and k:find("-", 1, true) then realmKeyed[#realmKeyed + 1] = k end
    end
    table.sort(realmKeyed)
    for _, k in ipairs(realmKeyed) do Add(k) end
    for k, t in pairs(type(db.chars) == "table" and db.chars or {}) do
        if type(t) == "table" then Add(k) end
    end
    for _, k in ipairs((ns.AccountCharacters(db))) do Add(k) end
    local out = {}
    for _, k in ipairs(keys) do
        local c = type(db.chars) == "table" and db.chars[k] or nil
        c = type(c) == "table" and c or nil
        local p = ns.RenamePreview(k)
        if p.total > 0 then
            local id = Identity(k, c)
            local _, r = ns.SplitCharKey(k)
            local sure = me.guid ~= nil and id.guid == me.guid
            local other = me.guid ~= nil and id.guid ~= nil and id.guid ~= me.guid
            local realmOk = not r or not myRealm or r == myRealm
            local fits = sure or (not other and realmOk and id.class ~= nil and id.class == me.class
                and Num(me.level) >= ns.RENAME_MIN_LEVEL and id.level ~= nil and Num(me.level) >= id.level)
            if all or fits then
                out[#out + 1] = { key = k, name = (c and c.name) or ns.StripRealm(k), class = id.class, level = id.level,
                    sure = sure, fits = fits, preview = p }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.sure ~= b.sure then return a.sure end
        if a.fits ~= b.fits then return a.fits end
        if a.preview.books ~= b.preview.books then return a.preview.books > b.preview.books end
        return a.key < b.key
    end)
    return out
end

-- True while this character has no book and no companion of its own
function ns.CharacterIsNew()
    local db = DB()
    if not db then return false end
    for _, st in ipairs(ns.GetStories and ns.GetStories() or {}) do
        if type(st) == "table" and not st.example then return false end
    end
    if type(db.players) == "table" and next(db.players) ~= nil then return false end
    return true
end

-- Moves an old name to this character. Returns true and the preview of
-- what came along, or false and why (player words).
function ns.MoveCharacter(oldKey)
    local db = DB()
    local me = ns.WhoAmI()
    if not db or not me.key then return false, "Your character is not known yet. Try again in a moment." end
    if type(oldKey) ~= "string" or oldKey == "" then return false, "Pick the old name first." end
    if ns.SameCharacter(oldKey, me.key) then return false, "That is this character already." end
    local n = ns.SplitCharKey(oldKey)
    if not n then return false, "Pick the old name first." end
    local p = ns.RenamePreview(oldKey)
    local chars = type(db.chars) == "table" and db.chars or {}
    db.chars = chars
    local old = type(chars[oldKey]) == "table" and chars[oldKey] or nil
    local id = Identity(oldKey, old)
    local sure = me.guid ~= nil and id.guid == me.guid
    ns.UsePeopleOf()
    local cur = ns.CharState()
    local was = (old and not sure) and Copy(old) or nil
    if old then
        for k, v in pairs(old) do
            if k ~= "people" and not IDENT[k] then
                local d = cur[k]
                if d == nil or (type(d) == "table" and next(d) == nil) then cur[k] = v
                elseif type(d) == "table" and type(v) == "table" and not IsList(d) and not IsList(v) then Fill(d, v, 2) end
            end
        end
        local of, nf = type(old.recall) == "table" and tonumber(old.recall.firstSeen), type(cur.recall) == "table" and tonumber(cur.recall.firstSeen)
        if of and nf and of < nf then cur.recall.firstSeen = of end
        local op = type(old.people) == "table" and old.people or nil
        for _, pk in ipairs(op and ns.CHAR_PEOPLE or {}) do
            local src = op[pk]
            if type(src) == "table" then
                db[pk] = type(db[pk]) == "table" and db[pk] or {}
                local dst = db[pk]
                if pk == "bondReceipts" then
                    local have = {}
                    for _, r in ipairs(dst) do
                        if type(r) == "table" then have[tostring(r.runId) .. "|" .. tostring(r.at) .. "|" .. tostring(r.kind)] = true end
                    end
                    for _, r in ipairs(src) do
                        local rk = type(r) == "table" and (tostring(r.runId) .. "|" .. tostring(r.at) .. "|" .. tostring(r.kind)) or nil
                        if rk and not have[rk] then have[rk] = true dst[#dst + 1] = r end
                    end
                    table.sort(dst, function(a, b) return Num(a.at) < Num(b.at) end)
                    local cap = tonumber(ns.BOND_RECEIPTS_MAX) or 200
                    while #dst > cap do table.remove(dst, 1) end
                else
                    Fill(dst, src, 1)
                end
            end
        end
        chars[oldKey] = nil
    end
    db.renamed = type(db.renamed) == "table" and db.renamed or {}
    db.renamed[n] = { to = me.name, realm = me.realm, at = time and time() or 0, from = oldKey,
        guid = id.guid or me.guid, sure = sure or nil, was = was }
    -- (the old name may itself have been someone's new name: that one now
    -- leads here too, through the chain)
    ns.charsEpoch = (ns.charsEpoch or 0) + 1
    local line = string.format("%s: books %d, runs %d, companions %d, receipts %d, memories %d, sets %d, seasons %d",
        sure and "proven by guid" or "chosen by the player", p.books, p.runs, p.companions, p.receipts, p.memories, p.sets, p.seasons)
    ns.Debug("info", "character renamed: an old name now belongs to " .. tostring(me.name) .. " (" .. line .. ")")
    if ns.SelfCheckNote then ns.SelfCheckNote("rename moved", line) end
    ns.Notify("charRenamed", oldKey)
    ns.Notify("shelfChanged")
    ns.Notify("companionChanged")
    ns.Notify("metChanged")
    return true, p
end

-- Records from before a move stay with the renamed character for good
local function Pin(e)
    local db = DB()
    local at = Num(e.at)
    local function One(rec)
        if type(rec) ~= "table" or rec.example then return end
        local owner = ns.OwnerOf(rec)
        local on = owner and ns.SplitCharKey(owner)
        local en = ns.SplitCharKey(e.from)
        local t = Num(rec.startTime) > 0 and Num(rec.startTime) or Num(rec.importedAt)
        if on and on == en and t <= at then rec.owner = e.to end
    end
    for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do One(adv) end
    for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do One(st) end
    for _, s in pairs(type(db.seasons) == "table" and db.seasons or {}) do
        if type(s) == "table" and type(s.char) == "string" and ns.SplitCharKey(s.char) == ns.SplitCharKey(e.from) then s.char = e.to end
    end
end

-- At login, before anything reads this character's table: a name that
-- was moved and logs in again
function ns.RenameLoginCheck()
    local db = DB()
    local map = db and db.renamed
    if type(map) ~= "table" or next(map) == nil then return end
    local me = ns.WhoAmI()
    if not me.key then return end
    local n, r = ns.SplitCharKey(me.key)
    local e = map[n]
    if type(e) ~= "table" or (r and type(e.realm) == "string" and e.realm:lower() ~= r) then return end
    map[n] = nil
    db.chars = type(db.chars) == "table" and db.chars or {}
    if me.guid and e.guid == me.guid then
        -- renamed back: the newer name's table and records come back here
        local toKey = ns.CharKey(e.to, e.realm)
        local t = db.chars[toKey]
        if type(t) == "table" and type(db.chars[me.key]) ~= "table" then
            db.chars[toKey] = nil
            db.chars[me.key] = t
            if type(db.peopleOf) == "string" and ns.SplitCharKey(db.peopleOf) == ns.SplitCharKey(toKey) then db.peopleOf = me.key end
        end
        local tn = ns.SplitCharKey(e.to)
        if tn and tn ~= n then
            map[tn] = { to = me.name, realm = me.realm, at = time and time() or 0, from = toKey, guid = me.guid, sure = true }
        end
        ns.Debug("info", "character renamed back: " .. tostring(me.name))
        if ns.SelfCheckNote then ns.SelfCheckNote("rename back", "proven by guid") end
    elseif e.sure then
        -- someone new took the freed name: the old records stay with the
        -- renamed character, the name is this one's from now on
        Pin(e)
        ns.Debug("info", "an old name is played again by another character; its old books stay where they went")
        if ns.SelfCheckNote then ns.SelfCheckNote("rename name reused", "records pinned") end
    else
        -- the move was a guess and this name is alive: it gets its own back
        if type(e.was) == "table" and type(db.chars[me.key]) ~= "table" then db.chars[me.key] = e.was end
        ns.Debug("info", "an old name logged in again: its books and companions are its own again")
        if ns.SelfCheckNote then ns.SelfCheckNote("rename undone", "the old name logged in") end
    end
    ns.charsEpoch = (ns.charsEpoch or 0) + 1
end

-- ---------------------------------------------------------------------
-- The question at login
-- ---------------------------------------------------------------------
local asked = false
local TRY_EVERY, TRY_MAX, FIRST_WAIT = 20, 12, 25

-- The old name the question may name now, or nil and why not
function ns.RenameQuestionDue()
    if not DB() then return nil, "no data" end
    if ns.Dormant and ns.Dormant() then return nil, "dormant" end
    local c = ns.CharState()
    if c.renameAsked then return nil, "asked before" end
    if not ns.CharacterIsNew() then return nil, "has books or companions" end
    local list = ns.RenameCandidates(false)
    if #list == 0 then return nil, "no old name fits" end
    return list
end

local function Ask(list)
    local c = ns.CharState()
    local m = { kind = "renamed", stay = true, buttons = {} }
    local one = list[1]
    local what = {}
    if one.preview.books > 0 then what[#what + 1] = one.preview.books .. (one.preview.books == 1 and " book" or " books") end
    if one.preview.companions > 0 then what[#what + 1] = one.preview.companions .. (one.preview.companions == 1 and " companion" or " companions") end
    if #what == 0 then what[1] = "adventures" end
    if #list == 1 then
        m.say = "Was this character renamed? Retold keeps " .. table.concat(what, " and ") .. " for |cffffd100" ..
            tostring(one.name) .. "|r, who could be this character before a new name."
    else
        m.say = "Was this character renamed? Retold keeps books for " .. #list .. " older names that could be this character."
    end
    m.buttons[1] = { label = "Let me see", fn = function()
        c.renameAsked = "seen"
        ns.Notify("openRename", { list = list, asked = true })
    end }
    m.buttons[2] = { label = "No", notNow = true, fn = function() c.renameAsked = "no" end }
    -- (never shown: it may come at the next login)
    m.dropped = function() end
    m.still = function() return not c.renameAsked end
    if ns.Ask(m) then
        if ns.SelfCheckNote then ns.SelfCheckNote("rename asked", (one.sure and "guid" or "class and level") .. ", " .. #list .. " name(s)") end
    end
end

local function Try(n)
    if asked then return end
    local list, why = ns.RenameQuestionDue()
    if not list then
        if ns.SelfCheckNote then ns.SelfCheckNote("rename question", "not asked: " .. tostring(why)) end
        return
    end
    local inInst = IsInInstance and ns.SafeBool(IsInInstance())
    local ok, quiet = ns.QuietMay("rename", "login")
    if inInst or not ok then
        if n < TRY_MAX and C_Timer and C_Timer.After then C_Timer.After(TRY_EVERY, function() Try(n + 1) end) end
        return
    end
    asked = true
    Ask(list)
end

ns.RegisterMessage("renamed", { head = "A new name?", exempt = true })

ns.On("PLAYER_LOGIN", function()
    pcall(Stamp)
end)
ns.On("PLAYER_LEVEL_UP", function(_, lvl)
    local c = ns.CharState()
    c.level = ns.SafeNum(lvl) or c.level
end)
ns.On("PLAYER_ENTERING_WORLD", function()
    if asked or not (C_Timer and C_Timer.After) then return end
    C_Timer.After(FIRST_WAIT, function() Try(1) end)
end)
