local ADDON_NAME, ns = ...

-- =========================================================
-- Loot (0.8.0: split out of Chronicle.lua): where an item came from
-- ("crafted", "from Arugal", "quest reward", ...) and who won a roll.
-- =========================================================
local C = ns.ChronicleState
local InInstance, Pattern = C.InInstance, C.Pattern

local LOOT_PATTERNS = {}
local function LootPatterns()
    if LOOT_PATTERNS.ready then return LOOT_PATTERNS end
    LOOT_PATTERNS.ready = true
    LOOT_PATTERNS.created = Pattern("LOOT_ITEM_CREATED_SELF")
    LOOT_PATTERNS.createdMulti = Pattern("LOOT_ITEM_CREATED_SELF_MULTIPLE")
    LOOT_PATTERNS.pushed = Pattern("LOOT_ITEM_PUSHED_SELF")
    LOOT_PATTERNS.pushedMulti = Pattern("LOOT_ITEM_PUSHED_SELF_MULTIPLE")
    LOOT_PATTERNS.won = Pattern("LOOT_ROLL_WON")
    LOOT_PATTERNS.youWon = Pattern("LOOT_ROLL_YOU_WON")
    -- 0.7.1: the lines that say who got an item (others first: name, item)
    LOOT_PATTERNS.got = {}
    for _, g in ipairs({ "LOOT_ITEM_MULTIPLE", "LOOT_ITEM", "LOOT_ITEM_PUSHED_MULTIPLE", "LOOT_ITEM_PUSHED" }) do
        local p = Pattern(g)
        if p then table.insert(LOOT_PATTERNS.got, p) end
    end
    LOOT_PATTERNS.gotSelf = {}
    for _, g in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE",
        "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_CREATED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF" }) do
        local p = Pattern(g)
        if p then table.insert(LOOT_PATTERNS.gotSelf, p) end
    end
    return LOOT_PATTERNS
end

-- 0.7.1: what a loot line is. "got" (someone got an item), "won" (a roll
-- result) or nil (roll chatter and anything else), plus the name it names
-- (nil for your own lines). Names may hold spaces.
function ns.LootLineKind(plain)
    local p = LootPatterns()
    local msg = plain or ""
    if (p.youWon and msg:match(p.youWon)) or msg:find("^You won") then return "won", nil end
    local w = p.won and msg:match(p.won)
    if w then return "won", w end
    w = msg:match("^(.-)%s+won:")
    if w and w ~= "" then return "won", w end
    for _, pat in ipairs(p.gotSelf) do
        if msg:match(pat) then return "got", nil end
    end
    for _, pat in ipairs(p.got) do
        local who = msg:match(pat)
        if who then return "got", who end
    end
    if msg:find("^You receive") or msg:find("^You create") then return "got", nil end
    w = msg:match("^(.-)%s+receives? loot:") or msg:match("^(.-)%s+receives? item:") or msg:match("^(.-)%s+creates?:")
    if w and w ~= "" then return "got", w end
    return nil, nil
end

-- A won roll waits (2 minutes) for the line that hands the item over
C.rollWinners = {}
local function RollKey(item, who)
    return (tostring(item or ""):gsub("%s*[xX]%d+$", "")):lower() .. "|" .. tostring(ns.StripRealm(who) or ""):lower()
end
local function SelfNames()
    local list = { "@self" }
    local short = ns.StripRealm(UnitName("player"))
    local full = ns.GetUnitFullName and ns.StripRealm(ns.GetUnitFullName("player"))
    if short then table.insert(list, short) end
    if full then table.insert(list, full) end
    return list
end
-- who nil = you
function ns.NoteRollWinner(item, who)
    C.rollWinners[RollKey(item, who or "@self")] = GetTime()
end
function ns.TakeRollWinner(item, who)
    for _, name in ipairs(who and { who } or SelfNames()) do
        local k = RollKey(item, name)
        local at = C.rollWinners[k]
        if at then
            C.rollWinners[k] = nil
            return (GetTime() - at) <= 120
        end
    end
    return false
end

