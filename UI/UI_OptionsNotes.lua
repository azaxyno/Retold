local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Notifications (0.8.3; Options > Archie until 0.8.2): the
-- small note above the chat that brings the addon's own questions and
-- news. 1.0.1 (the author 5 Dec: "so people can adjust all the notifications we
-- currently have"): every one of them is switched here, in one place.
-- Rows whose switch also stops something being sent (update notices,
-- party book notes) stay on Privacy too, and the dungeon question stays
-- on Recording: the same setting, two doors. Every "Don't ask" link a
-- note shows flips one of these switches and names this page.
-- =========================================================
local O = UI.options
local p = O.NewPage("NOTES", "Notifications")
local intro = O.Note(p, "|cffd8dee9Questions and news come as a small note just above your chat, one at a time and never in a fight. Every question has a real no, and nothing in your chat ever raises one. Choose here which notes come.|r", 0, -20)

-- the rows scroll inside the page (there are many)
local scroll = CreateFrame("ScrollFrame", "RetoldOptNotesScroll", p, "UIPanelScrollFrameTemplate")
scroll.scrollBarHideable = true
local child = CreateFrame("Frame", nil, scroll)
child:SetSize(300, 400)
scroll:SetScrollChild(child)
scroll:EnableMouseWheel(true)

local function Head(text)
    return UI.Label(child, "|cffffd100" .. text .. "|r", "GameFontHighlightSmall")
end

-- What each part holds: { head, rows } (rows as O.SettingRows takes them)
local PARTS = {
    { head = "Questions", rows = {
        { key = "instanceRecord", label = "Dungeons", names = { ASK = "Ask on entry", AUTO = "Always record", OFF = "Never" },
          tip = "Always record (default): a dungeon run starts by itself, with no question; only a run with something in it becomes a book by itself, the rest wait in your Journal under Not bound. Ask on entry: entering a dungeon asks whether to write the run down. Never: no question, you start every run yourself. The same choice is on Recording." },
        { key = "quickBookAsk", label = "Ask to make a book",
          tip = "Off (default): you are not asked; with Books by themselves on, worthy dungeon runs become books by themselves. On: leaving a recorded dungeon (or stopping any run when Books by themselves is off) asks whether to make the book now; Not now leaves it in the Journal for later." },
        { key = "finishAsk", label = "Ask to finish the book",
          tip = "On (default): when you leave a dungeon, or your party breaks up, while a run started by hand is still being written, a note asks whether to finish it there. Off: it is never asked, and the book keeps writing until you end it in the Journal." },
        { key = "partyNote", label = "Record party outings",
          tip = "On (default): when you travel in a party outside a dungeon, the quill quietly keeps the outing in memory and writes down worthy adventures by themselves, with Forget on the note when a book is bound. Brief or quiet groupings are let go on their own. Off: open-world runs only start when you click the quill." },
        { key = "partyNoteWait", label = "Minimum party outing",
          names = { [5] = "5 minutes", [10] = "10 minutes", [20] = "20 minutes" },
          tip = "How long an open-world party outing must last (alongside real deeds or conversation) before it is kept as a book when the group parts ways. 10 minutes is the default." },
    } },
    { head = "News", rows = {
        { key = "newsLetter", label = "After an update", names = { OPEN = "Show what's new", NOTE = "A note first", OFF = "Nothing" },
          tip = "A note first (default): a note asks whether to see what changed. Show what's new: the first time you play after an update, the study opens on a short letter of what changed. Nothing: neither; Options > About still shows it." },
        { key = "taleNotice", label = "A dungeon's tale, the next day",
          tip = "On (default): the first time you play a day after a dungeon became a book, a small note says its two-page tale is ready, and Read it opens it. Off: only the reading stand in the Study shows new tales." },
        { key = "bookNotes", label = "A book is written",
          tip = "On (default): when an adventure becomes a book by itself, a note says so, with Open it, Tell it richer and Forget. Off: the book still goes on your shelf, quietly." },
        { key = "runNotes", label = "My recording",
          tip = "On (default): short notes about a recording while the window is closed: it started, it stopped, it is still writing after you left a dungeon, it became the dungeon's story. Off: none of them (a problem is still shown)." },
        { key = "metAgain", label = "Met again",
          tip = "On (default): when a companion joins your group or comes into view after a while apart, a note says when and where you last saw them, with Open and Target (out of combat). At most once per person per evening." },
        { key = "letterReminder", label = "Unread letters",
          tip = "On (default): when many letters wait unread for a few days, a note says so, now and then. Off: never. (The letters themselves are on Who to remember: Suggest new companions.)" },
        { key = "partyBookNote", label = "Party book notes",
          tip = "On (default): a quiet note when someone in your group starts a book with Retold. Your own copy also tells them when you start one: only that a book began. Off: nothing is sent or shown. The same switch is on Privacy." },
        { key = "versionCheck", label = "Update notices",
          tip = "On (default): a note once when someone in your group or guild has a newer Retold. Only the version number is ever sent for this. Off: nothing is sent or read. The same switch is on Privacy." },
    } },
    { head = "The note", rows = {
        { key = "noteSize", label = "Note size", names = { NORMAL = "Normal", LARGE = "Large", LARGER = "Larger" },
          tip = "How large the notes above your chat are, and the short messages Retold shows on the screen. Large and Larger are easier to read." },
        { key = "noteSound", label = "Page sound",
          tip = "On (default): a soft page turn when a note comes. Off: the notes come quietly." },
    } },
}

local parts = {}
for i, part in ipairs(PARTS) do
    local holder = CreateFrame("Frame", nil, child)
    holder:SetSize(300, 24)
    local refresh, _, buttons = O.SettingRows(holder, 0, part.rows)
    parts[i] = { head = Head(part.head), holder = holder, refresh = refresh, buttons = buttons }
end

local btns = CreateFrame("Frame", nil, child)
btns:SetSize(360, 24)
local sample = UI.CreateSleekButton(btns, 140, 24, "Show a sample note", "gold")
sample.tipTitle = "|cffffd100Show a sample note|r"
sample.tipText = "A note comes up for a few seconds, so you can see where it sits. Drag it to move it."
sample:SetScript("OnClick", function()
    ns.Tell({ kind = "sample", secs = 8,
        say = "Notes like this one bring questions and news. Drag it if it is in your way." })
end)
local home = UI.CreateSleekButton(btns, 150, 24, "Back above the chat", "tool")
home.tipTitle = "|cffffd100Back above the chat|r"
home.tipText = "Puts the note back at its first spot, just above the chat box."
home:SetScript("OnClick", function()
    ns.SaveNoteSpot(nil)
    if UI.note then UI.note.Place() end
    UI.SetStatus("Notes sit above the chat again.", "good")
end)
local story = O.Note(child, "|cff8f9ba8A book a friend offers you always asks first; who may offer one is on Privacy > Story sharing.|r", 0, 0)

O.refresh.NOTES = function()
    local w = math.max(250, math.floor(p:GetWidth() or 0))
    intro:SetWidth(w)
    if intro.SetSpacing then intro:SetSpacing(2) end
    local top = 20 + math.ceil(intro:GetStringHeight() or 30) + 10
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -top)
    scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -22, 0)
    local cw = w - 26
    child:SetWidth(cw)
    local y = 0
    for _, pt in ipairs(parts) do
        pt.head:ClearAllPoints()
        pt.head:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
        y = y + 16
        pt.refresh()
        pt.holder:ClearAllPoints()
        pt.holder:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
        pt.holder:SetWidth(cw)
        -- (two to a line where they fit)
        pt.holder:SetHeight(UI.FlowRow(pt.holder, pt.buttons, nil, { width = cw, rowH = 20, gap = 6 }))
        y = y + pt.holder:GetHeight() + 10
    end
    btns:ClearAllPoints()
    btns:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    btns:SetWidth(cw)
    btns:SetHeight(UI.FlowRow(btns, { sample, home }, nil, { width = cw, rowH = 24, gap = 6 }))
    y = y + btns:GetHeight() + 8
    story:ClearAllPoints()
    story:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    story:SetWidth(cw)
    y = y + math.ceil(story:GetStringHeight() or 14) + 6
    child:SetHeight(y)
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
end
