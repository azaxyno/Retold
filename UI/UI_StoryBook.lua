local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- STORY BOOK (0.5.0: its own section, right below Adventures)
-- 0.6.7: the section is a room with a bookshelf (UI_Shelf.lua) and an
-- open book in front of it (UI_Book.lua). This file keeps what
-- both share: opening the section, the story text
-- as the book shows it, and the story actions (Share, Copy for viewer,
-- Details, Re-Import, Run, Delete) that the book's menu calls. Stories
-- live in RetoldDB.stories, so deleting a recording never deletes
-- its story.
-- =========================================================
local B = {}
UI.storyBook = B
-- 0.6.7: Chronicles are hidden for now: the shelf holds stories
-- only and every story opens as its own book. Saved chronicles are kept
-- (RetoldDB.chronicles), just not shown; true brings them back.
B.CHRONICLES = false
-- part 7: the Library is the room itself, so this view fills the room
-- (not a leaf): the bookcase stands in it and a book opens in front of it
local root = UI.NewSection("BOOK", "Library", "", nil, UI.room.stage)
B.root = root

-- Stories imported this session glow on the shelf until opened
B.sessionStart = time and time() or 0
B.seen = {}
function B.IsNew(st)
    return st and (st.importedAt or 0) >= B.sessionStart and not B.seen[st.id] or false
end

-- What the section shows: the shelf, or an open book. ns.state.bookOpen
-- is { kind = "story" | "chronicle", id = ... }.
-- With a story it opens that story's book (its chronicle's book when it
-- is in one, at the story's first page); without one, the shelf.
-- atPages: true opens straight to the pages; a function(pages) -> page
-- number opens at that page once the book is laid out (nil: the front
-- cover, as always).
function UI.OpenStoryBook(storyId, atPages)
    if UI.HideTooltip then UI.HideTooltip() end
    if UI.HideItemTip then UI.HideItemTip() end
    if storyId and ns.FindStory(storyId) then
        -- 0.6.7: chronicles are hidden for now, so a story always
        -- opens as its own book
        local c = B.CHRONICLES and ns.ChronicleOf(storyId)
        local target = c and { kind = "chronicle", id = c.id } or { kind = "story", id = storyId }
        local K = UI.book
        local TL = UI.tale
        if atPages ~= true and TL and TL.frame and TL.frame:IsShown() then TL.frame:Hide() end
        local alreadyFront = K and K.frame and K.frame:IsShown() and ns.state.section == "BOOK"
            and ns.state.bookView == "BOOK" and K.state == "FRONT"
            and ns.state.bookOpen and ns.state.bookOpen.id == target.id
        if K and (not alreadyFront or type(atPages) == "function") then K.animateOpen = true end
        ns.state.bookView = "BOOK"
        ns.state.bookOpen = target
        ns.state.bookStoryId = storyId
        B.jumpTo = storyId
        -- 1.0.2: the short tale's "Read the whole tale": the pages, not the closed cover
        -- 1.1.0: a memory's "Open": at the page of the remembered moment
        B.openAtPages = (type(atPages) == "function" and atPages) or (atPages and true) or nil
    else
        ns.state.bookView = "SHELF"
    end
    if not UI.frame:IsShown() then
        Retold_Open("", "BOOK")
    elseif ns.state.section ~= "BOOK" then
        UI.ShowSection("BOOK")
    else
        UI.RefreshStoryBook()
    end
end

-- The story text as the book shows it: brought to today's format and
-- colors once (and saved, so the exporter gets the same; StoryFormat.lua
-- keeps the original), boss and item marks added, screenshot markers out
function B.StoryText(st)
    ns.UpgradeStory(st)
    local shown = ns.CleanStoryHeader(ns.NormalizeStoryText(st.story or ""))
    shown = ns.StripShotMarkers(shown)
    -- 0.8.0: fewer colors: people and bosses only
    local okCalm, calm = pcall(ns.CalmStoryColors, shown, st)
    if okCalm and type(calm) == "string" then shown = calm end
    local ok, decorated = pcall(function() return ns.DecorateStoryItems(ns.DecorateStoryBosses(shown, st), st, UI.levelCard and UI.levelCard.Look) end)
    shown = ok and decorated or shown
    local okJ, withJournal = pcall(B.WithJournal, shown, st)
    return okJ and withJournal or shown
