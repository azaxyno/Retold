local ADDON_NAME, ns = ...

-- =========================================================
-- QUIET TIME (1.1.0)
-- One list of reasons not to show something by itself right now. Every
-- feature that opens or shows something unasked (reading by the fire
-- while you're away, a memory from an old book) asks here first, and
-- adds its own reasons here, so no feature has to know another.
--
--   ns.QuietGuard(fn)               fn(context, trigger) returns a word
--                                   (why not) or nil
--   ns.QuietMay(context, trigger)   true, or false and the word
--
-- context: who asks ("away", "recall"). trigger: what set it off
-- ("example" for a look the player asked for, "campfire", "flight" ...).
-- A guard that is only one feature's own checks the context word.
-- Shared by all: a fight (and a few seconds after one), being dead or a
-- ghost, a loading screen, the first moments after a login, a cinematic. It reads the game's state and saves nothing.
-- =========================================================
local AFTER_FIGHT = 8       -- seconds of quiet after a fight ends
local AFTER_LOADING = 3     -- and after a loading screen
local AFTER_LOGIN = 15      -- and after the first way into the world (a login)
ns.QUIET_AFTER_FIGHT, ns.QUIET_AFTER_LOADING, ns.QUIET_AFTER_LOGIN = AFTER_FIGHT, AFTER_LOADING, AFTER_LOGIN

local guards = {}
local Q = { loading = false }

local function Clock()
    return GetTime and GetTime() or 0
end

function ns.QuietGuard(fn)
    if type(fn) == "function" then table.insert(guards, fn) end
end

function ns.QuietMay(context, trigger)
    for _, fn in ipairs(guards) do
        local ok, why = pcall(fn, context, trigger)
        if ok and why then return false, why end
    end
    return true
end

-- ---------------------------------------------------------
-- The shared reasons
-- ---------------------------------------------------------
ns.QuietGuard(function()
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player"))) then
        return "combat"
    end
    if Q.foughtAt and Clock() - Q.foughtAt < AFTER_FIGHT then return "combat" end
end)
ns.QuietGuard(function()
    if UnitIsDeadOrGhost and ns.SafeBool(UnitIsDeadOrGhost("player")) then return "dead" end
end)
ns.QuietGuard(function()
    if Q.loading then return "loading" end
    if Q.loadedAt and Clock() - Q.loadedAt < AFTER_LOADING then return "loading" end
end)

ns.QuietGuard(function()
    if Q.enteredAt and Clock() - Q.enteredAt < AFTER_LOGIN then return "login" end
end)
ns.QuietGuard(function()
    if InCinematic and ns.SafeBool(InCinematic()) then return "cinematic" end
end)

ns.On("PLAYER_ENTERING_WORLD", function() if not Q.enteredAt then Q.enteredAt = Clock() end end)
ns.On("PLAYER_REGEN_ENABLED", function() Q.foughtAt = Clock() end)
ns.On("LOADING_SCREEN_ENABLED", function() Q.loading = true end)
ns.On("LOADING_SCREEN_DISABLED", function() Q.loading, Q.loadedAt = false, Clock() end)
