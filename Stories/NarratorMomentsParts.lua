-- Retold - NarratorMomentsParts.lua (1.2, split from NarratorMoments.lua)
-- What NarratorMoments.lua reads a run with: the people of the party
-- (People), what was said as utterances (Utterances, Understand), what
-- happened around it (Happened) and the threads of talk (Stem, Threads),
-- with the data they share with M.Read (THROWAWAY, WEIGHT, the time
-- reaches). Moved out of NarratorMoments.lua whole; nothing in it
-- changed. Loads before it. Local only: it reads the saved run.
local _, ns = ...
local S = ns.narratorSpeech

local function FirstName(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end

-- Acts that say nothing by themselves (never told on their own)
local THROWAWAY = { laugh = true, noise = true, agree = true, deny = true, ready = true, thanks = true, greet = true, bye = true,
    back = true, pause = true, praise = true, sorry = true, unsure = true, coming = true }
-- How much an act is worth telling, before what happened around it
local WEIGHT = { tongue = 7, ownup = 6, cause = 4, forgot = 5, giveup = 5, request = 4, need = 3, think = 3, askhave = 3, askmind = 3,
    offer = 2, tell = 2, plan = 2, ask = 1, askway = 1, mana = 1, curse = 0, say = 0, way = 0 }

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
        -- the recorder under a first name only ("Isolde") is the same person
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
    -- "Vessa" -> "Vessa Ashgrove"; any other name stays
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
    -- single words that are a name by themselves ("cobrahn", "perrin")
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
            -- (pass 2c: by the one definition, ns.narrator.KillDur)
            if not e.dur and engaged[e.foe] then e.dur = ns.narrator.KillDur(e, engaged[e.foe].t) end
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

-- what NarratorMoments.lua reads
ns.narratorMomentsParts = { THROWAWAY = THROWAWAY, WEIGHT = WEIGHT, People = People, Utterances = Utterances, Understand = Understand,
    Happened = Happened, Threads = Threads, QA_SETUP = QA_SETUP, DYING = DYING, NEED_AGAIN = NEED_AGAIN, ECHO = ECHO }
