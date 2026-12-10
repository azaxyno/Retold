local ADDON_NAME, ns = ...

-- =========================================================
-- Silent open-world party buffer & 90s auto-start (1.0 -> 1.1):
--  * While in a non-raid party outside an instance with nothing recording
--    (and `partyNote` on in Options), group chat and party joins are kept
--    in memory only (never saved until a run starts).
--  * Once the party has stayed together outside an instance for 90 seconds,
--    an open-world adventure starts silently (`run.isAuto = true`,
--    `run.autoParty = true`) beginning from when they gathered, with those
--    opening lines included. Short/AFK party runs are quietly discarded when
--    the party breaks up unless they pass `ns.AutoPartyWorthSaving`.
--  * A party that steps into a dungeon before the 90s warm-up carries the
--    buffered lines into the dungeon's run (`ns.TakePartyLeadUp`). A no to
--    the dungeon drops them at once.
-- =========================================================

-- 1.1.0: handledRunId (was `asked`): the run that already covers this party;
-- seen: who has been with you, and since when (the run's core forms from it)
local P = { since = nil, lines = {}, handledRunId = nil, handledNames = nil, seen = {}, keeping = false, pending = nil, leadUp = nil, where = nil }
local AUTO_PARTY_WARMUP = 90 -- seconds together outside an instance before silent auto-start
local LEAD_KEEP = 1800       -- seconds of party chat a run may begin with, at most
local LEAD_FRESH = 600       -- the lead-up waits this long inside for the dungeon's run
ns.AUTO_PARTY_WARMUP = AUTO_PARTY_WARMUP
ns.partyNoteState = P        -- for the harness

local function Now() return time and time() or 0 end
local function Wait() return (tonumber(ns.Get("partyNoteWait")) or 10) * 60 end

local function Inside()
    local _, inside = ns.InstanceKind()
    return inside and true or false
end

-- A party of players with another who is online and close (1.1.0: a friend
-- who logged off without leaving the group, or is far away, is not company)
local function InParty()
    if not (IsInGroup and IsInGroup()) then return false end
    if IsInRaid and ns.SafeBool(IsInRaid()) then return false end
    local other = false
    ns.ForEachHereUnit(function() other = true end)
    return other
end

local function Drop()
    P.lines = {}
    P.keeping = false
    P.where = nil
end

-- Whether the buffer should keep lines (and promote at 90s)
local function Wanted()
    return ns.Get("partyNote") and not ns.Dormant() and not P.handledRunId and InParty() and not Inside() and not ns.GetActiveAdventure()
end

-- the chat a run would have written, kept for the last minutes only
ns.OnChatNotRecorded(function(line)
    if not P.keeping then return end
    P.lines[#P.lines + 1] = { at = Now(), line = line }
    local cut = Now() - math.max(Wait(), LEAD_KEEP)
    while P.lines[1] and P.lines[1].at < cut do table.remove(P.lines, 1) end
    while #P.lines > 200 do table.remove(P.lines, 1) end
end)

-- Kept registered so Options / Guide lookups on `partyNote` never break;
-- the prompt itself is retired in 1.1 in favour of silent auto-capture.
ns.RegisterMessage("partyNote", { head = "On the road" })

function ns.PartyNoteSay(names, minutes)
    local W = ns.NarratorWords and ns.NarratorWords()
    local who = (type(names) == "table" and #names > 0 and W) and W.List(names) or "your party"
    return "You've been out with " .. who .. " for a while. Write it down as an adventure? The last "
        .. (W and W.Number(minutes) or tostring(minutes)) .. " minutes go in too."
end

function ns.OfferPartyNote()
    return false
end

local function StartAutoParty()
    if not Wanted() then return nil end
    local since = math.max(P.since or Now(), Now() - LEAD_KEEP)
    local lines = {}
    for _, l in ipairs(P.lines) do
        if l.at >= since then lines[#lines + 1] = l.line end
    end
    local leadUp = { since = since, lines = lines, where = P.where }
    local seen = P.seen
    P.since, P.leadUp = nil, nil
    Drop()
    -- (origin "party" is set before the run's hooks run, so nothing treats
    -- it as a dungeon's or the player's own)
    local run = ns.StartAdventure(nil, true, leadUp, "party")
    if run then
        if ns.InitPartyCore then ns.InitPartyCore(run, seen) end
        ns.Notify("runChanged", run)
    end
    return run
end

-- Every 15 seconds while grouped (and on group / zone changes): buffer, promote at 90s, or reset
function ns.PartyNoteTick()
    if not RetoldDB then return end
    if not InParty() then
        -- the party broke up (or converted to a raid): a new party starts fresh
        P.since, P.handledRunId, P.handledNames, P.pending, P.leadUp = nil, nil, nil, nil, nil
        P.seen = {}
        Drop()
        return
    end
    -- who has been here, and since when; a handled party that has no one
    -- of its old company left is a different party
    local here = ns.HereNames and ns.HereNames() or {}
    local nowT = Now()
    -- (1.1.0: everyone who was here before has gone and others stand there
    -- within one tick: another party, its minutes begin now, with none of
    -- the old party's chat)
    if next(P.seen) and next(here) then
        local sameCompany = false
        for name in pairs(P.seen) do if here[name] then sameCompany = true break end end
        if not sameCompany then
            P.since, P.leadUp = nowT, nil
            Drop()
            P.seen = {}
        end
    end
    for name in pairs(P.seen) do if not here[name] then P.seen[name] = nil end end
    for name in pairs(here) do P.seen[name] = P.seen[name] or nowT end
    if P.handledRunId and P.handledNames and not ns.GetActiveAdventure() then
        local same = false
        for name in pairs(P.handledNames) do if here[name] then same = true break end end
        if not same then P.handledRunId, P.handledNames = nil, nil end
    end
    if not Wanted() then
        -- (gone into a dungeon with the minutes kept: they wait there for
        -- the dungeon's run)
        if P.keeping and Inside() and not ns.GetActiveAdventure() then ns.HoldPartyLeadUp() end
        -- (inside a dungeon, or while a run records, the clock starts over)
        P.since = nil
        Drop()
        return
    end
    P.since = P.since or Now()
    P.keeping = true
    P.where = P.where or (ns.GetCurrentWhere and ns.GetCurrentWhere() or nil)
    if Now() - P.since >= AUTO_PARTY_WARMUP then
        StartAutoParty()
    end
end

ns.On({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED" }, function()
    ns.PartyNoteTick()
end)

-- The kept minutes, held for the dungeon's run (in memory only)
function ns.HoldPartyLeadUp()
    if #P.lines == 0 then return end
    local lines = {}
    for _, l in ipairs(P.lines) do lines[#lines + 1] = l.line end
    P.leadUp = { since = math.max(P.since or Now(), P.lines[1].at), lines = lines, at = Now(), where = P.where }
end

-- What the dungeon's run begins with: { since, lines, where } or nil (taken once)
function ns.TakePartyLeadUp()
    if not P.leadUp and P.keeping then ns.HoldPartyLeadUp() end
    local lead = P.leadUp
    P.leadUp = nil
    if lead and Now() - (lead.at or 0) > LEAD_FRESH then return nil end
    return lead
end

-- A no to the dungeon: the minutes go at once
function ns.DropPartyLeadUp()
    P.leadUp = nil
    Drop()
end

-- (a run started outside while in a party marks this party as handled so
-- ending it manually won't immediately auto-start a second one)
ns.OnRun("started", function(run)
    if InParty() and not Inside() then
        P.handledRunId = type(run) == "table" and run.id or true
        P.handledNames = ns.HereNames and ns.HereNames() or nil
    end
    P.since, P.leadUp = nil, nil
    Drop()
end)

-- 1.1.0: when the run that covered the party ends, the party is free to
-- be recorded again (a teleport, a re-invite, a run that switched into a
-- dungeon): unless the player's own choice ended it. Finish the book, and
-- later Discard or Forget, keep it handled until the party's company changes.
local endedHandled
ns.OnRun("ended", function(run)
    if type(run) ~= "table" or P.handledRunId ~= run.id then return end
    if ns.FinishChosen and ns.FinishChosen(run.id) then return end
    -- a run the player began and ended themselves was their own choice:
    -- the party stays handled until its company changes
    if ns.RunOrigin(run) == "hand" then return end
    endedHandled = run.id
    P.handledRunId = nil
end)
ns.Listen("runDiscarded", function(id)
    if id ~= nil and id == endedHandled and not P.handledRunId then
        P.handledRunId = id
        P.handledNames = ns.HereNames and ns.HereNames() or nil
    end
end)

if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(15, function()
        if IsInGroup and IsInGroup() then ns.PartyNoteTick() end
    end)
end
