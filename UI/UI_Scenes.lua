local ADDON_NAME, ns = ...
-- The scene object, the big scene window and the book's music. 0.8.0: the
-- figures themselves (shadows, live models, bosses) live in UI_Figures.lua
-- and a figure's own window in UI_FigureWindow.lua.
local UI = ns.UI
local F = UI.figures
local ClassRGB, ClearSlotModel, FIG_ASPECT, FitModel, Hex, MEDIA, NearUnit, NewSlot, Pose,
    SHADOW_TOP, STAND_TIP, SceneMembers, ShowBoss, ShowReal, ShowStandIn =
    F.ClassRGB, F.ClearSlotModel, F.FIG_ASPECT, F.FitModel, F.Hex, F.MEDIA, F.NearUnit,
    F.NewSlot, F.Pose, F.SHADOW_TOP, F.STAND_TIP, F.SceneMembers, F.ShowBoss, F.ShowReal,
    F.ShowStandIn

-- =========================================================
-- The scene object
-- =========================================================
local Scene = {}
Scene.__index = Scene

-- 1.1.0 (seen in game: the party figures were missing when a book opened
-- straight at its pages, from the tale, a memory or the welcome, and came
-- back once a page was turned). Those pages are drawn in the same moment
-- the book starts to fade in from fully clear, so the figures' models
-- were set and placed while nothing of the page could be seen, and the
-- game then drew them empty. A scene now draws its ink figures at once
-- and sets the models only once the page is fully seen, as a turned page
-- is (Scene:WaitStep); a page that dims while its models are being
-- placed has them placed again once it is back (Scene:WatchStep).
-- How much of a frame can be seen: 0 hidden or clear, 1 fully seen
local function SeenAlpha(f)
    if not (f and f.IsVisible and f:IsVisible()) then return 0 end
    if f.GetEffectiveAlpha then
        local ok, a = pcall(f.GetEffectiveAlpha, f)
        if ok and type(a) == "number" then return a end
    end
    local a, p, n = 1, f, 0
    while p and p ~= UIParent and n < 30 do
        local ok, v = pcall(p.GetAlpha, p)
        if ok and type(v) == "number" then a = a * v end
        local okP, q = pcall(p.GetParent, p)
        p = okP and type(q) == "table" and q or nil
        n = n + 1
    end
    return a
end

