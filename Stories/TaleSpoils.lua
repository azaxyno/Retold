local _, ns = ...

-- =========================================================
-- The short tale, the spoils (1.1.0, from TaleBuild.lua): which finds
-- of a run get the four places and which are "and three more", the
-- title of a find and the head above them (1.1.0, Ledger v2: the
-- handwritten slogan under the best find is gone; its line says a fact,
-- Tale.HeroFact).
-- =========================================================
local Tale = ns.tale
local Count, First = Tale.Count, Tale.First

-- The spoils: at most `most` items, the finest first: { name, link, q, who, icon }
Tale.SPOILS_LIST = 12
-- (the author 5 Dec) Which finds get the four places: the best of the run,
-- whoever got them. One small table of weights, to tune later: rarity
-- first, then a weapon before armour before the rest, a boss's drop and
-- a find worn at once a little higher. Greens only when nothing better
-- fell. Returns the four, then the rest.
Tale.FIND_WEIGHT = {
    rarity = 100,                         -- per step of rarity
    mine = 25,                            -- (the author) the book's own author's find
    class = { [2] = 30, [4] = 20 },       -- item class: weapon, armour (else 0)
    boss = 10,                            -- dropped by a boss ("from ...")
    worn = 5,                             -- put on at once
    level = 0.5,                          -- per item level, when the game knows it
}
local function ItemClass(it)
    local cls = tonumber(it.cls)
    if not cls and it.id and C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, _, _, c = pcall(C_Item.GetItemInfoInstant, it.id)
        cls = ok and ns.SafeNum(c) or nil
    end
    return cls
end
function Tale.FindScore(it, q, mine)
    local W = Tale.FIND_WEIGHT
    local score = (tonumber(q) or 1) * W.rarity + (W.class[ItemClass(it) or -1] or 0) + (mine and W.mine or 0)
    if type(it.source) == "string" and it.source ~= "" then score = score + W.boss end
    if it.worn then score = score + W.worn end
    local lv = C_Item and C_Item.GetDetailedItemLevelInfo and (it.link or it.id)
        and select(2, pcall(C_Item.GetDetailedItemLevelInfo, it.link or it.id))
    lv = ns.SafeNum(lv)
    if type(lv) == "number" and lv > 0 and lv < 1000 then score = score + lv * W.level end
    return score
end
-- The title of a find. The recorded plain name first (it is saved with the
-- item), then the link's own name, then the game's name for the id when it
-- has it cached; never empty, so an icon is never drawn with no title
function Tale.ItemTitle(look, raw)
    local function Clear(n)
        -- (the two-page overhaul: the game's newer colour mark "|cnIQ3:" and
        -- any other code left in a saved name drew as an empty title beside
        -- a letter "C"; a title is letters only, with no code in it)
        n = tostring(n or ""):gsub("||", "|"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
        n = n:gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|", "")
        n = n:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^%[(.-)%]$", "%1"):gsub("^%s+", ""):gsub("%s+$", "")
        return n ~= "" and n ~= "?" and n or nil
    end
    raw = type(raw) == "table" and raw or {}
    local name = Clear(look and look.name) or Clear(raw.plain) or Clear(raw.name) or Clear(ns.ItemName(raw.link))
        or Clear(ns.ItemName(raw.colored))
    if not name and look and look.id and C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, look.id)
        name = ok and Clear(ns.SafeStr(n)) or nil
    end
    return name or "A find from the road"
