local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- BRING IN A STORY ON THE OPEN BOOK (1.4 window, wave 3, package 3E).
-- What the rail's "Bring in a story" tab opens while the new study is on:
--   * the left page: what it is, in two short sentences; the adventure it
--     is for (newest first, or the one the door was given); two word
--     links that put the Full Log and the story template in the copy box
--     (RetoldCopyBoxFrame);
--   * the right page: the paste box and its check (UI.StoryPaste,
--     UI_StoryImport.lua: the same reading, the same messages for the
--     wrong book, an older template or nothing pasted), then "Make it the
--     book" and "Not now". A story put in replaces the built-in telling
--     exactly as the Import page and Tell it richer do; "Write it again
--     with the built-in writer" stays in the book's menu.
-- The player's own storyteller is named so; no head or first line here
-- names AI. Nothing is saved until "Make it the book" is clicked; Escape
-- and "Not now" change nothing.
--   UI.OpenImportPlace(storyId)  the door (a story's id, a run's id, a run
--                                or a story; nil: the newest adventure)
--   UI.importPlace               this place (the tests reach its parts)
-- Self-check: "import place" (adventure chosen yes|no, the pages' rects),
-- "click landed" on Make it the book (TL.WatchClick), WatchFrame "import place".
-- =========================================================
local S, TL = UI.spread, UI.tale
local IP = {}
UI.importPlace = IP

IP.KEY = "import"
IP.HEAD_SIZE = 24
IP.BODY_SIZE = 16
IP.PICK = { y = 132, w = 420, h = 28 }
IP.LINKS = { y = 200, w = 240, h = 24, gap = 6 }
IP.BOX_H = 380
IP.MENU_RUNS = 12
IP.WORDS = {
    head = "Bring in a story",
    what = "Your own storyteller can write a richer telling of an adventure. Paste it here and it becomes that adventure's book.",
    forHead = "For",
    auto = "Link it by the story's Run ID",
    log = "Copy the Full Log",
    template = "Copy the story template",
    pasteHead = "Paste the story",
    put = "Make it the book",
    notNow = "Not now",
}

local built = false
local function Plain(s) return ns.StripColors(tostring(s or "")) end
local function Muted(s) return "|cff" .. (TL and TL.MUTED or "6b5236") .. tostring(s) .. "|r" end

local function Text(parent, kind, size)
    if TL and TL.Text then return TL.Text(parent, kind, size) end
    local fs = UI.BookText(parent, "OVERLAY", "label", 12)
    fs:SetJustifyH("LEFT")
    return fs
end

local function Link(parent, w, h, text, fn)
    if TL and TL.WordLink then
        local b = TL.WordLink(parent, w, h, text, fn)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", 2, 0)
        b.text:SetJustifyH("LEFT")
        return b
    end
    local b = UI.CreateSleekButton(parent, w, h, text, "line")
    b:SetScript("OnClick", fn)
    return b
end

-- ---------------------------------------------------------
-- What the place is for
-- ---------------------------------------------------------
-- the adventure chosen (a run), the story to replace, and their words
function IP.Choose(adv, st)
    IP.adv = adv
    IP.st = st
    local label
    if st and not adv then
        label = Plain(ns.GetBookInfo(st).name or st.title or "this book") .. "  " .. Muted("(this book is replaced)")
    elseif adv then
        label = Plain(adv.title or adv.zone or "Adventure") .. "  " .. Muted(tostring(adv.startDate or ""):sub(1, 10))
    else
        label = IP.WORDS.auto
    end
    IP.pick.label:SetText(label)
    local canCopy = adv ~= nil
    for _, b in ipairs({ IP.copyLog, IP.copyTpl }) do
        b:SetAlpha(canCopy and 1 or 0.45)
        if canCopy then b:Enable() else b:Disable() end
    end
    IP.p.ctx = { page = adv and "run" or "library", advId = adv and adv.id or nil, storyId = st and st.id or nil }
    if IP.p.last then IP.p.Check() end
end

-- the adventures offered, newest first (the live one leads)
function IP.Runs()
    local out = {}
    for i, adv in ipairs(UI.AllRuns and UI.AllRuns() or {}) do
        if i > IP.MENU_RUNS then break end
        out[#out + 1] = adv
    end
    return out
end

function IP.OpenMenu(anchor)
    local items = {}
    for _, adv in ipairs(IP.Runs()) do
        local a = adv
        local has = ns.RunHasStory(a) and " (has a book)" or ""
        items[#items + 1] = { text = Plain(a.title or a.zone or "Adventure") .. ", " .. tostring(a.startDate or ""):sub(1, 10) .. has,
            fn = function() IP.Choose(a, nil) end }
    end
    items[#items + 1] = { text = IP.WORDS.auto, fn = function() IP.Choose(nil, nil) end }
    UI.OpenMenu(anchor, items, { width = 400 })
    if UI.menu and UI.menu.Raise then UI.menu:Raise() end
end

-- the two copies, in the copy box (the story template as Tell it richer
-- and the template window give it: its codes shown as written)
function IP.CopyLog()
    local adv = IP.adv
    if not adv or not ns.BuildAiText then return end
    local text = ns.BuildAiText(adv, false) or ""
    UI.ShowCopyBox("|cffffd100" .. IP.WORDS.log .. "|r", "|cff4b3424" .. Plain(adv.title or adv.zone or "Adventure") ..
        ". Press Ctrl+C, then paste it to your own storyteller.|r", text)
    if ns.Debug then ns.Debug("copy", "bring in a story: the Full Log, " .. #text .. " letters") end
end

function IP.CopyTemplate()
    local adv = IP.adv
    if not adv or not ns.StoryTemplate then return end
    if ns.MarkTemplateCopied then ns.MarkTemplateCopied() end
    local kind = ns.StoryKindOf and ns.StoryKindOf(adv) or "dungeon"
    local text = tostring(ns.StoryTemplate(kind) or ""):gsub("|", "||")
    UI.ShowCopyBox("|cffffd100" .. IP.WORDS.template .. "|r", "|cff4b3424Press Ctrl+C, then give it to your own storyteller once.|r", text)
    if ns.Debug then ns.Debug("copy", "bring in a story: the " .. tostring(kind) .. " template") end
end

-- ---------------------------------------------------------
-- Building the two pages (once)
-- ---------------------------------------------------------
function IP.Build()
    if built then return IP.host end
    if not (S and S.Host) then return nil end
    local host = S.Host(IP.KEY)
    if not host then return nil end
    built = true
    IP.host = host
    ns.WatchFrame(host, "import place")
    local LP = TL and TL.LEFT or { x = S.LEFT.x, y = 86, w = S.LEFT.w }
    local RP = TL and TL.RIGHT or { x = S.RIGHT.x, y = 86, w = S.RIGHT.w, h = 675 }
    local H = RP.h or 675

    -- the left page
    local left = CreateFrame("Frame", nil, host)
    left:SetSize(LP.w, H)
    left:SetPoint("TOPLEFT", host, "TOPLEFT", LP.x, -LP.y)
    IP.left = left
    IP.head = Text(left, "title", IP.HEAD_SIZE)
    IP.head:SetPoint("TOPLEFT", left, "TOPLEFT", 0, 0)
    IP.head:SetText(UI.HeadText(IP.WORDS.head))
    IP.what = Text(left, "body", IP.BODY_SIZE)
    IP.what:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -40)
    IP.what:SetWidth(LP.w - 12)
    IP.what:SetText(IP.WORDS.what)

    IP.forHead = Text(left, "title", 18)
    IP.forHead:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -(IP.PICK.y - 28))
    IP.forHead:SetText(UI.HeadText(IP.WORDS.forHead))
    local pick = CreateFrame("Button", nil, left)
    pick:SetSize(IP.PICK.w, IP.PICK.h)
    pick:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -IP.PICK.y)
    if UI.options and UI.options.kit then UI.options.kit.Frame(pick) end
    pick.label = Text(pick, "body", IP.BODY_SIZE)
    pick.label:SetPoint("LEFT", pick, "LEFT", 8, 0)
    pick.label:SetPoint("RIGHT", pick, "RIGHT", -24, 0)
    pick.label:SetWordWrap(false)
    pick.arrow = Text(pick, "body", IP.BODY_SIZE)
    pick.arrow:SetPoint("RIGHT", pick, "RIGHT", -8, 0)
    pick.arrow:SetText("v")
    pick:SetScript("OnClick", function(self) IP.OpenMenu(self) end)
    IP.pick = pick

    IP.copyLog = Link(left, IP.LINKS.w, IP.LINKS.h, IP.WORDS.log, function() IP.CopyLog() end)
    IP.copyLog:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -IP.LINKS.y)
    IP.copyTpl = Link(left, IP.LINKS.w, IP.LINKS.h, IP.WORDS.template, function() IP.CopyTemplate() end)
    IP.copyTpl:SetPoint("TOPLEFT", IP.copyLog, "BOTTOMLEFT", 0, -IP.LINKS.gap)

    -- the right page: the paste box and its check, then the two links
    local right = CreateFrame("Frame", nil, host)
    right:SetSize(RP.w, H)
    right:SetPoint("TOPLEFT", host, "TOPLEFT", RP.x, -RP.y)
    IP.right = right
    IP.pasteHead = Text(right, "title", IP.HEAD_SIZE)
    IP.pasteHead:SetPoint("TOPLEFT", right, "TOPLEFT", 0, 0)
    IP.pasteHead:SetText(UI.HeadText(IP.WORDS.pasteHead))
    local p = UI.StoryPaste(right, RP.w, IP.BOX_H)
    p.frame:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -40)
    p.onEscape = function() S.Close() end
    IP.p = p
    IP.put, IP.no = UI.StoryPasteLinks(right, p, { put = IP.WORDS.put })
    IP.put:SetPoint("TOPLEFT", p.frame, "BOTTOMLEFT", 0, -16)
    IP.no:SetPoint("LEFT", IP.put, "RIGHT", 16, 0)
    IP.notNow = Link(right, 120, IP.LINKS.h, IP.WORDS.notNow, function() S.Close() end)
    IP.notNow:SetPoint("LEFT", IP.put, "RIGHT", 16, 0)
    -- (Don't import takes the place of Not now, as on Tell it richer)
    local linksCheck = p.onCheck
    p.onCheck = function(r)
        if linksCheck then linksCheck(r) end
        IP.notNow:SetShown(not IP.no:IsShown())
    end
    p.onDone = function(id, linked, how)
        S.Close()
        if UI.storyImport and UI.storyImport.Done then UI.storyImport.Done(id, linked, how) end
    end
    if TL and TL.WatchClick then TL.WatchClick(IP.put, "make it the book") end

    -- the paper's ink (light text written for dark glass) while it shows
    host.rpcSkin = "leaf"
    if UI.paperRoots then UI.paperRoots[#UI.paperRoots + 1] = host end
    host:HookScript("OnShow", function(self)
        if UI.paperSweeper then UI.paperSweeper:Show() end
        if UI.InkSweep then UI.InkSweep(self) end
    end)
    host:HookScript("OnHide", function()
        if IP.p and IP.p.box then IP.p.box:ClearFocus() end
    end)
    return host
end

-- ---------------------------------------------------------
-- The door
-- ---------------------------------------------------------
-- what the door was given: a story or a run, or the id of one
local function Target(what)
    local st, adv
    if type(what) == "table" then
        -- (a story carries its words or its run's id; a run does not)
        if what.story ~= nil or what.runId ~= nil or what.seasonId ~= nil or what.volumeId ~= nil then st = what else adv = what end
    elseif what ~= nil then
        st = ns.FindStory and ns.FindStory(what)
        if not st then adv = ns.FindAdventure and ns.FindAdventure(what) end
    end
    if st and not adv and ns.StoryRun then adv = ns.StoryRun(st) end
    return adv, st
end

function UI.OpenImportPlace(storyId)
    if not IP.Build() then return false end
    if not S.Open(IP.KEY) then return false end
    local adv, st = Target(storyId)
    if not adv and not st then adv = IP.Runs()[1] end
    IP.p.Reset({})
    IP.Choose(adv, st)
    IP.p.Rule()
    IP.p.box:SetFocus()
    if ns.Notify then ns.Notify("placeShown", "import") end
    IP.LogLooks()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() if S.OpenKey() == IP.KEY then IP.LogLooks() end end)
    end
    return true
end

-- what the game drew (again half a second after the place opens, once laid out)
function IP.LogLooks()
    local R = TL and TL.ScreenRect
    local line = string.format("adventure chosen %s, %s, left page %s, right page %s, paste box %s",
        IP.adv and "yes" or "no", IP.st and "a book to replace" or "no book named",
        R and R(IP.left) or "unread", R and R(IP.right) or "unread", R and R(IP.p.frame) or "unread")
    IP.lastLine = line
    if ns.Debug then ns.Debug("ui", "import place: " .. line) end
    if ns.SelfCheckNote then ns.SelfCheckNote("import place", line) end
end
