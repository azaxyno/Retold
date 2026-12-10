local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE TOUR AND THE HINTS. (1.1.0: the welcome left for UI_Welcome.lua.)
--
-- The tour (1.0): a letter's "Show me" walks one small note with a gold
-- arrow through the things it names (G.Tour(steps), UI_News.lua).
--
-- The hints: one line at the foot of the page it belongs to, until the
-- player has done what it speaks of.
--
-- The notes' paper, inks and arrow: the theme's `sheet`.
-- =========================================================
local R = UI.room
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
R.Sheet(note)
ns.WatchFrame(note, "guide note")
G.note = note

note.count = R.OnSheet(note:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), nil, "RIGHT")
note.count:SetPoint("TOPRIGHT", -12, -10)
-- (0.8.3: written like the Journal, the game's type, its heading in red ink)
note.title = R.OnSheet(note:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"), NOTE_W - 90, "LEFT")
note.title:SetPoint("TOPLEFT", 14, -10)
note.body = R.OnSheet(note:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), NOTE_W - 28, "LEFT")
note.body:SetPoint("TOPLEFT", 14, -32)
-- 0.8.3: a small example of the note the game shows by itself, under the
-- words of the steps that have one
note.sample = UI.note.Sample(note, NOTE_W - 28)
note.sample:SetPoint("TOPLEFT", note.body, "BOTTOMLEFT", 0, -8)
note.sample:Hide()

-- (0.8.3: Next on the left where the eye starts, Skip on the right in a
-- reddish ink)
note.next = UI.CreateSleekButton(note, 76, 22, "Next", "gold")
note.next:SetPoint("BOTTOMLEFT", 10, 10)
note.skip = UI.CreateSleekButton(note, 52, 22, "Skip", "danger")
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
-- The example book on the shelf
-- =========================================================

G.steps = {}   -- the steps being walked (a letter's own, G.Tour)

local function BookOpen()
    local K = UI.book
    return K and K.frame and K.frame:IsShown() or false
end

-- Puts the note next to its target (only when something changed)
function G.Place(force)
    local step = G.steps[G.step]
    if not step or not G.active then return end
    -- 0.8.1: over an open leaf the note never covers it: the leaf is made
    -- a little shorter and the note stands under it, without an arrow
    if (ns.state.section or "BOOK") ~= "BOOK" then
        local need = (note:GetHeight() or 130) + 12
        if R.SetLeafFoot then R.SetLeafFoot(need) end
        if not force and G.placedOn == "foot" then return end
        G.placedOn = "foot"
        Bob(false)
        arrow:Hide()
        note:ClearAllPoints()
        note:SetPoint("BOTTOM", UI.frame, "BOTTOM", 0, 6)
        return
    end
    if R.SetLeafFoot then R.SetLeafFoot(0) end
    -- (on another page than the step's own, the note waits at the foot)
    local here = (ns.state.section or "BOOK") == step.section
    local target = here and (not BookOpen()) and step.target and step.target() or nil
    if target and not target:IsVisible() then target = nil end
    local below = step.where == "BELOW"
    local dx = 0
    if target then
        -- no room on its side of the target: the note stands on the other
        local top, bottom = target:GetTop(), target:GetBottom()
        local ftop, fbottom = UI.frame:GetTop(), UI.frame:GetBottom()
        if type(top) == "number" and type(bottom) == "number" and type(ftop) == "number" and type(fbottom) == "number" then
            local need = (note:GetHeight() or 130) + 36
            if below and bottom - need < fbottom + 30 and top + need <= ftop then
                below = false
            elseif not below and top + need > ftop and bottom - need >= fbottom + 30 then
                below = true
            end
        end
        -- keep the note inside the window
        local tx = target.GetCenter and target:GetCenter()
        local left, right = UI.frame:GetLeft(), UI.frame:GetRight()
        if type(tx) == "number" and type(left) == "number" and type(right) == "number" then
            local half = NOTE_W / 2 + 10
            if tx - half < left then dx = left - (tx - half) elseif tx + half > right then dx = right - (tx + half) end
            dx = math.floor(dx + 0.5)
        end
    end
    if not force and G.placedOn == target and G.placedDx == dx and G.placedBelow == below then return end
    G.placedOn, G.placedDx, G.placedBelow = target, dx, below
    note:ClearAllPoints()
    arrow:ClearAllPoints()
    if not target then
        Bob(false)
        arrow:Hide()
        note:SetPoint("BOTTOM", UI.frame, "BOTTOM", 0, 34)
        return
    end
    if step.where == "RIGHT" then
        -- 0.8.3: beside its target, level with its middle, the arrow
        -- between them pointing left at it (the picture turned a quarter)
        arrow.tex:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
        Bob(false)
        BobAxis(-5, 0)
        arrow:SetPoint("LEFT", target, "RIGHT", -6, 0)
        note:SetPoint("LEFT", arrow, "RIGHT", 2, 0)
        arrow:Show()
        Bob(true)
        return
    end
    Bob(false)
    BobAxis(0, -5)
    arrow.tex:SetTexCoord(0, 1, below and 1 or 0, below and 0 or 1)
    -- 0.8.1: inset: the arrow reaches that share into its target (a book
    -- on its board), so it points at the book, not at the plate under it
    local into = (step.inset or 0) * (target:GetHeight() or 0)
    arrow:SetPoint(below and "TOP" or "BOTTOM", target, below and "BOTTOM" or "TOP", 0, below and (into - 3) or (3 - into))
    note:SetPoint(below and "TOP" or "BOTTOM", arrow, below and "BOTTOM" or "TOP", dx, 0)
    arrow:Show()
    Bob(true)
end

-- Writes a step on the note and sizes it
function G.Fill(c)
    note.title:SetText(UI.HeadText(c.title))
    note.body:SetText(R.Ink(type(c.text) == "function" and c.text() or c.text))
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
    if BookOpen() then
        if note:IsShown() then
            Bob(false)
            arrow:Hide()
            note:Hide()
            G.placedOn = false
        end
        return
    end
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
    -- (set before the view opens, so the "section" signal below sees it)
    if step.section == "BOOK" then
        if UI.ShelveBook and BookOpen() then UI.ShelveBook() end
        if ns.state.section ~= "BOOK" then UI.ShowSection("BOOK") end
    elseif ns.state.section ~= step.section then
        UI.ShowSection(step.section)
    end
    note:SetFrameLevel(base + 120)
    note.count:SetText(R.Ink(n .. " of " .. #G.steps, "muted"))
    G.Fill(step)
    note.next:SetText(n == #G.steps and "Done" or "Next")
    note:Show()
    -- 0.8.1 part 6: each note writes itself in
    UI.motion.WriteIn({ note.title, note.body }, "guide note writes itself")
    G.driver:Show()
    G.Place(true)
    if step.open then step.open() end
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
    if R.SetLeafFoot then R.SetLeafFoot(0) end
    -- (Done on the last page: back to the study, where it all began)
    if how == "done" and UI.frame:IsShown() and ns.state.section ~= "BOOK" then UI.ShowSection("BOOK") end
    ns.Debug("ui", "1.0 tour " .. tostring(how))
    G.tour, G.steps = nil, {}
    if UI.frame:IsShown() then G.ShowHint(ns.state.section) end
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
    G.ShowHint(ns.state.section)
    if UI.news and UI.news:IsShown() then UI.news:Hide() end
    if not UI.frame:IsShown() then Retold_Open("", "BOOK") end
    ns.Debug("ui", "1.0 tour: " .. #steps .. " steps")
    G.Go(1)
    return true
end

-- Escape, a fight and closing the window put the tour away
-- (an open book closes first: Escape is then the book's own step back)
UI.OnEscape(function()
    if G.active and not BookOpen() then
        G.End("later")
        return true
    end
end)
ns.On("PLAYER_REGEN_DISABLED", function() if G.active then G.End("later") end end)
UI.frame:HookScript("OnHide", function() if G.active then G.End("later") end end)

-- =========================================================
-- One-time hints. when(): whether the hint has something to speak of now.
-- =========================================================
local function NoCompanions()
    return not (RetoldDB and type(RetoldDB.players) == "table" and next(RetoldDB.players))
end

local HINTS = {
    -- (0.8.3: books are moved by hand only in My own order)
    { key = "order", section = "BOOK", text = "In the Library, Arrange by My own order lets you drag a book to where you like it.",
      when = function() return #ns.GetStories() >= 2 and ns.Get("shelfSort") ~= "MANUAL" end },
    { key = "createStory", section = "ADVENTURES", text = "A run without a book has Make the book: click it and the built-in writer turns the run into a book for your shelf.",
      when = function() return ns.RunsWithoutStory and #ns.RunsWithoutStory() > 0 end },
    { key = "companion", section = "PLAYERS", text = "In a group, Add the whole party keeps everyone you played with; Add someone keeps notes on one person.",
      when = NoCompanions },
}
G.HINTS = HINTS

-- The hint that page shows now, or nil
function G.HintFor(section)
    -- 0.8.1: one helper at a time: no tip while the guide runs or a book
    -- is open (the book has the window to itself)
    if G.active or (UI.setup and UI.setup.Pending()) or (UI.welcome and UI.welcome.active) then return nil end
    if section == "BOOK" and BookOpen() then return nil end
    for _, h in ipairs(HINTS) do
        if h.section == section and ns.HintWanted(h.key) then
            local ok, yes = true, true
            if h.when then ok, yes = pcall(h.when) end
            if ok and yes then return h end
        end
    end
    return nil
end

function G.ShowHint(section)
    local had = G.hint
    local h = G.HintFor(section)
    G.hint = h and h.key or nil
    if h then
        UI.SetHint("Tip: " .. h.text)
    elseif had then
        -- the tip that was showing leaves (the page's own line, if any, comes back)
        local sec = UI.sections[section or ""]
        UI.SetHint(sec and section ~= "BOOK" and sec.hint or "")
    end
    return h
end

-- 0.8.1: a book opening takes the tip away, closing brings it back
if UI.book and UI.book.frame then
    UI.book.frame:HookScript("OnShow", function() G.ShowHint(ns.state.section) end)
    UI.book.frame:HookScript("OnHide", function() if UI.frame:IsShown() then G.ShowHint(ns.state.section) end end)
end

ns.Listen("section", function(key)
    if G.active then
        local step = G.steps[G.step]
        -- the player clicked the object the note points at: next step
        if step and step.jump == key then
            G.Go(G.step + 1)
        else
            G.Place(true)
        end
        return
    end
    G.ShowHint(key)
end)

-- a hint that was just retired leaves the page
ns.Listen("hintDone", function(key)
    if G.hint ~= key then return end
    G.hint = nil
    local sec = UI.sections[ns.state.section or ""]
    UI.SetHint(sec and ns.state.section ~= "BOOK" and sec.hint or "")
    if UI.frame:IsShown() then G.ShowHint(ns.state.section) end
end)

-- what retires them
for _, spot in pairs(R.spots) do
    spot:HookScript("OnClick", function() ns.HintDone("room") end)
end
ns.Listen("setting", function(key, value)
    if key == "shelfSort" and value == "MANUAL" then ns.HintDone("order") end
end)
ns.Listen("companionAdded", function() ns.HintDone("companion") end)
ns.Listen("companionChanged", function() if not NoCompanions() then ns.HintDone("companion") end end)
