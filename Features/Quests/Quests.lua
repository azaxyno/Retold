local ADDON_NAME, ns = ...

-- =========================================================
-- Quests (0.8.0: split out of Events.lua and Chronicle.lua): the quest
-- line of the live copy, and for a run the [QUEST] and [QUEST TEXT] lines,
-- finished objectives and the NPC dialogue filter.
-- =========================================================
local C = ns.ChronicleState
local Run, Line, Later, Me, Trim = C.Run, C.Line, C.Later, C.Me, C.Trim

-- The Full Log lines this file's feature writes: their groups (one switch
-- each in Options > Recording) and their tags (explained to the story AI)
ns.RegisterLogGroup(30, { key = "quests", label = "Quests and NPCs", cats = { "quests", "questObjectives", "npcDialogue" },
    tip = "Quests accepted and done, objectives, and what quest givers, bosses and named NPCs say." })
ns.RegisterLogTag(120, "[QUEST]", "quests accepted and completed.")
ns.RegisterLogTag(130, "[QUEST TEXT]", "the quest giver's own words (quote them sparingly).")
ns.RegisterLogTag(140, "[NPC] [NPC Emote]", "lines spoken by bosses and named NPCs.")

local lastCapturedQuestTitle = ""

local function CaptureQuestContext(prefixLabel, questID)
    local title = nil
    if questID and C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, qTitle = pcall(C_QuestLog.GetTitleForQuestID, questID)
        title = ok and ns.SafeStr(qTitle) or nil
    end
    if (not title or title == "") and GetTitleText then
        local ok, qTitle = pcall(GetTitleText)
        title = ok and ns.SafeStr(qTitle) or nil
    end
    if not title or title == "" then return end

    lastCapturedQuestTitle = title
    -- One quest line only: the snapshot's [Quest] line reads this. Quest
    -- lines are no longer copied into the NPC buffer as well.
    ns.state.lastQuestInfo = string.format("%s: %s", prefixLabel, title)
end

-- =========================================================
-- Quests: accepted and completed, plus the quest giver's words
-- =========================================================
local function QuestTitle(questID)
    if questID and C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, questID)
        t = ok and ns.SafeStr(t) or nil
        if t and t ~= "" then return t end
    end
    if GetTitleText then
        local ok, t = pcall(GetTitleText)
        t = ok and ns.SafeStr(t) or nil
        if t and t ~= "" then return t end
    end
    return nil
end

local function NpcName()
    local n = UnitExists("npc") and ns.SafeStr(UnitName("npc")) or nil
    return n
end

local function GrabQuestText(fn)
    if not fn then return nil end
    local ok, t = pcall(fn)
    t = ok and ns.SafeStr(t) or nil
    if not t or t == "" then return nil end
    t = t:gsub("%$[Nn]", Me()):gsub("%$[Cc]", ns.SafeStr(UnitClass("player")) or "adventurer")
        :gsub("%$[Rr]", ns.SafeStr(UnitRace("player")) or "traveller"):gsub("%$[Gg]([^:;]*):([^;]*);", "%1")
    return Trim(t, 240)
end

local function OnQuestWindow(isReward)
    local title = QuestTitle()
    if not title then return end
    C.quest = {
        title = title, npc = NpcName(), at = GetTime(),
        text = GrabQuestText(isReward and GetRewardText or GetQuestText), reward = isReward,
    }
    if isReward then C.ctx.questAt = GetTime() end
end

local function OnQuestAccepted(questID)
    if not Run() then return end
    local title = QuestTitle(questID) or (C.quest and C.quest.title)
    if not title then return end
    local key = "A:" .. title
    if C.questDone[key] and (GetTime() - C.questDone[key]) < 60 then return end
    C.questDone[key] = GetTime()
    local q = C.quest or {}
    local from = (q.title == title and q.npc) and (" from " .. q.npc) or ""
    Line("quests", string.format("[QUEST] Accepted: %s%s", title, from))
    if q.title == title and q.text and not q.reward and ns.LogOn("npcDialogue") then
        Line("quests", string.format("[QUEST TEXT] %s: \"%s\"", q.npc or "Quest giver", q.text))
    end
end

local function OnQuestTurnedIn(questID)
    C.ctx.questAt = GetTime()
    if not Run() then return end
    local q = C.quest or {}
    local title = QuestTitle(questID) or q.title
    if not title then return end
    local key = "C:" .. title
    if C.questDone[key] and (GetTime() - C.questDone[key]) < 60 then return end
    C.questDone[key] = GetTime()
    local to = (q.title == title and q.npc) and (" for " .. q.npc) or ""
    local run = Run()
    run.questsDone = (run.questsDone or 0) + 1
    Line("quests", string.format("[QUEST] Completed: %s%s", title, to))
    if q.title == title and q.text and q.reward and ns.LogOn("npcDialogue") then
        Line("quests", string.format("[QUEST TEXT] %s: \"%s\"", q.npc or "Quest giver", q.text))
    end
end

