local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- READING BY THE FIRE, THE NUMBERS (1.4.0).
-- The view is its own layer: a warm dark veil over the whole screen and a
-- stage 1.6 wide to 1 high in the middle of it (UI_AwayStage.lua). On the
-- stage, back to front: the live Study room itself (UI_AwayRoom.lua: the
-- painted room, the window's weather, the candles and the hearth fire, with
-- the desk, the bookcase and every button put away), a warm dark reading
-- scrim over it, the player's own figure (UI.reader, UI_AwayStage.lua) as a
-- fireside portrait, the soft dark edges round the stage and the crisp foot
-- cut the figure's chest dissolves into (`edges`), the story drifting in the
-- dark column on the right (UI_Away.lua), and on the bottom row a small
-- open book (a click opens the story) beside the envelope while letters
-- wait (UI_FireLetter.lua).
--
-- The paintings' rects are NOT here: they are written once, in the art
-- registry (UI_ArtSpaces.lua, space "away"). Everything below is a share of
-- the stage (x, y, w, h from its top left) unless it says otherwise.
-- How the words come and go (pace, colours, the mist and the smoke) stays in
-- the room theme's `away` block (UI_StudyTheme.lua).
-- =========================================================
-- the figure stands on this share of the stage's width
local CX = 0.340

