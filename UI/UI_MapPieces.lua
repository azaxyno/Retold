local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The way map's chess pieces (0.8.2). Every mark is an ink-drawn bone
-- chess piece standing on the way (the pieces sheet of the map kit).
-- 1.0: the Alliance has its own set (a stone keep, a gryphon knight, a
-- dwarf by the fire ...); the pieces that show no race (the boss, the
-- chest, back on their feet, joins, leaves) are shared. Both have the party pawn: one
-- pawn with the faction's emblem and a scarf that sways, on a round base
-- with one small stone per member in their class colour, standing where
-- the quill is.
--
-- Mp.PieceOf(m)   the piece tile of a mark (nil: the older mark)
-- Mp.ShowParty()  the party pawn at the quill (or hidden)
-- Mp.Crowd()      pieces that stand on each other are grouped: the
--                 newest stands with a small "+N", its tooltip says how
--                 many more; the boss the story is at stands taller
-- Mp.BookView()   the small map beside the book: only the road walked,
--                 the party and the chapter's boss (Mp.chapterBoss)
-- =========================================================
local Mp = UI.wayMap or {}
UI.wayMap = Mp

local W = ns.way
local floor, min, max = math.floor, math.min, math.max

-- sizes at full scale (the small map scales them with Mp.pinScale)
-- (1.0, mockup 8: about 70% of their 0.8.3 size, so they stand clear of
-- each other and of the drawing)
Mp.PIECE = { mark = 21, place = 24, boss = 30, party = 34 }
Mp.PARTY_FPS = 6        -- frames a second of the scarf
Mp.MAX_STONES = 10      -- stones on the party's base, at most
-- (1.0, the author: "so many pawns": pieces this close share one spot with a
-- "+N", so a busy corner shows one piece, its tooltip naming the rest)
Mp.CROWD_CELL = 34      -- px: pieces closer than this share a spot
Mp.BOSS_NOW = 1.25      -- the boss the story is at, this much taller

-- which piece stands for which mark
Mp.PIECES = {
    death = "h_fall", loot = "chest", left = "left_behind", chat = "h_words", level = "h_level",
    note = "book", highlight = "lantern", quest = "scroll", wipe = "h_wipe", rest = "h_rest",
    bird = "h_flight", stairs = "stair", door = "gate", rez = "h_rez", saved = "h_saved",
}

-- where a piece's foot is on its tile, from the top (the tall pieces
-- reach the tile's bottom; a lying one sits higher)
local FOOT = { boss_down = 0.84, end_box = 0.82, h_fall = 0.86, h_wipe = 0.90, h_leaves = 0.88,
    stair = 0.94, book = 0.95, h_rest = 0.95, base = 0.73, a_fall = 0.80, a_wipe = 0.94 }
function Mp.Rise(name, size)
    return ((FOOT[name] or 0.97) - 0.5) * size
end

-- The player's faction, read once (a guarded call: the game may not
-- answer at once)
function Mp.Faction()
    if Mp.faction then return Mp.faction end
    if not UnitFactionGroup then return nil end
    local ok, f = pcall(UnitFactionGroup, "player")
    f = ok and ns.SafeStr(f) or nil
    if f == "Horde" or f == "Alliance" then Mp.faction = f end
    return Mp.faction
end

-- 1.0: both sides have their pieces (a player whose side the game has
-- not told yet sees the Horde set until it does)
function Mp.UsePieces()
    return true
end

