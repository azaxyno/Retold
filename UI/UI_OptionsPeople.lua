local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Companions & People (1.1.1: Companions and Who to remember in
-- one tab): your companions, and the people you really met, kept small
-- on your PC for a while. The ways of meeting and the amounts sit behind
-- Fine-tune (O.fineOpen).
-- =========================================================
local O = UI.options
local K = O.kit

do
    local sec = O.Section("PEOPLE", 10, "COMPANIONS", "Companions")
    sec:Rows({
        -- (0.7.0: [Known Player] blocks only serve the copy)
        { key = "knownPlayerBlocks", label = "Include [Known Player] context blocks", shown = ns.RpCopyOn,
          tip = "Adds your notes on the people in the scene (up to 3, notes cut to 300 letters) to the scene you copy. Per companion, the Include button on their page picks Auto, Always or Never; Auto adds them when they are your target, in your group, on screen or in the copied chat." },
        { key = "autoUpdateKnown", label = "Update companions from chat",
          tip = "Keeps a companion's level, class and latest chat up to date when they talk near you." },
        { key = "companionMenu", label = "Right-click menu: Add as companion",
          tip = "Adds 'Add as Retold companion' to the game's player right-click menu (where the game allows it)." },
        { key = "shareMenu", label = "Right-click menu: Send a book",
          tip = "Adds 'Send a book' to the game's player right-click menu, with your books to pick from (where the game allows it)." },
        { key = "runCompanions", label = "List companions in the Full Log",
          tip = "Companions you chat with during a run are listed as Known companions in its Full Log, with their notes." },
    })
end

