local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Recording, Companions, Stories, Short tales and Effects (0.8.2:
-- split out of UI_Options.lua): what a run records and keeps, companions,
-- the books, the short tales, and what moves and sounds (1.0.1: the AI's
-- templates are on AI & Copy, UI_OptionsCopy.lua). Rows are built from
-- ns.SETTINGS like every Options page.
-- =========================================================
local O = UI.options
local NewPage, Note, SettingRows, CheckGrid = O.NewPage, O.Note, O.SettingRows, O.CheckGrid


-- ---------------------------------------------------------
-- Recording: when runs record, screenshots, and what the Full Log keeps
-- ---------------------------------------------------------
do
    local p = NewPage("RECORDING", "Recording")
    local rows, y = SettingRows(p, -24, {
        { key = "instanceRecord", label = "Dungeons",
          names = { AUTO = "Always record", OFF = "Never" },
          tip = "Always record (default): a dungeon run starts by itself when you enter and ends when you leave. Never: you start every run yourself." },
        { key = "raidRecord", label = "Raids (Alpha)",
          names = { AUTO = "Always record", OFF = "Never" },
          tip = "Always record (default): a raid night starts by itself at the door and ends when you leave, one book for the night. It names the people close to you (companions, friends, your party, whoever whispered to you or saved you) and keeps the rest of the raid as a headcount only: never named, never remembered. Never: you start a raid yourself. Raids are in Alpha: the pages may shift as the raids are learned." },
        { key = "partyGear", label = "Record party gear",
          tip = "On (default): while a run records, Retold inspects each party member once, out of combat and in range, like the game's own Inspect, and keeps the gear they wore with the run (on your PC only). Their character window then lists it and their model wears it, and a friend's find that makes their armor set whole by that gear is told in the book (never a second inspect). Off: nobody is inspected." },
        { key = "keepRoad", label = "Keep my road",
          tip = "On (default): each time one of your characters grows a level, Retold keeps a short note of it, also while nothing records: the level, when and where, who was in your group, what it came right after, and how you looked. For the companions you added it keeps the level the game shows for them in your group, your friends list or your guild list (only the level and the day). It is the Road in your Journal and the stars on the map. It also keeps since when a piece of each of your armor sets was missing, and when the set was made whole (a keepsake on the study's mantel). On your PC only. Off: nothing new is kept." },
        -- (0.8.3: "Record the way" is on the Map page, UI_OptionsMap.lua)
        -- (0.8.1: no "Detailed combat log" row while that switch is retired,
        -- Features/Fights/CombatLog.lua: Forever blocks the combat log)
        { key = "autoShots", label = "Auto-screenshots",
          names = { OFF = "Off", INSTANCE = "Dungeons", ALL = "Everywhere" },
          tip = "Screenshots on boss kills, level ups and new places while a run records. Dungeons (default): none in open-world runs. A moment you mark has its own switch below. Your own Print Screen shots always join the run.",
},
        { key = "markQuill", label = "Quill on screen while writing",
          tip = "On (default): while a run records, a small quill sits on your screen (drag it where you like). Click it to mark the moment: the last half minute (who said what in character, the fight, a fall, the place) becomes a scene in the book. Right-click it to hide it or to take a picture when you mark. The Mark key and /retold mark do the same. Off: no quill; the key and /retold mark still work." },
        { key = "markShot", label = "Picture when I mark a moment",
          tip = "Off (default): marking a moment takes no screenshot. On: each moment you mark (the quill, the Mark key or /retold mark) also takes a screenshot, anywhere, into your normal Screenshots folder. Also on the quill's right-click menu." },
        { key = "autoMarks", label = "Mark moments by themselves",
          tip = "On (default): while a run records, the big moments mark themselves, quietly, nothing pops up: a boss down, a fall, a wipe, a level, an epic find, and a burst of laughter after something said in character (the party's chat is read only to find it; whispers and OOC are never kept). A few per run; your own marks always come first in the book. Off: only your own marks." },
        { key = "bookStrangers", label = "Strangers in my books",
          tip = "On (default): when someone outside your party mattered on the way (they share your family name, you whispered back and forth for a while, or they made a real fuss of you), your book says so in one line, by their first name. A thank you for a buff or a single wave never counts. What a whisper said is never read or told. Off: books tell only your party." },
        { key = "logDetail", label = "Log detail",
          names = { SHORT = "Short", NORMAL = "Normal", RICH = "Rich" },
          tip = "How much the Full Log keeps: Short for free AI plans, Rich for long paid ones. Sets the shortest fight logged and how many spells, NPC lines, timeline lines and screenshots a run keeps." },
    })
    UI.Label(p, "|cffd8dee9Full Log keeps:|r", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 0, y - 6)
    local groupRefresh
    groupRefresh, y = CheckGrid(p, y - 22, ns.LOG_GROUPS, function() return RetoldDB.logGroups end, "RetoldOptLog_")
    Note(p, "|cff8f9ba8Open-world runs: outings with a party start quietly by themselves; for a solo tale, click the quill on the table, Start Recording in the Journal, or use the book button's right-click menu. A run cut short by a logout or disconnect is saved as interrupted, never lost, and a /reload keeps recording. The Full Log never keeps OOC chat.|r", 0, y - 40)
    O.refresh.RECORDING = function()
        rows()
        groupRefresh()
    end
