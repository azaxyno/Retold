-- Retold - NarratorSpeech.lua (0.8.3)
-- The built-in writer understands one thing said: what kind of line it
-- is (owning up, a need, a request, a plan, giving up ...), how to retell
-- it in the narrator's own words ("I forgot my keys" -> "she had
-- forgotten her keys"), in which tongue it was said, and whether it may
-- be quoted and how (as typed, since 1.1.0 never filtered; never a throwaway
-- line). All by rule from NarratorLexicon.lua: where no rule fits, the
-- line is quoted clean or left out. It never guesses.
-- Pure text work: no saved data, no game calls. NarratorMoments.lua
-- calls it for every line of a run.
local _, ns = ...

local S = {}
ns.narratorSpeech = S

local function Lex() return ns.NarratorLexicon() end
local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function Count(s, pattern) return select(2, s:gsub(pattern, "")) end

-- Are two words the same but for `max` slips of the hand?
function S.Near(a, b, max)
    local la, lb = #a, #b
    if math.abs(la - lb) > max then return false end
    if a == b then return true end
    if max == 1 then
        -- one slip (a letter changed, dropped or added): a straight walk, the same answer as the table below
        local i = 1
        while i <= la and i <= lb and a:byte(i) == b:byte(i) do i = i + 1 end
        if la == lb then return a:sub(i + 1) == b:sub(i + 1) end
        if la > lb then return a:sub(i + 1) == b:sub(i) end
        return a:sub(i) == b:sub(i + 1)
    end
    local prev = {}
    for j = 0, lb do prev[j] = j end
    for i = 1, la do
        local cur, best = { [0] = i }, i
        for j = 1, lb do
            local v = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a:byte(i) == b:byte(j) and 0 or 1))
            cur[j] = v
            if v < best then best = v end
        end
        if best > max then return false end
        prev = cur
    end
    return prev[lb] <= max
end

-- The line without links and colours: "|cnIQ2:[Mantle]these" -> "[Mantle] these"
function S.Clean(msg)
    msg = tostring(msg or ""):gsub("|cn%w+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", "")
    -- a quest link "[[27] Amongst the Ruins (6921)]" is its name
    msg = msg:gsub("%[%[%d+%+?%]%s*(.-)%s*%(%d+%)%]", "[%1]")
    msg = msg:gsub("%](%w)", "] %1"):gsub('"', "'")
    return Trim(msg:gsub("%s+", " "))
end

local function NoSmileys(text)
    text = " " .. text .. " "
    -- (every smiley holds one of these marks or an "xd": a line with none is left as it is, without trying each)
    if text:find("[:;%^_<=/\\]") or text:find("[xX][dD]") then
        for _, p in ipairs(Lex().smiley) do text = text:gsub("(%s)" .. p, "%1") end
    end
    return Trim(text:gsub("%s+", " "))
end
S.NoSmileys = NoSmileys

local function Words(low)
    local t = {}
    for w in low:gmatch("[%w'/]+") do t[#t + 1] = w end
    return t
end

local function IsLaughWord(w)
    return Lex().laugh[w] or ((w:match("^[ha]+$") or w:match("^[he]+$") or w:match("^[ja]+$")) and #w >= 4) or false
end

-- What a short line means, when every word of it is a throwaway word:
-- "k thanks" -> "thanks", true. A line with real words in it -> nil, false.
local RANK = { "thanks", "sorry", "coming", "deny", "agree", "ready", "greet", "bye", "back", "pause", "praise", "unsure" }
function S.Kind(text)
    local L = Lex()
    local low = NoSmileys(tostring(text or ""):lower())
    -- a correction ("lorgus jett*") and a lone mark say nothing new
    if low:match("%*$") then return "noise", true end
    local words = Words((low:gsub("[%.!,%?%*]+", " ")))
    if #words == 0 then return "noise", true end
    if #words > 4 then return nil, false end
    local best, bestRank, laughs = nil, 99, 0
    for _, w in ipairs(words) do
        local hit
        if IsLaughWord(w) then
            laughs = laughs + 1
            hit = true
        else
            for rank, k in ipairs(RANK) do
                if L.kinds[k][w] then
                    hit = true
                    if rank < bestRank then best, bestRank = k, rank end
                    break
                end
            end
            hit = hit or L.kinds.noise[w]
        end
        if not hit then return nil, false end
    end
    if best then return best, true end
    return laughs > 0 and "laugh" or "noise", true
end

-- Does the line laugh somewhere ("... lol")?
function S.HasLaugh(text)
    local low = " " .. tostring(text or ""):lower() .. " "
    for _, p in ipairs(Lex().laughInside) do if low:find(p) then return true end end
    return low:find(":'?%-?[dD%)]") ~= nil
end

-- =========================================================
-- A quote: the speaker's own words, exactly as typed (1.1.0, the
-- zero-censorship rule). Only the game's own codes go (colours, links,
-- textures: S.Clean) and spaces are evened out. No word is ever dropped,
-- softened, respelled or recased: slang, typos, shouting and swearing
-- are the speaker's voice. Returns the text and { words, short,
-- shouted }, or nil when the line is a throwaway ("ok", "lol") or a bare
-- link. `cap` is kept for callers and no longer used.
-- =========================================================
function S.Tidy(text, cap)
    text = S.Clean(text)
    local _, throwaway = S.Kind(text)
    -- a throwaway line and a bare link are no quote
    if throwaway or not text:gsub("%b[]", ""):find("%a%a") then return nil end
    local letters, caps = Count(text, "%a"), Count(text, "%u")
    local shouted = letters >= 6 and caps / letters > 0.8
    local words = Count(text, "[%w']+")
    return text, { words = words, short = words <= 3 and not text:find("[%.!%?,].") and true or false, shouted = shouted }
