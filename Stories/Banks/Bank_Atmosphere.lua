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

    -- before a run of routine bosses: the place goes on
    ["bridge.inside"] = { need = { "inside", "montage" }, lines = {
        "There was more of the place ahead.", "The way went on.", "They pressed on." } },
    ["bridge.deadmines"] = { need = { "place:deadmines", "inside", "montage" }, lines = {
        "The tunnels ran on, one working after another.", "Past that the mine opened out again, and went on." } },
    ["bridge.blackfathom deeps"] = { need = { "place:blackfathom deeps", "inside", "montage" }, lines = {
        "The drowned halls went on, pool after pool.", "Beyond lay more wet stone and more of the old temple." } },
    ["bridge.shadowfang keep"] = { need = { "place:shadowfang keep", "inside", "montage" }, lines = {
        "The keep went on, hall after hall and stair after stair.", "There were more halls beyond, and more stairs." } },
}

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
