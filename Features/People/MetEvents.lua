local ADDON_NAME, ns = ...

-- =========================================================
-- People you met (0.8.0): the game events that tell who you really met
-- (MetPeople.lua keeps them) and the "met again" note for companions.
-- Only counts and times are kept here: never chat text, never what was
-- traded, never out-of-character chat.
-- =========================================================

local TALK_WINDOW = 600          -- a conversation: lines both ways within 10 minutes
local SAY_PARTNER_WINDOW = 120   -- your /say answers who spoke to you in the last 2 minutes
local GIFT_COPPER = 100000       -- a gift: at least 10 gold ...
local GIFT_QUALITY = 2           -- ... or a green item or better
local QUALITY = { RARE = 3, EPIC = 4, LEGENDARY = 5 }
local AGAIN_AFTER = 18 * 3600    -- "met again" only after 18 hours apart ...
local AGAIN_GREW = 3600          -- ... or after an hour when they have grown a level since
local AGAIN_COOLDOWN = 6 * 3600  -- and at most once per person per evening
local SEEN_STEP = 60             -- seconds between two saved sightings of one person

local M = { together = {}, talk = {}, visit = nil, runOf = {} }
ns.metState = M   -- for the harness

local function Now() return time and time() or 0 end
local RUN_AGAIN = 3600 -- seconds: the same dungeon again this soon is the same run

-- Persists in-progress group and dungeon-run state across /reload so the
-- same party or dungeon visit is never counted twice.
local function Live()
    if type(RetoldDB) ~= "table" then return nil end
    local me = ns.PlayerName and ns.PlayerName() or "_"
    RetoldDB.metLive = type(RetoldDB.metLive) == "table" and RetoldDB.metLive or {}
    local t = RetoldDB.metLive[me]
    if type(t) ~= "table" then
        t = { runOf = {}, grouped = {} }
        RetoldDB.metLive[me] = t
    end
    t.runOf = type(t.runOf) == "table" and t.runOf or {}
    t.grouped = type(t.grouped) == "table" and t.grouped or {}
    return t
end
local function SelfShort() return ns.StripRealm(UnitName("player")) or "" end
local function IsMe(name)
    if not name or name == "" then return false end
    local low = name:lower()
    local me = ns.PlayerName()
    return low == SelfShort():lower() or (me and me:lower() == low) or false
end

-- ---------------------------------------------------------
-- Grouped together: 10 minutes in the same group, a dungeon or raid at once
-- ---------------------------------------------------------
-- 1.1.0: only people who are online and close count as grouped with you
local function GroupNow()
    local now = {}
    local raid = IsInRaid and ns.SafeBool(IsInRaid())
    ns.ForEachHereUnit(function(u)
        do
            local name = ns.GetUnitFullName(u) or ns.SafeStr(UnitName(u))
            -- (1.1.0: in a raid only the companions you added are met; the rest of the host is never remembered)
            if raid and not (name and ns.CompanionByName(name)) then name = nil end
            if name and name ~= "" and name ~= UNKNOWNOBJECT and name ~= "Unknown" then now[name] = u end
        end
    end)
    return now
end

local function RoleOf(u)
    local role = ns.GetUnitRole and ns.GetUnitRole(u)
    return (role == "TANK" or role == "HEALER" or role == "DAMAGER") and role or nil
end

-- A dungeon or raid you are in now: one visit until you leave it
local function Visit()
    local kind, inside = ns.InstanceKind()
    if not inside or (kind ~= "dungeon" and kind ~= "raid") then M.visit = nil return nil end
    local name = ns.InstanceInfo()
    if not name then return nil end
    if not M.visit or M.visit.name ~= name then
        M.visits = (M.visits or 0) + 1
        M.visit = { name = name, at = M.visits }
    end
    return M.visit
end

local RUN_PROOF_SECS = 600   -- inside a dungeon together this long (or a boss down) is a run

