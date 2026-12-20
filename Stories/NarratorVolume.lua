-- Retold - NarratorVolume.lua (1.4, Solo Living Volumes, milestone 3)
-- The built-in writer of a living volume: a character's road through one
-- zone, or one month at the top of the road (Features/Solo keeps the facts,
-- the beats). Two things are made here:
--  * the cards: one moment or one small arc of a visit each, as the left
--    page shows it (a title and two or three sentences). Built when asked,
--    kept in memory until the volume changes, never saved as text;
--  * the book ("Read full book"): one short chapter a visit (a month's
--    volume: one an evening), made of the cards' sentences read as prose,
--    saved through ns.SetVolumeStory with the cards as its scenes.
-- The words come from Banks/Bank_Volume.lua; a fall is told by the fall
-- narrator (NarratorFalls.lua, F.Solo), never by a plain "killed by" line.
-- Every pick is seeded by the volume's id and the card's id: the same volume
-- always reads the same. The wording of each card's first sentence is
-- remembered in the volume (vol.kept, through ns.VolumeKeepLine), so a card
-- keeps its words while later cards are added; a card whose own beats
-- changed may be worded anew.
--   ns.VolumeCards(vol)          -> the cards, oldest first
--   ns.BuildVolumeBook(vol)      -> ok, storyId
--   ns.VolumeBookFresh(vol)      -> storyId (builds only when needed)
--   ns.VolumeMomentsSince(vol)   -> moments added since the owner's own telling
-- A card (the shape the pages and Stories/TaleVolume.lua read):
--   id, arc, visit, at, sub, lv, title, lines, beatIds, art, quote, ember,
--   epilogue, first   (Dev/SOLO_VOLUMES_M3_SPEC.md, "The card"), and since
--   the rulings of 17 Dec: preview (one line as typed, when the card holds
--   typed words), grudgeId (the grudge it opens or settles), folded (the ids
--   of plain level-ups folded into it; they are in beatIds too)
-- Data in, text out. Nothing is saved here but through the data functions
-- named above (Features/Solo/SoloVolumeLife.lua, Stories/Stories.lua).
local _, ns = ...

local VN = {}
ns.narratorVolume = VN

VN.ERRAND_STAKES = 5   -- a turned-in errand this weighty is a card of its own
VN.HOUR = 3600         -- a talk, a blessing and a save from one person this close: one card
VN.PARA_MOST = 4       -- sentences a paragraph of the full telling holds (a stitched pair may run over)
VN.RAISE_WINDOW = 600  -- a stranger's raise this soon after a fall, at the same spot: one arc in the telling
VN.LEVEL_WINDOW = 900  -- a fall this soon after a step up the road: the telling's dry word between them
VN.RING = 8            -- wordings the volume's ring remembers
VN.MOST_LINES = 3      -- sentences a card says

local GOLD, MUTED = "ffd100", "9aa5b4"
local function C(hex, s) return "|cff" .. hex .. s .. "|r" end
VN.C, VN.GOLD, VN.MUTED = C, GOLD, MUTED
local function Words() return ns.NarratorWords() end
local function Cap(s) return Words().Cap(s) end
local function First(n) return tostring(n or ""):match("^(%S+)") or tostring(n or "") end
local function Now() return time and time() or 0 end

-- =========================================================
-- Counts in words (a figure never reaches the telling)
-- =========================================================
local ONES = { [0] = "no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
    "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen" }
local TENS = { [2] = "twenty", [3] = "thirty", [4] = "forty", [5] = "fifty", [6] = "sixty", [7] = "seventy", [8] = "eighty", [9] = "ninety" }
local NTH = { "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh", "twelfth" }

function VN.Number(n)
    n = math.floor(tonumber(n) or 0)
    if n < 0 then n = 0 end
    if ONES[n] then return ONES[n] end
    if n < 100 then
        local t, o = math.floor(n / 10), n % 10
        return TENS[t] .. (o > 0 and ("-" .. ONES[o]) or "")
    end
    return "a great many"
end
function VN.Times(n)
    n = tonumber(n) or 0
    if n == 1 then return "once" end
    if n == 2 then return "twice" end
    return VN.Number(n) .. " times"
end
function VN.Nth(n) return NTH[tonumber(n) or 0] end
local TENTH = { [10] = "tenth", [20] = "twentieth", [30] = "thirtieth", [40] = "fortieth", [50] = "fiftieth", [60] = "sixtieth" }
function VN.Tenth(n) return TENTH[tonumber(n) or 0] end

-- =========================================================
-- Whose road it is
-- =========================================================
-- the character table that holds `vol`, and its full name
function VN.Owner(vol)
    local mine = ns.soloVol and ns.soloVol.Mine and ns.soloVol.Mine()
    if mine and mine[vol.id] == vol then return ns.CharState(), ns.Me(), true end
    local chars = type(RetoldDB) == "table" and type(RetoldDB.chars) == "table" and RetoldDB.chars or {}
    for key, c in pairs(chars) do
        if type(c) == "table" and type(c.volumes) == "table" and c.volumes[vol.id] == vol then
            local name = type(c.name) == "string" and c.name or (ns.StripRealm and ns.StripRealm(tostring(key)) or tostring(key))
            return c, name, false
        end
    end
    return nil, ns.Me(), false
end

