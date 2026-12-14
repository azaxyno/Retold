-- Retold - NarratorLevels.lua (1.0)
-- The built-in writer and growing stronger. A level up, yours or a
-- friend's, is a small moment in the book, never a number: the words
-- "level" and the number never reach the prose. Each beat is wrapped in
-- a level mark, [level: Exact Name 20 = the words], so the book shows
-- the words in ember ink with a small star and keeps the number for the
-- card under the mouse (the AI templates write the same marks).
--
-- 1.1.0 (the author, real over invented): the writer adds no feeling of
-- its own to a step. The bank of class lines ("tested her grip, said
-- nothing"), its tones, the lines for every tenth step and the
-- trainer's promise are gone, with everything that chose among them. A
-- step is told by what the log holds:
--  * when it came: after an errand, with the blow that ended a boss,
--    after a fall, on reaching a new place, two at once;
--  * who cheered (told, never quoted);
--  * else plainly, that they grew stronger;
--  * two full beats close together and then shorter ones; every tenth
--    step is its own paragraph;
--  * new lessons at the trainer only when the log shows the visit, and
--    the steps taken while nothing was recording (the book's opening).
-- Local only: it reads the saved run and adds no data.
local _, ns = ...
local Lv = {}
ns.narratorLevels = Lv

-- =========================================================
-- The lines (enUS). {first} the first name, {sub} {obj} {pos} {refl} the
-- pronouns ({Sub}, {Pos} capitalised).
-- =========================================================
-- What a moment says about WHEN
Lv.moments = {
    -- (1.0, the author: "thanks were not the only reward" read like a riddle;
    -- say what happened, warmly)
    questFrom = "{first} finished the errand for {npc}, and came away from it stronger.",
    quest = "{first} finished the errand, and came away from it stronger.",
    boss = "The same blow that ended {boss} made {first} stronger.",
    fall = "{first} had fallen that day, and rose from it stronger.",
    place = "Reaching {place}, {first} felt stronger for the road behind.",
    two = "{a} and {b} grew stronger in the same moment.",
    catchup = "{a} caught up with {b} at last.",
    cheer = "{list} cheered {obj} on.",
    -- (1.3, 13 Dec, the chronicler only: the fight a step came in, and an errand a pair came out of, told only from the log)
    twoQuest = "{a} and {b} grew stronger in the same moment, as the errand came to its end.",
    trash = "While cutting through {foes}, {first} grew stronger.",
    twoQuestNamed = "{a} and {b} grew stronger in the same moment, as {quest} came to its end.",
    twoTrash = "While cutting through {foes}, {a} and {b} grew stronger in the same moment.",
}

Lv.last = "{first} had come as far as the road goes."
-- a step with nothing around it in the log
Lv.plain = "{first} grew stronger."

-- Later beats close together: short
Lv.short = {
    "{first} had grown again.",
    "{first} grew stronger once more, the {nth} time that day.",
    "And {first} grew again.",
}

-- New spells come from the trainer, never with the step (Classic and
-- Forever): told only when the log shows the visit
Lv.trainerPaid = "In {place}, {first} learned what {sub} had earned on the road."

-- While nothing was recording (the book's opening)
Lv.offRecord = {
    mine = "Since {pos} last book, {first} had come a long way.",
    apart = "{first} had grown in the time apart from {o}.",
}

Lv.cheerWords = { "gz", "grats", "gratz", "grtz", "congrats", "congratz", "congratulations", "ding", "gratss", "gzz", "nice ding" }

-- =========================================================
-- Helpers
-- =========================================================
local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Low(s) return " " .. tostring(s or ""):lower():gsub("[^%w%s']", " ") .. " " end
local function HasWord(text, w) return text:find(" " .. w .. " ", 1, true) ~= nil end
local function Hash(s)
    local h = 5381
    s = tostring(s or "")
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
    return h
end
local function Pron(pen, full)
    local pr = pen.P.Pron(full)
    local first = First(full)
    return {
        sub = pr and pr.sub or first, obj = pr and pr.obj or first, pos = pr and pr.pos or (pen.W.Possessive and pen.W.Possessive(first) or first .. "'s"),
        refl = pr and pr.refl or first,
    }
end

local function Fill(pen, text, full, extra)
    local pr = Pron(pen, full)
    local t = { first = First(full), sub = pr.sub, obj = pr.obj, pos = pr.pos, refl = pr.refl,
        Sub = pen.W.Cap(pr.sub), Pos = pen.W.Cap(pr.pos) }
    for k, v in pairs(extra or {}) do t[k] = v end
    return (text:gsub("{(%w+)}", function(k) return t[k] ~= nil and tostring(t[k]) or "" end))
end

-- the words of a beat must never break its mark
local function Clean(s)
    s = tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%[%]=<>|]", "")
    return (s:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Lv.Mark(full, level, words)
    return "[level: " .. tostring(full) .. " " .. tostring(level) .. " = " .. Clean(words) .. "]"
end

-- The book's state for levels (one per book)
local function State(st)
    st.lv = st.lv or { used = {}, full = {}, count = {}, done = {} }
    return st.lv
end

-- the moment a step came in, from the events around it
local function Around(read, e, voice2)
    local P = read.people
    local full = P.Full(e.who)
    local out = {}
    for _, x in ipairs(read.events) do
        local d = e.t - (x.t or 0)
        if x.kind == "bosskill" and d >= -5 and d <= 15 then out.boss = x.foe end
        if x.kind == "quest" and d >= 0 and d <= 120 then
            out.questN = (out.questN or 0) + 1
            out.quest = x
        end
        if x.kind == "death" and P.Full(x.who) == full and d > 0 and d <= 600 then out.fall = true end
        if x.kind == "place" and d >= 0 and d <= 60 then out.place = x.place end
        if x.kind == "level" and x ~= e and math.abs(d) <= 15 and P.Full(x.who) ~= full then out.two = x end
    end
    -- the party's cheer after it (told, never quoted)
    local cheer, seen = {}, {}
    for _, x in ipairs(read.events) do
        local d = (x.t or 0) - e.t
        if x.kind == "chat" and d >= 0 and d <= 90 and x.who and P.Full(x.who) ~= full then
            local low = Low(x.text)
            for _, w in ipairs(Lv.cheerWords) do
                if HasWord(low, w) then
                    local who = P.Full(x.who)
                    if P.Is(who) and not seen[who] then seen[who] = true cheer[#cheer + 1] = First(who) end
                    break
                end
            end
        end
    end
    out.cheer = cheer
    -- (1.3) the common foes of the fight the step came in, never a lord:
    -- a fight that ran across the step, or ended just after it
    local Tl = ns.narratorTale
    if voice2 and not out.boss and Tl and Tl.Foes then
        local lords = {}
        for _, b in ipairs(ns.narrator and ns.narrator.Bosses and ns.narrator.Bosses(read.events) or {}) do lords[b.foe] = true end
        local tally, order = {}, {}
        for _, x in ipairs(read.events) do
            if x.kind == "fight" and x.foes and tonumber(x.t) then
                local dur = tonumber(x.dur) or 0
                local from, to = x.t - dur - 5, x.t + 20
                if e.t >= from and e.t <= to then
                    for _, f in ipairs(Tl.Foes(x.foes)) do
                        if not lords[f.name] then
                            if not tally[f.name] then tally[f.name] = 0 order[#order + 1] = f.name end
                            tally[f.name] = tally[f.name] + (x.n or f.n or 1)
                        end
                    end
                end
            end
        end
        table.sort(order, function(a, b) if tally[a] ~= tally[b] then return tally[a] > tally[b] end return a < b end)
        if #order > 0 then out.trash = { order[1], order[2] } end
    end
    return out
end

local function Upper1(s) return (tostring(s):gsub("^%l", string.upper)) end
-- =========================================================
-- Lv.Beat(pen, read, e, st) -> the beat (a level mark, one or two
-- sentences), and whether it stands as its own paragraph (every tenth
-- step). nil when it was told with another (two at once).
-- =========================================================
function Lv.Beat(pen, read, e, st)
    local S = State(st)
    if S.done[e] then return nil end
    S.done[e] = true
    local P = read.people
    local full = P.Full(e.who)
    local level = tonumber(e.n)
    if not level then return nil end
    S.count[full] = (S.count[full] or 0) + 1
    local milestone = ns.IsMilestone and ns.IsMilestone(level) or (level % 10 == 0)
    local at = Around(read, e, pen.voice == 2)
    local W = pen.W
    local pair = false
    -- close after two full beats: a short line
    local recent = 0
    for _, t in ipairs(S.full) do if e.t - t <= 2400 then recent = recent + 1 end end
    if not milestone and recent >= 2 then
        local n = S.count[full]
        local rows = {}
        for _, s in ipairs(Lv.short) do
            local nth = s:find("{nth}", 1, true)
            if not S.used[s] and (n >= 3 or not nth) then rows[#rows + 1] = s end
            -- (the third time that day says so)
            if nth and n >= 3 and not S.used[s] then rows = { s } break end
        end
        local s = rows[(Hash(tostring(pen.n) .. full .. level) % math.max(1, #rows)) + 1] or Lv.short[1]
        S.used[s] = true
        return Lv.Mark(full, level, Fill(pen, s, full, { nth = W.Nth(n) })), false
    end
    S.full[#S.full + 1] = e.t
    local parts = {}
    if level >= (ns.RP_WORDS and ns.RP_WORDS.maxLevel or 60) then
        parts[#parts + 1] = Fill(pen, Lv.last, full)
    else
        -- when it came
        local lead
        local foes
        if at.trash and not at.boss and not at.fall then
            local names = {}
            for _, n in ipairs(at.trash) do names[#names + 1] = W.Plural(n) end
            foes = W.List(names)
        end
        if at.two and not milestone then
            local other = P.Full(at.two.who)
            S.done[at.two] = true
            pair = true
            -- (1.3: an errand handed in at that moment, or the fight they were in, is told with the pair)
            local key = (pen.voice == 2 and not at.boss and at.quest and "twoQuest") or (foes and "twoTrash") or "two"
            -- (401: one errand, its name known: the line names it)
            local qname = at.quest and at.questN == 1 and type(at.quest.name) == "string" and at.quest.name ~= "" and at.quest.name or nil
            if key == "twoQuest" and qname then key = "twoQuestNamed" end
            lead = Fill(pen, Lv.moments[key], full, { a = First(full), b = First(other), foes = foes, quest = qname })
        elseif at.boss then
            lead = Fill(pen, Lv.moments.boss, full, { boss = at.boss })
        elseif at.fall then
            lead = Fill(pen, Lv.moments.fall, full)
        elseif at.quest then
            local giver = at.quest.to
            lead = Fill(pen, giver and Lv.moments.questFrom or Lv.moments.quest, full, { npc = giver and pen.Npc and pen.Npc(giver) or giver })
        elseif at.place and read.world then
            lead = Fill(pen, Lv.moments.place, full, { place = W.Place(at.place) })
        elseif foes then
            lead = Fill(pen, Lv.moments.trash, full, { foes = foes })
        end
        parts[#parts + 1] = lead or Fill(pen, Lv.plain, full)
    end
    -- the cheer, told and never quoted
    if #at.cheer > 0 then
        local pr = Pron(pen, full)
        -- (1.2: after a pair the cheer is for both: "them")
        if pair then pr = { obj = "them" } end
        parts[#parts + 1] = Upper1(Fill(pen, Lv.moments.cheer, full, { list = W.List(at.cheer), obj = pr.obj }))
    end
    for i, s in ipairs(parts) do parts[i] = Upper1(s) end
    local beat = Lv.Mark(full, level, table.concat(parts, " "))
    -- two at once: the other's own words follow in their own mark
    if at.two and not milestone and S.done[at.two] then
        local other = P.Full(at.two.who)
        local n2 = tonumber(at.two.n)
        S.count[other] = (S.count[other] or 0) + 1
        -- (1.2: the pair line tells both: the second step is a mark with no words of its own,
        -- still counted by the book, the cards, the ribbon and Page 2)
        if n2 then beat = beat .. " " .. Lv.Mark(other, n2, "") end
    end
    return beat, milestone
end

-- A [MILESTONE] spell learned after a step in this run: the trainer's
-- pay-off, once a book
function Lv.Trainer(pen, read, e, st)
    local S = State(st)
    if S.paid or not next(S.count) then return nil end
    local text = tostring(e.text or "")
    local who = text:match("^(.-) learned a new spell: ") or text:match("^(.-) learned a new ability: ")
    if not who or read.people.Full(who) ~= read.people.you or not S.count[read.people.you] then return nil end
    local place
    for _, x in ipairs(read.events) do
        if x.kind == "place" and x.t <= e.t then place = x.place end
    end
    place = place or read.place
    if not place then return nil end
    S.paid = true
    return Fill(pen, Lv.trainerPaid, read.people.you, { place = pen.W.Place(place) })
end

-- =========================================================
-- The steps taken while nothing was recording (Road.lua): the book's
-- opening. Returns paragraphs (every tenth step, each its own) and one
-- line for the opening paragraph, or nil.
-- =========================================================
function Lv.OffRecord(pen, read)
    if not ns.RoadOffRecord then return nil end
    local list = ns.RoadOffRecord(read.adv)
    if #list == 0 then return nil end
    local P = read.people
    local paras, lines = {}, {}
    for _, g in ipairs(list) do
        local full = P.Full(g.who)
        local text = Fill(pen, g.mine and Lv.offRecord.mine or Lv.offRecord.apart, full, { o = First(P.you) })
        local mark = Lv.Mark(full, g.to, Upper1(text))
        if #(g.milestones or {}) > 0 then
            -- (the book shows a tenth step with its emblem)
            local top = g.milestones[#g.milestones]
            paras[#paras + 1] = Lv.Mark(full, top, Upper1(text))
        else
            lines[#lines + 1] = mark
        end
    end
    return { paras = paras, line = #lines > 0 and table.concat(lines, " ") or nil }
end
