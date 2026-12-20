local ADDON_NAME, ns = ...

-- =========================================================
-- Update notices (0.6.3). Addons can't go online, so this works between
-- players: Retold sends ONLY its version number ("V 0.6.3") to your
-- group and guild through the game's addon messages, and when someone
-- else's copy reports a newer version it prints one chat line per session.
-- Nothing recorded is ever sent. Options > Privacy > Update notices (and
-- the first-run setup) turns it off; then nothing is sent or read.
-- =========================================================
local PREFIX = "RPCHRON"
local SEND_GAP = 60        -- seconds between two sends to the same channel
local REPLY_GAP = 300      -- seconds between answering older copies on a channel
local lastSent = {}
local lastReply = {}
local told = false
local registered = false

-- "0.6.3" -> 0, 6, 3, ""; "1.0.3A" -> 1, 0, 3, "a" (nil when unreadable)
local function Parts(v)
    if type(v) ~= "string" then return nil end
    local a, b, c, suf = v:match("^(%d+)%.(%d+)%.?(%d*)(%a*)$")
    if not a then return nil end
    return tonumber(a), tonumber(b), tonumber(c) or 0, (suf or ""):lower()
end

-- 1 when a is newer than b, -1 when older, 0 when the same (or unreadable)
function ns.CompareVersions(a, b)
    local a1, a2, a3, as = Parts(a)
    local b1, b2, b3, bs = Parts(b)
    if not a1 or not b1 then return 0 end
    if a1 ~= b1 then return a1 > b1 and 1 or -1 end
    if a2 ~= b2 then return a2 > b2 and 1 or -1 end
    if a3 ~= b3 then return a3 > b3 and 1 or -1 end
    -- (1.1.0: a test build, "1.1.0a", comes before its release, "1.1.0";
    -- among test builds the later letter is newer)
    if as ~= bs then
        if as == "" then return 1 end
        if bs == "" then return -1 end
        return as > bs and 1 or -1
    end
    return 0
end

local function On()
    -- (1.1.0: nothing is sent or heard while Retold is dormant)
    return ns.Get("versionCheck") ~= false and not ns.Dormant()
end

local function Register()
    if registered then return true end
    if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage) then return false end
    local ok = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    registered = ok and true or false
    return registered
end

-- The group channel you are in right now, or nil
local function GroupChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

local function Send(channel, gap)
    if not channel or not On() or not Register() then return end
    local now = GetTime and GetTime() or 0
    if lastSent[channel] and (now - lastSent[channel]) < (gap or SEND_GAP) then return end
    lastSent[channel] = now
    -- the version number and nothing else
    if ns.NoteServerCall then ns.NoteServerCall("version notice") end
    local ok = pcall(C_ChatInfo.SendAddonMessage, PREFIX, "V " .. tostring(ns.VERSION or "?"), channel)
    if not ok then ns.Debug("info", "version notice not sent on " .. channel) end
end

function ns.SendVersion()
    if IsInGuild and IsInGuild() then Send("GUILD") end
    Send(GroupChannel())
end

-- 0.8.0: the versions heard this session, by player (memory only), so a
-- book you share can say "they have an older Retold"
local heardVersion = {}
function ns.KnownVersion(name)
    name = ns.StripRealm(name)
    return name and heardVersion[name:lower()] or nil
end

-- 0.8.0: a player you tried to share a book with didn't answer: send them
-- your version number alone, so an older Retold on their side
-- prints its one "a newer version is available" line. Nothing else.
function ns.SendVersionTo(name)
    if type(name) ~= "string" or name == "" or not On() or not Register() then return false end
    ns.NoteServerCall("version notice")
    return pcall(C_ChatInfo.SendAddonMessage, PREFIX, "V " .. tostring(ns.VERSION or "?"), "WHISPER", name) and true or false
end

ns.RegisterMessage("update", { head = "A newer version",
    dontAsk = { label = "Don't tell me about updates", key = "versionCheck", value = false,
        word = "update notices", where = "Options > Privacy & About" } })