-- the slots every line may use: the name and the character's own words
function VN.Person(vol)
    local c, full, me = VN.Owner(vol)
    local sex
    if me and UnitSex then
        local ok, s = pcall(UnitSex, "player")
        sex = ok and ns.SafeNum(s) or nil
    elseif type(c) == "table" and (c.sex == 2 or c.sex == 3) then
        -- (1.4, step 49) another character of this account: the sex its own table kept
        sex = c.sex
    end
    local L = ns.NARRATOR_LEXICON and (ns.NARRATOR_LEXICON[ns.NarratorLanguage()] or ns.NARRATOR_LEXICON.enUS)
    local pr = L and L.report and L.report.person and L.report.person[sex or 0]
    local who = First(full)
    if who == "" then who = "the traveller" end
    return {
        who = who, Who = who, full = full or who, char = c,
        they = pr and pr.sub or "they", them = pr and pr.obj or "them", their = pr and pr.pos or "their",
        themself = pr and pr.refl or "themself", were = pr and "was" or "were",
        Their = Cap(pr and pr.pos or "their"),
    }
end

-- the place as a sentence says it ("the Barrens"), and as a title does
local function PlaceOf(vol)
    if vol.mode == "endgame" then
        local m = tonumber(tostring(vol.month or ""):match("%-(%d+)$"))
        local B = ns.SEASON_DATE_WORDS and (ns.SEASON_DATE_WORDS[ns.NarratorLanguage()] or ns.SEASON_DATE_WORDS.enUS)
        local name = m and B and B.monthWords and B.monthWords[m] or "That Month"
        return name, name
    end
    local p = tostring(vol.place or "the road")
    return Words().Place(p), p
end
VN.PlaceOf = PlaceOf

-- =========================================================
-- Beats into cards: a small table of rules
-- =========================================================
-- the arc a beat starts when it joins no card
VN.ARC = {
    arrive = function(b) return (tonumber(b.visit) or 1) > 1 and "return" or "arrival" end,
    death = "fall", grudge = "debt", revenge = "settled", elite = "named", rare = "named",
    stranger = function(b) return (b.how == "friend" or b.how == "pug") and "company" or "stranger" end,
    level = "road", gear = "road",
    -- (an errand the game marks for a group, a dungeon or a raid, or an elite one, stands alone too)
    quest_turn = function(b) return ((tonumber(b.stakes) or 0) >= VN.ERRAND_STAKES or b.tag) and "errand" or "road" end,
    close_call = "edge",
    milestone = function(b) return b.how == "mark" and "mark" or "kept" end,
    dungeon_link = "tale",
}
function VN.ArcOf(b)
    if b.isEpilogue then return "later" end
    local a = VN.ARC[b.kind]
    if type(a) == "function" then return a(b) end
    return a or "road"
end

local function FoeKey(b)
    if b.kind ~= "death" and b.kind ~= "grudge" then return nil end
    if b.cause then return "cause:" .. tostring(b.cause):upper() end
    if type(b.foe) == "string" and b.foe ~= "" then return "foe:" .. b.foe:lower() end
    return "none"
end