-- 0.8.0: who chose Need, Greed or Pass on an item, so a won roll reads
-- "won on a Need roll; Mira passed" (the roll numbers stay out)
C.rollChoices = {}
local function ItemKey(item) return (tostring(item or ""):gsub("[%[%]]", ""):gsub("%s*[xX]%d+$", "")):lower() end
local function ChoicePatterns()
    local p = {}
    for _, g in ipairs({ { "LOOT_ROLL_NEED", "Need" }, { "LOOT_ROLL_GREED", "Greed" }, { "LOOT_ROLL_DISENCHANT", "Disenchant" },
        { "LOOT_ROLL_PASSED", "Pass" }, { "LOOT_ROLL_PASSED_AUTO", "Pass" } }) do
        local pat = Pattern(g[1])
        if pat then p[#p + 1] = { pat, g[2] } end
    end
    return p
end
function ns.NoteRollChoice(plain)
    local msg = plain or ""
    local who, choice, item
    for _, pc in ipairs(ChoicePatterns()) do
        local a, b = msg:match(pc[1])
        if a and b then who, item, choice = a, b, pc[2] break end
    end
    if not who then
        local a, c, b = msg:match("^(.-) ha[sv]e? selected (%a+) for: (.+)$")
        if a then who, choice, item = a, c, b end
    end
    if not who then
        local a, b = msg:match("^(.-) passed on: (.+)$")
        if not a then a, b = msg:match("^(.-) automatically passed on: (.-) because") end
        if a then who, choice, item = a, "Pass", b end
    end
    if not who or not item then return false end
    if who == "You" then who = "@self" end
    item = ItemKey(item:gsub("%.$", ""))
    local list = C.rollChoices[item] or { at = GetTime() }
    if (GetTime() - list.at) > 180 then list = { at = GetTime() } end
    list[#list + 1] = { who = ns.StripRealm(who) or who, choice = choice }
    C.rollChoices[item] = list
    return true
end
-- 1.1.0: whether you chose Need on an item that someone else then won
-- (a plain fact for the raid's spoils, "contested"; read before
-- ns.RollSource takes the roll's choices away)
function ns.SelfNeeded(item, winner)
    if type(winner) ~= "string" or winner == "" then return false end
    local list = C.rollChoices[ItemKey(item)]
    if not list or (GetTime() - list.at) > 180 then return false end
    local me = {}
    for _, n in ipairs(SelfNames()) do me[n:lower()] = true end
    if me[tostring(ns.StripRealm(winner) or winner):lower()] then return false end
    for _, c in ipairs(list) do
        if me[tostring(c.who):lower()] and c.choice == "Need" then return true end
    end
    return false
end

-- "won roll", or "won on a Need roll; Mira passed, Thal chose Greed"
function ns.RollSource(item, winner)
    local key = ItemKey(item)
    local list = C.rollChoices[key]
    C.rollChoices[key] = nil
    if not list or (GetTime() - list.at) > 180 then return "won roll" end
    local me = {}
    for _, n in ipairs(SelfNames()) do me[n:lower()] = true end
    local function IsWinner(w)
        if winner then return w:lower() == tostring(ns.StripRealm(winner) or winner):lower() end
        return me[w:lower()] or false
    end
    local won, others = nil, {}
    for _, c in ipairs(list) do
        local name = c.who == "@self" and (ns.ResolveCanonicalPlayerName(ns.StripRealm(UnitName("player")) or "") or "you") or c.who
        if IsWinner(c.who) or (c.who == "@self" and not winner) then
            won = c.choice
        elseif #others < 3 then
            others[#others + 1] = name .. (c.choice == "Pass" and " passed" or (" chose " .. c.choice))
        end
    end
    local text = (won and won ~= "Pass") and ("won on a " .. won .. " roll") or "won roll"
    if #others > 0 then text = text .. "; " .. table.concat(others, ", ") end
    return text
end

-- Loot lines that fit no known kind go to the debug log (20 a session)
local skipped = 0
function ns.NoteSkippedLoot(plain)
    if skipped >= 20 then return end
    skipped = skipped + 1
    ns.Debug("loot", "skipped loot line: " .. tostring(plain))
end

local function Recent(at, sec) return at and (GetTime() - at) <= sec end

-- plainMsg: the loot line without colors or link codes. Returns a short
-- source such as "crafted", "from Arugal", "quest reward" or nil.
function ns.ClassifyLootSource(plainMsg, isSelf)
    local p = LootPatterns()
    local msg = plainMsg or ""
    local low = msg:lower()
    if (p.created and msg:match(p.created)) or (p.createdMulti and msg:match(p.createdMulti)) or low:find("^you create") then
        return "crafted"
    end
    local pushed = (p.pushed and msg:match(p.pushed)) or (p.pushedMulti and msg:match(p.pushedMulti)) or low:find("^you receive item")
    if isSelf then
        if C.ctx.loot or Recent(C.ctx.lootAt, 2) then
            if C.ctx.lootGather then return "gathered (" .. C.ctx.lootGather .. ")" end
            if C.ctx.lootFrom then return "from " .. C.ctx.lootFrom end
            return "looted"
        end
        if Recent(C.ctx.questAt, 4) then return "quest reward" end
        -- 0.8.0: an item made at a profession window right now is crafted,
        -- even when the game says "You receive item" (also beside a vendor
        -- or a mailbox)
        if C.ctx.craft and Recent(C.ctx.craftAt, 4) then return "crafted" end
        if C.ctx.merchant then return "bought" end
        -- mail only while the mailbox is open, and shortly after you took
        -- something from it
        if C.ctx.mail and Recent(C.ctx.mailAt, 8) and not InInstance() then return "mail" end
        if C.ctx.trade or Recent(C.ctx.tradeAt, 4) then return "traded" end
        if pushed then return "received" end
    end
    if Recent(C.ctx.killAt, 90) and C.ctx.killName then return "from " .. C.ctx.killName end
    return nil
end

function ns.NoteBossLootSource(bossName)
    C.ctx.killName, C.ctx.killAt = bossName, GetTime()
end

-- 0.8.0: green or better items still in the loot window when it closes
-- were left behind (locked items are being rolled for and don't count)
local inWindow = {}
local function OnLootOpened()
    C.ctx.loot, C.ctx.lootAt = true, GetTime()
    C.ctx.lootGather, C.ctx.lootFrom = nil, nil
    if Recent(C.ctx.gatherAt, 6) then
        C.ctx.lootGather = C.ctx.gather
    elseif UnitExists("target") and ns.SafeBool(UnitIsDead("target")) and not ns.SafeBool(UnitIsPlayer("target")) then
        C.ctx.lootFrom = ns.SafeStr(UnitName("target"))
    end
    inWindow = {}
    if C.ctx.lootGather or not (GetNumLootItems and GetLootSlotLink and GetLootSlotInfo) or not ns.GetActiveAdventure() then return end
    local okN, n = pcall(GetNumLootItems)
    for i = 1, math.min(okN and ns.SafeNum(n) or 0, 20) do
        local okL, link = pcall(GetLootSlotLink, i)
        local okI, _, _, _, _, quality, locked = pcall(GetLootSlotInfo, i)
        link = okL and ns.SafeStr(link) or nil
        quality = okI and ns.SafeNum(quality) or nil
        if link and quality and quality >= 2 and not (okI and locked) and not ns.IsQuestItem(link) then
            inWindow[i] = link:match("(%[.-%])")
        end
    end
end
local function OnLootClosed()
    local from = C.ctx.lootFrom
    for _, item in pairs(inWindow) do
        if item and ns.RecordAdventureLootLeft then ns.RecordAdventureLootLeft(item, from) end
    end
    inWindow = {}
end

-- Quest items: item class 12 (Quest)
function ns.IsQuestItem(link)
    if not link then return false end
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, itemType, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, link)
        if ok and (classID == 12 or itemType == "Quest") then return true end
    end
    return false
end

-- Where you are when an item arrives: at a merchant, the mailbox, a trade
-- or a loot window
ns.On("MERCHANT_SHOW", function() C.ctx.merchant = true end)
ns.On("MERCHANT_CLOSED", function() C.ctx.merchant = false end)
ns.On("MAIL_SHOW", function() C.ctx.mail, C.ctx.mailAt = true, GetTime() end)
ns.On({ "MAIL_INBOX_UPDATE", "MAIL_SUCCESS" }, function() if C.ctx.mail then C.ctx.mailAt = GetTime() end end)
ns.On("MAIL_CLOSED", function() C.ctx.mail = false end)
-- 0.8.0: a profession window open (crafting), and your last cast in it
ns.On({ "TRADE_SKILL_SHOW", "CRAFT_SHOW" }, function() C.ctx.craft = true end)
ns.On({ "TRADE_SKILL_CLOSE", "CRAFT_CLOSE" }, function() C.ctx.craft = false end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit) if unit == "player" and C.ctx.craft then C.ctx.craftAt = GetTime() end end)
ns.On("TRADE_SHOW", function() C.ctx.trade = true end)
ns.On("TRADE_CLOSED", function() C.ctx.trade, C.ctx.tradeAt = false, GetTime() end)
ns.On("LOOT_OPENED", function() OnLootOpened() end)
ns.On("LOOT_SLOT_CLEARED", function(_, slot) slot = ns.SafeNum(slot) if slot then inWindow[slot] = nil end end)
ns.On("LOOT_CLOSED", function()
    C.ctx.loot, C.ctx.lootAt = false, GetTime()
    OnLootClosed()
end)
