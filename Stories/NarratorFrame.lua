-- Retold - NarratorFrame.lua (1.3, pass 2: one frame for the book and the page)
-- The chronicler's frame of a night, chosen ONCE a run, so the chapter book
-- and Page 1 say the same lines (before pass 2 only the page had them):
--   turn    after the party's one full fall, naming what never came again;
--           left out where the next sentence is someone's fall
--   tease   the one friendly jab of a book (counted falls only, never after
--           a defeat, an unmistakable gap)
--   kick    the last line, in place of the plain closing (1.2.0's
--           end.hardWon / end.delveCost / end.delveClean / end.quiet); a
--           closing that already is one (end.ordeal) stays, with no kicker
-- Each is a group of Banks/Bank_Page.lua chosen by the facts below (the
-- group with the most needs that all hold, ns.BankBest), its wording by
-- the book's own seed and cooldown ring. Only with the chronicler on
-- (plan.voice == 2, Narrator.lua): with it off nothing here is asked, so
-- an old book sees exactly the rolls it saw before.
-- Fr.Choose(read, plan, pen) -> plan.frame; Fr.Book(fr, items) puts it
-- into the book's paragraphs; NarratorScenesV2.lua puts the same lines on
-- Page 1. Data in, text out. Local only.
local _, ns = ...

local Fr = {}
ns.narratorFrame = Fr

