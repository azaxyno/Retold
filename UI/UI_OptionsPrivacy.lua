local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Privacy & About (1.1.1: one closing tab): what chat Retold
-- keeps, the switches that send or read something, story sharing, error
-- reports and wiping; the privacy note; then the version, what's new and
-- where a problem is reported.
-- =========================================================
local O = UI.options
local K = O.kit

do
    local sec = O.Section("PRIVACY", 10, "PRIVACY", "What Retold keeps and sends")
    sec:Text("|cffd8dee9Chat Retold keeps:|r", { muted = false })
    sec:Grid(ns.CAPTURE_TYPES,
        function(key) return not (RetoldDB.capture and RetoldDB.capture[key] == false) end,
        function(key, on) RetoldDB.capture = RetoldDB.capture or {}; RetoldDB.capture[key] = on end,
        { prefix = "RetoldOptCap_", gapAbove = 2 })
    sec:Rows({
        { key = "versionCheck", label = "Update notices",
          tip = "Sends only Retold's version number to your group and guild (and to a player you share a book with who does not answer), through the game's addon messages, and shows a note once when someone has a newer version. Nothing else is ever sent. Off: nothing is sent or read." },
        { key = "partyBookNote", label = "Party book notes",
          tip = "When you start recording a book in a group, tells the other Retold copies in your group that a tale becomes a book (only that, and whether it is a dungeon or an adventure; never from a raid), through the game's addon messages, and shows you a quiet note when someone in your group starts one. Never chat, and players without Retold see nothing. Off: nothing is sent or read." },
        { key = "readRpProfiles", label = "Read RP profiles",
          tip = "If you use Total RP 3 or MyRolePlay: reads the RP profiles that addon already received (title, what they are doing now, the start of their description) for your copies, your stories and the Companions pages, and keeps a short copy for your companions and the people you met. Read only: nothing is asked for, sent or changed in that addon. Off: nothing is read, and the copies are deleted." },
        { key = "keepErrors", label = "Keep error reports",
          tip = "Keeps Retold's own last 20 errors (with the addon and game version, never chat) in its saved file, so a bug report needs no second try, with a self-check of its own windows and animations (which opened, which played). /retold debug shows them; /retold debug clear deletes them." },
        { key = "storySharing", label = "Who may offer you a story", names = { OFF = "Nobody", FRIENDS = "Friends, guild, group", ANYONE = "Anyone" },
          tip = "Who may offer you a story (a book's menu: Share with a friend). Nobody: offers are ignored. Friends, guild, group: only them. Anyone (default): any player. You are always asked first (Accept, Decline or Block), and a book carries only its text, party names, classes, races, outfits, boss names and whether it was recorded and edited: never screenshots, chat or notes. Sending a book of yours works whatever this says." },
    }, { gapAbove = 12 })
    -- 0.7.0: who you blocked from offering you stories
    local blockBtn = K.Button(sec.frame, "Blocked sharers", "Players you blocked when they offered you a story. Their offers are ignored.", function()
        local list = ns.ShareBlockedList()
        if #list == 0 then UI.SetStatus("Nobody is blocked.", "good") return end
        local shown = {}
        for i, n in ipairs(list) do
            shown[i] = n:find(" ", 1, true) and n or (n .. " (first name only - legacy)")
        end
        UI.ShowPrompt("|cffffd100Blocked from offering you stories:|r\n|cfff5e6c8" .. table.concat(shown, ", ") .. "|r",
            "Unblock all", function() ns.ClearShareBlocks() UI.SetStatus("Nobody is blocked now.", "good") end, "Close", nil)
    end, "tool")
    local wipeBtn = K.Button(sec.frame, "Delete all data",
        "Click twice. Deletes every recording, story, companion and setting, then reloads the UI (/retold wipe).", nil, "danger")
    wipeBtn.tipTitle = "|cffff6b6bDelete all Retold data|r"
    wipeBtn:SetScript("OnClick", function(self)
        if not self.armedAt or GetTime() - self.armedAt > 4 then
            self.armedAt = GetTime()
            self:SetText("Sure? Click again")
            return
        end
        self.armedAt = nil
        ns.WipeAllData()
    end)
    O.privacyBtns = { blocked = blockBtn, wipe = wipeBtn }
    sec:Buttons({ blockBtn, wipeBtn }, { before = function()
        if not wipeBtn.armedAt then wipeBtn:SetText("Delete all data") end
    end })
