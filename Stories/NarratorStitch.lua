-- Retold - NarratorStitch.lua (1.3, pass 2b: one moment told as one scene)
-- The chronicler (plan.voice == 2) only. Two jobs, both from recorded facts:
--
-- 1. THE JOINS OF A FALL. The beats of one moment (the pause someone asked
--    for, the cause someone saw, who fell, that nobody stood) become one or
--    two sentences instead of five entries (NarratorRealizeFall.lua):
--      join.never   the pause asked for, then the fall within St.PAUSE
--                   seconds: "It never came: ..." (the ask was for a pause
--                   to drink or rest, Tier 1, and the fall came first)
--      clause.all   "..., then the rest, until nobody was left on their feet"
--    A cause is said only where someone said it (say.cause, worded fact
--    first by the chronicler, W.lines2).
--
-- 2. THE QUOTE RULE (PLAN_PASS2 B and F, the author 13 Dec). A line quoted
--    on its own, one no other line answers or sets up, is told only tied to
--    the beat it was said at: a fall, a lord's end, the start of a fight or
--    a lord's, the end of a fight, within S.TIE seconds BEFORE or after it
--    (so a warning before a pull stays with it). The tie is said ("From the
--    floor, ...", "Kelris had barely fallen when ..."). A line of a staged
--    exchange is told in its block (NarratorStage.lua). Anything else leaves
--    the prose; the talk card and the Full Log keep it. In-character lines,
--    a spotlight moment's lines, lines by the fire and another tongue stay.
-- Data in, text out. Local only.
local _, ns = ...

local S = {}
ns.narratorStitch = S

S.TIE = 30          -- seconds around a beat a lone line is tied to it
S.TIE_FOUGHT = 20   -- seconds after a fight's end
S.NEAR = 30         -- seconds: another voice this near makes a line part of an exchange
S.PAUSE = 20        -- seconds from a pause asked for to the fall that came first
-- a pause asked for (Tier 1 situations, NarratorTier1.lua)
S.PAUSES = { mana = true, pause = true, water = true }
-- which tie wins when two beats are as near (the speaker's own fall first)
S.RANK = { fellSelf = 1, kill = 2, pull = 3, fellOther = 4, fight = 5, fought = 6 }

local function Marks(s)
    local m, body = tostring(s or ""):match("^([%z\1-\31]*)(.*)$")
    return m or "", body or ""
end

-- is this line part of an exchange the book tells together (asked and
-- answered, a setup and what it drew)?
function S.Linked(w, u)
    if u.qaQ or u.qaA or u.qaSetup or u.answers or u.replyKept or u.echo or u.reply or u.reaction or u.setupOf then return true end
    -- (or another voice spoke right beside it: the book tells the two together)
    local t = tonumber(u.t) or 0
    for _, v in ipairs(w.utts or {}) do
        if v ~= u and v.kind == "chat" and v.picked and v.who ~= u.who and math.abs((tonumber(v.t) or 0) - t) <= S.NEAR then
            return true
        end
    end
    for _, v in ipairs(w.utts or {}) do
        if v ~= u and (v.qaA == u or v.qaSetup == u or v.answers == u or v.echo == u or v.replyKept == u or v.setupOf == u
            or (type(v.reply) == "table" and v.reply.u == u)) then
            return true
        end
    end
    return false
end

-- a line that stays in the prose on its own, tied or not
function S.Keep(w, u)
    if u.inCharacter or u.byFire or u.sitByFire or u.inArc or u.tongue or u.cheer then return true end
    local m = w.plan and w.plan.uttSpot and w.plan.uttSpot[u]
    return m and m.mode == "spotlight" or false
end

-- the run's events with a time, in order, and where to start for a line said
-- at t: the last event more than the longest look-back before it. An index
-- is kept per event list; a list that is not in time order is walked whole.
local function BeatIndex(w, t)
    local events = w.events or {}
    local ix = w.beatIndex
    if not (ix and ix.src == events and ix.n == #events) then
        ix = { src = events, n = #events, list = {}, ts = {}, sorted = true }
        local prev
        for _, e in ipairs(events) do
            local et = tonumber(e.t)
            if et then
                ix.list[#ix.list + 1] = e
                ix.ts[#ix.ts + 1] = et
                if prev and et < prev then ix.sorted = false end
                prev = et
            end
        end
        w.beatIndex = ix
    end
    if not ix.sorted then return ix.list, 1 end
    local back = math.max(S.TIE, S.TIE_FOUGHT)
    local lo, hi = 1, #ix.ts + 1
    while lo < hi do
        local mid = math.floor((lo + hi) / 2)
        if ix.ts[mid] < t - back then lo = mid + 1 else hi = mid end
    end
    return ix.list, lo
end

-- the beat a line was said at, within the tie window: { kind, who, foe, d }
function S.Beat(w, u)
    local t = tonumber(u.t)
    if not t then return nil end
    local P = w.P
    local best
    local function Try(kind, d, x)
        if d < 0 then return end
        x = x or {}
        x.kind, x.d = kind, d
        if not best or d < best.d or (d == best.d and S.RANK[kind] < S.RANK[best.kind]) then best = x end
    end
    -- (the events are walked from the first one that can still tie to the
    -- line, found in a kept index; the book is word for word the same)
    local list, from = BeatIndex(w, t)
    for i = from, #list do
        local e = list[i]
        local et = tonumber(e.t)
        if et then
            if et > t + S.TIE then break end
            if e.kind == "death" and e.who and t - et <= S.TIE then
                if P.Full(e.who) == P.Full(u.who) then Try("fellSelf", t - et)
                elseif P.Is(P.Full(e.who)) then Try("fellOther", t - et, { who = P.Full(e.who) }) end
            elseif e.kind == "bosskill" and e.foe and t - et <= S.TIE then Try("kill", t - et, { foe = e.foe })
            elseif e.kind == "engage" and e.foe then Try("pull", et - t, { foe = e.foe })
            elseif e.kind == "fight" then
                local from = et - (tonumber(e.dur) or 0)
                Try("fight", from - t)
                if e.outcome == "won" and t - et <= S.TIE_FOUGHT then Try("fought", t - et) end
            end
        end
    end
    return best
end

-- the tie's lead, or nil
function S.TieLead(w, beat)
    local pen = w.pen
    local f = { ["tie:" .. beat.kind] = true }
    local lines = ns.BankLines("stitch", "tie." .. beat.kind, f)
    if not lines then return nil end
    local slots = { who = beat.who and pen.Name(beat.who) or "", foe = beat.foe and pen.Boss(beat.foe) or "" }
    return pen.Raw("stitch.tie." .. beat.kind, slots, lines)
end

-- a sentence with a lead before it ("From the floor, " .. "Solbrasa asked: ...")
function S.Led(sentence, lead)
    local W = ns.NarratorWords()
    local m, body = Marks(sentence)
    return m .. W.Cap(lead .. W.Small(body))
end

-- WALK.say, before telling a line: nil (tell it as before), or
-- { lone = true, lead = <tie lead or nil> }
function S.LoneLine(w, u)
    if not (w.plan and w.plan.voice == 2) then return nil end
    if u.kind ~= "chat" or S.Keep(w, u) or S.Linked(w, u) then return nil end
    local beat = S.Beat(w, u)
    return { lone = true, beat = beat, lead = beat and S.TieLead(w, beat) or nil }
end

-- =========================================================
-- The joins of a fall
-- =========================================================
-- the pause asked for right before the fall: "It never came: "
function S.Never(w, lw, firstDeathT)
    if not (lw and lw.told) then return nil end
    local T1 = ns.narratorTier1
    local key = T1 and T1.Match and T1.Match(lw, w.pen, { raw = true })
    if not (key and S.PAUSES[key]) then return nil end
    -- (pass 2c) only a pause asked for outside a fight: "oom" in the middle of one is not
    if T1.InFight and T1.InFight(lw, w.pen) then return nil end
    local gap = (tonumber(firstDeathT) or 0) - (tonumber(lw.tEnd or lw.t) or 0)
    if gap < 0 or gap > S.PAUSE then return nil end
    local lines = ns.BankLines("stitch", "join.never", { ["join:never"] = true })
    return lines and w.pen.Raw("stitch.join.never", {}, lines) or nil
end

-- a fall sentence ending on "nobody was left": the clause in place of its stop
function S.AllInto(w, sentence)
    local lines = ns.BankLines("stitch", "clause.all", { ["clause:all"] = true })
    local clause = lines and w.pen.Raw("stitch.clause.all", {}, lines)
    if not clause then return nil end
    -- (the tags of Page 1 sit after the stop: Tale.Tag)
    local body, tags = tostring(sentence):match("^(.-)%.([%z\1-\31%d]*)$")
    if not body then return nil end
    return body .. clause .. "." .. tags
end
