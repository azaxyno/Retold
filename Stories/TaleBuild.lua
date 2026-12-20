local ADDON_NAME, ns = ...

-- =========================================================
-- The short tale (1.0.1, Retold-next/short-tale/SHORT-TALE-DESIGN.txt):
-- two pages for one run, a novel in miniature. This file builds what the
-- two pages say from the saved book and its run, in the book's own words;
-- UI_Tale.lua lays it out, UI_TaleStand.lua puts the newest on the reading
-- stand in the study.
--
--  * The prose: the AI's own short tale when its book has one (the
--    template asks for a "Short tale:" block, taken out of the book on
--    import into st.taleScenes); the built-in writer's own scenes, laid
--    out from its story plan when it wrote the book (1.1.0); else each
--    chapter of the book, cut to its strongest sentences. A run with an
--    AI book always tells the AI's version (the author 5 Dec): one book per
--    run, so the tale follows it.
--  * Nothing is stored but taleRead (and taleTold for the notice): the
--    tale is built when it is opened, so a later wording change improves
--    old tales too.
--
-- 1.1.0: split by job. This file holds the shared words (time, counts,
-- names), the party, the linked words and their cards, and ns.BuildTale;
-- TaleScenes.lua the prose of the left page, TaleReckoning.lua the
-- reckoning and the line under the title, TaleSpoils.lua the finds.
-- =========================================================
local Tale = {}
ns.tale = Tale

local function Trim(s) return (tostring(s or ""):match("^%s*(.-)%s*$")) end
Tale.Trim = Trim

-- ---------------------------------------------------------
-- Words for time, as the story says it (no minutes, no numbers)
-- ---------------------------------------------------------
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
    "November", "December" }
local function Nth(d)
    local last = d % 10
    if d >= 11 and d <= 13 then return d .. "th" end
    return d .. ((last == 1 and "st") or (last == 2 and "nd") or (last == 3 and "rd") or "th")
end
function Tale.When(stamp)
    local y, mo, d, h = tostring(stamp or ""):match("^(%d+)%-(%d+)%-(%d+)%s+(%d+)")
    if not y then return nil end
    h, mo, d = tonumber(h), tonumber(mo), tonumber(d)
    local part = (h >= 5 and h < 12 and "the morning") or (h >= 12 and h < 17 and "the day")
        or (h >= 17 and h < 20 and "the evening") or "the night"
    return part .. " of the " .. Nth(d) .. " of " .. (MONTHS[mo] or "")
end
-- (10 Dec, the approved spread) the line at the head of Page 1 for a
-- dungeon: "Blackfathom Deeps - Night of Dec 8th" (the page draws it in capitals)
local PARTS = { { 5, 12, "Morning" }, { 12, 17, "Day" }, { 17, 20, "Evening" } }
function Tale.Kicker(st)
    local inst = Trim(ns.StripColors(tostring(st.instanceName or "")))
    local place = inst ~= "" and inst or Tale.Place(st.zone, st.instanceName)
    local _, mo, d, h = tostring(st.startDate or ""):match("^(%d+)%-(%d+)%-(%d+)%s+(%d+)")
    if not mo then return place end
    h, mo, d = tonumber(h), tonumber(mo), tonumber(d)
    local part = "Night"
    for _, p in ipairs(PARTS) do if h >= p[1] and h < p[2] then part = p[3] end end
    return place .. " - " .. part .. " of " .. (MONTHS[mo] or ""):sub(1, 3) .. " " .. Nth(d)
end
function Tale.Hour(stamp)
    local h = tonumber(tostring(stamp or ""):match("%s(%d+):%d+"))
    if not h then return nil end
    if h >= 20 and h < 23 then return "before midnight" end
    if h == 23 then return "near midnight" end
    if h < 5 then return "past midnight" end
    if h < 12 then return "in the morning" end
    if h < 17 then return "by day" end
    return "at dusk"
end
-- the hour some seconds into the run, in the same words
function Tale.HourAt(stamp, secs)
    local t0 = ns.StampTime and ns.StampTime(stamp)
    if not (t0 and date) then return Tale.Hour(stamp) end
    return Tale.Hour(date("%Y-%m-%d %H:%M", t0 + (tonumber(secs) or 0)))
end
function Tale.Length(secs)
    secs = tonumber(secs) or 0
    if secs <= 0 then return nil end
    if secs < 1200 then return "a short while" end
    if secs < 3600 then return "under an hour" end
    if secs < 5400 then return "about an hour" end
    if secs < 3 * 3600 then return "a long evening" end
    return "most of the night"
end
local NUM = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
    "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty" }
Tale.COUNT_MAX = #NUM
-- (never a figure in the words: past twenty it is "many")
local function Count(n)
    n = tonumber(n) or 0
    if n <= 0 then return "none" end
    return NUM[n] or "many"
end
Tale.Count = Count
local function Cap(s) return (s:gsub("^%l", string.upper)) end
Tale.Cap = Cap