end

-- =========================================================
-- A slip of the hand the speaker put right themselves: a follow-up line
-- that is one word with a star ("shortcut*" or "*shortcut"). S.Mend(line,
-- fix) gives the earlier line with the word the star stands for put in
-- place of its nearest word, or nil when no word of the line is near
-- enough. This is the only change a quote ever gets.
-- =========================================================
function S.StarFix(text)
    local t = Trim(S.Clean(text))
    local w = t:match("^%*%s*([%a'][%a'%-]*)$") or t:match("^([%a'][%a'%-]*)%s*%*$")
    return w
end

function S.Mend(line, fix)
    if type(line) ~= "string" or type(fix) ~= "string" or #fix < 3 then return nil end
    local low = fix:lower()
    local bestS, bestE, bestD
    local pos = 1
    while true do
        local s, e = line:find("[%a'][%a'%-]*", pos)
        if not s then break end
        local w = line:sub(s, e):lower()
        if w == low then return nil end
        for d = 1, (#low >= 6 and 2 or 1) do
            if S.Near(w, low, d) then
                if not bestD or d < bestD then bestS, bestE, bestD = s, e, d end
                break
            end
        end
        pos = e + 1
    end
    if not bestS then return nil end
    return line:sub(1, bestS - 1) .. fix .. line:sub(bestE + 1)
end

-- =========================================================
-- Tongues. S.Tongue(text, hint) -> { lang, world, said = { meaning, ... },
-- keys = { phrase key, ... }, words, all } or nil. A phrase counts when it
-- is spelled as the dictionary has it; a near miss ("komenasai") and a
-- phrase that is also an English word count only beside a sure phrase of
-- the same tongue, or when `hint` (the tongue the talk is in) names it.
-- =========================================================
local tongueIndex
local function TongueIndex()
    local L = Lex()
    if tongueIndex and tongueIndex.of == L then return tongueIndex end
    -- (near: what a run of letters turned out to be, asked once; a long night says the same words often)
    local idx = { of = L, exact = {}, list = {}, near = {}, nearN = 0 }
    for _, tongue in ipairs(L.tongues) do
        for _, p in ipairs(tongue.phrases) do
            local key = p[1]:lower():gsub("[^%a]", "")
            local e = { key = key, lang = tongue.name, world = tongue.world, meaning = p[2], weak = p.weak, n = Count(p[1], "%S+") }
            idx.exact[key] = idx.exact[key] or {}
            table.insert(idx.exact[key], e)
            table.insert(idx.list, e)
        end
    end
    tongueIndex = idx
    return idx
end

function S.Tongue(text, hint)
    local idx = TongueIndex()
    local words = {}
    for w in NoSmileys(S.Clean(text)):lower():gmatch("[%a'%-]+") do words[#words + 1] = (w:gsub("[^%a]", "")) end
    if #words == 0 or #words > 12 then return nil end
    -- the sure phrases first: they say which tongue this is
    local function Exact(i, n, lang)
        local key = table.concat(words, "", i, i + n - 1)
        for _, e in ipairs(idx.exact[key] or {}) do
            if (not lang and not e.weak) or (lang and e.lang == lang) then return e end
        end
    end
    local sure = {}
    for i = 1, #words do
        for n = math.min(4, #words - i + 1), 1, -1 do
            local e = Exact(i, n)
            if e then sure[e.lang] = (sure[e.lang] or 0) + n break end
        end
    end
    local lang, most = hint, 0
    for name, n in pairs(sure) do
        if n > most or (n == most and lang and name < lang) then lang, most = name, n end
    end
    if not lang then return nil end
    -- then every phrase of that tongue, a near miss too
    local out = { lang = lang, said = {}, keys = {}, words = 0 }
    local i = 1
    while i <= #words do
        local hit, used
        for n = math.min(4, #words - i + 1), 1, -1 do
            hit = Exact(i, n, lang)
            if not hit then
                local key = table.concat(words, "", i, i + n - 1)
                if #key >= 6 then
                    local memo = lang .. "|" .. key
                    local known = idx.near[memo]
                    if known == nil then
                        local slack = #key >= 10 and 2 or 1
                        known = false
                        for _, e in ipairs(idx.list) do
                            if e.lang == lang and not e.weak and #e.key >= 6 and S.Near(key, e.key, slack) then known = e break end
                        end
                        if idx.nearN >= 4000 then idx.near, idx.nearN = {}, 0 end
                        idx.near[memo], idx.nearN = known, idx.nearN + 1
                    end
                    hit = known or nil
                end
            end
            if hit then used = n break end
        end
        if hit then
            out.world = hit.world
            if out.said[#out.said] ~= hit.meaning then table.insert(out.said, hit.meaning) end
            table.insert(out.keys, hit.key)
            out.words = out.words + used
            i = i + used
        else
            i = i + 1
        end
    end
    if #out.said == 0 then return nil end
    -- a hint alone is not enough for one weak word in an English line
    if most == 0 and out.words * 2 < #words then return nil end
    out.all = out.words == #words
    out.rest = #words - out.words
    return out
end

-- =========================================================
-- Reported speech. S.Report(clause, P, opts) retells a clause said in
-- the first person as the narrator would: "i still need to do my quest"
-- -> "she still needed to do her quest". P is the speaker's words
-- ({ sub, obj, pos, posp, refl }); opts.you is the same for the one
-- spoken to ("you" is not retold without it), opts.cap gives a known
-- name its capital, opts.lead puts a subject before a clause that opens
-- on its verb, opts.short lets a single word through. Returns the
-- retelling and whether it holds a verb, or nil when the clause is not
-- safe to retell.
-- =========================================================
local function Fill(word, P, P2)
    return (word:gsub("{(%a+)(2?)}", function(k, two)
        local from = two == "2" and P2 or P
        return from and from[k] or "?"
    end))
end

function S.Report(clause, P, opts)
    opts = opts or {}
    if type(P) ~= "table" then return nil end
    local L = Lex()
    local G = L.report
    local text = NoSmileys(S.Clean(clause))
    if text == "" or text:find("%?") then return nil end
    text = text:gsub("[%.!,;:%s]+$", ""):gsub("%.%.+", ","):gsub("%s*[%.!]+%s+", ", ")
    -- a word of thanks, doubt or laughter the line ends on is no part of it
    for _ = 1, 2 do
        local rest, last = text:match("^(.+)[,%s]+([%a']+)$")
        local pair, two = text:match("^(.+)[,%s]+([iI] %a+)$")
        if two and G.tail[two:lower()] then text = pair
        elseif last and G.tail[last:lower()] then text = rest
        else break end
    end
    text = text:gsub("[,;:%s]+$", "")
    -- the words, each with the mark that follows it
    local raw = {}
    for word, mark in text:gmatch("([^%s,;:]+)([,;:]*)") do raw[#raw + 1] = { word, mark } end
    if #raw == 0 or #raw > 26 then return nil end
    if opts.lead then
        local at = 1
        for w in opts.lead:gmatch("%S+") do table.insert(raw, at, { w, "" }) at = at + 1 end
    end
    -- shorthand written out ("idr" -> "I don't remember")
    local toks = {}
    for at, r in ipairs(raw) do
        local low = r[1]:lower()
        local long = L.chatspeak[low]
        if long then
            local first = true
            for w in long:gmatch("%S+") do
                -- a new clause begun in the middle of the line
                if first and w == "I" and at > 1 and toks[#toks] and toks[#toks].mark == "" and long:find(" ", 1, true) then
                    toks[#toks].mark = ","
                    toks[#toks + 1] = { low = "and", word = "and", mark = "" }
                end
                toks[#toks + 1] = { low = w:lower(), word = w, mark = "" }
                first = false
            end
            toks[#toks].mark = r[2]
        else
            toks[#toks + 1] = { low = low, word = r[1], mark = r[2] }
        end
    end
    local out = {}
    -- expect: a verb may follow its subject here; plain: the next verb
    -- keeps its plain form ("could go"); one: "you" told of one person
    local expect, firstPerson, perfect, plain, one, verbs, plural = false, false, false, false, false, 0, false
    local function Named(t, i)
        return (opts.cap and opts.cap(t.low)) or (t.word:match("^%u%l") and i > 1 and t.word) or (t.word:match("%u%u") and t.word) or t.low
    end
    for i, t in ipairs(toks) do
        local low, word = t.low, nil
        if G.never[low] or IsLaughWord(low) then return nil end
        if G.first[low] then
            word = Fill(G.first[low], P)
            expect = (low == "i" or low == "we")
            firstPerson, one, plain, plural = expect, false, false, expect
        elseif G.second[low] then
            if not opts.you then return nil end
            if low == "you" then
                local nextLow = toks[i + 1] and toks[i + 1].low
                local does = nextLow and not plain and (G.youDoes[nextLow] or G.back[nextLow] or G.adverb[nextLow])
                word = does and opts.you.sub or opts.you.obj
                expect = does and true or false
                one = expect and opts.you.sub ~= "they"
            else
                word = Fill(G.second[low], P, opts.you)
                expect, one = false, false
            end
            firstPerson, plain = false, false
        elseif plain then
            -- "could go", "did not know", "to do": this word stays as it is
            word = Named(t, i)
            if G.back[low] then verbs = verbs + 1 end
            plain = (G.adverb[low] or low == "not" or low == "to" or G.modal[low]) and true or false
            expect = false
        elseif G.subject[low] then
            word = low
            expect, firstPerson, one, plural = true, false, false, low == "they"
        elseif one and expect and G.one[low] then
            word = G.one[low]
            expect, verbs = false, verbs + 1
        elseif G.back[low] and (expect or G.aux[low]) then
            local back = G.back[low]
            -- "I thought" -> "she had thought", once; after that the plain past
            if back:find("^had ") and back ~= "had to" and low ~= "have" and low ~= "has" then
                if firstPerson and expect and not perfect then perfect = true else back = low end
            end
            word = back
            verbs = verbs + 1
            plain = G.modal[low] and true or false
            expect = false
        elseif expect and firstPerson and not perfect and low:match("%a%a%aed$") then
            -- "I managed" -> "she had managed" ("I just managed" -> "she
            -- had just managed")
            perfect = true
            word = low
            local at = #out + 1
            while at > 1 and G.adverb[(out[at - 1]:gsub("%p+$", ""))] do at = at - 1 end
            table.insert(out, at, "had")
            verbs = verbs + 1
            expect = false
        elseif expect and G.adverb[low] then
            word = low
        elseif expect and plural and not G.notVerb[low] and low:match("^%a%a%a+$") and not low:match("ing$") and not low:match("ed$")
            and not low:match("ly$") and not (opts.cap and opts.cap(low)) then
            -- "we wipe" -> "they wiped": a verb the tables do not hold
            word = low:match("e$") and (low .. "d") or (low:match("[^aeiou]y$") and (low:sub(1, -2) .. "ied"))
                or (low:match("^[^aeiou]*[aeiou][bdgmnpt]$") and (low .. low:sub(-1) .. "ed")) or (low .. "ed")
            verbs = verbs + 1
            expect = false
        else
            if expect and low:match("^%a%a") then verbs = verbs + 1 end
            expect = false
            plain = (low == "to" or G.modal[low]) and true or false
            word = Named(t, i)
        end
        out[#out + 1] = word .. t.mark
    end
    local told = table.concat(out, " "):gsub("[,;:]+$", "")
    if #out < 2 and not opts.short then return nil end
    return told, verbs > 0
end

-- =========================================================
-- Understanding. S.Understand(parts, ctx) -> a list of acts, one for
-- each thing the utterance says: { act = "ownup", clause = "had
-- forgotten ...", text = the words it was read from }. ctx:
--   speaker      who says it (full name)
--   P(name)      a person's words (she, her ...) or nil when unknown
--   Person(word) the party member a word names ("shamen", "alora") or nil
--   Cap(word)    a known name with its capital, or nil
--   other        who spoke just before (the one a "you" most likely means)
--   hint         the tongue the talk is in, if any
-- Acts: laugh noise agree deny ready thanks greet bye back pause praise
-- sorry unsure coming | tongue giveup curse ownup cause forgot request offer
-- askhave askmind askway way mana tell plan need think say ask.
-- A clause is the retelling; an act without one is quoted or left out.
-- =========================================================
local JOIN_NEXT = { when = true, ["if"] = true, after = true, before = true, once = true, since = true, ["while"] = true }
local JOIN_PREV = { ["and"] = true, but = true, ["for"] = true, with = true, so = true, ["then"] = true, ["or"] = true, to = true,
    at = true, ["in"] = true, on = true, from = true }
local JOIN_ALWAYS = { because = true, cause = true, cuz = true, bc = true }
-- small words a line may open on
local SOFT = { ["and"] = true, but = true, so = true, well = true, also = true, ["then"] = true, ["or"] = true, btw = true,
    yeah = true, yea = true, yeh = true, ye = true, yes = true, yep = true, yup = true, ok = true, okay = true, oh = true, ah = true, eh = true,
    hm = true, hmm = true, lol = true, haha = true, dude = true, man = true, guys = true, hey = true, uh = true, ow = true, wow = true }
local NO_ORDER = { think = true, know = true, believe = true, see = true, have = true, need = true, want = true, care = true,
    mind = true, remember = true, understand = true, like = true, get = true }

local function Any(low, patterns)
    for _, p in ipairs(patterns) do if low:find(p) then return true end end
    return false
end

-- The one a line is said to, when it opens (or closes) on a name or a
-- class: "Brenna do you have ...", "hunter kill that one", "... tavish"
local function Addressee(low, ctx)
    local first, rest = low:match("^([%a']+)[,:]?%s+(.+)$")
    if first then
        local who = ctx.Person and ctx.Person(first)
        if who and who ~= ctx.speaker then return who, rest end
    end
    local body, last = low:match("^(.-)[,%s]+([%a']+)%s*%??$")
    if last and body ~= "" then
        local who = ctx.Person and ctx.Person(last)
        if who and who ~= ctx.speaker then return who, body end
    end
    return nil, low
end

-- Game words the narrator never says in its own voice (their plurals
-- too). The speaker's own words in quotes may hold them. The narrative
-- linter (Dev/writer/narrative_lint.lua) reads the same list.
S.GAME_WORDS = { "level", "xp", "aggro", "dps", "mob", "loot", "quest", "raid", "npc", "boss", "oom", "afk", "pull", "wipe", "wiped", "wiping" }
-- (the three of them the narrator has a word of its own for)
S.GAME_SAID = { mob = "foe", mobs = "foes", quest = "errand", quests = "errands", boss = "great foe", bosses = "great foes" }
-- 1.1.0: the narrator's word for a game word keeps its grammar: "a quest"
-- is "an errand", "these quest" "these errands"
function S.FixGameWords(text)
    text = tostring(text or "")
    text = text:gsub("%f[%a]([Aa]) (errands?%f[%A])", "%1n %2")
    text = text:gsub("%f[%a]([Tt]hese) errand%f[%A]", "%1 errands"):gsub("%f[%a]([Tt]hose) errand%f[%A]", "%1 errands")
    text = text:gsub("%f[%a]([Tt]his) errands%f[%A]", "%1 errand"):gsub("%f[%a]([Aa]n) errands%f[%A]", "%1 errand")
    return text
end
function S.GameWord(text)
    local low = " " .. tostring(text or ""):lower():gsub("[^%a']", "  ") .. " "
    for _, w in ipairs(S.GAME_WORDS) do
        if low:find("[^%a']" .. w .. "e?s?[^%a']") then return w end
    end
    return nil
end

local function One(segment, ctx)
    local L = Lex()
    local G = L.report
    local text = NoSmileys(S.Clean(segment))
    local act = { text = text }
    local P = ctx.P and ctx.P(ctx.speaker)
    -- (phase 6: a retold clause is the narrator's own sentence, so a
    -- game word in it is not retold: the line is quoted or left out)
    local function Rep(clause, opts)
        opts = opts or {}
        opts.cap = ctx.Cap
        local told, verb = S.Report(clause, P, opts)
        if told and S.GameWord(told) then
            told = S.FixGameWords(told:gsub("%f[%a][%a']+%f[^%a']", function(w) return S.GAME_SAID[w:lower()] end))
            if S.GameWord(told) then return nil end
        end
        return told, verb
    end
    local kind, throwaway = S.Kind(text)
    local low = text:lower()
    -- a thank-you "for the run" is more than a throwaway line
    if low:match("^than[kx]") or low:match("^thx") or low:match("^ty%f[%A]") or low:match("^tnx") or low:match("^well than[kx]") then
        local what = (" " .. low):match("%sfor%s+(.-)[%.!]*$")
        act.act = "thanks"
        act.what = what and Rep(what, { you = G.group, short = true }) or nil
        return act
    end
    if throwaway then act.act = kind return act end
    if Any(low, L.giveUp) then
        act.act = "giveup"
        return act
    end
    -- a small word the line opens on ("yeah i know" -> "i know")
    for _ = 1, 2 do
        local first, comma, rest = text:match("^([%a']+)([,%.!]*)%s+(.+)$")
        local f = first and first:lower()
        if f and SOFT[f] then
            text = rest
        elseif f and (f == "nah" or f == "no" or f == "nope") and comma ~= "" then
            text, act.denies = rest, true
        else
            break
        end
    end
    low = text:lower()
    local words = Words(low)
    local question = low:find("%?") ~= nil
    -- thanks, with a few words around it ("great run, thanks all!")
    if (low:find("%f[%a]than[kx]s?%f[%A]") or low:find("%f[%a]thx%f[%A]") or low:find("%f[%a]ty%f[%A]") or low:find("%f[%a]cheers%f[%A]"))
        and #words <= 6 and not question then
        act.act = "thanks"
        return act
    end
    -- owning up
    local sorry = low:match("^my bad%s*(.*)$") or low:match("^mb%s+(.*)$") or low:match("^my fault%s*(.*)$") or low:match("^my mistake%s*(.*)$")
        or low:match("^s[o]?r+y%s+(.*)$") or low:match("^soz%s+(.*)$") or low:match("^oops%s+(.*)$")
        or low:match("^(.+)%s+s[o]?r+y$") or low:match("^(.+),?%s+my bad$")
    if not sorry and (low:find("my bad", 1, true) or low:find("my fault", 1, true)) then sorry = "" end
    if sorry then
        act.act = "ownup"
        sorry = sorry:gsub("^[,%s]+", ""):gsub("^then%s*", ""):gsub("^guys,?%s*", ""):gsub("[,%s]+then$", "")
        local forgot = sorry:match("^i forgot%s+(.+)$") or sorry:match("^forgot%s+(.+)$")
        local thing = sorry:match("^pro?b?a?b?l?y?,? ?my (%a+)") or sorry:match("^maybe my (%a+)") or sorry:match("^i think my (%a+)")
            or sorry:match("^it was my (%a+)") or sorry:match("^that was my (%a+)") or sorry:match("^was my (%a+)")
        local toFor = sorry:match("^to (.+)$") or sorry:match("^for (.+)$")
        if forgot then
            local told = Rep(forgot, { short = true })
            act.clause, act.forgot = told and ("had forgotten " .. told) or nil, true
        elseif thing then
            act.thing = thing
        elseif toFor and P then
            local told = Rep(toFor, { you = G.group, short = true })
            act.sorryFor = told and ((sorry:match("^to ") and "to " or "for ") .. told) or nil
        elseif sorry ~= "" then
            local w1 = sorry:match("^([%a']+)")
            local bare = w1 and (G.bareI[w1] or w1:match("^wasn'?t$") or w1:match("^didn'?t$") or w1:match("^couldn'?t$") or w1 == "was"
                or w1 == "just" or w1:match("%a%a%aed$"))
            local told, verb = Rep(sorry, { lead = bare and "i" or nil })
            if told and verb and (told:find("^" .. (P and P.sub or "?") .. " ") or told:find("^they ")) then act.clause = told end
        end
        return act
    end
    -- 1.1.0: what brought the trouble, as someone who saw it says it
    -- ("huge pulled by pet", "the pet pulled", "a runner pulled more").
    -- Only the things L.cause knows; anything else stays an ordinary line.
    if not question then
        local by
        local after = low:match("%f[%a]pull?ed by%s+(.+)$")
        if after then
            local n = 0
            for w in after:gmatch("%a+") do
                n = n + 1
                if n > 3 then break end
                if L.cause[w] then by = w break end
            end
        end
        if not by then
            local w = low:match("%f[%a](%a+) pull?ed%f[%A]")
            if w and L.cause[w] then by = w end
        end
        if by then
            act.act, act.cause, act.pet = "cause", L.cause[by], L.causePet[by] or nil
            return act
        end
    end
    local forgot = low:match("^i forgot%s+(.+)$") or low:match("^forgot%s+(.+)$") or low:match("^i totally forgot%s+(.+)$")
    if forgot or low == "i forgot" or low == "forgot" then
        act.act, act.forgot = "forgot", true
        local told = forgot and Rep(forgot, { short = true })
        act.clause = told and ("had forgotten " .. told) or nil
        return act
    end
    -- asking to be raised
    if Any(low, L.resurrect) and (low:find("%f[%a]me%f[%A]") or low:find("pl[sz]") or low:find("please") or low:find("^can ") or #words <= 3)
        and not low:find("^i ") then
        act.act, act.what = "request", "res"
        return act
    end
    -- a moment, the way, the mana
    if Any(low, L.pauseSaid) and #words <= 6 and not question then act.act = "pause" return act end
    if Any(low, L.way) then act.act = "askway" return act end
    if Any(low, L.wayGiven) or (#words <= 3 and L.direction[words[1] == "just" and words[2] or words[1]]) then
        act.act = "way"
        return act
    end
    if Any(low, L.agreeSaid) then act.act = "agree" return act end
    if Any(low, L.mana) and #words <= 9 then
        act.act = "mana"
        act.out = (low:find("%f[%a]oom%f[%A]") or low:find("out of") or low:find("no mana")) and true or nil
        return act
    end
    local to, body = Addressee(low, ctx)
    local toP = (to or ctx.other) and ctx.P and ctx.P(to or ctx.other) or nil
    -- "do you have X?", "does anyone have X?", "X anyone?"
    local thing = body:match("^do you have%s+(.-)%s*%?*$") or body:match("^have you got%s+(.-)%s*%?*$") or body:match("^you have%s+(.-)%s*%?+$")
        or body:match("^you got%s+(.-)%s*%?+$")
    local anyone = low:match("^does%s+%a+ ?%a+ have%s+(.-)%s*%?*$") or low:match("^any ?one have%s+(.-)%s*%?*$") or low:match("^any ?one got%s+(.-)%s*%?*$")
    local offer = low:match("^(.-)%s+any ?one%s*%?+$")
    if (thing and (to or ctx.other)) or anyone or offer then
        act.act = offer and "offer" or "askhave"
        act.to = thing and (to or ctx.other) or nil
        act.thing = (thing or anyone or offer):gsub("%s+i can get$", ""):gsub("^some%s+", ""):gsub("^an?%s+", ""):gsub("^any%s+", "")
        if ctx.Cap then act.thing = act.thing:gsub("[%a']+", function(w) return ctx.Cap(w) end) end
        if act.thing == "" or Count(act.thing, "%S+") > 5 then act.act, act.thing = "ask", nil end
        return act
    end
    local mind = low:match("^does any ?one mind%s*(.-)%s*%?*$") or low:match("^any ?one mind%s*(.-)%s*%?*$") or low:match("^mind if%s+(.-)%s*%?*$")
    if mind then
        act.act = "askmind"
        mind = mind:gsub("^if%s+", "")
        local told, verb = Rep(mind)
        act.clause = (told and verb) and told or nil
        return act
    end
    -- asking someone to do something
    local ask = low:match("^can%s+some ?one%s+(.-)%s*%?*$") or low:match("^can%s+any ?one%s+(.-)%s*%?*$") or low:match("^can%s+y?o?u%s+guys%s+(.-)%s*%?*$")
        or low:match("^can%s+y?o?u%s+all%s+(.-)%s*%?*$") or body:match("^can%s+y?o?u%s+(.-)%s*%?*$") or body:match("^could%s+y?o?u%s+(.-)%s*%?*$")
        or body:match("^please%s+(.-)%s*%?*$") or body:match("^pl[sz]%s+(.-)%s*%?*$")
    local polite = body:match("^(.-)%s+pl[sz]$") or body:match("^(.-)%s+please$")
    if ask and ask ~= "" then
        local told = Rep(ask:gsub("%s+pl[sz]$", ""):gsub("%s+please$", ""), { you = G.group, short = true })
        if told then
            act.act, act.clause, act.to = "request", told, to
            return act
        end
    end
    -- telling someone what to do
    local must = body:match("^you%s+need%s+to%s+(.+)$") or body:match("^you%s+have%s+to%s+(.+)$") or body:match("^you%s+should%s+(.+)$")
        or body:match("^you%s+must%s+(.+)$") or body:match("^you%s+gotta%s+(.+)$") or body:match("^u%s+need%s+to%s+(.+)$")
    local may = body:match("^you%s+can%s+(.+)$") or body:match("^u%s+can%s+(.+)$")
    local nots = low:match("^don'?t%s+(.+)$") or low:match("^do not%s+(.+)$")
    local lets = low:match("^lets%s+(.+)$") or low:match("^let's%s+(.+)$")
    if must and not question then
        local told = Rep(must, { you = toP or G.group, short = true })
        if told then act.act, act.clause, act.to = "tell", told, to or ctx.other return act end
    elseif may and not question and (to or ctx.other) and toP then
        local told = Rep("you could " .. may, { you = toP })
        if told then act.act, act.clause, act.to, act.may = "tell", told, to or ctx.other, true return act end
    elseif nots and not question and L.imperative[(nots:match("^(%a+)") or "")] and not NO_ORDER[(nots:match("^(%a+)") or "")] then
        local told = Rep(nots:gsub("%s+pl[sz]$", ""), { you = G.group, short = true })
        if told then act.act, act.clause, act.negative, act.to = "tell", told, true, to return act end
    elseif lets and not question then
        local told = Rep(lets:gsub("%s+pl[sz]$", ""), { you = G.group, short = true })
        if told then act.act, act.clause, act.together = "tell", told, true return act end
    elseif not question then
        local order = (polite or body):gsub("^just%s+", "")
        local orderWords = Words(order)
        local verb = orderWords[1]
        if verb and L.imperative[verb] and #orderWords <= 12 and (#orderWords >= 2 or to or polite) and (verb ~= "let" or orderWords[2] == "me")
            and not (verb == "need" or verb == "go" and orderWords[2] == "for") then
            local told = Rep(order, { you = toP or G.group, short = true })
            if told then act.act, act.clause, act.to, act.polite = "tell", told, to, polite and true or nil return act end
        end
    end
    if question then
        act.act, act.to = "ask", to
        return act
    end
    -- what the speaker means to do, needs or thinks
    if low:match("^i can%s") or low:match("^i will%s") or low:match("^i'?ll%s") or low:match("^i could%s") or low:match("^i might%s")
        or low:match("^i'?m going to%s") or low:match("^i'?m gonna%s") or low:match("^gonna%s") or low:match("^going to%s") then
        local told, verb = Rep(text, { lead = (low:match("^gonna") or low:match("^going")) and "i am" or nil, you = toP })
        if told and verb then act.act, act.clause = "plan", told return act end
    end
    if low:match("^i%s+[%a ]-ne+d%s") or low:match("^we%s+[%a ]-ne+d%s") or low:match("^ne+d%s") then
        local told, verb = Rep((text:gsub("[nN]e+d", "need", 1)), { lead = low:match("^ne+d") and "i" or nil, you = G.group })
        if told and verb then act.act, act.clause = "need", told return act end
    end
    local thought = low:match("^i think%s+(.+)$") or low:match("^i guess%s+(.+)$") or low:match("^i believe%s+(.+)$") or low:match("^think%s+(.+)$")
        or low:match("^maybe%s+(.+)$") or low:match("^probably%s+(.+)$") or low:match("^perhaps%s+(.+)$") or low:match("^i suppose%s+(.+)$")
    if thought and Count(thought, "%S+") >= 3 then
        local told, verb = Rep(thought, { you = toP })
        if told and verb then
            act.act, act.clause = "think", told
            act.unsure = (low:match("^maybe") or low:match("^perhaps") or low:match("^probably")) and true or nil
            return act
        end
    end
    if low:match("^i thought%s") then
        local told, verb = Rep(text, { you = toP })
        if told and verb then act.act, act.clause = "think", told return act end
    end
    -- any other line in the first person, and a line that opens on its verb
    local w1 = words[1]
    local long = w1 and L.chatspeak[w1]
    local lead = w1 and ((G.bareI[w1] and "i") or (G.bareIt[w1] and "it")) or nil
    if w1 == "i" or w1 == "we" or w1 == "my" or (long and long:match("^I ")) or (long and long:match("^we ")) or lead then
        if #words >= 2 then
            local told, verb = Rep(text, { lead = lead, you = toP })
            if told and verb then act.act, act.clause = "say", told return act end
        end
    end
    act.act = "say"
    return act
end

-- The things one utterance says. `parts` are its lines as they were
-- typed (lines a breath apart are one utterance); a line that only names
-- someone, or opens on "when"/"for"/"and", belongs to its neighbour.
-- 1.1.0: a line that goes on from the one before it loses its capital
-- ("manuscript In the water" -> "manuscript in the water"), unless it is
-- "I", a name (cap) or shouted
function S.Decap(seg, cap)
    local first = tostring(seg or ""):match("^([%a']+)")
    if not first or not first:match("^%u%l") or first == "I" or first:find("^I'") then return seg end
    if first:match("%u", 2) then return seg end
    if cap and cap(first:lower()) then return seg end
    return seg:sub(1, 1):lower() .. seg:sub(2)
end

function S.Understand(parts, ctx)
    if type(parts) == "string" then parts = { parts } end
    -- another tongue is read over the whole utterance ("tas" + "kete kore")
    local whole = table.concat(parts, " ")
    local tongue = S.Tongue(whole, ctx.hint)
    if tongue and tongue.rest <= 3 and (tongue.all or tongue.words >= 2 or tongue.rest <= 1) then
        return { { act = "tongue", tongue = tongue, text = whole } }, tongue
    end
    -- lines into sentences
    local segs = {}
    for _, part in ipairs(parts) do
        local clean = S.Clean(part)
        local any = false
        for sentence in clean:gmatch("[^%.!%?]+[%.!%?]*") do
            sentence = Trim(sentence)
            if sentence ~= "" then segs[#segs + 1] = sentence any = true end
        end
        if not any and clean ~= "" then segs[#segs + 1] = clean end
    end
    -- fragments join their neighbour
    local joined = {}
    for i = 1, #segs do
        local seg = segs[i]
        local low = seg:lower()
        local first = low:match("^([%a']+)")
        local single = Count(low, "[%a']+") == 1 and first
        local person = single and ctx.Person and ctx.Person(first)
        local vocative = single and ((person and person ~= ctx.speaker) or first == "guys" or first == "all")
        local lead = single and seg:find("%?$") and (first == "maybe" or first == "or" or first == "and" or first == "so")
        if #joined > 0 and first and (JOIN_ALWAYS[first] or (JOIN_PREV[first] and not joined[#joined]:find("%?$"))) then
            joined[#joined] = joined[#joined]:gsub("[%.!]+$", "") .. " " .. S.Decap(seg, ctx.Cap)
        elseif segs[i + 1] and ((first and JOIN_NEXT[first] and not seg:find("[%.!%?]$")) or vocative or lead) then
            segs[i + 1] = seg:gsub("[%.!%?]+$", "") .. ((vocative or lead) and " " or ", ") .. ((vocative or lead) and segs[i + 1] or S.Decap(segs[i + 1], ctx.Cap))
        elseif not (vocative and #joined > 0) then
            joined[#joined + 1] = seg
        end
    end
    local acts = {}
    for _, seg in ipairs(joined) do
        local ok, act = pcall(One, seg, ctx)
        if ok and act and act.act then acts[#acts + 1] = act
        elseif not ok and ns.Debug then ns.Debug("run", "narrator: a line could not be read: " .. tostring(act)) end
    end
    return acts
end
