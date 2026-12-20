local _, ns = ...

-- =========================================================
-- The solo book's Full Log (1.4, milestone 3, package D; its own tags and
-- storyteller from milestone 5, package A): a volume written out for the
-- richer telling, one line a beat, visit by visit (a month's volume:
-- evening by evening), in the style of a run's Full Log
-- ("[HH:MM:SS] [TAG] ..."). It reads the volume and writes nothing. Its
-- first line calls the volume storyteller (ns.STORY_SKILLS.volume, rules in
-- Stories/TemplateVolume.lua), and every tag it writes is one entry of
-- ns.VOLUME_LOG_TAGS below, which that template lists word for word.
-- Typed lines are kept as typed; out-of-character lines are left out; a
-- whisper never exists here. With "Name other players in volumes" off, no
-- other player is named, not a stranger, not one who spoke, not an enemy.
--   ns.BuildVolumeFullLog(vol) -> text   (nil for a volume with no beats)
--   ns.BuildVolumeAiText(vol, withRules) -> the log with the rules in front
-- 1.4 (the connected world): a built-in emote or a /emote is a deed, not
-- speech: its [QUOTE] line carries "(emote)" and no speech marks. With
-- "Name other players in volumes" on, a line may close with plain context
-- from ns.WorldMemory (what was shared before, where a piece of gear came
-- from, where a grudge began, who walked a linked dungeon, how it went); with
-- names off, nothing that names a person is added. Facts only, no wording.
-- =========================================================

-- The volume's tags, in the order the template explains them (each fact
-- written once: the log writes these, the template reads this list)
ns.VOLUME_LOG_TAGS = {
    { tag = "[VISIT]", text = "a new chapter: the character came back to the place (a month's volume: a new evening); the number and the day follow" },
    { tag = "[ARRIVE]", text = "the character came into the place, or into a part of it, at the start of a visit or along the way" },
    { tag = "[FALL]", text = "the character fell: to a foe (with the blow, when the game said it), to an enemy player, or to the world itself (a fall, the water, fire)" },
    { tag = "[GRUDGE]", text = "the same foe has now brought the character down more than once: a grudge begins, or grows" },
    { tag = "[REVENGE]", text = "a grudge settled: that foe fell at last, maybe many levels later, maybe with others standing by" },
    { tag = "[FOE]", text = "an elite or a rare foe the character brought down" },
    { tag = "[CLOSE CALL]", text = "the character came close to falling and was brought back (the foe in brackets, when known)" },
    { tag = "[LEVEL]", text = "the character grew stronger (a new level)" },
    { tag = "[ERRAND]", text = "an errand (a quest) the character finished, by its name" },
    { tag = "[GEAR]", text = "a piece of gear put away after long service" },
    { tag = "[MILESTONE]", text = "a mount earned or a beast tamed" },
    { tag = "[MARK]", text = "a moment the player marked by hand, with the words they wrote then, as typed" },
    { tag = "[STRANGER]", text = "another player met on the road; the word in brackets says how: party (a short party), duel, trade, gift, craft (they made something), blessing, save (they pulled the character back from the edge), raised (they brought the character back from death), talk, old friend" },
    { tag = "[TALE]", text = "a book of its own was written of a dungeon or a day on this road; the volume only points to it" },
    { tag = "[EPILOGUE]", text = "in front of another tag: it happened after the volume was bound, an afterword" },
    { tag = "[QUOTE]", text = "words typed in the game, kept exactly as typed: the channel ([Say], [Yell], [Emote], [Party]), then \"Name: words\" (an [Emote] is a deed, not speech)" },
}
local HOW_WORD = { pug = "party", duel = "duel", trade = "trade", gift = "gift", craft = "craft", buff = "blessing",
    save = "save", res = "raised", talk = "talk", friend = "old friend" }
ns.VOLUME_STRANGER_HOW = HOW_WORD

local function Stamp(at, fmt)
    if not (date and tonumber(at)) then return "?" end
    local ok, s = pcall(date, fmt, tonumber(at))
    return ok and type(s) == "string" and s or "?"
