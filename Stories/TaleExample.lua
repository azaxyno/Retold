local _, ns = ...

-- =========================================================
-- The welcome's example book has no recorded run to read, so its Page 2
-- (the run ledger, TaleReckoning.lua) is made up here, whole: the vital
-- strip, the pace bars with a wipe and two steps in growing, all six run
-- highlights, the company with a factual tag and small counts each, and
-- the finds with one worn at once. Same shapes as Tale.Ledger returns; the
-- facts are those of the example (Stories/FirstVisit.lua), plain numbers
-- only. Made up, never saved, no log parsed.
-- In character each of these is a line in a friend's margin.
-- =========================================================
local Tale = ns.tale

local EXAMPLE_FOE = "Deviate Viper"
local WIPE_AT = 1700

local function Pool(key)
    return Tale.HIGHLIGHT_STATS and Tale.HIGHLIGHT_STATS[key] or {}
end
local function Item(key, name, num, lines, t)
    local d = Pool(key)
    return { key = key, label = d.label or key, icon = d.icon, name = name, num = num, lines = lines, t = t }
end
local function Bar(name, t, dur, tries, last)
    local lines = { Tale.Span(dur), (tries > 1 and "2nd try, 1 wipe" or "1st try") .. ", nobody fell",
        "|cff6b5236" .. Tale.Into(t) .. "|r" }
    return { name = name, short = Tale.ShortName(name), dur = dur, t = t, outcome = last and "final" or "kill",
        final = last or nil, falls = 0, title = name, lines = lines, kind = "boss" }
end

-- The example's Page 1: three tight scenes, the first opening on a plain
-- capital (the drop capital), one with a Dialogue Beat (two lines shown,
-- the rest behind "+N lines"), and one earned step in growing told as an
-- interlude. Made up, with the example's own cast. In character each is the
-- teller's own page.
function Tale.ExampleScenes(st, party)
    local you = party and party[1] and party[1].first or "You"
    local _, line = ns.ExampleLine()
    return {
        { head = "The Missing Tank", ai = true, levels = {},
          text = "The mouth of Wailing Caverns breathed damp and sulphur. Bonna counted heads and frowned, and there was no tank among them. A moment later Corwin Ashby came running down the slope, still buckling his shield.",
          beat = { kind = "quote", more = 3,
            lines = { { who = you, text = line }, { who = "Bonna", text = "Not since the gate." } },
            all = { { who = you, text = line }, { who = "Bonna", text = "Not since the gate." },
                { who = "Corwin", text = "Here! Sorry, the buckle." }, { who = "Odwin", text = "Late, but present." },
                { who = "Tumm", text = "Good. I was getting nervous." } } } },
        { head = "Lord Cobrahn", ai = true,
          text = "The serpent lord's chamber opened off a narrow ledge, and the cavern filled with venom and lightning. Lord Cobrahn fell in a storm of blows, and Odwin was dry again. Lord Pythas and Lord Serpentis followed, and Odwin pointed the way right both times.",
          levels = { { who = you, n = 18, words = you .. " came out of the last hall a step stronger than " .. you .. " went in." } } },
        { head = "The Long Way Back", ai = true, levels = {},
          text = "Two serpent lords later, Tumm counted the gems in the pouch and went quiet. Cobrahn's gem was still lying where it fell. Tumm went back alone, and Mutanus the Devourer fell without Tumm, who thanked them all for the run all the same." },
    }
end

-- Returns the ledger, the count of finds beyond the page, and marks the
-- party and the finds in place
function Tale.ExampleLedger(st, party, spoils)
    local secs = tonumber(st.duration) or 3120
    local kills = type(st.bossKills) == "table" and st.bossKills or {}
    local at = { 540, 1260, 1980, 2640 }
    local dur = { 32, 84, 65, 138 }
    local bars, order = {}, {}
    for i, name in ipairs(kills) do
        if at[i] then
            bars[#bars + 1] = Bar(name, at[i], dur[i], at[i] > WIPE_AT and i == 3 and 2 or 1, i == #kills)
            order[#order + 1] = i .. ". " .. name .. ", " .. Tale.Span(dur[i])
        end
    end
    local you = party[1] and party[1].first or "You"
    local function Who(name)
        for _, p in ipairs(party) do if p.first == name then return p end end
    end
    local quick, hard = bars[1], bars[#bars]
    local pace = {
        secs = secs, bars = bars,
        wipes = { { t = WIPE_AT, name = kills[3], title = "Wipe: " .. tostring(kills[3]),
            lines = { "By " .. tostring(kills[3]), Tale.Into(WIPE_AT) }, kind = "wipe" } },
        levels = {},
    }
    -- one step in growing stands on one lord's row, and both friends who grew
    -- there share its one star (the bar carries them, the pace lists the same)
    local at3 = bars[3]
    if at3 then
        local lv1 = { t = 1950, who = you, n = 18, kind = "level", bar = 3, title = you .. ", level 18", lines = { Tale.Into(1950) } }
        local lv2 = { t = 1975, who = "Bonna", n = 17, kind = "level", bar = 3, title = "Bonna, level 17", lines = { Tale.Into(1975) } }
        at3.levels = { lv1, lv2 }
        pace.levels = { lv1, lv2 }
    end
    local highlights = {
        Item("closest", "Tumm", "3% HP", { "Tumm dropped to 3% HP and stood", "Fighting " .. EXAMPLE_FOE, "Saved by Corwin" }),
        Item("hardest", hard.name, Tale.Span(hard.dur), hard.lines, hard.t),
        Item("deadliest", EXAMPLE_FOE, "3 falls", { "Who fell to it: " .. you .. ", Corwin, Bonna", "First fall: " .. Tale.Into(700) }, 700),
        Item("revives", "Odwin", "2 rezzes", { "Raised " .. you .. ", Bonna" }),
        Item("quickest", quick.name, Tale.Span(quick.dur), quick.lines, quick.t),
        Item("said", "Bonna", "14 lines", { "Bonna said the most" }),
    }
    local vitals = {
        { key = "time", text = Tale.Span(secs) },
        { key = "bosses", text = #bars .. "/" .. #bars .. " Bosses", title = "Boss kill order", lines = order },
        { key = "wipes", text = "1 Wipe" },
        { key = "falls", text = "3 Falls" },
        { key = "levels", text = "2 Level-Ups" },
    }
    local TAGS = {
        [you] = { "Raised by Odwin", { level = 18, falls = 1, finds = 1 }, "Fell once and was raised" },
        Corwin = { "Saved Tumm at 3%", { falls = 1, finds = 1 }, "Pulled Tumm back from 3% HP" },
        Odwin = { "Rezzed 2", { finds = 1 }, "Raised the fallen twice" },
        Bonna = { "Met tonight", { level = 17, falls = 1, said = 14 }, "First met on this run" },
        Tumm = { "2nd run together", { finds = 1 }, "2nd run together, counting this one" },
    }
    for _, p in ipairs(party) do
        local d = TAGS[p.first]
        if d then
            p.tag, p.badges, p.tagLines = d[1], d[2], { d[3] }
            p.falls, p.said = d[2].falls, d[2].said
        end
    end
    if Who("Odwin") then Who("Odwin").rezzes = 2 end
    -- the first find is worn the moment it drops; three more lie beyond the page
    if spoils[1] then spoils[1].worn = true end
    return { vitals = vitals, pace = pace, highlights = highlights, tally = { falls = 3 } }, 3
end
