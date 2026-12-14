-- Retold - Banks/Bank_Told.lua (1.2)
-- Tier 1 of the two tiers of chat (NarratorTier1.lua): routine talk the
-- narrator tells in its own fixed words. Data only, one table per
-- language, picked through pen.Bank (Run-ID seed, cooldown ring).
-- Rules for a line: it says what was SAID or ASKED, in verbs of speech or
-- plain fact, never a feeling or a thought nobody logged; it holds none
-- of the words the player typed; it has no number and no game word (it
-- says "a moment to drink", "a blessing"); its only slots are names:
-- {S} the speaker, {a} {z} around the words that open the line's talk
-- card on Page 1 (NarratorCards.lua). Every group names the one fact it
-- needs: "t1:<situation>".
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    ["mana"] = { need = { "t1:mana" }, lines = {
        "{S} {a}called for a moment to drink{z}.", "{S} {a}was spent, and called for a moment to drink{z}.",
        "{S} {a}asked for a pause to drink{z}." } },
    -- (1.3, pass 2c) the chronicler only: said in the middle of a fight. A talk line
    -- can open a paragraph, so it names "the fight" and never leans on "it"
    ["mana.inFight"] = { need = { "t1:mana", "inFight" }, lines = {
        "{S} {a}asked for a pause to drink in the middle of the fight{z}.", "{S} {a}called for a moment to drink in the middle of the fight{z}." } },
    ["water"] = { need = { "t1:water" }, lines = {
        "{S} {a}asked whether anyone had a drink or a bite to spare{z}.", "{S} {a}asked after something to drink or eat{z}.",
        "{S} {a}asked for food or water{z}." } },
    ["blessing"] = { need = { "t1:blessing" }, lines = {
        "{S} {a}asked for a blessing{z}.", "{S} {a}called for a blessing{z}.", "{S} {a}asked to be blessed{z}." } },
    ["poisons"] = { need = { "t1:poisons" }, lines = {
        "{S} {a}said there were no poisons to hand{z}.", "{S} {a}said the poisons were wanting{z}.", "{S} {a}called for poisons{z}." } },
    ["arrows"] = { need = { "t1:arrows" }, lines = {
        "{S} {a}said there was little left to shoot{z}.", "{S} {a}said the shot was running out{z}.", "{S} {a}called for more to shoot{z}." } },
    ["shards"] = { need = { "t1:shards" }, lines = {
        "{S} {a}said the shards were running short{z}.", "{S} {a}called for shards{z}.", "{S} {a}said more shards were needed{z}." } },
    ["repair"] = { need = { "t1:repair" }, lines = {
        "{S} {a}said the gear was in need of mending{z}.", "{S} {a}said the armor wanted mending{z}.", "{S} {a}called for a smith{z}." } },
    ["pause"] = { need = { "t1:pause" }, lines = {
        "{S} {a}asked for a moment{z}.", "{S} {a}asked to be excused a moment{z}.", "{S} {a}stepped away for a moment{z}." } },
    ["back"] = { need = { "t1:back" }, lines = {
        "{S} {a}came back{z}, and said so.", "{S} {a}came back and said so{z}.", "{S} {a}was back{z}, and said so." } },
    ["pet"] = { need = { "t1:pet" }, lines = {
        "{S} {a}said sorry for the pet{z}.", "{S} {a}owned up for the pet{z}.", "{S} {a}took the blame for the pet{z}." } },
    ["way"] = { need = { "t1:way" }, lines = {
        "{S} {a}asked the way{z}.", "{S} {a}asked which way to go{z}.", "{S} {a}asked where the way lay{z}." } },
    ["ready"] = { need = { "t1:ready" }, lines = {
        "{S} {a}asked whether all were ready{z}.", "{S} {a}asked if everyone was ready{z}.", "{S} {a}asked for the word that they were ready{z}." } },
    ["raise"] = { need = { "t1:raise" }, lines = {
        "{S} {a}asked to be raised{z}.", "{S} {a}called to be raised{z}.", "{S} {a}asked for a hand up{z}." } },
    ["summon"] = { need = { "t1:summon" }, lines = {
        "{S} {a}asked to be brought to the others{z}.", "{S} {a}asked for a summons{z}.", "{S} {a}asked to be called across{z}." } },
    ["sorry"] = { need = { "t1:sorry" }, lines = {
        "{S} {a}said sorry{z}.", "{S} {a}owned the slip, and said so{z}.", "{S} {a}offered an apology{z}." } },
    ["thanks"] = { need = { "t1:thanks" }, lines = {
        "{S} {a}gave thanks{z}.", "{S} {a}thanked them{z}.", "{S} {a}offered thanks{z}." } },
    ["greeting"] = { need = { "t1:greeting" }, lines = {
        "{S} {a}greeted them{z}.", "{S} {a}gave the party a greeting{z}.", "{S} {a}said hello{z}." } },
}

ns.NARRATOR_BANKS.told = { enUS = enUS }
