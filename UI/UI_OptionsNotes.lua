local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > Notifications (0.8.3; 1.1.1: notes only, each switch in one
-- home): the small note above the chat that brings the addon's own
-- questions and news, which notes come, and how the note looks. The
-- recording switches live on Recording; the two switches that also send
-- something (update notices, party book notes) live on Privacy & About;
-- the memories on Chronicles & Recalls. Every "Don't ask" link a note
-- shows flips one of these switches and names this tab.
-- =========================================================
local O = UI.options
local K = O.kit

do
    local sec = O.Section("NOTES", 10, "NOTES", "Which notes come")
    sec:Text("Questions and news come as a small note just above your chat, one at a time and never in a fight. Every question has a real no.")
    sec:Rows({
        { key = "newsLetter", label = "After an update", names = { OPEN = "Show what's new", NOTE = "A note first", OFF = "Nothing" },
          tip = "A note first (default): a note asks whether to see what changed. Show what's new: the first time you play after an update, the study opens on a short letter of what changed. Nothing: neither; Options > Privacy & About still shows it." },
    })
    sec:Rows({
        { key = "taleNotice", label = "A dungeon's tale, the next day",
          tip = "On (default): the first time you play a day after a dungeon became a book, a small note says its two-page tale is ready, and Read it opens it. Off: only the reading stand in the Study shows new tales." },
        { key = "bookNotes", label = "A book is written",
          tip = "On (default): when an adventure becomes a book by itself, a note says so, with Open it, Tell it richer and Forget. Off: the book still goes on your shelf, quietly." },
        { key = "runNotes", label = "My recording",
          tip = "On (default): short notes about a recording while the window is closed: it started, it stopped, it is still writing after you left a dungeon, it became the dungeon's story. Off: none of them (a problem is still shown)." },
        { key = "volumeNotes", label = "A new solo volume opens",
          tip = "On (default): one short note, the first time a solo volume opens, says where to find it. It asks nothing. Off: volumes still open, quietly." },
        { key = "metAgain", label = "Met again",
          tip = "On (default): when a companion joins your group or comes into view after a while apart, a note says when and where you last saw them, with Open and Target (out of combat). At most once per person per evening." },
        { key = "finishAsk", label = "Finishing a book",
          tip = "On (default): when you leave a place with a recording still going, a note asks whether to finish the book or keep writing. Off: it never asks; the recording simply goes on. This is the switch behind \"Don't ask me this\"." },
        { key = "quickBookAsk", label = "Making a book",
          tip = "Off (default): worthy adventures become books by themselves and the rest wait in the Journal. On: a note may offer to make a book when a recording stops. This is the switch behind \"Don't ask about books\"." },
        { key = "letterReminder", label = "Unread letters",
          tip = "On (default): a small note when three or more letters have waited unread on the Companions book for two days. It asks nothing. Off: never." },
    }, { cols = 2, gapAbove = 4 })
end

do
    local sec = O.Section("NOTES", 20, "NOTE_LOOK", "The note")
    sec:Rows({
        { key = "noteSize", label = "Note size", names = { NORMAL = "Normal", LARGE = "Large", LARGER = "Larger" },
          tip = "How large the notes above your chat are, and the short messages Retold shows on the screen. Large and Larger are easier to read." },
        { key = "noteSound", label = "Page sound",
          tip = "On (default): a soft page turn when a note comes. Off: the notes come quietly." },
    })
    sec:Buttons({
        K.Button(sec.frame, "Show a sample note", "A note comes up for a few seconds, so you can see where it sits. Drag it to move it.", function()
            ns.Tell({ kind = "sample", secs = 8,
                say = "Notes like this one bring questions and news. Drag it if it is in your way." })
        end),
        K.Button(sec.frame, "Back above the chat", "Puts the note back at its first spot, just above the chat box.", function()
            ns.SaveNoteSpot(nil)
            if UI.note then UI.note.Place() end
            UI.SetStatus("Notes sit above the chat again.", "good")
        end, "tool"),
    })
    sec:Text("Update notices and party book notes also send a little to your group, so their switches are on Privacy & About. A book a friend offers you always asks first.",
        { gapAbove = 12 })
end
