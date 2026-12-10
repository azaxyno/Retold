local ADDON_NAME, ns = ...
local UI = ns.UI

-- (0.8.2: split out of UI_Options.lua, which builds the other pages)
local O = UI.options
local NewPage, Note, SettingRows, NumberRow = O.NewPage, O.Note, O.SettingRows, O.NumberRow

-- ---------------------------------------------------------
-- Who to remember (0.8.0): the people you really met, kept small on your
-- PC for a while. One switch per way of meeting, and the amounts.
-- ---------------------------------------------------------
do
    local p = NewPage("PEOPLE", "Who to remember")
    -- 1.1.0: three plain switches on the page; every threshold lives in the
    -- collapsed Fine-tune drawer at the bottom
    local top, y2 = SettingRows(p, -24, {
        { key = "metRemember", label = "Remember people from your travels",
          tip = "Keeps the people you really met for a while, even if they are not companions: who, when, where, which of your characters, and how often (grouped, a dungeon together, a long talk, a big trade or gift, a duel). Never a word of chat and never what was traded. Add them as a companion later and the history comes along, for your stories and the copy. Off: nobody new is remembered." },
        { key = "suggestFriends", label = "Leave letters on the Companions book",
          tip = "On (default): from what you went through together, the people you were close to (a whole dungeon together, or time together on two different evenings) wait as letters on the Companions book, with the places and days you shared. Nothing is asked of them or sent. Off: no letters." },
        { key = "letterReminder", label = "Remind me about waiting letters",
          tip = "On (default): a small note when three or more letters have waited unread for two days. It asks nothing. Also under Notifications." },
    })
    local master = top
    local drawer = CreateFrame("Frame", nil, p)
    local kinds = {
        { key = "metParty", label = "Grouped together", tip = "A party or raid you stayed in together for the minutes below, outside a dungeon." },
        { key = "metDungeon", label = "A dungeon together", tip = "A dungeon or raid you were in together counts, with its name, the bosses you saw fall together and whether you stayed to the end." },
        { key = "metTalk", label = "Real conversations", tip = "Whispers, /say and /e both ways: the lines below from each side within 10 minutes. Only the count is kept, never the words, and never OOC." },
        { key = "metTrade", label = "Big trades", tip = "A trade with the gold below or more, or an item of the quality below or better, either way. Only that it happened is kept." },
        { key = "metGift", label = "Gifts", tip = "One side gives at least 10 gold or a green item or better and gets nothing back." },
        { key = "metDuel", label = "Duels", tip = "A duel with each other, won or lost." },
        { key = "metCraft", label = "Crafting for each other", tip = "Off by default: an enchant or crafting service (an item in the trade's 'will not be traded' slot)." },
    }
    local checks = {}
    local half = math.ceil(#kinds / 2)
    for i, d in ipairs(kinds) do
        local cb = CreateFrame("CheckButton", "RetoldOptMet_" .. d.key, drawer, "UICheckButtonTemplate")
        cb:SetSize(18, 18)
        local col, row = (i <= half) and 0 or 1, (i <= half) and (i - 1) or (i - half - 1)
        cb:SetPoint("TOPLEFT", col * 190, -2 - row * 20)
        local lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        lbl:SetText(d.label)
        cb.findLabel, cb.findTip = d.label, d.tip
        cb:SetScript("OnEnter", function(self) UI.Tooltip(self, "|cffffd100" .. d.label .. "|r", d.tip) end)
        cb:SetScript("OnLeave", UI.HideTooltip)
        cb:SetScript("OnClick", function(self) ns.Set(d.key, self:GetChecked() and true or false) end)
        checks[d.key] = cb
    end
    local y = -2 - half * 20 - 8
    local nums = {}
    local NUMS = {
        { "metPartyMinutes", "Minutes in a group", "How long you stay in a group before they are remembered. 0: at once." },
        { "metTalkLines", "Lines each side", "Lines from each of you within 10 minutes that make a real conversation." },
        { "metTradeGold", "Gold for a big trade", "Gold changing hands, either way, that makes a trade worth remembering." },
        { "metDays", "Days to remember", "People you have not met again for this many days are forgotten. Companions never are." },
    }
    for i, d in ipairs(NUMS) do
        nums[i] = NumberRow(drawer, 0, y - (i - 1) * 26, d[2], d[1], d[3], 56)
    end
    y = y - #NUMS * 26 - 2
    local more, y3 = SettingRows(drawer, y, {
        { key = "metTradeQuality", label = "Item for a big trade", names = { RARE = "Rare (blue)", EPIC = "Epic (purple)", LEGENDARY = "Legendary" },
          tip = "An item of this quality or better changing hands makes a big trade." },
    })
    drawer:SetPoint("TOPLEFT", 0, -292)
    drawer:SetPoint("RIGHT", p, "RIGHT", 0, 0)
    drawer:SetHeight(-y3 + 4)
    drawer:Hide()
    local fine = UI.CreateSleekButton(p, 150, 20, "Fine-tune...", "line")
    fine:SetPoint("TOPLEFT", 0, -266)
    fine.tipTitle = "|cffffd100Fine-tune|r"
    fine.tipText = "How long and how much it takes before someone is remembered, and each way of meeting. The defaults suit most."
    fine:SetScript("OnClick", function()
        O.fineOpen = not O.fineOpen
        UI.RefreshOptionsPage()
    end)
    ns.WatchFrame(drawer, "options people drawer")
    local count = Note(p, "", 0, y2 - 8)
    local forget = UI.CreateSleekButton(p, 250, 22, "Forget everyone I haven't added", "danger")
    forget:SetPoint("TOPLEFT", 0, y2 - 26)
    forget.tipTitle = "|cffff6b6bForget everyone I haven't added|r"
    forget.tipText = "Click twice. Forgets every remembered person who is not a companion. Your companions and their history stay."
    forget:SetScript("OnClick", function(self)
        if not self.armedAt or GetTime() - self.armedAt > 4 then
            self.armedAt = GetTime()
            self:SetText("|cffff6b6bSure? Click again|r")
            return
        end
        self.armedAt = nil
        self:SetText("Forget everyone I haven't added")
        local gone = ns.ForgetMetPeople()
        UI.SetStatus(string.format("Forgot %d %s.", gone, gone == 1 and "person" or "people"), "good")
        UI.RefreshOptionsPage()
    end)
    -- 1.0: the people passed over with "Not this one" (1.1.0: put aside
    -- for a while) or "Never suggest again", a few by name, each with Bring back
    local passedNote = Note(p, "", 0, y2 - 60)
    local passedBtns, PASSED_MAX = {}, 4
    for i = 1, PASSED_MAX do
        local b = UI.CreateSleekButton(p, 120, 20, "", "line")
        b:SetScript("OnClick", function(self)
            if self.key then ns.BringBack(self.key) end
            UI.RefreshOptionsPage()
        end)
        b.tipTitle = "|cffffd100Bring back|r"
        b.tipText = "They can be suggested as a companion again, as a letter on the Companions book."
        passedBtns[i] = b
    end
    local allBack = UI.CreateSleekButton(p, 150, 20, "Bring them all back", "line")
    allBack:SetScript("OnClick", function()
        ns.BringBack()
        UI.RefreshOptionsPage()
    end)
    local function Passed()
        local list = ns.PassedOver and ns.PassedOver() or {}
        local w = math.max(250, math.floor(p:GetWidth() or 0))
        passedNote:SetWidth(w)
        if #list == 0 then
            passedNote:SetText("|cff8f9ba8Nobody passed over: everyone you said Not this one to can come back here.|r")
        else
            passedNote:SetText(string.format("|cff8f9ba8Passed over (put aside for now, or never suggested again): %d. Click a name to bring them back.|r", #list))
        end
        local shown = {}
        for i, b in ipairs(passedBtns) do
            local e = list[i]
            if e then
                b.key = e.key
                b:SetText((e.key:match("^(%S+)") or e.key) .. " (bring back)")
                b:SetWidth(UI.ButtonWidth(b) + 8)
                shown[#shown + 1] = b
            else
                b.key = nil
                b:Hide()
            end
        end
        if #list > 1 then shown[#shown + 1] = allBack else allBack:Hide() end
        for _, b in ipairs(shown) do b:Show() end
        if #shown > 0 then
            UI.FlowRow(p, shown, nil, { y = -(-(y2 - 60) + (passedNote:GetStringHeight() or 14) + 4), width = w, rowH = 22, gap = 6 })
        end
    end
    O.refresh.PEOPLE = function()
        master()
        more()
        drawer:SetShown(O.fineOpen and true or false)
        fine:SetText(O.fineOpen and "Fine-tune (hide)" or "Fine-tune...")
        local on = ns.Get("metRemember")
        for k, cb in pairs(checks) do
            cb:SetChecked(ns.Get(k) and true or false)
            if on then cb:Enable() else cb:Disable() end
        end
        for _, fn in ipairs(nums) do fn() end
        local n = ns.MetCount()
        count:SetText(string.format("|cff8f9ba8Remembered now: %d %s (companions not counted). Kept on your PC only.|r", n, n == 1 and "person" or "people"))
        Passed()
    end
end

