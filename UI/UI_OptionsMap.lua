local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Map (0.8.3): the few things about a run's map that players
-- want differently, none of them on the map itself: whether the small
-- map opens beside a book with its story, how large the pieces stand,
-- and whether the way is recorded at all ("Record the way", which was on
-- the Recording page). Rows are built from ns.SETTINGS like every
-- Options page. (The pieces' faction joins them when both sets are drawn.)
-- =========================================================
local O = UI.options
local NewPage, Note, SettingRows = O.NewPage, O.Note, O.SettingRows

do
    local p = NewPage("MAP", "Map")
    Note(p, "|cffd8dee9The map of a run: when it opens beside a book, how large its pieces stand, and whether the way is kept at all.|r", 0, -20)
    local rows = SettingRows(p, -44, {
        { key = "mapBeside", label = "Map beside the book",
          names = { STORY = "Opens with the story", MANUAL = "Only when I open it" },
          tip = "Only when I open it (default): the book opens cleanly alone, and a Map button in the top bar opens the map whenever you need it. Opens with the story: a story whose run is still kept automatically opens its small map beside the pages." },
        { key = "mapPieceSize", label = "Piece size",
          names = { SMALL = "Small", NORMAL = "Normal", LARGE = "Large" },
          tip = "How large the pieces stand on the map (the party, the bosses, the seals and the marks), on the small map and on the large one. Normal is the default." },
        { key = "recordWay", label = "Record the way",
          tip = "On (default): while a run records, Retold keeps the way you went (your place on the game's map every few seconds, kept as roads, the stops where you stayed and flights; inside a dungeon the game hides it, so only the floor you are on and each boss fight are kept), where your party members were outdoors (when the game shows them on your map) and, once a minute and at each boss fight, how the party was (health and mana in a few steps, never numbers). Each run's map shows it (Journal: right-click a run > See the way). On your PC only, never sent. Off: none of it is kept." },
    })
    O.refresh.MAP = rows
end
