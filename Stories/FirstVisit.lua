local ADDON_NAME, ns = ...

-- =========================================================
-- THE FIRST VISIT (0.8.0, part 7): what the one-time hints remember, and
-- the example book the welcome shows (the guide's records are gone, 1.1.0).
--
-- A hint is one line shown on the page it belongs to until the player has
-- done the thing it speaks of (hints[key] = true, for each character).
--
-- The example book is made up and is NEVER saved: it lives in
-- ns.state.example while the welcome shows, and ns.GetStories / ns.FindStory
-- (Stories.lua) show it next to the real stories. A logout or a crash
-- leaves nothing behind, because it never was in the saved data.
-- =========================================================

-- Everything a new player meets for the first time comes again: the
-- welcome card (and with it the dormant time until Begin my chronicle),
-- the example book after it, and this character's one-time hints (for
-- testing the first run). Settings, stories and recordings are kept.
function ns.ResetFirstRun()
    if not RetoldDB then return end
    RetoldDB.setupDone, RetoldDB.setupShown, RetoldDB.welcomeDone, RetoldDB.welcomeTour = nil, nil, nil, nil
    ns.CharSet("setupVersion", nil)
    ns.CharSet("setupOffers", nil)
    ns.CharSet("hints", nil)
    ns.Debug("info", "first run reset: the welcome card comes again, Retold is dormant until Begin")
end

-- =========================================================
-- One-time hints
-- =========================================================
function ns.HintWanted(key)
    if not RetoldDB or not key then return false end
    local h = ns.CharGet("hints")
    return not (type(h) == "table" and h[key])
end

-- The player did the thing: the hint is retired for this character
function ns.HintDone(key)
    if not RetoldDB or not key then return end
    local h = ns.CharGet("hints")
    if type(h) ~= "table" then h = {} ns.CharSet("hints", h) end
    if not h[key] then
        h[key] = true
        ns.Notify("hintDone", key)
    end
end

-- =========================================================
-- The example book
-- =========================================================
ns.EXAMPLE_ID = "example"

-- 0.8.3 (the author, 3 Dec): a dungeon book, three short chapters on three
-- spreads, after a real Wailing Caverns run: a friend's old habit remembered
-- (Odwin never finishes an errand), a quiet hint (the gem stays where it
-- lay) and the payoff a chapter later. The reader is in it: the player's
-- own character stands in the middle of the party scene and in the tale.
-- Two friends are likeness figures (a race in a real outfit), two are plain
-- ink, as a real book draws friends it never saw up close; a note beside
-- the open book says so (UI_Guide.lua). The tale never says "he" or "she"
-- of you or of the two likenesses: they take your character's body.
--   In character it reads the same: it has no game terms.
-- {you} your character's first name, {youFull} the whole name, {c} its
-- class colour, {DRUID} and the like a class's colour (ns.CLASS_COLORS),
-- {date} the date.
local EXAMPLE_TEXT = [[
|cffffd100Title: The Gem Left Behind|r
|cff9e9e9eWailing Caverns | 52m | Screaming Gully, Crag of the Everliving|r
|cff9e9e9eDate: {date} | Party: {youFull}, Corwin Ashby, Odwin Marrow, Bonna Fairweather, Tumm Brightwater|r
|cff9e9e9eCover: An example book. Five friends go down into Wailing Caverns, and one gem stays behind.|r
|cff9e9e9eBack cover: This is an example, made up to show you how a book looks in your bookcase. Your own books are written from your own adventures: where you went, who was there and what your party said on the way.|r

|cffffd100Chapter 1: The Missing Tank|r
[emblem:cave]
The mouth of Wailing Caverns breathed damp and sulphur. |cff{MAGE}Bonna|r counted heads and frowned: no tank.
|cff{c}{you}|r asked what everyone was thinking:
"{line}"
A moment later |cff{WARRIOR}Corwin Ashby|r came running down the slope, still buckling his shield.
A few tunnels in, |cff{DRUID}Odwin|r dropped back a step:
"Sorry. I still haven't learned to cure poison."
|cff{c}{you}|r hid a smile. Growing up two doors from |cff{DRUID}Odwin|r had taught |cff{c}{you}|r one thing: |cff{DRUID}Odwin|r never finished an errand.

|cffffd100Chapter 2: Lord Cobrahn|r
[emblem:boss]
The serpent lord's chamber opened off a narrow ledge, and the cavern filled with venom and lightning. |cffDC143CLord Cobrahn|r fell in a storm of blows.
|cff{DRUID}Odwin|r was dry again:
"Give me a moment. Does someone have water?"
|cff{ROGUE}Tumm|r passed over a waterskin, and in the bustle nobody looked back at the serpent lord.
|cffDC143CLord Pythas|r and |cffDC143CLord Serpentis|r followed. |cff{MAGE}Bonna|r asked the way twice, and |cff{DRUID}Odwin|r pointed right both times.
Back in Cobrahn's chamber, his gem stayed where it lay.

|cffffd100Chapter 3: The Long Way Back|r
[emblem:loot]
Two serpent lords later, |cff{ROGUE}Tumm|r counted the gems in the pouch and went quiet:
"I never took Cobrahn's."
|cff{ROGUE}Tumm|r went back alone, through tunnels that had all looked the same the first time. A voice came down the passage a while later:
"Was he here? Because there is no body."
Nobody answered. |cffDC143CMutanus the Devourer|r fell without |cff{ROGUE}Tumm|r, who thanked them all for the run all the same.
Looking back: for once, it was not |cff{DRUID}Odwin|r who forgot something.

|cff9e9e9eBosses: 4 | Wipes: 1 | Deaths: 3|r
]]

