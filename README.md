<h1 align="center">Retold</h1>

<p align="center"><b>Your adventures with friends, bound as books.</b></p>

<p align="center">
  <a href="https://www.curseforge.com/wow/addons/rpchronicler"><b>Download on CurseForge</b></a>
</p>

<p align="center"><img src="docs/the-study.jpg" width="720" alt="The study: a bookcase of your books, a round table with a journal and a quill, an armchair and a fireplace"></p>

<p align="center">
  <img src="docs/the-library.jpg" width="355" alt="The Library: your books on wooden shelves, sorted by place">
  <img src="docs/the-book.jpg" width="355" alt="An open book: a chapter of a dungeon story with the party's names in colour">
</p>

---

Retold is an addon for **World of Warcraft: Forever**. It remembers your adventures the way you lived them: who was there, what was said, why the wipe happened. Then it tells them back as illustrated books that you read by the fire and share with the friends who were there.

- **Version:** 1.0.4a test build (interface `16001`, WoW: Forever)
- **Saved data:** `RetoldDB`, on your PC only

## What it does

- **Every adventure becomes a book.** Dungeons and longer outings with your party record by themselves. Quests and other open-world adventures record when you start them. When a recording ends, Retold writes its book and puts it on your shelf. There is nothing to set up.
- **The short tale.** Each run opens as a two-page spread: the tale on the left, and a scroll map of the way you went with the best finds on the right.
- **Read along.** Let the short tale play scene by scene, and click a telling to see the talk behind it.
- **The full book.** A chronicle in chapters, with pages that turn, your party standing in the scene, a painted emblem on every chapter and bosses you can point at.
- **The study.** One room for everything: the bookcase with your Library, the Journal of your runs on the table, your Companions and the letters from your travels.
- **Reading by the fire.** Turn it on in Options and, when you go away from the keyboard, the study opens and reads one of your books by the fire.
- **Mark the moments that matter.** Click the quill when something happens and the book gives that moment its own scene.
- **Share a book.** Send it to a friend who has Retold, or give anyone a share code. `StoryViewer.html` shows your stories with your screenshots in a browser, offline.
- **Optional: a richer telling with your own AI.** Retold writes every book by itself. If you like, copy the same adventure into your own AI chat with the ready-made templates, paste the answer back, and the book is rewritten as a fuller telling. For roleplayers, the Copy page does the same for the live scene.

Raid books are still to come.

## Privacy

- **Everything is made and kept on your PC.** Your books are written by the addon itself, on disk, in your WoW SavedVariables. No account, no API key, no internet access.
- **What Retold sends to other players**, through the game's own addon messages, and nothing else:
  - its version number, to your group and guild, so you hear about updates (can be turned off);
  - a quiet note to other Retold users in your group that a book began (can be turned off);
  - a book you choose to share, to the one friend you name, who has to accept it.
- **It never writes in chat** and never speaks for you.
- **The AI is your own tool.** Text reaches it only when you copy and paste it yourself.
- **You choose what is kept.** Options > Privacy has a switch for each kind of chat, and out-of-character chat is never kept in a recording.
- **Delete everything** with `/retold wipe` or Options > Privacy > Delete All Data.

The full list of what is recorded is in the [guide](docs/GUIDE.md#privacy) and in game under `/retold setup`.

## Installation

1. Install **Retold** with the CurseForge app, or download the zip and unzip it into your AddOns folder so that this file exists:
   ```
   World of Warcraft\_forever_\Interface\AddOns\Retold\Retold.toc
   ```
2. Restart the game and enable **Retold** on the character select AddOns screen.
3. Log in. A short setup opens once. Then type `/retold`.

If you still have an old `RPChronicler` folder in AddOns, delete it.

## Slash commands

`/retold` also answers to `/inkember`, and to `/ink` when no other addon uses it.

| Command | What it does |
|---|---|
| `/retold` | Open the study |
| `/retold book` | Open the Library (also `stories`) |
| `/retold adventures` | Open the Journal of your runs (also `runs`) |
| `/retold companions` | Open Companions |
| `/retold start` | Start recording an adventure |
| `/retold mark [words]` | Mark this moment in the run that records, with your words if you add any (also `note`) |
| `/retold pause` / `/retold resume` | Pause or resume the recording |
| `/retold end` | End and save the recording (also `stop`) |
| `/retold map` | The map of the run that records, or of your last run (also `way`) |
| `/retold options` | Open Options (also `config`) |
| `/retold setup` | Show the privacy note and the setup choices again (also `privacy`) |
| `/retold firstrun` | Meet Retold again as a new player; everything you have is kept (also `newplayer`) |
| `/retold news` | Show what is new in this version (also `whatsnew`) |
| `/retold feedback` | Where to send ideas and bug reports (also `bug`) |
| `/retold debug` | Open the debug report to copy into a bug report (`debug clear`, `debug verbose`) |
| `/retold quick` | Copy the live scene with the last used slice |
| `/retold capture` | Save your target as a companion |
| `/retold clear` | Clear the session's chat buffers |
| `/retold btn` | Show or hide the book button |
| `/retold wipe` | Delete all Retold data, after a confirmation |

Keys can be set in Esc > Options > Keybindings > AddOns > Retold.

## More

- **The full guide:** [docs/GUIDE.md](docs/GUIDE.md)
- **Bugs and ideas:** [the feedback page](https://github.com/azaxyno/Retold/issues/new/choose). In game, `/retold feedback` gives you a report to paste.

## License

Retold has two licenses. The details are in [LICENSE](LICENSE).

- **Code: GPL-3.0.** The source (`.lua`, `.xml`, `.toc` and the packaging files) is under the GNU General Public License v3.0. You may share and change it, as long as what you share stays under the same license, with its source and its notices.
- **Artwork: All Rights Reserved.** The illustrations, book and parchment textures, room and scene art, map drawings, emblems, icons and the logo belong to the author. They may not be copied, redistributed, changed or reused in other addons or projects without written permission. A fork of the code must bring its own art.

The fonts (SIL Open Font License) and LibDeflate (zlib License) keep their own licenses, listed in [CREDITS.md](CREDITS.md).

World of Warcraft is a trademark of Blizzard Entertainment, Inc. Retold is a fan-made addon and is not affiliated with or endorsed by Blizzard Entertainment.
