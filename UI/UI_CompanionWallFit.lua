local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WALL FITTED TO A PAGE (1.4, Build 4). The Companions wall
-- (UI_CompanionWall.lua) as it fits where it stands:
--   * its foot: the links and the page arrows kept clear of the window's
--     foot line, and the logout report of what lies where (moved here
--     from the wall's file, which was at its size limit);
--   * on the 1.4 open book: the wall is LENT to the Companions place's
--     left page (UI_CompPlace.lua), the way its right page is. There it
--     has two rows above the cards, never three: the place's three tab
--     words on the head strip, then one row of the search line, one small
--     parchment picker (All, Pinned, Nearby, and From the road on
--     Everyone Met), Sort and "Large | Small | List". The wall's own
--     bookmark tabs and its count are not shown there. The cards keep
--     their old proportions and the columns and rows follow the page
--     (Large 3 across, Small 4 across when a card stays at least
--     WF.SMALL_MIN wide, else 3). The wall turns pages, never scrolls:
--     a 3D figure is not cut by a scroll frame's edge.
--   * what lies over the wall: a menu, the picker's list, a dialog, the
--     map drawer, the editor, the import page or a figure window. While
--     one does, every portrait shows the sepia ink drawing of their race
--     instead of the 3D figure (P.cover, asked by P.WantFigure), and the
--     3D comes back when it closes.
--   * on Everyone Met the faces from the road stand on the wall as cards
--     (or rows) too, after the people you keep: the ink drawing of their
--     race, never 3D, a click shows their short card on the right page.
-- Everything here is undone when the wall is given back (the old study).
-- Nothing here is saved.
-- =========================================================
local P, F = UI.companions, UI.figures
local wall = P.wall
local Num = P.Num
local WF = { hides = 0, hiddenFor = "nothing", pickerTest = "not opened", rowsY = {} }

-- =========================================================
-- (1.4 polish, Round B2 item 5) THE CLASS MEDALLION, on the cards and the
-- companion's page: a round brass ring, a dark disc, and the class crest
-- as a real texture (`m.icon`), inset P.MEDAL_INSET inside the medallion
-- and cut round by the game's portrait mask, so the crest fills about 82
-- percent of a large badge at any screen size (the old inline |T..|t in a
-- font string drew it tiny at 4K). The crest is the game's class sheet
-- with CLASS_ICON_TCOORDS, its square edge trimmed, else the round
-- "classicon-" atlas. Proof lines "companion medals" (each size drawn,
-- its crest in px and percent, masked or not, sheet or atlas) and
-- "companion page medal".
-- =========================================================
P.MEDAL = { large = { size = 34, off = 7 }, small = { size = 26, off = 5 }, page = { size = 24 } }
P.MEDAL_INSET = 3
P.CREST_SHEET = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
P.CREST_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
-- the sheet cell's own square edge, trimmed before the round cut
P.CREST_TRIM = 0.012

function P.NewMedal(parent, size)
    local m = CreateFrame("Frame", nil, parent)
    m:SetFrameLevel(parent:GetFrameLevel() + 8)
    m:SetSize(size, size)
    m.ring = m:CreateTexture(nil, "BACKGROUND")
    m.ring:SetAllPoints(m)
    m.ring:SetTexture(P.CREST_MASK)
    m.ring:SetVertexColor(0.78, 0.62, 0.28)
    m.bg = m:CreateTexture(nil, "BORDER")
    m.bg:SetPoint("TOPLEFT", 2, -2)
    m.bg:SetPoint("BOTTOMRIGHT", -2, 2)
    m.bg:SetTexture(P.CREST_MASK)
    m.bg:SetVertexColor(0.10, 0.07, 0.04)
    local i = P.MEDAL_INSET
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetPoint("TOPLEFT", i, -i)
    m.icon:SetPoint("BOTTOMRIGHT", -i, i)
    m.masked = false
    if m.CreateMaskTexture and m.icon.AddMaskTexture then
        local ok, mask = pcall(m.CreateMaskTexture, m)
        if ok and mask and pcall(mask.SetTexture, mask, P.CREST_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then
            mask:SetAllPoints(m.icon)
            m.masked = pcall(m.icon.AddMaskTexture, m.icon, mask) and true or false
            m.mask = mask
        end
    end
    m.icon:Hide()
    return m
end

-- The crest's picture for a class: ("sheet", file, l, r, t, b) or
-- ("atlas", name), or nil for no class
function P.CrestArt(classFile)
    local cf = tostring((ns.ClassToken and ns.ClassToken(classFile)) or classFile or ""):upper()
    if cf == "" then return nil end
    local c = type(CLASS_ICON_TCOORDS) == "table" and CLASS_ICON_TCOORDS[cf]
    if type(c) == "table" and tonumber(c[1]) and tonumber(c[4]) then
        local t = P.CREST_TRIM
        return "sheet", P.CREST_SHEET, c[1] + t, c[2] - t, c[3] + t, c[4] - t
    end
    local atlas = "classicon-" .. cf:lower()
    if C_Texture and C_Texture.GetAtlasInfo then
        local ok, info = pcall(C_Texture.GetAtlasInfo, atlas)
        if ok and info then return "atlas", atlas end
    end
    return nil
end

-- Paints the crest into a medallion; returns how ("sheet", "atlas") or nil
function P.PaintMedal(m, classFile)
    local how, a, l, r, t, b = P.CrestArt(classFile)
    local ok = false
    if how == "sheet" then
        ok = pcall(m.icon.SetTexture, m.icon, a) and pcall(m.icon.SetTexCoord, m.icon, l, r, t, b)
    elseif how == "atlas" and m.icon.SetAtlas then
        pcall(m.icon.SetTexCoord, m.icon, 0, 1, 0, 1)
        ok = pcall(m.icon.SetAtlas, m.icon, a, false)
    end
    if not ok then how = nil end
    m.icon:SetShown(how ~= nil)
    m:SetShown(how ~= nil)
    m.how = how
    return how
end

-- the proof words of one medallion: "large 34x34, crest 28x28 (82%), masked, sheet"
function P.MedalProof(label, m)
    local w = math.floor((m:GetWidth() or 0) + 0.5)
    local h = math.floor((m:GetHeight() or 0) + 0.5)
    local cw = math.max(0, w - 2 * P.MEDAL_INSET)
    local ch = math.max(0, h - 2 * P.MEDAL_INSET)
    return string.format("%s %dx%d, crest %dx%d (%d%%), %s, %s", label, w, h, cw, ch, w > 0 and math.floor(cw / w * 100 + 0.5) or 0,
        m.masked and "masked" or "NOT MASKED", tostring(m.how or "none"))
end

function P.SizeMedal(c)
    local m = P.MEDAL[c.small and "small" or "large"]
    c.medal:SetSize(m.size, m.size)
    c.medal:ClearAllPoints()
    c.medal:SetPoint("BOTTOMRIGHT", c.frame, "BOTTOMRIGHT", m.off, -m.off)
end

function P.SetMedal(c, classFile)
    local how = P.PaintMedal(c.medal, classFile)
    if how then
        P.medalSeen = P.medalSeen or {}
        local line = P.MedalProof(c.small and "small" or "large", c.medal)
        if not P.medalSeen[line] then
            P.medalSeen[line] = true
            local all = {}
            for l in pairs(P.medalSeen) do all[#all + 1] = l end
            table.sort(all)
            if ns.SelfCheckNote then ns.SelfCheckNote("companion medals", table.concat(all, "; ")) end
        end
    end
end

P.fit = WF

P.MUTED_INK = "6b5236"
WF.INK = "2a1d15"
WF.RED = "8a2a1a"
WF.CRIMSON = "781717"
WF.TEAL = { 0.10, 0.42, 0.40 }
-- the second row above the cards (wall units from its top), and where the cards start
WF.ROW2 = { y = 4, h = 24 }
WF.TOP = 38
WF.SEARCH_MIN, WF.SEARCH_MAX = 110, 190
WF.FILTER_W = 112
-- the old cards' proportions (height over width) in the old window's wall
WF.RATIO = { LARGE = 1.07, SMALL = 0.72 }
WF.SMALL_MIN = 112

-- ---------------------------------------------------------
-- The foot (moved from UI_CompanionWall.lua, unchanged)
-- ---------------------------------------------------------
-- What the game really shows at the wall's foot, for the logout check:
-- each piece's box against the wall's bottom left corner, and whether any
-- two of them, or one and the foot line, lie over each other.
local lastFoot
function P.FootReport()
    local wl, wb = Num("GetLeft", wall) or 0, Num("GetBottom", wall) or 0
    local boxes, parts = {}, {}
    local function Box(name, o, w, h)
        if not o or (o.IsShown and not o:IsShown()) then return end
        local l, b = Num("GetLeft", o), Num("GetBottom", o)
        w, h = w or Num("GetWidth", o) or 0, h or Num("GetHeight", o) or 0
        if not l or not b then parts[#parts + 1] = name .. " not placed" return end
        local x = { name = name, l = l - wl, b = b - wb, r = l - wl + w, t = b - wb + h }
        boxes[#boxes + 1] = x
        parts[#parts + 1] = string.format("%s x %d-%d y %d-%d", name, x.l, x.r, x.b, x.t)
    end
    Box("add party", P.partyLink)
    Box("add one", P.addLink)
    Box("undo", P.undoLink)
    Box("page arrows", P.pager)
    local fs = UI.statusText
    local text = fs and fs.GetText and fs:GetText() or ""
    if fs and type(text) == "string" and text ~= "" and not UI.statusOnRoom then
        Box("foot line", fs, math.min(Num("GetStringWidth", fs) or 0, Num("GetWidth", fs) or 0), Num("GetStringHeight", fs))
    end
    local over = {}
    for i = 1, #boxes do
        for j = i + 1, #boxes do
            local a, c = boxes[i], boxes[j]
            if a.l < c.r - 0.5 and c.l < a.r - 0.5 and a.b < c.t - 0.5 and c.b < a.t - 0.5 then
                over[#over + 1] = a.name .. " over " .. c.name
            end
        end
    end
    local line = string.format("foot row %d px up (wall %dx%d, labels %s / %s); %s; %s",
        P.footY, Num("GetWidth", wall) or 0, Num("GetHeight", wall) or 0, tostring(P.partyLink.text), tostring(P.addLink.text),
        table.concat(parts, ", "), #over > 0 and ("OVERLAP: " .. table.concat(over, ", ")) or "nothing overlaps")
    P.footOverlaps = #over
    if line ~= lastFoot then
        lastFoot = line
        ns.Debug("ui", "companion wall foot: " .. line)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("companion wall foot", line) end
    end
    return line, #over
end

-- (the window's foot line changed: the foot row keeps clear of it)
local placing = false
UI.statusWatch[#UI.statusWatch + 1] = function()
    if placing or not P.view:IsVisible() then return end
    placing = true
    if P.PlaceFoot() then pcall(UI.RefreshPlayersTab) else pcall(P.FootReport) end
    placing = false
end
-- (the window places its foot line after a page is shown or resized: the
-- wall looks again on the next frame, below)
do
    local watch = UI.statusWatch[#UI.statusWatch]
    local function Soon() if C_Timer and C_Timer.After then C_Timer.After(0, watch) end end
    wall:HookScript("OnShow", Soon)
    wall:HookScript("OnSizeChanged", Soon)
end

-- ---------------------------------------------------------
-- Columns and rows on the book's page
-- ---------------------------------------------------------
local baseDims = P.Dims
function P.Dims(v)
    if not P.wallHost or v == "LIST" then return baseDims(v) end
    local W, H = Num("GetWidth", wall) or 512, Num("GetHeight", wall) or 675
    local room = H - P.TOP - P.BOTTOM
    local cols = 3
    if v == "SMALL" then cols = (W / 4 >= WF.SMALL_MIN) and 4 or 3 end
    local cellH = math.floor(W / cols * (WF.RATIO[v] or 1))
    local rows = math.max(1, math.floor(room / math.max(40, cellH)))
    return cols, rows
end

-- ---------------------------------------------------------
-- Who stands on the lent wall
-- ---------------------------------------------------------
WF.road = {}
local baseSorted = P.Sorted
function P.Sorted()
    if not P.wallHost then return baseSorted() end
    local C = UI.compPlace
    local tab = P.TabOf()
    local q = P.Trim(P.search:GetText() or ""):lower()
    local sorted, pinned = {}, 0
    if tab ~= "ROAD" then sorted, pinned = P.SortedBy(q, P.TabKeep()) end
    WF.road = {}
    if C and C.tab == "met" and tab ~= "PIN" then
        local ok, list = pcall(ns.NearFriends)
        for _, e in ipairs(ok and type(list) == "table" and list or {}) do
            local hit = q == "" or tostring(e.key):lower():find(q, 1, true) ~= nil
            if hit and not RetoldDB.players[e.key] and (tab ~= "ON" or (C.IsNear and C.IsNear(e.key))) then
                sorted[#sorted + 1] = e.key
                WF.road[e.key] = e
            end
        end
    end
    return sorted, pinned
end

-- What a face from the road looks like: as the runs saw them
local function RoadLook(key)
    local e = WF.road[key] or {}
    local seen = ns.LookFromRuns and ns.LookFromRuns(key) or {}
    local rec, bond = e.rec or {}, e.bond or {}
    return { race = seen.race, sex = seen.sex, classFile = seen.classFile or rec.classFile or bond.classFile }, e
end
local function RoadLine(e)
    if e.letter then return "A letter waits" end
    local zone = e.rec and e.rec.lastZone
    return (zone and zone ~= "") and ("Last met in " .. zone) or "Met on the road"
end
local function Near(key)
    local C = UI.compPlace
    return C and C.IsNear and C.IsNear(key) or false
end

function P.InkName(text, cf)
    local hex = cf and UI.ClassInk and UI.ClassInk(cf)
    return "|cff" .. (hex or WF.INK) .. tostring(text) .. "|r"
end

-- A face from the road on a portrait card: the ink drawing, never 3D
function P.FillRoadCell(c, key)
    local look, e = RoadLook(key)
    local s = c.fig
    c.key, c.near, c.road = key, Near(key) and true or nil, true
    F.ClearSlotModel(s)
    c.liveFor, c.liveUnit = nil, nil
    local rgb = F.ClassRGB(look)
    s.glow:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.55)
    local tex, unknown = ns.ShadowTexture(look.race, look.sex)
    local inkTop = F.SHADOW_TOP[tostring(tex):match("([%w_]+)%.png$") or ""] or F.SHADOW_TOP.unknown
    s.shadow:SetTexture(tex)
    F.InkFigure(s.shadow, unknown, true)
    P.InkCrop(s.shadow, inkTop)
    s.shadow:SetAlpha(1)
    s.shadow:Show()
    P.SetMedal(c, look.classFile)
    c.name:SetText(P.InkName(key, look.classFile))
    if c.small and (c.name:GetStringWidth() or 0) > (c.name:GetWidth() or 0) and (c.name:GetWidth() or 0) > 0 then
        c.name:SetText(P.InkName(key:match("^(%S+)") or key, look.classFile))
    end
    c.epithet:SetText("|cff" .. P.MUTED_INK .. RoadLine(e) .. "|r")
    c.tags:SetText("")
    c.tipTitle = "|cffffd100" .. key .. "|r"
    P.CellLook(c)
    c:Show()
end

-- ... and on a row of the List
function P.FillRoadRow(r, key, W, faceS)
    local look, e = RoadLook(key)
    r.key = key
    P.list.DrawFace(r, key, Near(key), look)
    r.name:SetText(P.InkName(key, look.classFile))
    r.epithet:SetText("|cff" .. P.MUTED_INK .. RoadLine(e) .. "|r")
    r.fact:SetText("")
    local textL = 24 + faceS + 8
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", textL, 6)
    r.name:SetWidth(math.max(60, W - 8 - textL - 14))
    r.epithet:ClearAllPoints()
    r.epithet:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1)
    r.epithet:SetWidth(math.max(60, W - 8 - textL - 14))
    r.tipTitle = "|cffffd100" .. key .. "|r"
    r:Look()
end

-- a click on a face from the road: their short card (right-click: Forget)
function P.RoadClick(owner, button)
    local C = UI.compPlace
    if not (C and P.wallHost and owner.key) then return end
    if button == "RightButton" then return C.ForgetMenu(owner, owner.key) end
    C.sel[C.tab] = owner.key
    P.pickedKey = owner.key
    C.DrawRight()
    WF.Relook()
    C.Note()
end

-- every card and row looks again (who is chosen changed)
function WF.Relook()
    for _, c in ipairs(P.cells) do if c:IsShown() then P.CellLook(c) end end
    for _, r in ipairs(P.list and P.list.rows or {}) do if r:IsShown() and r.Look then r:Look() end end
end

-- ---------------------------------------------------------
-- The cards in the book's ink and faces
-- ---------------------------------------------------------
function P.PaperCell(c, picked)
    local e = { 0.62, 0.52, 0.38, 0.95 }
    if c.near then e = { WF.TEAL[1], WF.TEAL[2], WF.TEAL[3], 1 }
    elseif picked then e = { 0.47, 0.09, 0.09, 1 }
    elseif c.over then e = { 0.55, 0.36, 0.16, 1 } end
    local tone = (picked and 0.84) or (c.over and 0.88) or 0.92
    UI.Skin(c.frame, "card", { bg = { tone, tone * 0.93, tone * 0.78, 0.92 }, edge = e })
end

function P.CellFonts(c, small)
    if P.wallHost then
        UI.BookFont(c.name, "label", small and 11 or 13)
        UI.BookFont(c.epithet, "italic", 13)
        UI.BookFont(c.tags, "body", 12)
    else
        c.epithet:SetFontObject("GameFontHighlightSmall")
        c.tags:SetFontObject("GameFontHighlightSmall")
    end
end

function P.InkRows()
    if not P.wallHost then return end
    for _, r in ipairs(P.list.rows) do
        if r:IsShown() then
            UI.BookFont(r.name, "label", 13)
            UI.BookFont(r.epithet, "italic", 13)
            UI.BookFont(r.fact, "body", 12)
            local d = r.key and RetoldDB.players[r.key]
            if d then
                r.name:SetText(P.InkName(r.key, ns.CompanionLook(r.key).classFile))
                r.epithet:SetText("|cff" .. P.MUTED_INK .. ns.StripColors(r.epithet:GetText() or "") .. "|r")
                r.fact:SetText("|cff" .. P.MUTED_INK .. ns.StripColors(r.fact:GetText() or "") .. "|r")
            end
        end
    end
end

-- ---------------------------------------------------------
-- The second row: made the first time the wall is lent
-- ---------------------------------------------------------
local function LinkFace(l, on, hex)
    if on then
        UI.BookFont(l.fs, "body", 15)
        l.hex = hex or WF.RED
    else
        l.fs:SetFontObject("GameFontHighlightSmall")
        l.hex = "ffd100"
    end
    l:SetLabel(l.text, l.hex)
end

function WF.Make()
    if WF.made then return end
    WF.made = true
    local TL = UI.tale
    -- the search line: an ink rule under the words, no grey box
    WF.searchRule = wall:CreateTexture(nil, "ARTWORK")
    WF.searchRule:SetTexture(UI.SOLID_TEX)
    WF.searchRule:SetVertexColor(0.42, 0.32, 0.21, 0.55)
    WF.searchRule:SetHeight(1)
    WF.searchRule:SetPoint("TOPLEFT", P.search, "BOTTOMLEFT", 0, 1)
    WF.searchRule:SetPoint("TOPRIGHT", P.search, "BOTTOMRIGHT", 0, 1)
    WF.searchRule:Hide()
    -- the sub-filter: one small parchment picker
    WF.filter = UI.PaperDropdown(wall, WF.FILTER_W, 22)
    WF.filter:Hide()
    ns.WatchFrame(WF.filter, "companions picker")
    -- Sort: words that open the sort list
    WF.sort = TL.WordLink(wall, 120, 22, "Sort", function(self)
        P.sortAnchor = self
        P.OpenSortMenu()
        P.sortAnchor = nil
    end)
    WF.sort.text:SetJustifyH("LEFT")
    WF.sort.text:ClearAllPoints()
    WF.sort.text:SetPoint("LEFT", WF.sort, "LEFT", 2, 0)
    WF.sort:Hide()
    if TL.WatchClick then TL.WatchClick(WF.sort, "companions sort") end
    -- the bars between Large | Small | List
    WF.bars = {}
    for i = 1, 2 do
        local b = wall:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        UI.BookFont(b, "body", 15)
        b:SetText("|cff" .. P.MUTED_INK .. "||" .. "|r")
        b:Hide()
        WF.bars[i] = b
    end
    -- the picker's list hides the 3D too
    if UI.PaperDropdown.OnToggle then
        UI.PaperDropdown.OnToggle(function(open)
            WF.CheckCover()
            if open and P.wallHost then
                WF.pickerTest = (P.cover ~= nil and WF.Shown3D() == 0) and "yes" or "no"
            end
        end)
    end
    for i = 1, 4 do
        local d = _G["StaticPopup" .. i]
        if d and d.HookScript then
            d:HookScript("OnShow", function() WF.CheckCover() end)
            d:HookScript("OnHide", function() WF.CheckCover() end)
        end
    end
    if UI.promptFrame and UI.promptFrame.HookScript then
        UI.promptFrame:HookScript("OnShow", function() WF.CheckCover() end)
        UI.promptFrame:HookScript("OnHide", function() WF.CheckCover() end)
    end
end

-- the addon's own menu ("RetoldMenu", UI_Menu.lua), read and never edited
do
    local menu = _G.RetoldMenu or UI.menu
    if menu and menu.HookScript then
        menu:HookScript("OnShow", function() WF.CheckCover() end)
        menu:HookScript("OnHide", function() WF.CheckCover() end)
    end
end

-- ---------------------------------------------------------
-- What lies over the wall
-- ---------------------------------------------------------
local function Up(fr) return fr and fr.IsShown and fr:IsShown() and true or false end
function WF.CoverWhy()
    if not P.wallHost then return nil end
    local PD = UI.PaperDropdown
    if PD and PD.IsOpen and PD.IsOpen() then return "the picker's list" end
    if Up(_G.RetoldMenu or UI.menu) then return "a menu" end
    local TL = UI.tale
    if TL and TL.drawerOpen then return "the map drawer" end
    for i = 1, 4 do if Up(_G["StaticPopup" .. i]) then return "a dialog" end end
    if Up(UI.promptFrame) then return "a dialog" end
    if P.mode == "EDIT" then return "the editor" end
    if P.mode == "IMPORT" then return "the import page" end
    if Up(_G.RetoldFigureFrame) then return "a figure window" end
    return nil
end

function WF.Shown3D()
    local n = 0
    for _, c in ipairs(P.cells) do if c:IsShown() and c.liveUnit then n = n + 1 end end
    return n
end

-- asked on show and whenever one of them opens or closes: the portraits
-- turn to ink under a cover, and ask for their figures again after
function WF.CheckCover()
    local why = WF.CoverWhy()
    if why == P.cover then return end
    P.cover = why
    if why then
        WF.hides = WF.hides + 1
        WF.hiddenFor = why
    end
    if P.wallHost and wall:IsShown() and P.KeepPinned then pcall(P.KeepPinned) end
    if ns.Debug then ns.Debug("ui", "companions wall: " .. (why and ("3D hidden for " .. why) or "3D back")) end
end

-- (a cover nobody tells about, a figure window, a drawer: looked for
-- four times a second while the wall is lent)
local coverWait = 0
wall:HookScript("OnUpdate", function(_, elapsed)
    if not P.wallHost then return end
    coverWait = coverWait + (elapsed or 0)
    if coverWait < 0.25 then return end
    coverWait = 0
    WF.CheckCover()
end)

-- ---------------------------------------------------------
-- Lending the wall to a page, and giving it back
-- ---------------------------------------------------------
local VIEW_ORDER = { "LARGE", "SMALL", "LIST" }
local function Dress(on)
    WF.Make()
    P.tabBar:SetShown(not on)
    if P.importTab and on then P.importTab:Hide() end
    P.countText:SetShown(not on)
    P.sortBtn:SetShown(not on)
    WF.sort:SetShown(on)
    WF.filter:SetShown(on)
    WF.searchRule:SetShown(on)
    -- the search line: the game's box put away on the book
    for _, k in ipairs({ "Left", "Middle", "Right" }) do
        local r = P.search[k] or _G["RetoldPSearch" .. k]
        if r and r.SetShown then r:SetShown(not on) end
    end
    if on then
        UI.BookFont(P.search, "body", 15)
        P.search:SetTextColor(0.12, 0.08, 0.05)
        UI.BookFont(P.searchHint, "italic", 15)
        P.searchHint:SetTextColor(0.42, 0.32, 0.21)
        UI.BookFont(P.emptyText, "italic", 15)
        UI.BookFont(P.pageText, "body", 14)
    else
        P.search:SetFontObject("ChatFontNormal")
        P.search:SetTextColor(1, 1, 1)
        P.searchHint:SetFontObject("GameFontDisableSmall")
        P.searchHint:SetTextColor(0.5, 0.5, 0.5)
        P.emptyText:SetFontObject("GameFontHighlight")
        P.pageText:SetFontObject("GameFontHighlightSmall")
    end
    for _, l in ipairs({ P.partyLink, P.addLink, P.undoLink }) do LinkFace(l, on) end
    for _, v in ipairs(VIEW_ORDER) do LinkFace(P.viewLinks[v], on, WF.INK) end
    for _, b in ipairs(WF.bars) do b:SetShown(on) end
    if not on then
        -- the view words back in the wall's top right corner
        local l = P.viewLinks
        l.LIST:ClearAllPoints()
        l.LIST:SetPoint("TOPRIGHT", -4, -28)
        l.SMALL:ClearAllPoints()
        l.SMALL:SetPoint("RIGHT", l.LIST, "LEFT", -10, 0)
        l.LARGE:ClearAllPoints()
        l.LARGE:SetPoint("RIGHT", l.SMALL, "LEFT", -10, 0)
        P.search:ClearAllPoints()
        P.search:SetPoint("TOPLEFT", 8, -26)
        P.search:SetHeight(20)
        P.sortBtn:ClearAllPoints()
        P.sortBtn:SetPoint("LEFT", P.search, "RIGHT", 6, 0)
        P.road.Hide()
    end
end

function P.HostWall(frame, base)
    if not frame then return end
    if P.wallHost ~= frame then
        P.wallHost = frame
        WF.oldTop = WF.oldTop or P.TOP
        P.TOP = WF.TOP
        wall:SetParent(frame)
        if base and UI.compPlace and UI.compPlace.Lift then UI.compPlace.Lift(wall, base) end
        Dress(true)
        if WF.hosted == nil then
            WF.hosted = true
            -- (a scroll on this screen is the warm ribbon, but only where
            -- nothing is 3D: the dossier and the editor's note)
            if UI.WarmScroll then
                pcall(UI.WarmScroll, P.page and P.page.scroll, { gap = 1, step = 32 })
                pcall(UI.WarmScroll, P.noteInput and P.noteInput.scroll, { gap = 4 })
            end
        end
        P.pageNo = 1
        P.filledPage = nil
    end
    wall:ClearAllPoints()
    wall:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    wall:SetSize(Num("GetWidth", frame) or 512, Num("GetHeight", frame) or 675)
    wall:Show()
    WF.CheckCover()
end

function P.ReleaseWall()
    if not P.wallHost then return end
    for _, c in ipairs(P.cells) do
        F.ClearSlotModel(c.fig)
        c.liveFor, c.liveUnit, c.road = nil, nil, nil
        c:Hide()
    end
    if P.list then P.list.Hide() end
    P.wallHost, P.pickedKey, P.cover = nil, nil, nil
    P.TOP = WF.oldTop or P.TOP
    wall:SetParent(P.view)
    if UI.compPlace and UI.compPlace.Lift and UI.compPlace.Base then UI.compPlace.Lift(wall, UI.compPlace.Base(P.view)) end
    Dress(false)
    wall:Show()
    P.filledPage = nil
    P.PlacePages()
end

-- ---------------------------------------------------------
-- The second row laid, each time the lent wall is drawn
-- ---------------------------------------------------------
local FILTER_WORD = { ALL = "All", PIN = "Pinned", ON = "Nearby", ROAD = "From the road" }
local SORT_SHORT = { TOGETHER = "Recent", NEW = "Newest", SEEN = "Last seen", BOOKS = "Most books", NAME = "A-Z", CLASS = "Class" }
WF.FILTER_WORD = FILTER_WORD

function WF.FilterItems()
    local C = UI.compPlace
    local keys = { "ALL", "PIN", "ON" }
    if C and C.tab == "met" then keys[#keys + 1] = "ROAD" end
    local items = {}
    for _, k in ipairs(keys) do items[#items + 1] = { key = k, text = FILTER_WORD[k] } end
    return items
end

local function W(fr, d) return math.ceil(Num("GetWidth", fr) or d or 40) end
-- (the reader's helper is loaded after this file: asked when used)
local function TL_Unbounded(fs)
    local TL = UI.tale
    if TL and TL.Unbounded then return TL.Unbounded(fs) end
    return Num("GetStringWidth", fs) or 40
end

function P.FitPlace(view, cols, rows, n, pages)
    local C = UI.compPlace
    Dress(true)
    P.road.Hide()
    P.tabBar:Hide()
    P.countText:Hide()
    local y, h = WF.ROW2.y, WF.ROW2.h
    local Wd = W(wall, 512)
    WF.rowsY = {}
    -- the filter's words, then the choices it offers here
    WF.filter:SetItems(WF.FilterItems(), P.TabOf(), function(key)
        P.SetTab(key)
        if C and C.Refresh then C.Refresh() end
    end)
    -- the view words, right to left: List | Small | Large
    local l = P.viewLinks
    local cur = P.ViewOf()
    for _, v in ipairs(VIEW_ORDER) do
        local b = l[v]
        b:SetLabel(P.VIEW[v].word, v == cur and WF.CRIMSON or WF.INK)
    end
    l.LIST:ClearAllPoints()
    l.LIST:SetPoint("TOPRIGHT", wall, "TOPRIGHT", -6, -(y + 4))
    WF.bars[2]:ClearAllPoints()
    WF.bars[2]:SetPoint("RIGHT", l.LIST, "LEFT", -5, 0)
    l.SMALL:ClearAllPoints()
    l.SMALL:SetPoint("RIGHT", WF.bars[2], "LEFT", -5, 0)
    WF.bars[1]:ClearAllPoints()
    WF.bars[1]:SetPoint("RIGHT", l.SMALL, "LEFT", -5, 0)
    l.LARGE:ClearAllPoints()
    l.LARGE:SetPoint("RIGHT", WF.bars[1], "LEFT", -5, 0)
    local viewsW = W(l.LARGE) + W(l.SMALL) + W(l.LIST) + 2 * (W(WF.bars[1], 4) + 10) + 6
    -- Sort: its word, or the short one when the row is tight
    local mode = P.SortOf()
    local long = "Sort: " .. (SORT_SHORT[mode] or mode)
    WF.sort.SetLabel(long)
    local sortW = math.floor(TL_Unbounded(WF.sort.text) + 10)
    local fixed = 8 + 8 + WF.FILTER_W + 10 + 12 + viewsW
    local searchW = Wd - fixed - sortW
    WF.sortShort = false
    if searchW < WF.SEARCH_MIN then
        WF.sort.SetLabel("Sort")
        sortW = math.floor(TL_Unbounded(WF.sort.text) + 10)
        searchW = Wd - fixed - sortW
        WF.sortShort = true
    end
    WF.fits = searchW >= WF.SEARCH_MIN
    searchW = math.max(WF.SEARCH_MIN, math.min(WF.SEARCH_MAX, searchW))
    P.search:ClearAllPoints()
    P.search:SetPoint("TOPLEFT", wall, "TOPLEFT", 8, -(y + 2))
    P.search:SetSize(searchW, h - 4)
    WF.filter:ClearAllPoints()
    WF.filter:SetPoint("LEFT", P.search, "RIGHT", 8, 0)
    WF.sort:SetWidth(sortW)
    WF.sort:ClearAllPoints()
    WF.sort:SetPoint("LEFT", WF.filter, "RIGHT", 10, 0)
    WF.sort:Show()
    -- (the search works on every filter here, the road's faces too)
    P.search:Show()
    if P.searchHint then P.searchHint:SetShown((P.search:GetText() or "") == "" and not P.search:HasFocus()) end
    for _, v in ipairs(VIEW_ORDER) do l[v]:Show() end
    for _, fr in ipairs({ P.search, WF.filter, WF.sort, l.LARGE, l.SMALL, l.LIST }) do WF.rowsY[fr] = y end
    -- the foot and the empty line in ink
    P.pageText:SetText("|cff" .. P.MUTED_INK .. ns.StripColors(P.pageText:GetText() or "") .. "|r")
    if P.emptyText:IsShown() then
        P.emptyText:SetText("|cff" .. P.MUTED_INK .. ns.StripColors(P.emptyText:GetText() or "") .. "|r")
    end
    for _, k in ipairs({ P.partyLink, P.addLink, P.undoLink }) do k:SetLabel(k.text, WF.RED) end
    WF.last = { view = view, cols = cols, rows = rows, n = n, pages = pages }
end

-- How many rows of controls stand above the first card, counted from what
-- shows: the place's tab words (row 1, on the head strip), the wall's own
-- tab bar and tool row (old layout) and the lent wall's second row
function WF.HeaderRows(headShown)
    local ys = {}
    local n = 0
    local function Add(y) if not ys[y] then ys[y] = true n = n + 1 end end
    if headShown then Add("head") end
    if P.tabBar:IsShown() then Add("tabs") end
    if P.sortBtn:IsShown() or P.countText:IsShown() then Add("tools") end
    for fr, y in pairs(WF.rowsY) do if fr:IsShown() then Add(y) end end
    return n
end
