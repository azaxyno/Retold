local ADDON_NAME, ns = ...

-- =========================================================
-- Boss icons in the Story reader: a skull, gold dragon or silver dragon
-- before every recorded boss name (from the classification read at engage).
-- Old stories also get the old orange boss color turned crimson.
-- =========================================================
local BOSS_ICON_TEX = {
    skull = "|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:14:14:0:-1|t",
    elite = "|TInterface\\Tooltips\\EliteNameplateIcon:14:14:0:-1|t",
    rare = "|TInterface\\Tooltips\\EliteNameplateIcon:14:14:0:-1:64:64:0:64:0:64:200:200:215|t",
}
local BOSS_ICON_ATLAS = { elite = "nameplates-icon-elite-gold", rare = "nameplates-icon-elite-silver" }

local function BossIcon(kind)
    local atlas = BOSS_ICON_ATLAS[kind]
    if atlas and C_Texture and C_Texture.GetAtlasInfo then
        local ok, info = pcall(C_Texture.GetAtlasInfo, atlas)
        if ok and info then return "|A:" .. atlas .. ":14:14:0:-1|a" end
    end
    return BOSS_ICON_TEX[kind] or BOSS_ICON_TEX.skull
end
ns.BossIcon = BossIcon

-- =========================================================
-- 0.6.4: items in stories. Every item the run looted or that you wore
-- shows in the reader with its icon and its quality color (gray, white,
-- green, blue, purple, orange), found by its name, so an item never looks
-- like a name or a place. The AI only has to write the name as the log
-- does.
-- =========================================================
-- (the colours themselves: ns.QUALITY_HEX in Core/Game.lua)

-- { name = { q, icon, cls, sub } } for a run or story
function ns.RunItems(adv)
    local items = {}
    if type(adv) ~= "table" then return items end
    local function Add(name, e)
        name = type(name) == "string" and name:gsub("%s*[xX]%d+$", ""):match("^%s*(.-)%s*$") or nil
        if not name or #name < 4 or type(e) ~= "table" then return end
        local link = e.colored or e.link
        local q = tonumber(e.q)
        if not q and type(link) == "string" then q = ns.ItemQuality(link) end
        -- runs from before 0.6.4 kept only the link: ask the game for the rest
        local icon, cls, sub = e.icon, tonumber(e.cls), tonumber(e.sub)
        local id = tonumber(e.id) or (type(link) == "string" and tonumber(link:match("item:(%d+)")))
            or (type(e.link) == "string" and tonumber(e.link:match("item:(%d+)"))) or nil
        if not icon and type(link) == "string" then
            local d = ns.ItemDetails(link)
            if d then icon, cls, sub = d.icon, d.cls, d.sub end
        end
        if not items[name] or (q or 0) > (items[name].q or 0) then
            items[name] = { q = q, icon = icon, cls = cls, sub = sub, id = id or (items[name] and items[name].id) }
        end
    end
    for _, e in ipairs(type(adv.keyLoot) == "table" and adv.keyLoot or {}) do Add(e.plain, e) end
    for _, g in ipairs(type(adv.gear) == "table" and adv.gear or {}) do Add(g.name, g) end
    return items
end

-- 0.6.4: what one member of a story wore and won, for the scene's popup:
-- { worn = { item... }, won = { item... } }, item = { name, q, icon, from }.
-- Only your own gear is known (other players are never inspected); loot
-- is everyone's. A boss gives the loot that came from it.
-- 0.6.5: a loot entry that counts as won gear: green or better, a weapon
-- or armor (class 2 or 4; unknown class falls back to quality alone), and
-- looted or won, not crafted, bought, given or gathered
local NOT_WON = { "^crafted", "^quest", "^bought", "^mail", "^traded", "^gathered", "^received" }
function ns.IsWonGear(e)
    local link = e.colored or e.link
    local q = tonumber(e.q) or (type(link) == "string" and ns.ItemQuality(link)) or nil
    if not q or q < 2 then return false end
    local cls = tonumber(e.cls)
    if not cls and type(link) == "string" then
        local d = ns.ItemDetails(link)
        cls = d and tonumber(d.cls)
    end
    if cls and cls ~= 2 and cls ~= 4 then return false end
    local src = tostring(e.source or ""):lower()
    for _, pat in ipairs(NOT_WON) do
        if src:find(pat) then return false end
    end
    return true
end

