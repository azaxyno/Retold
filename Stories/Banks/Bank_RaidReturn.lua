-- Retold - Banks/Bank_RaidReturn.lua (1.1.0, raid writer, phase 3B)
-- The words that open a raid book which follows an earlier night in the
-- same place ("The Return"; NarratorRaidReturn.lua picks and fills them
-- through ns.BankSay). Data only, one table per language.
--
-- An opening is two or three short sentences, each from one group:
--   back.*      they came back, and how long it had been
--   progress.*  what the last night left and this one changed
--   crew.*      who was there this time and who was not
-- A group is said only when every fact it needs is held. The slots:
-- {place} {Place} where, {crowd} the band, the warband or the host,
-- {lord} {Lord} a lord by name ({Lord} opens a sentence), {who} the
-- friends who came (first names), {gone} the friends who did not.
-- Rules for a line:
--  * only what the two nights' saved facts hold: never a guess at why;
--  * it compares, it never retells the earlier book;
--  * it says "the last time" (the night before this one), never "the
--    first time" or "at last" (older nights are not asked);
--  * no numbers, no game words, plain letters, three wordings or more.
-- In character later: only these wordings change.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- ---- they came back -------------------------------------------
    ["back.sameWeek"] = { need = { "back", "sameWeek" }, lines = {
        "The week was not yet out when {crowd} stood before {place} again.",
        "They had left {place} only days before, and here {crowd} was at its doors once more.",
        "{Place} had barely grown quiet behind them when {crowd} came back to it.",
    } },
    ["back.week"] = { need = { "back", "week" }, lines = {
        "A week on, {crowd} came back to {place}.",
        "A week had turned since the last time, and {crowd} gathered before {place} again.",
        "{Place} had waited a week for them, and {crowd} did not keep it waiting longer.",
    } },
    ["back.weeks"] = { need = { "back", "weeks" }, lines = {
        "It had been some weeks since {place}, and now {crowd} came back to it.",
        "Weeks had passed since they last walked into {place}; {crowd} walked in again.",
        "{Place} had been left alone for weeks before {crowd} returned.",
    } },
    ["back.long"] = { need = { "back", "long" }, lines = {
        "It had been a long while since {place}, long enough for the way in to feel strange again.",
        "{Place} had stood a long time without them before {crowd} came back.",
        "Many weeks lay between this night and the last time {crowd} had walked into {place}.",
    } },
    ["back.plain"] = { need = { "back" }, lines = {
        "{Crowd} came back to {place}.",
        "Once more {crowd} gathered before {place}.",
        "{Place} again, and {crowd} at its doors.",
    } },
    -- (the third visit or later: the same, with the wear of it)
    ["back.often"] = { need = { "back", "often" }, lines = {
        "By now {crowd} knew the way to {place} without asking.",
        "{Place} again; the road to it had grown familiar under their feet.",
        "It was no longer a new thing, to stand before {place}, and {crowd} stood there once more.",
    } },

    -- ---- what changed ----------------------------------------------
    -- a lord that stood when they left the last time fell tonight
    ["progress.wallFell"] = { need = { "progress", "wallFell", "lord" }, lines = {
        "The last time, {lord} had sent them home. This time it would be otherwise.",
        "{Lord} had held the way against them the last time. Not tonight.",
        "They had left {lord} standing the last time. Tonight that would be settled.",
    } },
    ["progress.wallFell.plain"] = { need = { "progress", "wallFell" }, lines = {
        "The last time, the way had been barred to them and they had gone home. This time it would be otherwise.",
        "What had stopped them the last time would not stop them tonight.",
        "They had been turned away here the last time. Not tonight.",
    } },
    -- further than the last time; {lord} is where the last night ended
    ["progress.further"] = { need = { "progress", "further", "lord" }, lines = {
        "The last time, the road had ended with {lord}. Tonight it went on.",
        "{Lord} had been the end of it the last time; tonight was only a step on the way.",
        "They had gone no further than {lord} the last time. This night would take them past.",
    } },
    ["progress.further.plain"] = { need = { "progress", "further" }, lines = {
        "This time they would go deeper than they had before.",
        "The last time had ended sooner. Tonight the road went on.",
        "They had not come this far the last time.",
    } },
    -- a lord fell tonight that did not fall the last time
    ["progress.newLord"] = { need = { "progress", "newLord", "lord" }, lines = {
        "The last time, they had not faced {lord}. Tonight they did, and {lord} fell.",
        "{Lord} had not been part of the last night's tale. Tonight it would be.",
        "There had been no meeting with {lord} the last time. This night made up for it.",
    } },
    -- the same lord stood the last time and stands still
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
    -- fewer lords fell than the last time
    ["progress.less"] = { need = { "progress", "less" }, lines = {
        "The last time had taken them deeper; tonight asked less of them.",
        "They would not go as far as they had the last time.",
        "It was to be a shorter road than the last one.",
    } },
    -- the same lords as the last time
    ["progress.same"] = { need = { "progress", "same" }, lines = {
        "They knew these halls now, every turning and every door.",
        "Nothing in it was strange to them any more: the same halls, the same lords waiting.",
        "The way was the one they had walked the last time, and their feet remembered it.",
    } },

    -- ---- who was there ----------------------------------------------
    ["crew.came"] = { need = { "crew", "who" }, lines = {
        "{who} walked with them this time.",
        "This time {who} stood among them.",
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
    -- many of the named friends changed, too many to list
    ["crew.many"] = { need = { "crew", "many" }, lines = {
        "Several of the faces beside them had changed since the last time.",
        "Not all who had stood with them the last time stood with them now.",
        "The friends around them were not quite the same ones as before.",
    } },
    -- mostly other people: a new crew in a known place
    ["crew.new"] = { need = { "crew", "new" }, lines = {
        "Few of the faces were the ones from the last time.",
        "The place was known to them; most of the company was not.",
        "It was the same door, and almost none of the same people before it.",
    } },
}

ns.NARRATOR_BANKS.raidreturn = { enUS = enUS }
