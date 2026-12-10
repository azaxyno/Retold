local ADDON_NAME, ns = ...

-- =========================================================
-- Game (0.6.1): the game reads several modules need, in one place, and
-- the one event router. Each read guards its API and goes through
-- ns.SafeStr / ns.SafeNum once, so a Forever client change has one place
-- to fix.
-- =========================================================

-- Health percent (0 to 100) that survives the modern engine: plain
-- numbers first, then UnitHealthPercent where it exists. nil when secret.
function ns.HealthPct(unit)
    if not unit or not UnitExists(unit) then return nil end
    local hp = ns.SafeNum(UnitHealth(unit))
    local hpMax = ns.SafeNum(UnitHealthMax(unit))
    if hp and hpMax and hpMax > 0 then
        return math.floor((hp / hpMax) * 100)
    end
    if UnitHealthPercent then
        local ok, v = pcall(UnitHealthPercent, unit)
        v = ok and ns.SafeNum(v) or nil
        if v then
            if v <= 1 and v ~= math.floor(v) then v = v * 100 end
            return math.floor(v)
        end
    end
    return nil
end

-- Where the player is: "dungeon", "raid" or "world", plus whether they
-- are inside any instance. IsInInstance is called on its own line: "a and
-- IsInInstance()" keeps only its first value, so the type would be lost.
function ns.InstanceKind()
    if not IsInInstance then return "world", false end
    local inside, instanceType = IsInInstance()
    -- (1.1.0: a raid is whatever the game calls one, listed here or not.
    -- Where IsInInstance gives no kind, the instance's own info is asked)
    if inside and instanceType ~= "raid" and instanceType ~= "party" and GetInstanceInfo then
        local ok, _, kind = pcall(GetInstanceInfo)
        kind = ok and ns.SafeStr(kind) or nil
        if kind == "raid" or kind == "party" then instanceType = kind end
    end
    if inside and instanceType == "raid" then return "raid", true end
    if inside and instanceType == "party" then return "dungeon", true end
    return "world", inside and true or false
end

-- The instance you are in (0.6.4): its name and id from GetInstanceInfo,
-- or nil outside an instance. The zone text can still name the city
-- around the entrance (Orgrimmar for Ragefire Chasm), the instance info
-- can't.
function ns.InstanceInfo()
    local _, inside = ns.InstanceKind()
    if not inside or not GetInstanceInfo then return nil end
    local ok, name, _, _, _, _, _, _, id = pcall(GetInstanceInfo)
    if not ok then return nil end
    name = ns.SafeStr(name)
    if not name or name == "" then return nil end
    return name, ns.SafeNum(id)
end

-- 0.6.4: the Dungeon Journal id of the instance you are in, or nil
function ns.JournalInstance()
    if not (type(EJ_GetInstanceForMap) == "function" and C_Map and type(C_Map.GetBestMapForUnit) == "function") then return nil end
    local okM, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    mapID = okM and ns.SafeNum(mapID) or nil
    if not mapID then return nil end
    local okJ, id = pcall(EJ_GetInstanceForMap, mapID)
    id = okJ and ns.SafeNum(id) or nil
    return (id and id > 0) and id or nil
end

-- 0.6.5: Forever's dungeons (levels 1-60) for picking a run's
-- dungeon by hand: from the Encounter Journal when it lists them (guarded,
-- the journal tier is put back), else this built-in list. Each entry:
-- { name, levels, ej (journal id or nil) }.
ns.DUNGEONS = {
    { "Ragefire Chasm", "13-18" }, { "Wailing Caverns", "17-24" }, { "The Deadmines", "17-26" },
    { "Shadowfang Keep", "22-30" }, { "Blackfathom Deeps", "24-32" }, { "The Stockade", "24-32" },
    { "Gnomeregan", "29-38" }, { "Razorfen Kraul", "29-38" }, { "Scarlet Monastery", "34-45" },
    { "Razorfen Downs", "37-46" }, { "Uldaman", "41-51" }, { "Zul'Farrak", "42-46" },
    { "Maraudon", "46-55" }, { "Sunken Temple", "50-56" }, { "Blackrock Depths", "52-60" },
    { "Lower Blackrock Spire", "55-60" }, { "Upper Blackrock Spire", "58-60" }, { "Dire Maul", "55-60" },
    { "Scholomance", "58-60" }, { "Stratholme", "58-60" },
}
local dungeonList
function ns.DungeonList()
    if dungeonList then return dungeonList end
    local list = {}
    if type(EJ_GetNumTiers) == "function" and type(EJ_SelectTier) == "function" and type(EJ_GetInstanceByIndex) == "function"
        and type(EJ_GetCurrentTier) == "function" then
        local okT, oldTier = pcall(EJ_GetCurrentTier)
        local okN, tiers = pcall(EJ_GetNumTiers)
        local seen = {}
        for t = 1, math.min(okN and tonumber(tiers) or 0, 3) do
            pcall(EJ_SelectTier, t)
            for i = 1, 60 do
                local ok, id, name = pcall(EJ_GetInstanceByIndex, i, false)
                name = ok and ns.SafeStr(name) or nil
                if not id or not name then break end
                if not seen[name] then
                    seen[name] = true
                    local levels
                    for _, d in ipairs(ns.DUNGEONS) do if d[1] == name then levels = d[2] end end
                    table.insert(list, { name = name, levels = levels, ej = ns.SafeNum(id) })
                end
            end
        end
        if okT and oldTier then pcall(EJ_SelectTier, oldTier) end
    end
    if #list < 5 then
        list = {}
        for _, d in ipairs(ns.DUNGEONS) do table.insert(list, { name = d[1], levels = d[2] }) end
    end
    dungeonList = list
    return list
end

-- 0.6.4: the creature display ID of a unit (a boss), read through a
-- hidden model, so its story scene can show it later with no target.
-- nil when the client can't tell.
local probe
function ns.UnitDisplayId(unit)
    if not unit or not UnitExists(unit) then return nil end
    if probe == nil then
        local ok, m = pcall(CreateFrame, "PlayerModel", nil, UIParent)
        probe = (ok and m and m.GetDisplayInfo) and m or false
        if probe then probe:SetSize(1, 1) probe:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 10, -10) probe:Hide() end
    end
    if not probe then return nil end
    if not pcall(probe.SetUnit, probe, unit) then return nil end
    local ok, id = pcall(probe.GetDisplayInfo, probe)
    pcall(probe.ClearModel, probe)
    id = ok and ns.SafeNum(id) or nil
    return (id and id > 0) and id or nil
