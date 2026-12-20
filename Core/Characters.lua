local ADDON_NAME, ns = ...

-- =========================================================
-- Characters (0.8.3): whose is it. Every run and every book belongs to
-- one character of the account, its owner: the one who recorded it, or
-- the one who was given it by a friend. Each character sees only its own
-- runs, books and Journal, a live run goes on only for the character
-- that recorded it, and each character has its own first run (the
-- letter, the guide, the tips). Settings stay for the whole account.
--
--   rec.owner   written on a friend's book (its char is the friend) and
--               where saved-data step 17 had to guess; otherwise a run or
--               book belongs to its recorder, rec.char
--   RetoldDB.chars[key] = { setupVersion, setupOffers, guideDone,
--               guideOffers, hints }: each character's first run;
--               (1.2) key = "First Last-Realm" (ns.CharKey); who it is:
--               guid, class, level, name, seenAt (Core/CharRename.lua)
--               signature (1.0.1): the name written on the letter
--
-- The UI never filters saved data itself: it asks ns.MyRuns() and
-- ns.GetStories() (Stories.lua), which already hold only this
-- character's. ns.IsMine(rec) answers for one record.
-- =========================================================

-- This character's full name ("Maren Ashvale"), or nil while the
-- game can't tell yet
function ns.Me()
    local n = ns.PlayerName and ns.PlayerName() or nil
    if type(n) ~= "string" or n == "" or n == "You" or n == UNKNOWNOBJECT then return nil end
    return n
end

local function Key(name)
    local s = type(name) == "string" and ns.StripRealm(name) or nil
    return s and s:lower() or nil
end

-- =========================================================
-- Name and realm (1.2, B5). A character's own table is kept under
-- "First Last-Realm" (RetoldDB.chars), the realm as the game writes it
-- in a full name: no spaces, no hyphen. A key from before 1.2 is the bare
-- name: data step 43 binds every bare key to the realm of the first login
-- after the upgrade, and ns.CharState binds a bare key it still finds to
-- the character logging in. The realm is never shown: every name on a
-- screen is the bare name (ns.StripRealm).
-- A run and a book from 1.2 keep their recorder's realm (rec.realm), so
-- two characters of one name on two realms are two; an older record has
-- none and goes by the name alone.
-- =========================================================
function ns.NormRealm(r)
    r = ns.SafeStr(r)
    if not r then return nil end
    r = r:gsub("[%s%-]", "")
    return r ~= "" and r or nil
end

-- This character's realm as a key part ("ForeverRP"), or nil while the
-- game can't tell
function ns.MyRealm()
    local fns = { GetNormalizedRealmName or false, GetRealmName or false }
    for i = 1, 2 do
        local fn = fns[i]
        if type(fn) == "function" then
            local ok, v = pcall(fn)
            local r = ok and ns.NormRealm(v) or nil
            if r then return r end
        end
    end
    return nil
end

-- "First Last-Realm" (or the bare name when no realm is known)
function ns.CharKey(name, realm)
    local n = type(name) == "string" and ns.StripRealm(name) or nil
    n = n and n:match("^%s*(.-)%s*$") or nil
    if not n or n == "" then return nil end
    realm = ns.NormRealm(realm)
    return realm and (n .. "-" .. realm) or n
end

function ns.MyCharKey()
    local me = ns.Me()
    return me and ns.CharKey(me, ns.MyRealm()) or nil
end

-- name (lower case) and realm (lower case, or nil) of a name or key
local function Split(name)
    local s = type(name) == "string" and ns.SafeStr(name) or nil
    if not s or s == "" then return nil end
    local n, r = s:match("^([^%-]+)%-(.+)$")
    n = (n or s):match("^%s*(.-)%s*$"):lower()
    if n == "" then return nil end
    r = r and r:gsub("[%s%-]", ""):lower() or nil
    return n, (r ~= "" and r or nil)
end
ns.SplitCharKey = Split

