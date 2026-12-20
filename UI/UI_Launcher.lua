local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE BOOK BUTTON ON THE SCREEN (1.4 window, package 4A; fix round 1, F1).
-- The one calm way into the window: the Retold logo (Media\logo, the
-- author's ruling of 19 Dec: the painted brown book is retired) floating on
-- the screen, or its twin on the minimap's edge (our own button or
-- LibDBIcon's). Over it only a small still mark while a run records (the
-- old red recording seal) or is paused (the same seal in amber). Pass 1
-- (the author, 19 Dec): no unread count on any of the three buttons, the
-- counts live inside the window only (its tabs and its desk); never a pulse, and only a recording run switches it, never a
-- solo moment. It steps aside while the window or the away view is open,
-- and fades in a fight. Plain click: the window (where "The book button opens"
-- says); Shift-click: My Journey at the zone you stand in, else the newest
-- unread adventure; right-click: the short menu (RetoldIconMenu); drag:
-- move it. No glow and no pulsing dot: the hover is the picture laid over
-- itself, warmed. Nothing here is a protected call, so it all works in
-- combat.
-- Self-check: "launcher" (mode, picture "logo", size in pixels, point,
-- default place, "seal none" always, record mark),
-- "launcher hidden" (each hide and return with its reason), "launcher
-- click" (which click, which door answered).
-- =========================================================
local L = { why = {} }
UI.launcher = L
local T = (UI.ROOM_THEME and UI.ROOM_THEME.launcher) or { point = "BOTTOM", x = -420, y = 150, size = 40, pip = 16, pipFont = 12, mark = 12, hover = 0.35, combat = 0.35, fade = 0.25 }
L.THEME = T
local LOGO = "Interface\\AddOns\\Retold\\Media\\logo"

local function Dormant() return ns.Dormant and ns.Dormant() and true or false end

-- =========================================================
-- What the button shows
-- =========================================================
-- "idle" | "rec" | "paused": the same test the recording seal always made
-- (a run that records now, or one that is paused; a solo moment is no run)
function L.State()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if not run then return "idle" end
    return run.paused and "paused" or "rec"
end
L.LOGO = LOGO
-- the small still mark of a state: the old recording seal, red while a run
-- records, amber while it is paused; none when nothing records
L.MARK = {
    file = (UI.ROOM_THEME and UI.ROOM_THEME.seal) or "Interface\\AddOns\\Retold\\Media\\Book\\seal.png",
    rec = { 0.92, 0.14, 0.12, 1 },
    paused = { 1, 0.72, 0.30, 1 },
}

-- The picture of the button: the Retold logo in every state. Returns "logo".
function L.Picture(tex)
    if tex then
        tex:SetTexture(LOGO)
        if tex.SetTexCoord then tex:SetTexCoord(0, 1, 0, 1) end
        tex:Show()
    end
    return "logo"
end

-- The minimap's picture (a file path, for LibDBIcon): the logo
function L.PicturePath() return LOGO end

-- The still mark of a state on a texture (hidden while nothing records)
function L.Mark(tex, state)
    if not tex then return "none" end
    local c = L.MARK[state]
    if not c then tex:Hide() return "none" end
    tex:SetTexture(L.MARK.file)
    tex:SetVertexColor(c[1], c[2], c[3], c[4])
    tex:SetAlpha(1)
    tex:Show()
    return state
end

-- A record mark over any button (the floating one, our own minimap
-- button, LibDBIcon's), on the lower right. Made once per button. (Pass 1:
-- the count seal of the upper right corner is gone.)
function L.Dress(btn, inset)
    if not btn or btn.rtDressed then return btn and btn.rtDressed end
    inset = inset or 3
    local d = {}
    local markHolder = CreateFrame("Frame", nil, btn)
    markHolder:SetSize(T.mark or 12, T.mark or 12)
    markHolder:SetPoint("CENTER", btn, "BOTTOMRIGHT", -inset, inset)
    pcall(markHolder.SetFrameLevel, markHolder, (btn.GetFrameLevel and btn:GetFrameLevel() or 0) + 3)
    d.mark = markHolder:CreateTexture(nil, "OVERLAY")
    d.mark:SetAllPoints(markHolder)
    d.mark:Hide()
    btn.rtDressed = d
    return d
