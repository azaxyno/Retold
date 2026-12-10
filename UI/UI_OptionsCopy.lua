local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > General, AI & Copy and Copy tabs (0.8.2: split out of UI_Options.lua):
-- RP Copy, the RP button, Ctrl+C, and the slice tabs, which always stay
-- editable. Rows are built from ns.SETTINGS like every Options page.
-- =========================================================
local O = UI.options
local NewPage, Note, SettingRows, NumberRow, LayoutNav = O.NewPage, O.Note, O.SettingRows, O.NumberRow, O.LayoutNav

-- ---------------------------------------------------------
-- General: the book button, the window, feedback and your signature
-- (1.0.1, the author 5 Dec: RP Copy and Ctrl+C moved to AI & Copy)
-- ---------------------------------------------------------
do
    local p = NewPage("GENERAL", "General")
    local rows, y = SettingRows(p, -24, {
        { key = "iconMode", label = "book button", names = { MINIMAP = "On the minimap", FLOAT = "Floating" },
          tip = "On the minimap: the book button sits on the minimap's edge; drag it around. Floating (a new player's first pick): the book button you can drag anywhere on the screen. Both open the window on left-click and the recording menu on right-click." },
    })
    Note(p, "|cff8f9ba8Other shortcuts (open the window, add a companion, mark a moment, add a story note, start, pause or end a run) are in the game's own Esc > Options > Keybindings > AddOns > Retold. They have no keys until you set them.|r", 0, y - 8)
    local resetBtn = UI.CreateSleekButton(p, 150, 24, "Reset Window", "tool")
    resetBtn:SetPoint("TOPLEFT", 0, y - 62)
    resetBtn.tipTitle = "|cffffd100Reset Window|r"
    resetBtn.tipText = "Puts the window back to its default size in the middle of the screen."
    resetBtn:SetScript("OnClick", function() UI.ResetWindow() end)
    -- 0.6.5: feature ideas and bug reports (links to copy, plus the report)
    local fbBtn = UI.CreateSleekButton(p, 150, 24, "Feedback", "gold")
    fbBtn:SetPoint("LEFT", resetBtn, "RIGHT", 8, 0)
    fbBtn.tipTitle = "|cffffd100Feedback|r"
    fbBtn.tipText = "An idea or a bug? Shows where to send it, with a bug report (version and Retold's own saved errors, never chat) to paste in."
    fbBtn:SetScript("OnClick", function() UI.OpenFeedback() end)
    -- 1.0.1 (the author 5 Dec): the signature at the end of your books. No name
    -- is typed: it is drawn by hand (shown here as the quill draws it), or,
    -- with none drawn, the first name and the last name's first letter
    local sigLabel = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sigLabel:SetPoint("TOPLEFT", resetBtn, "BOTTOMLEFT", 0, -26)
    sigLabel:SetText("Your signature")
    local SIG_W, SIG_H = 240, 64
    local sig = CreateFrame("Frame", nil, p)
    sig:SetSize(SIG_W, SIG_H)
    sig:SetPoint("LEFT", sigLabel, "RIGHT", 14, 0)
    sig:EnableMouse(true)
    sig.tipTitle = "|cffffd100Your signature|r"
    sig.tipText = "Written in ink at the end of this character's books, and sent with a book you share. Click to sign by hand; with nothing drawn, books are signed with your first name and the first letter of your last (\"Elaini S.\")."
    sig:SetScript("OnEnter", function(self) UI.Tooltip(self, self.tipTitle, self.tipText) end)
    sig:SetScript("OnLeave", UI.HideTooltip)
    local rule = sig:CreateTexture(nil, "BORDER")
    rule:SetColorTexture(0.36, 0.23, 0.10, 0.45)
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", 6, SIG_H * 0.22)
    rule:SetPoint("BOTTOMRIGHT", -6, SIG_H * 0.22)
    sig.ink = CreateFrame("Frame", nil, sig)
    sig.ink:SetAllPoints()
    sig.typed = sig:CreateFontString(nil, "OVERLAY")
    if UI.BookFont then UI.BookFont(sig.typed, "sign", 24) end
    sig.typed:SetPoint("BOTTOMLEFT", sig, "BOTTOMLEFT", 10, SIG_H * 0.22 + 2)
    sig.typed:SetTextColor(0.11, 0.14, 0.25)
    function sig.Show()
        local strokes = ns.SignStrokes and ns.SignStrokes(ns.CharGet("signDrawn"))
        UI.DrawInk(sig.ink, strokes or {}, SIG_W, SIG_H, nil, 2.2)
        sig.typed:SetText(strokes and "" or (ns.DefaultSignature(ns.Me()) or ""))
        return strokes ~= nil
    end
    local hand = UI.CreateSleekButton(p, 130, 24, "Sign by hand...", "gold")
    hand:SetPoint("LEFT", sig, "RIGHT", 10, 0)
    hand.tipTitle = "|cffffd100Sign by hand|r"
    hand.tipText = "Draw your signature with the mouse. Your books end with it in ink; clear it to sign with your first name and last initial again."
    local function HandLabel()
        local drawn = sig.Show()
        hand:SetText(drawn and "Sign again..." or "Sign by hand...")
    end
    hand:SetScript("OnClick", function() UI.OpenSignPad(HandLabel) end)
    hand:HookScript("OnShow", HandLabel)
    sig:SetScript("OnMouseUp", function() UI.OpenSignPad(HandLabel) end)
    O.signHand, O.signature, O.SignatureShown = hand, sig, HandLabel
    O.refresh.GENERAL = function()
        rows()
        HandLabel()
    end
