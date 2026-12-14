-- Retold - NarratorRealize.lua (1.1.0, from NarratorTale.lua)
-- The built-in writer tells the fights and the talk of a run, one
-- moment at a time, into the paragraphs the walk keeps (NarratorTale.lua):
--  * what was said (NarratorTalk.lua), a scene to a paragraph;
--  * a boss, as the story plan weighs it (NarratorPlan.lua): in the
--    spotlight (the way to it, the kill, what the recording itself saw
--    of the fight, what came of it), told plainly, or in a montage (the
--    routine bosses in a row, in one sentence);
--  * a fall of the party: the last thing said before it, who went down
--    in which order, who finished the fight, and the talk about why;
--  * hard words between friends, in the narrator's own words;
--  * a boss that reset, its shout, a close save, a raising.
-- Each is one entry in Tale.WALK. A sentence may carry a mark for the
-- page that tells it short (Tale.FOLLOWS, Tale.MINOR), and a paragraph
-- its rank. Every sentence is worded in NarratorWords.lua and
-- NarratorPlanWords.lua; this file holds no wording and no numbers
-- reach the page (they stay data). Local only.
--
-- 1.2: split by job. This file holds the shared helpers, the emote
-- beats, what was said, the asides, the exchanges; NarratorRealizeFall.lua
-- holds a fall of the party; NarratorRealizeBoss.lua the boss entries.
local _, ns = ...
local Talk = ns.narratorTalk
local People = ns.narratorPeople
local Tale = ns.narratorTale
local Cards = ns.narratorCards
local Exchanges = ns.NARRATOR_BANKS.exchanges     -- Banks/Bank_Exchanges.lua
local WALK = Tale.WALK
local FOLLOWS, MINOR = Tale.FOLLOWS, Tale.MINOR

-- the sentences one telling added after its first lean on it
local function Lean(list, from, to)
    for i = from, to do list[i] = FOLLOWS .. list[i] end
end
-- 1.1.0: a line that only makes sense beside another (the answer to a
-- "why", the "why" after the line it asks about, what the others said to
-- an answer, a sorry) is one piece with it: Page 1 keeps or drops them
-- together. prev is the utterance told just before in this paragraph.
local function DependsOn(u, prev)
    if not prev then return false end
    local on = (u.qaQ and u.qaSetup) or u.qaA or u.echo or u.replyKept or (u.reaction and u.answers) or nil
    -- (a goodbye said back to a goodbye is told with it)
    if u.goodbye and prev.goodbye and u.who ~= prev.who then return true end
    return on ~= nil and (on == prev or (u.echo and prev.echo == u.echo) or (u.qaA and u.qaA.qaSetup == prev))
