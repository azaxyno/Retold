-- Retold - NarratorSignals.lua (1.3, the Blackfathom narrator slice, task 2)
-- What a run's facts add up to, before a word is chosen: the signals a
-- narrator with an opinion would react to ("he lost to that lord twice,
-- then nobody fell"), and the spine of the story they point to. Data only:
--  * Sig.Read(read) -> read.signals = { on = { key = true }, facts = { key =
--    what it read }, order = { keys that fired, in Sig.LIST order } } and
--    read.talk (NarratorExchanges.lua, Ex.Talk). Each signal is one entry
--    of Sig.LIST, with the facts it read kept whether it fired or not, so
--    the bench can print why it fired or why it did not.
--  * Sig.Plan(read, plan): the signals that need the story plan (the way
--    back), then plan.spine (Sig.SPINES; plan.archetype is unchanged and
--    the rest of the writer still reads it) and plan.pageSplit (the share
--    of Page 1 talk may take; data only, read by nothing yet).
-- Facts only: counts, names, ids, seconds. No wording, no game term worded
-- into text; how a signal would read in character is noted beside it, and
-- the page that tells it (behind its own switch) words it in the world.
-- Nothing here is random: ties are broken by the Run ID's seed. It reads
-- the run only and stores nothing in the saved data.
--
-- NOT built, and never to be (locked writer rule 3: Forever hides other
-- players' combat log): a friend's health at a lord's fall, drinks counted,
-- any other player's spells or threat (life taps, a mage pulling a foe
-- off the front). No damage meter, no meter addon, no log watcher.
local _, ns = ...

local Sig = {}
ns.narratorSignals = Sig

-- Bounds, each a plain number in one place. Pace and talk were set from
-- the 60 saved runs of the author's real save, the 90 sims and the 19
-- pilots (13 Dec; Dev/WRITER_OVERHAUL_STATE.md, "1.3 signals").
Sig.B = {
    lordReach = 15,
    grudgeFell = 1,      -- falls the winning fight may hold and still be a grudge settled      -- seconds after a lord's fight ends that a fall still belongs to it
    roadMin = 2,         -- road falls needed before "more on the road than at the lords" counts
    oftenMin = 3,        -- falls one person needs for "often down"
    youngGap = 3,        -- steps under the others' mean for "young" (the front or the healing)
    prizeMin = 3,        -- finds of note for one person
    prizeQ = 3,          -- a find of note: this quality or better (blue; greens fall to everyone)
    stepBefore = 120,    -- seconds before a lord's pull that a step is "right before a lord"
    stepPair = 15,       -- seconds: two people stepping up this close stepped up together
    spentReach = 10,     -- seconds after a lord's fall that a [LOW MANA] line still counts
    volleySecs = 30, volleyTurns = 4,
    -- pace: minutes a lord (the run's length over the lords that fell), for a
    -- dungeon with two lords down or more; marathon also from its length alone.
    -- Real dungeons ran 4 to 18 minutes a lord (middle 12), the sims 6 to 22:
    -- brisk is the quickest sixth, marathon the slowest tenth or 1h45 inside.
    brisk = 7, marathon = 17, marathonSecs = 6300,
    -- (a raid night is long by its nature and is never a marathon: the
    -- author, 13 Dec, item 356; its pace is brisk or steady only)
    -- talk: the party's lines an hour. Real dungeons 0 to 154 (middle about
    -- 50), the sims 0 to 63: some from 10, chatty from 45, heavy from 100;
    -- fewer than `quiet` lines in all is never more than some
    some = 10, chatty = 45, heavy = 100, quiet = 8,
    socialShapes = 4,    -- a chatty run with this many exchanges of rp, volley, chant or questions is a social one
}

local function First(s) return (tostring(s or ""):match("^(%S+)") or tostring(s or "")) end
local function Lower(s) return tostring(s or ""):lower() end

-- the lords' fights, { foe, from, to, won }
local function Encounters(read)
    local Tl = ns.tale
    return Tl and Tl.Encounters and Tl.Encounters(read.events or {}) or {}
end

-- is time t inside a lord's fight (or just after it)?
local function AtLord(enc, t, d)
    for _, s in ipairs(enc) do
        if s.to and t >= s.from - 5 and t <= s.to + Sig.B.lordReach then return s end
    end
    local w = d and type(d.group) == "table" and d.group.wipe
    if w and w.foe and w.foe ~= "" then return { foe = w.foe } end
    return nil
end

-- (13 Dec, the author: signals about the party or the place need a real
-- party inside an instance; a solo hero or the open road never fires them)
local function Size(read) return #(((read.people or {}).list) or {}) end
local function Instance(read) return not read.world end

-- the party's own lines between two times
local function LinesBetween(read, a, b)
    local n = 0
    for _, u in ipairs(read.utts or {}) do
        if u.kind == "chat" and u.party and u.t > a and u.t < b then n = n + #(u.parts or { 1 }) end
    end
    return n
end

-- =========================================================
-- The registry: Sig.LIST[i] = { key, Read = fn(read, ctx[, plan]) ->
-- fired, facts; plan = true when it needs the story plan }
-- =========================================================
Sig.LIST = {}
function Sig.Register(key, fn, needsPlan)
    Sig.LIST[#Sig.LIST + 1] = { key = key, Read = fn, plan = needsPlan or nil }
end

-- grudge: a lord that threw them back, then fell with one down at most in that fight
-- (13 Dec, the author: a comeback after two lost tries is not dropped over one
-- fall). clean = nobody fell in the fight that won, for the wording.
-- In character: "Kelris had sent them all back once; the second time he hit the stone and nobody followed him."
-- wayTalk: the party's lines between the last lost try and the pull that won
-- (talk on the way back); a cause may be told only when wayTalk > 0.
Sig.Register("grudge", function(read, ctx)
    local best
    for _, b in ipairs(ns.narrator.Bosses(read.events or {})) do
        if b.killed and (b.failed or 0) >= 1 then
            local win, lastFail
            for _, s in ipairs(ctx.enc) do
                if s.foe == b.foe then
                    if s.won then win = s elseif not win then lastFail = s end
                end
            end
            if win then
                local fell = 0
                for _, d in ipairs(ctx.deaths) do
                    if d.t >= win.from - 5 and d.t <= win.to + Sig.B.lordReach then fell = fell + 1 end
                end
                local g = { foe = b.foe, lost = b.failed, killT = win.to, fellInKill = fell, clean = fell == 0,
                    wayTalk = lastFail and lastFail.to and LinesBetween(read, lastFail.to, win.from) or 0 }
                if fell <= Sig.B.grudgeFell and (not best or g.lost > best.lost or (g.lost == best.lost and g.clean and not best.clean)) then best = g end
                ctx.grudgeSeen = ctx.grudgeSeen or g
            end
        end
    end
    return best ~= nil, best or ctx.grudgeSeen or { lost = 0 }
end)

-- roadFalls: more falls away from the lords than at them.
-- In character: "The flooded halls did more damage than any lord in them."
Sig.Register("roadFalls", function(read, ctx)
    local road, lord, who = 0, 0, {}
    for _, d in ipairs(ctx.deaths) do
        if d.atLord then lord = lord + 1 else road = road + 1 who[d.who] = (who[d.who] or 0) + 1 end
    end
    -- (only inside an instance with lords to measure against)
    local inst = Instance(read) and #ctx.enc > 0
    return inst and road >= Sig.B.roadMin and road > lord, { road = road, lord = lord, who = who }
end)

-- oftenDown: one person with half the falls or more (three at least). The
-- counts and the gap to the next person are kept so a page may tease only
-- when the gap is unmistakable (at most one jab a page, never after a defeat).
-- In character: "Solbrasa spent more of the night on the flagstones than on his feet."
Sig.Register("oftenDown", function(read, ctx)
    local by, list = {}, {}
    for _, d in ipairs(ctx.deaths) do by[d.who] = (by[d.who] or 0) + 1 end
    for who, n in pairs(by) do list[#list + 1] = { who = who, n = n } end
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.who < b.who end)
    local top, nxt = list[1], list[2]
    local f = { total = #ctx.deaths, counts = list }
    if top then
        f.who, f.n, f.next = top.who, top.n, nxt and nxt.n or 0
        f.gap = top.n - f.next
        f.you = top.who == (read.people or {}).you or nil
    end
    -- (a real party only: one hero alone is never "the one who fell most")
    local party = Instance(read) and Size(read) >= 2
    return party and top ~= nil and top.n >= Sig.B.oftenMin and top.n * 2 >= #ctx.deaths and f.gap > 0, f
end)

-- longWayBack: the way back as spirits was long (the plan's way-back fact).
-- In character: "It is a long walk back from Darkshore with nothing but your own ghost for company."
Sig.Register("longWayBack", function(read, ctx, plan)
    local wb = plan and plan.wayBack
    if not wb then return false, {} end
    return wb.long == true, { secs = wb.secs, first = wb.first, place = wb.place, all = wb.all, from = wb.from,
        talk = LinesBetween(read, wb.from or 0, wb.t or 0) }
end, true)

-- comp: a party make-up worth a word (no one healing, no one at the front,
-- two or more of one calling). Only for a party of three or more whose roles
-- are all known. In character: "Three priests and not one of them minded the others' wounds."
Sig.Register("comp", function(read, ctx)
    local list = (read.people or {}).list or {}
    local f = { size = #list, roles = {}, classes = {}, why = {} }
    if read.world or #list < 3 then return false, f end
    local known = true
    for _, p in ipairs(list) do
        local r = Lower(p.role)
        if r == "" or r == "none" then known = false end
        if r == "damager" then r = "dps" end
        f.roles[r] = (f.roles[r] or 0) + 1
        local c = p.classFile or p.class
        if c then c = Lower(c) f.classes[c] = (f.classes[c] or 0) + 1 end
    end
    if known and not f.roles.healer then f.why[#f.why + 1] = "noHealer" end
    if known and not f.roles.tank then f.why[#f.why + 1] = "noFront" end
    local cs = {}
    for c, n in pairs(f.classes) do if n >= 2 then cs[#cs + 1] = c end end
    table.sort(cs)
    for _, c in ipairs(cs) do f.why[#f.why + 1] = "twin:" .. c .. ":" .. f.classes[c] end
    return #f.why > 0, f
end)

-- young: the one at the front or the one healing well under the others.
-- In character: "Mira held the front against foes who had seen more winters than she had."
Sig.Register("young", function(read, ctx)
    local list = (read.people or {}).list or {}
    local best
    for _, p in ipairs(list) do
        local r, lv = Lower(p.role), tonumber(p.level)
        if lv and (r == "tank" or r == "healer") then
            local sum, n = 0, 0
            for _, o in ipairs(list) do
                local ol = tonumber(o.level)
                if o ~= p and ol then sum, n = sum + ol, n + 1 end
            end
            if n >= 2 then
                local gap = sum / n - lv
                if not best or gap > best.gap then best = { who = p.name, role = r, level = lv, others = math.floor(sum / n + 0.5), gap = gap } end
            end
        end
    end
    return best ~= nil and best.gap >= Sig.B.youngGap and not read.world, best or {}
end)

-- pace: brisk, steady or marathon, from minutes a lord. In character:
-- brisk "They were through the halls before the water had settled behind them";
-- marathon "By the end, the torches they came in with had long burned out."
Sig.Register("pace", function(read, ctx)
    local secs = tonumber(read.duration) or 0
    local kills = #((read.happened or {}).kills or {})
    local f = { secs = secs, lords = kills }
    if read.world or kills < 2 then return false, f end
    f.perLord = math.floor(secs / kills / 6 + 0.5) / 10   -- minutes, one decimal
    local raid = type(read.adv) == "table" and read.adv.isRaid == true
    if raid then
        if f.perLord <= Sig.B.brisk then f.pace = "brisk"
        else f.pace = "steady" end
    elseif f.perLord >= Sig.B.marathon or secs >= Sig.B.marathonSecs then f.pace = "marathon"
    elseif f.perLord <= Sig.B.brisk then f.pace = "brisk"
    else f.pace = "steady" end
    return f.pace ~= "steady", f
end)

-- steps: steps in growing inside the run, two people at once, a step right
-- before a lord, and why a step was earned (Tale.EarnedStep, TaleLevels.lua).
-- In character: "Two of them came out of that fight a little taller than they went in."
Sig.Register("steps", function(read, ctx)
    local f = { n = 0, list = {} }
    local ev = read.events or {}
    local Tl = ns.tale
    local P = read.people
    local prev, per = nil, {}
    for _, e in ipairs(ev) do
        if e.kind == "level" and e.who and (not P or P.Is(e.who)) then
            local s = { who = e.who, n = tonumber(e.n), t = e.t }
            if Tl and Tl.EarnedStep then s.why = Tl.EarnedStep(s.n, e, ev, ctx.enc, First((read.adv or {}).char)) end
            for _, x in ipairs(ev) do
                if x.kind == "engage" and x.t >= e.t and x.t - e.t <= Sig.B.stepBefore then s.beforeLord = x.foe break end
            end
            if prev and prev.who ~= s.who and s.t - prev.t <= Sig.B.stepPair then s.pair, f.pair = prev.who, true end
            per[s.who] = (per[s.who] or 0) + 1
            if per[s.who] >= 2 then f.twice = s.who end
            if s.beforeLord then f.beforeLord = true end
            f.list[#f.list + 1] = s
            f.n = f.n + 1
            prev = s
        end
    end
    return f.n > 0, f
end)

-- prizes: one person with three finds of note or more.
-- In character: "Whatever the deep gave up that night, it seemed to give to Tamsin."
Sig.Register("prizes", function(read, ctx)
    local by = {}
    local P = read.people
    for _, it in ipairs(type((read.adv or {}).keyLoot) == "table" and read.adv.keyLoot or {}) do
        if type(it) == "table" and (tonumber(it.q) or 0) >= Sig.B.prizeQ and it.looter then
            local who = P and P.Full(it.looter) or it.looter
            by[who] = (by[who] or 0) + 1
        end
    end
    local best
    local nxt = 0
    for who, n in pairs(by) do
        if not best or n > best.n or (n == best.n and who < best.who) then best = { who = who, n = n } end
    end
    for who, n in pairs(by) do if who ~= best.who and n > nxt then nxt = n end end
    if best then best.next = nxt end
    -- (one person: a tie at the top is nobody's night)
    local party = Instance(read) and Size(read) >= 2
    return party and best ~= nil and best.n >= Sig.B.prizeMin and best.n > nxt, best or {}
end)

-- spent: low mana at a lord's fall (the [LOW MANA] line, written only while
-- Danger lines are on). In character: "Nell had nothing left to give by the
-- time the sea witch went down, and it was just enough."
Sig.Register("spent", function(read, ctx)
    local adv = read.adv or {}
    local anchor
    for _, e in ipairs(read.events or {}) do
        if e.clock and tonumber(e.t) then
            local h, m, s = e.clock:match("^(%d+):(%d+):(%d+)$")
            if h then anchor = (tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)) - e.t break end
        end
    end
    local hits = {}
    if anchor then
        for _, line in ipairs(type(adv.fullTimeline) == "table" and adv.fullTimeline or {}) do
            local plain = ns.StripColors and ns.StripColors(tostring(line or "")) or tostring(line or "")
            local h, m, s, rest = plain:match("^%[(%d+):(%d+):(%d+)%]%s*%[LOW MANA%]%s*(.*)$")
            if h then
                local t = ((tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)) - anchor) % 86400
                local who, pct = rest:match("^(.-) at (%d+)%% mana")
                for _, k in ipairs((read.happened or {}).kills or {}) do
                    if t >= (k.from or k.t) - 5 and t <= k.t + Sig.B.spentReach then
                        hits[#hits + 1] = { who = who, pct = tonumber(pct), foe = k.foe, t = t }
                        break
                    end
                end
            end
        end
    end
    return #hits > 0, { list = hits }
end)

-- =========================================================
-- Reading them
-- =========================================================
function Sig.Read(read)
    if read.signals then return read.signals end
    local H = read.happened or {}
    local ctx = { enc = Encounters(read), deaths = {} }
    for _, d in ipairs(H.deaths or {}) do
        ctx.deaths[#ctx.deaths + 1] = { who = d.who, t = tonumber(d.t) or 0, group = d.group }
    end
    for _, d in ipairs(ctx.deaths) do d.atLord = AtLord(ctx.enc, d.t, d) ~= nil end
    local out = { on = {}, facts = {}, order = {}, ctx = ctx }
    read.signals = out
    local Ex = ns.narratorExchanges
    read.talk = Ex and Ex.Talk and Ex.Talk(read) or nil
    for _, s in ipairs(Sig.LIST) do
        if not s.plan then Sig.Fire(read, s) end
    end
    return out
end

function Sig.Fire(read, s, plan)
    local out = read.signals
    local ok, fired, facts = pcall(s.Read, read, out.ctx, plan)
    if not ok then fired, facts = false, { error = tostring(fired) } end
    out.facts[s.key] = facts
    if fired then
        out.on[s.key] = true
        out.order[#out.order + 1] = s.key
    end
end

-- =========================================================
-- The spine: what the story of this run is about. Today's archetype
-- stays as it is (plan.archetype); plan.spine is beside it. Each spine has
-- a test and a weight; the heaviest that holds wins, the seed breaks a tie.
-- A defeat and a note are what they are and are never re-read.
-- =========================================================
Sig.SPINES = {
    -- in character: "Kelris had beaten them once. Once."
    { key = "grudge_match", weight = 60, test = function(on, f, plan, read) return on.grudge end },
    -- an ordeal (the plan's own: many falls of the whole party, or hours with
    -- heavy falls) that also ran long is the long night first, whoever fell most,
    -- and (13 Dec, once a grudge may hold one fall) before a lord settled inside
    -- it: the grudge is then one of that night's peaks, not its frame.
    -- In character: "It took them most of the night, and the night took its share back."
    { key = "marathon", weight = 62, test = function(on, f, plan, read) return plan.ordeal and on.pace and f.pace.pace == "marathon" end },
    -- in character: "The lords were the easy part. The floor was another matter."
    { key = "errors", weight = 55, test = function(on, f, plan, read) return on.roadFalls or (on.oftenDown and (f.oftenDown.total or 0) >= 4) end },
    -- in character: "They talked their way through the drowned halls more than they fought through them."
    { key = "social", weight = 50, test = function(on, f, plan, read)
        local t = read.talk or {}
        local by = t.byShape or {}
        local lively = (by.rp or 0) + (by.volley or 0) + (by.chant or 0) + (by.questions or 0)
        return t.density == "heavy" or (t.density == "chatty" and lively >= Sig.B.socialShapes)
    end },
    -- in character: "By the end, the torches they came in with had long burned out."
    { key = "marathon", weight = 40, test = function(on, f, plan, read) return on.pace and f.pace.pace == "marathon" end },
    -- in character: "Not one of them saw the stones up close."
    { key = "clean_sweep", weight = 30, test = function(on, f, plan, read)
        return plan.archetype == "clean_sweep" and #(((read.happened or {}).deaths) or {}) == 0
    end },
    -- today's shapes, when none of the above says more
    { key = "gritty_comeback", weight = 10, test = function(on, f, plan, read) return plan.archetype == "gritty_comeback" end },
    { key = "clean_sweep", weight = 5, test = function(on, f, plan, read) return plan.archetype == "clean_sweep" end },
}
-- the share of Page 1 talk may take, by how much was said (data only until
-- the new page reads it); a social spine may take a little more
Sig.PAGE_SPLIT = { silent = 0, some = 0.15, chatty = 0.25, heavy = 0.35, social = 0.1, most = 0.4 }

local function Tie(seed, key)
    local h = tonumber(seed) or 0
    for i = 1, #key do h = (h * 31 + key:byte(i)) % 104729 end
    return h
end

function Sig.Spine(read, plan)
    local a = plan.archetype
    if a == "note" or a == "unfinished_delve" then return a end
    if read.world then
        local d = read.talk and read.talk.density
        if plan.lean == "social" or d == "heavy" then return "social" end
        return a
    end
    local sig = read.signals or {}
    local best, bw, bt
    for _, s in ipairs(Sig.SPINES) do
        local ok, holds = pcall(s.test, sig.on or {}, sig.facts or {}, plan, read)
        if ok and holds then
            local t = Tie(plan.seed, s.key)
            if not best or s.weight > bw or (s.weight == bw and t > bt) then best, bw, bt = s.key, s.weight, t end
        end
    end
    return best or a
end

function Sig.Plan(read, plan)
    if not read.signals then Sig.Read(read) end
    for _, s in ipairs(Sig.LIST) do
        if s.plan then Sig.Fire(read, s, plan) end
    end
    plan.spine = Sig.Spine(read, plan)
    local PS = Sig.PAGE_SPLIT
    local d = read.talk and read.talk.density or "silent"
    local split = PS[d] or 0
    if plan.spine == "social" and split > 0 then split = math.min(PS.most, split + PS.social) end
    plan.pageSplit = split
    return plan
end

-- The signals in plain lines, for the bench and the tests (never shown)
local function Flat(v, depth)
    if type(v) ~= "table" then return tostring(v) end
    if depth > 1 then return "{..}" end
    local ks = {}
    for k in pairs(v) do ks[#ks + 1] = k end
    table.sort(ks, function(x, y) return tostring(x) < tostring(y) end)
    local o = {}
    for _, k in ipairs(ks) do
        if k ~= "group" and k ~= "list" and k ~= "counts" then o[#o + 1] = tostring(k) .. "=" .. Flat(v[k], depth + 1) end
    end
    if v.list then o[#o + 1] = "list#" .. #v.list end
    return "{" .. table.concat(o, " ") .. "}"
end
function Sig.Describe(read, plan)
    local sig = read.signals or Sig.Read(read)
    local out = {}
    for _, s in ipairs(Sig.LIST) do
        out[#out + 1] = (sig.on[s.key] and "+ " or "- ") .. s.key .. " " .. Flat(sig.facts[s.key] or {}, 0)
    end
    local t = read.talk or {}
    out[#out + 1] = "talk lines=" .. tostring(t.lines) .. " perHour=" .. tostring(t.perHour) .. " density=" .. tostring(t.density)
        .. " shapes=" .. Flat(t.byShape or {}, 0)
    if plan then out[#out + 1] = "spine=" .. tostring(plan.spine) .. " archetype=" .. tostring(plan.archetype) .. " pageSplit=" .. tostring(plan.pageSplit) end
    return out
end
