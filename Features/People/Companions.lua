local ADDON_NAME, ns = ...

-- =========================================================
-- Companions (0.5.0): the people (and NPCs and companion pets) you RP with.
-- On Forever only "First Last" together is unique, so every lookup matches
-- the full name. A first name alone counts only when exactly one companion
-- has it, and a saved entry is never renamed behind your back.
--
-- An entry (RetoldDB.players[name]):
--   cid, kind ("player", "npc", "pet"), note ("Who they are"), history
--   ("Our history"), relationship, tone, level, race, class, classFile,
--   guild, chatHistory (last 5), lastSeen, firstMet, firstMetPlace,
--   0.8.0: epithet (one short line
--   under the name) and tags (Friend, Guild, Rival, Kin; the saved key stays "family"); raceId and
--   sex once they were seen (their portrait); 1.0: pinned (true keeps
--   them at the top of the wall). The history of how you met
--   lives in MetPeople.lua under the same key.
-- =========================================================

-- Chat that may become a companion's "Latest Chat": scene chat only.
-- Trade, General, LFG, guild and OOC never do.
local CONVO_CHANNELS = { Say = true, Yell = true, Emote = true, Whisper = true, Party = true, Raid = true, Instance = true }

local function Trim(s) return ((s or ""):match("^%s*(.-)%s*$")) end
local function Low(s) return Trim(s):lower() end

local function FirstName(name)
    return (ns.SplitFullName(name or ""))
end

local function HasLast(name)
    local _, last = ns.SplitFullName(name or "")
    return last ~= ""
end

local function NewCid()
    return tostring(time and time() or 0) .. "_" .. tostring(math.random(1000, 9999))
end

-- Every unit worth looking at for a name: target, mouseover, focus, the
-- party and (in a raid) raid1-40
function ns.ForEachKnownUnit(fn)
    for _, u in ipairs({ "target", "mouseover", "focus", "party1", "party2", "party3", "party4" }) do
        if UnitExists(u) and fn(u) then return u end
    end
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do
            local u = "raid" .. i
            if UnitExists(u) and fn(u) then return u end
        end
    end
    return nil
end

-- Companion key for a name, or nil. Full names match exactly (any case).
-- A first name alone matches only one companion who has it; a full name
-- also finds an old first-name-only entry when that entry is the only one.
function ns.CompanionByName(name)
    local players = RetoldDB and RetoldDB.players
    if type(name) ~= "string" or name == "" or not players then return nil end
    name = ns.StripHonorRank(Trim(name))
    if players[name] then return name end
    local low = name:lower()
    for k in pairs(players) do
        if k:lower() == low then return k end
    end
    local first = FirstName(name):lower()
    if first == "" then return nil end
    local hits, firstOnly = {}, nil
    for k in pairs(players) do
        if FirstName(k):lower() == first then
            table.insert(hits, k)
            if not HasLast(k) then firstOnly = k end
        end
    end
    if #hits ~= 1 then return nil end
    if not HasLast(name) then return hits[1] end
    -- "Bob Stone" finds a saved "Bob" (no last name) only if nobody else is Bob
    return firstOnly
end

-- Old name kept for the rest of the addon; the upgrade flag is ignored:
-- entries are never renamed automatically any more.
function ns.FindPlayerKey(name)
    return ns.CompanionByName(name)
end

-- The full name for a chat author. Chat often gives only a first name, so a
-- visible unit with that first name is used when exactly one has it, then
-- the running adventure's one member with that first name, then a companion
-- with that first name. Otherwise the name is kept as it is.
function ns.ResolveCanonicalPlayerName(rawName)
    if type(rawName) ~= "string" or rawName == "" then return nil end
    local name = ns.StripHonorRank(Trim(rawName))
    if HasLast(name) then
        return ns.CompanionByName(name) or name
    end
    local low = name:lower()
    local found, count = nil, 0
    local seen = {}
    ns.ForEachKnownUnit(function(u)
        if ns.SafeBool(UnitIsPlayer(u)) then
            local short = ns.StripRealm(UnitName(u))
            if short and short:lower() == low then
                local full = ns.GetUnitFullName(u) or short
                if not seen[full:lower()] then
                    seen[full:lower()] = true
                    found, count = full, count + 1
                end
            end
        end
        return false
    end)
    if count == 1 then return ns.CompanionByName(found) or found end
    if count > 1 then return name end
    -- 1.1.0: nobody in sight has it (inside a dungeon the game often gives
    -- a first name alone): the running adventure's roster comes first, as
    -- it holds who is really here, then a companion with that first name.
    -- Your own first name is left alone (quest texts and your milestones
    -- speak of you by it).
    local me = ns.StripRealm(ns.SafeStr(UnitName("player")))
    local member = ns.RunMemberName and not (me and me:lower() == low) and ns.RunMemberName(name)
    if member and member ~= name then return ns.CompanionByName(member) or member end
    return ns.CompanionByName(name) or name
end

-- A visible unit for a companion (or any name)
function ns.FindVisibleUnitForPlayer(name)
    if type(name) ~= "string" or name == "" then return nil end
    local low = name:lower()
    local entry = RetoldDB and RetoldDB.players and RetoldDB.players[name]
    local isPlayer = not entry or (entry.kind or "player") == "player"
    local firstOnly = not HasLast(name)
    local byFirst, firstCount = nil, 0
    local exact = ns.ForEachKnownUnit(function(u)
        if isPlayer ~= (ns.SafeBool(UnitIsPlayer(u)) and true or false) then return false end
        local full = isPlayer and ns.GetUnitFullName(u) or ns.SafeStr(UnitName(u))
        if full and full:lower() == low then return true end
        if firstOnly and isPlayer then
            local short = ns.StripRealm(UnitName(u))
            if short and short:lower() == low then byFirst, firstCount = u, firstCount + 1 end
        end
        return false
    end)
    if exact then return exact end
    if firstCount == 1 then return byFirst end
    return nil
