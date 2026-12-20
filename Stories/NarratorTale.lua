-- Retold - NarratorTale.lua (0.8.3; 1.1.0: the walk, split by job)
-- The built-in writer lays out the tale of a run. From the reading of
-- NarratorMoments.lua and the story plan of NarratorPlan.lua it puts
-- everything worth telling in the order it happened and walks it, one
-- moment at a time:
--  * this file gathers the moments, keeps the page being written (the
--    paragraphs, the fights not yet told, the place waiting to be
--    named), tidies the paragraphs and writes the ending;
--  * NarratorRealize.lua tells the fights and the talk (a boss in the
--    spotlight or in a montage, a fall of the party, what was said);
--  * NarratorRealizeRoad.lua tells the quieter things (errands, places,
--    finds, steps, notes, marks, pictures).
-- Each kind of moment is one entry in Tale.WALK. NarratorChapters.lua
-- then cuts the paragraphs into the plan's acts.
-- Every sentence is worded in NarratorWords.lua; this file holds no
-- wording and no numbers reach the page (they stay data). Local only.
local _, ns = ...
local S = ns.narratorSpeech
local Stakes = ns.narratorStakes
local Road = ns.narratorRoad

local Tale = {}
ns.narratorTale = Tale

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function Bare(item) return (tostring(item or ""):gsub("^%[", ""):gsub("%]$", "")) end
Tale.Bare = Bare
function Tale.Item(name)
    name = Bare(name)
    return "[item: " .. name .. " = " .. name .. "]"
end

-- 1.1.0: what a sentence is to the page that tells the run short (Page
-- 1, NarratorScenes.lua). A sentence with no mark is the heart of its
-- paragraph; FOLLOWS leans on the sentence before it (it is never told
-- without it); MINOR stands alone and is the first to go. The marks
-- travel with the sentence and never reach a page (Tale.Unmark).
-- CUT stands before every sentence of a paragraph as the book is put
-- together (Narrator.lua), so Page 1 takes the book's own sentences
-- whole, never cut by guessing at full stops.
Tale.FOLLOWS, Tale.MINOR, Tale.CUT = "\2", "\3", "\4"
-- (phase 3 wrap-up) Tale.FILL: a sentence of the run's mechanics (a
-- routine boss in a row, a bridge to the next room, who someone is, a
-- find, an errand in a delve). The book keeps it; Page 1 lets it go first.
Tale.FILL = "\7"
-- (seconds: a friend down to the same foes this soon after another's fall
-- is the same trouble going on, "fall.too")
Tale.FALL_TOO = 300
-- (9 Dec) Tale.ECHO: inside one glued sentence, before a word or two
-- another voice only added (NarratorRealize.lua Glue); Page 1 may let
-- that part go by itself.
Tale.ECHO = "\14"
-- (12 Dec, item 170/171) tags at the end of a sentence, for Page 1 only:
-- Tale.KEEP holds it as long as anything is held (a lord that must be
-- named, a wipe wall); Tale.KEEPFALL holds a friend's fall to a lord;
-- "\17n\17" marks it as the sentence a later one refers back to, and
-- "\18n\18" (anywhere earlier on the page) or "\19n\19" (in the same
-- scene) as one that refers back to it: "fell again", "the same way".
Tale.KEEP, Tale.KEEPFALL, Tale.KEEPLEFT = "\15", "\16", "\21"
-- (12 Dec) Tale.KEEPLEFT: the lord still on its feet when they left; it lets go after every other held line
-- (1.2) Tale.NOINTRO: a sentence nobody is introduced in (a fall of the
-- party: People.Introduce puts the few words before it instead)
Tale.NOINTRO = "\22"
-- ("\20words\20": the sentence as Page 1 tells it when it is told shorter
-- there than in the book: a whole party's fall, counted past two names)
function Tale.Tag(s, keep, anchor, need, here, alt)
    if not s or s == "" then return s end
    return s .. (keep or "") .. (anchor and ("\17" .. anchor .. "\17") or "")
        .. (need and ((here and "\19" or "\18") .. need .. (here and "\19" or "\18")) or "")
        .. (alt and alt ~= "" and ("\20" .. alt .. "\20") or "")
end
-- the sentence without its tags, and what they say
function Tale.ReadTags(s)
    s = tostring(s or "")
    local alt = s:match("\20(.-)\20")
    s = s:gsub("\20.-\20", "")
    local keep = (s:find("\15", 1, true) and "keep") or (s:find("\16", 1, true) and "fall") or (s:find("\21", 1, true) and "left") or nil
    local anchor = tonumber(s:match("\17(%d+)\17"))
    local need, here = tonumber(s:match("\18(%d+)\18")), nil
    if not need then need = tonumber(s:match("\19(%d+)\19")) here = need ~= nil end
    s = s:gsub("[\17\18\19]%d+[\17\18\19]", ""):gsub("[\15\16\21\22]", "")
    return s, keep, anchor, need, here, alt
end
function Tale.Unmark(s) return (tostring(s or ""):gsub("\20.-\20", ""):gsub("[\17\18\19]%d+[\17\18\19]", ""):gsub("[\2\3\4\7\14\15\16\21\22\26]", "")) end

-- (19 Dec) The last wash before the tale's words go on a page. The game
-- draws an empty box for a byte or mark its book faces have no letter for:
-- the tale's own markers (a level block's "\2B<k>\3" and the rest), other
-- control bytes, zero-width marks, broken UTF-8, and typographic dashes,
-- quotes and dots (they become their plain ASCII twins). No word changes:
-- a player's line keeps every letter it was typed with.
local ZERO_WIDTH = { ["\226\128\139"] = true, ["\226\128\140"] = true, ["\226\128\141"] = true, ["\226\128\142"] = true,
    ["\226\128\143"] = true, ["\226\128\168"] = true, ["\226\128\169"] = true, ["\239\187\191"] = true }
