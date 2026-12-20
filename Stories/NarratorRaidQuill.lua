-- Retold - NarratorRaidQuill.lua (1.2, split from NarratorRaidRealize.lua)
-- The raid writer's small tools: the people of a night, a quote, the
-- quill that keeps the book's chapters and paragraphs, the friends, the
-- again-words and how a sentence is put and a chapter closed. Also the
-- numbers and words of the raid writer (RZ). Moved out of
-- NarratorRaidRealize.lua whole; nothing in it changed. Local only.
local _, ns = ...
local Talk = ns.narratorTalk
local Tale = ns.narratorTale
local RT = ns.narratorRaidTalk
local CUT, MINOR, FILL, FOLLOWS = Tale.CUT, Tale.MINOR, Tale.FILL, Tale.FOLLOWS

local RZ = {}
ns.narratorRaidRealize = RZ

RZ.FRIENDS = 4          -- friends named in the opening; more are "others besides"
RZ.MONTAGE_NAMES = 3    -- lords named in one sentence of quiet lords
RZ.LONG = 300           -- seconds: a fight this long is "a long one"
RZ.QUICK = 90           -- a kill under this is "over quickly"
RZ.HEAVY = 0.2          -- this share of the company down is "many fell"
RZ.HEAVY_MIN = 3
RZ.MANY_LORDS = 8       -- a place with this many lords is "a place of many lords"
RZ.HOURS = 3 * 3600     -- a night this long is "hours"
RZ.BRIEF = 3600         -- and one under this "had not taken long"
RZ.COVER_FRIENDS = 2    -- friends named on the cover
RZ.SHARE = 0.8          -- Page 1 is at most this share of its book (a raid's book is its acts and little else)
RZ.CROWD = { band = { "the band", "a small company" }, warband = { "the warband", "a company" }, host = { "the host", "a host" } }
RZ.EMBLEM = { ["act.climb"] = "cave", ["act.deep"] = "battle", ["act.wall"] = "storm", ["act.breakthrough"] = "victory", ["act.dawn"] = "boss" }
RZ.PRI = { ["act.breakthrough"] = 5, ["act.wall"] = 4, ["act.dawn"] = 3, ["act.deep"] = 2, ["act.climb"] = 2 }

local CUT, MINOR, FILL, FOLLOWS = Tale.CUT, Tale.MINOR, Tale.FILL, Tale.FOLLOWS
local GOLD, MUTED = "ffd100", "9e9e9e"

local function C(hex, s) return "|cff" .. hex .. tostring(s) .. "|r" end
local function Num(v, d) v = tonumber(v) return v or d end
local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function First(n) return tostring(n or ""):match("^(%S+)") or tostring(n or "") end
local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end
local function Inside(name) return (tostring(name or ""):gsub("^The ", "the ")) end
local function Lang(t) return t and (t[ns.NarratorLanguage and ns.NarratorLanguage() or "enUS"] or t.enUS) or {} end

-- ---------------------------------------------------------------
-- Who the book may name: the recorder and the inner circle, as the
-- pen's people (so a name is whole once, then the first name, in its
-- class's ink, like in every book)
-- ---------------------------------------------------------------
local function People(raid)
    local P = { list = {}, by = {}, firsts = {} }
    local persons = ns.NarratorLexicon and ns.NarratorLexicon().report.person or {}
    local function Add(name, p)
        if type(name) ~= "string" or name == "" or P.by[name] then return end
        local one = { name = name, class = p and p.class, classFile = p and p.classFile, role = p and p.role, sex = p and p.sex }
        P.by[name] = one
        P.list[#P.list + 1] = one
    end
    local me = type(raid.me) == "string" and raid.me ~= "" and raid.me or nil
    for _, p in ipairs(raid.inner or {}) do
        if me and p.who == me then Add(me, p) end
    end
    if me then Add(me) end
    for _, p in ipairs(raid.inner or {}) do Add(p.who, p) end
    P.you = me or (P.list[1] and P.list[1].name) or "the traveller"
    local count = {}
    for _, p in ipairs(P.list) do
        local f = First(p.name):lower()
        count[f] = (count[f] or 0) + 1
        P.firsts[f] = p.name
    end
    for f, n in pairs(count) do if n > 1 then P.firsts[f] = nil end end
    function P.Full(name)
        name = tostring(name or "")
        if P.by[name] then return name end
        return P.firsts[name:lower()] or name
    end
    function P.Pron(name)
        local p = P.by[P.Full(name)]
        return p and persons[tonumber(p.sex) or 0] or nil
    end
    return P
end

-- A raid leader's kept call, fit to quote (the rule is the one for a
-- friend's line, NarratorRaidTalk.lua); nil when it is not, and the
-- call is then not told at all
local function Quote(q) return RT and type(q) == "table" and RT.Quote(q.text) or nil end

-- ---------------------------------------------------------------
-- The quill: the pen, the facts of the night and the slots every line
-- may use
-- ---------------------------------------------------------------
local function NewQuill(raid, plan, o)
    local P = People(raid)
    local pen = Talk.NewPen({ people = P }, o.seed)
    local W = pen.W
    local crowd = RZ.CROWD[plan.crowd or ""] or RZ.CROWD.warband
    local q = { raid = raid, plan = plan, pen = pen, W = W, P = P, me = P.you }
    -- (1.3) the chronicler's switch, read once by RZ.Book (NarratorRaidBook.lua):
    -- the raid's fall and kill layers. Off, none of them runs.
    q.v2 = o.v2 and true or nil
    q.looked = {}
    q.place = Inside(raid.place or "the place")
    q.acts = o.acts or plan.acts
    -- the place as the place bank knows it (lower case, no leading "the")
    local pkey = "place:" .. Trim(tostring(raid.place or ""):lower():gsub("^the%s+", ""))
    q.placeKey = pkey:sub(7)
    local bossInk = ns.COLORS and ns.COLORS.boss
    -- a lord in a sentence: its name in ink ("the Candle Twins"), or
    -- plain words when the night kept no name for it
    function q.Lord(b, cap)
        local name = b and type(b.name) == "string" and b.name ~= "" and b.name or nil
        if not name then return cap and "A lord of the place" or "a lord of the place" end
        return pen.Ink(bossInk, cap and name or Inside(name))
    end
    function q.Slots(extra)
        local s = { me = pen.Name(q.me), crowd = crowd[1], Crowd = Cap(crowd[1]), acrowd = crowd[2], Acrowd = Cap(crowd[2]),
            place = q.place }
        for k, v in pairs(extra or {}) do s[k] = v end
        return s
    end
    function q.LordSlots(b, extra)
        local s = q.Slots(extra)
        s.lord, s.Lord = q.Lord(b), q.Lord(b, true)
        return s
    end
    -- one line of the raid bank, or nil when the bank has none for
    -- these facts (the sentence is then simply not told)
    -- (392: a wording is told once in a book: the lines of a group that
    -- this book has already used are left out, and a group with none left
    -- is not told again)
    local usedTpl = {}
    -- (1.3, switch on) the verbs of the last friends' falls told (F.RING of
    -- them, F.Verb reads a wording's verb): a fall line whose verb is
    -- among them is passed over while another is free
    local fallVerbs = {}
    local Falls = ns.narratorFalls
    -- (`lines`: the wordings to draw from, when the caller has narrowed
    -- them (ns.BankFree); `fall`: a friend's fall, under the verb ring)
    local function Fresh(name, group, facts, slots, lines, fall)
        lines = lines or ns.BankLines(name, group, facts)
        if not lines then return nil end
        if type(lines) == "string" then lines = { lines } end
        local fresh = {}
        for _, tpl in ipairs(lines) do
            if not usedTpl[tpl] then fresh[#fresh + 1] = tpl end
        end
        if #fresh == 0 then return nil end
        if fall and q.v2 and Falls and Falls.Verb and #fallVerbs > 0 then
            local warm, cool = {}, {}
            for _, v in ipairs(fallVerbs) do warm[v] = true end
            for _, tpl in ipairs(fresh) do
                local v = Falls.Verb(tpl)
                if not (v and warm[v]) then cool[#cool + 1] = tpl end
            end
            if #cool > 0 then fresh = cool end
        end
        local s = pen.Raw("bank." .. name .. "." .. group, slots, fresh)
        local last = pen.ring[#pen.ring]
        if s and last and last.tpl then
            usedTpl[last.tpl] = true
            if fall and q.v2 and Falls and Falls.Verb then
                local v = Falls.Verb(last.tpl)
                if v then
                    fallVerbs[#fallVerbs + 1] = v
                    while #fallVerbs > (Falls.RING or 2) do table.remove(fallVerbs, 1) end
                end
            end
        end
        -- (1.3, switch on) a lord in ink whose name ends in s takes a bare
        -- apostrophe: "Majordomo Executus'" (ns.PossessiveS cannot see
        -- through the ink code)
        -- (and an upper-case one, "SORROWS|r'"; a plain name too, "Elias'
        -- own", through ns.PossessiveS, only in a wording that puts a name
        -- before 's: never in a quote, which stays as typed)
        if s and q.v2 then
            s = s:gsub("([sS])|r's%f[%A]", "%1|r'")
            if last and last.tpl and last.tpl:find("}'s", 1, true) and ns.PossessiveS then s = ns.PossessiveS(s) end
        end
        return s
    end
    function q.Say(group, facts, slots)
        local s = Fresh("raid", group, facts, slots or q.Slots())
        return s and Cap(s) or nil
    end
    -- (1.3, switch on) a friend's fall from the raid bank, under the verb ring
    function q.SayFall(group, facts, slots)
        local s = Fresh("raid", group, facts, slots or q.Slots(), nil, true)
        return s and Cap(s) or nil
    end
    -- (1.3, switch on) a lord's end from the kills bank (Banks/Falls/Bank_Kills.lua);
    -- `lines` narrowed by the caller
    function q.Kill(group, lines, slots)
        local s = Fresh("kills", group, nil, slots, lines)
        return s and Cap(s) or nil
    end
    -- (1.3, switch on) one of a lord's own fall lines (Banks/Falls/Lords_*.lua)
    function q.LordFall(b, lines, who)
        -- ({foe} is the lord's name, as it opens a sentence at a line's head)
        local name, head = q.Lord(b):gsub("%%", "%%%%"), q.Lord(b, true):gsub("%%", "%%%%")
        local filled = {}
        for _, t in ipairs(type(lines) == "table" and lines or {}) do
            if type(t) == "string" and t:find("{foe}", 1, true) and t:find("{who}", 1, true) then
                filled[#filled + 1] = (t:gsub("^{foe}", head):gsub("{foe}", name))
            end
        end
        if #filled == 0 then return nil end
        local s = Fresh("lord", "fall", nil, { who = who }, filled, true)
        return s and Cap(s) or nil
    end
    -- one line of what the place is like: the place's own where the bank
    -- knows it by name, else the line for any great place
    function q.Place(kind, facts, slots)
        facts = facts or {}
        facts[kind], facts[pkey] = true, true
        local s = Fresh("raidplace", "place." .. q.placeKey .. "." .. kind, facts, slots or q.Slots())
        return s and Cap(s) or nil
    end
    function q.Anywhere(group, facts, slots)
        local s = Fresh("raidplace", group, facts, slots or q.Slots())
        return s and Cap(s) or nil
    end
    function q.Names(list, most)
        local names = {}
        for i, n in ipairs(list) do
            if most and i > most then break end
            names[#names + 1] = pen.Name(n)
        end
        return names
    end
    return q
end

-- the friends beside the recorder: pinned first, then who did most
-- (the order of Page 2's portraits), so both pages name the same ones
local function Friends(q)
    local raid, out = q.raid, {}
    local pf = ns.taleRaid and ns.taleRaid.Portraits and ns.taleRaid.Portraits(raid, q.plan)
    local function Add(p) if p and p.who and p.who ~= q.me then out[#out + 1] = p.who end end
    if pf then
        for _, p in ipairs(pf.picks) do Add(p) end
        for _, p in ipairs(pf.more) do Add(p) end
    else
        for _, p in ipairs(raid.inner or {}) do Add(p) end
    end
    return out
end

local function FriendsText(q, friends)
    local names = q.Names(friends, RZ.FRIENDS)
    if #friends > RZ.FRIENDS then return table.concat(names, ", ") .. " and others besides" end
    return q.W.List(names)
end

-- ---------------------------------------------------------------
-- Paragraphs: sentences with the marks Page 1 reads (Tale.CUT before
-- each, MINOR / FILL on what goes first)
-- ---------------------------------------------------------------
local function NewPara(q, rank, weight, t0, t1)
    q.pen.NewPara()
    return { q = q, s = {}, rank = rank or 2, weight = weight or 0, t0 = Num(t0, 0), t1 = Num(t1, Num(t0, 0)) }
end
-- (1.1.0 wrap-up) A lord named again in the same paragraph is called by
-- a plain word instead (RZ.AGAIN, in turn): lords are never "he", "she"
-- or "it", and a name said three or four times running reads like a
-- list. Only while the paragraph holds one lord (two would make the word
-- unclear), and only after the name stood in a sentence Page 1 keeps
-- (the heart of the paragraph, or the sentence just before, which the
-- word then leans on), so Page 1 never tells the word alone.
-- (1.3: "the one before them" and "their opponent" are gone: a sentence
-- of tries or of the inner circle keeps the lord's name, Put's `named`)
RZ.AGAIN = { "that foe", "their enemy", "that thing", "the lord of that ground",
    "the lord", "that lord" }
-- (1.2) the word for a lord named again is rolled from the night's own
-- seed, never the same word twice running in a book, and never the
-- first of the list every time
local function AgainWord(para, key)
    local q = para.q
    local n = #RZ.AGAIN
    local at = (ns.BankHash((q and q.plan and q.plan.seed or 0) .. ":" .. tostring(key) .. ":" .. tostring(para.again)) % n) + 1
    if q then
        q.againLast = q.againLast or {}
        local warm = {}
        for _, w in ipairs(q.againLast) do warm[w] = true end
        for step = 0, n - 1 do
            local cand = ((at - 1 + step) % n) + 1
            if not warm[cand] then at = cand break end
        end
        q.againLast[#q.againLast + 1] = at
        if #q.againLast > 3 then table.remove(q.againLast, 1) end
    end
    return RZ.AGAIN[at]
end
local function Again(para, sentence, mark, named)
    local hex = ns.COLORS and ns.COLORS.boss
    if not hex then return sentence, mark end
    local pat = "|cff" .. hex .. "(.-)|r"
    local names = {}
    for name in sentence:gmatch(pat) do names[#names + 1] = name end
    para.lords = para.lords or {}
    para.core = para.core or {}
    for _, name in ipairs(names) do
        local key = name:lower()
        if not para.lords[key] then para.lords[key] = true para.nLords = (para.nLords or 0) + 1 end
    end
    local key = #names == 1 and names[1]:lower() or nil
    local last = para.lastLord
    para.lastLord = key
    -- (1.4) the name stands on its first two mentions in a paragraph; the
    -- plain word comes from the third on
    if key then
        para.mentions = para.mentions or {}
        para.mentions[key] = (para.mentions[key] or 0) + 1
    end
    local held = key and para.nLords == 1 and (para.core[key] or last == key)
        and para.mentions[key] >= 3
    if not held or named then
        if key and (not mark or mark == FOLLOWS) then para.core[key] = true end
        return sentence, mark
    end
    para.again = (para.again or 0) + 1
    local word = AgainWord(para, key)
    if sentence:find("|cff" .. hex, 1, true) == 1 then word = Cap(word) end
    local plain = names[1]:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    sentence = sentence:gsub("|cff" .. hex .. plain .. "|r", (word:gsub("%%", "%%%%")), 1)
    -- (a word that leans on the sentence just before goes with it)
    if not para.core[key] and not mark then mark = FOLLOWS end
    return sentence, mark
end
-- (12 Dec) keep: Tale.KEEP or Tale.KEEPFALL, what Page 1 must hold
-- (1.3) named: the lord's name stays as it is (tries and the inner circle)
local function Put(para, sentence, mark, keep, named)
    if sentence and sentence ~= "" then
        sentence, mark = Again(para, sentence, mark, named)
        para.s[#para.s + 1] = CUT .. (mark or "") .. sentence .. (keep or "")
    end
end
local function Close(chapter, para)
    if para and #para.s > 0 then
        para.text = table.concat(para.s, " ")
        chapter.paras[#chapter.paras + 1] = para
    end
end

-- shared with NarratorRaidRealize.lua and NarratorRaidBook.lua
ns.narratorRaidQuill = { C = C, Cap = Cap, Close = Close, First = First, Friends = Friends, FriendsText = FriendsText, GOLD = GOLD, Inside = Inside, Lang = Lang, MUTED = MUTED, NewPara = NewPara, NewQuill = NewQuill, Num = Num, Put = Put, Quote = Quote, Trim = Trim }
