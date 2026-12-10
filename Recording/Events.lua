local ADDON_NAME, ns = ...

-- =========================================================
-- Session events: login, entering the world (a saved run comes back,
-- a dungeon offers to record), logout. Each feature registers its own
-- game events in its own file (ChatEvents.lua and Features/...).
-- =========================================================

-- 0.6.4: entering a dungeon asks "Start recording?" (Options >
-- Recording: Ask, Always or Never). The run is named from the instance
-- itself. 1.1.0: a run started at the door waits ten minutes after you
-- leave it alive (Recording/RunGrace.lua); the silent party run is never
-- ended by a loading screen.
local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end
local function InInstance()
    local _, inside = ns.InstanceKind()
    return inside
end

-- An open-world party run that stands in a dungeon: the dungeon setting
-- decides (Never: it ends at the door; Ask or Always: it becomes the door run). True when the run was dealt with.
local declinedInstance = nil
local function PartyRunAtDoor(active, instName, instID)
    if active.paused then return true end
    local mode = ns.Get("instanceRecord")
    -- the party's run is already recorded: Ask never ends it (a missed or
    -- timed-out question must not close it), so only Never stops it here
    if mode == "ASK" then mode = "AUTO" end
    if mode == "AUTO" then
        if ns.SwitchPartyRunToDoor(instName, instID) then
            ns.SyncAdventureRoster()
            ns.Notify("runChanged", active)
            ns.Notify("runSwitched", active, "dungeon")
        end
    else
        ns.EndAdventure("Entered " .. tostring(instName))
        if ns.DropPartyLeadUp then ns.DropPartyLeadUp() end
        ns.Notify("runChanged")
    end
    return true
end

-- 1.1.0: a feature that records a kind of instance by itself (raids) takes
-- over its door: ns.OnInstanceKind("raid", function(active) ... end), and
-- returns true when it dealt with the visit. Without one (or when it
-- declines, the player chose Never) the older rules below apply.
local kindHandlers = {}
function ns.OnInstanceKind(kind, fn)
    if type(kind) == "string" and type(fn) == "function" then kindHandlers[kind] = fn end
end

local function CheckInstanceAdventureState()
    ns.EnsureDB()
    local kind = ns.InstanceKind()
    local active = ns.GetActiveAdventure()
    local handler = kindHandlers[kind]
    if handler then
        local ok, dealt = pcall(handler, active)
        if not ok then ns.Debug("error", "instance handler " .. kind .. ": " .. tostring(dealt)) end
        if ok and dealt then return end
    end
    -- 0.6.5: raids are not started by themselves without a handler. Entering
    -- one offers nothing (a run you started yourself keeps recording).
    if kind == "raid" then
        -- (a run that began at a door ends here; the party run waits in its
        -- own grace, the raid has no company of ours: Recording/RunGrace.lua)
        if active and ns.RunOrigin(active) == "door" and not active.paused and active.kind ~= "raid" then
            ns.EndAdventure("Left Instance")
            ns.Notify("runChanged")
        end
        return
    end
    local isDungeonOrRaid = kind ~= "world"

    if isDungeonOrRaid then
        local instName, instID = ns.InstanceInfo()
        instName = instName or ns.SafeStr(GetRealZoneText()) or ns.GetCurrentWhere()
        -- 0.8.0: an open-world recording becomes this dungeon's run,
        -- without asking (the way here is its opening)
        if active and ns.RunOrigin(active) == "party" and active.kind == "world" then
            PartyRunAtDoor(active, instName, instID)
            return
        end
        if active and ns.SwitchRunToInstance(instName, instID) then
            ns.SyncAdventureRoster()
            ns.Notify("runChanged", active)
            ns.Notify("runSwitched", active, "dungeon")
            return
        end
        -- a switched run is ended by a different dungeon, like a run
        -- started at the door
        if active and (active.isAuto or active.switchedFrom) then
            local same
            if instID and active.instanceID then
                same = instID == active.instanceID
            else
                same = instName == (active.instanceRecorded or active.instanceName)
            end
            if not same then
                -- A different dungeon than the run we were recording (a door
                -- run waiting outside ended when it was left)
                local at = active.state == "DOOR_GRACE" and tonumber(active.leftAt) or nil
                ns.EndAdventure("Entered " .. instName, at)
                ns.Notify("runChanged")
                active = nil
            else
                -- the same dungeon again: the same run goes on
                if active.state == "DOOR_GRACE" then ns.RunBackAtDoor(active) else ns.NoteRunInstanceDoor(true) end
                ns.SyncAdventureRoster()
                return
            end
        elseif active then
            ns.SyncAdventureRoster()
            return
        end
        local mode = ns.Get("instanceRecord")
        -- 1.1.0: nothing is ever asked: an old "Ask on entry" records
        if mode == "ASK" then mode = "AUTO" end
        if mode == "AUTO" then
            -- (1.0: the party's minutes outside go in as its opening)
            local run = ns.StartAdventure(instName, true, ns.TakePartyLeadUp and ns.TakePartyLeadUp(), "door")
            if run then ns.Notify("runChanged", run) end
        end
    else
        -- A paused run stays put until you resume or end it. A ghost on its
        -- way back from the graveyard after a wipe has not left either.
        local ghost = ns.SafeBool(UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))
        local origin = active and ns.RunOrigin(active)
        if origin == "party" then
            -- 1.1.0: a loading screen (teleport, hearth, boat, battleground,
            -- /reload) never ends the party's run: its grace does
            return
        elseif origin == "door" and not active.paused and not ghost then
            if active.kind == "dungeon" or active.isRaid then
                ns.RunLeftDoor(active)
            else
                ns.EndAdventure("Left Instance")
            end
            ns.Notify("runChanged")
        elseif active and not ghost and not active.paused and active.kind == "dungeon" and origin == "hand" then
            -- 1.1.0: nothing is asked. A dungeon run begun by hand waits at
            -- the door like any dungeon run: back in time it goes on, else
            -- it closes where it was left and becomes a book if it is worthy
            active.origin = "door"
            ns.RunLeftDoor(active)
            ns.Notify("runChanged")
        end
    end