end

function ns.GetPlayerClassFile(name)
    if not name or name == "" then return nil end
    if UnitExists("player") then
        local me = ns.GetUnitFullName("player")
        local meShort = ns.StripRealm(UnitName("player"))
        if (me and me:lower() == name:lower()) or (meShort and meShort:lower() == name:lower()) then
            local _, cf = UnitClass("player")
            return ns.SafeStr(cf)
        end
    end
    local u = ns.FindVisibleUnitForPlayer(name)
    if u and ns.SafeBool(UnitIsPlayer(u)) then
        local _, cf = UnitClass(u)
        cf = ns.SafeStr(cf)
        if cf then return cf end
    end
    local key = ns.CompanionByName(name)
    local e = key and RetoldDB.players[key]
    if type(e) == "table" then return e.classFile or ns.ClassToken(e.class) end
    return nil
end

function ns.FormatSpeakerTag(name)
    local who = name or "Unknown"
    local classFile = ns.GetPlayerClassFile(who)
    if classFile then
        return "[" .. ns.ColorizeClass(who, classFile) .. "]"
    end
    return "[" .. ns.ColorText(who, ns.COLORS.speaker) .. "]"
end

-- Level, race, class (and token) and guild of a visible unit. A guild that
-- is not loaded yet reads as nil and never turns into "None" (0.4.0 bug).
function ns.CaptureVisibleUnitFields(unit, entry)
    if not UnitExists(unit) or not entry then return false end
    local lvl = ns.SafeNum(UnitLevel(unit))
    if lvl and lvl > 0 then entry.level = tostring(lvl) end
    if ns.SafeBool(UnitIsPlayer(unit)) then
        local r = ns.SafeStr(UnitRace(unit))
        if r and r ~= "" then entry.race = r end
        local c, cf = UnitClass(unit)
        c, cf = ns.SafeStr(c), ns.SafeStr(cf)
        if c and c ~= "" then entry.class = c end
        if cf and cf ~= "" then entry.classFile = cf end
        local g = ns.SafeStr(GetGuildInfo(unit))
        if g and g ~= "" then entry.guild = g end
        -- 0.8.0, part 7: the race and sex their portrait is drawn from
        if UnitSex then
            local okR, _, _, raceID = pcall(UnitRace, unit)
            local okS, sex = pcall(UnitSex, unit)
            raceID, sex = okR and ns.SafeNum(raceID) or nil, okS and ns.SafeNum(sex) or nil
            if raceID and (sex == 2 or sex == 3) then entry.raceId, entry.sex = raceID, sex end
        end
    else
        -- 0.6.3: pets keep their family (Crab, Wolf ...), NPCs their type
        local t = ns.GetPetSpecies(unit)
        if t and t ~= "" and ((entry.race or "") == "" or entry.kind == "pet") then entry.race = t end
    end
    entry.lastSeen = ns.NowStamp()
    return true
end

local function NewEntry(kind)
    return {
        cid = NewCid(), kind = kind or "player",
        note = "", relationship = "", tone = "",
        level = "", race = "", class = "", classFile = nil, guild = "",
        chatHistory = {}, lastSeen = "",
        firstMet = ns.NowStamp(), firstMetPlace = ns.GetCurrentWhere(),
    }
end
ns.NewCompanionEntry = NewEntry

ns.COMPANION_NOTE_MAX = 2000   -- letters in the one companion note
ns.COMPANION_EPITHET_MAX = 60  -- letters in the epithet

-- 0.8.0: the relationship tags a companion can carry (a word with a color)
ns.COMPANION_TAGS = {
    { key = "friend", label = "Friend", color = "66bb6a" },
    { key = "guild",  label = "Guild",  color = "40c7eb" },
    { key = "rival",  label = "Rival",  color = "ef5350" },
    { key = "family", label = "Kin", color = "ffb74d" },
}
local TAG_OF = {}
for _, t in ipairs(ns.COMPANION_TAGS) do TAG_OF[t.key] = t end

-- 1.2: the seven archetypes a companion can lean toward (0 to 2 of them).
-- Plain keys in saved data (`traits`); the writer words them. Where the
-- list came from is `traitsFrom` ("manual" when picked by hand).
ns.COMPANION_TRAITS = {
    { key = "reckless",   label = "Reckless" },
    { key = "stoic",      label = "Stoic" },
    { key = "jester",     label = "Jester" },
    { key = "protective", label = "Protective" },
    { key = "cautious",   label = "Cautious" },
    { key = "fierce",     label = "Fierce" },
    { key = "eccentric",  label = "Eccentric" },
}
ns.COMPANION_TRAIT_SOURCES = { manual = "you", trp3 = "Total RP 3", msp = "their profile",
    notes = "your notes", play = "your adventures" }
local TRAIT_OK = {}
for _, t in ipairs(ns.COMPANION_TRAITS) do TRAIT_OK[t.key] = true end
ns.COMPANION_TRAIT_OK = TRAIT_OK