end

-- 0.6.8: what the Encounter Journal knows about each boss, built once a
-- session: { [boss name, lower case] = { instance, encounter, display,
-- npc } }. Every tier and every dungeon and raid is read, with the
-- dungeon selected first (the journal may list no encounters for a dungeon
-- that isn't selected), then the journal's tier is put back. Skipped
-- while the player's own journal is open, so it never jumps under them.
local ejBosses
local function JournalCreature(encounterID)
    if not (EJ_GetCreatureInfo and encounterID) then return nil, nil end
    -- returns id, name, description, displayInfo, iconImage, uiModelSceneID
    local ok, npc, _, _, display = pcall(EJ_GetCreatureInfo, 1, encounterID)
    display = ok and ns.SafeNum(display) or nil
    npc = ok and ns.SafeNum(npc) or nil
    return (display and display > 0) and display or nil, (npc and npc > 0) and npc or nil
end
function ns.JournalBosses()
    if ejBosses then return ejBosses end
    if not (EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex and EJ_GetEncounterInfoByIndex) then
        ejBosses = {}
        return ejBosses
    end
    if EncounterJournal and EncounterJournal.IsShown and EncounterJournal:IsShown() then return {} end
    local out = {}
    local okT, oldTier = pcall(EJ_GetCurrentTier)
    local okN, tiers = pcall(EJ_GetNumTiers)
    for t = 1, (okN and tonumber(tiers) or 0) do
        pcall(EJ_SelectTier, t)
        for _, raid in ipairs({ false, true }) do
            for i = 1, 200 do
                local ok, id, iname = pcall(EJ_GetInstanceByIndex, i, raid)
                if not ok or not id then break end
                iname = ns.SafeStr(iname)
                if EJ_SelectInstance then pcall(EJ_SelectInstance, id) end
                for j = 1, 40 do
                    local okE, eName, _, encID = pcall(EJ_GetEncounterInfoByIndex, j, id)
                    if not okE or not eName then okE, eName, _, encID = pcall(EJ_GetEncounterInfoByIndex, j) end
                    eName = okE and ns.SafeStr(eName) or nil
                    if not eName then break end
                    local display, npc = JournalCreature(ns.SafeNum(encID))
                    local e = { instance = iname, encounter = ns.SafeNum(encID), display = display, npc = npc }
                    out[eName:lower()] = out[eName:lower()] or e
                    -- the boss's own name too, when the encounter is named otherwise
                    local okC, _, cName = pcall(EJ_GetCreatureInfo, 1, encID)
                    cName = okC and ns.SafeStr(cName) or nil
                    if cName and not out[cName:lower()] then out[cName:lower()] = e end
                end
            end
        end
    end
    if okT and oldTier then pcall(EJ_SelectTier, oldTier) end
    -- 0.8.0: an empty read (the journal's data not loaded yet) is not
    -- kept, so the next look reads it again
    if next(out) then ejBosses = out end
    return out
end

-- 1.1.0: how many bosses the Dungeon Journal lists for a dungeon (by its
-- name), or nil when it does not say
function ns.JournalBossCount(instanceName)
    if type(instanceName) ~= "string" or instanceName == "" then return nil end
    local seen, n = {}, 0
    for _, e in pairs(ns.JournalBosses()) do
        if e.instance == instanceName then
            local key = e.encounter or e
            if not seen[key] then seen[key] = true n = n + 1 end
        end
    end
    return n > 0 and n or nil
end

-- 0.6.4: a boss's display ID from the Encounter Journal, by the fight's
-- encounter ID, else by the boss's name. 0.6.8: the journal's creature
-- display is its 4th value (0.6.4 read the icon by mistake). Returns
-- display, npc.
function ns.JournalBossDisplay(bossName, encounterID)
    local display, npc = JournalCreature(encounterID)
    if display then return display, npc end
    if type(bossName) ~= "string" or bossName == "" then return nil, npc end
    local e = ns.JournalBosses()[bossName:lower()]
    if e then return e.display, e.npc or npc end
    return nil, npc
end

-- 0.6.5: the dungeon or raid a boss belongs to, from the Encounter
-- Journal (0.6.8: or the built-in boss list), for runs saved before the instance name was recorded (they
-- were named after the city around the entrance).
function ns.JournalInstanceOfBoss(bossName)
    if type(bossName) ~= "string" or bossName == "" then return nil end
    local e = ns.JournalBosses()[bossName:lower()]
    if e and e.instance then return e.instance end
    -- 0.6.8: else the built-in boss list (SceneData.lua)
    local known = ns.BOSS_LOOKS and ns.BOSS_LOOKS[bossName]
    return known and known[3] or nil
end

-- Calls fn(unit) for every group member other than you: raid1-40 in a
-- raid (you left out), party1-4 otherwise
function ns.ForEachGroupUnit(fn)
    if IsInRaid and ns.SafeBool(IsInRaid()) then
        for i = 1, 40 do
            local u = "raid" .. i
            if UnitExists(u) and not (UnitIsUnit and ns.SafeBool(UnitIsUnit(u, "player"))) then fn(u) end
        end
    else
        for i = 1, 4 do
            local u = "party" .. i
            if UnitExists(u) then fn(u) end
        end
    end
end

-- 1.1.0: a group member who counts as "with you": online AND close. Close,
-- in this order: in sight; on the same map; in the zone you are in by the
-- group roster. A friend who logged off without leaving the group, or is on
-- another continent, is not.
local function RosterZones()
    local zones = {}
    if not GetRaidRosterInfo then return zones end
    local n = (GetNumGroupMembers and tonumber(GetNumGroupMembers())) or 0
    for i = 1, n do
        local ok, name, _, _, _, _, _, zone = pcall(GetRaidRosterInfo, i)
        name, zone = ok and ns.SafeStr(name), ok and ns.SafeStr(zone)
        if name and zone then zones[ns.StripRealm(name):lower()] = zone end
    end
    return zones
end
ns.GroupRosterZones = RosterZones

-- The map a unit is on (nil inside instances and when the game won't say)
local function UnitMapID(u)
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, id = pcall(C_Map.GetBestMapForUnit, u)
    id = ok and ns.SafeNum(id) or nil
    return (id and id > 0) and id or nil
end

-- A group member's place, as a name: the roster's zone, else the map's
function ns.GroupUnitZone(u, zones)
    local name = ns.SafeStr(UnitName and UnitName(u))
    zones = zones or RosterZones()
    local z = name and zones[ns.StripRealm(name):lower()]
    if z and z ~= "" then return z end
    local id = UnitMapID(u)
    if id and C_Map.GetMapInfo then
        local ok, info = pcall(C_Map.GetMapInfo, id)
        local mapName = ok and type(info) == "table" and ns.SafeStr(info.name) or nil
        if mapName and mapName ~= "" then return mapName end
    end
    return nil
end

function ns.GroupUnitConnected(u)
    return u and UnitExists(u) and ns.SafeBool(UnitIsConnected and UnitIsConnected(u)) and true or false
end

function ns.GroupUnitHere(u, zones)
    if not ns.GroupUnitConnected(u) then return false end
    if UnitIsVisible and ns.SafeBool(UnitIsVisible(u)) then return true end
    local mineMap, theirMap = UnitMapID("player"), UnitMapID(u)
    if mineMap and theirMap and mineMap == theirMap then return true end
    local mine = ns.SafeStr(GetRealZoneText and GetRealZoneText())
    local name = ns.SafeStr(UnitName and UnitName(u))
    if not mine or not name then return false end
    zones = zones or RosterZones()
    return zones[ns.StripRealm(name):lower()] == mine
end

-- Calls fn(unit) for every other player in the group who is online and close
function ns.ForEachHereUnit(fn)
    local zones
    ns.ForEachGroupUnit(function(u)
        zones = zones or RosterZones()
        if ns.SafeBool(UnitIsPlayer(u)) and ns.GroupUnitHere(u, zones) then fn(u) end
    end)
end

-- Your own full name ("Aloria Sunwhisper"), or your short name
function ns.PlayerName()
    return ns.GetUnitFullName("player") or ns.StripRealm(UnitName("player")) or "You"
end

function ns.SpellName(id)
    if type(id) ~= "number" then return nil end
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, id)
        if ok and ns.SafeStr(n) then return ns.SafeStr(n) end
    end
    return nil
end

-- 0.8.0: the game's time of day ("dawn", "day", "dusk" or "night") from
-- the server clock, or nil when the client can't tell
function ns.DayPart()
    if not GetGameTime then return nil end
    local ok, h = pcall(GetGameTime)
    h = ok and ns.SafeNum(h) or nil
    if not h then return nil end
    if h >= 5 and h < 8 then return "dawn" end
    if h >= 8 and h < 18 then return "day" end
    if h >= 18 and h < 21 then return "dusk" end
    return "night"
end

-- The client's version and build, for the version stamp on runs and
-- stories ("1.60.1 (12345)"), or nil
function ns.ClientBuild()
    if not GetBuildInfo then return nil end
    local ok, ver, build = pcall(GetBuildInfo)
    if not ok then return nil end
    return tostring(ver or "?") .. " (" .. tostring(build or "?") .. ")"
end

-- An item link's quality (0 gray .. 5 legendary) and name. Links are
-- "|cffRRGGBB|Hitem:...|h[Name]|h|r" or, on newer clients, "|cnIQ3:...".
-- The game's item quality colours (index = quality), written once: loot
-- lines, the story's item colours and the gear lists read this table.
ns.QUALITY_HEX = {
    [0] = "9d9d9d", -- Poor
    [1] = "ffffff", -- Common
    [2] = "1eff00", -- Uncommon
    [3] = "0070dd", -- Rare
    [4] = "a335ee", -- Epic
    [5] = "ff8000", -- Legendary
    [6] = "e6cc80", -- Artifact
    [7] = "00ccff", -- Heirloom
}
ns.QUALITY_OF_HEX = {}
for q, hex in pairs(ns.QUALITY_HEX) do ns.QUALITY_OF_HEX[hex] = q end
local QUALITY_HEX = ns.QUALITY_OF_HEX
function ns.ItemQuality(link)
    if type(link) ~= "string" then return nil end
    local iq = link:match("|cn[^:|]-IQ(%d+):")
    if iq then return tonumber(iq) end
    local hex = link:match("|c%x%x(%x%x%x%x%x%x)")
    return hex and QUALITY_HEX[hex:lower()] or nil
end
function ns.ItemName(link)
    return type(link) == "string" and link:match("|h%[(.-)%]|h") or nil
end

-- 0.6.4: an item's id, icon, class and subclass (weapon, armor ... and
-- which kind), for its icon and color in stories. nil when unknown.
function ns.ItemDetails(link)
    if type(link) ~= "string" then return nil end
    local id = tonumber(link:match("item:(%d+)"))
    if not id then return nil end
    local d = { id = id }
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, _, icon, classID, subID = pcall(C_Item.GetItemInfoInstant, id)
        if ok then
            d.icon = ns.SafeNum(icon) or ns.SafeStr(icon)
            d.cls, d.sub = ns.SafeNum(classID), ns.SafeNum(subID)
        end
    end
    return d
end

-- 1.0.1: item names on parchment: a darker ink of each quality (the bright
-- game colour reads badly on paper)
ns.QUALITY_INK = { [0] = "7a7268", [1] = "4a3a2a", [2] = "1e6a12", [3] = "0a4f9a", [4] = "6a2a9e", [5] = "a85200",
    [6] = "8a6a2a", [7] = "1a6a8a" }

-- The question mark is no icon: the game gives it while it does not know
function ns.IsMissingIcon(icon)
    if icon == nil or icon == "" or icon == 134400 or icon == "134400" then return true end
    return type(icon) == "string" and icon:lower():find("questionmark", 1, true) ~= nil
end

-- 1.0.1: how a saved item looks, from what was saved, filling gaps only
-- with the game's instant calls (never GetItemInfo): { link, id, name, q,
-- icon, waiting }. waiting: the game was asked; "itemLoaded" says when.
-- A late icon is written back into the saved entry.
local itemWaits = {}
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if ok then return a, b, c, d, e, f end
end
function ns.ItemLook(e)
    if type(e) ~= "table" then return nil end
    local link = ns.SafeStr(e.link)
    if link and not link:find("item:", 1, true) then link = nil end
    local id = tonumber(e.id) or (link and tonumber(link:match("item:(%d+)"))) or nil
    local name = e.plain or e.name or ns.ItemName(link) or ns.ItemName(e.colored)
    local look = { link = link or (id and ("item:" .. id)) or nil, id = id, name = name and name:gsub("^%[(.-)%]$", "%1") or "?" }
    look.q = tonumber(e.q) or ns.ItemQuality(link) or ns.ItemQuality(e.colored)
    if not look.q and id and C_Item then look.q = ns.SafeNum(Call(C_Item.GetItemQualityByID, id)) end
    local icon = e.icon
    if ns.IsMissingIcon(icon) and id and C_Item then
        icon = ns.SafeNum(Call(C_Item.GetItemIconByID, id))
        if ns.IsMissingIcon(icon) then
            local _, _, _, _, ic = Call(C_Item.GetItemInfoInstant, id)
            icon = ns.SafeNum(ic) or ns.SafeStr(ic)
        end
        if ns.IsMissingIcon(icon) then
            icon = nil
            look.waiting = true
            if not itemWaits[id] then
                itemWaits[id] = true
                Call(C_Item.RequestLoadItemDataByID, id)
            end
        else
            e.icon = icon
        end
    end
    look.icon = not ns.IsMissingIcon(icon) and icon or nil
    return look
