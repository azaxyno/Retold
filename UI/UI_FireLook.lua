local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- READING BY THE FIRE, YOUR WAY (1.0, A20). Four settings in ns.SETTINGS
-- change how reading by the fire looks (UI_Away.lua reads them):
--   fireWords    the words' size, a share of the first look (75-140)
--   fireLetters  the letters: the book's, old print, or the game's own
--   fireGlow     the soft glow over the room (0 = none, 200 = dreamy)
--   fireShade    the dark mist behind the words (clear to deep)
-- Untouched, it looks exactly as before. "Back to how it was" puts all
-- four back at once. Nothing here asks a question; Escape just closes.
--
-- The same controls stand in two places: on the Options page "Reading by
-- the fire", and on a small sheet over the view itself (its "Change the
-- look" link, or See it on the Options page), so every change shows at
-- once behind the sheet.
--   UI.fireLook.Build(parent)  the controls; returns a frame with :Refresh()
--   UI.fireLook.Float()        the sheet over the view (opens the example
--                              view when none is up)
-- =========================================================
local FK = { built = {} }
UI.fireLook = FK

FK.KEYS = { "fireWords", "fireLetters", "fireGlow", "fireShade" }
local LETTERS = { { "BOOK", "Book" }, { "OLDPRINT", "Old print" }, { "GAME", "The game's" } }
local SLIDERS = {
    fireWords = { label = "Words", low = "smaller", high = "larger",
        tip = "How large the words of the story are as they drift across the room." },
    fireGlow = { label = "Glow", low = "none", high = "dreamy",
        tip = "The soft glow laid over the room, the fire, the candles and your character." },
    fireShade = { label = "Shade behind the words", low = "clear", high = "deep",
        tip = "The dark mist the words float on, so they read against the room." },
}
local ROW_H, LABEL_W, RAIL_W = 34, 128, 170
local STEP = 5

function FK.Untouched()
    for _, key in ipairs(FK.KEYS) do
        if ns.Get(key) ~= ns.SETTING[key].default then return false end
    end
    return true
end

function FK.Reset()
    for _, key in ipairs(FK.KEYS) do ns.Set(key, ns.SETTING[key].default) end
    ns.Debug("ui", "reading by the fire: back to how it was")
end

-- the words beside a slider: "as now" while untouched, else its share
local function Said(key)
    local v, d = tonumber(ns.Get(key)) or 100, ns.SETTING[key].default
    if v == d then return "as now" end
    return string.format("%d%%", math.floor(v * 100 / math.max(1, d) + 0.5))
end

