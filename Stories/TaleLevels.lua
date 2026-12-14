local _, ns = ...

-- =========================================================
-- The short tale, where each step in growing is told (1.1.0, the
-- two-page overhaul; the copy is Dev/TWO_PAGER_COPY.md, section 1).
-- Every step someone took on a run goes to one of two places:
--  * earned: an interlude of its own on Page 1, at its scene (the last
--    step, every tenth, one with a lord's fall, one in the middle of a
--    lord's fight, one after being driven back, one a friend cheered);
--  * routine: no words on Page 1, only the star on the map, the ribbon
--    and the company.
-- At most two interludes a tale and one a scene; the order above is the
-- priority. (1.3, the chronicler's page, v2: the reader's own step wins its
-- scene's one place and the tale's last one; a step told inside its
-- partner's line travels with that line.) Built when the tale is opened from the scenes' own level
-- marks and the run's lines, never saved: b.tier is "earned" or
-- "routine" and b.why says which rule (a plain fact, not words).
-- What was taken off the record is Tale.epigraph, never a scene's.
--  * Tale.Encounters: the span of each lord's fight (engaged to the end
--    of it), for "in the middle of a lord's fight" and the map's ping;
--  * Tale.Voices: what one friend kept doing through the run (the
--    narrator's voices), for the company's epithets.
-- =========================================================
local Tale = ns.tale
local function First(s)
    s = tostring(s or "")
    if s == "" then return "" end
    return Tale.First(s)
end

Tale.INTERLUDE_MAX = 2
Tale.EMBER = "8e3a14"   -- the ink of a level-up's words (the desk's TL.EMBER reads it)
Tale.STAR_MARK = "|TInterface\\AddOns\\Retold\\Media\\Tale\\ink-star.png:12:12:0:-1|t"
Tale.COMEBACK_SECS, Tale.COMEBACK_CAP = 600, 1800
Tale.CHEER_SECS = 90
Tale.WHY_ORDER = { last = 1, milestone = 2, fall = 3, midfight = 4, comeback = 5, cheered = 6 }

-- ---------------------------------------------------------
-- The lords' fights: { foe, from, to, won } in the run's order. A fight
-- that was never closed in the log has no span.
function Tale.Encounters(ev)
    local out, open = {}, {}
    local function Close(foe, to, won, dur)
        for i = #open, 1, -1 do
            local o = open[i]
            if o.foe == foe or not foe or not o.foe then
                out[#out + 1] = { foe = o.foe or foe, from = o.from, to = to, won = won }
                table.remove(open, i)
                return
            end
        end
        -- (a kill with no pull in the log: its own length says when it began)
        if won and tonumber(dur) and dur > 0 and to then
            out[#out + 1] = { foe = foe, from = math.max(0, to - dur), to = to, won = true }
        end
    end
    for _, e in ipairs(ev or {}) do
        local t = tonumber(e.t)
        if t then
            local foe = e.foe and e.foe ~= "" and e.foe or nil
            if e.kind == "engage" then
                -- (a second pull with none closed between: the first ended unseen)
                for i = #open, 1, -1 do if open[i].foe == foe then table.remove(open, i) end end
                open[#open + 1] = { foe = foe, from = t }
            elseif e.kind == "bosskill" then
                Close(foe, t, true, e.dur)
            elseif e.kind == "wipe" or e.kind == "reset" then
                Close(foe, t, false)
            end
        end
    end
    table.sort(out, function(a, b) return a.from < b.from end)
    return out
end

-- ---------------------------------------------------------
-- Which rule earns a step (nil: routine). e is the level line.
local function Cheered(ev, e, who)
    local Lv = ns.narratorLevels
    local words = Lv and Lv.cheerWords
    if not words then return 0 end
    local seen, n = {}, 0
    for _, x in ipairs(ev) do
        local d = (tonumber(x.t) or 0) - e.t
        if x.kind == "chat" and d >= 0 and d <= Tale.CHEER_SECS and x.who and First(x.who) ~= who then
            local low = " " .. tostring(x.text or ""):lower():gsub("[^%w%s']", " ") .. " "
            for _, w in ipairs(words) do
                if low:find(" " .. w .. " ", 1, true) then
                    local f = First(x.who)
                    if not seen[f] then seen[f] = true n = n + 1 end
                    break
                end
            end
        end
    end
    return n
end

local function Earned(n, e, ev, enc, owner)
    local max = ns.RP_WORDS and ns.RP_WORDS.maxLevel or 60
    if n and n >= max then return "last" end
    if n and (ns.IsMilestone and ns.IsMilestone(n) or n % 10 == 0) then return "milestone" end
    if not e then return nil end
    local t = e.t
    for _, x in ipairs(ev) do
        if x.kind == "bosskill" and tonumber(x.t) then
            local d = t - x.t
            if d >= -15 and d <= 5 then return "fall" end
        end
    end
    for _, s in ipairs(enc) do
        if s.to and t >= s.from and t <= s.to then return "midfight" end
    end
    -- driven back: after a wipe, before they left (ten minutes, or until
    -- the next lord fell when that is longer, never past half an hour)
    for _, w in ipairs(ev) do
        if w.kind == "wipe" and tonumber(w.t) and t > w.t then
            local limit = Tale.COMEBACK_SECS
            for _, k in ipairs(ev) do
                if k.kind == "bosskill" and tonumber(k.t) and k.t > w.t then
                    limit = math.max(limit, k.t - w.t)
                    break
                end
            end
            if t - w.t <= math.min(limit, Tale.COMEBACK_CAP) then return "comeback" end
        end
    end
    local who = First(e.who)
    local c = Cheered(ev, e, who)
    if c >= (who == owner and 2 or 1) then return "cheered" end
    return nil
end

-- (1.3) the same rule for the narrator's signals (NarratorSignals.lua, "steps")
Tale.EarnedStep = Earned

-- Sets b.tier / b.why on each level mark of each scene. Marks carry the
-- person and the step (b.n); the run's own line for it, when the
-- recording is kept, tells the moment. An AI's page is its own: its marks
-- all stand.
function Tale.LevelTiers(st, scenes, ev, v2)
    local owner = First(st and st.char or "")
    local byKey = {}
    for _, e in ipairs(ev or {}) do
        if e.kind == "level" and e.who and tonumber(e.n) and tonumber(e.t) then
            byKey[First(e.who) .. "|" .. tonumber(e.n)] = e
        end
    end
    local enc = Tale.Encounters(ev)
    local cands, byB = {}, {}
    for si, sc in ipairs(scenes or {}) do
        local partner
        for li, b in ipairs(sc.levels or {}) do
            b.tier, b.why = "routine", nil
            if sc.ai then
                b.tier, b.why = "earned", "ai"
            else
                local n = tonumber(b.n)
                local e = byKey[First(b.who) .. "|" .. tostring(n)]
                b.t = e and e.t or nil
                local why = Earned(n, e, ev or {}, enc, owner)
                -- (1.2: a step told inside its partner's line has no words to stand as an interlude)
                if why and b.words ~= "" then
                    local c = { b = b, si = si, li = li, why = why, rank = Tale.WHY_ORDER[why], own = v2 and First(b.who) == owner or nil }
                    cands[#cands + 1] = c
                    byB[b] = c
                elseif v2 and b.words == "" and partner then
                    -- (1.3, 13 Dec) it travels with its partner's line ("Elaini and
                    -- Solbrasa grew stronger in the same moment"): the line is the
                    -- reader's own when either step is, and earns by the better rule
                    local c = byB[partner]
                    if not c then
                        c = { b = partner, si = si, li = li - 1, why = why, rank = why and Tale.WHY_ORDER[why] }
                        if why then cands[#cands + 1] = c byB[partner] = c end
                    elseif why and Tale.WHY_ORDER[why] < c.rank then
                        c.why, c.rank = why, Tale.WHY_ORDER[why]
                    end
                    if c and First(b.who) == owner then c.own = true end
                    b.with = partner.who
                end
                if b.words ~= "" then partner = b end
            end
        end
    end
    table.sort(cands, function(a, b)
        -- (1.3: the reader's own step first, so it wins its scene and the last place)
        if (a.own and 1 or 0) ~= (b.own and 1 or 0) then return a.own and true or false end
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.si ~= b.si then return a.si < b.si end
        return a.li < b.li
    end)
    local taken, perScene = 0, {}
    for _, c in ipairs(cands) do
        -- (the author 13 Dec, second ruling: one interlude a scene again, for
        -- everyone. The reader's own step is sorted first, so it takes its
        -- scene's place over a friend's; the friend's step stays on Page 2
        -- and in the book.)
        if taken < Tale.INTERLUDE_MAX and not perScene[c.si] then
            c.b.tier, c.b.why = "earned", c.why
            taken = taken + 1
            perScene[c.si] = true
        end
    end
    -- (1.3, 13 Dec) on the chronicler's page a step with words stands in the
    -- prose where it happened (Tale.InlineLevels), never one a scene: every
    -- one whose token is still in its scene's text is told
    for _, sc in ipairs(scenes or {}) do
        if sc.v2 then
            for li, b in ipairs(sc.levels or {}) do
                if b.words and b.words ~= "" and (sc.text or ""):find("\2" .. li .. "\3", 1, true) then
                    b.tier, b.why = "earned", b.why or "inline"
                end
            end
        end
    end
    return scenes
end

-- A leveling day (the author's pick, 9 Dec): no step earned an interlude
-- but the owner took two or more, so the last scene closes on one plain
-- sentence (never marked as a beat). Returns the sentence, or nil.
Tale.LEVEL_DAY = "{first} came home stronger than {sub} set out."
function Tale.LevelingDay(st, scenes)
    local owner = First(st and st.char or "")
    if owner == "" or #(scenes or {}) == 0 then return nil end
    local mine = 0
    for _, sc in ipairs(scenes) do
        if sc.ai then return nil end
        for _, b in ipairs(sc.levels or {}) do
            if b.tier == "earned" then return nil end
            if First(b.who) == owner then mine = mine + 1 end
        end
    end
    if mine < 2 then return nil end
    local sub = "they"
    local L = ns.NarratorLexicon and ns.NarratorLexicon()
    for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
        if type(p) == "table" and First(p.name) == owner then
            local pr = L and L.report and L.report.person[tonumber(p.sex) or 0]
            if pr then sub = pr.sub end
        end
    end
    local line = Tale.LEVEL_DAY:gsub("{first}", owner):gsub("{sub}", sub)
    local last = scenes[#scenes]
    last.text = ((last.text or "") ~= "" and (last.text .. " ") or "") .. line
    last.levelDay = true
    return line
end

-- ---------------------------------------------------------
-- What one friend kept doing (the narrator's voices), read once per run
local voiceOf = { run = nil, n = -1, list = nil }
function Tale.Voices(st)
    local run = type(st) == "table" and ns.StoryRun and ns.StoryRun(st) or nil
    local M, V = ns.narratorMoments, ns.narratorVoices
    if not (run and M and M.Read and V and V.Choose) then return nil end
    local n = #(type(run.fullTimeline) == "table" and run.fullTimeline or {})
    if voiceOf.run == run and voiceOf.n == n then return voiceOf.list end
    local ok, list = pcall(function() return V.Choose(Tale.RunRead(run) or M.Read(run)) end)
    voiceOf.run, voiceOf.n, voiceOf.list = run, n, ok and type(list) == "table" and list or nil
    return voiceOf.list
end

-- =========================================================
-- (1.3, the chronicler's page) The hover card of a level line: a title and
-- two or three plain lines read from facts already kept (the Road, the
-- bonds, the saved runs); nothing is recorded for it and nothing is
-- guessed. A missing record is a shorter card, never an error.
--   Title   "<First> - Level <N>"
--   Line 1  "During <foe> (<X>m into the run)" or "On the road (...)"
--   Line 2  a cheer typed by someone else within 15 s, as typed, and who
--   Line 3  the reader's own step: days, place and what lay between; a
--           kept companion: how many dungeons together, last step
-- Line 3 is the owner's private history: never on a shared copy.
-- =========================================================
Tale.CHEER_CARD_SECS = 15
Tale.CHEER_CARD_MAX = 40   -- letters: a short cheer, not a speech
local DAY = 86400

-- The cheer line: the first short cheer by someone else after the step
local function CheerLine(ev, t, who)
    local words = ns.narratorLevels and ns.narratorLevels.cheerWords
    if not (words and tonumber(t)) then return nil end
    for _, x in ipairs(ev or {}) do
        local d = (tonumber(x.t) or -1) - t
        local text = tostring(x.text or "")
        if x.kind == "chat" and x.who and d >= 0 and d <= Tale.CHEER_CARD_SECS and First(x.who) ~= who
            and #text <= Tale.CHEER_CARD_MAX then
            local low = " " .. (text:lower():gsub("[^%w%s']", " ")) .. " "
            for _, w in ipairs(words) do
                if low:find(" " .. w .. " ", 1, true) then
                    return '"' .. text .. '" ' .. First(x.who)
                end
            end
        end
    end
    return nil
end

local function IsDungeonRun(adv)
    return ns.StoryKindOf and ns.StoryKindOf(adv) == "dungeon" and tonumber(adv.startTime) ~= nil
end

-- The reader's own falls in one run (their name only)
local function OwnFalls(adv, owner)
    local by = type(adv.deathsBy) == "table" and adv.deathsBy or {}
    if ns.FoldNameCounts then by = ns.FoldNameCounts(by, adv) or by end
    local n = 0
    for who, c in pairs(by) do
        if First(who) == owner then n = n + (tonumber(c) or 0) end
    end
    return n
end

-- the most recent step below level n that the road kept for this name: (entry, level) or nil
local function PrevStep(name, n)
    local r = name and ns.RoadTable and ns.RoadTable(name)
    if not (r and type(r.levels) == "table") then return nil end
    local best, at
    for k, v in pairs(r.levels) do
        k = tonumber(k)
        if k and k < n and type(v) == "table" and tonumber(v.t) and (not at or k > at) then best, at = v, k end
    end
    return best, at
end

local function Num(n, one, many) return n .. " " .. (n == 1 and one or many) end

local function OwnLine(st, n, e)
    local key = st.char
    local cur = key and ns.RoadEntry(key, n)
    local prev, pn = PrevStep(key, n)
    if type(cur) ~= "table" or not prev or not tonumber(cur.t) then return nil end
    local days = math.floor((cur.t - prev.t) / DAY)
    if days < 0 then return nil end
    local zone = type(prev.zone) == "string" and prev.zone ~= "" and (" (" .. prev.zone .. ")") or ""
    local line = (days == 0 and ("Same day as Level " .. pn .. zone))
        or (Num(days, "day", "days") .. " since Level " .. pn .. zone)
    local owner, runs, falls = First(st.char), 0, 0
    for _, adv in ipairs(ns.MyRuns and ns.MyRuns() or {}) do
        local s = tonumber(adv.startTime)
        if s and s >= prev.t and s <= cur.t and IsDungeonRun(adv) then
            runs = runs + 1
            falls = falls + OwnFalls(adv, owner)
        end
    end
    if runs > 0 then
        line = line .. " - " .. Num(runs, "dungeon", "dungeons") .. ", "
            .. (falls == 0 and "no falls" or Num(falls, "fall", "falls")) .. " along the way"
    end
    return line
end

local function Nth(k)
    local last, tens = k % 10, k % 100
    return k .. ((tens >= 11 and tens <= 13 and "th") or (last == 1 and "st") or (last == 2 and "nd") or (last == 3 and "rd") or "th")
end

-- The companion's full name in this run, when the run names them
local function FullNameIn(run, first)
    for _, p in ipairs(type(run) == "table" and type(run.participants) == "table" and run.participants or {}) do
        local nm = type(p) == "table" and p.name or p
        if type(nm) == "string" and First(nm) == first then return nm end
    end
    return nil
end

-- A known friend always gets the line: the count is the one Page 2 shows ("7th run together")
local function FriendLine(st, run, who, n)
    local full = FullNameIn(run, who)
    if not full then return nil end
    local okc, nth = pcall(function() return Tale.LedgerShared and Tale.LedgerShared(st, full) end)
    nth = okc and tonumber(nth) or 0
    if nth < 1 then   -- (the ledger knows no shared run: count the reader's own dungeon runs that held them)
        for _, adv in ipairs(ns.MyRuns and ns.MyRuns() or {}) do
            if IsDungeonRun(adv) and tonumber(run.startTime) and adv.startTime <= run.startTime and FullNameIn(adv, who) then
                nth = nth + 1
            end
        end
    end
    if nth < 1 then return nil end
    local line = Nth(nth) .. " dungeon together"
    local step = n and PrevStep(full, n)
    local pn = select(2, PrevStep(full, n))
    if step and not step.apart then
        local where = type(step.zone) == "string" and step.zone ~= "" and (" in " .. step.zone) or ""
        return line .. " - last rose to " .. pn .. where
    end
    local ck = ns.CompanionByName and ns.CompanionByName(full)
    local rec = ck and RetoldDB and RetoldDB.players and RetoldDB.players[ck]
    local place = type(rec) == "table" and rec.firstMetPlace
    -- (340: the zone alone; a place kept as "Zone - Subzone" reads long on the card)
    if type(place) == "string" then place = (place:match("^(.-)%s+%-%s+") or place):match("^%s*(.-)%s*$") end
    -- (1.3 polish) their level then and on the last run together, read from the
    -- saved rosters (participants[i].level); a level not kept is left out
    local metLv, lastLv = Tale.FriendLevels(run, full, type(rec) == "table" and rec.firstMet or nil)
    local last = lastLv and (" - Lv " .. lastLv .. " last run") or ""
    if type(place) == "string" and place ~= "" then
        return "First met in " .. place .. (metLv and (" (Lv " .. metLv .. ")") or "") .. last .. " - " .. line:sub(1, 1):lower() .. line:sub(2)
    end
    if lastLv then return line .. last end
    return line
end

-- A friend's level from the kept rosters: (when first met, on the last dungeon
-- run together before this one). The first is said only when the earliest kept
-- run with them is on the day they were first met; else nil (firstMet keeps a
-- date and a place only). Nothing new is recorded for it.
local function RosterLevel(adv, full)
    for _, p in ipairs(type(adv) == "table" and type(adv.participants) == "table" and adv.participants or {}) do
        if type(p) == "table" and p.name == full then
            local lv = tonumber(p.level)
            return (lv and lv >= 1 and lv <= 100) and math.floor(lv) or nil
        end
    end
    return nil
end
function Tale.FriendLevels(run, full, firstMet)
    local ok, metLv, lastLv = pcall(function()
        local now = type(run) == "table" and tonumber(run.startTime)
        if not (now and type(full) == "string") then return nil, nil end
        local first, last
        for _, adv in ipairs(ns.MyRuns and ns.MyRuns() or {}) do
            local s = tonumber(adv.startTime)
            if s and adv ~= run and IsDungeonRun(adv) and RosterLevel(adv, full) then
                if s < now and (not last or s > tonumber(last.startTime)) then last = adv end
                if s <= now and (not first or s < tonumber(first.startTime)) then first = adv end
            end
        end
        local met
        local day = type(firstMet) == "string" and firstMet:match("^(%d%d%d%d%-%d%d%-%d%d)") or nil
        if first and day and date and date("%Y-%m-%d", tonumber(first.startTime)) == day then met = RosterLevel(first, full) end
        local lastLv = last and RosterLevel(last, full) or nil
        -- (a first meeting that was the last run itself says its level once)
        if met and last == first then lastLv = nil end
        return met, lastLv
    end)
    if ok then return metLv, lastLv end
    return nil, nil
end

-- Tale.LevelCard(st, run, ev, enc, b) -> title, { lines }, or nil
function Tale.LevelCard(st, run, ev, enc, b)
    local ok, title, lines = pcall(function()
        local n, who = tonumber(b.n), First(b.who)
        if not n or who == "" then return nil end
        local out, t = {}, tonumber(b.t)
        local during
        for _, x in ipairs(enc or {}) do
            if t and x.foe and x.from and x.to and t >= x.from - 5 and t <= x.to + 15 then during = x.foe end
        end
        local into = t and (t < 60 and " (early in the run)" or (" (" .. math.floor(t / 60) .. "m into the run)")) or ""
        out[1] = (during and ("During " .. during) or "On the road") .. into
        local cheer = t and CheerLine(ev, t, who)
        if cheer then out[#out + 1] = cheer end
        -- (line 3 is the owner's own history: nothing on a shared copy)
        if not st.shared and type(run) == "table" then
            local own = First(st.char or "")
            local l3
            if own ~= "" and who == own then l3 = OwnLine(st, n, b)
            elseif own ~= "" then l3 = FriendLine(st, run, who, n) end
            if l3 then out[#out + 1] = l3 end
        end
        return who .. " - Level " .. n, out
    end)
    if ok and title then return title, lines end
    return nil
end
