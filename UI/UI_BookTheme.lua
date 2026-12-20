local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE BOOK'S THEME (0.8.1). Everything about how a book looks lives here
-- and nowhere else: its pictures, its type, its paper and ink, its sizes
-- and the leather it is bound in. The book's code (UI_Book*.lua,
-- UI_Shelf.lua, UI_Scenes.lua) asks this table by name ("body", "cover",
-- "page") and never names a file or a size of its own.
--
-- A new style for the book is a new folder of pictures and a new table
-- like `bound` below, then UI.BOOK_THEME pointed at it. No code changes.
-- The type is shipped with the addon (Media/Fonts, SIL Open Font
-- License, see CREDITS.md); each face has a game font to fall back on.
-- =========================================================
local ART = "Interface\\AddOns\\Retold\\Media\\Book\\"
local FONTS = "Interface\\AddOns\\Retold\\Media\\Fonts\\"

local bound = {
    name = "Bound in leather",
    art = ART,

    -- the faces: each with the game font it falls back on when a client
    -- can't load it
    fonts = {
        -- 1.4 Build 2c: Crimson Pro (SIL OFL 1.1) for the body, warmer and
        -- thicker than EB Garamond was in the game: medium for the text,
        -- medium italic, and the sturdy weights for the study's desk journal
        -- (its lead-ins, slip titles and the name line): upright, never thin
        body   = { file = FONTS .. "CrimsonPro-Medium.ttf", fallback = "Fonts\\FRIZQT__.TTF" },
        italic = { file = FONTS .. "CrimsonPro-MediumItalic.ttf", fallback = "Fonts\\FRIZQT__.TTF" },
        strong = { file = FONTS .. "CrimsonPro-SemiBold.ttf", fallback = "Fonts\\FRIZQT__.TTF" },
        bold   = { file = FONTS .. "CrimsonPro-Bold.ttf", fallback = "Fonts\\FRIZQT__.TTF" },
        title  = { file = FONTS .. "IMFellEnglishSC.ttf", fallback = "Fonts\\MORPHEUS.TTF" },
        -- 0.8.1: the engraver's capitals (Cinzel Bold), for the titles on
        -- the spines and the shelf tags: clear at small sizes
        label  = { file = FONTS .. "Cinzel-Bold.ttf", fallback = "Fonts\\MORPHEUS.TTF" },
        -- 0.8.3: the Journal's own type (the game's font, as its run list
        -- writes it), so the Library reads in the same hand
        -- 1.0.1 (the author): a hand written in ink, for signatures (Pinyon Script)
        sign   = { file = FONTS .. "PinyonScript-Regular.ttf", fallback = "Fonts\\FRIZQT__.TTF" },
        journal = { file = "Fonts\\FRIZQT__.TTF", fallback = "Fonts\\FRIZQT__.TTF", object = "GameFontNormal" },
    },

    -- the type on a page: the body size grows with the page's width
    -- (one step for each width passed), the rest is measured from it
    type = {
        -- (0.8.1 fix part 4: one step larger, 15 before)
        body = 16, grow = { 300, 380, 470, 560 },
        -- 1.0.1: points added by Options > Effects > Book text size
        larger = { NORMAL = 0, LARGE = 2, LARGER = 4 },
        spacing = 4,        -- between the lines of a paragraph
        paraGap = 9,        -- between paragraphs
        title = 24, smallTitle = 19, titleAt = 260,  -- a story's title (small pages: smallTitle)
        chapter = 5,        -- a chapter's heading: body + this
        facts = -1,         -- the facts under a title: body + this
        pageNumber = 13,
        -- the large first letter of a chapter: this many lines of body
        -- type tall, in the title face
        dropCap = { lines = 2, size = 2.5 },
    },

    -- where the words sit on a page (pixels): the outer side, the spine
    -- side, top and bottom, and the leather around the pages
    pad = { x = 26, gutter = 34, top = 24, bottom = 34, border = 14 },
    -- one page when the book is narrower than this
    singleBelow = 460,

    -- paper and ink. Each page style is one entry (Options: Pages).
    -- body is the ink of the prose, head of titles, muted of small notes.
    -- 0.8.1 part 3: one light cream paper (the dark night pages are gone);
    -- tone warms it (red, green and blue are multiplied by tone, tone *
    -- 0.97 and tone * 0.92)
    pages = {
        -- (0.8.1 fix part 4: the ink darker, the small notes most of all)
        PARCHMENT = { tex = "paper", tone = 0.96, body = { 0.06, 0.04, 0.02 }, head = "4e0e06", muted = "43290f", shadow = 0 },
        LIGHT     = { tex = "paper", tone = 1.00, body = { 0.05, 0.03, 0.01 }, head = "4e0e06", muted = "43290f", shadow = 0, bright = true },
    },
    -- the light on a page: the shadow where it dips into the fold, its
    -- sag at the spine, a soft light where it rises (drawn for a
    -- right-hand page; the left one shows it turned)
    pageShade = "pageshade",
    -- the stacks of page edges at the book's outer sides (pixels): the
    -- left grows and the right shrinks as you read, each between min and
    -- max wide (max grows with the book)
    edges = { tex = "edges", min = 2, max = 9, perHeight = 0.016 },
    -- 1.0: a thick book. The story opens on the Journal's own ledger (its
    -- stacked page edges painted at both sides, its deep middle fold), set
    -- in a rim of the cover's leather. `pages`: where the paper of the
    -- left and right page lies across the picture (left, middle, right,
    -- shares of its width; it fills the picture's height); `padOuter`:
    -- more room on a page's outer side, for the torn edge (a share of the
    -- ledger's width); `light`: how strong the page's own light and fold
    -- shadow lie over it (the ledger has its own fold). The stacks
    -- (`edges`) stand on the leather rim beside it, `edgeInset` of the
    -- height in from the top and bottom.
    ledger = { tex = "Interface\\AddOns\\Retold\\Media\\Paper\\journal.png",
        pages = { 0.075, 0.5, 0.925 }, padOuter = 0.02, light = 0.45, edgeInset = 0.035 },

    -- the leather a book is bound in: the spine's colour, made deeper
    -- and richer (sat), then lifted for the grey leather picture it tints
    -- (lift), no channel above max. A blue book is deep blue leather.
    -- (0.8.1 part 3: what the shelf's tooltips and chronicles still tint;
    -- a book's own covers are the painted ones below)
    leather = { tex = "cover", sat = 2.2, lift = 1.12, max = 0.62 },

    -- 0.8.1 part 3: the painted covers. A book is bound in the cover whose
    -- leather is nearest its spine's colour (by hue; a grey spine is
    -- black leather). color is the leather's own colour on the painting.
    -- The title is written on the brass plate (plate: x, y, w, h as
    -- shares of the cover) in dark ink, or in gold on a dark plate. Inside
    -- both covers is the marbled
    -- endpaper. The open book's leather border is cut from the cover's
    -- plain leather (leatherCut: left, right, top, bottom).
    -- 0.8.1 fix part 4: each leather has its own back cover (`back`):
    -- plain, with our emblem pressed in blind, no title plate
    -- 1.0: `summary` is the back cover's words, a quiet ink mixed toward
    -- each leather (rose-gold on red, pale steel on navy...)
    covers = {
        { file = "cover-red",    back = "back-red",    plain = "plain-red",    color = { 0.39, 0.07, 0.07 }, summary = { 0.84, 0.62, 0.52 } },
        { file = "cover-green",  back = "back-green",  plain = "plain-green",  color = { 0.06, 0.20, 0.10 }, summary = { 0.68, 0.76, 0.58 } },
        { file = "cover-navy",   back = "back-navy",   plain = "plain-navy",   color = { 0.05, 0.13, 0.22 }, summary = { 0.68, 0.74, 0.84 } },
        { file = "cover-purple", back = "back-purple", plain = "plain-purple", color = { 0.19, 0.08, 0.25 }, summary = { 0.76, 0.66, 0.82 } },
        { file = "cover-plum",   back = "back-plum",   plain = "plain-plum",   color = { 0.23, 0.09, 0.19 }, summary = { 0.82, 0.64, 0.73 } },
        { file = "cover-brown",  back = "back-brown",  plain = "plain-brown",  color = { 0.33, 0.15, 0.07 }, summary = { 0.86, 0.70, 0.52 }, darkPlate = true },
        { file = "cover-black",  back = "back-black",  plain = "plain-black",  color = { 0.07, 0.06, 0.06 }, summary = { 0.74, 0.70, 0.64 }, black = true },
    },
    -- 1.4 (Build 3b): `plain` is the same leather with no plate, no straps and
    -- no pressed stamp, spine on the left (Media/Book/plain-*.png, 384 x 512,
    -- all seven on one outline). The stand and the 1.4 bookcase wear it; the
    -- Full Book's own covers keep `file` and `back`. `plainMid` is the board's
    -- middle on a plain cover (the spine takes the left of it), as a share of
    -- the width: the emblem and the title stand on it.
    plainMid = 0.54,
    -- 1.4 (Build 3b): the open bezel an emblem is set into, by the book's kind
    -- word (ns.BookKindWord). Every bezel's hole is the same share of its
    -- square, so one number sizes them all: the bezel's side is `bezelSize`
    -- emblem discs; the halo stands `bezelHalo` discs wide around it; the
    -- widest outline (the lion) reaches `bezelReach` disc radii from the middle.
    bezels = { dungeon = "bezel-dungeon", raid = "bezel-raid", party = "bezel-party", world = "bezel-world" },
    bezelSize = 2.065, bezelHalo = 2.0, bezelReach = 1.78,
    -- 1.0: a closed book is `short` of its height shorter than a page (the
    -- covers in the open book, on the shelf and in the Library keep
    -- theirs). It is drawn shorter by leaving out a band of plain leather
    -- (from `seam` of the picture's height down), so the brass keeps its
    -- shape; the leather under the seam is blended in over `blend`.
    coverCut = { short = 0.08, seam = 0.70, blend = 0.05 },
    -- 1.0: the back cover's summary sits at the top, between `top` and
    -- `bottom` (shares of the cover's height; the round stamp in the middle
    -- is never written over), in `sizes` (largest to smallest); a summary
    -- that doesn't fit loses its last sentences, never ends in "...".
    backSummary = { top = 0.11, bottom = 0.35, sizes = { 16, 15, 14, 13, 12 }, width = 0.72, maxChars = 420 },
    -- 0.8.1 fix part 4: what lies over a front cover, by the story's kind
    -- (a dungeon's iron bands, an open-world book's wear), and the red
    -- ribbon a gift is tied with
    looks = { dungeon = "look-iron", raid = "look-iron", world = "look-worn", gift = "look-gift" },
    -- a spine this grey (its brightest channel minus its darkest) is black leather
    greyBelow = 0.07,
    plate = { 0.276, 0.195, 0.464, 0.152 },
    plateInk = { 0.22, 0.12, 0.04 }, plateGold = { 1.00, 0.84, 0.42 },
    -- 0.8.3 (the author, 3 Dec): one cover, big on the open book and small
    -- on the Library shelf (UI_CoverFace.lua).
    -- `plateText`: the title's box inside the painted plate (shares of
    -- the plate's width and height; the frame takes the rest).
    -- `plateDrop`: under a look that lies across the top (`looks`, the
    -- iron bands) the plate sits `by` of the cover's height lower: its
    -- part of the painting (`cut`: left, top, right, bottom as shares of
    -- the cover) is drawn again there, and the same part of the plain
    -- back cover hides its old place, both soft-edged (`mask`).
    -- `stamp`: the place's picture pressed in gold under the plate: its
    -- middle `y` down the cover (`lowY` more under a dropped plate), `size`
    -- of the cover's width across; only the picture's inside (`crop`,
    -- our icons carry a frame), without colour, in `gold`, over the
    -- leather's own colour darkened to `under` (`lift`: see below); a thin brass `rim`, the
    -- shade it throws inside (`shade`), a soft pressed `halo` around.
    -- (Build 2c: the painted plate's clear cream inside is about 0.79 x
    -- 0.64 of it; the title's box keeps real padding inside that)
    plateText = { 0.66, 0.54 },
    plateDrop = { looks = { ["look-iron"] = true }, by = 0.06, cut = { 0.22, 0.155, 0.80, 0.39 }, mask = "mask-soft" },
    -- (Build 2c: burnished gold #e8c982 at full strength over the leather
    -- darkened to 0.60, and `lift`, the same emblem added over itself so
    -- a dark picture still pops)
    stamp = { y = 0.54, lowY = 0.04, size = 0.30, crop = { 0.16, 0.84 }, gold = { 0.910, 0.788, 0.510 }, alpha = 1.0,
        lift = 0.35, under = 0.60, mask = "mask-round", rim = "stamp-rim", rimSize = 1.07, shade = "stamp-shade",
        halo = "Interface\\AddOns\\Retold\\Media\\FX\\glow.png", haloSize = 1.30, haloAlpha = 0.45 },
    leatherCut = { 0.22, 0.78, 0.45, 0.88 },
    endpaper = "endpaper",

    -- 0.8.1 part 3: the book's buttons are painted icons (64x64), with a
    -- soft glow on hover and a press of one pixel
    icons = {
        close = "icon-close", music = "icon-speaker", mute = "icon-mute", contents = "icon-contents",
        menu = "icon-menu", prev = "icon-prev", next = "icon-next", quill = "icon-quill",
        share = "icon-share", bookmark = "icon-bookmark", map = "icon-map",
        -- 0.8.1 fix part 4: the party picture's brass buttons on a page
        sceneLess = "icon-scene-less", sceneMore = "icon-scene-more", sceneBig = "icon-scene-big",
        scenePrev = "icon-scene-prev", sceneNext = "icon-scene-next",
    },
    iconSize = 28, closeSize = 38, arrowSize = 30,
    -- the painted emblem over a chapter's heading (pixels)
    emblemSize = 40,

    -- 1.0: inks set by hand for the paper (never worked out from a game
    -- colour): what the world's people say, a greyish purple (it was rust)
    inks = { npcSaid = "5a4c70" },
    -- 1.0: a level-up beat (UI_LevelCard.lua): its words in a dark ember
    -- ink after a small gold star (the map's star, cut by
    -- Dev/book/make_star.py), the card under the mouse. A tenth step is
    -- its own centred line, `milestone` larger, under its chapter emblem
    -- (the same as on the Journal's Road page: ns.MilestoneEmblem in
    -- Road.lua), with a thin rule under it.
    level = {
        ember = "7a4a0e", star = "star", milestone = 3,
        card = { width = 300, star = 24, portrait = { 72, 96 }, ink = "2a1a0c", head = "4e0e06", muted = "6a5030", gap = 3 },
    },

    -- the pictures, by what they are
    pictures = {
        cover = "cover", corner = "corner", flourish = "flourish", shade = "shade",
        trim = "trim", bossInk = "boss_ink", paper = "paper",
    },

    -- the closing and opening of a cover (seconds), and how dark the
    -- leather turns as it swings toward the spine (0 to 1)
    -- (0.8.1 part 3: with two pages it turns all the way over, its inside
    -- fading into the page under it over the last innerFade of the turn)
    -- putAway: seconds a book rests on its closed back cover before it
    -- goes back to its shelf by itself (never while the mouse is on it);
    -- readAgain: how long it still waits after the mouse leaves it
    -- (0.8.1 last test: every move of the book is about half again as
    -- slow, it read as too fast in game)
    cover = { swing = 1.0, slide = 0.45, swingShade = 0.55, innerFade = 0.25, putAway = 4, readAgain = 1 },
}

UI.BOOK_THEME = bound

-- 0.8.1 part 3: the painted cover for a leather colour {r, g, b} (a
-- spine's or a chronicle's): the nearest by hue, a grey one is black
function UI.BookCover(col)
    local T = UI.BOOK_THEME
    col = type(col) == "table" and col or { 0.4, 0.1, 0.1 }
    local r, g, b = col[1] or 0, col[2] or 0, col[3] or 0
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local best, bestD
    for _, c in ipairs(T.covers) do
        local d
        if hi - lo < T.greyBelow then
            d = c.black and 0 or 9
        elseif c.black then
            d = 9
        else
            local s1, s2 = r + g + b, c.color[1] + c.color[2] + c.color[3]
            d = math.abs(r / s1 - c.color[1] / s2) + math.abs(g / s1 - c.color[2] / s2) + math.abs(b / s1 - c.color[3] / s2)
        end
        if not bestD or d < bestD then best, bestD = c, d end
    end
    return best
end

-- The file of a picture of the book, by its name in `pictures` (or a
-- file name in the art folder)
function UI.BookArt(name)
    local T = UI.BOOK_THEME
    return T.art .. ((T.pictures[name] or name) .. ".png")
end

-- =========================================================
-- Fonts. UI.BookFont(fs, "body", size) sets a face on a FontString and
-- falls back to the game's own font when this client can't load the
-- file. 0.8.1 (seen in game): the game can refuse a face while it is
-- still loading and take it a moment later, so a refusal only falls back
-- for that one call and the face is asked again the next time; the first
-- refusal and a later success are each logged once.
-- UI.BookFontPath(kind) is the file in use.
-- =========================================================
do
    local refused, loaded, setAgain = {}, {}, {}
    local Same
    -- (1.4 Round A) every text that fell back to the game's font, with the
    -- face it asked for: { kind, size, flags }. Weak keys: a text the game
    -- throws away leaves the list by itself.
    local pending = setmetatable({}, { __mode = "k" })
    UI.bookFontPending = pending
    -- (1.1.0a) a face asked before the world is entered is not judged: the
    -- game takes the book's faces a moment after that. It falls back for
    -- that call and is not logged as refused (it waits on the list above).
    local worldIn = false
    -- (a face that follows a game font object takes that object's file)
    local function File(f)
        local o = f.object and _G[f.object]
        if o and o.GetFont then
            local ok, path = pcall(o.GetFont, o)
            if ok and type(path) == "string" and path ~= "" then return path end
        end
        return f.file
    end
    function UI.BookFontPath(kind)
        local f = UI.BOOK_THEME.fonts[kind] or UI.BOOK_THEME.fonts.body
        if refused[kind] and not loaded[kind] then return f.fallback end
        return File(f)
    end
    -- sets the face; true when the game really took it
    local function Apply(fs, f, size, flags)
        local file = File(f)
        local ok, res = pcall(fs.SetFont, fs, file, size, flags)
        -- (only the file's own name is compared: the game may write
        -- the path its own way)
        local got = fs.GetFont and select(2, pcall(fs.GetFont, fs))
        local base = (file:match("([^\\/]+)$") or file):lower()
        return ok and res ~= false and (got == nil or tostring(got):lower():find(base, 1, true)) and true or false, got
    end
    -- a text that took its face draws its words again in it
    local function Reword(fs)
        local ok, words = pcall(fs.GetText, fs)
        if ok and type(words) == "string" and words ~= "" then
            pcall(fs.SetText, fs, "")
            pcall(fs.SetText, fs, words)
        end
    end
    -- a fallen-back text still wears exactly the fallback it was given
    local function Seen(fs)
        local ok, file, size = pcall(fs.GetFont, fs)
        if not ok then return nil, nil end
        return type(file) == "string" and ((file:match("([^\\/]+)$") or file):lower()) or nil, tonumber(size)
    end
    Same = function(fs, p)
        local file, size = Seen(fs)
        if p[4] == nil and p[5] == nil then return true end
        return file == p[4] and (size == nil or p[5] == nil or math.abs(size - p[5]) < 0.01)
    end
    local function Fallback(fs, f, kind, size, flags)
        pcall(fs.SetFont, fs, f.fallback, size, flags)
        local file, got = Seen(fs)
        pending[fs] = { kind, size, flags, file, got }
    end
    -- Every waiting text (of `kind`, or all) asks for its face again.
    -- Returns how many took it.
    local function Flush(kind, why)
        local list = {}
        for fs, p in pairs(pending) do
            if not kind or p[1] == kind then list[#list + 1] = fs end
        end
        local byKind, n = {}, 0
        for _, fs in ipairs(list) do
            local p = pending[fs]
            local f = p and (UI.BOOK_THEME.fonts[p[1]] or UI.BOOK_THEME.fonts.body)
            -- (a text given another font by hand since it fell back keeps
            -- that font: it leaves the list untouched)
            if f and not Same(fs, p) then
                pending[fs] = nil
                f = nil
            end
            if f and Apply(fs, f, p[2], p[3]) then
                pending[fs] = nil
                loaded[p[1]] = true
                Reword(fs)
                byKind[p[1]] = (byKind[p[1]] or 0) + 1
                n = n + 1
            end
        end
        for k, c in pairs(byKind) do
            local line = c .. " texts set again after " .. tostring(k) .. " loaded"
            if ns.Debug then ns.Debug("ui", "book font: " .. line .. (why and (" (" .. why .. ")") or "")) end
            if ns.SelfCheckSeen then ns.SelfCheckSeen("book font", line) end
            -- (also one line of its own: the "book font" list keeps 12)
            setAgain[k] = (setAgain[k] or 0) + c
            local parts = {}
            for kk, cc in pairs(setAgain) do parts[#parts + 1] = kk .. " " .. cc end
            table.sort(parts)
            if ns.SelfCheckNote then ns.SelfCheckNote("book font set again", table.concat(parts, ", ")) end
            if ns.Notify then ns.Notify("fontLoaded", k) end
        end
        if n > 0 and ns.SelfCheckNote and UI.bookFontJudged then
            local left = 0
            for _ in pairs(pending) do left = left + 1 end
            ns.SelfCheckNote("book font left", left .. " texts still on the game font")
        end
        return n
    end
    UI.BookFontFlush = Flush
    -- (1.4.0) true while this text waits for its book face (it wears the
    -- game's font meanwhile and asks again by itself)
    function UI.BookFontIsPending(fs)
        return fs ~= nil and pending[fs] ~= nil
    end
    function UI.BookFontPendingCount(kind)
        local n = 0
        for _, p in pairs(pending) do if not kind or p[1] == kind then n = n + 1 end end
        return n
    end
    -- (1.4 Round A) after the world is in, the waiting texts are tried by
    -- themselves at +0.5, +2, +5, +10 and +20 seconds (no wait for a lucky
    -- call); what is still waiting after the last try is said once
    UI.BOOK_FONT_TRIES = { 0.5, 2, 5, 10, 20 }
    -- what is still on the game font, said once (the note keeps the true number)
    function UI.BookFontSay()
        local left = UI.BookFontPendingCount()
        local line = left .. " texts still on the game font"
        if ns.SelfCheckNote then ns.SelfCheckNote("book font left", line) end
        if left > 0 then
            if ns.Debug then ns.Debug("ui", "book font: " .. line) end
            if ns.SelfCheckSeen then ns.SelfCheckSeen("book font", line) end
            if UI.Loud then UI.Loud("book font", line) end
            -- who is stuck: the parent's name of up to 5 of them
            if ns.Debug then
                local names, n = {}, 0
                for fs in pairs(pending) do
                    n = n + 1
                    if n > 5 then break end
                    local par = fs.GetParent and fs:GetParent()
                    names[#names + 1] = tostring(par and par.GetName and par:GetName() or par and par.rpcName or "unnamed")
                end
                ns.Debug("ui", "book font stuck on: " .. table.concat(names, ", "))
            end
        end
    end
    local function Tries()
        local prev = 0
        if UI.frame and UI.frame.HookScript and not UI.frame.rpcHooked then
            UI.frame.rpcHooked = true
            UI.frame:HookScript("OnShow", function(self)
                self.rpcOpenedOnce = true
                if UI.bookFontWaitingWindow then UI.bookFontWaitingWindow() end
            end)
        end
        local function Step(i)
            if not next(pending) then return end
            Flush(nil, "try " .. i)
            local nextAt = UI.BOOK_FONT_TRIES[i + 1]
            if nextAt and C_Timer and C_Timer.After then
                C_Timer.After(nextAt - UI.BOOK_FONT_TRIES[i], function() Step(i + 1) end)
            elseif not nextAt then
                UI.bookFontJudged = true
                -- the window never opened yet: its texts take their face at
                -- the first opening, so the verdict waits for that
                local w = UI.frame
                if w and not w.rpcOpenedOnce and not (w.IsShown and w:IsShown()) then
                    UI.bookFontWaitingWindow = function()
                        UI.bookFontWaitingWindow = nil
                        Flush(nil, "window opened")
                        if C_Timer and C_Timer.After then C_Timer.After(3, function() Flush(nil, "window opened +3 s"); UI.BookFontSay() end)
                        else UI.BookFontSay() end
                    end
                    if ns.SelfCheckNote then ns.SelfCheckNote("book font left", "waiting for the window's first opening") end
                else
                    UI.BookFontSay()
                end
            end
        end
        if C_Timer and C_Timer.After then C_Timer.After(UI.BOOK_FONT_TRIES[1] - prev, function() Step(1) end) end
    end
    UI.BookFontTries = Tries
    ns.On("PLAYER_ENTERING_WORLD", function()
        local first = not worldIn
        worldIn = true
        if first then Tries() end
    end)
    function UI.BookFont(fs, kind, size, flags)
        if not (fs and fs.SetFont) then return end
        local f = UI.BOOK_THEME.fonts[kind] or UI.BOOK_THEME.fonts.body
        flags = flags or ""
        local took, got = Apply(fs, f, size, flags)
        if took then
            pending[fs] = nil
            if refused[kind] and not loaded[kind] and ns.Debug then
                ns.Debug("ui", "book font " .. tostring(kind) .. " loaded after all")
            end
            if not loaded[kind] and ns.SelfCheckSeen then ns.SelfCheckSeen("book font", tostring(kind) .. " loaded") end
            local first = not loaded[kind]
            loaded[kind] = true
            -- the first success of a face sets every text still waiting on it
            if first and next(pending) then Flush(kind, "first success") end
            return
        end
        if not worldIn then
            Fallback(fs, f, kind, size, flags)
            return
        end
        if not refused[kind] and ns.Debug then
            ns.Debug("ui", "book font " .. tostring(kind) .. " did not load yet (" .. tostring(got) .. "): the game font for now")
            if ns.SelfCheckSeen then ns.SelfCheckSeen("book font", tostring(kind) .. " refused at first") end
        end
        refused[kind] = true
        Fallback(fs, f, kind, size, flags)
    end
    -- (1.4 Round A) THE ONE WAY A TEXT IS BORN in the 1.4 window: a font
    -- string with no game font object behind it (other addons replace
    -- those), then the book's face. Dev/check_fonts.py keeps it so.
    function UI.BookText(parent, layer, kind, size, flags)
        local fs = parent:CreateFontString(nil, layer or "OVERLAY")
        UI.BookFont(fs, kind or "body", size or 13, flags)
        return fs
    end
    function UI.BookFontRefused(kind) return (refused[kind] and not loaded[kind]) and true or false end
end

-- =========================================================
-- 0.8.1 part 3: a painted icon as a button (the theme's `icons`), with a
-- soft glow on hover, a press of one pixel and its tooltip
-- (b.tipTitle, b.tipText). b:SetIcon(name) changes its picture.
-- (UI_Book.lua's top bar and the study's pages, UI_Room.lua)
-- =========================================================
function UI.BookIconButton(parent, icon, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.art = b:CreateTexture(nil, "ARTWORK")
    b.art:SetAllPoints(b)
    b.glow = b:CreateTexture(nil, "OVERLAY")
    b.glow:SetAllPoints(b)
    if b.glow.SetBlendMode then b.glow:SetBlendMode("ADD") end
    b.glow:SetAlpha(0)
    function b:SetIcon(name)
        local file = UI.BookArt(UI.BOOK_THEME.icons[name] or name)
        self.art:SetTexture(file)
        self.glow:SetTexture(file)
    end
    b:SetIcon(icon)
    local function Rest(self)
        self.art:ClearAllPoints()
        self.art:SetAllPoints(self)
        self.art:SetVertexColor(1, 1, 1)
    end
    b:SetScript("OnEnter", function(self)
        if self:IsEnabled() == false then return end
        self.glow:SetAlpha(0.35)
        if self.tipTitle then UI.Tooltip(self, self.tipTitle, self.tipText) end
    end)
    b:SetScript("OnLeave", function(self)
        self.glow:SetAlpha(0)
        Rest(self)
        UI.HideTooltip()
    end)
    b:SetScript("OnMouseDown", function(self)
        if self:IsEnabled() == false then return end
        self.art:ClearAllPoints()
        self.art:SetPoint("TOPLEFT", 1, -1)
        self.art:SetPoint("BOTTOMRIGHT", 1, -1)
        self.art:SetVertexColor(0.82, 0.82, 0.82)
    end)
    b:SetScript("OnMouseUp", Rest)
    b:HookScript("OnDisable", function(self) self.art:SetAlpha(0.4) self.glow:SetAlpha(0) end)
    b:HookScript("OnEnable", function(self) self.art:SetAlpha(1) end)
    return b
end

-- 0.8.3: the one close of every window, box and popup: the Journal's round
-- brass x (it was a small brass plate with an x on most of them)
UI.CLOSE_SIZE = 28
function UI.CloseButton(parent, size)
    local b = UI.BookIconButton(parent, "close", size or UI.CLOSE_SIZE)
    b.tipTitle = b.tipTitle or "|cffffd100Close|r"
    return b
end