-- Sets a companion's traits by hand ({} = looked at, nothing clear).
-- Keeps the first two valid, distinct keys; marks the source "manual".
function ns.SetCompanionTraits(key, list)
    local entry = key and RetoldDB.players[key]
    if not entry or type(list) ~= "table" then return false end
    local out, seen = {}, {}
    for _, k in ipairs(list) do
        k = tostring(k):lower()
        if TRAIT_OK[k] and not seen[k] and #out < 2 then seen[k] = true; out[#out + 1] = k end
    end
    entry.traits = out
    entry.traitsFrom = { "manual" }
    ns.Notify("companionChanged", key)
    return true
end

function ns.AppendConvoForPlayer(name, line)
    if not name or name == "" or name == "Unknown" then return end
    local canonical = ns.ResolveCanonicalPlayerName(name) or name
    local selfShort = ns.StripRealm(UnitName("player"))
    local selfFull = ns.GetUnitFullName("player") or selfShort
    if canonical == selfShort or canonical == selfFull then return end
    ns.logs.playerRecentChat[canonical] = ns.logs.playerRecentChat[canonical] or {}
    ns.PushBounded(ns.logs.playerRecentChat[canonical], line, ns.MAX_PLAYER_CHAT)

    local key = ns.CompanionByName(canonical)
    if not key then return end
    ns.NoteRunCompanion(key)
    if ns.Get("autoUpdateKnown") then
        local entry = RetoldDB.players[key]
        entry.chatHistory = entry.chatHistory or {}
        ns.PushBounded(entry.chatHistory, line, ns.MAX_PLAYER_CHAT)
        entry.lastSeen = ns.NowStamp()
        local u = ns.FindVisibleUnitForPlayer(key)
        if u then ns.CaptureVisibleUnitFields(u, entry) end
    end
end

function ns.HandleConversationCapture(channelLabel, rawAuthor, cleanMsg, isOutgoingWhisper, whisperRecipient)
    if not CONVO_CHANNELS[channelLabel] then return end
    if ns.IsOocText(cleanMsg) or ns.IsOocText(channelLabel) then return end
    local selfShort = ns.StripRealm(UnitName("player")) or ""
    local selfFull = ns.GetUnitFullName("player") or selfShort
    local author = ns.StripRealm(rawAuthor) or "Unknown"
    local where = ns.GetCurrentWhere()

    if isOutgoingWhisper then
        local recip = ns.ResolveCanonicalPlayerName(ns.StripRealm(whisperRecipient))
        if recip then
            ns.AppendConvoForPlayer(recip, string.format("[Whisper | %s] %s: %s", where, selfFull, cleanMsg))
        end
        return
    end

    local isSelf = author ~= "Unknown" and (author == selfShort or author == selfFull)
    local hasTarget = UnitExists("target") and ns.SafeBool(UnitIsPlayer("target"))
    local targetFull = hasTarget and ns.GetUnitFullName("target") or nil
    local targetShort = hasTarget and ns.StripRealm(UnitName("target")) or nil

    if isSelf then
        local done = {}
        if targetFull and targetShort ~= selfShort then
            ns.AppendConvoForPlayer(targetFull, string.format("[%s | %s] %s: %s", channelLabel, where, selfFull, cleanMsg))
            done[targetFull:lower()] = true
        end
        if channelLabel == "Party" or channelLabel == "Instance" or channelLabel == "Raid" then
            ns.ForEachKnownUnit(function(u)
                if u:match("^party") or u:match("^raid") then
                    local full = ns.SafeBool(UnitIsPlayer(u)) and ns.GetUnitFullName(u)
                    if full and not done[full:lower()] and full ~= selfFull and ns.CompanionByName(full) then
                        done[full:lower()] = true
                        ns.AppendConvoForPlayer(full, string.format("[%s | %s] %s: %s", channelLabel, where, selfFull, cleanMsg))
                    end
                end
                return false
            end)
        end
        return
    end

    local isWhisper = channelLabel == "Whisper"
    local isTarget = hasTarget and (author == targetShort or author == targetFull)
    local speaker = isTarget and (targetFull or author) or ns.ResolveCanonicalPlayerName(author)
    if isWhisper or isTarget or ns.CompanionByName(speaker) then
        ns.AppendConvoForPlayer(speaker, string.format("[%s | %s] %s: %s", channelLabel, where, speaker, cleanMsg))
    end
end

-- Saves a player, NPC or companion pet. unit is optional (it fills the
-- details and tells the kind). Returns key, isNew.
-- how (1.0): how a new companion came, kept as a plain fact: "hand" when
-- the player added them (right-click, Capture, the whole party, typed),
-- "letter" when they came by a letter; nil for older entries
function ns.SaveOrUpdatePlayer(name, unit, how)
    ns.EnsureDB()
    if not name or name == "" then return nil, false end
    local kind = "player"
    if unit and UnitExists(unit) and not ns.SafeBool(UnitIsPlayer(unit)) then
        local isPet = (UnitIsBattlePetCompanion and ns.SafeBool(UnitIsBattlePetCompanion(unit)) == true)
            or (UnitIsOtherPlayersBattlePet and ns.SafeBool(UnitIsOtherPlayersBattlePet(unit)) == true)
        kind = isPet and "pet" or "npc"
    end
    local canonical = (kind == "player") and ns.ResolveCanonicalPlayerName(name) or name
    local key = ns.CompanionByName(canonical)
    local isNew = key == nil
    key = key or canonical
    local entry = RetoldDB.players[key] or NewEntry(kind)
    local u = unit or ns.FindVisibleUnitForPlayer(key)
    if u then ns.CaptureVisibleUnitFields(u, entry) end
    local buf = ns.logs.playerRecentChat[key] or ns.logs.playerRecentChat[canonical]
    if buf and #buf > 0 then
        entry.chatHistory = {}
        for _, line in ipairs(buf) do ns.PushBounded(entry.chatHistory, line, ns.MAX_PLAYER_CHAT) end
    end
    entry.lastSeen = ns.NowStamp()
    if isNew and (how == "hand" or how == "letter") then entry.added = how end
    -- 1.1.0: when they joined, so their page tells the story up to then as
    -- the letter did, and adds each later evening (UI_CompanionWords.lua)
    if isNew then entry.addedAt = time() end
    RetoldDB.players[key] = entry
    if isNew then ns.CarryMetHistory(key) end
    ns.Notify("companionChanged", key)
    return key, isNew