Fr.TEASE_GAP = 3       -- falls ahead of the next person before a jab is fair
Fr.TURN_AFTER = 120    -- seconds after the full fall before the turn may be said
-- the plain closings of 1.2.0 a kicker takes the place of (NarratorWords end.*)
Fr.CLOSERS = { "end.hardWon", "end.delveCost", "end.delveClean", "end.quiet" }
-- closings that already are a kicker (the long night's own count): kept, no kicker added
Fr.KEPT_CLOSERS = { "end.ordeal", "end.ordealLong" }

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function First(s) return (tostring(s or ""):match("^(%S+)") or tostring(s or "")) end
local function Plain(s)
    s = ns.StripColors and ns.StripColors(tostring(s or "")) or tostring(s or "")
    return (s:gsub("|H[^|]*|h", ""):gsub("|h", ""))
end

-- a wording with {slots} as a pattern that finds it filled
local function Shape(t)
    local p = Plain(t):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("{%w+}", ".-")
    return "^" .. p .. "$"
end
-- (whole: the sentence is the wording; else it ends on it, as where the
-- book glued it to the sentence before)
function Fr.IsOne(keys, sentence, whole)
    local W = ns.NarratorWords()
    local plain = Trim(Plain(sentence))
    for _, key in ipairs(keys) do
        local l = W.lines[key]
        for _, t in ipairs(type(l) == "table" and l or { l }) do
            local pat = Shape(t)
            if not whole then pat = "[%.!%?] " .. pat:sub(2) end
            if type(t) == "string" and (plain:find(Shape(t)) or (not whole and plain:find(pat))) then return key end
        end
    end
    return nil
end

-- small counts as words (the author's ruling: "four falls out of six"; no figures in the telling)
local NUM = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
    "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty" }
for k, w in ipairs({ "one", "two", "three", "four", "five", "six", "seven", "eight", "nine" }) do NUM[20 + k] = "twenty-" .. w end
NUM[30] = "thirty"
function Fr.NumberWord(n) return NUM[tonumber(n) or 0] end

-- =========================================================
-- The facts the page's opinions may stand on (string keys, ns.BankLines'
-- needs): from the signals, the lords' fights and the falls. Facts only.
-- =========================================================
function Fr.Facts(read, plan)
    local f, info = {}, { lords = {}, byFoe = {} }
    local sig = read.signals or { on = {}, facts = {} }
    for k in pairs(sig.on or {}) do f["sig:" .. k] = true end
    if plan.spine then f["spine:" .. plan.spine] = true end
    local pace = sig.facts and sig.facts.pace
    if pace and pace.pace then f["pace:" .. pace.pace] = true end
    local H = read.happened or {}
    local deaths, wipes = H.deaths or {}, H.wipes or {}
    if #deaths == 0 and #wipes == 0 then f.noFall = true end
    -- (1.3, task 4b: a night with falls and no stronger voice of its own still gets
    -- a kicker, by how many fell: one or two, or more; counted, never worded)
    local plainSpine = not (plan.spine == "errors" or plan.spine == "marathon" or plan.spine == "social")
    if not f.noFall and plainSpine and not (sig.on and sig.on.grudge) then
        f.plainNight = true
        if #wipes == 0 and #deaths <= 2 then f.fewFalls = true else f.manyFalls = true end
    end
    local enc = (ns.tale and ns.tale.Encounters) and ns.tale.Encounters(read.events or {}) or {}
    local bosses = ns.narrator.Bosses(read.events or {})
    local must = {}
    for _, foe in ipairs((ns.narratorPlan and ns.narratorPlan.MustName) and ns.narratorPlan.MustName(read.events) or {}) do must[foe] = true end
    local lastKill
    for _, e in ipairs(read.events or {}) do
        if e.kind == "bosskill" and e.foe then lastKill = e.foe
        elseif e.kind == "engage" or e.kind == "reset" or e.kind == "wipe" then lastKill = nil end
    end
    local lordsClean = true
    for _, b in ipairs(bosses) do
        local L = { foe = b.foe, killed = b.killed, failed = b.failed or 0, falls = 0, dur = tonumber(b.dur), key = must[b.foe] or false }
        for _, s in ipairs(enc) do
            if s.foe == b.foe and s.to then
                if s.won then L.killT = s.to L.dur = L.dur or (s.to - s.from) end
                for _, d in ipairs(deaths) do
                    local t = tonumber(d.t)
                    if t and t >= s.from - 5 and t <= s.to + 15 then L.falls = L.falls + 1 end
                end
            end
        end
        if L.falls > 0 or L.failed > 0 then lordsClean = false end
        L.final = (b.foe == lastKill)
        L.routine = L.killed and L.falls == 0 and L.failed == 0 and not L.key and not L.final
        info.lords[#info.lords + 1] = L
        info.byFoe[b.foe] = L
    end
    if #bosses > 0 and lordsClean then f.lordsClean = true end
    info.defeat = plan.unbeaten ~= nil or plan.archetype == "unfinished_delve" or not lastKill
    if not info.defeat then f.finalDown = true end
    -- the party's full falls: when, and whether one came again
    local wt = {}
    for _, w in ipairs(wipes) do wt[#wt + 1] = tonumber(w.t) end
    table.sort(wt)
    info.wipeT = wt[1]
    if #wt >= 1 then f.wipe = true end
    if #wt == 1 then f.noWipeAfter = true end
    local road = sig.facts and sig.facts.roadFalls
    if #wt >= 1 and road and (road.lord or 0) == 0 then f.wipeRoad = true end
    -- (pass 2c) the falls on the road, as a word in the kicker (two to twelve)
    if road and (road.road or 0) >= 2 and road.road <= 12 then f.roadN = true info.roadN = road.road end
    -- the grudge: a lord that threw them back, settled
    local g = sig.on and sig.on.grudge and sig.facts.grudge
    if g then
        info.grudge = g
        if g.clean then f.clean = true end
        if g.clean and (g.wayTalk or 0) > 0 then f.grudgeTalk = true end
    end
    -- the friendly jab: one person far ahead of the next, never after a defeat
    local o = sig.on and sig.on.oftenDown and sig.facts.oftenDown
    if o and not info.defeat and (o.gap or 0) >= Fr.TEASE_GAP and Fr.NumberWord(o.n) and Fr.NumberWord(o.total) then
        info.tease = o
        f.tease = true
        local up = true
        local fin = info.lords[#info.lords]
        for _, L in ipairs(info.lords) do if L.final then fin = L end end
        if fin and fin.killT then
            for _, d in ipairs(deaths) do
                if d.who == o.who and tonumber(d.t) and tonumber(d.t) >= (fin.killT - (fin.dur or 60) - 5) and tonumber(d.t) <= fin.killT + 15 then up = false end
            end
        else up = false end
        if up then f.upright = true end
    end
    if read.talk and read.talk.density then f["talk:" .. read.talk.density] = true end
    return f, info
end


-- (13 Dec) the kicker worded afresh without "the place was theirs", for a
-- telling that already said it (nil: every wording says it, no kicker)
-- (the pen and slots it was drawn with sit beside the frame, not in it, so
-- the plan's dump stays as it was)
local KICK = setmetatable({}, { __mode = "k" })
function Fr.KickPen(fr) return fr and KICK[fr] and KICK[fr].pen end
function Fr.KickFree(fr)
    local k = fr and KICK[fr]
    local pen = k and k.pen
    if not (pen and fr.kickGroup) then return nil end
    local lines = ns.BankFree("page", fr.kickGroup, fr.facts, "theirs")
    if not lines then return nil end
    local foe = k.slots.foe
    local s = pen.Raw("bank.page." .. fr.kickGroup, k.slots, lines)
    return s and pen.W.Cap(pen.W.LordCase(s, { foe })) or nil
end

-- =========================================================
-- The frame, once a run
-- =========================================================
function Fr.Choose(read, plan, pen)
    local facts, info = Fr.Facts(read, plan)
    local fr = { facts = facts, info = info }
    local spineFact = plan.spine and ("spine:" .. plan.spine) or nil
    local foe = info.grudge and info.grudge.foe or ""
    -- (the author 13 Dec: nothing after the opening says how the night went;
    -- the frame speaks of the night only at its end, in the kicker. The
    -- line that stood here drew one wording of three on these nights: that
    -- one roll is still spent, so every other wording of every book, its
    -- title too, stays the one it was.)
    if facts["spine:errors"] or facts["sig:grudge"] or facts["spine:marathon"] or facts["spine:social"]
        or (facts.noFall and facts.finalDown) or facts.plainNight then
        pen.Roll(3)
    end
    local n = info.roadN and Fr.NumberWord(info.roadN) or nil
    if facts.wipe and facts.noWipeAfter and info.wipeT then
        fr.turnGroup = ns.BankBest("page", "turn", facts)
        fr.turn = fr.turnGroup and pen.Bank("page", fr.turnGroup, facts, {}) or nil
    end
    fr.kickGroup = ns.BankBest("page", "kick", facts, spineFact)
    fr.kick = fr.kickGroup and pen.Bank("page", fr.kickGroup, facts, { foe = foe, n = n }) or nil
    KICK[fr] = { pen = pen, slots = { foe = foe, n = n } }
    if fr.kick then fr.kick = pen.W.Cap(pen.W.LordCase(fr.kick, { foe })) end
    if info.tease then
        local o = info.tease
        fr.teaseGroup = ns.BankBest("page", "tease", facts)
        fr.tease = fr.teaseGroup and pen.Bank("page", fr.teaseGroup, facts,
            { S = First(o.who), n = Fr.NumberWord(o.n), total = Fr.NumberWord(o.total) }) or nil
    end
    plan.frame = fr
    -- (pass 2c) the book's few lord and kind fall lines, chosen once from the whole run
    if ns.narratorFalls and ns.narratorFalls.Slots then ns.narratorFalls.Slots(read, plan) end
    return fr
end

-- =========================================================
-- The frame in the chapter book. `items`: the book's paragraphs in order,
-- { text = the marked text (Tale's marks, sentences after CUT), t0, kind };
-- returns the book's own text of each (Page 1 is cut from `text` and lays
-- the same lines itself). The turn opens the first paragraph after the full fall unless that
-- paragraph is a fall; the closings of the last paragraph give way to the
-- jab and the kicker. `fr.said` notes what the book told (the bench).
-- =========================================================
function Fr.Book(fr, items, CUT)
    local out = {}
    for i, it in ipairs(items) do out[i] = it.text end
    local said = {}
    if fr then fr.said = said end
    if not fr then return out end
    if fr.turn and fr.info.wipeT then
        -- (pass 2b: only after the paragraph of the full fall itself, in the
        -- book's order: a paragraph's time can be a late line it sums up)
        local fallen = false
        for i, it in ipairs(items) do
            local t0 = tonumber(it.t0) or 0
            if it.kind == "fall" and t0 >= fr.info.wipeT - Fr.TURN_AFTER then fallen = true end
            if fallen and t0 > fr.info.wipeT + Fr.TURN_AFTER and it.kind ~= "stageLine" then
                if it.kind ~= "fall" then
                    out[i] = CUT .. fr.turn .. " " .. out[i]
                    said.turn = true
                end
                break
            end
        end
    end
    local last = #out
    -- (pass 2b: a staged line is said as typed; the ending goes on the prose before it)
    while last > 1 and items[last].kind == "stageLine" do last = last - 1 end
    if last == 0 then return out end
    -- the last paragraph: its sentences, the plain closings out
    local parts = {}
    for piece in (out[last] .. CUT):gmatch("(.-)" .. CUT) do parts[#parts + 1] = piece end
    local lead = table.remove(parts, 1)   -- whatever stood before the first mark
    local hasKept = false
    for _, p in ipairs(parts) do
        local text = Trim(ns.narratorTale.Unmark(p))
        if text ~= "" and Fr.IsOne(Fr.KEPT_CLOSERS, text) then hasKept = true end
    end
    local kick = not hasKept and fr.kick or nil
    -- ("the place was theirs" once a book: a lord's last line or a block's lead said it)
    local kp = Fr.KickPen(fr)
    if kick and kp and kp.voice == 2 and kp.theirsBook and ns.BankHolds(kick, "theirs") then kick = Fr.KickFree(fr) end
    local kept, keptAt = {}, nil
    for _, p in ipairs(parts) do
        local text = Trim(ns.narratorTale.Unmark(p))
        if kick and text ~= "" and Fr.IsOne(Fr.CLOSERS, text, true) then
            said.closers = (said.closers or 0) + 1
        else
            kept[#kept + 1] = p
            if hasKept and not keptAt and text ~= "" and Fr.IsOne(Fr.KEPT_CLOSERS, text) then keptAt = #kept end
        end
    end
    if keptAt then
        -- (the book's own long-night closing stays the last word; the jab before it)
        if fr.tease then table.insert(kept, keptAt, fr.tease .. " ") said.tease = true end
    else
        if fr.tease then kept[#kept + 1] = fr.tease .. " " said.tease = true end
        if kick then kept[#kept + 1] = kick said.kick = true end
    end
    local s = lead
    for _, p in ipairs(kept) do
        s = s .. CUT .. (p:gsub("%s+$", "")) .. " "
    end
    out[last] = (s:gsub("%s+$", ""))
    return out
end
