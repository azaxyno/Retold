-- Retold - Banks/Falls/Lords_Wave3.lua (1.3, wave 3)
local _, ns = ...
local function Lords(pack)
    if type(ns.LordLines) == "function" then ns.LordLines(pack)
    else ns.LORD_PACKS_WAITING = ns.LORD_PACKS_WAITING or {}; ns.LORD_PACKS_WAITING[#ns.LORD_PACKS_WAITING + 1] = pack end
end

Lords {
    place = "ragefire chasm",
    ["bazzalan"] = {
        hook = "venomous daggers",
        fall = {
            "{foe}'s poisoned blades carved across {who}'s back and dropped {who} to the rock.",
            "{foe} lunged out of the shadows and drove twin daggers deep into {who}'s shoulder.",
            "{foe} tripped {who} onto the cavern floor and pinned both wrists with curved blades." },
        own = {
            "{foe}'s venom-coated daggers sliced {who} down before a counterblow could land.",
            "{foe} spun behind {who} and planted twin blades between the shoulder blades." },
        kill = {
            "{foe} crumpled beside the cavern wall, his twin daggers clattering on the rock.",
            "{foe} collapsed in a heap, the cult's satyr leader defeated at last." } },

    ["jergosh the invoker"] = {
        hook = "searing shadowflame",
        fall = {
            "{foe} scorched {who} with a burst of dark fire that left the air reeking of ash.",
            "{foe}'s shadow curse sapped {who}'s strength while fel flames finished the drop.",
            "{foe} blasted {who} backward with a wave of searing fire from his blackened staff." },
        own = {
            "{foe} wrapped {who} in blistering shadowflame until knees buckled onto the floor.",
            "{foe}'s dark incantation burned through {who} and left {who} smoldering on the rock." },
        kill = {
            "{foe} toppled forward over his charred staff as the dark flames guttered out.",
            "{foe} fell silent on the cavern floor, his fel fires extinguished." } },

    ["oggleflint"] = {
        hook = "notched war axe",
        fall = {
            "{foe} swung his notched war axe sideways and knocked {who} sprawling across the rock.",
            "{foe}'s brutal cleave caught {who} across the collarbone and slammed {who} down hard.",
            "{foe} cracked {who} across the head with the flat of his axe and grunted over {who}." },
        own = {
            "{foe} brought his massive trogg axe down on {who}'s shoulder and crushed {who} flat.",
            "{foe}'s wild overhead chop drove {who} onto the cavern floor in a heap." },
        kill = {
            "{foe} pitched face-first onto the rock, his notched axe sliding from thick fingers.",
            "{foe} crashed down like a felled pillar, the trogg chieftain beaten." } },

    ["taragaman the hungerer"] = {
        hook = "blazing felblade",
        fall = {
            "{foe}'s blazing felblade caught {who} mid-stride and hurled {who} across the cavern.",
            "{foe} erupted with a ring of hellfire that scorched {who} onto the dark rock.",
            "{foe}'s colossal fist uppercut {who} off the ground and dropped {who} senseless." },
        own = {
            "{foe} cleaved down with his flaming sword and left {who} burned on the cavern floor.",
            "{foe}'s nova of searing fire engulfed {who} and knocked {who} flat." },
        kill = {
            "{foe} toppled into the ash with a thunderous crash, his felblade cooling to black.",
            "{foe}'s burning form collapsed onto the rock as the demon's fire died out." } },
}

Lords {
    place = "wailing caverns",
    ["deviate faerie dragon"] = {
        hook = "flickering faerie fire",
        fall = {
            "{foe} sang {who} into a druid's slumber and left {who} sprawled on the mossy ground.",
            "{foe} darted past {who}'s guard and seared {who} with a burst of faerie fire.",
            "{foe} whipped {who} across the face with its tail and left {who} dazed on the damp ground." },
        own = {
            "{foe}'s faerie fire clung to {who} and dropped {who} onto the damp earth.",
            "{foe} drained {who}'s focus with a flash of twisted magic and seared {who} down." },
        kill = {
            "{foe} fluttered down in a shower of fading sparks, its wings stilled on the moss.",
            "{foe} curled motionless on the cavern floor as the faerie glow faded." } },

    ["skum"] = {
        hook = "forked lightning",
        fall = {
            "{foe} loosed a bolt of forked lightning that blasted {who} backward into the shallow water.",
            "{foe}'s massive tail swept {who}'s legs out and slammed {who} onto the wet rock.",
            "{foe} clamped powerful jaws onto {who}'s shoulder and threw {who} onto the bank." },
        own = {
            "{foe} struck {who} with a surge of blue lightning that left {who} smoking on the ground.",
            "{foe} charged through the shallows and trampled {who} flat beneath thunderous bulk." },
        kill = {
            "{foe} rolled onto its side beside the dark pool, the crackle of lightning fading.",
            "{foe} collapsed with a splash at the water's edge, the great thunder lizard slain." } },

    ["verdan the everliving"] = {
        hook = "knotted root fists",
        fall = {
            "{foe} brought both knotted root fists down like falling timber and crushed {who} flat.",
            "{foe}'s grasping vines tangled {who}'s ankles before a massive limb slammed {who} down.",
            "{foe} backhanded {who} across the cavern with a limb thick as an ancient trunk." },
        own = {
            "{foe} pinned {who} in thorny roots and pounded {who} into the mossy floor.",
            "{foe}'s towering wooden fist dropped {who} with a bone-rattling thud." },
        kill = {
            "{foe} split apart in a shower of bark and creeping vines, crashing across the cavern.",
            "{foe} toppled into a tangled heap of roots and moss, the giant stilled at last." } },
}

Lords {
    place = "the deadmines",
    ["miner johnson"] = {
        hook = "blunt mining pick",
        fall = {
            "{foe} swung his blunt mining pick into {who}'s side and dropped {who} onto the ore tracks.",
            "{foe} cracked {who} across the knees with a pickaxe handle and left {who} groaning.",
            "{foe} bowled {who} over with a shoulder charge and planted a muddy boot on {who}'s back." },
        own = {
            "{foe} buried the broad end of his pickaxe into {who}'s shoulder and put {who} down.",
            "{foe} clubbed {who} across the temple with a lantern-lit swing and dropped {who} flat." },
        kill = {
            "{foe} slumped beside an overturned ore cart, his mining pick ringing on the rails.",
            "{foe} collapsed onto the tunnel floor amid scattered rock and fallen lanterns." } },
}

Lords {
    place = "shadowfang keep",
    ["arugal's voidwalker"] = {
        hook = "crushing shadow claws",
        fall = {
            "{foe} raked {who} with shadowy claws and slammed {who} against the cold flagstones.",
            "{foe}'s dark bolt struck {who} mid-step and dropped {who} into a heap on the floor.",
            "{foe} engulfed {who} in suffocating void energy until {who} collapsed onto the flags." },
        own = {
            "{foe} battered {who} down with sweeping dark fists that left frost-cold bruises.",
            "{foe}'s shadow blast hurled {who} backward and left {who} motionless on the floor." },
        kill = {
            "{foe}'s shadowy form unraveled into wisps of violet smoke and vanished from the keep.",
            "{foe} collapsed inward with a hollow groan, its dark bindings broken." } },

    ["deathsworn captain"] = {
        hook = "spectral broadsword",
        fall = {
            "{foe}'s spectral broadsword swept through {who}'s guard and dropped {who} onto the walkway.",
            "{foe} drove a ghostly blade into {who}'s side, leaving {who} chilled and motionless.",
            "{foe} battered {who} back against the parapet with a relentless flurry of phantom cuts." },
        own = {
            "{foe} ran {who} through with pale spectral steel and left {who} collapsed on the flags.",
            "{foe}'s ghostly slash cut across {who}'s shoulder and knocked {who} to the ground." },
        kill = {
            "{foe} dissolved into pale mist above the flagstones, his phantom sword fading away.",
            "{foe} sank to one knee and vanished into the cold draft of the keep." } },

    ["fel steed"] = {
        hook = "flaming hooves",
        fall = {
            "{foe} reared high and brought flaming hooves down onto {who}'s back in the stalls.",
            "{foe} trampled {who} flat across the stable floor in a shower of sparks and soot.",
            "{foe} kicked {who} squarely in the solar plexus and sent {who} flying into the stall wall." },
        own = {
            "{foe} charged through the stable smoke and bowled {who} under scorching hooves.",
            "{foe}'s fiery kick caught {who} under the chin and dropped {who} onto the straw." },
        kill = {
            "{foe} crashed onto the stable flagstones, the hellfire dying from its mane and hooves.",
            "{foe} collapsed in a cloud of ash and sulfur, the demonic warhorse slain." } },

    ["fenrus the devourer"] = {
        hook = "slavering jaws",
        fall = {
            "{foe} clamped slavering jaws onto {who}'s shoulder and shook {who} onto the flagstones.",
            "{foe} leaped from the shadows and bowled {who} flat beneath massive paws and fangs.",
            "{foe} tore across {who}'s legs with curving fangs and pinned {who} to the floor." },
        own = {
            "{foe}'s powerful jaws caught {who} by the arm and dragged {who} down onto the flags.",
            "{foe} pounced onto {who}'s back and crushed {who} flat beneath snapping fangs." },
        kill = {
            "{foe} slumped onto the flagstones with a low snarl, the great wolf stilled at last.",
            "{foe} collapsed beside the hearth, his jaws slack on the cold floor." } },

    ["odo the blindwatcher"] = {
        hook = "wicked worgen claws",
        fall = {
            "{foe} scented {who} in the gloom and slashed {who} across the ribs with wicked claws.",
            "{foe}'s deafening howl rose into a rage before raking claws tore {who} down.",
            "{foe} pounced blindly on sound alone and mauled {who} onto the wooden floorboards." },
        own = {
            "{foe} tore into {who} with frenzied claws and left {who} bleeding on the tower floor.",
            "{foe}'s savage lunge knocked {who} flat before {who} could slip out of reach." },
        kill = {
            "{foe} toppled backward onto the floorboards, his claws twitching once before going still.",
            "{foe} collapsed in the upper tower, the blind sentry finally silenced." } },

    ["shadow charger"] = {
        hook = "ironshod hooves",
        fall = {
            "{foe} thundered across the stables and trampled {who} beneath dark, heavy hooves.",
            "{foe} lashed out with both hind legs and kicked {who} senseless against the stall post.",
            "{foe} bowled {who} over with a charging shoulder and left {who} sprawled in the hay." },
        own = {
            "{foe}'s rear hooves caught {who} squarely and threw {who} flat onto the stable floor.",
            "{foe} ran {who} down in the dim stable and battered {who} motionless." },
        kill = {
            "{foe} buckled at the knees and crashed onto the flagstones in a wisp of dark smoke.",
            "{foe} fell silent in the stalls, the shadowy steed defeated." } },

    ["wolf master nandos"] = {
        hook = "gnarled oak staff",
        fall = {
            "{foe} cracked his gnarled staff across {who}'s temple while his pack harried {who} down.",
            "{foe} swept {who}'s legs out with a low staff swing and left {who} pinned on the flags.",
            "{foe} drove the butt of his staff into {who}'s solar plexus and dropped {who} gasping." },
        own = {
            "{foe} clubbed {who} across the shoulder with his oak staff and put {who} on the floor.",
            "{foe}'s sharp staff blow caught {who} behind the knee and buckled {who} flat." },
        kill = {
            "{foe} collapsed among his fallen hounds, his gnarled staff rolling across the flags.",
            "{foe} pitched forward onto the floor, the master of the keep's wolves beaten." } },
}

Lords {
    place = "the stockade",
    ["bruegal ironknuckle"] = {
        hook = "brass-studded knuckles",
        fall = {
            "{foe} floored {who} with a thunderous uppercut that rattled {who}'s teeth.",
            "{foe} hammered {who} in the gut with brass-studded fists and folded {who} in half.",
            "{foe} caught {who} in a headlock and slammed {who} onto the prison flagstones." },
        own = {
            "{foe}'s bare-knuckle right hook caught {who} on the jaw and put {who} flat on the floor.",
            "{foe} battered {who} into the cell bars with relentless, bruising blows." },
        kill = {
            "{foe} dropped to both knees and pitched forward onto the flagstones, beaten at last.",
            "{foe} collapsed in the cellblock, the dwarf brawler's fists finally stilled." } },

    ["dextren ward"] = {
        hook = "prison shiv",
        fall = {
            "{foe} roared an intimidating shout that froze {who} before driving a shiv into {who}'s side.",
            "{foe} lunged forward and slashed {who} across the collarbone with a jagged prison blade.",
            "{foe} tripped {who} onto the flagstones and knelt on {who}'s back with blade in hand." },
        own = {
            "{foe}'s terrifying bellow rooted {who} in place while a wicked blade found {who}'s ribs.",
            "{foe} tackled {who} to the prison floor and stabbed downward until {who} could not rise." },
        kill = {
            "{foe} slumped against the iron bars and slid to the floor, his blade clattering free.",
            "{foe} fell motionless in his cellblock, the murderer's rampage ended." } },

    ["targorr the dread"] = {
        hook = "calloused orc fists",
        fall = {
            "{foe} unleashed a flurry of savage blows that battered {who} flat onto the flagstones.",
            "{foe} seized {who} by the collar and hurled {who} hard against the cellblock wall.",
            "{foe} smashed a forearm across {who}'s face and left {who} sprawled on the floor." },
        own = {
            "{foe}'s relentless thrashing pounded {who} onto the prison flags before {who} could recover.",
            "{foe} knocked {who} off balance with a massive backhand and stomped {who} down." },
        kill = {
            "{foe} crashed onto the flagstones like a felled ox, the brutal orc defeated.",
            "{foe} toppled backward in the cellblock, his fists unclenching on the floor." } },
}

Lords {
    place = "razorfen kraul",
    ["agathelos the raging"] = {
        hook = "curving boar tusks",
        fall = {
            "{foe} lowered his bristled head and gored {who} off the ground with curving tusks.",
            "{foe} charged in a blind frenzy and trampled {who} flat into the dirt.",
            "{foe}'s massive tusks tossed {who} sideways into the briar wall in a crumpled heap." },
        own = {
            "{foe} barreled into {who} at full tilt and bowled {who} under churning hooves.",
            "{foe} hooked a jagged tusk into {who}'s shoulder and slammed {who} onto the earth." },
        kill = {
            "{foe} skidded into the dirt and collapsed on his side, the great boar's fury spent.",
            "{foe} crashed down among the thorns, his massive tusks digging into the earth." } },

    ["aggem thorncurse"] = {
        hook = "strangling briar vines",
        fall = {
            "{foe} called up thorny roots that bound {who}'s legs before a battle cry rattled {who} down.",
            "{foe}'s briar magic lashed {who} across the face and dragged {who} into the dirt.",
            "{foe} clubbed {who} with his shamanic staff while twisting thorns pinned {who} in place." },
        own = {
            "{foe} tangled {who} in barbed vines and battered {who} down onto the earthen floor.",
            "{foe}'s thorny curse tore across {who} and dropped {who} to both knees." },
        kill = {
            "{foe} collapsed amid his own withering briars, his staff snapping beneath him.",
            "{foe} fell silent on the warren floor as the tangled thorns shrank back." } },

    ["blind hunter"] = {
        hook = "deafening sonic screech",
        fall = {
            "{foe} loosed a piercing screech that ruptured {who}'s balance and dropped {who} flat.",
            "{foe} swooped silently from the dark roof and sank needle fangs into {who}'s neck.",
            "{foe} buffeted {who} with leathery wings and knocked {who} sprawling across the rock." },
        own = {
            "{foe}'s sonic shriek stunned {who} in place before sharp fangs tore into {who}'s shoulder.",
            "{foe} dropped out of the cavern gloom and pinned {who} beneath beating wings." },
        kill = {
            "{foe} tumbled from the air with a shrill cry and sprawled motionless on the rock.",
            "{foe} collapsed in a tangle of leathery wings, the blind bat slain." } },

    ["death speaker jargba"] = {
        hook = "crackling shadow bolts",
        fall = {
            "{foe} hurled a crackling bolt of shadow that blasted {who} backward into the briars.",
            "{foe} clouded {who}'s mind with dark whispers and struck {who} down with a bone staff.",
            "{foe}'s shadow magic seared across {who}'s back and dropped {who} onto the warren floor." },
        own = {
            "{foe} blasted {who} square with dark sorcery that left {who} crumpled in the dirt.",
            "{foe}'s shadow bolt knocked {who} off balance and left {who} motionless on the ground." },
        kill = {
            "{foe} pitched forward onto his bone staff, the dark whispers dying in the warren.",
            "{foe} collapsed in a heap of tattered robes, the death speaker silenced." } },

    ["earthcaller halmgar"] = {
        hook = "tremoring earth shocks",
        fall = {
            "{foe} slammed his totem staff down and rattled {who} off balance with a shock of earth.",
            "{foe}'s earth shock struck {who} square and dropped {who} onto the cavern floor.",
            "{foe} battered {who} across the shoulder with a stone-headed club while totems hummed." },
        own = {
            "{foe} shook the earth beneath {who} and flattened {who} with a thunderous jolt.",
            "{foe}'s earthen magic slammed {who} backward into the briar wall." },
        kill = {
            "{foe} toppled beside his splintered totems, the tremor in the ground fading away.",
            "{foe} fell motionless in the dirt, the quilboar earthcaller defeated." } },

    ["overlord ramtusk"] = {
        hook = "broad war cleaver",
        fall = {
            "{foe} roared a battle shout and clove downward into {who}'s shoulder with his war cleaver.",
            "{foe}'s sweeping blade caught {who} across the midsection and slammed {who} into the dirt.",
            "{foe} battered {who} backward with brute strength and pinned {who} under a hoofed boot." },
        own = {
            "{foe} swung his broad cleaver in a savage arc that dropped {who} flat on the ground.",
            "{foe}'s thunderous blow knocked {who} senseless onto the warren floor." },
        kill = {
            "{foe} sank to his knees and toppled sideways, his war cleaver burying in the dirt.",
            "{foe} crashed down in the center of the warren, the quilboar warlord beaten." } },

    ["razorfen spearhide"] = {
        hook = "barbed war spear",
        fall = {
            "{foe} thrust a barbed spear straight into {who}'s side and pinned {who} to the dirt.",
            "{foe} swept {who}'s ankles with the shaft of his spear and jabbed downward.",
            "{foe} charged out of the briars and skewered {who}'s shoulder with a wicked lunge." },
        own = {
            "{foe} drove his barbed spear into {who}'s gut and knocked {who} flat onto the ground.",
            "{foe}'s swift spear thrust caught {who} off guard and dropped {who} in the dirt." },
        kill = {
            "{foe} slumped over his snapped spear shaft and rolled motionless onto the earth.",
            "{foe} collapsed among the thorns, his barbed spear clattering beside him." } },

    ["roogug"] = {
        hook = "crystal-tipped staff",
        fall = {
            "{foe} called up jagged crystals from the earth that tore into {who}'s legs and dropped {who}.",
            "{foe} swung his crystal-tipped staff across {who}'s temple and left {who} dazed in the dirt.",
            "{foe}'s geomancy hurled shards of rock into {who} and knocked {who} sprawling." },
        own = {
            "{foe} shattered rock beneath {who}'s stride and dropped {who} onto the warren floor.",
            "{foe}'s geomantic blast caught {who} square and slammed {who} backward." },
        kill = {
            "{foe} collapsed beside a cluster of dull crystals, his geomancy broken at last.",
            "{foe} pitched forward into the dirt, the quilboar geomancer defeated." } },
}

Lords {
    place = "razorfen downs",
    ["glutton"] = {
        hook = "reeking meat cleaver",
        fall = {
            "{foe} swung a reeking meat cleaver into {who}'s shoulder and knocked {who} into the muck.",
            "{foe}'s noxious disease cloud choked {who} breathless while a bloated fist flattened {who}.",
            "{foe} bowled {who} over with his massive belly and slammed a cleaver down beside {who}'s head." },
        own = {
            "{foe} battered {who} onto the cavern floor beneath filthy, stitched fists.",
            "{foe}'s putrid breath and crushing cleaver blow left {who} crumpled in the dirt." },
        kill = {
            "{foe} toppled backward with an earth-shaking thud, his stitched bulk finally stilled.",
            "{foe} collapsed in a heap of rotting flesh, his cleaver buried in the floor." } },

    ["plaguemaw the rotting"] = {
        hook = "blighted bone staff",
        fall = {
            "{foe} tapped his blighted staff and loosed a wave of rot that dropped {who} to the floor.",
            "{foe}'s withered claw raked {who}'s face while foul magic sapped {who}'s strength.",
            "{foe} blasted {who} backward with a burst of necrotic mire from his bone staff." },
        own = {
            "{foe} withered {who}'s limbs with creeping plague until {who} collapsed in the dirt.",
            "{foe}'s necrotic bolt struck {who} square and left {who} motionless on the ground." },
        kill = {
            "{foe} crumbled into a heap of brittle bones and tattered cloth on the barrow floor.",
            "{foe} collapsed beside his bone staff, the rotting summoner defeated." } },

    ["ragglesnout"] = {
        hook = "necrotic shadow bolts",
        fall = {
            "{foe} hurled a bolt of necrotic shadow that slammed {who} backward into the briars.",
            "{foe} crippled {who}'s limbs with a dark curse and clubbed {who} down with his staff.",
            "{foe}'s shadow sorcery seared across {who}'s back and dropped {who} onto the floor." },
        own = {
            "{foe} blasted {who} off balance with dark magic and left {who} sprawled in the dirt.",
            "{foe}'s necrotic bolt caught {who} squarely and knocked {who} flat." },
        kill = {
            "{foe} pitched forward onto the barrow floor, the dark glow fading from his eyes.",
            "{foe} collapsed in a tangle of bone charms, the quilboar necromancer slain." } },

    ["tuten'kash"] = {
        hook = "dripping venomous fangs",
        fall = {
            "{foe} sank dripping fangs into {who}'s shoulder and flung {who} across the webbed floor.",
            "{foe} bound {who} in thick sticky webbing before crushing {who} with spiny legs.",
            "{foe}'s venomous bite paralyzed {who} in place and dropped {who} among the cocoons." },
        own = {
            "{foe} pinned {who} in strands of silk and drove venomous fangs into {who}'s back.",
            "{foe} scuttled over {who} and battered {who} senseless with chitinous forelegs." },
        kill = {
            "{foe}'s eight legs curled inward as the giant spider crashed onto the webbed floor.",
            "{foe} collapsed amid torn silk and venom, the terror of the barrows slain." } },
}

Lords {
    place = "scarlet monastery",
    ["arcanist doan"] = {
        hook = "blinding arcane detonation",
        fall = {
            "{foe} unleashed a blinding arcane detonation that hurled {who} across the library floor.",
            "{foe} silenced {who}'s defense and seared {who} down with searing arcane fire.",
            "{foe}'s explosive nova caught {who} mid-stride and slammed {who} against the bookshelves." },
        own = {
            "{foe} blasted {who} backward with an arcane explosion that left {who} smoking on the flags.",
            "{foe}'s arcane explosions hammered {who} flat before {who} could cross the carpet." },
        kill = {
            "{foe} slumped over his scattered scrolls, the scarlet robes pooling on the library floor.",
            "{foe} collapsed beside his lectern, the arcanist's magic spent at last." } },

    ["azshir the sleepless"] = {
        hook = "life-draining spectral grip",
        fall = {
            "{foe} reached into {who} with a spectral hand and siphoned the warmth straight out.",
            "{foe}'s chilling touch froze {who}'s breath and dropped {who} onto the crypt flagstones.",
            "{foe} rose through the floor beneath {who} and dragged {who} down in a cold embrace." },
        own = {
            "{foe} drained {who}'s vitality with a ghostly shriek that left {who} crumpled on the flags.",
            "{foe}'s spectral claws closed around {who}'s throat and knocked {who} senseless." },
        kill = {
            "{foe} faded into pale smoke above the crypt floor, finally granted the rest he lacked.",
            "{foe} dissolved with a hollow sigh, the sleepless spirit laid to rest." } },

    ["fallen champion"] = {
        hook = "heavy greatsword",
        fall = {
            "{foe} cleaved downward with a heavy greatsword and dropped {who} onto the crypt flags.",
            "{foe}'s rotting arms swung the blade through {who}'s guard and knocked {who} flat.",
            "{foe} battered {who} backward across the flagstones with sweeping two-handed blows." },
        own = {
            "{foe} drove his greatsword into {who} and left {who} motionless on the crypt floor.",
            "{foe}'s heavy swing caught {who} across the shoulder and put {who} down." },
        kill = {
            "{foe} sank to one knee and fell apart, his greatsword clattering onto the flags.",
            "{foe} crumbled above the flagstones, the fallen champion defeated." } },

    ["high inquisitor fairbanks"] = {
        hook = "blood-cursed mace",
        fall = {
            "{foe} afflicted {who} with a curse of blood and cracked his mace across {who}'s skull.",
            "{foe} put {who} into a deep magical slumber before striking {who} flat on the flags.",
            "{foe} swung his scarred mace into {who}'s ribs and knocked {who} onto the cold floor." },
        own = {
            "{foe}'s dark curse weakened {who} before a heavy mace blow dropped {who} to the flags.",
            "{foe} battered {who} down in the hidden alcove and left {who} motionless." },
        kill = {
            "{foe} collapsed onto the flagstones in his tattered vestments, his mace rolling free.",
            "{foe} fell silent in the hidden alcove, the forgotten inquisitor defeated." } },

    ["interrogator vishas"] = {
        hook = "wicked torture blades",
        fall = {
            "{foe} danced in with twin torture blades and carved {who} down onto the cellar flags.",
            "{foe}'s shadow curse wracked {who} with pain while quick daggers opened {who}'s guard.",
            "{foe} slashed across {who}'s hamstrings and pinned {who} face-first to the floor." },
        own = {
            "{foe}'s twin blades flashed past {who}'s defense and left {who} bleeding on the flags.",
            "{foe} wracked {who} with dark agony and drove a dagger deep into {who}'s shoulder." },
        kill = {
            "{foe} pitched forward onto his own blades, his cruel laughter silenced on the flags.",
            "{foe} collapsed beside the torture rack, the Crusade's questioner slain." } },

    ["ironspine"] = {
        hook = "noxious bone club",
        fall = {
            "{foe} swung a massive bone club into {who}'s side and launched {who} across the crypt.",
            "{foe}'s foul poison cloud choked {who} while towering skeletal fists hammered {who} down.",
            "{foe} stomped {who} flat beneath heavy skeletal feet on the crypt flagstones." },
        own = {
            "{foe} clubbed {who} across the shoulder with ancient bone and dropped {who} in a heap.",
            "{foe}'s toxic breath and crushing blow left {who} motionless on the crypt floor." },
        kill = {
            "{foe} collapsed in a clattering cascade of yellowed ribs and skull across the flagstones.",
            "{foe} broke apart on the crypt floor, the giant skeleton reduced to scattered bone." } },
}

Lords {
    place = "gnomeregan",
    ["crowd pummeler 9-60"] = {
        hook = "hydraulic pummeling fists",
        fall = {
            "{foe} spun its hydraulic fists and battered {who} flat across the metal walkway.",
            "{foe} trampled {who} beneath clanking treads before a piston punch knocked {who} out.",
            "{foe} seized {who} in mechanical claws and slammed {who} onto the grating." },
        own = {
            "{foe}'s whirring piston fist caught {who} square and sent {who} flying across the deck.",
            "{foe} pounded {who} into the metal floor with relentless mechanical strikes." },
        kill = {
            "{foe} ground to a halt in a shower of sparks and boiling oil, toppling onto the grating.",
            "{foe} collapsed with a shriek of sheared gears, the riot machine wrecked." } },

    ["dark iron ambassador"] = {
        hook = "searing fireballs",
        fall = {
            "{foe} hurled a blazing fireball that scorched {who} backward onto the metal floor.",
            "{foe} scorched {who} with a gout of flame that licked across {who}'s shoulders.",
            "{foe}'s fire nova blasted {who} off balance and left {who} smoldering on the grating." },
        own = {
            "{foe} caught {who} with a searing fireball that knocked {who} flat onto the deck.",
            "{foe}'s dark fire dropped {who} in a heap." },
        kill = {
            "{foe} slumped onto the metal grating, embers dying in his soot-stained beard.",
            "{foe} collapsed beside his scattered papers, the Dark Iron envoy slain." } },

    ["electrocutioner 6000"] = {
        hook = "arcing lightning coils",
        fall = {
            "{foe} discharged a bolt of chain lightning that blasted {who} smoking across the floor.",
            "{foe}'s high-voltage shock locked {who}'s muscles and dropped {who} onto the grating.",
            "{foe} battered {who} with sparking mechanical arms until {who} collapsed in a heap." },
        own = {
            "{foe} surged with blue lightning and electrocuted {who} flat onto the metal deck.",
            "{foe}'s arcing current jolted through {who} and left {who} motionless on the floor." },
        kill = {
            "{foe} blew out in a cascade of blue sparks and black smoke, crashing onto the grating.",
            "{foe} toppled over with a dying whine of capacitors, the war machine silenced." } },

    ["grubbis"] = {
        hook = "gnarled trogg club",
        fall = {
            "{foe} leaned from his mount and cracked a gnarled club across {who}'s head.",
            "{foe}'s mount bowled {who} over while {foe} hammered {who} into the cavern dirt.",
            "{foe} swung wildly from the saddle and knocked {who} sprawling across the tunnel floor." },
        own = {
            "{foe} brought his heavy trogg club down on {who}'s shoulder and dropped {who} flat.",
            "{foe} rode {who} down in the tunnel and battered {who} motionless." },
        kill = {
            "{foe} tumbled out of his saddle onto the dirt, his club rolling away into the dark.",
            "{foe} crashed onto the tunnel floor, the trogg leader defeated." } },

    ["techbot"] = {
        hook = "tangled battle nets",
        fall = {
            "{foe} ensnared {who} in a weighted battle net before hydraulic claws battered {who} down.",
            "{foe} clipped {who} with a spinning saw-arm and knocked {who} flat onto the concrete.",
            "{foe} trundled over {who}'s legs and slammed a metal claw onto {who}'s back." },
        own = {
            "{foe} tangled {who} in steel mesh and pounded {who} senseless on the ground.",
            "{foe}'s malfunctioning claw caught {who} across the temple and dropped {who} cold." },
        kill = {
            "{foe} sputtered in a cloud of oily smoke and collapsed onto its treads.",
            "{foe} sparked once and went dark on the ground, the rogue robot wrecked." } },

    ["viscous fallout"] = {
        hook = "corrosive toxic slime",
        fall = {
            "{foe} splashed a wave of corrosive slime over {who} that blistered {who} onto the floor.",
            "{foe}'s toxic fumes choked {who} breathless while acidic sludge dragged {who} down.",
            "{foe} engulfed {who}'s legs in burning ooze and toppled {who} into the puddle." },
        own = {
            "{foe} drenched {who} in caustic radioactive slime until {who} collapsed on the grating.",
            "{foe}'s toxic volley seared {who} down and left {who} gasping on the floor." },
        kill = {
            "{foe} lost its shape and spread into a harmless puddle across the metal grating.",
            "{foe} bubbled once more and went flat, the living pool of poison neutralized." } },
}

Lords {
    place = "uldaman",
    ["ancient stone keeper"] = {
        hook = "swirling sandstorms",
        fall = {
            "{foe} whipped up a blinding sandstorm that tore at {who} before granite fists flattened {who}.",
            "{foe} brought both massive rock hands down onto {who}'s back and pinned {who} to the flags.",
            "{foe} backhanded {who} across the tomb with a forearm carved from ancient bedrock." },
        own = {
            "{foe} battered {who} down through a choking whirl of sand and crushed {who} flat.",
            "{foe}'s towering granite fist slammed {who} onto the flagstones in a heap." },
        kill = {
            "{foe} cracked down the middle and collapsed into a pile of ancient boulders on the flags.",
            "{foe} crumbled apart as the swirling sand settled onto the tomb floor." } },

    ["baelog"] = {
        hook = "broad dwarf axe",
        fall = {
            "{foe} loosed a broadhead arrow into {who}'s shoulder before finishing the drop with his axe.",
            "{foe} swung his dwarf axe low across {who}'s knees and knocked {who} onto the flagstones.",
            "{foe} planted a boot on {who}'s back after cleaving {who} down with a practiced arc." },
        own = {
            "{foe}'s broad axe bit into {who}'s side and dropped {who} onto the ancient flags.",
            "{foe} caught {who} with a point-blank arrow and put {who} down." },
        kill = {
            "{foe} slumped onto the flagstones beside his bow and axe, his beard stained with soot.",
            "{foe} collapsed on the dig floor, the stout dwarf warrior defeated." } },

    ["galgann firehammer"] = {
        hook = "flaming forge hammer",
        fall = {
            "{foe} swung his glowing forge hammer into {who}'s ribs and sent {who} sprawling.",
            "{foe} erupted with a nova of forge fire that scorched {who} onto the cavern floor.",
            "{foe} called up a spike of flame beneath {who} and knocked {who} flat." },
        own = {
            "{foe}'s fiery hammer caught {who} across the collarbone and dropped {who} in a heap.",
            "{foe} blasted {who} backward with searing flame and left {who} smoking on the ground." },
        kill = {
            "{foe} pitched forward over his cooling hammer, the Dark Iron foreman slain.",
            "{foe} collapsed beside the excavation gear, his forge fires extinguished." } },

    ["grimlok"] = {
        hook = "crackling lightning staff",
        fall = {
            "{foe} shrank {who} with a wicked spell before chain lightning blasted {who} onto the flags.",
            "{foe} loosed forked lightning from atop his basilisk and dropped {who} smoking to the floor.",
            "{foe}'s basilisk snapped at {who}'s legs while {foe} cracked his staff across {who}'s head." },
        own = {
            "{foe} struck {who} with a surge of lightning from his saddle and put {who} down.",
            "{foe}'s shrinking spell left {who} shrunken and helpless beneath a crushing staff blow." },
        kill = {
            "{foe} toppled from his basilisk mount and crashed motionless onto the flagstones.",
            "{foe} collapsed beside his fallen beast, the trogg chief beaten." } },

    ["ironaya"] = {
        hook = "titan-forged fists",
        fall = {
            "{foe} unleashed a sweeping arc smash that hurled {who} across the ancient flagstones.",
            "{foe}'s towering bronze fist hammered {who} into the floor with deafening force.",
            "{foe} knocked {who} flying against a carved pillar and left {who} crumpled at its base." },
        own = {
            "{foe} brought both titan-forged hands down on {who} and crushed {who} flat.",
            "{foe}'s sweeping strike caught {who} square and slammed {who} onto the flags." },
        kill = {
            "{foe} froze mid-stride with a grinding screech and toppled onto the flagstones.",
            "{foe} crashed across the tomb floor, the titan keeper's ancient mechanism broken." } },

    ["obsidian sentinel"] = {
        hook = "razor obsidian shards",
        fall = {
            "{foe} shed razor shards of black glass that sliced {who} down onto the flagstones.",
            "{foe} slammed a jagged obsidian fist into {who}'s shoulder and dropped {who} flat.",
            "{foe}'s splintered fragments tore across {who}'s back and left {who} bleeding on the flags." },
        own = {
            "{foe} battered {who} down with fists of black glass that cut on every blow.",
            "{foe}'s razor splinters pierced {who} and knocked {who} onto the tomb floor." },
        kill = {
            "{foe} shattered into a heap of dull black glass across the flagstones.",
            "{foe} collapsed with a chime of breaking obsidian, the sentinel destroyed." } },

    ["olaf"] = {
        hook = "spiked dwarf mace",
        fall = {
            "{foe} rammed {who} backward with his tower shield and cracked his mace across {who}'s temple.",
            "{foe} bowled {who} flat onto the flagstones with a charging shoulder slam.",
            "{foe} pinned {who}'s weapon arm with his shield rim and clubbed {who} to the floor." },
        own = {
            "{foe}'s shield bash knocked {who} breathless before his mace finished the drop.",
            "{foe} slammed {who} onto the ancient flags and held {who} down." },
        kill = {
            "{foe} fell backward beneath his heavy shield, his mace clattering on the flags.",
            "{foe} collapsed on the tomb floor, the broad-shouldered dwarf beaten." } },

    ["revelosh"] = {
        hook = "forked storm lightning",
        fall = {
            "{foe} called down a bolt of storm lightning that blasted {who} onto the earthen floor.",
            "{foe}'s chain lightning arced through {who} and left {who} smoking beside the dig.",
            "{foe} cracked his gnarled club across {who}'s ribs and knocked {who} sprawling." },
        own = {
            "{foe} struck {who} square with a crackling lightning bolt that dropped {who} flat.",
            "{foe}'s storm magic jolted {who} onto the ground before {who} could recover." },
        kill = {
            "{foe} slumped onto the dig floor, the static dying out around his gnarled club.",
            "{foe} collapsed among the excavation crates, the trogg leader slain." } },
}

Lords {
    place = "zul'farrak",
    ["antu'sul"] = {
        hook = "grasping earth totems",
        fall = {
            "{foe} rooted {who} in place with an earthgrab totem before smashing his mace into {who}'s skull.",
            "{foe}'s crackling bolts tore across {who} while his basilisks harried {who} onto the sand.",
            "{foe} clubbed {who} across the collarbone and dropped {who} into the sun-baked dirt." },
        own = {
            "{foe} trapped {who} in grasping earth and battered {who} flat with his troll mace.",
            "{foe}'s storm bolts and heavy blows left {who} crumpled in the sand." },
        kill = {
            "{foe} collapsed beside his shattered totems, his mace burying in the loose sand.",
            "{foe} pitched forward onto the dirt, the basilisk overseer defeated." } },

    ["chief ukorz sandscalp"] = {
        hook = "twin sandfury blades",
        fall = {
            "{foe} swept both broad blades in a wide slash that carved {who} onto the pyramid sand.",
            "{foe}'s brutal cleave caught {who} across the shoulder and slammed {who} down hard.",
            "{foe} battered {who} backward with relentless twin-blade strikes until {who} fell." },
        own = {
            "{foe} sliced {who} down with a whirlwind of twin blades and left {who} in the dirt.",
            "{foe}'s crushing overhead chop dropped {who} flat onto the sand." },
        kill = {
            "{foe} dropped to his knees atop the pyramid and toppled into the sand, his blades falling free.",
            "{foe} collapsed beside his fallen banner, the Sandfury chief slain." } },

    ["dustwraith"] = {
        hook = "howling desert winds",
        fall = {
            "{foe} lashed {who} with stinging sand and ghostly claws until {who} collapsed in the ruins.",
            "{foe}'s chilling touch drained {who}'s warmth and dropped {who} onto the sun-warmed flags.",
            "{foe} whirled through {who} in a gale of grit and left {who} motionless on the ground." },
        own = {
            "{foe} tore into {who} with spectral claws and buried {who} in blowing sand.",
            "{foe}'s howling vortex knocked {who} flat onto the ruined flagstones." },
        kill = {
            "{foe} unraveled into a swirl of dry sand that settled quietly across the ruins.",
            "{foe} vanished with a fading shriek, the desert wraith dispersed." } },

    ["hydromancer velratha"] = {
        hook = "scalding water bolts",
        fall = {
            "{foe} blasted {who} backward with a high-pressure jet of water that knocked {who} flat.",
            "{foe}'s freezing frostbolt slowed {who}'s stride before a surging wave slammed {who} down.",
            "{foe} battered {who} into the shallow pool with churning torrents of conjured water." },
        own = {
            "{foe} drenched {who} in freezing bolts and swept {who}'s legs out on the wet flags.",
            "{foe}'s crushing water blast caught {who} square and dropped {who} in a heap." },
        kill = {
            "{foe} collapsed at the edge of the sacred pool, her staff rolling into the water.",
            "{foe} fell motionless on the flagstones, the troll hydromancer defeated." } },

    ["nekrum gutchewer"] = {
        hook = "filthy ghoulish claws",
        fall = {
            "{foe} lunged onto {who} with filthy claws and tore {who} down onto the pyramid steps.",
            "{foe}'s fevered plague weakened {who} before savage, gnawing blows flattened {who}.",
            "{foe} knocked {who} sprawling across the sand and mauled {who}'s shoulder." },
        own = {
            "{foe} raked {who} with diseased claws and left {who} crumpled on the sand.",
            "{foe}'s frenzied assault bowled {who} over before {who} could raise a guard." },
        kill = {
            "{foe} slumped onto the pyramid steps in a heap of tattered rags, his claws still.",
            "{foe} collapsed in the sand, the ghoulish troll finally put down." } },

    ["ruuzlu"] = {
        hook = "notched troll greatsword",
        fall = {
            "{foe} stepped into {who}'s path and clove {who} down with a sweeping greatsword.",
            "{foe}'s heavy cleave caught {who} across the ribs and knocked {who} onto the sand.",
            "{foe} battered {who} back from the chief with brutal, two-handed swings." },
        own = {
            "{foe} brought his notched greatsword down on {who}'s shoulder and put {who} in the dirt.",
            "{foe}'s sweeping cut dropped {who} flat atop the pyramid." },
        kill = {
            "{foe} fell at his chief's feet, his greatsword clattering onto the flagstones.",
            "{foe} collapsed into the sand, the loyal bodyguard defeated." } },

    ["sandarr dunereaver"] = {
        hook = "curved desert polearm",
        fall = {
            "{foe} swept {who}'s legs out with a curved polearm and drove the point into {who}'s back.",
            "{foe} lunged across the sand and gashed {who}'s shoulder with a wicked blade.",
            "{foe} battered {who} backward into a crumbling wall and knocked {who} senseless." },
        own = {
            "{foe}'s polearm caught {who} across the midsection and slammed {who} onto the sand.",
            "{foe} sliced {who} down with a swift desert strike and left {who} motionless." },
        kill = {
            "{foe} pitched sideways into a drift of sand, his polearm snapping beneath him.",
            "{foe} collapsed among the ruins, the Sandfury warrior slain." } },

    ["sandfury executioner"] = {
        hook = "beheading broadaxe",
        fall = {
            "{foe} swung his massive executioner's axe into {who}'s shoulder and dropped {who} flat.",
            "{foe}'s heavy overhead chop slammed {who} onto the pyramid flagstones.",
            "{foe} battered {who} down beside the cages with a bone-jarring broadaxe blow." },
        own = {
            "{foe} brought his executioner's axe down on {who} and crushed {who} onto the flags.",
            "{foe}'s sweeping axe blow caught {who} square and knocked {who} flat." },
        kill = {
            "{foe} toppled beside the prisoner cages, his broadaxe burying in the sand.",
            "{foe} crashed onto the pyramid floor, the Sandfury executioner slain." } },

    ["sergeant bly"] = {
        hook = "notched mercenary saber",
        fall = {
            "{foe} bashed {who} breathless with his buckler and ran his saber into {who}'s side.",
            "{foe} parried {who}'s strike and countered with a wicked cut across {who}'s ribs.",
            "{foe} tripped {who} onto the pyramid sand and pinned {who} at swordpoint." },
        own = {
            "{foe}'s swift saber thrust pierced {who}'s shoulder and dropped {who} onto the flags.",
            "{foe} cracked his buckler into {who}'s jaw and left {who} sprawled in the dirt." },
        kill = {
            "{foe} slumped onto the sand clutching his side, his mercenary saber falling free.",
            "{foe} collapsed at the foot of the pyramid, the goblin captain beaten." } },

    ["shadowpriest sezz'ziz"] = {
        hook = "searing shadow bolts",
        fall = {
            "{foe} loosed a psychic scream that scattered {who}'s wits before shadow bolts dropped {who}.",
            "{foe}'s dark sorcery burned across {who}'s chest and slammed {who} onto the pyramid flags.",
            "{foe} drained {who}'s strength with shadow magic and left {who} crumpled on the steps." },
        own = {
            "{foe} blasted {who} square with a bolt of shadow that knocked {who} flat on the sand.",
            "{foe}'s terrifying shriek and dark bolts put {who} down on the pyramid." },
        kill = {
            "{foe} toppled down the pyramid steps in his dark vestments, his shadow magic broken.",
            "{foe} collapsed onto the flagstones, the troll shadow priest slain." } },

    ["theka the martyr"] = {
        hook = "chitinous scarab mandibles",
        fall = {
            "{foe} shed his troll form and clamped giant scarab mandibles onto {who}'s shoulder.",
            "{foe} afflicted {who} with fevered plague before trampling {who} beneath armored beetle legs.",
            "{foe} scuttled over {who} on the sand and pinned {who} beneath a glossy carapace." },
        own = {
            "{foe}'s snapping mandibles tore into {who} and threw {who} flat onto the dirt.",
            "{foe} bowled {who} over in beetle form and battered {who} motionless." },
        kill = {
            "{foe} rolled onto his glossy back with legs twitching before going still in the sand.",
            "{foe} collapsed in a clatter of chitin, the transformed priest defeated." } },

    ["witch doctor zum'rah"] = {
        hook = "voodoo shadow volleys",
        fall = {
            "{foe} loosed a volley of dark bolts that blasted {who} backward among the shallow graves.",
            "{foe}'s voodoo ward pulsed with shadow while a gnarled staff cracked {who} down.",
            "{foe} seared {who} with necrotic fire and dropped {who} onto the dusty ground." },
        own = {
            "{foe}'s shadow bolt volley caught {who} square and slammed {who} onto the sand.",
            "{foe} battered {who} down amid his rising undead and left {who} motionless." },
        kill = {
            "{foe} pitched forward beside a crumbling grave marker, his voodoo staff snapping.",
            "{foe} collapsed in a heap of feathers and bone, the witch doctor slain." } },

    ["zerillis"] = {
        hook = "barbed hunting spear",
        fall = {
            "{foe} snared {who} in a weighted net before driving a barbed spear into {who}'s back.",
            "{foe}'s frost-tipped shot numbed {who}'s legs and dropped {who} onto the sand.",
            "{foe} lunged from behind a pillar and skewered {who}'s shoulder with a hunting spear." },
        own = {
            "{foe} tangled {who} in hunting mesh and thrust a spear into {who}'s side.",
            "{foe}'s freezing arrow and swift lunge put {who} flat in the dirt." },
        kill = {
            "{foe} collapsed beside his fallen bow and spear, the Sandfury stalker slain.",
            "{foe} slumped into a drift of sand among the ruins, his hunt ended." } },
}

Lords {
    place = "maraudon",
    ["celebras the cursed"] = {
        hook = "corrupted grove staff",
        fall = {
            "{foe} lashed {who} in thorny roots and blasted {who} down with corrupted nature wrath.",
            "{foe} trampled {who} beneath corrupted hooves after a green bolt seared {who}'s shoulder.",
            "{foe} swung his gnarled staff across {who}'s temple and knocked {who} onto the mossy flags." },
        own = {
            "{foe}'s corrupted wrath struck {who} square and slammed {who} onto the cavern floor.",
            "{foe} tangled {who} in poisoned vines and battered {who} senseless." },
        kill = {
            "{foe} sank onto the mossy flagstones, the twisted corruption fading from his antlers.",
            "{foe} collapsed beneath the cavern falls, the cursed son of Cenarius freed at last." } },

    ["gelk"] = {
        hook = "spectral centaur spear",
        fall = {
            "{foe} charged through the gloom and ran a spectral spear into {who}'s shoulder.",
            "{foe} trampled {who} beneath ghostly hooves and left {who} sprawled on the rock.",
            "{foe} swept {who}'s legs out with a phantom lance and pinned {who} to the floor." },
        own = {
            "{foe}'s spectral spear pierced {who}'s guard and knocked {who} flat onto the cavern floor.",
            "{foe} rode {who} down in a rush of cold mist and trampled {who} motionless." },
        kill = {
            "{foe} dissolved into pale mist above the flagstones, his phantom spear fading away.",
            "{foe} vanished with a hollow neigh, the ghostly khan laid to rest." } },

    ["kolk"] = {
        hook = "phantom war lance",
        fall = {
            "{foe} skewered {who} with a phantom war lance and hurled {who} across the cavern floor.",
            "{foe}'s ghostly hooves battered {who} down before {who} could scramble clear.",
            "{foe} backhanded {who} with a spectral forearm and dropped {who} onto the rock." },
        own = {
            "{foe} charged at a gallop and drove his phantom lance straight into {who}'s back.",
            "{foe}'s spectral charge bowled {who} flat and left {who} motionless." },
        kill = {
            "{foe} reared once in fading mist and vanished from the cavern floor.",
            "{foe} dispersed into cold vapor, the restless khan defeated." } },

    ["landslide"] = {
        hook = "crushing boulder fists",
        fall = {
            "{foe} slammed both boulder fists onto the ground and rattled {who} flat off {who}'s feet.",
            "{foe} trampled {who} beneath towering rock legs in a shower of gravel.",
            "{foe} backhanded {who} against the cavern wall with a fist like a falling crag." },
        own = {
            "{foe} brought a colossal boulder fist down on {who} and crushed {who} into the dirt.",
            "{foe}'s earth-shaking trample knocked {who} senseless on the cavern floor." },
        kill = {
            "{foe} fractured along ancient seams and collapsed into a mound of inert boulders.",
            "{foe} crumbled across the cavern floor, the giant of living rock shattered." } },

    ["lord vyletongue"] = {
        hook = "cursed satyr blades",
        fall = {
            "{foe} blinked behind {who} in a flash of shadow and buried curved blades in {who}'s back.",
            "{foe}'s shadow bolt staggered {who} before rapid twin slashes dropped {who} to the floor.",
            "{foe} loosed a volley of arrows that pinned {who} onto the mossy rock." },
        own = {
            "{foe} vanished in smoke and reappeared at {who}'s flank to carve {who} down.",
            "{foe}'s cursed blades sliced across {who}'s shoulder and left {who} bleeding on the ground." },
        kill = {
            "{foe} pitched forward onto the moss, his curved blades clattering beside his hooves.",
            "{foe} collapsed in a curl of dark smoke, the satyr lord defeated." } },

    ["magra"] = {
        hook = "ghostly centaur glaive",
        fall = {
            "{foe} swept a ghostly glaive across {who}'s ribs and knocked {who} onto the cavern flags.",
            "{foe} galloped over {who} in a swirl of cold mist and crushed {who} flat.",
            "{foe} hooked {who}'s ankle with a spectral shaft and slammed {who} down." },
        own = {
            "{foe}'s spectral glaive cut through {who}'s guard and dropped {who} onto the rock.",
            "{foe} trampled {who} beneath ghostly hooves and left {who} motionless." },
        kill = {
            "{foe} faded into thin wisps above the cavern floor, his glaive dissolving in midair.",
            "{foe} vanished into the gloom, the spectral khan defeated." } },

    ["maraudos"] = {
        hook = "ancient spectral blade",
        fall = {
            "{foe} cleaved downward with an ancient spectral blade and dropped {who} onto the rock.",
            "{foe}'s phantom charge bowled {who} flat across the cavern flagstones.",
            "{foe} battered {who} back with ghostly hooves and sliced {who} across the shoulder." },
        own = {
            "{foe} ran {who} through with cold spectral steel and left {who} crumpled on the floor.",
            "{foe}'s sweeping phantom cut knocked {who} senseless onto the rock." },
        kill = {
            "{foe} sank to his knees in pale mist and faded from the cavern.",
            "{foe} dissolved into the cavern air, the ancient khan put to rest." } },

    ["meshlok the harvester"] = {
        hook = "spore-crusted fists",
        fall = {
            "{foe} pounded {who} into the damp earth with massive, spore-crusted fists.",
            "{foe} loosed a choking cloud of fungal spores that dropped {who} gasping on the moss.",
            "{foe} swept a mossy limb across {who}'s legs and slammed {who} onto the cavern floor." },
        own = {
            "{foe}'s towering fungal fist crushed {who} flat onto the wet cavern ground.",
            "{foe} battered {who} down in a swirl of toxic spores and left {who} motionless." },
        kill = {
            "{foe} toppled into the mire with a heavy thud, shedding clumps of moss and fungi.",
            "{foe} collapsed across the cavern floor, the hulking bog giant slain." } },

    ["noxxion"] = {
        hook = "caustic poison jets",
        fall = {
            "{foe} spat a volley of caustic acid that seared {who} onto the slimy cavern floor.",
            "{foe} engulfed {who}'s legs in bubbling venom and dragged {who} down into the ooze.",
            "{foe}'s toxic spray blinded {who} before a heavy pseudopod slammed {who} flat." },
        own = {
            "{foe} drenched {who} in burning green acid until {who} collapsed on the rock.",
            "{foe}'s toxic volley blistered {who} down and left {who} motionless in the slime." },
        kill = {
            "{foe} lost cohesion and drained away into a harmless stain across the cavern floor.",
            "{foe} bubbled into stillness, the living mass of poison dissolved." } },

    ["razorlash"] = {
        hook = "barbed thorny vines",
        fall = {
            "{foe} whipped barbed vines across {who}'s face and dragged {who} into the briars.",
            "{foe}'s thorns punctured {who}'s shoulder and pinned {who} flat onto the mossy ground.",
            "{foe} lashed {who} backward with razor-edged fronds until {who} collapsed." },
        own = {
            "{foe} wrapped {who} in barbed tendrils and tore {who} down onto the cavern floor.",
            "{foe}'s thorny lash sliced across {who} and left {who} bleeding in the moss." },
        kill = {
            "{foe} wilted into a tangled heap of limp vines and broken thorns on the ground.",
            "{foe} collapsed at the root, the thorny beast cut down at last." } },

    ["rotgrip"] = {
        hook = "crushing crocolisk jaws",
        fall = {
            "{foe} lunged out of the dark water and clamped crushing jaws onto {who}'s leg.",
            "{foe}'s armored tail whipped {who} off {who}'s feet and slammed {who} onto the bank.",
            "{foe} dragged {who} into the shallows and rolled {who} breathless beneath scaly bulk." },
        own = {
            "{foe} snapped massive jaws onto {who}'s shoulder and threw {who} flat onto the rock.",
            "{foe}'s tail sweep knocked {who} senseless at the water's edge." },
        kill = {
            "{foe} rolled half-submerged onto the cavern bank, his massive jaws slack in the water.",
            "{foe} went still in the dark pool, the giant crocolisk slain." } },

    ["the nameless prophet"] = {
        hook = "shrieking shadow magic",
        fall = {
            "{foe} loosed a psychic shriek that stunned {who} before dark bolts slammed {who} down.",
            "{foe}'s hooves trampled {who} across the cavern floor in a swirl of shadow.",
            "{foe} cracked a gnarled staff across {who}'s head and dropped {who} beside the falls." },
        own = {
            "{foe} blasted {who} square with a bolt of shadow that left {who} crumpled on the rock.",
            "{foe}'s haunting scream and dark sorcery put {who} down on the cavern flags." },
        kill = {
            "{foe} fell to the rock beside the falls, his staff clattering away.",
            "{foe} sank onto the cavern floor, the nameless prophet silenced." } },

    ["tinkerer gizlock"] = {
        hook = "belching dragon gun",
        fall = {
            "{foe} blasted {who} across the cavern with a gout of flame from his goblin dragon gun.",
            "{foe} tossed a blinding flash bomb at {who}'s feet and cracked a wrench across {who}'s skull.",
            "{foe} seared {who} backward with sputtering gadget fire until {who} dropped." },
        own = {
            "{foe} scorched {who} flat with a point-blank burst from his hissing dragon gun.",
            "{foe}'s flash bomb dazed {who} before a heavy wrench blow put {who} flat." },
        kill = {
            "{foe} collapsed beside his smoking backpack as his dragon gun sputtered and popped.",
            "{foe} pitched forward onto the rock amid scattered gears, the goblin tinkerer beaten." } },

    ["veng"] = {
        hook = "wrathful spectral glaive",
        fall = {
            "{foe} charged in ghostly fury and clove {who} down with a sweeping spectral glaive.",
            "{foe}'s phantom hooves pounded {who} flat onto the cavern flagstones.",
            "{foe} knocked {who} flying with a spectral backhand and pinned {who} under his glaive." },
        own = {
            "{foe} swept his ghostly glaive across {who}'s ribs and dropped {who} onto the rock.",
            "{foe} rode {who} down in a rush of cold mist and trampled {who} motionless." },
        kill = {
            "{foe} reared once in fading mist and dissolved into the air of the cavern.",
            "{foe} vanished with a dying groan, the wrathful khan defeated." } },
}