end
-- (1.1.0) what the game knows of an item: { ilvl, minLevel, subType,
-- classID, bindType, equipLoc, q }, or nil while it does not know it yet
function ns.ItemInfo(linkOrId)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get or linkOrId == nil then return nil end
    local ok, name, _, q, ilvl, minLevel, _, subType, _, equipLoc, _, _, classID, subClassID, bindType = pcall(get, linkOrId)
    if not ok or not ns.SafeStr(name) then return nil end
    return { q = ns.SafeNum(q), ilvl = ns.SafeNum(ilvl), minLevel = ns.SafeNum(minLevel), subType = ns.SafeStr(subType),
        equipLoc = ns.SafeStr(equipLoc), classID = ns.SafeNum(classID), subClassID = ns.SafeNum(subClassID), bindType = ns.SafeNum(bindType) }
end
function ns.ItemWaiting(id) return itemWaits[tonumber(id) or 0] == true end
function ns.ItemArrived(id)
    id = tonumber(id)
    if not id or not itemWaits[id] then return false end
    itemWaits[id] = nil
    ns.Notify("itemLoaded", id)
    return true
end

-- 0.6.3: what you wear right now, for the story cover (the model tries
-- it on) and the Full Log: { { slot, link, name, q }, ... }. Shirt and
-- tabard are kept for the cover; only green and better go in the log.
local GEAR_SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
-- 0.6.4: any unit (another player only right after an inspect)
function ns.UnitGear(unit)
    local out = {}
    if not GetInventoryItemLink then return out end
    for _, slot in ipairs(GEAR_SLOTS) do
        local ok, link = pcall(GetInventoryItemLink, unit, slot)
        link = ok and ns.SafeStr(link) or nil
        if link and link:find("item:", 1, true) then
            local d = ns.ItemDetails(link) or {}
            table.insert(out, { slot = slot, link = link, name = ns.ItemName(link), q = ns.ItemQuality(link),
                icon = d.icon, cls = d.cls, sub = d.sub })
        end
    end
    return out
