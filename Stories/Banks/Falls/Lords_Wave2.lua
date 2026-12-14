-- Retold - Banks/Falls/Lords_Wave2.lua (1.3, wave 2)
local _, ns = ...
local function Lords(pack)
    if type(ns.LordLines) == "function" then ns.LordLines(pack)
    else ns.LORD_PACKS_WAITING = ns.LORD_PACKS_WAITING or {}; ns.LORD_PACKS_WAITING[#ns.LORD_PACKS_WAITING + 1] = pack end
end

Lords {
    place = "blackrock depths",
    ["ambassador flamelash"] = {
        hook = "searing flame",
        fall = {
            "{foe} lashed {who} down with a whip of living fire.",
            "Blistering heat from {foe} scorched {who} down.",
            "{foe} drove a burning spear into the shoulder and dropped {who} flat." },
        own = {
            "{foe}'s searing flame seared {who} down.",
            "A burst of fire from {foe} left {who} smoking." },
        kill = {
            "{foe} collapsed into cooling cinders as the surrounding flames died out.",
            "The fire envoy {foe} buckled and went dark." } },
    ["anub'shiah"] = {
        hook = "hooked mandibles",
        fall = {
            "{foe} wrapped {who} in thick webbing and slammed the bundle down.",
            "Shadow bolts from {foe} battered {who} down.",
            "{foe}'s hooked mandibles tore into {who}'s side and pinned the legs." },
        own = {
            "{foe} bound {who} tight in sticky silk and dragged the quarry down.",
            "{foe}'s venomous bite left {who} twitching." },
        kill = {
            "{foe} curled onto its back with chitin legs twitching.",
            "The giant nerubian {foe} crashed down and cracked its dark shell." } },
    ["bael'gar"] = {
        hook = "molten fists",
        fall = {
            "{foe}'s molten fists hammered {who} flat.",
            "Splashing magma from {foe} burned {who} off both feet.",
            "{foe} backhanded {who} down with a fist of glowing rock." },
        own = {
            "{foe} crushed {who} beneath a massive forearm of cooling magma.",
            "A wave of molten slag from {foe} dropped {who} down." },
        kill = {
            "{foe} cracked apart like cooling slag and crumbled.",
            "The molten giant {foe} toppled forward with a thunderous crash." } },
    ["emperor dagran thaurissan"] = {
        hook = "royal warhammer",
        fall = {
            "{foe}'s royal warhammer caught {who} square in the shoulder.",
            "Wreathed in dark fire, {foe} smashed {who} down.",
            "{foe} swung a blistering hammer blow that sent {who} sprawling." },
        own = {
            "{foe} drove {who} down with a thunderous hammer strike.",
            "Blazing wrath from {foe} scorched {who} down before the throne." },
        kill = {
            "{foe} pitched forward as his royal hammer clattered free.",
            "The Dark Iron ruler {foe} slumped and moved no more." } },
    ["eviscerator"] = {
        hook = "wicked claws",
        fall = {
            "{foe}'s wicked claws raked across {who}'s back and tore the legs out.",
            "A volley of dark bolts from {foe} blasted {who} down.",
            "{foe} lunged onto {who} with snarling jaws and pinned the shoulders flat." },
        own = {
            "{foe} shredded {who}'s side with a savage flurry of claws.",
            "Shadow fire and fangs from {foe} left {who} sprawled." },
        kill = {
            "{foe} gave one ragged snarl before collapsing.",
            "The savage worgen {foe} rolled limp." } },
    ["fineous darkvire"] = {
        hook = "forging mace",
        fall = {
            "{foe}'s forging mace cracked against the temple and dropped {who} cold.",
            "Searing holy light from {foe} burned {who} down beside the workbenches.",
            "{foe} clubbed {who} across the knees with a blunt artisan's hammer." },
        own = {
            "{foe} laid {who} flat with a ringing blow from his forging mace.",
            "{foe}'s blinding radiance seared {who} down." },
        kill = {
            "{foe} slumped beside his drafts and dropped his heavy mace.",
            "The chief architect {foe} toppled backward." } },
    ["general angerforge"] = {
        hook = "notched greatsword",
        fall = {
            "{foe}'s notched greatsword cleaved through the guard and battered {who} down.",
            "In a blind rage, {foe} hacked {who} down.",
            "{foe} drove a brutal pommel strike into {who}'s jaw and followed with the blade." },
        own = {
            "{foe} cut {who} down with two furious sweeps of his greatsword.",
            "{foe}'s relentless blade work left {who} sprawled at his boots." },
        kill = {
            "{foe} sank to one knee and pitched face-first beside his greatsword.",
            "The Dark Iron commander {foe} crashed." } },
    ["golem lord argelmach"] = {
        hook = "crackling lightning",
        fall = {
            "Arcing lightning from {foe} jolted {who} off both feet.",
            "{foe}'s static barrier shocked {who} stiff with every strike.",
            "{foe} blasted {who} backward with a blinding fork of chain lightning." },
        own = {
            "{foe} grounded a bolt of crackling lightning straight into {who}.",
            "Sparks danced over {who} as {foe}'s shock wave knocked the breath loose." },
        kill = {
            "{foe} dropped amid sputtering sparks as his lightning faded out.",
            "{foe} collapsed beside his silent constructs." } },
    ["gorosh the dervish"] = {
        hook = "whirling axes",
        fall = {
            "{foe}'s whirling axes caught {who} in a blur of spinning blades.",
            "Frothing with fury, {foe} chopped {who} down.",
            "{foe} spun into {who} with both axes and battered the knees out." },
        own = {
            "{foe} carved {who} down in a storm of whirling axe blows.",
            "One brutal cleave from {foe} left {who} bleeding." },
        kill = {
            "{foe} stumbled mid-spin and crashed face-down.",
            "The berserk orc {foe} dropped both axes and slumped." } },
    ["grizzle"] = {
        hook = "massive fists",
        fall = {
            "{foe} slammed down so hard {who} tumbled flat before the follow-up blow.",
            "{foe}'s massive fists battered {who} down.",
            "In a sudden frenzy, {foe} pounded {who} down." },
        own = {
            "{foe} flattened {who} with a sweeping blow like a falling boulder.",
            "A tremor and a crushing fist from {foe} put {who} down hard." },
        kill = {
            "{foe} swayed like a felled tree and crashed.",
            "The towering dire troll {foe} collapsed with a dull thud." } },
    ["hedrum the creeper"] = {
        hook = "venomous fangs",
        fall = {
            "{foe}'s venomous fangs sank into {who}'s shoulder and numbed the limbs.",
            "A burst of webbing from {foe} tangled {who}'s feet before the strike landed.",
            "{foe} skittered over {who} and drove poison deep into the flesh." },
        own = {
            "{foe} paralyzed {who} in thick silk and finished with a toxic bite.",
            "{foe}'s baneful venom dropped {who} stiff." },
        kill = {
            "{foe} hissed once and curled its hairy legs inward.",
            "The giant spider {foe} collapsed in a tangle of silk and legs." } },
    ["high interrogator gerstahn"] = {
        hook = "searing shadow",
        fall = {
            "{foe} wracked {who}'s mind with dark pain until the knees buckled.",
            "A piercing shriek from {foe} sent {who} reeling blindly.",
            "{foe}'s searing shadow burned through {who} and left the limbs twitching." },
        own = {
            "{foe} drained {who}'s strength with a cruel pulse of shadow.",
            "Tormenting curses from {foe} dropped {who} down." },
        kill = {
            "{foe} clutched at her throat and collapsed.",
            "The Dark Iron questioner {foe} slumped silent." } },
    ["houndmaster grebmar"] = {
        hook = "studded cudgel",
        fall = {
            "{foe}'s studded cudgel cracked across {who}'s ribs and knocked the wind out.",
            "Howling with bloodlust, {foe} clubbed {who} down beside the kennels.",
            "{foe} slammed a brutal blow into the temple and pinned {who}." },
        own = {
            "{foe} battered {who} down with his studded cudgel.",
            "A roaring rush from {foe} left {who} sprawled." },
        kill = {
            "{foe} dropped his cudgel and pitched forward.",
            "{foe} fell silent beside his cages." } },
    ["lord incendius"] = {
        hook = "blistering fire",
        fall = {
            "{foe} hurled {who} across the narrow platform with a fiery slam.",
            "A roaring pillar of flame from {foe} scorched {who} flat.",
            "{foe}'s blistering fire seared {who} down beside the black anvil." },
        own = {
            "{foe} knocked {who} sprawling with a crashing blow of living flame.",
            "Swirling fire storms from {foe} burned {who} down." },
        kill = {
            "{foe} scattered into dying embers around the black anvil.",
            "The fire elemental {foe} flared bright once and crumbled into ash." } },
    ["lord roccor"] = {
        hook = "crushing boulders",
        fall = {
            "{foe}'s crushing boulders hammered {who} flat.",
            "A sudden earth shock from {foe} jolted {who} off both feet.",
            "{foe} smashed a jagged fist of granite into {who}'s back." },
        own = {
            "{foe} battered {who} down with fists of living rock.",
            "A tremor from {foe} tripped {who} into a crushing slam." },
        kill = {
            "{foe} shattered into a heap of lifeless rubble.",
            "{foe} broke apart and rolled quiet." } },
    ["magmus"] = {
        hook = "molten stone fists",
        fall = {
            "{foe}'s molten stone fists pounded {who} flat.",
            "Jetting flames from the walls and {foe}'s slam scorched {who} down.",
            "{foe} swept {who} aside with a glowing forearm of fused rock." },
        own = {
            "{foe} crushed {who} down with a fist of red-hot stone.",
            "Blistering heat and {foe}'s heavy blow left {who} down." },
        kill = {
            "{foe} cracked down the middle and collapsed into cooling slag.",
            "The gate guardian {foe} toppled backward with an earth-shaking boom." } },
    ["ok'thor the breaker"] = {
        hook = "crackling arcane bolts",
        fall = {
            "{foe}'s crackling arcane bolts blasted {who} backward.",
            "After turning {who} into a helpless sheep, {foe} shattered the stillness with fire.",
            "{foe} loosed a blinding arcane burst that dropped {who} down." },
        own = {
            "{foe} knocked {who} off both feet with a thunderous arcane blast.",
            "Raw spellfire from {foe} left {who} smoking." },
        kill = {
            "{foe} swayed on massive legs and crashed.",
            "The ogre mage {foe} collapsed as his arcane glow winked out." } },
    ["panzor the invincible"] = {
        hook = "obsidian fists",
        fall = {
            "{foe}'s obsidian fists battered {who} down in the foundry.",
            "Blunt stone knuckles from {foe} cracked across {who}'s shoulder.",
            "{foe} marched straight through the guard and slammed {who} flat." },
        own = {
            "{foe} hammered {who} down with unyielding stone fists.",
            "A crushing blow from {foe} left {who} sprawling beside the molds." },
        kill = {
            "{foe} fractured along dark seams and crumbled.",
            "The foundry golem {foe} froze mid-stride and toppled apart." } },
    ["princess moira bronzebeard"] = {
        hook = "searing shadow",
        fall = {
            "{foe} blasted {who}'s mind with a sharp lance of shadow.",
            "Dark curses from {foe} sapped {who}'s strength until the knees gave way.",
            "{foe} struck {who} down with a sudden burst of royal spite and shadow." },
        own = {
            "{foe}'s shadow magic wracked {who} down.",
            "A stinging mind blast from {foe} dropped {who} to one knee and then flat." },
        kill = {
            "{foe} sank and fell still.",
            "{foe} slumped down beside the high throne." } },
    ["pyromancer loregrain"] = {
        hook = "scorching fire",
        fall = {
            "{foe}'s scorching fire blistered {who} down before the shrine.",
            "A flame shock from {foe} seared {who}'s side and knocked the breath out.",
            "{foe} blasted {who} backward with a roaring burst of molten flame." },
        own = {
            "{foe} burned {who} down with a volley of fire bolts.",
            "Searing cinders from {foe} dropped {who} smoking." },
        kill = {
            "{foe} collapsed as his flame totems burned out.",
            "{foe} fell silent in a cloud of ash." } },
    ["verek"] = {
        hook = "crushing jaws",
        fall = {
            "{foe}'s crushing jaws clamped onto the leg and dragged {who} down.",
            "A snarling lunge from {foe} bowled {who} flat.",
            "{foe} tore into {who}'s shoulder with heavy fangs and pinned the quarry." },
        own = {
            "{foe} knocked {who} sprawling and sank fierce fangs into the side.",
            "Paws and jaws from {foe} pinned {who} flat." },
        kill = {
            "{foe} let out a low whine and collapsed.",
            "The prison hound {foe} rolled onto its side and lay still." } },
    ["warder stilgiss"] = {
        hook = "biting frost",
        fall = {
            "{foe}'s biting frost froze {who}'s feet before a shard struck home.",
            "A howling blizzard from {foe} pelted {who} down outside the vault.",
            "{foe} shattered {who}'s guard with a jagged lance of blue ice." },
        own = {
            "{foe} chilled {who} stiff with frost.",
            "Icy bolts from {foe} left {who} shivering flat." },
        kill = {
            "{foe} slumped down as the creeping frost melted away.",
            "{foe} pitched forward." } },
    ["watchman doomgrip"] = {
        hook = "notched waraxe",
        fall = {
            "{foe}'s notched waraxe cleaved into the shoulder and dropped {who}.",
            "{foe} battered {who} down beside the ironbound relic coffers.",
            "A heavy axe sweep from {foe} knocked {who}'s legs out." },
        own = {
            "{foe} cut {who} down with a brutal swing of his waraxe.",
            "{foe}'s heavy blade work left {who} sprawling before the coffers." },
        kill = {
            "{foe} dropped his waraxe and collapsed beside the relic coffers.",
            "{foe} pitched flat." } },
}

Lords {
    place = "lower blackrock spire",
    ["bannok grimaxe"] = {
        hook = "jagged handaxe",
        fall = {
            "{foe}'s jagged handaxe hacked deep into the shoulder and dropped {who}.",
            "{foe} battered {who} backward.",
            "A vicious upward chop from {foe} caught {who} beneath the chin." },
        own = {
            "{foe} chopped {who} down with two fast blows of his handaxe.",
            "{foe}'s notched blade left {who} sprawling." },
        kill = {
            "{foe} sank to his knees and pitched forward over his handaxe.",
            "The scarred orc {foe} crashed and lay still." } },
    ["burning felguard"] = {
        hook = "flaming cleaver",
        fall = {
            "{foe}'s flaming cleaver slammed {who} flat.",
            "Green fire and heavy hooves from {foe} trampled {who} down.",
            "{foe} swung a massive burning blade that knocked {who} down." },
        own = {
            "{foe} scorched and battered {who} down with his flaming cleaver.",
            "A thunderous blow from {foe} left {who} smoking." },
        kill = {
            "{foe} collapsed in a burst of green sparks and fading brimstone.",
            "The towering demon {foe} crashed down and dissolved into ash." } },
    ["crystal fang"] = {
        hook = "crystalline fangs",
        fall = {
            "{foe}'s crystalline fangs pierced {who}'s side and numbed the limbs.",
            "Thick webbing from {foe} snared {who}'s ankles before the strike landed.",
            "{foe} dropped from the shadows and pinned {who} flat." },
        own = {
            "{foe} sank glassy fangs into {who} and left the limbs twitching.",
            "Silk and venom from {foe} brought {who} down in the dark." },
        kill = {
            "{foe} curled its pale legs inward with a faint crystalline chime.",
            "The giant spider {foe} rolled limp." } },
    ["ghok bashguud"] = {
        hook = "spiked mace",
        fall = {
            "{foe}'s spiked mace battered {who} down in a sudden frenzy.",
            "{foe} slammed {who} backward with a heavy bash and followed with his mace.",
            "A crushing overhead blow from {foe} flattened {who}." },
        own = {
            "{foe} hammered {who} down with his spiked mace.",
            "Furious swings from {foe} left {who} bruised and flat." },
        kill = {
            "{foe} dropped his spiked mace and toppled.",
            "The Blackrock warrior {foe} slumped down and moved no more." } },
    ["gizrul the slavener"] = {
        hook = "slavering jaws",
        fall = {
            "{foe}'s slavering jaws clamped onto the shoulder and shook {who} loose.",
            "{foe} lunged onto {who} with heavy paws and pinned the back flat.",
            "A savage bite from {foe} tore into {who}'s leg and dropped the quarry." },
        own = {
            "{foe} bowled {who} flat and sank crushing jaws into the ribs.",
            "Claws and fangs from {foe} left {who} sprawled." },
        kill = {
            "{foe} whimpered once and collapsed.",
            "The massive dark worg {foe} rolled onto its side and went still." } },
    ["halycon"] = {
        hook = "white fangs",
        fall = {
            "{foe}'s white fangs tore across the arm and dragged {who} down.",
            "{foe} pounced onto {who} with a bone-rattling snap of her jaws.",
            "A ferocious lunge from {foe} knocked {who} flat." },
        own = {
            "{foe} pinned {who} beneath heavy white paws and bit down hard.",
            "{foe}'s savage jaws left {who} bleeding." },
        kill = {
            "{foe} sank down beside her den and let out one last breath.",
            "The white worg matron {foe} collapsed." } },
    ["highlord omokk"] = {
        hook = "massive stone club",
        fall = {
            "{foe}'s massive stone club sent {who} flying.",
            "{foe} smashed {who} into the rock like a rag doll.",
            "One thunderous club swing from {foe} flattened {who}." },
        own = {
            "{foe} battered {who} off both feet with his massive stone club.",
            "A ground-shaking slam from {foe} left {who} crushed." },
        kill = {
            "{foe} toppled backward with a heavy crash.",
            "{foe} slumped down beside his giant club." } },
    ["mother smolderweb"] = {
        hook = "dripping fangs",
        fall = {
            "{foe}'s dripping fangs injected burning venom straight into {who}'s neck.",
            "Sticky webs from {foe} bound {who}'s arms before the bite landed.",
            "{foe} skittered over {who} and pinned the limbs in a tangle of silk." },
        own = {
            "{foe} wrapped {who} in webbing and sank venomous fangs into the shoulder.",
            "Toxic venom from {foe} dropped {who} stiff." },
        kill = {
            "{foe} shuddered across all eight legs and collapsed in her webs.",
            "The giant spider {foe} curled inward and went still." } },
    ["overlord wyrmthalak"] = {
        hook = "broad warblade",
        fall = {
            "{foe}'s broad warblade cleaved into {who}'s side and knocked the breath out.",
            "{foe} roared a battle shout and battered {who} flat.",
            "A sweeping strike from {foe} cut {who}'s legs out beneath the weight." },
        own = {
            "{foe} hammered {who} down with brutal strokes of his warblade.",
            "{foe}'s heavy blade work left {who} sprawled." },
        kill = {
            "{foe} sank to one knee and pitched forward onto his warblade.",
            "{foe} crashed." } },
    ["quartermaster zigris"] = {
        hook = "hooked blade",
        fall = {
            "{foe}'s hooked blade sliced across the ribs and dropped {who}.",
            "{foe} fired a close-range shot that knocked {who} flat.",
            "A dirty lunging cut from {foe} caught {who} off balance." },
        own = {
            "{foe} cut {who} down amid crates and scattered gear.",
            "A sharp blow from {foe} left {who} sprawled." },
        kill = {
            "{foe} tumbled backward over his supply crates and lay still.",
            "{foe} slumped." } },
    ["shadow hunter vosh'gajin"] = {
        hook = "cursed hexes",
        fall = {
            "{foe}'s cursed hexes twisted {who}'s limbs before a shadow bolt struck.",
            "Dark voodoo magic from {foe} sapped {who}'s strength.",
            "{foe} hurled a crackling curse that dropped {who} flat." },
        own = {
            "{foe} hexed {who} helpless with a blast of shadow.",
            "Stinging curses from {foe} left {who} twitching." },
        kill = {
            "{foe} dropped her staff and collapsed in a whisper of fading curses.",
            "{foe} pitched forward." } },
    ["urok doomhowl"] = {
        hook = "spiked warclub",
        fall = {
            "{foe}'s spiked warclub slammed {who} down with a dull crack.",
            "{foe} bellowed and battered {who} down beside the summoning runes.",
            "A sweeping blow from {foe} hurled {who} down." },
        own = {
            "{foe} crushed {who} down beneath his spiked warclub.",
            "Brute strength from {foe} left {who} flattened." },
        kill = {
            "{foe} crashed onto the runes with a groan that rattled the walls.",
            "The summoned ogre warlord {foe} toppled flat and moved no more." } },
    ["war master voone"] = {
        hook = "whirling axes",
        fall = {
            "{foe}'s whirling axes battered {who} down with rapid, brutal strikes.",
            "{foe} hurled a spinning axe that caught {who} square in the shoulder.",
            "A sudden snap kick and axe blow from {foe} dropped {who} flat." },
        own = {
            "{foe} overwhelmed {who} in a flurry of chopping axe blows.",
            "Tusk and blade from {foe} left {who} sprawled." },
        kill = {
            "{foe} pitched forward onto his axes and slumped still.",
            "{foe} collapsed." } },
}

Lords {
    place = "upper blackrock spire",
    ["general drakkisath"] = {
        hook = "blazing halberd",
        fall = {
            "{foe}'s blazing halberd cleaved into the shoulder and knocked {who} flat.",
            "A torrent of dragonfire from {foe} scorched {who} down.",
            "{foe} smashed {who} backward with a sweeping blow of his halberd." },
        own = {
            "{foe} burned and battered {who} down with flame and halberd.",
            "Draconic wrath from {foe} left {who} smoking." },
        kill = {
            "{foe} crashed as his blazing halberd clattered free.",
            "{foe} collapsed with a heavy, shuddering thud." } },
    ["goraluk anvilcrack"] = {
        hook = "forging hammer",
        fall = {
            "{foe}'s forging hammer cracked across the ribs and dropped {who}.",
            "{foe} swung a glowing hammer blow that knocked {who} flat.",
            "A heavy backhand from {foe} sent {who} sprawling beside the forge." },
        own = {
            "{foe} hammered {who} down like hot iron on an anvil.",
            "{foe}'s heavy smithing hammer left {who} dazed and flat." },
        kill = {
            "{foe} slumped beside his forge and let his hammer drop.",
            "The Blackrock master smith {foe} pitched forward." } },
    ["gyth"] = {
        hook = "chromatic breath",
        fall = {
            "{foe}'s chromatic breath washed over {who} in a storm of fire and frost.",
            "{foe} lashed {who} down with a spiked draconic tail.",
            "Claws and scorching breath from {foe} flattened {who}." },
        own = {
            "{foe} blasted {who} down with a roaring gout of chromatic flame.",
            "Talons and dragonfire from {foe} left {who} sprawled." },
        kill = {
            "{foe} folded its scarred wings and crashed heavily.",
            "The chromatic drake {foe} slumped down with smoke curling from its jaws." } },
    ["jed runewatcher"] = {
        hook = "shadow bolts",
        fall = {
            "{foe}'s shadow bolts hammered {who} down along the narrow balcony.",
            "Dark curses from {foe} ate at {who}'s strength until the legs buckled.",
            "{foe} blasted {who} backward with a searing lance of shadow." },
        own = {
            "{foe} dropped {who} down with a volley of shadow bolts.",
            "Fel magic from {foe} left {who} crumpled." },
        kill = {
            "{foe} staggered and collapsed.",
            "The Blackrock warlock {foe} slumped flat." } },
    ["lord valthalak"] = {
        hook = "spectral runeblade",
        fall = {
            "{foe}'s spectral runeblade sheared through {who}'s guard with freezing shadow.",
            "A wave of ghostly wrath from {foe} blasted {who} down.",
            "{foe} drove a chilling spectral blade into {who}'s side." },
        own = {
            "{foe} cut {who} down with a sweeping arc of his spectral blade.",
            "Necrotic chill from {foe} left {who} motionless." },
        kill = {
            "{foe} dissolved into wisps of pale smoke as his spectral blade vanished.",
            "The vengeful spirit {foe} faded out with a hollow sigh." } },
    ["pyroguard emberseer"] = {
        hook = "living magma",
        fall = {
            "{foe}'s living magma seared {who} flat.",
            "A nova of roaring flame from {foe} blasted {who} off both feet.",
            "{foe} slammed a burning fist into {who}'s shoulder and left blisters." },
        own = {
            "{foe} scorched {who} down with a blinding burst of bound fire.",
            "Swirling embers from {foe} left {who} smoking." },
        kill = {
            "{foe} shattered into cooling cinders.",
            "The fire giant {foe} flared bright once and collapsed into ash." } },
    ["solakar flamewreath"] = {
        hook = "searing claws",
        fall = {
            "{foe}'s searing claws raked across {who}'s chest and knocked the wind out.",
            "A burst of black dragonfire from {foe} scorched {who} down among the eggs.",
            "{foe} slammed {who} backward with a heavy tail swipe." },
        own = {
            "{foe} battered {who} down with scorching claws and dragonfire.",
            "Flame and talons from {foe} left {who} sprawled in the rookery." },
        kill = {
            "{foe} crashed down amid scattered eggshells and dying embers.",
            "The dragonspawn keeper {foe} slumped flat." } },
    ["the beast"] = {
        hook = "two snapping heads",
        fall = {
            "{foe}'s two snapping heads tore at {who} from both sides at once.",
            "A fiery blast from {foe} knocked {who} flat before heavy paws pinned the back.",
            "{foe} shook {who} like a rag in its blazing jaws and flung the limbs wide." },
        own = {
            "{foe} crushed {who} beneath massive burning paws and twin jaws.",
            "Scorching breath and fangs from {foe} left {who} flat." },
        kill = {
            "{foe} collapsed with both heads thudding.",
            "{foe} slumped down as its inner fire dimmed." } },
    ["warchief rend blackhand"] = {
        hook = "twin warblades",
        fall = {
            "{foe}'s twin warblades carved across {who}'s ribs in a furious flurry.",
            "{foe} bellowed and battered {who} down.",
            "A brutal downward chop from {foe} split the guard and dropped {who}." },
        own = {
            "{foe} cut {who} down with savage strokes of his twin blades.",
            "{foe}'s relentless fury left {who} bleeding." },
        kill = {
            "{foe} sank to his knees and pitched forward.",
            "{foe} crashed down and lay still." } },
}

Lords {
    place = "stratholme",
    ["archivist galford"] = {
        hook = "scorching fire",
        fall = {
            "{foe}'s scorching fire blasted {who} backward among the burning bookshelves.",
            "A sudden burst of flame from {foe} seared {who} down.",
            "{foe} hurled a roaring fireball that dropped {who} smoking." },
        own = {
            "{foe} burned {who} down with a blinding volley of Scarlet fire.",
            "Blistering flames from {foe} left {who} sprawled amid fallen tomes." },
        kill = {
            "{foe} collapsed beside his burning shelves as the flames died down.",
            "{foe} slumped flat." } },
    ["balnazzar"] = {
        hook = "demonic claws",
        fall = {
            "{foe}'s demonic claws tore across {who}'s shoulder with dark shadow fire.",
            "A wave of mind-rending dread from {foe} dropped {who} down.",
            "{foe} slammed {who} backward with a sweep of massive bat-like wings and claws." },
        own = {
            "{foe} slashed {who} down with a brutal rake of demonic claws.",
            "Shadow fire from {foe} left {who} crumpled." },
        kill = {
            "{foe} staggered back and vanished in a roar of collapsing shadow.",
            "The dread lord {foe} crashed as his dark aura broke." } },
    ["baroness anastari"] = {
        hook = "piercing wail",
        fall = {
            "{foe}'s piercing wail rattled {who}'s skull until the knees gave way.",
            "Freezing spectral hands from {foe} drained the warmth from {who}'s chest.",
            "{foe} swept through {who} with a shriek that buckled the knees." },
        own = {
            "{foe} shrieked {who} down in a chill wave of dread.",
            "Ghostly shadow from {foe} froze {who} flat." },
        kill = {
            "{foe} dissolved into thin mist with one last fading wail.",
            "The haunted banshee {foe} drifted apart into nothing." } },
    ["cannon master willey"] = {
        hook = "blasting cannonballs",
        fall = {
            "{foe}'s blasting cannonballs blew {who} off both feet across the courtyard.",
            "{foe} clubbed {who} down with a heavy ramrod when the smoke cleared.",
            "Shrapnel and thunder from {foe}'s guns flattened {who}." },
        own = {
            "{foe} knocked {who} sprawling with a point-blank cannon blast.",
            "Smoke and iron shot from {foe} left {who} flat." },
        kill = {
            "{foe} slumped beside his smoking cannons and moved no more.",
            "{foe} pitched forward." } },
    ["hearthsinger forresten"] = {
        hook = "haunting notes",
        fall = {
            "{foe}'s haunting notes lulled {who}'s limbs heavy before a chill bolt struck.",
            "A ghostly arrow from {foe} pierced {who}'s shoulder in the ruined street.",
            "{foe} played a piercing trill that dropped {who} down." },
        own = {
            "{foe} struck {who} down with a cold phantom shot.",
            "Spectral magic from {foe} left {who} lying on the ruined street." },
        kill = {
            "{foe} dropped his spectral flute and faded into the smoky air.",
            "The ghostly minstrel {foe} drifted apart." } },
    ["magistrate barthilas"] = {
        hook = "notched greatsword",
        fall = {
            "{foe}'s notched greatsword cleaved into {who}'s side and knocked the breath out.",
            "{foe} battered {who} down with furious undead strength.",
            "A brutal downward slash from {foe} dropped {who} before the gate." },
        own = {
            "{foe} cut {who} down with two heavy sweeps of his greatsword.",
            "{foe}'s relentless blade left {who} sprawled on the burning street." },
        kill = {
            "{foe} sank as his greatsword clattered from dead hands.",
            "{foe} collapsed flat before the inner gate." } },
    ["maleki the pallid"] = {
        hook = "necrotic frost",
        fall = {
            "{foe}'s necrotic frost locked {who}'s joints stiff before a dark bolt landed.",
            "A swirling ice tomb from {foe} froze {who} solid.",
            "{foe} blasted {who} backward with a crackling lance of grave-cold magic." },
        own = {
            "{foe} chilled {who} to the bone.",
            "Frost and shadow from {foe} left {who} motionless." },
        kill = {
            "{foe} crumpled in his dark robes as the frost around him cracked.",
            "The gaunt necromancer {foe} pitched forward." } },
    ["malor the zealous"] = {
        hook = "blazing mace",
        fall = {
            "{foe}'s blazing mace cracked across {who}'s shoulder with zealous fury.",
            "Searing holy fire from {foe} burned {who} down in the Scarlet bastion.",
            "{foe} hammered {who} flat with a heavy overhead blow." },
        own = {
            "{foe} battered {who} down with his blazing mace.",
            "{foe}'s zealous blows left {who} bruised and flat." },
        kill = {
            "{foe} sank to his knees and toppled beside his fallen mace.",
            "The fanatical warrior {foe} collapsed." } },
    ["nerub'enkan"] = {
        hook = "chitinous pincers",
        fall = {
            "{foe}'s chitinous pincers clamped onto the leg and slammed {who} down.",
            "Dark shadow bolts from {foe} battered {who} down.",
            "{foe} pinned {who} beneath heavy insectoid legs and bit down hard." },
        own = {
            "{foe} crushed {who} down with snapping pincers and dark magic.",
            "Chitin and shadow from {foe} left {who} sprawled." },
        kill = {
            "{foe} rolled onto its scarred shell with legs twitching in the air.",
            "The undead nerubian {foe} crashed down and lay still." } },
    ["postmaster malown"] = {
        hook = "heavy wooden mallet",
        fall = {
            "{foe}'s heavy wooden mallet brained {who} flat.",
            "{foe} stamped {who} down into the street with a roaring undead fury.",
            "One thunderous mallet swing from {foe} knocked {who} clean off both feet." },
        own = {
            "{foe} flattened {who} onto the street like an overdue parcel.",
            "{foe}'s heavy mallet left {who} seeing stars." },
        kill = {
            "{foe} pitched forward beside his heavy mallet.",
            "{foe} collapsed amid scattered letters." } },
    ["ramstein the gorger"] = {
        hook = "meat-hook fists",
        fall = {
            "{foe}'s meat-hook fists pounded {who} down with sickening force.",
            "{foe} trampled straight over {who} in a lumbering, foul-smelling charge.",
            "A clubbing forearm from {foe} sent {who} skidding." },
        own = {
            "{foe} crushed {who} beneath his bloated, stitched bulk.",
            "{foe}'s heavy fists hammered {who} flat." },
        kill = {
            "{foe} toppled like a felled wall.",
            "The giant abomination {foe} collapsed in a heap of ruptured stitches." } },
    ["skul"] = {
        hook = "chilling claws",
        fall = {
            "{foe}'s chilling claws raked across {who}'s back out of the alley shadows.",
            "A freezing shadow bolt from {foe} dropped {who} down.",
            "{foe} lunged onto {who} with rattling bones and ice-cold talons." },
        own = {
            "{foe} slashed {who} down in the smoky gloom of the ruined street.",
            "Frost and bone claws from {foe} left {who} sprawled." },
        kill = {
            "{foe} clattered into a heap of dry bones.",
            "The skeletal phantom {foe} broke apart and lay still." } },
    ["stonespine"] = {
        hook = "granite talons",
        fall = {
            "{foe}'s granite talons tore into {who}'s shoulders from above.",
            "{foe} knocked {who} flat with a heavy sweep of stone-hard wings.",
            "A diving strike from {foe} pinned {who} down." },
        own = {
            "{foe} raked {who} with razor-sharp stone talons.",
            "Stone wings and claws from {foe} left {who} bruised." },
        kill = {
            "{foe} crashed down from the air and shattered.",
            "The stone-skinned gargoyle {foe} broke apart." } },
    ["the unforgiven"] = {
        hook = "spectral claws",
        fall = {
            "{foe}'s spectral claws tore through {who}'s chest with freezing malice.",
            "A shriek of pure hatred from {foe} dropped {who} down.",
            "{foe} rushed through {who} in a blur of pale rage and cold shadow." },
        own = {
            "{foe} chilled {who}'s heart stiff with a vengeful spectral strike.",
            "Freezing malice from {foe} left {who} crumpled on the street." },
        kill = {
            "{foe} dissolved into pale mist as its angry wail faded out.",
            "{foe} dispersed into the cold air." } },
    ["timmy the cruel"] = {
        hook = "filthy claws",
        fall = {
            "{foe}'s filthy claws shredded {who}'s arms in a frenzy of hunger.",
            "{foe} leaped onto {who}'s back and bore down.",
            "Rotted jaws and claws from {foe} tore {who} down in the courtyard." },
        own = {
            "{foe} mauled {who} down with rabid undead fury.",
            "{foe}'s jagged claws left {who} bleeding." },
        kill = {
            "{foe} slumped with one last ragged hiss.",
            "The hulking ghoul {foe} collapsed flat in the courtyard." } },
    ["ezra grimm"] = {
        hook = "heavy fists",
        fall = {
            "{foe}'s heavy fists cracked across {who}'s ribs and knocked the wind out.",
            "{foe} battered {who} down with undead strength.",
            "A blunt blow from {foe} flattened {who}." },
        own = {
            "{foe} pounded {who} down with his fists.",
            "One heavy swing from {foe} left {who} dazed." },
        kill = {
            "{foe} pitched forward and lay still.",
            "The undead shopkeeper {foe} collapsed and moved no more." } },
}

Lords {
    place = "scholomance",
    ["blood steward of kirtonos"] = {
        hook = "whipping lashes",
        fall = {
            "{foe}'s whipping lashes stung across {who}'s face and knocked the footing loose.",
            "Shadow fire from {foe} seared {who} down.",
            "{foe} struck {who} backward with a sharp flick of her barbed lash." },
        own = {
            "{foe} cut {who} down with stinging lashes and dark magic.",
            "{foe}'s barbed whip left {who} sprawled." },
        kill = {
            "{foe} let her lash fall and collapsed.",
            "The dark cultist {foe} crumpled down and lay still." } },
    ["darkmaster gandling"] = {
        hook = "necrotic runestaff",
        fall = {
            "{foe}'s necrotic runestaff blasted {who} across the lecture hall in dark fire.",
            "After hurling {who} into a locked study cell, {foe} finished the lesson with shadow.",
            "{foe} loosed a wave of arcane force that slammed {who} down." },
        own = {
            "{foe} struck {who} down with a lethal burst of dark magic.",
            "Shadow and spellfire from {foe} left {who} flat." },
        kill = {
            "{foe} slumped across his dark lectern as his runestaff rolled free.",
            "The headmaster {foe} collapsed in a swirl of robes." } },
    ["death knight darkreaver"] = {
        hook = "unholy runeblade",
        fall = {
            "{foe}'s unholy runeblade cleaved into {who}'s shoulder with necrotic chill.",
            "{foe}'s dark steed trampled {who} flat.",
            "A sweeping blow from {foe} knocked {who} down in a burst of shadow." },
        own = {
            "{foe} cut {who} down with a freezing stroke of his runeblade.",
            "Hooves and dark steel from {foe} left {who} sprawled." },
        kill = {
            "{foe} toppled from his dark saddle.",
            "{foe} crashed down and lay still." } },
    ["doctor theolen krastinov"] = {
        hook = "butcher's cleaver",
        fall = {
            "{foe}'s butcher's cleaver hacked deep into {who}'s shoulder.",
            "{foe} carved across {who}'s ribs with practiced, horrifying speed.",
            "A heavy downward chop from {foe} dropped {who} beside the operating tables." },
        own = {
            "{foe} sliced {who} down with two swift strokes of his cleaver.",
            "{foe}'s bloodstained blade left {who} sprawled." },
        kill = {
            "{foe} slumped across his own bloodstained table and dropped his cleaver.",
            "The school butcher {foe} collapsed." } },
    ["instructor malicia"] = {
        hook = "venomous blades",
        fall = {
            "{foe}'s venomous blades sliced across {who}'s side before dark magic struck.",
            "{foe} crippled {who}'s legs with a low strike and followed with shadow.",
            "A rapid flurry from {foe} dropped {who} down." },
        own = {
            "{foe} cut {who} down with swift, poisoned strokes.",
            "Shadow and blades from {foe} left {who} sprawled." },
        kill = {
            "{foe} staggered back and collapsed.",
            "{foe} slumped down and lay silent." } },
    ["jandice barov"] = {
        hook = "phantom blades",
        fall = {
            "{foe}'s phantom blades struck {who} from every side at once in a blur of copies.",
            "A curse of dark shadow from {foe} sapped {who}'s strength.",
            "{foe} and her illusions battered {who} down before anyone could pick the real one." },
        own = {
            "{foe} overwhelmed {who} amid a ring of identical phantom blades.",
            "Illusion and shadow from {foe} left {who} flat." },
        kill = {
            "{foe} collapsed as every phantom copy vanished into smoke.",
            "The necromancer {foe} fell still." } },
    ["kirtonos the herald"] = {
        hook = "razor talons",
        fall = {
            "{foe}'s razor talons tore into {who}'s shoulders on the windswept porch.",
            "{foe} battered {who} flat with a heavy sweep of leathery wings.",
            "A diving slash from {foe} pinned {who} down." },
        own = {
            "{foe} shredded {who}'s back with a savage swoop of razor talons.",
            "Wings and claws from {foe} left {who} sprawled." },
        kill = {
            "{foe} folded its huge bat-like wings and crashed.",
            "{foe} collapsed flat and moved no more." } },
    ["kormok"] = {
        hook = "bone shards",
        fall = {
            "{foe}'s bone shards tore into {who}'s chest in a rattling storm.",
            "Dark shadow bolts from {foe} blasted {who} backward beside the brazier.",
            "{foe} chilled {who} stiff with necrotic magic." },
        own = {
            "{foe} pelted {who} down with razor-sharp shards of flying bone.",
            "Shadow and bone from {foe} left {who} crumpled." },
        kill = {
            "{foe} shattered into a clattering pile of dry bones beside the brazier.",
            "The skeletal mage {foe} collapsed in its tattered robes." } },
    ["lady illucia barov"] = {
        hook = "twisting shadow",
        fall = {
            "{foe}'s twisting shadow wracked {who}'s mind until the legs gave way.",
            "A dark curse from {foe} drained {who}'s breath.",
            "{foe} blasted {who} backward with a sharp burst of necrotic force." },
        own = {
            "{foe} dropped {who} down with a cruel pulse of shadow.",
            "Dark sorcery from {foe} left {who} motionless." },
        kill = {
            "{foe} slumped down in her dark finery and moved no more.",
            "The undead noblewoman {foe} collapsed." } },
    ["lord alexei barov"] = {
        hook = "unholy aura",
        fall = {
            "{foe}'s unholy aura seared {who}'s flesh with every step closer.",
            "{foe} cleaved into {who}'s shoulder with a heavy, rune-etched blade.",
            "Dark decay from {foe} rotted {who}'s strength." },
        own = {
            "{foe} cut {who} down amid a suffocating cloud of unholy decay.",
            "Blade and blight from {foe} left {who} sprawled." },
        kill = {
            "{foe} pitched forward as his unholy aura died.",
            "The undead nobleman {foe} collapsed beside his ancestral tomb." } },
    ["lord blackwood"] = {
        hook = "frost-rimmed broadsword",
        fall = {
            "{foe}'s frost-rimmed broadsword cleaved into {who}'s side with numbing cold.",
            "{foe} battered {who} flat.",
            "A heavy overhead strike from {foe} knocked {who} down in the gloom." },
        own = {
            "{foe} cut {who} down with a freezing sweep of his broadsword.",
            "{foe}'s heavy blade left {who} chilled and flat." },
        kill = {
            "{foe} sank to one knee and toppled.",
            "The undead knight {foe} crashed down and lay still." } },
    ["lorekeeper polkelt"] = {
        hook = "searing acid",
        fall = {
            "{foe}'s searing acid blistered {who}'s skin and ate through the footing.",
            "{foe} clubbed {who} down with a heavy tome-bound staff.",
            "Noxious fumes and acid from {foe} dropped {who} gasping." },
        own = {
            "{foe} splashed {who} with burning acid.",
            "Corrosive brews from {foe} brought {who} down among the specimens." },
        kill = {
            "{foe} collapsed amid shattered glass jars and spilled reagents.",
            "{foe} slumped flat." } },
    ["marduk blackpool"] = {
        hook = "corrupted warhammer",
        fall = {
            "{foe}'s corrupted warhammer smashed into {who}'s shoulder with dark force.",
            "Shadow magic from {foe} seared {who} down.",
            "{foe} drove a heavy hammer blow into the ribs and dropped {who}." },
        own = {
            "{foe} battered {who} flat with his corrupted warhammer.",
            "Darkness and blunt force from {foe} left {who} flat." },
        kill = {
            "{foe} dropped his corrupted hammer and collapsed.",
            "The fallen paladin {foe} pitched forward and lay still." } },
    ["ras frostwhisper"] = {
        hook = "numbing frost",
        fall = {
            "{foe}'s numbing frost froze {who}'s limbs solid before a cold blast landed.",
            "A howling nova of ice from {foe} hurled {who} down.",
            "{foe} drove a jagged spear of grave-ice into {who}'s chest." },
        own = {
            "{foe} encased {who} in biting frost until the knees gave way.",
            "Freezing lich magic from {foe} left {who} stiff." },
        kill = {
            "{foe} shattered into dry bones and falling rime.",
            "The lich {foe} collapsed in a clatter of frozen robes." } },
    ["rattlegore"] = {
        hook = "crushing bone fists",
        fall = {
            "{foe}'s crushing bone fists hammered {who} flat.",
            "{foe} swept {who} off both feet with a massive, rattling forearm.",
            "A thunderous slam from {foe} knocked the breath clean out of {who}." },
        own = {
            "{foe} pounded {who} down with giant fists of bone.",
            "{foe}'s massive frame crushed {who} down in the cellar." },
        kill = {
            "{foe} collapsed into a sprawling mountain of clattering bones.",
            "The bone giant {foe} broke apart." } },
    ["the ravenian"] = {
        hook = "tearing jaws",
        fall = {
            "{foe}'s tearing jaws clamped onto the shoulder and dragged {who} down.",
            "{foe} knocked {who} sprawling with a heavy, stitched limb.",
            "Rotted fangs and claws from {foe} pinned {who} flat." },
        own = {
            "{foe} mauled {who} down with monstrous undead strength.",
            "{foe}'s savage jaws left {who} bruised and flat." },
        kill = {
            "{foe} slumped with a low, rattling groan.",
            "{foe} collapsed and moved no more." } },
    ["vectus"] = {
        hook = "blistering flame",
        fall = {
            "{foe}'s blistering flame scorched {who} across the dragonkin hatchery.",
            "A roaring burst of fire from {foe} knocked {who} flat.",
            "{foe} seared {who}'s chest with a close-range wave of heat." },
        own = {
            "{foe} burned {who} down in a storm of fire and ash.",
            "Scorching spells from {foe} left {who} smoking." },
        kill = {
            "{foe} collapsed beside his hatchlings as the flames died out.",
            "The undead pyromancer {foe} pitched forward." } },
}

Lords {
    place = "dire maul",
    ["alzzin the wildshaper"] = {
        hook = "shifting claws",
        fall = {
            "{foe}'s shifting claws tore across {who}'s back in a blur of beast and thorn.",
            "In wolf form, {foe} lunged onto {who} and pinned the shoulders flat.",
            "{foe} lashed {who} down with thorny vines before striking with savage fangs." },
        own = {
            "{foe} mauled {who} down with wild, shifting fury.",
            "Claws and thorns from {foe} left {who} sprawled in the ruins." },
        kill = {
            "{foe} collapsed back into his twisted satyr form and lay still.",
            "{foe} slumped down among the tangled roots." } },
    ["captain kromcrush"] = {
        hook = "notched battleaxe",
        fall = {
            "{foe}'s notched battleaxe cleaved into the shoulder and dropped {who}.",
            "{foe} roared a deafening shout and battered {who} down.",
            "A sweeping axe blow from {foe} knocked {who}'s legs out." },
        own = {
            "{foe} cut {who} down with a brutal overhead swing of his battleaxe.",
            "{foe}'s massive strength left {who} flattened." },
        kill = {
            "{foe} crashed beside his heavy battleaxe.",
            "{foe} slumped down and moved no more." } },
    ["cho'rush the observer"] = {
        hook = "crackling lightning",
        fall = {
            "{foe}'s crackling lightning blasted {who} backward.",
            "A surge of arcane fire from {foe} scorched {who} down beside the king.",
            "{foe} struck {who} with a blinding bolt that knocked the breath loose." },
        own = {
            "{foe} dropped {who} down with a sharp burst of spellfire.",
            "Arcane bolts from {foe} left {who} smoking." },
        kill = {
            "{foe} toppled sideways with a heavy thud.",
            "{foe} collapsed beside the fallen throne." } },
    ["guard fengus"] = {
        hook = "heavy warclub",
        fall = {
            "{foe}'s heavy warclub pounded {who} flat.",
            "{foe} swung a massive club blow that sent {who} skidding.",
            "One dull thump from {foe}'s club dropped {who} on the patrol path." },
        own = {
            "{foe} battered {who} down with his heavy ogre warclub.",
            "Brute force from {foe} left {who} sprawled." },
        kill = {
            "{foe} swayed like a cracked pillar and crashed.",
            "The ogre sentry {foe} toppled flat and moved no more." } },
    ["guard mol'dar"] = {
        hook = "spiked maul",
        fall = {
            "{foe}'s spiked maul slammed {who} down with bone-jarring force.",
            "{foe} backhanded {who} across the ruined archway and followed with his maul.",
            "A crushing downward blow from {foe} flattened {who}." },
        own = {
            "{foe} crushed {who} down beneath his heavy spiked maul.",
            "{foe}'s thunderous swing left {who} bruised and flat." },
        kill = {
            "{foe} dropped his spiked maul and pitched forward.",
            "{foe} collapsed with a heavy groan." } },
    ["guard slip'kik"] = {
        hook = "blunt cudgel",
        fall = {
            "{foe}'s blunt cudgel caught {who} square on the temple.",
            "{foe} blundered straight over {who} and slammed the cudgel down hard.",
            "A clumsy but crushing swing from {foe} flattened {who}." },
        own = {
            "{foe} brained {who} with his blunt cudgel.",
            "Heavy ogre bulk and a thick club from {foe} put {who} down flat." },
        kill = {
            "{foe} tripped over his own feet and crashed.",
            "The ogre sentry {foe} slumped down and lay still." } },
    ["hydrospawn"] = {
        hook = "crashing torrents",
        fall = {
            "{foe}'s crashing torrents swept {who} off both feet.",
            "A high-pressure geyser from {foe} hurled {who} down.",
            "{foe} pinned {who} beneath a churning wall of cold water." },
        own = {
            "{foe} battered {who} down with a roaring wave of water.",
            "Surging tides from {foe} left {who} gasping flat." },
        kill = {
            "{foe} lost its shape and splashed harmlessly.",
            "The water elemental {foe} collapsed into a spreading pool." } },
    ["illyanna ravenoak"] = {
        hook = "barbed arrows",
        fall = {
            "{foe}'s barbed arrows pierced {who}'s shoulder before her bear closed in.",
            "A volley of feathered shafts from {foe} pinned {who} down in the ruins.",
            "{foe} loosed a crippling shot into {who}'s leg and finished from afar." },
        own = {
            "{foe} dropped {who} down with two swift arrows.",
            "Sharp shafts from {foe} left {who} sprawled." },
        kill = {
            "{foe} dropped her bow and slumped.",
            "The undead ranger {foe} collapsed beside her fallen arrows." } },
    ["immol'thar"] = {
        hook = "flaming jaws",
        fall = {
            "{foe}'s flaming jaws clamped onto the side and flung {who}.",
            "A wave of eye-searing fel fire from {foe} scorched {who} down.",
            "{foe} trampled {who} beneath massive clawed paws and scorching breath." },
        own = {
            "{foe} mauled {who} flat with blazing jaws and heavy claws.",
            "Fel fire and fangs from {foe} left {who} smoking." },
        kill = {
            "{foe} crashed as its inner fel fire guttered out.",
            "The monstrous demon hound {foe} slumped down and lay still." } },
    ["king gordok"] = {
        hook = "royal waraxe",
        fall = {
            "{foe}'s royal waraxe cleaved down into {who}'s shoulder with kingly force.",
            "{foe} slammed {who} down with a massive backhand.",
            "A ground-shaking stomp and axe blow from {foe} flattened {who}." },
        own = {
            "{foe} cut {who} down with a thunderous sweep of his royal waraxe.",
            "{foe}'s massive strength left {who} crumpled before the ogre throne." },
        kill = {
            "{foe} toppled as his crown clattered.",
            "{foe} crashed down and moved no more." } },
    ["lethtendris"] = {
        hook = "shadow bolts",
        fall = {
            "{foe}'s shadow bolts blasted {who} backward.",
            "A searing curse from {foe} drained {who}'s strength onto the ruins.",
            "{foe} struck {who} down with a crackling lance of dark sorcery." },
        own = {
            "{foe} dropped {who} down with a volley of shadow bolts.",
            "Dark Highborne magic from {foe} left {who} flat." },
        kill = {
            "{foe} slumped in a swirl of tattered silk.",
            "The Highborne sorceress {foe} collapsed and lay silent." } },
    ["lord hel'nurath"] = {
        hook = "shadow flame",
        fall = {
            "{foe}'s shadow flame scorched {who} down beside the summoning glyphs.",
            "{foe} lashed {who} down with massive, clawed demonic hands.",
            "A wave of dark dread from {foe} dropped {who} down." },
        own = {
            "{foe} battered {who} flat with shadow flame and heavy claws.",
            "Demonic fury from {foe} left {who} smoking." },
        kill = {
            "{foe} staggered back and collapsed in a burst of fading shadow.",
            "{foe} crashed." } },
    ["magister kalendris"] = {
        hook = "mind-rending shadow",
        fall = {
            "{foe}'s mind-rending shadow wracked {who} until the knees buckled.",
            "A piercing blast of ghostly force from {foe} hurled {who} down the stairs.",
            "{foe} sapped {who}'s strength with a cold wave of spectral torment." },
        own = {
            "{foe} dropped {who} down with a lance of dark magic.",
            "Ghostly sorcery from {foe} left {who} motionless." },
        kill = {
            "{foe} dissolved into pale mist above the ancient stairs.",
            "{foe} drifted apart into nothing." } },
    ["prince tortheldrin"] = {
        hook = "arcane whirlwind",
        fall = {
            "{foe}'s arcane whirlwind battered {who} down.",
            "{foe} cleaved into {who}'s shoulder with a blade humming with arcane force.",
            "A blinding burst of Highborne magic from {foe} knocked {who} flat." },
        own = {
            "{foe} cut {who} down with swift, arcane-charged strokes.",
            "Spellfire and steel from {foe} left {who} sprawled." },
        kill = {
            "{foe} sank to his knees and pitched forward.",
            "{foe} collapsed and lay still." } },
    ["pusillin"] = {
        hook = "sneaky fireballs",
        fall = {
            "{foe}'s sneaky fireballs singed {who} flat at the end of a long chase.",
            "{foe} cackled and blasted {who} in the back with a sudden gout of flame.",
            "A surprisingly vicious fireball from {foe} knocked {who} off both feet." },
        own = {
            "{foe} scorched {who} down with a point-blank fireball.",
            "Giggling behind a wall of flame, {foe} left {who} smoking." },
        kill = {
            "{foe} let out a shrill squeak and collapsed face-first.",
            "The imp thief {foe} stopped cackling and slumped flat." } },
    ["revanchion"] = {
        hook = "grave-cold touch",
        fall = {
            "{foe}'s grave-cold touch froze {who}'s chest stiff in the ruined halls.",
            "A wave of biting frost and shadow from {foe} dropped {who} down.",
            "{foe} swept through {who} with spectral chill that stopped the breath." },
        own = {
            "{foe} chilled {who} to the bone with a freezing phantom strike.",
            "Frost and shadow from {foe} left {who} crumpled." },
        kill = {
            "{foe} unraveled into cold mist and vanished.",
            "The Scourge wraith {foe} dispersed into thin air." } },
    ["stomper kreeg"] = {
        hook = "heavy boots",
        fall = {
            "{foe}'s heavy boots trampled {who} flat in a drunken, staggering rush.",
            "{foe} swung a sloshing keg and a meaty fist that knocked {who} sprawling.",
            "One staggering stomp from {foe} pinned {who} down." },
        own = {
            "{foe} flattened {who} with a drunken body slam.",
            "{foe}'s clumsy, crushing weight left {who} dazed." },
        kill = {
            "{foe} swayed sideways and crashed amid spilled brew.",
            "The drunken ogre {foe} slumped down and snored no more." } },
    ["tendris warpwood"] = {
        hook = "gnarled branches",
        fall = {
            "{foe}'s gnarled branches slammed {who} flat.",
            "Thick roots from {foe} tangled {who}'s legs before a heavy limb crashed down.",
            "{foe} swept {who} down with a trunk-thick arm." },
        own = {
            "{foe} crushed {who} down beneath heavy, twisted wooden limbs.",
            "Roots and bark from {foe} left {who} pinned." },
        kill = {
            "{foe} splintered down the trunk and crashed.",
            "The corrupted ancient {foe} toppled over in a shower of dry bark." } },
    ["tsu'zee"] = {
        hook = "shadowed daggers",
        fall = {
            "{foe}'s shadowed daggers slipped between {who}'s ribs from behind.",
            "After blinding {who}, {foe} struck cleanly from the dark.",
            "{foe} gouged {who} off balance and drove two cold blades into the back." },
        own = {
            "{foe} stepped out of the gloom and cut {who} down with twin daggers.",
            "Silent phantom blades from {foe} left {who} sprawled." },
        kill = {
            "{foe} dropped her twin daggers and faded.",
            "The shadowy assassin {foe} collapsed in a whisper of mist." } },
    ["zevrim thornhoof"] = {
        hook = "sacrificial shadow",
        fall = {
            "{foe}'s sacrificial shadow lifted {who} helpless before the knees gave way.",
            "A burst of dark magic from {foe} seared {who} down.",
            "{foe} gored {who} backward with curved horns and a blast of shadow." },
        own = {
            "{foe} drained {who}'s strength with dark ritual magic.",
            "Shadow and horns from {foe} left {who} crumpled." },
        kill = {
            "{foe} pitched forward and lay still.",
            "The satyr warlock {foe} collapsed." } },
}

Lords {
    place = "sunken temple",
    ["atal'alarion"] = {
        hook = "crushing stone fists",
        fall = {
            "{foe}'s crushing stone fists hammered {who} flat.",
            "A sweeping slam from {foe} hurled {who} down.",
            "{foe} stomped so hard {who} tumbled beneath a falling fist." },
        own = {
            "{foe} battered {who} down with massive fists of carved stone.",
            "A thunderous slam from {foe} left {who} bruised." },
        kill = {
            "{foe} cracked apart and collapsed blocks.",
            "The stone guardian {foe} toppled forward." } },
    ["avatar of hakkar"] = {
        hook = "blood-red lightning",
        fall = {
            "{foe}'s blood-red lightning jolted {who} off both feet.",
            "{foe} lashed {who} down with a coiling, winged tail.",
            "Venomous breath and dark magic from {foe} dropped {who} down." },
        own = {
            "{foe} struck {who} down with a searing bolt of blood magic.",
            "Fangs and crimson lightning from {foe} left {who} sprawled." },
        kill = {
            "{foe} shrieked once and dissolved into dark mist.",
            "{foe} crashed and faded away." } },
    ["dreamscythe"] = {
        hook = "emerald talons",
        fall = {
            "{foe}'s emerald talons raked across {who}'s shoulder on the temple ring.",
            "A cloud of noxious green breath from {foe} choked {who} down.",
            "{foe} knocked {who} flat with a heavy sweep of scaly wings." },
        own = {
            "{foe} slashed {who} down with razor-sharp draconic talons.",
            "Toxic breath and claws from {foe} left {who} gasping." },
        kill = {
            "{foe} folded its green wings and crashed heavily.",
            "The green drake {foe} slumped down with a low, rattling breath." } },
    ["hazzas"] = {
        hook = "snapping drake jaws",
        fall = {
            "{foe}'s snapping drake jaws clamped onto the side and flung {who} down.",
            "{foe} swept {who} off both feet with a spiked green tail.",
            "Corrosive breath and heavy claws from {foe} battered {who} down." },
        own = {
            "{foe} pinned {who} flat beneath heavy talons and snapping jaws.",
            "Claws and dragon breath from {foe} left {who} sprawled." },
        kill = {
            "{foe} pitched forward and moved no more.",
            "The green drake {foe} collapsed with wings sprawled." } },
    ["jammal'an the prophet"] = {
        hook = "totemic flame",
        fall = {
            "{foe}'s totemic flame scorched {who} down in the inner sanctum.",
            "A dark hex from {foe} twisted {who}'s limbs before shadow magic struck.",
            "{foe} blasted {who} backward with a searing pillar of voodoo fire." },
        own = {
            "{foe} burned {who} down with dark prophet magic.",
            "Flame and curses from {foe} left {who} crumpled in the sanctum." },
        kill = {
            "{foe} slumped down before his idols as the sanctum flames died.",
            "{foe} collapsed." } },
    ["morphaz"] = {
        hook = "corrosive breath",
        fall = {
            "{foe}'s corrosive breath blistered the skin and dropped {who} flat.",
            "{foe} raked {who} down with curved green talons.",
            "A heavy tail lash from {foe} sent {who} skidding." },
        own = {
            "{foe} seared {who} down with a roaring wash of corrosive breath.",
            "Talons and toxic fumes from {foe} left {who} flat." },
        kill = {
            "{foe} crashed as its green scales dulled.",
            "The green drake {foe} slumped flat and lay still." } },
    ["ogom the wretched"] = {
        hook = "blighting curses",
        fall = {
            "{foe}'s blighting curses sapped {who}'s strength until the knees gave way.",
            "A volley of shadow bolts from {foe} battered {who} down.",
            "{foe} wracked {who} with dark agony." },
        own = {
            "{foe} dropped {who} down with a withering shadow curse.",
            "Dark voodoo bolts from {foe} left {who} motionless." },
        kill = {
            "{foe} crumpled in a heap of tattered robes.",
            "The undead troll warlock {foe} collapsed and moved no more." } },
    ["shade of eranikus"] = {
        hook = "waking nightmare",
        fall = {
            "{foe}'s waking nightmare locked {who} in dark sleep before crushing claws landed.",
            "A torrent of emerald shadow from {foe} blasted {who} down.",
            "{foe} swept {who} flat with a massive, ghostly wingbeat." },
        own = {
            "{foe} battered {who} down with spectral talons and nightmare breath.",
            "Corrupted dragon magic from {foe} left {who} sprawled." },
        kill = {
            "{foe} dissolved into swirling emerald mist above the sunken font.",
            "{foe} sank down and faded from the temple." } },
}