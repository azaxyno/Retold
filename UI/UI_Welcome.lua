local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WELCOME (1.1.0; 1.4: the card alone). A new account gets the card
-- "Before You Set Out" (UI_Setup.lua: its choices, the privacy note and
-- link, Begin, and Not now), alone in the middle of the screen, once by
-- itself at login and from /retold welcome, /retold setup or any way into
-- the study while dormant (the author, 19 Dec). The account stays dormant
-- (Characters.lua: ns.Dormant) until Begin: nothing records or is sent.
-- Begin is the only yes; Not now, Escape and closing the card the real No.
-- Returning players keep the What's new letter and its Show me tour
-- (UI_News.lua). Build 6A: the guided walk (the letter over the game
-- world, the beats in the study, the example book) left for good.
--
--   Wf.active        true while the card shows
--   Wf.Start(opts)   opts.offer = it came by itself at login; opts.again =
--                    asked for; opts.test = a tester's replay (Begin keeps
--                    nothing). False in a fight (it then comes when the
--                    fight ends).
--   Wf.End(how)      "no" (Not now, Escape, the card closed), "fight",
--                    "begun" (Begin), "link" (the card's privacy link:
--                    Options > Privacy opens, still dormant)
--   Wf.OnEnd(fn)     fn(how) runs at every end
-- Nothing is printed. A fight that ended the login offer while still
-- dormant offers it again at the next login.
-- =========================================================
local Wf = { active = false, ends = {} }
UI.welcome = Wf

Wf.LOGIN_DELAY = 5    -- seconds after a login before the card comes by itself

function Wf.OnEnd(fn) table.insert(Wf.ends, fn) end

