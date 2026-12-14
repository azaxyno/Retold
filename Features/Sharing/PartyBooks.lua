local ADDON_NAME, ns = ...

-- =========================================================
-- Party book notes (1.0): when you start recording a book while in a
-- group, Retold tells the group's other Retold copies that a
-- tale becomes a book, and theirs shows a quiet note ("The tale of this
-- dungeon becomes a book for Bramwell"). Only through the game's addon messages, to your own
-- group (party, raid or dungeon group): never chat, and players without
-- Retold see nothing. What is sent is the kind of run and nothing
-- else ("B dungeon"). Options > Privacy > Party book notes turns it off;
-- then nothing is sent or read.
-- 1.1.0: a book you start (a dungeon, a hand-started run) tells at once;
-- the silent party run tells only if it is kept, after it ended. On the
-- receiving side, notes that arrive within a few seconds of each other
-- are one note ("A and B are keeping books"), and the note comes once for
-- a group: latecomers add no second one until the group changes.
-- =========================================================
local PREFIX = "RPCHRONP"
-- 1.0.1 (the author 4 Dec: friends who leave and rejoin the party set the note
-- off again and again): one note per friend per evening of play
local SEND_GAP = 1800     -- seconds between two notes you send
local HEAR_GAP = 3 * 3600 -- seconds between two notes from the same player
local KINDS = { dungeon = true, raid = true, world = true }
local WORD = { dungeon = "this dungeon", raid = "this raid", world = "this adventure" }
local GROUP = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local registered = false
local lastSent
local heard = {}
local BATCH_SECS = 5       -- notes arriving within this long are told as one
local batch = nil          -- { names = {}, set = {}, kinds = {} } while it gathers
local noticeFired = false  -- told once for this group

local P = {}
ns.partyBooks = P

local function On()
    return ns.Get("partyBookNote") ~= false and not ns.Dormant()
end

local function Register()
    if registered then return true end
    if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage) then return false end
    local ok = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    registered = ok and true or false
    return registered
end

local function GroupChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

local function Now() return GetTime and GetTime() or 0 end

-- Tell the group a tale becomes a book (true when it was sent)
function P.Send(kind)
    kind = KINDS[kind] and kind or "world"
    if not On() then return false end
    -- 1.1.0: never from a raid: a note there could reach dozens of people (fixed, not a switch)
    if (IsInRaid and ns.SafeBool(IsInRaid())) or ns.InstanceKind() == "raid" then return false end
    local channel = GroupChannel()
    if not channel or not Register() then return false end
    local now = Now()
    if lastSent and now - lastSent < SEND_GAP then return false end
    lastSent = now
    if ns.NoteServerCall then ns.NoteServerCall("party book note") end
    local ok = pcall(C_ChatInfo.SendAddonMessage, PREFIX, "B " .. kind, channel)
    if not ok then ns.Debug("info", "party book note not sent on " .. channel) end
    return ok and true or false
end

ns.RegisterMessage("partyBook", { head = "A tale becomes a book",
    dontAsk = { label = "Don't tell me when others start a book", key = "partyBookNote", value = false,
        word = "party book notes", where = "Options > Privacy & About" } })

-- True when `who` is you or another character of this account. 1.1.0:
-- by the full name (Share.lua's name layer), so another "Isolde" in the
-- group is not you; a name that comes as a first name alone still is.
function P.IsMine(who)
    if type(who) ~= "string" or who == "" then return false end
    if ns.ShareIsMe(who) then return true end
    local chars = RetoldDB and type(RetoldDB.chars) == "table" and RetoldDB.chars or {}
    for name in pairs(chars) do
        if type(name) == "string" and ns.ShareSameName(name, who) then return true end
    end
    return false
end

-- What the group's note says, for the people gathered in `b`
local function NoticeSay(b)
    local names = {}
    for _, n in ipairs(b.names) do names[#names + 1] = "|cffeceff1" .. n .. "|r" end
    local what = "this adventure"
    local only
    for k in pairs(b.kinds) do
        if only == nil then only = k elseif only ~= k then only = false end
    end
    if only then what = WORD[only] or what end
    local n = #names
    if n == 1 then return "The tale of " .. what .. " becomes a book for " .. names[1] .. "." end
    if n == 2 then return "The tale of " .. what .. " becomes a book for " .. names[1] .. " and " .. names[2] .. "." end
    if n == 3 then return "The tale of " .. what .. " becomes a book for " .. names[1] .. ", " .. names[2] .. ", and " .. names[3] .. "." end
    return "Quills are out across the whole company: your companions are chronicling this tale together."
end

-- Tells the gathered notes as one note (true when it was told)
function P.Flush()
    local b = batch
    batch = nil
    if not b or #b.names == 0 or noticeFired then return false end
    noticeFired = true
    return ns.Tell({ kind = "partyBook", secs = 8, say = NoticeSay(b), buttons = { { label = "Okay" } } })
end

-- A note from someone in your group (true when it was taken)
function P.Heard(msg, channel, sender)
    if not On() or not GROUP[channel] then return false end
    local kind = type(msg) == "string" and msg:match("^B (%a+)$")
    if not kind or not KINDS[kind] then return false end
    -- (1.1.0: the full name: "Bram-Redfen" is Bram Redfen, not any Bram)
    local who = ns.ShareFullName(sender)
    if not who then return false end
    -- 1.0.1: never about yourself (the group's messages come back to the
    -- sender too, and a full "First Last" name is not the short one) or
    -- one of your own characters
    if P.IsMine(who) then return false end
    local now = Now()
    local key = who:lower()
    if heard[key] and now - heard[key] < HEAR_GAP then return false end
    heard[key] = now
    -- told once for this group: a latecomer adds nothing
    if noticeFired then return false end
    if not batch then
        batch = { names = {}, set = {}, kinds = {} }
        if C_Timer and C_Timer.After then C_Timer.After(BATCH_SECS, function() P.Flush() end) else P.Flush() return true end
    end
    if not batch.set[key] then
        batch.set[key] = true
        batch.names[#batch.names + 1] = who
    end
    batch.kinds[kind] = true
    return true
end

-- A book you start tells the group (the silent party run waits until it
-- is kept: see "runJudged" below)
ns.OnRun("started", function(run)
    if type(run) ~= "table" or ns.RunOrigin(run) == "party" then return end
    pcall(P.Send, run.kind)
end)
-- (1.1.0: told once, at the moment it earns its book, while the party is
-- still there; judged at the end with nothing told again)
ns.Listen("partyEarned", function(run)
    if type(run) ~= "table" then return end
    pcall(P.Send, run.kind)
end)
ns.Listen("runJudged", function(run, capture)
    if type(run) ~= "table" or ns.RunOrigin(run) ~= "party" or capture ~= "kept" or run.earnedAt then return end
    pcall(P.Send, run.kind)
end)

-- a new group is a new notice
ns.On({ "GROUP_ROSTER_UPDATE", "GROUP_LEFT" }, function()
    if not (IsInGroup and IsInGroup()) then noticeFired = false end
end)

ns.On({ "PLAYER_LOGIN", "CHAT_MSG_ADDON" }, function(event, prefix, msg, channel, sender)
    if not On() then return end
    if event == "PLAYER_LOGIN" then
        Register()
    elseif prefix == PREFIX then
        P.Heard(msg, channel, sender)
    end
end)

-- Turning it on later registers the prefix
ns.Listen("setting", function(key, v)
    if key == "partyBookNote" and v then Register() end
end)

-- tests: forget who was heard and when a note was sent
function P._Reset()
    lastSent = nil
    heard = {}
    batch = nil
    noticeFired = false
end
