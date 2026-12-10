local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Met again (0.8.0): a small note above the chat when a companion joins
-- your group or comes into view, after 18 hours apart (or an hour when
-- they have grown): "Thex Theximus, again. You last walked together in
-- the Barrens." (1.1.0; the words: Features/People/MetAgainWords.lua).
-- Open shows their page; Target targets them through the game's own
-- secure button, set up and shown only out of combat. The note
-- hides when a fight starts and a waiting one shows after it.
-- Data side: MetEvents.lua (ns.Notify("metAgain", key, text)).
-- =========================================================
do
    local SHOW_FOR = 12
    local n = CreateFrame("Frame", "RetoldMetAgain", UIParent, UI.BACKDROP)
    ns.WatchFrame(n, "met again note")
    n:SetSize(320, 52)
    n:SetFrameStrata("HIGH")
    n:EnableMouse(true)
    n:Hide()
    UI.Skin(n, "notice")

    local quill = n:CreateTexture(nil, "ARTWORK")
    quill:SetSize(28, 28)
    quill:SetPoint("LEFT", 8, 0)
    quill:SetTexture(UI.ART .. "quill.png")

    local title = n:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", quill, "TOPRIGHT", 8, -2)
    pcall(title.SetFont, title, UI.GOLD_FONT, 14, "")
    title:SetJustifyH("LEFT")
    local sub = n:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    sub:SetJustifyH("LEFT")

    local closeX = UI.CreateSleekButton(n, 18, 18, "x", "tool")
    closeX:SetPoint("TOPRIGHT", -4, -4)
    local openBtn = UI.CreateSleekButton(n, 50, 18, "Open", "tool")
    openBtn:SetPoint("BOTTOMRIGHT", -4, 6)
    openBtn.tipTitle = "|cffffd100Open|r"
    openBtn.tipText = "Their page in Companions: your note and your history together."

    -- The Target button is the game's own secure button, on UIParent (so
    -- the note itself is never protected), placed over the note
    local target = CreateFrame("Button", "RetoldMetAgainTarget", UIParent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    ns.WatchFrame(target, "met again target")
    target:SetSize(56, 18)
    target:SetText("Target")
    target:SetFrameStrata("HIGH")
    target:Hide()
    pcall(target.RegisterForClicks, target, "AnyUp", "AnyDown")

    local key, shownAt, waiting

    local function InCombat() return InCombatLockdown and InCombatLockdown() end

    -- (1.1.0) second in the stack above the chat; its Target button is
    -- secure, so the note is never moved in a fight
    if UI.AboveChat then UI.AboveChat.Add(n, 2, { secure = true }) end
    local function Place()
        if UI.AboveChat then
            UI.AboveChat.Layout()
            return
        end
        n:ClearAllPoints()
        local chat = DEFAULT_CHAT_FRAME
        local ok = chat and chat.IsShown and chat:IsShown()
            and pcall(n.SetPoint, n, "BOTTOMLEFT", chat, "TOPLEFT", 0, 118)
        if not ok then n:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 32, 354) end
    end

    local function HideAll()
        n:Hide()
        if not InCombat() then target:Hide() end
        key = nil
    end

    local function Show(k, text, who)
        local entry = RetoldDB.players[k]
        if not entry then return end
        key, shownAt = k, GetTime()
        local cf = entry.classFile or ns.ClassToken(entry.class)
        title:SetText(cf and ns.ColorizeClass(k, cf) or ("|cffffd100" .. k .. "|r"))
        local line = "|cffd7c4a3" .. (text or "") .. "|r"
        if (entry.epithet or "") ~= "" then line = "|cff9aa5b4" .. entry.epithet .. "|r  " .. line end
        sub:SetText(line)
        local w = math.max(title:GetStringWidth() or 200, sub:GetStringWidth() or 0)
        n:SetWidth(math.min(480, math.max(260, w + 60)))
        Place()
        n:Show()
        if not InCombat() then
            target:SetAttribute("type", "macro")
            target:SetAttribute("macrotext", "/targetexact " .. (who or k))
            target:ClearAllPoints()
            target:SetPoint("RIGHT", openBtn, "LEFT", -4, 0)
            target:Show()
        end
        local at = shownAt
        if C_Timer and C_Timer.After then
            local function Later()
                if key ~= k or shownAt ~= at then return end
                if (n.IsMouseOver and n:IsMouseOver()) or (target.IsMouseOver and target:IsMouseOver()) then
                    C_Timer.After(3, Later)
                    return
                end
                HideAll()
            end
            C_Timer.After(SHOW_FOR, Later)
        end
    end
    UI.ShowMetAgain = Show

    closeX:SetScript("OnClick", HideAll)
    openBtn:SetScript("OnClick", function()
        local k = key
        HideAll()
        if not k then return end
        if UI.frame:IsShown() then UI.ShowSection("PLAYERS") else Retold_Open("", "PLAYERS") end
        UI.OpenCompanion(k)
    end)

    -- 0.8.3: it comes as a note above the chat (with Open); this small
    -- window with its Target button (the game's secure frame) is only the
    -- plain way, for a note that could not be shown in time
    local function OpenPage(k)
        if UI.frame:IsShown() then UI.ShowSection("PLAYERS") else Retold_Open("", "PLAYERS") end
        UI.OpenCompanion(k)
    end
    local function ByNote(k, text, who)
        local entry = RetoldDB.players[k]
        if not entry then return true end
        -- (1.1.0: the sentence holds their name; it is coloured where it stands)
        local say = tostring(text or "")
        local at = say:find(k, 1, true)
        if at then say = say:sub(1, at - 1) .. "|cffeceff1" .. k .. "|r" .. say:sub(at + #k) end
        return ns.Tell({ kind = "metAgain", secs = 8,
            say = say,
            buttons = { { label = "Open", fn = function() OpenPage(k) end } },
            fallback = function() if not InCombat() then Show(k, text, who) end end })
    end

    ns.Listen("metAgain", function(k, text, _, who)
        if ByNote(k, text, who) then return end
        if InCombat() then
            waiting = { key = k, text = text, who = who, at = GetTime() }
            return
        end
        Show(k, text, who)
    end)

    -- A fight hides the note (the last moment the secure button may hide)
    -- and a note that waited shows after it
    ns.On("PLAYER_REGEN_DISABLED", function()
        n:Hide()
        target:Hide()
        key = nil
    end)
    ns.On("PLAYER_REGEN_ENABLED", function()
        local w = waiting
        waiting = nil
        if w and GetTime() - w.at <= 60 then Show(w.key, w.text, w.who) end
    end)
end