end

-- ---------------------------------------------------------
-- AI & Copy (1.0.1, the author 5 Dec: "move all the AI Copy options ... to a
-- different category"): everything that only serves your own AI, in one
-- place near the end: RP Copy and Ctrl+C, the RP template and its reply
-- length, the story templates and their two ticks. The rows scroll.
-- ---------------------------------------------------------
do
    local p = NewPage("AICOPY", "AI & Copy")
    local intro = Note(p, "|cffd8dee9Only for your own AI, if you use one: the live scene copy for role-play, and the templates for a richer telling of your books. Retold writes every book itself without any of it.|r", 0, -20)
    local scroll = CreateFrame("ScrollFrame", "RetoldOptAIScroll", p, "UIPanelScrollFrameTemplate")
    scroll.scrollBarHideable = true
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(300, 400)
    scroll:SetScrollChild(child)
    scroll:EnableMouseWheel(true)
    local function Head(text) return UI.Label(child, "|cffffd100" .. text .. "|r", "GameFontHighlightSmall") end
    local function Holder() local h = CreateFrame("Frame", nil, child) h:SetSize(300, 24) return h end

    -- RP Copy and Ctrl+C
    local copyHead = Head("The scene copy")
    local masterBox = Holder()
    local masterRows, _, masterBtns = SettingRows(masterBox, 0, {
        { key = "rpCopy", label = "RP Copy",
          tip = "The live scene copy: the Copy view, Ctrl+C, slice tabs, Nearby companions and the RP reply template. OFF: none of it runs and Retold keeps no chat for it. Recordings, companions and the Story Book still work.",
          after = function() LayoutNav() if UI.RefreshOptionsPage then UI.RefreshOptionsPage() end end },
    })
    local copyBox = Holder()
    local copyRows, _, copyBtns = SettingRows(copyBox, 0, {
        { key = "quickCtrlC", label = "Ctrl+C copies the scene",
          tip = "In the game world (no text box focused), Ctrl+C copies the last slice tab you used. Off by default: Ctrl+C is left to the game, and you copy from the Copy page (the window in the study).",
          after = function() UI.UpdateOverrideBindings() end },
        { key = "copyMode", label = "Ctrl+C style", names = { INSTANT = "Instant", BOX = "Copy box" },
          tip = "Instant: hold Ctrl a blink, press C, done. Copy box: Ctrl+C shows the snapshot selected in a small box; Ctrl+C there copies it. Copy box is the default. With Instant, a Ctrl+key you press after holding Ctrl a moment can be taken by the copy." },
        { key = "quickNote", label = "Ask for an instruction on Ctrl+C",
          tip = "Ctrl+C first opens a one-line box for a quick instruction to your AI (\"be flirty\", \"reply to Thrall\"). Type it and press Ctrl+C right there: the scene is copied with it as its [Instruction] line. Esc copies without one.",
          after = function() UI.SyncCopyChip() end },
    })
    local msgBox = Holder()
    local msgRefresh = NumberRow(msgBox, 0, 0, "Chat messages per source", "messages",
        "How many recent messages each chat source puts in a snapshot. Expand on the Copy view doubles it.")
    local off = Note(child, "", 0, 0)
    local tabsNote = Note(child, "|cff8f9ba8Which chat each slice tab copies: the Copy tabs page, right after this one.|r", 0, 0)

    -- the RP template
    local rpHead = Head("Your character skill (one time)")
    local rpNote = Note(child,
        "|cffd8dee9Copy the RP Template, fill in your character, and make it a Skill in Gemini, a Project in ChatGPT, or a Skill or Project in Claude. " ..
        "Name its trigger after your character (like |cff69ccf0" .. ns.SkillCall(ns.DEFAULT_TRIGGER) .. "|cffd8dee9, the Skill Call every tab uses unless you change it in Copy tabs).|r",
        0, 0)
    local rpBox = Holder()
    local rpBtn = UI.CreateSleekButton(rpBox, 130, 24, "RP Template", "gold")
    rpBtn:SetIcon(UI.ICONS.COPY, 16)
    rpBtn:SetScript("OnClick", function() UI.OpenSkillTemplateModal("RP") end)
    local lenRows, _, lenBtns = SettingRows(rpBox, 0, {
        { key = "rpReplyLength", label = "Replies", names = { SHORT = "Short", MEDIUM = "Medium", LONG = "Long" },
          tip = "How long the RP template asks replies to be. Short is like real chat (about 5 to 14 words). Copy the template again after changing it." },
    })
    lenBtns[1].fixedW = true
    lenBtns[1]:SetHeight(24)

    -- the story templates
    local storyHead = Head("A richer telling from your own AI")
    local storyNote = Note(child,
        "|cffd8dee9Open a run in the Journal and click |cffffd100Tell it richer...|cffd8dee9: the adventure is already selected, so press Ctrl+C, paste it into any AI chat, then paste the story it writes back on the same page. " ..
        "|cff9aa5b4Advanced: use a skill.|cffd8dee9 Make a template below a skill in your AI (Dungeon: 'use " .. ns.STORY_SKILLS.dungeon .. "', Adventure: 'use " .. ns.STORY_SKILLS.world .. "', Raid: 'use " .. ns.STORY_SKILLS.raid .. "') " ..
        "and tick My AI already has the Retold skill.|r",
        0, 0)
    local tplBox = Holder()
    local dBtn = UI.CreateSleekButton(tplBox, 160, 24, "Dungeon Template", "gold")
    dBtn:SetIcon(UI.ICONS.STORY, 16)
    UI.SetButtonLabels(dBtn, "Dungeon Template", "Dungeon")
    dBtn:SetScript("OnClick", function() UI.OpenSkillTemplateModal("STORY") end)
    local aBtn = UI.CreateSleekButton(tplBox, 150, 24, "Adventure Template", "gold")
    aBtn:SetIcon(UI.ICONS.STORY, 16)
    UI.SetButtonLabels(aBtn, "Adventure Template", "Adventure")
    aBtn:SetScript("OnClick", function() UI.OpenSkillTemplateModal("ADVENTURE") end)
    local rBtn = UI.CreateSleekButton(tplBox, 150, 24, "Raid Template", "gold")
    rBtn:SetIcon(UI.ICONS.STORY, 16)
    UI.SetButtonLabels(rBtn, "Raid Template", "Raid")
    rBtn:SetScript("OnClick", function() UI.OpenSkillTemplateModal("RAID") end)
    local tickBox = Holder()
    local tickRows, _, tickBtns = SettingRows(tickBox, 0, {
        { key = "storyFirstNames", label = "Natural name mix",
          tip = "On (default): the story templates ask the AI for a person's full name on first mention in a chapter and their first name after that. Off: full names every time. If you use a skill, copy the template again after changing it." },
        { key = "aiSkill", label = "My AI already has the Retold skill",
          tip = "Off (default): Tell it richer copies the adventure with the story rules, so any AI chat can write it. On: it copies the adventure alone, for an AI that already has a story template as a skill. The same tick is on the Tell it richer page." },
    })
    local plan = Note(child, "|cff9aa5b4Which AI and which plan? See the README's Requirements section.|r", 0, 0)

    O.refresh.AICOPY = function()
        local w = math.max(250, math.floor(p:GetWidth() or 0))
        intro:SetWidth(w)
        local top = 20 + math.ceil(intro:GetStringHeight() or 30) + 10
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -top)
        scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -22, 0)
        local cw = w - 26
        child:SetWidth(cw)
        local on = ns.RpCopyOn()
        local y = 0
        local function Put(region, h)
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            if region.SetWidth then region:SetWidth(cw) end
            y = y + h
        end
        local function Text(fs, gap)
            if not fs:IsShown() then return end
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            fs:SetWidth(cw)
            y = y + math.ceil(fs:GetStringHeight() or 14) + (gap or 6)
        end
        local function Rows(box, refresh, buttons, rowH)
            refresh()
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            box:SetWidth(cw)
            box:SetHeight(UI.FlowRow(box, buttons, nil, { width = cw, rowH = rowH or 20, gap = 6 }))
            y = y + box:GetHeight() + 8
        end
        Put(copyHead, 16)
        Rows(masterBox, masterRows, masterBtns)
        off:SetText(on and "" or "|cffffb74dRP Copy is off: Ctrl+C, the Copy view and its chat buffers are not running.|r")
        off:SetShown(not on)
        Text(off)
        for _, x in ipairs({ copyBox, msgBox, tabsNote, rpHead, rpNote, rpBox }) do x:SetShown(on) end
        if on then
            Rows(copyBox, copyRows, copyBtns)
            msgRefresh()
            Put(msgBox, 28)
            Text(tabsNote, 12)
            Put(rpHead, 16)
            Text(rpNote)
            lenRows()
            rpBox:ClearAllPoints()
            rpBox:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            rpBox:SetWidth(cw)
            rpBox:SetHeight(UI.FlowRow(rpBox, { rpBtn, lenBtns[1] }, nil, { width = cw, rowH = 24, gap = 6 }))
            y = y + rpBox:GetHeight() + 12
        else
            y = y + 6
        end
        Put(storyHead, 16)
        Text(storyNote)
        tplBox:ClearAllPoints()
        tplBox:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
        tplBox:SetWidth(cw)
        tplBox:SetHeight(UI.FlowRow(tplBox, { dBtn, aBtn, rBtn }, nil, { width = cw, rowH = 24, gap = 6 }))
        y = y + tplBox:GetHeight() + 8
        Rows(tickBox, tickRows, tickBtns)
        Text(plan)
        child:SetHeight(y)
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    end
end

