<p align="center"><img src="retold-logo.png" width="200" alt="Retold logo"></p>

<h1 align="center">Retold: the full guide</h1>

<p align="center"><b>Your adventures with friends, bound as books.</b></p>

<p align="center"><a href="https://www.curseforge.com/wow/addons/rpchronicler"><b>Download Retold on CurseForge</b></a></p>

Retold remembers your adventures the way you lived them: who was there, what was said, why the wipe happened. It tells them back as illustrated books, with your party's figures and chapter emblems, that you read by the fire at home and share with the friends who were there.

It is a free addon for World of Warcraft: Forever. It never sends chat and never goes online.

**What it does:**

- **Every adventure becomes a book.** Dungeons record by themselves, and so do longer outings with your party; other open-world adventures record when you start them. When a recording ends and it has something in it, Retold writes its book and puts it on your shelf, with no setup. A quiet one waits in the Journal, and you can make its book any time.
- **Told from what really happened.** The party's own words where they were said, the talk after a wipe that explains it, the jokes that kept coming back, the loot someone forgot. Nothing is invented and nothing is canned.
- **Mark the moments that matter.** Click the small quill on screen when something happens and the book gives that moment its own scene, with a ribbon in the margin. The big moments (a boss, a fall, a level, a burst of laughter) mark themselves.
- **A book you read in game.** Pages that turn like paper, your party standing in the story's scene, a painted emblem on every chapter, bosses you can point at, and the map of the way you went.
- **Share it with the friends who were there.** Send a book to a friend who has Retold, or give anyone a share code. `StoryViewer.html` shows your stories with your screenshots in a browser.
- **Companions that remember.** The people you play with, where you met and what you went through together, kept with your own notes.
- **Tell it richer with your own AI (optional).** Give the same adventure to your own AI chat with Retold's ready-made story templates, paste the answer back, and your book is rewritten as a richer, fuller telling. It only works from what really happened.
- **RP replies (optional).** For roleplayers: the Copy page copies the scene for your own AI and character skill, and you paste the reply yourself.
- **Private by design.** Everything stays on your PC, and `/retold wipe` deletes it all.

**A note from the author.** Retold writes your books by itself, with no AI. If you want to, you can hand the same adventure to your own AI, with our story templates built for it, and your book becomes a richer telling of it. I think of the AI as a better pen, not a writer: it only works with what really happened, the places, the fights and the words you and your friends really said. It doesn't play your character, talk to anyone for you, or replace the night you had. It just remembers it better.

<p align="center"><img src="the-study.jpg" width="640" alt="The study at night: a tall bookcase with books, a round table with an open ledger, a quill in an inkwell and a small book, an arched window onto a village, and a fireplace"><br><i>The study, where <code>/retold</code> opens</i></p>

<p align="center"><img src="story-book-open.png" width="640" alt="A story open in the in-game book: the party and title page on the left, the first chapter on the right"><br><i>A book open in the study</i></p>

- **Version:** 1.0.4a test build (interface `16001`, WoW: Forever)
- **Saved variables:** `RetoldDB` (account-wide, on your PC only)
- **License:** GPL-3.0 for the code, All Rights Reserved for the artwork

