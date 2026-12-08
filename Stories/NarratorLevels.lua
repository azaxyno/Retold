-- Retold - NarratorLevels.lua (1.0)
-- The built-in writer and growing stronger. A level up, yours or a
-- friend's, is a small moment in the book, never a number: the words
-- "level" and the number never reach the prose. Each beat is wrapped in
-- a level mark, [level: Exact Name 20 = the words], so the book shows
-- the words in ember ink with a small star and keeps the number for the
-- card under the mouse (the AI templates write the same marks).
--
-- Every line is a row (data only): a class, a tone (solemn, steady,
-- warm, proud, fierce, wry, cheerful, funny), what it needs to be true
-- (fire, frost, a shield, a pet, the bear's shape...), a people it
-- belongs to (night elf, Forsaken, Skyborne) or must stay away from.
-- How a line is chosen:
--  1. Who they are: the families NarratorPeople reads from your card for
--     a friend (wild, joker, caring...), and for you your own RP profile
--     (with Total RP 3's personality sliders) and your card for yourself.
--  2. The tones allowed: nothing known means solemn, steady, warm, proud
--     and fierce only; a joker adds wry, cheerful and funny; shy keeps to
--     steady and warm; grumpy never gets cheerful or funny...
--  3. Serious beats funny: a grieving, sworn or devout profile, or a
--     moment a few minutes after a wipe or a friend's fall, gets no wry,
--     cheerful or funny line. A friend gets a funny line only when YOUR
--     card for them says joker, cheerful or wild.
--  4. Never what is not true for them: fire only for someone who cast
--     more fire than frost, a shield only if one was used, the pet by its
--     name, the bear or the cat only if they took that shape; no heart or
--     breath for the undead, no eyes when the profile says blind.
--  5. Variety: never the same line twice in a book, one funny line a
--     book at most, two full beats close together and then shorter ones,
--     every tenth step solemn or proud and its own paragraph, and a seed
--     per book so writing it again tells it a little differently.
-- The scenarios: after an errand, mid-fight, the blow that ended a boss,
-- after a fall, a new place, two at once, one catching up, the party's
-- cheer (told, never quoted), new lessons at the trainer, and the steps
-- taken while nothing was recording (the book's opening).
-- Room to grow: a new line, people or scenario is one more row. Local
-- only: it reads the saved run and adds no data.
local _, ns = ...
local Lv = {}
ns.narratorLevels = Lv

-- =========================================================
-- The lines (enUS). {first} the first name, {sub} {obj} {pos} {refl} the
-- pronouns ({Sub}, {Pos} capitalised), {pet} the pet's name.
-- needs: fire frost arcane holy shadow shield bear cat pet healer
-- lightning party (not alone). race: only for that people. notRace: kept
-- away from them.
-- =========================================================
Lv.lines = {
    MAGE = {
        { "steady", "The fire in {first}'s hands burned a little hotter after that.", needs = "fire" },
        { "steady", "The cold came quicker to {first}'s call now.", needs = "frost" },
        { "steady", "The arcane ran warmer in {first}'s fingers than it had that morning.", needs = "arcane" },
        { "solemn", "Another page of {first}'s long study fell into place, understood at last." },
        { "proud", "Somewhere a tutor in a tall hat would have been proud of {first}, and {sub} knew it." },
        { "warm", "{first} let the new strength rest in {pos} palms a moment before {sub} went on." },
        { "wry", "{first} had read about this feeling. The books had warned it could be habit-forming." },
        { "cheerful", "{first} could not stop smiling at {pos} own sparks." },
        { "funny", "{first}'s next fireball came out bigger than planned, and the nearest eyebrows paid for it.", needs = "fire" },
        { "funny", "{first} felt cleverer at once, and made sure the party heard about it.", needs = "party" },
    },
    PRIEST = {
        { "solemn", "The Light came closer to {first} than it had that morning.", needs = "holy", notRace = "undead" },
        { "solemn", "The whispers at the edge of {first}'s mind grew clearer, and {sub} listened.", needs = "shadow" },
        { "solemn", "Elune's light seemed to rest on {first} a moment longer than before.", race = "nightelf" },
        { "warm", "{first}'s hands were steadier over the wounded after that." },
        { "solemn", "{first} bowed {pos} head. Strength was a gift, and {sub} meant to spend it well." },
        { "steady", "{first} felt the balance of light and shadow shift a little further in {pos} hands.", race = "undead" },
        { "warm", "The others would be harder to lose now, and {first} was glad of it.", needs = "party" },
        { "wry", "{first} had prayed for patience. {Sub} got strength instead, which would have to do." },
        { "cheerful", "{first} hummed a hymn on the road after that, a little louder than usual." },
        { "funny", "{first} felt blessed, and decided the whole party would feel blessed too, like it or not.", needs = "party" },
    },
    PALADIN = {
        { "solemn", "The Light settled heavier on {first}'s shoulders, and {sub} stood straighter under it.", notRace = "undead" },
        { "solemn", "{first}'s conviction had held all day, and the Light answered it.", notRace = "undead" },
        { "steady", "{first}'s weapon swung truer after that." },
        { "steady", "{first}'s shield sat surer on {pos} arm.", needs = "shield" },
        { "warm", "{first} felt strong enough now to carry anyone who fell, and hoped {sub} would not have to." },
        { "warm", "{first} reached for the Light and found more of it there, and was quietly glad of the friends who had brought {obj} this far.", notRace = "undead", needs = "party" },
        { "proud", "{first} raised {pos} weapon a little higher than it needed. Nobody minded." },
        { "wry", "{first} felt stronger. The armour, sadly, weighed exactly the same." },
        { "cheerful", "{first}'s armour felt lighter, though nothing about it had changed." },
        { "funny", "{first} felt righteous enough to give the next bandit a long talk before the fight." },
    },
    WARRIOR = {
        { "steady", "{first}'s arm swung heavier after that." },
        { "steady", "{first}'s shield sat surer, and the next blow barely moved {obj}.", needs = "shield" },
        { "solemn", "{first} tested {pos} grip, said nothing, and went on. Training had taught {obj} that much." },
        { "fierce", "The anger in {first} ran hotter after that, and better aimed." },
        { "fierce", "Something hard and certain rose in {first}, the strength that only comes from not giving up." },
        { "warm", "{first} looked back at the others. Stronger meant {sub} could stand in front of them a little longer.", needs = "party" },
        { "wry", "{first} felt stronger. The bruises disagreed." },
        { "cheerful", "{first} laughed out loud and went looking for something bigger to hit." },
        { "funny", "{first} flexed. Nobody had asked." },
        { "funny", "{first} was fairly sure {sub} could now punch a boar into next week, and meant to find out." },
    },
    HUNTER = {
        { "steady", "{first}'s aim steadied, and the next arrow flew truer." },
        { "warm", "{pet} seemed to know before anyone else did, and pressed close to {first}'s side.", needs = "pet" },
        { "solemn", "{first} listened to the wild for a moment. It had more to say to {obj} now." },
        { "steady", "{first}'s eyes caught tracks {sub} would have missed the day before." },
        { "proud", "{first} and {pet} moved as one after that, a step closer than before.", needs = "pet" },
        { "warm", "{first} scratched {pet} behind the ears. They had earned this together.", needs = "pet" },
        { "fierce", "The hunt felt different now. {first} was no longer only following it." },
        { "wry", "{pet} grew stronger too, and was impossible about it all evening.", needs = "pet" },
        { "wry", "{first} would need more arrows now. That was the only drawback." },
        { "funny", "{pet} celebrated by eating something {first} had not been planning to share.", needs = "pet" },
    },
    ROGUE = {
        { "steady", "{first}'s steps grew quieter still." },
        { "steady", "{first}'s blades came out faster, and went away faster too." },
        { "solemn", "{first} noted the change and told no one. That was the way of it." },
        { "proud", "{first} smiled in the shadows, where nobody could see." },
        { "fierce", "Every lock and every shadow looked a little easier to {first} after that." },
        { "warm", "{first} kept closer to the others after that, quick enough now to be wherever {sub} was needed.", needs = "party" },
        { "wry", "{first} felt sharper. {Pos} purse, sadly, felt no heavier." },
        { "cheerful", "{first} spun a dagger round {pos} fingers, just because {sub} could." },
        { "funny", "{first} grew sharper, and somewhere a locked chest grew nervous." },
        { "funny", "{first} vanished for a moment to enjoy it in private. Nobody noticed until {sub} was back." },
    },
    DRUID = {
        { "solemn", "The balance of things felt a little clearer to {first} now." },
        { "steady", "The next time {first} took the bear's shape, it was a heavier bear.", needs = "bear" },
        { "steady", "The cat in {first} moved quicker now, and hungrier.", needs = "cat" },
        { "warm", "Green things seemed to lean toward {first} as {sub} passed.", needs = "healer" },
        { "solemn", "{first} felt the old roots under {pos} feet, and the patience in them." },
        { "proud", "The moon seemed to watch over {first} a little closer, and {sub} took it as a blessing.", race = "nightelf" },
        { "warm", "{first} breathed in the wind and felt the season turn, just a little, in {pos} favour." },
        { "wry", "{first} felt very close to nature. Nature, as usual, had mud in it." },
        { "cheerful", "{first} laughed, and somewhere nearby a small flower opened." },
        { "funny", "{first} celebrated as a bear, which was louder than anyone expected.", needs = "bear" },
    },
    SHAMAN = {
        { "solemn", "The spirits spoke louder to {first} now.", notRace = "dwarf" },
        { "steady", "The storm in {first}'s hands cracked brighter than before.", needs = "lightning" },
        { "steady", "The earth held firmer under {first}'s feet." },
        { "solemn", "{first} felt the ancestors close, and did not feel alone.", notRace = "dwarf" },
        { "warm", "{first} thanked the elements aloud, the way {sub} had been taught.", notRace = "dwarf" },
        { "warm", "The wind spirits that once gave {first}'s people their gift seemed to lean closer.", race = "skyborne" },
        { "steady", "{first} asked, as {sub} always asked, and the spirits answered a little sooner.", notRace = "dwarf" },
        { "wry", "The elements showed their approval of {first} the way they always did, mostly with weather." },
        { "cheerful", "{first} set down {pos} totems with a little extra flourish that day." },
        { "funny", "A small rain cloud followed {first} for a while to celebrate. It meant well." },
    },
    WARLOCK = {
        { "solemn", "The shadows bent a little more willingly to {first}." },
        { "steady", "{first}'s curses bit deeper after that." },
        { "solemn", "{first} felt the price and the power arrive together, and accepted both." },
        { "proud", "{first} smiled a thin smile. The dark had been paying attention." },
        { "warm", "For all the dark it cost, {first} spent the new strength keeping {pos} friends alive.", needs = "party" },
        { "wry", "{pet} grew stronger too, and resented every bit of it.", needs = "pet" },
        { "wry", "{pet} muttered something about {first} getting above {refl}.", needs = "pet" },
        { "wry", "{first} felt a surge of forbidden power, and very little guilt about it." },
        { "solemn", "{first} kept the new strength to {refl}. Some knowledge is better left unspoken." },
        { "funny", "{first}'s shadow looked a little taller than {first} did, and quite pleased with itself." },
    },
    -- anyone whose class the log does not know
    ANY = {
        { "solemn", "{first} felt the change settle in, quiet and certain." },
        { "steady", "{first} stood a little taller after that." },
        { "warm", "{first} felt stronger, and glad of the company.", needs = "party" },
        { "proud", "{first} had earned that one, and knew it." },
        { "fierce", "{first} went on with something harder in {pos} step." },
    },
}

-- What a moment says about WHEN (it leads, a class line follows)
Lv.moments = {
    -- (1.0, the author: "thanks were not the only reward" read like a riddle;
    -- say what happened, warmly)
    questFrom = "{first} finished the errand for {npc}, and came away from it stronger.",
    quest = "{first} finished the errand, and came away from it stronger.",
    fight = "Somewhere in the thick of it, ",
    boss = "The same blow that ended {boss} made {first} stronger.",
    fall = "{first} had fallen that day, and rose from it stronger.",
    place = "Reaching {place}, {first} felt stronger for the road behind.",
    two = "{a} and {b} grew stronger in the same moment.",
    catchup = "{a} caught up with {b} at last.",
    cheer = "{list} cheered {obj} on.",
}

-- Every tenth step: its own paragraph, never a joke
Lv.milestones = {
    { "solemn", "{first} stopped for a moment and looked back along the road that had brought {obj} here." },
    { "proud", "{first} had come a long way from the first road out, and it showed." },
    { "warm", "{first} looked at the faces around {obj} and knew {sub} had not come this far alone.", needs = "party" },
    { "fierce", "Something in {first} settled and hardened, ready for whatever lay further on." },
}
Lv.last = "{first} had come as far as the road goes."
Lv.milestoneTones = { solemn = true, proud = true, warm = true, fierce = true }

-- Later beats close together: short
Lv.short = {
    "{first} had grown again.",
    "{first} grew stronger once more, the {nth} time that day.",
    "And {first} grew again, quieter about it this time.",
}

-- New spells come from the trainer, never with the step (Classic and
-- Forever): the promise, and its pay-off when the log shows the visit
Lv.trainer = {
    { "steady", "There would be new lessons waiting back in town." },
    { "wry", "{first}'s trainer would want a word, and some coin." },
}
Lv.trainerPaid = "In {place}, {first} learned what {sub} had earned on the road."

-- While nothing was recording (the book's opening)
Lv.offRecord = {
    mine = "Since {pos} last book, {first} had come a long way.",
    apart = "{first} had grown in the time apart from {o}.",
}

-- The tones a person's families allow (section 1 of the lines file)
Lv.BASE = { "solemn", "steady", "warm", "proud", "fierce" }
Lv.families = {
    joker = { add = { "wry", "cheerful", "funny" } },
    cheerful = { add = { "cheerful", "funny" } },
    wild = { add = { "funny", "fierce" } },
    scatter = { add = { "funny", "cheerful" } },
    lost = { add = { "funny", "cheerful" } },
    clever = { add = { "wry" } },
    greedy = { add = { "wry" } },
    grumpy = { add = { "wry" }, never = { "cheerful", "funny" } },
    shy = { only = { "steady", "warm" } },
    caring = { first = { "warm" } },
    brave = { first = { "fierce", "proud" } },
}
-- the families on YOUR card for a friend that let a funny line in
Lv.funnyFamilies = { joker = true, cheerful = true, wild = true }
Lv.light = { wry = true, cheerful = true, funny = true }

-- Words that make someone serious (no wry, cheerful or funny line)
Lv.serious = { "grief", "grieving", "mourning", "mourn", "widow", "widowed", "vengeance", "revenge", "haunted", "oath",
    "vow", "sworn", "solemn", "serious", "stern", "devout", "zealot", "inquisitor", "exile", "exiled", "cursed", "sorrow",
    "bereaved", "tragic" }
-- Body words left out when they do not fit (race or profile)
Lv.body = {
    undead = { "heart", "breath", "breathed", "breathing" },
    blind = { "eyes" },
}
Lv.blindWords = { "blind", "blinded", "sightless", "eyeless" }
Lv.undeadWords = { "undead", "forsaken", "lich", "risen", "deathless" }

-- What the log shows someone using (their moves this run, by name)
Lv.needWords = {
    fire = { "fire", "flame", "scorch", "pyroblast", "immolate", "searing", "flamestrike", "incinerate", "conflagrate", "hellfire" },
    frost = { "frost", "ice", "blizzard", "cone of cold", "chill" },
    arcane = { "arcane", "polymorph", "evocation" },
    holy = { "holy", "smite", "heal", "renew", "light", "prayer", "divine" },
    shadow = { "shadow", "mind", "pain", "vampiric", "psychic" },
    shield = { "shield block", "shield bash", "shield wall", "shield slam", "holy shield", "revenge" },
    bear = { "bear form", "dire bear", "maul", "swipe", "demoralizing roar", "frenzied regeneration" },
    cat = { "cat form", "claw", "rake", "shred", "ferocious bite", "rip", "prowl" },
    lightning = { "lightning" },
    heal = { "heal", "healing", "renew", "rejuvenation", "regrowth", "mend", "prayer of" },
}
-- one of these at most: the element they used most
Lv.rivals = { { "fire", "frost", "arcane" }, { "holy", "shadow" } }

Lv.races = {
    nightelf = { "night elf", "nightelf", "kaldorei" },
    undead = { "undead", "forsaken", "scourge" },
    skyborne = { "skyborne" },
    dwarf = { "dwarf" },
}

Lv.cheerWords = { "gz", "grats", "gratz", "grtz", "congrats", "congratz", "congratulations", "ding", "gratss", "gzz", "nice ding" }

-- =========================================================
-- The picker
-- =========================================================
local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Low(s) return " " .. tostring(s or ""):lower():gsub("[^%w%s']", " ") .. " " end
local function HasWord(text, w) return text:find(" " .. w .. " ", 1, true) ~= nil end
local function Hash(s)
    local h = 5381
    s = tostring(s or "")
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
    return h
end
local function Set(list) local t = {} for _, k in ipairs(list or {}) do t[k] = true end return t end

local function RaceKeys(raceName, text)
    local keys = {}
    local r = Low(raceName)
    for key, words in pairs(Lv.races) do
        for _, w in ipairs(words) do if r:find(w, 1, true) then keys[key] = true end end
    end
    for _, w in ipairs(Lv.undeadWords) do if HasWord(text, w) then keys.undead = true end end
    for _, w in ipairs(Lv.blindWords) do if HasWord(text, w) then keys.blind = true end end
    return keys
end

-- What a person's moves this run say they can do
local function Needs(read, full, p)
    local adv = read.adv
    local kit = type(adv.kit) == "table" and (adv.kit[full] or (full == read.people.you and adv.kit[adv.char or ""])) or nil
    local count = {}
    for spell, n in pairs(type(kit) == "table" and kit or {}) do
        local s = Low(spell)
        for need, words in pairs(Lv.needWords) do
            for _, w in ipairs(words) do
                if s:find(w, 1, true) then count[need] = (count[need] or 0) + (tonumber(n) or 1) break end
            end
        end
    end
    local have = {}
    for need, n in pairs(count) do if n > 0 then have[need] = true end end
    for _, group in ipairs(Lv.rivals) do
        local best, most = nil, 0
        for _, k in ipairs(group) do if (count[k] or 0) > most then best, most = k, count[k] end end
        for _, k in ipairs(group) do have[k] = (k == best) or nil end
    end
    if (p and p.role == "HEALER") or (count.heal or 0) >= 3 then have.healer = true end
    have.heal = nil
    -- the pet, by the name the log has
    local pet = p and type(p.pet) == "string" and p.pet:match("^(.-) %(") or (p and p.pet)
    if not pet then
        for _, e in ipairs(read.events) do
            if (e.kind == "petdeath" or e.kind == "petback") and read.people.Full(e.who) == full then pet = e.pet end
            if e.kind == "milestone" and full == read.people.you then
                local named = tostring(e.text):match("tamed a new pet: (.-) %(") or tostring(e.text):match("tamed a new pet: (.+)$")
                if named then pet = named end
            end
        end
    end
    if type(pet) == "string" and pet ~= "" and pet ~= "Pet" then have.pet = true end
    if #read.people.list > 1 then have.party = true end
    return have, pet
end

-- Who someone is: the families, whether a funny line may come, and
-- whether they are serious
local function Person(pen, read, full)
    local P = read.people
    local folk = pen.folk and pen.folk.by and pen.folk.by[full]
    local People = ns.narratorPeople
    local fams, funnyOk, text = {}, false, ""
    if folk then
        for _, f in ipairs(folk.traits or {}) do fams[f] = true if Lv.funnyFamilies[f] then funnyOk = true end end
    end
    local card
    local key = ns.CompanionByName and ns.CompanionByName(full)
    local players = RetoldDB and RetoldDB.players
    if key and type(players) == "table" and type(players[key]) == "table" then card = players[key] end
    if card then
        text = text .. " " .. table.concat({ tostring(card.tone or ""), tostring(card.note or ""), tostring(card.epithet or ""),
            tostring(card.history or ""), tostring(card.relationship or "") }, " ")
    end
    local isYou = full == P.you
    local prof = ns.RpProfile and ns.RpProfile(full)
    if type(prof) == "table" then
        text = text .. " " .. table.concat({ tostring(prof.title or ""), tostring(prof.currently or ""), tostring(prof.about or ""),
            tostring(prof.traits or "") }, " ")
    end
    if isYou and People and People.TraitsOf then
        -- your own card for yourself and your own profile choose your tones
        local list = People.TraitsOf({ tone = (card and card.tone or "") .. " " .. (type(prof) == "table" and prof.traits or ""),
            note = text })
        for _, f in ipairs(list) do fams[f] = true if Lv.funnyFamilies[f] then funnyOk = true end end
    elseif People and People.TraitsOf and type(prof) == "table" then
        -- a friend's own profile adds tones, never a funny line
        for _, f in ipairs(People.TraitsOf({ note = text })) do fams[f] = true end
    end
    local low = Low(text)
    local serious = false
    for _, w in ipairs(Lv.serious) do if HasWord(low, w) then serious = true end end
    -- the tones allowed
    local allowed, first, never = Set(Lv.BASE), {}, {}
    for f in pairs(fams) do
        local def = Lv.families[f]
        if def then
            for _, t in ipairs(def.add or {}) do allowed[t] = true end
            for _, t in ipairs(def.first or {}) do first[t] = true end
            for _, t in ipairs(def.never or {}) do never[t] = true end
        end
    end
    for f in pairs(fams) do
        local def = Lv.families[f]
        if def and def.only then allowed = Set(def.only) end
    end
    for t in pairs(never) do allowed[t] = nil end
    if not funnyOk then allowed.funny = nil end
    if serious then for t in pairs(Lv.light) do allowed[t] = nil end end
    local p = P.by[full]
    local races = RaceKeys(p and p.raceName, low)
    return { allowed = allowed, first = first, serious = serious, races = races, p = p }
end

local function Pron(pen, full)
    local pr = pen.P.Pron(full)
    local first = First(full)
    return {
        sub = pr and pr.sub or first, obj = pr and pr.obj or first, pos = pr and pr.pos or (pen.W.Possessive and pen.W.Possessive(first) or first .. "'s"),
        refl = pr and pr.refl or first,
    }
end

local function Fill(pen, text, full, extra)
    local pr = Pron(pen, full)
    local t = { first = First(full), sub = pr.sub, obj = pr.obj, pos = pr.pos, refl = pr.refl,
        Sub = pen.W.Cap(pr.sub), Pos = pen.W.Cap(pr.pos) }
    for k, v in pairs(extra or {}) do t[k] = v end
    return (text:gsub("{(%w+)}", function(k) return t[k] ~= nil and tostring(t[k]) or "" end))
end

-- the words of a beat must never break its mark
local function Clean(s)
    s = tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%[%]=<>|]", "")
    return (s:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Lv.Mark(full, level, words)
    return "[level: " .. tostring(full) .. " " .. tostring(level) .. " = " .. Clean(words) .. "]"
end

-- A seeded pick among weighted rows
local function Pick(rows, seed, weight)
    local total = 0
    for _, r in ipairs(rows) do total = total + weight(r) end
    if total <= 0 then return nil end
    local at = seed % total
    for _, r in ipairs(rows) do
        at = at - weight(r)
        if at < 0 then return r end
    end
    return rows[#rows]
end

-- The book's state for levels (one per book)
local function State(st)
    st.lv = st.lv or { used = {}, funny = 0, full = {}, count = {}, done = {}, trainer = false }
    return st.lv
end

-- a light line is never told close after a wipe or a friend's fall
local function Somber(read, t)
    for _, d in ipairs(read.happened.deaths or {}) do
        if d.t and d.t <= t and t - d.t <= 300 then return true end
    end
    for _, w in ipairs(read.happened.wipes or {}) do
        local wt = type(w) == "table" and (w.t or w.from) or nil
        if wt and wt <= t and t - wt <= 300 then return true end
    end
    return false
end

-- One class line for someone (nil when none fits)
local function ClassLine(pen, read, full, t, opts)
    local S = State(opts.st)
    local who = Person(pen, read, full)
    local p = who.p
    local class = p and p.classFile and tostring(p.classFile):upper() or nil
    local have, pet = Needs(read, full, p)
    local somber = Somber(read, t) or who.serious
    local rows = {}
    local pool = (class and Lv.lines[class]) or Lv.lines.ANY
    if opts.milestone then
        pool = {}
        for _, r in ipairs(Lv.milestones) do pool[#pool + 1] = r end
        for _, r in ipairs((class and Lv.lines[class]) or Lv.lines.ANY) do pool[#pool + 1] = r end
    end
    for _, r in ipairs(pool) do
        local tone, text = r[1], r[2]
        local ok = who.allowed[tone] and not S.used[text]
        if opts.milestone and not Lv.milestoneTones[tone] then ok = false end
        if Lv.light[tone] and somber then ok = false end
        if tone == "funny" and S.funny >= 1 then ok = false end
        if ok and r.needs and not have[r.needs] then ok = false end
        if ok and r.race and not who.races[r.race] then ok = false end
        if ok and r.notRace and who.races[r.notRace] then ok = false end
        if ok then
            local low = Low(text)
            for key, words in pairs(Lv.body) do
                if who.races[key] then for _, w in ipairs(words) do if HasWord(low, w) then ok = false end end end
            end
        end
        if ok then rows[#rows + 1] = r end
    end
    if #rows == 0 then return nil end
    local row = Pick(rows, Hash(tostring(pen.n) .. full .. tostring(opts.level) .. tostring(t)), function(r)
        local w = Lv.light[r[1]] and (r[1] == "funny" and 1 or 2) or 3
        if who.first[r[1]] then w = w + 3 end
        if r.needs and r.needs ~= "party" then w = w + 2 end
        return w
    end)
    S.used[row[2]] = true
    if row[1] == "funny" then S.funny = S.funny + 1 end
    return Fill(pen, row[2], full, { pet = pet }), row[2]
end

-- the moment a step came in, from the events around it
local function Around(read, e)
    local P = read.people
    local full = P.Full(e.who)
    local out = {}
    for _, x in ipairs(read.events) do
        local d = e.t - (x.t or 0)
        if x.kind == "bosskill" and d >= -5 and d <= 15 then out.boss = x.foe end
        if x.kind == "quest" and d >= 0 and d <= 120 then out.quest = x end
        if x.kind == "death" and P.Full(x.who) == full and d > 0 and d <= 600 then out.fall = true end
        if x.kind == "place" and d >= 0 and d <= 60 then out.place = x.place end
        if x.kind == "fight" and d >= -20 and d <= 20 then out.fight = true end
        if x.kind == "level" and x ~= e and math.abs(d) <= 15 and P.Full(x.who) ~= full then out.two = x end
    end
    -- the party's cheer after it (told, never quoted)
    local cheer, seen = {}, {}
    for _, x in ipairs(read.events) do
        local d = (x.t or 0) - e.t
        if x.kind == "chat" and d >= 0 and d <= 90 and x.who and P.Full(x.who) ~= full then
            local low = Low(x.text)
            for _, w in ipairs(Lv.cheerWords) do
                if HasWord(low, w) then
                    local who = P.Full(x.who)
                    if P.Is(who) and not seen[who] then seen[who] = true cheer[#cheer + 1] = First(who) end
                    break
                end
            end
        end
    end
    out.cheer = cheer
    return out
end

local function Upper1(s) return (tostring(s):gsub("^%l", string.upper)) end
local function Lower1(s, template)
    if tostring(template):sub(1, 1) == "{" then return s end
    return (tostring(s):gsub("^%u", string.lower))
end

-- =========================================================
-- Lv.Beat(pen, read, e, st) -> the beat (a level mark, one or two
-- sentences), and whether it stands as its own paragraph (every tenth
-- step). nil when it was told with another (two at once).
-- =========================================================
function Lv.Beat(pen, read, e, st)
    local S = State(st)
    if S.done[e] then return nil end
    S.done[e] = true
    local P = read.people
    local full = P.Full(e.who)
    local level = tonumber(e.n)
    if not level then return nil end
    S.count[full] = (S.count[full] or 0) + 1
    local milestone = ns.IsMilestone and ns.IsMilestone(level) or (level % 10 == 0)
    local at = Around(read, e)
    local W = pen.W
    -- close after two full beats: a short line
    local recent = 0
    for _, t in ipairs(S.full) do if e.t - t <= 2400 then recent = recent + 1 end end
    if not milestone and recent >= 2 then
        local n = S.count[full]
        local rows = {}
        for _, s in ipairs(Lv.short) do
            local nth = s:find("{nth}", 1, true)
            if not S.used[s] and (n >= 3 or not nth) then rows[#rows + 1] = s end
            -- (the third time that day says so)
            if nth and n >= 3 and not S.used[s] then rows = { s } break end
        end
        local s = rows[(Hash(tostring(pen.n) .. full .. level) % math.max(1, #rows)) + 1] or Lv.short[1]
        S.used[s] = true
        return Lv.Mark(full, level, Fill(pen, s, full, { nth = W.Nth(n) })), false
    end
    S.full[#S.full + 1] = e.t
    local parts = {}
    local line, template
    if level >= (ns.RP_WORDS and ns.RP_WORDS.maxLevel or 60) then
        parts[#parts + 1] = Fill(pen, Lv.last, full)
        line = ClassLine(pen, read, full, e.t, { st = st, milestone = true, level = level })
        if line then parts[#parts + 1] = line end
    else
        line, template = ClassLine(pen, read, full, e.t, { st = st, milestone = milestone, level = level })
        -- when: the scenario leads
        local lead
        if at.two and not milestone then
            local other = P.Full(at.two.who)
            S.done[at.two] = true
            lead = Fill(pen, Lv.moments.two, full, { a = First(full), b = First(other) })
        elseif at.boss then
            lead = Fill(pen, Lv.moments.boss, full, { boss = at.boss })
        elseif at.fall then
            lead = Fill(pen, Lv.moments.fall, full)
        elseif at.quest then
            local giver = at.quest.to
            lead = Fill(pen, giver and Lv.moments.questFrom or Lv.moments.quest, full, { npc = giver and pen.Npc and pen.Npc(giver) or giver })
        elseif at.place and read.world then
            lead = Fill(pen, Lv.moments.place, full, { place = W.Place(at.place) })
        end
        if lead then parts[#parts + 1] = lead end
        if line then
            if not lead and at.fight and not milestone then
                parts[#parts + 1] = Lv.moments.fight .. Lower1(line, template)
            else
                parts[#parts + 1] = line
            end
        end
        if #parts == 0 then parts[#parts + 1] = Fill(pen, Lv.lines.ANY[2][2], full) end
    end
    -- the cheer, told and never quoted
    if #at.cheer > 0 then
        local pr = Pron(pen, full)
        parts[#parts + 1] = Upper1(Fill(pen, Lv.moments.cheer, full, { list = W.List(at.cheer), obj = pr.obj }))
    end
    -- the trainer's lessons, now and then, for your own step
    if full == P.you and not milestone and not S.trainerSaid and Hash(tostring(pen.n) .. level) % 3 == 0 then
        local who = Person(pen, read, full)
        local rows = {}
        for _, r in ipairs(Lv.trainer) do if who.allowed[r[1]] then rows[#rows + 1] = r end end
        if #rows > 0 then
            S.trainerSaid = true
            parts[#parts + 1] = Fill(pen, rows[(Hash(tostring(pen.n)) % #rows) + 1][2], full)
        end
    end
    for i, s in ipairs(parts) do parts[i] = Upper1(s) end
    local beat = Lv.Mark(full, level, table.concat(parts, " "))
    -- two at once: the other's own words follow in their own mark
    if at.two and not milestone and S.done[at.two] then
        local other = P.Full(at.two.who)
        local n2 = tonumber(at.two.n)
        S.count[other] = (S.count[other] or 0) + 1
        local l2 = n2 and ClassLine(pen, read, other, at.two.t, { st = st, level = n2 })
        if l2 then beat = beat .. " " .. Lv.Mark(other, n2, l2) end
    end
    return beat, milestone
end

-- A [MILESTONE] spell learned after a step in this run: the trainer's
-- pay-off, once a book
function Lv.Trainer(pen, read, e, st)
    local S = State(st)
    if S.paid or not next(S.count) then return nil end
    local text = tostring(e.text or "")
    local who = text:match("^(.-) learned a new spell: ") or text:match("^(.-) learned a new ability: ")
    if not who or read.people.Full(who) ~= read.people.you or not S.count[read.people.you] then return nil end
    local place
    for _, x in ipairs(read.events) do
        if x.kind == "place" and x.t <= e.t then place = x.place end
    end
    place = place or read.place
    if not place then return nil end
    S.paid = true
    return Fill(pen, Lv.trainerPaid, read.people.you, { place = pen.W.Place(place) })
end

-- =========================================================
-- The steps taken while nothing was recording (Road.lua): the book's
-- opening. Returns paragraphs (every tenth step, each its own) and one
-- line for the opening paragraph, or nil.
-- =========================================================
function Lv.OffRecord(pen, read)
    if not ns.RoadOffRecord then return nil end
    local list = ns.RoadOffRecord(read.adv)
    if #list == 0 then return nil end
    local P = read.people
    local paras, lines = {}, {}
    for _, g in ipairs(list) do
        local full = P.Full(g.who)
        local text = Fill(pen, g.mine and Lv.offRecord.mine or Lv.offRecord.apart, full, { o = First(P.you) })
        local mark = Lv.Mark(full, g.to, Upper1(text))
        if #(g.milestones or {}) > 0 then
            -- (the book shows a tenth step with its emblem)
            local top = g.milestones[#g.milestones]
            paras[#paras + 1] = Lv.Mark(full, top, Upper1(text))
        else
            lines[#lines + 1] = mark
        end
    end
    return { paras = paras, line = #lines > 0 and table.concat(lines, " ") or nil }
end
