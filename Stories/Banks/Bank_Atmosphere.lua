-- Retold - Banks/Bank_Atmosphere.lua (1.1.0, writer overhaul phase 4)
-- What a place is like, for the built-in writer: one sentence after a
-- book's opening, one when the road reaches a new land, one before a
-- run of routine bosses. Data only, one table per language; the writer
-- picks through pen.Bank (the Run-ID seed and the cooldown ring).
--
-- Every group declares what it needs (`need`); the writer says a line
-- only when it holds each of those facts:
--   "place:<key>"   the place, keyed as in PlaceWords.lua (lower case,
--                   no leading "the"; a land for "Land - Village")
--   "dawn" "day" "dusk" "night"   the run's own time of day (dayPart),
--                   and only under the open sky ("outdoors")
--   "outdoors"      the open world      "inside"   a place under a roof
--   "montage"       a run of routine bosses follows
-- Rules for a line:
--  * the time of day only as light: lanterns, torches and shadows at
--    night, long shadows at dusk, cold first light at dawn;
--  * NEVER weather that comes and goes: no rain, storm, thunder, wind,
--    fog or falling snow. Only what a place always is: the lying snow
--    of Dun Morogh, the gloom of Duskwood, the mist of Darkshore
--    (Atmosphere.STATIC names those places, the tests hold the rest to it);
--  * no moon and no stars (nobody logged the sky);
--  * nothing the party did or felt, no numbers, no game words.
-- A new place is one more group; a place with no group gets the plain
-- line of its time of day, or nothing.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    -- the time of day under the open sky, any land
    ["time.dawn"] = { need = { "outdoors", "dawn" }, lines = {
        "The first light was thin and cold.", "It was early, and the light was still grey.", "Day was only just breaking over the road." } },
    ["time.dusk"] = { need = { "outdoors", "dusk" }, lines = {
        "The shadows were long by then.", "The light was going, and every shadow lay long across the road.", "It was the last hour of light." } },
    ["time.night"] = { need = { "outdoors", "night" }, lines = {
        "It was dark, and what light there was came from lanterns.", "The road was all shadow beyond the lantern light.",
        "Night lay over the road, and every shadow was deep." } },

    -- under a roof: the same at any hour
    ["place.deadmines"] = { need = { "place:deadmines", "inside" }, lines = {
        "Old timbers held up the dark down there, and the rails still ran on into it.",
        "Below, the tunnels were shored with old beams and lit by the Defias' own lamps.",
        "The mine went on under the hills, gallery after gallery." } },
    ["place.blackfathom deeps"] = { need = { "place:blackfathom deeps", "inside" }, lines = {
        "Water stood in the old halls, and the stone was green with it.",
        "The temple had been under the sea for a long time, and it showed on every wall.",
        "Down there the carved stone was wet and the pools were deep." } },
    ["place.shadowfang keep"] = { need = { "place:shadowfang keep", "inside" }, lines = {
        "The keep was cold stone and narrow stairs, with little light in it.",
        "Its halls were dark, and its courtyards were not much brighter.",
        "Inside the walls the torches were few and the shadows many." } },
    ["place.wailing caverns"] = { need = { "place:wailing caverns", "inside" }, lines = {
        "The caves were green and wet, and overgrown far past any sunlight.",
        "Things grew thick down there, where nothing should have grown at all." } },
    ["place.ragefire chasm"] = { need = { "place:ragefire chasm", "inside" }, lines = {
        "The rock glowed red where the fire ran under it.", "It was hot down there, and the only light came from the fire in the rock." } },
    ["place.stockade"] = { need = { "place:stockade", "inside" }, lines = {
        "The cells stood open all along the corridors.", "It was all bars, low ceilings and torchlight." } },
    ["place.gnomeregan"] = { need = { "place:gnomeregan", "inside" }, lines = {
        "The machines still ran down there with nobody left to mind them.", "The halls were brass and iron, and the air was foul." } },
    ["place.scarlet monastery"] = { need = { "place:scarlet monastery", "inside" }, lines = {
        "Red banners hung in every hall.", "The cloisters were swept and silent, and red hung from every wall." } },
    ["place.razorfen kraul"] = { need = { "place:razorfen kraul", "inside" }, lines = {
        "Great thorns arched over every path.", "The way wound under thorns as thick as trees." } },
    ["place.hall of thanes"] = { need = { "place:hall of thanes", "inside" }, lines = {
        "The dead kings lay in stone on either side.", "It was a place of old stone and older names." } },

    -- lands, by day or at any hour
    ["place.elwynn forest"] = { need = { "place:elwynn forest", "outdoors" }, lines = {
        "The woods were green and old, and the road through them was a good one.", "Tall trees stood close on both sides of the road." } },
    ["place.elwynn forest.night"] = { need = { "place:elwynn forest", "outdoors", "night" }, lines = {
        "Under the trees it was black, and the lanterns of the road stood far apart.", "The woods were all shadow at that hour, but for a lantern here and there." } },
    ["place.westfall"] = { need = { "place:westfall", "outdoors" }, lines = {
        "The fields lay yellow and untended, with farmhouses standing empty.", "It was open farmland, dry and gone to seed." } },
    ["place.westfall.night"] = { need = { "place:westfall", "outdoors", "night" }, lines = {
        "The empty farms were dark, and only the watch fires showed.", "No lamp burned in the farmhouses, and the fields were black around them." } },
    ["place.dun morogh"] = { need = { "place:dun morogh", "outdoors" }, lines = {
        "Snow lay on everything there, as it always does.", "The valleys were white, and the pines stood dark against them.",
        "The snow there never leaves, and the road was a track through it." } },
    ["place.dun morogh.night"] = { need = { "place:dun morogh", "outdoors", "night" }, lines = {
        "The snow kept a little light even then, and the pines were black against it.", "Lantern light lay yellow on the snow." } },
    ["place.coldridge valley"] = { need = { "place:coldridge valley", "outdoors" }, lines = {
        "The valley was white from end to end, shut in by the mountains.", "Snow lay deep there, as it does all year." } },
    ["place.redridge mountains"] = { need = { "place:redridge mountains", "outdoors" }, lines = {
        "The hills were red rock and dry grass above the lake.", "Red cliffs stood over the road, and the lake lay below them." } },
    ["place.redridge mountains.dusk"] = { need = { "place:redridge mountains", "outdoors", "dusk" }, lines = {
        "The red hills threw long shadows down toward the lake.", "The last light lay red on the hills, and the shadows were long." } },
    ["place.ashenvale"] = { need = { "place:ashenvale", "outdoors" }, lines = {
        "The forest was old, and the light under it was dim and purple.", "Great trees closed over the road, and it was dusk beneath them at any hour." } },
    ["place.darkshore"] = { need = { "place:darkshore", "outdoors" }, lines = {
        "Mist lay along the shore, as it does there, and the trees stood grey in it.", "It was a grey coast of old ruins and wet sand." } },
    ["place.duskwood"] = { need = { "place:duskwood", "outdoors" }, lines = {
        "It is never properly day in that wood.", "The gloom under those trees does not lift, whatever the hour." } },
    ["place.loch modan"] = { need = { "place:loch modan", "outdoors" }, lines = {
        "The lake lay wide between the hills.", "The road ran through hills of pine down to the water." } },
    ["place.barrens"] = { need = { "place:barrens", "outdoors" }, lines = {
        "The land was flat, dry and wide open in every direction.", "It was yellow grass and red earth as far as anyone could see." } },
    ["place.durotar"] = { need = { "place:durotar", "outdoors" }, lines = {
        "The land was red rock and dust, with little growing in it.", "It was a hard, dry country of red canyons." } },
    ["place.mulgore"] = { need = { "place:mulgore", "outdoors" }, lines = {
        "The grass ran green and open to the foot of the mesas.", "It was wide green plain under tall mesas." } },
    ["place.tirisfal glades"] = { need = { "place:tirisfal glades", "outdoors" }, lines = {
        "The trees were grey and the grass was sick.", "Nothing there looked well, not the woods and not the ground." } },
    ["place.silverpine forest"] = { need = { "place:silverpine forest", "outdoors" }, lines = {
        "The pines stood dark and close.", "It was a dim country of tall pines and old graves." } },
    ["place.teldrassil"] = { need = { "place:teldrassil", "outdoors" }, lines = {
        "The woods there grow on the boughs of the great tree, and the light is soft.", "Everything was green and violet under the great boughs." } },
    ["place.stonetalon mountains"] = { need = { "place:stonetalon mountains", "outdoors" }, lines = {
        "The road climbed between high grey peaks.", "It was steep country, all rock and narrow paths." } },
    ["place.wetlands"] = { need = { "place:wetlands", "outdoors" }, lines = {
        "The ground was more water than land.", "The road ran on banks between pools and reeds." } },
    ["place.stranglethorn vale"] = { need = { "place:stranglethorn vale", "outdoors" }, lines = {
        "The jungle stood thick on both sides of the road.", "It was green, close and loud with beasts." } },
    -- (1.3 road) the lands of the forties and fifties, by day and by night
    ["place.tanaris"] = { need = { "place:tanaris", "outdoors" }, lines = {
        "Pale sand and bleached bones stretched out across the desert wastes.",
        "Heat shimmered off the dunes as the road wound between scattered ruins." } },
    ["place.tanaris.night"] = { need = { "place:tanaris", "outdoors", "night" }, lines = {
        "The dunes went cold as soon as darkness fell, and the dark sat heavy over the wastes.",
        "Only the faint glow of distant campfires broke the blackness across the sand." } },
    ["place.un'goro crater"] = { need = { "place:un'goro crater", "outdoors" }, lines = {
        "Steam rose from warm pools beneath giant ferns and towering cliffs.",
        "The basin was thick with jungle growth and the heavy tread of massive beasts." } },
    ["place.un'goro crater.night"] = { need = { "place:un'goro crater", "outdoors", "night" }, lines = {
        "Thick shadows settled between the giant ferns while distant beast cries echoed off the crater walls.",
        "Warm vapor hung low in the dark over the tangled trails." } },
    ["place.feralas"] = { need = { "place:feralas", "outdoors" }, lines = {
        "Ancient trees crowded the overgrown road in deep green shade.",
        "Moss-draped ruins stood half-swallowed by the wilds on either side." } },
    ["place.feralas.night"] = { need = { "place:feralas", "outdoors", "night" }, lines = {
        "Night closed thick beneath the high canopy, leaving only narrow paths between the roots.",
        "The old ruins stood silent in the dark under towering boughs." } },
    ["place.winterspring"] = { need = { "place:winterspring", "outdoors" }, lines = {
        "Packed ice and frost covered the high passes in crisp, biting cold.",
        "White peaks rose above silent pine valleys and frozen lakes." } },
    ["place.winterspring.night"] = { need = { "place:winterspring", "outdoors", "night" }, lines = {
        "The frozen valley lay silent in the dark, every breath hanging white in the cold air.",
        "Shadows stretched long across the packed snow between the dark pines." } },
    ["place.hillsbrad foothills"] = { need = { "place:hillsbrad foothills", "outdoors" }, lines = {
        "Green hills rolled down toward the coast past old farms and contested walls.",
        "The road wound through open pastureland between rival outposts." } },
    ["place.hillsbrad foothills.night"] = { need = { "place:hillsbrad foothills", "outdoors", "night" }, lines = {
        "Darkness settled over the rolling hills, with only scattered watchfires marking the road.",
        "The fields and farmsteads lay quiet under the night chill." } },
    ["place.arathi highlands"] = { need = { "place:arathi highlands", "outdoors" }, lines = {
        "Wide, rocky plains stretched between ancient stone circles and old walls.",
        "The road cut straight across open ground with little cover to spare." } },
    ["place.arathi highlands.night"] = { need = { "place:arathi highlands", "outdoors", "night" }, lines = {
        "The open highlands went dark and still, the old stone ruins barely visible beside the road.",
        "Shadow swallowed the wide plain from ridge to ridge." } },
    ["place.western plaguelands"] = { need = { "place:western plaguelands", "outdoors" }, lines = {
        "Dead trees and ruined farmsteads stood quiet under a pale, ash-gray sky.",
        "The road passed empty fields and crumbling towers scarred by blight." } },
    ["place.western plaguelands.night"] = { need = { "place:western plaguelands", "outdoors", "night" }, lines = {
        "A chill silence hung over the blighted fields once darkness fell.",
        "Ruined walls and skeletal trees loomed beside the empty road." } },
    ["place.eastern plaguelands"] = { need = { "place:eastern plaguelands", "outdoors" }, lines = {
        "Scarred earth and twisted fungal towers marked a land long given over to blight.",
        "Every mile of the road passed ruins left behind by the Scourge." } },
    ["place.eastern plaguelands.night"] = { need = { "place:eastern plaguelands", "outdoors", "night" }, lines = {
        "Darkness turned the ruined towers into jagged shadows across the plagued road.",
        "Nothing stirred in the dead hush that settled over the blighted wastes." } },
    ["place.burning steppes"] = { need = { "place:burning steppes", "outdoors" }, lines = {
        "Black rock and glowing cracks cut across the ash-choked plain beneath the mountain.",
        "Heat rose from the scorched ground along every stretch of the road." } },
    ["place.burning steppes.night"] = { need = { "place:burning steppes", "outdoors", "night" }, lines = {
        "Rivers of ember and molten rock lit the dark beneath the jagged crags.",
        "Red light flickered off the black stone as night fell over the steppes." } },
    ["place.swamp of sorrows"] = { need = { "place:swamp of sorrows", "outdoors" }, lines = {
        "Dark water and tangled roots crowded every step of the sunken trail.",
        "The road clung to narrow strips of solid ground through the mire." } },
    ["place.swamp of sorrows.night"] = { need = { "place:swamp of sorrows", "outdoors", "night" }, lines = {
        "Black mire and heavy shadows closed in around the narrow path after dusk.",
        "Still water reflected the dark shapes of twisted swamp trees." } },

    -- before a run of routine bosses: the place goes on
    ["bridge.inside"] = { need = { "inside", "montage" }, lines = {
        "There was more of the place ahead.", "The way went on.", "They pressed on." } },
    ["bridge.deadmines"] = { need = { "place:deadmines", "inside", "montage" }, lines = {
        "The tunnels ran on, one working after another.", "Past that the mine opened out again, and went on." } },
    ["bridge.blackfathom deeps"] = { need = { "place:blackfathom deeps", "inside", "montage" }, lines = {
        "The drowned halls went on, pool after pool.", "Beyond lay more wet stone and more of the old temple." } },
    ["bridge.shadowfang keep"] = { need = { "place:shadowfang keep", "inside", "montage" }, lines = {
        "The keep went on, hall after hall and stair after stair.", "There were more halls beyond, and more stairs." } },

    -- (1.3, the new first page, instance runs) what a room looks like: told once, when the
    -- recorded sub-zone of the night puts the party in it. Looks only: nothing the party did
    -- or felt, no creature, no ability, no weather (Atmosphere.ROOMS maps the sub-zone names)
    ["room.blackfathom deeps.pool"] = { need = { "place:blackfathom deeps", "inside", "room:pool" }, lines = {
        "The pool lay dark and still, and the stone around it was slick.",
        "A wide pool took up most of the hall, and the old walls stood green around it.",
        "The water of the pool was dark, and its edge was slick underfoot." } },
    ["room.blackfathom deeps.shrine"] = { need = { "place:blackfathom deeps", "inside", "room:shrine" }, lines = {
        "The shrine was small and old, and the water had been in it a long time.",
        "Worn carvings climbed the walls of the shrine, green with age.",
        "The old shrine stood half drowned, its stone worn soft." } },
    ["room.blackfathom deeps.ruins"] = { need = { "place:blackfathom deeps", "inside", "room:ruins" }, lines = {
        "Broken stone lay about the ruins, and what still stood was green with damp.",
        "The ruins were all broken arches and wet stone.",
        "Fallen masonry lay in heaps, and the walls leaned in." } },
    ["room.blackfathom deeps.sanctum"] = { need = { "place:blackfathom deeps", "inside", "room:sanctum" }, lines = {
        "Candles burned in the sanctum, and their light shook on the wet walls.",
        "The sanctum was lit by candles, and by little else.",
        "Candlelight lay yellow on the stone, and the rest was dark." } },
    ["room.blackfathom deeps.lair"] = { need = { "place:blackfathom deeps", "inside", "room:lair" }, lines = {
        "The lair was one vast cavern, and the dark in it was deep.",
        "The lair floor was wet rock, and the roof was lost in the dark.",
        "The lair opened out wide and black, and the water in it lay very still." } },
}

