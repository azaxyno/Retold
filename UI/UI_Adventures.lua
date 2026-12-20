local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Recording controls (the book button's menu, keybinds and slash commands)
-- and what the run page of the Library borrows from them (1.4.0: the old
-- Journal's list of runs, its record strip and its Select mode are gone;
-- the Library's bookcase and its Unfinished Books, UI_AdvPlace.lua and
-- UI_AdvDrafts.lua, list the runs, and UI_JournalRun.lua is the run's page
-- they lend).
-- =========================================================
local function RefreshIfOpen()
    pcall(UI.RefreshRecordIcon)
    if not UI.frame:IsShown() then return end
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
-- The run's page (UI_JournalRun.lua) lives on this table. Its home is a
-- hidden section; the Library lends it for as long as it shows a run.
-- =========================================================
UI.NewSection("ADVENTURES", "Journal", "Your recorded adventures: who was there, the moments marked, and the book of each.")

local A = { moms = {}, MOMENTS_SHOWN = 5 }
UI.adventures = A

-- The runs the Journal lists, newest first: one function, so the list
-- follows whose runs these are (this character's) in one place
function A.Runs()
    if ns.MyRuns then return ns.MyRuns() end
    return RetoldDB.adventures or {}
end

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

A.recView = CreateFrame("Frame", nil, UI.sections.ADVENTURES.frame)
A.recView:SetPoint("TOPLEFT", 0, 0)
A.recView:SetPoint("BOTTOMRIGHT", 0, 0)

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
    -- (1.4 Build 3: never a book for solo play; My Journey keeps it)
    if ns.BookWorthy(adv) and ns.MintsBook(adv) then ok, id = ns.SaveBuiltBook(adv) end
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
    if advId then ns.state.selectedAdventureId = advId end
    if not UI.frame:IsShown() then
        Retold_Open("", "ADVENTURES")
    elseif ns.state.section ~= "ADVENTURES" then
        UI.ShowSection("ADVENTURES")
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
        "Delete", function()
            local ok, why = ns.DeleteRun(id)
            if not ok then UI.SetStatus(why, "error") return end
            if ns.state.selectedAdventureId == id then ns.state.selectedAdventureId = nil end
            UI.SetStatus(name .. " deleted." .. (keeps and " Its book stays in the Library." or ""), "good")
            RefreshIfOpen()
        end)
end
