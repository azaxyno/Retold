-- Retold - NarratorErrands.lua (0.8.3)
-- The built-in writer reads a run's quests as errands, so the book can
-- tell what was done and for whom instead of naming a quest. From the
-- log's own lines (a quest taken and from whom, its goals as they were
-- met, the quest items and where they dropped, a quest done and for
-- whom, what the giver said) each quest becomes one or more errands:
--   hunt (foes thinned out), slay (one named foe), trophy (a boss's head
--   or gem), gather (things collected, from foes or found), takeBack (one
--   thing taken from a foe), found, deed (a thing done by hand), deliver
--   (a thing or word carried from one person to another).
-- Data only (E.Read): NarratorTale.lua places them, NarratorWords.lua
-- words them. Local only: it reads the saved run and stores nothing.
local _, ns = ...

local E = {}
ns.narratorErrands = E

local function Bare(item) return (tostring(item or ""):gsub("^%[", ""):gsub("%]$", "")) end

function E.Read(events, P)
    local L = ns.NarratorLexicon()
    local list, open = {}, {}
    local function Get(name)
        local q = open[name]
        if not q then
            q = { name = name, hunt = {}, things = {} }
            open[name] = q
            list[#list + 1] = q
        end
        return q
    end
    -- where a quest item came from, and that it was looted at all
    local source, looted = {}, {}
    for _, e in ipairs(events) do
        if e.kind == "loot" and e.questItem and e.item then
            local item = Bare(e.item)
            looted[item] = true
            if e.from and e.from ~= "" and not source[item] then source[item] = e.from end
        end
    end
    -- a foe met more than once is a kind of foe, not someone with a name
    local met = {}
    for _, e in ipairs(events) do
        if e.kind == "fight" then
            for part in tostring(e.foes or ""):gmatch("[^,]+") do
                local n, name = part:match("^%s*(%d+)x?%s+(.-)%s*$")
                name = name or part:gsub("^%s+", ""):gsub("%s+$", "")
                met[name] = (met[name] or 0) + (tonumber(e.n) or tonumber(n) or 1)
            end
        end
    end
    local out = {}
    local function Beat(t, kind, f)
        if f.target and (met[f.target] or 0) >= 2 and not P.boss[f.target] then f.common = true end
        f.t, f.kind = t, kind
        out[#out + 1] = f
        return f
    end
    -- a boss's part: "Head of Kelris", "Taragaman the Hungerer's Heart"
    local function Trophy(item)
        local part, of = item:match("^(%a+) of (.+)$")
        if not part then
            of, part = item:match("^(.+)'s (%a+)$")
        end
        if not part or not L.trophy[part:lower()] then return nil end
        for foe in pairs(P.boss) do
            local low, key = foe:lower(), of:lower()
            if low == key or low:find(key, 1, true) or key:find(low, 1, true) then return part:lower(), foe end
        end
        return nil
    end
    for i, e in ipairs(events) do
        if e.kind == "questTaken" then
            local q = Get(e.name)
            q.tTaken, q.giver = e.t, e.giver
            for k = i + 1, math.min(#events, i + 4) do
                local n = events[k]
                if n.t - e.t > 3 then break end
                if n.kind == "questText" and not q.ask and (not q.giver or n.who == q.giver) then q.ask, q.giver = n.text, q.giver or n.who end
                -- the thing handed over with the work
                if n.kind == "loot" and n.questItem and not n.from and not q.gave then q.gave = Bare(n.item) end
            end
        elseif e.kind == "objective" then
            local q = Get(e.name)
            local goal = tostring(e.text or ""):gsub("%s*%(Optional%)%s*$", "")
            local n, what = goal:match("^%d+/(%d+)%s+(.-)%s*$")
            n = tonumber(n) or 1
            what = what or goal
            local slain = what:match("^(.-)%s+slain$")
            -- 1.0: "Rabid Thistle Bear captured", "Prisoner freed": a deed
            -- told as one ("captured a rabid thistle bear"), never a thing
            -- found
            local thing, done = what:match("^(.-)%s+(%a+ed)$")
            if done and not L.doneWord[done:lower()] then thing, done = nil, nil end
            local f
            if thing and thing ~= "" and not slain then
                local one = thing:lower()
                f = Beat(e.t, "deed", { past = done:lower() .. " " .. (n > 1 and ns.NarratorWords().Plural(one) or ns.NarratorWords().A(one)) })
                q.things[#q.things + 1] = f
            elseif slain then
                f = Beat(e.t, n == 1 and "slay" or "hunt", { target = slain, n = n })
                q.hunt[#q.hunt + 1] = f
            else
                local part, of = Trophy(what)
                local verb = what:match("^(%a+)%s")
                if part then
                    f = Beat(e.t, "trophy", { part = part, of = of })
                elseif looted[what] or not (verb and L.deedVerb[verb:lower()]) then
                    local from = source[what]
                    if n == 1 and from then f = Beat(e.t, "takeBack", { item = what, foe = from })
                    elseif n == 1 and not from then f = Beat(e.t, "found", { item = what })
                    else f = Beat(e.t, "gather", { item = what, foe = from, n = n }) end
                else
                    f = Beat(e.t, "deed", { deed = what })
                end
                q.things[#q.things + 1] = f
            end
            f.quest, f.goal = q, true
        elseif e.kind == "quest" then
            local q = Get(e.name)
            open[e.name] = nil
            q.done, q.to = e.t, e.to
            for k = i + 1, math.min(#events, i + 8) do
                local n = events[k]
                if n.t - e.t > 3 then break end
                if n.kind == "questText" and not q.thanks and not q.nextName and (not q.to or n.who == q.to) then q.thanks, q.to = n.text, q.to or n.who end
                -- 1.0: the same person asks for more right away: the turn
                -- of the story ("the cure did not work"), from their words
                if n.kind == "questTaken" and not q.nextName and q.to and n.giver == q.to then q.nextName = n.name end
                if n.kind == "questText" and q.nextName and not q.nextAsk and n.who == q.to then q.nextAsk = n.text end
            end
            -- the errand as a whole: its goals are told with it, not on
            -- their own
            for _, f in ipairs(q.hunt) do f.folded = true end
            for _, f in ipairs(q.things) do f.folded = true end
            local main = q.things[1] or q.hunt[1]
            for _, f in ipairs(q.hunt) do if f.kind == "slay" then main = f end end
            for _, f in ipairs(q.things) do if f.kind == "takeBack" or f.kind == "trophy" then main = f end end
            local f
            if main then
                f = Beat(e.t, main.kind, { target = main.target, item = main.item, foe = main.foe, part = main.part, of = main.of,
                    deed = main.deed, n = main.n, past = main.past })
                if main.kind == "hunt" then
                    f.targets = {}
                    for _, h in ipairs(q.hunt) do f.targets[#f.targets + 1] = h.target end
                end
            elseif q.giver and q.to and q.giver ~= q.to then
                f = Beat(e.t, "deliver", { item = q.gave })
            else
                f = Beat(e.t, "word", {})
            end
            f.quest, f.giver, f.to, f.thanks, f.whole = q, q.giver, q.to, q.thanks, true
            f.ask, f.nextAsk = q.ask, q.nextAsk
        end
    end
    -- several foes hunted for one quest, told on their own (no end in
    -- this run), are one beat
    local kept = {}
    for _, f in ipairs(out) do
        if not f.folded then
            local last = kept[#kept]
            if f.kind == "hunt" and f.goal and last and last.kind == "hunt" and last.goal and last.quest == f.quest then
                last.targets[#last.targets + 1] = f.target
            else
                if f.kind == "hunt" and not f.targets then f.targets = { f.target } end
                kept[#kept + 1] = f
            end
        end
    end
    -- 1.0: every quest of the run with what its giver asked, for the
    -- stakes before an errand and the look ahead at the end
    return kept, list
end

-- 1.1.0 (9 Dec, Page 1 balance): does a line speak of this quest's
-- errand? It does when it names the thing, the foe or the lord the
-- errand was about ("we still need the lantern" and the Brass Lantern),
-- a word of E.NAME_MIN letters or more, one or many.
E.NAME_MIN = 5
local function Stems(s, into)
    for w in tostring(s or ""):lower():gmatch("[%a']+") do
        w = w:gsub("'s$", ""):gsub("'", ""):gsub("s$", "")
        if #w >= E.NAME_MIN then into[w] = true end
    end
    return into
end
function E.Names(q)
    local names = {}
    if type(q) ~= "table" then return names end
    for _, f in ipairs(q.things or {}) do Stems(f.item, names) Stems(f.of, names) Stems(f.target, names) end
    for _, f in ipairs(q.hunt or {}) do Stems(f.target, names) end
    Stems(q.gave, names)
    return names
end
function E.About(q, text, names)
    names = names or E.Names(q)
    for w in pairs(Stems(text, {})) do
        if names[w] then return true end
    end
    return false
end

-- (1.3, quest batching) On the open road a book tells at most
-- Plan.ERRANDS_TOLD (NarratorPlan.lua) errands as sentences; the rest are one sentence
-- (NarratorRealizeRoad.lua). Which ones, from saved facts only: first an
-- errand whose target is a foe with a name of its own or a lord, then one
-- whose giver's words weigh (NarratorStakes), then log order. Returns the
-- set of errands told, or nil when fewer than two would be left over (one
-- left over is told as it always was).
local function Tellable(f)
    if f.kind == "deed" then return not tostring(f.deed or ""):lower():find("buff", 1, true) end
    if f.kind == "deliver" then return f.giver ~= nil and f.to ~= nil end
    if f.kind == "word" then return f.to ~= nil end
    return true
end
local function Named(f)
    if f.kind == "slay" and not f.common then return true end
    local rows = ns.BossWords
    if not rows then return false end
    local item = tostring(f.item or "")
    local of = item:match("^%a+ of (.+)$") or item:match("^(.+)'s %a+$")
    for _, x in ipairs({ f.target or false, f.foe or false, f.of or false, of or false }) do
        if x and rows(x) then return true end
    end
    return false
end
function E.Pick(errands, told)
    told = told or 3
    errands = errands or {}
    if #errands - told < 2 then return nil end
    local pick, n = {}, 0
    local function Take(f) if f and not pick[f] and n < told then pick[f], n = true, n + 1 end end
    for _, f in ipairs(errands) do
        if Tellable(f) and Named(f) then Take(f) break end
    end
    local best, bestW
    for _, f in ipairs(errands) do
        if not pick[f] and Tellable(f) then
            local _, a = ns.narratorStakes.Best(f.thanks)
            local _, b = ns.narratorStakes.Best(f.nextAsk)
            local wt = math.max(a or 0, b or 0)
            if wt > 0 and (not bestW or wt > bestW) then best, bestW = f, wt end
        end
    end
    Take(best)
    for _, f in ipairs(errands) do if Tellable(f) then Take(f) end end
    return pick
end
