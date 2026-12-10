-- Retold - Banks/Bank_DungeonReturn.lua (1.1.0, endgame ruling B2)
-- "The Return" for a dungeon book: a book that follows an earlier bound
-- book of the same dungeon, with something new in it, opens on what
-- changed (NarratorRaidReturn.lua RR.ForDungeon picks and fills these
-- through ns.BankSay). Data only, one table per language. The groups and
-- slots are the raid Return's (Bank_RaidReturn.lua), with the dungeon's
-- own spans of time and one more group:
--   back.day back.days back.weeks back.long back.plain back.often
--   progress.*  crew.*  as the raid's
--   find        {who} came home with something worth the keeping
-- {crowd} is "the party". The opening follows the book's first sentence,
-- which has already named the place and the people.
-- Rules for a line: only what the two books' saved facts hold; it
-- compares and never retells; "the last time", never "the first time"
-- or "at last"; no numbers, no game words, three wordings or more.
-- In character later: only these wordings change.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- ---- they had been here before ----------------------------------
    ["back.day"] = { need = { "back", "day" }, lines = {
        "They had been down here only hours before.",
        "It was the same day, and they were back.",
        "The place had hardly had time to forget them.",
    } },
    ["back.days"] = { need = { "back", "days" }, lines = {
        "They had walked this way only days before.",
        "It had been a few days since the last time.",
        "The last visit was still fresh in their minds.",
    } },
    ["back.weeks"] = { need = { "back", "weeks" }, lines = {
        "It had been some weeks since they had last come this way.",
        "Weeks had passed since the last time they stood here.",
        "They had not been down here for weeks.",
    } },
    ["back.long"] = { need = { "back", "long" }, lines = {
        "It had been a long while since the last time, long enough for the way in to feel strange again.",
        "The last time lay far behind them.",
        "Much had happened since the last time they came this way.",
    } },
    ["back.plain"] = { need = { "back" }, lines = {
        "They had been here before.",
        "It was not their first time in these halls.",
        "The way was not new to them.",
    } },
    ["back.often"] = { need = { "back", "often" }, lines = {
        "By now they knew the way without asking.",
        "The road down here had grown familiar under their feet.",
        "It was no longer a new thing, to come this way.",
    } },

    -- ---- what changed ----------------------------------------------
    ["progress.wallFell"] = { need = { "progress", "wallFell", "lord" }, lines = {
        "The last time, {lord} had sent them home. This time it would be otherwise.",
        "{Lord} had held the way against them the last time. Not today.",
        "They had left {lord} standing the last time. That would be settled now.",
    } },
    ["progress.wallFell.plain"] = { need = { "progress", "wallFell" }, lines = {
        "The last time, the way had been barred to them. This time it would be otherwise.",
        "What had stopped them the last time would not stop them now.",
        "They had been turned away here the last time. Not now.",
    } },
    ["progress.further"] = { need = { "progress", "further", "lord" }, lines = {
        "The last time, the road had ended with {lord}. This time it went on.",
        "{Lord} had been the end of it the last time; now it was only a step on the way.",
        "They had gone no further than {lord} the last time.",
    } },
    ["progress.further.plain"] = { need = { "progress", "further" }, lines = {
        "This time they would go deeper than before.",
        "The last time had ended sooner.",
        "They had not come this far the last time.",
    } },
    ["progress.newLord"] = { need = { "progress", "newLord", "lord" }, lines = {
        "The last time, they had not faced {lord}. This time they would.",
        "{Lord} had not been part of the last tale.",
        "There had been no meeting with {lord} the last time.",
    } },
    ["progress.newLord.plain"] = { need = { "progress", "newLord" }, lines = {
        "Some of what waited below had not met them the last time.",
        "There were halls ahead they had left alone the last time.",
        "Not every door had been opened the last time.",
    } },
    ["progress.wallStands"] = { need = { "progress", "wallStands", "lord" }, lines = {
        "{Lord} had turned them back the last time, and was waiting still.",
        "The last time, {lord} had held. They had come to try the same door again.",
        "They knew what waited: {lord} had not fallen the last time.",
    } },
    ["progress.wallStands.plain"] = { need = { "progress", "wallStands" }, lines = {
        "What had turned them back the last time was waiting still.",
        "They had come to try the same door again.",
        "The last time had ended against a wall, and the wall had not moved.",
    } },
    ["progress.less"] = { need = { "progress", "less" }, lines = {
        "The last time had taken them deeper.",
        "They would not go as far as they had the last time.",
        "It was to be a shorter road than the last one.",
    } },
    ["progress.same"] = { need = { "progress", "same" }, lines = {
        "They knew these halls now, every turning and every door.",
        "Nothing in it was strange to them any more.",
        "Their feet remembered the way from the last time.",
    } },

    -- ---- who was there ----------------------------------------------
    ["crew.came"] = { need = { "crew", "who" }, lines = {
        "{who} walked with them this time.",
        "This time {who} came along.",
        "With them now, as not the last time: {who}.",
    } },
    ["crew.gone"] = { need = { "crew", "gone" }, lines = {
        "{gone} had been there the last time, and was not there now.",
        "They went in without {gone} this time.",
        "One place stood empty that had been filled the last time: {gone} had not come.",
    } },
    ["crew.goneMany"] = { need = { "crew", "gone", "goneMany" }, lines = {
        "{gone} had been there the last time, and were not there now.",
        "They went in without {gone} this time.",
        "{gone} had not come this time.",
    } },
    ["crew.swap"] = { need = { "crew", "who", "gone" }, lines = {
        "{who} came this time; {gone} did not.",
        "This time {who} walked with them, and they went without {gone}.",
        "With them now: {who}. Not with them: {gone}.",
    } },
    ["crew.many"] = { need = { "crew", "many" }, lines = {
        "Several of the faces beside them had changed since the last time.",
        "Not all who had come the last time had come now.",
        "The friends around them were not quite the same ones as before.",
    } },
    ["crew.new"] = { need = { "crew", "new" }, lines = {
        "Few of the faces were the ones from the last time.",
        "The place was known; most of the company was new.",
        "It was the same door, and almost none of the same people before it.",
    } },

    -- ---- something worth the keeping ----------------------------------
    ["find"] = { need = { "find", "who" }, lines = {
        "And this time {who} would not leave empty-handed.",
        "This visit would send {who} home with something worth the keeping.",
        "Before the end, the place would give {who} something to remember it by.",
    } },
}

ns.NARRATOR_BANKS.dungeonreturn = { enUS = enUS }
