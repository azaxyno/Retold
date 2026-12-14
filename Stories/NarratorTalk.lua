-- Retold - NarratorTalk.lua (0.8.3)
-- The built-in writer tells what was said. One thing said (an utterance
-- NarratorMoments.lua has read and marked) becomes the narrator's own
-- sentence, by the kind of line it is ("she had forgotten to soul gem
-- the healer"), or, when it is one of the few lines that landed, the
-- speaker's own words, cleaned.
--  * The pen (Talk.NewPen): names (the first name; the whole one only
--    where two share it, in the class's colour), "she" for the subject of two
--    sentences in a row, and the wording picked from NarratorWords.lua.
--  * Talk.Tell(u, pen, para, o) adds the sentences of one utterance to a
--    paragraph. It never guesses: a line it can neither retell by a safe
--    pattern nor quote is left out. A quote is the line as typed (1.1.0).
-- Local only: it reads the reading of a saved run and stores nothing.
local _, ns = ...
local S = ns.narratorSpeech
local Bank = ns.NARRATOR_BANKS.exchanges     -- Banks/Bank_Exchanges.lua

local Talk = {}
ns.narratorTalk = Talk

local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Count(s, pattern) return select(2, tostring(s):gsub(pattern, "")) end

-- =========================================================
-- The pen
-- =========================================================
function Talk.NewPen(read, seed)
    local W = ns.NarratorWords()
    local P = read.people
    local pen = { read = read, P = P, W = W, n = tonumber(seed) or 1, last = {}, quotes = 0 }
    pen.seed0 = pen.n
    -- 1.1.0 (phase 4): what the paragraph being written has said so far
    -- (pen.NewPara starts it afresh; see pen.Subject and pen.Ref below)
    pen.disc = { mentionedInPara = {} }
    local mix = not (ns.Get and ns.Get("storyFirstNames") == false)

    -- a word in one of the story's inks (the book darkens it for paper)
    function pen.Ink(hex, text)
        if not hex or text == nil or text == "" then return text end
        return "|cff" .. hex .. tostring(text) .. "|r"
    end
    local function ClassInk(full)
        local p = P.by[full]
        local file = p and p.classFile and tostring(p.classFile):upper()
        return file and ns.CLASS_COLORS and ns.CLASS_COLORS[file] or nil
    end
    -- a person as written now: the first name, always (1.2, the author's
    -- ruling W2); the whole name only when two of the party share the
    -- first name (then for both, every time) or when first names are off.
    -- The cover, the party list and Page 2 keep the whole names.
    function pen.Name(full)
        full = P.Full(full)
        if not P.by[full] then return full end
        local first = First(full)
        local unique = P.firsts[first:lower()] == full
        local shown = (mix and unique) and first or full
        pen.disc.mentionedInPara[full] = true
        return pen.Ink(ClassInk(full), shown)
    end
    -- (1.0: the class colour of a person, for the introductions)
    pen.ClassInk = ClassInk
    -- 1.0: a boss is told by what it is AND by its name (the author 4 Dec: names
    -- still matter, they are just not enough alone): the first time its
    -- look with the name after it ("a trogg chieftain of the caves,
    -- Oggleflint,"), later its short look and name ("the trogg chief
    -- Oggleflint"), or the name alone when it already says what it is
    -- ("Twilight Lord Kelris"). A boss with no row (BossWords.lua) keeps
    -- its name. The comma after the name goes when the sentence ends there
    -- (pen.Raw). 1.1.0: `brief` (a boss in a montage of several) goes
    -- straight to the short look and the name.
    local bossSaid = {}
    function pen.Boss(foe, brief)
        local look, short
        if ns.BossWords then look, short = ns.BossWords(foe) end
        local key = tostring(foe or ""):lower()
        -- (1.2: "The Butcher" inside a sentence is "the Butcher": the article is lower case and
        -- outside the ink; where the sentence begins with it, W.Cap sets it again)
        local article, bare = W.Article(foe)
        local name = article .. pen.Ink(ns.COLORS and ns.COLORS.boss, bare)
        if not look then bossSaid[key] = true return name end
        local first = not bossSaid[key]
        bossSaid[key] = true
        if first and not brief then return pen.Ink(ns.COLORS and ns.COLORS.boss, look) .. ", " .. name .. "," end
        local noun = short:match("(%a+)$")
        if noun and key:find(noun:lower(), 1, true) then return name end
        return short .. " " .. name
    end
    -- a boss in a title: its short look in capitals ("The Turtle"), else its name
    function pen.BossTitle(foe)
        local short
        if ns.BossWords then short = select(2, ns.BossWords(foe)) end
        return short and W.Title(short) or foe
    end
    -- 1.0 (A26): a place inside a sentence, with its one line the first
    -- time the book names it ("Blackfathom Deeps, a drowned temple under
    -- the Ashenvale shore,"; a comma left before a full stop is taken out
    -- when the book is put together). `bare`: the name only, but it counts
    -- as said.
    local placeSaid = {}
    function pen.Place(name, bare)
        local shown = W.Place(name)
        local key = tostring(name or ""):lower()
        if key == "" or placeSaid[key] then return shown end
        placeSaid[key] = true
        local line = not bare and ns.PlaceWords and ns.PlaceWords(name)
        return line and (shown .. ", " .. line .. ",") or shown
    end
    -- someone of the world: the whole name once, then the short one
    -- ("Sten Stoutarm", then "Sten"; a title stays with its name)
    local met = {}
    function pen.Npc(name)
        name = tostring(name or "")
        local first = name:match("^(%S+)%s")
        if not first then return name end
        if not met[name] then
            met[name] = true
            met["1:" .. first] = (met["1:" .. first] or 0) + 1
            return name
        end
        if W.rank[first:lower()] or (met["1:" .. first] or 0) > 1 or #first < 3 then return name end
        return first
    end
    function pen.Roll(n)
        pen.n = (pen.n * 1103515245 + 12345) % 2147483648
        return (pen.n % n) + 1
    end
    -- 1.1.0 (writer overhaul, phase 1): the Cooldown Ring. The wording
    -- is still rolled from the run's seed (pen.Roll), so a rebuild of the
    -- same run is the same book; the ring only steps past a pick that
    -- the last few sentences already used: the same template line (last
    -- RING_LINES picks), or the same syntactic opener within the same
    -- family of lines (last RING_OPENERS picks of "boss.*", "fall.*", ...)
    -- when another wording is there. Nothing random besides the seed.
    local RING_LINES, RING_OPENERS = 5, 2
    pen.ring = {}
    local function Opener(tpl)
        local a, b = tostring(tpl):match("^%s*(%S+)%s*(%S*)")
        if not a then return "" end
        if a:sub(1, 1) == "{" then return a .. " " .. b:lower() end
        return a:lower()
    end
    local function Cooling(family, tpl, opener)
        local ring, seenOpener = pen.ring, 0
        for i = #ring, math.max(1, #ring - RING_LINES + 1), -1 do
            if ring[i].tpl == tpl then return true end
        end
        for i = #ring, 1, -1 do
            if ring[i].family == family then
                seenOpener = seenOpener + 1
                if ring[i].opener == opener then return true end
                if seenOpener >= RING_OPENERS then break end
            end
        end
        return false
    end
    -- a sentence of the language, its slots filled; never the same wording
    -- of a fact twice in a row (nor the same opener, see the ring)
    -- (`lines`: the wordings to pick from when they are not the language
    -- table's own, as for a flavor bank; the key still names them in the ring)
    function pen.Raw(key, slots, lines)
        local bank = lines or W.lines[key]
        -- (1.3) the chronicler (pen.voice == 2, NarratorFalls.lua): its own
        -- wording of a key where it has one, and never a retired one
        if pen.voice == 2 then bank = ns.narratorFalls.Wordings(key, bank, lines) end
        if type(bank) == "string" then bank = { bank } end
        if not bank then return nil end
        local at = pen.Roll(#bank)
        if #bank > 1 and pen.last[key] == at then at = (at % #bank) + 1 end
        local family = tostring(key):match("^([^%.]+)") or key
        if #bank > 1 and Cooling(family, bank[at], Opener(bank[at])) then
            -- first a wording that is cool; when every wording of a small
            -- bank is warm, the one used longest ago
            local best, bestAge
            for step = 0, #bank - 1 do
                local cand = ((at - 1 + step) % #bank) + 1
                if cand ~= pen.last[key] then
                    if not Cooling(family, bank[cand], Opener(bank[cand])) then best = cand break end
                    local age = 0
                    for i = #pen.ring, 1, -1 do
                        if pen.ring[i].tpl == bank[cand] then age = #pen.ring - i + 1 break end
                    end
                    if age == 0 then age = 1000 end
                    if not bestAge or age > bestAge then best, bestAge = cand, age end
                end
            end
            if best then at = best end
        end
        pen.last[key] = at
        pen.ring[#pen.ring + 1] = { family = family, tpl = bank[at], opener = Opener(bank[at]) }
        if #pen.ring > 12 then table.remove(pen.ring, 1) end
        -- a boss's name closes its look with a comma, unless the sentence
        -- or another comma follows it (pen.Boss)
        local out = W.Fill(bank[at], slots or {})
        out = out:gsub(",(|r)([%.!%?;:,])", "%1%2"):gsub(",([%.!%?;:,])", "%1")
        return out
    end
    function pen.Line(key, slots)
        local s = pen.Raw(key, slots)
        return s and W.Cap(s) or nil
    end
    -- the subject of a sentence: "she" when the sentence before was hers
    -- and nobody else it could mean was named since
    -- 1.1.0 (phase 4): the paragraph's discourse state, pen.disc:
    --   activeSubject    the full name of the last single subject
    --   lastGender       "he", "she" or "they" (no pronoun known) of it
    --   mentionedInPara  everyone the paragraph has named so far
    -- A new paragraph (and so a new chapter) starts it afresh. Someone
    -- named again in the same paragraph is "she" / "her" (pen.Subject for
    -- the one a sentence is about, pen.Ref for any form), unless another
    -- of the same pronoun stands in the paragraph too: then the name, so
    -- nobody has to guess who "she" is. Someone with no known pronoun is
    -- always named. No roll is spent on any of it: the same run, the same book.
    function pen.NewPara()
        pen.subj, pen.blur = nil, nil
        pen.disc = { mentionedInPara = {} }
    end
    local function Gender(full)
        local pr = P.Pron(full)
        return pr and pr.sub or "they"
    end
    function pen.Ambiguous(full)
        local g = Gender(full)
        for other in pairs(pen.disc.mentionedInPara) do
            if other ~= full and Gender(other) == g then return true end
        end
        return false
    end
    local function Active(full)
        local d = pen.disc
        d.activeSubject, d.lastGender = full, Gender(full)
    end
    function pen.Subject(full)
        full = P.Full(full)
        local pr = P.Pron(full)
        if pen.subj == full and pr and not pen.blur and not pen.Ambiguous(full) then
            Active(full)
            return pr.sub
        end
        pen.subj, pen.blur = full, nil
        Active(full)
        return pen.Name(full)
    end
    -- someone in a sentence, in the form it needs ("sub" she, "obj" her,
    -- "pos" her): the pronoun when the paragraph has named them already
    -- and it can mean nobody else, else the name (the first name once the
    -- book has given the whole one)
    function pen.Known(full)
        full = P.Full(full)
        return (P.by[full] and P.Pron(full) and pen.disc.mentionedInPara[full] and not pen.Ambiguous(full)) and true or false
    end
    function pen.Ref(full, form)
        full = P.Full(full)
        form = form or "sub"
        local pr = P.by[full] and P.Pron(full)
        if pr and pen.Known(full) then
            if form == "sub" then pen.subj, pen.blur = full, nil Active(full) end
            return pr[form]
        end
        if form == "sub" then pen.subj, pen.blur = full, nil Active(full) end
        local name = pen.Name(full)
        return form == "pos" and (name .. "'s") or name
    end
    -- every form at once, for a line that may use any of them: the
    -- pronouns when the paragraph knows who is meant, else the name
    -- (Sub, Obj, Pos open a sentence)
    function pen.Forms(full)
        full = P.Full(full)
        local pr = pen.Known(full) and P.Pron(full) or nil
        local name = pen.Name(full)
        pen.subj, pen.blur = full, nil
        Active(full)
        if pr then
            return { known = true, sub = pr.sub, obj = pr.obj, pos = pr.pos, Sub = W.Cap(pr.sub), Obj = W.Cap(pr.obj), Pos = W.Cap(pr.pos) }
        end
        return { sub = name, obj = name, pos = name .. "'s", Sub = name, Obj = name, Pos = name .. "'s" }
    end
    -- a line of a flavor bank (Stories/Banks/): `group` of bank `name`,
    -- only when every fact the group declares it needs is in `facts`
    function pen.Bank(name, group, facts, slots)
        -- (the need check is the banks' own rule: ns.BankLines, BankPick.lua;
        -- the pick stays the book's: its seed and its cooldown ring)
        local lines = ns.BankLines(name, group, facts)
        if not lines then return nil end
        return pen.Raw("bank." .. name .. "." .. group, slots, lines)
    end
    function pen.Other(full)
        full = P.Full(full)
        local a, b = P.by[full], pen.subj and P.by[pen.subj]
        if a and b and full ~= pen.subj and tonumber(a.sex) == tonumber(b.sex) then pen.blur = true end
        return pen.Name(full)
    end
    -- the slots of a person: {S}, {he} {him} {his} {himself}, and of the
    -- one spoken to: {to}, {he2} {him2} {his2}
    function pen.Slots(who, to)
        local t = {}
        local pr, name = P.Pron(who), First(P.Full(who))
        t.S = pen.Subject(who)
        -- (1.1.0: with no known pronoun the object is "them", never the name
        -- again: "Mira pulled them back", not "Mira pulled Isolde back")
        t.he, t.him, t.his, t.himself = pr and pr.sub or name, pr and pr.obj or "them", pr and pr.pos or W.Possessive(name), pr and pr.refl or name
        if to then
            local p2, n2 = P.Pron(to), First(P.Full(to))
            t.to = pen.Other(to)
            t.he2, t.him2, t.his2 = p2 and p2.sub or n2, p2 and p2.obj or n2, p2 and p2.pos or W.Possessive(n2)
            t.He2 = W.Cap(t.he2)
        end
        return t
    end
    return pen
end

-- =========================================================
-- A quote: the speaker's own words, cleaned, or nil
-- =========================================================
local function QuoteOf(text, pen, always)
    local q, meta = S.Tidy(text, pen.P.Cap)
    -- (1.1.0: a short reply kept for the line it answers, "mb sry", is
    -- quoted although it is a throwaway on its own)
    if not q and always then
        q = S.Clean(text)
        local n = Count(q, "[%w']+")
        meta = { words = n, short = n <= 3, shouted = false }
        if q == "" then q = nil end
    end
    if not q then return nil end
    -- an item link reads as its name
    q = q:gsub("%[([^%]]+)%]", "%1")
    if meta.short then
        -- a few words sit inside the narrator's sentence
        q = q:gsub("[%.!%?,]+$", "")
        return q, meta
    end
    if not q:find("[%.!%?]$") then q = q .. "." end
    return q, meta
end
Talk.QuoteOf = QuoteOf

-- The acts the narrator retells in its own words, best first
local RETELL = { ownup = 9, cause = 9, forgot = 8, giveup = 8, request = 7, askhave = 6, askmind = 6, need = 5, think = 5, tell = 4, plan = 4, say = 1 }
-- For these the retelling says more than the line itself, even when the
-- line landed
local RETELL_FIRST = { ownup = true, cause = true, forgot = true, request = true, giveup = true, askhave = true, askmind = true }
local MAX_CLAUSE = 14

-- the narrator spells its own sentence right
local function Spell(c)
    local L = ns.NarratorLexicon()
    return (c:gsub("[%a']+", function(w)
        local fixed = L.typo[w:lower()]
        return fixed and fixed ~= "" and fixed or nil
    end):gsub("%f[%a]more then%f[%A]", "more than"))
end

local function Clause(a, pen)
    local c = a.clause
    if type(c) ~= "string" or c == "" or Count(c, "%S+") > MAX_CLAUSE then return nil end
    c = Spell(c)
    -- a loose "then" or "now" at the end only ties the line to the talk
    -- around it ("she could go after Anacondra then")
    if Count(c, "%S+") > 3 then c = c:gsub("%s+then$", ""):gsub("%s+now$", ""):gsub("%s+anyway$", "") end
    return (pen.P.Proper(c):gsub("%[([^%]]+)%]", "%1"):gsub("%f[%a]had had%f[%A]", "had"))
end

local function Answer(u)
    local ans = u.answer
    if not ans then return nil end
    for _, x in ipairs(ans.acts or {}) do
        if x.act == "agree" or x.act == "coming" then return "yes", ans.who end
        if x.act == "deny" then return "no", ans.who end
    end
    return nil
end

-- 1.1.0: how much a line someone said is worth keeping beside another
-- real line (Page 1's cut, the words kept on Page 2): its own score,
-- and more when it was said in character, laughed at, answered back,
-- shouted, or said after a fall. Flags only; no word is read here.
function Talk.Spark(u)
    if type(u) ~= "table" then return 0 end
    return (tonumber(u.score) or 0) + (u.inCharacter and 6 or 0) + (u.landed and 6 or 0) + (u.reaction and 4 or 0)
        + (u.isComeback and 3 or 0) + (u.shout and 3 or 0) + (u.replyKept and 3 or 0) + (u.afterFall and 2 or 0) + (u.dying and 2 or 0)
end

-- 1.1.0: would this clause read rough when retold? A thing named bare
-- after a word that takes one ("needed to get manuscript in the water"):
-- the speaker dropped an article, and the narrator's sentence would too.
-- Such a line is quoted as it was said (Talk.Tell).
local function Rough(clause)
    if type(clause) ~= "string" then return false end
    local L = ns.NarratorLexicon()
    local takes = false
    for w in ns.StripColors(clause):gmatch("%S+") do
        local bare = w:gsub("[%.,!%?;:]+$", "")
        local low = bare:lower()
        if takes and low ~= "" and not L.bareOk[low] and not L.takesThing[low] and bare == low and low:find("^%l+$")
            and not low:find("s$") and not low:find("ing$") and not low:find("ed$") and not low:find("ly$") then
            return true
        end
        takes = L.takesThing[low] == true and w == bare
    end
    return false
end
Talk.Rough = Rough

-- One act of an utterance in the narrator's words. Returns the sentence
-- (its first letter not yet set up) and what follows it, or nil.
local function RetellAct(u, a, pen, o)
    local act = a.act
    local clause = Clause(a, pen)
    local function Raw(key, extra)
        local t = pen.Slots(u.who, a.to)
        for k, v in pairs(extra or {}) do t[k] = v end
        return pen.Raw(key, t)
    end
    -- the reason someone gives right after owning up is an explanation
    local explains = pen.ownWho == u.who and pen.ownAt and u.t - pen.ownAt <= 90
    if act == "ownup" then
        pen.ownWho, pen.ownAt = u.who, u.tEnd or u.t
        if clause then
            if clause:find("^had ") then
                local pr = pen.P.Pron(u.who)
                clause = (pr and pr.sub or First(u.who)) .. " " .. clause
            end
            return Raw("say.ownup", { clause = clause })
        elseif a.thing then return Raw("say.ownupThing", { thing = a.thing })
        elseif a.sorryFor then return Raw("say.ownupFor", { what = Spell(a.sorryFor) })
        elseif u.afterFall then return Raw("say.ownupPlain") end
    elseif act == "forgot" then
        if clause and (Count(clause, "%S+") >= 5 or o.near) then return Raw("say.forgot", { clause = clause }) end
    elseif act == "request" then
        if a.what == "res" then
            if u.granted and u.helper then return Raw("say.resGranted", { helper = pen.Other(u.helper) }) end
            return Raw(u.granted and "say.resGot" or "say.res")
        end
        if not clause then return nil end
        local s = Raw(a.to and "say.request" or "say.requestAll", { clause = clause })
        local yn, who = Answer(u)
        if yn and u.answer.throwaway then return s, pen.Line(yn == "yes" and "react.yes" or "react.no", { who = pen.Other(who) }) end
        return s
    elseif act == "askhave" then
        if not a.thing then return nil end
        local s = Raw(a.to and "say.askhave" or "say.askhaveAll", { thing = a.thing })
        local yn, who = Answer(u)
        if yn and a.to and who == pen.P.Full(a.to) then
            local t = pen.Slots(u.who, a.to)
            return s, pen.Line(yn == "yes" and "react.hadIt" or "react.hadNot", t)
        end
        return s
    elseif act == "askmind" then
        local s = Raw(clause and "say.askmind" or "say.askmindPlain", { clause = clause })
        local yn = Answer(u)
        if yn and u.answer.throwaway then return s, pen.Line("react.nobodyMinded") end
        return s
    elseif act == "cause" then
        -- only as the talk about a fall; anywhere else it is an ordinary line
        if u.afterFall and a.cause then return Raw("say.cause", { thing = a.cause }) end
    elseif act == "tell" then
        if not clause then return nil end
        if a.may then return a.to and Raw("say.tellMay", { clause = clause }) or nil end
        if a.together then return Raw("say.lets", { clause = clause }) end
        if a.negative then return Raw(a.to and "say.tellNot" or "say.tellNotAll", { clause = clause }) end
        return Raw(a.to and "say.tell" or "say.tellAll", { clause = clause })
    elseif act == "plan" then
        if clause then return Raw("say.plan", { clause = clause }) end
    elseif act == "need" then
        if clause then return Raw("say.need", { clause = clause }) end
    elseif act == "think" then
        if clause then
            -- "she had thought she got it": the thinking is the sentence's own
            clause = clause:gsub("^%a+ had thought%s+", ""):gsub("^%a+ thought%s+", ""):gsub("^that%s+", "")
            return Raw((a.unsure or u.afterFall) and "say.suspect" or "say.think", { clause = clause })
        end
    elseif act == "say" then
        if clause then return Raw(explains and "say.explain" or (u.answers and not u.answers.throwaway) and "say.answer" or "say.say", { clause = clause }) end
    elseif act == "giveup" then
        -- only the end of something the same voice was after
        if not o.after then return nil end
        local thanks = false
        local utts = pen.read.utts
        for k = u.n, math.min(#utts, u.n + 2) do
            local v = utts[k]
            if v.who == u.who and v.t - u.tEnd <= 40 then
                for _, x in ipairs(v.acts or {}) do if x.act == "thanks" then thanks = true end end
            end
        end
        local key = "say.giveup" .. (thanks and "Thanks" or "")
        return Raw(key)
    end
    return nil
end

-- The speech verb of a quote: by how the line was said (its own words,
-- or that it made them laugh), else the plain "said", which real books
-- let disappear but never let pile up
local function MoodOf(u)
    local L = ns.NarratorLexicon()
    local text = tostring(u.text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    for _, m in ipairs(L.leadMood or {}) do
        for _, cue in ipairs(m.cues) do
            if text:find(cue) then return m.mood end
        end
    end
    return nil
end
local function Verb(u, pen, kind)
    local key
    if u.question then key = "verb.asked"
    elseif kind == "answered" and (u.isComeback or u.comeback) then key = "verb.comeback"
    elseif u.landed and kind ~= "answered" then key = "verb.joke"
    else
        local mood = MoodOf(u)
        if u.cheer then key = "verb.cheer"
        elseif mood then key = "verb." .. mood
        elseif u.inCharacter and kind == "said" then
            -- (1.3: with the new first page on, for a dungeon or raid night, in-character talk is
            -- said calmly: "proclaimed" suits a speech, not a quip across the party)
            local calm = pen.voice == 2
            key = calm and "verb.inCharacter.calm" or "verb.inCharacter"
        else key = kind == "answered" and "verb.answered" or (kind == "inline" and "verb.inline" or "verb.said") end
    end
    -- 0.8.3: a plain line from someone whose tone you set: "teased"
    local toned = (key == "verb.said" or key == "verb.inline" or key == "verb.inCharacter" or key == "verb.inCharacter.calm") and ns.narratorPeople.ToneVerb(pen, u.who) or nil
    if toned then pen.saidRun = 0 return toned end
    local v = pen.Raw(key)
    -- "said" twice running is fine; a third time the narrator finds another
    if v == "said" then
        pen.saidRun = (pen.saidRun or 0) + 1
        if pen.saidRun > 2 then
            local others = kind == "said" and { "remarked", "spoke up" } or { "called out" }
            v, pen.saidRun = others[pen.Roll(#others)], 0
        end
    else
        pen.saidRun = 0
    end
    return v
end

-- The lead of a quote that stands on its own line
local function QuoteLead(u, pen, meta, o)
    local t = pen.Slots(u.who)
    if o.plain then return pen.Raw("quote.plain", t) end
    if u.afterSoon then
        return pen.Raw(u.afterSoon.who == u.who and "quote.afterSoonSame" or "quote.afterSoon", t)
    end
    if u.tooSoon and u.soonSure then return pen.Raw("quote.tooSoon", t) end
    if u.stranger then return pen.Raw("quote.stranger", { who = u.who }) end
    -- an answer only where the line it answers was told; two quotes in a
    -- row are talk ("said", "answered", "went on")
    local close = pen.toldAt and u.t - pen.toldAt <= 60
    local toTold = (u.answers and u.answers.told and u.answers.who ~= u.who)
        or (close and pen.toldWho ~= u.who and (pen.toldQuote or u.isComeback or u.isBanter or u.punchline))
    if toTold and not u.question then t.verb = Verb(u, pen, "answered") return pen.Raw("quote.answered", t) end
    if close and pen.toldWho == u.who and pen.toldQuote and not u.question then return pen.Raw("quote.wentOn", t) end
    -- (1.1.0: a chant or a battle cry is led in by where it was raised)
    if u.cheer and not o.about and not u.question then
        local f = Bank.LineFacts(u, pen.read)
        local led = pen.Bank("exchanges", (f["before:boss"] and "cheer.before:boss") or (f["after:bosskill"] and "cheer.after:bosskill")
            or (f.road and "cheer.road") or "cheer", f, t)
            or pen.Bank("exchanges", "cheer", f, t)
        if led then return led end
    end
    t.verb = Verb(u, pen, "said")
    if o.about then
        t.thing = o.about
        return pen.Raw("quote.about", t)
    end
    if u.question then return pen.Raw("quote.asked", t) end
    if meta.shouted then return pen.Raw("quote.shouted", t) end
    if u.combat and u.landed then return pen.Raw("quote.inFight", t) end
    return pen.Raw("quote.said", t)
end

local function Laughers(u, pen)
    local names, seen = {}, {}
    for _, who in ipairs(u.landed or {}) do
        if not seen[who] then seen[who] = true names[#names + 1] = pen.Other(who) end
    end
    return pen.W.List(names)
end

-- An emote as a deed in the past ("hissed at Mira"), the other players
-- of the party named as the book names them, "you" the player; nil when
-- it is no plain emote (W.Emote). who: whose emote it is.
function Talk.EmoteDeed(text, own, who, pen)
    local deed = pen.W.Emote(text, own)
    if not deed then return nil end
    for _, p in ipairs(pen.P.list) do
        if p.name ~= who and deed:find(p.name, 1, true) then
            local a, b = deed:find(p.name, 1, true)
            deed = deed:sub(1, a - 1) .. pen.Other(p.name) .. deed:sub(b + 1)
        end
    end
    return (deed:gsub("%f[%a]your%f[%A]", pen.W.Possessive(First(pen.P.you))):gsub("%f[%a]you%f[%A]", First(pen.P.you)))
end

-- =========================================================
-- Talk.Tell: the sentences of one utterance, added to `para`.
-- o: later (seconds since the thing told before it, for "a while
-- later"), near (told right after its neighbour), after (the same voice
-- was after something), plain (right after its own line in another
-- tongue), must (told even when it is no gem). Returns how many
-- sentences it added, and a short quote fit for a chapter's title.
-- =========================================================
function Talk.Tell(u, pen, para, o)
    o = o or {}
    local W = pen.W
    local before = #para
    pen.said = nil
    -- (1.2) the run of sentences holding a quote goes on into a new paragraph only when the
    -- paragraph before held just that one sentence (a sentence alone joins the next one's)
    if para ~= pen.qParaRef then
        if not (pen.qParaRef and #pen.qParaRef <= 1) then pen.qRun = 0 end
        pen.qParaRef = para
    end
    -- (1.3, pass 2b, the chronicler only) a line of a staged exchange is told
    -- as its whole block the first time the walk meets one of its lines
    -- (NarratorStage.lua); its other lines then add nothing
    local blk = pen.voice == 2 and pen.stage and pen.stage.of[u]
    if blk then
        if ns.narratorStage.Put(blk, function(s) para[#para + 1] = W.Cap(s) end) then
            pen.qRun = 0
            return #para - before
        end
        return 0
    end
    local lead = (o.later and o.later >= 90) and pen.Raw("later", { later = W.Later(o.later) }) or ""
    -- (1.2) a quote that would be the fourth sentence in a row holding one, in the fall's
    -- talk told whole, joins the sentence before it: "x", and Wick replied: "y."
    local weave = false
    local OPENERS = { A = true, Soon = true, Then = true, Later = true, After = true, Some = true, The = true, Before = true, With = true,
        Once = true, When = true, On = true, One = true, Moments = true, Not = true, Nobody = true, In = true,
        He = true, She = true, They = true, It = true, His = true, Her = true, Their = true }
    local function Put(s)
        if not s then return end
        if weave then
            weave = false
            local prev = para[#para]
            if type(prev) == "string" and #para >= 1 and prev:find('["]%.?$') and not prev:find("[%z\1-\8]$") then
                local joint = prev:find('[%?!]"$') and " and " or ", and "
                prev = prev:gsub('%."$', '"'):gsub('"%.$', '"')
                local first = s:match("^%u%l*")
                if first and OPENERS[first] then s = first:lower() .. s:sub(#first + 1) end
                para[#para] = prev .. joint .. s
                return
            end
        end
        if #para == before and lead ~= "" then
            -- "a while later, she asked": the pronoun keeps its small letter
            s = lead .. W.Small(s)
        end
        pen.qRun = 0
        para[#para + 1] = W.Cap(s)
    end
    local gemTitle

    -- an emote is told as a deed
    if u.kind == "emote" then
        local deed = Talk.EmoteDeed(u.text, u.own, u.who, pen)
        if deed then
            local t = pen.Slots(u.who)
            t.deed = deed
            Put(pen.Raw("say.emote", t))
            -- (1.1.0: the sound the game gives it, "Ouch.", is a beat of its own)
            local sound = W.EmoteTail(u.text)
            if sound then Put(sound) end
            pen.toldAt, pen.toldWho, pen.toldQuote = u.tEnd or u.t, u.who, false
        end
        return #para - before
    end

    -- another tongue: which one, the words, and what they mean
    if u.tongue and u.act == "tongue" then
        local tg = u.tongue
        local t = pen.Slots(u.who)
        t.lang = tg.lang
        local onlyCurse = #tg.said > 0
        for _, m in ipairs(tg.said) do if m ~= "curse" then onlyCurse = false end end
        local q = QuoteOf(u.text, pen)
        if not q then
            if onlyCurse then Put(pen.Raw("tongue.cursed", t)) end
            return #para - before
        end
        q = q:gsub("^%l", string.upper)
        if not q:find("[%.!%?]$") then q = q .. "." end
        local key = "tongue.said"
        local f = Bank.LineFacts(u, pen.read)
        if o.sameTongue then key, f.sameTongue = "tongue.answered", true
        elseif u.combat or pen.read.happened.FightAt(u.t) then key, f.inFight = "tongue.inFight", true end
        local led = pen.Bank("exchanges", (f.sameTongue and "tongue.sameTongue") or (f.inFight and "tongue.inFight") or "tongue", f, t)
        Put((led or pen.Raw(key, t)) .. " \"" .. q .. "\"")
        if not o.sameTongue then
            local means, seen = {}, {}
            for _, m in ipairs(tg.said) do
                local word = W.meaning[m]
                if word and not seen[word] then seen[word] = true means[#means + 1] = word end
            end
            if #means > 0 then Put(pen.Raw("tongue.means", { meanings = W.List(means) })) end
        end
        pen.quotes = pen.quotes + 1
        pen.toldAt, pen.toldWho, pen.toldQuote = u.tEnd or u.t, u.who, true
        return #para - before
    end

    -- 1.2 (Tier 1 of the two tiers of chat): routine talk in a plain situation is
    -- told in the narrator's own fixed words, its typed lines left to the card
    if ns.narratorTier1 and ns.narratorTier1.Tell(u, pen, Put, o) then
        pen.toldAt, pen.toldWho, pen.toldQuote = u.tEnd or u.t, u.who, false
        return #para - before
    end

    local gem = u.setupOf or u.reaction or u.echo or u.replyKept or u.dying or u.goodbye or u.shout or u.qaQ or u.qaA or u.parting or u.cheer or u.landed or u.isComeback or u.comeback or u.banter or u.isBanter or u.tooSoon or u.afterSoon or u.inCharacter
        or u.stranger or u.punchline or o.plain or o.quote
    local strong = false
    for _, a in ipairs(u.real or {}) do if RETELL_FIRST[a.act] then strong = true end end

    local wove = false
    local capped = false
    local function TryQuote()
        -- (1.1.0: a shouted warning is quoted as the shout, a why or how with a question mark)
        -- (zero censorship: the whole line as typed, so a shout keeps the words that set it up)
        local q, meta = QuoteOf(u.text, pen, u.replyKept and true or nil)
        if not q then return false end
        -- (1.2: never four sentences in a row that each hold a quote: the fourth line of a
        -- run goes to its talk card, not onto the page; the fall's talk is told whole)
        do
            local run = pen.qRun or 0
            if run >= 3 then
                if u.afterFall or u.inArc or o.must then weave = true else capped = true return false end
            end
            pen.qRunWas, wove = run, weave
        end
        if u.qaQ and not q:find("[%.!%?]$") then q = q .. "?" elseif u.qaQ then q = q:gsub("%.$", "?") end
        if meta.short and not u.stranger and not o.plain and not u.afterSoon and not (u.tooSoon and u.soonSure) then
            -- a short line and its short answer share one sentence
            local prev = para[#para]
            if pen.inlinePara == para and pen.inlineAt == #para and prev and pen.inlineWho ~= u.who and (u.isBanter or u.isComeback or u.answers or u.punchline)
                and prev:find("\"%.$") and not prev:find("answered") then
                para[#para] = prev:gsub("%.$", "") .. pen.Raw("quote.inlinePairTail", { S2 = pen.Subject(u.who), q = q, verb = Verb(u, pen, "answered") })
            else
                local t = pen.Slots(u.who)
                t.q = q
                local answer = u.isBanter or u.isComeback or u.punchline or (u.answers and not u.answers.throwaway)
                t.verb = Verb(u, pen, answer and "answered" or "inline")
                Put(pen.Raw((u.isBanter or u.isComeback or u.punchline or (u.answers and not u.answers.throwaway)) and "quote.inlineAnswer" or "quote.inline", t))
            end
            pen.inlinePara, pen.inlineAt, pen.inlineWho = para, #para, u.who
            if meta.words >= 2 then gemTitle = q end
        else
            if meta.words <= 4 then gemTitle = q end
            q = q:gsub("^%l", string.upper)
            if not q:find("[%.!%?]$") then q = q .. "." end
            Put(QuoteLead(u, pen, meta, o) .. " \"" .. q .. "\"")
        end
        pen.quotes = pen.quotes + 1
        -- (the sentences in a row that hold a quote: the paragraph may not hold a fourth)
        pen.qRun = (wove and (pen.qRunWas or 0)) or ((pen.qRunWas or 0) + 1)
        -- (the words as they stand on the page: NarratorCards.lua)
        pen.said = q
        -- (every line quoted in the book, for the back cover's pick)
        pen.quoted = pen.quoted or {}
        pen.quoted[#pen.quoted + 1] = { text = q, u = u }
        return true
    end

    local quoted = false
    if gem and (not strong or u.setupOf or u.replyKept) then quoted = TryQuote() end
    -- (1.2) a line the run of quotes left out stays in its card, never retold
    if capped then return 0 end
    if not quoted then
        -- the acts worth retelling, the two best, in the order they were said
        local acts = {}
        for i, a in ipairs(u.real or {}) do
            if RETELL[a.act] then acts[#acts + 1] = { a = a, i = i, w = RETELL[a.act] } end
        end
        table.sort(acts, function(x, y) if x.w ~= y.w then return x.w > y.w end return x.i < y.i end)
        while #acts > 2 do table.remove(acts) end
        table.sort(acts, function(x, y) return x.i < y.i end)
        local told = 0
        -- (1.1.0: a retelling that would read rough is no retelling: the
        -- line stands as it was said)
        local rough = false
        for _, x in ipairs(acts) do rough = rough or Rough(Clause(x.a, pen)) end
        if rough then
            quoted = TryQuote()
            if capped then return 0 end
            if quoted then acts = {} told = 1 end
        end
        for _, x in ipairs(acts) do
            local s, more = RetellAct(u, x.a, pen, o)
            if s then
                Put(s)
                if more then para[#para + 1] = more end
                told = told + 1
            end
        end
        if told == 0 and (gem or o.must or (u.act == "ask" and u.answer and not u.answer.throwaway and u.score >= 5)) then
            quoted = TryQuote()
            if capped then return 0 end
        end
    end
    if #para == before then return 0 end
    pen.toldAt, pen.toldWho, pen.toldQuote = u.tEnd or u.t, u.who, quoted
    -- what came of it
    if u.landed then
        para[#para + 1] = pen.Line("react.laughed", { who = Laughers(u, pen) })
    elseif u.unanswered and not quoted then
        para[#para + 1] = pen.Line("react.nobody")
    end
    return #para - before, gemTitle
end
