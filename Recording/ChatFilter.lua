local ADDON_NAME, ns = ...

-- =========================================================
-- Chat that is not a person's (moved out of Runs.lua in 1.1.0): lines
-- other addons post, and out-of-character talk. Never recorded.
-- =========================================================

-- Lines other addons post by themselves (quest trackers, boss timers,
-- interrupt and taunt announcers, raid-icon callouts): nobody said them,
-- so they are never recorded, quoted or counted as a companion's words.
-- Lowercase Lua patterns; add a new addon here.
ns.ADDON_CHAT = {
    -- (raid icons: only a line that is little more than the icons, see IsIconCallout)
    "^%W*questie%W", "^%W*dbm%W", "^%W*deadly boss mods", "^%W*bigwigs", "^%W*big wigs", "^%W*%[bw%]",
    "^%W*rsa[%]>:]", "^%W*details!", "^%W*skada[%]>:]", "^%W*recount[%]>:]", "^%W*omen[%]>:]",
    "^%W*quest accepted", "^%W*quest completed", "^%W*quest complete[%s!:]", "^%W*quest progress", "quest progress:",
    "%d+/%d+ [^.!?]* slain", "%d+/%d+ [^.!?]* collected", "%d+/%d+ [^.!?]* killed",
    "^%W*pulling in %d+", "^%W*pull in %d+", "^%W*pull timer", "^%W*interrupted .-'s ",
    "^%W*taunted ", "^%W*taunt failed", "^%W*taunt resisted", "^%W*resisted:", "^%W*missed taunt",
    -- 1.1: WeakAuras and RestedXP announcers
    "^%W*weakauras", "^%W*%[wa%]", "^%W*restedxp", "^%W*%[rxp%]", "^%W*rxp[%]>:]",
}
-- 1.1: patterns about how a raw chat message starts (!/? bot commands,
-- [Tag] prefixes). Kept apart from ADDON_CHAT: that list also reads whole
-- timeline lines (the Full Log), and every one of those starts with "[".
-- 1.1.0: only the shape of a bot command ("!loot", "!invite Name"): a
-- player's "!!! RUN" or "?" is talk
ns.ADDON_CHAT_START = { "^%s*![%a][%w_]*%s*$", "^%s*![%a][%w_]*%s+%S+%s*%S*%s*$" }
function ns.IsAddonChatMessage(msg)
    if not msg or msg == "" then return false end
    if ns.IsAddonChat(msg) then return true end
    local low = tostring(msg):lower()
    for _, p in ipairs(ns.ADDON_CHAT_START) do
        if low:find(p) then return true end
    end
    return false
end
local ICONS = { "{rt%d}", "{star}", "{circle}", "{diamond}", "{triangle}", "{moon}", "{square}", "{cross}", "{skull}" }
-- a raid-icon callout: icons, numbers and a few short words ("{skull} first {x} 2"),
-- never a sentence a player wrote around one ("kill {skull} first, then the healer")
local function IsIconCallout(low)
    local has = false
    for _, p in ipairs(ICONS) do if low:find(p) then has = true break end end
    if not has or #low >= 20 then return false end
    return low:find("^[%s{}%w]*$") ~= nil
end
function ns.IsAddonChat(text)
    if not text or text == "" then return false end
    local low = tostring(text):lower()
    if IsIconCallout(low) then return true end
    for _, p in ipairs(ns.ADDON_CHAT) do
        if low:find(p) then return true end
    end
    return false
end

-- Out-of-character chatter never goes into the story log (an addon's own
-- lines count as such)
function ns.IsOocText(text)
    if not text or text == "" then return false end
    if ns.IsAddonChat(text) then return true end
    local low = text:lower()
    if low:find("((", 1, true) or low:find("))", 1, true) then return true end
    if low:find("%[ooc") or low:find("^%s*ooc[%s:%-]") or low:find("%f[%a]ooc%f[%A]") then return true end
    return false
end
