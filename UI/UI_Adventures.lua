local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Recording controls (the strip's links, keybinds and slash commands)
-- =========================================================
local function RefreshIfOpen()
    pcall(UI.RefreshRecordIcon)
    if not UI.frame:IsShown() then return end
    if ns.state.section == "ADVENTURES" then UI.RefreshAdventuresTab() end
    -- the bookcase stands behind every leaf (its unfinished books are runs)
    if ns.state.section == "BOOK" then
        UI.RefreshStoryBook()
    elseif UI.shelf then
        UI.shelf.Refresh()
    end
end
UI.RefreshRunViews = RefreshIfOpen
-- 0.6.1: run code says ns.Notify("runChanged") and the views refresh
ns.Listen("runChanged", function() RefreshIfOpen() end)

-- What a recording control did. With the book open it is the status line.
-- With the book closed a result comes as a note (head names it); only an
-- error keeps the quick toast.
ns.RegisterMessage("recording", { head = "Your recording", switch = "runNotes" })
local function Report(msg, kind, head)
    if UI.frame:IsShown() then
        UI.SetStatus(msg, kind)
    elseif kind ~= "error" and ns.Tell then
        local function Toast()
            UI.ShowToast("|cffffd100Retold:|r " .. msg, 2.4, 0.36, 0.72, 0.36)
        end
        ns.Tell({ kind = "recording", head = head, say = msg, secs = 8, fallback = Toast })
    else
        local border = (kind == "error") and { 0.75, 0.28, 0.28 } or { 0.36, 0.72, 0.36 }
        UI.ShowToast("|cffffd100Retold:|r " .. msg, 2.4, border[1], border[2], border[3])
    end
end

function Retold_StartRun()
    local run, why = ns.StartRun()
    if not run then
        Report(why or "Could not start recording.", "error")
        return
    end
    ns.state.selectedAdventureId = run.id
    Report("Recording adventure: " .. (run.title or "Adventure"), "good", "Now writing")
end

-- One toggle for Start / Stop (the strip, the book button's menu, keybinds)
function Retold_ToggleRun()
    if ns.GetActiveAdventure() then Retold_EndRun() else Retold_StartRun() end
end

function Retold_ToggleRunPause()
    if not ns.GetActiveAdventure() then
        Report("No adventure is recording.", "error")
        return
    end
    local ok, msg
    if ns.IsAdventurePaused() then
        ok, msg = ns.ResumeAdventure()
    else
        ok, msg = ns.PauseAdventure()
    end
    Report(msg or "", ok and "good" or "error", ns.IsAdventurePaused() and "Paused" or "Writing again")
    RefreshIfOpen()
end

function Retold_EndRun()
    if not ns.GetActiveAdventure() then
        Report("No adventure is recording.", "error")
        return
    end
    local saved = ns.EndAdventure("Ended Manually")
    if saved then
        ns.state.selectedAdventureId = saved.id
        Report("Saved adventure: " .. (saved.title or "Adventure"), "good", "Saved")
    else
        Report("That adventure was too short to keep, so nothing was saved.", "info", "Not kept")
    end
    RefreshIfOpen()
end

-- =========================================================
-- The Journal (0.8.3): the ledger open on the desk. Left page: the strip
-- (the quill writing, Pause | Finish), the filters as words and the days
-- with their runs. Right page: the chosen run at a glance (who was there,
-- the moments marked, what happened) and its book behind one red seal.
-- Tell it richer and Delete are small ink links at the bottom.
-- =========================================================
local view = UI.NewSection("ADVENTURES", "Journal", "Your recorded adventures: who was there, the moments marked, and the book of each.")
UI.SetSectionLook("ADVENTURES", "journal")
-- the open ledger on the table
UI.room.AddSpot("ledger", { label = "Journal", tip = "Every recorded adventure, and its book",
    onClick = function() UI.ShowSection("ADVENTURES") end })

local MEDIA = "Interface\\AddOns\\Retold\\Media\\Book\\"
local A = { cards = {}, heads = {}, fold = {}, picked = {}, moms = {}, LIST_W = 270, CARD_W = 236, CARD_H = 54, ROW_STEP = 58,
    QUILL = MEDIA .. "icon-quill.png", MOMENTS_SHOWN = 5 }
UI.adventures = A

-- The runs the Journal lists, newest first: one function, so the list
-- follows whose runs these are (this character's) in one place
function A.Runs()
    if ns.MyRuns then return ns.MyRuns() end
    return RetoldDB.adventures or {}
end

local function Clear(t) for k in pairs(t) do t[k] = nil end end

-- A small ink link: words with an ink line under them
function A.Link(parent, text, onClick)
    local b = UI.CreateSleekButton(parent, 60, 18, text, "line")
    b.under = b:CreateTexture(nil, "ARTWORK")
    b.under:SetTexture(UI.SOLID_TEX)
    b.under:SetVertexColor(0.30, 0.16, 0.05, 0.55)
    b.under:SetHeight(1)
    b.under:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -1)
    b.under:SetPoint("TOPRIGHT", b.label, "BOTTOMRIGHT", 0, -1)
    if onClick then b:SetScript("OnClick", onClick) end
    b:SetWidth(UI.ButtonWidth(b))
    return b
end
function A.Relabel(b, text)
    b:SetText(text)
    b:SetWidth(UI.ButtonWidth(b))
end

A.recView = CreateFrame("Frame", nil, view)
A.recView:SetPoint("TOPLEFT", 0, 0)
A.recView:SetPoint("BOTTOMRIGHT", 0, 0)

-- ---------------------------------------------------------
-- The strip: the quill writes while a run records
-- ---------------------------------------------------------
A.recBar = CreateFrame("Frame", nil, A.recView)
A.recBar:SetHeight(42)
A.recBar:SetPoint("TOPLEFT", 0, 0)
A.recBar:SetPoint("TOPRIGHT", 0, 0)
do
    local tint = A.recBar:CreateTexture(nil, "BACKGROUND")
    tint:SetAllPoints(A.recBar)
    tint:SetTexture(UI.SOLID_TEX)
    tint:SetVertexColor(0.55, 0.36, 0.12, 0.10)
    A.recRule = A.recBar:CreateTexture(nil, "ARTWORK")
    A.recRule:SetTexture(UI.SOLID_TEX)
    A.recRule:SetWidth(3)
    A.recRule:SetPoint("TOPLEFT", 0, 0)
    A.recRule:SetPoint("BOTTOMLEFT", 0, 0)
end
A.quillHold = CreateFrame("Frame", nil, A.recBar)
A.quillHold:SetSize(28, 28)
A.quillHold:SetPoint("LEFT", 10, 0)
A.quill = A.quillHold:CreateTexture(nil, "ARTWORK")
A.quill:SetAllPoints(A.quillHold)
A.quill:SetTexture(A.QUILL)
-- the quill writes: a small stroke to and fro while the run records.
-- (0.8.3 test: as a moving animation the quill wandered off over the
-- Journal's pages while the page slid in, its own place left empty; it
-- is moved by hand now, always from its own spot)
do
    local q = { playing = false, t = 0 }
    local function Place(dx, dy)
        A.quillHold:ClearAllPoints()
        A.quillHold:SetPoint("LEFT", A.recBar, "LEFT", 10 + dx, dy)
    end
    local function Step(_, dt)
        q.t = q.t + math.min(dt or 0, 0.1)
        -- (0.7 s each way, eased, like the stroke it was)
        local u = (q.t % 1.4) / 0.7
        if u > 1 then u = 2 - u end
        local e = u * u * (3 - 2 * u)
        Place(4 * e, -1 * e)
    end
    function q:Play()
        if self.playing then return end
        self.playing, self.t = true, 0
        if UI.motion and UI.motion.On and not UI.motion.On() then return end
        A.quillHold:SetScript("OnUpdate", Step)
    end
    function q:Stop()
        self.playing = false
        A.quillHold:SetScript("OnUpdate", nil)
        Place(0, 0)
    end
    function q:IsPlaying() return self.playing end
    A.quillWrites = q
end

A.recText = A.recBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
A.recText:SetPoint("TOPLEFT", A.quillHold, "TOPRIGHT", 8, 1)
A.recText:SetJustifyH("LEFT")
A.recText:SetWordWrap(false)
A.recSub = A.recBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
A.recSub:SetPoint("TOPLEFT", A.recText, "BOTTOMLEFT", 0, -2)
A.recSub:SetJustifyH("LEFT")
A.recSub:SetWordWrap(false)

A.runBtn = A.Link(A.recBar, "Start writing", function()
    Retold_ToggleRun()
    UI.RefreshAdventuresTab()
end)
A.runBtn:SetPoint("RIGHT", -8, 0)
A.sep = A.recBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
A.sep:SetPoint("RIGHT", A.runBtn, "LEFT", -4, 0)
A.sep:SetText("|cff9a8a70|||r")
A.pauseBtn = A.Link(A.recBar, "Pause", function()
    Retold_ToggleRunPause()
    UI.RefreshAdventuresTab()
end)
A.pauseBtn:SetPoint("RIGHT", A.sep, "LEFT", -4, 0)
A.recText:SetPoint("RIGHT", A.pauseBtn, "LEFT", -8, 0)
A.recSub:SetPoint("RIGHT", A.pauseBtn, "LEFT", -8, 0)

local function UpdateRecordBar(active)
    local rightAnchor = active and A.pauseBtn or A.runBtn
    A.recText:ClearAllPoints()
    A.recText:SetPoint("TOPLEFT", A.quillHold, "TOPRIGHT", 8, 1)
    A.recText:SetPoint("RIGHT", rightAnchor, "LEFT", -8, 0)
    A.recSub:ClearAllPoints()
    A.recSub:SetPoint("TOPLEFT", A.recText, "BOTTOMLEFT", 0, -2)
    A.recSub:SetPoint("RIGHT", rightAnchor, "LEFT", -8, 0)
    if active then
        local dur = ns.FormatDuration(ns.GetRunDuration(active))
        local own, auto = ns.MarkCounts(active)
        local n = own + auto
        local marked = n == 0 and "no moments marked yet" or (n .. (n == 1 and " moment marked" or " moments marked"))
        A.recText:SetText((active.paused and "|cffb07a2aPaused|r " or "|cffa0302aWriting|r ") .. "|cff3a2a1a" .. ns.StripColors(tostring(active.title or "Adventure")) .. "|r")
        A.recSub:SetText("|cff7a6a50" .. dur .. ", " .. marked .. "|r")
        A.recRule:SetVertexColor(0.47, 0.30, 0.12, 0.9)
        A.Relabel(A.pauseBtn, active.paused and "Resume" or "Pause")
        A.Relabel(A.runBtn, "Finish")
        A.runBtn.tipTitle = "|cffffd100Finish|r"
        A.runBtn.tipText = "Ends the adventure and keeps it in your Journal, ready to be a book."
        A.pauseBtn:Show(); A.sep:Show()
        A.quill:SetDesaturated(active.paused and true or false)
        if A.quillWrites then
            if active.paused then A.quillWrites:Stop() elseif not A.quillWrites:IsPlaying() then A.quillWrites:Play() end
        end
    else
        A.recText:SetText("|cff3a2a1aThe quill rests|r")
        A.recSub:SetText("|cff7a6a50Walk into a dungeon, or start writing here.|r")
        A.recRule:SetVertexColor(0.47, 0.30, 0.12, 0.35)
        A.Relabel(A.runBtn, "Start writing")
        A.runBtn.tipTitle = "|cffffd100Start writing|r"
        A.runBtn.tipText = "Records what happens from now on, until you finish."
        A.pauseBtn:Hide(); A.sep:Hide()
        A.quill:SetDesaturated(false)
        if A.quillWrites then A.quillWrites:Stop() end
    end
end

-- ---------------------------------------------------------
-- The left page: filters as words, the days and their runs
-- ---------------------------------------------------------
A.list = CreateFrame("Frame", nil, A.recView)
A.list:SetWidth(A.LIST_W)
A.list:SetPoint("TOPLEFT", A.recBar, "BOTTOMLEFT", 0, -8)
A.list:SetPoint("BOTTOMLEFT", 0, 0)
A.list:HookScript("OnShow", function() if A.fillRows then UI.motion.FillIn(A.fillRows, "journal list fills") end end)

-- 0.6.5: runs sorted by type. The last filter you used is kept
-- (RetoldDB.advFilter, not a setting).
A.KIND_TABS = {
    { key = "all", label = "All" },
    { key = "world", label = "World" },
    { key = "dungeon", label = "Dungeons" },
    -- (raids are in Alpha for 1.1.0: the tab says so in a small tag)
    { key = "raid", label = "Raids", tag = "Alpha" },
    -- 1.1.0: runs kept quiet (too little for a book by themselves)
    { key = "unbound", label = "Not bound" },
}
A.kindBtns = {}
for i, t in ipairs(A.KIND_TABS) do
    local b = A.Link(A.list, t.label, function()
        RetoldDB.advFilter = t.key
        A.foldPlace = nil
        A.pickFirst = true
        A.fillNext = true
        UI.RefreshAdventuresTab()
    end)
    b.kind = t.key
    b.tipTitle = "|cffffd100" .. (t.key == "all" and "All adventures" or t.label) .. "|r"
    if t.tag then
        b.tag = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.tag:SetPoint("LEFT", b, "RIGHT", 2, 0)
        b.tag:SetText("|cffd9702e" .. t.tag .. "|r")
    end
    A.kindBtns[i] = b
end

-- Select: pick several runs, then delete them with one question
A.pickBtn = A.Link(A.list, "Select", function()
    A.picking = not A.picking
    Clear(A.picked)
    UI.RefreshAdventuresTab()
end)
A.pickBtn:SetPoint("TOPRIGHT", -6, 0)
A.pickBtn.tipTitle = "|cffffd100Select|r"
A.pickBtn.tipText = "Pick several adventures, then delete them at once."

A.pickBar = CreateFrame("Frame", nil, A.list)
A.pickBar:SetHeight(22)
A.pickBar:SetPoint("BOTTOMLEFT", 0, 0)
A.pickBar:SetPoint("BOTTOMRIGHT", 0, 0)
A.pickBar:Hide()
A.pickDel = A.Link(A.pickBar, "Delete", function() A.DeletePicked() end)
A.pickDel:SetPoint("LEFT", 6, 0)
A.pickAll = A.Link(A.pickBar, "Pick all", function()
    for _, e in ipairs(A.shownEntries or {}) do
        if not e.isLive then A.picked[e.adv.id] = true end
    end
    UI.RefreshAdventuresTab()
end)
A.pickAll:SetPoint("RIGHT", -6, 0)

A.listScroll = CreateFrame("ScrollFrame", "RetoldAdvListScroll", A.list, "UIPanelScrollFrameTemplate")
A.listScroll:SetPoint("TOPLEFT", 6, -26)
A.listScroll:SetPoint("BOTTOMRIGHT", -26, 6)
A.listChild = CreateFrame("Frame", nil, A.listScroll)
A.listChild:SetSize(A.CARD_W, 10)
A.listScroll:SetScrollChild(A.listChild)

-- ---------------------------------------------------------
-- Pages and layout
-- ---------------------------------------------------------
-- On the ledger (UI.LeafPages) the strip and the list fill the left page
-- and the chosen run the right one; on a plain leaf they stand side by side
function A.PlacePages()
    local pages = UI.LeafPages and UI.LeafPages()
    local oldW = A.CARD_W
    A.recBar:ClearAllPoints()
    A.list:ClearAllPoints()
    A.right:ClearAllPoints()
    A.recBar:SetPoint("TOPLEFT", 0, 0)
    if pages then
        local w1 = math.floor(pages[1][2] - pages[1][1])
        A.recBar:SetWidth(w1)
        A.list:SetWidth(w1)
        -- (never wider than the page, even while the guide's note makes
        -- the ledger smaller)
        A.CARD_W = math.max(120, w1 - 34)
        A.right:SetPoint("TOPLEFT", math.floor(pages[2][1]), 0)
        A.rightW = math.floor(pages[2][2] - pages[2][1])
    else
        A.recBar:SetPoint("TOPRIGHT", 0, 0)
        A.list:SetWidth(A.LIST_W)
        A.CARD_W = A.LIST_W - 34
        A.right:SetPoint("TOPLEFT", A.list, "TOPRIGHT", 10, 0)
        A.rightW = nil
    end
    A.list:SetPoint("TOPLEFT", A.recBar, "BOTTOMLEFT", 0, -8)
    A.list:SetPoint("BOTTOMLEFT", 0, 0)
    A.right:SetPoint("BOTTOMRIGHT", 0, 0)
    A.listChild:SetWidth(A.CARD_W)
    if A.CARD_W ~= oldW and A.recView:IsVisible() then UI.RefreshAdventuresTab() end
end
table.insert(UI.leafLookHooks, function() A.PlacePages() end)
UI.AddReflow(function() if UI.leaf and UI.leaf.look == "journal" then A.PlacePages() end end)

function A.Layout()
    local barW = A.recBar:GetWidth() or 0
    if barW < 50 then return end
    -- the filters stand in one row of words over the list
    local x = 4
    -- (0.8.3 test: on a narrower page "Raids (soon)" ran into Select; the
    -- words that do not fit before it are left out, and any further tab
    -- that would reach Your road / Select hides too so nothing overlaps)
    local pickW = A.pickBtn:GetWidth() or 0
    local roadW = (A.roadLink and (A.roadLink:GetWidth() or 0) or 0)
    local listW = A.list:GetWidth() or 0
    local room = (listW > 0 and listW or A.LIST_W)
        - ((pickW > 0 and pickW or 44) + 14)
        - (A.roadLink and ((roadW > 0 and roadW or 60) + 12) or 0)
    for _, b in ipairs(A.kindBtns) do
        local bw = b:GetWidth() or 0
        local w = bw > 0 and bw or 40
        if b.tag then
            local tw = b.tag.GetStringWidth and tonumber(b.tag:GetStringWidth()) or 0
            w = w + (tw > 0 and tw or 28) + 2
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x, 0)
        b:SetShown(b.kind == "all" or (b.kind ~= "raid" and x + w <= room) or (b.kind == "raid" and x + w <= room))
        x = x + w + 6
    end
    local childW = A.listChild:GetWidth() or 0
    local wrapW = math.max(100, (childW > 20 and childW or A.CARD_W) - 16)
    if A.emptyText then A.emptyText:SetWidth(wrapW) end
    A.listScroll:SetPoint("BOTTOMRIGHT", -26, A.picking and 28 or 6)
    local lineW = math.floor((A.rightW or A.hero:GetWidth() or 0) - 62)
    if lineW > 40 then
        for _, fs in ipairs({ A.heroTitle, A.heroMeta, A.heroStats }) do fs:SetWidth(lineW) end
    end
    local heroH = 6 + (A.heroTitle:GetStringHeight() or 14) + (A.heroMeta:GetStringHeight() or 12) + (A.heroStats:GetStringHeight() or 12)
    A.hero:SetHeight(math.max(52, math.ceil(heroH)))
    A.LayoutBody()
end

-- ---------------------------------------------------------
-- The list's rows
-- ---------------------------------------------------------
local function CreateAdventureCard(parent)
    local card = CreateFrame("Button", nil, parent, UI.BACKDROP)
    card:SetSize(A.CARD_W, A.CARD_H)
    UI.Skin(card, "card")

    card.accent = card:CreateTexture(nil, "OVERLAY")
    card.accent:SetWidth(3)
    card.accent:SetPoint("TOPLEFT", 1, -1)
    card.accent:SetPoint("BOTTOMLEFT", 1, 1)
    card.accent:SetTexture(UI.SOLID_TEX)
    card.accent:SetVertexColor(0.90, 0.73, 0.32, 0)

    -- (Select: a tick in front of the row)
    card.check = CreateFrame("CheckButton", nil, card, "UICheckButtonTemplate")
    card.check:SetSize(20, 20)
    card.check:SetPoint("LEFT", 4, 0)
    card.check:Hide()

    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(36, 36)
    card.icon:SetPoint("LEFT", 8, 0)
    card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    card.titleLbl = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    card.titleLbl:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 8, -1)
    card.titleLbl:SetPoint("RIGHT", -4, 0)
    card.titleLbl:SetJustifyH("LEFT")
    card.titleLbl:SetWordWrap(false)

    card.subLbl = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    -- the run's one next step: its book (Read), or make it
    card.go = A.Link(card, "", nil)
    card.go:SetHeight(20)
    card.go:SetPoint("BOTTOMRIGHT", -4, 4)
    card.go:SetIcon(A.QUILL, 14)
    card.go.tipAnchor = "ANCHOR_RIGHT"

    card.subLbl:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 8, -20)
    card.subLbl:SetPoint("RIGHT", card.go, "LEFT", -4, 0)
    card.subLbl:SetJustifyH("LEFT")
    card.subLbl:SetWordWrap(false)

    card:SetScript("OnEnter", function(self)
        if not self.isSelected then UI.Skin(self, "card.hover") end
        if self.olderNote then UI.Tooltip(self, "|cffffd100" .. ns.StripColors(tostring(self.adv and self.adv.title or "")) .. "|r", self.olderNote) end
    end)
    card:SetScript("OnLeave", function(self)
        UI.Skin(self, self.isSelected and "card.selected" or "card")
        UI.HideTooltip()
    end)
    return card