-- 0.5.0: one line when a quest objective is done (not per kill tick).
-- The first scan of a run only learns what is already done.
local function ScanObjectives()
    C.objPending = false
    if not Run() or not C_QuestLog or not C_QuestLog.GetNumQuestLogEntries or not C_QuestLog.GetInfo
        or not C_QuestLog.GetQuestObjectives then return end
    local seed = not C.objSeeded
    local okN, num = pcall(C_QuestLog.GetNumQuestLogEntries)
    num = okN and ns.SafeNum(num) or nil
    if not num then return end
    for i = 1, num do
        local ok, info = pcall(C_QuestLog.GetInfo, i)
        if ok and type(info) == "table" and not info.isHeader and info.questID then
            local okO, objs = pcall(C_QuestLog.GetQuestObjectives, info.questID)
            if okO and type(objs) == "table" then
                for j, o in ipairs(objs) do
                    local k = tostring(info.questID) .. ":" .. j
                    local done = (type(o) == "table" and o.finished) and true or false
                    local before = C.objDone[k]
                    C.objDone[k] = done
                    if done and before == false and not seed and ns.LogOn("questObjectives") then
                        local what = Trim(ns.SafeStr(o.text) or "", 80)
                        Line("quests", string.format("[QUEST] Objective done: %s%s", ns.SafeStr(info.title) or "a quest", what ~= "" and (" - " .. what) or ""))
                    end
                end
            end
        end
    end
    C.objSeeded = true
end

local function QueueObjectiveScan()
    if C.objPending or not Run() then return end
    C.objPending = true
    Later(1.5, function() pcall(ScanObjectives) end)
end

-- =========================================================
-- NPC dialogue filter: bosses and named NPCs, throttled and de-duplicated.
-- Returns true when the line should go into the run timeline. Flee emotes
-- are folded into the [FIGHT] line instead. at: the GetTime() the line
-- was said (a story moment's kept opening), else now.
-- =========================================================
function ns.ChronicleNpc(npcName, msg, event, at)
    local run = Run()
    if not run then return false end
    local low = (msg or ""):lower()
    if low:find("run away", 1, true) or low:find("flees", 1, true) or low:find("attempts to flee", 1, true) then
        ns.FightFled(npcName)
        return false
    end
    if not ns.LogOn("npcDialogue") then return false end
    if (run.npcLines or 0) >= ns.Limit("npcCap") then return false end
    local now = tonumber(at) or GetTime()
    local said = (npcName or "") .. "|" .. low
    if C.npcSaid[said] and (now - C.npcSaid[said]) < 600 then return false end

    local loud = event == "CHAT_MSG_MONSTER_YELL" or event == "CHAT_MSG_RAID_BOSS_EMOTE"
        or event == "CHAT_MSG_RAID_BOSS_WHISPER" or event == "CHAT_MSG_MONSTER_WHISPER"
    local boss = (RetoldDB and RetoldDB.knownBosses and RetoldDB.knownBosses[npcName or ""])
        or (ns.GetActiveBossName() == npcName)
    local named = boss or (UnitExists("target") and ns.SafeStr(UnitName("target")) == npcName)
        or (UnitExists("npc") and ns.SafeStr(UnitName("npc")) == npcName)
        or (C.quest and C.quest.npc == npcName)
    if not loud and not named then
        -- Plain mob chatter: at most one line per NPC name every 3 minutes
        if (now - (C.npcAt[npcName or ""] or -999)) < 180 then return false end
    elseif (now - (C.npcAt[npcName or ""] or -999)) < 8 then
        return false
    end
    C.npcAt[npcName or ""] = now
    C.npcSaid[said] = now
    run.npcLines = (run.npcLines or 0) + 1
    return true
end

-- =========================================================
-- Events. The copy's quest line first, then the run's lines.
-- =========================================================
ns.On({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }, function()
    CaptureQuestContext("Active Quest")
end)
ns.On("QUEST_ACCEPTED", function(_, arg1, arg2)
    CaptureQuestContext("Accepted Quest", ns.SafeNum(arg2) or ns.SafeNum(arg1))
end)
ns.On("QUEST_TURNED_IN", function(_, questID)
    CaptureQuestContext("Completed Quest", ns.SafeNum(questID))
    if lastCapturedQuestTitle ~= "" then
        ns.RequestScreenshot("quest", "Completed: " .. lastCapturedQuestTitle)
    end
end)

ns.On("QUEST_DETAIL", function() OnQuestWindow(false) end)
ns.On("QUEST_COMPLETE", function() OnQuestWindow(true) end)
ns.On("QUEST_ACCEPTED", function(_, arg1, arg2) OnQuestAccepted(ns.SafeNum(arg2) or ns.SafeNum(arg1)) end)
ns.On("QUEST_TURNED_IN", function(_, questID) OnQuestTurnedIn(ns.SafeNum(questID)) end)
ns.On({ "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED" }, function(event, unit)
    if event == "QUEST_LOG_UPDATE" or unit == "player" then QueueObjectiveScan() end
end)

-- A new run starts with clean quest state (ns.OnRun in Runs.lua). The NPC
-- times are cleared before the run exists, so the lines a story moment's
-- opening writes in its "started" hook count for the run.
ns.OnRun("start", function() C.npcAt, C.npcSaid = {}, {} end)
ns.OnRun("started", function()
    C.questDone = {}
    C.objDone, C.objSeeded, C.objPending = {}, false, false
    QueueObjectiveScan()
end)