end

-- 0.8.3: your journal entries about the run close the book, as a last
-- chapter before the closing tally (Narrator.lua; a friend's book already
-- has yours in its words). B.coda keeps how many paragraphs it added.
B.coda = {}
function B.WithJournal(text, st)
    if type(st) ~= "table" then return text end
    local out, n = ns.StoryWithJournal(text, st)
    B.coda[st.id or ""] = n
    return out
end

-- 0.6.3: Viewer path box. Retold can't know where the game is
-- installed, so it never shows a guessed path as yours: StoryViewer.html
-- shows its own address with a Copy button, you paste it here once, and
-- from then on this box hands it back, ready for the address bar.
do
    local f = CreateFrame("Frame", "RetoldViewerPathFrame", UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "viewer path box")
    f:SetSize(580, 170)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    UI.ApplyStoryTomeLook(f)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldViewerPathFrame") end
    local title = UI.Label(f, "|cffffd100Open StoryViewer.html in your browser|r", "label")
    title:SetPoint("TOPLEFT", 14, -12)
    local sub = UI.Label(f, "", "body")
    sub:SetPoint("TOPLEFT", 14, -30)
    sub:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    sub:SetJustifyH("LEFT")
    sub:SetJustifyV("TOP")
    sub:SetWordWrap(true)
    sub:SetSpacing(2)
    local closeX = UI.CloseButton(f)
    closeX:SetPoint("TOPRIGHT", -8, -8)
    closeX:SetScript("OnClick", function() f:Hide() end)
    local eb = CreateFrame("EditBox", "RetoldViewerPathBox", f, "InputBoxTemplate")
    eb:SetHeight(22)
    eb:SetPoint("BOTTOMLEFT", 20, 40)
    eb:SetPoint("BOTTOMRIGHT", -16, 40)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(260)
    UI.BoxFont(eb)
    local hint = UI.BookText(eb, "OVERLAY", "body", 12)
    hint:SetPoint("LEFT", 2, 0)
    hint:SetText("Paste the address StoryViewer.html shows (Ctrl+V)")
    local example = UI.Label(f, "", "body")
    example:SetPoint("BOTTOMLEFT", eb, "TOPLEFT", -4, 4)
    example:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    example:SetWordWrap(false)
    local function Sync()
        local has = (eb:GetText() or ""):match("%S") ~= nil
        if has then hint:Hide() else hint:Show() end
    end
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    eb:SetScript("OnEnterPressed", function(self)
        self:SetText(ns.StoryViewerPath())
        self:HighlightText()
    end)
    eb:SetScript("OnTextChanged", function(self, userInput)
        if userInput then ns.SetStoryViewerPath(self:GetText()) end
        Sync()
    end)
    eb:SetScript("OnEditFocusLost", function(self)
        -- show the browser-ready form of what was pasted
        local saved = ns.StoryViewerPath()
        if saved ~= "" and saved ~= self:GetText() then self:SetText(saved) end
    end)
    local clear = UI.CreateSleekButton(f, 70, 22, "Clear", "tool")
    clear:SetPoint("BOTTOMLEFT", 14, 10)
    clear.tipTitle = "|cffffd100Clear|r"
    clear.tipText = "Forget an address you pasted here before."
    clear:SetScript("OnClick", function()
        ns.SetStoryViewerPath("")
        eb:SetText("")
        eb:SetFocus()
    end)
    local done = UI.CreateSleekButton(f, 70, 22, "Done", "gold")
    done:SetPoint("BOTTOMRIGHT", -14, 10)
    done:SetScript("OnClick", function() f:Hide() end)
    -- 0.7.0 (the paste step was a headache): no pasting. The box
    -- hands over the folder path inside the game folder, ready to copy;
    -- the browser's bookmark keeps it. (0.8.1: the online copy is gone,
    -- the web page it lived on is not kept.)
    local folderBtn = UI.CreateSleekButton(f, 110, 22, "Folder path", "tool")
    folderBtn:SetPoint("LEFT", clear, "RIGHT", 8, 0)
    folderBtn.tipTitle = "|cffffd100Folder path|r"
    folderBtn.tipText = "Where StoryViewer.html is inside your game folder. Open that folder and double-click the file."
    local function ShowFolder()
        eb:SetText(ns.VIEWER_REL_PATH)
        example:SetText("|cff8f9ba8Inside your World of Warcraft folder (press Ctrl+C):|r")
        Sync()
        eb:SetFocus()
        eb:SetCursorPosition(0)
        eb:HighlightText()
    end
    folderBtn:SetScript("OnClick", ShowFolder)
    function UI.ShowViewerPath()
        local saved = ns.StoryViewerPath()
        hint:SetText("")
        sub:SetText("|cffd7c4a3Your stories with their screenshots, in your browser. Copy the address below (|cffffd100Ctrl+C|cffd7c4a3), paste it into your browser and press Enter. " ..
            "|cffffd100Bookmark the page|cffd7c4a3 the first time: from then on it is one click. Nothing is uploaded either way.|r")
        f:SetHeight(math.max(150, 124 + math.ceil(sub:GetStringHeight() or 28)))
        f:Show()
        if saved ~= "" then
            eb:SetText(saved)
            example:SetText("|cff8f9ba8Your StoryViewer.html:|r")
            Sync()
            eb:SetFocus()
            eb:SetCursorPosition(0)
            eb:HighlightText()
        else
            ShowFolder()
        end
    end
