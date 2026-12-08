local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Privacy and About (0.8.2: split out of UI_Options.lua): the
-- privacy note, chat switches, setup, error reports and wipe; the version,
-- what's new and where a problem is reported.
-- =========================================================
local O = UI.options
local NewPage, Note, SettingRows, CheckGrid = O.NewPage, O.Note, O.SettingRows, O.CheckGrid

-- ---------------------------------------------------------
-- Privacy: the disclaimer, what is captured, setup, debug report, wipe
-- ---------------------------------------------------------
do
    local p = NewPage("PRIVACY", "Privacy")
    -- (1 Dec: the choices sit at the top, where they are found; the note
    -- below them scrolls inside the page, one short paragraph per subject)
    local noteLabel = UI.Label(p, "|cffffd100What Retold keeps and sends|r", "GameFontHighlightSmall")
    local scroll = CreateFrame("ScrollFrame", "RetoldOptPrivacyScroll", p, "UIPanelScrollFrameTemplate")
    scroll.scrollBarHideable = true
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(300, 100)
    scroll:SetScrollChild(child)
    local text = Note(child, ns.PRIVACY_TEXT, 0, 0, 300)
    O.privacyScroll = scroll
    -- the page's ink may set the note in a bigger face a moment later: the
    -- scrolled length follows the note's real height
    local function FitNote()
        local h = math.max(20, math.ceil((text:GetStringHeight() or 100) + 8))
        if child:GetHeight() ~= h then
            child:SetHeight(h)
            if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        end
    end
    scroll:SetScript("OnUpdate", FitNote)
    local capLabel = UI.Label(p, "|cffffd100Chat Retold keeps:|r", "GameFontHighlightSmall")
    local capHolder = CreateFrame("Frame", nil, p)
    capHolder:SetSize(360, 80)
    local refreshGrid = CheckGrid(capHolder, 0, ns.CAPTURE_TYPES, function() return RetoldDB.capture end, "RetoldOptCap_")
    -- 0.6.3: error reports kept in the saved file, and the update notice
    local privHolder = CreateFrame("Frame", nil, p)
    privHolder:SetSize(360, 76)
    local privRows, _, privBtns = SettingRows(privHolder, 0, {
        { key = "keepErrors", label = "Keep error reports",
          tip = "Keeps Retold's own last 20 errors (with the addon and game version, never chat) in its saved file, so a bug report needs no second try, with a self-check of its own windows and animations (which opened, which played). /retold debug shows them; /retold debug clear deletes them." },
        { key = "readRpProfiles", label = "Read RP profiles",
          tip = "If you use Total RP 3 or MyRolePlay: reads the RP profiles that addon already received (title, what they are doing now, the start of their description) for your copies, your stories and the Companions pages, and keeps a short copy for your companions and the people you met. Read only: nothing is asked for, sent or changed in that addon. OFF: nothing is read, and the copies are deleted." },
        { key = "versionCheck", label = "Update notices",
          tip = "Sends only Retold's version number to your group and guild (and to a player you share a book with who does not answer), through the game's addon messages, and tells you once when someone has a newer version. Nothing else is ever sent. OFF: nothing is sent or read." },
        { key = "partyBookNote", label = "Party book notes",
          tip = "When you start recording a book in a group, tells the other Retold copies in your group that a book began (only that, and whether it is a dungeon, a raid or an adventure), through the game's addon messages, and shows you a quiet note when someone in your group starts one. Never chat, and players without Retold see nothing. OFF: nothing is sent or read." },
        { key = "storySharing", label = "Story sharing", names = { OFF = "Off", FRIENDS = "Friends, guild, group", ANYONE = "Anyone" },
          tip = "Who may offer you a story (a book's menu: Share with a friend). Off: offers are ignored. Friends, guild, group (default): only them. Anyone: any player. You are always asked first (Accept, Decline or Block), and a book carries only its text, party names, classes, races, outfits, boss names and whether it was recorded and edited: never screenshots, chat or notes. Sending a book of yours works whatever this says." },
    })
    local btns = CreateFrame("Frame", nil, p)
    btns:SetSize(360, 60)
    local setupBtn = UI.CreateSleekButton(btns, 120, 24, "Setup Again", "gold")
    setupBtn.tipTitle = "|cffffd100Setup|r"
    setupBtn.tipText = "Shows the first-run setup choices again (/retold setup)."
    setupBtn:SetScript("OnClick", function() UI.OpenSetup(true) end)
    local firstRunBtn = UI.CreateSleekButton(btns, 150, 24, "Full New-User Setup", "tool")
    firstRunBtn.tipTitle = "|cffffd100Full New-User Setup|r"
    firstRunBtn.tipText = "Replays the full first-run welcome from the sealed letter and guide, keeping your stories and recordings (/retold firstrun)."
    firstRunBtn:SetScript("OnClick", function() ns.ResetFirstRun() UI.OpenSetup(false) end)
    -- 0.7.0: who you blocked from offering you stories
    local blockBtn = UI.CreateSleekButton(btns, 120, 24, "Blocked Sharers", "tool")
    blockBtn.tipTitle = "|cffffd100Blocked sharers|r"
    blockBtn.tipText = "Players you blocked when they offered you a story. Their offers are ignored."
    blockBtn:SetScript("OnClick", function()
        local list = ns.ShareBlockedList()
        if #list == 0 then UI.SetStatus("Nobody is blocked.", "good") return end
        UI.ShowPrompt("|cffffd100Blocked from offering you stories:|r\n|cfff5e6c8" .. table.concat(list, ", ") .. "|r",
            "Unblock all", function() ns.ClearShareBlocks() UI.SetStatus("Nobody is blocked now.", "good") end, "Close", nil)
    end)
    local wipeBtn = UI.CreateSleekButton(btns, 120, 24, "Delete All Data", "danger")
    wipeBtn.tipTitle = "|cffff6b6bDelete all Retold data|r"
    wipeBtn.tipText = "Click twice. Deletes every recording, story, companion and setting, then reloads the UI (/retold wipe)."
    wipeBtn:SetScript("OnClick", function(self)
        if not self.armedAt or GetTime() - self.armedAt > 4 then
            self.armedAt = GetTime()
            self:SetText("|cffff6b6bSure?|r")
            return
        end
        self.armedAt = nil
        ns.WipeAllData()
    end)
    O.refresh.PRIVACY = function()
        ns.EnsureDB()
        local w = math.max(250, math.floor(p:GetWidth() or 0))
        -- the chat this keeps, the three switches side by side when they
        -- fit, then the three buttons
        capLabel:ClearAllPoints()
        capLabel:SetPoint("TOPLEFT", 0, -24)
        capHolder:ClearAllPoints()
        capHolder:SetPoint("TOPLEFT", 0, -40)
        refreshGrid()
        local y = 40 + math.ceil(#ns.CAPTURE_TYPES / 2) * 18 + 8
        privRows()
        privHolder:ClearAllPoints()
        privHolder:SetPoint("TOPLEFT", 0, -y)
        privHolder:SetWidth(w)
        privHolder:SetHeight(UI.FlowRow(privHolder, privBtns, nil, { width = w, rowH = 20, gap = 6 }))
        y = y + privHolder:GetHeight() + 8
        wipeBtn.armedAt = nil
        wipeBtn:SetText("Delete All Data")
        btns:ClearAllPoints()
        btns:SetPoint("TOPLEFT", 0, -y)
        btns:SetWidth(w)
        btns:SetHeight(UI.FlowRow(btns, { setupBtn, firstRunBtn, blockBtn, wipeBtn }, nil, { width = w, rowH = 24, gap = 6 }))
        y = y + btns:GetHeight() + 14
        -- the note fills the rest of the page and scrolls
        noteLabel:ClearAllPoints()
        noteLabel:SetPoint("TOPLEFT", 0, -y)
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", 0, -(y + 18))
        scroll:SetPoint("BOTTOMRIGHT", -24, 4)
        local tw = math.max(200, w - 30)
        child:SetWidth(tw)
        text:SetWidth(tw - 4)
        FitNote()
    end
end

-- ---------------------------------------------------------
-- About (0.8.0, part 7): the version, what's new in it, and where a
-- problem is reported
-- ---------------------------------------------------------
do
    local p = NewPage("ABOUT", "About")
    local ver = Note(p, "", 0, -20)
    local news = Note(p, "", 0, -44)
    local btns = CreateFrame("Frame", nil, p)
    btns:SetSize(360, 24)
    -- 0.8.0: Report a problem: the report in a copy box, and where it goes
    local reportBtn = UI.CreateSleekButton(btns, 130, 24, "Report a problem", "tool")
    reportBtn.tipTitle = "|cffffd100Report a problem|r"
    reportBtn.tipText = "Shows Retold's report (its version, its own errors, blocked actions, runs starting and ending, and the self-check; never chat) to copy, and where to send it. Same as /retold debug. Nothing is sent by the addon."
    reportBtn:SetScript("OnClick", function()
        UI.ShowCopyBox("|cffffd100Report a problem|r",
            "|cffb0bac5Press Ctrl+C and paste it, with a line on what went wrong, into an issue on the public feedback page (" ..
            tostring(ns.FEEDBACK_URL) .. "). It holds no chat.|r",
            ns.BuildDebugReport())
    end)
    local linkBtn = UI.CreateSleekButton(btns, 120, 24, "Feedback link", "tool")
    linkBtn.tipTitle = "|cffffd100Feedback link|r"
    linkBtn.tipText = "The address of Retold's page for ideas and bug reports, to copy into your browser."
    linkBtn:SetScript("OnClick", function() UI.OpenFeedback() end)
    -- part 7: the What's new page and the first visit's guide, again
    local pageBtn = UI.CreateSleekButton(btns, 130, 24, "What's new page", "gold")
    pageBtn.tipTitle = "|cffffd100What's new page|r"
    pageBtn.tipText = "Opens the page that showed once when this version arrived."
    pageBtn:SetScript("OnClick", function() if UI.ShowNews then UI.ShowNews(true) end end)
    local guideBtn = UI.CreateSleekButton(btns, 150, 24, "Show the guide again", "gold")
    guideBtn.tipTitle = "|cffffd100Show the guide again|r"
    guideBtn.tipText = "Six small notes walk you through the study, with an example book that leaves when the guide ends."
    guideBtn:SetScript("OnClick", function() if UI.StartGuide then UI.StartGuide(true) end end)
    -- 1.0 (the author): the author's note and the ideas ahead, in a colour that
    -- stands out on the paper (a deep amber ink, never red)
    local devBtn = UI.CreateSleekButton(btns, 190, 24, "|cffa86400Dev note & future updates|r", "gold")
    devBtn.tipTitle = "|cffffd100Dev note & future updates|r"
    devBtn.tipText = "Why Retold exists, the ideas planned next, and where to send yours."
    devBtn:SetScript("OnClick", function() if UI.ShowDevNote then UI.ShowDevNote() end end)
    O.aboutBtns = { page = pageBtn, guide = guideBtn, dev = devBtn }
    O.refresh.ABOUT = function()
        local v = tostring(ns.VERSION or "?")
        ver:SetText("|cfff5e6c8Retold " .. v .. "|r  |cff9aa5b4by azaxyno|r")
        -- (a letter in sections names its sections here; the page has the rest)
        local lines = ns.WhatsNewLines(ns.NewsVersion(), true)
        local out = { "|cffffd100What's new in " .. ns.NewsVersion() .. "|r" }
        for _, l in ipairs(lines or { "Nothing is written down for this version." }) do
            out[#out + 1] = "|cffc8a45a-|r |cffd8dee9" .. l .. "|r"
        end
        news:SetText(table.concat(out, "\n"))
        local h = math.floor((news:GetStringHeight() or 120) + 0.5)
        local w = math.max(200, math.floor(p:GetWidth() or 0))
        btns:ClearAllPoints()
        btns:SetPoint("TOPLEFT", 0, -(44 + h + 14))
        btns:SetWidth(w)
        btns:SetHeight(UI.FlowRow(btns, { devBtn, pageBtn, guideBtn, reportBtn, linkBtn }, nil, { width = w, rowH = 24, gap = 6 }))
    end
end
