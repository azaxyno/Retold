local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE COMPANIONS WALL (0.8.0, part 7): the register opens a wall of
-- portraits. 1.0: three views (the `companionView` setting): big
-- portraits six to a page, small ones sixteen to a page, or a list of
-- twelve rows (UI_CompanionList.lua); a sort menu that opens on Newest;
-- and pinned favourites above everyone else. A portrait is the companion as they are while
-- they stand near you (kept pinned, see KeepPinned), else the ink drawing
-- of their race, with their class
-- crest on a medallion, their epithet and their tags as colored words. A
-- teal frame says they are near you now.
-- A click lays their page beside the wall: how you met (in sentences),
-- your note, the books they are in, Edit and Include. Under the wall:
-- "Add the whole party" and "Add someone". The editor itself is in
-- UI_Companions.lua.
-- =========================================================
local P, F, T = UI.companions, UI.figures, UI.ROOM_THEME
local wall, side = P.wall, P.side
wall:HookScript("OnShow", function() if P.cells then UI.motion.FillIn(P.cells, "companion wall fills") end end)
-- 1.0: the views. cols x rows portraits a page, or rows of a list
local VIEWS = { "LARGE", "SMALL", "LIST" }
local VIEW = {
    LARGE = { cols = 3, rows = 2, word = "Large", tip = "Big portraits, six a page." },
    SMALL = { cols = 4, rows = 4, word = "Small", tip = "Small portraits, sixteen a page." },
    LIST = { rows = 12, word = "List", tip = "A list, twelve a page: their face, name and the books you share." },
}
P.VIEW = VIEW
local function ViewOf() local v = ns.Get("companionView") return VIEW[v] and v or "SMALL" end
local function PerPage(v) local d = VIEW[v] return (d.cols or 1) * d.rows end
P.ViewOf, P.PerPage = ViewOf, PerPage
-- 1.0: the sorts. The wall always opens on Newest (who you met last);
-- another pick lasts until the Journal closes.
local SORTS = { "NEW", "SEEN", "BOOKS", "NAME", "CLASS" }
local SORT_LABEL = { NEW = "Newest", SEEN = "Last seen", BOOKS = "Most books together", NAME = "A-Z", CLASS = "Class" }
local SORT_SHORT = { NEW = "Newest", SEEN = "Last seen", BOOKS = "Most books", NAME = "A-Z", CLASS = "Class" }
P.SORTS, P.SORT_LABEL = SORTS, SORT_LABEL
local function SortOf() local m = ns.state.companionSort return SORT_LABEL[m] and m or "NEW" end
P.SortOf = SortOf
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
P.PIN_TEX = "Interface\\AddOns\\Retold\\Media\\Book\\pin.png"
local TEAL = { 0.25, 0.85, 0.80 }

P.cells, P.pageNo, P.bookLinks = {}, 1, {}

-- ---------------------------------------------------------
-- Above the wall: search and sort. Under it: the arrows and two links.
-- ---------------------------------------------------------
P.search = CreateFrame("EditBox", "RetoldPSearch", wall, "InputBoxTemplate")
P.search:SetSize(130, 20)
P.search:SetPoint("TOPLEFT", 8, -2)
P.search:SetAutoFocus(false)
P.search:SetMaxLetters(40)
P.searchHint = P.search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
P.searchHint:SetPoint("LEFT", 2, 0)
P.searchHint:SetText("Search")

P.sortBtn = UI.CreateSleekButton(wall, 80, 20, "Newest", "tool")
P.sortBtn:SetPoint("LEFT", P.search, "RIGHT", 6, 0)
P.sortBtn.tipTitle = "|cffffd100Sort|r"
P.sortBtn.tipText = "Newest (who you met last), Last seen, Most books together, A-Z or Class. Pinned companions stay on top."

P.countText = wall:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")

P.emptyText = wall:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
P.emptyText:SetPoint("CENTER", 0, 20)
P.emptyText:SetWidth(320)
P.emptyText:SetJustifyH("CENTER")
P.emptyText:Hide()

-- A line of gold words that is clicked
local function Link(parent, text, onClick, tipTitle, tipText)
    local b = CreateFrame("Button", nil, parent)
    b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.fs:SetPoint("LEFT", 0, 0)
    b.fs:SetWordWrap(false)
    function b:SetLabel(str, hex)
        self.text, self.hex = str, hex or self.hex or "ffd100"
        self.fs:SetText("|cff" .. self.hex .. str .. "|r")
        self:SetSize(math.max(20, math.ceil((self.fs:GetStringWidth() or 60) + 2)), 16)
    end
    b:SetLabel(text)
    b:SetScript("OnEnter", function(self)
        self.fs:SetAlpha(0.75)
        if tipTitle then UI.Tooltip(self, "|cffffd100" .. tipTitle .. "|r", tipText) end
    end)
    b:SetScript("OnLeave", function(self) self.fs:SetAlpha(1) UI.HideTooltip() end)
    b:SetScript("OnClick", onClick)
    return b
end
P.Link = Link

-- 1.0: the three view words in the wall's top right corner
P.viewLinks = {}
for i = #VIEWS, 1, -1 do
    local v = VIEWS[i]
    local b = Link(wall, VIEW[v].word, function()
        ns.Set("companionView", v)
    end, VIEW[v].word, VIEW[v].tip)
    b.view = v
    if i == #VIEWS then b:SetPoint("TOPRIGHT", -4, -4)
    else b:SetPoint("RIGHT", P.viewLinks[VIEWS[i + 1]], "LEFT", -10, 0) end
    P.viewLinks[v] = b
end
P.countText:SetPoint("RIGHT", P.viewLinks[VIEWS[1]], "LEFT", -12, 0)
function P.SyncViewLinks()
    local cur = ViewOf()
    for v, b in pairs(P.viewLinks) do b:SetLabel(VIEW[v].word, v == cur and "ffd100" or "a08c6c") end
end

-- 1.0: Undo, for a short while after a companion is removed. It takes the
-- foot's place (seen in game: in the top line it ran over the sort
-- button), the foot's links step aside while it shows, and it fades.
local function UndoDone()
    P.lastRemoved = nil
    P.undoLink:Hide()
    for _, l in ipairs({ P.mineLink, P.partyLink, P.addLink }) do if l then l:Show() end end
end
P.undoLink = Link(wall, "Undo", function()
    local r = P.lastRemoved
    UndoDone()
    if r and ns.RestoreCompanion(r.key, r.entry) then
        UI.OpenCompanion(r.key)
        UI.SetStatus("Put back " .. r.key, "good")
    end
end, "Undo", "Puts them back on your wall, as they were.")
P.undoLink:SetPoint("BOTTOMLEFT", 8, 4)
P.undoLink:Hide()
P.undoFade = P.undoLink:CreateAnimationGroup()
do
    local a = P.undoFade:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0)
    a:SetDuration(1.5)
    if P.undoFade.SetToFinalAlpha then P.undoFade:SetToFinalAlpha(true) end
