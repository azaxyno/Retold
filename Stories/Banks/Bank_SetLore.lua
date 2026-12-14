-- Retold - Banks/Bank_SetLore.lua (1.1.0, sets and the grind)
-- What an armor set is, for the words around a set made whole
-- (Stories/SetWords.lua, through ns.BankSay). Data only.
--
-- Two layers:
--  1. ns.SET_LORE_NAMES: the old game's dungeon and raid sets by their
--     real names (lower case), each with the family it belongs to. Only
--     names of the old game's sets as they shipped; nothing here guesses
--     at a Forever set's name or id.
--  2. Archetypes: any set at all, known by name or not, worded from what
--     the game itself says of it: its own name (the tooltip's), the kind
--     of armor (cloth, leather, mail, plate) and the place its pieces came
--     from. So a set nobody listed (a Forever set from the Barrow Deeps or
--     Hyjal) still reads as something real, and nothing is invented about
--     where it came from or who made it.
--
-- A group is said only when every fact it needs is held:
--   set        the set's own name ({set}, "the" in front where it reads so)
--   family:<f> a named set of family f (dungeon1, dungeon2, moltencore,
--              blackwing, zulgurub)
--   cloth | leather | mail | plate     the kind of armor
--   place      the place its pieces came from ({place})
--   me / friend   whose set ({me}, {who})
--   span:<s>   how long a piece was missing: days, weeks, season, long
--   tries:<t>  how many times its places were gone back to: few, many, countless
-- Rules for a line:
--  * no digits and no count words (two, three, a dozen ...): a set is
--    "whole", a wait is "weeks", a try is "going back";
--  * no game words (tier, set bonus, raid, boss, drop, item level);
--  * real over invented: a named family says only where its pieces were
--    won in the old game; an archetype says only what its name and its
--    armor already say;
--  * the narrator never swears.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

-- ---- layer 1: the old game's sets by name ------------------------------
ns.SET_LORE_NAMES = {
    -- the first dungeon sets
    ["battlegear of valor"] = "dungeon1", ["lightforge armor"] = "dungeon1", ["beaststalker armor"] = "dungeon1",
    ["shadowcraft armor"] = "dungeon1", ["vestments of the devout"] = "dungeon1", ["magister's regalia"] = "dungeon1",
    ["dreadmist raiment"] = "dungeon1", ["wildheart raiment"] = "dungeon1", ["the elements"] = "dungeon1",
    -- the second dungeon sets (the first, made greater by a long errand)
    ["battlegear of heroism"] = "dungeon2", ["soulforge armor"] = "dungeon2", ["beastmaster armor"] = "dungeon2",
    ["darkmantle armor"] = "dungeon2", ["vestments of the virtuous"] = "dungeon2", ["sorcerer's regalia"] = "dungeon2",
    ["deathmist raiment"] = "dungeon2", ["feralheart raiment"] = "dungeon2", ["the five thunders"] = "dungeon2",
    -- Molten Core
    ["battlegear of might"] = "moltencore", ["lawbringer armor"] = "moltencore", ["giantstalker armor"] = "moltencore",
    ["nightslayer armor"] = "moltencore", ["vestments of prophecy"] = "moltencore", ["arcanist regalia"] = "moltencore",
    ["felheart raiment"] = "moltencore", ["cenarion raiment"] = "moltencore", ["the earthfury"] = "moltencore",
    -- Blackwing Lair (with the helm from Onyxia's Lair)
    ["battlegear of wrath"] = "blackwing", ["judgement armor"] = "blackwing", ["dragonstalker armor"] = "blackwing",
    ["bloodfang armor"] = "blackwing", ["vestments of transcendence"] = "blackwing", ["netherwind regalia"] = "blackwing",
    ["nemesis raiment"] = "blackwing", ["stormrage raiment"] = "blackwing", ["the ten storms"] = "blackwing",
    -- Zul'Gurub (the Zandalar's sets)
    ["vindicator's battlegear"] = "zulgurub", ["freethinker's armor"] = "zulgurub", ["predator's armor"] = "zulgurub",
    ["madcap's outfit"] = "zulgurub", ["confessor's raiment"] = "zulgurub", ["illusionist's attire"] = "zulgurub",
    ["demoniac's threads"] = "zulgurub", ["haruspex's garb"] = "zulgurub", ["augur's regalia"] = "zulgurub",
}

local enUS = {
    -- ---- what a named family is (said after the set's name) ----
    ["family.dungeon1"] = { need = { "set", "family:dungeon1" }, lines = {
        "the harness the old deep halls gave up one piece at a time",
        "gathered from the deep places of the old world, never all in one",
        "the kind of harness that is earned in dark halls, a piece at a time" } },
    ["family.dungeon2"] = { need = { "set", "family:dungeon2" }, lines = {
        "an old harness made greater by a long errand",
        "the old harness, made over by a long and patient errand" } },
    ["family.moltencore"] = { need = { "set", "family:moltencore" }, lines = {
        "the harness of those who went down into the Molten Core",
        "won in the fire under Blackrock, in the Molten Core" } },
    ["family.blackwing"] = { need = { "set", "family:blackwing" }, lines = {
        "the harness of those who stood against the black dragonflight",
        "won from the black dragons and their lairs" } },
    ["family.zulgurub"] = { need = { "set", "family:zulgurub" }, lines = {
        "the Zandalar's own gift to those who fought in Zul'Gurub",
        "earned of the Zandalar for the fighting in Zul'Gurub" } },

    -- ---- an archetype: any set, from what it is made of ----
    ["arch.cloth"] = { need = { "set", "cloth" }, lines = {
        "cloth cut to be worn together, and stronger so",
        "robes and wraps made to answer one another" } },
    ["arch.leather"] = { need = { "set", "leather" }, lines = {
        "supple leather made for someone who moves quickly",
        "worked leather, every piece cut to the same hand" } },
    ["arch.mail"] = { need = { "set", "mail" }, lines = {
        "linked mail made to be worn on a long road",
        "mail of one making, ring for ring" } },
    ["arch.plate"] = { need = { "set", "plate" }, lines = {
        "heavy plate made to stand in front of others",
        "plate of one forging, made to be worn as one" } },
    ["arch.any"] = { need = { "set" }, lines = {
        "a matched harness, made to be worn together",
        "pieces of one making, meant for one wearer" } },
    ["arch.place"] = { need = { "set", "place" }, lines = {
        "gathered piece by piece in {place}",
        "what {place} had given up, one piece at a time" } },

    -- ---- the set made whole: the recorder's (said once, on the piece that ends it) ----
    ["whole.me"] = { need = { "me", "set" }, lines = {
        "{me} put on the last piece of {set}.",
        "At last {me} wore every piece of {set}.",
        "Nothing was missing any more: {me} had all of {set}." } },
    ["whole.friend"] = { need = { "friend", "set" }, lines = {
        "That find was the last piece {who} needed of {set}.",
        "With that find {who} held every piece of {set} at last.",
        "Nothing was missing any more: {who} had all of {set}." } },

    -- ---- the caption of a finished set on the mantel (the hover) ----
    ["trophy"] = { need = { "trophy" }, lines = {
        "A full harness of {set}, won in {place}.",
        "A full harness of {set}, made whole." }, claims = { [1] = "place" } },

    -- ---- how long the grind was (said after the line above) ----
    ["span.days"] = { need = { "span:days" }, lines = {
        "It had been missing only a few days.",
        "The wait for it had been a short one." } },
    ["span.weeks"] = { need = { "span:weeks" }, lines = {
        "That piece had been missing for weeks.",
        "Weeks had gone by with that one place left empty." } },
    ["span.season"] = { need = { "span:season" }, lines = {
        "That piece had been missing for the better part of a season.",
        "A whole season had turned with that place left empty." } },
    ["span.long"] = { need = { "span:long" }, lines = {
        "That piece had been missing for longer than anyone liked to remember.",
        "Seasons had turned since the harness was last nearly whole." } },
    ["tries.few"] = { need = { "tries:few" }, lines = {
        "It had taken going back more than once.",
        "They had gone back for it before." } },
    ["tries.many"] = { need = { "tries:many" }, lines = {
        "It had taken going back again and again to the same halls.",
        "The same halls had been walked many times for it." } },
    ["tries.countless"] = { need = { "tries:countless" }, lines = {
        "Nobody counted the times they had gone back for it any more.",
        "They had gone back for it more times than anyone cared to count." } },
}

ns.NARRATOR_BANKS.setlore = { enUS = enUS }
