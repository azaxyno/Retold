local ADDON_NAME, ns = ...

local GetAddOnMetadata = C_AddOns and C_AddOns.GetAddOnMetadata

ns.VERSION = (GetAddOnMetadata and GetAddOnMetadata(ADDON_NAME, "Version")) or "1.3.0"

BINDING_HEADER_RETOLD = "Retold"
BINDING_NAME_RETOLD_OPEN = "Toggle Retold Window"
BINDING_NAME_RETOLD_QUICK = "Quick Copy (Last Used Slice)"
BINDING_NAME_RETOLD_CAPTURE = "Capture / Update Target Companion"
BINDING_NAME_RETOLD_MARK = "Mark this moment"
BINDING_NAME_RETOLD_RUN_START = "Start Recording an Adventure"
BINDING_NAME_RETOLD_RUN_PAUSE = "Pause / Resume Recording"
BINDING_NAME_RETOLD_RUN_END = "End & Save Recording"

ns.MAX_LINES = 25
ns.MAX_PLAYER_CHAT = 5

ns.DEFAULT_TRIGGER = "use my-character"

-- 0.6.5: a tab whose Skill Call was never changed calls the skill
-- after the character you play: "use maren" (first name, lowercase).
-- Tabs are account-wide, so this is worked out per character and the
-- saved value stays the placeholder; a Skill Call you typed is kept.
function ns.SkillCall(prefix)
    if prefix ~= ns.DEFAULT_TRIGGER then return prefix end
    local name = ns.PlayerName and ns.PlayerName() or nil
    local first = type(name) == "string" and name:match("^([^%s%-]+)") or nil
    if not first or first == "" or first == "You" then return prefix end
    return "use " .. first:lower()
end

-- 0.6.0: the story skills' names (the "name:" line of the two story
-- templates in UI_Options.lua). The Full Log's first line is "use <name>".
ns.STORY_SKILLS = { dungeon = "wow-dungeon-raid-story", world = "wow-open-world-story", raid = "wow-raid-story", season = "wow-season-story" }

-- What a slice tab can hold (0.6.1: one list for the snapshot and the
-- Slice Tabs page). Every tab can turn each one on or off in
-- Options > Slice Tabs.
-- Sections: lines of their own at the top of the snapshot.
ns.TAB_SECTIONS = {
    { key = "incDirect", short = "Line to you", label = "Last whisper / say to you" },
    { key = "incTarget", short = "Target", label = "Target info" },
    { key = "incParty",  short = "Party roster", label = "Party roster" },
    { key = "incStatus", short = "Status", label = "Status, pet, deaths",
      tip = "Your level, HP, mana, combat state, pet, and deaths or level ups from the last 15 minutes." },
    { key = "incQuest",  short = "Quest", label = "Active quest" },
    -- 0.8.2: the newest entries of your character's journal
    -- (Features/People/Journal.lua), at the end before [Known Player]
    { key = "incJournal", short = "My character", label = "My character's journal",
      tip = "The newest entries you wrote on the My character page (Companions), about 600 letters, so your AI speaks in your character's voice." },
}
-- Chat sources: merged into one time-ordered timeline. buffer: the ns.logs
-- buffer it reads; filter: an optional filter in Snapshot.lua; unless: a
-- flag that already includes this source.
ns.CHAT_SOURCES = {
    { key = "incSocial",    buffer = "social", short = "Say / whisper", label = "Say / yell / whispers",
      tip = "Say, yell, emotes and whispers from everyone nearby." },
    { key = "incPartySay",  buffer = "social", short = "Party's say", label = "Party members' say", filter = "partySay", unless = "incSocial",
      tip = "Say, yell and emotes, but only from you and your party members." },
    { key = "incPartyChat", buffer = "party",  short = "Party chat", label = "Party / raid chat" },
    { key = "incNpc",       buffer = "npc",    short = "NPC lines", label = "NPC dialogue" },
    { key = "incLoot",      buffer = "loot",   short = "Loot", label = "Loot (green and up)",
      tip = "Green and better items, your own coin summed into one line. No gray items or roll spam." },
    { key = "incOoc",       buffer = "ooc",    short = "OOC channel", label = "OOC channel" },
    { key = "incWorld",     buffer = "world",  short = "World chat", label = "World channels",
      tip = "General, Trade, LFG and other numbered channels. The OOC channel has its own switch." },
    { key = "incGuild",     buffer = "guild",  short = "Guild chat", label = "Guild & officer chat", tip = "Guild chat and officer chat." },
}
ns.TAB_FLAGS = {}
for _, d in ipairs(ns.TAB_SECTIONS) do table.insert(ns.TAB_FLAGS, d.key) end
for _, d in ipairs(ns.CHAT_SOURCES) do table.insert(ns.TAB_FLAGS, d.key) end

local function Tab(id, label, on)
    local t = { id = id, label = label, prefix = ns.DEFAULT_TRIGGER }
    for _, k in ipairs(ns.TAB_FLAGS) do t[k] = on[k] and true or false end
    -- 0.8.2: every tab carries your character's journal unless told not to
    t.incJournal = on.incJournal ~= false
    return t
end

ns.DEFAULT_TABS = {
    -- Chat: local RP (say, emotes, whispers); the direct line is marked inside the timeline
    Tab("CHAT", "Chat", { incDirect = true, incTarget = true, incStatus = true, incSocial = true }),
    -- World: General, Trade, LFG and other numbered channels (the OOC channel is kept apart)
    Tab("WORLD", "World", { incStatus = true, incWorld = true }),
    -- Party: your group only (party chat plus say/emotes from party members)
    -- (0.6.5: no Target or Status lines by default; Slice Tabs can add them)
    Tab("PARTY", "Party", { incParty = true, incPartySay = true, incPartyChat = true }),
    -- Guild: guild and officer chat
    Tab("GUILD", "Guild", { incGuild = true }),
    Tab("QUEST", "Quest", { incTarget = true, incStatus = true, incQuest = true, incNpc = true }),
    Tab("LOOT", "Loot", { incParty = true, incStatus = true, incLoot = true }),
}

-- =========================================================
-- Full Log groups and tags (0.8.0: a registry). Each line kind
-- ("category") belongs to a group, and each group has one switch in
-- Options > Recording. Line kinds that are in no group are never
-- written. The feature that writes a kind of line registers its group and
-- its tags in its own file, so this file never names a feature:
--   ns.RegisterLogGroup(order, { key =, label =, cats = { ... }, tip = })
--   ns.RegisterLogTag(order, "[TAG]", "what it means, for the story AI")
-- `order` places it in Options and in the story templates' tag list
-- (Templates.lua builds its glossary from ns.LOG_TAGS, so it loads after
-- every file that registers). Leave gaps (10, 20, ...) for new entries.
-- =========================================================
ns.LOG_GROUPS, ns.LOG_CAT_GROUP, ns.LOG_TAGS = {}, {}, {}
local function ByOrder(a, b) return a.order < b.order end
function ns.RegisterLogGroup(order, def)
    def.order = order
    table.insert(ns.LOG_GROUPS, def)
    table.sort(ns.LOG_GROUPS, ByOrder)
    for _, c in ipairs(def.cats) do ns.LOG_CAT_GROUP[c] = def.key end