-- ---------------------------------------------------------
-- Slice Tabs (RP Copy): every tab and its contents stay editable
-- ---------------------------------------------------------
do
    local p = NewPage("SLICES", "Copy tabs")
    local S = { rows = {}, checks = {} }

    local list = CreateFrame("Frame", nil, p, UI.BACKDROP)
    list:SetWidth(132)
    list:SetPoint("TOPLEFT", 0, -24)
    list:SetPoint("BOTTOMLEFT", 0, 28)
    UI.ApplyPanelLook(list)

    local addBtn = UI.CreateSleekButton(p, 64, 22, "+ New", "gold")
    addBtn:SetPoint("BOTTOMLEFT", 0, 2)
    local resetBtn = UI.CreateSleekButton(p, 64, 22, "Reset", "danger")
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
    S.up = UI.CreateSleekButton(ed, 40, 20, "Up")
    S.up:SetPoint("TOPRIGHT", -44, -16)
    S.down = UI.CreateSleekButton(ed, 40, 20, "Down")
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

    S.save = UI.CreateSleekButton(ed, 96, 22, "Save Tab", "gold")
    S.save:SetPoint("BOTTOMLEFT", 0, 2)
    S.del = UI.CreateSleekButton(ed, 88, 22, "Delete Tab", "danger")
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
                rb = UI.CreateSleekButton(child, 96, 22, "")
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
