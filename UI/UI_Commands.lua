local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Keybinds: every action has an entry in the game's own Key Bindings
-- (Bindings.xml), unbound until you pick a key there. (1.4: Copy for RP
-- and its Ctrl+C override are gone; Retold sets no key of its own.)
-- =========================================================

-- 1.1.0: the keys players put on the RPCHRONICLER_* actions were dropped
-- when the actions became RETOLD_* (1.0.3). Once, out of combat: for each
-- action with no key yet, whatever key the old name still has is put on
-- the new one. If the game no longer knows the old names this finds
-- nothing and changes nothing (What's new says to set the keys again).
UI.BINDING_PAIRS = {
    { "RPCHRONICLER_OPEN", "RETOLD_OPEN" }, { "RPCHRONICLER_MARK", "RETOLD_MARK" },
    { "RPCHRONICLER_RUN_START", "RETOLD_RUN_START" }, { "RPCHRONICLER_RUN_PAUSE", "RETOLD_RUN_PAUSE" },
    { "RPCHRONICLER_RUN_END", "RETOLD_RUN_END" },
}
function UI.CarryBindings()
    ns.EnsureDB()
    if not RetoldDB or RetoldDB.bindingsCarried then return 0 end
    if InCombatLockdown and InCombatLockdown() then return 0 end   -- tried again after the fight
    if not (GetBindingKey and SetBinding) then return 0 end
    local carried = 0
    for _, pair in ipairs(UI.BINDING_PAIRS) do
        local okNew, have = pcall(GetBindingKey, pair[2])
        if okNew and not have then
            local okOld, k1, k2 = pcall(GetBindingKey, pair[1])
            if okOld then
                for _, key in ipairs({ k1 or false, k2 or false }) do
                    if key then
                        local ok, done = pcall(SetBinding, key, pair[2])
                        if ok and done then carried = carried + 1 end
                    end
                end
            end
        end
    end
    if carried > 0 and SaveBindings then
        pcall(SaveBindings, (GetCurrentBindingSet and GetCurrentBindingSet()) or 1)
    end
    RetoldDB.bindingsCarried = true
    ns.Debug("info", "key bindings carried over from the old names: " .. carried)
    if ns.SelfCheckNote then ns.SelfCheckNote("keys carried over", carried) end
    return carried
end

ns.On({ "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED" }, function()
    UI.CarryBindings()
end)

-- =========================================================
-- The ways into the solo book (1.4, package C): the book button, the
-- minimap button and the open key, /retold now, the menu's top line, the
-- reading stand and the shelf all end in these.
-- =========================================================
-- A volume, its book's story, or a volume id -> opens its pages. The
-- volume counts as seen and its book as read, so nothing on the stand or
-- the shelf says "new" about what was just read.
function UI.OpenVolumeOf(what)
    local vol
    if type(what) == "table" and what.volumeId ~= nil then
        vol = ns.VolumeOf and ns.VolumeOf(what.volumeId)
    elseif type(what) == "table" and type(what.beats) == "table" then
        vol = what
    elseif what ~= nil and ns.VolumeOf then
        vol = ns.VolumeOf(what)
    end
    if not (vol and UI.OpenVolume) then return false end
    local ok, shown = pcall(UI.OpenVolume, vol)
    if not (ok and shown) then
        if not ok then ns.Debug("error", "volume door: " .. tostring(shown)) end
        return false
    end
    if ns.VolumeSeen then ns.VolumeSeen(vol) end
    if vol.storyId and ns.MarkTaleRead then ns.MarkTaleRead(vol.storyId) end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("volume way in", tostring(vol.mode) .. " " .. tostring(vol.state)) end
    return true
end

-- The volume you are writing now (the zone you stand in, this month at
-- level 60). false, "off" | "none" | "dormant" says why not.
function UI.OpenCurrentVolume()
    if ns.Dormant and ns.Dormant() then return false, "dormant" end
    if ns.Get("soloVolumes") == false then return false, "off" end
    local vol = ns.ActiveVolume and ns.ActiveVolume()
    if not vol then return false, "none" end
    if UI.OpenVolumeOf(vol) then return true end
    return false, "none"
end

-- (Build 5, open item 743) /retold map and /retold way: the run's book
-- opens in the reader with its Way Map out (the "book" way in,
-- UI_WaysIn.lua, then the reader's own Way Map tab); a run with no book, or
-- a book with no route, says so in one plain chat line and opens nothing.
-- Returns "book", "no run", "no book", "no route" or "failed".
function UI.OpenRunWay(adv)
    local why
    if type(adv) ~= "table" then
        print("|cffffb74d[Retold]|r No adventure yet, so there is no way to show.")
        why = "no run"
    else
        local st = ns.StoryForRun and ns.StoryForRun(adv.id)
        local TL = UI.tale
        if not st then
            print("|cffffb74d[Retold]|r That adventure has no book yet, so there is no way map to show.")
            why = "no book"
        elseif not (TL and TL.RouteOf and TL.RouteOf(st)) then
            print("|cffffb74d[Retold]|r That book kept no route, so it has no way map.")
            why = "no route"
        elseif UI.WayIn and UI.WayIn("command map", "book", st.id) then
            if not TL.drawerOpen and TL.ToggleWayMap then pcall(TL.ToggleWayMap) end
            why = TL.drawerOpen and "book" or "failed"
        else
            why = "failed"
        end
        if why == "failed" then
            ns.Debug("error", "/retold map: the book of " .. tostring(adv.id) .. " did not open with its Way Map")
            if ns.IsTestBuild and ns.IsTestBuild() and DEFAULT_CHAT_FRAME then
                DEFAULT_CHAT_FRAME:AddMessage("|cffff2020Retold test build - /retold map: the book did not open with its Way Map out.|r")
            end
        end
    end
    UI.runWayLast = why
    ns.Debug("ui", "/retold map: " .. tostring(why))
    if ns.SelfCheckNote then ns.SelfCheckNote("retold map", tostring(why)) end
    return why
end

-- (1.4, package 4A: UI.OpenFirstView, UI.BookButtonClick, the floating book,
-- its menu and the minimap button live in UI_Launcher.lua)

-- 0.6.5: feature ideas and bug reports. An addon can't go online,
-- so this shows the link to copy. 0.6.6: a small popup first, with
-- the issues link and the bug report as two separate choices; nothing is
-- selected until the player picks one.
-- 0.8.3: they go to the public feedback page on GitHub (issues with a
-- Bug report and a Suggestion form; the code stays private).
ns.FEEDBACK_URL = "https://github.com/azaxyno/Retold/issues/new/choose"
function UI.OpenFeedback()
    UI.ShowPrompt("|cffffd100Feedback and bug reports|r\n\n" ..
        "|cffb0bac5Ideas and bugs go in an issue on the public feedback page on GitHub (copy the link). " ..
        "For a bug, paste the bug report into it (it holds no chat).|r",
        "Feedback", function()
            UI.AskLineCopy("|cffffd100Feedback link|r", ns.FEEDBACK_URL, {
                line = "Real adventures help the built-in writer most: you choose which and paste them yourself.",
                label = "Share books",
                fn = function() UI.OpenSendBooks() end,
            })
        end,
        "Copy bug report", function()
            UI.ShowCopyBox("|cffffd100Bug report|r",
                "|cffb0bac5Selected. Press Ctrl+C and paste it into your issue on GitHub.|r",
                ns.BuildDebugReport())
        end,
        "Close", nil)
end

-- =========================================================
-- 0.6.3: one entry in the game's own Options > AddOns, with a single
-- button that opens Retold's Options (no settings of its own)
-- =========================================================
do
    local panel = CreateFrame("Frame", "RetoldBlizzOptions", UIParent)
    panel.name = "Retold"
    panel:Hide()
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cffffd100Retold|r |cff8f9ba8v" .. tostring(ns.VERSION or "") .. "|r")
    local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    sub:SetWidth(520)
    sub:SetJustifyH("LEFT")
    sub:SetText("|cffd8dee9Retold remembers your adventures and tells them back as books you read in the game. " ..
        "Every setting lives in Retold's own window.|r")
    local open = UI.CreateSleekButton(panel, 200, 26, "Open Retold Options", "gold")
    open:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -14)
    open:SetScript("OnClick", function()
        -- closing the game's Options is a panel change: only out of combat
        if not (InCombatLockdown and InCombatLockdown()) then
            if SettingsPanel and SettingsPanel.IsShown and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
        end
        UI.OpenOptionsPage(RetoldDB and RetoldDB.optionsPage or "GENERAL")
    end)
    local slash = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    slash:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -10)
    slash:SetText("|cff8f9ba8Or type /retold (or /ink) in chat, or click the book button (on the minimap, or floating).|r")

    local ok = false
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        ok = pcall(function()
            local cat = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
            Settings.RegisterAddOnCategory(cat)
            UI.blizzCategory = cat
        end)
    end
    if not ok then ns.Debug("info", "no Options > AddOns entry on this client") end
