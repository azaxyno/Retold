local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- ADVENTURES (1.4 window, Build 3): the walnut bookcase of the old
-- Library, laid into the window under the Adventures tab, edge to edge.
-- It is the old close-up shelf itself (UI_Shelf*.lua: its boards, covers,
-- bookends, piles, contents slip, rails, brass bar, drag and drop and
-- menus), mounted on this place's host without its red ribbon, its own
-- brass x and the dimmed room behind it. Over the boards, when asked, a
-- parchment sheet with two pages: the Unfinished Books (the drafts rows
-- and a run's own page, UI_AdvDrafts.lua) or the List view of the shelf.
--   UI_AdvPlace.lua   this file: the host, the sheet, the door, the proof
--   UI_AdvDrafts.lua  the rows (drafts and the List view) and the run page
--   UI.OpenAdventuresPlace(filterKey)  the door; filterKey:
--       all | dungeon | raid | party | world  the foot rail's Show
--       drafts                                the Unfinished Books tab
--       gifts                                 the Gifts tab
-- The view (Shelf or List) is the `adventuresView` setting.
-- =========================================================
local P = {}
UI.advPlace = P
local SP = UI.spread
local S = UI.shelf
local C = S.close
local N, Text = TL.N, TL.Text

P.KEY = "adventures"
-- the sheet and its two pages, in the book's canvas units (the window
-- keeps 1.6 to 1, so they always lie between the rails)
P.SHEET = { x = 64, y = 72, w = 1184, h = 696 }
P.BODY = { y = 104, h = 648 }
P.BACK = { x = TL.LEFT.x, y = 76, w = 200, h = 26 }
P.ALPHA = "d9702e"
P.SHOWS = { all = "ALL", dungeon = "DUNGEON", raid = "RAID", party = "PARTY", world = "WORLD" }
P.ALIAS = { dungeons = "dungeon", raids = "raid", unbound = "drafts", waiting = "drafts", gift = "gifts" }
P.EMPTY = {
    drafts = "Nothing waits to be written.",
    list = "No books on this shelf yet.",
    search = "No book matches.",
}
P.drafts = false

-- ---------------------------------------------------------
-- The place: the flat host the bookcase covers, and a canvas over it
-- ---------------------------------------------------------
local host = SP.HostFlat(P.KEY)
P.host = host

local canvas = CreateFrame("Frame", nil, host)
canvas:SetSize(SP.UNITS.w, SP.UNITS.h)
canvas:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
pcall(canvas.SetFrameLevel, canvas, (host:GetFrameLevel() or 0) + 40)
canvas:Hide()
P.canvas = canvas

function P.Scale()
    local w = N(host:GetWidth())
    if w > 0 then pcall(canvas.SetScale, canvas, w / SP.UNITS.w) end
end

-- a frame of the sheet in canvas units (x, y from the top left)
function P.Frame(parent, x, y, w, h, name)
    local fr = CreateFrame("Frame", nil, parent or canvas)
    fr:SetPoint("TOPLEFT", canvas, "TOPLEFT", x, -y)
    fr:SetSize(w, h)
    if name then ns.WatchFrame(fr, name) end
    return fr
end

