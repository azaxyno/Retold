local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.1.0): the kinds of memory and how each is read
-- A kind is one entry:
--
--   ns.RegisterRecallKind(kind, {
--       read = fn(story, run, ctx) -> { memory, ... }
--       volume = true   (1.4.0, optional) a kind that reads only a living
--              volume's book; a volume's book is read by no other kind
--       live = fn(memory, story) -> group, facts      (optional) what is
--              true of it NOW (the find is still worn, the player has
--              grown), looked at only when it is about to be shown
--   })
--
-- A memory as a kind returns it: { tier = "silver" | "gold", id = what
-- makes it this memory and no other (hashed into its key), group = the
-- bank group that words it, facts, slots, who = whose it is, person = the
-- friend it is about (for the rest between two memories of one person),
-- quote = true and text for spoken words, moment = where it stands in
-- the book: { words = { plain words to look for in the book's pages, the
-- best first }, level = a level the book marks } (UI_Recall.lua opens the
-- book at the first page that holds one; none found, the front) }.
-- The moment is only kept while the memory shows: never saved.
--
-- `story` is the saved book with its own facts; `run` is its recording
-- when it still exists (a recording can be deleted while the book stays),
-- else nil. ctx is what every kind may need of the run, read once:
-- { events, chats, marks, party, me, known, judged }.
-- A kind reads saved facts and the run's log only. It NEVER reads the
-- book's text: a book told by an AI or freely told paraphrases.
-- Another kind is one more entry here; nothing else changes.
-- =========================================================
local RECALL = ns.RECALL
local Rc = ns.recall
local Talk = Rc.talk

function ns.RegisterRecallKind(kind, def)
    if type(kind) ~= "string" or type(def) ~= "table" or type(def.read) ~= "function" then return false end
    if not Rc.kinds[kind] then Rc.kindOrder[#Rc.kindOrder + 1] = kind end
    Rc.kinds[kind] = def
    return true
end

local function First(full) return Rc.First(full) end
local function Bare(item) return (ns.StripColors(tostring(item or "")):gsub("^%[", ""):gsub("%]$", ""):gsub("%s*[xX]%d+$", "")) end
-- "the Emberstone Staff", "Smite's Reaver": a find inside a sentence, and opening one
local function ItemSlots(name, slots)
    local W = ns.NarratorWords and ns.NarratorWords()
    slots.item = W and W.The and W.The(name) or name
    slots.Item = slots.item:gsub("^%l", string.upper)
    return slots
end
local function NumberWord(n)
    local num = ns.NarratorLexicon and ns.NarratorLexicon().numberWord or {}
    return num[tonumber(n) or 0] or tostring(n)
end
local function IsMe(ctx, name)
    return ctx.me and name and (ns.SameCharacter(name, ctx.me) or First(name) == First(ctx.me)) or false
end
local function IsBoss(story, name)
    if not name then return false end
    if type(story.bossInfo) == "table" and story.bossInfo[name] then return true end
    for _, b in ipairs(type(story.bossKills) == "table" and story.bossKills or {}) do
        if b == name then return true end
    end
    return false
end

-- ---------------------------------------------------------
-- (1.4, Recall 2.0, A-Q5) how well the player knows someone:
--   1 a kept companion; 2 a repeat partner (in two books or more, or two
--   moments of the solo road or more); 3 a one-run stranger. nil: no name.
-- A memory of a stranger is drawn only when the books read give no
-- memory of anyone better known (RecallBooks.lua).
-- ---------------------------------------------------------
function Rc.Familiar(name)
    if type(name) ~= "string" or name == "" then return nil end
    if ns.CompanionByName and ns.CompanionByName(name) then return 1 end
    if ((Rc.booksWith or {})[name:lower()] or 0) >= 2 then return 2 end
    local W = ns.WorldMemory
    if W and W.PersonHistory then
        local ok, h = pcall(W.PersonHistory, nil, name, nil, nil)
        if ok and type(h) == "table" and (tonumber(h.metCount) or 0) >= 2 then return 2 end
    end
    return 3
end

-- (1.4) the class of someone in the book, as a plain lower-case word for
-- the {class} slot ("a hunter"); never written into a bank line. nil when
-- the book does not know it.
function Rc.ClassWord(story, name)
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        if type(p) == "table" and type(p.name) == "string" and (ns.SameCharacter(p.name, name) or First(p.name) == First(name)) then
            local token = ns.ClassToken and (ns.ClassToken(p.classFile) or ns.ClassToken(p.class))
            if not token then return nil end
            local loc = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]
            return (type(loc) == "string" and loc ~= "" and loc or token:sub(1, 1) .. token:sub(2):lower()):lower()
        end
    end
    return nil
end

