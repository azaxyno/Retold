local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.3, Recall R2): falls and reunions
-- One job: what a fall is remembered by, and the friend's fall as a
-- memory of its own.
--
--   Rc.On()          the chronicler's switch as Recall reads it (it is set
--                    in Stories/Narrator.lua). Off, every memory is the
--                    1.2.0 memory byte for byte: no friend's fall, no
--                    hook, no callback at a reunion.
--   Rc.Prop(foe)     what the foe struck with, "lord" or "kind": the
--                    lord's own hook (Stories/Banks/Falls/Lords_*.lua),
--                    else the hook of the foe's kind (FoeKinds.lua), else
--                    nil and the plain wording is said. A lord with no
--                    lines of his own (Rc.IsLord) gets no kind's hook.
--   Rc.Won(events)   the night was won: a lord fell and nothing after the
--                    last one (a wipe, a reset, a lord met again) undid it.
--   Rc.FallsOf(story, ctx, who)
--                    a friend's falls a memory may tell, the best first.
--
-- The kind "fell": a friend's fall, told kindly from counted facts only.
--   - only on a won night (never from a night that ended in defeat);
--   - only a companion (kept, or in two books or more), never a stranger;
--   - only a fall the log ties to a foe (Rc.FallFoe), and never one inside a fall of
--     the whole party (30 seconds either side of it) (that is the wall's memory, nobody's alone);
--   - one memory a person a book (never piling on one person; the rest
--     of three days between two memories of one person holds as ever);
--   - on a raid night only the inner circle (the raid bar, RecallRaid.lua).
-- Nothing is saved or sent; only the bank's wording says it.
-- =========================================================
local RECALL = ns.RECALL
local Rc = ns.recall
local First = Rc.First

-- a fall this close to a fall of the whole party is part of it
RECALL.fellInWipe = 30

-- the plain wording a hook's wording falls back to where its short form
-- is too long for a flight (each measured after filling)
RECALL.shortBack = { ["quote.spirits.long"] = "quote.spirits", ["fell.hook"] = "fell.plain", ["fall.hook"] = "fall.plain", ["owned.fall.hook"] = "owned.fall",
    ["person.fell"] = "person.last", ["person.won"] = "person.last" }
