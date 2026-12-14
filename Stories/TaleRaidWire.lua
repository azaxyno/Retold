local _, ns = ...

-- =========================================================
-- A raid's Page 2, wired (1.1.0): the plug Tale.Shapers.raid, which
-- reshapes the finished tale of a raid night from its facts and plan
-- (NarratorRaidPlan.lua, TaleRaid.lua). Built when the tale is opened,
-- never saved. A night that cannot be planned is left as it is (drawn as
-- a dungeon), never an error.
--  * tale.raid: the page's facts (ledger, tally, stamps, company);
--  * tale.ribbon: one beat for each act, the climax, a set milestone,
--    and the lords that drove the company back (once each, with the
--    count), worded by Tale.LabelRibbon like every ribbon;
--  * tale.party: you and the inner circle, at most six rows;
--    tale.hostOthers: how many more of the host, for one quiet line;
--  * tale.spoils: your finds and the inner circle's, never the company's,
--    at most four.
-- =========================================================
local Tale = ns.tale
local TR, RP = ns.taleRaid, ns.narratorRaidPlan
local function Num(v, d) v = tonumber(v) return v or d end

-- the raid beat kinds, and how the ribbon draws each
local RIBBON_KIND = { lord = "boss", firstKill = "boss", wallBreak = "boss", wallStand = "wipe", singleWipe = "wipe",
    driven_back = "wipe", innerFall = "fall", setMilestone = "treasure" }

local function First(name) return tostring(name or ""):match("^(%S+)") or "" end

local function SceneAt(scenes, t)
    local best
    for i, sc in ipairs(scenes or {}) do
        if sc.startT and sc.endT then
            if t >= sc.startT and t <= sc.endT then return i end
            if sc.startT <= t then best = i end
            best = best or i
        end
    end
    return best
end

local function RaidFacts(st)
    local adv = {}
    for k, v in pairs(st) do adv[k] = v end
    adv.me = st.char
    adv.place = st.instanceName or st.zone
    return RP.Facts(adv)
end