end
function ns.EquippedGear() return ns.UnitGear("player") end

-- =========================================================
-- Event router: ns.On(event or { events }, fn). One frame for the whole
-- addon; handlers run in the order they were added (toc load order), each
-- in a pcall, so one failing handler never stops the others and its error
-- lands in the debug log. fn(event, ...) gets the event name first.
-- =========================================================
do
    local frame = CreateFrame("Frame", "RetoldEventFrame")
    local handlers = {}

    function ns.On(events, fn)
        if type(events) == "string" then events = { events } end
        for _, ev in ipairs(events) do
            if not handlers[ev] then
                handlers[ev] = {}
                pcall(frame.RegisterEvent, frame, ev)
            end
            table.insert(handlers[ev], fn)
        end
    end

    frame:SetScript("OnEvent", function(_, event, ...)
        for _, fn in ipairs(handlers[event] or {}) do
            local ok, err = pcall(fn, event, ...)
            if not ok then ns.Debug("error", event .. ": " .. tostring(err)) end
        end
    end)

    -- 0.8.2: an event a player switches on and off (the detailed combat
    -- log). It lives on a second frame of the router, so a client that
    -- refuses it never touches the events above, and it is let go again
    -- the moment the switch goes off. ns.EventSwitch(ev, fn, on) returns
    -- true when the event is registered now.
    local opt = CreateFrame("Frame")
    local optFn = {}
    opt:SetScript("OnEvent", function(_, event, ...)
        local fn = optFn[event]
        if not fn then return end
        local ok, err = pcall(fn, event, ...)
        if not ok then ns.Debug("error", event .. ": " .. tostring(err)) end
    end)
    function ns.EventSwitch(ev, fn, on)
        optFn[ev] = fn
        if not on then
            pcall(opt.UnregisterEvent, opt, ev)
            return false
        end
        local ok = pcall(opt.RegisterEvent, opt, ev)
        if ok and opt.IsEventRegistered then
            local okR, is = pcall(opt.IsEventRegistered, opt, ev)
            if okR then ok = is and true or false end
        end
        return ok
    end