end

-- (Pass 1) No button outside the window carries a count: "none" always,
-- and a seal some older build left on a button is put away
function L.DrawSeal(d)
    if d and d.pip then d.pip:Hide() end
    return "none"
end

-- The count on the seal: what the rail's seals count, all together
function L.Unread()
    if type(ns.UnreadCounts) ~= "function" then return 0 end
    local ok, c = pcall(ns.UnreadCounts)
    if not (ok and type(c) == "table") then return 0 end
    local n = tonumber(c.total) or ((tonumber(c.journey) or 0) + (tonumber(c.adventures) or 0) + (tonumber(c.companions) or 0))
    return math.max(0, math.floor(n))
end

-- 1 to 9, then "9+"; nil at 0 (the rail's own wording)
function L.PipText(n)
    n = tonumber(n) or 0
    if n <= 0 then return nil end
    if n > 9 then return "9+" end
    return tostring(math.floor(n))
end

-- =========================================================
-- The ways in (the button's clicks, the open key, the menu, /retold now)
-- =========================================================
-- My Journey at the zone you stand in. false, "off" | "none" | "dormant"
-- says why not (then nothing opens).
function UI.OpenJourneyHere()
    if Dormant() then return false, "dormant" end
    if ns.Get("soloVolumes") == false then return false, "off" end
    if not (ns.ActiveVolume and ns.ActiveVolume()) then return false, "none" end
    if L.Jump("journey") then return true end
    return false, "none"
end

-- The doors of the places (through the rail's own tab when the rail is
-- built, so whatever stood in front steps aside as for a tab click)
local DOORS = {
    study = function() return UI.study and UI.study.Show and UI.study.Show() end,
    journey = function()
        local J = UI.journey
        if not (J and J.Open) then return false end
        return J.Open() and true or false
    end,
    adventures = function() return UI.OpenAdventuresPlace and UI.OpenAdventuresPlace() end,
    companions = function() return UI.OpenCompanionsPlace and UI.OpenCompanionsPlace() end,
    options = function() return UI.OpenOptionsPlace and UI.OpenOptionsPlace() end,
}
L.DOORS = DOORS

-- Opens a place; true when something opened
function L.Jump(key)
    local d = DOORS[key]
    if not d then return false end
    local R = UI.rail
    local tab = R and R.byKey and R.byKey[key]
    if key ~= "study" and tab and tab.def and tab.def.open then
        local ok, err = pcall(tab.def.open)
        if ok then
            if UI.waysIn then UI.waysIn.Landed("book button " .. key, key .. " (its tab)") end
            return true
        end
        ns.Debug("error", "book button " .. key .. ": " .. tostring(err))
    end
    local ok, shown = pcall(d)
    if ok and shown then
        if UI.waysIn then UI.waysIn.Landed("book button " .. key, key) end
        return true
    end
    if not ok then ns.Debug("error", "book button " .. key .. ": " .. tostring(shown)) end
    return false
end

-- The open key, and the book button's plain click, when the window is
-- shut: where Options > General > "The book button opens" says. true when
-- it opened something (false: the plain window opens).
function UI.OpenFirstView()
    if Dormant() then return false end
    local where = ns.Get("openTo")
    if where == "JOURNEY" or where == "VOLUME" then
        L.lastDoor = "journey"
        return L.Jump("journey")
    elseif where == "ADVENTURES" or where == "LIBRARY" then
        L.lastDoor = "adventures"
        return L.Jump("adventures")
    end
    L.lastDoor = "study"
    if UI.study and UI.study.Show then
        local ok, shown = pcall(UI.study.Show)
        return ok and shown == true
    end
    return false
end

-- the newest adventure of this character nobody has read yet (never a
-- gift, the example or a solo volume's book)
function L.NewestUnread()
    for _, st in ipairs(ns.NewTales and ns.NewTales() or {}) do
        if type(st) == "table" and st.volumeId == nil and not st.isSimulated then return st end
    end
    return nil
end

-- Shift-click: My Journey at the zone you stand in; with no volume yet the
-- newest unread adventure. Returns the door that answered, or nil.
function L.ShiftClick()
    if Dormant() then return nil end
    if ns.Get("soloVolumes") ~= false and ns.ActiveVolume and ns.ActiveVolume() then
        if L.Jump("journey") then return "journey" end
    end
    local st = L.NewestUnread()
    if st and UI.OpenChronicle then
        local ok, shown = pcall(UI.OpenChronicle, st.id)
        if ok then
            if ns.MarkTaleRead then ns.MarkTaleRead(st.id) end
            return "adventure"
        end
        ns.Debug("error", "book button unread: " .. tostring(shown))
    end
    return nil
end

local function Clicked(how, door)
    local line = how .. ": " .. tostring(door)
    L.lastClick = line
    ns.Debug("ui", "launcher click " .. line)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("launcher click", line) end
end

-- One click helper for the floating book button, the minimap button and
-- the LibDBIcon button
function UI.BookButtonClick(button, anchor)
    if button == "RightButton" then
        UI.ToggleIconMenu(anchor)
        Clicked("right", "menu")
        return
    end
    if IsShiftKeyDown and IsShiftKeyDown() then
        local door = L.ShiftClick()
        if door then Clicked("shift", door) return end
    end
    local wasOpen = UI.frame and UI.frame:IsShown()
    L.lastDoor = nil
    Retold_Toggle()
    local how = (IsShiftKeyDown and IsShiftKeyDown()) and "shift (plain)" or "plain"
    Clicked(how, wasOpen and "close" or (L.lastDoor or "window"))
end

-- The one hint on the buttons' tooltips: only while there is a volume to go to
function UI.VolumeHint()
    if Dormant() then return nil end
    if ns.Get("soloVolumes") == false then return nil end
    if not (ns.ActiveVolume and ns.ActiveVolume()) then return nil end
    return "Shift-click: My Journey"
end

-- The line of the menu's top item
function UI.VolumeMenuLabel()
    local vol = ns.ActiveVolume and ns.ActiveVolume()
    if not vol then return nil end
    local place = vol.mode == "endgame" and "this month" or tostring(vol.place or "this zone")
    if #place > 22 then place = place:sub(1, 20):gsub("%s+$", "") .. "..." end
    return "My Journey: " .. place
end

-- =========================================================
-- The floating book
-- =========================================================
local miniBtn = CreateFrame("Button", "RetoldBookButton", UIParent)
miniBtn:SetSize(T.size, T.size)
miniBtn:SetFrameStrata("MEDIUM")
miniBtn:SetMovable(true)
miniBtn:EnableMouse(true)
miniBtn:RegisterForDrag("LeftButton")
miniBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
miniBtn:SetClampedToScreen(true)
ns.WatchFrame(miniBtn, "RP button")   -- (the self-check says it really showed)
UI.miniBtn = miniBtn
L.button = miniBtn

-- the Retold logo, and the hover: the same picture over itself, warmed
-- (never a glow)
L.book = miniBtn:CreateTexture(nil, "ARTWORK")
L.book:SetAllPoints(miniBtn)
L.warm = miniBtn:CreateTexture(nil, "HIGHLIGHT")
L.warm:SetAllPoints(miniBtn)
L.warm:SetTexture(LOGO)
L.warm:SetBlendMode("ADD")
L.warm:SetAlpha(T.hover)
L.Picture(L.book)
L.key, L.level = "logo", "logo"

-- the record mark on the lower right (no count seal: Pass 1)
L.dress = L.Dress(miniBtn, 3)

-- (every button outside the window: no count, "none")
function L.DrawPip()
    L.pipText = L.DrawSeal(L.dress)
    if L.mmDress then L.DrawSeal(L.mmDress) end
    if L.dbDress then L.DrawSeal(L.dbDress) end
    return L.pipText
end

function L.Paint(force)
    local state = L.State()
    if state == L.state and not force then return state end
    L.state = state
    L.Picture(L.book)
    L.key, L.level = "logo", "logo"
    L.markState = L.Mark(L.dress.mark, state)
    if L.PaintMinimap then L.PaintMinimap(state) end
    if miniBtn:IsShown() then L.Log("picture") end
    return state
end

-- 1.1.1: the buttons' recording looks are kept by small clocks that run
-- only while a run is live: with no run each one draws the idle look once
-- and sleeps; a run that starts, goes on or comes back wakes them all.
-- fn(run, elapsed) draws; run is nil for the idle look.
UI.recTickers = {}
function UI.RecTicker(parent, fn)
    local t = CreateFrame("Frame", nil, parent)
    t:SetScript("OnUpdate", function(self, elapsed)
        local run = ns.GetActiveAdventure()
        fn(run, elapsed or 0)
        if not run then self:Hide() end
    end)
    UI.recTickers[#UI.recTickers + 1] = t
    return t
end
function UI.WakeRecTickers()
    for _, t in ipairs(UI.recTickers) do t:Show() end
end
function UI.RecTickersOn()
    local n = 0
    for _, t in ipairs(UI.recTickers) do if t:IsShown() then n = n + 1 end end
    return n
end
ns.OnRun("started", UI.WakeRecTickers)
ns.OnRun("resumed", UI.WakeRecTickers)
ns.OnRun("restore", function(_, goesOn) if goesOn then UI.WakeRecTickers() end end)
ns.Listen("runChanged", function() UI.WakeRecTickers() L.Paint() end)
UI.RecTicker(miniBtn, function() L.Paint() end)
function UI.RefreshRecordIcon() L.Paint(true) end

-- ---- where it stands ----
-- Dragged once: where you dropped it (RetoldDB.buttonPos). Never dragged:
-- the one default place of the room theme.
function L.Place()
    local p = RetoldDB and RetoldDB.buttonPos
    miniBtn:ClearAllPoints()
    if type(p) == "table" and p[1] then
        miniBtn:SetPoint(p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
        L.default = false
    else
        miniBtn:SetPoint(T.point, UIParent, T.point, T.x, T.y)
        L.default = true
    end
end
function L.ResetPosition()
    if RetoldDB then RetoldDB.buttonPos = nil end
    L.Place()
    ns.Debug("ui", "book button: back to its default place")
    if miniBtn:IsShown() then L.Log("reset") end
end
L.Place()
miniBtn:SetScript("OnDragStart", miniBtn.StartMoving)
miniBtn:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint(1)
    if point and RetoldDB then
        RetoldDB.buttonPos = { point, relPoint or point, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) }
        L.default = false
    end
    L.Log("moved")
end)

-- ---- what the game really drew (self-check) ----
function L.Line()
    local float = ns.Get("iconMode") == "FLOAT"
    local w, h, es = 0, 0, 1
    pcall(function()
        w, h = tonumber(miniBtn:GetWidth()) or 0, tonumber(miniBtn:GetHeight()) or 0
        es = tonumber(miniBtn:GetEffectiveScale()) or 1
    end)
    local point, _, rel, x, y = nil, nil, nil, 0, 0
    pcall(function() point, _, rel, x, y = miniBtn:GetPoint(1) end)
    -- (the picture the game really holds: the logo's file, read back)
    local file = L.book.GetTexture and L.book:GetTexture()
    local isLogo = type(file) == "string" and file:lower():find("media\\logo", 1, true) ~= nil
    local markShown = L.dress.mark:IsShown() and tostring(L.markState or "?") or "none"
    return string.format("%s, picture %s%s, %dx%d units = %dx%d px, %s to %s %d,%d, %s, seal %s (%s), record mark %s",
        float and "float" or "minimap", tostring(L.key or "-"), (type(file) == "string" and not isLogo) and (" (texture " .. file .. ")") or "",
        math.floor(w + 0.5), math.floor(h + 0.5), math.floor(w * es + 0.5), math.floor(h * es + 0.5),
        tostring(point), tostring(rel), math.floor((tonumber(x) or 0) + 0.5), math.floor((tonumber(y) or 0) + 0.5),
        L.default and "default place" or "dragged place", tostring(L.SealShown()),
        "no count outside the window", markShown)
end
-- "none", or what wrongly shows a count on a button outside the window
function L.SealShown()
    for _, d in ipairs({ L.dress, L.mmDress, L.dbDress }) do
        if type(d) == "table" and d.pip and d.pip.IsShown and d.pip:IsShown() then return "SHOWN" end
    end
    return "none"
end
function L.Log(why)
    local line = L.Line()
    if line == L.loggedLine then return line end
    L.loggedLine = line
    ns.Debug("ui", "launcher (" .. tostring(why) .. "): " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("launcher", line) end
    return line
end

-- ---- stepping aside ----
-- Hidden while any reason stands (the window is open, the away view is
-- open, you hid it with /retold btn); in the minimap mode it is never shown.
local function Hidden(why, on, quiet)
    on = on and true or nil
    if L.why[why] == on then return end
    L.why[why] = on
    if not quiet then
        local line = (on and "hide: " or "back: ") .. why
        ns.Debug("ui", "launcher " .. line)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("launcher hidden", line) end
    end
    L.Sync()
end
L.Hidden = Hidden

function L.Wanted()
    if ns.Get("iconMode") ~= "FLOAT" and Minimap ~= nil then return false end
    return next(L.why) == nil
end
function L.Sync()
    local want = L.Wanted()
    if want then
        if not miniBtn:IsShown() then
            miniBtn:Show()
            L.Paint(true)
            L.DrawPip()
            if C_Timer and C_Timer.After then
                C_Timer.After(0.5, function() if miniBtn:IsShown() then L.Log("shown") end end)
            else
                L.Log("shown")
            end
        end
    elseif miniBtn:IsShown() then
        miniBtn:Hide()
    end
    return want
end

-- /retold btn: shows or hides whichever button you chose
function L.ToggleShown()
    if ns.Get("iconMode") ~= "FLOAT" and UI.minimapBtn then
        local b = UI.minimapBtn
        if b:IsShown() then b:Hide() else b:Show() end
        return
    end
    Hidden("you", not L.why.you)
end

if UI.frame then
    UI.frame:HookScript("OnShow", function() Hidden("window", true) end)
    UI.frame:HookScript("OnHide", function() Hidden("window", false) end)
end
ns.Listen("away", function(what)
    if what == "open" then Hidden("away", true)
    elseif what == "close" then Hidden("away", false) end
end)

-- ---- a fight: it fades to a ghost of itself (alpha only) ----
do
    local ag = miniBtn.CreateAnimationGroup and miniBtn:CreateAnimationGroup()
    local fade = ag and ag.CreateAnimation and ag:CreateAnimation("Alpha")
    if ag and fade then
        ns.WatchAnim(ag, "book button fade")
        ag:SetScript("OnFinished", function() miniBtn:SetAlpha(L.alphaTo or 1) end)
        L.fadeAnim, L.fade = ag, fade
    end
end
function L.SetFaded(on, why)
    local to = on and T.combat or 1
    if L.alphaTo == to then return end
    L.alphaTo = to
    local from = miniBtn:GetAlpha() or 1
    local motion = UI.roomMotion and UI.roomMotion.On and UI.roomMotion.On()
    if L.fadeAnim and L.fadeAnim.IsPlaying and L.fadeAnim:IsPlaying() then L.fadeAnim:Stop() end
    if motion and L.fadeAnim and miniBtn:IsShown() then
        L.fade:SetFromAlpha(from)
        L.fade:SetToAlpha(to)
        L.fade:SetDuration(T.fade)
        miniBtn:SetAlpha(from)
        L.fadeAnim:Play()
        miniBtn:SetAlpha(to)   -- (kept when the fade ends or is cut short)
    else
        miniBtn:SetAlpha(to)
    end
    local line = (on and "fade: " or "back: ") .. tostring(why or "combat")
    ns.Debug("ui", "launcher " .. line .. string.format(" (alpha %.2f)", to))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("launcher hidden", line) end
end
ns.On("PLAYER_REGEN_DISABLED", function() L.SetFaded(true, "combat") end)
ns.On("PLAYER_REGEN_ENABLED", function() L.SetFaded(false, "combat") end)

-- ---- the line is written again when what the rail counts changes ----
for _, sig in ipairs({ "volumeSeen", "shelfChanged", "lettersChanged", "runChanged", "volumeOpened" }) do
    ns.Listen(sig, function()
        if miniBtn:IsShown() then
            L.DrawPip()
            L.Log("pip")
        end
    end)
end

-- ---- the tooltip: its name, a recording line, the one hint ----
miniBtn:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    local anchor = (UI.tip and UI.tip.GameAnchor) and UI.tip.GameAnchor(self) or "ANCHOR_BOTTOMLEFT"
    GameTooltip:SetOwner(self, anchor)
    if GameTooltip.SetClampedToScreen then pcall(GameTooltip.SetClampedToScreen, GameTooltip, true) end
    GameTooltip:SetText("|cffffd100Retold|r", 1, 1, 1)
    local run = ns.GetActiveAdventure()
    if run and run.paused then
        GameTooltip:AddLine("|cffffb74dRecording paused:|r " .. (run.title or "Adventure"), 1, 1, 1)
    elseif run then
        GameTooltip:AddLine("|cffff5252Recording:|r " .. (run.title or "Adventure"), 1, 1, 1)
    end
    local hint = UI.VolumeHint()
    if hint then GameTooltip:AddLine(hint, 0.82, 0.82, 0.82) end
    GameTooltip:Show()
end)
miniBtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
miniBtn:SetScript("OnClick", function(_, button) UI.BookButtonClick(button) end)
if UI.tale and UI.tale.WatchClick then UI.tale.WatchClick(miniBtn, "book button") end

-- =========================================================
-- The menu (RetoldIconMenu): My Journey, the places, the recording lines
-- only while they apply, Options, Feedback, and where the button sits. A
-- plain frame, so it opens in combat too.
-- =========================================================
do
    local menu = CreateFrame("Frame", "RetoldIconMenu", UIParent, UI.BACKDROP)
    ns.WatchFrame(menu, "RP button menu")
    menu:SetSize(178, 10)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:Hide()
    -- the book's paper under dark ink, like every other menu, with brass
    -- corners and a gilt title
    UI.ApplyStoryTomeLook(menu)
    do
        for _, c in ipairs({ { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }) do
            local t = menu:CreateTexture(nil, "OVERLAY", nil, 7)
            t:SetTexture(UI.ART .. "corner.png")
            t:SetSize(16, 16)
            t:SetPoint(c[1], 0, 0)
            t:SetTexCoord(c[2], c[3], c[4], c[5])
        end
        local title = UI.BookText(menu, "OVERLAY", "body", 12)
        title:SetPoint("TOP", 0, -8)
        UI.BookFont(title, "label", 13)
        title:SetText("|cffffd100Retold|r")
        menu.title = title
    end
    UI.iconMenu = menu

    local function Running() return ns.GetActiveAdventure() end
    local items = {
        -- the volume you are writing now, first (only while there is one)
        { key = "volume", show = function() return UI.VolumeMenuLabel() ~= nil and ns.Get("soloVolumes") ~= false and not Dormant() end,
          fn = function() UI.OpenJourneyHere() end },
        { key = "study", label = "Study", fn = function() L.Jump("study") end },
        { key = "adventures", label = "Library", fn = function() L.Jump("adventures") end },
        { key = "companions", label = "Companions", fn = function() L.Jump("companions") end },
        { key = "run", fn = function() Retold_ToggleRun() end },
        { key = "pause", show = function() return Running() ~= nil end,
          fn = function() Retold_ToggleRunPause() end },
        { key = "mark", label = "Mark this moment", show = function()
              local run = Running()
              return run ~= nil and not run.paused
          end, fn = function() Retold_MarkMoment() end },
        { key = "quill", label = "Show the mark quill", show = function()
              local run = Running()
              return run ~= nil and not run.paused and ns.Get("markQuill") == false
          end, fn = function() ns.Set("markQuill", true) end },
        { key = "options", label = "Options", fn = function() L.Jump("options") end },
        { key = "feedback", label = "Feedback / bug report", fn = function() UI.OpenFeedback() end },
        -- minimap or floating, also from here (Options > General too)
        { key = "mode", fn = function()
            local float = ns.Get("iconMode") ~= "FLOAT"
            ns.Set("iconMode", float and "FLOAT" or "MINIMAP")
            if float then
                print("|cffffd100Retold|r |cff9aa5b4The book button floats now: drag it anywhere, it stays there. (A minimap button collector may keep its copy until you restart the game.)|r")
            end
        end },
    }
    for _, it in ipairs(items) do
        local b = UI.CreateSleekButton(menu, 158, 20, it.label or "", it.key == "run" and "good" or "line")
        b:SetScript("OnClick", function()
            menu:Hide()
            local ok, err = pcall(it.fn)
            if not ok then ns.Debug("error", "book button menu " .. it.key .. ": " .. tostring(err)) end
            if ns.SelfCheckSeen then ns.SelfCheckSeen("launcher click", "menu: " .. it.key) end
        end)
        it.btn = b
    end
    UI.iconMenuItems = items

    local function Refresh()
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
        local run = Running()
        local byKey = {}
        for _, it in ipairs(items) do byKey[it.key] = it end
        if byKey.volume.btn:IsShown() then byKey.volume.btn:SetText(UI.VolumeMenuLabel() or "My Journey") end
        local runBtn = byKey.run.btn
        runBtn.accentStyle = run and "danger" or "good"
        runBtn.ApplyNormalLook()
        runBtn:SetText(run and "End adventure" or "Chronicle a new adventure")
        byKey.pause.btn:SetText((run and run.paused) and "Resume" or "Pause")
        byKey.mode.btn:SetText(ns.Get("iconMode") == "FLOAT" and "Put button on minimap" or "Float the book button")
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

-- =========================================================
-- The twin on the minimap's edge (the default). Drag it around the
-- minimap; Options > General > Book button switches between it and the
-- floating book. Same clicks, same menu, the same three pictures.
-- =========================================================
do
    -- Made only when it is shown: with the floating button chosen there is
    -- no minimap button at all, so a minimap button collector can't take it
    local mm, mmIcon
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
        mmIcon = mm:CreateTexture(nil, "ARTWORK")
        mmIcon:SetSize(20, 20)
        mmIcon:SetPoint("TOPLEFT", 7, -5)
        mmIcon:SetTexture(LOGO)
        local border = mm:CreateTexture(nil, "OVERLAY")
        border:SetSize(53, 53)
        border:SetPoint("TOPLEFT")
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        UI.minimapBtn = mm
        -- the same seal and record mark as the floating button
        L.mmDress = L.Dress(mm, 7)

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
            UI.BookButtonClick(button, self)
        end)
        mm:SetScript("OnEnter", function(self)
            local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
            local state = run and (run.paused and "|cffffb74dRecording paused|r" or "|cffff5252Recording|r") or nil
            local hint = UI.VolumeHint()
            if state and hint then
                UI.Tooltip(self, "|cffffd100Retold|r", state, hint)
            elseif state or hint then
                UI.Tooltip(self, "|cffffd100Retold|r", state or hint)
            else
                UI.Tooltip(self, "|cffffd100Retold|r")
            end
        end)
        mm:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        UI.RecTicker(mm, function() L.PaintMinimap(L.State()) end)
        UI.PlaceMinimapButton = Place
    end

    -- 1.0 (O4): registered the standard way, so minimap addons can gather
    -- or fade it. With LibDataBroker and LibDBIcon loaded by another addon
    -- the button on the minimap is LibDBIcon's, with the same clicks and
    -- tooltip, and its icon follows the same three pictures (a data
    -- object's icon can be changed; LibDBIcon redraws it).
    local NAME = "Retold"
    local dbIcon, dbIconBtn, ldbObj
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

    -- the minimap's look (our own button and LibDBIcon's): the logo in every
    -- state, the record mark of the state over it, the same seal
    local mmState
    function L.PaintMinimap(state)
        if state == mmState then return end
        mmState = state
        if mmIcon then L.mmLevel = L.Picture(mmIcon) end
        if ldbObj and ldbObj.icon ~= LOGO then ldbObj.icon = LOGO end
        local marks = {}
        if L.mmDress then marks[#marks + 1] = "own " .. L.Mark(L.mmDress.mark, state) end
        if L.dbDress then marks[#marks + 1] = "LibDBIcon " .. L.Mark(L.dbDress.mark, state) end
        if L.mmDress then L.DrawSeal(L.mmDress) end
        if L.dbDress then L.DrawSeal(L.dbDress) end
        if ns.SelfCheckNote then
            ns.SelfCheckNote("launcher minimap", string.format("picture logo%s, seal %s, record mark %s",
                ldbObj and " (LibDBIcon)" or "", L.SealShown(),
                #marks > 0 and table.concat(marks, ", ") or state))
        end
    end

    local function Launcher()
        if not LibStub then return end
        local okL, ldb = pcall(LibStub, "LibDataBroker-1.1", true)
        if not (okL and ldb and ldb.NewDataObject) then return end
        local obj = ldb.GetDataObjectByName and ldb:GetDataObjectByName(NAME)
        if not obj then
            obj = ldb:NewDataObject(NAME, {
                type = "launcher", label = "Retold", text = "Retold",
                icon = L.PicturePath(),
                OnClick = function(frame, button)
                    UI.BookButtonClick(button, frame)
                end,
                OnTooltipShow = function(tt)
                    if not (tt and tt.AddLine) then return end
                    tt:AddLine("|cffffd100Retold|r")
                    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
                    if run then tt:AddLine(run.paused and "|cffffb74dRecording paused|r" or "|cffff5252Recording|r") end
                    local hint = UI.VolumeHint()
                    if hint then tt:AddLine(hint, 0.82, 0.82, 0.82) end
                end,
            })
        end
        if not obj then return end
        ldbObj = obj
        mmState = nil
        local okI, icon = pcall(LibStub, "LibDBIcon-1.0", true)
        if not (okI and icon and icon.Register) then return end
        if not (icon.IsRegistered and icon:IsRegistered(NAME)) then
            if not pcall(icon.Register, icon, NAME, obj, POS) then return end
        end
        dbIcon = icon
        dbIconBtn = icon.GetMinimapButton and icon:GetMinimapButton(NAME) or nil
        if dbIconBtn and not dbIconBtn.rpcTicker then
            dbIconBtn.rpcTicker = UI.RecTicker(dbIconBtn, function() L.PaintMinimap(L.State()) end)
            L.dbDress = L.Dress(dbIconBtn, 7)
            ns.WatchFrame(dbIconBtn, "minimap button (LibDBIcon)")
        end
        L.PaintMinimap(L.State())
        ns.Debug("ui", "minimap button: registered with LibDBIcon")
    end
    UI.MinimapLauncher = Launcher

    -- Shows the button the player chose (Options > General > Book button,
    -- or the button's right-click menu)
    function UI.ApplyIconMode()
        local onMinimap = ns.Get("iconMode") ~= "FLOAT" and Minimap ~= nil
        if dbIcon then
            if mm then mm:Hide() end
            if onMinimap then pcall(dbIcon.Show, dbIcon, NAME) else pcall(dbIcon.Hide, dbIcon, NAME) end
        elseif onMinimap then
            if not mm then MakeMinimapButton() end
            UI.PlaceMinimapButton()
            mm:Show()
            mmState = nil
            L.PaintMinimap(L.State())
        elseif mm then
            mm:Hide()
        end
        if not onMinimap then L.Place() end
        L.Sync()
        if not onMinimap then L.Log("mode") elseif ns.SelfCheckNote then ns.SelfCheckNote("launcher", "minimap" .. (dbIcon and " (LibDBIcon)" or "") .. ", pip " .. tostring(L.DrawPip())) end
    end
    ns.On("PLAYER_LOGIN", function()
        pcall(Launcher)
        L.Paint(true)
        UI.ApplyIconMode()
    end)
    ns.Listen("setting", function(key) if key == "iconMode" then UI.ApplyIconMode() end end)
end
miniBtn:Hide()
