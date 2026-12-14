local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE COMPANIONS WALL'S BOOKMARK TABS (1.1.0): four quiet parchment tabs
-- along the wall's top edge:
--   All            everyone on the wall
--   Pinned         the pinned
--   Nearby         in your group or standing near you right now (a
--                  teal frame); nothing is read about anyone far away
--   On the road    people who are NOT companions yet: waiting letters
--                  first, then the faces met lately, six at most, on one
--                  page. A face with a letter opens the letter.
-- The counts on the tabs are worked out again on every refresh (a pin,
-- an add or remove). The tab you left on is kept
-- while the book is open. With one or two companions the wall shows no
-- empty frames: a cozy line and "From the road lately" fill the room.
-- In character: "the ledger", "by their own fire tonight", "faces from
-- the road".
-- The wall is UI_CompanionWall.lua; the faces are drawn like list rows
-- (UI_CompanionList.lua).
-- =========================================================
local P, F = UI.companions, UI.figures
local wall = P.wall
local TABS = {
    { key = "ALL", word = "All" },
    { key = "PIN", word = "Pinned" },
    { key = "ON", word = "Nearby" },
    { key = "ROAD", word = "On the road" },
}
local ROAD_MAX = 6
local ROW_H = 40

function P.TabOf()
    local t = ns.state.companionTab
    for _, d in ipairs(TABS) do if d.key == t then return t end end
    return "ALL"
end

-- Who is near you now (from the group, target, mouse and nameplates)
local function NearSet()
    local near = {}
    for _, n in ipairs(ns.NearbyCompanions()) do near[n.key] = true end
    return near
end

-- The test a tab puts on the wall: nil for All and On the road
function P.TabKeep()
    local tab = P.TabOf()
    if tab == "PIN" then return function(_, d) return d.pinned and true or false end end
    if tab == "ON" then
        local near = NearSet()
        return function(k) return near[k] and true or false end
    end
    return nil
end

-- How many on each tab, counted fresh
function P.TabCounts()
    local near = NearSet()
    local all, pin, on = 0, 0, 0
    for k, d in pairs(RetoldDB.players) do
        if type(d) == "table" then
            all = all + 1
            if d.pinned then pin = pin + 1 end
            if near[k] then on = on + 1 end
        end
    end
    return { ALL = all, PIN = pin, ON = on }
end

-- Sorting "Recent together": the newest of the last shared book and the
-- last time you saw them, as text that sorts
function P.TogetherStamp(key, data)
    local b = ns.Bond and ns.Bond(key) or nil
    local at = math.max(tonumber(b and b.lastBookAt) or 0, (ns.StampTime and ns.StampTime(data.lastSeen)) or 0)
    return string.format("%012d", at)
end

-- What an empty wall says
function P.EmptyWords(total)
    local tab = P.TabOf()
    if total == 0 then
        return "|cffd7c4a3Your wall is empty. In a group? Click|r |cffffd100Add the whole party|r |cffd7c4a3below.|r"
    elseif tab == "PIN" and P.Trim(P.search:GetText()) == "" then
        return "|cffd7c4a3Nobody is pinned yet. The brass pin on a portrait keeps them at the top.|r"
    elseif tab == "ON" and P.Trim(P.search:GetText()) == "" then
        return "|cffd7c4a3Nobody on your wall is near you just now.|r"
    end
    return "|cffd7c4a3Nobody on your wall matches that search.|r"
end

