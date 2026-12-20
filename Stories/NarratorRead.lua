-- Retold - NarratorRead.lua (0.8.0; 0.8.3 time, talk and emotes)
-- The built-in writer reads the run: each Full Log timeline line becomes
-- one event ({ kind = ..., t = seconds since the run began, ... }), and
-- the run's own numbers become the highlight card (the closest call, the
-- hardest fight, the item of the run). NarratorMoments.lua finds the
-- moments in these events and Narrator.lua tells them.
-- 0.8.3: every event has its time; a chat line knows its channel and
-- whether it was said in a fight; emotes, crowd control, a pet's death
-- and a fight's length and outcome are read too. Whispers are never read
-- (1.0: only that one was sent or came in, and with whom: never a word of
-- it, for strangers met on the road, NarratorRoad.lua).
-- Local only: it reads the saved run and adds no new data.
local _, ns = ...

local R = {}
ns.narrator = R
-- (1.3) the deaths the game's own recap told ("fell to ..."): only these may
-- say the foe put the reader down (NarratorFalls.lua). Kept beside the
-- events, not in them, so the plan and the book read as before.
R.RECAP = setmetatable({}, { __mode = "k" })

local CHAT = { Party = true, ["Party Leader"] = true, Raid = true, ["Raid Leader"] = true, Instance = true,
    ["Instance Leader"] = true, Say = true, Yell = true }

-- Gamer shorthand and chatter that is never quoted (the story rules'
-- list): a line made of these words alone is skipped
local SHORTHAND = {}
for w in ("mb my bad sry sorry ty thx thanks thank you np gj gg wp lol lmao rofl brb afk inc ready rdy r ok okay k kk yes no ya yep nope mana oom need drink drinking wait sec pull pulling go omg wtf haha hah hi hey yo bye cya oops ofc pls plz idk ah oh hm hmm"):gmatch("%S+") do SHORTHAND[w] = true end