-- (1.4) fixed physical features of the mid and high lands and of the dungeons that had no line
-- of their own: what is always there, never weather, never a feeling. A place with two keys
-- (the game names it either way) shares its lines.
local function Place(inside, keys, lines)
    for _, key in ipairs(keys) do
        enUS["place." .. key] = { need = { "place:" .. key, inside and "inside" or "outdoors" }, lines = lines }
    end
end
Place(false, { "thousand needles" }, { "Pale salt flats and tall stone spires rising sheer from the canyon floor.",
    "Wide canyon floors lay far below the flat-topped mesas." })
Place(false, { "desolace" }, { "Grey dust, dry scrub, and bleached kodo ribs laid across wide stone.",
    "Dry riverbeds wound between low grey hills and old stone ruins." })
Place(false, { "dustwallow marsh" }, { "Black bog water, tangled mangrove roots, and sunken timber boardwalks.",
    "Reeds and shallow channels spread around a few raised patches of dry ground." })
Place(false, { "azshara" }, { "Red-leafed trees, shattered white pillars, and high cliffs over the sea.",
    "Broken stone stairways ran down the cliffs toward the shore." })
Place(false, { "felwood" }, { "Twisted black trunks, green-stained pools, and roots split across the track.",
    "Dark soil and bare roots ran under a thick canopy of black branches." })
