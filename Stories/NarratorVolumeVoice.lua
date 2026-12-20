-- Retold - NarratorVolumeVoice.lua (1.4, Solo Living Volumes, milestone 3)
-- The solo book's voice and the cards' small helpers, beside Stories/NarratorVolume.lua:
-- one name to a card and to a chapter (then she / he / they), and the
-- lines a talk or a short band typed, quoted as typed in the full telling;
-- since the rulings of 17 Dec also a plain level-up folded into its
-- neighbour (VN.FoldLevels) and a card's one-line preview (VN.Preview).
-- Local only: it reads the volume's beats and adds no data.
local _, ns = ...
local VN = ns.narratorVolume

local function Words() return ns.NarratorWords() end
local function Cap(s) return Words().Cap(s) end
local function First(n) return tostring(n or ""):match("^(%S+)") or tostring(n or "") end
local function Has(list, s) for _, x in ipairs(list) do if x == s then return true end end return false end
local function Named() return ns.Get("volumeStrangers") ~= false end

-- =========================================================
-- One name to a card and to a paragraph
-- =========================================================
-- After the character is named once, the next mentions are she / her
-- (he / him / his; they / them / their where the game did not say), until a
-- sentence names somebody else: that sentence and the next mention name
-- the character again. Words inside quotation marks are never touched.
VN.SUBJECT_AFTER = { ["and"] = true, but = true, ["then"] = true, when = true, ["while"] = true, as = true, ["until"] = true,
    before = true, after = true, that = true, so = true, once = true, because = true, time = true, where = true,
    since = true, ["if"] = true, though = true, now = true, day = true, what = true }

