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
    -- Notable open-world elites (1.3 road): told on the road by their look,
    -- once, as their own sentence (NarratorRealizeRoad.lua); never a lord
    ["hogger"]                     = { "a massive gnoll chieftain of the woods", "the gnoll" },
    ["vagash"]                     = { "a huge white yeti of the ridge", "the yeti" },
    ["mor'ladim"]                  = { "a cursed skeletal knight of the graveyard", "the knight" },
    ["stitches"]                   = { "a stitched abomination loose on the road", "the abomination" },
    ["gath'ilzogg"]                = { "a Blackrock orc warlord of the hills", "the warlord" },
    ["fangore"]                    = { "a savage gnoll pack leader of the hills", "the gnoll" },
    ["king bangalash"]             = { "a great white tiger of the jungle", "the tiger" },
    ["old cliff jumper"]           = { "a scarred gray wolf of the hinterlands", "the wolf" },
    ["jin'zallah the sandbringer"] = { "a sand troll storm-caller of the dunes", "the troll" },
    ["king mosh"]                  = { "a towering tyrant beast of the crater", "the devilsaur" },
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
    ["mordresh fire eye"] = { "a skeletal pyromancer of the barrows", "the pyromancer" },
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
    -- 1.3 wave 2 (Blackrock Depths to Sunken Temple)
    ["ezra grimm"] = { "an undead shopkeeper of the old city", "the shopkeeper" },
    ["fineous darkvire"] = { "the Dark Iron chief architect of the forges", "the architect" },
    ["watchman doomgrip"] = { "a Dark Iron watchman of the cells", "the watchman" },
    ["ok'thor the breaker"] = { "a hulking ogre mage of the arena", "the ogre mage" },
    ["verek"] = { "a prison hound of the cells", "the hound" },
    ["grizzle"] = { "a towering dire troll of the depths", "the troll" },
    ["gorosh the dervish"] = { "a whirling orc of the arena", "the dervish" },
    ["lord incendius"] = { "a fire elemental of the molten halls", "the elemental" },
    ["pyromancer loregrain"] = { "a Dark Iron fire mage", "the pyromancer" },
    ["houndmaster grebmar"] = { "the Dark Iron master of the hounds", "the houndmaster" },
    ["eviscerator"] = { "a savage worgen of the arena", "the worgen" },
    ["hedrum the creeper"] = { "a giant spider of the arena", "the spider" },
    ["warder stilgiss"] = { "a Dark Iron warder cloaked in frost", "the warder" },
    ["panzor the invincible"] = { "a great golem of the forges", "the golem" },
    ["princess moira bronzebeard"] = { "a dwarf princess held by the Dark Iron", "the princess" },
    ["anub'shiah"] = { "a giant nerubian of the arena", "the nerubian" },
    ["ghok bashguud"] = { "a Blackrock orc warrior", "the orc" },
    ["crystal fang"] = { "a giant spider of the spire", "the spider" },
    ["urok doomhowl"] = { "a summoned ogre warlord", "the ogre" },
    ["gizrul the slavener"] = { "a huge dark worg of the Blackrock", "the worg" },
    ["shadow hunter vosh'gajin"] = { "a Blackrock troll shadow hunter", "the shadow hunter" },
    ["halycon"] = { "a white worg matron of the den", "the worg" },
    ["burning felguard"] = { "a towering demon bound to the spire", "the demon" },
    ["quartermaster zigris"] = { "the orc quartermaster of the Blackrock", "the quartermaster" },
    ["bannok grimaxe"] = { "a scarred orc of the Blackrock", "the orc" },
    ["gyth"] = { "a huge chromatic drake", "the drake" },
    ["jed runewatcher"] = { "a Blackrock warlock who watched the runes", "the warlock" },
    ["the beast"] = { "a gigantic hound of living fire", "the hound" },
    ["solakar flamewreath"] = { "a dragonspawn keeper of the hatchery", "the keeper" },
    ["goraluk anvilcrack"] = { "a Blackrock master smith", "the smith" },
    ["lord valthalak"] = { "a vengeful spirit of the spire", "the spirit" },
    ["archivist galford"] = { "a Scarlet archivist of the city", "the archivist" },
    ["postmaster malown"] = { "an undead postmaster of the city", "the postmaster" },
    ["stonespine"] = { "a stone gargoyle of the city", "the gargoyle" },
    ["magistrate barthilas"] = { "an undead magistrate of the city", "the magistrate" },
    ["skul"] = { "a skeletal phantom of the old city", "the phantom" },
    ["nerub'enkan"] = { "an undead nerubian of the crypts", "the nerubian" },
    ["maleki the pallid"] = { "a gaunt necromancer of the plague", "the necromancer" },
    ["hearthsinger forresten"] = { "a ghostly minstrel of the city", "the minstrel" },
    ["malor the zealous"] = { "a fanatical warrior of the Crusade", "the warrior" },
    ["cannon master willey"] = { "a Scarlet master of the cannons", "the cannon master" },
    ["baroness anastari"] = { "a haunted banshee of the old city", "the banshee" },
    ["blood steward of kirtonos"] = { "a dark cultist who served the herald", "the steward" },
    ["doctor theolen krastinov"] = { "the butcher of the school of the dead", "the butcher" },
    ["lady illucia barov"] = { "an undead noblewoman of the school", "the noblewoman" },
    ["kormok"] = { "a skeletal mage called up in the school", "the mage" },
    ["vectus"] = { "an undead pyromancer of the school", "the pyromancer" },
    ["the ravenian"] = { "a stitched monster of the school", "the monster" },
    ["death knight darkreaver"] = { "a summoned death knight", "the death knight" },
    ["lord alexei barov"] = { "an undead nobleman of the school", "the nobleman" },
    ["lord blackwood"] = { "an undead knight of the school", "the knight" },
    ["marduk blackpool"] = { "a fallen paladin of the school", "the paladin" },
    ["instructor malicia"] = { "a cruel instructor of the school", "the instructor" },
    ["lorekeeper polkelt"] = { "an undead lorekeeper of the school", "the lorekeeper" },
    ["prince tortheldrin"] = { "a mad Highborne prince", "the prince" },
    ["captain kromcrush"] = { "an ogre captain of the Gordok", "the captain" },
    ["lethtendris"] = { "a Highborne sorceress of the old ruins", "the sorceress" },
    ["guard fengus"] = { "an ogre sentry of the Gordok", "the sentry" },
    ["tendris warpwood"] = { "a corrupted ancient of the grove", "the ancient" },
    ["illyanna ravenoak"] = { "an undead ranger of the old ruins", "the ranger" },
    ["cho'rush the observer"] = { "an ogre observer of the Gordok", "the observer" },
    ["zevrim thornhoof"] = { "a satyr warlock of the old ruins", "the satyr" },
    ["king gordok"] = { "the ogre king of the Gordok", "the king" },
    ["immol'thar"] = { "a great demon held in the ruins", "the demon" },
    ["revanchion"] = { "a wraith of the Scourge", "the wraith" },
    ["lord hel'nurath"] = { "a summoned dreadlord", "the dreadlord" },
    ["stomper kreeg"] = { "a drunken ogre of the Gordok", "the ogre" },
    ["alzzin the wildshaper"] = { "a wildshaper who took many forms", "the wildshaper" },
    ["tsu'zee"] = { "a shadowy assassin of the old ruins", "the assassin" },
    ["magister kalendris"] = { "a Highborne magister of the old ruins", "the magister" },
    ["pusillin"] = { "a sly imp thief", "the imp" },
    ["hydrospawn"] = { "a water elemental of the lower pools", "the elemental" },
    ["guard slip'kik"] = { "an ogre sentry of the Gordok", "the sentry" },
    ["guard mol'dar"] = { "an ogre sentry of the Gordok", "the sentry" },
    ["ogom the wretched"] = { "an undead troll warlock", "the warlock" },
    ["hazzas"] = { "a green drake of the temple", "the drake" },
    ["avatar of hakkar"] = { "the winged avatar of the blood god", "the avatar" },
    ["jammal'an the prophet"] = { "a troll prophet of the blood cult", "the prophet" },
    ["dreamscythe"] = { "a green drake of the dream", "the drake" },
    ["shade of eranikus"] = { "a tormented shade of a dragon", "the shade" },
    ["morphaz"] = { "a green drake of the sunken halls", "the drake" },
    ["atal'alarion"] = { "a stone guardian of the ziggurat", "the guardian" },
    -- 1.3 wave 3 (the leveling dungeons)
    ["miner johnson"] = { "a miner who guarded the tunnels", "the miner" },
    ["deathsworn captain"] = { "a ghostly captain of the keep's guard", "the captain" },
    ["shadow charger"] = { "a dark warhorse of the keep's stables", "the charger" },
    ["fel steed"] = { "a demon horse of the keep's stables", "the steed" },
    ["arugal's voidwalker"] = { "a voidwalker bound to the archmage of the keep", "the voidwalker" },
    ["bruegal ironknuckle"] = { "a brawling dwarf of the prison", "the brawler" },
    ["razorfen spearhide"] = { "a quilboar spearman of the warren", "the spearman" },
    ["plaguemaw the rotting"] = { "a rotting summoner of the barrows", "the summoner" },
    ["fallen champion"] = { "an undead champion of the Crusade", "the champion" },
    ["techbot"] = { "a small gnomish robot gone wild", "the robot" },
    ["baelog"] = { "a stout dwarf warrior of the dig", "the dwarf" },
    ["olaf"] = { "a shield-bearing dwarf of the dig", "the shield dwarf" },
    ["ruuzlu"] = { "a troll bodyguard of the sand chief", "the bodyguard" },
    ["zerillis"] = { "a troll stalker of the sands", "the stalker" },
    ["dustwraith"] = { "a wraith of blowing sand", "the wraith" },
    ["sandfury executioner"] = { "a troll executioner of the pyramid", "the executioner" },
    ["sandarr dunereaver"] = { "a troll warrior of the sands", "the warrior" },
    ["gelk"] = { "a ghostly centaur khan", "the khan" },
    ["kolk"] = { "a ghostly centaur khan", "the khan" },
    ["magra"] = { "a ghostly centaur khan", "the khan" },
    ["maraudos"] = { "a ghostly centaur khan", "the khan" },
    ["veng"] = { "a ghostly centaur khan", "the khan" },
    ["meshlok the harvester"] = { "a giant of moss and fungus", "the bog giant" },
    ["the nameless prophet"] = { "a centaur prophet of the old tunnels", "the prophet" },
    -- Forever: the other dungeons (1.3 wave 4): only what each name itself
    -- states, no gear or look nobody has seen
    ["witherfang"]               = { "a giant spider of the ruins", "the spider" },
    ["shadetooth"]               = { "a shadowy raptor", "the raptor" },
    ["arcane anomaly"]           = { "an anomaly of arcane magic", "the anomaly" },
    ["highland horror"]          = { "a horror of the dig", "the horror" },
    ["relic guardian"]           = { "a guardian of the relics", "the guardian" },
    ["atrexis the grave knight"] = { "a grave knight", "the grave knight" },
    ["fel ancient"]              = { "a tree-beast corrupted by fel magic", "the fel ancient" },
    ["mana wraith"]              = { "a wraith of arcane energy", "the wraith" },
    ["shade of the archmage"]    = { "the spectral shade of an archmage", "the shade" },
    ["\"pyromancer\" braxton"]   = { "a pyromancer who wielded fire", "the pyromancer" },
    ["captain dreadrise"]        = { "a captain of the drowned city", "the captain" },
    ["min'loth the serpent"]     = { "a great serpent of the drowned city", "the serpent" },
    ["overlord mugg"]            = { "an overlord of the stronghold", "the overlord" },
    ["slavecrusher grox"]        = { "a taskmaster of the stronghold", "the taskmaster" },
    ["twilight commander zarmok"] = { "a Twilight cult commander", "the commander" },
    ["overseer wrex"]            = { "an overseer of the prison", "the overseer" },
    ["tidemistress ca'zass"]     = { "a sea witch who commanded the tides", "the sea witch" },
    ["blackmaw behemoth"]        = { "a behemoth of the hold", "the behemoth" },
    ["elder shaman bloodmane"]   = { "an elder shaman of the hold", "the elder shaman" },
    ["withermaw"]                = { "a withered beast", "the beast" },
    ["direhorn matriarch"]       = { "a great horned direhorn", "the matriarch" },
    ["thunderhoof"]              = { "a hooved beast of the storm", "the thunderhoof" },
    ["titanosaur"]               = { "a titanic reptile of the terrace", "the titanosaur" },
    ["venomridge"]               = { "a venomous beast with a spined ridge", "the beast" },
    -- The lords the waves skipped (1.3)
    -- Ruins of Lordaeron
    ["the baron"]               = { "a great abomination of the Scourge", "the abomination" },
    ["the butcher"]             = { "a great abomination of the Scourge", "the abomination" },   -- same lord as The Baron
    ["bjork"]                   = { "a wight of the Scourge", "the wight" },
    ["viktor the vile"]         = { "a great ghoul", "the ghoul" },
    ["the abandoned"]           = { "a great ghost of the ruined city", "the ghost" },
    ["rath'mael"]               = { "a skeletal mage who wielded fire", "the skeletal mage" },
    -- Excavation Site
    ["saltspine"]               = { "a giant white crocolisk", "the crocolisk" },
    -- City of Dalaran
    ["arcanic enigma"]          = { "an elemental of raw arcane magic", "the elemental" },
    ["mana devourer"]           = { "a mana serpent", "the serpent" },
    ["lyn the ignored"]         = { "a necromancer of the Kirin Tor", "the necromancer" },
    -- The Drowned City
    ["zul'alai"]                = { "an undead dire troll", "the dead troll" },
    ["var'taka"]                = { "a naga warlord with a harpoon", "the naga" },
    ["gill"]                    = { "a goblin with a bag of dynamite", "the goblin" },
    ["umbra"]                   = { "a murloc of the drowned city", "the murloc" },
    -- Krol'dok Stronghold
    ["bossman toof"]            = { "a big ogre who ran the stronghold bridge", "the ogre" },
    ["kroog"]                   = { "an ogre of the stronghold", "the ogre" },
    ["nar'gurk"]                = { "an ogre mage of the Twilight's Hammer", "the ogre mage" },
    ["war handler ashka"]       = { "a war handler with two wolves", "the war handler" },
    -- Blackmaw Hold
    ["bonesnout the unbroken"]  = { "a huge boar", "the boar" },
    ["impaan the imprisoner"]   = { "a satyr who called up imps", "the satyr" },
    ["gortek the apprentice"]   = { "a wolvar shaman", "the wolvar" },
    ["moontouched wanderer"]    = { "an owlbeast touched by the moon", "the owlbeast" },
    ["varrox bleakhoof"]        = { "a demon of the hold", "the demon" },
    -- Shaper's Terrace
    ["bolt"]                    = { "a gorilla of living lightning", "the gorilla" },
    ["vitrix"]                  = { "a venomous raptor", "the raptor" },
    ["izha'rel and tor'rel"]    = { "two raptors that hunted together", "the raptors" },   -- + SceneData row (encounter 3499)
    ["nanaya"]                  = { "a giant in titan armor", "the giant" },
    -- Uldaman
    ["the lost dwarves"]        = { "three dwarf brothers", "the brothers" },
    -- Blackrock Depths
    ["the seven"]               = { "the ghosts of seven Dark Iron lords", "the ghosts" },
    ["hurley blackbreath"]      = { "a drunken Dark Iron dwarf who breathed fire", "the brawler" },
    ["phalanx"]                 = { "a golem of the tavern", "the golem" },
    ["ribbly screwspigot"]      = { "a goblin on the run", "the goblin" },
    ["plugger spazzring"]       = { "a leper gnome barkeep who wielded shadow", "the gnome" },
    -- Lower Blackrock Spire
    ["spirestone lord magus"]   = { "an ogre mage of the spire", "the ogre mage" },
    ["spirestone butcher"]      = { "an ogre of the spire", "the ogre" },
    ["spirestone battle lord"]  = { "an ogre warlord of the spire", "the ogre" },
    -- Sunken Temple
    ["weaver"]                  = { "a green drake", "the drake" },
    -- Onyxia's Lair (1.1.0; the other raid lords' looks are told only
    -- when the game itself names them, as the Molten Core rows below)
    ["onyxia"] = { "the black dragon broodmother of the marsh cave", "the dragon" },
    -- Molten Core (1.3 raid wiring; told only when the game itself names the lord)
    ["lucifron"]                 = { "a Flamewaker protector of the core", "the Flamewaker" },
    ["magmadar"]                 = { "a gigantic core hound of the molten halls", "the hound" },
    ["gehennas"]                 = { "a Flamewaker curse-weaver of the core", "the Flamewaker" },
    ["garr"]                     = { "a massive stone lieutenant of the fire lord", "the lieutenant" },
    ["baron geddon"]             = { "a living lord of molten fire", "the elemental" },
    ["shazzrah"]                 = { "a Flamewaker sorcerer of the core", "the sorcerer" },
    ["sulfuron harbinger"]       = { "a Flamewaker herald of the fire lord", "the herald" },
    ["golemagg the incinerator"] = { "a colossal molten giant of the depths", "the giant" },
    ["majordomo executus"]       = { "the Flamewaker chamberlain of the fire lord", "the majordomo" },
    ["ragnaros"]                 = { "the ancient lord of elemental fire", "the fire lord" },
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