-- ---------------------------------------------------------
-- The tabs
-- ---------------------------------------------------------
local bar = CreateFrame("Frame", nil, wall)
bar:SetPoint("TOPLEFT", 4, -2)
bar:SetPoint("TOPRIGHT", -4, -2)
bar:SetHeight(22)
P.tabBar = bar
bar:Show()
P.tabBtns = {}
local MUTED, GOLD, INK = "a08c6c", "ffd100", "d7c4a3"
local function NewTab(def)
    local b = CreateFrame("Button", nil, bar)
    b.def = def
    b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.fs:SetPoint("CENTER", 0, 1)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetTexture(UI.SOLID_TEX)
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT", 2, 0)
    b.line:SetPoint("BOTTOMRIGHT", -2, 0)
    b.line:SetVertexColor(0.54, 0.16, 0.10, 0.85)
    b.wash = b:CreateTexture(nil, "BACKGROUND")
    b.wash:SetAllPoints(b)
    b.wash:SetTexture(UI.SOLID_TEX)
    b.wash:SetVertexColor(0.79, 0.63, 0.24, 0.12)
    b.wash:Hide()
    b:SetScript("OnEnter", function(self) self.wash:Show() end)
    b:SetScript("OnLeave", function(self) self.wash:Hide() end)
    b:SetScript("OnClick", function(self) P.SetTab(self.def.key) end)
    b:Show()
    return b
end
for i, def in ipairs(TABS) do
    local b = NewTab(def)
    P.tabBtns[def.key] = b
    P.tabBtns[i] = b
end
ns.WatchFrame(bar, "companion tabs")

-- 1.2: the separate "From other addons" bookmark at the end of the row. It is
-- not a filter: the wall keeps its own tab while the right page shows
-- Ready to Pull (UI_CompanionImport.lua). Shown only when an addon it
-- can read is on, or somebody waits.
do
    local ib = NewTab({ key = "IMPORT", word = "From other addons" })
    ib:SetScript("OnClick", function() if P.import then P.import.Open() end end)
    ib.line:SetVertexColor(0.54, 0.16, 0.10, 0.85)
    P.importTab = ib
    ns.WatchFrame(ib, "import tab")
end

function P.SetTab(key)
    if ns.state.companionTab == key then return end
    ns.state.companionTab = key
    P.pageNo = 1
    if ns.SelfCheckSeen then ns.SelfCheckSeen("companion tabs", key:lower()) end
    UI.RefreshPlayersTab()
end

-- Words and counts on the tabs, and the tabs laid along the edge
function P.SyncTabs(_, total)
    local cur, counts = P.TabOf(), P.TabCounts()
    P.tabCounts = counts
    local W = bar:GetWidth() or 0
    if W < 120 then W = (wall:GetWidth() or 480) - 8 end
    -- the import bookmark stands apart at the end of the row
    local ib, importW, importOn = P.importTab, 0, false
    if ib then
        importOn = P.import and P.import.Available() or false
        if importOn then
            local waiting = ns.ImportStagedCount and ns.ImportStagedCount() or 0
            local activeI = P.mode == "IMPORT"
            ib.fs:SetText("|cff" .. (activeI and GOLD or MUTED) .. "From other addons|r" .. (waiting > 0 and ("  |cff" .. (activeI and GOLD or "b5503a") .. waiting .. "|r") or ""))
            importW = math.ceil((ib.fs:GetStringWidth() or 70) + 14)
            ib.line:SetShown(activeI)
            ib.waiting = waiting
        end
        ib:SetShown(importOn)
        W = W - (importOn and (importW + 14) or 0)
    end
    local x, gap = 0, 2
    local widths, sum = {}, 0
    for i, def in ipairs(TABS) do
        local b = P.tabBtns[i]
        local n = counts[def.key]
        local hex = def.key == cur and GOLD or MUTED
        b.fs:SetText("|cff" .. hex .. def.word .. "|r" .. (n and ("  |cff" .. (def.key == cur and INK or MUTED) .. n .. "|r") or ""))
        widths[i] = math.ceil((b.fs:GetStringWidth() or 40) + 14)
        sum = sum + widths[i] + gap
    end
    -- (a narrow book squeezes the tabs together rather than overflow)
    local k = sum > W and (W / sum) or 1
    for i, def in ipairs(TABS) do
        local b = P.tabBtns[i]
        local w = math.floor(widths[i] * k)
        b:ClearAllPoints()
        b:SetSize(w, 22)
        b:SetPoint("TOPLEFT", x, 0)
        b.line:SetShown(def.key == cur)
        x = x + w + gap
        b.tipTitle = nil
    end
    if ib and importOn then
        ib:ClearAllPoints()
        ib:SetSize(importW, 22)
        ib:SetPoint("TOPLEFT", x + 12, 0)
        if P.importTabNote ~= (importW .. "/" .. (ib.waiting or 0)) then
            P.importTabNote = importW .. "/" .. (ib.waiting or 0)
            ns.Debug("ui", string.format("import tab: shown, %d waiting, %d px wide, at x %d of a %d px row", ib.waiting or 0, importW, x + 12, math.floor(bar:GetWidth() or 0)))
            if ns.SelfCheckSeen then ns.SelfCheckSeen("import tab", "shown with " .. (ib.waiting or 0) .. " waiting") end
        end
    end
    -- the search line and the sort do nothing on the road tab
    local road = cur == "ROAD"
    P.search:SetShown(not road)
    P.sortBtn:SetShown(not road)
    if road and P.searchHint then P.searchHint:Hide() end
    if not road and P.searchHint and (P.search:GetText() or "") == "" and not P.search:HasFocus() then P.searchHint:Show() end
