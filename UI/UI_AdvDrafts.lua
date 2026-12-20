local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- ADVENTURES: Drafts (1.4 window, wave 3, package 3C). The runs that are
-- not books, in two groups with their own small heads, as the Journal has
-- them: those being recorded or waiting to be written, and Not bound (the
-- runs kept quiet). Each is a row on the left page: the place, the day,
-- who was there, and the same actions as the Journal's (Make the book,
-- Read the book, Delete with its real No). A row opens the run's own page
-- (the Journal's, UI_JournalRun.lua, lent here) on the right page, with a
-- way back; the left page keeps the list.
--   D.Draw() -> { live, waiting, notBound }   D.Hide()
--   D.Open(adv, live)   the run's page on the right page
--   D.Close()           the page given back;  D.PageOpen()
-- =========================================================
local D = {}
UI.advDrafts = D
local P = UI.advPlace
local A = UI.adventures
local N, Text = TL.N, TL.Text

D.HEAD_H = 30
D.ROW = { h = 58, gap = 4, pad = 8, act = 12 }
D.FOOT = 30                       -- the right page's foot (the way back)
D.SCALE = 1.25                    -- the Journal's page drawn at the book's text size
D.HEADS = { writing = "Being written", notBound = "Not bound" }
D.LIVE = "Writing now"

D.rows, D.heads = {}, {}
D.seen = {}

-- ---------------------------------------------------------
-- The left page: one scroll of heads and rows
-- ---------------------------------------------------------
local list = CreateFrame("Frame", nil, P.pageL)
list:SetAllPoints(P.pageL)
list:Hide()
D.list = list
ns.WatchFrame(list, "adventures drafts")
do
    local tpl = UI.Native.Template("UIPanelScrollFrameTemplate", nil, "ScrollFrame")
    local sc = CreateFrame("ScrollFrame", nil, list, tpl)
    sc:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
    sc:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", tpl and -24 or 0, 8)
    local body = CreateFrame("Frame", nil, sc)
    D.W = TL.LEFT.w - (tpl and 24 or 0)
    body:SetSize(D.W, 10)
    sc:SetScrollChild(body)
    sc:EnableMouseWheel(true)
    sc:SetScript("OnMouseWheel", function(self, d)
        local range = math.max(0, N(body:GetHeight()) - N(self:GetHeight()))
        self:SetVerticalScroll(math.max(0, math.min(range, N(self:GetVerticalScroll()) - d * 40)))
    end)
    D.scroll, D.body = sc, body
    D.barKind = tpl and "native scroll frame" or "wheel only"
    -- 1.4 (Build 3): the warm ribbon and bead in place of the game's bar
    if UI.WarmScroll then
        local ok, rib = pcall(UI.WarmScroll, sc)
        if ok and rib then D.warm = rib D.barKind = "warm scroll" end
    end
end

local function Head(i)
    local h = D.heads[i]
    if not h then
        h = CreateFrame("Frame", nil, D.body)
        h:SetSize(D.W, D.HEAD_H)
        h.text = Text(h, "title", 18)
        h.text:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 6)
        h.text:SetWidth(D.W)
        h.text:SetWordWrap(false)
        h.rule = h:CreateTexture(nil, "ARTWORK")
        h.rule:SetTexture(UI.SOLID_TEX)
        h.rule:SetVertexColor(TL.INK[1], TL.INK[2], TL.INK[3], 0.25)
        h.rule:SetHeight(1)
        h.rule:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 2)
        h.rule:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 2)
        D.heads[i] = h
    end
    h:ClearAllPoints()
    h:Show()
    return h
end

-- a small ink link in a row (red, underlined under the mouse)
local function Act(row, onClick)
    local b = TL.WordLink(row, 60, 20, "", onClick)
    TL.Font(b.text, "italic", 13)
    b:Hide()
    return b
end
local function SetAct(b, label)
    TL.Font(b.text, "italic", 13)
    b.SetLabel(label)
    b:SetWidth(math.max(30, math.ceil(TL.Unbounded(b.text)) + 6))
    b:Show()
end

