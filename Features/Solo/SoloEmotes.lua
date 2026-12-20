-- Solo living volumes (1.4, narrator pass): emotes on the road. Capture only;
-- the words are made elsewhere.
--
-- What is kept, behind the ONE switch `volumeStrangers` (and `soloVolumes`):
--   * a built-in emote (/wave, /cheer, /mourn ...) another player made AIMED
--     at you counts as their line in a talk, like a spoken one. Aimed means
--     the text holds "you", "your" or "yourself" as a whole word or your
--     name, or the sender is your target, or the sender took part in a
--     moment of yours in the last few minutes. City noise is dropped.
--   * your own built-in emote aimed at a player you target is held in
--     memory as your line toward them and joins their talk ONLY once that
--     player answers (emote or chat). Alone it makes nothing.
--   * reactive emotes: a small ring in memory only (8 entries, 45 seconds,
--     cleared on zone change) of nearby non-party players' custom emotes and
--     aimed built-in ones. When a death, grudge, revenge, elite, rare or a
--     stranger moment of duel, buff, save or res is made, ONE emote from
--     the 45 seconds before joins its lines (reactive = true), and the
--     moment stays open 45 seconds for ONE late emote in the same subzone.
-- A stray emote alone never makes a moment. Whispers are never read.
--
-- Line shape: { at, ch = "Emote", emoteKind = "custom" | "standard", who | mine, text, reactive }
-- (an old line with ch "Emote" and no emoteKind is custom).
local ADDON, ns = ...

local S = ns.soloStrangers
local V = ns.soloVol
if not S or not V then return end

local E = { ring = {}, held = {}, open = {}, partners = {}, stats = { heard = 0, kept = 0, before = 0, after = 0, dropped = {} } }
ns.soloEmotes = E

E.RING_KEEP = 8
E.WINDOW = 45           -- seconds before and after a moment
E.PARTNER_KEEP = 300    -- a moment's partner counts as "aimed" this long
E.HOLD_KEEP = 3         -- own emotes held per person
E.LINES = 6

local REACTIVE = { death = true, grudge = true, revenge = true, elite = true, rare = true }
local REACTIVE_HOW = { duel = true, buff = true, save = true, res = true }

local function Clock() return GetTime and GetTime() or 0 end
local function Now() return time and time() or 0 end
local function On() return ns.Get("volumeStrangers") ~= false and ns.Get("soloVolumes") ~= false end

-- =========================================================
-- What the game logs at logout
-- =========================================================
local function Drop(reason)
    local d = E.stats.dropped
    d[reason] = (d[reason] or 0) + 1
    if ns.SelfCheckSeen then ns.SelfCheckSeen("emote dropped", reason) end
end

