-- Retold - Banks/Bank_Combat.lua (1.1.0, writer overhaul phase 4)
-- How a fight is told, for the built-in writer: the sentences of a
-- spotlight fight and of a run of routine bosses. Data only, one table
-- per language; picked through pen.Bank (Run-ID seed, cooldown ring).
--
-- Forever shows a recording only its own side of a fight, so every
-- group declares the facts it needs (`need`) and is said only when the
-- fight holds each of them (Combat.Facts reads them from the verified
-- record of NarratorCombat.lua, nothing else):
--   "myMoves"   the recorder's own moves are logged; with it the school
--               all of them share: "fire" "frost" "arcane" "shadow"
--               "holy" "nature" "heal" "shield" "melee" "shot" "trap"
--   "tank"      the roster names exactly one tank, who did not fall
--   "healer"    the roster names exactly one healer, who did not fall
--   "noFall"    nobody fell in the fight
--   "quick"     over in half a minute     "long"   two minutes or more
--   "flee"      a foe turned to run       "fleeMany"   more than one did
--   "cc"        a party member was caught by the foe's crowd control
--   "pet"       a party member's pet died in it
--   "wipes"     the party fell to this foe before the kill
--   "resets"    the foe reset before the kill
--   "montage"   a run of routine bosses   "way"   with fights between
-- A line never names another player's spell or blow: of the others the
-- log holds only who they are (class, role) and whether they fell.
-- Slots: {who} the recorder, {moves} their logged moves, {tank},
-- {healer}, {whom} {what} the one caught and by what, {owner} {pet},
-- {foe}, {list} the bosses of a montage, {foes} the fights between.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- the recorder's own part
    ["moves"] = { need = { "myMoves" }, lines = {
        "{who} fought with {moves}.", "{who} threw {moves} into the fight.", "{whose} part in it was {moves}.",
        "{who} answered with {moves}." } },
    ["moves.fire"] = { need = { "myMoves", "fire" }, lines = {
        "{who} answered with fire: {moves}.", "{who} burned at it with {moves}.", "{whose} part in it was fire, {moves}." } },
    ["moves.frost"] = { need = { "myMoves", "frost" }, lines = {
        "{who} answered with frost: {moves}.", "{who} met it with cold, {moves}.", "{whose} part in it was {moves}, all of it cold." } },
    ["moves.arcane"] = { need = { "myMoves", "arcane" }, lines = {
        "{who} answered with the arcane: {moves}.", "{who} poured {moves} into it.", "{whose} part in it was {moves}." } },
    ["moves.shadow"] = { need = { "myMoves", "shadow" }, lines = {
        "{who} answered with shadow: {moves}.", "{who} set {moves} on it." } },
    ["moves.holy"] = { need = { "myMoves", "holy" }, lines = {
        "{who} answered with the Light: {moves}.", "{who} struck with {moves}." } },
    ["moves.nature"] = { need = { "myMoves", "nature" }, lines = {
        "{who} called on {moves}.", "{who} answered with {moves}." } },
    ["moves.heal"] = { need = { "myMoves", "heal" }, lines = {
        "{who} spent the fight mending, with {moves}.", "{whose} part in it was mending: {moves}." } },
    ["moves.shield"] = { need = { "myMoves", "shield" }, lines = {
        "{who} put up {moves}.", "{who} had {moves} to fall back on." } },
    ["moves.melee"] = { need = { "myMoves", "melee" }, lines = {
        "{who} went at it up close, with {moves}.", "{whose} part in it was close work: {moves}." } },
    ["moves.shot"] = { need = { "myMoves", "shot" }, lines = {
        "{who} kept shooting: {moves}.", "{whose} part in it was {moves}, shot after shot." } },
    ["moves.trap"] = { need = { "myMoves", "trap" }, lines = {
        "{who} had {moves} laid for it.", "{who} set {moves} in its way." } },

    -- the others: who they are and that they stood, never what they cast
    ["tank"] = { need = { "tank" }, lines = {
        "{tank} stood at the front of it from first to last.", "{tank} held the front and did not go down.", "At the front {tank} took it and stayed standing." } },
    ["healer"] = { need = { "healer", "noFall" }, lines = {
        "Nobody fell, with {healer} keeping them on their feet.", "{healer} kept them all standing through it.", "With {healer} behind them, nobody went down." } },
    ["roles"] = { need = { "tank", "healer", "noFall" }, lines = {
        "{tank} held the front, {healer} kept them standing, and nobody fell.", "With {tank} in front and {healer} behind, nobody went down." } },

    -- how long it took (only where the kill line has not said it)
    ["quick"] = { need = { "quick" }, lines = { "It was over almost as soon as it began.", "It did not take long.", "It was short work." } },
    ["long"] = { need = { "long" }, lines = { "It was a long fight, and a grinding one.", "It went on and on before it was done.", "It took a long time to end." } },

    -- what the recording saw of the foe's side
    ["flee"] = { need = { "flee" }, lines = { "One of the foe broke and ran before the end.", "Before it was over, one of them turned to run." } },
    ["fleeMany"] = { need = { "flee", "fleeMany" }, lines = { "More than one of the foe broke and ran.", "Before the end they were running, more than one of them." } },
    ["cc"] = { need = { "cc" }, lines = {
        "{whom} was caught in {what} in the middle of it.", "In the middle of it {whom} was caught in {what}.", "For a moment {what} had {whom}." } },
    ["pet"] = { need = { "pet" }, lines = {
        "{owner}'s pet {pet} did not see the end of it.", "{pet}, {owner}'s pet, fell in it.", "It cost {owner} {pet}." } },

    -- driven back, and back again
    ["wipes"] = { need = { "wipes" }, lines = {
        "They had been driven back from here once, and had come back.", "This was the fight that had thrown them out before." } },
    ["resets"] = { need = { "resets" }, lines = {
        "It had slipped them once already.", "The first try had come to nothing, and this one did not." } },

    -- routine bosses in a row
    ["montage"] = { need = { "montage" }, lines = {
        "{list} fell one after the other.", "{list} went down in turn.", "One after the other, {list} fell.",
        "Further in, {list} fell one after the other.", "{list} did not hold them long." } },
    ["montageWay"] = { need = { "montage", "way" }, lines = {
        "Past {foes}, {list} fell one after the other.", "The way led through {foes}; {list} went down in turn.",
        "Through {foes} they went, and {list} fell one after the other.", "Beyond {foes}, {list} went down one by one." } },
    ["montageOne"] = { need = { "montage" }, lines = {
        "On the way, {foe} fell.", "{foe} went down on the way.", "Along the way they brought down {foe}.", "{foe} did not hold them long." } },
    ["montageOneWay"] = { need = { "montage", "way" }, lines = {
        "Past {foes}, {foe} went down.", "The way led through {foes}, and {foe} fell on it.",
        "Through {foes} they went, and brought down {foe}.", "Beyond {foes}, {foe} fell." } },
}