end
ns.WatchAnim(P.undoFade, "companion undo fade")
local undoTurn = 0
function P.ShowUndo(key)
    P.undoLink:SetLabel("Removed " .. key .. ". Undo")
    for _, l in ipairs({ P.mineLink, P.partyLink, P.addLink }) do if l then l:Hide() end end
    P.undoFade:Stop()
    P.undoLink:SetAlpha(1)
    P.undoLink:Show()
    undoTurn = undoTurn + 1
    local mine = undoTurn
    if not (C_Timer and C_Timer.After) then return end
    -- shown 8 seconds, then it fades away
    C_Timer.After(8, function() if mine == undoTurn and P.undoLink:IsShown() then P.undoFade:Play() end end)
    C_Timer.After(9.5, function()
        if mine ~= undoTurn or not P.undoLink:IsShown() then return end
        UndoDone()
        P.undoLink:SetAlpha(1)
        if P.view:IsVisible() then UI.RefreshPlayersTab() end
    end)
end

-- Fits the Search box, Sort button, count and view links on the top line
-- even when the ledger is narrowed (for example beside the first-visit Guide)
function P.LayoutWallHeader()
    local wallW = wall:GetWidth() or 0
    if wallW < 200 then return end
    local viewsW = 4
    for _, v in ipairs(VIEWS) do
        local bw = P.viewLinks[v] and P.viewLinks[v]:GetWidth() or 0
        viewsW = viewsW + (bw > 0 and bw or 32) + 10
    end
    local avail = math.max(120, wallW - viewsW - 14)
    local natSort = math.max(56, math.ceil(((P.sortBtn.label and P.sortBtn.label:GetStringWidth()) or 60) + 20))
    local sortW = math.min(natSort, math.max(58, math.floor(avail * 0.34)))
    local searchW = math.max(58, math.min(130, avail - sortW - 34))
    P.search:SetWidth(searchW)
    P.sortBtn:SetWidth(sortW)
    P.emptyText:SetWidth(math.max(120, wallW - 24))
    if P._lastShownCount ~= nil then
        P.ShowCount(P._lastShownCount, P._lastTotalCount)
    end
end

-- How many companions you have, always shown when it fits (the author, 1.0):
-- "12 companions", "3 of 12" while a search narrows the wall, the bare number
-- on a tighter bar, or hidden if even that would collide with Sort or views
function P.ShowCount(shown, total)
    P._lastShownCount, P._lastTotalCount = shown, total
    local long = (shown == total) and (total .. (total == 1 and " companion" or " companions")) or (shown .. " of " .. total)
    P.countText:SetText("|cff8f7f68" .. long .. "|r")
    local wallW = wall:GetWidth() or 0
    if wallW < 200 then
        P.countText:Show()
        return
    end
    local viewsW = 4
    for _, v in ipairs(VIEWS) do
        local bw = P.viewLinks[v] and P.viewLinks[v]:GetWidth() or 0
        viewsW = viewsW + (bw > 0 and bw or 32) + 10
    end
    local leftUsed = 8 + (P.search:GetWidth() or 130) + 6 + (P.sortBtn:GetWidth() or 80) + 8
    local room = wallW - leftUsed - viewsW - 8
    local wLong = P.countText:GetStringWidth() or 0
    if wLong + 4 <= room then
        P.countText:Show()
        return
    end
    local short = (shown == total) and tostring(total) or (shown .. "/" .. total)
    P.countText:SetText("|cff8f7f68" .. short .. "|r")
    local wShort = P.countText:GetStringWidth() or 0
    if wShort + 2 <= room then
        P.countText:Show()
    else
        P.countText:Hide()
    end
end

P.partyLink = Link(wall, "Add the whole party", function() P.AddParty() end, "Add the whole party",
    "Adds everyone in your group as a companion in one click (people already added are updated). What you went through together comes along.")
P.partyLink:SetPoint("BOTTOMLEFT", 8, 4)
P.addLink = Link(wall, "Add someone", function() P.Edit(nil) end, "Add someone",
    "Type a name, or target someone and click Capture.")
P.addLink:SetPoint("LEFT", P.partyLink, "RIGHT", 18, 0)

P.pager = CreateFrame("Frame", nil, wall)
P.pager:SetSize(96, 16)
P.pager:SetPoint("BOTTOMRIGHT", -4, 4)
P.prevBtn, P.nextBtn = UI.shelf.Brass(P.pager, 20, 16), UI.shelf.Brass(P.pager, 20, 16)
P.prevBtn.fs:SetText("<")
P.nextBtn.fs:SetText(">")
P.prevBtn:SetPoint("LEFT", 0, 0)
P.nextBtn:SetPoint("RIGHT", 0, 0)
P.pageText = P.pager:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
P.pageText:SetPoint("CENTER", 0, 0)
P.prevBtn:SetScript("OnClick", function() P.pageNo = P.pageNo - 1 UI.RefreshPlayersTab() end)
-- 1.0 (seen in game: "Add someone" ran under the page arrows): when the
-- links and the pager don't fit side by side, the links take short words
function P.FitFoot()
    local room = (wall:GetWidth() or 0) - 12 - (P.pager:IsShown() and (P.pager:GetWidth() + 8) or 0)
    local function Width()
        local w = 0
        for _, l in ipairs({ P.mineLink, P.partyLink, P.addLink }) do if l then w = w + (l:GetWidth() or 0) + 18 end end
        return w
    end
    P.partyLink:SetLabel("Add the whole party")
    P.addLink:SetLabel("Add someone")
    if room > 0 and Width() > room then
        P.partyLink:SetLabel("Add party")
        P.addLink:SetLabel("Add one")
    end
end
P.nextBtn:SetScript("OnClick", function() P.pageNo = P.pageNo + 1 UI.RefreshPlayersTab() end)

-- ---------------------------------------------------------
-- Who is on the wall: the search and the sort
-- ---------------------------------------------------------
-- How many books (and recordings) you share with them, counted once a sort
local function BookCount(key)
    return ns.CompanionSharedAdventures and #ns.CompanionSharedAdventures(key) or 0
end
P.BookCount = BookCount

