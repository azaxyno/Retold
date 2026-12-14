local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The Journal's right page (0.8.3): the chosen run at a glance. Its head
-- (icon, name, kind, day, time of day, length, the counts), Who was there
-- (class colours), Moments (your marks first with a red ribbon, the
-- automatic ones with a small ring, each with the real words said around
-- it, through MarkWords), What happened, and the run's book behind one
-- link in red ink. The bottom corners: Tell it richer... and Delete run.
-- UI_Adventures.lua owns the page (UI.adventures) and calls A.FillPage and
-- A.LayoutBody.
-- =========================================================
local A = UI.adventures
local MEDIA = "Interface\\AddOns\\Retold\\Media\\Book\\"

-- ---------------------------------------------------------
-- The right page: the chosen run at a glance
-- ---------------------------------------------------------
A.right = CreateFrame("Frame", nil, A.recView)
A.right:SetPoint("TOPLEFT", A.list, "TOPRIGHT", 10, 0)
A.right:SetPoint("BOTTOMRIGHT", 0, 0)

A.hero = CreateFrame("Frame", nil, A.right)
A.hero:SetHeight(60)
A.hero:SetPoint("TOPLEFT", 0, 0)
A.hero:SetPoint("TOPRIGHT", 0, 0)
do
    local iconFrame = CreateFrame("Frame", nil, A.hero, UI.BACKDROP)
    iconFrame:SetSize(46, 46)
    iconFrame:SetPoint("TOPLEFT", 2, -2)
    UI.Skin(iconFrame, "iconFrame")
    A.heroIcon = iconFrame:CreateTexture(nil, "ARTWORK")
    A.heroIcon:SetPoint("TOPLEFT", 2, -2)
    A.heroIcon:SetPoint("BOTTOMRIGHT", -2, 2)
    A.heroIcon:SetTexture(UI.ICONS.ADVENTURES); A.heroIcon:SetTexCoord(ns.IconCoords(UI.ICONS.ADVENTURES))
    local function HeroLine(template, below)
        local fs = A.hero:CreateFontString(nil, "OVERLAY", template)
        if below then fs:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -2) else fs:SetPoint("TOPLEFT", iconFrame, "TOPRIGHT", 10, 0) end
        fs:SetWidth(200)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    A.heroTitle = HeroLine("GameFontNormalLarge")
    A.heroMeta = HeroLine("GameFontHighlightSmall", A.heroTitle)
    A.heroStats = HeroLine("GameFontHighlightSmall", A.heroMeta)
    A.heroRule = A.right:CreateTexture(nil, "ARTWORK")
    A.heroRule:SetTexture(UI.SOLID_TEX)
    A.heroRule:SetVertexColor(0.36, 0.23, 0.10, 0.45)
    A.heroRule:SetHeight(1)
    A.heroRule:SetPoint("TOPLEFT", A.hero, "BOTTOMLEFT", 0, -4)
    A.heroRule:SetPoint("TOPRIGHT", A.hero, "BOTTOMRIGHT", 0, -4)
end

-- the bottom corners: Tell it richer... and Delete run
A.copyLink = A.Link(A.right, "Tell it richer...", function()
    local adv = UI.GetSelectedAdventure()
    if adv and UI.OpenTellRicher then UI.OpenTellRicher(adv) end
end)
A.copyLink:SetPoint("BOTTOMLEFT", 0, 4)
A.copyLink.tipTitle = "|cffffd100Tell it richer|r"
A.copyLink.tipText = "Copy this adventure for your own AI and put the story it writes into the book, all on one page."
-- the run's map (also from its book)
A.wayLink = A.Link(A.right, "See the way", function()
    local adv = UI.GetSelectedAdventure()
    if adv and UI.OpenWay then UI.OpenWay(adv) end
end)
A.wayLink:SetPoint("LEFT", A.copyLink, "RIGHT", 14, 0)
A.wayLink.tipTitle = "|cffffd100See the way|r"
A.wayLink.tipText = "The adventure's map: your roads, stops and the places things happened."
-- (1.0.1: Delete... offers the book, the run, or both; each asks first)
A.delBtn = A.Link(A.right, "|cffa0302aDelete...|r", function(self)
    local adv = UI.GetSelectedAdventure()
    if adv and ns.StoryForRun(adv.id) then A.RunMenu(self, adv, true) else A.DeleteSelected() end
end)
A.delBtn:SetPoint("BOTTOMRIGHT", 0, 4)
A.delBtn.tipTitle = "|cffff6b6bDelete...|r"
A.delBtn.tipText = "Delete this adventure's book, the adventure, or both. The book asks once, the adventure asks twice (the Delete key deletes the adventure)."

