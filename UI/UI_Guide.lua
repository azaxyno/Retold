local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE TOUR. (1.1.0: the welcome left for UI_Welcome.lua; Build 6A: the
-- first-visit hints left with the old room.)
--
-- The tour (1.0): a letter's "Show me" walks one small note with a gold
-- arrow through the things it names (G.Tour(steps), UI_News.lua).
--
-- The notes' paper, inks and arrow: the theme's `sheet`.
--
-- 1.4 (wave 4): a step names what it points at through the anchors
-- (UI_WelcomeAnchors.lua): step.anchor or step.newAnchor. A step opens
-- no page: the note stands in the study, over it (UI.study.MAX_LEVEL + 2) but under the open book, so
-- a place opened from the rail lies over it. A tab of the rail is pointed
-- at from under it (where = "BELOW"; Pass 1: the tabs stand along the top). Each step shown is noted with its
-- target's real rect (self-check "tour").
-- =========================================================
local W = UI.welcomeAnchors
local T = UI.ROOM_THEME
local SH = T.sheet
local G = { step = 0, active = false }
UI.guide = G

local base = UI.frame:GetFrameLevel() or 40
local NOTE_W = 300

-- =========================================================
-- The note and its arrow
-- =========================================================
local note = CreateFrame("Frame", nil, UI.frame, UI.BACKDROP)
note:SetFrameLevel(base + 120)
note:SetSize(NOTE_W, 130)
note:EnableMouse(true)
note:Hide()
UI.Sheet(note)
ns.WatchFrame(note, "guide note")
G.note = note

