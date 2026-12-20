local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.1.0): a memory in words
-- RecallKinds.lua finds a memory as plain facts (who, what, where). This
-- file words it from the bank (Stories/Banks/Bank_Recall.lua):
--
--   Rc.Place(story)    where the book is set, as it reads in a sentence
--   Rc.When(age)       "four nights ago", "last week" ...
--   Rc.Short(m, story, slots, group, facts, seed)
--                      the short form (flights), or nil when none fits
--   Rc.Word(m, story, trigger, st, now, seed)
--                      the memory as the screen gets it
--
-- A wording is picked by what the memory holds: "<group>.foe" when the
-- foe has a name, "<group>.size" when the party's size is known. A tail
-- is added to at most one memory in three, and only when its fact holds
-- (a friend's words, from someone met in this one book only or in more).
-- Nothing is kept here and no fact is made up: only the wording changes,
-- so a later in-character telling touches the bank alone.
-- =========================================================
local RECALL = ns.RECALL
local Rc = ns.recall
local DAY = 86400
local First = Rc.First

RECALL.tailOneIn = 3        -- a tail on at most one memory in this many
-- the groups a tail may follow (a friend's own words: after a find it
-- read as if it spoke of the thing)
RECALL.tailAfter = { ["owned.plain"] = true, ["owned.fall"] = true, ["owned.fall.hook"] = true, ["quote.companion"] = true, ["quote.stranger"] = true }

-- An inner thought: one quiet line of the player's own after a memory,
-- now and then. It needs a fact the book keeps (the bank's "thought.*"
-- groups), never on a flight, never beside a tail, and never twice within
-- the last few memories.
RECALL.thought = { pct = 17, gap = 5 }

local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end

-- (1.3) A foe's name as a line may say it, only while the chronicler is on
-- (off, Say is ns.BankSay and every memory is the 1.2.0 memory):
--   * a name that begins with "The" keeps its capital only where it opens
--     a sentence ("but the Pale Sentry fell in the end");
--   * a creature named after the place loses that word in a line that
--     already says the place ("Back in Blackfathom Deeps ... a Sea
--     Witch's barbed trident"). A lord's own name is trimmed only when two
--     words or more are left of it.
-- Only the slot's own text changes, before it goes into the wording: a
-- quote is never touched.
RECALL.foeSlots = { foe = true, Foe = true, last = true }
-- opening words of a place that are no name of its own
RECALL.placeEchoSkip = { the = true, temple = true, ruins = true, caverns = true, old = true, lower = true, upper = true, lost = true }
RECALL.placeEchoMin = 4     -- and the word needs this many letters

function Rc.FoeTrim(foe, place)
    foe, place = tostring(foe or ""), (tostring(place or ""):gsub("^[Tt]he%s+", ""))
    if foe == "" or place == "" then return nil end
    local article, name = foe:match("^([Aa]n?)%s+(.+)$")
    if not article then article, name = foe:match("^([Tt]he)%s+(.+)$") end
    name = name or foe
    local low, rest = name:lower(), nil
    if low:sub(1, #place + 1) == place:lower() .. " " then
        rest = name:sub(#place + 2)
    else
        local word = place:match("^(%S+)")
        if word and #word >= RECALL.placeEchoMin and not RECALL.placeEchoSkip[word:lower()] and low:sub(1, #word + 1) == word:lower() .. " " then
            rest = name:sub(#word + 2)
        end
    end
    rest = rest and (rest:gsub("^%s+", ""))
    if not rest or rest == "" then return nil end
    if not article then
        -- a lord's own name: never down to one bare word
        if not rest:find("%S%s+%S") then return nil end
        return rest
    end
    if article:lower() == "the" then return article .. " " .. rest end
    local a = rest:find("^[AEIOUaeiou]") and "an" or "a"
    if article:sub(1, 1) == "A" then a = Cap(a) end
    return a .. " " .. rest
end

local function Say(group, facts, slots, seed, ring)
    local text, at = ns.BankSay("recall", group, facts, slots, seed, ring)
    text = ns.PossessiveS(text)
    if not (text and Rc.On and Rc.On() and type(slots) == "table") then return text, at end
    local lines = ns.BankLines("recall", group, facts)
    local frame = type(lines) == "table" and lines[at] or nil
    if type(frame) ~= "string" then return text, at end
    local touched
    for k in pairs(RECALL.foeSlots) do if slots[k] and frame:find("{" .. k .. "}", 1, true) then touched = true end end
    if not touched then return text, at end
    local saysPlace = slots.place and (frame:find("{place}", 1, true) or frame:find("{Place}", 1, true))
    local out = frame:gsub("()({(%w+)})", function(pos, _, k)
        local v = slots[k]
        if v == nil then return "" end
        v = tostring(v)
        if not RECALL.foeSlots[k] then return v end
        if saysPlace then v = Rc.FoeTrim(v, slots.place) or v end
        local opens = pos == 1 or frame:sub(1, pos - 1):find("[%.%!%?]%s+$") ~= nil
        if k == "Foe" or opens then return Cap(v) end
        return (v:gsub("^The ", "the "))
    end)
    return ns.PossessiveS(out), at
end

-- "three nights ago", "last week" ...: the bank's time words
function Rc.When(age)
    local days = math.floor((age or 0) / DAY)
    local num = ns.NarratorLexicon and ns.NarratorLexicon().numberWord or {}
    local group, n
    if days < 7 then group, n = "when.nights", math.max(2, days)
    elseif days < 14 then group = "when.week"
    elseif days < 28 then group, n = "when.weeks", math.floor(days / 7)
    elseif days < 45 then group = "when.month"
    elseif days < 365 then group, n = "when.months", math.max(2, math.floor(days / 30 + 0.5))
    else group = "when.long" end
    local facts = { when = true, n = n and true or nil }
    return ns.BankSay("recall", group, facts, { n = n and (num[n] or tostring(n)) or nil }, group .. ":" .. days) or ""
end

-- Where a book is set, as it reads inside a sentence. A dungeon saved
-- before its own name was kept was named after the city at its door: its
-- first great foe tells the real place (as the book's header does).
function Rc.Place(story)
    local name = tostring(story.instanceName or story.zone or "")
    if story.kind == "dungeon" then
        local zone = tostring(story.zone or ""):match("^(.-)%s+%-%s+") or tostring(story.zone or "")
        if (name == "" or name == zone or name == story.zone) and ns.JournalInstanceOfBoss then
            for i, boss in ipairs(type(story.bossKills) == "table" and story.bossKills or {}) do
                if i > 4 then break end
                local ok, real = pcall(ns.JournalInstanceOfBoss, boss)
                if ok and type(real) == "string" and real ~= "" then name = real break end
            end
        end
    end
    if story.kind ~= "dungeon" or name == "" then name = tostring(story.zone or name):match("^(.-)%s+%-%s+") or tostring(story.zone or name) end
    local t = ns.RECALL_PLACES and (ns.RECALL_PLACES[ns.NarratorLanguage()] or ns.RECALL_PLACES.enUS)
    local the = t and t[name:lower():gsub("^the%s+", "")]
    return the or (name:gsub("^The ", "the "))
end

-- The words that stand for a friend (he, she, or they when the book does
-- not know)
local function Person(story, name)
    local L = ns.NarratorLexicon and ns.NarratorLexicon() or {}
    L = type(L.report) == "table" and L.report or {}
    local words = L.group or { sub = "they", obj = "them", pos = "their" }
    if name then
        for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
            if type(p) == "table" and type(p.name) == "string" and (ns.SameCharacter(p.name, name) or First(p.name) == First(name)) then
                local sex = tonumber(p.sex) or (type(p.look) == "table" and tonumber(p.look.sex)) or 0
                local w = L.person and L.person[sex]
                if w then words = w end
                break
            end
        end
    end
    return { they = words.sub, them = words.obj, their = words.pos,
        They = Cap(words.sub), Them = Cap(words.obj), Their = Cap(words.pos) }
end

-- The tail a memory may carry: its bank group and facts, or nil
local function Tail(m, group, seed, st)
    if not (m.person and RECALL.tailAfter[group]) then return nil end
    if Rc.Hash(tostring(seed) .. ":tail") % RECALL.tailOneIn ~= 0 then return nil end
    -- (1.4, Recall 2.0) never a tail right after a memory that had one
    if Rc.On and Rc.On() and st and #st.log > 0 and st.log[#st.log].tail then return nil end
    local books = (Rc.booksWith or {})[tostring(m.person):lower()]
    if not books then return nil end
    if books >= 2 then return "tail.more", { more = true } end
    return "tail.gone", { gone = true }
end

-- (1.4) the tails said lately, newest last: the same tail is stepped past
function Rc.TailRing(st)
    local ring = {}
    if not st then return ring end
    for i = #st.log, 1, -1 do
        if #ring >= RECALL.rest.tails then break end
        if st.log[i].tail then table.insert(ring, 1, st.log[i].tail) end
    end
    return ring
end

-- The thought a memory may carry: the bank's line or nil
local function Thought(group, facts, slots, trigger, st, tailed, seed)
    if tailed or trigger == "flight" then return nil end
    if Rc.Hash(tostring(seed) .. ":thought") % 100 >= RECALL.thought.pct then return nil end
    if st then
        for i = math.max(1, #st.log - RECALL.thought.gap + 1), #st.log do
            if st.log[i].thought then return nil end
        end
    end
    local base = group:gsub("%.foe$", ""):gsub("%.size$", "")
    base = RECALL.thoughtOf and RECALL.thoughtOf[base] or base
    -- (a friend's find the player also chose Need on has its own thoughts)
    if facts.lostRoll then base = "find.lostRoll" end
    local line = Say("thought." .. base, facts, slots, tostring(seed) .. ":thought")
    return line and Cap(line) or nil
end

-- The short form: the group's own, else (a quote) the quote with who and
-- where under it. The first wording that fits the length wins. A quote's
-- short form is the quote, one space, then who and where; the two parts
-- are returned beside it (the screen sets them on two lines).
function Rc.Short(m, story, slots, group, facts, seed)
    local function Fit(g, f, quoted)
        local lines = ns.BankLines("recall", g, f)
        if type(lines) ~= "table" then return nil end
        for i = 0, #lines - 1 do
            local s = Say(g, f, slots, tostring(seed) .. ":" .. i)
            if s then
                s = Cap(s)
                local under = s
                -- a wording that takes the quote into its own sentence stands alone
                local holds = quoted and slots.quote and s:find(slots.quote, 1, true) ~= nil
                if quoted and not holds then s = slots.quote .. " " .. s end
                if #s <= RECALL.shortMax then
                    if holds then return s end
                    if quoted then return s, slots.quote, under end
                    return s
                end
            end
        end
        return nil
    end
    local base = group:gsub("%.foe$", ""):gsub("%.size$", "")
    -- (1.3: a hook's wording too long for a flight falls back to the plain one)
    local back = RECALL.shortBack and RECALL.shortBack[base]
    local try = { group .. ".short", base .. ".short", back and (back .. ".short") or false, m.quote and "short.quote" or false }
    for i, g in ipairs(try) do
        if g then
            local s, q, under = Fit(g, i == 4 and { quote = true } or facts, m.quote and true or false)
            if s then return s, q, under end
        end
    end
    return nil
end

-- The opening line, with the character's first name where the bank has the slot
local function Head(trigger, slots, seed)
    local me = ns.Me and ns.Me() or nil
    slots.char = me and First(me) or nil
    local hf = { head = true, char = slots.char ~= nil }
    return ns.BankSay("recall", "head." .. tostring(trigger), hf, slots, seed) or ns.BankSay("recall", "head.campfire", hf, slots, seed)
        or ns.BankSay("recall", "head.plain", hf, slots, seed) or ""
end

-- A character with no book yet: one look ahead instead of a memory (the
-- engine's cold start, Recall.lua). nil when the bank has no line.
function Rc.EmptyWord(trigger, n, last, seed)
    local ring = last and { last } or nil
    local line, at = ns.BankSay("recall", "empty.shelf", { empty = true }, {}, seed, ring)
    if not line then return nil end
    local short = ns.BankSay("recall", "empty.shelf.short", { empty = true }, {}, seed, nil)
    local slots = {}
    return { key = "empty|" .. tostring(n), kind = "empty", trigger = trigger, tier = "silver", quote = false, names = {},
        empty = true, line = line, who = "", short = short, head = Head(trigger, slots, seed),
        attr = Rc.AttrEmpty(), attrShort = Rc.AttrEmpty(),
        frame = ns.BankFrameKey("recall", "empty.shelf", at) }
end

-- ---------------------------------------------------------
-- The book line under a memory ("Retold, "Title", Vol. III")
-- Numbered per place, not per shelf: the only book of a place has no
-- number, the 2nd to 12th a Roman numeral, the 13th on "Entry 13" (never
-- a numeral past XII). Counted over this character's own books of that
-- place, oldest first, one per run. A page or chapter is never named: a
-- book keeps none (the book opens at its front).
-- ---------------------------------------------------------
local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII" }

local function RunOf(story)
    local id = tostring(story.runId or story.id or "")
    return id:match("^(%d+_%d+)") or id
end

-- count, index: how many books this character has of the story's place,
-- and which of them (oldest = 1) this one is
function Rc.PlaceNumber(story)
    local me = ns.Me and ns.Me() or nil
    if not me or story.example or type(RetoldDB) ~= "table" or type(RetoldDB.stories) ~= "table" then return 1, 1 end
    local key, mine = Rc.Place(story):lower(), RunOf(story)
    local list, seen = {}, {}
    for _, s in ipairs(RetoldDB.stories) do
        if type(s) == "table" and s.id and not s.example and (s.kind == "dungeon" or s.kind == "world")
            and not tostring(s.runId or ""):find("^sim_") and not s.isSimulated and s.volumeId == nil then
            local owner = ns.OwnerOf(s)
            local run = RunOf(s)
            if (s.id == story.id or (owner and ns.SameCharacter(owner, me))) and not seen[run] and Rc.Place(s):lower() == key then
                seen[run] = true
                list[#list + 1] = { run = run, id = tostring(s.id),
                    at = tonumber(s.endTime) or tonumber(s.lastSeen) or tonumber(s.startTime) or 0 }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.id < b.id
    end)
    for i, b in ipairs(list) do
        if b.run == mine then return #list, i end
    end
    return math.max(1, #list), 1
end

local function Fill(form, slots)
    return (form:gsub("{(%w+)}", function(k) return slots[k] and tostring(slots[k]) or "" end))
end

-- The line for a book: long form, and short form (flights). Titles are
-- stripped of colour codes, bars and quotes (a FontString line).
function Rc.Attr(story)
    local A = ns.RECALL_ATTR and (ns.RECALL_ATTR[ns.NarratorLanguage()] or ns.RECALL_ATTR.enUS)
    if not A then return nil end
    local title = tostring(story.title or "")
    title = (ns.StripColors and ns.StripColors(title) or title):gsub('[|"]', "")
    if title == "" then return nil end
    local count, index = 1, 1
    if story.volumeId == nil then count, index = Rc.PlaceNumber(story) end
    local slots = { title = title }
    local long, short = A.single, A.short
    if count >= 2 and index >= 13 then
        slots.vol = index
        long = A.entry
    elseif count >= 2 then
        slots.vol = ROMAN[index] or tostring(index)
        long, short = A.vol, A["short.vol"]
    end
    return Fill(long, slots), Fill(short, slots), count, index
end

-- The line of a character with no book yet
function Rc.AttrEmpty()
    local A = ns.RECALL_ATTR and (ns.RECALL_ATTR[ns.NarratorLanguage()] or ns.RECALL_ATTR.enUS)
    return A and A.empty or nil
end

-- The memory as the screen gets it
function Rc.Word(m, story, trigger, st, now, seed)
    local def = Rc.kinds[m.kind]
    local group, facts = m.group, m.facts or {}
    if def and def.live then
        local ok, g, f = pcall(def.live, m, story, seed)
        if ok and g == false then return nil end
        if ok and g then group, facts = g, f or facts end
    end
    -- a wording that names the foe, or the size of the party, where the
    -- book knows it
    if facts.foe and ns.BankLines("recall", group .. ".foe", facts) then group = group .. ".foe"
    elseif facts.size and ns.BankLines("recall", group .. ".size", facts) then group = group .. ".size" end
    local slots = Person(story, m.who or m.person)
    for k, v in pairs(m.slots or {}) do slots[k] = v end
    -- a companion's moment: the clause that was not the last one said of them
    local didFrame
    if slots.didKind then
        local g = "companion.did." .. slots.didKind
        local last = st and type(st.didLast) == "table" and st.didLast[tostring(Rc.Hash(tostring(m.person or m.who):lower()))] or nil
        local did, at = ns.BankSay("recall", g, { did = true }, {}, tostring(seed) .. ":did", last and { last } or nil)
        if not did then return nil end
        slots.did, didFrame = did, ns.BankFrameKey("recall", g, at)
    end
    slots.who = slots.who or (m.who and First(m.who)) or nil
    -- (1.4) a moment of the road keeps its own place and time (the reunion
    -- ladder's first rung); a book's memory says the book's
    slots.place = m.placeName and Rc.Place({ zone = m.placeName, kind = "world" }) or Rc.Place(story)
    slots.Place = Cap(slots.place)
    if slots.foe then slots.Foe = Cap(slots.foe) end
    slots.when = Rc.When(now - (tonumber(m.at) or story.endTime or now))
    slots.When = Cap(slots.when)
    if m.quote then slots.quote = '"' .. tostring(m.text) .. '"' end
    local ring = st and Rc.FrameRing(st) or nil
    local text, at = Say(group, facts, slots, seed, ring)
    if not text then return nil end
    text = Cap(text)
    local tailGroup, tailFacts = Tail(m, group, seed, st)
    local tailFrame
    if tailGroup then
        local tailRing = (Rc.On and Rc.On() and st) and Rc.TailRing(st) or ring
        local tail, tat = Say(tailGroup, tailFacts, slots, tostring(seed) .. ":tail", tailRing)
        if tail then
            text = text .. " " .. Cap(tail)
            tailFrame = ns.BankFrameKey("recall", tailGroup, tat)
        end
    end
    local thought = Thought(group, facts, slots, trigger, st, tailGroup ~= nil, seed)
    if thought then text = text .. " " .. thought end
    local out = { key = m.key, thought = thought, kind = m.kind, storyId = story.id, title = story.title, trigger = trigger, tier = m.tier,
        quote = m.quote and true or false, frame = ns.BankFrameKey("recall", group, at), names = {} }
    -- a quote stands alone and the bank words who said it, unless the
    -- wording takes the quote into its own sentence
    if m.quote and not ns.BankLines("recall", group, facts)[at]:find("{quote}", 1, true) then
        out.line, out.who = slots.quote, text
    else
        out.line, out.who = text, ""
    end
    out.didFrame = didFrame
    out.tailFrame = tailFrame
    -- (1.4, A-Q3) a banter: the answer on its own line under the first
    if m.text2 then
        out.line2 = '"' .. tostring(m.text2) .. '"'
        out.banter = true
    end
    -- (1.4) a moment of the road opens its volume at that moment
    out.volume = m.volume
    -- where it stands in the book (only while it shows; never saved)
    out.moment = m.moment
    out.head = Head(trigger, slots, seed)
    out.short, out.shortQuote, out.shortWho = Rc.Short(m, story, slots, group, facts, seed)
    out.attr, out.attrShort, out.zoneCount, out.zoneIndex = Rc.Attr(story)
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        local first = type(p) == "table" and First(p.name) or nil
        if first and first ~= "" and (out.line .. " " .. (out.line2 or "") .. " " .. out.who):find(first, 1, true) then
            out.names[#out.names + 1] = { text = first, classFile = p.classFile }
        end
    end
    return out
end
