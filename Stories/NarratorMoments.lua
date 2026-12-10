-- Retold - NarratorMoments.lua (0.8.3)
-- The built-in writer reads a whole run for its moments. From the events
-- (NarratorRead.lua) it builds what was said (lines a breath apart are
-- one utterance, each understood by NarratorSpeech.lua), then finds, by
-- rule alone:
--  * the line that made them laugh (someone else laughs within seconds)
--  * the why of a death or a wipe (owning up and guesses right after it),
--    and the last thing said before it
--  * spoke too soon (a calm line, then a fight, then a voice again)
--  * the quick comeback, emotes, another tongue and the answer in it
--  * what was said against what happened: a question and its answer, a
--    plea for a resurrection and whether it came, the fight someone
--    asked for
--  * threads (a name or a thing that comes back in talk far apart)
--  * counts (frozen seven times, asked the way four times)
-- It returns data only (M.Read): Narrator.lua words it, the Full Log
-- gets it as "Story notes" (M.Notes). Local only: it reads the saved run
-- and stores nothing. Whispers are never read.
local _, ns = ...
local R = ns.narrator
local S = ns.narratorSpeech

local M = {}
ns.narratorMoments = M

local function FirstName(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Esc(s) return (s:gsub("%p", "%%%0")) end

-- Acts that say nothing by themselves (never told on their own)
local THROWAWAY = { laugh = true, noise = true, agree = true, deny = true, ready = true, thanks = true, greet = true, bye = true,
    back = true, pause = true, praise = true, sorry = true, unsure = true, coming = true }
M.THROWAWAY = THROWAWAY
-- How much an act is worth telling, before what happened around it
local WEIGHT = { tongue = 7, ownup = 6, cause = 4, forgot = 5, giveup = 5, request = 4, need = 3, think = 3, askhave = 3, askmind = 3,
    offer = 2, tell = 2, plan = 2, ask = 1, askway = 1, mana = 1, curse = 0, say = 0, way = 0 }
local SEED = 6

-- Said in character: a real sentence with words of its own and none of
-- the game table's ("today we bathe these caverns in glorious fire").
-- Strict on purpose: a line it lets through may be quoted as it is.
-- OwnWords: how many words of its own a line has, nil when it is table
-- talk (jargon, chat shorthand, numbers, links, smileys).
local function OwnWords(text)
    if type(text) ~= "string" or #text < 12 or text:find("[%d%[%]|/=%*_]") then return nil end
    if text:find("%u%u%u%u") or text:find("[%?!][%?!][%?!]") then return nil end
    if ns.IsOocText and ns.IsOocText(text) then return nil end
    if S.NoSmileys(text) ~= text then return nil end
    local L = ns.NarratorLexicon()
    local words, own = 0, 0
    for w in text:lower():gmatch("[%a']+") do
        -- a dropped apostrophe ("im", "dont") is no table talk
        local short = L.chatspeak[w]
        if L.jargon[w] or L.laugh[w] or (short and not L.apostrophe[w] and not short:find("'", 1, true)) then return nil end
        words = words + 1
        local bare = w:gsub("'.*$", "")
        if #bare >= 3 and not short and not L.apostrophe[w] and not L.common[bare] and not L.common[(bare:gsub("s$", ""))]
            and not L.common[(bare:gsub("ing$", ""))] then own = own + 1 end
    end
    return own, words
end

function M.InCharacter(text)
    local own, words = OwnWords(text)
    return own ~= nil and words >= 5 and own >= 4
end

-- =========================================================
-- The people of the run: full names, who is she or he, and who a word
-- in chat means ("alora", "shamen", "healer")
-- =========================================================
local TITLE = { the = true, of = true, lord = true, lady = true, old = true, young = true, master = true, captain = true,
    baron = true, commander = true, king = true, queen = true, elder = true, ["and"] = true }

local function People(adv, events)
    local L = ns.NarratorLexicon()
    local G = L.report
    local P = { list = {}, by = {}, firsts = {} }
    local function Add(p)
        if type(p) ~= "table" or type(p.name) ~= "string" or p.name == "" or P.by[p.name] then return end
        P.by[p.name] = p
        table.insert(P.list, p)
    end
    for _, p in ipairs(ns.MergedRoster and ns.MergedRoster(adv.participants) or {}) do Add(p) end
    P.you = adv.char or (ns.PlayerName and ns.PlayerName()) or (P.list[1] and P.list[1].name) or "the traveller"
    if not P.by[P.you] then
        -- the recorder under a first name only ("Elaini") is the same person
        local same
        for _, p in ipairs(P.list) do if FirstName(p.name) == FirstName(P.you) then same = p end end
        if same then P.you = same.name else Add({ name = P.you }) end
    end
    local count = {}
    for _, p in ipairs(P.list) do
        local f = FirstName(p.name):lower()
        count[f] = (count[f] or 0) + 1
        P.firsts[f] = p.name
    end
    for f, n in pairs(count) do if n > 1 then P.firsts[f] = nil end end
    -- "Aloria" -> "Aloria Sunwhisper"; any other name stays
    function P.Full(name)
        name = tostring(name or "")
        if P.by[name] then return name end
        return P.firsts[name:lower()] or name
    end
    function P.Is(name) return P.by[P.Full(name)] ~= nil end
    function P.Pron(name)
        local p = P.by[P.Full(name)]
        return p and G.person[tonumber(p.sex) or 0] or nil
    end
    -- the party member a word names, or nil when none or more than one fit
    -- (asked for every word of every line: each word is worked out once)
    local personOf = {}
    local PersonOf
    function P.Person(word)
        word = tostring(word or ""):lower()
        if P.firsts[word] then return P.firsts[word] end
        local known = personOf[word]
        if known == nil then
            known = PersonOf(word) or false
            personOf[word] = known
        end
        return known or nil
    end
    function PersonOf(word)
        local hit, hits = nil, 0
        local function Hit(name) if hit ~= name then hit, hits = name, hits + 1 end end
        if #word >= 4 then
            for f, name in pairs(P.firsts) do
                if f:sub(1, #word) == word then Hit(name) end
            end
            if hits == 0 then
                for f, name in pairs(P.firsts) do
                    if #f >= #word and (S.Near(word, f:sub(1, #word), 1) or S.Near(word, f, 1)) then Hit(name) end
                end
            end
            if hits == 1 then return hit end
            if hits > 1 then return nil end
        end
        -- a class ("shamen") or a role ("healer") only one of them has
        local class = L.class[word]
        if not class and #word >= 5 then
            for key, c in pairs(L.class) do if #key >= 5 and S.Near(word, key, 1) then class = c end end
        end
        local role = L.role[word]
        for _, p in ipairs(P.list) do
            if (class and (p.class == class or tostring(p.classFile or ""):lower() == class:lower()))
                or (role and p.role == role) then Hit(p.name) end
        end
        return hits == 1 and hit or nil
    end
    -- names the log knows, longest first, for their capitals in a retelling
    local proper, seen = {}, {}
    local function Name(n)
        n = tostring(n or ""):gsub("^%d+x?%s+", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if n == "" or seen[n:lower()] or n == "unknown foes" or n == "foes" or #n < 4 then return end
        seen[n:lower()] = true
        table.insert(proper, n)
    end
    P.boss = {}
    for _, e in ipairs(events) do
        if e.kind == "engage" or e.kind == "bosskill" or e.kind == "reset" then
            Name(e.foe)
            if e.foe then P.boss[e.foe] = true end
        elseif e.kind == "fight" then
            for foe in tostring(e.foes):gmatch("[^,]+") do
                Name(foe)
                -- "druids of the fang" is their name too
                local bare = tostring(foe):gsub("^%s*%d+x?%s+", ""):gsub("^%s+", ""):gsub("%s+$", "")
                if bare:find(" of ", 1, true) then Name(ns.NarratorWords().Plural(bare)) end
            end
        elseif e.kind == "npc" then Name(e.who)
        elseif e.kind == "place" or e.kind == "begin" then Name(e.place)
        elseif e.kind == "petdeath" or e.kind == "petback" then Name(e.pet)
        elseif e.kind == "quest" or e.kind == "questTaken" or e.kind == "objective" then
            Name(e.name)
            -- "1/1 Lorgus Jett slain" names its target
            local target = e.text and e.text:match("^%d+/%d+%s+(.-)%s+slain$")
            if target then Name(target) end
        end
    end
    Name(adv.instanceName)
    table.sort(proper, function(a, b) if #a ~= #b then return #a > #b end return a < b end)
    P.proper = proper
    -- single words that are a name by themselves ("cobrahn", "oshan")
    local words = {}
    for _, p in ipairs(P.list) do words[FirstName(p.name):lower()] = FirstName(p.name) end
    for foe in pairs(P.boss) do
        for w in foe:gmatch("[%a']+") do
            if #w >= 5 and not TITLE[w:lower()] and not L.common[w:lower()] then words[w:lower()] = w end
        end
    end
    local capOf = {}
    function P.Cap(word)
        local low = tostring(word or ""):lower()
        if words[low] then return words[low] end
        local known = capOf[low]
        if known ~= nil then return known or nil end
        known = false
        if #low >= 6 then
            for key, w in pairs(words) do
                if #key >= 6 and S.Near(low, key, 1) then known = w break end
            end
        end
        capOf[low] = known
        return known or nil
    end
    -- a retelling with the capitals of the names it holds ("twilight
    -- acolytes" -> "Twilight Acolytes")
    function P.Proper(text)
        if type(text) ~= "string" then return text end
        for _, name in ipairs(proper) do
            local low, key = text:lower(), name:lower()
            local from = 1
            while true do
                local a, b = low:find(key, from, true)
                if not a then break end
                local before, after = low:sub(a - 1, a - 1), low:sub(b + 1, b + 1)
                local plural = after == "s" and not low:sub(b + 2, b + 2):match("%w")
                if not before:match("%w") and (plural or not after:match("%w")) then
                    text = text:sub(1, a - 1) .. name .. text:sub(b + 1)
                end
                from = b + 1
            end
        end
        return text
    end
    return P
end

-- =========================================================
-- What was said: lines of one voice a breath apart are one utterance
-- =========================================================
local BREATH = 10
local NEED_AGAIN = 600  -- seconds: the same voice pressing the same need again is told once
local QA_SETUP = 45     -- seconds back from a "why" or "how" to the line it asks about
local ECHO = 20         -- seconds: short reactions of other voices to an answer
local DYING = 15        -- seconds after one's own fall: the words said going down
local STAR_REACH = 15

local function Utterances(events, P)
    local out = {}
    for i, e in ipairs(events) do
        if e.kind == "chat" then
            local who = P.Full(e.who)
            local text = S.Clean(e.text)
            -- 1.1.0: a slip the speaker put right themselves within a
            -- quarter of a minute ("shotcut" ... "shortcut*") is mended
            -- in the line it belongs to, and the star line says no more
            local fix = text ~= "" and S.StarFix and S.StarFix(text)
            if fix then
                for k = #out, math.max(1, #out - 6), -1 do
                    local was = out[k]
                    if e.t - was.tEnd > STAR_REACH then break end
                    if was.kind == "chat" and was.who == who then
                        for pi = #was.parts, 1, -1 do
                            local mended = S.Mend(was.parts[pi], fix)
                            if mended then was.parts[pi], text = mended, "" break end
                        end
                        break
                    end
                end
            end
            if text ~= "" and not (ns.IsOocText and ns.IsOocText(text)) then
                local last = out[#out]
                if last and last.kind == "chat" and last.who == who and e.t - last.tEnd <= BREATH and last.channel == e.channel
                    and (last.combat and true or false) == (e.combat and true or false) then
                    table.insert(last.parts, text)
                    last.tEnd = e.t
                else
                    table.insert(out, { kind = "chat", who = who, parts = { text }, t = e.t, tEnd = e.t, combat = e.combat and true or false,
                        vs = e.vs, channel = e.channel, i = i, party = P.Is(who) })
                end
            end
        elseif e.kind == "emote" then
            local who = e.own and P.you or P.Full(e.who)
            if P.Is(who) and e.text ~= "" then
                table.insert(out, { kind = "emote", who = who, parts = { e.text }, text = e.text, t = e.t, tEnd = e.t,
                    combat = e.combat and true or false, i = i, party = true, own = e.own })
            end
        end
    end
    for n, u in ipairs(out) do u.n = n end
    return out
end

-- One utterance understood: its acts, its main act, its words for a quote
local function Understand(u, prev, P, hint)
    if u.kind ~= "chat" then u.act, u.acts = "emote", {} return end
    local other = prev and prev.who ~= u.who and u.t - prev.tEnd <= 90 and P.Is(prev.who) and prev.who or nil
    local ctx = { speaker = u.who, other = other, P = P.Pron, Person = P.Person, Cap = P.Cap, hint = hint }
    local acts, tongue = S.Understand(u.parts, ctx)
    u.acts, u.tongue = acts, tongue
    local real, laughs = {}, 0
    for _, a in ipairs(acts) do
        if a.act == "laugh" then laughs = laughs + 1 end
        if not THROWAWAY[a.act] then real[#real + 1] = a end
    end
    u.real = real
    u.laugh = #acts > 0 and laughs == #acts
    u.throwaway = #real == 0
    -- the main act: the one worth most
    local best
    for _, a in ipairs(real) do
        if not best or (WEIGHT[a.act] or 0) > (WEIGHT[best.act] or 0) then best = a end
    end
    u.main = best or acts[1]
    u.act = u.main and u.main.act or "noise"
    -- the words for a quote: the lines that say something
    local keep = {}
    for _, part in ipairs(u.parts) do
        local _, throwaway = S.Kind(part)
        if not throwaway then
            -- (1.1.0: a line that goes on from the one before is no new
            -- sentence: its capital goes, unless it is a name or "I")
            -- (1.1.0, zero censorship: the line stays as it was typed)
            keep[#keep + 1] = (#keep > 0 and not keep[#keep]:find("[%.%?!,]$")) and (", " .. part) or ((#keep > 0 and " " or "") .. part)
        end
    end
    u.text = #keep > 0 and table.concat(keep) or u.parts[1]
    u.words = select(2, u.text:gsub("%S+", ""))
    u.hasLaugh = S.HasLaugh(table.concat(u.parts, " "))
    u.question = u.text:find("%?") ~= nil
    -- 1.1.0: a warning shouted in capitals ("DONT CLICK IT") is a line
    -- of its own, quoted as it was shouted
    local Ex0 = ns.narratorExchanges
    if Ex0 and Ex0.IsShout then
        for _, part in ipairs(u.parts) do
            if Ex0.IsShout(part) then u.shout = part break end
        end
    end
    -- 1.1.0: a playful chant or battle cry is never table talk and never
    -- dropped, however short ("pow pow pow yay"); it is told lightly
    local Ex = ns.narratorExchanges
    if Ex and u.kind == "chat" and Ex.IsCheer(table.concat(u.parts, " ")) then
        u.cheer, u.throwaway, u.laugh = true, false, false
        if u.act == "noise" or THROWAWAY[u.act] then u.act = "say" end
    end
end

-- =========================================================
-- What happened: fights with their span, deaths in groups, bosses
-- =========================================================
local function Happened(events, P)
    local H = { fights = {}, deaths = {}, groups = {}, kills = {}, engages = {}, wipes = {} }
    local engaged = {}
    for _, e in ipairs(events) do
        if e.kind == "fight" and e.dur then
            table.insert(H.fights, { e = e, from = e.t - e.dur, to = e.t, foes = e.foes, dur = e.dur })
        elseif e.kind == "engage" then
            engaged[e.foe] = e
            table.insert(H.engages, e)
        elseif e.kind == "bosskill" then
            -- an old log has no length on the kill line: the clock has it
            if not e.dur and engaged[e.foe] then e.dur = e.t - engaged[e.foe].t end
            e.from = engaged[e.foe] and engaged[e.foe].t or (e.t - (e.dur or 0))
            table.insert(H.kills, e)
        elseif e.kind == "death" then
            e.who = P.Full(e.who)
            -- (1.1.0: an older log can hold one fall twice in the same
            -- second, by the first name and by the full one: one fall)
            local was = H.deaths[#H.deaths]
            for k = #H.deaths, 1, -1 do
                was = H.deaths[k]
                if was.t ~= e.t or was.who == e.who then break end
                was = nil
            end
            -- (H.deathLines: the lines as the log holds them, for the check of a book written before this)
            if P.Is(e.who) then H.deathLines = (H.deathLines or 0) + 1 end
            if P.Is(e.who) and not (was and was.t == e.t and was.who == e.who) then table.insert(H.deaths, e) end
        elseif e.kind == "wipe" then
            table.insert(H.wipes, e)
        elseif e.kind == "cc" or e.kind == "level" or e.kind == "loot" or e.kind == "left" or e.kind == "petdeath" or e.kind == "petback" or e.kind == "rez" then
            e.who = e.who and P.Full(e.who)
            if e.target then e.target = P.Full(e.target) end
        end
    end
    function H.FightAt(t)
        for _, f in ipairs(H.fights) do if t >= f.from - 3 and t <= f.to + 3 then return f end end
    end
    function H.BossAt(t)
        for _, k in ipairs(H.kills) do if t >= k.from - 3 and t <= k.t + 3 then return k end end
        for _, e in ipairs(H.engages) do if t >= e.t and t <= e.t + 600 and not e.killed then return nil end end
    end
    -- deaths close together are one fall of the party
    local group
    for _, e in ipairs(events) do
        if (e.kind == "death" and P.Is(e.who)) or e.kind == "petdeath" then
            if not group or e.t - group.to > 45 then
                group = { from = e.t, to = e.t, deaths = {}, pets = {} }
                table.insert(H.groups, group)
            end
            group.to = e.t
            table.insert(e.kind == "death" and group.deaths or group.pets, e)
            e.group = group
        end
    end
    for g = #H.groups, 1, -1 do
        local grp = H.groups[g]
        if #grp.deaths == 0 then
            table.remove(H.groups, g)
        else
            grp.from = grp.deaths[1].t
            for _, w in ipairs(H.wipes) do if w.t >= grp.from - 5 and w.t <= grp.to + 30 then grp.wipe = w end end
            grp.fight = H.FightAt(grp.from) or H.FightAt(grp.to)
            grp.boss = H.BossAt(grp.from)
            -- who of the party never fell in it
            local fell = {}
            for _, d in ipairs(grp.deaths) do fell[d.who] = true end
            grp.standing = {}
            for _, p in ipairs(P.list) do if not fell[p.name] then table.insert(grp.standing, p.name) end end
        end
    end
    return H
end

-- =========================================================
-- Threads: a thing or a name that comes back in talk far apart
-- =========================================================
local function Stem(w)
    w = w:lower()
    if #w > 4 then w = w:gsub("ed$", ""):gsub("es$", ""):gsub("s$", "") end
    return (w:gsub("e$", ""))
end

local function Threads(utts, P)
    local L = ns.NarratorLexicon()
    local by, order = {}, {}
    local function Touch(key, word, u, named)
        local th = by[key]
        if not th then
            th = { key = key, forms = {}, utts = {}, speakers = {}, named = named }
            by[key] = th
            table.insert(order, th)
        end
        if th.utts[#th.utts] ~= u then
            table.insert(th.utts, u)
            th.speakers[u.who] = true
        end
        th.forms[word] = (th.forms[word] or 0) + 1
    end
    local person = {}
    for _, p in ipairs(P.list) do
        for w in p.name:lower():gmatch("%a+") do person[w] = true end
    end
    for _, u in ipairs(utts) do
        if u.kind == "chat" and u.party and not u.throwaway then
            local low = table.concat(u.parts, " "):lower()
            local seen = {}
            -- a name the log knows, written out
            for _, name in ipairs(P.proper) do
                if #name >= 6 and name:find(" ", 1, true) and low:find(name:lower(), 1, true) and not seen[name] then
                    seen[name] = true
                    Touch("@" .. name:lower(), name, u, true)
                end
            end
            for w in low:gmatch("%a+") do
                local stem = Stem(w)
                if #w >= 3 and #stem >= 3 and not L.common[w] and not L.common[stem] and not person[w] and not L.class[w] and not L.direction[w]
                    and not S.Kind(w) and not seen[stem] and not L.chatspeak[w] and not L.imperative[w] then
                    seen[stem] = true
                    Touch(stem, w, u, false)
                end
            end
        end
    end
    local out = {}
    for _, th in ipairs(order) do
        local n, voices = #th.utts, 0
        for _ in pairs(th.speakers) do voices = voices + 1 end
        local span = th.utts[n].t - th.utts[1].t
        if span >= 240 and n <= 12 and ((th.named and n >= 2) or (n >= 3 and voices >= 2) or n >= 4) then
            local word, most = nil, 0
            for form, c in pairs(th.forms) do
                if c > most or (c == most and form < word) then word, most = form, c end
            end
            th.word, th.span, th.n = word, span, n
            table.insert(out, th)
        end
    end
    table.sort(out, function(a, b)
        if a.named ~= b.named then return a.named and true or false end
        if a.n ~= b.n then return a.n > b.n end
        return a.key < b.key
    end)
    while #out > 3 do table.remove(out) end
    for _, th in ipairs(out) do
        for k, u in ipairs(th.utts) do
            u.thread = u.thread or th
            u.threadEdge = u.threadEdge or (k == 1 or k == #th.utts)
        end
    end
    return out
end

-- =========================================================
-- The reading of a run
-- =========================================================
function M.Read(adv)
    local events = R.Events(adv)
    local P = People(adv, events)
    -- 1.1.0: what a friend did while away from the party is set apart
    -- first, so a fall or a step far away is never told as the party's own
    local apart = ns.narratorMeanwhile and ns.narratorMeanwhile.Spans(events, P) or {}
    local H = Happened(events, P)
    H.apartFalls = apart.falls or 0
    local utts = Utterances(events, P)
    -- (1.1.0) a raid's talk is capped before it is understood (R.CapUtterances)
    if adv.isRaid then utts = R.CapUtterances(utts, events) end
    -- each utterance understood; a tongue just heard is a hint for the next
    local hint, hintAt
    for n, u in ipairs(utts) do
        if hint and u.t - hintAt > 60 then hint = nil end
        Understand(u, utts[n - 1], P, hint)
        if u.tongue then hint, hintAt = u.tongue.lang, u.tEnd end
    end
    local function Party(u) return u and u.party and u.kind == "chat" end
    -- 1.0 (the author, 4 Dec): banter. An old joke or a meme ("are you
    -- stuck, step druid?") is play, not a real plea: the line is told as
    -- a joke between friends, the answers that play along ("yea i am",
    -- "pls help me") are never read as asking for help, and none of it
    -- is quoted (some of these jokes are crude)
    do
        local L = ns.NarratorLexicon()
        for n, u in ipairs(utts) do
            if Party(u) and not u.meme and not u.playAlong then
                local low = " " .. table.concat(u.parts or { u.text or "" }, " "):lower():gsub("[^%w' ]", " ") .. " "
                local hit = false
                for _, cue in ipairs(L.banter or {}) do
                    if low:find(cue) then hit = true break end
                end
                for w in low:gmatch(" step ([%a']+)") do
                    if L.class[w] or (#w >= 3 and P.Person(w)) then hit = true end
                end
                if hit then
                    u.meme, u.throwaway, u.act = true, nil, "banter"
                    -- whom it was aimed at: a name in it, else who answers
                    for w in low:gmatch("[%a']+") do
                        local who = #w >= 3 and P.Person(w)
                        if who and who ~= u.who then u.at = who break end
                    end
                    for k = n + 1, #utts do
                        local v = utts[k]
                        if v.t - (u.tEnd or u.t) > 90 then break end
                        if Party(v) and v.who ~= u.who and (not u.at or v.who == u.at) then
                            u.at = u.at or v.who
                            u.playedAlong = true
                            v.playAlong, v.throwaway, v.real, v.act = u, true, {}, "agree"
                        end
                    end
                end
            end
        end
    end
    local function Near(list, t, before, after)
        for _, a in ipairs(list) do if t >= a.t - before and t <= a.t + after then return a end end
    end
    local threads = Threads(utts, P)

    -- what was said against what happened
    for n, u in ipairs(utts) do
        u.score = 0
        if u.kind == "emote" then
            u.score = 6
        elseif u.meme then
            u.score = SEED + 2
        elseif Party(u) and not u.throwaway then
            -- the answer: the next thing another voice says, soon
            local nx = utts[n + 1]
            if nx and nx.kind == "chat" and nx.who == u.who and utts[n + 2] and nx.tEnd - u.tEnd <= 12 then nx = utts[n + 2] end
            local asks = false
            for _, a in ipairs(u.real) do
                if a.act == "ask" or a.act == "askhave" or a.act == "askmind" or a.act == "askway" or a.act == "request" or a.act == "offer" then asks = true end
            end
            if asks then
                if nx and nx.kind == "chat" and nx.who ~= u.who and nx.t - u.tEnd <= 30 then
                    u.answer = nx
                    nx.answers = u
                else
                    -- nobody said a word for a minute
                    local quiet = true
                    for k = n + 1, #utts do
                        if utts[k].t - u.tEnd > 60 then break end
                        if utts[k].who ~= u.who and utts[k].kind == "chat" then quiet = false end
                    end
                    u.unanswered = quiet
                end
            end
            -- a plea for a resurrection: someone says they come, the thanks follow
            if u.act == "request" and u.main.what == "res" then
                for k = n + 1, #utts do
                    local v = utts[k]
                    if v.t - u.tEnd > 120 then break end
                    if v.who ~= u.who and v.kind == "chat" and not u.helper and v.t - u.tEnd <= 40 then
                        for _, a in ipairs(v.acts) do if a.act == "coming" or a.act == "agree" then u.helper = v.who end end
                        -- "sorry coming"
                        for w in tostring(v.text):lower():gmatch("%a+") do
                            if ns.NarratorLexicon().kinds.coming[w] then u.helper = v.who end
                        end
                    end
                    if v.who == u.who and v.kind == "chat" then
                        for _, a in ipairs(v.acts) do if a.act == "thanks" then u.granted = true end end
                    end
                end
                for _, e in ipairs(events) do
                    if e.kind == "rez" and e.target == u.who and e.t >= u.t and e.t - u.t <= 180 then u.granted, u.helper = true, e.who end
                end
            end
        end
    end

    -- 1.1.0: a "why" or "how" answered flatly and quickly is a joke
    -- between friends (the answer is never read as a plea or a plan): the
    -- question and its answer are told together
    do
        local L0 = ns.NarratorLexicon()
        for n, u in ipairs(utts) do
            if Party(u) and not u.throwaway and not u.qaA and u.words <= 4 then
                local first = tostring(u.parts[1] or ""):lower():match("^%s*([%a']+)")
                if first and L0.qaOpen[first] then
                    for k = n + 1, math.min(#utts, n + 4) do
                        local v = utts[k]
                        if v.t - u.tEnd > 20 then break end
                        if Party(v) and v.who ~= u.who and not v.throwaway and not v.question and v.words >= 3 and not u.qaQ then
                            u.qaQ, v.qaA = v, u
                            -- laughter beside it
                            for j = n + 1, math.min(#utts, k + 2) do
                                if utts[j].hasLaugh or utts[j].laugh then u.qaLaugh, v.qaLaugh = true, true end
                            end
                            if not u.hasLaugh and not (u.answer and u.answer ~= v) then u.answer, v.answers = v, u end
                            -- (zero censorship fixes: what the "why" was asked about. The
                            -- line that started it: another voice, up to four lines and
                            -- QA_SETUP seconds back, the one with the most words)
                            local setup
                            for j = n - 1, math.max(1, n - 4), -1 do
                                local b = utts[j]
                                if u.t - b.tEnd > QA_SETUP then break end
                                if Party(b) and b.kind == "chat" and b.who ~= u.who and not b.throwaway and not b.qaA and b.words >= 3
                                    and (not setup or b.words > setup.words) then setup = b end
                            end
                            if setup then setup.setupOf, u.qaSetup = u, setup end
                            break
                        end
                    end
                end
            end
        end
    end

    -- 1.1.0: the last minutes of a dungeon run: a friend who has left the
    -- party still speaks in /say, and is still one of them
    local endAll = events[#events] and events[#events].t or 0
    if adv.kind ~= "world" then
        local left = {}
        for _, e in ipairs(events) do
            if e.kind == "party" and not e.joined and e.who and P.Is(e.who) then left[P.Full(e.who)] = e.t end
        end
        for _, u in ipairs(utts) do
            if u.kind == "chat" and left[u.who] and u.t >= left[u.who] and endAll - u.t <= 180 and u.who ~= P.you then
                u.party, u.parting = true, true
            end
        end
    end

    -- lines that landed, comebacks, speaking too soon
    local L = ns.NarratorLexicon()
    local PLAIN_ANSWER = { way = true, askway = true, mana = true, ask = true, askhave = true, askmind = true, request = true, tell = true }
    for n, u in ipairs(utts) do
        if Party(u) and not u.throwaway then
            for k = n + 1, math.min(#utts, n + 3) do
                local v = utts[k]
                if v.kind ~= "chat" or v.t - u.tEnd > 14 then break end
                if v.who ~= u.who then
                    if v.laugh and u.words >= 3 then
                        u.landed = u.landed or {}
                        table.insert(u.landed, v.who)
                        v.react = true
                    else
                        if v.hasLaugh and not u.landed then u.half = true end
                        break
                    end
                end
            end
            local nx = utts[n + 1]
            if nx and Party(nx) and nx.who ~= u.who and not nx.throwaway and not nx.laugh and not PLAIN_ANSWER[nx.act] then
                local gap = nx.t - u.tEnd
                -- a quick short answer to a longer line that asked nothing
                if gap >= 2 and gap <= 10 and u.words >= 7 and not u.question and nx.words >= 2 and nx.words <= 5 and not nx.question then
                    u.comeback, nx.isComeback = nx, true
                end
                -- two short lines, one right on the other
                if gap >= 1 and gap <= 6 and u.words >= 2 and u.words <= 5 and nx.words >= 2 and nx.words <= 5 and not u.question
                    and not nx.question and (u.act == "tell" or not PLAIN_ANSWER[u.act]) then
                    u.banter, nx.isBanter = nx, true
                end
            end
            -- a calm line, then the fight: the next voice in it (the same
            -- voice counts most)
            if not u.combat and nx and Party(nx) and nx.combat and nx.t - u.tEnd <= 25 and not nx.throwaway
                and (u.act == "say" or u.act == "think" or u.act == "tell" or u.act == "plan") and u.words <= 10 then
                local calm = false
                for w in u.text:lower():gmatch("%a+") do if L.calm[w] then calm = true end end
                if calm then
                    u.tooSoon, nx.afterSoon = nx, u
                    u.soonSure = nx.who == u.who
                end
            end
        end
    end

    -- the fall of the party: the last words before it and the talk after
    for _, grp in ipairs(H.groups) do
        local last
        for _, u in ipairs(utts) do
            if Party(u) and not u.throwaway and u.tEnd < grp.from and grp.from - u.tEnd <= 90 then last = u end
        end
        if last then
            last.lastWords, grp.lastWords = grp, last
            -- nobody said a word between it and the fall
            local quiet = grp.from - last.tEnd >= 20
            for _, u in ipairs(utts) do
                if u.kind == "chat" and u.who ~= last.who and u.t > last.tEnd and u.t < grp.from then quiet = false end
            end
            last.silence = quiet and (last.act == "need" or last.act == "askmind" or last.act == "ask" or last.act == "request" or last.act == "plan")
        end
        grp.after = {}
        local reach = grp.wipe and 240 or 150
        for _, u in ipairs(utts) do
            if Party(u) and u.t >= grp.from and u.t - grp.to <= reach then
                u.afterFall = grp
                table.insert(grp.after, u)
            end
        end
    end

    -- said in character, and the answer to it in the same spirit
    local lastIC
    for _, u in ipairs(utts) do
        if Party(u) and not u.throwaway then
            if M.InCharacter(u.text) then
                u.inCharacter = true
            elseif lastIC and lastIC.who ~= u.who and u.t - lastIC.tEnd <= 60 then
                local own, words = OwnWords(u.text)
                if own and own >= 2 and words >= 4 then u.inCharacter = true end
            end
            if u.inCharacter then lastIC = u end
        end
    end

    -- an order and its short answer are table talk, unless the party had
    -- just fallen ("run back o'clock" - "already running")
    for _, u in ipairs(utts) do
        if u.banter and u.act == "tell" and not u.afterFall then
            u.banter.isBanter = nil
            u.banter = nil
        end
    end

    -- 1.1.0 (zero censorship fixes). Words said going down: a line within
    -- DYING seconds of the speaker's own fall is theirs, whatever it says
    for _, e in ipairs(events) do
        if e.kind == "death" and e.who and P.Is(e.who) then
            local full = P.Full(e.who)
            for _, u in ipairs(utts) do
                -- (not in a wipe: there everyone is down, and the talk is about why)
                if u.kind == "chat" and u.who == full and not u.throwaway and u.t >= e.t and u.t - e.t <= DYING
                    and not (u.afterFall and u.afterFall.wipe) then u.dying = true end
            end
        end
    end
    -- the party's own goodbye after the last fight ("gg bois"): a line
    -- that opens on a word of praise and says a little more
    do
        local lastK, endT0 = nil, events[#events] and events[#events].t or 0
        for _, k in ipairs(H.kills) do lastK = math.max(lastK or 0, tonumber(k.t) or 0) end
        for _, u in ipairs(utts) do
            if Party(u) and u.kind == "chat" and not u.throwaway and u.words >= 2 and u.words <= 8 and not u.question
                and ((lastK and u.t >= lastK and adv.kind ~= "world" and endT0 - u.t <= 300) or endT0 - u.t <= 150) then
                local first = tostring(u.parts[1] or ""):lower():match("^%s*([%a']+)")
                if first and L.kinds.praise[first] then u.goodbye = true end
            end
        end
    end

    -- the score of each thing said
    for _, u in ipairs(utts) do
        if Party(u) and not u.throwaway then
            local s = WEIGHT[u.act] or 0
            -- a sorry that follows no fall is small talk
            if u.act == "ownup" and not u.afterFall then s = s - 3 end
            if u.act == "request" and u.main.what == "res" then s = s + 1 end
            if u.landed then s = s + 5 elseif u.half then s = s + 2 end
            if u.comeback then s = s + 2 end
            if u.isComeback then s = s + 2 end
            if u.banter or u.isBanter then s = s + 2 end
            if u.tooSoon then s = s + (u.soonSure and 8 or 3) end
            if u.afterSoon then s = s + (u.afterSoon.soonSure and 7 or 2) end
            if u.lastWords then s = s + 4 end
            if u.afterFall then
                s = s + 1
                if u.act == "ownup" or u.act == "cause" or u.act == "think" or u.act == "forgot" or u.act == "askhave" or (u.main and u.main.denies) then s = s + 3 end
                if u.afterFall.wipe then s = s + 2 end
            end
            if u.inCharacter then s = s + 6 end
            if u.cheer and not u.inCharacter then s = s + 6 end
            -- 1.1.0: a shouted warning, most of all by a boss; a flat answer
            -- to a why or how; a friend's last words at the door out; and
            -- routine buff requests, which weigh nothing
            if u.shout then
                s = s + 4
                for _, e in ipairs(events) do
                    if (e.kind == "engage" or e.kind == "bosskill") and e.t >= u.t - 60 and e.t <= u.t + 90 then s = s + 2 break end
                end
            end
            if u.qaA then s = s + (u.qaLaugh and 7 or 5) end
            if u.qaQ then s = s + 3 end
            if u.parting then s = s + 4 end
            if u.dying then s = s + 5 end
            if u.goodbye then s = s + 4 end
            if not u.afterFall and not u.shout and u.act ~= "cause" then
                for w in tostring(u.text):lower():gmatch("[%a']+") do
                    if L.buffTalk[w] then u.buffTalk = true s = math.max(0, s - 5) break end
                end
            end
            if u.thread then s = s + (u.threadEdge and 3 or 2) end
            if u.words >= 8 then s = s + 1 end
            if u.answers and u.answers.act ~= "askway" and not THROWAWAY[u.act] then s = s + 1 end
            if u.unanswered then s = s + 1 end
            u.score = s
        elseif u.kind == "chat" and not u.party and not u.throwaway and (u.channel == "Yell" or u.channel == "Say") and M.InCharacter(u.text) then
            -- a passer-by who speaks in character
            u.stranger, u.score = true, u.channel == "Yell" and 6 or 5
        end
    end

    -- someone's trouble, told whole: a voice that gives up was after
    -- something. What it needed, asked and planned in the quarter of an
    -- hour before, what it was told, and how it ended.
    local ARC = { need = true, request = true, plan = true, ask = true, askhave = true }
    local arcs = {}
    for n, u in ipairs(utts) do
        local gives = false
        for _, a in ipairs(u.real or {}) do if a.act == "giveup" then gives = true end end
        if Party(u) and gives then
            local arc = {}
            for k = n - 1, 1, -1 do
                local v = utts[k]
                if u.t - v.t > 900 or #arc >= 7 then break end
                if Party(v) and not v.throwaway then
                    local fits = false
                    if v.who == u.who then
                        for _, a in ipairs(v.real or {}) do if ARC[a.act] then fits = true end end
                    else
                        -- what another voice told her to do, right after her line
                        local before = utts[k - 1]
                        if before and before.who == u.who and v.t - before.tEnd <= 30 and v.act == "tell" and v.main then
                            fits = true
                            v.main.to = v.main.to or u.who
                        end
                    end
                    if fits then table.insert(arc, 1, v) end
                end
            end
            local own = 0
            for _, v in ipairs(arc) do if v.who == u.who then own = own + 1 end end
            if own >= 2 then
                arc[#arc + 1] = u
                for _, v in ipairs(arc) do
                    v.inArc = u
                    if v.answer and not v.answer.throwaway and v.who == u.who then v.answer.inArc = u end
                end
                arcs[#arcs + 1] = arc
            end
        end
    end

    -- the farewell: the thanks of the last minutes
    local farewell = {}
    local endT = events[#events] and events[#events].t or 0
    -- (1.0: in a dungeon, the thanks after its last fight are the
    -- farewell too, when the run went on to hand in errands)
    local lastKill
    for _, k in ipairs(H.kills) do lastKill = math.max(lastKill or 0, tonumber(k.t) or 0) end
    for _, u in ipairs(utts) do
        if Party(u) and (endT - u.t <= 150 or (lastKill and u.t >= lastKill and u.t - lastKill <= 600)) then
            for _, a in ipairs(u.acts) do
                if a.act == "thanks" or a.act == "bye" or (a.act == "praise" and u.throwaway) then
                    table.insert(farewell, u)
                    u.farewell = true
                    break
                end
            end
        end
    end
    -- thanks that only answer a favour are no farewell
    if #farewell < 2 then
        for _, u in ipairs(farewell) do u.farewell = nil end
        farewell = {}
    end

    -- which of them are told: the best first, then what belongs to them
    local dur = tonumber(ns.GetRunDuration and ns.GetRunDuration(adv)) or endT
    local budget = math.max(6, math.min(24, math.floor(dur / 200)))
    local order = {}
    for n, u in ipairs(utts) do if u.score >= SEED and not u.farewell then table.insert(order, n) end end
    table.sort(order, function(a, b)
        if utts[a].score ~= utts[b].score then return utts[a].score > utts[b].score end
        return a < b
    end)
    -- the run in six stretches: none of them takes more than a third
    local span = math.max(1, endT) / 6
    local perStretch, inStretch = math.max(2, math.ceil(budget / 3)), {}
    local taken = 0
    local function Pick(u, why)
        if u.picked or u.throwaway and u.kind == "chat" and not why then return end
        u.picked = why or true
    end
    for _, n in ipairs(order) do
        local u = utts[n]
        if taken >= budget then break end
        local stretch = math.floor(u.t / span)
        local full = (inStretch[stretch] or 0) >= perStretch and not (u.afterFall or u.lastWords)
        if not full then
        if not u.picked then
            taken = taken + 1
            inStretch[stretch] = (inStretch[stretch] or 0) + 1
        end
        Pick(u)
        -- what it answers and what answers it
        if u.answers and not u.answers.throwaway then Pick(u.answers) end
        if u.comeback then Pick(u.comeback) end
        -- the line a quick answer was said to
        local before = utts[n - 1]
        if (u.isBanter or u.isComeback) and before and Party(before) and not before.throwaway and u.t - before.tEnd <= 12 then Pick(before) end
        if u.banter then Pick(u.banter) end
        if u.tooSoon then Pick(u.tooSoon) end
        if u.afterSoon then Pick(u.afterSoon) end
        if u.afterSoon or u.tooSoon then
            -- "famous last words": the quick word of another that follows
            local last = u.tooSoon or u
            local after = utts[last.n + 1]
            if after and Party(after) and after.who ~= last.who and after.t - last.tEnd <= 15 and not after.throwaway and after.words <= 6 then
                after.punchline = true
                Pick(after)
            end
        end
        for d = -2, 2 do
            local v = utts[n + d]
            if v and d ~= 0 and Party(v) and not v.throwaway and math.abs(v.t - u.t) <= 45 and v.score >= 3 then Pick(v) end
        end
        end
    end
    -- the why of a fall is told whole (its best eight)
    for _, grp in ipairs(H.groups) do
        local kept = {}
        for _, u in ipairs(grp.after) do
            if not u.throwaway and (u.score >= 4 or u.isBanter or u.banter) then table.insert(kept, u) end
        end
        table.sort(kept, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.n < b.n end)
        for k = 1, math.min(8, #kept) do Pick(kept[k]) end
        if grp.lastWords then Pick(grp.lastWords) end
    end
    for _, arc in ipairs(arcs) do
        for _, v in ipairs(arc) do
            Pick(v)
            if v.answer and v.answer.inArc then Pick(v.answer) end
        end
    end
    for _, u in ipairs(farewell) do u.picked = "farewell" end

    -- 0.8.3: a marked moment gets its scene: the best lines said in its
    -- span are told beyond the budget (yours first, then the automatic
    -- ones), and each knows its mark (u.mark: "own" or "auto")
    local marks = {}
    for _, e in ipairs(events) do if e.kind == "highlight" then marks[#marks + 1] = e end end
    table.sort(marks, function(a, b)
        if (a.own and 1 or 0) ~= (b.own and 1 or 0) then return a.own and true or false end
        return a.t < b.t
    end)
    for _, e in ipairs(marks) do
        local from = e.fromT or math.max(0, e.t - 30)
        local span = {}
        for _, u in ipairs(utts) do
            if u.t >= from - 2 and u.t <= e.t + 1 and not u.throwaway and u.picked ~= "farewell" and (Party(u) or u.stranger) then
                span[#span + 1] = u
            end
        end
        table.sort(span, function(a, b)
            if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end
            return a.n < b.n
        end)
        for k = 1, math.min(e.own and 4 or 3, #span) do
            local u = span[k]
            Pick(u, "mark")
            if u.mark ~= "own" then u.mark = e.own and "own" or "auto" end
        end
    end

    -- 1.1.0: the party's own goodbye is told in their words
    for _, u in ipairs(utts) do if u.goodbye and not u.picked then Pick(u, "goodbye") end end

    -- 1.1.0: one voice pressing the same need twice within ten minutes
    -- ("we still need a quest" ... "need to get these quest done asap") is
    -- told once: the time it was said after a fall, else the later one
    do
        local lastNeed = {}
        for _, u in ipairs(utts) do
            if u.picked == true and u.kind == "chat" and u.act == "need" and not u.inArc then
                local was = lastNeed[u.who]
                if was and u.t - was.t <= NEED_AGAIN and was.thread and (u.thread or u.afterFall) then
                    if was.afterFall and not u.afterFall then u.picked = nil else was.picked = nil lastNeed[u.who] = u end
                else
                    lastNeed[u.who] = u
                end
            end
        end
    end

    -- 1.1.0 (zero censorship fixes): what belongs to a told line is told
    -- with it, in the speakers' own words:
    --  * the line a "why" or "how" was asked about (u.setupOf);
    --  * what the others said to an answer, each in a word or two
    --    (u.echo: "jholy shit i didnt know" ... "fck", "danm");
    --  * the sorry a line that landed drew at once (u.replyKept: "mb sry").
    for n, u in ipairs(utts) do
        if u.picked and u.picked ~= "farewell" then
            if u.qaSetup then Pick(u.qaSetup, "setup") end
            if u.answers and u.answers.picked and u.answers.question and u.act == "say" and u.who ~= u.answers.who then
                u.reaction = true
                for k = n + 1, math.min(#utts, n + 3) do
                    local v = utts[k]
                    if v.t - u.tEnd > ECHO then break end
                    if Party(v) and v.kind == "chat" and v.who ~= u.who and v.who ~= u.answers.who and not v.throwaway and not v.question
                        and v.words <= 3 and not v.picked then
                        v.echo = u
                        Pick(v, "echo")
                    end
                end
            end
            if (u.inCharacter or u.landed or u.isComeback) and not u.afterFall then
                local v = utts[n + 1]
                if v and v.kind == "chat" and Party(v) and v.who ~= u.who and v.t - u.tEnd <= ECHO and (v.act == "sorry" or v.act == "ownup") and v.words <= 4 and not v.picked then
                    v.replyKept = u
                    Pick(v, "reply")
                end
            end
        end
    end

    -- counts: the same thing happening to the same person
    local C = { cc = {}, ccWhat = {}, way = {}, mana = {}, forgot = {}, lines = {}, deaths = {}, firstDown = {}, landed = {},
        flee = 0, fights = 0, longest = nil, emotes = {}, said = 0 }
    for _, e in ipairs(events) do
        if e.kind == "cc" and e.who and P.Is(e.who) then
            C.cc[e.who] = (C.cc[e.who] or 0) + 1
            C.ccWhat[e.who] = C.ccWhat[e.who] or {}
            C.ccWhat[e.who][e.what] = (C.ccWhat[e.who][e.what] or 0) + 1
        elseif e.kind == "fight" then
            C.fights = C.fights + (e.n or 1)
            C.flee = C.flee + (e.flee or 0)
            if e.dur and (not C.longest or e.dur > C.longest.dur) then C.longest = e end
        end
    end
    for _, d in ipairs(H.deaths) do C.deaths[d.who] = (C.deaths[d.who] or 0) + 1 end
    for _, grp in ipairs(H.groups) do
        local who = grp.deaths[1].who
        C.firstDown[who] = (C.firstDown[who] or 0) + 1
    end
    for _, u in ipairs(utts) do
        if Party(u) then
            C.lines[u.who] = (C.lines[u.who] or 0) + #u.parts
            C.said = C.said + #u.parts
            if u.landed then C.landed[u.who] = (C.landed[u.who] or 0) + 1 end
            for _, a in ipairs(u.acts) do
                if a.act == "askway" then C.way[u.who] = (C.way[u.who] or 0) + 1
                elseif a.act == "mana" then C.mana[u.who] = (C.mana[u.who] or 0) + 1
                elseif a.forgot then table.insert(C.forgot, u) end
            end
        elseif u.kind == "emote" then
            table.insert(C.emotes, u)
        end
    end
    -- the fastest and the slowest boss, when there are three or more
    if #H.kills >= 3 then
        for _, k in ipairs(H.kills) do
            if k.dur and k.dur > 0 then
                if not C.fastest or k.dur < C.fastest.dur then C.fastest = k end
                if not C.slowest or k.dur > C.slowest.dur then C.slowest = k end
            end
        end
        if C.fastest == C.slowest then C.fastest, C.slowest = nil, nil end
    end

    -- a run that met a boss is a dungeon run, also when it began outside;
    -- a dungeon entered in the run's first seconds gives the run its place
    local world, place = adv.kind == "world", adv.instanceName or adv.zone or adv.title
    for _, e in ipairs(events) do
        if e.kind == "engage" or e.kind == "bosskill" then world = false end
    end
    if adv.kind ~= "world" then
        for _, e in ipairs(events) do
            if e.kind == "place" and e.t <= 5 then place = e.place end
            if e.t > 5 then break end
        end
    end

    local read = { adv = adv, events = events, people = P, happened = H, utts = utts, threads = threads, counts = C, farewell = farewell,
        duration = dur, budget = budget, world = world, place = place }
    -- 1.1.0: what friends said to each other, and the verified facts of
    -- each fight (both read the run only; nothing is stored)
    read.apart = apart
    read.exchanges = ns.narratorExchanges and ns.narratorExchanges.Build(read) or {}
    read.combats = ns.narratorCombat and ns.narratorCombat.Build(read) or {}
    return read
end