-- one row's look (the place or title, the line under it, the wash under
-- the mouse, the crimson mark at its left): the drafts and the List view
-- of the bookcase (1.4 Build 3) both lay their rows with it
local function NewRow(parent, w, h)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(w, h)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.wash = r:CreateTexture(nil, "BACKGROUND")
    r.wash:SetAllPoints()
    r.wash:SetTexture(UI.SOLID_TEX)
    r.wash:SetVertexColor(0.85, 0.62, 0.20, 0.12)
    r.wash:Hide()
    r.mark = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.mark:SetTexture(UI.SOLID_TEX)
    r.mark:SetVertexColor(0.54, 0.16, 0.10, 0.85)
    r.mark:SetWidth(3)
    r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -4)
    r.mark:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 4)
    r.mark:Hide()
    r.place = Text(r, "title", 16)
    r.place:SetPoint("TOPLEFT", r, "TOPLEFT", D.ROW.pad, -6)
    r.place:SetWordWrap(false)
    r.line = Text(r, "body", 13)
    r.line:SetPoint("TOPLEFT", r.place, "BOTTOMLEFT", 0, -4)
    r.line:SetWordWrap(false)
    return r
end
D.NewRow = NewRow

local function Row(i)
    local r = D.rows[i]
    if r then r:ClearAllPoints() r:Show() return r end
    r = NewRow(D.body, D.W, D.ROW.h)
    r.del = Act(r, function(self) D.Delete(self:GetParent().adv) end)
    r.del:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -6)
    r.make = Act(r, function(self) D.Make(self:GetParent().adv, self) end)
    r.make:SetPoint("RIGHT", r.del, "LEFT", -D.ROW.act, 0)
    r.read = Act(r, function(self) D.Read(self:GetParent().adv) end)
    r.read:SetPoint("RIGHT", r.del, "LEFT", -D.ROW.act, 0)
    r:SetScript("OnEnter", function(self) self.wash:Show() end)
    r:SetScript("OnLeave", function(self) if D.openId ~= (self.adv and self.adv.id) then self.wash:Hide() end end)
    r:SetScript("OnClick", function(self, button)
        if not self.adv then return end
        if button == "RightButton" and not self.live and A and A.RunMenu then A.RunMenu(self, self.adv) return end
        D.Open(self.adv, self.live)
    end)
    if i == 1 then TL.WatchClick(r, "adventures draft row") end
    D.rows[i] = r
    r:Show()
    return r
end