-- (stamps "2026-11-29 21:40" sort as text; newest and last seen go first,
-- someone with no stamp last)
local function SortKey(key, data, mode, books)
    if mode == "NEW" then return tostring(data.firstMet or "") end
    if mode == "SEEN" then return tostring(data.lastSeen or "") end
    if mode == "BOOKS" then return string.format("%06d", books[key] or 0) end
    if mode == "CLASS" then
        local cf = ns.CompanionLook(key).classFile
        -- (no class known goes last: "~" sorts after the letters)
        return cf and tostring(cf) or "~"
    end
    return ""
end
local NEWEST_FIRST = { NEW = true, SEEN = true, BOOKS = true }

function P.Sorted()
    local mode = SortOf()
    local q = P.Trim(P.search:GetText()):lower()
    local sorted = {}
    for k, data in pairs(RetoldDB.players) do
        if type(data) == "table" then
            local hay = (k .. " " .. (data.relationship or "") .. " " .. (data.guild or "") .. " " .. (data.epithet or "") ..
                " " .. ns.CompanionTagText(data, false)):lower()
            if q == "" or hay:find(q, 1, true) then table.insert(sorted, k) end
        end
    end
    local books = {}
    if mode == "BOOKS" then for _, k in ipairs(sorted) do books[k] = BookCount(k) end end
    local keys = {}
    for _, k in ipairs(sorted) do keys[k] = SortKey(k, RetoldDB.players[k], mode, books) end
    -- 1.0: pinned favourites first, in the same order among themselves
    table.sort(sorted, function(a, b)
        local pa, pb = RetoldDB.players[a].pinned and 1 or 0, RetoldDB.players[b].pinned and 1 or 0
        if pa ~= pb then return pa > pb end
        if mode ~= "NAME" then
            local ka, kb = keys[a], keys[b]
            if ka ~= kb then
                if NEWEST_FIRST[mode] then return ka > kb end
                return ka < kb
            end
        end
        return a:lower() < b:lower()
    end)
    local pinned = 0
    for _, k in ipairs(sorted) do if RetoldDB.players[k].pinned then pinned = pinned + 1 end end
    return sorted, pinned
end

-- 1.0: pin or unpin, from the pin, the right-click menu or their page
function P.TogglePin(key)
    local d = key and RetoldDB.players[key]
    if not d then return end
    ns.SetCompanionPinned(key, not d.pinned)
    ns.Debug("ui", "companion " .. (d.pinned and "pinned" or "unpinned"))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("companion pin", d.pinned and "pinned" or "unpinned") end
    UI.RefreshPlayersTab()
end

-- 1.0: the little menu on a right-click (a portrait or a row)
function P.OpenPersonMenu(anchor, key)
    local d = key and RetoldDB.players[key]
    if not d then return end
    UI.OpenMenu(anchor, {
        { text = d.pinned and "Unpin" or "Pin to the top", fn = function() P.TogglePin(key) end },
        { text = "Their page", fn = function() UI.OpenCompanion(key) end },
        { text = "Edit", fn = function() P.Edit(key) end },
        { text = "|cffc0503aRemove|r", fn = function() P.Remove(key) end,
          tipTitle = "|cffffd100Remove|r", tip = "Takes them off your wall. The books they are in keep them." },
    }, { width = 150 })
end

-- 1.0: the brass pin on a portrait or a row. Shown while they are pinned,
-- and faintly while the pointer is over them (a click pins them).
function P.NewPin(parent, owner)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    b:SetFrameLevel(parent:GetFrameLevel() + 10)
    b.tex = b:CreateTexture(nil, "OVERLAY")
    b.tex:SetAllPoints(b)
    b.tex:SetTexture(P.PIN_TEX)
    b:SetScript("OnClick", function() if owner.key then P.TogglePin(owner.key) end end)
    b:SetScript("OnEnter", function(self)
        owner.over = true
        if owner.Look then owner:Look() end
        local d = owner.key and RetoldDB.players[owner.key]
        UI.Tooltip(self, "|cffffd100" .. ((d and d.pinned) and "Unpin" or "Pin to the top") .. "|r",
            "Pinned companions stay above everyone else, in every sort.")
    end)
    b:SetScript("OnLeave", function()
        owner.over = nil
        if owner.Look then owner:Look() end
        UI.HideTooltip()
    end)
    b:Hide()
    return b
end

-- Shows a pin as it should be: full while pinned, faint under the pointer
function P.PinLook(pin, key, over)
    local d = key and RetoldDB.players[key]
    if d and d.pinned then
        pin.tex:SetDesaturated(false)
        pin:SetAlpha(1)
        pin:Show()
    elseif d and over then
        if pin.tex.SetDesaturated then pin.tex:SetDesaturated(true) end
        pin:SetAlpha(0.55)
        pin:Show()
    else
        pin:Hide()
    end
end

-- ---------------------------------------------------------
-- A portrait
-- ---------------------------------------------------------
local function NewCell()
    local c = CreateFrame("Button", nil, wall)
    c.frame = CreateFrame("Frame", nil, c, UI.BACKDROP)
    c.frame:SetPoint("TOP", 0, 0)
    if c.frame.SetClipsChildren then c.frame:SetClipsChildren(true) end
    c.fig = F.NewSlot(c.frame, nil)
    c.fig:EnableMouse(false)
    c.fig.name:Hide()
    c.fig.icon:Hide()
    -- the class crest on a brass medallion, over the frame's corner
    c.medal = CreateFrame("Frame", nil, c)
    c.medal:SetFrameLevel(c:GetFrameLevel() + 8)
    c.medal:SetSize(26, 26)
    c.medal:SetPoint("BOTTOMRIGHT", c.frame, "BOTTOMRIGHT", 6, -6)
    c.medal.ring = c.medal:CreateTexture(nil, "BACKGROUND")
    c.medal.ring:SetAllPoints(c.medal)
    c.medal.ring:SetTexture(CIRCLE)
    c.medal.ring:SetVertexColor(0.78, 0.62, 0.28)
    c.medal.bg = c.medal:CreateTexture(nil, "BORDER")
    c.medal.bg:SetPoint("TOPLEFT", 2, -2)
    c.medal.bg:SetPoint("BOTTOMRIGHT", -2, 2)
    c.medal.bg:SetTexture(CIRCLE)
    c.medal.bg:SetVertexColor(0.10, 0.07, 0.04)
    c.medal.fs = c.medal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.medal.fs:SetPoint("CENTER", 0, 0)
    -- 1.0: the brass pin on the frame's top left corner
    c.pin = P.NewPin(c, c)
    c.pin:SetPoint("TOPLEFT", c.frame, "TOPLEFT", -5, 6)
    c.Look = P.CellLook
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c.name = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    c.name:SetPoint("TOP", c.frame, "BOTTOM", 0, -4)
    c.name:SetWordWrap(false)
    c.epithet = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.epithet:SetPoint("TOP", c.name, "BOTTOM", 0, -1)
    c.epithet:SetWordWrap(false)
    c.tags = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.tags:SetPoint("TOP", c.epithet, "BOTTOM", 0, -1)
    c.tags:SetWordWrap(false)
    c:SetScript("OnEnter", function(self)
        self.over = true
        P.CellLook(self)
        if self.tipTitle then UI.Tooltip(self, self.tipTitle, self.tipText) end
    end)
    c:SetScript("OnLeave", function(self)
        self.over = nil
        P.CellLook(self)
        UI.HideTooltip()
    end)
    c:SetScript("OnClick", function(self, button)
        if not self.key then return end
        if button == "RightButton" then P.OpenPersonMenu(self, self.key) else UI.OpenCompanion(self.key) end
    end)
    c.tipAnchor = "ANCHOR_RIGHT"
    return c