-- ---------------------------------------------------------
-- The tale
-- ---------------------------------------------------------
local function First(name) return (ns.StripRealm(tostring(name or "")):match("^(%S+)")) or "" end
Tale.First = First
-- A boss or any other figure of the place as the pages show it: always the
-- whole name ("Old Serra'kis", never "Old"; "Ghamoo-ra", never "Ghamoo").
-- No realm is cut off: that is for players' names only.
local function BossName(name)
    return (tostring(ns.SafeStr(name) or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " "))
end
Tale.BossName = BossName
-- 1.0.1 (mockup v5): class colours made darker inks, to read on parchment
Tale.CLASS_INK = { WARRIOR = "9a7240", MAGE = "3a8fb0", HUNTER = "6f8f2a", SHAMAN = "0060c0", PALADIN = "c0507a",
    PRIEST = "6e6a60", ROGUE = "9a8a10", WARLOCK = "6a4ab0", DRUID = "c06010", DEATHKNIGHT = "a0303a",
    MONK = "00a070", DEMONHUNTER = "8a30a0", EVOKER = "2a8070" }
function Tale.ClassInk(class)
    local key = ns.ClassToken and ns.ClassToken(class) or class
    return key and Tale.CLASS_INK[key] or nil
end
local function Colored(p)
    local first = First(p.name)
    local ink = Tale.ClassInk(p.class)
    return ink and ("|cff" .. ink .. first .. "|r") or first
end