end


-- (the story's details are written on a page of the book since 0.8.1 part
-- 5: UI_BookSpread.lua)

-- =========================================================
-- Story actions (the open book's menu calls these)
-- =========================================================
function B.Share(st)
    if not st then return end
    local info = ns.GetBookInfo(st)
    local header = info.name .. "\n" .. table.concat({ ns.GetRunKindLabel(st), info.duration, info.date }, " | ") .. "\n\n"
    UI.ShowCopyBox("|cffffd100Share:|r |cfff5e6c8" .. info.name .. "|r",
        "|cffb0bac5Plain text with no color codes, ready for Discord or a forum.|r",
        header .. ns.GetStoryPlainText(st))
end

-- =========================================================
-- Sharing (0.7.0, Share.lua): to a friend by name, or as a share code.
-- On your own book, the likeness step comes first: the game can't send
-- your face, so you may pick a close one (an NPC you target) for the
-- friend's copy. Shown only here, as a step of Share.
-- =========================================================
local function TakeTargetFace()
    if not (UnitExists and UnitExists("target")) then return false, "Target someone whose face is close to yours first." end
    if ns.SafeBool(UnitIsPlayer and UnitIsPlayer("target")) then return false, "Target an NPC (a guard or a vendor): a player's face can't be read." end
    if IsInInstance and ns.SafeBool(IsInInstance()) then return false, "Pick a face outside dungeons and raids." end
    B.faceReader = B.faceReader or CreateFrame("PlayerModel", nil, UIParent)
    local m = B.faceReader
    m:SetSize(1, 1)
    m:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    pcall(m.SetUnit, m, "target")
    local ok, id = pcall(m.GetDisplayInfo, m)
    id = ok and ns.SafeNum(id) or nil
    m:Hide()
    if not id or id <= 0 then return false, "The game did not give that face. Try someone else." end
    ns.SetLikeness(id, ns.SafeStr(UnitName("target")) or "your pick")
    return true
end

function B.LikenessStep(st, done)
    if not st or st.shared or (st.char and st.char ~= ns.PlayerName()) then done(nil) return end
    local like = ns.Likeness()
    UI.ShowPrompt("|cffffd100How you look in this book|r\n" ..
        (like and ("|cfff5e6c8Your likeness: the face of |cffffd100" .. like.name .. "|cfff5e6c8, in the outfit you wore.|r")
            or "|cfff5e6c8No likeness yet: your friend sees your race in the outfit you wore.|r") .. "\n" ..
        "|cffd7c4a3The game can't send your face to a friend, so choose the one closest to yours. Your friend will see it, in the outfit you wore.|r\n" ..
        "|cff8f9ba8To choose: target an NPC (out of dungeons) whose face and hair are close to yours. Only the outfit and this choice go with the book.|r",
        "Use my target's face", function()
            local ok, why = TakeTargetFace()
            if ok then UI.SetStatus("Likeness saved: " .. ((ns.Likeness() or {}).name or "") .. ".", "good") else UI.SetStatus(why, "error") end
            B.LikenessStep(st, done)
        end,
        like and "Send with this face" or "Send without", function() done(like) end,
        -- 0.8.3: a real no with a face saved too (Forget the face moved
        -- one place in; Cancel is always last, and Escape presses it)
        like and "Forget the face" or "Cancel", like and function() ns.SetLikeness(nil) B.LikenessStep(st, done) end or nil,
        like and "Cancel" or nil, nil)
end

function B.ShareWithFriend(st, anchor)
    if not st then return end
    -- 0.7.1: pick someone online (target, group, friends, guild), or type
    if UI.shelf and UI.shelf.OpenPeople then
        C_Timer.After(0, function() UI.shelf.OpenPeople(anchor or UI.frame, st) end)
    else
        B.AskShareName(st)
    end
end

function B.SendShare(st, name)
    local ok, why = ns.ShareStoryWith(st.id, name or "")
    if ok then UI.SetStatus("Looking for " .. tostring(name) .. "... The answer shows in your chat.", "good")
    else UI.SetStatus(why or "Could not share.", "error") end
end

function B.AskShareName(st)
    UI.AskLine({ title = "Share with a friend",
        sub = "Their character name, first and last (Corwin Hale). They need Retold 0.7.0 or newer and get a popup to accept it.",
        placeholder = "Corwin Hale", okText = "Send",
        complete = ns.ShareNameComplete,
        onAccept = function(text) B.SendShare(st, text) end })
end

-- 0.8.0: a share code to paste anywhere (Discord, a forum, a letter): the
-- other player pastes it into + Import. The likeness step stays parked.
function B.CopyShareCode(st)
    if not st then return end
    local like = (not st.shared) and ns.Likeness() or nil
    local code, why = ns.BuildShareCode(st, { face = like })
    if not code then UI.SetStatus(ns.SHARE_WHY[why] or "Could not make the share code.", "error") return end
    UI.ShowCopyBox("|cffffd100Share code:|r |cfff5e6c8" .. ns.StripColors(ns.GetBookInfo(st).name or "") .. "|r",
        "|cffb0bac5Press Ctrl+C and send it any way you like (Discord, a forum, a letter). Anyone with Retold 0.7.0 or newer pastes it into Bring in a story (the bookmark on their window).|r", code)
end

-- 0.6.2: a story imported this session isn't in the saved file yet, so
-- StoryViewer.html gets it by paste
function B.CopyForViewer(st)
    if not st then return end
    UI.ShowCopyBox("|cffffd100Copy for viewer:|r |cfff5e6c8" .. ns.GetBookInfo(st).name .. "|r",
        "|cffb0bac5Press Ctrl+C, then paste it into StoryViewer.html (Paste a story).|r",
        ns.BuildViewerText(st))
end

function B.UseJpg()
    if ns.UseJpgScreenshots() then
        UI.SetStatus("Screenshots are now saved as JPG.", "good")
    else
        UI.SetStatus("Couldn't change the screenshot format. Leave combat and try again.", "error")
    end
end

-- (1.0: a book with its recording comes back on the Tell it richer page)
function B.ReImport(st)
    if not st then return end
    local run = ns.StoryRun(st)
    if run and UI.OpenTellRicher then UI.OpenTellRicher(run) else UI.OpenStoryImportModal(nil, st) end
end

function B.OpenRun(st)
    local run = st and ns.StoryRun(st)
    if run then UI.OpenRecording(run.id) end
end

-- Deleting a book asks first (part 7; the recording stays either way)
function B.DeleteStoryNow(st)
    if not st then return end
    if not ns.DeleteStory(st.id) then return end
    if ns.state.bookStoryId == st.id then ns.state.bookStoryId = nil end
    local open = ns.state.bookOpen
    if open and open.kind == "story" and open.id == st.id then ns.state.bookView = "SHELF" end
    UI.SetStatus(ns.StoryRun(st) and "Book deleted. Its recording is still in your Journal." or "Book deleted.", "good")
    -- (the Book menu was written for this story: it closes with it)
    if UI.book and UI.book.CloseSpread then UI.book.CloseSpread() end
    UI.RefreshStoryBook()
end
function B.DeleteStory(st)
    if not st then return end
    local name = ns.StripColors(ns.GetBookInfo(st).name or "this book")
    UI.ShowPrompt("|cffffd100Delete the book \"" .. name .. "\"?|r\n|cffd7c4a3" ..
        (ns.StoryRun(st) and "Its recording stays in your Journal, so the story can be made again." or "It can't be brought back.") .. "|r",
        "|cffa0302aDelete|r", function() B.DeleteStoryNow(st) end, "Keep", nil)
end

-- 0.8.3: the built-in telling written again (it replaces the book, so it
-- asks first; Keep is the real no)
function B.WriteAgain(st)
    local run = st and ns.StoryRun(st)
    if not run then return end
    local name = ns.StripColors(ns.GetBookInfo(st).name or "this book")
    UI.ShowPrompt("|cffffd100Write \"" .. name .. "\" again with the built-in writer?|r\n|cffd7c4a3" ..
        "The built-in telling replaces the book as it is now" .. (st.quick and "." or ", also a telling from your own storyteller.") .. "|r",
        "Write it again", function()
            local ok, id = ns.RetellBook(run.id)
            if not ok then UI.SetStatus("That run has too little in it for a book.", "error") return end
            ns.Notify("storyAdded", id)
            ns.Notify("runChanged")
            UI.SetStatus("Book written again by the built-in writer.", "good")
            UI.RefreshStoryBook()
        end, "Keep", nil)
end

-- 0.8.3: a richer telling from the player's own AI (1.0: the Tell it
-- richer page on the book's run, UI_TellRicher.lua)
function B.TellRicher(st)
    local run = st and ns.StoryRun(st)
    if run and UI.OpenTellRicher then UI.OpenTellRicher(run)
    elseif st and st.seasonId and UI.OpenTellRicherSeason then UI.OpenTellRicherSeason(st)
    elseif st and st.volumeId and UI.OpenTellRicherVolume then UI.OpenTellRicherVolume(st) end
end

-- =========================================================
-- Which view shows. UI_Shelf.lua and UI_Book.lua fill in B.ShowShelf and
-- B.ShowBook; every refresh of the section comes through here.
-- =========================================================
function UI.RefreshStoryBook()
    -- 0.6.4: skill users hear once a session when the story rules changed
    local notice = not B.noticeShown and ns.TemplateNotice()
    if notice then B.noticeShown = true; UI.SetStatus(notice, "warn") end
    local open = ns.state.bookOpen
    local exists = open and ((open.kind == "story" and ns.FindStory(open.id)) or (B.CHRONICLES and open.kind == "chronicle" and ns.FindChronicle(open.id)))
    if ns.state.bookView == "BOOK" and exists and B.ShowBook then
        if B.HideShelf then B.HideShelf() end
        UI.SetBookMode(true)
        B.ShowBook()
    else
        ns.state.bookView = "SHELF"
        if B.HideBook then B.HideBook() end
        UI.SetBookMode(false)
        if B.ShowShelf then B.ShowShelf() end
    end
end

UI.SetSectionOnShow("BOOK", function() UI.RefreshStoryBook() end)

-- A leaf opens over the room: the bookcase stays where it is behind it,
-- and a book that lies open goes back on its shelf at once (no motion)
function UI.ShelveBook()
    local K = UI.book
    if K and K.leaving and K.Settle then K.Settle() end
    if ns.state.bookView ~= "SHELF" or not root:IsShown() or (K and K.frame:IsShown()) then
        ns.state.bookView = "SHELF"
        root:Show()
        UI.RefreshStoryBook()
    end
end
root:SetScript("OnHide", function() UI.HideTooltip() end)

-- 0.8.3.1: "Open it" on a note about a book written by itself
-- (Stories/BookOffer.lua). 1.1: opens the 2-page short tale first,
-- falling back to the full book if the tale cannot open.
ns.Listen("openBook", function(id)
    if not (id and ns.FindStory(id)) then return end
    if UI.OpenTale and UI.OpenTale(id) then return end
    UI.OpenStoryBook(id)
end)
