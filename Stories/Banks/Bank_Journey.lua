-- Retold - Banks/Bank_Journey.lua (1.4 window, wave 2, package 2F)
-- The words of My Journey's host (UI/UI_Journey.lua), read only through
-- ns.BankSay:
--  * the overview's one quiet sentence about a book of the road, in place
--    of the old row of counts: how far up the road it went, the old scores
--    settled, the strangers met and the deep places told in books of their
--    own. Each count is said only when it is there, in words, joined by the
--    page ("a, b and c"); with none, a quiet line of its own.
--  * the quiet lines of the host's own pages: no book and no prologue yet,
--    the All zones page, and the right page beside the prologue.
--
-- The slots:
--   {who}    the character's first name
--   {place}  the book's own name inside a sentence; {Place} at a start
--   {n}      a count in words ("three")
--   {list}   the clauses below, already joined
-- Every group declares its need and has two wordings or more. No figure, no
-- game word, no weather, plain ASCII, no long dash. In a later in-character
-- telling only these lines change.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local function G(need, lines) return { need = need, lines = lines } end

ns.NARRATOR_BANKS.journey = { enUS = {
    -- the clauses, joined by the page
    ["steps.one"] = G({ "steps", "one" }, {
        "one more step up the long road",
        "a single step further up the road",
    }),
    ["steps.many"] = G({ "steps", "many" }, {
        "{n} steps up the long road",
        "{n} steps further along the road",
    }),
    ["scores.one"] = G({ "scores", "one" }, {
        "one old score settled",
        "an old score put to rest",
    }),
    ["scores.many"] = G({ "scores", "many" }, {
        "{n} old scores settled",
        "{n} old scores put to rest",
    }),
    ["strangers.one"] = G({ "strangers", "one" }, {
        "one stranger met on the way",
        "a stranger crossed on the road",
    }),
    ["strangers.many"] = G({ "strangers", "many" }, {
        "{n} strangers met on the way",
        "{n} strangers crossed on the road",
    }),
    ["deeps.one"] = G({ "deeps", "one" }, {
        "one deep place told in a book of its own",
        "a descent that has its own book",
    }),
    ["deeps.many"] = G({ "deeps", "many" }, {
        "{n} deep places told in books of their own",
        "{n} descents that have books of their own",
    }),
    -- the sentence around them
    ["frame.some"] = G({ "place", "list" }, {
        "{Place} gave {who} {list}.",
        "In {place}, {who} came away with {list}.",
        "So far {place} holds {list}.",
    }),
    ["frame.none"] = G({ "place", "none" }, {
        "{Place} is still a quiet page; the road has only begun to write here.",
        "Nothing in {place} has asked to be counted yet. The page waits for the road.",
    }),
    -- the host's own quiet pages
    ["quiet"] = G({ "quiet" }, {
        "Nothing is written here yet. The first moment of the road will open this book.",
        "This book is still blank. It fills as the road goes on.",
    }),
    ["all"] = G({ "all" }, {
        "Every place the road has written, the newest first. Choose a moment to read it where it happened.",
        "All the road's places in one list, the newest on top. A moment opens in its own book.",
    }),
    ["beside.prologue"] = G({ "prologue" }, {
        "The first moment of the road will be written beside this page.",
        "This page waits for the road's first moment.",
    }),
} }