-- parent: the frame it lives in. 0.6.7: the mouse wheel always zooms over
-- the scene. opts.spread: the figures stand side by side, none behind
-- another (the big window). opts.onBig: Enlarge, and a click on the scene.
-- 0.8.1 fix part 4: opts.page: the scene is printed on a page of the book.
-- No dark box: the place's painting fades unevenly into the paper
-- (Media/Scene/page_<theme>.png), each figure stands on a soft shadow of
-- its own (no coloured glow), the names are in the book's ink and - +
-- Enlarge are small brass buttons. The big window keeps its dark stage.
function UI.CreateStoryScene(parent, opts)
    local self = setmetatable({ opts = opts or {}, zoom = 1, panX = 0, panY = 0, slots = {}, view = 1 }, Scene)
    local f = CreateFrame("Frame", nil, parent, UI.BACKDROP)
    self.frame = f
    self.page = self.opts.page and true or false
    if self.page then
        if f.SetBackdrop then pcall(f.SetBackdrop, f, nil) end
    else
        UI.Skin(f, "stage")
    end
    if f.SetClipsChildren then pcall(f.SetClipsChildren, f, true) end
    self.mist = f:CreateTexture(nil, "BACKGROUND", nil, -6)
    self.mist:SetPoint("TOPLEFT", 1, -1)
    self.mist:SetPoint("BOTTOMRIGHT", -1, 1)
    self.mist:SetTexture(MEDIA .. "Scene\\mist.png")
    self.art = f:CreateTexture(nil, "BACKGROUND", nil, -5)
    self.art:SetAllPoints(self.mist)
    self.art:Hide()
    self.veil = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    self.veil:SetAllPoints(self.mist)
    self.veil:SetTexture(MEDIA .. "Scene\\mist.png")
    self.veil:SetAlpha(0.45)
    self.veil:Hide()
    self.stage = CreateFrame("Frame", nil, f)
    self.stage:SetAllPoints(f)
    -- 0.6.4: the words and buttons sit on their own layer above the
    -- figures (a big boss used to cover the buttons and swallow clicks)
    self.top = CreateFrame("Frame", nil, f)
    self.top:SetAllPoints(f)
    local top = self.top
    top:SetFrameLevel((f:GetFrameLevel() or 1) + 30)

    self.label = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.label:SetPoint("TOPLEFT", 8, -6)
    self.label:SetShadowOffset(1, -1)
    self.label:SetShadowColor(0, 0, 0, 1)
    self.more = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    self.more:SetPoint("TOPLEFT", self.label, "BOTTOMLEFT", 0, -2)

    -- view controls: previous / next scene, zoom, enlarge (0.8.1 fix part
    -- 4: on a page, small brass buttons with their signs engraved)
    if self.page then
        local sz = 20
        self.prev = UI.BookIconButton(top, "scenePrev", sz)
        self.next = UI.BookIconButton(top, "sceneNext", sz)
        self.zoomIn = UI.BookIconButton(top, "sceneMore", sz)
        self.zoomOut = UI.BookIconButton(top, "sceneLess", sz)
        self.big = UI.BookIconButton(top, "sceneBig", sz)
        self.big:SetPoint("TOPRIGHT", -4, -4)
        self.zoomIn:SetPoint("RIGHT", self.big, "LEFT", -3, 0)
        self.zoomOut:SetPoint("RIGHT", self.zoomIn, "LEFT", -3, 0)
        self.next:SetPoint("RIGHT", self.zoomOut, "LEFT", -8, 0)
        self.prev:SetPoint("RIGHT", self.next, "LEFT", -3, 0)
        self.label:ClearAllPoints()
        self.label:SetPoint("TOPLEFT", 6, -4)
        self.label:SetShadowOffset(0, 0)
        self.more:SetShadowOffset(0, 0)
    else
        self.prev = UI.CreateSleekButton(top, 22, 18, "<", "tool")
        self.next = UI.CreateSleekButton(top, 22, 18, ">", "tool")
        self.zoomIn = UI.CreateSleekButton(top, 22, 18, "+", "tool")
        self.zoomOut = UI.CreateSleekButton(top, 22, 18, "-", "tool")
        self.big = UI.CreateSleekButton(top, 64, 18, opts and opts.bigText or "Enlarge", "tool")
        self.big:SetPoint("TOPRIGHT", -6, -5)
        self.zoomIn:SetPoint("RIGHT", self.big, "LEFT", -4, 0)
        self.zoomOut:SetPoint("RIGHT", self.zoomIn, "LEFT", -2, 0)
        self.next:SetPoint("RIGHT", self.zoomOut, "LEFT", -8, 0)
        self.prev:SetPoint("RIGHT", self.next, "LEFT", -2, 0)
    end
    self.prev.tipTitle, self.prev.tipText = "|cffffd100Previous scene|r", "The party, then each boss of the story."
    self.next.tipTitle, self.next.tipText = "|cffffd100Next scene|r", "The party, then each boss of the story."
    self.zoomIn.tipTitle, self.zoomIn.tipText = "|cffffd100Zoom in|r", "Or the mouse wheel over the scene. Drag to move the camera."
    self.zoomOut.tipTitle, self.zoomOut.tipText = "|cffffd100Zoom out|r", self.zoomIn.tipText
    self.big.tipTitle = "|cffffd100" .. (opts and opts.bigText or "Enlarge") .. "|r"
    self.big.tipText = (opts and opts.bigTip) or "Shows the whole party side by side in a big window. Or click the scene."
    self.prev:SetScript("OnClick", function() self:Step(-1) end)
    self.next:SetScript("OnClick", function() self:Step(1) end)
    self.zoomIn:SetScript("OnClick", function() self:Zoom(0.25) end)
    self.zoomOut:SetScript("OnClick", function() self:Zoom(-0.25) end)
    self.big:SetScript("OnClick", function()
        if self.opts.onBig then self.opts.onBig(self) end
    end)

    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) self:Zoom(delta * 0.2) end)
    -- drag to move the camera (any way, while zoomed in); a click opens
    -- the big window
    f:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then self:BeginDrag() end
    end)
    f:SetScript("OnMouseUp", function(_, button)
        if button ~= "LeftButton" then return end
        if not self:EndDrag() and self.opts.onBig and not self.opts.spread then self.opts.onBig(self) end
    end)
    f:SetScript("OnUpdate", function(_, elapsed)
        if self.fade then self:FadeStep(elapsed) end
        if self.wait then self:WaitStep(elapsed) end
        if self.watch then self:WatchStep(elapsed) end
        if self.theme and ns.Get("bookMotion") then
            self.driftT = (self.driftT or 0) + (elapsed or 0)
            self.driftWait = (self.driftWait or 0) + (elapsed or 0)
            if self.driftWait > 0.05 then self.driftWait = 0 self:Drift(self.driftT) end
        end
        local d = self.drag
        if not d or d.stop then return end
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then d.stop = true return end
        local x, y = GetCursorPosition()
        local sc = f:GetEffectiveScale() or 1
        local dx, dy = x / sc - d.x, y / sc - d.y
        if not d.moved and dx * dx + dy * dy < 16 then return end
        d.moved = true
        self.panX, self.panY = d.px + dx, d.py + dy
        self:Layout()
    end)
    f:SetScript("OnHide", function()
        self.wait, self.watch, self.placeNo = nil, nil, 0
        self.proofTurn = (self.proofTurn or 0) + 1
        self:Release()
    end)
    f:SetScript("OnSizeChanged", function() self:Layout() self:Drift(self.driftT) end)
    f:SetScript("OnShow", function()
        self.placeNo = 0
        if self.story then self:Refresh() end
    end)
    return self
end