-- the thought a group shares with another ("You still won the night"
-- follows a friend's fall, today or at a reunion)
RECALL.thoughtOf = { ["person.fell"] = "fell.hook" }

function Rc.On()
    return ns.CHRONICLER == true
end

-- a lord by the run: a foe the game opened as an encounter or the book
-- saw fall as a lord (whether or not he has lines of his own)
function Rc.IsLord(foe, story, events)
    for _, e in ipairs(type(events) == "table" and events or {}) do
        if e.foe == foe and (e.kind == "engage" or e.kind == "bosskill") then return true end
    end
    if type(story) == "table" then
        if type(story.bossInfo) == "table" and story.bossInfo[foe] then return true end
        for _, b in ipairs(type(story.bossKills) == "table" and story.bossKills or {}) do
            if b == foe then return true end
        end
    end
    return false
end

-- story, events (optional): the book and its run's events, so that a lord
-- the game opened as an encounter but who has no lines of his own is never
-- given a kind guessed from his name (Shadetooth is a raptor, not a ghost)
function Rc.Prop(foe, story, events)
    if type(foe) ~= "string" or foe == "" then return nil end
    local F = ns.narratorFalls
    local lord = F and F.Lord and F.Lord(foe)
    if type(lord) == "table" and type(lord.hook) == "string" and lord.hook ~= "" then return lord.hook, "lord" end
    if not lord and Rc.IsLord(foe, story, events) then return nil end
    local key = ns.FoeKind and ns.FoeKind(foe)
    if key then
        for _, k in ipairs(ns.FOE_KINDS or {}) do
            if k.key == key then
                if type(k.hook) == "string" and k.hook ~= "" then return k.hook, "kind" end
                break
            end
        end
    end
    return nil
end

-- The foe as it reads in a sentence: a lord by his name ("Lady
-- Anacondra"), a creature with its article ("a Murloc Tidehunter"; the
-- capital goes on the article). events: the run's events, where a foe
-- the game opened as an encounter is a lord though the book never saw him fall
function Rc.FoeWord(foe, story, events)
    local F = ns.narratorFalls
    if F and F.Lord and F.Lord(foe) then return foe end
    if Rc.IsLord(foe, story, events) then return foe end
    local W = ns.NarratorWords and ns.NarratorWords()
    return W and W.A and W.A(foe) or foe
end

function Rc.Won(events)
    local lastKill
    for _, e in ipairs(type(events) == "table" and events or {}) do
        if e.kind == "bosskill" then lastKill = tonumber(e.t) or 0 end
    end
    if not lastKill then return false end
    for _, e in ipairs(events) do
        if (tonumber(e.t) or 0) > lastKill and (e.kind == "wipe" or e.kind == "reset" or e.kind == "engage") then return false end
    end
    return true
end

-- The book's full name of someone the log may name by a first name only
local function Member(story, name)
    if type(name) ~= "string" or name == "" then return nil end
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        if type(p) == "table" and type(p.name) == "string" and (ns.SameCharacter(p.name, name) or First(p.name) == First(name)) then
            return p.name
        end
    end
    return nil
end
Rc.Member = Member

local function Named(list, who)
    for _, n in ipairs(type(list) == "table" and list or {}) do
        if ns.SameCharacter(n, who) or First(n) == First(who) then return true end
    end
    return false
end

-- The foe the log ties a fall to: the death line's own ("died (fighting
-- X)"), else the lord whose fight it fell in (between his engage and his
-- end), else the next fight or kill line that names them among the fallen
-- and holds one foe. Never a guess: nil when the log does not say.
RECALL.fellTieSecs = 180    -- the fight line is written when the fight ends
function Rc.FallFoe(events, i)
    local d = events[i]
    if not d then return nil end
    if d.foe and d.foe ~= "" then return d.foe end
    local t = tonumber(d.t) or 0
    local lord
    for k = 1, i - 1 do
        local e = events[k]
        if e.kind == "engage" then lord = e.foe
        elseif (e.kind == "bosskill" or e.kind == "wipe" or e.kind == "reset") and e.foe == lord then lord = nil end
    end
    if lord and lord ~= "" then return lord end
    for k = i + 1, #events do
        local e = events[k]
        if (tonumber(e.t) or 0) - t > RECALL.fellTieSecs then break end
        if (e.kind == "fight" or e.kind == "bosskill") and Named(e.fell, d.who) then
            local foe = e.kind == "bosskill" and e.foe or e.foes
            if type(foe) == "string" and foe ~= "" and not foe:find(",", 1, true) and not foe:find(" and ", 1, true)
                and not foe:lower():find("unknown", 1, true) then return foe end
            return nil
        end
    end
    return nil
end

-- (either side of the wipe line: the log may write it before the last
-- of the party is down)
local function InWipe(events, i)
    local t = tonumber(events[i].t) or 0
    for _, e in ipairs(events) do
        if e.kind == "wipe" and math.abs((tonumber(e.t) or 0) - t) <= RECALL.fellInWipe then return true end
    end
    return false
end

-- A friend's falls a memory may tell, in the book's order, one with a hook
-- first: { { foe, hook, from, i }, ... }. who = the book's full name.
-- (1.4, Neon sign-off B5) inside a dungeon or a raid, with the chronicler
-- on, only a fall to a lord is remembered: never one to the trash between
function Rc.LordsOnly(story)
    return Rc.On() and (story.kind == "dungeon" or story.kind == "raid")
