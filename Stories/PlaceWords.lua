-- Retold - PlaceWords.lua (1.0)
-- One line for each well-known place, so a reader who never went there
-- can follow a shared book: "Blackfathom Deeps, a drowned temple under
-- the Ashenvale shore". The built-in writer says it once, the first time
-- the place is named in a book (the opening, the back cover, the road
-- going on to a new zone). Data only, one table per language.
--  * Each line is a few plain words a person of the world would say:
--    no levels, no "dungeon", no game terms, so it reads the same in a
--    Full RP telling.
--  * A place not in the table is named bare. Forever's own new dungeons
--    stay bare unless the game itself says what they are (the story
--    templates say the same: keep it plain rather than invent).
--  * A new place is one more row. Keys are lower case, without a leading
--    "the"; "The Barrens - Gold Road" is looked up as "barrens".
local _, ns = ...

local enUS = {
    -- dungeons and raids
    ["ragefire chasm"] = "a cave of fire under Orgrimmar",
    ["wailing caverns"] = "the poisoned caves under the Barrens",
    ["deadmines"] = "the old mines under Westfall where the Defias hid",
    ["shadowfang keep"] = "a cursed keep of worgen above Pyrewood",
    ["blackfathom deeps"] = "a drowned temple under the Ashenvale shore",
    ["stockade"] = "the prison of Stormwind",
    ["stormwind stockade"] = "the prison of Stormwind",
    ["gnomeregan"] = "the lost city of the gnomes, poisoned and overrun",
    ["razorfen kraul"] = "the thorny warren of the quilboar",
    ["scarlet monastery"] = "the stronghold of the Scarlet Crusade in Tirisfal",
    ["razorfen downs"] = "the barrows where the quilboar dead are kept",
    ["uldaman"] = "an old titan vault under the Badlands",
    ["zul'farrak"] = "the sand trolls' city in Tanaris",
    ["maraudon"] = "the sacred caves of the centaur in Desolace",
    ["sunken temple"] = "the drowned temple of Atal'Hakkar in the Swamp of Sorrows",
    ["temple of atal'hakkar"] = "the drowned temple of Hakkar in the Swamp of Sorrows",
    ["blackrock depths"] = "the Dark Iron city deep inside Blackrock Mountain",
    ["lower blackrock spire"] = "the orc-held halls of Blackrock Spire",
    ["upper blackrock spire"] = "the black dragonflight's halls at the top of Blackrock Spire",
    ["blackrock spire"] = "the orc and dragon halls at the top of Blackrock Mountain",
    ["dire maul"] = "the ruined highborne city of Eldre'Thalas in Feralas",
    -- Forever: only where the game itself says what the place is
    ["hall of thanes"] = "the burial halls of the dwarven kings beneath Ironforge",
    ["ruins of lordaeron"] = "the fallen capital the Scourge still haunts",
    ["scholomance"] = "the school of necromancy under Caer Darrow",
    ["stratholme"] = "the burned city of the plague",
    ["molten core"] = "the fire lord's halls under Blackrock Mountain",
    ["onyxia's lair"] = "the black dragon's den in Dustwallow Marsh",
    ["blackwing lair"] = "Nefarian's lair at the top of Blackrock Spire",
    ["zul'gurub"] = "the Gurubashi trolls' capital in Stranglethorn",
    ["ruins of ahn'qiraj"] = "the ruins of the qiraji city in Silithus",
    ["temple of ahn'qiraj"] = "the qiraji temple under Silithus",
    ["naxxramas"] = "the Scourge necropolis over the Plaguelands",
    -- capitals
    ["orgrimmar"] = "the Horde's city in the canyon of Durotar",
    ["thunder bluff"] = "the tauren city on the mesas of Mulgore",
    ["undercity"] = "the Forsaken city under the ruins of Lordaeron",
    ["stormwind city"] = "the white city of the humans",
    ["stormwind"] = "the white city of the humans",
    ["ironforge"] = "the dwarves' city carved into the mountain",
    ["darnassus"] = "the night elves' city in the boughs of Teldrassil",
    -- lands
    ["durotar"] = "the red, dry land of the orcs",
    ["mulgore"] = "the grassland home of the tauren",
    ["tirisfal glades"] = "the grey woods of the Forsaken",
    ["barrens"] = "the dry savanna between Orgrimmar and the south",
    ["silverpine forest"] = "a dark pine forest of worgen and ghosts",
    ["stonetalon mountains"] = "the high peaks the druids once tended",
    ["ashenvale"] = "the old forest of the night elves",
    ["thousand needles"] = "a deep valley of stone needles",
    ["desolace"] = "a grey and broken land of centaur",
    ["dustwallow marsh"] = "a wet marsh around Theramore",
    ["feralas"] = "a green, rainy forest of giants",
    ["tanaris"] = "the great desert around Gadgetzan",
    ["un'goro crater"] = "a wild jungle crater of great beasts",
    ["azshara"] = "the ruined coast of the old highborne",
    ["felwood"] = "a forest poisoned by demons",
    ["winterspring"] = "a snowy valley high in the north",
    ["moonglade"] = "the druids' quiet valley",
    ["silithus"] = "a desert of insects and old ruins",
    ["teldrassil"] = "the great tree of the night elves",
    ["darkshore"] = "the misty shore below Teldrassil",
    ["elwynn forest"] = "the green woods around Stormwind",
    ["dun morogh"] = "the snowy valleys around Ironforge",
    ["westfall"] = "the farmland west of Stormwind, overrun by the Defias",
    ["loch modan"] = "the dwarves' lake country",
    ["redridge mountains"] = "the red hills east of Elwynn",
    ["duskwood"] = "a dark wood of wolves and the dead",
    ["wetlands"] = "a wet land of raptors and old dwarven forts",
    ["hillsbrad foothills"] = "the green hills between Horde and Alliance",
    ["alterac mountains"] = "the cold mountains of a fallen kingdom",
    ["arathi highlands"] = "the old highlands of Stromgarde",
    ["stranglethorn vale"] = "a wide jungle of trolls and pirates",
    ["badlands"] = "a dry land of dragons and dark dwarves",
    ["searing gorge"] = "a burning gorge before Blackrock Mountain",
    ["burning steppes"] = "a scorched land under Blackrock Mountain",
    ["swamp of sorrows"] = "a sad marsh of old ruins",
    ["blasted lands"] = "the red waste before the Dark Portal",
    ["deadwind pass"] = "a dead, grey pass around Karazhan",
    ["hinterlands"] = "the wild hills of the Wildhammer dwarves and forest trolls",
    ["western plaguelands"] = "the sick fields of old Lordaeron",
    ["eastern plaguelands"] = "the land the plague hit worst",
    -- towns and first valleys
    ["crossroads"] = "the Horde's crossroads in the Barrens",
    ["booty bay"] = "the goblins' port in Stranglethorn",
    ["ratchet"] = "the goblins' port on the Barrens coast",
    ["gadgetzan"] = "the goblin town in the Tanaris desert",
    ["everlook"] = "the goblin town in Winterspring",
    ["goldshire"] = "the village on the road to Stormwind",
    ["coldridge valley"] = "the snowy valley where young dwarves and gnomes begin",
    ["northshire valley"] = "the abbey valley north of Goldshire",
    ["valley of trials"] = "the dry valley where young orcs and trolls begin",
    ["camp narache"] = "the tauren camp at the edge of Mulgore",
    ["deathknell"] = "the graveyard village where the Forsaken wake",
    ["shadowglen"] = "the quiet glade where young night elves begin",
    ["razor hill"] = "the orc town on the Durotar coast",
    ["bloodhoof village"] = "the tauren village in Mulgore",
    ["brill"] = "the Forsaken village in Tirisfal",
    ["kharanos"] = "the dwarven village in Dun Morogh",
    ["dolanaar"] = "the night elf village on Teldrassil",
}

ns.PLACE_WORDS = { enUS = enUS }

-- The line for a place, or nil (no line: name it bare)
function ns.PlaceWords(name)
    local t = ns.PLACE_WORDS[ns.NarratorLanguage and ns.NarratorLanguage() or "enUS"] or enUS
    local key = tostring(name or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if key == "" then return nil end
    key = key:gsub("^the%s+", "")
    if t[key] then return t[key] end
    -- "The Barrens - Gold Road": the zone
    local zone = key:match("^(.-)%s+%-%s+")
    if zone then return t[(zone:gsub("^the%s+", ""))] end
    return nil
end
