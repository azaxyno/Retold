local _, ns = ...

-- =========================================================
-- The short tale, the words for the keepsakes of Page 2 (1.1.0, the
-- two-page overhaul; the copy is Dev/TWO_PAGER_COPY.md, sections 4 to 6).
-- Plain facts in (TaleRibbon.lua, the run's events), a few cozy words out,
-- built when the tale is opened and never saved:
--  * Tale.Lords: one stamp's subtitle for each lord of the place;
--  * Tale.Epithets: two to four words for each of the company, and
--    whether they grew stronger on this road (the star beside the name);
--  * Tale.LabelRibbon: a mark, a short label and a hover for each beat of
--    the ribbon (and a closing "Came home");
--  * Tale.NoteSub: the line under a field note's title.
-- No line names a figure. In character each is a line in a friend's
-- margin ("Held out a long while", "Brought them back").
-- =========================================================
local Tale = ns.tale
local First, BossName = Tale.First, Tale.BossName
local Trim = Tale.Trim

local TIMES = { "once", "twice", "three times", "four times", "five times", "many times" }
local function Times(n) return TIMES[math.max(1, math.min(#TIMES, tonumber(n) or 1))] end
local function List(names)
    if #names == 0 then return "" end
    if #names == 1 then return names[1] end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end
local function Firsts(party)
    local out = {}
    for _, p in ipairs(party or {}) do out[#out + 1] = p.first end
    return out
end
local function Seed(st, key)
    local n = 0
    for c in (tostring(st and (st.runId or st.id) or "") .. tostring(key or "")):gmatch(".") do n = (n * 31 + c:byte()) % 9973 end
    return n
end
local function Pick(st, key, list) return list[Seed(st, key) % #list + 1] end

-- ---------------------------------------------------------
-- What each fight was (1.1.0, two-page polish): plain facts from the
-- run's events, read once for the lords, the ribbon and the fight bars
-- ---------------------------------------------------------
-- The six outcome stamps (Media/Tale/ink-boss-*.png). In character each
-- is the clerk's mark beside a name on the wall: crossed blades for a
-- clean fight, the burning blade for the hardest, the cracked shield for
-- one beaten after it drove them back, the crown for the master of the
-- place, the locked gate for one still standing, the skull for a fall.
Tale.STAMP = { clean = "ink-boss-clean.png", hardest = "ink-boss-hardest.png", comeback = "ink-boss-comeback.png",
    final = "ink-boss-final.png", unfinished = "ink-boss-unfinished.png", fall = "ink-boss-fall.png" }
Tale.QUOTE_AFTER = 90          -- seconds after a lord fell that a line said still belongs to it
Tale.LOOT_AFTER = 120          -- seconds after a lord fell that a find with no source is its drop
Tale.FIGHT_BARS = 3            -- the longest fights compared on the page

local ORD = { "First", "Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh", "Eighth", "Ninth", "Tenth" }
local function Ordinal(n) n = tonumber(n) or 1 return ORD[n] or (n .. "th") end
local function Plural(n, one, many) n = tonumber(n) or 0 return n .. " " .. (n == 1 and one or many) end
local function Plain(s)
    return (ns.StripColors(tostring(s or "")):gsub("^%[(.-)%]$", "%1"):gsub("^%s+", ""):gsub("%s+$", ""))
end
-- 2m 48s, 45s, 1h 12m
function Tale.Span(secs)
    secs = math.floor(tonumber(secs) or 0)
    if secs < 60 then return secs .. "s" end
    local m = math.floor(secs / 60)
    if m < 60 then return m .. "m" .. (secs % 60 > 0 and (" " .. (secs % 60) .. "s") or "") end
    return math.floor(m / 60) .. "h" .. (m % 60 > 0 and (" " .. (m % 60) .. "m") or "")
end
-- how far into the run: "23m in", "1h 5m in"
function Tale.Into(t)
    t = math.floor(tonumber(t) or 0)
    local m = math.floor(t / 60)
    if m < 1 then return "At the start" end
    if m < 60 then return m .. "m in" end
    return math.floor(m / 60) .. "h" .. (m % 60 > 0 and (" " .. (m % 60) .. "m") or "") .. " in"
end
-- a line said, as typed (never cut for its words; only for its length),
-- or nil for one the page's fonts cannot draw
local function Said(e)
    local text = Plain(e and e.text)
    if #text < 4 or text:find("[\128-\255]") or select(2, text:gsub("%a", "")) < 3 then return nil end
    if #text > 110 then text = text:sub(1, 107):gsub("%s+%S*$", "") .. "..." end
    return '"' .. text .. '"'
end
local QHEX = { legendary = 5, epic = 4, rare = 3, uncommon = 2 }
local function ItemInk(e)
    local q = QHEX[e and e.rarity or ""]
    local hex = q and ns.QUALITY_HEX and ns.QUALITY_HEX[q]
    local name = Plain(e and e.item)
    return hex and ("|cff" .. hex .. name .. "|r") or name
end
local function Names(list, most)
    most = most or 2
    if #list <= most then return List(list) end
    local head = {}
    for i = 1, most do head[i] = list[i] end
    return table.concat(head, ", ") .. " and " .. (#list - most) .. " more"
end

-- Returns { { foe, name, killed, dur, failed, pct, falls, fallen, t, i,
-- outcome, longest, quickest, loot, quote } } in the order they were met,
-- and a lookup by foe; nil when the recording is not kept.
-- (pass 2c) each fight's span by the one definition (ns.narrator.KillDur), for
-- the Hardest Fight row: kept beside the fight, not in it
Tale.SPAN = setmetatable({}, { __mode = "k" })
function Tale.FightFacts(st, ev, party)
    local R = ns.narrator
    local bosses = ev and R and R.Bosses and R.Bosses(ev) or nil
    if not bosses then return nil end
    local ours, open = {}, true
    for _, p in ipairs(party or {}) do ours[p.first], open = true, false end
    local out, by, timed, lastKilled = {}, {}, {}, nil
    for _, b in ipairs(bosses) do
        if b.killed or (b.pulls or 0) > 0 or (b.failed or 0) > 0 then
            local f = { foe = b.foe, name = BossName(b.foe), killed = b.killed and true or false, dur = tonumber(b.dur),
                failed = b.failed or 0, pct = b.pct, falls = 0, fallen = {}, i = b.last, t = ev[b.last] and ev[b.last].t }
            Tale.SPAN[f] = tonumber(b.span)
            for i = b.first, b.last do
                local e = ev[i]
                if e and e.kind == "death" and e.who and (open or ours[First(e.who)]) then
                    f.falls = f.falls + 1
                    local who = First(e.who)
                    local dup = false
                    for _, x in ipairs(f.fallen) do if x == who then dup = true end end
                    if not dup then f.fallen[#f.fallen + 1] = who end
                end
            end
            if f.killed then
                lastKilled = f
                if (f.dur or 0) > 0 then timed[#timed + 1] = f end
            end
            out[#out + 1] = f
            by[b.foe] = f
        end
    end
    -- (the longest and the quickest, when there are two fights to compare)
    if #timed >= 2 then
        local long, quick = timed[1], timed[1]
        for _, f in ipairs(timed) do
            if f.dur > long.dur then long = f end
            if f.dur < quick.dur then quick = f end
        end
        long.longest = true
        if quick ~= long then quick.quickest = true end
    end
    -- the master of the place: the one its story ends with where that is
    -- known (BossWords.lua), else the last lord to fall
    local place = st and (st.instanceName or st.zone)
    local master = ns.LastLords and ns.LastLords(place) or nil
    if not master and st and st.zone and ns.LastLords then place = st.zone; master = ns.LastLords(place) end
    local function IsCrown(n) return ns.IsLastLord and ns.IsLastLord(place, n) end
    -- (a known crown that is not among the fallen lords, by a name that
    -- does not match, never leaves the run without its final stamp: the
    -- last lord to fall wears it)
    local crowned = false
    if master then
        for _, f in ipairs(out) do
            if f.killed and (IsCrown(f.foe) or IsCrown(f.name)) then crowned = true end
        end
    end
    if not crowned and master and #master == 1 then master = nil end
    for _, f in ipairs(out) do
        local final = f.killed and ((master and (IsCrown(f.foe) or IsCrown(f.name))) or (not master and f == lastKilled))
        if not f.killed then f.outcome = "unfinished"
        elseif final then f.outcome = "final"
        elseif f.failed > 0 then f.outcome = "comeback"
        elseif f.longest then f.outcome = "hardest"
        else f.outcome = "clean" end
        -- what it dropped, and the first line said after it fell
        if f.killed and f.i then
            local loot, killT = {}, tonumber(f.t) or 0
            for i = f.i + 1, #ev do
                local e = ev[i]
                local dt = (tonumber(e.t) or killT) - killT
                if e.kind == "bosskill" or e.kind == "engage" then break end
                if e.kind == "loot" and e.item and not e.questItem then
                    if (e.from and Plain(e.from):lower() == f.foe:lower()) or (not e.from and e.rarity and dt <= Tale.LOOT_AFTER) then
                        loot[#loot + 1] = ItemInk(e)
                    end
                end
                if e.kind == "chat" and not f.quote and dt <= Tale.QUOTE_AFTER then
                    local q = Said(e)
                    if q then f.quote = q .. " " .. First(e.who) end
                end
                if dt > math.max(Tale.QUOTE_AFTER, Tale.LOOT_AFTER) then break end
            end
            f.loot = loot
        end
    end
    return out, by
end

-- What a lord's stamp says under the mouse: never its name or its line
-- on the page again, only what is behind them
function Tale.FightLines(f)
    local lines = {}
    if not f then return lines end
    if f.killed then
        local pace = (f.dur or 0) > 0 and Tale.Span(f.dur) or nil
        if pace and f.longest then pace = pace .. ", the longest fight"
        elseif pace and f.quickest then pace = pace .. ", the quickest fight" end
        if pace then lines[#lines + 1] = pace end
        local tries = Ordinal(f.failed + 1) .. " try"
        if f.failed > 0 then tries = tries .. ", " .. Plural(f.failed, "wipe", "wipes") end
        if f.falls > 0 then
            tries = tries .. ", " .. Plural(f.falls, "fall", "falls") .. " (" .. Names(f.fallen, 3) .. ")"
        else
            tries = tries .. ", nobody fell"
        end
        lines[#lines + 1] = tries
        if f.loot and #f.loot > 0 then lines[#lines + 1] = "Dropped " .. Names(f.loot, 2) end
        if f.quote then lines[#lines + 1] = "|cff" .. "6b5236" .. f.quote .. "|r" end
    else
        local tries = math.max(1, f.failed)
        lines[#lines + 1] = "Tried " .. Times(tries) .. (f.pct and (", the last try left it at " .. f.pct .. "%") or "")
        if f.falls > 0 then lines[#lines + 1] = Plural(f.falls, "fall", "falls") .. " (" .. Names(f.fallen, 3) .. ")" end
    end
    if f.t then lines[#lines + 1] = "|cff6b5236" .. Tale.Into(f.t) .. "|r" end
    return lines
end

-- The longest fights for the bars: { { name, dur, outcome } }, longest
-- first; empty when fewer than two fights carry a length
function Tale.LongestFights(fights)
    local list = {}
    for _, f in ipairs(fights or {}) do
        if f.killed and (f.dur or 0) > 0 then list[#list + 1] = f end
    end
    if #list < 2 then return {} end
    table.sort(list, function(a, b) return a.dur > b.dur end)
    local out = {}
    for i = 1, math.min(Tale.FIGHT_BARS, #list) do
        local f = list[i]
        out[i] = { name = f.name, dur = f.dur, outcome = f.outcome, lines = Tale.FightLines(f) }
    end
    return out
end

-- ---------------------------------------------------------
-- The lords of the place
-- ---------------------------------------------------------
Tale.LORD_LONG, Tale.LORD_SHORT = 150, 40      -- seconds a fight lasted
Tale.LORDS_MAX = 6

-- Returns { { name, sub, fell, outcome, mark, lines } } in the order they
-- were met (fights: Tale.FightFacts, read once by the caller)
function Tale.Lords(st, ev, falls, party, fights)
    local out = {}
    if type(st) ~= "table" then return out end
    local who = Firsts(party)
    local together = #who >= 3 and "Fell to the company" or ("Fell to " .. List(who))
    if #who == 0 then together = "Fell to the company" end
    if fights == nil and ev then fights = Tale.FightFacts(st, ev, party) end
    if fights and #fights > 0 then
        for _, f in ipairs(fights) do
            local sub
            if not f.killed then sub = "Still standing when they left"
            elseif f.failed > 0 then sub = "Fell at last, after driving them back " .. Times(f.failed)
            elseif f.falls > 0 then sub = "It cost them a fall before it went down"
            elseif (f.dur or 0) >= Tale.LORD_LONG then sub = "Held out a long while"
            elseif (f.dur or 0) > 0 and f.dur < Tale.LORD_SHORT then sub = "Fell quickly"
            elseif (falls and falls.n or 0) == 0 then sub = "Fell with everyone still standing"
            else sub = together end
            out[#out + 1] = { name = f.name, sub = sub, fell = f.killed, outcome = f.outcome,
                mark = Tale.STAMP[f.outcome], lines = Tale.FightLines(f) }
        end
    else
        local kills = type(st.bossKills) == "table" and st.bossKills or {}
        local place = st.instanceName or st.zone
        local master = ns.LastLords and ns.LastLords(place) or nil
        if not master and st.zone and ns.LastLords then place = st.zone; master = ns.LastLords(place) end
        if master and #master == 1 then
            local seen = false
            for _, name in ipairs(kills) do if ns.IsLastLord(place, name) then seen = true end end
            if not seen then master = nil end
        end
        for i, name in ipairs(kills) do
            if type(name) == "string" and name ~= "" then
                local final = (master and ns.IsLastLord(place, name)) or (not master and i == #kills)
                local outcome = final and "final" or "clean"
                out[#out + 1] = { name = BossName(name), sub = together, fell = true, outcome = outcome, mark = Tale.STAMP[outcome] }
            end
        end
    end
    return out
end

-- ---------------------------------------------------------
-- The company: an epithet each, the star
-- ---------------------------------------------------------
-- Sets p.epithet, p.epithetTip (nil when nothing fits: a name with no
-- tag is better than a guess) and p.grew on each of the party.
-- What one voice kept doing (Tale.Voices), as words for the company
-- (copy 4.1, row 1; at most two of the party, as the narrator chose)
Tale.VOICE_EPITHET = {
    leading = { "Called the way", "Led from the front", "Kept them in order", tip = "Called the way and the targets more than anyone." },
    lost = { "Always asking the way", "Took the long way", "Never quite sure where", tip = "Asked the way more than once." },
    hurrying = { "Kept them moving", "Always a step ahead", "In no mood to wait", tip = "Urged the others on, again and again." },
    mana = { "Ran dry", "Called for a breather", "Needed a moment, often", tip = "Asked for a moment to recover, more than once." },
}
-- What they did all through it, by the role the run saw (copy 4.1, row 3)
Tale.ROLE_EPITHET = {
    TANK = { "Held the line", "Stood in front", tip = "Stood between the others and harm." },
    HEALER = { "Kept them standing", "Mended every hurt", tip = "Kept the others on their feet." },
}
function Tale.Epithets(party, st, ev, spoils, scenes, voices)
    local fell, fellAt, rez, rezBy, grew = {}, {}, {}, {}, {}
    local last = 0
    for _, e in ipairs(ev or {}) do
        last = math.max(last, tonumber(e.t) or 0)
        if e.kind == "death" and e.who then
            local f = First(e.who)
            fell[f] = (fell[f] or 0) + 1
            fellAt[f] = tonumber(e.t) or 0
        elseif e.kind == "rez" and e.who and e.target then
            local t = First(e.target)
            rez[t] = rez[t] or {}
            table.insert(rez[t], First(e.who))
            rezBy[First(e.who)] = rezBy[First(e.who)] or {}
            table.insert(rezBy[First(e.who)], t)
        elseif e.kind == "level" and e.who then
            grew[First(e.who)] = true
        end
    end
    for _, sc in ipairs(scenes or {}) do
        for _, b in ipairs(sc.levels or {}) do grew[First(b.who)] = true end
    end
    local best = type(spoils) == "table" and spoils[1] or nil
    local voiceOf = {}
    for _, th in ipairs(type(voices) == "table" and voices or {}) do
        if th.who and Tale.VOICE_EPITHET[th.kind] then voiceOf[First(th.who)] = voiceOf[First(th.who)] or th.kind end
    end
    local deep = type(st) == "table" and (st.kind == "dungeon" or st.kind == "raid")
    for _, p in ipairs(party or {}) do
        local f = p.first
        p.grew = grew[f] or false
        p.epithet, p.epithetTip = nil, nil
        local E = function(a, b, tip) p.epithet, p.epithetTip = Pick(st, f, { a, b }), tip end
        local v = voiceOf[f] and Tale.VOICE_EPITHET[voiceOf[f]]
        local r = deep and Tale.ROLE_EPITHET[p.role or ""]
        if v then
            p.epithet, p.epithetTip = Pick(st, f, { v[1], v[2], v[3] }), v.tip
        elseif (fell[f] or 0) >= 2 then
            E("Kept getting back up", "Down, and up again", "Fell " .. Times(fell[f]) .. ", and went on.")
        elseif fell[f] == 1 and rez[f] then
            E("Fell, and rose again", "Brought back to stand", "Fell, and was brought back by " .. List(rez[f]) .. ".")
        elseif fell[f] == 1 and last > 0 and fellAt[f] >= last - 30 then
            E("Fell at the last", "Went down fighting", "Fell, and the road ended there.")
        elseif rezBy[f] then
            E("Brought them back", "Called the fallen back", "Brought " .. List(rezBy[f]) .. " back to their feet.")
        elseif best and best.who and First(best.who) == f then
            E("Came home richer", "Found something good", tostring(best.name or "A find") .. " went to " .. f .. ".")
        elseif r then
            E(r[1], r[2], r.tip)
        elseif p.grew then
            E("Grew stronger", "Came home stronger", f .. " grew stronger on this road.")
        end
    end
    return party
end

-- What backs each of the company's line (1.1.0 polish), from the run's
-- events: p.said (lines spoken), p.saidRank (1 the most), p.share (0 to
-- 1 of the one who said the most), p.bestLine, and p.facts: the lines
-- their row says under the mouse (falls and to what, who they raised,
-- how much they said, their best line, finds and levels)
local RANK = { "the most of anyone", "the second most", "the third most" }
function Tale.CompanyFacts(party, ev)
    if type(party) ~= "table" or not ev then return party end
    local said, best, fellTo, raised, finds, lv = {}, {}, {}, {}, {}, {}
    for _, e in ipairs(ev) do
        local f = e.who and First(e.who)
        if e.kind == "chat" and f then
            said[f] = (said[f] or 0) + 1
            local q = Said(e)
            -- (their best line: the fullest one the page can draw)
            if q and (not best[f] or #q > #best[f]) then best[f] = q end
        elseif e.kind == "death" and f then
            fellTo[f] = fellTo[f] or {}
            -- (13 Dec, R5: a fall whose foe the log never named is counted, never worded as a foe)
            local foe = e.foe and e.foe ~= "" and BossName(e.foe) or "\1"
            fellTo[f][foe] = (fellTo[f][foe] or 0) + 1
            fellTo[f].n = (fellTo[f].n or 0) + 1
            fellTo[f].order = fellTo[f].order or {}
            if fellTo[f][foe] == 1 then table.insert(fellTo[f].order, foe) end
        elseif e.kind == "rez" and f and e.target then
            raised[f] = raised[f] or {}
            table.insert(raised[f], First(e.target))
        elseif e.kind == "loot" and f and e.item and not e.questItem and e.rarity then
            finds[f] = finds[f] or {}
            table.insert(finds[f], ItemInk(e))
        elseif e.kind == "level" and f and tonumber(e.n) then
            lv[f] = lv[f] or {}
            lv[f].from = math.min(lv[f].from or 999, tonumber(e.n) - 1)
            lv[f].to = math.max(lv[f].to or 0, tonumber(e.n))
        end
    end
    local order = {}
    for _, p in ipairs(party) do if (said[p.first] or 0) > 0 then order[#order + 1] = p end end
    table.sort(order, function(a, b) return (said[a.first] or 0) > (said[b.first] or 0) end)
    local top = order[1] and said[order[1].first] or 0
    for i, p in ipairs(order) do p.saidRank = i end
    for _, p in ipairs(party) do
        local f = p.first
        p.said = said[f] or 0
        p.share = top > 0 and p.said / top or 0
        p.bestLine = best[f]
        local facts = {}
        local fl = fellTo[f]
        if fl and fl.n then
            local bits, more = {}, fl["\1"]
            for _, foe in ipairs(fl.order) do
                if foe ~= "\1" then bits[#bits + 1] = Times(fl[foe]) .. " to " .. foe end
            end
            if #bits == 0 then
                facts[#facts + 1] = "Fell " .. Times(fl.n) .. "."
            else
                if more then bits[#bits + 1] = Times(more) .. " more" end
                facts[#facts + 1] = "Fell " .. Times(fl.n) .. (#bits > 1 and (": " .. List(bits)) or (" to " .. fl.order[1]))
            end
        end
        if raised[f] then facts[#facts + 1] = "Brought " .. Names(raised[f], 3) .. " back" end
        if p.said > 0 then
            local rank = #order > 1 and RANK[p.saidRank or 0]
            facts[#facts + 1] = Plural(p.said, "line", "lines") .. " said" .. (rank and (", " .. rank) or "")
        end
        if p.bestLine then facts[#facts + 1] = "|cff6b5236" .. p.bestLine .. "|r" end
        if finds[f] then facts[#facts + 1] = "Won " .. Names(finds[f], 2) end
        local l = lv[f]
        if l then
            facts[#facts + 1] = (l.to - l.from > 1) and ("Grew from level " .. l.from .. " to " .. l.to) or ("Reached level " .. l.to)
        end
        p.facts = facts
    end
    return party
end

-- ---------------------------------------------------------
-- The tallies of the run ledger (1.1.0, Page 2 Ledger v2): plain counts
-- from the run's events, read once when the tale is opened, never saved.
--  * falls per foe: deadliestFoe = { foe, n, who = { first names }, t }
--    (in character: "the foe that cost them most");
--  * raisings per person: topRez = { who, n, targets }, and p.rezzes
--    on each of the company ("brought N of them back");
--  * p.falls on each of the company (the lines, or run.deathsBy when it
--    knows more), and the run's total: their sum, never less than Page 1
--    tells (a fall no name carries is out.unplaced).
-- ---------------------------------------------------------
-- (10 Dec) the foe a wipe fell to: its own line's, else the lost fight
-- written near it ("[FIGHT] vs Twilight Acolyte (134s) ... defeat")
Tale.WIPE_NEAR = 60
function Tale.WipeFoe(ev, w)
    if type(w) ~= "table" then return nil end
    if w.foe and w.foe ~= "" then return BossName(w.foe) end
    local t, best, gap = tonumber(w.t), nil, nil
    if not t then return nil end
    for _, e in ipairs(ev or {}) do
        if e.kind == "fight" and e.outcome ~= "won" and e.outcome ~= "left" and tonumber(e.t) and type(e.foes) == "string" then
            local d = math.abs(e.t - t)
            if d <= Tale.WIPE_NEAR and (not gap or d < gap) then best, gap = e.foes, d end
        end
    end
    best = best and Trim((best:match("^([^,]+)") or best))
    return best and best ~= "" and BossName(best) or nil
end
-- (a fall in a wipe's last moments is the wipe foe's, whatever its own line says)
Tale.WIPE_SPAN = { before = 45, after = 30 }
local function WipeFoes(ev)
    local out = {}
    for _, w in ipairs(ev or {}) do
        if w.kind == "wipe" and tonumber(w.t) then
            local foe = Tale.WipeFoe(ev, w)
            if foe then
                for i, e in ipairs(ev) do
                    if e.kind == "death" and tonumber(e.t) and e.t >= w.t - Tale.WIPE_SPAN.before and e.t <= w.t + Tale.WIPE_SPAN.after then out[i] = foe end
                end
            end
        end
    end
    return out
end
function Tale.Tallies(st, ev, party, falls)
    local out = { falls = falls and falls.n or 0 }
    local byFoe, order, fellBy, rezBy, rezTo, rezOrder = {}, {}, {}, {}, {}, {}
    local inWipe = WipeFoes(ev)
    for i, e in ipairs(ev or {}) do
        if e.kind == "death" and e.who then
            local f = First(e.who)
            fellBy[f] = (fellBy[f] or 0) + 1
            local foe = inWipe[i] or (e.foe and BossName(e.foe)) or ""
            if foe ~= "" then
                local d = byFoe[foe]
                if not d then
                    d = { foe = foe, n = 0, who = {}, t = tonumber(e.t), i = i }
                    byFoe[foe] = d
                    order[#order + 1] = d
                end
                d.n = d.n + 1
                local dup = false
                for _, x in ipairs(d.who) do if x == f then dup = true end end
                if not dup then d.who[#d.who + 1] = f end
            end
        elseif e.kind == "rez" and e.who then
            local f = First(e.who)
            if not rezBy[f] then rezOrder[#rezOrder + 1] = f end
            rezBy[f] = (rezBy[f] or 0) + 1
            rezTo[f] = rezTo[f] or {}
            if e.target then table.insert(rezTo[f], First(e.target)) end
        end
    end
    -- the foe that cost the most falls (the first met wins a tie)
    for _, d in ipairs(order) do
        if not out.deadliestFoe or d.n > out.deadliestFoe.n then out.deadliestFoe = d end
    end
    for _, f in ipairs(rezOrder) do
        if not out.topRez or rezBy[f] > out.topRez.n then out.topRez = { who = f, n = rezBy[f], targets = rezTo[f] } end
    end
    -- each of the company's falls: the lines, or the saved count when it knows more
    local run = ns.StoryRun and type(st) == "table" and ns.StoryRun(st) or nil
    local saved = run and type(run.deathsBy) == "table" and run.deathsBy or {}
    if ns.FoldNameCounts then saved = ns.FoldNameCounts(saved, run) or saved end
    local savedBy = {}
    for name, k in pairs(saved) do
        local f = First(name)
        savedBy[f] = math.max(savedBy[f] or 0, tonumber(k) or 0)
    end
    local sum = 0
    for _, p in ipairs(party or {}) do
        p.falls = math.max(fellBy[p.first] or 0, savedBy[p.first] or 0)
        p.rezzes = rezBy[p.first] or 0
        sum = sum + p.falls
    end
    if #(party or {}) > 0 then
        -- (the pages never say fewer than Page 1 tells: a fall no name
        -- carries, from an AI's footer or a paused stretch, is kept as
        -- "unplaced" and said on the hover, never given to someone)
        out.unplaced = math.max(0, out.falls - sum)
        out.reconciled = out.unplaced == 0 and sum == out.falls
        if sum > out.falls then out.falls = sum end
        if not out.reconciled and ns.Debug then
            ns.Debug("ui", string.format("tale ledger: falls %d by the count, %d by the company (%d unplaced)", out.falls, sum, out.unplaced))
        end
    end
    return out
end

-- ---------------------------------------------------------
-- The ribbon: a mark, a label and a hover for each beat
-- ---------------------------------------------------------
Tale.RIBBON_MARK = { start = "ink-door.png", boss = "ink-crown.png", fight = "ink-fight.png", wipe = "ink-down.png",
    fall = "ink-death.png", level = "ink-star.png", treasure = "ink-loot.png", ["end"] = "ink-orn-end.png" }

-- a list without its empty places (a nil or false line is left out)
local function Compact(list, n)
    local out = {}
    for i = 1, n or 6 do if list[i] then out[#out + 1] = list[i] end end
    return out
end
-- (1.1.0 polish) what came after a fall: who raised them, or that they
-- ran back, got up again, or that the road ended there
local function Aftermath(ev, i, who)
    if not (ev and i and who) then return nil end
    for k = i + 1, #ev do
        local e = ev[k]
        if e.kind == "rez" and e.target and First(e.target) == who then return "Brought back by " .. First(e.who) end
        if e.kind == "apart" and e.who and First(e.who) == who then
            if e.what == "back" then return "Ran back and found them again" end
            if e.what == "up" then return "Got up again" end
        end
        if e.kind == "death" and e.who and First(e.who) == who then return nil end
        if e.kind == "bosskill" or e.kind == "engage" then
            -- (the next fight began with them in it: they were back)
            return "Back on their feet for the next fight"
        end
    end
    return "The road ended there"
end
-- the place a moment happened in, when the log names one inside the run
local function PlaceAt(ev, i, st)
    local skip = tostring(st and st.instanceName or ""):lower()
    for k = (i or 0), 1, -1 do
        local e = ev[k]
        if e and e.kind == "place" and e.place and e.place:lower() ~= skip then return e.place end
    end
    return nil
end
local function When(ev, i, st)
    local e = ev and i and ev[i]
    if not e then return nil end
    local where = PlaceAt(ev, i, st)
    return Tale.Into(e.t) .. (where and (", in " .. where) or "")
end

-- Each of the company's steps in growing, with the facts behind it
-- (1.1.0): p.levels = { { n, t, when, since, came } } in the order they
-- happened. "since" tells what the road held since their last step (or
-- since setting out): the time, lords that fell, their own falls; "came"
-- lists what they won between this step and the next. Plain facts only.
function Tale.LevelFacts(party, ev, st)
    if type(party) ~= "table" or not ev then return party end
    for _, p in ipairs(party) do
        local list = {}
        for i, e in ipairs(ev) do
            if e.kind == "level" and e.who and First(e.who) == p.first then
                list[#list + 1] = { n = tonumber(e.n), t = tonumber(e.t) or 0, i = i }
            end
        end
        for k, lv in ipairs(list) do
            local from = k > 1 and list[k - 1] or nil
            local lo, hi = from and from.i or 0, lv.i
            local lords, falls = 0, 0
            for j = lo + 1, hi - 1 do
                local e = ev[j]
                if e.kind == "bosskill" then lords = lords + 1
                elseif e.kind == "death" and e.who and First(e.who) == p.first then falls = falls + 1 end
            end
            local came = {}
            local upto = list[k + 1] and list[k + 1].i or #ev + 1
            for j = lv.i + 1, upto - 1 do
                local e = ev[j]
                if e.kind == "loot" and e.who and First(e.who) == p.first and e.item and not e.questItem and e.rarity then
                    came[#came + 1] = ItemInk(e)
                end
            end
            lv.when = When(ev, lv.i, st)
            lv.since = { secs = lv.t - (from and from.t or 0), lords = lords, falls = falls, first = from == nil }
            lv.came = came
        end
        p.levels = list
    end
    return party
end

-- ev and fights are optional (a raid's ribbon is worded without them):
-- with them each stamp says what is behind it under the mouse (b.lines)
function Tale.LabelRibbon(ribbon, party, st, scenes, ev, fights)
    local who = Firsts(party)
    local place = Tale.Place(st.zone, st.instanceName)
    local when = Tale.When(st.startDate)
    local deep = st.kind == "dungeon" or st.kind == "raid"
    local byFoe = {}
    for _, f in ipairs(fights or {}) do byFoe[f.foe] = f byFoe[f.name] = byFoe[f.name] or f end
    for _, b in ipairs(ribbon) do
        local n = b.name or ""
        b.mark = Tale.RIBBON_MARK[b.kind]
        if b.kind == "start" then
            b.label = "Set out"
            b.tip = place .. (when and (", " .. when) or "") .. ". "
                .. (#who > 1 and (List(who) .. " set out together.") or ((who[1] or "They") .. " set out alone."))
        elseif b.kind == "boss" then
            -- (the stamp says how it went: Tale.STAMP; the label is the whole name)
            local f = byFoe[b.full or ""] or byFoe[n]
            local outcome = f and f.outcome or (b.last and "final") or (b.hardest and "hardest") or "clean"
            b.outcome = outcome
            b.mark = Tale.STAMP[outcome]
            b.label = n
            b.tip = n .. " fell to " .. (#who >= 3 and "the company" or (#who > 0 and List(who) or "the company")) .. "."
            if f then b.lines = Tale.FightLines(f) end
        elseif b.kind == "fight" then
            local f = byFoe[b.full or ""] or byFoe[n]
            b.mark = Tale.STAMP[f and f.outcome or "unfinished"] or b.mark
            b.label = "Hardest fight"
            b.tip = "The fight that asked the most of them: " .. n .. "."
            if f then b.title, b.lines = n, Tale.FightLines(f) end
        elseif b.kind == "wipe" then
            local c = tonumber(b.count) or 1
            b.mark = Tale.STAMP.fall
            b.label = c > 1 and ("Driven back " .. Times(c)) or "Driven back"
            b.tip = (n ~= "" and (n .. " drove") or "Something drove") .. " them all back" .. (c > 1 and (" " .. Times(c)) or "") .. ", and they went back in."
            if ev and b.i then
                local f = byFoe[b.full or ""] or byFoe[n]
                local lines = {}
                lines[#lines + 1] = (n ~= "" and ("By " .. n) or "By what stood there")
                    .. (b.pct and (", with " .. b.pct .. "% of it left") or "")
                lines[#lines + 1] = When(ev, b.i, st)
                if f and f.killed then
                    lines[#lines + 1] = f.failed > c and ("They went back in and beat it after " .. Plural(f.failed - c, "more fall", "more falls"))
                        or "They went back in and beat it on the next try"
                elseif f then
                    lines[#lines + 1] = "It still stood when they left"
                end
                b.title, b.lines = n ~= "" and n or "The company", Compact(lines)
            end
        elseif b.kind == "fall" then
            b.mark = Tale.STAMP.fall
            b.label = (b.who or "Someone") .. " fell"
            b.tip = (b.who or "Someone") .. " fell here."
            if ev and b.i then
                local lines = {}
                if b.foe and b.foe ~= "" then
                    lines[#lines + 1] = "To " .. (b.blow and (b.foe .. "'s " .. b.blow) or b.foe)
                end
                lines[#lines + 1] = When(ev, b.i, st)
                lines[#lines + 1] = Aftermath(ev, b.i, b.who)
                b.title, b.lines = b.who or "A fall", Compact(lines)
            end
        elseif b.kind == "level" then
            b.label = (b.who or "Someone") .. " grew"
            b.tip = (b.who or "Someone") .. " grew stronger here."
            b.ember = true
            if ev and b.i then
                b.title = b.who or "A step"
                b.lines = Compact({ b.n and ("Reached level " .. b.n) or "Grew stronger", When(ev, b.i, st) })
            end
        elseif b.kind == "treasure" then
            b.label = n ~= "" and n or "A find"
            b.tip = (n ~= "" and n or "A find") .. (b.who and (" went to " .. b.who .. ".") or ".")
            if ev and b.i then
                b.title = b.who and First(b.who) or "A find"
                b.lines = Compact({ "Their prize of the night", b.from and ("From " .. Plain(b.from)) or false, When(ev, b.i, st) or false })
            end
        end
    end
    local dur = tonumber(ribbon.dur)
    ribbon[#ribbon + 1] = { kind = "end", at = 1, scene = #(scenes or {}) > 0 and #scenes or nil, mark = Tale.RIBBON_MARK["end"],
        label = "Came home",
        tip = deep and ("They came out of " .. place .. (#who > 1 and " together." or ".")) or ("The road ended in " .. place .. "."),
        lines = dur and { (deep and ("They came out of " .. place) or ("The road ended in " .. place)), "After " .. Tale.Span(dur) } or nil,
        title = dur and place or nil }
    return ribbon
end

-- ---------------------------------------------------------
-- The field note's line: {when}, {how long}, {one fact}
-- ---------------------------------------------------------
Tale.NOTE_WHEN = { { 5, "Dawn" }, { 7, "Morning" }, { 11, "Midday" }, { 14, "Afternoon" }, { 17, "Evening" },
    { 20, "Nightfall" }, { 22, "Near midnight" } }
function Tale.NotePart(stamp)
    local h = tonumber(tostring(stamp or ""):match("%s(%d+):%d+"))
    if not h then return nil end
    if h < 3 then return "Past midnight" elseif h < 5 then return "Before dawn" end
    local out
    for _, w in ipairs(Tale.NOTE_WHEN) do if h >= w[1] then out = w[2] end end
    return out
end
function Tale.NoteLong(secs, stamp)
    secs = tonumber(secs) or 0
    if secs <= 0 then return nil end
    if secs < 1800 then return "a short while out" end
    if secs < 5400 then return "a good while out" end
    local h = tonumber(tostring(stamp or ""):match("%s(%d+):%d+")) or 12
    return (h >= 20 or h < 5) and "most of the night out" or "most of the day out"
end
function Tale.NoteFact(st, ev, falls)
    local n = falls and falls.n or 0
    if n > 0 then return (n == 1 and "one fall") or (Tale.Count(n) .. " falls") end
    for _, e in ipairs(ev or {}) do
        if e.kind == "bosskill" then return "a lord brought low" end
    end
    for _, e in ipairs(ev or {}) do
        if e.kind == "level" then return "grew stronger" end
    end
    local errands, new = 0, false
    for _, e in ipairs(ev or {}) do
        if e.kind == "quest" then errands = errands + 1 end
        if e.kind == "place" and e.first then new = true end
    end
    if errands > 0 then return errands == 1 and "an errand done" or "errands done" end
    if new then return "new ground" end
    return "a quiet road"
end
function Tale.NoteSub(st, ev, falls)
    if type(st) ~= "table" then return "" end
    local parts = { Tale.NotePart(st.startDate), Tale.NoteLong(st.duration, st.startDate), Tale.NoteFact(st, ev, falls) }
    local out = {}
    for _, p in ipairs(parts) do if p then out[#out + 1] = p end end
    return table.concat(out, ", ")
end
