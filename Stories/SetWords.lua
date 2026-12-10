local _, ns = ...

-- =========================================================
-- The words for a set made whole (1.1.0, sets and the grind). The facts
-- are saved plainly elsewhere (Recording/SetGrind.lua: run.setGrindEnd,
-- run.friendSets); this file only words them, from the bank
-- Stories/Banks/Bank_SetLore.lua, the same way every time for the same
-- seed. Nothing here is saved, and no number is ever written: a wait is
-- "weeks", a try is "going back".
--   ns.SetFamilyOf(setName)          the named family of an old set, or nil
--   ns.SetArmorOf(itemId)            "cloth" | "leather" | "mail" | "plate" | nil
--   ns.SetSpanKey(secs)              "days" | "weeks" | "season" | "long"
--   ns.SetTriesKey(n)                nil | "few" | "many" | "countless"
--   ns.SetCalled(setName, itemId, place, seed)
--                                    "the Lawbringer Armor, the harness of
--                                    those who went down into the Molten Core"
--   ns.SetWholeWords(fact, seed)     the sentences for a set made whole:
--                                    fact = { setName, itemId, place, who,
--                                    mine, secs, tries }
--   ns.SetGrindSpanWords(fact, seed) only the wait and the going back
-- In character the same facts read the same: the wording is the only layer.
-- =========================================================
local BANK = "setlore"

ns.SET_SPANS = { { 3 * 86400, "days" }, { 45 * 86400, "weeks" }, { 120 * 86400, "season" } }
ns.SET_TRIES = { { 1, nil }, { 3, "few" }, { 10, "many" } }

local function Name(setName)
    local s = type(setName) == "string" and setName:gsub("^%s+", ""):gsub("%s+$", "") or ""
    return s ~= "" and s or nil
end

function ns.SetFamilyOf(setName)
    local s = Name(setName)
    return s and ns.SET_LORE_NAMES and ns.SET_LORE_NAMES[s:lower()] or nil
end

-- armor of class 4, subclass 1 to 4 (the game's own numbers)
local ARMOR = { [1] = "cloth", [2] = "leather", [3] = "mail", [4] = "plate" }
function ns.SetArmorOf(itemId)
    itemId = tonumber(itemId)
    local f = C_Item and C_Item.GetItemInfoInstant
    if not itemId or not f then return nil end
    local ok, _, _, _, _, _, cls, sub = pcall(f, itemId)
    if not ok or ns.SafeNum(cls) ~= 4 then return nil end
    return ARMOR[ns.SafeNum(sub) or -1]
end

function ns.SetSpanKey(secs)
    secs = tonumber(secs) or 0
    for _, s in ipairs(ns.SET_SPANS) do if secs < s[1] then return s[2] end end
    return "long"
end

function ns.SetTriesKey(n)
    n = tonumber(n) or 0
    for _, s in ipairs(ns.SET_TRIES) do if n <= s[1] then return s[2] end end
    return "countless"
end

local function Say(group, facts, slots, seed)
    if not ns.BankSay then return nil end
    local text = ns.BankSay(BANK, group, facts, slots, seed)
    return text
end

-- "the Lawbringer Armor": the set's own name with "the" in front, once
local function The(setName)
    local s = Name(setName)
    if not s then return nil end
    return "the " .. s:gsub("^[Tt]he ", "")
end

function ns.SetCalled(setName, itemId, place, seed)
    local the = The(setName)
    if not the then return nil end
    local facts = { set = true }
    local fam = ns.SetFamilyOf(setName)
    local what
    if fam then
        facts["family:" .. fam] = true
        what = Say("family." .. fam, facts, {}, seed)
    end
    if not what then
        local armor = ns.SetArmorOf(itemId)
        if type(place) == "string" and place ~= "" then
            facts.place = true
            what = Say("arch.place", facts, { place = (place:gsub("^The ", "the ")) }, seed)
        elseif armor then
            facts[armor] = true
            what = Say("arch." .. armor, facts, {}, seed)
        else
            what = Say("arch.any", facts, {}, seed)
        end
    end
    return what and (the .. ", " .. what) or the
end

local function First(name) return (tostring(name or ""):match("^(%S+)")) end

function ns.SetWholeWords(fact, seed)
    if type(fact) ~= "table" then return nil end
    local who = First(fact.who)
    local called = ns.SetCalled(fact.setName, fact.itemId, fact.place, seed)
    if not called or not who then return nil end
    seed = tostring(seed or "") .. "|" .. tostring(fact.setName)
    local out = {}
    if fact.mine then
        out[1] = Say("whole.me", { me = true, set = true }, { me = who, set = called }, seed)
    else
        out[1] = Say("whole.friend", { friend = true, set = true }, { who = who, set = called }, seed)
    end
    if not out[1] then return nil end
    -- how long the grind was: the recorder's own only (a friend's wait is not known)
    if fact.mine then out[#out + 1] = ns.SetGrindSpanWords(fact, seed) end
    return table.concat(out, " ")
end

-- only how long it took and how often they went back ("That piece had been
-- missing for weeks. It had taken going back more than once."), or nil
-- when the wait is not known (a set already whole when first seen)
function ns.SetGrindSpanWords(fact, seed)
    if type(fact) ~= "table" or not tonumber(fact.secs) then return nil end
    seed = tostring(seed or "") .. "|" .. tostring(fact.setName)
    local out = {}
    local span = ns.SetSpanKey(fact.secs)
    out[#out + 1] = Say("span." .. span, { ["span:" .. span] = true }, {}, seed)
    local tries = ns.SetTriesKey(fact.tries)
    if tries then out[#out + 1] = Say("tries." .. tries, { ["tries:" .. tries] = true }, {}, seed) end
    return #out > 0 and table.concat(out, " ") or nil
end
