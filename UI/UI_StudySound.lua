local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE NEW STUDY'S SOUNDS (1.4, fix round 1).
-- The fire's crackle, and the rain's patter while it rains at the window,
-- play while the study shows: they start when it shows, stop when the
-- window closes or a place (the open book, a tab's page) covers the study,
-- and follow the window's weather while the study stays open (the sky looks
-- again every 20 seconds, and a tester's or Options' weather at once).
-- They obey the Room sound switch (`roomSound`) and rest in a fight.
-- One loop, never two: the study's one speaker (UI_StudyMotion.lua,
-- M.SoundWant) plays them, with one entry per sound whoever asks.
-- Self-check: "study sound" (each start and stop with its reason, seen
-- list), "study sound now" (what plays now and why).
-- =========================================================
local ST = UI.study
local M = UI.roomMotion
local T = UI.ROOM_THEME
if not (ST and M and T and M.SoundWant) then return end
local SS = {}
ST.sound_ = SS
local RAIN_WITH = (T.sounds and T.sounds.rainWith) or { rain = true }

-- why the study is not shown now, in plain words
function SS.WhyHidden()
    if not UI.frame:IsShown() then return "window closed" end
    local S = UI.spread
    if S and S.IsShown and S.IsShown() then return "a place covers the study" end
    return "study hidden"
end

local function Fighting()
    return (M.Resting and M.Resting() == "combat") or (InCombatLockdown and InCombatLockdown()) or false
end

-- the sounds as the study, the switch and the weather say; `why` is the
-- reason given for a start or a stop
function SS.Sync(why)
    -- (reading by the fire asks in its own name: the window is hidden then,
    -- yet the fire crackles and, when it rains at the study's window, the rain
    -- patters too; the same switch and the same fight rule)
    local away = SS.away and true or false
    local shown = away or (ST.frame:IsShown() and (not UI.frame or UI.frame:IsShown()))
    local allowed = ns.Get("roomSound") ~= false
    local fight = Fighting() and true or false
    local kind = ST.weatherKind or "clear"
    local fire = shown and allowed and not fight
    local rain = fire and RAIN_WITH[kind] and true or false
    local reason
    if not shown then reason = why or SS.WhyHidden()
    elseif not allowed then reason = "room sound switch off"
    elseif fight then reason = "a fight"
    end
    local who = away and "away" or "study"
    M.SoundWant("fire", fire, who, fire and (why or "study shown") or reason)
    M.SoundWant("rain", rain, who, rain and ("weather " .. kind) or (reason or ("weather " .. kind)))
    if away and ns.SelfCheckNote then
        ns.SelfCheckNote("away sound", string.format("fire %s, rain %s (%s; weather %s)", M.SoundOn("fire") and "on" or "off",
            M.SoundOn("rain") and "on" or "off", reason or (why or "away reading"), kind))
    end
    local line = string.format("fire %s, rain %s (%s; weather %s)", M.SoundOn("fire") and "on" or "off",
        M.SoundOn("rain") and "on" or "off", reason or (why or "study shown"), kind)
    SS.line = line
    if ns.SelfCheckNote then ns.SelfCheckNote("study sound now", line) end
    return fire, rain
end

ST.OnShown(function() SS.Sync("study shown") end)
ST.frame:HookScript("OnHide", function() SS.Sync(SS.WhyHidden()) end)
-- (the sky tells each new weather: UI_StudySky.lua calls this hook)
function SS.OnWeather(kind)
    if ST.frame:IsShown() then SS.Sync("weather " .. tostring(kind)) end
end
ns.Listen("setting", function(key)
    if key == "roomSound" then SS.Sync(ns.Get("roomSound") == false and "room sound switch off" or "room sound switch on") end
end)
ns.On({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function(event)
    if ST.frame:IsShown() or SS.away then SS.Sync(event == "PLAYER_REGEN_DISABLED" and "a fight" or "the fight ended") end
end)

-- reading by the fire (UI_Away.lua tells "away" open and close)
ns.Listen("away", function(what, why)
    if what == "open" then
        SS.away = true
        SS.Sync("away reading")
    elseif what == "close" then
        SS.away = false
        SS.Sync("away closed")
        if ns.SelfCheckSeen then ns.SelfCheckSeen("away sound", "closed: fire " .. (M.SoundOn("fire") and "on" or "off")) end
    end
end)