end

-- =========================================================
-- Looks (0.7.0): race, sex, class and the transmog appearance of every
-- visible slot (about 200 bytes), for the dressed stand-ins in story
-- scenes and shared books. No face, hair or skin: no addon can read them.
--   look = { v = 1, race, sex, class, slots = { [slot] = { a, s, i } }, at, src }
-- =========================================================
function ns.LookFromList(list, race, sex, class, src)
    if type(list) ~= "table" then return nil end
    local look = { v = 1, race = race, sex = sex, class = class, slots = {}, at = time and time() or 0, src = src }
    local n = 0
    for slot, info in pairs(list) do
        if type(slot) == "number" and type(info) == "table" then
            local a = ns.SafeNum(info.appearanceID)
            if a and a > 0 then
                look.slots[slot] = { a = a, s = ns.SafeNum(info.secondaryAppearanceID) or 0, i = ns.SafeNum(info.illusionID) or 0 }
                n = n + 1
            end
        end
    end
    if n == 0 then return nil end
    return look
end

local function UnitRaceSex(unit)
    local race = UnitRace and select(4, pcall(UnitRace, unit))
    local sex = UnitSex and ns.SafeNum(select(2, pcall(UnitSex, unit)))
    local class = UnitClass and select(3, pcall(UnitClass, unit))
    return ns.SafeNum(race), sex, ns.SafeStr(class)
