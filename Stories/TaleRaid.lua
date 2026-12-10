local _, ns = ...

-- =========================================================
-- A raid's Page 2 (1.1.0, raid writer, phase 2A): the plain facts the
-- raid's keepsakes are drawn from, built from the raid's facts
-- (NarratorRaidPlan.lua RP.Facts) and its plan, never saved:
--  * TR.Ledger: the boss ledger, two columns, a wing never split;
--    a lord is "fell", "fell at last" (a first kill), "still stands" or
--    "not yet open to you" (rep-gated, never visited: not a failure).
--    The counts of tries live here and nowhere in prose;
--  * TR.Ribbon: at most seven beats: one for each act, the climax, a
--    set milestone and the ending;
--  * TR.Portraits: the friends drawn beside the book, at most four:
--    pinned companions first, then who did most in this raid; the rest
--    of the inner circle is for the pill ("+N company");
--  * TR.Spoils: the spoils highlight, at most four finds, strictly
--    ranked (the company's epics and the disenchanted never).
-- In character a lord is a name on the wall of the hall; the ledger's
-- words are TR.TEXT, one table.
-- =========================================================
local TR = {}
ns.taleRaid = TR

TR.TEXT = { fell = "fell", first = "fell at last", stands = "still stands", locked = "not yet open to you" }
TR.RIBBON_MAX = 7
TR.BEAT_WEIGHT = { driven_back = 30, lord = 20 }
TR.COMPANY_ROWS = 6        -- the owner and the inner circle, at most this many rows
TR.STAMPS = 2              -- the spotlight lords stamped in the ledger
TR.PORTRAITS = 4
TR.SPOILS_MAX = 4

local function Num(v, d) v = tonumber(v) return v or d end

-- ---------------------------------------------------------------
-- The ledger
-- ---------------------------------------------------------------
local function State(b, visited)
    if b.killed then return b.firstKill and "first" or "fell" end
    if b.locked and not visited then return "locked" end
    return "stands"
end

-- raid.journal: every lord of the place { encId, name, wing, order, locked }
-- (the game's own list); the lords met are merged on top by encId
function TR.Ledger(raid)
    local by, order = {}, {}
    local function Slot(id)
        local s = by[id]
        if not s then s = { encId = id } by[id] = s order[#order + 1] = s end
        return s
    end
    for _, j in ipairs(raid.journal or {}) do
        local s = Slot(j.encId)
        s.name, s.wing, s.order, s.locked = j.name, j.wing, Num(j.order, 0), j.locked
    end
    for _, b in ipairs(raid.bosses or {}) do
        local s = Slot(b.encId)
        s.name = s.name or b.name
        s.wing = s.wing or b.wing
        s.order = s.order or Num(b.order, 0)
        s.boss = b
    end
    table.sort(order, function(a, b)
        if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
        return tostring(a.encId) < tostring(b.encId)
    end)
    local wings, wingOf = {}, {}
    for _, s in ipairs(order) do
        local key = s.wing or ""
        local w = wingOf[key]
        if not w then w = { wing = s.wing, bosses = {} } wingOf[key] = w wings[#wings + 1] = w end
        local b = s.boss
        local visited = b and (b.tries or 0) > 0
        -- (shut to the recorder by the journal or by the run's own record)
        local state = State({ killed = b and b.killed, firstKill = b and b.firstKill, locked = s.locked or (b and b.locked) }, visited)
        w.bosses[#w.bosses + 1] = { encId = s.encId, name = s.name, state = state, text = TR.TEXT[state],
            tries = b and b.tries or 0, wipes = b and b.wipes or 0, dur = b and b.dur or 0, killed = b and b.killed or false,
            firstKill = b and b.firstKill or false, locked = state == "locked" }
    end
    -- two columns: wings stay whole; the first column takes wings until it
    -- holds about half of the lords
    local total = 0
    for _, w in ipairs(wings) do total = total + #w.bosses end
    local cols, n = { {}, {} }, 0
    for i, w in ipairs(wings) do
        local c = (n < total / 2 or i == 1) and 1 or 2
        cols[c][#cols[c] + 1] = w
        n = n + #w.bosses
    end
    local killed = 0
    for _, w in ipairs(wings) do for _, b in ipairs(w.bosses) do if b.killed then killed = killed + 1 end end end
    -- how many lords the place holds, only when that is known (its saved
    -- count or its saved list): a place of unknown size has no "of N", and
    -- the lords that were met are never taken for the whole of it
    local known = Num(raid.totalBosses, 0)
    if known <= 0 then known = #(raid.journal or {}) end
    if known > 0 and known < total then known = total end
    return { wings = wings, columns = cols, total = total, killed = killed, known = known > 0 and known or nil }
end

-- ---------------------------------------------------------------
-- The ribbon
-- ---------------------------------------------------------------
function TR.Ribbon(plan, raid)
    if type(plan) ~= "table" then return {} end
    local beats, seen = {}, {}
    local acts = plan.acts or {}
    -- the act a lord ends in, and whether the night's lords carry times
    -- (a saved lord may carry none: the beats then keep the acts' order)
    local function ActN(boss)
        local n
        for _, a in ipairs(acts) do for _, b in ipairs(a.bosses or {}) do if b == boss then n = a.n end end end
        return n
    end
    local timed, lastEnd = false, 0
    for _, b in ipairs(plan.visited or {}) do
        if (b.t or 0) > 0 or (b.tEnd or 0) > 0 then timed = true end
        lastEnd = math.max(lastEnd, b.tEnd or b.t or 0)
    end
    local function Add(b)
        if b.key and seen[b.key] then return end
        if b.key then seen[b.key] = true end
        b.act = b.act or (b.boss and ActN(b.boss)) or #acts
        b.seq = #beats + 1
        beats[#beats + 1] = b
    end
    for _, act in ipairs(plan.acts or {}) do
        local s = act.spot
        if s then
            Add({ kind = s.kind, t = s.t, boss = s.boss, who = s.who, act = act.n, climax = s.climax and true or nil,
                key = s.boss and (tostring(s.boss.encId) .. "|" .. s.kind) or nil })
        end
    end
    -- the climax, when its act's spotlight is something else
    if plan.climaxBoss then
        local has = false
        for _, b in ipairs(beats) do if b.boss == plan.climaxBoss then has = true end end
        if not has then Add({ kind = "lord", t = plan.climaxBoss.tEnd or plan.climaxBoss.t, boss = plan.climaxBoss, climax = true }) end
    end
    for _, ms in ipairs(raid and raid.setMilestones or {}) do
        if ms.kind == "bonus" or ms.kind == "full" then
            Add({ kind = "setMilestone", t = Num(ms.t, lastEnd), ms = ms, key = "set|" .. tostring(ms.kind) })
            break
        end
    end
    -- driven back: every try lost on one lord is one dip carrying its
    -- count (a lord that fell after tries keeps its own beat and carries
    -- the count too); a wall that is told nowhere else gets its dip
    local have = {}
    for _, b in ipairs(beats) do
        if b.boss and (b.boss.wipes or 0) >= 2 then
            b.count = b.boss.wipes
            if b.kind == "wallStand" or b.kind == "singleWipe" then b.kind = "driven_back" end
            have[b.boss] = true
        end
    end
    for _, w in ipairs(plan.wipes or {}) do
        if not have[w.boss] then
            Add({ kind = "driven_back", t = w.boss.t, boss = w.boss, count = w.boss.wipes, key = tostring(w.boss.encId) .. "|driven" })
        end
    end
    table.sort(beats, function(a, b)
        if timed and (a.t or 0) ~= (b.t or 0) then return (a.t or 0) < (b.t or 0) end
        if a.act ~= b.act then return a.act < b.act end
        return a.seq < b.seq
    end)
    -- (more than the ribbon holds: the lightest go, the climax never)
    while #beats > TR.RIBBON_MAX - 1 do
        local drop, w = nil, 1e9
        for i, b in ipairs(beats) do
            if not b.climax then
                local v = (ns.narratorRaidPlan.WEIGHT[b.kind] or TR.BEAT_WEIGHT[b.kind] or 20)
                if v < w then drop, w = i, v end
            end
        end
        if not drop then break end
        table.remove(beats, drop)
    end
    beats[#beats + 1] = { kind = "ending", t = math.huge, key = plan.ending }
    for i, b in ipairs(beats) do b.order = i b.seq = nil end
    return beats
end

-- ---------------------------------------------------------------
-- The portraits
-- ---------------------------------------------------------------
function TR.Portraits(raid, plan)
    local inner = {}
    for _, p in ipairs(raid.inner or {}) do
        local score = Num(p.lines, 0) + Num(p.saves, 0) * 5 + Num(p.spots, 0) * 4
        -- (a spotlight or a save of the plan counts as well)
        for _, m in ipairs(plan and plan.moments or {}) do
            if m.who and m.who == p.who then score = score + (m.kind == "innerSave" and 5 or 2) end
        end
        inner[#inner + 1] = { who = p.who, class = p.class, role = p.role, tag = p.tag, pinned = p.pinned, score = score }
    end
    table.sort(inner, function(a, b)
        if (a.pinned and true or false) ~= (b.pinned and true or false) then return a.pinned and true or false end
        if a.score ~= b.score then return a.score > b.score end
        return tostring(a.who) < tostring(b.who)
    end)
    local picks, more = {}, {}
    for i, p in ipairs(inner) do
        if i <= TR.PORTRAITS then picks[#picks + 1] = p else more[#more + 1] = p end
    end
    return { picks = picks, more = more, innerCount = #inner, companyCount = Num(raid.companyCount, 0) }
end

-- ---------------------------------------------------------------
-- The spoils highlight
-- ---------------------------------------------------------------
-- item: { itemId, name, who, mine, tier "inner" | "company", q (4 epic,
-- 5 legendary), isSet, worn, contested (the recorder rolled and lost it
-- to a friend), iconic (a legend or a quest-starter), disenchanted,
-- milestone ("bonus" | "full") }
local function Rank(it)
    if it.disenchanted then return nil end
    local mine = it.mine and true or false
    local inner = it.tier == "inner"
    if not mine and not inner then return nil end                       -- a stranger's find, never
    local epic = Num(it.q, 0) >= 4
    if mine and (it.isSet or it.iconic or Num(it.q, 0) >= 5) then
        return (it.milestone == "bonus" or it.milestone == "full") and 0 or 1
    end
    if mine and it.worn and epic then return 2 end
    if inner and it.isSet then return 3 end
    -- (the recorder rolled for it and a friend took it home)
    if inner and not mine and it.contested and epic then return 3 end
    if inner and epic then return 4 end
    return nil                                                           -- routine blues and the like
end

function TR.Spoils(raid, seed)
    local ranked = {}
    for i, it in ipairs(raid.loot or {}) do
        local r = Rank(it)
        if r then ranked[#ranked + 1] = { item = it, rank = r, seq = i } end
    end
    seed = Num(seed, 0)
    table.sort(ranked, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        local ra, rb = (a.seq * 31 + seed) % 97, (b.seq * 31 + seed) % 97
        if ra ~= rb then return ra < rb end
        return a.seq < b.seq
    end)
    local out = {}
    for i = 1, math.min(TR.SPOILS_MAX, #ranked) do
        out[i] = ranked[i].item
        out[i].rank = ranked[i].rank
        out[i].setProgress = TR.SetProgress(raid, out[i])
    end
    return { items = out, left = #ranked - #out }
end


-- Consecutive "driven back" beats on one lord are one dip with a count
-- ("driven back three times"); for any ribbon (dungeon or raid): beats
-- carry { kind = "wipe" | "driven_back", boss = name or record }.
function TR.CollapseDrivenBack(beats)
    local out = {}
    for _, b in ipairs(beats or {}) do
        local last = out[#out]
        local dip = b.kind == "wipe" or b.kind == "driven_back"
        if dip and last and (last.kind == "wipe" or last.kind == "driven_back") and last.boss == b.boss then
            last.count = (last.count or 1) + (b.count or 1)
            last.kind = "driven_back"
        else
            if dip then b.count = b.count or 1 end
            out[#out + 1] = b
        end
    end
    for i, b in ipairs(out) do b.order = i end
    return out
end

-- ---------------------------------------------------------------
-- The raid ledger (the middle block of a raid's Page 2): the shape of
-- the night as a badge, a condensed tally and one or two spotlight
-- lords; never the wall of every lord (TR.Ledger keeps those, for the
-- hover and the Journal)
-- ---------------------------------------------------------------
function TR.Tally(raid, plan)
    local led = TR.Ledger(raid)
    local tries, wipes = 0, 0
    for _, b in ipairs(plan and plan.visited or {}) do tries = tries + (b.tries or 0) wipes = wipes + (b.wipes or 0) end
    local stamps = {}
    local spots = {}
    for _, s in ipairs(plan and plan.spots or {}) do if s.climax then table.insert(spots, 1, s) else spots[#spots + 1] = s end end
    for _, s in ipairs(spots) do
        if s.boss and #stamps < TR.STAMPS then
            local dup = false
            for _, x in ipairs(stamps) do if x.boss == s.boss then dup = true end end
            if not dup then stamps[#stamps + 1] = { boss = s.boss, name = s.boss.name, kind = s.kind, climax = s.climax and true or nil,
                state = s.boss.killed and (s.boss.firstKill and "first" or "fell") or "stands", tries = s.boss.tries } end
        end
    end
    -- total: the place's count of lords, nil when it is not known (the tally then reads "N lords fell")
    return { badge = plan and plan.archetype, killed = led.killed, total = led.known, met = led.total, tries = tries, wipes = wipes, stamps = stamps, ledger = led }
end

-- the owner and the inner circle in at most TR.COMPANY_ROWS rows; the
-- rest of the host is one count for the quiet line "and N others of the host"
function TR.Company(raid, plan)
    local pf = TR.Portraits(raid, plan)
    local rows = { { who = raid.me, owner = true } }
    local all = {}
    for _, p in ipairs(pf.picks) do all[#all + 1] = p end
    for _, p in ipairs(pf.more) do all[#all + 1] = p end
    local shown = 0
    for _, p in ipairs(all) do
        if #rows < TR.COMPANY_ROWS then rows[#rows + 1] = p shown = shown + 1 end
    end
    return { rows = rows, others = math.max(0, #all - shown) + Num(raid.companyCount, 0), innerCount = #all }
end

-- the recorder's set piece: how far the set has come (the data; the
-- words, "third piece of the set", are the prose's)
function TR.SetProgress(raid, item)
    local best
    for _, ms in ipairs(raid.setMilestones or {}) do
        if ms.itemId and item.itemId and ms.itemId == item.itemId then return { count = ms.count, total = ms.total, setName = ms.setName, whole = ms.kind == "full" or nil } end
        if not best or Num(ms.count, 0) > Num(best.count, 0) then best = ms end
    end
    if best and item.isSet and item.mine then return { count = best.count, total = best.total, setName = best.setName } end
end

-- (1.1.0 wrap-up) a set made stronger or whole away from the halls since
-- the last raid night: the strongest one, { kind, setName, count, total }
function TR.Away(raid)
    local best
    for _, ms in ipairs(type(raid.pendingMilestones) == "table" and raid.pendingMilestones or {}) do
        if type(ms) == "table" and (ms.kind == "full" or ms.kind == "bonus") and (not best or (ms.kind == "full" and best.kind ~= "full")) then
            best = { kind = ms.kind, setName = type(ms.setName) == "string" and ms.setName or nil, count = ms.count, total = ms.total }
        end
    end
    return best
end

-- the whole second page's facts at once
-- (raids are in Alpha: each part is built on its own, so a fact nobody
-- foresaw empties one block of the page and never the page)
function TR.Page2(raid, plan, seed)
    local page = { kind = "raid" }
    local function Part(key, fn, empty, ...)
        local ok, v = pcall(fn, ...)
        if not ok then
            if ns.Debug then ns.Debug("info", "raid page " .. key .. ": " .. tostring(v)) end
            page.guarded = true
            v = empty
        end
        page[key] = v
    end
    Part("ledger", TR.Ledger, { wings = {}, columns = { {}, {} }, total = 0, killed = 0 }, raid)
    Part("tally", TR.Tally, { killed = 0, tries = 0, wipes = 0, stamps = {}, ledger = page.ledger }, raid, plan)
    Part("ribbon", TR.Ribbon, {}, plan, raid)
    Part("portraits", TR.Portraits, { picks = {}, more = {}, innerCount = 0, companyCount = 0 }, raid, plan)
    Part("company", TR.Company, { rows = {}, others = 0, innerCount = 0 }, raid, plan)
    Part("spoils", TR.Spoils, { items = {}, left = 0 }, raid, seed)
    Part("away", TR.Away, nil, raid)
    return page
end
