-- Solo living volumes (1.4, milestone 2, package T): the road's own moments.
-- Small trackers that watch what a player does alone and hand each moment to
-- the one door (ns.VolumeBeat): a level gained, a quest that mattered, a
-- close call, a piece of gear put away after long service, a new mount or
-- pet, a mark made with no recording, a book written for a tale, a kept
-- companion crossing the road. Plain facts only: ids, numbers, names, keys
-- and the words a player typed. Never a sentence of ours, never a quest's
-- text. The writer (milestone 3) words them; the pages (milestone 4) draw them.
--
-- Zero idle cost: no OnUpdate and no ticker. Everything is an event the game
-- already sends, answered at once or ignored at once.
--
-- How each reads in character (a note for the writer):
--   level        "She came to level 20"
--   quest_turn   "She finished the errand of the missing ledger"
--   close_call   "She was down to a sliver of health and a potion pulled her back"
--   gear         "The blade she wore for five levels was put away"
--   milestone    "She earned a mount" / "She tamed a wolf" / her own words
--   dungeon_link "A tale of the Deadmines was written"
--   stranger     (how = "friend") "An old friend crossed her road"
local ADDON, ns = ...

local T = {}
ns.soloTrack = T

local function Now() return time and time() or 0 end
local function GT() return GetTime and GetTime() or 0 end
local function Seen(what, v) if ns.SelfCheckSeen then ns.SelfCheckSeen(what, v) end end

-- The door, guarded: a refusal is the door's own business (it logs why)
local function Beat(kind, facts, opts)
    if not ns.VolumeBeat then return nil, "no door" end
    local ok, beat, why, extra = pcall(ns.VolumeBeat, kind, facts, opts)
    if not ok then
        ns.Debug("error", "solo trackers: " .. tostring(kind) .. ": " .. tostring(beat))
        return nil, "error"
    end
    return beat, why, extra
end

local function Level() return ns.SafeNum(UnitLevel and UnitLevel("player")) or 0 end

-- True while the tracking itself may keep anything: the switch is on, the
-- account has begun and the character is known
local function Keeping()
    if ns.Get("soloVolumes") == false then return false end
    if not ns.Dormant or ns.Dormant() then return false end
    return ns.Me and ns.Me() ~= nil
end

-- =========================================================
-- The kinds
-- =========================================================
-- level: every tenth level weighs more (pri 5, else 4)
ns.RegisterBeatKind("level", { pri = function(b) return b.milestone and 5 or 4 end, weighty = false,
    at60 = false, art = "level" })