local TALKY = { talk = true, buff = true, save = true, res = true }
-- A beat joins the first card a rule allows (among the cards of its own
-- visit; `newest`: only the visit's newest card), else starts its own.
-- `becomes`: the arc the card turns into.
VN.JOIN = {
    -- the deaths to one foe (or to one cause) in one visit
    { into = { fall = true, debt = true }, test = function(card, b) return b.kind == "death" and card.foeKey == FoeKey(b) end },
    -- a grudge joins the deaths that opened it
    { into = { fall = true }, becomes = "debt", test = function(card, b) return b.kind == "grudge" and card.foeKey == FoeKey(b) end },
    -- a talk, a blessing, a save and a raising from the same person within the hour
    { into = { stranger = true }, test = function(card, b)
        return b.kind == "stranger" and TALKY[b.how] and b.who ~= nil and card.who == b.who
            and (tonumber(b.at) or 0) - card.lastAt <= VN.HOUR
    end },
    -- the plain road beats of a quiet stretch
    { into = { road = true }, newest = true, test = function(_, b) return VN.ArcOf(b) == "road" end },
    -- close calls in a row
    { into = { edge = true }, newest = true, test = function(_, b) return b.kind == "close_call" end },
}

function VN.Group(vol)
    local cards, scopes = {}, {}
    for _, b in ipairs(type(vol.beats) == "table" and vol.beats or {}) do
        if type(b) == "table" and b.kind then
            local arc = VN.ArcOf(b)
            local scope = b.isEpilogue and "later" or tostring(b.visit or 1)
            local list = scopes[scope] or {}
            scopes[scope] = list
            local into
            if arc ~= "later" then
                for _, rule in ipairs(VN.JOIN) do
                    if rule.newest then
                        local c = list[#list]
                        if c and rule.into[c.arc] and rule.test(c, b) then into = c end
                    else
                        for i = #list, 1, -1 do
                            local c = list[i]
                            if rule.into[c.arc] and rule.test(c, b) then into = c break end
                        end
                    end
                    if into then
                        if rule.becomes then into.arc = rule.becomes end
                        break
                    end
                end
            end
            local at = tonumber(b.at) or 0
            if into then
                into.beats[#into.beats + 1] = b
                into.lastAt = math.max(into.lastAt, at)
            else
                local c = { arc = arc, beats = { b }, foeKey = FoeKey(b), who = b.kind == "stranger" and b.who or nil, lastAt = at }
                list[#list + 1] = c
                cards[#cards + 1] = c
            end
        end
    end
    -- oldest first, a visit's cards inside their visit, the later ones last
    for i, c in ipairs(cards) do c.order = i end
    table.sort(cards, function(a, b)
        local la, lb = a.arc == "later" and 1 or 0, b.arc == "later" and 1 or 0
        if la ~= lb then return la < lb end
        local va, vb = tonumber(a.beats[1].visit) or 1, tonumber(b.beats[1].visit) or 1
        if va ~= vb then return va < vb end
        local ta, tb = tonumber(a.beats[1].at) or 0, tonumber(b.beats[1].at) or 0
        if ta ~= tb then return ta < tb end
        return a.order < b.order
    end)
    -- a plain single level-up folds into a neighbouring card where the visit has richer moments
    return VN.FoldLevels and VN.FoldLevels(cards) or cards
end

-- =========================================================
-- Picking words
-- =========================================================
-- cx: { vol, p (the person's slots), seed (the card's), ring, state, keep, used (titles) }
local function Slots(cx, extra)
    local t = {}
    for k, v in pairs(cx.p) do if type(v) == "string" then t[k] = v end end
    t.place, t.Place, t.month, t.Month = cx.place, cx.Place, cx.place, cx.Place
    t.sub, t.Sub = cx.sub, cx.sub
    for k, v in pairs(extra or {}) do t[k] = v end
    return t
end

local function Fill(tpl, slots)
    return (tostring(tpl):gsub("{(%w+)}", function(k) local v = slots[k] return v ~= nil and tostring(v) or "" end))
end
VN.Fill, VN.Slots = Fill, Slots

-- One sentence of the bank: the most specific group under `prefix` that the
-- facts allow. `lead`: the card's first sentence (its pick is the kept one).
-- Returns the sentence, the group, the wording's number.
-- the head verb of a wording, for the groups whose ring must not repeat one
VN.HEADS = { ["road.level"] = true, ["road.levels"] = true }
VN.HEAD_VERBS = { "grew", "made", "came", "took", "rose", "left", "carried", "gained" }
function VN.Head(tpl)
    local low = " " .. tostring(tpl or ""):lower():gsub("[^%a]+", " ") .. " "
    for _, v in ipairs(VN.HEAD_VERBS) do if low:find(" " .. v .. " ", 1, true) then return v end end
    return nil
end

function VN.Say(cx, prefix, facts, extra, lead)
    local g = ns.BankBest("volume", prefix, facts)
    local lines = g and ns.BankLines("volume", g, facts)
    if type(lines) ~= "table" or #lines == 0 then return nil end
    local at
    local keep = lead and cx.keep
    local heads = VN.HEADS[g] and cx.state
    if keep and keep.group == "volume/" .. g and lines[keep.n] then
        at = keep.n
    else
        at = (ns.BankHash(cx.seed .. "|" .. prefix) % #lines) + 1
        if #lines > 1 then
            local warm = {}
            for _, k in ipairs(cx.ring) do warm[k] = true end
            for step = 0, #lines - 1 do
                local cand = ((at - 1 + step) % #lines) + 1
                local hot = heads and heads.lastHead and VN.Head(lines[cand]) == heads.lastHead
                if not warm[ns.BankFrameKey("volume", g, cand)] and not hot then at = cand break end
            end
        end
    end
    if heads then heads.lastHead = VN.Head(lines[at]) end
    cx.ring[#cx.ring + 1] = ns.BankFrameKey("volume", g, at)
    while #cx.ring > VN.RING do table.remove(cx.ring, 1) end
    local tpl = lines[at]
    -- the card's spot, led into its first sentence (when the line does not name it)
    if lead and cx.leadIn then
        local atEnd = cx.leadEnd and ns.narratorFalls.PlaceAtEnd(tpl, cx.leadEnd)
        if atEnd then tpl, cx.ledAt = atEnd, 0
        elseif not tpl:find("{[sS]ub}") and not tpl:find("[%.!%?] ") then
            tpl = ns.narratorFalls.LeadIn(tpl, cx.leadIn)
            cx.ledAt = cx.atIdx
        end
        cx.leadIn, cx.leadEnd = nil, nil
    end
    local s = Fill(tpl, Slots(cx, extra))
    s = ns.PossessiveS(s)
    return Cap(s), g, at
end

-- a title's case: the run books' title case, with "with", "from" and "by"
-- small inside it ("A Duel with Osric Fenwhistle") and its last word capped
VN.TITLE_SMALL = { With = "with", From = "from", By = "by" }
function VN.TitleCase(s)
    local words = {}
    for w in Words().Title(s):gmatch("%S+") do words[#words + 1] = w end
    for i = 2, #words - 1 do words[i] = VN.TITLE_SMALL[words[i]] or words[i] end
    if #words > 1 then words[#words] = words[#words]:gsub("^%l", string.upper) end
    return table.concat(words, " ")
end

-- a card's title: never one another card of the volume already has
function VN.Title(cx, prefix, facts, extra)
    local g = ns.BankBest("volume", prefix, facts)
    local lines = g and ns.BankLines("volume", g, facts)
    if type(lines) ~= "table" or #lines == 0 then return nil end
    local start = (ns.BankHash(cx.seed .. "|title") % #lines) + 1
    local first
    for step = 0, #lines - 1 do
        local t = VN.TitleCase(Fill(lines[((start - 1 + step) % #lines) + 1], Slots(cx, extra)))
        first = first or t
        if not cx.used[t] then cx.used[t] = true return t end
    end
    return first
end

-- a foe as a line says it: by name (one foe of its own), with its article
-- (one of a kind), or in the plural
local function FoeWords(b)
    local W = Words()
    local foe = tostring(b.foe or "")
    local a, bare = W.Article(foe)
    local k = b.foeKind
    local one = b.isPlayer or k == "elite" or k == "rare" or k == "rareelite" or k == "worldboss" or k == "pvp"
        or (ns.narratorFalls and ns.narratorFalls.Lord(foe) ~= nil)
    return {
        -- (an enemy player the book does not name, as a shared copy has it: "a stranger")
        unnamed = (b.isPlayer or k == "pvp") and foe:lower() == "a stranger" or nil,
        one = one and true or false,
        name = a .. bare,                       -- "Mor'Ladim", "the Old Ogre"
        a = one and (a .. bare) or W.A(foe),    -- "a Defias Pillager"
        bare = foe,                             -- "every Defias Pillager"
        many = W.Plural(foe),                   -- "Defias Pillagers"
    }
end

local function Has(list, s) for _, x in ipairs(list) do if x == s then return true end end return false end
VN.Has = Has
local function Add(lines, s) if s and #lines < VN.MOST_LINES and not Has(lines, s) then lines[#lines + 1] = s end end


local function Of(card, kind)
    local out = {}
    for _, b in ipairs(card.beats) do if b.kind == kind then out[#out + 1] = b end end
    return out
end

-- =========================================================
-- The words of each arc: fn(cx, card) -> title, lines, keptGroup, keptN
-- =========================================================
VN.WORD = {}
local WORD = VN.WORD

local function Arrive(cx, card, again)
    local b = card.beats[1]
    local f = { t = true, arrival = not again or nil, ["return"] = again or nil, sub = cx.sub and true or nil }
    local title = VN.Title(cx, again and "t.return" or "t.arrival", f)
    local lf = { arrive = not again or nil, ["return"] = again or nil, sub = cx.sub and true or nil }
    local nth = again and VN.Nth(b.visit)
    if nth then lf.nth = true end
    local s, g, n = VN.Say(cx, again and "return" or "arrive", lf, { nth = nth }, true)
    return title, { s }, g, n
end
WORD.arrival = function(cx, card) return Arrive(cx, card, false) end
WORD["return"] = function(cx, card) return Arrive(cx, card, true) end

-- a fall, or the deaths and the grudge they opened (a debt)
local WORLD_TITLE = { FALLING = "falling", DROWNING = "water", FATIGUE = "water", FIRE = "fire", LAVA = "fire", SLIME = "slime" }
-- a blow the game names for any plain stroke says nothing of its own
VN.PLAIN_BLOW = { melee = true, attack = true, ["auto attack"] = true, ["auto shot"] = true, shoot = true }
-- (the world's ways of dying that a second time is told dryly: NarratorFalls F.WORLD)
VN.AGAIN = { FALLING = "falling", FIRE = "fire", LAVA = "fire", DROWNING = "water", FATIGUE = "water" }
local function Blow(d)
    local b = d and type(d.blow) == "string" and d.blow ~= "" and d.blow or nil
    if b and VN.PLAIN_BLOW[b:lower()] then return nil end
    return b
end

local function Fall(cx, card)
    local deaths, grudge = Of(card, "death"), Of(card, "grudge")[1]
    local lines, kg, kn = {}, nil, nil
    local d = deaths[1]
    local F = ns.narratorFalls
    local fw = FoeWords(grudge or d or {})
    if d and d.isPlayer and d.foe and Blow(d) then
        -- a player's killing blow, by its own name (the fall narrator's ring sees it as a fall)
        local s, g, n = VN.Say(cx, "fall.player.blow", { fall = true, player = true, blow = true }, { foe = fw.name, blow = Blow(d) }, true)
        if s then
            lines[1], kg, kn = s, g and ("volume/" .. g), n
        end
    end
    -- the same way of dying as an earlier card of this volume (a long drop, fire,
    -- deep water): the narrator's dry word, not the fall line again
    local again = d and d.cause and VN.AGAIN[tostring(d.cause):upper()]
    local seen = cx.state.worldSeen or {}
    cx.state.worldSeen = seen
    if #lines == 0 and again and (seen[again] or 0) > 0 then
        local s, g, n = VN.Say(cx, "fall.again." .. again, { fall = true, again = true, [again] = true }, nil, true)
        if s then lines[1], kg, kn = s, g and ("volume/" .. g), n end
    end
    for _, x in ipairs(deaths) do
        local w = x.cause and VN.AGAIN[tostring(x.cause):upper()]
        if w then seen[w] = (seen[w] or 0) + 1 end
    end
    if #lines == 0 and d and F and F.Solo then
        local s, g, n = F.Solo(d, { who = cx.p.who, them = cx.p.them, their = cx.p.their, they = cx.p.they, were = cx.p.were,
            seed = cx.seed .. "|fall", state = cx.state, keep = cx.keep, leadIn = cx.leadIn, leadEnd = cx.leadEnd })
        if s then
            lines[1], kg, kn = s, g, n
            if cx.leadIn then
                local front = s:sub(1, #cx.leadIn) == Cap(cx.leadIn)
                cx.ledAt = front and cx.atIdx or 0
            end
            cx.leadIn, cx.leadEnd = nil, nil
        end
    end
    -- the count of falls: a fact, told before the vow it led to
    local fact
    if #deaths >= 2 then
        local foe = d and d.foe and (fw.one and fw.name or ("the " .. fw.many)) or nil
        fact = VN.Say(cx, "fall.more", { fall = true, more = true, foe = foe and true or nil }, { foe = foe, times = VN.Times(#deaths) })
    elseif grudge and #deaths == 0 and (tonumber(grudge.deaths) or 0) >= 2 then
        fact = VN.Say(cx, "debt.count", { debt = true, count = true }, { times = VN.Times(grudge.deaths) })
    end
    if grudge then
        local k = grudge.foeKind
        local f = { debt = true, kind = k == "mob" or nil, player = k == "pvp" or nil, one = (k ~= "mob" and k ~= "pvp") or nil,
            unnamed = fw.unnamed }
        local foe = k == "mob" and fw.bare or fw.name
        -- (a creature of a kind: "that was twice now", then "from then on")
        if k == "mob" and fact then Add(lines, fact) fact = nil end
        local s, g, n = VN.Say(cx, "debt", f, { foe = foe }, #lines == 0)
        if #lines == 0 then kg, kn = g and ("volume/" .. g), n end
        Add(lines, s)
    end
    Add(lines, fact)
    for _, b in ipairs(deaths) do
        if b.first then Add(lines, (VN.Say(cx, "fall.first", { fall = true, first = true }))) break end
    end
    local title
    if grudge then
        local k = grudge.foeKind
        title = VN.Title(cx, "t.debt", { t = true, debt = true, one = (k ~= "mob" and k ~= "pvp") or nil, kind = k == "mob" or nil,
            sub = cx.sub and true or nil }, { FoeT = Words().Title(fw.name), FoesT = Words().Title(fw.many) })
    else
        local w = d and d.cause and WORLD_TITLE[tostring(d.cause):upper()]
        local f = { t = true, fall = true, sub = (not w and cx.sub) and true or nil }
        if w then f["world:" .. w] = true end
        title = VN.Title(cx, "t.fall", f)
    end
    return title, lines, kg, kn
end
WORD.fall, WORD.debt = Fall, Fall

-- the character stood at the top of the road (level 60, or a month's volume)
VN.TOP = 60
function VN.AtTop(cx, b)
    return (tonumber(b.lv) or 0) >= VN.TOP or (cx.vol and cx.vol.mode == "endgame") or false
end

-- who stood with a revenge that was not at the fall it pays back
local function WithSet(b)
    local t, n = {}, 0
    for _, w in ipairs(type(b.with) == "table" and b.with or {}) do
        local nm = type(w) == "table" and w.name or w
        if type(nm) == "string" and nm ~= "" then t[nm] = true n = n + 1 end
    end
    return t, math.max(n, tonumber(b.withCount) or 0)
end
function VN.NewHelp(vol, b)
    local now, many = WithSet(b)
    if many == 0 then return false end
    local was, wasMany = {}, 0
    for _, x in ipairs(type(vol) == "table" and type(vol.beats) == "table" and vol.beats or {}) do
        if x ~= b and b.grudgeId and x.grudgeId == b.grudgeId and (x.kind == "grudge" or x.kind == "death") then
            local t, n = WithSet(x)
            for k in pairs(t) do was[k] = true end
            wasMany = math.max(wasMany, n)
        end
    end
    for k in pairs(now) do if not was[k] then return true end end
    return many > wasMany
end

WORD.settled = function(cx, card)
    local b = Of(card, "revenge")[1] or card.beats[1]
    local k = b.foeKind
    local fw = FoeWords(b)
    local f = { settled = true, kind = k == "mob" or nil, player = k == "pvp" or nil, one = (k ~= "mob" and k ~= "pvp") or nil,
        unnamed = fw.unnamed }
    local lines = {}
    local s, g, n = VN.Say(cx, "settled", f, { foe = k == "mob" and fw.a or fw.name, foes = fw.many }, true)
    Add(lines, s)
    local names = {}
    if ns.Get("volumeStrangers") ~= false then
        for _, w in ipairs(type(b.with) == "table" and b.with or {}) do
            local nm = type(w) == "table" and w.name or w
            if type(nm) == "string" and nm ~= "" then names[#names + 1] = ns.StripRealm and ns.StripRealm(nm) or nm end
        end
    end
    -- how much stronger since the grudge began, in bands (never a count); not
    -- at the top of the road, where nobody grows, nor when others stood there
    -- who were not there at the fall (ruling of 18 Dec: the help, not the
    -- level, is what changed)
    local diff = tonumber(b.lvDiff)
    if diff and not VN.AtTop(cx, b) and not VN.NewHelp(cx.vol, b) then
        local band = (diff <= 0 and "same") or (diff <= 2 and "little") or "much"
        Add(lines, (VN.Say(cx, "settled." .. band, { settled = true, [band] = true })))
    end
    if b.wasUnfinished then Add(lines, (VN.Say(cx, "settled.unfinished", { settled = true, unfinished = true })))
    elseif #names > 0 then Add(lines, (VN.Say(cx, "settled.with", { settled = true, with = true }, { with = Words().List(names) })))
    elseif not b.withCount then Add(lines, (VN.Say(cx, "settled.alone", { settled = true, alone = true }))) end
    local title = VN.Title(cx, "t.settled", { t = true, settled = true, one = f.one or f.player, kind = f.kind },
        { FoeT = Words().Title(fw.name), FoesT = Words().Title(fw.many) })
    return title, lines, g and ("volume/" .. g), n
end

-- a stranger: the weightiest of what passed between you leads
local LEAD = { "res", "save", "duel", "gift", "craft", "trade", "buff", "talk" }
VN.LEAD = LEAD
local function Named() return ns.Get("volumeStrangers") ~= false end
WORD.stranger = function(cx, card)
    local by = {}
    for _, b in ipairs(card.beats) do by[b.how or "talk"] = by[b.how or "talk"] or b end
    local lead
    for _, how in ipairs(LEAD) do if by[how] then lead = by[how] break end end
    lead = lead or card.beats[1]
    local how = lead.how or "talk"
    local named = Named() and type(lead.who) == "string" and lead.who ~= ""
    local name = named and lead.who or "a stranger"
    local f = { stranger = true, [how] = true, named = named or nil, won = (how == "duel" and lead.won) and true or nil }
    -- (no wording for an unnamed one: the named wording, with "a stranger")
    if not ns.BankBest("volume", "stranger." .. how, f) then f.named = true end
    local lines = {}
    local s, g, n = VN.Say(cx, "stranger." .. how, f, { name = name }, true)
    Add(lines, s)
    if how ~= "talk" and by.talk then Add(lines, (VN.Say(cx, "stranger.also", { stranger = true, also = true }))) end
    -- the title says what passed and names the person in full ("A Duel with Osric Fenwhistle")
    local tf = { t = true, stranger = true, [how] = true, named = named or nil }
    local title = VN.Title(cx, "t.stranger", tf, { Name = name })
    return title, lines, g and ("volume/" .. g), n
end

WORD.company = function(cx, card)
    local b = card.beats[1]
    local lines, s, g, n = {}, nil, nil, nil
    local named = Named()
    if b.how == "friend" then
        local name = named and type(b.who) == "string" and b.who ~= "" and b.who or nil
        s, g, n = VN.Say(cx, "company.friend", { company = true, friend = true, named = name and true or nil }, { name = name }, true)
    else
        local names = {}
        for _, x in ipairs(type(b.names) == "table" and b.names or {}) do
            local nm = type(x) == "table" and x.name or x
            if type(nm) == "string" and nm ~= "" then names[#names + 1] = ns.StripRealm and ns.StripRealm(nm) or nm end
        end
        local few = named and #names > 0 and #names <= 3
        s, g, n = VN.Say(cx, "company.pug", { company = true, pug = true, names = few or nil },
            { names = few and Words().List(names) or nil, n = VN.Number(math.max(#names, 1)) }, true)
    end
    Add(lines, s)
    local title = VN.Title(cx, "t.company", { t = true, company = true, friend = (b.how == "friend" and named and b.who) and true or nil },
        { Name = b.who })
    return title, lines, g and ("volume/" .. g), n
end

WORD.named = function(cx, card)
    local b = card.beats[1]
    local fw = FoeWords(b)
    local lines = {}
    local s, g, n = VN.Say(cx, "named", { named = true, rare = b.kind == "rare" or nil, sub = cx.subNew and true or nil }, { foe = fw.name }, true)
    Add(lines, s)
    if b.first then Add(lines, (VN.Say(cx, "named.first", { named = true, first = true, rare = b.kind == "rare" or nil }))) end
    local title = VN.Title(cx, "t.named", { t = true, named = true }, { FoeT = Words().Title(fw.name) })
    return title, lines, g and ("volume/" .. g), n
end

WORD.road = function(cx, card)
    local levels, errands, gear = Of(card, "level"), Of(card, "quest_turn"), Of(card, "gear")
    local lines, kg, kn = {}, nil, nil
    local function Lead(s, g, n)
        if s and not kg then kg, kn = g and ("volume/" .. g), n end
        Add(lines, s)
    end
    -- a tenth step of the road is said plainly, with its number in words
    local tenth
    for _, b in ipairs(levels) do
        local t = VN.Tenth(tonumber(b.level) or tonumber(b.lv))
        if t then tenth = t end
    end
    if #levels == 1 and tenth then
        Lead(VN.Say(cx, "road.tenth", { road = true, tenth = true }, { nth = tenth }, true))
        cx.levelLine = #lines
    elseif #levels == 1 then
        Lead(VN.Say(cx, "road.level", { road = true, level = true, start = cx.start }, nil, true))
        cx.levelLine = #lines
    elseif #levels > 1 then
        Lead(VN.Say(cx, "road.levels", { road = true, levels = true, start = cx.start }, { times = VN.Times(#levels), n = VN.Number(#levels) }, true))
        cx.levelLine = #lines
        if tenth then Add(lines, (VN.Say(cx, "road.tenth.among", { road = true, tenth = true, among = true }, { nth = tenth }))) end
    end
    -- an errand by its own title, as the game gave it
    local titles = {}
    for _, b in ipairs(errands) do
        if type(b.title) == "string" and b.title ~= "" and not Has(titles, b.title) then titles[#titles + 1] = b.title end
    end
    if #errands == 1 and titles[1] then
        Lead(VN.Say(cx, "road.errand.title", { road = true, errand = true, title = true }, { quest = titles[1] }, #lines == 0))
    elseif #errands == 1 then Lead(VN.Say(cx, "road.errand", { road = true, errand = true }, nil, #lines == 0))
    elseif #errands > 1 and #titles == #errands and #titles <= 3 then
        Lead(VN.Say(cx, "road.errands.titles", { road = true, errands = true, titles = true }, { quests = Words().List(titles) }, #lines == 0))
    elseif #errands > 1 then Lead(VN.Say(cx, "road.errands", { road = true, errands = true }, { n = VN.Number(#errands) }, #lines == 0)) end
    local item = gear[1] and type(gear[1].name) == "string" and gear[1].name ~= "" and gear[1].name or nil
    if item then
        -- (where it was first worn, and for how many steps; old moments have neither)
        local g1 = gear[1]
        local zone = type(g1.eqZone) == "string" and g1.eqZone ~= "" and g1.eqZone or nil
        local worn = zone and math.floor(tonumber(g1.levelsWorn) or 0) or 0
        local steps = worn > 0 and (VN.Number(worn) .. (worn == 1 and " step" or " steps")) or nil
        Lead(VN.Say(cx, "road.gear", { road = true, gear = true, origin = zone and true or nil, worn = steps and true or nil },
            { item = item, zone = zone and Words().Place(zone), steps = steps }, #lines == 0))
    end
    -- the title names the thing: the piece put away, else the one errand, else the tenth step
    local W = Words()
    local tf, te = { t = true, road = true }, {}
    if item then tf.gear, te.ItemT = true, W.Title(item)
    elseif #titles == 1 then tf.errand, te.QuestT = true, W.Title(titles[1])
    elseif tenth then tf.tenth, te.Nth = true, Cap(tenth) end
    return VN.Title(cx, "t.road", tf, te), lines, kg, kn
end

WORD.errand = function(cx, card)
    local b = card.beats[1]
    local title = type(b.title) == "string" and b.title ~= "" and b.title or nil
    local lines = {}
    local s, g, n = VN.Say(cx, "errand", { errand = true, title = title and true or nil }, { quest = title }, true)
    Add(lines, s)
    return VN.Title(cx, "t.errand", { t = true, errand = true, title = title and true or nil }, { QuestT = title and Words().Title(title) }),
        lines, g and ("volume/" .. g), n
end

WORD.edge = function(cx, card)
    local b = card.beats[1]
    local by = b.by == "potion" and "potion" or (b.by == "heal" and "heal") or nil
    local lines = {}
    local s, g, n = VN.Say(cx, "edge", { edge = true, potion = by == "potion" or nil, heal = by == "heal" or nil }, nil, true)
    Add(lines, s)
    if #card.beats > 1 then Add(lines, (VN.Say(cx, "edge.more", { edge = true, more = true }, { times = VN.Times(#card.beats) }))) end
    return VN.Title(cx, "t.edge", { t = true, edge = true }), lines, g and ("volume/" .. g), n
end

WORD.kept = function(cx, card)
    local b = card.beats[1]
    local how = b.how == "tame" and "tame" or "mount"
    local name = type(b.name) == "string" and b.name ~= "" and b.name or nil
    local lines = {}
    local s, g, n = VN.Say(cx, "kept." .. how, { kept = true, [how] = true, named = name and true or nil },
        { mount = name and Words().A(name) }, true)
    Add(lines, s)
    return VN.Title(cx, "t.kept." .. how, { t = true, kept = true, [how] = true }), lines, g and ("volume/" .. g), n
end

WORD.mark = function(cx, card)
    local b = card.beats[1]
    local words = type(b.text) == "string" and b.text ~= "" and b.text or nil
    local lines = {}
    local s, g, n = VN.Say(cx, "mark", { mark = true, words = words and true or nil }, nil, true)
    Add(lines, s)
    if words then cx.markWords = words end
    return VN.Title(cx, "t.mark", { t = true, mark = true }), lines, g and ("volume/" .. g), n
end

WORD.tale = function(cx, card)
    local b = card.beats[1]
    local place = Words().Place(tostring(b.place or "the deep places"))
    local lines = {}
    local s, g, n = VN.Say(cx, "tale", { tale = true }, { place = place }, true)
    Add(lines, s)
    return VN.Title(cx, "t.tale", { t = true, tale = true }, { Place = Words().Title(tostring(b.place or "A Tale")) }), lines,
        g and ("volume/" .. g), n
end

-- after the book was closed: the moment as its own kind tells it (the card
-- stands under "Later on" and the full telling's chapter says the book was
-- closed, so the card does not say it again)
WORD.later = function(cx, card)
    local b = card.beats[1]
    local own = WORD[VN.ArcOf({ kind = b.kind, how = b.how, visit = 2, stakes = b.stakes, tag = b.tag })]
    if own then
        local title, lines, g, n = own(cx, card)
        if type(lines) == "table" and #lines > 0 then
            return title or VN.Title(cx, "t.later", { t = true, later = true }), lines, g, n
        end
    end
    return VN.Title(cx, "t.later", { t = true, later = true }), {}, nil, nil
end

-- =========================================================
-- The cards
-- =========================================================
local OWN_SPOT = { arrival = true, ["return"] = true, tale = true }
local function Sig(card)
    local ids = {}
    for _, b in ipairs(card.beats) do ids[#ids + 1] = tostring(b.id) end
    return table.concat(ids, ",")
end

local function OpenGrudge(c, id)
    if not (c and id and type(c.grudges) == "table") then return false end
    for _, g in pairs(c.grudges) do
        if type(g) == "table" and g.id == id then return g.status == "open" or g.status == "unfinished" end
    end
    return false
end

-- Word every card of `vol`. Returns the cards and, for the book, what each
-- card holds beyond them (its level line, a mark's words)
function VN.Make(vol)
    local p = VN.Person(vol)
    local place, Place = PlaceOf(vol)
    local kinds = ns.soloVol and ns.soloVol.kinds or {}
    local kept = type(vol.kept) == "table" and vol.kept or {}
    local ring, state, used = {}, { fallVerbs = {} }, {}
    local cards, extra = {}, {}
    local seen = {}
    local here = {}   -- the spot the last card named, so the next one does not say it again
    for _, raw in ipairs(VN.Group(vol)) do
        local b1 = raw.beats[1]
        local id = tostring(b1.id)
        local sig = Sig(raw)
        local k = kept[id]
        local keep = (type(k) == "table" and k.beats == sig) and k or nil
        local cx = { vol = vol, p = p, place = place, Place = Words().Title(Place), sub = b1.sub, seed = tostring(vol.id) .. "|" .. id,
            ring = ring, state = state, keep = keep, used = used, here = here, visit = tostring(b1.visit or 1) }
        -- the spot, led into the first sentence when it changed since the last card
        -- (18 Dec: about half the time at the end of that sentence instead, and
        -- never the same opening word two cards running; 1-3 lead in, 4-6 end)
        -- (a month book's chapter is a day, so a new day names where it opens again)
        local day = ""
        if vol.mode == "endgame" and date and tonumber(b1.at) then
            local okd, t = pcall(date, "*t", tonumber(b1.at) - 6 * 3600)
            if okd and type(t) == "table" then day = t.year .. "-" .. t.month .. "-" .. t.day .. "|" end
        end
        local spot = cx.sub and (cx.visit .. "|" .. day .. cx.sub)
        cx.subNew = spot and here.spot ~= spot or nil
        cx.start = (#cards == 0 and tonumber(b1.visit or 1) == 1) or nil
        local atN
        if keep and keep.at ~= nil then atN = tonumber(keep.at) or 0
        elseif spot and here.spot ~= spot and not OWN_SPOT[raw.arc] then
            atN = (ns.BankHash(cx.seed .. "|at") % 6) + 1
            -- (a spot said again later is said another way: Out by, then Near)
            local i, back = ((atN - 1) % 3) + 1, atN > 3
            here.said = here.said or {}
            if here.said[cx.sub] == i or here.lastAt == i then i = (i % 3) + 1 end
            if here.said[cx.sub] == i or here.lastAt == i then i = (i % 3) + 1 end
            here.said[cx.sub] = i
            atN = (back and 3 or 0) + i
        else atN = 0 end
        if atN > 0 then
            local i = ((atN - 1) % 3) + 1
            cx.atIdx = i
            local ph = ns.BankLines("volume", "at.sub", { at = true, sub = true })
            cx.leadIn = ph and ph[i] and Fill(ph[i], { sub = cx.sub }) or nil
            if atN > 3 then
                local pe = ns.BankLines("volume", "at.sub.end", { at = true, sub = true, ["end"] = true })
                cx.leadEnd = pe and pe[i] and Fill(pe[i], { sub = cx.sub }) or nil
            end
        end
        if spot then here.spot = spot end
        local word = WORD[raw.arc] or WORD.road
        local phraseIn, phraseEnd = cx.leadIn, cx.leadEnd
        local ok, title, lines, kg, kn = pcall(word, cx, raw)
        if cx.leadIn then atN = 0 end   -- (the card had no sentence to take it)
        -- (the spot phrase the first sentence took, so the full telling can leave it out where it says the spot already)
        local spotSaid
        if atN > 0 and ok then
            if cx.ledAt == 0 and phraseEnd then spotSaid = { tail = phraseEnd } elseif phraseIn then spotSaid = { front = phraseIn } end
        end
        here.lastAt = (atN > 0 and cx.ledAt) or 0
        if not ok then
            ns.Debug("error", "volume card " .. tostring(raw.arc) .. ": " .. tostring(title))
            title, lines = nil, {}
        end
        if type(lines) ~= "table" or #lines == 0 then lines = { Cap(p.who .. " was on the road.") } end
        local people = VN.People(raw)
        VN.OneName(lines, p, people)
        local lead = raw.arc == "debt" and (Of(raw, "grudge")[1] or b1) or b1
        local card = {
            id = b1.id, arc = raw.arc, visit = tonumber(b1.visit) or 1, at = tonumber(b1.at) or 0, sub = b1.sub, lv = tonumber(b1.lv),
            title = title or Words().Title(Place), lines = lines, beatIds = {},
            art = (kinds[lead.kind] and kinds[lead.kind].art) or lead.kind, how = lead.how,
            quote = nil, ember = nil, epilogue = nil, first = nil,
        }
        for _, b in ipairs(raw.beats) do
            card.beatIds[#card.beatIds + 1] = b.id
            if (type(b.lines) == "table" and #b.lines > 0) or (b.kind == "milestone" and type(b.text) == "string" and b.text ~= "") then card.quote = true end
            if b.grudgeId and b.kind == "grudge" and OpenGrudge(p.char, b.grudgeId) then card.ember = true end
            -- the grudge this card opens or settles, so the pages need not match it by name
            if b.grudgeId and (b.kind == "grudge" or b.kind == "revenge") and not card.grudgeId then card.grudgeId = b.grudgeId end
            if b.isEpilogue then card.epilogue = true end
            if b.first then card.first = true end
        end
        -- a plain level-up folded into this card: its beat goes with the card, no words of its own
        for _, b in ipairs(raw.folded or {}) do
            card.beatIds[#card.beatIds + 1] = b.id
            card.folded = card.folded or {}
            card.folded[#card.folded + 1] = b.id
        end
        -- one line as typed on the card: the player's own mark first, else the best line of a talk
        card.preview = VN.Preview and VN.Preview(raw) or nil
        cards[#cards + 1] = card
        local lvTop
        for _, b in ipairs(raw.beats) do
            if b.kind == "level" then lvTop = math.max(lvTop or 0, tonumber(b.level) or tonumber(b.lv) or 0) end
        end
        extra[#extra + 1] = { levelLine = cx.levelLine, level = lvTop, markWords = cx.markWords, raw = raw, people = people,
            quotes = VN.Quotes(cx, raw), spot = spotSaid }
        seen[id] = true
        -- the kept line: remembered once, and anew when the card's own beats changed
        if kg and kn and not (keep and keep.group == kg and keep.n == kn and tonumber(keep.at) == atN) and ns.VolumeKeepLine then
            ns.VolumeKeepLine(vol, id, kg, kn, sig, atN)
        end
    end
    -- a card that is gone (its beats were left out or pruned) is forgotten
    for id in pairs(kept) do
        if not seen[id] and ns.VolumeKeepLine then ns.VolumeKeepLine(vol, id, nil) end
    end
    return cards, extra
end

local cache = setmetatable({}, { __mode = "k" })
local function Stamp(vol)
    local last = vol.beats and vol.beats[#vol.beats]
    return table.concat({ #(vol.beats or {}), tostring(vol.nextBeatId), tostring(vol.state), tostring(last and last.id),
        tostring(vol.beats and vol.beats[1] and vol.beats[1].id) }, "|")
end

function ns.VolumeCards(vol)
    if type(vol) ~= "table" or type(vol.beats) ~= "table" then return {} end
    local c = cache[vol]
    local stamp = Stamp(vol)
    if c and c.stamp == stamp then return c.cards end
    local cards, extra = VN.Make(vol)
    cache[vol] = { stamp = stamp, cards = cards, extra = extra }
    return cards
end
function VN.Extra(vol)
    ns.VolumeCards(vol)
    return cache[vol] and cache[vol].extra or {}
end
function VN.Forget(vol) if vol then cache[vol] = nil end end
if ns.Listen then ns.Listen("volumeChanged", function(vol) if type(vol) == "table" then cache[vol] = nil end end) end
