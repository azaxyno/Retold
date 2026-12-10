local ADDON_NAME, ns = ...

-- =========================================================
-- Loot (0.8.0: split out of Events.lua): reads the game's loot and coin
-- chat lines for the copy's Loot buffer and for the live run.
-- =========================================================

-- Item quality colors (index = quality). Used when a loot link carries the
-- modern "|cnIQ4:" color tag or no color at all, so lines never render white.
-- (the colours: ns.QUALITY_HEX in Core/Game.lua)
local QUALITY_HEX = ns.QUALITY_HEX
local HEX_TO_QUALITY = ns.QUALITY_OF_HEX

-- Returns quality number (or nil) and the hex color to draw the link in.
local function ResolveLinkColor(colorTag, linkData, fullLink)
    local q = tonumber((colorTag or ""):match("^nIQ(%d)"))
    local hex = (colorTag or ""):match("^ff(%x%x%x%x%x%x)")
    if hex then hex = hex:lower() end
    if not q and hex then q = HEX_TO_QUALITY[hex] end
    local linkType = (linkData or ""):match("^(%a+):")
    if not q and linkType == "item" then
        local itemId = tonumber(linkData:match("^item:(%d+)"))
        if itemId and C_Item and C_Item.GetItemQualityByID then
            local ok, res = pcall(C_Item.GetItemQualityByID, itemId)
            if ok and type(res) == "number" then q = res end
        end
        if not q and C_Item and C_Item.GetItemInfo then
            local ok, _, _, res = pcall(C_Item.GetItemInfo, fullLink)
            if ok and type(res) == "number" then q = res end
        end
    end
    if q and QUALITY_HEX[q] then
        return q, QUALITY_HEX[q]
    end
    if linkType == "currency" then
        return nil, hex or ns.COLORS.currency
    end
    return nil, hex or QUALITY_HEX[1]
end

local MONEY_WORDS = {
    gold = "coinGold", g = "coinGold",
    silver = "coinSilver", s = "coinSilver",
    copper = "coinCopper", c = "coinCopper",
}

-- Colors a plain text run: coin amounts get gold/silver/copper colors,
-- everything else the soft loot-text color.
local function ColorLootPlain(seg)
    if not seg or seg == "" then return "" end
    local out, last = {}, 1
    for s, num, unit, e in seg:gmatch("()(%d+)%s*(%a+)()") do
        local key = MONEY_WORDS[unit:lower()]
        if key then
            table.insert(out, ns.ColorText(seg:sub(last, s - 1), ns.COLORS.lootType))
            table.insert(out, ns.ColorText(num .. " " .. unit, ns.COLORS[key]))
            last = e
        end
    end
    table.insert(out, ns.ColorText(seg:sub(last), ns.COLORS.lootType))
    return table.concat(out)
end

-- Rebuilds a CHAT_MSG_LOOT / CHAT_MSG_MONEY line with per-quality item colors
-- and coin colors. Returns the colored line plus a list of found items.
local function BuildLootLine(safeMsg)
    local s = safeMsg
    -- Coin icons -> words, so the copied text reads cleanly for the AI
    s = s:gsub("(%d+)%s*|T[^|]-UI%-GoldIcon[^|]-|t", "%1 Gold")
    s = s:gsub("(%d+)%s*|T[^|]-UI%-SilverIcon[^|]-|t", "%1 Silver")
    s = s:gsub("(%d+)%s*|T[^|]-UI%-CopperIcon[^|]-|t", "%1 Copper")
    s = s:gsub("|T.-|t", "")

    local links, items = {}, {}
    local function Capture(full, colorTag, linkData, name)
        local q, hex = ResolveLinkColor(colorTag, linkData, full)
        local colored = ns.ColorText("[" .. name .. "]", hex)
        table.insert(links, colored)
        if (linkData or ""):match("^item:") then
            table.insert(items, { colored = colored, plain = "[" .. name .. "]", quality = q, link = full })
        end
        return "\001" .. #links .. "\002"
    end
    s = s:gsub("(|c([^|]*)|H([^|]*)|h%[([^%]]*)%]|h|r)", Capture)
    s = s:gsub("(|H([^|]*)|h%[([^%]]*)%]|h)", function(full, linkData, name)
        return Capture(full, "", linkData, name)
    end)

    -- Drop any leftover color codes before re-coloring the plain parts
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")

    local out, last = {}, 1
    for a, idx, b in s:gmatch("()\001(%d+)\002()") do
        table.insert(out, ColorLootPlain(s:sub(last, a - 1)))
        table.insert(out, links[tonumber(idx)] or "")
        last = b
    end
    table.insert(out, ColorLootPlain(s:sub(last)))
    return table.concat(out), items
end

-- Roll chatter ("X has selected Greed for", "Need Roll - 54 for", "passed on")
-- says nothing the AI needs. Who WON an item is kept.
local ROLL_SPAM = {
    "has selected", "have selected", "passed on", "automatically passed",
    "roll %- %d+", "rolls? %d+", "is not eligible", "you have selected",
}
local function IsRollSpam(plain)
    local low = (plain or ""):lower()
    if low:find(" won:", 1, true) or low:find(" won ", 1, true) then return false end
    for _, pat in ipairs(ROLL_SPAM) do
        if low:find(pat) then return true end
    end
    return false
end