end
-- (phase 5) A find worth a place on Page 2, or one of the day's small
-- things. Kept: gear, weapons and recipes from uncommon up, anything
-- rare or better that is not a thing to use up, a find put on at once,
-- and what a lord of the place dropped (a head, a trophy). Left out:
-- grey and white things, things gathered for an errand, and the
-- stones, cloth, food and scrolls of an ordinary day. An older book
-- whose finds carry no kind is judged by rarity alone, as before.
Tale.FIND_KEEP = { [2] = true, [4] = true, [9] = true }                         -- weapon, armour, recipe
Tale.FIND_SMALL = { [0] = true, [5] = true, [7] = true, [12] = true, [15] = true } -- to use up, reagent, trade goods, errand thing, odds and ends
Tale.FIND_EPIC = 4
function Tale.Notable(it, q)
    q = tonumber(q) or 1
    if it.worn then return true end
    local cls = ItemClass(it)
    local lord = type(it.source) == "string" and it.source:find("^from ") ~= nil
    if q < 2 then return lord and cls == 12 end
    if cls == nil then return true end
    if Tale.FIND_KEEP[cls] then return true end
    if Tale.FIND_SMALL[cls] then return q >= Tale.FIND_EPIC or (lord and cls == 12) end
    return q >= 3
end
-- ---------------------------------------------------------
-- (10 Dec) The third line under the best find is one vault: receipts of
-- what really happened to it (Tale.HeroFact, TaleReckoning.lua), and when
-- none applies a keepsake pool seeded by the book: a handwritten line for
-- the time of day, the item's own kind, or (a bound item its finder cannot
-- use) a word for that. ASCII only.
-- ---------------------------------------------------------
Tale.FIND_WORDS = {
    any = { "The pick of the haul" },
    night = { "The find of the night", "The night's best prize", "What the dark gave up" },
    morning = { "The morning's best find" },
    day = { "The day's best prize" },
    evening = { "The evening's prize" },
}
-- the lines that suit the hour the run began, then those for any hour
function Tale.FindPool(st)
    local h = tonumber(tostring(type(st) == "table" and st.startDate or ""):match("%s(%d+):%d+"))
    local part = h and (((h >= 20 or h < 5) and "night") or (h < 12 and "morning") or (h < 17 and "day") or "evening") or nil
    local pool = {}
    for _, w in ipairs(Tale.FIND_WORDS.any) do pool[#pool + 1] = w end
    for _, w in ipairs(part and Tale.FIND_WORDS[part] or {}) do pool[#pool + 1] = w end
    return pool
end
-- one of them, the same every time for the same book
function Tale.Seeded(pool, seed)
    if type(pool) ~= "table" or #pool == 0 then return nil end
    local n = 0
    for c in tostring(seed or ""):gmatch(".") do n = (n * 31 + c:byte()) % 100003 end
    return pool[(n % #pool) + 1]
end
function Tale.FindWords(st) return Tale.Seeded(Tale.FindPool(st), type(st) == "table" and (st.id or st.title) or nil) end

-- Who can wear or wield what, in the classic game: class token -> "classID:subClassID".
-- Armor is class 4 (0 rings, necks and cloaks, 1 cloth, 2 leather, 3 mail, 4 plate, 6 shields);
-- weapons class 2 (0 1h axe, 1 2h axe, 2 bow, 3 gun, 4 1h mace, 5 2h mace, 6 polearm, 7 1h sword,
-- 8 2h sword, 10 staff, 13 fist, 15 dagger, 16 thrown, 17 spear, 18 crossbow, 19 wand).
local function Set(armor, weapons)
    local t = { ["4:0"] = true }
    for _, a in ipairs(armor) do t["4:" .. a] = true end
    for _, w in ipairs(weapons) do t["2:" .. w] = true end
    return t
end
Tale.CLASS_CAN_USE = {
    WARRIOR = Set({ 1, 2, 3, 4, 6 }, { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 17, 18 }),
    PALADIN = Set({ 1, 2, 3, 4, 6 }, { 0, 1, 4, 5, 6, 7, 8 }),
    HUNTER = Set({ 1, 2, 3 }, { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 17, 18 }),
    ROGUE = Set({ 1, 2 }, { 0, 2, 3, 4, 7, 13, 15, 16, 18 }),
    PRIEST = Set({ 1 }, { 4, 10, 15, 19 }),
    SHAMAN = Set({ 1, 2, 3, 6 }, { 0, 1, 4, 5, 10, 13, 15 }),
    MAGE = Set({ 1 }, { 7, 10, 15, 19 }),
    WARLOCK = Set({ 1 }, { 7, 10, 15, 19 }),
    DRUID = Set({ 1, 2 }, { 4, 5, 6, 10, 13, 15 }),
}
-- true when the class can use the item, or when this is not about wearing it
-- (a recipe, a trophy) or the class or the kind is not known
function Tale.CanUse(class, classID, subClassID)
    local list = Tale.CLASS_CAN_USE[tostring(class or "")]
    if not list or (classID ~= 2 and classID ~= 4) or subClassID == nil then return true end
    return list[classID .. ":" .. subClassID] == true
end
-- the class and level of whoever got a find, and what the last lord dropped, set on
-- each find the page may show (Tale.HeroFact reads them)
function Tale.SpoilFacts(st, spoils, fights)
    local final
    for _, f in ipairs(fights or {}) do if f.outcome == "final" then final = f.name end end
    local who = {}
    local function First(name) return (ns.StripRealm(tostring(name or "")):match("^(%S+)")) or "" end
    for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
        if type(p) == "table" and p.name then who[First(p.name)] = p end
    end
    local me = (st.owner or st.char) and First(st.owner or st.char) or nil
    local pool = Tale.FindPool(st)
    for _, it in ipairs(spoils or {}) do
        local src = tostring(it.source or ""):gsub("^[Ff]rom ", "")
        it.final = final ~= nil and src == final or nil
        local p = it.who and who[it.who]
        it.lvl = p and tonumber(p.level) or nil
        it.gear = (it.who == me and type(st.gear) == "table" and st.gear) or (p and type(p.gear) == "table" and p.gear) or nil
        local token = p and (p.classFile or (ns.ClassToken and ns.ClassToken(p.class))) or nil
        it.class = type(token) == "string" and token:upper() or nil
        it.words, it.seed = pool, tostring(st.id or st.title or "")
    end
end

function Tale.Spoils(st, most)
    most = most or 4
    local list, seen, best = {}, {}, 0
    local me = ns.StripRealm(tostring(st.owner or st.char or (ns.PlayerName and ns.PlayerName()) or ""))
    for i, it in ipairs(type(st.keyLoot) == "table" and st.keyLoot or {}) do
        local look = type(it) == "table" and it.plain and not seen[(it.looter or "") .. "|" .. it.plain] and ns.ItemLook(it)
        if look and Tale.Notable(it, look.q) then
            seen[(it.looter or "") .. "|" .. it.plain] = true
            local q = look.q or 1
            local looter = ns.StripRealm(it.looter or "")
            local mine = looter ~= "" and (looter == me or First(looter) == First(me))
            list[#list + 1] = { name = Tale.ItemTitle(look, it), link = look.link, q = q, who = looter ~= "" and First(looter) or nil,
                icon = look.icon, id = look.id, waiting = look.waiting, score = Tale.FindScore(it, q, mine), at = i,
                source = type(it.source) == "string" and it.source or nil, worn = it.worn and true or nil, mine = mine or nil,
                -- (1.1.0: you needed it too and lost the roll to them; shown
                -- only while Loot sources is on)
                contested = (it.contested and not mine and ns.LogOn and ns.LogOn("lootSource")) and true or nil }
            if q > best then best = q end
        end
    end
    if best >= 3 then
        for i = #list, 1, -1 do if list[i].q < 3 then table.remove(list, i) end end
    end
    table.sort(list, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.at < b.at
    end)
    local top, rest = {}, {}
    for i, it in ipairs(list) do
        if i <= most then top[#top + 1] = it else rest[#rest + 1] = it end
    end
    return top, #rest, rest
end
-- "and three more" (words up to twenty)
function Tale.More(n)
    n = tonumber(n) or 0
    if n <= 0 then return "" end
    return n > Tale.COUNT_MAX and "and many more finds" or ("and " .. Count(n) .. " more " .. (n == 1 and "find" or "finds"))
end

-- "Spoils of the Deadmines", "Spoils of Durotar", "Spoils of the road"
Tale.THE_PLACES = { ["deadmines"] = true, ["stockade"] = true, ["wailing caverns"] = true, ["scarlet monastery"] = true,
    ["sunken temple"] = true, ["temple of atal'hakkar"] = true, ["hall of thanes"] = true, ["drowned city"] = true, ["barrow deeps"] = true }
function Tale.SpoilsHead(st)
    local deep = st.kind == "dungeon" or st.kind == "raid"
    local place = deep and (st.instanceName or st.zone) or st.zone or st.instanceName
    if not place or place == "" then return "Spoils of the road" end
    -- (1.1.0: "the" only where the place's own name has it, or is said
    -- with it: "Spoils of the Deadmines", "Spoils of Blackfathom Deeps")
    local bare = place:gsub("^[Tt]he ", "")
    if place ~= bare or (deep and Tale.THE_PLACES[bare:lower()]) then return "Spoils of the " .. bare end
    return "Spoils of " .. place
end

-- (moved from TaleReckoning.lua, 1.1.0: the hero find belongs with the spoils)
local Trim = Tale.Trim
-- ---------------------------------------------------------
-- The hero find: its factual third line, or none
-- ---------------------------------------------------------
Tale.RARITY = { [0] = "Poor", [1] = "Common", [2] = "Uncommon", [3] = "Rare", [4] = "Epic", [5] = "Legendary" }
Tale.UPGRADE_ILVL = 5
-- the inventory slots an item of each kind goes into
Tale.EQUIP_SLOTS = { INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 },
    INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 } }
-- how much better than what the winner wore in that place (nil: not known)
local function Upgrade(info, gear)
    local slots = info and info.equipLoc and Tale.EQUIP_SLOTS[info.equipLoc]
    if not (slots and tonumber(info.ilvl) and type(gear) == "table" and ns.ItemInfo) then return nil end
    local worst
    for _, slot in ipairs(slots) do
        local have
        for _, g in ipairs(gear) do if type(g) == "table" and g.slot == slot then have = g end end
        local hi = have and have.link and ns.ItemInfo(have.link)
        local lv = hi and tonumber(hi.ilvl)
        if not have then lv = 0 end
        if lv and (not worst or lv < worst) then worst = lv end
    end
    return worst and (info.ilvl - worst) or nil
end
-- The hero find's third line (the author 10 Dec): first the receipts, the first that
-- holds: the set; worn at once; the Need roll; for a class that can use it, a
-- level still to reach or a big step up; bind on equip or a pattern. Else a
-- keepsake chosen the same every time for the same book (Tale.Seeded): a
-- handwritten line for the hour, the item's kind, and for a bound item its
-- finder cannot use, a word for that. it carries mine, final, lvl, gear, class,
-- words and seed, put there by Tale.SpoilFacts; the item's own facts are read
-- from the game now.
function Tale.HeroFact(it)
    if type(it) ~= "table" then return nil end
    local sp = it.setProgress
    if type(sp) == "table" and sp.whole then return "Completed the set" end
    if type(sp) == "table" and tonumber(sp.count) and tonumber(sp.total) then return sp.count .. " of " .. sp.total .. " of the set" end
    if it.worn then return "Equipped right away" end
    local src = tostring(it.source or "")
    if it.mine and src:find("Need roll", 1, true) then
        local other = src:match("; ([^,;]-) chose Need")
        return "Won Need roll" .. (other and (" (beat " .. First(other) .. ")") or "")
    end
    if it.contested then return "You rolled Need too" end
    local info = ns.ItemInfo and it.link and ns.ItemInfo(it.link) or nil
    local usable = Tale.CanUse(it.class, info and info.classID, info and info.subClassID)
    if info and usable then
        if tonumber(info.minLevel) and tonumber(it.lvl) and info.minLevel > it.lvl then
            return "Requires Lv " .. info.minLevel .. " (saving for later)"
        end
        local up = Upgrade(info, it.gear)
        if up and up >= Tale.UPGRADE_ILVL then return "+" .. up .. " ilvl upgrade" end
    end
    local rarity = Tale.RARITY[tonumber(it.q) or -1]
    local sub = info and info.subType and info.subType ~= "" and info.subType or nil
    if info and info.classID == 9 and sub then return sub .. " pattern" end
    if info and info.bindType == 2 then return "Bind on Equip" .. ((rarity or sub) and (" - " .. Trim((rarity or "") .. " " .. (sub or ""))) or "") end
    -- the keepsake pool
    local pool = {}
    for _, w in ipairs(type(it.words) == "table" and it.words or {}) do pool[#pool + 1] = w end
    local base = Trim((rarity or "") .. " " .. (sub or ""))
    if base ~= "" then pool[#pool + 1] = base .. (it.final and " - Final boss" or "") end
    if info and not usable and info.bindType == 1 then
        local class = it.class and (it.class:sub(1, 1) .. it.class:sub(2):lower()) or nil
        pool[#pool + 1] = "A trophy for the pack"
        if class then pool[#pool + 1] = "Not for a " .. class .. ", still the best drop" end
    end
    if #pool == 0 then return (it.final and "A find from the last lord" or "A find") end
    return Tale.Seeded(pool, it.seed)
end
function Tale.HeroFrom(it)
    if type(it) ~= "table" then return nil end
    local src = tostring(it.source or ""):gsub("^[Ff]rom ", "")
    -- (a roll is the third line's: "won on a Need roll; Bob chose Need")
    if src:find("roll", 1, true) then src = "" end
    local bits = {}
    if it.who then bits[#bits + 1] = it.who end
    if src ~= "" then bits[#bits + 1] = src end
    return #bits > 0 and table.concat(bits, " - ") or nil
end


-- ---------------------------------------------------------
-- Page 2's run highlight "Epic / Trophy Drop" (1.1.0, the endgame pool):
-- an epic or better (or a find marked iconic) that the set stats did not
-- already tell. c: the ledger's reading (spoils and rest are already the
-- party's or, on a raid night, yours and the inner circle's).
-- ---------------------------------------------------------
Tale.AddHighlight({ key = "epic_drop", label = "Epic Drop", icon = "ink-loot.png", fn = function(c)
    local list = {}
    for _, src in ipairs({ c.spoils or {}, c.rest or {} }) do
        for _, it in ipairs(src) do
            if ((tonumber(it.q) or 0) >= 4 or it.iconic) and not (type(it.setProgress) == "table" and tonumber(it.setProgress.count)) then
                list[#list + 1] = it
            end
        end
    end
    if #list == 0 then return nil end
    local function Ink(it)
        local hex = ns.QUALITY_HEX and ns.QUALITY_HEX[tonumber(it.q) or 4]
        local name = tostring(it.name or "A find")
        return hex and ("|cff" .. hex .. name .. "|r") or name
    end
    local lines = {}
    for i, it in ipairs(list) do
        if i > 5 then break end
        local from = tostring(it.source or ""):gsub("^[Ff]rom ", "")
        if from:find("roll", 1, true) then from = "" end
        local bits = { Ink(it) }
        if it.who then bits[#bits + 1] = it.who end
        if from ~= "" then bits[#bits + 1] = from end
        local line = table.concat(bits, " - ")
        if it.contested then line = line .. " (you rolled Need too)"
        elseif it.mine and tostring(it.source or ""):find("Need roll", 1, true) then line = line .. " (won on Need)" end
        lines[#lines + 1] = line
    end
    return { name = Ink(list[1]), num = #list > 1 and ("+" .. (#list - 1)) or nil, lines = lines, label = (tonumber(list[1].q) or 0) >= 4 and "Epic Drop" or "Trophy Drop" }
end })
