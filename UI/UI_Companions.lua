local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- COMPANIONS section (0.5.0, Companions 2.0): the people, NPCs and
-- companion pets you RP with. Full First + Last names, relationship and
-- tone, one note ("Who they are"), an Include switch (Auto / Always /
-- Never), first met and shared adventures.
--
-- 0.8.0, part 7: the leaf is a wall of portraits with the picked
-- companion's page beside it (UI_CompanionWall.lua). This file holds what
-- both share and the editor: the page's "Edit" and the wall's "Add
-- someone" open it in the page's place. New here: the epithet (one short
-- line under the name) and the tags (Friend, Guild, Rival, Kin).
-- =========================================================
local view = UI.NewSection("PLAYERS", "Companions", "The people you travel with, and your notes on them.")
-- the purple register on the table
UI.room.AddSpot("register", { label = "Companions", tip = "The people you travel with",
    onClick = function() UI.ShowSection("PLAYERS") end })

local P = { view = view, mode = "PAGE", tagBtns = {}, tagOn = {} }
UI.companions = P

local NOTE_MAX = ns.COMPANION_NOTE_MAX
-- (1.0: the Include switch, Auto / Always / Never, is gone: a companion's
-- note always goes along when they are with you)

local function Trim(s) return ((s or ""):gsub("||", "|"):match("^%s*(.-)%s*$")) end
P.Trim = Trim

-- The leaf's two halves: the wall on the left, the page (or the editor)
-- on the right. 1.0: the leaf is the Journal's ledger, so each half is
-- one of its pages (P.PlacePages); on a plain leaf they stand side by side.
UI.SetSectionLook("PLAYERS", "journal")
P.side = CreateFrame("Frame", nil, view)
P.wall = CreateFrame("Frame", nil, view)

function P.PlacePages()
    local pages = UI.LeafPages and UI.LeafPages()
    local oldW = P.side:GetWidth() or 0
    local oldWallW = P.wall:GetWidth() or 0
    P.side:ClearAllPoints()
    P.wall:ClearAllPoints()
    if pages then
        P.wall:SetPoint("TOPLEFT", pages[1][1], 0)
        P.wall:SetPoint("BOTTOMLEFT", pages[1][1], 0)
        P.wall:SetWidth(math.max(120, math.floor(pages[1][2] - pages[1][1])))
        P.side:SetPoint("TOPLEFT", math.floor(pages[2][1]), 0)
        P.side:SetPoint("BOTTOMLEFT", math.floor(pages[2][1]), 0)
        P.side:SetWidth(math.max(120, math.floor(pages[2][2] - pages[2][1])))
    else
        local vw = view:GetWidth() or 0
        P.side:SetPoint("TOPRIGHT", 0, 0)
        P.side:SetPoint("BOTTOMRIGHT", 0, 0)
        P.side:SetWidth(vw > 100 and math.max(300, math.floor(vw * 0.41)) or 340)
        P.wall:SetPoint("TOPLEFT", 0, 0)
        P.wall:SetPoint("BOTTOMRIGHT", P.side, "BOTTOMLEFT", -12, 0)
    end
    if P.LayoutWallHeader then P.LayoutWallHeader() end
    if (P.side:GetWidth() ~= oldW or P.wall:GetWidth() ~= oldWallW) and P.view:IsVisible() then
        UI.RefreshPlayersTab()
    end
end
P.PlacePages()
table.insert(UI.leafLookHooks, function() P.PlacePages() end)
UI.AddReflow(function() if UI.leaf and UI.leaf.look == "companions" then P.PlacePages() end end)

-- Asks first, then deletes a companion
-- Removes a companion in one click (the author, 1.0: no second question). The
-- books and Full Logs they are in keep them; an Undo on the wall puts
-- them back for a short while (P.ShowUndo, UI_CompanionWall.lua).
function P.Remove(key)
    local entry = key and RetoldDB.players[key]
    if not entry then return end
    ns.DeleteCompanion(key)
    if ns.state.selectedPlayerKey == key then ns.state.selectedPlayerKey = nil end
    P.mode = "PAGE"
    P.lastRemoved = { key = key, entry = entry }
    ns.Debug("ui", "companion removed (Undo offered)")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("companion removed", "one click") end
    UI.RefreshPlayersTab()
    if P.ShowUndo then P.ShowUndo(key) end