-- Scenes of a story: the party (the cover). 0.6.8: a boss scene
-- (at the boss's chapter) shows the party facing the boss, then, once
-- it was killed (or the run kept no kills), the boss fallen.
function Scene:Views()
    local b = self.bossName
    if not b then return { { kind = "party" } } end
    local out = { { kind = "boss", boss = b, pose = "fight" } }
    local kills = self.story and self.story.bossKills
    local killed = type(kills) ~= "table" or #kills == 0
    for _, k in ipairs(type(kills) == "table" and kills or {}) do if k == b then killed = true end end
    if killed then table.insert(out, { kind = "boss", boss = b, pose = "fall" }) end
    return out
end

function Scene:SetBoss(st, boss, view)
    self.bossName = boss
    self:SetStory(st, view)
end

function Scene:SetStory(st, view)
    self.story = st
    self.view = view or 1
    self.zoom, self.panX, self.panY = 1, 0, 0
    self:Refresh()
end

function Scene:Step(d)
    local n = #self:Views()
    self.view = ((self.view - 1 + d) % n) + 1
    self.panX, self.panY = 0, 0
    self:Refresh()
    if self.opts.onView then self.opts.onView(self.view) end
end

function Scene:Zoom(d)
    self.zoom = math.max(1, math.min(3, self.zoom + d))
    if self.zoom == 1 then self.panX, self.panY = 0, 0 end
    self:Layout()
end

function Scene:BeginDrag()
    local x, y = GetCursorPosition()
    local sc = self.frame:GetEffectiveScale() or 1
    self.drag = { x = (x or 0) / sc, y = (y or 0) / sc, px = self.panX, py = self.panY }
end

-- True when the press moved the camera (so it was no click)
function Scene:EndDrag()
    local d = self.drag
    self.drag = nil
    return d and d.moved or false
end

function Scene:Release()
    for _, s in ipairs(self.slots) do
        ClearSlotModel(s)
        if s.bossModel then pcall(s.bossModel.ClearModel, s.bossModel) end
    end
    self.drag = nil
end

local function Slot(self, i)
    local s = self.slots[i]
    if not s then
        s = NewSlot(self.stage, self)
        self.slots[i] = s
    end
    return s
end

-- 0.8.1 fix part 4: the painting of a story's place, and why. Always a
-- painting of ours (the game's journal art does not exist on Forever: a
-- story that named it showed an empty black box): the kind of place the
-- story's dungeon or zone is (ns.SceneTheme), else by its kind (a dungeon
-- or raid a cave, the open world the plains). Returns the theme and how
-- it was found.
local function PlaceTheme(st)
    local theme = ns.SceneTheme and ns.SceneTheme(st)
    if theme then return theme, "its place" end
    local inside = type(st) == "table" and (st.kind == "dungeon" or st.kind == "raid")
    return inside and "cave" or "plains", "no place known: the " .. (inside and "dungeon" or "open world") .. "'s default"
end

-- The picture a scene on a page shows (the painting printed in the book)
function UI.ScenePagePicture(st)
    local theme, why = PlaceTheme(st)
    return MEDIA .. "Scene\\page_" .. theme .. ".png", theme, why
end

-- One line in the debug log for each story's picture (once a session)
local told = {}
local function Tell(self, theme, why, file)
    local st = self.story
    local key = tostring(st and st.id) .. ":" .. (self.page and "page" or "window") .. ":" .. theme
    if told[key] then return end
    told[key] = true
    local name = st and ns.GetBookInfo and ns.StripColors(ns.GetBookInfo(st).name or "") or "?"
    ns.Debug("ui", string.format("party picture: %s, %s (%s) for \"%s\"%s", self.page and "printed on the page" or "in the big window",
        file, why, name, file and "" or ", NOT shown: the game refused the picture"))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("party picture", (self.page and "page " or "window ") .. theme .. (file and "" or " refused")) end
end

-- Picks the backdrop: the painting of the story's place. On a page it is
-- printed there, still, fading into the paper; in the big window it
-- drifts slowly over the dark stage.
function Scene:Backdrop()
    local st = self.story
    local theme, why = PlaceTheme(st)
    self.mist:SetShown(not self.page)
    self.veil:Hide()
    if self.page then
        self.theme = nil
        local file = MEDIA .. "Scene\\page_" .. theme .. ".png"
        local ok = pcall(self.art.SetTexture, self.art, file)
        self.art:SetTexCoord(0, 1, 0, 1)
        self.art:SetShown(ok)
        Tell(self, theme, why, ok and ("page_" .. theme) or nil)
        return
    end
    -- 0.6.8: a painting of the kind of place (SceneData.lua), drifting
    -- slowly across while the scene is shown
    if pcall(self.art.SetTexture, self.art, MEDIA .. "Scene\\bg_" .. theme .. ".png") then
        self.theme = theme
        self.art:Show()
        self:Drift(0)
        Tell(self, theme, why, "bg_" .. theme)
    else
        self.art:Hide()
        Tell(self, theme, why, nil)
    end
end