-- (a note offers the What's new page once per version: UI_News.lua)
ns.RegisterMessage("news", { head = "What's new" })

local function Heard(msg, channel, sender)
    local v = type(msg) == "string" and msg:match("^V (%d+%.%d+%.?%d*)$")
    if not v then return end
    local who = ns.StripRealm(sender)
    if who then heardVersion[who:lower()] = v end
    local cmp = ns.CompareVersions(v, ns.VERSION)
    if cmp > 0 and not told then
        told = true
        -- a note (the chat line when it could not be shown)
        ns.Tell({ kind = "update", secs = 12,
            say = string.format("A newer Retold is out: |cff5cb85c%s|r (you have %s). Update it on CurseForge when you can.", v, tostring(ns.VERSION)),
            buttons = { { label = "Okay" } },
            fallback = function()
                print(string.format("|cffffd100Retold|r Version |cff5cb85c%s|r is available (you have %s). Update on CurseForge.", v, tostring(ns.VERSION)))
            end })
        ns.Debug("info", "newer version seen: " .. v)
    elseif cmp < 0 and (channel == "GUILD" or channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT") then
        -- an older copy: let it hear about ours (rarely, never in a loop)
        local now = GetTime and GetTime() or 0
        if not lastReply[channel] or (now - lastReply[channel]) > REPLY_GAP then
            lastReply[channel] = now
            Send(channel, 0)
        end
    end
end

ns.On({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON" }, function(event, prefix, msg, channel, sender)
    if not On() then return end
    if event == "PLAYER_LOGIN" then
        Register()
        -- wait for the guild roster and the group to be known
        if C_Timer and C_Timer.After then C_Timer.After(20, function() pcall(ns.SendVersion) end) end
    elseif event == "GROUP_ROSTER_UPDATE" then
        Send(GroupChannel())
    elseif event == "CHAT_MSG_ADDON" and prefix == PREFIX then
        local me = ns.StripRealm(UnitName and UnitName("player"))
        if me and ns.StripRealm(sender) == me then return end
        Heard(msg, channel, sender)
    end
end)

-- Turning it on in Options or the setup sends the version once
ns.Listen("setting", function(key, v)
    if key == "versionCheck" and v then pcall(ns.SendVersion) end
end)

-- =========================================================
-- What's new (0.8.0): a few lines per version, in the player's words. The
-- book shows them once, the first time a new version opens (not on a
-- fresh install), and Options can show them again.
-- 1.0 (O3): a version's lines can be a letter: `title`, `sub` and `tour`
-- (the key of its "Show me" in UI.NEWS_TOURS: one step per new thing). A test build
-- (1.0.0a) shows the letter of the number it leads to, and once seen
-- there it is not shown again at 1.0.0.
-- =========================================================
ns.WHATS_NEW = {
    ["1.1.0"] = {
        title = "Retold 1.1.0: By the Campfire", sub = "Welcome back, chronicler. A few new things are waiting in your study:",
        noGuide = true, closeText = "Got it", intro = true,
        noteSay = "A new version of Retold is here: 1.1.0. See what's new?",
        { head = "What's new in 1.1.0",
            "Campfire & flight memories: Rest by a fire or take a flight path, and moments from your old books drift back to you.",
            "Raids (Alpha) & richer chapters: Raids now record alongside dungeons, and your Companions page has been refreshed.",
            "Season books *Alpha: a dungeon you keep going back to with the same crew grows one book. The hunt for an armor set is told in the book of the run that made it whole.",
        },
        { head = "Books stay whole",
            "Every book opens as a two-page tale: the story on one page, and on the other the way of the run, with its lords, who was there, the spoils and the night's best find.",
            "The built-in writer tells who was there, what was said and why a fight went wrong. What friends say is kept exactly as typed, and an exchange of emotes is told as one small scene.",
            "A teleport, a loading screen, a disconnect or a logout no longer cuts a book in two.",
            "Quiet runs wait in the Journal under Not bound. Up to 70 runs are kept for each character, and a run that has a book is never cleared.",
            "Options > Chronicles & Recalls > Scene highlight sets how the short tale marks a scene: a soft wash, a thin edge or nothing.",
        },
        { head = "Season books *Alpha and sets",
            "A repeat of a dungeon becomes its own book only when something is new. Quiet repeats with the same crew gather into one season book *Alpha that grows.",
            "The hunt for an armor set is told in the book of the run that made the set whole.",
        },
        { head = "Raids (Alpha)",
            "A raid night records by itself and becomes a book told in acts, with your friends by name and the rest of the raid only counted. Raids are in Alpha, so their pages may change. Options > Recording > Record raids turns them off.",
        },
        { head = "Companions and the map",
            "A companion's page is a keepsake that grows with every evening together. Letters can be tagged Friend, Guild, Rival or Kin, and the wall has tabs.",
            "Every zone and the six capitals are drawn in the truer ink style, and dungeon walking lines follow their halls.",
        },
        { head = "Reading by the fire",
            "Reading by the fire keeps trying while you are away. Your character in the armchair is Experimental: on by default only for a Skyborne, and every other race turns it on in Options.",
        },
        { head = "The story template changed",
            "If you write your books with your own tool, copy the template again from Options > Clipboard & Export (version 1.3.0). Write a book again to see the new wording.",
        },
        { head = "Notes and keys",
            "The notes above your chat now stack neatly instead of covering each other.",
            "Retold tries to carry the keys you set before the rename over to its new entries. If one is missing, set it again in Key Bindings > AddOns.",
        },
    },
    -- (1.4.0: the letter is the 1.4.0 changelog word for word, the author 20 Dec)
    ["1.4.0"] = {
        title = "Retold 1.4.0", noTour = true,
        noteSay = "A new version of Retold is here: 1.4.0. See what's new?",
        { plain = true,
            "Retold 1.4 is our biggest update yet. While this release adds automatic solo chronicles so your time between runs is no longer lost, Retold's core focus remains the same: turning your real interactions with other players, dungeon nights, shared roads, and unexpected encounters into stories worth keeping.",
        },
        { head = "My Journey (Solo Chronicles)",
            "Automatic growing books for every character as you travel alone: one living volume per zone, plus monthly volumes at level 60.",
            "Captures encounters with other players who cross your path alongside arrivals, deaths, grudges and settled scores, rares and elites, level-ups, major quest turn-ins, close calls, retired gear, new mounts and pets, and linked dungeon runs.",
            "Pairs moment cards with an interactive zone map and pins, backed by a new painted art pack of zone banners, moment plates, famous foes, wax seals, and hand-inked icons.",
            "Share solo volumes with friends (other players' names stay hidden unless you choose to include them) or use the new Solo Story Template for richer retellings.",
            "Full solo privacy controls under Options > Recording > While you play alone, plus per-moment removal (\"Leave this out\").",
        },
        { head = "The New Study & Window Overhaul",
            "Replaced the old layout with one larger, unified window and top bookmark tabs for Study, My Journey, Library, and Companions.",
            "New candlelit Study home with living hearth fire, weather and sky, faction banner, clickable desk journal slips, and a stand book that steps through recent tales.",
            "Unified book reader putting Short Tale and Full Book on the same two-page spread alongside the Way Map, with warmer typography, parchment controls, and warm scroll bars.",
            "Adventures is now the Library: a walnut bookcase with plain leather covers, stacked dungeon runs, and a tidy \"Days on your own\" group for unfinished solo recordings.",
            "Companions rebuilt as a two-page book featuring class crests, shared road moments, and letters from the road.",
            "New painted floating book button with unread seal, plus faster tab switching across the window.",
        },
        { head = "Smarter Memories (Recall 2.0)",
            "Memories now draw from both your solo road and group runs, remembering the people you rode with, close calls, and standout moments.",
            "Stronger quote filtering drops fight orders, routine chatter, and filler so returning lines are actually worth reading.",
            "Captures helpful moments between fights in dungeons and raids, such as long blessings and traded food or drink (using game aura and trade events only, never chat).",
        },
        { head = "Privacy, Cleanup & Performance",
            "Whispers are never read or saved. Upgrading from 1.3 automatically clears any old whisper lines from your saved data across all characters.",
            "Retired the live scene copy (\"Copy for RP\") feature so Retold stays focused on chronicles and story retellings.",
            "Removed legacy study code and unused artwork, shrinking the addon download by roughly 30 MB (down to ~98 MB).",
        },
        { head = "Looking Ahead",
            "After shipping rapid updates to get Retold to this point, the plan going forward is to slow down the release pace. Expect less frequent updates, with more time spent on polish, stability, and quality in every release.",
        },
    },
    -- (1.3.0: the new chronicler tells dungeons, raids and the road)
    ["1.3.0"] = {
        title = "What's new", sub = "Retold 1.3.0", noGuide = true,
        noteSay = "A new version of Retold is here: 1.3.0. See what's new?",
        { head = "A new chronicler",
            "A new chronicler now tells your adventures better, across dungeons, raids and the open road.",
            "An older dungeon or open-road book can be told again with the updated chronicler: press Tell it anew. Don't like it? Press Revert before you close the book to get the old telling back.",
        },
        -- (compare: the two lines stand side by side, "Label: excerpt")
        { head = "Before and after", compare = true,
            "Before (1.2): Lyra asked for a pause to drink. Garrick had seen how it began: a pet had drawn in far more than they could hold. In the fight against a Twilight Acolyte, Garrick went down, then Talia, then the rest. Nobody was left standing. Bram told them to run away. They woke as spirits in Darkshore, and the walk back was long. Lyra asked: \"Do you guys know that there is a shortcut?\" Garrick replied: \"Holy shit I didn't know.\"",
            "After (1.3): Lyra asked for a pause to drink in the middle of the fight. A pet had brought too many foes down on them at once, by Garrick's telling. A Twilight Loreseeker slashed Talia down with a notched ritual dagger, after Garrick had already fallen, and the rest followed one by one until nobody was left on their feet. It began at the front. Bram told them to run away. Their spirits woke in Darkshore, and the walk back was long. Lyra asked: \"Do you guys know that there is a shortcut?\" Garrick replied: \"Holy shit I didn't know.\"",
        },
    },
    -- (1.2.0: the writer reads better, companions and other addons, plain reasons)
    ["1.2.0"] = {
        title = "What's new", sub = "Retold 1.2.0", noGuide = true,
        noteSay = "A new version of Retold is here: 1.2.0. See what's new?",
        { head = "Stories that read better",
            "Warmer telling: your friends go by their first names, a fall and the way back are told in order, and a hard night reads cleaner from start to finish.",
            "Talk worth keeping: the best lines of the night stay quoted on the first page, and routine talk is told in a few plain words, with what was typed one tap away in its talk card.",
            "Tidier pages: long scenes break into short paragraphs, and a chapter no longer leaves a line or two alone on a page.",
        },
        { head = "Your other addons",
            "Total RP 3, Social Diary and Road to Sixty: Ready to Pull offers the people they already know, and Total RP 3 can suggest a personality for a companion. It only reads, and nobody is added until you say so.",
            "Companion pages tell how much you have shared and list every book and evening together.",
            "Shared books and the story viewer take 1.2 books as they are, and friends on 1.1 can still read them.",
        },
        { head = "Plainer Journal and books",
            "Not bound: a run that stayed unbound now says why, in plain words.",
            "A short dungeon you start by hand always becomes a book.",
            "New highlights for the run's second page, off until you want them: Deadliest Foe and Quickest Kill.",
        },
        { head = "Your characters",
            "A character with a new name can bring its books and companions along.",
        },
    },
    -- (1.0.3: display-only rename from Ink & Ember to Retold + companion fixes)
    ["1.0.3"] = {
        title = "What's new", sub = "Retold 1.0.3", noGuide = true,
        noteSay = "Ink & Ember is now Retold (1.0.3). See what's new?",
        { head = "A new name",
            "We changed our name from Ink & Ember to Retold. Another WoW: Forever addon shipped under almost the same name right before us, and rather than confuse players or clutter your AddOn list with lookalikes, we picked a name that is truly ours.",
        },
        { head = "Updating from RPChronicler (30 seconds)",
            "Manual installs: delete the old Interface\\AddOns\\RPChronicler folder so the addon does not load twice (the CurseForge App does this automatically).",
            "Keeping old books (optional): close WoW completely, open WTF\\Account\\<YourAccount>\\SavedVariables\\, delete Retold.lua if present, rename RPChronicler.lua to Retold.lua, and launch WoW. Your books import automatically.",
            "You can now use /retold, and /ink still works just as before.",
        },
        { head = "Notifications, UI & companion fixes",
            "Notifications above chat: parchment notices now sit cleanly above your chat window, and new-version updates pop reliably 2 seconds after entering the world.",
            "Journal & Companions layout: fixed overlapping headers, filter tabs, and clipped text when the first-visit Guide narrows the pages, plus cleaner 3D character head framing across all races.",
            "Less clutter: AFK reading by the fire hides the pending setup letter, and obsolete login signature popups and room footer tips are gone.",
            "Companion counts: dungeon and party counts no longer double-count on /reload, long wipe re-entries, or when multiple books share the same adventure.",
        },
    },
    -- (1.0.2: pops once for returning players; skips fresh installs)
    ["1.0.2"] = {
        title = "What's new", sub = "Ink & Ember 1.0.2", noGuide = true,
        { head = "Automatic books and notes",
            "Dungeons and party outings: the quill now writes down dungeons and longer adventures with a party by itself, with no prompts at the door or on the road.",
            "Bound by default: worthy runs bind themselves into books and show a short note with Open it, Tell it richer and Forget. Open it opens the two-page Short Tale first.",
            "Only the good runs: quiet repeat dungeon runs and brief or quiet party groupings stay out of the way, and one-click Forget removes a run and its book together.",
            "Ask first if you prefer: Options > Recording can switch back to asking anytime.",
        },
        { head = "The Study and reading",
            "Study tags and lights: handmade parchment tags mark the stations in the Study, and objects catch the light softly only when you point at them.",
            "The reading stand: books on the stand now wear the same leather as their spines on the shelf.",
            "Cleaner pages: item icons carry crisp rarity borders without floating boxes in the prose, and open books have a quick close and Study back link.",
            "Older recordings: only runs and books from before 1.0.1 carry the older-version detail note.",
        },
        { head = "Options and tools",
            "By the fire: Your character in the armchair (! experimental) now starts off by default.",
            "Decision ledger: /ink audit lets you copy a plain summary of which automatic runs were bound, skipped or forgotten (never chat).",
            "First-run setup: Options > Privacy & About lets you replay the full new-player setup from the sealed letter anytime.",
        },
    },
    -- (1.0.1, the author 5 Dec: for players updating from 1.0.0 the letter opens
    -- by itself, short; the signature section carries a Sign button, so
    -- the separate signature question is not asked as well)
    ["1.0.1"] = {
        title = "What's new", sub = "Ink & Ember 1.0.1", noGuide = true,
        { head = "The short tale",
            "Two pages: every dungeon now has a short tale beside its book: the story on one page, and on the other the map walking along with it, the night's reckoning, the best finds and who was there.",
            "The reading stand: new tales wait on the stand in the Study. Point at a name for what your Companions book knows of them, click it for their figure.",
            "The next day: a small note says a dungeon's tale is ready to read.",
        },
        { head = "Your signature", sign = true,
            "Signed books: every book now ends with your signature. Draw your own with the mouse below; left blank, books are signed with your first name and initial.",
        },
        { head = "Smaller things",
            "The Journal: make a book quickly or with your AI, and delete one from its menu.",
            "Options: every note has its own switch on Notifications, the short tales have their own page, and everything for your own AI is together on AI & Copy.",
            "Easier reading: book text and notes come in Large and Larger.",
            "Maps: dungeons and the lands up to level 30 are drawn more clearly.",
        },
    },
    -- (1.0.0a, the author: the letter reads like a changelog, a section for each
    -- part of the study, every line with a word of its own up front:
    -- "Lead: the rest". Everything since 0.8.2.)
    ["1.0.0"] = {
        title = "What's new", sub = "Everything new since 0.8.2", tour = "1.0.0",
        -- (the author: every player reads the 1.0.0 letter once, a new player too,
        -- after the setup letter and the guide; and a mark left by the test
        -- builds does not count, so it has an edition of its own)
        everyone = true, edition = "1.0.0 release",
        { head = "A new name, one look",
            "Ink & Ember: RP Chronicler has a new name. Your books, runs, companions and settings are all kept. Open it with /ink.",
            "One look: every page, box and menu is written like the Journal, in dark ink on cream paper.",
            "This letter: after each update it says what's new, and Show me walks you to each new thing.",
        },
        { head = "Better books",
            "The built-in writer: chapters read like a book, with the party's own words after a wipe, errands told as errands and people who come and go.",
            "Books for friends: a shared book reads well to someone who wasn't there. The party is introduced at the start and the back cover names who had the big moment.",
            "Your road in the story: each step your character grows is a small moment of its own, with every tenth told on its own.",
            "Endings: books end on their last real moment, with a plain The End.",
            "Books by themselves: an adventure becomes a book when it ends. A dungeon asks once when you leave it.",
            "A thicker book: it opens in its cover's leather, and the stacks of pages show how far you've read.",
            "Titles: every book has a title of its own, with a capital on each main word.",
        },
        { head = "Your road and new companions",
            "Your road: every level up is kept, even when nothing records: where, when, who was there and what came right before. The Journal shows it step by step.",
            "Faces from the road: the people you travelled with lately, in their class colours, with Add or Not this one.",
            "Letters: someone you went through a whole dungeon with, or met on two evenings, leaves a letter on the Companions book.",
            "Party question: after a while in a party outside a dungeon, one question asks whether to write it down, with a real No.",
            "Your characters: each one keeps its own adventures and companions.",
        },
        { head = "The Journal and marked moments",
            "A calmer Journal: who was there, the moments you marked and what happened, with Read the book and Make the book on each run.",
            "The quill: mark a moment while you play. The book gives it its own scene, with a ribbon in the margin.",
            "Tell it richer: the adventure is ready to copy on one page, and the story you paste back is checked against what happened.",
        },
        { head = "The Library",
            "Find any book: shelves by place, by who was there or by date, a list of places and a search box.",
            "My own order: drag a book to where you like it, and it stays there.",
            "Unfinished books: each one waits on the bookcase as a scroll or a tied bundle that grows with it.",
            "Tidying: select several books to delete them at once.",
        },
        { head = "The map",
            "A truer road: the map keeps to the way you really walked, and fills the window, with drawers for the places and the party.",
            "Stars: a level up is a star on the map, yours in gold and a friend's in their class colour. Click one to open the book at that moment.",
            "Alliance pieces: Alliance players get their own chess pieces.",
            "Forever's dungeons: the nine new dungeons are drawn, and bosses say who brought them down.",
        },
        { head = "By the fire and in Options",
            "Reading by the fire: step away and your character settles into the armchair with the book. Word size, letters, glow and shade are yours to choose.",
            "The window: time of day and weather, Automatic or as you like them.",
            "Questions: they come as a small note with a real No, and Escape never means yes.",
            "New rows: Keep my road, Suggest new companions, the letter reminder and the party question, and the people you passed over with Bring back.",
        },
        { head = "Fixes",
            "Faster: logging in is quicker with a big Library.",
            "In its place: the book keeps its shape beside the map, the window fits your screen and the rain falls past the window again.",
            "Readable: the book button's menu, the titles on the spines and the number boxes in Options.",
        },
    },
}
-- 1.1.1 (its test build 1.1.1a): no letter of its own yet, so it shows
-- 1.1.0's to a player who never read it (one who skips 1.1.0, from 1.0.3);
-- the shared edition mark keeps it from showing twice to one who did
ns.WHATS_NEW["1.1.0"].edition = ns.WHATS_NEW["1.1.0"].edition or "1.1.0"
ns.WHATS_NEW["1.1.1"] = ns.WHATS_NEW["1.1.1"] or ns.WHATS_NEW["1.1.0"]

-- A version's lines, plain, section after section (the headings are
-- left out; `heads` = only the headings, for a short list). A version
-- can also be a plain list of lines, as before 1.0.
function ns.WhatsNewLines(v, heads)
    local e = ns.WHATS_NEW[v or ns.NewsVersion()]
    if type(e) ~= "table" then return nil end
    local out = {}
    for _, part in ipairs(e) do
        if type(part) ~= "table" then
            out[#out + 1] = part
        elseif heads then
            out[#out + 1] = part.head
        else
            for _, l in ipairs(part) do out[#out + 1] = l end
        end
    end
    return out
end

-- The number the news belongs to: a test build's letter leads to its
-- number ("1.0.0a" reads the news of "1.0.0")
function ns.NewsVersion(v)
    v = tostring(v or ns.VERSION or "")
    return v:match("^(%d+%.%d+%.?%d*)") or v
end

-- True while this account has not begun its chronicle and no character
-- signed an older setup letter (a fresh install: nothing is "new" to its
-- player). 1.1.0: the account's setupDone (Characters.lua) answers first.
function ns.FreshInstall()
    if not RetoldDB then return true end
    if ns.SetupDone() or RetoldDB.setupVersion then return false end
    for _, c in pairs(RetoldDB.chars or {}) do
        if type(c) == "table" and c.setupVersion then return false end
    end
    return true
end

-- The mark a version's letter leaves once read: its number, or its
-- `edition` when it has one (1.0.0: the marks of the test builds don't count)
function ns.NewsSeenKey(v)
    v = v or ns.NewsVersion()
    local e = ns.WHATS_NEW[v]
    return (type(e) == "table" and e.edition) or v
end

-- The version and its lines, while they wait to be shown; else nil
function ns.WhatsNewToShow()
    if not RetoldDB then return nil end
    local v = ns.NewsVersion()
    local lines = ns.WHATS_NEW[v]
    local key = ns.NewsSeenKey(v)
    if RetoldDB.newsSeen == key then return nil end
    -- a fresh install (setup not done yet) starts with nothing new to read
    -- (0.8.3: a new character of an existing player also skips it)
    -- (only a fresh install marks it read: a new character must not hide
    -- it from the account's other characters)
    -- (a letter for `everyone` waits until the setup is signed instead)
    -- (1.1.0: the setup is the account's: a new character of a player who
    -- began reads the news like the others)
    if not ns.SetupDone() then
        if ns.FreshInstall() and not (type(lines) == "table" and lines.everyone) then RetoldDB.newsSeen = key end
        return nil
    end
    if not lines then return nil end
    -- Players jumping from 1.0.1 or earlier also see the 1.0.2 highlights
    -- right below the 1.0.3 rename notice.
    local seen = RetoldDB.newsSeen
    local prev = seen and ns.NewsVersion(tostring(seen)) or nil
    if v == "1.0.3" and type(ns.WHATS_NEW["1.0.2"]) == "table" and prev and Parts(prev)
        and ns.CompareVersions(prev, "1.0.2") < 0 then
        local combined = { title = lines.title, sub = "Retold 1.0.3 (and 1.0.2)", noGuide = true, noteSay = lines.noteSay }
        for _, sec in ipairs(lines) do combined[#combined + 1] = sec end
        for i, sec in ipairs(ns.WHATS_NEW["1.0.2"]) do
            if type(sec) == "table" then
                local copy = { head = (i == 1 and "Also new since 1.0.1: " or "") .. tostring(sec.head or "") }
                for _, item in ipairs(sec) do copy[#copy + 1] = item end
                combined[#combined + 1] = copy
            end
        end
        return v, combined
    end
    return v, lines
end

function ns.MarkWhatsNewSeen()
    if RetoldDB then RetoldDB.newsSeen = ns.NewsSeenKey() end
end

-- 1.0: the author's note and the ideas ahead (Options > About > Dev note &
-- future updates, UI_News.lua: UI.ShowDevNote). Ideas, never dates.
-- The one switch: false keeps the author's note out of every place players
-- can see it (update letter foot, Options > About). Set true to bring it back.
ns.DEV_NOTE_ON = false
ns.DEV_NOTE = {
    title = "A note from the author", sub = "Dev note & future updates",
    { plain = true,
        "Retold was made to bring more immersion to our characters and adventures in WoW Forever, as the best moments in this game never show up on a character sheet. They are the third wipe on a boss when everyone is laughing too hard to pull, the rare drop at two in the morning, and the walk back after a long dungeon with friends. Those nights fade fast once you log off, so I built a shelf where those stories can live on as books you open by the fire.",
        "The addon watches your adventures quietly and writes them down the way they really happened: who stood beside you, what was said in party chat, and how things went right or sideways.",
        "Retold is built to grow alongside the players reading these pages. Beyond ongoing improvements to the built-in story writer and core functions, here are some ideas that might shape future updates:",
    },
    {
        "Story writer and core functions: steady improvements to the built-in story writer and the core tools that turn your runs into readable chapters.",
        "Hardcore mode: a dedicated mode for Hardcore characters, framing one-life journeys around the stakes of every pull.",
        "A voice that reads: your stories read aloud to you by the fire, as a narrator would tell them.",
        "Voices from the call: a trickier idea that might work out, capturing group voice chat, cleaning out the background chatter, and pulling the best lines spoken outside the game into your book.",
        "Raids: their own maps and emblems for each raid.",
        "Bound Together: friends who recorded the same group run can combine all of their books into one volume told from every perspective.",
        "Guild books: shared adventures set aside on a dedicated shelf as part of your guild's history.",
        "More languages: bringing books and pages to more languages so players can read their stories in their own words.",
        "Better story sharing: browsing books shared by other players and marking your favorites so the best-loved tales are easy to find.",
        "A study that feels like home: customizing your reading room and window view to match your character's race and faction.",
    },
    { head = "Your ideas are welcome.", plain = true,
        "If something feels rough, something is missing, or you have an idea for your study, drop it on the feedback page: github.com/azaxyno/Retold/issues",
        "Thanks for giving Retold a place in your adventures.",
    },
}