end

-- A companion typed in by hand (Companions view). Returns key, or nil and why.
function ns.CreateCompanion(name, fields)
    ns.EnsureDB()
    name = Trim(name)
    if name == "" then return nil, "Type a name first." end
    for k in pairs(RetoldDB.players) do
        if k:lower() == name:lower() then
            return nil, "A companion named " .. k .. " already exists. Pick them in the list to edit."
        end
    end
    local entry = NewEntry("player")
    entry.added = "hand"
    entry.addedAt = time()
    RetoldDB.players[name] = entry
    ns.CarryMetHistory(name)
    ns.UpdateCompanion(name, fields)
    return name
end

-- Saves the editable fields of a companion (relationship, tone, note)
function ns.UpdateCompanion(key, fields)
    local entry = RetoldDB.players[key]
    if not entry then return false end
    fields = fields or {}
    if fields.relationship then entry.relationship = Trim(fields.relationship) end
    if fields.tone then entry.tone = Trim(fields.tone) end
    if fields.note then entry.note = Trim(fields.note):sub(1, ns.COMPANION_NOTE_MAX) end
    if fields.epithet then
        entry.epithet = Trim((fields.epithet:gsub("[\r\n]+", " "))):sub(1, ns.COMPANION_EPITHET_MAX)
    end
    if type(fields.tags) == "table" then
        local tags, seen = {}, {}
        for _, k in ipairs(fields.tags) do
            k = tostring(k):lower()
            if TAG_OF[k] and not seen[k] then seen[k] = true; tags[#tags + 1] = k end
        end
        entry.tags = tags
    end
    if type(fields.traits) == "table" then
        local out, seen = {}, {}
        for _, k in ipairs(fields.traits) do
            k = tostring(k):lower()
            if TRAIT_OK[k] and not seen[k] and #out < 2 then seen[k] = true; out[#out + 1] = k end
        end
        entry.traits = out
        entry.traitsFrom = { "manual" }
    end
    if (entry.lastSeen or "") == "" then entry.lastSeen = ns.NowStamp() end
    local u = ns.FindVisibleUnitForPlayer(key)
    if u then ns.CaptureVisibleUnitFields(u, entry) end
    ns.Notify("companionChanged", key)
    return true
end

-- 1.0: a favourite stays at the top of the Companions wall, in every
-- sort (a plain fact: pinned = true, nil when not)
function ns.SetCompanionPinned(key, on)
    local entry = key and RetoldDB.players[key]
    if not entry then return false end
    entry.pinned = on and true or nil
    ns.Notify("companionChanged", key)
    return true
end

-- 1.0: puts back a companion just removed (the wall's Undo), as they were
function ns.RestoreCompanion(key, entry)
    if type(key) ~= "string" or type(entry) ~= "table" or RetoldDB.players[key] then return false end
    RetoldDB.players[key] = entry
    ns.Notify("companionRestored", key, entry)
    ns.Notify("companionChanged", key)
    return true
end

-- (1.2: companionRemoved lets an import never bring them back by itself,
-- Features/People/ImportCore.lua; the Undo above takes that back)
function ns.DeleteCompanion(key)
    if not key or not RetoldDB.players[key] then return false end
    local entry = RetoldDB.players[key]
    RetoldDB.players[key] = nil
    ns.Notify("companionRemoved", key, entry)
    ns.Notify("companionChanged", nil)
    return true
end

-- 0.8.0: someone you met before becomes a companion: the shared history
-- comes along (the record moves to their key, first met goes back to the
-- day you really met, and the Guild tag when they share your guild)
function ns.CarryMetHistory(key)
    local entry = RetoldDB.players[key]
    if not entry or not ns.MetRecord then return end
    local met = RetoldDB.met or {}
    if not met[key] then
        local low, first = key:lower(), (FirstName(key)):lower()
        local hit, count = nil, 0
        for k in pairs(met) do
            if k:lower() == low then hit, count = k, 1 break end
            if not HasLast(k) and FirstName(k):lower() == first and not RetoldDB.players[k] then hit, count = k, count + 1 end
        end
        if hit and count == 1 then met[key], met[hit] = met[hit], nil end
    end
    local rec = met[key] and ns.UnpackMet(met[key])
    if not rec or (rec.first or 0) == 0 then return end
    if date then
        local stamp = date("%Y-%m-%d %H:%M", rec.first)
        if (entry.firstMet or "") == "" or stamp < entry.firstMet then
            entry.firstMet = stamp
            entry.firstMetPlace = rec.firstZone ~= "" and rec.firstZone or entry.firstMetPlace
        end
    end
    local myGuild = ns.SafeStr(GetGuildInfo("player"))
    if myGuild and myGuild ~= "" and rec.guild == myGuild and type(entry.tags) ~= "table" then entry.tags = { "guild" } end
    for _, f in ipairs({ "race", "guild" }) do
        if (entry[f] or "") == "" and (rec[f] or "") ~= "" then entry[f] = rec[f] end
    end
    if not entry.classFile and (rec.classFile or "") ~= "" then entry.classFile = rec.classFile end
    if (entry.level or "") == "" and (rec.level or 0) > 0 then entry.level = tostring(rec.level) end
end

-- 0.8.0: "Add the whole party" (Companions): every player in your group
-- becomes a companion (or is updated). Returns the keys added and the
-- number that were companions already.
function ns.AddGroupAsCompanions()
    local added, known = {}, 0
    ns.ForEachGroupUnit(function(u)
        if ns.SafeBool(UnitIsPlayer(u)) then
            local name = ns.UnitCompanionName(u)
            if name and name ~= "" and name ~= UNKNOWNOBJECT then
                local key, isNew = ns.SaveOrUpdatePlayer(name, u, "hand")
                if key and isNew then added[#added + 1] = key elseif key then known = known + 1 end
            end
        end
    end)
    table.sort(added)
    if #added > 0 then ns.Notify("companionAdded", added[1]) end
    return added, known
end

-- "Friend, Guild" for a companion's tags, colored or plain
function ns.CompanionTagText(entry, colored)
    local out = {}
    for _, k in ipairs(type(entry) == "table" and type(entry.tags) == "table" and entry.tags or {}) do
        local t = TAG_OF[k]
        if t then out[#out + 1] = colored and ("|cff" .. t.color .. t.label .. "|r") or t.label end
    end
    return table.concat(out, ", ")
end

-- The companion a unit is (or the name to save it under)
function ns.UnitCompanionName(unit)
    if not UnitExists(unit) then return nil end
    if ns.SafeBool(UnitIsPlayer(unit)) then return ns.GetUnitFullName(unit) end
    return ns.SafeStr(UnitName(unit))
end

-- Why a companion's name may not be changed, or nil when it may (a typo
-- fix, 1.2): only someone you wrote in by hand, with no book or recording
-- (the live run too) and no bond receipt that holds the name yet.
-- Everyone else stays locked so a rename can never split a person.
function ns.CompanionRenameBlock(key)
    local entry = type(RetoldDB) == "table" and RetoldDB.players and RetoldDB.players[key]
    if type(entry) ~= "table" then return "unknown" end
    if entry.added == "import" then return "import" end
    if entry.added == "letter" then return "letter" end
    -- (an entry from before 1.1.0 has no "added": it counts as by hand, the checks below keep it safe)
    if entry.added ~= nil and entry.added ~= "hand" then return "not by hand" end
    if #ns.CompanionSharedAdventures(key) > 0 then return "has books" end
    local low = key:lower()
    for _, r in ipairs(ns.BondReceipts and ns.BondReceipts() or {}) do
        for _, who in ipairs(type(r) == "table" and type(r.people) == "table" and r.people or {}) do
            if type(who) == "string" and who:lower() == low then return "has receipts" end
        end
    end
    return nil
end
function ns.CompanionMayRename(key) return ns.CompanionRenameBlock(key) == nil end

-- Renames a companion. Refuses a name another companion already has
-- (any case), so a rename never overwrites someone, and anyone whose
-- name is locked (ns.CompanionMayRename).
function ns.RenameCompanion(oldKey, newName)
    local players = RetoldDB.players
    newName = Trim(newName)
    if newName == "" then return false, "Type a name first." end
    local entry = players[oldKey]
    if entry and oldKey ~= newName and not ns.CompanionMayRename(oldKey) then
        return false, "That name is part of a book or a recording and stays as it is."
    end
    for k in pairs(players) do
        if k ~= oldKey and k:lower() == newName:lower() then
            return false, "A companion named " .. k .. " already exists."
        end
    end
    if not entry then return false, "Pick a companion first." end
    if oldKey ~= newName then
        players[oldKey] = nil
        players[newName] = entry
        if ns.RenameMet then ns.RenameMet(oldKey, newName) end
    end
    return true, newName
end

-- =========================================================
-- [Known Player] blocks for a snapshot. people: names that are really
-- in the snapshot (target, party, chat authors). A first name in plain
-- text never counts, so "Will", "Grace" or "Storm" in a sentence no
-- longer pull in a companion; a full name in the text still does.
-- =========================================================
local function ClipNote(text, max)
    text = ns.StripColors(text or ""):gsub("[\r\n]+", " ")
    text = Trim(text)
    if max and #text > max then text = text:sub(1, max - 3):gsub("%s+%S*$", "") .. "..." end
    return text
end
ns.ClipCompanionNote = ClipNote

function ns.GetKnownPlayerBlocks(people, bodyText)
    if not ns.Get("knownPlayerBlocks") then return {} end
    local players = RetoldDB.players
    local haystack = ns.StripColors(bodyText or ""):lower()
    local picked, order = {}, {}
    local function Pick(key, rank)
        -- (1.0: the Include switch is gone; an old "never" or "always"
        -- saved on a companion is no longer read)
        if key and players[key] and not picked[key] then
            picked[key] = rank
            table.insert(order, key)
        end
    end
    for i, name in ipairs(people or {}) do Pick(ns.CompanionByName(name), i) end
    for key in pairs(players) do
        if HasLast(key) and #key >= 5 and haystack:find(key:lower(), 1, true) then Pick(key, 900) end
    end
    table.sort(order, function(a, b)
        if picked[a] ~= picked[b] then return picked[a] < picked[b] end
        return a < b
    end)

    local max, noteMax = ns.KNOWN_PLAYER_MAX, ns.KNOWN_NOTE_MAX
    local blocks = {}
    for _, key in ipairs(order) do
        if #blocks >= max then break end
        local d = players[key]
        local kind = d.kind or "player"
        local label = (kind == "npc" and "[Known NPC:") or (kind == "pet" and "[Known Pet:") or "[Known Player:"
        local cf = d.classFile or ns.ClassToken(d.class)
        local shown = cf and ns.ColorizeClass(key, cf) or ns.ColorText(key, ns.COLORS.speaker)
        if kind == "pet" then shown = ns.ColorText(ns.FormatPet(key, Trim(d.race) ~= "" and Trim(d.race) or nil), ns.COLORS.speaker) end
        local lines = { ns.ColorText(label, ns.COLORS.gold) .. " " .. shown .. ns.ColorText("]", ns.COLORS.gold) }
        -- 0.8.0: the epithet first, the tags with the relationship
        if Trim(d.epithet) ~= "" then
            table.insert(lines, ns.ColorText("Epithet:", ns.COLORS.lootType) .. " " .. ns.ColorText(ClipNote(d.epithet, 80), ns.COLORS.softWhite))
        end
        local rel = {}
        local tagText = ns.CompanionTagText(d, false)
        if tagText ~= "" then table.insert(rel, tagText) end
        if Trim(d.relationship) ~= "" then table.insert(rel, Trim(d.relationship)) end
        if Trim(d.tone) ~= "" then table.insert(rel, Trim(d.tone)) end
        if #rel > 0 then
            table.insert(lines, ns.ColorText("Relationship:", ns.COLORS.lootType) .. " " .. ns.ColorText(table.concat(rel, ", "), ns.COLORS.softWhite))
        end
        local who = ClipNote(d.note, noteMax)
        -- 1.1.0: no note written: their story so far stands in for it
        -- (zero-homework players still give the AI something to read)
        if who == "" and ns.BuildCompanionStory then
            local ok, story = pcall(ns.BuildCompanionStory, key)
            if ok and type(story) == "table" and story.state == "story" then who = ClipNote(story.text, 300) end
        end
        table.insert(lines, ns.ColorText("Who they are:", ns.COLORS.lootType) .. " "
            .. (who ~= "" and ns.ColorText(who, ns.COLORS.softWhite) or ns.ColorText("None", ns.COLORS.muted)))
        -- 0.8.0: how you met, in sentences (MetPeople.lua)
        local hist = ns.MetHistoryText and ClipNote(ns.MetHistoryText(key), 240) or ""
        if hist ~= "" then
            table.insert(lines, ns.ColorText("History:", ns.COLORS.lootType) .. " " .. ns.ColorText(hist, ns.COLORS.softWhite))
        end
        -- Skip chat lines the copy already shows, so nothing is pasted twice
        local fresh = {}
        for _, line in ipairs(type(d.chatHistory) == "table" and d.chatHistory or {}) do
            local plainLine = ns.StripColors(line or "")
            local msg = plainLine:match("^%[[^%]]*%]%s*[^:]+:%s*(.+)$") or plainLine
            msg = Trim(msg):lower()
            if msg ~= "" and not haystack:find(msg, 1, true) then table.insert(fresh, line) end
        end
        if #fresh > 0 then
            table.insert(lines, ns.ColorText("Latest Chat:", ns.COLORS.lootType))
            for _, line in ipairs(fresh) do table.insert(lines, ns.ColorText(line, ns.COLORS.text)) end
        end
        table.insert(blocks, table.concat(lines, "\n"))
    end
    return blocks
end

-- Companions around you right now (0.8.0): only while the game still draws
-- them: your target or mouseover, a group member in view, or a nameplate.
-- No time window: someone far away is never "nearby". Returns { key, why }.
-- 1.1.0: the nameplate walk is cached; any of these events marks it stale.
local near = { dirty = true, keys = {} }
ns.On({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "PLAYER_FOCUS_CHANGED", "GROUP_ROSTER_UPDATE" }, function() near.dirty = true end)
function ns.NearbyCompanions()
    local out, seen = {}, {}
    if not ns.RpCopyOn() then return out end
    local function Add(key, why)
        if key and not seen[key] and RetoldDB.players[key] then
            seen[key] = true
            table.insert(out, { key = key, why = why })
        end
    end
    local function UnitKey(u) return ns.CompanionByName(ns.UnitCompanionName(u)) end
    local function Drawn(u)
        if not UnitIsVisible then return true end
        local ok, v = pcall(UnitIsVisible, u)
        return ok and ns.SafeBool(v) == true
    end
    if UnitExists("target") and Drawn("target") then Add(UnitKey("target"), "targeted") end
    if UnitExists("mouseover") and Drawn("mouseover") then Add(UnitKey("mouseover"), "nearby") end
    ns.ForEachGroupUnit(function(u)
        if ns.SafeBool(UnitIsPlayer(u)) and Drawn(u) then Add(UnitKey(u), "in your group") end
    end)
    -- (the 40 nameplates are only walked again after something changed)
    if near.dirty then
        near.keys, near.dirty = {}, false
        for i = 1, 40 do
            local u = "nameplate" .. i
            if UnitExists(u) then
                local key = UnitKey(u)
                if key then near.keys[#near.keys + 1] = key end
            end
        end
    end
    for _, key in ipairs(near.keys) do Add(key, "nearby") end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end

-- Runs and stories you shared with a companion (by cid, then by name)
function ns.CompanionSharedAdventures(key)
    local e = RetoldDB.players[key]
    if not e then return {} end
    local low = key:lower()
    local function IsThem(p)
        if type(p) ~= "table" then return false end
        if e.cid and p.cid == e.cid then return true end
        return (p.name or ""):lower() == low
    end
    local list, storyByRun = {}, {}
    for _, st in ipairs(RetoldDB.stories or {}) do
        if st.runId and not ns.IsGift(st) then storyByRun[st.runId] = st end
    end
    local function Scan(adv)
        for _, p in ipairs(adv.participants or {}) do
            if IsThem(p) then return true end
        end
        for name, m in pairs(adv.metCompanions or {}) do
            if IsThem(m) or name:lower() == low then return true end
        end
        return false
    end
    local active = ns.GetActiveAdventure()
    if active and ns.RunCounts(active) and Scan(active) then table.insert(list, { title = active.title, date = active.startDate, runId = active.id, live = true }) end
    for _, adv in ipairs(RetoldDB.adventures or {}) do
        if ns.RunCounts(adv) and Scan(adv) then
            local st = storyByRun[adv.id]
            table.insert(list, { title = (st and st.book and st.book.title) or adv.title, date = adv.startDate, runId = adv.id, storyId = st and st.id })
        end
    end
    -- Stories whose recording was deleted still remember the party (one entry per adventure)
    local seenRun = {}
    for _, st in ipairs(RetoldDB.stories or {}) do
        local m = st -- a story keeps a copy of its run's details
        if not ns.IsGift(st) and not st.example and not ns.FindAdventure(st.runId)
            and (not st.runId or not seenRun[st.runId]) then
            if st.runId then seenRun[st.runId] = true end
            for _, p in ipairs(m.participants or {}) do
                if IsThem(p) then
                    table.insert(list, { title = (st.book and st.book.title) or m.title, date = m.startDate, storyId = st.id })
                    break
                end
            end
        end
    end
    return list
end

-- What a companion's portrait is drawn from (0.8.0, part 7): their race
-- and sex (seen on them, or kept by a run or story you shared) and their
-- class. A value nobody recorded is nil.
function ns.CompanionLook(key)
    local e = RetoldDB.players[key]
    if type(e) ~= "table" then return {} end
    local look = { race = tonumber(e.raceId), sex = tonumber(e.sex), classFile = e.classFile or ns.ClassToken(e.class) }
    if look.race and look.sex then return look end
    local seen = ns.LookFromRuns(key, e.cid)
    if seen then
        look.race, look.sex = seen.race, seen.sex
        look.classFile = look.classFile or seen.classFile
    end
    return look
end

-- 1.0: someone's race and body as a recorded run, adventure or story
-- kept them ({ race, sex, classFile }), or nil. The live run first, then
-- the newest. Used for companions and for the faces from the road.
function ns.LookFromRuns(name, cid)
    if type(name) ~= "string" or name == "" then return nil end
    local low = name:lower()
    local function From(list)
        for _, p in ipairs(type(list) == "table" and list or {}) do
            if type(p) == "table" and ((cid and p.cid == cid) or tostring(p.name or ""):lower() == low) then
                if tonumber(p.race) and (p.sex == 2 or p.sex == 3) then
                    return { race = tonumber(p.race), sex = p.sex, classFile = p.classFile }
                end
            end
        end
        return nil
    end
    local active = ns.GetActiveAdventure and ns.GetActiveAdventure()
    local found = active and From(active.participants)
    if found then return found end
    for _, adv in ipairs(RetoldDB.adventures or {}) do
        found = From(adv.participants)
        if found then return found end
    end
    for _, st in ipairs(RetoldDB.stories or {}) do
        found = not ns.IsGift(st) and From(st.participants) or nil
        if found then return found end
    end
    return nil
end

-- 0.5.0 migration: ids, class tokens, honor-rank and case duplicates merged
local function MergeInto(dst, src)
    local a, b = Trim(dst.note), Trim(src.note)
    if a == "" then dst.note = b elseif b ~= "" and a ~= b then dst.note = a .. " / " .. b end
    for _, f in ipairs({ "relationship", "tone", "level", "race", "class", "classFile", "guild" }) do
        if (dst[f] or "") == "" and (src[f] or "") ~= "" then dst[f] = src[f] end
    end
    if type(src.chatHistory) == "table" and #src.chatHistory > 0 and #(dst.chatHistory or {}) == 0 then
        dst.chatHistory = src.chatHistory
    end
end

function ns.MigrateCompanions()
    local players = RetoldDB.players
    local keys = {}
    for k in pairs(players) do table.insert(keys, k) end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local e = players[k]
        if type(e) == "table" then
            local base = ns.StripHonorRank(k)
            local target = base
            for other in pairs(players) do
                if other ~= k and other:lower() == base:lower() then target = other end
            end
            if target ~= k then
                if players[target] then MergeInto(players[target], e) else players[target] = e end
                players[k] = nil
            end
        end
    end
    for _, e in pairs(players) do
        if type(e) == "table" then
            e.cid = e.cid or NewCid()
            e.kind = e.kind or "player"
            e.relationship = e.relationship or ""
            e.tone = e.tone or ""
            e.classFile = e.classFile or ns.ClassToken(e.class)
            if e.guild == "None" then e.guild = "" end
            e.firstMet = e.firstMet or e.lastSeen or ""
        end
    end
end

-- 0.6.1: one companion note. "Our history" joins the end of "Who they
-- are" (in the Companion book and in the copies runs and stories keep).
local function MergeHistory(e)
    if type(e) ~= "table" or e.history == nil then return end
    local note, hist = Trim(e.note), Trim(e.history)
    if hist ~= "" and note ~= hist then e.note = (note ~= "" and (note .. " ") or "") .. hist end
    e.history = nil
end

function ns.MergeCompanionNotes()
    for _, e in pairs(RetoldDB.players or {}) do MergeHistory(e) end
    local function Run(adv)
        if type(adv) ~= "table" then return end
        for _, p in ipairs(adv.participants or {}) do MergeHistory(p) end
        for _, m in pairs(adv.metCompanions or {}) do MergeHistory(m) end
    end
    for _, adv in ipairs(RetoldDB.adventures or {}) do Run(adv) end
    Run(RetoldDB.activeRun)
    for _, st in ipairs(RetoldDB.stories or {}) do Run(st) end
end

-- =========================================================
-- "Add as Retold companion" in the game's own unit right-click menus.
-- Only where the modern Menu API exists; Options can hide the entry.
-- =========================================================
do
    local MENUS = { "MENU_UNIT_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_FRIEND",
        "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS" }
    -- 0.8.0: left out inside dungeons and raids, where a changed unit menu
    -- can break the game's own right-click (secret values in the menu
    -- layout). Adding still works from the Companions page. (1.0: the
    -- gamepad check is gone: Forever reports a pad as active for mouse
    -- players too, which hid the entries for everyone.)
    local function MenuAllowed()
        local _, inside = ns.InstanceKind()
        if inside then return false, "inside an instance" end
        return true
    end
    ns.CompanionMenuAllowed = MenuAllowed
    -- 1.0: what the player right-click menus did, once per line a session,
    -- in the debug log (the game can't be watched from here)
    local told = {}
    function ns.MenuNote(entry, what)
        local line = tostring(entry) .. ": " .. tostring(what)
        if told[line] then return end
        told[line] = true
        ns.Debug("info", "right-click menu, " .. line)
    end
    local function Add(owner, root, ctx)
        if not ns.Get("companionMenu") then return ns.MenuNote("companion", "switched off") end
        if type(root) ~= "table" or not root.CreateButton then return ns.MenuNote("companion", "no menu to add to") end
        local allowed, why = MenuAllowed()
        if not allowed then return ns.MenuNote("companion", "left out, " .. tostring(why)) end
        local unit = type(ctx) == "table" and ctx.unit or nil
        local okn, uname = pcall(function() return unit and ns.UnitCompanionName(unit) end)
        local name = (okn and uname) or (type(ctx) == "table" and ns.SafeStr(ctx.name)) or nil
        if not name or name == "" then return ns.MenuNote("companion", "no name (unit " .. tostring(unit) .. ")") end
        pcall(root.CreateDivider, root)
        root:CreateButton("|cffffd100Add as Retold companion|r", function()
            local key, isNew = ns.SaveOrUpdatePlayer(name, unit, "hand")
            if key then
                print("|cffffd100Retold|r " .. (isNew and "Added companion: " or "Updated companion: ") .. key)
                ns.Notify("companionAdded", key)
            end
        end)
        return true
    end
    if Menu and Menu.ModifyMenu then
        for _, tag in ipairs(MENUS) do
            pcall(Menu.ModifyMenu, tag, function(owner, root, ctx)
                local ok, added = pcall(Add, owner, root, ctx)
                if not ok then ns.MenuNote("companion", "failed: " .. tostring(added))
                elseif added then ns.MenuNote("companion", "shown (" .. tag .. ")") end
            end)
        end
        ns.companionMenuReady = true
    else
        ns.Debug("info", "right-click menu: the game has no Menu.ModifyMenu")
    end
end

-- =========================================================
-- Pets (0.6.3): one format everywhere, "Name (Family)": a crab named
-- Snips reads "Snips (Crab)", a crab still named Crab reads "Crab (Crab)".
-- The family is what the pet is (Crab, Wolf, Imp ...); never a role like
-- "hunter pet".
-- =========================================================
function ns.GetPetSpecies(unit)
    unit = unit or "pet"
    if not UnitExists(unit) then return nil end
    local fam = UnitCreatureFamily and ns.SafeStr(UnitCreatureFamily(unit))
    if fam and fam ~= "" then return fam end
    -- Companion (battle) pets: their species name
    if UnitBattlePetSpeciesID and C_PetJournal and C_PetJournal.GetPetInfoBySpeciesID then
        local ok, sid = pcall(UnitBattlePetSpeciesID, unit)
        sid = ok and ns.SafeNum(sid) or nil
        if sid and sid > 0 then
            local ok2, sname = pcall(C_PetJournal.GetPetInfoBySpeciesID, sid)
            sname = ok2 and ns.SafeStr(sname) or nil
            if sname and sname ~= "" then return sname end
        end
    end
    local ctype = UnitCreatureType and ns.SafeStr(UnitCreatureType(unit))
    if ctype and ctype ~= "" then return ctype end
    return nil
end

-- "Name (Family)" from a name and a family (either may be missing)
function ns.FormatPet(name, family)
    name = (name and name ~= "") and name or family or "Pet"
    if family and family ~= "" then return name .. " (" .. family .. ")" end
    return name
end

-- Plain text (no colors); nil when there is no such unit
function ns.GetPetDescriptor(unit)
    unit = unit or "pet"
    if not UnitExists(unit) then return nil end
    return ns.FormatPet(ns.SafeStr(UnitName(unit)), ns.GetPetSpecies(unit))
end