end

-- 1.1.0: a door run (a dungeon or raid night) cut by a logout or a
-- disconnect goes on when the player is back inside the same instance
-- within the door wait (as a run that left it alive does).
function ns.BackInSameInstance(saved, gap)
    if type(saved) ~= "table" or ns.RunOrigin(saved) ~= "door" then return false end
    if saved.kind ~= "dungeon" and saved.kind ~= "raid" and not saved.isRaid then return false end
    local kind, inside = ns.InstanceKind()
    if not inside or (kind ~= "dungeon" and kind ~= "raid") then return false end
    local name, id = ns.InstanceInfo()
    local same
    if id and saved.instanceID then same = id == saved.instanceID else same = name ~= nil and name == saved.instanceName end
    if not same then return false end
    local wait = ns.DoorWait and ns.DoorWait(saved) or ns.DOOR_GRACE or 600
    return (gap or 0) <= wait
end

local restoredThisSession = false
local function RestoreRunOnce()
    if restoredThisSession then return end
    restoredThisSession = true
    if not ns.RestoreSavedAdventure then return end
    ns.HandleRestoredRun(ns.RestoreSavedAdventure())
end

-- What the player is told (and what is judged) once a saved run is read
-- back; kept apart so the scenarios can replay a login.
function ns.HandleRestoredRun(result, run)
    local title = run and run.title or "Adventure"
    -- (the quill and any open page follow a run brought back after a
    -- reload or a quick reconnect)
    if (result == "resumed" or result == "paused") and ns.Notify then ns.Notify("runChanged") end
    if result == "resumed" and run and ns.RunOrigin(run) == "party" then
        ns.Debug("run", "a silent party run goes on after a reload: " .. tostring(title))
    elseif result == "resumed" then
        print("|cffffd100Retold|r |cff5cb85cStill recording|r |cffeceff1" .. title .. "|r |cff9aa5b4(restored after reload)|r")
    elseif result == "paused" then
        print("|cffffd100Retold|r |cffffb74dRecording paused|r |cffeceff1" .. title .. "|r |cff9aa5b4- type /retold resume to continue or /retold end to save it|r")
    elseif result == "interrupted" and run and ns.RunOrigin(run) == "party" then
        -- 1.1.0: a silent party run is closed where it was cut and judged
        -- without a question (nobody asked for it, nobody is asked)
        if ns.BookForEndedRun then ns.BookForEndedRun(run) end
        return
    elseif result == "interrupted" and ns.WriteForgottenRun and ns.WriteForgottenRun(run) then
        -- 0.8.3.1: away more than an hour, so the Stop was forgotten: the
        -- run is a book now and a note says so (Stories/BookOffer.lua)
        ns.Debug("run", "a forgotten recording became a book: " .. tostring(title))
    elseif result == "interrupted" then
        print("|cffffd100Retold|r |cffffb74dSaved your last run|r |cffeceff1" .. title .. "|r |cff9aa5b4(cut short by a logout or disconnect)|r")
        -- 1.1.0: judged for a book like any ended run (nothing is asked);
        -- a run that is not worthy waits in the Journal's Not bound
        if run and ns.BookForEndedRun then pcall(ns.BookForEndedRun, run) end
    elseif result == "elsewhere" then
        -- 0.8.3: another character's run is never continued here
        print("|cffffd100Retold|r |cff9aa5b4Saved|r |cffeceff1" .. tostring(run.char or "your other character") .. "|r|cff9aa5b4's run|r |cffeceff1" .. title .. "|r |cff9aa5b4(cut short when you changed characters). It waits in their Journal.|r")
    end