UI.AWAY_THEME = {
    cx = CX,
    -- the veil over the whole game: a deep warm sepia-black (1.4.0, the
    -- fireside portrait, the author 20 Dec: 96 percent, so the quest tracker,
    -- the minimap, meters and other addons' panels never show round the
    -- study; the view still closes at once on a fight, moving, a key or a click)
    veil = { color = { 0.02, 0.015, 0.01 }, alpha = 0.96 },
    -- the soft edges INSIDE the stage, in the veil's colour, so the study melts
    -- into the dark round it instead of sitting in a hard box. They lie above
    -- the warm wash (which would draw the box back) and under the words.
    -- top, left, right: `alpha` at the stage's edge to clear inward, `size` a
    -- share of the stage's height deep. The foot, the whole width: clear at
    -- foot[1] to `alpha` at foot[2] (shares of the height from the top), then
    -- solid to the foot: the portrait's vignette, where the figure's chest and
    -- arms dissolve and its cut edge (y 0.98) lies under the solid part.
    -- (20 Dec: raised from 0.74/0.92 so the dark takes the figure from mid
    -- chest, and hanging arms melt away on every race)
    -- (20 Dec, later, the author: the long soft foot left tall figures' waists
    -- and hanging arms as a dark ghost in the half-dark. Now a crisp cut: a
    -- tight feather from clear at foot[1] to `footAlpha` at foot[2] (0.07 of
    -- the stage's height), then fully solid to the foot, the bottom 17
    -- percent, under the small book, the envelope and the links)
    edges = { size = 0.06, alpha = 0.96, foot = { 0.76, 0.83 }, footAlpha = 1.0 },
    -- the stage: this share of the screen's height, never wider than `most` of
    -- its width; always 1.6 to 1 (ultrawide screens never stretch the painting)
    stage = { height = 0.78, most = 0.92, aspect = 1.6,
        -- the stage's own ground under the painting (seen while it is pending)
        ground = { 0.08, 0.055, 0.04, 1 } },
    -- seconds: the view comes in, then the first words begin
    open = 1.4, first = 2.0,

    -- the player's figure: a box on the stage that is flush with its top
    -- (y 0, 0.98 high) and 0.64 wide (x 0.02 to 0.66), so tall hair, ears,
    -- horns and helms never shear flat and wide shoulders never clip at the
    -- sides. The camera stands back, straight on and level (`cam`: yards from
    -- the figure and above its feet; `fov` the vertical field of view). `turn`:
    -- radians toward the story text on the right (positive turns right: proven
    -- on five races in the 20 Dec shots; 0.35 is about 20 degrees, a race's
    -- fourth framing number replaces it). The size and height are not
    -- guessed per race: UI.reader.Frame reads the model's own bounding box and
    -- takes them from `frame` below; a race's row (scale, lift) is only a
    -- multiplier and an offset on top, and the numbers used when the game
    -- does not say the box.
    figure = { rect = { CX - 0.320, 0.000, 0.640, 0.980 }, fov = 0.5, cam = { d = 3.40, z = 1.45 }, turn = 0.35,
        anim = 0,   -- the game's plain standing idle (never a sit)
        -- the firelight on the figure. 20 Dec (seen in game: every figure drew
        -- a flat black silhouette, only glowing eyes showing): the light had
        -- been dimmed to a faint ambient and given a raw light type number, so
        -- nothing reached the face. Now as the book's figures (UI_Figures.lua),
        -- which draw lit: a directional light (the game's own enum value, asked
        -- only where the client names it) travelling from the camera's side,
        -- from the hearth on the left and a little above, warm; the ambient is
        -- a warm low glow so no face ever drops to black, well under the
        -- book's 0.55 grey so the figure sits in the firelit room, not a studio.
        -- (20 Dec, later: the diffuse a tenth warmer, amber from the hearth,
        -- was 0.80,0.58,0.36; same strength so dark armour still reads.)
        -- `flicker`: while the view shows and Animate the study is on, the
        -- diffuse light's strength moves with the hearth: three slow sines
        -- (seconds) together, at most `share` up and down around the base.
        light = { dir = { -0.60, 0.45, -0.66 }, diffuse = { 0.86, 0.59, 0.31 }, ambient = { 0.30, 0.23, 0.18 },
            flicker = { periods = { 1.7, 2.9, 5.3 }, share = 0.07, every = 0.05 } },
        -- a soft dark shadow behind the head and shoulders, so the figure reads
        -- against the lit room (glow.png tinted; x, y, w, h shares of the stage)
        shadow = { rect = { CX - 0.170, 0.24, 0.340, 0.56 }, color = { 0.04, 0.02, 0.01 }, alpha = 0.30 },
        -- The natural scale curve, from the model's real height h and its side
        -- to side width w (yards, as the game reports its box; the depth, snout
        -- to tail, never counts): by height, short models (h up to `short`) at
        -- `shortScale`, rising to 1.00 at `full`, a taller one min(1, tallH / h)
        -- (no jump anywhere); then by width min(that, wideW / w); never under
        -- `least`, never above 1.00. The head's room under the stage's top (a
        -- share of the stage's height): `roomShort` for a short model,
        -- `roomTall` for one of tallH or more (never under `roomLeast`), in
        -- between by height.
        -- `back`: medium and tall figures drawn this much smaller (0.80: pulled
        -- back a fifth, so the shoulders sit between the hearth and the window
        -- and the idle sway reads as breathing), none for a short one, eased
        -- in from `short` to `full`. A short figure stands higher (roomShort
        -- 0.30, was 0.40) so a Gnome's shoulders and chest clear the foot fade.
        frame = { short = 1.50, shortScale = 0.88, full = 1.80, tallH = 2.00, wideW = 1.40, least = 0.60,
            back = 0.80,
            roomShort = 0.30, roomTall = 0.30, roomLeast = 0.28,
            -- `drop`: medium and tall figures stand this share of the stage's
            -- height lower (eased in from `short`, none, to `full`, all of
            -- it), so their chest meets the crisp foot cut like a Gnome's
            -- (20 Dec, the author; a Gnome stays where she is)
            drop = 0.05,
            -- no box from the game: a conservative size and lift
            fallbackScale = 0.85, fallbackLift = 0.08 } },
    -- The warm dark reading scrim laid over the live Study room (UI_AwayRoom.lua),
    -- sepia-black: a share of the stage's width and the strength there. Left:
    -- a soft vignette (a little darker at the very edge) so the lit room glows
    -- behind the figure; ramping from `from` to `to` over the text's side so
    -- the serif text reads crisp (the ramp ends at 0.62 so the words' column,
    -- from x 0.615, sits on the full strength; the foot is the edges' job).
    scrim = { color = { 0.05, 0.035, 0.02 },
        edge = { 0.00, 0.22, 0.55, 0.46 },      -- x0, x1, alpha at x0, alpha at x1
        left = 0.46,                             -- flat strength from edge.x1 to ramp.x0
        ramp = { 0.48, 0.62, 0.46, 0.83 } },    -- x0, x1, alpha at x0, alpha at x1; then flat at the last
    -- One row by race and sex: { scale, lift, aside [, turn] } (a fourth number
    -- replaces figure.turn for that row). Size and height come from
    -- the model's own box (`figure.frame`); here scale is a multiplier on that
    -- (1 = as framed), lift yards added to it, aside yards to the right (minus:
    -- toward the fire). All start neutral: the author tunes a row in game with
    -- /retold test awayposes only where a race still looks off. The rows' names
    -- are every race of Forever, the Skyborne both ways, and the few the game's
    -- figures know besides; `default` for any race not listed.
    framing = {
        default = { 1.00, 0.00, 0 },
        [1] = { name = "Human", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [2] = { name = "Orc", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [3] = { name = "Dwarf", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [4] = { name = "Night Elf", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [5] = { name = "Undead", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        -- (the long snout makes any turn read stronger: 0.21, about 12 degrees)
        [6] = { name = "Tauren", m = { 1.00, 0.00, 0, 0.21 }, f = { 1.00, 0.00, 0, 0.21 } },
        [7] = { name = "Gnome", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [8] = { name = "Troll", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [9] = { name = "Goblin", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [10] = { name = "Blood Elf", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [11] = { name = "Draenei", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [22] = { name = "Worgen", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [95] = { name = "Skyborne (High Order)", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
        [96] = { name = "Skyborne (Windshaper)", m = { 1.00, 0.00, 0 }, f = { 1.00, 0.00, 0 } },
    },
    -- the order /retold test awayposes steps through (the four of the release
    -- check first: Gnome, Tauren, Night Elf, Human)
    poseOrder = { 7, 6, 4, 1, 3, 2, 5, 8, 95, 96, 10, 11, 9, 22 },

    -- the story's column: the dark right side of the room, clear of the
    -- figure's box (which ends at x 0.660) and of the bottom row (from y 0.830).
    -- size and line: the type's height and the line's, shares of the stage's
    -- height; `drift` how far the page may float up before it goes.
    words = { rect = { 0.615, 0.120, 0.345, 0.640 }, size = 0.034, line = 0.052, least = 12 },
    -- the book's name, who wrote it and when (top left), and the quiet line
    -- of what a click and a key do (top right); shares of the stage's height
    corner = { width = 0.52, at = { 0.027, 0.036 }, size = 0.026, by = 0.020, least = 12, alpha = 0.60, byAlpha = 0.45, hintAlpha = 0.40 },
    -- the small links at the bottom, one row (sound, don't open, change the
    -- look): right edge at `right` (left of the small open book), `bottom`
    -- units up, inside the foot fade's solid dark
    links = { right = 0.700, bottom = 12, gap = 16, row = 20, size = 12, alpha = 0.7 },
    -- fireGlow: a soft warm wash over the stage (the share 100 gives `alpha`;
    -- 0 is none), added over the room and the figure, under the words
    glow = { color = { 1.00, 0.62, 0.32 }, alpha = 0.07,
        -- the firelight breathes: two slow sines (seconds) together at most this
        -- share of the glow's own strength, up and down
        breathe = { periods = { 3.1, 7.3 }, share = 0.15 } },
    -- the look page (UI_FireLook.lua): top left of the stage, clear of the words
    sheet = { at = { 24, -84 } },
    -- the fade-in: a dark curtain over the stage lifts as the veil comes in
    -- (UI_AwayLife.lua); `hover`: the small open book's warm light under the pointer
    life = { curtain = { 0.03, 0.02, 0.015 }, hover = 0.14, hoverSecs = 0.15 },
}
