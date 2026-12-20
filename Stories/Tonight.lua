local _, ns = ...

-- =========================================================
-- Tonight's Chronicle (1.4 window, package 1C): the left leaf of the
-- folio on the study's desk, as data. Read-only: nothing is saved here.
--
--   ns.DayStart(t) -> the moment the day of `t` began. A day turns at the
--       hour the memories engine keeps (ns.RECALL.dayTurn, 05:00): this
--       file reads that number, it never writes a second one.
--   ns.TonightLines(limit) -> a list, newest first, of
--       { text, kind, at, open = { type, id, cardId } [, earlier = true] }
--       kind "moment": a moment of the active solo volume, worded by the
--                      volume's own writer (its card's first sentence);
--                      open = { type = "volume", id = volume id, cardId }
--       kind "run":    a run kept as a book today, worded here from its
--                      saved facts (kind, place, great foes fallen) through
--                      the "tonight" bank; open = { type = "story", id }
--       kind "quiet":  a day with nothing yet: one quiet bank line, then the
--                      newest entry of an earlier day, marked earlier = true
--   Every text is whole sentences; a caller with less room drops whole
--   entries from the end, never cuts one.
-- In character the leaf reads the same: only the bank's wording changes.
-- =========================================================

local T = {}
ns.tonight = T

T.LIMIT = 6        -- entries when the caller names no limit
T.LOOK_BACK = 400  -- runs and moments read, at most, for one answer

local function Now() return time and time() or 0 end
local function Turn() return (ns.RECALL and tonumber(ns.RECALL.dayTurn)) or 5 end

function ns.DayStart(t)
    t = tonumber(t) or Now()
    local turn = Turn()
    local d = date("*t", t - turn * 3600)
    return time({ year = d.year, month = d.month, day = d.day, hour = turn, min = 0, sec = 0 })
end

local function Plain(s)
    s = tostring(s or "")
    if ns.StripColors then s = ns.StripColors(s) end
    return (s:gsub("%s+", " "):match("^%s*(.-)%s*$")) or ""
end
local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end

-- ---------------------------------------------------------
-- The moments of the active solo volume
-- ---------------------------------------------------------
local function Moments(out)
    if ns.Get and ns.Get("soloVolumes") == false then return end
    local vol = ns.ActiveVolume and ns.ActiveVolume()
    if type(vol) ~= "table" or vol.deleted or not ns.VolumeCards then return end
    local cards = ns.VolumeCards(vol) or {}
    for i = #cards, math.max(1, #cards - T.LOOK_BACK + 1), -1 do
        local c = cards[i]
        local line = type(c) == "table" and type(c.lines) == "table" and c.lines[1] or nil
        local text = line and Plain(line) or ""
        if text == "" and type(c) == "table" then text = Plain(c.title) end
        if text ~= "" then
            out[#out + 1] = { text = text, kind = "moment", at = tonumber(c.at) or tonumber(vol.lastAt) or 0,
                open = { type = "volume", id = vol.id, cardId = c.id } }
        end
    end
end

-- ---------------------------------------------------------
-- The runs kept as books
-- ---------------------------------------------------------
local function Place(st)
    if ns.recall and ns.recall.Place then
        local ok, p = pcall(ns.recall.Place, st)
        if ok and type(p) == "string" and p ~= "" then return p end
    end
    local name = tostring(st.instanceName or st.zone or "")
    return (name:match("^(.-)%s+%-%s+") or name)
end

local function Lords(st)
    local k = st.bossKills
    if type(k) == "table" then return #k end
    return tonumber(k) or 0
end

local function Number(n)
    local VN = ns.narratorVolume
    return VN and VN.Number and VN.Number(n) or tostring(n)
end

function T.RunLine(st)
    local place = Place(st)
    if place == "" then return nil end
    local kind = (st.kind == "dungeon" and "dungeon") or ((st.kind == "raid" or st.isRaid) and "raid") or "road"
    local lords = kind ~= "road" and Lords(st) or 0
    local group = "run." .. kind
    local facts = { place = true }
    if lords == 1 then group, facts.one = group .. ".one", true
    elseif lords > 1 then group, facts.lords = group .. ".many", true end
    local text = ns.BankSay and ns.BankSay("tonight", group, facts,
        { place = place, Place = Cap(place), lords = Number(lords) }, tostring(st.id) .. ":tonight")
    return text and Cap(text) or nil
