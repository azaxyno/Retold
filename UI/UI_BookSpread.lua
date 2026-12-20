local ADDON_NAME, ns = ...
-- =========================================================
-- 0.8.1 part 5: the Book menu and the story's details are pages of the
-- book. The menu icon lays a spread over the open book: on the left page
-- what you can do with this story (and with its chronicle), written as
-- lines of ink; on the right page the story's details, written on ink
-- lines, ready to change. The back arrow, Escape or the menu icon again
-- returns to the page you were reading; turning a page does too.
-- (Until 0.8.1 these were a small dark menu and a separate window.)
-- =========================================================
local UI = ns.UI
local B = UI.storyBook
local S = UI.shelf
local K = UI.book
local BT = UI.BOOK_THEME

local GOLD = K.GOLD
local M = { rows = {}, heads = {}, boxes = {} }
K.spreadParts = M

-- the details a story keeps (ns.SetBookField), in the order written
local FIELDS = {
    { key = "title", label = "Title" },
    { key = "instance", label = "Dungeon or region" },
    { key = "zone", label = "Zone" },
    { key = "duration", label = "Duration" },
    { key = "date", label = "Date" },
    { key = "party", label = "Party" },
}
M.FIELDS = FIELDS

local function Hex(c) return string.format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
local function Ink(kind)
    local style = K.Style()
    if kind == "head" then return style.head end
    if kind == "muted" then return style.muted end
    return Hex(style.body)
end
local function Inked(text, kind) return "|cff" .. Ink(kind) .. tostring(text or "") .. "|r" end
M.Inked = Inked

-- The spread: over the book's pages, under the arrows' level (they hide
-- while it is open), above the words of the pages
local spread = CreateFrame("Frame", "RetoldBookMenu", K.tome)
spread:SetFrameLevel((K.tome:GetFrameLevel() or 1) + 36)
spread:SetAllPoints(K.tome)
spread:EnableMouse(true)
if spread.EnableMouseWheel then spread:EnableMouseWheel(true) end
spread:SetScript("OnMouseWheel", function() end)
spread:Hide()
ns.WatchFrame(spread, "book menu")
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldBookMenu") end
K.menu = spread
M.frame = spread

local function Page(flip)
    local p = CreateFrame("Frame", nil, spread)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints(p)
    p.light = p:CreateTexture(nil, "BORDER")
    p.light:SetAllPoints(p)
    p.light:SetTexture(UI.BookArt(BT.pageShade))
    p.flip = flip
    return p
end
M.left, M.right = Page(false), Page(true)
-- the story's details are a part of the right page (a part of the one
-- page when the book shows one), watched on their own
M.details = CreateFrame("Frame", nil, spread)
ns.WatchFrame(M.details, "book details")

-- back to the page you were reading
M.back = UI.BookIconButton(spread, "prev", BT.iconSize or 26)
M.back.tipTitle = GOLD .. "Back to the page|r"
M.back.tipText = "Escape or the Book menu icon does the same."
M.back:SetScript("OnClick", function() K.CloseSpread() end)

local function Font(fs, kind, size)
    UI.BookFont(fs, kind or "body", size or K.size or BT.type.body)
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0) end
    return fs
end

-- A heading of the list
local function Head(i)
    local h = M.heads[i]
    if h then return h end
    h = M.left:CreateFontString(nil, "OVERLAY")
    h:SetJustifyH("LEFT")
    h:SetWordWrap(false)
    M.heads[i] = h
    return h
end

-- A line of the list: ink words you click; a faint wash under the mouse
local function Row(i)
    local b = M.rows[i]
    if b then return b end
    b = CreateFrame("Button", nil, M.left)
    b.label = b:CreateFontString(nil, "OVERLAY")
    b.label:SetPoint("LEFT", 6, 0)
    b.label:SetPoint("RIGHT", -4, 0)
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    b.wash = b:CreateTexture(nil, "BACKGROUND")
    b.wash:SetAllPoints(b)
    b.wash:SetTexture(UI.SOLID_TEX)
    b.wash:SetVertexColor(0.55, 0.36, 0.12, 0.13)
    b.wash:Hide()
    b:SetScript("OnEnter", function(self)
        if self.off then return end
        self.wash:Show()
        if self.tipTitle then UI.Tooltip(self, self.tipTitle) end
    end)
    b:SetScript("OnLeave", function(self) self.wash:Hide(); UI.HideTooltip() end)
    M.rows[i] = b
    return b
