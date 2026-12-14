local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- MY CHARACTER (0.8.2): your own character's journal, in the Companions
-- leaf. "My character" under the wall lays this page where a companion's
-- page lies (P.mode "SELF"): your name and who you are, a box to write an
-- entry in your character's voice, and the entries, newest first. A
-- dotted line marks what your AI gets (the newest entries, about 600
-- letters); older ones stay in the book. Click an entry to change or
-- delete it. The data is Features/People/Journal.lua.
-- =========================================================
local P, T = UI.companions, UI.ROOM_THEME
local K = UI.book
local PAD, BOX_H = 16, 62

local mine = CreateFrame("Frame", nil, P.side, UI.BACKDROP)
mine:SetAllPoints(P.side)
mine:Hide()
P.mine = mine
ns.WatchFrame(mine, "my character page")
mine.bg = mine:CreateTexture(nil, "BACKGROUND")
mine.bg:SetPoint("TOPLEFT", 3, -3)
mine.bg:SetPoint("BOTTOMRIGHT", -3, 3)

local function Line(parent, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end
mine.name = Line(mine, "GameFontNormalLarge")
pcall(mine.name.SetFont, mine.name, UI.GOLD_FONT, 17, "")
mine.name:SetWordWrap(false)
mine.who = Line(mine)
mine.who:SetWordWrap(false)
mine.rule = mine:CreateTexture(nil, "ARTWORK")
mine.rule:SetTexture(UI.SOLID_TEX)
mine.rule:SetHeight(1)
mine.intro = Line(mine, "GameFontHighlight")
mine.intro:SetSpacing(2)
-- 0.8.3: who you are as played, from your own RP profile (Total RP 3 or
-- MyRolePlay), read only: it is changed there, never here
mine.rp = Line(mine)
mine.rp:SetSpacing(2)
mine.rpBtn = UI.CreateSleekButton(mine, 128, 20, "Edit in Total RP 3", "tool")
mine.rpBtn.tipTitle = "|cffffd100Edit in Total RP 3|r"
mine.rpBtn.tipText = "Your profile belongs to Total RP 3: this opens it there. Retold only reads it and never changes it."
mine.rpBtn:SetScript("OnClick", function(self) if self.open then self.open() end end)
mine.rpBtn:Hide()
mine.quill = mine:CreateTexture(nil, "ARTWORK")
mine.quill:SetTexture("Interface\\AddOns\\Retold\\Media\\Book\\quill.png")
mine.quill:SetSize(84, 84)
if mine.quill.SetDesaturated then mine.quill:SetDesaturated(true) end
mine.quill:SetVertexColor(0.42, 0.28, 0.14, 0.55)
mine.quill:Hide()

-- ---------------------------------------------------------
-- The box for a new entry (or the one being changed)
-- ---------------------------------------------------------
do
    local bg = CreateFrame("Frame", nil, mine, UI.BACKDROP)
    bg:SetHeight(BOX_H)
    UI.Skin(bg, "field", { bg = { 0.97, 0.93, 0.84, 0.85 }, edge = { 0.55, 0.42, 0.26, 0.9 } })
    local scroll = CreateFrame("ScrollFrame", "RetoldMineScroll", bg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -5)
    scroll:SetPoint("BOTTOMRIGHT", -26, 5)
    local eb = CreateFrame("EditBox", "RetoldMineInput", scroll)
    eb:SetMultiLine(true)
    eb:SetFontObject(ChatFontNormal)
    eb:SetMaxLetters(ns.JOURNAL_ENTRY_MAX)
    eb:SetWidth(260)
    eb:SetHeight(40)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    if ScrollingEdit_OnCursorChanged then
        eb:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged)
        eb:SetScript("OnUpdate", function(self, elapsed)
            if ScrollingEdit_OnUpdate then pcall(ScrollingEdit_OnUpdate, self, elapsed, scroll) end
        end)
    end
    bg:EnableMouse(true)
    bg:SetScript("OnMouseDown", function() eb:SetFocus() end)
    scroll:SetScrollChild(eb)
    eb.hint = eb:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    eb.hint:SetPoint("TOPLEFT", 1, -1)
    eb.hint:SetText("Dear journal...")
    eb.count = mine:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    eb:SetScript("OnTextChanged", function(self)
        local n = #(self:GetText() or "")
        self.count:SetText(n .. " / " .. ns.JOURNAL_ENTRY_MAX)
        if n == 0 and not self:HasFocus() then self.hint:Show() else self.hint:Hide() end
        scroll:UpdateScrollChildRect()
    end)
    eb:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    eb:SetScript("OnEditFocusLost", function(self) if (self:GetText() or "") == "" then self.hint:Show() end end)
    eb.bg, eb.scroll = bg, scroll
    P.mineInput = eb