function E.Report()
    if E.stats.heard == 0 and E.stats.kept == 0 then return end
    local parts = {}
    for k, n in pairs(E.stats.dropped) do parts[#parts + 1] = k .. " " .. n end
    table.sort(parts)
    ns.Debug("info", string.format("emotes: heard %d, kept %d, dropped (%s), attached before %d, after %d",
        E.stats.heard, E.stats.kept, #parts > 0 and table.concat(parts, ", ") or "none", E.stats.before, E.stats.after))
end

-- (once a session, at logout: never a line per emote)
ns.On("PLAYER_LOGOUT", function() pcall(E.Report) end)

-- =========================================================
-- Aimed at you?
-- =========================================================
local function AimedAt(msg, name)
    local mine = ns.SafeStr(UnitName and UnitName("player"))
    mine = mine and mine:lower() or nil
    for w in msg:lower():gmatch("[%a']+") do
        if w == "you" or w == "your" or w == "yourself" or w == "you're" or (mine and w == mine) then return true end
    end
    if S.IsTarget(name) then return true end
    local t = E.partners[name:lower()]
    return t ~= nil and Clock() - t <= E.PARTNER_KEEP
end

local function Ring(entry)
    local r = E.ring
    r[#r + 1] = entry
    while #r > E.RING_KEEP do table.remove(r, 1) end
end

local function Fresh(now)
    local keep = {}
    for _, r in ipairs(E.ring) do if now - r.t <= E.WINDOW then keep[#keep + 1] = r end end
    E.ring = keep
end

-- =========================================================
-- Hearing an emote
-- =========================================================
function E.Hear(event, msg, author, target, guid)
    if not On() then return end
    msg, author = ns.SafeStr(msg), ns.SafeStr(author)
    if not msg or msg == "" or not author then return end
    local standard = event == "CHAT_MSG_TEXT_EMOTE"
    E.stats.heard = E.stats.heard + 1
    local now, wall = Clock(), Now()
    if ns.IsOocText and ns.IsOocText(msg) then return Drop("out of character") end
    if S.IsMe(author) then
        if not standard then return end            -- your /e is a line already (SoloStrangers)
        return E.HoldOwn(msg, now, wall)
    end
    guid = ns.SafeStr(guid)
    if guid and not guid:find("^Player%-") then return Drop("not a player") end
    local name = S.FullName(author, guid)
    if not name then return Drop("no name") end
    if S.InGroup(name) then return Drop("your group") end
    local kind = standard and "standard" or "custom"
    if standard and not AimedAt(msg, name) then return Drop("not aimed at you") end
    E.stats.kept = E.stats.kept + 1
    if ns.SelfCheckSeen then ns.SelfCheckSeen("emote kept", kind) end
    Fresh(now)
    local entry = { t = now, wall = wall, name = name, kind = kind, text = msg, sub = V.SubZone() }
    Ring(entry)
    E.Late(entry)
    if standard then S.Hear(name, "Emote", msg, "standard", now, wall) end
end

-- Your own aimed built-in emote, held until that player answers
function E.HoldOwn(msg, now, wall)
    if not (UnitExists and ns.SafeBool(UnitExists("target"))) or not S.Outsider("target") then return Drop("own, no player target") end
    local who = ns.GetUnitFullName and ns.GetUnitFullName("target") or (UnitName and UnitName("target"))
    who = ns.SafeStr(who)
    if not who or who == "" then return Drop("own, no name") end
    -- (the key a talk uses: realm and honor rank off, lower case)
    local short = ns.StripRealm and ns.StripRealm(who) or who
    if short and ns.StripHonorRank then short = ns.StripHonorRank(short) or short end
    if not short or short == "" then return Drop("own, no name") end
    local key = short:lower()
    local list = E.held[key] or {}
    list[#list + 1] = { at = now, wall = wall, text = msg }
    while #list > E.HOLD_KEEP do table.remove(list, 1) end
    E.held[key] = list
    E.stats.kept = E.stats.kept + 1
    ns.Debug("verbose", "own emote held until they answer")
end

-- Used by SoloStrangers.Hear: your held emotes for that person, still fresh
function S.TakeHeld(key, now)
    local list = E.held[key]
    E.held[key] = nil
    if not list then return {} end
    local out = {}
    for _, h in ipairs(list) do
        if now - h.at <= S.TALK_WINDOW then out[#out + 1] = h end
    end
    return out
end

ns.On({ "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE" }, function(event, msg, author, _, _, target, _, _, _, _, _, _, guid)
    E.Hear(event, msg, author, target, guid)
end)

-- =========================================================
-- Reactive: before and after a moment
-- =========================================================
local function LineOf(r)
    return { at = r.wall, ch = "Emote", emoteKind = r.kind, who = r.name, text = r.text, reactive = true }
end

local function HasReactive(beat)
    for _, l in ipairs(type(beat.lines) == "table" and beat.lines or {}) do
        if type(l) == "table" and l.reactive then return true end
    end
    return false
end

local function Wants(beat)
    if type(beat) ~= "table" then return false end
    if REACTIVE[beat.kind] then return true end
    return beat.kind == "stranger" and REACTIVE_HOW[beat.how] or false
end

-- The one emote from the 45 seconds before: the partner's, else the nearest
local function Pick(beat, now)
    local partner = type(beat.who) == "string" and beat.who:lower() or nil
    local best
    for _, r in ipairs(E.ring) do
        if now - r.t <= E.WINDOW then
            if partner and r.name:lower() == partner then best = r break end
            if not best or r.t > best.t then best = r end
        end
    end
    return best
end

ns.Listen("volumeBeat", function(vol, beat)
    if type(beat) ~= "table" then return end
    local now = Clock()
    -- a moment with a person: they count as aimed for a while
    if beat.kind == "stranger" and type(beat.who) == "string" then E.partners[beat.who:lower()] = now end
    if not On() or not Wants(beat) then return end
    if HasReactive(beat) then return end
    Fresh(now)
    local r = Pick(beat, now)
    if r and (type(beat.lines) ~= "table" or #beat.lines < E.LINES) then
        if type(beat.lines) ~= "table" then beat.lines = {} end
        beat.lines[#beat.lines + 1] = LineOf(r)
        if type(vol) == "table" then vol.dirty = true end
        for i, x in ipairs(E.ring) do if x == r then table.remove(E.ring, i) break end end
        E.stats.before = E.stats.before + 1
        ns.Debug("info", "emote attached before a " .. tostring(beat.kind) .. " moment")
        if ns.SelfCheckSeen then ns.SelfCheckSeen("emote attached", "before") end
        return
    end
    -- none yet: keep the moment open for one late emote in this subzone (a
    -- moment with no subzone takes one from anywhere in the zone: the ring
    -- and the open moments are cleared on every zone change)
    E.open[#E.open + 1] = { vol = vol, beat = beat, untilT = now + E.WINDOW, sub = beat.sub }
    while #E.open > 4 do table.remove(E.open, 1) end
end)

function E.Late(r)
    local keep = {}
    local used = false
    for _, o in ipairs(E.open) do
        if r.t > o.untilT or HasReactive(o.beat) then
            -- window over, or filled
        elseif not used and (o.sub == nil or o.sub == "" or o.sub == r.sub) and ns.VolumeAddLine and ns.VolumeAddLine(o.vol, o.beat, LineOf(r)) then
            used = true
            E.stats.after = E.stats.after + 1
            ns.Debug("info", "emote attached after a " .. tostring(o.beat.kind) .. " moment")
            if ns.SelfCheckSeen then ns.SelfCheckSeen("emote attached", "after") end
        else
            keep[#keep + 1] = o
        end
    end
    E.open = keep
    if used then
        for i, x in ipairs(E.ring) do if x == r then table.remove(E.ring, i) break end end
    end
end

-- A new place: nothing near is near any more
ns.On({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }, function()
    E.ring, E.open, E.held = {}, {}, {}
end)

-- The harness
function E.Reset()
    E.ring, E.held, E.open, E.partners = {}, {}, {}, {}
    E.stats = { heard = 0, kept = 0, before = 0, after = 0, dropped = {} }
end
