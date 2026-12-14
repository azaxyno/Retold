local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Map (0.8.3): whether the way is recorded at all, whether the
-- small map opens beside a book with its story, and how large the pieces
-- stand. Rows are built from ns.SETTINGS like every tab.
-- =========================================================
local O = UI.options

do
    local sec = O.Section("MAP", 10, "MAP", "The map of a run")
    sec:Rows({
        { key = "recordWay", label = "Record travel route on map",
          tip = "On (default): while a run records, Retold keeps the way you went (your place on the game's map every few seconds, kept as roads, the stops where you stayed and flights; inside a dungeon the game hides it, so only the floor you are on and each boss fight are kept), where your party members were outdoors (when the game shows them on your map) and, once a minute and at each boss fight, how the party was (health and mana in a few steps, never numbers). Each run's map shows it (Journal: right-click a run > See the way). On your PC only, never sent. Off: none of it is kept." },
        { key = "mapBeside", label = "Map beside the book",
          names = { STORY = "Opens with the story", MANUAL = "Only when I open it" },
          tip = "Only when I open it (default): the book opens cleanly alone, and a Map button in the top bar opens the map whenever you need it. Opens with the story: a story whose run is still kept automatically opens its small map beside the pages." },
        { key = "mapPieceSize", label = "Map piece size",
          names = { SMALL = "Small", NORMAL = "Normal", LARGE = "Large" },
          tip = "How large the pieces stand on the map (the party, the bosses, the seals and the marks), on the small map and on the large one. Normal is the default." },
    })
end