end

mine.writeBtn = UI.CreateSleekButton(mine, 108, 22, "Write it down", "gold")
mine.writeBtn.tipTitle = "|cffffd100Write it down|r"
mine.writeBtn.tipText = "Adds the entry to your character's journal. Your newest entries go with your copies and Full Logs, so the tellings sound like your character."
mine.saveBtn = UI.CreateSleekButton(mine, 58, 22, "Save", "gold")
mine.saveBtn.tipTitle = "|cffffd100Save|r"
mine.saveBtn.tipText = "Keeps the new words. The entry keeps its day."
mine.cancelBtn = UI.CreateSleekButton(mine, 64, 22, "Cancel", "tool")
mine.delBtn = UI.CreateSleekButton(mine, 60, 22, "Delete", "danger")
mine.delBtn.tipTitle = "|cffff6b6bDelete|r"
mine.delBtn.tipText = "Deletes this entry after asking once."

-- ---------------------------------------------------------
-- The entries, newest first, in a list that scrolls with the wheel
-- ---------------------------------------------------------
mine.list = CreateFrame("ScrollFrame", nil, mine)
mine.list.child = CreateFrame("Frame", nil, mine.list)
mine.list.child:SetSize(10, 10)
mine.list:SetScrollChild(mine.list.child)
mine.list:EnableMouseWheel(true)
mine.list:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, (tonumber(self.child:GetHeight()) or 0) - (tonumber(self:GetHeight()) or 0))
    self:SetVerticalScroll(math.max(0, math.min(max, (tonumber(self:GetVerticalScroll()) or 0) - delta * 40)))
end)
mine.cut = mine.list.child:CreateTexture(nil, "ARTWORK")
mine.cut:SetTexture(UI.SOLID_TEX)
mine.cut:SetHeight(1)
mine.cutNote = Line(mine.list.child)
mine.cutNote:SetJustifyH("CENTER")
mine.foot = Line(mine)
mine.foot:SetJustifyH("RIGHT")
P.mineRows = {}

local function Row(i)
    local r = P.mineRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, mine.list.child)
    r.day = Line(r)
    r.day:SetPoint("TOPLEFT", 0, 0)
    r.text = Line(r, "GameFontHighlight")
    r.text:SetPoint("TOPLEFT", 8, -14)
    r.text:SetSpacing(2)
    r.hl = r:CreateTexture(nil, "BACKGROUND")
    r.hl:SetAllPoints(r)
    r.hl:SetTexture(UI.SOLID_TEX)
    r.hl:SetVertexColor(0.55, 0.38, 0.18, 0.10)
    r.hl:Hide()
    r:SetScript("OnEnter", function(self)
        self.hl:Show()
        UI.Tooltip(self, "|cffffd100" .. (self.when or "") .. "|r", "Click to change or delete this entry.")
    end)
    r:SetScript("OnLeave", function(self) if P.mineEdit ~= self.id then self.hl:Hide() end UI.HideTooltip() end)
    r:SetScript("OnClick", function(self) P.EditMine(self.id) end)
    r.tipAnchor = "ANCHOR_LEFT"
    P.mineRows[i] = r
    return r
end