-- A character's name now, after the renames the player confirmed
-- (RetoldDB.renamed[old name, lower case] = { to = "New Name", realm,
-- at, from }: Core/CharRename.lua). Nothing recorded under the old name is
-- rewritten: the old name stays in the runs, books and Full Logs as it
-- was lived, and counts as this character's.
local function Resolve(n, r)
    local map = type(RetoldDB) == "table" and RetoldDB.renamed or nil
    if type(map) ~= "table" or next(map) == nil then return n, r end
    for _ = 1, 5 do
        local e = map[n]
        if type(e) ~= "table" or type(e.to) ~= "string" then break end
        local er = type(e.realm) == "string" and e.realm:lower() or nil
        if r and er and r ~= er then break end
        local tn = Split(e.to)
        if not tn or tn == n then break end
        n, r = tn, r or er
    end
    return n, r
end

-- One character, whatever the case: the names agree (or one is the
-- other's old name) and, where both carry a realm, so do the realms
function ns.SameCharacter(a, b)
    local na, ra = Split(a)
    local nb, rb = Split(b)
    if not na or not nb then return false end
    if na ~= nb then
        na, ra = Resolve(na, ra)
        nb, rb = Resolve(nb, rb)
        if na ~= nb then return false end
    end
    return not (ra and rb and ra ~= rb)
end

-- True for a name that is one of this account's characters (or an old
-- name of one)
function ns.IsMyCharacter(name)
    if type(name) ~= "string" or name == "" then return false end
    if ns.SameCharacter(name, ns.MyCharKey() or ns.Me()) then return true end
    for k, t in pairs(type(RetoldDB) == "table" and type(RetoldDB.chars) == "table" and RetoldDB.chars or {}) do
        if type(t) == "table" and ns.SameCharacter(k, name) then return true end
    end
    return false
end

-- The character a run or book belongs to, or nil when nobody can tell
function ns.OwnerOf(rec)
    if type(rec) ~= "table" then return nil end
    if type(rec.owner) == "string" and rec.owner ~= "" then return rec.owner end
    if rec.shared then return nil end
    return type(rec.char) == "string" and rec.char ~= "" and rec.char or nil
end

