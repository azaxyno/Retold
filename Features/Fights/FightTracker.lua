local ADDON_NAME, ns = ...

-- =========================================================
-- Fights (0.8.0: split out of Chronicle.lua): the fight tracker. One
-- [FIGHT] line per fight, easy streaks folded into [FIGHTS], [KILL] for
-- elites, rares and named foes, the rich [BOSS KILL] detail.
-- =========================================================
local C = ns.ChronicleState
local Run, Line, Me, InInstance, Clock, Times = C.Run, C.Line, C.Me, C.InInstance, C.Clock, C.Times

local function UnitKey(u)
    local guid = UnitGUID and ns.SafeStr(UnitGUID(u))
    if guid then return guid end
    local n = ns.SafeStr(UnitName(u))
    return n and (n .. ":" .. u) or nil
end

local function EnemyKind(u)
    local cls = ns.SafeStr(UnitClassification(u)) or "normal"
    if ns.IsBossUnit(u) then return "boss" end
    if cls == "worldboss" then return "boss" end
    if cls == "rareelite" then return "rare elite" end
    if cls == "rare" then return "rare" end
    if cls == "elite" then return "elite" end
    return "normal"
end

function ns.FightBegin()
    if C.fight or not Run() then return end
    C.fight = {
        start = GetTime(), enemies = {}, order = {}, swaps = {}, low = {}, fell = {},
        kills = 0, killNames = {}, fled = 0, coin = 0, saves = {}, cc = {}, cries = {},
        spells = {}, spellOrder = {}, kicks = {}, kickOrder = {}, blows = {}, blowOrder = {},
        joined = 0,
    }
    C.enemySeen = {}
    if UnitExists("target") then ns.FightSeeUnit("target") end
end

-- 0.8.0: the fight in progress (its start time), or nil
function ns.FightId()
    return C.fight and C.fight.start or nil
end

local function AddEnemy(name, kind)
    local f = C.fight
    if not f or not name then return end
    local e = f.enemies[name]
    if not e then
        e = { count = 0, kind = kind }
        f.enemies[name] = e
        table.insert(f.order, name)
    end
    e.count = e.count + 1
end

local function NoteKill(name, kind, u)
    local run = Run()
    if not run then return end
    run.foesDefeated = (run.foesDefeated or 0) + 1
    run.killCounts = run.killCounts or {}
    run.killCounts[name] = (run.killCounts[name] or 0) + 1
    local f = C.fight
    if f then
        f.kills = f.kills + 1
        f.killNames[name] = (f.killNames[name] or 0) + 1
    end
    if kind == "boss" then return end -- [BOSS KILL] covers it
    local notable = (kind == "rare" or kind == "rare elite") or (kind == "elite" and not InInstance())
    if notable then
        run.kills = run.kills or {}
        if #run.kills < 60 then table.insert(run.kills, name) end
        local who = (u == "target" or not IsInGroup or not IsInGroup()) and Me() or "the party"
        -- 1.0: a named foe says who finished it (Features/Fights/LastBlow.lua)
        local finish = (kind ~= "elite") and ns.LastBlowTail and ns.LastBlowTail(name, u) or nil
        Line("kills", string.format("[KILL] %s defeats %s (%s)", who, name, kind) .. (finish and (" - " .. finish) or ""))
    end
end

-- 0.8.2: a killing blow a party member landed (only the detailed combat
-- log tells it: Features/Fights/CombatLog.lua). Kept on the fight, for
-- its line, and on the run, for the Full Log's header and the map.
function ns.FightNoteBlow(who)
    local run = Run()
    if not run or type(who) ~= "string" or who == "" then return end
    run.blows = run.blows or {}
    run.blows[who] = (run.blows[who] or 0) + 1
    local f = C.fight
    if not f then return end
    if not f.blows[who] then table.insert(f.blowOrder, who) end
    f.blows[who] = (f.blows[who] or 0) + 1
end