-- the line under a row's place: the day, then who was there
local function First(name) return (tostring(name or ""):match("^(%S+)")) or tostring(name or "") end
function D.RowLine(adv, live)
    local bits = {}
    local t = tonumber(adv.startTime) or ns.StampTime(adv.startDate)
    if live then
        bits[#bits + 1] = D.LIVE
    elseif t and ns.FriendlyDay then
        bits[#bits + 1] = (ns.FriendlyDay(t))
    end
    local f = ns.BookFacts(adv)
    local names = {}
    for _, n in ipairs(f.friends or {}) do names[#names + 1] = First(ns.ShortName and ns.ShortName(n) or n) end
    if #names > 0 then
        local who = #names == 1 and names[1] or (table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names])
        bits[#bits + 1] = "with " .. who
    end
    return table.concat(bits, ", ")
end

-- ---------------------------------------------------------
-- The actions (the Journal's own, each asks where it asks there)
-- ---------------------------------------------------------
function D.Make(adv, anchor)
    if type(adv) ~= "table" then return false end
    -- (no book is ever made for solo play: My Journey keeps it)
    if ns.MintsBook and not ns.MintsBook(adv) then return false end
    if adv.capture == "quiet" then
        local id, why = ns.MakeQuietBook(adv.id)
        if id and UI.OpenChronicle then UI.OpenChronicle(id)
        elseif not id and UI.SetStatus then UI.SetStatus(why or "No book was made.", "error") end
        return id ~= nil
    end
    if A and A.CreateMenu then A.CreateMenu(anchor, adv) return true end
    return false
end
function D.Read(adv)
    local st = adv and ns.StoryForRun(adv.id)
    if st and UI.OpenChronicle then UI.OpenChronicle(st.id) return true end
    return false
end
-- Delete asks twice (Keep is the real no both times): the Journal's question
function D.Delete(adv)
    if type(adv) ~= "table" or not (A and A.DeleteRun) then return false end
    A.DeleteRun(adv)
    return true
end

-- ---------------------------------------------------------
-- The right page: the run's own page, lent by the Journal
-- ---------------------------------------------------------
local right = CreateFrame("Frame", nil, P.pageR)
right:SetPoint("TOPLEFT", P.pageR, "TOPLEFT", 0, 0)
right:SetSize(TL.RIGHT.w, P.BODY.h - D.FOOT)
right:Hide()
D.right = right
ns.WatchFrame(right, "adventures run page")
D.back = TL.WordLink(P.pageR, 120, 24, "Close", function() D.Close() end)
D.back:SetPoint("BOTTOMRIGHT", P.pageR, "BOTTOMRIGHT", 0, 4)
D.back:Hide()
TL.WatchClick(D.back, "adventures run page close")

function D.PageOpen() return D.openId ~= nil end

function D.Open(adv, live)
    if type(adv) ~= "table" or not (A and A.LendPage) then return false end
    right:Show()
    A.LendPage(right, 0, 0, TL.RIGHT.w, P.BODY.h - D.FOOT, D.SCALE)
    -- (1.4 Build 3: the lent page scrolls on the warm ribbon too; the old
    -- Journal that owns it is no longer opened in the 1.4 window)
    if not D.pageWarm and A.body and UI.WarmScroll then
        local ok, rib = pcall(UI.WarmScroll, A.body)
        D.pageWarm = ok and rib or false
    end
    A.ShowRun(adv, live)
    D.openId, D.openLive = adv.id, live and true or false
    D.back:Show()
    for _, r in ipairs(D.rows) do
        local on = r:IsShown() and r.adv and r.adv.id == adv.id
        r.mark:SetShown(on and true or false)
        if on then r.wash:Show() else r.wash:Hide() end
    end
    D.seen.page = (live and "live " or "") .. tostring(adv.id)
    ns.Debug("ui", "adventures run page: " .. tostring(adv.id) .. (live and " (recording)" or ""))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("adventures run page", live and "recording" or "saved") end
    return true
end

function D.Close()
    local was = D.openId
    D.openId, D.openLive = nil, nil
    if A and A.ReturnPage then A.ReturnPage() end
    right:Hide()
    D.back:Hide()
    for _, r in ipairs(D.rows) do r.mark:Hide() r.wash:Hide() end
    D.seen.page = nil
    D.closedByHand = was ~= nil
    return was ~= nil
end

-- ---------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------
function D.Hide()
    if D.openId then D.Close() end
    D.closedByHand = nil
    list:Hide()
end

local function FindIn(groups, id)
    for _, g in ipairs(groups) do
        for _, e in ipairs(g) do if e.adv.id == id then return e end end
    end
    return nil
end

function D.Draw()
    local d = ns.AdventureDrafts and ns.AdventureDrafts() or { writing = {}, notBound = {} }
    list:Show()
    local y, nh, nr = 0, 0, 0
    local live, waiting = 0, 0
    for _, e in ipairs(d.writing) do if e.live then live = live + 1 else waiting = waiting + 1 end end
    for _, g in ipairs({ { key = "writing", items = d.writing }, { key = "notBound", items = d.notBound } }) do
        if #g.items > 0 then
            nh = nh + 1
            local h = Head(nh)
            h:SetPoint("TOPLEFT", D.body, "TOPLEFT", 0, -y)
            TL.Font(h.text, "title", 18)
            h.text:SetText("|cff" .. TL.RED .. D.HEADS[g.key] .. "|r")
            y = y + D.HEAD_H + 4
            for _, e in ipairs(g.items) do
                nr = nr + 1
                local r = Row(nr)
                local adv = e.adv
                r.adv, r.live = adv, e.live and true or false
                TL.Font(r.place, "title", 16)
                local place = TL.Plain(adv.instanceName or adv.zone or adv.title or "")
                if place == "" then place = TL.Plain(adv.title or "") end
                r.place:SetText("|cff" .. (e.live and TL.RED or "2f2014") .. place .. "|r")
                TL.Font(r.line, "body", 13)
                r.line:SetText("|cff" .. TL.MUTED .. D.RowLine(adv, e.live) .. "|r")
                -- the actions
                r.make:Hide() r.read:Hide() r.del:Hide()
                local right = D.W - 4
                if not e.live then
                    SetAct(r.del, "Delete")
                    right = right - N(r.del:GetWidth()) - D.ROW.act
                    if ns.StoryForRun(adv.id) then
                        SetAct(r.read, "Read the book")
                        right = right - N(r.read:GetWidth()) - D.ROW.act
                    elseif ns.BookWorthy(adv) and (not ns.MintsBook or ns.MintsBook(adv)) then
                        SetAct(r.make, "Make the book")
                        right = right - N(r.make:GetWidth()) - D.ROW.act
                    end
                end
                r.place:SetWidth(math.max(80, right - D.ROW.pad))
                r.line:SetWidth(D.W - 2 * D.ROW.pad)
                r:SetPoint("TOPLEFT", D.body, "TOPLEFT", 0, -y)
                y = y + D.ROW.h + D.ROW.gap
            end
            y = y + 10
        end
    end
    y = D.DrawSolo(d.solo or {}, y)
    for i = nh + 1, #D.heads do D.heads[i]:Hide() end
    for i = nr + 1, #D.rows do D.rows[i]:Hide() D.rows[i].adv = nil end
    D.body:SetHeight(math.max(10, y))
    D.seen = { live = live, waiting = waiting, notBound = #d.notBound, writing = #d.writing, page = D.seen.page,
               solo = #(d.solo or {}), soloOpen = D.soloOpen and true or false }
    -- the run's page: still there, or put away; the first row's when none
    -- was chosen (unless the page was closed by hand)
    if D.openId then
        local e = FindIn({ d.writing, d.notBound }, D.openId)
        if e then D.Open(e.adv, e.live) else D.Close() end
    end
    if not D.openId and not D.closedByHand then
        local e = d.writing[1] or d.notBound[1]
        if e then D.Open(e.adv, e.live) end
    end
    local line = string.format("%d recording (%d live, %d waiting), %d not bound, %d days on your own (%s), %s",
        live + waiting, live, waiting, #d.notBound, #(d.solo or {}), D.soloOpen and "open" or "closed", D.barKind)
    if line ~= D.seenLine then
        D.seenLine = line
        ns.Debug("ui", "adventures drafts: " .. line)
    end
    if ns.SelfCheckNote then ns.SelfCheckNote("adventures drafts", line) end
    return { writing = #d.writing, notBound = #d.notBound, live = live, waiting = waiting, solo = #(d.solo or {}) }
end

-- ---------------------------------------------------------
-- (Round B1, audit A16) Days on your own: the solo recordings that never
-- became books (before My Journey they had no home at all). A last, quiet
-- group, closed until its head is clicked; each row can only be deleted,
-- never made into a book. Delete and Delete all ask twice, with Keep as the
-- real no; Escape or closing keeps them.
-- ---------------------------------------------------------
D.SOLO = { head = "Days on your own", line = "Days on your own, never bound as books.", h = 40 }
D.soloOpen = false
D.soloRows = {}

local soloHead = CreateFrame("Button", nil, D.body)
soloHead:SetSize(D.W, D.HEAD_H)
soloHead:Hide()
soloHead.text = Text(soloHead, "title", 16)
soloHead.text:SetPoint("BOTTOMLEFT", soloHead, "BOTTOMLEFT", 0, 6)
soloHead.text:SetWordWrap(false)
soloHead.rule = soloHead:CreateTexture(nil, "ARTWORK")
soloHead.rule:SetTexture(UI.SOLID_TEX)
soloHead.rule:SetVertexColor(TL.INK[1], TL.INK[2], TL.INK[3], 0.25)
soloHead.rule:SetHeight(1)
soloHead.rule:SetPoint("BOTTOMLEFT", soloHead, "BOTTOMLEFT", 0, 2)
soloHead.rule:SetPoint("BOTTOMRIGHT", soloHead, "BOTTOMRIGHT", 0, 2)
soloHead.wash = soloHead:CreateTexture(nil, "BACKGROUND")
soloHead.wash:SetAllPoints()
soloHead.wash:SetTexture(UI.SOLID_TEX)
soloHead.wash:SetVertexColor(0.85, 0.62, 0.20, 0.10)
soloHead.wash:Hide()
soloHead:SetScript("OnEnter", function(self) self.wash:Show() end)
soloHead:SetScript("OnLeave", function(self) self.wash:Hide() end)
soloHead:SetScript("OnClick", function() D.ToggleSolo() end)
soloHead.all = Act(soloHead, function() D.DeleteAllSolo() end)
soloHead.all:SetPoint("BOTTOMRIGHT", soloHead, "BOTTOMRIGHT", -4, 6)
soloHead.quiet = Text(D.body, "italic", 13)
soloHead.quiet:SetWordWrap(false)
soloHead.quiet:Hide()
D.soloHead = soloHead
TL.WatchClick(soloHead, "adventures days on your own")

local function SoloRow(i)
    local r = D.soloRows[i]
    if r then r:ClearAllPoints() r:Show() return r end
    r = NewRow(D.body, D.W, D.SOLO.h)
    r:RegisterForClicks()
    r.del = Act(r, function(self) D.DeleteSolo(self:GetParent().adv) end)
    r.del:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -6)
    r:SetScript("OnEnter", function(self) self.wash:Show() end)
    r:SetScript("OnLeave", function(self) self.wash:Hide() end)
    D.soloRows[i] = r
    r:Show()
    return r
end

function D.ToggleSolo(open)
    if open == nil then open = not D.soloOpen end
    D.soloOpen = open and true or false
    if list:IsShown() then D.Draw() end
    return D.soloOpen
end

-- lays the group from `y`; returns the next y
function D.DrawSolo(solo, y)
    D.soloList = solo
    local n = #solo
    for i = 1, #D.soloRows do D.soloRows[i]:Hide() D.soloRows[i].adv = nil end
    soloHead.quiet:Hide()
    if n == 0 then soloHead:Hide() return y end
    soloHead:ClearAllPoints()
    soloHead:SetPoint("TOPLEFT", D.body, "TOPLEFT", 0, -y)
    soloHead:Show()
    TL.Font(soloHead.text, "title", 16)
    soloHead.text:SetText("|cff" .. TL.MUTED .. (D.soloOpen and "- " or "+ ") .. D.SOLO.head .. " (" .. n .. ")|r")
    soloHead.all:Hide()
    local right = D.W
    if D.soloOpen then
        SetAct(soloHead.all, "Delete all")
        right = right - N(soloHead.all:GetWidth()) - D.ROW.act
    end
    soloHead.text:SetWidth(math.max(80, right))
    y = y + D.HEAD_H + 4
    if not D.soloOpen then return y end
    TL.Font(soloHead.quiet, "italic", 13)
    soloHead.quiet:SetText("|cff" .. TL.MUTED .. D.SOLO.line .. "|r")
    soloHead.quiet:SetWidth(D.W - 2 * D.ROW.pad)
    soloHead.quiet:ClearAllPoints()
    soloHead.quiet:SetPoint("TOPLEFT", D.body, "TOPLEFT", D.ROW.pad, -y)
    soloHead.quiet:Show()
    y = y + 22
    for i, adv in ipairs(solo) do
        local r = SoloRow(i)
        r.adv = adv
        TL.Font(r.place, "title", 15)
        local place = TL.Plain(adv.zone or adv.instanceName or adv.title or "")
        if place == "" then place = "A day on your own" end
        r.place:SetText("|cff2f2014" .. place .. "|r")
        TL.Font(r.line, "body", 13)
        r.line:SetText("|cff" .. TL.MUTED .. D.RowLine(adv, false) .. "|r")
        SetAct(r.del, "Delete")
        r.place:SetWidth(math.max(80, D.W - N(r.del:GetWidth()) - D.ROW.act - 2 * D.ROW.pad))
        r.line:SetWidth(D.W - 2 * D.ROW.pad)
        r:SetPoint("TOPLEFT", D.body, "TOPLEFT", 0, -y)
        y = y + D.SOLO.h + D.ROW.gap
    end
    return y + 10
end

local function Ask(first, second, onYes)
    if A and A.AskTwice then
        -- (a plain dark "Delete": no red button)
        A.AskTwice(first, second, "Delete", onYes)
        return true
    end
    return false
end

function D.DeleteSolo(adv)
    if type(adv) ~= "table" or not adv.id then return false end
    local id = adv.id
    local name = ns.StripColors and ns.StripColors(tostring(adv.zone or adv.title or "this day")) or tostring(adv.zone or "this day")
    return Ask("|cffffd100Delete your day on your own in " .. name .. "?|r\n|cffd7c4a3It was never bound as a book.|r",
        "|cffffd100Really delete it?|r\n|cffd7c4a3Once it is gone, this can't be brought back.|r",
        function()
            local n = ns.DeleteRuns and ns.DeleteRuns({ id }) or 0
            ns.Debug("ui", "days on your own: deleted " .. n)
            if list:IsShown() then D.Draw() end
        end)
end

function D.DeleteAllSolo()
    local ids = {}
    for _, adv in ipairs(D.soloList or {}) do if type(adv) == "table" and adv.id then ids[#ids + 1] = adv.id end end
    if #ids == 0 then return false end
    local n = #ids
    local what = n == 1 and "1 day on your own" or (n .. " days on your own")
    return Ask("|cffffd100Delete all " .. what .. "?|r\n|cffd7c4a3None of them was ever bound as a book.|r",
        "|cffffd100Really delete all " .. what .. "?|r\n|cffd7c4a3Once they are gone, they can't be brought back.|r",
        function()
            local done = ns.DeleteRuns and ns.DeleteRuns(ids) or 0
            ns.Debug("ui", "days on your own: deleted " .. done .. " of " .. n)
            if list:IsShown() then D.Draw() end
        end)
end

-- (the place put away: the run's page goes back to the Journal)
P.host:HookScript("OnHide", function() if D.openId then D.Close() end D.closedByHand = nil end)

-- =========================================================
-- 1.4 (Build 3): the List view of the bookcase. The books of the shelf in
-- view, in its order, as rows of the same look across the two pages of
-- the sheet (D.LIST_ROWS a page), with "<", "n / N" and ">" at the right
-- page's foot. A row opens the book; an unread one carries the crimson
-- mark; the mouse shows the book's slip.
-- =========================================================
D.LIST_ROWS = 12
D.bookRows = {}
D.listPage = 1

local listFoot = CreateFrame("Frame", nil, P.pageR)
listFoot:SetSize(TL.RIGHT.w, D.FOOT)
listFoot:SetPoint("BOTTOMLEFT", P.pageR, "BOTTOMLEFT", 0, 0)
listFoot:Hide()
D.listFoot = listFoot
listFoot.prev = TL.WordLink(listFoot, 30, 24, "<", function() D.TurnList(-1) end)
listFoot.next = TL.WordLink(listFoot, 30, 24, ">", function() D.TurnList(1) end)
listFoot.mid = Text(listFoot, "body", 13, "CENTER")
listFoot.mid:SetPoint("CENTER", listFoot, "CENTER", 0, 0)
listFoot.prev:SetPoint("RIGHT", listFoot.mid, "LEFT", -10, 0)
listFoot.next:SetPoint("LEFT", listFoot.mid, "RIGHT", 10, 0)

-- (Round B1) one ledger row: the place's own picture at the left, the
-- title in the strong face with a NEW or ALPHA tag, a second line of facts,
-- the day over the party at the right, a sepia hairline under it
D.LEDGER = { icon = 20, iconGap = 8, right = 92, tagGap = 6, hair = { 0.620, 0.518, 0.384, 0.25 },
    muted = "6b5236", ember = "d9702e", crimson = "9e2323", title = "2f2014" }
-- the kind word where the place's picture does not tell it (in character
-- later: "Below ground", "A raid night", "Together", "On your own")
D.KIND_WORD = { dungeon = "Dungeon", raid = "Raid", party = "Party", world = "Solo" }

local function BookRow(i)
    local r = D.bookRows[i]
    if r then r:ClearAllPoints() return r end
    local page = i <= D.LIST_ROWS and P.pageL or P.pageR
    local w = i <= D.LIST_ROWS and TL.LEFT.w or TL.RIGHT.w
    r = NewRow(page, w, D.BookRowH())
    local LG = D.LEDGER
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(LG.icon, LG.icon)
    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", D.ROW.pad, -8)
    r.place:ClearAllPoints()
    r.place:SetPoint("TOPLEFT", r, "TOPLEFT", D.ROW.pad + LG.icon + LG.iconGap, -6)
    r.tag = Text(r, "label", 12)
    r.tag:SetWordWrap(false)
    r.tag:SetPoint("LEFT", r.place, "RIGHT", LG.tagGap, 0)
    r.day = Text(r, "body", 13, "RIGHT")
    r.day:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -7)
    r.day:SetWordWrap(false)
    r.party = Text(r, "body", 13, "RIGHT")
    r.party:SetPoint("TOPRIGHT", r.day, "BOTTOMRIGHT", 0, -4)
    r.party:SetWordWrap(false)
    r.hair = r:CreateTexture(nil, "ARTWORK")
    r.hair:SetTexture(UI.SOLID_TEX)
    r.hair:SetVertexColor(LG.hair[1], LG.hair[2], LG.hair[3], LG.hair[4])
    r.hair:SetHeight(1)
    r.hair:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
    r.hair:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
    -- (a group head of the list uses the same row: Cinzel, no picture)
    r.head = Text(r, "label", 13)
    r.head:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", D.ROW.pad, 6)
    r.head:SetWordWrap(false)
    r.head:Hide()
    r:SetScript("OnEnter", function(self)
        if not self.st then return end
        self.wash:Show()
        local C = UI.shelf and UI.shelf.close
        if C and C.BookSlip then C.BookSlip(self, self.st) end
    end)
    r:SetScript("OnLeave", function(self) self.wash:Hide() if UI.HideTooltip then UI.HideTooltip() end end)
    r:SetScript("OnClick", function(self, button)
        local C = UI.shelf and UI.shelf.close
        if not (self.st and C) then return end
        if button == "RightButton" then
            if UI.shelf.OpenShelfMenu then UI.shelf.OpenShelfMenu(self, nil, self.st.id) end
            return
        end
        C.OpenBook(self.st)
    end)
    if i == 1 then TL.WatchClick(r, "adventures list row") end
    D.bookRows[i] = r
    return r
end

-- How long, as the stand says it ("47m", "1h 47m")
function D.Dur(secs)
    secs = tonumber(secs)
    if not secs or secs < 60 then return nil end
    local m = math.floor(secs / 60)
    if m < 60 then return m .. "m" end
    return math.floor(m / 60) .. "h" .. (m % 60 > 0 and (" " .. (m % 60) .. "m") or "")
end

-- Whether a book's own picture tells its kind: a dungeon's or a raid's
-- own picture does; the plain dungeon, raid and road pictures and a
-- zone's terrain do not
local GENERIC = { dungeon = true, raid = true, journey = true }
function D.PictureTells(st, path)
    if type(path) ~= "string" then return false end
    local kind = st and st.kind
    if kind ~= "dungeon" and kind ~= "raid" then return false end
    local key = path:match("([^\\/]+)%.png$")
    return key ~= nil and not GENERIC[key]
end

-- The second line's parts, from facts only: the kind word where the
-- picture does not tell it, the place unless the title starts with it,
-- then how long, bosses, falls, then up to two friends' first names
function D.LedgerParts(st, kindWord)
    local parts = {}
    if kindWord then parts[#parts + 1] = kindWord end
    local f = ns.BookFacts(st)
    local place = tostring(f.place or "")
    local title = TL.Plain(st.title or ""):lower()
    if place ~= "" and title:sub(1, #place) ~= place:lower() then parts[#parts + 1] = place end
    local n = ns.BookLedgerNumbers and ns.BookLedgerNumbers(st) or {}
    local dur = D.Dur(n.secs)
    if dur then parts[#parts + 1] = dur end
    if n.bosses then parts[#parts + 1] = n.bosses == 1 and "1 boss" or (n.bosses .. " bosses") end
    if n.falls then parts[#parts + 1] = (n.falls == 0 and "No falls") or (n.falls == 1 and "1 fall") or (n.falls .. " falls") end
    local names = {}
    for _, nm in ipairs(n.friends or {}) do names[#names + 1] = First(ns.ShortName and ns.ShortName(nm) or nm) end
    if #names > 0 then
        local who
        if #names == 1 then who = names[1]
        elseif #names == 2 then who = names[1] .. " and " .. names[2]
        elseif #names == 3 then who = names[1] .. ", " .. names[2] .. " and 1 other"
        else who = names[1] .. ", " .. names[2] .. " and " .. (#names - 2) .. " others" end
        parts[#parts + 1] = "with " .. who
    end
    return parts
end

-- The head of a group in the list, following Arrange By
function D.HeadWord(g, mode)
    local C = UI.shelf and UI.shelf.close
    if not (g and C and C.GroupRowName) or mode == "MANUAL" then return nil end
    local name = C.GroupRowName(g, mode)
    if not name or name == "" then return nil end
    return name:upper()
end

function D.BookRowH()
    return math.floor((P.BODY.h - D.FOOT) / D.LIST_ROWS)
end

function D.HideBooks()
    for _, r in ipairs(D.bookRows) do r:Hide() r.st = nil end
    listFoot:Hide()
    D.listShown = false
end

function D.TurnList(dir)
    local to = math.max(1, math.min(D.listPages or 1, (D.listPage or 1) + (dir or 1)))
    if to == D.listPage then return false end
    D.listPage = to
    if D.listBooks then D.DrawBooks(D.listBooks, to) end
    if ns.FX and ns.FX.Sound then ns.FX.Sound("page_turn") end
    return true
end

-- Draws `books` (in order; an entry { head = "THIS WEEK" } is a group's
-- compact head) from page `page`; returns the page shown
function D.DrawBooks(books, page, unread)
    books = books or {}
    D.listBooks, D.listUnread = books, unread or D.listUnread or {}
    local per = 2 * D.LIST_ROWS
    D.listPages = math.max(1, math.ceil(#books / per))
    page = math.max(1, math.min(page or D.listPage or 1, D.listPages))
    D.listPage = page
    local h = D.BookRowH()
    local first = (page - 1) * per
    local LG = D.LEDGER
    local seen = { heads = 0, icons = 0, kinds = 0, alphas = 0, news = 0, lines = {} }
    for i = 1, per do
        local e = books[first + i]
        local r = BookRow(i)
        if e then
            local left = i <= D.LIST_ROWS
            local k = left and i or (i - D.LIST_ROWS)
            local w = left and TL.LEFT.w or TL.RIGHT.w
            r:SetSize(w, h - 2)
            r:SetPoint("TOPLEFT", left and P.pageL or P.pageR, "TOPLEFT", 0, -(k - 1) * h)
            r.wash:Hide()
            if e.head then
                r.st = nil
                for _, x in ipairs({ r.icon, r.place, r.line, r.tag, r.day, r.party, r.mark }) do x:Hide() end
                TL.Font(r.head, "label", 13)
                r.head:SetText("|cff" .. TL.RED .. e.head .. "|r")
                r.head:SetWidth(w - 2 * D.ROW.pad)
                r.head:Show()
                seen.heads = seen.heads + 1
            else
                local st = e
                r.st = st
                r.head:Hide()
                -- the place's own picture, cropped clean
                local path = ns.GetAdventureIcon and ns.GetAdventureIcon(st) or nil
                if path then
                    r.icon:SetTexture(path)
                    r.icon:SetTexCoord(ns.IconCoords(path))
                    r.icon:Show()
                    seen.icons = seen.icons + 1
                else
                    r.icon:Hide()
                end
                local kw = ns.BookKindWord and ns.BookKindWord(st) or "party"
                local kindWord = (not D.PictureTells(st, path)) and D.KIND_WORD[kw] or nil
                r.kindWord, r.iconPath = kindWord, path
                if kindWord then seen.kinds = seen.kinds + 1 end
                -- the right column: the day over the party
                local day = ""
                local t = ns.BookFacts(st).time
                if t and date and ns.ShortDay then day = ns.ShortDay(date("%Y-%m-%d %H:%M", t)) or "" end
                TL.Font(r.day, "body", 13)
                r.day:SetText("|cff" .. LG.muted .. day .. "|r")
                r.day:Show()
                TL.Font(r.party, "body", 13)
                local pw = ns.PartyWords and ns.PartyWords(st) or ""
                r.party:SetText("|cff" .. LG.muted .. (pw ~= "" and (pw:gsub("^%l", string.upper)) or "") .. "|r")
                r.party:Show()
                -- the tag: ALPHA on a raid night, else NEW on an unread book
                local isNew = D.listUnread[st.id] and true or false
                local tagWord = (kw == "raid" and "ALPHA") or (isNew and "NEW") or nil
                if tagWord == "ALPHA" and isNew then tagWord = "NEW  |cff" .. LG.ember .. "ALPHA" end
                TL.Font(r.tag, "label", 12)
                r.tag:SetText(tagWord and ("|cff" .. (tagWord:find("^NEW") and LG.crimson or LG.ember) .. tagWord .. "|r") or "")
                r.tag:SetShown(tagWord ~= nil)
                if kw == "raid" then seen.alphas = seen.alphas + 1 end
                if isNew then seen.news = seen.news + 1 end
                local tagW = tagWord and (math.ceil(TL.Unbounded(r.tag)) + LG.tagGap) or 0
                -- the title: whole words that fit, never under the right column
                local textX = D.ROW.pad + LG.icon + LG.iconGap
                local room = math.max(40, w - textX - LG.right - tagW - 6)
                TL.Font(r.place, "strong", 16)
                local title = TL.Plain(st.title or "Adventure")
                local shown = ns.ShortWords and ns.ShortWords(title, function(x)
                    r.place:SetText(x)
                    return TL.Unbounded(r.place) <= room
                end) or title
                if shown == "" then shown = title end
                r.place:SetText("|cff" .. LG.title .. shown .. "|r")
                r.place:SetWidth(math.min(room, math.ceil(TL.Unbounded(r.place)) + 2))
                r.titleShown = shown
                -- the second line: parts dropped from the end until it fits
                local lroom = w - textX - LG.right
                local parts = D.LedgerParts(st, kindWord)
                TL.Font(r.line, "body", 13)
                r.line:ClearAllPoints()
                r.line:SetPoint("TOPLEFT", r, "TOPLEFT", textX, -30)
                local text = table.concat(parts, ", ")
                while #parts > 1 do
                    r.line:SetText(text)
                    if TL.Unbounded(r.line) <= lroom then break end
                    table.remove(parts)
                    text = table.concat(parts, ", ")
                end
                r.line:SetText("|cff" .. LG.muted .. text .. "|r")
                r.line:SetWidth(lroom)
                r.lineText = text
                seen.lines[#seen.lines + 1] = text
                r.mark:SetShown(isNew)
                r.place:Show() r.line:Show()
            end
            r.hair:Show()
            r:Show()
        else
            r:Hide()
            r.st = nil
        end
    end
    TL.Font(listFoot.mid, "body", 13)
    listFoot.mid:SetText("|cff" .. TL.MUTED .. page .. " / " .. D.listPages .. "|r")
    listFoot.prev:SetShown(page > 1)
    listFoot.next:SetShown(page < D.listPages)
    listFoot:SetShown(D.listPages > 1)
    D.listShown = true
    D.listSeen = { rows = math.min(per, math.max(0, #books - first)), page = page, pages = D.listPages,
        heads = seen.heads, icons = seen.icons, kinds = seen.kinds, alphas = seen.alphas, news = seen.news, lines = seen.lines }
    return page
end
