-- Retold - Banks/Bank_Page.lua (1.3, the Blackfathom narrator slice, task 3)
-- The narrator's own voice on the new Page 1 (NarratorScenesV2.lua, behind
-- its switch): a wry chronicler with an opinion about the night, standing
-- only on what was counted. Every group needs the facts that earn it
-- (NarratorScenesV2.lua V.Facts; "sig:" a fired signal of NarratorSignals,
-- "spine:" the plan's spine); ns.BankBest picks the group with the most
-- needs that all hold, the book's seed and cooldown ring pick the wording.
--   (the author 13 Dec: no line after the opening says how the night went.
--   What the night was about is told once, at its end: kick.*. The opening
--   holds the door, who came back and the look of the place, nothing counted.)
--   fold.*   routine lords in one clause ({lords}: "A, B and C"; {were}, {they}: "was", "it" for one lord)
--   turn.*   after the party's one full fall, when it never came again
--   stage.*  the lead line of a staged block of talk, 6-12 words, ends ":"
--   tease.*  the one friendly jab a page ({S}, {n}, {total}: counts as words)
--   kick.*   the last line, in place of the plain closing
-- Rules for a line: no feeling, thought or motive nobody logged; no game
-- words (S.GAME_WORDS), no figures, no long dash, plain ASCII; a cause only
-- where its facts are needed ("grudgeTalk": talk on the way back AND the
-- next try cost nobody). Every group holds three wordings or more (task 4),
-- and Dev/writer/narrative_lint.lua keeps them clear of stock fantasy phrases.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- routine lords in one clause
    ["fold"] = { need = { "fold" }, lines = {
        "{lords} came and went without anyone falling.",
        "{lords} gave them very little trouble.",
        "{lords} {were} beaten, and nobody had to be raised." } },
    -- (a lord is not an event: "the fight with" one was over; many "fell")
    ["fold.quick.one"] = { need = { "fold", "quick", "foldOne" }, lines = {
        "{lords} barely slowed them down.",
        "{lords} hardly held them up at all.",
        "The fight with {lords} was over almost before it began." } },
    ["fold.quick.many"] = { need = { "fold", "quick", "foldMany" }, lines = {
        "{lords} barely slowed them down.",
        "{lords} hardly held them up at all.",
        "{lords} fell almost as soon as the fights began." } },
    ["fold.after"] = { need = { "fold", "afterWipe" }, lines = {
        "After that, {lords} went quietly.",
        "After that, {lords} gave them no trouble at all.",
        "After that, {lords} came and went without a fuss." } },

    -- the turn after the one full fall
    -- the grudge as a peak, where the lord fell ({foe}; {lost} = once, twice, three times)
    ["peak.grudge"] = { need = { "sig:grudge" }, lines = {
        "{foe} had thrown them back {lost}. The next time, {foe} fell at last.",
        "Thrown back {lost} by {foe}, they went in again, and this time {foe} fell at last.",
        "{foe} had the better of them {lost}. Then the tables turned, and {foe} fell at last." } },
    ["peak.grudge.clean"] = { need = { "sig:grudge", "clean" }, lines = {
        "{foe} had thrown them back {lost}. The next time, {foe} fell at last and took none of them along.",
        "Thrown back {lost} by {foe}, they went in again, and {foe} fell at last while every one of them stayed on their feet.",
        "{foe} had turned them back {lost}. This time {foe} fell at last, and none of them followed." } },
    -- (pass 2: it names what did not come again, the whole party down at
    -- once; a single fall after it is not against it, and the turn is never
    -- said right before one: NarratorFrame.lua)
    ["turn"] = { need = { "wipe", "noWipeAfter" }, lines = {
        "Once was enough. The whole party never hit the floor together again.",
        "That was the only time the floor had all of them at once.",
        "The whole party was never down together again." } },

    -- the lead of a staged block (6 to 12 words, ends on a colon)
    ["stage"] = { need = { "stage" }, lines = {
        "At one point along the way, the talk went like this:",
        "Somewhere along the way, this passed between them:",
        "A little further on, this was said between them:" } },
    ["stage.questions"] = { need = { "stage", "shape:questions" }, lines = {
        "Somewhere on the way down, a question came up, and an answer:",
        "Partway in, somebody had a question, and somebody had an answer:",
        "Along the way a question was asked, and answered:" } },
    ["stage.volley"] = { need = { "stage", "shape:volley" }, lines = {
        "For a minute or so, the talk ran quicker than the fighting:",
        "For a moment, the talk got lively:",
        "The talk came quick just then, back and forth:" } },
    ["stage.wayback"] = { need = { "stage", "shape:wayback" }, lines = {
        "The long walk back left plenty of time for talk:",
        "On the way back, the talk went like this:",
        "The walk back was long, and the talk went like this:" } },
    ["stage.rp"] = { need = { "stage", "shape:rp" }, lines = {
        "For a while, each of them spoke in their own voice:",
        "For a stretch, they talked as the people they were down there:",
        "For a few lines, they stayed in their parts:" } },
    ["stage.kill"] = { need = { "stage", "after:kill" }, lines = {
        "{foe} was hardly down before the talk started up:",
        "With {foe} down, the talk picked up straight away:",
        "{foe} had barely hit the stone when the talk began:" } },
    ["stage.end"] = { need = { "stage", "after:kill", "after:end" }, lines = {
        "Even with the place won, the talk ran on a little:",
        "The work was done, and still the talk ran on:",
        "The place was theirs, and still the talk went on:" },
        claims = { [3] = "theirs" } },

    -- the one friendly jab
    ["tease"] = { need = { "tease" }, lines = {
        "{S} kept the flagstones company: {n} falls out of {total}.",
        "If the floor kept count, it would name {S}: {n} of {total}.",
        "{S} spent more of the night on the floor than anyone: {n} falls out of {total}." } },
    ["tease.upright"] = { need = { "tease", "upright" }, lines = {
        "{S} saw more of the floor than anyone, {n} of {total}, but stood at the end.",
        "{S} kissed the flagstones {n} times out of {total}, and stood when it counted.",
        "{S} was on the floor {n} times out of {total}, and upright at the end." } },

    -- kickers (`claims`: the wordings that say "the place was theirs", said
    -- once a telling: NarratorFrame.lua Fr.KickFree, NarratorStage.lua St.Lead)
    ["kick.errors"] = { need = { "spine:errors", "finalDown" }, lines = {
        "The lords had turned out to be the easy part.",
        "For all that, the place was theirs by the end.",
        "In the end the place was theirs, lords and corridors alike." },
        claims = { [2] = "theirs", [3] = "theirs" } },
    -- (pass 2c) "once" only where the whole party fell once (noWipeAfter)
    ["kick.errors.road"] = { need = { "spine:errors", "lordsClean", "wipeRoad", "finalDown" }, lines = {
        "The lords had cost them nothing. The halls between had put the whole party on the floor.",
        "Not one lord had cost them a single fall. The halls between had put down the whole party.",
        "No lord had put a single one of them on the floor. The halls between had put all of them there." } },
    ["kick.errors.road.once"] = { need = { "spine:errors", "lordsClean", "wipeRoad", "finalDown", "noWipeAfter" }, lines = {
        "The whole party had fallen once in the halls, and not one lord had managed as much.",
        "The lords had cost them nothing. The halls between had put the whole party on the floor.",
        "No lord had put a single one of them on the floor. The halls between had put all of them there." } },
    ["kick.errors.road.n"] = { need = { "spine:errors", "lordsClean", "wipeRoad", "finalDown", "roadN" }, lines = {
        "The lords had cost them nothing. The halls between had cost {n} falls.",
        "{n} falls along the way, and not one of them to a lord.",
        "The lords had cost them nothing. The halls between had put the whole party on the floor." } },
    ["kick.errors.road.n.once"] = { need = { "spine:errors", "lordsClean", "wipeRoad", "finalDown", "roadN", "noWipeAfter" }, lines = {
        "The lords had cost them nothing. The halls between had cost {n} falls.",
        "The whole party had fallen once in the halls, and not one lord had managed as much.",
        "{n} falls along the way, and not one of them to a lord." } },
    ["kick.grudge"] = { need = { "sig:grudge", "finalDown" }, lines = {
        "{foe} had sent them back before. Not this time.",
        "{foe} had won the first round, and did not get another.",
        "{foe} had the better of them once, and it did not happen again." } },
    ["kick.grudge.talk"] = { need = { "sig:grudge", "grudgeTalk", "finalDown" }, lines = {
        "Whatever was said on the walk back did the trick: the next time, {foe} fell and nobody followed.",
        "Something said on the way back must have helped. The next try at {foe} cost nobody a thing.",
        "Whatever was talked over on the way back, the next try at {foe} went cleaner." } },
    ["kick.marathon"] = { need = { "spine:marathon", "finalDown" }, lines = {
        "Most of the night went on it, but the place was theirs.",
        "The night took its time, and the work got done.",
        "The night ran long, and the work got done." },
        claims = { [1] = "theirs" } },
    ["kick.social"] = { need = { "spine:social", "finalDown" }, lines = {
        "The party talked its way in, and talked its way out again.",
        "For all the talk, the work got done.",
        "A lot was said, a good deal was done, and the place was theirs." },
        claims = { [3] = "theirs" } },
    ["kick.clean"] = { need = { "noFall", "finalDown" }, lines = {
        "All of them walked out the way they walked in, on their feet.",
        "Every one of them walked out on their own two feet.",
        "Everyone who went in walked out." } },
    ["kick.fewfalls"] = { need = { "plainNight", "fewFalls", "finalDown" }, lines = {
        "One or two had met the floor, and the place was theirs all the same.",
        "A fall or two along the way, and still the place was theirs.",
        "The floor had one or two of them, and no more than that." },
        claims = { [1] = "theirs", [2] = "theirs" } },
    ["kick.manyfalls"] = { need = { "plainNight", "manyFalls", "finalDown" }, lines = {
        "It had cost them a great deal of floor, and the place was theirs all the same.",
        "They had fallen often, and still the place was theirs.",
        "The floor had seen plenty of them that night, and the place was theirs all the same." },
        claims = { [1] = "theirs", [2] = "theirs", [3] = "theirs" } },
}

ns.NARRATOR_BANKS.page = { enUS = enUS }