Place(false, { "moonglade" }, { "Still lake water ringed by ancient pines and quiet stone arches.",
    "Quiet water lay beside a ring of old stone, under tall pines." })
Place(false, { "silithus" }, { "Cracked red sand, hollow insect mounds, and broken granite towers.",
    "Wide dunes of red sand ran up against hard ridges of broken rock." })
Place(false, { "alterac mountains" }, { "Steep slate ridges, broken stone walls, and high narrow passes.",
    "Narrow ledges ran between steep ridges and the ruined walls above." })
Place(false, { "badlands" }, { "Red-brown mesas, dry gulleys, and parched gravel flats.",
    "Red stone canyons cut deep between flat, dry plateaus." })
Place(false, { "searing gorge" }, { "Black basalt shelves, iron chains, and ash-choked pits cut into the rock.",
    "Black walls of rock closed in over a deep, ash-covered gorge." })
Place(false, { "blasted lands" }, { "Cracked crimson earth, jagged black stone, and dead scrub.",
    "Rust-red ground ran out to a wall of jagged black rock." })
Place(false, { "deadwind pass" }, { "Narrow grey gorges, leafless trunks, and bare rock beneath a high tower.",
    "Bare stone cliffs closed in over a narrow road and a lone tower." })
Place(false, { "hinterlands" }, { "Steep pine ridges, terraced stone ruins, and moss-hung ledges.",
    "Mossy terraces and old stone steps climbed the wooded ridges." })