-- the parchment sheet: paper, a one-pixel sepia edge, a soft shadow; it
-- takes the mouse so nothing reaches the boards under it
local sheet = P.Frame(canvas, P.SHEET.x, P.SHEET.y, P.SHEET.w, P.SHEET.h, "adventures sheet")
sheet.shadow = sheet:CreateTexture(nil, "BACKGROUND", nil, 0)
sheet.shadow:SetTexture(UI.SOLID_TEX)
sheet.shadow:SetVertexColor(0, 0, 0, 0.45)
sheet.shadow:SetPoint("TOPLEFT", sheet, "TOPLEFT", 4, -6)
sheet.shadow:SetPoint("BOTTOMRIGHT", sheet, "BOTTOMRIGHT", 6, -8)
sheet.fill = sheet:CreateTexture(nil, "BACKGROUND", nil, 1)
sheet.fill:SetTexture(UI.SOLID_TEX)
sheet.fill:SetVertexColor(0.90, 0.82, 0.68, 1)          -- #e6d2ad
sheet.fill:SetAllPoints(sheet)
sheet.fold = sheet:CreateTexture(nil, "BACKGROUND", nil, 2)
sheet.fold:SetTexture(UI.SOLID_TEX)
sheet.fold:SetVertexColor(0.62, 0.52, 0.38, 0.45)
sheet.fold:SetWidth(1)
sheet.fold:SetPoint("TOP", sheet, "TOPLEFT", SP.UNITS.w / 2 - P.SHEET.x, -18)
sheet.fold:SetPoint("BOTTOM", sheet, "BOTTOMLEFT", SP.UNITS.w / 2 - P.SHEET.x, 18)
sheet.edge = {}
for k = 1, 4 do
    local t = sheet:CreateTexture(nil, "BORDER")
    t:SetTexture(UI.SOLID_TEX)
    t:SetVertexColor(0.62, 0.52, 0.38, 0.95)            -- #9e8462
    sheet.edge[k] = t
end
sheet.edge[1]:SetPoint("TOPLEFT") sheet.edge[1]:SetPoint("TOPRIGHT") sheet.edge[1]:SetHeight(1)
sheet.edge[2]:SetPoint("BOTTOMLEFT") sheet.edge[2]:SetPoint("BOTTOMRIGHT") sheet.edge[2]:SetHeight(1)
sheet.edge[3]:SetPoint("TOPLEFT") sheet.edge[3]:SetPoint("BOTTOMLEFT") sheet.edge[3]:SetWidth(1)
sheet.edge[4]:SetPoint("TOPRIGHT") sheet.edge[4]:SetPoint("BOTTOMRIGHT") sheet.edge[4]:SetWidth(1)
if sheet.EnableMouse then sheet:EnableMouse(true) end
P.sheet = sheet