local function Shape(tale, st)
    if not (TR and RP and type(st) == "table" and st.isRaid) then return tale end
    local raid = RaidFacts(st)
    local plan = raid and RP.Build(raid, Num(st.startTime, 0))
    if not plan then return tale end
    local page = TR.Page2(raid, plan, Num(st.startTime, 0))
    tale.raid = page

    -- the ribbon: a start, the beats, and Tale.LabelRibbon's own end
    local total = math.max(1, Num(ns.GetRunDuration and ns.GetRunDuration(st), 1))
    local beats = { { kind = "start", at = 0, t = 0, scene = SceneAt(tale.scenes, 0) } }
    for _, b in ipairs(page.ribbon or {}) do
        local kind = RIBBON_KIND[b.kind]
        if kind and b.kind ~= "ending" then
            local t = Num(b.t, 0)
            beats[#beats + 1] = { kind = kind, t = t, at = math.min(0.98, math.max(0.02, t / total)),
                scene = SceneAt(tale.scenes, t), name = b.boss and b.boss.name or nil, who = b.who and First(b.who) or nil,
                count = b.count, hardest = b.climax and true or nil }
        end
    end
    table.sort(beats, function(a, b) return (a.t or 0) < (b.t or 0) end)
    for i, b in ipairs(beats) do b.order = i end
    beats.dur = total
    tale.runSecs = total
    tale.ribbon = Tale.LabelRibbon(beats, tale.party or {}, st, tale.scenes)

    -- the company: you and the inner circle, a quiet line for the rest
    -- (1.1.0 polish: in the order the raid page chose, you first, when its
    -- rows name them; else the party as recorded)
    local rowsOf = {}
    for i, r in ipairs(page.company and page.company.rows or {}) do
        local w = type(r) == "table" and (r.who or r.name)
        if w then rowsOf[First(w)] = rowsOf[First(w)] or i end
    end
    local ordered = {}
    for _, p in ipairs(tale.party or {}) do ordered[#ordered + 1] = p end
    if next(rowsOf) then
        local known = {}
        for _, p in ipairs(ordered) do if rowsOf[p.first] then known[#known + 1] = p end end
        if #known > 0 then
            table.sort(known, function(a, b) return rowsOf[a.first] < rowsOf[b.first] end)
            ordered = known
        end
    end
    local party = {}
    for i, p in ipairs(ordered) do
        if i <= TR.COMPANY_ROWS then
            for _, q in ipairs(st.participants or {}) do
                if q.name and p.name and q.name == p.name then p.why = q.why end
            end
            party[#party + 1] = p
        end
    end
    local others = math.max(0, #(tale.party or {}) - #party) + Num(st.companyCount, 0)
    if page.company and tonumber(page.company.others) then others = math.max(others, Num(page.company.others, 0)) end
    tale.party = party
    tale.hostOthers = others
    tale.showCompany = #party > 0

    -- (every notable find of the night, for the ledger's strip)
    local drops = #(tale.spoils or {}) + #(tale.restSpoils or {})
    -- the spoils: yours and the inner circle's
    local mine = {}
    for _, p in ipairs(party) do mine[p.first] = true end
    -- (12 Dec: and every one of the inner circle, shown as a figure or not)
    for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
        if type(p) == "table" and p.tier == "inner" and p.name then mine[First(p.name)] = true end
    end
    local keep = {}
    -- (your set pieces carry how far the set has come: the raid page's own reading)
    local progress = {}
    for _, it in ipairs(page.spoils and page.spoils.items or {}) do
        if it.setProgress and it.name then progress[tostring(it.name):lower()] = it.setProgress end
    end
    for _, it in ipairs(tale.spoils or {}) do
        local who = it.who and First(it.who) or nil
        -- (12 Dec: a find of the inner circle stays though its finder is
        -- not one of the figures shown: else "Spoils of ..." stood over nothing)
        if (not who or mine[who] or it.mine) and #keep < 4 then
            it.setProgress = it.setProgress or progress[tostring(it.name or ""):gsub("^%[(.-)%]$", "%1"):lower()]
            keep[#keep + 1] = it
        end
    end
    tale.spoils = keep
    tale.moreSpoils, tale.restSpoils, tale.moreText = 0, {}, nil
    tale.lords = nil
    if type(tale.ledger) == "table" then
        local ok, err = pcall(Tale.RaidLedger, tale, st, raid, page, drops)
        if not ok and ns.Debug then ns.Debug("ui", "raid ledger: " .. tostring(err)) end
    end
    return tale
end

-- ---------------------------------------------------------
-- The raid night's run ledger (1.1.0, the unified two-pager): the same
-- Page 2 as a dungeon's, from the night's own facts. The strip: the time,
-- the lords killed of the place's count, the wipes, the falls, the drops.
-- "The pace of it": a bar for each lord met, as long as its kill; a lord
-- still standing is an open bar with the least it was left at ("14%
-- left"). Plain numbers, Page 2 only; in character a wall is "it held,
-- though barely".
-- ---------------------------------------------------------
-- the least each lord was left at, read from the night's own lines
function Tale.RaidLowest(st)
    local run = ns.StoryRun and ns.StoryRun(st) or nil
    local out = {}
    local function Note(name, pct)
        name, pct = Tale.Trim and Tale.Trim(name) or name, tonumber(pct)
        if name and name ~= "" and pct and pct > 0 and pct < 100 and (not out[name] or pct < out[name]) then out[name] = pct end
    end
    for _, l in ipairs(run and type(run.fullTimeline) == "table" and run.fullTimeline or {}) do
        local plain = ns.StripColors and ns.StripColors(tostring(l)) or tostring(l)
        local name, pct = plain:match("wiped on (.-) at (%d+)%%")
        if not name then name, pct = plain:match("%[BOSS HP%] (.-) critical at (%d+)%%") end
        if not name then name, pct = plain:match("%[BOSS HP%] (.-) dropped to (%d+)%%") end
        if not name then name, pct = plain:match("%[BOSS HP%] (.-) at (%d+)%%") end
        if name then Note(name, pct) end
    end
    return out
end
-- what a lord's row says under the mouse (plain numbers)
local function RaidLines(f, deaths)
    local out = {}
    if f.killed then
        if f.dur then out[#out + 1] = "Killed in " .. Tale.Span(f.dur) end
        out[#out + 1] = (f.tries > 1 and ("Down on try " .. f.tries) or "Down on the first try") .. (f.failed > 0 and (", " .. f.failed .. (f.failed == 1 and " wipe" or " wipes")) or "")
        if f.firstKill then out[#out + 1] = "The first time it fell to you" end
    else
        out[#out + 1] = "Tried " .. math.max(1, f.tries) .. (f.tries == 1 and " time" or " times") .. ", still standing"
        if f.pct then out[#out + 1] = "Brought to " .. f.pct .. "% at best" end
        if f.dur then out[#out + 1] = "The longest try " .. Tale.Span(f.dur) end
    end
    if Num(deaths, 0) > 0 then out[#out + 1] = deaths .. (deaths == 1 and " fall in the fights" or " falls in the fights") end
    if f.t and f.t > 0 then out[#out + 1] = "|cff6b5236" .. Tale.Into(f.t) .. "|r" end
    return out
end
function Tale.RaidLedger(tale, st, raid, page, drops)
    local L = tale.ledger
    local c = type(L.ctx) == "table" and L.ctx or { st = st, ev = Tale.Events(st) }
    local secs = Num(tale.runSecs, 0)
    local low = Tale.RaidLowest(st)
    local bars, fights = {}, {}
    local list = {}
    for _, b in ipairs(raid.bosses or {}) do list[#list + 1] = b end
    for _, b in ipairs(list) do
        if b.killed or Num(b.tries, 0) > 0 then
            local name = b.name or "A lord"
            local t = b.killed and Num(b.tEnd, Num(b.t, 0)) or Num(b.t, 0)
            local f = { name = name, foe = name, killed = b.killed, failed = Num(b.wipes, 0), dur = Num(b.dur, 0) > 0 and b.dur or nil,
                t = t, falls = 0, fallen = {}, firstKill = b.firstKill, tries = Num(b.tries, 0), final = b.final,
                pct = not b.killed and low[name] or nil, outcome = b.killed and (b.final and "final" or "kill") or "unfinished" }
            fights[#fights + 1] = f
            bars[#bars + 1] = { kind = b.killed and "boss" or "wall", name = name, short = Tale.ShortName(name), dur = f.dur, t = t,
                final = (b.killed and b.final) or nil, falls = 0, wipes = f.failed, left = f.pct, title = name,
                lines = RaidLines(f, b.companyDeaths), scene = Tale.LedgerSceneAt(tale.scenes, tale.ribbon, t, "boss") }
        end
    end
    table.sort(bars, function(a, b) return (a.t or 0) < (b.t or 0) end)
    local pace = { secs = math.max(secs, 1), bars = bars, wipes = {}, levels = {} }
    Tale.PaceEvents(pace, c.ev, tale.ribbon, false)
    L.pace = pace
    -- the strip
    local tally = page.tally or {}
    local v = {}
    if secs > 0 then v[#v + 1] = { key = "time", text = Tale.Span(secs) } end
    local lines = {}
    for _, w in ipairs(page.ledger and page.ledger.wings or {}) do
        for _, b in ipairs(w.bosses or {}) do
            lines[#lines + 1] = tostring(b.name or "A lord") .. " - " .. tostring(b.text or "") .. (Num(b.tries, 0) > 1 and (", " .. b.tries .. " tries") or "")
        end
    end
    local killed, total = Num(tally.killed, 0), Num(tally.total, nil)
    v[#v + 1] = { key = "bosses", text = (total and (killed .. "/" .. total) or tostring(killed)) .. (((total or killed) == 1) and " Boss" or " Bosses"),
        title = "The lords of the place", lines = #lines > 0 and lines or { "No lord was met." } }
    local wipes = Num(tally.wipes, 0)
    if wipes > 0 then v[#v + 1] = { key = "wipes", text = wipes .. (wipes == 1 and " Wipe" or " Wipes") } end
    local falls = c.tally and c.tally.falls or 0
    v[#v + 1] = { key = "falls", text = falls .. (falls == 1 and " Fall" or " Falls") }
    if Num(drops, 0) > 0 then v[#v + 1] = { key = "drops", text = drops .. (drops == 1 and " Drop" or " Drops") } end
    L.vitals = v
    -- the highlights, from the night's own lords and your and the inner circle's finds
    c.fights, c.raid, c.party = fights, raid, tale.party
    c.spoils, c.rest = tale.spoils, {}
    L.highlights = Tale.Highlights(c)
    L.mode = "raid"
end

-- the run highlight "First Kill": a lord that fell to you for the first time tonight
Tale.AddHighlight({ key = "first_kill", label = "First Kill", icon = "ink-crown.png", fn = function(c)
    local best
    for _, b in ipairs(type(c.raid) == "table" and c.raid.bosses or {}) do
        if b.killed and b.firstKill and (not best or Num(b.order, 0) > Num(best.order, 0)) then best = b end
    end
    if not best then return nil end
    local lines = { "Tries tonight: " .. math.max(1, Num(best.tries, 1)) }
    if Num(best.wipes, 0) > 0 then lines[#lines + 1] = "Wipes before the kill: " .. best.wipes end
    if Num(best.dur, 0) > 0 then lines[#lines + 1] = "The kill took " .. Tale.Span(best.dur) end
    return { name = best.name or "A lord", num = "1st kill", lines = lines, t = Num(best.tEnd, Num(best.t, nil)) }
end })

Tale.Shapers = Tale.Shapers or {}
Tale.Shapers.raid = Shape
