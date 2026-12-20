-- Retold - Banks/Bank_Season.lua (1.1.0, endgame ruling B3)
-- The words of "A Season of the Same Road": the one living book that
-- quiet repeats of one dungeon with the same crew fold into
-- (Features/Repeats/Seasons.lua keeps the facts, NarratorSeason.lua
-- picks and fills these through ns.BankSay). Data only, one table per
-- language.
-- The slots: {place} {Place} the dungeon ({Place} opens a sentence),
-- {crew} the friends by first name with the recorder ("Maren, Kessa
-- and Bran"), or "the old crew" when there are many, {Crew} the same at
-- the head of a sentence, {who} a friend's first name, {item} a find,
-- {n} {N} how many visits so far, in words, {times} how often a wipe
-- came ("once", "twice"), {Day} {Month} the date in words, {gone} the
-- friends who stayed away, {words} a line one of them said, as typed.
-- Rules for a line: only what the entry holds; no figure, no game word;
-- the narrator never swears; each group has three wordings or more.
-- In character later: only these wordings change.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- ---- the book ---------------------------------------------------
    ["title"] = { need = { "title" }, lines = {
        "The Same Road",
        "Down {Place} Again",
        "A Season in {Place}",
        "Again and Again",
    } },
    ["cover"] = { need = { "cover" }, lines = {
        "{Crew}, down the same road again and again.",
        "{Place}, and the friends who kept going back to it.",
        "The days {crew} spent going back to {place}.",
    } },
    ["cover.solo"] = { need = { "cover", "solo" }, lines = {
        "{Crew}, down the same road again and again.",
        "{Place}, and the one who kept going back to it.",
        "The days {crew} spent going back to {place}.",
    } },
    ["back"] = { need = { "back" }, lines = {
        "Not the tale of one visit to {place} but of many: the same crew, the same road, a few lines kept from each day.",
        "Some places are walked once and remembered. {Place} was walked again and again, and each time left a line or two here.",
        "A season of going back to {place}, one day after another, kept short.",
    } },
    ["back.count"] = { need = { "back", "count" }, lines = {
        "{N} visits so far, and the book is not closed yet.",
        "{N} times down the same road, and counting.",
        "So far the road has been walked {n} times.",
    } },
    ["open"] = { need = { "open" }, lines = {
        "Some roads are walked once. This one {crew} walked again and again.",
        "This is not the story of one visit to {place} but of many.",
        "{Place} became a habit for {crew}, and these are the days of it.",
    } },

    -- ---- one entry ----------------------------------------------------
    ["entry.go"] = { need = { "go" }, lines = {
        "Once more the road led down into {place}, and {crew} took it together.",
        "{Crew} went down into {place} again.",
        "Again {place}, and again {crew} at its doors.",
    } },
    ["entry.go.solo"] = { need = { "go", "solo" }, lines = {
        "Once more the road led down into {place}, and {crew} took it alone.",
        "{Crew} went down into {place} again, alone.",
        "Again {place}, and again {crew} at its doors, with nobody else.",
    } },
    ["entry.joined"] = { need = { "joined" }, lines = {
        "This time {who} came along as well.",
        "{who} walked with them that day.",
        "The old crew had {who} with it this time.",
    } },
    ["entry.wipe"] = { need = { "wipe" }, lines = {
        "The place put all of them down {times} before they were through with it.",
        "It was not easy that day: {times} the whole party fell together.",
        "They lay on the stones together {times} before the day was done.",
    } },
    ["entry.missing"] = { need = { "missing" }, lines = {
        "{gone} was not with them that day.",
        "They went without {gone} this time.",
        "{gone} stayed away that day, and the rest went on.",
    } },
    ["entry.fell"] = { need = { "fell" }, lines = {
        "{who} fell on the way and was got up again.",
        "Somewhere in the dark {who} went down, and did not stay down.",
        "{who} took a fall that day, and walked out all the same.",
    } },
    ["entry.quickest"] = { need = { "quickest" }, lines = {
        "It was the quickest of their visits yet.",
        "They had never been through it so fast.",
        "No visit before it had gone so quickly.",
    } },
    ["entry.longest"] = { need = { "longest" }, lines = {
        "It was the longest of their visits yet.",
        "They took their time that day, more than ever before.",
        "No visit before it had taken so long.",
    } },
    ["entry.quote"] = { need = { "quote" }, lines = {
        "{who} said, \"{words}\"",
        "{who} had something to say about it: \"{words}\"",
        "It was {who} who said, \"{words}\"",
    } },
    ["entry.fall"] = { need = { "fall" }, lines = {
        "Not everyone walked out of it on their feet, but everyone walked out.",
        "Someone fell on the way and was got up again.",
        "There was a fall that day, and a hand to get up by.",
    } },
    ["entry.clean"] = { need = { "clean" }, lines = {
        "Its lords fell as they had fallen before, and nobody lost their footing.",
        "It went as it had gone before: quick, sure and quiet.",
        "Nothing in {place} held them long that day.",
        "They went in, settled the fights they came for, and walked out with nobody left on the floor.",
        "A clean pass through {place}, with every fight won on the first asking.",
        "No one fell in {place} that night, and the road back out stayed quiet.",
        "No fight in {place} slowed {crew} down, and not one of them fell.",
        "It was a quiet night's work as {crew} cleared {place} from door to door.",
        "By daylight, familiar ground made for steady work as {crew} cleared {place} cleanly.",
    }, claims = { [4] = "crowd", [6] = "night", [7] = "crowd", [8] = "night", [9] = "day" } },
    ["entry.short"] = { need = { "short" }, lines = {
        "They did not go all the way down that time.",
        "A short visit; the deepest halls were left alone.",
        "That day they turned back before the end of the road.",
    } },
    ["entry.find"] = { need = { "find" }, lines = {
        "{who} carried {item} out with them.",
        "{item} went home with {who}.",
        "The place gave up {item}, and {who} took it.",
    } },
    ["entry.count"] = { need = { "count" }, lines = {
        "That made {n} times down the same road.",
        "{N} times now they had walked it.",
        "The road had been walked {n} times now.",
    } },
    ["entry.many"] = { need = { "many" }, lines = {
        "By now they had lost count of the times.",
        "Nobody was counting the times any more.",
        "The road was worn smooth under their feet by now.",
    } },

    -- ---- chapter names --------------------------------------------------
    ["chapter.day"] = { need = { "day" }, lines = {
        "The {Day} of {Month}",
        "On the {Day} of {Month}",
        "{Month}, the {Day}",
    } },
    ["chapter.again"] = { need = { "again" }, lines = {
        "Later the Same Day",
        "Once More That Day",
        "The Same Day, Again",
    } },
}

-- the date in words, for the chapter names (data, not sentences; kept
-- beside the bank, which holds only groups)
local dates = { enUS = {} }
dates.enUS.dayWords = { "First", "Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh", "Eighth", "Ninth", "Tenth",
    "Eleventh", "Twelfth", "Thirteenth", "Fourteenth", "Fifteenth", "Sixteenth", "Seventeenth", "Eighteenth",
    "Nineteenth", "Twentieth", "Twenty-first", "Twenty-second", "Twenty-third", "Twenty-fourth", "Twenty-fifth",
    "Twenty-sixth", "Twenty-seventh", "Twenty-eighth", "Twenty-ninth", "Thirtieth", "Thirty-first" }
dates.enUS.monthWords = { "January", "February", "March", "April", "May", "June", "July", "August", "September",
    "October", "November", "December" }

ns.NARRATOR_BANKS.season = { enUS = enUS }
ns.SEASON_DATE_WORDS = dates