-- True when the record belongs to `who` (default: this character). A
-- record nobody can place, or a moment when the game can't name you,
-- counts as yours; the guide's example book is everyone's.
function ns.BelongsTo(rec, who)
    if type(rec) ~= "table" then return false end
    if rec.example then return true end
    who = who or ns.MyCharKey() or ns.Me()
    local owner = ns.OwnerOf(rec)
    if not who or not owner then return true end
    -- (1.2: a record that kept its recorder's realm)
    if type(rec.realm) == "string" and rec.realm ~= "" and not owner:find("-", 1, true) then
        owner = owner .. "-" .. rec.realm
    end
    return ns.SameCharacter(owner, who)
end

function ns.IsMine(rec)
    return ns.BelongsTo(rec, nil)
end

-- This character's saved runs, newest first (the live run is
-- ns.GetActiveAdventure(), always this character's)
function ns.MyRuns()
    local out = {}
    for _, adv in ipairs((RetoldDB and RetoldDB.adventures) or {}) do
        if type(adv) == "table" and ns.IsMine(adv) then out[#out + 1] = adv end
    end
    return out
end

-- =========================================================
-- Each character's first run
-- =========================================================
ns.FIRST_RUN_KEYS = { "setupVersion", "setupOffers", "guideDone", "guideOffers", "hints" }

local spare = {}   -- (while the game can't name you: kept for this session only)

-- This character's own table in RetoldDB.chars. The first character
-- to log in after the upgrade takes the account's old first-run state
-- when step 17 could not tell whose it was (db.firstRunInherit).
-- (1.2) This character's table under any spelling: its own key, else a
-- bare key from before 1.2 (bound to this realm here, the table moves to
-- the new key), else, while the realm is not known yet, its key on any
-- realm. Nil when there is none.
local function FindMine(db, me, key)
    local t = db.chars[key]
    if type(t) == "table" then return t end
    local n, r = Split(key)
    local bare, any
    for k, c in pairs(db.chars) do
        if type(k) == "string" and type(c) == "table" then
            local kn, kr = Split(k)
            if kn == n then
                if not kr then bare = bare or k elseif not r then any = any or k end
            end
        end
    end
    if bare and r then
        t = db.chars[bare]
        db.chars[bare] = nil
        db.chars[key] = t
        if type(db.peopleOf) == "string" and db.peopleOf == bare then db.peopleOf = key end
        if ns.Debug then ns.Debug("info", "character " .. tostring(me) .. ": kept by name and realm now") end
        return t
    end
    return db.chars[bare or any]
end

function ns.CharState()
    local db = RetoldDB
    local me = ns.Me()
    if type(db) ~= "table" or not me then return spare end
    db.chars = type(db.chars) == "table" and db.chars or {}
    local key = ns.MyCharKey() or me
    local t = FindMine(db, me, key)
    if type(t) ~= "table" then
        t = {}
        if type(db.firstRunInherit) == "table" then
            for k, v in pairs(db.firstRunInherit) do t[k] = v end
            db.firstRunInherit = nil
        end
        db.chars[key] = t
    end
    -- (1.4, step 47) a character made after the step has the same empty places
    if type(t.volumes) ~= "table" then t.volumes = {} end
    if type(t.grudges) ~= "table" then t.grudges = {} end
    if type(t.sigGear) ~= "table" then t.sigGear = {} end
    return t
end

function ns.CharGet(key)
    return ns.CharState()[key]
end

function ns.CharSet(key, v)
    ns.CharState()[key] = v
end

-- =========================================================
-- The account's welcome (1.1.0): done once for the whole account, never
-- for each character. Until the player clicks Begin my chronicle on the
-- welcome card (UI_Setup.lua), Retold is dormant: no run starts, nobody
-- is inspected or remembered, no screenshot is taken, no profile is
-- copied, no memory comes back and nothing is sent or taken from other
-- Retold players. Not now and Escape leave it dormant; the card then
-- never comes by itself again (the Retold button or /retold opens it).
--   RetoldDB.setupDone     the setup version that was begun (a number)
--   RetoldDB.setupShown    true once the card came by itself at a login
--   RetoldDB.welcomeDone   true once the example book and its note were
--                          shown after Begin (UI_Guide.lua)
--   RetoldDB.memoryHint    true once the first real campfire or flight
--                          memory carried its one quiet line (UI_Recall.lua)
--   RetoldDB.welcomeTour   the welcome (ns.WELCOME_TOUR) that was shown, a
--                          number. An account that began before 1.1.0 has
--                          none: the welcome comes once by itself at its
--                          next login, as a look around only. Retold stays
--                          on and its settings stay as they were; Not now
--                          and Escape just close it. (A key that starts
--                          empty: no data step.)
-- (A character's old setupVersion is only read by data step 39.)
-- =========================================================
function ns.SetupDone()
    return type(RetoldDB) == "table" and tonumber(RetoldDB.setupDone) or nil
end

function ns.Dormant()
    return not ns.SetupDone()
end

-- Begin my chronicle: the account wakes up
function ns.BeginChronicle(version)
    if type(RetoldDB) ~= "table" then return end
    local was = ns.Dormant()
    RetoldDB.setupDone = tonumber(version) or 1
    if was then
        ns.Debug("info", "chronicle begun (setup v" .. tostring(RetoldDB.setupDone) .. ")")
        ns.Notify("awake")
    end
end

-- The welcome a begun account is owed: 1 = the 1.1.0 welcome
ns.WELCOME_TOUR = 1

-- True when an account that has begun has not yet seen this welcome
function ns.WelcomeTourOwed()
    if type(RetoldDB) ~= "table" or ns.Dormant() then return false end
    return (tonumber(RetoldDB.welcomeTour) or 0) < ns.WELCOME_TOUR
end

-- (false: un-marked, so the next login offers it again; a fight cut it short)
function ns.MarkWelcomeTour(on)
    if type(RetoldDB) == "table" then RetoldDB.welcomeTour = (on ~= false) and ns.WELCOME_TOUR or nil end
end

-- The welcome comes by itself at this login: only for a new account that
-- was never offered it. A begun account that has not seen this welcome yet
-- (ns.WelcomeTourOwed) is told about the new version instead, and starts the
-- new intro only if it clicks "Try the new intro" in the news (UI_News.lua).
function ns.WelcomeOfferDue()
    return ns.Dormant() and not ns.SetupShown()
end

function ns.SetupShown()
    return type(RetoldDB) == "table" and RetoldDB.setupShown == true
end

-- (false: un-marked, so the next login offers it again; a fight cut it short)
function ns.MarkSetupShown(on)
    if type(RetoldDB) == "table" then RetoldDB.setupShown = (on ~= false) or nil end
end

-- True once, for the whole account: the first real campfire or flight
-- memory carries one quiet line about where to adjust them
function ns.TakeMemoryHint()
    if type(RetoldDB) ~= "table" or RetoldDB.memoryHint == true then return false end
    RetoldDB.memoryHint = true
    return true
end

function ns.MarkWelcomeShown()
    if type(RetoldDB) == "table" then RetoldDB.welcomeDone = true end
end

-- A name as written on a signature line: no colours, links or bars, one
-- line, at most 40 letters; nil when nothing is left
function ns.CleanSignature(s)
    s = tostring(s or ""):gsub("||", "|"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|", "")
    s = s:gsub("%c", ""):match("^%s*(.-)%s*$")
    if #s > 40 then s = s:sub(1, 40) end
    return s ~= "" and s or nil
end

-- 1.0.1 (the author 5 Dec): a signature drawn by hand (UI_SignPad.lua), kept
-- as strokes of points on a 1000 x 1000 grid over the pad: "x,y x,y;x,y"
-- (one stroke between semicolons). The caps keep it small enough to send
-- with a book.
ns.SIGN_MAX_STROKES, ns.SIGN_MAX_POINTS = 40, 600
-- (the pad itself takes the hand's every move, up to SIGN_PAD_POINTS;
-- ns.SimplifySign brings that under SIGN_MAX_POINTS for keeping)
ns.SIGN_PAD_POINTS = 6000

-- 1.0.1 (the author 5 Dec: "why my signature looks like that"): the pad took a
-- point only every few pixels and stopped at SIGN_MAX_POINTS, so a name
-- written in one go ran out half way and the rest came out as a few long
-- straight lines. The pad now keeps every move, and what is kept is the
-- same line with the points it does not need left out (Ramer-Douglas-
-- Peucker), as loose as needed to fit, never joining two strokes.
local function Keep(st, a, b, tol, out)
    local ax, ay, bx, by = st[a][1], st[a][2], st[b][1], st[b][2]
    local dx, dy = bx - ax, by - ay
    local len = math.sqrt(dx * dx + dy * dy)
    local far, at = -1, nil
    for i = a + 1, b - 1 do
        local px, py = st[i][1] - ax, st[i][2] - ay
        local d = len > 0 and math.abs(px * dy - py * dx) / len or math.sqrt(px * px + py * py)
        if d > far then far, at = d, i end
    end
    if at and far > tol then
        Keep(st, a, at, tol, out)
        out[#out + 1] = st[at]
        Keep(st, at, b, tol, out)
    end
end
function ns.SimplifySign(strokes, limit)
    limit = limit or ns.SIGN_MAX_POINTS
    local list = {}
    for _, st in ipairs(type(strokes) == "table" and strokes or {}) do
        if type(st) == "table" and #st > 0 and #list < ns.SIGN_MAX_STROKES then list[#list + 1] = st end
    end
    local tol = 1
    while true do
        local res, n = {}, 0
        for _, st in ipairs(list) do
            local out = { st[1] }
            if #st > 1 then
                Keep(st, 1, #st, tol, out)
                out[#out + 1] = st[#st]
            end
            res[#res + 1] = out
            n = n + #out
        end
        if n <= limit or tol > 64 then return res end
        tol = tol * 1.4
    end
end
function ns.EncodeSignStrokes(strokes)
    strokes = ns.SimplifySign(strokes)
    local out, n = {}, 0
    for _, st in ipairs(type(strokes) == "table" and strokes or {}) do
        local pts = {}
        for _, p in ipairs(type(st) == "table" and st or {}) do
            local x, y = tonumber(p[1]), tonumber(p[2])
            if x and y and n < ns.SIGN_MAX_POINTS then
                n = n + 1
                pts[#pts + 1] = math.floor(math.max(0, math.min(1000, x)) + 0.5) .. "," .. math.floor(math.max(0, math.min(1000, y)) + 0.5)
            end
        end
        if #pts > 0 and #out < ns.SIGN_MAX_STROKES then out[#out + 1] = table.concat(pts, " ") end
    end
    return #out > 0 and table.concat(out, ";") or nil
end
-- The strokes of a kept (or received) code, checked; nil when none
function ns.SignStrokes(code)
    if type(code) ~= "string" or code == "" or #code > 8000 then return nil end
    local list, n = {}, 0
    for part in code:gmatch("[^;]+") do
        local st = {}
        for x, y in part:gmatch("(%d+),(%d+)") do
            x, y = tonumber(x), tonumber(y)
            if x <= 1000 and y <= 1000 and n < ns.SIGN_MAX_POINTS then
                n = n + 1
                st[#st + 1] = { x, y }
            end
        end
        if #st > 0 and #list < ns.SIGN_MAX_STROKES then list[#list + 1] = st end
    end
    return #list > 0 and list or nil
end
-- The drawn signature at the end of a book (code), or nil: a friend's as
-- it came with the gift, else its recorder's
function ns.BookSignatureDrawn(st)
    if type(st) ~= "table" or st.example then return nil end
    if type(st.shared) == "table" then return ns.SignStrokes(st.shared.signDrawn) and st.shared.signDrawn or nil end
    local owner = ns.OwnerOf(st)
    local db = RetoldDB
    local t
    if owner and type(db) == "table" and type(db.chars) == "table" then
        for name, c in pairs(db.chars) do
            if type(c) == "table" and ns.SameCharacter(name, owner) then t = c end
        end
    end
    t = t or (not owner and ns.CharState()) or nil
    local code = t and t.signDrawn
    return ns.SignStrokes(code) and code or nil
end

-- 1.0.1 (the author 5 Dec): with no signature written, a character signs with
-- its first name and the first letter of its last ("Isolde S."), or the
-- first name alone
function ns.DefaultSignature(name)
    name = ns.StripRealm and ns.StripRealm(name) or name
    local first, last = tostring(name or ""):match("^%s*(%S+)%s+(%S+)")
    if first then return first .. " " .. last:sub(1, 1):upper() .. "." end
    local only = tostring(name or ""):match("^%s*(%S+)")
    return only
end

-- The written signature at the end of a book: a friend's as it came with
-- the gift, else the first name and last initial of the one who recorded
-- it (1.0.1, the author 5 Dec: no name is typed any more; a hand-drawn one,
-- ns.BookSignatureDrawn, signs in its place)
function ns.BookSignature(st)
    if type(st) ~= "table" or st.example then return nil end
    if type(st.shared) == "table" then
        return st.shared.signature or (st.shared.author and ns.DefaultSignature(st.shared.author)) or nil
    end
    local owner = ns.OwnerOf(st)
    return (owner and ns.DefaultSignature(owner)) or ns.DefaultSignature(ns.Me())
end

-- =========================================================
-- Records nobody could place (no recorder saved, and step 17 found no
-- character near them in time) go to the first character that logs in
-- =========================================================
function ns.ClaimUnowned()
    local me = ns.Me()
    if not me or type(RetoldDB) ~= "table" then return 0 end
    local n = 0
    local function Claim(rec)
        if type(rec) == "table" and not rec.example and not ns.OwnerOf(rec) then
            rec.owner = me
            n = n + 1
        end
    end
    for _, adv in ipairs(type(RetoldDB.adventures) == "table" and RetoldDB.adventures or {}) do Claim(adv) end
    for _, st in ipairs(type(RetoldDB.stories) == "table" and RetoldDB.stories or {}) do Claim(st) end
    if n > 0 then ns.Debug("info", n .. " runs and books with no character now belong to " .. me) end
    return n
end

-- =========================================================
-- 0.8.3 test: companions and the people you met belong to one character
-- (the author: "companions are kept from my other character"). The tables of
-- the character logged in stay where every feature reads them
-- (RetoldDB.players, .met, .metSeen); the other characters' wait in
-- RetoldDB.chars[name].people and change places at login
-- (RetoldDB.peopleOf: whose the loaded ones are).
-- =========================================================
-- (1.0: whom you passed over and your letters, Features/People/NearFriends.lua;
-- 1.1.0: the receipts of times together that made no book, BondReceipts.lua;
-- 1.2: whom you hid from or removed after an import, ImportCore.lua)
ns.CHAR_PEOPLE = { "players", "met", "metSeen", "metPassed", "metLetters", "bondReceipts", "importDismissed" }

local function CharTable(db, name)
    db.chars = type(db.chars) == "table" and db.chars or {}
    if type(db.chars[name]) == "table" then return db.chars[name] end
    for k, t in pairs(db.chars) do
        if type(t) == "table" and ns.SameCharacter(k, name) then return t end
    end
    local t = {}
    db.chars[name] = t
    return t
end

function ns.UsePeopleOf(me, db)
    db = db or RetoldDB
    me = me or ns.MyCharKey() or ns.Me()
    if type(db) ~= "table" or not me then return false end
    if db.peopleOf and ns.SameCharacter(db.peopleOf, me) then return false end
    local loaded = {}
    for _, key in ipairs(ns.CHAR_PEOPLE) do loaded[key] = type(db[key]) == "table" and db[key] or {} end
    -- (whatever spelling of this character's name holds them)
    local kept
    for k, t in pairs(type(db.chars) == "table" and db.chars or {}) do
        if type(t) == "table" and type(t.people) == "table" and ns.SameCharacter(k, me) then
            kept = kept or t.people
            t.people = nil
        end
    end
    kept = kept or {}
    if db.peopleOf then
        -- the other character's go back to their place
        CharTable(db, db.peopleOf).people = loaded
    else
        -- (nobody's yet: a file the step could not place, or a new one)
        for _, key in ipairs(ns.CHAR_PEOPLE) do
            kept[key] = type(kept[key]) == "table" and kept[key] or {}
            for k, v in pairs(loaded[key]) do
                if kept[key][k] == nil then kept[key][k] = v end
            end
        end
    end
    local n = 0
    for _, key in ipairs(ns.CHAR_PEOPLE) do
        db[key] = type(kept[key]) == "table" and kept[key] or {}
    end
    for _ in pairs(db.players) do n = n + 1 end
    db.peopleOf = me
    ns.Debug("info", string.format("character %s: %d companions are theirs", me, n))
    return true
end

-- Step 22: whose is each companion and each person met. The characters a
-- met record names (its "chars", first names), else those who recorded a
-- run with them, else the character with the most runs. Someone two of
-- your characters met is kept by both.
local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

function ns.SplitPeople(db)
    local chars = ns.AccountCharacters(db)
    if #chars == 0 then return end
    local runsOf, main = {}, nil
    for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
        local who = type(adv) == "table" and ns.OwnerOf(adv)
        if who then runsOf[who] = (runsOf[who] or 0) + 1 end
    end
    for _, c in ipairs(chars) do
        if not main or (runsOf[c] or 0) > (runsOf[main] or 0) then main = c end
    end
    local function First(name) return (ns.StripRealm(name) or name):match("^(%S+)") end
    local function Short(name) return type(name) == "string" and (ns.StripRealm(name) or name):lower() or nil end
    -- who recorded a run with whom
    local metIn = {}
    for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
        local who = type(adv) == "table" and ns.OwnerOf(adv)
        if who and type(adv.participants) == "table" then
            for _, p in ipairs(adv.participants) do
                local k = Short(type(p) == "table" and p.name or p)
                if k then
                    metIn[k] = metIn[k] or {}
                    metIn[k][who] = true
                end
            end
        end
    end
    local met = type(db.met) == "table" and db.met or {}
    -- data already in the new shape: the people on top belong to the
    -- character they were taken out for (db.peopleOf), never guessed
    local holder = type(db.peopleOf) == "string" and db.peopleOf ~= "" and db.peopleOf or nil
    local function Owners(name)
        if holder then return { holder } end
        local out, seen = {}, {}
        local function Add(c) if c and not seen[c] then seen[c] = true out[#out + 1] = c end end
        local rec = ns.UnpackMet and type(met[name]) == "string" and ns.UnpackMet(met[name]) or nil
        for _, f in ipairs(rec and rec.chars or {}) do
            for _, c in ipairs(chars) do
                if First(c):lower() == tostring(f):lower() then Add(c) end
            end
        end
        if #out == 0 then
            for c in pairs(metIn[Short(name)] or {}) do
                for _, known in ipairs(chars) do if ns.SameCharacter(known, c) then Add(known) end end
            end
        end
        if #out == 0 then Add(main) end
        return out
    end
    local placed = 0
    for _, key in ipairs(ns.CHAR_PEOPLE) do
        for name, v in pairs(type(db[key]) == "table" and db[key] or {}) do
            local look = (key == "players" and type(v) == "table" and v.name) or name
            for i, c in ipairs(Owners(type(look) == "string" and look or name)) do
                local t = CharTable(db, c)
                t.people = type(t.people) == "table" and t.people or {}
                t.people[key] = type(t.people[key]) == "table" and t.people[key] or {}
                t.people[key][name] = i == 1 and v or Copy(v)
            end
            placed = placed + 1
        end
        db[key] = {}
    end
    db.peopleOf = nil
    if ns.Debug then ns.Debug("info", "saved data: " .. placed .. " companions and people placed with their characters") end
end

-- =========================================================
-- A remade character (1.4.0). Everything here is kept by name, so a
-- character deleted and made again with the same name would walk into
-- the old one's volumes, recordings, companions and seasons and add to
-- them. At login, before anything reads or writes this character's
-- places: when the table kept under this name carries another GUID, and
-- the class differs or the level is lower than the old one reached, it
-- was another character. Its table moves to a name no player can have
-- ("Name~1-Realm"), its runs and books get that owner, its loaded people
-- go with it, its seasons close and a rename that led to it points
-- there. Nothing is deleted or reworded: the old name stays in every
-- book as it was lived, and Options > "I renamed this character..." can
-- still take it all back by hand. A GUID that changed alone (same class,
-- same or higher level) is not taken as a new character.
-- =========================================================
local function RetiredKey(db, key)
    local n, realm = key:match("^([^%-]+)%-(.+)$")
    n = n or key
    for i = 1, 99 do
        local k = n .. "~" .. i .. (realm and ("-" .. realm) or "")
        if db.chars[k] == nil then return k end
    end
    return n .. "~" .. tostring(time and time() or 0) .. (realm and ("-" .. realm) or "")
end

local function OwnedBy(rec, key)
    if type(rec) ~= "table" or rec.example then return false end
    local owner = ns.OwnerOf(rec)
    if not owner then return false end
    if type(rec.realm) == "string" and rec.realm ~= "" and not owner:find("-", 1, true) then owner = owner .. "-" .. rec.realm end
    return ns.SameCharacter(owner, key)
end

function ns.RetireRemadeCharacter(me)
    local db = RetoldDB
    me = me or (ns.WhoAmI and ns.WhoAmI()) or {}
    if type(db) ~= "table" or type(db.chars) ~= "table" or not me.key or not me.guid then return nil end
    local old = FindMine(db, me.name or me.key, me.key)
    if type(old) ~= "table" or type(old.guid) ~= "string" or old.guid == "" or old.guid == me.guid then return nil end
    -- (a name renamed away or back is the rename's own question: CharRename.lua)
    local myName = Split(me.key)
    for from, e in pairs(type(db.renamed) == "table" and db.renamed or {}) do
        if from == myName then return nil end
        if type(e) == "table" and e.guid == me.guid then return nil end
    end
    local oldLevel, newLevel = tonumber(old.level), tonumber(me.level)
    local otherClass = old.class and me.class and old.class ~= me.class
    local lower = oldLevel and newLevel and newLevel < oldLevel
    if not (otherClass or lower) then
        if ns.SelfCheckNote then ns.SelfCheckNote("character guid changed", "same class and level, kept as the same character") end
        return nil
    end
    local key
    for k, t in pairs(db.chars) do if t == old then key = k end end
    if not key then return nil end
    local gone = RetiredKey(db, key)
    db.chars[gone] = old
    db.chars[key] = nil
    old.retiredAt = time and time() or 0
    local moved = { runs = 0, books = 0 }
    for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
        if OwnedBy(adv, key) then adv.owner = gone moved.runs = moved.runs + 1 end
    end
    for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
        if OwnedBy(st, key) then st.owner = gone moved.books = moved.books + 1 end
    end
    if OwnedBy(db.activeRun, key) then db.activeRun.owner = gone end
    for _, se in pairs(type(db.seasons) == "table" and db.seasons or {}) do
        if type(se) == "table" and ns.SameCharacter(se.char, key) then se.closed = true end
    end
    if type(db.peopleOf) == "string" and ns.SameCharacter(db.peopleOf, key) then db.peopleOf = gone end
    local goneName = gone:match("^([^%-]+)") or gone
    for _, e in pairs(type(db.renamed) == "table" and db.renamed or {}) do
        if type(e) == "table" and type(e.to) == "string" and ns.SameCharacter(e.to, key) then e.to = goneName end
    end
    if ns.Debug then
        ns.Debug("info", string.format("character %s is new (another GUID): the old one's %d runs and %d books are kept apart",
            tostring(me.name), moved.runs, moved.books))
    end
    if ns.SelfCheckNote then ns.SelfCheckNote("remade character", string.format("kept apart: %d runs, %d books", moved.runs, moved.books)) end
    return gone, moved
end

ns.On("PLAYER_LOGIN", function()
    ns.EnsureDB()
    -- (1.4.0: a character made again under an old name starts clean)
    if not (ns.SavedDataHeld and ns.SavedDataHeld()) then pcall(ns.RetireRemadeCharacter) end
    -- (1.2: a name given back to a living character ends its rename first)
    if ns.RenameLoginCheck then pcall(ns.RenameLoginCheck) end
    ns.CharState()
    ns.UsePeopleOf()
    ns.ClaimUnowned()
    -- (the session report says whose Library this login shows)
    local all = type(RetoldDB.adventures) == "table" and #RetoldDB.adventures or 0
    ns.Debug("info", string.format("character %s: %d of %d runs and %d books are theirs",
        tostring(ns.Me() or "?"), #ns.MyRuns(), all, ns.GetStories and #ns.GetStories() or 0))
end)

-- =========================================================
-- Step 17's guess: whose is a record that never saved its recorder
-- (runs from before 0.6.3, a book with no run, a friend's book): the
-- character whose own record is nearest to it in time
-- =========================================================
local function When(rec)
    return tonumber(rec.startTime) or tonumber(rec.importedAt)
        or (type(rec.shared) == "table" and tonumber(rec.shared.at)) or tonumber(rec.lastSeen)
end

function ns.GuessOwners(db)
    local known = {}
    local function Known(rec)
        local owner, t = ns.OwnerOf(rec), When(rec)
        if owner and t then known[#known + 1] = { owner = owner, t = t } end
    end
    local runs = type(db.adventures) == "table" and db.adventures or {}
    local stories = type(db.stories) == "table" and db.stories or {}
    for _, adv in ipairs(runs) do if type(adv) == "table" then Known(adv) end end
    for _, st in ipairs(stories) do if type(st) == "table" then Known(st) end end
    local byId = {}
    for _, adv in ipairs(runs) do if type(adv) == "table" and adv.id then byId[adv.id] = adv end end
    local function Nearest(t)
        local best, gap
        for _, k in ipairs(known) do
            local g = math.abs(k.t - t)
            if not gap or g < gap then best, gap = k.owner, g end
        end
        return best
    end
    local function Place(rec)
        if type(rec) ~= "table" or rec.example or ns.OwnerOf(rec) then return end
        local run = rec.runId and byId[rec.runId]
        local owner = run and not rec.shared and ns.OwnerOf(run) or nil
        local t = When(rec)
        owner = owner or (t and Nearest(t)) or nil
        if owner then rec.owner = owner end
    end
    for _, adv in ipairs(runs) do Place(adv) end
    for _, st in ipairs(stories) do Place(st) end
end

-- The account's characters: everyone who recorded a run or wrote a book
function ns.AccountCharacters(db)
    local set, list = {}, {}
    local function Add(name)
        local k = Key(name)
        if k and not set[k] then set[k] = name; list[#list + 1] = name end
    end
    for _, adv in ipairs(type(db.adventures) == "table" and db.adventures or {}) do
        if type(adv) == "table" then Add(adv.char) end
    end
    for _, st in ipairs(type(db.stories) == "table" and db.stories or {}) do
        if type(st) == "table" and not st.shared then Add(st.char) end
    end
    if type(db.activeRun) == "table" then Add(db.activeRun.char) end
    return list, set
end
