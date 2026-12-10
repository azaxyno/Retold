local ADDON_NAME, ns = ...

-- =========================================================
-- Set milestones earned away from a raid (1.1.0, raids in Alpha;
-- Dev/RAID_CONTRACT.md). A piece of one of your armor sets may come from
-- a dungeon, a quest, a vendor's token or your own craft. When putting
-- it on brings the set to a new step (its pieces begin to work together)
-- or makes it whole, the fact waits for your next raid night:
--   chars[name].pendingMilestones  up to QUEUE_MAX, one per set, the
--                                  milestone's own shape (SetScanner.lua)
--                                  with source = "away" and at (a time);
--   chars[name].setBest            [setID] = the most pieces of that set
--                                  you were seen wearing, so taking a piece
--                                  off and on again is never news.
-- When a raid night ends the queue moves onto the run as
-- run.pendingMilestones (the book keeps it) and is emptied. Only what you
-- wear is read: your bags and bank are not searched, nobody is inspected.
-- During a raid night SetScanner.lua does this work for the night itself.
-- In character: "since the last night in the halls, the pieces had begun
-- to answer one another"; no count is ever worded outside Page 2.
-- =========================================================
local QUEUE_MAX = 6
local SLOTS = 19
local RANK = { first = 1, bonus = 2, full = 3 }
local seeded = false

local function Char()
    local c = ns.CharState and ns.CharState()
    if type(c) ~= "table" then return nil end
    if type(c.setBest) ~= "table" then c.setBest = {} end
    if type(c.pendingMilestones) ~= "table" then c.pendingMilestones = {} end
    return c
end

-- what you wear, by set: { [setID] = { count =, itemId = } }
local function WornSets(slotOnly)
    local by = {}
    if not GetInventoryItemID then return by end
    for slot = 1, SLOTS do
        local ok, id = pcall(GetInventoryItemID, "player", slot)
        id = ok and ns.SafeNum(id) or nil
        local setID = id and ns.ItemSetOf and ns.ItemSetOf(id)
        if setID then
            local s = by[setID]
            if not s then s = { count = 0 } by[setID] = s end
            s.count = s.count + 1
            if slot == slotOnly or not s.itemId then s.itemId = id end
            if slot == slotOnly then s.changed = true end
        end
    end
    return by
end

local function InRaidNight()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    return run and run.isRaid and not run.legacyRaid and not run.paused and true or false
end

