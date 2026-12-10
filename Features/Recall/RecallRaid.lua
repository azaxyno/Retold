local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.1.0): the bar for a raid night
-- A raid book is a memory by the fire only when the night kept something
-- (Repeats/RaidKeepsakes.lua: a lord's first fall after being lost to,
-- the recorder's set made whole, or a save between you and a friend),
-- and then only for the inner circle: a memory that is someone's (a line
-- they said, a find they took home, a moment with them) passes when that
-- someone is you or one of the night's named friends. The company is
-- never remembered by name, and neither are a raid leader's calls. A
-- lord's own voice passes (it is nobody of the raid).
-- Older raids (told as dungeons) and every other book are not touched.
-- One plug (RecallKinds.lua ns.RegisterRecallBar); nothing is saved.
-- =========================================================
local Rc = ns.recall

local function Low(n)
    if type(n) ~= "string" then return nil end
    n = ns.StripRealm and ns.StripRealm(n) or n
    n = n:match("^%s*(.-)%s*$")
    return n ~= "" and n:lower() or nil
end

function Rc.RaidBar(story, run, ctx)
    if not (ns.IsRaidNight and ns.IsRaidNight(story)) then return nil end
    local keep = ns.RaidKeepsake(story) or {}
    local paid = keep.breakthrough or keep.fullSet
    if not paid and run then
        -- (a save is read from the recording; the book alone cannot say)
        paid = next(ns.RaidSaves(run, ctx.me)) ~= nil
    end
    if not paid then return false end
    local inner = ns.RaidInner(story)
    local function Ours(name)
        local key = Low(name)
        if not key then return true end
        if ctx.me and (ns.SameCharacter(name, ctx.me) or Rc.First(name) == Rc.First(ctx.me)) then return true end
        if inner[key] then return true end
        -- (a log line may carry a first name only)
        for full in pairs(inner) do if full:match("^(%S+)") == key then return true end end
        return false
    end
    return function(m)
        if m.kind == "world" and type(m.facts) == "table" and m.facts.boss then return true end
        return Ours(m.who) and Ours(m.person)
    end
end

ns.RegisterRecallBar(Rc.RaidBar)