-- The painting shows its middle and drifts left and right over about 40
-- seconds (still when Book animations is off). 0.8.1 part 6: the
-- paintings are 4:1 (they were 2:1).
local DRIFT_PERIOD = 40
-- where the figures' feet stand in their box, and the room kept over the
-- tallest head for the words at the top of the scene
local FEET, TOP_ROOM = 0.955, 24
local BG_ASPECT = 4
function Scene:Drift(t)
    if not self.theme then return end
    local W, H = self.frame:GetWidth() or 0, self.frame:GetHeight() or 0
    if W < 2 or H < 2 then return end
    local vh = 0.9
    local fw = math.min(0.86, (W / H) / BG_ASPECT * vh)
    if fw >= 0.86 then vh = 0.86 * BG_ASPECT * H / W end
    local room = (1 - fw) / 2
    local u = room + math.sin((t or 0) * 2 * math.pi / DRIFT_PERIOD) * room * 0.8
    local v0 = (1 - vh) - 0.02
    self.art:SetTexCoord(u, u + fw, math.max(0, v0), math.max(0, v0) + vh)
end

-- A name without its realm ("Morai Galeclaw-Realm" is "Morai Galeclaw")
local function SameName(a, b)
    if not a or not b then return false end
    return (tostring(a):gsub("%-.*$", "")) == (tostring(b):gsub("%-.*$", ""))
end

-- Part 7: the live figures show together. Once every model of the scene
-- is placed (each gives up waiting after 1.5 seconds), they all fade in
-- over their shadows in one go.
function Scene:Reveal()
    local any = false
    for i = 1, #(self.members or {}) do
        local s = self.slots[i]
        if s and s.model and s.model:IsShown() then
            if not s.ready then return end
            any = true
        end
    end
    if not any or self.fade then return end
    self.fade = ns.Get("bookMotion") and 0 or 1
    self:FadeStep(0)
end

function Scene:FadeStep(elapsed)
    if not self.fade then return end
    self.fade = math.min(1, self.fade + (elapsed or 0) / 0.3)
    local a = self.fade
    for i = 1, #(self.members or {}) do
        local s = self.slots[i]
        if s and s.model and s.model:IsShown() and s.ready then
            s.model:SetAlpha(a)
            s.shadow:SetAlpha(1 - a)
            if a >= 1 then s.shadow:Hide() end
        end
    end
    if a >= 1 then self.fade = nil self.revealed = true end
end

-- 1.1.0: waits, a frame at a time, until the scene is fully seen, then
-- sets the models. Never in the moment it was asked (a fade may begin
-- right after), and never more than 3 seconds (then it is noted).
function Scene:WaitStep(elapsed)
    local w = self.wait
    local a = SeenAlpha(self.frame)
    w.frames = w.frames + 1
    w.t = w.t + (elapsed or 0)
    w.low = math.min(w.low, a)
    local steady = w.lastA ~= nil and math.abs(a - w.lastA) < 0.01
    w.lastA = a
    if w.frames < 2 then return end
    local ready = a >= 0.99 or (steady and a >= 0.5 and w.t >= 0.5) or w.t >= 3
    if not ready then return end
    self.wait = nil
    w.at = a
    self.waited = w
    self:Refresh("place")
end

-- 1.1.0: while the models are being placed (a few seconds), a page that
-- dims to under half and comes back has them placed again, once
function Scene:WatchStep(elapsed)
    local w = self.watch
    w.t = w.t + (elapsed or 0)
    local a = SeenAlpha(self.frame)
    if a < 0.5 then w.dipped = math.min(w.dipped or 1, a) end
    if w.dipped and a >= 0.99 then
        self.watch = nil
        if (self.redoLeft or 0) > 0 then
            self.redoLeft = self.redoLeft - 1
            ns.Debug("ui", string.format("party figures: the page dimmed to %.2f while they were placed, so they are placed again", w.dipped))
            if ns.SelfCheckSeen then ns.SelfCheckSeen("party figures redo", string.format("dimmed to %.2f", w.dipped)) end
            self:Refresh("redo")
        end
        return
    end
    if w.t > 4 and not w.dipped then self.watch = nil end
end

-- 1.1.0: the models are set; the scene is watched for a few seconds and
-- what the game shows is written to the debug log 2.5 seconds later
function Scene:Placed()
    local n = 0
    for i = 1, #(self.members or {}) do
        local s = self.slots[i]
        if s and s.model and s.model:IsShown() then n = n + 1 end
    end
    if self.bossSlot and self.bossSlot.bossModel and self.bossSlot.bossModel:IsShown() then n = n + 1 end
    self.watch = n > 0 and { t = 0 } or nil
    self.proofTurn = (self.proofTurn or 0) + 1
    local turn = self.proofTurn
    if C_Timer and C_Timer.After then
        C_Timer.After(2.5, function() if self.proofTurn == turn then self:Proof() end end)
    end
end