local function Hex(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end

-- Who you are, from the game: "Lvl 32 Night Elf Hunter"
local function MyWho()
    local cls, cf, race
    if UnitClass then
        local ok, c, f = pcall(UnitClass, "player")
        if ok then cls, cf = ns.SafeStr(c), ns.SafeStr(f) end
    end
    if UnitRace then
        local ok, r = pcall(UnitRace, "player")
        if ok then race = ns.SafeStr(r) end
    end
    local level = UnitLevel and ns.SafeNum(UnitLevel("player")) or nil
    return P.WhoLine({ level = level, race = race, class = cls, classFile = cf })
end

-- Lays the box's buttons: Write it down, or Save / Cancel / Delete while
-- an entry is being changed. Returns the y under the row.
local function Buttons(y, textW)
    local editing = P.mineEdit ~= nil
    mine.writeBtn:SetShown(not editing)
    mine.saveBtn:SetShown(editing)
    mine.cancelBtn:SetShown(editing)
    mine.delBtn:SetShown(editing)
    local left = editing and { mine.saveBtn, mine.cancelBtn, mine.delBtn } or { mine.writeBtn }
    local h = UI.FlowRow(mine, left, nil, { x = PAD, y = -y, width = textW - 70 })
    P.mineInput.count:ClearAllPoints()
    P.mineInput.count:SetPoint("TOPRIGHT", mine, "TOPLEFT", PAD + textW, y - 5)
    return y - h - 10
end

function P.ShowMine()
    local style = K.Style()
    local ink, head, muted = style.body, style.head, style.muted
    mine.bg:SetTexture(UI.storyBook.Art(style.tex))
    local tone = (K.Night() and 1) or 0.82
    mine.bg:SetVertexColor(tone, tone * 0.97, tone * 0.92)
    UI.Skin(mine, "leaf", { bg = { 0, 0, 0, 0 }, edge = T.leaf.edge })
    local mr, mg, mb = Hex(muted)
    mine.rule:SetVertexColor(mr, mg, mb, 0.6)
    mine.cut:SetVertexColor(mr, mg, mb, 0.7)
    for _, fs in ipairs({ mine.who, mine.intro, mine.rp }) do fs:SetTextColor(ink[1], ink[2], ink[3]) end
    P.mineInput:SetTextColor(ink[1] * 0.8, ink[2] * 0.8, ink[3] * 0.8)

    local W = mine:GetWidth() or 320
    local textW = math.max(120, W - 2 * PAD)
    local key = ns.MyJournalKey()
    local j = ns.GetJournal(key)
    local name = (j and j.name) or (ns.PlayerName and ns.PlayerName()) or "My character"
    mine.name:ClearAllPoints()
    mine.name:SetPoint("TOPLEFT", PAD, -PAD)
    mine.name:SetWidth(textW)
    mine.name:SetText("|cff" .. head .. name .. "|r")
    local y = -PAD - 24
    mine.who:ClearAllPoints()
    mine.who:SetPoint("TOPLEFT", PAD, y)
    mine.who:SetWidth(textW)
    mine.who:SetText(K.Inked("|cff" .. muted .. "My character|r   " .. MyWho()))
    y = y - 20
    mine.rule:ClearAllPoints()
    mine.rule:SetPoint("TOPLEFT", PAD, y)
    mine.rule:SetWidth(textW)
    y = y - 8

    -- 0.8.3: your RP profile, read only, with a way to change it where it
    -- belongs
    local rp = ns.ReadMyRpProfile and ns.ReadMyRpProfile() or nil
    local rpText = rp and P.RpProfileText(rp, head, muted, { looks = true, aboutMax = 160 }) or nil
    if not rp and ns.RpSourceName and ns.RpSourceName() and not ns.RpProfilesOn() then
        rpText = "|cff" .. muted .. "Your " .. ns.RpSourceName() .. " profile is not read (Options > Privacy & About > Read RP profiles).|r"
    end
    mine.rpBtn.open = rp and ns.RpProfileOpener and ns.RpProfileOpener(nil, true) or nil
    mine.rpBtn:ClearAllPoints()
    if mine.rpBtn.open then
        mine.rpBtn:SetPoint("TOPRIGHT", mine, "TOPLEFT", PAD + textW, y + 2)
        mine.rpBtn:Show()
    else
        mine.rpBtn:Hide()
    end
    mine.rp:ClearAllPoints()
    if rpText then
        mine.rp:SetPoint("TOPLEFT", PAD, y)
        mine.rp:SetWidth(textW)
        mine.rp:SetText(K.Inked(rpText))
        mine.rp:Show()
        y = y - math.ceil((mine.rp:GetStringHeight() or 40) + 10)
        if P.mineRpNote ~= (rp and rp.source or "off") then
            P.mineRpNote = rp and rp.source or "off"
            if ns.SelfCheckSeen then ns.SelfCheckSeen("my character page", "rp profile: " .. P.mineRpNote) end
        end
    else
        mine.rp:SetText("")
        mine.rp:Hide()
    end

    local entries = ns.JournalEntries(key)
    local empty = #entries == 0
    mine.intro:ClearAllPoints()
    if empty then
        mine.intro:SetPoint("TOPLEFT", PAD, y)
        mine.intro:SetWidth(textW)
        mine.intro:SetText("Write here in your character's own voice: what they think, fear and hope, what happened to them today. "
            .. "Your newest entries go with your copies and Full Logs, so the tellings sound like your character.")
        mine.intro:Show()
        y = y - math.ceil((mine.intro:GetStringHeight() or 40) + 8)
    else
        mine.intro:Hide()
    end
    local box = P.mineInput.bg
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", PAD, y)
    box:SetWidth(textW)
    local w = P.mineInput.scroll:GetWidth()
    P.mineInput:SetWidth((w and w > 50) and w or (textW - 32))
    y = Buttons(y - BOX_H - 4, textW)

    if empty then
        mine.list:Hide()
        mine.foot:SetText("")
        mine.quill:ClearAllPoints()
        mine.quill:SetPoint("TOP", mine, "TOPLEFT", W / 2, y - 24)
        mine.quill:Show()
        if P.mineNote ~= "empty" then
            P.mineNote = "empty"
            if ns.SelfCheckSeen then ns.SelfCheckSeen("my character page", "empty with quill") end
        end
        return
    end
    mine.quill:Hide()
    if P.mineNote ~= "entries" then
        P.mineNote = "entries"
        if ns.SelfCheckSeen then ns.SelfCheckSeen("my character page", "entries") end
    end

    -- the entries under the box, the AI's ones above the dotted line
    mine.foot:ClearAllPoints()
    mine.foot:SetPoint("BOTTOMRIGHT", mine, "BOTTOMRIGHT", -PAD, PAD - 6)
    mine.foot:SetText("|cff" .. muted .. #entries .. (#entries == 1 and " entry" or " entries") .. "|r")
    local list = mine.list
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", PAD, y)
    list:SetPoint("BOTTOMRIGHT", mine, "BOTTOMRIGHT", -PAD, PAD + 8)
    list:Show()
    list.child:SetWidth(textW)
    local forAI = ns.JournalForAI(key)
    local cy = 0
    mine.cut:Hide()
    mine.cutNote:Hide()
    for i, e in ipairs(entries) do
        if i == #forAI + 1 then
            mine.cut:ClearAllPoints()
            mine.cut:SetPoint("TOPLEFT", list.child, "TOPLEFT", 0, -(cy + 2))
            mine.cut:SetWidth(textW)
            mine.cut:Show()
            mine.cutNote:ClearAllPoints()
            mine.cutNote:SetPoint("TOPLEFT", list.child, "TOPLEFT", 0, -(cy + 6))
            mine.cutNote:SetWidth(textW)
            mine.cutNote:SetText("|cff" .. muted .. "Copies and Full Logs carry the entries above; older ones stay here.|r")
            mine.cutNote:Show()
            cy = cy + 24
        end
        local r = Row(i)
        local ai = i <= #forAI
        r.id = e.id
        r.when = ns.FriendlyDay(e.at)
        r.day:SetText("|cff" .. (ai and head or muted) .. r.when .. "|r")
        r.text:SetWidth(textW - 8)
        r.text:SetText(e.text)
        local a = ai and 1 or 0.72
        r.text:SetTextColor(ink[1], ink[2], ink[3], a)
        local h = 14 + math.ceil(r.text:GetStringHeight() or 14) + 8
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", list.child, "TOPLEFT", 0, -cy)
        r:SetSize(textW, h)
        if P.mineEdit == e.id then r.hl:Show() else r.hl:Hide() end
        r:Show()
        cy = cy + h
    end
    for i = #entries + 1, #P.mineRows do P.mineRows[i]:Hide() end
    list.child:SetHeight(math.max(10, cy))
    local max = math.max(0, cy - (tonumber(list:GetHeight()) or 0))
    if (tonumber(list:GetVerticalScroll()) or 0) > max then list:SetVerticalScroll(max) end
end

-- ---------------------------------------------------------
-- Opening the page, writing, changing and deleting entries
-- ---------------------------------------------------------
function P.OpenMine()
    P.mode = "SELF"
    P.mineEdit = nil
    P.mineInput:SetText("")
    mine.list:SetVerticalScroll(0)
    UI.RefreshPlayersTab()
end

function P.EditMine(id)
    for _, e in ipairs(ns.JournalEntries(ns.MyJournalKey())) do
        if e.id == id then
            P.mineEdit = id
            P.mineInput:SetText(e.text)
            P.mineInput:SetFocus()
            P.ShowMine()
            return
        end
    end
end

local function StopEditing()
    P.mineEdit = nil
    P.mineInput:SetText("")
    P.mineInput:ClearFocus()
end

mine.writeBtn:SetScript("OnClick", function()
    local e, why = ns.AddJournalEntry(P.mineInput:GetText())
    if not e then
        UI.SetStatus(why, "error")
        return
    end
    StopEditing()
    mine.list:SetVerticalScroll(0)
    P.ShowMine()
    UI.SetStatus("Written in your journal.", "good")
end)
mine.saveBtn:SetScript("OnClick", function()
    local e, why = ns.EditJournalEntry(ns.MyJournalKey(), P.mineEdit, P.mineInput:GetText())
    if not e then
        UI.SetStatus(why, "error")
        return
    end
    StopEditing()
    P.ShowMine()
    UI.SetStatus("Entry saved.", "good")
end)
mine.cancelBtn:SetScript("OnClick", function()
    StopEditing()
    P.ShowMine()
end)
mine.delBtn:SetScript("OnClick", function()
    local id = P.mineEdit
    if not id then return end
    UI.ShowPrompt("|cffffd100Delete this journal entry?|r\n|cffd7c4a3Full Logs you already copied keep it.|r",
        "|cffff6b6bDelete|r", function()
            ns.DeleteJournalEntry(ns.MyJournalKey(), id)
            StopEditing()
            if mine:IsVisible() then P.ShowMine() end
            UI.SetStatus("Entry deleted.", "good")
        end, "Keep", nil)
end)

-- "My character" under the wall, first of the links
P.mineLink = P.Link(P.wall, "My character", function() P.OpenMine() end, "My character",
    "Your character's journal: write in their own voice. The newest entries go with your copies and Full Logs.")
P.mineLink:SetPoint("BOTTOMLEFT", 8, P.FOOT_Y)
P.mineLink.under = P.mineLink:CreateTexture(nil, "ARTWORK")
P.mineLink.under:SetTexture(UI.SOLID_TEX)
P.mineLink.under:SetHeight(1)
P.mineLink.under:SetPoint("TOPLEFT", P.mineLink.fs, "BOTTOMLEFT", 0, -1)
P.mineLink.under:SetPoint("TOPRIGHT", P.mineLink.fs, "BOTTOMRIGHT", 0, -1)
P.partyLink:ClearAllPoints()
P.partyLink:SetPoint("LEFT", P.mineLink, "RIGHT", 18, 0)
function P.SyncMineLink()
    local on = P.mode == "SELF"
    P.mineLink:SetLabel("My character", on and "ff6b4a" or "ffd100")
    P.mineLink.under:SetVertexColor(1, on and 0.42 or 0.82, on and 0.29 or 0, on and 0.9 or 0.5)
end

mine:HookScript("OnHide", function() P.mineInput:ClearFocus() end)
ns.Listen("rpProfilesChanged", function()
    if mine:IsVisible() and not P.mineEdit then P.ShowMine() end
end)
ns.Listen("journalChanged", function()
    if mine:IsVisible() and not P.mineEdit then P.ShowMine() end
end)