function ns.MetTick()
    if not ns.Get("metRemember") then return end
    local members = GroupNow()
    local t, now = GetTime(), Now()
    local need = (ns.Get("metPartyMinutes") or 10) * 60
    local visit = Visit()
    local live = Live()
    local active = ns.GetActiveAdventure and ns.GetActiveAdventure() or nil
    local activeId = (visit and active and (active.kind == "dungeon" or active.kind == "raid")
        and active.instanceName == visit.name) and active.id or nil
    for name, u in pairs(members) do
        local hasMet = ns.MetRecord and ns.MetRecord(name) ~= nil
        local rec = M.together[name]
        if not rec then
            local g = live and live.grouped[name]
            if type(g) == "table" and g.at and (now - g.at) < RUN_AGAIN then
                rec = { since = t - math.max(0, now - (g.since or g.at)), counted = (g.counted == true) and hasMet }
            else
                rec = { since = t }
                if live then live.grouped[name] = { since = now, at = now, counted = false } end
            end
            M.together[name] = rec
        end
        local last = M.runOf[name]
        if not last and live and type(live.runOf[name]) == "table" and hasMet then
            last = live.runOf[name]
            M.runOf[name] = last
        end
        -- the same dungeon again within the hour (a release and run back
        -- after a wipe, a quick exit) or during the same active run is still the same run
        local sameActive = activeId ~= nil and type(last) == "table" and last.runId == activeId
        local again = visit and type(last) == "table" and last.name == visit.name
            and (sameActive or (now - (last.at or 0)) < RUN_AGAIN)
        local sameVisit = visit and type(last) == "table" and last.visit == visit.at
        if visit and again then
            if not sameVisit then last.visit = visit.at end
            if activeId and not last.runId then
                last.runId = activeId
                if live and type(live.runOf[name]) == "table" then live.runOf[name].runId = activeId end
            end
        end
        -- 1.1.0: a dungeon counts as run together after ten minutes inside
        -- together, or a boss killed (two minutes at the door are not a run)
        local proven = false
        if visit then
            rec.insideSince = (rec.visitAt == visit.at and rec.insideSince) or t
            rec.visitAt = visit.at
            proven = (t - rec.insideSince) >= RUN_PROOF_SECS or (M.bossAt == visit.at)
        end
        if visit and not again and not sameVisit and proven then
            -- a dungeon run always counts, and counts as the grouping too
            local entry = { name = visit.name, visit = visit.at, at = now, runId = activeId }
            M.runOf[name] = entry
            if live then live.runOf[name] = { name = visit.name, at = now, runId = activeId } end
            rec.counted = true
            if live then live.grouped[name] = { since = now, at = now, counted = true } end
            ns.RememberMet(name, "run", { unit = u, dungeon = visit.name, role = RoleOf(u) })
        elseif not rec.counted and t - rec.since >= need then
            rec.counted = true
            if live then
                local g = live.grouped[name]
                live.grouped[name] = { since = (g and g.since) or now, at = now, counted = true }
            end
            ns.RememberMet(name, "party", { unit = u, role = RoleOf(u) })
        end
    end
    for name in pairs(M.together) do
        if not members[name] then M.together[name] = nil end
    end
    if live then
        for name in pairs(live.grouped) do
            if not members[name] then live.grouped[name] = nil end
        end
        for name, entry in pairs(live.runOf) do
            if type(entry) ~= "table" or ((now - (entry.at or 0)) >= RUN_AGAIN and (not activeId or entry.runId ~= activeId)) then
                live.runOf[name] = nil
            end
        end
    end
end

-- ---------------------------------------------------------
-- A real conversation: /say or emotes both ways (1.4: never whispers)
-- ---------------------------------------------------------
local function Prune(list, t)
    local i = 1
    while list[i] do
        if t - list[i] > TALK_WINDOW then table.remove(list, i) else i = i + 1 end
    end
end

