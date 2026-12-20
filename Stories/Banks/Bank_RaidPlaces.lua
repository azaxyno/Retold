-- Retold - Banks/Bank_RaidPlaces.lua (1.1.0, raid writer)
-- What a great place is like, and what a lord of it is, for the raid
-- realizer (NarratorRaidRealize.lua, through pen.Bank). Data only, one
-- table per language. Two layers:
--
--  1. Any great place, known to the addon or not. These lines never say
--     whether there is a roof or a sky over it, stone or earth under it:
--     only how a band, a warband or a host looks going into it, that it
--     goes on, and that a lord holds a part of it. So a place nobody has
--     mapped still reads like somewhere.
--  2. The places the addon knows by name, at the level of the whole
--     place: what it is made of and what it has always been like. Never
--     a single room, never a lord's own hall.
--
-- A group is said only when every fact it needs is held:
--   arrive     the way in            deeper   an act after the first
--   last       the last act of three or more
--   band | warband | host    the size of the raid, as a word
--   "place:<key>"   the place by its name (lower case, no leading "the")
--   lord       a lord told in a paragraph of its own ({lord}, {Lord})
--   look       what the lord is, from BossWords.lua ({look}); a lord
--              with no row there gets the plain line instead
--   fell       the lord fell             between   it turned them back
--              more than once before the end
--   only       the place holds this one lord, met again
--   passed     lords that fell one after another, each at the first meeting
-- Rules for a line (those of Bank_Atmosphere.lua, and a raid's own):
--  * no weather, no moon, no stars, no hour of the day;
--  * no numbers, no count words, no game words;
--  * nobody is named but the lord, and a lord is never "he", "she" or
--    "it": the name again, or a sentence built around it;
--  * nothing a stranger did: the crowd is its word ({crowd}).
-- A new place is two more groups ("place.<key>.arrive", ".deeper"); a
-- lord's look is one row in BossWords.lua.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- ---- layer 1: any great place ----
    ["arrive.band"] = { need = { "arrive", "band" }, lines = {
        "The place had been made for more than a handful, and the band looked small going into it.",
        "A band is not many, and {place} did not make them look like more.",
        "For a while their own steps were the loudest thing in {place}.",
        "It was a large place to enter with so few." } },
    ["arrive.warband"] = { need = { "arrive", "warband" }, lines = {
        "A warband makes its own noise, and {place} took all of it and gave little back.",
        "There were enough of them to fill the way in from side to side.",
        "{place} had room for all of them, and for a good deal more besides.",
        "They went in close together, and the place swallowed the sound of them." } },
    ["arrive.host"] = { need = { "arrive", "host" }, lines = {
        "A host goes nowhere quietly, and the way into {place} was loud with them.",
        "There were so many that the last were still coming in when the first had stopped.",
        "Even so many did not fill {place}.",
        "The way in was crowded from edge to edge, and still the place seemed the larger." } },
    ["deeper"] = { need = { "deeper" }, lines = {
        "Further in, {place} was older and less kind.",
        "The way narrowed for a time, and then opened again on something larger.",
        "What lay further in had been left alone for a long time.",
        "Nothing in {place} had been made with visitors in mind, and further in it showed.",
        "Beyond that the place went on, and gave no sign of how far.",
        "The walls here were older than the ones near the door.",
        "Deeper in, {place} stopped pretending to be anything but hostile.",
        "The further they went, the less the place looked lived in." } },
    ["last"] = { need = { "last" }, lines = {
        "By then the way back was a long one.",
        "They were a long way in by then.",
        "What was left of {place} lay ahead, and there was less of it than there had been.",
        "Little of the place was still closed to them by then.",
        "They had come a long way from the door.",
        "The entrance was a memory by then.",
        "Not much of {place} was left to be walked." } },

    -- ---- a lord, mapped or not ----
    ["lord.plain"] = { need = { "lord" }, lines = {
        "The way gave out at {lord}.",
        "There was no going on while {lord} stood.",
        "{Lord} held that ground as though nothing had ever taken it.",
        "The way on ran through {lord}, and there was no other.",
        "{Lord} stood waiting ahead.",
        "Next in their path was {lord}.",
        "No road ran past {lord}.",
        "Beyond that threshold lay {lord}.",
        "The way forward led straight to {lord}." } },
    -- a lord the night kept no name for: no name, no verb to agree with one
    ["lord.nameless"] = { need = { "lord", "nameless" }, lines = {
        "At the far end of the hall, the fight waited.",
        "Whatever ruled that chamber held the floor ahead." } },
    ["lord.look"] = { need = { "lord", "look" }, lines = {
        "{Lord} was {look}.",
        "They had known before they came what {lord} was: {look}.",
        "What waited there was {lord}, {look}." } },
    ["lord.between"] = { need = { "lord", "between" }, lines = {
        "Between one meeting and the next they gathered where the last had left them, and went in again.",
        "Each time they came back to the same ground and began over.",
        "After each of those they stood a while, and then went back in." } },
    ["lord.fell"] = { need = { "lord", "fell" }, lines = {
        "When it was done, the noise took a while to leave the place.",
        "Then it was over, and the quiet came back all at once.",
        "Afterwards the place was quieter than it had been since they came.",
        "Where {lord} had stood there was only the way on." } },

    -- (a place of one lord, at a later meeting with it)
    ["lord.only"] = { need = { "lord", "only" }, lines = {
        "Everything in {place} led to the same ground, and to {lord} on it.",
        "There was nothing else in {place} to turn to: only {lord}, and the way out.",
        "The place had one thing in it that mattered, and they were standing before it again." } },
    -- (lords that fell one after another with no trouble)
    ["lords.passed"] = { need = { "passed" }, lines = {
        "The way was open behind each of them almost as soon as it had been barred.",
        "It was quick work, and {crowd} did not stop to look at it.",
        "None of them changed the pace of things.",
        "Each fell where it stood, and the way on was clear before the dust had settled." } },

    -- ---- layer 2: the places known by name ----
    ["place.mount hyjal.arrive"] = { need = { "place:mount hyjal", "arrive" }, lines = {
        "The mountain stood over everything else in that country, and its old trees grew thick along the way up.",
        "The way led up the mountain, under trees that had stood there since before anyone's telling.",
        "Hyjal's slopes were steep, and the trees on them were older than any road." } },
    ["place.mount hyjal.deeper"] = { need = { "place:mount hyjal", "deeper" }, lines = {
        "Higher up, the trees were larger still and the path between them narrower.",
        "The climb did not ease, and the summit stayed ahead of them.",
        "The mountain went on rising, and the old wood on it went on with it." } },
    ["place.barrow deeps.arrive"] = { need = { "place:barrow deeps", "arrive" }, lines = {
        "The barrows went down into the earth, and old roots ran along their walls.",
        "Down there the walls were earth and root, and the light did not reach far.",
        "The Deeps lay far under the ground, and every passage in them led down." } },
    ["place.barrow deeps.deeper"] = { need = { "place:barrow deeps", "deeper" }, lines = {
        "Lower down the roots were thicker and the passages older.",
        "The deeper barrows had been shut for a long time, and the air in them was close.",
        "The way went on down, and the earth closed in around it." } },
    ["place.onyxia's lair.arrive"] = { need = { "place:onyxia's lair", "arrive" }, lines = {
        "The lair was a cave of black rock, and it was hot long before its end.",
        "The cave ran back under the marsh, and the heat in it grew with every turn.",
        "Old bones lay along the way in, and the rock was warm underfoot." } },
    ["place.onyxia's lair.deeper"] = { need = { "place:onyxia's lair", "deeper" }, lines = {
        "Further in, the rock glowed where the fire ran under it.",
        "The heat did not let up, and the cave only grew wider.",
        "The dragon's eggs lay in the side caves, more of them than anyone cared to count." } },
}

ns.NARRATOR_BANKS.raidplace = { enUS = enUS }
