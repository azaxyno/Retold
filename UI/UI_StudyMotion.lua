local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- WHAT MOVES IN THE STUDY: the shared helpers (Build 6A; they were the old
-- room's, UI_RoomMotion.lua, which left with the old room, its pet and its
-- dust). The study's hearth, sky, desk and sound and the bookcase use them:
--   M.On()                       Animations and Room motion are both on
--   M.Resting()                  "combat", "covered" (an open book) or nil
--   M.SetCovered(key, on)        an open book says so (UI_Book.lua)
--   M.Group / M.Alpha / M.Move   a looping animation group and its parts
--   M.Rnd(n, salt)               a stable share (0 to 1) for the n-th thing
--   M.Show(fb, t) / M.Still(fb)  a painted loop (fb.a, fb.b, fb.def) at a
--                                moment, or still on its first frame
--   M.Run(list, on)              plays or stops a list of groups
--   M.SoundWant(key, on, who, why) / M.SoundOn(key) / M.SoundOff()
--                                the one speaker (theme `sounds`)
-- Where the sounds and the loops are written: UI_StudyTheme.lua.
-- =========================================================
local T = UI.ROOM_THEME
local M = { groups = {}, covered = {} }
UI.roomMotion = M

function M.On()
    return ns.Get("bookMotion") and ns.Get("roomMotion") and true or false
end

-- A looping group on `owner`, built by fn(ag); nil when the client can't
function M.Group(owner, name, list, looping, fn)
    if not owner.CreateAnimationGroup then return nil end
    local ag
    local ok = pcall(function()
        ag = owner:CreateAnimationGroup()
        fn(ag)
        ag:SetLooping(looping or "REPEAT")
    end)
    if not ok or not ag then return nil end
    ns.WatchLoop(ag, name)
    table.insert(list, ag)
    table.insert(M.groups, ag)
    return ag
end

function M.Alpha(ag, target, from, to, secs, startDelay, endDelay, order)
    local a = ag:CreateAnimation("Alpha")
    a:SetTarget(target)
    a:SetFromAlpha(from)
    a:SetToAlpha(to)
    a:SetDuration(secs)
    if startDelay and startDelay > 0 then a:SetStartDelay(startDelay) end
    if endDelay and endDelay > 0 then a:SetEndDelay(endDelay) end
    if order then a:SetOrder(order) end
    return a
end

function M.Move(ag, target, dx, dy, secs, startDelay)
    local a = ag:CreateAnimation("Translation")
    a:SetTarget(target)
    a:SetOffset(dx, dy)
    a:SetDuration(secs)
    if startDelay and startDelay > 0 then a:SetStartDelay(startDelay) end
    return a
end

-- a stable "random" share (0 to 1) for the n-th thing of a kind
function M.Rnd(n, salt)
    return ((n * 7919 + (salt or 0) * 104729) % 1000) / 1000
end