-- Coin you pick up is summed into one [Loot] line instead of a line per corpse.
-- A pickup more than 2 minutes after the last one starts a new line.
local coinSum = { copper = 0, count = 0, at = 0, entry = nil }
local function ParseCopper(msg)
    local s = (msg or ""):gsub("|T[^|]-UI%-GoldIcon[^|]-|t", " Gold"):gsub("|T[^|]-UI%-SilverIcon[^|]-|t", " Silver")
        :gsub("|T[^|]-UI%-CopperIcon[^|]-|t", " Copper")
    s = ns.StripColors(s)
    local g = tonumber(s:match("(%d+)%s*[Gg]old")) or 0
    local sv = tonumber(s:match("(%d+)%s*[Ss]ilver")) or 0
    local c = tonumber(s:match("(%d+)%s*[Cc]opper")) or 0
    return g * 10000 + sv * 100 + c
end
local function FormatCoin(copper)
    local g = math.floor(copper / 10000)
    local sv = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local parts = {}
    if g > 0 then table.insert(parts, ns.ColorText(g .. " Gold", ns.COLORS.coinGold)) end
    if sv > 0 then table.insert(parts, ns.ColorText(sv .. " Silver", ns.COLORS.coinSilver)) end
    if c > 0 or #parts == 0 then table.insert(parts, ns.ColorText(c .. " Copper", ns.COLORS.coinCopper)) end
    return table.concat(parts, " ")
end
local function AddCoinPickup(msg)
    if not ns.RpCopyOn() then return end
    local copper = ParseCopper(msg)
    if copper <= 0 then return end
    local now = GetTime()
    local last = ns.logs.loot[#ns.logs.loot]
    if coinSum.entry and last == coinSum.entry and (now - coinSum.at) <= 120 then
        coinSum.copper = coinSum.copper + copper
        coinSum.count = coinSum.count + 1
    else
        coinSum.copper, coinSum.count = copper, 1
        coinSum.entry = ns.PushLog(ns.logs.loot, "-", nil, "Loot")
    end
    coinSum.at = now
    local pickups = coinSum.count > 1 and (" " .. ns.ColorText("(" .. coinSum.count .. " pickups)", ns.COLORS.lootType)) or ""
    coinSum.entry.line = ns.ColorText("[Loot]", ns.COLORS.lootTag) .. " " .. ns.ColorText("You picked up ", ns.COLORS.lootType)
        .. FormatCoin(coinSum.copper) .. pickups
    -- Keep it at the end of the timeline order
    ns.logSeq = ns.logSeq + 1
    coinSum.entry.seq = ns.logSeq
end

local function HandleLootMessage(rawMsg, rawAuthor, isMoney)
    local safeMsg = ns.SafeStr(rawMsg)
    if not safeMsg or safeMsg == "" then return end

    local cleanPlain = ns.CleanText(safeMsg) or ""
    -- 0.7.1: Forever names have two words ("Barnabas Vonhausen won: ..."),
    -- so the name is everything before the verb, never one word
    local kind, named = ns.LootLineKind(cleanPlain)
    local looter = named or ns.StripRealm(rawAuthor)
    if not looter or looter == "" then
        looter = ns.GetUnitFullName("player")
            or ns.StripRealm(UnitName("player"))
            or "Player"
    end

    local ok, coloredLine, items = pcall(BuildLootLine, safeMsg)
    if not ok or not coloredLine or coloredLine == "" then
        coloredLine = ns.ColorText(cleanPlain, ns.COLORS.lootType)
        items = {}
    end

    -- Copy log: green and better items, your own coin (summed), and no roll spam
    local keep = #(items or {}) == 0 -- currency and other non-item lines stay
    for _, item in ipairs(items or {}) do
        if item.quality == nil or item.quality >= 2 then keep = true end
    end
    if isMoney then
        AddCoinPickup(safeMsg)
        ns.RecordAdventureCoin(ParseCopper(safeMsg))
    elseif keep and not IsRollSpam(cleanPlain) then
        local line = ns.ColorText("[Loot]", ns.COLORS.lootTag) .. " " .. coloredLine
        ns.PushLog(ns.logs.loot, line, looter, "Loot")
    end

    -- Runs: green and better (also in the Notable Loot header) and quest
    -- items, each with where it came from
    if not isMoney and ns.NoteRollChoice then ns.NoteRollChoice(cleanPlain) end
    if isMoney or not ns.RecordAdventureLoot or IsRollSpam(cleanPlain) then return end
    -- 0.7.1: only a line that says who GOT the item is a drop. A won roll
    -- only marks the winner; any other loot line is chatter (debug log).
    if kind == "won" then
        for _, item in ipairs(items or {}) do ns.NoteRollWinner(item.plain, looter) end
        return
    elseif kind ~= "got" then
        if #(items or {}) > 0 then ns.NoteSkippedLoot(cleanPlain) end
        return
    end
    local selfName = ns.StripRealm(UnitName("player"))
    local isSelf = (ns.StripRealm(looter) == selfName) or cleanPlain:find("^You ") ~= nil
    local source = ns.ClassifyLootSource(cleanPlain, isSelf) or nil
    for _, item in ipairs(items or {}) do
        local facts
        if ns.TakeRollWinner(item.plain, (not named) and nil or looter) then
            -- (1.1.0: you needed it too, and lost the roll)
            if named and not isSelf and ns.SelfNeeded(item.plain, looter) then facts = { contested = true } end
            source = ns.RollSource(item.plain, (not named) and nil or looter)
        end
        if item.quality and item.quality >= 2 then
            ns.RecordAdventureLoot(item.colored, item.plain, looter, source, true, item.link, facts)
        elseif ns.IsQuestItem(item.link) then
            ns.RecordAdventureLoot(item.colored, item.plain, looter, source and ("quest item, " .. source) or "quest item", false, item.link)
        end
    end
end

ns.On({ "CHAT_MSG_LOOT", "CHAT_MSG_MONEY" }, function(event, msg, author)
    HandleLootMessage(msg, author, event == "CHAT_MSG_MONEY")
end)
