local _, ns = ...

-- =========================================================
-- The short tale, the spoils (1.0.4, from TaleBuild.lua): which finds
-- of a run get the four places and which are "and three more", the
-- title of a find, the handwritten words under the best one and the
-- head above them.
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
        n = tostring(n or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
        n = n:gsub("^%[(.-)%]$", "%1"):gsub("^%s+", ""):gsub("%s+$", "")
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
function Tale.Spoils(st, most)
    most = most or 4
    local list, seen, best = {}, {}, 0
    local me = ns.StripRealm(tostring(st.owner or st.char or (ns.PlayerName and ns.PlayerName()) or ""))
    for i, it in ipairs(type(st.keyLoot) == "table" and st.keyLoot or {}) do
        local look = type(it) == "table" and it.plain and not seen[(it.looter or "") .. "|" .. it.plain] and ns.ItemLook(it)
        if look then
            seen[(it.looter or "") .. "|" .. it.plain] = true
            local q = look.q or 1
            local looter = ns.StripRealm(it.looter or "")
            local mine = looter ~= "" and (looter == me or First(looter) == First(me))
            list[#list + 1] = { name = Tale.ItemTitle(look, it), link = look.link, q = q, who = looter ~= "" and First(looter) or nil,
                icon = look.icon, id = look.id, waiting = look.waiting, score = Tale.FindScore(it, q, mine), at = i,
                source = type(it.source) == "string" and it.source or nil }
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

-- (the author 5 Dec) The handwritten words under the best find: one of about
-- twenty, fitting the time of day the run began (it was not always night)
Tale.FIND_WORDS = {
    any = { "the best of the spoils", "the pick of the haul", "a prize worth the road", "the one they will remember",
        "the treasure of the tale", "what made the trip worth it", "the brightest thing they carried home",
        "a prize worth the bruises", "the jewel of the spoils", "worth every step" },
    night = { "the find of the night", "the night's best prize", "what the dark gave up" },
    morning = { "the morning's best find", "an early prize" },
    day = { "the find of the day", "the day's best prize" },
    evening = { "the find of the evening", "the evening's prize", "what the dusk gave up" },
}
function Tale.FindWords(st)
    local h = tonumber(tostring(st.startDate or ""):match("%s(%d+):%d+"))
    local part = h and (((h >= 20 or h < 5) and "night") or (h < 12 and "morning") or (h < 17 and "day") or "evening") or nil
    local pool = {}
    for _, w in ipairs(Tale.FIND_WORDS.any) do pool[#pool + 1] = w end
    for _, w in ipairs(part and Tale.FIND_WORDS[part] or {}) do pool[#pool + 1] = w end
    local seed, n = tostring(st.id or st.title or ""), 0
    for c in seed:gmatch(".") do n = (n * 31 + c:byte()) % 100003 end
    return pool[(n % #pool) + 1]
end

-- "Spoils of the Deadmines", "Spoils of Durotar", "Spoils of the road"
function Tale.SpoilsHead(st)
    local deep = st.kind == "dungeon" or st.kind == "raid"
    local place = deep and (st.instanceName or st.zone) or st.zone or st.instanceName
    if not place or place == "" then return "Spoils of the road" end
    if deep then return "Spoils of the " .. (place:gsub("^[Tt]he ", "")) end
    return "Spoils of " .. place
end