end

-- A day's heading in the list: its name, how many runs, and + or -
local function CreateDayHeading(parent)
    local h = CreateFrame("Button", nil, parent)
    h:SetSize(A.CARD_W, 20)
    h.name = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.name:SetPoint("LEFT", 2, 0)
    h.name:SetJustifyH("LEFT")
    h.name:SetWordWrap(false)
    h.mark = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.mark:SetPoint("RIGHT", -6, 0)
    h.name:SetPoint("RIGHT", h.mark, "LEFT", -4, 0)
    h.rule = h:CreateTexture(nil, "ARTWORK")
    h.rule:SetTexture(UI.SOLID_TEX)
    h.rule:SetVertexColor(0.36, 0.23, 0.10, 0.45)
    h.rule:SetHeight(1)
    h.rule:SetPoint("BOTTOMLEFT", 0, 0)
    h.rule:SetPoint("BOTTOMRIGHT", 0, 0)
    h.over = h:CreateTexture(nil, "BACKGROUND")
    h.over:SetAllPoints(h)
    h.over:SetTexture(UI.SOLID_TEX)
    h.over:SetVertexColor(0.55, 0.36, 0.12, 0.10)
    h.over:Hide()
    h:SetScript("OnEnter", function(self) self.over:Show() end)
    h:SetScript("OnLeave", function(self) self.over:Hide() end)
    return h
