-- Retold - NarratorWords.lua (0.8.3)
-- The built-in writer's sentences, one table per language. The writer
-- finds facts as data (who, what kind of line, a count, seconds); every
-- sentence it prints is worded here and nowhere else, so another
-- language, or a telling fully in character, swaps this table only.
--  * lines: one entry per kind of fact. {S} is the sentence's subject (a
--    name, or "she" right after her own sentence), {he} {him} {his}
--    {himself} are that person's words, {to} {he2} {him2} {his2} those of
--    the one spoken to. An entry with several wordings is picked from in
--    turn, by a seed made of the Run ID: a run always reads the same.
--  * Nothing here invents an event or a mood: a line is printed only when
--    the log has its fact.
--  * No data in the prose: no seconds, tallies or percents. A span of
--    time is "soon after", a count is "again and again"; the numbers
--    themselves stay data, for the map and the card. Comparisons ("the
--    longest fight of the run") and small counts in words are story.
--  * The small grammar a sentence needs (numbers, spans of time, lists,
--    plurals, an emote in the past) is this language's too.
local _, ns = ...

local W = { lines = {} }
ns.NARRATOR_WORDS = { enUS = W }
function ns.NarratorWords() return ns.NARRATOR_WORDS[ns.NarratorLanguage()] or W end

-- =========================================================
-- Grammar
-- =========================================================
local NUM = { [0] = "no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve" }
local NTH = { "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth" }

function W.Number(n)
    n = tonumber(n) or 0
    return NUM[n] or tostring(n)
end

function W.Nth(n) return NTH[tonumber(n) or 0] or (tostring(n) .. "th") end

-- 1 -> "once", 7 -> "seven times", 77 -> "77 times"
function W.Times(n)
    n = tonumber(n) or 0
    return n == 1 and "once" or n == 2 and "twice" or (W.Number(n) .. " times")
end

-- A span of time in the story's words, never as a number
function W.Later(sec)
    sec = tonumber(sec) or 0
    if sec < 30 then return "a moment later" end
    if sec < 150 then return "soon after" end
    if sec < 420 then return "a few minutes later" end
    if sec < 1200 then return "a while later" end
    return "much later"
end

-- (12 Dec) Hours spent, in the story's words, from two hours on: "two
-- hours", "more than two hours", "close to three hours" (nil under two)
function W.Hours(sec)
    sec = tonumber(sec) or 0
    if sec < 7200 then return nil end
    local whole = math.floor(sec / 3600)
    local rest = sec / 3600 - whole
    if rest >= 0.75 then return "close to " .. W.Number(whole + 1) .. " hours" end
    if rest >= 0.25 then return "more than " .. W.Number(whole) .. " hours" end
    return W.Number(whole) .. " hours"
end

-- How often, in the story's words (the number stays data)
function W.Often(n)
    n = tonumber(n) or 0
    if n <= 1 then return "once" end
    if n == 2 then return "twice" end
    if n <= 4 then return "more than once" end
    if n <= 9 then return "again and again" end
    return "time after time"
end

-- How many fights, in the story's words
function W.Fights(n)
    n = tonumber(n) or 0
    if n <= 1 then return "one fight" end
    if n <= 3 then return "a few fights" end
    if n <= 7 then return "several fights" end
    return "many fights"
end

function W.List(items)
    if #items == 0 then return "" end
    if #items == 1 then return items[1] end
    return table.concat(items, ", ", 1, #items - 1) .. " and " .. items[#items]
end

-- "Up" for the start of a sentence (a colour code may come first)
function W.Cap(s)
    s = tostring(s or "")
    if s:find("^%[item:") or s:find("^%[level:") then return s end
    local lead, first, rest = s:match("^(|c%x%x%x%x%x%x%x%x)(%a)(.*)$")
    if lead then return lead .. first:upper() .. rest end
    return (s:gsub("^(%A-)(%a)", function(a, b) return a .. b:upper() end, 1))
end

function W.Fill(s, t)
    return (s:gsub("{(%w+)}", function(k) return t[k] ~= nil and tostring(t[k]) or "" end))
end

-- "a Frostmane Novice", "an Elder Wendigo"
function W.A(name)
    name = tostring(name or "")
    if W.named and W.named[name] then return name end
    return (name:find("^[AEIOUaeiou]") and "an " or "a ") .. name
end

-- "the Fathom Core", but "Gozwin's Mechanic's Log" and "The Book of Ur" as they are
function W.The(name)
    name = tostring(name or "")
    if name:find("^The ") or name:find("^An? ") then return (name:gsub("^%u", string.lower)) end
    if name:find("'s ") or name:find("^the ") or name:find("^an? ") then return name end
    return "the " .. name
end

-- (1.3, 355) the lords a drawn line names, said right: a name that opens on
-- "The" is "the" inside a sentence and "The" only where a sentence opens
-- ("Bjork and the Abandoned", "After that, the Butcher", "The Butcher fell.")
function W.LordCase(s, names)
    s = tostring(s or "")
    for _, n in ipairs(names or {}) do
        local rest = tostring(n or ""):match("^[Tt]he (.+)$")
        if rest then
            local esc = rest:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
            s = s:gsub("The (" .. esc .. ")", "the %1")
            s = s:gsub("^the (" .. esc .. ")", "The %1")
            s = s:gsub("([%.!%?]\"?%s+)the (" .. esc .. ")", "%1The %2")
            s = s:gsub("^(|c%x%x%x%x%x%x%x%x)the (" .. esc .. ")", "%1The %2")
        end
    end
    return s
end

-- A place inside a sentence: "on to the Crossroads"
function W.Place(name) return (tostring(name or ""):gsub("^The ", "the ")) end
-- (1.2) a name that opens on "The", inside a sentence: "the " and the name without it
function W.Article(name)
    name = tostring(name or "")
    local rest = name:match("^The (.+)$")
    if rest then return "the ", rest end
    return "", name
end

function W.Possessive(name)
    name = tostring(name or "")
    return name .. (name:find("s$") and "'" or "'s")
end

-- "Twilight Acolyte" -> "Twilight Acolytes", "Druid of the Fang" ->
-- "Druids of the Fang", "Ragged Young Wolf" -> "Ragged Young Wolves"
local MAN_KEEP = { human = true, shaman = true, talisman = true, german = true, roman = true, caiman = true, ottoman = true, doberman = true }
local ODD = { wolf = "wolves", elf = "elves", thief = "thieves", man = "men", woman = "women", ooze = "oozes" }
function W.Plural(name)
    name = tostring(name or "")
    -- (12 Dec) a named foe of the run being read stays one (NarratorRead.lua)
    if W.named and W.named[name] then return name end
    local head, tail = name:match("^(.-)(%s+of%s+.+)$")
    head, tail = head or name, tail or ""
    local before, last = head:match("^(.-)([%a']+)$")
    if not last then return name end
    local low = last:lower()
    local out
    if ODD[low] then
        out = ODD[low]
        if last:find("^%u") then out = out:gsub("^%l", string.upper) end
    elseif low:find("man$") and not MAN_KEEP[low] then
        -- "Craftsman" -> "Craftsmen", but "Shaman" -> "Shamans"
        out = last:sub(1, -3) .. "en"
    elseif low:find("[^s]s$") then
        out = last
    elseif low:find("ss$") or low:find("[xz]$") or low:find("[cs]h$") then
        out = last .. "es"
    elseif low:find("[^aeiou]y$") then
        out = last:sub(1, -2) .. "ies"
    else
        out = last .. "s"
    end
    return before .. out .. tail
end

-- An emote as the narrator tells it: "moos at Ghamoo-ra. Mooooo." ->
-- "mooed at Ghamoo-ra"; your own ("thank Honan.") -> "thanked Honan".
-- nil when it is no plain emote (a long one of the player's own making).
local VOWEL = { a = true, e = true, i = true, o = true, u = true }
local function PastOf(verb, own)
    local L = ns.NarratorLexicon()
    local low = verb:lower()
    local irregular = L.past[own and (low .. "s") or low]
    if irregular then return irregular end
    local base = low
    if not own then
        if low:find("ies$") then base = low:sub(1, -4) .. "y"
        elseif low:find("sses$") or low:find("[cs]hes$") or low:find("xes$") or low:find("zzes$") or low:find("oes$") then base = low:sub(1, -3)
        elseif low:find("s$") and not low:find("ss$") then base = low:sub(1, -2)
        else return nil end
    end
    if base:find("e$") then return base .. "d" end
    if base:find("[^aeiou]y$") then return base:sub(1, -2) .. "ied" end
    -- a short word on one vowel doubles its last letter ("hug" -> "hugged")
    local a, b, c = base:sub(-3, -3), base:sub(-2, -2), base:sub(-1, -1)
    local vowels = select(2, base:gsub("[aeiou]+", ""))
    if vowels == 1 and VOWEL[b] and not VOWEL[c] and a ~= "" and not VOWEL[a] and not c:find("[wxy]") then return base .. c .. "ed" end
    return base .. "ed"
end

function W.Emote(text, own)
    text = tostring(text or ""):gsub("^%s+", "")
    -- the first sentence is the deed; what follows is its sound
    local first = text:match("^(.-)[%.!%?]+%s") or text:gsub("[%.!%?]+%s*$", "")
    local verb, rest = first:match("^([%a']+)(.*)$")
    if not verb then return nil end
    local words = select(2, first:gsub("%S+", ""))
    if words > 8 or first:find(",") or first:find("%f[%a]and%f[%A]") or first:find('"') then return nil end
    local past = PastOf(verb, own)
    if not past then return nil end
    return past .. rest
end

-- The sound that ends an emote, as the game words it ("bites you. Ouch!"
-- -> "Ouch."): the game's own text, one or two plain words, nothing else.
-- nil when there is none or it is more than a sound.
function W.EmoteTail(text)
    local tail = tostring(text or ""):match("^.-[%.!%?]+%s+(.+)$")
    if not tail then return nil end
    tail = tail:gsub("%s+$", "")
    local words = select(2, tail:gsub("%S+", ""))
    if words < 1 or words > 2 or #tail > 24 or tail:find("[^%a%s'!%.%?%-]") then return nil end
    local body = tail:gsub("[%.!%?]+$", "")
    if body == "" then return nil end
    return body:sub(1, 1):upper() .. body:sub(2) .. "."
end

-- A quest's goal done by hand, as the narrator tells it: "Shut off Main
-- Control Valve" -> "shut off the Main Control Valve"
function W.Deed(text)
    local verb, rest = tostring(text or ""):gsub("[%.!%s]+$", ""):match("^(%a+)(.*)$")
    local past = verb and PastOf(verb, true)
    if not past then return nil end
    if rest:find("^%s+%u") then
        rest = " the" .. rest
    else
        rest = rest:gsub("^(%s+%l+)(%s+%u)", "%1 the%2", 1)
    end
    return past .. rest
end

-- "run back o'clock" -> "Run Back O'Clock"
local SMALL = { a = true, an = true, the = true, of = true, ["and"] = true, ["in"] = true, on = true, to = true, at = true, ["for"] = true, by = true }
-- The first word small again when a sentence goes on after a lead-in
-- ("A while later, in the middle of a fight"); a name keeps its capital
local SMALL_LEAD = { the = true, they = true, it = true, ["not"] = true, next = true, before = true, so = true, on = true,
    ["in"] = true, a = true, an = true, nothing = true, none = true, at = true, after = true, soon = true, ["then"] = true }
function W.Small(s)
    s = tostring(s or "")
    local w = s:match("^(%u%l*)%f[%A]")
    if w and SMALL_LEAD[w:lower()] then return w:lower() .. s:sub(#w + 1) end
    return s
end

function W.Title(s)
    local n = 0
    s = tostring(s or ""):gsub("[%.!%?,]+$", "")
    return (s:gsub("[%a']+", function(w)
        n = n + 1
        local low = w:lower()
        if n > 1 and SMALL[low] then return low end
        return (w:gsub("^%l", string.upper):gsub("'(%l)(%l)", function(a, b) return "'" .. a:upper() .. b end))
    end))
end

-- A rank or a calling before a name stays with it ("Mountaineer Thalos")
W.rank = {}
for w in ([[mountaineer captain sergeant lieutenant commander marshal general private corporal major colonel knight sir lord lady
    king queen prince princess thane baron duke count high elder warden scout sentinel guard watcher innkeeper brother sister
    father mother apothecary deathstalker magistrate foreman overseer chief chieftain shaman seer sage master mistress apprentice
    doctor professor engineer pilot the old young grand arch dark blood far]]):gmatch("%S+") do W.rank[w] = true end

-- What a farewell may thank for by name ("thanks for the run")
W.thanked = { ["the run"] = true, ["the group"] = true, ["the party"] = true, ["the dungeon"] = true, ["the help"] = true,
    ["the invite"] = true, ["the company"] = true, ["the fun"] = true, ["the evening"] = true, ["everything"] = true }

-- What a phrase of another tongue means, as the narrator says it
W.meaning = {
    greet = "a greeting", bye = "a farewell", thanks = "a word of thanks", sorry = "an apology", help = "a call for help",
    yes = "a yes", no = "a no", please = "a please", cheer = "a cheer", insult = "an insult", curse = "a curse", love = "a word of love",
    good = "a word of praise", friend = "a word for a friend", toast = "a toast", night = "a good night", morning = "a good morning",
    what = "a question", go = "a call to go", wait = "a call to wait", battlecry = "a battle cry", blessing = "a blessing", wow = "a word of wonder",
}

-- =========================================================
-- The sentences
-- =========================================================
local T = W.lines

-- the time of day the run began
T["when.dawn"] = " at dawn"
T["when.day"] = " by day"
T["when.dusk"] = " at dusk"
T["when.night"] = " by night"

-- openings
-- 1.0: a party is named as one ("Five went into ..."); each of them is
-- introduced at their first moment (NarratorPeople.lua, Pe.Introduce)
T["open.party"] = { "{n} went into {place}{when}.", "{n} set out into {place}{when}.", "{n} ventured down into {place}{when}.", "{n} made their way into {place}{when}." }
T["open.solo"] = { "{who} went into {place} alone{when}.", "{who} set out into {place} alone{when}." }
T["open.world"] = { "{who} was on the road in {place}{when}.", "{who} set out in {place}{when}." }
T["open.worldParty"] = { "{n} friends were on the road in {place}{when}.", "{n} friends set out in {place}{when}." }
T["open.talk"] = { "{n} friends were in {place}{when}, and mostly they talked." }
-- (roles in the world's words, never "tank" or "healer")
T["open.roles"] = { "{tank} went in front and took the blows; {healer} kept them standing.", "{tank} led the way, with {healer} keeping them alive.", "{tank} took the blows in front; {healer} kept them standing." }
T["open.tank"] = { "{tank} went in front and took the blows.", "{tank} led the way." }
T["open.healer"] = { "{healer} kept them standing.", "{healer} kept them alive." }
T["open.joined"] = "{who} joined them on the way."
T["kill.named"] = { "On the way they brought down {foe}.", "{foe} was brought down on the way." }
T["kill.namedSolo"] = { "On the way {who} brought down {foe}.", "{foe} fell to {who} on the way." }
T["swap.left"] = { "{who} left the party there.", "There {who} left the party." }
T["swap.replaced"] = { "{who} left the party there, and {by} came in to take the place.", "There {who} left the party; {by} joined in the place left open." }
T["swap.joined"] = { "{who} joined them on the way.", "On the way, {who} joined them." }
T["open.left"] = "{who} left before the end."

-- the fights between the scenes, in one sentence
T["stretch.lead"] = { "{fights} later, most of them against {foes}, ", "After {fights}, most of them against {foes}, ",
    "With {fights} behind them, most against {foes}, ", "Once {foes} lay behind them, " }
T["stretch.near"] = { "{fights} went by, most of them against {foes}.", "The way led through {foes}." }
T["stretch.nearPlain"] = { "{fights} went by.", "There were {fights} on the way." }
T["stretch.leadPlain"] = { "{fights} later, ", "After {fights} more, " }
T["stretch.leadOne"] = { "One fight later, ", "After one more fight, " }
T["stretch.own"] = { "{fights} went by, most of them against {foes}.", "They fought on, mostly against {foes}." }
T["stretch.ownPlain"] = { "{fights} went by.", "They fought on." }
T["stretch.first"] = { "The first fights were against {foes}.", "They began against {foes}." }
T["stretch.solo"] = { "{who} fought on, mostly against {foes}.", "{fights} went by for {who}, most of them against {foes}." }

-- bosses
T["boss.killQuick"] = { "{foe} fell quickly.", "{foe} did not last long.", "{foe} was down almost before it began.", "It was over fast: {foe} fell." }
T["boss.kill"] = { "{foe} fell.", "{foe} was slain.", "{foe} went down.", "Next to fall was {foe}.", "They brought down {foe}.", "{foe} did not get up again." }
-- (1.0: a quiet one right after another, so two kills never read alike)
T["boss.killAnother"] = { "Not long after, {foe} fell too.", "{foe} fell soon after.", "Before long {foe} was down as well." }
T["boss.killAsSaid"] = { "Before long {foe} lay dead.", "Soon {foe} lay dead." }
T["boss.killLong"] = { "{foe} fell after a long fight.", "It was a long fight, but {foe} fell.", "{foe} held out a long time, but fell in the end." }
T["boss.killTries"] = { "{foe} fell on the {nth} attempt.", "On the {nth} attempt {foe} fell." }
T["boss.fastest"] = { "None of the others fell faster.", "Nothing else in there went down so fast.", "It was the quickest of the great fights that day." }
T["boss.slowest"] = { "It was the longest fight of the day.", "Nothing else in there held out so long." }
T["boss.fastestLord"] = { "No other lord in there fell so fast.", "None of the other lords was over so quickly." }
T["boss.slowestLord"] = { "No other lord in there held out so long.", "None of the other lords held out so long." }
T["boss.fell"] = { "It cost them {who}.", "{who} did not see the end of it." }
T["boss.engage"] = "They went at {foe}."
T["boss.resetClose"] = "{foe} was nearly beaten when they had to fall back."
T["boss.reset"] = "{foe} still stood when they fell back."
T["boss.yell"] = { "{who} shouted:", "{who} cried out:" }
T["npc.said"] = { "{who} said:", "{who} called out:", "{who} spoke up:" }

-- a fall of the party
T["fall.one"] = { "{who} fell to {foes}.", "{foes} killed {who}." }
-- the same person falls again to the same foes: one more fall, not the same
-- sentence twice (1.1.0)
-- (another of the party down to the same foes soon after: never the
-- same sentence turned around, "X fell to A. A killed Y.")
T["fall.too"] = { "{who} fell the same way soon after.", "{who} went down next, the same way." }
T["fall.again"] = { "{who} fell again.", "{who} went down a second time.", "Then {who} fell once more." }
T["fall.onePlain"] = { "{who} died.", "{who} fell." }
T["fall.first"] = "in the fight against {foes}, {who} went down"
T["fall.firstPlain"] = "{who} went down"
T["fall.then"] = ", then {who}"
T["fall.thenMore"] = ", then {n} more"
T["fall.thenRest"] = ", then the rest"
T["fall.restFollowed"] = { "The rest followed one by one.", "The others went down after, one by one." }
-- (1.2) a second fall of the whole party right after the first is told short
T["fall.allAgain"] = { "Again they all went down, {who} first.", "Again none of them was left standing; {who} fell first." }
T["fall.allAgainTo"] = { "Again they all went down to {foes}, {who} first.", "Again {foes} left none of them standing; {who} fell first." }
T["fall.sameOrder"] = { "It went the same way again: {first} first, then {rest}.", "Again {first} went down first, then {rest}." }
-- (1.2: someone who fell later in the same fight; "held on" belongs only to one who did not fall)
T["fall.followedOne"] = { "One more went down a little after.", "Another fell soon after." }
T["fall.followed"] = { "{who} went down a little after.", "{who} fell soon after." }
T["fall.pet"] = "{whose} {family} {pet} fell too."
T["fall.petPlain"] = "{whose} pet {pet} fell too."
T["fall.later"] = "{later}, "
-- 1.1.0: how the fight began and grew, as it was seen (never whose fault)
-- (1.2: told before the falls, as what went wrong)
T["fall.grew"] = { "More of them came into the fight after it began.", "The fight grew while they were still in it." }
T["fall.grewFled"] = { "One of them ran off, and soon there were more.", "One of them fled, and more came into the fight after." }
T["fall.firstPet"] = { "They turned first on {pet}, who fought at {whose} side.", "It began around {pet}, who fought at {whose} side." }
T["fall.nobody"] = "Nobody was left standing."
T["fall.alone"] = "{who} finished the fight alone."
T["fall.finished"] = "{who} finished the fight."
T["fall.longest"] = { "None of the fights on the way had lasted so long.", "It was the hardest fight on the way." }
T["fall.onlyWipe"] = { "It was the only time all of them fell.", "Only once in the run did the whole party go down." }
T["fall.nthWipe"] = { "It was the {nth} time all of them fell.", "For the {nth} time in the run the whole party went down." }
T["fall.blame"] = "{n} of them took the blame for it."
T["fall.bossClose"] = "It happened against {foe}, who was nearly beaten."
T["fall.boss"] = "It happened against {foe}."
T["fall.raised"] = "{who} raised {target}."

-- what was said, in the narrator's words
T["say.ownup"] = { "{S} owned up: {clause}.", "{S} took the blame: {clause}." }
T["say.ownupThing"] = { "{S} apologized: it was probably {his} {thing}.", "{S} blamed {his} own {thing}, and apologized." }
T["say.ownupFor"] = "{S} was sorry {what}."
T["say.ownupPlain"] = { "{S} apologized.", "{S} was sorry." }
-- 1.1.0: why it went wrong, by the one who saw it (their word, not the book's)
T["say.cause"] = { "{S} had seen how it began: {thing} had drawn in far more than they could hold.",
    "By {S}'s telling, {thing} had brought too many down on them at once." }
T["say.forgot"] = "{S} {clause}."
T["say.forgotPlain"] = "{S} had forgotten."
T["say.resGranted"] = { "{S} asked for a resurrection, and {helper} came.", "{S} asked to be raised, and {helper} came." }
T["say.resGot"] = "{S} asked for a resurrection, and got one."
T["say.res"] = "{S} asked for a resurrection."
T["say.request"] = { "{S} asked {to} to {clause}.", "{S} wanted {to} to {clause}." }
T["say.requestAll"] = { "{S} asked the others to {clause}.", "{S} asked them to {clause}." }
T["say.askhave"] = "{S} asked {to} whether {he2} had {thing}."
T["say.askhaveAll"] = "{S} asked whether anyone had {thing}."
T["say.askmind"] = "{S} asked whether anyone minded: {clause}."
T["say.askmindPlain"] = "{S} asked whether anyone minded."
T["say.tell"] = { "{S} told {to} to {clause}.", "{S} wanted {to} to {clause}." }
T["say.tellAll"] = { "{S} told them to {clause}.", "{S} told the others to {clause}." }
T["say.tellNot"] = "{S} told {to} not to {clause}."
T["say.tellNotAll"] = "{S} told them not to {clause}."
T["say.tellMay"] = "{S} told {to} that {clause}."
T["say.lets"] = { "{S} wanted them to {clause}.", "{S} thought they should {clause}." }
T["say.plan"] = { "{S} let them know {clause}.", "{S} said {clause}.", "{S} told them {clause}." }
T["say.need"] = { "{S} mentioned that {clause}.", "{S} let them know {clause}.", "{S} said {clause}." }
T["say.think"] = { "{S} thought {clause}.", "{S} believed {clause}." }
T["say.suspect"] = { "{S} suspected that {clause}.", "{S} wondered whether {clause}." }
T["say.say"] = { "{S} remarked that {clause}.", "{S} said {clause}.", "{S} mentioned that {clause}." }
-- the reason given right after owning up
T["say.explain"] = { "{S} explained that {clause}.", "{S} explained: {clause}." }
T["say.answer"] = { "{S} answered that {clause}.", "{S} replied that {clause}." }
T["say.giveup"] = "{S} gave up."
T["say.giveupThanks"] = "{S} gave up, and thanked them all the same."
T["say.emote"] = "{S} {deed}."
-- an emote exchange told as one beat (NarratorRealize.lua, Tale.EmoteBeats)
T["beat.stranger.first"] = "a stranger"
T["beat.stranger.next"] = "the stranger"
T["beat.joined"] = ", then {deed}."
T["beat.shout"] = "\"{q}{p}\" {S} {verb}."
T["say.emoteOwn"] = { "{S} had a way of putting it:", "{S}, in {his} own words:" }

-- reactions and checks against what happened
T["react.laughed"] = { "{who} laughed.", "That got a laugh from {who}." }
T["react.nobody"] = "Nobody answered."
T["react.yes"] = { "{who} said yes.", "{who} agreed." }
T["react.no"] = { "{who} said no.", "{who} would not hear of it." }
T["react.hadIt"] = "{He2} did."
T["react.hadNot"] = "{He2} did not."
T["react.nobodyMinded"] = "Nobody minded."

-- quotes: the narrator's lead, then the speaker's own words
T["quote.said"] = "{S} {verb}:"
T["quote.answered"] = "{S} {verb}:"
T["quote.wentOn"] = { "{S} went on:", "{S} added:" }
T["quote.asked"] = "{S} {verb}:"
T["quote.about"] = { "Of {thing}, {S} {verb}:", "{S} {verb} of {thing}:" }
T["quote.shouted"] = "{S} shouted:"
T["quote.inFight"] = { "In the middle of a fight {S} {verb}:", "A fight was still on when {S} {verb}:" }
T["quote.tooSoon"] = { "{S} was not worried:", "{S} was sure of it:" }
T["quote.afterSoon"] = { "The fight had barely begun when {S} said:", "The fight began, and at once {S} said:" }
T["quote.afterSoonSame"] = { "The fight had barely begun when {he} thought again:", "The fight began, and at once {he} saw it differently:" }
T["quote.plain"] = "Then, in plain words:"
T["quote.inline"] = "{S} {verb} \"{q}\"."
T["quote.inlineAnswer"] = "{S} {verb} \"{q}\"."
T["quote.inlinePairTail"] = ", and {S2} {verb} \"{q}\"."
T["quote.stranger"] = { "A passer-by, {who}, called out:", "{who}, who was passing, put in:" }

-- the speech verb before a quote, by how the line was said; real books
-- mostly let "said" disappear, so it stays the plain choice, but never
-- three times close together, and a line's own mood picks its verb
T["verb.said"] = { "said", "said", "remarked", "spoke up" }
T["verb.inCharacter"] = { "declared", "said", "proclaimed" }
-- (1.3, the new first page: casual in-character talk is just said, never proclaimed)
T["verb.inCharacter.calm"] = { "said", "said", "remarked" }
T["verb.answered"] = { "answered", "replied", "said" }
T["verb.comeback"] = { "shot back", "fired back", "came back with" }
-- 1.0: banter (an old joke, a meme) told as play, never quoted
T["talk.banterAlong"] = { "{who} could not resist an old joke at {to}'s expense, and {to} played along.",
    "{who} teased {to} with a joke as old as the roads, and {to} went along with it." }
T["talk.banterAt"] = { "{who} could not resist a joke at {to}'s expense.", "{who} teased {to}." }
T["talk.banter"] = { "{who} made an old joke.", "{who} could not resist an old joke." }
T["talk.banterLaugh"] = { "The party laughed.", "That got a laugh." }
-- a chant, a cheer or a battle cry (1.1.0): lighter than "proclaimed"
T["verb.cheer"] = { "cheered", "chanted", "sang out" }
T["verb.joke"] = { "joked", "quipped" }
T["verb.asked"] = { "asked", "wanted to know", "asked aloud" }
T["verb.sorry"] = { "apologized" }
T["verb.warn"] = { "warned" }
T["verb.calm"] = { "waved it off", "was not worried" }
T["verb.grumble"] = { "grumbled", "sighed" }
T["verb.cry"] = { "called out", "cried" }
T["verb.inline"] = { "said", "called out" }

-- another tongue
T["tongue.said"] = { "{S} said it in {lang}:", "{S} switched to {lang}:" }
T["tongue.inFight"] = { "In the thick of a fight, {S} switched to {lang}:", "With foes all around, {S} said it in {lang}:" }
T["tongue.answered"] = { "{S} answered in {lang} too:", "{S} answered in the same tongue:" }
T["tongue.means"] = "That is {meanings}."
T["tongue.cursed"] = "{S} cursed in {lang}."

-- time between two things said
T["later"] = "{later}, "


-- spoils, levels, quests
T["loot.worn"] = { "{who} took {item} and put it on at once.", "{item} went to {name}, who put it on at once." }
T["loot.rare"] = { "{item} went to {whom}.", "{who} took {item}." }
T["loot.from"] = { "{foe} dropped {item}, and {who} kept it.", "{who} took {item} from {foe}." }
T["loot.left"] = "{item} was left behind, and nobody went back for it."
-- (9 Dec, Page 1 balance) the best prize, the one Page 2 puts first: told
-- once, by name; never a pronoun at its head (Page 1 keeps it alone)
T["loot.best"] = { "The finest prize of all, {item}, went to {name}.", "Of all they carried out, {item} was the finest, and it went to {name}." }
-- (1.0: a level up is a beat of its own, worded in NarratorLevels.lua,
-- and never says "level" or the number)
-- quests, told as errands: what was done and for whom, never the quest's
-- name. {S} did it (a name, or "she" after her own sentence), {O} is the
-- same person where something is done to them; {giver} asked, {to} got it.
T["errand.hunt"] = { "{giver} wanted {targets} dead, and {S} saw to it.", "{S} hunted {targets} for {giver}.",
    "For {giver}, {S} thinned out {targets}.", "{giver} had asked for fewer {targets}, and {S} obliged." }
T["errand.huntTo"] = { "{S} hunted {targets}, and brought the news to {to}.", "{S} thinned out {targets} and told {to} of it." }
T["errand.huntPlain"] = { "{S} hunted {targets}.", "{S} went after {targets}." }
T["errand.huntGoal"] = { "That was the last of the {targets} {S} had come for.", "{S} had come for {targets}, and now had enough." }
T["errand.slay"] = { "{giver} wanted {target} dead, and {S} saw it done.", "{S} slew {target} for {giver}.",
    "{target} had it coming, by {giver}'s account. {S} settled it." }
T["errand.slayTo"] = { "{S} slew {target}, and brought the news to {to}.", "{S} put an end to {target} and told {to} of it." }
T["errand.slayPlain"] = { "{S} slew {target}.", "{S} put an end to {target}." }
T["errand.slayGoal"] = { "{S} had come for {target}, and {target} was dead.", "{target} was the one {S} had come for." }
T["errand.slayGoalAfter"] = "{target} was the one {S} had come for."
T["errand.slayBoss"] = { "This was the one {S} had come for.", "{S} had come for this one." }
T["errand.trophy"] = { "{S} left with the {part} of {of}.", "{S} took the {part} of {of} along.", "The {part} of {of} went along with {O}." }
T["errand.trophyFor"] = { "{S} brought {to} the {part} of {of}.", "The {part} of {of} went to {to}, by {his} hand." }
T["errand.gather"] = { "{giver} needed {item}, and {foes} supplied {it}.", "{S} took {item} from {foes} until {giver} had enough.",
    "{S} gathered {item} from {foes} for {giver}." }
T["errand.gatherFor"] = { "{giver} needed {item}, and {S} brought {it}.", "{S} gathered {item} for {giver}." }
-- (1.0: who asked comes first, so a stranger knows why: "Sten Stoutarm
-- had asked for wolf meat, and Isolde brought it back.")
T["errand.gatherTo"] = { "{to} had asked for {item}, and {S} brought {it} back.", "{to} was waiting for {item}, and {S} brought {it}." }
T["errand.gatherFoes"] = { "{S} gathered {item} from {foes}.", "{foes} gave up {item} to {O}." }
T["errand.gatherPlain"] = { "{S} gathered {item}.", "{S} had all the {item} {he} needed." }
T["errand.takeBack"] = { "{to} wanted {item} back from {foe}, and {S} brought {it}.", "{foe} had {item}. {S} took {it} and carried {it} to {to}." }
T["errand.takeBackPlain"] = { "{foe} had {item}, and {S} took {it}.", "{item} had been with {foe}. {S} took {it}." }
T["errand.takeBackBoss"] = { "On the body {S} found {item}.", "{S} took {item} from the body." }
T["errand.found"] = { "{S} found {item}.", "{item} turned up, and {S} took {it} along." }
T["errand.foundFor"] = { "{to} had been looking for {item}, and {S} found {it}.", "{S} found {item} and brought {it} to {to}.",
    "{S} came back to {to} with {item}." }
T["errand.deed"] = "{S} {deed}."
-- (9 Dec) an errand done that the party spoke of, where the book has no
-- other words for it: only that it was done
T["errand.done"] = { "The errand they had spoken of was done.", "What they had set out to do for that errand was done." }
-- (1.3) on the open road, the errands past the three a book tells, as one
-- sentence (two or more left over; batchPlace only when all of them were
-- handed in in one land, {place}): no count, no game word
T["errand.batch"] = {
    "Besides the main trouble on the road, {they} cleared a handful of local tasks before moving on.",
    "A pile of smaller errands along the road was seen to as {they} went." }
T["errand.batchPlace"] = {
    "Along the way, {they} also settled a string of smaller bounties and errands across {place}.",
    "A pile of smaller errands along the road was seen to as {they} went." }
T["errand.deliver"] = { "{giver} sent {O} to {to} with {item}.", "{S} carried {item} from {giver} to {to}." }
T["errand.deliverPlain"] = { "{giver} sent {O} on to {to}.", "{S} brought word from {giver} to {to}." }
T["errand.word"] = { "{S} went to see {to}.", "{S} had business with {to}." }
T["errand.thanks"] = { "{to} was pleased:", "{to} had this to say:", "{to} said:" }
-- 1.0: the giver's own words when they weigh (NarratorStakes.lua): the
-- trouble behind an errand, the turn when it went on, and the news it
-- brought. In character these read the same: they are the world's words.
T["errand.why"] = { "{giver} had grim news:", "{giver} was troubled:", "{giver} told {O} what was wrong:" }
T["errand.whyMore"] = { "{others} had troubles of their own.", "{others} had work for {O} too." }
T["errand.turn"] = { "But {to} was not done:", "It was not over. {to} said:", "Then {to} had worse to tell:" }
T["errand.next"] = { "{to} had work waiting:", "{to} wasted no time:", "{to} had more to ask:" }
T["errand.news"] = { "{to} listened, and said:", "{to} said:", "{to} had this to say:" }
-- the last errand taken on, when the book ends before it is done
T["end.ahead"] = { "Before the day was out, {giver} had one more thing to ask:", "And there was already more to do. {giver} said:",
    "The last word that day was {giver}'s:" }
-- 1.0: strangers met on the road (NarratorRoad.lua). Never what was said
-- in a whisper: only that they met and talked. In character the same.
T["stranger.kin"] = { "On the way {who} crossed paths with {first}, another {family}, and they greeted each other like kin.",
    "{who} met {first}, a stranger who was also a {family}, and the two of them stopped a moment over it." }
T["stranger.kinTalk"] = { "On the way {who} crossed paths with {first}, another {family}, and the two of them stopped to talk a while.",
    "{who} met a stranger who was also a {family}: {first}. They found plenty to talk about." }
T["stranger.talk"] = { "{who} fell to talking with a passer-by, {first}.", "A stranger, {first}, stopped {who}, and they talked a while." }
T["stranger.fuss"] = { "A passer-by, {first}, made quite a fuss of {who}.", "{first}, a stranger, would not leave {who} alone." }
-- 1.0: a fight on the road alone worth its own line
T["fight.fled"] = { "{foes} came at {who}, and turned to run when it went badly for them.",
    "{foes} tried {his} patience: again and again they turned to run.", "{foes} fought {who}, then broke and ran." }
T["fight.fledOne"] = { "{foe} came at {who}, and turned to run when it went badly.", "{foe} fought {who}, then tried to run." }
T["fight.left"] = { "{who} broke off a fight with {foe} and went on.", "{who} left {foe} be." }
-- a mark of yours made in the middle of a fight
T["mark.fight"] = { "{who} was in the thick of it, {foes} all around {him}.", "For a while it was all {foes}, and {who} in the middle." }
T["errand.more"] = "There were smaller errands besides."
T["place.new"] = { "The road went on to {place}.", "From there it was on to {place}.", "Next came {place}." }
-- 1.0: back to a place already told (the third time and after: no line,
-- the to and fro around a village is not a journey)
T["place.back"] = { "Then it was back to {place}.", "{who} went back to {place}.", "The road led back to {place}." }
T["place.night"] = "It was night when {who} reached {place}."
T["note.own"] = { "{who} made a note of it:", "{who} wrote down a thought:" }
-- 0.8.3: a marked moment as one short line (the Journal and the book's
-- look back, Stories/MarkWords.lua). In character later: "grew
-- stronger" for a level, "came upon" for a find.
T["mark.boss"] = "{foe} went down."
T["mark.fall"] = "{who} fell."
T["mark.fallFoe"] = "{who} fell to {foe}."
T["mark.wipe"] = "The party fell."
T["mark.wipeFoe"] = "The party fell to {foe}."
T["mark.level"] = "{who} grew stronger."
T["mark.epic"] = "{who} found {item}."
T["mark.laugh"] = "{who} made them laugh."
-- 0.8.3: how the party stood in a marked moment. Short ones for the Full
-- Log and the lists (read back by ns.ReadMarkParty, so keep them unique);
-- the book's own: one person's state, then the line around them
T["state.allWell"] = "all well"
T["state.short.fallen"] = "fallen"
T["state.short.barely"] = "barely standing"
T["state.short.hurt"] = "badly hurt"
T["state.short.dry"] = "out of mana"
T["state.short.low"] = "low on mana"
T["state.fallen"] = "{who} lay fallen"
T["state.barely"] = "{who} was barely standing"
T["state.hurt"] = "{who} was badly hurt"
T["state.dry"] = "{who} had no mana left"
T["state.low"] = "{who} was running low on mana"
-- the talk is the heart of the moment; how they stood is the backdrop
T["mark.backdrop"] = { "All the while, {states}.", "And all the while {states}.", "They talked on, though {states}." }
-- nothing was said: the danger is the moment
T["mark.close"] = { "It was a close thing: {states}.", "For a moment it hung by a thread: {states}." }
-- nothing said, nobody hurt: the quiet itself
T["mark.quiet"] = { "{who} stopped for a moment and took it all in.", "For a moment {who} only stood and looked around." }
T["milestone"] = "{text}."
T["saved.by"] = "{who} was all but dead when {by} pulled {him} back with {spell}."
T["saved.own"] = "{who} was all but dead, and got away with it."

-- the ending
T["end.thanks"] = { "{who} said their thanks{what}.", "At the end {who} thanked each other{what}." }
T["end.thanksOne"] = "{who} thanked them{what}."
T["end.thanksWhat"] = " for {what}"
-- 1.0 (the author, the Hall of Thanes run): a dungeon's book begins where the
-- party gathered, and the strangers come one by one; it ends on the way
-- home, with whoever stayed together
T["gather.open"] = { "It began in {where}{when}, with a party still to find for {place}.",
    "Before anyone went down into {place}, there was a party to find. It started in {where}{when}.",
    "{where}{when}: nobody was going into {place} until there were enough of them." }
T["gather.openWith"] = { "It began in {where}{when}: {you} and {comp} needed more hands for {place}.",
    "{you} and {comp} were in {where}{when}, looking for a party to take into {place}.",
    "Before {place}, {comp} and {you} had a party to find. It started in {where}{when}." }
T["gather.first"] = { "The first to answer was {who}.", "{who} answered first.", "{who} was the first to come." }
T["gather.next"] = { "Then came {who}.", "{who} joined them next.", "After a while {who} came too.", "{who} came after." }
T["gather.last"] = { "Last of all came {who}.", "{who} made the party whole.", "And at last {who}." }
T["gather.strangers"] = { "None of them had travelled with {you} before.", "All of them were strangers to {you}." }
T["gather.strangersBut"] = { "Only {comp} was an old face; the rest were strangers.", "{comp} was the only one {you} knew. The rest were strangers." }
T["chapter.gather"] = { "The Gathering", "A Party to Find", "Before {place}" }
T["chapter.home"] = { "The Way Home", "Out Again", "After the Last Fight" }
T["chapter.fire"] = { "By the Fire", "A Rest by the Fire", "The Fire" }
T["fire.sat"] = { "They stopped, and {who} sat down by a fire.", "A fire was lit, and {who} sat by it a while." }
T["fire.satAll"] = { "They stopped, and the party sat down by a fire.", "A fire was lit, and they all sat by it a while." }
T["end.strangersGo"] = { "Then the strangers went their own ways, one after another.", "One by one, the strangers went their own ways." }
T["end.stayed"] = { "{comp} and {you} stayed together.", "{comp} and {you} were the ones still together at the end.", "Only {comp} and {you} were left, as at the start." }
T["end.hardWon"] = { "It had not come cheap, but they had seen it through.", "It had cost them, but they had seen it to the end." }
T["end.delveCost"] = { "Not all of them had stayed on their feet, but every one of them made it to the end.", "They had been knocked down along the way, but none of them was left behind." }
T["end.delveClean"] = { "Nobody was lost along the way.", "They came out with nobody lost along the way." }
T["end.quiet"] = { "Behind them, {place} was quiet again.", "And {place} fell quiet behind them.", "{place} was left to its silence." }
T["end.together"] = { "{comp} and {you} left {place} together.", "{comp} and {you} came up out of {place} side by side." }
T["end.getUp"] = { "The road through {place} was not finished yet.", "But the road through {place} was only paused, not over." }
T["end.brief"] = { "This was a short one in {place}.", "They did not stay long in {place}.", "It was a brief visit to {place}." }
-- (1.3) the same for one traveller: no "they" of a party
T["end.briefSolo"] = { "This was a short one in {place}.", "The stay in {place} was a short one.", "It was a brief visit to {place}." }
T["end.little"] = { "Too little happened for a longer tale.", "Not much more happened that day.", "And that was all, this time." }

-- =========================================================
-- People (0.8.3). {O} is the book's owner (the one who recorded it) and
-- {oshe} {oher} {ohim} {oself} their words; {him} {he} {his} {first} are
-- the friend's. A family or a relationship with no line of its own falls
-- back to the plain line; every bank is meant to grow.
-- In character these read the same: no game terms in any of them.
-- =========================================================
-- 1.1.0: what two people are to each other, by the tag the owner gave
-- (Companions book: Friend, Rival, Guild, Kin); and a light callback
T["who.tier.friend"] = { "{name} was a friend, and {O} was glad to have {him} there.", "{O} had a friend along: {name}." }
T["who.tier.rival"] = { "{name} had come too, which {O} took as a challenge.", "{O} and {name} kept one eye on each other, as they always did." }
T["who.tier.guild"] = { "{name} wore the same colours as {O}.", "{name} was one of {ohis} own guild." }
T["who.tier.kin"] = { "{name} was family, and that was that.", "{O} had {ohis} own kin beside {ohim}: {name}." }
-- 1.1.0 (companions copy, section 6; two pages copy 7.1-7.2): a lead-in
-- before a friend's moment, by what the two are to each other; at most
-- one a book, never on a fall or a mistake. The stranger's rows say only
-- what the log knows: that the OWNER had not known them.
T["who.tier.stranger"] = { "{O} had not known {name} before that day.", "{name} was a stranger to {O} when they set out." }
T["who.tier.companion"] = { "{name} had walked with {O} before.", "{O} knew {name} from other roads." }
T["beat.tier.stranger"] = { "For someone {O} had only just met,", "Stranger or not," }
T["beat.tier.companion"] = { "As {O} had come to expect,", "True to form," }
T["beat.tier.friend"] = { "{O} knew {him} too well to be surprised:", "It was just like {him}:" }
T["beat.tier.rival"] = { "{O} would never say so aloud, but" }
T["beat.tier.guild"] = { "The guild would hear of it later:", "As one of {ohis} own guild would," }
T["beat.tier.kin"] = { "It ran in the family:", "Kin know each other's ways:" }
T["who.callback"] = { "{name} was beside {O} once again.", "It was not the first road {O} and {name} had shared." }
T["who.callback.last"] = { "{name} was beside {O} once again.", "{O} and {name} had last walked together in {last}.", "It was not the first road {O} and {name} had shared." }
-- who they are, the first time the book meets them (one detail at most)
T["who.rel"] = { "{name} was {ohis} {rel}.", "{O} knew {name} well: {he} was {ohis} {rel}." }
T["who.relOpen"] = { "{O} had come with {name}, {ohis} {rel}.", "{name}, {ohis} {rel}, had come along." }
-- the relationship in its own words (reads anywhere in the tale)
T["who.lens.childhood"] = { "{O} and {name} had grown up together.", "{O} had known {name} since they were children.", "{name} and {O} went back a long way, to when they were children." }
T["who.lens.best"] = { "{name} was {ohis} best friend.", "Nobody knew {O} better than {name} did." }
T["who.lens.partner"] = { "{O} never went far without {name}.", "{name} was never far from {O}'s side." }
T["who.lens.rival"] = { "{O} and {name} had a rivalry of their own.", "{O} would never admit {name} was any good." }
T["who.lens.mentor"] = { "{name} had taught {O} much of what {oshe} knew." }
T["who.lens.student"] = { "{O} had been teaching {name}." }
T["who.lens.guild"] = { "{name} was from {ohis} guild.", "{O} knew {name} from the guild." }
T["who.title"] = { "{name} went by {title}.", "{name}, {title}, was with them." }
T["who.epithet"] = "{name}, {epithet}, was with them."
T["who.metToday"] = { "{O} had met {name} only that day.", "{name} was new: {oshe} had met {him} only that day." }
T["who.metTodayLooks"] = { "{O} had met {name}, {looks}, only that day.", "{name}, {looks}, was new: {oshe} had met {him} only that day." }
T["who.metAt"] = { "{O} had first met {name} in {place}.", "{O} and {name} had first met in {place}." }
T["who.runs"] = { "It was the {nth} time {O} and {name} had gone into a dungeon together.", "{O} and {name} had done this {times} before." }
T["who.runsWorld"] = { "It was not the first time {O} and {name} had travelled together.", "{O} and {name} had shared the road before." }
T["who.again"] = { "It was not {ohis} first time in {place}.", "{O} had been to {place} before." }
T["who.againWith"] = { "{O} and {name} had been to {place} together before.", "It was not the first time {O} and {name} had seen {place}." }
T["who.looks"] = "{race} {class}"

-- a beat after a moment that fits who someone is: the owner's reaction,
-- the relationship as the lens, and the trait
T["beat.react.wild"] = { "{O} bit back a smile", "{O} shook {ohis} head" }
T["beat.react.joker"] = { "{O} grinned", "{O} laughed despite {oself}" }
T["beat.react.caring"] = { "{O} was glad of {him}", "{O} was grateful" }
T["beat.react.grumpy"] = { "{O} let it pass", "{O} only sighed" }
T["beat.react.clever"] = { "{O} nodded", "{O} listened" }
T["beat.react.shy"] = { "{O} smiled", "{O} smiled to {oself}" }
T["beat.react.brave"] = { "{O} was not surprised", "{O} would have expected nothing less" }
T["beat.react.scatter"] = { "{O} bit back a smile", "{O} sighed" }
T["beat.react.lost"] = { "{O} bit back a smile", "{O} shook {ohis} head" }
T["beat.react.greedy"] = { "{O} rolled {ohis} eyes", "{O} shook {ohis} head" }
T["beat.react.cheerful"] = { "{O} smiled", "{O} could not help smiling" }
T["beat.react.leader"] = { "{O} let {him} lead", "{O} followed, as always" }
T["beat.react.charmer"] = { "{O} rolled {ohis} eyes", "{O} hid a smile" }
T["beat.react.devout"] = { "{O} nodded", "{O} said nothing" }
T["beat.react.lazy"] = { "{O} sighed", "{O} only shook {ohis} head" }
T["beat.react"] = "{O} smiled"
T["beat.react.fall"] = { "{O} shook {ohis} head", "{O} sighed" }
T["beat.lens.childhood"] = { "{oshe} had known {him} since they were children", "they had grown up together" }
T["beat.lens.best"] = { "{he} was {ohis} best friend", "nobody knew {him} better than {oshe} did" }
T["beat.lens.partner"] = { "{oshe} knew {him} better than anyone", "{oshe} loved {him} for it" }
T["beat.lens.family"] = { "they were family, after all", "{oshe} knew {his} ways; they were family" }
T["beat.lens.mentor"] = { "{he} had taught {ohim} a great deal", "{oshe} had learned from {him}" }
T["beat.lens.student"] = { "{oshe} had taught {him} better", "{oshe} had been teaching {him}" }
T["beat.lens.rival"] = { "{oshe} would never tell {him} so", "not that {oshe} would ever admit it" }
T["beat.lens.guild"] = { "{oshe} knew {him} from the guild", "the guild knew {him} well" }
T["beat.lens.comrade"] = { "they had been through worse together", "{oshe} had fought beside {him} before" }
T["beat.lens.friend"] = { "{oshe} knew {him} well", "{oshe} had known {him} a while" }
T["beat.lens.new"] = { "{oshe} had only just met {him}", "{he} was still new to {ohim}" }
T["beat.trait.wild"] = { "it was just like {him}", "{he} had always been a little wild" }
T["beat.trait.joker"] = { "{he} never could let a joke go", "that was {first} all over" }
T["beat.trait.caring"] = { "{he} always looked after the others", "that was {first} all over" }
T["beat.trait.grumpy"] = { "{he} was always like this", "that was {first} all over" }
T["beat.trait.clever"] = { "{he} usually knew best", "that was {first} all over" }
T["beat.trait.shy"] = { "it was more than {he} usually said", "that was {first} all over" }
T["beat.trait.brave"] = { "{he} never held back", "that was {first} all over" }
T["beat.trait.scatter"] = { "it was just like {him}", "{he} never did remember everything" }
T["beat.trait.lost"] = { "{he} had never had a sense of direction", "it was just like {him}" }
T["beat.trait.greedy"] = { "{he} never missed a chance at a bargain", "that was {first} all over" }
T["beat.trait.cheerful"] = { "{he} always found the bright side", "that was {first} all over" }
T["beat.trait.leader"] = { "{he} was always the first to lead the way", "{he} never waited for anyone else to decide" }
T["beat.trait.charmer"] = { "{he} always had a way with words", "that was {first} all over" }
T["beat.trait.devout"] = { "{his} faith was never far from {his} mind", "that was {first} all over" }
T["beat.trait.lazy"] = { "{he} never hurried for anything", "it was just like {him}" }
T["beat.trait"] = "it was just like {him}"
-- 1.0: a companion introduced by what the player wrote they are like
-- (any language the lexicon knows: "yozma" reads as "leader"), told in
-- the book's own words: "Bramwell, always the first to lead the way,"
T["appos.trait.wild"] = { "never one to stop and think", "as wild as ever" }
T["appos.trait.joker"] = { "never short of a joke", "always ready with a jest" }
T["appos.trait.caring"] = { "always looking after the others", "the one who kept an eye on everyone" }
T["appos.trait.grumpy"] = { "grumbling as usual", "never one for smiles" }
T["appos.trait.clever"] = { "the cleverest of them", "who usually knew best" }
T["appos.trait.shy"] = { "quiet as ever", "a person of few words" }
T["appos.trait.brave"] = { "never one to back down", "as fearless as ever" }
T["appos.trait.scatter"] = { "a little lost in thought as ever", "forgetful as ever" }
T["appos.trait.lost"] = { "who could get lost anywhere", "never sure of the way" }
T["appos.trait.greedy"] = { "with an eye for anything shiny", "never one to miss a bargain" }
T["appos.trait.cheerful"] = { "cheerful as ever", "always the bright one" }
T["appos.trait.leader"] = { "always the first to lead the way", "the one who always took the lead" }
T["appos.trait.charmer"] = { "charming as ever", "never short of a fine word" }
T["appos.trait.devout"] = { "faithful as ever", "whose faith never wavered" }
T["appos.trait.lazy"] = { "in no hurry, as ever", "never one to rush" }
-- {react}: {lens}, and {trait}. / {react}: {trait}.
T["beat.withLens"] = "{react}: {lens}, and {trait}."
T["beat.plain"] = "{react}: {trait}."
-- what earlier runs together show: "it was not the first time"
T["beat.habit.askway"] = { "It was not the first time: in {place}, too, {he} had asked the way.", "{He} had asked the way in {place} too." }
T["beat.habit.mana"] = { "It was not the first time: in {place}, too, {he} had run dry.", "{He} had run dry in {place} too." }
T["beat.habit.forgot"] = { "It was not the first time: in {place}, too, {he} had forgotten something.", "In {place}, too, {he} had forgotten something." }
T["beat.habit.firstfall"] = { "It was not the first time: in {place}, too, {he} had been the first to fall.", "In {place}, too, {he} had been the first to fall." }
T["beat.habit.joke"] = { "{He} had made them laugh in {place} too.", "It was not the first time: in {place}, too, {he} had made them laugh." }

-- a companion's tone colours how they talk (with no other cue in the line)
T["verb.tone.joker"] = { "teased", "said with a grin" }
T["verb.tone.caring"] = { "said warmly", "said gently" }
T["verb.tone.grumpy"] = { "grumbled", "muttered" }
T["verb.tone.shy"] = { "said quietly", "murmured" }
T["verb.tone.clever"] = { "pointed out", "observed" }
T["verb.tone.brave"] = { "declared", "said firmly" }
T["verb.tone.wild"] = { "blurted out", "burst out" }
T["verb.tone.cheerful"] = { "said brightly", "chirped" }

-- your own journal, at the end of your own copy of the book
T["journal.chapter"] = "From {who}'s Journal"

-- titles, covers, chapters
T["title.gem"] = "{gem}"
T["title.boss"] = { "The Fall of {foe}", "Against {foe}", "{foe}" }
T["title.dungeon"] = { "Into {place}", "Through {place}", "A Run of {place}" }
T["title.world"] = { "On the Road in {place}", "A Day in {place}", "Across {place}" }
T["title.quests"] = { "A Day's Work in {place}", "The Tasks of {place}" }
T["title.talk"] = { "An Evening in {place}", "What Was Said in {place}" }
-- 1.0: a second book of a place another book already has the title of
-- (BookTitles.lua tries these, then "<title>, Again")
T["title.again"] = { "Back to {place}", "{place} Once More", "Again into {place}", "{place}{when}", "With {friend} in {place}" }
T["title.when.dawn"] = " at Dawn"
T["title.when.day"] = " by Day"
T["title.when.dusk"] = " at Dusk"
T["title.when.night"] = " by Night"
T["cover.party"] = { "{n} friends in {place}.", "{n} friends, one run of {place}." }
-- (1.0: friends and the strangers they found)
T["cover.mixed"] = { "{friends} and {k} strangers in {place}.", "{friends}, {k} strangers, one run of {place}." }
-- (1.0: a small party in the open world, by what they are: "A mage, a
-- warrior and a paladin in Dun Morogh.")
T["cover.classes"] = { "{classes} in {place}.", "{classes}, one road in {place}." }
T["cover.solo"] = { "{who} in {place}.", "{who}, alone in {place}." }
T["cover.world"] = { "A day on the road in {place}.", "{who} in {place}." }
-- 1.0 (A25): the back cover names the party as one, the place with its
-- line, then whoever had the run's big moment; the author only where
-- the moment was theirs (or when they went alone)
T["back.intro"] = { "{n} travellers went into {place}.", "{n} friends went down into {place}." }
T["back.introMixed"] = { "{friends} and {k} strangers went into {place}.", "{friends} took {k} strangers down into {place}." }
T["back.introSolo"] = { "Alone, {who} went into {place}.", "{who} went alone into {place}." }
T["back.introWorld"] = { "{party} spent a day in {place}.", "{party} were on the road in {place}." }
T["back.introWorldSolo"] = { "{who} was on the road in {place}." }
T["back.gemFight"] = "In the middle of a fight, {who} {verb} \"{gem}\"{tail}."
T["back.gemBefore"] = "Just before it all went wrong, {who} {verb} \"{gem}\"{tail}."
T["back.gemAfter"] = "After the fall, {who} {verb} \"{gem}\"{tail}."
T["back.gemLaugh"] = "{who} {verb} \"{gem}\"{tail}."
T["back.gemTail"] = ", and {who} laughed"
T["back.alone"] = { "It nearly ended them all: only {who} was still standing.", "Once, only {who} was left standing." }
T["back.saved"] = { "{by} pulled {who} back from the brink.", "{who} was all but lost when {by} pulled {him} back." }
T["back.bosses"] = { "{n} of its great foes fell.", "{n} great foes fell before them." }
T["back.boss"] = "{foe} fell."
T["back.wipes"] = { "All of them fell {times}, and talked about why.", "The whole party went down {times}." }
T["back.noDeaths"] = "Nobody died."
-- (the one who said it is always named, and only a line with its setup
-- goes on a back cover: back.gemFight and the others above)
T["back.quests"] = "It was a day of errands."
-- 1.0: the turn of an errand, in the world's words, as the teaser
T["back.teaser"] = { "\"{words}\" {who} said.", "\"{words}\" said {who}." }
T["back.levels"] = { "{who} came home stronger than {she} set out.", "{who} came back stronger than {she} left." }
T["chapter.first"] = { "Into {place}", "The Way In" }
T["chapter.boss"] = "{foe}"
T["chapter.wipe"] = { "When All Fell", "Where It Went Wrong" }
T["chapter.fall"] = "{who} Falls"
T["chapter.end"] = { "The Way Out", "The Last of It" }
-- 1.0: the open world has no way out
T["chapter.endWorld"] = { "The Day's End", "Before Nightfall", "The Last of the Day" }
T["chapter.errand"] = "For {giver}"
T["chapter.on"] = { "Further In", "Deeper In" }
T["chapter.onWorld"] = { "Further On", "The Road Goes On", "Onward" }
T["chapter.place"] = "{place}"
T["chapter.talk"] = { "What Was Said", "Talk in {place}" }
-- 1.0 (A26): who someone is, in a few words, at their first moment in
-- the book ("Brenna Thistlemoor, a tauren shaman, laughed."). A known
-- companion is introduced from the Companions book (what you are to
-- each other, their title), a first meeting by how they look. Someone
-- the tale never shows at a sentence's start gets one line of their own
-- in the opening. In character these read the same.
T["intro.rel"] = "{owner}'s {rel}"
T["intro.withThem"] = { "{name}, {who}, was with them too.", "{name}, {who}, came along too." }
T["intro.was"] = "{name} was {who}."
T["intro.withThemAll"] = "With them were {list}."
T["intro.cast"] = "They were {list}."
-- 1.0 (A24): now and then a friend's own moment is felt from their side
-- (what they said and did is the fact; these only follow it, and since
-- 1.1.0 none of them tells a feeling or a thought that was not logged). {name} is
-- the friend, {he} {him} {his} {himself} their words.
T["pov.firstfall"] = { "From the ground, {name} could only watch the others fight on.", "{name} lay where {he} fell and watched the others finish it." }
T["pov.mana"] = { "{name} had nothing left to give, and needed a moment.", "{name} was spent, and needed a breath." }
T["label"] = "Told by the built-in writer, from what happened and what was said."

-- =========================================================
-- (1.3) The chronicler's own wordings of a 1.2.0 key, said only with the
-- chronicler on (pen.voice == 2, NarratorFalls.lua F.Wordings); the
-- 1.2.0 entries above stay as they are for every book with it off.
-- "went down" is retired with it on (a lord's fall and a friend's read
-- alike); a key whose every wording used it has its own here.
-- =========================================================
W.lines2 = {}
W.lines2["fall.first"] = { "in the fight against {foes}, {who} fell first", "in the fight against {foes}, {who} was the first to drop" }
W.lines2["fall.firstPlain"] = { "{who} fell first", "{who} was the first to drop" }
W.lines2["fall.one"] = { "{who} fell in the fight with {foes}.", "In the fight with {foes}, {who} fell." }
-- (the author, 13 Dec: "None of the others fell faster." read like a friend falling)
-- (pass 2e) the quickest "of the day" only where no logged fight, road fights included, was quicker
W.lines2["boss.fastest"] = { "Nothing else that day was over so fast.", "No fight that day ended sooner." }
W.lines2["boss.fastestLord"] = { "No other lord in there fell so fast.", "None of the other lords was over so quickly." }
W.lines2["mark.boss"] = { "{foe} fell.", "{foe} was beaten." }
-- (a new place can open a scene of Page 1: never a wording that leans on the sentence before)
W.lines2["act.place"] = { "{place} came next.", "From there the way led into {place}.", "Next on the way was {place}." }
-- (1.3, pass 2b) the cause someone saw, told as the fact first, so it can
-- follow the moment it explains (NarratorStitch.lua)
W.lines2["say.cause"] = { "{thing} had pulled in far more foes than they could handle, as {S} saw it begin.",
    "{thing} had brought too many foes down on them at once, by {S}'s telling." }
