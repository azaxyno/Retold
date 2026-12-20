-- Solo living volumes (1.4, milestone 2, package S): strangers on the road.
-- A player outside your group who touched your road: a short party that
-- parted, a duel, a trade or a gift, a buff, a hand that pulled you back
-- from the edge, a raising from death, a real exchange of /say, /yell or
-- /emote. Each becomes one
-- `stranger` beat through ns.VolumeBeat. Everything here stands behind the
-- ONE switch `volumeStrangers`. Full names, cities and outdoors. A whisper
-- is never read here. Nothing a player typed is filtered or reworded (only
-- out-of-character lines stay out, as in the Full Log).
--
-- A stranger beat (plain facts; how it would read in character):
--   how     "pug" | "duel" | "trade" | "gift" | "craft" | "buff" | "save" | "res" | "talk"
--           (res: "Maren Ashvale raised you where you had fallen")
--   who     the full name, or nil when no proof names them ("a stranger's
--           hand pulled you back", ruling 20)
--   names   (pug) { { name, classFile } }: "a band of four met on the road"
--   class, race, sex   the person's look, when they were in sight (the figure)
--   spellId (buff, save) "Maren Ashvale's blessing settled on you"
--   won     (duel) true when you won: "you bested Maren Ashvale in a duel"
--   lines   (talk, pug) { { at, ch, text, mine = true | who } }, as typed
--   secs    (pug) seconds together
--
-- Memory only, never saved: each speaker's last lines (90 s), the last
-- casts of friendly players in sight (a few seconds), the edge of a fall.
local ADDON, ns = ...

local S = { talks = {}, casts = {}, auras = {}, own = {} }
ns.soloStrangers = S   -- for the harness

S.TALK_WINDOW = 90      -- a talk: two lines each way within this many seconds
S.TALK_KEEP = 8         -- lines a talk beat keeps
S.TALK_PEOPLE = 12      -- speakers held in memory at once
S.CAST_WINDOW = 2       -- "has just finished a cast": seconds
S.CAST_KEEP = 12        -- casts held in memory
S.LOW, S.BACK = 0.15, 0.45
S.SAVE_WINDOW = 4       -- seconds from the edge back to safety
S.PUG_LINES = 6
S.COOLDOWN = 600        -- ten minutes per person
S.RES_WINDOW = 120      -- seconds from the offer to life again

local function Clock() return GetTime and GetTime() or 0 end
local function Now() return time and time() or 0 end

local function On() return ns.Get("volumeStrangers") ~= false and ns.Get("soloVolumes") ~= false end

-- =========================================================
-- Who is who
-- =========================================================
local function Short(name)
    name = type(name) == "string" and ns.StripRealm(name) or nil
    if name and ns.StripHonorRank then name = ns.StripHonorRank(name) end
    return (name and name ~= "") and name or nil
end

function S.IsMe(name)
    name = Short(name)
    if not name then return false end
    local low = name:lower()
    local mine = Short(UnitName and UnitName("player"))
    local full = ns.PlayerName and ns.PlayerName()
    return (mine and mine:lower() == low) or (full and full:lower() == low)
        or (full and (full:lower():match("^(%S+)") or "") == low) or false
end

local function UnitOk(u)
    local ok, yes = pcall(UnitExists, u)
    return ok and yes and true or false
end

-- The units "in sight": target, mouseover, focus and the nameplates
function S.EachSightUnit(fn)
    for _, u in ipairs({ "target", "mouseover", "focus" }) do
        if UnitOk(u) and fn(u) then return u end
    end
    for i = 1, 40 do
        local u = "nameplate" .. i
        if UnitOk(u) and fn(u) then return u end
    end
    return nil
end

local function IsGroupToken(u)
    return u == "player" or u == "pet" or u:find("^party") ~= nil or u:find("^raid") ~= nil
end

-- A friendly player outside your group, by unit token
function S.Outsider(u)
    if type(u) ~= "string" or IsGroupToken(u) or not UnitOk(u) then return false end
    local okP, isPlayer = pcall(UnitIsPlayer, u)
    if not (okP and ns.SafeBool(isPlayer)) then return false end
    local okF, friend = pcall(UnitIsFriend, "player", u)
    if not (okF and ns.SafeBool(friend)) then return false end
    if UnitIsUnit then
        local okU, same = pcall(UnitIsUnit, u, "player")
        if okU and ns.SafeBool(same) then return false end
    end
    if UnitInParty or UnitInRaid then
        local okG, inG = pcall(function()
            return (UnitInParty and ns.SafeBool(UnitInParty(u))) or (UnitInRaid and ns.SafeNum(UnitInRaid(u)) ~= nil)
        end)
        if okG and inG then return false end
    end
    return true
end

-- Someone of your group, by name
function S.InGroup(name)
    name = Short(name)
    if not name then return false end
    local low = name:lower()
    local first = low:match("^(%S+)") or low
    local hit = false
    local function Check(u)
        if hit or not UnitOk(u) then return end
        local n = Short(ns.GetUnitFullName and ns.GetUnitFullName(u) or UnitName(u))
        if n and (n:lower() == low or (n:lower():match("^(%S+)") or "") == first) then hit = true end
    end
    for i = 1, 4 do Check("party" .. i) end
    if IsInRaid and ns.SafeBool(IsInRaid()) then for i = 1, 40 do Check("raid" .. i) end end
    return hit
end

-- A full name for a unit
local function FullOf(u)
    local n = ns.GetUnitFullName and ns.GetUnitFullName(u) or nil
    return Short(n or (UnitName and UnitName(u)))
end

-- A full name for a chat author (often a first name alone): a unit in
-- sight with that name or GUID, else the canonical name, else as given
function S.FullName(author, guid)
    local short = Short(author)
    if not short then return nil end
    guid = ns.SafeStr(guid)
    local low = short:lower()
    local unit = S.EachSightUnit(function(u)
        local okP, isPlayer = pcall(UnitIsPlayer, u)
        if not (okP and ns.SafeBool(isPlayer)) then return false end
        if guid and ns.SafeStr(UnitGUID(u)) == guid then return true end
        local n = Short(UnitName(u))
        return n ~= nil and n:lower() == low
    end)
    if unit then return FullOf(unit) or short end
    return (ns.ResolveCanonicalPlayerName and ns.ResolveCanonicalPlayerName(short)) or short
end

-- The person's look while they are in sight: class, race, sex (for the figure)
function S.LookOf(name)
    name = Short(name)
    if not name then return nil end
    local low = name:lower()
    local unit = S.EachSightUnit(function(u)
        local n = FullOf(u)
        return n ~= nil and (n:lower() == low or (Short(UnitName(u)) or ""):lower() == low)
    end)
    if not unit and UnitOk("NPC") and (FullOf("NPC") or ""):lower() == low then unit = "NPC" end
    if not unit then return nil end
    local look = {}
    local okC, _, cf = pcall(UnitClass, unit)
    look.class = okC and ns.SafeStr(cf) or nil
    local okR, _, rf = pcall(UnitRace, unit)
    look.race = okR and ns.SafeStr(rf) or nil
    local okS, sex = pcall(UnitSex, unit)
    look.sex = okS and ns.SafeNum(sex) or nil
    return look
end

-- =========================================================
-- The beat
-- =========================================================
-- pri 4 with lines, 3 without (contract 3); weighty with words or a real
-- deed between you (it may open a volume, an epilogue on a bound one)
local WEIGHTY = { duel = true, trade = true, gift = true, craft = true, save = true, res = true }
local function HasLines(b) return type(b.lines) == "table" and #b.lines > 0 end
ns.RegisterBeatKind("stranger", {
    pri = function(b) return HasLines(b) and 4 or 3 end,
    weighty = function(b) return HasLines(b) or WEIGHTY[b.how] or false end,
    routine = true, at60 = true, cityOk = true, cooldown = S.COOLDOWN, art = "stranger",
})

local function Names(b)
    local out = {}
    if type(b.who) == "string" then out[#out + 1] = b.who end
    for _, n in ipairs(type(b.names) == "table" and b.names or {}) do
        local s = type(n) == "table" and n.name or n
        if type(s) == "string" then out[#out + 1] = s end
    end
    for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do
        if type(l) == "table" and type(l.who) == "string" then out[#out + 1] = l.who end
    end
    return out
end
S.Names = Names

-- One stranger beat through the door. Returns the door's answer.
function S.Tell(facts)
    if not On() then return nil, "switched off" end
    facts.cdKey = facts.cdKey or (facts.who and facts.who:lower()) or ("?" .. tostring(facts.how))
    if facts.who and not facts.class then
        local look = S.LookOf(facts.who)
        if look then facts.class, facts.race, facts.sex = look.class, look.race, look.sex end
    end
    local how = facts.how
    ns.Debug("info", string.format("stranger (%s): name %s, look %s, spell %s, lines %d, names %d", tostring(how),
        facts.who and "yes" or "no", facts.class and "yes" or "no", facts.spellId and "yes" or "no",
        type(facts.lines) == "table" and #facts.lines or 0, type(facts.names) == "table" and #facts.names or 0))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("stranger", tostring(how) .. (facts.who and " named" or " unnamed")) end
    local beat, why = ns.VolumeBeat("stranger", facts)
    if not beat and why ~= "waiting" then ns.Debug("verbose", "stranger beat not kept: " .. tostring(why)) end
    return beat, why
end

-- =========================================================
-- A short party that parted (Recording/PartyNote.lua)
-- =========================================================
ns.Listen("shortPartyCameo", function(info)
    if not On() or type(info) ~= "table" then return end
    local names, keys = {}, {}
    for _, n in ipairs(type(info.names) == "table" and info.names or {}) do
        if type(n) == "table" and type(n.name) == "string" and n.name ~= "" and not S.IsMe(n.name) then
            names[#names + 1] = { name = n.name, classFile = n.classFile }
            keys[#keys + 1] = n.name:lower()
        end
    end
    if #names == 0 then return end
    table.sort(keys)
    local lines = {}
    for _, l in ipairs(type(info.lines) == "table" and info.lines or {}) do
        if type(l) == "table" and type(l.text) == "string" and not (ns.IsOocText and ns.IsOocText(l.text)) then
            lines[#lines + 1] = { at = l.at, ch = l.ch, who = l.who, text = l.text }
        end
    end
    while #lines > S.PUG_LINES do table.remove(lines, 1) end
    S.Tell({ how = "pug", names = names, lines = #lines > 0 and lines or nil,
        secs = tonumber(info.secs), cdKey = "pug:" .. table.concat(keys, ",") })
end)

-- =========================================================
-- A duel, a trade, a gift (Features/People/MetEvents.lua "metMoment")
-- =========================================================
ns.Listen("metMoment", function(name, how, info)
    if not On() or (how ~= "duel" and how ~= "trade" and how ~= "gift" and how ~= "craft") then return end
    name = Short(name)
    if not name or S.IsMe(name) or S.InGroup(name) then return end
    local full = (ns.ResolveCanonicalPlayerName and ns.ResolveCanonicalPlayerName(name)) or name
    local won
    if how == "duel" and type(info) == "table" and info.won ~= nil then won = info.won and true or false end
    S.Tell({ how = how, who = full, won = won })
end)

-- =========================================================
-- Casts seen: friendly players in sight, and your own
-- =========================================================
local function Helpful(spellId)
    if not spellId then return nil end
    if C_Spell and C_Spell.IsSpellHelpful then
        local ok, yes = pcall(C_Spell.IsSpellHelpful, spellId)
        if ok then return ns.SafeBool(yes) end
    end
    return nil
end

local function SightToken(u)
    return u == "target" or u == "mouseover" or u == "focus" or u:find("^nameplate%d") ~= nil
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellId)
    if type(unit) ~= "string" or not On() then return end
    local now, sid = Clock(), ns.SafeNum(spellId)
    if unit == "player" then
        -- your own casts: a buff of yours is not a stranger's, a heal of yours is no save
        local o = S.own
        o[#o + 1] = { t = now, spellId = sid, helpful = Helpful(sid) }
        while #o > S.CAST_KEEP do table.remove(o, 1) end
        return
    end
    if not SightToken(unit) or not S.Outsider(unit) then return end
    local name = FullOf(unit)
    if not name then return end
    local c = S.casts
    c[#c + 1] = { t = now, name = name, spellId = sid, helpful = Helpful(sid) }
    while #c > S.CAST_KEEP do table.remove(c, 1) end
end)

-- The one friendly player in sight who just finished a cast (of `spellId`
-- when given), or nil when none or more than one did
function S.OneCaster(spellId, since)
    local now, who = Clock(), nil
    since = since or (now - S.CAST_WINDOW)
    for _, c in ipairs(S.casts) do
        if c.t >= since and (spellId == nil or c.spellId == spellId) and (spellId ~= nil or c.helpful ~= false) then
            if who and who ~= c.name then return nil end
            who = c.name
        end
    end
    return who
end

local function OwnCast(since, test)
    for _, o in ipairs(S.own) do
        if o.t >= since and test(o) then return true end
    end
    return false
end

-- =========================================================
-- A buff from a player outside your group (UNIT_AURA on you)
-- =========================================================
-- With a readable sourceUnit: that player. With none (or a secret one):
-- only the ONE friendly player in sight who just finished a cast of the
-- same spell. Else no beat: without proof it could be your own.
function S.AuraFrom(a)
    if type(a) ~= "table" or not ns.SafeBool(a.isHelpful) then return nil end
    local sid = ns.SafeNum(a.spellId)
    local src = ns.SafeStr(a.sourceUnit)
    if src then
        if src == "player" or src == "pet" or IsGroupToken(src) then return nil end
        if not S.Outsider(src) then return nil end
        return FullOf(src), sid, "unit"
    end
    if not sid then return nil end
    local now = Clock()
    if OwnCast(now - S.CAST_WINDOW, function(o) return o.spellId == sid end) then return nil end
    local who = S.OneCaster(sid)
    if who then return who, sid, "caster" end
    return nil
end

ns.On("UNIT_AURA", function(_, unit, info)
    if unit ~= "player" or not On() then return end
    -- (in a fight the list can be hidden: ns.SafeRows skips it quietly)
    local rows = ns.SafeRows(ns.SafeField(info, "addedAuras"), { "isHelpful", "sourceUnit", "spellId" })
    if not rows then return end
    local now = Clock()
    for _, a in ipairs(rows) do
        local who, sid, proof = S.AuraFrom(a)
        if who and not S.InGroup(who) then
            local au = S.auras
            au[#au + 1] = { t = now, name = who }
            while #au > S.CAST_KEEP do table.remove(au, 1) end
            ns.Debug("info", "stranger buff: proof " .. proof .. ", spell " .. (sid and "yes" or "no"))
            S.Tell({ how = "buff", who = who, spellId = sid })
        end
    end
end)

-- =========================================================
-- A save: fifteen percent or less, back to forty five within four
-- seconds, with no heal of your own
-- =========================================================
local function HealthPct()
    local hp = ns.SafeNum(UnitHealth and UnitHealth("player"))
    local max = ns.SafeNum(UnitHealthMax and UnitHealthMax("player"))
    if not hp or not max or max <= 0 then return nil end
    return hp / max
end

local function Grouped()
    return IsInGroup and ns.SafeBool(IsInGroup()) or false
end

-- Who saved you: one name from the buffs of strangers and the casts of
-- friendly players in sight since the edge, else nil
function S.Saver(since)
    local who
    for _, a in ipairs(S.auras) do
        if a.t >= since then
            if who and who ~= a.name then return nil end
            who = a.name
        end
    end
    local caster = S.OneCaster(nil, since)
    if caster and who and caster ~= who then return nil end
    return who or caster
end

-- Did any player outside your group buff you or finish a helpful cast in sight since then?
function S.AnyHelper(since)
    for _, a in ipairs(S.auras) do if a.t >= since then return true end end
    for _, c in ipairs(S.casts) do if c.t >= since and c.helpful ~= false then return true end end
    return false
end

function S.Health()
    if not On() then return end
    local pct = HealthPct()
    if not pct then return end
    local now = Clock()
    local dead = UnitIsDeadOrGhost and ns.SafeBool(UnitIsDeadOrGhost("player"))
    if dead or pct <= 0 then S.lowAt = nil return end
    if pct <= S.LOW then
        S.lowAt = S.lowAt or now
        return
    end
    local low = S.lowAt
    if not low then return end
    if now - low > S.SAVE_WINDOW then S.lowAt = nil return end
    if pct < S.BACK then return end
    S.lowAt = nil
    -- a heal of your own (or a cast the game can't say is harmful) is no save
    if OwnCast(low, function(o) return o.helpful ~= false end) then
        ns.Debug("info", "stranger save: your own cast, not told")
        return
    end
    local who = S.Saver(low)
    if who and S.InGroup(who) then return end
    -- no name: only when some player outside your group did help since the
    -- edge (two of them, so no one can be named). Nobody near: it was a
    -- potion's tail or your own mending, and no stranger's hand.
    if not who and not S.AnyHelper(low) then
        ns.Debug("info", "stranger save: nobody near helped, not told")
        return
    end
    if not who and Grouped() then
        ns.Debug("info", "stranger save: no name while grouped, not told")
        return
    end
    S.Tell({ how = "save", who = who, cdKey = who and who:lower() or "?save" })
end

ns.On("UNIT_HEALTH", function(_, unit) if unit == "player" then S.Health() end end)
ns.On("PLAYER_LEVEL_UP", function() S.lowAt = nil end)
ns.On("PLAYER_DEAD", function() S.lowAt = nil end)

-- =========================================================
-- Raised from death by a player outside your group
-- =========================================================
-- The offer names who cast it (RESURRECT_REQUEST, the same proof as a buff
-- with a readable source); the moment is told only when you are alive again
-- soon after, still dead or a ghost before (a spirit healer or your own
-- soulstone makes no offer, so they are never told as a stranger's).
-- Memory only: the last offer, forgotten once used or old.
function S.ResOffer(name)
    if not On() then return end
    name = Short(ns.SafeStr(name))
    if not name or S.IsMe(name) then return end
    local full = S.FullName(name) or name
    if S.InGroup(full) then return end
    S.resOffer = { name = full, t = Clock() }
end

function S.Alive()
    local o = S.resOffer
    if not o or not On() then return end
    -- (released to a ghost: the offer waits for the raising itself)
    if UnitIsDeadOrGhost and ns.SafeBool(UnitIsDeadOrGhost("player")) then return end
    S.resOffer = nil
    if Clock() - o.t > S.RES_WINDOW then
        ns.Debug("verbose", "stranger res: the offer was too old")
        return
    end
    S.Tell({ how = "res", who = o.name, cdKey = "res:" .. o.name:lower() })
end

ns.On("RESURRECT_REQUEST", function(_, name) S.ResOffer(name) end)
ns.On({ "PLAYER_ALIVE", "PLAYER_UNGHOST" }, function() S.Alive() end)

-- =========================================================
-- Talk: /say, /yell and /emote, judged per speaker
-- =========================================================
local CH = { CHAT_MSG_SAY = "Say", CHAT_MSG_YELL = "Yell", CHAT_MSG_EMOTE = "Emote" }

local function Prune(now)
    local n = 0
    for key, t in pairs(S.talks) do
        if now - (t.last or 0) > S.TALK_WINDOW then
            S.talks[key] = nil
        else
            while t.lines[1] and now - t.lines[1].at > S.TALK_WINDOW do table.remove(t.lines, 1) end
            n = n + 1
        end
    end
    if n > S.TALK_PEOPLE then
        local oldest, ok
        for key, t in pairs(S.talks) do
            if not ok or t.last < oldest then oldest, ok = t.last, key end
        end
        if ok then S.talks[ok] = nil end
    end
end

local function IsTarget(name)
    if not UnitOk("target") then return false end
    local low = name:lower()
    local full, short = FullOf("target"), Short(UnitName("target"))
    return (full and full:lower() == low) or (short and short:lower() == low) or false
end

S.IsTarget = function(name) return IsTarget(name) end

-- Two lines each way, alternating (yours, theirs, yours) or the speaker
-- is your target
function S.Judge(t)
    local mine, theirs, turns, prev = 0, 0, 0, nil
    for _, l in ipairs(t.lines) do
        if l.mine then mine = mine + 1 else theirs = theirs + 1 end
        local side = l.mine and true or false
        if prev ~= nil and side ~= prev then turns = turns + 1 end
        prev = side
    end
    if mine < 2 or theirs < 2 then return false end
    return turns >= 3 or IsTarget(t.name)
end

local function Finish(key, t)
    S.talks[key] = nil
    local lines = {}
    for _, l in ipairs(t.lines) do
        lines[#lines + 1] = { at = l.wall, ch = l.ch, emoteKind = l.emoteKind, text = l.text, mine = l.mine or nil,
            who = (not l.mine) and t.name or nil }
    end
    while #lines > S.TALK_KEEP do table.remove(lines, 1) end
    S.Tell({ how = "talk", who = t.name, lines = lines })
end

-- One line from another player into that person's talk (also an emote
-- aimed at you, SoloEmotes.lua). `kind` is "custom" or "standard" for an
-- emote. A line of yours held earlier for them (an aimed built-in emote
-- they have now answered) joins first.
function S.Hear(name, ch, msg, kind, now, wall)
    if not name or S.InGroup(name) then return end
    now, wall = now or Clock(), wall or Now()
    local key = name:lower()
    local t = S.talks[key]
    if not t then
        t = { name = name, lines = {} }
        S.talks[key] = t
    end
    t.last = now
    if S.TakeHeld then
        for _, h in ipairs(S.TakeHeld(key, now)) do
            t.lines[#t.lines + 1] = { at = h.at, wall = h.wall, ch = "Emote", emoteKind = "standard", text = h.text, mine = true }
        end
    end
    t.lines[#t.lines + 1] = { at = now, wall = wall, ch = ch, emoteKind = kind, text = msg }
    while #t.lines > S.TALK_KEEP * 2 do table.remove(t.lines, 1) end
    if S.Judge(t) then Finish(key, t) end
end

function S.Line(event, msg, author, guid)
    if not On() then return end
    local ch = CH[event]
    msg, author = ns.SafeStr(msg), Short(ns.SafeStr(author))
    if not ch or not msg or msg == "" or not author then return end
    if ns.IsOocText and ns.IsOocText(msg) then return end
    local now, wall = Clock(), Now()
    Prune(now)
    local kind = ch == "Emote" and "custom" or nil
    if S.IsMe(author) then
        -- your line goes to your target when they are talking to you, else
        -- to every speaker who spoke lately (each judged on their own)
        local only
        for key, t in pairs(S.talks) do if IsTarget(t.name) then only = key end end
        for key, t in pairs(S.talks) do
            if not only or key == only then
                t.lines[#t.lines + 1] = { at = now, wall = wall, ch = ch, emoteKind = kind, text = msg, mine = true }
                if S.Judge(t) then Finish(key, t) end
            end
        end
        return
    end
    guid = ns.SafeStr(guid)
    if guid and not guid:find("^Player%-") then return end
    local name = S.FullName(author, guid)
    if not name then return end
    S.Hear(name, ch, msg, kind, now, wall)
end

ns.On({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE" }, function(event, msg, author, _, _, _, _, _, _, _, _, _, guid)
    S.Line(event, msg, author, guid)
end)

-- =========================================================
-- Forget a person: their beats and words leave every volume
-- =========================================================
function ns.ForgetStranger(name)
    name = Short(name)
    if not name then return 0 end
    local low = name:lower()
    S.talks[low] = nil
    local gone = ns.VolumeRemoveBeats(function(b)
        if b.kind ~= "stranger" then return false end
        for _, n in ipairs(Names(b)) do if n:lower() == low then return true end end
        return false
    end, true)
    -- (their lines beside moments that stay, an emote by a fall say, and
    -- their place beside a settled score go too)
    if ns.VolumeDropPerson then ns.VolumeDropPerson(function(n) local s = Short(n) return s ~= nil and s:lower() == low end) end
    -- (a telling that remembered them elsewhere is told anew, without them)
    if ns.VolumeRetellCiting then ns.VolumeRetellCiting(function(k) return k == "p:" .. low end) end
    return gone
end

-- "Forget this person" on the Faces list
ns.Listen("personForgotten", function(key)
    local gone = ns.ForgetStranger(key)
    ns.Debug("info", "stranger beats forgotten for one person: " .. tostring(gone))
end)

-- Options > Who to remember > Forget everyone I haven't added: every
-- stranger beat that names someone who is not a companion goes
ns.Listen("metForgotten", function()
    S.talks = {}
    local gone = ns.VolumeRemoveBeats(function(b)
        if b.kind ~= "stranger" then return false end
        for _, n in ipairs(Names(b)) do
            if not (ns.CompanionByName and ns.CompanionByName(n)) then return true end
        end
        return false
    end, true)
    ns.Debug("info", "stranger beats forgotten: " .. gone)
    if ns.VolumeDropPerson then
        ns.VolumeDropPerson(function(n) return not (ns.CompanionByName and ns.CompanionByName(n)) and not S.IsMe(n) end)
    end
    if ns.VolumeRetellCiting then
        ns.VolumeRetellCiting(function(k)
            return k:sub(1, 2) == "p:" and not (ns.CompanionByName and ns.CompanionByName(k:sub(3)))
        end)
    end
end)