-- 0.8.2: game talk that only a player says, never a character ("just low
-- hp, my bad", "pull the adds", "oom"): one of these words and the line
-- is not quoted
local JARGON = {}
for w in ("hp mp dps tanking aggro cd cds cc mob mobs adds oom lag lagging dc xp exp lvl micro rez buff buffs debuff nerf pug ffs tbh imo btw lfg lfm dmg kite kiting respec addon addons ui macro keybind afk brb ilvl"):gmatch("%S+") do JARGON[w] = true end
R.JARGON = JARGON

-- A chat line worth quoting: a real sentence said in character
function R.InCharacter(msg)
    if type(msg) ~= "string" then return false end
    if ns.IsOocText and ns.IsOocText(msg) then return false end
    if msg:lower():find("my bad", 1, true) then return false end
    local words, plain = 0, 0
    for w in msg:lower():gmatch("[%a']+") do
        if JARGON[w] then return false end
        words = words + 1
        if not SHORTHAND[w] then plain = plain + 1 end
    end
    if words < 4 or plain < 3 or #msg < 18 then return false end
    -- a long run of capitals, many "?!" or digits reads as chatter
    if msg:find("%u%u%u%u") or msg:find("[%?!][%?!][%?!]") then return false end
    local digits = select(2, msg:gsub("%d", ""))
    return digits <= 2
end

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- "3:12" -> 192, "40s" -> 40
local function Seconds(s)
    if not s then return nil end
    local m, sec = s:match("^(%d+):(%d%d)$")
    if m then return tonumber(m) * 60 + tonumber(sec) end
    return tonumber(s:match("^(%d+)s$"))
end
R.Seconds = Seconds

-- "Raptor Strike x6, Mongoose Bite x3, Wing Clip" -> { "Raptor Strike", ... }
local function MoveList(s)
    local list = {}
    for piece in (tostring(s or "") .. ","):gmatch("([^,]*),") do
        piece = Trim(piece):gsub("%s*x%d+$", "")
        if piece ~= "" and #list < 6 then table.insert(list, piece) end
    end
    return list
end

-- The moves in a fight or boss line: "used A x6, B; Barnabas Vonhausen: C"
-- -> { { who = "you", moves = {...} }, { who = "Barnabas Vonhausen", ... } }
local function Moves(rest)
    local out = {}
    for piece in (rest .. " - "):gmatch("(.-) %- ") do
        piece = Trim(piece)
        local isMoves = piece:match("^used ") ~= nil
        if not isMoves then
            -- "Barnabas Vonhausen: Smite" when you used nothing yourself
            local who = piece:match("^([^:;]+): %S")
            isMoves = who ~= nil and #who <= 40 and not who:find("%f[%w]%l") and not who:find("[%d\"%(]")
        end
        if isMoves then
            for part in (piece .. ";"):gmatch("([^;]*);") do
                part = Trim(part)
                local mine = part:match("^used (.+)$")
                if mine then
                    table.insert(out, { who = "you", moves = MoveList(mine) })
                else
                    local who, list = part:match("^(.-): (.+)$")
                    if who and who ~= "" then table.insert(out, { who = who, moves = MoveList(list) }) end
                end
            end
        end
    end
    return out
end
R.Moves = Moves

-- The names in "A, B and C fell" / "A, B fell"
local function NameList(s)
    local list = {}
    for n in (tostring(s or ""):gsub(" and ", ", ") .. ","):gmatch("([^,]*),") do
        n = Trim(n)
        if n ~= "" then table.insert(list, n) end
    end
    return list
end

-- The loot line's details: "(epic, won on a Need roll; Barnabas passed)",
-- "(rare, from Arugal) - put it on at once"
local function LootDetails(e, rest)
    if rest:find(" %- put it on at once") then e.worn = true; rest = rest:gsub(" %- put it on at once.*$", "") end
    local who, item, tail = rest:match("^(.-) received (%[.-%])%s*(.*)$")
    if not who then
        who, item, tail = rest:match("^(.-) received (.-) %((.-)%)$")
        if tail then tail = "(" .. tail .. ")" end
    end
    if not who then who, item = rest:match("^(.-) received (.+)$") end
    if not item then return nil end
    e.who, e.item = who, Trim(item:gsub("%s*[xX]%d+$", ""))
    local inner = tostring(tail or ""):match("^%((.*)%)$")
    if inner then
        for part in (inner .. ";"):gmatch("([^;]*);") do
            for bit in (part .. ","):gmatch("([^,]*),") do
                bit = Trim(bit)
                if bit == "epic" or bit == "rare" or bit == "legendary" then e.rarity = bit
                elseif bit:match("^won on a (%a+) roll$") then e.roll = bit:match("^won on a (%a+) roll$")
                elseif bit:match("^from (.+)$") then e.from = bit:match("^from (.+)$") end
            end
        end
    end
    return e
end

-- One timeline line into an event: { kind, ... } or nil
local function Parse(line)
    line = ns.StripColors(tostring(line or ""))
    local body = line:match("^%[%d+:%d+:%d+%]%s*(.*)$") or line
    local began = body:match("^Adventure began in (.+)$")
    if began then return { kind = "begin", place = began } end
    local tag, rest = body:match("^%[([^%]]+)%]%s*(.*)$")
    if not tag then return nil end
    local base = tag:match("^([^|]-)%s*|") or tag
    base = base:gsub("%s+$", "")
    if tag == "BOSS ENGAGED" then return { kind = "engage", foe = Trim(rest) } end
    if tag == "BOSS KILL" then
        -- 0.8.0: "Arugal after 3:12, attempt 2 - Thal fell - used ..."
        -- (0.7.1: "Arugal after a 45s fight - ...")
        local head = rest:match("^(.-) %- ") or rest
        local foe, dur = head:match("^(.-) after (%d+:%d%d)")
        if not foe then foe, dur = head:match("^(.-) after a (%d+s) fight") end
        local e = { kind = "bosskill", foe = Trim(foe or head:gsub(",.*$", "")), dur = Seconds(dur),
            attempt = tonumber(head:match("attempt (%d+)")), moves = Moves(rest) }
        e.fell = NameList(rest:match(" %- ([^%-]-) fell") or "")
        return e
    end
    if tag == "BOSS RESET" then
        local foe = rest:match("^(.-) survived the pull") or rest
        return { kind = "reset", foe = Trim(foe), pct = tonumber(rest:match("at (%d+)%%")), moves = Moves(rest) }
    end
    if tag:match("^WIPE") then
        -- a party wipe reads "Party wiped on X", a raid wipe "The raid wiped on X"
        local on = rest:gsub("^The raid wiped on ", "Party wiped on ", 1)
        return { kind = "wipe", foe = on:match("^Party wiped on (.-) at %d+%%") or on:match("^Party wiped on (.-) after")
            or on:match("^Party wiped on (.-) in "), pct = tonumber(rest:match(" at (%d+)%%")),
            pack = rest:match("^Party wiped fighting (.-) in ") }
    end
    if tag == "DEATH" then
        local who, foe = rest:match("^(.-) died %(fighting ([^,%)]+)")
        local blow, recap
        if not who then
            -- 0.8.1: "Vessa fell to Twilight Reaver's Arcing Smash (...)"
            -- (the foe stands before the last "'s ") or "Vessa fell to
            -- a blow from Twilight Reaver (...)"
            local name, to = rest:match("^(.-) fell to ([^%(]+)")
            if name then
                to = Trim(to)
                who = name
                foe = to:match("^a blow from (.+)$")
                if not foe then foe, blow = to:match("^(.+)'s (.-)$") end
                foe = foe or to
                -- (1.3: only the game's death recap says "fell to": it named this foe)
                recap = true
            end
        end
        local ev = { kind = "death", who = who or rest:match("^(.-) died") or rest, foe = foe, blow = blow }
        -- (1.4) what the line says of the death: the world's cause ("died (a long fall)"),
        -- or that the foe was another player ("fell to a blow from X (a player, ...)")
        local said = rest:match("^.- died %((.-)%)$")
        if said then
            for cause, word in pairs(ns.DEATH_ENV or {}) do if word == said then ev.cause = cause end end
        end
        if recap and rest:find("%(a player[,%)]") then ev.isPlayer = true end
        if recap then R.RECAP[ev] = true end
        return ev
    end
    if tag == "REZ" then
        local who, target = rest:match("^(.-) resurrected (.+)$")
        if who then return { kind = "rez", who = who, target = target } end
        return nil
    end
    if tag == "HELP" then
        -- 1.4: "Thal blessed Mira with Arcane Intellect", "Mira gave Thal 20 Conjured Water"
        local who, target, spell = rest:match("^(.-) blessed (.-) with (.+)$")
        if who then return { kind = "help", who = who, target = target, spell = spell } end
        local giver, taker, n, item = rest:match("^(.-) gave (.-) (%d+) (.+)$")
        if giver then return { kind = "help", who = giver, target = taker, n = tonumber(n), item = item, food = true } end
        return nil
    end
    if tag == "DANGER" then return { kind = "danger", who = rest:match("^(.-) dropped to"), pct = tonumber(rest:match("(%d+)%%")) } end
    if tag == "SAVED" then
        -- 0.8.0: "Mira pulled back from 3% HP by Thal's Flash Heal, fighting Arugal"
        local who = rest:match("^(.-) pulled back") or rest:match("^(.-) was pulled")
        local by, spell = rest:match(" by (.-)'s (.-), fighting ")
        if not by then by, spell = rest:match(" by (.-)'s (.+)$") end
        if not by then
            -- "(Vessa's Flash Heal)" or "(Flash Heal)"
            local inner = rest:match("%((.-)%)")
            if inner then by, spell = inner:match("^(.-)'s (.+)$") spell = spell or inner end
        end
        if not by then spell = spell or rest:match(" with their own (.-), fighting ") or rest:match(" with their own (.+)$") end
        return { kind = "saved", who = who, pct = tonumber(rest:match("from (%d+)%% HP")), by = by, spell = spell,
            foe = rest:match("fighting (.-)$") }
    end
    if tag == "INTERRUPT" then
        -- "Thal cut off Arugal's Shadow Bolt with Kick"
        local who, foe, spell, with = rest:match("^(.-) cut off (.-)'s (.-) with (.+)$")
        return who and { kind = "interrupt", who = who, foe = foe, spell = spell, with = with } or nil
    end
    if tag == "PARTY" then
        local who, what = rest:match("^(.-) (%a+)$")
        if what == "joined" or what == "left" then return { kind = "party", who = who, joined = what == "joined" } end
        -- (12 Dec: back after a lost connection, Recording/RunGrace.lua)
        if what == "rejoined" then return { kind = "party", who = who, joined = true, rejoin = true } end
        return nil
    end
    if tag == "FIGHT" then
        local foes = rest:match("^vs (.-) %(%d+s%)") or rest:match("^vs (.-) %-") or rest:match("^vs (.+)$")
        if not foes then return nil end
        -- 0.8.3: how long it ran, how often a foe turned to run, who fell
        -- in it and how it ended
        local e = { kind = "fight", foes = foes, moves = Moves(rest), dur = tonumber(rest:match("^vs .- %((%d+)s%)")) }
        local fled = rest:match("tried to flee (%S+)")
        e.flee = fled and (fled == "once" and 1 or fled == "twice" and 2 or tonumber(fled) or 1) or 0
        e.fell = NameList(rest:match(" %- ([^%-]-) fell") or "")
        -- 1.1.0: how a fight that cost someone began and grew
        e.joined = tonumber(rest:match(" %- (%d+) more foes? joined after "))
        if e.joined then
            local tail = rest:match(" %- %d+ more foes? joined after ([^%-]*)") or ""
            e.joinFled = tail:find("after one fled", 1, true) ~= nil
        end
        local owner, pet = rest:match(" %- first went for (.-)'s pet ([^%-]-) %- ")
        if owner and pet then e.firstPet, e.firstOwner = pet, owner end
        if rest:find("the party disengaged", 1, true) or rest:find("you disengaged", 1, true) then e.outcome = "left"
        elseif rest:find("the party won", 1, true) or rest:find("defeated", 1, true) then e.outcome = "won" end
        return e
    end
    if tag == "FIGHTS" then
        local n, foe = rest:match("^(%d+)x (.-) %(")
        -- (1.0: "3 tried to flee" counts too)
        return foe and { kind = "fight", foes = foe, n = tonumber(n), moves = Moves(rest), fell = {},
            flee = tonumber(rest:match("(%d+) tried to flee")) or 0 } or nil
    end
    if tag == "KILL" then
        local who, foe, tag2 = rest:match("^(.-) defeats (.-) %((.-)%)")
        if not who then who, foe = rest:match("^(.-) defeats (.+)$") end
        return foe and { kind = "kill", who = who, foe = foe, rank = tag2 } or nil
    end
    if tag == "QUEST" then
        -- 0.8.3: "Objective done: Allegiance to the Old Gods - 1/1 Lorgus Jett slain"
        local quest, goal = rest:match("^Objective done: (.-) %- (.+)$")
        if quest then return { kind = "objective", name = quest, text = goal } end
        local done = rest:match("^Completed: (.+)$")
        if done then return { kind = "quest", name = (done:gsub("%s*%(.-%)$", "")) } end
        local took = rest:match("^Accepted: (.+)$")
        if took then return { kind = "questTaken", name = (took:gsub("%s*%(.-%)$", "")) } end
        local old = rest:match("^.- completed (.+)$")
        if old then return { kind = "quest", name = old } end
        return nil
    end
    if tag == "QUEST TEXT" then
        -- 0.8.3: what the quest giver said: Sten Stoutarm: "Ah! Wonderful."
        local who, said = rest:match('^(.-): "(.*)"%s*$')
        -- a thing found has no giver: its text is no one's words
        if who == "Quest giver" then return nil end
        return who and { kind = "questText", who = who, text = said } or nil
    end
    if tag == "LEVEL" then
        local who, n = rest:match("^(.-) reached level (%d+)")
        return who and { kind = "level", who = who, n = n } or nil
    end
    if tag == "APART" then
        -- 1.1.0: what a friend did while away from the party, as plain
        -- facts ("Grim went to Ironforge", "... reached level 32", "... fell",
        -- "... is up again", "... came back"). NarratorMeanwhile.lua tells
        -- them; the party's own story never does.
        local who, place = rest:match("^(.-) went to (.+)$")
        if who then return { kind = "apart", what = "went", who = who, place = Trim(place) } end
        local step, n = rest:match("^(.-) reached level (%d+)")
        if step then return { kind = "apart", what = "level", who = step, n = n } end
        who = rest:match("^(.-) is up again%s*$")
        if who then return { kind = "apart", what = "up", who = who } end
        who = rest:match("^(.-) came back%s*$")
        if who then return { kind = "apart", what = "back", who = who } end
        who = rest:match("^(.-) fell%s*$")
        return who and { kind = "apart", what = "fell", who = who } or nil
    end
    if tag == "PLACE" then
        local p = rest:match("^Entered (.-) %(") or rest:match("^Travelled to (.-)%s*%(") or rest:match("^Travelled to (.+)$") or rest:match("^Entered (.+)$")
        if p then p = p:gsub(" at night$", ""):gsub(" at dawn$", ""):gsub(" at dusk$", ""):gsub(" by day$", "") end
        -- (1.3) the land it lies in, where the line names it ("Entered Lakeshire (Redridge Mountains)")
        return p and { kind = "place", place = p, night = rest:match(" at night") ~= nil, land = rest:match("%(([^%)]+)%)%s*$") } or nil
    end
    if tag == "LOOT" then
        -- "Vessa left [Band of the Fallen] behind on the body of Wolfguard Worg"
        local who, item, foe = rest:match("^(.-) left (%[.-%]) behind on (.+)$")
        if who then return { kind = "left", who = who, item = item, foe = foe:gsub("^the body of ", "") } end
        local e = LootDetails({ kind = "loot" }, rest)
        if e and rest:find("quest item", 1, true) then e.questItem = true end
        return e
    end
    if tag == "MILESTONE" then return { kind = "milestone", text = rest } end
    if tag == "HIGHLIGHT" then
        -- 0.8.3: "yours, from 21:13:35: words" or "auto, boss, from 21:13:35"
        -- (the moment runs from then to this line); before 0.8.3 the line
        -- was the player's own, with no start
        local own, from, tail = rest:match("^(yours), from (%d+:%d+:%d+)(.*)$")
        local why
        if not own then why, from, tail = rest:match("^auto, (%a+), from (%d+:%d+:%d+)(.*)$") end
        if from then
            -- 0.8.3: " (party: Bramble barely standing)" before the note
            local partyText, after = tail:match("^%s*%(party: (.-)%)(.*)$")
            local party, well
            if partyText and ns.ReadMarkParty then party, well = ns.ReadMarkParty(partyText) tail = after end
            return { kind = "highlight", own = own and true or nil, why = why, from = from, note = tail:match("^:%s*(.-)%s*$"),
                party = party, allWell = well or nil, text = (own and "yours " or "auto ") .. from }
        end
        return { kind = "highlight", own = true, text = rest }
    end
    if tag == "NOTE" then return { kind = "note", text = rest } end
    local shot = tag:match("^SHOT (%S+)$")
    if shot then return { kind = "shot", id = shot } end
    -- 0.8.3: "[Party | In Combat]", "[Say | vs Deviate Lurker]"
    local during = tag:match("|%s*(.-)%s*$")
    if base == "NPC" then
        local who, msg = rest:match("^(.-): (.+)$")
        return who and { kind = "npc", who = who, text = msg, combat = during ~= nil } or nil
    end
    if base == "NPC Emote" then return { kind = "npcEmote", text = rest } end
    -- 1.4: whispers are never saved; a whisper line from an old copy is
    -- dropped here, before anything else can read it
    if base == "Whisper" or base:match("^Whisper %-> ") then return nil end
    if CHAT[base] then
        local who, msg = rest:match("^(.-): (.+)$")
        return who and { kind = "chat", who = who, text = msg, channel = base, combat = during ~= nil,
            vs = during and during:match("^vs (.+)$") } or nil
    end
    if base == "Emote" then
        -- "Brenna Thistlemoor: Brenna Thistlemoor moos at Ghamoo-ra." (your
        -- own reads "You thank Honan.")
        local who, msg = rest:match("^(.-): (.+)$")
        if not who then return nil end
        local said = msg
        if msg:sub(1, #who) == who then said = msg:sub(#who + 1)
        elseif msg:match("^You ") then said = msg:sub(4) end
        return { kind = "emote", who = who, text = Trim(said), own = msg:match("^You ") ~= nil, combat = during ~= nil }
    end
    if tag == "CC" then
        local who, what = rest:match("^(.-) is hit by (.+)$")
        if who then return { kind = "cc", who = who, what = what } end
        who = rest:match("^(.-) is mind controlled")
        if who then return { kind = "cc", who = who, what = "mind control", mind = true } end
        return nil
    end
    if tag == "PET DEATH" then
        local who, pet, family = rest:match("^(.-)'s pet (.-) %((.-)%) died")
        if not who then who, pet = rest:match("^(.-)'s pet (.-) died") end
        return who and { kind = "petdeath", who = who, pet = pet, family = family } or nil
    end
    if tag == "PET" then
        local who, pet = rest:match("^(.-)'s pet (.-) %(.-%) is back on its feet")
        return who and { kind = "petback", who = who, pet = pet } or nil
    end
    return nil
end
R.Parse = Parse

-- (1.1.0, raids) A night of ten, twenty or forty people holds far more
-- talk than the reader can understand in the time a book may take. At
-- most R.UTT_CAP spoken lines go on to be understood, those that
-- matter most: near a kill, a wipe or a fall, said by the inner circle
-- (the people of the party table) or called by a raid leader or a raid
-- warning. The rest are dropped from the reading only; the Full Log is
-- untouched. Time order and each line's neighbours are kept.
R.UTT_CAP = 150
R.UTT_NEAR = 60             -- seconds around a kill, a wipe or a fall
local LEADER = { ["Raid Warning"] = true, ["Raid Leader"] = true }
function R.CapUtterances(utts, events, cap)
    cap = tonumber(cap) or R.UTT_CAP
    if #utts <= cap then return utts end
    local marks = {}
    for _, e in ipairs(events or {}) do
        if e.kind == "bosskill" or e.kind == "wipe" or e.kind == "death" or e.kind == "reset" then marks[#marks + 1] = e.t or 0 end
    end
    local scored, m = {}, 1
    for i, u in ipairs(utts) do
        local score = (u.party and 3 or 0) + (LEADER[u.channel or ""] and 3 or 0) + (u.kind == "emote" and 1 or 0)
        local t = u.t or 0
        while m < #marks and marks[m] < t - R.UTT_NEAR do m = m + 1 end
        if marks[m] and marks[m] >= t - R.UTT_NEAR and marks[m] <= t + R.UTT_NEAR then score = score + 4 end
        scored[i] = { i = i, score = score }
    end
    table.sort(scored, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.i < b.i end)
    local keep = {}
    for k = 1, cap do keep[scored[k].i] = true end
    local out = {}
    for i, u in ipairs(utts) do if keep[i] then out[#out + 1] = u end end
    for n, u in ipairs(out) do u.n = n end
    return out
end

-- The run's events in order; the same event twice in a row is told once,
-- and a line the log holds twice (a run picked up after a reload) is read
-- once. 0.8.3: e.t is the seconds since the run's first line, across
-- midnight too.
function R.Events(adv)
    local events, lastKey, seen = {}, nil, {}
    local first, last, days = nil, nil, 0
    -- (1.1.0: an older run's "joined" and "left" of one person in one
    -- second, once by the first name and once by the full one, is no
    -- coming or going: Features/People/PartyChanges.lua names the pairs)
    local okF, flips = pcall(function() return ns.PartyNameFlips and ns.PartyNameFlips(adv.fullTimeline) end)
    flips = okF and type(flips) == "table" and flips or {}
    for li, line in ipairs(type(adv.fullTimeline) == "table" and adv.fullTimeline or {}) do
        local plain = ns.StripColors(tostring(line or ""))
        local h, m, sec = plain:match("^%[(%d+):(%d+):(%d+)%]")
        local clock = h and (tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(sec)) or nil
        local ok, e = pcall(Parse, line)
        if flips[li] then e = nil end
        if ok and e and not (clock and seen[plain]) then
            seen[plain] = true
            e.clock = h and (h .. ":" .. m .. ":" .. sec) or nil
            if clock then
                -- the clock running backwards by hours is the next day; by
                -- less, a line written late (it keeps its place)
                if last and clock + days < last - 3600 then days = days + 86400 end
                local at = math.max(clock + days, last or 0)
                first = first or at
                last = at
                e.t = at - first
                -- a marked moment reaches back to where it starts
                if e.kind == "highlight" then
                    local fh, fm, fs = tostring(e.from or ""):match("^(%d+):(%d+):(%d+)$")
                    local back = fh and ((clock - (tonumber(fh) * 3600 + tonumber(fm) * 60 + tonumber(fs))) % 86400) or ns.MARK_SPAN or 30
                    if back > 600 then back = ns.MARK_SPAN or 30 end
                    e.fromT = math.max(0, e.t - back)
                end
            else
                e.t = last and (last - first) or 0
            end
            local key = e.kind .. "|" .. tostring(e.text or e.foe or e.foes or e.name or e.place or e.item or e.who or e.id or "")
                .. (e.kind == "level" and ("|" .. tostring(e.n)) or "")
                -- (phase 6: a fall is its own event: two of the party down to the
                -- same foe, or the same one down to it again later, are two falls)
                .. (e.kind == "death" and ("|" .. tostring(e.who) .. "|" .. tostring(e.t)) or "")
                -- (and a healer's raises in a row are each one: who was raised tells them apart)
                .. (e.kind == "rez" and ("|" .. tostring(e.target)) or "")
                .. (e.kind == "help" and ("|" .. tostring(e.who) .. "|" .. tostring(e.target) .. "|" .. tostring(e.spell)) or "")
                -- (12 Dec: one who left and came back are two lines)
                .. (e.kind == "party" and ("|" .. tostring(e.joined)) or "")
                .. (e.kind == "apart" and ("|" .. e.what .. "|" .. tostring(e.who) .. "|" .. tostring(e.n or "")) or "")
            -- two fights with the same foes are two fights when the log
            -- says how long each ran
            if key ~= lastKey or (e.kind == "fight" and e.dur) or e.kind == "chat" or e.kind == "cc" then table.insert(events, e) end
            lastKey = key
        end
    end
    -- 0.8.3: "The Boar Hunter for Talin Keeneye" is the quest and the one
    -- it was done for ("... from ..." the one who gave it). A name is cut
    -- only where the log knows the quest or the person.
    local person, known = {}, {}
    for _, e in ipairs(events) do
        if e.kind == "questText" then person[e.who] = true
        elseif e.kind == "objective" then known[e.name] = true end
    end
    for _, e in ipairs(events) do
        if e.kind == "quest" or e.kind == "questTaken" then
            local name, who = e.name:match(e.kind == "quest" and "^(.+) for (.-)$" or "^(.+) from (.-)$")
            if name and (person[who] or known[name] or (who:find("^%u") and select(2, who:gsub("%S+", "")) <= 4 and not known[e.name])) then
                e.name = name
                if e.kind == "quest" then e.to = who else e.giver = who end
            end
        end
    end
    -- (397) a person who has left the party is no longer of the run's
    -- company: what they type after their leave line (until a join line
    -- brings them back) is not the party's talk and is not read. A line
    -- before their leave, or of one the log never had in the party, stays
    do
        local gone, kept, dropped = {}, {}, 0
        local function Key(w) return tostring(w or ""):match("^(%S+)") or "" end
        for _, e in ipairs(events) do
            if e.kind == "party" and e.who then
                gone[e.who] = not e.joined or nil
                if not e.who:find(" ", 1, true) then gone[Key(e.who)] = not e.joined or nil end
            elseif e.kind == "chat" and e.who and (gone[e.who] or (not e.who:find(" ", 1, true) and gone[Key(e.who)])) then
                dropped = dropped + 1
                e = nil
            end
            if e then kept[#kept + 1] = e end
        end
        if dropped > 0 then
            events = kept
            if ns.Debug then ns.Debug("info", "chat after a leave line not read: " .. dropped) end
        end
    end
    for i, e in ipairs(events) do e.i = i end
    -- (1.3) the land of a place is read for the open road only (its errands summed up)
    -- (a run that met a lord is read as a delve: NarratorMoments.lua)
    local road = type(adv) == "table" and adv.kind == "world"
    for _, e in ipairs(events) do if e.kind == "engage" or e.kind == "bosskill" then road = false end end
    if not road then
        for _, e in ipairs(events) do if e.kind == "place" then e.land = nil end end
    end
    -- (12 Dec) a foe with a name of its own (a rare, or an elite of the
    -- open road killed once) is never made many: "Chok'sul", not "Chok'suls"
    local W = ns.NarratorWords and ns.NarratorWords()
    if W then
        local count, rank = {}, {}
        for _, e in ipairs(events) do
            if e.kind == "kill" and e.foe then
                count[e.foe] = (count[e.foe] or 0) + 1
                rank[e.foe] = e.rank or rank[e.foe]
            end
        end
        -- (an elite the fights show as several, "4 Tide Priestess", or in
        -- more than one fight, is of a kind, not a name)
        local many = {}
        for _, e in ipairs(events) do
            if e.kind == "fight" and e.foes then
                local text = type(e.foes) == "table" and table.concat(e.foes, ", ") or tostring(e.foes)
                for foe in pairs(count) do
                    local at = text:find(foe, 1, true)
                    if at then
                        many[foe] = (many[foe] or 0) + 1
                        if (e.n or 1) > 1 or text:sub(1, at - 1):find("%d+%s*$") then many[foe] = 99 end
                    end
                end
            end
        end
        local named = {}
        for foe, n in pairs(count) do
            local r = tostring(rank[foe] or "")
            if r:find("rare") or (r == "elite" and n == 1 and (many[foe] or 0) <= 1) then named[foe] = true end
        end
        W.named = named
    end
    return events
end

-- =========================================================
-- Boss blocks: each boss from its first pull to its kill (or last try)
-- =========================================================
-- (12 Dec) A fire shared on the open road during this run: the bond
-- receipt Features/People/BondReceipts.lua keeps for it (kind "fire",
-- written once a friend had sat with you about two minutes), read as run
-- seconds. { t, to, people } or nil. The fire's end is the next fight, or
-- R.FIRE_SPAN later at most. Nothing of the chat decides it.
R.FIRE_SHARE = 180      -- seconds the receipt comes after the sitting down (and a little before)
R.FIRE_SPAN = 900
function R.Fire(adv, events)
    if type(adv) ~= "table" or adv.isRaid or adv.kind ~= "world" then return nil end
    local start, stop = tonumber(adv.startTime), tonumber(adv.endTime)
    local list = type(RetoldDB) == "table" and type(RetoldDB.bondReceipts) == "table" and RetoldDB.bondReceipts or nil
    if not (start and list) then return nil end
    stop = stop or (start + (tonumber(adv.duration) or 0))
    for _, r in ipairs(list) do
        local at = type(r) == "table" and r.kind == "fire" and tonumber(r.at)
        if at and at >= start and at <= stop then
            local t = math.max(0, at - start - R.FIRE_SHARE)
            local to = t + R.FIRE_SPAN
            for _, e in ipairs(events or {}) do
                if (e.kind == "fight" or e.kind == "engage" or e.kind == "kill") and (tonumber(e.t) or 0) > at - start then
                    to = math.min(to, (tonumber(e.t) or to) - (tonumber(e.dur) or 0))
                    break
                end
            end
            local people = {}
            for _, n in ipairs(type(r.people) == "table" and r.people or {}) do people[#people + 1] = n end
            return { t = t, to = math.max(t + 60, to), people = people }
        end
    end
    return nil
end

-- (pass 2c) ONE definition of how long a lord's fight lasted, for the book,
-- Page 1 and Page 2 alike: the kill line's own length, else the clock from
-- the engage to the kill (an older log has no length on the kill line)
function R.KillDur(e, engageT)
    if not e then return nil end
    if tonumber(e.dur) then return tonumber(e.dur) end
    if tonumber(engageT) and tonumber(e.t) then return tonumber(e.t) - tonumber(engageT) end
    return nil
end

function R.Bosses(events)
    local list, by = {}, {}
    local engageT = {}
    for i, e in ipairs(events) do
        if (e.kind == "engage" or e.kind == "bosskill" or e.kind == "reset" or (e.kind == "wipe" and e.foe)) and e.foe and e.foe ~= "" then
            local b = by[e.foe]
            if not b then
                b = { foe = e.foe, first = i, last = i, pulls = 0, failed = 0 }
                by[e.foe] = b
                table.insert(list, b)
            end
            b.last = i
            if e.kind == "engage" then b.pulls = b.pulls + 1 engageT[e.foe] = e.t
            elseif e.kind == "reset" then b.failed = b.failed + 1; b.pct = e.pct
            elseif e.kind == "wipe" then b.wiped = (b.wiped or 0) + 1; b.pct = b.pct or e.pct
            elseif e.kind == "bosskill" then
                b.killed, b.dur = true, e.dur
                -- (pass 2c) the span by the one definition (b.dur stays the kill line's own)
                b.span = R.KillDur(e, engageT[e.foe])
                if e.attempt and e.attempt > 1 then b.failed = math.max(b.failed, e.attempt - 1) end
            end
        end
    end
    for _, b in ipairs(list) do b.failed = math.max(b.failed, b.wiped or 0) end
    return list, by
end

-- (pass 2c) the hardest lord for Page 2's row and highlight, by the same
-- spans the book and Page 1 use: the most failed tries, then the longest.
-- "The longest" holds only when every lord that fell has a span; with no
-- failed try and no span to compare there is no hardest lord at all (nil).
-- Returns the lord and whether he is the longest by time.
function R.HardestLord(bosses)
    local best, allTimed, any = nil, true, false
    for _, b in ipairs(bosses or {}) do
        if b.killed then
            any = true
            if not ((tonumber(b.span) or 0) > 0) then allTimed = false end
        end
    end
    for _, b in ipairs(bosses or {}) do
        if not best or b.failed > best.failed or (b.failed == best.failed and (b.span or 0) > (best.span or 0)) then best = b end
    end
    if not best then return nil end
    if (best.failed or 0) > 0 then return best, false end
    if any and allTimed and best.killed then return best, true end
    return nil
end

-- The hardest fight: the most failed pulls, then the longest
function R.Hardest(bosses)
    local best
    for _, b in ipairs(bosses) do
        if not best or b.failed > best.failed or (b.failed == best.failed and (b.dur or 0) > (best.dur or 0)) then best = b end
    end
    return best
end

local function Clock(sec)
    sec = math.floor(tonumber(sec) or 0)
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end
R.Clock = Clock

local RARITY = { [2] = "uncommon", [3] = "rare", [4] = "epic", [5] = "legendary" }

-- The item of the run: the best rarity (green or better), the first one
-- found when two tie
-- (9 Dec, Page 1 balance: one definition. The best prize is the find
-- Page 2 puts first, Tale.Spoils, when it is green or better; the book's
-- "Item of the run" and its one sentence of the prize name the same.)
function R.BestItem(adv)
    local Tl = ns.tale
    if Tl and Tl.Spoils and type(adv) == "table" then
        local ok, top = pcall(Tl.Spoils, adv, 1)
        local it = ok and type(top) == "table" and top[1] or nil
        if not it or (tonumber(it.q) or 0) < 2 then return nil end
        local raw = type(adv.keyLoot) == "table" and adv.keyLoot[it.at] or nil
        return { name = it.name, q = it.q, who = type(raw) == "table" and raw.looter or it.who, rarity = RARITY[math.min(it.q, 5)] }
    end
    local best
    for _, it in ipairs(type(adv.keyLoot) == "table" and adv.keyLoot or {}) do
        local q = tonumber(type(it) == "table" and it.q) or 0
        if q >= 2 and (not best or q > best.q) then
            local name = ns.StripColors(tostring(it.plain or it.colored or "")):gsub("^%[", ""):gsub("%]$", ""):gsub("%s*[xX]%d+$", "")
            if name ~= "" then best = { name = name, q = q, who = it.looter, rarity = RARITY[q] } end
        end
    end
    return best
end

-- The highlight card: up to three { label, text } lines from the run's
-- own numbers (adv.closest, the boss lines, adv.keyLoot). name(full) gives
-- the name as the book writes it.
function R.Highlights(adv, events, name)
    name = name or function(n) return n end
    local out = {}
    local c = type(adv.closest) == "table" and adv.closest
    if not (c and c.who) then
        for _, e in ipairs(events) do
            if (e.kind == "saved" or e.kind == "danger") and e.who and e.pct and (not c or e.pct < c.pct) then
                c = { who = e.who, pct = e.pct, foe = e.foe }
            end
        end
    end
    if c and c.who and tonumber(c.pct) then
        table.insert(out, { "Closest call", name(c.who) .. ", " .. c.pct .. "% HP" .. (c.foe and (" vs " .. c.foe) or "") })
    end
    local bosses = R.Bosses(events)
    local hard = R.Hardest(bosses)
    if hard and (hard.killed or hard.failed > 0) then
        local bits = {}
        if hard.failed > 0 then table.insert(bits, hard.failed .. (hard.failed == 1 and " wipe" or " wipes")) end
        if hard.killed and hard.dur and hard.dur > 0 then table.insert(bits, Clock(hard.dur)) end
        if not hard.killed then table.insert(bits, "still standing" .. (hard.pct and (" at " .. hard.pct .. "%") or "")) end
        table.insert(out, { "Hardest fight", hard.foe .. (#bits > 0 and (" (" .. table.concat(bits, ", ") .. ")") or "") })
    end
    local it = R.BestItem(adv)
    if it then
        table.insert(out, { "Item of the run", it.name .. " (" .. it.rarity .. ")" .. ((it.who or "") ~= "" and (", " .. name(it.who)) or "") })
    end
    return out
end