-- "killing blows: Thal 3, Mira 1" (most first), or nil
local function BlowText(blows, order)
    if type(blows) ~= "table" or type(order) ~= "table" or #order == 0 then return nil end
    local list = {}
    for i, who in ipairs(order) do list[i] = who end
    table.sort(list, function(a, b)
        if blows[a] ~= blows[b] then return blows[a] > blows[b] end
        return a < b
    end)
    local parts = {}
    for _, who in ipairs(list) do parts[#parts + 1] = who .. " " .. blows[who] end
    return "killing blows: " .. table.concat(parts, ", ")
end
ns.FightBlowText = BlowText

-- Called by the combat poller for every unit token it looks at, and on
-- UNIT_HEALTH: living enemies join the fight, dead ones count as kills.
function ns.FightSeeUnit(u)
    if not UnitExists(u) then return end
    local key = UnitKey(u)
    if not key then return end
    if ns.SafeBool(UnitIsPlayer(u)) then
        -- 0.5.0: an enemy player who dies in your fight counts as a PvP kill
        if C.fight and ns.SafeBool(UnitIsDead(u)) and ns.SafeBool(UnitCanAttack("player", u)) and not C.killSeen[key] then
            C.killSeen[key] = true
            local run = Run()
            if run then
                run.pvpKills = (run.pvpKills or 0) + 1
                local who = ns.GetUnitFullName(u) or ns.SafeStr(UnitName(u))
                if who then Line("kills", string.format("[PVP] %s defeats %s", Me(), who)) end
            end
        end
        return
    end
    local name = ns.SafeStr(UnitName(u))
    if not name then
        -- 0.7.1: the client hides this foe (dungeons): kills can't be seen
        if C.fight then C.fight.blind = true end
        return
    end
    if ns.SafeBool(UnitIsDead(u)) then
        local info = C.enemySeen[key]
        if info and not C.killSeen[key] then
            C.killSeen[key] = true
            NoteKill(name, info.kind, u)
        end
        return
    end
    if not C.fight or C.enemySeen[key] then return end
    if not ns.SafeBool(UnitCanAttack("player", u)) then return end
    if UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat(u)) ~= true then return end
    local kind = EnemyKind(u)
    local info = { name = name, kind = kind }
    C.enemySeen[key] = info
    AddEnemy(name, kind)
    -- 1.1.0: a foe still unhurt that shows up well into a fight came into
    -- it late (a second pack, a runner's friends, a patrol)
    local f = C.fight
    local now = GetTime()
    if (now - f.start) >= ns.Limit("fightJoinSec") and (ns.HealthPct(u) or 0) >= 95 then
        info.joined = true
        f.joined = f.joined + 1
        if not f.joinAt then
            f.joinAt = now
            f.joinAfterFlee = f.fledAt ~= nil and (now - f.fledAt) <= 30
        end
    end
end

-- 1.1.0: who a foe went for when it was first seen fighting (the combat
-- poller tells it: a party member, or a pet with its owner). Kept for
-- the fight's first foe and for the first foe that joined late; the
-- [FIGHT] line tells them only when someone fell in the fight. A first
-- foe that went for the tank is ordinary tanking and is not told.
function ns.FightNoteHolder(key, holder, owner, isTank)
    local f = C.fight
    local info = key and C.enemySeen and C.enemySeen[key]
    if not f or not info or info.holder or type(holder) ~= "string" or holder == "" then return end
    info.holder = holder
    if f.first == nil and not info.joined then f.first = (not isTank) and { who = holder, owner = owner } or false end
    if info.joined and not f.joinFirst then f.joinFirst = { who = holder, owner = owner } end
end

function ns.FightNoteAggro(mobName, fromName, toName)
    local f = C.fight
    if not f or not fromName or not toName then return end
    local s = string.format("%s took aggro from %s", toName, fromName)
    for _, v in ipairs(f.swaps) do if v == s then return end end
    if #f.swaps < 3 then table.insert(f.swaps, s) end
end

function ns.FightNoteLow(who)
    local f = C.fight
    if not f or not who then return end
    for _, v in ipairs(f.low) do if v == who then return end end
    table.insert(f.low, who)
end

function ns.FightNoteDeath(who, isSelf)
    local f = C.fight
    if not f or not who then return end
    table.insert(f.fell, who)
    if isSelf then
        f.selfDied = true
        local run = Run()
        if run and UnitExists("target") and ns.SafeBool(UnitIsPlayer("target")) and ns.SafeBool(UnitCanAttack("player", "target")) then
            run.pvpDeaths = (run.pvpDeaths or 0) + 1
        end
    end
end

-- 0.5.0: abilities used in the fight, for the [FIGHT] line. Returns true
-- when the spell was folded (so no standalone [SPELL] line is needed).
-- 0.8.0: each spell is counted, so the line names the moves each person
-- used most ("used Raptor Strike x6, Mongoose Bite x3, Wing Clip"), and
-- the whole run's moves add up in run.kit for the "Kit (Name):" lines.
local KIT_SPELLS = 30 -- distinct spells kept per person in run.kit
local function NoteKit(who, spell)
    local run = Run()
    if not run or not ns.LogOn("fights") then return end
    local name = (who == "you") and (ns.PlayerName and ns.PlayerName() or Me()) or who
    run.kit = run.kit or {}
    local k = run.kit[name]
    if not k then
        local n = 0
        for _ in pairs(run.kit) do n = n + 1 end
        if n >= 10 then return end
        k = {}
        run.kit[name] = k
    end
    if k[spell] then k[spell] = k[spell] + 1 return end
    local n = 0
    for _ in pairs(k) do n = n + 1 end
    if n < KIT_SPELLS then k[spell] = 1 end
end
ns.NoteKitSpell = NoteKit

function ns.FightNoteSpell(who, spell)
    if not who or not spell then return false end
    NoteKit(who, spell)
    local f = C.fight
    if not f or not ns.LogOn("fights") then return false end
    local counts = f.spells[who]
    if not counts then
        if #f.spellOrder >= 4 then return true end
        counts = {}
        f.spells[who] = counts
        table.insert(f.spellOrder, who)
    end
    counts[spell] = (counts[spell] or 0) + 1
    return true
end

-- "Raptor Strike x6, Mongoose Bite x3, Wing Clip": the most used first
local function TopSpells(counts, max)
    local list = {}
    for sp, n in pairs(counts or {}) do table.insert(list, { sp = sp, n = n }) end
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.sp < b.sp end)
    local out = {}
    for i = 1, math.min(max or 4, #list) do
        out[i] = list[i].n > 1 and (list[i].sp .. " x" .. list[i].n) or list[i].sp
    end
    return out
end
ns.TopSpells = TopSpells

local function SpellText(spells, order)
    local parts = {}
    for _, who in ipairs(order) do
        local list = TopSpells(spells[who], 3)
        if #list > 0 then
            if who == "you" then
                table.insert(parts, 1, "used " .. table.concat(list, ", "))
            else
                table.insert(parts, who .. ": " .. table.concat(list, ", "))
            end
        end
    end
    return table.concat(parts, "; ")
end

-- 0.7.1: fight moments for the boss line and the [FIGHT] line
local function AddOnce(list, v, cap)
    for _, x in ipairs(list) do if x == v then return end end
    if #list < (cap or 3) then table.insert(list, v) end
end
function ns.FightNoteSave(who, spell)
    if C.fight and who and spell then AddOnce(C.fight.saves, who .. " (" .. spell .. ")") end
end
function ns.FightNoteCC(who, spell)
    if C.fight and who and spell then AddOnce(C.fight.cc, who .. " was hit by " .. spell, 2) end
end
-- 0.8.0: interrupts in this fight, for the boss line ("Thal interrupted 2 casts")
function ns.FightNoteKick(who)
    local f = C.fight
    if not f or not who then return end
    if not f.kicks[who] then table.insert(f.kickOrder, who) end
    f.kicks[who] = (f.kicks[who] or 0) + 1
end
local function KickText(f)
    local t = {}
    for _, who in ipairs(f.kickOrder or {}) do
        local n = f.kicks[who]
        t[#t + 1] = who .. " interrupted " .. (n == 1 and "a cast" or (n .. " casts"))
    end
    return t
end
-- Party chat in a fight that cries for help ("heal!", "oom", "help")
local CRIES = {
    { "%f[%a]oom%f[%A]", "ran out of mana" }, { "no mana", "ran out of mana" }, { "out of mana", "ran out of mana" },
    { "%f[%a]heal", "called for healing" }, { "%f[%a]help%f[%A]", "called for help" }, { "%f[%a]run%f[%A]", "called to run" },
    { "dying", "called for healing" },
}
function ns.FightNoteCry(who, msg)
    if not C.fight or not who or not msg then return end
    local low = msg:lower()
    for _, c in ipairs(CRIES) do
        if low:find(c[1]) then AddOnce(C.fight.cries, who .. " " .. c[2]) return end
    end
end
-- The current fight's moments as " - "-joined text (or ""), for the boss line
function ns.FightDetail()
    local f = C.fight
    if not f then return "" end
    local bits = {}
    if #f.fell > 0 then table.insert(bits, table.concat(f.fell, ", ") .. " fell") end
    if #f.low > 0 then table.insert(bits, table.concat(f.low, ", ") .. " got low") end
    for _, v in ipairs(f.saves) do table.insert(bits, (v:gsub(" %(", " pulled back from the brink (", 1))) end
    for _, v in ipairs(KickText(f)) do table.insert(bits, v) end
    for _, v in ipairs(f.cries) do table.insert(bits, v) end
    for _, v in ipairs(f.cc) do table.insert(bits, v) end
    local st = SpellText(f.spells, f.spellOrder)
    if st ~= "" then table.insert(bits, st) end
    local bt = BlowText(f.blows, f.blowOrder)
    if bt then table.insert(bits, bt) end
    return table.concat(bits, " - ")
end
-- The boss line told this fight's story: no [FIGHT] line for it
function ns.FightMarkBoss()
    if C.fight then C.fight.bossDone = true end
end

function ns.FightNoteCoin(copper)
    if C.fight then C.fight.coin = C.fight.coin + (copper or 0) end
end

function ns.FightFled(npcName)
    if not C.fight then ns.FightBegin() end
    local f = C.fight
    if not f then return end
    f.fled = f.fled + 1
    f.fledName = npcName
    f.fledAt = GetTime()
end

-- The main foe: the strongest, then the first seen
local FOE_RANK = { boss = 5, ["rare elite"] = 4, rare = 3, elite = 2, normal = 1 }
local function MainFoe(f)
    local best, bestRank = nil, 0
    for _, name in ipairs(f.order) do
        local r = FOE_RANK[f.enemies[name].kind] or 1
        if r > bestRank then best, bestRank = name, r end
    end
    return best
end

function ns.FightCurrentFoe()
    local f = C.fight
    local foe = f and MainFoe(f)
    if foe then return foe end
    return UnitExists("target") and ns.SafeBool(UnitCanAttack("player", "target")) and ns.SafeStr(UnitName("target")) or nil
end

local function FoeList(f)
    local parts = {}
    local main = MainFoe(f)
    if main then
        local e = f.enemies[main]
        table.insert(parts, (e.count > 1) and (e.count .. " " .. main) or main)
    end
    local others = 0
    for _, name in ipairs(f.order) do
        if name ~= main then
            if #parts < 3 then
                local e = f.enemies[name]
                table.insert(parts, (e.count > 1) and (e.count .. " " .. name) or name)
            else
                others = others + f.enemies[name].count
            end
        end
    end
    local text = table.concat(parts, ", ")
    if others > 0 then text = text .. " and " .. others .. " more" end
    return text ~= "" and text or nil
end

-- Writes the [FIGHT] line for the fight that just ended
function ns.FightFlush()
    local f = C.fight
    C.fight = nil
    if not f then return end
    -- Last look for kills (the final blow often lands as combat drops)
    pcall(function()
        for _, u in ipairs({ "target", "focus", "mouseover" }) do
            if UnitExists(u) and ns.SafeBool(UnitIsDead(u)) then
                C.fight = f
                ns.FightSeeUnit(u)
                C.fight = nil
            end
        end
    end)
    C.enemySeen = {}
    if not Run() or not ns.LogOn("fights") then return end
    if f.bossDone then C.streak = nil return end
    local dur = math.floor(GetTime() - f.start + 0.5)
    local foes = FoeList(f)
    if not foes and f.fledName then foes = f.fledName end
    if dur < ns.Limit("minFightSec") and f.kills == 0 and #f.fell == 0 then return end
    if not foes and f.kills == 0 and #f.fell == 0 then return end

    local run = Run()
    local main = MainFoe(f)
    local now = time()
    -- 0.5.0: plain trash fights against the same foe fold into one line
    -- that is updated in place: "[FIGHTS] 14x Windsong Crawler (20:07-20:15)"
    local plain = main and f.kills > 0 and #f.order == 1 and f.enemies[main].kind == "normal"
        and #f.swaps == 0 and #f.low == 0 and #f.fell == 0
    if plain and ns.LogOn("fightStreaks") then
        local sk = C.streak
        if sk and sk.foe == main and sk.run == run.id and (now - sk.last) <= 300 then
            sk.kills = sk.kills + f.kills
            sk.seen = sk.seen + f.enemies[main].count
            sk.fled = sk.fled + ((f.fled > 0) and 1 or 0)
            sk.coin = sk.coin + f.coin
            sk.last = now
            for _, who in ipairs(f.blowOrder) do
                if not sk.blows[who] then table.insert(sk.blowOrder, who) end
                sk.blows[who] = (sk.blows[who] or 0) + f.blows[who]
            end
            for _, who in ipairs(f.spellOrder) do
                if not sk.spells[who] and #sk.spellOrder < 4 then
                    sk.spells[who] = {}
                    table.insert(sk.spellOrder, who)
                end
                if sk.spells[who] then
                    for sp, cnt in pairs(f.spells[who]) do sk.spells[who][sp] = (sk.spells[who][sp] or 0) + cnt end
                end
            end
            local tail = {}
            table.insert(tail, (sk.kills >= sk.seen) and "all defeated" or string.format("defeated %d of %d", sk.kills, sk.seen))
            if sk.fled > 0 then table.insert(tail, sk.fled .. ((sk.kills >= sk.seen) and " tried to flee" or " fled briefly")) end
            local st = SpellText(sk.spells, sk.spellOrder)
            if st ~= "" then table.insert(tail, st) end
            local skb = BlowText(sk.blows, sk.blowOrder)
            if skb then table.insert(tail, skb) end
            if sk.coin > 0 and ns.LogOn("coin") then table.insert(tail, "looted " .. ns.FormatCopper(sk.coin)) end
            local text = string.format("[FIGHTS] %dx %s (%s-%s) - %s", sk.seen, main, Clock(sk.first), Clock(now), table.concat(tail, " - "))
            if ns.UpdateAdventureLine(sk.handle, text) then return end
        end
    end

    local bits = {}
    local spellText = SpellText(f.spells, f.spellOrder)
    if spellText ~= "" then table.insert(bits, spellText) end
    if f.fled > 0 then
        -- 0.8.0: "fled" only when a foe really got away: in a dungeon the
        -- client hides deaths, and a fight where every foe fell was no escape
        local seen = 0
        for _, name in ipairs(f.order) do seen = seen + f.enemies[name].count end
        local gotAway = not (f.blind or InInstance()) and f.kills < math.max(seen, 1)
        local verb = gotAway and "fled " or "tried to flee "
        table.insert(bits, (f.fledName and (f.fledName .. " ") or "") .. verb .. Times(f.fled))
    end
    -- 1.1.0: how a fight that cost someone began and grew (plain facts; in
    -- character: "they turned first on Zahnia", "more came while they fought")
    if #f.fell > 0 then
        local function Who(h) return h.owner and (h.owner .. "'s pet " .. h.who) or h.who end
        if f.first then table.insert(bits, "first went for " .. Who(f.first)) end
        if f.joined > 0 then
            local s = string.format("%d more %s joined after %ds", f.joined, f.joined == 1 and "foe" or "foes", math.floor(f.joinAt - f.start + 0.5))
            if f.joinAfterFlee then s = s .. ", after one fled" end
            if f.joinFirst then s = s .. ", going for " .. Who(f.joinFirst) end
            table.insert(bits, s)
        end
    end
    for _, s in ipairs(f.swaps) do table.insert(bits, s) end
    if #f.low > 0 then table.insert(bits, table.concat(f.low, ", ") .. " got low") end
    if #f.fell > 0 then table.insert(bits, table.concat(f.fell, ", ") .. " fell") end
    for _, v in ipairs(f.saves) do table.insert(bits, (v:gsub(" %(", " pulled back from the brink (", 1))) end
    for _, v in ipairs(KickText(f)) do table.insert(bits, v) end
    for _, v in ipairs(f.cries) do table.insert(bits, v) end
    local blowText = BlowText(f.blows, f.blowOrder)
    if blowText then table.insert(bits, blowText) end
    if f.coin > 0 and ns.LogOn("coin") then table.insert(bits, "looted " .. ns.FormatCopper(f.coin)) end

    local outcome
    if f.selfDied and f.kills == 0 then
        outcome = "defeat"
    elseif f.kills > 0 then
        outcome = (f.kills > 1) and ("defeated " .. f.kills .. " foes") or "defeated"
    elseif (f.blind or InInstance()) and not f.selfDied then
        -- 0.7.1: in a dungeon the client hides foes' deaths; a fight the
        -- party lived through was won
        outcome = "the party won"
    elseif f.fled > 0 then
        outcome = "it escaped"
    elseif IsInGroup and IsInGroup() then
        outcome = "the party disengaged"
    else
        outcome = "you disengaged"
    end
    table.insert(bits, outcome)
    local handle = Line(nil, string.format("[FIGHT] vs %s (%ds) - %s", foes or "unknown foes", dur, table.concat(bits, " - ")))
    if plain and handle then
        local sp, so, sb, sbo = {}, {}, {}, {}
        for _, who in ipairs(f.blowOrder) do sbo[#sbo + 1] = who sb[who] = f.blows[who] end
        for _, who in ipairs(f.spellOrder) do
            table.insert(so, who)
            sp[who] = {}
            for name, cnt in pairs(f.spells[who]) do sp[who][name] = cnt end
        end
        C.streak = { foe = main, run = run.id, handle = handle, first = now - dur, last = now,
            kills = f.kills, seen = f.enemies[main].count, fled = (f.fled > 0) and 1 or 0, coin = f.coin,
            spells = sp, spellOrder = so, blows = sb, blowOrder = sbo }
    else
        C.streak = nil
    end
end

-- Living enemies join the fight and dead ones count as kills as their
-- health changes
ns.On("UNIT_HEALTH", function(_, unit)
    if C.fight and type(unit) == "string" and (unit == "target" or unit == "focus" or unit:match("^nameplate%d+$")) then
        ns.FightSeeUnit(unit)
    end
end)

-- The tracker follows the live run (ns.OnRun in Runs.lua)
ns.OnRun("started", function()
    C.fight, C.killSeen, C.enemySeen = nil, {}, {}
    C.streak = nil
end)
ns.OnRun("flush", function() ns.FightFlush() end)

-- 0.8.0: one "Kit (Name):" header line per person: every move they used in
-- the run, most used first, so the story can vary them
ns.RegisterLogHeader(10, function(adv)
    if type(adv.kit) ~= "table" or not ns.LogOn("fights") then return nil end
    local names = {}
    for name in pairs(adv.kit) do table.insert(names, name) end
    table.sort(names, function(a, b)
        if a == adv.char then return true elseif b == adv.char then return false end
        return a < b
    end)
    local out = {}
    for _, name in ipairs(names) do
        local list = TopSpells(adv.kit[name], 8)
        if #list > 0 then table.insert(out, "Kit (" .. name .. "): " .. table.concat(list, ", ")) end
    end
    return out
end)

-- 1.0: the fight plugs itself into the recording: a chat line in a fight
-- is tagged with it (and a cry for help is noted), and your own
-- screenshot's caption names the foe
if ns.OnChatTag then
    ns.OnChatTag(function(who, text)
        local tag = ns.GetAdventureCombatTag and ns.GetAdventureCombatTag() or nil
        if tag then ns.FightNoteCry(who, text) end
        return tag
    end)
end
if ns.OnShotFoe then ns.OnShotFoe(function() return ns.FightCurrentFoe() end) end
