local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE BOOKMARK RAIL (1.4 UI overhaul, wave 1, package 1A; Pass 1: the
-- top edge).
-- Six leather bookmark tabs in one row along the TOP edge of the window's
-- wooden frame, shown in every view: four from the left corner (Study,
-- My Journey, Adventures, Companions), two ending at the right corner
-- (Bring in a story, Options), a clear stretch of frame between the two
-- groups. (Until Pass 1 they hung down the right edge, where the game and
-- other addons put their quest trackers.)
--
-- Pass 1b: the six tabs are the author's own painted leather pieces made
-- for the top edge (rounded top corners, cream stitching, a brass rivet in
-- each top corner), one colour each (R.ART, the one table to change; the
-- chosen tab is lifted and full bright, the rest a shade darker). Each is drawn in three pieces: the two end caps keep
-- their painted shape (51 of the file's 256 pixels each, drawn at the tab's
-- height x 51/96 wide), only the smooth middle stretches, so a short and a
-- long tab share the same corners and stitches. A tab is as wide as its
-- word needs (never narrower than two caps and 24 units). It is 40 high and
-- its foot (a dark painted line) sits R.TUCK behind the window's frame:
-- 4 units, plus the raise, so a raised tab still hides it. The gaps shrink
-- first on a small window; the words never shrink under the small-word
-- floor. The row's height above the window (UI.RAIL_REACH) is counted by
-- the window's clamp, drag, resize and saved place (UI_Window.lua).
--
-- One job table, R.TABS: a tab is one row (key, name, art, which group,
-- what it opens). The active tab follows the "section" signal and the tale
-- desk, so it is right however a view was opened.
--
-- Words only: the name in the book's title face (the game's font where
-- that is not there), cream with a crisp dark shadow (R.WORD, one entry per
-- tab), centred between the rivets above the frame; no game icons. Each
-- time the window shows (and once more a moment later) every word gets its
-- face and its text again: a word set before its face loaded draws nothing
-- (Pass 1, five tabs were bare); a word that still measures 0 wide takes
-- the game's own font. The red wax seal with the unread count is drawn by
-- code on the top-right rivet only when the count is above 0 (1 to 9, then
-- 9+), from ns.UnreadCounts() (Stories/Unread.lua).
--
-- Looks: straight, level, lit and never glowing. A hovered or active tab
-- lays its own three pieces over itself again, warmed, and rises 6. Art is
-- drawn through ns.Art.Place (a labelled box in a test build while the
-- painting is pending; the tab's own leather colour in a release). The
-- paintings are used as they are: never turned or flipped.
--
-- Self-check: "rail" (each tab's shown size and art or placeholder),
-- "rail edge" (the row's top against the screen's, after each drag and
-- resize), "window size", "rail seals", "rail look" ("top row", each
-- tab's rect in pixels, the row's top against the screen's top, the gap
-- between the groups, whether all six fit, the seals; per tab its art, its
-- three pieces, its foot, its word and its seal; fails with WORD NOT DRAWN,
-- FOOT SHOWS or CAP STRETCHED).
-- =========================================================
local R = { tabs = {}, byKey = {} }
UI.rail = R

-- (the size, the tuck and the raise are the window's numbers: UI_Window.lua
-- counts the row's reach from them)
R.TAB_W, R.TAB_H = UI.RAIL_TAB_W or 132, UI.RAIL_TAB_H or 40
R.RAISE = UI.RAIL_RAISE or 6  -- how far a hovered or active tab rises
R.FOOT = 4                    -- the painted foot line hidden behind the frame
R.TUCK = UI.RAIL_TUCK or (R.FOOT + R.RAISE)  -- at rest; raised, still R.FOOT
R.GAP = 6            -- between two tabs of a group (shrinks to GAP_MIN first)
R.GAP_MIN = 2
R.CORNER = 22        -- from the window's corner to the first (and last) tab
R.SPLIT_MIN = 40     -- the clear stretch of frame between the groups, at least
R.FONT = 12          -- the name, never under 12 units (and the real-pixel floor)
R.SEAL = 20          -- the wax seal of a count
R.TEXT_PAD = 8       -- air either side of the name between the caps
R.CLOSE_GAP = 8      -- (Round A) between Options and the window's close x
-- the leather runs the whole width (no pointed end)
R.LEATHER_END = 1
-- the painting: 256x96, end caps 51 px each (20 percent), the rest stretches
R.ART_W, R.ART_H, R.CAP_PX = 256, 96, 51
R.CAP_U = R.CAP_PX / R.ART_W
-- the top-right rivet in the painting (the seal stands on it)
R.RIVET_X, R.RIVET_Y = 232, 19
-- the least a tab may be: two caps and 24 units of middle
R.MIDDLE_MIN = 24
function R.CapW() return R.TAB_H * R.CAP_PX / R.ART_H end

-- WHICH PAINTING EACH TAB WEARS: the one table to change. For one colour on
-- all six, give every key the same file (e.g. all "tab-brown").
-- (Pass 1d, the author's order: Study red, My Journey blue, Adventures green,
-- Companions rust, Bring in a story tan, Options brown; the author kept the
-- colours on 19 Dec)
R.ART = {
    study = "tab-red", journey = "tab-blue", adventures = "tab-green",
    companions = "tab-rust", import = "tab-tan", options = "tab-brown",
}
-- the chosen tab: lifted (R.RAISE), its leather full and warmed, its word
-- bright; the rest sit lower, their leather a shade darker
R.WORD_ACTIVE = { 1, 0.965, 0.878 }
R.LEATHER_REST = 0.78
-- THE WORD'S COLOUR on each tab: cream (#f2e6cf) with a crisp dark shadow
-- (#1a110b). The tan tab's word is its own entry so it can turn to dark ink
-- (0.165, 0.114, 0.082) in one line after the author's look.
local CREAM = { 0.949, 0.902, 0.812 }
R.WORD = {
    study = CREAM, journey = CREAM, adventures = CREAM, companions = CREAM,
    import = CREAM, options = CREAM,
}
R.WORD_SHADOW = { 0.102, 0.067, 0.043, 1 }

-- the leather of each tab where no painting stands (a release while the
-- art is pending): muted bookbinding colours, never bright
local LEATHER = {
    ["tab-red"]   = { 0.40, 0.12, 0.10 },
    ["tab-rust"]  = { 0.44, 0.22, 0.10 },
    ["tab-green"] = { 0.22, 0.29, 0.16 },
    ["tab-blue"]  = { 0.18, 0.25, 0.34 },
    ["tab-tan"]   = { 0.56, 0.38, 0.18 },
    ["tab-brown"] = { 0.27, 0.19, 0.13 },
}

-- ---------------------------------------------------------
-- What each tab opens
-- ---------------------------------------------------------
-- an open tale (and its Full Book) steps aside, without its own step back
local function HideTale()
    local TL = UI.tale
    if TL and TL.Leave then TL.Leave()
    elseif TL and TL.frame and TL.frame:IsShown() then TL.frame:Hide() end
end

-- the open book of the spread steps aside
local function CloseSpread()
    local S = UI.spread
    if S and S.IsShown and S.IsShown() and S.Close then S.Close() end
end

-- an open chapter book goes back on its shelf, the close-up shelf too
local function PutBookAway(why)
    local K = UI.book
    if K and K.frame and K.frame:IsShown() and K.PutAway then pcall(K.PutAway, why, true) end
    if UI.shelf and UI.shelf.CloseCloseup then pcall(UI.shelf.CloseCloseup) end
end

-- (wave 3) the study's places: with the place's door there (UI_Study.lua,
-- and the Library, Companions, import and Options places), a tab opens the
-- place. Each place says when it shows (ns.Notify("placeShown", key)).
local function NewPlace(door)
    local fn = door()
    return type(fn) == "function" and fn or nil
end

-- the study, whatever stood in front of it
function R.Home()
    HideTale()
    CloseSpread()
    PutBookAway("study tab")
    local show = NewPlace(function() return UI.study and UI.study.Show end)
    if show then
        local ok, err = pcall(show)
        if ok then return end
        ns.Debug("error", "study tab: " .. tostring(err))
    end
    UI.ShowSection("BOOK")
end

local function OpenSection(key)
    HideTale()
    CloseSpread()
    UI.ShowSection(key)
end

-- a tab of a new place: its door when there, else the old section (or fn)
local function OpenPlace(doorName, section, fallback)
    return function()
        local door = NewPlace(function() return UI[doorName] end)
        if door then
            HideTale()
            PutBookAway(doorName)
            local ok, err = pcall(door)
            if ok then return end
            ns.Debug("error", "rail " .. doorName .. ": " .. tostring(err))
        end
        if fallback then return fallback() end
        OpenSection(section)
    end
end

-- My Journey (package 2F, UI_Journey.lua): the book of the zone you stand
-- in; with none, the prologue or one quiet line, on the open book. The
-- study opens only when the host cannot.
local function OpenJourney()
    CloseSpread()
    PutBookAway("my journey tab")
    local J = UI.journey
    if J and J.Open then
        local ok, what = pcall(J.Open)
        if ok and what then return what end
        if not ok then ns.Debug("error", "my journey tab: " .. tostring(what)) end
    end
    R.Home()
    return "study"
end

local function OpenImport()
    if UI.OpenStoryImportModal then pcall(UI.OpenStoryImportModal, nil) end
end

R.TABS = {
    { key = "study",      name = "Study",            place = "left", 
      open = function() R.Home() end, section = "BOOK" },
    { key = "journey",    name = "My Journey",       place = "left", 
      open = OpenJourney, seal = "journey" },
    { key = "adventures", name = "Library",          place = "left", 
      open = OpenPlace("OpenAdventuresPlace", "ADVENTURES"), section = "ADVENTURES", seal = "adventures" },
    { key = "companions", name = "Companions",       place = "left", 
      open = OpenPlace("OpenCompanionsPlace", "PLAYERS"), section = "PLAYERS", seal = "companions" },
    { key = "import",     name = "Bring in a story", place = "right",
      open = OpenPlace("OpenImportPlace", nil, OpenImport) },
    { key = "options",    name = "Options",          place = "right",
      open = OpenPlace("OpenOptionsPlace", "OPTIONS"), section = "OPTIONS" },
}
for _, def in ipairs(R.TABS) do def.art = R.ART[def.key] end

-- ---------------------------------------------------------
-- Which tab is active now
-- ---------------------------------------------------------
function R.ActiveKey()
    local imp = _G.RetoldStoryImportFrame
    if imp and imp.IsShown and imp:IsShown() then return "import" end
    if UI.VolumeShown then
        local ok, v = pcall(UI.VolumeShown)
        if ok and v then return "journey" end
    end
    -- (wave 2) a tale or a field note open on the book, or its Full Book
    local TL = UI.tale
    if TL and (TL.fullOpen or (TL.frame and TL.frame:IsShown() and TL.layout ~= "volume")) then return "adventures" end
    -- (wave 3) a new place on the open book says which tab it is
    if R.placeKey then
        local S = UI.spread
        if S and S.IsShown and S.IsShown() then return R.placeKey end
    end
    local sec = ns.state and ns.state.section
    for _, def in ipairs(R.TABS) do
        if def.section and def.section == sec then return def.key end
    end
    return nil
end

-- ---------------------------------------------------------
-- A tab
-- ---------------------------------------------------------
-- a tab's own width (its word's need), the number every layout reads
local function TabW(tab) return tab.w or R.TAB_W end

local function Place(tab)
    local raised = (tab.hover or tab.active) and R.RAISE or 0
    tab:ClearAllPoints()
    tab:SetPoint("BOTTOMLEFT", R.frame, "BOTTOMLEFT", tab.x or 0, raised)
    tab:SetSize(TabW(tab), R.TAB_H)
    local warm = (tab.hover or tab.active) and true or false
    for _, t in ipairs(tab.warms or {}) do t:SetShown(warm and tab.artLevel == "art") end
    if tab.warmFlat then tab.warmFlat:SetShown(warm and tab.artLevel ~= "art") end
    local c = (tab.active and R.WORD_ACTIVE) or R.WORD[tab.def.key] or CREAM
    tab.text:SetTextColor(c[1], c[2], c[3], 1)
    local v = (tab.active or tab.hover) and 1 or R.LEATHER_REST
    for _, t in ipairs(tab.arts or {}) do t:SetVertexColor(v, v, v, 1) end
end

-- the three pieces of a painting on a tab: the caps keep their painted
-- width (the tab's height x 51/96), only the middle stretches
local function Pieces(tab, list)
    local cap = R.CapW()
    local l, m, r = list[1], list[2], list[3]
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0)
    l:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
    l:SetWidth(cap)
    r:ClearAllPoints()
    r:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 0, 0)
    r:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
    r:SetWidth(cap)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", l, "TOPRIGHT", 0, 0)
    m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", 0, 0)
    l:SetTexCoord(0, R.CAP_U, 0, 1)
    m:SetTexCoord(R.CAP_U, 1 - R.CAP_U, 0, 1)
    r:SetTexCoord(1 - R.CAP_U, 1, 0, 1)
end

-- the room a name may use: between the caps' rivets, less the seal's room
-- when a count shows
-- (a word keeps R.WORD_INSET from each end, clear of the rivets; a seal on
-- the right rivet takes R.SealInset() on that side instead)
function R.WordInset() return R.CapW() - R.TEXT_PAD + 4 end
function R.SealInset() return (R.ART_W - R.RIVET_X) * R.TAB_H / R.ART_H + R.SEAL / 2 + 2 end
local function Insets(withSeal)
    local l = R.WordInset()
    return l, withSeal and math.max(l, R.SealInset()) or l
end
local function TextWidth(tab, withSeal)
    local l, r = Insets(withSeal)
    return math.max(10, TabW(tab) - l - r)
end

-- the name, centred between the rivets on the part above the frame (left
-- of a seal's room when one shows)
local function PlaceText(tab, withSeal)
    local fs = tab.text
    local tw = TextWidth(tab, withSeal)
    fs:SetWidth(tw)
    fs:ClearAllPoints()
    local above = R.TAB_H - R.TUCK
    local l, r = Insets(withSeal)
    local cx = l + (TabW(tab) - l - r) / 2
    fs:SetPoint("CENTER", tab, "TOPLEFT", cx, -math.floor(above / 2 + 0.5))
end

local function DrawArt(tab)
    local path, level
    for i, t in ipairs(tab.arts) do
        local p, lv = ns.Art.Place(t, "ui", tab.def.art)
        if i == 1 then path, level = p, lv end
        -- (a placeholder box only once, on the middle; a pending cap shows nothing)
        if lv ~= "art" and i ~= 2 then t:Hide() end
    end
    tab.artLevel = level
    tab.artPath = path
    local leather = LEATHER[tab.def.art] or { 0.3, 0.2, 0.12 }
    -- (the leather stands only where no painting does)
    tab.base:SetColorTexture(leather[1], leather[2], leather[3], 1)
    tab.base:SetShown(level ~= "art")
    if level == "art" and path then
        for _, t in ipairs(tab.warms) do
            t:SetTexture(path)
            t:SetVertexColor(1, 0.82, 0.56, 0.45)
        end
        Pieces(tab, tab.arts)
        Pieces(tab, tab.warms)
    else
        tab.warmFlat:SetColorTexture(1, 0.80, 0.52, 0.16)
    end
    -- the test box's own words move to its foot, out of the tab's name
    local ph = ns.Art.PlaceholderOf and ns.Art.PlaceholderOf(tab.arts[2])
    if ph and ph.label and level == "placeholder" then
        ph.label:ClearAllPoints()
        ph.label:SetPoint("BOTTOMRIGHT", ph, "BOTTOMRIGHT", -3, 2)
        if ph.label.SetScale then pcall(ph.label.SetScale, ph.label, 0.75) end
    end
end

-- the name's size: 12 units (Pass 1e: the author passed the six tab words
-- at this size in the game, so they keep it and are not raised by the
-- small-word floor's 1080 reference)
function R.WordSize(fs)
    local ST = UI.study
    return math.max(R.FONT, (ST and ST.FLOOR_UNITS) or R.FONT)
end

-- the name's face: the book's title face, the game's font where that is
-- not there (never under its floor). Returns the face it took.
local function Face(fs)
    local size = R.WordSize(fs)
    -- (1.4 polish, noticed 882) the tab words in Cinzel, the label face
    if UI.BookFont then UI.BookFont(fs, R.WORD_FACE, size) end
    local ok, file, got = pcall(fs.GetFont, fs)
    if not (ok and type(file) == "string" and file ~= "") or (tonumber(got) or 0) < R.FONT then
        pcall(fs.SetFont, fs, "Fonts\\FRIZQT__.TTF", size, "")
        return "game"
    end
    -- (keep the floored size on the face the book gave)
    if math.abs((tonumber(got) or 0) - size) > 0.01 then pcall(fs.SetFont, fs, file, size, select(4, fs:GetFont()) or "") end
    return "book"
end

-- the word's width as the game measures it now (0 when nothing draws)
local function WordW(fs)
    for _, get in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
        local ok, sw = pcall(function() return fs[get](fs) end)
        sw = ok and tonumber(sw)
        if sw and sw > 0 then return sw end
    end
    return 0
end

-- Every word again: its face first, then its text. A word that still
-- measures 0 wide takes the game's own font (as the journal does).
function R.Reword(why)
    for _, tab in ipairs(R.tabs) do
        local fs = tab.text
        tab.face_ = Face(fs)
        fs:SetText("")
        fs:SetText(tab.def.name)
        if WordW(fs) <= 0 then
            pcall(fs.SetFont, fs, "Fonts\\FRIZQT__.TTF", R.WordSize(fs), "")
            fs:SetText("")
            fs:SetText(tab.def.name)
            tab.face_ = "game (book face drew nothing)"
            tab.fell = why
        end
    end
    R.reworded = (R.reworded or 0) + 1
end

-- (1.4 polish) the name a tab's timing line carries ("perf: library ...")
R.PERF_TAG = { study = "study", journey = "journey", adventures = "library", companions = "companions",
               import = "import", options = "options" }

-- (noticed 882) the face of the tab words: Cinzel, never IM Fell
R.WORD_FACE = "label"

local function MakeTab(def, index)
    local tab = CreateFrame("Button", nil, R.frame)
    tab.def = def
    tab:SetSize(R.TAB_W, R.TAB_H)
    tab:RegisterForClicks("LeftButtonUp")
    tab.base = tab:CreateTexture(nil, "BACKGROUND")
    tab.base:SetAllPoints(tab)
    -- the painting in three pieces: left cap, middle, right cap
    tab.arts = {}
    for i = 1, 3 do
        local t = tab:CreateTexture(nil, "ARTWORK", nil, 0)
        tab.arts[i] = t
    end
    tab.arts[2]:SetAllPoints(tab)
    -- the same three laid over again, warmed (hover and active); no glow
    tab.warms = {}
    for i = 1, 3 do
        local t = tab:CreateTexture(nil, "ARTWORK", nil, 2)
        if t.SetBlendMode then pcall(t.SetBlendMode, t, "BLEND") end
        t:Hide()
        tab.warms[i] = t
    end
    tab.warmFlat = tab:CreateTexture(nil, "ARTWORK", nil, 2)
    tab.warmFlat:SetAllPoints(tab)
    tab.warmFlat:Hide()

    -- the name and the seal sit over the art (and over a test box)
    local face = CreateFrame("Frame", nil, tab)
    face:SetAllPoints(tab)
    pcall(face.SetFrameLevel, face, (tab:GetFrameLevel() or 0) + 4)
    tab.face = face
    local fs = UI.BookText(face, "OVERLAY", R.WORD_FACE, R.FONT)
    fs:SetJustifyH("CENTER")
    fs:SetJustifyV("MIDDLE")
    fs:SetWordWrap(false)
    fs:SetShadowOffset(1, -1)
    local sh = R.WORD_SHADOW
    fs:SetShadowColor(sh[1], sh[2], sh[3], sh[4])
    tab.text = fs
    tab.face_ = Face(fs)
    fs:SetText(def.name)

    if def.seal then
        local seal = CreateFrame("Frame", nil, face)
        seal:SetSize(R.SEAL, R.SEAL)
        pcall(seal.SetFrameLevel, seal, (face:GetFrameLevel() or 0) + 1)
        seal.dot = seal:CreateTexture(nil, "BACKGROUND")
        seal.dot:SetAllPoints(seal)
        seal.wax = seal:CreateTexture(nil, "ARTWORK")
        seal.wax:SetAllPoints(seal)
        seal.num = UI.BookText(seal, "OVERLAY", "bold", R.FONT)
        seal.num:SetPoint("CENTER", seal, "CENTER", 0, 0)
        seal.num:SetTextColor(1, 0.94, 0.84)
        seal.num:SetShadowOffset(1, -1)
        seal.num:SetShadowColor(0, 0, 0, 1)
        seal:Hide()
        tab.seal = seal
    end

    tab:SetScript("OnEnter", function(self)
        self.hover = true
        Place(self)
    end)
    tab:SetScript("OnLeave", function(self)
        self.hover = false
        Place(self)
    end)
    tab:SetScript("OnClick", function(self)
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        -- (1.4 polish) the tab's timing: the click, then to the next frame
        local PF = ns.perf
        if PF and PF.Begin then PF.Begin(R.PERF_TAG[self.def.key] or tostring(self.def.key)) end
        local ok, err = pcall(self.def.open)
        if not ok then ns.Debug("error", "rail tab " .. tostring(self.def.key) .. ": " .. tostring(err)) end
        ns.Debug("ui", "rail tab: " .. tostring(self.def.key))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("rail tab", self.def.key) end
        R.Refresh()
        if PF and PF.cur then
            PF.Mark("click")
            if C_Timer and C_Timer.After then C_Timer.After(0, PF.Finish) else PF.Finish() end
        end
    end)
    tab.index = index
    return tab
end

-- ---------------------------------------------------------
-- The row: where each tab stands for the window's width now
-- ---------------------------------------------------------
-- The width a tab's word needs: the word, the air either side, the two
-- caps (and a seal's room on the tabs that can carry one); never narrower
-- than two caps and R.MIDDLE_MIN
function R.NeedOf(tab)
    local l, r = Insets(tab.seal ~= nil)
    local w = WordW(tab.text) + l + r
    return math.ceil(math.max(w, 2 * R.CapW() + R.MIDDLE_MIN))
end

-- (kept for callers: the widest need of the six)
function R.NeedW()
    local most = 0
    for _, tab in ipairs(R.tabs) do most = math.max(most, R.NeedOf(tab)) end
    return most
end

-- Lays the row for window width `W` (units) from the tabs' own widths:
-- returns the widths (by key), the gap, the split, whether it fits. Gaps
-- shrink first; the tabs never get narrower than their words.
-- the width the close x takes at the right end of the row, with its gap
function R.CloseW() return UI.CLOSE_SIZE or 28 end
function R.CloseRoom() return R.CloseW() + R.CLOSE_GAP end
function R.Fit(W)
    local n, inner = 0, 0
    local nLeft, nRight = 0, 0
    local widths, sum = {}, 0
    for _, def in ipairs(R.TABS) do if def.place == "left" then nLeft = nLeft + 1 else nRight = nRight + 1 end end
    n = nLeft + nRight
    inner = math.max(0, nLeft - 1) + math.max(0, nRight - 1)
    for i, def in ipairs(R.TABS) do
        local tab = R.tabs[i]
        local w = tab and R.NeedOf(tab) or R.TAB_W
        widths[def.key] = w
        sum = sum + w
    end
    -- (Round A: the close x and one gap stay free at the right end)
    local avail = W - R.CORNER * 2 - R.CloseRoom()
    for _, gap in ipairs({ R.GAP, 4, R.GAP_MIN }) do
        local split = avail - sum - inner * gap
        if split >= R.SPLIT_MIN or gap == R.GAP_MIN then
            return widths, gap, split, split >= R.SPLIT_MIN
        end
    end
end

function R.Layout()
    if not (R.frame and UI.frame) then return end
    local W = tonumber(UI.frame:GetWidth()) or UI.MIN_W
    local widths, gap, split, fits = R.Fit(W)
    R.gap, R.split, R.fits, R.widths = gap, split, fits, widths
    local most = 0
    for _, tab in ipairs(R.tabs) do
        tab.w = widths[tab.def.key] or R.TAB_W
        most = math.max(most, tab.w)
    end
    R.w = most
    local x = R.CORNER
    for _, tab in ipairs(R.tabs) do
        if tab.def.place == "left" then
            tab.x = x
            x = x + tab.w + gap
        end
    end
    local right = {}
    for _, tab in ipairs(R.tabs) do if tab.def.place == "right" then right[#right + 1] = tab end end
    local xr = W - R.CORNER - R.CloseRoom()
    for i = #right, 1, -1 do
        local tab = right[i]
        xr = xr - tab.w
        tab.x = xr
        xr = xr - gap
    end
    R.PlaceClose(W)
    local k = R.TAB_H / R.ART_H
    for _, tab in ipairs(R.tabs) do
        Place(tab)
        if tab.artLevel == "art" then
            Pieces(tab, tab.arts)
            Pieces(tab, tab.warms)
        end
        PlaceText(tab, tab.seal and tab.seal:IsShown())
        if tab.seal then
            tab.seal:ClearAllPoints()
            -- (on the top-right rivet)
            tab.seal:SetPoint("CENTER", tab, "TOPRIGHT", -(R.ART_W - R.RIVET_X) * k, -R.RIVET_Y * k)
        end
    end
end

-- ---------------------------------------------------------
-- (1.4 Round A) The window's one close: the round brass x on the tab row at
-- the far right, after Options, centred on the tabs' resting height (the
-- part of a tab that shows above the frame). It closes Retold at once;
-- UI.SyncCloseButton (UI_Window.lua) still decides when it shows. Its
-- hover says its name only.
-- ---------------------------------------------------------
function R.MakeClose()
    if UI.closeBtn or not UI.CloseButton then return UI.closeBtn end
    local x = UI.CloseButton(R.frame)
    pcall(x.SetFrameLevel, x, (R.frame:GetFrameLevel() or 0) + 20)
    x.tipTitle = "Close Retold"
    x.tipText = nil
    x:SetScript("OnClick", function() UI.frame:Hide() end)
    x.onRail = true
    UI.closeBtn = x
    if UI.SyncCloseButton then UI.SyncCloseButton() end
    return x
end
-- the close x's left edge for window width W (units from the window's left)
function R.CloseX(W) return W - R.CORNER - R.CloseW() end
function R.PlaceClose(W)
    local x = UI.closeBtn
    if not (x and x.onRail) then return end
    x:ClearAllPoints()
    x:SetPoint("CENTER", R.frame, "BOTTOMLEFT", R.CloseX(W) + R.CloseW() / 2, (R.TUCK + R.TAB_H) / 2)
    R.closeAt = R.CloseX(W)
end
-- "after Options, no overlap, inside the window" for width W (the tests
-- and the rail look): the close x's left, the right group's end, whether
-- it is clear of every tab and inside the window
function R.CloseProof(W)
    W = W or tonumber(UI.frame:GetWidth()) or UI.MIN_W
    local cx = R.CloseX(W)
    local lastEnd, after = 0, true
    for _, tab in ipairs(R.tabs) do
        local e = (tab.x or 0) + (tab.w or R.TAB_W)
        if e > lastEnd then lastEnd = e end
        if tab.def.key == "options" and (tab.x or 0) >= cx then after = false end
    end
    local clear = lastEnd <= cx
    local inside = cx >= 0 and cx + R.CloseW() <= W
    return cx, lastEnd, clear and after, inside
end

-- ---------------------------------------------------------
-- The rail
-- ---------------------------------------------------------
function R.Build()
    if R.frame then return R.frame end
    local win = UI.frame
    if not win then return nil end
    local f = CreateFrame("Frame", "RetoldBookmarkRail", win)
    -- along the top edge, the tucked part under the window's frame
    f:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 0, -R.TUCK)
    f:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", 0, -R.TUCK)
    f:SetHeight(R.TAB_H + R.RAISE)
    pcall(f.SetFrameLevel, f, (win:GetFrameLevel() or 0) + 1)
    R.frame = f
    ns.WatchFrame(f, "bookmark rail")

    for i, def in ipairs(R.TABS) do
        local tab = MakeTab(def, i)
        R.tabs[i] = tab
        R.byKey[def.key] = tab
    end
    for _, tab in ipairs(R.tabs) do DrawArt(tab) end
    R.MakeClose()
    R.Layout()
    if UI.AddReflow then UI.AddReflow(function() pcall(R.Layout) end) end

    -- the tale on the book and the story import: the active tab follows
    -- them too
    local TL = UI.tale
    if TL and TL.frame and TL.frame.HookScript then
        TL.frame:HookScript("OnShow", function() R.Refresh() end)
        TL.frame:HookScript("OnHide", function() R.Refresh() end)
    end
    local imp = _G.RetoldStoryImportFrame
    if imp and imp.HookScript then
        imp:HookScript("OnShow", function() R.Refresh() end)
        imp:HookScript("OnHide", function() R.Refresh() end)
    end
    return f
end

-- the active tab, and the seals
function R.Refresh()
    if not R.frame then return end
    local active = R.ActiveKey()
    R.active = active
    for _, tab in ipairs(R.tabs) do
        local on = tab.def.key == active
        if tab.active ~= on then
            tab.active = on
        end
        Place(tab)
    end
    R.DrawSeals()
end

-- 1 to 9, then "9+"; nil at 0
function R.SealText(n)
    n = tonumber(n) or 0
    if n <= 0 then return nil end
    if n > 9 then return "9+" end
    return tostring(math.floor(n))
end

function R.DrawSeals()
    if not R.frame then return end
    local counts
    if type(ns.UnreadCounts) == "function" then
        local ok, c = pcall(ns.UnreadCounts)
        if ok and type(c) == "table" then counts = c end
    end
    local shown = {}
    for _, tab in ipairs(R.tabs) do
        local seal = tab.seal
        if seal then
            local text = counts and R.SealText(counts[tab.def.seal]) or nil
            local was = seal:IsShown()
            if text then
                local okText = pcall(seal.num.SetText, seal.num, text)
                if not okText then text = nil end
            end
            if text then
                if not seal.drawn then
                    local _, level = ns.Art.Place(seal.wax, "ui", "wax-blank")
                    seal.artLevel = level
                    seal.drawn = true
                    -- where no painting stands: a plain round of dark red wax
                    seal.dot:SetTexture(UI.ICONS and UI.ICONS.DOT or UI.SOLID_TEX)
                    seal.dot:SetVertexColor(0.44, 0.09, 0.07, 1)
                    seal.dot:SetShown(level ~= "art")
                    local ph = ns.Art.PlaceholderOf and ns.Art.PlaceholderOf(seal.wax)
                    if ph and ph.label then ph.label:Hide() end
                end
                seal:Show()
            else
                seal:Hide()
            end
            -- (a name beside a seal keeps clear of it)
            if was ~= seal:IsShown() or not tab.textPlaced then
                PlaceText(tab, seal:IsShown())
                tab.textPlaced = true
            end
            tab.sealText = text
            shown[#shown + 1] = tab.def.seal .. " " .. (text or "0")
        end
    end
    local line = counts and table.concat(shown, ", ") or "no counts yet"
    local face = "none"
    for _, tab in ipairs(R.tabs) do
        if tab.seal and tab.seal.num and tab.seal.num.GetFont then
            local okF, f = pcall(tab.seal.num.GetFont, tab.seal.num)
            if okF and type(f) == "string" then face = f:match("([^/\\]+)%.%w+$") or f end
            break
        end
    end
    R.sealLine = line
    R.sealFace = face
    if ns.SelfCheckNote then ns.SelfCheckNote("rail seals", line .. " (letters in " .. face .. ")") end
end

-- ---------------------------------------------------------
-- What the game really drew (self-check)
-- ---------------------------------------------------------
local function Px(fr, side)
    local ok, v, es = pcall(function()
        local x = (side == "right" and fr:GetRight()) or (side == "top" and fr:GetTop()) or fr:GetLeft()
        return x, fr:GetEffectiveScale()
    end)
    if not ok or type(v) ~= "number" or type(es) ~= "number" then return nil end
    return math.floor(v * es + 0.5)
end

-- the row's top (the highest a raised tab reaches) against the screen's
function R.LogEdge(why)
    if not (R.frame and UI.frame) then return end
    -- (the rail's own frame is as high as a raised tab reaches)
    local reach = Px(R.frame, "top")
    local screen = UIParent and Px(UIParent, "top")
    local inside = (reach and screen) and (reach <= screen + 1) or nil
    local line = string.format("%s: rail top %s px, screen top %s px, %s", tostring(why), tostring(reach), tostring(screen),
        inside == nil and "unread" or (inside and "inside" or "PAST THE SCREEN"))
    R.edgeLine = line
    ns.Debug("ui", "rail edge " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("rail edge", line) end
    R.LogSize(why)
    if R.LookLine then pcall(R.LookLine, why) end
end

function R.LogSize(why)
    if not UI.frame then return end
    local w, h, sc = UI.frame:GetWidth() or 0, UI.frame:GetHeight() or 0, 1
    pcall(function() sc = UI.frame:GetEffectiveScale() end)
    local line = string.format("%dx%d, scale %.3f (%s)", math.floor(w + 0.5), math.floor(h + 0.5), tonumber(sc) or 0, tostring(why))
    if ns.SelfCheckNote then ns.SelfCheckNote("window size", line) end
end

function R.LogLooks(why)
    if not R.frame then return end
    local parts = {}
    for _, tab in ipairs(R.tabs) do
        local es = 1
        pcall(function() es = tab:GetEffectiveScale() end)
        es = tonumber(es) or 1
        parts[#parts + 1] = string.format("%s %dx%d px %s%s", tab.def.key, math.floor((tab:GetWidth() or 0) * es + 0.5),
            math.floor((tab:GetHeight() or 0) * es + 0.5), tostring(tab.artLevel), tab:IsShown() and "" or " hidden")
    end
    local line = table.concat(parts, "; ")
    R.looksLine = line
    ns.Debug("ui", "rail " .. tostring(why) .. ": " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("rail", line) end
    R.LogEdge(why)
end

-- What the row looks like in pixels (Pass 1): "top row", each tab's rect,
-- its seal, the row's top against the screen's top, the gap between the
-- two groups, and whether all six fit at the window's size now. Every
-- number is read back from the game, so an overlap or a tab off the
-- screen shows.
local function Rect(fr)
    local ok, l, t, w, h, es = pcall(function()
        return fr:GetLeft(), fr:GetTop(), fr:GetWidth(), fr:GetHeight(), fr:GetEffectiveScale()
    end)
    if not ok or type(l) ~= "number" or type(t) ~= "number" or type(es) ~= "number" then return nil end
    return math.floor(l * es + 0.5), math.floor(t * es + 0.5), math.floor((w or 0) * es + 0.5), math.floor((h or 0) * es + 0.5), es
end
R.Rect = Rect

-- one tab as the game draws it: "art tab-red 3 pieces, caps 21x40 px,
-- middle 60 px, foot hidden yes, word 5 ch book 13.5 54x12 pt / 16.9 real px
-- shown, colour cream"; the second value is the failure, if any
local function W_(fr) local ok, v = pcall(fr.GetWidth, fr) return ok and tonumber(v) or 0 end
local function H_(fr) local ok, v = pcall(fr.GetHeight, fr) return ok and tonumber(v) or 0 end
function R.TabProof(tab)
    local es = 1
    pcall(function() es = tonumber(tab:GetEffectiveScale()) or 1 end)
    local fail
    local cap = R.CapW()
    local lw, rw, mw = W_(tab.arts[1]), W_(tab.arts[3]), W_(tab.arts[2])
    local pieces = 0
    for _, t in ipairs(tab.arts) do if t:IsShown() then pieces = pieces + 1 end end
    local capsTrue = tab.artLevel ~= "art" or (math.abs(lw - cap) < 0.5 and math.abs(rw - cap) < 0.5)
    if not capsTrue then fail = (fail and fail .. ", " or "") .. "CAP STRETCHED (" .. tab.def.key .. ")" end
    -- the foot: hidden while the tab's bottom stays at least R.FOOT under the frame's top
    local _, _, _, _, y = tab:GetPoint(1)
    local under = R.TUCK - (tonumber(y) or 0)
    local footHidden = under >= R.FOOT - 0.01
    if not footHidden then fail = (fail and fail .. ", " or "") .. "FOOT SHOWS (" .. tab.def.key .. ")" end
    local fs = tab.text
    local txt = fs:GetText() or ""
    local ww = WordW(fs)
    local okF, file, size = pcall(fs.GetFont, fs)
    size = okF and tonumber(size) or 0
    -- (noticed 882) the face file the word really carries (Cinzel wanted)
    local faceFile = okF and type(file) == "string" and (file:match("([^\\/]+)$") or file) or "?"
    local okH, sh = pcall(fs.GetStringHeight, fs)
    sh = okH and tonumber(sh) or 0
    local vis = fs:IsVisible() and true or false
    local ST = UI.study
    local real = (ST and ST.PtReal) and ST.PtReal(sh, fs) or string.format("%d pt", math.floor(sh * es + 0.5))
    local c = R.WORD[tab.def.key] or CREAM
    local colour = (c == CREAM) and "cream" or string.format("%.2f,%.2f,%.2f", c[1], c[2], c[3])
    if #txt == 0 or ww <= 0 or not vis then
        fail = (fail and fail .. ", " or "") .. "WORD NOT DRAWN (" .. tab.def.key .. ": "
            .. (#txt == 0 and "no text" or (ww <= 0 and "measures 0 wide" or "not visible")) .. ")"
    end
    local info = string.format("art %s %d pieces%s, caps %dx%d px, middle %d px, foot hidden %s, word %d ch %s %.1f %dx%s %s, colour %s",
        tostring(tab.def.art), pieces, tab.artLevel == "art" and "" or (" (" .. tostring(tab.artLevel) .. ")"),
        math.floor(lw * es + 0.5), math.floor(H_(tab) * es + 0.5), math.floor(mw * es + 0.5),
        footHidden and "yes" or "no", #txt, tostring(tab.face_ or "?") .. " " .. faceFile, size, math.floor(ww * es + 0.5), real,
        vis and "shown" or "hidden", colour)
    return info, fail
end

function R.LookLine(why)
    if not (R.frame and UI.frame) then return nil end
    local winTop = Px(UI.frame, "top")
    local screenTop = UIParent and Px(UIParent, "top")
    local parts, rowTop, fails = {}, nil, {}
    local leftEnd, rightStart, overlap = nil, nil, false
    local prevRight
    for _, tab in ipairs(R.tabs) do
        local l, t, w, h = Rect(tab)
        if t and (rowTop == nil or t > rowTop) then rowTop = t end
        if l and w then
            if prevRight and l < prevRight then overlap = true end
            prevRight = l + w
            if tab.def.place == "left" then
                if not leftEnd or l + w > leftEnd then leftEnd = l + w end
            elseif not rightStart or l < rightStart then
                rightStart = l
            end
        end
        local info, fail = R.TabProof(tab)
        if fail then fails[#fails + 1] = fail end
        parts[#parts + 1] = string.format("%s %s,%s %sx%s px, seal %s, %s", tab.def.key, tostring(l), tostring(t), tostring(w), tostring(h),
            tab.seal and (tab.seal:IsShown() and tostring(tab.sealText or "?") or "0") or "none", info)
    end
    local gap = (leftEnd and rightStart) and (rightStart - leftEnd) or nil
    local onScreen = (rowTop and screenTop) and (rowTop <= screenTop + 1) or nil
    local fits = R.fits and not overlap and (gap == nil or gap > 0)
    local arts = {}
    for _, tab in ipairs(R.tabs) do if tab.artLevel == "art" then arts[#arts + 1] = tab end end
    local line = string.format("top row; %s: row top %s px, window top %s px, screen top %s px, %s; groups apart %s px; fits %s (widest tab %d, gaps %d)%s; painted tabs on %d of %d; %s; %s",
        tostring(why), tostring(rowTop), tostring(winTop), tostring(screenTop),
        onScreen == nil and "unread" or (onScreen and "on screen" or "PAST THE SCREEN TOP"),
        tostring(gap), fits and "yes" or "no", math.floor((R.w or 0) + 0.5), R.gap or 0,
        overlap and ", TABS OVERLAP" or "", #arts, #R.tabs, #fails > 0 and table.concat(fails, ", ") or "all words drawn, feet hidden, caps true",
        table.concat(parts, "; "))
    local cx, lastEnd, clear, inside = R.CloseProof()
    line = line .. string.format("; close x at %d (tabs end %d), %s, %s", math.floor(cx + 0.5), math.floor(lastEnd + 0.5),
        clear and "no overlap" or "OVERLAPS A TAB", inside and "inside the window" or "PAST THE WINDOW")
    R.lookLine, R.groupGap = line, gap
    ns.Debug("ui", "rail look " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("rail look", line) end
    return line
end

-- ---------------------------------------------------------
-- Wiring
-- ---------------------------------------------------------
UI.frame:HookScript("OnShow", function()
    if not R.Build() then return end
    -- every word again on each show, and once more a moment later (a word
    -- set before its face loaded draws nothing)
    R.Reword("show")
    R.Layout()
    R.Refresh()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.25, function()
            if not UI.frame:IsShown() then return end
            R.Reword("again")
            R.Layout()
            R.Refresh()
        end)
    end
    if C_Timer and C_Timer.After then
        local first = not R.logged
        R.logged = true
        C_Timer.After(0.5, function()
            if not UI.frame:IsShown() then return end
            if first then R.LogLooks("first show") else pcall(R.LookLine, "show") end
        end)
    end
end)
ns.Listen("section", function() R.Refresh() end)
-- a new UI scale: the words' floor again
if ns.On then
    ns.On({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }, function()
        if R.frame and UI.frame:IsShown() then R.Reword("scale") R.Layout() R.Refresh() end
    end)
end

-- (wave 3) the tab a new place lights: it says so as it shows
-- (ns.Notify("placeShown", key)); the study is the room itself, so it
-- clears the mark
function R.SetActive(key)
    if key == "study" then key = nil end
    R.placeKey = key
    R.Refresh()
end
ns.Listen("placeShown", function(key) R.SetActive(key) end)
-- (1.4 Round A) a book face the game took late: the words again, then the row
ns.Listen("fontLoaded", function() if R.frame then R.Reword("fontLoaded") R.Layout() end end)
-- (Round B1) and a book made, deleted, read or given: the seal never lags
for _, sig in ipairs({ "volumeSeen", "shelfChanged", "lettersChanged",
                       "storyAdded", "storyDeleted", "talesChanged", "shareReceived" }) do
    ns.Listen(sig, function() R.DrawSeals() end)
end