function ns.MemberItems(st, name, isBoss)
    local res = { worn = {}, won = {} }
    if type(st) ~= "table" or type(name) ~= "string" then return res end
    local function Item(e, nm, from)
        local link = e.colored or e.link
        local d = (not e.icon and type(link) == "string") and ns.ItemDetails(link) or nil
        local q = tonumber(e.q) or (type(link) == "string" and ns.ItemQuality(link)) or nil
        return { name = nm, q = q, icon = e.icon or (d and d.icon), from = from }
    end
    local low, first = name:lower(), (name:match("^(%S+)") or ""):lower()
    local function Same(who)
        who = tostring(who or ""):lower()
        if who == "" then return false end
        return who == low or (not who:find("%s") and who == first) or (not low:find("%s") and (who:match("^(%S+)") or "") == low)
    end
    local worn = (not isBoss and st.char and Same(st.char)) and st.gear or nil
    -- 0.6.4: a party member's gear, from Record party gear
    if not isBoss and not worn then
        for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
            if type(p) == "table" and type(p.gear) == "table" and Same(p.name) then worn = p.gear break end
        end
    end
    for _, g in ipairs(type(worn) == "table" and worn or {}) do
        if type(g) == "table" and g.name then table.insert(res.worn, Item(g, g.name)) end
    end
    -- 0.6.5: only real wins (a won roll or loot that went to them),
    -- only gear (weapons and armor), green and better, each drop once
    local wonAt = {}
    for _, e in ipairs(type(st.keyLoot) == "table" and st.keyLoot or {}) do
        if type(e) == "table" and e.plain and ns.IsWonGear(e) then
            local src = tostring(e.source or "")
            local key = tostring(e.looter or ""):lower() .. "|" .. tostring(e.plain):lower()
            local it
            if isBoss then
                if src:lower() == ("from " .. low) then it = Item(e, e.plain, e.looter) end
            elseif Same(e.looter) then
                it = Item(e, e.plain, src ~= "" and src or nil)
            end
            if it then
                local had = wonAt[key]
                if not had then
                    table.insert(res.won, it)
                    wonAt[key] = it
                elseif src == "won roll" and not isBoss then
                    had.from = src
                end
            end
        end
    end
    return res
end

