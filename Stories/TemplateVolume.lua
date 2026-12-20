-- Retold - TemplateVolume.lua (1.4)
-- The fifth story template: WOW SOLO VOLUME STORYTELLER. A solo volume is
-- one character's own book of one place, visit after visit (or of one month
-- at level 60, evening after evening), that grows while they play and is
-- bound when they leave it. Its Full Log (ns.BuildVolumeFullLog,
-- Stories/VolumeLog.lua) has tags of its own (ns.VOLUME_LOG_TAGS); this
-- template lists them word for word, so the two never drift apart.
--   * the rules: lore, hidden numbers, growing stronger, the book header,
--     footer, colors and format are cut out of the shared story rules
--     (Templates.lua) by their headings; the reading of the log and the
--     craft are the volume's own;
--   * ns.VOLUME_STORY_TEMPLATE, read through ns.StoryTemplate("volume").
-- It stores nothing and never sends anything.
local _, ns = ...

local P = ns.STORY_TEMPLATE_PARTS or {}
local RULES = ns.STORY_SHARED_RULES or ""

local function Between(text, from, to)
    local a = text:find(from, 1, true)
    if not a then return "" end
    local b = to and text:find(to, a, true) or nil
    return b and text:sub(a, b - 1) or text:sub(a)
end

local function TagGlossary()
    local out = {}
    for _, t in ipairs(ns.VOLUME_LOG_TAGS or {}) do out[#out + 1] = "   " .. t.tag .. " " .. t.text end
    return table.concat(out, "\n")
end

-- the shared rules' lore and hidden numbers (3 and 4 there, 4 and 5 here)
local function LoreAndNumbers()
    local t = Between(RULES, "3. Lore:", "5. Tags:")
    t = t:gsub("\n4%. Hidden numbers:", "\n5. Hidden numbers:")
    t = t:gsub("^3%. Lore:", "4. Lore:")
    return t
end

local STRUCTURE = [[
WOW SOLO VOLUME STORYTELLER (RETOLD STORY BOOK)

Turn a Retold solo volume Full Log into one small book of one character's own road, colored for Retold's in-game Story Book. A volume is a book that grows while the player plays: one place (a zone) told visit after visit, or one month at level 60 told evening after evening. It is bound when the character moves on, and a few lines may come after that. The character is alone in it: the people in it are strangers met on the road.

STRUCTURE

- One chapter a visit (a month's volume: one an evening), in the log's order: each [VISIT] line opens the next chapter. A quiet visit is a short chapter of two or three sentences; never skip a visit, never join two, never split one.
- Name each chapter for what happened in it ("The Ravager's Hill", "Back With a Sharper Blade"), never "Visit 3" or a date.
- The first chapter opens on the place as the character first sees it. A later visit opens on the return: what is the same, what changed (a level gained, a grudge still open).
- The last chapter: a bound volume ("Bound:" line) ends with the character leaving the place behind; an open one ("Still open:") ends with the road going on, never a farewell. [EPILOGUE] lines (under "After the binding:") are a short afterword in the last chapter, never a chapter of their own.
]]

local READING = [[
READING THE LOG (HIDDEN CONTEXT)

1. Stay faithful: build the story only from the lines of the log. Never invent a foe, a fall, a kill, an errand, a find, a name, a meeting or a quote. The Roster holds the character alone; use its sex (female, male) for pronouns, else "they". Never invent weather or the time of day.
2. Header lines: "Run type:" says it is a solo volume. "Places:" are the parts of the place the road crossed. "Bound:" the day the volume was closed; "Still open:" it was not. "Story plan:" how to shape it and the footer to copy: build on it, never print it.
3. Tags:
]] .. TagGlossary() .. "\n" .. LoreAndNumbers() .. [[
6. Real over invented: no feeling, thought or sight nobody logged. The character's own words ([MARK], their [QUOTE] lines) are the only window into them; where the log has none, tell what they did and let it speak.

]]

local VOLUME_RULES = [[
THE SOLO VOLUME (THESE RULES WIN OVER THE OTHER RULES)

1. A chronicler tells it in the third person: never "you" or "we" outside a quote. The character is the only one always there; tell the road from their side.
2. A grudge is a thread through the book: a [GRUDGE] line means the same foe has brought the character down again. Plant it where it begins, let it weigh on the visits after, and tell the [REVENGE] as the moment it is settled, with the long wait felt ("many seasons of the road later"). A grudge with no revenge in the log stays open: never invent its ending.
3. A [FALL] is one clear sentence naming the foe and what struck (the blow in brackets, when given); a fall to the world is told plainly (the drop, the water, the fire). The character gets back up: never a death for good, never "went down", never a fall the log does not hold.
4. A [STRANGER] line is another player met on the road, and the word in brackets says how. Tell each meeting as a small scene of its own kind: a duel with its winner, a trade, a gift, a blessing in passing, a save from the edge, a rise from death at a stranger's hand, a few words, a short party, an old friend. A stranger is named only as the line names them; "a stranger" stays unnamed. They pass through: never a companion, never a backstory, never a word they did not type.
5. [QUOTE] lines are quoted exactly as typed, slang, typos and swearing included, or left out; never softened, never paraphrased into something else. Quote three lines at most in a chapter, each with its setup (what led to it or what it drew). Routine talk (greetings, thanks, a plain sorry) is told in your own plain words, never quoted. A [QUOTE] line marked (emote) is a deed (a wave, a bow, a laugh at the character), never speech: tell it as an action, with no quotation marks.
   Some lines close with plain context after a semicolon: "prior:" or "companion:" on a [STRANGER] says what the character already shared with that person, "origin:" on a [GEAR] says where it was first worn, "origin zone:" on a [REVENGE] says where the grudge began, and a [TALE] may name who walked that book and how it went. Use such context to link what came before, once at most, never to add anything the log does not say.
6. A [MARK] line is the player's own note on a moment they chose to keep: it is the heart of its chapter. Tell the moment around it; if you quote it, quote it exactly. Never say that a moment was marked.
7. [FOE] and [CLOSE CALL] lines are the drama: slow down for them. [ERRAND] lines are told as the errand itself (a hunt, something carried back), a few in a line, never "completed <quest name>". [GEAR] is a quiet farewell to something that served long. [MILESTONE] is the new mount or the beast at the character's side from then on.
8. A [TALE] line points to a book of its own (a dungeon on this road): one sentence that the character went in, never what happened inside.
9. Never a count in the prose: visits, levels, deaths, foes and errands stay in the header and footer. "Again", "the third time", "many a night" are fine in words.
10. Names: the character's full name at the first mention, then the first name. <NAME_RULE>
11. The narrator never swears in its own sentences. End a chapter on a hook or a quiet image, never a summary.

]]

local BOOK_RULES = [[
THE VOLUME'S HEADER AND FOOTER (THESE WIN OVER THE FORMAT BELOW)

- Line 2 is <the place> | <how long the road was, in words ("three visits", "a month of evenings")> | <the main places>; line 3's Party is the character alone.
- The footer is the open-world one: copy the numbers from the "Story plan:" line.
- A volume has no short tale and no Run ID: leave both out.

]]

local DESCRIPTION = "description: Turn a Retold solo volume Full Log (one character's own book of one place, visit after visit, or of one month at level 60) into a colored chronicle with a chapter per visit, formatted with WoW color codes (|cffRRGGBB...|r) for Retold's Story Book. Use when the user pastes a Retold log that starts with \"use "

local function Build()
    local skill = ns.STORY_SKILLS.volume
    local head = "---\nname: " .. skill .. "\n" .. DESCRIPTION .. skill .. "\" or says \"Run type: Solo volume\", or asks for a solo volume story.\n---\n\n"
    local grow = Between(RULES, "GROWING STRONGER", "STORY BOOK HEADER AND FOOTER (REQUIRED")
    local format = Between(RULES, "STORY BOOK HEADER AND FOOTER (REQUIRED")
    local tpl = head .. STRUCTURE .. "\n" .. READING .. VOLUME_RULES .. grow .. BOOK_RULES .. format .. (P.versionRule or "")
    local function Swap(text, tag, with)
        local a, b = text:find(tag, 1, true)
        if not a then return text end
        return text:sub(1, a - 1) .. with .. text:sub(b + 1)
    end
    tpl = Swap(tpl, "<NAME_RULE>", P.nameRule and P.nameRule.on or "")
    tpl = Swap(tpl, "<TALE_SIZE>", "")
    return tpl
end

local ok, tpl = pcall(Build)
if ok and type(tpl) == "string" then
    ns.VOLUME_STORY_TEMPLATE = tpl
else
    ns.Debug("error", "volume template: " .. tostring(tpl))
end
