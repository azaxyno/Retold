local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.1.0, companions overhaul 3.1): a companion at the fire
-- One more kind (RecallKinds.lua explains the plug). For a book, it looks
-- at the people of its party who are companions now, and at what the
-- bonds say you went through together in that book's hours (Bonds.lua:
-- plain moments such as a hard clear, a long night, a shared fire). The
-- strongest moment of each companion in the book is one memory, worded
-- from the bank group "companion.memory" (copy 3b in
-- Dev/COMPANION_COPY_1.10.md), its moment as a clause "companion.did.*".
--   gold    a pinned companion's big moment, or a fire shared with them
--   silver  anything else the bank can say
-- A companion's own words are added only when the run's log kept a line
-- of theirs worth showing (the same judging every quote goes through),
-- never from a book's text. Nothing here is saved or sent.
-- In character later: only the bank's wording changes.
-- =========================================================
local Rc = ns.recall
local RECALL = ns.RECALL
local First = Rc.First

local SLACK = 600       -- seconds either side of a book's hours

local function Window(story)
    local hi = tonumber(story.endTime) or tonumber(story.lastSeen) or tonumber(story.startTime)
    local lo = tonumber(story.startTime) or hi
    if not (lo and hi) then return nil end
    return lo - SLACK, hi + SLACK
end

-- The strongest moment this companion had inside the window: its name and
-- the clause, or nil
local function Strongest(bond, lo, hi)
    if type(bond) ~= "table" or type(bond.times) ~= "table" or not (ns.moments and ns.moments.ORDER) then return nil end
    for _, kind in ipairs(ns.moments.ORDER) do
        if ns.BankLines("recall", "companion.did." .. kind, { did = true }) then
            for _, t in ipairs(bond.times) do
                local at = tonumber(t.at)
                if at and at >= lo and at <= hi and type(t.kinds) == "table" and t.kinds[kind] then return kind end
            end
        end
    end
    return nil
end

-- Their best line of this run: judged like every other (RecallTalk.lua)
local function BestLine(ctx, name)
    local best
    for _, x in ipairs(ctx.judged) do
        local j, u = x.j, x.u
        if j.tier and not j.own and not j.owned and not j.chant and u.who
            and (ns.SameCharacter(u.who, name) or First(u.who) == First(name))
            and (not best or (tonumber(j.score) or 0) > (tonumber(best.j.score) or 0)) then
            best = x
        end
    end
    return best
end

ns.RegisterRecallKind("companion", { read = function(story, run, ctx)
    local out = {}
    if not (ns.CompanionByName and ns.Bond) then return out end
    local lo, hi = Window(story)
    if not lo then return out end
    local had = {}
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        local name = type(p) == "table" and p.name
        local key = type(name) == "string" and ns.CompanionByName(name) or nil
        if key and not had[key] and not (ctx.me and ns.SameCharacter(name, ctx.me)) then
            had[key] = true
            local kind = Strongest(ns.Bond(key), lo, hi)
            if kind then
                local entry = RetoldDB and RetoldDB.players and RetoldDB.players[key]
                local pinned = type(entry) == "table" and entry.pinned and true or false
                local big = (ns.moments.BIG[kind] or kind == "byTheFire") and true or false
                -- (the clause is chosen when the memory is told, RecallWords.lua: it
                -- steps past the one this companion was last told with)
                local m = { tier = (pinned and big) and "gold" or "silver", id = "companion|" .. tostring(key):lower() .. "|" .. kind,
                    who = name, person = name, score = pinned and 6 or (big and 3 or 1),
                    group = "companion.memory", facts = { companion = true, pinned = pinned or nil },
                    slots = { didKind = kind, full = key } }
                local line = BestLine(ctx, name)
                if line then
                    m.group, m.quote, m.text = "companion.memory.quote", true, line.j.text
                    m.moment = { words = { line.j.text } }
                    m.facts.quote = true
                end
                out[#out + 1] = m
            end
        end
    end
    return out
end })