end
P.AskDelete = P.Remove

-- =========================================================
-- The editor
-- =========================================================
P.editor = CreateFrame("Frame", nil, P.side)
P.editor:SetAllPoints(P.side)
P.editor:Hide()

P.editTitle = UI.Label(P.editor, "", "GameFontNormal")
P.editTitle:SetPoint("TOPLEFT", 0, -2)
P.doneBtn = CreateFrame("Button", nil, P.editor)
P.doneBtn:SetSize(120, 16)
P.doneBtn:SetPoint("TOPRIGHT", 0, -2)
P.doneBtn.fs = P.doneBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
P.doneBtn.fs:SetAllPoints(P.doneBtn)
P.doneBtn.fs:SetJustifyH("RIGHT")
P.doneBtn.fs:SetText("|cffffd100< Back to their page|r")
P.doneBtn:SetScript("OnClick", function()
    P.mode = "PAGE"
    UI.RefreshPlayersTab()
end)

local function Input(name, y, x, maxLetters)
    local eb = CreateFrame("EditBox", name, P.editor, "InputBoxTemplate")
    eb:SetHeight(20)
    eb:SetPoint("TOPLEFT", x, y)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(maxLetters or 60)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return eb
end

do
    UI.Label(P.editor, "First name", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 0, -26)
    UI.Label(P.editor, "Last name / title", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 120, -26)
    UI.Label(P.editor, "Relationship", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 0, -66)
    UI.Label(P.editor, "Tone", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 160, -66)
    UI.Label(P.editor, "|cffffd100Epithet|r |cff8f9ba8(one short line under their name)|r", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 0, -106)
end

P.firstInput = Input("RetoldPFirstInput", -40, 6)
P.firstInput:SetWidth(104)
P.lastInput = Input("RetoldPLastInput", -40, 126)
P.lastInput:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
-- 1.1.0: a quiet hint (not a block) when a new companion is typed as one word
P.nameHint = P.editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
P.nameHint:SetPoint("TOPLEFT", 6, -60)
P.nameHint:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
P.nameHint:SetJustifyH("LEFT")
P.nameHint:SetText("On Forever, a full name (First Last) lets Retold link them to your books.")
P.nameHint:Hide()
function P.SyncNameHint()
    local first, last = P.Trim(P.firstInput:GetText()), P.Trim(P.lastInput:GetText())
    local one = not ns.state.selectedPlayerKey and first ~= "" and last == "" and not first:find("%s")
    if one then P.nameHint:Show() else P.nameHint:Hide() end
end
P.firstInput:HookScript("OnTextChanged", P.SyncNameHint)
P.lastInput:HookScript("OnTextChanged", P.SyncNameHint)
P.relInput = Input("RetoldPRelInput", -80, 6, 40)
P.relInput:SetWidth(144)
P.toneInput = Input("RetoldPToneInput", -80, 166, 40)
P.toneInput:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
P.relInput.tip = "Rival, mentor, best friend, guildmate ..."
P.epithetInput = Input("RetoldPEpithetInput", -120, 6, ns.COMPANION_EPITHET_MAX)
P.epithetInput:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)

-- The tags: a word with a color each, on or off
for i, t in ipairs(ns.COMPANION_TAGS) do
    local b = UI.CreateSleekButton(P.editor, 62, 20, "")
    b:SetPoint("TOPLEFT", (i - 1) * 66, -146)
    b.tipTitle = "|cff" .. t.color .. t.label .. "|r"
    b.tipText = "A tag on their portrait. Your AI is told the relationship."
    b:SetScript("OnClick", function()
        P.tagOn[t.key] = not P.tagOn[t.key] or nil
        P.SyncTags()
    end)
    P.tagBtns[i] = b