-- The two likeness figures wear real outfits (items seen on Forever)
local ODWIN_GEAR = { 6473, 10410, 10413, 10412, 6449, 11853 }   -- the Fang's leathers
local BONNA_GEAR = { 14109, 5542, 4312, 2119 }                  -- a robe and linen
-- each friend's race, by your side (the game draws a likeness on your own
-- body, so a likeness is of your sex)
local RACES = {
    Alliance = { corwin = 1, odwin = 4, bonna = 7, tumm = 3 },   -- human, night elf, gnome, dwarf
    Horde    = { corwin = 2, odwin = 6, bonna = 5, tumm = 8 },   -- orc, tauren, undead, troll
}

local function Gear(ids)
    local out = {}
    for _, id in ipairs(ids) do out[#out + 1] = { link = "item:" .. id } end
    return out
end

-- Your character: name, class, race and sex (guarded; plain defaults)
local function You()
    local full = ns.PlayerName and ns.PlayerName() or "You"
    local first = tostring(full):match("^([^%s%-]+)") or "You"
    local _, classFile = nil, nil
    if UnitClass then _, classFile = UnitClass("player") end
    classFile = ns.SafeStr(classFile) or "WARRIOR"
    local race
    if UnitRace then local _, _, id = UnitRace("player") race = ns.SafeNum(id) end
    local sex = ns.SafeNum(UnitSex and UnitSex("player")) or 2
    local hex = ns.CLASS_COLORS[classFile] or "ffd100"
    local side = ns.SafeStr(UnitFactionGroup and UnitFactionGroup("player"))
    return { full = full, first = first, classFile = classFile, race = race, sex = sex, hex = hex,
        side = (side == "Horde") and "Horde" or "Alliance" }
end

-- 1.1.0: the line the welcome shows in the party's chat (drawn in the
-- study, never sent) and Chapter 1 quotes. ns.ExampleLine() gives your
-- character's first name and the line.
ns.EXAMPLE_LINE = "Has anyone seen our tank?"
function ns.ExampleLine()
    local ok, me = pcall(You)
    return (ok and me and me.first) or "You", ns.EXAMPLE_LINE
end

-- (the author 9 Dec) The example's finds: real Wailing Caverns drops by their
-- game ids, so their colour, icon and tooltip are the game's own. Facts
-- only: who took it, from which lord, its quality (all rare).
-- who: "you" or a friend's full name
local EXAMPLE_FINDS = {
    { plain = "[Venomstrike]", id = 6469, q = 3, cls = 2, who = "you", from = "Lord Serpentis" },
    { plain = "[Cobrahn's Grasp]", id = 6460, q = 3, cls = 4, who = "Corwin Ashby", from = "Lord Cobrahn" },
    { plain = "[Stinging Viper]", id = 6472, q = 3, cls = 2, who = "Odwin Marrow", from = "Lord Pythas" },
    { plain = "[Serpent's Shoulders]", id = 5404, q = 3, cls = 4, who = "Tumm Brightwater", from = "Lady Anacondra" },
}
-- ... and when each lord fell (minutes into the 52-minute run): the map
-- places them by name on the Wailing Caverns floor
local EXAMPLE_LORDS = { { "Lady Anacondra", 9 }, { "Lord Cobrahn", 21 }, { "Lord Pythas", 33 }, { "Lord Serpentis", 44 } }