end

-- The fields of the story's details: a label, and a line to write on
for i, fd in ipairs(FIELDS) do
    local box = { key = fd.key }
    box.label = M.details:CreateFontString(nil, "OVERLAY")
    box.label:SetJustifyH("LEFT")
    box.eb = CreateFrame("EditBox", nil, M.details)
    box.eb:SetAutoFocus(false)
    -- (a party line can be long: a raid group in the open world)
    box.max = fd.key == "party" and 600 or 160
    box.eb:SetMaxLetters(box.max)
    box.eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box.eb:SetScript("OnTabPressed", function()
        local nxt = M.boxes[(i % #FIELDS) + 1]
        if nxt then nxt.eb:SetFocus() end
    end)
    box.eb:SetScript("OnEnterPressed", function() M.SaveDetails() end)
    box.line = M.details:CreateTexture(nil, "ARTWORK")
    box.line:SetTexture(UI.SOLID_TEX)
    box.line:SetHeight(1)
    M.boxes[i] = box
end
M.detailsHead = M.details:CreateFontString(nil, "OVERLAY")
M.detailsHead:SetJustifyH("LEFT")
M.detailsHint = M.details:CreateFontString(nil, "OVERLAY")
M.detailsHint:SetJustifyH("LEFT")
M.detailsHint:SetWordWrap(true)
M.save = UI.CreateSleekButton(M.details, 90, 22, "Save details", "gold")
M.save:SetScript("OnClick", function() M.SaveDetails() end)
M.note = M.right:CreateFontString(nil, "OVERLAY")
M.note:SetJustifyH("LEFT")
M.note:SetWordWrap(true)

function M.SaveDetails()
    local st = M.story and ns.FindStory(M.story)
    if not st or not M.CanEdit(st) then return end
    local before = ns.GetBookInfo(st)
    for _, box in ipairs(M.boxes) do
        local v = (box.eb:GetText() or ""):gsub("||", "|"):match("^%s*(.-)%s*$")
        local was = tostring(before[box.key] or "")
        -- (a line longer than its box, left as it was, is not a change: it
        -- would be saved cut and marked as edited)
        local cut = was:sub(1, box.max or 160):match("^%s*(.-)%s*$")
        if v ~= was and not (#was > (box.max or 160) and v == cut) then ns.SetBookField(st.id, box.key, v) end
        box.eb:ClearFocus()
    end
    UI.SetStatus("Story details saved.", "good")
    K.CloseSpread()
    UI.RefreshStoryBook()
end

-- The words on the open pages (the way map lights the places they name)
function K.SpreadText()
    local out = {}
    for _, n in ipairs({ K.at, K.at + 1 }) do
        local pg = (K.list or {})[n]
        for _, it in ipairs(pg and pg.items or {}) do
            if type(it.text) == "string" then out[#out + 1] = ns.StripColors(it.text) end
        end
        if K.single then break end
    end
    return table.concat(out, " ")
end

-- The story the reader is on (the left page's, else the right page's)
function K.CurrentStory()
    local list = K.list or {}
    for _, n in ipairs({ K.at, K.at + 1 }) do
        local pg = list[n]
        if pg and pg.storyId then return ns.FindStory(pg.storyId) end
        if K.single then break end
    end
    return nil
end

-- Lay the spread's pages over the book's (one page: the list above the
-- details on it)
local function Place()
    local l, r = K.pages[1], K.pages[2]
    M.left:ClearAllPoints()
    M.left:SetAllPoints(l)
    K.Paper(M.left.bg, false)
    M.right:ClearAllPoints()
    if K.single then
        M.right:Hide()
        M.left.light:SetTexCoord(0, 1, 0, 1)
        M.left.light:SetAlpha(l.light:GetAlpha() or 0.6)
    else
        M.right:SetAllPoints(r)
        K.Paper(M.right.bg, true)
        M.right:Show()
        M.left.light:SetTexCoord(1, 0, 0, 1)
        M.left.light:SetAlpha(l.light:GetAlpha() or 1)
        M.right.light:SetTexCoord(0, 1, 0, 1)
        M.right.light:SetAlpha(r.light:GetAlpha() or 1)
    end
    M.back:ClearAllPoints()
    M.back:SetPoint("BOTTOMLEFT", M.left, "BOTTOMLEFT", 10, 5)
end

-- the left page's lines: heads and rows from the top
-- the run's way: beside the old book, or (Pass 1e) in the reader's
-- drawer while the book is seated on the spread (K.seatWay)
function K.SeeWay(run, st)
    if K.seat and K.seatWay then
        K.CloseSpread()
        return K.seatWay(st)
    end
    UI.OpenWay(run, { lit = K.SpreadText(), story = st, beside = true })
end
local WriteList
function WriteList(st, onePage)
    for _, b in ipairs(M.rows) do b:Hide() end
    for _, h in ipairs(M.heads) do h:Hide() end
    local pad = BT.pad
    local size = math.max(12, (K.size or BT.type.body) - 1)
    local rowH = size + 10
    local x, y = pad.x - 6, -pad.top
    local w = (K.pageW or 300) - pad.x - pad.gutter + 8
    local nr, nh = 0, 0
    local function H(text, big)
        nh = nh + 1
        local h = Head(nh)
        Font(h, big and "title" or "italic", big and BT.type.smallTitle or size)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", M.left, "TOPLEFT", x + 6, y)
        h:SetWidth(w - 6)
        h:SetText(text)
        h:Show()
        y = y - (big and BT.type.smallTitle + 10 or size + 8)
    end
    local function R(text, fn, kind, tip, disabled)
        nr = nr + 1
        local b = Row(nr)
        Font(b.label, "body", size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", M.left, "TOPLEFT", x, y)
        b:SetSize(w, rowH)
        b.off = disabled and true or false
        b.label:SetText(Inked(text, disabled and "muted" or (kind == "danger" and "head" or nil)))
        b.tipTitle, b.tipText = tip and (GOLD .. text .. "|r") or nil, tip
        b:SetScript("OnClick", function(self) if not self.off then fn(self) end end)
        b:Show()
        y = y - rowH
    end
    H(Inked("Book menu", "head"), true)
    if st and st.example then
        H(Inked("An example book. It leaves when the guide ends.", "muted"))
        R("Read outside the game", function() UI.ShowViewerPath() end)
    elseif st then
        H(Inked("This story: ", "muted") .. Inked(B.Cut(ns.StripColors(ns.GetBookInfo(st).name or ""), 30)))
        if B.CHRONICLES then R("Add to a chronicle...", function(self) S.OpenChronicleMenu(self, st.id) end) end
        R("Share with a friend...", function(self) B.ShareWithFriend(st, self) end)
        R("Copy share code", function() B.CopyShareCode(st) end)
        R("Move to shelf...", function(self) S.OpenShelfMenu(self, nil, st.id) end)
        R("Share as plain text", function() B.Share(st) end)
        R("Read outside the game", function() UI.ShowViewerPath() end)
        R("Copy for viewer", function() B.CopyForViewer(st) end)
        if not ns.ScreenshotFormatOK() then R("Use JPG screenshots", function() B.UseJpg() end) end
        if onePage and M.CanEdit(st) then R("Edit details", function() M.ShowDetails(st, true) end) end
        -- 1.0.1: a friend's book shows the map it came with
        if st.shared and ns.StoryMapRun(st) then
            R("See the way", function() K.SeeWay(ns.StoryMapRun(st), st) end)
        end
        if not st.shared then
            R("Re-import", function() B.ReImport(st) end)
            -- 0.8.0: only when this PC still has the run with the same Run ID
            if ns.StoryRun(st) then
                R("Open the run", function() B.OpenRun(st) end)
                -- 0.8.1 part 8: the run's map, with the places of the open pages lit
                R("See the way", function() K.SeeWay(ns.StoryRun(st), st) end)
                -- 0.8.3: one book, two writers
                R("Write it again with the built-in writer", function() B.WriteAgain(st) end)
                R("Tell it richer with your own storyteller", function() B.TellRicher(st) end)
            elseif st.seasonId or st.volumeId then
                -- (1.1.0: a season's book has no run, only its visits; 1.4: a solo volume the same)
                R("Tell it richer with your own storyteller", function() B.TellRicher(st) end)
            end
        end
        -- (Pass 1e: on the spread the old top bar is gone; its music switch is here)
        if K.seat and K.musicBtn then
            R("Music: " .. (ns.Get("bookMusic") and "on" or "off"), function()
                K.musicBtn:GetScript("OnClick")(K.musicBtn)
                WriteList(st, onePage)
            end)
        end
        R("Delete story", function() B.DeleteStory(st) end, "danger")
    end
    local open = ns.state.bookOpen
    if B.CHRONICLES and open and open.kind == "chronicle" then
        local c = ns.FindChronicle(open.id)
        if c then
            y = y - 6
            H(Inked("This chronicle: ", "muted") .. Inked(B.Cut(c.title, 26)))
            R("Rename", function()
                UI.AskLine({
                    title = GOLD .. "Rename chronicle|r",
                    sub = "|cffb0bac5Now: " .. c.title .. " (up to " .. ns.CHRONICLE_TITLE_MAX .. " letters).|r",
                    placeholder = c.title,
                    okText = "Rename",
                    onAccept = function(text) ns.RenameChronicle(c.id, text) end,
                })
            end)
            R("Change color", function() ns.CycleChronicleColor(c.id) end)
            local list = ns.GetChronicles()
            R("Move left on the shelf", function() ns.MoveChronicle(c.id, -1) end, nil, nil, list[1] == c)
            R("Move right on the shelf", function() ns.MoveChronicle(c.id, 1) end, nil, nil, list[#list] == c)
            R("Delete chronicle...", function()
                UI.ShowPrompt("|cffffd100Delete the chronicle \"" .. c.title .. "\"?|r\n|cffd7c4a3Its stories stay on the shelf as loose stories.|r",
                    "|cffa0302aDelete chronicle|r", function()
                        K.CloseSpread()
                        ns.DeleteChronicle(c.id)
                        ns.state.bookView = "SHELF"
                        UI.SetStatus("Chronicle deleted. Its stories are on the shelf as loose stories.", "good")
                        UI.RefreshStoryBook()
                    end,
                    "Keep it", nil)
            end, "danger")
        end
    end
    M.count = nr
end

-- The story's details on a page: `page` is the frame they are written on
local function WriteDetails(st, page)
    local pad = BT.pad
    local size = math.max(12, (K.size or BT.type.body) - 1)
    M.details:ClearAllPoints()
    M.details:SetPoint("TOPLEFT", page, "TOPLEFT", page == M.right and pad.gutter or pad.x, -pad.top)
    M.details:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -(page == M.right and pad.x or pad.gutter), pad.bottom)
    local w = (K.pageW or 300) - pad.x - pad.gutter
    Font(M.detailsHead, "title", BT.type.smallTitle)
    M.detailsHead:SetText(Inked("The story's details", "head"))
    M.detailsHead:ClearAllPoints()
    M.detailsHead:SetPoint("TOPLEFT", 0, 0)
    Font(M.detailsHint, "italic", size - 1)
    M.detailsHint:SetWidth(w)
    M.detailsHint:SetText(Inked("Empty a line to use the run's own again.", "muted"))
    M.detailsHint:ClearAllPoints()
    M.detailsHint:SetPoint("TOPLEFT", 0, -(BT.type.smallTitle + 8))
    local y = BT.type.smallTitle + 8 + size + 12
    local info = ns.GetBookInfo(st)
    local style = K.Style()
    for i, box in ipairs(M.boxes) do
        Font(box.label, "italic", size - 2)
        box.label:SetText(Inked(FIELDS[i].label, "muted"))
        box.label:ClearAllPoints()
        box.label:SetPoint("TOPLEFT", 0, -y)
        Font(box.eb, "body", size)
        box.eb:SetTextColor(style.body[1], style.body[2], style.body[3])
        box.eb:ClearAllPoints()
        box.eb:SetPoint("TOPLEFT", 0, -(y + size - 2))
        box.eb:SetSize(w, size + 8)
        box.eb:SetText(tostring(info[box.key] or ""))
        if box.eb.SetCursorPosition then box.eb:SetCursorPosition(0) end
        box.line:SetVertexColor(style.body[1], style.body[2], style.body[3], 0.45)
        box.line:ClearAllPoints()
        box.line:SetPoint("TOPLEFT", box.eb, "BOTTOMLEFT", 0, 1)
        box.line:SetPoint("TOPRIGHT", box.eb, "BOTTOMRIGHT", 0, 1)
        y = y + size * 2 + 14
    end
    M.save:ClearAllPoints()
    M.save:SetPoint("TOPLEFT", 0, -(y + 4))
    M.save:SetWidth(UI.ButtonWidth(M.save))
    M.details:Show()
end

-- 1.0 (the author, 4 Dec): only the one with the recording changes a
-- book's details; a friend's shared book (or one whose run is gone from
-- this PC) is read as it came
function M.CanEdit(st)
    return type(st) == "table" and not st.example and ns.StoryRun and ns.StoryRun(st) ~= nil or false
end
M.NOT_YOURS = "Only the one who recorded this adventure can change its details."

-- Show the details where they go: the right page, or (one page) in place
-- of the list
function M.ShowDetails(st, focus)
    if K.single then
        for _, b in ipairs(M.rows) do b:Hide() end
        for _, h in ipairs(M.heads) do h:Hide() end
        WriteDetails(st, M.left)
    else
        WriteDetails(st, M.right)
    end
    M.note:Hide()
    if focus and M.boxes[1] then M.boxes[1].eb:SetFocus() end
end

-- Open the spread: the menu, and (two pages) the story's details
function K.OpenMenu(focusDetails)
    if K.busy and K.SettleLeaf then K.SettleLeaf() end
    local st = K.CurrentStory()
    M.story = st and st.id or nil
    Place()
    WriteList(st, K.single)
    M.details:Hide()
    M.note:Hide()
    if st and not st.example and M.CanEdit(st) then
        if not K.single or focusDetails then M.ShowDetails(st, focusDetails) end
    elseif not K.single then
        -- no story here (a chronicle's title page, or the example book)
        local pad = BT.pad
        Font(M.note, "italic", math.max(12, (K.size or BT.type.body) - 1))
        M.note:ClearAllPoints()
        M.note:SetPoint("TOPLEFT", M.right, "TOPLEFT", pad.gutter, -pad.top)
        M.note:SetWidth((K.pageW or 300) - pad.x - pad.gutter)
        M.note:SetText(Inked((st and st.example and "The example book's details are its own.")
            or (st and M.NOT_YOURS) or "Turn to a story to see its details here.", "muted"))
        M.note:Show()
    end
    K.prevBtn:Hide()
    K.nextBtn:Hide()
    spread:Show()
end

function K.CloseSpread()
    if not spread:IsShown() then return end
    for _, box in ipairs(M.boxes) do box.eb:ClearFocus() end
    spread:Hide()
end
spread:HookScript("OnHide", function()
    UI.HideTooltip()
    for _, box in ipairs(M.boxes) do box.eb:ClearFocus() end
    -- the page you were on, with its arrows
    K.prevBtn:Show()
    K.nextBtn:Show()
end)

K.menuBtn:SetScript("OnClick", function()
    if spread:IsShown() then K.CloseSpread() else K.OpenMenu() end
end)
B.root:HookScript("OnHide", function() spread:Hide() end)

-- Edit details (the shelf's menu and the old callers): the spread, with
-- the first line ready to write on
function UI.OpenStoryDetails(st)
    if not st then return end
    if not (K.frame and K.frame:IsShown()) then return end
    K.OpenMenu(true)
end