local function Cell(tex, def, i)
    local c, r = i % def.cols, math.floor(i / def.cols)
    local u, v = def.cell[1] / def.size[1], def.cell[2] / def.size[2]
    -- (1.1.1: half a texel in from each side, so the filter never reads
    -- the next cell of the sheet: no thin line along a flame's box)
    local du, dv = 0.5 / def.size[1], 0.5 / def.size[2]
    tex:SetTexCoord(c * u + du, (c + 1) * u - du, r * v + dv, (r + 1) * v - dv)
end


-- a loop shown at the moment `t` (in frames, any number: it wraps)
local function Show(fb, t)
    local def = fb.def
    fb.t = t % def.count
    local i = math.floor(fb.t)
    if i ~= fb.frame then
        fb.frame = i
        Cell(fb.a, def, i)
        Cell(fb.b, def, (i + 1) % def.count)
        fb.shown = fb.shown + 1
    end
    local k = fb.crisp and 0 or (fb.t - i)
    fb.a:SetAlpha(fb.over and 1 or (1 - k))
    fb.b:SetAlpha(k)
end
M.Show = Show

-- the loop standing still on its first frame (motion off, or resting)
function M.Still(fb)
    fb.frame = -1
    Cell(fb.a, fb.def, math.floor(fb.t) % fb.def.count)
    fb.a:SetAlpha(1)
    fb.b:SetAlpha(0)
end

local function Run(list, on)
    for _, ag in ipairs(list) do
        if on then
            if not ag:IsPlaying() then ag:Play() end
        elseif ag:IsPlaying() then
            ag:Stop()
        end
    end
end
M.Run = Run

M.Run = Run

-- What rests: a fight (its own events first: the game's lockdown starts only
-- after PLAYER_REGEN_DISABLED is heard) or an open book over the study
function M.SetCovered(key, on)
    M.covered[key] = on and true or nil
end

function M.Resting()
    if M.fighting then return "combat" end
    if InCombatLockdown then
        local ok, c = pcall(InCombatLockdown)
        if ok and c then return "combat" end
    end
    if next(M.covered) then return "covered" end
    return nil
end
ns.On({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function(event)
    M.fighting = (event == "PLAYER_REGEN_DISABLED") or nil
end)

-- =========================================================
-- The study's quiet sounds (theme `sounds`): the fire crackles and the rain
-- patters, on the ambience channel (UI_StudySound.lua says when). A sound
-- is played again as it ends; each start and stop is one log line.
-- =========================================================
do
    local S = T.sounds or {}
    local live = {}
    local function Playing(h)
        if not h then return false end
        if C_Sound and C_Sound.IsPlaying then
            local ok, on = pcall(C_Sound.IsPlaying, h)
            if ok then return on and true or false end
        end
        return nil
    end
    -- why the game would not play an ambience sound, as far as its own
    -- settings tell (nil: they all allow it)
    function M.SoundOff()
        if not GetCVar then return nil end
        local function cv(k) local okC, v = pcall(GetCVar, k) return okC and v or nil end
        if cv("Sound_EnableAllSound") == "0" then return "the game's sound is off" end
        if cv("Sound_EnableAmbience") == "0" then return "the game's ambient sound is off" end
        local vol = tonumber(cv("Sound_AmbienceVolume") or "")
        if vol and vol <= 0 then return "the ambience volume is at zero" end
        return nil
    end
    -- (one entry per sound in `live`, whoever asks, so a loop never plays
    -- twice; `who` and `why` go to the log)
    M.soundLive = live
    local function Say(who, line)
        ns.Debug("info", who .. " sound: " .. line)
        if who == "study" and ns.SelfCheckSeen then ns.SelfCheckSeen("study sound", line) end
    end
    local function Start(key, id, who, why)
        local l = live[key]
        if not l then l = {} live[key] = l end
        if not PlaySoundFile or not id then return end
        local ok, will, handle = pcall(PlaySoundFile, id, "Ambience")
        if l.handle and StopSound then pcall(StopSound, l.handle, S.fade) end
        l.handle, l.at = (ok and will) and handle or nil, GetTime()
        l.who = who or l.who
        l.plays = (l.plays or 0) + 1
        if not l.said then
            l.said = true
            -- (0.8.1 last test: and why, when the client says no)
            local off = not (ok and will) and M.SoundOff() or nil
            Say(l.who or "room", key .. (ok and will and " started" or (" refused by the client" ..
                (off and (" (" .. off .. ")") or (" (sound on: file " .. tostring(id) .. " not in this client?)"))))
                .. (why and (" (" .. why .. ")") or ""))
            if (l.who or "room") == "room" and ns.SelfCheckSeen then
                ns.SelfCheckSeen("room sound", key .. ((ok and will) and " played" or (" refused" .. (off and (", " .. off) or ", file?"))))
            end
        end
    end
    local function Stop(key, why)
        local l = live[key]
        if not l or not l.on then return end
        if l.handle and StopSound then pcall(StopSound, l.handle, S.fade) end
        Say(l.who or "room", key .. " stopped" .. (why and (" (" .. why .. ")") or ""))
        l.handle, l.on, l.said, l.who = nil, nil, nil, nil
    end
    -- the ticker that plays a sound again as it ends: its own small frame,
    -- shown only while a sound is on
    local tick = CreateFrame("Frame")
    tick:Hide()
    M.soundTick = tick
    local function Ticking()
        for _, l in pairs(live) do if l.on then tick:Show() return end end
        tick:Hide()
    end
    -- one sound on or off for `who` ("room" or "study"), with the reason
    function M.SoundWant(key, on, who, why)
        local l = live[key]
        if on then
            if not (l and l.on) then
                Start(key, S[key], who, why)
                live[key].on = true
            end
        else
            Stop(key, why)
        end
        Ticking()
        return live[key] and live[key].on and true or false
    end
    function M.SoundOn(key) return live[key] and live[key].on and true or false end
    -- a sound that ended is played again (a client that can't tell: every
    -- few seconds, the old one fading under the new)
    local acc = 0
    tick:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.5 then return end
        acc = 0
        for key, l in pairs(live) do
            if l.on then
                local p = Playing(l.handle)
                if p == false or (p == nil and GetTime() - (l.at or 0) >= (S.every or 9)) then
                    Start(key, S[key], l.who)
                end
            end
        end
    end)
end