end
function ns.RegisterLogTag(order, tag, text)
    table.insert(ns.LOG_TAGS, { order = order, tag = tag, text = text })
    table.sort(ns.LOG_TAGS, ByOrder)
end
-- 0.8.0: a feature adds its own line kind to a group another file
-- registers (that group's switch then covers it), in any load order.
-- The group's own `cats` list stays as registered (an old saved-data
-- upgrade step reads it).
function ns.RegisterLogCat(groupKey, cat)
    ns.LOG_CAT_GROUP[cat] = groupKey
end
-- 0.8.0: header lines of the Full Log a feature adds (the Kit lines, Run
-- facts, lore, "Previously"). fn(adv) returns a list of lines or nil;
-- RunReport.lua writes them under the roster, in `order`.
ns.LOG_HEADERS = {}
function ns.RegisterLogHeader(order, fn)
    table.insert(ns.LOG_HEADERS, { order = order, fn = fn })
    table.sort(ns.LOG_HEADERS, ByOrder)
end
-- 0.8.3: blocks a feature adds to the live copy (RP Copy), after the
-- chat and before the [Known Player] blocks. fn(people, tabCfg) gets the
-- people of the scene, most relevant first, and the copy tab; it returns a
-- list of lines or nil. Snapshot.lua writes them in `order`.
ns.COPY_BLOCKS = {}
function ns.RegisterCopyBlock(order, fn)
    table.insert(ns.COPY_BLOCKS, { order = order, fn = fn })
    table.sort(ns.COPY_BLOCKS, ByOrder)
end

-- Log detail (0.6.1): one picker sets every Full Log limit
ns.LOG_DETAIL = {
    SHORT  = { minFightSec = 8, fightJoinSec = 15, spellCap = 40,  npcCap = 20,  timelineMax = 250,  shotCap = 20, raidInner = 8 },
    NORMAL = { minFightSec = 4, fightJoinSec = 15, spellCap = 120, npcCap = 60,  timelineMax = 500,  shotCap = 40, raidInner = 8 },
    RICH   = { minFightSec = 2, fightJoinSec = 15, spellCap = 250, npcCap = 150, timelineMax = 1000, shotCap = 80, raidInner = 8 },
}

-- [Known Player] blocks: at most this many per copy, notes cut to this length
ns.KNOWN_PLAYER_MAX = 3
ns.KNOWN_NOTE_MAX = 300