end

-- =========================================================
-- The quiet note (1.4): "a new volume opened", once per account. It asks
-- ns.QuietMay first and waits (a few tries, ten seconds apart) while a
-- fight, a loading screen or a flight is on; Options > Notifications >
-- "A new solo volume opens" turns it off. "Later" is a real no.
-- =========================================================
do
    ns.RegisterMessage("volumeOpened", { head = "A new volume", switch = "volumeNotes" })
    local function Tell(vol, tries)
        if not (ns.VolumeNoteDue and ns.VolumeNoteDue(vol)) then return end
        local may, why = ns.QuietMay("volume", "opened")
        if not may then
            ns.Debug("ui", "volume note waits: " .. tostring(why))
            if tries < 6 and C_Timer and C_Timer.After then C_Timer.After(10, function() Tell(vol, tries + 1) end) end
            return
        end
        local say = vol.mode == "endgame"
            and "A new volume opened for this month. Your road at the top has its own book now."
            or ("A new volume opened: " .. tostring(vol.place or "this zone") .. ". Your road there has its own book now.")
        local shown = ns.Tell({ kind = "volumeOpened", secs = 12, say = say,
            buttons = {
                { label = "Open", fn = function() UI.OpenVolumeOf(vol) end },
                { label = "Later", notNow = true },
            } })
        if shown then
            ns.VolumeNoteTold()
            if ns.SelfCheckSeen then ns.SelfCheckSeen("volume note", tostring(vol.mode)) end
        end
    end
    ns.Listen("volumeOpened", function(vol)
        if type(vol) ~= "table" then return end
        if C_Timer and C_Timer.After then C_Timer.After(2, function() Tell(vol, 0) end) else Tell(vol, 6) end
    end)
