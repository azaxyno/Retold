# Credits & Third-Party Licenses

Retold's source code is licensed under the GNU General Public License v3.0. Its artwork is All Rights Reserved and is not under the GPL. Both are set out in LICENSE. The third-party parts below keep their own licenses.

The scripts named below under `Dev/` are the author's own art-cutting tools. They are kept with the private working copy and are not part of the public repository.

## Cinzel (Story Viewer title font)

- **Source**: https://fonts.google.com/specimen/Cinzel
- **Copyright**: Copyright 2020 The Cinzel Project Authors (Natanael Gama)
- **License**: SIL Open Font License 1.1 (https://openfontlicense.org)

A small ASCII subset of Cinzel is embedded in StoryViewer.html for story titles. Since 0.8.1 Cinzel Bold (`Media/Fonts/Cinzel-Bold.ttf`, license text beside it in `OFL-Cinzel.txt`) is also the type of the titles on the book spines, and the shelves' brass tags.

**Altered:** the bold weight is taken from the variable font as a fixed font, and cut down to the Latin letters the game can show; nothing else is changed.

## Crimson Pro, Pinyon Script and IM FELL English SC (the book's type)

- **Crimson Pro**: https://github.com/Fonthausen/CrimsonPro. Copyright 2018 The Crimson Pro Project Authors. Used since 1.4 for the pages of the book, the study's desk journal and the letters (medium, medium italic, semibold and bold). SIL Open Font License 1.1; the license text is beside the fonts in Media/Fonts (OFL-CrimsonPro.txt). Altered: cut down to the Latin letters the game can show; nothing else is changed.
- **Pinyon Script**: https://github.com/SorkinType/Pinyon. Copyright 2024 The Pinyon Project Authors. Used for signatures, written in ink (1.0.1).
- **IM FELL English SC**: https://fonts.google.com/specimen/IM+Fell+English+SC. Copyright (c) 2010, Igino Marini. Used for titles in the book.
- **License**: SIL Open Font License 1.1 (https://openfontlicense.org). The full license texts are next to the fonts in `Media/Fonts`.

**Altered:** each font is cut down to the Latin letters the game can show (a smaller file); nothing else is changed.

## Book art

The shelf and book textures in `Media/Book` (leather, gold trim, parchment, wood, wall, corners, flourish) are our own, drawn by code in `Dev/book/make_book_art.py`. The book uses the game's own spellbook sounds (and the game's Morpheus and Friz Quadrata fonts where a client can't load the shipped ones).

## Story scene paintings and boss looks (0.6.8)

The paintings of places behind the story scenes (`Media/Scene/bg_*.png`) were painted for Retold and are part of it; `Dev/scenes/cut_backdrops.py` cuts them from their sheet (0.8.0). The boss list in `SceneData.lua` holds only the game's own ID numbers for each boss (its NPC and display IDs). The book's music is the game's own, played by file ID.

## LibDeflate (0.7.0)

- **Source**: https://github.com/SafeteeWoW/LibDeflate (v1.0.2)
- **Author**: Haoqian He (SafeteeWoW)
- **License**: zlib License (the full text is at the top of `Libs/LibDeflate.lua`)

Compresses shared books (Story sharing) and makes share codes. **Altered:** the command-line test part at the end of the file is removed, and the library is handed to Retold's own table instead of a global; the notes at the top of the file say so.

## Library art (0.7.0)

The key in `Media/Book` is our own, made by `Dev/book/make_ui_art.py`.

## The painted book, chapter emblems and place icons (0.8.0)

The leather covers, the marbled endpaper, the cream paper and the book's icons in `Media/Book`, the chapter emblems in `Media/Emblems` and the place icons in `Media/Icons` were painted for Retold and are part of it. `Dev/book/make_book_paint.py` cuts them from their sheets and sizes them; the black leather is made there from the navy one, and the shadow in the fold and the page edges are drawn by the same script. The bookcase's spines, shelf tags, sort knob and arrows in `Media/Shelf`, the back covers, cover bindings and scene buttons in `Media/Book`, the party scene pages in `Media/Scene/page_*.png` and the newer place icons were painted for Retold too; `Dev/book/make_bookcase_art.py` cuts and sizes them.

The frames of the turning page (`Media/Book/turn.png`) are our own, drawn from the book's paper by `Dev/book/make_page_turn.py`.

## The paper windows (0.8.0)

The ledger open on the desk (`Media/Paper/journal.png`) was painted for Retold and is part of it. `Dev/book/make_paper_art.py` takes its painted lines off and crops it; it also makes the brass button and the scroll grip from the study's brass plate, and draws the ink tick box.

## The study (0.8.0)

The study's moving pictures in `Media/FX` (the fire burning high and low, the candle flames, the rain, the fog, the motes, the glow, and the mist and smoke of reading by the fire), the Library's pieces in `Media/Shelf` (the book spines, the bookcase's front, the unfinished books, the shelf tags and the place stamps) and the brass pieces (the quill, the wax seal, the ring, the flourish, the dropdown's arrow) were made for Retold and are part of it. `Dev/room/make_room_art.py` and `Dev/room/make_motion_art.py` cut them to the sizes the game wants and lay out the painted frames of the fire, the candles and the rain as sheets the game flips through.

## The ink figures and the seal (0.8.0)

The ink drawing of each race (`Media/Shadows/*.png`) was painted for Retold and is part of it. `Dev/art/make_ink_figures.py` cuts each one from its sheet and stands it where the race's old cut-out stood. The cracking seal (`Media/Paper/sealcrack.png`) is drawn by `Dev/book/make_seal_crack.py` from the study's own wax seal.

## The way map (0.8.0)

The map's old paper, its ink marks and the numbered stop (`Media/Map/`) are drawn by `Dev/map/make_map_art.py` and are part of Retold. Outside dungeons the map shows the game's own map of the zone, read from the game at the time; nothing of it is copied into the addon.

## The study's banners (1.4)

The two faction crests on the study's chimney banners (the lion and the Horde's crest) are Blizzard Entertainment's marks, shown as the player's faction badge. The banners' cloth, the neutral banner and the rest of the study were painted for Retold.
