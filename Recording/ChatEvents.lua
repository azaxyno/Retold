local ADDON_NAME, ns = ...

-- =========================================================
-- Chat events (0.8.0: split out of Events.lua): player and NPC chat go
-- into companions' conversations and the live run.
-- 1.4: Copy for RP is gone, so is every whisper listener: no
-- CHAT_MSG_WHISPER, its _INFORM or a Battle.net whisper is registered
-- anywhere (Dev/run_tests.py fails if one is), and guild and world
-- channels, which only the live copy kept, are no longer read.
-- =========================================================

-- 0.5.0: chat capture per type (Options > Privacy)
local CAPTURE_OF = {
    Say = "say", Yell = "say", Emote = "say",
    Party = "group", Raid = "group", Instance = "group", ["Raid Warning"] = "group",
}

-- 1.1.0: a kind of run may keep some talk out of the Full Log (a raid
-- keeps its crowd's chat out): ns.RegisterChatGate(fn), fn(channelLabel,
-- author, cleanMsg, event) returns true to leave the line out of the run.
local chatGates = {}
function ns.RegisterChatGate(fn)
    if type(fn) == "function" then chatGates[#chatGates + 1] = fn end
end
local function ChatGated(channelLabel, author, msg, event)
    for _, fn in ipairs(chatGates) do
        local ok, drop = pcall(fn, channelLabel, author, msg, event)
        if ok and drop then return true end
    end
    return false
end

local function HandlePlayerChat(channelLabel, rawMsg, rawAuthor, event)
    local capKey = CAPTURE_OF[channelLabel]
    if capKey and not ns.CaptureOn(capKey) then return end
    local cleanMsg = ns.CleanText(rawMsg)
    if not cleanMsg or cleanMsg == "" then return end
    if not (ns.IsSecret(rawAuthor)) then
        ns.state.lastRawAuthor = tostring(rawAuthor or "")
    end

    local author = ns.StripRealm(rawAuthor) or "Unknown"
    -- the last person who spoke to you in /say (Companions: Capture Target
    -- falls back on them when nobody is targeted)
    local selfFirst = ns.StripRealm(UnitName("player")) or ""
    if channelLabel == "Say" and author ~= "Unknown" and author ~= selfFirst then
        ns.state.lastDirectAuthor = ns.ResolveCanonicalPlayerName(author)
    end

    ns.HandleConversationCapture(channelLabel, author, cleanMsg, false, nil)
    -- Only scene chat goes into a run: say, yell, emote and group chat
    if not ChatGated(channelLabel, author, cleanMsg, event) then
        ns.RecordAdventureChat(channelLabel, author, cleanMsg)
    end
end

local function HandleNpcChat(kindLabel, rawMsg, rawAuthor, isEmote, event)
    if not ns.CaptureOn("npc") then return end
    local cleanMsg = ns.CleanText(rawMsg)
    if not cleanMsg or cleanMsg == "" then return end
    local npcName = ns.SafeStr(rawAuthor) or "NPC"

    -- Monster emotes arrive as "%s attempts to run away in fear!"
    if cleanMsg:find("%s", 1, true) then
        cleanMsg = cleanMsg:gsub("%%s", (npcName:gsub("%%", "%%%%")))
        isEmote = true
    elseif isEmote and not cleanMsg:find(npcName, 1, true) then
        cleanMsg = npcName .. ": " .. cleanMsg
    end

    -- Runs keep boss and named NPC lines only (throttled, de-duplicated);
    -- flee emotes become part of the [FIGHT] line
    if not ns.ChronicleNpc(npcName, cleanMsg, event) then return end
    if isEmote then
        ns.RecordAdventureChat("NPC Emote", npcName, cleanMsg, true)
    else
        ns.RecordAdventureChat(kindLabel, npcName, cleanMsg)
    end
end

-- Chat events (0.6.1: one list instead of an if-chain): the channel label.
-- Scene chat only: no whisper, guild or world channel is listened to.
local PLAYER_CHAT = {
    CHAT_MSG_SAY = "Say", CHAT_MSG_YELL = "Yell",
    CHAT_MSG_EMOTE = "Emote", CHAT_MSG_TEXT_EMOTE = "Emote",
    CHAT_MSG_PARTY = "Party", CHAT_MSG_PARTY_LEADER = "Party",
    CHAT_MSG_RAID = "Raid", CHAT_MSG_RAID_LEADER = "Raid", CHAT_MSG_RAID_WARNING = "Raid",
    CHAT_MSG_INSTANCE_CHAT = "Instance", CHAT_MSG_INSTANCE_CHAT_LEADER = "Instance",
}
for ev, label in pairs(PLAYER_CHAT) do
    ns.On(ev, function(event, msg, author)
        HandlePlayerChat(label, msg, author, event)
    end)
end

-- NPC speech; true = an emote
local NPC_CHAT = {
    CHAT_MSG_MONSTER_SAY = false, CHAT_MSG_MONSTER_YELL = false, CHAT_MSG_MONSTER_WHISPER = false,
    CHAT_MSG_RAID_BOSS_WHISPER = false, CHAT_MSG_MONSTER_EMOTE = true, CHAT_MSG_RAID_BOSS_EMOTE = true,
}
for ev, isEmote in pairs(NPC_CHAT) do
    ns.On(ev, function(event, msg, author) HandleNpcChat("NPC", msg, author, isEmote, event) end)
end
