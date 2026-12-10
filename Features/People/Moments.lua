local ADDON_NAME, ns = ...

-- =========================================================
-- Moments (1.0, the author 4 Dec): what made a time together worth a companion
-- letter, read from a run's own saved facts after it ended (nothing here
-- listens to chat or the game; nothing new is recorded).
--
-- Big moments:   hardClear   beaten back (two wipes or more), cleared anyway
--                longNight   twice the usual time for that dungeon
--                talk        real talk: their lines and yours, back and forth
--                keptGoing   another run together the same evening (Bonds.lua)
--                shortHanded a dungeon cleared with four of you or fewer
-- Small moments: whole, errands (Bonds.lua), laugh, emotes, names,
--                midnight, levelUp, firstClear, byTheFire (1.1.0: a
--                campfire shared, MetEvents.lua, kept as a bond receipt)
-- Never a moment: a rez, a save, a boss kill, loot.
-- 1.1.0, a raid night (Repeats/RaidKeepsakes.lua): none of the above by
-- itself. Only raidBreakthrough (a lord fell for the first time after
-- being lost to), raidFullSet (the recorder's set made whole that night)
-- and raidSave (one of you pulled the other back from the edge), all big.
--
-- A letter comes when three different kinds add up: over two evenings or
-- more, or in one evening that held two big ones (ns.MomentsReady).
-- 1.1.0 (the warm repeat): or two evenings together or more, with two
-- different kinds of moment, small ones too. One brief time together is
-- never a letter (who stayed under ten minutes is left out in Bonds.lua).
-- Words live in the UI (UI_LetterStory.lua); these are plain facts.
-- =========================================================

local M = {}
ns.moments = M

M.BIG = { hardClear = true, longNight = true, talk = true, keptGoing = true, shortHanded = true,
    raidBreakthrough = true, raidSave = true, raidFullSet = true }
-- the strongest first (the letter opens on it)
M.ORDER = { "raidSave", "raidBreakthrough", "raidFullSet",
    "hardClear", "longNight", "talk", "shortHanded", "keptGoing", "laugh", "midnight", "byTheFire",
    "names", "emotes", "levelUp", "firstClear", "whole", "errands" }
ns.MOMENT_WARM_EVENINGS = 2      -- the warm repeat: this many evenings together ...
ns.MOMENT_WARM_KINDS = 2         -- ... and this many different kinds of moment

ns.MOMENT_WIPES = 2              -- beaten back this often, and still cleared
ns.MOMENT_SLOW = 2               -- this many times the usual time
ns.MOMENT_USUAL_SECS = 3600      -- the usual time until you have run it twice
ns.MOMENT_TALK = 10              -- lines answered within a minute, both ways together
ns.MOMENT_TALK_GAP = 60
ns.MOMENT_FEW = 4                -- short-handed: this many of you or fewer
ns.MOMENT_KEPT_GAP = 3 * 3600    -- the next run together began within this
-- (what players say a classic dungeon usually takes, a start before your own)
ns.MOMENT_TYPICAL = { ["Ragefire Chasm"] = 1800, ["Shadowfang Keep"] = 2700, ["The Deadmines"] = 3600,
    ["Deadmines"] = 3600, ["Blackfathom Deeps"] = 3600, ["The Stockade"] = 3600, ["Wailing Caverns"] = 4500,
    ["Gnomeregan"] = 5400 }

local LAUGH = { "lol", "lmao", "rofl", "haha", "hahaha", "hehe", "xd", "xD" }

local function Trim(s) return ((tostring(s or "")):match("^%s*(.-)%s*$")) end
local function First(n) return n and tostring(n):match("^(%S+)") or nil end

local function Secs(stamp)
    local h, m, s = tostring(stamp or ""):match("^(%d+):(%d+):?(%d*)")
    if not h then return nil end
    return tonumber(h) * 3600 + tonumber(m) * 60 + (tonumber(s) or 0)
end

local function Laughs(low)
    for _, w in ipairs(LAUGH) do
        if low:find("%f[%w]" .. w:lower() .. "%f[%W]") then return true end
    end
    return low:find("%f[%w]ha+h[ah]*%f[%W]") ~= nil
end

local function Says(low, name)
    name = name and name:lower()
    return name and #name >= 3 and low:find("%f[%a]" .. name:gsub("%p", "%%%0") .. "%f[%A]") ~= nil
end

-- The usual time for a dungeon: your own runs there (two or more, not
-- counting this one), or what players say it takes
function M.Usual(durations, where, own)
    local sum, n = 0, 0
    for _, d in ipairs(durations or {}) do
        if d ~= own then sum, n = sum + d, n + 1 end
    end
    if n >= 2 then return sum / n end
    return ns.MOMENT_TYPICAL[where or ""] or ns.MOMENT_USUAL_SECS
end

-- 1.0 (the author 4 Dec): what beat the party back most, when it did so at least
-- MOMENT_WIPES times: the boss ("on X") or the pack ("fighting X") from the
-- [WIPE #N] lines. Returns the foe, how often, and whether it was a boss.
function M.WipeFoe(run)
    local count, boss, best = {}, {}, nil
    for _, line in ipairs(type(run) == "table" and type(run.fullTimeline) == "table" and run.fullTimeline or {}) do
        local rest = tostring(line or ""):match("%[WIPE #%d+%] Party wiped (.+)$")
        if rest then
            local foe = rest:match("^on (.-) at %d") or rest:match("^on (.-) after ") or rest:match("^on (.-) in ")
            local isBoss = foe ~= nil
            foe = foe or rest:match("^fighting (.-) in ")
            if foe and foe ~= "" then
                count[foe] = (count[foe] or 0) + 1
                boss[foe] = boss[foe] or isBoss
                if not best or count[foe] > count[best] then best = foe end
            end
        end
    end
    if best and count[best] >= ns.MOMENT_WIPES then return best, count[best], boss[best] end
    return nil
end

-- One run's moments for everyone in it: { [first name, lower] = { kind = true } }
-- ctx: { me, where, dungeon, bosses, duration, usual, firstClear, present = { first names } }
function M.Read(run, ctx)
    local out = {}
    local me = ctx.me and First(ctx.me)
    local myLow = me and me:lower()
    local function Add(who, kind)
        local k = who and who:lower()
        if not k or k == myLow then return end
        out[k] = out[k] or {}
        out[k][kind] = true
    end
    local present = ctx.present or {}
    local cleared = (ctx.bosses or 0) >= 2
    local wipes = tonumber(run.wipes) or 0
    local duration = tonumber(ctx.duration) or 0
    for _, who in ipairs(present) do
        if ctx.dungeon then
            if wipes >= ns.MOMENT_WIPES and cleared then Add(who, "hardClear") end
            if duration > 0 and ctx.usual and duration >= ctx.usual * ns.MOMENT_SLOW then Add(who, "longNight") end
            if cleared and #present + 1 <= ns.MOMENT_FEW then Add(who, "shortHanded") end
            if cleared and ctx.firstClear then Add(who, "firstClear") end
        end
        -- (still together at midnight)
        local at = tonumber(run.startTime) or 0
        if at > 0 and date and duration > 0 then
            local ok, t = pcall(date, "*t", at)
            if ok and type(t) == "table" then
                local start = t.hour * 3600 + t.min * 60
                if start + duration >= 24 * 3600 or t.hour < 4 then Add(who, "midnight") end
            end
        end
    end
    if type(run.fullTimeline) ~= "table" or not me then return out end
    -- the lines, in order: who said what, when
    local talk, laughs, myLaugh, named, iNamed, emoteIn, emoteOut = {}, {}, false, {}, {}, {}, {}
    local isPresent = {}
    for _, who in ipairs(present) do isPresent[who:lower()] = who end
    local last
    for _, line in ipairs(run.fullTimeline) do
        local stamp, rest = tostring(line or ""):match("^%[([%d:]+)%] (.+)$")
        local t = Secs(stamp)
        local tag, who, text = (rest or ""):match("^%[([^%]]+)%] ([^:]+): (.+)$")
        local chan = tag and Trim(tag:match("^([^|]+)") or tag)
        if rest and rest:find("^%[LEVEL%]") then
            local name = rest:match("^%[LEVEL%] (%S+)")
            for k, w in pairs(isPresent) do
                if name and (name:lower() == k or name:lower() == myLow) then Add(w, "levelUp") end
            end
        elseif rest and rest:find("^%[Emote%]") then
            local body = rest:gsub("^%[Emote%]%s*", "")
            local low = body:lower()
            local w1 = low:match("^(%S+)")
            if w1 == "you" then
                for k, w in pairs(isPresent) do if Says(low, k) then emoteOut[k] = true end end
            elseif w1 and isPresent[w1] and low:find("%f[%a]you%f[%A]") then
                emoteIn[w1] = true
            end
        elseif chan and chan ~= "Whisper" and who and text and not (ns.IsOocText and ns.IsOocText(text)) then
            local f = First(ns.StripRealm and ns.StripRealm(who) or who)
            local fl = f and f:lower()
            local low = text:lower()
            if fl == myLow then
                if Laughs(low) then myLaugh = true end
                for k in pairs(isPresent) do if Says(low, k) then iNamed[k] = true end end
                if last and t and last.t and last.who ~= myLow and isPresent[last.who] and t - last.t <= ns.MOMENT_TALK_GAP then
                    talk[last.who] = (talk[last.who] or 0) + 1
                end
            elseif fl and isPresent[fl] then
                if Laughs(low) then laughs[fl] = (laughs[fl] or 0) + 1 end
                if Says(low, me) then named[fl] = true end
                if last and t and last.t and last.who == myLow and t - last.t <= ns.MOMENT_TALK_GAP then
                    talk[fl] = (talk[fl] or 0) + 1
                end
            end
            if fl then last = { who = fl, t = t } end
        end
    end
    for k, w in pairs(isPresent) do
        if (talk[k] or 0) >= ns.MOMENT_TALK then Add(w, "talk") end
        if (laughs[k] or 0) >= 2 and myLaugh then Add(w, "laugh") end
        if named[k] and iNamed[k] then Add(w, "names") end
        if emoteIn[k] and emoteOut[k] then Add(w, "emotes") end
    end
    return out
end

-- 1.1.0: a feature may hold some times together to a bar of its own (a
-- crowd's night gives a moment only when it paid off: Repeats/RaidKeepsakes.lua).
-- fn(run, name, kinds, info) returns the kinds to keep for that person, or
-- nil to leave them. info: { most = there for most of the run, me }.
-- A kind a rule adds is worded where the others are (UI_LetterStory.lua,
-- UI_CompanionWords.lua, Banks/Bank_Recall.lua) and listed in M.ORDER.
local rules = {}
function ns.RegisterMomentRule(fn)
    if type(fn) == "function" then rules[#rules + 1] = fn end
end
function M.Settle(run, name, kinds, info)
    for _, fn in ipairs(rules) do
        local ok, out = pcall(fn, run, name, kinds, info or {})
        if ok and type(out) == "table" then kinds = out end
    end
    return kinds
end

-- Another run together the same evening, soon after: the earlier one kept going
function M.Link(times)
    table.sort(times, function(a, b) return a.at < b.at end)
    for i = 1, #times - 1 do
        local a, b = times[i], times[i + 1]
        local gap = b.at - (a.at + (a.secs or 0))
        if a.at > 0 and gap >= -60 and gap <= ns.MOMENT_KEPT_GAP and ns.MetEvening(a.at) == ns.MetEvening(b.at) then
            a.kinds.keptGoing = true
        end
    end
end

-- Is it a letter? (bond.times from Bonds.lua: { at, secs, where, dungeon, kinds })
function ns.MomentsReady(b)
    if type(b) ~= "table" or type(b.times) ~= "table" then return false end
    local kinds, n, evenings, nEv, bigBy = {}, 0, {}, 0, {}
    for _, t in ipairs(b.times) do
        local ev = ns.MetEvening(t.at)
        for kind in pairs(t.kinds or {}) do
            if not kinds[kind] then kinds[kind] = true n = n + 1 end
            if not evenings[ev] then evenings[ev] = true nEv = nEv + 1 end
            if M.BIG[kind] then
                bigBy[ev] = bigBy[ev] or {}
                bigBy[ev][kind] = true
            end
        end
    end
    -- (the warm repeat: evenings together, whatever they held, with two
    -- different moments between them)
    local together = math.max(tonumber(b.evenings) or 0, nEv)
    if n >= ns.MOMENT_WARM_KINDS and together >= ns.MOMENT_WARM_EVENINGS then return true end
    if n < 3 then return false end
    if nEv >= 2 then return true end
    for _, set in pairs(bigBy) do
        local c = 0
        for _ in pairs(set) do c = c + 1 end
        if c >= 2 then return true end
    end
    return false
end
