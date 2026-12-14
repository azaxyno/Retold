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

local Parts = ns.narratorMomentsParts   -- NarratorMomentsParts.lua (1.2: the helpers M.Read reads with)
local THROWAWAY, WEIGHT = Parts.THROWAWAY, Parts.WEIGHT
local People, Utterances, Understand, Happened, Threads = Parts.People, Parts.Utterances, Parts.Understand, Parts.Happened, Parts.Threads
local QA_SETUP, DYING, NEED_AGAIN, ECHO = Parts.QA_SETUP, Parts.DYING, Parts.NEED_AGAIN, Parts.ECHO

local M = {}
ns.narratorMoments = M


M.THROWAWAY = THROWAWAY
M.FIRE_LINES = 4      -- lines said by a shared fire told beyond the budget (12 Dec)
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

    -- (12 Dec) a fire shared on the open road gets its scene: the best
    -- lines said while they sat are told beyond the budget (R.Fire)
    local fire = R.Fire and R.Fire(adv, events) or nil
    if fire then
        local span = {}
        for _, u in ipairs(utts) do
            if u.t >= fire.t and u.t <= fire.to and Party(u) and not u.throwaway and u.picked ~= "farewell" then span[#span + 1] = u end
        end
        table.sort(span, function(a, b)
            if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end
            return a.n < b.n
        end)
        -- (sitting down by it is the fire's own sentence, not a deed of its own)
        for _, u in ipairs(utts) do
            if u.kind == "emote" and u.t >= fire.t and u.t <= fire.to and tostring(u.text or ""):lower():find("sits? down") then u.sitByFire = true end
        end
        for k = 1, math.min(M.FIRE_LINES, #span) do
            Pick(span[k], "fire")
            span[k].byFire = true
            if span[k].answer and Party(span[k].answer) then Pick(span[k].answer, "fire") span[k].answer.byFire = true end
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
    -- (pass 2c: "the longest" only when every lord that fell has a span, the
    -- rule Page 2's hardest row keeps too, ns.narrator.HardestLord)
    local allTimed = true
    for _, k in ipairs(H.kills) do if not ((tonumber(k.dur) or 0) > 0) then allTimed = false end end
    if #H.kills >= 3 and allTimed then
        for _, k in ipairs(H.kills) do
            if k.dur and k.dur > 0 then
                if not C.fastest or k.dur < C.fastest.dur then C.fastest = k end
                if not C.slowest or k.dur > C.slowest.dur then C.slowest = k end
            end
        end
        if C.fastest == C.slowest then C.fastest, C.slowest = nil, nil end
        if C.fastest then
            C.fastestDay = true
            for _, f in ipairs(H.fights) do
                if f.dur < C.fastest.dur and not (f.to > (C.fastest.from or 0) and f.from < C.fastest.t) then C.fastestDay = false end
            end
        end
        -- (pass 2d) "of the day" only when no logged fight, trash included, ran longer
        if C.slowest then
            C.slowestDay = true
            for _, f in ipairs(H.fights) do
                if f.dur > C.slowest.dur and not (f.to > (C.slowest.from or 0) and f.from < C.slowest.t) then C.slowestDay = false end
            end
        end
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
    read.fire = fire
    read.exchanges = ns.narratorExchanges and ns.narratorExchanges.Build(read) or {}
    if ns.narratorExchanges and ns.narratorExchanges.CapQuotes then ns.narratorExchanges.CapQuotes(read) end
    read.combats = ns.narratorCombat and ns.narratorCombat.Build(read) or {}
    return read
end
