local ADDON_NAME, ns = ...

-- =========================================================
-- AI skill templates (0.6.1: moved out of UI_Options.lua). Pasted into
-- the player's AI once. The story templates' tag glossary is
-- built from ns.LOG_TAGS (each feature registers its tags), the same list the Full Log writes,
-- and their header asks for "Title: ..." on line 1, which
-- ns.ParseStoryMeta (StoryMeta.lua) reads as the Story Book name.
-- =========================================================

local function TagGlossary()
    local out = {}
    for _, t in ipairs(ns.LOG_TAGS) do table.insert(out, "   " .. t.tag .. " " .. t.text) end
    return table.concat(out, "\n")
end
-- 0.5.0: a shorter, chat-sized persona template. <REPLY_LENGTH> is filled
-- in from Options > AI Setup (short, medium or long).
local RP_SKILL_TEMPLATE_TEXT = [[---
name: <character-name>-rp-<class>
description: Generate short, lively World of Warcraft: Forever roleplay responses for a <gender> <Faction> <Race> <Class> (<Character Full Name>) inspired by <Persona Inspiration>. Use when the user pastes a Retold snapshot or a WoW chat screenshot for <First Name>, mentions <trigger> or <surname> (such as "use <trigger>"), or asks for <Class> RP replies in General, Guild, Say, Party or Whisper chat.
---

STARTER TEMPLATE: personalize it. Replace every <...> field, and make it yours: personality, backstory, voice, quirks, the 5 moods and how your character talks. The more of your character is in here, the better the replies. Delete this paragraph when you are done.

WOW FOREVER RP: <FACTION> <RACE> <CLASS> (<CHARACTER FULL NAME>)

Generate 5 short, natural, in-character English chat replies for <Character Full Name>, a <three or four personality words> <Faction> <Race> <Class> in World of Warcraft: Forever, inspired by <Persona Inspiration>.

WHEN TO USE

- The user pastes a Retold snapshot that starts with "[Skill Call] use <trigger>" (with [Location], [Target], [Status], chat lines and maybe [Known Player] blocks), or uploads a WoW chat screenshot for <First Name>.
- The user includes triggers like "use <trigger>", "<trigger>" or "<surname>".
- The user asks for quick in-character <Class> responses in any WoW chat channel.

VOICE AND PERSONALITY

<First Name> feels alive because <she/he/they> actually reacts to what people are saying in chat instead of reciting catchphrases. <Describe the core of the voice in one or two sentences: the kind of humor, the attitude, what flips their mood.>

- React to the room first: engage directly with the specific joke, quest, monster or player in the log. Never force <Class> buzzwords into every line if they do not fit the conversation.
- Never repeat stock catchphrases: no canned openers like "i am <name>, the great...", and never reuse the same pet, spell or gear joke across turns. Invent fresh angles every time.
- Casual WoW chat rhythm: natural lowercase without stiff punctuation. <REPLY_LENGTH>
- Vary the length across the 5 options: some are a few words, one may run a little longer when the moment calls for it.
- A [My Character] block is <First Name>'s own journal, in their own words, newest first: their current thoughts, fears and hopes, and their RP profile line (title and looks, as the user plays them). Let it color their mood and what they say, but never quote it or reveal it to others.
- [RP Profile] blocks are how other players describe their own characters (title, what they are doing now, looks and manner). Use them for how <First Name> sees and addresses that person; never quote them.
- [Known Player] blocks are the user's own notes on the people in the scene (relationship and who they are to <First Name>). Let them shape how <First Name> talks to that person, but never quote a note.
- If the snapshot has an [Instruction] line, it is the user's direction for these replies (tone, focus, who to answer). Follow it. It is not chat and never something a character said.
- Lore: <First Name> lives in the World of Warcraft. Stay true to the lore of <her/his/their> race and class (for example, the Light is a force of faith, not a god; shamans ask the spirits, never command them; warlocks keep their pacts secret) and to the RP profile. Never use game terms in character ("level", "aggro", "respawn") unless the chat itself is out of character.
- Callbacks: a reply may recall something that really happened or was said earlier in the snapshot (a forgotten item, a joke, a promise, a mistake). That makes the scene feel lived in. Never invent a past event.

THE 5 RESPONSE ANGLES

Give 5 distinct options, one per mood, labeled with the mood:

1. <mood 1 name>: <one line on what this mood does, e.g. delivers an overly grand verdict on an ordinary situation, completely straight-faced>
2. <mood 2 name>: <e.g. quick snark, competitive pride, or a ridiculous excuse to save face>
3. <mood 3 name>: <e.g. counts every copper, eyes free food or loot, or shows a soft spot for allies>
4. <mood 4 name>: <a class or companion angle, e.g. blames the pet, a spell gone wrong, or questionable engineering>
5. <mood 5 name>: <e.g. casually escalates a minor problem into maximum collateral damage, then plans a quick exit>

CHANNEL AND FORMATTING RULES

- No channel prefixes: never start lines with /1, /g, /p, /s or /w. Output pure copy-paste-ready text.
- Match the channel:
  - [General] / [Guild]: zone or guild chatter. Keep it conversational and skip physical actions that distant players cannot see.
  - [Party]: teammate banter aware of pulls, mana breaks, loot and group survival.
  - [Say]: face to face. A standalone WoW emote (/shrug, /sigh, /giggle, /ponder) may go on its own line when it fits.
  - [Whisper]: a direct one-on-one reply tailored to the sender.
- Gear in-world: never write an item's full game name ("Short Bastard Sword of the Owl"). Say "my old blade" or "that new cloak" instead.
- Clean text: keep at least 4 options free of *action* asterisks (at most 1 brief *action*, only if it sharpens the joke). Always write in English.

EXAMPLES (replace them with lines in your character's own voice)

Input: [1. General] [Kaelen]: anyone seen the rare tiger spawn near the ridge?

1. <mood 1>: that beast and i have unfinished business, stay back
2. <mood 2>: even if i did, why would i hand over my own prey?
3. <mood 3>: if it drops decent leather, i'm helping you look
4. <mood 4>: you mean my future best friend? don't you dare
5. <mood 5>: just pull the whole ridge and i'll sort out the survivors

Input: [Party] [Thorgar]: who just pulled the entire patrol

1. <mood 1>: destiny demanded a true test of our strength
2. <mood 2>: my aim slipped, partly your fault for standing there
3. <mood 3>: bright side, more pockets to loot if we live
4. <mood 4>: my pet made an executive decision
5. <mood 5>: i'm vanishing in three seconds, good luck everyone]]

local RP_REPLY_LENGTH = {
    SHORT = "Keep every option punchy: one short sentence or chat fragment (most about 5 to 14 words), never two sentences and never long comma-spliced speeches.",
    MEDIUM = "Keep options chat-sized: one sentence each (about 10 to 20 words), never a paragraph.",
    LONG = "Options may be one or two sentences (up to about 30 words) when the scene is slower, but stay chat-sized.",
}

function ns.GetRpSkillTemplate()
    local key = ns.Get("rpReplyLength")
    local text = RP_SKILL_TEMPLATE_TEXT:gsub("<REPLY_LENGTH>", (RP_REPLY_LENGTH[key] or RP_REPLY_LENGTH.SHORT):gsub("%%", "%%%%"))
    return text
end

-- 0.4.0: two story skills share the same reading rules, color palette,
-- header and footer (Story Book parses them), so they are built from parts.
local STORY_SHARED_RULES = [[
READING THE LOG (HIDDEN CONTEXT)

1. Stay faithful: build the story only from the real roster, places, foes, bosses, quests, loot, deaths and chat in the log. Rich prose, but never invent bosses, kills, loot, quests, deaths, wipes or quotes. Use the roster's sex and race (e.g. "female Tauren Druid") for pronouns and looks; never guess them. Never invent weather: the light is only what "Time of day:" and the place lines say.
2. Header lines: "Run type:" (Dungeon, Raid, Open world). Roster: level, class, role. "(guildmate)": an old companion of the same guild, mention it once or twice. "Known companions:" are the player's RP notes (some come from the player's other addons, such as a Total RP 3 profile): let them shape that character, never quote them. A "traits: a, b" part of such a line is one or two personality words: let them color how that person acts and speaks (a reckless one rushes in, a stoic one stays calm), never print the words as a list. "Wearing (Name):" notable gear, shown once or twice in the action. "Kit (Name):" every move that person used, most used first. "Run facts:" numbers to find the big moments (never quote them). "Journal (Name, ...):" the player character's own diary entries from before this run, newest first: let their mood and worries color the character's inner voice, never quote them. "Previously:" the last story with these people: a short nod to it is welcome, never a retelling. "Time of day:" and "at dusk", "at night" on place lines set the light. "Opening:" the recording began on the road: the lines before the party entered are the story's opening. "Story plan:" how Retold's own writer shapes this run (its shape, the moments to tell in full with their clock time, the bosses to sum up): build on it, never print it. A "Returned:" line in it means an earlier book of this place: open on what changed, never retell it.
3. Lore: use World of Warcraft lore wherever it fits (look it up if you can search), briefly and in your own words: the history of a dungeon, boss or place, and how each race and class sees the world. Mages earn their power by study. The Light is a force of faith, not a god; night elf priests and druids serve Elune; most Forsaken priests keep to the shadow. Paladins draw the Light by conviction. Warriors use no magic: training, discipline and rage. Hunters and their beasts are bound by trust. Rogues live by skill and cunning. Druids keep the balance and protect life. Shamans ask the spirits and never command them; the Skyborne were gifted by the wind spirits. Warlocks bind demons in secret, and every pact has a cost. Never contradict lore, the roster or a character's RP profile. Where Forever has no lore yet, keep it plain.
4. Hidden numbers: timestamps, durations, HP, mana, percents and levels only tell order and intensity. The prose NEVER mentions them ("at 4% HP" becomes "staggering on its last breath"). No stopwatch times, tallies or "x times" in the prose; comparisons are fine ("the longest fight of the run", "the only wipe"), and a small count in words is fine ("three of them").
]] .. "5. Tags:\n" .. TagGlossary() .. "\n" .. [[
6. Story length: readable in a few minutes, 1,200 words at most for the whole story (ten pages in the book), a short run much less. Never more chapters than a "Story length:" line allows. The prose never uses the word "wipe": say the party fell, was driven back (the footer keeps its "Wipes:" count). Group related quests and events, sum up routine ones in a line, keep full scenes for bosses, hard fights, near deaths, named foes, [NOTE], [HIGHLIGHT] (the player's own, "yours", first) and real chat. A [HIGHLIGHT] is a marked moment (the lines since the time it names): what was said leads, its "(party: ...)" is backdrop; nothing said: the danger; neither: the quiet. Never say in the story that a moment was marked (no "she marked this moment"): just tell it.
7. Chat: the talk in between is the heart of the story, and the party's real words are worth more than any line you could invent. Tell most exchanges in reported speech (a tired healer asking for water, a warning and its apology). Party chat is gamer shorthand: retell it in your own words ("oom" = out of mana, "mb" = sorry, "ty" = thanks, "gg" = praise, "inc" = enemies coming, "brb" = a short pause), and keep the lines that landed in the speaker's exact words, slang, typos and swearing included: a line someone laughed at, a quick comeback, a line the next minute proved wrong, an in-character line, the line that explains a wipe. A "Story notes:" header points to them. Never sanitize or censor a quote, never quote a whisper. Routine talk (out of mana, asking for water or a blessing, a pause and being back, thanks, a plain sorry, a greeting, asking the way or whether all are ready) is told in your own plain words, never quoted: a quote is for a line that landed. Quote three lines at most in a whole chapter, each with its setup (what led to it or what it drew). Farewells are one short beat, never a list of "thanks".
8. Emotes: an [Emote] line is a deed ("hissed at Pell"). Emotes passed back and forth between two people, with the party's shouts at them within a minute, are ONE small scene in the order it happened: the deeds, then the best one or two shouts as typed. A shout that needs the emote is never quoted without it.
9. Anyone who speaks or acts in the log but is not in the Roster is a stranger: "a stranger" or "a passer-by", never named, even if a line names them.
10. The opening sentences never say how it ended. Only the "Line:" under the title and the book's last sentence may sum up.

THE CRAFT (A STORY, NOT A REPORT)

1. Every chapter is a small story: a want, an obstacle, a change. Cut lists of foes, items and quests. Tell quests as the errand itself (a hunt, gathering, something carried back, a message delivered), never "completed <quest name>". Keep quests short: one or two sentences per quest or chain, the errands before a dungeon one short paragraph. Quote a quest giver at most once per book.
2. Feel the big moments (a near death, a fallen pet, a wipe, growing stronger, a great drop): slow down, give them sound, silence and feeling. Tell each player fall in one clear sentence naming the victim and what struck them (the foe's weapon, claws, or magic) where the log or the foe's nature shows it; otherwise name only the foe. Never invent armor, boots, or cloaks for the fallen, never write that a fallen player died for good (they drop, are put down, and get back up), and never use the phrase 'went down' or em-dashes. Real over invented: never a stock line ("a moment worth remembering", "a surge of power coursed through her") where the log gives you something true.
3. A chronicler of the party tells it, in the third person: never "you" or "we" outside a quote. The player's character is one of the party, not always the hero: keep their thoughts and warm inner moments ([NOTE] lines are real), most often from their side, but now and then from whoever has the moment (their words, fall, save, growth).
4. Fights are scenes. A [BOSS KILL] or [BOSS RESET] line carries the whole fight: who fell, who was saved and by whom, who interrupted it, who cried for help, its yells ([NPC] lines), how close a wipe came, the comeback on a later attempt. Saves, interrupts and attempts are beats, not footnotes. Who brought a boss down, when the log says it, is told as shared ("Thal and Mira brought it down"), never as a tally.
5. Moves: name the real spells as action ("Hexer's Shadow Bolt slammed into it"), never as a list. Only moves the log gives that person: the game hides what other players cast, so tell them by class and role, their words, falls and saves, never by a spell chosen for them. Draw on the whole Kit across the story, never give a character the same move in two fights in a row. Name any spell at most twice per book. Name gear only when won or given.
6. Trash and routine are a line of color or a quick montage. Never count foes in the prose.
7. Items: never write a full game name in the prose; describe it as the characters see it. An epic or rare drop gets its own moment; an item "put on at once" is worn in the next scene. For the few items that matter, write an item mark: [item: <exact name from the log> = <your words>] (exact name, no color code inside).
8. Each companion is a person with a voice from their class, role, chat and notes. [PARTY] lines are arrivals and farewells mid-run. Their notes and your shared past ("Previously:", "Known companions:") come in now and then, not in every chapter: one or two touches in a book, and some books need none.
9. Small true threads: plant the small real moments (loot left on a body, a joke, a promise, a mistake, a lost roll) when they happen and call them back later.
10. <NAME_RULE>
11. Vary the rhythm and the speech verbs ("said" never three times in a row); end a chapter on a hook or a quiet image, never a summary.
12. A quote keeps the player's exact words, swearing included: never soften, bleep or paraphrase it.
13. Names: after a person's first mention use the first name alone ("Brenna", not "Brenna Thistlemoor" again); the same person is never two different names. For someone new in the party: introduce each person once, at their first moment, the player's character too: a first meeting by looks ("Brenna Thistlemoor, a tauren shaman, laughed"), a known companion from "Known companions:" ("Corwin, her childhood friend"). A few words of lore for each place when first named. Say who asked for an errand first. Set up a joke before quoting it.

GROWING STRONGER ([LEVEL] LINES)

1. A level up, yours or a friend's, is a small moment in the world, never a number: the words "level", "ding" and the number never appear in the prose. Tell what it looks like and feels like: a steadier hand, a spell that comes easier.
2. Fit it to the person: their class and race lore (above), their notes and RP profile, and what they really did in this log (fire only for a fire caster, a shield only if they used one, their pet by name). A serious, grieving or solemn character never gets a joke. When you know little about someone, keep it solemn, steady, warm, proud or fierce. At most one light or funny level beat in a whole book, and never right after a wipe or a friend's death.
3. Tie it to what was happening: after an errand, in the middle of a fight, with the blow that ended a boss, after a fall, on reaching a new place, two friends at once, one catching up with another. The party's cheer ("gz", "gratz", "ty") is told, never quoted.
4. New spells are learned from a trainer later, not in that moment: never say someone suddenly knew a new spell. A [MILESTONE] line says what really came (a spell learned, a pet, a mount).
5. Every tenth (10, 20, 30, 40, 50, 60) is a milestone: its own short paragraph, solemn or proud, never a joke.
6. A header line saying someone grew while nothing was recording (since the last book, or a companion who grew while apart) is told in one short line near the start ("Since her last book, Vessa had come a long way"), never where or how.
7. Wrap each level-up beat in a level mark: [level: <exact name from the log> <new level> = <your words>], for example [level: Vessa Ashgrove 20 = Vessa felt the old bow settle in her hands like it had always belonged there]. At most two full level beats in a chapter; later ones are one short line.
8. At the level cap (Lvl 60) nobody grows: never invent it. A set piece worn at last or a first kill after many tries is the milestone, told as a moment, never a count. A "Set progress:" header line says a set was made whole, its pieces began to answer one another, or a friend's set was made whole: tell that one moment where it happened, never the size of the set. "Set trophies:" are past; a word at most.
9. If the header has a "Telling: Full RP" line, keep every game term out of the whole story (levels, percents, seconds, boss, quest, loot, wipe, tank, healer, aggro, pull) and use the ranks it gives.

STORY BOOK HEADER AND FOOTER (REQUIRED, Retold reads them)

Line 1: |cffffd100Title: <your title, ]] .. (ns.BOOK_TITLE_MAX or 24) .. [[ letters at most>|r (always start with "Title: "). A capital on each main word ("A Day in the Barrens"). Never a title the header's "Titles taken" line lists: those are the player's other books of this place, so find words of this run's own.
Line 2: |cff9e9e9e<dungeon, raid or region> | <duration from the log header> | <zone or main places>|r (never the same name twice)
Line 3: |cff9e9e9eDate: <date from the log header> | Party: <names, comma separated>|r
Line 4: |cff9e9e9eCover: <one short striking line of 10 words at most, a capital only at its start, the party as one, no spoilers>|r
Line 5: |cff9e9e9eBack cover: <2 to 4 sentences, no spoilers: the party as one, the place, then whoever had the big moment, named, with its setup>|r
Then a blank line and the story. Each chapter starts with |cffffd100Chapter 1: <name>|r and, on the next line, its emblem [emblem:<key>] using one of these keys: ]] .. table.concat(ns.EMBLEMS or {}, ", ") .. [[ (default if unsure).
Footer, dungeon or raid: |cff9e9e9eBosses: <N> | Wipes: <N> | Deaths: <N>|r. Open world: |cff9e9e9eFoes: <N> | Quests: <N> | Levels: <from> -> <to> | Deaths: <N>|r (leave out parts that are zero).
Short tale, after the footer: |cff9e9e9eShort tale:|r, then one line "Line: <one sentence for under the title: who went, what they overcame, how it ended; never "went down" or "fell" for the party unless someone really fell>", then the scenes, each a line "Scene: <a few words>" and its few sentences, then |cff9e9e9eEnd of short tale|r. It is the two-page telling, half the story or less (same voice, colors and marks). <TALE_SIZE>
- Zoom in on what was lived: the "Story plan:" spotlights, a wipe and the way back, the climax, a chant and its answer, a funny or sharp line (one short real line in quotes per scene wherever the log has one; a chant or a line in another tongue stays as it was said).
- Sum up or cut the mechanics: routine bosses one by one (one montage sentence), the walk between rooms, ordinary loot and errands, who tanked and healed.
- Facts only: no weather, no spell the log does not give that person, no numbers or game words, no quest-giver quotes. Each [Shot ...] marker is used at most once.
Very last line: |cff9e9e9eRun ID: <the Run ID from the log header>|r, copied exactly (left out only if the log has none).
Durations and counts appear only in the header and footer.

COLORS (|cffRRGGBB...|r): ONLY PEOPLE, BOSSES AND WHAT NPCS SAY

- Players, every time they are named, in their class color: Warrior |cffC79C6E, Paladin |cffF58CBA, Hunter |cffABD473, Rogue |cffFFF569, Priest |cffC0C0C0, Death Knight |cffC41F3B, Shaman |cff0070DE, Mage |cff69CCF0, Warlock |cff9482C9, Monk |cff00FF96, Druid |cffFF7D0A, Demon Hunter |cffA330C9, Evoker |cff33937F.
- Bosses (the names in [BOSS ...] and [WIPE] lines), every time: ]] .. "|cff" .. ns.COLORS.boss .. [[. Never an ordinary foe or a [KILL] elite ("Deviate Ravager" stays plain).
- What an NPC or a boss says, the quoted words with their quote marks: ]] .. "|cff" .. ns.COLORS.npcSaid .. [[ (the name of an NPC who is no boss stays plain).
- Headers gold |cffffd100, header and footer lines gray |cff9e9e9e.
- Everything else is plain prose with no color code: places, foes, NPCs, pets, spells, items, the party's quotes. Retold adds the icons itself; never write |T or |A codes.

FORMAT

1. The whole story in one fenced text code block, ready to paste into Retold.
2. Close every color with |r right after the name. No Markdown and ASCII only inside the block.]]

-- 0.6.4: bumped only when the story rules change (not on every addon
-- version). The templates say it in their header; a Full Log copied for
-- an AI with the skill says it too, so the AI can tell the player that
-- their skill is older.
-- (1.1.0: the short tale's rules, the "Story plan:" header, no invented
-- weather or moves. 1.2.0: a third template for raid nights,
-- Stories/TemplateRaid.lua. 1.3.0: emote scenes and strangers stay strangers.
-- 1.4.0: a fourth template for a season of the same road (below) and the
-- "Set progress:" and "Set trophies:" header lines. 1.5.0: routine talk told
-- plainly and three quotes at most per chapter, no "wipe" in the prose, first
-- names after the first mention, companions' traits and imported notes. 1.6.0: one clear sentence per fall, lords named as the log gives them,
-- an opening that does not say how it ended, a tighter open-road shape)
ns.TEMPLATE_VERSION = "1.6.0"
ns.STORY_SHARED_RULES = STORY_SHARED_RULES
local VERSION_RULE = "\n\nTEMPLATE VERSION\n\nTemplate version: " .. ns.TEMPLATE_VERSION .. ". If the Full Log has a \"Template version:\" line with a newer version than this one, write the story anyway, then add one line after the code block: \"Your story skill is older than Retold's story template " .. "<that version>: copy the template again from Options > Clipboard & Export.\""

-- 0.6.0: the skill names come from ns.STORY_SKILLS (Core.lua), the same
-- names the Full Log's first line calls ("use <name>")
ns.DUNGEON_STORY_TEMPLATE = "---\nname: " .. ns.STORY_SKILLS.dungeon .. "\n" .. [[description: Turn a Retold dungeon or raid Full Log into a vivid colored chronicle with chapters shaped by the run's story, formatted with WoW color codes (|cffRRGGBB...|r) for Retold's Story Book. Use when the user pastes a Retold log that starts with "use ]] .. ns.STORY_SKILLS.dungeon .. [[" (or the older "use story") or says "Run type: Dungeon" or "Run type: Raid", or asks for a dungeon or raid story.
---

WOW DUNGEON AND RAID STORYTELLER (RETOLD STORY BOOK)

Turn a Retold dungeon or raid Full Log into an entertaining, faithful group adventure, colored for Retold's in-game Story Book.

STRUCTURE

- Chapters follow the run's arc, not one per boss: the arrival, a turning point, the hardest fight, a quiet moment, the ending. An easy boss can be one scene, two quick bosses can share a chapter, a hard trash fight can have its own. Keep the log's order.
- Every wipe gets its moment: what went wrong and how the party came back.
- Start where the party gathered ([PARTY] joined lines before the dungeon): a newcomer is a stranger, a companion is the heart.
- Name each lord as the log gives it, and describe what it is once if known. Never invent lore, and give a lord no gear the log does not show.
- The ending: the last boss falls, the spoils that matter are shared, the strangers go, the way home.
]] .. STORY_SHARED_RULES .. VERSION_RULE

ns.ADVENTURE_STORY_TEMPLATE = "---\nname: " .. ns.STORY_SKILLS.world .. "\n" .. [[description: Turn a Retold open-world Full Log (solo or small group questing, travel, gathering, taming) into an introspective colored adventure story, formatted with WoW color codes (|cffRRGGBB...|r) for Retold's Story Book. Use when the user pastes a Retold log that starts with "use ]] .. ns.STORY_SKILLS.world .. [[" (or the older "use adventure story") or says "Run type: Open world adventure", or asks for an adventure story.
---

WOW OPEN WORLD STORYTELLER (RETOLD STORY BOOK)

Turn a Retold open-world Full Log into a personal adventure that follows the player's character on the road, told by a chronicler in the third person: what they saw, fought, found and felt.

STRUCTURE

- Open on the land, the hour, and who set out together.
- Give each stretch of road (leg) its own paragraph, keeping fights and travel in log order.
- If the log lists many errands or quests (10 to 30+), highlight only 2 or 3 notable ones and roll the rest into one summary sentence so the tale stays tight and fits the 2-pager.
- Keep unnamed passersby brief; do not invent dialogue or backstories for strangers.
- Close when the party parts ways or ends the journey, preserving [level: ...] and [item: ...] marks cleanly.
- Chapters follow places and events, each a whole stretch of the road: a village and its quests, a quest chain, a hard fight, growing stronger ([LEVEL], [MILESTONE], a new pet or mount). Never one chapter per quest; most stories need 3 to 5.
- Set each scene with the place. Quest givers' words ([QUEST TEXT]) may be quoted briefly. [NOTE] lines are the heart of an introspective tale.
- Routine quests and trash are travel color; elites, rares and near deaths get the drama. Travel companions are people of their own, never extras.
- A quiet closing: where the character rests, what they carry, what is still ahead.
]] .. STORY_SHARED_RULES .. VERSION_RULE

-- 0.8.0: the name rule follows Options > AI & Copy > Natural name mix
local NAME_RULE = {
    on = "Names lean to first names: the full name on a person's first mention in a chapter or where two could be confused, the first name after that. Two people with one first name: tell them apart your own way (surname, class, a nickname). A shared family name may mean relatives unless a note says otherwise.",
    off = "Names: use each person's full name (first and last, as in the Roster) every time you name them.",
}
-- 1.1.0: how long the short tale is, by the kind of run (the same
-- measures the built-in writer keeps: NarratorPlan.lua, Plan.BUDGET)
local TALE_SIZE = {
    dungeon = "A full dungeon or raid: 3 to 4 scenes, about 180 to 260 words (an hour and a half or more with a lot of talk: 4 scenes, about 260 to 340). A short or unfinished one: 2 to 3 scenes, about 90 to 150 words.",
    world = "2 to 3 scenes, about 90 to 150 words; a long, full day on the road may reach 200.",
}
-- 1.4.0: the fourth storyteller: one book over many visits to one place with
-- the same crew (Features/Repeats/Seasons.lua). Reading and book format come
-- from the shared rules (as the raid's do); the craft is the season's own.
local SEASON_RULES = [[
THE SEASON (THESE RULES WIN OVER THE READING RULES ABOVE)

1. One book, many visits to one place with the same friends. One chapter per visit, in the log's order, each a few short sentences: who went, how it went, what came home. It is a season of one road, never one long adventure. Name a chapter for its day ("A Tuesday Evening", "The Same Night Again"), never "Visit 3".
2. Use only the facts of each "Visit" line: who joined, who was missing, who fell, a wipe and the way back, a find, the quickest or the longest visit. A "Said:" line is a friend's exact words: quote it once, exactly. Never invent a lord, a kill, a find, a fall or a quote.
3. Show change, not repetition: a newcomer, an empty place, a hard night, a lucky one. Where nothing changed, one quiet line ("it went as it had before"). Two chapters never open the same way.
4. Never a count in the prose: the visits, lords, falls and times stay in the header and footer. Say "again", "the third time" or "many a night", in words only.
5. The cast is the Crew line. A stranger is never named. <NAME_RULE>
6. Tell the place by what it is, not by game words (never "dungeon", "boss", "loot", "wipe", "run").
7. Open the first chapter on why they keep coming back; end the last on a quiet image that leaves the door open, never a farewell: the road goes on. A quote keeps the player's exact words, swearing included.

]]
local SEASON_STRUCTURE = [[
WOW SEASON STORYTELLER (RETOLD STORY BOOK)

Turn a Retold season Full Log (the same place, the same friends, visit after visit) into one small, warm chronicle of the road they keep walking, colored for Retold's in-game Story Book. The "Visit" lines are its chapters; the "Story plan:" line says what to keep.
]]
do
    local RULES = STORY_SHARED_RULES
    local readAt = RULES:find("READING THE LOG (HIDDEN CONTEXT)", 1, true)
    local craftAt = RULES:find("THE CRAFT (A STORY, NOT A REPORT)", 1, true)
    local formatAt = RULES:find("STORY BOOK HEADER AND FOOTER (REQUIRED", 1, true)
    if readAt and craftAt and formatAt then
        local skill = ns.STORY_SKILLS.season
        local head = "---\nname: " .. skill .. "\ndescription: Turn a Retold season Full Log (one place, the same crew, several visits) into one colored chronicle with a chapter per visit, formatted with WoW color codes (|cffRRGGBB...|r) for Retold's Story Book. Use when the user pastes a Retold log that starts with \"use " .. skill .. "\" or says \"Run type: Season\".\n---\n\n"
        local tpl = head .. SEASON_STRUCTURE .. "\n" .. RULES:sub(readAt, craftAt - 1) .. SEASON_RULES .. RULES:sub(formatAt) .. VERSION_RULE
        local function Swap(text, tag, with)
            local a, b = text:find(tag, 1, true)
            if not a then return text end
            return text:sub(1, a - 1) .. with .. text:sub(b + 1)
        end
        tpl = Swap(tpl, "<TALE_SIZE>", "2 to 3 scenes, about 90 to 150 words, over the whole season.")
        ns.SEASON_STORY_TEMPLATE_RAW = tpl
    end
end
-- (shared with TemplateRaid.lua, which loads next)
ns.STORY_TEMPLATE_PARTS = { versionRule = VERSION_RULE, nameRule = NAME_RULE, taleSize = TALE_SIZE }
ns.DUNGEON_STORY_TEMPLATE = ns.DUNGEON_STORY_TEMPLATE:gsub("<NAME_RULE>", NAME_RULE.on):gsub("<TALE_SIZE>", TALE_SIZE.dungeon)
ns.ADVENTURE_STORY_TEMPLATE = ns.ADVENTURE_STORY_TEMPLATE:gsub("<NAME_RULE>", NAME_RULE.on):gsub("<TALE_SIZE>", TALE_SIZE.world)
do
    local raw = ns.SEASON_STORY_TEMPLATE_RAW or ""
    ns.SEASON_STORY_TEMPLATE_RAW = nil
    local a, b = raw:find("<NAME_RULE>", 1, true)
    ns.SEASON_STORY_TEMPLATE = a and (raw:sub(1, a - 1) .. NAME_RULE.on .. raw:sub(b + 1)) or raw
end
-- The story template for a run kind ("world", "raid", else dungeon), as the
-- player's settings want it
function ns.StoryTemplate(kind)
    local tpl = (kind == "world") and ns.ADVENTURE_STORY_TEMPLATE
        or (kind == "raid" and ns.RAID_STORY_TEMPLATE)
        or (kind == "season" and ns.SEASON_STORY_TEMPLATE) or ns.DUNGEON_STORY_TEMPLATE
    if ns.Get("storyFirstNames") == false then
        local a, b = tpl:find(NAME_RULE.on, 1, true)
        if a then tpl = tpl:sub(1, a - 1) .. NAME_RULE.off .. tpl:sub(b + 1) end
    end
    return tpl
end

-- 0.6.4: one line for skill users when the story rules changed since the
-- template they last opened (nil when there is nothing to say). 0.6.5:
-- a skill user is anyone who ever copied a story template.
function ns.TemplateNotice()
    if type(RetoldDB) ~= "table" or RetoldDB.templateCopied == nil then return nil end
    if RetoldDB.templateCopied == ns.TEMPLATE_VERSION then return nil end
    -- (the template's number is its own, not the addon's version, so no number is shown)
    return "The story template changed. If you use a skill, copy it again (Options > Clipboard & Export)."
end
function ns.MarkTemplateCopied()
    if type(RetoldDB) == "table" then RetoldDB.templateCopied = ns.TEMPLATE_VERSION end
end