end

ns.On("PLAYER_LOGIN", function()
    ns.EnsureDB()
    ns.DebugReady()
    pcall(ns.RunClientCheck)
    ns.Debug("info", "login, version " .. tostring(ns.VERSION or "?"))
    -- Version banner, read from the toc's ## Version field (see Core.lua)
    print(string.format("|cffffd100Retold|r |cff69ccf0v%s|r |cff9aa5b4loaded - /retold to open|r", tostring(ns.VERSION or "?")))
    -- 0.6.4: skill users learn when the story rules changed
    local notice = ns.TemplateNotice and ns.TemplateNotice()
    if notice then print("|cffffd100Retold|r |cffffb74d" .. notice .. "|r") end
end)

-- 0.8.1: an open-world recording that is now inside a dungeon becomes
-- its run, also when the game said so only a moment after the loading
-- screen (seen: a run that walked into Blackfathom Deeps stayed an
-- open-world run). Asked again a few seconds after entering and on each
-- new zone; it only ever acts on an open-world run inside a dungeon.
local function SwitchIfInside(why)
    local active = ns.GetActiveAdventure()
    if not active or active.kind ~= "world" then return end
    if ns.InstanceKind() ~= "dungeon" then return end
    local instName, instID = ns.InstanceInfo()
    instName = instName or ns.SafeStr(GetRealZoneText())
    if instName and ns.RunOrigin(active) == "party" then
        PartyRunAtDoor(active, instName, instID)
        return
    end
    if instName and ns.SwitchRunToInstance(instName, instID) then
        ns.Debug("run", "switched late (" .. why .. ")")
        ns.SyncAdventureRoster()
        ns.Notify("runChanged", active)
        ns.Notify("runSwitched", active, "dungeon")
    end
end

ns.On("PLAYER_ENTERING_WORLD", function()
    -- Zone info is reliable here, so a saved run is restored at the first one
    RestoreRunOnce()
    CheckInstanceAdventureState()
    -- (what the game said on entering, for the debug log)
    local active = ns.GetActiveAdventure()
    ns.Debug("run", "entering: " .. tostring((ns.InstanceKind())) .. ", recording: " .. (active and tostring(active.kind) or "none"))
    if C_Timer and C_Timer.After then C_Timer.After(3, function() SwitchIfInside("a moment after entering") end) end
end)

ns.On("ZONE_CHANGED_NEW_AREA", function() SwitchIfInside("new zone") end)
-- (0.8.1 part 9: a run paused outside, or cut short by a logout, and
-- resumed inside a dungeon)
ns.SwitchRunIfInside = SwitchIfInside
ns.OnRun("resumed", function() SwitchIfInside("resumed inside") end)
-- (seen in the saved log: the zone outside Blackfathom Deeps has the
-- same name as the dungeon, so no new zone is told; a boss fight inside
-- is the last word)
ns.On("ENCOUNTER_START", function() SwitchIfInside("a boss fight") end)

ns.On("PLAYER_LOGOUT", function()
    ns.TouchActiveAdventure(true)
end)

ns.On("ZONE_CHANGED_NEW_AREA", function()
    ns.RequestScreenshot("newzone", ns.GetCurrentWhere())
end)

-- The copy's Status line reads level ups from the combat buffer
ns.On("PLAYER_LEVEL_UP", function(_, level)
    local newLevel = ns.SafeNum(level)
    if newLevel then
        local e = ns.PushLog(ns.logs.combat, ns.ColorText("reached level " .. newLevel, ns.COLORS.gold))
        if e then e.at = time() end
        ns.RequestScreenshot("levelup", "Reached Level " .. newLevel)
    end
end)

-- 0.7.0: your look on the live run, again at each boss start
ns.On("ENCOUNTER_START", function()
    if ns.CaptureRunLook then ns.CaptureRunLook() end
end)

-- =========================================================
-- Prompts: start recording when you enter a dungeon or raid (0.6.4; it
-- used to ask on group join), and the interrupted-run question after a
-- logout or disconnect. 0.8.3: they come as a note (Core/Messenger.lua,
-- UI/UI_Note.lua), each with a real no.
-- =========================================================
ns.RegisterMessage("dungeon", { head = "A dungeon", exempt = true,
    dontAsk = { label = "Don't ask about dungeons", key = "instanceRecord", value = "OFF",
        word = "dungeon questions", where = "Options > Notifications" } })
