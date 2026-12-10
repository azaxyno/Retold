local ADDON_NAME, ns = ...

-- =========================================================
-- Loot (0.8.0: split out of Runs.lua): the items and coin a run records.
-- =========================================================
local PushTimeline, UpdateTimeline, PreciseStamp = ns.PushTimeline, ns.UpdateTimeline, ns.PreciseStamp

-- The Full Log lines this file's feature writes: their groups (one switch
-- each in Options > Recording) and their tags (explained to the story AI)
ns.RegisterLogGroup(50, { key = "loot", label = "Loot and gear", cats = { "loot", "lootSource", "gear" },
    tip = "Green and better items, who got them and where they came from, and the gear you and your party wore on the run." })
ns.RegisterLogTag(170, "[LOOT]", "an item, who got it and from where; \"(rare)\"/\"(epic)\" mark special ones, a roll says who needed or passed, \"put it on at once\" means worn right away, \"left ... behind\" is loot nobody took.")

local lootRepeat = {} -- looter|item -> the timeline line to update with xN
local RARITY = { [3] = "rare", [4] = "epic", [5] = "legendary", [6] = "artifact" }
local selfLoot = {} -- 0.8.0: item name (lower case) -> the loot key, for "put it on at once"

-- source: "crafted", "from Arugal", "quest reward", "bought", "traded",
-- "mail", "gathered (Mining)", "won roll", "looted" ... or nil.
-- isNotable: green or better (goes into the Notable Loot header too).
-- facts (1.1.0, optional): { contested = true } when you needed the item
-- too and lost the roll (kept only while Loot sources are on)
function ns.RecordAdventureLoot(coloredLink, plainText, looter, source, isNotable, rawLink, facts)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused then return end
    local cleanItem = plainText or ns.CleanText(coloredLink) or ""
    if cleanItem == "" then return end
    local who = looter and ns.ResolveCanonicalPlayerName(ns.StripRealm(looter)) or nil
    -- (1.1.0: what a stranger of a raid night found is not kept: Recording/RaidCapture.lua)
    if who and ns.NameIsCompany and ns.NameIsCompany(who) then return end
    if not ns.LogOn("lootSource") then source, facts = nil, nil end
    local contested = type(facts) == "table" and facts.contested and true or nil

    -- 0.6.5: a won roll and the loot line for the same item ("X won: Y",
    -- then "X receives loot: Y") are one drop, not two
    local base0 = cleanItem:match("^(.-)%s*[xX]%d+$") or cleanItem
    local prev = lootRepeat[(who or "") .. "|" .. base0]
    if prev and prev.run == activeRun.id and (time() - prev.at) <= 10
        and (source == "won roll" or prev.src == " (won roll)") then
        if source == "won roll" and prev.src ~= " (won roll)" then
            if prev.entry then prev.entry.source = "won roll" if contested then prev.entry.contested = true end end
            prev.src = " (won roll)"
            if prev.handle and who then
                UpdateTimeline(activeRun, prev.handle, "[LOOT] " .. who .. " received " .. base0 .. (prev.n > 1 and (" x" .. prev.n) or "") .. prev.src)
            end
        end
        return
    end

    -- 0.8.0: rare and epic items say so; the same item is listed once
    local q = ns.ItemQuality(coloredLink)
    local rarity = RARITY[tonumber(q) or 0]
    local tags = {}
    if rarity then tags[#tags + 1] = rarity end
    if source then tags[#tags + 1] = source end
    local src = #tags > 0 and (" (" .. table.concat(tags, ", ") .. ")") or ""
    local base, qty = cleanItem:match("^(.-)%s*[xX](%d+)$")
    base, qty = base or cleanItem, tonumber(qty) or 1
    local key = (who or "") .. "|" .. base
    local rep = lootRepeat[key]
    local again = rep and rep.run == activeRun.id and (time() - rep.at) < 900
    local entry = again and rep.entry or nil
    if isNotable ~= false and not entry then
        activeRun.keyLoot = activeRun.keyLoot or {}
        -- 0.6.4: quality, icon and kind, for the item's look in the story
        local d = ns.ItemDetails(rawLink) or ns.ItemDetails(coloredLink) or {}
        entry = {
            colored = coloredLink or cleanItem,
            plain = cleanItem,
            looter = who or "",
            source = source,
            q = q,
            icon = d.icon, cls = d.cls, sub = d.sub,
            id = d.id, -- 0.7.1: the real item, for its tooltip in the book
            -- 1.0.1: the game's own link, whole (suffix "of the Monkey" and all)
            link = (type(rawLink) == "string" and rawLink:find("item:", 1, true)) and rawLink or nil,
            contested = contested,
        }
        table.insert(activeRun.keyLoot, entry)
    elseif entry and qty > 0 then
        entry.n = (entry.n or 1) + qty
        if contested then entry.contested = true end
    end
    local short = ns.StripRealm(UnitName("player"))
    if who and (who == (ns.PlayerName and ns.PlayerName()) or who == short or ns.SplitFullName(who) == short) then
        selfLoot[(base:gsub("[%[%]]", "")):lower()] = { key = key, at = time() }
    end
    if not ns.LogOn("loot") then
        if not again then lootRepeat[key] = { run = activeRun.id, n = qty, at = time(), src = src, entry = entry } end
        return
    end
    -- 0.5.0: the same item again (6x Crawler Meat) updates one line with xN
    if again and rep.handle then
        rep.n, rep.at = rep.n + qty, time()
        rep.text = (who and ("[LOOT] " .. who .. " received " .. base) or ("[LOOT] " .. base)) .. " x" .. rep.n .. rep.src .. (rep.worn or "")
        if UpdateTimeline(activeRun, rep.handle, rep.text) then return end
    end
    local line = who and ("[LOOT] " .. who .. " received " .. cleanItem .. src) or ("[LOOT] " .. cleanItem .. src)
    local h = PushTimeline(activeRun, PreciseStamp(), line)
    lootRepeat[key] = { run = activeRun.id, handle = h, n = qty, at = time(), src = src, entry = entry, text = line }
end

-- 0.8.0: an item you put on within five minutes of getting it: its loot
-- line says so ("and put it on at once")
function ns.NoteItemWorn(name)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or type(name) ~= "string" then return end
    local s = selfLoot[name:lower()]
    if not s or (time() - s.at) > 300 then return end
    selfLoot[name:lower()] = nil
    local rep = lootRepeat[s.key]
    if not rep or rep.run ~= activeRun.id then return end
    if rep.entry then rep.entry.worn = true end
    rep.worn = " - put it on at once"
    if rep.handle and rep.text then
        rep.text = rep.text .. rep.worn
        UpdateTimeline(activeRun, rep.handle, rep.text)
    end
end
ns.On("PLAYER_EQUIPMENT_CHANGED", function(_, slot)
    slot = ns.SafeNum(slot)
    if not slot or not GetInventoryItemLink then return end
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    local name = ok and ns.SafeStr(link) and link:match("%[(.-)%]")
    if name then ns.NoteItemWorn(name) end
end)

-- 0.8.0: green or better loot nobody took from a body: a small true
-- moment the story may call back ("Thal forgot the loot")
local leftSeen = {}
function ns.RecordAdventureLootLeft(itemText, from)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or not itemText or not ns.LogOn("loot") then return end
    local k = activeRun.id .. "|" .. itemText
    if leftSeen[k] then return end
    leftSeen[k] = true
    local me = ns.ResolveCanonicalPlayerName(ns.StripRealm(UnitName("player")) or "") or "You"
    PushTimeline(activeRun, PreciseStamp(), string.format("[LOOT] %s left %s behind on %s", me, itemText,
        from and ("the body of " .. from) or "a fallen foe"))
end

-- Coin you looted, summed for the run (and per fight by the fight tracker)
function ns.RecordAdventureCoin(copper)
    local activeRun = ns.GetActiveAdventure()
    if not activeRun or activeRun.paused or not copper or copper <= 0 then return end
    activeRun.coin = (activeRun.coin or 0) + copper
    ns.FightNoteCoin(copper)
end