end
-- (9 Dec, Page 1 balance: a word or two another voice only added to
-- an answer, u.echo, is glued behind Tale.ECHO, so Page 1 may let it go
-- by itself while the line and its answer stay; the book keeps it)
local function Glue(list, n0, added, u)
    if n0 < 1 or added < 1 then return end
    local extra = u and u.echo and not ((u.qaQ and u.qaSetup) or u.qaA or u.replyKept or (u.reaction and u.answers))
    local parts = { list[n0] }
    for i = n0 + 1, n0 + added do parts[#parts + 1] = (extra and Tale.ECHO or "") .. (list[i]:gsub("^[%z\1-\31]+", "")) end
    for i = n0 + added, n0 + 1, -1 do table.remove(list, i) end
    list[n0] = table.concat(parts, " ")
end
-- a paragraph is as heavy as the heaviest moment told in it
local function Weigh(para, m)
    if not m then return end
    local rank = (m.mode == "spotlight" or (m.mode == "with" and m.host)) and 3 or 2
    para.rank = math.max(para.rank or 0, rank)
    para.weight = math.max(para.weight or 0, m.weight or 0)
end

-- 1.1.0: the answer a chant got from the next voice (u.reply, read in
-- NarratorExchanges.lua), right after the chant and leaning on it. Only
-- what the line holds: that it brushed the chant off, and whom it said to
-- fight (a creature word of its own, or a word for a foe the run met).
local function Reply(w, para, u, r)
    local pen, W, P = w.pen, w.W, w.P
    local target = r.kind and ("the " .. r.kind) or nil
    if not target and r.noun then
        -- (the line's own word, spelled the way the run names that foe)
        local stem = r.noun:gsub("s$", "")
        for _, f in ipairs(w.H.fights) do
            for _, foe in ipairs(Tale.Foes(f.foes)) do
                for word in foe.name:gmatch("[%a']+") do
                    if not target and word:lower() == stem then
                        target = P.boss[foe.name] and word or ("the " .. W.Plural(word))
                    end
                end
            end
        end
    end
    if not (r.brush or target) then return end
    local t = pen.Slots(r.who, u.who)
    t.target = target
    local key = (r.brush and target and "both") or (r.brush and "brush") or "target"
    para.s[#para.s + 1] = FOLLOWS .. W.Cap(pen.Raw("talk.reply." .. key .. (P.Pron(u.who) and "" or "Plain"), t))
    if r.hurry then para.s[#para.s + 1] = FOLLOWS .. W.Cap(pen.Raw("talk.reply.hurry", t)) end
    -- (the line is told now: it is not walked again as a line of its own)
    r.u.told, r.u.inReply, r.told = true, true, true
    para.last = math.max(para.last, r.u.tEnd or r.u.t)
    pen.toldAt, pen.toldWho, pen.toldQuote = r.u.tEnd or r.u.t, r.who, false
end

-- =========================================================
-- 1.1.0: an emote exchange told as one beat (a stranger's hiss, the pet,
-- the bite, the party's shouts). Tale.EmoteBeats reads the run; WALK
-- tells each beat. Emotes between the same two within 90 seconds, once
-- each way, are one beat; so is one emote that drew two reactions within
-- 30 seconds. A stranger (not in the party) comes into a beat only when
-- the party's own words answer it, stays unnamed ("a stranger"), and is
-- left out when Options > Recording > Strangers in my books is off
-- (two at most). A short shout right after an emote that is not told
-- is not quoted on its own. Nothing here is recorded: it reads the run.
-- =========================================================
local BEAT_GAP, BEAT_REACH, BEAT_ECHO, MAX_STRANGERS = 90, 30, 20, 2

local function WordsIn(s) return select(2, tostring(s or ""):gsub("[%w']+", "")) end

-- who an emote is aimed at: a party member (full name), the player when
-- it says "you", or a stranger's name; nil when it names nobody
local function EmoteTarget(text, P, actor)
    for _, p in ipairs(P.list) do
        if p.name ~= actor and text:find(p.name, 1, true) then return p.name end
    end
    local pair
    for name in text:gmatch("(%u[%a']+ %u[%a']+)") do
        if not P.Is(name) then pair = name break end
    end
    if pair then return nil, pair end
    local verb = text:match("^%s*%S+") or ""
    local single = text:sub(#verb + 1):match("%f[%a]%u[%a']+")
    if single and not P.Is(single) then return nil, single end
    return nil
end

local function ShoutScore(u)
    local text = tostring(u.text or u.parts and table.concat(u.parts, " ") or "")
    local letters = text:gsub("[^%a]", "")
    local score = math.min(WordsIn(text), 4) * 0.5
    if letters ~= "" and letters == letters:upper() and #letters >= 3 then score = score + 3 end
    if #letters >= 4 then score = score + 1 end
    if text:find("!") then score = score + 1 end
    return score
end

function Tale.EmoteBeats(w)
    local P, events, utts = w.P, w.events, w.utts
    local you = P.you
    local strangersOn = not (ns.Get and ns.Get("bookStrangers") == false)
    local recs = {}
    for _, e in ipairs(events) do
        if e.kind == "emote" and tostring(e.text or "") ~= "" then
            local own = e.own or P.Full(e.who) == you
            local actor = own and you or P.Full(e.who)
            local text = tostring(e.text)
            local rec = { t = e.t, text = text, own = own, actor = actor }
            if P.Is(actor) then
                local who, stranger = EmoteTarget(text, P, actor)
                if who then rec.target = who
                elseif stranger and not text:find("%f[%a]you%f[%A]") then rec.target, rec.stranger = "?" .. stranger, stranger end
            else
                local who = text:find("%f[%a]you%f[%A]") and you or nil
                if not who then who = EmoteTarget(text, P, actor) end
                if who and who ~= actor then rec.target, rec.stranger, rec.strangerActs = who, actor, true end
            end
            if rec.target then
                local a, b = rec.actor, rec.target
                if rec.strangerActs then a = "?" .. a end
                rec.key = (a < b) and (a .. "|" .. b) or (b .. "|" .. a)
                rec.way = (a < b) and 1 or 2
                for _, u in ipairs(utts) do
                    if u.kind == "emote" and u.t == e.t and u.who == actor and not rec.utt then rec.utt = u end
                end
                recs[#recs + 1] = rec
            end
        end
    end
    -- chains: the same two, no more than 90 seconds between
    local open, chains = {}, {}
    for _, r in ipairs(recs) do
        local c = open[r.key]
        if c and r.t - c.last <= BEAT_GAP then
            c.recs[#c.recs + 1] = r
            c.last = r.t
        else
            c = { recs = { r }, first = r.t, last = r.t, key = r.key }
            open[r.key] = c
            chains[#chains + 1] = c
        end
        if r.way == 1 then c.one = true else c.two = true end
        if r.stranger then c.stranger = true end
    end
    local shouts = {}
    for _, u in ipairs(utts) do
        if u.kind == "chat" and P.Is(u.who) and WordsIn(u.text or (u.parts and u.parts[1])) <= 12 then shouts[#shouts + 1] = u end
    end
    local beats, strangerBeats = {}, 0
    for _, c in ipairs(chains) do
        local near = {}
        for _, u in ipairs(shouts) do
            if not u.inBeat and u.t >= c.first and u.t <= c.last + BEAT_REACH then near[#near + 1] = u end
        end
        local both = c.one and c.two
        local fits
        if c.stranger then
            fits = strangersOn and strangerBeats < MAX_STRANGERS and #near >= 1 and (both or #near >= 2)
        else
            fits = both or #near >= 2
        end
        if fits then
            if c.stranger then strangerBeats = strangerBeats + 1 end
            local picks = {}
            for _, u in ipairs(near) do picks[#picks + 1] = u end
            table.sort(picks, function(a, b)
                local sa, sb = ShoutScore(a), ShoutScore(b)
                if sa ~= sb then return sa > sb end
                return a.t < b.t
            end)
            while #picks > 2 do table.remove(picks) end
            table.sort(picks, function(a, b) return a.t < b.t end)
            local beat = { t = c.first, last = c.last, stranger = c.stranger, recs = {}, shouts = picks }
            for i, r in ipairs(c.recs) do
                if i <= 4 then beat.recs[#beat.recs + 1] = r end
                if r.utt then r.utt.inBeat = true end
            end
            for _, u in ipairs(near) do u.inBeat = true end
            beats[#beats + 1] = beat
        end
    end
    -- a short shout right after an emote waits for that emote to be told
    local emotes = {}
    for _, r in ipairs(recs) do emotes[#emotes + 1] = { t = r.t, ref = r.utt or r } end
    for _, u in ipairs(utts) do
        if u.kind == "emote" and P.Is(u.who) and not u.inBeat then
            local known = false
            for _, e in ipairs(emotes) do if e.ref == u then known = true break end end
            if not known then emotes[#emotes + 1] = { t = u.t, ref = u } end
        end
    end
    table.sort(emotes, function(a, b) return a.t < b.t end)
    for _, u in ipairs(shouts) do
        if not u.inBeat and WordsIn(u.text or (u.parts and u.parts[1])) <= 3 then
            local from
            for _, e in ipairs(emotes) do
                if e.t <= u.t and u.t - e.t <= BEAT_ECHO then from = e.ref end
            end
            if from then u.reactTo = from end
        end
    end
    return beats
end

function WALK.emotebeat(w, b)
    local pen, W, P = w.pen, w.W, w.P
    local para = w.Into({ talk = true }, b.t, 75) or w.Open("talk", b.t)
    local n0 = #para.s
    local introduced, prev, prevActor, prevTail = false, nil, nil, false
    local function Stranger()
        local word = pen.Raw(introduced and "beat.stranger.next" or "beat.stranger.first")
        introduced = true
        return word
    end
    for _, r in ipairs(b.recs) do
        local deed = Talk.EmoteDeed(r.text, r.own, r.actor, pen)
        if deed then
            if r.stranger and not r.strangerActs then
                local a, z = deed:find(r.stranger, 1, true)
                if a then deed = deed:sub(1, a - 1) .. Stranger() .. deed:sub(z + 1) end
            end
            local sound = W.EmoteTail(r.text)
            if prev and prevActor == r.actor and not prevTail then
                para.s[#para.s] = para.s[#para.s]:gsub("%.$", "") .. pen.Raw("beat.joined", { deed = deed })
            else
                local who = r.strangerActs and Stranger() or pen.Subject(r.actor)
                para.s[#para.s + 1] = W.Cap(pen.Raw("say.emote", { S = who, deed = deed }))
            end
            if sound then para.s[#para.s + 1] = sound end
            prev, prevActor, prevTail = true, r.actor, sound ~= nil
            r.told = true
            if r.utt then r.utt.told = true end
            pen.toldAt, pen.toldWho, pen.toldQuote = r.t, r.actor, false
        end
    end
    para.us = para.us or {}
    for _, u in ipairs(b.shouts) do
        if not u.told then
            local q = Talk.QuoteOf(u.text or u.parts[1], pen, true)
            if q then
                local raw = tostring(u.text or u.parts[1])
                local p = raw:match("[!%?]+%s*$") and raw:match("([!%?]+)%s*$") or ","
                q = q:gsub("[%.!%?,]+$", "")
                local cry = raw:find("!") or (raw:upper() == raw and raw:find("%a%a%a"))
                local line = pen.Raw("beat.shout", { q = q, p = p, S = pen.Subject(u.who),
                    verb = pen.Raw(cry and "verb.cry" or "verb.said") })
                para.s[#para.s + 1] = line
                u.told = true
                pen.toldAt, pen.toldWho, pen.toldQuote = u.tEnd or u.t, u.who, true
                para.us[#para.us + 1] = u
            end
        end
    end
    para.last = math.max(para.last, b.last)
    if #para.s > n0 + 1 then Lean(para.s, n0 + 2, #para.s) end
end

-- =========================================================
-- One thing said
-- =========================================================
function WALK.say(w, u)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    if u.inReply or u.inBeat or u.sitByFire then return end
    -- (1.1.0: a short shout right after an emote that was not told
    -- is not quoted on its own)
    if u.reactTo and not u.reactTo.told and not u.inArc then return end
    -- 1.0: banter is told as a joke between friends, never quoted
    if u.meme then
        local para = w.Into({ talk = true }, u.t, 75) or w.Open("talk", u.t)
        local key = (u.at and u.playedAlong and "talk.banterAlong") or (u.at and "talk.banterAt") or "talk.banter"
        local s = pen.Raw(key, { who = pen.Name(u.who), to = u.at and pen.Name(u.at) })
        if u.landed then s = s .. " " .. pen.Raw("talk.banterLaugh") end
        w.Put(s)
        u.told = true
        para.last = math.max(para.last, u.tEnd or u.t)
        para.us = para.us or {}
        para.us[#para.us + 1] = u
        return
    end
    if u.playAlong then return end
    -- a sorry that follows no fall is small talk
    -- (0.8.3: unless it fits who they are, NarratorPeople.lua)
    if u.act == "ownup" and not u.afterFall and not u.landed and not u.inArc and not u.forPeople then return end
    -- 1.0: an emote to or from a stranger is no line of its own (a
    -- stranger who mattered gets one line, NarratorRoad.lua)
    if u.kind == "emote" and (not P.Is(u.who) or (u.own and w.Stranger(u.text))) then return end
    local cur = w.cur
    if u.kind == "emote" then
        -- a deed at nobody ("cheered") is told only right after something
        local deed = W.Emote(u.text, u.own)
        if not deed then return end
        if not deed:find("%s") and not (cur and cur.kind ~= "fall" and u.t - cur.last <= 45) then return end
    end
    -- (1.3, pass 2b) a line said on its own is told tied to its beat, or
    -- not in the prose (NarratorStitch.lua; the chronicler only)
    local lone = ns.narratorStitch.LoneLine(w, u)
    local para = (lone and lone.lead and w.Into({ talk = true, boss = true, fall = true, misc = true }, u.t, 60))
        or w.Into({ talk = true }, u.t, 75) or w.Into({ misc = true }, u.t, 45)
    local later
    if not para then
        local gap = cur and cur.kind == "talk" and (u.t - cur.last) or nil
        para = w.Open("talk", u.t)
        local n, foes = w.Stretch(u.t, false)
        if n >= 2 and w.BossSoon(u.t, 100) then
            -- the way to a boss, told before what was said at its door
            n, foes = w.Stretch(u.t, true)
            w.Put(pen.Raw(foes and "stretch.near" or "stretch.nearPlain", { fights = W.Fights(n), foes = foes }), MINOR)
        elseif n >= 6 and u.kind == "chat" then
            n, foes = w.Stretch(u.t, true)
            if w.solo then w.Put(pen.Raw("stretch.solo", { fights = W.Fights(n), foes = foes, who = pen.Name(w.you) }))
            else w.Put(pen.Raw(foes and "stretch.own" or "stretch.ownPlain", { fights = W.Fights(n), foes = foes })) end
        elseif gap and gap >= 90 then
            later = gap
        elseif pen.toldWho == u.who and pen.toldAt and u.t - pen.toldAt >= 90 and u.t - pen.toldAt <= 1800 then
            -- the same voice again, after a while
            later = u.t - pen.toldAt
        end
    end
    if u.kind == "emote" or (lone and lone.lead) then later = nil end
    local o = { later = later, near = #para.s > 0, after = st.wanted[u.who] and (u.t - st.wanted[u.who]) <= 900,
        must = (u.inArc or u.byFire) and true or nil, quote = u.byFire or nil }
    local lastTongue = w.lastTongue
    if u.kind == "chat" and lastTongue and u.t - lastTongue.t <= 90 then
        if u.tongue and u.tongue.lang == lastTongue.lang and u.who ~= lastTongue.who then o.sameTongue = true
        elseif not u.tongue and u.who == lastTongue.who and u.t - lastTongue.t <= 45 then o.plain = true end
    end
    -- "he'll be up ahead": whom a line that opens on he, she or it means
    local opens = tostring(u.text):lower():match("^%s*([%a']+)")
    if opens and (opens:find("^he") or opens:find("^she") or opens:find("^it")) and #opens <= 6 and not u.afterSoon and not u.tooSoon then
        o.about = w.About(u)
    end
    -- (1.1.0: one who had left the party speaks alone: the party's
    -- breaking up is told first, in the order it happened)
    if u.parting and not st.partedTold and Tale.Parted(w, u.t) then
        st.partedTold = true
        para.s[#para.s + 1] = MINOR .. W.Cap(pen.Raw("end.strangersGo"))
        pen.NewPara()
    end
    local n0 = #para.s
    local added, gem = Talk.Tell(u, pen, para.s, o)
    if added > 0 and lone and pen.said then
        if lone.lead then
            para.s[n0 + 1] = ns.narratorStitch.Led(para.s[n0 + 1], lone.lead)
        else
            -- (nothing to tie it to: the card and the Full Log keep it)
            for i = #para.s, n0 + 1, -1 do table.remove(para.s, i) end
            w.st.untied = (w.st.untied or 0) + 1
            return
        end
    end
    if added > 0 then
        Lean(para.s, n0 + 2, n0 + added)
        -- (a line of an exchange the plan put in the spotlight)
        Weigh(para, w.plan and w.plan.uttSpot[u])
        -- (0.8.3: a line about who they are that waited for this)
        local early = People.Before(pen, u.who)
        if early then table.insert(para.s, n0 + 1, MINOR .. early)
        elseif u.forPeople and People.LeadIn then
            -- (1.1.0: a friend's moment the people let in may open on what
            -- the two are to each other; only before a sentence that opens
            -- on the name or on the quote itself)
            local first = para.s[n0 + 1]
            local name = tostring(pen.Name(u.who) or "")
            if type(first) == "string" and first:byte(1) and first:byte(1) > 31
                and (first:sub(1, 1) == '"' or (name ~= "" and first:sub(1, #name) == name)) then
                local lead = People.LeadIn(pen, u.who, People.MomentOf(u))
                if lead then para.s[n0 + 1] = lead .. " " .. first end
            end
        end
        u.told = true
        para.last = math.max(para.last, u.tEnd or u.t)
        para.us = para.us or {}
        if #para.s == n0 + added and (DependsOn(u, para.us[#para.us])
            or (para.voiceIdx == n0 and para.voiceWho ~= u.who and pen.said and (u.inCharacter or u.landed or u.isComeback))) then
            Glue(para.s, n0, added, u)
        end
        para.us[#para.us + 1] = u
        para.arc = u.inArc or para.arc
        if gem then para.gems[#para.gems + 1] = { text = gem, u = u } end
        if u.act == "request" or u.act == "need" or u.act == "ask" or u.act == "askhave" or u.act == "plan" then st.wanted[u.who] = u.t end
        if u.tongue then w.lastTongue = { lang = u.tongue.lang, who = u.who, t = u.tEnd or u.t } end
        -- (1.1.0: the words a quote stands in open what was really said;
        -- a chant's answer follows it in the narrator's words, unless that
        -- line is one the tale quotes for its own sake: it landed, or was
        -- said in character or in another tongue)
        local said = pen.said
        if said then Cards.Note(pen, said, u.cheer and "chant" or "quote", u) end
        -- (phase 5: a line someone really said, in their own words, is
        -- what Page 1 keeps longest, whatever its length)
        if said then para.soul = true end
        local r = u.reply
        if r and said and not r.u.told and not (r.u.landed or r.u.inCharacter or r.u.tongue) then Reply(w, para, u, r) end
        local beat = People.Beat(pen, u.who, People.MomentOf(u))
        if beat then para.s[#para.s + 1] = MINOR .. beat end
    end
end

-- =========================================================
-- 1.1.0: hard words between friends (an exchange the plan weighed, none
-- of whose lines the tale tells): who had them and, when the lines say
-- so, over what, in the narrator's own words. What was said at the
-- table is never quoted. Then what the log shows came of it.
-- =========================================================
-- what an exchange is known to be, for the bank (Exchanges.Facts)
local function ExFacts(w, ex)
    local times = {}
    for _, e in ipairs(w.H.engages or {}) do times[#times + 1] = e.t end
    return Exchanges.Facts(ex, w.world, times)
end

-- (phase 4) one plain sentence for talk of another kind: a plan made,
-- the way argued over, shouting in a bad moment, a cheer, jokes. Who
-- talked and what kind of talk it was; never what was said.
function WALK.aside(w, ex)
    local pen, W, st = w.pen, w.W, w.st
    if st.exTold[ex] then return end
    for _, u in ipairs(ex.utts) do if u.told or (w.pen.stage and w.pen.stage.of[u]) then return end end
    local names, voices = {}, ex.voices or ex.speakers or {}
    for i = 1, math.min(3, #voices) do names[i] = pen.Name(voices[i]) end
    if #names < 2 then return end
    local f = ExFacts(w, ex)
    local intent = tostring(ex.intent or "discussion")
    local slots = { who = W.List(names), a = "\5", z = "\6" }
    local lastKill
    for _, k in ipairs(w.H.kills) do if k.t <= ex.t and ex.t - k.t <= Exchanges.AFTER then lastKill = k end end
    if lastKill then slots.foe = pen.Boss(lastKill.foe) else f["after:bosskill"] = nil end
    -- (1.1.0: talk of how to fight is told only beside something that
    -- happened: a wipe, a find, a lord fallen or waiting. "There was talk
    -- of how to fight" with nothing behind it says nothing, and is left out)
    local s = (f["after:wipe"] and pen.Bank("exchanges", intent .. ".after:wipe", f, slots))
        or (f["after:loot"] and pen.Bank("exchanges", intent .. ".after:loot", f, slots))
        or (f["after:bosskill"] and pen.Bank("exchanges", intent .. ".after:bosskill", f, slots))
        or (f["before:boss"] and pen.Bank("exchanges", intent .. ".before:boss", f, slots))
        or (intent ~= "strategy" and intent ~= "discussion" and pen.Bank("exchanges", intent, f, slots))
    if not s then return end
    st.exTold[ex] = true
    local para = w.Into({ talk = true, boss = true, fall = true, misc = true }, ex.t, 75) or w.Open("talk", ex.t)
    Cards.Note(pen, s:match("\5(.-)\6"), "words", nil, ex)
    w.Put(s:gsub("[\5\6]", ""), MINOR)
    para.last = math.max(para.last, ex.tEnd or ex.t)
end

-- (1.1.0) what one voice kept doing through the run, in one sentence at
-- its last line, so a later line of the answer has its setup
function WALK.voice(w, th)
    local pen, st = w.pen, w.st
    st.voiceTold = st.voiceTold or {}
    if st.voiceTold[th.kind .. "\1" .. tostring(th.who)] then return end
    local s = pen.Bank("exchanges", "voice." .. th.kind, { ["voice:" .. th.kind] = true }, { S = pen.Name(th.who) })
    if not s then return end
    st.voiceTold[th.kind .. "\1" .. tostring(th.who)] = true
    -- (an order-giver is told beside the orders, at the last one, not back at the first
    -- line of the night: the telling then sits next to what it speaks of)
    local at = (not th.answered and th.kind ~= "leading" and tonumber(th.from)) or th.t
    -- (1.3, pass 2b) the lines it sums up are staged: the block shows them
    for _, blk in ipairs(pen.stage and pen.stage.blocks or {}) do
        if at >= blk.t - 5 and at <= (blk.tEnd or blk.t) + 5 then return end
    end
    local para = w.Into({ talk = true, boss = true, fall = true, misc = true }, at, 75) or w.Open("talk", at)
    Weigh(para, { mode = "normal", weight = ns.narratorPlan.WEIGHT.voice })
    para.soul = true
    w.Put(s)
    -- (the line it sets up, when it is told next, is one piece with it)
    para.voiceIdx, para.voiceWho = #para.s, th.who
    para.last = math.max(para.last, at)
end

-- (1.1.0) after a wipe: the way back the recorder logged for the player,
-- one sentence. 1.2 (readability phase 3): real over invented. The way is
-- the player's own unless the fall took every member and nobody was
-- raised before they were in again (Plan.WayBack's `all`): then "their
-- spirits woke" in the first outer place logged. "Long" only when it
-- took Plan.WAYBACK_LONG or more. WALK.fall tells it right after the
-- fall it follows; here only a way back no fall has told.
local function WayBackLine(w, wb)
    local pen, W = w.pen, w.W
    local facts = { wayback = true, ["wayback:their"] = wb.all or nil, ["wayback:long"] = wb.long or nil }
    local group = "wayback" .. (wb.all and ".their" or "") .. (wb.long and ".long" or "")
    return pen.Bank("exchanges", group, facts, { S = pen.Name(w.you), place = W.Place(wb.place), first = W.Place(wb.first or wb.place) })
end
function WALK.wayback(w, wb)
    if w.st.wbTold then return end
    local s = WayBackLine(w, wb)
    if not s then return end
    w.st.wbTold = true
    local para = w.Into({ talk = true, boss = true, fall = true, misc = true }, wb.t, 90) or w.Open("talk", wb.t)
    w.Put(s, MINOR)
    para.last = math.max(para.last, wb.t)
end

function WALK.exchange(w, m)
    local pen, W, P, st = w.pen, w.W, w.P, w.st
    local ex = m.ref
    if st.exTold[ex] then return end
    for _, u in ipairs(ex.utts) do if u.told or (w.pen.stage and w.pen.stage.of[u]) then return end end
    st.exTold[ex] = true
    local para = w.Into({ talk = true }, ex.t, 75) or w.Open("talk", ex.t)
    Weigh(para, m)
    local names = {}
    for i = 1, math.min(3, #(ex.voices or {})) do names[i] = pen.Name(ex.voices[i]) end
    if #names < 2 then return end
    -- (phase 4: worded from Banks/Bank_Exchanges.lua by what the
    -- exchange is known to be; "argued" only for a dispute)
    local f = ExFacts(w, ex)
    f.friction = true
    -- right after a boss it is told as what followed
    local lead, lastKill = "", nil
    for _, k in ipairs(w.H.kills) do if k.t <= ex.t and ex.t - k.t <= 240 then lastKill = k end end
    if lastKill then
        f["after:bosskill"] = true
        lead = pen.Bank("exchanges", "lead.after:bosskill", f, { foe = pen.Boss(lastKill.foe) }) or ""
    elseif f["after:wipe"] then lead = pen.Bank("exchanges", "lead.after:wipe", f) or ""
    elseif f["before:boss"] then lead = pen.Bank("exchanges", "lead.before:boss", f) or "" end
    -- (the words between {a} and {z} open the lines themselves on Page 1)
    local slots = { who = W.List(names), topic = "", a = "\5", z = "\6" }
    local words = ex.topic and pen.Raw("talk.topic." .. ex.topic) or ""
    local s
    if f["intent:dispute"] then
        slots.topic = words
        s = pen.Bank("exchanges", "dispute", f, slots)
    else
        s = pen.Bank("exchanges", "friction." .. tostring(ex.topic), f, slots)
        if not s then
            slots.topic = words
            s = pen.Bank("exchanges", "friction", f, slots)
        end
    end
    Cards.Note(pen, s:match("\5(.-)\6"), "words", nil, ex)
    s = s:gsub("[\5\6]", "")
    para.soul = true
    w.Put(lead ~= "" and (lead .. W.Small(s)) or s)
    -- what came of it: one of them left, or they went on (a boss fell after it)
    local tEnd = ex.tEnd or ex.t
    local gone, went = nil, false
    for _, e in ipairs(w.events) do
        if e.t > tEnd then
            if e.kind == "party" and not e.joined and e.who and e.t - tEnd <= 300 then
                for _, v in ipairs(ex.voices) do if P.Full(e.who) == P.Full(v) then gone = gone or e end end
            elseif e.kind == "bosskill" then
                went = true
            end
        end
    end
    if gone and w.st.swapTold and w.st.swapTold[P.Full(gone.who)] then gone = nil end
    if gone then
        w.st.swapTold = w.st.swapTold or {}
        w.st.swapTold[P.Full(gone.who)] = true
        w.Put(pen.Raw("talk.frictionLeft", { who = pen.Name(P.Full(gone.who)) }), FOLLOWS)
    elseif went then w.Put(pen.Raw("talk.frictionOn"), FOLLOWS) end
    para.last = math.max(para.last, tEnd)
end

-- shared with NarratorRealizeFall.lua and NarratorRealizeBoss.lua
ns.narratorRealize = { Lean = Lean, DependsOn = DependsOn, Glue = Glue, Weigh = Weigh, WayBackLine = WayBackLine }