end

-- ---------------------------------------------------------
-- Companions
-- ---------------------------------------------------------
do
    local p = NewPage("COMPANIONS", "Companions")
    local rows, y, cBtns = SettingRows(p, -24, {
        { key = "knownPlayerBlocks", label = "[Known Player] blocks",
          tip = "Adds your notes on the people in the scene (up to 3, notes cut to 300 letters) to the snapshot you copy." },
        { key = "autoUpdateKnown", label = "Update companions from chat",
          tip = "Keeps a companion's level, class and latest chat up to date when they talk near you." },
        { key = "companionMenu", label = "Add as companion (right-click)",
          tip = "Adds 'Add as Retold companion' to the game's player right-click menu (where the game allows it)." },
        { key = "shareMenu", label = "Send a book (right-click)",
          tip = "Adds 'Send a book' to the game's player right-click menu, with your books to pick from (where the game allows it)." },
        { key = "runCompanions", label = "Companions in the Full Log",
          tip = "Companions you chat with during a run are listed as Known companions in its Full Log, with their notes." },
    })
    Note(p, "|cff8f9ba8Per companion, the Include button in Companions picks Auto, Always or Never. Auto adds a companion when they are your target, in your group, on screen or in the copied chat.|r", 0, y - 10)
    O.refresh.COMPANIONS = function()
        rows()
        -- 0.7.0: [Known Player] blocks only serve the copy
        if ns.RpCopyOn() then cBtns[1]:Show() else cBtns[1]:Hide() end
    end
end

-- ---------------------------------------------------------
-- Stories: how books are made and shown (1.0.1, the author 5 Dec: the AI's
-- templates and ticks moved to AI & Copy)
-- ---------------------------------------------------------
do
    local p = NewPage("AI", "Stories")
    local rows, rowsEnd = SettingRows(p, -24, {
        { key = "autoBook", label = "Books by themselves",
          tip = "On (default): when a worthy adventure stops, the built-in writer binds it into a book on your shelf and shows a short note with Open it and Forget. A run still recording when you logged out becomes a book too if you were away more than an hour. Off: nothing is written without your yes." },
        { key = "storyCover", label = "Story scenes",
          tip = "Each story opens with its party: you in 3D in the gear from that run, companions near you as they are, everyone else as an ink drawing of their race, in front of a painting of the place. At each boss's chapter the party faces the boss, and after the kill you see it fall. Click anyone to see them up close with their items. Off: the book is only written pages (also if your client shows no models)." },
        { key = "standIns", label = "Likeness figures",
          tip = "On (default): someone in a story who is not near you is drawn as a likeness, their race in the outfit they wore (on a figure of your own sex; the game can't draw faces it never saw). Off: the ink drawing of their race." },
        { key = "shelfSort", label = "Books on a shelf", names = UI.shelf.SORT_NAMES,
          tip = "How the books are arranged on each Library shelf. Where (default): by dungeon or zone, each with its marker. Who was there: by the friends in each book. When: by day, newest first. My own order: the books stay where you drag them." },
        { key = "exportTip", label = "Tip line in the Library",
          tip = "One line under the Library's shelves: how unbound pages get their story, or how to read your stories with screenshots in StoryViewer.html." },
    })
    Note(p, "|cff9aa5b4A richer telling from your own AI: Options > AI & Copy. The short tales: Options > Short tales. Animations, music and the pages' paper: Options > Effects.|r", 0, (rowsEnd or -150) - 10)
    O.refresh.AI = function() rows() end
