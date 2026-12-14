local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- MEMORIES FROM OLD BOOKS (1.1.0): the reasons of our own windows
-- A memory from an old book never comes over something of ours that is
-- in use: the Retold window (the study, a book, the Journal), a short
-- tale, a letter, the first letter, the send window, or a note that is
-- showing or waiting. These are the reasons only this side can know;
-- the others are in Features/Recall/RecallWhen.lua and Core/Quiet.lua.
-- A look the player asked for ("preview") is not held back.
-- =========================================================
local function Shown(f)
    if type(f) ~= "table" or not f.IsShown then return false end
    local ok, shown = pcall(f.IsShown, f)
    return ok and shown and true or false
end

-- (name of the table in ns.UI, the word for the debug log)
local OURS = {
    { "setup", "our letter" }, { "letterWindow", "a letter" }, { "tale", "a short tale" },
    { "sendBooks", "our window" }, { "book", "a book" }, { "welcomeLetter", "our letter" }, { "away", "away reading" },
}

ns.QuietGuard(function(context, trigger)
    if context ~= "recall" or trigger == "preview" then return nil end
    -- (the key "Call up a memory" is asked with the Retold window open and hidden
    -- by Alt+Z: that window alone does not hold it back)
    if Shown(UI.frame) and trigger ~= "call" then return "our window" end
    if UI.welcome and UI.welcome.active then return "the welcome" end
    for _, o in ipairs(OURS) do
        local t = UI[o[1]]
        if type(t) == "table" and Shown(t.frame) then return o[2] end
    end
    if UI.note and UI.note.Busy and UI.note.Busy() then return "a note" end
end)
