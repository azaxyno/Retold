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
}

ns.NARRATOR_BANKS.fallsits = { enUS = enUS }
