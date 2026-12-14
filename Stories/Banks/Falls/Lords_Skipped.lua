-- Retold - Banks/Falls/Lords_Skipped.lua (1.3, the lords the waves skipped)
-- Lines only where the facts are solid (sources in REPORT.txt). Same format as Lords_Wave1-4.
--   fall  a friend fell in the fight with it ({who} and {foe})
--   own   the reader's own fall to it ({who} and {foe})
--   kill  the lord's own end ({foe} only)
--   hook  what it strikes with: a weapon, a limb or its element
-- Rules kept: no gear of the fallen, no "went down", no long dash, no floors or rooms
-- nobody logged, no wording that the fallen died for good, nothing beyond the facts.
-- Lords whose ONLY name the game reports is not yet a SceneData/BossWords key are marked
-- (DATA): they need the row in BOSSWORDS_ROWS_SKIPPED.lua first, or check_lords refuses them.
local _, ns = ...
local function Lords(pack)
    if type(ns.LordLines) == "function" then ns.LordLines(pack)
    else ns.LORD_PACKS_WAITING = ns.LORD_PACKS_WAITING or {}; ns.LORD_PACKS_WAITING[#ns.LORD_PACKS_WAITING + 1] = pack end
end

-- Ruins of Lordaeron (Scourge)
local BARON = {   -- an abomination; Knockout (knocks back and stuns), Trample
    hook = "fists",
    fall = {
        "{foe}'s fist caught {who} full on and threw {who} clear of the fight.",
        "{foe} trampled straight over {who} and knocked {who} off both feet.",
        "One heavy blow from {foe} knocked {who} senseless." },
    own = {
        "{foe}'s fist knocked {who} senseless and put {who} down.",
        "{foe} trampled over {who} and laid {who} out." },
    kill = {
        "{foe} sagged like a cut sack and toppled.",
        "{foe} lurched, swayed and fell." } }

Lords {
    place = "ruins of lordaeron",
    ["the baron"] = BARON,
    ["the butcher"] = BARON,   -- (DATA) the name the game reports (encounter 3355); same lord, npc 250660
    ["bjork"] = {   -- a wight; Anti-Magic Shield, Mighty Blow (knockback)
        hook = "fists",
        fall = {
            "{foe}'s blow lifted {who} off both feet and dropped {who}.",
            "{foe} turned the spells aside and struck {who} down.",
            "A mighty blow from {foe} sent {who} flying." },
        own = {
            "{foe}'s blow knocked {who} flying and put {who} down.",
            "One swing from {foe} laid {who} out." },
        kill = {
            "{foe} crumpled and lay still.",
            "The wight {foe} came apart and lay still." } },
    ["viktor the vile"] = {   -- a large ghoul; Leech Poison, heavy hits
        hook = "claws",
        fall = {
            "{foe}'s claws tore into {who} and the poison did the rest.",
            "{foe} raked {who} with filthy claws and dropped {who}.",
            "{foe} hit {who} hard enough to fold {who} in half." },
        own = {
            "{foe}'s poisoned claws drained {who} until {who} could not stand.",
            "{foe} raked {who} once too often and put {who} down." },
        kill = {
            "{foe} collapsed in a heap of grey limbs.",
            "The great ghoul {foe} fell and did not rise." } },
    ["the abandoned"] = {   -- a great ghost; Frost Armor, Frost Nova, Drain Life
        hook = "frost",
        fall = {
            "{foe}'s frost locked {who} in place, and the ghost drank {who}'s strength away.",
            "A ring of frost burst from {foe} and dropped {who}.",
            "{foe} drained the strength out of {who} until {who} fell." },
        own = {
            "{foe}'s frost pinned {who} where {who} stood and put {who} down.",
            "{foe} drew the strength out of {who} and laid {who} out." },
        kill = {
            "{foe} thinned to mist and was gone.",
            "{foe} broke apart like breath on cold air." } },
    ["rath'mael"] = {   -- a skeletal mage; Flamestrike, Fire Shield
        hook = "flames",
        fall = {
            "{foe} called fire down on {who} and {who} fell in it.",
            "{foe}'s flames caught {who} and dropped {who}.",
            "{who} struck at {foe} through a shield of fire and fell to it." },
        own = {
            "{foe}'s fire came down on {who} and put {who} down.",
            "One blast of flame from {foe} laid {who} out." },
        kill = {
            "{foe}'s fire guttered out, and the bones fell in a heap.",
            "The skeletal mage {foe} came apart in a rattle of bone." } },
}

-- Excavation Site
Lords {
    place = "excavation site",
    ["saltspine"] = {   -- a giant white crocolisk; Tendon Rip (slows), Dust Storm
        hook = "jaws",
        fall = {
            "{foe}'s jaws tore at {who}'s legs until {who} could not stand.",
            "{foe} caught {who} in its jaws and dropped {who}.",
            "{foe} whipped up the dust, and {who} fell before it settled." },
        own = {
            "{foe}'s jaws took {who}'s legs out and put {who} down.",
            "One snap from {foe} laid {who} out." },
        kill = {
            "{foe} rolled onto its side and lay still.",
            "The great white crocolisk {foe} gave a last snap and was done." } },
}

-- City of Dalaran
Lords {
    place = "city of dalaran",
    ["arcanic enigma"] = {   -- an arcane elemental; Manamorph (polymorph), silence, manalings
        hook = "arcane power",
        fall = {
            "{foe} silenced {who} mid-spell, and the arcane power did the rest.",
            "{foe}'s arcane power turned {who} into something harmless, then dropped {who}.",
            "A burst of raw arcane power from {foe} put {who} down." },
        own = {
            "{foe} twisted {who} out of shape with arcane power and put {who} down.",
            "One flare of {foe}'s arcane power laid {who} out." },
        kill = {
            "{foe} flickered, came apart and went out.",
            "The arcane elemental {foe} unraveled into loose sparks." } },
    ["mana devourer"] = {   -- a mana serpent; Debilitate (drains mana), Drain Vitality
        hook = "hunger",
        fall = {
            "{foe} drank {who} dry of strength and dropped {who}.",
            "{foe}'s hunger drained {who} until there was nothing left to fight with.",
            "{foe} fed on {who} until {who} fell." },
        own = {
            "{foe} drained {who} dry and put {who} down.",
            "{foe}'s hunger took everything {who} had and laid {who} out." },
        kill = {
            "{foe} coiled, flickered and faded out.",
            "The mana serpent {foe} burst into motes of light." } },
    ["lyn the ignored"] = {   -- a necromancer of the Kirin Tor; Curse of Thorns, Raise Dead, Shadow Bolt Volley
        hook = "shadow",
        fall = {
            "A volley of shadow from {foe} struck {who} and dropped {who}.",
            "{foe}'s raised dead closed on {who} while the shadow bolts flew.",
            "{foe} cursed {who} and then struck {who} down with shadow." },
        own = {
            "{foe}'s shadow struck {who} and put {who} down.",
            "One volley from {foe} laid {who} out." },
        kill = {
            "{foe} fell, and the raised dead fell too.",
            "The necromancer {foe} fell with a curse half-spoken." } },
}

-- The Drowned City
Lords {
    place = "the drowned city",
    ["zul'alai"] = {   -- an undead dire troll; Monstrous Slam (stun), Rotted Strike (slow)
        hook = "fists",
        fall = {
            "{foe}'s slam stunned {who} and the next blow dropped {who}.",
            "{foe} struck {who} with a rotted fist and {who} slowed and fell.",
            "{foe} slammed into {who} and knocked {who} senseless." },
        own = {
            "{foe}'s slam knocked {who} senseless and put {who} down.",
            "One rotted blow from {foe} laid {who} out." },
        kill = {
            "{foe} toppled and finally stayed dead.",
            "The dead troll {foe} came apart and fell." } },
    ["var'taka"] = {   -- a naga leader; Cleave, Harpoon (drags a player to him); two priestesses
        hook = "harpoon",
        fall = {
            "{foe}'s harpoon caught {who} and dragged {who} into reach of the blade.",
            "{foe} hauled {who} in on the harpoon line and cut {who} down.",
            "{foe}'s cleaving blow caught {who} and dropped {who}." },
        own = {
            "{foe}'s harpoon dragged {who} in and put {who} down.",
            "One cleave from {foe} laid {who} out." },
        kill = {
            "{foe} coiled back and sank.",
            "The naga {foe} let the harpoon fall and followed it." } },
    ["gill"] = {   -- a goblin; Throw Dynamite
        hook = "dynamite",
        fall = {
            "{foe}'s dynamite went off at {who}'s feet and threw {who} flat.",
            "{foe} lobbed one stick too many, and {who} fell in the blast.",
            "A bundle of dynamite from {foe} knocked {who} off both feet." },
        own = {
            "{foe}'s dynamite blew {who} off both feet and put {who} down.",
            "One blast from {foe} laid {who} out." },
        kill = {
            "The goblin {foe} fell flat.",
            "{foe} ran out of dynamite and then out of luck." } },
    ["umbra"] = {   -- a murloc; Rend; comes with Saltscale murlocs
        hook = "claws",
        fall = {
            "{foe}'s claws opened {who} up and the murlocs piled on.",
            "{foe} tore at {who} until {who} could not stand.",
            "{foe} and the murlocs around it dragged {who} down." },
        own = {
            "{foe}'s claws tore into {who} and put {who} down.",
            "{foe} and its murlocs laid {who} out." },
        kill = {
            "{foe} let out one last gurgle and fell.",
            "The murloc {foe} flopped and lay still." } },
}

-- Krol'dok Stronghold (ogres of the Twilight's Hammer)
Lords {
    place = "krol'dok stronghold",
    ["bossman toof"] = {   -- an ogre; Mortal Strike, Thunderclap, Demoralizing Shout
        hook = "fists",
        fall = {
            "{foe} clapped the air like thunder and struck {who} down while {who} reeled.",
            "{foe}'s fist hit {who} square and dropped {who}.",
            "{foe} bellowed, and the blow that followed put {who} down." },
        own = {
            "{foe}'s blow hit {who} square and put {who} down.",
            "One thunderous swing from {foe} laid {who} out." },
        kill = {
            "{foe} toppled like a felled tree.",
            "The ogre {foe} gave a last bellow and fell." } },
    ["kroog"] = {   -- an ogre; Cleave, Strike
        hook = "blade",
        fall = {
            "{foe}'s blade swept wide and caught {who}.",
            "{foe} cleaved through the front line and dropped {who}.",
            "{foe} struck {who} once, hard, and that was enough." },
        own = {
            "{foe}'s blade caught {who} and put {who} down.",
            "One cleave from {foe} laid {who} out." },
        kill = {
            "{foe} dropped the blade and fell after it.",
            "The ogre {foe} swayed and crashed over." } },
    ["nar'gurk"] = {   -- an ogre mage; Shadow Bolt Volley, Convert (mind control)
        hook = "shadow",
        fall = {
            "{foe} turned {who}'s own hands against the others, then struck {who} down with shadow.",
            "A volley of shadow from {foe} dropped {who}.",
            "{foe}'s shadow bolts found {who} and {who} fell." },
        own = {
            "{foe}'s shadow struck {who} and put {who} down.",
            "One volley from {foe} laid {who} out." },
        kill = {
            "{foe}'s magic sputtered out and the ogre fell.",
            "The ogre mage {foe} toppled with a spell half-said." } },
    ["war handler ashka"] = {   -- she; a beast handler with the wolves Snarlfang and Terrorhowl (fear)
        hook = "wolves",
        fall = {
            "{foe} called her wolves on {who}, and they dragged {who} down.",
            "{foe}'s wolves howled {who} into a panic and ran {who} down.",
            "{foe} gave the word to kill, and her wolves dropped {who}." },
        own = {
            "{foe}'s wolves dragged {who} down and kept {who} there.",
            "{foe} set her wolves on {who} and they laid {who} out." },
        kill = {
            "{foe} fell, and her wolves had no one left to obey.",
            "{foe} gave her last order and fell." } },
}

