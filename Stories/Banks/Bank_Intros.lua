-- Retold - Banks/Bank_Intros.lua (1.2)
-- How a familiar companion is introduced in a book: one wording a
-- companion, from different facts (where they first met, where they last
-- walked together, what the owner tagged them, how the person is by
-- nature, how many roads they shared). appos.* follows the name between
-- commas; intro.* stands alone as a sentence. Every group needs exactly
-- one fact (ns.BankLines, BankPick.lua); the picker (Pe.Known in
-- NarratorPeople.lua) chooses the fact from the run's own seed and keeps
-- two companions of one book from sharing a template or a place.
-- Nothing the player wrote is printed: the nature words belong to the
-- seven archetypes only. No numbers, no game words, ASCII.
local _, ns = ...
ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}
ns.NARRATOR_BANKS.intros = ns.NARRATOR_BANKS.intros or {}

local function Group(need, lines) return { need = { need }, lines = lines } end
local B = {}
ns.NARRATOR_BANKS.intros.enUS = B
B["appos.met"] = Group("met", {
    "whom {owner} had first met in {place}",
    "met by {owner} in {place}",
    "who went back with {owner} to {place}",
    "known to {owner} since the days in {place}", })
B["intro.met"] = Group("met", {
    "{owner} had first met {name} in {place}.",
    "{name} and {owner} went way back, to the first time they met in {place}.",
    "It was in {place} that {owner} first met {name}.",
    "{owner} had known {name} since {place}.", })
B["appos.last"] = Group("last", {
    "who had last stood beside {owner} in {place}",
    "last seen at {owner}'s side in {place}",
    "whom {owner} had last walked with in {place}",
    "who had walked with {owner} through {place} before", })
B["intro.last"] = Group("last", {
    "{name} had last stood beside {owner} in {place}.",
    "The last road {owner} and {name} shared had run through {place}.",
    "{owner} had last walked with {name} in {place}.",
    "{name} and {owner} had last been together in {place}.", })
B["appos.before"] = Group("before", {
    "who had travelled with {owner} before",
    "no stranger to {owner}",
    "who had shared a road with {owner} already", })
B["intro.before"] = Group("before", {
    "{name} had travelled with {owner} before.",
    "{name} was no stranger to {owner}.",
    "{owner} and {name} had shared a road already.", })
B["appos.many"] = Group("many", {
    "who had shared many a road with {owner}",
    "no stranger at {owner}'s side",
    "an old companion of {owner}'s road",
    "who had walked beside {owner} many times", })
B["intro.many"] = Group("many", {
    "{name} had shared many a road with {owner}.",
    "{name} was no stranger at {owner}'s side.",
    "{owner} and {name} had walked together many times.",
    "The road had thrown {owner} and {name} together again and again.", })
B["appos.comp"] = Group("comp", {
    "one of {owner}'s own companions",
    "a companion of {owner}'s",
    "kept among {owner}'s companions", })
B["intro.comp"] = Group("comp", {
    "{name} was one of {owner}'s own companions.",
    "{owner} counted {name} a companion.",
    "{name} had a place among {owner}'s companions.", })
B["appos.tag.kin"] = Group("tagkin", {
    "family to {owner}",
    "one of {owner}'s own kin",
    "kin of {owner}'s, and treated as such", })
B["intro.tag.kin"] = Group("tagkin", {
    "{name} was kin to {owner}.",
    "{name} was family to {owner}, whatever else they were.",
    "{owner} counted {name} among the family.", })
B["appos.tag.friend"] = Group("tagfriend", {
    "a friend of {owner}'s",
    "one of {owner}'s friends",
    "a friend to {owner} from before this road", })
B["intro.tag.friend"] = Group("tagfriend", {
    "{name} was a friend of {owner}'s.",
    "{owner} counted {name} a friend.",
    "{name} was one of {owner}'s friends.", })
B["appos.tag.rival"] = Group("tagrival", {
    "a rival of {owner}'s",
    "who had always been {owner}'s rival",
    "{owner}'s old rival, and a welcome one", })
B["intro.tag.rival"] = Group("tagrival", {
    "{name} was a rival of {owner}'s.",
    "{owner} and {name} had always been rivals.",
    "{name} stood as {owner}'s rival, and the road had made room for it.", })
B["appos.tag.guild"] = Group("tagguild", {
    "of {owner}'s own guild",
    "a guildmate of {owner}'s",
    "who carried the same guild's name as {owner}", })
B["intro.tag.guild"] = Group("tagguild", {
    "{name} was of {owner}'s own guild.",
    "{name} was a guildmate of {owner}'s.",
    "{owner} and {name} belonged to the same guild.", })
B["appos.trait.reckless"] = Group("traitreckless", {
    "who never stopped to count the cost",
    "always the first to rush in",
    "who took chances as other people take breath",
    "forever running at the thing in front of them", })
B["intro.trait.reckless"] = Group("traitreckless", {
    "{name} was one who rushed in first and thought afterwards.",
    "{name} never stopped to weigh a risk.",
    "{name} took chances and called it a plan.", })
B["appos.trait.stoic"] = Group("traitstoic", {
    "who bore everything without complaint",
    "a calm and steady presence",
    "who gave nothing away and asked for nothing",
    "unshaken as ever", })
B["intro.trait.stoic"] = Group("traitstoic", {
    "{name} bore whatever came without a word.",
    "{name} was steady, and said little about it.",
    "Little ever seemed to shake {name}.", })
B["appos.trait.jester"] = Group("traitjester", {
    "who never missed a chance for a joke",
    "always ready with something to laugh at",
    "the one who kept the mood light",
    "who could find a joke in nearly anything", })
B["intro.trait.jester"] = Group("traitjester", {
    "{name} could find a joke in nearly anything.",
    "{name} kept the mood light, as ever.",
    "There was always a quip waiting in {name}.", })
B["appos.trait.protective"] = Group("traitprotective", {
    "who watched over the others",
    "always standing between the party and trouble",
    "the one who looked after everyone else first",
    "who never let a friend walk alone", })
B["intro.trait.protective"] = Group("traitprotective", {
    "{name} watched over the rest before watching over anyone else.",
    "{name} stood between the others and whatever came.",
    "{name} never let a friend walk alone.", })
B["appos.trait.cautious"] = Group("traitcautious", {
    "who looked twice before every step",
    "never one to rush a decision",
    "who checked the way before anyone moved",
    "careful in everything", })
B["intro.trait.cautious"] = Group("traitcautious", {
    "{name} looked twice before taking any step.",
    "{name} checked the way before anyone else moved.",
    "{name} was careful, and made the others careful too.", })
B["appos.trait.fierce"] = Group("traitfierce", {
    "who fought as if the fight were personal",
    "fearsome when it came to blows",
    "a hard hitter with a harder look",
    "who gave no ground", })
B["intro.trait.fierce"] = Group("traitfierce", {
    "{name} fought as if every fight were personal.",
    "{name} gave no ground to anyone.",
    "There was a fierceness in {name} that the others knew well.", })
B["appos.trait.eccentric"] = Group("traiteccentric", {
    "who did things nobody else would think of",
    "a law unto themself",
    "who was never quite predictable",
    "odd in the ways the party had come to expect", })
B["intro.trait.eccentric"] = Group("traiteccentric", {
    "{name} did things nobody else would have thought of.",
    "{name} was never quite predictable.",
    "The party had long stopped trying to guess what {name} would do.", })