-- After "Name's", the words that show the possessive stands alone ("was
-- Wrenna's to answer", "was Wrenna's from then on"): it reads "hers"
VN.STANDS_ALONE = { to = true, from = true, ["for"] = true, ["and"] = true, ["or"] = true, too = true, again = true,
    now = true, ["then"] = true, at = true, ["in"] = true, on = true, by = true, with = true, as = true, alone = true,
    once = true, forever = true, still = true, there = true, here = true, after = true, before = true, ["until"] = true }
local THEIRS = { her = "hers", their = "theirs", his = "his", its = "its" }
function VN.Theirs(their) return THEIRS[tostring(their or ""):lower()] or their end

-- the people a card names besides the character (strangers, company, a foe who was a player)
function VN.People(card)
    local out = {}
    local function Put(n)
        if type(n) == "table" then n = n.name end
        if type(n) == "string" and n ~= "" then
            n = ns.StripRealm and ns.StripRealm(n) or n
            if not Has(out, n) then out[#out + 1] = n end
            local f = First(n)
            if f ~= n and not Has(out, f) then out[#out + 1] = f end
        end
    end
    for _, b in ipairs(card.beats or {}) do
        if b.kind == "stranger" then Put(b.who) end
        for _, x in ipairs(type(b.names) == "table" and b.names or {}) do Put(x) end
        for _, x in ipairs(type(b.with) == "table" and b.with or {}) do Put(x) end
        for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do if type(l) == "table" and not l.mine then Put(l.who) end end
        if b.isPlayer then Put(b.foe) end
    end
    return out
end

-- The full telling (st.book, ruling of 18 Dec): one name to a chapter, not
-- to a paragraph. Strangers are always called by their names, so she / he /
-- they there can only be the character: somebody else named no longer brings
-- the name back, except right after another person's words (a turn of talk),
-- where the next sentence that starts with her names her. The name also comes
-- back after VN.RENAME_AFTER sentences without it.
VN.RENAME_AFTER = 6

local function Rename(s, p, st, people)
    local N = p.who
    local book = st.book
    local afterTalk = book and st.otherSpoke
    if book then
        st.since = (st.since or 0) + 1
        if st.since > VN.RENAME_AFTER then st.named = false end
    end
    -- where somebody else is named: the next mention of the character names her again
    local others = {}
    for _, n in ipairs(people or {}) do
        if n ~= p.who and n ~= p.full then
            local k = 1
            while true do
                local a, z = s:find(n, k, true)
                if not a then break end
                if not s:sub(a - 1, a - 1):match("%w") and not s:sub(z + 1, z + 1):match("%w") then others[#others + 1] = a end
                k = z + 1
            end
        end
    end
    local seenOther = 0
    local function OthersBefore(pos)
        local hit = false
        for _, o in ipairs(others) do if o > seenOther and o < pos then hit = true end end
        if hit then seenOther = pos end
        return hit
    end
    local they = p.were == "were"
    local out, i = {}, 1
    local inQuote = {}
    do
        local open
        for k = 1, #s do
            if s:sub(k, k) == "\"" then open = not open end
            inQuote[k] = open
        end
    end
    while true do
        local a, z = s:find(N, i, true)
        if not a then break end
        local before, after = s:sub(a - 1, a - 1), s:sub(z + 1, z + 1)
        local whole = not before:match("[%w']") and not after:match("%w")
        local full = s:sub(z + 1):match("^ %u%l")   -- a full name: kept as it stands
        if whole and not book and OthersBefore(a) then st.named = false end
        local head = s:sub(1, a - 1)
        local lead = head:match("^%s*$") or head:match("[%.!%?]%s*$") ~= nil
        local word = head:match("(%a+)%s*$")
        local subject = lead or head:match("[,;]%s*$") ~= nil or (word and VN.SUBJECT_AFTER[word:lower()])
        -- ("From then on Wrenna rode", "Once more Wrenna stayed"): a time phrase before
        -- the name leaves the character the subject, never "From then on her rode"
        if not subject then
            local low = head:lower()
            if low:match("%f[%a]then on%s*$") or low:match("%f[%a]there on%s*$") or low:match("%f[%a]once more%s*$") then subject = true end
        end
        -- ("Maelis Thornbury and Wrenna talked": a pair keeps the name, never "and she")
        if subject and word == "and" then
            for _, n in ipairs(people or {}) do
                if n ~= p.who and n ~= p.full and head:sub(-(#n + 5)) == n .. " and " then full = true end
            end
        end
        if whole and not inQuote[a] and afterTalk and subject then st.named = false end
        if whole and not inQuote[a] then afterTalk = false end
        if not whole or inQuote[a] then
            out[#out + 1] = s:sub(i, z)
        elseif full or not st.named then
            st.named = true
            if book then st.since = 0 end
            out[#out + 1] = s:sub(i, z)
        else
            local rest, pick = z + 1, nil
            if s:sub(z + 1, z + 2) == "'s" then
                pick, rest = p.their, z + 3
                -- ("was Wrenna's to answer", "was Wrenna's."): a possessive that
                -- stands alone reads "hers", never "her"
                local nextWord = s:sub(z + 3):match("^ (%a+)")
                if not nextWord or VN.STANDS_ALONE[nextWord:lower()] then pick = VN.Theirs(p.their) end
            elseif subject then
                pick = p.they
                if they then
                    local verb = s:sub(z + 1):match("^ (%a+)")
                    local fix = verb and ({ was = "were", has = "have", is = "are" })[verb]
                    if fix then pick, rest = pick .. " " .. fix, z + 2 + #verb end
                end
            else
                pick = p.them
            end
            if lead then pick = Cap(pick) end
            out[#out + 1] = s:sub(i, a - 1) .. pick
            z = rest - 1
        end
        i = z + 1
    end
    out[#out + 1] = s:sub(i)
    if book then
        -- (a line that holds another person's words: a turn of talk)
        st.otherSpoke = #others > 0 and s:find("\"", 1, true) ~= nil
        -- (the narrator pass of 18 Dec: a sentence whose subject is somebody
        -- else; the next one about the character names her again, so "she"
        -- is never read as that other person)
        for _, o in ipairs(others) do
            local head = s:sub(1, o - 1)
            local word = head:match("(%a+)%s*$")
            if head:match("^%s*$") or head:match("[%.!%?,;]%s*$") or (word and VN.SUBJECT_AFTER[word:lower()]) then
                st.named = false
                break
            end
        end
    else
        for _, o in ipairs(others) do if o > seenOther then st.named = false end end
    end
    return table.concat(out)
end

-- `texts` in place, in order; `st` carries the paragraph's state across calls
function VN.OneName(texts, p, people, st)
    st = st or {}
    if type(p) ~= "table" or not p.who or p.who == "" or p.who == "the traveller" then return texts end
    for i, s in ipairs(texts) do texts[i] = Rename(s, p, st, people) end
    return texts
end

-- =========================================================
-- Emotes as actions (the narrator pass of 18 Dec, rulings Q3, B2, B4)
-- =========================================================
-- A built-in emote arrives whole from the game in the present tense
-- ("Maelis waves at you.", your own "You wave at Maelis."). The book tells
-- it in the past from this table only (about forty common verbs, base
-- form to past); a verb outside it, or a client that is not English,
-- leaves the line in the moment's detail and out of the prose.
VN.EMOTE_PAST = {
    agree = "agreed", applaud = "applauded", beckon = "beckoned", beg = "begged", blush = "blushed", bow = "bowed",
    cheer = "cheered", chuckle = "chuckled", clap = "clapped", comfort = "comforted", cower = "cowered", cry = "cried",
    curtsey = "curtseyed", dance = "danced", flex = "flexed", gasp = "gasped", giggle = "giggled", give = "gave",
    glare = "glared", greet = "greeted", grin = "grinned", groan = "groaned", growl = "growled", hug = "hugged",
    kiss = "kissed", kneel = "knelt", laugh = "laughed", mourn = "mourned", nod = "nodded", pat = "patted",
    point = "pointed", poke = "poked", praise = "praised", pray = "prayed", roar = "roared", salute = "saluted",
    shrug = "shrugged", sigh = "sighed", smile = "smiled", sob = "sobbed", thank = "thanked", wave = "waved",
    weep = "wept", welcome = "welcomed", whistle = "whistled", wink = "winked",
}
local ENDINGS = { { "ies$", "y" }, { "sses$", "ss" }, { "ches$", "ch" }, { "shes$", "sh" }, { "xes$", "x" }, { "s$", "" } }
function VN.EmotePast(word)
    local low = tostring(word or ""):lower()
    local T = VN.EMOTE_PAST
    if T[low] then return T[low] end
    for _, e in ipairs(ENDINGS) do
        if low:find(e[1]) then
            local base = low:gsub(e[1], e[2])
            if T[base] then return T[base] end
        end
    end
    return nil
end

-- the prose weaves emotes only on an English client (the game words them)
function VN.EnglishEmotes()
    local l = GetLocale and GetLocale() or "enUS"
    return type(l) ~= "string" or l:sub(1, 2) == "en"
end

local function Bare(n) n = tostring(n or "") return ns.StripRealm and ns.StripRealm(n) or n end
-- a capital word past the first that is not "I" nor one of `allow`: a name, maybe
local function NamesSomeone(s, allow)
    local first = true
    for w in tostring(s or ""):gmatch("%a[%w']*") do
        if not first and w:match("^%u") and w ~= "I" and not (allow and allow[w]) then return true end
        first = false
    end
    return false
end

-- ns.EmoteDeed(line, o): an emote line as an action, or nil when it cannot
-- be told safely. Shared by the solo book and the volume's log.
--   o.me       the character as the line names it ("you" becomes this)
--   o.who      the sender when the line does not say (the moment's person)
--   o.names    false: no other player's name may come out
--   o.anon     the word for a sender with names off ("a stranger"); nil drops it
--   o.sender   the subject, already decided by the caller (the log)
--   o.past     a built-in emote in the past tense (the table above), its sound left out
--   o.themself the word for "yourself" (the character's own)
-- A built-in emote is the game's sentence: its sender is taken off the front
-- and said once. A /emote is the player's own words, never changed: the
-- sender goes in front once (not doubled when the text starts with the
-- name), "'s" and "," join without a space, and a plain capital that opens
-- it is lowered (never "I").
function ns.EmoteDeed(l, o)
    if type(l) ~= "table" or type(l.text) ~= "string" then return nil end
    o = o or {}
    local text = l.text
    if ns.narratorSpeech and ns.narratorSpeech.Clean then text = ns.narratorSpeech.Clean(text) end
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local me = o.me or "the traveller"
    local names = o.names ~= false
    local full = l.mine and me or Bare(l.who or o.who)
    local first = full:match("^(%S+)") or full
    local allow = { [me] = true }
    for w in me:gmatch("%a[%w']*") do allow[w] = true end
    local sender = o.sender or full
    if l.emoteKind == "standard" then
        local rest
        if l.mine then
            rest = text:match("^[Yy]ou%s+(.+)$")
        else
            for _, n in ipairs({ full, first }) do
                if n ~= "" and text:sub(1, #n + 1) == n .. " " then rest = text:sub(#n + 2) break end
            end
        end
        -- (the game's sentence not led by its sender: only the log keeps it, whole)
        if not rest and names and not o.past then
            return (text:gsub("%f[%w]yourself%f[%W]", o.themself or "themselves"):gsub("%f[%w]your%f[%W]", me .. "'s")
                :gsub("%f[%w]you%f[%W]", me))
        end
        if not rest then return nil end
        -- (your own line in the log: "You wave" reads "Wrenna waved" where the
        -- table knows the verb, else it stays exactly as it arrived)
        if l.mine and not o.past then
            local verb, tail = rest:match("^([%a']+)(.*)$")
            local past = verb and VN.EmotePast(verb)
            if not past then return text end
            rest = past .. tail
        end
        if o.past then
            rest = rest:match("^(.-[%.!%?])%s") or rest
            local verb, tail = rest:match("^([%a']+)(.*)$")
            local past = verb and VN.EmotePast(verb)
            if not past then return nil end
            rest = past .. tail
        end
        rest = rest:gsub("%f[%w]yourself%f[%W]", o.themself or "themselves"):gsub("%f[%w]your%f[%W]", me .. "'s")
            :gsub("%f[%w]you%f[%W]", me)
        if not names and NamesSomeone("x " .. rest, allow) then return nil end
        if not names and not l.mine and not o.sender then
            if not o.anon then return nil end
            sender = o.anon
        end
        return sender .. " " .. rest
    end
    -- a /emote: the player's own words
    if not names and not l.mine and not o.sender then
        if not o.anon or NamesSomeone("x " .. text, allow) then return nil end
        sender = o.anon
    end
    local t = text
    for _, n in ipairs({ full, first }) do
        if n ~= "" and t:sub(1, #n) == n and t:sub(#n + 1, #n + 1):match("[%s',]") then t = t:sub(#n + 1) break end
    end
    local join = " "
    if t:find("^'s") or t:find("^,") then join = "" else t = t:gsub("^%s+", "") end
    local w = t:match("^(%a+)")
    if w and w:match("^%u%l") then t = t:sub(1, 1):lower() .. t:sub(2) end
    if t == "" then return nil end
    return sender .. join .. t
end

-- =========================================================
-- What was said, as typed (the full telling only; cards leave it to the voice box)
-- =========================================================
-- By channel (the narrator pass of 18 Dec): a say or a party line in
-- quotation marks with a plain verb (said, answered, added, asked), a yell
-- with a louder one, an emote never in quotation marks but as an action.
-- An entry: { text, talk (a line of a talk: its own paragraph), verbatim
-- (holds a player's own /emote words: no name rule may touch it) }.
VN.QUOTES = 3
local function Splice(s, mark, words)
    local a, z
    if s then a, z = s:find(mark, 1, true) end
    if not a then return nil end
    return s:sub(1, a - 1) .. words .. s:sub(z + 1)
end

function VN.EmoteLine(cx, b, l, n)
    if not VN.EnglishEmotes() then return nil end
    local named = Named()
    local reactive = l.reactive and not l.mine
    -- (a stranger's emote near a moment is told only where strangers are named)
    if reactive and not named then return nil end
    local custom = l.emoteKind ~= "standard"
    local deed = ns.EmoteDeed(l, { me = cx.p.who, who = b.who, names = named, past = true, themself = cx.p.themself, anon = "a stranger" })
    if not deed then return nil end
    if not deed:find("[%.!%?]\"?$") then deed = deed .. "." end
    if reactive then
        cx.seed = tostring(cx.vol.id) .. "|" .. tostring(b.id) .. "|near" .. n
        local s = Splice(VN.Say(cx, "emote.near", { emote = true, near = true }, { deed = "QQDEEDQQ" }), "QQDEEDQQ", deed)
        if not s then return nil end
        return { text = s, verbatim = custom or nil, emote = true }
    end
    return { text = Cap(deed), talk = true, verbatim = custom or nil, emote = true }
end

function VN.Quotes(cx, card)
    local out, last = {}, nil
    local Clean = ns.narratorSpeech and ns.narratorSpeech.Clean
    for _, b in ipairs(card.beats or {}) do
        for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do
            if #out >= VN.QUOTES then return out end
            local ok = type(l) == "table" and type(l.text) == "string" and l.ch ~= "Whisper"
                and not (ns.IsOocText and ns.IsOocText(l.text))
            if ok and l.ch == "Emote" then
                local e = VN.EmoteLine(cx, b, l, #out)
                if e then
                    out[#out + 1] = e
                    if not l.reactive then last = l.mine and cx.p.who or Bare(l.who or b.who) end
                end
            elseif ok then
                local text = Clean and Clean(l.text) or l.text
                local who = (l.mine and cx.p.who) or (Named() and l.who and Bare(l.who))
                if text and text:match("%S") and who then
                    local words = text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^%l", string.upper)
                    if not words:find("[%.!%?]$") then words = words .. "." end
                    local kind
                    if l.ch == "Yell" then kind = "yell"
                    elseif words:find("%?$") then kind = "asked"
                    elseif last and last ~= who then kind = "answer"
                    elseif last == who then kind = "added"
                    else kind = "said" end
                    cx.seed = tostring(cx.vol.id) .. "|" .. tostring(card.beats[1].id) .. "|q" .. #out
                    -- (the typed words go in last, so no wording rule ever touches them)
                    local s = Splice(VN.Say(cx, "quote." .. kind, { quote = true, [kind] = true }, { name = who, words = "QQWORDSQQ" }),
                        "QQWORDSQQ", words)
                    if s then out[#out + 1] = { text = s, talk = true } end
                    last = who
                end
            end
        end
    end
    return out
end

-- =========================================================
-- A plain level-up folds into a neighbouring card (the rulings of 17 Dec)
-- =========================================================
-- A card that is one plain step of the road (no tenth step, no errand, no
-- gear) says little where the visit already holds richer moments: its beat
-- goes with the card before it in the same visit (else the one after), and
-- the card is left out. A tenth step, a level with an errand, and a visit of
-- nothing but the road keep their cards.
VN.PLAIN_FOLDS_INTO = { arrival = true, ["return"] = true, road = true }   -- (these are not "richer")
local function PlainLevel(c)
    if c.arc ~= "road" or #c.beats ~= 1 then return false end
    local b = c.beats[1]
    if b.kind ~= "level" or b.milestone then return false end
    return VN.Tenth(tonumber(b.level) or tonumber(b.lv)) == nil
end
function VN.FoldLevels(cards)
    local rich = {}
    for _, c in ipairs(cards) do
        local v = c.arc == "later" and "later" or tostring(c.beats[1].visit or 1)
        if not VN.PLAIN_FOLDS_INTO[c.arc] and c.arc ~= "later" then rich[v] = true end
    end
    local out = {}
    for i, c in ipairs(cards) do
        local v = c.arc == "later" and "later" or tostring(c.beats[1].visit or 1)
        local into
        if v ~= "later" and rich[v] and PlainLevel(c) then
            local prev = out[#out]
            if prev and prev.arc ~= "later" and tostring(prev.beats[1].visit or 1) == v then
                into = prev
            else
                for j = i + 1, #cards do
                    local nx = cards[j]
                    if nx.arc ~= "later" and tostring(nx.beats[1].visit or 1) == v and not PlainLevel(nx) then into = nx end
                    break
                end
            end
        end
        if into then
            into.folded = into.folded or {}
            into.folded[#into.folded + 1] = c.beats[1]
        else
            out[#out + 1] = c
        end
    end
    return out
end

-- =========================================================
-- A card's preview: one line as typed (the rulings of 17 Dec)
-- =========================================================
-- The player's own mark first; else the line of a talk (or a short band)
-- that weighs most, a line of a few words before a long one. Never a
-- whisper, never an out-of-character line; the game's codes come out and
-- nothing else is changed. nil when the card holds no typed words.
VN.PREVIEW_MOST = 120   -- letters: a longer line is taken only when nothing shorter was said
local function Typed(l)
    if type(l) ~= "table" or type(l.text) ~= "string" or l.ch == "Whisper" then return nil end
    if ns.IsOocText and ns.IsOocText(l.text) then return nil end
    local t = l.text
    if ns.narratorSpeech and ns.narratorSpeech.Clean then t = ns.narratorSpeech.Clean(t) end
    t = tostring(t or ""):gsub("^%s+", ""):gsub("%s+$", "")
    return t ~= "" and t or nil
end
function VN.Preview(card)
    for _, b in ipairs(card.beats or {}) do
        if b.kind == "milestone" and b.how == "mark" and type(b.text) == "string" then
            local t = Typed({ text = b.text })
            if t then return t end
        end
    end
    local best, bestScore
    local Weigh = ns.narratorStakes and ns.narratorStakes.Weigh
    for _, b in ipairs(card.beats or {}) do
        for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do
            local t = Typed(l)
            if t then
                local words = select(2, t:gsub("%S+", ""))
                local score = (Weigh and Weigh(t) or 0) * 3
                if words >= 3 and #t <= VN.PREVIEW_MOST then score = score + 4 end
                if words >= 5 then score = score + 1 end
                if not l.mine then score = score + 1 end
                if not bestScore or score > bestScore then best, bestScore = t, score end
            end
        end
    end
    return best
end