ns.RegisterMessage("welcomeBack", { head = "Cut short", exempt = true })
ns.RegisterMessage("runNotice", { head = "Still writing", switch = "runNotes" })
ns.RegisterMessage("finishRun", { head = "Still writing", switch = "finishAsk",
    dontAsk = { label = "Don't ask me this", key = "finishAsk", value = false,
        word = "questions about finishing the book", where = "Options > Notifications" } })

-- 1.1.0: no question any more (see OfferFinishRun below). Older notes follow:
-- up while a run records. Finish the book ends the run and writes its
-- book at once (no second question); Keep writing, no answer or Escape go
-- on recording. Asked once per run and reason.
ns.FINISH_ASK = { yes = "Finish the book", no = "Keep writing" }
local finishAsked, finishChosen = {}, {}   -- in memory only, by run id
function ns.FinishChosen(id) return id ~= nil and finishChosen[id] == true end
function ns.OfferFinishRun() return false end   -- 1.1.0: recording ends by itself, never by a question

-- (declinedInstance, the instance you said "Not now" to, is declared at
-- the top: it is not asked again until you enter a different instance or
-- leave your group.)

-- The question's words and its two choices, written once: the guide's
-- example note shows the same (UI_Guide.lua)
ns.DUNGEON_ASK = { yes = "Record", no = "Not now" }
function ns.DungeonAskSay(place)
    return "You stepped into |cffeceff1" .. tostring(place or "an instance") .. "|r. Write this run down?"
end

function ns.OfferInstanceStart(name, id)
    local key = tostring(id or name or "?")
    if declinedInstance and declinedInstance ~= key then declinedInstance = nil end
    if declinedInstance == key then return end
    -- after the loading screen, so the window is ready
    Later(2, function()
        if (ns.GetActiveAdventure()) or not InInstance() then return end
        local place = tostring(name or "an instance")
        ns.Ask({ kind = "dungeon",
            say = ns.DungeonAskSay(place),
            buttons = {
                { label = ns.DUNGEON_ASK.yes, fn = function()
                    if (ns.GetActiveAdventure()) or not InInstance() then return end
                    local current = ns.InstanceInfo() or name
                    local run = ns.StartAdventure(current, true, ns.TakePartyLeadUp and ns.TakePartyLeadUp(), "door")
                    if run then ns.Notify("runChanged", run) end
                end },
                { label = ns.DUNGEON_ASK.no, notNow = true, fn = function()
                    declinedInstance = key
                    if ns.DropPartyLeadUp then ns.DropPartyLeadUp() end
                end },
            },
            -- 0.8.3: a question that waited (a fight at the door) is let go
            -- if you already left or a run started meanwhile
            still = function() return InInstance() and not ns.GetActiveAdventure() end,
            -- (never shown: no "Not now", so this dungeon may be asked again)
            dropped = function() end })
    end)
end

-- 0.8.3: a cut-short run has a real no. Resume writing goes on with it;
-- Keep as it is leaves it ended where it stopped, in the Journal (it was
-- saved that way already, so no answer, a logout or Escape keep it too);
-- Discard deletes the run, its log and any book made from it at once, so
-- nothing is left on the shelf (one Discard is final: no second question).
function ns.OfferInterruptedRun(run)
    -- 1.1.0: no question. The cut-short run is already saved as ended in the
    -- Journal (it is judged for a book like any ended run); Resume and
    -- Discard are there.
    return false
end

do
    local wasGrouped = nil
    ns.On("PLAYER_ENTERING_WORLD", function()
        if wasGrouped == nil then wasGrouped = (IsInGroup and IsInGroup()) and true or false end
    end)
    ns.On({ "GROUP_ROSTER_UPDATE", "GROUP_JOINED" }, function()
        local grouped = (IsInGroup and IsInGroup()) and true or false
        -- leaving your group forgets a "Not now" on the instance prompt
        if not grouped and wasGrouped then
            declinedInstance = nil
            -- 1.0: the party broke up while a run with them records (outside;
            -- inside, leaving the dungeon asks)
            local active = ns.GetActiveAdventure()
            local _, inside = ns.InstanceKind()
            if active and not active.paused and not inside then
                local origin = ns.RunOrigin(active)
                if origin == "party" or origin == "door" then
                    -- 1.1.0: the party's run and a door run waiting outside
                    -- have their own grace (Recording/RunGrace.lua): a short
                    -- drop from the group ends nothing
                    ns.RunGraceTick()
                end
            end
        end
        wasGrouped = grouped
    end)
end