local function Escape(s) return (s:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")) end

-- 0.7.1: the AI writes items as [item: Exact Name = its own words].
-- The book shows the item's icon, then the AI's words in the item's
-- rarity color (hover shows the real item). A name the run does not know
-- keeps only the words.
-- 0.8.1: one icon as tall as the type (size 0), no separate frame pieces:
-- the old frame halves broke apart at a line's end and made the line
-- taller. Icon and words are one link, so either one shows the item.
local function ItemIconLook(it, name, words)
    if not it then return nil end
    local hex = ns.QUALITY_HEX[it.q or 1] or "ffffff"
    local path = it.icon
    if type(path) ~= "number" and not (type(path) == "string" and path ~= "") then
        path = "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    -- (the icon's own border trimmed off: 5 to 59 of 64)
    local icon = "|T" .. tostring(path) .. ":0:0:0:0:64:64:5:59:5:59|t"
    local id = tonumber(it.id) or 0
    return "|Hrpcitem:" .. id .. ":" .. (tostring(name):gsub("[|:%s]", "_")) .. "|h"
        .. icon .. " |cff" .. hex .. tostring(words or name) .. "|r|h"
end

function ns.ItemMarkers(text, items)
    return (text:gsub("%[[Ii]tem:%s*([^%]=]-)%s*=%s*([^%]]-)%s*%]", function(name, words)
        name = ns.StripColors(name):gsub("^%[", ""):gsub("%]$", "")
        local it = items[name] or items["[" .. name .. "]"]
        if not it then
            local low = name:lower()
            for n, v in pairs(items) do
                local bare = n:lower():gsub("^%[", ""):gsub("%]$", "")
                if bare == low then it = v break end
            end
        end
        return ItemIconLook(it, name, words) or words
    end))
end

-- 1.0: the AI and the built-in writer wrap a level-up beat as
-- [level: Exact Name 20 = its own words]. The words are what a reader
-- sees; the name and number are facts for the level card. A mark never
-- shows raw: ns.LevelMarkLook shows the words alone (reading by the fire,
-- the closing lines), and the book passes its own look (the ember ink,
-- the star and the card under the mouse: UI_LevelCard.lua).
ns.LEVEL_MARK = "%[[Ll]evel:%s*([^%]=]-)%s*(%d*)%s*=%s*([^%]]-)%s*%]"
function ns.LevelMarkLook(name, level, words) return words end
-- 1.0.2: an item mark shown as its own words alone (reading by the fire)
function ns.StripItemMarks(text)
    if type(text) ~= "string" then return text end
    return (text:gsub("%[[Ii]tem:%s*[^%]=]-%s*=%s*([^%]]-)%s*%]", "%1"))
end

function ns.LevelMarkers(text, look)
    if type(text) ~= "string" then return text end
    look = look or ns.LevelMarkLook
    return (text:gsub(ns.LEVEL_MARK, function(name, level, words)
        return look(name, tonumber(level), words) or words
    end))
end

-- levelLook (optional): how the book shows a level mark
function ns.DecorateStoryItems(text, adv, levelLook)
    if type(text) ~= "string" or text == "" then return text end
    local items = ns.RunItems(adv)
    -- the markers first, so their words are never re-matched as names below
    local marks = {}
    text = text:gsub(ns.LEVEL_MARK, function(name, level, words)
        local look = levelLook or ns.LevelMarkLook
        table.insert(marks, look(name, tonumber(level), words) or words)
        return "\003" .. #marks .. "\004"
    end)
    text = text:gsub("%[[Ii]tem:[^%]=]-=[^%]]-%]", function(m)
        table.insert(marks, ns.ItemMarkers(m, items))
        return "\003" .. #marks .. "\004"
    end)
    text = ns.DecorateStoryNames(text, items)
    return (text:gsub("\003(%d+)\004", function(i) return marks[tonumber(i)] end))
end

function ns.DecorateStoryNames(text, items)
    local names = {}
    for n in pairs(items) do table.insert(names, n) end
    if #names == 0 then return text end
    table.sort(names, function(a, b) return #a > #b end)
    local looks = {}
    -- Longest names first, through placeholders, so "Crossbow" never
    -- re-matches inside "Barbaric Crossbow"
    for idx, name in ipairs(names) do
        local it = items[name]
        -- 0.8.1: the icon, then the name in its rarity color
        looks[idx] = ItemIconLook(it, name, name)
        local pat, mark = Escape(name), "\001" .. idx .. "\002"
        -- a name in its own color span: the span becomes the item's look
        text = text:gsub("|c%x%x%x%x%x%x%x%x" .. pat .. "|r", mark)
        text = text:gsub("%f[%w]" .. pat .. "%f[^%w]", mark)
    end
    return (text:gsub("\001(%d+)\002", function(i) return looks[tonumber(i)] end))
end

-- Boss name -> "skull" / "elite" / "rare" for a run
function ns.GetRunBossKinds(adv)
    local kinds = {}
    if not adv then return kinds end
    for _, b in ipairs(adv.bossKills or {}) do kinds[b] = "skull" end
    for name, info in pairs(adv.bossInfo or {}) do
        if type(info) == "table" then kinds[name] = info.kind or "skull" end
    end
    return kinds
end

local function EscapePattern(s)
    return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

function ns.DecorateStoryBosses(text, adv)
    if not text or text == "" then return text end
    text = text:gsub("|c[fF][fF][fF][fF]8000", "|cff" .. ns.COLORS.boss)
    local kinds = ns.GetRunBossKinds(adv)
    local names = {}
    for name in pairs(kinds) do
        if #name >= 3 then table.insert(names, name) end
    end
    if #names == 0 then return text end
    table.sort(names, function(a, b) return #a > #b end)

    local icons = {}
    local function DecoratePlain(seg)
        -- Longest names first, through placeholders, so "Arugal" never
        -- re-matches inside "Arugal's Voidwalker"
        for idx, name in ipairs(names) do
            seg = seg:gsub("([^%s]?)%f[%w]" .. EscapePattern(name) .. "%f[^%w]", function(before)
                icons[idx] = icons[idx] or (BossIcon(kinds[name]) .. " " .. name)
                local pad = (before ~= "" and not before:match("%s")) and " " or ""
                return before .. pad .. "\001" .. idx .. "\002"
            end)
        end
        return (seg:gsub("\001(%d+)\002", function(i) return icons[tonumber(i)] end))
    end

    -- Walk the text, decorating only the plain parts between escape codes
    local out, i, n, segStart = {}, 1, #text, 1
    while i <= n do
        local j
        if text:byte(i) == 124 then -- "|"
            local nx = text:sub(i + 1, i + 1)
            if nx == "c" and text:sub(i + 2, i + 9):match("^%x%x%x%x%x%x%x%x$") then
                j = i + 9
            elseif nx == "r" then
                j = i + 1
            elseif nx == "T" or nx == "A" or nx == "H" then
                local term = (nx == "T") and "|t" or ((nx == "A") and "|a" or "|h")
                local e = text:find(term, i + 2, true)
                j = e and (e + 1) or n
            end
        end
        if j then
            table.insert(out, DecoratePlain(text:sub(segStart, i - 1)))
            table.insert(out, text:sub(i, j))
            i = j + 1
            segStart = i
        else
            i = i + 1
        end
    end
    table.insert(out, DecoratePlain(text:sub(segStart)))
    return table.concat(out)
end

-- =========================================================
-- Auto-color on import (0.5.0): the AI often colors a name only the first
-- time. Retold colors every later plain mention of the names it can verify
-- from the run: party (class colors), pets, places (teal), foes and bosses
-- (crimson), NPCs (pale yellow) and items (their quality color). Only
-- plain prose is touched; text the AI already colored is left alone.
-- Options > Stories & Export can turn it off.
-- =========================================================
-- Bump when the coloring improves: stories colored by an older version
-- are colored again once when the Story Book shows them.
ns.AUTOCOLOR_VERSION = 3
local PROSE_HEX = { eceff1 = true, e0e0e0 = true, f5e6c8 = true, d7c4a3 = true }

-- 0.5.2: any light, nearly gray color counts as prose (the AI often wraps
-- whole paragraphs in white or cream), so names inside it get colored too.
-- Priest gray C0C0C0 and darker grays stay names.
local function IsProseHex(hex)
    if not hex then return true end
    if PROSE_HEX[hex] then return true end
    local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
    if not (r and g and b) then return false end
    local lo, hi = math.min(r, g, b), math.max(r, g, b)
    return lo >= 0xD0 and (hi - lo) <= 0x30
end

-- NPC names from a run's timeline: speakers, quest givers and quest text.
-- Cached on the story, so they survive deleting the recording.
local function StoryNpcNames(st)
    local run = ns.StoryRun(st)
    if run and type(run.fullTimeline) == "table" then
        local seen, list = {}, {}
        for _, line in ipairs(run.fullTimeline) do
            local plain = ns.StripColors(type(line) == "table" and (line.line or "") or tostring(line or ""))
            local npc = plain:match("%[NPC[^%]]*%]%s*([^:]+):") or plain:match("%[QUEST TEXT%]%s*([^:]+):")
                or plain:match("%[QUEST%] Accepted: .- from (.+)$") or plain:match("%[QUEST%] Completed: .- for (.+)$")
            if npc then
                npc = npc:match("^%s*(.-)%s*$")
                if npc ~= "" and npc ~= "Quest giver" and not seen[npc] then
                    seen[npc] = true
                    table.insert(list, npc)
                end
            end
        end
        st.npcNames = list
    end
    return type(st.npcNames) == "table" and st.npcNames or {}
end
local PET_HEX, PLACE_HEX, FOE_HEX, NPC_HEX = "80cbc4", "40e0d0", ns.COLORS.boss, "fff0a0"

local function StoryNameColors(st)
    local map = {}
    local function Put(name, hex, force)
        name = ns.SafeStr(name)
        if not name then return end
        name = name:match("^%s*(.-)%s*$")
        if #name < 3 or not hex then return end
        if force or not map[name] then map[name] = hex end
    end
    -- Places first, so a person or foe with the same name wins
    local function Place(where)
        where = ns.SafeStr(where)
        if not where then return end
        for piece in (where .. " - "):gmatch("(.-) %- ") do Put(piece, PLACE_HEX) end
    end
    Place(st.zone)
    Place(st.instanceName)
    for _, p in ipairs(st.places or {}) do Place(p) end
    for name in pairs(st.killCounts or {}) do Put(name, FOE_HEX, true) end
    for _, name in ipairs(st.kills or {}) do Put(name, FOE_HEX, true) end
    for _, name in ipairs(st.bossKills or {}) do Put(name, FOE_HEX, true) end
    for name, m in pairs(st.metCompanions or {}) do
        if type(m) == "table" and m.kind == "npc" then Put(name, NPC_HEX, true) end
    end
    for _, npc in ipairs(StoryNpcNames(st)) do Put(npc, NPC_HEX) end
    for _, item in ipairs(st.keyLoot or {}) do
        if type(item) == "table" and item.colored then
            local hex = item.colored:match("|c%x%x(%x%x%x%x%x%x)")
            local name = ns.StripColors(item.colored):gsub("|H.-|h", ""):gsub("|h", ""):match("%[(.-)%]") or item.plain
            if hex and name then Put(name, hex:lower(), true) end
        end
    end
    -- People last: they always win. First names too, when only one has it.
    local firstCount = {}
    for _, p in ipairs(st.participants or {}) do
        local first = ns.SplitFullName(p.name or "")
        if first ~= "" then firstCount[first] = (firstCount[first] or 0) + 1 end
    end
    for _, p in ipairs(st.participants or {}) do
        local hex = ns.CLASS_COLORS[ns.ClassToken(p.classFile) or ns.ClassToken(p.class) or ""]
        if hex then
            -- (0.8.1: without a realm, "Name-Realm" is never written in a story)
            local name = (tostring(p.name or ""):gsub("%-[^%s]*$", ""))
            Put(name, hex, true)
            local first = ns.SplitFullName(name)
            if first ~= "" and firstCount[first] == 1 then Put(first, hex, true) end
        end
        if p.pet then
            local petName = p.pet:match("^(.-)%s*%(") or p.pet
            Put(petName, PET_HEX, true)
            -- the species too ("her Crab"); capitalized only, so "crab meat" stays plain
            local species = p.pet:match("%(([^,%)]+)")
            if species and species:match("^%u") then Put(species, PET_HEX) end
        end
    end
    return map
end

function ns.AutoColorStory(text, st)
    if type(text) ~= "string" or text == "" or type(st) ~= "table" then return text end
    local map = StoryNameColors(st)
    -- 0.5.2: a name the AI colored once is colored everywhere, in that color
    for hex, inner in text:gmatch("|c%x%x(%x%x%x%x%x%x)([^|]-)|r") do
        hex = hex:lower()
        inner = inner:match("^%s*(.-)%s*$")
        if not IsProseHex(hex) and hex ~= "ffd100" and #inner >= 3 and #inner <= 40 and not inner:find("[%d:%.,!?\"]")
            and inner:match("^%u") and select(2, inner:gsub("%S+", "")) <= 4 and not map[inner] then
            map[inner] = hex
        end
    end
    -- A party member's first name followed by a surname ("Vessa Ashgrove")
    for _, p in ipairs(st.participants or {}) do
        local first = ns.SplitFullName(p.name or "")
        local hex = first ~= "" and map[first]
        if hex then
            for full in text:gmatch("%f[%w](" .. EscapePattern(first) .. " %u%l+)%f[^%w]") do
                if not map[full] then map[full] = hex end
            end
        end
    end
    local names = {}
    for name in pairs(map) do table.insert(names, name) end
    if #names == 0 then return text end
    table.sort(names, function(a, b) return #a > #b end)

    local function ColorPlain(seg, cur)
        if not IsProseHex(cur) then return seg end
        local held = {}
        for idx, name in ipairs(names) do
            seg = seg:gsub("%f[%w]" .. EscapePattern(name) .. "%f[^%w]", function()
                held[idx] = "|cff" .. map[name] .. name .. "|r" .. (cur and ("|cff" .. cur) or "")
                return "\001" .. idx .. "\002"
            end)
        end
        return (seg:gsub("\001(%d+)\002", function(i) return held[tonumber(i)] end))
    end

    local out, i, n, segStart, cur = {}, 1, #text, 1, nil
    while i <= n do
        local j, newCur, isColor
        if text:byte(i) == 124 then -- "|"
            local nx = text:sub(i + 1, i + 1)
            if nx == "c" and text:sub(i + 2, i + 9):match("^%x%x%x%x%x%x%x%x$") then
                j, newCur, isColor = i + 9, text:sub(i + 4, i + 9):lower(), true
            elseif nx == "r" then
                j, isColor = i + 1, true
            elseif nx == "T" or nx == "A" or nx == "H" then
                local term = (nx == "T") and "|t" or ((nx == "A") and "|a" or "|h")
                local e = text:find(term, i + 2, true)
                j = e and (e + 1) or n
                if nx == "H" then
                    -- a link: skip through its visible text and closing |h
                    local e2 = text:find("|h", (e or i) + 2, true)
                    j = e2 and (e2 + 1) or j
                end
            end
        end
        if j then
            table.insert(out, ColorPlain(text:sub(segStart, i - 1), cur))
            table.insert(out, text:sub(i, j))
            if isColor then cur = newCur end
            i = j + 1
            segStart = i
        else
            i = i + 1
        end
    end
    table.insert(out, ColorPlain(text:sub(segStart), cur))
    return table.concat(out)
end

-- =========================================================
-- 0.8.0: fewer colors on the page. Only people keep a color (their class
-- color), their pets keep theirs (0.8.1) and only bosses keep crimson.
-- Everything else a story colored (ordinary foes, places, NPCs, spells,
-- quotes, loot, deaths) is read as plain ink. Done when the page is drawn, so the stored story
-- is not changed and old stories get calmer too.
-- =========================================================
do
    local classHex
    local function IsClassHex(hex)
        if not classHex then
            classHex = {}
            for _, h in pairs(ns.CLASS_COLORS) do classHex[h:lower()] = true end
        end
        return classHex[hex] or false
    end
    -- the class colour a slightly different hex was meant to be (an AI
    -- often writes its own shade of one), or nil
    -- (the rarity colours poor to legendary are never a class colour)
    local RARITY_HEX = {}
    for q = 0, 5 do RARITY_HEX[ns.QUALITY_HEX[q]] = true end
    local function NearClassHex(hex)
        if IsClassHex(hex) then return hex end
        if RARITY_HEX[hex] then return nil end
        local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
        if not (r and g and b) then return nil end
        local best, bestD
        for h in pairs(classHex) do
            local d = math.abs(r - tonumber(h:sub(1, 2), 16)) + math.abs(g - tonumber(h:sub(3, 4), 16)) + math.abs(b - tonumber(h:sub(5, 6), 16))
            if d <= 36 and (not bestD or d < bestD) then best, bestD = h, d end
        end
        return best
    end
    local function Bare(s)
        s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h", ""):gsub("|h", "")
        return s:match("^%s*(.-)%s*$") or ""
    end
    -- a name, not a sentence or a quote
    local function IsName(inner)
        return inner ~= "" and #inner <= 40 and select(2, inner:gsub("%S+", "")) <= 4 and not inner:find("[%.!?\":;]")
    end
    function ns.CalmStoryColors(text, st)
        if type(text) ~= "string" or text == "" then return text end
        st = type(st) == "table" and st or {}
        local bosses, nBoss, foes = {}, 0, {}
        for name in pairs(ns.GetRunBossKinds(st)) do
            if #name >= 3 then bosses[name:lower()] = true; nBoss = nBoss + 1 end
        end
        for name in pairs(type(st.killCounts) == "table" and st.killCounts or {}) do foes[tostring(name):lower()] = true end
        for _, name in ipairs(type(st.kills) == "table" and st.kills or {}) do foes[tostring(name):lower()] = true end
        local function IsBoss(low)
            if bosses[low] then return true end
            for b in pairs(bosses) do
                if low:find(b, 1, true) then return true end
            end
            return false
        end
        -- part 7: everyone in the story's party keeps a colour, by full or
        -- first name: their class colour when the story knows their
        -- class, else the colour the writer gave them (older and shared
        -- stories, whose colours are not exactly the class colours)
        local party = {}
        local function Member(name, classHex)
            name = type(name) == "string" and (name:gsub("%-.*$", "")):match("^%s*(.-)%s*$") or ""
            if #name < 3 then return end
            local val = classHex and classHex:lower() or true
            for _, key in ipairs({ name, (ns.SplitFullName(name)) }) do
                key = tostring(key or ""):lower()
                if #key >= 3 and (party[key] == nil or party[key] == true) then party[key] = val end
            end
        end
        for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
            if type(p) == "table" then
                Member(p.name, ns.CLASS_COLORS[ns.ClassToken(p.classFile) or ns.ClassToken(p.class) or ""])
            end
        end
        -- 0.8.1 part 3: the party's pets keep their colour too (by name,
        -- and by a capitalised species: "her Crab")
        local pets = {}
        for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
            if type(p) == "table" and type(p.pet) == "string" then
                local petName = (p.pet:match("^(.-)%s*%(") or p.pet):match("^%s*(.-)%s*$")
                if #petName >= 3 then pets[petName:lower()] = true end
                local species = p.pet:match("%(([^,%)]+)")
                if species and species:match("^%u") then pets[species:lower():match("^%s*(.-)%s*$")] = true end
            end
        end
        local okInfo, info = pcall(ns.GetBookInfo, st)
        if okInfo and type(info) == "table" and type(info.party) == "string" then
            for name in ns.StripColors(info.party):gmatch("[^,]+") do Member(name:gsub("%s*%(.-%)", ""), nil) end
        end
        local function Keep(hex, inner)
            local bare = Bare(inner)
            local low = bare:lower()
            -- 0.8.3: what an NPC says keeps its own colour (the author's pick "A")
            if hex == ns.COLORS.npcSaid and bare:find('^"') then return hex end
            if not IsName(bare) then return nil end
            if IsBoss(low) then return ns.COLORS.boss end
            -- 0.8.1: a member's name with a family name the roster doesn't
            -- have ("Mortodefame Astu" for Mortodefame) is that member
            local member = party[low]
            if member == nil then
                local first = low:match("^(%S+)%s+%S")
                member = first and party[first]
            end
            if member then return member ~= true and member or NearClassHex(hex) or hex end
            if pets[low] or hex == PET_HEX then return PET_HEX end
            if foes[low] then return nil end
            if IsClassHex(hex) then return hex end
            local near = NearClassHex(hex)
            if near then return near end
            -- a story with no boss on record (an older or a shared one)
            -- keeps the crimson its writer gave a name
            if nBoss == 0 and hex == ns.COLORS.boss then return hex end
            return nil
        end
        local out, i, n = {}, 1, #text
        local hex, from = nil, 1
        local function Close(to)
            local seg = text:sub(from, to)
            if seg == "" then return end
            local keep = hex and Keep(hex, seg)
            table.insert(out, keep and ("|cff" .. keep .. seg .. "|r") or seg)
        end
        while i <= n do
            local s = text:find("|", i, true)
            if not s then break end
            local nx = text:sub(s + 1, s + 1)
            if nx == "c" and text:sub(s + 2, s + 9):match("^%x%x%x%x%x%x%x%x$") then
                Close(s - 1)
                hex, from, i = text:sub(s + 4, s + 9):lower(), s + 10, s + 10
            elseif nx == "r" then
                Close(s - 1)
                hex, from, i = nil, s + 2, s + 2
            elseif nx == "T" or nx == "A" then
                local e = text:find(nx == "T" and "|t" or "|a", s + 2, true)
                i = e and (e + 2) or (s + 2)
            else
                i = s + 2
            end
        end
        Close(n)
        return table.concat(out)
    end
end

-- 0.6.4: how to show a boss of a story: its display ID (recorded when
-- you fought it, remembered from another run, or from the Encounter
-- Journal), else its creature ID. Returns display, npc (either may be nil).
function ns.BossLooks(st, name)
    if type(name) ~= "string" then return nil, nil end
    local info = type(st) == "table" and type(st.bossInfo) == "table" and st.bossInfo[name] or nil
    local cache = type(RetoldDB) == "table" and RetoldDB.bossLooks and RetoldDB.bossLooks[name] or nil
    local display = (type(info) == "table" and tonumber(info.display)) or (cache and tonumber(cache.display)) or nil
    local npc = (type(info) == "table" and tonumber(info.npc)) or (cache and tonumber(cache.npc)) or nil
    -- 0.6.8: the journal by the fight's encounter ID or the boss's name
    -- (the game hides creatures inside dungeons, so a look recorded from
    -- the unit is rare), then the built-in list (SceneData.lua)
    if not display and ns.JournalBossDisplay then
        local enc = (type(info) == "table" and tonumber(info.encounter)) or (cache and tonumber(cache.encounter)) or nil
        local jd, jn = ns.JournalBossDisplay(name, enc)
        display, npc = jd, npc or jn
    end
    local known = ns.BOSS_LOOKS and ns.BOSS_LOOKS[name]
    if known then display, npc = display or known[2], npc or known[1] end
    -- 0.8.2: a boss nobody can show: its shadow stands in
    if not display and not npc and ns.Unknown then ns.Unknown("boss look", name) end
    return display, npc
end

-- =========================================================
-- (1.3 polish) What can stand for a lord on a hover card, best first. Four
-- tiers, each read inside pcall, so a missing API or another addon's update
-- never throws:
--   1 model:  a display or creature ID (Retold's own record, the fight's,
--             the game's Encounter Journal, the built-in list: ns.BossLooks)
--   2 icon:   the Encounter Journal's own portrait for the lord
--             (EJ_GetCreatureInfo's iconImage); Retold keeps no boss icons
--   3 addon:  a loaded journal or loot addon's entry for the lord (Forever
--             Dungeon Journal, AtlasLoot): its icon, else its creature or
--             display ID as a model; no hard dependency
--   4 safe:   Retold's own ink shape of a lord (never an empty frame)
-- Returns { { tier, kind = "model"|"icon", display, npc, icon, why } ... }
-- always ending with tier 4, plus a list of why each missing tier was empty.
-- =========================================================
local function Try(fn, ...) local ok, a, b, c = pcall(fn, ...) if ok then return a, b, c end return nil end
local function Lower(s) return type(s) == "string" and s:lower():gsub("^%s+", ""):gsub("%s+$", "") or nil end
ns.BOSS_SAFE_ICON = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Book\\boss_ink.png"

-- the lord's journal encounter id, from the fight, Retold's cache or the journal by name
local function JournalEncounter(st, name)
    local info = type(st) == "table" and type(st.bossInfo) == "table" and st.bossInfo[name] or nil
    local cache = type(RetoldDB) == "table" and type(RetoldDB.bossLooks) == "table" and RetoldDB.bossLooks[name] or nil
    local enc = (type(info) == "table" and tonumber(info.encounter)) or (type(cache) == "table" and tonumber(cache.encounter)) or nil
    local list = ns.JournalBosses and Try(ns.JournalBosses) or nil
    local e = type(list) == "table" and list[Lower(name) or ""] or nil
    return type(e) == "table" and tonumber(e.encounter) or nil, enc
end

local function JournalIcon(st, name)
    if type(EJ_GetCreatureInfo) ~= "function" then return nil, "the client has no EJ_GetCreatureInfo" end
    local byName, byFight = JournalEncounter(st, name)
    for _, enc in ipairs({ byName or false, byFight or false }) do
        if enc then
            -- returns id, name, description, displayInfo, iconImage, uiModelSceneID
            local ok, _, _, _, _, icon = pcall(EJ_GetCreatureInfo, 1, enc)
            icon = ok and (ns.SafeNum and ns.SafeNum(icon) or tonumber(icon)) or nil
            if icon and icon > 0 then return icon end
        end
    end
    return nil, (byName or byFight) and "the journal has no portrait for it" or "the journal does not list it"
end

-- Forever Dungeon Journal (its namespace table is global): { name, npcID, aliases, icon, displayID }
local function FromFDJ(name)
    local fdj = _G["ForeverDungeonJournal_NS"]
    local db = type(fdj) == "table" and type(fdj.DB) == "table" and fdj.DB or nil
    if not db then return nil end
    local want = Lower(name)
    for _, place in pairs(db) do
        for _, b in ipairs(type(place) == "table" and type(place.bosses) == "table" and place.bosses or {}) do
            local hit = type(b) == "table" and Lower(b.name) == want
            for _, a in ipairs(not hit and type(b) == "table" and type(b.aliases) == "table" and b.aliases or {}) do
                if Lower(a) == want then hit = true break end
            end
            if hit then
                local icon = b.customIcon or b.portrait or b.iconBoss
                return { icon = (type(icon) == "string" or type(icon) == "number") and icon or nil,
                    display = tonumber(b.displayID), npc = tonumber(b.portraitNpcID) or tonumber(b.npcID), from = "Forever Dungeon Journal" }
            end
        end
    end
    return nil
end

-- AtlasLoot Classic: ItemDB.Storage[module][instance].items[i] = { name, npcID, DisplayIDs = { { id } } }
local function FromAtlasLoot(name)
    local al = _G["AtlasLoot"]
    local storage = type(al) == "table" and type(al.ItemDB) == "table" and type(al.ItemDB.Storage) == "table" and al.ItemDB.Storage or nil
    if not storage then return nil end
    local want, seen = Lower(name), 0
    for _, mod in pairs(storage) do
        for _, inst in pairs(type(mod) == "table" and mod or {}) do
            for _, b in ipairs(type(inst) == "table" and type(inst.items) == "table" and inst.items or {}) do
                seen = seen + 1
                if seen > 4000 then return nil end
                if type(b) == "table" and Lower(b.name) == want then
                    local d = type(b.DisplayIDs) == "table" and type(b.DisplayIDs[1]) == "table" and tonumber(b.DisplayIDs[1][1]) or nil
                    local npc = tonumber(b.npcID) or (type(b.npcID) == "table" and tonumber(b.npcID[1])) or nil
                    return { icon = (type(b.icon) == "string" or type(b.icon) == "number") and b.icon or nil, display = d, npc = npc, from = "AtlasLoot" }
                end
            end
        end
    end
    return nil
end

function ns.BossVisuals(st, name)
    local out, missed = {}, {}
    if type(name) ~= "string" or name == "" then
        out[1] = { tier = 4, kind = "icon", icon = ns.BOSS_SAFE_ICON, why = "no lord named" }
        return out, { "no lord named" }
    end
    -- 1: a model from Retold's own record or the game's journal
    local display, npc = Try(ns.BossLooks, st, name)
    if display or npc then
        out[#out + 1] = { tier = 1, kind = "model", display = display, npc = npc,
            why = display and ("display " .. display) or ("creature " .. npc) }
    else
        missed[#missed + 1] = "tier 1: no display or creature id on record"
    end
    -- 2: the journal's own portrait
    local icon, why = Try(JournalIcon, st, name)
    if icon then out[#out + 1] = { tier = 2, kind = "icon", icon = icon, why = "journal portrait " .. tostring(icon) }
    else missed[#missed + 1] = "tier 2: " .. tostring(why or "the journal call failed") end
    -- 3: another loaded addon
    local got = Try(FromFDJ, name) or Try(FromAtlasLoot, name)
    if got then
        if got.icon then out[#out + 1] = { tier = 3, kind = "icon", icon = got.icon, why = got.from .. " icon" } end
        if got.display or got.npc then
            out[#out + 1] = { tier = 3, kind = "model", display = got.display, npc = got.npc,
                why = got.from .. (got.display and (" display " .. got.display) or (" creature " .. got.npc)) }
        end
        if not (got.icon or got.display or got.npc) then missed[#missed + 1] = "tier 3: " .. got.from .. " knows it but holds no picture" end
    else
        missed[#missed + 1] = "tier 3: no loaded journal addon knows it"
    end
    -- 4: Retold's own ink shape
    out[#out + 1] = { tier = 4, kind = "icon", icon = ns.BOSS_SAFE_ICON, why = "Retold's ink shape" }
    return out, missed
end

-- 0.6.4: the bosses a story tells of, in the order it first names them:
-- { "Oggleflint", ... }. A recorded kill the story leaves out is not one
-- of them; a boss fought as an encounter is, even with no kill recorded.
function ns.StoryBosses(st, text)
    local list = {}
    if type(st) ~= "table" then return list end
    text = text or st.story
    local plain = type(text) == "string" and ns.StripColors(text):lower() or nil
    local found, seen = {}, {}
    local function Add(b)
        if type(b) ~= "string" or b == "" or seen[b] then return end
        seen[b] = true
        local at = plain and plain:find(b:lower(), 1, true)
        -- (1.0: the built-in writer tells a boss by its look, BossWords.lua)
        if plain and not at and ns.BossWords then
            local look = ns.BossWords(b)
            at = look and plain:find(look:lower(), 1, true)
        end
        if plain and not at then return end
        table.insert(found, { name = b, at = at or (#found + 1) })
    end
    for _, b in ipairs(type(st.bossKills) == "table" and st.bossKills or {}) do Add(b) end
    for b, info in pairs(type(st.bossInfo) == "table" and st.bossInfo or {}) do
        if type(info) == "table" and info.encounter then Add(b) end
    end
    table.sort(found, function(a, b) return a.at < b.at end)
    for _, f in ipairs(found) do table.insert(list, f.name) end
    return list
end

-- =========================================================
-- 0.7.0 chapter emblems: [emblem:key] lines in a story (keys and files
-- in SceneData.lua). Shown over the chapter in the book and on the
-- spine; taken out of every plain-text copy.
-- =========================================================
do
    local DIR = "Interface\\AddOns\\Retold\\Media\\Emblems\\"

    function ns.EmblemKey(key)
        key = tostring(key or ""):lower():gsub("[^%w_]", "")
        key = (ns.EMBLEM_ALIAS and ns.EMBLEM_ALIAS[key]) or key
        if ns.EMBLEM and ns.EMBLEM[key] then return key end
        -- 0.8.2: an emblem this version has no picture for
        if key ~= "" and key ~= "default" and ns.Unknown then ns.Unknown("emblem", key) end
        return "default"
    end

    function ns.EmblemPath(key)
        return DIR .. ns.EmblemKey(key) .. ".png"
    end

    -- the key of a line that is only an emblem mark, else nil
    function ns.EmblemLine(line)
        local plain = ns.StripColors(tostring(line or "")):gsub("^%s*[#%*]*%s*", "")
        local key = plain:match("^%[[Ee]mblem:%s*([%w_ ]-)%s*%]%s*$")
        return key and ns.EmblemKey(key) or nil
    end

    -- the story's emblems in chapter order (cached on the text length)
    function ns.StoryEmblems(st)
        local text = type(st) == "table" and st.story or ""
        if st and st.emblemCache and st.emblemCache.n == #text then return st.emblemCache.list end
        local list = {}
        for line in (text .. "\n"):gmatch("([^\n]*)\n") do
            local k = line:find("mblem:", 1, true) and ns.EmblemLine(line)
            if k then list[#list + 1] = k end
        end
        if type(st) == "table" then st.emblemCache = { n = #text, list = list } end
        return list
    end

    function ns.StripEmblemLines(text)
        if type(text) ~= "string" or not text:find("mblem:", 1, true) then return text end
        local out = {}
        for line in (text .. "\n"):gmatch("([^\n]*)\n") do
            if not ns.EmblemLine(line) then out[#out + 1] = line end
        end
        return table.concat(out, "\n")
    end
end
