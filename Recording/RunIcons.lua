local ADDON_NAME, ns = ...

-- =========================================================
-- Run icons (0.8.0: split out of Runs.lua).

-- =========================================================
-- Adventure icons (0.6.6): our own icons in Media/Icons (0.8.1: painted
-- for Retold, cut by Dev/book/make_book_paint.py), so they look
-- the same on every client. Dungeons and raids
-- are keyed by instance ID (GetInstanceInfo), with a name match for old
-- runs; open world goes by the zone's terrain. A new zone is one line.
-- =========================================================
local ICON_DIR = "Interface\\AddOns\\Retold\\Media\\Icons\\"
ns.ICON_DIR = ICON_DIR
-- 0.6.7: a PNG needs its extension in the path (without it the client
-- looks for .blp and .tga only, and 0.6.6 showed empty squares)
local function Icon(key) return ICON_DIR .. key .. ".png" end

-- instance ID = { icon, name pattern (lowercase) }
local INSTANCE_ICONS = {
    [389] = { "ragefire", "ragefire" },
    [43]  = { "wailing", "wailing caverns" },
    [36]  = { "deadmines", "deadmines" },
    [33]  = { "shadowfang", "shadowfang" },
    [48]  = { "blackfathom", "blackfathom" },
    [34]  = { "stockade", "stockade" },
    [90]  = { "gnomeregan", "gnomeregan" },
    [47]  = { "razorfen_kraul", "razorfen kraul" },
    [129] = { "razorfen_downs", "razorfen downs" },
    [189] = { "scarlet", "scarlet" },
    [70]  = { "uldaman", "uldaman" },
    [209] = { "zulfarrak", "zul'farrak" },
    [349] = { "maraudon", "maraudon" },
    [109] = { "sunken_temple", "sunken temple" },
    [230] = { "blackrock_depths", "blackrock depths" },
    [229] = { "blackrock_spire", "blackrock spire" },
    [429] = { "dire_maul", "dire maul" },
    [289] = { "scholomance", "scholomance" },
    [329] = { "stratholme", "stratholme" },
    [409] = { "molten_core", "molten core" },
    [249] = { "onyxia", "onyxia" },
    -- 0.8.1 fix part 4: the raids that open on Forever
    [309] = { "zulgurub", "zul'gurub" },
    [469] = { "blackwing", "blackwing lair" },
    [509] = { "ruins_aq", "ruins of ahn'qiraj" },
    [531] = { "temple_aq", "temple of ahn'qiraj" },
    [533] = { "naxxramas", "naxxramas" },
}

-- 0.8.1 fix part 4: Forever's own dungeons, known by a piece of their
-- name only (their instance IDs are not known yet; the debug log names
-- each one the first time it is seen, see NoIcon below)
local NAME_ICONS = {
    { "dalaran", "dalaran" }, { "excavation", "excavation" }, { "lordaeron", "lordaeron" },
    { "thanes", "thanes" }, { "drowned", "drowned" }, { "blackmaw", "blackmaw" },
    { "alcaz", "alcaz" }, { "shaper", "shaper" }, { "kroldok", "krol'dok" },
}

-- open-world zone (lowercase) = terrain icon; other zones get "journey"
local ZONE_TERRAIN = {
    ["orgrimmar"] = "capital_horde", ["thunder bluff"] = "capital_horde", ["undercity"] = "capital_horde",
    ["stormwind city"] = "capital_alliance", ["ironforge"] = "capital_alliance", ["darnassus"] = "capital_alliance",
    ["booty bay"] = "coast", ["ratchet"] = "coast", ["gadgetzan"] = "desert", ["everlook"] = "snow",
    ["durotar"] = "desert", ["tanaris"] = "desert", ["silithus"] = "desert", ["desolace"] = "desert",
    ["badlands"] = "desert", ["blasted lands"] = "desert",
    ["the barrens"] = "plains", ["mulgore"] = "plains", ["westfall"] = "plains", ["arathi highlands"] = "plains",
    ["hillsbrad foothills"] = "plains",
    ["elwynn forest"] = "forest", ["ashenvale"] = "forest", ["teldrassil"] = "forest", ["duskwood"] = "forest",
    ["tirisfal glades"] = "forest", ["silverpine forest"] = "forest", ["feralas"] = "forest", ["felwood"] = "forest",
    ["moonglade"] = "forest", ["the hinterlands"] = "forest", ["western plaguelands"] = "forest",
    ["eastern plaguelands"] = "forest",
    ["stranglethorn vale"] = "jungle", ["un'goro crater"] = "jungle",
    ["dun morogh"] = "snow", ["winterspring"] = "snow", ["alterac mountains"] = "snow",
    ["swamp of sorrows"] = "swamp", ["dustwallow marsh"] = "swamp", ["wetlands"] = "swamp",
    ["loch modan"] = "mountains", ["redridge mountains"] = "mountains", ["stonetalon mountains"] = "mountains",
    ["thousand needles"] = "mountains", ["searing gorge"] = "mountains", ["burning steppes"] = "mountains",
    ["deadwind pass"] = "mountains",
    ["darkshore"] = "coast", ["azshara"] = "coast", ["bloodmyst isle"] = "coast",
}