Place(true, { "stormwind stockade" }, { "Iron-barred cells, damp stone corridors, and low vaulted ceilings.",
    "Rows of narrow cells opened off long, low corridors of grey stone." })
Place(true, { "razorfen downs" }, { "Tangled black briars coiled around sunken bone-strewn chambers.",
    "Bone-white tunnels wound under mounds of packed earth and thorn." })
Place(true, { "uldaman" }, { "Rough earthen tunnels giving way to carved stone halls and towering pillars.",
    "Carved stone halls opened off rough tunnels dug deep into the earth." })
Place(true, { "zul'farrak" }, { "Pale sand, stepped sandstone pyramids, and dry stone plazas.",
    "Sandstone steps climbed to the tops of the old pyramids." })
Place(true, { "maraudon" }, { "Cavernous purple rock, glowing crystal shelves, and subterranean waterfalls.",
    "Glowing crystals lit the rock walls above deep, still pools." })
Place(true, { "sunken temple", "temple of atal'hakkar" }, { "Half-drowned green stonework, mossy stairs, and ringed serpent carvings.",
    "Wide stone stairs led down through green, flooded halls." })
Place(true, { "blackrock depths" }, { "Iron bridges, basalt halls, and heavy forge stonework deep under the mountain.",
    "Great iron chains and stone bridges crossed the deep forge halls." })