-- =========================================================
-- Start: the card
-- =========================================================
function Wf.Start(opts)
    opts = opts or {}
    ns.EnsureDB()
    if Wf.active then return true end
    -- (by itself at login: only in a quiet moment, never on top of a
    -- dungeon, a flight, a fight or a loading screen; it waits and asks again)
    if opts.offer then
        local may, why = ns.QuietMay("welcome", "offer")
        if not may then
            Wf.Defer(why)
            return false
        end
    end
    if InCombatLockdown and InCombatLockdown() then
        Wf.waiting = opts
        if not opts.offer then print("|cffffd100Retold|r The welcome opens when you leave combat.") end
        ns.Notify("loginHold")
        return false
    end
    Wf.waiting = nil
    if opts.offer then ns.MarkSetupShown() end
    -- (seen: a begun account is not offered it by itself again; a
    -- tester's replay keeps no saved data)
    if not opts.test then ns.MarkWelcomeTour() end
    -- (one helper at a time: the tour and the news step aside)
    if UI.guide and UI.guide.active and UI.guide.End then UI.guide.End("later") end
    if UI.news and UI.news:IsShown() then UI.news:Hide() end
    if UI.setup and UI.setup.frame:IsShown() then UI.setup.Close(true) end
    if UI.frame:IsShown() then UI.frame:Hide() end
    Wf.active, Wf.offer, Wf.again = true, opts.offer and true or nil, opts.again and true or nil
    -- (a tester's replay: Begin changes no saved data, see UI_Setup Finish)
    Wf.test = opts.test and true or nil
    Wf.cardOnly = true
    UI.setup.ShowCard(false)
    ns.Notify("loginHold")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("welcome", "the card alone (no guided welcome)") end
    ns.Debug("ui", "welcome card " .. (opts.offer and "offered at login" or "asked for"))
    return true
end

-- =========================================================
-- The end, every way
-- =========================================================
function Wf.End(how)
    if not Wf.active or Wf.ending then return false end
    Wf.ending = true
    local offer = Wf.offer
    if UI.setup and UI.setup.frame:IsShown() then UI.setup.Close(true) end
    for _, fn in ipairs(Wf.ends) do pcall(fn, how) end
    if how ~= "link" and UI.frame:IsShown() then UI.frame:Hide() end
    -- (a fight, or a study that would not open, cut the login offer short:
    -- it comes at the next login)
    if (how == "fight" or how == "failed") and offer then
        if ns.Dormant() then ns.MarkSetupShown(false) end
        ns.MarkWelcomeTour(false)
    end
    Wf.active, Wf.offer, Wf.again, Wf.test, Wf.ending, Wf.cardOnly = false, nil, nil, nil, nil, nil
    ns.Notify("loginHold")
    ns.Debug("ui", "welcome ended: " .. tostring(how) .. (ns.Dormant() and " (Retold stays dormant)" or ""))
    return true
end

ns.On("PLAYER_REGEN_DISABLED", function() if Wf.active then Wf.End("fight") end end)

-- =========================================================
-- At login: once, by itself, while the account is dormant
-- =========================================================
-- The welcome's own reasons to wait (the shared ones are Core/Quiet.lua):
-- inside an instance, on a flight, a memory showing, the away screen
ns.QuietGuard(function(context)
    if context ~= "welcome" then return nil end
    local _, inside = ns.InstanceKind()
    if inside then return "instance" end
    if UnitOnTaxi and ns.SafeBool(UnitOnTaxi("player")) then return "flight" end
    if ns.RecallShowing and ns.RecallShowing() then return "a memory" end
    if ns.AwayIsOpen and ns.AwayIsOpen() then return "away reading" end
end)

-- The reasons that end soon (a fight, a loading screen, the first seconds
-- after a login) keep the login notes back; the others (an instance, a
-- flight, a ghost) do not: notes would wait for hours.
local SHORT_WHY = { combat = true, loading = true, login = true, cinematic = true }
Wf.RETRY = 10   -- seconds between asking again

-- A welcome that waits for a quiet moment: asks again every few seconds
-- for as long as it is due
function Wf.Defer(why)
    why = tostring(why or "")
    ns.Debug("ui", "welcome waits: " .. why)
    if ns.SelfCheckNote then ns.SelfCheckNote("welcome waited", why) end
    local hold = SHORT_WHY[why] and true or false
    if Wf.offerWait ~= hold then
        Wf.offerWait = hold
        ns.Notify("loginHold")
    end
    if Wf.retrying or not (C_Timer and C_Timer.After) then return end
    Wf.retrying = true
    C_Timer.After(Wf.RETRY, function()
        Wf.retrying = nil
        Wf.OfferOnLogin()
    end)
end

function Wf.OfferOnLogin()
    ns.EnsureDB()
    Wf.offerWait = false
    local made = false
    if ns.WelcomeOfferDue() and not Wf.active then
        made = Wf.Start({ offer = true })
    end
    ns.Notify("loginHold")
    return made and true or false
end

ns.On({ "PLAYER_REGEN_ENABLED", "PLAYER_LOGIN" }, function(event)
    if event == "PLAYER_REGEN_ENABLED" then
        local w = Wf.waiting
        if w then
            Wf.waiting = nil
            -- (an offer that waited out a fight: only while it is still due)
            if not (w.offer and not ns.WelcomeOfferDue()) then Wf.Start(w) end
        end
    elseif C_Timer and C_Timer.After then
        ns.EnsureDB()
        Wf.offerWait = ns.WelcomeOfferDue()
        C_Timer.After(Wf.LOGIN_DELAY, function() Wf.OfferOnLogin() end)
    end
end)

-- What shows at login, in order: the welcome first and alone (while it
-- waits to be offered, waits out a fight, or is open, no note shows:
-- UI_Note), then the questions about a run, the news, the reminders.
function UI.LoginHold()
    local S = UI.setup
    return (Wf.active or Wf.offerWait or Wf.waiting or (S and (S.waiting or S.frame:IsShown()))) and true or false
end

-- =========================================================
-- The ways in (/retold welcome, /retold setup): the card; for a begun
-- account its Begin only keeps the ticks
-- =========================================================
function UI.StartWelcome(again)
    return Wf.Start({ again = again ~= false })
end
UI.StartGuide = UI.StartWelcome
function UI.ShowWelcome()
    return Wf.Start({ again = true })
end