end

-- The frame around a portrait: teal while they are near, gold when picked
function P.CellLook(c)
    local picked = c.key and c.key == ns.state.selectedPlayerKey
    local r, g, b, a = 0.52, 0.41, 0.20, 0.85
    if c.near then r, g, b, a = TEAL[1], TEAL[2], TEAL[3], 1
    elseif picked or c.over then r, g, b, a = 1.00, 0.82, 0.30, 1 end
    local shade = (picked and 0.13) or (c.over and 0.10) or 0.06
    UI.Skin(c.frame, "card", { bg = { shade, shade * 0.8, shade * 0.55, 0.96 }, edge = { r, g, b, a } })
    if c.pin then P.PinLook(c.pin, c.key, c.over) end
end

-- Sizes a portrait to its cell
local function PlaceCell(c, i, cellW, cellH, top, cols, small)
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    c:ClearAllPoints()
    c:SetSize(cellW - 8, cellH - 4)
    c:SetPoint("TOPLEFT", col * cellW + 4, -(top + row * cellH))
    -- (1.0: a small portrait keeps its name only: no epithet, no tags)
    c.small = small
    c.name:SetFontObject(small and "GameFontNormalSmall" or "GameFontNormal")
    c.epithet:SetShown(not small)
    c.tags:SetShown(not small)
    -- (a smaller medallion on a small portrait)
    c.medal:SetSize(small and 20 or 26, small and 20 or 26)
    c.medal:ClearAllPoints()
    c.medal:SetPoint("BOTTOMRIGHT", c.frame, "BOTTOMRIGHT", small and 4 or 6, small and -4 or -6)
    local fh = math.max(small and 40 or 60, cellH - (small and 22 or 54))
    local fw = math.max(small and 36 or 50, math.min(cellW - (small and 14 or 20), math.floor(fh * 0.86)))
    c.frame:SetSize(fw, fh)
    local h = fh - 10
    local w = math.floor(h * F.FIG_ASPECT)
    local s = c.fig
    s:ClearAllPoints()
    s:SetSize(w, h)
    s:SetPoint("BOTTOM", c.frame, "BOTTOM", 0, 5)
    s.shadow:SetAllPoints(s)
    s.glow:ClearAllPoints()
    s.glow:SetSize(w * 1.5, h * 1.1)
    s.glow:SetPoint("CENTER", s, "CENTER", 0, -h * 0.05)
    s.foot:ClearAllPoints()
    s.foot:SetSize(w * 0.9, h * 0.12)
    s.foot:SetPoint("CENTER", s, "BOTTOM", 0, h * 0.04)
    F.FitModel(s, w, h)
    local textW = cellW - (small and 6 or 12)
    c.name:SetWidth(textW)
    c.epithet:SetWidth(textW)
    c.tags:SetWidth(textW)
end

-- What the portrait of `key` draws: a unit the game draws them from
-- (group, focus, target), "kept" for the likeness kept this session while
-- they stand near you, or nil for the ink drawing
function P.WantFigure(key, near)
    local d = RetoldDB.players[key]
    if not d or d.kind == "npc" or d.kind == "pet" then return nil end
    local unit = F.NearUnit(key, true)
    if unit then return unit end
    if (near or F.NearUnit(key) ~= nil) and F.HasKept(key) then return "kept" end
    return nil
end

-- True when the portrait keeps the figure it already shows: drawn for
-- `key` from a unit (or already held), on screen, and they are still near
-- with nothing better to draw from
function P.Holds(c, key, want, near)
    if c.liveFor ~= key or not c.liveUnit or not c.fig.ready then return false end
    if want and want ~= "kept" then return false end
    if c.liveUnit == "kept" then return false end
    return near and true or false
end

-- 1.0 (seen in game: a gnome stood tiny in its frame): on a portrait the
-- ink drawing of a short race is drawn larger, as if it stood as tall as
-- a human's, so every portrait is filled alike. (In a book's scene every
-- figure keeps one scale: a gnome stands smaller than a tauren there.)
P.INK_TALL = 0.30   -- a human's head, as a share of the drawing's height
function P.InkCut(top)
    return math.max(0, math.min(0.35, (tonumber(top) or P.INK_TALL) - P.INK_TALL))
end
function P.InkCrop(tex, top)
    local cut = P.InkCut(top)
    local hf = 1 - cut
    local l, r = 30 / 256, 226 / 256
    local side = (r - l) * (1 - hf) / 2
    tex:SetTexCoord(l + side, r - side, cut, 1)
    return cut
end