-- Blackmaw Hold
Lords {
    place = "blackmaw hold",
    ["bonesnout the unbroken"] = {   -- a huge boar; Profane Bulwark, Stomp, Trample
        hook = "tusks",
        fall = {
            "{foe} trampled {who} under and left {who} behind.",
            "{foe}'s stomp stunned {who} and the tusks came next.",
            "{foe} charged through {who} and dropped {who}." },
        own = {
            "{foe} trampled {who} and put {who} down.",
            "One stomp from {foe} laid {who} out." },
        kill = {
            "{foe} was broken at last, and fell.",
            "The great boar {foe} crashed onto its side." } },
    ["impaan the imprisoner"] = {   -- a satyr; waves of shadow bolts, imps that shield him
        hook = "shadow",
        fall = {
            "{foe}'s shadow bolts came in a wave and {who} fell under it.",
            "Behind a wall of imps, {foe} struck {who} down with shadow.",
            "{foe} poured shadow onto {who} until {who} fell." },
        own = {
            "{foe}'s shadow struck {who} and put {who} down.",
            "One wave of shadow from {foe} laid {who} out." },
        kill = {
            "{foe} fell, and the imps scattered.",
            "The satyr {foe} stumbled and fell." } },
    ["gortek the apprentice"] = {   -- a wolvar shaman; Lightning Bolt, Earth Shock
        hook = "lightning",
        fall = {
            "{foe}'s lightning struck {who} and dropped {who}.",
            "{foe} shocked {who} silent and then called the lightning down.",
            "A bolt of lightning from {foe} put {who} down." },
        own = {
            "{foe}'s lightning struck {who} and put {who} down.",
            "One bolt from {foe} laid {who} out." },
        kill = {
            "{foe} fell, an apprentice to the last.",
            "The wolvar shaman {foe} yelped and went still." } },
    ["moontouched wanderer"] = {   -- an owlbeast; Moonfire, Enrage
        hook = "moonlight",
        fall = {
            "{foe}'s moonlight burned {who} and dropped {who}.",
            "{foe} flew into a rage and tore {who} down.",
            "{foe} called down moonlight on {who} until {who} fell." },
        own = {
            "{foe}'s moonlight burned {who} and put {who} down.",
            "One raging swipe from {foe} laid {who} out." },
        kill = {
            "{foe} gave a last hoot and fell.",
            "The owlbeast {foe} folded its wings and lay still." } },
    ["varrox bleakhoof"] = {   -- a demon; Fear, Shadow Bolt Volley, Crimson Wrest (drags a player to him), Nightmare Detonation
        hook = "shadow",
        fall = {
            "{foe} wrenched {who} close and struck {who} down.",
            "{foe}'s shadow burst under {who} and dropped {who}.",
            "{foe} drove {who} off in terror and the shadow caught {who} running." },
        own = {
            "{foe} dragged {who} close and put {who} down.",
            "One burst of shadow from {foe} laid {who} out." },
        kill = {
            "{foe} fell, and the shadow went out of the air.",
            "The demon {foe} let out a last cry and fell." } },
}