-- A slider of ink with a red wax seal for its knob (drawn here, so it
-- needs no template the client may not have)
local function Slider(box, key, y)
    local d, look = ns.SETTING[key], SLIDERS[key]
    local name = UI.Label(box, look.label, "body")
    name:SetPoint("TOPLEFT", 0, y - 2)
    name:SetWidth(LABEL_W - 6)
    local s = CreateFrame("Button", nil, box)
    s:SetSize(RAIL_W, 18)
    s:SetPoint("TOPLEFT", LABEL_W, y)
    s:RegisterForClicks("LeftButtonUp")
    s.rail = s:CreateTexture(nil, "ARTWORK")
    s.rail:SetTexture(UI.SOLID_TEX)
    s.rail:SetVertexColor(0.42, 0.27, 0.13, 0.85)
    s.rail:SetHeight(2)
    s.rail:SetPoint("LEFT", 0, 0)
    s.rail:SetPoint("RIGHT", 0, 0)
    s.knob = s:CreateTexture(nil, "OVERLAY")
    s.knob:SetTexture(UI.ROOM_THEME and UI.ROOM_THEME.seal or UI.SOLID_TEX)
    s.knob:SetSize(16, 16)
    local low = UI.Label(box, UI.SheetInk(look.low, "muted"), "body")
    low:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -1)
    local high = UI.Label(box, UI.SheetInk(look.high, "muted"), "body")
    high:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", 0, -1)
    local now = UI.Label(box, "", "body")
    now:SetPoint("LEFT", s, "RIGHT", 10, 0)
    s.findLabel, s.findTip = look.label, look.tip
    s:SetScript("OnEnter", function(self) UI.Tooltip(self, "|cffffd100" .. look.label .. "|r") end)
    s:SetScript("OnLeave", UI.HideTooltip)
    local function Show()
        local v = tonumber(ns.Get(key)) or d.default
        local u = (v - d.min) / math.max(1, d.max - d.min)
        s.knob:ClearAllPoints()
        s.knob:SetPoint("CENTER", s, "LEFT", u * RAIL_W, 0)
        now:SetText(UI.SheetInk(Said(key), "muted"))
    end
    local function FromCursor()
        if not GetCursorPosition then return end
        local cx = GetCursorPosition()
        local left, scale = s:GetLeft(), s:GetEffectiveScale() or 1
        if type(cx) ~= "number" or type(left) ~= "number" then return end
        local u = math.max(0, math.min(1, (cx / scale - left) / RAIL_W))
        local v = d.min + u * (d.max - d.min)
        v = math.floor(v / STEP + 0.5) * STEP
        if v ~= ns.Get(key) then ns.Set(key, v) end
        Show()
    end
    s:SetScript("OnMouseDown", function(self)
        self.dragging = true
        FromCursor()
        self:SetScript("OnUpdate", function(me) if me.dragging then FromCursor() end end)
    end)
    s:SetScript("OnMouseUp", function(self)
        self.dragging = false
        self:SetScript("OnUpdate", nil)
    end)
    -- the wheel steps it too
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(_, delta)
        ns.Set(key, (tonumber(ns.Get(key)) or d.default) + (delta > 0 and STEP or -STEP))
        Show()
    end)
    return Show
end

-- The letters: three small buttons, the chosen one in red ink
local function Letters(box, y)
    local name = UI.Label(box, "Letters", "body")
    name:SetPoint("TOPLEFT", 0, y - 4)
    local btns = {}
    local x = LABEL_W
    for i, c in ipairs(LETTERS) do
        local b = UI.CreateSleekButton(box, 74, 22, c[2], "line")
        b:SetPoint("TOPLEFT", x, y)
        x = x + 80
        b.findLabel = "Letters: " .. c[2]
        b.findTip = "The letters the story is written in while you read by the fire."
        b:SetScript("OnClick", function()
            ns.Set("fireLetters", c[1])
            for _, other in ipairs(btns) do other.Sync() end
        end)
        b.Sync = function()
            local on = ns.Get("fireLetters") == c[1]
            b:SetText(on and ("|cff9b1c1c" .. c[2] .. "|r") or c[2])
            if on then b:LockHighlight() else b:UnlockHighlight() end
        end
        btns[i] = b
    end
    return function() for _, b in ipairs(btns) do b.Sync() end end
end