function ns.MetTalkLine(name, mine)
    -- (0.8.3: nothing asks about a talk any more; chat never raises a
    -- question)
    if not (ns.Get("metRemember") and ns.Get("metTalk")) then return end
    if not name or name == "" or IsMe(name) then return end
    name = ns.ResolveCanonicalPlayerName(ns.StripRealm(name)) or name
    local t = GetTime()
    local c = M.talk[name] or { mine = {}, theirs = {} }
    M.talk[name] = c
    Prune(c.mine, t)
    Prune(c.theirs, t)
    table.insert(mine and c.mine or c.theirs, t)
    local need = ns.Get("metTalkLines") or 3
    if #c.mine >= need and #c.theirs >= need then
        c.mine, c.theirs = {}, {}
        ns.RememberMet(name, "talk", { unit = ns.FindVisibleUnitForPlayer(name) })
    end
end

-- The met again notes come as a note (UI_MetAgain.lua)
ns.RegisterMessage("metAgain", { head = "An old friend",
    dontAsk = { label = "Don't tell me about old friends", key = "metAgain", value = false,
        word = "met again notes", where = "Options > Notifications" } })

local function SayPartner()
    if UnitExists("target") and ns.SafeBool(UnitIsPlayer("target")) and not ns.SafeBool(UnitIsUnit("target", "player")) then
        return ns.GetUnitFullName("target")
    end
    if M.lastSay and GetTime() - M.lastSay.at <= SAY_PARTNER_WINDOW then return M.lastSay.name end
    return nil
end

local function ChatLine(capKey, msg, author, isOut, recipient)
    if not ns.CaptureOn(capKey) then return end
    local clean = ns.CleanText(msg)
    if not clean or clean == "" or ns.IsOocText(clean) then return end
    if isOut then
        ns.MetTalkLine(recipient, true)
        return
    end
    local who = ns.StripRealm(author)
    if not who or who == "" then return end
    if IsMe(who) then
        ns.MetTalkLine(SayPartner(), true)
    else
        M.lastSay = { name = who, at = GetTime() }
        ns.MetTalkLine(who, false)
    end
end

ns.On({ "CHAT_MSG_SAY", "CHAT_MSG_EMOTE" }, function(_, msg, author)
    ChatLine("say", msg, author, false)
end)
-- (1.4: whispers are not counted: they never reach the saved file)

-- ---------------------------------------------------------
-- Trades: only the totals and the best quality are read, at each change
-- of the trade window, and kept only if the trade completes
-- ---------------------------------------------------------
local function TradeItem(fn, i)
    if not fn then return nil end
    local ok, name, _, _, quality, _, enchant = pcall(fn, i)
    if not ok then return nil end
    name = ns.SafeStr(name)
    if not name or name == "" then return nil end
    return ns.SafeNum(quality) or 1, ns.SafeStr(enchant)
end

local function ReadTrade()
    local t = M.trade
    if not t then return end
    t.myMoney = (GetPlayerTradeMoney and ns.SafeNum(GetPlayerTradeMoney())) or 0
    t.theirMoney = (GetTargetTradeMoney and ns.SafeNum(GetTargetTradeMoney())) or 0
    t.myItems, t.theirItems, t.myBest, t.theirBest, t.craft = 0, 0, 0, 0, false
    local last = (MAX_TRADABLE_ITEMS or 6)
    for i = 1, last do
        local q = TradeItem(GetTradePlayerItemInfo, i)
        if q then t.myItems, t.myBest = t.myItems + 1, math.max(t.myBest, q) end
        q = TradeItem(GetTradeTargetItemInfo, i)
        if q then t.theirItems, t.theirBest = t.theirItems + 1, math.max(t.theirBest, q) end
    end
    -- the "will not be traded" slot holds an item to enchant or craft on
    local slot = TRADE_ENCHANT_SLOT or (last + 1)
    local q1, e1 = TradeItem(GetTradePlayerItemInfo, slot)
    local q2, e2 = TradeItem(GetTradeTargetItemInfo, slot)
    if q1 or q2 or e1 or e2 then t.craft = true end
end

