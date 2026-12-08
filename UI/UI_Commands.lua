local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Keybinds (0.6.1): Retold sets one override binding itself, Ctrl+C
-- for the quick copy, and only while RP Copy and "Ctrl+C copies the scene"
-- are on. It is set only out of combat (never a protected call in combat).
-- Every other action has an entry in the game's own Key Bindings
-- (Bindings.xml), unbound until you pick a key there.
-- =========================================================
local bindOwner = CreateFrame("Frame", "RetoldBindManagerFrame", UIParent)

function UI.UpdateOverrideBindings()
    if InCombatLockdown and InCombatLockdown() then
        UI.bindingsPending = true
        return
    end
    UI.bindingsPending = false
    UI.EnsureOptions()
    if ClearOverrideBindings then ClearOverrideBindings(bindOwner) end
    if not SetOverrideBindingClick then return end
    -- When the hidden copy box already has focus, the keystroke goes to it and copies
    if UI.IsCtrlCCopy() then
        SetOverrideBindingClick(bindOwner, false, "CTRL-C", "RetoldSilentCopyBtn")
    end
end

-- 1.0.4: the keys players put on the RPCHRONICLER_* actions were dropped
-- when the actions became RETOLD_* (1.0.3). Once, out of combat: for each
-- action with no key yet, whatever key the old name still has is put on
-- the new one. If the game no longer knows the old names this finds
-- nothing and changes nothing (What's new says to set the keys again).
UI.BINDING_PAIRS = {
    { "RPCHRONICLER_OPEN", "RETOLD_OPEN" }, { "RPCHRONICLER_QUICK", "RETOLD_QUICK" },
    { "RPCHRONICLER_CAPTURE", "RETOLD_CAPTURE" }, { "RPCHRONICLER_MARK", "RETOLD_MARK" },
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

ns.On({ "PLAYER_LOGIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function(event)
    if event == "PLAYER_REGEN_DISABLED" then
        UI.DisarmCtrlCopy()
    else
        UI.UpdateOverrideBindings()
        UI.CarryBindings()
    end
end)
ns.Listen("setting", function(key)
    if key == "rpCopy" or key == "quickCtrlC" then UI.UpdateOverrideBindings() end
end)

-- =========================================================
-- Floating RP button (draggable; stays where you put it). 0.6.6:
-- it shows the Retold logo, like the minimap button.
-- =========================================================
local miniBtn = UI.CreateSleekButton(UIParent, 34, 34, "", "glass")
miniBtn:SetPoint("CENTER", UIParent, "CENTER", -300, -180)
ns.WatchFrame(miniBtn, "RP button")   -- (the self-check says it really showed)
miniBtn:SetMovable(true)
miniBtn:EnableMouse(true)
miniBtn:RegisterForDrag("LeftButton")
miniBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
miniBtn:SetScript("OnDragStart", miniBtn.StartMoving)
-- 0.6.4: where you drop it is kept in the saved file
miniBtn:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint(1)
    if point and RetoldDB then
        RetoldDB.buttonPos = { point, relPoint or point, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) }
    end
end)
miniBtn:SetClampedToScreen(true)
UI.miniBtn = miniBtn
local function PlaceFloating()
    local p = RetoldDB and RetoldDB.buttonPos
    if type(p) == "table" and p[1] then
        miniBtn:ClearAllPoints()
        miniBtn:SetPoint(p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
    end
end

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
            UI.AskLineCopy("|cffffd100Feedback link|r", ns.FEEDBACK_URL)
        end,
        "Copy bug report", function()
            UI.ShowCopyBox("|cffffd100Bug report|r",
                "|cffb0bac5Selected. Press Ctrl+C and paste it into your issue on GitHub.|r",
                ns.BuildDebugReport())
        end,
        "Share books", function() UI.OpenSendBooks() end,
        "Close", nil)
end

-- Right-click menu (0.4.0; 0.8.3 trimmed): Start/End, Pause/Resume and Mark
-- while recording, Library, Options, Feedback, float or minimap. A plain
-- frame, so it works in combat too.
do
    local menu = CreateFrame("Frame", "RetoldIconMenu", UIParent, UI.BACKDROP)
    ns.WatchFrame(menu, "RP button menu")
    menu:SetSize(178, 10)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:Hide()
    -- the book's paper under dark ink, like every other menu, with brass
    -- corners and a gilt title (0.8.3 fix: the old leather card under the
    -- paper's ink made every line dark brown on dark brown)
    UI.ApplyStoryTomeLook(menu)
    do
        for _, c in ipairs({ { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }) do
            local t = menu:CreateTexture(nil, "OVERLAY", nil, 7)
            t:SetTexture(UI.ART .. "corner.png")
            t:SetSize(16, 16)
            t:SetPoint(c[1], 0, 0)
            t:SetTexCoord(c[2], c[3], c[4], c[5])
        end
        local title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, -8)
        pcall(title.SetFont, title, UI.GOLD_FONT, 13, "")
        title:SetText("|cffffd100Retold|r")
        menu.title = title
    end
    UI.iconMenu = menu

    local items = {
        { key = "run", fn = function() Retold_ToggleRun() end },
        -- 0.8.3: the menu keeps the main actions only. Pause and Mark show
        -- only while a run records (never a grey row that does nothing);
        -- the Journal, Companions, Copy and the guide live in the book
        -- and Options.
        { key = "pause", show = function() return ns.GetActiveAdventure() ~= nil end,
          fn = function() Retold_ToggleRunPause() end },
        { key = "mark", label = "Mark this moment", show = function()
              local run = ns.GetActiveAdventure()
              return run ~= nil and not run.paused
          end, fn = function() Retold_MarkMoment() end },
        -- 0.8.3 test fix: the mark quill, once hidden, comes back here
        { key = "quill", label = "Show the mark quill", show = function()
              local run = ns.GetActiveAdventure()
              return run ~= nil and not run.paused and ns.Get("markQuill") == false
          end, fn = function() ns.Set("markQuill", true) end },
        { key = "library", label = "Library", fn = function() Retold_Open("", "BOOK") end },
        { key = "options", label = "Options", fn = function() Retold_Open("", "OPTIONS") end },
        -- 0.6.5: ideas and bug reports
        { key = "feedback", label = "Feedback / bug report", fn = function() UI.OpenFeedback() end },
        -- 0.6.4: minimap or floating, also from here (Options > General too)
        { key = "mode", fn = function()
            local float = ns.Get("iconMode") ~= "FLOAT"
            ns.Set("iconMode", float and "FLOAT" or "MINIMAP")
            if float then
                print("|cffffd100Retold|r |cff9aa5b4The book button floats now: drag it anywhere, it stays there. (A minimap button collector may keep its copy until you restart the game.)|r")
            end
        end },
    }
    for i, it in ipairs(items) do
        local b = UI.CreateSleekButton(menu, 158, 20, it.label or "", it.key == "run" and "good" or "line")
        b:SetScript("OnClick", function()
            menu:Hide()
            pcall(it.fn)
        end)
        it.btn = b
    end
    UI.iconMenuItems = items

    local function Refresh()
        -- the lines that show now, top to bottom
        local n = 0
        for _, it in ipairs(items) do
            if it.show and not it.show() then
                it.btn:Hide()
            else
                it.btn:ClearAllPoints()
                it.btn:SetPoint("TOP", 0, -26 - n * 22)
                it.btn:Show()
                n = n + 1
            end
        end
        menu:SetHeight(32 + n * 22)
        local run = ns.GetActiveAdventure()
        local runBtn, pauseBtn = items[1].btn, items[2].btn
        runBtn.accentStyle = run and "danger" or "good"
        runBtn.ApplyNormalLook()
        runBtn:SetText(run and "End adventure" or "Chronicle a new adventure")
        pauseBtn:SetText((run and run.paused) and "Resume" or "Pause")
        items[#items].btn:SetText(ns.Get("iconMode") == "FLOAT" and "Put button on minimap" or "Float the book button")
    end

    -- anchor: the button that opened it (floating or minimap)
    function UI.ToggleIconMenu(anchor)
        if menu:IsShown() then menu:Hide() return end
        anchor = anchor or miniBtn
        menu.anchor = anchor
        Refresh()
        menu:ClearAllPoints()
        local y = anchor:GetBottom() or 0
        local x = anchor:GetLeft() or 0
        local right = x > ((GetScreenWidth and GetScreenWidth() or 1920) - 200)
        if y > 280 then
            menu:SetPoint(right and "TOPRIGHT" or "TOPLEFT", anchor, right and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, -2)
        else
            menu:SetPoint(right and "BOTTOMRIGHT" or "BOTTOMLEFT", anchor, right and "TOPRIGHT" or "TOPLEFT", 0, 2)
        end
        menu.idle = 0
        menu:Show()
        UI.CloseOnOutsideClick(menu, anchor)
    end

    -- Closes a few seconds after the mouse leaves it
    menu:SetScript("OnUpdate", function(self, elapsed)
        if self:IsMouseOver() or (self.anchor and self.anchor:IsMouseOver()) then
            self.idle = 0
        else
            self.idle = (self.idle or 0) + elapsed
            if self.idle > 2.5 then self:Hide() end
        end
    end)
end

miniBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
        UI.ToggleIconMenu()
    else
        Retold_Toggle()
    end
end)

-- Recording look (0.6.6): a red glow pulses around the logo while a
-- run records; paused dims the logo and shows a pause badge; idle is the
-- plain logo on the gold button.
do
    local logo = miniBtn:CreateTexture(nil, "ARTWORK")
    logo:SetPoint("TOPLEFT", 3, -3)
    logo:SetPoint("BOTTOMRIGHT", -3, 3)
    logo:SetTexture("Interface\\AddOns\\Retold\\Media\\logo")

    -- the glow sits on its own frame behind the button, so the button's
    -- background can't cover it
    local glowF = CreateFrame("Frame", nil, UIParent)
    glowF:SetSize(72, 72)
    glowF:SetPoint("CENTER", miniBtn, "CENTER")
    glowF:SetFrameStrata(miniBtn:GetFrameStrata())
    glowF:SetFrameLevel(math.max(0, miniBtn:GetFrameLevel() - 1))
    glowF:Hide()
    local glow = glowF:CreateTexture(nil, "BACKGROUND")
    glow:SetAllPoints()
    glow:SetTexture("Interface\\AddOns\\Retold\\Media\\Scene\\glow")
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.12, 0.10, 1)

    -- pause badge: two amber bars on a dark square, bottom right
    local badge = CreateFrame("Frame", nil, miniBtn)
    badge:SetSize(14, 14)
    badge:SetPoint("BOTTOMRIGHT", 4, -4)
    badge:SetFrameLevel(miniBtn:GetFrameLevel() + 3)
    local bbg = badge:CreateTexture(nil, "BACKGROUND")
    bbg:SetAllPoints()
    bbg:SetColorTexture(0.05, 0.05, 0.06, 0.92)
    for i = 1, 2 do
        local bar = badge:CreateTexture(nil, "ARTWORK")
        bar:SetColorTexture(1, 0.72, 0.30, 1)
        bar:SetSize(3, 8)
        bar:SetPoint("CENTER", (i == 1) and -2.5 or 2.5, 0)
    end
    badge:Hide()

    local state = nil
    local function Apply(newState)
        state = newState
        if newState == "rec" then
            logo:SetVertexColor(1, 1, 1)
            logo:SetDesaturated(false)
            badge:Hide()
            if miniBtn:IsShown() then glowF:Show() end
            miniBtn:SetBackdropColor(0.28, 0.06, 0.06, 0.96)
        elseif newState == "paused" then
            glowF:Hide()
            logo:SetDesaturated(true)
            logo:SetVertexColor(0.6, 0.6, 0.6)
            badge:Show()
            miniBtn:UnlockHighlight()
            miniBtn:SetBackdropBorderColor(1, 0.72, 0.30, 0.95)
        else
            glowF:Hide()
            badge:Hide()
            logo:SetDesaturated(false)
            logo:SetVertexColor(1, 1, 1)
            miniBtn:UnlockHighlight() -- restores the normal gold look
        end
    end
    miniBtn:HookScript("OnShow", function() if state == "rec" then glowF:Show() end end)
    miniBtn:HookScript("OnHide", function() glowF:Hide() end)

    miniBtn:HookScript("OnUpdate", function()
        local run = ns.GetActiveAdventure()
        local want = run and (run.paused and "paused" or "rec") or nil
        if want ~= state then Apply(want) end
        if state == "rec" then
            local a = math.abs(math.sin(GetTime() * 3))
            glow:SetAlpha(0.35 + 0.65 * a)
            if not miniBtn:IsMouseOver() then
                miniBtn:SetBackdropBorderColor(1, 0.25, 0.25, 0.55 + 0.4 * a)
            end
        end
    end)

    miniBtn:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        local anchor = (UI.tip and UI.tip.GameAnchor) and UI.tip.GameAnchor(self) or "ANCHOR_BOTTOMLEFT"
        GameTooltip:SetOwner(self, anchor)
        if GameTooltip.SetClampedToScreen then pcall(GameTooltip.SetClampedToScreen, GameTooltip, true) end
        GameTooltip:SetText("|cffffd100Retold|r", 1, 1, 1)
        local run = ns.GetActiveAdventure()
        if run and run.paused then
            GameTooltip:AddLine("|cffffb74dRecording paused:|r " .. (run.title or "Adventure"), 1, 1, 1)
            GameTooltip:AddLine("/retold resume to continue", 0.7, 0.7, 0.7)
        elseif run then
            GameTooltip:AddLine("|cffff5252Recording:|r " .. (run.title or "Adventure"), 1, 1, 1)
            GameTooltip:AddLine("/retold pause to pause", 0.7, 0.7, 0.7)
        else
            GameTooltip:AddLine("Not recording an adventure", 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine("Left-click: open   Right-click: recording menu", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    miniBtn:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
        state = "hover" -- re-apply the indicator colors after the hover look
    end)

    function UI.RefreshRecordIcon() state = "refresh" end
end

-- =========================================================
-- 0.6.4: the RP button on the minimap's edge (the default), like other
-- addons. Drag it around the minimap; Options > General > RP button
-- switches between it and the floating button. Same clicks, same menu,
-- same recording dot.
-- =========================================================
do
    -- Made only when it is shown: with the floating button chosen there is
    -- no minimap button at all, so a minimap button collector can't take it
    local mm
    local function MakeMinimapButton()
        mm = CreateFrame("Button", "RetoldMinimapButton", Minimap or UIParent)
        mm:SetSize(31, 31)
        ns.WatchFrame(mm, "minimap button")
        mm:SetFrameStrata("MEDIUM")
        mm:SetFrameLevel(8)
        mm:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        mm:RegisterForDrag("LeftButton")
        mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        local bg = mm:CreateTexture(nil, "BACKGROUND")
        bg:SetSize(20, 20)
        bg:SetPoint("TOPLEFT", 7, -5)
        bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        local icon = mm:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("TOPLEFT", 7, -5)
        icon:SetTexture("Interface\\AddOns\\Retold\\Media\\logo")
        local border = mm:CreateTexture(nil, "OVERLAY")
        border:SetSize(53, 53)
        border:SetPoint("TOPLEFT")
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        -- part 7: the same red wax seal that lies by the quill while you record
        local dot = mm:CreateTexture(nil, "OVERLAY", nil, 2)
        dot:SetSize(15, 15)
        dot:SetPoint("CENTER", mm, "TOPRIGHT", -7, -7)
        dot:SetTexture(UI.ROOM_THEME.seal)
        dot:Hide()
        UI.minimapBtn = mm

        -- Position: an angle around the minimap (degrees), kept in the saved file
        local function Place()
            local angle = math.rad(tonumber(RetoldDB and RetoldDB.minimapAngle) or 200)
            local r = ((Minimap and Minimap:GetWidth() or 140) / 2) + 6
            mm:ClearAllPoints()
            mm:SetPoint("CENTER", Minimap or UIParent, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
        end
        mm:SetScript("OnDragStart", function(self)
            self:SetScript("OnUpdate", function()
                if not Minimap then return end
                local mx, my = Minimap:GetCenter()
                local cx, cy = GetCursorPosition()
                local s = Minimap:GetEffectiveScale() or 1
                if not (mx and my) then return end
                RetoldDB.minimapAngle = math.floor(math.deg(math.atan2(cy / s - my, cx / s - mx)) + 0.5) % 360
                Place()
            end)
        end)
        mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
        mm:SetScript("OnClick", function(self, button)
            if button == "RightButton" then
                UI.ToggleIconMenu(self)
            else
                Retold_Toggle()
            end
        end)
        -- its own tooltip (the floating button's hover look needs a backdrop,
        -- which this round button has none of)
        mm:SetScript("OnEnter", function(self)
            local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
            local state = run and (run.paused and "|cffffb74dRecording paused|r" or "|cffff5252Recording|r") or nil
            if state then
                UI.Tooltip(self, "|cffffd100Retold|r", state, "Click: open. Right-click: menu.", "Drag: move around the minimap.")
            else
                UI.Tooltip(self, "|cffffd100Retold|r", "Click: open. Right-click: menu.", "Drag: move around the minimap.")
            end
        end)
        mm:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

        -- the recording dot, as on the floating button
        local acc = 0
        local ticker = CreateFrame("Frame", nil, mm)
        ticker:SetScript("OnUpdate", function(_, elapsed)
            acc = acc + elapsed
            if acc < 0.05 then return end
            acc = 0
            local run = ns.GetActiveAdventure()
            if run and run.paused then
                dot:SetVertexColor(1, 0.72, 0.30, 1)
                dot:SetAlpha(1)
                dot:Show()
            elseif run then
                dot:SetVertexColor(0.92, 0.14, 0.12, 1)
                dot:SetAlpha(0.45 + 0.55 * math.abs(math.sin(GetTime() * 3)))
                dot:Show()
            else
                dot:Hide()
            end
        end)

        UI.PlaceMinimapButton = Place
    end

    -- 1.0 (O4): registered the standard way, so minimap addons can
    -- gather or fade it. When another addon has loaded LibDataBroker and
    -- LibDBIcon (most players have them), the button on the minimap is
    -- LibDBIcon's, with the same clicks, tooltip and recording seal; its
    -- place is the same saved angle and Options > General still hides it.
    -- Without them, our own button stays as it was.
    local NAME = "Retold"
    local dbIcon, dbIconBtn
    local POS = setmetatable({}, {
        __index = function(_, k)
            if k == "minimapPos" then return tonumber(RetoldDB and RetoldDB.minimapAngle) or 200 end
            if k == "hide" then return ns.Get("iconMode") == "FLOAT" end
            return nil
        end,
        __newindex = function(_, k, v)
            if k == "minimapPos" and RetoldDB and tonumber(v) then
                RetoldDB.minimapAngle = math.floor(tonumber(v) + 0.5) % 360
            end
        end,
    })
    local function Launcher()
        if not LibStub then return end
        local okL, ldb = pcall(LibStub, "LibDataBroker-1.1", true)
        if not (okL and ldb and ldb.NewDataObject) then return end
        local obj = ldb.GetDataObjectByName and ldb:GetDataObjectByName(NAME)
        if not obj then
            obj = ldb:NewDataObject(NAME, {
                type = "launcher", label = "Retold", text = "Retold",
                icon = "Interface\\AddOns\\Retold\\Media\\logo",
                OnClick = function(frame, button)
                    if button == "RightButton" then UI.ToggleIconMenu(frame) else Retold_Toggle() end
                end,
                OnTooltipShow = function(tt)
                    if not (tt and tt.AddLine) then return end
                    tt:AddLine("|cffffd100Retold|r")
                    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
                    if run then tt:AddLine(run.paused and "|cffffb74dRecording paused|r" or "|cffff5252Recording|r") end
                    tt:AddLine("Click: open. Right-click: menu.", 0.82, 0.82, 0.82)
                end,
            })
        end
        if not obj then return end
        local okI, icon = pcall(LibStub, "LibDBIcon-1.0", true)
        if not (okI and icon and icon.Register) then return end
        if not (icon.IsRegistered and icon:IsRegistered(NAME)) then
            if not pcall(icon.Register, icon, NAME, obj, POS) then return end
        end
        dbIcon = icon
        dbIconBtn = icon.GetMinimapButton and icon:GetMinimapButton(NAME) or nil
        if dbIconBtn and not dbIconBtn.rpcSeal then
            -- the red wax seal while you record, as on our own button
            local dot = dbIconBtn:CreateTexture(nil, "OVERLAY", nil, 2)
            dot:SetSize(13, 13)
            dot:SetPoint("CENTER", dbIconBtn, "TOPRIGHT", -7, -7)
            dot:SetTexture(UI.ROOM_THEME.seal)
            dot:Hide()
            dbIconBtn.rpcSeal = dot
            local acc = 0
            local ticker = CreateFrame("Frame", nil, dbIconBtn)
            ticker:SetScript("OnUpdate", function(_, elapsed)
                acc = acc + elapsed
                if acc < 0.05 then return end
                acc = 0
                local run = ns.GetActiveAdventure()
                if run and run.paused then
                    dot:SetVertexColor(1, 0.72, 0.30, 1) dot:SetAlpha(1) dot:Show()
                elseif run then
                    dot:SetVertexColor(0.92, 0.14, 0.12, 1)
                    dot:SetAlpha(0.45 + 0.55 * math.abs(math.sin(GetTime() * 3)))
                    dot:Show()
                else
                    dot:Hide()
                end
            end)
            ns.WatchFrame(dbIconBtn, "minimap button (LibDBIcon)")
        end
        ns.Debug("ui", "minimap button: registered with LibDBIcon")
    end
    UI.MinimapLauncher = Launcher

    -- Shows the button the player chose (Options > General > RP button,
    -- or the button's right-click menu)
    function UI.ApplyIconMode()
        local onMinimap = ns.Get("iconMode") ~= "FLOAT" and Minimap ~= nil
        if dbIcon then
            if mm then mm:Hide() end
            if onMinimap then
                pcall(dbIcon.Show, dbIcon, NAME)
                miniBtn:Hide()
            else
                pcall(dbIcon.Hide, dbIcon, NAME)
                PlaceFloating()
                miniBtn:Show()
            end
            return
        end
        if onMinimap then
            if not mm then MakeMinimapButton() end
            UI.PlaceMinimapButton()
            mm:Show()
            miniBtn:Hide()
        else
            if mm then mm:Hide() end
            PlaceFloating()
            miniBtn:Show()
        end
    end
    ns.On("PLAYER_LOGIN", function()
        pcall(Launcher)
        UI.ApplyIconMode()
    end)
    ns.Listen("setting", function(key) if key == "iconMode" then UI.ApplyIconMode() end end)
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
    sub:SetText("|cffd8dee9Record your adventures and get them back as stories, and copy the live scene for your AI. " ..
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
-- Slash commands
-- =========================================================
-- /retold and /inkember always; /ink too unless another addon already took it
SLASH_RETOLD1 = "/retold"
SLASH_RETOLD2 = "/inkember"
do
    local taken = false
    for key in pairs(SlashCmdList or {}) do
        for i = 1, 9 do
            local cmd = _G["SLASH_" .. tostring(key) .. i]
            if type(cmd) == "string" and cmd:lower() == "/ink" then taken = true end
        end
    end
    if not taken then SLASH_RETOLD3 = "/ink" end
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
    { { "clear" }, function() ns.ClearSessionLogs() Say("All logs cleared.") end },
    { { "quick" }, function() Retold_QuickCopy() end },
    { { "capture" }, function() Retold_CaptureTarget() end },
    -- 0.6.4: shows or hides whichever RP button you chose
    { { "btn" }, function()
        local b = (ns.Get("iconMode") ~= "FLOAT" and UI.minimapBtn) or miniBtn
        if b:IsShown() then b:Hide() else b:Show() end
    end },
    { { "options", "config" }, function() UI.OpenOptionsPage(RetoldDB and RetoldDB.optionsPage or "GENERAL") end },
    { { "companions" }, function() Retold_Open("", "PLAYERS") end },
    { { "adventures", "runs" }, function() Retold_Open("", "ADVENTURES") end },
    { { "start" }, function() Retold_StartRun() end },
    { { "book", "stories" }, function() UI.OpenStoryBook() end },
    { { "setup", "privacy" }, function() UI.OpenSetup(true) end },
    -- the whole first run again, from the sealed letter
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
    -- 1.1: export the auto-capture decision ledger (counts only, no chat)
    { { "audit" }, function()
        local text = ns.BuildCaptureAuditText and ns.BuildCaptureAuditText() or "No audit data."
        if UI.ShowCopyBox then
            UI.ShowCopyBox("|cffffd100Retold auto-capture audit|r",
                "|cffb0bac5Select All, Ctrl+C, and share to review save/skip thresholds. It holds no chat.|r",
                text)
        else
            local n = 0
            for line in (text .. "\n"):gmatch("([^\n]*)\n") do
                n = n + 1
                if n > 16 then break end
                print(line)
            end
        end
    end },
    -- 1.1: test-build-only preview commands (only active in A builds)
    { { "news", "whatsnew" }, function()
        if UI.ShowNews then UI.ShowNews(true) end
    end, testOnly = true },
    -- 1.1: safe sample of the bookWritten parchment toast
    { { "simtoast" }, function()
        local st = (ns.GetStories and ns.GetStories() or {})[1]
        local run = st and ns.StoryRun and ns.StoryRun(st) or { kind = "dungeon", wipes = 1 }
        local title = st and ns.StripColors((ns.GetBookInfo and ns.GetBookInfo(st) and ns.GetBookInfo(st).name) or st.title or "Sample Adventure") or "The Caverns of Dusk"
        local say = ns.BookWrittenSay and ns.BookWrittenSay(run, title)
            or ("|cffeceff1" .. title .. "|r earned its binding, and now stands on your shelf.")
        ns.Tell({ kind = "bookWritten", secs = 10,
            say = say,
            buttons = {
                { label = "Open it", fn = function()
                    local newest = (ns.GetStories and ns.GetStories() or {})[1]
                    if newest then ns.Notify("openBook", newest.id)
                    else Say("Test toast: no saved story to open yet.") end
                end },
                { label = "Tell it richer", fn = function()
                    local newest = (ns.GetStories and ns.GetStories() or {})[1]
                    local r = (newest and ns.StoryRun and ns.StoryRun(newest)) or (ns.MyRuns and ns.MyRuns()[1])
                    if r then ns.Notify("tellRicher", r.id)
                    else Say("Test toast: no saved run to tell richer yet.") end
                end },
                { label = "Forget", fn = function()
                    print("|cffffd100Retold|r (Test toast) Forgot nothing - your stories are safe.")
                end },
            } })
    end, testOnly = true },
    -- 1.1: end-to-end simulation of a completed dungeon or party outing
    { { "simdungeon" }, function()
        ns.EnsureDB()
        UI._simSeq = (UI._simSeq or 0) + 1
        local now = time()
        local me = (ns.Me and ns.Me()) or (ns.PlayerName and ns.PlayerName()) or "Adventurer"
        local run = {
            id = "sim_dng_" .. tostring(now) .. "_" .. tostring(UI._simSeq),
            kind = "dungeon", isAuto = true, origin = "door", capture = "pending", isSimulated = true, addonVersion = ns.VERSION,
            title = "The Deadmines", instanceName = "The Deadmines", instanceID = 36, zone = "Westfall",
            char = me, startTime = now - 1440, endTime = now, duration = 1440,
            startDate = (date and date("%Y-%m-%d %H:%M", now - 1440)) or "2026-12-06 20:00",
            bossKills = { "Rhahk'Zor", "Edwin VanCleef" }, wipes = 1, deaths = 1,
            keyLoot = { { plain = "[Cruel Barb]", q = 3, looter = me } },
            participants = {
                { name = me },
                { name = "Thal Ironfist", class = "Warrior", classFile = "WARRIOR", role = "TANK" },
                { name = "Mira Dawnsong", class = "Priest", classFile = "PRIEST", role = "HEALER" },
            },
            fullTimeline = {
                "[20:00:00] Adventure began in The Deadmines",
                "[20:05:00] [BOSS ENGAGED] Rhahk'Zor",
                "[20:06:10] [BOSS KILL] Rhahk'Zor after 1:10",
                "[20:12:00] [SAVED] " .. me .. " pulled back from 4% HP by Mira Dawnsong's Flash Heal, fighting Edwin VanCleef",
                "[20:14:00] [Party] Thal Ironfist: Hold the deck, VanCleef is nearly down!",
                "[20:18:00] [BOSS ENGAGED] Edwin VanCleef",
                "[20:20:30] [BOSS KILL] Edwin VanCleef after 2:30",
                "[20:20:40] [LOOT] " .. me .. " received [Cruel Barb] (rare, from Edwin VanCleef)",
                "[20:22:00] [Party] Mira Dawnsong: Well fought, friends.",
                "[20:24:00] Adventure ended (Left Instance)",
            },
        }
        table.insert(RetoldDB.adventures, 1, run)
        local res = ns.BookForEndedRun and ns.BookForEndedRun(run) or nil
        pcall(UI.RefreshRunViews)
        Say("Simulated dungeon run (" .. tostring(res or "skipped") .. "): use Forget on the note to clean it up.")
    end, testOnly = true },
    { { "simparty" }, function()
        ns.EnsureDB()
        UI._simSeq = (UI._simSeq or 0) + 1
        local now = time()
        local me = (ns.Me and ns.Me()) or (ns.PlayerName and ns.PlayerName()) or "Adventurer"
        local run = {
            id = "sim_pty_" .. tostring(now) .. "_" .. tostring(UI._simSeq),
            kind = "world", isAuto = true, autoParty = true, origin = "party", capture = "pending", isSimulated = true, addonVersion = ns.VERSION,
            title = "Westfall", zone = "Westfall",
            char = me, startTime = now - 720, endTime = now, duration = 720,
            startDate = (date and date("%Y-%m-%d %H:%M", now - 720)) or "2026-12-06 20:00",
            foesDefeated = 10,
            participants = {
                { name = me },
                { name = "Thal Ironfist", class = "Warrior", classFile = "WARRIOR" },
            },
            fullTimeline = {
                "[20:00:00] Adventure began in Westfall",
                "[20:02:00] [Party] Thal Ironfist: Watch the ridge ahead, Defias by the watchtower.",
                "[20:04:00] [FIGHT] vs Defias Trapper, Defias Pillager (28s) - defeated",
                "[20:08:00] [FIGHTS] 8x Defias Knuckleduster (20:05-20:08) - all defeated",
                "[20:10:00] [Party] " .. me .. ": Ten of them down, the road to Sentinel Hill is clear.",
                "[20:12:00] Adventure ended (Party Ended)",
            },
        }
        table.insert(RetoldDB.adventures, 1, run)
        local res = ns.BookForEndedRun and ns.BookForEndedRun(run) or nil
        pcall(UI.RefreshRunViews)
        Say("Simulated 12m party outing (" .. tostring(res or "skipped") .. "): use Forget on the note to clean it up.")
    end, testOnly = true },
    -- 0.8.1 part 8: the way of the run that records, else the last one
    { { "map", "way" }, function() UI.OpenWay(ns.GetActiveAdventure() or ns.MyRuns()[1]) end },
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
    if entry and (not entry.testOnly or (ns.IsTestBuild and ns.IsTestBuild())) then
        return entry[2](low)
    end
    if low:match("^mark") or low:match("^note") then
        -- 0.8.3: a mark keeps the last half minute; words after it are
        -- your own, kept with it (/ink note is the same)
        local ok, status = ns.MarkOwnMoment(trimmed:match("^%a+%s+(.+)$"))
        print((ok and OK or WARN) .. tostring(status))
        return
    end
    Retold_Open(trimmed)
end