-- Shaper's Terrace
Lords {
    place = "shaper's terrace",
    ["bolt"] = {   -- a gorilla of living lightning; Chain Lightning, immune to nature
        hook = "lightning",
        fall = {
            "{foe}'s lightning jumped from friend to friend and dropped {who}.",
            "{foe} beat {who} down with crackling fists.",
            "A chain of lightning from {foe} put {who} down." },
        own = {
            "{foe}'s lightning struck {who} and put {who} down.",
            "One crackling blow from {foe} laid {who} out." },
        kill = {
            "{foe} crackled once more and went dark.",
            "The lightning ape {foe} fell, and the air went quiet." } },
    ["vitrix"] = {   -- a raptor; Poison Shock, a heavy blow around it
        hook = "venom",
        fall = {
            "{foe}'s venom burned through {who} and dropped {who}.",
            "{foe} struck all around it, and {who} was in the way.",
            "{foe}'s poison shock put {who} down." },
        own = {
            "{foe}'s venom took {who} and put {who} down.",
            "One poisoned strike from {foe} laid {who} out." },
        kill = {
            "{foe} gave a last hiss and fell.",
            "The raptor {foe} thrashed once and lay still." } },
    ["izha'rel and tor'rel"] = {   -- (DATA) two raptors fought together (encounter 3499)
        hook = "jaws",
        fall = {
            "{foe} came at {who} from both sides and dropped {who}.",
            "{foe} snapped at {who} from both sides at once and put {who} down.",
            "{foe} hunted {who} down as a pair." },
        own = {
            "{foe} caught {who} between them and put {who} down.",
            "{foe} ran {who} down together and laid {who} out." },
        kill = {
            "{foe} fell one after the other.",
            "The two raptors {foe} lay still side by side." } },
    ["nanaya"] = {   -- a giant in titan armor at the Pillar of Assimilation; draws on the pillars, changing element
        hook = "fists",
        fall = {
            "{foe} drew on the pillars, and the change caught {who} off guard.",
            "{foe}'s fist struck {who} and dropped {who}.",
            "{foe} brought a giant's weight down on {who}." },
        own = {
            "{foe}'s fist struck {who} and put {who} down.",
            "One blow from {foe} laid {who} out." },
        kill = {
            "{foe} sank to one knee and fell.",
            "The armored giant {foe} toppled with a sound like a falling wall." } },
}