-- The pieces drawn once per side: "h_place" on a Horde map, "a_place"
-- on an Alliance one (the sheet's names, Dev/map/make_map_kit.py)
Mp.SIDED = { h_place = "a_place", h_fall = "a_fall", h_wipe = "a_wipe", h_rest = "a_rest",
    h_flight = "a_flight", h_words = "a_words", h_level = "a_level", h_saved = "a_saved" }
function Mp.SidePiece(name)
    if Mp.Faction() == "Alliance" then return Mp.SIDED[name] or name end
    return name
end

-- (1.0.1, the author 5 Dec: the short tale's map was "gibberish": in its scroll
-- the map is as quiet as beside the book, only the road and the lords)
function Mp.BookView()
    return ((Mp.small and Mp.beside) or Mp.host ~= nil) and true or false
end

function Mp.MoreLine(n)
    return "|cff8f9ba8and " .. n .. (n == 1 and " more mark here" or " more marks here") .. "|r"
end

function Mp.PieceOf(m)
    if not Mp.UsePieces() then return nil end
    if m.kind == "party" then return (m.e and m.e.joined == false) and "h_leaves" or "h_joins" end
    local name = Mp.PIECES[m.kind]
    return name and Mp.SidePiece(name) or nil
end

-- =========================================================
-- The party pawn
-- =========================================================
local party
Mp.HOST_PAWN = 0.65

local function Stone(i)
    local s = party.stones[i]
    if s then return s end
    s = party:CreateTexture(nil, "OVERLAY", nil, 1)
    Mp.Tile(s, "pieces", "stone")
    party.stones[i] = s
    return s
end

local function Sway(self, elapsed)
    self.acc = (self.acc or 0) + elapsed
    if self.acc < 1 / Mp.PARTY_FPS then return end
    self.acc = 0
    self.frame = self.frame % 8 + 1
    Mp.Tile(self.pawn, "party", self.side .. self.frame)
end

local function MakeParty()
    party = CreateFrame("Frame", nil, Mp.pins)
    party:SetFrameLevel((Mp.pins:GetFrameLevel() or 1) + 30)
    party.base = party:CreateTexture(nil, "ARTWORK")
    Mp.Tile(party.base, "pieces", "base")
    party.pawn = party:CreateTexture(nil, "OVERLAY", nil, 2)
    party.stones = {}
    party.frame = 1
    party.side = "horde"
    ns.WatchFrame(party, "map party pawn")
    Mp.partyPawn = party
    return party
end

-- who is with the party at T: the snapshot's names, else the run's roster
local function Members(T)
    local out = {}
    local snap = Mp.snaps and #Mp.snaps > 0 and W.SnapAt(Mp.snaps, T) or nil
    if snap and #snap.members > 0 then
        for _, m in ipairs(snap.members) do out[#out + 1] = m.name end
    else
        for _, p in ipairs(Mp.roster or {}) do out[#out + 1] = ns.StripRealm and ns.StripRealm(p.name) or p.name end
    end
    return out
end

local function Colour(name)
    local p = Mp.Who and Mp.Who(name) or {}
    local hex = ns.CLASS_COLORS[ns.ClassToken(p.classFile) or ns.ClassToken(p.class) or ""]
    if not hex then return 0.85, 0.80, 0.70 end
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- The party pawn where the quill is (hidden when the quill is on
-- another tab or not on the map)
function Mp.ShowParty(T)
    local here = Mp.qx and Mp.tab and Mp.qtab == Mp.tab
    if not here then
        if party then party:Hide() end
        return
    end
    if not party then MakeParty() end
    party.side = Mp.Faction() == "Alliance" and "alliance" or "horde"
    local k = (Mp.pinScale or 1) * Mp.ZoomGrow()
    local size = Mp.PIECE.party * k
    -- (1.0.1, the author 5 Dec: in the short tale's scroll the pawn is smaller and
    -- stands without its round base and stones)
    local bare = Mp.host ~= nil
    if bare then size = size * Mp.HOST_PAWN end
    local s = Mp.unit * Mp.view.z
    local x, y = Mp.qx * Mp.BASE_W * s, Mp.qy * Mp.BASE_H * s
    -- (the party stands a little behind the nib, so the quill stays clear)
    party:SetSize(size * 1.2, size * 1.2)
    party:ClearAllPoints()
    local behind = Mp.BookView() and 0 or size * 0.55
    party:SetPoint("BOTTOM", Mp.pins, "TOPLEFT", x - behind, -(y + size * 0.12))
    party.base:SetSize(size * 1.05, size * 1.05)
    party.base:ClearAllPoints()
    party.base:SetPoint("CENTER", party, "BOTTOM", 0, size * 0.20)
    party.pawn:SetSize(size, size)
    party.pawn:ClearAllPoints()
    party.pawn:SetPoint("BOTTOM", party, "BOTTOM", 0, size * 0.22)
    Mp.Tile(party.pawn, "party", party.side .. party.frame)
    party.base:SetShown(not bare)
    -- the stones, in a row on the front of the base
    local who = bare and {} or Members(T or Mp.T or 0)
    local key = party.side .. "|" .. table.concat(who, ",") .. "|" .. floor(size)
    if key ~= party.key then
        party.key = key
        local n = min(#who, Mp.MAX_STONES)
        local ss = size * 0.15
        local gap = min(ss * 1.05, size * 0.9 / max(1, n))
        for i = 1, n do
            local st = Stone(i)
            st:SetSize(ss, ss)
            st:ClearAllPoints()
            st:SetPoint("CENTER", party, "BOTTOM", (i - (n + 1) / 2) * gap, size * 0.11)
            st:SetVertexColor(Colour(who[i]))
            st:Show()
        end
        for i = n + 1, #party.stones do party.stones[i]:Hide() end
    end
    -- the scarf sways only while motion is on
    local sway = UI.motion.On()
    if sway and not party.swaying then
        party.swaying = true
        party:SetScript("OnUpdate", Sway)
        ns.SelfCheckSeen("map party pawn sways", party.side)
    elseif not sway and party.swaying then
        party.swaying = nil
        party:SetScript("OnUpdate", nil)
    end
    party:Show()
end

function Mp.HideParty()
    if party then party:Hide() end
end

-- =========================================================
-- Pieces that stand on each other are grouped; the boss the story is at
-- stands taller
-- =========================================================
local spots = {}

local function Badge(p, n)
    if not p.badge then
        if n <= 0 then return end
        p.badge = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        UI.BookFont(p.badge, "title", 10)
        p.badge:SetTextColor(0.21, 0.13, 0.06)
        p.badge:SetPoint("BOTTOMLEFT", p, "RIGHT", -4, 2)
    end
    p.badge:SetText(n > 0 and ("+" .. n) or "")
    p.badge:SetShown(n > 0)
end

local function BossSizes(tab)
    local now
    for _, m in ipairs(tab.medals) do
        local p = m.pin
        if p and p.data == m and p:IsShown() and p.piece == "boss" and (not now or m.t > now.t) then now = m end
    end
    if Mp.BookView() then now = Mp.chapterBoss end
    for _, m in ipairs(tab.medals) do
        local p = m.pin
        if p and p.data == m and p.piece then
            local want = Mp.PIECE.boss * (m == now and Mp.BOSS_NOW or 1)
            if p.base0 ~= want then
                p.base0 = want
                p.size = want * (Mp.pinScale or 1) * Mp.ZoomGrow()
                p:SetSize(p.size, p.size)
                if not p.busy then Mp.PinSize(p, p.lift and 1.25 or 1) end
            end
        end
    end
end

function Mp.Crowd()
    local tab = Mp.tab
    if not tab then return end
    BossSizes(tab)
    local s = Mp.unit * Mp.view.z
    local cell = Mp.CROWD_CELL * (Mp.pinScale or 1) * Mp.ZoomGrow()
    for key in pairs(spots) do spots[key] = nil end
    local grouped = 0
    for _, m in ipairs(tab.marks) do
        local p = m.pin
        if p and p.data == m then
            p.more = nil
            Badge(p, 0)
            -- (1.0: a level's star is never folded into a count)
            if p:IsShown() and not p.off and not p.levelOf then
                local key = floor(m.x * Mp.BASE_W * s / cell) .. ":" .. floor(m.y * Mp.BASE_H * s / cell)
                local spot = spots[key]
                if not spot then spot = {} spots[key] = spot end
                spot[#spot + 1] = m
            end
        end
    end
    for _, spot in pairs(spots) do
        table.sort(spot, function(a, b) return a.t > b.t end)
        for i, m in ipairs(spot) do
            local p = m.pin
            if i == 1 then
                if #spot > 1 then p.more = #spot - 1 Badge(p, #spot - 1) end
                if not p.busy then p:SetAlpha(1) end
                p:EnableMouse(true)
            else
                grouped = grouped + 1
                p:SetAlpha(0)
                p:EnableMouse(false)
            end
        end
    end
    Mp.grouped = grouped
end

-- ---------------------------------------------------------
-- 1.0.1 (the author 5 Dec, map style B: "red lines all over the place"): the
-- way outdoors as one calm line. Where the way came back near a spot it
-- had already passed, the loop between is left out (each place passed
-- once, in order); then the small wiggles are dropped and the corners
-- rounded. Times stay with the points kept, so the pawn and the pages
-- still find every moment along it.
-- ---------------------------------------------------------
Mp.CALM = { loop = 0.03, near = 4, wiggle = 0.006, round = 2 }
local function D(a, b)
    local dx, dy = a.x - b.x, (a.y - b.y) * 0.667
    return math.sqrt(dx * dx + dy * dy)
end
local function Off(p, a, b)
    local dx, dy = b.x - a.x, (b.y - a.y) * 0.667
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1e-9 then return D(p, a) end
    return math.abs(dx * (a.y - p.y) * 0.667 - (a.x - p.x) * dy) / len
end
local function Simplify(pts, eps, i, j, keep)
    local far, at = 0, nil
    for k = i + 1, j - 1 do
        local d = Off(pts[k], pts[i], pts[j])
        if d > far then far, at = d, k end
    end
    if at and far > eps then
        keep[at] = true
        Simplify(pts, eps, i, at, keep)
        Simplify(pts, eps, at, j, keep)
    end
end
function Mp.Calm(pts)
    local C = Mp.CALM
    if type(pts) ~= "table" or #pts < 4 then return pts end
    -- loops cut
    local out = {}
    for _, p in ipairs(pts) do
        local back
        for j = 1, #out - C.near do
            if D(out[j], p) < C.loop then back = j break end
        end
        if back then
            for k = #out, back + 1, -1 do
                -- (a held point, where the quill waited, stays)
                if not out[k].hold then table.remove(out, k) end
            end
        end
        out[#out + 1] = p
    end
    if #out < 3 then return out end
    -- wiggles dropped
    local keep = { [1] = true, [#out] = true }
    Simplify(out, C.wiggle, 1, #out, keep)
    local slim = {}
    for i, p in ipairs(out) do
        if keep[i] or p.hold then slim[#slim + 1] = p end
    end
    -- corners rounded (each new point between two kept ones, its time too)
    for _ = 1, C.round do
        if #slim < 3 then break end
        local r = { slim[1] }
        for i = 1, #slim - 1 do
            local a, b = slim[i], slim[i + 1]
            local function Mix(u)
                return { x = a.x + (b.x - a.x) * u, y = a.y + (b.y - a.y) * u,
                    t = (tonumber(a.t) or 0) + ((tonumber(b.t) or 0) - (tonumber(a.t) or 0)) * u }
            end
            if a.hold then r[#r + 1] = a end
            r[#r + 1] = Mix(0.25)
            r[#r + 1] = Mix(0.75)
        end
        r[#r + 1] = slim[#slim]
        slim = r
    end
    return slim
end