end
function P.SyncTags()
    for i, t in ipairs(ns.COMPANION_TAGS) do
        local b = P.tagBtns[i]
        b:SetText("|cff" .. (P.tagOn[t.key] and t.color or "8f9ba8") .. t.label .. "|r")
        if P.tagOn[t.key] then b:LockHighlight() else b:UnlockHighlight() end
    end
end

-- The note: a scrolling box with a letter cap, as high as the leaf allows
do
    local lbl = UI.Label(P.editor, "|cffffd100Who they are (note)|r |cff8f9ba8(who, voice, your history)|r", "GameFontHighlightSmall")
    lbl:SetPoint("TOPLEFT", 0, -174)
    local count = P.editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    count:SetPoint("TOPRIGHT", P.editor, "TOPRIGHT", -4, -174)
    local bg = CreateFrame("Frame", nil, P.editor, UI.BACKDROP)
    bg:SetPoint("TOPLEFT", 0, -188)
    bg:SetPoint("BOTTOMRIGHT", 0, 84)
    UI.Skin(bg, "field", { bg = { 0.07, 0.09, 0.12, 0.92 } })
    local scroll = CreateFrame("ScrollFrame", "RetoldPNoteInputScroll", bg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -5)
    scroll:SetPoint("BOTTOMRIGHT", -26, 5)
    local eb = CreateFrame("EditBox", "RetoldPNoteInput", scroll)
    eb:SetMultiLine(true)
    eb:SetFontObject(ChatFontNormal)
    eb:SetMaxLetters(NOTE_MAX)
    eb:SetWidth(280)
    eb:SetHeight(40)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnTextChanged", function(self)
        count:SetText(string.format("%d / %d", #(self:GetText() or ""), NOTE_MAX))
        scroll:UpdateScrollChildRect()
    end)
    if ScrollingEdit_OnCursorChanged then
        eb:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged)
        eb:SetScript("OnUpdate", function(self, elapsed)
            if ScrollingEdit_OnUpdate then pcall(ScrollingEdit_OnUpdate, self, elapsed, scroll) end
        end)
    end
    bg:EnableMouse(true)
    bg:SetScript("OnMouseDown", function() eb:SetFocus() end)
    scroll:SetScrollChild(eb)
    eb.bg, eb.scroll = bg, scroll
    P.noteInput = eb
end

-- What the game told about them (two lines above the buttons)
P.whoText = P.editor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
P.whoText:SetJustifyH("LEFT")
P.whoText:SetWordWrap(false)
P.metText = P.editor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
P.metText:SetJustifyH("LEFT")
P.metText:SetWordWrap(false)

P.captureBtn = UI.CreateSleekButton(P.editor, 70, 22, "Capture")
P.captureBtn.tipTitle = "|cffffd100Capture Target|r"
P.captureBtn.tipText = "Save or update who you target: a player, an NPC or a companion pet (or who last whispered you). Shortcut: Shift+C from the world."

P.saveBtn = UI.CreateSleekButton(P.editor, 58, 22, "Save", "gold")

P.delBtn = UI.CreateSleekButton(P.editor, 56, 22, "Delete", "danger")
P.delBtn.tipTitle = "|cffff6b6bDelete|r"
P.delBtn.tipText = "Deletes this companion after asking once. Old Full Logs keep the notes they were recorded with."

-- 0.6.3: the button row sits at the bottom, sized to its text, and wraps
-- onto two lines when the pane is narrow (UI.FlowRow); the two lines of
-- facts and the note box end above it
function P.Layout()
    -- (each half on its own page of the ledger)
    P.PlacePages()
    local W, H = P.editor:GetWidth() or 0, P.editor:GetHeight() or 0
    if W < 50 or H < 50 then return end
    local left, right = { P.captureBtn, P.saveBtn }, { P.delBtn }
    local h = UI.FlowRow(P.editor, left, right, { y = 0 })
    UI.FlowRow(P.editor, left, right, { y = H - h - 2 })
    P.metText:ClearAllPoints()
    P.metText:SetPoint("BOTTOMLEFT", 2, h + 8)
    P.metText:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
    P.whoText:ClearAllPoints()
    P.whoText:SetPoint("BOTTOMLEFT", P.metText, "TOPLEFT", 0, 3)
    P.whoText:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
    P.noteInput.bg:SetPoint("BOTTOMRIGHT", 0, h + 42)
    local w = P.noteInput.scroll:GetWidth()
    if w and w > 50 then P.noteInput:SetWidth(w) end
