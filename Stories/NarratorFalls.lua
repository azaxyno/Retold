-- Retold - NarratorFalls.lua (1.3, pass 2a: the fall and kill engine)
-- How the chronicler (plan.voice == 2, Narrator.lua) words a friend's fall
-- and a lord's end. Asked only with the chronicler on: with it off nothing
-- here runs, so an old book sees exactly the rolls it saw before.
--
-- A friend's fall, three layers (PLAN_PASS2 section C):
--   1. the lord's own lines (Banks/Falls/Lords_*.lua, keyed by his name)
--   2. the kind of foe, from its name (FoeKinds.lua -> Bank_FallKinds.lua)
--   3. the situation alone (Bank_FallSits.lua: alone, again, inKill, and
--      after a list of falls cascade, all, frontFirst, mendFirst)
-- The situation decides first where it is the fact that matters (the same
-- person again; the lord died in that fight and no line of his own).
-- THE WORDING RULE (the author, 13 Dec, pass 2): a fall line, a friend's
-- or the reader's own, may paint the foe vividly, its weapon and its nature
-- (cleavers, claws, venom, a cold touch), as the lord or the kind of foe
-- truly is. Never a figure, a mechanic nobody can confirm, a game word,
-- "went down", a long dash or any non-ASCII, and {who} is never given a
-- pronoun by the line. The "own" lines are still kept for the reader's own
-- fall where the game's death recap named that foe (NarratorRead: R.RECAP),
-- the one fall the game tells by its blow.
-- THE VERB RING: a line whose head verb one of the last two falls used is
-- stepped past while another is free, so two falls in a row never read alike.
--
-- A lord's end (Bank_Kills.lua): swift, long, costly, grudge, last, next,
-- or plain, from the kill's own facts; a lord's own kill lines where he has
-- them. "went down" is retired with the chronicler on (it read the same for
-- a friend and a lord): F.Wordings gives pen.Raw the chronicler's own
-- wording of a key (NarratorWords W.lines2) and drops any retired one.
-- Data in, text out. Local only.
local _, ns = ...

local F = {}
ns.narratorFalls = F

-- wordings the chronicler never says (with it on)
F.RETIRED = { "went down" }
-- the head verb of a fall line, the first of these it uses
F.VERBS = { "fell", "dropped", "hit the", "hit", "was lost", "was left", "ended", "cost", "was put", "put", "sent", "lay",
    "sank", "went under", "under went", "down went", "down on", "was on the floor", "on the floor", "missed", "did not see" }
F.RING = 2   -- falls back the verb ring remembers

-- (pass 2b) wordings mended with the chronicler on: { pattern, replacement }
F.MEND = { { "Before it had come {foes}%.", "{foes} had been cleared out of the way first." },
    { "Before them had come {foes}%.", "{foes} had been cleared out of the way first." } }
local function Retired(s)
    s = tostring(s or ""):lower()
    for _, r in ipairs(F.RETIRED) do if s:find(r, 1, true) then return true end end
    return false
end

