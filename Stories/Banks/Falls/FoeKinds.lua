-- Retold - Banks/Falls/FoeKinds.lua (1.3, pass 2w)
-- Layer 2 of a friend's fall: what KIND of foe it was, told from its NAME.
-- Data only. A list, first match wins, so the most specific kinds come first
-- and the broad ones last. A foe's name is lower-cased and a keyword is a
-- plain substring of it, so a keyword is long enough not to sit inside an
-- unrelated word (no "ice", "ram", "owl", "imp", "ember", "rain", "river").
-- A name that matches nothing has no kind: the situation line stands alone.
-- Nothing here is recorded: the creature's own type is not saved yet, so
-- every old run and book can be read with the same list.
--   ns.FOE_KINDS = { { key = "murloc", words = { "murloc", ... } }, ... }
--   ns.FoeKind(name) -> key or nil   (the one small reader, for the checker
--                                      and the engine; ns.FoeKindOf is the same)
-- A kind may carry a `hook` (22 of them do; a kind with none says no hook line) (Recall R1): what that kind strikes with, true of the whole kind,
-- said as "{foe}'s {hook}" when a lord has none of his own.
-- The wordings for each key are in Bank_FallKinds.lua ("kind.<key>").
local _, ns = ...

ns.FOE_KINDS = {
    -- the dead who talk, the sea-folk, the tribes
    { key = "lich",        hook = "necrotic chill", words = { "lich", "necromancer", "necrolyte", "deathcaller" } },
    { key = "naga",        hook = "barbed trident", words = { "naga", "blackfathom", "sea witch", "siren", "myrmidon" } },
    { key = "murloc",      hook = "rusted spear", words = { "murloc", "tidehunter", "coastrunner", "mrgl" } },
    { key = "troll",       hook = "jagged throwing axe", words = { "troll", "witch doctor", "voodoo", "headhunter", "sandfury" } },
    { key = "ogre",        hook = "ironbound club", words = { "ogre" } },
    -- made things and the dead
    { key = "mechanical",  hook = "iron pistons", words = { "golem", "construct", "robot", "mech", "shredder", "harvester", "harvest reaper", "automaton", "clockwork", "tunneler", "machine", "pummeler", "gnomish", "annihilator", "turret", "drill" } },
    { key = "abomination", hook = "heavy butcher cleaver", words = { "abomination", "monstrosity", "flesh", "stitched", "patchwork", "amalgam", "horror" } },
    { key = "skeleton",    words = { "skeleton", "skeletal", "ghoul", "zombie", "corpse", "bonewalker", "bonepaw", "undead", "revenant", "rotting" } },
    { key = "spirit",      hook = "icy claws", words = { "ghost", "spirit", "wraith", "specter", "spectre", "phantom", "banshee", "haunt", "apparition", "shade", "spook" } },
    -- people with a cause or a trade
    { key = "cultist",     hook = "notched ritual dagger", words = { "cultist", "acolyte", "twilight", "devotee", "disciple", "initiate" } },
    -- only the Light's own fanatics: a "priestess" of the tide or of the
    -- dark is not one (the place and the cause above and below come first)
    { key = "zealot",      hook = "heavy iron mace", words = { "scarlet", "crusade", "zealot", "inquisitor", "templar" } },
    { key = "bandit",      hook = "rusted dagger", words = { "bandit", "pirate", "defias", "outlaw", "thief", "smuggler", "cutthroat", "brigand", "buccaneer", "bloodsail", "highwayman", "pillager", "footpad" } },
    { key = "mage",        words = { "mage", "magus", "arcanist", "sorcer", "enchanter", "conjurer", "evoker", "illusionist", "summoner", "invoker", "hydromancer", "pyromancer", "geomancer", "warlock" } },
    { key = "pack",        hook = "notched wooden club", words = { "gnoll", "kobold", "quilboar", "trogg", "bristleback", "razormane" } },
    { key = "wild",        words = { "centaur", "furbolg", "gnarlpine", "druid", "shaman", "tribesman", "wildkin", "kolkar", "maraudine" } },
    -- from elsewhere
    { key = "demon",       words = { "demon", "felguard", "felhound", "fel ", "voidwalker", "succubus", "doomguard", "infernal", "satyr", "shivarra", "fiend", "hellcaller" } },
    { key = "dragonkin",   hook = "razor talons", words = { "dragon", "drake", "whelp", "wyrm", "wyvern", "drakonid", "brood" } },
    { key = "ooze",        hook = "caustic slime", words = { "ooze", "slime", "jelly", "fallout", "sludge", "blob", "aberration", "mutant", "toxic", "noxious", "gelatinous", "eyestalk", "gazer", "tentacle" } },
    { key = "plant",       hook = "barbed vines", words = { "thorn", "bramble", "briar", "treant", "lasher", "sapling", "fungal", "fungus", "mushroom", "moss", "vines" } },
    { key = "giant",       hook = "massive fists", words = { "giant", "ancient", "titan", "colossus", "behemoth", "goliath", "cyclops", "ettin" } },
    { key = "soldier",     words = { "goblin", "dwarf", "dark iron", "soldier", "guardsman", "footman", "defender", "knight", "sergeant", "militia", "legionnaire", "foreman", "taskmaster", "miner", "engineer", "bearer", "blackrock" } },
    -- beasts (before the elements, so a frost wolf is a wolf)
    { key = "predator",    hook = "sharp fangs", words = { "wolf", "worg", "panther", "tiger", "lion", "cougar", "saber", "stalker", "prowler", "jackal", "hyena", "leopard", "lynx", "coyote", "mastiff" } },
    { key = "venom",       words = { "spider", "scorpid", "scorpion", "serpent", "snake", "viper", "cobra", "adder", "widow", "recluse", "venom" } },
    { key = "aquatic",     words = { "crab", "crawler", "lobster", "crocolisk", "turtle", "tortoise", "shark", "snapjaw", "snapclaw", "clam", "alligator", "pincer", "snapper" } },
    { key = "charger",     words = { "boar", "raptor", "lizard", "devilsaur", "kodo", "bull", "rhino", "bison", "basilisk" } },
    { key = "crushing",    hook = "heavy clawed paws", words = { "bear", "gorilla", "yeti", "mauler", "grizzly", "brute" } },
    -- the four elements
    { key = "fire",        hook = "roaring embers", words = { "fire", "flame", "embers", "magma", "lava", "cinder", "molten", "inferno", "scorch", "furnace", "blaze" } },
    { key = "frost",       hook = "biting frost", words = { "frost", "frozen", "glacier", "icicle", "icy", "snow", "blizzard" } },
    { key = "water",       hook = "heavy surge", words = { "water", "tidal", "tide", "wave" } },
    { key = "earth",       hook = "granite fists", words = { "earth", "stone", "rock", "boulder", "granite", "gravel", "crag", "clay", "obsidian" } },
    { key = "air",         hook = "howling wind", words = { "wind", "gale", "cyclone", "tempest", "lightning", "storm", "whirlwind", "gust", "zephyr", "thunder", "cloud" } },
    -- last, because short words hide in longer ones
    { key = "winged",      words = { "harpy", "hawk", "eagle", "vulture", "wasp", "hornet", "swarm", "gryphon", "raven", "crows", "carrion", "locust", "scarab", "beetle", "dragonfly", "bloodfly", "fruit bat", "cave bat", "giant bat", "dire bat", "blind bat", "blood bat", "vampire bat", "bats" } },
}

-- the kind of a foe by its name, or nil
if not ns.FoeKind then
function ns.FoeKind(name)
    local low = tostring(name or ""):lower()
    if low == "" then return nil end
    for _, kind in ipairs(ns.FOE_KINDS) do
        for _, w in ipairs(kind.words) do
            if low:find(w, 1, true) then return kind.key end
        end
    end
    return nil
end
end
ns.FoeKindOf = ns.FoeKindOf or ns.FoeKind