end

local function V(x, fallback) return (x and x ~= "") and x or fallback end

-- "Lvl 21 Night Elf Hunter" with the class in its color
function P.WhoLine(data)
    local cls = data.classFile or ns.ClassToken(data.class)
    local kind = (data.kind == "npc" and "NPC") or (data.kind == "pet" and "Companion pet") or nil
    local bits = {}
    if V(data.level) then table.insert(bits, "Lvl " .. data.level) end
    if V(data.race) then table.insert(bits, data.race) end
    if V(data.class) then table.insert(bits, cls and ns.ColorizeClass(data.class, cls) or data.class) end
    if kind then table.insert(bits, "|cffb39ddb" .. kind .. "|r") end
    return table.concat(bits, " ")
end

local function SetInfo(data)
    if not data then
        P.whoText:SetText("|cff8f9ba8Type a name and click Save,|r")
        P.metText:SetText("|cff8f9ba8or target someone and click Capture.|r")
        return
    end
    local who = P.WhoLine(data)
    P.whoText:SetText("|cffffd100Who:|r " .. (who ~= "" and who or "-") .. "   |cffffd100Guild:|r " .. V(data.guild, "-"))
    local met = V(data.firstMet, "-")
    if V(data.firstMetPlace) then met = met .. " in " .. data.firstMetPlace end
    P.metText:SetText("|cffffd100First met:|r " .. met .. "   |cffffd100Last seen:|r " .. V(data.lastSeen, "never"))
end

local function SyncButtons(data)
    P.Layout()
    if data then P.delBtn:Enable() else P.delBtn:Disable() end
end

-- Fills the editor with a companion (nil: an empty one for somebody new)
function UI.LoadPlayerIntoEditor(key)
    ns.state.selectedPlayerKey = key
    local data = key and RetoldDB.players[key]
    local fName, lName = "", ""
    if data then fName, lName = ns.SplitFullName(key) end
    P.editTitle:SetText(data and "|cffffd100Edit companion|r" or "|cffffd100A new companion|r")
    P.doneBtn.fs:SetText(data and "|cffffd100< Back to their page|r" or "|cffffd100< Back|r")
    P.firstInput:SetText(fName)
    P.lastInput:SetText(lName)
    P.SyncNameHint()
    P.relInput:SetText(data and data.relationship or "")
    P.toneInput:SetText(data and data.tone or "")
    P.epithetInput:SetText(data and data.epithet or "")
    P.noteInput:SetText(data and data.note or "")
    P.tagOn = {}
    for _, k in ipairs(data and type(data.tags) == "table" and data.tags or {}) do P.tagOn[k] = true end
    P.SyncTags()
    SetInfo(data)
    SyncButtons(data)
end

-- Opens the editor on a companion, or empty for somebody new
function P.Edit(key)
    P.mode = "EDIT"
    UI.LoadPlayerIntoEditor(key and RetoldDB.players[key] and key or nil)
    UI.RefreshPlayersTab()
    if not key then P.firstInput:SetFocus() end
end

-- Shows a companion: their portrait picked on the wall, their page beside it
function UI.OpenCompanion(key)
    P.mode = "PAGE"
    ns.state.selectedPlayerKey = key
    P.reveal = key
    UI.RefreshPlayersTab()
end

