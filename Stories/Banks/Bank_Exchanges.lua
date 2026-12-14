-- Retold - Banks/Bank_Exchanges.lua (1.1.0, writer overhaul phase 4)
-- How talk between friends is told when the narrator tells it in its
-- own words, and how a chant or a line in another tongue is led in.
-- Data only, one table per language; picked through pen.Bank (Run-ID
-- seed, cooldown ring).
--
-- Every group declares what it needs (`need`); Exchanges.Facts reads
-- those facts from the exchange as NarratorExchanges.lua understood it:
--   "intent:<x>"   dispute, strategy, panic, banter, celebration,
--                  lore_rp, route_debate or discussion (a label is only
--                  given above the confidence bar; "dispute" only for
--                  blame from two voices with nothing playful in it)
--   "friction"     hard words between two voices, whatever the tone
--   "pace"         the lines were about how fast to go
--   "after:wipe" "after:death" "after:bosskill" "after:fight" "after:loot"
--                  the nearest thing that happened came just before it
--   "before:boss"  a boss fight began within three minutes after it
--   "road"         the open world
--   "cheer"        a chant or battle cry     "tongue"   another tongue
--   "sameTongue"   an answer in the tongue just spoken
--   "inFight"      said while a fight was on
-- Rules for a line: who talked and what kind of talk it was, nothing of
-- what was said (the quote, when there is one, is the speaker's own);
-- no mood nobody logged; "argued" only under "intent:dispute".
-- Slots: {who} the voices, {S} the speaker, {foe} the boss just down,
-- {lang} the tongue, {a} {z} around the words that open the real lines
-- on the short tale's page (NarratorCards.lua).
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- hard words, grounded: who, over what when the lines say so
    ["friction"] = { need = { "friction" }, lines = {
        "{who} {a}had words{z}{topic}.", "{who} {a}did not see eye to eye{z}{topic}, and said so.", "There were {a}sharp words{z} between {who}{topic}." } },
    ["friction.pace"] = { need = { "friction", "pace" }, lines = {
        "{who} {a}had words{z} over the pace of it.", "{who} {a}had it out{z} about how fast to go.",
        "{who} {a}fell out{z} over the fights, and how fast to take them." } },
    ["dispute"] = { need = { "intent:dispute" }, lines = {
        "{who} {a}argued{z}{topic}.", "{who} {a}fell to arguing{z}{topic}.", "It came to {a}an argument{z} between {who}{topic}." } },
    -- where it fell
    ["lead.after:bosskill"] = { need = { "after:bosskill" }, lines = { "With {foe} down, ", "Once {foe} was down, " } },
    ["lead.after:wipe"] = { need = { "after:wipe" }, lines = { "After the fall, ", "When they were on their feet again, " } },
    ["lead.before:boss"] = { need = { "before:boss" }, lines = { "Before the next fight, ", "With the next fight ahead of them, " } },
    ["lead.road"] = { need = { "road" }, lines = { "On the road, ", "Somewhere along the way, " } },

    -- other talk, one plain sentence
    ["strategy"] = { need = { "intent:strategy" }, lines = {
        "{who} {a}talked over{z} how to go about the fighting.", "{who} {a}put their heads together{z} over the fights ahead.", "There was {a}talk of how to fight{z}, between {who}." } },
    -- (phase 6: a warning given just before a lord's fight)
    ["strategy.before:boss"] = { need = { "intent:strategy", "before:boss" }, lines = {
        "{who} {a}went over{z} what to watch for in the fight ahead.", "Before the next fight {who} {a}talked through{z} what to look out for.",
        "{who} {a}had a word{z} about the fight that was coming, and what to keep clear of." } },
    ["strategy.after:wipe"] = { need = { "intent:strategy", "after:wipe" }, lines = {
        "After the fall {who} {a}talked over{z} how to do it better.", "On their feet again, {who} {a}went over{z} how to take it this time." } },
    ["route_debate"] = { need = { "intent:route_debate" }, lines = {
        "{who} {a}could not agree{z} at once on the way.", "{who} {a}talked over{z} which way to go.", "There was {a}some back and forth{z} between {who} about the way." } },
    ["panic"] = { need = { "intent:panic" }, lines = {
        "For a moment it was {a}all shouting{z}.", "{who} {a}called out{z} over one another.", "There were {a}shouts for help{z} in the middle of the fight." } },
    ["celebration"] = { need = { "intent:celebration" }, lines = {
        "{who} {a}were pleased{z} with how it had gone, and said so.", "There were {a}glad words{z} from {who}.", "{who} {a}had a good word{z} for it." } },
    ["celebration.after:loot"] = { need = { "intent:celebration", "after:loot" }, lines = {
        "{who} {a}were pleased{z} with what the fight had left them.", "{who} {a}looked over the spoils{z}, and were glad of them." } },
    ["celebration.after:bosskill"] = { need = { "intent:celebration", "after:bosskill" }, lines = {
        "With {foe} down, {who} {a}cheered{z}.", "{foe} was down, and {who} {a}let everyone hear it{z}." } },
    ["banter"] = { need = { "intent:banter" }, lines = {
        "{who} {a}traded jokes{z} on the way.", "{who} {a}joked{z} as they went.", "There was {a}joking{z} between {who}." } },
    ["lore_rp"] = { need = { "intent:lore_rp" }, lines = {
        "{who} {a}spoke as themselves{z} for a while.", "{who} {a}fell to talking{z}, each in their own voice." } },
    ["discussion"] = { need = { "intent:discussion" }, lines = {
        "{who} {a}talked{z} for a while.", "{who} {a}talked it over{z}.", "There was {a}some talk{z} between {who}." } },
    ["discussion.after:wipe"] = { need = { "intent:discussion", "after:wipe" }, lines = {
        "After the fall {who} {a}talked it over{z}.", "On their feet again, {who} {a}talked over{z} what had happened." } },

    -- (1.1.0) what one voice kept doing through the run: who it was and
    -- what they kept doing, never a number
    ["voice.leading"] = { need = { "voice:leading" }, lines = {
        "{S} gave most of the orders, and the rest of them followed.", "It was {S} who called the shots, again and again.",
        "{S} did the calling through the run, and the party went as it was called." } },
    ["voice.lost"] = { need = { "voice:lost" }, lines = {
        "{S} had to ask the way more than once.", "More than once {S} lost the way, and asked it again." } },
    ["voice.hurrying"] = { need = { "voice:hurrying" }, lines = {
        "{S} kept pressing the others to go faster.", "{S} wanted it quicker, and said so more than once." } },
    ["voice.mana"] = { need = { "voice:mana" }, lines = {
        "{S} ran short of mana more than once, and said so.", "More than once {S} had to call for a pause to drink." } },
    -- (1.1.0) the player's own way back after a wipe, from the places the recorder logged
    -- (1.2: "long" only when it took long; "their" only when the fall took
    -- every one of them and nobody was raised before they were in again:
    -- they woke in {first}, the first outer place, and came back by {place})
    ["wayback"] = { need = { "wayback" }, lines = {
        "{S} went back round by {place}.", "{S} made the way back by {place}.",
        "The way back for {S} led round by {place}." } },
    ["wayback.long"] = { need = { "wayback", "wayback:long" }, lines = {
        "{S} went back the long way round, by {place}.", "{S} walked the long way back, by {place}." } },
    ["wayback.their"] = { need = { "wayback", "wayback:their" }, lines = {
        "Their spirits woke in {first}, and the walk back led by {place}.",
        "They woke as spirits in {first}, and walked back by {place}." } },
    ["wayback.their.long"] = { need = { "wayback", "wayback:their", "wayback:long" }, lines = {
        "Their spirits woke in {first}, and the walk back was long.",
        "They woke as spirits in {first}, and it was a long walk back by {place}." } },

    -- a chant or a battle cry: the lead of the quote
    ["cheer"] = { need = { "cheer" }, lines = {
        "{S} sang out:", "{S} struck up a chant:", "{S} raised a battle song:", "{S} chanted:", "{S} gave the party a song:" } },
    ["cheer.before:boss"] = { need = { "cheer", "before:boss" }, lines = {
        "With the fight ahead, {S} struck up a chant:", "{S} sang them into it:", "Before they went in, {S} raised a battle song:" } },
    ["cheer.after:bosskill"] = { need = { "cheer", "after:bosskill" }, lines = {
        "{S} crowed over it:", "With that done, {S} sang out:", "{S} had a song for the kill:" } },
    ["cheer.road"] = { need = { "cheer", "road" }, lines = {
        "On the road {S} struck up a chant:", "{S} sang out as they went:", "{S} had a marching song:" } },

    -- another tongue
    ["tongue"] = { need = { "tongue" }, lines = {
        "{S} said it in {lang}:", "{S} switched to {lang}:", "{S} dropped into {lang}:", "{S} had {lang} for it:" } },
    ["tongue.inFight"] = { need = { "tongue", "inFight" }, lines = {
        "In the thick of a fight, {S} switched to {lang}:", "With foes all around, {S} said it in {lang}:", "Mid-fight, {S} dropped into {lang}:" } },
    ["tongue.sameTongue"] = { need = { "tongue", "sameTongue" }, lines = {
        "{S} answered in {lang} too:", "{S} answered in the same tongue:", "{S} gave it back in {lang}:", "{S} had some {lang} of {his} own:" } },
}

local Exchanges = { enUS = enUS }
ns.NARRATOR_BANKS.exchanges = Exchanges

Exchanges.BEFORE_BOSS = 180     -- seconds: a boss fight this soon after the talk
Exchanges.AFTER = 45            -- seconds: what happened just before the talk

-- The facts of an exchange, for pen.Bank. `engages`: the run's boss
-- pulls and kills in time order ({ t = ... } each), world: the open road.
function Exchanges.Facts(ex, world, bossTimes)
    local f = {}
    if not ex then return f end
    f["intent:" .. tostring(ex.intent or "discussion")] = true
    if ex.friction then f.friction = true end
    if ex.topic == "pace" then f.pace = true end
    local tr = ex.trigger
    if tr and tr.e and tr.e.t and tr.e.t <= ex.t and (tr.dt or 0) <= Exchanges.AFTER then f["after:" .. tr.kind] = true end
    for _, t in ipairs(bossTimes or {}) do
        if t >= (ex.tEnd or ex.t) and t - (ex.tEnd or ex.t) <= Exchanges.BEFORE_BOSS then f["before:boss"] = true end
    end
    if world then f.road = true end
    return f
end

-- The facts of one line that is quoted for its own sake (a chant, a
-- line in another tongue): what it is and where it fell
function Exchanges.LineFacts(u, read)
    local f = {}
    if u.cheer then f.cheer = true end
    if u.tongue then f.tongue = true end
    if read and read.world then f.road = true end
    local H = read and read.happened or {}
    local t = u.tEnd or u.t
    for _, e in ipairs(H.engages or {}) do
        if e.t >= t and e.t - t <= Exchanges.BEFORE_BOSS then f["before:boss"] = true end
    end
    for _, k in ipairs(H.kills or {}) do
        if k.t <= u.t and u.t - k.t <= Exchanges.AFTER then f["after:bosskill"] = true end
    end
    return f
end