-- (1.2) an old save may hold a friend twice, "Brin" beside "Brin Hollowell": a bare first
-- name that is a fuller name's is one person. One fold for the party and for the count
-- who went in. Read side only.
function Tale.FoldParty(party)
    local full, people = {}, {}
    for _, p in ipairs(party or {}) do if ns.StripRealm(p.name):find(" ", 1, true) then full[p.first] = true end end
    for _, p in ipairs(party or {}) do
        if ns.StripRealm(p.name):find(" ", 1, true) or not full[p.first] then people[#people + 1] = p end
    end
    return people
end

-- The party of a book: { name, class, first, colored }
function Tale.Party(st)
    local list, seen = {}, {}
    for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
        if type(p) == "table" and p.name and not seen[p.name] then
            seen[p.name] = true
            list[#list + 1] = { name = p.name, class = p.class, role = p.role, first = First(p.name), colored = Colored(p), ink = Tale.ClassInk(p.class) }
        end
    end
    return Tale.FoldParty(list)
end

-- A real line from a scene for its slip on the map: the first short
-- quote its words hold (quoted words in an NPC's colour are left out)
function Tale.QuoteOf(text)
    for q in tostring(text or ""):gmatch('"([^"]+)"') do
        local plain = Trim(ns.StripColors(q))
        -- (the two-page overhaul: a line the game's fonts cannot draw, in
        -- another script, stays in the prose but is no slip on the map:
        -- it drew as an empty white slip)
        local letters = select(2, plain:gsub("[%a%d]", ""))
        if #plain >= 4 and #plain <= 70 and letters >= 3 and not plain:find("[\128-\255]") and not q:find("|c", 1, true) then return plain end
    end
    return nil
end

-- A hand-made tale for one book, kept out of the release: Tale.showcase
-- or a table another addon of the player's own leaves in
-- Retold_Showcase ({ match = function(st) or { instance, date },
-- scenes, cast, top, fact }); nil for every other book
local function ShowcaseMatches(sc, st)
    if type(sc.match) == "function" then
        local ok, yes = pcall(sc.match, st)
        return ok and yes
    end
    local m = sc.match
    if type(m) ~= "table" then return false end
    if m.instance and st.instanceName ~= m.instance then return false end
    if m.date and (st.startDate or ""):sub(1, #m.date) ~= m.date then return false end
    return (m.instance or m.date) ~= nil
end
function Tale.Showcase(st)
    for _, sc in pairs({ mine = Tale.showcase, own = rawget(_G, "Retold_Showcase") }) do
        if type(sc) == "table" and type(sc.scenes) == "table" and ShowcaseMatches(sc, st) then return sc end
    end
    return nil
end

-- ---------------------------------------------------------
-- 1.0.1 (the author, mockup v5): words in the tale that open more. A linked word
-- is |Hrpctale:<key>|h<word>|h, in red-brown ink (a name in its class
-- colour); its card says what happened and what was said:
-- cards[key] = { t, f = { lines }, say = { who, text }, all = { { who, text } },
--   road = { { when, book, tldr, lv } }, roadEnd }
-- A hand-made tale marks its words [[key|words]] and brings its cards.
-- ---------------------------------------------------------
-- (the author 5 Dec: clearly apart from the body ink; the pages add a small mark)
Tale.LINK = "b23a14"
function Tale.Link(key, words, hex)
    return "|Hrpctale:" .. key .. "|h|cff" .. (hex or Tale.LINK) .. words .. "|r|h"
end
function Tale.Markup(text)
    return (tostring(text or ""):gsub("%[%[([%w_%-]+)|(.-)%]%]", function(k, w) return Tale.Link(k, w) end))
end
local function Escape(w) return (w:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")) end
-- the first time `word` stands on its own in plain text (not inside a
-- link or a colour already), wrapped as a link
-- (13 Dec, 394) a word inside a place's own name is never a link: "Krol'dok" in "Krol'dok Hold"
local function InsidePlace(text, a, b, places)
    for _, place in ipairs(places or {}) do
        local pos = 1
        while place ~= "" do
            local pa, pb = text:find(place, pos, true)
            if not pa then break end
            if pa <= a and b <= pb and (pa ~= a or pb ~= b) then return true end
            pos = pb + 1
        end
    end
    return false
end
local function LinkFirst(text, word, key, hex, places)
    if word == "" or text:find("rpctale:" .. key .. "|", 1, true) then return text end
    local pat = "%f[%w%[]" .. Escape(word) .. "%f[^%w%]]"
    local pos = 1
    while true do
        local a, b = text:find(pat, pos)
        if not a then return text end
        local before = text:sub(1, a - 1)
        local opens = select(2, before:gsub("|c%x%x%x%x%x%x%x%x", "")) + select(2, before:gsub("|H", ""))
        local closes = select(2, before:gsub("|r", "")) + select(2, before:gsub("|h", "")) / 2
        if opens <= closes and not InsidePlace(text, a, b, places) then
            return before .. Tale.Link(key, text:sub(a, b), hex) .. text:sub(b + 1)
        end
        pos = b + 1
    end
end
Tale.LinkFirst = LinkFirst

-- (1.3 polish) A lord's look as a card line ("The murloc chief"), or nil
function Tale.BossLook(name)
    local ok, look = pcall(function() return ns.BossWords and ns.BossWords(name) end)
    look = ok and type(look) == "string" and Trim(ns.StripColors(look)) or ""
    if look == "" then return nil end
    return look:sub(1, 1):upper() .. look:sub(2)
end
-- A lord's card: its look, then what the fight was (Tale.FightLines: how long,
-- which try, the wipes, who fell, what it dropped). A lord the log cannot
-- match keeps its look alone, or one plain fact. The map's pins follow.
function Tale.HangBossCards(cards, fights, scenes)
    local ok, err = pcall(function()
        local list = type(fights) == "table" and fights or {}
        for key, c in pairs(cards) do
            if type(c) == "table" and c.kind == "boss" and c.boss then
                local want = c.boss:lower()
                local f
                for _, x in ipairs(list) do
                    if (type(x.foe) == "string" and x.foe:lower() == want) or (type(x.name) == "string" and x.name:lower() == want) then f = x break end
                end
                local lines = {}
                local look = Tale.BossLook(c.boss)
                if look then lines[1] = look end
                for _, l in ipairs(f and Tale.FightLines and Tale.FightLines(f) or {}) do lines[#lines + 1] = l end
                if #lines == 0 then lines[1] = "Fell on this run." end
                c.f, c.fight = lines, f and true or false
                for _, sc in ipairs(scenes or {}) do
                    for _, n in ipairs(type(sc.notes) == "table" and sc.notes or {}) do
                        if n.key == key then n.b = lines[1] end
                    end
                end
            end
        end
    end)
    if not ok and ns.Debug then ns.Debug("ui", "tale boss cards: " .. tostring(err)) end
end

-- The cards a book's own facts give: its people, its lords, its finds,
-- its level-ups; and which words open them
function Tale.Cards(st, party, spoils, rest)
    local cards, words = {}, {}
    for _, p in ipairs(party) do
        local key = "p_" .. p.first:lower():gsub("%W", "")
        -- (the author 5 Dec: the card is connected to the Companions book; the
        -- page adds what the book knows of them when it opens)
        cards[key] = { t = p.colored and (Tale.ClassInk(p.class) and ("|cff" .. Tale.ClassInk(p.class) .. p.name .. "|r")) or p.name,
            f = {}, kind = "person", person = p.name }
        words[#words + 1] = { word = p.first, key = key, hex = Tale.ClassInk(p.class) }
    end
    for i, name in ipairs(type(st.bossKills) == "table" and st.bossKills or {}) do
        if type(name) == "string" and name ~= "" then
            local key = "b_" .. i
            -- (1.3 polish) no filler: its look when known; the fight's own facts
            -- are hung once the log is read (Tale.HangBossCards)
            cards[key] = { t = name, f = { Tale.BossLook(name) }, kind = "boss", boss = name }
            words[#words + 1] = { word = name, key = key }
        end
    end
    local all = {}
    for _, it in ipairs(spoils or {}) do all[#all + 1] = it end
    for _, it in ipairs(rest or {}) do all[#all + 1] = it end
    for i, it in ipairs(all) do
        local key = "i_" .. i
        local hex = ns.QUALITY_HEX and ns.QUALITY_HEX[it.q] or nil
        cards[key] = { t = "|cff" .. (hex or "ffffff") .. it.name .. "|r", f = { it.who and ("Went to " .. it.who .. ".") or "Found that night." },
            kind = "item", link = it.link, icon = it.icon, q = it.q }
        words[#words + 1] = { word = it.name, key = key }
    end
    return cards, words
end

-- 1.1.0: what was really said behind a built-in scene's words
-- (scene.talk, NarratorCards.lua): a card of the exchange's own lines,
-- opened from the quote or the narrator's words for it. Linked before
-- the names, so a name inside a quote stays part of the quote.
Tale.TALK_TITLE = { chant = "What was said", quote = "What was said", words = "The words between them", stage = "What was said" }
function Tale.TalkCards(scenes, cards, party)
    local ink = {}
    for _, p in ipairs(party or {}) do ink[p.first] = p.colored and Tale.ClassInk(p.class) or nil end
    local function Inked(who) return who and ink[who] and ("|cff" .. ink[who] .. who .. "|r") or who end
    for si, sc in ipairs(scenes) do
        -- (10 Dec) a scene's Dialogue Beat (TaleScenes.lua, Tale.LiftTalk):
        -- its lines ready to draw, and every line of it behind "+N lines"
        local beat = type(sc.beat) == "table" and sc.beat or nil
        if beat then
            local all = {}
            for _, l in ipairs(beat.all or {}) do
                if type(l) == "table" and type(l.text) == "string" then all[#all + 1] = { who = Inked(l.who), text = l.text } end
            end
            beat.say = {}
            for _, l in ipairs(beat.lines or {}) do
                beat.say[#beat.say + 1] = (l.who and (Inked(l.who) .. ": ") or "") .. l.text
            end
            beat.key = "s_" .. si
            cards[beat.key] = { t = Tale.TALK_TITLE[beat.kind] or Tale.TALK_TITLE.quote, all = all, kind = "talk" }
        end
        for k, tk in ipairs(type(sc.talk) == "table" and sc.talk or {}) do
            local key = "t_" .. si .. "_" .. k
            local all = {}
            for _, l in ipairs(type(tk.lines) == "table" and tk.lines or {}) do
                if type(l) == "table" and type(l.text) == "string" then
                    local who = type(l.who) == "string" and l.who or nil
                    all[#all + 1] = { who = who and ink[who] and ("|cff" .. ink[who] .. who .. "|r") or who, text = l.text }
                end
            end
            local text = type(tk.w) == "string" and #all > 0 and LinkFirst(sc.text or "", tk.w, key) or sc.text
            if text ~= sc.text then
                sc.text = text
                cards[key] = { t = Tale.TALK_TITLE[tk.kind] or Tale.TALK_TITLE.quote, all = all, kind = "talk" }
            end
        end
    end
end

-- A level line of the chronicler's page and its card: the card hangs on the
-- line's own key ("l_<scene>_<line>", Tale.LinkScenes), never on the words of
-- a sentence, so a reworded sentence cannot lose it. A line left without its
-- card is counted and said (Tale.levelCardsSeen, the debug log), never quiet.
function Tale.HangLevelCards(st, scenes, cards, ev)
    local seen = { hung = 0, dropped = 0 }
    local enc
    local run = ns.StoryRun and ns.StoryRun(st) or nil
    for _, sc in ipairs(scenes or {}) do
        for _, b in ipairs(sc.v2 and sc.levels or {}) do
            local c = b.key and cards[b.key]
            if c and c.kind == "level" then
                enc = enc or (Tale.Encounters and Tale.Encounters(ev or {}) or {})
                local title, lines = Tale.LevelCard(st, run, ev, enc, b)
                if title then
                    c.t, c.f = title, lines
                    seen.hung = seen.hung + 1
                else
                    c.f = {}
                    seen.dropped = seen.dropped + 1
                end
            else
                seen.dropped = seen.dropped + 1
            end
        end
    end
    Tale.levelCardsSeen = seen
    if seen.dropped > 0 and ns.Debug then
        ns.Debug("ui", "tale level cards: " .. seen.dropped .. " level line(s) without a card, " .. seen.hung .. " with one")
    end
    return seen
end

-- Links the first time each card's word stands in each scene, and gives
-- a scene its pins: the lords, finds and level-ups it names (two at most)
function Tale.LinkScenes(scenes, cards, words, places)
    local MARK = { boss = "crown", item = "loot", person = "people" }
    for si, sc in ipairs(scenes) do
        local text = sc.text or ""
        local pins = {}
        for _, w in ipairs(words) do
            local before = text
            text = LinkFirst(text, w.word, w.key, w.hex, places)
            local c = cards[w.key]
            -- (a pin with no title is no pin: never an empty slip on the map)
            if text ~= before and c.kind ~= "person" and #pins < 2 and Trim(ns.StripColors(c.t or "")) ~= "" then
                pins[#pins + 1] = { t = c.t, b = c.f[1], mark = MARK[c.kind], key = w.key }
            end
        end
        -- (the author 5 Dec: one pin a person, however many times they grew in
        -- the scene; "twice" when it was twice)
        local grewPin = {}
        for li, b in ipairs(sc.levels or {}) do
            local key = "l_" .. si .. "_" .. li
            local who = First(b.who)
            cards[key] = { t = who .. " grew stronger", f = { ns.StripColors(b.words or "") }, kind = "level" }

            b.key = key
            local had = grewPin[who]
            if had then
                had.n = had.n + 1
                had.b = had.n == 2 and "twice in this part" or (Count(had.n) .. " times in this part")
            elseif #pins < 2 then
                grewPin[who] = { t = who .. " grew stronger", b = "during this part", mark = "up", key = key, n = 1 }
                table.insert(pins, 1, grewPin[who])
            end
        end
        sc.text = text
        sc.notes = sc.notes or pins
    end
end

local function PlaceSegments(s)
    local segs = {}
    for piece in tostring(s or ""):gmatch("[^,]+") do
        for part in (piece .. " - "):gmatch("(.-) %- ") do
            part = Trim(part)
            if part ~= "" then segs[#segs + 1] = part end
        end
    end
    return segs
end

function Tale.Place(zone, instanceName)
    zone = Trim(zone or "")
    instanceName = Trim(instanceName or "")
    if zone == "" then return instanceName ~= "" and instanceName or "the road" end
    if instanceName == "" or zone == instanceName then return zone end
    local zLow, iLow = zone:lower(), instanceName:lower()
    if iLow:find(zLow, 1, true) then return instanceName end
    if zLow:find(iLow, 1, true) then return zone end
    local zSegs, iSegs = PlaceSegments(zone), PlaceSegments(instanceName)
    local iHas = {}
    for _, p in ipairs(iSegs) do iHas[p:lower()] = true end
    local overlap = false
    for _, p in ipairs(zSegs) do if iHas[p:lower()] then overlap = true break end end
    if not overlap then return zone .. " and " .. instanceName end
    local out, seen = {}, {}
    for _, list in ipairs({ zSegs, iSegs }) do
        for _, p in ipairs(list) do
            local low = p:lower()
            if not seen[low] then
                seen[low] = true
                out[#out + 1] = p
            end
        end
    end
    return #out > 0 and table.concat(out, " - ") or instanceName
end

-- Who said a line, from the run's events (nil when nobody there said it)
function Tale.SpeakerOf(ev, text)
    local want = Trim(ns.StripColors(tostring(text or ""))):lower()
    if want == "" then return nil end
    for _, e in ipairs(ev or {}) do
        if e.kind == "chat" and e.who and e.text then
            local said = Trim(ns.StripColors(tostring(e.text))):lower()
            if said == want or (#want >= 12 and said:find(want, 1, true)) then return First(e.who) end
        end
    end
    return nil
end

-- How long the run was, in seconds (its saved length, or its last moment)
function Tale.RunSecs(st, ev)
    local d = tonumber(type(st) == "table" and st.duration) or 0
    for _, e in ipairs(ev or {}) do d = math.max(d, tonumber(e.t) or 0) end
    return d > 0 and d or nil
end

-- The lines of a book's run, read once (TaleReckoning, TaleRibbon and the
-- rows under the mouse all ask): the narrator's events, or nil when the
-- recording is not kept. The last reading is remembered while the run's
-- log has not grown.
local evOf = { run = nil, n = -1, list = nil }
-- (12 Dec) how many went in at the door, as Page 1's opening counts them:
-- one who came in only in a friend's place is not one of them
function Tale.WentIn(st, party, ev)
    local NT = ns.narratorTale
    -- (an old save may hold a friend twice, "Brin" beside "Brin
    -- Hollowell": a bare first name that is a fuller name's is one person)
    party = Tale.FoldParty(party)
    if type(ev) ~= "table" or not (NT and NT.LateJoiners) then return #party end
    local names, byFirst, count = {}, {}, {}
    for _, p in ipairs(party) do
        names[#names + 1] = p.name
        count[p.first] = (count[p.first] or 0) + 1
        byFirst[p.first] = p.name
    end
    local function Full(n)
        n = ns.StripRealm(tostring(n or ""))
        for _, p in ipairs(party) do if ns.StripRealm(p.name) == n then return p.name end end
        local f = First(n)
        return count[f] == 1 and byFirst[f] or n
    end
    local run = ns.StoryRun and ns.StoryRun(st)
    local ok, late = pcall(NT.LateJoiners, ev, Full, names, run and run.char or nil)
    return #party - (ok and tonumber(late) or 0)
end
-- (385, the author 13 Dec) A step in growing counts on the two pages only
-- from when its person was in the group with the reader: a friend's step
-- before the line that says they joined, or before the reader joined
-- them, is nobody's step of this run (the reader's own always is). The
-- same list comes back when nothing is left out, which is every run whose
-- level lines were written with the friend already beside you.
function Tale.StepsWithYou(list, char)
    local First = Tale.First
    local owner = First(char or "")
    local joinT, seen = {}, {}
    for _, e in ipairs(list) do
        if e.kind == "party" and e.who then
            local f = First(e.who)
            if not seen[f] then
                seen[f] = true
                if e.joined and not e.rejoin and tonumber(e.t) then joinT[f] = tonumber(e.t) end
            end
        end
    end
    if next(joinT) == nil then return list end
    local mine = owner ~= "" and joinT[owner] or nil
    local out, cut = {}, false
    for _, e in ipairs(list) do
        local drop = false
        if e.kind == "level" and e.who and tonumber(e.t) then
            local f, t = First(e.who), tonumber(e.t)
            if f ~= owner and ((joinT[f] and t < joinT[f]) or (mine and t < mine)) then drop = true end
        end
        if drop then cut = true else out[#out + 1] = e end
    end
    return cut and out or list
end

function Tale.Events(st)
    local run = type(st) == "table" and ns.StoryRun and ns.StoryRun(st) or nil
    local R = ns.narrator
    if not (run and R and R.Events) then return nil end
    local n = #(type(run.fullTimeline) == "table" and run.fullTimeline or {})
    if evOf.run == run and evOf.n == n then return evOf.list end
    local ok, list = pcall(R.Events, run)
    list = ok and type(list) == "table" and list or nil
    if list then
        local ok2, kept = pcall(Tale.StepsWithYou, list, st.char)
        if ok2 and kept then list = kept end
    end
    evOf.run, evOf.n, evOf.list = run, n, list
    return evOf.list
end

-- The same for what the run's talk was understood to be (the voices and
-- the kept words both ask; on a long night it is the dearest reading)
local readOf = { run = nil, n = -1, read = nil }
function Tale.RunRead(run)
    local M = ns.narratorMoments
    if not (type(run) == "table" and M and M.Read) then return nil end
    local n = #(type(run.fullTimeline) == "table" and run.fullTimeline or {})
    if readOf.run == run and readOf.n == n then return readOf.read end
    local ok, read = pcall(M.Read, run)
    readOf.run, readOf.n, readOf.read = run, n, ok and type(read) == "table" and read or nil
    return readOf.read
end

-- Everything the two pages say
function ns.BuildTale(st)
    if type(st) ~= "table" or (st.story or "") == "" then return nil end
    local party = Tale.Party(st)
    local show = Tale.Showcase(st)
    local scenes, from
    local spoils, more, rest = Tale.Spoils(st, 4)
    -- (1.1.0: a set piece says how far its set has come; TaleSets.lua)
    if Tale.SetSpoils then spoils, more = Tale.SetSpoils(st, spoils, more, rest) end
    local cards
    local tier, head, lower
    if show then
        from, cards = "showcase", {}
        for k, c in pairs(type(show.cards) == "table" and show.cards or {}) do cards[k] = c end
        -- the party's own keys (the names under the map) open the same
        -- card as the tale's words for them
        local mine = Tale.Cards(st, party, {}, {})
        for k, c in pairs(mine) do
            if c.person and not cards[k] then
                for _, sc in pairs(cards) do
                    if type(sc) == "table" and sc.person and First(sc.person) == First(c.person) then c = sc break end
                end
                cards[k] = c
            end
        end
        scenes = {}
        for i, sc in ipairs(show.scenes) do
            local copy = {}
            for k, v in pairs(sc) do copy[k] = v end
            copy.text = Tale.Markup(sc.text)
            for li, b in ipairs(sc.levels or {}) do
                if b.key and cards[b.key] then copy.levels[li].key = b.key end
            end
            scenes[i] = copy
        end
    else
        if st.example and Tale.ExampleScenes then
            scenes, from = Tale.ExampleScenes(st, party), "example"
        else
            scenes, from = Tale.Scenes(st)
        end
        -- (phase 5: what stands under the reckoning, read from the scenes
        -- before their words are linked)
        tier, head, lower = Tale.Page2(st, spoils, scenes, party)
        for _, sc in ipairs(scenes) do
            local q = Tale.QuoteOf(sc.text)
            if q then sc.quote = { text = q } end
        end
        local words
        cards, words = Tale.Cards(st, party, spoils, rest)
        Tale.TalkCards(scenes, cards, party)
        Tale.LinkScenes(scenes, cards, words, { Tale.Place(st.zone, st.instanceName), Trim(st.instanceName or ""), Trim(st.zone or "") })
    end
    if not tier then tier, head, lower = Tale.Page2(st, spoils, scenes, party) end
    local info = ns.GetBookInfo and ns.GetBookInfo(st) or {}
    local place = Tale.Place(st.zone, st.instanceName)
    local when = Tale.When(st.startDate)
    -- (1.1.0, the two-page overhaul: plain facts for the pages to draw
    -- from, TaleRibbon.lua; nothing of it is saved)
    -- (the welcome's example has no log to read: its ledger is made up whole)
    local ev = st.example and {} or Tale.Events(st)
    local falls = Tale.Falls(st, ev)
    Tale.QuillTally(party, ev)
    -- (1.1.0 polish) what each fight was and what backs each of the
    -- company's lines, read once for the stamps, the bars and the hovers
    local fights = Tale.FightFacts(st, ev, party)
    Tale.CompanyFacts(party, ev)
    Tale.LevelFacts(party, ev, st)
    if cards and not show then Tale.HangBossCards(cards, fights, scenes) end
    for _, p in ipairs(party) do
        local c = cards and cards["p_" .. p.first:lower():gsub("%W", "")]
        if c and type(p.facts) == "table" and #p.facts > 0 and type(c.f) == "table" and #c.f == 0 then
            for _, l in ipairs(p.facts) do c.f[#c.f + 1] = l end
        end
    end
    -- (a line kept from a scene names who said it, when the log knows)
    for _, sc in ipairs(scenes or {}) do
        if type(sc.quote) == "table" and sc.quote.text and not sc.quote.who then
            sc.quote.who = Tale.SpeakerOf(ev, sc.quote.text)
        end
    end
    -- (where each step in growing is told: an interlude, or a star only)
    if not show then
        Tale.LevelTiers(st, scenes, ev, st.voice == 2)
        -- (1.3, 13 Dec) the chronicler's level-ups as blocks between paragraphs (TaleLevelBlocks.lua)
        if Tale.LevelBlocks then
            local okB, err = pcall(Tale.LevelBlocks, st, scenes, ev, cards)
            if not okB and ns.Debug then ns.Debug("ui", "tale level blocks failed: " .. tostring(err)) end
        end
        for _, sc in ipairs(scenes) do
            if sc.v2 and sc.text then sc.text = sc.text:gsub("\2%d+\3", " "):gsub("%s%s+", " ") end
        end
        Tale.LevelingDay(st, scenes)
        -- (a set made whole on this run: its interlude; TaleSets.lua)
        if Tale.SetBeats then Tale.SetBeats(st, scenes) end
    end
    -- (pass 2c + 1.3, the chronicler's page) a level line's hover never repeats the
    -- line it hangs on: a title and two or three plain facts (Tale.LevelCard)
    if cards then
        Tale.HangLevelCards(st, scenes, cards, ev)
        if Tale.HangBlockCards then Tale.HangBlockCards(scenes, cards) end
    end
    Tale.Epithets(party, st, ev, spoils, scenes, not show and Tale.Voices(st) or nil)
    local note = not show and Tale.IsFieldNote(st, scenes, ev) or nil
    local mode = Tale.Mode(st)
    local ribbon = Tale.LabelRibbon(Tale.Ribbon(st, scenes, spoils, ev), party, st, scenes, ev, fights)
    local runSecs = Tale.RunSecs(st, ev)
    -- (1.1.0, Ledger v2: Page 2 is the run ledger, plain numbers from the
    -- same reading, for every two-page tale: a dungeon, a day in the world,
    -- a raid night (reshaped by Tale.Shapers.raid) and a book whose run is
    -- no longer kept; a field note keeps its one sheet. A hand-made tale
    -- may bring its own.)
    local ledger = show and type(show.ledger) == "table" and show.ledger or nil
    if not ledger and st.example and mode == "dungeon" and Tale.ExampleLedger then
        ledger, more = Tale.ExampleLedger(st, party, spoils)
    end
    Tale.SpoilFacts(st, spoils, fights)
    if not ledger and not note then
        local ok, l = pcall(Tale.Ledger, st, ev, party, fights, spoils, rest, falls, ribbon, runSecs, scenes)
        if ok then ledger = l elseif ns.Debug then ns.Debug("ui", "tale ledger: " .. tostring(l)) end
    end
    local tale = {
        id = st.id,
        title = ns.StripColors(info.name or (st.book and st.book.title) or st.title or "A tale"),
        top = (show and show.top) or ("a tale of " .. place .. (when and (", " .. when) or "")),
        kicker = (show and show.kicker) or Tale.Kicker(st),
        cast = show and show.cast or nil,
        party = party,
        scenes = scenes,
        from = from,
        fact = (show and show.fact) or Tale.Fact(st, party, Tale.WentIn(st, party, ev), Tale.LordStood(ev)),
        rows = Tale.ShowRows(Tale.Reckoning(st), show),
        spoils = spoils, moreSpoils = more, restSpoils = rest, moreText = Tale.More(more),
        kind = mode,
        cards = cards,
        spoilsHead = (show and show.spoilsHead) or Tale.SpoilsHead(st),
        -- (phase 5) the block under the reckoning: "spoils" (the finds
        -- above), else "words", "moments" or "road" with its head and its
        -- rows, each row's `line` ready to draw (TaleFailover.lua)
        page2Tier = tier, page2Head = (tier == "spoils" and show and show.spoilsHead) or head, page2Rows = lower or {},
        -- (a hand-made tale may say what each reckoning row tells on hover)
        rowMore = show and type(show.more) == "table" and show.more or nil,
        -- (the two-page overhaul) who fell, counted once for both pages;
        -- the run's key beats in order; a thin outing that is a note, not
        -- a spread, and the other small outings of its day
        falls = falls,
        ribbon = ribbon,
        lords = Tale.Lords(st, ev, falls, party, fights),
        fights = Tale.LongestFights(fights),
        ledger = ledger,
        runSecs = runSecs,
        noteSub = Tale.NoteSub(st, ev, falls),
        isFieldNote = note,
        sameDay = note and Tale.SameDayNotes(st) or nil,
        roads = mode == "world" and Tale.Roads(st, ev, falls, party) or nil,
        showCompany = Tale.CompanyShown(mode, party),
        -- (1.3) a book the chronicler wrote: Page 2's fight rows show falls as small skulls
        voice = st.voice == 2 and 2 or nil,
    }
    return Tale.Shape(tale, st, ev)
end

-- ---------------------------------------------------------
-- New tales: the reading stand and the day-after notice
-- ---------------------------------------------------------
-- Books of this character whose tale is not read yet, newest first
-- (never a gift or the example)
function ns.NewTales()
    local out = {}
    for _, st in ipairs(ns.GetStories()) do
        -- (1.4 Pass 1b: a book of solo play is never news: ns.BookIsNews)
        if not st.example and not ns.IsGift(st) and not st.taleRead and (st.story or "") ~= "" and (not ns.BookIsNews or ns.BookIsNews(st)) then
            out[#out + 1] = st
        end
    end
    return out
end

-- 1.0.1 (the author): the stand always holds a tale: the unread ones first, then
-- the newest read ones, at most `most`
function ns.StandTales(most)
    local out = ns.NewTales()
    for _, st in ipairs(ns.GetStories()) do
        if #out >= (most or 5) then break end
        if st.taleRead and not st.example and not ns.IsGift(st) and (not ns.BookIsNews or ns.BookIsNews(st)) then out[#out + 1] = st end
    end
    while #out > (most or 5) do table.remove(out) end
    return out
end

function ns.MarkTaleRead(id)
    local st = ns.FindStory(id)
    if not st or st.example or st.taleRead then return false end
    st.taleRead = true
    ns.Notify("talesChanged")
    return true
end

-- The dungeon tales the day-after notice tells of: unread, not told yet,
-- made a book at least a day ago (newest first)
Tale.NOTICE_AFTER = 24 * 3600
function ns.TalesToTell(now)
    now = now or time()
    local out = {}
    for _, st in ipairs(ns.NewTales()) do
        if st.kind == "dungeon" and not st.taleTold and (now - (tonumber(st.importedAt) or now)) >= Tale.NOTICE_AFTER then
            out[#out + 1] = st
        end
    end
    return out
end
function ns.MarkTalesTold(list)
    for _, st in ipairs(list or {}) do st.taleTold = true end
end

-- =========================================================
-- (1.4 Round A) The day-after tale note: the note above the chat (the same
-- parchment note as every other), not a window of its own. One rule for
-- every moment that may send it: never sooner than Tale.NEWS_AFTER_LOGIN
-- seconds after the login, never inside an instance, and only when quiet
-- time says yes (ns.QuietMay("taleNews", trigger)). Its own Options switch
-- is "taleNotice" (Notifications > A dungeon's tale, the next day).
-- =========================================================
ns.RegisterMessage("taleNews", { head = "Last night's tale", switch = "taleNotice" })
Tale.NEWS_AFTER_LOGIN = 20

-- Sends the note for the tales waiting since yesterday, once; true when sent
function ns.TellTaleNews(now)
    if ns.Get("taleNotice") == false then return false end
    local list = ns.TalesToTell(now)
    if #list == 0 then return false end
    local st = list[1]
    local id = st.id
    local tale = ns.BuildTale and ns.BuildTale(st)
    local say = tostring(st.instanceName or st.zone or "A dungeon") .. ", last night"
    if #list > 1 then say = say .. " (+" .. (#list - 1) .. " more)" end
    if tale and (tale.fact or "") ~= "" then say = say .. "\n" .. tale.fact end
    local sent = ns.Tell({ kind = "taleNews", secs = 12, say = say, storyId = id,
        buttons = { { label = "Read it", fn = function() ns.Notify("openBook", id) end } } })
    if not sent then return false end
    ns.MarkTalesTold(list)
    ns.Debug("ui", "tale note: " .. #list .. " waiting")
    return true
end

-- The one gate every moment goes through (login timer, new zone, a fight's
-- end). `clock` is GetTime() (the tests pass their own).
local loginAt
function ns.TaleNewsMoment(trigger, now, clock)
    clock = clock or (GetTime and GetTime()) or 0
    if not loginAt or clock - loginAt < Tale.NEWS_AFTER_LOGIN then return false end
    if IsInInstance then
        local ok, inside = pcall(IsInInstance)
        if ok and ns.SafeBool(inside) then return false end
    end
    if ns.QuietMay and not ns.QuietMay("taleNews", trigger) then return false end
    return ns.TellTaleNews(now)
end
function ns.TaleNewsLogin(clock) loginAt = clock or (GetTime and GetTime()) or 0 end

ns.On("PLAYER_LOGIN", function()
    ns.TaleNewsLogin()
    if C_Timer and C_Timer.After then C_Timer.After(Tale.NEWS_AFTER_LOGIN, function() ns.TaleNewsMoment("login") end) end
end)
ns.On("ZONE_CHANGED_NEW_AREA", function() ns.TaleNewsMoment("zone") end)
-- (a fight's end waits out quiet time's own few seconds after a fight)
ns.On("PLAYER_REGEN_ENABLED", function()
    if C_Timer and C_Timer.After then
        C_Timer.After((ns.QUIET_AFTER_FIGHT or 8) + 1, function() ns.TaleNewsMoment("fight over") end)
    end
end)
