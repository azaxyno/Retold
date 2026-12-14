local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Clipboard & Export (1.1.1: AI & Copy and Copy tabs in one
-- tab): the live scene copy and Ctrl+C, the slice tabs (every tab and its
-- contents always stay editable), and, last, the optional templates for
-- your own AI. Rows are built from ns.SETTINGS like every tab.
-- =========================================================
local O = UI.options
local K = O.kit
local Note = function(parent, text, x, y)
    local fs = UI.Label(parent, text, "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    fs:SetJustifyV("TOP")
    return fs
end
local copyOn = function() return ns.RpCopyOn() end
-- (11 Dec) RP Copy is a button: its settings stay folded until it is pressed,
-- whatever the switch says. Folded at each start; not saved.
-- ONLY RP Copy is inside the fold (the switch, Ctrl+C, chat messages per
-- source, the RP reply template it pastes into and the Copy tabs editor).
-- The story templates and their options sit outside it, always shown, and
-- never follow the RP Copy switch.
O.copyOpen = false
local isOpen = function() return O.copyOpen == true end
local openCopy = function() return O.copyOpen == true and ns.RpCopyOn() end
O.copyFold = {
    inside = { "rpCopy switch", "Ctrl+C rows", "chat messages per source", "RP Template + reply length", "Copy tabs (SLICES)" },
    outside = { "fold button + RP Copy text", "story templates (TEMPLATES): Dungeon, Adventure, Raid, Natural name mix, Retold skill tick, README note" },
}
O.openFor = O.openFor or {}
for _, k in ipairs({ "AICOPY", "SLICES" }) do
    O.openFor[k] = function() O.copyOpen = true end
end
-- What the Clipboard & Export tab shows right now, inside and outside the fold
function O.CopyFoldNote(when)
    local t = O.tabs and O.tabs.COPY
    local shown, hidden = {}, {}
    for _, sc in ipairs(t and t.sections or {}) do
        local f = sc.frame
        local on = f and f.IsShown and f:IsShown()
        table.insert(on and shown or hidden, tostring(sc.key or sc.head or "?"))
    end
    local inner = {}
    for _, b in ipairs(O.copyFoldBlocks or {}) do
        local r = b.regions and b.regions[1]
        inner[#inner + 1] = b.name .. "=" .. ((r and r.IsShown and r:IsShown()) and "shown" or "hidden")
    end
    local note = string.format("%s: RP Copy %s, fold %s; sections shown: %s; hidden: %s; inside fold: %s; outside fold: %s; column %d px",
        when or "look", ns.RpCopyOn() and "on" or "off", O.copyOpen and "open" or "folded",
        table.concat(shown, ","), table.concat(hidden, ","), table.concat(inner, ","),
        table.concat(O.copyFold.outside, " | "), math.floor(t and t.height or 0))
    ns.Debug("ui", "options copy: " .. note)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("options copy fold", note) end
    return note
end

-- ---------------------------------------------------------
-- Scene and chat copy (RP Copy and Ctrl+C)
-- ---------------------------------------------------------
do
    local sec = O.Section("COPY", 10, "AICOPY", "Scene and chat copy")
    sec:Text("RP Copy is for people who want to use an AI for their RP interactions: it copies the live scene for your own AI to answer in character. Retold writes every book itself without it.")
    local btn
    btn = K.Button(sec.frame, "RP Copy settings", "Opens or folds the RP Copy settings: the switch, Ctrl+C, chat messages, the RP template and the copy tabs.", function()
        O.copyOpen = not O.copyOpen
        btn:SetText(O.copyOpen and "Hide RP Copy settings" or "RP Copy settings")
        UI.RefreshOptionsPage()
        O.CopyFoldNote(O.copyOpen and "opened" or "folded")
    end)
    sec:Buttons({ btn })
    sec:Rows({
        { key = "rpCopy", label = "RP Copy (live scene copy)",
          tip = "For people who use an AI for RP interactions. The live scene copy: the Copy view, Ctrl+C, slice tabs, Nearby companions and the RP reply template. Off: none of it runs and Retold keeps no chat for it. Recordings, companions and the Story Book still work.",
          after = function() O.LayoutNav() end },
    }, { shown = isOpen })
    sec:Text("|cffffb74dRP Copy is off: Ctrl+C, the Copy view and its chat buffers are not running.|r",
        { shown = function() return isOpen() and not copyOn() end, muted = false })
    sec:Rows({
        { key = "quickCtrlC", label = "Ctrl+C copies the scene",
          tip = "In the game world (no text box focused), Ctrl+C copies the last slice tab you used. Off by default: Ctrl+C is left to the game, and you copy from the Copy page (the window in the study).",
          after = function() UI.UpdateOverrideBindings() end },
        { key = "copyMode", label = "Ctrl+C style", names = { INSTANT = "Instant", BOX = "Copy box" },
          active = function() return ns.Get("quickCtrlC") end,
          tip = "Instant: hold Ctrl a blink, press C, done. Copy box (default): Ctrl+C shows the snapshot selected in a small box; Ctrl+C there copies it. With Instant, a Ctrl+key you press after holding Ctrl a moment can be taken by the copy." },
        { key = "quickNote", label = "Ask for an instruction on Ctrl+C",
          tip = "Ctrl+C first opens a one-line box for a quick instruction to your AI (\"be flirty\", \"reply to Thrall\"). Type it and press Ctrl+C right there: the scene is copied with it as its [Instruction] line. Esc copies without one.",
          after = function() UI.SyncCopyChip() end },
    }, { shown = openCopy, gapAbove = 0 })
    sec:Number("messages", "Chat messages per source",
        "How many recent messages each chat source puts in a snapshot. Expand on the Copy view doubles it.", { shown = openCopy, gapAbove = 0 })
    -- the RP reply template is what the live copy's Skill Call pastes into:
    -- it serves RP Copy only, so it folds with it
    sec:Text("|cffd8dee9Your character skill (one time):|r " .. K.MUTED .. "copy the RP Template, fill in your character, and make it a Skill or Project in your AI. " ..
        "Name its trigger after your character (like |cff69ccf0" .. ns.SkillCall(ns.DEFAULT_TRIGGER) .. "|r" .. K.MUTED .. ", the Skill Call every copy tab uses unless you change it).|r",
        { shown = openCopy, muted = false, gapAbove = 8 })
    local rpBtn = K.Button(sec.frame, "RP Template", "Opens the RP template to copy into your AI as a skill.",
        function() UI.OpenSkillTemplateModal("RP") end)
    rpBtn:SetIcon(UI.ICONS.COPY, 16)
    sec:Buttons({ rpBtn }, { shown = openCopy })
    sec:Rows({
        { key = "rpReplyLength", label = "Reply length", names = { SHORT = "Short", MEDIUM = "Medium", LONG = "Long" },
          tip = "How long the RP template asks replies to be. Short is like real chat (about 5 to 14 words). Copy the template again after changing it." },
    }, { shown = openCopy, gapAbove = 4 })
    O.copyFoldBlocks = {}
    local names = { "text", "fold button", "rpCopy switch", "off notice", "Ctrl+C rows", "chat messages", "skill note", "RP Template", "reply length" }
    for i, b in ipairs(sec.blocks or {}) do
        if names[i] and i > 2 then O.copyFoldBlocks[#O.copyFoldBlocks + 1] = { name = names[i], regions = b.regions } end
    end
end

-- ---------------------------------------------------------
-- Optional AI story templates (last on the tab, quietly)
-- ---------------------------------------------------------
do
    -- outside the RP Copy fold: always shown, whatever the RP Copy switch says
    local sec = O.Section("COPY", 30, "TEMPLATES", "Optional AI story templates")
    sec:Text("|cffd8dee9A richer telling of a book:|r " .. K.MUTED .. "open a run in the Journal and click |cffffd100Tell it richer...|r" .. K.MUTED ..
        ": the adventure is already selected, so press Ctrl+C, paste it into any AI chat, then paste the story it writes back on the same page. " ..
        "Advanced: make a template below a skill in your AI (Dungeon: 'use " .. ns.STORY_SKILLS.dungeon .. "', Adventure: 'use " .. ns.STORY_SKILLS.world ..
        "', Raid: 'use " .. ns.STORY_SKILLS.raid .. "') and tick My AI already has the Retold skill.|r", { muted = false })
    local dBtn = K.Button(sec.frame, "Dungeon Template", "The template for a dungeon's story.", function() UI.OpenSkillTemplateModal("STORY") end)
    local aBtn = K.Button(sec.frame, "Adventure Template", "The template for an open-world adventure's story.", function() UI.OpenSkillTemplateModal("ADVENTURE") end)
    local rBtn = K.Button(sec.frame, "Raid Template", "The template for a raid night's story.", function() UI.OpenSkillTemplateModal("RAID") end)
    for _, b in ipairs({ dBtn, aBtn, rBtn }) do b:SetIcon(UI.ICONS.STORY, 16) end
    UI.SetButtonLabels(dBtn, "Dungeon Template", "Dungeon")
    UI.SetButtonLabels(aBtn, "Adventure Template", "Adventure")
    UI.SetButtonLabels(rBtn, "Raid Template", "Raid")
    sec:Buttons({ dBtn, aBtn, rBtn })
    sec:Rows({
        { key = "storyFirstNames", label = "Natural name mix",
          tip = "On (default): the story templates ask the AI for a person's full name on first mention in a chapter and their first name after that. Off: full names every time. If you use a skill, copy the template again after changing it." },
        { key = "aiSkill", label = "My AI already has the Retold skill",
          tip = "Off (default): Tell it richer copies the adventure with the story rules, so any AI chat can write it. On: it copies the adventure alone, for an AI that already has a story template as a skill. The same tick is on the Tell it richer page." },
    })
    sec:Text("Which AI and which plan? See the README's Requirements section.")
end

-- a framed button of the tab editor (no help line of its own)
local function FB(parent, w, h, text, style)
    local b = K.Button(parent, text, nil, nil, style or "plain")
    b.tipTitle = nil
    b:SetSize(w, h)
    return b
end

-- ---------------------------------------------------------
-- Slice Tabs (RP Copy): every tab and its contents stay editable
-- ---------------------------------------------------------
do
    local sec = O.Section("COPY", 20, "SLICES", "Copy tabs", { shown = openCopy })
    local p = CreateFrame("Frame", nil, sec.frame)
    p:SetSize(420, 282)
    sec:Custom(p, function(holder, y, w)
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
        p:SetWidth(w)
        if O.refresh.SLICES then O.refresh.SLICES() end
        return 282
    end)
    local S = { rows = {}, checks = {} }

    local list = CreateFrame("Frame", nil, p, UI.BACKDROP)
    list:SetWidth(132)
    list:SetPoint("TOPLEFT", 0, 0)
    list:SetPoint("BOTTOMLEFT", 0, 28)
    UI.ApplyPanelLook(list)

    local addBtn = FB(p, 64, 22, "+ New", "gold")
    addBtn:SetPoint("BOTTOMLEFT", 0, 2)
    local resetBtn = FB(p, 64, 22, "Reset", "danger")
    resetBtn:SetPoint("LEFT", addBtn, "RIGHT", 4, 0)
    resetBtn.tipTitle = "|cffff6b6bReset Tabs|r"
    resetBtn.tipText = "Click twice to restore the default slice tabs."

    local scroll = CreateFrame("ScrollFrame", "RetoldOptListScroll", list, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    scroll.scrollBarHideable = true
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(98, 10)
    scroll:SetScrollChild(child)

    local ed = CreateFrame("Frame", nil, p)
    ed:SetPoint("TOPLEFT", list, "TOPRIGHT", 10, 0)
    ed:SetPoint("BOTTOMRIGHT", 0, 0)

    UI.Label(ed, "Tab name:"):SetPoint("TOPLEFT", 0, -2)
    S.name = CreateFrame("EditBox", "RetoldOptTabName", ed, "InputBoxTemplate")
    S.name:SetSize(110, 20)
    S.name:SetPoint("TOPLEFT", 6, -16)
    S.name:SetAutoFocus(false)
    S.up = FB(ed, 40, 20, "Up")
    S.up:SetPoint("TOPRIGHT", -44, -16)
    S.down = FB(ed, 40, 20, "Down")
    S.down:SetPoint("TOPRIGHT", 0, -16)

    UI.Label(ed, "Skill Call (line 1, calls your AI skill):"):SetPoint("TOPLEFT", 0, -42)
    S.prefix = CreateFrame("EditBox", "RetoldOptTabPrefix", ed, "InputBoxTemplate")
    S.prefix:SetHeight(20)
    S.prefix:SetPoint("TOPLEFT", 6, -56)
    S.prefix:SetPoint("TOPRIGHT", -2, -56)
    S.prefix:SetAutoFocus(false)
    Note(ed, "|cff8f9ba8Default: |cff69ccf0use|r |cff8f9ba8and your character's first name. Clear it to copy raw data only.|r", 0, -80)

    UI.Label(ed, "Included in this slice:"):SetPoint("TOPLEFT", 0, -100)
    -- The scene sections, then the chat sources (both lists live in Core.lua)
    local defs = {}
    for _, d in ipairs(ns.TAB_SECTIONS) do table.insert(defs, d) end
    for _, d in ipairs(ns.CHAT_SOURCES) do table.insert(defs, d) end
    local half = math.ceil(#defs / 2)
    for idx, d in ipairs(defs) do
        local cb = CreateFrame("CheckButton", "RetoldOptCB_" .. d.key, ed, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        local col = (idx <= half) and 0 or 1
        local row = (idx <= half) and (idx - 1) or (idx - half - 1)
        cb:SetPoint("TOPLEFT", col * 112, -116 - row * 20)
        local lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        lbl:SetWidth(90)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        lbl:SetText(d.short or d.label)
        cb:SetScript("OnEnter", function(self) UI.Tooltip(self, "|cffffd100" .. d.label .. "|r", d.tip) end)
        cb:SetScript("OnLeave", UI.HideTooltip)
        S.checks[d.key] = cb
    end

    S.save = FB(ed, 96, 22, "Save Tab", "gold")
    S.save:SetPoint("BOTTOMLEFT", 0, 2)
    S.del = FB(ed, 88, 22, "Delete Tab", "danger")
    S.del:SetPoint("BOTTOMRIGHT", 0, 2)

    local function Selected()
        return ns.GetTabConfig(ns.state.selectedOptionTabId) or RetoldDB.tabs[1]
    end

    local function Changed()
        UI.RebuildSliceTabs()
        UI.RefreshOptionsPage()
    end

    O.refresh.SLICES = function()
        local sel = Selected()
        ns.state.selectedOptionTabId = sel.id
        S.name:SetText(sel.label or "")
        S.prefix:SetText(ns.SkillCall(sel.prefix or ""))
        for key, cb in pairs(S.checks) do cb:SetChecked(sel[key] and true or false) end
        S.del.armedAt = nil
        S.del:SetText("Delete Tab")
        resetBtn.armedAt = nil
        resetBtn:SetText("Reset")
        for _, rb in ipairs(S.rows) do rb:Hide() end
        for idx, t in ipairs(RetoldDB.tabs) do
            local rb = S.rows[idx]
            if not rb then
                rb = FB(child, 96, 22, "")
                S.rows[idx] = rb
            end
            rb:SetPoint("TOPLEFT", 0, -(idx - 1) * 24)
            rb:SetText(t.label)
            if t.id == sel.id then rb:LockHighlight() else rb:UnlockHighlight() end
            rb:SetScript("OnClick", function()
                ns.state.selectedOptionTabId = t.id
                UI.RefreshOptionsPage()
            end)
            rb:Show()
        end
        child:SetHeight(math.max(10, #RetoldDB.tabs * 24))
    end

    S.save:SetScript("OnClick", function()
        local fields = { label = S.name:GetText(), prefix = S.prefix:GetText() }
        -- 0.6.5: left as this character's default, it stays per character
        local cur = Selected().prefix
        if cur == ns.DEFAULT_TRIGGER and (fields.prefix or ""):match("^%s*(.-)%s*$") == ns.SkillCall(cur) then fields.prefix = cur end
        for key, cb in pairs(S.checks) do fields[key] = cb:GetChecked() and true or false end
        local t = ns.SaveTab(Selected().id, fields)
        S.name:ClearFocus()
        S.prefix:ClearFocus()
        Changed()
        if t then UI.SetStatus("Saved slice tab '" .. t.label .. "'.", "good") end
    end)

    addBtn:SetScript("OnClick", function()
        ns.state.selectedOptionTabId = ns.AddTab()
        Changed()
        UI.SetStatus("New tab added. Set it up and click Save Tab.", "good")
    end)

    resetBtn:SetScript("OnClick", function(self)
        if not self.armedAt or GetTime() - self.armedAt > 4 then
            self.armedAt = GetTime()
            self:SetText("|cffff6b6bSure?|r")
            return
        end
        ns.ResetDefaultTabs()
        Changed()
        UI.SetStatus("Slice tabs reset to the defaults.", "good")
    end)

    S.up:SetScript("OnClick", function() if ns.MoveTab(Selected().id, -1) then Changed() end end)
    S.down:SetScript("OnClick", function() if ns.MoveTab(Selected().id, 1) then Changed() end end)

    S.del:SetScript("OnClick", function(self)
        if #RetoldDB.tabs <= 1 then
            UI.SetStatus("Keep at least one slice tab.", "error")
            return
        end
        if not self.armedAt or GetTime() - self.armedAt > 4 then
            self.armedAt = GetTime()
            self:SetText("|cffff6b6bSure?|r")
            return
        end
        local removed, why = ns.DeleteTab(Selected().id)
        if not removed then UI.SetStatus(why, "error") return end
        Changed()
        UI.SetStatus("Deleted slice tab '" .. (removed.label or "") .. "'.", "good")
    end)

    p:SetScript("OnHide", function()
        S.name:ClearFocus()
        S.prefix:ClearFocus()
    end)
end
