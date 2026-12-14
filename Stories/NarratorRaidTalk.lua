-- Retold - NarratorRaidTalk.lua (1.1.0, raid writer)
-- What friends said on a raid night, for the raid realizer
-- (NarratorRaidRealize.lua). A raid's book is its lords and its crowd;
-- the people in it are heard here, and sparingly:
--  * only the recorder and the inner circle are ever quoted. A line of
--    the company never is (the recorder keeps none of them but a raid
--    leader's call, and that is told with no name, by the realizer);
--  * one exchange in an act at most: one line, and the answer another
--    friend gave within RT.ANSWER seconds when there is one;
--  * the line nearest what mattered comes first: within RT.NEAR seconds
--    of a lost try, a first kill or a friend's save, then one inside a
--    lord's own time (from its first meeting to its last, the saved
--    `t` and `tEnd`), then any other;
--  * a line is quoted only when it is fit to: plain letters, short, no
--    game talk, no figure, and nobody named in it who is
--    not of the inner circle.
--
--   RT.Quote(text)         a line as a quote ("...") or nil
--   RT.FromRun(adv)        a saved night -> talk, marks: the inner
--       circle's lines from the night's own log as { t, who, text, ic, answer = { t,
--       who, text } }, and the times of the night's lost tries and
--       kills { t, kind }
--   RT.Fit(text)           a raw line of the log, cleaned; nil when it
--       is out of character, a laugh, a nod or an old joke
--   RT.Pick(raid, plan)    -> { [act] = { who, quote, who2, quote2,
--       near = "wipe" | "kill" | "save" | nil, boss, t } }
-- Nothing is saved here and nothing is random: the same night, the same
-- lines.
local _, ns = ...

local RT = {}
ns.narratorRaidTalk = RT

