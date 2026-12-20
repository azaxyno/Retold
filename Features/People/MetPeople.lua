local ADDON_NAME, ns = ...

-- =========================================================
-- People you met (0.8.0): the people you really met, kept lightly on your
-- PC for a while (Options > Who to remember, 30 days by default) even if
-- they are not companions. Only who, when, where and how often: never a
-- word of chat, never what was traded.
--
-- What counts (each one a switch in Options, MetEvents.lua sees them):
--   party  a group you stayed in together for a while (10 minutes)
--   run    a dungeon or raid together (always counts, with its name)
--   talk   a real conversation: lines both ways (3 each) within 10 minutes
--   trade  a big trade (100 gold, or an epic item), gift: one side gives
--   duel   a duel together; craft: crafting for each other (off)
--
-- One packed line per person (RetoldDB.met[name] = "a^b^c..."), so
-- hundreds of people stay a few kilobytes. A companion's record never
-- expires: it is their shared history ("Met on Tavish at level 12 in
-- Durotar. Ran Wailing Caverns together twice.").
-- =========================================================

local SEP = "^"
-- (1.0, data step 25: four facts at the end for near-friends: bosses
-- killed together, whole dungeons together from start to end, the
-- evenings you met and the last of them as yyyymmdd)
local FIELDS = { "first", "last", "firstZone", "lastZone", "myLevel", "chars", "classFile", "race", "level",
    "guild", "groups", "runs", "dungeons", "talks", "trades", "gifts", "duels", "crafts", "role",
    "bosses", "whole", "evenings", "lastDay" }
local NUMBER = { first = true, last = true, myLevel = true, level = true, groups = true, runs = true,
    talks = true, trades = true, gifts = true, duels = true, crafts = true,
    bosses = true, whole = true, evenings = true, lastDay = true }
local LIST_MAX = { chars = 4, dungeons = 4 }
ns.MET_MAX = 600       -- people kept at most (the oldest go first); companions do not count
local DAY = 86400

-- The switch for each way of meeting
ns.MET_KINDS = {
    party = "metParty", run = "metDungeon", talk = "metTalk", trade = "metTrade",
    gift = "metGift", duel = "metDuel", craft = "metCraft",
}
-- The counter each way of meeting adds to
local COUNTER = { party = "groups", run = "runs", talk = "talks", trade = "trades", gift = "gifts", duel = "duels", craft = "crafts" }

local function Trim(s) return ((s or ""):match("^%s*(.-)%s*$")) end
local function Now() return time and time() or 0 end
-- the evening a moment belongs to (yyyymmdd; a night after midnight is
-- still the evening before)
function ns.MetEvening(t)
    t = tonumber(t) or Now()
    return tonumber(date and date("%Y%m%d", t - 6 * 3600) or 0) or 0
end
local function Clean(v) return (tostring(v or ""):gsub("[%^\r\n|]", "")) end

-- ---------------------------------------------------------
-- Packing
-- ---------------------------------------------------------
function ns.PackMet(rec)
    local out = {}
    for i, f in ipairs(FIELDS) do
        local v = rec[f]
        if type(v) == "table" then
            local items = {}
            for _, x in ipairs(v) do items[#items + 1] = (Clean(x):gsub(",", "")) end
            v = table.concat(items, ",")
        elseif NUMBER[f] then
            v = (tonumber(v) and tonumber(v) ~= 0) and tostring(math.floor(tonumber(v))) or ""
        end
        out[i] = Clean(v)
    end
    -- trailing empty fields cost nothing
    local n = #out
    while n > 1 and out[n] == "" do out[n] = nil; n = n - 1 end
    return table.concat(out, SEP)
end

function ns.UnpackMet(line)
    if type(line) ~= "string" then return nil end
    local rec, i = {}, 1
    for piece in (line .. SEP):gmatch("(.-)%" .. SEP) do
        local f = FIELDS[i]
        if not f then break end
        if LIST_MAX[f] then
            local list = {}
            for x in piece:gmatch("[^,]+") do list[#list + 1] = x end
            rec[f] = list
        elseif NUMBER[f] then
            rec[f] = tonumber(piece) or 0
        else
            rec[f] = piece
        end
        i = i + 1
    end
    for _, f in ipairs(FIELDS) do
        if rec[f] == nil then rec[f] = LIST_MAX[f] and {} or (NUMBER[f] and 0 or "") end
    end
    return rec
end

local function Store()
    RetoldDB.met = type(RetoldDB.met) == "table" and RetoldDB.met or {}
    return RetoldDB.met
end

-- The key someone is kept under: the companion's own key when they are one,
-- else the same name in any case, else a lone first name nobody else has
function ns.MetKey(name)
    if type(name) ~= "string" or name == "" then return nil end
    name = ns.StripHonorRank(Trim(name))
    local comp = ns.CompanionByName(name)
    local met = Store()
    if comp then return comp end
    if met[name] then return name end
    local low = name:lower()
    for k in pairs(met) do if k:lower() == low then return k end end
    local first, last = ns.SplitFullName(name)
    first = first:lower()
    local hit, count = nil, 0
    for k in pairs(met) do
        local kf, kl = ns.SplitFullName(k)
        if kf:lower() == first and (kl == "" or last == "") then hit, count = k, count + 1 end
    end
    if count == 1 then return hit end
    return nil
end

function ns.MetRecord(name)
    local key = ns.MetKey(name)
    local line = key and Store()[key]
    return line and ns.UnpackMet(line) or nil, key
end

local function AddToList(list, item, max)
    item = Clean(item):gsub(",", "")
    if item == "" then return end
    for _, x in ipairs(list) do if x:lower() == item:lower() then return end end
    table.insert(list, item)
    while #list > max do table.remove(list, 1) end
end

local function IsSelf(name)
    local me, meShort = ns.PlayerName(), ns.StripRealm(UnitName("player"))
    name = name:lower()
    return (me and me:lower() == name) or (meShort and meShort:lower() == name) or false
end

-- Remembers that you met someone. how: party, run, talk, trade, gift,
-- duel or craft. info (optional): unit (fills class, race, level, guild),
-- dungeon, role. Returns the key, or nil when nothing was kept.
function ns.RememberMet(name, how, info)
    if not ns.Get("metRemember") or ns.Dormant() then return nil end
    local switch = ns.MET_KINDS[how]
    if not switch or not ns.Get(switch) then return nil end
    if type(name) ~= "string" then return nil end
    name = ns.StripHonorRank(Trim(ns.StripRealm(name) or ""))
    if name == "" or name == "Unknown" or name == UNKNOWNOBJECT or IsSelf(name) then return nil end
    info = info or {}
    local canonical = ns.ResolveCanonicalPlayerName(name) or name
    local met = Store()
    local key = ns.MetKey(canonical)
    -- a full name found later takes over the first-name-only record
    if key and key ~= canonical and not ns.CompanionByName(canonical) then
        local _, kl = ns.SplitFullName(key)
        local _, cl = ns.SplitFullName(canonical)
        if kl == "" and cl ~= "" then
            met[canonical], met[key] = met[key], nil
            key = canonical
        end
    end
    key = key or canonical
    local now = Now()
    local rec = met[key] and ns.UnpackMet(met[key])
    if not rec then
        rec = ns.UnpackMet("")
        rec.first = now
        rec.firstZone = ns.GetCurrentWhere()
        rec.myLevel = ns.SafeNum(UnitLevel("player")) or 0
    end
    rec.last = now
    rec.lastZone = ns.GetCurrentWhere()
    AddToList(rec.chars, (ns.SplitFullName(ns.PlayerName())), LIST_MAX.chars)
    local u = info.unit
    if u and UnitExists(u) and ns.SafeBool(UnitIsPlayer(u)) then
        local _, cf = UnitClass(u)
        cf = ns.SafeStr(cf)
        if cf and cf ~= "" then rec.classFile = cf end
        local r = ns.SafeStr(UnitRace(u))
        if r and r ~= "" then rec.race = r end
        local lvl = ns.SafeNum(UnitLevel(u))
        if lvl and lvl > 0 then rec.level = lvl end
        local g = ns.SafeStr(GetGuildInfo(u))
        if g and g ~= "" then rec.guild = g end
    end
    if info.role and info.role ~= "" then rec.role = info.role end
    if info.dungeon and info.dungeon ~= "" then AddToList(rec.dungeons, info.dungeon, LIST_MAX.dungeons) end
    local c = COUNTER[how]
    rec[c] = (rec[c] or 0) + 1
    -- (1.0: a meeting on another evening)
    local evening = ns.MetEvening(now)
    if rec.lastDay ~= evening then rec.evenings, rec.lastDay = (rec.evenings or 0) + 1, evening end
    met[key] = ns.PackMet(rec)
    ns.Notify("metChanged", key)
    return key
end

-- 1.0: a fact about time together, added to someone already met (never
-- a meeting by itself): "bosses" (a boss killed together) or "whole" (a
-- whole dungeon together). Returns the key, or nil.
function ns.AddMetFact(name, field)
    if not ns.Get("metRemember") or ns.Dormant() or (field ~= "bosses" and field ~= "whole") then return nil end
    if type(name) ~= "string" or name == "" then return nil end
    local key = ns.MetKey(ns.StripHonorRank(Trim(ns.StripRealm(name) or "")))
    local met = Store()
    local rec = key and met[key] and ns.UnpackMet(met[key])
    if not rec then return nil end
    rec[field] = (rec[field] or 0) + 1
    met[key] = ns.PackMet(rec)
    ns.Notify("metChanged", key)
    return key
end

-- Data step 25: the evenings each person was met on, from the first and
-- the last meeting (1 or 2), in every character's list
function ns.SeedMetEvenings(db)
    local function Fix(met)
        if type(met) ~= "table" then return end
        for key, line in pairs(met) do
            local rec = type(line) == "string" and ns.UnpackMet(line)
            if rec and (rec.evenings or 0) == 0 and (rec.first or 0) > 0 then
                local a, b = ns.MetEvening(rec.first), ns.MetEvening(rec.last > 0 and rec.last or rec.first)
                rec.evenings, rec.lastDay = (a ~= b) and 2 or 1, b
                met[key] = ns.PackMet(rec)
            end
        end
    end
    Fix(db.met)
    for _, t in pairs(type(db.chars) == "table" and db.chars or {}) do
        if type(t) == "table" and type(t.people) == "table" then Fix(t.people.met) end
    end
end

-- Moves a record when a companion is renamed
function ns.RenameMet(oldKey, newKey)
    local met = Store()
    if oldKey and newKey and oldKey ~= newKey and met[oldKey] then
        met[newKey], met[oldKey] = met[oldKey], nil
    end
end

-- Forgets people not seen for longer than the setting, and the oldest past
-- the cap. Companions are never forgotten. Returns how many went.
function ns.ForgetOldMet()
    local met, now = Store(), Now()
    local limit = (ns.Get("metDays") or 30) * DAY
    local keep, gone = {}, 0
    for key, line in pairs(met) do
        local rec = ns.UnpackMet(line)
        local isComp = RetoldDB.players[key] ~= nil
        if not rec or (not isComp and now - (rec.last or 0) > limit) then
            met[key] = nil
            gone = gone + 1
        elseif not isComp then
            keep[#keep + 1] = { key = key, last = rec.last or 0 }
        end
    end
    if #keep > ns.MET_MAX then
        table.sort(keep, function(a, b) return a.last < b.last end)
        for i = 1, #keep - ns.MET_MAX do met[keep[i].key] = nil; gone = gone + 1 end
    end
    if gone > 0 then ns.Notify("metChanged", nil) end
    return gone
end

-- Options > Who to remember > Forget: everyone you have not added
function ns.ForgetMetPeople()
    local met, gone = Store(), 0
    for key in pairs(met) do
        if not RetoldDB.players[key] then met[key] = nil; gone = gone + 1 end
    end
    if ns.ForgetBondReceipts then ns.ForgetBondReceipts() end
    ns.Notify("metForgotten")   -- 1.4: strangers in the volumes go too
    ns.Notify("metChanged", nil)
    return gone
end

-- Forget one person met on the road (never a companion): their record
-- goes, and so does everything else that kept them (1.4: the volumes
-- listen for "personForgotten"). Returns true when someone was removed.
function ns.ForgetPerson(name)
    local key = ns.MetKey and ns.MetKey(name)
    if not key or RetoldDB.players[key] then return false end
    local met = Store()
    if met[key] == nil then return false end
    met[key] = nil
    ns.Notify("personForgotten", key)
    ns.Notify("metChanged", key)
    return true
end

-- How many people are remembered (companions left out)
function ns.MetCount()
    local n = 0
    for key in pairs(Store()) do if not RetoldDB.players[key] then n = n + 1 end end
    return n
end

-- The people remembered, newest first: { key, rec }
function ns.MetList()
    local out = {}
    for key, line in pairs(Store()) do
        local rec = ns.UnpackMet(line)
        if rec then out[#out + 1] = { key = key, rec = rec } end
    end
    table.sort(out, function(a, b)
        if a.rec.last ~= b.rec.last then return a.rec.last > b.rec.last end
        return a.key < b.key
    end)
    return out
end

-- ---------------------------------------------------------
-- In words (plain ASCII, no colors)
-- ---------------------------------------------------------
local function Times(n)
    if n == 1 then return "once" end
    if n == 2 then return "twice" end
    return n .. " times"
end
ns.TimesWord = Times

-- "today", "yesterday", "3 days ago", "2 months ago"
function ns.AgoText(stamp)
    stamp = tonumber(stamp)
    if not stamp or stamp <= 0 then return nil end
    local days = math.floor((Now() - stamp) / DAY)
    if days <= 0 then
        local hours = math.floor((Now() - stamp) / 3600)
        if hours >= 2 then return hours .. " hours ago" end
        return "today"
    end
    if days == 1 then return "yesterday" end
    if days < 60 then return days .. " days ago" end
    return math.floor(days / 30) .. " months ago"
end

-- (1.0: their class, never a role word such as "tank" or "damage dealer")
local function ClassWord(cf)
    local token = ns.ClassToken and ns.ClassToken(cf)
    if not token then return nil end
    local loc = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]
    return (type(loc) == "string" and loc ~= "" and loc or token:sub(1, 1) .. token:sub(2):lower()):lower()
end

-- Automatic tags for someone remembered: dungeon, guild, their class
function ns.MetTags(rec)
    local tags = {}
    if not rec then return tags end
    if (rec.runs or 0) > 0 then tags[#tags + 1] = "dungeon" end
    local myGuild = ns.SafeStr(GetGuildInfo("player"))
    if myGuild and myGuild ~= "" and rec.guild == myGuild then tags[#tags + 1] = "guild" end
    local cw = ClassWord(rec.classFile)
    if cw then tags[#tags + 1] = cw end
    return tags
end

local function JoinAnd(list)
    if #list <= 1 then return list[1] or "" end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- The short history in sentences, or "" when you never really met
function ns.MetHistoryText(name)
    local rec = ns.MetRecord(name)
    if not rec or (rec.first or 0) == 0 then return "" end
    local first = "Met"
    if #rec.chars > 0 then first = first .. " on " .. JoinAnd(rec.chars) end
    if (rec.myLevel or 0) > 0 then first = first .. " at level " .. rec.myLevel end
    if rec.firstZone ~= "" then first = first .. " in " .. rec.firstZone end
    local ago = ns.AgoText(rec.first)
    if ago then first = first .. " (" .. ago .. ")" end
    local s = { first .. "." }
    if (rec.runs or 0) > 0 then
        local where = #rec.dungeons > 0 and JoinAnd(rec.dungeons) or "dungeons"
        local line = "Ran " .. where .. " together"
        if rec.runs > 1 then line = line .. " (" .. Times(rec.runs) .. ")" end
        s[#s + 1] = line .. "."
    end
    if (rec.groups or 0) > 0 then s[#s + 1] = "Grouped " .. Times(rec.groups) .. "." end
    if (rec.talks or 0) > 0 then s[#s + 1] = "Talked at length " .. Times(rec.talks) .. "." end
    if (rec.trades or 0) > 0 then s[#s + 1] = "Made a big trade " .. Times(rec.trades) .. "." end
    if (rec.gifts or 0) > 0 then s[#s + 1] = "Gifts changed hands " .. Times(rec.gifts) .. "." end
    if (rec.crafts or 0) > 0 then s[#s + 1] = "Crafted for each other " .. Times(rec.crafts) .. "." end
    if (rec.duels or 0) > 0 then s[#s + 1] = "Dueled " .. Times(rec.duels) .. "." end
    return table.concat(s, " ")
end

-- "last seen 3 days ago in the Barrens", or nil
function ns.MetLastSeenText(name)
    local rec = ns.MetRecord(name)
    if not rec or (rec.last or 0) == 0 then return nil end
    local s = "last seen " .. (ns.AgoText(rec.last) or "a while ago")
    if rec.lastZone ~= "" then s = s .. " in " .. rec.lastZone end
    return s
end

-- ---------------------------------------------------------
-- 1.0.1 (the author 5 Dec): a person named in a tale, from the Companions book.
-- A companion: a few lines from their page (their look from the RP
-- profile, who they are to you, where you first met, the books you
-- share); someone you met: only what was kept of the meeting. Plain
-- words, no numbers of levels. Returns { kind, key, lines } or nil.
-- ---------------------------------------------------------
local function Article(word)
    return (word:match("^[AEIOUaeiou]") and "An " or "A ") .. word
end
local function Looks(race, classWord)
    local bits = {}
    if race and race ~= "" then bits[#bits + 1] = race:lower() end
    if classWord and classWord ~= "" then bits[#bits + 1] = classWord end
    if #bits == 0 then return nil end
    return Article(table.concat(bits, " ")) .. "."
end
function ns.PersonGlance(name)
    if type(name) ~= "string" or name == "" then return nil end
    local key = ns.CompanionByName and ns.CompanionByName(name)
    local e = key and RetoldDB.players and RetoldDB.players[key]
    if type(e) == "table" then
        local lines = {}
        local rp = ns.RpLine and ns.RpLine(key, 110)
        lines[#lines + 1] = rp or Looks(e.race, ClassWord(e.classFile or e.class))
        if (e.epithet or "") ~= "" then lines[#lines + 1] = e.epithet
        elseif (e.relationship or "") ~= "" then lines[#lines + 1] = "To you: " .. e.relationship .. "." end
        if (e.firstMetPlace or "") ~= "" then lines[#lines + 1] = "First met in " .. e.firstMetPlace .. "." end
        local books = 0
        for _, r in ipairs(ns.CompanionSharedAdventures and ns.CompanionSharedAdventures(key) or {}) do
            if r.storyId then books = books + 1 end
        end
        if books > 1 then lines[#lines + 1] = "In " .. (books < 10 and ({ "one", "two", "three", "four", "five", "six", "seven", "eight", "nine" })[books] or "many") .. " of your books." end
        return { kind = "companion", key = key, lines = lines }
    end
    local rec = ns.MetRecord(name)
    if rec and (rec.first or 0) > 0 then
        local lines = {}
        lines[#lines + 1] = Looks(rec.race, ClassWord(rec.classFile))
        if rec.firstZone ~= "" then lines[#lines + 1] = "First met in " .. rec.firstZone .. "." end
        if #rec.dungeons > 0 then lines[#lines + 1] = "Went into " .. JoinAnd(rec.dungeons) .. " with you." end
        if (rec.talks or 0) > 0 then lines[#lines + 1] = "You talked at length." end
        return { kind = "met", lines = lines }
    end
    return nil
end
