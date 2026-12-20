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
P.side = CreateFrame("Frame", nil, view)
P.wall = CreateFrame("Frame", nil, view)

function P.PlacePages()
    local pages = UI.LeafPages and UI.LeafPages()
    local oldW = P.side:GetWidth() or 0
    local oldWallW = P.wall:GetWidth() or 0
    -- (1.4: the Companions place on the open book holds the right page:
    -- it fills the frame the place gave it, P.hosted, UI_CompPlace.lua)
    -- (Build 4: and the wall is lent to its left page, P.wallHost, placed
    -- by UI_CompanionWallFit.lua)
    if P.hosted or P.wallHost then
        if P.hosted then
            P.side:ClearAllPoints()
            P.side:SetAllPoints(P.hosted)
        end
        return
    end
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

-- (the note under the name boxes has its own line: everything below sits this much lower)
local NOTE_DROP = 14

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
    UI.Label(P.editor, "Relationship", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 0, -66 - NOTE_DROP)
    UI.Label(P.editor, "Tone", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 160, -66 - NOTE_DROP)
    UI.Label(P.editor, "|cffffd100Epithet|r |cff8f9ba8(one short line under their name)|r", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 0, -106 - NOTE_DROP)
end

P.firstInput = Input("RetoldPFirstInput", -40, 6)
P.firstInput:SetWidth(104)
P.lastInput = Input("RetoldPLastInput", -40, 126)
P.lastInput:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
-- 1.1.0: a quiet hint (not a block) when a new companion is typed as one word
P.nameHint = P.editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
P.nameHint:SetPoint("TOPLEFT", 6, -62)
P.nameHint:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
P.nameHint:SetJustifyH("LEFT")
P.nameHint:SetWordWrap(false)
P.nameHint:SetText("On Forever, a full name (First Last) lets Retold link them to your books.")
P.nameHint:Hide()
function P.SyncNameHint()
    local first, last = P.Trim(P.firstInput:GetText()), P.Trim(P.lastInput:GetText())
    local one = not ns.state.selectedPlayerKey and first ~= "" and last == "" and not first:find("%s")
    if one then P.nameHint:Show() else P.nameHint:Hide() end
end
P.firstInput:HookScript("OnTextChanged", P.SyncNameHint)
P.lastInput:HookScript("OnTextChanged", P.SyncNameHint)
P.relInput = Input("RetoldPRelInput", -80 - NOTE_DROP, 6, 40)
P.relInput:SetWidth(144)
P.toneInput = Input("RetoldPToneInput", -80 - NOTE_DROP, 166, 40)
P.toneInput:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
P.relInput.tip = "Rival, mentor, best friend, guildmate ..."
P.epithetInput = Input("RetoldPEpithetInput", -120 - NOTE_DROP, 6, ns.COMPANION_EPITHET_MAX)
P.epithetInput:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)

-- The tags: a word with a color each, on or off
for i, t in ipairs(ns.COMPANION_TAGS) do
    local b = UI.CreateSleekButton(P.editor, 62, 20, "")
    b:SetPoint("TOPLEFT", (i - 1) * 66, -146 - NOTE_DROP)
    b.tipTitle = "|cff" .. t.color .. t.label .. "|r"
    b.tipText = "A tag on their portrait. Your own storyteller is told it too."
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

