local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Recording (1.1.1: one tab, every recording switch in one
-- home): when runs record, what a run keeps, marking moments, and what
-- the Full Log keeps. Rows are built from ns.SETTINGS like every tab.
-- =========================================================
local O = UI.options

do
    local sec = O.Section("RECORDING", 10, "RECORDING", "When runs record")
    sec:Rows({
        { key = "instanceRecord", label = "Record dungeons",
          names = { AUTO = "Always", OFF = "Never" },
          tip = "Always (default): a dungeon run starts by itself when you enter and ends when you leave; only a run with something in it becomes a book by itself, the rest wait in your Journal under Not bound. Never: you start every run yourself." },
        { key = "raidRecord", label = "Record raids (Alpha)",
          names = { AUTO = "Always", OFF = "Never" },
          tip = "Always (default): a raid night starts by itself at the door and ends when you leave, one book for the night. It names the people close to you (companions, friends, your party, whoever saved you) and keeps the rest of the raid as a headcount only: never named, never remembered. Never: you start a raid yourself. Raids are in Alpha: the pages may shift as the raids are learned." },
        { key = "endgameBooks", label = "Season books (Alpha)",
          tip = "On (default): the quiet repeats of one place and one group gather into a single living book, and the hunt for an armor set is told in the book of the run that made it whole. Off: quiet repeats wait under Not bound, and a set hunt is not told (when the set was made whole is still kept). Regular dungeon books are the same either way. Both are in Alpha: the pages may shift." },
        { key = "partyNote", label = "Record party outings",
          tip = "On (default): when you travel in a party outside a dungeon, the quill quietly keeps the outing and writes down worthy adventures by themselves, with Forget on the note when a book is bound. Brief or quiet groupings are let go on their own. Off: open-world runs only start when you start one." },
        { key = "partyNoteWait", label = "Shortest party outing kept",
          names = { [5] = "5 minutes", [10] = "10 minutes", [20] = "20 minutes" },
          active = function() return ns.Get("partyNote") end,
          tip = "How long an open-world party outing must last (alongside real deeds or conversation) before it is kept as a book when the group parts ways. 10 minutes is the default." },
    })
end

-- 1.4: the living volume of the road (the solo book of each character)
do
    local sec = O.Section("RECORDING", 15, "SOLO", "While you play alone")
    sec:Rows({
        { key = "soloVolumes", label = "Keep living volumes while solo",
          tip = "On (default): while you play alone, each character keeps a living volume, one per zone: your own falls, kills, levels, quests by title, gear you put on, the marks you leave and the people who crossed your road. Everything stays on your PC. Off: nothing new is kept for a volume (the volumes you have stay)." },
        { key = "volumeStrangers", label = "Name other players in volumes",
          active = function() return ns.Get("soloVolumes") end,
          tip = "On (default): a player who mattered on your road is kept by their full name and class, with the lines they said in /say, /yell, /emote or a short party near you. Never a whisper: Retold never reads whispers from players. Off: nobody is named, and no words of anyone else are kept. Turning it off hides names when you read or share a book; what was already recorded is not deleted, and a shared book leaves names out even if you tick the box." },
        { key = "volumePvP", label = "Keep grudges against enemy players",
          active = function() return ns.Get("soloVolumes") end,
          tip = "On (default): an enemy player who struck you down, or whom you struck down, can become a grudge in your volume, with their name and class. Off: only creatures make grudges." },
    })
end

do
    local sec = O.Section("RECORDING", 20, "REC_KEEPS", "What a run keeps")
    sec:Rows({
        { key = "partyGear", label = "Record party gear",
          tip = "On (default): while a run records, Retold inspects each party member once, out of combat and in range, like the game's own Inspect, and keeps the gear they wore with the run (on your PC only). Their character window then lists it and their model wears it, and a friend's find that makes their armor set whole by that gear is told in the book (never a second inspect). Off: nobody is inspected." },
        { key = "keepRoad", label = "Record level-ups along the road",
          tip = "On (default): each time one of your characters grows a level, Retold keeps a short note of it, also while nothing records: the level, when and where, who was in your group, what it came right after, and how you looked. For the companions you added it keeps the level the game shows for them in your group, your friends list or your guild list (only the level and the day). It is the Road in your Journal and the stars on the map. It also keeps since when a piece of each of your armor sets was missing, and when the set was made whole. On your PC only. Off: nothing new is kept." },
        { key = "bookStrangers", label = "Mention nearby players in books",
          tip = "On (default): when someone outside your party mattered on the way (they share your family name, they greeted you back and forth, or they made a real fuss of you), your book says so in one line, by their first name. A thank you for a buff or a single wave never counts. Retold never reads whispers from players, so they never count. Off: books tell only your party." },
        { key = "autoShots", label = "Auto-screenshots",
          names = { OFF = "Off", INSTANCE = "Dungeons", ALL = "Everywhere" },
          tip = "Screenshots on boss kills, level ups and new places while a run records. Dungeons (default): none in open-world runs. A moment you mark has its own switch under Marking moments. Your own Print Screen shots always join the run." },
        { key = "logDetail", label = "Full Log detail",
          names = { SHORT = "Short", NORMAL = "Normal", RICH = "Rich" },
          tip = "How much the Full Log keeps: Short for free AI plans, Rich for long paid ones. Sets the shortest fight logged and how many spells, NPC lines, timeline lines and screenshots a run keeps." },
    })
end

do
    local sec = O.Section("RECORDING", 30, "MARKS", "Marking moments")
    sec:Rows({
        { key = "markQuill", label = "Show floating quill while recording",
          tip = "On (default): while a run records, a small quill sits on your screen (drag it where you like). Click it to mark the moment: the last half minute (who said what in character, the fight, a fall, the place) becomes a scene in the book. Right-click it to hide it or to take a picture when you mark. The Mark key and /retold mark do the same. Off: no quill; the key and /retold mark still work." },
        { key = "markShot", label = "Take screenshot when marking a moment",
          tip = "Off (default): marking a moment takes no screenshot. On: each moment you mark (the quill, the Mark key or /retold mark) also takes a screenshot, anywhere, into your normal Screenshots folder. Also on the quill's right-click menu." },
        { key = "autoMarks", label = "Auto-mark key moments",
          tip = "On (default): while a run records, the big moments mark themselves, quietly, nothing pops up: a boss down, a fall, a wipe, a level, an epic find, and a burst of laughter after something said in character (the party's chat is read only to find it; whispers from players are never read and OOC never goes in). A few per run; your own marks always come first in the book. Off: only your own marks." },
    })
end

do
    local sec = O.Section("RECORDING", 40, "FULLLOG", "The Full Log keeps")
    sec:Grid(ns.LOG_GROUPS,
        function(key) return not (RetoldDB.logGroups and RetoldDB.logGroups[key] == false) end,
        function(key, on) RetoldDB.logGroups = RetoldDB.logGroups or {}; RetoldDB.logGroups[key] = on end,
        { prefix = "RetoldOptLog_" })
    sec:Text("A party outing starts by itself; for a solo tale, click the quill on the study's table or Start Recording in the Journal. A run cut short by a logout or a disconnect is saved, never lost. The Full Log never keeps OOC chat.",
        { gapAbove = 12 })
end
