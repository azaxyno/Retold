local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Tell it richer (1.0, mockup 10; was the Copy for AI window): the one
-- page where an adventure goes to the player's own AI and its story comes
-- back, in three steps on the Journal's paper.
--   1. Copy the adventure: the Full Log (with the story rules in front,
--      unless "My AI already has the Retold skill", remembered in
--      aiSkill) is already selected when the page opens, so it is one
--      Ctrl+C; Ctrl+C ticks the step. A log too long for most AI chats
--      offers "Copy a shorter log" right there (the Short log detail).
--   2. Paste it into your AI.
--   3. Paste the story here: UI.StoryPaste (UI_StoryImport.lua) checks it
--      at once, and "Put it in the book" replaces the book. "Keep the
--      built-in telling", Escape and closing change nothing.
-- Opens from the book menu, the Journal's run page and the "is a book
-- now" note (signal tellRicher, from Stories/BookOffer.lua).
-- UI.OpenTellRicher(adv), UI.OpenTellRicherSeason(st), UI.OpenTellRicherVolume(st),
-- UI.tellRicher (the window, for the tests).
-- =========================================================
local BIND = UI.BIND_LOOK
local WIDTH, HEIGHT = 640, 560
local f = CreateFrame("Frame", "RetoldTellRicherFrame", UIParent, UI.BACKDROP)
UI.tellRicher = f
ns.WatchFrame(f, "tell it richer")
f:SetSize(WIDTH, HEIGHT)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
f:SetFrameStrata("FULLSCREEN_DIALOG")
UI.Movable(f)
f:Hide()
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldTellRicherFrame") end
local ribbon = UI.BindInLeather(f, "window")
if ribbon then ribbon:SetTitle("Tell it richer") end
local B = BIND and BIND.border or 10
local TOP = B + (BIND and BIND.hang or 20) + 8
local L = B + 22                       -- the steps' numbers
local TX = L + 40                      -- the steps' words
local TW = WIDTH - TX - (B + 24)       -- and their width

local closeX = UI.CloseButton(f)
closeX:SetPoint("TOPRIGHT", -(B + 6), -(B + 6))
closeX:SetScript("OnClick", function() f:Hide() end)

f.sub = UI.Label(f, "")
f.sub:SetPoint("TOPLEFT", L, -TOP)
f.sub:SetWidth(WIDTH - 2 * L)
f.sub:SetJustifyH("CENTER")
f.sub:SetWordWrap(true)