-- 1.2: the personality, none to two of seven words (no hover text). Picking
-- a third drops the oldest pick. Saved only when changed, as "manual".
P.traitBtns, P.traitPick = {}, {}
UI.Label(P.editor, "|cffffd100Personality|r |cff8f9ba8(up to two)|r", "GameFontHighlightSmall"):SetPoint("TOPLEFT", 0, -174 - NOTE_DROP)
for i, t in ipairs(ns.COMPANION_TRAITS) do
    local b = UI.CreateSleekButton(P.editor, 92, 20, "")
    b:SetPoint("TOPLEFT", ((i - 1) % 4) * 96, -188 - NOTE_DROP - math.floor((i - 1) / 4) * 24)
    b:EnableMouse(true)
    b:RegisterForClicks("LeftButtonUp")
    b:SetFrameLevel(P.editor:GetFrameLevel() + 4)
    b.pick = b:CreateTexture(nil, "BACKGROUND")
    b.pick:SetAllPoints(b)
    b.pick:SetTexture(UI.SOLID_TEX)
    b.pick:SetVertexColor(0.55, 0.15, 0.10, 0.20)
    b.pick:Hide()
    b:SetScript("OnClick", function()
        local at
        for j, k in ipairs(P.traitPick) do if k == t.key then at = j end end
        if at then
            table.remove(P.traitPick, at)
        else
            if #P.traitPick >= 2 then table.remove(P.traitPick, 1) end
            P.traitPick[#P.traitPick + 1] = t.key
        end
        P.traitsTouched = true
        P.SyncTraits()
    end)
    P.traitBtns[i] = b
end
P.traitSrc = P.editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
P.traitSrc:SetPoint("TOPLEFT", 4, -240 - NOTE_DROP)
P.traitSrc:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
P.traitSrc:SetJustifyH("LEFT")
P.traitSrc:SetWordWrap(false)
function P.SyncTraits()
    local on = {}
    for _, k in ipairs(P.traitPick) do on[k] = true end
    for i, t in ipairs(ns.COMPANION_TRAITS) do
        local b = P.traitBtns[i]
        b:SetText("|cff" .. (on[t.key] and "ffd100" or "8f9ba8") .. t.label .. "|r")
        if on[t.key] then b:LockHighlight(); b.pick:Show() else b:UnlockHighlight(); b.pick:Hide() end
    end
    -- where the list came from, and what other addons are linked
    local data = ns.state.selectedPlayerKey and RetoldDB.players[ns.state.selectedPlayerKey]
    local bits = {}
    -- (shown while the picked words still equal the saved ones; once they
    -- differ, nothing: after Save they are the player's own and say nothing)
    local same = data and type(data.traits) == "table" and #data.traits == #P.traitPick
    if same then for i, k in ipairs(data.traits) do if P.traitPick[i] ~= k then same = false end end end
    if data and same and #P.traitPick > 0 and type(data.traitsFrom) == "table" then
        local from = {}
        for _, k in ipairs(data.traitsFrom) do
            if k ~= "manual" then from[#from + 1] = ns.COMPANION_TRAIT_SOURCES[k] or k end
        end
        if #from > 0 then bits[#bits + 1] = "From " .. table.concat(from, ", ") end
    end
    if data and type(data.linked) == "table" then
        local names = { socialdiary = "Social Diary", trp3 = "Total RP 3", rts = "Road to Sixty" }
        local got = {}
        for _, k in ipairs({ "socialdiary", "trp3", "rts" }) do
            local l = data.linked[k]
            if type(l) == "table" then
                got[#got + 1] = names[k] .. ((k == "trp3" and l.relationName) and (" (" .. l.relationName .. ")") or "")
            end
        end
        if #got > 0 then bits[#bits + 1] = "Linked: " .. table.concat(got, ", ") end
    end
    P.traitSrc:SetText("|cff8f9ba8" .. table.concat(bits, "   ") .. "|r")
end

-- The note: a scrolling box with a letter cap, as high as the leaf allows
do
    local lbl = UI.Label(P.editor, "|cffffd100Who they are (note)|r |cff8f9ba8(who they are, your history)|r", "GameFontHighlightSmall")
    lbl:SetPoint("TOPLEFT", 0, -256 - NOTE_DROP)
    local count = P.editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    count:SetPoint("TOPRIGHT", P.editor, "TOPRIGHT", -4, -256 - NOTE_DROP)
    local bg = CreateFrame("Frame", nil, P.editor, UI.BACKDROP)
    bg:SetPoint("TOPLEFT", 0, -270 - NOTE_DROP)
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
P.seenText = P.editor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
P.seenText:SetJustifyH("LEFT")
P.seenText:SetWordWrap(false)

P.captureBtn = UI.CreateSleekButton(P.editor, 70, 22, "Capture")
P.captureBtn.tipTitle = "|cffffd100Capture Target|r"
P.captureBtn.tipText = "Save or update who you target: a player, an NPC or a companion pet (or who last spoke to you in /say)."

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
    P.seenText:ClearAllPoints()
    P.seenText:SetPoint("BOTTOMLEFT", 2, h + 8)
    P.seenText:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
    P.metText:ClearAllPoints()
    P.metText:SetPoint("BOTTOMLEFT", P.seenText, "TOPLEFT", 0, 3)
    P.metText:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
    P.whoText:ClearAllPoints()
    P.whoText:SetPoint("BOTTOMLEFT", P.metText, "TOPLEFT", 0, 3)
    P.whoText:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
    P.noteInput.bg:SetPoint("BOTTOMRIGHT", 0, h + 56)
    local w = P.noteInput.scroll:GetWidth()
    if w and w > 50 then P.noteInput:SetWidth(w) end
    if C_Timer and C_Timer.After then C_Timer.After(0.2, P.LogLayout) end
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

-- One muted line under the name boxes, only while they can be corrected
P.nameNote = P.editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
P.nameNote:SetPoint("TOPLEFT", 6, -62)
P.nameNote:SetPoint("RIGHT", P.editor, "RIGHT", -2, 0)
P.nameNote:SetJustifyH("LEFT")
P.nameNote:SetWordWrap(false)
P.nameNote:SetText("The name can still be corrected: no book or time together holds it yet.")
P.nameNote:Hide()
function P.SyncNameNote()
    local key = ns.state.selectedPlayerKey
    local show = key and RetoldDB.players[key] and not P.namesLocked
    P.nameNote:SetShown(show and true or false)
end

-- 1.2: first and last name are read-only for someone already a companion
-- (unless the name can still be corrected: ns.CompanionMayRename)
function P.LockNames(locked)
    for _, eb in ipairs({ P.firstInput, P.lastInput }) do
        eb:EnableMouse(not locked)
        if locked then
            eb:ClearFocus()
            eb:SetTextColor(0.55, 0.5, 0.42)
        else
            eb:SetTextColor(1, 1, 1)
        end
        if eb.SetEnabled then eb:SetEnabled(not locked) end
    end
    P.namesLocked = locked and true or false
end

-- 1.2: what the editor really shows, for the self-check at logout
function P.LogLayout()
    if not (ns.SelfCheckNote and P.editor:IsVisible()) then return end
    local function R(f)
        local w, h = f:GetWidth() or 0, f:GetHeight() or 0
        local x, y = f:GetLeft() or 0, f:GetTop() or 0
        local ex, ey = P.editor:GetLeft() or 0, P.editor:GetTop() or 0
        return string.format("%dx%d@%d,%d", w, h, x - ex, ey - y)
    end
    local sel = {}
    for _, k in ipairs(P.traitPick or {}) do sel[#sel + 1] = k end
    -- every personality word: size, level, mouse, picked, label cut or not
    local tb = {}
    for i, b in ipairs(P.traitBtns) do
        local lw = b.label and b.label.GetStringWidth and tonumber(b.label:GetStringWidth()) or 0
        tb[#tb + 1] = string.format("%s:%dpx text %d lvl %s mouse %s %s", ns.COMPANION_TRAITS[i].key,
            math.floor(tonumber(b:GetWidth()) or 0), math.floor(lw), tostring(b:GetFrameLevel()),
            tostring(b:IsMouseEnabled()), (b.pick and b.pick:IsShown()) and "picked" or "off")
    end
    -- the three facts lines: width of the text against the room, cut or not
    local fl = {}
    for _, pair in ipairs({ { "who", P.whoText }, { "met", P.metText }, { "seen", P.seenText } }) do
        local fs = pair[2]
        local tw, rw = tonumber(fs:GetStringWidth()) or 0, tonumber(fs:GetWidth()) or 0
        local cut = (fs.IsTruncated and fs:IsTruncated()) and "cut" or ((rw > 0 and tw > rw) and "cut" or "whole")
        fl[#fl + 1] = string.format("%s %d/%d %s", pair[1], math.floor(tw), math.floor(rw), cut)
    end
    ns.SelfCheckNote("companion editor footer", "lines [" .. table.concat(fl, ", ") .. "] note box height " .. math.floor(tonumber(P.noteInput.bg:GetHeight()) or 0))
    -- the note under the names against the row below it: its bottom edge above the labels' top
    local nb, rl = tonumber(P.nameNote:GetBottom()), P.relInput and tonumber(P.relInput:GetTop())
    local nt = tonumber(P.nameNote:GetTop())
    ns.SelfCheckNote("companion editor name note", string.format("note shown=%s lines=%s top=%s bottom=%s relInputTop=%s gapToRow=%s overlap=%s",
        tostring(P.nameNote:IsShown()), tostring(P.nameNote.GetNumLines and P.nameNote:GetNumLines() or "?"), tostring(nt and math.floor(nt)), tostring(nb and math.floor(nb)),
        tostring(rl and math.floor(rl)), tostring(nb and rl and math.floor(nb - (rl + 14)) or "?"), tostring(P.nameNote:IsShown() and nb and rl and nb < rl + 14 or false)))
    ns.SelfCheckNote("companion editor traits", "editor level " .. tostring(P.editor:GetFrameLevel()) .. " | " .. table.concat(tb, " | "))
    ns.SelfCheckNote("companion editor layout", string.format(
        "editor %s names %s locked=%s why=%s first=%s traitBtn1=%s traitBtn7=%s note=%s picked=[%s]",
        R(P.editor), R(P.firstInput), tostring(P.namesLocked), tostring(P.nameLockWhy or (P.namesLocked and "new" or "open")), tostring(P.firstInput:IsMouseEnabled()),
        R(P.traitBtns[1]), R(P.traitBtns[7]), R(P.noteInput.bg), table.concat(sel, ",")))
end

local function SetInfo(data)
    if not data then
        P.whoText:SetText("|cff8f9ba8Type a name and click Save,|r")
        P.metText:SetText("|cff8f9ba8or target someone and click Capture.|r")
        P.seenText:SetText("")
        return
    end
    local who = P.WhoLine(data)
    P.whoText:SetText("|cffffd100Who:|r " .. (who ~= "" and who or "-") .. "   |cffffd100Guild:|r " .. V(data.guild, "-"))
    local met = V(data.firstMet, "-")
    if V(data.firstMetPlace) then met = met .. " in " .. data.firstMetPlace end
    P.metText:SetText("|cffffd100First met:|r " .. met)
    P.seenText:SetText("|cffffd100Last seen:|r " .. V(data.lastSeen, "never"))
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
    P.traitPick, P.traitsTouched = {}, false
    for _, k in ipairs(data and type(data.traits) == "table" and data.traits or {}) do
        if #P.traitPick < 2 then P.traitPick[#P.traitPick + 1] = k end
    end
    P.SyncTraits()
    P.LockNames(data ~= nil and not (key and ns.CompanionMayRename(key)))
    P.nameLockWhy = data and key and ns.CompanionRenameBlock(key) or nil
    P.SyncNameNote()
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

-- Saves or updates who you target (or who last spoke to you in /say)
function P.CaptureTarget()
    local name, unit
    if UnitExists("target") then
        name, unit = ns.UnitCompanionName("target"), "target"
    elseif ns.state.lastDirectAuthor then
        name = ns.state.lastDirectAuthor
    end
    if not name then
        UI.SetStatus("Target someone (or have someone speak to you in /say) first.", "error")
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
    if P.traitsTouched then fields.traits = P.traitPick end
    local sel = ns.state.selectedPlayerKey
    if sel and RetoldDB.players[sel] then
        -- 1.2: a name is who they are; it is only corrected here while nothing
        -- holds it yet (ns.CompanionMayRename), through the one rename function
        if newName ~= sel and ns.CompanionMayRename(sel) then
            local ok, result = ns.RenameCompanion(sel, newName)
            if not ok then
                UI.SetStatus(result, "error")
                return
            end
            newName = result
        else
            newName = sel
        end
        ns.UpdateCompanion(newName, fields)
        if ns.state.selectedPlayerKey == sel then ns.state.selectedPlayerKey = newName end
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
    if UI.frame:IsShown() and (ns.state.section == "PLAYERS" or P.hosted) then UI.OpenCompanion(key) end
end)