Place(true, { "blackrock spire", "lower blackrock spire", "upper blackrock spire" }, { "High carved parapets, narrow stone ledges, and soot-darkened halls.",
    "Narrow stairs and stone parapets climbed through the soot-black halls." })
Place(true, { "dire maul" }, { "Cracked marble plazas, overgrown columns, and tall vaulted galleries.",
    "Tall pillars and cracked marble stood among vines in the open courts." })
Place(true, { "ruins of lordaeron" }, { "Collapsed grey masonry, broken flagstones, and sunken crypt stairs.",
    "Fallen stone and sunken stairs led down into old crypts." })
Place(true, { "scholomance" }, { "Cold flagstones, iron-bound shelves, and cramped cellar rooms beneath the keep.",
    "Iron-bound shelves and cold stone cellars lay under the old keep." })
Place(true, { "stratholme" }, { "Cobblestone streets choked with rubble, shuttered timber fronts, and scorched stone.",
    "Rubble filled the cobbled streets between burned timber fronts." })

local Atmosphere = { enUS = enUS }
ns.NARRATOR_BANKS.atmosphere = Atmosphere

-- The places whose own, lasting nature a line may name (snow that never
-- melts, mist that never lifts): anywhere else such a word is invented
-- weather, and Dev/harness/scenarios/writer.lua fails on it
Atmosphere.STATIC = {
    ["dun morogh"] = { snow = true }, ["coldridge valley"] = { snow = true }, ["winterspring"] = { snow = true },
    ["alterac mountains"] = { snow = true }, ["darkshore"] = { mist = true }, ["duskwood"] = { gloom = true },
}
Atmosphere.WEATHER = { "rain", "storm", "thunder", "lightning", "wind", "gale", "breeze", "fog", "mist", "snow", "hail", "sleet",
    "drizzle", "downpour", "cloud", "overcast", "sunny", "sunshine", "moon", "star" }

