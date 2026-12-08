local ADDON_NAME, ns = ...

-- =========================================================
-- How a fact is shown (1.0): every place that SHOWS a level (the card,
-- the map, the Road page, "at a glance", the Full Log's telling line)
-- asks ns.Say, never formats it itself. Saved data keeps the plain fact
-- (level 9); this file words it, in one of two tellings:
--   GAME    "With game details" (the default): "Level 9"
--   FULLRP  "Full RP": a level is a rank every 10 levels and a step
--           inside it, in words ("Apprentice, fifth step"); no number
--           and no game word ("level", "xp") is ever shown
-- The setting (`telling`) is not in Options yet: the setup will offer it.
-- A later version adds rows here for the other game details (health,
-- fight times, "boss", "quest"...), one surface at a time.
--
--   ns.Say("level", 9, ctx)     the title of a step ("Level 9" / "A new
--                               step", "Apprentice" at a rank's first step)
--   ns.Say("rank", 9, ctx)      the rank a level is in ("Newcomer")
--   ns.Say("step", 9, ctx)      a step said in a line ("level 9" / "the
--                               last step before Apprentice")
--   ns.Say("levels", { from, to }, ctx)  growth over a run ("Levels: 8 ->
--                               9" / "Became an Apprentice")
-- ctx (optional): { who = name, class = "MAGE" }.
-- =========================================================

local RP = {}
ns.RP_WORDS = RP

-- The plain ladder: one rank every ten levels. Never a word that is also
-- an Honor rank title in Forever (Private, Sergeant, Knight, Scout,
-- Grunt, Stone Guard, Champion, General...): those are real titles
-- players earn. A class ladder is an optional row in RP.ladders[CLASS]
-- (none ships before its own lore check); a class without one uses this.
RP.ladder = { "Newcomer", "Apprentice", "Journeyman", "Adept", "Veteran", "Master" }
RP.ladders = {}
RP.top = "as far as the road goes"   -- the last level (60), no rank title
RP.maxLevel = 60

RP.nth = { "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth" }

function ns.Telling()
    local v = ns.Get and ns.Get("telling") or "GAME"
    return v == "FULLRP" and "FULLRP" or "GAME"
end

function ns.FullRp() return ns.Telling() == "FULLRP" end

local function Ladder(ctx)
    local class = type(ctx) == "table" and type(ctx.class) == "string" and ctx.class:upper() or nil
    return (class and RP.ladders[class]) or RP.ladder
end

-- the rank a level is in, and the step inside it (1 to 10)
local function RankOf(level, ctx)
    level = math.max(1, math.floor(tonumber(level) or 1))
    local ladder = Ladder(ctx)
    local i = math.min(#ladder, math.floor(level / 10) + 1)
    local step = level - (i - 1) * 10 + ((i == 1) and 0 or 1)
    return ladder[i], step, ladder[i + 1], i
end

local SAY = {}

SAY.rank = {
    GAME = function(n) return "Level " .. n end,
    FULLRP = function(n, ctx)
        if n >= RP.maxLevel then return RP.top end
        return (RankOf(n, ctx))
    end,
}

SAY.level = {
    GAME = function(n) return "Level " .. n end,
    FULLRP = function(n, ctx)
        if n >= RP.maxLevel then return "At the end of the road" end
        local rank, step = RankOf(n, ctx)
        if step == 1 and n >= 10 then return rank end
        return "A new step"
    end,
}

SAY.step = {
    GAME = function(n) return "level " .. n end,
    FULLRP = function(n, ctx)
        if n >= RP.maxLevel then return RP.top end
        local rank, step, nextRank = RankOf(n, ctx)
        local last = (n % 10 == 9) and nextRank
        if last then return "the last step before " .. nextRank end
        return "the " .. (RP.nth[step] or "next") .. " step as " .. ns.NarratorWords().A(rank)
    end,
}

SAY.levels = {
    GAME = function(v) return "Levels: " .. tostring(v.from) .. " -> " .. tostring(v.to) end,
    FULLRP = function(v, ctx)
        local a, b = tonumber(v.from) or 0, tonumber(v.to) or 0
        local rankA, _, _, ia = RankOf(a, ctx)
        local rankB, _, _, ib = RankOf(b, ctx)
        if b >= RP.maxLevel and a < RP.maxLevel then return "Reached the end of the road" end
        if ib > ia then return "Became " .. ns.NarratorWords().A(rankB) end
        local n = b - a
        if n <= 1 then return "Grew stronger once" end
        if n == 2 then return "Grew stronger twice" end
        return "Grew stronger " .. (ns.NarratorWords().Number and ns.NarratorWords().Number(n) or tostring(n)) .. " times"
    end,
}

-- The one way a shown fact is worded
function ns.Say(kind, fact, ctx)
    local row = SAY[kind]
    if not row then return tostring(fact) end
    if kind ~= "levels" then
        fact = math.floor(tonumber(fact) or 0)
        if fact <= 0 then return "" end
    elseif type(fact) ~= "table" then
        return ""
    end
    local fn = row[ns.Telling()] or row.GAME
    local ok, s = pcall(fn, fact, ctx)
    if ok and type(s) == "string" then return s end
    return tostring(row.GAME(fact, ctx))
end
