local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE STRANGER TEST (1.4 UI overhaul, wave 4, package 4C): what the game
-- really showed around the welcome, in the self-check, so the author's next
-- logout on a fresh character proves it:
--   "stranger test d"  the first place opened from the rail after the
--                      welcome, and whether the open book showed
--   "stranger test e"  how the welcome ended (Begin, Not now, Escape,
--                      closed, a fight) and that nothing said yes by itself
-- (Build 6A: lines a, b and c told the guided walk through the study, which
-- left; the card comes alone.) Reads only; nothing is saved but the
-- self-check's own lines.
-- =========================================================
local Wf = UI.welcome
local W = UI.welcomeAnchors
if not (Wf and W) then return end

local X = {}
Wf.proof = X

local function Note(letter, line)
    X[letter] = line
    if ns.SelfCheckNote then ns.SelfCheckNote("stranger test " .. letter, line) end
    ns.Debug("ui", "stranger test " .. letter .. ": " .. line)
end
X.Note = Note

-- (e): how it ended; then (d) waits for the first place opened from the rail
local HOW = { no = "Not now, Escape or closed", begun = "finished (Begin, the player's own click)", fight = "a fight",
    link = "the privacy link" }
Wf.OnEnd(function(how)
    local dormant = ns.Dormant and ns.Dormant() or false
    local yes = (how == "begun") and "the only yes was the player's Begin" or
        (dormant and "nothing was answered yes (Retold still asleep)" or "nothing was answered yes (the account was begun before)")
    Note("e", string.format("%s (%s); the card alone; %s", HOW[how] or tostring(how), tostring(how), yes))
    X.waitPlace = (UI.frame and UI.frame:IsShown()) and true or nil
    if how == "begun" or how == "link" then X.waitPlace = true end
end)

ns.Listen("placeShown", function(key)
    if not X.waitPlace or Wf.active then return end
    if key == "study" then return end
    X.waitPlace = nil
    local SP = UI.spread
    local open = SP and SP.IsShown and SP.IsShown() or false
    Note("d", string.format("first place from the rail: %s, the open book %s%s", tostring(key), open and "shown" or "NOT shown",
        open and SP.frame and (" at " .. W.ScreenRect(SP.frame)) or ""))
end)
-- (the window shown again after the welcome: the next place counts)
UI.frame:HookScript("OnShow", function()
    if not Wf.active and X.e and not X.d then X.waitPlace = true end
end)