-- Uldaman
Lords {
    place = "uldaman",
    ["the lost dwarves"] = {   -- Baelog, Eric "The Swift" and Olaf, three dwarf brothers fought together (encounter 548)
        hook = "fists",
        fall = {
            "{foe} rushed {who} three at once and dropped {who}.",
            "{foe} ganged up on {who}, and three were too many.",
            "{foe} came at {who} one after another, and {who} fell to the last." },
        own = {
            "{foe} caught {who} between three of them and put {who} down.",
            "{foe} piled on and laid {who} out." },
        kill = {
            "{foe} fell, the three brothers side by side.",
            "The last of {foe} dropped, and the brothers were done." } },
}

-- Razorfen Downs
Lords {
    place = "razorfen downs",
    ["mordresh fire eye"] = {   -- undead, skeletal; Fire Nova, Fireball (look row: "a quilboar dead man who wielded fire")
        hook = "fire",
        fall = {
            "{foe}'s fire burst out in a ring and dropped {who}.",
            "A ball of fire from {foe} struck {who} full on.",
            "{foe} set {who} burning and {who} fell." },
        own = {
            "{foe}'s fire caught {who} and put {who} down.",
            "One blast of fire from {foe} laid {who} out." },
        kill = {
            "The fire went out of {foe}, and the bones fell.",
            "{foe} came apart in a scatter of burnt bone." } },
}

