local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE ROOM'S THEME (0.8.0). Everything about how the room looks lives
-- here and nowhere else: which pictures are drawn, where each object of
-- the painting is, how the bookcase is measured and which spines stand on
-- it. The code (UI_Room.lua and the files after it) only knows the names
-- used here ("ledger", "key", "boards", ...).
--
-- A new style for the room is a new folder of pictures and a new table
-- like `study` below, then UI.ROOM_THEME pointed at it. No code changes.
--
-- Places are shares of the painting: x and y from its top-left corner,
-- w and h of its width and height (0 to 1), so they hold at every window
-- size. The pictures come from Dev/room/make_room_art.py.
-- =========================================================
local ART = "Interface\\AddOns\\Retold\\Media\\Room\\"

local study = {
    name = "The study",
    art = ART,
    -- the painting's shape (width / height); the window keeps it
    aspect = 1.6,

    -- 0.8.1: the study is painted twice, by day and by night, as one
    -- picture lit two ways. The night one lies over the day one, as
    -- strong as the night is; dusk and dawn are the two mixed, warmed by
    -- the low sun (`warm`, multiplied over the whole room).
    painting = { day = ART .. "study8-day.png", night = ART .. "study8-night.png" },
    -- the hour the sun rises and sets in each season, by the player's own
    -- clock and calendar
    sun = {
        winter = { 7, 16.5 }, spring = { 6, 18.5 },
        summer = { 5.5, 20 }, autumn = { 6.5, 17.5 },
    },
    -- how the light goes around sunrise and sunset: hours from it, how
    -- much night (0 day, 1 night), how much warm low sun (0 to 1)
    dawn = { { -1, 1, 0 }, { 0, 0.5, 0.6 }, { 1, 0, 0 } },
    dusk = { { -1, 0, 0 }, { 0, 0.3, 1 }, { 1, 0.75, 0.5 }, { 2, 1, 0 } },
    warm = { 1.00, 0.80, 0.62 },
    -- the room's light has a name ("dusk" while the sun is warm, "night"
    -- once it is more night than day, else "day") for the log and what
    -- burns: how strong the fire is and which of its loops burns
    -- (`flames`: "high" or "low"), and how strong the warm glows are
    lights = {
        night = { fire = 1, flames = "high", glow = 1 },
        dusk  = { fire = 1, flames = "high", glow = 1 },
        day   = { fire = 0.85, flames = "low", glow = 0.45 },
    },
    -- parts of the painting drawn again in front of what stands in it:
    -- the bookcase's boards, posts and the globe over the books, and the
    -- hearth's stones over the fire (cut from both paintings, so they
    -- line up and change with the light)
    layers = {
        bookcase = { rect = { 0.0206, 0.1667, 0.3187, 0.7667 },
            day = ART .. "bookcase2-day.png", night = ART .. "bookcase2-night.png" },
        hearth = { rect = { 0.7184, 0.5500, 0.2033, 0.2833 },
            day = ART .. "hearth-day.png", night = ART .. "hearth-night.png" },
    },
    -- the shared light: what is drawn over the painting (books, brass,
    -- the key, the letter) takes the color its part of the room has at
    -- night (night over day, measured on the two paintings by
    -- make_room_art.py --light, half way to grey), mixed in as the
    -- night comes
    shade = {
        bookcase = { 0.49, 0.59, 0.76 },
        mantel = { 0.92, 0.86, 0.81 },
        post = { 0.86, 0.81, 0.77 },
        table = { 0.70, 0.76, 0.89 },
        floor = { 0.43, 0.50, 0.63 },
        -- (the fur carpet's end by the hearth, in the fire's light)
        fur = { 0.91, 0.84, 0.82 },
    },

    -- the window: the painting has a hole there and the town is drawn
    -- behind it, painted for each light. 0.8.2: one sheet of glass in a
    -- thin wooden frame (no bars), so the view is bigger; the table and
    -- the armchair stand a little further right, clear of it. 0.8.3: the
    -- view reaches the stones all round, with only a thin line of the
    -- frame left and a crisp edge (Dev/room/make_window_view.py)
    window = {
        rect = { 0.4067, 0.2705, 0.1504, 0.3682 },
        views = {
            night = ART .. "outside-night.png",
            dusk  = ART .. "outside-dusk.png",
            day   = ART .. "outside-day.png",
        },
        -- 0.8.1 fix part 3: the same town in the rain (grey sky, wet
        -- street), over the dry one while the weather is wet
        rain = {
            night = ART .. "outside-rain-night.png",
            dusk  = ART .. "outside-rain-dusk.png",
            day   = ART .. "outside-rain-day.png",
        },
        -- 0.8.1: the same town under snow, over the dry
        -- one while it snows or the snow lies
        snow = {
            night = ART .. "outside-snow-night.png",
            dusk  = ART .. "outside-snow-dusk.png",
            day   = ART .. "outside-snow-day.png",
        },
    },

    -- the objects you can click: where they are, and where their name
    -- shows when the mouse is over them ("TOP" or "BOTTOM" of the object).
    -- A drawn one (picture) takes the light of its part of the room (shade).
    objects = {
        ledger   = { rect = { 0.458, 0.718, 0.102, 0.058 }, label = "BOTTOM",
            tag = { rect = { 0.486, 0.757, 0.069, 0.048 }, picture = ART .. "tag-journal.png",
                shade = "table", ground = "tag", tint = { 0.80, 0.74, 0.66 } } },
        -- 0.8.2: the quill in the inkwell starts a recording (UI_Quill.lua;
        -- the brass plaque on the mantel is gone), and the window, the
        -- scene outside, is Copy
        quill    = { rect = { 0.557, 0.627, 0.040, 0.117 }, label = "BOTTOM", level = 2,
            tag = { rect = { 0.591, 0.640, 0.073, 0.066 }, picture = ART .. "tag-record.png",
                shade = "post", ground = "keytag", tint = { 0.80, 0.74, 0.66 }, level = 2 } },
        window   = { rect = { 0.4067, 0.2705, 0.1504, 0.3682 }, label = "BOTTOM" },
        register = { rect = { 0.598, 0.718, 0.056, 0.054 }, label = "BOTTOM",
            tag = { rect = { 0.604, 0.754, 0.088, 0.055 }, picture = ART .. "tag-companions.png",
                shade = "table", ground = "tag", tint = { 0.80, 0.74, 0.66 } } },
        -- the brass key hangs on the post beside the chandelier. 0.8.2: it
        -- sways a very little on its nail: `angle` degrees each way, one
        -- swing in `secs` seconds, about `pivot` (where the nail is in its
        -- picture, from the top)
        key      = { rect = { 0.6405, 0.355, 0.024, 0.110 }, label = "BOTTOM", picture = ART .. "key.png", shade = "post",
            sway = { angle = 1.6, secs = 4.6, pivot = 0.07 }, ground = "hanging", fire = 0.10,
            -- (0.8.2: its polished gold dulled to the room's aged brass:
            -- the picture itself is aged now, Dev/art/age_brass.py, and
            -- this only sets it back into the shade of the post)
            tint = { 0.90, 0.85, 0.76 },
            -- 0.8.2: a small parchment tag "Options" hangs from its ring
            -- by a short cord (Dev/room/make_key_tag.py paints it at its
            -- slant and prints these numbers), so the key is found
            -- without pointing at it. It swings with the key, a little
            -- more (`sway`, turned about the cord's top: `pivotX` and
            -- `pivot` are shares of the picture from its left and top),
            -- in the post's shade, tinted like the shelf tags, with its
            -- own soft shadow; pointing at it or clicking it is the key.
            tag = { rect = { 0.6460, 0.3745, 0.0734, 0.0692 }, picture = ART .. "key-tag.png",
                sway = { angle = 2.4, secs = 4.6, pivot = 0.075, pivotX = 0.103 }, ground = "keytag",
                tint = { 0.80, 0.74, 0.66 } } },
        scroll   = { rect = { 0.078, 0.869, 0.179, 0.114 }, label = "TOP",
            tag = { rect = { 0.240, 0.884, 0.073, 0.066 }, picture = ART .. "tag-import.png",
                shade = "floor", ground = "keytag", tint = { 0.80, 0.74, 0.66 } } },
        -- 1.0: letters from people met on the road lie on the purple
        -- Companions book: one pile for 1 to 4 people, the tied bundle for
        -- 5 or more. Dev/room/make_letter_art.py cuts them; one rect fits all.
        -- `count` (the author 4 Dec): a small wax seal on the pile's top corner
        -- says how many wait (+1 .. +7, then 8+), a bit smaller than one
        -- letter: its size as a share of the picture's width, its centre on
        -- each pile (shares from the left and top), the number's size and ink.
        -- (Dev/room/make_wax_art.py paints the seal.)
        -- 1.0.1: the reading stand for new tales (UI_TaleStand.lua), on the
        -- floor left of the rug, front view, clear of the bookcase (the author 5 Dec:
        -- the first place cut into its side). One picture per cover colour,
        -- the book painted on its top (Media/Tale); the
        -- tag hangs from under its lip (`tag`: the twine's top as shares of
        -- the stand, the tag's width as a share of the stand's, the text
        -- area as shares of the tag); the count badge is the letters' one.
        taleStand = { rect = { 0.345, 0.60, 0.119, 0.33 }, label = "TOP", level = 2, shade = "floor",
            ground = "stand", picture = "Interface\\AddOns\\Retold\\Media\\Tale\\lectern-red.png",
            tag = nil,
            twine = { at = { 0.16, 0.33 }, width = 0.55, from = 0.16, text = { 0.259, 0.605, 0.939, 0.995 } },
            count = { at = { 0.66, 0.02 }, size = 0.13, font = 10, ink = { 0.98, 0.92, 0.80 }, most = 3 },
            arrows = { y = 0.16, inset = 0.09, size = 0.17 } },
        letters  = { rect = { 0.605, 0.7045, 0.032, 0.0513 }, label = "BOTTOM", level = 3, shade = "table",
            ground = "lying", picture = ART .. "letters-1.png", tint = { 0.94, 0.89, 0.80 },
            piles = { ART .. "letters-1.png", ART .. "letters-2.png", ART .. "letters-3.png",
                ART .. "letters-4.png", ART .. "letters-5.png" },
            count = { seal = ART .. "count-seal.png", size = 0.44,
                at = { { 0.86, 0.54 }, { 0.90, 0.25 }, { 0.92, 0.20 }, { 0.88, 0.18 }, { 0.88, 0.08 } },
                font = 9, ink = { 0.98, 0.92, 0.80 }, most = 7 } },
    },
    -- 0.8.2: what a piece drawn over the painting casts where it touches
    -- the room (R.Ground), so nothing floats: the soft round blot in
    -- black, then for each kind: x and y shift (shares of the piece's
    -- width and height; the light comes from the window and the fire, so
    -- shadows fall left and down), how much wider and taller than the
    -- piece, how dark. (An object above, a tag, the knob, the stacks of
    -- unfinished books and the wax seal name their kind.) `fire` on a piece
    -- near the hearth: how much the fire's flicker dims it as it dies down.
    ground = {
        file = ART .. "glow.png",
        hanging = { -0.34, 0.08, 1.30, 1.05, 0.70 },
        -- (1.0.1: the tale stand's feet on the floor)
        stand = { -0.04, 0.46, 1.10, 0.12, 0.70 },
        lying = { 0.04, 0.16, 1.25, 1.15, 0.45 },
        tag = { -0.06, 0.18, 1.08, 1.25, 0.42 },
        -- (the key's tag: its picture is mostly air round the strip)
        keytag = { 0.10, 0.22, 0.80, 0.55, 0.40 },
        knob = { -0.18, 0.14, 1.35, 1.35, 0.55 },
        arrow = { -0.10, 0.20, 1.20, 1.30, 0.45 },
        stack = { -0.04, 0.44, 1.35, 0.34, 0.80 },
        -- (1.0: an unfinished book lying on its board, drawn in three
        -- quarters: under its whole foot and cast a little to the left,
        -- away from the fire)
        piece = { -0.10, 0.30, 1.30, 0.62, 0.85 },
    },

    -- 0.8.3: while a run records, the quill leaves the inkwell and writes
    -- on the open ledger (UI_DeskQuill.lua; the pictures from
    -- Dev/room/make_quill_art.py). A tiny cozy detail (the author, 2 Dec): the
    -- quill writes three short lines, word by word, at the page's slant,
    -- in one thin line of ink, rests a moment while the ink fades, and
    -- starts again, for as long as the run records. Still (no motion):
    -- the three lines are written and the quill rests at the end of the
    -- last one.
    -- 0.8.4: the armchair's reader (UI_Reader.lua; reading by the fire
    -- while you're away). The paintings have a see-through hole where the
    -- chair's back shows between its wings (Dev/room/make_reader_art.py),
    -- and `patch` is that part of the painting, drawn behind it, so the
    -- room looks the same. The figure stands between the two: the table,
    -- the blanket on the arm and the wings stay in front of it.
    -- (1.0, seen in game: one bare shin showed under the table, fading
    -- into the rug. the author wants the legs to show: the gap under the table
    -- stays open and ends at the rug with a short soft edge, not a long
    -- fade. The test build's /retold sit seats each race to check them.)
    -- `model`: the box the figure is drawn in; `x`: the middle of the
    -- seat; `floor`: the floor under the chair's feet; `yard`: how tall a
    -- yard is (shares of the painting's height; the chair is about 1.5
    -- yards high); `shadow`: a soft shade on the chair's back behind the
    -- reader, cast away from the fire (rect, how dark).
    reader = {
        patch = { rect = { 0.6006, 0.5059, 0.1113, 0.4453 },
            day = ART .. "chair-back8-day.png", night = ART .. "chair-back8-night.png" },
        -- (1.0 sit test: the box ended at row 918 of the painting, so
        -- every foot that reached the rug was cut flat; it now reaches
        -- the painting's foot. The camera keeps the same yards per height.)
        model = { 0.6025, 0.5140, 0.1280, 0.4880 },
        x = 0.6665, floor = 0.8594, yard = 0.1953,
        -- (first pose test: the shade was too faint to see; it falls to
        -- the left, away from the fire)
        shadow = { rect = { 0.6200, 0.5600, 0.0700, 0.1900 }, alpha = 0.50 },
        -- (1.0, seen in game: her shins under the table were lit as
        -- brightly as her face and took the rug's colour, so they looked
        -- faint, like see-through legs. `under`: the table's shadow on
        -- her legs and the rug below it, a soft dark blot over both.)
        -- (1.0 sit test of every race: with the gap opened onto the rug the
        -- blot's own edge showed on the rug and darkened the shins into
        -- stumps; the legs wear dark boots now, so there is no blot.)
        under = false,
        -- the pose (pose tests, 3 Dec: 104 is the one that sits up in the
        -- chair with the legs forward; 102 and 103 sink into it like a
        -- bust), the turn toward the table, the bend over the book (fourth
        -- test: tipped 0.30 forward her head comes down to the page, but
        -- the upright ones looked the most natural when their heads
        -- happened to turn down, so: a smaller tip) and a little colour taken
        -- out so the model sits nearer the painting
        -- (1.0, seen in game: turning further toward the table only moved
        -- her and still showed one shin; she turns -0.5 again, and the
        -- gap under the table reaches over the near arm's lower front
        -- instead, Dev/room/make_reader_art.py LEGS.)
        anim = 104, yaw = -0.5, lean = 0.20, soft = 0.12,
        -- (1.0, the author: at home nobody wears armour, a cloak or odd
        -- transmogs; `home`: the plain shirt, trousers and boots every
        -- reader wears instead (sit test: the recruit's shirt left a woman
        -- in a bare top; a grey woollen shirt with sleeves instead)
        home = { "item:2587", "item:39", "item:40" },
        -- sizes: the chair pose already lifts a small body to the seat,
        -- so nobody is drawn bigger than they are (a gnome made as tall
        -- as a human filled the whole chair). A tall body is drawn
        -- smaller, down to `least`; `bulk`: more for the broadest (fourth
        -- test: a tauren at 0.60 x 0.85 sat so low that the book hid his
        -- face).
        least = 0.72, bulk = {},
        -- (1.0, seen in game: a human man filled the chair's back and his
        -- knees spread past the gap under the table. Everybody is sized
        -- to a woman of their race; a man is `male` times that.)
        -- `aside`: yards everybody sits to the side of the seat's middle
        -- (+ toward the fire, - toward the table, measured on the sit test)
        -- (sit test, 4 Dec: a human man at 0.85 sat just right, both
        -- boots under the table; a night elf man at 0.73 hid his face
        -- behind the book. `ease` sizes only part of the way down, so he
        -- comes to 0.80 and the human man stays near 0.87. Sitting to
        -- either side cut a boot or put a shoulder past the arm.)
        -- (1.0 sit test: the far shoulder went behind the chair's wing for
        -- many races; the wider gap under the table lets everybody sit a
        -- little toward the table now)
        male = 0.90, ease = 0.5, aside = -0.04, leanF = 0.32,
        -- fifth pose test: the game's figure of a small race is drawn far
        -- bigger than that race stands in the world (a gnome's head came
        -- out wider than a human's shoulders), and the tall ones' feet went
        -- through the floor. `lift`: everybody sits this many yards higher
        -- (the bend over the book pushes the feet down; the seat is hidden
        -- behind the book and the table). `seat`, by race: `size` on top of
        -- the fitted size, `lift` more (a cushion under the small ones, so
        -- the face stays above the book), `lean` instead of the usual bend.
        lift = 0,
        -- (sixth and seventh tests: lifting everybody made them hover over
        -- the seat, with the thighs going straight down under the book, and
        -- brought the hands up over the book's top edge. Nobody is lifted
        -- now but the small ones on their cushion and the tauren (the author: him
        -- higher, not his book lower). `book`: where that race holds it,
        -- from the book's own place {right, down, size}; the rest use `book.hands`.)
        -- (rethink, 3 Dec: nobody has a book place of their own any more.
        -- The pieces on her lap lie on the chair, the same for everybody;
        -- a race has only its size and how high it sits, so the chin
        -- comes just above the book.)
        -- (third look, 3 Dec: the author chose three sizes for what lies on the
        -- lap, by build: `props` "big" or "small", the share in `props`
        -- below; nobody else's cushion and book change.)
        seat = {
            [2] = { size = 0.94, lift = 0.16, props = "big",                   -- orc
                m = { size = 0.76, lift = 0.40, lean = 0.20, aside = 0.03 } },   -- (1.0: the left wing cut his face)
            [3] = { size = 0.88, lift = 0.16, props = "small", yaw = -0.75, aside = 0.10,  -- dwarf
                m = { size = 0.86, lift = 0.50, aside = -0.04 } },   -- (1.0: cut by the right wing at 0.92; 0.82 sank behind the book)
            [6] = { size = 0.76, lift = 0.48, lean = -0.05,                     -- tauren (fourth look: the big book hid his snout; the usual size, a little higher)
                m = { size = 0.74, lift = 0.88, lean = 0.05, aside = 0.03 },   -- (1.0: way too big; then sank behind the book)
                f = { size = 0.92, lift = 0.35, lean = 0.10, aside = 0.04 } },   -- (1.0: her horns met the left wing)
            [7] = { size = 0.72, lift = 0.44, props = "small", yaw = -0.75,     -- gnome
                m = { lift = 0.50 }, f = { lift = 0.42 } },   -- (1.0: she sat too high, he a little low)
            [9] = { size = 0.74, lift = 0.38, props = "small", yaw = -0.75,     -- goblin
                m = { lift = 0.67, size = 0.90, aside = -0.08 }, f = { lean = 0.36, size = 0.92, aside = 0.05 } },   -- (1.0: a little smaller, away from the left wing)
            [22] = { size = 0.92, lift = 0.12, props = "big",                  -- worgen
                m = { size = 0.72, lift = 0.90, lean = 0.05 }, f = { size = 0.88, aside = 0 } },   -- (1.0: he did not fit)
            -- (sit test, 4 Dec: a night elf man hunched low over the book,
            -- face hidden; the long-bodied ones bend less and sit higher)
            -- (second sit test: the author liked him moved toward the table, but smaller)
            [4] = { size = 0.92, lift = 0.08, lean = 0.08, aside = 0.10,       -- night elf
                m = { size = 0.82, lift = 0.62, lean = 0.08 }, f = { lean = 0.30, aside = 0 } },   -- (1.0: he did not fit)
            [11] = { lift = 0.14, lean = 0.08,                                 -- draenei
                m = { size = 0.85, lift = 0.20 }, f = { lean = 0.30 } },
            -- (1.0 sit test of every race as a man, 4 Dec: `m`, what a man
            -- of that race has instead: too big, legs cut at the gap's
            -- edge, or looking past the book. Women keep their seats.)
            [1] = { m = { size = 0.96 } },                                     -- human
            [5] = { m = { size = 0.84, lift = 0.22 }, f = { size = 0.95, aside = -0.06 } },                                     -- undead
            [8] = { m = { size = 0.70, lift = 0.45, lean = 0.18 },             -- troll
                f = { size = 0.90, lift = -0.10, aside = 0.04 } },   -- (1.0: her hair met the left wing)
            [10] = { m = { size = 0.84, lift = 0.24 } },                                    -- blood elf
            -- (1.0: a smaller man shrinks toward his feet, so his head drops;
            -- about 0.2 more lift for each 0.1 of size taken off)
            [95] = { m = { size = 0.86, lift = 0.22 } },                                    -- skyborne
            [96] = { m = { size = 0.86, lift = 0.22 } },                                    -- skyborne
        },
        -- how much bigger or smaller the cushion, blanket and book are for
        -- a big or small build. They grow from where the cushion meets the
        -- lap (`rest.lap`, a share of the rest's height), so they stay on
        -- the chair in the same place.
        -- (fourth look, 3 Dec: a gnome, goblin or dwarf showed a glove
        -- beside the small book. Their hands rest wide at the hips, so the
        -- small build's cushion is `wide` times as wide, and they turn a
        -- little more toward the table (`seat[race].yaw`), which brings the
        -- far hand behind the book.)
        props = { big = { size = 1.05 }, small = { size = 0.86, wide = 1.5, short = true } },   -- (1.0: big men sit smaller now, so their book and blanket do too)
        -- the Companions book on the table is a piece of its own, drawn
        -- over the painting where it always lay (the paintings' table is
        -- clean under it; Dev/room/make_reader_art.py). It is put away
        -- while a reader sits: it lay right in front of her lap.
        register = { rect = { 0.5840, 0.7168, 0.0781, 0.0703 },
            day = ART .. "register-day.png", night = ART .. "register-night.png" },
        -- the open book in the reader's hands, its covers toward us, held
        -- over the knees (third pose test: bare knees and empty hands read
        -- as waiting, not reading; fourth: wide enough to hide both hands,
        -- turned her way, its colours as soft as hers; seventh: drawn over the
        -- painting and clear of the near arm, so nothing eats it). `file`: one per cover leather
        -- (Dev/room/make_reader_art.py paints them from the book covers);
        -- `leather`: the one held when no story names its own.
        -- what lies on her lap, on the chair itself (drawn under the
        -- painting, over the figure: the chair's arms and the table stay
        -- in front). `rest`: the cushion on the blanket that hangs to the
        -- floor, over lap, hands, legs and feet; its wool is the
        -- reader's side's colour. `book`: the open book standing on the
        -- cushion, its covers toward us, its foot just above the chair's
        -- arms so nothing of the room cuts into it; `file`: one per cover
        -- leather; `leather`: the one when no story names its own.
        -- (Dev/room/make_reader_art.py cuts them from the painted pieces.)
        -- (third look, 3 Dec: the book stood on the cushion's front edge
        -- and looked about to fall (the author). The cushion sits a little
        -- further into the chair, the book's foot in its middle, and the
        -- book leans back, so it is drawn a little shorter.)
        -- (4 Dec, the author: the blanket hangs on down to the rug, so no leg is
        -- ever cut; the gap under the table is the blanket's own shape.
        -- Small builds get it shorter with the rest of the props.)
        rest = { rect = { 0.6266, 0.6553, 0.0752, 0.2576 }, side = "horde", lap = 0.1976,
            sway = { stretch = 0.008, narrow = 0.004, time = 3.4 },
            files = { horde = ART .. "lap-wool-horde.png", alliance = ART .. "lap-wool-alliance.png" },
            -- a small build's blanket (props.short): shorter, ending just
            -- under the table; `cover`: from this row of the room down, the
            -- chair's own picture is drawn over the reader and under the
            -- blanket, so no small leg shows below its hem
            short = { h = 0.2181, cover = 0.79,
                files = { horde = ART .. "lap-wool-horde-short.png", alliance = ART .. "lap-wool-alliance-short.png" } } },
        book = { rect = { 0.6421, 0.6298, 0.0381, 0.0546 }, leather = "red",
            files = { red = ART .. "held-red.png", green = ART .. "held-green.png", navy = ART .. "held-navy.png",
                purple = ART .. "held-purple.png", plum = ART .. "held-plum.png", brown = ART .. "held-brown.png",
                black = ART .. "held-black.png" },
            shadow = { rect = { 0.6379, 0.6473, 0.0460, 0.0420 }, alpha = 0.30 } },
        light = {
            day = { diffuse = { 0.90, 0.80, 0.66 }, ambient = { 0.44, 0.42, 0.42 } },
            -- (first pose test: by night the reader was as bright as by
            -- day and shone in the dark room)
            night = { diffuse = { 0.32, 0.21, 0.13 }, ambient = { 0.13, 0.13, 0.19 } },
        },
    },

    -- 0.8.4: the away view (UI_Away.lua; reading by the fire while you're
    -- away). `world`: how much darker the whole screen behind gets;
    -- `room`: how solid the study is, even in the middle (the author, 3 Dec). The story's lines: where they come up (shares of
    -- the window), how wide, how big (a share of the window's height),
    -- their cream ink and strength, how far they rise, the seconds they
    -- take to come, stay and go, the pause between two (from, to) and
    -- before the first, and how long the view takes to fade in.
    -- `book`: where a click opens the story (the book in her hands, the
    -- open book on the table, the words).
    away = {
        world = 0.5, room = 1,
        -- (the author, 3 Dec: soft glow, picked from 4 dreamlike looks) the painting
        -- blurred soft and laid over the whole room additively (candles, fire
        -- and window bloom, your character in the glow too), with a faint
        -- grey veil that lowers the contrast; the words stay sharp above it
        glow = { day = ART .. "away-glow-day.png", night = ART .. "away-glow-night.png",
            strength = 0.42, haze = { 0.45, 0.42, 0.40, 0.08 } },
        -- (the author, 3 Dec, mockup C) no frame: the room is an oval, solid round
        -- the chair and see-through toward its edge, the world clear around it
        oval = ART .. "away-oval.png",
        ink = { 0.96, 0.90, 0.76 }, open = 1.4, first = 2.0,
        book = { { 0.630, 0.632, 0.052, 0.078 }, { 0.458, 0.700, 0.110, 0.080 }, { 0.055, 0.15, 0.56, 0.32 } },
        -- the story in the air (the author, 3 Dec, from her own sketch and the
        -- painted clip): the words flow in one by one, left to right, as a
        -- page in the upper left, up to 3 sentences; then the page floats
        -- up and fades and the next one starts at the top. Shares of the
        -- window: at = where the page starts, width = how far a line runs,
        -- size and line = the type's height and the line's.
        flow = {
            at = { 0.055, 0.195 }, width = 0.55, size = 0.043, line = 0.064,
            sentences = 3, rows = 4,
            word = 0.26,      -- a word every this many seconds
            breath = 0.9,     -- more between two sentences
            settle = 0.7,     -- a word fades in and settles in this long
            drop = 0.014,     -- from this far below (share of the height)
            read = 3.0,       -- the page stays this long after its last word
            away = 1.6,       -- then floats up and fades in this long
            drift = { 0.0012, 0.0025 }, sway = 0.0055,  -- per second, shares
            strength = 0.95,
            -- a new chapter: its title alone on a page, bigger, for a moment
            chapter = { size = 0.050, read = 2.4 },
            -- who is who (the author, 3 Dec, mockup A, "dreamlike, not too
            -- strong"): the story in upright letters, only what was said
            -- in italic; names keep their colour mixed into the cream ink
            -- (`mix` of the colour), never darker than `least` (0-1, so a
            -- deep blue still reads on the dark mist); bosses a soft
            -- ember, and what the world's people say a warmer cream
            names = { mix = 0.68, least = 0.66, boss = { 0.86, 0.50, 0.42 } },
            said = { 0.95, 0.82, 0.68 },
        },
        -- the soft dark mist under the page, and the hearth smoke the page
        -- comes in on (32 steps of painted smoke, played in `play`
        -- seconds, then it lingers on the last one at `linger`)
        mist = { file = ART .. "away-mist.png", color = { 0.07, 0.045, 0.03 }, alpha = 0.62 },
        smoke = { file = ART .. "away-smoke.png", cols = 8, rows = 4, steps = 32, cell = { 256 / 2048, 160 / 1024 },
            size = { 0.52, 0.58 }, color = { 0.93, 0.86, 0.75 }, alpha = 1.0, play = 6.0, linger = 0.75 },
        -- the book's name, who wrote it and when: small and pale, top left
        title = { at = { 0.027, 0.036 }, size = 0.031, by = 0.024, alpha = 0.60, byAlpha = 0.45 },
    },

    deskQuill = {
        -- the inkwell without its quill, while the quill is out writing
        patch = { rect = { 0.5635, 0.6215, 0.0457, 0.1028 },
            day = ART .. "quill-patch-day.png", night = ART .. "quill-patch-night.png" },
        -- the ledger's right page, left blank for the quill (always shown)
        page = { rect = { 0.5093, 0.7250, 0.0464, 0.0326 },
            day = ART .. "ledger-page-day.png", night = ART .. "ledger-page-night.png" },
        -- the quill: about 80 px tall in the 2912 px room, its nib at the
        -- picture's bottom left; dimmed to the painting's own quill by
        -- day and by night (measured), so it never looks lit up
        quill = { file = ART .. "desk-quill.png", w = 0.0275, h = 0.0556 },
        tip = { 0.004, 1.0 }, dayTint = { 0.80, 0.78, 0.74 }, nightTint = { 0.60, 0.64, 0.78 },
        -- three short lines at the page's slant (start x, y, end x, y)
        lines = {
            { 0.5295, 0.7319, 0.5433, 0.7386 },
            { 0.5254, 0.7358, 0.5391, 0.7424 },
            { 0.5213, 0.7396, 0.5343, 0.7459 },
        },
        -- five words a line (where each starts and ends along it)
        words = { { 0.00, 0.17 }, { 0.22, 0.40 }, { 0.45, 0.58 }, { 0.63, 0.82 }, { 0.87, 1.00 } },
        -- a line in `secs`, `move` to the next; after the third it rests
        -- `rest` seconds, then the ink fades over `fade` while the quill
        -- goes back to the first line, and it writes again
        secs = 3.5, move = 0.8, rest = 2.5, fade = 1.5,
        -- how high the nib lifts between words and between lines, and its
        -- small wiggle while it writes (shares of the height: about 2, 3
        -- and under 1 px)
        hop = 0.0014, raise = 0.0021, wiggle = 0.0005,
        ink = { 52 / 255, 34 / 255, 24 / 255, 0.80 }, inkW = 0.0008,
    },

    -- 0.8.2: what you can click catches the light. Under the mouse the
    -- thing's own colours are laid over it again, added and warmed
    -- (`tint`), up to `hover` strong, under a soft oval reaching `soft`
    -- of its size past its edges (`mask`), with a faint warm light
    -- (`lift`, the same oval) so dark wood lifts too: no halo, no
    -- outline. It comes in over `fadeIn` seconds and goes over `fadeOut`.
    -- `idle`: a thing never used yet catches the light by itself, one at
    -- a time, every `every` = { min, max } seconds (a wait of its own
    -- each round) once the mouse has left the
    -- room's things for `rest` seconds: up to `peak` in `up` seconds,
    -- down in `down` (only with the Animations switch on).
    catch = { mask = ART .. "glow.png", tint = { 1.00, 0.82, 0.44 }, hover = 0.72, lift = 0.34, soft = 0.38,
        fadeIn = 0.15, fadeOut = 0.30,
        idle = { every = { 20, 50 }, rest = 8, peak = 0.42, up = 1.5, down = 2.0 },
        -- Resting halos disabled so the painted Study stays natural at rest and warms softly on hover
        always = nil },

    -- the bookcase. Each board: x of its left end, y where the books
    -- stand at that end (just behind the board's front edge, which the
    -- bookcase layer draws over their feet), its width, and the room
    -- above it; drop: how much lower (or higher, below 0) the board is at
    -- its right end. The last board of the first bookcase holds the
    -- unfinished books (recordings that have no story yet), right of the
    -- globe.
    bookcase = {
        boards = {
            { 0.0804, 0.3792, 0.2356, 0.150, drop = 0.0264, tagDy = 0.002 },
            -- (0.8.3 test: its first book stood half inside the left post)
            { 0.0804, 0.6222, 0.2356, 0.165, drop = -0.0306, back = 0.009, tagDy = -0.028, lead = 0.011 },
            { 0.1305, 0.8306, 0.1868, 0.170, drop = -0.0559, back = 0.012, pages = true, tagDy = 0.002 },
        },
        -- 0.8.2: slim books of their own height and thickness. The
        -- tallest fills `bookFill` of the room above its board, give or
        -- take `jitter`; a book is `fat` times its spine's `wide` thick.
        -- `bookGap` between two books (shares of the painting's width),
        -- and after about one book in `gapEvery` a wider one (`gapWide`),
        -- so no board is evenly packed.
        bookFill = 0.93, jitter = 0.03, fat = 1.5,
        -- the bookcase itself (crest to the second board): a click on its
        -- wood opens the close-up shelf
        case = { 0.035, 0.085, 0.290, 0.560 },
        libraryTag = { rect = { 0.199, 0.180, 0.082, 0.056 }, picture = ART .. "library-tag.png" },
        bookGap = 0.0008, gapWide = 0.0050, gapEvery = 5,
        -- 0.8.2: a shelf's name on a strip of parchment hanging from the
        -- front of its board (it was a small brass tag), and the sort
        -- knob on the bookcase's crest and the two brass arrows at the
        -- end of its lowest board
        -- (`tagDy` of a board: where its tag hangs on the board's front,
        -- from the line the books stand on)
        plate = { dx = 0.004, dy = 0.004, w = 0.095, h = 0.027 },
        -- (three strips, each cut a little differently: one strip under
        -- all three boards read as stamped copies)
        tags = { ART .. "tag-paper.png", ART .. "tag-paper-2.png", ART .. "tag-paper-3.png" },
        tagInk = { 0.20, 0.11, 0.04 },
        -- 0.8.2: a tag sits in the bookcase's shade (it was paper-white
        -- in the dark case) and runs along its board in the same
        -- perspective as the books
        tagTint = { 0.80, 0.74, 0.66 },
        -- the title of the book under the mouse, on the same parchment
        -- over the book: its type (largest, smallest), the strip's height
        -- and the room around the words (at the room's full size)
        hoverTag = { file = ART .. "tag-paper.png", size = { 11, 8 }, h = 22, pad = 16, sub = 9 },
        knob = { rect = { 0.1955, 0.1765, 0.0195, 0.0315 }, file = ART .. "knob.png" },
        pager = { 0.2560, 0.7930, 0.0600, 0.0260 },
        arrows = { prev = ART .. "arrow-prev.png", next = ART .. "arrow-next.png" },
        -- a book's shadow on the back of the case: the picture, how far
        -- left of the book it falls (a share of its width; the light
        -- comes from the window on the right), how much bigger it is and
        -- how dark
        shadow = { file = ART .. "book-shadow.png", dx = -0.35, grow = 0.30, alpha = 0.60 },
        -- (0.8.2: no book leans on its neighbour any more: one turned book
        -- broke the bookcase's perspective. A `lean = { angle, chance }`
        -- here brings it back.)
        -- 0.8.2: the bookcase is painted turned a little to the right (its
        -- right end is farther away), so its books stand in the same
        -- perspective: the lines of these two boards meet at the vanishing
        -- point; a book is smaller the nearer it stands to it, and its top
        -- and foot run toward it
        vanish = { 1, 2 },
        -- (1 Dec fix) the books turn with the bookcase: beside each spine
        -- a little of its left cover shows (UI_BookSide.lua): `file`,
        -- how deep a book runs back toward the second vanishing point
        -- (`depth`: a share of the way there), the cover's leather as a
        -- share of its spine's `cover` (the leather's own colour, measured on
        -- its picture) (`tint`), and the painting's
        -- focal length as a share of its width (`focal`; it places the
        -- second vanishing point)
        side = { file = ART .. "book-side.png", depth = 0.011, tint = 0.72, focal = 1.0 },
        -- a gift's spine is tied with a red ribbon: its picture, its size
        -- (a share of the spine's width) and where its band crosses the
        -- spine (a share of the spine's height from the top)
        gift = { file = ART .. "gift-spine.png", size = 2.1, at = 0.80 },
    },

    -- the spines: a picture, the color its book is bound in when it
    -- opens. 0.8.2: slim and uneven, after a photo of old books
    -- (Dev/book/make_slim_spines.py). `tall`: how high it stands (1 = the
    -- tallest), `wide`: its thickness as a share of the tallest book's
    -- height. Dungeon, world and raid stories pick from their own sets.
    -- 0.8.2 fix: no label any more; the title is stamped sideways
    -- straight on the leather (Dev/book/make_stamped_spines.py cleared
    -- the stretch): `stamp` is that stretch (top, bottom as shares of the
    -- height), `ring` the place stamp's middle (a share of the height)
    -- and its size (a share of the width), `light` a pale leather (its
    -- title in dark ink, see spineStamp), `cover` the leather's own
    -- colour (measured on its picture) for the side of the book that shows
    -- beside its spine (bookcase.side).
    spines = {
        { file = ART .. "spine-01.png", color = { 0.30, 0.18, 0.10 }, tall = 1.000, wide = 0.112, stamp = { 0.039, 0.783 }, ring = { 0.904, 0.41 }, cover = { 0.29, 0.18, 0.13 } },  -- umber
        { file = ART .. "spine-02.png", color = { 0.40, 0.08, 0.12 }, tall = 0.835, wide = 0.133, stamp = { 0.039, 0.738 }, ring = { 0.887, 0.56 }, cover = { 0.41, 0.13, 0.13 } },  -- oxblood
        { file = ART .. "spine-03.png", color = { 0.55, 0.32, 0.14 }, tall = 0.836, wide = 0.154, stamp = { 0.039, 0.752 }, ring = { 0.864, 0.57 }, light = true, cover = { 0.74, 0.48, 0.24 } },  -- tan
        { file = ART .. "spine-04.png", color = { 0.12, 0.11, 0.11 }, tall = 1.000, wide = 0.101, stamp = { 0.039, 0.771 }, ring = { 0.906, 0.38 }, cover = { 0.17, 0.16, 0.15 } },  -- black
        { file = ART .. "spine-05.png", color = { 0.55, 0.32, 0.14 }, tall = 1.000, wide = 0.142, stamp = { 0.039, 0.775 }, ring = { 0.907, 0.56 }, light = true, cover = { 0.64, 0.40, 0.20 } },  -- calf
        { file = ART .. "spine-06.png", color = { 0.16, 0.34, 0.16 }, tall = 0.668, wide = 0.104, stamp = { 0.039, 0.676 }, ring = { 0.854, 0.66 }, cover = { 0.22, 0.31, 0.24 } },  -- moss
        { file = ART .. "spine-07.png", color = { 0.62, 0.46, 0.12 }, tall = 0.834, wide = 0.087, stamp = { 0.039, 0.752 }, ring = { 0.864, 0.57 }, light = true, cover = { 0.83, 0.76, 0.59 } },  -- vellum
        { file = ART .. "spine-08.png", color = { 0.30, 0.18, 0.10 }, tall = 1.000, wide = 0.133, stamp = { 0.039, 0.791 }, ring = { 0.905, 0.47 }, cover = { 0.45, 0.24, 0.15 } },  -- chestnut
        { file = ART .. "spine-09.png", color = { 0.12, 0.22, 0.45 }, tall = 0.668, wide = 0.119, stamp = { 0.039, 0.678 }, ring = { 0.849, 0.66 }, cover = { 0.18, 0.24, 0.35 } },  -- navy
        { file = ART .. "spine-10.png", color = { 0.40, 0.08, 0.12 }, tall = 1.000, wide = 0.126, stamp = { 0.039, 0.785 }, ring = { 0.904, 0.47 }, cover = { 0.43, 0.14, 0.13 } },  -- oxblood
        { file = ART .. "spine-11.png", color = { 0.12, 0.11, 0.11 }, tall = 0.834, wide = 0.161, stamp = { 0.039, 0.729 }, ring = { 0.885, 0.48 }, cover = { 0.15, 0.14, 0.14 } },  -- black
        { file = ART .. "spine-12.png", color = { 0.55, 0.32, 0.14 }, tall = 0.669, wide = 0.098, stamp = { 0.039, 0.688 }, ring = { 0.828, 0.66 }, light = true, cover = { 0.63, 0.38, 0.19 } },  -- calf
        { file = ART .. "spine-13.png", color = { 0.16, 0.34, 0.16 }, tall = 0.834, wide = 0.097, stamp = { 0.039, 0.744 }, ring = { 0.884, 0.58 }, cover = { 0.26, 0.27, 0.16 } },  -- olive
        { file = ART .. "spine-14.png", color = { 0.55, 0.32, 0.14 }, tall = 0.835, wide = 0.135, stamp = { 0.039, 0.732 }, ring = { 0.890, 0.66 }, light = true, cover = { 0.76, 0.50, 0.24 } },  -- tan
        { file = ART .. "spine-15.png", color = { 0.12, 0.22, 0.45 }, tall = 1.000, wide = 0.121, stamp = { 0.039, 0.779 }, ring = { 0.879, 0.51 }, cover = { 0.18, 0.22, 0.34 } },  -- navy
        { file = ART .. "spine-16.png", color = { 0.30, 0.18, 0.10 }, tall = 0.668, wide = 0.126, stamp = { 0.039, 0.678 }, ring = { 0.851, 0.65 }, cover = { 0.31, 0.18, 0.14 } },  -- umber
    },
    spineSets = {
        dungeon = { 1, 2, 3, 5, 8, 10, 14, 16 },
        world = { 6, 7, 9, 12, 13, 15 },
        raid = { 4, 11 },
    },
    -- 0.8.3 (the author: one style everywhere, like the Journal): the room's
    -- names (shelf tags, a book's tag under the mouse, the gold titles on
    -- dark spines) are lettered as the Journal's ribbon is ("title" face,
    -- IM Fell English SC), not in the engraver's capitals any more
    nameFace = "title",
    -- 0.8.2 fix: the title stamped sideways on a spine, read from top to
    -- bottom (books only: a client that cannot turn text shows none).
    -- In the room's name face (`nameFace`): dull aged gold on dark
    -- leather, dark ink on pale leather,
    -- dimmed with the bookcase like the leather; `shadow` is the hollow
    -- the letters are pressed into, `lip` the faint light caught on its
    -- lower edge (r, g, b, a). `wear`: how far a letter may be rubbed
    -- back towards the leather (uneven along the word, never all gone).
    -- Two sizes only: size[1] where the spine is wide enough for it
    -- (`fill` of its width), else size[2]; a long title loses its small
    -- words (`skip`), then shows only its name (its longest word with a
    -- capital), then is cut. `pad`: room left at each end of the stretch
    -- (a share of the height). The place stamp (Media/Room/Stamps, one
    -- per kind of place: `places`; any other place: `other`) is at least
    -- `ringMin` of the width, in the same gold or ink.
    spineStamp = {
        dark = { ink = { 0.62, 0.48, 0.27 }, shadow = { 0.02, 0.01, 0, 0.70 }, lip = { 0.95, 0.82, 0.58, 0.10 } },
        light = { ink = { 0.20, 0.11, 0.05 }, shadow = { 0.10, 0.05, 0.01, 0.25 }, lip = { 1.00, 0.95, 0.80, 0.18 } },
        fill = 0.62, size = { 10, 8 }, pad = 0.03, ringMin = 0.55, wear = 0.40,
        -- the turned title moved right by this share of its size, so it
        -- stands in the spine's middle (the game turns it about its edge)
        across = 0.55,
        skip = { the = true, a = true, an = true, of = true },
        stamps = ART .. "Stamps\\",
        places = {
            ragefire = "flame", molten_core = "flame", blackrock_depths = "flame", blackwing = "flame", onyxia = "flame",
            wailing = "cave", maraudon = "cave", razorfen_kraul = "cave", blackmaw = "cave",
            deadmines = "ship", coast = "ship",
            blackfathom = "wave", drowned = "wave",
            shadowfang = "tower", scholomance = "tower", dalaran = "tower", lordaeron = "tower", capital_alliance = "tower",
            stockade = "gate", scarlet = "gate", stratholme = "gate", blackrock_spire = "gate", city = "gate",
            gnomeregan = "gear",
            razorfen_downs = "skull", naxxramas = "skull",
            zulfarrak = "pyramid", desert = "pyramid", ruins_aq = "pyramid", temple_aq = "pyramid",
            forest = "tree", jungle = "tree", zulgurub = "tree",
            swamp = "reeds", sunken_temple = "reeds",
            mountains = "mountain", uldaman = "mountain", excavation = "mountain", alcaz = "mountain", shaper = "mountain",
            snow = "snow",
            capital_horde = "tent", thanes = "tent", kroldok = "tent", plains = "tent",
            journey = "road", world = "road",
        },
        other = "arch",
    },
    -- 0.8.1: wear on some books (each the same every time, by the
    -- story): a sun-faded wash (alpha), a frayed head cap (h: its height,
    -- a share of the book's width) and a red ribbon bookmark hanging
    -- from the top (x: where its middle is, w and h: shares of the
    -- book's width and height, rise: how far it shows above the book).
    -- `chance` in 100 of the books.
    spineWear = {
        faded = { file = ART .. "wear-faded.png", chance = 22, alpha = 0.20 },
        -- (0.8.2: no frayed caps, and fewer bookmarks: at a spine's 12 to 20
        -- pixels they were specks. A new story always has its bookmark.)
        cap = { file = ART .. "wear-cap.png", chance = 0, h = 0.50 },
        ribbon = { file = ART .. "ribbon.png", chance = 14, x = 0.80, w = 0.16, h = 0.40, rise = 0.05 },
    },
    -- a shelf's parchment tag: its type size (largest, smallest before
    -- the name is cut with "..."), in dark ink
    plateText = { 11, 8 },
    -- 0.8.2: the close-up shelf, over the whole room: every book of a
    -- shelf cover out on three boards. Its woodwork: the top rail and the
    -- foot rail (shares of the height), a post each side (of the width),
    -- `rows` boards of `per` books, each board's front `board` tall. A
    -- cover fills `cover` of the room above its board and is `aspect`
    -- wide for its height; the place's icon is `icon` of the cover's
    -- width, its middle `iconY` down the cover. The title's type
    -- (largest, smallest) and the rails' inks.
    -- 0.8.3 (the author's OK 2 Dec): the wood is two painted
    -- pieces repeated, not one picture: `back`, upright planks (seamless,
    -- four planks a tile, a tile `tile` of the window's width wide), a
    -- little darker on the left (`backShade`, left to right) with a soft
    -- shade `shadow` tall under each board; `front`, a board's front
    -- (seamless side to side), also the rails, each repeat at least
    -- `boardTile` of the width long. A post is cut from one plank
    -- (`postAt`, where in the tile).
    closeup = {
        back = ART .. "shelf-back.png", front = ART .. "shelf-board.png",
        tile = 0.175, boardTile = 0.5, backShade = { 0.62, 0.78 }, shadow = 0.10, postAt = 0.05,
        -- 0.8.3 (the author's approved picture of 3 Dec): two boards, three
        -- books to a board, every book the same size. Shares of the
        -- shelf: the top rail, the foot rail, a post, a board's front;
        -- `index`: the contents list's share of the width.
        top = 0.085, foot = 0.0517, post = 0.0323, rows = 2, per = 3, board = 0.0425,
        index = 0.214, indexW = 232, minIndexRows = 6,
        -- (the shelf is measured in steps of its own: its width over `refW`,
        -- the width the approved screen was drawn at)
        refW = 1080,
        -- a book: its shape (width to height) and the most of the free
        -- height over a board it takes. Measures in the shelf's own steps
        -- (C.Unit): a place's marker, the gap between pieces, the slim
        -- upright between two places on one board, the scroll bar, the
        -- wooden lip the tabs stand behind
        aspect = 0.75, coverFit = 0.93,
        marker = { w = 90, h = 92, fit = 0.62 }, gap = 16, divider = 10, scroll = 6, lip = 9,
        -- a place with more books than `fold` shows its `pileShow` newest
        -- and the rest as a pile of up to `pileMost` books lying flat
        -- (`pileW`: the pile's share of a book's width; `pileLift`: a
        -- lying spine's thickness for its length, a little fuller than
        -- the picture; `pileOff`: how each lies shifted, in steps)
        fold = 3, pileShow = 2, pileMost = 4, pileW = 0.94, pileLift = 1.05, pileOff = { -3, 4, -1, 5 },
        ink = { 0.91, 0.78, 0.50 }, dim = { 0.67, 0.55, 0.38 }, label = { 0.52, 0.42, 0.30 },
        by = { 0.84, 0.71, 0.47 },
        paper = "paper", wood = "wood",
        paperTint = { 0.80, 0.78, 0.68 }, paperOff = 0.70, woodTint = { 0.62, 0.43, 0.27 },
        footTint = { 0.42, 0.37, 0.33 },
        brass = { 0.59, 0.47, 0.24 }, paperInk = { 0.10, 0.06, 0.03 }, paperDim = { 0.34, 0.25, 0.16 },
        red = { 0.56, 0.16, 0.10 }, here = { 0.66, 0.62, 0.52 }, rule = { 0.52, 0.47, 0.38 },
        -- one light over the whole shelf: a cool wash from the left, a
        -- warm one from the right (r, g, b, strongest alpha)
        light = { cool = { 0.55, 0.65, 0.90, 0.07 }, warm = { 1.00, 0.80, 0.45, 0.08 } },
        -- (opened like the Journal) the room's dimming behind the shelf,
        -- how far its ribbon hangs over the top (a share of the ribbon's
        -- height) and where the middle of the ribbon's front band is (a
        -- share of its height from the top: the word stands there)
        shade = 0.55, ribbonHang = 0.12, ribbonBand = 0.29,
        -- the type, in the shelf's steps: Cinzel for the tabs, headings,
        -- markers and rails; EB Garamond for the list, the counts and the
        -- "by" lines; IM Fell for the titles on the plates and the pile
        sizes = { tab = 13, tabCount = 15, select = 12, search = 15, head = 13, index = { 19, 17 }, row = 31,
            kind = 8, name = { 12, 9 }, count = 13, by = 12.5, title = { 14, 7 }, rail = 11, tag = 11, act = 9, pile = 10 },
    },
    -- 1.0: the unfinished books (recordings with no story yet), one piece
    -- each on the lowest board of the bookcase and in the Library's
    -- Unfinished tab (UI_ShelfPieces.lua; art: Dev/room/make_unfinished_art.py).
    -- A piece is picked by how long the recording ran: under `scroll`
    -- minutes a rolled scroll (one short evening), then a tied bundle of
    -- one, two or three books up to each of `bundles` minutes (three past
    -- the last). `w`: its width on the board (a share of the painting's
    -- width, before the bookcase's depth), `aspect`: its height over its
    -- width (printed by the script). The Library draws each at `library`
    -- of its own width over the widest.
    unfinished = {
        pieces = {
            scroll   = { file = ART .. "unfinished-scroll.png", w = 0.043, aspect = 0.746 },
            bundle1  = { file = ART .. "unfinished-bundle-1.png", w = 0.036, aspect = 0.785 },
            bundle2  = { file = ART .. "unfinished-bundle-2.png", w = 0.038, aspect = 0.820 },
            bundle3  = { file = ART .. "unfinished-bundle-3.png", w = 0.040, aspect = 0.914 },
        },
        scroll = 40, bundles = { 100, 200 },
        -- the board: `gap` between two pieces, up to `nudge` off that by
        -- the recording (no two rows alike), at most `most` pieces, then
        -- the paper tag with "+N" (the rest are in the Library)
        gap = 0.005, nudge = 0.0025, most = 4,
        tag = { file = ART .. "unfinished-tag.png", w = 0.032, aspect = 0.598,
            -- where "+N" is written (a share of the tag from its left and
            -- top), turned with the tag, its size at the room's 1.0 and its ink
            number = { at = { 0.40, 0.62 }, turn = 14, size = 11, ink = { 0.24, 0.15, 0.08 } } },
        -- in the shade of the board above, like the books (times the room's
        -- night); the older a recording, the dimmer and dustier its piece:
        -- under `days[1]` days as it is, under `days[2]` a little dim, then
        -- dusty grey
        tint = { 0.80, 0.76, 0.71 },
        age = { days = { 4, 21 }, tints = { { 1, 1, 1 }, { 0.86, 0.84, 0.81 }, { 0.70, 0.69, 0.67 } } },
        -- the recording still going: its piece with a loose page on top
        -- (`at`: its left and how far it sinks into the piece, shares of the
        -- piece; `w` of the piece's width) and the quill's red ribbon hanging
        -- from it down to the board (`x` share of the piece, `w`, `h` of
        -- the piece's width and height)
        -- (`tint`: their own colour under the board's shade, the page a
        -- little greyed so it does not shine in the dark case)
        leaf = { file = ART .. "unfinished-leaf.png", aspect = 0.664, at = { 0.16, 0.46 }, w = 0.60,
            tint = { 0.72, 0.68, 0.62 } },
        ribbon = { file = ART .. "ribbon.png", x = 0.64, w = 0.08, h = 0.58, tint = { 0.66, 0.58, 0.56 } },
        -- the loose page lifts in the fire's draught now and then (only
        -- with Animations and Room motion on): a wait of its own between
        -- `every` seconds, up by `lift` (pixels at the room's 1.0) in `up`
        -- seconds and down in `down`
        draught = { every = { 18, 45 }, lift = 2.4, up = 1.3, down = 1.9 },
        -- the Library: the widest piece at this share of a book's width
        library = 0.66,
    },

    -- what moves (all of it behind the animations switch). 0.8.1 fix
    -- part 3: the fire, the candles and the rain are painted loops
    -- a sheet of frames shown one after another, each fading
    -- into the next, drawn as light: `file`, the sheet's `size` and a
    -- frame's `cell` in pixels, `cols` frames a row, `count` frames, `fps`
    -- frames a second.
    -- 0.8.2: the flames' loops are four times as long, with the frames in
    -- between painted in (Dev/room/make_motion_art.py), so a flame leans
    -- from one shape into the next instead of one fading out as the next
    -- fades in. Each loop keeps its own time and pace; `drift` lets the
    -- pace wander (a share of it, up and down) over `driftSecs` seconds,
    -- so nothing in the room keeps step.
    fire = {
        -- the fire stands in the cold firebox, between the painting and
        -- the hearth layer: the middle of its foot (x, y), its height when
        -- it burns high, a frame's width over its height (in pixels) and
        -- where the foot is in a frame (from the top)
        at = { 0.8255, 0.7950 }, height = 0.180, aspect = 0.75, foot = 0.90,
        high = { file = ART .. "fire-high.png", size = { 1024, 2048 }, cell = { 128, 170 },
            cols = 8, count = 64, fps = 16, drift = 0.18, driftSecs = 7,
            -- 0.8.2: how bright each frame is, 0 to 1 (Dev/room/measure_fire.py);
            -- the fire's light on the room follows it
            lum = { 0.49, 0.21, 0.12, 0.04, 0.14, 0.15, 0.32, 0.49, 0.79, 0.65, 0.68, 0.71, 0.92, 0.68, 0.62, 0.56, 0.68, 0.53, 0.56, 0.60, 0.81, 0.60, 0.56, 0.52, 0.67, 0.40, 0.30, 0.22, 0.31, 0.10, 0.04, 0.00, 0.13, 0.07, 0.18, 0.30, 0.60, 0.49, 0.56, 0.62, 0.86, 0.61, 0.54, 0.47, 0.59, 0.52, 0.62, 0.72, 1.00, 0.79, 0.76, 0.73, 0.89, 0.62, 0.53, 0.44, 0.52, 0.40, 0.45, 0.50, 0.72, 0.48, 0.41, 0.35 } },
        -- by day it burns low: smaller (`scale` of the high fire) and
        -- calmer
        low = { file = ART .. "fire-low.png", size = { 1024, 1024 }, cell = { 96, 128 },
            cols = 8, count = 64, fps = 12, scale = 0.62, drift = 0.18, driftSecs = 9,
            lum = { 0.08, 0.01, 0.07, 0.13, 0.29, 0.14, 0.11, 0.10, 0.21, 0.09, 0.11, 0.13, 0.27, 0.18, 0.22, 0.27, 0.44, 0.29, 0.27, 0.26, 0.38, 0.40, 0.55, 0.71, 1.00, 0.86, 0.84, 0.83, 0.95, 0.59, 0.37, 0.15, 0.08, 0.16, 0.39, 0.63, 1.00, 0.73, 0.59, 0.45, 0.44, 0.28, 0.25, 0.21, 0.29, 0.17, 0.16, 0.15, 0.27, 0.18, 0.20, 0.23, 0.38, 0.39, 0.54, 0.68, 0.95, 0.63, 0.44, 0.26, 0.21, 0.08, 0.05, 0.00 } },
        -- seconds the fire takes to go from low to high (and back)
        change = 3,
        -- sparks rise from here: x, y, how wide, how far up
        -- (0.8.2: four, they were six: less small stuff moving)
        sparks = { 0.805, 0.740, 0.040, 0.120, count = 4 },
    },
    candles = {
        -- one painted flame (0.8.2: a calm loop of 64 frames), set on
        -- every unlit wick of the painting; each candle plays it from its
        -- own frame at its own pace (`pace`: slowest and fastest, times
        -- the loop's fps), and its pace wanders by `drift` over a time of
        -- its own between `driftSecs`. box: a flame's cell (shares of the
        -- width and height); wick: where the flame's foot is in its cell
        -- (from the top). Each candle: x and y of its wick, and its size.
        flame = { file = ART .. "candles.png", size = { 512, 512 }, cell = { 48, 64 },
            cols = 8, count = 64, fps = 6 },
        pace = { 0.65, 1.35 }, drift = 0.30, driftSecs = { 5, 11 },
        box = { 0.0272, 0.0580 }, wick = 0.88,
        at = {
            { 0.5460, 0.2264, 1 }, { 0.5859, 0.2125, 1 }, { 0.6504, 0.2097, 1 }, { 0.6834, 0.2292, 1 },
            { 0.3468, 0.4458, 1.1 }, { 0.7431, 0.4528, 1.1 }, { 0.8942, 0.4319, 1.1 },
        },
    },
    -- soft lights that breathe with the fire: x and y of the middle,
    -- size, color (the lantern and the chandelier; the hearth's own glow
    -- is `light.fire`)
    glows = {
        file = ART .. "glow.png",
        at = {
            { 0.924, 0.826, 0.120, color = { 1.00, 0.70, 0.30, 0.28 } },
            { 0.617, 0.215, 0.200, color = { 1.00, 0.72, 0.35, 0.12 } },
        },
    },
    -- 0.8.1 fix part 3: the light in the room, painted, drawn as
    -- light. sun: shafts of daylight from the window across the floor
    -- (as strong as the day is: no night, no low sun); window: the
    -- window's patch of light on the floor, warm at dusk and pale blue by
    -- the moon (one white picture, tinted; r, g, b, strength); fire: the
    -- fire's glow on the walls, the chair and the rug, in every light (its
    -- strength times the light's `glow`). Each breathes slowly (`breathe`:
    -- how low it goes, `secs` for one breath). Wet weather dims the sun
    -- and the moon (`overcast`). 0.8.2: the fire's light keeps no clock
    -- of its own; it follows the flames (`follow`: its strength at the
    -- loop's dimmest frame, and the seconds it takes to catch up, so it
    -- rises and falls softly with the fire, never flickers).
    light = {
        sun = { file = ART .. "light-sun.png", rect = { 0.440, 0.310, 0.400, 0.660 },
            strength = 0.65, breathe = 0.75, secs = 7 },
        window = { file = ART .. "light-window.png", rect = { 0.262, 0.785, 0.205, 0.180 },
            dusk = { 1.00, 0.62, 0.40, 0.55 }, night = { 0.62, 0.74, 1.00, 0.40 },
            breathe = 0.85, secs = 9 },
        fire = { file = ART .. "light-fire.png", rect = { 0.600, 0.330, 0.400, 0.700 },
            color = { 1.00, 0.62, 0.30, 0.30 }, follow = { 0.55, 0.35 } },
        overcast = 0.7,
    },
    mote = ART .. "mote.png",
    -- a faerie dragon asleep by the hearth (a painted clip, cut
    -- by Dev/room/make_pet_art.py: it breathes, its wings shimmer, a
    -- bubble grows and pops). A painted loop like the fire's, but drawn as
    -- it is (not as light), in the light of its part of the room (`shade`):
    -- `at` the middle of its foot (x, y), `width` of a frame (a share of
    -- the painting's width); nil: no pet.
    -- 0.8.2: cut again from the video with whole wings and three times
    -- as many frames, so it moves smoothly at a calm sleeping pace; it
    -- sleeps on the fur carpet now (its cushion is gone from the painting),
    -- in front of the hearth's stones.
    pet = { file = ART .. "pet-dragon.png", size = { 2048, 1024 }, cell = { 124, 128 },
        cols = 16, count = 117, fps = 9, at = { 0.799, 0.964 }, width = 0.110, shade = "fur", fire = 0.14,
        -- 0.8.2: its colors calmed to the room's (it was the brightest,
        -- most colorful thing in it): `desaturate` (0 to 1) and a warm
        -- `tint` multiplied over it
        tone = { desaturate = 0.20, tint = { 0.96, 0.91, 0.84 } },
        -- the soft shadow where it lies on the fur (the glow's round
        -- picture, in black): its middle from `at`, its size, how dark
        shadow = { dx = -0.006, dy = -0.024, w = 0.096, h = 0.052, alpha = 0.55 },
        -- 0.8.2 (the author, 1 Dec: "asleep but alive"): the painted clip plays
        -- most of the time, in rounds, each at a pace of its own between
        -- the two `fps` (frames a second). A round plays the clip forward
        -- from a calm frame of `rest.frames` (no bubble, wings down) to the
        -- next one (with one: the whole clip round to it again) and lies
        -- still there for `rest.secs` (a time of its own each round). The frames in `skip` (first, last) never show: the pale
        -- wing flash read as a white ghost at room size.
        -- 1.0.1 (the author 5 Dec: "flickers when it's in animation"): the frames
        -- either side of the flash still carried its pale glow (a frame
        -- lit up, the next went dark again, the one after lit up), and the
        -- cut joined two poses far apart. The cuts now take the whole
        -- glow and join the two closest poses either side (9 to 18 and
        -- 64 to 73, measured in Dev/room/pet_seams.py).
        rest = { frames = { 0 }, secs = { 4, 12 } },
        play = { fps = { 9, 12 }, skip = { { 9, 18 }, { 64, 73 } } } },
    -- dust drifts through the light from the window
    -- (0.8.2: six motes, they were ten)
    dust = { rect = { 0.44, 0.40, 0.20, 0.45 }, count = 6 },

    -- the weather past the window (behind its own switch), one at a time:
    -- rain (a light rain falling outside), wet (after the rain: the wet
    -- town, nothing falls), fog, snow (flakes falling past the window) or
    -- snowy (the snow lies, nothing falls).
    -- 0.8.3: the rain falls outside only and there is less of it; nothing
    -- runs down the glass any more (the "drops" kind is now "wet").
    -- 0.8.2: the sky goes round every kind in turn (`cycle`), one for
    -- each `hours` hours of the player's clock, the same each time the
    -- study opens in them (it went by the season's chances before), and
    -- fades in and out over `fade` seconds. `town`: which painted town
    -- lies over the dry one in each kind (window.rain or window.snow);
    -- `dim`: the kinds that dim the light from outside (overcast).
    weather = {
        kinds = { "rain", "wet", "fog", "snow", "snowy" },
        cycle = { "clear", "rain", "wet", "fog", "snow", "snowy" },
        hours = 1, fade = 2.5,
        town = { rain = "rain", wet = "rain", fog = "rain", snow = "snow", snowy = "snow" },
        dim = { rain = true, wet = true, fog = true, snow = true },
        -- (0.8.2: a lighter rain, less than half as strong. 0.8.3: gentler
        -- again, and a little slower)
        rain = { file = ART .. "rain.png", size = { 512, 512 }, cell = { 128, 256 },
            cols = 4, count = 8, fps = 10, alpha = 0.20 },
        -- fog: the bank twice, side by side; two banks drift one copy
        -- across in their `secs`
        fog = { file = ART .. "fog.png", alpha = { 0.55, 0.40 }, secs = { 34, 52 } },
        -- snow: `count` soft flakes (the dust mote, white) falling past
        -- the window, each from its own place at its own pace: size (a
        -- share of the window's width, smallest and largest), seconds to
        -- fall the window's height (fastest, slowest), how far it drifts
        -- sideways on the way down (a share of the width) and how strong
        snow = { count = 14, size = { 0.035, 0.075 }, secs = { 7, 13 }, drift = 0.25,
            alpha = { 0.45, 0.85 }, color = { 0.95, 0.97, 1.00 } },
    },

    -- 0.8.1: the room's quiet sounds, the game's own (file IDs), on the
    -- ambience channel: the fire's crackle in every light, the rain
    -- outside while it rains. A sound is played again
    -- when it ends (or every `every` seconds on a client that can't tell),
    -- and fades out over `fade` milliseconds when it stops.
    sounds = {
        fire = 565519,
        rain = 538983,
        rainWith = { rain = true },
        every = 9,
        fade = 1200,
    },

    -- the dark veil over the room while a leaf or a book is open, and the
    -- stronger one of the "dimmer room" setting (r, g, b, alpha)
    veil = { 0.02, 0.015, 0.01, 0.62 },
    dimmer = { 0, 0, 0, 0.30 },

    -- a leaf (Journal, Companions, Copy, Options): its paper (0.8.1 part 5:
    -- the book's cream paper, written in ink), its ink edge, and how far it
    -- stays from the room's sides and its top and bottom (shares of the
    -- width and the height). The Journal's ledger is in UI.PAPER.journal.
    leaf = {
        paper = "Interface\\AddOns\\Retold\\Media\\Book\\paper.png",
        tint = { 1.00, 0.98, 0.93 },
        edge = { 0.36, 0.23, 0.10, 0.90 },
        corner = "Interface\\AddOns\\Retold\\Media\\Book\\corner.png",
        -- (0.8.2: a smaller page, so the study shows around it and its
        -- own x reads as the page's, not the window's)
        margin = { 0.075, 0.075 },
        -- 0.8.1 fix part 5: a leaf is bound like the book. Its page lies in
        -- dark leather (border px wide) with a brass corner at each corner
        -- (cornerSize px; the ledger's own, smaller: ledgerCorner), and its
        -- name is written on a red ribbon at the top. The ribbon is a share
        -- of the room's width (between its min and max px), aspect wide;
        -- text is where its words go (shares of the ribbon: left, top,
        -- right, bottom), in the book's title face at titleSize, in
        -- titleInk with a dark shadow. On the paper leaf the ribbon stands
        -- rise px above the leaf's top; over the Journal's ledger it laps
        -- the ledger's top by lap px. Made by Dev/book/make_window_art.py.
        frame = {
            leather = "Interface\\AddOns\\Retold\\Media\\Book\\frame-leather.png",
            corner = "Interface\\AddOns\\Retold\\Media\\Book\\frame-corner.png",
            ribbon = "Interface\\AddOns\\Retold\\Media\\Book\\frame-ribbon.png",
            border = 12, cornerSize = 40, ledgerCorner = 30,
            -- the page's own brass x (back to the study), px
            closeSize = 34,
            ribbonShare = 0.28, ribbonMin = 200, ribbonMax = 270, aspect = 4,
            text = { 0.20, 0.14, 0.80, 0.62 },
            titleSize = 17, titleInk = { 1.00, 0.91, 0.72 },
            rise = 14, lap = 26,
            -- the page's own edge on the leather (r, g, b, a)
            pageEdge = { 0.10, 0.06, 0.03, 0.85 },
        },
    },
    -- brass plates (the plaque's older plate; 0.8.1 fix part 4: the tags,
    -- the knob and the arrows have their own pictures)
    brass = "Interface\\AddOns\\Retold\\Media\\Book\\plaque.png",
    -- the ink engraved on brass, and the light caught under the cut
    brassInk = { 0.22, 0.12, 0.04 },
    brassCut = { 1.00, 0.92, 0.66, 0.55 },
    seal = "Interface\\AddOns\\Retold\\Media\\Book\\seal.png",
    sealTint = { 1, 1, 1 },

    -- a sheet of paper lying over the room: the first visit's letter, the
    -- guide's notes and the What's new page. Its inks (body as r, g, b
    -- and as hex, headings and quiet lines as hex), its edge, and the
    -- guide's gold arrow (drawn pointing down)
    sheet = {
        paper = "Interface\\AddOns\\Retold\\Media\\Book\\page.png",
        ink = { 0.11, 0.07, 0.03 }, inkHex = "1c1208",
        head = "8a2a1a", muted = "5a3a1a",   -- (0.8.3: the Journal's red heading ink)
        edge = { 0.42, 0.30, 0.14, 0.95 },
        -- the wax seal is painted red with a quill pressed in, so it is
        -- drawn as it is (sealMark: draw the quill over it, for a plain seal)
        sealColor = { 1, 1, 1 }, sealMark = false,
        quill = "Interface\\AddOns\\Retold\\Media\\Book\\quill.png",
        check = "Interface\\Buttons\\UI-CheckBox-Check",
        arrow = ART .. "arrow.png",
        -- the ink of a link on the paper (1.1.0: the welcome card and its note)
        link = "8a5a00",
        -- 1.1.0 (the author's art, Dev/room/make_welcome_art.py): the
        -- welcome card's own ink stamp (book, quill and flame in a double
        -- ring), the campfire divider (the card and the news letter), and
        -- the ember: a slow hearth glow behind the stamp and a few embers
        -- drifting up behind the card. Embers and glow follow Room motion
        -- (UI.roomMotion.On); with it off the glow stands still at `rest`
        -- and there are no embers.
        welcome = {
            stamp = "Interface\\AddOns\\Retold\\Media\\Paper\\retold-welcome-stamp.png",
            stampSize = 84, turn = -3,
            divider = "Interface\\AddOns\\Retold\\Media\\Paper\\retold-campfire-divider.png",
            dividerW = 288, dividerH = 36, dividerAlpha = 0.9,
            ember = "Interface\\AddOns\\Retold\\Media\\Paper\\retold-ember-particle.png",
            glow = { size = 150, color = { 1.00, 0.70, 0.42 }, low = 0.16, high = 0.34, rest = 0.24, secs = 4 },
            -- each ember: x (share of the card's width; outside 0..1 is
            -- beside it), its size, how far it rises, how long it takes,
            -- how far it sways, its brightest and when it first starts
            embers = {
                { x = -0.10, size = 18, rise = 300, secs = 11.0, sway = 14, peak = 0.55, delay = 0.0 },
                { x = -0.05, size = 12, rise = 240, secs = 8.5, sway = -10, peak = 0.40, delay = 3.2 },
                { x = 1.07, size = 16, rise = 340, secs = 12.5, sway = -16, peak = 0.50, delay = 1.4 },
                { x = 1.13, size = 10, rise = 220, secs = 9.0, sway = 9, peak = 0.35, delay = 5.1 },
                { x = 1.03, size = 13, rise = 280, secs = 10.0, sway = 12, peak = 0.45, delay = 7.0 },
            },
        },
    },

    -- the glow and the gold name of the object under the mouse
    hover = { glow = ART .. "glow.png", color = { 1.00, 0.84, 0.40, 0.55 }, grow = 1.5 },
    -- 1.1.1 (the author 10 Dec: the room looked cluttered with every name
    -- out): the parchment names that float by the room's things (Journal,
    -- Record, Companions, Import, Options) show only while the mouse is on
    -- the thing, fading in over `fadeIn` seconds and out over `fadeOut`.
    -- A thing never used yet keeps its name out (the first visit), and
    -- Options > Effects > Always show room labels keeps them all out. The
    -- bookcase's plates and the stand's bookmark belong to the furniture
    -- and always show.
    labels = { fadeIn = 0.18, fadeOut = 0.35 },
    -- 0.8.2: the tooltip in the window, on the shelf tags' parchment (it
    -- was the game's grey one, and the room's objects had a gold name and
    -- a glow): the paper (Dev/room/make_tip_art.py), drawn in nine pieces
    -- (`slice`: the share of the art kept as each corner, `corner`: their
    -- size on screen), its widest, the room inside its edge (x, y), the
    -- face and size of its title and of its lines, the gap between them,
    -- its inks (a pale color written in a line turns `muted`; a strong
    -- one keeps its hue, darkened to `lum`) and the shadow it casts
    -- (x, y, how dark)
    tip = { file = ART .. "tip-paper.png", slice = 0.16, corner = 8, width = 260, pad = { 12, 9 },
        -- 0.8.3: in the Journal's own type ("journal", the game's font),
        -- the title in the Journal's red heading ink (UI.PAPER.head)
        title = { "journal", 13 }, body = { "journal", 12 }, gap = 3,
        ink = { 0.16, 0.09, 0.03 }, muted = "6a4a26", lum = 0.26,
        shadow = { 3, -4, 0.40 } },
    labelColor = "ffd100",

    -- 1.1.0 (sets, C5): an armor set made whole stands on the mantel as a
    -- small keepsake: the set's helm (else its chest, else its last piece)
    -- as the game draws it, in a round brass rim, set up between the two
    -- candles (UI_RoomTrophies.lua). `from`, `to`: the stretch of the
    -- mantel's top they share (x, shares of the width); `foot`: the line
    -- they stand on (y); `size`: one keepsake's width; `most`: how many
    -- stand there (the newest; the rest are named on hover); `tone`:
    -- desaturated and warmed toward the room so a bright icon never
    -- outshines the painting.
    trophies = { from = 0.765, to = 0.875, foot = 0.4965, size = 0.026, most = 3, shade = "mantel", ground = "stand",
        rim = "Interface\\AddOns\\Retold\\Media\\Tale\\rim-small.png", icon = 0.74,
        tone = { desaturate = 0.30, tint = { 0.92, 0.86, 0.78 } }, hover = { 1.00, 0.96, 0.90 } },
}

UI.ROOM_THEMES = { study = study }
UI.ROOM_THEME = study
