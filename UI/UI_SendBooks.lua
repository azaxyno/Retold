local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- "Share books for research" (1.1.0), opened from the Feedback box. Two
-- pages in one window, made for as little thinking as possible:
--   1. pick: the adventures (the ones with an AI book are ticked already,
--      else the newest), one gold button "Copy my books"; the rest of the
--      choices hide under "More choices".
--   2. steps: "1 Copy the page address" (the feedback page's Share my
--      books form, one box to paste into), "2 Copy your books", and a
--      button per further part. An addon cannot open a browser, so the
--      address is copied.
-- The text is built by Features/Sharing/BookBundle.lua. Nothing is sent
-- from here. Escape or Not now closes it and copies nothing. The copy box
-- shows exactly what is copied.
-- =========================================================
local MAX_ROWS = 40          -- the newest adventures
local MAX_PART_BUTTONS = 6   -- more than this: the text is packed, then pick fewer
local ROW_H = 24

local S = { rows = {}, picked = {}, items = {}, parts = nil }
UI.sendBooks = S

local f = CreateFrame("Frame", "RetoldSendBooksFrame", UIParent, UI.BACKDROP)
ns.WatchFrame(f, "share books window")
f:SetSize(600, 500)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
f:SetFrameStrata("DIALOG")
UI.Movable(f)
f:Hide()
S.frame = f
local ribbon = UI.BindInLeather(f, "window")
local BIND = UI.BIND_LOOK or { border = 10, hang = 20 }
local B = BIND.border
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldSendBooksFrame") end

-- The feedback page's "Share my books" form: the same place as
-- ns.FEEDBACK_URL (UI_Commands.lua), so the address is written once
function ns.ShareBooksUrl()
    local base = tostring(ns.FEEDBACK_URL or ""):gsub("/issues/new/choose/?$", ""):gsub("/issues/?$", "")
    return base .. "/issues/new?template=share_books.yml"
end

local closeX = UI.CloseButton(f)
closeX:SetPoint("TOPRIGHT", -(B + 6), -(B + 6))
closeX:SetScript("OnClick", function() f:Hide() end)

local function Pane()
    local p = CreateFrame("Frame", nil, f)
    p:SetPoint("TOPLEFT", B, -(B + BIND.hang))
    p:SetPoint("BOTTOMRIGHT", -B, B)
    return p
end
local function Text(parent, font)
    local t = UI.Label(parent, "", font or "GameFontHighlightSmall")
    t:SetJustifyH("LEFT")
    return t
end

-- =========================================================
-- Page 1: pick
-- =========================================================
local pick = Pane()
S.pick = pick
local intro = Text(pick)
intro:SetPoint("TOPLEFT", 12, -8)
intro:SetPoint("RIGHT", -36, 0)
intro:SetText("|cffb0bac5Why: the built-in writer learns only from real adventures. Seeing what happened in yours beside the book it became " ..
    "(and an AI telling, if you made one) shows what it misses, so your next books read better. Retold only copies text and sends nothing; " ..
    "you paste it on the public feedback page. Whispers, out-of-character chat and your journal are never in it.|r")

local listBg = CreateFrame("Frame", nil, pick, UI.BACKDROP)
listBg:SetPoint("TOPLEFT", 10, -66)
listBg:SetPoint("BOTTOMRIGHT", -10, 140)
UI.ApplyPanelLook(listBg)
local scroll = CreateFrame("ScrollFrame", "RetoldSendBooksScroll", listBg, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 6, -6)
scroll:SetPoint("BOTTOMRIGHT", -28, 6)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(500, 10)
scroll:SetScrollChild(content)
local empty = UI.Label(listBg, "|cff9aa5b4Nothing to hand over yet. Finished adventures and books show up here.|r", "GameFontHighlightSmall")
empty:SetPoint("CENTER")

local sizeLine = Text(pick)
sizeLine:SetPoint("BOTTOMLEFT", 14, 118)
sizeLine:SetPoint("RIGHT", -10, 0)

