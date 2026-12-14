local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options > General (1.1.1: General and Effects in one tab): the book
-- button and the window, your signature, and how the study and the book
-- move, sound and look. None of it changes what is recorded.
-- =========================================================
local O = UI.options
local K = O.kit

-- ---------------------------------------------------------
-- The book button and the window
-- ---------------------------------------------------------
do
    local sec = O.Section("GENERAL", 10, "GENERAL", "The book button and the window")
    sec:Rows({
        { key = "iconMode", label = "Book button", names = { MINIMAP = "On the minimap", FLOAT = "Floating" },
          tip = "On the minimap: the book button sits on the minimap's edge; drag it around. Floating: a book button you can drag anywhere on the screen. Both open the window on left-click and the recording menu on right-click." },
    })
    sec:Buttons({
        K.Button(sec.frame, "Reset window", "Puts the window back to its default size in the middle of the screen.",
            function() UI.ResetWindow() end, "tool"),
        K.Button(sec.frame, "Feedback", "An idea or a bug? Shows where to send it, with a bug report (version and Retold's own saved errors, never chat) to paste in.",
            function() UI.OpenFeedback() end),
    })
    sec:Text("Shortcut keys (open the window, mark a moment, start or end a run, and more) are set in the game's own Esc > Options > Keybindings > AddOns > Retold.")
end

-- ---------------------------------------------------------
-- Your signature (1.0.1): drawn by hand, or the first name and the last
-- name's first letter
-- ---------------------------------------------------------
do
    local sec = O.Section("GENERAL", 20, "SIGNATURE", "Your signature")
    local SIG_W, SIG_H = 240, 64
    local box = CreateFrame("Frame", nil, sec.frame)
    box:SetSize(SIG_W + 150, SIG_H)
    local sig = CreateFrame("Frame", nil, box)
    sig:SetSize(SIG_W, SIG_H)
    sig:SetPoint("TOPLEFT", 0, 0)
    sig:EnableMouse(true)
    sig.tipTitle = "|cffffd100Your signature|r"
    sig.tipText = "Written in ink at the end of this character's books, and sent with a book you share. Click to sign by hand; with nothing drawn, books are signed with your first name and the first letter of your last (\"Dara Q.\")."
    sig.tipAnchor = "ANCHOR_BOTTOM"
    sig:SetScript("OnEnter", function(self) UI.Tooltip(self, self.tipTitle, self.tipText) end)
    sig:SetScript("OnLeave", UI.HideTooltip)
    local rule = sig:CreateTexture(nil, "BORDER")
    rule:SetColorTexture(0.36, 0.23, 0.10, 0.45)
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", 6, SIG_H * 0.22)
    rule:SetPoint("BOTTOMRIGHT", -6, SIG_H * 0.22)
    sig.ink = CreateFrame("Frame", nil, sig)
    sig.ink:SetAllPoints()
    sig.typed = sig:CreateFontString(nil, "OVERLAY")
    if UI.BookFont then UI.BookFont(sig.typed, "sign", 24) end
    sig.typed:SetPoint("BOTTOMLEFT", sig, "BOTTOMLEFT", 10, SIG_H * 0.22 + 2)
    sig.typed:SetTextColor(0.11, 0.14, 0.25)
    function sig.Show()
        local strokes = ns.SignStrokes and ns.SignStrokes(ns.CharGet("signDrawn"))
        UI.DrawInk(sig.ink, strokes or {}, SIG_W, SIG_H, nil, 2.2)
        sig.typed:SetText(strokes and "" or (ns.DefaultSignature(ns.Me()) or ""))
        return strokes ~= nil
    end
    local hand = K.Button(box, "Sign by hand...",
        "Draw your signature with the mouse. Your books end with it in ink; clear it to sign with your first name and last initial again.")
    hand.tipTitle = "|cffffd100Sign by hand|r"
    hand:SetPoint("LEFT", sig, "RIGHT", 12, 0)
    local function HandLabel()
        local drawn = sig.Show()
        hand:SetText(drawn and "Sign again..." or "Sign by hand...")
        hand:SetWidth(UI.ButtonWidth(hand))
    end
    hand:SetScript("OnClick", function() UI.OpenSignPad(HandLabel) end)
    hand:HookScript("OnShow", HandLabel)
    sig:SetScript("OnMouseUp", function() UI.OpenSignPad(HandLabel) end)
    O.signHand, O.signature, O.SignatureShown = hand, sig, HandLabel
    sec:Custom(box, function(holder, y, w)
        HandLabel()
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
        return SIG_H
    end)
