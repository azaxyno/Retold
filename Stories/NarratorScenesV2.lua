-- Retold - NarratorScenesV2.lua (1.3, the Blackfathom narrator slice, task 3)
-- The new Page 1, behind its switch (ns.narratorScenes.V2, OFF by default:
-- off, Page 1 is byte for byte the 1.2.0 page). Not a second writer: it
-- works on Page 1 as NarratorScenes.Build has laid and cut it (the book's
-- own sentences, every pin kept) and gives it a narrator:
--  * a kicker in place of the plain closing (nothing after the opening says how the night went),
--    each a group of Banks/Bank_Page.lua chosen by the run's signals
--    (NarratorSignals.lua): the group with the most needs that all hold
--    wins (ns.BankBest); a run with no signal keeps today's opening and
--    ending;
--  * routine lords (nobody fell in their fight, not the last lord, not one
--    that threw them back) folded into one clause a scene, which names
--    them all ("Ghamoo-ra, Lady Sarevess and Geilhast barely slowed them
--    down"); the mobs' roll around them goes with it;
--  * one turn after the party's one full fall, when it never came again;
--  * one staged block of talk (the author's ruling Q1 = A, 13 Dec): a lead
--    line of 6-12 words, then 3-5 lines "Name: line" as typed, no verbs; a
--    second block on a social or rich night. The blocks come from the book's
--    own (NarratorStage, St.Pick), so the page and the book stage the same
--    talk. Tier 1 table talk is never in a
--    block. Every other quote stays one or two lines with its card; a unit
--    quoting more than two lines leaves Page 1 whole (the card keeps it);
--  * no orphaned setup: a narrator sentence that only led up to lines no
--    longer on the page leaves with them (noticed 257);
--  * one friendly jab at most a page (Q2): only from counted facts, only
--    when the gap to the next person is unmistakable, never after a defeat.
-- Real over invented: every opinion is a bank line whose facts are held.
-- What it adds to a scene: sc.stage (the block's lines, saved as a talk
-- card of kind "stage" by V.Seal), V.MARK after the lead line in its text
-- (where the block is drawn) and sc.v2 (the tale lays such a scene without
-- the older two-line lift). No DATA_UPGRADES step: old books have none of it.
-- Data in, data out. Local only.
local _, ns = ...

local V = {}
ns.narratorScenesV2 = V

V.INLINE_MAX = 2                       -- quoted lines one unit may keep beside the block
V.QUICK = 90                           -- seconds: a lord's fight this short "barely slowed them"
V.AFTER_KILL = 90                      -- seconds: talk this soon after a lord fell is "just after" it
local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function First(s) return (tostring(s or ""):match("^(%S+)") or tostring(s or "")) end
local function Plain(s)
    s = ns.StripColors and ns.StripColors(tostring(s or "")) or tostring(s or "")
    return (s:gsub("|H[^|]*|h", ""):gsub("|h", ""))
end
local function Said(s) return tostring(s or ""):find('"', 1, true) ~= nil end
local function Quotes(s)
    local out = {}
    for q in Plain(s):gmatch('"([^"]+)"') do out[#out + 1] = q end
    return out
end
local function Norm(x)
    x = Plain(x):lower():gsub("%.%.%.$", "")
    return (x:gsub("^[%s%p]+", ""):gsub("[%s%p]+$", ""))
end
local function SameLine(a, b)
    a, b = Norm(a), Norm(b)
    if a == "" or b == "" then return false end
    if a == b then return true end
    local short, long = a, b
    if #short > #long then short, long = long, short end
    return #short >= 8 and long:sub(1, #short) == short
end
local function WordCount(s) return select(2, Plain(s):gsub("%S+", "")) end
-- (1.3 pass 2: the facts, the counts as words and the closings are the
-- frame's, NarratorFrame.lua, so the book and the page read them alike)
local Fr = ns.narratorFrame
local IsOne = Fr.IsOne
V.NumberWord = Fr.NumberWord
V.TEASE_GAP, V.CLOSERS, V.KEPT_CLOSERS = Fr.TEASE_GAP, Fr.CLOSERS, Fr.KEPT_CLOSERS

-- "A", "A and B", "A, B and C"
local function List(names)
    if #names <= 1 then return names[1] or "" end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

-- (13 Dec) whether the page already holds a claim ("the place was theirs"),
-- in a sentence that stays, said before `upto` (any time when nil)
local function PageHolds(scenes, claim, upto)
    for _, sc in ipairs(scenes) do
        for _, u in ipairs(sc.units) do
            if not u.gone and (not upto or not u.t0 or u.t0 <= upto) then
                for _, x in ipairs(u.s) do if ns.BankHolds(x, claim) then return true end end
            end
        end
    end
    return false
end

-- a unit as one plain run of its sentences
local function UnitSaid(u)
    for _, s in ipairs(u.s) do if Said(s) then return true end end
    return false
end
local function QuoteCount(u)
    local n = 0
    for _, s in ipairs(u.s) do n = n + #Quotes(s) end
    return n
end
local function Pinned(u)
    for _, p in ipairs(u.pins or {}) do if p and p ~= "talk1" and p ~= "talk2" then return p end end
    return nil
end
local paraN = 0
local function NewUnit(s, t0, rank, pin)
    local w = ns.narratorScenes.Words(s)
    paraN = paraN - 1
    return { para = paraN, s = { s }, words = { w }, fills = { false }, pins = { pin or "v2" }, minor = false, fill = false, rank = rank or 3,
        weight = 0, held = 1, t0 = t0, t1 = t0, v2 = true }
end

V.Facts = Fr.Facts

-- =========================================================
-- The staged block now comes from the book (NarratorStage.lua, pass 2b):
-- the page keeps one or two of the book's blocks, 3-5 lines of them.
-- =========================================================
V.INLINE_CHATTY = 3   -- = Ex.QUOTES, the chapter book's cap for one exchange
V.RICH_LO, V.RICH_HI = 330, 380   -- (pass 2b) words of a rich night's Page 1
-- what the narrator told in its own words (never staged)
function V.ToldBy(pen)
    local told = {}
    for _, n in ipairs(pen.talk or {}) do
        if n.u and n.kind ~= "quote" and n.kind ~= "chant" then told[n.u] = true end
    end
    return told
end
-- a rich night: chatty or heavy talk, or three spotlights and two signals
function V.Rich(plan, facts, read)
    if facts["talk:chatty"] or facts["talk:heavy"] then return true end
    local spots = 0
    for _, m in ipairs(plan.moments or {}) do if m.mode == "spotlight" then spots = spots + 1 end end
    local sig = read and read.signals and read.signals.order or {}
    return spots >= 3 and #sig >= 2
end

-- =========================================================
-- V.Shape(scenes, plan, Look, Head): Page 1 v2, on the units Scenes.Build
-- laid and settled (pins, quote caps), before the page is cut to its
-- length: what it adds is pinned, so the cut takes the book's own least
-- instead. Changes the scenes in place; returns the staged block's words,
-- which count against the page's length.
-- =========================================================
-- (and when the cut still had to let a lord, a fall, a prize or a step go,
-- Scenes.Build lays the page again with one more of them given way: Look.v2Give)
V.ROOMS = 2   -- looks of a room a page may tell
V.GIVE_WAY = { "turn", "tease" }
V.SHORT = 150   -- words: a page this short is well under one view and never drops the turn or the jab for room
V.MUST = { "lord", "fall", "prize", "keep", "level" }
function V.Shape(scenes, plan, Look, Head, budget)
    local pen, read = Look and Look.pen, Look and Look.read
    if not (pen and read and plan) or #scenes == 0 then return end
    local W = ns.NarratorWords()
    -- (pass 2: the turn, the jab and the kicker were chosen once
    -- for the run, NarratorFrame.lua; the page says the book's same lines)
    local fr = plan.frame or ns.narratorFrame.Choose(read, plan, pen)
    local facts, info = fr.facts, fr.info
    V.last = { facts = facts, kicker = nil, folds = 0, blocks = {}, tease = nil, turn = nil, orphans = 0, dropped = 0,
        chatty = facts["talk:chatty"] or facts["talk:heavy"] or nil, people = read.people }
    local seen = V.last

    -- 1. the routine lords folded, one clause a scene
    local routine = {}
    for _, L in ipairs(info.lords) do if L.routine then routine[#routine + 1] = L end end
    local function Names(u)
        local plain, out = Plain(table.concat(u.s, " ")):gsub("%[item:[^%]]*%]", " "), {}
        for _, L in ipairs(info.lords) do
            local lord = tostring(L.foe):gsub("^[Tt]he ", "")
            if plain:find(lord, 1, true) then out[#out + 1] = L end
        end
        return out
    end
    -- (a lord whose end the page tells in a sentence of its own is not
    -- folded as well, "X's blade fell from his hand. X gave them little
    -- trouble.", and a lord is folded once a page, never in two scenes)
    local function MayFold(u)
        local pin = u.pins[1]
        return not u.gone and (u.fill or u.minor) and not UnitSaid(u) and (pin == "lord" or pin == false)
    end
    local toldOwn, foldedOnce = {}, {}
    for _, sc in ipairs(scenes) do
        for _, u in ipairs(sc.units) do
            if not u.gone and not MayFold(u) then
                local held = false
                for _, p in ipairs(u.pins) do if p == "lord" or p == "keep" then held = true end end
                if held then for _, L in ipairs(Names(u)) do toldOwn[L.foe] = true end end
            end
        end
    end
    -- (pass 2c) a fold holds only lords whose ends are neighbours on the page:
    -- walking the scene in order, any sentence that stays and names a lord (a
    -- spotlight end, a lord's shout or cry, a kept line about one) closes the
    -- fold, and each fold is told where its last lord's end stood. So the
    -- order the lords end in the text is the kill order, and a lord's shout
    -- stands before the sentence that ends him (WC: Kresh, Cobrahn, Pythas;
    -- SFK: Odo and Fenrus, Arugal's shout, Nandos's cry, then Nandos).
    local function Fold(sc, run)
        local folded, last = run.lords, run.last
        table.sort(folded, function(a, b) return (a.killT or 0) < (b.killT or 0) end)
        local names, seenFoe = {}, {}
        for _, L in ipairs(folded) do
            if not seenFoe[L.foe] and not foldedOnce[L.foe] then seenFoe[L.foe] = true names[#names + 1] = L.foe end
        end
        local f = { fold = true }
        local quick = true
        for _, L in ipairs(folded) do if not (L.dur and L.dur <= V.QUICK) then quick = false end end
        if quick then f.quick = true end
        local after = info.wipeT and folded[1].killT and folded[1].killT > info.wipeT
        if after then f.afterWipe = true end
        -- (one lord "was", two or more "were")
        local one = #names == 1
        if one then f.foldOne = true else f.foldMany = true end
        -- (after the one full fall, "After that" still wins over a quick fold)
        local group = ns.BankBest("page", "fold", f, f.afterWipe and "afterWipe" or nil)
        local s = #names > 0 and group and pen.Bank("page", group, f, { lords = List(names), were = one and "was" or "were", they = one and "it" or "they" })
        -- (355: "Bjork and the Abandoned", "After that, the Butcher")
        if s then s = pen.W.LordCase(s, names) end
        if #names == 0 then
            -- (every one of them was folded in a scene before: said once)
            return nil
        elseif s then
            local nu = NewUnit(s, sc.units[last].t0, 2, "lord")
            nu.t1 = sc.units[last].t1
            seen.folds = seen.folds + 1
            for foe in pairs(seenFoe) do foldedOnce[foe] = true end
            return { at = last, unit = nu }
        else
            for _, u in ipairs(run.units) do u.gone, u.folded = false, nil end
        end
    end
    for _, sc in ipairs(scenes) do
        local run, outs = nil, {}
        local function Close()
            if run and #run.lords > 0 then
                local o = Fold(sc, run)
                if o then outs[#outs + 1] = o end
            end
            run = nil
        end
        for k, u in ipairs(sc.units) do
            local named = (not u.gone) and Names(u) or {}
            local took = false
            -- (13 Dec) a step in growing that stays closes the fold: the lords
            -- before it are told before it, the ones after it after it
            if not u.gone then
                for _, sen in ipairs(u.s) do
                    if sen:find("[level:", 1, true) then Close() break end
                end
            end
            if #named > 0 and MayFold(u) and u.pins[1] == "lord" then
                local all = true
                for _, L in ipairs(named) do if not L.routine or toldOwn[L.foe] then all = false end end
                if all then
                    run = run or { lords = {}, units = {}, here = {} }
                    for _, L in ipairs(named) do run.lords[#run.lords + 1] = L run.here[L.foe] = true end
                    run.units[#run.units + 1] = u
                    run.last = k
                    u.gone, u.folded = true, true
                    took = true
                end
            elseif #named > 0 and MayFold(u) and u.pins[1] == false then
                -- (a sentence that only mentions a lord of this fold goes with him:
                -- "left with his gem" is not his end, and it does not close the fold)
                local all = true
                for _, L in ipairs(named) do if not ((run and run.here[L.foe]) or foldedOnce[L.foe]) then all = false end end
                if all then
                    u.gone, u.folded = true, true
                    if run then run.units[#run.units + 1] = u end
                    took = true
                end
            end
            if not took and #named > 0 then Close() end
        end
        Close()
        for i = #outs, 1, -1 do table.insert(sc.units, outs[i].at, outs[i].unit) end
    end

    -- 1b. (pass 2b) a rich night's room: a chatty or heavy talk, or three
    -- spotlights and two signals, gets V.RICH_LO..V.RICH_HI words and a
    -- second block (Dev/slice/page_height.py holds the page to 1.8 views)
    local rich = V.Rich(plan, facts, read)
    seen.rich = rich or nil
    if rich and budget and budget.max and budget.max < V.RICH_HI then
        budget.max = V.RICH_HI
        budget.min = math.max(budget.min or 0, V.RICH_LO)
        if budget.fillTo then budget.fillTo = budget.max end
    end

    -- 2. the staged block(s): one or two of the book's own (NarratorStage.lua)
    local social = plan.spine == "social"
    local St = ns.narratorStage
    local book = plan.stage and plan.stage.blocks or {}
    local blocks, cands = St.Pick(read, plan, pen, info, (social or rich) and 2 or 1, { within = book, told = V.ToldBy(pen), max = St.MAX, whole = true })
    V.cands = cands
    for _, blk in ipairs(blocks) do
        -- ("the place was theirs" once on the page: a lord's last line before it said it)
        local lead = St.Lead(pen, blk, info, PageHolds(scenes, "theirs", blk.tEnd or blk.t) and "theirs" or nil)
        if lead then
            -- the scene it happened in: the last whose words begin before it
            local at = 1
            for si, sc in ipairs(scenes) do
                for _, u in ipairs(sc.units) do
                    if not u.gone and u.t0 and u.t0 > 0 and u.t0 <= blk.t then at = si end
                end
            end
            local sc = scenes[at]
            if not sc.stage then
                -- every sentence on the page that quotes one of its lines leaves
                local shown = {}
                for k = blk.from, blk.to do shown[#shown + 1] = blk.lines[k] end
                for _, s2 in ipairs(scenes) do
                    for _, u in ipairs(s2.units) do
                        if not u.gone then
                            for i = #u.s, 1, -1 do
                                for _, q in ipairs(Quotes(u.s[i])) do
                                    local hit = false
                                    for _, l in ipairs(blk.lines) do if SameLine(q, l.text) then hit = true end end
                                    if hit then
                                        table.remove(u.s, i) table.remove(u.words, i) table.remove(u.fills, i) table.remove(u.pins, i)
                                        break
                                    end
                                end
                            end
                            if #u.s == 0 then u.gone = true end
                        end
                    end
                end
                -- the lead stands where the talk was: after the last words before it
                local pos = #sc.units + 1
                for k, u in ipairs(sc.units) do
                    if not u.gone and u.t0 and u.t0 > blk.t then pos = k break end
                    -- (pass 2c) and before the end of a lord who fell after it was said:
                    -- a paragraph's start time can be older than the lord's end it holds
                    local later = false
                    -- (checkpoint 2 audit) not the page's opening sentence: a place named
                    -- for its lord ("X Hold", lord "X") names him there
                    if not u.gone and not (at == 1 and k == 1) then
                        for _, L in ipairs(Names(u)) do if L.killT and L.killT > (blk.tEnd or blk.t) then later = true end end
                    end
                    if later then pos = k break end
                end
                -- (and never ahead of the opening itself)
                if at == 1 and pos == 1 and #sc.units > 0 then pos = 2 end
                local nu = NewUnit(lead, blk.t, 3, "stage")
                table.insert(sc.units, pos, nu)
                sc.stage = { lines = shown, all = blk.lines, lead = lead, shape = blk.ex.shape, intent = blk.ex.intent }
                sc.stageAt = pos
                seen.blocks[#seen.blocks + 1] = { scene = at, lines = #shown, lead = lead, shape = tostring(blk.ex.shape or blk.ex.intent) }
            end
        end
    end

    -- 4b. the look of a room, from the sub-zone the run itself recorded: at most
    -- V.ROOMS looks a page, each before the first thing that happened there
    local Air = ns.NARRATOR_BANKS and ns.NARRATOR_BANKS.atmosphere
    if Air and Air.RoomKey and Air.Room and read.place then
        local firstAt = {}
        for _, e in ipairs(read.events or {}) do
            if e.kind == "place" and e.place and tonumber(e.t) then
                local rk = Air.RoomKey(read.place, e.place)
                if rk and not firstAt[rk] then firstAt[rk] = tonumber(e.t) end
            end
        end
        local told = 0
        for _, rk in ipairs(Air.ROOM_FIRST or {}) do
            if told >= V.ROOMS then break end
            local at = firstAt[rk]
            local line = at and Air.Room(pen, read.place, rk)
            if line then
                local placed
                -- (the earliest thing told after the entry, wherever the scenes put it)
                local bs, bk, bt
                for si, sc in ipairs(scenes) do
                    for k, u in ipairs(sc.units) do
                        if not u.gone and u.t0 and u.t0 >= at and not u.v2 and (not bt or u.t0 < bt) then bs, bk, bt = sc, k, u.t0 end
                    end
                end
                if bs then
                    table.insert(bs.units, bk, NewUnit(line, bt - 1, 3, "room"))
                    if bs.stageAt and bs.stageAt >= bk then bs.stageAt = bs.stageAt + 1 end
                    placed = true
                end
                if placed then told = told + 1 seen.rooms = (seen.rooms and (seen.rooms .. ",") or "") .. rk end
            end
        end
    end

    -- 5. the turn: one full fall, never again
    if facts.wipe and facts.noWipeAfter and info.wipeT then
        for si, sc in ipairs(scenes) do
            local k
            for i, u in ipairs(sc.units) do
                if not u.gone and u.t0 and u.t0 > info.wipeT + 120 then k = i break end
            end
            local before = false
            for _, u in ipairs(sc.units) do if not u.gone and u.t0 and u.t0 > 0 and u.t0 <= info.wipeT + 120 then before = true end end
            if k == 1 and not before and si > 1 then
                local group = fr.turnGroup
                local s = fr.turn
                -- (pass 2: never in front of someone's fall, which would read against it)
                if sc.units[1].pkind == "fall" then s = nil end
                if s then
                    table.insert(sc.units, 1, NewUnit(s, sc.units[1].t0, 3, "turn"))
                    if sc.stageAt then sc.stageAt = sc.stageAt + 1 end
                    seen.turn = group
                end
                break
            end
        end
    end

    -- 5b. the grudge as a peak (the author, 13 Dec: also inside a long
    -- night): the lord's lost tries are told once, in one line where he
    -- fell, and the book's own "still stood" / "nearly beaten" lines about
    -- him go. A fall of one of them is never taken: only unpinned lines.
    if info.grudge and info.grudge.foe and info.grudge.killT then
        local g = info.grudge
        local f = {}
        for k, v in pairs(facts) do f[k] = v end
        local slots = { foe = g.foe, lost = (g.lost == 1 and "once") or (g.lost == 2 and "twice") or ((V.NumberWord(g.lost) or "more") .. " times") }
        local group = ns.BankBest("page", "peak.grudge", f)
        local line = group and pen.Bank("page", group, f, slots)
        if line then line = pen.W.LordCase(line, { g.foe }) end
        local at
        for _, sc in ipairs(scenes) do
            for _, u in ipairs(sc.units) do
                if not u.gone and not u.v2 and u.t0 and math.abs(u.t0 - g.killT) <= V.AFTER_KILL then
                    for i, x in ipairs(u.s) do
                        -- (pass 2b: the sentence of his end, whatever holds it: a long
                        -- night pins it "lord", not "keep"; it is held now in any case)
                        local pin = u.pins[i]
                        if not at and (pin == "keep" or pin == "lord" or pin == "fall" or pin == false) and Plain(x):find(g.foe, 1, true) and not Said(x) then
                            at = { u = u, i = i }
                        end
                    end
                end
            end
        end
        if line and at then
            at.u.s[at.i], at.u.words[at.i], at.u.pins[at.i] = line, ns.narratorScenes.Words(line), "keep"
            -- (1.3, task 4b: the lord's own "on the fifth attempt, X fell at last" told the
            -- same end again right beside the peak: it goes, whichever unit holds it)
            for _, sc in ipairs(scenes) do
                for _, u in ipairs(sc.units) do
                    if not u.gone and not u.v2 and u.t0 and math.abs(u.t0 - g.killT) <= V.AFTER_KILL then
                        for i = #u.s, 1, -1 do
                            local x = u.s[i]
                            if not (u == at.u and i == at.i) and not Said(x) and u.pins[i] ~= "fall" then
                                local pl = Plain(x)
                                if pl:find(g.foe, 1, true) and (pl:find("attempt", 1, true) or pl:find("fell at last", 1, true)) then
                                    table.remove(u.s, i) table.remove(u.words, i) table.remove(u.fills, i) table.remove(u.pins, i)
                                    if u == at.u and i < at.i then at.i = at.i - 1 end
                                end
                            end
                        end
                    end
                end
            end
            for _, sc in ipairs(scenes) do
                for _, u in ipairs(sc.units) do
                    if u ~= at.u and not u.gone and not u.v2 and u.t0 and u.t0 < g.killT and not Pinned(u) and not UnitSaid(u) then
                        local about = false
                        for _, x in ipairs(u.s) do about = about or Plain(x):find(g.foe, 1, true) ~= nil end
                        if about then u.gone = true end
                    end
                end
            end
            seen.peak = group
        end
    end

    -- 6. the kicker in place of the plain closing; the jab before it
    local last = scenes[#scenes]
    local closeAt, keptClose, others = nil, nil, {}
    for k = #last.units, 1, -1 do
        local u = last.units[k]
        if not u.gone and #u.s >= 1 then
            if IsOne(V.CLOSERS, u.s[#u.s], true) then
                if closeAt then others[#others + 1] = k else closeAt = k end
            end
            if not keptClose and IsOne(V.KEPT_CLOSERS, u.s[#u.s]) then keptClose = k end
        end
    end
    local kickGroup = fr.kickGroup
    if keptClose then kickGroup, seen.kicker = nil, "the book's own" end
    local kick = kickGroup and fr.kick
    if kick and ns.BankHolds(kick, "theirs") and PageHolds(scenes, "theirs") then
        kick = ns.narratorFrame.KickFree(fr)
        if not kick then seen.kicker = "none: the place was already theirs" end
    end
    if kick then
        local nu = NewUnit(kick, 1e9, 3, "kick")
        -- (the author, 13 Dec: one closing only. The kicker takes the
        -- last plain closing's place, and any other plain closing of the
        -- book in the last scene goes, so the page never ends twice)
        for _, k in ipairs(others) do
            local u = last.units[k]
            if #u.s == 1 then u.gone = true else
                table.remove(u.s) table.remove(u.words) table.remove(u.fills) u.pins[#u.s + 1] = nil
            end
        end
        if closeAt then
            local u = last.units[closeAt]
            if #u.s == 1 then last.units[closeAt] = nu else
                table.remove(u.s) table.remove(u.words) table.remove(u.fills) table.remove(u.pins)
                table.insert(last.units, closeAt + 1, nu)
            end
        else
            last.units[#last.units + 1] = nu
        end
        seen.kicker = kickGroup
    end
    if info.tease then
        local group = fr.teaseGroup
        local s = fr.tease
        if s then
            local k = #last.units
            for i = #last.units, 1, -1 do if last.units[i].pins[1] == "kick" then k = i - 1 break end end
            -- (the book's own closing stays the last word: its sentence is
            -- laid as a unit of its own and the jab goes just before it)
            if keptClose then
                local u, n = last.units[keptClose], #last.units[keptClose].s
                if n > 1 then
                    local tail = { para = u.para, s = { table.remove(u.s) }, words = { table.remove(u.words) }, fills = { table.remove(u.fills) or false },
                        pins = { u.pins[n] }, minor = u.minor, fill = u.fill, rank = u.rank, weight = u.weight, held = u.held, t0 = u.t1, t1 = u.t1 }
                    u.pins[n] = nil
                    table.insert(last.units, keptClose + 1, tail)
                    k = keptClose
                else
                    k = keptClose - 1
                end
            end
            table.insert(last.units, k + 1, NewUnit(s, 1e9 - 1, 3, "tease"))
            seen.tease = group
        end
    end
    -- (the block's words count against the page's length: narrator words fall as quoted words rise)
    local staged = 0
    for _, sc in ipairs(scenes) do
        for _, l in ipairs(sc.stage and sc.stage.lines or {}) do staged = staged + WordCount(l.text) end
    end
    seen.staged = staged
    -- (what the page must hold: the pinned beats, lords first. When they and
    -- the narrator's additions are more than the page's length, the
    -- additions give way first, the turn, then the jab, so
    -- the cut never takes a lord, a fall or a prize to make room for them)
    if budget and budget.max then
        local function Held()
            local n = staged
            for _, sc in ipairs(scenes) do
                -- (a scene keeps its opening sentence too: the first that is not in passing)
                local opens
                for k, u in ipairs(sc.units) do if not u.gone and not u.minor then opens = k break end end
                for k, u in ipairs(sc.units) do
                    if not u.gone then
                        for i = 1, #u.s do
                            if type(u.pins[i]) == "string" or type(u.pins[i]) == "table" or (k == opens and i == 1) then n = n + (u.words[i] or 0) end
                        end
                    end
                end
            end
            return n
        end
        -- (the author, 13 Dec: a short page, comfortably under one view, keeps
        -- the narrator's lines: what it must hold and the narrator's lines are its length,
        -- up to V.SHORT words, and nothing gives way for room there)
        local held = Held()
        if held <= V.SHORT and budget.max < held then
            budget.max = held
            if budget.fillTo and budget.fillTo < held then budget.fillTo = held end
        end
        seen.held0 = held seen.max = budget.max
        for gi, kind in ipairs(V.GIVE_WAY) do
            if gi > (Look.v2Give or 0) and Held() <= budget.max then break end
            for _, sc in ipairs(scenes) do
                for _, u in ipairs(sc.units) do
                    if u.v2 and u.pins[1] == kind and not u.gone then
                        u.gone = true
                        seen[kind] = (seen[kind] or "") .. " (gave way)"
                    end
                end
            end
        end
    end
    return staged
end

-- V.Tidy(scenes), after the page is cut to its length: no orphaned setup,
-- no long inline talk
function V.Tidy(scenes)
    local seen = V.last or { orphans = 0, dropped = 0 }
    -- (the author, 13 Dec: on a chatty night a standout exchange of three
    -- lines that the cut already found room for stays, told inline, rather
    -- than leaving a light scene; elsewhere two quoted lines at most)
    -- no orphaned setup, no long inline talk: a unit that quoted lines
    -- and no longer quotes any leaves whole (unless a pin holds it); a unit
    -- quoting more than two lines leaves whole (its card keeps it)
    for _, sc in ipairs(scenes) do
        for _, u in ipairs(sc.units) do
            if not u.gone and not u.v2 then
                if u.said0 and not UnitSaid(u) and not Pinned(u) then
                    u.gone = true
                    seen.orphans = seen.orphans + 1
                elseif QuoteCount(u) > (seen.chatty and V.INLINE_CHATTY or V.INLINE_MAX) and not Pinned(u) then
                    u.gone = true
                    seen.dropped = seen.dropped + 1
                end
            end
        end
    end
    -- (the author, 13 Dec) three sentences in a row opening on one speaker's
    -- name: the third, when it is a plain 'Name said "line".', is turned
    -- ('"line", Name said.'). Not a word of the line changes.
    -- (pass 2c) and where it is not a plain quote, the third sentence in a row on
    -- one name takes that person's recorded pronoun ("she"), unless the sentence
    -- before names another of the same; else it keeps the name with "Then" before
    -- it. A scene never has three sentences in a row opening on one name.
    local P = seen.people
    local prev, run, prevPlain = nil, 0, ""
    for _, sc in ipairs(scenes) do
        prev, run, prevPlain = nil, 0, ""
        for _, u in ipairs(sc.units) do
            if not u.gone then
                for i, s in ipairs(u.s) do
                    local plain = Plain(s)
                    local open = (plain:match("^(%S+)") or ""):lower():gsub("[^%a']", "")
                    if open ~= "" and open == prev then run = run + 1 else prev, run = open, 1 end
                    if run >= V.SAME_OPEN then
                        local turned = V.Turned(s)
                        if not turned and P then turned = V.Renamed(s, open, prevPlain, P) end
                        if turned then
                            u.s[i] = turned
                            prev, run = nil, 0
                            seen.turned = (seen.turned or 0) + 1
                        end
                    end
                    prevPlain = Plain(u.s[i])
                end
            end
        end
    end
end

-- (pass 2c) the same rule in the book: one paragraph's marked text (its
-- sentences after the cut mark), a sentence's own marks kept in front
function V.TidyBook(text, P)
    local CUTM = ns.narratorTale.CUT
    if not P or not tostring(text):find(CUTM, 1, true) then return text end
    local parts = {}
    for piece in (tostring(text) .. CUTM):gmatch("(.-)" .. CUTM) do parts[#parts + 1] = piece end
    local prev, run, prevPlain = nil, 0, ""
    for i, piece in ipairs(parts) do
        local marks, body = piece:match("^([%z\1-\31]*)(.*)$")
        local plain = Plain(ns.narratorTale.Unmark(body))
        local open = (plain:match("^(%S+)") or ""):lower():gsub("[^%a']", "")
        if open ~= "" and open == prev then run = run + 1 else prev, run = open, 1 end
        if run >= V.SAME_OPEN and body:sub(1, 1) ~= '"' then
            local turned = V.Turned(body) or V.Renamed(body, open, prevPlain, P)
            if turned then parts[i] = marks .. turned prev, run = nil, 0 end
        end
        if plain:find("%S") then prevPlain = Plain(ns.narratorTale.Unmark(parts[i])) end
    end
    return table.concat(parts, CUTM)
end

-- (pass 2c) the third same-name opener: the recorded pronoun, or "Then" before
-- the name (nil when the opener is no one of the party)
function V.Renamed(s, open, prevPlain, P)
    local full = P.Person and P.Person(open)
    if not full or not P.by or not P.by[full] then return nil end
    local pr = P.Pron and P.Pron(full)
    local clash = false
    local me = P.by[full]
    for _, p in ipairs(P.list or {}) do
        if p.name ~= full and tonumber(p.sex) and tonumber(p.sex) == tonumber(me.sex) then
            local first = tostring(p.name):match("^(%S+)") or ""
            if first ~= "" and (" " .. prevPlain .. " "):find("%f[%a]" .. first:gsub("%p", "%%%0") .. "%f[%A]") then clash = true end
        end
    end
    local lead, name, close, rest = tostring(s):match("^(|c%x%x%x%x%x%x%x%x)([^|]+)(|r)(.*)$")
    if not lead then name, rest = tostring(s):match("^(%S+)(.*)$") lead, close = "", "" end
    if not name or name:lower():gsub("[^%a']", "") ~= open then return nil end
    if pr and not clash then
        return (pr.sub:gsub("^%l", string.upper)) .. rest
    end
    return "Then " .. lead .. name .. close .. rest
end

-- 'Name said "line".' as '"line", Name said.' (nil when the sentence is
-- anything else: one quote, a verb of one to three plain words, no more)
V.SAME_OPEN = 3
function V.Turned(s)
    local name, verb, quote = tostring(s):match('^(|c%x%x%x%x%x%x%x%x[^|]+|r) ([%l ]+):? (%b"")%.$')
    if not name then name, verb, quote = tostring(s):match('^(%u[%a\']+) ([%l ]+):? (%b"")%.$') end
    if not name or select(2, verb:gsub("%S+", "")) > 3 or quote:sub(2, -2):find('"', 1, true) then return nil end
    local sep = quote:match('[%?!%.]"$') and " " or ", "
    return quote .. sep .. name .. " " .. verb .. "."
end

-- The scenes as Page 1 keeps them. A block's lead ends on V.MARK (the
-- game's own line break, "|n"): the tale draws the block there and the
-- rest of the scene after it (UI_TaleStory.lua); anything that reads the
-- text without a block sees one line break.
V.MARK = "|n"
function V.Assemble(scenes, ECHO)
    local out = {}
    for _, sc in ipairs(scenes) do
        local parts, t0, t1 = {}, nil, nil
        for _, u in ipairs(sc.units) do
            if not u.gone then
                for _, s in ipairs(u.s) do
                    s = s:gsub(ECHO, "")
                    if sc.stage and u.pins[1] == "stage" then s = s .. V.MARK end
                    parts[#parts + 1] = s
                end
                if u.t0 and u.t1 and not u.v2 then
                    t0 = t0 and math.min(t0, u.t0) or u.t0
                    t1 = t1 and math.max(t1, u.t1) or u.t1
                end
            end
        end
        if #parts > 0 then
            out[#out + 1] = { head = sc.head, text = table.concat(parts, " "), startT = t0, endT = t1, v2 = true, stage = sc.stage }
        end
    end
    -- (checkpoint 2 audit) a sentence about the whole night ("It was X who called
    -- the shots") carries the whole night's span: a scene never ends after the
    -- next one does, or the map and the finds beside it would run ahead of it
    for i = #out - 1, 1, -1 do
        local a, b = out[i], out[i + 1]
        if a.endT and b.endT and b.startT and a.endT > b.endT then a.endT = math.max(a.startT or 0, b.startT) end
    end
    return out
end

-- After the cards are attached (NarratorCards.lua): a block's lines go
-- into the scene's talk as one card of kind "stage" (shown = how many the
-- page shows; all = every line of the exchange behind "+N lines")
function V.Seal(scenes)
    for _, sc in ipairs(scenes or {}) do
        local st = sc.stage
        if st then
            local lines, all = {}, {}
            for _, l in ipairs(st.lines) do lines[#lines + 1] = { who = l.who, text = l.text } end
            for _, l in ipairs(st.all) do all[#all + 1] = { who = l.who, text = l.text } end
            sc.talk = sc.talk or {}
            table.insert(sc.talk, 1, { kind = "stage", lines = all, shown = #lines, from = 1 })
            -- (the shown lines are the first ones of `all` at `from`)
            for k, l in ipairs(st.all) do
                if l == st.lines[1] then sc.talk[1].from = k break end
            end
            sc.stage = nil
        end
    end
end

-- what the last V2 page did, one line for the bench and the debug log
function V.Candidates(n)
    local out = {}
    for i = 1, math.min(n or 5, #(V.cands or {})) do
        local c = V.cands[i]
        local ls = {}
        for k = c.from, c.to do ls[#ls + 1] = c.lines[k].who .. ": " .. c.lines[k].text end
        out[#out + 1] = string.format("%.1f t=%d %s/%s | %s", c.score, c.t, tostring(c.ex.shape), tostring(c.ex.intent), table.concat(ls, " / "))
    end
    return out
end
function V.Describe()
    local s = V.last
    if not s then return "v2: not run" end
    local b = {}
    for _, x in ipairs(s.blocks) do b[#b + 1] = string.format("scene %d %s %d lines", x.scene, x.shape, x.lines) end
    return string.format("v2: held=%s/%s peak=%s kicker=%s turn=%s tease=%s rooms=%s folds=%d blocks=[%s] orphan setups dropped=%d long talk dropped=%d",
        tostring(s.held0), tostring(s.max), tostring(s.peak), tostring(s.kicker), tostring(s.turn), tostring(s.tease), tostring(s.rooms), s.folds, table.concat(b, "; "), s.orphans, s.dropped)
end