-- Draws a companion into a portrait
local function FillCell(c, key, near)
    local data = RetoldDB.players[key]
    local look = ns.CompanionLook(key)
    local rgb = F.ClassRGB(look)
    local s = c.fig
    c.key, c.near = key, near and true or nil
    s.glow:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.55)
    local tex, unknown = ns.ShadowTexture(look.race, look.sex)
    local inkTop = F.SHADOW_TOP[tostring(tex):match("([%w_]+)%.png$") or ""] or F.SHADOW_TOP.unknown
    -- (a likeness drawn here is fitted to the drawing as the portrait shows it)
    local cut = P.InkCut(inkTop)
    s.fitTop = (inkTop - cut) / (1 - cut)
    -- as they are while the game draws them near you, else the ink drawing.
    -- 1.0 (tested in game): the game draws someone from your target, focus
    -- or group, never from a nameplate, and keeps a drawing once made. So
    -- a companion who is only standing near shows the likeness kept when
    -- they were last your target, under your mouse or in your group
    -- (F.HasKept, UI_Figures.lua). KeepPinned below asks again whenever
    -- the game's names may have changed; the ink drawing stays until the
    -- model has drawn.
    local want = P.WantFigure(key, near)
    -- 1.0 (seen in game): a figure drawn while they were your target
    -- stays drawn when the target is cleared, so it is held while they
    -- stand near you instead of being drawn again from nothing
    if P.Holds(c, key, want, near) then
        if c.liveUnit ~= "held" then ns.Debug("ui", "companion figure held after " .. tostring(c.liveUnit)) end
        want = "held"
        c.liveUnit = "held"
    end
    if not want or want ~= c.liveUnit or key ~= c.liveFor then
        F.ClearSlotModel(s)
        c.liveFor, c.liveUnit = nil, nil
        s.shadow:SetTexture(tex)
        F.InkFigure(s.shadow, unknown)
        P.InkCrop(s.shadow, inkTop)
        s.shadow:SetAlpha(1)
        s.shadow:Show()
        local shown
        if want == "kept" then shown = F.ShowKept(s, key)
        elseif want then shown = F.ShowReal(s, want, nil) end
        if shown then
            c.liveFor, c.liveUnit = key, want
            F.FitModel(s, s:GetWidth(), s:GetHeight())
        end
    end
    local crest = ns.ClassIconText(look.classFile, c.small and 13 or 18)
    c.medal.fs:SetText(crest)
    if crest ~= "" then c.medal:Show() else c.medal:Hide() end
    local cf = look.classFile
    local function Named(text) return cf and UI.ClassName(text, cf) or ("|cfff5e6c8" .. text .. "|r") end
    c.name:SetText(Named(key))
    -- (1.0: a small portrait whose whole name doesn't fit shows the first
    -- name; the whole name is in its slip. Never "...")
    if c.small and (c.name:GetStringWidth() or 0) > (c.name:GetWidth() or 0) and (c.name:GetWidth() or 0) > 0 then
        c.name:SetText(Named(key:match("^(%S+)") or key))
    end
    local kind = (data.kind == "npc" and "NPC") or (data.kind == "pet" and "Companion pet") or nil
    local ep = P.Trim(data.epithet)
    c.epithet:SetText(ep ~= "" and ("|cffb8a27a" .. ep .. "|r") or (kind and ("|cffb39ddb" .. kind .. "|r") or ""))
    c.tags:SetText(ns.CompanionTagText(data, true))
    local who = P.WhoLine(data)
    c.tipTitle = "|cffffd100" .. key .. "|r"
    c.tipText = (who ~= "" and (who .. "\n") or "") ..
        ((c.liveFor and "Shown as they are: they are near you now.")
            or (near and "Near you now. Point at them or target them once to see them as they are.")
            or (unknown and "A blurred figure. Their race is not known yet; it fills in when you next see them."
            or "An ink drawing of their race. You see them as they are while they stand near you.")) ..
        (data.pinned and "\n|cffd7b46aPinned to the top.|r" or "") ..
        "\n|cff8f9ba8Click for their page; right-click to pin.|r"
    P.CellLook(c)
    c:Show()
end

-- ---------------------------------------------------------
-- The page beside the wall
-- ---------------------------------------------------------
local page = CreateFrame("Frame", nil, side, UI.BACKDROP)
page:SetAllPoints(side)
P.page = page
page.bg = page:CreateTexture(nil, "BACKGROUND")
page.bg:SetPoint("TOPLEFT", 3, -3)
page.bg:SetPoint("BOTTOMRIGHT", -3, 3)

local function PageLine(template)
    local fs = page:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end
page.name = PageLine("GameFontNormalLarge")
pcall(page.name.SetFont, page.name, UI.GOLD_FONT, 17, "")
page.name:SetWordWrap(false)
page.epithet = PageLine("GameFontHighlight")
page.who = PageLine()
page.rule = page:CreateTexture(nil, "ARTWORK")
page.rule:SetTexture(UI.SOLID_TEX)
page.rule:SetHeight(1)
page.body = PageLine("GameFontHighlight")
page.body:SetSpacing(3)
page.booksHead = PageLine()
-- 0.8.1 fix part 5: until you pick someone, the empty page holds a short
-- note and a drawing of the quill in faded ink
page.quill = page:CreateTexture(nil, "ARTWORK")
page.quill:SetTexture("Interface\\AddOns\\Retold\\Media\\Book\\quill.png")
page.quill:SetSize(84, 84)
if page.quill.SetDesaturated then page.quill:SetDesaturated(true) end
page.quill:SetVertexColor(0.42, 0.28, 0.14, 0.55)
page.quill:Hide()

page.editBtn = UI.CreateSleekButton(page, 60, 22, "Edit", "gold")
page.editBtn.tipTitle = "|cffffd100Edit|r"
page.editBtn.tipText = "Their name, relationship, tone, epithet, tags and your note."
-- (0.8.1 fix: its slip opens below the page's foot, not over the books
-- they are in, which stand right above these buttons)
page.editBtn.tipAnchor = "ANCHOR_BOTTOM"
page.editBtn:SetScript("OnClick", function() P.Edit(ns.state.selectedPlayerKey) end)

-- 1.0: pin them to the top of the wall, or take the pin out
page.pinBtn = UI.CreateSleekButton(page, 92, 22, "Pin to the top", "tool")
page.pinBtn.tipTitle = "|cffffd100Pin to the top|r"
page.pinBtn.tipText = "Pinned companions stay above everyone else on the wall, in every sort."
page.pinBtn.tipAnchor = "ANCHOR_BOTTOM"
page.pinBtn:SetScript("OnClick", function() P.TogglePin(ns.state.selectedPlayerKey) end)
page.pinBtn:Hide()

-- 1.0: take them off the wall in one click (Undo shows on the wall)
page.removeBtn = UI.CreateSleekButton(page, 70, 22, "Remove", "tool")
page.removeBtn.tipTitle = "|cffffd100Remove|r"
page.removeBtn.tipText = "Takes them off your wall at once (Undo shows for a moment). The books they are in keep them."
page.removeBtn.tipAnchor = "ANCHOR_BOTTOM"
page.removeBtn:SetScript("OnClick", function() P.Remove(ns.state.selectedPlayerKey) end)
page.removeBtn:Hide()

-- 0.8.3: their RP profile in Total RP 3's own window (when it has them)
page.rpBtn = UI.CreateSleekButton(page, 92, 22, "RP profile", "tool")
page.rpBtn.tipTitle = "|cffffd100RP profile|r"
page.rpBtn.tipText = "Opens their profile in Total RP 3. What it says is theirs: Retold only reads it."
page.rpBtn.tipAnchor = "ANCHOR_BOTTOM"
page.rpBtn:SetScript("OnClick", function(self) if self.open then self.open() end end)
page.rpBtn:Hide()