end

-- ---------------------------------------------------------
-- Effects (0.8.0, part 7): what moves, what sounds and how it looks
-- ---------------------------------------------------------
do
    local sec = O.Section("GENERAL", 30, "EFFECTS", "Animations and sound")
    sec:Rows({
        { key = "bookMotion", label = "Animations",
          tip = "The book opens from its front cover, its pages bend over the spine as they turn (or as you pull one over by its edge) and it closes to its cover, things you have not used yet catch the light now and then, leaves slide up from the desk, menus drop open, lists and notes fill in line by line, and a new story's spine shimmers. Off: everything happens at once and stands still, the room too." },
        { key = "bookTurn", label = "Page turn style", names = { BEND = "Bent live", FRAMES = "Drawn frames" },
          active = function() return ns.Get("bookMotion") end,
          tip = "How a turning page is drawn. Bent live: the page bends as it goes over and follows your hand smoothly. Drawn frames: the same turn from drawn pictures; choose it if the turning page looks wrong on your game client. Needs Animations." },
        { key = "roomMotion", label = "Animate the study (fire, light, sounds)",
          tip = "The fire burns and the candles flicker, sunlight, sunset or moonlight falls in from the window, sparks rise and dust drifts in the light. The fire crackles softly and the rain patters outside (the game's own sounds, at your ambience volume). It all rests while a book or a leaf covers the room and in combat. Off: the room is a still, silent painting (the book still moves while Animations is on)." },
        { key = "bookMusic", label = "Play the place's music while reading",
          tip = "Off (default): the book is silent and the game's music goes on as usual. On: while a story's book is open, the game's own music for its place plays: the dungeon's music, or the music of the land it happened in (at your music volume; not when Story scenes is off)." },
    })
end

do
    local sec = O.Section("GENERAL", 40, "STUDY", "The study")
    sec:Rows({
        { key = "roomTime", label = "Time of day at the window",
          names = { AUTO = "Automatic", DAY = "Day", DUSK = "Dusk", NIGHT = "Night" },
          tip = "Automatic (default): the study follows your own clock and the season, sunlight by day, a warm sunset at dusk, moonlight at night. Day, Dusk or Night: the study always shows that light." },
        { key = "roomWeather", label = "Weather at the window",
          names = { AUTO = "Automatic", CLEAR = "Clear", RAIN = "Rain", FOG = "Fog", SNOW = "Snow" },
          tip = "Automatic (default): a clear sky, a light rain, the wet town after it, fog or snow outside the study's window, each in its turn: the sky changes once an hour (it needs the study's animation). Clear, Rain, Fog or Snow: always that weather. The game does not tell addons the real weather where you stand, so it is the study's own." },
        { key = "roomDim", label = "Darker study background",
          tip = "Darkens the painting behind your books and tools, for late hours and tired eyes." },
        { key = "roomLabels", label = "Always show room labels",
          tip = "Off (default): the little parchment names by the Journal, the quill, the Companions book and the import scroll show when you point at them, and until you have used each one once. The Options key keeps its name always. On: every name always shows." },
    })
end

-- ---------------------------------------------------------
-- This character (1.2, B4): a character that was renamed takes its old
-- name's books and companions (UI/UI_CharRename.lua)
-- ---------------------------------------------------------
do
    local sec = O.Section("GENERAL", 25, "CHARACTER", "This character")
    sec:Text("Books, companions and memories belong to the character that made them, by its name. After a new name, bring the old name's here.")
    sec:Buttons({
        K.Button(sec.frame, "I renamed this character...", "Shows the older names on this account and what each keeps. Nothing moves until you say yes.",
            function() if UI.OpenRename then UI.OpenRename() end end, "tool"),
    })
end

do
    local sec = O.Section("GENERAL", 50, "PAGES", "Pages and text")
    sec:Rows({
        { key = "bookPages", label = "Page color", names = { PARCHMENT = "Cream paper", LIGHT = "Bright paper" },
          tip = "Cream paper: warm pages, with the story's colors inked darker so they read on paper. Bright paper: the same, on brighter pages." },
        { key = "bookText", label = "Book text size", names = { NORMAL = "Normal", LARGE = "Large", LARGER = "Larger" },
          tip = "How large the words in a book are. Large and Larger make the type bigger for easier reading; the pages flow again, so a book has more of them." },
    })
end
