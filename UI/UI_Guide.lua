local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE GUIDE AND THE HINTS (0.8.0, part 7, the first visit).
--
-- The guide: a small note of paper with one gold arrow walks five steps,
-- only the basics (0.8.3, the author, 3 Dec: short and to the point):
-- record an adventure (the quill), make the book (it opens the Journal),
-- the Library (the bookcase), read a book (it opens the example book) and
-- Companions (it opens them). The author, 3 Dec, after a try: the guide
-- shows the Journal and a book open, not only an arrow at them. The first
-- two carry a small example of the note the game really shows then
-- (UI.note.Sample, the same words as the real one). An example book, a
-- dungeon tale with your own character in it, stands on the top board
-- while it runs and is never saved (Stories/FirstVisit.lua); while it is
-- open the note stands beside it and says who is on its first page.
--   It starts by itself after the very first signing of the letter, and
--   once more at most if it was put off. "Skip" and "Done" end
--   it for the whole account (0.8.3: the one way out on the note; no
--   "Later" beside it). Escape, a fight or closing the window put it
--   away, and nothing of it is left behind.
--   "Show the guide again": Options > About.
--
-- The hints: one line at the foot of the page it belongs to, until the
-- player has done what it speaks of.
--
-- The note's paper, inks and arrow: the theme's `sheet`.
--   UI.StartGuide(again)   again = the player asked for it
--   UI.OfferGuide()        after the first signing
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
note.skip.tipText = "Ends the guide for good. Options (the brass key) > About shows it again."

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
-- The five steps. section: the page the step opens (BOOK is the study).
-- target(): the frame the arrow points at, or nil (then the note waits at
-- the foot of the window). where: the note stands ABOVE, BELOW or RIGHT of
-- its target. open(): what the step opens in the study (the example book).
-- =========================================================

local function ExampleSpine()
    local S = UI.shelf
    for _, b in ipairs((S and S.spines) or {}) do
        if b:IsShown() and b.open and b.open.id == ns.EXAMPLE_ID then return b end
    end
    return nil
end

-- Example of the note shown when an adventure becomes a book by itself
-- (Stories/BookOffer.lua; ns.DUNGEON_ASK and ns.BOOK_ASK stay for opt-in asking)
local function BookWrittenExample()
    return { kind = "bookWritten",
        say = "|cffeceff1Wailing Caverns|r earned its binding, and now stands on your shelf.",
        buttons = { { label = "Open it" }, { label = "Forget", notNow = true } } }
end

local STEPS = {
    { section = "BOOK", where = "ABOVE", target = function() return UI.quill end, title = "Record an adventure",
      text = "Dungeons and longer adventures with a party are kept quietly in the background. Click the quill any time to start a solo tale by hand (Options > Recording can ask first). When a run ends, a short note lets you open or forget the book:",
      example = BookWrittenExample },
    { section = "ADVENTURES", title = "Make the book",
      text = "This is the Journal, the open ledger: every adventure you keep lives here, and worthy runs bind themselves into books on your shelf with a note to Open it, Tell it richer, or Forget:",
      example = BookWrittenExample },
    -- (0.8.3 test: above the bookcase there is no room, and below it the
    -- note covered the unfinished books: it stands beside the bookcase)
    { section = "BOOK", where = "RIGHT", target = function() return UI.shelf and UI.shelf.caseBtn end, title = "The Library",
      text = "Your books stand in the bookcase. Click it to see them all, shelved by place." },
    { section = "BOOK", where = "BELOW", inset = 0.4, target = ExampleSpine, title = "Read a book",
      text = "Click a book to open it. This one is an example: it leaves when the guide ends.",
      open = function() G.OpenExample() end },
    { section = "PLAYERS", title = "Companions",
      text = "These are your Companions, the people you travel with. What you note about them comes back in your books." },
}
-- While the example book is open, the note stands beside it with this
G.BESIDE_BOOK = { title = "Read a book",
    text = "Your books open like this one, an example that leaves when the guide ends. On its first page you stand in the middle with your party: in colour the friends the game saw up close, in plain ink the ones it did not." }
G.STEPS = STEPS
G.steps = STEPS   -- the steps being walked (1.0: or a letter's own, G.Tour)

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

-- Takes the example book off its shelf and opens it at its first page
-- (the party scene), as a click on it would
function G.OpenExample()
    local spine = ExampleSpine()
    if spine and UI.motion and UI.motion.Dust then pcall(UI.motion.Dust, spine) end
    local B = UI.storyBook
    if B and B.OpenBook then
        B.OpenBook({ kind = "story", id = ns.EXAMPLE_ID })
    elseif UI.OpenStoryBook then
        UI.OpenStoryBook(ns.EXAMPLE_ID)
    end
    -- past the cover, once it is on the desk
    local function Past()
        local K = UI.book
        local open = ns.state.bookOpen
        if G.active and K and K.state == "FRONT" and K.OpenCover and open and open.id == ns.EXAMPLE_ID then
            pcall(K.OpenCover, "FRONT")
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.9, Past) else Past() end
    ns.SelfCheckSeen("guide", "example book opened by the guide")
end

-- The example book is the open one
local function ExampleOpen()
    local open = ns.state.bookOpen
    return BookOpen() and open and open.id == ns.EXAMPLE_ID or false
end

-- Writes a step (or the words beside the book) on the note and sizes it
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

