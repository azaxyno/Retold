-- The painted art of the 1.4 window (UI overhaul, package 0): the study room, the
-- window's chrome and the away close-up. Three spaces of the art registry (ns.Art,
-- UI_ArtRegistry.lua), each with its own folder under Media\:
--   study -> Media\StudyV2\   (the room, the skies, the oak desk and its stations)
--   ui    -> Media\UI\        (the six painted top tabs, the wax seal, the open book; the book button
--                                is the Retold logo since fix round 1, no painting)
--   away  -> Media\AwayV2\    (reading by the fire, close up)
--
-- SPACE_ART below is the ONE place where these files' pixel sizes and window rects
-- are written (the author's list: Retold-1.4/ui-overhaul-package0/ASSET_MANIFEST_1.4_UI.txt).
-- A rect is x, y, width, height as shares of the window (0 to 1, from the top left; the
-- window is always 1.6 wide to 1 high); nil where the game places the piece itself.
--
-- A key is pending until it is named in SPACES_SHIPPED. ns.Art.Place hands out a shipped
-- file; a pending key draws a labelled placeholder box in a test build and nothing in a
-- release (the caller hides the piece). The release zip cannot be built while one key is
-- pending: Dev/check_public.py reads the two tables of this file.
local ADDON, ns = ...
local A = ns.Art
if not A then return end

local ROOT = "Interface\\AddOns\\Retold\\Media\\"
local FOLDERS = { study = "StudyV2", ui = "UI", away = "AwayV2" }
A.SPACE_FOLDERS = FOLDERS

-- { space, key, pixel width, pixel height, rect x, y, w, h }
-- (keep one row per line in this shape: Dev/check_public.py reads it)
local SPACE_ART = {
    -- A. the study room (all three the same drawing, relit)
    { "study", "room-day", 1920, 1200, 0, 0, 1, 1 },
    { "study", "room-dusk", 1920, 1200, 0, 0, 1, 1 },
    { "study", "room-night", 1920, 1200, 0, 0, 1, 1 },
    -- the nine window skies, painted larger than the glass and drifted by the game
    { "study", "sky-clear-day", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    { "study", "sky-clear-dusk", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    { "study", "sky-clear-night", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    { "study", "sky-rain-day", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    { "study", "sky-rain-dusk", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    { "study", "sky-rain-night", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    { "study", "sky-snow-day", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    { "study", "sky-snow-dusk", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    { "study", "sky-snow-night", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    -- frost in the glass's corners, over the falling snow, shown only in snow (Pass 1b)
    { "study", "window-frost", 512, 512, 0.4245, 0.1533, 0.150, 0.240 },
    -- the hearth's lights (Pass 1d): four flame cells of 64x128 in a row and one soft
    -- round glow, both painted on black and drawn as light (ADD); the study places them
    -- on the flame marks (FLAMES below), so no rect
    { "study", "candle-flame", 256, 128 },
    { "study", "glow-amber", 128, 128 },
    -- the banner on the chimney breast (Pass 1d): one of three, chosen by
    -- ST.TapestryKey() (UI_StudyHearth.lua), all at the same rect, its own soft shadow
    -- painted in
    { "study", "tapestry-alliance", 276, 372, 0.1357, 0.0180, 0.0958, 0.2067 },
    { "study", "tapestry-horde", 276, 372, 0.1357, 0.0180, 0.0958, 0.2067 },
    { "study", "tapestry-neutral", 276, 372, 0.1357, 0.0180, 0.0958, 0.2067 },
    -- B. the oak desk and its stations (the stand, its cover and the NEW ribbon measured
    -- on the painted room, 19 Dec: they start below the bookcase's lowest row; the stand
    -- keeps its 2:3 shape with its foot off the bottom edge, and the ribbon lies across
    -- the top edge of the cover on the stand; 19 Dec rulings: no stand back, the tome
    -- lies on the desk with the brass lip at its foot, and the folio keeps bare oak
    -- between its right edge and the painted candlestick)
    { "study", "desk-oak-day", 1920, 600, 0, 0.500, 1, 0.500 },
    { "study", "desk-oak-dusk", 1920, 600, 0, 0.500, 1, 0.500 },
    { "study", "desk-oak-night", 1920, 600, 0, 0.500, 1, 0.500 },
    -- (Pass 1e: grown 3.4 percent into free desk wood, its 2:1 shape and its foot kept,
    -- 0.02 of bare oak still before the painted candle)
    { "study", "desk-folio", 1024, 512, 0.014, 0.555, 0.491, 0.403 },
    { "study", "desk-stand-lip", 512, 768, 0.562, 0.485, 0.206, 0.495 },
    { "study", "desk-blank-tome", 384, 512, 0.585, 0.518, 0.161, 0.342 },
    -- (Build 3b: the painted NEW TALE corner wrap, 256 x 256, laid by the stand
    -- on the cover's top right corner: 0.40 of its width, 0.03 of it past)
    { "study", "desk-ribbon-new", 256, 256, 0.686, 0.510, 0.064, 0.103 },
    -- (the letters' measured place: the three desk-letters rows below; the old
    -- register book's row and file left in Build 6B, nothing read them)
    { "study", "desk-letters-1", 512, 384, 0.810, 0.540, 0.170, 0.204 },
    { "study", "desk-letters-2", 512, 384, 0.810, 0.540, 0.170, 0.204 },
    { "study", "desk-letters-3", 512, 384, 0.810, 0.540, 0.170, 0.204 },
    { "study", "desk-quill-idle", 256, 384, 0.810, 0.755, 0.0917, 0.220 },
    { "study", "desk-quill-rec", 256, 384, 0.810, 0.755, 0.0917, 0.220 },
    { "study", "plate-brass", 256, 96 },
    -- C. the window's chrome
    -- the six painted top tabs (Pass 1b, the author's own painting of 19 Dec; they
    -- replaced the six side-rail tabs): drawn in three pieces, end caps 51 px, the
    -- middle stretched (UI_BookmarkRail.lua)
    { "ui", "tab-red", 256, 96 },
    { "ui", "tab-rust", 256, 96 },
    { "ui", "tab-green", 256, 96 },
    { "ui", "tab-blue", 256, 96 },
    { "ui", "tab-tan", 256, 96 },
    { "ui", "tab-brown", 256, 96 },
    { "ui", "wax-blank", 128, 128 },
    { "ui", "book-spread", 2048, 1280, 0, 0, 1, 1 },
    -- (Build 2b) the desk journal's rounded slip (a 9-slice) and its quiet-page flourish,
    -- drawn in code by Dev/art/make_recall_kinds.py
    { "ui", "folio-slip", 32, 32 },
    { "ui", "folio-flourish", 128, 16 },
    -- D. reading by the fire, close up. The room behind is the live Study itself
    -- (UI_AwayRoom.lua), so the view holds only two paintings. The open book is a
    -- small button on the bottom row (the fireside portrait, 20 Dec): 4 to 1 as
    -- painted (0.150 x 0.060 of the stage), 0.02 left of the envelope and centred
    -- on its height; it must look right alone (the envelope shows only while
    -- letters wait). The links stand left of it (UI.AWAY_THEME.links.right).
    { "away", "away-open-book", 1024, 256, 0.715, 0.872, 0.150, 0.060 },
    { "away", "away-envelope", 256, 256, 0.885, 0.830, 0.090, 0.144 },
}

-- The shipped files of these spaces: "space.key" = true. The art drop (wave 5) adds a
-- line here as each file lands in its folder, and nothing else.
local SPACES_SHIPPED = {
    ["study.room-day"] = true,
    ["study.room-dusk"] = true,
    ["study.room-night"] = true,
    ["study.sky-clear-day"] = true,
    ["study.sky-clear-dusk"] = true,
    ["study.sky-clear-night"] = true,
    ["study.sky-rain-day"] = true,
    ["study.sky-rain-dusk"] = true,
    ["study.sky-rain-night"] = true,
    ["study.sky-snow-day"] = true,
    ["study.sky-snow-dusk"] = true,
    ["study.sky-snow-night"] = true,
    ["study.desk-oak-day"] = true,
    ["study.desk-oak-dusk"] = true,
    ["study.desk-oak-night"] = true,
    ["study.desk-folio"] = true,
    ["study.desk-stand-lip"] = true,
    ["study.desk-blank-tome"] = true,
    ["study.desk-ribbon-new"] = true,
    ["study.desk-quill-idle"] = true,
    ["study.plate-brass"] = true,
    ["ui.tab-red"] = true,
    ["ui.tab-rust"] = true,
    ["ui.tab-green"] = true,
    ["ui.tab-blue"] = true,
    ["ui.tab-tan"] = true,
    ["ui.tab-brown"] = true,
    ["study.window-frost"] = true,
    ["study.candle-flame"] = true,
    ["study.glow-amber"] = true,
    ["study.tapestry-alliance"] = true,
    ["study.tapestry-horde"] = true,
    ["study.tapestry-neutral"] = true,
    ["ui.wax-blank"] = true,
    ["ui.book-spread"] = true,
    ["ui.folio-slip"] = true,
    ["ui.folio-flourish"] = true,
    ["study.desk-letters-3"] = true,
    ["study.desk-letters-2"] = true,
    ["study.desk-letters-1"] = true,
    ["study.desk-quill-rec"] = true,
    ["away.away-open-book"] = true,
    ["away.away-envelope"] = true,
}

-- ---- the painted room's own places (measured on room-day.png, 19 Dec) ----
-- Not files: where things stand in the painting, as shares of the room (x, y, w, h
-- from the top left). Dusk and night are the same drawing, so these hold for all three.
-- The ONE place they are written: the room's pages read them through A.RoomSpot,
-- A.SpineRect and A.TrophyRect.
local ROOM_SPOTS = {
    { "window-glass", 0.433, 0.162, 0.133, 0.223 },     -- clear glass (the sky shows through)
    { "fireplace", 0.048, 0.100, 0.270, 0.435 },        -- with its mantel
    { "mantel-trophies", 0.060, 0.150, 0.210, 0.080 },  -- five helms, ending left of the candle
    { "firebox", 0.135, 0.330, 0.108, 0.160 },          -- the opening the fire burns in
    { "bookcase", 0.668, 0.083, 0.294, 0.452 },         -- outside edge
    { "shelf-a", 0.702, 0.138, 0.238, 0.088 },          -- the spine rows, top to bottom
    { "shelf-b", 0.702, 0.262, 0.238, 0.088 },
    { "shelf-c", 0.702, 0.380, 0.238, 0.088 },
    { "rug", 0.060, 0.585, 0.435, 0.235 },              -- all below the desk line
    -- the painted desk's own brass candlestick, between the folio and the stand: nothing
    -- is placed over this strip (its flame stands on ROOM_MARKS.deskWick)
    { "desk-candle", 0.525, 0.545, 0.037, 0.125 },
}
-- lines and points of the room (shares of its height or width)
local ROOM_MARKS = {
    wallFloor = 0.465,      -- where the wall meets the floor
    deskLine = 0.520,       -- the desk's top edge (unchanged)
    mantelTop = 0.230,      -- the mantel board's top
    fireX = 0.188,          -- the fire's centre ...
    fireFloor = 0.485,      -- ... and the line it stands on
    deskWick = { 0.541, 0.548 },    -- the desk candlestick's wick (painted on the desk)
}
-- The light rule (19 Dec ruling) for whatever stands a flame on these marks: at dusk
-- and night the fire and the desk candle are always lit; by day the fire burns low and
-- the desk candle is unlit.
-- The flames of the room (Pass 1d, measured on room-dusk.png, 19 Dec): each mark is the
-- flame's FOOT (the top of the wick), x of the width and y of the height, and the
-- flame's size (1 = the cell of FLAME_LOOP.height). The ONE list of flame places: the
-- hearth (UI_StudyHearth.lua) and the room proof read it.
local FLAMES = {
    { "candle 1", 0.0799, 0.1775, 1 },     -- mantel, tall, far left
    { "candle 2", 0.0956, 0.2017, 1 },     -- mantel, short, in front
    { "candle 3", 0.1109, 0.1800, 1 },     -- mantel, tall, behind
    { "candle 4", 0.1255, 0.2058, 1 },     -- mantel, short, right
    { "lantern", 0.2927, 0.2058, 0.8 },    -- inside the lantern's glass
    { "sconce", 0.6349, 0.1850, 1 },       -- the iron wall sconce
}
-- The flames' painted loop (candle-flame.png): four cells of 64x128 played 1, 2, 3, 4 and
-- round, fading from cell to cell; the foot at `wick` of the cell from its top, on its
-- centre line. height: a cell as a share of the room's height (its width is half that).
-- pace: each flame's own speed, slowest and fastest times fps. scale and alpha: the
-- breathing pulse (smallest and largest) and its period in seconds (shortest, longest).
-- halo: glow-amber's size as a share of the room's height, centred `lift` of the cell's
-- height above the foot.
A.FLAME_LOOP = {
    key = "candle-flame", size = { 256, 128 }, cell = { 64, 128 }, cols = 4, count = 4, fps = 7,
    wick = 104 / 128, height = 0.040, pace = { 0.85, 1.15 },
    scale = { 0.94, 1.06, 2.2, 3.4 }, alpha = { 0.85, 1.0, 1.6, 2.8 },
    halo = 0.092, lift = 0.4,
}
A.FLAMES = FLAMES

-- The desk journal's two pages (Pass 1e), shares of the desk-folio painting
-- (1024 x 512), measured on its paper: the left leaf's paper runs about x 48
-- to 498, the right's 524 to 975, both y 18 to 494; these keep clear of the
-- fold's shadow (from x 490 to 534) and of the page edges. The ONE place the
-- journal's page boxes are written (UI_StudyFolio.lua reads them).
A.FOLIO_PAGES = {
    left = { 56 / 1024, 26 / 512, 430 / 1024, 458 / 512 },
    right = { 538 / 1024, 26 / 512, 430 / 1024, 458 / 512 },
}

A.ROOM_LIGHTS = {
    day = { fire = "low", deskCandle = false },
    dusk = { fire = "lit", deskCandle = true },
    night = { fire = "lit", deskCandle = true },
}
local SHELF_ROWS = { "shelf-a", "shelf-b", "shelf-c" }
local SPINES_PER_ROW = 12
local TROPHIES = 5
local SPOT = {}
for _, r in ipairs(ROOM_SPOTS) do SPOT[r[1]] = { r[2], r[3], r[4], r[5] } end
A.ROOM_MARKS, A.SHELF_ROWS, A.SPINES_PER_ROW, A.TROPHIES = ROOM_MARKS, SHELF_ROWS, SPINES_PER_ROW, TROPHIES
A.ROOM_SPOT_ORDER = {}
for _, r in ipairs(ROOM_SPOTS) do A.ROOM_SPOT_ORDER[#A.ROOM_SPOT_ORDER + 1] = r[1] end

-- A place of the room: { x, y, w, h } (a copy) or nil
function A.RoomSpot(name)
    local r = SPOT[name]
    return r and { r[1], r[2], r[3], r[4] } or nil
end

-- Spine i (1 to 12, left to right) of shelf row 1 to 3 (top to bottom): each spine
-- the same width and the row's full height, standing on its shelf
function A.SpineRect(row, i)
    local r = SPOT[SHELF_ROWS[tonumber(row) or 0] or ""]
    i = tonumber(i)
    if not (r and i and i >= 1 and i <= SPINES_PER_ROW) then return nil end
    local w = r[3] / SPINES_PER_ROW
    return { r[1] + (i - 1) * w, r[2], w, r[4] }
end

-- Trophy i (1 to 5) of the mantel strip, left to right
function A.TrophyRect(i)
    local r = SPOT["mantel-trophies"]
    i = tonumber(i)
    if not (r and i and i >= 1 and i <= TROPHIES) then return nil end
    local w = r[3] / TROPHIES
    return { r[1] + (i - 1) * w, r[2], w, r[4] }
end

-- "space.key" -> { space, key, w, h, rect }
local INFO, ORDER = {}, {}
for _, r in ipairs(SPACE_ART) do
    local id = r[1] .. "." .. r[2]
    INFO[id] = { space = r[1], key = r[2], w = r[3], h = r[4], rect = r[5] and { r[5], r[6], r[7], r[8] } or nil }
    ORDER[#ORDER + 1] = id
end
A.spaceShipped = SPACES_SHIPPED
A.SPACE_ORDER = ORDER

-- What is known of a key: { space, key, w, h, rect } or nil
function A.SpaceInfo(space, key)
    return INFO[tostring(space) .. "." .. tostring(key)]
end

-- The file of a key (whether shipped or not): Media\<folder>\<key>.png
function A.SpaceFile(space, key)
    local folder = FOLDERS[space]
    if not folder or type(key) ~= "string" then return nil end
    return ROOT .. folder .. "\\" .. key .. ".png"
end

-- The path of a shipped key of a space, or nil (pending or unknown)
function A.SpacePath(space, key)
    local id = tostring(space) .. "." .. tostring(key)
    if INFO[id] and SPACES_SHIPPED[id] then return A.SpaceFile(space, key) end
    return nil
end

-- The pending keys of the three spaces ("space.key", in list order)
function A.SpacesPending()
    local out = {}
    for _, id in ipairs(ORDER) do
        if not SPACES_SHIPPED[id] then out[#out + 1] = id end
    end
    return out
end

-- shipped, total of the three spaces
function A.SpacesCount()
    local s = 0
    for _, id in ipairs(ORDER) do if SPACES_SHIPPED[id] then s = s + 1 end end
    return s, #ORDER
end

-- ---- the placeholder (test builds only) ----
-- A flat dark box with a thin warm outline and the words "space.key WxH" in the
-- game's own type, laid over the texture's place. Made once per texture.
local function Placeholder(tex, id, info)
    local ph = tex.rtPlaceholder
    if not ph then
        local parent = tex.GetParent and tex:GetParent()
        if not (parent and CreateFrame) then return nil end
        local ok, f = pcall(CreateFrame, "Frame", nil, parent)
        if not ok or not f then return nil end
        f:SetAllPoints(tex)
        pcall(f.SetFrameLevel, f, (parent.GetFrameLevel and parent:GetFrameLevel() or 0) + 1)
        local box = f:CreateTexture(nil, "BACKGROUND")
        box:SetAllPoints(f)
        box:SetColorTexture(0.16, 0.12, 0.09, 0.72)
        local lines = {}
        for i = 1, 4 do
            local t = f:CreateTexture(nil, "BORDER")
            t:SetColorTexture(0.82, 0.66, 0.38, 0.9)
            lines[i] = t
        end
        lines[1]:SetPoint("TOPLEFT") lines[1]:SetPoint("TOPRIGHT") lines[1]:SetHeight(1)
        lines[2]:SetPoint("BOTTOMLEFT") lines[2]:SetPoint("BOTTOMRIGHT") lines[2]:SetHeight(1)
        lines[3]:SetPoint("TOPLEFT") lines[3]:SetPoint("BOTTOMLEFT") lines[3]:SetWidth(1)
        lines[4]:SetPoint("TOPRIGHT") lines[4]:SetPoint("BOTTOMRIGHT") lines[4]:SetWidth(1)
        local fs = ns.UI.BookText(f, "OVERLAY", "body", 12)
        fs:SetPoint("CENTER")
        fs:SetTextColor(0.95, 0.88, 0.7)
        f.label = fs
        ph = f
        tex.rtPlaceholder = f
    end
    ph.label:SetText(string.format("%s %dx%d", id, info.w or 0, info.h or 0))
    ph:Show()
    return ph
end
A.PlaceholderOf = function(tex) return tex and tex.rtPlaceholder end

local told = {}
-- Puts a painting of a space on a texture. Returns path, "art" for a shipped file;
-- nil, "placeholder" when pending in a test build (the box is drawn over the place);
-- nil, "pending" in a release (the texture is hidden; the caller hides the piece);
-- nil, "unknown" for a key that is not in the list. Never throws.
function A.Place(tex, space, key)
    if not (tex and tex.SetTexture) then return nil, "unknown" end
    local id = tostring(space) .. "." .. tostring(key)
    local info = INFO[id]
    if not info then
        if ns.Debug and not told[id] then told[id] = true ns.Debug("info", "asset unknown: " .. id) end
        return nil, "unknown"
    end
    local path = A.SpacePath(space, key)
    if path then
        if tex.rtPlaceholder then tex.rtPlaceholder:Hide() end
        A.SetTex(tex, path, id)
        if tex.Show then tex:Show() end
        return path, "art"
    end
    if tex.Hide then tex:Hide() end
    if ns.IsTestBuild and ns.IsTestBuild() then
        local ph = Placeholder(tex, id, info)
        if not told[id] then
            told[id] = true
            -- (the seen list keeps 12 names; the count and the debug log keep them all)
            A.placeholdersShown = (A.placeholdersShown or 0) + 1
            if ns.SelfCheckSeen then ns.SelfCheckSeen("asset placeholder", id) end
            if ns.SelfCheckNote then ns.SelfCheckNote("asset placeholders shown", A.placeholdersShown) end
            if ns.Debug then ns.Debug("ui", "asset placeholder: " .. id .. (ph and "" or " (no box: no parent)")) end
        end
        return nil, "placeholder"
    end
    if tex.rtPlaceholder then tex.rtPlaceholder:Hide() end
    return nil, "pending"
end

-- Puts a texture at its key's window rect inside a frame of the window's shape
-- (only for keys that have a rect). Returns true when placed.
function A.PlaceAtRect(tex, frame, space, key)
    local info = A.SpaceInfo(space, key)
    if not (info and info.rect and tex and frame and frame.GetWidth) then return false end
    local W, H = frame:GetWidth() or 0, frame:GetHeight() or 0
    local r = info.rect
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", r[1] * W, -r[2] * H)
    tex:SetSize(r[3] * W, r[4] * H)
    return true
end

-- ---- the tester's proof of the room's places (test builds only) ----
-- room-day.png over the whole window, with every measured place drawn as a thin
-- outline (the nine places, the 36 spines, the 5 trophies, the desk and floor lines,
-- the fire, the six flame feet and the desk wick as small squares), and each rect written to the debug
-- log and the self-check in screen pixels, so one look and one logout show whether
-- spines, trophies and fire land on the paint. Shown again it is put away.
local proof
local OUTLINE = {
    place = { 0.95, 0.80, 0.30, 0.95 }, spine = { 0.40, 0.85, 1.00, 0.85 },
    trophy = { 1.00, 0.45, 0.35, 0.95 }, line = { 0.30, 1.00, 0.45, 0.90 }, point = { 1.00, 1.00, 1.00, 1.00 },
}
local function Outline(f, color)
    local box = {}
    for i = 1, 4 do
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(color[1], color[2], color[3], color[4])
        box[i] = t
    end
    return box
end
local function SetBox(box, f, r, W, H)
    local x, y, w, h = r[1] * W, r[2] * H, math.max(1, r[3] * W), math.max(1, r[4] * H)
    local t, b, l, rr = box[1], box[2], box[3], box[4]
    t:ClearAllPoints() t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y) t:SetSize(w, 1)
    b:ClearAllPoints() b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(y + h) + 1) b:SetSize(w, 1)
    l:ClearAllPoints() l:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y) l:SetSize(1, h)
    rr:ClearAllPoints() rr:SetPoint("TOPLEFT", f, "TOPLEFT", x + w - 1, -y) rr:SetSize(1, h)
end

-- every rect the proof draws: { label, kind, rect }
function A.RoomProofRects()
    local out = {}
    for _, name in ipairs(A.ROOM_SPOT_ORDER) do out[#out + 1] = { name, "place", A.RoomSpot(name) } end
    for row = 1, #SHELF_ROWS do
        for i = 1, SPINES_PER_ROW do out[#out + 1] = { string.format("spine %s%d", ("ABC"):sub(row, row), i), "spine", A.SpineRect(row, i) } end
    end
    for i = 1, TROPHIES do out[#out + 1] = { "trophy " .. i, "trophy", A.TrophyRect(i) } end
    out[#out + 1] = { "desk line", "line", { 0, ROOM_MARKS.deskLine, 1, 0.001 } }
    out[#out + 1] = { "wall meets floor", "line", { 0, ROOM_MARKS.wallFloor, 1, 0.001 } }
    out[#out + 1] = { "mantel top", "line", { 0.048, ROOM_MARKS.mantelTop, 0.270, 0.001 } }
    out[#out + 1] = { "fire", "point", { ROOM_MARKS.fireX - 0.004, ROOM_MARKS.fireFloor - 0.006, 0.008, 0.006 } }
    for _, fl in ipairs(FLAMES) do
        out[#out + 1] = { fl[1] .. " foot", "point", { fl[2] - 0.002, fl[3] - 0.0032, 0.004, 0.0064 } }
    end
    out[#out + 1] = { "desk wick", "point", { ROOM_MARKS.deskWick[1] - 0.003, ROOM_MARKS.deskWick[2] - 0.003, 0.006, 0.006 } }
    return out
end

local function LayoutProof(why)
    local f = proof
    if not (f and f:IsShown()) then return end
    local W, H = f:GetWidth() or 0, f:GetHeight() or 0
    local es, left, top = 1, 0, 0
    pcall(function() es = tonumber(f:GetEffectiveScale()) or 1 left = tonumber(f:GetLeft()) or 0 top = tonumber(f:GetTop()) or 0 end)
    local parts = {}
    for i, it in ipairs(f.rects) do
        SetBox(f.boxes[i], f, it[3], W, H)
        local r = it[3]
        local px = string.format("%s %d,%d %dx%d", it[1], math.floor((left + r[1] * W) * es + 0.5), math.floor((top - r[2] * H) * es + 0.5),
            math.floor(r[3] * W * es + 0.5), math.floor(r[4] * H * es + 0.5))
        parts[#parts + 1] = px
        if ns.Debug then ns.Debug("ui", "room spot " .. px) end
    end
    local line = string.format("%s: room %dx%d px, art %s; %s", tostring(why), math.floor(W * es + 0.5), math.floor(H * es + 0.5),
        tostring(f.artLevel), table.concat(parts, "; "))
    A.roomProofLine = line
    if ns.SelfCheckNote then ns.SelfCheckNote("room spots", line) end
end
A.LayoutRoomProof = LayoutProof

-- Shows the proof over the given frame (the window), or puts it away when it shows.
-- Returns true when shown. Test builds only.
function A.ToggleRoomProof(parent)
    if not (ns.IsTestBuild and ns.IsTestBuild()) then return false end
    if proof and proof:IsShown() then proof:Hide() return false end
    parent = parent or (ns.UI and ns.UI.frame)
    if not (parent and CreateFrame) then return false end
    if not proof then
        local ok, f = pcall(CreateFrame, "Frame", nil, parent)
        if not ok or not f then return false end
        f:SetAllPoints(parent)
        pcall(f.SetFrameLevel, f, (parent.GetFrameLevel and parent:GetFrameLevel() or 0) + 200)
        if f.EnableMouse then f:EnableMouse(false) end
        f.room = f:CreateTexture(nil, "BACKGROUND")
        f.room:SetAllPoints(f)
        f.rects, f.boxes = A.RoomProofRects(), {}
        for i, it in ipairs(f.rects) do f.boxes[i] = Outline(f, OUTLINE[it[2]] or OUTLINE.place) end
        f:SetScript("OnSizeChanged", function() LayoutProof("resize") end)
        if ns.WatchFrame then ns.WatchFrame(f, "room proof") end
        proof = f
    end
    local _, level = A.Place(proof.room, "study", "room-day")
    proof.artLevel = level
    proof:Show()
    LayoutProof("open")
    return true
end
function A.RoomProofShown() return proof ~= nil and proof:IsShown() end

if ns.Debug then
    local s, t = A.SpacesCount()
    -- (fix round 1: the line names what is still pending, so a read of the log
    -- can tell which painting it is)
    local pend = A.SpacesPending()
    local line = string.format("%d of %d window paintings shipped; pending: %s", s, t, #pend > 0 and table.concat(pend, ", ") or "none")
    A.spacesLine = line
    ns.Debug("info", "art registry: " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("art paintings", line) end
end
