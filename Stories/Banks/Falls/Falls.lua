-- Retold - Banks/Falls/Falls.lua (1.3, pass 2a: the lords' own lines)
-- Layer 1 of a fall: what a lord is, worded for a friend's fall in his
-- fight, the reader's own fall to him (only where the game's recap named
-- him) and his end. Loaded first of the Falls folder; the packs call:
--   ns.LordLines{ place = "blackfathom deeps",
--       ["twilight lord kelris"] = { fall = { ... }, own = { ... }, kill = { ... } }, ... }
-- Keys are the lord's name in lower case, as in BossWords.lua. A later
-- batch of five dungeons is one more Lords_PackNN.lua and one toc line.
-- The other shapes the engine reads (NarratorFalls.lua):
--   ns.FOE_KINDS / ns.FoeKind(name)            FoeKinds.lua (Layer 2 keys)
--   ns.NARRATOR_BANKS.fallkinds  "kind.<key>"  Bank_FallKinds.lua (Layer 2)
--   ns.NARRATOR_BANKS.fallsits   "sit.*"       Bank_FallSits.lua (Layer 3)
--   ns.NARRATOR_BANKS.kills      "kill.*"      Bank_Kills.lua (a lord's end)
-- Slots {who} (the one who fell) and {foe} (the foe as the book names
-- it), never at a sentence's start. The wording rule (vivid weapon and
-- nature yes; figures, unconfirmed mechanics, game words, "went down", long
-- dashes, non-ASCII, a pronoun for {who} no) is in NarratorFalls.lua. Data only.
local _, ns = ...

ns.LORD_LINES = ns.LORD_LINES or {}

function ns.LordLines(pack)
    if type(pack) ~= "table" then return end
    for name, entry in pairs(pack) do
        if name ~= "place" and type(entry) == "table" then
            entry.place = pack.place
            ns.LORD_LINES[tostring(name):lower()] = entry
        end
    end
end

-- (a pack loaded before this file waited for it)
for _, pack in ipairs(ns.LORD_PACKS_WAITING or {}) do ns.LordLines(pack) end
ns.LORD_PACKS_WAITING = nil
