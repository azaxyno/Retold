local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Chronicles & Recalls (1.1.1: Stories, Short tales, the
-- memories and Reading by the fire in one tab): how books are written and
-- shown, the short tale after a dungeon, and the memories that float up
-- from old books. Reading by the fire adds its own section from
-- UI_FireLook.lua (order 40).
-- =========================================================
local O = UI.options
local K = O.kit

-- ---------------------------------------------------------
-- Book style
-- ---------------------------------------------------------
do
    local sec = O.Section("BOOKS", 10, "AI", "Book style")
    sec:Rows({
        { key = "autoBook", label = "Write books automatically",
          tip = "On (default): when a worthy adventure stops, the built-in writer binds it into a book on your shelf and shows a short note with Open it and Forget. A run still recording when you logged out becomes a book too if you were away more than an hour. Off: nothing is written without your yes." },
        { key = "storyCover", label = "Show 3D story scenes",
          tip = "Each story opens with its party: you in 3D in the gear from that run, companions near you as they are, everyone else as an ink drawing of their race, in front of a painting of the place. At each boss's chapter the party faces the boss, and after the kill you see it fall. Click anyone to see them up close with their items. Off: the book is only written pages (also if your client shows no models)." },
        { key = "standIns", label = "Likeness figures",
          active = function() return ns.Get("storyCover") end,
          tip = "On (default): someone in a story who is not near you is drawn as a likeness, their race in the outfit they wore (on a figure of your own sex; the game can't draw faces it never saw). Off: the ink drawing of their race. Needs Show 3D story scenes." },
        { key = "shelfSort", label = "Sort books on a shelf", names = UI.shelf.SORT_NAMES,
          tip = "How the books are arranged on each Library shelf. Where (default): by dungeon or zone, each with its marker. Who was there: by the friends in each book. When: by day, newest first. My own order: the books stay where you drag them." },
        { key = "exportTip", label = "Tip line in the Library",
          tip = "One line under the Library's shelves: how unbound pages get their story, or how to read your stories with screenshots in StoryViewer.html." },
    })
end