-- What a finished trade was: "trade", "gift", "craft" or nil (an ordinary one)
function ns.ClassifyTrade(t)
    if type(t) ~= "table" then return nil end
    if t.craft then return ns.Get("metCraft") and "craft" or nil end
    local gold = (ns.Get("metTradeGold") or 100) * 10000
    local quality = QUALITY[ns.Get("metTradeQuality")] or 4
    local myMoney, theirMoney = t.myMoney or 0, t.theirMoney or 0
    if math.max(myMoney, theirMoney) >= gold or math.max(t.myBest or 0, t.theirBest or 0) >= quality then
        return "trade"
    end
    local myGives = myMoney >= GIFT_COPPER or (t.myBest or 0) >= GIFT_QUALITY
    local theyGive = theirMoney >= GIFT_COPPER or (t.theirBest or 0) >= GIFT_QUALITY
    local myNothing = myMoney == 0 and (t.myItems or 0) == 0
    local theirNothing = theirMoney == 0 and (t.theirItems or 0) == 0
    if (myGives and theirNothing) or (theyGive and myNothing) then return "gift" end
    return nil
end

ns.On("TRADE_SHOW", function()
    local who = ns.GetUnitFullName("NPC") or ns.SafeStr(UnitName("NPC"))
    M.trade = who and { who = who } or nil
    ReadTrade()
end)
ns.On({ "TRADE_MONEY_CHANGED", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED", "TRADE_ACCEPT_UPDATE" }, function()
    ReadTrade()
end)
ns.On("UI_INFO_MESSAGE", function(_, _, msg)
    if not M.trade or not ERR_TRADE_COMPLETE or ns.SafeStr(msg) ~= ERR_TRADE_COMPLETE then return end
    local t = M.trade
    M.trade = nil
    local kind = ns.ClassifyTrade(t)
    if kind then
        ns.RememberMet(t.who, kind)
        -- 1.4: who and how, for strangers on the road (Features/Solo/SoloStrangers.lua)
        ns.Notify("metMoment", t.who, kind)
    end
end)

-- ---------------------------------------------------------
-- Duels: the game's own "X has defeated Y in a duel" line names both
-- ---------------------------------------------------------
local duelPatterns
ns.On("CHAT_MSG_SYSTEM", function(_, msg)
    msg = ns.SafeStr(msg)
    if not msg then return end
    if not duelPatterns then
        duelPatterns = {}
        -- (the winner is %1$s in both lines; a line that writes %2$s first names the loser first)
        for _, g in ipairs({ DUEL_WINNER_KNOCKOUT or false, DUEL_WINNER_RETREAT or false }) do
            local p = g and ns.FormatToPattern(g)
            if p then duelPatterns[#duelPatterns + 1] = { p = p, firstWon = not g:find("%%2%$s.-%%1%$s") } end
        end
    end
    for _, dp in ipairs(duelPatterns) do
        local a, b = msg:match(dp.p)
        if a and b then
            a, b = ns.StripRealm(a), ns.StripRealm(b)
            local other = (IsMe(a) and b) or (IsMe(b) and a) or nil
            if other then
                -- the duel line has short names; the target often is them
                local unit, name = nil, other
                if UnitExists("target") and ns.SafeBool(UnitIsPlayer("target")) and ns.StripRealm(UnitName("target")) == other then
                    unit, name = "target", ns.GetUnitFullName("target") or other
                end
                if ns.Get("metRemember") and ns.Get("metDuel") then ns.RememberMet(name, "duel", { unit = unit }) end
                -- 1.4: who and how, for strangers on the road (with or without People you meet)
                ns.Notify("metMoment", name, "duel", { unit = unit, won = (dp.firstWon and IsMe(a)) or (not dp.firstWon and IsMe(b)) })
            end
            return
        end
    end
end)

-- ---------------------------------------------------------
-- By the fire (1.1.0, companions overhaul): a rest at a campfire shared
-- with someone is a small moment between you (Moments.lua "byTheFire"),
-- kept as a bond receipt (BondReceipts.lua). The fire itself is the one
-- campfire watch in Features/Recall/RecallWhen.lua (its "campfire"
-- signal: the campfire buff, or your own fire and a minute standing
-- still). Shared means, while you rest there:
--   a party member close by (within about 28 yards, or drawn near you
--   when the game can't say) for two minutes, or
--   a few lines of /say or emotes both ways with someone (whoever is near
--   enough for /say to reach you).
-- Only a full name counts (first and last together are unique on
-- Forever); counts and times only, never a word of what was said.
-- ---------------------------------------------------------
local FIRE_SHARE_SECS = 120   -- a party member near the fire this long
local FIRE_TALK = 2           -- lines each way that make an exchange by the fire
local FIRE_LIT_LIFE = 900     -- a fire known only from your own cast lasts this long
local FIRE_CHECK = 30         -- how often the party is looked at while the fire burns

local function Clock() return GetTime and GetTime() or 0 end

local function FireOn()
    local f = M.fire
    if not f then return nil end
    if f.lit and Clock() - f.since > FIRE_LIT_LIFE then M.fire = nil return nil end
    return f
end

local function FireName(name)
    name = name and ns.StripRealm(name)
    if not name or name == "" or IsMe(name) then return nil end
    if not name:find("%S%s+%S") and ns.ResolveCanonicalPlayerName then
        name = ns.ResolveCanonicalPlayerName(name) or name
    end
    return name:find("%S%s+%S") and name or nil
end

local function FireNote(f, name)
    if f.noted[name] then return end
    f.noted[name] = true
    if ns.NoteByTheFire and ns.NoteByTheFire(name, f.zone) then
        ns.Debug("met", "by the fire with " .. name)
    end
end

-- Close enough to share the fire: the game's 28-yard check where it
-- answers, else drawn near you
local function NearMe(u)
    if CheckInteractDistance then
        local ok, near = pcall(CheckInteractDistance, u, 4)
        if ok and near ~= nil then return ns.SafeBool(near) == true end
    end
    return UnitIsVisible ~= nil and ns.SafeBool(UnitIsVisible(u)) == true
end

function ns.MetFireTick()
    local f = FireOn()
    if not f or not ns.Get("metRemember") then return end
    if (InCombatLockdown and InCombatLockdown()) then return end
    local t, here = Clock(), {}
    ns.ForEachHereUnit(function(u)
        local name = FireName(ns.GetUnitFullName(u) or ns.SafeStr(UnitName(u)))
        if name and NearMe(u) then
            here[name] = true
            f.near[name] = f.near[name] or t
            if t - f.near[name] >= FIRE_SHARE_SECS then FireNote(f, name) end
        end
    end)
    for name in pairs(f.near) do if not here[name] then f.near[name] = nil end end
end

local function FireWatch(token)
    if C_Timer and C_Timer.After then
        C_Timer.After(FIRE_CHECK, function()
            if M.fire and M.fire.token == token then
                pcall(ns.MetFireTick)
                FireWatch(token)
            end
        end)
    end
end

ns.Listen("campfire", function(on, source)
    if not on then M.fire = nil return end
    if FireOn() then return end
    M.fireToken = (M.fireToken or 0) + 1
    local zone = ns.SafeStr(GetRealZoneText and GetRealZoneText()) or ns.GetCurrentWhere()
    M.fire = { since = Clock(), lit = source ~= "buff", zone = zone ~= "" and zone or nil, mine = 0, theirs = {}, near = {},
        noted = {}, token = M.fireToken }
    pcall(ns.MetFireTick)
    FireWatch(M.fireToken)
end)

-- A line of /say or an emote while the fire burns
function ns.MetFireLine(author, msg)
    local f = FireOn()
    if not f or not ns.Get("metRemember") or not ns.CaptureOn("say") then return end
    local clean = msg and ns.CleanText(msg)
    if not clean or clean == "" or ns.IsOocText(clean) then return end
    local who = author and ns.StripRealm(author)
    if not who or who == "" then return end
    if IsMe(who) then
        f.mine = f.mine + 1
    else
        local name = FireName(who)
        if not name then return end
        f.theirs[name] = (f.theirs[name] or 0) + 1
    end
    if f.mine < FIRE_TALK then return end
    for name, n in pairs(f.theirs) do
        if n >= FIRE_TALK then FireNote(f, name) end
    end
end

ns.On({ "CHAT_MSG_SAY", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE" }, function(_, msg, author)
    ns.MetFireLine(ns.SafeStr(author), ns.SafeStr(msg))
end)

-- ---------------------------------------------------------
-- Met again (companions): "Thex Theximus, last seen 3 days ago in the
-- Barrens", when they come into view near you (joining your group counts
-- only when the game draws them near), and only if they are in a book. The last
-- sighting and the last note are kept per companion
-- (RetoldDB.metSeen[key] = "seen^where^noted").
-- ---------------------------------------------------------
local function SeenStore()
    RetoldDB.metSeen = type(RetoldDB.metSeen) == "table" and RetoldDB.metSeen or {}
    return RetoldDB.metSeen
end

-- (1.1.0: a fourth field, their level when last seen; older lines have three)
local function ReadSeen(key)
    local line = SeenStore()[key]
    if type(line) ~= "string" then return 0, "", 0, 0 end
    local seen, where, noted, level = line:match("^(%d*)%^([^%^]*)%^?(%d*)%^?(%d*)$")
    return tonumber(seen) or 0, where or "", tonumber(noted) or 0, tonumber(level) or 0
end

local function WriteSeen(key, seen, where, noted, level)
    SeenStore()[key] = string.format("%d^%s^%d^%d", seen or 0, (tostring(where or ""):gsub("[%^|]", "")), noted or 0, level or 0)
end

-- "2026-11-26 21:40" (a companion's lastSeen) as a time, or 0
local function StampTime(s)
    local y, mo, d, h, mi = tostring(s or ""):match("^(%d+)-(%d+)-(%d+) (%d+):(%d+)")
    if not y or not time then return 0 end
    local ok, t = pcall(time, { year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi) })
    return ok and t or 0
end

-- 1.0 (the author 4 Dec): "met again" only for a companion who is in one of
-- your books (and only when the game draws them near you, SawUnit)
local function InABook(key)
    local b = ns.Bond and ns.Bond(key) or nil
    return b ~= nil and (b.books or 0) > 0
end

-- A companion was seen: says "met again" when it is time, then keeps the sighting
function ns.MetSawCompanion(key, unit, why)
    local entry = key and RetoldDB.players[key]
    if not entry or (entry.kind or "player") ~= "player" then return end
    local now = Now()
    local seen, where, noted, lastLevel = ReadSeen(key)
    if seen > 0 and now - seen < SEEN_STEP then return end
    if seen == 0 then seen = StampTime(entry.lastSeen) end
    -- their level now (the unit's, else what is saved); higher than when last seen = they grew
    local level = (unit and UnitLevel and ns.SafeNum(UnitLevel(unit))) or tonumber(entry.level) or 0
    if level <= 0 then level = lastLevel end
    local grew = lastLevel > 0 and level > lastLevel
    local apart = seen > 0 and now - seen or 0
    if seen > 0 and (apart >= AGAIN_AFTER or (grew and apart >= AGAIN_GREW)) and now - noted >= AGAIN_COOLDOWN and InABook(key) then
        noted = now
        -- the name the game targets by (a companion's key can be a first
        -- name only, or one you gave them)
        local who
        if unit and UnitName then
            local n, realm = UnitName(unit)
            who = ns.SafeStr(n)
            realm = ns.SafeStr(realm)
            if who and realm and realm ~= "" then who = who .. "-" .. realm end
        end
        -- (1.4) the crossing is a fact on its own: a living volume notes it
        -- whether or not the "Met again" note is switched on
        ns.Notify("friendCrossed", key, who)
        if ns.Get("metAgain") then
            -- (the words: MetAgainWords.lua; the note says it as one sentence)
            local text = ns.ReunionText(key, { seen = seen, now = now, where = ns.GetCurrentWhere(), level = level, grew = grew })
            ns.Notify("metAgain", key, text, why, who)
        end
    end
    WriteSeen(key, now, ns.GetCurrentWhere(), noted, level > 0 and level or lastLevel)
end

local function SawUnit(unit, why)
    if not unit or not UnitExists(unit) or not ns.SafeBool(UnitIsPlayer(unit)) then return end
    -- (1.0, seen in game: a companion who invited you from far away, or
    -- one targeted from the party frames, counted as met and as last
    -- seen. Only someone the game draws near you is seen.)
    if UnitIsVisible and not ns.SafeBool(UnitIsVisible(unit)) then return end
    local key = ns.CompanionByName(ns.UnitCompanionName(unit))
    if key then ns.MetSawCompanion(key, unit, why) end
end

ns.On("PLAYER_TARGET_CHANGED", function() SawUnit("target", "near") end)
ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit) SawUnit(unit, "near") end)

-- The group: who joined (met again, the time together starts)
ns.On({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "ENCOUNTER_START" }, function(event)
    if event == "GROUP_ROSTER_UPDATE" then
        local members = GroupNow()
        for name, u in pairs(members) do
            if not M.together[name] then SawUnit(u, "group") end
        end
    end
    ns.MetTick()
end)

-- People not seen for a long time are forgotten once a login
ns.On("PLAYER_LOGIN", function()
    if RetoldDB then pcall(ns.ForgetOldMet) end
    if RetoldDB and ns.RefreshLetters then pcall(ns.RefreshLetters) end
end)

-- ---------------------------------------------------------
-- 1.0, near-friends: a boss killed together, and a whole dungeon
-- together (in the group from its start, or the first minutes, to the
-- end of a run that met a boss). Facts on someone already met.
-- ---------------------------------------------------------
local WHOLE_GRACE = 300   -- joining in the first five minutes still counts

ns.On("ENCOUNTER_END", function(_, _, _, _, _, success)
    if ns.SafeNum(success) ~= 1 then return end
    local _, inside = ns.InstanceKind()
    if not inside then return end
    if M.visit then M.bossAt = M.visit.at end
    for name in pairs(GroupNow()) do ns.AddMetFact(name, "bosses") end
end)

-- when each party member joined and whether they left (the run's own
-- [PARTY] lines, seconds from its first line)
local function Comings(run)
    local tl = type(run.fullTimeline) == "table" and run.fullTimeline or {}
    local function Sec(line)
        local h, m, s = tostring(line):match("^%[(%d+):(%d+):(%d+)%]")
        return h and (tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)) or nil
    end
    local start = Sec(tl[1])
    local out = {}
    for _, line in ipairs(tl) do
        local who, what = tostring(line):match("%[PARTY%] (.-) (%a+)$")
        if who and (what == "joined" or what == "left") then
            local t = Sec(line)
            local d = (t and start) and ((t - start) % 86400) or 0
            local c = out[who:lower()] or {}
            if what == "left" then c.left = true elseif d > WHOLE_GRACE then c.late = true end
            out[who:lower()] = c
        end
    end
    return out
end

ns.OnRun("ending", function(run)
    if type(run) ~= "table" or (run.kind ~= "dungeon" and run.kind ~= "raid") then return end
    if #(type(run.bossKills) == "table" and run.bossKills or {}) == 0 then return end
    local comings = Comings(run)
    local seen = {}
    for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
        local name = type(p) == "table" and p.name or p
        if type(name) == "string" and name ~= "" and not IsMe(name) and not seen[name:lower()] then
            seen[name:lower()] = true
            local c = comings[name:lower()] or comings[(ns.SplitFullName(name)):lower()]
            if not (c and (c.left or c.late)) then ns.AddMetFact(name, "whole") end
        end
    end
end)

-- the letters' reminder: a while after logging in, and on a new zone
ns.On("PLAYER_ENTERING_WORLD", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(60, function() if ns.CheckLetterReminder then pcall(ns.CheckLetterReminder) end end)
    end
end)
ns.On("ZONE_CHANGED_NEW_AREA", function()
    if ns.CheckLetterReminder then pcall(ns.CheckLetterReminder) end
end)

-- The 10 minutes in a group are checked once a minute (no frame, no work
-- while you are alone)
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(60, function()
        if IsInGroup and IsInGroup() then ns.MetTick() end
    end)
end