note.count = UI.OnSheet(UI.BookText(note, "OVERLAY", "body", 12), nil, "RIGHT")
note.count:SetPoint("TOPRIGHT", -12, -10)
-- (0.8.3: written like the Journal, the game's type, its heading in red ink)
note.title = UI.OnSheet(UI.BookText(note, "OVERLAY", "label", 16), NOTE_W - 90, "LEFT")
note.title:SetPoint("TOPLEFT", 14, -10)
note.title:SetTextColor(1, 0.82, 0)
note.body = UI.OnSheet(UI.BookText(note, "OVERLAY", "body", 12), NOTE_W - 28, "LEFT")
note.body:SetPoint("TOPLEFT", 14, -32)
-- 0.8.3: a small example of the note the game shows by itself, under the
-- words of the steps that have one
note.sample = UI.note.Sample(note, NOTE_W - 28)
note.sample:SetPoint("TOPLEFT", note.body, "BOTTOMLEFT", 0, -8)
note.sample:Hide()

-- (0.8.3: Next on the left where the eye starts, Skip on the right in a
-- reddish ink)
note.next = UI.PaperButtonLook(UI.CreateSleekButton(note, 76, 22, "Next", "gold"))
note.next:SetPoint("BOTTOMLEFT", 10, 10)
note.skip = UI.PaperButtonLook(UI.CreateSleekButton(note, 52, 22, "Skip", "plain"))
note.skip:SetPoint("BOTTOMRIGHT", -10, 10)
note.skip.tipTitle = "|cffffd100Skip|r"
note.skip.tipText = "Ends the tour. The What's new page shows it again."

local arrow = CreateFrame("Frame", nil, UI.frame)
arrow:SetFrameLevel(base + 121)
arrow:SetSize(30, 30)
arrow:Hide()
arrow.tex = arrow:CreateTexture(nil, "OVERLAY")
arrow.tex:SetAllPoints(arrow)
arrow.tex:SetTexture(SH.arrow)
G.arrow = arrow
-- the arrow bobs a little (Translation only; behind the Animations switch)
if arrow.CreateAnimationGroup then
    local ag
    local ok = pcall(function()
        ag = arrow:CreateAnimationGroup()
        local a = ag:CreateAnimation("Translation")
        a:SetTarget(arrow.tex)
        a:SetOffset(0, -5)
        a:SetDuration(0.55)
        arrow.bobMove = a
        ag:SetLooping("BOUNCE")
    end)
    if ok and ag then
        arrow.bob = ag
        ns.WatchLoop(ag, "guide arrow")
    end
end

-- (up and down by default; sideways while it points left)
local function BobAxis(x, y)
    if arrow.bobMove and arrow.bobMove.SetOffset then arrow.bobMove:SetOffset(x, y) end
end

local function Bob(on)
    local ag = arrow.bob
    if not ag then return end
    if on and ns.Get("bookMotion") then
        if not ag:IsPlaying() then ag:Play() end
    elseif ag:IsPlaying() then
        ag:Stop()
    end
end

-- =========================================================
-- The steps
-- =========================================================

G.steps = {}   -- the steps being walked (a letter's own, G.Tour)

-- (1.4) the new study's way: no page opens, the note points in the room
-- or at the rail
local SECTION_ANCHOR = { BOOK = "bookcase", ADVENTURES = "adventures", PLAYERS = "companions", OPTIONS = "options" }
function G.AnchorOf(step)
    if not step then return nil end
    return step.anchor or step.newAnchor or SECTION_ANCHOR[step.section or ""]
end
-- the frame a step points at now, or nil
function G.Target(step)
    local name = G.AnchorOf(step)
    if name and W then
        local f = W.Ask(name)
        return f
    end
    return step.target and step.target() or nil
end
-- where the note stands for a step: a rail tab is pointed at from under it
-- (Pass 1: the tabs stand along the window's top edge)
function G.Where(step)
    local name = G.AnchorOf(step)
    -- (the new study has its own sides: the bookcase stands right, the rail outside)
    if step.newWhere then return step.newWhere end
    if name and W and (name == "rail" or W.RAIL[name]) then return "BELOW" end
    return nil
end
-- the note's level: over the study but under the open book
function G.Levels()
    local ST = UI.study
    if ST and ST.MAX_LEVEL then return ST.MAX_LEVEL + 2, ST.MAX_LEVEL + 3 end
    return base + 120, base + 121
end

-- Puts the note next to its target (only when something changed)
function G.Place(force)
    local step = G.steps[G.step]
    if not step or not G.active then return end
    return G.PlaceNew(force, step)
end

-- (1.4) the note by its target in the new study; with no target shown (a
-- place lies open over the study) it waits at the window's foot, under
-- the open book
function G.PlaceNew(force, step)
    local target = G.Target(step)
    if target and not target:IsVisible() then target = nil end
    local where = G.Where(step)
    if not force and G.placedOn == target and G.placedWhere == where then return end
    G.placedOn, G.placedWhere = target, where
    note:ClearAllPoints()
    arrow:ClearAllPoints()
    Bob(false)
    if not target then
        arrow:Hide()
        note:SetPoint("BOTTOM", UI.frame, "BOTTOM", 0, 34)
        return
    end
    if where == "LEFT" then
        -- (the note on the target's left, the arrow between them pointing
        -- right at it: the picture turned a quarter the other way)
        arrow.tex:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
        BobAxis(5, 0)
        arrow:SetPoint("RIGHT", target, "LEFT", 6, 0)
        note:SetPoint("RIGHT", arrow, "LEFT", -2, 0)
    elseif where == "RIGHT" then
        arrow.tex:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
        BobAxis(-5, 0)
        arrow:SetPoint("LEFT", target, "RIGHT", -6, 0)
        note:SetPoint("LEFT", arrow, "RIGHT", 2, 0)
    else
        -- over its target, else under it when the window's top is too near
        local below = where == "BELOW"
        local top, ftop = target:GetTop(), UI.frame:GetTop()
        local need = (note:GetHeight() or 130) + 36
        if not below and type(top) == "number" and type(ftop) == "number" and top + need > ftop then below = true end
        BobAxis(0, -5)
        arrow.tex:SetTexCoord(0, 1, below and 1 or 0, below and 0 or 1)
        arrow:SetPoint(below and "TOP" or "BOTTOM", target, below and "BOTTOM" or "TOP", 0, below and -3 or 3)
        note:SetPoint(below and "TOP" or "BOTTOM", arrow, below and "BOTTOM" or "TOP", 0, 0)
    end
    arrow:Show()
    Bob(true)
end

-- What each step of a tour pointed at, as the game drew it ("tour")
G.tourLog = {}
function G.LogStep(n, step)
    local name = G.AnchorOf(step) or (step.target and "its own target") or ("the " .. tostring(step.section) .. " page")
    local target = G.Target(step)
    local line = string.format("%d %s -> %s %s", n, tostring(step.title), tostring(name),
        (target and target:IsVisible()) and W.ScreenRect(target) or "(no target shown: the note waits at the foot)")
    G.tourLog[n] = line
    local parts = {}
    for i = 1, #G.steps do if G.tourLog[i] then parts[#parts + 1] = G.tourLog[i] end end
    if ns.SelfCheckNote then ns.SelfCheckNote("tour", "new study: " .. table.concat(parts, "; ")) end
    ns.Debug("ui", "tour step " .. line)
end

-- Writes a step on the note and sizes it
function G.Fill(c)
    note.title:SetText(UI.HeadText(c.title))
    note.body:SetText(UI.SheetInk(type(c.text) == "function" and c.text() or c.text))
    local h = math.floor((note.body:GetStringHeight() or 40) + 0.5)
    local extra = 0
    local m = c.example and c.example()
    if m then
        extra = note.sample:SetMessage(m) + 10
        note.sample:Show()
    else
        note.sample:Hide()
    end
    note:SetHeight(32 + math.max(24, h) + extra + 44)
end

-- =========================================================
-- Keeping the notes where they belong
-- =========================================================
-- While a note shows, a quiet look four times a second keeps it by its
-- target (a list that was redrawn, a resized window). An open book has
-- the window to itself: the note waits until it is closed.
function G.Follow()
    if not G.active then return end
    if not note:IsShown() then
        note:Show()
        G.Place(true)
    else
        G.Place()
    end
end
do
    local driver = CreateFrame("Frame", nil, UI.frame)
    driver:Hide()
    local acc = 0
    driver:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        if acc < 0.25 then return end
        acc = 0
        G.Follow()
    end)
    G.driver = driver
end

function G.Go(n)
    local step = G.steps[n]
    if not step then return G.End("done") end
    G.step = n
    -- (1.4: no page opens; the note points in the study or at the rail)
    local nl, al = G.Levels()
    note:SetFrameLevel(nl)
    arrow:SetFrameLevel(al)
    note.count:SetText(UI.SheetInk(n .. " of " .. #G.steps, "muted"))
    G.Fill(step)
    note.next:SetText(n == #G.steps and "Done" or "Next")
    note:Show()
    -- 0.8.1 part 6: each note writes itself in
    UI.motion.WriteIn({ note.title, note.body }, "guide note writes itself")
    G.driver:Show()
    G.Place(true)
    G.LogStep(n, step)
end

-- how: "done" or "skipped"; "later" (put away by Escape, a fight or
-- closing the window). Nothing of it is saved.
function G.End(how)
    if not G.active then return end
    G.active = false
    G.driver:Hide()
    Bob(false)
    arrow:Hide()
    note:Hide()
    G.placedOn = nil
    -- (Done on the last page: back to the study, where it all began)
    if how == "done" and UI.frame:IsShown() and ns.state.section ~= "BOOK" then UI.ShowSection("BOOK") end
    ns.Debug("ui", "1.0 tour " .. tostring(how))
    G.tour, G.steps = nil, {}
    return true
end

note.next:SetScript("OnClick", function() G.Go(G.step + 1) end)
note.skip:SetScript("OnClick", function() G.End("skipped") end)

-- 1.0 (O3): a letter's "Show me": one step per new thing it names. No
-- example book; Escape, a fight or closing put it away.
function G.Tour(steps)
    if G.active or type(steps) ~= "table" or #steps == 0 then return false end
    if InCombatLockdown and InCombatLockdown() then
        print("|cffffd100Retold|r The tour waits until you leave combat.")
        return false
    end
    if (UI.setup and UI.setup.frame:IsShown()) or (UI.welcome and UI.welcome.active) then return false end
    G.steps, G.tour = steps, true
    G.active = true
    if UI.news and UI.news:IsShown() then UI.news:Hide() end
    if not UI.frame:IsShown() then Retold_Open("", "BOOK") end
    -- (1.4: the tour walks the study itself, whatever lay open in front of it)
    G.tourLog = {}
    if UI.study and UI.study.Show then pcall(UI.study.Show) end
    ns.Debug("ui", "1.0 tour: " .. #steps .. " steps")
    G.Go(1)
    return true
end

-- Escape, a fight and closing the window put the tour away
-- (an open book closes first: Escape is then the book's own step back)
UI.OnEscape(function()
    -- (the new study: an open book on the spread takes its own step back first)
    local spread = UI.spread and UI.spread.IsShown and UI.spread.IsShown()
    if G.active and not spread then
        G.End("later")
        return true
    end
end)
ns.On("PLAYER_REGEN_DISABLED", function() if G.active then G.End("later") end end)
UI.frame:HookScript("OnHide", function() if G.active then G.End("later") end end)

-- (Build 6A: the first-visit hints left with the old room; the tour
-- notes follow the view)
ns.Listen("section", function()
    if G.active then G.Place(true) end
end)