-- The controls, on `parent` (a frame of the paper look). Returns the
-- frame; :Refresh() shows the saved values; its height is set.
function FK.Build(parent)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(LABEL_W + RAIL_W + 70, ROW_H * 4 + 28)
    local shows = {}
    shows[#shows + 1] = Slider(box, "fireWords", 0)
    shows[#shows + 1] = Letters(box, -ROW_H - 4)
    shows[#shows + 1] = Slider(box, "fireGlow", -ROW_H * 2 - 4)
    shows[#shows + 1] = Slider(box, "fireShade", -ROW_H * 3 - 4)
    local back = UI.CreateSleekButton(box, 150, 22, "Back to how it was", "line")
    back:SetPoint("TOPLEFT", 0, -ROW_H * 4 - 4)
    back.tipTitle = "|cffffd100Back to how it was|r"
    back.tipText = "Puts the words, the letters, the glow and the shade back as they first were."
    back.findLabel, back.findTip = "Back to how it was", back.tipText
    back:SetScript("OnClick", function() FK.Reset() box:Refresh() end)
    function box:Refresh()
        for _, fn in ipairs(shows) do fn() end
        if FK.Untouched() then back:Hide() else back:Show() end
    end
    FK.built[#FK.built + 1] = box
    box:Show()
    box:Refresh()
    return box
end

-- every copy of the controls follows a change made in the other
ns.Listen("setting", function(key)
    for _, k in ipairs(FK.KEYS) do
        if k == key then
            for _, box in ipairs(FK.built) do if box:IsVisible() then box:Refresh() end end
            return
        end
    end
end)

-- =========================================================
-- The sheet over the view
-- =========================================================
local sheet

-- the sheet's first place: top left of the stage, clear of the story column
function FK.PlaceSheet()
    if not sheet then return end
    local host = sheet:GetParent()
    local at = (UI.AWAY_THEME and UI.AWAY_THEME.sheet and UI.AWAY_THEME.sheet.at) or { 24, -84 }
    sheet:ClearAllPoints()
    sheet:SetPoint("TOPLEFT", host, "TOPLEFT", at[1], at[2])
end

-- after a drag: back inside the stage if it was let go partly outside
function FK.ClampSheet()
    local AW = UI.away
    local st = AW and AW.stage
    if not (sheet and st) then return end
    local sl, sr, stp, sb = st:GetLeft(), st:GetRight(), st:GetTop(), st:GetBottom()
    local l, t, w, h = sheet:GetLeft(), sheet:GetTop(), sheet:GetWidth(), sheet:GetHeight()
    if not (sl and sr and stp and sb and l and t) then return end
    local nl = math.max(sl, math.min(sr - w, l))
    local nt = math.max(sb + h, math.min(stp, t))
    if nl ~= l or nt ~= t then
        sheet:ClearAllPoints()
        sheet:SetPoint("TOPLEFT", st, "TOPLEFT", nl - sl, nt - stp)
    end
end

local function Sheet()
    if sheet then return sheet end
    local AW = UI.away
    -- (1.4.0: over the away stage, its own layer, never the main window)
    local host = (AW and AW.stage) or UI.frame
    sheet = CreateFrame("Frame", nil, host, UI.BACKDROP)
    sheet:SetFrameLevel((AW and AW.LEVELS and AW.LEVELS.sheet) or ((host:GetFrameLevel() or 40) + 20))
    sheet:SetSize(LABEL_W + RAIL_W + 110, ROW_H * 4 + 92)
    FK.PlaceSheet()
    sheet:EnableMouse(true)
    -- drag it anywhere that is not a control; it stays on the stage, and its
    -- place is not kept (each opening starts at the theme's place)
    UI.Movable(sheet, function() FK.ClampSheet() end)
    if sheet.SetClampedToScreen then sheet:SetClampedToScreen(true) end
    UI.Sheet(sheet)
    ns.WatchFrame(sheet, "reading by the fire, your way")
    sheet.title = UI.OnSheet(UI.BookText(sheet, "OVERLAY", "label", 18), nil, "LEFT")
    sheet.title:SetPoint("TOPLEFT", 20, -10)
    sheet.title:SetText(UI.SheetInk("Reading by the fire", "head"))
    sheet.sub = UI.OnSheet(UI.BookText(sheet, "OVERLAY", "body", 12), nil, "LEFT")
    sheet.sub:SetPoint("TOPLEFT", 20, -33)
    sheet.sub:SetText(UI.SheetInk("Changes show at once behind this page.", "muted"))
    sheet.box = FK.Build(sheet)
    sheet.box:SetPoint("TOPLEFT", 20, -54)
    sheet.foot = UI.OnSheet(UI.BookText(sheet, "OVERLAY", "body", 12), nil, "RIGHT")
    sheet.foot:SetPoint("BOTTOMRIGHT", -18, 10)
    sheet.foot:SetText(UI.SheetInk("Escape closes this page, your changes stay", "muted"))
    -- the small brass x (the window's own close picture, no sentence on hover)
    sheet.x = UI.CloseButton(sheet, 20)
    sheet.x.tipTitle = nil
    sheet.x:SetPoint("TOPRIGHT", sheet, "TOPRIGHT", -6, -6)
    sheet.x:SetScript("OnClick", function() FK.HideSheet("x") end)
    sheet:Hide()
    FK.sheet = sheet
    -- (it goes with the view)
    if AW and AW.scene then AW.scene:HookScript("OnHide", function() FK.HideSheet("view") end) end
    return sheet
end

function FK.Float()
    local AW = UI.away
    local up = AW and AW.scene and AW.scene:IsShown()
    if not up then
        if not (UI.AwayExample and UI.AwayExample()) then return false end
    end
    local f = Sheet()
    f.box:Refresh()
    FK.PlaceSheet()
    f:Show()
    FK.ProveSheet()
    ns.Debug("ui", "reading by the fire: the look sheet is open")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("fire look", "the sheet over the view") end
    return true
end

function FK.HideSheet(why)
    if not (sheet and sheet:IsShown()) then return end
    sheet:Hide()
    if ns.SelfCheckSeen then ns.SelfCheckSeen("fire look sheet", "closed by: " .. tostring(why or "view")) end
end

-- what the game shows: the sheet's rect on the stage and whether the story
-- column is clear of it
function FK.ProveSheet()
    local AW = UI.away
    local ok, line = pcall(function()
        local st = AW.stage
        local sl, stp = st:GetLeft() or 0, st:GetTop() or 0
        local x, y, w, h = (sheet:GetLeft() or 0) - sl, stp - (sheet:GetTop() or 0), sheet:GetWidth() or 0, sheet:GetHeight() or 0
        local r = UI.AWAY_THEME.words.rect
        local sw = st:GetWidth() or 1
        local clear = x + w <= r[1] * sw
        return string.format("%d,%d %dx%d on the stage, clear of the words %s", math.floor(x + 0.5), math.floor(y + 0.5),
            math.floor(w + 0.5), math.floor(h + 0.5), clear and "yes" or "NO")
    end)
    if ns.SelfCheckNote then ns.SelfCheckNote("fire look sheet", ok and line or ("could not read: " .. tostring(line))) end
end

-- =========================================================
-- Options > Chronicles & Recalls > Reading by the fire (1.1.1: a section
-- of that tab): whether it opens when you're away, the four controls, and
-- See it (the view, with the sheet over it)
-- =========================================================
do
    local O = UI.options
    -- (1.4: hidden while reading by the fire is put away, ns.AWAY_PAUSED)
    local sec = O.Section("BOOKS", 40, "FIRE", "Reading by the fire", { shown = function() return not ns.AWAY_PAUSED end })
    sec:Rows({
        { key = "awayReading", label = "Read by the fire when you're away",
          tip = "Off (default). On: when you have been away for two minutes, the screen dims warm and your own character rests by the fire in your study while your latest book's words drift by a few sentences at a time, chapter by chapter, and then go on to your older books. Any key, moving or a click closes it; a click on the small open book opens that story. It never opens in combat, in a dungeon, raid or battleground, on a flight, in a queue or while dead, and it steps aside for ElvUI's away screen; another addon's away screen is put away while it shows. It only shows your own saved stories; nothing is recorded or sent." },
        { key = "readerShown", label = "Your character by the fire (Experimental)",
          tip = "Your own character rests by the fire in your study, turned a little toward the story, helm off and weapons put away. Off: the room stays empty and the words drift by." },
    })
    sec:Text("How it looks while you read by the fire. Untouched, it stays as it first was.")
    local box = FK.Build(sec.frame)
    sec:Custom(box, function(holder, y, w)
        box:Refresh()
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
        return box:GetHeight() or 140
    end)
    local see = O.kit.Button(sec.frame, "See it as you change it",
        "Shows reading by the fire with these controls over it, so every change shows at once. A key or a click beside the page brings you back here. Nothing is switched on.",
        function() FK.Float() end)
    see.findLabel, see.findTip = "See it as you change it", see.tipText
    sec:Buttons({ see })
end