end

local function GetSelectedAdventure()
    local active = ns.GetActiveAdventure()
    if active and ns.state.selectedAdventureId == active.id then return active end
    local runs = A.Runs()
    for _, adv in ipairs(runs) do
        if adv.id == ns.state.selectedAdventureId then return adv end
    end
    if active then
        ns.state.selectedAdventureId = active.id
        return active
    end
    if runs[1] then
        ns.state.selectedAdventureId = runs[1].id
        return runs[1]
    end
    return nil
end
UI.GetSelectedAdventure = GetSelectedAdventure

-- ---------------------------------------------------------
-- Refresh
-- ---------------------------------------------------------
function UI.RefreshAdventuresTab()
    UI.EnsureOptions()
    local active = ns.GetActiveAdventure()
    UpdateRecordBar(active)

    for _, card in ipairs(A.cards) do card:Hide() end
    local entries = {}
    local filter = RetoldDB.advFilter or "all"
    local counts = { all = 0 }
    local function Add(adv, isLive)
        local k = adv.kind or "world"
        counts.all, counts[k] = counts.all + 1, (counts[k] or 0) + 1
        local quiet = adv.capture == "quiet"
        if quiet then counts.unbound = (counts.unbound or 0) + 1 end
        local here = true
        if filter == "unbound" and A.foldPlace then here = (adv.instanceName or adv.zone or adv.title or "") == A.foldPlace end
        if filter == "all" or k == filter or (filter == "unbound" and quiet and here) then table.insert(entries, { adv = adv, isLive = isLive }) end
    end
    if active then Add(active, true) end
    for _, adv in ipairs(A.Runs()) do Add(adv, false) end
    A.shownEntries = entries
    if A.pickFirst then
        A.pickFirst = nil
        local inList = false
        for _, e in ipairs(entries) do if e.adv.id == ns.state.selectedAdventureId then inList = true end end
        if not inList and entries[1] then ns.state.selectedAdventureId = entries[1].adv.id end
    end
    for _, b in ipairs(A.kindBtns) do
        local on = (b.kind == filter)
        b.under:SetShown(on)
        b.under:SetVertexColor(0.55, 0.14, 0.10, 0.9)
        b.tipText = (b.kind == "all" and "Every recording" or (b.kind == "world" and "Open-world adventures" or (b.kind == "raid" and "Raid nights (Alpha: their pages may still shift)" or (b.kind == "unbound" and "Adventures kept quiet, with too little for a book by themselves (open one and choose Make the book)" or "Dungeon adventures")))) .. ": " .. (counts[b.kind] or 0) .. "."
    end

    -- Select: which runs are picked (only saved ones), and the bar below
    local nPicked = 0
    for id in pairs(A.picked) do
        if ns.FindAdventure(id) and not (active and active.id == id) then nPicked = nPicked + 1 else A.picked[id] = nil end
    end
    A.pickBtn:SetShown(counts.all > (active and 1 or 0))
    if not A.pickBtn:IsShown() then A.picking = false end
    A.Relabel(A.pickBtn, A.picking and "Done" or "Select")
    A.pickBar:SetShown(A.picking and true or false)
    A.Relabel(A.pickDel, nPicked > 0 and ("|cffa0302aDelete " .. nPicked .. (nPicked == 1 and " adventure" or " adventures") .. "|r") or "Pick adventures to delete")
    if nPicked > 0 then A.pickDel:Enable() else A.pickDel:Disable() end

    -- part 7: the runs stand under their day ("Tonight", "Yesterday",
    -- "Sunday", "22 November"). A day folds and unfolds on a click; the
    -- newest is open, and so is the day of a run that was asked for.
    local days, byKey = {}, {}
    for _, item in ipairs(entries) do
        local dname, key = ns.FriendlyDay(item.adv.startTime or ns.StampTime(item.adv.startDate))
        local day = byKey[key]
        if not day then
            day = { name = dname, key = key, items = {} }
            byKey[key] = day
            days[#days + 1] = day
        end
        day.items[#day.items + 1] = item
        if A.reveal and item.adv.id == A.reveal then A.fold[key] = true end
    end
    A.reveal = nil
    for _, h in ipairs(A.heads) do h:Hide() end
    local y, idx = 0, 0
    local fill = {}
    -- 1.1.0: Not bound stands in folds by place ("Stratholme, 11 quiet runs,
    -- last 2 hours ago"); a click opens one place, with a way back
    local folds = {}
    if filter == "unbound" and not A.foldPlace then
        folds = ns.NotBoundFolds and ns.NotBoundFolds() or {}
        days = {}
        for fi, f in ipairs(folds) do
            local h = A.heads[fi] or CreateDayHeading(A.listChild)
            A.heads[fi] = h
            h:ClearAllPoints()
            h:SetWidth(A.CARD_W)
            h:SetPoint("TOPLEFT", 0, -y)
            local ago = ns.AgoText and ns.AgoText(f.lastAt) or nil
            -- 1.1.0: a repeat a find made into a book says so, quietly
            local made = type(f.made) == "table" and #f.made or 0
            local madeText = made > 0 and ((made == 1 and "one" or tostring(made)) .. " made the book by a find") or nil
            local what = f.count > 0 and (f.count .. (f.count == 1 and " quiet run" or " quiet runs")) or madeText
            if f.count > 0 and madeText then what = what .. ", " .. madeText end
            h.name:SetText("|cffffd100" .. (f.place ~= "" and f.place or "Somewhere") .. "|r  |cff8f7f68" .. tostring(what or "") .. (ago and (", last " .. ago) or "") .. "|r")
            h.mark:SetText("|cffc8a45a+|r")
            if f.count == 0 and made > 0 then
                h:SetScript("OnClick", function()
                    local st = ns.StoryForRun and ns.StoryForRun(f.made[1].id)
                    if st then ns.Notify("openBook", st.id) end
                end)
            else
                h:SetScript("OnClick", function() A.foldPlace = f.place; A.pickFirst = true; UI.RefreshAdventuresTab() end)
            end
            h:Show()
            fill[#fill + 1] = h
            y = y + 24
        end
    elseif filter == "unbound" and A.foldPlace then
        local h = A.heads[#days + 1] or CreateDayHeading(A.listChild)
        A.heads[#days + 1] = h
        h:ClearAllPoints()
        h:SetWidth(A.CARD_W)
        h:SetPoint("TOPLEFT", 0, -y)
        h.name:SetText("|cffc8a45aAll places|r")
        h.mark:SetText("|cffc8a45a<|r")
        h:SetScript("OnClick", function() A.foldPlace = nil; UI.RefreshAdventuresTab() end)
        h:Show()
        y = y + 24
        A.foldHead = h
    end
    A.shownDays = days
    -- the quiet Alpha note: raids are new, and the pages may shift (until put away)
    if filter == "raid" then
        if not A.earlyNote then
            A.earlyNote = A.listChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            A.earlyNote:SetJustifyH("LEFT")
            A.earlyNote:SetTextColor(0.56, 0.50, 0.41)
            A.earlyAway = A.Link(A.listChild, "Put it away", function()
                RetoldDB.raidEarlyNote = true
                UI.RefreshAdventuresTab()
            end)
        end
        local show = RetoldDB.raidEarlyNote ~= true and counts.raid and counts.raid > 0
        A.earlyNote:SetShown(show and true or false)
        A.earlyAway:SetShown(show and true or false)
        if show then
            A.earlyNote:ClearAllPoints()
            A.earlyNote:SetPoint("TOPLEFT", 4, -y)
            A.earlyNote:SetWidth(A.CARD_W - 90)
            A.earlyNote:SetText(UI.raidLedger and UI.raidLedger.ALPHA or "Raids are in Alpha: their pages may shift.")
            A.earlyAway:ClearAllPoints()
            A.earlyAway:SetPoint("TOPRIGHT", A.listChild, "TOPLEFT", A.CARD_W - 4, -y)
            y = y + 34
        end
    elseif A.earlyNote then
        A.earlyNote:Hide()
        A.earlyAway:Hide()
    end
    for di, day in ipairs(days) do
        local open = A.fold[day.key]
        if open == nil then open = (di == 1) end
        day.open = open
        local h = A.heads[di]
        if not h then
            h = CreateDayHeading(A.listChild)
            A.heads[di] = h
        end
        h:ClearAllPoints()
        h:SetWidth(A.CARD_W)
        h:SetPoint("TOPLEFT", 0, -y)
        h.name:SetText("|cffffd100" .. day.name .. "|r  |cff8f7f68" .. #day.items .. (#day.items == 1 and " adventure" or " adventures") .. "|r")
        h.mark:SetText(open and "|cffc8a45a-|r" or "|cffc8a45a+|r")
        h:SetScript("OnClick", function()
            A.fold[day.key] = not open
            UI.RefreshAdventuresTab()
        end)
        h:Show()
        fill[#fill + 1] = h
        y = y + 24
        for _, item in ipairs(open and day.items or {}) do
            idx = idx + 1
            local adv = item.adv
            local card = A.cards[idx]
            if not card then
                card = CreateAdventureCard(A.listChild)
                A.cards[idx] = card
            end
            card:ClearAllPoints()
            card:SetWidth(A.CARD_W)
            card:SetPoint("TOPLEFT", 0, -y)
            y = y + A.ROW_STEP
            card.adv = adv
            card.icon:SetTexture(ns.GetAdventureIcon(adv)); card.icon:SetTexCoord(ns.IconCoords(ns.GetAdventureIcon(adv)))
            local prefix = item.isLive and (adv.paused and "|cffffb74d[P]|r " or "|cffff5252[REC]|r ") or ""
            card.titleLbl:SetText(prefix .. "|cfff0f4f8" .. (adv.title or "Adventure") .. "|r")
            local extra
            if adv.kind == "world" then
                extra = string.format("%d foes", adv.foesDefeated or 0)
                local _, gained = ns.GetRunLevels(adv)
                if gained > 0 then extra = extra .. ", +" .. gained .. " lvl" end
            else
                local kills = #(adv.bossKills or {})
                extra = kills .. (kills == 1 and " boss" or " bosses")
            end
            local sub = ns.FormatDuration(ns.GetRunDuration(adv)) .. " - " .. extra
            -- a run recorded with an older version says so, quietly
            card.olderNote = (not item.isLive) and ns.OlderRecordingNote and ns.OlderRecordingNote(adv) or nil
            if card.olderNote then sub = sub .. " - older version" end
            card.subLbl:SetText("|cff8f7f68" .. sub .. "|r")
            -- 1.1.0: a raid night wears an ember stamp, ALPHA, while raids are new
            if not card.early then
                card.early = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                card.early:SetPoint("TOPRIGHT", -8, -6)
                card.early:SetText("|cffd9702eALPHA|r")
            end
            card.early:SetShown((adv.isRaid or adv.kind == "raid") and not item.isLive and not A.picking)
            -- each line has its one next step
            local stry = not item.isLive and ns.StoryForRun(adv.id)
            if item.isLive or A.picking then
                card.go:Hide()
                if item.isLive then
                    card.subLbl:SetText((adv.paused and "|cffffb74dpaused|r" or "|cffff8a8awriting|r") .. "  " .. (card.subLbl:GetText() or ""))
                end
            elseif stry then
                card.go:SetText("Read")
                card.go:SetIcon(UI.ICONS.STORY, 14)
                card.go.creates = nil
                card.go.tipTitle = "|cffffd100Read|r"
                card.go.tipText = "Opens its book: " .. ns.StripColors(ns.GetBookInfo(stry).name or "") .. "."
                card.go:SetScript("OnClick", function() UI.OpenChronicle(stry.id) end)
                card.go:Show()
            else
                -- (1.0.1, the author: Create book asks Quick or your own AI)
                card.go:SetText("Create book")
                card.go:SetIcon(A.QUILL, 14)
                card.go.creates = true
                card.go.tipTitle = "|cffffd100Create book|r"
                card.go.tipText = "Quick: the built-in writer tells it at once. Richer: your own AI tells it."
                card.go:SetScript("OnClick", function(self) A.CreateMenu(self, adv) end)
                card.go:Show()
            end
            card.go:SetWidth(UI.ButtonWidth(card.go))

            -- Select: a tick in front of each saved run
            local pickable = A.picking and not item.isLive
            card.check:SetShown(pickable and true or false)
            card.check:SetChecked(A.picked[adv.id] and true or false)
            card.check:SetScript("OnClick", function(self)
                A.picked[adv.id] = self:GetChecked() and true or nil
                UI.RefreshAdventuresTab()
            end)
            card.icon:ClearAllPoints()
            card.icon:SetPoint("LEFT", pickable and 28 or 8, 0)

            local selected = (ns.state.selectedAdventureId == adv.id)
            card.isSelected = selected
            UI.Skin(card, selected and "card.selected" or "card")
            if selected then
                card.accent:SetVertexColor(item.isLive and 0.20 or 0.55, item.isLive and 0.45 or 0.30, 0.10, 1)
            else
                card.accent:SetVertexColor(0.20, 0.45, 0.10, item.isLive and 0.85 or 0)
            end
            -- (1.0.1: right-click a run: read, create, tell it with your AI, delete)
            card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            card:SetScript("OnClick", function(self, button)
                if button == "RightButton" and not item.isLive and not A.picking then
                    A.RunMenu(self, adv)
                    return
                end
                if A.picking and not item.isLive then
                    A.picked[adv.id] = (not A.picked[adv.id]) or nil
                else
                    ns.state.selectedAdventureId = adv.id
                    -- (a run picked on the left closes the Road page)
                    if UI.road then UI.road.open = nil end
                end
                UI.RefreshAdventuresTab()
            end)
            card:Show()
            fill[#fill + 1] = card
        end
        y = y + 4
    end
    A.shownCards = idx
    if A.rowNote ~= idx then
        A.rowNote = idx
        ns.Debug("ui", string.format("journal rows: %d runs, %d px each, next step as an ink link", idx, A.CARD_H))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("journal rows", A.CARD_H .. " px, ink links") end
    end
    A.listChild:SetHeight(math.max(10, y))
    -- 0.8.1 part 6: the rows fade in one after another when the Journal
    -- opens and when another kind of run is picked
    A.fillRows = fill
    if A.fillNext then
        A.fillNext = nil
        UI.motion.FillIn(fill, "journal list fills")
    end
    -- an empty list says what to do next
    if not A.emptyText then
        A.emptyText = A.listChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        A.emptyText:SetPoint("TOPLEFT", 6, -10)
        A.emptyText:SetJustifyH("LEFT")
        if A.emptyText.SetSpacing then A.emptyText:SetSpacing(3) end
    end
    local cw = A.listChild:GetWidth() or 0
    A.emptyText:SetWidth(math.max(100, (cw > 20 and cw or A.CARD_W) - 16))
    if #days == 0 and #folds == 0 then
        A.emptyText:SetText(counts.all > 0 and "|cffd7c4a3No recordings of this kind yet.|r"
            or "|cffd7c4a3No recordings yet.|r\n|cff9aa5b4Walk into a dungeon (it asks if you want it written), or start writing above.|r")
        A.emptyText:Show()
    else
        A.emptyText:Hide()
    end

    local selected = GetSelectedAdventure()
    A.FillPage(selected, (active and selected and active.id == selected.id) or false)
    A.Layout()
    -- 1.0: the Road page may lie over the run's page (UI_Road.lua)
    if A.AfterRefresh then A.AfterRefresh() end
end

-- ---------------------------------------------------------
-- Actions
-- ---------------------------------------------------------
-- Read the book: the run's book opens; a run without one gets it from
-- the built-in writer first. Returns the book's id, or nil.
function A.ReadBook(adv)
    if type(adv) ~= "table" then return nil end
    local active = ns.GetActiveAdventure()
    if active and active.id == adv.id then
        UI.SetStatus("The book is written when you finish.", "info")
        return nil
    end
    local st = ns.StoryForRun(adv.id)
    if st then
        UI.OpenStoryBook(st.id)
        return st.id
    end
    ns.HintDone("createStory")
    local ok, id = false, nil
    if ns.BookWorthy(adv) then ok, id = ns.SaveBuiltBook(adv) end
    if not ok then
        UI.SetStatus("That adventure has too little in it for a book yet.", "error")
        return nil
    end
    ns.Notify("storyAdded", id)
    ns.Notify("runChanged")
    UI.SetStatus("Book written. It stands on your shelf in the Library.", "good")
    if UI.OpenStoryBook then UI.OpenStoryBook(id) end
    return id
end

-- Opens the Journal on a run (the old second value, a view, is ignored:
-- the page has one view)
function UI.OpenRecording(advId)
    if advId then ns.state.selectedAdventureId = advId; A.reveal = advId end
    if not UI.frame:IsShown() then
        Retold_Open("", "ADVENTURES")
    elseif ns.state.section ~= "ADVENTURES" then
        UI.ShowSection("ADVENTURES")
    else
        UI.RefreshAdventuresTab()
    end
end

-- Old name (0.4.0 had sub-tabs): "BOOK" opens the Story Book section
function UI.ShowAdventuresSub(sub, advId)
    if sub == "BOOK" then
        local st = advId and ns.StoryForRun(advId)
        UI.OpenStoryBook(st and st.id or nil)
    else
        UI.OpenRecording(advId)
    end
end

-- An adventure can't be brought back, and many books can be made from one,
-- so deleting it asks twice (Keep is the real no both times). The book alone
-- asks once (UI_StoryBook).
function A.AskTwice(first, second, yesLabel, onYes)
    UI.ShowPrompt(first, yesLabel, function()
        UI.ShowPrompt(second, yesLabel, onYes, "Keep", nil)
    end, "Keep", nil)
end

-- Delete (the link or the Delete key) asks twice, then removes the chosen
-- adventure through the data API
function A.DeleteSelected()
    local adv = ns.state.selectedAdventureId and ns.FindAdventure(ns.state.selectedAdventureId)
    if not adv then UI.SetStatus("Pick an adventure first.", "error") return end
    local id = adv.id
    local name = ns.StripColors(tostring(adv.title or "Adventure"))
    local keeps = ns.RunHasStory(adv)
    A.AskTwice("|cffffd100Delete the adventure \"" .. name .. "\"?|r\n|cffd7c4a3" ..
        (keeps and "Its book stays in the Library." or "It has no book yet.") .. "|r",
        "|cffffd100Really delete \"" .. name .. "\"?|r\n|cffd7c4a3Books can only be made from an adventure while you keep it. Once it is gone, this can't be brought back.|r",
        "|cffff6b6bDelete|r", function()
            local ok, why = ns.DeleteRun(id)
            if not ok then UI.SetStatus(why, "error") return end
            if ns.state.selectedAdventureId == id then ns.state.selectedAdventureId = nil end
            UI.SetStatus(name .. " deleted." .. (keeps and " Its book stays in the Library." or ""), "good")
            UI.RefreshAdventuresTab()
        end)
end

-- Select > Delete: the picked runs go after one question
function A.DeletePicked()
    local ids, books = {}, 0
    for id in pairs(A.picked) do
        local adv = ns.FindAdventure(id)
        if adv then
            ids[#ids + 1] = id
            if ns.RunHasStory(adv) then books = books + 1 end
        end
    end
    if #ids == 0 then UI.SetStatus("Pick the adventures to delete first.", "error") return end
    local n = #ids
    A.AskTwice("|cffffd100Delete " .. n .. (n == 1 and " adventure?" or " adventures?") .. "|r\n|cffd7c4a3" ..
        (books > 0 and "Their books stay in the Library." or "") .. "|r",
        "|cffffd100Really delete " .. n .. (n == 1 and " adventure?" or " adventures?") .. "|r\n|cffd7c4a3Once they are gone, no new books can be made from them. This can't be undone.|r",
        "|cffff6b6bDelete " .. n .. "|r", function()
            local gone = ns.DeleteRuns(ids)
            Clear(A.picked)
            A.picking = false
            UI.SetStatus(gone .. (gone == 1 and " adventure deleted." or " adventures deleted."), "good")
            UI.RefreshAdventuresTab()
        end)
end

-- The Delete key while the Journal is open. Every other key goes on to the
-- game; the key listener is only touched out of combat.
if view.EnableKeyboard and view.SetPropagateKeyboardInput then
    local function Calm() return not (InCombatLockdown and InCombatLockdown()) end
    view:HookScript("OnShow", function(self)
        if Calm() then pcall(self.SetPropagateKeyboardInput, self, true); pcall(self.EnableKeyboard, self, true) end
    end)
    view:HookScript("OnHide", function(self)
        if Calm() then pcall(self.EnableKeyboard, self, false) end
    end)
    view:SetScript("OnKeyDown", function(self, key)
        if not Calm() then return end
        local mine = key == "DELETE" and ((A.picking and next(A.picked) ~= nil) or (not A.picking and ns.state.selectedAdventureId ~= nil))
        pcall(self.SetPropagateKeyboardInput, self, not mine)
        if mine then
            if A.picking then A.DeletePicked() else A.DeleteSelected() end
            C_Timer.After(0, function() if Calm() then pcall(self.SetPropagateKeyboardInput, self, true) end end)
        end
    end)
end

UI.SetSectionOnShow("ADVENTURES", UI.RefreshAdventuresTab)
view:HookScript("OnHide", function()
    A.picking = false
    Clear(A.picked)
    if A.quillWrites then A.quillWrites:Stop() end
end)

-- Keep the strip's time fresh while the Journal is open
do
    local acc = 0
    A.recBar:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 5 then return end
        acc = 0
        UpdateRecordBar(ns.GetActiveAdventure())
    end)
end

UI.AddReflow(function()
    if A.recView:IsVisible() then A.Layout() end
end)
