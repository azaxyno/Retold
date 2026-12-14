local ADDON_NAME, ns = ...

-- =========================================================
-- Sets and the grind (1.1.0; the architect's rulings C1-C5). Plain facts
-- only, worded elsewhere (Stories/SetWords.lua, the tale's pages).
--
-- C1 grind memory, per character and set (saved, DATA_UPGRADES step 41):
--   chars[name].setGrind[setID] = {
--       missingSinceT   when the set was first seen with a piece of it
--                       owned and a piece still missing;
--       sourceKills     the times since then you went back to one of its
--                       places and put a lord of it down ("tries");
--       places          { [instance name] = true }: the dungeons and
--                       raids where a piece of it came to you (the game
--                       never says where the missing piece drops, so its
--                       source is where the others came from);
--       doneAt, doneItem, setName   once it is whole: when, the helm's
--                       or the chest's id (else the last piece), its name.
--   }
--   An entry with doneAt is the trophy on the study's mantel (C5).
--   Kept only while Options > Recording > Keep my road is on.
-- The piece that makes it whole, while a run records, leaves on the run:
--   run.setGrindEnd = { setID, setName, itemId, secs, tries, place, t }
--   (told once: a Page 1 interlude and on Page 2; in a raid book, in its
--   set paragraph). secs and tries are numbers here; no digit is ever
--   written in the prose.
-- C4: a set step reached while any other run records (a dungeon, a day in
--   the world) goes onto that run's run.setMilestones, as a raid's does,
--   so Page 2 can say how far the set has come.
-- C3: the first piece of a set is never queued for a raid night
--   (SetPending.lua keeps only steps and whole sets).
-- C2 friends' sets: a friend of your own party (a raid's inner circle)
--   whose find, named on the loot line, makes their set whole by the gear
--   Retold already read when it inspected them this run (Record party
--   gear). Never a new inspect; any doubt (gear not read, an item the game
--   cannot name yet, the size of the set unknown, the piece already worn)
--   and nothing is said.
--   run.friendSets = { { who, setID, setName, itemId, total }, ... } (two at most)
-- =========================================================
local FRIEND_MAX = 2
local MILESTONE_MAX = 4
local SHOW_SLOTS = { 1, 5 }        -- the helm, then the chest: the trophy's face

-- (Options > Recording > Keep my road keeps it, as it keeps your levels)
local function Grind()
    if ns.Get and not ns.Get("keepRoad") then return nil end
    local c = ns.CharState and ns.CharState()
    if type(c) ~= "table" then return nil end
    if type(c.setGrind) ~= "table" then c.setGrind = {} end
    return c.setGrind
end

local function IsDeep(run)
    return type(run) == "table" and type(run.instanceName) == "string" and run.instanceName ~= ""
        and (run.isRaid or run.kind == "dungeon" or run.kind == "raid") and true or false
end

local function LordsFell(run)
    if type(run.bossKills) == "table" and #run.bossKills > 0 then return true end
    for _, b in pairs(type(run.bosses) == "table" and run.bosses or {}) do
        if type(b) == "table" and b.killed then return true end
    end
    return false
end

local function Recording()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if type(run) ~= "table" or run.paused or run.isSimulated then return nil end
    return run
end

local function RunSecs(run)
    return math.max(0, time() - (tonumber(run.startTime) or time()))
end

-- the id of the piece of this set you wear on the head, else the chest
local function FaceItem(setID)
    if not GetInventoryItemID or not ns.ItemSetOf then return nil end
    for _, slot in ipairs(SHOW_SLOTS) do
        local ok, id = pcall(GetInventoryItemID, "player", slot)
        id = ok and ns.SafeNum(id) or nil
        if id and ns.ItemSetOf(id) == setID then return id end
    end
    return nil
end

-- A set seen with count pieces of total (total may be unknown): the entry
-- begins once a piece is owned. Returns the entry.
function ns.SetGrindOwned(setID, count, total, setName)
    setID, count, total = tonumber(setID), tonumber(count) or 0, tonumber(total)
    local g = Grind()
    if not g or not setID or count < 1 then return nil end
    local e = g[setID]
    if type(e) ~= "table" then
        e = {}
        g[setID] = e
        -- (already whole the first time it is seen: a trophy, but no grind to tell)
        if total and count >= total then
            e.doneAt, e.doneItem = time(), FaceItem(setID)
        else
            e.missingSinceT, e.sourceKills = time(), 0
        end
    end
    if type(setName) == "string" and setName ~= "" then e.setName = setName end
    return e
end

-- The piece that makes a set whole. run: the run recording now, if any
-- (the fact is left on it once). Returns the fact, or nil when the set was
-- already whole.
function ns.SetGrindWhole(setID, itemId, setName, run)
    setID = tonumber(setID)
    local g = Grind()
    if not g or not setID then return nil end
    local e = g[setID]
    if type(e) ~= "table" then e = {} g[setID] = e end
    if e.doneAt then return nil end
    local now = time()
    local tries = tonumber(e.sourceKills) or 0
    local here = IsDeep(run) and type(e.places) == "table" and e.places[run.instanceName] or nil
    -- (going back to its place this time is a try too: it is the one that worked)
    if here then tries = tries + 1 end
    e.doneAt = now
    e.doneItem = FaceItem(setID) or tonumber(itemId)
    if type(setName) == "string" and setName ~= "" then e.setName = setName end
    local fact = { setID = setID, setName = e.setName, itemId = tonumber(itemId) or e.doneItem,
        secs = tonumber(e.missingSinceT) and math.max(0, now - e.missingSinceT) or nil,
        tries = tonumber(e.missingSinceT) and tries or nil, place = here and run.instanceName or nil }
    if type(run) == "table" and not run.setGrindEnd and (not ns.Get or ns.Get("endgameBooks")) then
        fact.t = RunSecs(run)
        run.setGrindEnd = fact
    end
    if ns.Notify then ns.Notify("setTrophies") end
    return fact
end

-- C4: a set step while a (not raid) run records goes onto the run
local function OntoRun(run, ms)
    run.setMilestones = type(run.setMilestones) == "table" and run.setMilestones or {}
    local list = run.setMilestones
    for i, old in ipairs(list) do
        if type(old) == "table" and old.setID == ms.setID then
            if ms.kind == "full" or old.kind ~= "full" then list[i] = ms end
            return
        end
    end
    if #list < MILESTONE_MAX then list[#list + 1] = ms end
end

-- From SetPending.lua: what you wear of a set went from before to count.
-- kind: "first" | "bonus" | "full" | nil (nil also before the session's
-- first look, when nothing is news)
function ns.SetGrindStep(setID, count, total, itemId, kind, setName)
    ns.SetGrindOwned(setID, count, total, setName)
    local run = Recording()
    if run and run.isRaid and not run.legacyRaid then return end   -- the night does its own (SetScanner.lua)
    if kind == "full" then ns.SetGrindWhole(setID, itemId, setName, run) end
    if run and (kind == "bonus" or kind == "full") then
        OntoRun(run, { setID = tonumber(setID), setName = setName, count = count, total = total, kind = kind,
            source = "worn", itemId = tonumber(itemId), t = RunSecs(run) })
    end
end

-- ---- C2: a friend's set made whole, from what was read already ---------
local UNKNOWN = {}
local function SetOrUnknown(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get or item == nil then return UNKNOWN end
    local ok, r = pcall(function() return { get(item) } end)
    if not ok or type(r) ~= "table" or r[1] == nil then return UNKNOWN end
    local id = ns.SafeNum(r[16])
    return (id and id > 0) and id or false
end

local function ItemIdOf(link)
    return tonumber(type(link) == "string" and link:match("item:(%d+)") or nil)
end

local function Me(run)
    local p = type(run.participants) == "table" and run.participants[1]
    return p and p.name or (ns.PlayerName and ns.PlayerName()) or nil
end

-- the finds of this run that made a friend's set whole: { who, setID, setName, itemId, total }
function ns.FriendSetsWhole(run)
    local out = {}
    if type(run) ~= "table" or not (ns.Get and ns.Get("partyGear")) then return out end
    local me = Me(run)
    local friends = {}
    for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
        if type(p) == "table" and type(p.name) == "string" and p.name ~= me and (p.tier == nil or p.tier == "inner") then
            friends[p.name] = p
        end
    end
    local said = {}
    for _, e in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        local p = type(e) == "table" and type(e.looter) == "string" and friends[e.looter] or nil
        local id = p and tonumber(e.id)
        local setID = id and SetOrUnknown(e.link or id)
        if setID and setID ~= UNKNOWN and type(p.gear) == "table" and #p.gear > 0 and not said[p.name .. "|" .. setID] then
            local have, doubt, worn = {}, false, false
            for _, g in ipairs(p.gear) do
                local gid = type(g) == "table" and ItemIdOf(g.link) or nil
                local gs = UNKNOWN
                if gid then gs = SetOrUnknown(g.link) end
                if gs == UNKNOWN then doubt = true
                elseif gs == setID then
                    have[gid] = true
                    if gid == id then worn = true end
                end
            end
            local n = 0
            for _ in pairs(have) do n = n + 1 end
            local total = ns.SetSizeOf and ns.SetSizeOf(setID, id) or nil
            if not doubt and not worn and tonumber(total) and n + 1 == tonumber(total) then
                said[p.name .. "|" .. setID] = true
                out[#out + 1] = { who = p.name, setID = setID, setName = ns.SetNameOf and ns.SetNameOf(setID) or nil,
                    itemId = id, total = tonumber(total) }
                if #out >= FRIEND_MAX then break end
            end
        end
    end
    return out
end

-- ---- at a run's end -----------------------------------------------------
-- your own set pieces of this run: { [setID] = itemId }
local function MyPieces(run)
    local me = Me(run)
    local short = ns.StripRealm and UnitName and ns.StripRealm(ns.SafeStr(UnitName("player")) or "") or nil
    local out = {}
    for _, e in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        if type(e) == "table" and e.id and type(e.looter) == "string"
            and (e.looter == me or (short and short ~= "" and (e.looter == short or (ns.SplitFullName and ns.SplitFullName(e.looter) == short)))) then
            local setID = ns.ItemSetOf and (ns.ItemSetOf(e.link or e.id) or ns.ItemSetOf(e.id))
            if setID then out[setID] = tonumber(e.id) end
        end
    end
    return out
end

function ns.SetGrindRunEnded(run)
    if type(run) ~= "table" or run.isSimulated then return end
    -- (a friend's set needs no saved grind: it reads only this run)
    local friends = ns.FriendSetsWhole(run)
    if #friends > 0 then run.friendSets = friends end
    local g = Grind()
    if not g then return end
    local raid = run.isRaid and not run.legacyRaid
    -- a raid night's own milestones (SetScanner.lua): owned, and whole
    for _, ms in ipairs(raid and type(run.setMilestones) == "table" and run.setMilestones or {}) do
        if type(ms) == "table" and ms.setID then
            ns.SetGrindOwned(ms.setID, ms.count, ms.total, ms.setName)
            if ms.kind == "full" then ns.SetGrindWhole(ms.setID, ms.itemId, ms.setName, run) end
        end
    end
    if IsDeep(run) then
        -- a try: a lord of a set's known place went down this time
        local fell = LordsFell(run)
        for _, e in pairs(g) do
            if type(e) == "table" and not e.doneAt and tonumber(e.missingSinceT) and fell
                and type(e.places) == "table" and e.places[run.instanceName] then
                e.sourceKills = (tonumber(e.sourceKills) or 0) + 1
            end
        end
        -- the places your pieces came from
        for setID in pairs(MyPieces(run)) do
            local e = ns.SetGrindOwned(setID, 1, nil, ns.SetNameOf and ns.SetNameOf(setID) or nil)
            if e then
                e.places = type(e.places) == "table" and e.places or {}
                e.places[run.instanceName] = true
            end
        end
    end
end

-- The sets made whole, newest first: { setID, setName, doneAt, itemId }
function ns.SetTrophies()
    local out = {}
    for setID, e in pairs(Grind() or {}) do
        if type(e) == "table" and tonumber(e.doneAt) then
            out[#out + 1] = { setID = setID, setName = e.setName, doneAt = tonumber(e.doneAt), itemId = tonumber(e.doneItem) }
        end
    end
    table.sort(out, function(a, b)
        if a.doneAt ~= b.doneAt then return a.doneAt > b.doneAt end
        return tostring(a.setID) < tostring(b.setID)
    end)
    return out
end

ns.OnRun("ending", function(run)
    local ok, err = pcall(ns.SetGrindRunEnded, run)
    if not ok then ns.Debug("info", "set grind: " .. tostring(err)) end
end)

-- =========================================================
-- The Full Log's set lines (1.1.0): a dungeon or a day in the world says
-- when a drop made a set whole or its pieces began to answer one another,
-- so the AI can tell it as a moment (a raid night gets the same facts in
-- its "Story plan:", Stories/TemplateRaid.lua). Plain facts only; the
-- hunt's length is for the AI to weigh, never to count out in the prose.
--   Set progress: <set> was made whole in this run (...); ...
--   Set trophies: sets this character had made whole before (three at most)
-- Switched by the Loot and gear group of the Full Log (kind "sets").
-- =========================================================
ns.RegisterLogCat("loot", "sets")
local TROPHY_MAX = 3

local function DaysWord(secs)
    secs = tonumber(secs)
    if not secs then return nil end
    local d = math.floor(secs / 86400 + 0.5)
    return d >= 1 and ("about " .. d .. (d == 1 and " day" or " days")) or "less than a day"
end

function ns.SetLogLines(adv)
    if type(adv) ~= "table" or (adv.isRaid and not adv.legacyRaid) then return nil end
    local parts = {}
    local g = type(adv.setGrindEnd) == "table" and adv.setGrindEnd or nil
    local wholeId = g and tonumber(g.setID) or nil
    if g and g.setName then
        local how = {}
        local days = DaysWord(g.secs)
        if days then how[#how + 1] = "hunted for " .. days end
        if tonumber(g.tries) and g.tries >= 1 then how[#how + 1] = g.tries .. (g.tries == 1 and " return" or " returns") .. " to its places" end
        parts[#parts + 1] = tostring(g.setName) .. " was made whole in this run" .. (#how > 0 and (" (" .. table.concat(how, ", ") .. ")") or "")
    end
    for _, m in ipairs(type(adv.setMilestones) == "table" and adv.setMilestones or {}) do
        if type(m) == "table" and m.setName and tonumber(m.setID) ~= wholeId then
            if m.kind == "full" then
                parts[#parts + 1] = tostring(m.setName) .. " was made whole in this run"
            elseif m.kind == "bonus" then
                parts[#parts + 1] = "the pieces of " .. tostring(m.setName) .. " began to answer one another"
            end
        end
    end
    for _, f in ipairs(type(adv.friendSets) == "table" and adv.friendSets or {}) do
        if type(f) == "table" and f.who and f.setName then
            parts[#parts + 1] = (tostring(f.who):match("^(%S+)") or tostring(f.who)) .. " made " .. tostring(f.setName) .. " whole with a find of this run"
        end
    end
    local out = {}
    if #parts > 0 then out[#out + 1] = "Set progress: " .. table.concat(parts, "; ") .. " (one moment each, never a count)" end
    -- the sets this character had made whole earlier (only their own log, only before this run)
    local owner = ns.OwnerOf and ns.OwnerOf(adv) or adv.char
    if owner and ns.SameCharacter and ns.Me and ns.SameCharacter(owner, ns.Me()) then
        local before = (tonumber(adv.startTime) or time())
        local names = {}
        for _, t in ipairs(ns.SetTrophies()) do
            if #names < TROPHY_MAX and t.setName and t.doneAt < before and tonumber(t.setID) ~= wholeId then names[#names + 1] = tostring(t.setName) end
        end
        if #names > 0 then out[#out + 1] = "Set trophies (made whole earlier, at most a passing word): " .. table.concat(names, ", ") end
    end
    return #out > 0 and out or nil
end

ns.RegisterLogHeader(47, function(adv)
    if not ns.LogOn("sets") then return nil end
    return ns.SetLogLines(adv)
end)