-- one milestone a set in the queue: the stronger, else the newer
local function Queue(c, ms)
    local q = c.pendingMilestones
    for i, old in ipairs(q) do
        if type(old) == "table" and old.setID == ms.setID then
            if (RANK[ms.kind] or 0) >= (RANK[old.kind] or 0) then q[i] = ms end
            return
        end
    end
    q[#q + 1] = ms
    while #q > QUEUE_MAX do table.remove(q, 1) end
end

-- Reads what you wear now; a set that reached a new step or became whole
-- is queued. slot: the slot that just changed (one piece moves the count
-- by one at most, so a piece the game could not name before is never
-- taken for news). Returns the milestones queued.
function ns.SetPendingCheck(slot)
    local c = Char()
    if not c or InRaidNight() then return {} end
    local got = {}
    local by = WornSets(slot)
    for setID, s in pairs(by) do
        local best = tonumber(c.setBest[setID]) or 0
        if s.count > best then
            local before = math.max(best, s.count - 1)
            c.setBest[setID] = s.count
            local total, kind, guessed
            if ns.SetSizeOf then total = ns.SetSizeOf(setID, s.itemId) end
            local name = ns.SetNameOf and ns.SetNameOf(setID) or nil
            if seeded and (slot == nil or s.changed) and ns.SetMilestoneKind then
                kind, guessed = ns.SetMilestoneKind(setID, s.itemId, total, before, s.count)
                -- (C3: a set's first piece is never queued, only its steps and its end)
                if kind == "bonus" or kind == "full" then
                    local ms = { setID = setID, setName = name, count = s.count, total = total,
                        kind = kind, source = "away", itemId = s.itemId, at = time(), stepsGuessed = guessed or nil }
                    Queue(c, ms)
                    got[#got + 1] = ms
                end
            end
            -- (SetGrind.lua: since when a piece was missing, the end of it,
            -- and a step reached while a dungeon or a day records)
            if ns.SetGrindStep then ns.SetGrindStep(setID, s.count, total, s.itemId, kind, name) end
        end
    end
    return got
end

-- what you already wore when the session began is never news
function ns.SetPendingSeed()
    local c = Char()
    if not c then return end
    for setID, s in pairs(WornSets()) do
        if s.count > (tonumber(c.setBest[setID]) or 0) then c.setBest[setID] = s.count end
        if ns.SetGrindStep then
            ns.SetGrindStep(setID, s.count, ns.SetSizeOf and ns.SetSizeOf(setID, s.itemId) or nil, s.itemId, nil, ns.SetNameOf and ns.SetNameOf(setID) or nil)
        end
    end
    seeded = true
end

-- 1.1.0: a set made whole while a dungeon recorded is told in that
-- dungeon's book; the raid night does not tell it a second time. True when
-- a dungeon run that holds a book carries this milestone (same set, whole,
-- reached while that run recorded).
local function ToldByDungeonBook(ms)
    if type(ms) ~= "table" or ms.kind ~= "full" or not ms.setID or not (ns.MyRuns and ns.RunHasStory) then return false end
    local at = tonumber(ms.at)
    for _, adv in ipairs(ns.MyRuns()) do
        if type(adv) == "table" and adv.kind == "dungeon" and type(adv.setMilestones) == "table" then
            local from, to = tonumber(adv.startTime), tonumber(adv.endTime)
            local inside = not at or not from or (at >= from - 60 and (not to or at <= to + 60))
            if inside then
                for _, m in ipairs(adv.setMilestones) do
                    if type(m) == "table" and m.setID == ms.setID and m.kind == "full" and ns.RunHasStory(adv) then return true end
                end
            end
        end
    end
    return false
end

-- the raid night takes the queue; what it reached itself is the new best
function ns.SetPendingTake(run)
    if type(run) ~= "table" or not run.isRaid or run.legacyRaid then return false end
    local c = Char()
    if not c then return false end
    for _, ms in ipairs(type(run.setMilestones) == "table" and run.setMilestones or {}) do
        if type(ms) == "table" and ms.setID and tonumber(ms.count) and tonumber(ms.count) > (tonumber(c.setBest[ms.setID]) or 0) then
            c.setBest[ms.setID] = tonumber(ms.count)
        end
    end
    for setID, s in pairs(WornSets()) do
        if s.count > (tonumber(c.setBest[setID]) or 0) then c.setBest[setID] = s.count end
    end
    if #c.pendingMilestones == 0 then return false end
    local list = {}
    for _, ms in ipairs(c.pendingMilestones) do
        if not ToldByDungeonBook(ms) then list[#list + 1] = ms end
    end
    run.pendingMilestones = list
    c.pendingMilestones = {}
    return #list > 0
end

ns.On("PLAYER_ENTERING_WORLD", function()
    if seeded or ns.Dormant() then return end
    if C_Timer and C_Timer.After then C_Timer.After(3, ns.SetPendingSeed) else ns.SetPendingSeed() end
end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function(_, slot)
    if not seeded or ns.Dormant() then return end
    local ok, err = pcall(ns.SetPendingCheck, ns.SafeNum(slot))
    if not ok then ns.Debug("info", "set pending: " .. tostring(err)) end
end)
ns.OnRun("ending", function(run)
    local ok, err = pcall(ns.SetPendingTake, run)
    if not ok then ns.Debug("info", "set pending: " .. tostring(err)) end
end)