-- A step: its number in a red ring (filled once done), its name and words
local DISC = "Interface\\AddOns\\Retold\\Media\\Book\\mask-round.png"
local RING = "Interface\\AddOns\\Retold\\Media\\Book\\ring.png"
local RED = { 0.56, 0.16, 0.14 }
local CREAM = { 0.98, 0.91, 0.82 }
f.steps = {}
local function Step(n, y, head, words)
    local s = {}
    -- (light words on red: kept out of the paper's ink)
    s.mark = CreateFrame("Frame", nil, f)
    s.mark.rpcNoInk = true
    s.mark:SetSize(28, 28)
    s.mark:SetPoint("TOPLEFT", L, y + 4)
    s.disc = s.mark:CreateTexture(nil, "ARTWORK")
    s.disc:SetTexture(DISC)
    s.disc:SetAllPoints(s.mark)
    s.disc:SetVertexColor(RED[1], RED[2], RED[3], 1)
    s.ring = s.mark:CreateTexture(nil, "OVERLAY")
    s.ring:SetTexture(RING)
    s.ring:SetAllPoints(s.mark)
    s.ring:SetVertexColor(RED[1], RED[2], RED[3], 1)
    s.num = UI.BookText(s.mark, "OVERLAY", "label", 12)
    s.num:SetPoint("CENTER", 0, 0)
    s.num:SetText(tostring(n))
    s.head = UI.Label(f, UI.HeadText(head), "label")
    s.head:SetPoint("TOPLEFT", TX, y)
    s.words = UI.Label(f, "|cff4b3424" .. words .. "|r")
    s.words:SetPoint("TOPLEFT", s.head, "BOTTOMLEFT", 0, -3)
    s.words:SetWidth(TW)
    s.words:SetWordWrap(true)
    function s.Done(on)
        s.done = on and true or false
        s.disc:SetShown(s.done)
        s.num:SetTextColor(s.done and CREAM[1] or RED[1], s.done and CREAM[2] or RED[2], s.done and CREAM[3] or RED[3])
    end
    s.Done(false)
    f.steps[n] = s
    return s
end

-- ---------------------------------------------------------
-- 1. Copy the adventure
-- ---------------------------------------------------------
local Y1 = -(TOP + 30)
local s1 = Step(1, Y1, "Copy the adventure", "It is already selected: press Ctrl+C.")
local copyBg = CreateFrame("Frame", nil, f, UI.BACKDROP)
copyBg:SetPoint("TOPLEFT", TX, Y1 - 40)
copyBg:SetSize(TW, 66)
UI.Skin(copyBg, "box")
local cscroll = CreateFrame("ScrollFrame", "RetoldTellRicherScroll", copyBg, "UIPanelScrollFrameTemplate")
cscroll:SetPoint("TOPLEFT", 6, -5)
cscroll:SetPoint("BOTTOMRIGHT", -26, 5)
UI.WarmScrollLater(cscroll, { gap = 4, step = 40, name = "tell it richer" })
local eb = CreateFrame("EditBox", "RetoldTellRicherBox", cscroll)
eb.rpcInkText = true
eb:SetMultiLine(true)
eb:SetMaxLetters(0)
UI.BoxFont(eb, true)
eb:SetWidth(TW - 36)
eb:SetHeight(56)
eb:SetAutoFocus(false)
cscroll:SetScrollChild(eb)
f.box = eb
eb:SetScript("OnEscapePressed", function() f:Hide() end)
-- read only: typing puts the text back, selected
eb:SetScript("OnTextChanged", function(self, userInput)
    if userInput and f.text then self:SetText(f.text); self:HighlightText() end
    cscroll:UpdateScrollChildRect()
end)
eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
copyBg:EnableMouse(true)
copyBg:SetScript("OnMouseDown", function() eb:SetFocus(); eb:HighlightText() end)

-- the size line, and Copy a shorter log when it is too long
f.size = UI.Label(f, "")
f.size:SetPoint("TOPLEFT", copyBg, "BOTTOMLEFT", 2, -5)
f.shorter = UI.adventures.Link(f, "Copy a shorter log", function()
    f.short = true
    f.Fill()
    eb:SetFocus(); eb:HighlightText()
    ns.Debug("copy", "tell it richer: a shorter log, " .. #(f.text or "") .. " letters")
end)
f.shorter:SetPoint("LEFT", f.size, "RIGHT", 8, 0)
f.shorter.tipTitle = "|cffffd100Copy a shorter log|r"
f.shorter.tipText = "The same adventure with fewer of its smaller moments, so it fits in one paste. Nothing is taken out of your recording."

-- "My AI already has the Retold skill": the log alone (remembered)
local skill = CreateFrame("CheckButton", "RetoldTellRicherSkill", f, "UICheckButtonTemplate")
skill:SetSize(20, 20)
f.skill = skill
local skillLbl = UI.Label(f, "|cff7a624aMy AI already has the Retold skill (shorter copy)|r")
skill:SetPoint("TOPLEFT", f.size, "BOTTOMLEFT", -4, -2)
skillLbl:SetPoint("LEFT", skill, "RIGHT", 1, 0)
skill:SetScript("OnEnter", function(self)
    UI.Tooltip(self, "|cffffd100My AI already has the Retold skill|r")
end)
skill:SetScript("OnLeave", UI.HideTooltip)
skill:SetScript("OnClick", function(self)
    ns.Set("aiSkill", self:GetChecked() and true or false)
    f.Fill()
    eb:SetFocus(); eb:HighlightText()
end)

-- Ctrl+C ticks step 1 and points to step 2
eb:SetScript("OnKeyDown", function(self, key)
    if key == "C" and IsControlKeyDown and IsControlKeyDown() then
        ns.Debug("copy", "tell it richer: Ctrl+C, " .. #(self:GetText() or "") .. " letters")
        f.copied = true
        s1.Done(true)
        f.ShowSize()
        UI.SetStatus("Copied. Paste it into your own storyteller, then paste its story in step 3.", "good")
    end
end)

-- ---------------------------------------------------------
-- 2. Paste it into your AI
-- ---------------------------------------------------------
local Y2 = Y1 - 40 - 66 - 50
Step(2, Y2, "Paste it into your own storyteller", "Any AI chat. Wait for its story, then copy the whole story it gives you.")

-- ---------------------------------------------------------
-- 3. Paste the story here
-- ---------------------------------------------------------
local Y3 = Y2 - 52
local s3 = Step(3, Y3, "Paste the story here", "Click below and press Ctrl+V.")
local p = UI.StoryPaste(f, TW, 100)
p.frame:SetPoint("TOPLEFT", TX, Y3 - 40)
p.onEscape = function() f:Hide() end
f.p = p

f.put, f.no = UI.StoryPasteLinks(f, p)
f.put:SetPoint("BOTTOMLEFT", TX, B + 18)
f.no:SetPoint("LEFT", f.put, "RIGHT", 16, 0)
f.keep = UI.adventures.Link(f, "Keep the built-in telling", function() f:Hide() end)
f.keep:SetPoint("LEFT", f.put, "RIGHT", 16, 0)
f.keep.tipTitle = "|cffffd100Keep the built-in telling|r"
f.keep.tipText = "Close this page. The book stays as it is, and you can tell it richer at any time."
local quiet = UI.Label(f, "|cff8f7a60Escape closes, nothing changes|r")
quiet:SetPoint("BOTTOMRIGHT", -(B + 24), B + 20)

local linksCheck = p.onCheck
p.onCheck = function(r)
    linksCheck(r)
    s3.Done(r.state ~= "empty" and not r.blocked)
    -- (Don't import takes the place of Keep the built-in telling)
    f.keep:SetShown(not f.no:IsShown())
    if r.state ~= "empty" then f.steps[2].Done(true); s1.Done(true) end
end

p.onDone = function(id, linked, how)
    f:Hide()
    UI.OpenStoryBook(id)
    if how == "gift" then
        UI.SetStatus("The book is on your Gifts shelf.", "good")
    elseif how == "free" then
        UI.SetStatus("The new telling is in the book, marked \"Told freely\".", "good")
    else
        UI.SetStatus("The new telling is in the book. The built-in one can be written again at any time.", "good")
    end
end

-- ---------------------------------------------------------
-- Filling the page
-- ---------------------------------------------------------
local MONTHS = { "January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December" }
local function Day(stamp)
    local _, m, d = tostring(stamp or ""):match("^(%d+)%-(%d+)%-(%d+)")
    if not m then return nil end
    return tonumber(d) .. " " .. (MONTHS[tonumber(m)] or "")
end

local function Plain(s) return ns.StripColors(tostring(s or "")) end

local function Limit() return ns.LOG_SIZE_BASELINE or 80000 end

function f.ShowSize()
    local kb = math.max(1, math.floor(#(f.text or "") / 1000 + 0.5))
    local fits = #(f.text or "") <= Limit()
    local said = f.copied and "Copied. " or ""
    local short = f.short and " (a shorter log)" or ""
    if fits then
        f.size:SetText("|cff2f6a2a" .. said .. kb .. " KB" .. short .. ", fits most AI chats.|r")
    else
        f.size:SetText("|cff8a2a1a" .. said .. kb .. " KB" .. short .. ", longer than most AI chats take.|r")
    end
    f.shorter:SetShown(not fits and f.canShorten and true or false)
end

-- (1.1.0: a season's book has no run: its own digest, with the story rules
-- always in front, since the season storyteller is no skill to tick)
function f.FillSeason()
    local list = type(RetoldDB) == "table" and type(RetoldDB.seasons) == "table" and RetoldDB.seasons or {}
    local text = list[f.seasonId] and ns.BuildSeasonAiText(list[f.seasonId], true)
    if not text then f:Hide() return false end
    skill:Hide(); skillLbl:Hide()
    f.canShorten = false
    f.text = text
    eb:SetText(text)
    eb:SetCursorPosition(0)
    f.ShowSize()
    ns.Debug("copy", "tell it richer: a season, " .. #text .. " letters")
    return true
end

-- (1.4: a solo volume the same way: its own log, the volume storyteller's
-- rules always in front)
function f.FillVolume()
    local vol = ns.VolumeOf and ns.VolumeOf(f.volumeId)
    local text = vol and ns.BuildVolumeAiText and ns.BuildVolumeAiText(vol, true)
    if not text then f:Hide() return false end
    skill:Hide(); skillLbl:Hide()
    f.canShorten = false
    f.text = text
    eb:SetText(text)
    eb:SetCursorPosition(0)
    f.ShowSize()
    ns.Debug("copy", "tell it richer: a volume, " .. #text .. " letters")
    return true
end

function f.Fill()
    if f.seasonId then return f.FillSeason() end
    if f.volumeId then return f.FillVolume() end
    skill:Show(); skillLbl:Show()
    local adv = f.advId and ns.FindAdventure(f.advId)
    if not adv then f:Hide() return end
    local withRules = not ns.Get("aiSkill")
    skill:SetChecked(not withRules)
    local detail = f.short and "SHORT" or nil
    local text = ns.BuildAiText(adv, withRules, detail) or ""
    -- (a shorter log is offered only when it really is shorter)
    f.canShorten = false
    if not f.short and #text > Limit() and ns.Get("logDetail") ~= "SHORT" then
        f.canShorten = #(ns.BuildAiText(adv, withRules, "SHORT") or "") < #text
    end
    f.text = text
    eb:SetText(text)
    eb:SetCursorPosition(0)
    f.ShowSize()
end

-- Opens the page on a run (the live one too)
function UI.OpenTellRicher(adv)
    if type(adv) ~= "table" or not adv.id then return end
    f.advId, f.seasonId, f.volumeId = adv.id, nil, nil
    f.short, f.copied = false, false
    local st = ns.StoryForRun and ns.StoryForRun(adv.id)
    local name = st and ns.GetBookInfo(st).name or adv.title or "This adventure"
    local place = adv.instanceName or adv.zone
    local parts = { Plain(name) }
    if place and Plain(place) ~= Plain(name) then parts[#parts + 1] = Plain(place) end
    parts[#parts + 1] = Day(adv.startDate)
    f.sub:SetText("|cff7a624a" .. table.concat(parts, ", ") .. ". Your own AI writes a richer telling of this " ..
        (st and "book" or "adventure") .. ".|r")
    f.keep:SetText(st and "Keep the built-in telling" or "Not now")
    f.keep:SetWidth(UI.ButtonWidth(f.keep))
    for _, s in ipairs(f.steps) do s.Done(false) end
    f.Fill()
    p.Reset({ page = "run", advId = adv.id })
    f:Show()
    p.Rule()
    eb:SetFocus()
    eb:HighlightText()
    ns.HintDone("createStory")
end

-- The same page for a season's book ("A Season of the Same Road")
function UI.OpenTellRicherSeason(st)
    if type(st) ~= "table" or not st.seasonId or not st.id then return end
    f.advId, f.seasonId, f.volumeId = nil, st.seasonId, nil
    f.short, f.copied = false, false
    local info = ns.GetBookInfo(st)
    f.sub:SetText("|cff7a624a" .. Plain(info.name or st.title or "A season") .. ". Your own AI writes a richer telling of this season, visit by visit.|r")
    f.keep:SetText("Keep the built-in telling")
    f.keep:SetWidth(UI.ButtonWidth(f.keep))
    for _, step in ipairs(f.steps) do step.Done(false) end
    if not f.FillSeason() then return end
    p.Reset({ page = "run", storyId = st.id })
    f:Show()
    p.Rule()
    eb:SetFocus()
    eb:HighlightText()
end

-- The same page for a solo volume's book (the pages' "Tell it richer"). A
-- telling put in goes through ns.SetStoryText, which keeps its words over
-- later rebuilds and counts the volume's new moments from it.
function UI.OpenTellRicherVolume(st)
    if type(st) ~= "table" or not st.volumeId or not st.id then return end
    f.advId, f.seasonId, f.volumeId = nil, nil, st.volumeId
    f.short, f.copied = false, false
    local info = ns.GetBookInfo(st)
    f.sub:SetText("|cff7a624a" .. Plain(info.name or st.title or "A volume") .. ". Your own AI writes a richer telling of this volume, visit by visit.|r")
    f.keep:SetText("Keep the built-in telling")
    f.keep:SetWidth(UI.ButtonWidth(f.keep))
    for _, step in ipairs(f.steps) do step.Done(false) end
    if not f.FillVolume() then return end
    p.Reset({ page = "run", storyId = st.id })
    f:Show()
    p.Rule()
    eb:SetFocus()
    eb:HighlightText()
end

-- the "is a book now" note's Tell it richer (Stories/BookOffer.lua)
ns.Listen("tellRicher", function(runId)
    local adv = runId and ns.FindAdventure(runId)
    if adv then UI.OpenTellRicher(adv) end
end)
