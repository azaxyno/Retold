local ADDON_NAME, ns = ...

-- =========================================================
-- The detailed combat log (0.8.2). Off by default (Options > Recording >
-- Detailed combat log, offered once on the setup letter).
--
-- The modern client has long refused COMBAT_LOG_EVENT_UNFILTERED to
-- addons (the "blocked from an action" popup), so Retold never
-- touched it. This switch is the one exception, to find out whether
-- Forever lets it through now: the event is registered only while the
-- switch is on AND a run records, on the router's own switch frame
-- (ns.EventSwitch in Game.lua), so a refusal never reaches the other
-- events. If the game blocks Retold while it is on, the switch
-- turns itself off, the player is told once in chat, and the session
-- report says so ("seen combat log: ...").
--
-- What it reads: PARTY_KILL only (a party member or you landed a killing
-- blow), the killer's name through ns.SafeStr. Names the client hides
-- are skipped and counted, never guessed. It feeds ns.FightNoteBlow
-- (FightTracker): "killing blows: Thal 3, Mira 1" on the fight's line,
-- the run's tally (run.blows) for the Full Log header and the map.
-- =========================================================
local EVENT = "COMBAT_LOG_EVENT_UNFILTERED"
local band = bit and bit.band
local TYPE_PLAYER = 0x00000400        -- COMBATLOG_OBJECT_TYPE_PLAYER
local OURS = 0x00000007               -- AFFILIATION_MINE | PARTY | RAID

local L = { on = false, at = 0, events = 0, blows = 0, hidden = 0 }
ns.combatLogState = L

-- 0.8.1 (before the upload): Forever blocks the combat log (the game's
-- "blocked from an action" popup the moment a run started with the switch
-- on). The switch is retired: no tick on the setup letter, no row in
-- Options, no offer in a note, and the event is never registered,
-- whatever the saved setting says. The code stays for a client that lets
-- it through; false here brings it all back.
ns.combatLogRetired = true

local function Seen(value) if ns.SelfCheckSeen then ns.SelfCheckSeen("combat log", value) end end
local function Now() return GetTime and GetTime() or 0 end

local function Recording()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    return run and not run.paused
end

local Sync
local function OnLog()
    -- (only while a run records: a run that ended or paused some way the
    -- hooks below missed lets the log go at its next event)
    if not Recording() then Sync() return end
    if not CombatLogGetCurrentEventInfo then return end
    local ok, _, sub, _, _, srcName, srcFlags = pcall(CombatLogGetCurrentEventInfo)
    if not ok then return end
    L.events = L.events + 1
    if L.events == 1 then
        Seen("events arrive")
        ns.Debug("info", "combat log: the first event arrived")
    end
    if ns.SafeStr(sub) ~= "PARTY_KILL" then return end
    local who = ns.SafeStr(srcName)
    if not who then
        L.hidden = L.hidden + 1
        Seen("a killer's name was hidden")
        return
    end
    local flags = ns.SafeNum(srcFlags)
    if flags and band then
        if band(flags, TYPE_PLAYER) == 0 or band(flags, OURS) == 0 then return end
    end
    who = ns.StripRealm(who) or who
    L.blows = L.blows + 1
    if L.blows == 1 then Seen("killing blows read") end
    ns.FightNoteBlow(who)
end

-- Registers the combat log when the switch is on and a run records, and
-- lets it go otherwise
function Sync()
    local want = not ns.combatLogRetired and ns.Get("combatLog") == true and Recording() and true or false
    if want == L.on then return end
    L.on = want
    L.at = Now()
    local got = ns.EventSwitch(EVENT, OnLog, want)
    if want then
        Seen(got and "registered" or "refused")
        ns.Debug("info", "combat log: " .. (got and "registered" or "the game refused it"))
        if not got then
            -- the game said no: the switch goes off and the player is told
            -- once (as when it blocks the addon), so it is not tried again
            L.on = false
            ns.Set("combatLog", false)
            if not L.told then
                L.told = true
                print("|cffffd100Retold|r The game did not let Retold read the combat log, so the detailed combat log is off again. Everything else keeps recording as before.")
            end
        end
    else
        ns.Debug("info", "combat log: let go (" .. L.events .. " events, " .. L.blows .. " killing blows, " .. L.hidden .. " hidden)")
    end
end
ns.SyncCombatLog = Sync