do
    local sec = O.Section("PEOPLE", 20, "PEOPLE", "People you meet")
    local master = function() return ns.Get("metRemember") end
    sec:Rows({
        { key = "metRemember", label = "Remember people from your travels",
          tip = "Keeps the people you really met for a while, even if they are not companions: who, when, where, which of your characters, and how often (grouped, a dungeon together, a long talk, a big trade or gift, a duel). Never a word of chat and never what was traded. Add them as a companion later and the history comes along, for your stories and the copy. Off: nobody new is remembered." },
        { key = "suggestFriends", label = "Leave letters on the Companions book",
          tip = "On (default): from what you went through together, the people you were close to (a whole dungeon together, or time together on two different evenings) wait as letters on the Companions book, with the places and days you shared. Nothing is asked of them or sent. Off: no letters." },
    })
    sec:Text(function()
        local n = ns.MetCount()
        return string.format("Remembered now: %d %s (companions not counted). Kept on your PC only.", n, n == 1 and "person" or "people")
    end)
    -- 1.1.0: the ways of meeting and the amounts, behind Fine-tune
    local fine = K.Button(sec.frame, "Fine-tune...",
        "How long and how much it takes before someone is remembered, and each way of meeting. The defaults suit most.", function()
            O.fineOpen = not O.fineOpen
            UI.RefreshOptionsPage()
        end, "tool")
    fine.tipTitle = "|cffffd100Fine-tune|r"
    local forget = K.Button(sec.frame, "Forget everyone I haven't added",
        "Click twice. Forgets every remembered person who is not a companion. Your companions and their history stay.", nil, "danger")
    forget:SetScript("OnClick", function(self)
        if not self.armedAt or GetTime() - self.armedAt > 4 then
            self.armedAt = GetTime()
            self:SetText("Sure? Click again")
            return
        end
        self.armedAt = nil
        self:SetText("Forget everyone I haven't added")
        local gone = ns.ForgetMetPeople()
        UI.SetStatus(string.format("Forgot %d %s.", gone, gone == 1 and "person" or "people"), "good")
        UI.RefreshOptionsPage()
    end)
    sec:Buttons({ fine, forget }, { before = function()
        fine:SetText(O.fineOpen and "Fine-tune (hide)" or "Fine-tune...")
    end })
    local isOpen = function() return O.fineOpen and true or false end
    local kinds = {
        { key = "metParty", label = "Grouped together", tip = "A party or raid you stayed in together for the minutes below, outside a dungeon." },
        { key = "metDungeon", label = "A dungeon together", tip = "A dungeon or raid you were in together counts, with its name, the bosses you saw fall together and whether you stayed to the end." },
        { key = "metTalk", label = "Real conversations", tip = "Whispers, /say and /e both ways: the lines below from each side within 10 minutes. Only the count is kept, never the words, and never OOC." },
        { key = "metTrade", label = "Big trades", tip = "A trade with the gold below or more, or an item of the quality below or better, either way. Only that it happened is kept." },
        { key = "metGift", label = "Gifts", tip = "One side gives at least 10 gold or a green item or better and gets nothing back." },
        { key = "metDuel", label = "Duels", tip = "A duel with each other, won or lost." },
        { key = "metCraft", label = "Crafting for each other", tip = "Off by default: an enchant or crafting service (an item in the trade's 'will not be traded' slot)." },
    }
    local checks = sec:Grid(kinds, function(key) return ns.Get(key) end, function(key, on) ns.Set(key, on) end,
        { prefix = "RetoldOptMet_", shown = isOpen, cap = function()
            local on = master()
            for _, cb in pairs(O.metChecks or {}) do if on then cb:Enable() else cb:Disable() end end
        end })
    O.metChecks = checks
    local NUMS = {
        { "metPartyMinutes", "Minutes in a group", "How long you stay in a group before they are remembered. 0: at once." },
        { "metTalkLines", "Lines each side", "Lines from each of you within 10 minutes that make a real conversation." },
        { "metTradeGold", "Gold for a big trade", "Gold changing hands, either way, that makes a trade worth remembering." },
        { "metDays", "Days to remember", "People you have not met again for this many days are forgotten. Companions never are." },
    }
    for i, d in ipairs(NUMS) do
        sec:Number(d[1], d[2], d[3], { shown = isOpen, gapAbove = (i == 1) and 8 or 0, active = master })
    end
    sec:Rows({
        { key = "metTradeQuality", label = "Item for a big trade", names = { RARE = "Rare (blue)", EPIC = "Epic (purple)", LEGENDARY = "Legendary" },
          active = master, tip = "An item of this quality or better changing hands makes a big trade." },
    }, { shown = isOpen, gapAbove = 0 })

    -- 1.0: the people passed over with "Not this one" (1.1.0: put aside
    -- for a while) or "Never suggest again", a few by name, each with Bring back
    sec:Text(function()
        local list = ns.PassedOver and ns.PassedOver() or {}
        if #list == 0 then return "Nobody passed over: everyone you said Not this one to can come back here." end
        return string.format("Passed over (put aside for now, or never suggested again): %d. Click a name to bring them back.", #list)
    end, { gapAbove = 12 })
    local passedBtns, PASSED_MAX = {}, 4
    for i = 1, PASSED_MAX do
        local b = K.Button(sec.frame, "", "They can be suggested as a companion again, as a letter on the Companions book.", function(self)
            if self.key then ns.BringBack(self.key) end
            UI.RefreshOptionsPage()
        end, "tool")
        b.tipTitle = "|cffffd100Bring back|r"
        passedBtns[i] = b
    end
    local allBack = K.Button(sec.frame, "Bring them all back", "Every person passed over can be suggested again.", function()
        ns.BringBack()
        UI.RefreshOptionsPage()
    end, "tool")
    local all = { unpack(passedBtns) }
    all[#all + 1] = allBack
    sec:Buttons(all, { shown = function() return #(ns.PassedOver and ns.PassedOver() or {}) > 0 end, before = function()
        local list = ns.PassedOver and ns.PassedOver() or {}
        for i, b in ipairs(passedBtns) do
            local e = list[i]
            b.key = e and e.key or nil
            if e then b:SetText((e.key:match("^(%S+)") or e.key) .. " (bring back)") end
            b:SetShown(e ~= nil)
        end
        allBack:SetShown(#list > 1)
    end })
end