local Combat = { enUS = enUS }
ns.NARRATOR_BANKS.combat = Combat

-- A move's school, from its own name (the recorder's logged moves only).
-- First match wins; a move that names none has no school.
Combat.SCHOOL = {
    { "heal", { "heal", "renew", "mend", "rejuvenation", "regrowth", "flash of light", "holy light", "lesser healing wave", "healing wave", "bandage" } },
    { "shield", { "shield", "barrier", "ward", "ice block" } },
    { "trap", { "trap" } },
    { "fire", { "fire", "flame", "scorch", "pyro", "immolat", "blast wave", "searing" } },
    { "frost", { "frost", "ice", "blizzard", "cone of cold", "chill" } },
    { "arcane", { "arcane" } },
    { "shadow", { "shadow", "corruption", "curse of", "mind blast", "mind flay", "drain" } },
    { "holy", { "smite", "holy", "judgement", "exorcism", "consecration", "hammer of" } },
    { "nature", { "lightning", "wrath", "moonfire", "starfire", "earth shock", "sting" } },
    { "shot", { "shot", "multi%-shot", "throw", "shoot" } },
    { "melee", { "strike", "slam", "cleave", "rend", "sunder", "backstab", "eviscerate", "sinister", "gouge", "claw", "bite", "maul", "swipe", "stormstrike", "execute", "revenge", "bash" } },
}
function Combat.School(move)
    local low = tostring(move or ""):lower()
    for _, row in ipairs(Combat.SCHOOL) do
        for _, pat in ipairs(row[2]) do
            if low:find(pat) then return row[1] end
        end
    end
    return nil
end

Combat.QUICK, Combat.LONG = 30, 120

-- The facts of one fight, for pen.Bank. c: its verified record
-- (NarratorCombat.lua); moves: the recorder's moves fit to tell.
function Combat.Facts(c, moves)
    local f = {}
    c = c or {}
    if moves and #moves > 0 then
        f.myMoves = true
        local school = Combat.School(moves[1])
        for i = 2, #moves do
            if Combat.School(moves[i]) ~= school then school = nil end
        end
        if school then f[school] = true end
    end
    local fell = {}
    for _, who in ipairs(c.fell or {}) do fell[who] = true end
    if #(c.fell or {}) == 0 and not c.wipe then f.noFall = true end
    local tank, healer, tanks, healers
    tanks, healers = 0, 0
    for name, role in pairs(c.roles or {}) do
        if role == "TANK" then tank, tanks = name, tanks + 1 elseif role == "HEALER" then healer, healers = name, healers + 1 end
    end
    if tanks == 1 and not fell[tank] and not c.wipe then f.tank, f.tankName = true, tank end
    if healers == 1 and not fell[healer] and not c.wipe then f.healer, f.healerName = true, healer end
    local dur = tonumber(c.dur)
    if dur and dur > 0 and dur <= Combat.QUICK then f.quick = true end
    if dur and dur >= Combat.LONG then f.long = true end
    if (tonumber(c.flee) or 0) >= 1 then f.flee = true end
    if (tonumber(c.flee) or 0) >= 2 then f.fleeMany = true end
    if #(c.cc or {}) > 0 then f.cc = true end
    if #(c.petDeaths or {}) > 0 then f.pet = true end
    if (tonumber(c.wipes) or 0) > 0 then f.wipes = true end
    if (tonumber(c.resets) or 0) > 0 then f.resets = true end
    return f
end
