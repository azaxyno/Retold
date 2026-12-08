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
--    out from its story plan when it wrote the book (1.0.4); else each
--    chapter of the book, cut to its strongest sentences. A run with an
--    AI book always tells the AI's version (the author 5 Dec): one book per
--    run, so the tale follows it.
--  * Nothing is stored but taleRead (and taleTold for the notice): the
--    tale is built when it is opened, so a later wording change improves
--    old tales too.
--
-- 1.0.4: split by job. This file holds the shared words (time, counts,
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
-- A boss by its short name: the titles go first ("Commander Springvale" is
-- Springvale, never "Commander"), then the first word that is left
local BOSS_TITLES = { the = true, commander = true, captain = true, baron = true, lord = true, lady = true,
    archmage = true, high = true, general = true, ["mr."] = true, ["mrs."] = true, sir = true, king = true,
    queen = true, prince = true, princess = true, overlord = true, warlord = true, marshal = true, grand = true,
    lieutenant = true, sergeant = true, count = true, countess = true, duke = true, doctor = true, dr = true,
    ["dr."] = true, elder = true, chieftain = true, chief = true, magister = true, master = true, sage = true }
local function BossFirst(name)
    local words = {}
    for w in ns.StripRealm(tostring(name or "")):gmatch("%S+") do words[#words + 1] = w end
    local i = 1
    while i < #words and BOSS_TITLES[words[i]:lower()] do i = i + 1 end
    return words[i] or ""
end
Tale.BossFirst = BossFirst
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

-- The party of a book: { name, class, first, colored }
function Tale.Party(st)
    local list, seen = {}, {}
    for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
        if type(p) == "table" and p.name and not seen[p.name] then
            seen[p.name] = true
            list[#list + 1] = { name = p.name, class = p.class, first = First(p.name), colored = Colored(p), ink = Tale.ClassInk(p.class) }
        end
    end
    return list
end

-- A real line from a scene for its slip on the map: the first short
-- quote its words hold (quoted words in an NPC's colour are left out)
function Tale.QuoteOf(text)
    for q in tostring(text or ""):gmatch('"([^"]+)"') do
        local plain = Trim(ns.StripColors(q))
        if #plain >= 4 and #plain <= 70 and not q:find("|c", 1, true) then return plain end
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
local function LinkFirst(text, word, key, hex)
    if word == "" or text:find("rpctale:" .. key .. "|", 1, true) then return text end
    local pat = "%f[%w%[]" .. Escape(word) .. "%f[^%w%]]"
    local pos = 1
    while true do
        local a, b = text:find(pat, pos)
        if not a then return text end
        local before = text:sub(1, a - 1)
        local opens = select(2, before:gsub("|c%x%x%x%x%x%x%x%x", "")) + select(2, before:gsub("|H", ""))
        local closes = select(2, before:gsub("|r", "")) + select(2, before:gsub("|h", "")) / 2
        if opens <= closes then
            return before .. Tale.Link(key, text:sub(a, b), hex) .. text:sub(b + 1)
        end
        pos = b + 1
    end
end
Tale.LinkFirst = LinkFirst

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
            cards[key] = { t = name, f = { "One of the lords of the place. It fell before them." }, kind = "boss" }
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

-- 1.0.4: what was really said behind a built-in scene's words
-- (scene.talk, NarratorCards.lua): a card of the exchange's own lines,
-- opened from the quote or the narrator's words for it. Linked before
-- the names, so a name inside a quote stays part of the quote.
Tale.TALK_TITLE = { chant = "What was said", quote = "What was said", words = "The words between them" }
function Tale.TalkCards(scenes, cards, party)
    local ink = {}
    for _, p in ipairs(party or {}) do ink[p.first] = p.colored and Tale.ClassInk(p.class) or nil end
    for si, sc in ipairs(scenes) do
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

-- Links the first time each card's word stands in each scene, and gives
-- a scene its pins: the lords, finds and level-ups it names (two at most)
function Tale.LinkScenes(scenes, cards, words)
    local MARK = { boss = "crown", item = "loot", person = "people" }
    for si, sc in ipairs(scenes) do
        local text = sc.text or ""
        local pins = {}
        for _, w in ipairs(words) do
            local before = text
            text = LinkFirst(text, w.word, w.key, w.hex)
            local c = cards[w.key]
            if text ~= before and c.kind ~= "person" and #pins < 2 then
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
                grewPin[who] = { t = who .. " grew stronger", b = "in the middle of it", mark = "up", key = key, n = 1 }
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

-- Everything the two pages say
function ns.BuildTale(st)
    if type(st) ~= "table" or (st.story or "") == "" then return nil end
    local party = Tale.Party(st)
    local show = Tale.Showcase(st)
    local scenes, from
    local spoils, more, rest = Tale.Spoils(st, 4)
    local cards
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
        scenes, from = Tale.Scenes(st)
        for _, sc in ipairs(scenes) do
            local q = Tale.QuoteOf(sc.text)
            if q then sc.quote = { text = q } end
        end
        local words
        cards, words = Tale.Cards(st, party, spoils, rest)
        Tale.TalkCards(scenes, cards, party)
        Tale.LinkScenes(scenes, cards, words)
    end
    local info = ns.GetBookInfo and ns.GetBookInfo(st) or {}
    local place = Tale.Place(st.zone, st.instanceName)
    local when = Tale.When(st.startDate)
    return {
        id = st.id,
        title = ns.StripColors(info.name or (st.book and st.book.title) or st.title or "A tale"),
        top = (show and show.top) or ("a tale of " .. place .. (when and (", " .. when) or "")),
        cast = show and show.cast or nil,
        party = party,
        scenes = scenes,
        from = from,
        fact = (show and show.fact) or Tale.Fact(st, party),
        rows = Tale.ShowRows(Tale.Reckoning(st), show),
        spoils = spoils, moreSpoils = more, restSpoils = rest, moreText = Tale.More(more),
        findWords = (show and show.findWords) or Tale.FindWords(st),
        kind = st.kind,
        cards = cards,
        spoilsHead = (show and show.spoilsHead) or Tale.SpoilsHead(st),
        -- (a hand-made tale may say what each reckoning row tells on hover)
        rowMore = show and type(show.more) == "table" and show.more or nil,
    }
end

-- ---------------------------------------------------------
-- New tales: the reading stand and the day-after notice
-- ---------------------------------------------------------
-- Books of this character whose tale is not read yet, newest first
-- (never a gift or the example)
function ns.NewTales()
    local out = {}
    for _, st in ipairs(ns.GetStories()) do
        if not st.example and not ns.IsGift(st) and not st.taleRead and (st.story or "") ~= "" then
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
        if st.taleRead and not st.example and not ns.IsGift(st) then out[#out + 1] = st end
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