-- Blackrock Depths
Lords {
    place = "blackrock depths",
    ["the seven"] = {   -- the ghosts of seven Dark Iron patriarchs, sent out one after another (encounter 243)
        hook = "blades",
        fall = {
            "One after another, {foe} came at {who}, and {who} fell to the next.",
            "{who} held off one of {foe}, and the next one dropped {who}.",
            "The ghosts of {foe} wore {who} down one by one." },
        own = {
            "One of {foe} caught {who} and put {who} down.",
            "The ghosts of {foe} laid {who} out." },
        kill = {
            "The last of {foe} faded away.",
            "{foe} were seven no more." } },
    ["hurley blackbreath"] = {   -- a Dark Iron dwarf; Flame Breath, Drunken Rage
        hook = "fiery breath",
        fall = {
            "{foe}'s fiery breath rolled over {who} and dropped {who}.",
            "{foe} flew into a drunken rage and beat {who} down.",
            "{foe} breathed fire at {who}, and {who} fell in it." },
        own = {
            "{foe}'s fiery breath caught {who} and put {who} down.",
            "One drunken swing from {foe} laid {who} out." },
        kill = {
            "{foe} swayed, belched smoke and fell.",
            "The Dark Iron brawler {foe} toppled and stayed down." } },
    ["phalanx"] = {   -- a golem; Mighty Blow (knockback), Thunderclap, Fireball Volley
        hook = "fists",
        fall = {
            "{foe}'s fist sent {who} flying.",
            "{foe} stamped like thunder and struck {who} down while {who} reeled.",
            "A volley of fire from {foe} dropped {who}." },
        own = {
            "{foe}'s fist knocked {who} flying and put {who} down.",
            "One blow from {foe} laid {who} out." },
        kill = {
            "{foe} ground to a halt and toppled.",
            "The golem {foe} fell with a crash of metal." } },
    ["ribbly screwspigot"] = {   -- a goblin; Hamstring, Gouge, runs away at low health
        hook = "blade",
        fall = {
            "{foe} gouged {who} and cut {who} down before {who} could see again.",
            "{foe}'s blade hamstrung {who} and the next cut dropped {who}.",
            "{foe} darted in with the blade and {who} fell." },
        own = {
            "{foe}'s blade caught {who} and put {who} down.",
            "One dirty cut from {foe} laid {who} out." },
        kill = {
            "{foe} dropped the blade and fell.",
            "The goblin {foe} fell in a heap." } },
    ["plugger spazzring"] = {   -- a leper gnome; Shadow Bolt, Immolate, Banish, Curse of Tongues
        hook = "shadow",
        fall = {
            "{foe}'s shadow bolt struck {who} and dropped {who}.",
            "{foe} set {who} burning and kept the shadow coming.",
            "{foe} cursed {who}'s tongue, and {who} fell before a spell came out." },
        own = {
            "{foe}'s shadow struck {who} and put {who} down.",
            "One bolt from {foe} laid {who} out." },
        kill = {
            "{foe} slumped over and did not rise.",
            "The leper gnome {foe} toppled over." } },
}