-- more choices (hidden until asked for)
local more = CreateFrame("Frame", nil, pick)
more:SetPoint("BOTTOMLEFT", 10, 6)
more:SetSize(420, 108)
more:Hide()
local function MakeTick(text, y)
    local cb = CreateFrame("CheckButton", nil, more, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb:SetPoint("TOPLEFT", 0, y)
    local lbl = UI.Label(more, text, "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    return cb
end
local keepTick = MakeTick("|cffd8dee9Keep other players' names (otherwise: Friend A, Friend B...)|r", 0)
local packTick = MakeTick("|cffd8dee9Pack the text smaller (fewer pastes, not readable)|r", -22)
local recallTick = MakeTick("|cffd8dee9Add the log of memories shown (numbers only, no words)|r", -44)

local function Picked()
    local out = {}
    for _, it in ipairs(S.items) do if S.picked[it.key] then out[#out + 1] = it end end
    return out
end

local function Refresh()
    local picked = Picked()
    S.parts = nil
    if #picked == 0 then
        sizeLine:SetText("|cff9aa5b4Tick at least one adventure.|r")
        S.go:Disable()
        return
    end
    sizeLine:SetText(string.format("|cffd8dee9%d adventure%s ticked.|r", #picked, #picked == 1 and "" or "s"))
    S.go:Enable()
end

local function Tags(it)
    local t = {}
    if it.hasRun then t[#t + 1] = "recording" end
    if it.built or it.saved and not it.ai then t[#t + 1] = "book" end
    if it.ai then t[#t + 1] = "|cffffd100AI book|r|cff9aa5b4" end
    return table.concat(t, " + ")
end

local function Row(i)
    local r = S.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, content)
    r:SetSize(500, ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r.cb = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
    r.cb:SetSize(22, 22)
    r.cb:SetPoint("LEFT", 2, 0)
    r.text = UI.Label(r, "", "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", r.cb, "RIGHT", 4, 0)
    r.text:SetPoint("RIGHT", -4, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    local function Toggle(on)
        if r.item then S.picked[r.item.key] = on and true or nil end
        Refresh()
    end
    r.cb:SetScript("OnClick", function(self) Toggle(self:GetChecked()) end)
    -- the whole line is the tick
    r:SetScript("OnClick", function() r.cb:SetChecked(not r.cb:GetChecked()) Toggle(r.cb:GetChecked()) end)
    S.rows[i] = r
    return r
end

local function Fill()
    S.items = {}
    for i, it in ipairs(ns.bundle.Candidates()) do
        if i > MAX_ROWS then break end
        S.items[#S.items + 1] = it
    end
    S.picked = {}
    -- ticked already: the ones told both ways, else the newest recording
    local any = false
    for _, it in ipairs(S.items) do if it.ai and it.hasRun then S.picked[it.key] = true any = true end end
    if not any then
        for _, it in ipairs(S.items) do if it.hasRun then S.picked[it.key] = true break end end
    end
    for i, it in ipairs(S.items) do
        local r = Row(i)
        r.item = it
        r.cb:SetChecked(S.picked[it.key] and true or false)
        local title = ns.StripColors(it.title)
        local day = tostring(it.date):match("^(%d+%-%d+%-%d+)") or tostring(it.date)
        r.text:SetText(string.format("|cffffd100%s|r  |cff9aa5b4%s  %s|r", title, day, Tags(it)))
        r:Show()
    end
    for i = #S.items + 1, #S.rows do S.rows[i].item = nil; S.rows[i]:Hide() end
    content:SetHeight(math.max(10, #S.items * ROW_H))
    empty:SetShown(#S.items == 0)
end

local function SetAll(fn)
    for i, it in ipairs(S.items) do
        local on = fn(it) and true or false
        S.picked[it.key] = on or nil
        S.rows[i].cb:SetChecked(on)
    end
    Refresh()
end
local withAi = UI.CreateSleekButton(more, 150, 22, "Tick the AI books", "tool")
withAi:SetPoint("TOPLEFT", 2, -72)
withAi:SetScript("OnClick", function() SetAll(function(it) return it.ai end) end)
local allBtn = UI.CreateSleekButton(more, 70, 22, "Tick all", "tool")
allBtn:SetPoint("LEFT", withAi, "RIGHT", 6, 0)
allBtn:SetScript("OnClick", function() SetAll(function() return true end) end)
local noneBtn = UI.CreateSleekButton(more, 80, 22, "Tick none", "tool")
noneBtn:SetPoint("LEFT", allBtn, "RIGHT", 6, 0)
noneBtn:SetScript("OnClick", function() SetAll(function() return false end) end)

local moreBtn = UI.CreateSleekButton(pick, 110, 22, "More choices", "tool")
moreBtn:SetPoint("BOTTOMLEFT", 10, 66)
moreBtn:SetScript("OnClick", function()
    more:SetShown(not more:IsShown())
    moreBtn:SetShown(not more:IsShown())
end)

S.go = UI.CreateSleekButton(pick, 170, 34, "Copy my books", "gold")
S.go:SetPoint("BOTTOMRIGHT", -10, 52)
local notNow = UI.CreateSleekButton(pick, 90, 24, "Not now", "tool")
notNow:SetPoint("TOPRIGHT", S.go, "BOTTOMRIGHT", 0, -8)
notNow:SetScript("OnClick", function() f:Hide() end)

-- =========================================================
-- Page 2: the steps
-- =========================================================
local steps = Pane()
steps:Hide()
S.steps = steps
local stepsHead = Text(steps, "GameFontNormalLarge")
stepsHead:SetPoint("TOPLEFT", 16, -14)
stepsHead:SetText("|cff3b2a14Two copies and you are done|r")

local function Step(n, y, text, btnText, onClick)
    local row = CreateFrame("Frame", nil, steps)
    row:SetPoint("TOPLEFT", 16, y)
    row:SetPoint("RIGHT", -16, 0)
    row:SetHeight(64)
    row.num = Text(row, "GameFontNormalHuge")
    row.num:SetPoint("TOPLEFT", 0, 0)
    row.num:SetText("|cff8a5a1c" .. n .. "|r")
    row.text = Text(row, "GameFontHighlight")
    row.text:SetPoint("TOPLEFT", 30, -2)
    row.text:SetPoint("RIGHT", -190, 0)
    row.text:SetText(text)
    row.btn = UI.CreateSleekButton(row, 170, 30, btnText, "gold")
    row.btn:SetPoint("TOPRIGHT", 0, 0)
    row.btn:SetScript("OnClick", function() onClick(row) end)
    row.done = Text(row)
    row.done:SetPoint("TOP", row.btn, "BOTTOM", 0, -3)
    return row
end

local function OpenPart(i)
    local parts = S.parts
    if not parts or not parts[i] then return end
    local where = i == 1 and "paste it in the big box on the page (Ctrl+V) and press the green button."
        or "paste it in the comment box under your issue and press Comment."
    -- one window at a time: this one steps aside while the copy box is
    -- open and comes back when it closes
    S.cameFrom = true
    f:Hide()
    UI.ShowCopyBox("|cffffd100Your books" .. (#parts > 1 and (", part " .. i .. " of " .. #parts) or "") .. "|r",
        "|cffb0bac5Selected. Press |cffffd100Ctrl+C|cffb0bac5, then " .. where .. " This is exactly what is copied.|r",
        parts[i], true)
end
S.OpenPart = OpenPart

local step1 = Step(1, -52, "|cff3b2a14Copy the page address, then paste it in your browser's address bar and press Enter.|r\n|cff6b5a45(Needs a free GitHub account. Retold cannot open a browser itself.)|r",
    "Copy the address", function(row)
        UI.AskLineCopy("|cffffd100The Share my books page|r", ns.ShareBooksUrl())
        row.done:SetText("|cff3f7a3fopened|r")
    end)
local step2 = Step(2, -132, "", "Copy my books", function(row)
    OpenPart(1)
    row.done:SetText("|cff3f7a3fopened|r")
end)
local step3 = Text(steps, "GameFontHighlight")
step3:SetPoint("TOPLEFT", 46, -214)
step3:SetPoint("RIGHT", -16, 0)
local stepsNote = Text(steps)
stepsNote:SetPoint("BOTTOMLEFT", 16, 44)
stepsNote:SetPoint("RIGHT", -16, 0)

local partBtns = {}
local function ShowSteps()
    local parts = S.parts
    step1.done:SetText("")
    step2.done:SetText("")
    step2.text:SetText("|cff3b2a14Copy your books, click the big box on that page, press Ctrl+V and then the green button.|r")
    for _, b in ipairs(partBtns) do b:Hide() end
    if #parts > 1 then
        step3:SetText("|cff8a5a1c3|r  |cff3b2a14It did not fit in one. Copy each further part and paste it as a comment under your issue:|r")
        step3:Show()
        for i = 2, #parts do
            local b = partBtns[i]
            if not b then
                b = UI.CreateSleekButton(steps, 80, 26, "", "gold")
                partBtns[i] = b
                b:SetPoint("TOPLEFT", 46 + (i - 2) * 86, -250)
                b:SetScript("OnClick", function() OpenPart(i) end)
            end
            b:SetText("Part " .. i)
            b:Show()
        end
    else
        step3:Hide()
    end
    pick:Hide()
    steps:Show()
end

S.go:SetScript("OnClick", function()
    local picked = Picked()
    if #picked == 0 then return end
    local names = keepTick:GetChecked() and "keep" or "swap"
    local pack = packTick:GetChecked() and true or false
    local recall = recallTick:GetChecked() and true or false
    local parts, who = ns.bundle.Build(picked, { names = names, pack = pack, recall = recall })
    local packedForSize = false
    if #parts > MAX_PART_BUTTONS and not pack then
        parts, who = ns.bundle.Build(picked, { names = names, pack = true, recall = recall })
        packedForSize = true
    end
    if #parts > MAX_PART_BUTTONS then
        sizeLine:SetText("|cffb5482fThat is too much for one go. Untick a few adventures and press it again.|r")
        return
    end
    S.parts = parts
    local note = {}
    if names == "swap" and #who > 0 then
        local t = {}
        for i, n in ipairs(who) do if i <= 5 then t[#t + 1] = "Friend " .. (i <= 26 and string.char(64 + i) or tostring(i)) .. " = " .. n end end
        note[#note + 1] = "|cff6b5a45Names swapped: " .. table.concat(t, ", ") .. (#who > 5 and ", ..." or "") .. " (this line is not copied).|r"
    end
    if packedForSize then note[#note + 1] = "|cff6b5a45It was a lot, so the text is packed small.|r" end
    stepsNote:SetText(table.concat(note, "\n"))
    ShowSteps()
end)

local back = UI.CreateSleekButton(steps, 90, 24, "Back", "tool")
back:SetPoint("BOTTOMLEFT", 12, 10)
back:SetScript("OnClick", function() steps:Hide() pick:Show() end)
local done = UI.CreateSleekButton(steps, 90, 24, "Done", "tool")
done:SetPoint("BOTTOMRIGHT", -12, 10)
done:SetScript("OnClick", function() f:Hide() end)

keepTick:SetScript("OnClick", function() S.parts = nil end)
packTick:SetScript("OnClick", function() S.parts = nil end)
recallTick:SetScript("OnClick", function() S.parts = nil end)

do
    local box = _G.RetoldCopyBoxFrame
    if box and box.HookScript then
        box:HookScript("OnHide", function()
            if S.cameFrom then S.cameFrom = nil; f:Show() end
        end)
    end
end
f:SetScript("OnShow", function() S.cameFrom = nil end)

function UI.OpenSendBooks()
    Fill()
    keepTick:SetChecked(false)
    packTick:SetChecked(false)
    recallTick:SetChecked(false)
    more:Hide()
    moreBtn:Show()
    steps:Hide()
    pick:Show()
    Refresh()
    if ribbon then ribbon:SetTitle("Share books for research") end
    f:Show()
end
