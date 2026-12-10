local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WELCOME (1.1.0): the whole first meeting, beat by beat.
--   beat 0   the letter over the game world (UI_WelcomeLetter.lua)
--   beats 1-3  the study (the welcome ribbon, the quill and the example
--            book, the fire)
--   beat 4   the final card over the study, "Before You Set Out"
--            (UI_Setup.lua), with Begin My Chronicle
-- The account stays dormant through all of it (Characters.lua:
-- ns.Dormant): nothing records or is sent until Begin. The study opens
-- only through the welcome (Wf.opening, UI_Window.lua: Retold_Open).
--
-- The contract (packages of the welcome fit through it):
--   Wf.active        true from the letter until End
--   Wf.beat          0 | 1 | 2 | "book" | "tale" | 3 | 4
--   Wf.Start(opts)   opts.offer = it came by itself at login; opts.again =
--                    asked for. Shows the letter. False in a fight (it then
--                    comes when the fight ends).
--   Wf.Enter()       the letter's crack is done: the study opens, beat 1
--   Wf.Go(beat)      to a beat (1, 2, 3, 4)
--   Wf.End(how)      "no" (Not now, Escape, the window or card closed),
--                    "fight", "begun" (Begin), "link" (the card's privacy
--                    link: Options > Privacy opens, still dormant)
--   Wf.OnEnd(fn)     fn(how) runs at every end (a beat's own tidying)
--   Wf.Beat(n, def)  a beat's own show and hide: def.show(), def.hide()
-- Every end: the letter, the card, the cover and every beat's pieces go,
-- and the study closes (but for "link"). Nothing is printed. A fight
-- that ended the login offer while still dormant offers it again at the
-- next login. Begin is the only yes.
--
-- Beats 1 to 3 (the second half of this file): the ribbon at the foot of
-- the study, the quill under a spot of light and the party's line, the
-- example book open at the party facing Chapter 1 with a caption under
-- it, then the same book as its two-page tale (the short version, to
-- read just the summary) with its own caption, then the tale back to
-- the shelf and a memory rising from the fire.
-- =========================================================
local Wf = { active = false, beat = nil, beats = {}, ends = {} }
UI.welcome = Wf

local L = UI.welcomeLetter
local A = UI.onbAnim
local R = UI.room

Wf.LOGIN_DELAY = 5    -- seconds after a login before the letter comes by itself
Wf.COVER = 0.55       -- how dark the cover lies over the room

-- =========================================================
-- The cover: over the whole room, catching the mouse, so no object in
-- the study can be clicked during the welcome. Flat: one dark sheet.
-- =========================================================
local host = R.frame or UI.frame
local cover = CreateFrame("Frame", nil, host)
cover:SetAllPoints(host)
cover:SetFrameLevel((UI.frame:GetFrameLevel() or 40) + 100)
cover:EnableMouse(true)
if cover.SetClipsChildren then pcall(cover.SetClipsChildren, cover, true) end
cover.flat = cover:CreateTexture(nil, "BACKGROUND")
cover.flat:SetAllPoints(cover)
cover.flat:SetColorTexture(0, 0, 0, Wf.COVER)
cover:Hide()
Wf.cover = cover

-- look: "flat" (dark), "clear" (nothing seen, the mouse still caught)
function Wf.Cover(look)
    if not look then cover:Hide() return end
    cover.flat:SetShown(look == "flat")
    cover:Show()
end

function Wf.Beat(n, def) Wf.beats[n] = def end
function Wf.OnEnd(fn) table.insert(Wf.ends, fn) end

-- Every Not now of the welcome (the letter's, the beats', the corner's)
-- says what it does for this account: dormant, it keeps Retold off;
-- begun, it only closes the welcome
Wf.notNows = {}
function Wf.SyncNotNow()
    local tip = ns.Dormant() and Wf.WORDS.notNowTip or Wf.WORDS.closeTip
    if L and L.notNow then L.notNow.tipText = tip end
    for _, l in ipairs(Wf.notNows) do l.tipText = tip end
    return tip
end

local function HideBeats()
    for _, def in pairs(Wf.beats) do
        if def.hide then pcall(def.hide) end
    end
end

-- Escape in the study: the welcome's No. It runs before every other step
-- back (the book's own too): Start puts it first.
local function OnEscape()
    if Wf.active then
        Wf.End("no")
        return true
    end
end
local function EscapeFirst()
    local steps = UI.escapeSteps
    if type(steps) ~= "table" then return end
    for i = #steps, 1, -1 do
        if steps[i] == OnEscape then table.remove(steps, i) end
    end
    table.insert(steps, 1, OnEscape)
end

-- =========================================================
-- Start and the letter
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
    Wf.SyncNotNow()
    -- (one helper at a time: the tour and the news step aside)
    if UI.guide and UI.guide.active and UI.guide.End then UI.guide.End("later") end
    if UI.news and UI.news:IsShown() then UI.news:Hide() end
    if UI.setup and UI.setup.frame:IsShown() then UI.setup.Close(true) end
    if UI.frame:IsShown() then UI.frame:Hide() end
    EscapeFirst()
    Wf.active, Wf.beat, Wf.offer, Wf.again = true, 0, opts.offer and true or nil, opts.again and true or nil
    -- (a tester's replay: Begin changes no saved data, see UI_Setup Finish)
    Wf.test = opts.test and true or nil
    L.Show(Wf.Enter, function() Wf.End("no") end)
    ns.Notify("loginHold")
    ns.Debug("ui", "welcome " .. (opts.offer and "offered at login" or "asked for"))
    return true
end

-- The letter is open: the study, then beat 1
function Wf.Enter()
    if not Wf.active then return end
    Wf.opening = true
    local ok, err = pcall(Retold_Open, "", "BOOK")
    Wf.opening = nil
    if not ok then ns.Debug("error", "welcome: the study did not open: " .. tostring(err)) end
    -- (a study that did not open is no answer from the player: an offer
    -- that was never really seen comes again at the next login)
    if not UI.frame:IsShown() then return Wf.End("failed") end
    Wf.Go(1)
end

function Wf.Go(beat)
    if not Wf.active then return false end
    -- (each step has its number: a timer of an earlier one does nothing)
    Wf.step = (Wf.step or 0) + 1
    Wf.next = beat
    HideBeats()
    Wf.next = nil
    local def = Wf.beats[beat]
    if beat == 4 or not def then
        Wf.beat = 4
        Wf.Cover("flat")
        UI.setup.ShowCard(true)
        ns.SelfCheckSeen("welcome", "the final card over the study")
        return true
    end
    Wf.beat = beat
    Wf.Cover("clear")
    def.show()
    return true
end

-- =========================================================
-- The end, every way
-- =========================================================
function Wf.End(how)
    if not Wf.active or Wf.ending then return false end
    Wf.ending = true
    Wf.step = (Wf.step or 0) + 1
    local offer = Wf.offer
    L.Hide()
    HideBeats()
    Wf.Cover(nil)
    if UI.setup and UI.setup.frame:IsShown() then UI.setup.Close(true) end
    for _, fn in ipairs(Wf.ends) do pcall(fn, how) end
    if how ~= "link" and UI.frame:IsShown() then UI.frame:Hide() end
    -- (a fight, or a study that would not open, cut the login offer short:
    -- it comes at the next login)
    if (how == "fight" or how == "failed") and offer then
        if ns.Dormant() then ns.MarkSetupShown(false) end
        ns.MarkWelcomeTour(false)
    end
    Wf.active, Wf.beat, Wf.offer, Wf.again, Wf.test, Wf.ending = false, nil, nil, nil, nil, nil
    ns.Notify("loginHold")
    ns.Debug("ui", "welcome ended: " .. tostring(how) .. (ns.Dormant() and " (Retold stays dormant)" or ""))
    return true
end

UI.frame:HookScript("OnHide", function()
    if Wf.active and not Wf.ending and Wf.beat ~= 0 then Wf.End("no") end
end)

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
-- The ways in (Options > About, /retold welcome, the news): the whole
-- welcome from the letter; for a begun account the card's Begin only
-- keeps the ticks
-- =========================================================
function UI.StartWelcome(again)
    return Wf.Start({ again = again ~= false })
end
UI.StartGuide = UI.StartWelcome
function UI.ShowWelcome()
    return Wf.Start({ again = true })
end