-- Lower Blackrock Spire (rare ogres)
Lords {
    place = "lower blackrock spire",
    ["spirestone lord magus"] = {   -- an ogre mage; Arcane Bolt, Polymorph, Bloodlust
        hook = "arcane bolts",
        fall = {
            "{foe}'s arcane bolt struck {who} and dropped {who}.",
            "{foe} turned {who} into a sheep, and the ogres did the rest.",
            "{foe} drove the other ogres into a frenzy, and they dropped {who}." },
        own = {
            "{foe}'s arcane bolt struck {who} and put {who} down.",
            "One bolt from {foe} laid {who} out." },
        kill = {
            "{foe} fell with a spell still on its lips.",
            "The ogre mage {foe} toppled over." } },
    ["spirestone butcher"] = {   -- an ogre; no abilities on record
        hook = "fists",
        fall = {
            "{foe} struck {who} down with one great blow.",
            "{foe}'s fist hit {who} square and dropped {who}." },
        own = {
            "{foe} hit {who} square and put {who} down.",
            "One blow from {foe} laid {who} out." },
        kill = {
            "{foe} toppled like a felled tree.",
            "The ogre {foe} crashed over and lay still." } },
    ["spirestone battle lord"] = {   -- an ogre; no abilities on record
        hook = "fists",
        fall = {
            "{foe} beat {who} back step by step and dropped {who}.",
            "{foe}'s fist hit {who} square and dropped {who}." },
        own = {
            "{foe} hit {who} square and put {who} down.",
            "One great swing from {foe} laid {who} out." },
        kill = {
            "{foe} crashed onto its back and did not rise.",
            "The ogre {foe} swayed and fell." } },
}

-- Sunken Temple
Lords {
    place = "sunken temple",
    ["weaver"] = {   -- a green drake; Acid Breath, Wing Flap (knocks back)
        hook = "acid breath",
        fall = {
            "{foe}'s acid breath washed over {who} and dropped {who}.",
            "{foe}'s wings beat {who} back and the breath came after.",
            "{foe} breathed acid at {who}, and {who} fell in it." },
        own = {
            "{foe}'s acid breath caught {who} and put {who} down.",
            "One sweep of {foe}'s wings laid {who} out." },
        kill = {
            "{foe} crashed down with its wings spread.",
            "The green drake {foe} gave a last hiss and fell." } },
}