-- 1.1.0 (in-game proof): one line per figure of what the game really
-- shows (how it is drawn, model shown and visible, how clear, loaded or
-- not, size and place on the screen, the ink figure under it), on the
-- first open and after a page turn, and one self-check line per scene
-- (one line per figure for the first 40 scenes of a session, then only
-- the scene's own line, so the log stays short)
local proofs = 0
function Scene:Proof()
    if not (self.frame:IsVisible() and self.members) then return end
    proofs = proofs + 1
    local each = proofs <= 40
    local which = self.placeWhy or "?"
    local w = self.waited
    local waited = w and string.format("waited %.2fs, lowest %.2f", w.t or 0, w.low or 1) or "no wait"
    local models, seen, loaded = 0, 0, 0
    local function N(v) return math.floor((tonumber(v) or -1) + 0.5) end
    local count = #self.members
    for i = 1, count do
        local s = self.slots[i]
        local m = s and s.model
        if m and m:IsShown() then
            models = models + 1
            local a = SeenAlpha(m)
            local state = F.ModelState and F.ModelState(s) or "?"
            if a >= 0.99 then seen = seen + 1 end
            if state:find("^loaded") or state:find("^box %d") then loaded = loaded + 1 end
            local okA, own = pcall(m.GetAlpha, m)
            if each then ns.Debug("ui", string.format("party figure %d of %d (%s): %s model shown, visible %s, alpha %.2f (own %.2f), %s, %dx%d at %d,%d, ink figure %s",
                i, count, which, tostring(s.figPath or "?"), tostring(m:IsVisible()), a, okA and tonumber(own) or -1, state,
                N(m:GetWidth()), N(m:GetHeight()), N(m:GetLeft()), N(m:GetBottom()), s.shadow:IsShown() and "showing" or "hidden")) end
        elseif s and each then
            ns.Debug("ui", string.format("party figure %d of %d (%s): ink drawing only, %s", i, count, which,
                (s:IsVisible() and s.shadow:IsShown()) and "shown" or "NOT shown"))
        end
    end
    ns.Debug("ui", string.format("party figures (%s): %d of %d models fully seen, %d loaded, %s", which, seen, models, loaded, waited))
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("party figures", string.format("%s: %d/%d seen, %d loaded, %s", which, seen, models, loaded, waited))
    end
end

-- Fills the slots for the current view (who is Real, who is a shadow).
-- 1.1.0: asked from outside, it draws the ink figures at once and the
-- models once the scene is fully seen (mode "place", from WaitStep);
-- "redo" is the second placing after the page dimmed (WatchStep).
function Scene:Refresh(mode)
    local st = self.story
    if not st then return end
    self:Release()
    self.fade, self.revealed = nil, nil
    local hold = mode ~= "place"
    self.proofTurn = (self.proofTurn or 0) + 1
    if hold then
        if mode ~= "redo" then self.redoLeft = 1 end
        self.watch = nil
        self.redoing = mode == "redo"
        self.wait = { t = 0, frames = 0, low = SeenAlpha(self.frame) }
    else
        self.placeNo = (self.placeNo or 0) + 1
        self.placeWhy = (self.redoing and "redone after the page dimmed")
            or (self.placeNo == 1 and "first open") or "after a page turn"
        self.redoing = nil
    end
    local views = self:Views()
    if self.view > #views then self.view = 1 end
    local v = views[self.view]
    self:Backdrop()
    local members, more = SceneMembers(st)
    self.members = members
    -- 1.0: likenesses only when most of the scene can be seen: you,
    -- whoever is near and those who can be a likeness together make up
    -- more than half of it (3 of 5); else the others are all ink, so a
    -- scene never has a single odd likeness
    local units, seen = {}, 0
    for i, m in ipairs(members) do
        local p = m.p
        units[i] = m.isYou and "player" or (SameName(p.name, ns.PlayerName()) and "player") or NearUnit(p.name, true)
        if units[i] or (F.CanStandIn and F.CanStandIn(p)) then seen = seen + 1 end
    end
    local likeAll = seen >= math.floor(#members / 2) + 1
    self.likenesses = likeAll
    for i, m in ipairs(members) do
        local s = Slot(self, i)
        local p = m.p
        local rgb = ClassRGB(p)
        s.rgb = rgb
        s.glow:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.85)
        -- (on a page: no coloured glow, a soft shadow under the feet)
        s.glow:SetShown(not self.page)
        s.foot:SetVertexColor(0.10, 0.06, 0.02, self.page and 0.55 or 0.75)
        s.name:SetShadowOffset(self.page and 0 or 1, self.page and 0 or -1)
        s.name:SetText("|cff" .. Hex(rgb) .. tostring(p.name) .. "|r")
        local unit = units[i]
        local key = tostring((ns.ShadowTexture(p.race, p.sex))):match("([%w_]+)%.png$")
        s.fitTop = SHADOW_TOP[key or ""] or SHADOW_TOP.unknown
        local real = not hold and unit and ShowReal(s, unit, (m.isYou and st.gear) or (not m.isYou and p.gear) or nil)
        local stand = not hold and not real and likeAll and ShowStandIn(s, p)
        -- part 7: the race shadow stands there until the model is placed
        -- (Scene:Reveal hides it), so a figure is never just a glow
        local tex, unknown = ns.ShadowTexture(p.race, p.sex)
        s.shadow:SetTexture(tex)
        F.InkFigure(s.shadow, unknown)
        s.shadow:SetAlpha(1)
        s.shadow:Show()
        s.unknown = nil
        if real or stand then
            Pose(s, p, v.pose)
        else
            ClearSlotModel(s)
            s.unknown = unknown
        end
        s.icon:Hide()
        if s.bossModel then s.bossModel:Hide() end
        s.onClick = function(slot) UI.OpenFigure(st, p, m.isYou) end
        s.tipTitle = "|cff" .. Hex(rgb) .. tostring(p.name) .. "|r"
        -- (1.0: the class, never a role word)
        s.tipText = string.format("%s%s\n%s",
            p.level and p.level ~= "" and ("Level " .. p.level .. " ") or "", p.class or "",
            real and (m.isYou and "You, in the gear you wore on this run." or "Shown as they are: they are near you now.")
                or (stand and ("|cff8f9ba8" .. STAND_TIP[stand] .. "|r")) or (s.unknown and "A blurred figure. This older run did not record their race, so it fills in when you next see them (in your group, as a target or under the mouse)."
                or "An ink drawing: the game can only show another player as they are while they are near you.")) ..
            "\n|cff8f9ba8Click to see them up close, with their items.|r"
        s:Show()
    end
    -- the boss of a boss scene
    self.bossSlot = nil
    if v.kind == "boss" then
        local s = Slot(self, #members + 1)
        s.shadow:Hide()
        s.name:SetText("|cffdc143c" .. v.boss .. "|r")
        s.glow:SetVertexColor(0.86, 0.08, 0.24, 0.9)
        s.glow:SetShown(not self.page)
        s.name:SetShadowOffset(self.page and 0 or 1, self.page and 0 or -1)
        if self.page and UI.book and UI.book.Inked then s.name:SetText(UI.book.Inked(s.name:GetText())) end
        ClearSlotModel(s)
        if hold then
            -- (until the scene is fully seen: the boss's ink shape)
            if s.bossModel then s.bossModel:Hide() end
            s.icon:SetTexture(UI.BookArt("bossInk"))
            s.icon:SetTexCoord(0, 1, 0, 1)
            s.icon:SetVertexColor(0.20, 0.12, 0.08, 0.85)
            s.icon:ClearAllPoints()
            s.icon:SetAllPoints(s)
            s.icon:Show()
            s.tipTitle, s.tipText = "|cffdc143c" .. v.boss .. "|r", "Boss"
        else
            ShowBoss(s, v.boss, st, v.pose)
        end
        s.tipText = s.tipText .. "\n|cff8f9ba8Click for what it dropped.|r"
        s.onClick = function(slot) UI.OpenFigure(st, { name = v.boss }, false, true) end
        s:Show()
        self.bossSlot = s
    end
    for i = #members + (v.kind == "boss" and 2 or 1), #self.slots do self.slots[i]:Hide() end
    local label = (v.pose == "fall" and ("|cffdc143c" .. v.boss .. "|r |cffd7c4a3falls|r"))
        or (v.kind == "boss" and ("|cffffd100The party|r |cffd7c4a3faces|r |cffdc143c" .. v.boss .. "|r"))
        or "|cffffd100The party|r"
    local moreText = more > 0 and ("|cffd7c4a3and " .. more .. " more|r") or ""
    -- on a page, in the book's ink and type
    if self.page and UI.book and UI.book.Inked then
        UI.BookFont(self.label, "title", 13)
        UI.BookFont(self.more, "italic", 11)
        label, moreText = UI.book.Inked(label), UI.book.Inked(moreText)
    end
    self.label:SetText(label)
    self.more:SetText(moreText)
    local multi = #views > 1
    if multi then self.prev:Show(); self.next:Show() else self.prev:Hide(); self.next:Hide() end
    self:Layout()
    if not hold then self:Placed() end
end

-- Positions the figures for the frame's size, zoom and camera.
-- 0.6.7 (tested in game): the zoom grows the whole scene around the figures'
-- chests and the drag moves the camera any way, so a face or the boots
-- can be brought into view. Names stand under the figures, on two
-- staggered rows (first names when even that is tight) when the figures
-- stand close.
function Scene:Layout()
    local f = self.frame
    local W, H = f:GetWidth() or 0, f:GetHeight() or 0
    if W < 40 or H < 40 or not self.members then return end
    local n = #self.members
    local spread = self.opts.spread
    local bossW = self.bossSlot and math.floor(W * 0.36) or 0
    local partyW = W - bossW - 16
    local gap = spread and 1.08 or 0.62
    -- 0.8.1: each name on one line, never over its neighbour's: close
    -- figures put their names on two staggered rows, and a name too long
    -- for its room is shown by its first name, then cut with "..."; the
    -- ground rises to make the room the rows need.
    local LINE = 15
    local function RowWidth(h) local w = h * FIG_ASPECT return w + (n - 1) * w * gap end
    -- 0.8.1 part 6: the tallest member's head reaches up to the words at
    -- the top, so one or two people stand large and a full party shares
    -- the width. The feet stand on the ground line, over the names.
    local top = 1
    for i = 1, n do
        local s = self.slots[i]
        top = math.min(top, (s and s.fitTop) or SHADOW_TOP.unknown)
    end
    local reach = math.max(0.3, FEET - top)
    local figH, figW, step, mode, ground
    local function Plan(lines)
        for _, try in ipairs({ "each", "two" }) do
            mode = try
            ground = 6 + LINE * lines * ((mode == "each") and 1 or 2)
            figH = (H - ground - TOP_ROOM) / reach
            if n > 0 and RowWidth(figH) > partyW then figH = figH * partyW / RowWidth(figH) end
            figW = figH * FIG_ASPECT
            step = figW * gap
            if n <= 1 or step >= 96 then break end
        end
    end
    local function NameWidth() return n <= 1 and math.max(60, W - 16) or math.max(56, step * (self.zoom or 1) * ((mode == "each") and 1 or 2) - 4) end
    Plan(1)
    -- the big window: the group stands in the middle, not on the floor
    if spread then
        local free = H - 12 - figH - ground
        if free > 0 then ground = ground + free / 2 end
    end
    local rowW = n > 0 and (figW + (n - 1) * step) or 0
    local left = 8 + (partyW - rowW) / 2
    local center = (n + 1) / 2
    -- the camera
    local z = self.zoom or 1
    if z <= 1 then self.panX, self.panY = 0, 0 end
    local mx, my = W * z * 0.5, H * z * 0.6
    self.panX = math.max(-mx, math.min(mx, self.panX or 0))
    self.panY = math.max(-my, math.min(my, self.panY or 0))
    local cx, cy = W / 2, ground + figH * 0.62
    local function TX(x) return cx + (x - cx) * z + self.panX end
    local function TY(y) return cy + (y - cy) * z + self.panY end
    local groundY = TY(ground)
    for i, m in ipairs(self.members) do
        local s = self.slots[i]
        local d = math.abs(i - center)
        local scale = spread and 1 or (1 - d * 0.06)
        local h, w = figH * scale, figW * scale
        local x = left + (i - 1) * step + (figW - w) / 2
        local y = ground + (spread and 0 or d * figH * 0.05) - (1 - FEET) * h
        local X, Y, ww, hh = TX(x), TY(y), w * z, h * z
        s:ClearAllPoints()
        s:SetSize(ww, hh)
        s:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", X, Y)
        s:SetFrameLevel((f:GetFrameLevel() or 1) + 10 - math.floor(d * 2))
        s.shadow:SetAllPoints(s)
        s.glow:ClearAllPoints()
        s.glow:SetSize(ww * 1.5, hh * 1.1)
        s.glow:SetPoint("CENTER", s, "CENTER", 0, -hh * 0.05)
        s.foot:ClearAllPoints()
        s.foot:SetSize(ww * 0.9, hh * 0.12)
        s.foot:SetPoint("CENTER", s, "BOTTOM", 0, hh * 0.04)
        FitModel(s, ww, hh)
        -- the name, in the class color, on one line that fits its room
        local row = (mode ~= "each" and i % 2 == 0) and 1 or 0
        s.name:ClearAllPoints()
        s.name:SetWordWrap(false)
        if s.name.SetMaxLines then s.name:SetMaxLines(1) end
        s.name:SetJustifyV("TOP")
        self:FitName(s, m.p, NameWidth())
        s.name:SetPoint("TOP", f, "BOTTOMLEFT", X + ww / 2, groundY - 2 - row * LINE)
        s.name:Show()
        -- far outside the stage: hidden
        local visible = (X + ww > 0) and (X < W) and (Y < H) and (Y + hh > -40)
        if visible then s:Show() else s:Hide() end
    end
    if self.bossSlot then
        local s = self.bossSlot
        local bw, bh = bossW * z, math.min(H - ground - 10, bossW * 1.3) * z
        s:ClearAllPoints()
        s:SetSize(bw, bh)
        s:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", TX(W - 8 - bossW), TY(ground))
        s:SetFrameLevel((f:GetFrameLevel() or 1) + 12)
        s.glow:ClearAllPoints()
        s.glow:SetSize(bw * 1.4, bh * 1.1)
        s.glow:SetPoint("CENTER", s, "CENTER", 0, 0)
        s.foot:ClearAllPoints()
        s.foot:SetSize(bw * 0.9, bh * 0.1)
        s.foot:SetPoint("CENTER", s, "BOTTOM", 0, bh * 0.04)
        s.name:ClearAllPoints()
        s.name:SetPoint("TOP", s, "BOTTOM", 0, -2)
        s.name:SetWidth(bw)
        s.name:Show()
    end
    -- words and buttons above every figure and model
    local fl = f:GetFrameLevel() or 1
    self.top:SetFrameLevel(fl + 30)
    for _, b in ipairs({ self.prev, self.next, self.zoomIn, self.zoomOut, self.big }) do b:SetFrameLevel(fl + 31) end
end

-- A figure's name in its class colour on one line no wider than `room`:
-- the full name, else the first name, else the first name cut short
function Scene:FitName(s, p, room)
    local fs = s.name
    if self.page then UI.BookFont(fs, "body", 12) else pcall(fs.SetFont, fs, "Fonts\\FRIZQT__.TTF", 11, "") end
    local icon = ns.RoleIconText(p)
    local full = (tostring(p.name or ""):gsub("%-[^%s]*$", ""))
    local first = full:match("^(%S+)") or full
    local function Width(text)
        fs:SetWidth(0)
        fs:SetText(icon .. text)
        local get = fs.GetUnboundedStringWidth or fs.GetStringWidth
        local ok, w = pcall(get, fs)
        return (ok and type(w) == "number") and w or #text * 6
    end
    local show = full
    if Width(full) > room then
        show = first
        if Width(first) > room then
            -- (a whole letter at a time: an accented letter is two bytes)
            while #show > 3 and Width(show .. "...") > room do
                local cut = show:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
                if cut == show or cut == "" then break end
                show = cut
            end
            show = show .. "..."
        end
    end
    local hex = Hex(s.rgb or ClassRGB(p))
    -- (on a page the class colour is written in the book's dark ink)
    if self.page and UI.book and UI.book.Ink then hex = UI.book.Ink(hex) end
    fs:SetText(icon .. "|cff" .. hex .. show .. "|r")
    fs:SetWidth(room)
end

-- =========================================================
-- The big window (Enlarge, or a click on the scene): the whole party side
-- by side, each at full size (0.6.7), with the wheel zooming and
-- dragging moving the camera. It can be resized.
-- =========================================================
do
    local f = CreateFrame("Frame", "RetoldSceneFrame", UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "big scene window")
    f:SetSize(1000, 560)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    UI.Movable(f)
    f:SetResizable(true)
    if f.SetResizeBounds then pcall(f.SetResizeBounds, f, 520, 320, 1600, 1000) end
    f:Hide()
    UI.ApplyStoryTomeLook(f)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldSceneFrame") end
    local title = UI.Label(f, "", "GameFontNormal")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetPoint("RIGHT", -40, 0)
    pcall(title.SetFont, title, "Fonts\\MORPHEUS.TTF", 18, "")
    local closeX = UI.CloseButton(f)
    closeX:SetPoint("TOPRIGHT", -8, -8)
    closeX:SetScript("OnClick", function() f:Hide() end)
    local hint = UI.Label(f, "|cff8f9ba8Mouse wheel: zoom. Drag: move the camera. Click someone to see them up close. Drag the corner to resize.|r", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", 14, 10)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -4, 4)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing() end)

    local scene = UI.CreateStoryScene(f, {
        spread = true, bigText = "Close", bigTip = "Back to the Story Book.",
        onBig = function() f:Hide() end,
    })
    scene.frame:SetPoint("TOPLEFT", 12, -38)
    scene.frame:SetPoint("BOTTOMRIGHT", -12, 30)
    f:SetScript("OnSizeChanged", function() scene:Layout() end)
    UI.bigScene = scene

    -- 0.6.8: boss = a boss scene (the party facing that boss)
    function UI.OpenBigScene(st, view, name, boss)
        title:SetText("|cffffd100" .. tostring(name or st.title or "Story") .. "|r")
        -- 0.8.0: it opens exactly over the open book, with the camera
        -- back at the whole party (it can still be moved and resized)
        local tome = UI.book and UI.book.tome
        if tome and tome.IsVisible and tome:IsVisible() and (tome:GetWidth() or 0) >= 520 then
            f:ClearAllPoints()
            f:SetPoint("CENTER", tome, "CENTER", 0, 0)
            f:SetSize(tome:GetWidth(), tome:GetHeight())
        end
        scene.zoom, scene.panX, scene.panY = 1, 0, 0
        f:Show()
        scene:SetBoss(st, boss, view)
    end
end

-- =========================================================
-- 0.6.8: the book's music (0.8.1: for every story). While a story's
-- pages or covers are open, the game's own music for its place plays: the
-- dungeon's music for a run that went into one, the music of the place
-- for any other (ns.StoryMusic). One track per story, at the player's
-- music volume. Nothing plays with Story scenes or the Music switch off;
-- StopMusic gives the game's own music back when the book closes. Every
-- start and stop is one line in the log, and so is why nothing played.
-- =========================================================
do
    local playing, said
    local function Say(line)
        if line == said then return end
        said = line
        ns.Debug("ui", "book music: " .. line)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("book music", line) end
    end

    -- Is the game's own music off or silent? (a reason, or nil)
    function UI.GameMusicOff()
        if not GetCVar then return nil end
        local function cv(k) local ok, v = pcall(GetCVar, k) return ok and v or nil end
        if cv("Sound_EnableAllSound") == "0" then return "the game's sound is off" end
        if cv("Sound_EnableMusic") == "0" then return "the game's music is off" end
        local vol = tonumber(cv("Sound_MusicVolume") or "")
        if vol and vol <= 0 then return "the game's music volume is at zero" end
        return nil
    end

    local function Stop(why)
        if playing and StopMusic then pcall(StopMusic) end
        if playing then Say("stopped (" .. why .. ")") end
        playing = nil
    end

    function UI.BookMusic(st)
        if type(st) ~= "table" then return Stop("book closed") end
        if not ns.Get("bookMusic") then Stop("Music off") return Say("none (the Music switch is off)") end
        if not ns.Get("storyCover") then Stop("Story scenes off") return Say("none (Story scenes is off)") end
        if not PlayMusic then return Say("none (this client has no PlayMusic)") end
        local list, from = ns.StoryMusic(st)
        local track = ns.StoryTrack(list, st.id)
        if not track then Stop("no track") return Say("none (" .. tostring(from) .. ")") end
        if playing == st.id then return end
        local ok = pcall(PlayMusic, track)
        playing = st.id
        local off = UI.GameMusicOff()
        Say("playing " .. tostring(track) .. " (" .. tostring(from) .. ")" .. (ok and "" or ", refused")
            .. (off and (", but " .. off) or ""))
    end
end