ns.Listen("setting", function(key) if key == "combatLog" then Sync() end end)
ns.OnRun("started", Sync)
ns.OnRun("resumed", Sync)
ns.OnRun("ended", function() Sync() end)
-- (pause, resume, /rp wipe and a short empty run that is not kept)
ns.Listen("runChanged", function() Sync() end)
ns.On("PLAYER_LOGIN", function() Sync() end)
-- A run kept through a /reload is live again only once Events.lua (loaded
-- earlier, so its handler runs first) has read it back at the first
-- PLAYER_ENTERING_WORLD; the "restore" hook comes before that
ns.On("PLAYER_ENTERING_WORLD", function() Sync() end)

-- A note offers the switch once, ever (ns.SuggestOnce, Core/Messenger.lua):
-- a little while into a dungeon run, out of combat, while it is off
if ns.RegisterMessage then ns.RegisterMessage("combatLog", { head = "Killing blows" }) end
local function Offer()
    if ns.combatLogRetired or not ns.SuggestOnce or ns.Get("combatLog") == true or not Recording() then return end
    if InCombatLockdown and InCombatLockdown() then
        if C_Timer and C_Timer.After then C_Timer.After(30, Offer) end
        return
    end
    ns.SuggestOnce("combatLog", { kind = "combatLog",
        say = "Note who lands each killing blow? This reads the game's combat log while you record. If your game blocks it, it turns itself off again.",
        box = "|cffffd100Retold|r Turn on the detailed combat log? While you record it notes who lands each killing blow, for your story and its map. If the game blocks it, it turns itself off again. (Options > Recording)",
        buttons = {
            { label = "Yes, note them", fn = function() ns.Set("combatLog", true) end },
            { label = "Not now", notNow = true },
        } })
end
ns.CombatLogOffer = Offer
ns.OnRun("started", function(run)
    if ns.combatLogRetired or type(run) ~= "table" or run.kind == "world" or ns.Get("combatLog") == true or not ns.SuggestOnce then return end
    if C_Timer and C_Timer.After then C_Timer.After(45, Offer) end
end)

-- The game blocked or forbade one of Retold's calls. While the
-- combat log is on it is the likely cause, so it goes off at once and the
-- player is told.
ns.On({ "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED" }, function(event, addon, fn)
    if ns.SafeStr(addon) ~= ADDON_NAME then return end
    fn = ns.SafeStr(fn) or "?"
    local verb = event == "ADDON_ACTION_FORBIDDEN" and "forbade" or "blocked"
    -- (Debug.lua counts and logs the block itself; this says whether the
    -- combat log was on)
    Seen((L.on and "on, " or "off, ") .. verb .. " " .. fn)
    if L.on then
        ns.Set("combatLog", false)
        if not L.told then
            L.told = true
            print("|cffffd100Retold|r The game blocked the detailed combat log, so it is off again. Everything else keeps recording as before.")
        end
    end
end)

-- The Full Log's header: "Killing blows: Thal 12, Mira 4" for the run
ns.RegisterLogHeader(22, function(adv)
    if type(adv.blows) ~= "table" or not ns.LogOn("fights") then return nil end
    local order = {}
    for who in pairs(adv.blows) do order[#order + 1] = who end
    local text = ns.FightBlowText(adv.blows, order)
    if not text then return nil end
    return { "K" .. text:sub(2) }
end)

-- 0.8.1: does Forever still send the old "You have slain X!" chat line?
-- (CHAT_MSG_COMBAT_HOSTILE_DEATH: no popup, nothing kept.) Only the
-- session report says so, to plan "who finished each foe" without the
-- combat log: "seen slain message: arrives", and whether it named your
-- own kill. Nothing of the message is stored here (1.0: LastBlow.lua
-- reads your own kill of a boss or a named foe from it).
do
    local P = { n = 0 }
    ns.slainProbe = P
    ns.On("CHAT_MSG_COMBAT_HOSTILE_DEATH", function(_, msg)
        P.n = P.n + 1
        local text = ns.SafeStr(msg) or ""
        if P.n == 1 then
            if ns.SelfCheckSeen then ns.SelfCheckSeen("slain message", "arrives") end
            ns.Debug("info", "slain message: the game sends it")
        end
        local own = text:find("^You ") ~= nil
        if own and not P.own then
            P.own = true
            if ns.SelfCheckSeen then ns.SelfCheckSeen("slain message", "names your own kill") end
        elseif not own and not P.other then
            P.other = true
            if ns.SelfCheckSeen then ns.SelfCheckSeen("slain message", "a death without a killer") end
        end
    end)
end
