-- Retold - BossWords.lua (1.0)
-- What a boss is, in a few plain words, so a book tells the foe and not
-- its name: nobody at the table knows who "Kresh" is, everyone knows "a
-- giant old turtle". The built-in writer says the long look the first
-- time a boss comes up in a book, and the short one after it ("the
-- turtle"). The name stays data: the card, the map, the boss popup and
-- the Full Log keep it. Data only, one table per language.
--  * Each look is how a person of the world would say it: no levels, no
--    "boss", no game terms, so it reads the same in a Full RP telling.
--    No comma in a look: it stands as the subject of a sentence.
--  * A boss not in the table keeps its name in the book (a wrong look is
--    worse than a name). A new boss is one more row; keys are the name
--    in lower case.
--  * Forever's own dungeons are only here where the game itself shows
--    what the foe is (the Hall of Thanes, from its quests and spoils).
local _, ns = ...

-- [name] = { look (first time), short (after) }
local enUS = {
    -- Ragefire Chasm
    ["oggleflint"] = { "a trogg chieftain of the caves", "the trogg chief" },
    ["taragaman the hungerer"] = { "a huge fire demon that fed on the caves", "the demon" },
    ["jergosh the invoker"] = { "a cultist who called on dark fire", "the cultist" },
    ["bazzalan"] = { "a satyr who had led the cult", "the satyr" },
    -- Wailing Caverns
    ["lady anacondra"] = { "a night elf druid lost to the nightmare", "the druid" },
    ["lord cobrahn"] = { "a fanged druid who could become a serpent", "the serpent druid" },
    ["kresh"] = { "a giant old turtle of the underground lake", "the turtle" },
    ["lord pythas"] = { "another fanged druid who called the storms", "the druid" },
    ["skum"] = { "a hulking thunder lizard of the deep pools", "the lizard" },
    ["lord serpentis"] = { "the fanged druid who kept the inner caves", "the druid" },
    ["verdan the everliving"] = { "a giant of living plants", "the plant giant" },
    ["mutanus the devourer"] = { "a monstrous murloc born of the nightmare", "the monster" },
    ["deviate faerie dragon"] = { "a twisted little faerie dragon", "the faerie dragon" },
    -- The Deadmines
    ["rhahk'zor"] = { "a huge ogre guarding the mine", "the ogre" },
    ["sneed's shredder"] = { "a goblin in a timber shredder", "the shredder" },
    ["sneed"] = { "the goblin lumber boss", "the goblin" },
    ["gilnid"] = { "the goblin smelter master", "the smelter" },
    ["mr. smite"] = { "the first mate of the pirate ship", "the first mate" },
    ["captain greenskin"] = { "the pirate captain of the hidden ship", "the captain" },
    ["edwin vancleef"] = { "the masked leader of the Defias", "the Defias leader" },
    ["cookie"] = { "the murloc cook of the pirate ship", "the cook" },
    -- Shadowfang Keep
    ["rethilgore"] = { "a worgen jailer in the cellars", "the jailer" },
    ["razorclaw the butcher"] = { "a worgen butcher", "the butcher" },
    ["baron silverlaine"] = { "the ghost of the keep's old lord", "the ghost" },
    ["commander springvale"] = { "a fallen paladin who served the curse", "the fallen paladin" },
    ["odo the blindwatcher"] = { "a blind worgen sentry", "the blind worgen" },
    ["fenrus the devourer"] = { "a giant wolf of the keep", "the wolf" },
    ["wolf master nandos"] = { "the master of the keep's wolves", "the wolf master" },
    ["archmage arugal"] = { "the mad archmage who brought the worgen", "the archmage" },
    -- Blackfathom Deeps
    ["ghamoo-ra"] = { "a giant turtle of the flooded halls", "the turtle" },
    ["lady sarevess"] = { "a naga sea witch", "the sea witch" },
    ["gelihast"] = { "a murloc chief who prayed to the old gods", "the murloc chief" },
    ["geilhast"] = { "a murloc chief who prayed to the old gods", "the murloc chief" }, -- Forever's spelling
    ["lorgus jett"] = { "a cult leader of the Twilight's Hammer", "the cult leader" },
    ["baron aquanis"] = { "a spirit of the deep water", "the water spirit" },
    ["twilight lord kelris"] = { "the Twilight lord who ruled the temple", "the Twilight lord" },
    ["old serra'kis"] = { "a giant old shark of the drowned temple", "the shark" },
    ["aku'mai"] = { "a great three-headed beast of the old gods", "the beast" },
    -- The Stockade
    ["targorr the dread"] = { "a brutal orc prisoner", "the orc" },
    ["kam deepfury"] = { "a Dark Iron prisoner", "the Dark Iron" },
    ["hamhock"] = { "an ogre prisoner", "the ogre" },
    ["bazil thredd"] = { "the Defias leader of the prison riot", "the riot leader" },
    ["dextren ward"] = { "a murderer among the prisoners", "the murderer" },
    -- Gnomeregan
    ["grubbis"] = { "a trogg leader riding into battle", "the trogg leader" },
    ["viscous fallout"] = { "a living pool of poison", "the ooze" },
    ["electrocutioner 6000"] = { "a gnomish war machine run amok", "the machine" },
    ["crowd pummeler 9-60"] = { "a riot-control machine of the old city", "the machine" },
    ["mekgineer thermaplugg"] = { "the gnome who betrayed his own city", "the traitor" },
    ["dark iron ambassador"] = { "a Dark Iron envoy among the troggs", "the envoy" },
    -- Razorfen Kraul
    ["roogug"] = { "a quilboar geomancer", "the geomancer" },
    ["aggem thorncurse"] = { "a quilboar priest of the thorns", "the priest" },
    ["death speaker jargba"] = { "a quilboar who spoke with the dead", "the death speaker" },
    ["overlord ramtusk"] = { "the warlord of the warren", "the warlord" },
    ["agathelos the raging"] = { "a great boar spirit in a rage", "the boar" },
    ["charlga razorflank"] = { "the old matriarch of the quilboar", "the matriarch" },
    ["blind hunter"] = { "a blind bat of the warren", "the bat" },
    ["earthcaller halmgar"] = { "a quilboar who spoke for the earth", "the earthcaller" },
    -- Scarlet Monastery
    ["interrogator vishas"] = { "the Crusade's cruel questioner", "the interrogator" },
    ["bloodmage thalnos"] = { "a dead blood mage of the Crusade", "the blood mage" },
    ["azshir the sleepless"] = { "a spirit that never sleeps", "the spirit" },
    ["ironspine"] = { "a great walking skeleton", "the skeleton" },
    ["houndmaster loksey"] = { "the Crusade's houndmaster", "the houndmaster" },
    ["arcanist doan"] = { "the Crusade's keeper of the library", "the arcanist" },
    ["herod"] = { "the champion of the Scarlet Crusade", "the champion" },
    ["scarlet commander mograine"] = { "the commander of the Crusade", "the commander" },
    ["high inquisitor whitemane"] = { "the high inquisitor who could raise the fallen", "the inquisitor" },
    ["high inquisitor fairbanks"] = { "a forgotten inquisitor of the Crusade", "the inquisitor" },
    -- Razorfen Downs
    ["tuten'kash"] = { "a giant spider of the barrows", "the spider" },
    ["mordresh fire eye"] = { "a quilboar dead man who wielded fire", "the undead quilboar" },
    ["glutton"] = { "a bloated undead brute", "the glutton" },
    ["ragglesnout"] = { "a quilboar necromancer", "the necromancer" },
    ["amnennar the coldbringer"] = { "the lich who ruled the barrows", "the lich" },
    -- Uldaman
    ["revelosh"] = { "a trogg leader of the dig", "the trogg" },
    ["ironaya"] = { "a titan-made stone keeper", "the stone keeper" },
    ["obsidian sentinel"] = { "a living statue of black stone", "the sentinel" },
    ["ancient stone keeper"] = { "an ancient stone guardian", "the guardian" },
    ["galgann firehammer"] = { "a Dark Iron foreman of the dig", "the foreman" },
    ["grimlok"] = { "a trogg chief who rode a basilisk", "the trogg chief" },
    ["archaedas"] = { "the great stone watcher of the vault", "the watcher" },
    -- Zul'Farrak
    ["antu'sul"] = { "a troll overseer of basilisks", "the overseer" },
    ["theka the martyr"] = { "a troll priest who became a beetle", "the priest" },
    ["witch doctor zum'rah"] = { "a troll witch doctor who raised the dead", "the witch doctor" },
    ["nekrum gutchewer"] = { "a ghoulish troll", "the ghoul" },
    ["shadowpriest sezz'ziz"] = { "a troll shadow priest", "the shadow priest" },
    ["sergeant bly"] = { "a goblin mercenary captain", "the sergeant" },
    ["hydromancer velratha"] = { "a troll sorceress of the waters", "the hydromancer" },
    ["gahz'rilla"] = { "a giant many-headed hydra", "the hydra" },
    ["chief ukorz sandscalp"] = { "the chief of the sand trolls", "the chief" },
    -- Maraudon
    ["noxxion"] = { "a living mass of poison", "the poison" },
    ["razorlash"] = { "a thorny beast of the caves", "the beast" },
    ["lord vyletongue"] = { "a satyr lord", "the satyr" },
    ["celebras the cursed"] = { "the cursed son of Cenarius", "the cursed one" },
    ["landslide"] = { "a giant of living stone", "the stone giant" },
    ["tinkerer gizlock"] = { "a goblin tinkerer", "the goblin" },
    ["rotgrip"] = { "a giant old crocolisk", "the crocolisk" },
    ["princess theradras"] = { "the earth giant princess of the caves", "the princess" },
    -- Blackrock Depths (a few)
    ["high interrogator gerstahn"] = { "the Dark Iron's cruel questioner", "the interrogator" },
    ["lord roccor"] = { "a lord of living rock", "the rock lord" },
    ["bael'gar"] = { "a great lord of fire", "the fire lord" },
    ["general angerforge"] = { "the general of the Dark Iron army", "the general" },
    ["golem lord argelmach"] = { "the Dark Iron golem maker", "the golem maker" },
    ["ambassador flamelash"] = { "a fire envoy of Ragnaros", "the envoy" },
    ["magmus"] = { "a huge fire golem at the city's gate", "the golem" },
    ["emperor dagran thaurissan"] = { "the Dark Iron emperor", "the emperor" },
    -- Lower and Upper Blackrock Spire (a few)
    ["highlord omokk"] = { "the ogre highlord of the spire", "the ogre lord" },
    ["war master voone"] = { "a troll war master", "the war master" },
    ["mother smolderweb"] = { "a giant spider of the spire", "the spider" },
    ["overlord wyrmthalak"] = { "the orc overlord of the lower halls", "the overlord" },
    ["pyroguard emberseer"] = { "a giant of bound fire", "the fire giant" },
    ["warchief rend blackhand"] = { "the warchief of the Dark Horde", "the warchief" },
    ["general drakkisath"] = { "the black dragon general of the spire", "the dragon" },
    -- Scholomance (a few)
    ["kirtonos the herald"] = { "a giant bat-like herald", "the herald" },
    ["jandice barov"] = { "a necromancer who hid among her own copies", "the necromancer" },
    ["rattlegore"] = { "a giant made of bones", "the bone giant" },
    ["ras frostwhisper"] = { "a lich of the school", "the lich" },
    ["darkmaster gandling"] = { "the master of the school of the dead", "the headmaster" },
    -- Stratholme (a few)
    ["the unforgiven"] = { "a spirit full of hate", "the spirit" },
    ["timmy the cruel"] = { "a hulking ghoul", "the ghoul" },
    ["balnazzar"] = { "a dread lord in disguise", "the dread lord" },
    ["baron rivendare"] = { "the death knight who held the city", "the death knight" },
    ["ramstein the gorger"] = { "a giant stitched abomination", "the abomination" },
    -- Forever: the Hall of Thanes (its quests: a spirit put to rest, a
    -- Dark Iron force in the vaults; its spoils: fire, a guardian golem)
    ["faldrim anvilmar"] = { "the restless ghost of an old dwarf lord", "the ghost" },
    ["magmatus"] = { "a creature of living fire", "the fire creature" },
    ["infurnus"] = { "a creature of living fire", "the fire creature" },
    ["plunder"] = { "a great stone guardian of the vaults", "the guardian" },
    ["durgen dirgehammer"] = { "the Dark Iron commander who had broken into the vaults", "the Dark Iron" },
    -- Onyxia's Lair (1.1.0: the one raid lord whose look is known for
    -- sure; the others wait for the game's own ids and names)
    ["onyxia"] = { "the black dragon broodmother of the marsh cave", "the dragon" },
}

ns.BOSS_WORDS = { enUS = enUS }

-- 1.1.0: the last lord of a place: the one its story ends with, which is
-- not always the last to fall (in the Deadmines the cook comes after
-- VanCleef). The story plan builds a run's climax on it. A place with
-- several ends holds a list: Stratholme (both its lords) and the wings of
-- Scarlet Monastery and Dire Maul (one crown per wing; a run's climax is
-- the crown that fell last). The places Forever added are not listed (their
-- end lord is not known for sure until real run logs confirm it): such a
-- place ends on its last boss of the run. Keys: the place in lower case
-- without "the"; names as ENCOUNTER_START gives them, lower case, whole.
ns.LAST_LORDS = {
    ["deadmines"] = "edwin vancleef",
    ["wailing caverns"] = "mutanus the devourer",
    ["shadowfang keep"] = "archmage arugal",
    ["blackfathom deeps"] = "aku'mai",
    ["gnomeregan"] = "mekgineer thermaplugg",
    ["razorfen kraul"] = "charlga razorflank",
    ["razorfen downs"] = "amnennar the coldbringer",
    ["uldaman"] = "archaedas",
    ["zul'farrak"] = "chief ukorz sandscalp",
    ["maraudon"] = "princess theradras",
    ["blackrock depths"] = "emperor dagran thaurissan",
    ["scholomance"] = "darkmaster gandling",
    ["ragefire chasm"] = "bazzalan",
    ["the stockade"] = "bazil thredd",
    ["stockade"] = "bazil thredd",
    ["sunken temple"] = "shade of eranikus",
    ["lower blackrock spire"] = "overlord wyrmthalak",
    ["upper blackrock spire"] = "general drakkisath",
    ["stratholme"] = { "baron rivendare", "balnazzar" },
    ["scarlet monastery"] = { "herod", "high inquisitor whitemane", "houndmaster loksey", "arcanist doan" },
    ["dire maul"] = { "king gordok", "prince tortheldrin", "alzzin the wildshaper" },
}
-- every crown of a place, lower case: a list, or nil
function ns.LastLords(place)
    local key = tostring(place or ""):lower():gsub("%s+%-%s+.*$", ""):gsub("^the%s+", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local v = ns.LAST_LORDS[key]
    if type(v) == "string" then return { v } end
    return v
end
-- the place's one crown, for callers that want a single name (nil where a
-- place has several: they ask ns.IsLastLord instead)
function ns.LastLord(place)
    local l = ns.LastLords(place)
    return l and #l == 1 and l[1] or nil
end
-- is this foe a crown of the place?
function ns.IsLastLord(place, foe)
    local l = ns.LastLords(place)
    if not l then return false end
    -- (a curly apostrophe or stray spaces never cost a lord its crown)
    foe = tostring(foe or ""):lower():gsub("\226\128\152", "'"):gsub("\226\128\153", "'"):gsub("^%s+", ""):gsub("%s+$", "")
    for _, n in ipairs(l) do if n == foe then return true end end
    return false
end

-- What a boss is: look (the first time), short (after), or nil (no row:
-- the book names it)
function ns.BossWords(name)
    local t = ns.BOSS_WORDS[ns.NarratorLanguage and ns.NarratorLanguage() or "enUS"] or enUS
    local row = t[tostring(name or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")]
    if not row then return nil end
    return row[1], row[2]
end