A.body = CreateFrame("ScrollFrame", "RetoldAdvBodyScroll", A.right, "UIPanelScrollFrameTemplate")
A.body:SetPoint("TOPLEFT", A.heroRule, "BOTTOMLEFT", 0, -10)
A.body:SetPoint("BOTTOMRIGHT", -24, 30)
A.bodyChild = CreateFrame("Frame", nil, A.body)
A.bodyChild:SetSize(300, 10)
A.body:SetScrollChild(A.bodyChild)

local function Text(template)
    local fs = A.bodyChild:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    if fs.SetSpacing then fs:SetSpacing(2) end
    return fs
end
A.whoHead = Text("GameFontNormal")
A.whoHead:SetText("|cff8a2a1aWho was there|r")
A.whoText = Text()
A.momHead = Text("GameFontNormal")
A.momHead:SetText("|cff8a2a1aMoments|r")
A.momMore = Text("GameFontHighlightSmall")
A.whatHead = Text("GameFontNormal")
A.whatHead:SetText("|cff8a2a1aWhat happened|r")
A.whatText = Text()

-- the one main action, "Read the book": written in the Journal's red
-- heading ink with its thin line under it, like every link on paper
-- (0.8.3: no more red plate and wax seal, which looked pasted on)
A.seal = UI.CreateSleekButton(A.bodyChild, 120, 24, "Read the book", "danger")
do
    local s = A.seal
    s.label:SetFontObject("GameFontNormal")
    s.rpcLabelSized = true
    s:SetWidth(math.ceil((s.label:GetStringWidth() or 90) + 16))
    s.tipTitle = "|cffffd100Read the book|r"
    s:SetScript("OnClick", function(self)
        local adv = UI.GetSelectedAdventure()
        -- (1.0.1: a run without a book asks how to write it)
        if adv and adv.capture == "quiet" and not ns.StoryForRun(adv.id) then
            -- (1.1.0: a run kept quiet: its book is made on a click)
            local id, why = ns.MakeQuietBook(adv.id)
            if id and UI.OpenChronicle then UI.OpenChronicle(id) elseif not id then UI.SetStatus(why or "No book was made.", "error") end
        elseif adv and not ns.StoryForRun(adv.id) then A.CreateMenu(self, adv) else A.ReadBook(adv) end
    end)
end
A.sealNote = Text("GameFontHighlightSmall")

-- One marked moment on the right page: a red ribbon (yours) or a small
-- open ring (automatic), where and when, then the moment in words
local function MomentRow(i)
    local r = A.moms[i]
    if r then return r end
    r = CreateFrame("Frame", nil, A.bodyChild)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetPoint("TOPLEFT", 0, 0)
    r.when = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.when:SetPoint("TOPLEFT", 20, 0)
    r.when:SetJustifyH("LEFT")
    r.when:SetWordWrap(false)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetPoint("TOPLEFT", r.when, "BOTTOMLEFT", 0, -2)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(true)
    A.moms[i] = r
    return r
end

