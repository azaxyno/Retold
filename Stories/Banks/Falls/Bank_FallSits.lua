-- Retold - Banks/Falls/Bank_FallSits.lua (1.3, pass 2a: Layer 3 of a fall)
-- A friend's fall told by the situation alone, where neither the lord nor
-- the kind of foe has a line (NarratorFalls.lua). Facts only: who fell,
-- whether the rest held, whether it was the same person again, whether the
-- lord died in that same fight, who stood where. Never who struck the blow.
--   sit.alone      one fell and the others held   (.foe: {foe} named; `claims`
--                  marks the wordings that say they finished the fight, drawn
--                  only where it was won and nobody watches it from the ground)
--   sit.again      the same person down again     (.foe: {foe} named)
--   sit.inKill     fell in the fight the lord lost ({foe})
--   sit.cascade    after a list of falls: the rest came down one by one
--   sit.all        after a list of falls: nobody was left standing
--   sit.frontFirst after a list of falls: it began with the one in front
--   sit.mendFirst  after a list of falls: it began with the one mending them
-- Slots {who}, {foe}; never at a sentence's start. (pass 2c) {them}, {their},
-- {they} and {were} are the fallen's own recorded forms ("her", "his", "she was"),
-- "them" / "they were" only where nobody recorded who they are. No "went down", no
-- game word, no figure, no long dash, plain ASCII, nothing felt.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    ["sit.alone"] = { need = { "sit:alone" }, lines = {
        "{who} fell. The others held, and finished it without {them}.",
        "{who} dropped, and the rest kept their feet and their tempers.",
        "{who} hit the floor; nobody else joined {them} there.",
        "{who} was the only one to fall, which is a lonely sort of record." },
        -- ("only": said of the whole night, so only where the night held one fall)
        claims = { [1] = "finish", [4] = "only" } },
    ["sit.alone.foe"] = { need = { "sit:alone", "foe" }, lines = {
        "{who} fell in the fight with {foe}. The others held, and finished it without {them}.",
        "{who} dropped in the fight with {foe}, and the rest kept their feet.",
        "{who} hit the floor in the fight with {foe}; nobody else joined {them} there.",
        "The fight with {foe} cost {who} {their} footing and nobody else theirs." },
        claims = { [1] = "finish" } },
    ["sit.again"] = { need = { "sit:again" }, lines = {
        "{who} was on the floor again, which was becoming a habit.",
        "{who} dropped once more. The floor was getting to know {them}.",
        "And {who} fell again, by now with some practice at it." } },
    ["sit.again.foe"] = { need = { "sit:again", "foe" }, lines = {
        "{who} was on the floor again, this time in the fight with {foe}.",
        "In the fight with {foe}, {who} dropped once more. The floor was getting to know {them}.",
        "{who} fell again, in the fight with {foe}, by now with some practice at it." } },
    ["sit.inKill"] = { need = { "sit:inKill", "foe" }, lines = {
        "{who} fell in the fight with {foe} and missed the end of it, which was the good part.",
        "{who} did not see {foe} finished; {they} {were} on the floor by then.",
        "{who} fell before the fight with {foe} was won, and heard about the ending afterwards." } },
    ["sit.cascade"] = { need = { "sit:cascade" }, lines = {
        "The rest followed, one after another.",
        "After that the others came down one by one.",
        "Then the others dropped in turn, like a row of chairs." } },
    ["sit.all"] = { need = { "sit:all" }, lines = {
        "Nobody was left on their feet.",
        "When it was over, not one of them was standing.",
        "By the end the floor had all of them." } },
    ["sit.frontFirst"] = { need = { "sit:frontFirst" }, lines = {
        "It began at the front.",
        "The front gave way, and the rest had nothing left to stand behind.",
        "Losing the front that early is never a good start." } },
    ["sit.mendFirst"] = { need = { "sit:mendFirst" }, lines = {
        "It began with the one who had been keeping them on their feet.",
        "With the mending gone, the rest did not last long.",
        "Losing the one who kept them standing is never a good start." } },

    -- (1.4, Solo Living Volumes) a fall on the open road, alone, with no run
    -- (NarratorFalls.lua, F.Solo). Nobody else was there: no "the others".
    --   sit.solo         no foe and no cause the game named
    --   sit.solo.foe     a foe with no lines of its own and no kind ({foe})
    --   sit.solo.player  an enemy player ({foe}, the full name)
    --   sit.world.*      the world itself, by the cause the game gave: a long
    --                    fall, deep water, exhaustion in open water, fire, lava,
    --                    slime. Nobody is blamed; nothing felt.
    ["sit.solo"] = { need = { "solo" }, lines = {
        "{who} fell out on the road, and the road kept to itself what did it.",
        "Something out on the road put {who} on the ground, and left no name behind.",
        "{who} was struck down out there, and nobody wrote down by what." } },
    ["sit.solo.foe"] = { need = { "solo", "foe" }, lines = {
        "{foe} caught {who} alone on the road and put {them} on the ground.",
        "{who} met {foe} on the road and did not walk away from it.",
        "{foe} got the better of {who} out on the open road." } },
    ["sit.solo.player"] = { need = { "solo", "player" }, lines = {
        "{foe} cut {who} down on the open road.",
        "{who} met {foe} on the road, and it was no beast that put {them} on the ground.",
        "{foe} found {who} alone and left {them} lying in the road." } },
    ["sit.world.falling"] = { need = { "world:falling" }, lines = {
        "{who} misjudged a drop, and the ground did the rest.",
        "{who} stepped off an edge that was a good deal higher than it looked.",
        "{who} dropped a long way, and the landing was the end of it." } },
    ["sit.world.drowning"] = { need = { "world:drowning" }, lines = {
        "The water closed over {who}, and {who} did not come up in time.",
        "{who} ran out of breath under the water.",
        "{who} stayed under too long, and the deep water kept {them}." } },
    ["sit.world.fatigue"] = { need = { "world:fatigue" }, lines = {
        "{who} swam out past the point where strength runs out.",
        "{who} went too far into open water, until {their} strength gave out.",
        "Out in the far water, the strength of {who} simply ran out." } },
    ["sit.world.fire"] = { need = { "world:fire" }, lines = {
        "{who} stood too long in the flames.",
        "Fire caught {who}, and {who} did not get clear of it.",
        "{who} strayed into open flame and did not come out of it." } },
    ["sit.world.lava"] = { need = { "world:lava" }, lines = {
        "{who} put a foot wrong beside the molten rock, and that was enough.",
        "The molten rock took {who}.",
        "{who} strayed into burning rock and did not come out of it." } },
    ["sit.world.slime"] = { need = { "world:slime" }, lines = {
        "{who} waded into the green slime, and it ate through {them}.",
        "The bubbling slime took {who}.",
        "{who} stood too long in the bubbling green slime." } },
}

ns.NARRATOR_BANKS.fallsits = { enUS = enUS }