end

-- opening a companion from outside the wall (a letter, a book) brings their
-- tab back to All when the tab would hide them
do
    local open = UI.OpenCompanion
    function UI.OpenCompanion(key)
        local tab = P.TabOf()
        if tab ~= "ALL" then
            local d = key and RetoldDB.players[key]
            local keep = tab ~= "ROAD" and P.TabKeep()
            if not (d and keep and keep(key, d)) then ns.state.companionTab = "ALL" end
        end
        return open(key)
    end
end

-- ---------------------------------------------------------
-- The faces from the road, on the wall
-- ---------------------------------------------------------
local R = { rows = {} }
P.road = R
R.head = wall:CreateFontString(nil, "OVERLAY", "GameFontNormal")
R.head:SetJustifyH("LEFT")
R.head:Hide()
R.note = wall:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
R.note:SetJustifyH("LEFT")
R.note:SetJustifyV("TOP")
R.note:Hide()

-- Letters first, then the faces met lately; six at most
function R.Faces()
    local all = ns.NearFriends()
    local out = {}
    for _, e in ipairs(all) do if e.letter then out[#out + 1] = e end end
    local rest = {}
    for _, e in ipairs(all) do if not e.letter then rest[#rest + 1] = e end end
    table.sort(rest, function(a, b)
        local la, lb = tostring(a.rec and a.rec.last or ""), tostring(b.rec and b.rec.last or "")
        if la ~= lb then return la > lb end
        return a.key < b.key
    end)
    for _, e in ipairs(rest) do out[#out + 1] = e end
    while #out > ROAD_MAX do out[#out] = nil end
    return out
end

local function RowClick(self)
    if not self.entry then return end
    if self.entry.letter and UI.letterWindow then return UI.letterWindow.Open() end
    if P.near then P.near.Open("FACES") end
end

local function Row(i)
    local r = R.rows[i]
    if r then return r end
    r = P.list.NewRow()
    r.entry = nil
    r.pin:Hide()
    r.wait = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.wait:SetPoint("RIGHT", -6, 0)
    r.fact:Hide()
    r:SetScript("OnClick", function(self) RowClick(self) end)
    r.Look = function(self) self.wash:SetShown(self.over and true or false) end
    R.rows[i] = r
    return r
end

function R.Hide()
    R.head:Hide()
    R.note:Hide()
    for _, r in ipairs(R.rows) do r.entry = nil r.key = nil r:Hide() end
end

-- Draws up to `max` faces from `top`, a heading first when given
local function Draw(top, max, heading)
    local W = wall:GetWidth() or 0
    if W < 60 then W = 480 end
    local faces = R.Faces()
    local y = top
    if heading then
        R.head:ClearAllPoints()
        R.head:SetPoint("TOPLEFT", 10, -y)
        R.head:SetText("|cffd7b46a" .. heading .. "|r")
        R.head:Show()
        y = y + 22
    else
        R.head:Hide()
    end
    local n = math.min(#faces, max)
    local muted = string.format("%02x%02x%02x", UI.PAPER.muted[1] * 255, UI.PAPER.muted[2] * 255, UI.PAPER.muted[3] * 255)
    for i = 1, math.max(n, #R.rows) do
        local e = i <= n and faces[i] or nil
        if e then
            local r = Row(i)
            local rec = e.rec or {}
            local faceS = 30
            r:ClearAllPoints()
            r:SetSize(W - 8, ROW_H)
            r:SetPoint("TOPLEFT", 4, -(y + (i - 1) * ROW_H))
            r.ring:SetSize(faceS, faceS)
            r.paper:SetSize(faceS - 3, faceS - 3)
            r.face:SetSize(faceS - 3, faceS - 3)
            r.ring:ClearAllPoints()
            r.ring:SetPoint("LEFT", 6, 0)
            r.entry, r.key = e, nil
            local seen = ns.LookFromRuns and ns.LookFromRuns(e.key) or {}
            seen = { race = seen.race, sex = seen.sex, classFile = seen.classFile or rec.classFile }
            P.list.DrawFace(r, e.key, false, seen)
            local cf = seen.classFile
            r.name:SetText(P.near and P.near.Named(e.key, cf) or e.key)
            r.epithet:SetText("|cff" .. muted .. ns.StripColors(P.near and P.near.RowLine(rec) or "") .. "|r")
            local textL = 6 + faceS + 8
            local waitW = e.letter and 90 or 0
            r.name:ClearAllPoints()
            r.name:SetPoint("LEFT", textL, 6)
            r.name:SetWidth(math.max(60, W - 8 - textL - waitW - 10))
            r.epithet:ClearAllPoints()
            r.epithet:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1)
            r.epithet:SetWidth(math.max(60, W - 8 - textL - 10))
            r.wait:SetText(e.letter and "|cff9b3a2aLetter waiting|r" or "")
            r.rule:Hide()
            r.line:Show()
            r.tipTitle = "|cffffd100" .. e.key .. "|r"
            r.tipText = e.letter and "A letter is waiting. Click to read it." or "Met lately. Click for the faces from the road, where you can add them."
            r:Show()
        elseif R.rows[i] then
            R.rows[i].entry, R.rows[i].key = nil, nil
            R.rows[i]:Hide()
        end
    end
    return n, y + n * ROW_H
end

-- road: this tab is showing; cells/list are the wall's own, which stay hidden
function R.Sync(road, shown, total, view, cellH, top, bottom)
    local H = wall:GetHeight() or 0
    if H < 60 then H = 440 end
    if road then
        local n, y = Draw(top, ROAD_MAX)
        if n == 0 then
            R.note:SetText("|cffd7c4a3Nobody new on the road yet. People you meet in groups and dungeons gather here, and a letter comes when you have shared enough.|r")
        else
            R.note:SetText("|cff8f7f68The faces you met most lately, on one page. A face with a letter waiting opens the letter.|r")
        end
        R.note:ClearAllPoints()
        R.note:SetPoint("TOPLEFT", 10, -(y + 8))
        R.note:SetWidth(math.max(120, (wall:GetWidth() or 480) - 24))
        R.note:Show()
        return
    end
    -- one or two companions on the All tab: no empty frames, the road fills the rest
    if P.TabOf() == "ALL" and total >= 1 and total <= 2 and shown == total and (P.search:GetText() or "") == "" then
        local from = top + (view == "LIST" and (total * 34) or (cellH or 150)) + 4
        local room = math.floor((H - bottom - from - 22) / ROW_H)
        if room >= 1 and #R.Faces() > 0 then
            Draw(from, math.min(3, room), "From the road lately")
            R.note:Hide()
            return
        end
    end
    R.Hide()
end

wall:HookScript("OnHide", function() R.Hide() end)

