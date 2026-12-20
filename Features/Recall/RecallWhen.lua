local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES FROM OLD BOOKS (1.1.0): when one shows
-- The engine (Recall.lua) can make a memory; this file decides the
-- moments to ask for one. It only watches and asks: ns.RecallShow says
-- yes or no (the switch, the pace, the day's cap, the quiet reasons).
--
--   campfire  the buff that arrives after about a minute of sitting at a
--             fire (RECALL.when.fireNames / fireIds; ids from a real save).
--             If the buff cannot be read, or has another
--             name: the player's own campfire cast and then standing
--             still for a minute. One memory a rest.
--   flight    20 seconds on the wing (PLAYER_CONTROL_LOST / GAINED
--             bracket it, no polling). The short form. Landing, or a
--             fight, cuts a showing one.
--   reunion   the "met again" note has gone, 30 seconds later: a memory of
--             a book shared with that person.
--
-- It also adds the reasons a memory waits (RECALL "quiet guards": an
-- instance, typing, the game's own windows, a cinematic, being AFK). The
-- reasons that belong to our own windows are in UI/UI_RecallGuards.lua.
--
--   ns.recallWhen.Ask(trigger, opts)  the one way these three ask (it asks
--   only while a screen listens to "recall", so no memory is spent unseen)
--   Tells: ns.Notify("recall", "hide", "cut", key) when a showing memory is
--   cut short here (the screen fades it and reports nothing more).
--   Tells: ns.Notify("campfire", true, source) when a rest at a fire begins
--   (the buff, or the player's own fire and a minute still) and
--   ns.Notify("campfire", false) when the buff goes, whether memories are
--   on or not: the one campfire watch, also heard by the companions'
--   "by the fire" moment (Features/People/MetEvents.lua).
-- Nothing is recorded here, nothing is sent. It never touches the UI.
-- =========================================================
local RECALL = ns.RECALL
local WHEN = RECALL.when

local W = { fireSeen = false, token = { fire = 0, flight = 0, reunion = 0 } }
ns.recallWhen = W

local function Clock() return GetTime and GetTime() or 0 end
local function After(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) end
end
local function InFight()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player"))) or false
end

-- Why it stays silent for good this moment (retrying would change nothing)
local FINAL = { off = true, quiet = true, dry = true, cap = true, gap = true, ["no books"] = true, ["no words"] = true }
WHEN.retries, WHEN.retryEvery = 2, 20

-- ---------------------------------------------------------
-- (1.4, Recall 2.0, A-Q10, noticed 643) what each moment came to, this
-- session, kept in the self-check so one play session and a logout tell
-- whether memories were rarely asked for or asked and silent:
--   per trigger: came (the moment itself), asks (the engine asked, retries
--   too), shown, dry (nothing left to tell) and every other answer by its
--   word (off, quiet, cap, gap, window, typing, instance, no screen ...).
-- One line in the session report ("found memory moments: ..."): counts
-- and words only, never a name or a word of a memory.
-- ---------------------------------------------------------
W.counts = {}
local ORDER = { "campfire", "flight", "reunion" }
function W.CountText()
    local parts = {}
    for _, t in ipairs(ORDER) do
        local c = W.counts[t]
        if c then
            local why, keys = {}, {}
            for k in pairs(c.why) do keys[#keys + 1] = k end
            table.sort(keys)
            for _, k in ipairs(keys) do why[#why + 1] = k .. "=" .. c.why[k] end
            parts[#parts + 1] = string.format("%s came=%d asks=%d shown=%d dry=%d%s", t, c.came, c.asks, c.shown, c.dry,
                #why > 0 and (" (" .. table.concat(why, " ") .. ")") or "")
        end
    end
    return #parts > 0 and table.concat(parts, "; ") or "none"
end
function W.Count(trigger, what, why)
    if trigger ~= "campfire" and trigger ~= "flight" and trigger ~= "reunion" then return end
    local c = W.counts[trigger]
    if not c then c = { came = 0, asks = 0, shown = 0, dry = 0, why = {} } W.counts[trigger] = c end
    if what == "why" then
        if why == "dry" then c.dry = c.dry + 1
        elseif why then c.why[tostring(why)] = (c.why[tostring(why)] or 0) + 1 end
    else
        c[what] = (c[what] or 0) + 1
    end
    if ns.SelfCheckNote then ns.SelfCheckNote("memory moments", W.CountText()) end
end

-- ---------------------------------------------------------
-- Asking, and cutting one short
-- ---------------------------------------------------------
-- (what is showing now, so a fight or a landing can cut it)
function W.Ask(trigger, opts, tries)
    -- with no screen to show it, a memory would be spent unseen (it
    -- rests for weeks after): the moment is only noted
    local screens = ns.listeners and ns.listeners.recall
    W.Count(trigger, "asks")
    if not screens or #screens == 0 then
        W.Count(trigger, "why", "no screen")
        W.last = { trigger = trigger, shown = false, why = "no screen", at = time and time() or 0 }
        ns.Debug("recall", trigger .. ": the moment came (no screen yet)")
        return nil, "no screen"
    end
    local m, why = ns.RecallShow(trigger, opts)
    W.last = { trigger = trigger, shown = m and true or false, why = why, at = time and time() or 0 }
    if m then
        W.Count(trigger, "shown")
        W.showing = { key = m.key, trigger = trigger, at = Clock(), hold = WHEN.hold[trigger] or 20 }
        ns.Debug("recall", trigger .. ": shown (" .. tostring(m.kind) .. ")")
        return m
    end
    W.Count(trigger, "why", why or "?")
    ns.Debug("recall", trigger .. ": " .. tostring(why))
    -- a passing reason (a window, typing ...): a couple more tries
    tries = (tries or 0) + 1
    if why and not FINAL[why] and tries <= WHEN.retries then
        if trigger == "flight" then ns.Debug("recall", "flight: retry " .. tries .. " (" .. tostring(why) .. ")") end
        local token = W.token[trigger == "flight" and "flight" or trigger == "reunion" and "reunion" or "fire"]
        After(WHEN.retryEvery, function()
            if W.token[trigger == "flight" and "flight" or trigger == "reunion" and "reunion" or "fire"] == token then
                W.Ask(trigger, opts, tries)
            end
        end)
    end
    return nil, why
end

-- True while a memory is on screen (for the welcome and others that would
-- come over it)
function ns.RecallShowing()
    local s = W.showing
    return s and Clock() - s.at < s.hold and true or false
end

-- A memory that is still showing is cut: faded at once, reported as "cut"
function W.Cut(trigger)
    local s = W.showing
    if not s or (trigger and s.trigger ~= trigger) then return false end
    W.showing = nil
    if Clock() - s.at >= s.hold then return false end
    ns.RecallOutcome(s.key, "cut")
    ns.Notify("recall", "hide", "cut", s.key, trigger == nil and 0 or nil)
    return true
end

-- ---------------------------------------------------------
-- The campfire
-- ---------------------------------------------------------
local fireNames, fireIds
local function FireSets()
    fireNames, fireIds = {}, {}
    for _, n in ipairs(WHEN.fireNames or {}) do fireNames[tostring(n):lower()] = true end
    for _, id in ipairs(WHEN.fireIds or {}) do fireIds[id] = true end
end

-- (the lists are read once; after a change to them: W.Relist())
function W.Relist() fireNames, fireIds = nil, nil end

-- Is the campfire's buff on the player? true / false, or nil when the
-- buffs cannot be read at all
function W.FireBuff()
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return nil end
    if not fireNames then FireSets() end
    for i = 1, 60 do
        local ok, a = pcall(get, "player", i, "HELPFUL")
        if not ok then return nil end
        if not a then return false end
        local id = ns.SafeNum(ns.SafeField(a, "spellId"))
        local name = ns.SafeStr(ns.SafeField(a, "name"))
        if (id and fireIds[id]) or (name and fireNames[name:lower()]) then return true end
    end
    return false
end

-- A rest begins: one try (a few more if only a window was in the way)
function W.Campfire(source)
    if W.fireLock and Clock() - W.fireLock < WHEN.fireLock then
        W.Count("campfire", "why", "one a rest")
        return false
    end
    W.fireLock = Clock()
    W.token.fire = W.token.fire + 1
    local token = W.token.fire
    ns.Debug("recall", "campfire: " .. tostring(source))
    After(WHEN.settle, function()
        if W.token.fire == token then W.Ask("campfire") end
    end)
    return true
end

ns.On("UNIT_AURA", function(_, unit)
    if unit ~= "player" or InFight() then return end
    local on = W.FireBuff()
    if on == nil then return end
    if on and not W.fireSeen then
        W.fireSeen = true
        ns.Notify("campfire", true, "buff")
        W.Count("campfire", "came")
        if ns.Get("recall") then W.Campfire("buff") else W.Count("campfire", "why", "off") end
    elseif on == false and W.fireSeen then
        -- the rest is over; the next fire is a new rest
        W.fireSeen, W.fireLock = false, nil
        ns.Notify("campfire", false)
    end
end)
-- (a buff already there at login is no new rest)
ns.On("PLAYER_ENTERING_WORLD", function()
    if ns.recall and ns.recall.State then ns.recall.State() end   -- (stamps when Retold first saw the character)
    if W.FireBuff() then W.fireSeen = true end
end)

-- The fallback: the player's own fire, then a minute standing still
local function Here()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local okM, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = okM and ns.SafeNum(map) or nil
    if not map then return nil end
    local okP, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not okP or not pos or not pos.GetXY then return nil end
    local okX, x, y = pcall(pos.GetXY, pos)
    x, y = okX and ns.SafeNum(x) or nil, okX and ns.SafeNum(y) or nil
    if not (x and y) then return nil end
    return { map = map, x = x, y = y }
end
local function Still(a, b)
    return a and b and a.map == b.map and math.abs(a.x - b.x) < (WHEN.stillDelta or 0.0006) and math.abs(a.y - b.y) < (WHEN.stillDelta or 0.0006)
end

local castNames
local function IsFireCast(spellId)
    if spellId and WHEN.castIds[spellId] then return true end
    if not spellId then return false end
    local name
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellId)
        name = ok and ns.SafeStr(n) or nil
    end
    if not name then return false end
    if not castNames then
        castNames = {}
        for _, n in ipairs(WHEN.castNames) do castNames[n] = true end
    end
    return castNames[name:lower()] == true
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellId)
    if unit ~= "player" then return end
    if not IsFireCast(ns.SafeNum(spellId)) then return end
    W.token.cast = (W.token.cast or 0) + 1
    local token, from = W.token.cast, Here()
    After(WHEN.fireStill, function()
        if W.token.cast ~= token then return end
        -- the buff route may have been first: one memory a rest
        if Still(from, Here()) then
            ns.Notify("campfire", true, "fire lit, still")
            W.Count("campfire", "came")
            if ns.Get("recall") then W.Campfire("fire lit, still") else W.Count("campfire", "why", "off") end
        end
    end)
end)

-- ---------------------------------------------------------
-- A flight
-- ---------------------------------------------------------
local function OnTaxi()
    return UnitOnTaxi and ns.SafeBool(UnitOnTaxi("player")) or false
end

ns.On("PLAYER_CONTROL_LOST", function()
    W.token.flight = W.token.flight + 1
    local token = W.token.flight
    ns.Debug("recall", "flight: control lost")
    local off = not ns.Get("recall") or not ns.Get("recallFlight")
    After(WHEN.flightAfter, function()
        if W.token.flight ~= token then return end
        local taxi = OnTaxi()
        ns.Debug("recall", "flight: " .. tostring(WHEN.flightAfter) .. "s check taxi=" .. tostring(taxi))
        if not taxi then return end
        W.Count("flight", "came")
        if off then W.Count("flight", "why", "off") return end
        W.Ask("flight", { short = true })
    end)
end)
ns.On("PLAYER_CONTROL_GAINED", function()
    W.token.flight = W.token.flight + 1
    W.Cut("flight")
end)

-- ---------------------------------------------------------
-- Together again
-- ---------------------------------------------------------
-- (1.4, Recall 2.0, A-Q9, noticed 641) the crossing itself asks, whether
-- or not the "Met again" note is switched on (MetEvents.lua says
-- "friendCrossed" for a kept companion who shares a book, then the note).
-- The note's own signal asks only for the tester command.
local function Reunion(who, test)
    W.token.reunion = W.token.reunion + 1
    local token = W.token.reunion
    if not who or who == "" then return end
    W.Count("reunion", "came")
    if not ns.Get("recall") or not ns.Get("recallReunion") then W.Count("reunion", "why", "off") return end
    After(WHEN.reunionAfter, function()
        if W.token.reunion == token then W.Ask("reunion", { person = who, test = test }) end
    end)
end
ns.Listen("friendCrossed", function(_, who) Reunion(who) end)
ns.Listen("metAgain", function(_, _, _, who)
    if not W.testNext then return end      -- (set only by the tester command)
    W.testNext = nil
    Reunion(who, true)
end)

-- A fight cuts a memory that is still showing
ns.On("PLAYER_REGEN_DISABLED", function() W.Cut() end)

-- ---------------------------------------------------------
-- The reasons it waits (recall only; the shared ones are Core/Quiet.lua)
-- ---------------------------------------------------------
local function Mine(fn)
    ns.QuietGuard(function(context, trigger)
        if context == "recall" and trigger ~= "preview" then return fn(trigger) end
    end)
end

Mine(function()
    local _, inside = ns.InstanceKind()
    if inside then return "instance" end
end)
Mine(function()
    if UnitIsAFK and ns.SafeBool(UnitIsAFK("player")) then return "afk" end
end)
-- typing in the chat, or in any box
function W.Typing()
    if ChatEdit_GetActiveWindow then
        local ok, box = pcall(ChatEdit_GetActiveWindow)
        if ok and box then return true end
    end
    if GetCurrentKeyBoardFocus then
        local ok, focus = pcall(GetCurrentKeyBoardFocus)
        if ok and focus then return true end
    end
    return false
end
Mine(function()
    if W.Typing() then return "typing" end
end)
Mine(function(trigger)
    -- the game's own windows: a shop, a talk, the mail, the map, the menu ...
    -- (a flight is often flown with the map open: the map does not stop it;
    -- the screens stand above it)
    local g = _G
    for _, name in ipairs(WHEN.windows) do
        local f = g[name]
        if not (trigger == "flight" and name == "WorldMapFrame") and type(f) == "table" and f.IsShown then
            local ok, shown = pcall(f.IsShown, f)
            if ok and shown then return "window" end
        end
    end
end)
