-- Retold - Banks/Falls/Bank_FallKinds.lua (1.3, pass 2)
-- Layer 2 of a fall: one group a kind of foe (FoeKinds.lua). The author's
-- own wordings (13 Dec), checked. Each is a whole sentence with its own verb.
-- Slots: {who} (the one who fell) and {foe} (as the book names it, with its
-- article). Most lines START with {foe}: the engine sets the capital.
-- Vivid and physical (the foe's weapon, body and nature). Still never: a
-- figure, a spell's or a mechanic's name, a game word, "went down", a long
-- dash, anything but plain ASCII, or "he"/"she" for {who}.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local function G(key, lines) return { need = { "kind:" .. key }, lines = lines } end

local enUS = {
    ["kind.murloc"] = G("murloc", {
        "{foe} drove a rusted spear into {who} and dropped {who}.",
        "{foe} tore at {who} with webbed claws and jagged iron until {who} fell.",
        "{foe} gurgled furiously and pinned {who} flat.",
        "{foe}'s crooked spear caught {who} square and put {who} down.",
    }),
    ["kind.naga"] = G("naga", {
        "{foe} wrapped {who} in coils of wet, scaly muscle and dropped {who}.",
        "{foe} drove {who} down with a barbed trident.",
        "{foe} slapped {who} sideways with one heavy tail and laid {who} out.",
        "Cold steel from {foe}'s blade cut {who} down.",
    }),
    ["kind.ogre"] = G("ogre", {
        "{foe} caught {who} square with one boulder-sized fist and dropped {who}.",
        "{foe} swung an ironbound club and knocked {who} senseless.",
        "{foe} swatted {who} aside like a fly and put {who} down.",
        "{foe} flattened {who} with one heavy blow of its club.",
    }),
    ["kind.lich"] = G("lich", {
        "Necrotic chill from {foe} locked {who} up and dropped {who}.",
        "{foe}'s bone-shard magic struck {who} square and put {who} down.",
        "{foe}'s grave cold sapped {who}'s strength until {who} could not stand.",
        "Dark sorcery from {foe} withered {who}'s footing and laid {who} out.",
    }),
    ["kind.cultist"] = G("cultist", {
        "{foe} slashed {who} down with a notched ritual dagger.",
        "Black shadow-flame from {foe} scorched {who} and dropped {who}.",
        "{foe} struck {who} across the head with a heavy brass censer mid-chant.",
        "{foe}'s dark curse drained {who} until {who} fell.",
    }),
    ["kind.bandit"] = G("bandit", {
        "{foe} slipped a rusted dagger in from behind and dropped {who}.",
        "{foe} caught {who} with a dirty low blow and put {who} down.",
        "{foe} clubbed {who} with a lead blackjack and left {who} dazed.",
        "{foe} cut {who} down with a quick twist of dirty steel.",
    }),
    ["kind.troll"] = G("troll", {
        "{foe} caught {who} with a jagged throwing axe and dropped {who}.",
        "{foe} drove {who} back on a barbed spear and put {who} down.",
        "{foe} battered {who} off both feet with a wild rush.",
        "{foe}'s curved blade split {who}'s guard and laid {who} out.",
    }),
    ["kind.skeleton"] = G("skeleton", {
        "{foe} hacked {who} down with a chipped, grave-rusted broadsword.",
        "{foe} closed cold, bony fingers on {who} and dragged {who} down.",
        "{foe} bashed {who} flat with a chipped shield while its jaw clacked.",
        "Rusted steel from {foe} caught {who} square and put {who} down.",
    }),
    ["kind.spirit"] = G("spirit", {
        "{foe} passed straight through {who}'s guard with a freezing touch and dropped {who}.",
        "{foe}'s shrieking wail staggered {who} until {who} fell.",
        "{foe} chilled {who} to the bone and laid {who} out.",
        "Icy spectral claws from {foe} drained the warmth from {who} and put {who} down.",
    }),
    ["kind.abomination"] = G("abomination", {
        "{foe} yanked {who} in with a rusty hook and dropped {who}.",
        "{foe} swung a massive cleaver and knocked {who} flat.",
        "{foe} bowled {who} over in a wash of rancid bile.",
        "{foe} bore {who} down under a mountain of rotting weight.",
    }),
    ["kind.zealot"] = G("zealot", {
        "{foe} battered {who} down with a heavy iron mace.",
        "Blinding light from {foe} staggered {who} and put {who} down.",
        "{foe} shouted about heresy while beating {who} flat.",
        "{foe}'s fanatic steel cut {who} down without breaking stride.",
    }),
    ["kind.mage"] = G("mage", {
        "{foe} blasted {who} off both feet with raw spellfire.",
        "Crackling arcane bolts from {foe} struck {who} square and dropped {who}.",
        "{foe} threw {who} backward in a shower of sparks and put {who} down.",
        "Roaring fire from {foe} overwhelmed {who} and laid {who} out.",
    }),
    ["kind.pack"] = G("pack", {
        "{foe} bashed {who} flat with a heavy, notched club.",
        "{foe} dragged {who} down under dirty blades and snarling fury.",
        "{foe} swarmed {who} and knocked {who} off both feet.",
        "{foe}'s rusted blade caught {who} in a frantic brawl and dropped {who}.",
    }),
    ["kind.wild"] = G("wild", {
        "{foe} drove a crude bone spear into {who}'s guard and dropped {who}.",
        "{foe} ambushed {who} from the side and knocked {who} flat.",
        "{foe} bowled {who} over and trampled right across {who}.",
        "Savage claws and crude weapons from {foe} overwhelmed {who} and put {who} down.",
    }),
    ["kind.soldier"] = G("soldier", {
        "{foe} broke {who}'s guard with forged steel and dropped {who}.",
        "{foe} bashed {who} across the jaw with an iron shield and put {who} down.",
        "{foe} kicked {who} off balance and laid {who} out.",
        "Disciplined steel from {foe} cut {who} down.",
    }),
    ["kind.mechanical"] = G("mechanical", {
        "{foe} slammed {who} between two iron pistons and dropped {who}.",
        "Scalding steam and grinding gears from {foe} drove {who} down.",
        "{foe} punched {who} backward without missing a beat.",
        "{foe} hammered {who} flat with oil-slick steel fists.",
    }),
    ["kind.demon"] = G("demon", {
        "{foe} cut {who} down with scorching, black-iron steel.",
        "Green fel-fire from {foe} blasted {who} off both feet.",
        "{foe} flicked {who} aside like a ragdoll and put {who} down.",
        "Brimstone and razor claws from {foe} tore through {who}'s guard and dropped {who}.",
    }),
    ["kind.dragonkin"] = G("dragonkin", {
        "{foe} scorched {who} with one roaring breath and dropped {who}.",
        "Razor talons from {foe} raked {who} and put {who} down.",
        "{foe} swept {who} off both feet with a heavy tail and laid {who} out.",
        "{foe} clamped jagged jaws onto {who} and slammed {who} flat.",
    }),
    ["kind.predator"] = G("predator", {
        "{foe} lunged with iron jaws and dragged {who} down.",
        "{foe} raked {who} with razor fangs and relentless claws until {who} fell.",
        "{foe} pounced on {who} and pinned {who} flat.",
        "{foe} tore {who}'s guard apart and put {who} down.",
    }),
    ["kind.venom"] = G("venom", {
        "{foe} sank dripping fangs into {who} and the poison dropped {who}.",
        "Burning venom from {foe} sapped {who}'s strength until {who} fell.",
        "{foe} stung {who} once too often and laid {who} out.",
        "{foe}'s venomous bite locked {who} up and put {who} down.",
    }),
    ["kind.aquatic"] = G("aquatic", {
        "{foe} caught {who} in crushing, armored claws and dropped {who}.",
        "{foe} dragged {who} off balance and put {who} down.",
        "{foe} snapped a heavy pincer on {who} and swept {who}'s legs out.",
        "Jagged claws from {foe} overwhelmed {who} and laid {who} out.",
    }),
    ["kind.charger"] = G("charger", {
        "{foe} caught {who} in a headlong charge and sent {who} flying.",
        "{foe} trampled {who} flat under churning hooves.",
        "{foe} bowled {who} head-over-heels and kept running.",
        "Heavy tusks and furious weight from {foe} knocked {who} senseless.",
    }),
    ["kind.crushing"] = G("crushing", {
        "{foe} knocked {who} flat with one massive, clawed swipe.",
        "{foe} bore {who} down under the full weight of its fury.",
        "{foe} swatted {who} sideways like a broken doll and put {who} down.",
        "Heavy paws from {foe} mauled {who} until {who} could not stand.",
    }),
    ["kind.winged"] = G("winged", {
        "{foe} dove from above and knocked {who} off both feet.",
        "Razor talons from {foe} raked {who} in a blinding flurry and dropped {who}.",
        "{foe} slammed straight into {who} at full speed and laid {who} out.",
        "{foe} swooped low and put {who} down before {who} could recover.",
    }),
    ["kind.ooze"] = G("ooze", {
        "{foe} washed over {who} in burning acid and dropped {who}.",
        "Sizzling acid from {foe} overwhelmed {who} and put {who} down.",
        "{foe} engulfed {who} in heavy slime until {who} fell.",
        "{foe} smothered {who} in boiling, caustic ooze and laid {who} out.",
    }),
    ["kind.plant"] = G("plant", {
        "{foe} lashed {who} down with razor-barbed vines.",
        "Thick roots from {foe} tangled {who}'s legs and dragged {who} flat.",
        "{foe} tripped {who} off both feet and pinned {who} under angry brambles.",
        "{foe}'s stinging spores and jagged thorns overwhelmed {who} and put {who} down.",
    }),
    ["kind.giant"] = G("giant", {
        "{foe} stomped {who} flat beneath a massive heel.",
        "{foe} knocked {who} senseless with one sweeping fist the size of a cart.",
        "{foe} punted {who} aside like a loose pebble and laid {who} out.",
        "Towering weight and heavy blows from {foe} flattened {who}.",
    }),
    ["kind.fire"] = G("fire", {
        "{foe} engulfed {who} in roaring fire until the heat drove {who} down.",
        "White-hot embers from {foe} scorched {who} and dropped {who}.",
        "{foe} blasted {who} backward in a wave of blistering flame.",
        "{foe}'s searing lash overwhelmed {who} and laid {who} out.",
    }),
    ["kind.frost"] = G("frost", {
        "A lash of biting frost from {foe} locked {who} in place and laid {them} flat.",
        "Jagged ice from {foe} cut across {who} and put {them} on the stone.",
        "{foe} froze {who} in place and knocked {them} flat.",
    }),
    ["kind.water"] = G("water", {
        "A heavy surge from {foe} knocked {who} off {their} feet and left {them} on the floor.",
        "Cold water driven by {foe} swept {who} sideways and dropped {them} hard.",
        "Crushing torrents from {foe} battered {who} off both feet.",
    }),
    ["kind.earth"] = G("earth", {
        "{foe} pounded {who} flat with fists of solid granite.",
        "{foe} battered {who} down under a crashing shower of jagged shale.",
        "{foe} slammed into {who} like a falling boulder and laid {who} out.",
        "Heavy stone fists from {foe} knocked {who} senseless.",
    }),
    ["kind.air"] = G("air", {
        "{foe} hurled {who} sideways with howling gale winds and dropped {who}.",
        "Jagged lightning from {foe} blasted {who} off both feet.",
        "{foe} spun {who} off balance and slammed {who} flat.",
        "Crackling thunder and slicing wind from {foe} put {who} down.",
    }),
}

ns.NARRATOR_BANKS.fallkinds = { enUS = enUS }