end
function Rc.FallsOf(story, ctx, who)
    local out = {}
    local lordsOnly = Rc.LordsOnly(story)
    for i, e in ipairs(ctx.events) do
        local foe = e.kind == "death" and e.who and Member(story, e.who) == who and not InWipe(ctx.events, i) and Rc.FallFoe(ctx.events, i)
        if foe and lordsOnly and not Rc.IsLord(foe, story, ctx.events) then foe = nil end
        if foe then
            local hook, from = Rc.Prop(foe, story, ctx.events)
            out[#out + 1] = { foe = foe, hook = hook, from = from, i = i }
        end
    end
    table.sort(out, function(a, b)
        if (a.hook ~= nil) ~= (b.hook ~= nil) then return a.hook ~= nil end
        return a.i < b.i
    end)
    return out
end

-- ---------------------------------------------------------
-- fell: a friend's fall on a won night
-- ---------------------------------------------------------
-- (1.4) the hook told, as a key for the log (a reunion never tells it again soon)
function Rc.HookKey(foe, hook)
    if not (foe and hook) then return nil end
    return tostring(Rc.Hash(tostring(foe):lower() .. "|" .. tostring(hook):lower()))
end

-- (1.4, Recall 2.0, A-Q6) one fall a book: a known friend's before a
-- stranger's, a lord's blow before a creature's, a blow with a hook before
-- a plain one, then the book's order. A one-run stranger's fall is told
-- only with its hook and by class ("fell.stranger.hook"), and only when
-- no known friend fell.
ns.RegisterRecallKind("fell", { read = function(story, run, ctx)
    local out = {}
    if not Rc.On() or (ctx.size or 0) < 2 or not Rc.Won(ctx.events) then return out end
    local had, best = {}, nil
    for _, e in ipairs(ctx.events) do
        local who = e.kind == "death" and Member(story, e.who)
        if who and not had[who] and not (ctx.me and ns.SameCharacter(who, ctx.me)) then
            had[who] = true
            local known = ctx.known(who)
            for _, f in ipairs(Rc.FallsOf(story, ctx, who)) do
                local class = (not known) and f.hook and Rc.ClassWord and Rc.ClassWord(story, who) or nil
                if known or class then
                    local lord = Rc.IsLord(f.foe, story, ctx.events)
                    local rank = (known and 8 or 0) + (lord and 4 or 0) + (f.hook and 2 or 0)
                    if not best or rank > best.rank or (rank == best.rank and f.i < best.f.i) then
                        best = { rank = rank, f = f, who = who, known = known, class = class }
                    end
                end
            end
        end
    end
    if not best then return out end
    local f, who = best.f, best.who
    local m = { tier = "silver", id = "fell|" .. who:lower(), who = who, person = who,
        group = f.hook and "fell.hook" or "fell.plain",
        facts = { who = true, foe = true, hook = f.hook and true or nil, fell = f.hook and true or nil },
        slots = { foe = Rc.FoeWord(f.foe, story, ctx.events), hook = f.hook }, moment = { words = { f.foe, First(who) } },
        hookKey = Rc.HookKey(f.foe, f.hook) }
    if not best.known then
        m.group, m.facts.class, m.facts.who, m.slots.class = "fell.stranger.hook", true, nil, best.class
    end
    out[1] = m
    return out
end })

-- ---------------------------------------------------------
-- A reunion's callback (the "person" kind, RecallKinds.lua): the last
-- book shared may tell what happened to them there instead of only where
-- it was. Read here; said on the seeded draw (Rc.Callback).
-- ---------------------------------------------------------
function Rc.CallbackOf(story, ctx)
    if not (Rc.On() and ctx.personRole == "last" and ctx.person) then return nil end
    local who = Member(story, ctx.person)
    if not who or not Rc.Won(ctx.events) then return nil end
    -- their fall there, to a foe with a hook
    local f = Rc.FallsOf(story, ctx, who)[1]
    if f and f.hook then
        return { group = "person.fell", facts = { person = true, foe = true, hook = true, fell = true },
            slots = { foe = Rc.FoeWord(f.foe, story, ctx.events), hook = f.hook }, hookKey = Rc.HookKey(f.foe, f.hook) }
    end
    -- a lord who turned you both back there and fell after
    for i, e in ipairs(ctx.events) do
        if e.kind == "wipe" and e.foe then
            for k = i + 1, #ctx.events do
                if ctx.events[k].kind == "bosskill" and ctx.events[k].foe == e.foe then
                    return { group = "person.won", facts = { person = true, foe = true, won = true }, slots = { foe = e.foe } }
                end
            end
        end
    end
    return nil
end

-- Half the draws of a day say the callback, half the plain "last time":
-- the same seed, the same pick
RECALL.callbackOneIn = 2
function Rc.Callback(m, seed)
    if not (m.callback and Rc.On()) then return nil end
    if Rc.Hash(tostring(seed) .. ":callback") % RECALL.callbackOneIn ~= 0 then return nil end
    return m.callback.group, m.callback.facts
end

-- (1.3, Recall R3) A chant another voice took up soon after: nil unless one
-- did, and nil when someone else had the chant going first (then the
-- first voice's line is the one that began it). Returns that voice's line.
function Rc.EchoOf(ctx, u)
    local Talk = Rc.talk
    local word = Talk and Talk.ChantWord(u.text)
    if not word or not u.t then return nil end
    local within = RECALL.talk.echoWithin
    for _, c in ipairs(ctx.chats) do
        if c ~= u and c.t and c.who ~= u.who and c.t < u.t and u.t - c.t <= within and Talk.Says(c.text, word) then return nil end
    end
    for _, c in ipairs(ctx.chats) do
        if c ~= u and c.t and c.who ~= u.who and c.t > u.t and c.t - u.t <= within and Talk.Says(c.text, word) then return c end
    end
    return nil
end