end

-- =========================================================
-- Slash commands
-- =========================================================
-- /retold always; /ink too unless another addon already took it
SLASH_RETOLD1 = "/retold"
do
    local taken = false
    for key in pairs(SlashCmdList or {}) do
        for i = 1, 9 do
            local cmd = _G["SLASH_" .. tostring(key) .. i]
            if type(cmd) == "string" and cmd:lower() == "/ink" then taken = true end
        end
    end
    if not taken then SLASH_RETOLD2 = "/ink" end
end
-- 1.0: one entry per command (its words and what it does), in place of
-- a long if-chain; a word that is no command opens the window on it
local OK, WARN = "|cff00ff00[Retold]|r ", "|cffffb74d[Retold]|r "
local function Say(text) print(OK .. tostring(text)) end
local function Pause(low)
    local _, status
    if low == "pause" then _, status = ns.PauseAdventure() else _, status = ns.ResumeAdventure() end
    Say(status)
    pcall(UI.RefreshRunViews)
end
local COMMANDS = {
    -- 0.6.4: shows or hides whichever RP button you chose
    { { "btn" }, function() UI.launcher.ToggleShown() end },
    { { "options", "config" }, function() UI.OpenOptionsPage(RetoldDB and RetoldDB.optionsPage or "GENERAL") end },
    { { "companions" }, function() Retold_Open("", "PLAYERS") end },
    { { "adventures", "library", "runs" }, function() Retold_Open("", "ADVENTURES") end },
    { { "start" }, function() Retold_StartRun() end },
    -- (1.4: the books stand in Adventures, UI_WaysIn.lua)
    { { "book", "stories" }, function() UI.OpenStoryBook() end },
    -- 1.4: Bring in a story
    { { "import" }, function() UI.OpenImport() end },
    -- 1.4: My Journey at the zone you stand in (this month's at level 60)
    { { "now", "zone" }, function()
        local ok, why = UI.OpenJourneyHere()
        if ok then return end
        if why == "dormant" then Retold_Open("") return end
        print(WARN .. (why == "off" and "Solo volumes are switched off (Options > Recording)."
            or "No volume yet: one opens as your road through a zone goes on."))
    end },
    -- 1.1.0: one memory from your old books now (Options > Notifications > Memories has the same)
    { { "memory", "memories" }, function() if UI.recall then UI.recall.Preview() end end },
    -- (if a chat link does not answer: the book of the last memory the chat line showed)
    { { "memory book" }, function() if UI.recall then UI.recall.OpenChat() end end },
    -- 1.1.0: the one player-facing way back is /retold welcome (Options > About
    -- has the same button); setup, privacy, firstrun and newplayer stay as quiet aliases
    -- (1.4: no guided welcome any more: it is the card "Before You Set Out")
    { { "welcome" }, function() UI.ShowWelcome() end },
    { { "setup", "privacy" }, function() UI.OpenSetup(true) end },
    -- the whole first run again, from the welcome card
    { { "firstrun", "newplayer" }, function() ns.ResetFirstRun() UI.OpenSetup(false) end },
    { { "wipe" }, function()
        UI.ShowPrompt("|cffff6b6bDelete ALL Retold data?|r\nEvery recording, story, companion and setting is removed, then the UI reloads. This cannot be undone.",
            "Delete everything", function() ns.WipeAllData() end, "Cancel", nil)
    end },
    { { "feedback", "bug" }, function() UI.OpenFeedback() end },
    { { "debug" }, function()
        UI.ShowCopyBox("|cffffd100Retold debug report|r",
            "|cffb0bac5Select All, Ctrl+C, and paste it into your bug report. It holds no chat.|r",
            ns.BuildDebugReport())
    end },
    -- 0.6.1: extra detail in the debug log, for this session only
    { { "debug verbose" }, function()
        ns.debugVerbose = not ns.debugVerbose
        Say("Verbose debug log " .. (ns.debugVerbose and "on until you log out." or "off."))
    end },
    { { "debug clear" }, function() ns.ClearDebugData() Say("Debug log and saved error reports cleared.") end },
    -- 0.8.1 part 8: the way of the run that records, else the last one
    { { "map", "way" }, function() UI.OpenRunWay(ns.GetActiveAdventure() or ns.MyRuns()[1]) end },
    { { "pause", "resume" }, Pause },
    { { "end", "stop" }, function()
        local had = ns.GetActiveAdventure()
        local saved = had and ns.EndAdventure("Ended Manually")
        Say(saved and ("Saved adventure: " .. (saved.title or "Adventure"))
            or (had and "That run was too short and held nothing, so it was not kept.") or "No active adventure running.")
        pcall(UI.RefreshRunViews)
    end },
}
local BY_WORDS = {}
for _, c in ipairs(COMMANDS) do
    for _, w in ipairs(c[1]) do BY_WORDS[w] = c end
end

SlashCmdList["RETOLD"] = function(msg)
    local trimmed = (msg or ""):match("^%s*(.-)%s*$")
    local low = trimmed:lower()
    local entry = BY_WORDS[low]
    if entry then return entry[2](low) end
    -- 1.1.0: the tester commands (/retold test lists them) live only in
    -- UI_TestCommands.lua, which a release never holds or loads
    local test = UI.testCommands
    local fn = test and ns.IsTestBuild and ns.IsTestBuild() and test.Find(low, trimmed)
    if fn then return fn() end
    if low:match("^mark") or low:match("^note") then
        -- 0.8.3: a mark keeps the last half minute; words after it are
        -- your own, kept with it (/ink note is the same)
        local ok, status = ns.MarkOwnMoment(trimmed:match("^%a+%s+(.+)$"))
        print((ok and OK or WARN) .. tostring(status))
        return
    end
    Retold_Open(trimmed)
end

-- 1.4.0: the toc's last line. Core/SavedData.lua upgrades and checks the
-- saved file only when this is set (a file that failed to load stops it).
-- Keep this the very last statement of the last file.
ns.LOAD_COMPLETE = true