-- 0.8.1 part 3: a place with no icon of its own gets the generic
-- dungeon, raid or open-world one, and says so once a session in the
-- debug log ("no place icon: [name] (instance ID)"), so new Forever
-- dungeons and raids get their own in the next version
local function NoIcon(adv, generic)
    local name = ns.SafeStr(adv.instanceName) or ns.SafeStr(adv.zone) or ns.SafeStr(adv.title) or "?"
    local id = tonumber(adv.instanceID)
    if ns.Unknown then ns.Unknown("place icon", name .. (id and (" (" .. id .. ")") or "")) end
    return Icon(generic)
end

-- The key of a dungeon or raid's own icon, by its instance ID or name
-- (nil when it has none)
function ns.InstanceIconKey(instanceID, name)
    local byId = INSTANCE_ICONS[tonumber(instanceID) or -1]
    if byId then return byId[1] end
    local hay = tostring(name or ""):lower()
    if hay == "" then return nil end
    -- (the longest name first: "temple of ahn'qiraj" before a shorter one
    -- inside it)
    local best, bestLen
    for _, e in pairs(INSTANCE_ICONS) do
        if hay:find(e[2], 1, true) and (not bestLen or #e[2] > bestLen) then best, bestLen = e[1], #e[2] end
    end
    if best then return best end
    for _, e in ipairs(NAME_ICONS) do
        if hay:find(e[2], 1, true) then return e[1] end
    end
    return nil
end

-- The run's icon: its dungeon or raid, else the open-world terrain (0.8.1
-- fix part 4: an open-world run of no known terrain shows the road and
-- its bridge, "journey"; the old globe showed the real Earth)
function ns.GetAdventureIcon(adv)
    if not adv then return Icon("journey") end
    local byId = INSTANCE_ICONS[tonumber(adv.instanceID) or -1]
    if byId then return Icon(byId[1]) end
    local hay = ((adv.instanceName or "") .. " " .. (adv.zone or "") .. " " .. (adv.title or "")):lower()
    if adv.kind == "dungeon" or adv.kind == "raid" or adv.instanceID then
        local key = ns.InstanceIconKey(nil, hay)
        if key then return Icon(key) end
        -- 0.8.2: a "dungeon" run that never got its instance (an early
        -- recording in a city) takes its zone's picture before the plain one
        local zone = (ns.SafeStr(adv.zone) or ""):lower():match("^%s*(.-)%s*$")
        key = ZONE_TERRAIN[zone] or ZONE_TERRAIN[zone:match("^(.-)%s+%-") or ""]
        if key then return Icon(key) end
        return NoIcon(adv, adv.kind == "raid" and "raid" or "dungeon")
    end
    -- 0.7.0: the zone (also "Zone - Subzone"), else the first place the
    -- run went, else its title (ns.ZoneTerrain in SceneData.lua)
    local zone = (ns.SafeStr(adv.zone) or ""):lower():match("^%s*(.-)%s*$")
    local key = ZONE_TERRAIN[zone] or (ns.ZoneTerrain and ns.ZoneTerrain(zone))
    if not key and ns.ZoneTerrain then
        for _, pl in ipairs(type(adv.places) == "table" and adv.places or {}) do
            key = ns.ZoneTerrain(type(pl) == "table" and (pl.name or pl.zone) or pl)
            if key then break end
        end
        key = key or ns.ZoneTerrain(adv.title)
    end
    if not key and zone ~= "" then return NoIcon(adv, "journey") end
    return Icon(key or "journey")
end

-- Our icons carry their own frame, so they show whole; game icons are
-- trimmed of their built-in border
function ns.IconCoords(path)
    if type(path) == "string" and path:find(ICON_DIR, 1, true) == 1 then return 0, 1, 0, 1 end
    return 0.08, 0.92, 0.08, 0.92
end
