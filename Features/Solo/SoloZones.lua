-- The solo volumes' zone table (1.4): for every zone of the way map's atlas
-- (Features/Way/WayAtlas.lua, the entries from 1411 on), what kind of place it
-- is, so a volume never opens for a city or the battleground. Data only, keyed
-- by the game's uiMapID.
--
--   kind   "zone" (a volume may open here), "city" (never), "bg" (the battleground, never)
--   name   for readers of this file; never shown to a player
--   biome  FIRST DRAFT, for the art list: which drawn banner the zone would take
--   lv     FIRST DRAFT, { low, high }, the levels a zone is made for (the four
--          Forever zones as the architect listed them, to be checked in play)
--
-- Moonglade (1450) stands as a city. A map id with no row is "not a volume
-- zone" until it is given one; a scenario fails if the atlas holds a zone
-- this table does not.
local ADDON, ns = ...

ns.SOLO_ZONES = {
    [1411] = { kind = "zone", name = "Durotar", biome = "badlands", lv = { 1, 10 } },
    [1412] = { kind = "zone", name = "Mulgore", biome = "savanna", lv = { 1, 10 } },
    [1413] = { kind = "zone", name = "The Barrens", biome = "savanna", lv = { 10, 25 } },
    [1416] = { kind = "zone", name = "Alterac Mountains", biome = "mountains", lv = { 30, 40 } },
    [1417] = { kind = "zone", name = "Arathi Highlands", biome = "farmland", lv = { 30, 40 } },
    [1418] = { kind = "zone", name = "Badlands", biome = "badlands", lv = { 35, 45 } },
    [1419] = { kind = "zone", name = "Blasted Lands", biome = "volcanic", lv = { 45, 55 } },
    [1420] = { kind = "zone", name = "Tirisfal Glades", biome = "haunted_forest", lv = { 1, 10 } },
    [1421] = { kind = "zone", name = "Silverpine Forest", biome = "haunted_forest", lv = { 10, 20 } },
    [1422] = { kind = "zone", name = "Western Plaguelands", biome = "plaguelands", lv = { 51, 58 } },
    [1423] = { kind = "zone", name = "Eastern Plaguelands", biome = "plaguelands", lv = { 53, 60 } },
    [1424] = { kind = "zone", name = "Hillsbrad Foothills", biome = "farmland", lv = { 20, 30 } },
    [1425] = { kind = "zone", name = "The Hinterlands", biome = "forest", lv = { 40, 50 } },
    [1426] = { kind = "zone", name = "Dun Morogh", biome = "snow", lv = { 1, 10 } },
    [1427] = { kind = "zone", name = "Searing Gorge", biome = "volcanic", lv = { 43, 50 } },
    [1428] = { kind = "zone", name = "Burning Steppes", biome = "volcanic", lv = { 50, 58 } },
    [1429] = { kind = "zone", name = "Elwynn Forest", biome = "farmland", lv = { 1, 10 } },
    [1430] = { kind = "zone", name = "Deadwind Pass", biome = "haunted_forest", lv = { 55, 60 } },
    [1431] = { kind = "zone", name = "Duskwood", biome = "haunted_forest", lv = { 18, 30 } },
    [1432] = { kind = "zone", name = "Loch Modan", biome = "mountains", lv = { 10, 20 } },
    [1433] = { kind = "zone", name = "Redridge Mountains", biome = "farmland", lv = { 15, 25 } },
    [1434] = { kind = "zone", name = "Stranglethorn Vale", biome = "jungle", lv = { 30, 45 } },
    [1435] = { kind = "zone", name = "Swamp of Sorrows", biome = "swamp", lv = { 35, 45 } },
    [1436] = { kind = "zone", name = "Westfall", biome = "farmland", lv = { 10, 20 } },
    [1437] = { kind = "zone", name = "Wetlands", biome = "swamp", lv = { 20, 30 } },
    [1438] = { kind = "zone", name = "Teldrassil", biome = "forest", lv = { 1, 10 } },
    [1439] = { kind = "zone", name = "Darkshore", biome = "coast", lv = { 10, 20 } },
    [1440] = { kind = "zone", name = "Ashenvale", biome = "forest", lv = { 18, 30 } },
    [1441] = { kind = "zone", name = "Thousand Needles", biome = "canyon", lv = { 25, 35 } },
    [1442] = { kind = "zone", name = "Stonetalon Mountains", biome = "mountains", lv = { 15, 27 } },
    [1443] = { kind = "zone", name = "Desolace", biome = "desert", lv = { 30, 40 } },
    [1444] = { kind = "zone", name = "Feralas", biome = "jungle", lv = { 40, 50 } },
    [1445] = { kind = "zone", name = "Dustwallow Marsh", biome = "swamp", lv = { 35, 45 } },
    [1446] = { kind = "zone", name = "Tanaris", biome = "desert", lv = { 40, 50 } },
    [1447] = { kind = "zone", name = "Azshara", biome = "coast", lv = { 45, 55 } },
    [1448] = { kind = "zone", name = "Felwood", biome = "felwood", lv = { 48, 55 } },
    [1449] = { kind = "zone", name = "Un'Goro Crater", biome = "jungle", lv = { 48, 55 } },
    [1450] = { kind = "city", name = "Moonglade" },
    [1451] = { kind = "zone", name = "Silithus", biome = "desert", lv = { 55, 60 } },
    [1452] = { kind = "zone", name = "Winterspring", biome = "snow", lv = { 55, 60 } },
    [1453] = { kind = "city", name = "Stormwind City" },
    [1454] = { kind = "city", name = "Orgrimmar" },
    [1455] = { kind = "city", name = "Ironforge" },
    [1456] = { kind = "city", name = "Thunder Bluff" },
    [1457] = { kind = "city", name = "Darnassus" },
    [1458] = { kind = "city", name = "Undercity" },
    [2482] = { kind = "zone", name = "Mount Hyjal", biome = "forest", lv = { 55, 60 } },
    [2521] = { kind = "zone", name = "Zephras Isle", biome = "coast", lv = { 1, 12 } },
    [2524] = { kind = "bg", name = "Darkspear Islands" },
    [2548] = { kind = "zone", name = "Riverglades", biome = "swamp", lv = { 35, 45 } },
    [2652] = { kind = "zone", name = "Shen'dralas", biome = "forest", lv = { 41, 45 } },
}

-- The row of a map id, or nil where the table has none
function ns.SoloZone(mapId)
    if type(mapId) ~= "number" then return nil end
    return ns.SOLO_ZONES[mapId]
end

-- "zone", "city" or "bg", or nil where the table has no row
function ns.SoloZoneKind(mapId)
    local z = ns.SoloZone(mapId)
    return z and z.kind or nil
end
