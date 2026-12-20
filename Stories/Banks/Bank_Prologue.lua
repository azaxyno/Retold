-- Retold - Banks/Bank_Prologue.lua (1.4 window, package 1C)
-- The words of the study's two small doors, read only through ns.BankSay:
--  * prologue: the first page of My Journey for a character who comes to
--    Retold already some way up the road (Features/Solo/SoloPrologue.lua).
--    It says only what the game reports at that moment: who, what, where,
--    and the counts the client really gave. No story of how the steps were
--    won, no feeling nobody logged; the narrator's dry word is allowed.
--  * tonight: the lines of Tonight's Chronicle that are not a moment card
--    of their own (Stories/Tonight.lua): a run kept today, and the quiet
--    line of an evening with nothing written yet; since Pass 1c also the
--    short muted line under a kept run's slip ("slip.run...").
--  * thoughts (1.4 fix round 1): the one quiet line on the folio's Latest
--    Thoughts page while no memory has come back yet (or memories are off).
--
-- The slots:
--   {who}      the character's first name
--   {a}        "a" or "an", for the word that follows it
--   {race}     the race as the game names it; {class} the class, lower case
--   {nth}      the step of the long road, as an ordinal in words ("twenty-seventh")
--   {place}    the zone or the place of a run, inside a sentence; {Place} at a start
--   {quests} {kills}   counts in words ("forty-two")
--   {deaths}   how often, in words ("twelve times"); {walks} the same count bare ("twelve")
--   {lords}    how many great foes fell, in words; {Lords} at a start
--   {foe} {foes}   "great foe(s)" (a dungeon) or "lord(s)" (a raid)
-- Every group declares its need and has two wordings or more. No figure, no
-- game word, no weather, plain ASCII, no long dash. In a later in-character
-- telling only these lines change.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local function G(need, lines) return { need = need, lines = lines } end

ns.NARRATOR_BANKS.prologue = { enUS = {
    ["open.full"] = G({ "who", "race", "class", "step" }, {
        "{who}, {a} {race} {class}, already stands on the {nth} step of the long road when this chronicle begins.",
        "This chronicle finds {who}, {a} {race} {class}, on the {nth} step of the long road, the earlier steps walked unwritten.",
        "{who} is {a} {race} {class} on the {nth} step of the long road. What came before went unrecorded, and the road does not ask.",
    }),
    ["open.plain"] = G({ "who", "step" }, {
        "{who} already stands on the {nth} step of the long road when this chronicle begins.",
        "This chronicle finds {who} on the {nth} step of the long road, the earlier steps walked unwritten.",
    }),
    ["place"] = G({ "place" }, {
        "The first page is cut in {place}, where {who} stands now.",
        "It begins in {place}, which is simply where {who} happens to be.",
        "The ink starts in {place}, and goes wherever the road goes after.",
    }),
    ["record.qkd"] = G({ "quests", "kills", "deaths" }, {
        "Behind {who} lie {quests} errands done, {kills} foes put down and {walks} walks back from the graveyard.",
        "The road keeps its own count: {quests} errands, {kills} foes, and {walks} walks back from the graveyard.",
    }),
    ["record.qk"] = G({ "quests", "kills" }, {
        "Behind {who} lie {quests} errands done and {kills} foes put down.",
        "The road keeps its own count: {quests} errands and {kills} foes.",
    }),
    ["record.qd"] = G({ "quests", "deaths" }, {
        "Behind {who} lie {quests} errands done, and {walks} walks back from the graveyard.",
        "The road keeps its own count: {quests} errands, and {walks} walks back from the graveyard.",
    }),
    ["record.kd"] = G({ "kills", "deaths" }, {
        "Behind {who} lie {kills} foes put down, and {walks} walks back from the graveyard.",
        "The road keeps its own count: {kills} foes, and {walks} walks back from the graveyard.",
    }),
    ["record.q"] = G({ "quests" }, {
        "Behind {who} lie {quests} errands done already.",
        "The road keeps its own count: {quests} errands done before the first page.",
    }),
    ["record.k"] = G({ "kills" }, {
        "Behind {who} lie {kills} foes put down already.",
        "The road keeps its own count: {kills} foes before the first page.",
    }),
    ["record.d"] = G({ "deaths" }, {
        "{who} has walked back from the graveyard {deaths} already, and the chronicle does not ask why.",
        "The graveyard has seen {who} come back {deaths} already. The chronicle lets that rest.",
    }),
    ["close"] = G({ "close" }, {
        "Whatever came before, the chronicle begins here.",
        "Everything from here on is written down.",
        "From this page on, the road is kept.",
    }),
} }

ns.NARRATOR_BANKS.tonight = { enUS = {
    ["quiet"] = G({ "quiet" }, {
        "Nothing has been written tonight yet.",
        "The page for tonight is still blank.",
        "No new line tonight, so far.",
    }),
    ["run.dungeon"] = G({ "place" }, {
        "Tonight the party went down into {place}, and the book of it is kept.",
        "{Place} was walked tonight with company, and it is in the books now.",
    }),
    ["run.dungeon.one"] = G({ "place", "one" }, {
        "Tonight the party went down into {place}, and one great foe fell there.",
        "{Place} was walked tonight with company, and a great foe did not walk out of it.",
    }),
    ["run.dungeon.many"] = G({ "place", "lords" }, {
        "Tonight the party went down into {place}, and {lords} great foes fell there.",
        "{Place} was walked tonight with company, and {lords} great foes stayed down in it.",
    }),
    ["run.raid"] = G({ "place" }, {
        "Tonight a great company went into {place}, and the night is kept.",
        "{Place} saw a great company tonight, and the book of the night is kept.",
    }),
    ["run.raid.one"] = G({ "place", "one" }, {
        "Tonight a great company went into {place}, and one lord fell.",
        "{Place} saw a great company tonight, and a lord fell before it.",
    }),
    ["run.raid.many"] = G({ "place", "lords" }, {
        "Tonight a great company went into {place}, and {lords} lords fell.",
        "{Place} saw a great company tonight, and {lords} lords fell before it.",
    }),
    ["run.road"] = G({ "place" }, {
        "Tonight the road through {place} was walked in company, and it is kept.",
        "{Place} was crossed tonight with friends, and the book of it is kept.",
    }),
    -- (1.4 Pass 1c) the small muted line under a kept run's slip on the
    -- desk journal: short, so the slip stays two lines; {foe} / {foes} are
    -- "great foe(s)" for a dungeon and "lord(s)" for a raid
    ["slip.run"] = G({ "kept" }, {
        "Kept as a book tonight.",
        "Bound into a book tonight.",
    }),
    ["slip.run.last"] = G({ "kept", "last" }, {
        "Kept as a book, the last time out.",
        "Bound into a book, the last time out.",
    }),
    ["slip.run.one"] = G({ "kept", "one" }, {
        "A {foe} fell, and the book is kept.",
        "One {foe} stayed down; the book is kept.",
    }),
    ["slip.run.many"] = G({ "kept", "lords" }, {
        "{Lords} {foes} fell, and the book is kept.",
        "{Lords} {foes} stayed down; the book is kept.",
    }),
} }

ns.NARRATOR_BANKS.thoughts = { enUS = {
    ["quiet"] = G({ "quiet" }, {
        "No memory has come back yet.",
        "Nothing old has stirred yet.",
    }),
} }
