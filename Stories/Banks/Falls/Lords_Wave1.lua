-- Retold - Banks/Falls/Lords_Wave1.lua (1.3, pass 2)
-- Layer 1 of a fall: a lord's own lines. The author's own wordings (13 Dec),
-- checked. The Blackfathom Deeps lords of pass 2a are merged in above these.
-- Keys are BossWords.lua keys (lower case).
--   fall  a friend fell in the fight with it
--   own   the reader's own fall to it
--   kill  the lord's own end ({foe} only)
--   hook  (Recall R1) what the lord strikes with, said as "{foe}'s {hook}": a weapon, a limb
--         or his element, never a room or a chest
-- {foe} here is the lord's NAME (several lines add what he is right after:
-- "as the pirate captain ..."), never the long look from BossWords.
local _, ns = ...

local function Lords(pack)
    if type(ns.LordLines) == "function" then ns.LordLines(pack)
    else ns.LORD_PACKS_WAITING = ns.LORD_PACKS_WAITING or {}; ns.LORD_PACKS_WAITING[#ns.LORD_PACKS_WAITING + 1] = pack end
end

-- Blackfathom Deeps (pass 2a)
local GELIHAST = {
    hook = "rusted spear",
    fall = {
        "{who} fell in the fight with {foe}, a murloc chief with friends in very old and very wet places.",
        "{who} hit the flagstones in the fight with {foe}, which is a lot to lose to a murloc, even a holy one.",
        "{who} was left on the stones of {foe}'s shrine, and the murlocs kept on gurgling as if nothing had happened." },
    own = {
        "{who} was put down by {foe}, a murloc chief who prayed to things better left unwoken.",
        "On the floor of the shrine went {who}, put there by {foe}, and somewhere in the deep something old must have been pleased." },
    kill = {
        "For years the murloc chief {foe} had prayed to the old gods. They did not answer this time.",
        "The praying of {foe} stopped, and the shrine went quiet." },
}

Lords {
    place = "blackfathom deeps",
    ["ghamoo-ra"] = {
        hook = "heavy shell",
        fall = {
            "{who} fell in the fight with {foe}, a turtle the size of a cart that had no intention of moving.",
            "{who} ended up on the flooded floor beside {foe}, and the turtle did not so much as blink.",
            "{who} was left on the wet stones in the fight with {foe}, which is a hard thing to explain about a turtle." },
        own = {
            "{who} was put on the floor by {foe}, a giant turtle, which is the slowest way there is to lose a fight.",
            "Slowly and very thoroughly, {who} was put down by {foe}." },
        kill = {
            "The great turtle {foe} pulled its head in for good.",
            "The shell of {foe} would stay where it lay, and nobody was offering to carry it." } },
    ["lady sarevess"] = {
        hook = "barbed trident",
        fall = {
            "{who} fell in the fight with {foe}, a naga sea witch who had kept the drowned halls all to herself.",
            "{who} ended on the wet floor in the fight with {foe}, and the sea witch did not trouble to look down.",
            "{who} was lost in the fight with {foe}, who had come up out of the black water in a very bad mood." },
        own = {
            "{who} was put down by {foe}, the sea witch of the drowned halls.",
            "It was {foe} who sent {who} to the floor, which in those halls was mostly water." },
        kill = {
            "Back into the black water sank {foe}, and this time she stayed there.",
            "That was the end of {foe}, and the drowned halls had one witch fewer." } },
    ["gelihast"] = GELIHAST,
    ["geilhast"] = GELIHAST,   -- Forever's spelling (BossWords.lua)
    ["lorgus jett"] = {
        hook = "notched ritual dagger",
        fall = {
            "{who} fell in the fight with {foe}, a cult leader with a great deal of faith and a great many followers.",
            "{who} dropped among the robes in the fight with {foe}, and the Twilight's Hammer never once stopped chanting.",
            "{who} was lost in the fight with {foe}, a man who had clearly practised his speeches more than his manners." },
        own = {
            "{who} was put down by {foe}, the cult leader of the Twilight's Hammer.",
            "Down on the stones went {who}, put there by {foe}, and the cult took it as a sign." },
        kill = {
            "The last sermon of {foe} was a short one, and his flock was left without a preacher.",
            "With {foe} finished, the cult found out it had been following him for nothing." } },
    ["baron aquanis"] = {
        hook = "cold dark water",
        fall = {
            "{who} fell in the fight with {foe}, a spirit of the deep water that was mostly cold and all temper.",
            "{who} ended the fight with {foe} face down in water that had not asked for company.",
            "{who} was lost in the fight with {foe}, and it is hard to stay upright against a whole lake in a bad mood." },
        own = {
            "{who} was put down by {foe}, the spirit of the deep water.",
            "Under went {who}, put there by {foe}, and the water closed over without a sound." },
        kill = {
            "The water spirit {foe} broke apart and ran back into the pool it had come from.",
            "At the end, {foe} was nothing but a puddle, and a quiet one." } },
    ["twilight lord kelris"] = {
        hook = "dark staff",
        fall = {
            "{who} fell in the fight with {foe}, the Twilight lord who ruled the temple and plainly meant to go on ruling it.",
            "{who} ended up at the foot of {foe}'s altar, which is not where anyone planned to kneel.",
            "{who} was lost in the fight with {foe}, in a sanctum that had seen a great deal of that sort of thing." },
        own = {
            "{who} was put down by {foe}, the Twilight lord of the temple.",
            "Without stepping down from the altar, {foe} put {who} on the sanctum floor." },
        kill = {
            "From his altar {foe} had ruled the temple. He ended on the floor in front of it.",
            "So fell {foe}, and the Twilight's Hammer lost its lord in the deep." } },
    ["old serra'kis"] = {
        hook = "jagged jaws",
        fall = {
            "{who} fell in the fight with {foe}, an old shark that had grown fat on the drowned temple.",
            "{who} was left in the water in the fight with {foe}, which was exactly where the shark wanted {them}.",
            "{who} went under in the fight with {foe}, and the shark did not need to come up for air." },
        own = {
            "{who} was put down by {foe}, the old shark of the drowned temple.",
            "In the water {foe} had {who}, and the water was the shark's side of the argument." },
        kill = {
            "In the end {foe} rolled over and drifted, and nothing in the temple came to finish the meal.",
            "At last {foe} was done swimming." } },
    ["aku'mai"] = {
        hook = "three snapping heads",
        fall = {
            "{who} fell in the fight with {foe}, a three-headed beast of the old gods, which is two heads more than anyone wanted.",
            "{who} ended on the stones of the last hall in the fight with {foe}, and all three heads were still looking.",
            "{who} was lost in the fight with {foe}, the thing the whole temple had been built to keep fed." },
        own = {
            "{who} was put down by {foe}, the three-headed beast in the deepest hall.",
            "With at least one head to spare, {foe} put {who} on the floor." },
        kill = {
            "At last {foe} lay still, all three heads of it, and the deepest hall was quiet.",
            "For a long time the beast {foe} had been fed. That was over now." } },
}

Lords {
    place = "the deadmines",
    ["cookie"] = {
        hook = "cast-iron skillet",
        fall = {
            "{foe} hacked {who} apart with a greasy meat cleaver on the deck.",
            "{foe} brained {who} with a cast-iron skillet and reached for the salt.",
            "{foe} scalded {who} dead with a heavy pot of boiling fish stew.",
        },
        own = {
            "{foe} chopped {who} into stew chunks before the galley bell even rang.",
            "{who} caught {foe}'s iron ladle right between the eyes and stayed down.",
        },
        kill = {
            "{foe} collapsed face-first into a spilled cauldron of boiling stew.",
            "{foe}'s cleaver clattered across the planks as the galley cook bled out.",
        },
    },
    ["sneed's shredder"] = {
        hook = "oil-slick sawblades",
        fall = {
            "{foe} tore {who} to ribbons with screaming, oil-slick sawblades.",
            "{foe} threw {who} into the timber in a storm of sawdust and splinters.",
            "{foe} snapped {who} in half inside its iron hydraulic clamps.",
        },
        own = {
            "{foe} chewed straight through {who} without slowing its gears.",
            "{who} got fed head-first into {foe} like a rotten pine log.",
        },
        kill = {
            "{foe} seized up in a shower of sparks and ruptured steam.",
            "{foe} blew its boiler and crashed sideways in burning iron.",
        },
    },
    ["edwin vancleef"] = {
        hook = "twin blades",
        fall = {
            "{foe}'s twin blades carved crimson ribbons across {who}'s chest.",
            "{foe} booted {who} across the planks like deck cargo, then drove steel home.",
            "{foe} crossed twin blades through {who}'s ribs on the quarterdeck.",
        },
        own = {
            "{foe} cut {who} down in two quick flashes of twin steel.",
            "{foe} left {who} bleeding out beneath the ship's main mast.",
        },
        kill = {
            "{foe} dropped his twin blades and crumpled onto the bloodied deck.",
            "{foe}'s red mask soaked dark as the Defias kingpin hit the planks.",
        },
    },
    ["gilnid"] = {
        hook = "glowing iron tongs",
        fall = {
            "{foe} splashed molten metal straight across {who}'s face in the foundry.",
            "{foe} cracked {who}'s skull with red-hot iron tongs by the smelter.",
            "{foe} tipped a crucible of glowing slag onto {who}'s boots and kept hammering.",
        },
        own = {
            "{foe} seared {who} with a ladle of white-hot molten ore.",
            "{foe} flattened {who} beside the furnace with a scorching foundry hammer.",
        },
        kill = {
            "{foe} pitched sideways into a cooling slag trough as the furnace died.",
            "{foe}'s glowing tongs clattered to the grates as the goblin smelter collapsed.",
        },
    },
    ["captain greenskin"] = {
        hook = "rusty cutlass",
        fall = {
            "{foe}'s rusty cutlass opened {who} up from collar to belt.",
            "{foe} drove a barbed harpoon straight through {who} on the deck.",
            "{foe} tripped {who} with a coiled rope and finished with a boot.",
        },
        own = {
            "{foe} gutted {who} beside the mast with a salt-pitted cutlass.",
            "{foe} kicked {who} into the scuppers and pinned the chest with steel.",
        },
        kill = {
            "{foe} lost his footing on bloody planks and crashed dead beneath the rigging.",
            "{foe}'s cutlass spun across the deck as the pirate captain breathed his last.",
        },
    },
    ["mr. smite"] = {
        hook = "great hammer",
        fall = {
            "{foe}'s warhammer folded {who} over with a blow to the ribs.",
            "{foe}'s twin axes chopped {who} down like dry shipyard timber.",
            "{foe} stomped {who} flat, casually swapped weapons at his sea chest, and swung again.",
        },
        own = {
            "{foe}'s massive hooves ground {who} into the ship's deck planks.",
            "{foe} swung a heavy iron hammer and sent {who} flying into the railing.",
        },
        kill = {
            "{foe}'s great hammer thundered onto the planks as the massive tauren toppled.",
            "{foe} crashed sideways beside his weapon chest, rattling the ship's hull.",
        },
    },
    ["sneed"] = {
        hook = "heavy iron wrench",
        fall = {
            "{foe} leaped from the wreckage and drove a heavy iron wrench through {who}'s ribs.",
            "{foe} carved {who}'s shins out with a jagged, oil-blackened hand saw.",
            "{foe} climbed onto {who}'s back and hammered the skull with a greasy spanner.",
        },
        own = {
            "{foe} cracked {who}'s kneecaps with a pipe wrench and went straight for the throat.",
            "{foe} bled {who} out on the lumberyard floor with scrap-iron blades.",
        },
        kill = {
            "{foe} tumbled backward into a pile of sawdust, his wrench slipping from limp fingers.",
            "{foe}'s greasy goggles cracked against the timber floor as the goblin dropped dead.",
        },
    },
    ["rhahk'zor"] = {
        hook = "heavy iron maul",
        fall = {
            "{foe}'s massive warhammer drove {who}'s shoulders straight down into the ribs.",
            "{foe} crushed {who} against the mine timbers with one sweeping maul blow.",
            "{foe} swung his iron maul and bounced {who} off two mine supports.",
        },
        own = {
            "{foe} hammered {who} into the mine gravel like a bent iron spike.",
            "{foe}'s heavy warhammer shattered {who}'s guard and caved in the chest.",
        },
        kill = {
            "{foe} pitched forward onto his warhammer, shaking dust from the mine rafters.",
            "{foe}'s iron maul cracked the stone floor as the ogre foreman collapsed.",
        },
    },
}

Lords {
    place = "wailing caverns",
    ["mutanus the devourer"] = {
        hook = "slime-coated claws",
        fall = {
            "{foe} ripped {who} open with massive, slime-coated claws.",
            "{foe} clamped jagged jaws around {who} and shook hard.",
            "{foe} slapped {who} into the cavern pool with a wet warble.",
        },
        own = {
            "{foe} chewed straight through {who} like dry kelp.",
            "{foe} crushed {who}'s ribs beneath a hulking, scaly weight.",
        },
        kill = {
            "{foe} convulsed in the shallows and sank beneath black cavern water.",
            "{foe} let out one final wet screech and collapsed in the mud.",
        },
    },
    ["lord cobrahn"] = {
        hook = "fang staff",
        fall = {
            "{foe} struck in serpent form and sank venomous fangs into {who}'s neck.",
            "Crackling lightning from {foe} fried {who} on the spot.",
            "{foe} coiled tight around {who}'s chest until the ribs snapped.",
        },
        own = {
            "{foe} hissed, lunged in emerald scales, and pumped {who} full of venom.",
            "{foe}'s fang-druid magic left {who} twitching and blackened on the stone.",
        },
        kill = {
            "{foe}'s serpent form unraveled into dead flesh across the cavern stones.",
            "{foe} dropped his fang staff and crumpled beside the glowing moss.",
        },
    },
    ["lord pythas"] = {
        hook = "heavy club",
        fall = {
            "{foe} shattered {who}'s ribs with a thunderous club swing in the dark.",
            "{foe} put {who} to sleep and cracked the skull before waking.",
            "A crushing thunderclap from {foe} slammed {who} flat against the cavern wall.",
        },
        own = {
            "{foe}'s heavy club folded {who} inward with one brutal crack.",
            "{foe} battered {who} into the damp stone with fang-druid fury.",
        },
        kill = {
            "{foe} lost his grip on his club and pitched sideways into the moss.",
            "{foe} hit the cavern floor hard, his serpent robes soaking dark.",
        },
    },
    ["lady anacondra"] = {
        hook = "curved fang dagger",
        fall = {
            "{foe}'s crackling lightning bolt cooked {who} where they stood.",
            "{foe} lulled {who} drowsy, then dropped a bolt straight on the head.",
            "{foe}'s curved fang dagger tore open {who}'s throat in the mossy tunnel.",
        },
        own = {
            "{foe}'s storm magic left {who} smoking face-down in the cavern dirt.",
            "{foe} struck with viper speed and left {who} paralyzed and bleeding.",
        },
        kill = {
            "{foe} collapsed onto the glowing vines, sparks dying around her fingers.",
            "{foe}'s sharp hiss cut short as she crumpled onto the wet rock.",
        },
    },
    ["kresh"] = {
        hook = "mossy shell",
        fall = {
            "{foe} snapped {who}'s leg clean in half with jaws like iron shears.",
            "{foe} barreled forward and flattened {who} beneath a massive, mossy shell.",
            "{foe} casually bit {who} in half and paddled right back into the stream.",
        },
        own = {
            "{foe} clamped down on {who} and crunched straight through to bone.",
            "{foe} knocked {who} into the creek and stomped down with heavy clawed flippers.",
        },
        kill = {
            "{foe}'s massive shell cracked open with a hollow boom in the shallow stream.",
            "{foe} tipped onto his heavy carapace, clawed legs twitching once before going still.",
        },
    },
    ["lord serpentis"] = {
        hook = "fang-druid staff",
        fall = {
            "{foe} blasted {who} off the ledge with a jagged bolt of lightning.",
            "{foe} sank twin venom fangs straight through {who}'s throat.",
            "{foe} zapped {who} smoking hot and watched the body topple.",
        },
        own = {
            "{foe}'s venomous fangs and crackling storms left {who} dead on the ridge.",
            "{foe} charred {who} black on the high ledges of the cavern.",
        },
        kill = {
            "{foe} pitched forward off his perch, his fang-druid staff clattering below.",
            "{foe} choked on dark blood as the nightmare magic faded from his eyes.",
        },
    },
}

Lords {
    place = "shadowfang keep",
    ["archmage arugal"] = {
        hook = "dark sorcery",
        fall = {
            "{foe}'s crackling bolt of shadow blasted {who}'s chest into smoking ash.",
            "{foe} twisted {who}'s mind with worgen madness until the heart burst.",
            "{foe} vanished, stepped out of the shadows across the tower and hurled {who} off the stairs.",
        },
        own = {
            "{foe}'s dark sorcery charred {who} black on the tower flagstones.",
            "{foe} laughed from the shadows while void-fire cooked {who} alive.",
        },
        kill = {
            "{foe}'s mad cackle choked off as he collapsed across his arcane circle.",
            "{foe}'s dark robes smoked as the crazed mage hit the tower stones.",
        },
    },
    ["baron silverlaine"] = {
        hook = "spectral broadsword",
        fall = {
            "{foe} drove a spectral broadsword straight through {who}'s chest.",
            "{foe}'s ghostly blade froze {who}'s blood solid on the castle stones.",
            "{foe} backhanded {who} with a heavy gauntlet and ran steel through.",
        },
        own = {
            "{foe} cut {who} down with cold, phantom steel in the dining hall.",
            "{foe}'s cursed greatsword split {who}'s guard and ended the fight.",
        },
        kill = {
            "{foe} shattered into pale mist, his ghostly sword clattering to stone.",
            "{foe}'s spectral armor collapsed empty onto the cold keep floor.",
        },
    },
    ["rethilgore"] = {
        hook = "black claws",
        fall = {
            "{foe} lunged from the cellblock and tore {who}'s throat out with black claws.",
            "{foe}'s snapping worgen jaws crunched straight through {who}'s shoulder.",
            "{foe} tackled {who} into the iron bars and chewed right through.",
        },
        own = {
            "{foe} shredded {who} to ribbons on the bloody prison flagstones.",
            "{foe}'s savage claws opened {who}'s chest before a guard could rise.",
        },
        kill = {
            "{foe} let out one ragged snarl and collapsed beside the prison cells.",
            "{foe}'s matted fur soaked dark as the hulking worgen hit the stones.",
        },
    },
    ["commander springvale"] = {
        hook = "rusted warhammer",
        fall = {
            "{foe} stove in {who}'s head with a massive, rusted warhammer.",
            "{foe}'s corrupted Light seared {who}'s flesh to the bone.",
            "{foe} slammed {who} flat with an iron shield and finished clean.",
        },
        own = {
            "{foe} crushed {who}'s ribs with one merciless swing of his hammer.",
            "{foe} left {who} charred and broken on the chapel floor.",
        },
        kill = {
            "{foe}'s great hammer rang against the stone as the dead knight fell.",
            "{foe} crumpled in a heap of rusted plate beside the altar.",
        },
    },
    ["razorclaw the butcher"] = {
        hook = "blood-slick cleaver",
        fall = {
            "{foe} split {who} open with a blood-slick butcher's cleaver.",
            "{foe} ripped {who}'s ribs open with jagged, meat-stained claws.",
            "{foe} slapped {who} onto the chopping block like fresh mutton.",
        },
        own = {
            "{foe} carved {who} into strips on the kitchen floor.",
            "{foe} buried a rusty cleaver deep in {who}'s shoulder.",
        },
        kill = {
            "{foe} dropped his heavy cleaver and bled out beside his meat hooks.",
            "{foe} crashed face-down into the bloody straw of his kitchen.",
        },
    },
}

Lords {
    place = "the stockade",
    ["bazil thredd"] = {
        hook = "notched prison shiv",
        fall = {
            "{foe} blinded {who} with a burst of smoke and drove steel through the ribs.",
            "{foe} carved {who} open with a notched prison shiv in the cellblock.",
            "{foe} kicked {who} into a cell door and slammed the iron shut.",
        },
        own = {
            "{foe} slipped cold steel past {who}'s guard in the choking smoke.",
            "{foe} left {who} bleeding out on the cold Stockade cobblestones.",
        },
        kill = {
            "{foe} coughed up blood through his red bandana and hit the prison floor.",
            "{foe}'s blade clattered across the cellblock as the Defias rebel collapsed.",
        },
    },
    ["kam deepfury"] = {
        hook = "iron warhammer",
        fall = {
            "{foe} shattered {who}'s knees with a heavy Dark Iron warhammer.",
            "{foe} drove a forged iron shield straight through {who}'s jaw.",
            "{foe} headbutted {who}'s nose flat and finished with a spiked boot.",
        },
        own = {
            "{foe} crushed {who}'s chest inward with one furious hammer blow.",
            "{foe} hammered {who} into the prison flagstones without blinking.",
        },
        kill = {
            "{foe}'s heavy iron armor clanged loud as the dwarf toppled dead.",
            "{foe} snarled one last curse and crashed sideways against the cell bars.",
        },
    },
    ["hamhock"] = {
        hook = "heavy prison chains",
        fall = {
            "{foe} flattened {who} against the cell wall with a massive ironbound club.",
            "{foe} swung heavy prison chains and snapped {who}'s neck clean.",
            "{foe} sat straight down on {who} and cracked every rib in the chest.",
        },
        own = {
            "{foe} pulped {who} with one ham-sized fist in the corridor.",
            "{foe}'s heavy club drove {who} face-first into the Stockade stone.",
        },
        kill = {
            "{foe} crashed onto the prison floor, rattling every iron gate in the wing.",
            "{foe}'s heavy chains dragged him sideways as the massive ogre went limp.",
        },
    },
}

Lords {
    place = "scarlet monastery",
    ["bloodmage thalnos"] = {
        hook = "skeletal talons",
        fall = {
            "{foe} seared {who}'s flesh off with a scorching wave of shadow-fire.",
            "{foe}'s skeletal talons and dark flame left {who} smoking on the crypt stones.",
            "{foe} set {who}'s cloak ablaze and watched the ashes settle.",
        },
        own = {
            "{foe} cooked {who} where they stood with roaring crypt fire.",
            "{foe} drained {who}'s warmth with jagged bolts of shadow magic.",
        },
        kill = {
            "{foe} collapsed into a smoking pile of charred bones and tattered crimson.",
            "{foe}'s dark flames sputtered out as the dead mage shattered on the crypt floor.",
        },
    },
    ["high inquisitor whitemane"] = {
        hook = "scarlet staff",
        fall = {
            "{foe} blasted {who} to smoking cinders with blinding Scarlet Light.",
            "{foe} put {who} to sleep and burned the body with holy fire.",
            "{foe} smote {who} flat on the cathedral carpet without smudging her robes.",
        },
        own = {
            "{foe}'s searing holy fire blistered {who} dead beneath the altar.",
            "{foe}'s blinding Light left {who} charred on the cathedral stones.",
        },
        kill = {
            "{foe} dropped her staff and crumpled in a heap of crimson silk.",
            "{foe}'s holy glow faded as she bled out across the cathedral steps.",
        },
    },
    ["herod"] = {
        hook = "spinning great axe",
        fall = {
            "{foe}'s spinning great axe carved {who} in half in a red blur of steel.",
            "{foe}'s whirling blade sheared straight through {who}'s guard and ribs alike.",
            "{foe} bellowed about light and spun {who} across the armory floor.",
        },
        own = {
            "{foe}'s massive axe chopped {who} down before the blade even stopped spinning.",
            "{foe} cleaved {who} wide open in the center of the hall.",
        },
        kill = {
            "{foe}'s great axe slammed into the flagstones as the Scarlet champion finally toppled.",
            "{foe} crashed face-first onto the armory stones, his horned helm clattering away.",
        },
    },
    ["scarlet commander mograine"] = {
        hook = "heavy crusader mace",
        fall = {
            "{foe} caved in {who}'s chest with a heavy, Light-charged mace.",
            "{foe}'s iron shield shattered {who}'s jaw on the cathedral steps.",
            "{foe} hammered {who} flat into the flagstones like a tent peg.",
        },
        own = {
            "{foe}'s crusader mace broke {who}'s guard and the collarbone behind it.",
            "{foe} burned {who} with holy wrath and finished with heavy steel.",
        },
        kill = {
            "{foe}'s massive mace slipped from his fingers as he hit the marble.",
            "{foe} collapsed beside the altar, his scarlet tabard soaking dark.",
        },
    },
    ["houndmaster loksey"] = {
        hook = "iron-shod staff",
        fall = {
            "{foe}'s iron-shod staff cracked {who}'s skull while his hounds tore the legs.",
            "{foe} sicced snarling bloodhounds on {who} and beat the rest flat.",
            "{foe} whistled once and left {who} chewed up in the kennel straw.",
        },
        own = {
            "{foe} and his rabid hounds shredded {who} on the library floor.",
            "{foe} battered {who}'s ribs in with a heavy kennel club.",
        },
        kill = {
            "{foe} dropped his kennel whistle and bled out beside his fallen hounds.",
            "{foe}'s wooden club rolled across the straw as the houndmaster went limp.",
        },
    },
}

Lords {
    place = "razorfen kraul",
    ["charlga razorflank"] = {
        hook = "gnarled staff",
        fall = {
            "{foe}'s crackling forked lightning cooked {who} smoking black among the thorns.",
            "{foe} pinned {who} in razor briars and drove a jagged staff home.",
            "{foe} zapped {who}'s boots smoking and cackled over the charred body.",
        },
        own = {
            "{foe}'s storm magic and wicked tusks tore {who} apart on the ridge.",
            "{foe} blasted {who} flat into the bloodied thorns of the kraul.",
        },
        kill = {
            "{foe} dropped her gnarled staff and crumpled face-first into the briars.",
            "{foe}'s crackling lightning died out as the quilboar crone hit the dirt.",
        },
    },
}

Lords {
    place = "razorfen downs",
    ["amnennar the coldbringer"] = {
        hook = "skeletal claws",
        fall = {
            "{foe} froze {who} to the spot and raked the ice apart with skeletal claws.",
            "Black bolts of frost from {foe} pierced straight through {who}'s chest.",
            "{foe} left {who} frozen stiff as a winter statue on the bone pile.",
        },
        own = {
            "{foe} turned {who}'s marrow to brittle ice in the freezing dark.",
            "{foe}'s necrotic frost claimed {who} on the cold cavern stones.",
        },
        kill = {
            "{foe} shattered into smoking frost and brittle, blackened bones.",
            "{foe}'s icy glow snuffed out as his phylactery cracked on the stone.",
        },
    },
}

Lords {
    place = "maraudon",
    ["princess theradras"] = {
        hook = "massive stone fists",
        fall = {
            "{foe} flattened {who} into the cavern stone with one fist of living rock.",
            "{foe}'s deafening ground-stomp shattered {who}'s ribs on the rocky floor.",
            "{foe} swatted {who} across the grotto like a wet pebble.",
        },
        own = {
            "{foe} hammered {who} straight into the shale without breaking stride.",
            "{foe}'s massive stone fists pulped {who} in a choking dust cloud.",
        },
        kill = {
            "{foe} cracked apart in a thunderous cascade of falling cavern stone.",
            "{foe} pitched sideways onto the rocks, shaking the entire grotto floor.",
        },
    },
}

Lords {
    place = "gnomeregan",
    ["mekgineer thermaplugg"] = {
        hook = "walking bombs",
        fall = {
            "{foe}'s walking bombs blew {who} apart in smoking shrapnel.",
            "{foe} crushed {who}'s chest inside the iron pincers of his battle-suit.",
            "{foe} punted {who} across the workshop with one hydraulic iron boot.",
        },
        own = {
            "{foe} blasted {who} into blackened scrap beside the glowing reactor.",
            "{foe}'s grinding gears and scalding steam cooked {who} on the metal grates.",
        },
        kill = {
            "{foe}'s battle-suit burst at the seams and collapsed in choking black smoke.",
            "{foe}'s gears locked with a shriek, pitching the mad gnome to the floor.",
        },
    },
}

Lords {
    place = "zul'farrak",
    ["gahz'rilla"] = {
        hook = "three hydra jaws",
        fall = {
            "{foe}'s three snapping hydra jaws tore {who} apart in a spray of frost.",
            "{foe}'s freezing breath encased {who} in solid ice beside the desert pool.",
            "{foe} punted {who} sky-high into the desert sun, and the landing finished the job.",
        },
        own = {
            "{foe} crunched straight through {who}'s guard with razor-lined hydra fangs.",
            "{foe} slammed {who} flat into the sunlit sand beneath three snarling heads.",
        },
        kill = {
            "{foe}'s three massive heads crashed dead into the bloodied desert shallows.",
            "{foe}'s icy scales dimmed as the colossal hydra collapsed across the pool.",
        },
    },
}

Lords {
    place = "uldaman",
    ["archaedas"] = {
        hook = "carved stone fists",
        fall = {
            "{foe} pounded {who} into the ancient flagstones with fists of carved stone.",
            "{foe}'s earth-splitting slam split {who}'s scalp wide open on the vault floor.",
            "{foe} swatted {who} straight into a stone pillar like a stray beetle.",
        },
        own = {
            "{foe} crushed {who}'s ribs beneath the full weight of awakened Titan stone.",
            "{foe} hammered {who} flat in the dusty dark of the earthen vault.",
        },
        kill = {
            "{foe} fractured from crown to heel and crumbled into silent Titan rubble.",
            "{foe}'s glowing eyes went dark as the stone colossus crashed across the chamber.",
        },
    },
}

Lords {
    place = "stratholme",
    ["baron rivendare"] = {
        hook = "cursed runeblade",
        fall = {
            "{foe}'s cursed runeblade cleaved straight through {who}'s chest and spine.",
            "{foe}'s skeletal steed trampled {who} flat while unholy steel finished the cut.",
            "{foe} backhanded {who} across the slaughterhouse and impaled the chest cleanly.",
        },
        own = {
            "{foe} drained {who}'s life with a single wicked sweep of his runeblade.",
            "{foe}'s unholy steel left {who} bleeding out on the cold slaughterhouse stone.",
        },
        kill = {
            "{foe} pitched from his skeletal saddle, his cursed runeblade ringing on the flagstones.",
            "{foe}'s dark plate crashed to the stone as the cold glow about him died.",
        },
    },
}