-- Saves or updates who you target (or who last whispered you)
function P.CaptureTarget()
    local name, unit
    if UnitExists("target") then
        name, unit = ns.UnitCompanionName("target"), "target"
    elseif ns.state.lastDirectAuthor then
        name = ns.state.lastDirectAuthor
    end
    if not name then
        UI.SetStatus("Target someone (or get a whisper/say) first.", "error")
        return
    end
    local key, isNew = ns.SaveOrUpdatePlayer(name, unit, "hand")
    if key then
        UI.SetStatus((isNew and "Added companion: " or "Updated companion: ") .. key, "good")
        UI.OpenCompanion(key)
    end
end
P.captureBtn:SetScript("OnClick", P.CaptureTarget)

-- 0.8.0: everyone in your group at once
function P.AddParty()
    if not (IsInGroup and IsInGroup()) then
        UI.SetStatus("You are not in a group.", "error")
        return
    end
    local added, known = ns.AddGroupAsCompanions()
    if #added == 0 then
        UI.SetStatus(known > 0 and "Everyone in your group is a companion already." or "Nobody in your group could be added yet.", known > 0 and "good" or "error")
    else
        UI.SetStatus("Added " .. #added .. " companion" .. (#added == 1 and "" or "s") .. ": " .. table.concat(added, ", "), "good")
        UI.OpenCompanion(added[1])
    end
end

P.saveBtn:SetScript("OnClick", function()
    UI.EnsureOptions()
    local newName = ns.JoinFullName(Trim(P.firstInput:GetText()), Trim(P.lastInput:GetText()))
    if newName == "" then
        UI.SetStatus("Type a name first.", "error")
        return
    end
    local tags = {}
    for _, t in ipairs(ns.COMPANION_TAGS) do if P.tagOn[t.key] then tags[#tags + 1] = t.key end end
    local fields = {
        relationship = P.relInput:GetText(), tone = P.toneInput:GetText(),
        note = (P.noteInput:GetText() or ""):gsub("||", "|"),
        epithet = (P.epithetInput:GetText() or ""):gsub("||", "|"), tags = tags,
    }
    local sel = ns.state.selectedPlayerKey
    if sel and RetoldDB.players[sel] then
        -- A rename never overwrites another companion (any case)
        local ok, res = ns.RenameCompanion(sel, newName)
        if not ok then
            UI.SetStatus(res, "error")
            return
        end
        newName = res
        ns.UpdateCompanion(newName, fields)
    else
        local key, why = ns.CreateCompanion(newName, fields)
        if not key then
            UI.SetStatus(why, "error")
            return
        end
        newName = key
    end
    UI.SetStatus("Saved companion: " .. newName, "good")
    UI.OpenCompanion(newName)
end)

P.delBtn:SetScript("OnClick", function()
    UI.EnsureOptions()
    P.Remove(ns.state.selectedPlayerKey)
end)

UI.SetSectionOnShow("PLAYERS", function()
    -- (1.0: opened on the letters, from the book on the table or the note)
    local as = P.openAs
    P.openAs = nil
    local k = not as and UnitExists("target") and ns.CompanionByName(ns.UnitCompanionName("target"))
    P.mode = as or "PAGE"
    if as then
        ns.state.selectedPlayerKey = nil
    elseif k then
        if ns.Get("autoUpdateKnown") then ns.CaptureVisibleUnitFields("target", RetoldDB.players[k]) end
        ns.state.selectedPlayerKey = k
        P.reveal = k
    elseif not (ns.state.selectedPlayerKey and RetoldDB.players[ns.state.selectedPlayerKey]) then
        ns.state.selectedPlayerKey = nil
    end
    UI.RefreshPlayersTab()
end)

view:SetScript("OnHide", function()
    for _, eb in ipairs({ P.firstInput, P.lastInput, P.relInput, P.toneInput, P.epithetInput, P.noteInput, P.search }) do
        eb:ClearFocus()
    end
end)

-- 0.6.1: "Add as Retold companion" (right-click menu) says so with
-- ns.Notify; open them here when the Companions view is showing
ns.Listen("companionAdded", function(key)
    if UI.frame:IsShown() and ns.state.section == "PLAYERS" then UI.OpenCompanion(key) end
end)