end

do
    local sec = O.Section("PRIVACY", 20, "PRIVACY_NOTE", "The privacy note")
    O.privacyNote = sec:Text(function() return ns.PRIVACY_TEXT end)
end

-- ---------------------------------------------------------
-- About (0.8.0, part 7): the version, what's new in it, and where a
-- problem is reported
-- ---------------------------------------------------------
do
    local sec = O.Section("PRIVACY", 30, "ABOUT", "About Retold")
    sec:Text(function()
        return "|cfff5e6c8Retold " .. tostring(ns.VERSION or "?") .. "|r  |cff9aa5b4by azaxyno|r"
    end, { muted = false, font = "GameFontHighlight" })
    sec:Text(function()
        -- (a letter in sections names its sections here; the page has the rest)
        local lines = ns.WhatsNewLines(ns.NewsVersion(), true)
        local out = { "|cffffd100What's new in " .. ns.NewsVersion() .. "|r" }
        for _, l in ipairs(lines or { "Nothing is written down for this version." }) do
            out[#out + 1] = "|cffc8a45a-|r |cffd8dee9" .. l .. "|r"
        end
        return table.concat(out, "\n")
    end, { muted = false })
    -- 0.8.0: Report a problem: the report in a copy box, and where it goes
    local reportBtn = K.Button(sec.frame, "Report a problem",
        "Shows Retold's report (its version, its own errors, blocked actions, runs starting and ending, and the self-check; never chat) to copy, and where to send it. Same as /retold debug. Nothing is sent by the addon.",
        function()
            UI.ShowCopyBox("|cffffd100Report a problem|r",
                "|cffb0bac5Press Ctrl+C and paste it, with a line on what went wrong, into an issue on the public feedback page (" ..
                tostring(ns.FEEDBACK_URL) .. "). It holds no chat.|r",
                ns.BuildDebugReport())
        end, "tool")
    local linkBtn = K.Button(sec.frame, "Feedback link",
        "The address of Retold's page for ideas and bug reports, to copy into your browser.", function() UI.OpenFeedback() end, "tool")
    -- part 7: the What's new page and the first visit's guide, again
    local pageBtn = K.Button(sec.frame, "What's new page", "Opens the page that showed once when this version arrived.",
        function() if UI.ShowNews then UI.ShowNews(true) end end)
    local guideBtn = K.Button(sec.frame, "Show Welcome & Sample Book",
        "Opens the sample book in your study with its welcome note beside it (/retold welcome). It leaves when you close it.",
        function() if UI.ShowWelcome then UI.ShowWelcome() end end)
    -- 1.0 (the author): the author's note and the ideas ahead, in a colour that
    -- stands out on the paper (a deep amber ink, never red)
    local devBtn = K.Button(sec.frame, "|cffa86400Dev note & future updates|r",
        "Why Retold exists, the ideas planned next, and where to send yours.", function() if UI.ShowDevNote then UI.ShowDevNote() end end)
    devBtn:SetShown(ns.DEV_NOTE_ON == true)
    O.aboutBtns = { page = pageBtn, guide = guideBtn, dev = devBtn, report = reportBtn, link = linkBtn }
    sec:Buttons({ devBtn, pageBtn, guideBtn, reportBtn, linkBtn }, { gapAbove = 12, before = function()
        devBtn:SetShown(ns.DEV_NOTE_ON == true)
    end })
end