**Contents:** [Quick start](#quick-start) | [Requirements](#requirements) | [The study](#the-study) | [Character skill](#the-character-skill) | [Companions](#companions) | [Slice tabs](#slice-tabs) | [Adventures](#adventures-recording-runs) | [Library](#the-library) | [Sharing](#sharing-a-story) | [Screenshots and export](#screenshots-and-export) | [Privacy](#privacy) | [Commands](#slash-commands) | [Keybinds](#keybindings) | [Bugs](#reporting-bugs) | [Install](#installation)

---

## Why Retold

- **The talk is the story.** What brings a night back is not the kill count but what was said around it: why the wipe happened, who forgot to learn what, the line that made everyone laugh. Retold keeps those words where they happened.
- **No setup.** One yes at the end of an adventure and the book is written. Nothing to paste, nothing to learn.
- **Made for skimming and for sharing.** Flip through the moments, the quotes and who was there, then send the book to the friends who were with you.
- **Yours alone.** Nothing is ever written to other players, and nothing leaves your PC unless you share a book with a friend.

---

## Quick start

1. **Install** the addon (see [Installation](#installation)) and log in. A sealed **letter** arrives once. Click its wax seal to open it, tick whether dungeons ask to record, screenshots and where the book button sits, then click **Sign with the quill**. Change any of it later in **Options**. The first time you sign, the study opens and a short **guide** shows you around with an example book (see [Your first visit](#your-first-visit)).
2. Type `/retold`. The window is a painted **study**. Your books stand on the **bookcase** (the Library), and the things in the room open the rest: the open **ledger** on the table is the **Journal** (your recordings), the small book next to it is **Companions**, the **brass key** on the post is **Options** and the **scroll** by the bookcase imports a story. The **quill** in the inkwell starts and ends a recording. Point at one: it catches the light and shows what it does. See [The study](#the-study).
3. **Play with your friends.** Dungeons and longer party outings record by themselves; for another open-world adventure, click the quill. Talk, fight, wipe, laugh: it all goes into the run.
4. **Get the book.** When the recording ends, a run with something in it becomes a book on your shelf by itself; a quiet one waits in the Journal under **Not bound**, and you can make its book from there. Click the book on the bookcase to read it, and share it with the friends who were there.
5. **Optional: RP replies.** For roleplayers, the **Copy** page copies the scene for your own AI and character skill (see [The character skill](#the-character-skill)); you paste the reply into chat yourself. Turn on **Options > AI & Copy > Ctrl+C copies the scene** to copy with one `Ctrl+C` from anywhere.

<details>
<summary><b>What a snapshot looks like</b></summary>

```
[Skill Call] use aloria
[Location] The Barrens - Crossroads
[Direct] [Whisper] Thrallgar: you look lost, need a hand with those raptors?
[Target] Thrallgar - Lvl 14 Orc Warrior [Friendly] [100%]
[Party] Aloria (Hunter) [DPS], Thrallgar (Warrior) [Tank]
[Status] Lvl 14 Hunter | 82% HP | [Out of Combat] | Pet: Snips (Crab) [Content]
[My Character: Aloria Sunwhisper] their journal, in their own words, newest first
Yesterday: Thrallgar still owes me five silver. I won't ask. I'll just look at him until he pays.
[Known Player: Thrallgar]
Relationship: friendly rival, teasing
Who they are: loud orc warrior, owes me 5 silver. We cleared Wailing Caverns together and he pulled every patrol.
```

The `[My Character]` block holds the newest entries of your character's journal (see [My character](#my-character)). The `[Known Player]` block is added because Thrallgar is a saved companion with your notes (see [Companions](#companions)).

</details>

<details>
<summary><b>Example: from snapshot to replies</b></summary>

You press `Ctrl+C` in party chat and paste this into your AI:

```
[Skill Call] use aloria
[Location] Elwynn Forest - Northshire Valley
[Party] Thorgar: who just pulled the entire patrol
[Status] Lvl 6 Hunter | 64% HP | [In Combat] | Pet: Snips (Crab)
```

The skill answers with five options, one per mood, ready to paste into `/p`:

```
1. deadpan dramatic: destiny demanded a true test of our strength
2. petty & sharp:    my aim slipped, partly your fault for standing there
3. broke & wholesome: bright side, more pockets to loot if we live
4. pet-brained:      my pet made an executive decision
5. chaotic overkill: i'm vanishing in three seconds, good luck everyone
```

</details>

---

## The study

`/retold` (or a left-click on the book button) opens one room, and everything Retold does is somewhere in it.

- **The bookcase** is the [Library](#the-library): every story is a book on one of its boards.
- **The things in the room.** The open ledger on the table is the **Journal**, the small book beside it is **Companions**, the **window** (the scene outside) is **Copy**, the brass key on the post by the chandelier, with its small **Options** tag, is **Options**, and the scroll on the floor by the bookcase is **Import a story**. Point at an object and it catches the light, a little warmer and brighter, and its name and what it opens show on a slip of parchment. Every tooltip in the window is on the same parchment. A thing you have not used yet catches the light by itself now and then, one at a time, until you click it once (only with **Animations** on). The whole **bookcase** lights up when you point at its wood or a shelf's tag: click it to look closer.
- **The quill** in the inkwell on the table is **Chronicle a new adventure**: click it to start a recording. While one runs, the quill leaves the inkwell and writes a few lines on the open ledger, page after page, and pointing at the quill shows the place and the time; click it then for **Pause**, **Mark this moment** and **Stop**.
- **A page over the room.** The Journal, Companions, Copy and Options open as a page of cream paper over the dimmed room, with the study still around it. The brass **x** in the page's top-right corner takes you back to the study, as Escape does. An open book and the close-up shelf have the same brass x. While one of them is open, the window's own x waits: it appears again in the study, and only there does an x close Retold. Each page is bound like the books: dark leather round the paper, a brass corner at each corner and its name on a red ribbon at the top (0.8.0). The Journal is the ledger itself, open on the desk: your runs on its left page, the run you pick on its right page; each run's next step, **Create book** (with a quill) or **Read**, is a small ink link on its line. **Create book** asks how (1.0.1): **Quick** (the built-in writer, at once) or **Richer** (your own AI, Tell it richer). Right-click a run for all of it: read its book, tell it richer with your own AI, delete its book, the run, or both (each asks first). Options is a book open at two pages: its contents on the left page, with a quill at the page you are on, and that page's settings on the right. The box under its contents searches every page: type a word ("screenshots", "dungeons", "privacy") and the matching settings are listed by their names and help lines; click one and its page opens with that setting lit for a moment. Companions (1.0) lies on the same ledger: the wall of portraits on its left page, the person you pick (or the faces from the road) on its right page. Copy lies on it too: the tabs down the left page with the nearby companions, the instruction and Ctrl+C under them, and the copy on the right page; and **Import a story** opens as the same ledger, what to do and the run on its left page and a ruled right page to paste on. Until you pick someone, and with nobody from your travels waiting, the Companions page shows a short note and a drawing of the quill. The copy box and the small one-line question are bound the same way, their name on the ribbon.
- **Paper and ink (0.8.0).** Every window, question and menu is cream paper written in dark ink, with ink lines to write on and ink boxes to tick. The ink is dark and the smallest text in these pages is a step larger, so they read at a glance. Every page, box and menu is written like the Journal (0.8.3): the game's own type, headings in red ink, buttons as words with a thin ink line under them (a button that deletes reads in red), and the same round brass x to close. Only the 3D scenes keep small brass buttons.
- **Esc goes one step back:** from an open book to the bookcase, from the shelf up close to the study, from a page to the study, and from the study it closes the window. Copy opened with its key closes at once.
- **Leaving a book.** The big round button at the top left of an open book, Esc, or a click in the room beside the book puts it back on its shelf. A book closed on its back cover goes back by itself a moment later; **Read again** on the cover opens it once more.
- **The light follows your clock.** The room follows your computer's time and calendar: daylight, a warm sunset, night and a short dawn, with the sun setting earlier in winter and later in summer. The light changes a little each minute, so it never jumps, and the village outside the window has its own day, sunset and night. The fire and the candles burn at every hour, the fire low and calm by day and high at sunset and night. By day shafts of sunlight fall in from the window, at sunset a warm patch of window light lies on the floor, and at night a pale patch of moonlight.
- **Weather at the window.** The sky changes once an hour and goes round every kind in turn: clear, a light rain falling outside, the wet village after the rain, mist, falling snow, and snow lying on the roofs. The village outside is grey and rainy while it is wet and white while the snow lies. Less light comes in on grey days, and each sky fades in and out. (The game doesn't tell addons the real weather where you stand, so this sky is the study's own.)
- **The window, your way (1.0).** **Options > Effects > Time of day at the window** keeps the study in one light, **Day**, **Dusk** or **Night**, or leaves it **Automatic** (your clock and the season, the default). **Weather at the window** keeps one sky, **Clear**, **Rain**, **Fog** or **Snow**, or leaves it **Automatic** (taking turns by the hour, the default). A chosen weather shows even when the room stands still, as its still village (wet after rain, white under snow).
- **Quiet motion and sound.** The fire burns in the hearth as painted flames, each candle flame flickers on its own, the fire's warm light rises and falls with the flames on the walls, the chair and the rug, a few sparks and some dust in the window's light drift, the brass key sways a very little on its nail, and a little faerie dragon sleeps on the fur carpet by the fire: it lies still and breathes, and now and then lifts a wing in its sleep. Everything set into the room casts a soft shadow and takes the room's light. The flames and the dragon move smoothly, each at its own pace. The fire crackles softly and rain patters on the glass (the game's own sounds, at your ambience volume). The room rests while a book or a page covers it and in combat, so it costs your game nothing then. **Options > Effects > Room motion and sounds** makes the room a still, silent painting, **Animations** stops the book's motion too, and **A dimmer room** darkens the painting behind your books.
- **Reading by the fire.** Off by default; turn it on in **Options > Reading by the fire > Read by the fire when you're away** (the first letter offers it too). When you have been away for two minutes, the study opens big in the middle of the screen, your own character sits in the armchair by the fire with the book of your latest story, and the story drifts across the room on the hearth smoke a few sentences at a time, chapter by chapter, then goes on to your older books. A click on the book opens that story; any other click, a key or coming back closes it. It never opens in combat, in a dungeon, raid or battleground, on a flight, in a queue or while dead. **Don't open this when I'm away** in its corner turns it off, and the small speaker turns the fire's sound off and on. It only shows your own saved stories; nothing is recorded or sent. Your character in the armchair, in simple home clothes under a Horde or Alliance blanket, is a first version and may still look off for some races: **Options > Reading by the fire > Your character in the armchair** leaves the chair empty.
- **Reading by the fire, your way (1.0).** **Options > Reading by the fire** has four controls: the size of the **Words**, the **Letters** (the book's own, **Old print** or **The game's**), the **Glow** over the room (from none to dreamy) and the **Shade behind the words** (from clear to deep). **See it as you change it** shows the view with the controls over it, and **Change the look** in its corner does the same while you read, so every change shows at once. **Back to how it was** puts all four back; untouched, it looks as it always did. Escape closes it and keeps your changes.
- **Paper that moves (0.8.0).** A page slides up from the desk and settles when it opens, and slides back down when it closes. Menus drop open, the Journal's runs and the Companions wall fill in one after another, What's new and the guide's notes write themselves in, a button sinks as you press it, a new story's spine shimmers once, and a book pulled from the shelf leaves a little dust. The first letter's wax seal cracks before the letter unfolds. **Options > Effects > Animations** turns all of it off.
- **Never stuck.** The book button's right-click menu opens the Library and Options by name; the Journal, Companions and Copy are ribbons in the book.
- **What's new and feedback** are in **Options > About**, with the version you have, the **What's new page** and **Show the guide again**.
- **Number boxes** in Options are written in the same plain ink as the page (1.0).

### Your first visit

- **The letter.** The setup is a letter on paper. The first time it comes sealed: click the wax seal, tick your choices and click **Sign with the quill**. If you signed an older letter, this version brings the new one once, with your choices already ticked as they are, so signing it unchanged keeps everything, and its line of what else is on names only what you have on. The guide follows it. Escape puts it aside unsigned: until it is signed it lies on the table in the study, where a click opens it. `/retold setup` and **Options > Privacy** show it again, already open. Under the choices, **Hardcore mode** is greyed out: it is coming soon.
- **The guide.** After the first signing the study opens and five short notes of paper show you the basics: the quill that records an adventure (with the note a dungeon shows at its door), the Journal, which it opens, where a finished run is made into a book (with the note that asks), the bookcase that is your Library, a book it opens for you to read, and Companions, which it opens too. **Next** goes on, and **Done** brings you back to the study.
- **The example book.** While the guide runs, an example book, *The Gem Left Behind*, a short Wailing Caverns tale in three chapters, stands in your bookcase, marked Example on its title tag, so you can open a book before you have one. Your own character is in it, in the middle of its first page; two made-up friends stand beside you in their outfits and two in plain ink, the way a book draws friends it never saw up close, and a note beside the open book says so. It is never saved, it cannot be moved, shared or deleted, and it leaves when the guide ends.
- **Putting the guide away.** **Skip** and **Done** end it for good. **Later**, Esc, a fight or closing the window put it away, and it comes back once, the next time you play. It never starts in combat.
- **Show the guide again** is in **Options > About** and in the book button's right-click menu, whenever you want it.
- **One-line tips.** A few tips show as one line at the foot of the page they belong to (the room's objects, dragging a book, Make the book, adding a companion). Each one leaves for good once you have done what it speaks of.
- **Each character has its own.** Every character of your account has its own Library, Journal and first visit: a new character gets the sealed letter, the guide and the tips, and sees only the books and runs it made itself (a book a friend gave goes to the character who took it). Settings stay the same for all your characters. A recording belongs only to the character that made it: if you change characters while one records, it is saved, cut short, and the next time that character logs in it is offered to pick it up again. Recordings made with a version before 0.8.3 say so quietly on their Journal line and in their book's small print, as they hold less detail than new ones.
- **What's new.** After an update, the first time you open the window a page of paper lists what changed in that version. It shows once per version and never on a fresh install. From 1.0.1 the Study opens on it by itself the first time you play after the update (**Options > Notifications > After an update** can make it a note first, or nothing); the 1.0.1 letter has a pad on it to sign your books by hand. For 1.0 it was a letter, **Ink & Ember 1.0**, with a red wax seal: **Show me** walks one small note through each new thing (your road, the letters, the map, your books, and reading by the fire your way), and **Close** or Escape just closes it. **Options > About > What's new page** opens it again.

---

## Requirements

Retold is free and runs inside the game. You also need an AI chat that can keep a reusable set of instructions (a "skill"). Each of these has one on its free plan:

| AI | Where the skill lives |
|---|---|
| **Google Gemini** | A **Skill**: create a new Skill and paste the template as its instructions |
| **ChatGPT** | A **Project**: New project, paste the template into its instructions |
| **Claude** | A **Project** (paste the template into its instructions) or a **Skill** |

If your AI or plan has none of these, paste the template at the start of a new chat each time. It works, it's just more steps.

**Which model?** Fast, light models are fine for short RP replies. For stories, use the strongest model your AI offers (its "pro" or "thinking" model): it follows the color rules better and keeps the whole run in mind. If a story comes out short or forgets the start of the run, switch to a stronger model, or pick a shorter **Log detail** in **Options > Recording**. The **size line** in the **Copy for AI** window shows how long the copy is, and whether it fits most AI chats.

**Stories need no skill.** On the **Tell it richer** page the story rules go in front of the log (and the skill line is left out), so any AI chat on any plan writes the story from one paste. The rules come from your installed Retold, so they always match it. No AI at all? The built-in writer makes the book in game (see [Adventures](#adventures-recording-runs)).

**Building a skill (one time each, optional for stories):**

1. In Retold, open **Options > AI & Copy** and copy a template: **RP Template** for your character, **Dungeon Story** and **Adventure Story** for the storyteller (then tick **My AI already has the Retold skill** on the Tell it richer page, so the copy stays short).
2. In your AI, make a Skill (Gemini or Claude) or a Project (ChatGPT or Claude), and paste the template as its instructions. For the RP template, fill in your character first.
3. Open a chat with that skill and paste what Retold copied. The first line (`use <trigger>`, `use wow-dungeon-raid-story`, `use wow-open-world-story`) tells the AI which skill to use. The story lines are the skills' own names from the templates.

---

## The character skill

The RP template is a **starter**. Personalize it: replace every `<...>` field and make it yours, with your character's personality, backstory, voice, quirks, five moods and the way they talk. The more of your character is in it, the better the replies.

The template asks the AI for:

- **A voice that reacts to the room.** Replies engage with the actual joke, quest, monster or player in the log, and never recycle stock catchphrases.
- **Chat-sized lines.** Casual lowercase, one short sentence each. Pick **Short**, **Medium** or **Long** replies in **Options > AI & Copy** before you copy the template.
- **Five moods.** You name them (for example deadpan dramatic, petty, wholesome, pet-brained, chaotic overkill), and each option is labeled with its mood.
- **Channel rules.** General and Guild stay conversational, Party is teammate banter, Say may use an emote, Whisper is one-on-one. No `/s` or `/p` prefixes.
- **Your notes.** `[Known Player]` blocks shape how your character talks to someone, without quoting your notes. An `[Instruction]` line is your direction, never chat.

You can keep several characters. Give each one its own skill and trigger, and switch the Skill Call in Options or make a separate slice tab per character.

<details>
<summary><b>Show the RP skill template</b></summary>

```text
---
name: <character-name>-rp-<class>
description: Generate short, lively World of Warcraft: Forever roleplay responses for a <gender> <Faction> <Race> <Class> (<Character Full Name>) inspired by <Persona Inspiration>. Use when the user pastes an Retold snapshot or a WoW chat screenshot for <First Name>, mentions <trigger> or <surname> (such as "use <trigger>"), or asks for <Class> RP replies in General, Guild, Say, Party or Whisper chat.
---

STARTER TEMPLATE: personalize it. Replace every <...> field, and make it yours: personality, backstory, voice, quirks, the 5 moods and how your character talks. The more of your character is in here, the better the replies. Delete this paragraph when you are done.

WOW FOREVER RP: <FACTION> <RACE> <CLASS> (<CHARACTER FULL NAME>)

Generate 5 short, natural, in-character English chat replies for <Character Full Name>, a <three or four personality words> <Faction> <Race> <Class> in World of Warcraft: Forever, inspired by <Persona Inspiration>.

WHEN TO USE

- The user pastes an Retold snapshot that starts with "[Skill Call] use <trigger>" (with [Location], [Target], [Status], chat lines and maybe [Known Player] blocks), or uploads a WoW chat screenshot for <First Name>.
- The user includes triggers like "use <trigger>", "<trigger>" or "<surname>".
- The user asks for quick in-character <Class> responses in any WoW chat channel.

VOICE AND PERSONALITY

<First Name> feels alive because <she/he/they> actually reacts to what people are saying in chat instead of reciting catchphrases. <Describe the core of the voice in one or two sentences: the kind of humor, the attitude, what flips their mood.>

- React to the room first: engage directly with the specific joke, quest, monster or player in the log. Never force <Class> buzzwords into every line if they do not fit the conversation.
- Never repeat stock catchphrases: no canned openers like "i am <name>, the great...", and never reuse the same pet, spell or gear joke across turns. Invent fresh angles every time.
- Casual WoW chat rhythm: natural lowercase without stiff punctuation. Keep every option punchy: one short sentence or chat fragment (most about 5 to 14 words), never two sentences and never long comma-spliced speeches.
- Vary the length across the 5 options: some are a few words, one may run a little longer when the moment calls for it.
- A [My Character] block is <First Name>'s own journal, in their own words, newest first: their current thoughts, fears and hopes, and their RP profile line (title and looks, as the user plays them). Let it color their mood and what they say, but never quote it or reveal it to others.
- [RP Profile] blocks are how other players describe their own characters (title, what they are doing now, looks and manner). Use them for how <First Name> sees and addresses that person; never quote them.
- [Known Player] blocks are the user's own notes on the people in the scene (relationship and who they are to <First Name>). Let them shape how <First Name> talks to that person, but never quote a note.
- If the snapshot has an [Instruction] line, it is the user's direction for these replies (tone, focus, who to answer). Follow it. It is not chat and never something a character said.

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
5. <mood 5>: i'm vanishing in three seconds, good luck everyone
```

The reply-length line changes with the **Short / Medium / Long** setting in **Options > AI & Copy**. The RP template is part of RP Copy, so it is hidden while RP Copy is off.

</details>

---

## Companions

The more your AI knows about who you're talking to, the better the replies get. A companion can be a player, an NPC or a pet.

- **Add someone:** target them and open Companions (the small book on the table), click **Add someone** and then **Capture Target**, type `/retold capture`, use the **Capture Target** key you set in the game's Key Bindings, or right-click a player in game and pick **Add as Retold companion** (the right-click entry is left out inside dungeons and raids, where it could upset the game's own menu; Companions still works there). **Add the whole party**, under the portraits, adds everyone in your group in one click.
- **Write your notes:** click a portrait and then **Edit** on their page: first and last name, **Relationship** and **Tone**, an epithet and tags, plus one note, **Who they are (note)**, for who they are and what you went through together (up to 2000 letters, with a counter). In 0.6.1 the old **Our history** note was added to the end of **Who they are**, so nothing was lost. Auto-updates never touch your notes.
- **A wall of portraits.** Companions opens as a wall of portraits: the person as they are while they stand near you (with a teal frame; someone outside your group shows once you have pointed at them or targeted them this session), otherwise the ink drawing of their race, with their class crest, their name in their class color, their epithet and their tags. The top of the wall says how many companions you have.
- **Many companions, easy to find (1.0).** The words **Large**, **Small** and **List** in the wall's corner pick how it shows people: big portraits six to a page, small portraits sixteen to a page (the default), or a list of twelve rows with their face, name, epithet and how many books you share (or when you last saw them). The wall remembers your pick. **Sort** opens a small menu: **Newest** (the people you met most recently, what the wall always opens on), **Last seen**, **Most books together**, **A-Z** and **Class**. Search finds them by name, guild, epithet or tag.
- **Pin your favourites (1.0).** Point at a portrait or a row and click its brass pin, right-click them and pick **Pin to the top**, or use **Pin to the top** on their page. Pinned companions stay above everyone else in every sort and every view; click the pin again (or **Unpin**) to take it out.
- **Remove someone (1.0).** Right-click a portrait or row and pick **Remove**, or click **Remove** on their page: they leave your wall at once, with no second question. **Undo** shows at the top of the wall for a few seconds and puts them back as they were. The books and Full Logs they are in keep them.
- **Their page.** Click a portrait and their page opens beside the wall: who they are, how you met and what you did together (in sentences), your note, and **the books they are in**, each a link to that story or recording. **Edit** and **Include** are under it.
- **Faces from the road (1.0).** With nobody picked, the right page lists the people you travelled with lately who are not companions yet, each with one true line ("Level 24 tank. Held the line with you through the Deadmines, last night."), **Add** to hang their portrait and **Not this one**, which keeps them off the list and the letters for good (your books still remember them; **Passed over** at the foot of the page brings them back).
- **Letters on the book (1.0).** People from your travels leave letters on the purple Companions book in the study, but only after times together that stood out: a dungeon that beat you back twice and was cleared anyway, a night twice as long as that dungeon usually takes, real talk back and forth, going on together after a run, a short-handed clear, and smaller things like laughing together, waving at each other or staying past midnight. It takes three different kinds of moment, over a few evenings, or in one night that held two of the big ones. One ordinary dungeon, a rez, a save, a boss or loot never writes a letter. Someone who only passed through your group for a few minutes does not write. The ones you shared the most with come first. A small red wax seal on the letters says how many wait (+1 to +7, then 8+); point at them to see who wrote. Click them and the letters open in their own small window. On the left, one letter: their portrait, the story of you two in a few sentences (the times that stood out, in order, with no boss names and no counts), a line they really said when it has some weight to it (never table talk like directions or loot) and when you were together, with **Accept** (they become a companion), **Not this one** and **Next letter**. On the right, everyone waiting with their portrait and one line, so you can pick any of them, and **Accept all**. Escape or the x closes it and decides nothing. Opening them counts as read. When more than eight have waited unread for a day, the usual small note says so, at most once a day and never in a fight or a dungeon (**Options > Who to remember > Remind me about unread letters**). **Suggest new companions** turns the letters off; the list on the page stays. Everyone you passed over with **Not this one** is listed by name in **Options > Who to remember**, each with **(bring back)**, and **Bring them all back**.
- **Their road (1.0).** A companion's page shows the latest steps they grew: where and with whom when you were together, only the new level when you were apart.
- **People you meet:** Retold remembers the people you really met for 30 days, even if you never add them: a group you stayed in for 10 minutes, a dungeon or raid together (its own switch, **A dungeon together**, 1.0), a real conversation (whispers, /say or /e, at least 3 lines each way within 10 minutes), a big trade (100 gold or more, or an epic item), a gift, or a duel. Add one as a companion later and the shared history comes along, in sentences like "Met on Morai at level 12 in Durotar (3 days ago). Ran Wailing Caverns together (twice)." It goes into their `[Known Player]` block for your AI. Only counts and times are kept, never a word of chat or what was traded. **Options > Who to remember** has a switch for each kind (crafting services are off by default), the minutes, lines, gold, item quality and days, and **Forget everyone I haven't added**.
- **Met again:** when a companion who is in one of your books comes near you after a while apart (in view, or joining your group nearby), a small note above the chat says "last seen 3 days ago in the Barrens", with **Open** (their page) and **Target** (out of combat only). At most once per person per evening; **Options > Who to remember > Met again notes** turns it off.
- **Epithet and tags:** a companion can carry one short epithet ("Never lets the healer pull") and the tags Friend, Guild, Rival and Family. The `[Known Player]` block gives the epithet first and the tags with the relationship. Both show on their portrait too. Someone who shares your guild gets the Guild tag when you add them.
- **Your note on them** goes along whenever they are with you: your target, in your group, nearby (only while the game still draws them) or in the copied chat.
- **Nearby companions:** a chip at the bottom of the Copy view shows the saved companions really around you: your target or mouseover, a group member in view, or a nameplate. Only while the game still draws them: someone far away, or seen a few minutes ago, is not nearby. Click it to open the first one.
- **In your runs:** companions you chat with during a run are listed in its Full Log with your notes, so the storyteller knows who they are.

Options > **Companions** turns each of these on or off. A copy holds up to 3 companion blocks, with notes cut to 300 letters.

### My character

Your own character gets a page too: click **My character** under the portraits. It is your character's journal, one per character. Write an entry in their own voice (what they think, fear and hope, what happened to them today, up to 500 letters) and press **Write it down**. Entries are listed newest first with their day; click one to change or delete it.

Your AI reads the newest entries, about 600 letters (a dotted line on the page shows where that ends; older entries stay in the book), so your replies and stories sound like your character:

- **In every copy**, as a `[My Character]` block. Each slice tab has a **My character** switch (on by default) in **Options > Slice tabs**.
- **In the Full Log**, under the roster: only the entries you wrote before the run ended, so an old run gets the thoughts your character had back then. **Options > Recording > Who people are, as played** leaves it out.

If you use Total RP 3 (or MyRolePlay), the top of the page shows who your character is as played, from your own RP profile: your title, what you are doing now, the start of your description and your age, height and build. It is read only here: your profile belongs to Total RP 3, so **Edit in Total RP 3** opens it there, and Retold never changes it. Your copies get it with your journal.

### RP profiles (Total RP 3, MyRolePlay)

If you use Total RP 3, or an addon that shares the same profiles (MyRolePlay, XRP, Kinship), Retold reads what that addon already knows about the people you play with, so your AI and your stories get people the way they are played. Nothing to set up: it works when the addon is there and does nothing when it isn't.

- **What is read:** a person's title, what they are doing now ("currently") and the start of their description (about 200 letters), plus your own Total RP 3 notes on them. Retold never asks anyone for a profile and never sends anything: it only reads what the RP addon already received. It never changes that addon's data.
- **Their page in Companions** shows it under your note, marked **From Total RP 3**, with an **RP profile** button that opens their profile in Total RP 3.
- **Kept for your companions and the people you met:** a short copy, refreshed whenever Total RP 3 has a newer one, so it is still there if you turn the RP addon off. Strangers you only walked past are not kept.
- **In your copies:** an `[RP Profile]` block for up to 3 people in the scene.
- **In the Full Log:** one short `[RP]` line per party member (title and the start of their description, at most 140 letters), written once under the roster and kept as they were when the run met them. What they were doing that moment is left out. **Options > Recording > Who people are, as played** leaves these lines out.
- **Options > Privacy > Read RP profiles** turns all of it off and deletes the kept copies.

---

## Slice tabs

Each tab is a "slice": a preset of what goes into the snapshot.

<details>
<summary><b>The built-in slices and how the copy reads</b></summary>

| Tab | Best for |
|---|---|
| **Chat** | Conversations nearby: the message to you, your target, say, yell, emotes and whispers |
| **World** | General, Trade, LFG and other numbered channels (never the OOC channel) |
| **Party** | Your group: party and raid chat, say and emotes from members, and the roster (since 0.6.5 no target or status lines; add them back in Slice Tabs) |
| **Guild** | Guild chat and officer chat |
| **Quest** | Questing flavor: your active quest, your target and NPC dialogue |
| **Loot** | Reacting to drops: green and better items and your coin, summed |

In the Copy view the tabs are bookmarks down the left side of the page, with **Edit tabs...** under them. Change what every tab copies, built-in ones included, in **Options > Slice Tabs**, and add **custom tabs** with their own Skill Call. `Ctrl+C` always copies the slice you used last. Every tab also carries your character's journal (**My character**, on by default; see [My character](#my-character)).

- **One timeline.** All the chat a tab includes is merged into one list in the order it happened.
- **No repeats.** The message to you is marked `[Direct]` in the timeline instead of being copied twice, and a companion's "Latest Chat" leaves out lines the copy already shows.
- **Busy channels stay out of the way.** Trade, General and LFG have their own buffer, and guild chat another, so they never push nearby RP out.
- **Clean loot.** Green and better items and who won them are kept, gray items and roll messages are left out, and coin is summed into one line.
- **One-time instructions.** `/retold make it flirty` or `/retold reply to Thrall only` goes at the top as `[Instruction]`, so the AI follows it instead of treating it as chat.

</details>

---

## Adventures: recording runs

Retold also works as a quiet chronicler. A recording captures what a storyteller needs: who was there, where you went, what you fought, who nearly died, what dropped, the quests you did, and what everyone said. It packs that into one **Full Log** that's ready to paste into your AI.

1. **Play.** Entering a dungeon starts a recording by itself (**Options > Recording > Dungeons**: **Always record**, the default, **Ask on entry**, where a note asks **Write this run down?**, or **Never**), and the run ends when you leave. Only a run with something in it becomes a book by itself; the rest wait in the Journal under **Not bound**. Raids are coming soon (TBA): Retold supports dungeons and the open world for now, so entering a raid records nothing. In the open world, click the quill on the table (**Chronicle a new adventure**) or **Start Recording** in the Journal, use the book button's right-click menu or a key you set in the game's Key Bindings. Already recording on the way to a dungeon? Walk in and the same recording becomes the dungeon run, without a question: a small note above the chat says **Recording switched to dungeon run**, and the talk on the road becomes the story's opening. As you leave, a note asks **Finish the book here?**: **Finish the book** ends it and puts the book on your shelf; **Keep writing** (or no answer) goes on, so the way back can be its ending. A run you started yourself inside a dungeon asks the same, and so does a recording you started by hand when the party breaks up. (0.8.0: a recording made before this that went into a dungeon and fought its bosses is now shown as that dungeon's run.)
   The roster lists each member once, by full name, and only people who were really in the run with you: someone invited by mistake, or who never zoned in, is left out. Each member's role is the one they ended the run with, so a role fixed mid-run is right.
2. **Mark the moments (0.8.3).** While a run is written, a small quill sits on your screen (drag it where you like; **Options > Recording > Quill on screen while writing**). Right-click it for its menu: **Take a picture when I mark** (a tick, off by default, so a mark takes no screenshot unless you want one) and **Hide the quill** (the book button's menu has **Show the mark quill** to bring it back). Click it when something happens, or press the **Mark this moment** key or type `/retold mark` (with words after it if you like: `/retold mark she finally laughed`). The last half minute is kept as the moment: who said what in character, the fight, a fall, the place, and a picture if you ticked **Take a picture when I mark**. The quill dips once; nothing goes to chat. The big moments also mark themselves, quietly: a boss down, a fall, a wipe, a level, an epic find, and a burst of laughter after something said in character (**Mark moments by themselves**, on by default). Your own marks always come first.
3. **Read the book.** In the Journal (the open ledger on the table), pick a run: its page shows who was there, the moments marked (yours with a small red ribbon, the automatic ones with a ring, each with the real words said in it) and what happened, and **Read the book**. A run without a book shows **Create book**, which asks Quick (the built-in writer) or Richer (your own AI) (1.0.1). **Tell it richer...** at the foot of the page opens one page with three steps, on the Journal's paper. **1. Copy the adventure:** the run's Full Log, with the story rules in front (chapters shaped by the run's story for dungeons, by place and event for the open world), is already selected, so press `Ctrl+C` and step 1 ticks itself. If it is longer than most AI chats take, **Copy a shorter log** is right there. **2. Paste it into your AI**, wait for its story and copy all of it. **3. Paste the story here:** the page reads it at once and shows its title, its chapters, whether a back cover came with it and whether it matches this adventure, or what is wrong in plain words ("this story has no Title line: copy the whole answer, from the first line"). **Put it in the book** replaces the book; **Keep the built-in telling**, Escape or closing change nothing. The same page opens from **Book > Tell it richer with your own AI** and from **Tell it richer** on the note that says a book was written.
   **Advanced: use a skill.** Make the **Dungeon Story** and **Adventure Story** templates (**Options > AI & Copy**) skills in your AI. Tick **My AI already has the Retold skill** on the Tell it richer page (it is remembered): the copy then stays short, starting with `use wow-dungeon-raid-story` or `use wow-open-world-story`. When the story rules change in an update, Retold tells you once to copy the template again.
   **Your road (1.0).** **Your road**, beside **Select** over the runs, opens your character's road on the right page: one line for each level, with the place, who was with you and what it came right after. Every tenth level has its chapter emblem, also when it came before the road was kept, and the next round one is **still ahead**. Point at a line to see what came since the level before; a line from a recorded run opens its book. Your other characters' roads are named under the heading. **Options > Recording > Keep my road** keeps it.

   **The built-in writer (no AI needed).** When an adventure in the open world stops, the built-in writer tells it and the book goes on your shelf by itself, so none is forgotten; a short note says so, with **Open it**. A dungeon run with something in it becomes a book as you leave, and a short note says so; a run with little in it (a peek of a minute or two) waits in the Journal under **Not bound**, where **Make the book** is always there. If you switched on **Options > Notifications > Ask to make a book**, leaving a dungeon asks **Make the book now?** instead: **Make it** puts the book on your shelf, **Not now** leaves it in the Journal. If a recording was still going when you logged out and you come back more than an hour later, it is finished and written as a book, and a note on login tells you. Any time later: **Read the book** on the run's page in the Journal. Turn the books that write themselves off in **Options > Stories > Books by themselves**; then every recording asks first. The writer is a narrator: it tells what happened and what was said in its own words ("Gwendolyn owned up: she had forgotten to soul gem the healer"), checks it against what happened (who went down and in what order, who finished the fight, whether the one asked for a resurrection came), and keeps only the few lines that landed in your friends' own words: a line someone laughed at, a quick comeback, a line the next minute proved wrong, an in-character line. It never prints swearing, never says what is not in the log and never reads whispers. A line in another tongue is noticed, and the narrator says what it means. When a friend's chant or cheer got an answer at once (1.0.4), the narrator tells that answer too, in its own words. A book also gives a sentence to the place itself, and to the hour when the road ran under the open sky (never weather nobody saw), tells a big fight by what the recording holds of it (your own spells, who stood in front, who kept the party standing; never a spell it did not log), and says "she" or "he" for someone a paragraph is already about, going back to the name whenever that could mean two people (1.0.4). Quests are told as errands (who asked, what was done, for whom), not by their names, and the story keeps the numbers out: "fell quickly", "again and again"; the exact times and counts stay on the map and the book's last pages. A marked moment gets its own scene from the lines said in it, with a small ribbon (yours) or ring (automatic) in the page's margin, and after the last chapter a page **looks back** at the moments marked and the closest call, the hardest fight and the item of the run (at the end, so nothing is given away before you read it). The bosses, wipes and the talk about why, someone's trouble told whole, the spoils and the farewell each get their place, in chapters named by a short line someone said. Every book stands on its own, so a friend you share it with, or anyone they pass it to, can follow it: it is told by a chronicler of the party, never as "you"; each person is introduced once, in a few words, at their first moment (someone met that day by how they look, "Oshan Wildwalker, a tauren shaman"; a companion as what they are to you, "Morai, her childhood friend"), each dungeon and land once in a line of its own ("Blackfathom Deeps, a drowned temple under the Ashenvale shore"), and the back cover leads with whoever had the run's big moment. A dungeon book is told like the run was lived (1.0): when the run began outside with the party, it opens on the gathering and the people who joined one by one (strangers as strangers, your companion as the one you came with), and it ends on the way home, with the strangers going their own ways and who was still together at the end. Bosses are told by what they are ("a giant old turtle of the underground lake", then "the turtle"), not by names nobody at the table knows; the names stay on the card and the map. Lines that are out of character ("srry door", "brb") or posted by other addons are never quoted. Your own warm moments with your friends stay, and now and then a friend's own moment is told from their side. Your own AI can still tell it richer: a story you paste back replaces the whole book, and **Book > Write it again with the built-in writer** brings the built-in telling back at any time. The dungeon question is off by default; **Options > Notifications > Ask to make a book** turns it on.
4. **Paste the story back.** Step 3 of **Tell it richer**, or the scroll by the bookcase (**Import a story**) for a story that has no run to start from, such as one written on another PC. Paste the colored story: it opens in the [Story Book](#the-library), named after the title the AI gave it. Every recording has a **Run ID** in its Full Log header, and the AI copies it onto the story's last line, so the story links itself to the right recording: the Import page says **For: Link automatically**, and **(change)** picks a run by hand. A story with no recording at all can be imported too, and a friend's share code pasted there goes on your Gifts shelf.
   **Told freely.** A story from your AI is held against the recording as it comes in: the friends and bosses it names, the items, the lines it quotes and the counts at its end. A telling that brings in more than a few things that are not in the recording says so and lists them, and asks: **Keep it, marked** puts it in the book with a **Told freely** mark on its title page (it travels with the book when you share it, and a truer telling put in later clears it), **Don't import** changes nothing. Lore (the Light, Elune, a dungeon's history) never counts.

**See the way (0.8.0).** Every run has a map, drawn in ink on old paper. Open it from a book with the painted map icon on the book's top bar (a story whose run is no longer kept has none). It also opens from **See the way** on the run's page in the Journal, **See the way** in a book's menu, or `/retold map`. From a book the map opens small, beside the pages, already at the place the open pages name (it doesn't draw itself first), and follows your reading: turn a page and the quill glides to the place those pages name. The book keeps its shape beside the map: its pages become a little smaller instead of thinner, and a closed book stays as large as it is without the map. If you would rather open the map yourself, pick **Options > Map > Map beside the book: Only when I open it**: the book then opens alone and a rolled map waits at the top of the book, in the middle. **Options > Map > Piece size** (Small, Normal or Large) sets how large the map's pieces stand, and a long place name makes the title ribbon a little wider so it stays on the ribbon. The button in its corner makes it a full window (and small again), with the party page on its left and the list of places on its right; the map remembers the size you chose. Outside dungeons the way is an ink line over a drawing of the zone, one tab per zone: where you stayed a while is a wax seal, a flight is a thin arc with a small bird and a part the game could not follow is left blank. Inside a dungeon the game does not tell where you stand, so the way is drawn through the dungeon's own floor plan from the door to each boss you fought, in order, one tab per floor; a dungeon with no drawn plan gets a sketch of its places instead. Each boss is a medallion (cracked when the party fell to it), and wipes, deaths, good loot, quests, your marked moments and in-character lines are small ink marks where they happened; hover one to see what it was and when, or click a place in the list to go there. A level up is a star (1.0): yours a larger gold star with its level written under it, a friend's a small star in their class colour ("Cid grew"), and every tenth level with a thin ring round it. Rest the mouse on a star for the same card the book shows; click it and the book opens at that page. Who finished a boss is told by name, yours too ("Aloria struck the last blow"). Opened any other way, the map opens by drawing itself: a quill writes the way from the first step to the last, seals press in and medallions glint as it reaches them. **Play** replays it (at 1x, 2x or 4x), the slider moves through the run, the mouse wheel zooms at the cursor, a drag moves the map and a double click zooms in. The party page shows the party at that moment of the run, each person's health and mana in words with a thin ink line (never numbers; health the game won't tell is left out) and how tired the party is; **Here and now** shows where you are and how your party is right now. With **Options > Effects > Animations** off the map simply shows the whole way. **Record the way** (**Options > Map**, on by default) keeps your place, your party's place outdoors and these snapshots while a run records, on your PC only.

<details>
<summary><b>How recording works</b></summary>

- **The quill** on the table starts a recording with one click. While a run records it writes on the open ledger, and pointing at it shows the place and the time; a click then opens **Pause**, **Mark this moment** and **Stop**. Stop asks first: **End adventure** (saved to the Journal), **Discard** (nothing of the run is kept: no log, no book) or **Keep recording** (also Escape). The strip at the top of the Journal shows the quill writing, the place, the time and how many moments are marked, with **Pause** and **Finish** (or **Start writing**). Each also has a command and a Key Bindings entry.
- **The book button** stands on your screen after your first letter (1.0.1; drag it anywhere, it stays there), or sits on the minimap's edge if you untick it on the letter, pick **Put button on minimap** from its right-click menu, or choose **Options > General > book button > On the minimap**. Left-click opens the window. Right-click opens a short menu: **Chronicle a new adventure** (while recording: **Pause** or **Resume**, **Mark this moment**, **Show the mark quill** when you hid it, and **End adventure**), **Library**, **Options**, **Feedback / bug report** and **Float the book button** (or **Put button on minimap**). Rows that can't be used right now are not shown; the Journal, Companions and Copy are in the book. Both show the Retold logo. While recording, the floating button glows red (the minimap button shows a pulsing red dot); while paused, its logo dims and shows a pause badge (amber dot on the minimap). When another addon has loaded LibDataBroker and LibDBIcon (many minimap and bar addons do), the minimap button is registered the standard way (1.0), so minimap button collectors can gather or fade it and broker bars can show it; it keeps the same place, clicks and red dot.
- **Never lost.** After a `/reload` or a short disconnect the run continues. After a logout or a longer disconnect it is saved as **interrupted**, and the next login asks whether to **resume** or **keep** it.
- **Rich but short.** One meaningful line instead of many raw ones, and never out-of-character chat: `(( ))`, `[OOC]`, the OOC channel, guild and world channels stay out.
- **A run at a glance.** The run's page shows its counts by run type (zeros hidden), who was there in their class colours, the moments marked and what happened in a line or two.
- **Roles always shown.** When nobody picked a role, Retold guesses Tank, Healer or DPS.
- **Fight context on chat**, for example `[Party | vs Boss 5% HP] Healer: OOM!!`.
- **Your words on a mark.** `/retold mark <words>` keeps your words with the moment: your character's thought at that moment. The story gives them to your character as their own.
- **Empty runs are not kept.** A recording that lasted under 30 seconds and holds nothing is not saved to the Journal.
- **Delete a run or its book** with **Delete...** at the foot of its page (1.0.1: the book, the run, or both), right-click the run in the list, or the `Delete` key while the Journal is open: it asks **Delete** or **Keep** first, and its story stays in the Library. **Select** over the list puts a tick on each run: pick several, then **Delete** them with one question.
- **Fewer false alarms (0.8.0).** A hunter's Feign Death is not written as a death, one death is one line, and someone who drops low again and again in one fight (tanks and healers do) gets one line that counts the times. Loot says where it came from: looted, crafted, a quest reward, bought, mail or a trade.
- **Sorted runs.** The Journal lists your runs under day headings (**Tonight**, **Yesterday**, a weekday, then the date); click a heading to fold that day. The words above the list show **All**, **World** (open world) or **Dungeons**. **Raids** is greyed until raids arrive.
- **What you wore.** The Full Log names the green or better gear you wore when the run began, so the story can describe it.
- **Who they are.** The roster gives each member's sex and race (for example `female Tauren Druid`), so the story gets pronouns and looks right. Runs recorded before 0.6.4 fill these in the next time you see that player.
- **Story length.** Long open-world runs ask for fewer, fuller chapters (3 to 6, by length), with related quests grouped into one stretch.
- Up to 40 runs are kept. When a new run pushes out the oldest one, and that one has no story yet, chat tells you.

</details>

<details>
<summary><b>The Full Log tags</b></summary>

Every line is timestamped `[HH:MM:SS]`. **Options > Recording** has a switch for each group of lines (fights and kills, bosses and danger, quests and NPCs, travel and progress, professions, loot, group chat) and a **Log detail** of Short, Normal or Rich.

- `[FIGHTS]` a streak of plain trash fights folded into one line that updates as you go, for example `[FIGHTS] 6x Defias Thug (14:02-14:09) - all defeated - used Multi-Shot x9, Serpent Sting x6`
- `[FIGHT]` one line for a notable fight, with the moves each person used most (with a rough count, so the story can vary them), who took aggro, fleeing (only when a foe really got away), and how it ended
- `[KILL]` elites, rares and named foes. Trash is counted in the header as **Foes defeated**, broken down by type.
- `[PVP]` hostile players defeated, and PvP deaths
- `[BOSS ENGAGED]`, `[BOSS HP]` at 50%, 20% and 5% (where the game shows boss health), `[BOSS RESET]`, `[BOSS KILL]` with the fight itself (how long it took, which attempt, who fell, who was saved, who interrupted it, cries for healing, crowd control), `[BOSS CAST]`, `[WIPE #N]` with how low the boss got and how long the pull lasted (or the pack you were fighting, when it was no boss)
- `[INTERRUPT]` a party member cut off a boss's or an elite's spell, for example `Thal cut off Arugal's Shadow Bolt with Kick`
- `[AGGRO]`, `[DANGER]` under 10% HP (where the game shows health), `[SAVED]` with how low they got, who saved them and with what (for example `Mira pulled back from 3% HP by Thal's Flash Heal, fighting Arugal`), or their own last-ditch potion, healthstone or shield, `[LOW MANA]`, `[DEATH]` with what you were fighting, or for your own death the foe and the last blow when the game's death recap names them (for example `Aloria fell to Twilight Reaver's Arcing Smash`), `[REZ]`
- `[SPELL]` only for big cooldowns and crowd control (other spells are folded into the fight line), `[CC]`, `[PET]` and `[PET DEATH]`. Pets are written as name and family, for example `Snips (Crab)` for a crab named Snips, or `Crab (Crab)` for a crab still named Crab.
- `[QUEST]` quests accepted and completed, and `Objective done: <quest> - <objective>`. `[QUEST TEXT]` is the quest giver's words, trimmed.
- `[NPC]` and `[NPC Emote]` from bosses and named NPCs, throttled and de-duplicated
- `[LEVEL]`, `[PLACE]` new subzones (once they settle, no repeats), with the time of day when it changed (`at dusk`, `at night`)
- `[PROFESSION]` open world only: one line per sitting at a profession, written when it ends (ten quiet minutes, another place, or the end of the run), for example `Fished at Zoram Strand (Ashenvale) for 20 minutes: caught 14 (Raw Brilliant Smallfish x9, Oily Blackmouth x5). Fishing 47 to 75.` or `Spent 15 minutes at Alchemy in Orgrimmar: made 32 (Minor Healing Potion x20, Elixir of Lion's Strength x12). Alchemy 47 to 75.`
- `[PARTY]` someone joined or left the group in the middle of the run
- `[MILESTONE]` a new spell, a tamed or renamed pet (with its species), a new mount or companion pet, an achievement, a reputation
- `[LOOT]` quest items and green or better items with their source, `(rare)` and `(epic)` for the special ones, who needed or passed on a won roll, `put it on at once` when you wore it right away, and green or better loot left behind on a body. Repeats of the same item become one line with `xN`.
- `[SHOT ID]` a screenshot and what was happening, with an ID made of the Run ID and its number, for example `[SHOT TPX8OK-2]` (see [Screenshots](#screenshots-and-export))
- `[HIGHLIGHT]` a marked moment: yours, or one that marked itself (a boss, a fall, a wipe, a level, an epic find, laughter), and the time it starts
- `[NOTE]` your character's thoughts (from runs before 0.8.3; now your words go on a mark)

The header has the run type, zone, date, duration and end time, the time of day it began, levels gained, quests completed and places (open world), wipes (dungeons and raids), deaths, the roster with roles, guild and pets, a **Kit** line per person (every move they used, most used first), **Run facts** (the longest boss fight, the closest call, deaths per person), **Previously** (your last story with the same people, so stories link up), Known companions with your notes, bosses, foes defeated, notable kills and loot (each item once).

Long runs keep their beginning: over the line limit, the weakest lines (plain trash fights first) are thinned out evenly across the whole run, while bosses, deaths, quests, notes and chat that names someone stay.

</details>

---

### Notes: questions and news

Retold's own questions and news come as a small note of parchment with a red ribbon edge, just above your chat, one at a time and never in a fight. Nothing in your chat ever raises a question. Every question has a real no:

- **Dungeons.** Recorded by themselves (**Dungeons** on **Always record**, the default). With **Ask on entry**, entering one asks **Record** or **Not now** (not asked again in that dungeon). A question that waited through a fight is dropped if you already left or a recording started.
- **Time in a party (1.0, 1.0.4).** When you travel in a party outside a dungeon, Retold keeps the last minutes of group chat in memory, and after a minute and a half together it starts recording the outing by itself, without asking. When the party parts, an outing with real talk or deeds becomes a book (the note has **Forget**); a quiet one stays in the Journal under **Not bound**; one under five minutes is deleted. If the party goes into a dungeon first and the dungeon is recorded, its book begins outside with that time together (up to half an hour): gathering, talking and the people who joined one by one are part of the tale. **Options > Notifications > Record party outings** turns it off, and **Minimum party outing** picks 5, 10 or 20 minutes.
- **Steps out and back (1.0.4).** Leaving a dungeon you recorded, alive (to repair, to reset, to get a summon), no longer ends the run: it waits ten minutes (two when every boss of the dungeon is down), and walking back into the same dungeon goes on with the same book ("Left" and "Entered again" lines tell it). A different dungeon, or the ten minutes running out, ends it where you left. A party run that records by itself (see Time in a party) is never ended by a loading screen, a teleport, a boat, a battleground or a reload; if everyone of the party has left or gone offline it waits five minutes and goes on when one comes back, and the book ends where the party was left, with none of the solo play after it. When a friend wanders off but stays in your party, the book may tell a short part from their side. A quiet run too thin for a book stays in the Journal and counts for nobody's letter.
- **Welcome back**, only after a run was cut short by a logout or disconnect and you are back within the hour: **Resume writing**, **Keep as it is** (it ends where it stopped and stays in the Journal) or **Discard** (the run, its log and any book made from it are deleted at once, so nothing is left on the shelf).
- **A book written**: an adventure that became a book by itself, or a recording you left running over a logout of more than an hour (Open it, Thank you).
- **Your story is done** (a book written as you leave a dungeon, or **Make the book now?** if you chose to be asked), a **story offered by a friend** (Accept, Decline, Block) and one that arrived (Open it), a **newer version**, **what's new** after an update, **met again** notes and the run notes (a recording switched to a dungeon run, and Finish the book here? as you leave or the party breaks up).

A question waits 25 seconds (a thin ink line counts down; point at the note to stop it) and then counts as its no, never as yes. Escape never answers a note. Every question that can be turned off has a **Don't ask about ...** link, and after three Not now in a row the note asks once whether to stop. **Options > Notifications** (1.0.1) switches every note on one page: the questions (dungeons, making a book, finishing a book) and **Record party outings**, the news (what's new after an update, a dungeon's tale the next day, a book written, your recording, met again, unread letters, party book notes, update notices) and the note itself (size and its page sound). It also shows a sample note and puts it back above the chat (drag a note to move it). **Note size** (1.0.1) makes the notes and Retold's short on-screen messages **Large** or **Larger**. A friend's "started a book" note comes once per friend in an evening, however often they leave and rejoin the party, and never about you or your own characters.

In the boxes you open yourself (delete, end a recording, replace a book, send a book), **Escape** always presses the safe choice (Keep, Cancel, Close). The setup letter has **Not now**: it goes on the table in the study unsigned and opens by itself once more at most. The guide has one way out, **Skip** (**Options > About** shows it again).

## The Library

The Library is the bookcase in [the study](#the-study), the first thing `/retold` shows, and it is your Story Book: every story stands on a board as a slim old leather book with raised bands, each one its own height and thickness.

- **Shelves.** Each board of the bookcase is one of your shelves, with its name on a strip of parchment hanging from the board. **Finished tales** holds your stories, **Gifts** holds books friends gave you, and the lowest board **Unfinished books**: your recordings that have no story yet, each lying there as its own piece: a rolled scroll for one short evening, a bundle of one, two or three books tied with string for a longer adventure, a little dimmer and dustier the longer it waits. The adventure you are recording right now lies first, with a loose page on top that stirs in the fire's draught now and then and the quill's red ribbon. Past four, a paper tag says how many more wait (click it to see them all in the Journal). Click one to open it in the Journal and give it its story. Click a tag to see that shelf up close; right-click it to rename, reorder, add or delete a shelf. Each book has its title pressed sideways into the leather, as on an old book, gold on dark leather and dark ink on pale, with a small stamp of its place at the foot (a tower, a cave, a flame, a ship...). A title too long for its spine shows its name, and pointing at a book shows its whole title on a strip of parchment over it, with its day and place (0.8.2). The books stand unevenly, as on a real shelf, with a wider gap here and there, in the bookcase's own perspective. Some books show their age: a sun-faded spine or a ribbon bookmark hanging out. Each book casts a soft shadow, and a gift from a friend wears a ribbon. A shelf with more books than a board holds runs on to the next board (its tag stays on its first board), and when the bookcase is full two brass arrows turn to the next one. Right-click a book for its menu (Open, Share with a friend, Copy share code, Move to a shelf, Delete book). **Delete book** asks **Delete** or **Keep** first; its recording stays in the Journal. A book on a deleted shelf goes back to Finished tales.
- **Chapter emblems.** Each chapter can open with a small painted medallion (a horned helm for a boss, a road for travel, a cave, a ship and about 40 more). The story templates ask the AI for one `[emblem: name]` line under each chapter title; the line itself is never shown.
- **Bosses in the text.** Point at a boss's name (or the words the built-in writer tells it by) in a story and a small window shows the boss (from the Encounter Journal, or Retold's own list; a soft ink shape while the model loads, or when it doesn't know it). The window keeps to a fixed spot at the outer edge of the page you are reading.

- **The shelf up close.** Click the bookcase itself (its wood or its crest) or a shelf's tag, and the shelf opens where the Journal lies, at its size, with **Library** on its red ribbon and the study dimmed around it. The books stand cover out on two boards, three to a board, every book the same size, and each looks exactly as it does when you open it: the same painted cover with its title on the brass plate and the picture of its place pressed in gold under it (under a dungeon book's iron bands the plate sits a little lower). On the board under each book is who wrote it and its day. The books stand in groups, each after a wooden marker with the group's name on it: by default the place (**Dungeons** first, then **Out in the world**), so all your Wailing Caverns books stand together, whatever their titles. Two small groups share a board, with a slim upright between them. A group with more than three books is folded: its two newest books stand, and the rest lie in a pile beside them (their own spines, with a tag saying how many more). Click the pile, **SHOW ALL**, the marker or the group's line in the list and the group opens over as many boards as it needs, pushing the rest down; **FOLD** under its marker closes it again. When there are more boards than fit, turn the mouse wheel or click the thin brass bar on the right. A sheet of paper down the left lists every group with how many books it holds; click one to go to it (the first group in view is marked). On the top rail are your shelves as paper tabs, with how many books each holds (**Finished tales**, **Gifts** once a friend has sent you one, and any you made; right-click a tab to rename it, move it left or right or delete it), a **+** tab that makes a new shelf, **Select**, and the search line: type a place, a friend, a boss or a word from a title, and the shelf narrows as you type (a search folds nothing); under the line it offers the places, titles and friends you really have (a title opens its book). **clear** or Escape brings every book back. At the foot: **Show** (**All**, **Dungeons**, **World**, as in the Journal) and **Arrange by** (below). **Select** puts a box on each book: pick several, then **Delete** them with one question (their recordings stay in the Journal). Hover a book to see where and when, who was there and its bosses; click it to open it (it closes back to this view), right-click it for its menu, or drag it onto a shelf's tab to move it there. The brass x in the corner, a click on the wood or the room around it, or Esc returns to the room.
- **Titles on covers.** A title of up to 24 letters (spaces counted) stands whole on a shelf cover's plate. The built-in writer keeps to that and the story template asks your AI for it. A longer title (an older book, a friend's gift) is never refused or changed: it is whole inside the book and in the tooltip, and the small cover shows it whole in smaller letters, or, when even that cannot fit, its first whole words (never cut off with "...").
- **Arrange by.** **Where** (default): by dungeon or zone. **Who was there**: by the friends in each book, most books together first (a book with two friends stands under both; **On your own** last), and the line under each book names the place. **When**: by day, newest first, the days named as in the Journal. **My own order**: drag a book along the boards and it stays where you drop it; books side by side from one place share a marker, and the contents list follows your order. Moving a book to another shelf keeps the arrangement you chose. The same choice is on the brass knob on top of the bookcase and in **Options > Stories > Books on a shelf**; **Find a book...** on the knob finds stories the same way as the search line. Each book is bound in a color for its kind of run, a story you imported this session wears a red ribbon bookmark until you open it, and a book lifts and shows its title, day and place when you point at it; click it to open it. The scroll by the bookcase, **Import a story**, adds a new story or a friend's share code.
- **The open book.** A book taken from the shelf lies closed, front cover up: painted leather in the colour nearest its spine, with brass corners and its title engraved on a brass plate, then where it happened, the picture of the place pressed in gold into the leather, and its party. A dungeon or raid book is bound with iron bands, an open-world book is worn from the road, and a gift is tied with a ribbon. Click the cover (or the next-page arrow, or the mouse wheel) and it turns all the way over on the spine, its marbled inside landing on the other side, and the book lies open across the whole window: a thick book, the same old ledger as the Journal, with its deep fold and stacked page edges, set in a rim of its cover's leather; the thin stacks of pages beside it show how far you've read (the left one grows as you go). A closed book is a little shorter than its pages, like a real one. The first page of a story is its title page: the party scene, the title, the place and the date, with a list of its chapters (click one to go there). Every chapter starts on a page of its own, under its emblem, with a large first letter, and ends before the next one begins. Turn pages with the arrows under the pages, a click on a page (the left page goes back, the right page on) or the mouse wheel, or take a page by its outer edge and pull it over: it follows your hand, goes over when you let go past the middle and falls back before it (a click on the edge turns it). On the first pages the left arrow closes the book to its front cover, and after the last page comes **The End**. The run's numbers (foes, quests, falls) are on its map, under Places. The right arrow then closes the book on its back cover: its leather, with the quill and book pressed into it and the story's summary at the top, in a quiet ink that belongs to that leather (the story's own back-cover words, or a few lines from its opening, always in whole sentences and never over the pressed stamp). The book stays there while your mouse is on it, then goes back to its shelf by itself; a click on the cover puts it back at once. In a narrow window the book shows one page at a time. A page turns like paper: its words leave it, the sheet lifts at its outer edge, bends over the spine with its shadow on the pages under it and lies down on the other side, where the next words appear, so two pages never show on top of each other. The stacks of page edges move with it, a jump through Contents riffles a few sheets, and fast clicks or a spinning wheel are never ignored. In a narrow window the sheet turns away over the left edge. The book lifts off the shelf when you open it and goes back in one move.
- **Buttons (0.8.0).** The open book's buttons are painted icons, each with a tooltip: the round close button (top left) puts the book back on its shelf, and at the top right are the map (when the story's run is kept), the speaker (the dungeon music, on or off), **Contents** and the **Book menu**. The party picture's Enlarge button shows the party in a big window.
- **Soft colours on the page (0.8.3).** Your friends' names in a brighter shade of their class colour, bosses in a brighter crimson and what the world's people say in warm rust; everything else stays dark ink, so a page shows at a glance who is in it. The same for books from the built-in writer and from your AI.
- **Spoken words in italics (0.8.0).** What people say stands on a line of its own in the book's italic type, the way printed books set it apart (the game can't change type in the middle of a line). This works for every story, from your AI or the built-in writer.
- **Book type (0.8.0).** The pages are printed in EB Garamond, a classic book face, with titles and chapter names in IM FELL English small capitals and the date in italics. Both are free fonts shipped with the addon (see [CREDITS.md](../CREDITS.md)).
- **Growing stronger in the book (1.0).** A level up, yours or a friend's, is a small moment in the story, never a number: its words stand in a dark ember ink after a small gold star. Rest the mouse on it to see a card: the step, where and when it happened, what came before it since the last one (evenings on the road, who was there, errands, foes, falls), what came with it, and a small portrait of how they looked then. Every tenth step stands on its own line under a chapter emblem. What the world's people say is written in a greyish purple.
- **The Book menu** (the closed book icon at the top right of the open book) opens two pages of the book itself. The left page holds everything else for the story you are reading: **Share with a friend**, **Copy share code**, **Move to shelf**, **Share as plain text**, **Read outside the game**, **Copy for viewer**, **Re-import**, **Open the run** (only while the recording with the same Run ID is still on your PC) and **Delete story** (a gift has no Re-import or Open the run). The right page holds the story's details, written on lines you can change: its title, dungeon or region, zone, duration, date and party; **Save details** keeps them. The arrow at the foot of the page, Escape, the menu icon or a page turn take you back to where you were reading. In a narrow window the details are a line of the menu, **Edit details**. Only the one who recorded the adventure can change a book's details: a book a friend shared with you is read as it came.
- **Pages:** cream paper by default, with the story's colors inked dark so they read well on paper (each name keeps its class color; the Priest's gray is a slate ink), or **Bright paper** in **Options > Effects > Pages**. **Animations** (the cover opening, page turns, the book closing) can be turned off there too, and **Turning page** chooses how a turning page is drawn: **Bent live** (the default, smoothest) or **Drawn frames** (the same turn from drawn pictures, for a game client on which the bent page looks wrong; a client that can't bend pictures uses it by itself). (The dark night pages of 0.8.0 are gone; a book set to them opens on cream paper.)

Every run shows its own icon (in the Journal, and on a story's title page when scenes are off): one per dungeon and raid (raids in a gold frame), and one per kind of land for the open world (desert, forest, snow, coast, the capitals and more). Every story your AI wrote is there under the title the AI gave it on its first line (`Title: Shadows Over Pyrewood`), with its dungeon or region, duration, date and party.

- **Read** it in game, with gold chapter titles, class-colored party names, crimson bosses and foes, sea-green pets and turquoise places. Bosses get an icon: a skull, a gold dragon for an elite, a silver dragon for a rare.
- **Auto-color.** Names the AI left plain are colored from the run itself: party (with surnames), pets and their species, places, foes, NPCs and quest givers, and items. A name the AI colored once is colored everywhere. It works on stories you already imported too.
- **Share as plain text** copies the story as clean text for Discord or a forum. The story's details (the right page of the Book menu) rename the story or change any other field. **Re-import** replaces the text and keeps your details. **Open the run** jumps to the recording (when the story has one). **Read outside the game** keeps `StoryViewer.html`'s address once you paste it there. **Copy for viewer** hands a story you imported this session to `StoryViewer.html`. **Delete story** asks first (its recording stays).
- **Titles come from the AI.** Both story templates ask for `Title: <name>` on the first line, and Retold names the story from that line, never by guessing. A story without one keeps the run's name until you rename it.
- **Covers from the AI (0.8.0).** The templates also ask for a back-cover summary of the story, which the book shows on its back; older stories keep a few lines from their opening there. The front stays clean: its title, place and art.
- **Fewer colors (0.8.0).** The templates ask the AI to color only people (class colors) and bosses (crimson); everything else is plain prose. The book does the same to every story when it draws a page, older ones too: ordinary enemies, places, NPCs, spells, quotes, loot and deaths are plain ink. Your party's pets keep their sea-green (0.8.0). Item icons, boss skulls and class icons stay.
- **Bosses on hover.** Every mention of a boss in the pages shows the boss when you hover it: its model where the game can draw it, else a soft ink shape, never an empty box.
- **Place icons (0.8.0).** Every dungeon and raid of Forever (the Forever dungeons, Zul'Gurub, Blackwing Lair, both halves of Ahn'Qiraj and Naxxramas too), the capitals and each kind of open-world land has a painted icon. An open-world journey through a land without one shows the road. A new dungeon or raid without one yet gets the plain dungeon or raid icon.
- **Class crests (0.8.0).** The party line on a story's title page and in a book's tooltip on the shelf shows each name with the game's own flat class crest, in its class colour (also a name written with a family name, like "Mortodefame Astu").
- **The party scene** is painted on the page itself (0.8.0): the place's painting fades into the paper, each figure stands on a soft shadow and the names are written in ink. Small brass buttons beside it show the scene before and after, more or fewer of the party and the big window. It shows the same people as the party line, each name on one line in its class colour (a first name, or a shortened one, when the figures stand close). A boss the game can't draw is a soft ink shape.
- **Natural name mix.** The templates ask for a person's full name on first mention in a chapter and the first name after that (the built-in writer does the same). **Options > AI & Copy > Natural name mix** turns it off (full names every time).
- **Small true moments.** The templates ask the AI to plant the small real moments of a run (loot left on a body, a joke, a promise) and call them back later in the story.
- **Stories stand on their own.** Deleting a recording keeps its story and its details.
- **Stories you can trust.** A story is sealed when it comes in: Retold remembers a short fingerprint of its words and of the facts it recorded (bosses, loot, foes, deaths, times). If either changes later, or you change a recorded detail by hand (the date, the length, the numbers, or a party with someone who wasn't there), the title page says **Edited**, in small ink. Renaming people, the title or the place is fine and never marks a book. A story with no recording behind it (pasted on its own) says **Not recorded**. Both notes travel with a shared book. Anyone can change a saved file, so this is honest marking, not proof.
- **Old stories keep working.** Every story knows the format it was written in. A book from an older version is brought up to date the first time you open it (its colors, and old notes like the early Quick Chronicles' pointer to buttons that are gone), quietly, and its original text is kept untouched in your saved data.
- **Story scenes.** Each story opens with its party standing together in front of a painting of the place (a lava cavern, a crypt, a mine, a forest and more; the painting drifts slowly while you read), then its title. Every member is shown as they are, as a likeness, or as a shadow: you appear in 3D in the gear from that run (on your own stories), a companion who is near you right now appears as they are, someone Retold saw the outfit of is a **likeness** (their race in the outfit they wore, on a figure of your own sex, with a default face: the game can't record faces), and everyone else is a pale ink drawing of their race in a glow of their class color. Likenesses show only when most of the party can be seen (you, whoever is near you and those who can be a likeness: 3 of 5); otherwise the others are all ink drawings, and pointing at a likeness says it is one (1.0). **Options > Stories > Likeness figures** turns likenesses off. Every race keeps its true size, so a gnome stands next to a tauren the way they did in game. Your 3D figure stands exactly as tall as the drawing of your race. The party stands as tall as the scene allows: one or two people fill its height, a full party shares its width. **+** and **-** (or the mouse wheel over the scene) zoom, dragging moves the camera any way (up to a face, down to the boots), and a click on the scene or **Enlarge** opens the whole party side by side, each at full size, in a big window you can resize. Click anyone there to see them up close. Someone whose race an older run never recorded stands as a blurred figure until you see them again.
- **Up close.** Click anyone in the scene for their own small window: the figure enlarged (drag to turn a 3D model, mouse wheel or + and - to zoom), their level, sex, race, class and role, what they wore (yours always; your party's with **Record party gear**, which you can turn off in Options > Recording) and the gear each of them really won on the run (won rolls and their own loot, weapons and armor of green quality and up, each drop once).
- **Bosses on hover.** Point at a boss's name in the text and a small window shows the boss. Retold knows how a boss looks from the game's Encounter Journal (by the fight it recorded) and from its own list of the dungeon and raid bosses, so a boss shows even in older stories; a boss it doesn't know yet shows a dark boss shape.
- **Short tales (1.0.1).** After a dungeon, its book also gets a short tale: two pages that stand on the reading stand in the Study (a red badge counts the new ones; the arrows go through the newest five). The left page is the tale, with coloured words to point at for what happened and what was said; the right page is its map on a scroll, which walks on to each scene you point at, the reckoning (how the night went, in words; point at a row for more), the spoils and the party. Point at a name for what you know of them; click it for their figure (click again, or leave it ten seconds, to close it). In a tale told by the built-in writer (1.0.4), a friend's quoted line and the narrator's words for an argument are such words too: they open what was really said around them, line by line, with the swearing left out. A closed book's cover offers its short tale on a card at its left; click the book itself for every page. **Options > Short tales** has the next day's note and up to four rows of the reckoning to choose.
- **Signed in ink (1.0.1).** Every book of yours ends on **The End** signed in ink. **Sign by hand**: draw your signature with the mouse on your letter or in **Options > General > Your signature**, and your books end with it, its strokes touched up a little as a quill would leave them (the shape stays yours). With nothing drawn, a book is signed with your first name and the first letter of your last ("Elaini S."). A book a friend gives you ends with their signature.
- **Larger type (1.0.1).** **Options > Effects > Book text size** makes the words in a book **Large** or **Larger** for easier reading; the pages flow again, so the book simply has more of them.
- **The music of the place.** Off by default. Turn it on with the speaker at the top of the open book, or in **Options > Effects > Music in the book**, and while a story's book is open the game's own music plays softly (at your music volume): the dungeon's music for a dungeon or raid story, and the music of the land for an open-world story (forest, plains, desert, mountains, the capitals and more). The game's music comes back when you close the book. If the game's own music is off or at zero, the speaker's tooltip says so.
- **Just the written book.** Turn off **Options > Stories > Story scenes** and the book is only its written pages: no scenes, no models and no music.
- **Items, in-world.** Since 0.7.1 the AI never writes full item names in the story. It describes an item in its own words, written in the item's rarity color (green, blue, purple, orange) after its icon; hover the icon or the words in game to see the real item. `StoryViewer.html` shows the icon with a glow (a small drawing of the kind of item: a sword, a bow, a shield, cloth, plate, a gem and so on). Older stories that name items still get icons and colors.
- Make the Retold window bigger and the book grows with it.


---

## Screenshots and export

- **Auto screenshots** on boss kills and level ups, combat-safe and capped per run. **Options > Recording > Auto-screenshots** picks **Dungeons** (the default), **Everywhere** or **Off**. A moment you mark takes a picture only when **Picture when I mark a moment** is on (off by default; also the tick on the quill's right-click menu).
- **Your own screenshots** taken with Print Screen during a run join it, with a caption such as "Fighting Hogger in Elwynn Forest".
- Each shot is listed in the Full Log with its own ID, for example `[Shot TPX8OK-2]` (the Run ID and the shot's number), so a marker always points at the right run's picture. The story templates ask the AI to pick only the shots that fit the story and copy each marker exactly. The in-game reader hides these markers.

**Read stories in your browser:** open `StoryViewer.html` in `Interface\AddOns\Retold` (double-click it, or drag it onto your browser). It is a plain web page that works offline and needs nothing installed. The page shows its own address with a **Copy** button: paste that once into **Book > Read outside the game** in the Story Book, and the game hands it back to you whenever you want to open the page again. Can't find the folder? **Read outside the game > Folder path** shows where it is inside your World of Warcraft folder.

1. The first time, click **Choose WoW folder** and pick your `_forever_` folder (for example `C:\Program Files (x86)\World of Warcraft\_forever_`). Chrome and Edge remember it, so later you only click **Refresh**.
2. Click a story to read it with its screenshots in place, **Save story** to keep it as one web page with the pictures inside (it goes to your Downloads folder), or **Print / Save as PDF** for a clean printed page (pick "Save as PDF" as the printer).

- **When stories appear:** the game saves your stories to disk when you log out or switch characters, so older stories are always there. For a story you imported this session, open it and click **Book > Copy for viewer**, press `Ctrl+C`, and paste it into **Paste a story** on the page.
- **If the folder is refused:** Chrome and Edge won't open folders under `Program Files`, and Firefox can't remember folders. Then open **Other ways** and use **Choose Retold.lua** (this one file loads every story; Chrome and Edge remember it too, so later you only click **Refresh**) (in `_forever_\WTF\Account\<your account>\SavedVariables`) and, to save pictures with a story, **Choose Screenshots folder**. You can also drag the `_forever_` folder onto the page.
- **Finding the pictures:** the page finds each screenshot by the file name the game gave it, whatever time zone your browser reports (Firefox's privacy mode reports UTC). A picture it can't find shows a note with its file name instead of a blank.
- **Timeline.** Above each story, a bar shows the run's big moments (bosses, wipes, deaths, quests, levels, places, shots and notes). Drag along it, or click **Play** to step through them with the screenshots.
- **Screenshot format:** browsers show the game's default JPG screenshots. If your game saves TGA, the Book menu offers **Use JPG screenshots**.
- **Power users:** the full source also has `Export_Stories.bat`, which writes every story, its plain text and its Full Log to `_forever_\Ink and Ember Stories\` in one go (Windows PowerShell).

The one-line viewer tip at the bottom of the shelf can be closed (bring it back in **Options > Stories**).

---

## Sharing a story

Give a finished story to a friend who also has Retold 0.7.0 or newer. It arrives as a real book on their **Gifts** shelf, with its chapters, emblems, party, bosses and its map (1.0.1: **See the way**, and the map beside the book), and you named as its author.

1. **Right-click a book** on your shelves and pick **Share with a friend...** (or open it and use **Book > Share with a friend...**). Or **right-click the player** in game (their portrait, their name in chat or in your friends list), pick **Send a book** and then the book: it shows **has Retold** when their copy already said hello this session. Like **Add as companion**, it is left out inside dungeons and raids, and **Options > Companions > Send a book (right-click)** turns it off (**Add as companion (right-click)** has its own switch).
2. **Pick who gets it:** your target, your group, your online friends (also Battle.net friends playing Forever on your side) and guild members are listed; or **Type a name...** (the first name is enough: Forever whispers the character name, so `Morai Galeclaw` goes to Morai). A name you type fills in from those people as you type. Retold first checks that they are online and have Retold, and tells you in chat if not; if they have an older Retold, it says so and their copy tells them to update.
3. **They get a popup:** **Accept Tome**, **Decline** or **Block Scribe**. If they accept, the book lands on their Gifts shelf, and your chat says it arrived.

**Share code.** Not online together, or want to post it? Right-click the book and pick **Copy share code** (or open it and use **Book > Copy share code**): press `Ctrl+C` and send the text any way you like (Discord, a forum, a letter). Anyone with Retold 0.7.0 or newer pastes it into **Import a story** (the scroll by the bookcase) and the book lands on their Gifts shelf.

- By default you get offers only from friends, guild and group, and you accept each one. **Options > Privacy > Story sharing** sets **Off**, **Friends, guild, group** or **Anyone**, and **Blocked Sharers** lists and unblocks anyone you blocked.
- Books go only out of combat and outside dungeons and raids, and a transfer pauses while the game holds addon messages back. A small story takes a few seconds.
- A book you already have from the same friend asks **Replace** or **Keep both**.
- What a book carries: the story's text and title, its dates and place, the party's names, classes, races, roles, gear and outfits, the boss names, and whether the story was recorded and edited (with a fingerprint of its words, so a book changed on the way shows **Edited**). Never screenshots, chat, notes or your recordings.

**A friend starts a book.** When someone in your group who also has Retold starts recording a book, a quiet note says so ("Mushram started a book of this dungeon"), and theirs says so when you start one. Only that a book began is sent, and several friends starting together make one note; **Options > Privacy > Party book notes** turns it off.

---

## Privacy

- **Everything stays on your PC**, in your WoW SavedVariables. Retold has no internet access. No account, email or real-world personal data is collected.
- **Update notices.** Retold sends only its version number (for example `V 0.6.3`) to your group and guild through the game's addon messages (and to a player you try to share a book with who doesn't answer, so an older Retold on their side asks them to update), and tells you once a session when someone has a newer version. It never sends chat, recordings, stories or notes. Turn it off in **Options > Privacy > Update notices**; then nothing is sent or read.
- **Party book notes.** When you start recording a book while in a group, Retold tells the other Retold copies in your group (party, raid or dungeon group) that a book began and of what kind (a dungeon, a raid or an adventure), through the game's addon messages, and theirs shows a quiet note such as "Mushram started a book of this dungeon" (a book that begins by itself from time in a party is told only once it is kept, never while it may still be dropped; several friends starting together make one note, once per group). Nothing else is sent, never chat, and players without Retold see nothing. Turn it off in **Options > Privacy > Party book notes**; then nothing is sent or read.
- **Questions.** Dungeons are recorded by themselves unless you choose Ask on entry or Never (**Options > Recording**). Only a run with something in it becomes a book by itself; the rest wait in your Journal. Retold never starts a recording because of chat.
- **People you meet.** Retold remembers the people you really met (a group or dungeon together, a real conversation, a big trade or gift, a duel; crafting services only if you turn them on) for 30 days, or for good once you add them as a companion: their name, class, race, level and guild, when and where, which of your characters met them, and how often. Only the counts and times are kept, never a word of chat and never what was traded, and it stays on your PC. **Options > Who to remember** turns the whole thing or each kind off, sets the amounts and days, and has **Forget everyone I haven't added**. A companion you add also keeps their race and sex, for their portrait in Companions.
- **Letters from your travels.** From the same counts and from your own books and recorded runs, Retold notices the people you were close to (a whole dungeon together, time together on two different evenings, or two books together) and leaves their names as letters on your Companions book, with the places, days, bosses and items you shared and a line they said in your party that your Full Log or book already kept. Nothing new is recorded for this. Whom you passed over with **Not this one**, and when you read the letters, are kept so they are not suggested again. Nothing is asked of them or sent. **Options > Who to remember > Suggest new companions** turns the letters off.
- **Your road.** Each time one of your characters grows a level, Retold keeps a short note of it, also while nothing records: the level, when and where, who was in your group, what it came right after, and how you looked. For the companions you added, it keeps the level the game shows for them in your group, your friends list or your guild list (only the level and the day when you were apart). **Options > Recording > Keep my road** turns it off.
- **Time in a party.** When you travel in a party outside a dungeon, Retold keeps the last minutes of group chat, and who joined, in memory only. After a minute and a half together it starts recording the outing by itself, without asking. When the party parts, an outing with real talk or deeds becomes a book (the note has Forget); a quiet one stays in your Journal under Not bound with no book; one under five minutes is deleted. While a friend in your party is away from you, it notes only where they went, a level or a fall, as the game shows it for your own group. A dungeon recorded right after begins with those minutes. **Options > Notifications > Record party outings** turns it off; then nothing is kept.
- **Story sharing.** A book you share goes only to the one friend you name, as addon whispers through the game. It carries the book as you see it: the story's text (with the closing chapter from your My character journal, if the book has one), title, dates, place, the party's names, classes, races, gear and outfits, boss names, your signature (written or drawn), whether the story was recorded and edited, and its map (1.0.1: the way you walked and the moments it marks, such as places, bosses, deaths and quests), never screenshots, chat or notes. You are asked before every book you receive (Accept, Decline or Block); by default only friends, guild and group can offer one, and **Options > Privacy > Story sharing** can turn it off.
- **Share books for research.** In the **Feedback** box, **Share books** lets you tick adventures and copy them as plain text parts (the recording, its book and, when you have one, an AI telling), to paste yourself into an issue on the public feedback page. Other players' names become stand-ins (Friend A, Friend B) unless you tick keep; whispers, out-of-character chat, your journal, signatures, screenshots and other players' RP profile text are never in it. Retold only shows the text: nothing is sent or saved.
- **Marked moments.** While a run records, the moments you mark keep the lines said around them, the place and the time. Retold also marks some moments by itself, quietly: a boss down, a fall, a wipe, a level, an epic find, and a burst of laughter after something said in character. To find the laughter it reads the party, say and emote lines the run already keeps (never whispers or OOC). All of it stays on your PC; **Options > Recording > Mark moments by themselves** turns the automatic ones off.
- **My character.** The journal entries you write on the My character page (Companions) are kept on your PC, one journal per character. The newest of them (about 600 letters) go into your copies and Full Logs, and only reach your AI when you paste them. The entries you write during a run or the day after close that run's book as its last chapter, and a book you share carries that chapter too. Each slice tab's **My character** switch and **Options > Recording > Who people are, as played** leave them out.
- **Strangers in your books.** When someone outside your party mattered on the way (they share your family name, you whispered back and forth for a while, or they made a real fuss of you), the built-in book says so in one line, by their first name only. Retold counts only that whispers and emotes went each way, from the run's own log; what a whisper said is never read, told or quoted. A thank you for a buff or a single wave never counts. A book you share carries that line. **Options > Recording > Strangers in my books** turns it off.
- **RP profiles.** If you use Total RP 3 or MyRolePlay, Retold reads the roleplay profiles that addon already received (a title, what they are doing now and the start of their description) and your own. It never asks anyone for a profile, never sends anything and never changes that addon's data. It keeps a short copy (and your own Total RP 3 notes on them) for your companions and the people you met, and a recording keeps one short line per party member. **Options > Privacy > Read RP profiles** turns it off and deletes the copies.
- **Chat leaves your PC only when you paste it** into your own AI tool, and that tool's privacy terms apply then.
- **Use only what you want.** RP Copy keeps recent chat in memory only (never saved) for the Copy page, and `Ctrl+C` stays the game's unless you turn it on. With RP Copy off (also **Options > AI & Copy > RP Copy**), the Copy view, `Ctrl+C`, slice tabs, the chat it keeps for the copy, Nearby companions and the RP reply template don't run at all.
- **Your choice of what is kept.** **Options > Privacy** has a switch per kind of chat: say, yell and emotes; whispers; party and raid chat; guild and officer chat; world channels; NPC dialogue. Out-of-character chat is never kept in a recording.
- **What Retold records:** recent chat in memory for RP Copy (only while it is on, cleared on `/reload`), dungeon and party-outing recording (by themselves unless you choose otherwise), screenshots in runs (auto screenshots in dungeons by default, a picture with each moment you mark only if you turn that on, and your own Print Screen shots), companion updates from chat, the companions you see nearby (in memory only), the people you really meet (above), when you last saw each companion (for the met again note), a debug log of Retold's own errors (never chat), up to 20 error reports and a self-check of the addon's own windows and animations (and which of the game's own frames, sounds and fonts your client has) kept between sessions for `/retold debug` (**Options > Privacy > Keep error reports**), the moments you mark (and the ones that mark themselves: to find a burst of laughter Retold reads the party, say and emote lines the run already keeps, never whispers or OOC; **Options > Recording > Mark moments by themselves**), the gear you wore when a run began, each party member's race and sex (for their figure in the story scene), your outfit (its transmog appearances, read at the start of a run and of each boss), and the gear and outfit each party member wore (**Record party gear**, on by default: while a run records, Retold inspects each member once, out of combat and in range, exactly like the game's own Inspect, and keeps it on your PC only). **You can turn Record party gear off** in **Options > Recording**, and then nobody is inspected. While a run records it also keeps the way you went (your place on the game's map every few seconds outside dungeons, kept as roads, the stops where you stayed and what you did there, and flights; inside a dungeon the game hides your place, so only the floor you are on and each boss fight are kept), where your party members were outdoors (only when the game shows them on your map) and, once a minute and at each boss fight, a rough picture of the party (each person's health and mana in a few steps, never numbers, and how long since a rest), for the run's map. All of it stays on your PC and is never sent: **Record the way**, on by default, turns it off in **Options > Map**. The setup keeps to the basics (recording dungeons and party outings by themselves, screenshots, the book button) and names what else is on (the chat RP Copy keeps in memory for the Copy page, party gear, the way, professions in open-world runs, the people you meet, the RP profiles your RP addon already has, update notices, party book notes, error reports); every one of them has a switch in Options.
- **Who finished a foe.** When a boss or a named foe falls in a recording, Retold notes who finished it: your own last blow from the game's "You have slain" line, else the friends in your party who had it targeted as it fell, told as shared ("Thal and Mira brought it down"). It reads only your party's targets, on your PC, and counts nothing. It is part of the fights in the Full Log and goes off with them (**Options > Recording > Full Log keeps: Fights and kills**).
- **Professions.** In an open-world recording, the Full Log gets one line per sitting at a profession: how long you fished, gathered or crafted, where, what you made or gathered (the three items you got most of) and how far your skill rose. Nothing of it is sent. Turn the **Professions** group off in **Options > Recording** and none of it is kept.
- **The combat log is never read.** WoW: Forever blocks addons from it, so Retold never touches it.
- **StoryViewer.html runs only in your browser.** It works offline, can't connect to the internet (its security policy blocks it), and reads only the folder or files you choose. Your stories and screenshots never leave your PC. A folder you choose is remembered by your browser only.
- **Delete everything** with `/retold wipe` or **Options > Privacy > Delete All Data** (click twice). It removes every recording, story, companion and setting and reloads the UI. Deleting `Retold.lua` in your SavedVariables folder does the same.
- `/retold setup` shows the setup again. A later version that adds a new choice shows only the new ones (this version brings the whole new letter once to everyone who set up before, with their choices kept).

---

## Slash commands

| Command | What it does |
|---|---|
| `/retold` (also `/inkember`, and `/ink` unless another addon has it) | Open the Retold window |
| `/retold <instruction>` | Open the window with a one-time instruction for the AI added to the snapshot |
| `/retold quick` | Quick-copy the last used slice |
| `/retold capture` | Save or update your target (player, NPC or pet), or mouseover, or last whisperer, as a companion |
| `/retold companions` / `/retold adventures` / `/retold book` | Open the window on that view |
| `/retold start` | Start recording an adventure |
| `/retold mark [words]` | Mark this moment in the active run (the last half minute), with your words if you add any (also `/retold note`) |
| `/retold map` | The map of the run that records, else of your last run, with the party page (also `/retold way`) |
| `/retold pause` / `/retold resume` | Pause or resume recording |
| `/retold end` | End and save the active run (also `/retold stop`) |
| `/retold options` | Open Options (also `/retold config`) |
| `/retold setup` | Show the privacy note and setup choices again (also `/retold privacy`) |
| `/retold firstrun` | Meet Retold again as a new player: the sealed welcome letter and the guide (your settings, stories and recordings are kept) |
| `/retold wipe` | Delete all Retold data, after a confirmation |
| `/retold feedback` | Where to send ideas and bug reports: the link to copy, and the bug report on its own button (also `/retold bug`) |
| `/retold debug` | Open the debug report to copy into a bug report (`/retold debug clear` empties it, `/retold debug verbose` adds extra detail until you log out) |
| `/retold clear` | Clear the session chat, combat, NPC and loot buffers |
| `/retold btn` | Show or hide the book button (minimap or floating) |

The window: drag its wooden frame, any empty part of the room, or the top of an open book to move it (hold **Alt** to drag it from anywhere), and the bottom-right grip to resize it (it keeps the painting's shape). A window you have never resized opens at a little under half your screen's width, on any screen; a size you chose is kept. Right-click the grip to reset size and place. `Esc` goes one step back, and closes the window from the study.

## Keybindings

Retold can set one key itself: **`Ctrl+C`** copies the scene when no text box is focused. It is off until you turn on **Ctrl+C copies the scene** in **Options > AI & Copy** (players from before 0.8.0 keep what they had), and it is set only while RP Copy is on.

Every other action is in **Esc > Options > Keybindings > AddOns > Retold**, with no key until you pick one: Open / Close Window, Quick Copy, Capture Target, Mark this moment, Start, Pause / Resume and End Recording. In 0.6.1 Retold's own keybind page was removed, so keys you set there (including the old `Shift+C` for Capture Target) need to be set again in the game's Key Bindings.

<details>
<summary><b>How Ctrl+C copying works</b></summary>

WoW addons can't write to the clipboard. Retold puts the snapshot, selected, in a hidden box, and your own `Ctrl+C` copies it. Pick the style in **Options > AI & Copy**. **Ask for an instruction on Ctrl+C** (also there) opens a one-line box first: type what the AI should do ("make it flirty") and press `Ctrl+C` right there. Pressing `Ctrl` selects the scene with your instruction, so the `C` copies it: one `Ctrl+C`, no Enter and no second press. `Esc` copies without an instruction. (The game only copies text that is selected in a text box, which is why the box is needed at all.)

- **Instant.** Hold Ctrl a moment and Retold gets the box ready, so `Ctrl+C` copies on the first press. If you hold Ctrl a moment before another Ctrl shortcut (Ctrl+1 and so on), that press can be taken by the copy box, so Instant suits players with no Ctrl key binds. If you press `Ctrl+C` very fast, the first press gets the box ready and a second copies.
- **Copy box** (default since 0.6.3). `Ctrl+C` shows the snapshot, already selected, in a small box. Press `Ctrl+C` there to copy it, and the box closes by itself. Use it if Instant doesn't copy on your PC. Retold also falls back to this box by itself when the hidden box can't take the text.

Instant works in combat too. If a copy doesn't land, `/retold debug` shows the last copy attempt.

</details>

---

## Your data

- **One file for the account:** all your characters share it, and each one sees only its own books and runs in game (`StoryViewer.html` shows them all).
- **Where it is:** everything Retold keeps is one file, `_forever_\WTF\Account\<your account>\SavedVariables\Retold.lua` (the game keeps the one before it as `Retold.lua.bak`).
- **When it is saved:** no addon can write to disk while you play. The game saves the file when you log out, switch characters or exit the game normally. If the game crashes, what happened since you logged in is lost (an interrupted recording is offered again from the last save). After a big run or a new story, logging out once keeps it safe.
- **Back it up or move it to another PC:** with the game closed, copy `Retold.lua` somewhere safe, or into the same folder on the other PC. Copying it back brings everything back: stories, recordings, companions and settings.
- **Read your stories outside the game:** `StoryViewer.html` in the addon folder shows every story with its screenshots, saves one as a web page, and prints it or saves it as a PDF (**Print / Save as PDF**). See **Screenshots and export**.
- **A smaller file:** once a run has its story, Retold drops the stored copy of its Full Log text (the Full Log is built again from the run whenever you open it), and the self-check notes the file's size.

## Reporting bugs

**Options > Privacy > Report a problem** shows the report to copy and where to send it (an issue on the public feedback page on GitHub).

Retold keeps a small debug log (about 300 lines) of its own errors, blocked actions and run events, plus up to 20 error reports that last between sessions, a check of what your game client supports, and a self-check of its own windows, menus and animations (which opened and closed, which really played; the last 5 logins). A few seconds after login it also looks up, out of sight, which of the game's own frames, buttons, sounds and fonts your client has, and notes the answers in the self-check; nothing is shown or played. When you log out, the log ends with a short report of that session: what opened and played, the study's light and weather, the book fonts, how the party figures were framed, places with no icon of their own, and each error with its file and line. It never stores chat. Retold also has a page in the game's **Options > AddOns** that opens its own Options.

**Ideas and bug reports are welcome.** In game, open **Feedback** (the book button's right-click menu, **Options > General**, or `/retold feedback`). Its **Feedback** button shows the link to copy, and **Copy bug report** shows the bug report on its own. An addon can't open a browser, so copy the link from there.

1. Open **Feedback** and click **Copy bug report** (or type `/retold debug`). The report is selected: press `Ctrl+C`.
2. Open an issue on [the public feedback page](https://github.com/azaxyno/Retold/issues/new/choose) (Bug report or Suggestion). Say what you were doing and paste the report. Comments on CurseForge are read too.
3. Chasing something odd? Type `/retold debug verbose`, reproduce it and copy the report again.

If the game shows a "blocked from an action" popup, `Logs\taint.log` in your game folder names the file and line. Attach it too.

---

## Installation

1. Download Retold from [CurseForge](https://www.curseforge.com/wow/addons/rpchronicler) (the CurseForge app installs it for you), or download the zip there and unzip it into your AddOns folder, so the folder is named exactly `Retold`:
   ```
   World of Warcraft\_forever_\Interface\AddOns\Retold\Retold.toc
   ```
2. Restart the game, and enable **Retold** on the character select AddOns screen.
3. Log in. The setup opens once, as a sealed letter. Then type `/retold`.

---

## Credits

LibDeflate (Haoqian He, zlib License) compresses shared books. The Story Viewer's title font (Cinzel, OFL) and the book's fonts are listed with their licenses in [CREDITS.md](../CREDITS.md).

## License

The source code is GPL-3.0. The artwork is All Rights Reserved and is not under the GPL. See [LICENSE](../LICENSE).