-- sub-zone (lower case, no leading "the") to the look of the room it is, per place; the sub-zone
-- is the one the run itself recorded ([PLACE] Entered ...), never one written in by hand
Atmosphere.ROOMS = { ["blackfathom deeps"] = {
    ["pool of ask'ar"] = "pool", ["forgotten pool"] = "pool", ["drowned sacellum"] = "shrine",
    ["moonshrine ruins"] = "ruins", ["moonshrine sanctum"] = "sanctum", ["aku'mai's lair"] = "lair" } }
Atmosphere.ROOM_FIRST = { "lair", "sanctum", "pool", "shrine", "ruins" }   -- which looks a page takes first

Atmosphere.MOST = 2     -- such sentences in one book, at most

-- The facts a place and an hour give, for pen.Bank: { ["place:<key>"],
-- outdoors | inside, [dayPart] } (the hour only under the open sky)
function Atmosphere.Facts(place, world, dayPart)
    local key = tostring(place or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("^the%s+", "")
    key = key:match("^(.-)%s+%-%s+") or key
    key = key:gsub("^the%s+", "")
    local facts = { ["place:" .. key] = true, key = key }
    if world then
        facts.outdoors = true
        if dayPart == "dawn" or dayPart == "day" or dayPart == "dusk" or dayPart == "night" then facts[dayPart] = true end
    else
        facts.inside = true
    end
    return facts
end

-- One sentence for a place at an hour, or nil: a place once, and
-- Atmosphere.MOST of them in a book
local function Pick(pen, f, own)
    local hour = f.outdoors and (f.dawn and "dawn" or f.dusk and "dusk" or f.night and "night") or nil
    -- (zoneLine: this land's own sentence for this hour. It must not take
    -- the name of `own`, or the caller's word that the hour is told
    -- already is lost and the hour is said twice)
    local zoneLine = hour and pen.Bank("atmosphere", "place." .. f.key .. "." .. hour, f)
    if zoneLine then return zoneLine end
    -- (a place's plain line tells what is seen by daylight: at night
    -- only a line written for the night, else the hour alone)
    -- (own: the sentence before it has told the hour already)
    if hour == "night" then return not own and pen.Bank("atmosphere", "time.night", f) or nil end
    return pen.Bank("atmosphere", "place." .. f.key, f) or (hour and not own and pen.Bank("atmosphere", "time." .. hour, f)) or nil
end

function Atmosphere.Line(pen, place, world, dayPart, own)
    local f = Atmosphere.Facts(place, world, dayPart)
    pen.aired = pen.aired or { n = 0 }
    if pen.aired[f.key] or pen.aired.n >= Atmosphere.MOST then return nil end
    local s = Pick(pen, f, own)
    if s then pen.aired[f.key], pen.aired.n = true, pen.aired.n + 1 end
    return s
end

-- One sentence before a run of routine bosses in a place under a roof
function Atmosphere.Bridge(pen, place)
    local f = Atmosphere.Facts(place, false)
    f.montage = true
    pen.aired = pen.aired or { n = 0 }
    if pen.aired.bridge or pen.aired.n >= Atmosphere.MOST then return nil end
    local s = pen.Bank("atmosphere", "bridge." .. f.key, f) or pen.Bank("atmosphere", "bridge.inside", f)
    if s then pen.aired.bridge, pen.aired.n = true, pen.aired.n + 1 end
    return s
end

-- The look of a room by the sub-zone the run recorded: { key, line } or nil (a place or a
-- sub-zone with no room of its own tells nothing)
function Atmosphere.RoomKey(place, sub)
    local f = Atmosphere.Facts(place, false)
    local rooms = Atmosphere.ROOMS[f.key]
    local k = tostring(sub or ""):lower():gsub("^the%s+", "")
    return rooms and rooms[k] or nil
end
function Atmosphere.Room(pen, place, room)
    local f = Atmosphere.Facts(place, false)
    f["room:" .. tostring(room)] = true
    return pen.Bank("atmosphere", "room." .. f.key .. "." .. tostring(room), f)
end