end

-- ---------------------------------------------------------
-- Short tales (1.0.1, the author 5 Dec: "the short tale options should be in
-- their own"): the next day's notice and the rows of the reckoning. The
-- reckoning holds eight rows at most and its own rows (the time, the
-- lords, the falls, driven back, grew stronger) come first, so only
-- ns.TALE_ROWS_PICK can be chosen: the rest grey out once that many are on.
-- ---------------------------------------------------------
do
    local p = NewPage("TALE", "Short tales")
    Note(p, "|cffd8dee9After a dungeon, its book also gets a short tale: two pages on the reading stand in the Study, the tale with its map, the reckoning, the spoils and the party.|r", 0, -20)
    local rows, y = SettingRows(p, -58, {
        { key = "taleNotice", label = "A dungeon's tale, the next day",
          tip = "On (default): the next time you play after a dungeon, a note says its short tale is on the stand, and clicking it opens the two pages. Off: the tale waits on the stand without a note. The same switch is on Notifications." },
        { key = "taleText", label = "Tale text size", names = { SMALL = "Small", NORMAL = "Normal", LARGE = "Large", LARGER = "Larger" },
          tip = "How large the words of the tale are on its left page. The right page (the map, the reckoning, the spoils) keeps its size.",
          after = function() if UI.RelayTale then UI.RelayTale() end end },
        { key = "taleFont", label = "Tale type", names = { BOOK = "The book's", GAME = "The game's" },
          tip = "The book's (default): the tale is set in the book's own type. The game's: in the game's plain type, as in the Journal, if it reads easier for you. Only the tale's left page.",
          after = function() if UI.RelayTale then UI.RelayTale() end end },
        { key = "taleHighlight", label = "Scene highlight", names = { WASH = "Soft wash", BAR = "Thin edge", NONE = "None" },
          tip = "How the scene being read is marked on the left page. Soft wash (default): a light warm tint behind it. Thin edge: a thin red line at its left, no tint. None: nothing is marked. The page's size never changes.",
          after = function() if UI.RelayTale then UI.RelayTale() end end },
    })
    local head = Note(p, "", 0, (y or -90) - 12)
    local taleRefresh, gridEnd, checks = CheckGrid(p, (y or -90) - 50, ns.TaleRowsOf(false), function() return RetoldDB.taleRows end, "RetoldOptTale_", 200)
    local said = Note(p, "", 0, (gridEnd or -250) - 10)
    -- (1.1.0) the endgame highlights: on shows them first when they hold, off never shows them
    Note(p, "|cffd8dee9Endgame highlights|r |cff8f9ba8(shown first on page two when they hold; untick one to never show it)|r", 0, (gridEnd or -250) - 34)
    local endRefresh = CheckGrid(p, (gridEnd or -250) - 54, ns.TaleRowsOf(true), function() return RetoldDB.taleRows end, "RetoldOptTaleEnd_", 200)
    -- (the rest grey out once enough are chosen; a chosen one can always go)
    local function Cap()
        local n = 0
        for _, d in ipairs(ns.TaleRowsOf(false)) do if ns.TaleRowOn(d.key) then n = n + 1 end end
        local full = n >= ns.TALE_ROWS_PICK
        for _, d in ipairs(ns.TaleRowsOf(false)) do
            local cb = checks[d.key]
            local on = ns.TaleRowOn(d.key)
            if full and not on then cb:Disable() else cb:Enable() end
            if cb.label then cb.label:SetAlpha((full and not on) and 0.45 or 1) end
        end
        head:SetText("|cffd8dee9The reckoning|r |cff8f9ba8(after the time, the lords, the falls and who grew stronger, choose up to " ..
            (ns.TALE_COUNT_WORDS[ns.TALE_ROWS_PICK] or ns.TALE_ROWS_PICK) .. ")|r")
        said:SetText(full and ("|cff8f9ba8" .. "That is " .. (ns.TALE_COUNT_WORDS[n] or n) .. ": untick one to choose another.|r") or "")
    end
    for _, cb in pairs(checks) do cb:HookScript("OnClick", Cap) end
    O.refresh.TALE = function()
        rows()
        taleRefresh()
        endRefresh()
        Cap()
    end
end

-- ---------------------------------------------------------
-- Effects (0.8.0, part 7): what moves, what sounds and how bright it is
-- ---------------------------------------------------------
do
    local p = NewPage("EFFECTS", "Effects")
    Note(p, "|cffd8dee9How the room and the book move, sound and look. None of it changes what is recorded.|r", 0, -20)
    local rows, y = SettingRows(p, -44, {
        { key = "bookMotion", label = "Animations",
          tip = "The book opens from its front cover, its pages bend over the spine as they turn (or as you pull one over by its edge) and it closes to its cover, things you have not used yet catch the light now and then, leaves slide up from the desk, menus drop open, lists and notes fill in line by line, and a new story's spine shimmers. Off: everything happens at once and stands still, the room too." },
        { key = "bookTurn", label = "Turning page", names = { BEND = "Bent live", FRAMES = "Drawn frames" },
          tip = "How a turning page is drawn. Bent live: the page bends as it goes over and follows your hand smoothly. Drawn frames: the same turn from drawn pictures; choose it if the turning page looks wrong on your game client. Needs Animations." },
        { key = "roomMotion", label = "Room motion and sounds",
          tip = "The fire burns and the candles flicker, sunlight, sunset or moonlight falls in from the window, sparks rise and dust drifts in the light. The fire crackles softly and the rain patters outside (the game's own sounds, at your ambience volume). It all rests while a book or a leaf covers the room and in combat. Off: the room is a still, silent painting (the book still moves while Animations is on)." },
        { key = "roomTime", label = "Time of day at the window",
          names = { AUTO = "Automatic", DAY = "Day", DUSK = "Dusk", NIGHT = "Night" },
          tip = "Automatic (default): the study follows your own clock and the season, sunlight by day, a warm sunset at dusk, moonlight at night. Day, Dusk or Night: the study always shows that light." },
        { key = "roomWeather", label = "Weather at the window",
          names = { AUTO = "Automatic", CLEAR = "Clear", RAIN = "Rain", FOG = "Fog", SNOW = "Snow" },
          tip = "Automatic (default): a clear sky, a light rain, the wet town after it, fog or snow outside the study's window, each in its turn: the sky changes once an hour (it needs Room motion). Clear, Rain, Fog or Snow: always that weather. The game does not tell addons the real weather where you stand, so it is the study's own." },
        { key = "roomDim", label = "A dimmer room",
          tip = "Darkens the painting behind your books and tools, for late hours and tired eyes." },
        { key = "bookPages", label = "Pages", names = { PARCHMENT = "Cream paper", LIGHT = "Bright paper" },
          tip = "Cream paper: warm pages, with the story's colors inked darker so they read on paper. Bright paper: the same, on brighter pages." },
        { key = "bookText", label = "Book text size", names = { NORMAL = "Normal", LARGE = "Large", LARGER = "Larger" },
          tip = "How large the words in a book are. Large and Larger make the type bigger for easier reading; the pages flow again, so a book has more of them." },
        { key = "bookMusic", label = "Music in the book",
          tip = "Off (default): the book is silent and the game's music goes on as usual. On: while a story's book is open, the game's own music for its place plays: the dungeon's music, or the music of the land it happened in (at your music volume; not when Story scenes is off)." },
    })
    -- (1.0: reading by the fire has its own page, UI_FireLook.lua)
    Note(p, "|cff8f9ba8Reading by the fire when you're away, and how it looks: Options > Reading by the fire.|r", 0, (y or -300) - 8)
    -- (1.0.1: the short tale's reckoning rows are on Options > Short tales)
    O.refresh.EFFECTS = function(...)
        if type(rows) == "function" then rows(...) end
    end
end