-- 0.8.3: an RP profile as page text, read only, under the words "From
-- Total RP 3" (or the addon it came from). opts.notes: also your own
-- Total RP 3 notes on them; opts.aboutMax: how much of the description.
function P.RpProfileText(p, head, muted, opts)
    if type(p) ~= "table" then return nil end
    opts = opts or {}
    local lines = { "|cff" .. head .. "From " .. tostring(p.source or "their RP profile") .. "|r" }
    if p.rpName then lines[#lines + 1] = "|cff" .. muted .. "Plays as|r " .. p.rpName end
    if p.title then lines[#lines + 1] = p.title end
    local looks = {}
    for _, k in ipairs(opts.looks and { "age", "height", "build" } or {}) do
        if p[k] then looks[#looks + 1] = k:sub(1, 1):upper() .. k:sub(2) .. " " .. p[k] end
    end
    if #looks > 0 then lines[#lines + 1] = "|cff" .. muted .. table.concat(looks, ", ") .. "|r" end
    if p.currently then lines[#lines + 1] = "|cff" .. muted .. "Currently:|r " .. p.currently end
    if p.about then lines[#lines + 1] = ns.ClipWords(p.about, opts.aboutMax or 200) end
    if opts.notes and p.notes then lines[#lines + 1] = "|cff" .. muted .. "Your note there:|r " .. ns.ClipWords(p.notes, 160) end
    return table.concat(lines, "\n")
end

local function BookLink(i)
    local b = P.bookLinks[i]
    if not b then
        b = Link(page, "", nil)
        b.tipAnchor = "ANCHOR_RIGHT"
        P.bookLinks[i] = b
    end
    return b
end

local PAD = 16
function P.ShowPage(key)
    local K = UI.book
    -- (1.0: written straight on the ledger's right page, in its inks: no
    -- paper box of its own)
    local PA = UI.PAPER
    local ink, head = PA.ink, PA.headHex
    local muted = string.format("%02x%02x%02x", PA.muted[1] * 255, PA.muted[2] * 255, PA.muted[3] * 255)
    page.bg:Hide()
    UI.Skin(page, "leaf", { bg = { 0, 0, 0, 0 }, edge = { 0, 0, 0, 0 } })
    for _, fs in ipairs({ page.epithet, page.who, page.body, page.booksHead }) do fs:SetTextColor(ink[1], ink[2], ink[3]) end
    page.rule:SetVertexColor(tonumber(muted:sub(1, 2), 16) / 255, tonumber(muted:sub(3, 4), 16) / 255, tonumber(muted:sub(5, 6), 16) / 255, 0.6)
    for _, b in ipairs(P.bookLinks) do b:Hide() end
    local W = page:GetWidth() or 320
    local textW = math.max(120, W - 2 * PAD)
    page.name:ClearAllPoints()
    page.name:SetPoint("TOPLEFT", PAD, -PAD)
    page.name:SetWidth(textW)
    local data = key and RetoldDB.players[key]
    if not data then
        local any = next(RetoldDB.players) ~= nil
        page.name:SetText("|cff" .. head .. (any and "Their page" or "Nobody yet") .. "|r")
        page.epithet:SetText("")
        page.who:SetText("")
        page.rule:Hide()
        page.booksHead:SetText("")
        page.body:ClearAllPoints()
        page.body:SetPoint("TOPLEFT", PAD, -PAD - 30)
        page.body:SetWidth(textW)
        page.body:SetText(any and "Pick a portrait on the wall to read their page: how you met, your note on them and the books they are in."
            or "The people you travel with hang here. Add the whole party you are in, or add someone by name. Your note on them goes along whenever they are with you.")
        page.editBtn:Hide()
        page.pinBtn:Hide()
        page.removeBtn:Hide()
        page.rpBtn:Hide()
        page.quill:ClearAllPoints()
        page.quill:SetPoint("TOP", page.body, "BOTTOM", 0, -22)
        page.quill:Show()
        if P.pageNote ~= "empty" then
            P.pageNote = "empty"
            ns.Debug("ui", "companions page: empty, the note and the quill drawing shown (" .. (any and "pick someone" or "nobody yet") .. ")")
            if ns.SelfCheckSeen then ns.SelfCheckSeen("companions page", "empty with quill") end
        end
        return
    end
    page.quill:Hide()
    if P.pageNote ~= "person" then
        P.pageNote = "person"
        if ns.SelfCheckSeen then ns.SelfCheckSeen("companions page", "a companion's page") end
    end
    local look = ns.CompanionLook(key)
    page.name:SetText("|cff" .. head .. key .. "|r")
    local y = -PAD - 24
    local ep = P.Trim(data.epithet)
    page.epithet:ClearAllPoints()
    page.epithet:SetPoint("TOPLEFT", PAD, y)
    page.epithet:SetWidth(textW)
    page.epithet:SetText(ep ~= "" and ("|cff" .. muted .. "\"" .. ep .. "\"|r") or "")
    if ep ~= "" then y = y - math.ceil((page.epithet:GetStringHeight() or 13) + 4) end
    -- who they are, and the tags as colored words
    local who = P.WhoLine(data)
    local tags = ns.CompanionTagText(data, true)
    local crest = ns.ClassIconText(look.classFile, 14)
    local line = (crest ~= "" and (crest .. " ") or "") .. who
    if tags ~= "" then line = line .. (who ~= "" and "   " or "") .. tags end
    if (data.guild or "") ~= "" then line = line .. "\n|cff" .. muted .. "Guild:|r " .. data.guild end
    page.who:ClearAllPoints()
    page.who:SetPoint("TOPLEFT", PAD, y)
    page.who:SetWidth(textW)
    page.who:SetText(K.Inked(line))
    y = y - math.ceil((page.who:GetStringHeight() or 13) + 6)
    page.rule:ClearAllPoints()
    page.rule:SetPoint("TOPLEFT", PAD, y)
    page.rule:SetWidth(textW)
    page.rule:Show()
    y = y - 8

    -- the buttons at the foot, and the books above them
    page.editBtn:Show()
    page.pinBtn:SetText(data.pinned and "Unpin" or "Pin to the top")
    page.pinBtn:SetWidth(math.max(60, math.ceil((page.pinBtn.label:GetStringWidth() or 80) + 24)))
    page.pinBtn:Show()
    page.removeBtn:Show()
    local footBtns = { page.editBtn, page.pinBtn }
    page.rpBtn.open = ns.RpProfileOpener and ns.RpProfilesOn() and ns.RpProfileOpener(key) or nil
    page.rpBtn:SetShown(page.rpBtn.open ~= nil)
    if page.rpBtn.open then footBtns[#footBtns + 1] = page.rpBtn end
    footBtns[#footBtns + 1] = page.removeBtn
    local rowH = UI.FlowRow(page, footBtns, nil, { x = PAD, y = 0, width = textW })
    UI.FlowRow(page, footBtns, nil, { x = PAD, y = (page:GetHeight() or 300) - rowH - PAD + 4, width = textW })
    local foot = PAD + rowH + 6
    local shared = ns.CompanionSharedAdventures(key)
    local shown = math.min(#shared, 4)
    if shown > 0 then
        local more = #shared > shown and ("  |cff" .. muted .. "and " .. (#shared - shown) .. " more|r") or ""
        for i = shown, 1, -1 do
            local sa = shared[i]
            local b = BookLink(i)
            local title = ns.StripColors(tostring(sa.title or "Adventure"))
            if #title > 38 then title = title:sub(1, 36) .. "..." end
            b:SetLabel(title .. ((sa.storyId and "") or (sa.live and "  (recording)") or "  (no story yet)"), sa.storyId and head or muted)
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", PAD + 8, foot)
            b:SetScript("OnClick", function()
                if sa.storyId then UI.OpenStoryBook(sa.storyId) elseif sa.runId then UI.OpenRecording(sa.runId) end
            end)
            b:Show()
            foot = foot + 16
        end
        page.booksHead:ClearAllPoints()
        page.booksHead:SetPoint("BOTTOMLEFT", PAD, foot + 2)
        page.booksHead:SetWidth(textW)
        page.booksHead:SetText("|cff" .. head .. "The books they are in|r" .. more)
        foot = foot + 22
    else
        page.booksHead:SetText("")
    end

    -- how you met and your note fill what is left
    local hist = ns.MetHistoryText(key)
    local note = P.Trim(data.note)
    local parts = {}
    if hist ~= "" then parts[#parts + 1] = hist end
    if note ~= "" then
        parts[#parts + 1] = "|cff" .. head .. "Your note|r\n" .. K.Inked(note)
    elseif hist == "" then
        parts[#parts + 1] = "|cff" .. muted .. "No note yet. Click Edit to write who they are; it goes along whenever they are with you.|r"
    end
    -- 1.0: their road, the latest steps they took (UI_Road.lua)
    local road = P.RoadText and P.RoadText(key, head)
    if road then parts[#parts + 1] = road end
    -- 0.8.3: what their RP profile says, read only, under your note
    local rp = ns.RpProfile and P.RpProfileText(ns.RpProfile(key), head, muted, { notes = true })
    if rp then parts[#parts + 1] = K.Inked(rp) end
    local met = (data.firstMet or "") ~= "" and data.firstMet or nil
    -- 1.0: how they came to your journal, in a few story words (the saved
    -- fact is data.added: "hand" or "letter")
    local came = (data.added == "hand" and "You wrote their name into your journal yourself.")
        or (data.added == "letter" and "They came to your journal by a letter.") or nil
    if hist == "" and met then
        table.insert(parts, 1, "First met " .. met .. ((data.firstMetPlace or "") ~= "" and (" in " .. data.firstMetPlace) or "") .. "."
            .. (came and (" " .. came) or ""))
    elseif came then
        table.insert(parts, 1, "|cff" .. muted .. came .. "|r")
    end
    page.body:ClearAllPoints()
    page.body:SetPoint("TOPLEFT", PAD, y)
    page.body:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PAD, foot + 4)
    page.body:SetText(table.concat(parts, "\n\n"))
end

-- ---------------------------------------------------------
-- The whole leaf
-- ---------------------------------------------------------
function UI.RefreshPlayersTab()
    UI.EnsureOptions()
    P.Layout()
    local mode, view = SortOf(), ViewOf()
    P.sortBtn:SetText(SORT_SHORT[mode])
    P.sortBtn:SetWidth(math.max(56, math.ceil((P.sortBtn.label:GetStringWidth() or 60) + 20)))
    P.SyncViewLinks()
    P.LayoutWallHeader()
    local sorted, pinned = P.Sorted()
    local per = PerPage(view)
    local pages = math.max(1, math.ceil(#sorted / per))
    if P.reveal then
        for i, k in ipairs(sorted) do
            if k == P.reveal then P.pageNo = math.ceil(i / per) end
        end
        P.reveal = nil
    end
    P.pageNo = math.max(1, math.min(pages, P.pageNo or 1))
    if P.shownView ~= view then
        P.shownView = view
        P.filledPage = nil
        ns.Debug("ui", "companion wall: " .. view .. " view, " .. per .. " a page")
        if ns.SelfCheckSeen then ns.SelfCheckSeen("companion wall view", view) end
    end

    local W, H = wall:GetWidth() or 0, wall:GetHeight() or 0
    if W < 60 or H < 60 then W, H = 480, 440 end
    local top, bottom = 30, 28
    local near = {}
    for _, n in ipairs(ns.NearbyCompanions()) do near[n.key] = true end
    local first = (P.pageNo - 1) * per
    local d = VIEW[view]
    local cells = view ~= "LIST" and per or 0
    local cellW, cellH = math.floor(W / (d.cols or 1)), math.floor((H - top - bottom) / d.rows)
    for i = 1, math.max(cells, #P.cells) do
        local key = i <= cells and sorted[first + i] or nil
        local c = P.cells[i]
        if key then
            if not c then
                c = NewCell()
                P.cells[i] = c
            end
            PlaceCell(c, i, cellW, cellH, top, d.cols, view == "SMALL")
            -- (the live model shows even with RP Copy off, and so does the teal edge)
            local pd = RetoldDB.players[key]
            FillCell(c, key, near[key] or (pd and pd.kind ~= "npc" and pd.kind ~= "pet" and F.NearUnit(key) ~= nil) or false)
        elseif c then
            F.ClearSlotModel(c.fig)
            c.key, c.liveFor, c.liveUnit = nil, nil, nil
            c:Hide()
        end
    end
    -- 1.0: the list (UI_CompanionList.lua)
    if P.list then
        if view == "LIST" then
            local keys = {}
            for i = 1, per do keys[i] = sorted[first + i] end
            P.list.Fill(keys, near, top, bottom, first < pinned and (pinned - first) or 0)
        else
            P.list.Hide()
        end
    end
    -- 0.8.1 part 6: the portraits fade in one after another on a new page
    if P.filledPage ~= P.pageNo then
        P.filledPage = P.pageNo
        UI.motion.FillIn(view == "LIST" and P.list and P.list.rows or P.cells, "companion wall fills")
    end
    local total = 0
    for _, data in pairs(RetoldDB.players) do if type(data) == "table" then total = total + 1 end end
    P.ShowCount(#sorted, total)
    if #sorted == 0 then
        P.emptyText:SetText(total == 0 and "|cffd7c4a3Your wall is empty. In a group? Click|r |cffffd100Add the whole party|r |cffd7c4a3below.|r"
            or "|cffd7c4a3Nobody on your wall matches that search.|r")
        P.emptyText:Show()
    else
        P.emptyText:Hide()
    end
    if pages > 1 then
        P.pageText:SetText("|cffd7c4a3" .. P.pageNo .. " / " .. pages .. "|r")
        if P.pageNo > 1 then P.prevBtn:Show() else P.prevBtn:Hide() end
        if P.pageNo < pages then P.nextBtn:Show() else P.nextBtn:Hide() end
        P.pager:Show()
    else
        P.pager:Hide()
    end
    P.FitFoot()

    -- 0.8.2: "SELF" is your own character's journal (UI_MyCharacter.lua)
    if P.mine then P.mine:SetShown(P.mode == "SELF") end
    if P.SyncMineLink then P.SyncMineLink() end
    -- 1.0: with nobody picked, the page shows the faces from the road
    -- (UI_NearFriends.lua), when there are any
    local sel = ns.state.selectedPlayerKey
    sel = sel and RetoldDB.players[sel] and sel or nil
    local faces = P.near and not sel and (P.near.Any() or #ns.PassedOver() > 0)
    if P.mode == "PAGE" and faces then P.mode = "FACES" end
    if P.mode == "FACES" and not faces then P.mode = "PAGE" end
    if P.near and P.near.frame:IsShown() and not (P.NEAR_MODES and P.NEAR_MODES[P.mode]) then P.near.Hide() end
    if P.mode == "SELF" and P.ShowMine then
        page:Hide()
        P.editor:Hide()
        P.ShowMine()
    elseif P.mode == "EDIT" then
        page:Hide()
        P.editor:Show()
        P.Layout()
    elseif P.NEAR_MODES and P.NEAR_MODES[P.mode] then
        page:Hide()
        P.editor:Hide()
        P.near.Show()
    else
        P.mode = "PAGE"
        P.editor:Hide()
        page:Show()
        P.ShowPage(sel)
    end
end

-- What the wall shows now, portraits or rows (for the tests)
function P.WallKeys()
    local out = {}
    for _, c in ipairs(P.cells) do if c:IsShown() and c.key then out[#out + 1] = c.key end end
    for _, r in ipairs(P.list and P.list.rows or {}) do if r:IsShown() and r.key then out[#out + 1] = r.key end end
    return out
end

P.search:SetScript("OnTextChanged", function(self)
    if (self:GetText() or "") == "" and not self:HasFocus() then P.searchHint:Show() else P.searchHint:Hide() end
    P.pageNo = 1
    if P.view:IsVisible() then UI.RefreshPlayersTab() end
end)
P.search:SetScript("OnEditFocusGained", function() P.searchHint:Hide() end)
P.search:SetScript("OnEditFocusLost", function(self)
    if (self:GetText() or "") == "" then P.searchHint:Show() end
end)
P.search:SetScript("OnEscapePressed", function(self)
    self:SetText("")
    self:ClearFocus()
end)

-- 1.0: the sort opens a small menu (the one every right-click uses)
function P.OpenSortMenu()
    local cur = SortOf()
    local items = { { text = "Sort by", head = true } }
    for _, k in ipairs(SORTS) do
        items[#items + 1] = { text = (k == cur and "|cff5cb85c> |r" or "   ") .. SORT_LABEL[k], fn = function()
            ns.state.companionSort = k
            P.pageNo = 1
            UI.RefreshPlayersTab()
        end }
    end
    UI.OpenMenu(P.sortBtn, items, { width = 180 })
end
P.sortBtn:SetScript("OnClick", function() P.OpenSortMenu() end)

-- the models are let go when the leaf closes, and the wall opens on
-- Newest again next time
P.view:HookScript("OnHide", function()
    ns.state.companionSort = nil
    for _, c in ipairs(P.cells) do
        F.ClearSlotModel(c.fig)
        c.liveFor, c.liveUnit = nil, nil
    end
end)

-- 1.0: KeepPinned. A live figure follows the game's name for the unit
-- ("nameplate3", "target"), and the game hands those names around as
-- people move. Whenever they may have changed, each portrait on the wall
-- asks again; a portrait whose name changed is pinned again (ink drawing
-- until the model has drawn), and one who walked off turns back to ink.
local function KeepPinned()
    if not P.view:IsVisible() or P.mode == "EDIT" then return end
    for _, c in ipairs(P.cells) do
        local key = c.key
        local d = key and RetoldDB.players[key]
        if d and c:IsShown() then
            local person = d.kind ~= "npc" and d.kind ~= "pet"
            local near = person and F.NearUnit(key) ~= nil or false
            local want = P.WantFigure(key, near)
            if P.Holds(c, key, want, near) then want = "held" end
            if want ~= c.liveUnit or near ~= (c.near or false) then
                if not near then
                    for _, n in ipairs(ns.NearbyCompanions()) do
                        if n.key == key then near = true break end
                    end
                end
                FillCell(c, key, near)
            end
        end
    end
end
local pinQueued
local function QueuePin()
    if pinQueued then return end
    pinQueued = true
    local function Run() pinQueued = nil; KeepPinned() end
    if C_Timer and C_Timer.After then C_Timer.After(0, Run) else Run() end
end
ns.Listen("figureKept", function() if P.view:IsVisible() then QueuePin() end end)
ns.On({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "PLAYER_FOCUS_CHANGED", "GROUP_ROSTER_UPDATE" }, function()
    if P.view:IsVisible() then QueuePin() end
end)
-- and every two seconds while the wall is open (someone stepping out of
-- sight keeps their nameplate name for a moment)
local pinWait = 0
wall:HookScript("OnUpdate", function(_, elapsed)
    pinWait = pinWait + (elapsed or 0)
    if pinWait < 2 then return end
    pinWait = 0
    KeepPinned()
    if P.list and P.list.KeepNear then P.list.KeepNear() end
end)

ns.Listen("rpProfilesChanged", function()
    if P.view:IsVisible() and P.mode ~= "EDIT" then UI.RefreshPlayersTab() end
end)
ns.Listen("companionChanged", function()
    if P.view:IsVisible() and P.mode == "PAGE" then UI.RefreshPlayersTab() end
end)
ns.Listen("setting", function(key)
    if (key == "bookPages" or key == "companionView") and P.view:IsVisible() then
        if key == "companionView" then P.pageNo = 1 end
        UI.RefreshPlayersTab()
    end
end)

UI.AddReflow(function()
    if P.view:IsVisible() then UI.RefreshPlayersTab() end
end)