end
local function Cap(s) s = tostring(s or "") return (s:gsub("^%l", string.upper)) end
local function Str(v) return type(v) == "string" and v ~= "" and v or nil end
local function NamesOn() return ns.Get("volumeStrangers") ~= false end
local function Who(name) return (NamesOn() and Str(name)) or "a stranger" end
-- What the world memory may say (names follow the switch)
local function Memory() return { names = NamesOn() } end
-- Whose memory: the volume's own owner (another character's volume reads
-- that character's road); none for a volume no character of yours holds
local function OwnerKey(vol)
    local VN = ns.narratorVolume
    return type(vol) == "table" and VN and VN.OwnerKey and VN.OwnerKey(vol) or nil
end
local PRIOR_HOW = { revenge = "stood together against %s", res = "raised the character", save = "pulled the character back from the edge",
    duel = "dueled", gift = "traded gifts", trade = "traded", craft = "made something for the character", friend = "an old friend",
    buff = "blessed the character", pug = "shared a short party", talk = "talked" }
-- "prior: stood together against Vorrak in Greywatch Vale; companion: ran The Deadmines together"
local function PriorOf(vol, b)
    local WM = ns.WorldMemory
    local key = OwnerKey(vol)
    if not (key and NamesOn() and WM and WM.PersonHistory and Str(b.who)) then return nil end
    local ok, h = pcall(WM.PersonHistory, key, b.who, b.at, Memory())
    if not (ok and type(h) == "table") then return nil end
    local bits = {}
    if h.priorRoadHow then
        local t = PRIOR_HOW[h.priorRoadHow] or "met"
        if t:find("%%s") then t = h.priorRoadFoe and t:format(h.priorRoadFoe) or "stood together" end
        bits[#bits + 1] = "prior: " .. t .. (Str(h.priorRoadZone) and (" in " .. h.priorRoadZone) or "")
    end
    if h.isCompanion and Str(h.lastDungeon) then bits[#bits + 1] = "companion: ran " .. h.lastDungeon .. " together" end
    return #bits > 0 and table.concat(bits, "; ") or nil
end
local function ClassOf(c) c = Str(c) return c and (" (" .. Cap(c:lower()) .. ")") or "" end
local function Times(n)
    n = tonumber(n) or 1
    return n == 1 and "once" or (n .. " times")
end
local function Levels(n)
    n = tonumber(n) or 1
    return n == 1 and "1 level" or (n .. " levels")
end
-- The volume's owner: the character whose road it is (another character of
-- this account too), with what the log may say of them
local function Owner(vol)
    local VN = ns.narratorVolume
    local ok, p = false, nil
    if VN and VN.Person then ok, p = pcall(VN.Person, vol) end
    local name = ok and type(p) == "table" and Str(p.full) or nil
    if not name then
        local n = ns.PlayerName and ns.PlayerName() or nil
        name = n and ns.StripRealm and ns.StripRealm(n) or n
    end
    name = Str(name) or "The player"
    local looks
    if ok and type(p) == "table" then
        if p.they == "she" then looks = "female" elseif p.they == "he" then looks = "male" end
    end
    return name, looks
end

-- An enemy player's name only while other players may be named
local function Foe(b, fallback)
    local f = Str(b.foe)
    if not f then return fallback end
    if (b.isPlayer or b.foeKind == "pvp") and not NamesOn() then return "an enemy player" end
    return f
end

local HOW = { pug = "A short party with %s", duel = "A duel with %s", trade = "A trade with %s", gift = "A gift between %s and %s",
    craft = "%s made something for %s", buff = "%s blessed %s", save = "%s pulled %s back from the edge", res = "%s raised %s from the dead",
    talk = "A few words with %s", friend = "An old friend, %s, crossed the road" }
-- (who is met first, the character second, where the wording names both)
local BOTH = { gift = true, craft = true, buff = true, save = true, res = true }

-- The world's own causes, as the Full Log words a death
local function Cause(c)
    c = Str(c)
    return c and c:lower() or nil
end

-- One line (without its stamp) or a list of them for a beat
local LINES = {}
LINES.arrive = function(b) return { "[ARRIVE] " .. (Str(b.sub) or "the zone") } end
LINES.death = function(b, me)
    local how
    local foe = Foe(b)
    if foe then
        how = me .. " fell to " .. foe .. (Str(b.blow) and (" (" .. b.blow .. ")") or "")
        if b.isPlayer and foe ~= "an enemy player" then how = how .. ", an enemy player" end
    elseif Cause(b.cause) then
        how = me .. " fell to the world: " .. Cause(b.cause)
    else
        how = me .. " fell"
    end
    return { "[FALL] " .. how }
end
LINES.grudge = function(b, me)
    return { "[GRUDGE] " .. Foe(b, "A foe") .. " (" .. tostring(b.foeKind or "mob") .. ") has now brought " .. me
        .. " down " .. Times(b.deaths) }
end
LINES.revenge = function(b, me, vol)
    local t = "[REVENGE] " .. me .. " settled the grudge: " .. Foe(b, "the foe") .. " fell"
    if tonumber(b.deaths) then t = t .. " (it had brought " .. me .. " down " .. Times(b.deaths) .. ")" end
    if tonumber(b.lvDiff) then t = t .. ", " .. Levels(b.lvDiff) .. " later" end
    local names = {}
    for _, w in ipairs(type(b.with) == "table" and b.with or {}) do
        local n = type(w) == "table" and w.name or w
        if Str(n) then names[#names + 1] = Who(n) end
    end
    if #names > 0 then t = t .. ", with " .. table.concat(names, ", ") end
    -- (1.4) a grudge carried from another place
    local WM = ns.WorldMemory
    local key = OwnerKey(vol)
    if key and WM and WM.GrudgeOrigin and b.grudgeId ~= nil then
        local ok, g = pcall(WM.GrudgeOrigin, key, b.grudgeId, b.at, Memory())
        local here = type(vol) == "table" and Str(vol.place) or nil
        if ok and type(g) == "table" and Str(g.zone) and here and g.zone:lower() ~= here:lower() then
            t = t .. "; origin zone: " .. g.zone
        end
    end
    return { t }
end
LINES.elite = function(b, me)
    return { "[FOE] " .. me .. " brought down " .. Foe(b, "an elite") .. (b.kind == "rare" and ", a rare one" or "")
        .. (tonumber(b.foeLv) and (" (level " .. b.foeLv .. ")") or "") }
end
LINES.rare = LINES.elite
LINES.level = function(b, me)
    return { "[LEVEL] " .. me .. " reached level " .. tostring(b.level or b.lv or "?") }
end
LINES.quest_turn = function(b) return { "[ERRAND] " .. tostring(b.title or "an errand") } end
LINES.close_call = function(b, me)
    return { "[CLOSE CALL] " .. me .. " dropped to " .. tostring(b.low or "?") .. "% HP"
        .. ((Str(b.by) and b.by ~= "unknown") and (" (" .. Foe({ foe = b.by, isPlayer = b.isPlayer }) .. ")") or "")
        .. " and was brought back" }
end
LINES.gear = function(b, me)
    local zone = Str(b.eqZone)
    if zone then
        -- (1.4: where it was first worn, a place and not a person, so always told)
        return { "[GEAR] " .. me .. " put away " .. tostring(b.name or "a piece of gear") .. "; origin: " .. zone
            .. (tonumber(b.levelsWorn) and (", worn for " .. Levels(b.levelsWorn)) or "") }
    end
    return { "[GEAR] " .. me .. " put away " .. tostring(b.name or "a piece of gear")
        .. (tonumber(b.levelsWorn) and (" after " .. Levels(b.levelsWorn) .. " of service") or "") }
end
LINES.milestone = function(b, me)
    if b.how == "mount" then return { "[MILESTONE] " .. me .. " earned a mount: " .. tostring(b.name or "a mount") } end
    if b.how == "tame" then return { "[MILESTONE] " .. me .. " tamed " .. tostring(b.name or "a beast") } end
    if Str(b.text) and not ns.IsOocText(b.text) then return { "[MARK] " .. b.text } end
    return { "[MARK] (no words)" }
end
LINES.dungeon_link = function(b)
    local t = "[TALE] " .. tostring(b.place or "a dungeon") .. (Str(b.runKind) and (" (" .. b.runKind .. ")") or "")
    -- (1.4) who walked it and how it went, from the book itself
    local WM = ns.WorldMemory
    if WM and WM.LinkedStorySummary and b.storyId ~= nil then
        local ok, sum = pcall(WM.LinkedStorySummary, b.storyId, Memory())
        if ok and type(sum) == "table" then
            if #sum.companions > 0 then t = t .. "; with " .. table.concat(sum.companions, ", ") end
            local out = {}
            if (sum.bosses or 0) > 0 then out[#out + 1] = sum.bosses .. (sum.bosses == 1 and " boss fell" or " bosses fell") end
            if (sum.deaths or 0) > 0 then out[#out + 1] = (sum.deaths == 1 and "one fall" or (sum.deaths .. " falls")) else out[#out + 1] = "nobody fell" end
            t = t .. "; " .. table.concat(out, ", ")
        end
    end
    return { t }
end
LINES.stranger = function(b, me, vol)
    local who = Who(b.who)
    local out = {}
    local how = HOW[b.how] or "A meeting with %s"
    local said = BOTH[b.how] and how:format(who, me) or how:format(who)
    local word = HOW_WORD[b.how] or (Str(b.how) and b.how:lower()) or "meeting"
    local t = "[STRANGER] (" .. word .. ") " .. said .. ClassOf(b.class)
    if b.how == "duel" and b.won ~= nil then t = t .. (b.won and (", " .. me .. " won") or ", they won") end
    local names = {}
    for _, n in ipairs(type(b.names) == "table" and b.names or {}) do
        local s = type(n) == "table" and (n.name or n.who) or n
        if Str(s) then names[#names + 1] = Who(s) end
    end
    if #names > 0 then t = t .. "; in that party: " .. table.concat(names, ", ") end
    local prior = PriorOf(vol, b)
    if prior then t = t .. "; " .. prior end
    out[#out + 1] = t
    return out
end
ns.VOLUME_LOG_LINES = LINES   -- (the kinds the log can write, for the tests)

-- A built-in emote reads "Maelis waves at you." (or, your own, "You wave at
-- Maelis."): "you" becomes the character, and with names off the sender's
-- name leads no line (nil when it cannot be made safe). One helper with the
-- built-in book: ns.EmoteDeed (Stories/NarratorVolumeVoice.lua).
local function DeedText(l, me, who, speaker)
    if not ns.EmoteDeed then return nil end
    if l.emoteKind == "standard" then return ns.EmoteDeed(l, { me = me, who = who, names = NamesOn(), anon = "a stranger" }) end
    return ns.EmoteDeed(l, { me = me, who = who, names = NamesOn(), sender = speaker })
end

-- The typed lines of a stranger beat, as typed
local function Typed(b, me, stampOf)
    local out = {}
    local talk = b.kind == "stranger"
    for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do
        -- (a talk's lines, and on any moment an emote made nearby: spoken lines of other moments are not kept)
        if type(l) == "table" and (talk or (l.reactive and l.ch == "Emote")) and type(l.text) == "string" and l.text ~= "" and not ns.IsOocText(l.text) then
            local ch = Str(l.ch) and Cap(l.ch) or "Say"
            if ch == "Emote" then
                -- (1.4) a deed: no speech marks, marked "(emote)"
                local speaker = l.mine and me or Who(l.who or b.who)
                -- (a nearby player's emote beside a moment is left out while names are off, as in the built-in book)
                local body
                if not (l.reactive and not l.mine and not NamesOn()) then body = DeedText(l, me, b.who, speaker) end
                if body then
                    out[#out + 1] = string.format("[%s] %s[QUOTE] [Emote] (emote) %s", stampOf(l.at or b.at), b.isEpilogue and "[EPILOGUE] " or "", body)
                end
            elseif ch ~= "Whisper" then
                local speaker = l.mine and me or Who(l.who or b.who)
                out[#out + 1] = string.format("[%s] %s[QUOTE] [%s] %s: %s", stampOf(l.at or b.at), b.isEpilogue and "[EPILOGUE] " or "", ch, speaker, l.text)
            end
        end
    end
    return out
end

function ns.BuildVolumeFullLog(vol)
    if type(vol) ~= "table" or type(vol.beats) ~= "table" or #vol.beats == 0 then return nil end
    local out = {}
    local function Add(s) out[#out + 1] = s end
    local me, looks = Owner(vol)
    local endgame = vol.mode == "endgame"
    local month = endgame and ns.taleVolume and ns.taleVolume.MonthWord(vol.month) or nil
    local place = endgame and ((month or tostring(vol.month or "?")) .. " at level 60") or tostring(vol.place or "the road")
    local beats = {}
    for _, b in ipairs(vol.beats) do beats[#beats + 1] = b end
    -- (the volume's running counts, as the built-in book reads them)
    local totals = ns.soloVol.TotalsOf(vol)
    local foes, deaths, quests = totals.foes, totals.deaths, totals.quests
    table.sort(beats, function(a, b)
        if (a.isEpilogue and 1 or 0) ~= (b.isEpilogue and 1 or 0) then return not a.isEpilogue end
        if (a.visit or 1) ~= (b.visit or 1) then return (a.visit or 1) < (b.visit or 1) end
        if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) < (b.at or 0) end
        return (a.id or 0) < (b.id or 0)
    end)
    local levels = (vol.lvFrom and vol.lvTo) and (vol.lvFrom .. " - " .. vol.lvTo) or nil
    local unit = endgame and "Evening" or "Visit"

    Add("use " .. ns.STORY_SKILLS.volume)
    Add("Template version: " .. tostring(ns.TEMPLATE_VERSION or "?"))
    Add("[VOLUME: " .. place .. "]")
    Add("Run type: Solo volume (" .. (endgame and "one character's month at level 60, evening after evening"
        or "one character's road through one place, visit after visit") .. ") | Zone: "
        .. place .. " | Date: " .. Stamp(vol.firstAt, "%Y-%m-%d %H:%M") .. " | Deaths: " .. deaths)
    local extra = {}
    if levels then extra[#extra + 1] = "Levels: " .. levels end
    if quests > 0 then extra[#extra + 1] = "Quests completed: " .. quests end
    extra[#extra + 1] = "Visits: " .. (tonumber(vol.visits) or 1)
    extra[#extra + 1] = "Evenings: " .. (tonumber(vol.evenings) or 1)
    Add(table.concat(extra, " | "))
    if vol.state == "bound" then
        Add("Bound: " .. Stamp(vol.boundAt, "%Y-%m-%d") .. (Str(vol.boundReason) and (" (" .. vol.boundReason .. ")") or "")
            .. ". Lines marked [EPILOGUE] came after.")
    else
        Add("Still open: the road goes on.")
    end
    if type(vol.subzones) == "table" and #vol.subzones > 0 then Add("Places: " .. table.concat(vol.subzones, ", ")) end
    Add("Story plan: one chapter a " .. unit:lower() .. ", in this order. Footer: Foes: " .. foes .. " | Deaths: " .. deaths
        .. (levels and (" | Levels: " .. levels) or "") .. " | Quests: " .. quests
        .. ". Never invent a foe, a fall, a name or a quote. Keep the player's own lines and marks exactly as typed.")
    Add("")
    Add("Roster:")
    Add("- " .. me .. ", the player's character" .. (looks and (" (" .. looks .. ")") or ""))
    Add("")
    Add("Full Adventure Timeline:")

    local visit
    local later = false
    local function StampOf(at) return Stamp(at, "%H:%M:%S") end
    for _, b in ipairs(beats) do
        local v = b.visit or 1
        if b.isEpilogue then
            if not later then
                later = true
                Add("After the binding:")
            end
        elseif v ~= visit then
            visit = v
            Add("[" .. StampOf(b.at) .. "] [VISIT] " .. unit .. " " .. v .. ", " .. Stamp(b.at, "%Y-%m-%d"))
        end
        local fn = LINES[b.kind]
        local ok, lines = pcall(function() return fn and fn(b, me, vol) or nil end)
        if not ok then
            ns.Debug("error", "volume log: " .. tostring(b.kind) .. ": " .. tostring(lines))
            lines = nil
        end
        local pre = b.isEpilogue and "[EPILOGUE] " or ""
        for _, l in ipairs(Typed(b, me, StampOf)) do Add(l) end
        for _, l in ipairs(lines or {}) do Add("[" .. StampOf(b.at) .. "] " .. pre .. l) end
    end
    return table.concat(out, "\n")
end

-- The log with the volume storyteller's rules in front (always: a volume's
-- storyteller is no skill to tick, like a season's)
function ns.BuildVolumeAiText(vol, withRules)
    local log = ns.BuildVolumeFullLog(vol)
    if not log then return nil end
    if withRules == false then return log end
    local _, rest = log:match("^([^\n]*)\n?(.*)$")
    return "Write a story from the Retold solo volume Full Log at the end of this message. Follow the story rules below; " ..
        "they come with Retold " .. tostring(ns.VERSION or "") .. ", so they always match it, and they replace any older skill of the same name.\n\n" ..
        "---- STORY RULES ----\n" .. tostring(ns.StoryTemplate("volume") or "") .. "\n\n---- FULL LOG ----\n" .. rest
end