-- The right page's parts stacked from the top, each at its height
function A.LayoutBody()
    local w = math.floor((A.rightW or A.right:GetWidth() or 0) - 30)
    if w < 80 then w = 300 end
    A.bodyChild:SetWidth(w)
    local y = 0
    local function Put(obj, h, x, gap)
        obj:ClearAllPoints()
        obj:SetPoint("TOPLEFT", x or 0, -y)
        y = y + math.ceil(h) + (gap or 0)
    end
    local function PutText(fs, gap, x)
        if not fs:IsShown() then return end
        fs:SetWidth(w - (x or 0))
        Put(fs, fs:GetStringHeight() or 12, x, gap)
    end
    PutText(A.whoHead, 4); PutText(A.whoText, 12)
    PutText(A.momHead, 6)
    for _, r in ipairs(A.moms) do
        if r:IsShown() then
            r:SetWidth(w)
            r.when:SetWidth(w - 20)
            r.text:SetWidth(w - 20)
            local h = (r.when:GetStringHeight() or 10) + 2 + (r.text:GetStringHeight() or 12)
            r:SetHeight(math.ceil(h))
            Put(r, h, 0, 8)
        end
    end
    PutText(A.momMore, 10, 20)
    PutText(A.whatHead, 4); PutText(A.whatText, 16)
    if A.seal:IsShown() then Put(A.seal, A.seal:GetHeight(), 0, 6) end
    PutText(A.sealNote, 4)
    A.bodyChild:SetHeight(math.max(10, y))
end

-- ---------------------------------------------------------
-- The right page's words
-- (a telling in character later words these lines only: the counts, the
-- day as a time of day, the moments through MarkWords)
-- ---------------------------------------------------------
local function TimeOfDay(t)
    local d = t and date and date("*t", t)
    if type(d) ~= "table" then return nil end
    local h = d.hour or 12
    return (h >= 5 and h < 12) and "morning" or (h >= 12 and h < 17) and "afternoon" or (h >= 17 and h < 21) and "evening" or "night"
end

local COUNT_WORDS = { Foes = { "foe", "foes" }, Quests = { "quest", "quests" }, Deaths = { "fall", "falls" },
    Shots = { "picture", "pictures" }, Bosses = { "boss", "bosses" }, Wipes = { "wipe", "wipes" } }
