local _, ns = ...

-- =========================================================
-- Level-ups as blocks between the paragraphs of the chronicler's Page 1
-- (1.3, 13 Dec). Every step the book worded and Page 1 kept is read as a
-- ding with a time (b.t, from the run's own line). Dings are grouped into
-- clusters of one to five people by the log, never by the words, and each
-- cluster is ONE block, between two paragraphs, never inside one:
--   * a hard barrier (a lord's kill that is not the dings' own, a wipe) or
--     a staged block closes a cluster; so does any logged errand, fight or
--     chat line between two dings of different triggers;
--   * the same trigger (the same kill, the same errand handed in) merges up
--     to 60 s apart; otherwise gaps up to 30 s and a span up to 60 s merge;
--   * two blocks are never adjacent: a plain sentence of the scene is moved
--     between them, else one told from the log (a fight, an errand), else a
--     short bridge in time; the cause a bridge told is not told twice;
--   * a block never opens a scene, never splits a staged block's lead from
--     its block, and a ding inside a wipe's fall-to-recovery waits for the
--     end of that paragraph.
-- Words come from the log alone. Data in, data out: the tale keeps
-- sc.text with a marker "\2B<k>\3" where block k stands and
-- sc.lvBlocks[k] = { words, key, fl, who = { first names }, records }.
-- sc.levels (one record a person) is untouched: Page 2, the ribbon and the
-- company read it as before.
-- =========================================================
local Tale = ns.tale

Tale.BLOCK_MARK = "\2B%d+\3"
local CLUSTER_GAP, CLUSTER_SPAN, TRIGGER_SPAN = 30, 60, 60
local CHEER_SECS = 90
local HARD = { bosskill = true, wipe = true, reset = true }
local SOFT = { quest = true, fight = true, chat = true }

local function First(s) return Tale.First(tostring(s or "")) end
local function Num(x) return tonumber(x) end
local function List(names)
    if #names == 0 then return "" end
    if #names == 1 then return names[1] end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end
local function Lowered(foe) return (tostring(foe or ""):gsub("^The ", "the ")) end

-- ---------------------------------------------------------
-- What a ding came with, from the run's lines
-- ---------------------------------------------------------
local function LordNames(ev)
    local out = {}
    local R = ns.narrator
    for _, b in ipairs(R and R.Bosses and R.Bosses(ev) or {}) do out[b.foe] = true end
    return out
end

-- boss kill (within the second before to fifteen after), errand handed in
-- (two minutes), else the common foes of the fight it came in
local function Trigger(ev, lords, b)
    local t = Num(b.t)
    if not t then return nil end
    local boss, quest, fight
    local handed = 0
    for _, x in ipairs(ev) do
        local xt = Num(x.t)
        if xt then
            if x.kind == "bosskill" then
                local d = t - xt
                if d >= -5 and d <= 15 and (not boss or math.abs(d) < math.abs(t - boss.t)) then boss = { kind = "boss", foe = x.foe, t = xt, e = x, id = "boss:" .. xt } end
            elseif x.kind == "quest" then
                local d = t - xt
                if d >= -3 and d <= 120 then handed = handed + 1 end
                if d >= -3 and d <= 120 and (not quest or xt > quest.t) then quest = { kind = "quest", name = x.name, t = xt, e = x, id = "quest:" .. tostring(x.name) .. xt } end
            elseif x.kind == "fight" and x.foes then
                local from, to = xt - (Num(x.dur) or 0) - 5, xt + 20
                if t >= from and t <= to and not fight then
                    local tally, order = {}, {}
                    for _, f in ipairs(ns.narratorTale.Foes(x.foes)) do
                        if not lords[f.name] then
                            if not tally[f.name] then tally[f.name] = 0 order[#order + 1] = f.name end
                            tally[f.name] = tally[f.name] + (x.n or f.n or 1)
                        end
                    end
                    table.sort(order, function(a, c) if tally[a] ~= tally[c] then return tally[a] > tally[c] end return a < c end)
                    if #order > 0 then fight = { kind = "trash", foes = { order[1], order[2] }, t = xt, e = x, id = "fight:" .. xt } end
                end
            end
        end
    end
    -- (401) one errand handed in, its name known: the line may name it
    if quest and handed == 1 and type(quest.name) == "string" and quest.name ~= "" then quest.title = quest.name end
    return boss or quest or fight
end

-- is there a hard barrier or a soft event in (ta, tb], apart from the dings' own triggers?
local function Between(ev, ta, tb, own)
    local hard, soft = false, false
    for _, x in ipairs(ev) do
        local xt = Num(x.t)
        if xt and xt > ta and xt <= tb and not own[x] then
            if HARD[x.kind] then hard = true elseif SOFT[x.kind] then soft = true end
        end
    end
    return hard, soft
end

-- ---------------------------------------------------------
-- The words of one block
-- ---------------------------------------------------------
local function Words(c, party, ev, noCause)
    local W = ns.NarratorWords and ns.NarratorWords()
    local names = {}
    for _, r in ipairs(c.records) do
        local f = First(r.who)
        local dup = false
        for _, n in ipairs(names) do if n == f then dup = true end end
        if not dup then names[#names + 1] = f end
    end
    c.names = names
    local who, n = List(names), #names
    local shared = c.trigger ~= nil
    local tr = (not noCause) and c.trigger or nil
    local s
    if tr and tr.kind == "trash" then
        local foes = {}
        for _, f in ipairs(tr.foes) do foes[#foes + 1] = W and W.Plural and W.Plural(f) or f end
        local lead = "While cutting through " .. List(foes) .. ", "
        s = lead .. who .. (n == 1 and " grew stronger." or " grew stronger in the same moment.")
    elseif n == 1 then
        local r = c.records[1]
        local max = ns.RP_WORDS and ns.RP_WORDS.maxLevel or 60
        if tr and tr.kind == "boss" then s = "The same blow that ended " .. Lowered(tr.foe) .. " made " .. who .. " stronger."
        elseif tr and tr.kind == "quest" then s = who .. " finished " .. (tr.title or "the errand") .. ", and came away from it stronger."
        elseif tonumber(r.n) and tonumber(r.n) >= max then s = who .. " had come as far as the road goes."
        else s = who .. " grew stronger." end
    else
        local tail = ""
        if tr and tr.kind == "boss" then tail = ", as " .. Lowered(tr.foe) .. " fell"
        elseif tr and tr.kind == "quest" then tail = ", as " .. (tr.title or "the errand") .. " came to its end" end
        if tr or shared then
            s = who .. " grew stronger in the same moment" .. tail .. "."
        elseif n == 2 then
            s = names[1] .. " and " .. names[2] .. " both grew stronger as they pressed on."
        else
            s = who .. " all grew stronger as they pressed on."
        end
    end
    -- the ones who did not, and cheered (the log's own words, one or two of them)
    local others = {}
    local ding = {}
    for _, f in ipairs(names) do ding[f] = true end
    for _, p in ipairs(party or {}) do if not ding[p.first] then others[#others + 1] = p.first end end
    if #others >= 1 and #others <= 2 then
        local Lv = ns.narratorLevels
        local cheer, seen = {}, {}
        local from, to = c.first, c.last + CHEER_SECS
        for _, x in ipairs(ev) do
            local xt = Num(x.t)
            if x.kind == "chat" and xt and xt >= from and xt <= to and x.who and not ding[First(x.who)] then
                local low = " " .. tostring(x.text or ""):lower():gsub("[^%w%s']", " ") .. " "
                for _, w in ipairs(Lv and Lv.cheerWords or {}) do
                    if low:find(" " .. w .. " ", 1, true) then
                        local f = First(x.who)
                        for _, o in ipairs(others) do
                            if o == f and not seen[f] then seen[f] = true cheer[#cheer + 1] = f end
                        end
                        break
                    end
                end
            end
        end
        if #cheer > 0 then s = s .. " " .. List(cheer) .. " cheered " .. (n == 1 and names[1] or "them") .. " on." end
    end
    return s
end

-- ---------------------------------------------------------
-- A scene's text as items: sentences, ding tokens, the staged block's break
-- ---------------------------------------------------------
local function Sentences(text)
    local out, from, quote, link, hs = {}, 1, false, false, 0
    for i = 1, #text do
        local c = text:sub(i, i)
        if c == '"' then quote = not quote
        elseif c == "|" and text:sub(i + 1, i + 1) == "h" then hs = hs + 1 link = hs % 2 == 1
        elseif c == " " and not quote and not link then
            local before = text:sub(from, i - 1)
            local tail = before:gsub("|r$", ""):gsub('"$', "")
            if tail:find("[%.!%?]$") and before:find("%a") and text:sub(i + 1):match("^%s*(.)") then
                out[#out + 1] = before
                from = i + 1
            end
        end
    end
    local last = text:sub(from)
    if last:find("%S") then out[#out + 1] = last end
    return out
end

local function Items(text)
    local items = {}
    local function Prose(chunk)
        chunk = chunk:gsub("^%s+", ""):gsub("%s+$", "")
        if chunk == "" then return end
        for _, s in ipairs(Sentences(chunk)) do items[#items + 1] = { k = "s", s = s } end
    end
    local pos = 1
    local beatAt = text:find("|n", 1, true)
    local function Walk(from, to)
        local p = from
        while true do
            local a, b, li = text:find("\2(%d+)\3", p)
            if not a or a > to then break end
            Prose(text:sub(p, a - 1))
            items[#items + 1] = { k = "tok", li = tonumber(li) }
            p = b + 1
        end
        Prose(text:sub(p, to))
    end
    if beatAt then
        Walk(1, beatAt - 1)
        items[#items + 1] = { k = "beat" }
        Walk(beatAt + 2, #text)
    else
        Walk(1, #text)
    end
    return items
end

local function Join(items)
    local out = {}
    for _, it in ipairs(items) do
        if it.k == "s" then out[#out + 1] = it.s
        elseif it.k == "block" then out[#out + 1] = "\2B" .. it.id .. "\3"
        elseif it.k == "beat" then out[#out + 1] = "|n" end
    end
    local s = table.concat(out, " "):gsub(" |n ", "|n "):gsub("%s%s+", " ")
    return s
end

-- the atomic spans of a wipe: the first fall of it to the walk back
local function WipeSpans(ev)
    local spans = {}
    for _, x in ipairs(ev) do
        if x.kind == "wipe" and Num(x.t) then
            local to, from = x.t + 240, x.t - 60
            for _, d in ipairs(ev) do
                if d.kind == "death" and Num(d.t) and d.t >= x.t - 420 and d.t <= x.t then from = math.min(from, d.t) end
            end
            spans[#spans + 1] = { from = from, to = to }
        end
    end
    return spans
end

-- a bridge told from the log in (t1, t2]: a fight, an errand handed in, else a little time
local function Bridge(ev, lords, t1, t2, nextTrigger)
    local W = ns.NarratorWords and ns.NarratorWords()
    local fights, tally, order, quest, handed = 0, {}, {}, nil, 0
    for _, x in ipairs(ev) do
        local xt = Num(x.t)
        if xt and xt > t1 and xt <= t2 then
            if x.kind == "fight" and x.foes then
                fights = fights + (x.n or 1)
                for _, f in ipairs(ns.narratorTale.Foes(x.foes)) do
                    if not lords[f.name] then
                        if not tally[f.name] then tally[f.name] = 0 order[#order + 1] = f.name end
                        tally[f.name] = tally[f.name] + (x.n or f.n or 1)
                    end
                end
            elseif x.kind == "quest" then quest = quest or x handed = handed + 1 end
        end
    end
    table.sort(order, function(a, c) if tally[a] ~= tally[c] then return tally[a] > tally[c] end return a < c end)
    if quest and nextTrigger and nextTrigger.kind == "quest" and nextTrigger.e == quest then
        if handed == 1 and type(quest.name) == "string" and quest.name ~= "" then return quest.name .. " was handed in.", "quest" end
        return "The errand was handed in.", "quest"
    end
    if fights > 0 and W then
        local foes = {}
        for i = 1, math.min(2, #order) do foes[i] = W.Plural(order[i]) end
        local first = W.Fights(fights)
        first = first:sub(1, 1):upper() .. first:sub(2)
        if #foes > 0 then return first .. " went by, most of them against " .. List(foes) .. ".", "fights" end
        return first .. " went by.", "fights"
    end
    if quest then return "An errand was handed in.", "quest" end
    if t2 - t1 >= 120 then return "Minutes later, they pressed on.", "time" end
    return "A little later, they pressed on.", "time"
end

-- ---------------------------------------------------------
-- Tale.LevelBlocks(st, scenes, ev, cards)
-- ---------------------------------------------------------
function Tale.LevelBlocks(st, scenes, ev, cards)
    local told, banners, bridges = 0, 0, 0
    ev = type(ev) == "table" and ev or {}
    local party = Tale.Party(st)
    local lords = LordNames(ev)
    local spans = WipeSpans(ev)
    for si, sc in ipairs(scenes or {}) do
        if sc.v2 and type(sc.levels) == "table" and #sc.levels > 0 then
            local items = Items(sc.text or "")
            -- the shown records: those whose token stands, and the partner told in the same line
            local seg, tokSeg, tokAt = 0, {}, {}
            for idx, it in ipairs(items) do
                if it.k == "beat" then seg = seg + 1
                elseif it.k == "tok" then tokSeg[it.li], tokAt[it.li] = seg, idx end
            end
            local shown, last = {}, nil
            for li, b in ipairs(sc.levels) do
                if tokAt[li] then shown[#shown + 1] = { li = li, b = b, seg = tokSeg[li] } last = shown[#shown]
                elseif b.words == "" and last then shown[#shown + 1] = { li = li, b = b, seg = last.seg, with = last } end
            end
            -- the dings in the order they happened (a record with no time keeps the text's order)
            for k, r in ipairs(shown) do r.i, r.t = k, Num(r.b.t) end
            table.sort(shown, function(a, c)
                if a.seg ~= c.seg then return a.seg < c.seg end
                if a.t and c.t and a.t ~= c.t then return a.t < c.t end
                return a.i < c.i
            end)
            for _, r in ipairs(shown) do r.trigger = Trigger(ev, lords, r.b) end
            -- clusters (a partner told in its partner's line is clustered with it)
            local clusters = {}
            local cur
            local partners = {}
            for _, r in ipairs(shown) do
              if r.with then partners[#partners + 1] = r else
                local join = false
                if cur and cur.seg == r.seg and cur.last and r.t then
                    local own = {}
                    for _, x in ipairs({ cur.trigger and cur.trigger.e, r.trigger and r.trigger.e }) do own[x] = true end
                    local hard, soft = Between(ev, cur.last, r.t, own)
                    if not hard then
                        local same = cur.trigger and r.trigger and cur.trigger.id == r.trigger.id and r.t - cur.first <= TRIGGER_SPAN
                        if same then join = true
                        elseif not soft and r.t - cur.last <= CLUSTER_GAP and r.t - cur.first <= CLUSTER_SPAN then join = true end
                    end
                elseif cur and cur.seg == r.seg and not r.t and not cur.last then
                    join = true
                end
                if join and cur then
                    cur.records[#cur.records + 1] = r.b
                    cur.refs[#cur.refs + 1] = r
                    if r.t then cur.last = math.max(cur.last or r.t, r.t) end
                    -- a slow clicker after the kill or the errand still shares it (45 s); a different cause breaks it
                    if cur.trigger and (not r.trigger or r.trigger.id ~= cur.trigger.id) then
                        if r.trigger or cur.trigger.kind == "trash" or not r.t or r.t - cur.trigger.t > 45 then cur.trigger = nil end
                    end
                else
                    cur = { seg = r.seg, records = { r.b }, refs = { r }, first = r.t or 0, last = r.t, trigger = r.trigger }
                    clusters[#clusters + 1] = cur
                end
              end
            end
            for _, r in ipairs(partners) do
                for _, c in ipairs(clusters) do
                    for _, q in ipairs(c.refs) do
                        if q == r.with then
                            c.records[#c.records + 1] = r.b
                            c.refs[#c.refs + 1] = r
                        end
                    end
                end
            end
            for _, c in ipairs(clusters) do   -- the dings in the order they happened (stable)
                for i, q in ipairs(c.refs) do q.ord = i end
                table.sort(c.refs, function(a, d)
                    local ta, td = a.t or 0, d.t or 0
                    if ta ~= td then return ta < td end
                    return a.ord < d.ord
                end)
                c.records = {}
                for _, q in ipairs(c.refs) do c.records[#c.records + 1] = q.b end
            end
            -- the blocks stand where the first of their tokens stood; the other tokens go
            local blocks = {}
            local firstTok = {}
            for ci, c in ipairs(clusters) do
                c.last = c.last or c.first
                local pos
                for _, r in ipairs(c.refs) do
                    local at = tokAt[r.li]
                    if at and (not pos or at < pos) then pos = at end
                end
                c.at = pos
                c.id = ci
                if pos then firstTok[pos] = c end
            end
            local out = {}
            for idx, it in ipairs(items) do
                if it.k == "tok" then
                    local c = firstTok[idx]
                    if c then out[#out + 1] = { k = "block", id = c.id, c = c } end
                else
                    out[#out + 1] = it
                end
            end
            items = out
            local function IsBlock(it) return it and it.k == "block" end
            -- never the first thing of a scene: after the opening sentence
            local function Move(from, to)
                local it = table.remove(items, from)
                if to > from then to = to - 1 end
                table.insert(items, to, it)
            end
            for idx = 1, #items do
                if IsBlock(items[idx]) then
                    local before = false
                    for j = 1, idx - 1 do if items[j].k == "s" then before = true end end
                    if not before then
                        for j = idx + 1, #items do
                            if items[j].k == "s" then Move(idx, j + 1) break end
                        end
                    end
                end
            end
            -- not between a staged block's lead and its block: after the unit
            for idx = #items - 1, 1, -1 do
                if IsBlock(items[idx]) and items[idx + 1].k == "beat" then Move(idx, idx + 2) end
            end
            -- a ding in the fall-to-recovery of a wipe waits for the end of that paragraph
            for idx = 1, #items do
                local it = items[idx]
                if IsBlock(it) then
                    local inside = false
                    for _, r in ipairs(it.c.refs) do
                        for _, sp in ipairs(spans) do if r.t and r.t >= sp.from and r.t <= sp.to then inside = true end end
                    end
                    if inside then
                        -- (the paragraph the page will lay: Scenes.Paragraphs on this stretch of sentences)
                        local run = {}
                        local a = idx
                        while a > 1 and items[a - 1].k == "s" do a = a - 1 end
                        local z = idx
                        while z < #items and items[z + 1].k == "s" do z = z + 1 end
                        local texts, spanOf = {}, {}
                        local joined, off = {}, 0
                        for j = a, z do
                            if items[j].k == "s" then
                                texts[#texts + 1] = items[j].s
                                spanOf[#texts] = { off + 1, off + #items[j].s, j }
                                off = off + #items[j].s + 1
                            end
                        end
                        local Sc = ns.narratorScenes
                        local whole = table.concat(texts, " ")
                        local paras = Sc and Sc.Paragraphs and Sc.Paragraphs(whole) or { whole }
                        local p0, ends = 1, {}
                        for _, ptext in ipairs(paras) do
                            local s0, e0 = whole:find(ptext, p0, true)
                            if s0 then ends[#ends + 1] = e0 p0 = e0 + 1 end
                        end
                        -- the sentence just before the block, the paragraph it belongs to
                        local sentBefore = 0
                        for n2, sp in ipairs(spanOf) do if sp[3] < idx then sentBefore = n2 end end
                        if sentBefore > 0 then
                            local want = spanOf[sentBefore][2]
                            local pend
                            for _, e0 in ipairs(ends) do if e0 >= want then pend = e0 break end end
                            local target
                            for n2, sp in ipairs(spanOf) do if pend and sp[2] <= pend then target = sp[3] end end
                            if target and target > idx - 1 then Move(idx, target + 1) end
                        end
                    end
                end
            end
            -- a block never closes a scene that a set's banner follows
            if type(sc.sets) == "table" and #sc.sets > 0 then
                for idx = #items, 1, -1 do
                    if IsBlock(items[idx]) then
                        local tail = true
                        for j = idx + 1, #items do if items[j].k == "s" then tail = false end end
                        if tail then
                            for j = idx - 1, 1, -1 do if items[j].k == "s" then Move(idx, j) break end end
                        end
                        break
                    elseif items[idx].k == "s" then break end
                end
            end
            -- words, then the bridges: never two blocks side by side
            for _, c in ipairs(clusters) do c.noCause = false end
            local function Adjacent(i)
                return IsBlock(items[i]) and IsBlock(items[i + 1])
            end
            local idx = 1
            while idx < #items do
                if Adjacent(idx) then
                    local c1, c2 = items[idx].c, items[idx + 1].c
                    local done = false
                    -- 1. a sentence of the scene that is nobody's setup, moved between them
                    for j = idx + 2, #items do
                        local it = items[j]
                        if it.k ~= "s" then break end
                        if not it.s:find('"', 1, true) and not it.s:find("|Hrpctale:[bil]_") and not it.s:find(":%s*$") then
                            local mv = table.remove(items, j)
                            table.insert(items, idx + 1, mv)
                            done = true
                            break
                        end
                        break
                    end
                    -- 2. told from the log, 3. a little time
                    if not done then
                        local text, kind = Bridge(ev, lords, c1.last, c2.first, c2.trigger)
                        table.insert(items, idx + 1, { k = "s", s = text })
                        bridges = bridges + 1
                        if (kind == "quest" and c2.trigger and c2.trigger.kind == "quest") then c2.noCause = true end
                    end
                end
                idx = idx + 1
            end
            -- the blocks' words and their flourish (none at the end of a scene or beside another divider)
            local k = 0
            sc.lvBlocks = {}
            local outItems = {}
            for idx2, it in ipairs(items) do
                if IsBlock(it) then
                    k = k + 1
                    local c = it.c
                    local key = "lb_" .. si .. "_" .. k
                    local words = Words(c, party, ev, c.noCause)
                    local nextIt = items[idx2 + 1]
                    local more = nextIt and nextIt.k == "s"
                    local who = {}
                    for _, n2 in ipairs(c.names or {}) do who[#who + 1] = n2 end
                    sc.lvBlocks[k] = { words = words, key = key, fl = more and true or false, who = who, records = #who }
                    for _, r in ipairs(c.records) do r.inline, r.block, r.tier = true, k, "earned" r.why = r.why or "inline" end
                    it.id = k
                    if cards then cards[key] = { t = List(who) .. " grew stronger", f = {}, kind = "level" } end
                    c.key = key
                    told = told + #c.records
                end
                outItems[#outItems + 1] = it
            end
            sc.text = Join(outItems)
            -- records without a block (a token that found no place) stay banners
            for _, b in ipairs(sc.levels) do
                if not b.inline and b.words and b.words ~= "" and b.tier ~= "routine" then banners = banners + 1 end
            end
        end
    end
    Tale.levelBlocksSeen = { told = told, banner = banners, bridges = bridges }
    if (told > 0 or banners > 0) and ns.Debug then
        ns.Debug("ui", "tale level blocks: " .. told .. " step(s) in blocks between paragraphs, " .. bridges .. " bridge sentence(s), " .. banners .. " left to a banner")
    end
    return scenes
end

-- A block's card holds every ding of its cluster: the hover and the click both show them all
function Tale.HangBlockCards(scenes, cards)
    for _, sc in ipairs(scenes or {}) do
        for k, blk in ipairs(sc.lvBlocks or {}) do
            local card = cards and cards[blk.key]
            if card then
                local people, told = {}, {}
                for _, b in ipairs(sc.levels or {}) do
                    local who = tostring(b.who) .. ":" .. tostring(b.n)
                    if b.block == k and b.key and cards[b.key] and not told[who] then
                        told[who] = true
                        local c = cards[b.key]
                        people[#people + 1] = { t = c.t and ns.StripColors(tostring(c.t)) or nil,
                            f = type(c.f) == "table" and c.f or {} }
                    end
                end
                if blk.records == 1 or #people < 2 then
                    local lines = {}
                    if people[1] then
                        card.t = people[1].t or card.t
                        for _, l in ipairs(people[1].f) do lines[#lines + 1] = l end
                    end
                    card.f, card.blocks = lines, nil
                else
                    card.blocks = Tale.SplitShared(people)
                    card.f = Tale.FlatBlocks(card.blocks)
                end
            end
        end
    end
end

-- (1.3 polish) several dings told in one block: what they share (the moment,
-- one cheer said to all) is told once at the top, then each one's own lines
-- under their own head. people: { { t = "Elaini - Level 25", f = { lines } } }
-- -> { shared = { lines }, people = { { t, f = { own lines } } } }
function Tale.SplitShared(people)
    local shared, inAll = {}, {}
    for _, l in ipairs(people[1] and people[1].f or {}) do
        local all = true
        for i = 2, #people do
            local has = false
            for _, m in ipairs(people[i].f or {}) do if m == l then has = true break end end
            if not has then all = false break end
        end
        if all and not inAll[l] then inAll[l] = true shared[#shared + 1] = l end
    end
    local out = { shared = shared, people = {} }
    for _, p in ipairs(people) do
        local own = {}
        for _, l in ipairs(p.f or {}) do if not inAll[l] then own[#own + 1] = l end end
        out.people[#out.people + 1] = { t = p.t, f = own }
    end
    return out
end
-- the same as plain lines (the foot card, a reader with no blocks): a blank line between people
function Tale.FlatBlocks(blocks)
    local lines = {}
    for _, l in ipairs(blocks.shared or {}) do lines[#lines + 1] = l end
    for _, p in ipairs(blocks.people or {}) do
        if #lines > 0 then lines[#lines + 1] = "" end
        if p.t then lines[#lines + 1] = p.t end
        for _, l in ipairs(p.f or {}) do lines[#lines + 1] = l end
    end
    return lines
end