-- pen.Raw's wordings of `key` with the chronicler on
function F.Wordings(key, bank, lines)
    local W = ns.NarratorWords()
    if not lines and W.lines2 and W.lines2[key] then return W.lines2[key] end
    if type(bank) == "string" then bank = { bank } end
    if type(bank) ~= "table" then return bank end
    local keep = {}
    for _, t in ipairs(bank) do if not Retired(t) then keep[#keep + 1] = t end end
    -- (pass 2b) a wording that reads wrong once its partner is retired
    -- ("Kelris fell. Before it had come Twilight Elementalists.")
    local mended = false
    for i, t in ipairs(keep) do
        for _, m in ipairs(F.MEND) do
            local t2 = t:gsub(m[1], m[2])
            if t2 ~= t then keep[i], mended = t2, true end
        end
    end
    if #keep == #bank and not mended then return bank end
    if #keep > 0 then return keep end
    -- (no wording of it is free: said plainly, never left out)
    local out = {}
    for i, t in ipairs(bank) do out[i] = (t:gsub("went down into", "went into"):gsub("went down", "fell")) end
    return out
end

-- the head verb of a wording (its first known fall verb), or nil
-- (pass 2c: else the word right after a {foe} that opens the line, "{foe} carved
-- {who} open": the kind and lord lines carry verbs of their own)
function F.Verb(t)
    local low, best, at = tostring(t or ""):lower(), nil, nil
    for _, v in ipairs(F.VERBS) do
        local i = low:find(v, 1, true)
        if i and (not at or i < at) then best, at = v, i end
    end
    if not best then best = low:match("^{foe}'?s? (%a+)") or low:match("^{foe} (%a+)") end
    return best
end

-- the wordings whose verb the last falls have not used (all when none is free)
local function Cool(w, lines)
    local ring = w.fallVerbs or {}
    local warm = {}
    for _, v in ipairs(ring) do warm[v] = true end
    local keep = {}
    for _, t in ipairs(lines) do
        local v = F.Verb(t)
        if not (v and warm[v]) then keep[#keep + 1] = t end
    end
    return #keep > 0 and keep or lines
end
local function Said(w, s)
    local v = F.Verb(s)
    if not v then return end
    w.fallVerbs = w.fallVerbs or {}
    table.insert(w.fallVerbs, v)
    while #w.fallVerbs > F.RING do table.remove(w.fallVerbs, 1) end
end

-- a lord's own lines, by name (with or without "the")
function F.Lord(name)
    local key = tostring(name or ""):lower()
    local L = ns.LORD_LINES or {}
    return L[key] or L[(key:gsub("^the ", ""))]
end
-- the kind of a foe by its name (Layer 2), or nil
function F.Kind(name)
    if not name or name == "" then return nil end
    return ns.FoeKind and ns.FoeKind(name) or nil
end

-- a lord's name as a line of his own says it: no look (the line is the look)
local function LordName(pen, W, foe)
    pen.Boss(foe, true)   -- (counts as named, so no look comes after it)
    local article, bare = W.Article(foe)
    return article .. pen.Ink(ns.COLORS and ns.COLORS.boss, bare)
end

-- the foe of a fall: the lord of the fight, else the most of one kind
-- in it, else the one the death line names
function F.FoeOf(w, grp)
    if grp.boss then return grp.boss.foe, true end
    local list = grp.fight and ns.narratorTale.Foes(grp.fight.foes) or {}
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    local name = list[1] and list[1].name or (grp.deaths[1] and grp.deaths[1].foe)
    if name == "" then name = nil end
    return name, name and w.P.boss[name] and true or false
end

-- =========================================================
-- One friend's fall (the single-fall sentence of NarratorRealizeFall)
-- ctx = { foes = the foe as the book names it (Killers), again = true
-- when it is the same person down again, won = the fight was won,
-- noFinish = no wording may say the others finished it }
-- =========================================================
-- (1.3, Pack C W-2) the kinds of foe whose fall lines a road book may say,
-- with the chronicler's switch on (plan.roadKinds, Narrator.lua): the beasts
-- and folk of the open road. Every other road fall is told as it always was.
F.ROAD_KINDS = { "predator", "charger", "venom", "aquatic", "pack", "wild", "soldier", "ogre", "troll", "murloc", "bandit" }
local ROAD = {}
for _, k in ipairs(F.ROAD_KINDS) do ROAD[k] = true end

-- (1.3) the fall bank's wry wordings: one a person a book, never on a defeat
local WRY = { "becoming a habit", "getting to know them", "some practice at it",
    "lonely sort of record", "which was the good part" }
local function IsWry(s)
    for _, m in ipairs(WRY) do if s:find(m, 1, true) then return true end end
    return false
end

function F.One(w, grp, who, ctx)
    local pen, W, P = w.pen, w.W, w.P
    local d = grp.deaths[1]
    local name, isLord = F.FoeOf(w, grp)
    local foes = ctx.foes
    local slots = { who = who, foe = foes, them = ctx.them or "them", their = ctx.their or "their", they = ctx.they or "they", were = ctx.were or "were" }
    local said, tpl
    -- (pass 2c) the lord's and the kind's lines only where the book gave this
    -- fall one of its few slots (F.Slots); every other fall is told by its situation
    local slot = ctx.slot
    local function Try(key, lines, sl)
        lines = type(lines) == "string" and { lines } or lines
        if type(lines) ~= "table" or #lines == 0 then return nil end
        said = pen.Raw(key, sl or slots, Cool(w, lines))
        if said then said = ns.PossessiveS(said) end
        tpl = said and pen.ring and pen.ring[#pen.ring] and pen.ring[#pen.ring].tpl or nil
        if said and key == "fall.v2.sit" and IsWry(said) then
            w.wryFell = w.wryFell or {}
            if grp.wipe or w.wryFell[who] then said = nil else w.wryFell[who] = true end
        end
        return said
    end
    -- (1.3) a road fall: its kind's line where the foe is one of F.ROAD_KINDS, else nil
    if ctx.road then
        local kind = not isLord and F.Kind(name)
        if not (kind and ROAD[kind] and foes) then return nil end
        Try("fall.v2.kind", ns.BankLines("fallkinds", "kind." .. kind, { ["kind:" .. kind] = true }))
        if said then Said(w, tpl or said) end
        return said and W.Cap(said) or nil
    end
    local facts = { foe = foes and true or nil }
    if ctx.again then
        facts["sit:again"] = true
        local g = ns.BankBest("fallsits", "sit.again", facts)
        Try("fall.v2.sit", g and ns.BankLines("fallsits", g, facts))
    end
    if not said and slot then
        local lord = name and isLord and F.Lord(name)
        local own = d and P.Full(d.who) == P.Full(w.you) and ns.narrator.RECAP[d] and d.foe and name and d.foe == name
        if lord then
            local sl = { who = who, foe = LordName(pen, W, name) }
            if own and lord.own then Try("fall.v2.own", lord.own, sl) end
            if not said then Try("fall.v2.lord", lord.fall, sl) end
        end
    end
    if not said and ctx.won and isLord and foes then
        facts["sit:inKill"] = true
        Try("fall.v2.sit", ns.BankLines("fallsits", "sit.inKill", facts))
    end
    -- (1.3) a lord with no lines of his own is never told by a kind guessed
    -- from his name (Shadetooth is a raptor, not a ghost): his situation tells it
    if not said and slot and not isLord then
        local kind = F.Kind(name)
        if kind and foes then
            local kf = { ["kind:" .. kind] = true }
            Try("fall.v2.kind", ns.BankLines("fallkinds", "kind." .. kind, kf))
        end
    end
    if not said then
        facts["sit:alone"] = true
        local g = ns.BankBest("fallsits", "sit.alone", facts)
        local lines = g and ns.BankLines("fallsits", g, facts)
        -- (13 Dec, 379 and the single fall) "finished it without them" only
        -- where the fight was won and no watch-from-the-ground line follows
        -- ("the only one to fall" reads as the whole night: only where the night held one fall)
        if lines and (ctx.noFinish or ctx.notOnly) then
            lines = ns.BankUnclaimed("fallsits", g, lines, { finish = ctx.noFinish and true or nil, only = ctx.notOnly and true or nil })
        end
        Try("fall.v2.sit", lines)
    end
    if said then Said(w, tpl or said) end
    return said and W.Cap(said) or nil
end

-- after a list of falls: what came of it ("sit.cascade", "sit.all") and
-- (once) who it began with, when they stood in front or kept them up
function F.After(w, sit)
    local f = { ["sit:" .. sit] = true }
    local lines = ns.BankLines("fallsits", "sit." .. sit, f)
    if not lines then return nil end
    local s = w.pen.Raw("fall.v2." .. sit, {}, lines)
    return s and w.W.Cap(s) or nil
end
function F.Began(w, grp)
    local d = grp.deaths[1]
    local p = d and w.P.by[w.P.Full(d.who)]
    local role = p and p.role
    if #grp.deaths < 2 or not role then return nil end
    if role == "TANK" then return F.After(w, "frontFirst") end
    if role == "HEALER" then return F.After(w, "mendFirst") end
    return nil
end

-- =========================================================
-- (pass 2c) THE BOOK'S FEW FALL LINES, chosen once a run (the author, 13 Dec):
-- a lord's or a kind's fall line is said at most F.CAP times in a book and
-- F.PAGE_CAP times on Page 1 (the page's are the book's first ones), never
-- the same lord or kind twice in a book (not even for two killers of one
-- fight: the second then is not told by its kind). The slots go, in this order, to:
--   1. the reader's own fall where the game's recap named the foe
--   2. the whole party's falls and the fights where two or more fell
--   3. the first fall of one person alone
-- (in time order inside each). A fight takes all the lines it needs or none.
-- Every other fall is told by its situation (Bank_FallSits) or the plain
-- list. "Killer" is only what the log can hold: A, the foe of the fight
-- (F.FoeOf), and B, the foe the reader's own recap names when it is not A.
-- plan.frame.falls = { list = { { grp, line = "A"|"B", bucket, page } },
--   of = { [grp] = { A = entry, B = entry } } }
-- =========================================================
F.CAP, F.PAGE_CAP = 3, 2
F.SECONDS = 10   -- two falls this close: "Seconds later,"

local function Unique(P, deaths)
    local seen, out = {}, {}
    for _, d in ipairs(deaths or {}) do
        local k = P.Full(d.who)
        if not seen[k] then seen[k] = true out[#out + 1] = d end
    end
    return out
end
F.Unique = Unique

-- the foe of a fall group read from the run alone (as F.FoeOf, before any pen)
local function FoeOfRead(read, grp)
    local P = read.people
    if grp.boss then return grp.boss.foe, true end
    local list = grp.fight and ns.narratorTale.Foes(grp.fight.foes) or {}
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    local name = list[1] and list[1].name or (grp.deaths[1] and grp.deaths[1].foe)
    if name == "" then name = nil end
    return name, name and P.boss[name] and true or false
end

-- which bank a foe's fall line comes from: "lord:<name>", "kind:<key>" or nil
function F.Bucket(name, isLord, single, won)
    if not name then return nil end
    local lord = isLord and F.Lord(name)
    if lord and lord.fall then return "lord:" .. tostring(name):lower() end
    -- (1.3) a lord with no line of his: the situation tells it, never a kind
    -- guessed from his name
    if isLord then return nil end
    local kind = F.Kind(name)
    return kind and ("kind:" .. kind) or nil
end

-- the reader's own fall in a group that the recap named: the death, its foe
local function OwnRecap(read, grp)
    local P = read.people
    for _, d in ipairs(grp.deaths) do
        if P.Full(d.who) == P.Full(P.you) and ns.narrator.RECAP[d] and d.foe and d.foe ~= "" then return d end
    end
end

function F.Slots(read, plan)
    local P = read.people
    local groups = (read.happened and read.happened.groups) or {}
    local cands = {}
    local firstSingle
    for gi, grp in ipairs(groups) do
        local deaths = Unique(P, grp.deaths)
        local whole = #(grp.standing or {}) == 0 and #P.list > 1
        local name, isLord = FoeOfRead(read, grp)
        local won = grp.fight and grp.fight.e and grp.fight.e.outcome == "won"
        local own = OwnRecap(read, grp)
        local c = { grp = grp, i = gi, lines = {} }
        if #deaths == 1 then
            -- one fall: the reader's own (recap) or a friend's
            if own then
                local b = F.Bucket(own.foe, P.boss[own.foe] and true or false, true, won)
                if b then c.lines[1] = { line = "A", bucket = b, foe = own.foe, own = true } c.tier = 1 end
            else
                local b = F.Bucket(name, isLord, true, won)
                if b and not firstSingle then firstSingle = c c.lines[1] = { line = "A", bucket = b, foe = name } c.tier = 3 end
            end
        elseif #deaths >= 2 then
            local first = deaths[1]
            local firstOwn = own and P.Full(first.who) == P.Full(own.who)
            if firstOwn then
                local b = F.Bucket(own.foe, P.boss[own.foe] and true or false, false, won)
                if b then c.lines[1] = { line = "A", bucket = b, foe = own.foe, own = true } end
            else
                local b = F.Bucket(name, isLord, false, won)
                if b then c.lines[1] = { line = "A", bucket = b, foe = name } end
                if b and own and own.foe ~= name then
                    local b2 = F.Bucket(own.foe, P.boss[own.foe] and true or false, false, won)
                    -- (a bank never twice in a book, not even for two killers of one fight)
                    if b2 and b2 ~= b then c.lines[2] = { line = "B", bucket = b2, foe = own.foe, own = true }
                    elseif b2 then
                        -- (pass 2d: both killers in one bank: the reader's own recap, the blow the game
                        -- recorded, takes the line; the others are told plainly round it)
                        c.lines[1] = { line = "A", bucket = b2, foe = own.foe, own = true, reader = true }
                    end
                end
            end
            if #c.lines > 0 then c.tier = own and 1 or 2 end
        end
        if c.tier then cands[#cands + 1] = c end
        c.whole = whole
    end
    table.sort(cands, function(a, b) if a.tier ~= b.tier then return a.tier < b.tier end return a.i < b.i end)
    local out = { list = {}, of = {} }
    local used = {}
    for _, c in ipairs(cands) do
        local lines = c.lines
        local room = F.CAP - #out.list
        -- (pass 2e) a fight that wants two lines but has one slot left, or whose second
        -- bank is taken, keeps one: the reader's own recap if the reader fell in it, else
        -- the first to fall; the others are told by the neutral tails
        local free = {}
        for _, l in ipairs(lines) do if not used[l.bucket] then free[#free + 1] = l end end
        if #free > room then
            local pick
            for _, l in ipairs(free) do if l.own then pick = l break end end
            free = { pick or free[1] }
        end
        if #free > 0 and #free <= room then
            if #free < #lines then
                local l = free[1]
                if l.line == "B" then l.line, l.reader = "A", true end
            end
            out.of[c.grp] = {}
            for _, l in ipairs(free) do
                local e = { grp = c.grp, gi = c.i, line = l.line, bucket = l.bucket, foe = l.foe, own = l.own, reader = l.reader, tier = c.tier }
                out.list[#out.list + 1] = e
                out.of[c.grp][l.line] = e
            end
            for _, l in ipairs(free) do used[l.bucket] = true end
        end
    end
    for i, e in ipairs(out.list) do e.page = i <= F.PAGE_CAP end
    plan.frame = plan.frame or {}
    plan.frame.falls = out
    return out
end
function F.DescribeSlots(plan)
    local fl = plan and plan.frame and plan.frame.falls
    if not fl then return nil end
    local parts = {}
    for _, e in ipairs(fl.list) do
        parts[#parts + 1] = string.format("group %d %s %s %s%s", e.gi or 0, e.line, e.bucket, e.page and "page" or "book", e.own and " own" or "")
    end
    return "fall lines (" .. #fl.list .. " of " .. F.CAP .. ", page " .. F.PAGE_CAP .. "): " .. (#parts > 0 and table.concat(parts, ", ") or "none")
end

-- a bank line with a tail in place of its stop: "..., and Talon fell soon after."
-- (the tags of Page 1 stay after the stop)
function F.Join(sentence, tail)
    if not tail or tail == "" then return sentence end
    local body, stop, tags = tostring(sentence):match("^(.-)([%.!])([%z\1-\31%d]*)$")
    if not body then return sentence end
    return body .. tail .. "." .. (tags or "")
end

-- one name to a sentence: a second {who} becomes the pronoun ("her", "their")
function F.OneName(tpl)
    local _, nWho = tpl:gsub("{who}", "")
    if nWho > 1 then
        local head, tail = tpl:match("^(.*){who}(.-)$")
        if tail:sub(1, 2) == "'s" then return head .. "{their}" .. tail:sub(3) end
        return head .. "{them}" .. tail
    end
    return tpl
end
local function OneNames(lines)
    local out = {}
    for i, t in ipairs(lines) do out[i] = type(t) == "string" and F.OneName(t) or t end
    return out
end

-- the line for one fall of a group (its foe as the book names it)
local function LineFor(w, grp, d, e, foeName)
    local pen, W, P = w.pen, w.W, w.P
    local who = pen.Name(d.who)
    local pr = P.Pron(d.who)
    local isLord = P.boss[e.foe] and true or false
    local slots = { who = who, foe = foeName, them = pr and pr.obj or "them", their = pr and pr.pos or "their" }
    local lord = isLord and F.Lord(e.foe)
    local said, tpl
    local function Try(key, lines, sl)
        if type(lines) ~= "table" or #lines == 0 then return end
        said = pen.Raw(key, sl, OneNames(Cool(w, lines)))
        tpl = said and pen.ring and pen.ring[#pen.ring] and pen.ring[#pen.ring].tpl or nil
    end
    if lord then
        local sl = { who = who, foe = LordName(pen, W, e.foe), them = slots.them, their = slots.their }
        if e.own and lord.own then Try("fall.v2.own", lord.own, sl) end
        if not said then Try("fall.v2.lord", lord.fall, sl) end
    end
    if not said and not isLord then
        local kind = F.Kind(e.foe)
        if kind then Try("fall.v2.kind", ns.BankLines("fallkinds", "kind." .. kind, { ["kind:" .. kind] = true }), slots) end
    end
    if said then Said(w, tpl or said) end
    -- ("the Twilight Acolytes's" is "the Twilight Acolytes'")
    if said then said = said:gsub("(%a)s's(%A)", "%1s'%2") end
    return said and W.Cap(said) or nil
end

-- the tail of a group's line: who else fell after it, and whether anyone stood
local function Tail(w, rest, whole)
    local pen, W = w.pen, w.W
    local f, key, sl = {}, nil, {}
    if #rest == 0 then
        if not whole then return "" end
        key = "tail.noneAll"
    elseif #rest == 1 then
        key = whole and "tail.oneAll" or "tail.one"
        sl.who = pen.Name(rest[1].who)
    else
        -- (two or more: counted, never three names in one fall sentence)
        key = whole and "tail.restAll" or "tail.more"
        sl.n = W.Number(#rest)
    end
    f[key:gsub("%.", ":")] = true
    local lines = ns.BankLines("stitch", key, f)
    return lines and pen.Raw("stitch." .. key, sl, lines) or ""
end

-- the connector before the second killer's sentence, from the two deaths' times
-- (pass 2d) who had already fallen when the reader's own line is told first
local function Before(w, list)
    if #list == 0 then return "" end
    local pen, W = w.pen, w.W
    local key, sl = nil, {}
    if #list == 1 then key, sl.who = "tail.beforeOne", pen.Name(list[1].who)
    else key, sl.n = "tail.beforeMore", W.Number(#list) end
    local f = { [key:gsub("%.", ":")] = true }
    local lines = ns.BankLines("stitch", key, f)
    return lines and pen.Raw("stitch." .. key, sl, lines) or ""
end

local function Connector(w, gap)
    local key = gap <= F.SECONDS and "join.seconds" or "join.later"
    local f = { [key:gsub("%.", ":")] = true }
    local lines = ns.BankLines("stitch", key, f)
    return lines and w.pen.Raw("stitch." .. key, {}, lines) or ""
end

-- A group of falls told with its slots: { s1, s2 (or nil), alt1, alt2 }, or
-- nil (the plain list stands). `deaths`: each one once, in order; `foes`:
-- the fight's foe as the book names it; `plainChain`: the plain sentence of
-- the whole group (Page 1 says it where a line is the book's only).
function F.Group(w, grp, deaths, ctx)
    local fl = w.plan and w.plan.frame and w.plan.frame.falls
    local slots = fl and fl.of[grp]
    if not slots or not slots.A then return nil end
    local pen, W, P = w.pen, w.W, w.P
    local A, B = slots.A, slots.B
    local whole = ctx.whole
    local first = deaths[1]
    local nameA = A.own and (P.boss[A.foe] and pen.Boss(A.foe) or W.A(A.foe)) or ctx.foes
    local out = {}
    if A.reader then
        -- (pass 2d) the reader's own recap wins the line; who fell before and after is told plainly
        local you, at = P.Full(P.you), nil
        for i, d in ipairs(deaths) do if P.Full(d.who) == you then at = i end end
        if not at then return nil end
        local sr = LineFor(w, grp, deaths[at], A, nameA)
        if not sr then return nil end
        local before, after = {}, {}
        for i = 1, #deaths do
            if i < at then before[#before + 1] = deaths[i] elseif i > at then after[#after + 1] = deaths[i] end
        end
        out.s1 = F.Join(F.Join(sr, Before(w, before)), Tail(w, after, whole))
        if not A.page then out.alt1 = ctx.plainChain end
        out.whole = whole
        return out
    end
    local s1 = LineFor(w, grp, first, A, nameA)
    if not s1 then return nil end
    if B then
        -- the reader's own fall, from the foe the recap named
        local you, at = P.Full(P.you), nil
        for i, d in ipairs(deaths) do if P.Full(d.who) == you then at = i end end
        local mid, after = {}, {}
        for i = 2, #deaths do
            if i < at then mid[#mid + 1] = deaths[i] elseif i > at then after[#after + 1] = deaths[i] end
        end
        local nameB = P.boss[B.foe] and pen.Boss(B.foe) or W.A(B.foe)
        local s2 = LineFor(w, grp, deaths[at], B, nameB)
        out.s1 = F.Join(s1, Tail(w, mid, false))
        if s2 then
            local gap = (tonumber(deaths[at].t) or 0) - (tonumber(deaths[at - 1].t) or 0)
            out.s2 = F.Join(Connector(w, gap) .. W.Small(s2), Tail(w, after, whole))
            -- (a connector before a sentence that opens on a name keeps the name's capital)
            out.s2 = W.Cap(out.s2)
        else
            local rest = {}
            for i = 2, #deaths do rest[#rest + 1] = deaths[i] end
            out.s1 = F.Join(s1, Tail(w, rest, whole))
        end
    else
        local rest = {}
        for i = 2, #deaths do rest[#rest + 1] = deaths[i] end
        out.s1 = F.Join(s1, Tail(w, rest, whole))
    end
    -- Page 1: a line that is not one of the page's own is told plainly there
    -- (a fight with two lines, one of them the page's third: the plain list there, whole)
    if not A.page or (out.s2 and not B.page) then
        out.alt1 = ctx.plainChain
        if out.s2 then out.alt2 = " " end
    end
    out.whole = whole
    return out
end

-- =========================================================
-- A lord's end. `key`: the 1.2.0 kill the walk chose (boss.kill,
-- boss.killQuick, boss.killLong, boss.killTries, boss.killAnother,
-- boss.killLord); `foe` the lord as the book names him; returns the
-- sentence or nil (then the 1.2.0 wording stands, retired words out).
-- =========================================================
F.KILL_FROM = { ["boss.kill"] = true, ["boss.killQuick"] = "swift", ["boss.killLong"] = "long", ["boss.killTries"] = "grudge",
    ["boss.killAnother"] = "another", ["boss.killLord"] = true }
function F.Kill(w, e, key, foe, x)
    local from = F.KILL_FROM[key]
    if not from then return nil end
    local pen, W = w.pen, w.W
    local f = { kill = true }
    if type(from) == "string" then f[from] = true end
    if x.costly then f.costly, f.swift = true, nil end
    -- (the lost tries are the story of that fight: told over what it cost)
    if f.grudge then f.costly = nil end
    if x.last then f.last = true end
    -- (a lord's own end, where he has one and nothing harder must be told)
    local lord = F.Lord(e.foe)
    if lord and lord.kill and not f.grudge and not f.costly then
        local own = {}
        for _, t in ipairs(lord.kill) do if t:find("{foe}", 1, true) then own[#own + 1] = t end end
        if #own > 0 then
            local s = pen.Raw("kill.v2.lord", { foe = LordName(pen, W, e.foe) }, own)
            if s and ns.BankHolds(s, "theirs") then pen.theirsBook = true end
            if s then return W.Cap(s) end
        end
    end
    local g = ns.BankBest("kills", "kill", f)
    local lines = g and ns.BankLines("kills", g, f)
    if not lines then return nil end
    local s = pen.Raw("kill.v2", { foe = foe, nth = x.nth }, lines)
    -- ("the place was theirs" once a book: what follows it words around it)
    if s and ns.BankHolds(s, "theirs") then pen.theirsBook = true end
    return s and W.Cap(s) or nil
end

-- =========================================================
-- (1.4) A fall with no run: the open road of a Solo Living Volume
-- (Stories/NarratorVolume.lua). The same three layers as a friend's fall,
-- read from one death's own facts instead of a run's writer state:
--   1. the world (a long fall, deep water, exhaustion, fire, lava, slime):
--      its own group, "sit.world.<cause>", nobody blamed;
--   2. an enemy player: "sit.solo.player", by the full name;
--   3. a foe: the lord's or named foe's own lines (the reader's "own" ones
--      where the game's recap named the blow), else the kind of foe
--      (Bank_FallKinds), else the situation alone ("sit.solo.foe");
--   4. no foe and no cause: "sit.solo".
-- The verb ring is the caller's (`ctx.state.fallVerbs`), so two falls in a
-- row of one volume never read alike. The pick is seeded (`ctx.seed`), so
-- the same death in the same volume reads the same; `ctx.keep` (a wording
-- the volume remembered: { group = "<bank>/<group>", n }) wins while it
-- still exists. Nothing a run's book reads passes through here.
--   F.Solo(death, ctx) -> sentence, "<bank>/<group>", n   (or nil)
--   death: the beat's facts: foe, blow, foeFrom, cause, isPlayer, foeKind
--   ctx:   who (the name as told), them, their, they, were, foe (the foe as
--          the line names it; else worked out here), seed, state, keep
-- =========================================================
F.WORLD = { FALLING = "falling", DROWNING = "drowning", FATIGUE = "fatigue", FIRE = "fire", LAVA = "lava", SLIME = "slime" }

-- which wordings tell this death: bank, group, lines, the {foe} as said
function F.SoloSource(death)
    local W = ns.NarratorWords()
    death = type(death) == "table" and death or {}
    local cause = death.cause and F.WORLD[tostring(death.cause):upper()]
    if cause then
        local g = "sit.world." .. cause
        local lines = ns.BankLines("fallsits", g, { ["world:" .. cause] = true })
        if lines then return "fallsits", g, lines, nil end
    end
    local foe = type(death.foe) == "string" and death.foe ~= "" and death.foe or nil
    if foe and death.isPlayer then
        return "fallsits", "sit.solo.player", ns.BankLines("fallsits", "sit.solo.player", { solo = true, player = true }), foe
    end
    if foe then
        local lord = F.Lord(foe)
        if lord then
            local article, bare = W.Article(foe)
            local said = article .. bare
            local own = (death.blow or death.foeFrom == "recap") and lord.own
            if type(own) == "table" and #own > 0 then return "lord:" .. foe:lower(), "own", own, said end
            if type(lord.fall) == "table" and #lord.fall > 0 then return "lord:" .. foe:lower(), "fall", lord.fall, said end
        end
        -- an elite or a rare is a foe of its own, told by its name; an
        -- ordinary creature is one of a kind ("a Defias Pillager")
        local k = death.foeKind
        local named = k == "elite" or k == "rare" or k == "rareelite" or k == "worldboss"
        local said = named and (select(1, W.Article(foe)) .. select(2, W.Article(foe))) or W.A(foe)
        local kind = not lord and F.Kind(foe)
        if kind then
            local lines = ns.BankLines("fallkinds", "kind." .. kind, { ["kind:" .. kind] = true })
            if lines then return "fallkinds", "kind." .. kind, lines, said end
        end
        return "fallsits", "sit.solo.foe", ns.BankLines("fallsits", "sit.solo.foe", { solo = true, foe = true }), said
    end
    return "fallsits", "sit.solo", ns.BankLines("fallsits", "sit.solo", { solo = true }), nil
end

-- A sentence led in by a phrase ("At Raven Hill,"): the template's first
-- word goes small, a capital slot its small twin ({Their} -> {their})
function F.LeadIn(tpl, phrase)
    tpl, phrase = tostring(tpl or ""), tostring(phrase or "")
    if phrase == "" then return tpl end
    local slot, rest = tpl:match("^{(%u%w*)}(.*)$")
    if slot then
        local small = slot:sub(1, 1):lower() .. slot:sub(2)
        local keep = { Who = true, Place = true, Sub = true, FoeT = true, FoesT = true, First = true }
        if not keep[slot] then tpl = "{" .. small .. "}" .. rest end
    elseif not tpl:match("^I%A") then
        tpl = tpl:gsub("^%u", string.lower)
    end
    return phrase .. " " .. tpl
end

-- The same phrase at the end of the template instead ("... a gift from
-- {name} near {sub}."): only where the template is one plain sentence (no
-- comma, no quote, no place of its own) ending on a full stop, and its last
-- word is not the phrase's first ("laid her out out by").
-- Returns nil where it does not fit, so the caller leads it in instead.
function F.PlaceAtEnd(tpl, phrase)
    tpl, phrase = tostring(tpl or ""), tostring(phrase or "")
    if phrase == "" then return nil end
    if tpl:find("[,;:\"!%?]") or tpl:find("{[sS]ub}") or tpl:find("%.%s") or not tpl:match("[%w}]%.$") then return nil end
    local last, word = tpl:match("(%a+)%.$"), phrase:match("^(%a+)")
    if last and word and last:lower() == word:lower() then return nil end
    return tpl:sub(1, -2) .. " " .. phrase .. "."
end

function F.Solo(death, ctx)
    ctx = type(ctx) == "table" and ctx or {}
    local W = ns.NarratorWords()
    local bank, group, lines, foeSaid = F.SoloSource(death)
    if type(lines) ~= "table" or #lines == 0 then return nil end
    lines = F.Wordings(nil, lines, lines)
    local key = bank .. "/" .. group
    local state = type(ctx.state) == "table" and ctx.state or {}
    local keep = ctx.keep
    local at
    if type(keep) == "table" and keep.group == key and type(keep.n) == "number" and lines[keep.n] then
        at = keep.n
    else
        local cool = Cool(state, lines)
        local pick = cool[(ns.BankHash(ctx.seed or key) % #cool) + 1]
        for i, t in ipairs(lines) do if t == pick then at = i break end end
    end
    local tpl = lines[at]
    -- one name to a sentence: a second {who} becomes the pronoun
    tpl = F.OneName(tpl)
    local atEnd = type(ctx.leadEnd) == "string" and F.PlaceAtEnd(tpl, ctx.leadEnd) or nil
    if atEnd then tpl = atEnd
    elseif type(ctx.leadIn) == "string" and ctx.leadIn ~= "" then tpl = F.LeadIn(tpl, ctx.leadIn) end
    local slots = { who = ctx.who or "someone", foe = ctx.foe or foeSaid or "", them = ctx.them or "them",
        their = ctx.their or "their", they = ctx.they or "they", were = ctx.were or "were" }
    local s = W.Fill(tpl, slots)
    s = ns.PossessiveS(s):gsub("(%a)s's(%A)", "%1s'%2")
    Said(state, lines[at])
    return W.Cap(s), key, at
end