-- the two pages on the sheet (the rows and the run's page lie in them)
P.pageL = P.Frame(canvas, TL.LEFT.x, P.BODY.y, TL.LEFT.w, P.BODY.h, "adventures left page")
P.pageR = P.Frame(canvas, TL.RIGHT.x, P.BODY.y, TL.RIGHT.w, P.BODY.h, "adventures right page")
for _, pg in ipairs({ P.pageL, P.pageR }) do
    pcall(pg.SetFrameLevel, pg, (sheet:GetFrameLevel() or 0) + 2)
end

-- the way back to the boards, at the sheet's top left
P.back = TL.WordLink(canvas, P.BACK.w, P.BACK.h, "<- Library", function() P.LeaveSheet() end)
P.back:SetPoint("TOPLEFT", canvas, "TOPLEFT", P.BACK.x, -P.BACK.y)
pcall(P.back.SetFrameLevel, P.back, (sheet:GetFrameLevel() or 0) + 3)
P.back:Hide()
TL.WatchClick(P.back, "adventures back to the shelf")

-- the quiet line of an empty sheet, on the left page
local empty = Text(P.pageL, "italic", 15, "CENTER")
empty:SetPoint("TOP", P.pageL, "TOP", 0, -60)
empty:SetWidth(TL.LEFT.w - 80)
empty:SetTextColor(0.42, 0.32, 0.21)
empty:Hide()
P.empty = empty
function P.Empty(key)
    if not key then empty:Hide() P.emptyKey = nil return end
    TL.Font(empty, "italic", 15)
    empty:SetText(P.EMPTY[key] or P.EMPTY.list)
    empty:Show()
    P.emptyKey = key
end

-- ---------------------------------------------------------
-- What shows
-- ---------------------------------------------------------
function P.View()
    return ns.Get("adventuresView") == "LIST" and "list" or "shelf"
end

-- The books of the List view: the shelf's own, in its arrangement (a book
-- that stands under two friends is listed once)
-- (Round B1) each group opens with its compact head ({ head = "THIS WEEK" },
-- a place, a person), following Arrange By; My own order has none, and a
-- head with no book left under it is not written
function P.ListBooks()
    local out, seen = {}, {}
    local D = UI.advDrafts
    for _, g in ipairs(C.groups or {}) do
        local fresh = {}
        for _, st in ipairs(g.items or {}) do
            if st.id and not seen[st.id] then seen[st.id] = true fresh[#fresh + 1] = st end
        end
        if #fresh > 0 then
            local head = D and D.HeadWord and D.HeadWord(g, C.mode) or nil
            if head and not C.find then out[#out + 1] = { head = head } end
            for _, st in ipairs(fresh) do out[#out + 1] = st end
        end
    end
    return out
end

-- the books alone (no heads)
function P.ListOnly(list)
    local out = {}
    for _, e in ipairs(list or {}) do if not e.head then out[#out + 1] = e end end
    return out
end

-- The bookcase has laid itself out (every C.Refresh ends here): the sheet
-- follows, then the proof
local function Laid(shown, M)
    if not (C.in14 and host:IsShown()) then return end
    local D = UI.advDrafts
    P.mode = P.drafts and "drafts" or P.View()
    if P.mode == "shelf" then
        canvas:Hide()
        if D then D.Hide() D.HideBooks() end
        P.back:Hide()
        P.Empty(nil)
    else
        P.Scale()
        canvas:Show()
        if P.mode == "drafts" then
            if D then D.HideBooks() end
            local seen = D and D.Draw() or { writing = 0, notBound = 0 }
            P.back:Show()
            -- (Round B1: Days on your own alone fills the page; no "nothing waits" over it)
            P.Empty((seen.writing + seen.notBound + (seen.solo or 0)) == 0 and "drafts" or nil)
        else
            if D then D.Hide() end
            P.back:Hide()
            local books = P.ListBooks()
            if D then P.listPage = D.DrawBooks(books, P.listPage, C.unread) end
            P.Empty(#P.ListOnly(books) == 0 and (C.find and "search" or "list") or nil)
        end
    end
    P.Seen()
end
C.OnLaid = Laid

function P.Draw()
    if not host:IsShown() then return false end
    C.Mount(host)
    if P.drafts then C.shelfId = "waiting" elseif C.shelfId == "waiting" then C.shelfId = "tales" end
    if not C.frame:IsShown() then C.frame:Show() end
    C.Refresh()
    return true
end
P.Lay = P.Draw

-- A door key: a Show of the foot rail, a tab, or the Unfinished Books
function P.SetFilter(key)
    key = P.ALIAS[key] or key
    if key == "drafts" then
        P.drafts = true
    elseif key == "gifts" then
        P.drafts = false
        C.shelfId, C.open, C.page = "gifts", nil, 1
    else
        P.drafts = false
        if not P.SHOWS[key] then key = "all" end
        C.show = P.SHOWS[key]
        C.page, C.open = 1, nil
    end
    P.filter = key
    P.Draw()
    ns.Debug("ui", "adventures filter " .. tostring(key))
    return key
end

-- The sheet put away: back to the boards of Finished Tales
function P.LeaveSheet()
    local D = UI.advDrafts
    if D and D.PageOpen and D.PageOpen() then D.Close() end
    P.drafts = false
    C.shelfId, C.open, C.page = "tales", nil, 1
    P.Draw()
    return true
end

-- the bookcase's tabs: Unfinished Books opens the sheet, any other shelf
-- the boards
C.onRuns = function() P.SetFilter("drafts") end
C.onShelf = function(id)
    if not C.in14 then return false end
    P.drafts = false
    C.shelfId, C.open, C.page = id, nil, 1
    P.Draw()
    return true
end

-- ---------------------------------------------------------
-- The door
-- ---------------------------------------------------------
function UI.OpenAdventuresPlace(filterKey)
    if UI.HideTooltip then UI.HideTooltip() end
    if not SP.Open(P.KEY) then return false end
    C.Mount(host)
    C.shelfId = C.shelfId or "tales"
    -- (a shelf deleted since stands back to Finished Tales)
    if C.shelfId ~= "gifts" and C.shelfId ~= "waiting" and not (ns.FindShelf and ns.FindShelf(C.shelfId)) then C.shelfId = "tales" end
    if filterKey ~= nil then
        P.SetFilter(filterKey)
    else
        P.Draw()
    end
    if UI.rail and UI.rail.Refresh then pcall(UI.rail.Refresh) end
    ns.Notify("placeShown", "adventures")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("place shown", "adventures") end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() if host:IsVisible() then P.Seen(true) end end)
    end
    return true
end

function P.IsShown() return host:IsShown() end

-- the window's brass close and Escape: the search first, then the run's
-- page, then back to the study (the spread's own last step)
function P.BackStep()
    if not host:IsShown() then return false end
    if C.find or (C.box and (C.box:GetText() or "") ~= "") then C.ClearFind() return true end
    local D = UI.advDrafts
    if D and D.PageOpen and D.PageOpen() then D.Close() return true end
    return false
end
SP.OnBack(P.BackStep)
UI.OnEscape(P.BackStep)

-- the lists change under the place: it is drawn again
local function Again()
    if host:IsShown() then P.Draw() end
end
for _, sig in ipairs({ "runChanged", "storyAdded", "storyDeleted", "shelfChanged", "talesChanged", "shareReceived" }) do
    ns.Listen(sig, Again)
end
ns.Listen("setting", function(key)
    if key == "adventuresView" then
        P.listPage = 1
        Again()
    end
end)
-- (back from a tale opened here: the shelf stands where it was)
host:HookScript("OnShow", function() if P.drawnOnce then Again() end end)
host:HookScript("OnHide", function()
    if UI.HideTooltip then UI.HideTooltip() end
    if C.box and C.box.ClearFocus then C.box:ClearFocus() end
end)

-- a new size of the window: the boards are laid again, the books keep
-- their size and their order (My own order is measured: the ids before
-- and after must be the same, and no book's place is written)
local function OrderIds()
    local out = {}
    for _, st in ipairs(C.items or {}) do out[#out + 1] = tostring(st.id) end
    return table.concat(out, ",")
end
local function PosOf()
    local out = {}
    for _, st in ipairs(C.items or {}) do out[#out + 1] = tostring(st.shelfPos) end
    return table.concat(out, ",")
end
function P.Resized()
    if not host:IsShown() then return false end
    local manual = C.mode == "MANUAL" and C.what == "stories"
    local before, pos = OrderIds(), PosOf()
    P.Draw()
    if manual then
        P.orderKept = (OrderIds() == before and PosOf() == pos) and "yes" or "no"
    end
    return true
end
host:HookScript("OnSizeChanged", function() P.Resized() end)

-- (1.4) the tale's "<- Library" comes back here, on the same shelf and
-- the same boards
function TL.ToAdventures()
    TL.Leave()
    return UI.OpenAdventuresPlace()
end

-- ---------------------------------------------------------
-- The top rail fits? (self-check "adventures head")
-- ---------------------------------------------------------
function P.HeadFits()
    local fits = C.railFits ~= false
    return fits, fits, fits
end

function P.HeadSeen()
    local fits = P.HeadFits()
    local line = string.format("top rail ends %d of %d px, %d shelves folded, select %s, search %s; fits %s",
        math.floor(N(C.railEnd) + 0.5), math.floor(N(host:GetWidth()) + 0.5), #(C.foldedShelves or {}),
        C.selBtn:IsShown() and "shown" or "none", C.box:IsShown() and "shown" or "hidden", fits and "yes" or "no")
    P.headLine = line
    if ns.SelfCheckNote then ns.SelfCheckNote("adventures head", line) end
    return line
end

-- ---------------------------------------------------------
-- What the game really drew (self-check "adventures place")
-- ---------------------------------------------------------
local function Px(fr, w)
    local es = fr and fr.GetEffectiveScale and fr:GetEffectiveScale() or 1
    return math.floor(N(w) * N(es) + 0.5)
end

function P.Facts()
    local B = UI.storyBook
    local drawn, titled, leathers, nl = 0, 0, {}, 0
    for _, t in ipairs(C.tiles or {}) do
        if t:IsShown() and t.st then
            drawn = drawn + 1
            -- (Round B1: the title stands on the leather)
            if t.title:IsShown() and (t.title:GetText() or "") ~= "" then titled = titled + 1 end
            local file = UI.BookCover(B.SpineOf(t.st).color).file
            if not leathers[file] then leathers[file] = true nl = nl + 1 end
        end
    end
    local W, H = UI.frame and UI.frame:GetWidth() or host:GetWidth(), UI.frame and UI.frame:GetHeight() or host:GetHeight()
    local fr = UI.frame or host
    return {
        drawn = drawn, titled = titled, per = C.M and C.M.per or 0, leathers = nl,
        w = Px(fr, W), h = Px(fr, H),
        picker = C.drops and C.drops.show and C.drops.show.way or (UI.PaperDropdown and UI.PaperDropdown.Way()) or "ink",
        world = C.worldShown and true or false,
        slip = C.index and C.index:IsShown() and true or false,
        gap = C.M and C.M.capGap and math.floor(C.M.capGap + 0.5) or 0,
        fits = C.railFits ~= false, folded = #(C.foldedShelves or {}),
        -- (Round B1) stacks, titles on leather, the When divider, the lips
        sf = C.StackFacts and C.StackFacts() or {},
        winW = math.floor(N(W) + 0.5), winH = math.floor(N(H) + 0.5),
    }
end

function P.Seen(late)
    P.drawnOnce = true
    if not C.in14 then return nil end
    local f = P.Facts()
    local view = P.View()
    local sf = f.sf or {}
    local line = string.format("bookcase, %d books drawn, %d with a title on the leather, %d per board, window %d x %d px, picker %s, view %s (saved), World filter shown %s, quick-jump slip shown %s, own order kept on resize %s, leathers %d on %d books, top rail fits %s (%d shelves folded)",
        f.drawn, f.titled, f.per, f.w, f.h, tostring(f.picker), view, f.world and "yes" or "no", f.slip and "yes" or "no",
        P.orderKept or "not asked", f.leathers, f.drawn, f.fits and "yes" or "no", f.folded)
    -- (Round B1) what the bookcase really shows now
    line = line .. string.format("; arranged %s, stacks in view %d, titles on leather: %d whole, %d cut, %d bare, at %d x %d; When divider %s; lip shades %d",
        tostring(C.mode), sf.stacks or 0, sf.whole or 0, sf.cut or 0, sf.bare or 0, f.winW or 0, f.winH or 0,
        sf.when and (sf.when .. " units wide, label air " .. tostring(sf.whenAir) .. " px") or "none", sf.lips or 0)
    if P.mode == "drafts" then
        local d = UI.advDrafts and UI.advDrafts.seen or {}
        line = line .. string.format("; unfinished books sheet: %d recording, %d not bound, %d days on your own (%s), page %s",
            (d.live or 0) + (d.waiting or 0), d.notBound or 0, d.solo or 0, d.soloOpen and "open" or "closed", tostring(d.page or "none"))
    elseif P.mode == "list" then
        local l = UI.advDrafts and UI.advDrafts.listSeen or {}
        line = line .. string.format("; list sheet: %d rows, page %d of %d, %d heads, %d pictures, %d kind words, %d alpha tags, %d new tags",
            l.rows or 0, l.page or 1, l.pages or 1, l.heads or 0, l.icons or 0, l.kinds or 0, l.alphas or 0, l.news or 0)
    end
    if late and ns.SelfCheckNote then
        -- (the markers' face, Neon's font wall: the bookends in the book's face)
        ns.SelfCheckNote("adventures markers", "kicker label (Cinzel), name " .. tostring(C.markerFace or "none"))
    end
    P.seenLine = line
    if line ~= P.saidLine then
        P.saidLine = line
        ns.Debug("ui", "adventures place: " .. line)
    end
    if ns.SelfCheckNote then
        ns.SelfCheckNote("adventures place", line)
        ns.SelfCheckNote("adventures captions", "caption gap " .. f.gap .. " units")
    end
    P.HeadSeen()
    return line
end