-- ---------------------------------------------------------
-- What every kind may need of one book, read once
-- ---------------------------------------------------------
function Rc.Context(story, run, o)
    local ctx = { me = ns.OwnerOf(story) or ns.Me(), party = {}, chats = {}, marks = {}, events = {}, person = o and o.person, personRole = o and o.personRole,
        ladderBooks = o and o.ladderBooks, ladderPlaces = o and o.ladderPlaces }
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        if type(p) == "table" and type(p.name) == "string" then
            ctx.party[p.name] = true
            ctx.size = (ctx.size or 0) + 1
        end
    end
    ctx.known = function(name)
        if ns.CompanionByName and ns.CompanionByName(name) then return true end
        if ((Rc.booksWith or {})[tostring(name):lower()] or 0) >= 2 then return true end
        -- (1.4) two moments of the solo road together count as well
        return Rc.On and Rc.On() and Rc.Familiar(name) == 2 or false
    end
    if run and ns.narrator and ns.narrator.Events then
        local ok, events = pcall(ns.narrator.Events, run)
        if ok and type(events) == "table" then ctx.events = events end
    end
    for _, e in ipairs(ctx.events) do
        if e.kind == "chat" then ctx.chats[#ctx.chats + 1] = e
        elseif e.kind == "highlight" and e.own and e.fromT then ctx.marks[#ctx.marks + 1] = e end
    end
    -- every party line judged once (RecallTalk.lua); owned and quote share it
    ctx.judged = {}
    local had = {}
    local function Judge(u)
        local key = tostring(u.who) .. "|" .. tostring(u.text)
        if had[key] then return end
        had[key] = true
        local ok, j = pcall(Talk.Judge, u, ctx)
        if ok and type(j) == "table" then ctx.judged[#ctx.judged + 1] = { u = u, j = j } end
    end
    for _, u in ipairs(ctx.chats) do Judge(u) end
    -- the player's own marked moments and the talk the book's short tale
    -- kept stay with the book when the recording is gone
    for _, h in ipairs(type(story.highlights) == "table" and story.highlights or {}) do
        if type(h) == "table" and h.own then
            for _, l in ipairs(type(h.lines) == "table" and h.lines or {}) do
                if type(l) == "table" and l.who and l.text and l.ch ~= "Emote" then Judge({ who = l.who, text = l.text, marked = true }) end
            end
        end
    end
    for _, sc in ipairs(type(story.taleScenes) == "table" and story.taleScenes or {}) do
        for _, card in ipairs(type(sc) == "table" and type(sc.talk) == "table" and sc.talk or {}) do
            for _, l in ipairs(type(card) == "table" and type(card.lines) == "table" and card.lines or {}) do
                if type(l) == "table" and l.who and l.text then Judge({ who = l.who, text = l.text, card = true }) end
            end
        end
    end
    -- (1.4) the banters of the run, read once (RecallTalk.lua)
    if Talk.Banters then pcall(Talk.Banters, ctx) end
    -- (1.4, Round C) a quote that is not gold, with nothing happening around
    -- it, is not shown as a quote ("loose"). Never a marked line, a chant,
    -- words said in character (chosen like a mark), an owning-up, a cry
    -- beside a fall, the walk back, or a line of a banter
    -- (its answer is what was happening). Decided once here, so every kind
    -- that reads a party line (quote, a companion's best line) agrees.
    if Rc.On and Rc.On() then
        for _, x in ipairs(ctx.judged) do
            local j = x.j
            if j.tier == "silver" and not j.anchor and not (j.marked or j.chant or j.owned or j.panicFall or j.walk or j.storied)
                and not (ctx.inBanter and ctx.inBanter[x.u]) then
                x.j = { drop = "loose", text = j.text, score = j.score, parts = j.parts, was = j }
            end
        end
    end
    return ctx
end

-- (1.4, Round C) a quote told with what was happening: the anchor's group
-- and its facts and slots. base is "quote.anchor" or "banter.anchor"; own
-- adds ".own" (the player's own words). nil when the anchor cannot be
-- told (a foe that is no one name).
function Rc.AnchorWords(a, story, ctx, base, own)
    if type(a) ~= "table" then return nil end
    local g = base .. "." .. a.kind .. (a.before and ".before" or "") .. (own and ".own" or "")
    local facts, slots, word = { quote = true, anchor = true }, {}, nil
    if a.kind == "bosskill" then
        facts.foe, slots.foe, word = true, Rc.FoeWord and Rc.FoeWord(a.foe, story, ctx.events) or a.foe, a.foe
    elseif a.kind == "fall" then
        facts.fallen, slots.fallen, word = true, First(a.who), First(a.who)
    elseif a.kind == "loot" then
        facts.item = true
        ItemSlots(Bare(a.item), slots)
        word = Bare(a.item)
    end
    if base == "banter.anchor" then facts.banter = true end
    return g, facts, slots, word
end

-- A book of some kind may hold its memories to a bar of its own (a raid
-- night: RecallRaid.lua). fn(story, run, ctx) returns nil when the book
-- is not its business, false when the book tells no memory at all, or a
-- function(memory) that says which memories pass.
Rc.bars = {}
function ns.RegisterRecallBar(fn)
    if type(fn) == "function" then Rc.bars[#Rc.bars + 1] = fn end
end

-- Every memory of a book that passes the bar, each with its key
function Rc.Read(story, run, o)
    local ctx = Rc.Context(story, run, o)
    local out, had = {}, {}
    local pass = {}
    for _, fn in ipairs(Rc.bars) do
        local ok, bar = pcall(fn, story, run, ctx)
        if ok and bar == false then return out, ctx end
        if ok and type(bar) == "function" then pass[#pass + 1] = bar end
    end
    local function Passes(m)
        for _, bar in ipairs(pass) do
            local ok, yes = pcall(bar, m)
            if not ok or not yes then return false end
        end
        return true
    end
    -- (1.4.0) a living volume's book is read only by the kinds made for it
    -- (RecallRoad.lua), and those kinds read nothing else
    local volume = story.volumeId ~= nil
    for _, kind in ipairs(Rc.kindOrder) do
        local def = Rc.kinds[kind]
        if (def.volume and true or false) ~= volume then
            -- not this book's kind
        else
        local ok, list = pcall(def.read, story, run, ctx)
        if not ok then
            ns.Debug("error", "memory kind " .. kind .. ": " .. tostring(list))
        else
            for _, m in ipairs(type(list) == "table" and list or {}) do
                if m.tier and m.group then
                    m.kind, m.storyId = kind, story.id
                    m.key = tostring(story.id) .. ":" .. kind .. ":" .. Rc.Hash(tostring(m.id))
                    -- (1.4, A-Q5) how well the player knows whom it is about
                    if Rc.On and Rc.On() and m.person and not m.fam then m.fam = Rc.Familiar(m.person) end
                    if not had[m.key] and Passes(m) then
                        had[m.key] = true
                        out[#out + 1] = m
                    end
                end
            end
        end
        end
    end
    return out, ctx
end

-- ---------------------------------------------------------
-- owned: a friend owning up to a slip
-- ---------------------------------------------------------
ns.RegisterRecallKind("owned", { read = function(story, run, ctx)
    local out = {}
    for _, x in ipairs(ctx.judged) do
        local j, u = x.j, x.u
        if j.owned and j.tier and not j.own then
            local m = { tier = j.tied and ((j.said or 0) >= RECALL.talk.ownedGold and "gold" or "silver") or j.tier, id = u.who .. "|" .. u.text, quote = true, text = j.text,
                who = u.who, person = u.who, score = j.score,
                group = (j.tied == "wipe" and "owned.wipe") or (j.tied == "fall" and "owned.fall") or "owned.plain",
                facts = { quote = true, [j.tied or "plain"] = true }, slots = {}, moment = { words = { j.text } } }
            -- (after a wipe: what laid them low, and how many they were)
            if j.tied == "wipe" then
                if j.tiedFoe then m.facts.foe, m.slots.foe = true, j.tiedFoe m.moment.words[2] = j.tiedFoe end
                if (ctx.size or 0) >= 2 then m.facts.size, m.slots.size = true, NumberWord(ctx.size) end
            end
            -- (1.3, RecallFalls.lua) after their own fall: what the foe struck them with
            if j.tied == "fall" and Rc.On and Rc.On() and j.tiedFall and j.tiedWho
                and (ns.SameCharacter(j.tiedWho, u.who) or First(j.tiedWho) == First(u.who)) then
                local foe
                for i, e in ipairs(ctx.events) do
                    if e == j.tiedFall then foe = Rc.FallFoe(ctx.events, i) break end
                end
                local hook = Rc.Prop(foe, story, ctx.events)
                if hook then
                    m.group = "owned.fall.hook"
                    m.facts.foe, m.facts.hook = true, true
                    m.slots.foe, m.slots.hook = Rc.FoeWord(foe, story, ctx.events), hook
                    m.moment.words[2] = foe
                end
            end
            out[#out + 1] = m
        end
    end
    return out
end })

-- ---------------------------------------------------------
-- quote: a party line; a chant with what it was answered with
-- ---------------------------------------------------------
ns.RegisterRecallKind("quote", { read = function(story, run, ctx)
    local out = {}
    local Ex = ns.narratorExchanges
    for _, x in ipairs(ctx.judged) do
        local j, u = x.j, x.u
        if j.tier and not (j.owned and not j.own) and not (ctx.inBanter and ctx.inBanter[u]) then
            local m = { tier = j.tier, id = u.who .. "|" .. u.text, quote = true, text = j.text, who = u.who,
                person = (not j.own) and u.who or nil, score = j.score, facts = { quote = true }, slots = {}, moment = { words = { j.text } } }
            if j.chant then
                m.group = j.own and "chant.own" or "chant.other"
                -- (1.3) a second voice took it up: the one who began it, and who echoed
                local echo = (not j.own) and Rc.On and Rc.On() and Rc.EchoOf and Rc.EchoOf(ctx, u)
                if echo then
                    m.group, m.facts.answered, m.slots.replier = "chant.echoed", true, First(echo.who)
                else
                    -- what the next voice answered it with
                    if u.t and Ex and Ex.ReplyOf then
                        for _, c in ipairs(ctx.chats) do
                            if c.t and c.t > u.t and c.t - u.t <= RECALL.talk.laughWithin and c.who ~= u.who then
                                local ok, r = pcall(Ex.ReplyOf, { text = c.text })
                                if ok and r then
                                    m.group, m.facts.answered, m.slots.replier = "chant.answered", true, First(c.who)
                                end
                                break
                            end
                        end
                    end
                    -- (1.3) right before a lord's fight began
                    if m.group ~= "chant.answered" and not j.own and Rc.On and Rc.On() and u.t then
                        for _, e in ipairs(ctx.events) do
                            if e.kind == "engage" and e.t and e.t >= u.t and e.t - u.t <= RECALL.talk.beforeWithin and e.foe and e.foe ~= "" then
                                m.group, m.facts.before, m.facts.foe = "chant.before", true, true
                                m.slots.foe = Rc.FoeWord(e.foe, story, ctx.events)
                                m.moment.words[2] = e.foe
                                break
                            end
                        end
                    end
                end
            elseif j.own then
                m.group = "quote.own"
                -- (1.3) your own cry beside a fall, or your own words on the walk back
                if j.panicFall then m.group, m.facts.panic = "quote.own.panic", true
                elseif j.walk then m.group, m.facts.spirits = "quote.own.spirits", true end
            elseif j.panicFall then
                -- (1.3) a cry in capitals beside a fall; the foe only where the log ties it
                m.group, m.facts.panic = "quote.panic", true
                for i, e in ipairs(ctx.events) do
                    if e == j.panicFall then
                        local foe = Rc.FallFoe and Rc.FallFoe(ctx.events, i)
                        if foe and foe ~= "" and not foe:find(",", 1, true) and not foe:find(" and ", 1, true) then
                            m.facts.foe, m.slots.foe = true, Rc.FoeWord(foe, story, ctx.events)
                            m.moment.words[2] = foe
                        end
                        break
                    end
                end
            elseif j.walk then
                -- (1.3) said on the walk back after a whole-party fall
                m.facts.spirits = true
                m.group = j.walk == "long" and "quote.spirits.long" or "quote.spirits"
                if j.walk == "long" then m.facts.longWay = true end
            elseif ctx.known(u.who) then m.group = "quote.companion"
            else
                m.group = "quote.stranger"
                -- (1.4, A-Q5) a one-run stranger is told by class, the name faded
                local class = Rc.On and Rc.On() and Rc.ClassWord(story, u.who)
                if class then m.group, m.facts.class, m.slots.class = "quote.stranger.class", true, class end
            end
            -- (1.4, Round C) a plain quote is told with what was happening
            -- around it (a chant, a cry and the walk back keep their own)
            local plain = { ["quote.own"] = true, ["quote.companion"] = true, ["quote.stranger"] = true, ["quote.stranger.class"] = true }
            if j.anchor and plain[m.group] then
                local g, facts, slots, word = Rc.AnchorWords(j.anchor, story, ctx, "quote.anchor", j.own)
                if g and ns.BankLines("recall", g, facts) then
                    -- (a one-run stranger keeps the faded name: "a hunter")
                    if m.slots.class then slots.who = ns.NarratorWords and ns.NarratorWords().A and ns.NarratorWords().A(m.slots.class) or ("a " .. m.slots.class) end
                    m.group, m.facts, m.anchor = g, facts, j.anchor
                    for k, v in pairs(slots) do m.slots[k] = v end
                    if word then m.moment.words[2] = word end
                end
            end
            out[#out + 1] = m
        end
    end
    return out
end })

-- ---------------------------------------------------------
-- banter (1.4, Recall 2.0, A-Q3): a line and the answer it drew, two
-- voices (RecallTalk.lua Talk.Banters). One voice a line on the screen,
-- each at most RECALL.talk.banterLetters letters; never on a flight.
-- "you" stands for the player's own voice in the who-line.
-- ---------------------------------------------------------
ns.RegisterRecallKind("banter", { read = function(story, run, ctx)
    local out = {}
    for _, x in ipairs(ctx.banters or {}) do
        local a, b = x.a, x.b
        local aOwn, bOwn = IsMe(ctx, a.u.who), IsMe(ctx, b.u.who)
        local person = (not aOwn) and a.u.who or ((not bOwn) and b.u.who or nil)
        if person and not aOwn and not bOwn and Rc.Familiar and (Rc.Familiar(b.u.who) or 3) < (Rc.Familiar(a.u.who) or 3) then person = b.u.who end
        local score = (tonumber(a.j.score) or 0) + 2 + ((tonumber(b.j.score) or 0) >= RECALL.talk.silver and 2 or 0)
        local m = { tier = (a.j.tier == "gold" or b.j.tier) and "gold" or "silver",
            id = "banter|" .. a.u.who .. "|" .. a.u.text .. "|" .. b.u.who, quote = true, text = a.j.text, text2 = b.j.text,
            who = a.u.who, person = person, score = score, group = "banter", facts = { quote = true, banter = true },
            slots = { who = aOwn and "you" or First(a.u.who), replier = bOwn and "you" or First(b.u.who) },
            moment = { words = { a.j.text, b.j.text } } }
        -- (1.4, Round C) what was happening around either line
        local an = a.j.anchor or b.j.anchor or (Rc.On and Rc.On() and a.u.t and Talk.Anchor and Talk.Anchor(ctx, a.u.t, ctx.me)) or nil
        if an then
            local g, facts, slots = Rc.AnchorWords(an, story, ctx, "banter.anchor", false)
            if g and ns.BankLines("recall", g, facts) then
                m.group, m.facts, m.anchor = g, facts, an
                for k, v in pairs(slots) do m.slots[k] = v end
            end
        end
        out[#out + 1] = m
    end
    return out
end })

-- ---------------------------------------------------------
-- find: a rare find that is gear, or the item of the run
-- ---------------------------------------------------------
local GEAR = { [2] = true, [4] = true }     -- the game's item classes: weapon, armor

local function Equipped(id)
    local fn = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
    if not fn then return nil end
    local ok, v = pcall(fn, id)
    if not ok then return nil end
    return ns.SafeBool(v) and true or false
end
local function Carried(id)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not fn then return nil end
    local ok, n = pcall(fn, id, true)
    n = ok and ns.SafeNum(n) or nil
    if not n then return nil end
    return n > 0
end

-- Did the player choose Need on it and lose it to someone else? The Full
-- Log keeps "won roll; <name> chose Need" in the source of a win.
local function LostNeed(ctx, source)
    return Rc.LostNeed(ctx, source)
end
function Rc.LostNeed(ctx, source)
    local rest = type(source) == "string" and source:match("^won[^;]*;%s*(.+)$")
    if not rest then return false end
    for part in (rest .. ","):gmatch("%s*([^,]-)%s*,") do
        local who = part:match("^(.-) chose Need$")
        if who and IsMe(ctx, who) then return true end
    end
    return false
end

-- One find a book, at most: what the player still wears, then the item
-- of the run, then a companion's drop. The rest are not remembered.
ns.RegisterRecallKind("find", {
    read = function(story, run, ctx)
        local list = {}
        local best = ns.narrator and ns.narrator.BestItem and ns.narrator.BestItem(story)
        for n, it in ipairs(type(story.keyLoot) == "table" and story.keyLoot or {}) do
            if type(it) == "table" then
                local name = Bare(it.plain or it.colored)
                local q = tonumber(it.q) or 0
                local gear = q >= 3 and GEAR[tonumber(it.cls) or 0]
                local isBest = best and best.name == name and GEAR[tonumber(it.cls) or 0]
                local foe = type(it.source) == "string" and it.source:match("^from (.+)$") or nil
                local boss = IsBoss(story, foe)
                -- (worth a memory: worn when the book was written, rare or better, or a boss's drop;
                -- never the item of the run that was only a plain uncommon)
                local worthy = it.worn or q >= RECALL.goneQuality or boss
                -- (1.4, Neon sign-off B7) with the chronicler on: a lord's drop of rare or better only
                if Rc.On and Rc.On() then worthy = boss and q >= RECALL.goneQuality end
                if name ~= "" and (gear or isBest) and worthy then
                    local mine = IsMe(ctx, it.looter)
                    -- (a friend's find is told only of a companion: kept, or in two books or more)
                    local friend = (not mine) and (it.looter or "") ~= "" and ctx.known(it.looter)
                    if mine or friend then
                        local lost = (not mine) and LostNeed(ctx, it.source) or nil
                        local m = { tier = (mine and it.worn and boss) and "gold" or "silver", id = tostring(it.id or name) .. "|" .. tostring(it.looter),
                            who = it.looter, person = (not mine) and it.looter or nil,
                            group = mine and "find.plain" or "find.friend",
                            slots = ItemSlots(name, { foe = foe }), item = tonumber(it.id), mine = mine, q = q,
                            facts = { item = true, foe = foe and true or nil, boss = boss or nil, lostRoll = lost or nil },
                            moment = { words = { name, foe } },
                            -- (1.4, A-Q5) plain gear worn but neither rare nor a lord's: true and flat
                            filler = (q < RECALL.goneQuality and not boss and not lost) or nil }
                        local rank = (mine and it.worn and 1) or (isBest and 2) or (boss and 3) or (lost and 3) or 4
                        list[#list + 1] = { m = m, rank = rank, q = q, n = n }
                    end
                end
            end
        end
        table.sort(list, function(a, b)
            if a.rank ~= b.rank then return a.rank < b.rank end
            if a.q ~= b.q then return a.q > b.q end
            return a.n < b.n
        end)
        return list[1] and { list[1].m } or {}
    end,
    -- what became of it: worn now, kept in the bags or the bank, or gone.
    -- A book from before the item's id was kept never speaks of now.
    -- A find that is gone is told only if it was worth it (rare or better, or a boss's drop)
    -- or the book is old: otherwise false, and the memory is dropped.
    live = function(m, story)
        if not (m.mine and m.item) then return nil end
        local worn = Equipped(m.item)
        local f = {}
        for k, v in pairs(m.facts) do f[k] = v end
        if worn then f.worn = true return "find.worn", f end
        local kept = Carried(m.item)
        if kept then f.kept = true return "find.kept", f end
        if worn == false and kept == false then
            local ended = story and (tonumber(story.endTime) or tonumber(story.lastSeen) or tonumber(story.startTime))
            local old = ended and time() - ended > RECALL.goneAge
            if not ((tonumber(m.q) or 0) >= RECALL.goneQuality or m.facts.boss or old) then return false end
            f.gone = true
            return "find.gone", f
        end
        return nil
    end,
})

-- ---------------------------------------------------------
-- left: loot nobody took
-- ---------------------------------------------------------
ns.RegisterRecallKind("left", { read = function(story, run, ctx)
    local out, taken = {}, {}
    for _, it in ipairs(type(story.keyLoot) == "table" and story.keyLoot or {}) do
        if type(it) == "table" then taken[Bare(it.plain or it.colored)] = true end
    end
    for _, e in ipairs(ctx.events) do
        -- (an item somebody took after all is no longer left behind)
        if e.kind == "left" and e.item and not taken[Bare(e.item)] then
            local lord = Rc.IsLord and e.foe and Rc.IsLord(e.foe, story, ctx.events) or nil
            out[#out + 1] = { tier = "silver", id = Bare(e.item), group = "left.behind", facts = { item = true }, lord = lord or nil,
                slots = ItemSlots(Bare(e.item), { foe = e.foe }), moment = { words = { Bare(e.item), e.foe } } }
        end
    end
    return out
end })

-- ---------------------------------------------------------
-- wall: a wipe and whether the foe fell after; the hardest fight
-- ---------------------------------------------------------
RECALL.hardestSecs = 90   -- seconds a fight must hold out to be "the hard one" (a wipe makes it one too)

ns.RegisterRecallKind("wall", { read = function(story, run, ctx)
    local out, had = {}, {}
    for i, e in ipairs(ctx.events) do
        if e.kind == "wipe" and e.foe and not had[e.foe] then
            had[e.foe] = true
            local won = false
            for k = i + 1, #ctx.events do
                if ctx.events[k].kind == "bosskill" and ctx.events[k].foe == e.foe then won = true break end
            end
            local m = { tier = won and "gold" or "silver", id = "wipe|" .. e.foe, group = won and "wall.won" or "wall.lost",
                facts = { foe = true, won = won or nil }, slots = { foe = e.foe, size = NumberWord(ctx.size or 0) }, moment = { words = { e.foe } } }
            -- (1.3, RecallShape.lua) a lord who turned you back: how many tries, a clean win, talk on the way back
            if won and Rc.On and Rc.On() and Rc.WallWon then Rc.WallWon(m, story, run, ctx) end
            out[#out + 1] = m
        end
    end
    local R = ns.narrator
    if R and R.Bosses and R.Hardest and #ctx.events > 0 then
        local ok, hard = pcall(function() return R.Hardest(R.Bosses(ctx.events)) end)
        -- (the hardest fight is told only when it was one: it held out over
        -- a minute and a half, or it cost a death or a wipe)
        local long = ok and type(hard) == "table" and ((tonumber(hard.dur) or 0) > RECALL.hardestSecs or (hard.failed or 0) > 0)
        if long and hard.foe and hard.killed and not had[hard.foe] then
            out[#out + 1] = { tier = "silver", id = "hardest|" .. hard.foe, group = "wall.hardest", facts = { foe = true },
                slots = { foe = hard.foe }, moment = { words = { hard.foe } } }
        end
    end
    return out
end })

-- ---------------------------------------------------------
-- clear: a dungeon seen through
-- ---------------------------------------------------------
RECALL.clearMin = 3     -- bosses down for a dungeon to count as seen through

ns.RegisterRecallKind("clear", { read = function(story, run, ctx)
    local kills = type(story.bossKills) == "table" and story.bossKills or {}
    if story.kind ~= "dungeon" or #kills < RECALL.clearMin then return {} end
    local clean = (tonumber(story.deaths) or 0) == 0 and (tonumber(story.wipes) or 0) == 0
    return { { tier = clean and "gold" or "silver", id = "clear", group = clean and "clear.clean" or "clear.rough",
        facts = { bosses = true }, slots = { n = NumberWord(#kills), last = kills[#kills], size = NumberWord(ctx.size or 0) },
        moment = { words = { kills[#kills] } } } }
end })

-- ---------------------------------------------------------
-- fall: alone, laid low by a foe with a name
-- ---------------------------------------------------------
RECALL.grown = 5        -- levels on for "it would not, now"
RECALL.steps = 2        -- a book tells of growing stronger from this many steps up
RECALL.marks = { 10, 20, 30, 40, 50, 60 }  -- (1.4) the milestones a book's step is told at

ns.RegisterRecallKind("fall", {
    read = function(story, run, ctx)
        local out = {}
        if (ctx.size or 0) > 1 then return out end
        for _, e in ipairs(ctx.events) do
            if e.kind == "death" and e.foe and IsMe(ctx, e.who)
                and not (Rc.LordsOnly and Rc.LordsOnly(story) and not Rc.IsLord(e.foe, story, ctx.events)) then
                local m = { tier = "silver", id = "fall|" .. e.foe, group = "fall.plain", facts = { foe = true },
                    slots = { foe = ns.NarratorWords and ns.NarratorWords().A(e.foe) or e.foe, level = story.levelStart },
                    level = tonumber(story.levelStart), moment = { words = { e.foe } } }
                -- (1.3, RecallFalls.lua) what it struck you with, where the lord or his kind says
                local hook = Rc.On and Rc.On() and Rc.Prop(e.foe, story, ctx.events)
                if hook then
                    m.group, m.facts.hook, m.slots.hook, m.slots.foe = "fall.hook", true, hook, Rc.FoeWord(e.foe, story, ctx.events)
                    m.hookKey = Rc.HookKey and Rc.HookKey(e.foe, hook) or nil
                end
                out[#out + 1] = m
            end
        end
        return out
    end,
    live = function(m)
        local now = UnitLevel and ns.SafeNum(UnitLevel("player")) or nil
        if m.level and now and now >= m.level + RECALL.grown then
            return "fall.grown", { foe = true, grown = true }
        end
        return nil
    end,
})

-- ---------------------------------------------------------
-- first: a pet named, a feat, a step up
-- ---------------------------------------------------------
ns.RegisterRecallKind("first", { read = function(story, run, ctx)
    local out = {}
    for _, text in ipairs(type(story.milestones) == "table" and story.milestones or {}) do
        if type(text) == "string" then
            local old, new = text:match(" renamed a pet: (.-) is now (.+)$")
            local pet = text:match(" tamed a new pet: (.+)$")
            local feat = text:match(" earned the achievement (.+)$")
            if old then
                out[#out + 1] = { tier = "gold", id = "renamed|" .. new, group = "first.renamed", facts = { pet = true },
                    slots = { old = old, pet = new }, moment = { words = { new } } }
            elseif pet then
                out[#out + 1] = { tier = "gold", id = "pet|" .. pet, group = "first.pet", facts = { pet = true },
                    slots = { pet = (pet:gsub("%s*%(.-%)$", "")) }, moment = { words = { (pet:gsub("%s*%(.-%)$", "")) } } }
            elseif feat then
                out[#out + 1] = { tier = "silver", id = "feat|" .. feat, group = "first.feat", facts = { feat = true }, slots = { feat = feat },
                    moment = { words = { feat } }, filler = true }
            end
        end
    end
    local from, to = tonumber(story.levelStart), tonumber(story.levelEnd)
    -- (1.4, Recall 2.0, A-Q7) with the chronicler on, a book tells of a
    -- step only when it crossed a milestone (RECALL.marks); a book that
    -- only left the player a little stronger tells nothing of it
    if from and to and Rc.On and Rc.On() then
        local mark
        for _, L in ipairs(RECALL.marks) do
            if from < L and to >= L then mark = L end
        end
        if mark then
            out[#out + 1] = { tier = "silver", id = "mark|" .. mark, group = "first.mark", facts = { step = true, mark = true },
                slots = {}, moment = { level = mark } }
        end
    -- (one step up is every other book: only a book that left the player
    -- clearly stronger tells of it, and the count is said as a word)
    elseif from and to and to - from >= RECALL.steps then
        out[#out + 1] = { tier = "silver", id = "step|" .. to, group = "first.step", facts = { step = true, company = (ctx.size or 0) > 1 or nil },
            slots = { steps = NumberWord(to - from) }, moment = { level = to } }
    end
    return out
end })

-- ---------------------------------------------------------
-- world: what a great foe of that run said
-- ---------------------------------------------------------
-- A nameless voice of a fight is "a Forest Spirit", never a bare name; a
-- title or an article already says it ("Lord Serpent", "The Warden"), and
-- a name of one word is somebody's own ("Chol'aruk")
RECALL.voiceTitles = { the = true, lord = true, lady = true, captain = true, archmage = true, high = true, overlord = true, chief = true,
    deathstalker = true, commander = true, general = true, king = true, queen = true, prince = true, princess = true, baron = true,
    baroness = true, warlord = true, elder = true, sergeant = true, lieutenant = true, marshal = true, sir = true, magistrate = true }
local function Voice(name)
    name = tostring(name or "")
    local first = (name:match("^(%a+)") or ""):lower()
    if RECALL.voiceTitles[first] or not name:find("%s") then return name end
    local W = ns.NarratorWords and ns.NarratorWords()
    return W and W.A and W.A(name) or name
end

ns.RegisterRecallKind("world", { read = function(story, run, ctx)
    local out, had, spoke = {}, {}, {}
    local S = ns.narratorSpeech
    -- a creature that speaks again and again is a bark of trash, not a voice
    for _, e in ipairs(ctx.events) do
        if e.kind == "npc" and e.who then spoke[e.who] = (spoke[e.who] or 0) + 1 end
    end
    -- only a dungeon or a raid has a memorable voice; an open road never does
    local inside = story.kind == "dungeon" or story.kind == "raid"
    for _, e in ipairs(ctx.events) do
        -- (a great foe of the run, or a lone named voice raised in a fight
        -- inside a dungeon or raid: never the talk of a town, never a bark)
        if e.kind == "npc" and e.who and e.text and not had[e.who]
            and (IsBoss(story, e.who) or (inside and e.combat and spoke[e.who] == 1)) then
            local text = S and S.Clean(e.text) or e.text
            local words = select(2, text:gsub("[%w']+", ""))
            if words >= RECALL.talk.minWords and #text <= RECALL.talk.maxLetters then
                had[e.who] = true
                local boss = IsBoss(story, e.who)
                out[#out + 1] = { tier = "silver", id = e.who .. "|" .. e.text, quote = true, text = Talk.Tidy(text), who = e.who,
                    group = boss and "world.boss" or "world.voice", facts = { quote = true, boss = boss or nil, voice = (not boss) or nil }, slots = { who = boss and e.who or Voice(e.who) },
                    moment = { words = { Talk.Tidy(text), e.who } } }
            end
        end
    end
    return out
end })

-- ---------------------------------------------------------
-- person: a reunion; the last book shared, or where they first met
-- ---------------------------------------------------------
-- (1.3: the last book may instead tell what happened to them there, on
-- the seeded draw: Rc.CallbackOf, Rc.Callback in RecallFalls.lua)
ns.RegisterRecallKind("person", {
    read = function(story, run, ctx)
        if not (ctx.person and ctx.personRole) then return {} end
        -- (1.4, Recall 2.0) a reunion's ladder: every rung this book holds
        if tostring(ctx.personRole):find("^ladder") then return Rc.RungsOf and Rc.RungsOf(story, run, ctx) or {} end
        local m = { tier = "silver", id = "person|" .. ctx.personRole .. "|" .. tostring(ctx.person):lower(), who = ctx.person, person = ctx.person,
            group = "person." .. ctx.personRole, facts = { person = true }, slots = { who = First(ctx.person) } }
        local cb = Rc.CallbackOf and Rc.CallbackOf(story, ctx)
        if cb then
            m.callback = cb
            for k, v in pairs(cb.slots) do m.slots[k] = v end
        end
        return { m }
    end,
    live = function(m, story, seed)
        if not Rc.Callback then return nil end
        return Rc.Callback(m, seed)
    end,
})

-- ---------------------------------------------------------
-- (1.4, Round C) memories of plain fact: what someone did for you, or you
-- for them, read from the run's own lines (no typed words, so never dull).
-- Names are matched as the bonds of a companion are (Bonds.lua: first
-- names). One memory a person a book. In character they read as deeds:
--   raised   "Mira brought you back to your feet in the Deadmines."
--   saved    "Thal caught you at the edge in Wailing Caverns."
--   rescued  "You caught Mira at the edge in Shadowfang Keep." (silver only)
-- Gold when the deed stood within RECALL.talk.afterDeed before a lord's
-- fall (they raised you and the lord then fell).
-- ---------------------------------------------------------
local function InParty(ctx, name)
    if type(name) ~= "string" or name == "" then return nil end
    if ctx.party[name] then return name end
    for full in pairs(ctx.party) do
        if First(full) == First(name) then return full end
    end
    return nil
end
local function LordFellSoon(ctx, t)
    if not t then return false end
    for _, e in ipairs(ctx.events) do
        if e.kind == "bosskill" and e.t and e.t >= t and e.t - t <= RECALL.talk.afterDeed then return true end
    end
    return false
end
local function Deeds(story, ctx, test)
    local out, had = {}, {}
    if not (Rc.On and Rc.On()) or (ctx.size or 0) < 2 then return out end
    for _, e in ipairs(ctx.events) do
        local friend, kind = test(e)
        friend = friend and InParty(ctx, friend)
        if friend and not IsMe(ctx, friend) and not had[First(friend)] then
            had[First(friend)] = true
            local gold = kind ~= "rescued" and LordFellSoon(ctx, e.t)
            out[#out + 1] = { tier = gold and "gold" or "silver", id = kind .. "|" .. First(friend):lower(), who = friend, person = friend,
                group = "deed." .. kind, facts = { deed = true, [kind] = true }, slots = { who = First(friend) },
                moment = { words = { First(friend) } } }
        end
    end
    return out
end
ns.RegisterRecallKind("raised", { read = function(story, run, ctx)
    return Deeds(story, ctx, function(e)
        if e.kind == "rez" and e.who and IsMe(ctx, e.target) then return e.who, "raised" end
    end)
end })
ns.RegisterRecallKind("saved", { read = function(story, run, ctx)
    return Deeds(story, ctx, function(e)
        if e.kind == "saved" and e.by and IsMe(ctx, e.who) then return e.by, "saved" end
    end)
end })
ns.RegisterRecallKind("rescued", { read = function(story, run, ctx)
    return Deeds(story, ctx, function(e)
        if e.kind == "saved" and e.who and e.by and IsMe(ctx, e.by) then return e.who, "rescued" end
    end)
end })