-- =========================================================
-- Settings (0.6.1): every saved setting is defined once, here. EnsureDB
-- fills in defaults and clamps values from this list, Options builds its
-- rows from it, and code reads and writes through ns.Get / ns.Set.
-- A setting exists only if it is a privacy or recording choice, players
-- genuinely want different things, or it works around a client problem.
--   bool: default true/false; num: min, max; choice: choices
-- =========================================================
ns.SETTINGS = {
    { key = "rpCopy",            default = true,       label = "RP Copy (live scene copy)" },
    -- 0.6.4: the RP button on the minimap (default) or floating
    { key = "iconMode",          default = "MINIMAP",  choices = { "MINIMAP", "FLOAT" } },
    -- 0.8.1: off by default, so Ctrl+C stays the game's until a player
    -- turns it on (only new installs: a saved choice is kept)
    { key = "quickCtrlC",        default = false,      label = "Ctrl+C copies the scene" },
    { key = "copyMode",          default = "BOX",      choices = { "INSTANT", "BOX" } },
    { key = "messages",          default = 3,          min = 1, max = 10 },
    -- 0.6.4: entering a dungeon or raid asks first (was autoRecord and
    -- promptOnGroup). 1.1: records by itself by default (silent capture;
    -- Never stays a choice; an old saved "Ask" reads as the default)
    { key = "instanceRecord",    default = "AUTO",      choices = { "AUTO", "OFF" } },
    -- 1.1.0: raid nights record by themselves at the door (Recording/RaidCapture.lua); Never = you start them
    { key = "raidRecord",        default = "AUTO",      choices = { "AUTO", "OFF" } },
    -- 1.1.1: season books (Alpha); off = quiet repeats stay under Not bound, a set hunt is not told
    { key = "endgameBooks",      default = true,       label = "Season books (Alpha)" },
    -- (0.8.3: "archie" and the story moments storyParty, storyTalk and
    -- storyQuiet are gone; step 15 in SavedData.lua drops them)
    -- 0.6.4: inspect each party member once while recording, for
    -- the gear they wore (local only, can be turned off)
    { key = "partyGear",         default = true,       label = "Record party gear" },
    -- 0.8.1: the way a run went (your place on the map, your party's
    -- outdoors, floors and boss pulls in dungeons) and party snapshots
    { key = "recordWay",         default = true,       label = "Record the way" },
    -- 0.8.3: the map (Options > Map, with Record the way). Beside a book it
    -- opens with the story, or only when its rolled map is clicked; and
    -- how large its pieces stand (players want different things)
    { key = "mapBeside",         default = "MANUAL",   choices = { "STORY", "MANUAL" } },
    { key = "mapPieceSize",      default = "NORMAL",   choices = { "SMALL", "NORMAL", "LARGE" } },
    -- 0.8.2: the game's detailed combat log (who landed each killing
    -- blow), off by default: a privacy choice and a client workaround (some
    -- clients block addons from it), read only while a run records
    { key = "combatLog",         default = false,      label = "Detailed combat log" },
    { key = "autoShots",         default = "INSTANCE", choices = { "OFF", "INSTANCE", "ALL" } },
    { key = "logDetail",         default = "NORMAL",   choices = { "SHORT", "NORMAL", "RICH" } },
    { key = "knownPlayerBlocks", default = true,       label = "[Known Player] blocks" },
    { key = "autoUpdateKnown",   default = true,       label = "Update companions from chat" },
    { key = "companionMenu",     default = true,       label = "Add as companion (right-click)" },
    { key = "shareMenu",         default = true,       label = "Send a book (right-click)" },
    { key = "runCompanions",     default = true,       label = "Companions in the Full Log" },
    -- 0.8.0: people you really met (Features/People/MetPeople.lua), kept
    -- small on your PC for a while even if they are not companions. A
    -- recording choice: one master switch, one per way of meeting, and
    -- the amounts that count (players want different things)
    { key = "metRemember",       default = true,       label = "Remember people you meet" },
    { key = "metParty",          default = true,       label = "Grouped together" },
    { key = "metTalk",           default = true,       label = "Real conversations" },
    { key = "metTrade",          default = true,       label = "Big trades" },
    { key = "metGift",           default = true,       label = "Gifts" },
    { key = "metDuel",           default = true,       label = "Duels" },
    { key = "metCraft",          default = false,      label = "Crafting for each other" },
    { key = "metPartyMinutes",   default = 10,         min = 0, max = 240 },
    { key = "metTalkLines",      default = 3,          min = 1, max = 30 },
    { key = "metTradeGold",      default = 100,        min = 1, max = 100000 },
    { key = "metTradeQuality",   default = "EPIC",     choices = { "RARE", "EPIC", "LEGENDARY" } },
    { key = "metDays",           default = 30,         min = 1, max = 365 },
    -- 0.8.0: "Thex Theximus, last seen 3 days ago" when a companion shows up
    { key = "metAgain",          default = true,       label = "Met again notes" },
    -- 1.0: near-friends (Features/People/NearFriends.lua). A dungeon
    -- together is its own way of meeting (it counted under "Grouped
    -- together" before); people you were close to wait as letters on the
    -- Companions book; a reminder when many sit unread (a privacy and
    -- taste choice each)
    { key = "metDungeon",        default = true,       label = "A dungeon together" },
    { key = "suggestFriends",    default = true,       label = "Suggest new companions" },
    { key = "letterReminder",    default = true,       label = "Remind me about unread letters" },
    -- 1.0: the Road (Features/Road): each step your characters and the
    -- companions you kept grew, also while nothing records (a privacy choice)
    { key = "keepRoad",          default = true,       label = "Keep my road" },
    -- 1.0: a party outside a dungeon is recorded quietly after a short
    -- while (Recording/PartyNote.lua); the wait in minutes
    { key = "partyNote",         default = true,       label = "Record party outings" },
    { key = "partyNoteWait",     default = 10,         choices = { 5, 10, 20 } },
    -- 1.0: how books are told (Stories/RpWords.lua): with game details,
    -- or Full RP (ranks and steps, no numbers). Not in Options yet: the
    -- setup will offer it
    { key = "telling",           default = "GAME",     choices = { "GAME", "FULLRP" } },
    { key = "rpReplyLength",     default = "SHORT",    choices = { "SHORT", "MEDIUM", "LONG" } },
    -- 0.8.0: the story templates ask for first names after a person's
    -- first mention (players want different things)
    { key = "storyFirstNames",   default = true,       label = "Natural name mix in stories" },
    -- 1.0: Tell it richer copies the log alone for an AI that already has
    -- the Retold skill (players want different things; remembered)
    { key = "aiSkill",           default = false,      label = "My AI already has the Retold skill" },
    -- 0.8.0: "Write this story now?" when a recording stops (players want
    -- different things: some always use their AI). 1.1: off by default,
    -- books are saved by default instead (the option stays)
    { key = "quickBookAsk",      default = false,       label = "Ask to make a book when a recording stops" },
    -- 0.8.3.1: adventures become books by themselves, so nobody forgets
    -- (a dungeon run still asks as you leave it: Stories/BookOffer.lua)
    { key = "autoBook",          default = true,       label = "Adventures become books by themselves" },
    -- 0.8.3: marks. The quill on screen while a run records (your own
    -- marks), and the quiet automatic marks (a privacy choice: chat is read
    -- to find a laugh)
    { key = "markQuill",         default = true,       label = "Quill on screen while writing" },
    -- 0.8.3 test fix (the author): a mark you make takes a picture only if you
    -- want one (the quill's right-click menu, or Options)
    { key = "markShot",          default = false,      label = "Picture when I mark a moment" },
    { key = "autoMarks",         default = true,       label = "Mark moments by themselves" },
    -- 1.0: a book tells the strangers who mattered on the road (someone
    -- with your family name, a real conversation, a big fuss), by first
    -- name, never a word of a whisper (Stories/NarratorRoad.lua). A
    -- privacy choice: a shared book names them
    { key = "bookStrangers",     default = true,       label = "Strangers in my books" },
    -- 0.6.3: Ctrl+C first asks for a one-line instruction for the AI
    { key = "quickNote",         default = false,      label = "Ask for an instruction on Ctrl+C" },
    -- 0.6.3: the 3D character on a story's cover (some clients draw no models)
    { key = "storyCover",        default = true,       label = "Story scenes" },
    -- 0.7.0: people not near you as a likeness (race and outfit) instead of a shadow
    { key = "standIns",          default = true,       label = "Likeness figures" },
    -- 0.6.3: Retold's own errors are kept in the saved file
    { key = "keepErrors",        default = true,       label = "Keep error reports" },
    -- 0.8.3: read the RP profiles Total RP 3 or MyRolePlay already has
    -- (Features/Profiles), and keep short copies for your companions and
    -- the people you met (a privacy choice)
    { key = "readRpProfiles",    default = true,       label = "Read RP profiles" },
    -- 1.2: people other addons on this PC already know (Features/People/
    -- ImportCore.lua and one adapter each). A privacy choice per addon,
    -- with how much of it to read (players want different things):
    -- Social Diary: the people you inked in, or also those you often ran with;
    -- Total RP 3: people you gave a relation or a note, or only link your companions;
    -- Road to Sixty: its group runs as times together, or also offer repeat partners
    { key = "importSocialDiary", default = "FREQUENT",    choices = { "INKED", "FREQUENT", "OFF" }, label = "Social Diary" },
    { key = "importTrp3",        default = "RELATIONS", choices = { "RELATIONS", "ENRICH", "OFF" }, label = "Total RP 3" },
    { key = "importRoadToSixty", default = "RECEIPTS",  choices = { "RECEIPTS", "PARTNERS", "OFF" }, label = "Road to Sixty" },
    { key = "importRepeatRuns",  default = 2,          min = 2, max = 10, label = "Runs together to count as often" },
    -- the three ways it keeps up: the Ready to Pull list read quietly at
    -- login; companions you have get the details linked; curated people
    -- come onto the wall by themselves (off: you choose each)
    { key = "importStage",       default = true,       label = "Refresh the Ready to Pull list at login" },
    { key = "importEnrich",      default = true,       label = "Link other addons' details to my companions" },
    { key = "importAutoAdd",     default = false,      label = "Add people I marked in other addons by themselves" },
    -- 0.6.3: send only the version number to your group and guild
    { key = "versionCheck",      default = true,       label = "Update notices" },
    { key = "partyBookNote",     default = true,       label = "Party book notes" },
    -- 0.7.0: who may offer you a story (Share.lua); you are asked every time
    { key = "storySharing",      default = "ANYONE",       choices = { "OFF", "FRIENDS", "ANYONE" } },
    -- 0.6.7: the open book's pages: parchment (story colors inked darker
    -- so they read on paper) or night (dark pages, the colors as written)
    { key = "bookPages",         default = "PARCHMENT", choices = { "PARCHMENT", "LIGHT" } },
    -- 0.6.7: the book opens, turns its pages and closes with short animations
    { key = "bookMotion",        default = true,       label = "Book animations" },
    -- 0.8.1 part 4: how a turning page is drawn (BEND: bent live; FRAMES:
    -- drawn pictures, also what a client that can't bend plays)
    { key = "bookTurn",          default = "BEND",     choices = { "BEND", "FRAMES" } },
    -- 0.6.8: a dungeon story's own music plays softly while its book is open
    -- 0.8.0: off by default (players want different things)
    { key = "bookMusic",         default = false,      label = "Music in the book" },
    -- 1.0.1 (the author 4 Dec, players asked): larger type in the book for easier
    -- reading (the pages are laid out again), and larger notes
    { key = "bookText",          default = "NORMAL",   choices = { "NORMAL", "LARGE", "LARGER" }, label = "Book text size" },
    -- 1.0.1: the day after a dungeon, a note says its short tale is ready
    { key = "taleNotice",        default = true,       label = "Tell me the next day when a dungeon tale is ready" },
    -- 1.0.1 (the author 5 Dec): the short tale's left page, its words only (the
    -- right page keeps its laid-out sizes)
    { key = "taleText",          default = "NORMAL",   choices = { "SMALL", "NORMAL", "LARGE", "LARGER" }, label = "Short tale text size" },
    { key = "taleFont",          default = "BOOK",     choices = { "BOOK", "GAME" }, label = "Short tale type" },
    -- 1.1.0 (the author 10 Dec): how the scene being read is marked on Page 1
    { key = "taleHighlight",     default = "WASH",     choices = { "WASH", "BAR", "NONE" }, label = "Short tale scene highlight" },
    -- 1.0.1 (the author 5 Dec: "notifications settings so people can adjust all
    -- the notifications"): each note that had no switch of its own gets one
    -- on Options > Notifications. Every default is how it already behaved,
    -- except the update letter, which now opens by itself (the author 5 Dec).
    { key = "newsLetter",        default = "NOTE",     choices = { "OPEN", "NOTE", "OFF" }, label = "What's new after an update" },
    { key = "bookNotes",         default = true,       label = "A note when a book is written" },
    { key = "runNotes",          default = true,       label = "Notes about my recording" },
    { key = "finishAsk",         default = true,       label = "Ask to finish the book when we leave" },
    { key = "noteSound",         default = true,       label = "A page sound with each note" },
    { key = "noteSize",          default = "NORMAL",   choices = { "NORMAL", "LARGE", "LARGER" }, label = "Note size" },
    -- 0.8.0: the order of the books on each shelf, remembered
    { key = "shelfSort",         default = "PLACE",    choices = { "PLACE", "FRIEND", "DATE", "MANUAL" } },
    -- 1.0: how the Companions wall shows people: big portraits (6 a
    -- page), small ones (16) or a list (12 rows), remembered. A real
    -- difference in taste (few friends to look at, or many to find).
    -- 1.1.0: AUTO shows six big portraits until seven people are on the
    -- wall, then sixteen small ones; a pick of the three stays.
    { key = "companionView",     default = "AUTO",     choices = { "AUTO", "LARGE", "SMALL", "LIST" } },
    -- 1.1.0: how the wall is ordered, remembered. TOGETHER = who you last
    -- shared a book or an evening with (pinned people always first).
    { key = "companionSort",     default = "TOGETHER", choices = { "TOGETHER", "NEW", "SEEN", "BOOKS", "NAME", "CLASS" } },
    -- 0.8.0, the room: its fire, candles, dust and weather move (also needs
    -- Animations on), and a darker room for tired eyes
    { key = "roomMotion",        default = true,       label = "Room motion and sounds" },
    -- 1.0 (A21): what the study's window shows. Time of day: AUTO follows
    -- your clock and the season (as before), or always day, dusk or night.
    -- Weather: AUTO takes turns by the hour (as before), or always one
    -- (CLEAR is the old "off": data step 26). Players want different things.
    { key = "roomTime",          default = "AUTO",     choices = { "AUTO", "DAY", "DUSK", "NIGHT" } },
    { key = "roomWeather",       default = "AUTO",     choices = { "AUTO", "CLEAR", "RAIN", "FOG", "SNOW" } },
    { key = "roomDim",           default = false,      label = "A dimmer room" },
    -- 1.1.1: the names by the room's things show on hover once each was
    -- used (UI_RoomHints); some players want them out all the time
    { key = "roomLabels",        default = false,      label = "Always show room labels" },
    -- 0.8.4: when you have been away a while, the study opens by the fire
    -- (Features/Away). Off unless you turn it on: the first-run letter offers it.
    { key = "awayReading",       default = false,      label = "Read by the fire when you're away" },
    -- 1.1.0: memories from your own old books in a quiet moment
    -- (Features/Recall). The look and how often are a real difference in
    -- taste; flights and reunions can each be left out.
    { key = "recall",            default = true,       label = "Memories" },
    { key = "recallLook",        default = "THOUGHT",  choices = { "THOUGHT", "SLIP", "CHAT" } },
    { key = "recallPace",        default = "SOMETIMES", choices = { "RARELY", "SOMETIMES", "OFTEN" } },
    { key = "recallFlight",      default = true,       label = "Also on flights" },
    { key = "recallReunion",     default = true,       label = "Also on reunions" },
    -- 1.0 (the author 4 Dec; 1.1: experimental, off by default): your character in
    -- the armchair is a first version and may look off for some races; off
    -- leaves the chair empty (no figure, blanket, pillow or held book) and
    -- the words still drift.
    -- (1.1.0, the author 10 Dec: only a Skyborne sits by default; for any
    -- other race the tick stays off until they choose it. `unset` is read
    -- while nothing is saved yet.)
    { key = "readerShown",       default = false,      label = "Your character in the armchair (Experimental)",
      unset = function()
          local race = UnitRace and select(3, UnitRace("player"))
          return race == 95 or race == 96
      end },
    -- 1.0 (A20): how reading by the fire looks (UI_Away.lua): the words'
    -- size and letters, the glow over the room and the shade behind the
    -- words, in percent of the first look (100 = as it was). Untouched, it
    -- looks as it always did. A real difference in taste.
    { key = "fireWords",         default = 100,        min = 75, max = 140 },
    { key = "fireLetters",       default = "BOOK",     choices = { "BOOK", "OLDPRINT", "GAME" } },
    { key = "fireGlow",          default = 100,        min = 0, max = 200 },
    { key = "fireShade",         default = 100,        min = 40, max = 160 },
    -- The study's fire and rain sounds (0.8.3.1, the author): the speaker in the
    -- corner of reading by the fire turns them off and on
    { key = "roomSound",         default = true },
    -- The viewer tip (0.6.7: one line on the shelf), hidden once you close it
    { key = "exportTip",         default = true },
    -- Not a switch (0.6.3): StoryViewer.html's address, pasted once by you
    -- from the page itself (an addon can't see where the game is installed)
    { key = "viewerPath",        default = "", text = true },
}
ns.SETTING = {}
for _, d in ipairs(ns.SETTINGS) do ns.SETTING[d.key] = d end

-- Settings removed in 0.6.1 (the slim-down). They are cleared once, so
-- anyone who changed them gets the default behavior back.
ns.REMOVED_SETTINGS = {
    "quickCopyKey", "quickCapture", "captureTargetKey", "markMomentKey", "openWindowKey",
    "runStartKey", "runPauseKey", "runEndKey", "instantInCombat", "defaultMessages", "expandMessages",
    "promptOnLogin", "resumeAfterReload", "iconState", "sizeMeter", "debugVerbose", "debugEnabled",
    "recordManualShots", "autoColorStory", "knownPlayerMax", "knownNoteMax", "nearbyChip",
    "exportImageDir", "exportShotsDir", "aiModel", "aiCustomLimit", "summaryStats", "logCats", "limits",
    "autoScreenshots", "worldAutoShots",
    -- 0.6.5: the Full Log shows the log alone and Copy for AI adds the
    -- story rules, so the skill switch and the per-player size went
    "aiHasSkill", "logWarnChars",
}

-- 0.6.5: the size meter's one fixed baseline (fits most free AI chats)
ns.LOG_SIZE_BASELINE = 80000

local function Coerce(d, v)
    if d.text then
        return type(v) == "string" and v:sub(1, 260) or d.default
    elseif d.choices then
        for _, c in ipairs(d.choices) do if c == v then return v end end
        return d.default
    elseif d.min then
        v = tonumber(v)
        if not v then return d.default end
        return math.max(d.min, math.min(d.max, math.floor(v)))
    end
    if v == nil then return d.default end
    return v and true or false
end
ns.CoerceSetting = Coerce

function ns.Get(key)
    local d = ns.SETTING[key]
    local v = RetoldDB and RetoldDB[key]
    if v == nil and d then
        if d.unset then
            local ok, r = pcall(d.unset)
            if ok and r ~= nil then return r end
        end
        return d.default
    end
    return v
end

-- Listeners (0.6.1): data code says "something changed", the UI listens,
-- so recorder code never calls the UI itself
ns.listeners = {}
function ns.Listen(what, fn)
    ns.listeners[what] = ns.listeners[what] or {}
    table.insert(ns.listeners[what], fn)
end
function ns.Notify(what, ...)
    for _, fn in ipairs(ns.listeners[what] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then ns.Debug("error", "listener " .. tostring(what) .. ": " .. tostring(err)) end
    end
end

function ns.Set(key, v)
    local d = ns.SETTING[key]
    if not d or not RetoldDB then return nil end
    v = Coerce(d, v)
    RetoldDB[key] = v
    ns.Notify("setting", key, v)
    return v
end

-- Flips a true/false setting and returns the new value
function ns.Toggle(key)
    return ns.Set(key, not ns.Get(key))
end

-- The whole live RP Copy feature (Copy view, Ctrl+C, the chat it keeps)
function ns.RpCopyOn()
    return ns.Get("rpCopy") ~= false
end

-- Chat types Retold captures (Options > Privacy and the first-run setup)
ns.CAPTURE_TYPES = {
    { key = "say",     label = "Say, yell and emotes" },
    { key = "whisper", label = "Whispers" },
    { key = "group",   label = "Party and raid chat", tip = "Party, raid and instance chat." },
    { key = "guild",   label = "Guild and officer chat" },
    { key = "world",   label = "World channels", tip = "General, Trade, LFG and the other numbered channels." },
    { key = "npc",     label = "NPC dialogue" },
}

function ns.CaptureOn(key)
    local c = RetoldDB and RetoldDB.capture
    return not c or c[key] ~= false
end

-- The privacy note (first-run setup and Options > Privacy). Plain ASCII.
-- (1 Dec: one paragraph per subject, each led by its name in gold, so the
-- Privacy page reads in short parts instead of one wall)
local function PrivacyPara(lead, body)
    return "|cffffd100" .. lead .. "|r |cffd8dee9" .. body .. "|r"
end
ns.PRIVACY_TEXT = table.concat({
    PrivacyPara("Before you begin.", "Until you click Begin My Chronicle on the welcome's last card, Retold keeps nothing: no recording, no inspecting, no screenshots, no people remembered, and nothing sent or heard. Not now keeps it that way, and the card does not come back by itself."),
    PrivacyPara("Where it lives.", "Retold stores everything on your PC, in your WoW SavedVariables. It has no internet access and never sends your chat, recordings or notes anywhere, and a story only to the friend you share it with. " ..
        "Only your version number, a short note to your group when a run becomes a book, and stories you offer travel to other Retold players; Options > Privacy & About turns each off. " ..
        "No account, email or real-world personal data is collected."),
    PrivacyPara("RP Copy", "(one switch) keeps recent chat in memory for the live copy."),
    PrivacyPara("Recording", "(only while a run is on) keeps a Full Log with in-character chat (never OOC), the moments you mark (the quill on screen, the Mark key or /retold mark, with any words you add; a mark takes a picture only if you tick Take a picture when I mark), the gear you wore, your party's race and sex (for their figures in the story scene) and, unless you turn Record party gear off, the gear they wore (Retold inspects each member once, out of combat, like the game's own Inspect). When a friend's find on the run is the last piece of their armor set by the gear already read that way, the book says so; nobody is inspected again for it, and when anything is unclear nothing is said. A find that someone else won after you chose Need on it is marked so."),
    PrivacyPara("Marked moments.", "While a run records, Retold also marks some moments by itself, quietly: a boss down, a fall, a wipe, a level, an epic find, and a burst of laughter after something said in character. To find the laughter it reads the party, say and emote lines the run already keeps (never whispers or OOC). A mark keeps the lines said around it, the place and the time, on your PC only. Options > Recording > Auto-mark key moments turns it off."),
    PrivacyPara("Strangers in your books.", "When someone outside your party mattered on the way (they share your family name, you whispered back and forth for a while, or they made a real fuss of you), the built-in book says so in one line, by their first name only. It counts only that whispers and emotes went each way, from the run's own log: what a whisper said is never read, told or quoted. A book you share carries that line. Options > Recording > Mention nearby players in books turns it off."),
    PrivacyPara("The way you went.", "Unless you turn Record the way off, a recording also keeps the way you went (your place on the game's map every few seconds outside dungeons, kept as roads, the stops where you stayed and flights; inside a dungeon only the floor you are on and each boss fight), where your party members were outdoors (when the game shows them on your map) and, once a minute and at each boss fight, a rough picture of the party (each person's health and mana in a few steps, never numbers), for the run's map. None of it is sent anywhere."),
    PrivacyPara("Who finished a foe:", "when a boss or a named foe falls in a recording, Retold notes who finished it: your own last blow from the game's \"You have slain\" line, else the friends in your party who had it targeted as it fell, told as shared. It reads only your party's targets, on your PC, and counts nothing. It is part of the fights in the Full Log (Options > Recording > Full Log keeps: Fights and kills)."),
    PrivacyPara("How a hard fight began:", "when someone falls in a fight, its line also notes who the foes went for first (a party member, or a pet with its owner) and whether more foes joined after it began. It reads only your party's fight, on your PC, and is told as what was seen, never as whose fault it was. It is part of the same fights (Fights and kills)."),
    PrivacyPara("Professions", "(open-world recordings; Options > Recording > Professions): one line per sitting at a profession, saying how long you fished, gathered or crafted, where, what you made or gathered and how far your skill rose."),
    PrivacyPara("The combat log", "is never read: WoW: Forever blocks addons from it."),
    PrivacyPara("Raids (Alpha):", "a raid night records by itself at the door of any place the game calls a raid (Options > Recording > Record raids: Never turns it off). It keeps the people close to you by name (companions, friends, people from earlier runs, your own party, whoever whispered to you, saved you or raised you), at most six to eight, and why. To know a friend it looks the name up in your friends list, on your PC; nothing is sent. The rest of the raid is only counted: never named, never remembered, never read for gear; a fall or a find of theirs is not written, and its chat is never kept, apart from up to five lines of a raid warning or the raid leader, kept with no name. A run you start by hand inside a raid follows the same rules, also with Raids set to Never. It keeps each lord's name, tries, wipes, length and when it was fought, the list of the raid's lords as the game's own journal gives it, and the way up to the door. It also keeps, between sessions, what the game called each raid and its lords (ids and names only), so a later night knows them. For your own armor sets it reads which of your finds and of the pieces you wear the game counts as one set, and the set's own item tooltip for how many pieces it takes; when you put on a piece away from a raid that brings a set to a new step, that is kept for your next raid night (your bags and bank are not searched and nobody is inspected). When the night ends, a short list of the game's ids for the place, its lords and your sets is left in the error report file (Options > Keep error reports), with no player and no chat in it. No book note is ever sent from a raid. Everything stays on your PC."),
    PrivacyPara("Questions:", "dungeons are recorded and ended by themselves unless you choose Never (Options > Recording); nothing asks whether to stop or to make a book. Only a run with something in it becomes a book by itself; the rest wait in your Journal. Retold never starts a recording because of chat."),
    PrivacyPara("People you meet:", "Retold remembers the people you really met (a group or dungeon together, a real conversation, a big trade or gift, a duel) for 30 days, or for good once you add them as a companion: their name, class, race, level and guild, when and where, which of your characters, and how often. Only the counts, never a word of chat and never what was traded. Options > Companions & People turns each kind off and has Forget. A companion you add also keeps their race and sex, for their portrait."),
    PrivacyPara("Letters from your travels:", "from the same counts and from your own books and recorded runs, Retold notices the people you were close to (a whole dungeon together, time together on two different evenings, or two books together) and leaves their names as letters on your Companions book, with the places, days, bosses and items you shared and a line they said in your party that your Full Log or book already kept. Whom you passed over with Not this one or Never suggest again (when, and how many evenings you had shared then), and when you read the letters, are kept so they are not suggested again too soon, or ever. A letter may name another of your own characters who keeps that person as a companion, read from your own saved file only. When a time together makes no book, or you rest at a campfire with someone (in your party close by, or trading a few lines of say or emotes), a short note of it is kept instead: their name, the place and day, and what kind of time it was, never a word said. Forget takes these away too. Nothing is asked of them or sent. Options > Companions & People > Leave letters on the Companions book turns the letters off."),
    PrivacyPara("Your road:", "each time one of your characters grows a level, Retold keeps a short note of it, also while nothing records: the level, when and where, who was in your group, what it came right after, and how you looked. For the companions you added, it keeps the level the game shows for them in your group, your friends list or your guild list (only the level and the day when you were apart). For your own armor sets (read from what you wear and your own finds) it keeps since when a piece was missing, how many times you went back to the places its pieces came from, those places, and when the set was made whole, for one line in that run's book and a keepsake on the study's mantel. Options > Recording > Record level-ups along the road turns it off."),
    PrivacyPara("Time in a party:", "when you travel in a party outside a dungeon, Retold keeps the last minutes of group chat, and who joined, in memory only. After a minute and a half together it starts recording the outing by itself, without asking. When the party parts, an outing with real talk or deeds becomes a book (the note has Forget); a quiet one stays in your Journal under Not bound with no book; one under five minutes is deleted. While a friend in your party is away from you, it notes only where they went, a level or a fall, as the game shows it for your own group. A dungeon recorded right after begins with those minutes. Options > Recording > Record party outings turns it off; then nothing is kept."),
    PrivacyPara("My character:", "the journal entries you write on the My character page (Companions) are kept on your PC, one journal per character. The newest of them (about 600 letters) go into your copies and Full Logs, and the entries you write during a run or the day after close that run's book as its last chapter (a book you share carries it too); each copy tab's My character switch and Options > Recording > Who people are, as played leave them out."),
    PrivacyPara("RP profiles:", "if you use Total RP 3 or MyRolePlay, Retold reads the roleplay profiles that addon already received (a title, what they are doing now and the start of their description) and your own. It never asks anyone for a profile, never sends anything and never changes that addon's data. It keeps a short copy (and your own Total RP 3 notes on them) for your companions and the people you met, and a recording keeps one short line per party member. Options > Privacy & About > Read RP profiles turns it off and deletes the copies."),
    PrivacyPara("Other addons' people:", "if you use Social Diary, Total RP 3 or Road to Sixty, Retold reads, on your PC, what that addon already saved: the people in your Social Diary: those you wrote in yourself (their tags, standing note and the dungeons you shared) and, unless you choose People I inked in, those you were often with (for them it counts the times you grouped, traded, whispered each other and shared a dungeon; it never reads what was said), the people you gave a Total RP 3 relation or note (from a Total RP 3 profile it also reads the personality sliders, the nickname, the motto and the at-first-glance titles to suggest up to two personality words for a companion; you can change or clear them), and the group runs Road to Sixty kept (where, when, how long and who was in the party). It never changes that addon's data, never loads it and never reads its strangers, sightings or chat. People wait on the Companions book's Ready to Pull list until you Add or Hide them; whom you hide or remove is remembered so they are not offered again (Options > Companions & People clears it). For your companions it fills only details you left empty and links their profile, and Road to Sixty's runs count as times together (no book or letter is made from them). Add people I marked by themselves is off unless you tick it, and even then only people you wrote in yourself or gave a Total RP 3 Friend, Love or Family relation come by themselves; people met often always wait for your click. A book you share never carries imported notes. Options > Companions & People turns each addon off. Nothing is sent."),
    PrivacyPara("Your characters:", "each of your characters keeps its own books and companions, by its name and realm. To know a character again after a new name, Retold keeps of your own characters only: the game's id for the character, its class, its level and the last day you played it, on your PC. It asks once, only for a new character that could be an older one renamed, and moves nothing unless you say yes; Options > General > I renamed this character does it by hand. Nothing is sent."),
    PrivacyPara("Screenshots", "go to your normal WoW Screenshots folder. Error reports (Retold's own errors and a check of its own windows and animations, never chat) are kept in the saved file for bug reports. Each of these can be turned off in Options."),
    PrivacyPara("Memories:", "now and then, in a quiet moment (by a campfire, on a flight, when an old companion joins you again), Retold shows one short true memory from your own old books: a line a friend said, a find, a fight. It reads your saved books and their recordings, and keeps in your saved file only which memories were shown and what you did with them (never their words), so none comes back too soon. To word a find it looks at what you wear and carry at that moment and saves none of it. Nothing is sent. Options > Chronicles & Recalls > Memories from old books turns it off."),
    PrivacyPara("Update notices:", "Retold sends only its version number to your group and guild (and to a player you share a book with who does not answer, so an older copy asks them to update), through the game, so you hear when a newer one exists. No network, no recorded data. Turn it off in Options > Privacy & About."),
    PrivacyPara("Party book notes:", "when you start recording a book while in a group, Retold tells the other Retold copies in your group (party or dungeon group) that a tale becomes a book and of what kind (a dungeon or an adventure; never from a raid), through the game's addon messages, so theirs can say \"The tale of this dungeon becomes a book for Pell\" (a book made by itself from time in a party is told only once it is kept, never while it may still be dropped; several friends starting at once make one note). Nothing else is sent, never chat, and players without Retold see nothing. Options > Privacy & About > Party book notes turns it off; then nothing is sent or read."),
    PrivacyPara("Story sharing:", "when you share a story, Retold sends that one book as you see it (its text with your journal's closing chapter if it has one, title, dates, party names, classes, races, gear and looks, boss names, your signature (written or drawn), whether it was recorded and edited, and its map: the way you walked and the moments it marks, such as places, bosses, deaths and quests; for a raid night also its size, the count of the company, the raid's lords and how each fight went, the rests, the lockout, and the finds and falls of the friends the book names, never anyone else's name; never screenshots, chat or notes) to the one friend you name, as addon whispers through the game. A book offered to you (from any player by default, or only from friends, guild and group if you choose) arrives only if you press Accept. Options > Privacy & About > Who may offer you a story turns it off."),
    PrivacyPara("Share books for research:", "from the Feedback link window you can tick adventures and copy them as plain text (the recording, its book and an AI telling when you have one, with other players' names swapped for stand-ins unless you choose to keep them; never whispers, out-of-character chat, your journal, signatures, screenshots or other players' RP profile text); one more tick adds the log of memories shown (kinds, times and what you did with them, as numbers: no book, no name, no words). Retold only shows the text on your screen: you paste it yourself, and nothing is sent or saved."),
    PrivacyPara("StoryViewer.html", "(in the addon folder, and the same page online) runs only in your browser and reads only the files you choose. It uploads nothing."),
    PrivacyPara("Your AI.", "Chat and log text only leave your PC if YOU paste them into your own AI tool, and that tool's own privacy terms apply then."),
    PrivacyPara("Delete it all.", "You can delete everything at any time with |cff69ccf0/retold wipe|cffd8dee9 (or by deleting Retold.lua in your SavedVariables folder)."),
}, "\n\n")

-- /rp wipe and Options > Privacy: forget everything, then reload
function ns.WipeAllData()
    if InCombatLockdown and InCombatLockdown() then
        print("|cffffd100Retold|r Leave combat first, then try again.")
        return false
    end
    ns.DropActiveAdventure()
    RetoldDB = {}
    ns._dbChecked = nil
    ns.EnsureDB()
    RetoldDB.wipedAt = time and time() or 0
    print("|cffffd100Retold|r All Retold data deleted. Reloading...")
    if ReloadUI then ReloadUI() end
    return true
end

-- Is a Full Log line kind on? Its group's switch decides; kinds in no
-- group (cut in 0.6.1) are never written.
function ns.LogOn(cat)
    local g = ns.LOG_CAT_GROUP[cat]
    if not g then return false end
    local groups = RetoldDB and RetoldDB.logGroups
    return not groups or groups[g] ~= false
end

-- A Full Log limit from the Log detail picker (1.0: detail, a LOG_DETAIL
-- key, asks for that one instead: "Copy a shorter log" builds with SHORT)
function ns.Limit(key, detail)
    local preset = ns.LOG_DETAIL[detail or ns.Get("logDetail")] or ns.LOG_DETAIL.NORMAL
    return preset[key] or 0
end

-- SavedVariables replace this once the game loads them; EnsureDB fills
-- in every default from ns.SETTINGS
RetoldDB = RetoldDB or {}

ns.logs = {
    social = {},
    ooc = {},
    party = {},
    loot = {},
    combat = {},
    npc = {},
    world = {},
    guild = {},
    playerRecentChat = {},
}

ns.state = {
    lastDirectMsg = nil,
    lastDirectAuthor = nil,
    lastQuestInfo = nil,
    activeFilter = "CHAT",
    activeNote = "",
    isExpanded = false,
    selectedPlayerKey = nil,
    selectedAdventureId = nil,
    selectedOptionTabId = "CHAT",
}

ns.resumedAt = nil

ns.COLORS = {
    gold         = "ffd100",
    header       = "69ccf0",
    location     = "40e0d0",
    instance     = "b39ddb",
    direct       = "ffb74d",
    hostile      = "ff4d4d",
    neutral      = "ffd54f",
    friendly     = "66bb6a",
    boss         = "dc143c", -- crimson, not the Druid orange
    rareelite    = "e066ff",
    elite        = "ffa726",
    rare         = "4fc3f7",
    say          = "ffffff",
    yell         = "ff4040",
    whisper      = "ff80ff",
    party        = "aaaaff",
    instanceChat = "ff7f00",
    raid         = "ff7f00",
    guild        = "40ff40",
    channel      = "ffc0c0",
    emote        = "ff7e40",
    npc          = "ffd27f",
    npcName      = "ffb74d",
    npcText      = "fff59d",
    npcSaid      = "ff8a30", -- 0.8.3: what the world's people say in a book (rust on paper)
    speaker      = "80d8ff",
    text         = "eceff1",
    lootTag      = "ffd700",
    lootType     = "80cbc4",
    currency     = "ffe082",
    coinGold     = "ffd700",
    coinSilver   = "c7c7cf",
    coinCopper   = "eda55f",
    combat       = "ff5252",
    death        = "ff8a80",
    kill         = "ffa726",
    quest        = "ffdf00",
    mana         = "42a5f5",
    note         = "ff80ab",
    muted        = "9e9e9e",
    softWhite    = "e0e0e0",
}

ns.CLASS_COLORS = {
    WARRIOR     = "C79C6E",
    PALADIN     = "F58CBA",
    HUNTER      = "ABD473",
    ROGUE       = "FFF569",
    PRIEST      = "C0C0C0", -- gray, so it reads on the light story parchment
    DEATHKNIGHT = "C41F3B",
    SHAMAN      = "0070DE",
    MAGE        = "69CCF0",
    WARLOCK     = "9482C9",
    MONK        = "00FF96",
    DRUID       = "FF7D0A",
    DEMONHUNTER = "A330C9",
    EVOKER      = "33937F",
}

local KNOWN_CLASSES = {
    "Death Knight", "Demon Hunter", "Warrior", "Paladin", "Hunter",
    "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Monk", "Druid", "Evoker"
}
ns.KNOWN_CLASSES = KNOWN_CLASSES

-- Class token ("HUNTER") from a token or an English class name. Other
-- client languages store the token itself (0.5.0), so colors always work.
function ns.ClassToken(cls)
    if type(cls) ~= "string" or cls == "" then return nil end
    local key = cls:upper():gsub("%s+", "")
    if ns.CLASS_COLORS[key] then return key end
    if LOCALIZED_CLASS_NAMES_MALE then
        for token, loc in pairs(LOCALIZED_CLASS_NAMES_MALE) do
            if loc == cls then return token end
        end
    end
    if LOCALIZED_CLASS_NAMES_FEMALE then
        for token, loc in pairs(LOCALIZED_CLASS_NAMES_FEMALE) do
            if loc == cls then return token end
        end
    end
    return nil
end

function ns.IsSecret(val)
    if val == nil then return false end
    if issecretvalue and issecretvalue(val) then return true end
    if canaccessvalue and not canaccessvalue(val) then return true end
    return false
end

function ns.SafeStr(val)
    if val == nil or ns.IsSecret(val) then return nil end
    return tostring(val)
end

function ns.SafeNum(val)
    if val == nil or ns.IsSecret(val) then return nil end
    if type(val) == "number" then return val end
    return nil
end

-- 0.6.6: a plain true/false, or nil when the client hides the value as
-- secret (comparing a secret boolean throws an error on the modern client).
function ns.SafeBool(val)
    if val == nil or ns.IsSecret(val) then return nil end
    return val and true or false
end

function ns.ColorText(text, hex)
    if not text or text == "" then return "" end
    if not hex or hex == "" then return text end
    return "|cff" .. hex .. text .. "|r"
end

-- NOTE: Always return a single string (never let gsub's 2nd count return value leak)
function ns.StripColors(text)
    if not text or text == "" then return "" end
    local stripped = tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return stripped
end

function ns.StripRealm(name)
    local s = ns.SafeStr(name)
    if not s or s == "" then return nil end
    return s:match("^([^%-]+)") or s
end

function ns.SplitFullName(fullName)
    local clean = (fullName or ""):match("^%s*(.-)%s*$")
    local first, last = clean:match("^(%S+)%s+(.+)$")
    if first then
        return first, last
    end
    return clean, ""
end

function ns.JoinFullName(first, last)
    local f = (first or ""):match("^%s*(.-)%s*$")
    local l = (last or ""):match("^%s*(.-)%s*$")
    if f ~= "" and l ~= "" then
        return f .. " " .. l
    end
    return f ~= "" and f or l
end

-- Honor rank titles that UnitPVPName puts in front of a name. They are
-- never part of a companion's name ("Private Maren" is Maren).
ns.HONOR_RANKS = {
    "Grand Marshal", "Field Marshal", "Marshal", "Commander", "Lieutenant Commander",
    "Knight-Champion", "Knight-Captain", "Knight-Lieutenant", "Knight", "Sergeant Major",
    "Master Sergeant", "Sergeant", "Corporal", "Private",
    "High Warlord", "Warlord", "General", "Lieutenant General", "Champion", "Centurion",
    "Legionnaire", "Blood Guard", "Stone Guard", "First Sergeant", "Senior Sergeant",
    "Grunt", "Scout",
}
table.sort(ns.HONOR_RANKS, function(a, b) return #a > #b end)

function ns.StripHonorRank(name)
    if type(name) ~= "string" then return name end
    for _, r in ipairs(ns.HONOR_RANKS) do
        if #name > #r + 1 and name:sub(1, #r + 1) == r .. " " then
            return (name:sub(#r + 2):match("^%s*(.-)%s*$"))
        end
    end
    return name
end

-- 1.1.0: the game gives only a first name for a friend who is far away
-- (another zone, or you as a ghost outside the dungeon). A full name seen
-- once this session is kept by the unit's GUID, so the same person is
-- never counted under two names. Session only, nothing is saved.
local fullNameByGuid, fullNameCount = {}, 0
local function UnitGuidKey(unit)
    if not (UnitGUID and UnitIsPlayer and ns.SafeBool(UnitIsPlayer(unit))) then return nil end
    return ns.SafeStr(UnitGUID(unit))
end
local function KeepFullName(unit, full)
    local guid = UnitGuidKey(unit)
    if guid and fullNameByGuid[guid] ~= full then
        if not fullNameByGuid[guid] then
            if fullNameCount >= 400 then fullNameByGuid, fullNameCount = {}, 0 end
            fullNameCount = fullNameCount + 1
        end
        fullNameByGuid[guid] = full
    end
    return full
end

function ns.GetUnitFullName(unit)
    if not UnitExists(unit) then return nil end
    if UnitFullName then
        local ok, raw = pcall(UnitFullName, unit)
        local n = ok and ns.StripRealm(raw) or nil
        if n then n = ns.StripHonorRank(n) end
        if n and n:find("%s") then return KeepFullName(unit, n) end
    end
    if UnitPVPName then
        local ok, raw = pcall(UnitPVPName, unit)
        local pvp = ok and ns.StripRealm(raw) or nil
        -- "Private Maren" is a rank title, not a last name
        if pvp then pvp = ns.StripHonorRank(pvp) end
        if pvp and pvp:find("%s") then return KeepFullName(unit, pvp) end
    end
    local base = ns.StripRealm(UnitName(unit))
    local guid = UnitGuidKey(unit)
    local kept = guid and fullNameByGuid[guid]
    if kept and base and kept:sub(1, #base + 1) == base .. " " then return kept end
    if base and GameTooltip and GameTooltip:IsShown() and GameTooltipTextLeft1 then
        local tip1 = ns.SafeStr(GameTooltipTextLeft1:GetText())
        if tip1 then
            local escapedBase = base:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
            local fullFromTip = ns.StripHonorRank(tip1):match("^(" .. escapedBase .. "%s+%S+)")
            if fullFromTip then return fullFromTip end
        end
    end
    return base
end

function ns.GetCurrentWhere()
    local zone = ns.SafeStr(GetRealZoneText()) or ns.SafeStr(GetZoneText()) or "Unknown"
    local sub = ns.SafeStr(GetSubZoneText())
    return (sub and sub ~= "" and sub ~= zone) and (zone .. " - " .. sub) or zone
end

function ns.CleanText(msg)
    local s = ns.SafeStr(msg)
    if not s or s == "" then return nil end
    local cleaned = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
    return cleaned
end

function ns.CleanChatKeepColors(msg)
    local s = ns.SafeStr(msg)
    if not s or s == "" then return nil end
    local cleaned = s:gsub("|H.-|h(.-)|h", "%1")
    return cleaned
end

function ns.PushBounded(tbl, item, maxLen)
    table.insert(tbl, item)
    while #tbl > maxLen do
        table.remove(tbl, 1)
    end
end

local function IsOocLine(line)
    local plain = ns.StripColors(line or "")
    return plain:match("^%[%d*%.?%s*OOC") ~= nil
end

-- Log entries are tables: { line = colored text, seq = global order,
-- author = short name or nil, chan = channel label or nil }. The sequence
-- number lets the snapshot merge several buffers into one timeline.
ns.logSeq = 0
function ns.PushLog(tbl, line, author, chan)
    if not line or line == "" then return end
    -- 0.6.1: these buffers only serve the live RP Copy; with it off,
    -- no scene chat is kept at all
    if not ns.RpCopyOn() then return end
    -- A "secret" value in a line would make the whole snapshot secret
    if ns.IsSecret(line) or ns.IsSecret(author) then return end
    ns.logSeq = ns.logSeq + 1
    local entry = { line = line, seq = ns.logSeq, author = author, chan = chan }
    if (tbl == ns.logs.social or tbl == ns.logs.world) and IsOocLine(line) then
        ns.logs.ooc = ns.logs.ooc or {}
        ns.PushBounded(ns.logs.ooc, entry, ns.MAX_LINES)
        return entry
    end
    ns.PushBounded(tbl, entry, ns.MAX_LINES)
    return entry
end

-- Text of a log entry (entries pushed before 0.3.1 were plain strings)
function ns.LogLine(entry)
    if type(entry) == "table" then return entry.line end
    return entry
end

function ns.ClearSessionLogs()
    ns.logs.social = {}
    ns.logs.ooc = {}
    ns.logs.party = {}
    ns.logs.loot = {}
    ns.logs.combat = {}
    ns.logs.npc = {}
    ns.logs.world = {}
    ns.logs.guild = {}
    ns.state.lastDirectMsg = nil
    ns.state.lastDirectEntry = nil
    ns.state.lastLife = nil
    ns.state.lastDirectAuthor = nil
    ns.state.lastQuestInfo = nil
    ns.state.activeNote = ""
end
