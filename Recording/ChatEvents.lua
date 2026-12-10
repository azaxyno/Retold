local ADDON_NAME, ns = ...

-- =========================================================
-- Chat events (0.8.0: split out of Events.lua): player and NPC chat go
-- into the copy buffers, companions' conversations and the live run.
-- =========================================================

-- 0.5.0: chat capture per type (first-run setup, Options > Privacy)
local CAPTURE_OF = {
    Say = "say", Yell = "say", Emote = "say", Whisper = "whisper", ["To"] = "whisper",
    Party = "group", Raid = "group", Instance = "group", ["Raid Warning"] = "group",
    Guild = "guild", Officer = "guild", Channel = "world",
}

-- 1.1.0: a kind of run may keep some talk out of the Full Log (a raid
-- keeps its crowd's chat out): ns.RegisterChatGate(fn), fn(channelLabel,
-- author, cleanMsg, event) returns true to leave the line out of the run.
-- The live copy's buffers are not touched.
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

local function HandlePlayerChat(channelLabel, colorHex, rawMsg, rawAuthor, rawChannelName, event)
    local capKey = CAPTURE_OF[channelLabel]
    if capKey and not ns.CaptureOn(capKey) then return end
    local cleanMsg = ns.CleanText(rawMsg)
    if not cleanMsg or cleanMsg == "" then return end
    if not (ns.IsSecret(rawAuthor)) then
        ns.state.lastRawAuthor = tostring(rawAuthor or "")
    end

    local author = ns.StripRealm(rawAuthor) or "Unknown"
    local speakerTag = ns.FormatSpeakerTag(author)
    local chanPrefix = channelLabel
    if rawChannelName then
        local cName = ns.SafeStr(rawChannelName)
        if cName and cName ~= "" then
            chanPrefix = cName
        end
    end

    local line = string.format("%s %s: %s",
        ns.ColorText("[" .. chanPrefix .. "]", colorHex),
        speakerTag,
        ns.ColorText(cleanMsg, ns.COLORS.text))

    -- World channels and guild get their own buffer, so busy trade or
    -- guild chat never pushes nearby RP out of the say/emote buffer.
    local entry
    if channelLabel == "Party" or channelLabel == "Raid" or channelLabel == "Instance" then
        entry = ns.PushLog(ns.logs.party, line, author, channelLabel)
    elseif channelLabel == "Guild" or channelLabel == "Officer" then
        entry = ns.PushLog(ns.logs.guild, line, author, channelLabel)
    elseif channelLabel == "Channel" then
        entry = ns.PushLog(ns.logs.world, line, author, channelLabel)
    else
        entry = ns.PushLog(ns.logs.social, line, author, channelLabel)
    end

    local selfFirst = ns.StripRealm(UnitName("player")) or ""
    if author ~= "Unknown" and author ~= selfFirst then
        if channelLabel == "Whisper" or channelLabel == "Say" then
            ns.state.lastDirectAuthor = ns.ResolveCanonicalPlayerName(author)
            -- 0.8.0: the line itself only serves the live copy
            ns.state.lastDirectMsg = ns.RpCopyOn() and line or nil
            ns.state.lastDirectEntry = entry
        end
    end

    ns.HandleConversationCapture(channelLabel, author, cleanMsg, false, nil)
    -- Only scene chat goes into a run: say, yell, emote, whisper and group
    -- chat. Guild and world channels (General, Trade, LFG, OOC) stay out.
    if channelLabel ~= "Channel" and channelLabel ~= "Guild" and channelLabel ~= "Officer"
        and not ChatGated(channelLabel, author, cleanMsg, event) then
        ns.RecordAdventureChat(chanPrefix, author, cleanMsg)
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

    local line
    if isEmote then
        line = ns.ColorText("[NPC Emote]", ns.COLORS.npc) .. " " .. ns.ColorText(cleanMsg, ns.COLORS.npcText)
    else
        line = string.format("%s %s: %s",
            ns.ColorText("[" .. kindLabel .. "]", ns.COLORS.npc),
            ns.ColorText(npcName, ns.COLORS.npcName),
            ns.ColorText(cleanMsg, ns.COLORS.npcText))
    end

    ns.PushLog(ns.logs.npc, line, npcName, "NPC")
    -- Runs keep boss and named NPC lines only (throttled, de-duplicated);
    -- flee emotes become part of the [FIGHT] line
    if not ns.ChronicleNpc(npcName, cleanMsg, event) then return end
    if isEmote then
        ns.RecordAdventureChat("NPC Emote", npcName, cleanMsg, true)
    else
        ns.RecordAdventureChat(kindLabel, npcName, cleanMsg)
    end
end

-- Your own whispers to others
ns.On("CHAT_MSG_WHISPER_INFORM", function(_, msg, recipient)
    local cleanMsg = ns.CleanText(msg)
    if not ns.CaptureOn("whisper") then cleanMsg = nil end
    if cleanMsg and cleanMsg ~= "" then
        local selfName = ns.StripRealm(UnitName("player")) or "Me"
        local recipClean = ns.StripRealm(recipient) or "Unknown"
        local line = string.format("%s To [%s]: %s",
            ns.ColorText("[Whisper]", ns.COLORS.whisper),
            ns.ColorText(recipClean, ns.COLORS.speaker),
            ns.ColorText(cleanMsg, ns.COLORS.text))
        local wEntry = ns.PushLog(ns.logs.social, line, selfName, "Whisper")
        if type(wEntry) == "table" then wEntry.to = recipClean end
        ns.HandleConversationCapture("Whisper", selfName, cleanMsg, true, recipClean)
        ns.RecordAdventureChat("Whisper -> " .. recipClean, selfName, cleanMsg)
    end
end)

-- Chat events (0.6.1: one list each instead of an if-chain): the channel
-- label and the color it is shown in
local PLAYER_CHAT = {
    CHAT_MSG_SAY = { "Say", "say" }, CHAT_MSG_YELL = { "Yell", "yell" },
    CHAT_MSG_EMOTE = { "Emote", "emote" }, CHAT_MSG_TEXT_EMOTE = { "Emote", "emote" },
    CHAT_MSG_WHISPER = { "Whisper", "whisper" },
    CHAT_MSG_PARTY = { "Party", "party" }, CHAT_MSG_PARTY_LEADER = { "Party", "party" },
    CHAT_MSG_RAID = { "Raid", "raid" }, CHAT_MSG_RAID_LEADER = { "Raid", "raid" }, CHAT_MSG_RAID_WARNING = { "Raid", "raid" },
    CHAT_MSG_INSTANCE_CHAT = { "Instance", "instanceChat" }, CHAT_MSG_INSTANCE_CHAT_LEADER = { "Instance", "instanceChat" },
    CHAT_MSG_GUILD = { "Guild", "guild" }, CHAT_MSG_OFFICER = { "Officer", "guild" },
    CHAT_MSG_CHANNEL = { "Channel", "channel" },
}
for ev, def in pairs(PLAYER_CHAT) do
    ns.On(ev, function(event, msg, author, _, channelName)
        HandlePlayerChat(def[1], ns.COLORS[def[2]], msg, author, event == "CHAT_MSG_CHANNEL" and channelName or nil, event)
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
