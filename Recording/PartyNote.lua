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
--  * 1.4: a company that parts before the warm-up leaves a small note, told
--    once with "shortPartyCameo" (who, what was said, how long, where).
--    BookOffer.lua tells the same note for a party run too short or too
--    quiet to be a book. Nothing here listens to it yet (volumes will).
-- =========================================================

-- 1.1.0: handledRunId (was `asked`): the run that already covers this party;
-- seen: who has been with you, and since when (the run's core forms from it)
-- (1.4) who: the company's full names and classes, by short lowercase name;
-- held: a company's note waiting while the group still stands (a friend out
-- of range may come back); told: the last company told, so it is told once
local P = { since = nil, lines = {}, handledRunId = nil, handledNames = nil, seen = {}, keeping = false, pending = nil, leadUp = nil, where = nil,
    who = {}, held = nil, told = nil }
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
-- (1.4: the channel and the speaker are kept beside the line, for the note)
ns.OnChatNotRecorded(function(line, channelLabel, speaker)
    if not P.keeping then return end
    P.lines[#P.lines + 1] = { at = Now(), line = line, ch = channelLabel, who = speaker }
    local cut = Now() - math.max(Wait(), LEAD_KEEP)
    while P.lines[1] and P.lines[1].at < cut do table.remove(P.lines, 1) end
    while #P.lines > 200 do table.remove(P.lines, 1) end
end)

-- =========================================================
-- 1.4: the short-party note ("shortPartyCameo", Dev/SOLO_VOLUMES_M1_SPEC.md)
-- One shape from three places: { from = "warmup" | "short" | "quiet",
-- names = { { name, classFile } } (never you), lines = { { at, ch, who,
-- text } } (oldest first, 12 at most, never a whisper), secs, where, at,
-- runId (only "quiet") }. Facts only; the words are said where it is shown.
-- =========================================================
local CAMEO_LINES = 12
-- the talk a note may hold: what was said aloud or in the group. A
-- whisper, an NPC, a line that is not talk is never in it.
local CAMEO_CH = { Say = true, Yell = true, Emote = true, Party = true, Raid = true, Instance = true }
local function CameoChannel(ch)
    if type(ch) ~= "string" then return nil end
    ch = ch:match("^([^|]-)%s*|") or ch
    if ch:find("[Ww]hisper") or ch:find("^BN") then return nil end
    return CAMEO_CH[ch] and ch or nil
end

-- A line as the timeline holds it, "[21:14:05] [Party] Full Name: words",
-- read back: channel, speaker, words, and the clock ("21:14:05"). nil for a
-- line that is not talk a note may hold (a whisper never is).
function ns.CameoLineOf(line, ch)
    if type(line) ~= "string" then return nil end
    local clock, tag, body = line:match("^%[(%d+:%d+:%d+)%]%s*%[([^%]]*)%]%s*(.*)$")
    if not body or not CameoChannel(tag) then return nil end
    if ch ~= nil and not CameoChannel(ch) then return nil end
    local who, text = body:match("^(.-):%s(.*)$")
    if not who or who == "" or not text or text == "" then return nil end
    return CameoChannel(tag), who, text, clock
end

local function FirstLow(n)
    n = type(n) == "string" and n:lower() or ""
    return n:match("^(%S+)") or n
end
-- (a full name against your full name; a short one by its first word)
local function IsMe(name)
    local me = type(ns.PlayerName) == "function" and ns.PlayerName() or nil
    if type(me) ~= "string" or me == "" or type(name) ~= "string" then return false end
    if me:find("%s") and name:find("%s") then return me:lower() == name:lower() end
    return FirstLow(me) == FirstLow(name)
end
local function SameCompany(a, b)
    for k in pairs(a or {}) do if b and b[k] then return true end end
    return false
end
local function NameSet(names)
    local set = {}
    for _, n in ipairs(names or {}) do set[FirstLow(n.name)] = true end
    return set
end
-- (HereNames' set, short lowercase name -> name)
local function LowSet(here)
    local set = {}
    for low in pairs(here or {}) do set[FirstLow(low)] = true end
    return set
end

-- Tells one company's note (a new table, its lines capped and checked once
-- more). A warm-up note for a company told in the last half hour is not
-- told again: a friend who flew out of range and back is the same company.
-- Returns true when told.
function ns.TellPartyCameo(info)
    if type(info) ~= "table" then return false end
    local names = {}
    for _, n in ipairs(type(info.names) == "table" and info.names or {}) do
        if type(n) == "table" and type(n.name) == "string" and n.name ~= "" and not IsMe(n.name) then
            names[#names + 1] = { name = n.name, classFile = n.classFile }
        end
    end
    if #names == 0 then return false end
    local set, nowT = NameSet(names), Now()
    local told = P.told
    if info.from == "warmup" and told and nowT - (told.at or 0) < LEAD_KEEP and SameCompany(set, told.names) then
        told.at = nowT
        ns.Debug("info", "short party note: the same company again, not told twice")
        return false
    end
    local lines = {}
    for _, l in ipairs(type(info.lines) == "table" and info.lines or {}) do
        local ch = type(l) == "table" and CameoChannel(l.ch) or nil
        if ch and type(l.text) == "string" and l.text ~= "" then
            lines[#lines + 1] = { at = l.at, ch = ch, who = l.who, text = l.text }
        end
    end
    while #lines > CAMEO_LINES do table.remove(lines, 1) end
    local out = { from = info.from, names = names, lines = lines, secs = math.max(0, math.floor(tonumber(info.secs) or 0)),
        where = info.where, at = info.at or nowT, runId = info.from == "quiet" and info.runId or nil }
    P.told = { names = set, at = nowT }
    ns.Debug("info", string.format("short party note (%s): %d names, %d lines, %d secs, place %s, run %s", tostring(out.from),
        #names, #lines, out.secs, out.where and "yes" or "no", out.runId and "yes" or "no"))
    ns.Notify("shortPartyCameo", out)
    return true
end

-- The company that is parting, from the warm-up's memory (read before it is
-- cleared): nil when it holds no talk worth a note (two lines, one of
-- theirs), unless `more` (it adds to a note already held for them)
local function WarmupCameo(nowT, more)
    if not next(P.seen) then return nil end
    local names, first = {}, nowT
    for low, at in pairs(P.seen) do
        local w = P.who[low]
        names[#names + 1] = { name = w and w.name or low, classFile = w and w.classFile or nil }
        if tonumber(at) and at < first then first = at end
    end
    table.sort(names, function(a, b) return a.name < b.name end)
    local lines, theirs = {}, 0
    for _, l in ipairs(P.lines) do
        local ch, who, text = ns.CameoLineOf(l.line, l.ch)
        if ch then
            lines[#lines + 1] = { at = l.at, ch = ch, who = who, text = text }
            if not IsMe(who) then theirs = theirs + 1 end
        end
    end
    if not more and (#lines < 2 or theirs < 1) then return nil end
    return { from = "warmup", names = names, lines = lines, secs = nowT - math.min(P.since or first, first),
        where = P.where or (ns.GetCurrentWhere and ns.GetCurrentWhere() or nil), at = nowT, set = NameSet(names) }
end

-- The held note goes out (the group is gone, another company came, or the
-- game is closing)
local function FlushHeld()
    local h = P.held
    P.held = nil
    if h then ns.TellPartyCameo(h) end
end

-- A company stopped being company: its note waits while the group still
-- stands, and grows if the same company parts again
local function HoldCameo(nowT)
    local h = P.held
    local c = WarmupCameo(nowT, h and SameCompany(h.set, LowSet(P.seen)))
    if not c then return end
    if h and not SameCompany(h.set, c.set) then
        FlushHeld()
        h = nil
    end
    if not h then P.held = c return end
    local had = NameSet(h.names)
    for _, n in ipairs(c.names) do
        if not had[FirstLow(n.name)] then h.names[#h.names + 1] = n end
    end
    for _, l in ipairs(c.lines) do h.lines[#h.lines + 1] = l end
    while #h.lines > CAMEO_LINES do table.remove(h.lines, 1) end
    h.secs, h.at, h.set = (h.secs or 0) + (c.secs or 0), c.at, NameSet(h.names)
end

-- Who is here: full name and class, while they can be read
local function NoteWho()
    ns.ForEachHereUnit(function(u)
        local short = ns.SafeStr(UnitName and UnitName(u))
        short = short and ns.StripRealm(short)
        if not short or short == "" or short == "Unknown" then return end
        local w = P.who[short:lower()] or {}
        w.name = (ns.GetUnitFullName and ns.GetUnitFullName(u)) or w.name or short
        if UnitClass then
            local ok, _, file = pcall(UnitClass, u)
            file = ok and ns.SafeStr(file) or nil
            if file and file ~= "" then w.classFile = file end
        end
        P.who[short:lower()] = w
    end)
end

-- A member of the company by short lowercase name: { name, classFile } as
-- last read here, or nil (BookOffer.lua: a short run's roster drops them)
function ns.PartyWho(low)
    local w = type(low) == "string" and P.who[low:lower()] or nil
    return w and { name = w.name, classFile = w.classFile } or nil
end

ns.On("PLAYER_LOGOUT", function() FlushHeld() end)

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
        -- (1.4: a company that parted before the warm-up leaves its note,
        -- read before it is cleared; told once the group is gone)
        if not P.handledRunId then HoldCameo(Now()) end
        if not (IsInGroup and IsInGroup()) then FlushHeld() end
        -- the party broke up (or converted to a raid): a new party starts fresh
        P.since, P.handledRunId, P.handledNames, P.pending, P.leadUp = nil, nil, nil, nil, nil
        P.seen, P.who = {}, {}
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
            -- (1.4: the old company's note goes out now)
            if not P.handledRunId then HoldCameo(nowT) end
            FlushHeld()
            P.since, P.leadUp = nowT, nil
            Drop()
            P.seen, P.who = {}, {}
        end
    end
    -- (1.4: a held note from another company goes out; the same company back
    -- together keeps it waiting)
    if P.held and not SameCompany(P.held.set, LowSet(here)) then FlushHeld() end
    NoteWho()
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
    -- (1.4: a run tells this company's story: a note held for it is not told)
    if P.held then
        if InParty() and SameCompany(P.held.set, LowSet(ns.HereNames and ns.HereNames() or {})) then P.held = nil else FlushHeld() end
    end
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
    -- (1.4: the company a run told is told: their goodbyes after it leave
    -- no warm-up note of their own)
    if type(run) == "table" and InParty() then P.told = { names = LowSet(ns.HereNames and ns.HereNames() or {}), at = Now() } end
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
