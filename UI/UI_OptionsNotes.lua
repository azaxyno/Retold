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
    { head = "Recording", rows = {
        { key = "instanceRecord", label = "Dungeons", names = { AUTO = "Always record", OFF = "Never" },
          tip = "Always record (default): a dungeon run starts by itself, with no question; only a run with something in it becomes a book by itself, the rest wait in your Journal under Not bound. Never: no question, you start every run yourself. The same choice is on Recording." },
        { key = "raidRecord", label = "Raids (Alpha)", names = { AUTO = "Always record", OFF = "Never" },
          tip = "Always record (default): a raid night starts by itself at the door, one book for the night; only the people close to you are named, the rest of the raid is a headcount. Never: you start a raid yourself. Raids are in Alpha: the pages may shift as the raids are learned." },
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
          tip = "On (default): a quiet note when someone in your group starts a book with Retold. Your own copy also tells them when you start one: only that a tale becomes a book. Off: nothing is sent or shown. The same switch is on Privacy." },
        { key = "versionCheck", label = "Update notices",
          tip = "On (default): a note once when someone in your group or guild has a newer Retold. Only the version number is ever sent for this. Off: nothing is sent or read. The same switch is on Privacy." },
    } },
    { head = "Memories", memories = true, rows = {
        { key = "recall", label = "Memories",
          tip = "On (default): in a quiet moment (after a minute by a campfire, on a flight, when an old companion joins you again) one short true memory from your own old books floats up for a little while. Never in a fight, in a dungeon or over a window. It reads your saved books, keeps only which memories were shown and what you did with them, and sends nothing. Off: none." },
        { key = "recallLook", label = "Style", names = { THOUGHT = "Floating words", SLIP = "Parchment slip", CHAT = "A line in the chat" },
          tip = "Floating words (default): a few words over the world with a soft shade behind, no box; point at them to open the book. Parchment slip: a slip of the book's parchment above the chat, with its cover. A line in the chat: one local line with the book's title as a link; nothing is sent." },
        { key = "recallPace", label = "How often", names = { RARELY = "Rarely", SOMETIMES = "Now and then", OFTEN = "Often" },
          tip = "Rarely: one a day. Now and then (default): up to three a day, 45 minutes apart. Often: up to six, 15 minutes apart. With only a few books on your shelf, never more than one a day, and never the same book twice running." },
        { key = "recallFlight", label = "Also on flights",
          tip = "On (default): a short memory floats up a little way into a flight and goes when you land. Off: none on flights." },
        { key = "recallReunion", label = "Also on reunions",
          tip = "On (default): half a minute after the note that says an old companion is back, a memory of a book you shared with them. Off: none." },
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
    parts[i] = { head = Head(part.head), holder = holder, refresh = refresh, buttons = buttons, memories = part.memories }
end

-- the Memories part: what can be remembered now, and three buttons
local mem = CreateFrame("Frame", nil, child)
mem:SetSize(300, 24)
local memStatus = UI.Label(mem, "", "GameFontHighlightSmall")
memStatus:SetPoint("TOPLEFT", 0, 0)
memStatus:SetJustifyH("LEFT")
local preview = UI.CreateSleekButton(mem, 110, 24, "Preview one", "gold")
preview.tipTitle = "|cffffd100Preview one|r"
preview.tipText = "Shows one memory now, in the style you chose, outside every rule. It counts for nothing and is never kept. With no old book yet it shows the example book's."
preview:SetScript("OnClick", function() if UI.recall then UI.recall.Preview() end end)
local reset = UI.CreateSleekButton(mem, 130, 24, "Reset position", "tool")
reset.tipTitle = "|cffffd100Reset position|r"
reset.tipText = "Puts the floating words back at their first spot, up and to the left of the middle of the screen."
reset:SetScript("OnClick", function()
    if UI.recall and UI.recall.thought then UI.recall.thought.Reset() else ns.RecallSaveSpot(nil) end
    UI.SetStatus("Memories float at their first spot again.", "good")
end)
local forget = UI.CreateSleekButton(mem, 170, 24, "Forget what it learned", "tool")
forget.tipTitle = "|cffffd100Forget what it learned|r"
forget.tipText = "Memories lean toward what you opened and away from what you closed or asked for fewer of. This clears that, and the books you set aside. Which memories were shown stays, so none comes back too soon."
forget:SetScript("OnClick", function()
    UI.ShowPrompt("Forget what the memories learned from you?\nWhat you opened and closed, and the books you set aside, are cleared. Nothing else changes.",
        "Forget it", function()
            ns.RecallForget()
            UI.SetStatus("The memories forgot what they learned.", "good")
        end, "Keep it", nil)
end)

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
        if pt.memories then
            -- (the honest line of the moment, then the three buttons)
            local _, line = ns.RecallStatus()
            if not ns.Get("recall") then line = "Memories are off." end
            memStatus:SetWidth(cw)
            memStatus:SetText("|cff8f9ba8" .. line .. "|r")
            mem:ClearAllPoints()
            mem:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(y - 4))
            mem:SetWidth(cw)
            local sh = math.ceil(memStatus:GetStringHeight() or 14) + 6
            preview:ClearAllPoints() reset:ClearAllPoints() forget:ClearAllPoints()
            local bh = UI.FlowRow(mem, { preview, reset, forget }, nil, { width = cw, rowH = 24, gap = 6, y = sh })
            mem:SetHeight(sh + bh)
            y = y - 4 + mem:GetHeight() + 10
        end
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
