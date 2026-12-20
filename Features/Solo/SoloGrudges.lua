-- Solo living volumes (1.4, milestone 2, package G): grudges and revenge.
-- Hears your own deaths (playerDeath, then playerDeathBlow when the death
-- recap is late) and the foes you bring down (playerSlain), and turns them
-- into beats through the one door ns.VolumeBeat:
--  * one "death" beat per death, with every fact of the death signal (the
--    fall narrator words it later: foe, where the name came from, blow,
--    cause, player or not, creature id, kind, level, type);
--  * a grudge per foe, kept in RetoldDB.chars[char].grudges (40 at most).
--    It opens after one death to an elite, a rare or a player, two to an
--    ordinary creature, and then makes a "grudge" beat;
--  * "revenge" when a foe of an open or unfinished grudge falls: the grudge
--    is settled and the beat goes to the grudge's own volume (an epilogue
--    when that one is bound), with who stood with you and the levels since;
--  * "elite" and "rare" beats for named kills outdoors, thirty minutes per foe.
-- Plain facts only: names, ids, numbers, keys. The words are milestone 3's.
--
-- A grudge (how it would read: "Grimtooth Ravager had killed her twice on
-- the Raven Hill road; five levels later she came back for him"):
--   id        "G:<key>:<firstAt>" (unique for the character)
--   key       the foe's lower name, or "<lower name>:<creatureId>" when a
--             second creature of the same name is known to be another
--   foe, creatureId, isPlayer, foeLv, unitKind (the game's classification),
--   foeType, kind ("elite" | "rare" | "pvp" | "mob")
--   status    "brewing" (one death to an ordinary creature, not a grudge
--             yet; it lapses after G.LAPSE, seven days, and a death after
--             that counts as the first again) | "open" | "unfinished" (its volume was bound at level
--             60, it can still be settled) | "settled"
--   deaths, deathList (the last five: at, zone, sub, mapId, x, y, lv, blow),
--   lastBlow, zone, sub, firstAt, lastAt, openedAt, playerLv (your level
--   when it opened), volumeId (the volume its grudge beat went to)
--   settledAt, settledZone, settledSub, settledLv, settledVia, settledLvDiff
-- A settled grudge whose foe kills you again stays in the ledger under
-- "<key>#<settledAt>" and a new one begins under the key.
--
-- Trust (the author's rulings of 17 Dec):
--  * a death to the world (a fall, drowning) names no foe, even with a
--    hostile target. A foe taken only from your target is kept only when it
--    was fighting you as you fell (its target was you or your pet, or it
--    was in combat with you); else the death keeps no foe;
--  * by the dead-unit path a creature settles nothing unless you fought it
--    (you had it as target, or it had you, your pet or your group as its
--    target while it lived), so a guard's kill in sight is not yours;
--  * an enemy player by the dead-unit path may be feigning death: it
--    settles only when the honor line agrees, or the unit is still dead
--    two seconds later (and you fought it);
--  * nothing inside an instance: no grudges in battlegrounds or arenas,
--    and dungeons and raids have their own books.
--   signals: grudgeOpened(g), grudgeSettled(g)
local ADDON, ns = ...

local G = {}
ns.soloGrudges = G

G.CAP = 40              -- grudges a character keeps
G.DEATHS = 5            -- deaths a grudge remembers
G.ENGAGED = 120         -- s: a foe fought this recently counts as yours
G.FEIGN_WAIT = 2        -- s: an enemy player must still be dead this long after
G.HONOR_NEAR = 10       -- s: an honor line this close agrees with a kill
G.NAMED_CD = 1800       -- s: one elite or rare beat per foe
G.LAPSE = 7 * 86400     -- s: one death to an ordinary creature is forgotten after this

local engaged = {}      -- lower name -> GetTime() you last fought it
local honorAt = {}      -- lower name -> GetTime() of its honor line
local pendingDeath = nil -- { proof } while the death recap is late
local watching = false  -- UNIT_TARGET is switched on for this fight

local function Now() return time and time() or 0 end
local function Clock() return GetTime and GetTime() or 0 end
local function Str(v)
    local s = ns.SafeStr(v)
    return (s and s ~= "") and s or nil
end
local function Seen(what, v) if ns.SelfCheckSeen then ns.SelfCheckSeen(what, v) end end
local function Low(name) return type(name) == "string" and name:lower() or nil end

-- =========================================================
-- The beat kinds
-- =========================================================
ns.RegisterBeatKind("death", { pri = 3, weighty = true, routine = true, at60 = true, cityOk = true, ghostOk = true, art = "death" })
ns.RegisterBeatKind("grudge", { pri = 5, weighty = true, at60 = true, cityOk = true, ghostOk = true, art = "grudge" })
ns.RegisterBeatKind("revenge", { pri = 6, weighty = true, at60 = true, cityOk = true, art = "revenge" })
ns.RegisterBeatKind("elite", { pri = 4, weighty = false, routine = true, at60 = true, cooldown = G.NAMED_CD, art = "elite" })
ns.RegisterBeatKind("rare", { pri = 4, weighty = true, routine = true, at60 = true, cooldown = G.NAMED_CD, art = "rare" })

-- =========================================================
-- The store
-- =========================================================
local function On()
    if ns.Get("soloVolumes") == false then return false end
    if not ns.Dormant or ns.Dormant() then return false end
    return ns.Me and ns.Me() and type(RetoldDB) == "table" and true or false
end

function G.Mine()
    if not On() then return nil end
    local c = ns.CharState()
    if type(c.grudges) ~= "table" then c.grudges = {} end
    return c.grudges
end

local function Live(g) return type(g) == "table" and (g.status == "open" or g.status == "unfinished") end

-- (the author's ruling of 17 Dec) a lone death to an ordinary creature that
-- never became a grudge lapses after seven days; elites, rares and players
-- open a grudge at once, so nothing of theirs ever lapses
function G.Lapsed(g, now)
    return type(g) == "table" and g.status == "brewing" and (now or Now()) - (tonumber(g.lastAt) or 0) > G.LAPSE
end

-- The grudge of a foe: by name, told apart by creature id where both are known
function G.Find(name, cid)
    local mine = G.Mine()
    local low = Low(name)
    if not (mine and low) then return nil end
    if cid then
        local g = mine[low .. ":" .. cid]
        if type(g) == "table" then return g, low .. ":" .. cid end
    end
    local g = mine[low]
    if type(g) == "table" and (not cid or not g.creatureId or g.creatureId == cid) then return g, low end
    return nil
end

-- Is there a grudge waiting to be settled
function G.AnyLive()
    for _, g in pairs(G.Mine() or {}) do
        if Live(g) then return true end
    end
    return false
end

-- Keep 40: first the creatures that never became a grudge, then the settled,
-- the unfinished and at last the open ones, oldest first in each
local DROP = { brewing = 1, settled = 2, unfinished = 3, open = 4 }
function G.Prune()
    local mine = G.Mine()
    if not mine then return 0 end
    local n, dropped, now = 0, 0, Now()
    for k, g in pairs(mine) do
        if G.Lapsed(g, now) then mine[k] = nil dropped = dropped + 1 end
    end
    for _ in pairs(mine) do n = n + 1 end
    while n > G.CAP do
        local worst, wr, wt
        for k, g in pairs(mine) do
            local r = type(g) == "table" and (DROP[g.status] or 0) or 0
            local t = type(g) == "table" and (tonumber(g.settledAt) or tonumber(g.lastAt) or 0) or 0
            if not worst or r < wr or (r == wr and t < wt) then worst, wr, wt = k, r, t end
        end
        mine[worst] = nil
        n, dropped = n - 1, dropped + 1
    end
    if dropped > 0 then ns.Debug("info", "solo grudges trimmed: " .. dropped) end
    return dropped
end

local function GrudgeKind(isPlayer, unitKind)
    if isPlayer then return "pvp" end
    if unitKind == "rare" or unitKind == "rareelite" or unitKind == "worldboss" then return "rare" end
    if unitKind == "elite" then return "elite" end
    return "mob"
end
local RANK = { mob = 1, elite = 2, rare = 3, pvp = 3 }

-- =========================================================
-- Who fought whom (memory only, emptied as it ages)
-- =========================================================
local function Sweep(now)
    for k, t in pairs(engaged) do if now - t > G.ENGAGED then engaged[k] = nil end end
    for k, t in pairs(honorAt) do if now - t > 60 then honorAt[k] = nil end end
end

local function Is(a, b) return UnitIsUnit and ns.SafeBool(UnitIsUnit(a, b)) == true or false end
local function Exists(u) return UnitExists and ns.SafeBool(UnitExists(u)) == true or false end

-- You, your pet or someone of your group
local function Ours(u)
    if not Exists(u) then return false end
    if Is(u, "player") or Is(u, "pet") then return true end
    if UnitInParty and ns.SafeBool(UnitInParty(u)) then return true end
    if UnitInRaid and ns.SafeNum(UnitInRaid(u)) then return true end
    return false
end

local function Mark(u)
    if not (Exists(u) and ns.FoeHostile and ns.FoeHostile(u)) then return end
    local low = Low(Str(UnitName(u)))
    if low then engaged[low] = Clock() end
end

-- A hostile unit you or yours were fighting: your target, your pet's
-- target, or one whose target is you, your pet or your group
local function Look(u)
    if not Exists(u) then return false end
    if u == "target" or u == "pettarget" or Ours(u .. "target") then Mark(u) end
    return false
end

function G.Fought(name, now)
    local low = Low(name)
    local t = low and engaged[low]
    return t ~= nil and (now or Clock()) - t <= G.ENGAGED
end

ns.On("PLAYER_TARGET_CHANGED", function() Look("target") end)

local function OnUnitTarget(_, unit)
    unit = ns.SafeStr(unit)
    if not unit then return end
    if unit == "pet" then Look("pettarget") return end
    if unit == "target" or unit == "focus" or unit == "mouseover" or unit:match("^nameplate%d+$") then Look(unit) end
end

local function Watch(on)
    on = on and true or false
    if on == watching then return end
    watching = on
    if ns.EventSwitch then ns.EventSwitch("UNIT_TARGET", OnUnitTarget, on) end
end

ns.On("PLAYER_REGEN_DISABLED", function()
    Sweep(Clock())
    local want = G.AnyLive()
    Watch(want)
    if want and ns.EachFoeInSight then ns.EachFoeInSight(Look) end
    Look("target"); Look("pettarget")
end)
ns.On("PLAYER_REGEN_ENABLED", function() Watch(false) end)

-- The unit watch of the kill signal: only while a grudge waits (asked at
-- login: the kill watch loads after this file)
ns.On("PLAYER_LOGIN", function()
    if ns.KillWatchWanted then ns.KillWatchWanted(function() return G.AnyLive() end) end
end)

-- =========================================================
-- Your death
-- =========================================================
-- Was the target you had (the fallback foe) fighting you as you fell
local function TargetProof(info)
    if info.foeFrom ~= "target" then return true end
    local u = ns.FoeUnitByName and ns.FoeUnitByName(info.foe)
    if not u then return false end
    if Is(u .. "target", "player") or Is(u .. "target", "pet") then return true end
    if UnitThreatSituation then
        local ok, s = pcall(UnitThreatSituation, "player", u)
        if ok and ns.SafeNum(s) then return true end
    end
    return UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat(u)) == true or false
end

local FOE_FIELDS = { "foe", "foeFrom", "isPlayer", "creatureId", "foeLv", "kind", "foeType" }
local DEATH_FIELDS = { "at", "where", "zone", "sub", "mapId", "x", "y", "lv", "foe", "foeFrom", "blow", "cause", "env",
    "isPlayer", "creatureId", "foeLv", "foeType", "hp" }

local function Pin(t)
    if ns.Get("recordWay") == false then return nil, nil end
    return t.x, t.y
end

-- Open, grow or begin a grudge for the foe of a death. Returns it.
local function Count(info)
    local mine = G.Mine()
    if not mine then return nil end
    local name, cid = info.foe, info.creatureId
    if info.isPlayer and ns.Get("volumePvP") == false then return nil end
    local g, key = G.Find(name, cid)
    if g and G.Lapsed(g, info.at) then
        -- (a week or more since that one death: this is the first again)
        mine[key] = nil
        g = nil
    end
    if g and g.status == "settled" then
        -- (the old one stays in the ledger; a new grudge begins)
        mine[key .. "#" .. tostring(g.settledAt or g.lastAt)] = g
        mine[key] = nil
        g = nil
    end
    if not g then
        key = Low(name)
        local same = mine[key]
        if type(same) == "table" and cid and same.creatureId and same.creatureId ~= cid then key = key .. ":" .. cid end
        g = { key = key, foe = name, firstAt = info.at, deaths = 0, deathList = {}, status = "brewing" }
        g.id = "G:" .. key .. ":" .. tostring(info.at)
        mine[key] = g
    end
    g.deaths = (g.deaths or 0) + 1
    g.lastAt = info.at
    g.lastBlow = info.blow or g.lastBlow
    g.zone, g.sub = info.zone or g.zone, info.sub or g.sub
    if cid then g.creatureId = cid end
    if info.isPlayer ~= nil then g.isPlayer = info.isPlayer end
    g.foeLv = info.foeLv or g.foeLv
    g.unitKind = info.foeKind or g.unitKind
    g.foeType = info.foeType or g.foeType
    local kind = GrudgeKind(g.isPlayer, g.unitKind)
    if not g.kind or RANK[kind] > (RANK[g.kind] or 0) then g.kind = kind end
    local x, y = Pin(info)
    local list = g.deathList
    list[#list + 1] = { at = info.at, zone = info.zone, sub = info.sub, mapId = info.mapId, x = x, y = y, lv = info.lv, blow = info.blow }
    while #list > G.DEATHS do table.remove(list, 1) end
    return g
end

local function Open(g, info, deathVolId)
    g.status = "open"
    g.openedAt = info.at
    g.playerLv = info.lv
    local x, y = Pin(info)
    -- how it would read: "From that night on, the Ravager was hers to find"
    local beat, vol, waitId = ns.VolumeBeat("grudge", {
        at = info.at, sub = info.sub, mapId = info.mapId, x = x, y = y, lv = info.lv,
        foe = g.foe, foeKind = g.kind, unitKind = g.unitKind, isPlayer = g.isPlayer, creatureId = g.creatureId,
        foeLv = g.foeLv, foeType = g.foeType, blow = info.blow, deaths = g.deaths, grudgeId = g.id,
    })
    if beat and type(vol) == "table" then
        g.volumeId = vol.id
    elseif vol == "waiting" then
        g.volumeId = waitId
    else
        g.volumeId = deathVolId
    end
    ns.Debug("info", string.format("solo grudge opened: %s, %d deaths%s", g.kind, g.deaths, g.volumeId and "" or ", no volume"))
    Seen("solo grudge opened", g.kind)
    ns.Notify("grudgeOpened", g)
end

-- One death, with its final facts
function G.Death(info, proof)
    if type(info) ~= "table" or not On() then return end
    if info.inside then
        ns.Debug("verbose", "solo death left out: inside " .. tostring(info.instType or "an instance"))
        return
    end
    local facts = {}
    for _, k in ipairs(DEATH_FIELDS) do facts[k] = info[k] end
    facts.foeKind = info.kind
    -- a death to the world names no foe; a target fallback needs its proof
    if facts.cause or (facts.foeFrom == "target" and not proof) then
        if facts.foe then ns.Debug("info", "solo death: the target was not proven, no foe kept") end
        for _, k in ipairs(FOE_FIELDS) do facts[k] = nil end
        facts.foeKind = nil
    end
    -- how it would read: the fall narrator's own lines ("The Ravager's Rend
    -- took her on the Raven Hill road")
    local beat, vol, waitId = ns.VolumeBeat("death", facts)
    local volId = (beat and type(vol) == "table" and vol.id) or (vol == "waiting" and waitId) or nil
    ns.Debug("info", "solo death: " .. (beat and "kept" or ("not kept, " .. tostring(vol)))
        .. (facts.foe and (", foe from " .. tostring(facts.foeFrom)) or (facts.cause and ", the world" or ", no foe")))
    if not facts.foe then return end
    local g = Count(facts)
    if not g then return end
    if g.status == "brewing" and (g.kind ~= "mob" or g.deaths >= 2) then Open(g, facts, volId) end
    G.Prune()
end

ns.Listen("playerDeath", function(info)
    if type(info) ~= "table" then return end
    -- (a late recap may still change the foe: wait for the second word, it always comes)
    if pendingDeath then G.Death(pendingDeath.info, pendingDeath.proof) end
    local proof = TargetProof(info)
    if info.pending then
        pendingDeath = { info = info, proof = proof }
        return
    end
    pendingDeath = nil
    G.Death(info, proof)
end)

ns.Listen("playerDeathBlow", function(info)
    if type(info) ~= "table" then return end
    local p = pendingDeath
    pendingDeath = nil
    G.Death(info, p and p.proof)
end)

-- =========================================================
-- A foe brought down
-- =========================================================
local function Inside()
    if not IsInInstance then return false end
    local ok, inside = pcall(IsInInstance)
    return ok and ns.SafeBool(inside) == true
end

-- Who stood with you: the group's full names (only while other players may
-- be named in volumes) and how many
local function Company()
    local n = GetNumGroupMembers and ns.SafeNum(GetNumGroupMembers()) or 0
    if n <= 0 then return nil, 0 end
    local raid = IsInRaid and ns.SafeBool(IsInRaid()) == true
    local names, count = {}, 0
    for i = 1, raid and 40 or 4 do
        local u = (raid and "raid" or "party") .. i
        if Exists(u) and not Is(u, "player") then
            count = count + 1
            if ns.Get("volumeStrangers") ~= false and #names < 8 then
                local name = ns.GetUnitFullName and ns.GetUnitFullName(u) or Str(UnitName(u))
                if name then
                    local classFile
                    if UnitClass then classFile = select(2, UnitClass(u)) end
                    names[#names + 1] = { name = name, classFile = ns.SafeStr(classFile) }
                end
            end
        end
    end
    return (#names > 0) and names or nil, count
end

function G.Settle(g, info, via)
    if not Live(g) then return false end
    local was = g.status
    local lv = tonumber(info.lv) or (UnitLevel and ns.SafeNum(UnitLevel("player"))) or nil
    g.status = "settled"
    g.settledAt = tonumber(info.at) or Now()
    g.settledZone, g.settledSub, g.settledLv, g.settledVia = info.zone, info.sub, lv, via
    g.settledLvDiff = (lv and tonumber(g.playerLv)) and (lv - g.playerLv) or nil
    local with, count = Company()
    local x, y = Pin(info)
    local opts
    local mine = ns.soloVol and ns.soloVol.Mine and ns.soloVol.Mine()
    if g.volumeId and mine and mine[g.volumeId] then opts = { volumeId = g.volumeId } end
    -- how it would read: "Five levels later she found the Ravager again, with
    -- Vessa Ashgrove at her side, and this time it was the Ravager that fell"
    local beat, vol = ns.VolumeBeat("revenge", {
        at = g.settledAt, sub = info.sub, mapId = info.mapId, x = x, y = y, lv = lv,
        foe = g.foe, foeKind = g.kind, isPlayer = g.isPlayer, creatureId = g.creatureId, foeLv = info.foeLv or g.foeLv,
        grudgeId = g.id, deaths = g.deaths, lvDiff = g.settledLvDiff, wasUnfinished = (was == "unfinished") or nil,
        with = with, withCount = count > 0 and count or nil, via = via,
    }, opts)
    ns.Debug("info", string.format("solo grudge settled: %s by %s, %s%s", g.kind, via, beat and "beat kept" or ("no beat, " .. tostring(vol)),
        beat and beat.isEpilogue and " (epilogue)" or ""))
    Seen("solo grudge settled", via)
    ns.Notify("grudgeSettled", g)
    return true
end

-- An elite or a rare brought down outdoors
local function Named(info)
    if info.isPlayer then return end
    local k = info.kind
    local kind = (k == "rare" or k == "rareelite" or k == "worldboss") and "rare" or (k == "elite" and "elite") or nil
    if not kind then return end
    local x, y = Pin(info)
    -- how it would read: "Below Raven Hill the old ogre lord finally fell"
    local beat, why = ns.VolumeBeat(kind, {
        at = info.at, sub = info.sub, mapId = info.mapId, x = x, y = y, lv = info.lv,
        foe = info.foe, foeKind = k, foeLv = info.foeLv, foeType = info.foeType, creatureId = info.creatureId,
        via = info.via, cdKey = Low(info.foe),
    })
    ns.Debug("verbose", "solo " .. kind .. " kill: " .. (beat and "kept" or tostring(why)))
end

local pvpWait = {}      -- lower name -> true while an enemy player's fall is checked

local function Confirmed(info)
    local low = Low(info.foe)
    pvpWait[low] = nil
    local g = G.Find(info.foe, info.creatureId)
    if g then G.Settle(g, info, info.via) end
end

-- Is the enemy player of this name still lying dead
local function StillDead(name)
    local u = ns.FoeUnitByName and ns.FoeUnitByName(name)
    if not u then return false end
    if UnitIsFeignDeath and ns.SafeBool(UnitIsFeignDeath(u)) == true then return false end
    return UnitIsDeadOrGhost and ns.SafeBool(UnitIsDeadOrGhost(u)) == true or false
end

function G.Slain(info)
    if type(info) ~= "table" or not On() or type(info.foe) ~= "string" then return end
    if Inside() then return end
    local now = Clock()
    Sweep(now)
    local via = info.via
    local fought = via ~= "unit" or G.Fought(info.foe, now)
    local g = G.Find(info.foe, info.creatureId)
    if Live(g) then
        if g.isPlayer and ns.Get("volumePvP") == false then return end
        if via == "unit" and g.isPlayer then
            local low = Low(info.foe)
            if honorAt[low] and now - honorAt[low] <= G.HONOR_NEAR then Confirmed(info) return end
            if pvpWait[low] then return end
            pvpWait[low] = true
            if C_Timer and C_Timer.After then
                C_Timer.After(G.FEIGN_WAIT, function()
                    if not pvpWait[low] then return end
                    pvpWait[low] = nil
                    if G.Fought(info.foe) and StillDead(info.foe) then
                        Confirmed(info)
                    else
                        ns.Debug("info", "solo grudge: an enemy player's fall was not confirmed")
                    end
                end)
            end
            return
        end
        if not fought then
            ns.Debug("info", "solo grudge: a foe fell in sight that you did not fight, nothing settled")
            return
        end
        G.Settle(g, info, via)
        return
    end
    if fought then Named(info) end
end

ns.Listen("playerSlain", G.Slain)

-- The honor line: an enemy player you (or your group) brought down
local honorPatterns
local function HonorName(msg)
    local text = Str(msg)
    if not text then return nil end
    if not honorPatterns then
        honorPatterns = {}
        for _, gname in ipairs({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK" }) do
            local fmt = _G[gname]
            if type(fmt) == "string" and fmt:find("^%%[1$]*s") and ns.FormatToPattern then
                honorPatterns[#honorPatterns + 1] = ns.FormatToPattern(fmt)
            end
        end
        honorPatterns[#honorPatterns + 1] = "^(.-) dies, honorable kill"
    end
    for _, p in ipairs(honorPatterns) do
        local name = text:match(p)
        if name and name ~= "" then return name end
    end
    return nil
end
G.HonorName = HonorName

ns.On("CHAT_MSG_COMBAT_HONOR_GAIN", function(_, msg)
    local name = HonorName(msg)
    if not name or not On() or Inside() then return end
    if ns.StripRealm then name = ns.StripRealm(name) or name end
    local low = Low(name)
    honorAt[low] = Clock()
    local g = G.Find(name)
    if not (Live(g) and g.isPlayer) or ns.Get("volumePvP") == false then return end
    -- (a fall already seen by its unit, or one never seen: the line is enough)
    local info = { foe = g.foe, at = Now(), via = "honor", isPlayer = true }
    local map = ns.soloVol and ns.soloVol.CurrentMap and ns.soloVol.CurrentMap()
    if map then
        info.mapId = map
        local _, x, y = ns.soloVol.Pin()
        info.x, info.y = x, y
    end
    info.zone = Str(GetRealZoneText and GetRealZoneText())
    info.sub = Str(GetSubZoneText and GetSubZoneText())
    info.lv = UnitLevel and ns.SafeNum(UnitLevel("player")) or nil
    Confirmed(info)
end)

-- =========================================================
-- Level 60: open grudges of bound volumes are left unfinished
-- =========================================================
function G.Unfinish()
    local lv = UnitLevel and ns.SafeNum(UnitLevel("player")) or 0
    if lv < 60 then return 0 end
    local n = 0
    local vols = ns.soloVol and ns.soloVol.Mine and ns.soloVol.Mine() or {}
    for _, g in pairs(G.Mine() or {}) do
        if type(g) == "table" and g.status == "open" then
            local vol = g.volumeId and vols[g.volumeId]
            if not vol or vol.state == "bound" then
                g.status = "unfinished"
                n = n + 1
            end
        end
    end
    if n > 0 then ns.Debug("info", "solo grudges left unfinished: " .. n) end
    return n
end

ns.Listen("volumeBound", function() G.Unfinish() end)
ns.On("PLAYER_LEVEL_UP", function() G.Unfinish() end)
ns.On("PLAYER_ENTERING_WORLD", function() G.Unfinish() end)