-- ---------------------------------------------------------
-- Post-dungeon short tales (1.0.1): the tale's look and the rows of the
-- reckoning. The reckoning holds eight rows at most and its own rows come
-- first, so only ns.TALE_ROWS_PICK can be chosen: the rest grey out once
-- that many are on.
-- ---------------------------------------------------------
do
    local sec = O.Section("BOOKS", 20, "TALE", "Post-dungeon short tales")
    sec:Text("After a dungeon, its book also gets a short tale: two pages on the reading stand in the study, with its map, the reckoning, the spoils and the party.")
    local function Relay() if UI.RelayTale then UI.RelayTale() end end
    sec:Rows({
        { key = "taleText", label = "Tale text size", names = { SMALL = "Small", NORMAL = "Normal", LARGE = "Large", LARGER = "Larger" },
          tip = "How large the words of the tale are on its left page. The right page (the map, the reckoning, the spoils) keeps its size.", after = Relay },
        { key = "taleFont", label = "Tale type", names = { BOOK = "The book's", GAME = "The game's" },
          tip = "The book's (default): the tale is set in the book's own type. The game's: in the game's plain type, as in the Journal, if it reads easier for you. Only the tale's left page.", after = Relay },
        { key = "taleHighlight", label = "Scene highlight", names = { WASH = "Soft wash", BAR = "Thin edge", NONE = "None" },
          tip = "How the scene being read is marked on the left page. Soft wash (default): a light warm tint behind it. Thin edge: a thin red line at its left, no tint. None: nothing is marked. The page's size never changes.", after = Relay },
    })
    local function Words(n) return ns.TALE_COUNT_WORDS[n] or tostring(n) end
    sec:Text(function()
        return "|cffd8dee9Page two highlights|r " .. K.MUTED .. "(tick up to " ..
            Words(ns.TALE_ROWS_PICK) .. " to show them first; one that is ticked from the start and unticked here is never shown)|r"
    end, { gapAbove = 12 })
    local checks
    -- (the rest grey out once enough are chosen; a chosen one can always go)
    local function Cap()
        if not checks then return end
        local n = 0
        for _, d in ipairs(ns.TaleRowsOf(false)) do if ns.TaleRowOn(d.key) then n = n + 1 end end
        local full = n >= ns.TALE_ROWS_PICK
        for _, d in ipairs(ns.TaleRowsOf(false)) do
            local cb = checks[d.key]
            local on = ns.TaleRowOn(d.key)
            if full and not on then cb:Disable() else cb:Enable() end
            if cb.label then cb.label:SetAlpha((full and not on) and 0.45 or 1) end
        end
        O.taleFull = full and n or nil
    end
    -- proof in game: the rows this section built and which are ticked (again at each tick)
    local function LogRows()
        if not ns.SelfCheckSeen then return end
        local built, ticked = 0, {}
        for _, d in ipairs(ns.TALE_ROWS) do
            built = built + 1
            if ns.TaleRowOn(d.key) then ticked[#ticked + 1] = d.key end
        end
        ns.SelfCheckSeen("options page two rows", built .. " rows, ticked: " .. table.concat(ticked, ","))
    end
    local function SetRow(key, on) RetoldDB.taleRows = RetoldDB.taleRows or {}; RetoldDB.taleRows[key] = on; LogRows() end
    checks = sec:Grid(ns.TaleRowsOf(false), ns.TaleRowOn, SetRow,
        { prefix = "RetoldOptTale_", cap = Cap, after = function() UI.RefreshOptionsPage() end, gapAbove = 4 })
    sec:Text(function()
        return O.taleFull and ("That is " .. Words(O.taleFull) .. ": untick one to choose another.") or ""
    end, { gapAbove = 2 })
    -- (1.1.0) the endgame highlights: on shows them first when they hold, off never shows them
    sec:Text("|cffd8dee9Endgame highlights|r " .. K.MUTED .. "(shown first on page two when they hold; untick one to never show it)|r", { gapAbove = 12 })
    sec:Grid(ns.TaleRowsOf(true), ns.TaleRowOn, SetRow, { prefix = "RetoldOptTaleEnd_", gapAbove = 4 })
    LogRows()
end

-- ---------------------------------------------------------
-- Memory recalls (1.1.0): the five settings, what can be remembered now,
-- and three buttons
-- ---------------------------------------------------------
do
    local sec = O.Section("BOOKS", 30, "MEMORIES", "Memory recalls")
    local on = function() return ns.Get("recall") end
    sec:Rows({
        { key = "recall", label = "Memories from old books",
          tip = "On (default): in a quiet moment (after a minute by a campfire, on a flight, when an old companion joins you again) one short true memory from your own old books floats up for a little while. Never in a fight, in a dungeon or over a window. It reads your saved books, keeps only which memories were shown and what you did with them, and sends nothing. Off: none." },
        { key = "recallLook", label = "Style", names = { THOUGHT = "Floating words", SLIP = "Parchment slip", CHAT = "A line in the chat" }, active = on,
          tip = "Floating words (default): a few words over the world with a soft shade behind, no box; point at them to open the book. Parchment slip: a slip of the book's parchment above the chat, with its cover. A line in the chat: one local line with the book's title as a link; nothing is sent." },
        { key = "recallPace", label = "How often", names = { RARELY = "Rarely", SOMETIMES = "Now and then", OFTEN = "Often" }, active = on,
          tip = "Rarely: one a day. Now and then (default): up to three a day, 45 minutes apart. Often: up to six, 15 minutes apart. With only a few books on your shelf, never more than one a day, and never the same book twice running." },
        { key = "recallFlight", label = "Also on flights", active = on,
          tip = "On (default): a short memory floats up a little way into a flight and goes when you land. Off: none on flights." },
        { key = "recallReunion", label = "Also on reunions", active = on,
          tip = "On (default): half a minute after the note that says an old companion is back, a memory of a book you shared with them. Off: none." },
    })
    sec:Text(function()
        if not ns.Get("recall") then return "Memories are off." end
        local _, line = ns.RecallStatus()
        return line
    end)
    local preview = K.Button(sec.frame, "Preview one",
        "Shows one memory now, in the style you chose, outside every rule. It counts for nothing and is never kept. With no old book yet it shows the example book's.",
        function() if UI.recall then UI.recall.Preview() end end)
    local reset = K.Button(sec.frame, "Reset position",
        "Puts the floating words back at their first spot, up and to the left of the middle of the screen.", function()
            if UI.recall and UI.recall.thought then UI.recall.thought.Reset() else ns.RecallSaveSpot(nil) end
            UI.SetStatus("Memories float at their first spot again.", "good")
        end, "tool")
    local forget = K.Button(sec.frame, "Forget what it learned",
        "Memories lean toward what you opened and away from what you closed or asked for fewer of. This clears that, and the books you set aside. Which memories were shown stays, so none comes back too soon.",
        function()
            UI.ShowPrompt("Forget what the memories learned from you?\nWhat you opened and closed, and the books you set aside, are cleared. Nothing else changes.",
                "Forget it", function()
                    ns.RecallForget()
                    UI.SetStatus("The memories forgot what they learned.", "good")
                end, "Keep it", nil)
        end, "tool")
    O.memoryBtns = { preview = preview, reset = reset, forget = forget }
    sec:Buttons({ preview, reset, forget })
end