local function ExampleFinds(me)
    local out = {}
    for _, f in ipairs(EXAMPLE_FINDS) do
        out[#out + 1] = { plain = f.plain, colored = f.plain, id = f.id, q = f.q, cls = f.cls,
            looter = f.who == "you" and me.full or f.who, source = "from " .. f.from }
    end
    return out
end

-- The run the example's map is drawn from (never saved, like the book):
-- the way in, each lord's pull and fall, the way out
local function ExampleMapRun(st)
    local t0 = st.startTime
    local function At(min, text) return "[" .. date("%H:%M:%S", t0 + min * 60) .. "] " .. text end
    local tl = { At(0, "Adventure began in Wailing Caverns") }
    for _, l in ipairs(EXAMPLE_LORDS) do
        tl[#tl + 1] = At(l[2] - 2, "[BOSS ENGAGED] " .. l[1])
        tl[#tl + 1] = At(l[2], "[BOSS KILL] " .. l[1] .. " after 1:50")
    end
    return { id = "example:map", example = true, kind = st.kind, zone = st.zone, instanceName = st.instanceName,
        title = st.title, participants = st.participants, bossKills = st.bossKills,
        startTime = st.startTime, endTime = st.endTime, duration = st.duration,
        startDate = st.startDate, endDate = st.endDate, fullTimeline = tl, status = "Completed" }
end

local function BuildExample()
    local now = time()
    local stamp = date("%Y-%m-%d %H:%M", now)
    local me = You()
    local race = RACES[me.side]
    local words = { date = stamp, youFull = me.full, you = me.first, c = me.hex, line = ns.EXAMPLE_LINE }
    for class, hex in pairs(ns.CLASS_COLORS) do words[class] = hex end
    local text = EXAMPLE_TEXT:gsub("{(%w+)}", words)
    local st = {
        id = ns.EXAMPLE_ID, example = true,
        -- (1.1.0: no Contents page: the welcome opens it at the party
        -- facing Chapter 1)
        noContents = true,
        kind = "dungeon", instanceName = "Wailing Caverns", zone = "Wailing Caverns",
        char = me.full,
        startDate = stamp, endDate = stamp, startTime = now - 52 * 60, endTime = now,
        duration = 52 * 60,
        importedAt = now, importedWith = ns.VERSION,
        bossCount = 4, deaths = 3, wipes = 1,
        -- (what happened, as facts: a memory from this book reads them)
        bossKills = { "Lady Anacondra", "Lord Cobrahn", "Lord Pythas", "Lord Serpentis" },
        participants = {
            { name = me.full, classFile = me.classFile, race = me.race, sex = me.sex, role = "DAMAGER" },
            { name = "Corwin Ashby", classFile = "WARRIOR", class = "Warrior", race = race.corwin, sex = 2, role = "TANK" },
            { name = "Odwin Marrow", classFile = "DRUID", class = "Druid", race = race.odwin, sex = me.sex, role = "HEALER",
              gear = Gear(ODWIN_GEAR) },
            { name = "Bonna Fairweather", classFile = "MAGE", class = "Mage", race = race.bonna, sex = me.sex, role = "DAMAGER",
              gear = Gear(BONNA_GEAR) },
            { name = "Tumm Brightwater", classFile = "ROGUE", class = "Rogue", race = race.tumm, sex = 3, role = "DAMAGER" },
        },
    }
    st.keyLoot = ExampleFinds(me)
    st.mapRun = ExampleMapRun(st)
    local cleaned = ns.CleanStoryHeader(ns.NormalizeStoryText(text))
    st.story = cleaned
    local meta = ns.storyStore.ApplyBook(st, cleaned)
    st.title = (type(meta) == "table" and meta.title) or "The Gem Left Behind"
    return st
end

-- The example book, or nil while it is not shown
-- The example book alone, not put on the shelf (0.8.4: "Show me" for
-- reading by the fire, when you have no story yet)
ns.BuildExampleStory = BuildExample

function ns.ExampleStory()
    return ns.state and ns.state.example or nil
end

-- Puts the example book on the shelf (true) or takes it away (false)
function ns.ShowExample(on)
    if not ns.state then return end
    if on and not ns.state.example then
        local ok, st = pcall(BuildExample)
        if not ok or type(st) ~= "table" then
            ns.Debug("error", "example book: " .. tostring(st))
            return
        end
        ns.state.example = st
        ns.Notify("shelfChanged")
    elseif not on and ns.state.example then
        ns.state.example = nil
        ns.Notify("shelfChanged")
    end
end