end

local function Runs(out)
    if not ns.GetStories then return end
    for i, st in ipairs(ns.GetStories() or {}) do
        if i > T.LOOK_BACK then break end
        -- (1.4 Pass 1b: never a book of solo play, old or new: ns.BookIsNews)
        if type(st) == "table" and not st.example and not st.isSimulated and (not ns.BookIsNews or ns.BookIsNews(st))
            and not (ns.IsGift and ns.IsGift(st)) then
            local text = T.RunLine(st)
            if text then
                out[#out + 1] = { text = text, kind = "run", at = tonumber(st.endTime) or tonumber(st.importedAt) or 0,
                    open = { type = "story", id = st.id } }
            end
        end
    end
end

-- ---------------------------------------------------------
-- The door
-- ---------------------------------------------------------
local function All()
    local all = {}
    local ok, err = pcall(Moments, all)
    if not ok then ns.Debug("error", "tonight, moments: " .. tostring(err)) end
    ok, err = pcall(Runs, all)
    if not ok then ns.Debug("error", "tonight, runs: " .. tostring(err)) end
    table.sort(all, function(a, b)
        if a.at ~= b.at then return a.at > b.at end
        return tostring(a.text) < tostring(b.text)
    end)
    return all
end

function ns.TonightLines(limit)
    limit = math.max(1, math.floor(tonumber(limit) or T.LIMIT))
    local now = Now()
    local from = ns.DayStart(now)
    local out, before = {}, nil
    for _, e in ipairs(All()) do
        if e.at >= from and e.at <= now + 60 then
            if #out < limit then out[#out + 1] = e end
        elseif e.at < from and not before then
            before = e
        end
    end
    if #out > 0 then return out end
    local quiet = ns.BankSay and ns.BankSay("tonight", "quiet", { quiet = true }, {}, "quiet:" .. from)
    if quiet then out[1] = { text = Cap(quiet), kind = "quiet", at = now } end
    if before and #out < limit then
        before.earlier = true
        out[#out + 1] = before
    end
    return out
end

-- ---------------------------------------------------------
-- The folio's left page (1.4, package 3B): what it heads and holds
-- ---------------------------------------------------------
--   ns.TonightPage(limit) -> { head = "tonight" | "last" | "quiet", lines = { ... } }
--     tonight  entries of today (ns.TonightLines' own), newest first
--     last     nothing since the day turned, but something before: the
--              newest three entries of before (T.LAST), marked earlier = true
--              (the page heads them "From your last outing")
--     quiet    nothing at all, ever: one quiet bank line
-- Read-only, from saved facts only; never throws.
T.LAST = 3
function ns.TonightPage(limit)
    limit = math.max(1, math.floor(tonumber(limit) or T.LIMIT))
    local now = Now()
    local from = ns.DayStart(now)
    local today, before = {}, {}
    for _, e in ipairs(All()) do
        if e.at >= from and e.at <= now + 60 then
            if #today < limit then today[#today + 1] = e end
        elseif e.at < from and #before < math.min(limit, T.LAST) then
            e.earlier = true
            before[#before + 1] = e
        end
    end
    local page
    if #today > 0 then page = { head = "tonight", lines = today }
    elseif #before > 0 then page = { head = "last", lines = before }
    else
        local quiet = ns.BankSay and ns.BankSay("tonight", "quiet", { quiet = true }, {}, "quiet:" .. from)
        page = { head = "quiet", lines = quiet and { { text = Cap(quiet), kind = "quiet", at = now } } or {} }
    end
    -- (1.4 Pass 1c) the slips and the name line of the desk journal
    page.who = T.Who()
    local ok, slips, dropped = pcall(T.Slips, page.head, now, from)
    if not ok then
        ns.Debug("error", "tonight, slips: " .. tostring(slips))
        slips, dropped = {}, {}
    end
    page.slips, page.dropped = slips or {}, dropped or {}
    return page
end

-- =========================================================
-- The desk journal's slips (1.4 Pass 1c, the author's look of 19 Dec)
-- =========================================================
--   page.who    = { name, level, class, zone } (each part only when the game
--                 gives it; read now, never saved)
--   page.slips  = up to T.SLIPS slips, in this order of preference:
--     kind "run"     a group run kept as a book in the period: place, runKind,
--                    lords, storyId, new (its tale unread);   opens the story
--     kind "zone"    the moments of the active volume in the period: count,
--                    unseen, place, subs (one or two sub-zones), highlight
--                    (a card's title);                        opens My Journey
--     kind "grudge"  the character's newest open grudge: foe, status, deaths,
--                    place;                                   opens its card
--     kind "find"    the best find of a kept run in the period: item, place;
--                    opens the story
--     kind "moment"  without a find, the weightiest card of the period: title,
--                    place;                                   opens its card
--   Each slip carries the facts above and its words: `lead` (the bold
--   lead-in) and `sub` (the muted line, or nil). The words are made HERE,
--   within T.BUDGET characters: a long wording that runs over is swapped for
--   its short one, and a slip with no wording that fits is dropped whole and
--   named in page.dropped ("grudge: too long"). Nothing is ever cut.
--   (Pass 1e) Where a longer wording within T.BUDGET_LONG differs, the slip
--   also carries it as `leadLong` / `subLong`; the journal offers it first.
--   Where the tightest wording (T.BUDGET_TIGHT) differs, it rides along as
--   `leadTight` / `subTight`, the journal's last try before a lead takes
--   two lines.
--   The period: today (head "tonight") or the day of the last outing (head
--   "last"); a quiet page has no slips.
-- In character only T.WORDS and the "tonight" bank change.
T.SLIPS = 3
-- characters (Pass 1e): the short wording aims at ONE line of the desk
-- journal's column each; the long wording is offered first and the journal
-- takes it only where it really fits one line (UI_StudyFolio.lua)
T.BUDGET = { lead = 32, sub = 38 }
T.BUDGET_LONG = { lead = 40, sub = 60 }
T.BUDGET_TIGHT = { lead = 20, sub = 38 }   -- the last try: the shortest lead
T.FOES = { dungeon = { "great foe", "great foes" }, raid = { "lord", "lords" } }
T.TIMES = { "once", "twice", "three times", "four times", "five times", "many times" }
-- the highlight arcs of a card (as My Journey's Highlights pill keeps them),
-- weightiest first
T.WEIGHTY = { "settled", "named", "kept", "edge", "mark", "tale", "errand", "stranger", "company" }
-- the label words of the slips (labels, not prose: digits are allowed)
T.WORDS = {
    moments = { "%d new moment in %s", "%d new moments in %s" },
    momentsSeen = { "%d moment in %s", "%d moments in %s" },
    momentsShort = { "%d new moment", "%d new moments" },
    momentsSeenShort = { "%d moment", "%d moments" },
    grudge = { open = "Open Grudge", unfinished = "Unfinished Grudge" },
    fellTo = "fell to it %s",
    -- (Build 2) a grudge's second line
    score = "Unfinished score in %s",
    scoreFell = "Unfinished score in %s, fell to it %s",
    find = "Best find",
    moment = "Notable moment",
    keptShort = "A run kept as a book",
    pair = "%s and %s",
    dash = "%s - %s",
    colon = "%s: %s",
    level = "Lv %d",
}

local function Fits(s, budget) return type(s) == "string" and s ~= "" and #s <= budget end
-- the first wording that fits its budget, or nil
local function FirstFit(list, budget)
    for _, s in ipairs(list) do if Fits(s, budget) then return s end end
    return nil
end
T.FirstFit = FirstFit
local function Plural(pair, n) return pair[(n == 1) and 1 or 2] end
local function StripC(s) return (Plain(s):gsub('[|]', "")) end

-- Who is writing: the name line under the page's head
function T.Who()
    local who = {}
    local me = ns.Me and ns.Me() or nil
    if type(me) == "string" and me ~= "" then who.name = (ns.StripRealm and ns.StripRealm(me)) or me end
    local okL, lv = pcall(UnitLevel, "player")
    lv = okL and ns.SafeNum and ns.SafeNum(lv) or nil
    if lv and lv > 0 then who.level = math.floor(lv) end
    local okC, class = pcall(UnitClass, "player")
    class = okC and ns.SafeStr and ns.SafeStr(class) or nil
    if class and class ~= "" then who.class = class end
    local okZ, zone = pcall(function() return GetRealZoneText and GetRealZoneText() end)
    zone = okZ and ns.SafeStr and ns.SafeStr(zone) or nil
    if zone and zone ~= "" then who.zone = zone end
    -- the muted part: "Lv 20 Mage - Duskwood", only what could be read
    local bits = {}
    if who.level then bits[#bits + 1] = string.format(T.WORDS.level, who.level) end
    if who.class then bits[#bits + 1] = who.class end
    local left = table.concat(bits, " ")
    if who.zone then
        who.line = left ~= "" and string.format(T.WORDS.dash, left, who.zone) or who.zone
    elseif left ~= "" then
        who.line = left
    end
    return who
end

-- the cards of a volume made within [from, to)
local function CardsIn(vol, from, to)
    local out = {}
    if type(vol) ~= "table" or not ns.VolumeCards then return out end
    local ok, cards = pcall(ns.VolumeCards, vol)
    for _, c in ipairs(ok and type(cards) == "table" and cards or {}) do
        local at = type(c) == "table" and tonumber(c.at) or nil
        if at and at >= from and at < to then out[#out + 1] = c end
    end
    return out
end

local function Unseen(vol, c)
    local seen = type(vol) == "table" and tonumber(vol.seenBeat) or 0
    for _, id in ipairs(type(c.beatIds) == "table" and c.beatIds or {}) do
        if (tonumber(id) or 0) > seen then return true end
    end
    return false
end

-- each slip kind: fn(ctx) -> slip or nil
local KINDS = {}
T.KINDS = KINDS

-- a group run kept as a book in the period
function KINDS.run(cx)
    local st = cx.runs[1]
    if not st then return nil end
    local runKind = (st.kind == "dungeon" and "dungeon") or ((st.kind == "raid" or st.isRaid) and "raid") or "road"
    local lords = runKind ~= "road" and Lords(st) or 0
    return { kind = "run", place = Place(st), runKind = runKind, lords = lords, storyId = st.id,
        new = (not st.taleRead) and cx.head == "tonight", open = { type = "story", id = st.id } }
end

-- the moments of the active volume in the period
function KINDS.zone(cx)
    local vol, cards = cx.vol, cx.cards
    if not vol or #cards == 0 then return nil end
    local unseen, subs, had = 0, {}, {}
    for i = #cards, 1, -1 do
        local c = cards[i]
        if Unseen(vol, c) then unseen = unseen + 1 end
        local sub = Plain(c.sub)
        if sub ~= "" and sub ~= Plain(vol.place) and not had[sub] and #subs < 2 then had[sub] = true subs[#subs + 1] = sub end
    end
    local newest = cards[#cards]
    return { kind = "zone", count = #cards, unseen = unseen, place = Plain(vol.place), subs = subs,
        highlight = cx.weighty and StripC(cx.weighty.title) or nil, new = unseen > 0 and cx.head == "tonight",
        open = { type = "volume", id = vol.id, cardId = newest.id } }
end

-- the newest open grudge (an unfinished one when none is open)
function KINDS.grudge(cx)
    local c = ns.CharState and ns.CharState() or nil
    local best
    for _, g in pairs(type(c) == "table" and type(c.grudges) == "table" and c.grudges or {}) do
        if type(g) == "table" and (g.status == "open" or g.status == "unfinished") and Plain(g.foe) ~= "" then
            local last = tonumber(g.openedAt) or 0
            for _, d in ipairs(type(g.deathList) == "table" and g.deathList or {}) do
                if type(d) == "table" and (tonumber(d.at) or 0) > last then last = tonumber(d.at) end
            end
            local rank = (g.status == "open" and 1e10 or 0) + last
            if not best or rank > best.rank then best = { g = g, rank = rank, last = last } end
        end
    end
    if not best then return nil end
    local g = best.g
    local vol = g.volumeId and ns.VolumeOf and ns.VolumeOf(g.volumeId) or nil
    local place = type(vol) == "table" and Plain(vol.place) or ""
    if place == "" then
        local dl = type(g.deathList) == "table" and g.deathList or {}
        local d = dl[#dl]
        place = type(d) == "table" and Plain(d.zone) or ""
    end
    -- the card that opened it, in its volume
    local cardId
    if type(vol) == "table" and ns.VolumeCards then
        local ok, cards = pcall(ns.VolumeCards, vol)
        for _, card in ipairs(ok and type(cards) == "table" and cards or {}) do
            if type(card) == "table" and card.grudgeId == g.id then cardId = card.id end
        end
    end
    return { kind = "grudge", foe = Plain(g.foe), status = g.status, deaths = tonumber(g.deaths) or 0, place = place,
        grudgeId = g.id, open = type(vol) == "table" and { type = "volume", id = vol.id, cardId = cardId } or nil }
end

-- the best find of a kept run in the period; else the weightiest moment
function KINDS.find(cx)
    local R = ns.narrator
    for _, st in ipairs(cx.runs) do
        local adv = ns.StoryRun and ns.StoryRun(st) or nil
        local ok, it = false, nil
        if R and R.BestItem and type(adv) == "table" then ok, it = pcall(R.BestItem, adv) end
        if ok and type(it) == "table" and Plain(it.name) ~= "" then
            return { kind = "find", item = Plain(it.name), q = it.q, place = Place(st), storyId = st.id,
                open = { type = "story", id = st.id } }
        end
    end
    local w = cx.weighty
    if w and cx.vol then
        return { kind = "moment", title = StripC(w.title), place = Plain(w.sub) ~= "" and Plain(w.sub) or Plain(cx.vol.place),
            open = { type = "volume", id = cx.vol.id, cardId = w.id } }
    end
    return nil
end

-- (Build 2, the mockup's three) new moments, the grudge, the best find; a
-- kept group run's slip stands only where one of those is missing, and then
-- first (the stand beside the journal already shows that run)
T.ORDER = { "zone", "grudge", "find" }
T.FILL = "run"

-- ---------------------------------------------------------
-- The words of a slip (each within its budget, or the slip is dropped)
-- ---------------------------------------------------------
local WORD = {}
T.WORD = WORD
local B = T.BUDGET
local function Times(n) return T.TIMES[math.max(1, math.min(#T.TIMES, tonumber(n) or 1))] end

function WORD.run(s, cx)
    local lead = FirstFit({ Cap(s.place), T.WORDS.keptShort }, B.lead)
    local foes = T.FOES[s.runKind] or T.FOES.dungeon
    local facts, group = { kept = true }, "slip.run"
    if cx.head == "last" then group, facts.last = "slip.run.last", true
    elseif s.lords == 1 then group, facts.one = "slip.run.one", true
    elseif s.lords > 1 then group, facts.lords = "slip.run.many", true end
    local sub = ns.BankSay and ns.BankSay("tonight", group, facts,
        { foe = foes[1], foes = foes[2], Lords = Cap(Number(s.lords)), lords = Number(s.lords) }, tostring(s.storyId) .. ":slip")
    return lead, FirstFit({ sub and Cap(sub) or nil }, B.sub)
end

function WORD.zone(s)
    local W = T.WORDS
    -- (the new ones when there are any, else all of the period's)
    local n = s.unseen > 0 and s.unseen or s.count
    local long = string.format(Plural(s.unseen > 0 and W.moments or W.momentsSeen, n), n, s.place)
    local subs = s.subs
    local around = {}
    if #subs >= 2 then around[#around + 1] = string.format(W.pair, subs[1], subs[2]) end
    if #subs >= 1 then around[#around + 1] = subs[1] end
    if s.highlight then around[#around + 1] = s.highlight end
    if s.place ~= "" and Fits(long, B.lead) then
        local capped = {}
        for i, a in ipairs(around) do capped[i] = Cap(a) end
        return long, FirstFit(capped, B.sub)
    end
    -- (the zone moves down to the muted line)
    local short = string.format(Plural(s.unseen > 0 and W.momentsShort or W.momentsSeenShort, n), n)
    local subs2 = {}
    if s.place ~= "" then
        for _, a in ipairs(around) do subs2[#subs2 + 1] = string.format(W.dash, s.place, a) end
        subs2[#subs2 + 1] = s.place
    else
        for _, a in ipairs(around) do subs2[#subs2 + 1] = a end
    end
    return short, FirstFit(subs2, B.sub)
end

-- (Build 2) never a bare label: the lead is ALWAYS "[label]: [name]", and
-- the slip also carries the two parts (label, name) so the journal can set
-- the name beside the label or whole on the next line. The lead has no
-- budget here (the journal fits it or drops the slip, logged); only the
-- second line is chosen within its budget.
function WORD.grudge(s)
    local W = T.WORDS
    local label = W.grudge[s.status] or W.grudge.open
    s.label, s.name = label, s.foe
    local fell = s.deaths > 1 and Times(s.deaths) or nil
    local subs = {}
    if s.place ~= "" then
        if fell and B == T.BUDGET_LONG then subs[#subs + 1] = string.format(W.scoreFell, s.place, fell) end
        subs[#subs + 1] = string.format(W.score, s.place)
    end
    if fell then subs[#subs + 1] = Cap(string.format(W.fellTo, fell)) end
    return string.format(W.colon, label, s.foe), FirstFit(subs, B.sub)
end

function WORD.find(s)
    local W = T.WORDS
    s.label, s.name = W.find, s.item
    return string.format(W.colon, W.find, s.item), FirstFit({ Cap(s.place) }, B.sub)
end

function WORD.moment(s)
    local W = T.WORDS
    if s.title == "" then return nil end
    s.label, s.name = W.moment, s.title
    return string.format(W.colon, W.moment, s.title), FirstFit({ Cap(s.place) }, B.sub)
end

-- The slips of the page: (slips, dropped)
function T.Slips(head, now, from)
    local slips, dropped = {}, {}
    if head ~= "tonight" and head ~= "last" then return slips, dropped end
    -- the period
    local all = All()
    local to = now + 60
    if head == "last" then
        local newest
        for _, e in ipairs(all) do if e.at < from then newest = e break end end
        if not newest then return slips, dropped end
        from = ns.DayStart(newest.at)
        to = from + 86400
    end
    local cx = { head = head, runs = {}, cards = {} }
    -- (the runs, newest first, through the same gate as the lines)
    for _, e in ipairs(all) do
        if e.kind == "run" and e.at >= from and e.at < to and e.open then
            local st = ns.FindStory and ns.FindStory(e.open.id) or nil
            if type(st) == "table" then cx.runs[#cx.runs + 1] = st end
        end
    end
    if not (ns.Get and ns.Get("soloVolumes") == false) then
        local vol = ns.ActiveVolume and ns.ActiveVolume() or nil
        if type(vol) == "table" and not vol.deleted then
            cx.vol = vol
            cx.cards = CardsIn(vol, from, to)
            -- the weightiest card of the period
            local rank = {}
            for i, arc in ipairs(T.WEIGHTY) do rank[arc] = i end
            for _, c in ipairs(cx.cards) do
                local r = rank[c.arc or ""]
                if r and StripC(c.title) ~= "" and (not cx.weighty or r < (rank[cx.weighty.arc] or 99)) then cx.weighty = c end
            end
        end
    end
    local function Make(kind)
        local ok, s = pcall(KINDS[kind], cx)
        if not ok then
            ns.Debug("error", "tonight slip " .. kind .. ": " .. tostring(s))
            return nil
        end
        if not (s and s.open) then return nil end
        -- (the long wording, then the short one; the journal tries them in
        -- that order and keeps the first that fits its lines)
        B = T.BUDGET_LONG
        local okL, leadL, subL = pcall(WORD[s.kind], s, cx)
        B = T.BUDGET_TIGHT
        local okT, leadT, subT = pcall(WORD[s.kind], s, cx)
        B = T.BUDGET
        local okW, lead, sub = pcall(WORD[s.kind], s, cx)
        if not (okW and lead) and okL and leadL then okW, lead, sub, okL, leadL, subL = true, leadL, subL, false, nil, nil end
        if okW and lead then
            s.lead, s.sub = lead, sub
            if okL and leadL and (leadL ~= lead or subL ~= sub) then s.leadLong, s.subLong = leadL, subL end
            if okT and leadT and (leadT ~= lead or subT ~= sub) then s.leadTight, s.subTight = leadT, subT end
            return s
        end
        dropped[#dropped + 1] = s.kind .. ": " .. (okW and "too long" or tostring(lead))
        return nil
    end
    for _, kind in ipairs(T.ORDER) do
        if #slips >= T.SLIPS then break end
        local s = Make(kind)
        if s then slips[#slips + 1] = s end
    end
    if #slips < T.SLIPS and T.FILL then
        local s = Make(T.FILL)
        if s then table.insert(slips, 1, s) end
    end
    return slips, dropped
end