local function Counts(adv)
    local bits = {}
    for _, h in ipairs(ns.GetRunHeroStats(adv)) do
        local n = tonumber(h.value) or 0
        if h.label == "Levels" then
            local lv = ns.GetRunLevels(adv)
            if lv then bits[#bits + 1] = "level " .. lv:gsub(" %-> ", " to ") end
        elseif COUNT_WORDS[h.label] then
            bits[#bits + 1] = n .. " " .. COUNT_WORDS[h.label][n == 1 and 1 or 2]
        end
    end
    return table.concat(bits, ", ")
end
-- (0.8.3: the map's Places page says the same counts the same way)
UI.RunCounts = Counts

-- A name as the page writes it: the first name, in its class colour
local function NameColours(adv)
    local by = {}
    for _, p in ipairs(type(adv.participants) == "table" and adv.participants or {}) do
        if type(p) == "table" and type(p.name) == "string" and p.classFile then
            by[p.name] = p.classFile
            local first = p.name:match("^(%S+)")
            if first and by[first] == nil then by[first] = p.classFile end
        end
    end
    return function(n)
        n = tostring(n or "")
        local first = n:match("^(%S+)") or n
        local cls = by[n] or by[first]
        return cls and ns.ColorizeClass(first, cls) or ("|cff3a2a1a" .. first .. "|r")
    end
end

local function Joined(list)
    if #list <= 1 then return list[1] or "" end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- What happened, in a line or two: who fell, the level, the quests
function A.WhatHappened(adv)
    local bits = {}
    local kills = {}
    for _, b in ipairs(adv.bossKills or {}) do kills[#kills + 1] = ns.StripColors(tostring(b)) end
    if #kills > 3 then kills = { kills[1], kills[2], (#kills - 2) .. " more" } end
    if #kills > 0 then bits[#bits + 1] = Joined(kills) .. " fell." end
    local _, gained = ns.GetRunLevels(adv)
    if gained > 0 and adv.levelEnd then bits[#bits + 1] = "Level " .. adv.levelEnd .. " reached." end
    local q = tonumber(adv.questsDone) or 0
    if q > 0 then bits[#bits + 1] = q .. (q == 1 and " quest done." or " quests done.") end
    local w = tonumber(adv.wipes) or 0
    if w > 0 then bits[#bits + 1] = w .. (w == 1 and " wipe." or " wipes.") end
    if #bits == 0 then
        local f = tonumber(adv.foesDefeated) or 0
        bits[1] = f > 0 and (f .. (f == 1 and " foe beaten." or " foes beaten.")) or "A quiet road so far."
    end
    return table.concat(bits, " ")
end

-- Why a run was kept quiet, in plain words: the reason code the gate
-- saved on the run (run.captureWhy, Stories/BookOffer.lua). Older runs
-- have none and keep the generic line. Plain ASCII, no dashes.
local WHY_LINES = {
    door_peek = "Short visit, no lord fell: under ten minutes inside.",
    dungeon_thin = "Quiet clear: no lord fell and no hard fight.",
    repeat_quiet = "Back again within a day: told with your season.",
    ramp_quiet = "Back again within hours, and quiet: waiting under Not bound.",
    empty = "Too little was recorded here for a book.",
    party_short = "Short outing: under your minimum time together.",
    party_thin = "Quiet outing: not enough happened for a book of its own.",
    party_afk = "Nothing recorded during this outing.",
    raid_same_lockout = "Same raid lockout again: waiting under Not bound.",
    raid_repeat_quiet = "A routine return to the raid: waiting under Not bound.",
}
A.WHY_LINES = WHY_LINES

-- The plain-English reason for a quiet run, or nil (older run, or a code
-- this table does not know). Shows the reason once in the self-check.
function A.QuietReason(adv)
    local code = type(adv) == "table" and adv.captureWhy or nil
    local line = type(code) == "string" and WHY_LINES[code] or nil
    if line and ns.SelfCheckSeen then ns.SelfCheckSeen("journal kept quiet reason", line) end
    return line
end

function A.FillPage(adv, isLive)
    if not adv then
        A.heroIcon:SetTexture(UI.ICONS.ADVENTURES); A.heroIcon:SetTexCoord(ns.IconCoords(UI.ICONS.ADVENTURES))
        A.heroTitle:SetText("|cff3a2a1aNo adventure chosen|r")
        A.heroMeta:SetText("|cff7a6a50Walk into a dungeon, or start writing on the left.|r")
        A.heroStats:SetText("")
        for _, fs in ipairs({ A.whoHead, A.whoText, A.momHead, A.momMore, A.whatHead, A.whatText, A.sealNote }) do fs:Hide() end
        for _, r in ipairs(A.moms) do r:Hide() end
        A.seal:Hide()
        A.copyLink:Hide(); A.wayLink:Hide(); A.delBtn:Hide()
        return
    end
    A.heroIcon:SetTexture(ns.GetAdventureIcon(adv)); A.heroIcon:SetTexCoord(ns.IconCoords(ns.GetAdventureIcon(adv)))
    A.heroTitle:SetText("|cff3a2a1a" .. ns.StripColors(tostring(adv.title or "Adventure")) .. "|r")
    local meta = { ns.GetRunKindLabel(adv) }
    local day = ns.ShortDay(adv.startDate or "")
    if day ~= "" then meta[#meta + 1] = day end
    meta[#meta + 1] = TimeOfDay(adv.startTime or ns.StampTime(adv.startDate))
    meta[#meta + 1] = ns.FormatDuration(ns.GetRunDuration(adv))
    if adv.interrupted then meta[#meta + 1] = "cut short" end
    A.heroMeta:SetText("|cff7a6a50" .. table.concat(meta, ", ") .. "|r")
    local counts = Counts(adv)
    A.heroStats:SetText(counts ~= "" and ("|cff7a6a50" .. counts .. "|r") or "|cff9a8a70Nothing counted yet|r")

    -- Who was there
    local name = NameColours(adv)
    local who = {}
    for _, p in ipairs(ns.MergedRoster and ns.MergedRoster(adv.participants) or {}) do
        who[#who + 1] = p.classFile and ns.ColorizeClass(p.name, p.classFile) or ("|cff3a2a1a" .. p.name .. "|r")
    end
    A.whoHead:SetShown(#who > 0)
    A.whoText:SetShown(#who > 0)
    A.whoText:SetText(table.concat(who, "|cff3a2a1a, |r"))

    -- Moments: yours first, each with the real words said around it
    local marks = ns.MarkList(adv)
    local shown = 0
    for i, h in ipairs(marks) do
        if i > A.MOMENTS_SHOWN then break end
        local g = ns.MarkGlance(h, name)
        if g then
            shown = shown + 1
            local r = MomentRow(shown)
            if g.own then
                r.icon:SetTexture(MEDIA .. "icon-bookmark.png")
                r.icon:SetSize(12, 16)
                r.icon:SetVertexColor(0.78, 0.22, 0.18, 1)
            else
                r.icon:SetTexture(MEDIA .. "ring.png")
                r.icon:SetSize(11, 11)
                r.icon:SetVertexColor(0.55, 0.42, 0.25, 1)
            end
            r.when:SetText("|cff7a6a50" .. (g.when or (g.own and "Your mark" or "A moment")) .. "|r")
            local words = {}
            if g.lead then words[#words + 1] = "|cff3a2a1a" .. g.lead .. "|r" end
            if g.quote then words[#words + 1] = (g.who or "") .. "|cff3a2a1a: \"" .. g.quote .. "\"|r" end
            if g.note then words[#words + 1] = "|cff5a3a1a\"" .. g.note .. "\"|r" end
            r.text:SetText(#words > 0 and table.concat(words, " ") or "|cff7a6a50Marked.|r")
            r:Show()
        end
    end
    for i = shown + 1, #A.moms do A.moms[i]:Hide() end
    local more = #marks - shown
    A.momHead:Show()
    if shown == 0 then
        A.momMore:SetText(isLive and "|cff7a6a50Nothing marked yet. Click the quill on screen, or press the Mark key, when something happens.|r"
            or "|cff7a6a50No moments were marked in this adventure.|r")
        A.momMore:Show()
    else
        A.momMore:SetShown(more > 0)
        A.momMore:SetText("|cff7a6a50and " .. more .. " more in the book|r")
    end

    -- What happened
    A.whatHead:Show()
    A.whatText:Show()
    A.whatText:SetText("|cff3a2a1a" .. A.WhatHappened(adv) .. "|r")

    -- Its book
    local st = not isLive and ns.StoryForRun(adv.id)
    A.sealNote:Hide()
    if isLive then
        A.seal:Hide()
        A.sealNote:SetText("|cff7a6a50The book is written when you finish.|r")
        A.sealNote:Show()
    elseif st then
        A.seal:Show()
        A.seal:SetText("Read the book")
        A.seal.tipTitle = "|cffffd100Read the book|r"
        A.seal.tipText = "Opens its book: " .. ns.StripColors(ns.GetBookInfo(st).name or "") .. "."
    elseif adv.capture == "quiet" and ns.BookWorthy(adv) then
        local why = A.QuietReason(adv)
        A.seal:Show()
        A.seal:SetText("Make the book")
        A.seal.tipTitle = "|cffffd100Make the book|r"
        A.seal.tipText = (why or "This adventure was kept quiet: not enough happened for a book by itself.") .. " The built-in writer tells it now."
        if why then
            A.sealNote:SetText("|cff7a6a50" .. why .. "|r")
            A.sealNote:Show()
        end
    elseif ns.BookWorthy(adv) then
        A.seal:Show()
        A.seal:SetText("Create book")
        A.seal.tipTitle = "|cffffd100Create book|r"
        A.seal.tipText = "Quick: the built-in writer tells it at once. Richer: your own AI tells it (Tell it richer)."
        -- 1.2: with Automatic books off, a kept run says its book is made from here
        if adv.capture == "kept" and not ns.Get("autoBook") then
            local line = "This one is worth a book. Make it here with Create book."
            A.sealNote:SetText("|cff7a6a50" .. line .. "|r")
            A.sealNote:Show()
            if ns.SelfCheckSeen then ns.SelfCheckSeen("journal kept no book line", line) end
        end
    else
        A.seal:Hide()
        A.sealNote:SetText("|cff7a6a50" .. (A.QuietReason(adv) or "Too little happened in this adventure for a book.") .. "|r")
        A.sealNote:Show()
    end
    -- (1.0.1: what the AI link does, in words)
    A.copyLink:SetText(st and not st.quick and "Tell it again..." or "Tell it richer...")
    A.copyLink:SetWidth(UI.ButtonWidth and UI.ButtonWidth(A.copyLink) or A.copyLink:GetWidth())
    A.seal:SetWidth(math.ceil((A.seal.label:GetStringWidth() or 90) + 16))
    A.copyLink:Show()
    A.wayLink:Show()
    A.delBtn:SetShown(not isLive)
end

-- =========================================================
-- 1.0.1 (the author 5 Dec, the Journal's run list): every run's book choices in
-- one place. Create book asks how: Quick (the built-in writer) or Richer
-- (your own AI, Tell it richer). A run with a book can get its AI
-- telling too, and its book or the run itself can be deleted right here
-- (each asks first; Keep is the real no).
-- =========================================================
function A.CreateMenu(anchor, adv)
    if type(adv) ~= "table" then return end
    UI.OpenMenu(anchor, {
        { text = "Create the book", head = true },
        { text = "Quick: the built-in writer", fn = function() A.ReadBook(adv) end },
        { text = "Richer: with your own AI...", fn = function() if UI.OpenTellRicher then UI.OpenTellRicher(adv) end end },
    }, { width = 230 })
end

-- Delete the adventure and its book together (asks twice)
function A.DeleteBoth(adv)
    local st = adv and ns.StoryForRun(adv.id)
    if not st then return A.DeleteRun(adv) end
    local name = ns.StripColors(tostring(adv.title or "Adventure"))
    A.AskTwice("|cffffd100Delete \"" .. name .. "\" and its book?|r\n|cffd7c4a3Neither can be brought back.|r",
        "|cffffd100Really delete the adventure and its book?|r\n|cffd7c4a3Once the adventure is gone, no new book can be made from it.|r",
        "|cffff6b6bDelete both|r", function()
            local ok, why = ns.DeleteRun(adv.id)
            if not ok then UI.SetStatus(why, "error") return end
            ns.DeleteStory(st.id)
            if ns.state.selectedAdventureId == adv.id then ns.state.selectedAdventureId = nil end
            UI.SetStatus(name .. " and its book deleted.", "good")
            UI.RefreshAdventuresTab()
        end)
end

function A.DeleteRun(adv)
    if type(adv) ~= "table" then return end
    ns.state.selectedAdventureId = adv.id
    A.DeleteSelected()
end

function A.DeleteBook(adv)
    local st = adv and ns.StoryForRun(adv.id)
    if st and UI.storyBook and UI.storyBook.DeleteStory then UI.storyBook.DeleteStory(st) end
end

-- The menu on a run (right-click its line, or Delete... on its page)
function A.RunMenu(anchor, adv, onlyDelete)
    if type(adv) ~= "table" then return end
    local st = ns.StoryForRun(adv.id)
    local items = {}
    if not onlyDelete then
        if st then
            items[#items + 1] = { text = "Read the book", fn = function() UI.OpenChronicle(st.id) end }
            items[#items + 1] = { text = st.quick and "Tell it richer with your own AI..." or "Tell it again with your own AI...",
                fn = function() if UI.OpenTellRicher then UI.OpenTellRicher(adv) end end }
        elseif ns.BookWorthy(adv) then
            items[#items + 1] = { text = "Create book: quick (built-in writer)", fn = function() A.ReadBook(adv) end }
            items[#items + 1] = { text = "Create book: richer (your own AI)...", fn = function() if UI.OpenTellRicher then UI.OpenTellRicher(adv) end end }
        end
    end
    if st then items[#items + 1] = { text = "|cffff8a8aDelete the book|r", fn = function() A.DeleteBook(adv) end } end
    items[#items + 1] = { text = "|cffff8a8aDelete the adventure|r", fn = function() A.DeleteRun(adv) end }
    if st then items[#items + 1] = { text = "|cffff8a8aDelete the adventure and its book|r", fn = function() A.DeleteBoth(adv) end } end
    UI.OpenMenu(anchor, items, { width = 250, up = onlyDelete })
end