-- 0.8.3 (the author): while the example book is open, the note stands
-- beside it, at the window's lower right, and says who is on its first
-- page; closing the book brings the step back
function G.Beside()
    G.placedOn = "beside"
    G.Fill(G.BESIDE_BOOK)
    Bob(false)
    arrow:Hide()
    local K = UI.book
    local over = K and K.frame and (K.frame:GetFrameLevel() or 0) + 60 or 0
    note:SetFrameLevel(math.max(base + 120, over))
    note:ClearAllPoints()
    note:SetPoint("BOTTOMRIGHT", UI.frame, "BOTTOMRIGHT", -18, 40)
    note:Show()
    ns.SelfCheckSeen("guide", "party note beside the example book")
end

-- While the guide runs, a quiet look four times a second keeps the note
-- by its target (a list that was redrawn, a resized window). An open book
-- has the window to itself: the note waits until it is closed (the
-- example book keeps it beside it).
function G.Follow()
    if not G.active then return end
    if BookOpen() then
        if ExampleOpen() then
            if G.placedOn ~= "beside" then G.Beside() end
        elseif note:IsShown() then
            Bob(false)
            arrow:Hide()
            note:Hide()
            G.placedOn = false
        end
        return
    end
    if G.placedOn == "beside" then
        note:SetFrameLevel(base + 120)
        G.Fill(G.steps[G.step])
        G.placedOn = false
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

-- how: "done", "skipped", or "later" (put away: nothing is written)
function G.End(how)
    if not G.active then return end
    G.active = false
    G.driver:Hide()
    Bob(false)
    arrow:Hide()
    note:Hide()
    G.placedOn = nil
    if R.SetLeafFoot then R.SetLeafFoot(0) end
    -- the example book goes back on its shelf, and then away
    local open = ns.state.bookOpen
    if UI.ShelveBook and BookOpen() and open and open.id == ns.EXAMPLE_ID then pcall(UI.ShelveBook) end
    ns.ShowExample(false)
    -- (Done on the last page: back to the study, where it all began)
    if how == "done" and UI.frame:IsShown() and ns.state.section ~= "BOOK" then UI.ShowSection("BOOK") end
    -- (a letter's tour is not the guide: it leaves the guide as it was)
    if (how == "done" or how == "skipped") and not G.tour then
        ns.GuideEnd(how)
        -- (1.0: a letter for everyone waits for the first visit's guide,
        -- then comes right after it)
        if UI.ShowNews and C_Timer and C_Timer.After then
            C_Timer.After(0.5, function()
                if UI.frame:IsShown() and not G.active and ns.WhatsNewToShow() then UI.ShowNews(false) end
            end)
        end
    end
    if G.tour then ns.Debug("ui", "1.0 tour " .. tostring(how)) end
    G.tour, G.steps = nil, STEPS
    G.ShowHint(ns.state.section)
    return true
end

note.next:SetScript("OnClick", function() G.Go(G.step + 1) end)
note.skip:SetScript("OnClick", function() G.End("skipped") end)

-- again: the player asked for it (it is not counted as an offer, and it
-- never makes the guide come back by itself)
function UI.StartGuide(again)
    if G.active then return true end
    if InCombatLockdown and InCombatLockdown() then
        if again then print("|cffffd100Retold|r The guide waits until you leave combat. Ask for it again then.") end
        return false
    end
    if UI.setup and UI.setup.frame:IsShown() then return false end
    if not again then ns.GuideOffered() end
    G.steps, G.tour = STEPS, nil
    G.auto = not again
    G.asked = true
    G.active = true
    G.ShowHint(ns.state.section)   -- (the tip leaves: one helper at a time)
    ns.ShowExample(true)
    if UI.news and UI.news:IsShown() then UI.news:Hide() end
    if not UI.frame:IsShown() then Retold_Open("", "BOOK") end
    G.Go(1)
    return true
end

-- 1.0 (O3): a letter's "Show me": one step per new thing it names (a
-- list of steps like STEPS). No example book; it never counts as the
-- guide, and Escape, a fight or closing put it away like the guide.
function G.Tour(steps)
    if G.active or type(steps) ~= "table" or #steps == 0 then return false end
    if InCombatLockdown and InCombatLockdown() then
        print("|cffffd100Retold|r The tour waits until you leave combat.")
        return false
    end
    if UI.setup and UI.setup.frame:IsShown() then return false end
    G.steps, G.tour = steps, true
    G.asked = true
    G.active = true
    G.ShowHint(ns.state.section)
    if UI.news and UI.news:IsShown() then UI.news:Hide() end
    if not UI.frame:IsShown() then Retold_Open("", "BOOK") end
    ns.Debug("ui", "1.0 tour: " .. #steps .. " steps")
    G.Go(1)
    return true
end

-- After the very first signing of the letter
function UI.OfferGuide()
    if ns.GuideState() ~= "new" then return false end
    if UI.StartGuide(false) then return true end
    -- it could not start now (a fight): that was its first offer, and it
    -- comes once more the next time the window opens
    ns.GuideOffered()
    return false
end

-- Put off once: it comes back the first time the window opens in a
-- later session
UI.frame:HookScript("OnShow", function()
    if G.asked or G.active or ns.GuideState() ~= "later" then return end
    if UI.setup and UI.setup.Pending() then return end
    -- (the What's new page comes first; the guide waits for the next time)
    if ns.WhatsNewToShow() then return end
    G.asked = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.3, function() if UI.frame:IsShown() then UI.StartGuide(false) end end)
    end
end)

-- Escape, a fight and closing the window put the guide away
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
    if G.active or (UI.setup and UI.setup.Pending()) then return nil end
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