end

-- A party member's look, right after their inspect (INSPECT_READY)
function ns.InspectLook(unit)
    if not (C_TransmogCollection and C_TransmogCollection.GetInspectItemTransmogInfoList) then return nil end
    local ok, list = pcall(C_TransmogCollection.GetInspectItemTransmogInfoList)
    if not ok then return nil end
    local race, sex, class = UnitRaceSex(unit)
    return ns.LookFromList(list, race, sex, class, "inspect")
end

-- Your own look: a hidden dressing model wears you for 3 seconds, then
-- reads what you show (transmog, hidden helm and cloak included).
do
    local reader, busy
    function ns.CapturePlayerLook(cb)
        if busy then return end
        if not reader then
            local ok, m = pcall(CreateFrame, "DressUpModel", nil, UIParent)
            if not ok or not m or not m.GetItemTransmogInfoList then reader = false return end
            m:SetSize(1, 1)
            m:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
            if m.SetAlpha then m:SetAlpha(0) end
            reader = m
        end
        if reader == false then return end
        busy = true
        reader:Show()
        pcall(reader.SetUnit, reader, "player")
        C_Timer.After(3, function()
            busy = false
            local ok, list = pcall(reader.GetItemTransmogInfoList, reader)
            reader:Hide()
            local race, sex, class = UnitRaceSex("player")
            local look = ok and ns.LookFromList(list, race, sex, class, "self") or nil
            if look and cb then pcall(cb, look) end
        end)
    end
end

-- 1.0.1: an item the game had to look up has arrived
ns.On("GET_ITEM_INFO_RECEIVED", function(_, id, ok)
    if ok ~= false then ns.ItemArrived(ns.SafeNum(id)) end
end)
