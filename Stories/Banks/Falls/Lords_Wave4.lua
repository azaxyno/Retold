-- Retold - Banks/Falls/Lords_Wave4.lua (1.3, wave 4)
local _, ns = ...
local function Lords(pack)
    if type(ns.LordLines) == "function" then ns.LordLines(pack)
    else ns.LORD_PACKS_WAITING = ns.LORD_PACKS_WAITING or {}; ns.LORD_PACKS_WAITING[#ns.LORD_PACKS_WAITING + 1] = pack end
end

Lords {
    place = "hall of thanes",
    ["durgen dirgehammer"] = {
        hook = "warhammer",
        fall = {
            "{foe}'s warhammer caved in {who}'s shoulder and drove {who} to the ground.",
            "{foe} swung the hammer into {who}'s ribs and folded {who} over.",
            "{foe} brought the warhammer down in one brutal blow and knocked {who} off both feet." },
        own = {
            "{foe}'s hammer caught {who} square in the torso and put {who} down.",
            "One crushing blow from {foe} laid {who} out." },
        kill = {
            "{foe} pitched forward over the warhammer and did not rise.",
            "The Dark Iron commander {foe} fell at last." } },
    ["faldrim anvilmar"] = {
        hook = "cold touch",
        fall = {
            "{foe}'s cold touch passed through {who}'s chest and dropped {who}.",
            "{foe} swept a ghostly hand across {who}'s back and took {who}'s legs out from under {who}.",
            "A grave chill from {foe}'s strike put {who} down." },
        own = {
            "{foe}'s ghostly grip drained the warmth from {who} and put {who} down.",
            "One cold blow from {foe} left {who} motionless." },
        kill = {
            "{foe} faded into pale mist and was gone.",
            "The restless dwarf lord {foe} dissolved into pale light." } },
    ["plunder"] = {
        hook = "stone fists",
        fall = {
            "{foe}'s stone fists hammered {who} flat.",
            "{foe} swept one massive arm across {who}'s back and knocked the breath out of {who}.",
            "{foe} brought a stone arm down onto {who}'s head and shoulders." },
        own = {
            "{foe}'s stone fist pinned {who} motionless.",
            "One slamming blow from {foe} laid {who} out." },
        kill = {
            "{foe} cracked down the middle and collapsed into rubble.",
            "The stone guardian {foe} ground to a halt and toppled." } },
}

Lords {
    place = "ruins of lordaeron",
    ["witherfang"] = {
        hook = "fangs",
        fall = {
            "{foe}'s fangs sank deep into {who}'s shoulder and dragged {who} down.",
            "{foe} lashed out with a heavy leg and dropped {who}.",
            "{foe} bore {who} down in a tangle of legs and snapping fangs." },
        own = {
            "{foe}'s fangs sank into {who} and put {who} down.",
            "One lunge from {foe} dropped {who}." },
        kill = {
            "{foe} curled its legs under and went still.",
            "{foe} slumped still." } },
}

Lords {
    place = "excavation site",
    ["highland horror"] = {
        hook = "fists",
        fall = {
            "{foe}'s fists came down on {who}'s shoulder and drove {who} to the ground.",
            "{foe} slammed a heavy fist into {who}'s torso and crushed the breath out of {who}.",
            "{foe} bowled {who} off both feet with one sweep of an arm." },
        own = {
            "{foe}'s great weight pinned {who} before the next blow landed.",
            "One heavy blow from {foe} left {who} motionless." },
        kill = {
            "{foe} collapsed and lay still.",
            "{foe} toppled sideways, and the fight was over." } },
    ["relic guardian"] = {
        hook = "fists",
        fall = {
            "{foe}'s fists struck {who} across the back and put {who} on the ground.",
            "{foe} met {who} with a punishing blow that knocked the breath out of {who}.",
            "{foe} battered {who} down with measured strikes." },
        own = {
            "{foe} struck {who} down cleanly.",
            "One heavy strike from {foe} left {who} sprawling." },
        kill = {
            "{foe} faltered and collapsed.",
            "{foe} fell still, its watch at an end." } },
    ["shadetooth"] = {
        hook = "claws",
        fall = {
            "{foe}'s claws raked {who}'s shoulder and dragged {who} down.",
            "{foe} leapt at {who} and bore {who} to the ground.",
            "A silent bite from {foe} put {who} down." },
        own = {
            "{foe}'s jaws sank into {who} and put {who} down.",
            "One lunge from {foe} left {who} motionless." },
        kill = {
            "{foe} fell and lay still.",
            "{foe} sank down with a last hiss." } },
}

Lords {
    place = "city of dalaran",
    ["arcane anomaly"] = {
        hook = "arcane bolts",
        fall = {
            "{foe}'s arcane bolts blasted {who} backward and left {who} smoking.",
            "{foe} discharged a wave of raw magic that dropped {who}.",
            "Arcane force from {foe} seared {who}'s torso and knocked {who} down." },
        own = {
            "{foe}'s surge of arcane energy caught {who} square and put {who} down.",
            "One blinding flash from {foe} left {who} motionless." },
        kill = {
            "{foe} collapsed inward with a sharp crack of fading light.",
            "{foe} sputtered out into harmless sparks." } },
    ["atrexis the grave knight"] = {
        hook = "blade",
        fall = {
            "{foe}'s blade sheared into {who}'s shoulder and dropped {who}.",
            "{foe} ran {who} through the torso with a cold, unhurried thrust.",
            "{foe} battered {who} to one knee and struck {who} across the head." },
        own = {
            "{foe}'s dark blade bit deep into {who} and put {who} down.",
            "One hard strike from {foe} laid {who} out." },
        kill = {
            "{foe} pitched backward and did not rise.",
            "{foe} crashed down, and the blade rang out." } },
    ["fel ancient"] = {
        hook = "corrupted boughs",
        fall = {
            "{foe}'s corrupted boughs lashed down and crushed {who} flat.",
            "{foe} hurled a jagged limb into {who}'s ribs and knocked the wind out of {who}.",
            "Roots from {foe} caught {who}'s legs and slammed {who} down." },
        own = {
            "{foe}'s twisted trunk came crashing across {who} and pinned {who} still.",
            "One sweeping blow from {foe}'s gnarled branch put {who} down." },
        kill = {
            "{foe} split with a dry crack and toppled into a heap of blackened wood.",
            "The corrupted tree-beast {foe} collapsed, its bark gone dark." } },
    ["mana wraith"] = {
        hook = "draining touch",
        fall = {
            "{foe}'s draining touch wrapped around {who} and dropped {who}.",
            "{foe} passed through {who}'s chest and tore the strength out of {who}.",
            "Arcane static from {foe}'s touch left {who} twitching and down." },
        own = {
            "{foe} leeched the strength from {who} with one cold touch.",
            "One surge of raw magic from {foe} put {who} down." },
        kill = {
            "{foe} unraveled into drifting sparks of blue light.",
            "{foe} collapsed inward with a sharp crackle of magic." } },
    ["shade of the archmage"] = {
        hook = "spectral bolts",
        fall = {
            "{foe}'s spectral bolts punched through {who}'s torso and dropped {who}.",
            "{foe} blasted {who} backward with a crackling wave of ghostly force.",
            "A lance of arcane chill from {foe} stopped {who} in mid-stride." },
        own = {
            "{foe}'s ghostly magic seared through {who} and put {who} down.",
            "One precise bolt from {foe} laid {who} out." },
        kill = {
            "{foe} dispersed into pale, silent mist.",
            "{foe} faded away as its lingering magic spent itself." } },
}

Lords {
    place = "the drowned city",
    ["\"pyromancer\" braxton"] = {
        hook = "flames",
        fall = {
            "{foe}'s flames engulfed {who} and left {who} smoking.",
            "{foe} hurled a roaring gout of fire into {who}'s torso and dropped {who}.",
            "Heat from {foe}'s blast knocked {who} flat." },
        own = {
            "{foe}'s fireball caught {who} square and dropped {who} charred.",
            "One searing burst from {foe} left {who} sprawled." },
        kill = {
            "{foe} crumpled backward as the flames guttered out.",
            "{foe} collapsed with smoke curling up." } },
    ["captain dreadrise"] = {
        hook = "blade",
        fall = {
            "{foe}'s blade slashed deep across {who}'s torso and dropped {who}.",
            "{foe} drove a blade into {who}'s back with a brutal thrust.",
            "{foe} battered {who} off balance and finished with a cut at the shoulder." },
        own = {
            "{foe}'s blade ran {who} through and put {who} down.",
            "One vicious sweep from {foe} dropped {who}." },
        kill = {
            "{foe} pitched sideways and the blade clattered loose.",
            "{foe} collapsed at last and did not rise." } },
    ["min'loth the serpent"] = {
        hook = "fangs",
        fall = {
            "{foe}'s fangs sank deep into {who}'s shoulder and dropped {who}.",
            "{foe} coiled tight around {who}'s ribs and squeezed the breath clean out of {who}.",
            "{foe} lashed out with a sweeping tail that knocked {who} flat." },
        own = {
            "{foe}'s fangs struck {who} in the neck and laid {who} out.",
            "One whipping strike from {foe} pinned {who} beneath heavy coils." },
        kill = {
            "{foe}'s long coils went slack.",
            "{foe} slumped still." } },
}

Lords {
    place = "krol'dok stronghold",
    ["overlord mugg"] = {
        hook = "fists",
        fall = {
            "{foe}'s fists slammed down onto {who}'s head and dropped {who}.",
            "{foe} backhanded {who} and crushed {who}'s ribs on landing.",
            "{foe} landed a brutal two-handed blow that folded {who} in half." },
        own = {
            "{foe} pinned {who} beneath one crushing strike.",
            "One thunderous blow from {foe} laid {who} out." },
        kill = {
            "{foe} toppled like a felled timber.",
            "{foe} crashed face-down." } },
    ["slavecrusher grox"] = {
        hook = "fists",
        fall = {
            "{foe}'s fists caved in {who}'s back and dropped {who} sprawling.",
            "{foe} stomped {who} flat after one crushing side-swipe.",
            "{foe} drove a punishing overhead blow onto {who}'s shoulders." },
        own = {
            "{foe}'s crushing strength battered {who} down.",
            "One crushing strike from {foe} dropped {who} where {who} stood." },
        kill = {
            "{foe} dropped to both knees and pitched forward.",
            "{foe} sagged, swayed, and fell." } },
    ["twilight commander zarmok"] = {
        hook = "blade",
        fall = {
            "{foe}'s blade cleaved deep into {who}'s torso and dropped {who}.",
            "{foe} blasted {who} backward with a crackling bolt of dark magic.",
            "{foe} cut {who} down with a cold, disciplined thrust to the shoulder." },
        own = {
            "{foe}'s blade and dark magic put {who} down.",
            "One hard strike from {foe} dropped {who}." },
        kill = {
            "{foe} sank to one knee and toppled sideways.",
            "{foe} fell still, the blade ringing out." } },
}

Lords {
    place = "alcaz prison",
    ["overseer wrex"] = {
        hook = "fists",
        fall = {
            "{foe}'s fists cracked across {who}'s head and dropped {who}.",
            "{foe} beat {who} down with brutal, unhurried blows to the back.",
            "{foe} hooked {who}'s ankle and slammed {who} flat." },
        own = {
            "{foe} crushed the breath from {who} in two hard swings.",
            "One punishing blow from {foe} left {who} sprawled." },
        kill = {
            "{foe} pitched forward and lay still.",
            "{foe} collapsed at last." } },
    ["tidemistress ca'zass"] = {
        hook = "crashing tides",
        fall = {
            "{foe}'s crashing tides slammed {who} down and held {who} under.",
            "{foe} drove a surge of seawater into {who}'s chest.",
            "Torrents from {foe} swept {who} off {who}'s feet and flung {who} aside." },
        own = {
            "{foe}'s surging water knocked the breath from {who}.",
            "One crushing wave from {foe} pinned {who} beneath the tide." },
        kill = {
            "{foe} coiled backward as the summoned waters receded.",
            "{foe} collapsed, and the tides fell quiet." } },
}

Lords {
    place = "blackmaw hold",
    ["blackmaw behemoth"] = {
        hook = "colossal fists",
        fall = {
            "{foe}'s colossal fists hammered {who} and crushed {who}'s ribs.",
            "{foe} swept one tree-trunk arm through {who} and sent {who} sprawling.",
            "{foe} stomped down onto {who}'s back and pinned {who}." },
        own = {
            "{foe}'s great bulk came down across {who} and ended the fight in one blow.",
            "One earth-shaking slam from {foe} dropped {who}." },
        kill = {
            "{foe} swayed like an undermined cliff before crashing down.",
            "{foe} toppled flat with a crash that shook the hold." } },
    ["elder shaman bloodmane"] = {
        hook = "lightning",
        fall = {
            "{foe}'s lightning burned across {who}'s torso and dropped {who} smoking.",
            "{foe} called down a jagged bolt of storm-fire that knocked {who} off both feet.",
            "Spirit-magic from {foe} tore the breath from {who}." },
        own = {
            "{foe}'s lightning struck {who} square and left {who} still.",
            "One storm-charged blow from {foe} put {who} down." },
        kill = {
            "{foe} sank slowly as the storm-wind died around.",
            "{foe} collapsed, and the lightning went quiet." } },
    ["withermaw"] = {
        hook = "jaws",
        fall = {
            "{foe}'s jaws clamped onto {who}'s shoulder and shook {who} loose.",
            "{foe} raked claws down {who}'s back and dropped {who}.",
            "{foe} lunged and caught {who}'s throat in its jaws." },
        own = {
            "{foe}'s jaws snapped shut on {who} and put {who} down.",
            "One feral lunge from {foe} tore {who} off {who}'s feet." },
        kill = {
            "{foe} rolled onto its side with a final wheezing snap of its jaws.",
            "{foe} slumped still." } },
}

Lords {
    place = "shaper's terrace",
    ["direhorn matriarch"] = {
        hook = "horns",
        fall = {
            "{foe}'s horns gored {who} through the torso and tossed {who} aside.",
            "{foe} trampled {who} beneath thunderous feet.",
            "{foe} lowered her horned crest and charged straight through {who}'s guard." },
        own = {
            "{foe}'s great brow-horns caught {who} square and pinned {who}.",
            "One crushing charge from {foe} left {who} motionless." },
        kill = {
            "{foe} crashed onto her flank.",
            "{foe} slumped still, her great crest resting low." } },
    ["thunderhoof"] = {
        hook = "hooves",
        fall = {
            "{foe}'s hooves trampled {who} while lightning arced through {who}.",
            "{foe} reared and brought both forelegs down onto {who}'s shoulders.",
            "A thunderous shock from {foe}'s stomp knocked {who} flat." },
        own = {
            "{foe}'s charge bowled {who} over.",
            "One crackling hoof-strike from {foe} dropped {who} smoking." },
        kill = {
            "{foe} buckled at the knees and toppled.",
            "{foe} collapsed as the sparks faded from its coat." } },
    ["titanosaur"] = {
        hook = "tail",
        fall = {
            "{foe}'s tail swept {who} off {who}'s feet and crushed {who} to the ground.",
            "{foe} brought one pillar-like foot down onto {who} and pinned {who}.",
            "{foe} swung its huge head into {who} and flung {who} aside." },
        own = {
            "{foe}'s great weight crushed the breath from {who} in a single stomp.",
            "One sweeping blow from {foe}'s tail left {who} motionless." },
        kill = {
            "{foe} shuddered from snout to tail before collapsing like a falling wall.",
            "{foe} crashed down." } },
    ["venomridge"] = {
        hook = "venomous spines",
        fall = {
            "{foe}'s venomous spines pierced {who}'s torso and flooded {who} with toxin.",
            "{foe} slammed a barbed flank into {who} and left poison weeping from the wounds.",
            "{foe} lashed out with toxic quills that dropped {who} twitching." },
        own = {
            "{foe}'s poison-tipped spines drove deep into {who} and put {who} down.",
            "One brushing strike from {foe}'s ridge left {who} reeling." },
        kill = {
            "{foe} curled inward and went still, spines rattling.",
            "{foe} collapsed flat." } },
}