local function WholeUtf8(s)
    local out, i, n = {}, 1, #s
    while i <= n do
        local c = s:byte(i)
        local len = (c < 128 and 1) or (c >= 194 and c <= 223 and 2) or (c >= 224 and c <= 239 and 3) or (c >= 240 and c <= 244 and 4) or 0
        local ok = len > 0 and i + len - 1 <= n
        for k = 1, len - 1 do
            local b = ok and s:byte(i + k)
            if not (b and b >= 128 and b <= 191) then ok = false break end
        end
        if ok then
            local seq = s:sub(i, i + len - 1)
            if not ZERO_WIDTH[seq] then out[#out + 1] = seq end
            i = i + len
        else
            i = i + 1          -- (a stray byte: dropped)
        end
    end
    return table.concat(out)
end
function Tale.InkSafe(text)
    if type(text) ~= "string" then return text end
    if not text:find("[%z\1-\9\11-\31\128-\255]") then return text end
    local s = text:gsub("%s*\2B%d+\3%s*", " ")
    s = Tale.Unmark(s):gsub("[%z\1-\9\11-\31]", "")
    if ns.NormalizeGlyphs then s = ns.NormalizeGlyphs(s) end
    if s:find("[\128-\255]") then s = WholeUtf8(s) end
    return s
end

-- (12 Dec) how many of the party came in only in the middle of the run,
-- in a friend's place: not counted among the ones who went in (Page 1's
-- opening and Page 2's count, Narrator.lua and TaleBuild.lua). Full turns
-- a name of the log into the party's own full name.
function Tale.LateJoiners(events, Full, names, you)
    -- (only one who came in a friend's place: someone had left before them;
    -- friends met on the way are the party the opening counts)
    local first, late, left = {}, 0, false
    for _, e in ipairs(events or {}) do
        local who = e.kind == "party" and e.who and Full(e.who)
        if who and first[who] == nil then first[who] = e.joined and e.t > 120 and left end
        if who and not e.joined and e.t > 120 then left = true end
    end
    local who = {}
    for _, n in ipairs(names) do if first[n] and n ~= you then late = late + 1 who[n] = true end end
    if #names - late < 2 then late, who = 0, {} end
    -- (1.2: and who they are, by full name)
    return late, who
end

-- 1.0: a quest's thing inside a sentence: "the sea turtle remains",
-- "crawler legs" (a name of someone's own keeps its capitals:
-- "Tharnariun's Hope", "the Book of Ur"); it/them to match
function Tale.Thing(W, name, n)
    name = Bare(name)
    -- (1.1.0: one thing keeps the capitals the game gives it, "the
    -- Lorgalis Manuscript": a name in it stays a name. Many of a kind
    -- are common things, "wolf pelts")
    if (n or 1) > 1 and not (name:find("'s") or name:find(" of %u")) then name = name:lower() end
    if (n or 1) > 1 then
        local many = W.Plural(name)
        return many, "them"
    end
    local plural = name:find("[^s]s$") ~= nil
    return W.The(name), plural and "them" or "it"
end

-- "2 Ragged Timber Wolf, 9 Ragged Young Wolf" -> { { name, n }, ... }
local function Foes(s)
    local out = {}
    for part in tostring(s or ""):gmatch("[^,]+") do
        part = Trim(part)
        local n, name = part:match("^(%d+)x?%s+(.+)$")
        name = name or part
        if name ~= "" and name ~= "unknown foes" and name ~= "foes" then out[#out + 1] = { name = name, n = tonumber(n) or 1 } end
    end
    return out
end
Tale.Foes = Foes

-- What an NPC said, fit to print: a sentence or two, no stage directions
function Tale.NpcWords(text, max)
    text = Trim(ns.StripColors and ns.StripColors(tostring(text or "")) or tostring(text or ""))
    if text == "" or text:find("[<>|%[%]]") then return nil end
    local out = ""
    for sentence in text:gmatch("[^%.!%?]+[%.!%?]+") do
        local try = out == "" and Trim(sentence) or (out .. " " .. Trim(sentence))
        if #try > (max or 120) then break end
        out = try
    end
    if out == "" and #text <= (max or 120) then out = text end
    if #out < 12 or select(2, out:gsub("%S+", "")) < 3 then return nil end
    return out
end

-- "Blackfathom Sea Witches and Myrmidons": two names that open on the
-- same words share them (1.0: all of them, "Dark Iron Tunnelers and
-- Sappers", never "and Iron Sappers")
function Tale.Pair(names)
    if #names == 2 then
        local a, b = {}, {}
        for w in names[1]:gmatch("%S+") do a[#a + 1] = w end
        for w in names[2]:gmatch("%S+") do b[#b + 1] = w end
        local same = 0
        while same < #a - 1 and same < #b - 1 and a[same + 1] == b[same + 1] do same = same + 1 end
        if same > 0 then names[2] = table.concat(b, " ", same + 1) end
    end
    return names
end

-- 1.0: a dungeon's run that began outside with the party: { t = when
-- they went in, where = where they gathered, joins = {} }, else nil
function Tale.Gathered(read)
    if read.world then return nil end
    local events = read.events
    local function Norm(x) return (tostring(x or ""):lower():gsub("%s+%-%s+.*$", ""):gsub("^the%s+", "")) end
    local began = events[1] and events[1].kind == "begin" and events[1].place
    local here = Norm(read.place)
    if not began or Norm(began) == here then return nil end
    for _, e in ipairs(events) do
        if (e.kind == "place" and Norm(e.place) == here) or e.kind == "engage" or e.kind == "fight" or e.kind == "bosskill" then
            if e.t >= 60 then return { t = e.t, where = tostring(began):match("%s%-%s(.+)$") or began, joins = {} } end
            return nil
        end
    end
    return nil
end

-- =========================================================
-- The walk: what the tellers share while the tale is laid out. `w`
-- holds the run (read, pen, plan), the paragraphs written so far
-- (w.blocks, w.cur the one being written) and what has been told
-- (w.st). A paragraph is { kind, s = { sentences }, t, last, gems =
-- { short quotes }, foe, wipe, place, shot } and, from the plan, rank
-- (3 a spotlight, 2 told plainly, 1 in passing), weight (its moment's)
-- and at (the moment it is about, when that is later than its start).
-- =========================================================
local function NewWalk(read, pen, plan)
    local W, P = pen.W, read.people
    local events, utts = read.events, read.utts
    local you = P.you
    local w = { read = read, pen = pen, plan = plan, W = W, P = P, H = read.happened, C = read.counts, events = events, utts = utts,
        world = read.world, solo = #P.list <= 1, you = you, blocks = {}, fightMark = -1,
        engaged = {}, yelled = {}, fellBefore = {},
        -- 1.0: the people of the world quoted in a book, in all (bosses aside)
        -- 1.0.1: quests stay short: at most two quest-givers quoted per book
        QUOTES_MAX = 2 }
    local st = { wanted = {}, npcQuotes = 0, thanksQuotes = 0, errands = 0, killed = {}, fell = {}, quoted = {}, visits = {}, foughtTold = {},
        exTold = {}, petTold = {}, actTold = {} }
    w.st = st
    -- the place as a sentence names it: a dungeon the game names without
    -- its article takes it from the places list ("the Deadmines")
    w.placeName = read.place or "the road"
    for _, p in ipairs(type(read.adv.places) == "table" and read.adv.places or {}) do
        if p == "The " .. tostring(w.placeName) then w.placeName = p break end
    end
    -- (the place the run began in counts as seen: coming back is "back to")
    local startAt = tostring(read.adv and read.adv.zone or ""):match(" %- (.+)$")
    if startAt then st.visits[startAt], st.toldPlace = 1, startAt end

    -- who of the party was there at a moment (joins and leaves)
    local away = {}
    for _, e in ipairs(events) do
        if e.kind == "party" and e.who then
            local who = P.Full(e.who)
            away[who] = away[who] or {}
            table.insert(away[who], { t = e.t, gone = not e.joined })
        end
    end
    function w.Present(who, t)
        local gone = false
        for _, a in ipairs(away[who] or {}) do if a.t <= t then gone = a.gone end end
        return not gone
    end

    -- -------- paragraphs
    function w.Close()
        local cur = w.cur
        if cur and (#cur.s > 0 or cur.shot or cur.enter) then w.blocks[#w.blocks + 1] = cur end
        -- the picture of a boss's end comes after the paragraph that tells it
        for _, id in ipairs(cur and cur.shots or {}) do
            w.blocks[#w.blocks + 1] = { kind = "shot", shot = id, s = {}, t = cur.last, last = cur.last, gems = {} }
        end
        w.cur = nil
    end
    -- (mark: Tale.FOLLOWS or Tale.MINOR, for the page that tells it short)
    function w.Put(s, mark)
        if s and s ~= "" then pen.qRun = 0 w.cur.s[#w.cur.s + 1] = (mark or "") .. W.Cap(s) end
    end
    -- (12 Dec) tags on the sentence just put, for Page 1 (Tale.Tag)
    w.anchors = 0
    function w.Tag(keep, anchor, need, here, alt)
        local cur = w.cur
        if cur and #cur.s > 0 then cur.s[#cur.s] = Tale.Tag(cur.s[#cur.s], keep, anchor, need, here, alt) end
    end
    -- (1.2) the sentence just put introduces nobody (Tale.NOINTRO)
    function w.NoIntro()
        local cur = w.cur
        if cur and #cur.s > 0 then cur.s[#cur.s] = cur.s[#cur.s] .. Tale.NOINTRO end
    end
    function w.NewAnchor()
        w.anchors = w.anchors + 1
        return w.anchors
    end
    function w.Open(kind, t)
        w.Close()
        st.lastKill = nil
        local cur = { kind = kind, s = {}, t = t, last = t, gems = {} }
        w.cur = cur
        pen.NewPara()
        -- 1.0: a place is told only when something happens there, as the
        -- first sentence of what happened (no "Next came ..." on its own)
        -- (a passage about a friend who is away is not where the party is)
        local p = st.pendingPlace
        if p and kind ~= "end" and kind ~= "meanwhile" then
            st.pendingPlace = nil
            local n = st.visits[p.place] or 0
            st.visits[p.place], st.toldPlace = n + 1, p.place
            local key = (n == 0 and (p.night and not st.nightSaid) and "place.night") or (n == 0 and "place.new") or (n == 1 and "place.back") or nil
            if p.night and n == 0 then st.nightSaid = true end
            cur.place = n == 0 and p.place or nil
            if key then w.Put(pen.Raw(key, { place = pen.Place(p.place), who = pen.Name(you) }), Tale.FILL) end
            -- (phase 4: what a new land looks like, once; Banks/Bank_Atmosphere.lua)
            if n == 0 and w.world and not (plan and plan.note) then
                local air = ns.NARRATOR_BANKS.atmosphere.Line(pen, p.place, true, p.night and "night" or "day", true)
                if air then w.Put(air, Tale.MINOR) end
            end
        end
        if kind == "boss" or kind == "talk" or kind == "fall" or kind == "misc" or kind == "errand" then w.ActBridge(t) end
        return cur
    end
    -- 1.1.0: an act of the plan that begins in a new room of the place
    -- names it once, in the first paragraph told there
    function w.ActBridge(t)
        local act = plan and plan.ActAt and plan.ActAt(t)
        if act and act.place and not st.actTold[act] and w.cur then
            st.actTold[act] = true
            w.Put(pen.Raw("act.place", { place = pen.Place(act.place) }), Tale.FILL)
            w.cur.place = w.cur.place or act.place
        end
    end
    -- the paragraph being written, when it is of this kind and close in time
    -- (1.0: never across a new place: that opens a paragraph of its own)
    function w.Into(kinds, t, gap)
        if st.pendingPlace then return nil end
        local cur = w.cur
        if cur and kinds[cur.kind] and t - cur.last <= gap then
            cur.last = math.max(cur.last, t)
            return cur
        end
        return nil
    end

    -- the fights between two things told: how many, and against whom
    function w.Stretch(upTo, mark)
        local n, tally, order = 0, {}, {}
        for _, e in ipairs(events) do
            if e.kind == "fight" and e.t > w.fightMark and e.t <= upTo then
                n = n + (e.n or 1)
                for _, f in ipairs(Foes(e.foes)) do
                    if not P.boss[f.name] then
                        if not tally[f.name] then tally[f.name] = 0 order[#order + 1] = f.name end
                        tally[f.name] = tally[f.name] + (e.n or f.n)
                    end
                end
            end
        end
        if mark then w.fightMark = upTo end
        table.sort(order, function(a, b) if tally[a] ~= tally[b] then return tally[a] > tally[b] end return a < b end)
        local names = {}
        for i = 1, math.min(2, #order) do names[i] = W.Plural(order[i]) end
        local foes = #names > 0 and W.List(Tale.Pair(names)) or nil
        -- the same foes are named once in a row
        if mark then
            if foes and foes == st.foesSaid then foes = nil else st.foesSaid = foes or st.foesSaid end
        end
        return n, foes
    end
    function w.StretchLead(upTo)
        local n, foes = w.Stretch(upTo, true)
        w.stretchSaid = { n = n, foes = foes }
        if n < 1 then return "" end
        if n == 1 then return pen.Raw("stretch.leadOne") or "" end
        return pen.Raw(foes and "stretch.lead" or "stretch.leadPlain", { fights = W.Fights(n), foes = foes }) or ""
    end
    -- the next boss met after a moment, when it is close
    function w.BossSoon(t, within)
        for _, e in ipairs(events) do
            if e.kind == "engage" and e.t >= t and e.t - t <= within then return e end
            if e.t - t > within then break end
        end
    end
    -- the name that has been coming up, when a line just touched it
    function w.About(u)
        for k = u.n, math.max(1, u.n - 6), -1 do
            local v = utts[k]
            if u.t - v.t > 120 then break end
            local th = v.thread
            if th and th.named and th.word then return th.word end
        end
    end
    -- the foes of a fight going on between two moments, as a plural
    -- ("Young Reef Crawlers"); nil when there was none
    function w.FightIn(from, to)
        for _, e in ipairs(events) do
            if e.kind == "fight" and e.t >= from - 60 and e.t <= to + 30 then
                local f = Foes(e.foes)[1]
                if f then return W.Plural(f.name) end
            end
        end
        return nil
    end
    -- a player's name in a line that is no one of the party
    function w.Stranger(text)
        for name in tostring(text or ""):gmatch("(%u[%a']+ %u[%a']+)") do
            if not P.Is(name) then return name end
        end
        return nil
    end
    function w.NpcQuote(text) return pen.Ink(ns.COLORS and ns.COLORS.npcSaid, "\"" .. text .. "\"") end
    return w
end

-- =========================================================
-- Everything worth telling, in the order it happened: { t, kind, data }.
-- Also sets w.gather (a dungeon's run that began outside) and w.quests.
-- =========================================================
local function Gather(w)
    local read, P, H = w.read, w.P, w.H
    local events, utts = w.events, w.utts
    local items = {}
    local function Add(t, kind, data) items[#items + 1] = { t = tonumber(t) or 0, kind = kind, data = data, seq = #items + 1 } end
    for _, grp in ipairs(H.groups) do
        local lw = grp.lastWords
        if lw and lw.picked and not lw.inFall then lw.inFall = grp else lw = nil end
        grp.told = lw
        for _, u in ipairs(grp.after or {}) do
            if u.picked and not u.inFall then u.inFall = grp end
        end
        Add(lw and lw.t or grp.from, "fall", grp)
    end
    for _, u in ipairs(utts) do
        if u.picked and u.picked ~= "farewell" and not u.inFall then Add(u.t, "say", u) end
    end
    local saved, taken, spoils = nil, {}, {}
    local bestItem, bestSeen = ns.narrator.BestItem and ns.narrator.BestItem(read.adv), false
    w.bestItem = bestItem
    for i, e in ipairs(events) do
        local k = e.kind
        if k == "bosskill" or k == "engage" or k == "reset" or k == "level" or k == "note" or k == "highlight" or k == "shot" then
            Add(e.t, k, e)
        elseif k == "place" then
            if w.world then Add(e.t, k, e) end
        elseif k == "loot" then
            taken[Bare(e.item)] = true
            -- (1.0: the item of the run is one, whatever its colour, the first time it drops)
            local isBest = bestItem and Bare(e.item) == bestItem.name and not bestSeen
            if isBest then bestSeen = true end
            if not e.questItem and (e.rarity or e.worn or isBest) then spoils[#spoils + 1] = e end
        elseif k == "left" then
            -- left behind only when nobody picked it up afterwards
            local later = false
            for j = i + 1, #events do
                if events[j].kind == "loot" and Bare(events[j].item) == Bare(e.item) then later = true break end
            end
            if not later and not taken[Bare(e.item)] then Add(e.t, k, e) end
        elseif k == "npc" then
            Add(e.t, k, e)
        elseif k == "milestone" then
            -- (1.0: a spell learned after a step, the trainer's pay-off)
            if tostring(e.text):find(" learned a new ", 1, true) then Add(e.t, k, e) end
        elseif k == "saved" then
            if e.who and e.by and e.spell and tonumber(e.pct) and (not saved or e.pct < saved.pct) then saved = e end
        elseif k == "rez" then
            local covered = false
            for _, u in ipairs(utts) do
                if u.granted and u.who == e.target and math.abs(u.t - e.t) <= 180 then covered = true end
            end
            if not covered then Add(e.t, k, e) end
        end
    end
    if saved then Add(saved.t, "saved", saved) end
    -- spoils: one thing a boss, the best of it, and a handful a book
    do
        local best = ns.narrator.BestItem(read.adv)
        local RANK = { legendary = 4, epic = 3, rare = 2 }
        local function Worth(e)
            return (RANK[e.rarity] or 0) * 2 + (e.worn and 3 or 0) + ((best and Bare(e.item) == best.name) and 4 or 0)
        end
        local by, picks = {}, {}
        for _, e in ipairs(spoils) do
            local kill
            for _, k in ipairs(H.kills) do
                if k.t <= e.t and e.t - k.t <= 180 then kill = k end
            end
            if kill then
                if not by[kill] or Worth(e) > Worth(by[kill]) then by[kill] = e end
            elseif e.worn or (best and Bare(e.item) == best.name) then
                picks[#picks + 1] = e
            end
        end
        for _, k in ipairs(H.kills) do
            local e = by[k]
            if e then picks[#picks + 1] = e by[k] = nil end
        end
        table.sort(picks, function(a, b)
            if Worth(a) ~= Worth(b) then return Worth(a) > Worth(b) end
            return a.t < b.t
        end)
        for n = 1, math.min(#picks, 4) do Add(picks[n].t, "loot", picks[n]) end
    end
    local plan = w.plan
    local errands, quests = plan and plan.errands, plan and plan.quests
    if not errands then errands, quests = ns.narratorErrands.Read(events, P) end
    w.quests = quests
    for _, f in ipairs(errands) do Add(f.t, "errand", f) end
    -- 1.0: the trouble behind the errands, in the givers' own words, where
    -- they were taken: asks close together are one moment, its weightiest
    -- line quoted, the others named. Only quests the run did something for.
    do
        local group
        for _, q in ipairs(quests or {}) do
            local did = q.done or #q.things > 0 or #q.hunt > 0
            if did and q.tTaken and q.giver and q.ask then
                local words, weight = Stakes.Best(q.ask)
                if group and q.tTaken - group.last <= 120 then
                    group.last = q.tTaken
                else
                    group = { t = q.tTaken, last = q.tTaken, asks = {} }
                    Add(q.tTaken, "ask", group)
                end
                group.asks[#group.asks + 1] = { q = q, words = words, weight = weight or 0 }
            end
        end
    end
    -- (12 Dec) one of the party left in the middle of the run, and maybe
    -- another came in: told where it happened (the start and the very end
    -- are the gathering's and the parting's)
    -- (only inside a dungeon, before its last lord fell: on the road friends
    -- come and go all day, and after the last lord it is the parting)
    if not w.world then
        local endT = tonumber(read.duration) or (events[#events] and events[#events].t) or 0
        local lastKill
        for _, e in ipairs(events) do
            if e.kind == "bosskill" then lastKill = math.max(lastKill or 0, tonumber(e.t) or 0) end
        end
        if lastKill then endT = math.min(endT, lastKill + 120) end
        local lastLeave
        local gathered = not w.solo and Tale.Gathered and Tale.Gathered(read) or nil
        for _, e in ipairs(events) do
            local who = e.kind == "party" and e.who and P.Full(e.who)
            if who and P.by[who] and who ~= w.you and e.t > 120 and endT - e.t > 120 and (not gathered or e.t > gathered.t) then
                if not e.joined then
                    lastLeave = { t = e.t, who = who }
                    Add(e.t, "swap", lastLeave)
                elseif lastLeave and lastLeave.who == who then
                    -- (gone and back again: a lost connection, no leaving)
                    lastLeave.back = true
                elseif lastLeave and not lastLeave.by and e.t - lastLeave.t <= 900 then
                    lastLeave.by = who
                else
                    Add(e.t, "swap", { t = e.t, joined = who })
                end
            end
        end
    end
    -- (12 Dec) a foe of the road with a name of its own, brought down
    if read.world then
        local named = w.W.named or {}
        for _, e in ipairs(events) do
            if e.kind == "kill" and e.foe and named[e.foe] then Add(e.t, "namedkill", e) end
        end
    end
    -- (12 Dec) a fire shared on the open road opens a scene of its own
    if read.world and read.fire and not w.solo then Add(read.fire.t, "fire", read.fire) end
    for _, s in ipairs(Road.Strangers(read)) do Add(s.t, "stranger", s) end
    for _, f in ipairs(Road.Fights(read)) do Add(f.t, "roadfight", f) end
    -- 1.1.0: an exchange of emotes and the shouts it drew, one beat
    for _, b in ipairs(Tale.EmoteBeats and Tale.EmoteBeats(w) or {}) do Add(b.t, "emotebeat", b) end
    -- 1.0 (the author, the Hall of Thanes run): a dungeon's run that began outside
    -- with the party opens on the gathering, the ones who joined one by
    -- one, until they went in; the way home after the last fight closes it
    local gather = not w.solo and Tale.Gathered(read) or nil
    w.gather = gather
    if gather then
        for _, e in ipairs(events) do
            if e.t >= gather.t then break end
            if e.kind == "party" and e.joined and e.who and P.by[P.Full(e.who)] and P.Full(e.who) ~= w.you then
                gather.joins[#gather.joins + 1] = e
                Add(e.t, "join", e)
            end
        end
        Add(gather.t, "enter", gather)
    end
    -- 1.1.0: what the story plan adds (NarratorPlan.lua): hard words
    -- between friends as a beat of their own; on the open road the
    -- fighting of each place (a party's, or a thin day alone: three legs
    -- at most, the ones with the most fights) and the parting at the end
    if plan then
        for _, m in ipairs(plan.beats or {}) do Add(m.ref.t, "exchange", m) end
        -- (phase 4: other talk, one plain sentence each)
        for _, ex in ipairs(plan.asides or {}) do Add(ex.t, "aside", ex) end
        -- (1.3, pass 2b) the book's staged blocks (NarratorStage.lua; the chronicler only)
        for _, blk in ipairs(plan.stage and plan.stage.blocks or {}) do Add(blk.t, "stage", blk) end
        -- (1.1.0: what one voice kept doing, and the player's way back after a wipe)
        -- (1.2: told at the thread's first line, beside the orders it sums up; a thread
        -- with an answer in character keeps its last line, where the answer needs it)
        for _, th in ipairs(plan.voices or {}) do Add((not th.answered and tonumber(th.from)) or th.t, "voice", th) end
        if plan.wayBack then Add(plan.wayBack.t, "wayback", plan.wayBack) end
        -- (what a friend did while away, at the time they came back: NarratorMeanwhile.lua)
        for _, sp in ipairs(plan.meanwhile or {}) do Add(sp.to, "meanwhile", sp) end
        local body = 0
        for _, it in ipairs(items) do
            if it.kind == "say" or it.kind == "errand" or it.kind == "ask" or it.kind == "stranger" or it.kind == "roadfight" then body = body + 1 end
        end
        if w.world and (not w.solo or body < 3) then
            local legs = {}
            for _, leg in ipairs(plan.legs or {}) do legs[#legs + 1] = leg end
            table.sort(legs, function(a, b) if a.fights ~= b.fights then return a.fights > b.fights end return a.t < b.t end)
            -- (one fight in a place is no leg of a journey, unless the road had little else)
            for n = 1, math.min(3, #legs) do
                if legs[n].fights >= 2 or #legs <= 2 then Add(legs[n].t, "roadleg", legs[n]) end
            end
        end
        if w.world and not w.solo then
            local endT = tonumber(read.duration) or (events[#events] and events[#events].t) or 0
            local parting
            for _, e in ipairs(events) do
                if e.kind == "party" and not e.joined and e.who and P.by[P.Full(e.who)] and P.Full(e.who) ~= w.you and endT - e.t <= 90 then parting = e end
            end
            if parting then Add(parting.t, "parting", parting) end
        end
    end
    table.sort(items, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.seq < b.seq end)
    return items
end

-- =========================================================
-- After the walk: a book that ends with work still waiting ends on it,
-- a sentence alone joins its neighbour, and marked moments get their
-- ribbon
-- =========================================================
local function Ahead(w)
    local pen, st, H, events = w.pen, w.st, w.H, w.events
    -- 1.0: the last errand taken on and not done, in its giver's words,
    -- when they weigh
    local lastDone = 0
    for _, q in ipairs(w.quests or {}) do if q.done then lastDone = math.max(lastDone, q.done) end end
    local ahead
    for _, q in ipairs(w.quests or {}) do
        if not q.done and q.tTaken and q.tTaken >= lastDone and q.giver and q.ask then
            local words, weight = Stakes.Best(q.ask)
            if words and not st.quoted[words] and weight >= 3 and (not ahead or weight >= ahead.weight) then
                ahead = { q = q, words = words, weight = weight }
            end
        end
    end
    if ahead and st.errands > 0 and not (st.turnAt and math.abs(ahead.q.tTaken - st.turnAt) <= 5) then
        st.pendingPlace = nil
        w.Open("misc", ahead.q.tTaken)
        st.quoted[ahead.words] = true
        w.Put(pen.Raw("end.ahead", { giver = pen.Npc(ahead.q.giver) }) .. " " .. w.NpcQuote(ahead.words))
    end
    -- 1.0: a day on the road that stops on a fall does not end on it
    local lastDeath = H.deaths and H.deaths[#H.deaths]
    local endT = events[#events] and events[#events].t
    if w.world and not ahead and lastDeath and lastDeath.who == w.you and endT and endT - lastDeath.t <= 120 then
        w.Open("misc", lastDeath.t + 1)
        w.Put(pen.Raw("end.getUp", { you = pen.Name(w.you), place = w.W.Place(w.read.place) }))
    end
end

-- a sentence alone is no paragraph: it joins the one after it (or before
-- it) when that is close, and a deed alone waits for the look back
-- (1.2, phase 4B) one step in growing a paragraph at most, and none in a paragraph that
-- already holds two finds: such a join does not happen, the lone sentence keeps its place
local function Steps(b)
    local n = 0
    for _, s in ipairs(b.s) do if s:find("%[level:[^=%]]-=%s*%S") then n = n + 1 end end
    return n
end
local function StepClash(a, b)
    local sa, sb = Steps(a), Steps(b)
    if sa + sb >= 2 then return true end
    if sa > 0 and (b.finds or 0) >= 2 then return true end
    if sb > 0 and (a.finds or 0) >= 2 then return true end
    return false
end
local function JoinAlone(blocks)
    local JOIN = { talk = true, boss = true, errand = true, misc = true }
    local kept = {}
    local n = 1
    while n <= #blocks do
        local b, nx, pv = blocks[n], blocks[n + 1], kept[#kept]
        local alone = (JOIN[b.kind] or (b.kind == "fall" and not b.wipe)) and #b.s == 1 and #b.gems == 0 and not b.killed and not b.yell
            and not b.chapterStart
        local reach = b.kind == "talk" and 240 or 600
        -- the way to a boss and its fall are one paragraph; so are two
        -- bosses told in a sentence each
        local toBoss = nx and nx.kind == "boss" and nx.t - b.last <= 300
            and ((b.kind == "talk" and #b.s <= 2 and #b.gems == 0 and not nx.yell)
                or (b.kind == "boss" and #b.s == 1 and #nx.s <= 2 and ((not b.yell and not nx.yell) or nx.foe == b.foe)))
        -- (1.1.0: what came right after a boss fell belongs to that boss,
        -- not to the next one: "... fell. Its head went along with ...")
        local afterKill = alone and pv and not StepClash(pv, b) and pv.kind == "boss" and pv.killed and (b.kind == "errand" or b.kind == "misc")
            and b.t - pv.last >= 0 and b.t - pv.last <= 60
        if afterKill then
            pv.s[#pv.s + 1] = b.s[1]
            pv.last = math.max(pv.last, b.last)
        elseif toBoss then
            for k = #b.s, 1, -1 do table.insert(nx.s, 1, b.s[k]) end
            nx.t = b.t
            if b.us then
                nx.us = nx.us or {}
                for _, u in ipairs(b.us) do table.insert(nx.us, 1, u) end
            end
        elseif alone and nx and JOIN[nx.kind] and nx.t - b.last <= reach and not StepClash(nx, b) then
            table.insert(nx.s, 1, b.s[1])
            nx.t = b.t
            if b.us then
                nx.us = nx.us or {}
                for _, u in ipairs(b.us) do table.insert(nx.us, 1, u) end
            end
            nx.loot = nx.loot or b.loot
            nx.finds = (nx.finds or 0) + (b.finds or 0)
        elseif alone and pv and JOIN[pv.kind] and b.t - pv.last <= reach and not StepClash(pv, b) then
            pv.s[#pv.s + 1] = b.s[1]
            pv.last = b.last
            pv.finds = (pv.finds or 0) + (b.finds or 0)
        elseif alone and b.kind == "talk" and b.us and b.us[1].kind == "emote" then
            b.us[1].told = nil
        else
            kept[#kept + 1] = b
        end
        n = n + 1
    end
    return kept
end

-- 0.8.3: the ribbon in the margin: a paragraph that tells a marked
-- moment (a line said in it, or the time it covers) is marked, yours
-- over an automatic one
local function Ribbons(blocks, events)
    local function Mark(b, how)
        if b.mark ~= "own" then b.mark = how end
    end
    for _, b in ipairs(blocks) do
        for _, u in ipairs(b.us or {}) do if u.mark then Mark(b, u.mark) end end
    end
    for _, e in ipairs(events) do
        if e.kind == "highlight" then
            local from = e.fromT or math.max(0, e.t - 30)
            local how = e.own and "own" or "auto"
            local hit
            for _, b in ipairs(blocks) do
                if not b.shot and b.kind ~= "end" and b.kind ~= "meanwhile" and b.t <= e.t + 5 and (b.last or b.t) >= from - 5 then hit = b break end
            end
            if hit then Mark(hit, how) end
        end
    end
end

-- 1.1.0: have the strangers of a dungeon party gone their own ways by
-- the moment t (two or more left after the last lord fell)? The walk
-- tells it before the lone words of one who had left (WALK.say), the
-- ending otherwise; it is told once (w.st.partedTold).
function Tale.Parted(w, t)
    if w.world or w.solo then return false end
    local lastKillT
    for _, k in ipairs(w.H.kills or {}) do lastKillT = math.max(lastKillT or 0, tonumber(k.t) or 0) end
    if not lastKillT then return false end
    local isComp = {}
    for _, f in ipairs(w.pen.folk and w.pen.folk.list or {}) do
        if f.comp or f.runs + f.roads > 0 then isComp[f.name] = true end
    end
    local gone = 0
    for _, e in ipairs(w.events) do
        if e.kind == "party" and not e.joined and e.who and e.t >= lastKillT and (not t or e.t <= t) and not isComp[w.P.Full(e.who)] then gone = gone + 1 end
    end
    return gone >= 2
end

-- =========================================================
-- The ending: the farewell and a look back
-- =========================================================
local function Ending(w)
    local read, pen, W, P, H, events = w.read, w.pen, w.W, w.P, w.H, w.events
    local you, blocks = w.you, w.blocks
    local ending = w.Open("end", read.duration or 0)
    ending.rank = 3
    if #read.farewell > 0 then
        local names, seen, what = {}, {}, nil
        for _, u in ipairs(read.farewell) do
            if not seen[u.who] then seen[u.who] = true names[#names + 1] = pen.Name(u.who) end
            for _, a in ipairs(u.acts or {}) do
                if a.act == "thanks" and a.what and W.thanked[a.what:lower():gsub("%s+anyway$", "")] then what = what or a.what end
            end
        end
        local tail = what and pen.Raw("end.thanksWhat", { what = (what:gsub("%s+anyway$", "")) }) or ""
        w.Put(pen.Raw(#names == 1 and "end.thanksOne" or "end.thanks", { who = W.List(names), what = tail }))
    end
    -- 1.0 (the author): a real ending for a dungeon: the strangers going their
    -- ways, the friends still together, what it cost, the place left quiet
    -- 1.1.0: its last word follows the plan's spine: a delve that was not
    -- finished never ends as if it were
    local plan = w.plan
    local unfinished = plan and plan.archetype == "unfinished_delve"
    local lastKillT
    for _, k in ipairs(H.kills or {}) do lastKillT = math.max(lastKillT or 0, tonumber(k.t) or 0) end
    if not w.world and (lastKillT or unfinished) and not w.solo then
        local wayOut = lastKillT ~= nil
        lastKillT = lastKillT or 0
        local comps, isComp = {}, {}
        for _, f in ipairs(pen.folk and pen.folk.list or {}) do
            if f.comp or f.runs + f.roads > 0 then comps[#comps + 1] = f.name isComp[f.name] = true end
        end
        local gone, compGone = 0, false
        for _, e in ipairs(events) do
            if e.kind == "party" and not e.joined and e.who and e.t >= lastKillT then
                if isComp[P.Full(e.who)] then compGone = true else gone = gone + 1 end
            end
        end
        local comp = #comps == 1 and not compGone and comps[1] or nil
        local place = W.Place(w.placeName)
        if gone >= 2 and wayOut and not w.st.partedTold then w.Put(pen.Raw("end.strangersGo"), Tale.MINOR) end
        if comp and gone >= 2 and wayOut then w.Put(pen.Raw("end.stayed", { comp = pen.Name(comp), you = pen.Name(you) }), Tale.MINOR) end
        if unfinished then
            -- (phase 6: a foe just told as still standing is not said to stand again)
            local said = plan.unbeaten and w.st.resetTold == plan.unbeaten
            -- (12 Dec) an ordeal left unfinished says what it was given
            local hours = plan and plan.ordeal and W.Hours(plan.secs)
            if hours then
                local many = #H.wipes >= 2
                w.Put(pen.Raw(many and "end.ordealLeft" or "end.ordealLeftLong", { hours = hours, times = W.Times(#H.wipes) }))
                w.Tag(Tale.KEEP)
            end
            w.Put((plan.unbeaten and not said) and pen.Raw("end.unbeaten", { foe = pen.Boss(plan.unbeaten) }) or pen.Raw("end.unfinished", { place = place }))
            -- (12 Dec) an ordeal's lord still on its feet is held on Page 1
            if plan and plan.ordeal and plan.unbeaten and not said then w.Tag(Tale.KEEPLEFT) elseif plan and plan.ordeal then w.Tag(Tale.KEEP) end
        else
            local hard = #H.wipes > 0 or (plan and plan.archetype == "gritty_comeback")
            -- (nobody is said to have come through unharmed when a friend fell while away)
            local key = (hard and "end.hardWon") or (#H.deaths > 0 and "end.delveCost") or ((H.apartFalls or 0) == 0 and "end.delveClean") or nil
            -- (12 Dec) an ordeal ends on how long it took and how often they were thrown back
            local hours = plan and plan.ordeal and W.Hours(plan.secs)
            if hours then
                w.Put(pen.Raw(#H.wipes >= 2 and "end.ordeal" or "end.ordealLong", { hours = hours, times = W.Times(#H.wipes) }))
                w.Tag(Tale.KEEP)
            elseif key then w.Put(pen.Raw(key)) end
        end
        if comp and gone < 2 then w.Put(pen.Raw("end.together", { comp = pen.Name(comp), you = pen.Name(you), place = place }), Tale.MINOR)
        elseif not unfinished then w.Put(pen.Raw("end.quiet", { place = place }), Tale.MINOR) end
        -- the way home is a chapter of its own when enough happened after
        -- the last fight (errands handed in, the party breaking up)
        local after, first = 0, nil
        for _, b in ipairs(blocks) do
            if b.kind ~= "shot" and b.kind ~= "boss" and (tonumber(b.t) or 0) > lastKillT + 30 then
                after = after + #b.s
                first = first or b
            end
        end
        local home = first or ending
        if wayOut and after + #ending.s >= 4 then home.chapterStart, home.title = true, "chapter.home" end
    end
    -- (the author, 2 Dec: a book ends on its last real moment, with no
    -- "Looking back" summary of patterns after it)
    w.Close()
end

-- =========================================================
-- Tale.Build(read, pen, plan) -> the paragraphs in order
-- =========================================================
-- what each kind of moment adds: Tale.WALK[kind] = function(w, data)
-- (NarratorRealize.lua, NarratorRealizeRoad.lua)
Tale.WALK = {}

function Tale.Build(read, pen, plan)
    local w = NewWalk(read, pen, plan)
    local items = Gather(w)
    for _, it in ipairs(items) do
        local tell = Tale.WALK[it.kind]
        if tell then tell(w, it.data) end
    end
    Ahead(w)
    w.Close()
    w.blocks = JoinAlone(w.blocks)
    Ribbons(w.blocks, w.events)
    Ending(w)
    local blocks = w.blocks
    -- 1.0: the turn of the story, in the world's words, for the back cover
    blocks.teaser = w.st.teaser
    blocks.gather = w.gather
    return blocks
end