-- quest_turn: a quest whose closing words weighed enough. At level 60 (the
-- author's ruling of 17 Dec, W1) only a notable one: see T.Notable below
ns.RegisterBeatKind("quest_turn", { pri = 3, weighty = false, routine = true, at60 = true, cooldown = 600,
    art = "quest_turn" })
-- close_call: health at ten percent or less and back to forty
ns.RegisterBeatKind("close_call", { pri = 2, weighty = false, routine = true, at60 = true, cooldown = 600,
    art = "close_call" })
-- gear: a piece put away after long service
ns.RegisterBeatKind("gear", { pri = 3, weighty = false, routine = true, at60 = true, cityOk = true, art = "gear" })
-- milestone: a new mount, a tame, your own mark
ns.RegisterBeatKind("milestone", { pri = 5, weighty = true, at60 = true, cityOk = true, art = "milestone" })
-- dungeon_link: a tale written for a run
ns.RegisterBeatKind("dungeon_link", { pri = 4, weighty = false, at60 = true, cityOk = true, art = "dungeon_link" })

-- stranger belongs to package S, which registers it with its own rules and
-- replaces this one (it loads after this file). Until then a kept companion's
-- crossing still has a kind to stand under.
if not (ns.soloVol and ns.soloVol.kinds and ns.soloVol.kinds.stranger) then
    ns.RegisterBeatKind("stranger", { pri = function(b) return type(b.lines) == "table" and #b.lines > 0 and 4 or 3 end,
        weighty = true, routine = true, at60 = true, cityOk = true, cooldown = 600, art = "stranger" })
end

-- =========================================================
-- Level (the Road's own signal: every step of your own road)
-- =========================================================
ns.Listen("roadChanged", function(key, level)
    local lv = tonumber(level)
    if not lv or lv < 2 or lv >= 60 then return end   -- (sixty is the binding, not a beat)
    local me = ns.Me and ns.Me()
    if not (me and key and ns.SameCharacter and ns.SameCharacter(key, me)) then return end
    local milestone = ns.IsMilestone and ns.IsMilestone(lv) or false
    Beat("level", { level = lv, lv = lv, milestone = milestone or nil })
end)

-- =========================================================
-- Quest turn-in
-- =========================================================
-- The closing words are cached when the reward panel opens (QUEST_COMPLETE),
-- because the turn-in event may not carry them. Only the weight is kept.
local closing = { id = nil, text = nil, at = 0 }
local CLOSING_FRESH = 300    -- s: a cached text older than this is not trusted

ns.On("QUEST_COMPLETE", function()
    local id = GetQuestID and ns.SafeNum(GetQuestID()) or nil
    local text = GetRewardText and ns.SafeStr(GetRewardText()) or nil
    -- (the tag is read while the quest is still in the log)
    closing.id, closing.text, closing.at, closing.tag = id, text, GT(), T.QuestTag(id)
end)

-- The game's own tag of a quest: elite, group, dungeon or raid (nil for a
-- plain one, or where the client cannot say)
T.TAGS = { [1] = "group", [41] = "pvp", [62] = "raid", [81] = "dungeon", [85] = "dungeon", [88] = "raid", [89] = "raid" }
function T.QuestTag(id)
    if not (id and C_QuestLog and C_QuestLog.GetQuestTagInfo) then return nil end
    local ok, info = pcall(C_QuestLog.GetQuestTagInfo, id)
    if not ok or type(info) ~= "table" then return nil end
    local tag = T.TAGS[ns.SafeNum(info.tagID) or -1]
    if tag == "pvp" then return nil end
    if not tag and ns.SafeBool(info.isElite) then tag = "elite" end
    return tag
end

-- Which turned-in quests are kept at level 60 (W1): one the game tags as
-- elite, group, dungeon or raid (attunements and the long chains are), or
-- one whose closing words weigh T.STAKES_AT_60 or more by the stakes words
-- (NarratorStakes.lua: news, loss, fear, an ending; the same bar at which
-- the writer gives an errand a card of its own). Below 60 the bar stays
-- where it was (3, a quote worth keeping).
T.STAKES_AT_60 = 5
function T.Notable(weight, tag)
    return tag ~= nil or (tonumber(weight) or 0) >= T.STAKES_AT_60
end

local function QuestTitle(id)
    if id and C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
        t = ok and ns.SafeStr(t) or nil
        if t and t ~= "" then return t end
    end
    return nil
end

ns.On("QUEST_TURNED_IN", function(_, questId)
    local id = ns.SafeNum(questId)
    local text, tag
    if (closing.text or closing.tag) and GT() - closing.at <= CLOSING_FRESH and (closing.id == nil or id == nil or closing.id == id) then
        text, tag = closing.text, closing.tag
    end
    closing.id, closing.text, closing.tag = nil, nil, nil
    if not Keeping() then return end
    tag = tag or T.QuestTag(id)
    if not text and not tag then return end
    local stakes = ns.narratorStakes
    local okB, best, weight = pcall(stakes and stakes.Best or function() return nil end, text or "")
    if not okB then return end
    -- (a quest the game tags elite or group is kept at every level, even with
    -- no weighty closing words: the iconic group quests are the road's deeds)
    if not best and not tag then return end
    if Level() >= 60 and not T.Notable(weight, tag) then
        ns.Debug("verbose", "solo quest at 60: not notable, not kept")
        return
    end
    Beat("quest_turn", { questId = id, title = QuestTitle(id), stakes = tonumber(weight), tag = tag, cdKey = "quest" })
end)

-- =========================================================
-- Close call
-- =========================================================
local LOW, BACK, WINDOW = 10, 40, 120    -- percent, percent, seconds the dip may last
local low                                -- { t = GetTime(), by = nil, bandage, drain }
local levelAt = -100                     -- GetTime() of your last level up

local DRAINS = { ["Drain Life"] = true, ["Siphon Life"] = true, ["Death Coil"] = true, ["Vampiric Touch"] = true,
    ["Vampiric Embrace"] = true }

local function InCombat()
    return (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player"))) or (InCombatLockdown and InCombatLockdown()) or false
end

local function Helpful(spellId)
    if not spellId then return false end
    if C_Spell and C_Spell.IsSpellHelpful then
        local ok, v = pcall(C_Spell.IsSpellHelpful, spellId)
        return ok and ns.SafeBool(v) or false
    end
    if IsHelpfulSpell then
        local ok, v = pcall(IsHelpfulSpell, spellId)
        return ok and ns.SafeBool(v) or false
    end
    return false
end

-- What turned it, from what you cast since the dip: "potion", "heal" (your
-- own heal) or nil (unknown). A bandage or a drain is no close call (false).
local function Turned(dip)
    if dip.bandage or dip.drain then return false end
    return dip.by
end

local function Finish(pct)
    local dip = low
    low = nil
    if not dip or GT() - dip.t > WINDOW then return end
    if GT() - levelAt < 5 then return end
    local by = Turned(dip)
    if by == false then return end
    ns.Debug("info", string.format("solo close call: back to %s percent, turned by %s", tostring(pct), tostring(by or "unknown")))
    Beat("close_call", { by = by or "unknown", low = dip.pct, cdKey = "close" })
end

ns.On("UNIT_HEALTH", function(_, unit)
    if unit ~= "player" then return end
    local pct = ns.HealthPct and ns.HealthPct("player")
    if not pct then return end
    if pct > 0 and pct <= LOW then
        if not low and InCombat() and Keeping() then low = { t = GT(), pct = pct } end
    elseif low and pct >= BACK then
        Finish(pct)
    end
end)

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellId)
    if not low or unit ~= "player" then return end
    local id = ns.SafeNum(spellId)
    local name = ns.SpellName and ns.SpellName(id) or nil
    if not name then return end
    if name:find("Bandage", 1, true) then low.bandage = true
    elseif DRAINS[name] then low.drain = true
    elseif name:find("Potion", 1, true) or name:find("Healthstone", 1, true) then low.by = "potion"
    elseif not low.by and Helpful(id) then low.by = "heal" end
end)

ns.On("PLAYER_LEVEL_UP", function() levelAt = GT() end)
ns.On("PLAYER_DEAD", function() low = nil end)
ns.On("PLAYER_REGEN_ENABLED", function()
    if not low then return end
    -- the fight is over: back to forty counts, anything less is not a close call
    local pct = ns.HealthPct and ns.HealthPct("player")
    if pct and pct >= BACK then Finish(pct) else low = nil end
end)

-- =========================================================
-- Gear and signature gear
-- =========================================================
-- RetoldDB.chars[char].sigGear holds the pieces worn on weapon and armor
-- slots (green or better), each under its slot number, and the pieces taken
-- off and waiting under "u<itemId>:<slot>". How it would read: "the blade she
-- wore from level 12 to 17, put away".
--   worn:     { id, name, q, slot, link, eqAt, eqLv, eqZone, playSecs }
--   waiting:  the same, plus unwornPlaySecs (play since it was taken off),
--             lvOff (your level then) and unwornAt
-- Play time is added only when the equipment changes and at logout, from the
-- time since the last of those: never by a ticker, never by looking into bags.
-- A piece taken off keeps its own entry and its own count until it has been
-- away two hours of play (then it is judged) or is worn again. A new piece in
-- the same slot never touches the count of the one it replaced.
local SLOTS = { 1, 3, 5, 6, 7, 8, 9, 10, 15, 16, 17, 18 }
local AWAY = 7200            -- s of play away before a piece is retired
local LEVELS_WORN = 4        -- levels a piece must have served
local LONG_WORN = 21600      -- s of play: six hours also counts as long service
local MAX_WAITING = 24       -- waiting entries kept at most
local MAX_PER_VOLUME = 2     -- gear beats one volume keeps
local lastTick               -- GetTime() of the last accounting

local function Mine()
    local c = ns.CharState and ns.CharState()
    if type(c) ~= "table" then return nil end
    if type(c.sigGear) ~= "table" then c.sigGear = {} end
    return c.sigGear
end

local function IsWaitingKey(k) return type(k) == "string" end

-- What is worn in a slot: { id, name, q, link } or nil
local function Read(slot)
    local id = GetInventoryItemID and ns.SafeNum(GetInventoryItemID("player", slot)) or nil
    if not id or id <= 0 then return nil end
    local q = GetInventoryItemQuality and ns.SafeNum(GetInventoryItemQuality("player", slot)) or nil
    local link = GetInventoryItemLink and ns.SafeStr(GetInventoryItemLink("player", slot)) or nil
    local name = link and link:match("%[(.-)%]") or nil
    return { id = id, name = name, q = q }
end

-- Add the play time since the last accounting to every entry
local function Accrue(sg)
    local now = GT()
    local d = lastTick and (now - lastTick) or 0
    lastTick = now
    if d <= 0 or d > 86400 then return end
    for k, e in pairs(sg) do
        if type(e) == "table" then
            if IsWaitingKey(k) then
                e.unwornPlaySecs = (tonumber(e.unwornPlaySecs) or 0) + d
            else
                e.playSecs = (tonumber(e.playSecs) or 0) + d
            end
        end
    end
end

local function WaitingKey(e, slot) return "u" .. tostring(e.id) .. ":" .. tostring(slot) end

-- A waiting entry for this item (the same slot first), or nil, key
local function FindWaiting(sg, id, slot)
    local k = "u" .. tostring(id) .. ":" .. tostring(slot)
    if type(sg[k]) == "table" then return sg[k], k end
    for key, e in pairs(sg) do
        if IsWaitingKey(key) and type(e) == "table" and e.id == id then return e, key end
    end
    return nil
end

local function TrimWaiting(sg)
    local n, oldest, oldestAt = 0, nil, math.huge
    for k, e in pairs(sg) do
        if IsWaitingKey(k) and type(e) == "table" then
            n = n + 1
            local at = tonumber(e.unwornAt) or 0
            if at < oldestAt then oldest, oldestAt = k, at end
        end
    end
    if n > MAX_WAITING and oldest then sg[oldest] = nil end
end

local function Zone() return ns.SafeStr(GetRealZoneText and GetRealZoneText()) end

-- Make the saved pieces match what is worn now
local function Sync(sg)
    local lv = Level()
    for _, slot in ipairs(SLOTS) do
        local cur, old = Read(slot), sg[slot]
        if cur and cur.q and cur.q < 2 then cur = nil end     -- (only green or better is followed)
        if type(old) == "table" and cur and old.id == cur.id then
            if not old.name and cur.name then old.name = cur.name end
        else
            if type(old) == "table" then
                -- taken off: it waits under its own key, with its own count
                old.slot, old.unwornPlaySecs, old.lvOff, old.unwornAt = slot, 0, lv, Now()
                sg[WaitingKey(old, slot)] = old
                sg[slot] = nil
                TrimWaiting(sg)
            end
            if cur then
                local back, key = FindWaiting(sg, cur.id, slot)
                if back then
                    -- worn again: its service goes on, the time away does not count
                    sg[key] = nil
                    back.unwornPlaySecs, back.lvOff, back.unwornAt = nil, nil, nil
                    back.slot = slot
                    if not back.name then back.name = cur.name end
                    sg[slot] = back
                else
                    sg[slot] = { id = cur.id, name = cur.name, q = cur.q, slot = slot, link = "item:" .. cur.id,
                        eqAt = Now(), eqLv = lv > 0 and lv or nil, eqZone = Zone(), playSecs = 0 }
                end
            end
        end
    end
end

local function CountBeats(vol, kind)
    local n = 0
    for _, b in ipairs(vol and vol.beats or {}) do if b.kind == kind then n = n + 1 end end
    return n
end

-- Judge the waiting pieces: retire the ones away long enough
local function Judge(sg)
    local lv = Level()
    for key, e in pairs(sg) do
        if IsWaitingKey(key) and type(e) == "table" and (tonumber(e.unwornPlaySecs) or 0) >= AWAY then
            local served = (tonumber(e.lvOff) or lv) - (tonumber(e.eqLv) or lv)
            local q, secs = tonumber(e.q) or 0, math.floor(tonumber(e.playSecs) or 0)
            local worthy = q >= 2 and (served >= LEVELS_WORN or secs >= LONG_WORN)
            if lv >= 60 then worthy = worthy and q >= 4 end      -- (at sixty: epic pieces only)
            local done = true
            if worthy then
                local vol = ns.ActiveVolume and ns.ActiveVolume() or nil
                if CountBeats(vol, "gear") < MAX_PER_VOLUME then
                    local beat, why = Beat("gear", { itemId = e.id, name = e.name, q = e.q, slot = e.slot, levelsWorn = served,
                        wornSecs = secs, eqLv = e.eqLv, eqZone = e.eqZone, eqAt = e.eqAt })
                    -- a refusal (an instance, a recording, a flight) keeps it for the next judging
                    done = beat ~= nil or why == "waiting"
                    if beat then Seen("solo gear retired", "q" .. tostring(e.q)) end
                end
            end
            if done then sg[key] = nil end
        end
    end
end

local function GearChanged()
    if not Keeping() then return end
    local sg = Mine()
    if not sg then return end
    Accrue(sg)
    Sync(sg)
    Judge(sg)
end

ns.On("PLAYER_ENTERING_WORLD", function()
    if not Keeping() then return end
    lastTick = GT()          -- (a new session: the time before it is not counted)
    GearChanged()
end)
ns.On("PLAYER_EQUIPMENT_CHANGED", GearChanged)
ns.On("PLAYER_LOGOUT", function()
    if not Keeping() then return end
    local sg = Mine()
    if not sg then return end
    Accrue(sg)
    Judge(sg)
    for k, e in pairs(sg) do   -- (whole seconds in the saved file)
        if type(e) == "table" then
            if e.playSecs then e.playSecs = math.floor(e.playSecs) end
            if e.unwornPlaySecs then e.unwornPlaySecs = math.floor(e.unwornPlaySecs) end
        end
    end
end)

-- =========================================================
-- Milestones: a new mount, a tame, your own mark
-- =========================================================
ns.Listen("newMount", function(info)
    if type(info) ~= "table" then return end
    Beat("milestone", { how = "mount", name = info.name, mountId = info.mountId })
end)

ns.Listen("petTamed", function(info)
    if type(info) ~= "table" then return end
    Beat("milestone", { how = "tame", name = info.name, species = info.species })
end)

-- A mark made while nothing records: the words as typed, with only the
-- game's own codes taken out
local function MarkWords(note)
    if type(note) ~= "string" then return nil end
    local s = ns.CleanText and ns.CleanText(note) or note
    s = s and s:gsub("||", "|"):gsub("[\r\n]+", " "):match("^%s*(.-)%s*$") or nil
    if not s or s == "" then return nil end
    return s:sub(1, 200)
end

if ns.RegisterBareMark then
    ns.RegisterBareMark(function(note)
        if not Keeping() then return nil end
        local beat, why = Beat("milestone", { how = "mark", text = MarkWords(note) })
        if beat then return true, "Moment marked in your volume." end
        if why == "waiting" then return true, "Moment marked." end
        return false, "Nothing is being written right now."
    end)
end

-- =========================================================
-- A tale written for a run
-- =========================================================
local LINK_LATE = 3600       -- s: a tale older than this is placed by when it happened
local LINK_NEAR = 6 * 3600   -- s: the volume it is placed in was last walked within this
local pending = {}           -- story ids to try again once you are out of an instance

local function Inside()
    if not IsInInstance then return false end
    local ok, inside = pcall(IsInInstance)
    return ok and ns.SafeBool(inside) or false
end

-- Has this run a link already, in any volume of this character?
local function Linked(runId)
    local found = false
    local function In(beats)
        for _, b in ipairs(beats or {}) do
            if b.kind == "dungeon_link" and b.runId == runId then found = true end
        end
    end
    for _, vol in ipairs(ns.VolumesOf and ns.VolumesOf() or {}) do In(vol.beats) end
    for _, w in pairs(ns.soloVol and ns.soloVol.waiting or {}) do In(w.beats) end
    return found
end

-- The volume whose road was walked nearest to time t, or nil
local function VolumeNear(t)
    local best, gap
    for _, vol in ipairs(ns.VolumesOf and ns.VolumesOf() or {}) do
        -- (a test build's preview never takes a real tale)
        if not ns.soloVol.Preview(vol) then
            local a, b = tonumber(vol.firstAt) or 0, tonumber(vol.lastAt) or 0
            local d = 0
            if t < a then d = a - t elseif t > b then d = t - b end
            if not gap or d < gap then best, gap = vol, d end
        end
    end
    if best and gap <= LINK_NEAR then return best end
    return nil
end

-- Returns true when the story is dealt with (told, refused for good or not
-- ours) and false when it should be tried again outside the instance
local function Link(storyId)
    local st = ns.FindStory and ns.FindStory(storyId)
    if type(st) ~= "table" or not st.runId then return true end
    if st.volumeId or st.seasonId or st.example or (ns.IsGift and ns.IsGift(st)) then return true end
    if ns.BelongsTo and not ns.BelongsTo(st) then return true end
    if not Keeping() then return true end
    if Linked(st.runId) then return true end
    if Inside() then return false end
    local at = tonumber(st.endTime) or tonumber(st.startTime) or Now()
    local facts = { runId = st.runId, storyId = st.id, place = st.instanceName or st.zone, runKind = st.kind, at = at,
        lv = tonumber(st.levelEnd) or tonumber(st.levelStart) }
    local opts
    if Now() - at > LINK_LATE then
        -- an old tale (one told again later): it belongs to the road of its day
        local vol = VolumeNear(at)
        if not vol then return true end
        opts = { volumeId = vol.id }
        facts.mapId = vol.mapId
    end
    local beat, why = Beat("dungeon_link", facts, opts)
    if beat or why == "waiting" then return true end
    -- a flight or a ghost passes: try again at the next change of place
    return not (why == "flight" or why == "ghost" or why == "instance")
end

ns.Listen("storyAdded", function(id)
    if not Link(id) and #pending < 5 then pending[#pending + 1] = id end
end)

local function Retry()
    if #pending == 0 or Inside() then return end
    local list = pending
    pending = {}
    for _, id in ipairs(list) do
        if not Link(id) and #pending < 5 then pending[#pending + 1] = id end
    end
end
ns.On("PLAYER_ENTERING_WORLD", Retry)
ns.On("ZONE_CHANGED_NEW_AREA", Retry)

-- =========================================================
-- A kept companion crosses your road
-- =========================================================
-- how = "friend": the name as the game targets them, no words. Behind the
-- switch that names other players (volumeStrangers). One per person per ten
-- minutes (the door's cooldown on the kind, counted per person).
ns.Listen("friendCrossed", function(key, who)
    if ns.Get("volumeStrangers") == false then return end
    local entry = key and RetoldDB and type(RetoldDB.players) == "table" and RetoldDB.players[key] or nil
    local name = type(who) == "string" and who ~= "" and who or (type(key) == "string" and key or nil)
    if not name then return end
    name = ns.StripRealm and ns.StripRealm(name) or name
    local classFile = type(entry) == "table" and (entry.classFile or (ns.ClassToken and ns.ClassToken(entry.class))) or nil
    -- (the same shape as every stranger beat: who is the name, class the class file)
    Beat("stranger", { how = "friend", who = name, class = classFile, cdKey = tostring(key):lower() })
end)

-- =========================================================
-- Firsts: the first death, named kill, rare and stranger of a character
-- =========================================================
-- Kept on the character as soloFirsts[kind] = time. The beat that was first
-- carries first = true. A friend is no stranger, so a friend never counts.
local FIRSTS = { death = "death", elite = "elite", rare = "rare", stranger = "stranger" }

ns.Listen("volumeBeat", function(vol, beat)
    if type(beat) ~= "table" then return end
    local kind = FIRSTS[beat.kind]
    if not kind or (beat.kind == "stranger" and beat.how == "friend") then return end
    local c = ns.CharState and ns.CharState()
    if type(c) ~= "table" then return end
    if type(c.soloFirsts) ~= "table" then c.soloFirsts = {} end
    if c.soloFirsts[kind] then return end
    c.soloFirsts[kind] = tonumber(beat.at) or Now()
    beat.first = true
    if type(vol) == "table" then vol.dirty = true end
    ns.Debug("info", "solo first: " .. kind)
    Seen("solo first", kind)
end)

-- A rescue is told once: when a stranger's hand pulled you back (package
-- S's stranger beat, how = "save"), the plain close call of the same minute
-- in that volume gives way to it.
ns.Listen("volumeBeat", function(vol, beat)
    if type(beat) ~= "table" or beat.kind ~= "stranger" or beat.how ~= "save" or not ns.VolumeRemoveBeats then return end
    local at = tonumber(beat.at) or Now()
    local gone = ns.VolumeRemoveBeats(function(b, v)
        return v == vol and b.kind == "close_call" and math.abs((tonumber(b.at) or 0) - at) <= 60
    end)
    if gone > 0 then ns.Debug("info", "solo close call gives way to a stranger's save") end
end)

-- Forget what the trackers hold in memory (the harness)
function T.Reset()
    closing.id, closing.text, closing.at = nil, nil, 0
    low, levelAt, lastTick = nil, -100, nil
    pending = {}
end