RT.NEAR = 45            -- seconds around a lost try, a first kill or a save
RT.ANSWER = 30          -- an answer comes within this long
RT.QUOTE_MAX = 80       -- letters of a line worth quoting
RT.WORDS_MIN = 2
RT.ACT_CAP = 40         -- lines of one act that are weighed (four acts: the raid reader's 150, near enough)
-- what a line scores for where it was said
RT.SCORE = { near = 40, lord = 15, answered = 8 }

local function Num(v, d) v = tonumber(v) return v or d end
-- (12 Dec) a call to go back in ("we go again", "replacements are in"):
-- only told after a try was lost, never before the first wipe of the night
RT.RETRY = { "again", "replacement", "one more", "run it back", "reset", "next pull" }
function RT.Retry(text)
    local low = " " .. tostring(text or ""):lower():gsub("[^%a ]", " ") .. " "
    for _, w in ipairs(RT.RETRY) do if low:find(w, 1, true) then return true end end
    return false
end
-- whether a try had been lost before t (the night's own marks, else the
-- lords that turned them back, from their first meeting)
function RT.LostBefore(raid, plan, t)
    t = Num(t, 0)
    local marks = type(raid) == "table" and type(raid.marks) == "table" and raid.marks or nil
    if marks and #marks > 0 then
        for _, m in ipairs(marks) do if m.kind == "wipe" and Num(m.t, 0) < t then return true end end
        return false
    end
    for _, b in ipairs(type(plan) == "table" and plan.visited or {}) do
        if (b.wipes or 0) > 0 and Num(b.t, 0) < t then return true end
    end
    return false
end
local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function First(n) return tostring(n or ""):match("^(%S+)") or "" end

-- A line fit to quote, in quotes, or nil. `cap` gives a known name its
-- capital (the speech reader's own rule).
function RT.Quote(text, cap)
    local S = ns.narratorSpeech
    if type(text) ~= "string" then return nil end
    local t = Trim(text:gsub("|[cC]%x%x%x%x%x%x%x%x", ""):gsub("|[rR]", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("%s+", " "))
    if S and S.Tidy and cap then
        local ok, tidy = pcall(S.Tidy, t, cap)
        if not ok or not tidy then return nil end
        t = Trim(tidy)
    end
    if t == "" or #t > RT.QUOTE_MAX or t:find("[^\32-\126]") or t:find("[\"|%[%]{}%d]") then return nil end
    if not t:find("%a%a") then return nil end
    t = t:gsub("^%l", string.upper)
    if not t:find("[%.!%?]$") then t = t .. "." end
    return "\"" .. t .. "\""
end

-- the names a friend's line may hold: the inner circle's own
local function Circle(raid)
    local by, firsts = {}, {}
    local function Add(n)
        if type(n) == "string" and n ~= "" then by[n] = true firsts[First(n):lower()] = n end
    end
    Add(raid.me)
    for _, p in ipairs(raid.inner or {}) do Add(p.who) end
    return by, firsts
end

-- a word of the line that is somebody's name and not a friend's (the
-- only names of the company the night keeps are its raid leaders')
local function NamesStranger(text, raid, firsts)
    local low = " " .. tostring(text):lower():gsub("[^%a']", " ") .. " "
    for _, q in ipairs(type(raid.companyQuotes) == "table" and raid.companyQuotes or {}) do
        local who = type(q) == "table" and type(q.who) == "string" and q.who or nil
        local first = who and First(who):lower() or ""
        if #first >= 3 and not firsts[first] and low:find(" " .. first .. " ", 1, true) then return true end
    end
    return false
end

-- ---------------------------------------------------------------
-- From a saved night: the reader's understanding of its talk
-- ---------------------------------------------------------------
-- (a light reading of its own: the whole understanding of a night's
-- talk, M.Read, costs more than a raid book may at the night's end.
-- The lines are the inner circle's own, joined when said in one breath.
-- RT.Pick caps them, an act at a time, with R.CapUtterances, and asks
-- whether a line is fit to tell only of the few it would take.)
RT.BREATH = 10
local memo = setmetatable({}, { __mode = "k" })     -- the last reading of a night, while its log has not grown
function RT.FromRun(adv)
    local R = ns.narrator
    if type(adv) ~= "table" or type(adv.fullTimeline) ~= "table" or #adv.fullTimeline == 0 or not (R and R.Events) then return {}, {} end
    local m = memo[adv]
    if m and m.n == #adv.fullTimeline then return m.talk, m.marks end
    local ok, events = pcall(R.Events, adv)
    if not ok or type(events) ~= "table" then return {}, {} end
    -- the circle, by full name and by a first name only one of them bears
    local by, firsts, count = {}, {}, {}
    local function Add(n)
        if type(n) == "string" and n ~= "" and not by[n] then
            by[n] = true
            local f = First(n):lower()
            count[f] = (count[f] or 0) + 1
            firsts[f] = n
        end
    end
    Add(adv.char)
    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
        if type(p) == "table" and p.tier == "inner" then Add(p.name) end
    end
    local function Who(name)
        name = tostring(name or "")
        if by[name] then return name end
        local f = name:lower()
        return count[f] == 1 and firsts[f] or nil
    end
    local function CapName(word) local n = count[word] == 1 and firsts[word] return n and First(n) or nil end
    local marks, utts = {}, {}
    for _, e in ipairs(events) do
        if e.kind == "wipe" or e.kind == "reset" then marks[#marks + 1] = { t = Num(e.t, 0), kind = "wipe" }
        elseif e.kind == "bosskill" then marks[#marks + 1] = { t = Num(e.t, 0), kind = "kill" }
        elseif e.kind == "chat" and type(e.text) == "string" and e.text ~= "" then
            local who = Who(e.who)
            if who then
                local last = utts[#utts]
                local t = Num(e.t, 0)
                if last and last.who == who and t - last.tEnd <= RT.BREATH and last.channel == e.channel then
                    last.text, last.tEnd = last.text .. " " .. e.text, t
                else
                    utts[#utts + 1] = { kind = "chat", who = who, text = e.text, t = t, tEnd = t, channel = e.channel, party = true }
                end
            end
        end
    end
    local talk = {}
    for n, u in ipairs(utts) do
        local line = { t = u.t, who = u.who, text = u.text, cap = CapName, raw = true, channel = u.channel }
        local v = utts[n + 1]
        if v and v.who ~= u.who and v.t - u.tEnd <= RT.ANSWER then line.answer = { t = v.t, who = v.who, text = v.text, raw = true } end
        talk[#talk + 1] = line
    end
    memo[adv] = { n = #adv.fullTimeline, talk = talk, marks = marks }
    return talk, marks
end

-- A line of the night's log, made ready to be judged: cleaned, and nil
-- when it is out of character, only a laugh or a nod, or an old joke
function RT.Fit(text)
    local S = ns.narratorSpeech
    if type(text) ~= "string" or not S then return nil end
    text = S.Clean and S.Clean(text) or text
    if text == "" or (ns.IsOocText and ns.IsOocText(text)) then return nil end
    local _, throwaway = S.Kind(text)
    if throwaway or (S.HasLaugh and S.HasLaugh(text)) then return nil end
    local L = ns.NarratorLexicon and ns.NarratorLexicon() or {}
    local low = " " .. text:lower():gsub("[^%w' ]", " ") .. " "
    for _, cue in ipairs(L.banter or {}) do if low:find(cue) then return nil end end
    return text
end

-- ---------------------------------------------------------------
-- One exchange for each act
-- ---------------------------------------------------------------
-- what the line was near: a lost try, a kill the recorder had not seen
-- before, a friend's save; and the lord whose time it was said in
local function Near(raid, plan, t)
    local boss, near
    for _, b in ipairs(plan.visited or {}) do
        local from, to = Num(b.t, 0), Num(b.tEnd, Num(b.t, 0))
        if t >= from and t <= to + RT.NEAR then
            boss = b
            if b.firstKill and b.killed and math.abs(t - to) <= RT.NEAR then near = "kill"
            elseif #(b.saves or {}) > 0 and (b.wipes or 0) == 0 then near = "save" end
        end
    end
    local marks = type(raid.marks) == "table" and raid.marks or nil
    if marks then
        for _, m in ipairs(marks) do
            if m.kind == "wipe" and math.abs(t - Num(m.t, 0)) <= RT.NEAR then near = near or "wipe" end
        end
    elseif boss and not near and (boss.wipes or 0) > 0 and t < Num(boss.tEnd, Num(boss.t, 0)) then
        -- (no times of the lost tries: a line said between the first
        -- meeting and the last, with a lord that turned them back, was
        -- said after one of them)
        near = "wipe"
    end
    return near, boss
end

function RT.Pick(raid, plan, acts)
    local out = {}
    acts = acts or (type(plan) == "table" and plan.acts) or {}
    local talk = type(raid) == "table" and type(raid.talk) == "table" and raid.talk or {}
    if #talk == 0 or #acts == 0 then return out end
    -- (12 Dec) acts with no times of their own (lords kept without firstT)
    -- give no window to bind a line to, and every line would land on the
    -- last act: the entrance greetings after the last lord. Their windows
    -- are then read from the night's own kills (the k-th act ends with the
    -- kill of its last lord); with no kill in the log, only the first act
    -- takes a line.
    local spans
    if #acts > 1 then
        local spread = false
        for k = 2, #acts do if Num(acts[k].from, 0) > Num(acts[1].from, 0) then spread = true break end end
        if not spread then
            local kills = {}
            for _, m in ipairs(type(raid.marks) == "table" and raid.marks or {}) do
                if m.kind == "kill" then kills[#kills + 1] = Num(m.t, 0) end
            end
            table.sort(kills)
            spans = {}
            local n, from = 0, -math.huge
            for k, a in ipairs(acts) do
                local killed = 0
                for _, b in ipairs(a.bosses or {}) do if type(b) ~= "table" or b.killed ~= false then killed = killed + 1 end end
                n = n + killed
                local to = (#kills > 0 and kills[math.min(n, #kills)] or -math.huge) + (k < #acts and 120 or math.huge)
                if #kills == 0 then to = (k == 1) and math.huge or -math.huge end
                spans[a] = { from = from, to = to }
                from = math.max(from, to)
            end
        end
    end
    local function Within(t)
        if not spans then
            local at = acts[1]
            for _, a in ipairs(acts) do if t >= Num(a.from, 0) then at = a end end
            return at
        end
        for _, a in ipairs(acts) do
            local sp = spans[a]
            if sp and t > sp.from and t <= sp.to then return a end
        end
        return nil
    end
    local S, M = ns.narratorSpeech, ns.narratorMoments
    local by, firsts = Circle(raid)
    -- every line by where it was said (cheap); whether it is fit to
    -- tell is asked only of the ones that would be taken, best first
    -- (an act at a time, the lines that matter most: R.CapUtterances,
    -- the raid reader's own rule, so a long night's last act is heard
    -- as well as its first)
    local R = ns.narrator
    local events = {}
    for _, m in ipairs(type(raid.marks) == "table" and raid.marks or {}) do
        events[#events + 1] = { kind = m.kind == "kill" and "bosskill" or "wipe", t = Num(m.t, 0) }
    end
    local perAct, order = {}, {}
    for i, u in ipairs(talk) do
        if type(u) == "table" and u.who and by[u.who] and type(u.text) == "string" then
            local t = Num(u.t, 0)
            local act = Within(t)
            if act then
                if not perAct[act] then perAct[act] = {} order[#order + 1] = act end
                table.insert(perAct[act], { i = i, u = u, t = t, kind = "chat", party = true, channel = u.channel })
            end
        end
    end
    local kept = {}
    for _, act in ipairs(order) do
        local list = perAct[act]
        if R and R.CapUtterances and #list > RT.ACT_CAP then list = R.CapUtterances(list, events, RT.ACT_CAP) end
        for _, x in ipairs(list) do kept[#kept + 1] = x end
    end
    local cands = {}
    for _, x in ipairs(kept) do
        local i, u = x.i, x.u
        local who = u.who
        do
            local t = Num(u.t, 0)
            local near, boss = Near(raid, plan, t)
            local a = type(u.answer) == "table" and u.answer.who and u.answer.who ~= who and by[u.answer.who] and u.answer or nil
            cands[#cands + 1] = { i = i, t = t, who = who, u = u, near = near, boss = boss, answer = a,
                score = (near and RT.SCORE.near or 0) + (boss and RT.SCORE.lord or 0) + (a and RT.SCORE.answered or 0) }
        end
    end
    table.sort(cands, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.i < b.i
    end)
    local function Line(u)
        local text = u.raw and RT.Fit(u.text) or (not u.raw and u.text) or nil
        if not text or NamesStranger(text, raid, firsts) or (S and S.GameWord and S.GameWord(text)) then return nil end
        local quote = RT.Quote(text, u.cap)
        if quote and select(2, quote:gsub("%a+", "")) >= RT.WORDS_MIN then return quote end
    end
    local ActAt = Within
    -- the best of each act: among the lines of one standing (the same
    -- score), one said in character first; a line told is not told twice
    local used, left = {}, #acts
    local k = 1
    while k <= #cands and left > 0 do
        local last = k
        while cands[last + 1] and cands[last + 1].score == cands[k].score do last = last + 1 end
        for pass = 1, 2 do
            for n = k, last do
                local c = cands[n]
                local act = ActAt(c.t)
                if act and not out[act] and not c.tried then
                    if c.ic == nil then c.ic = (c.u.ic or (pass == 1 and M and M.InCharacter and M.InCharacter(c.u.text))) and true or false end
                    if pass == 2 or c.ic then
                        c.tried = true
                        c.quote = Line(c.u)
                        if c.quote and not used[c.quote] then
                            c.who2, c.quote2 = nil, nil
                            if c.answer then
                                local q2 = Line(c.answer)
                                if q2 and q2 ~= c.quote and not used[q2] then c.who2, c.quote2 = c.answer.who, q2 used[q2] = true end
                            end
                            used[c.quote] = true
                            out[act] = c
                            left = left - 1
                        end
                    end
                end
            end
        end
        k = last + 1
    end
    return out
end
