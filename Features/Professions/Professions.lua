local ADDON_NAME, ns = ...

-- =========================================================
-- Professions (0.8.2): open-world recordings get one short line per
-- profession per sitting, written when the sitting ends:
--   [PROFESSION] Fished at Zoram Strand (Ashenvale) for 20 minutes: caught 14 (Raw Brilliant Smallfish x9, Oily Blackmouth x5). Fishing 47 to 75.
--   [PROFESSION] Spent 15 minutes at Alchemy in Orgrimmar: made 32 (Minor Healing Potion x20, Elixir of Lion's Strength x12). Alchemy 47 to 75.
-- A sitting ends after 10 quiet minutes, when you move to another place
-- (fishing: another subzone; gathering: another zone), and when the run
-- ends. Dungeon and raid runs get none (their story is the run): an
-- open-world run that becomes a dungeon's run writes its sittings as it
-- goes in. The open sittings live on the run (run.profOpen, wall-clock
-- times), so a /reload or a pause in the middle of one keeps it; a logout
-- that closes the run as interrupted writes them then.
-- =========================================================
local C = ns.ChronicleState
local Run, Line, Later = C.Run, C.Line, C.Later

ns.RegisterLogGroup(45, { key = "professions", label = "Professions", cats = { "professions" },
    tip = "Open world only: one line per sitting at a profession (fishing, mining, herbs, skinning, crafting): how long, where, what you made or gathered, and your skill's rise." })
ns.RegisterLogTag(162, "[PROFESSION]", "time spent at a profession in one sitting: where, how long, what was made or gathered, and the skill's rise.")

local QUIET = 600      -- seconds without activity that end a sitting
local FISH_WAIT = 35   -- a catch comes at most this long after the cast
local TOP_ITEMS = 3    -- items named on a line

-- what each gathering profession does, for the line
local GATHER = {
    Mining    = { verb = "Mined", one = "vein", many = "veins" },
    Herbalism = { verb = "Picked", one = "herb", many = "herbs" },
    Skinning  = { verb = "Skinned", one = "beast", many = "beasts" },
}
-- names the game uses for professions (skill-ups for anything else, such
-- as weapon skills, are left out); the client's own list is added at login
local KNOWN = {}
for _, n in ipairs({ "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Herbalism", "Leatherworking",
    "Mining", "Skinning", "Tailoring", "Jewelcrafting", "Inscription", "Cooking", "First Aid", "Fishing" }) do
    KNOWN[n] = true
end

local CRAFT_WAIT = 10  -- "You create:" counts this long after a profession window or craft
local P = { fishAt = nil, craftName = nil, lastLoot = nil, craftLast = nil, craftAt = nil }
ns.professionState = P

local function OpenWorld()
    local run = Run()
    return run and run.kind == "world" and ns.LogOn("professions") and run or nil
end

-- the open sittings of the live run, by profession name
local function Open(run)
    run = run or ns.GetActiveAdventure()
    if type(run) ~= "table" then return {} end
    if type(run.profOpen) ~= "table" then run.profOpen = {} end
    return run.profOpen
end
local function Now() return time() end

local function Zone() return ns.SafeStr(GetRealZoneText()) or ns.SafeStr(GetZoneText()) end
local function Sub()
    local s = ns.SafeStr(GetSubZoneText())
    if s and s ~= "" and s ~= Zone() then return s end
    return nil
end

local function Duration(sec)
    local m = math.floor((sec or 0) / 60 + 0.5)
    if m <= 1 then return "a minute" end
    if m < 60 then return m .. " minutes" end
    local h, r = math.floor(m / 60), m % 60
    local hours = h == 1 and "an hour" or (h .. " hours")
    if r == 0 then return hours end
    return hours .. " and " .. r .. (r == 1 and " minute" or " minutes")
end

-- "Peacebloom x8, Silverleaf x6", the most first
local function ItemList(items)
    local list = {}
    for name, n in pairs(items or {}) do list[#list + 1] = { name = name, n = n } end
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    local out = {}
    for i = 1, math.min(#list, TOP_ITEMS) do
        out[i] = list[i].name .. (list[i].n > 1 and (" x" .. list[i].n) or "")
    end
    if #list > TOP_ITEMS then out[#out + 1] = "and more" end
    return table.concat(out, ", ")
end

local function Total(items)
    local n = 0
    for _, c in pairs(items or {}) do n = n + c end
    return n
end

-- The one line of a sitting, or nil when nothing came of it
function ns.ProfessionLine(s)
    local made, total = ItemList(s.items), Total(s.items)
    local skill = (s.skillTo and s.skillFrom and s.skillTo > s.skillFrom)
        and string.format(" %s %d to %d.", s.name, s.skillFrom, s.skillTo) or ""
    if total == 0 and skill == "" then return nil end
    local long = Duration((s.last or s.start) - s.start)
    local where = s.where or "the wilds"
    local text
    if s.kind == "fish" then
        text = string.format("Fished at %s for %s", where, long)
        if total > 0 then text = text .. string.format(": caught %d (%s)", total, made) end
    elseif s.kind == "gather" and GATHER[s.name] then
        local g = GATHER[s.name]
        local nodes = s.nodes or 0
        if nodes > 0 then
            text = string.format("%s %d %s in %s over %s", g.verb, nodes, nodes == 1 and g.one or g.many, where, long)
        else
            text = string.format("%s in %s for %s", s.name, where, long)
        end
        if total > 0 then text = text .. ": " .. made end
    else
        text = string.format("Spent %s at %s in %s", long, s.name, where)
        if total > 0 then text = text .. string.format(": made %d (%s)", total, made) end
    end
    return "[PROFESSION] " .. text .. "." .. skill
end

-- an open-world run, or one that just became a dungeon's run (its
-- sittings started outside and are written as it goes in)
local function WorldRun(run)
    return type(run) == "table" and (run.kind == "world" or run.switchedFrom == "world") and ns.LogOn("professions")
end

local function Close(name)
    local open = Open()
    local s = open[name]
    if not s then return end
    open[name] = nil
    local line = ns.ProfessionLine(s)
    if line and WorldRun(Run()) then Line("professions", line) end
end

local function CloseAll()
    local names = {}
    for name in pairs(Open()) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do Close(name) end
end

-- a sitting closes itself after QUIET seconds without anything new
local function Watch(s)
    if s.watching then return end
    s.watching = true
    local function Check()
        if Open()[s.name] ~= s then s.watching = nil return end
        local run = ns.GetActiveAdventure()
        if run and run.paused then Later(QUIET, Check) return end
        local left = QUIET - (Now() - s.last)
        if left <= 0 then Close(s.name) else Later(left + 1, Check) end
    end
    Later(QUIET + 1, Check)
end

-- The sitting for a profession here and now (a new one when the old one
-- is quiet or somewhere else)
local function Sitting(name, kind, where)
    if not OpenWorld() or not name then return nil end
    local now = Now()
    local open = Open()
    local s = open[name]
    if s and ((now - s.last) >= QUIET or (where and s.where and s.where ~= where)) then
        Close(name)
        s = nil
    end
    if not s then
        s = { name = name, kind = kind, where = where, start = now, last = now, items = {}, nodes = 0 }
        open[name] = s
        Watch(s)
    end
    s.last = now
    if kind ~= "skill" and (s.kind == "skill" or not s.kind) then s.kind = kind end
    if not s.where then s.where = where end
    return s
end

local function FishWhere()
    local sub, zone = Sub(), Zone()
    if sub and zone then return sub .. " (" .. zone .. ")" end
    return sub or zone
end

-- the profession whose window is open (both client kinds, guarded)
local function TradeName()
    if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
        local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
        local n = ok and type(info) == "table" and ns.SafeStr(info.professionName) or nil
        if n and n ~= "" then return n end
    end
    if GetTradeSkillLine then
        local ok, n = pcall(GetTradeSkillLine)
        n = ok and ns.SafeStr(n) or nil
        if n and n ~= "" and n ~= "UNKNOWN" then return n end
    end
    return nil
end
local function CraftWindowName()
    if GetCraftDisplaySkillLine then
        local ok, n = pcall(GetCraftDisplaySkillLine)
        n = ok and ns.SafeStr(n) or nil
        if n and n ~= "" then return n end
    end
    return nil
end

-- the player's own professions, from the client, added to KNOWN
local function LearnProfessions()
    if not (GetProfessions and GetProfessionInfo) then return end
    local ok, a, b, c, d, e = pcall(GetProfessions)
    if not ok then return end
    for _, idx in ipairs({ a or false, b or false, c or false, d or false, e or false }) do
        if idx then
            local okI, n = pcall(GetProfessionInfo, idx)
            n = okI and ns.SafeStr(n) or nil
            if n and n ~= "" then KNOWN[n] = true end
        end
    end
end

-- =========================================================
-- What the game tells
-- =========================================================
local patterns
local function Patterns()
    if patterns then return patterns end
    patterns = {
        skill = C.Pattern("SKILL_RANK_UP"),
        createdMulti = C.Pattern("LOOT_ITEM_CREATED_SELF_MULTIPLE"),
        created = C.Pattern("LOOT_ITEM_CREATED_SELF"),
        lootMulti = C.Pattern("LOOT_ITEM_SELF_MULTIPLE"),
        loot = C.Pattern("LOOT_ITEM_SELF"),
        pushedMulti = C.Pattern("LOOT_ITEM_PUSHED_SELF_MULTIPLE"),
        pushed = C.Pattern("LOOT_ITEM_PUSHED_SELF"),
    }
    return patterns
end

-- "Your skill in Alchemy has increased to 48."
local function OnSkill(msg)
    local p = Patterns()
    local name, level
    if p.skill then name, level = msg:match(p.skill) end
    if not name then name, level = msg:match("^Your skill in (.-) has increased to (%d+)") end
    level = tonumber(level)
    if not name or not level or not KNOWN[name] then return end
    local s = Open()[name]
    if not s then
        local kind = (name == "Fishing") and "fish" or (GATHER[name] and "gather") or "craft"
        local where = (kind == "fish") and FishWhere() or Zone()
        s = Sitting(name, kind, where)
        if not s then return end
    else
        s.last = Now()
    end
    if not s.skillFrom then s.skillFrom = level - 1 end
    s.skillTo = level
end

-- item name and count from a plain loot line, against the given patterns
local function ItemOf(msg, multi, single)
    local item, n
    if multi then item, n = msg:match(multi) end
    if not item and single then item = msg:match(single) end
    if not item then return nil end
    item = item:gsub("^%[", ""):gsub("%]$", "")
    return item, tonumber(n) or 1
end

local function Recent(at, sec) return at and (GetTime() - at) <= sec end

local function OnLoot(raw)
    local msg = ns.SafeStr(raw)
    if not msg or msg == "" or not OpenWorld() then return end
    local plain = ns.CleanText(msg) or msg
    local p = Patterns()
    -- something you made
    local item, n = ItemOf(plain, p.createdMulti, p.created)
    if not item then
        local multi, single = plain:match("^You create: (.-)x(%d+)%.?$")
        if multi then item, n = multi:gsub("^%[", ""):gsub("%]$", ""), tonumber(single) or 1
        else
            local one = plain:match("^You create: (.-)%.?$")
            if one then item, n = one:gsub("^%[", ""):gsub("%]$", ""), 1 end
        end
    end
    if item then
        -- only made at a profession: a window open, or a craft a moment
        -- ago (a mage's water or a warlock's healthstone is no sitting)
        local name = P.craftName or TradeName() or CraftWindowName()
            or (Recent(P.craftAt, CRAFT_WAIT) and P.craftLast) or nil
        if not name then return end
        P.craftLast, P.craftAt = name, GetTime()
        local s = Sitting(name, "craft", Zone())
        if s then s.items[item] = (s.items[item] or 0) + n end
        return
    end
    -- something you gathered or fished up
    if not (C.ctx.loot or Recent(C.ctx.lootAt, 2)) then return end
    local gather = C.ctx.lootGather
    if gather ~= "Fishing" and not GATHER[gather] then return end
    item, n = ItemOf(plain, p.lootMulti, p.loot)
    if not item then item, n = ItemOf(plain, p.pushedMulti, p.pushed) end
    if not item then return end
    local s = Sitting(gather, gather == "Fishing" and "fish" or "gather", gather == "Fishing" and FishWhere() or Zone())
    if not s then return end
    s.items[item] = (s.items[item] or 0) + n
    -- one loot window is one vein, herb or beast
    if C.ctx.lootAt ~= P.lastLoot then
        P.lastLoot = C.ctx.lootAt
        s.nodes = (s.nodes or 0) + 1
    end
end

-- casting a line starts or keeps a fishing sitting (the catch can come
-- long after the cast, so the cast itself counts)
local function OnSpell(spellName)
    if spellName == "Fishing" then
        P.fishAt = GetTime()
        Sitting("Fishing", "fish", FishWhere())
    end
end

-- a catch: the game's own word when it has one, else a loot window soon
-- after a cast with nobody dead in front of you
local function OnLootOpened()
    local fished = false
    if IsFishingLoot then
        local ok, yes = pcall(IsFishingLoot)
        fished = ok and ns.SafeBool(yes) or false
    end
    if not fished and Recent(P.fishAt, FISH_WAIT) and not C.ctx.lootGather then
        local corpse = UnitExists("target") and ns.SafeBool(UnitIsDead("target"))
        fished = not corpse
    end
    if fished then C.ctx.lootGather = "Fishing" end
end

ns.On("CHAT_MSG_SKILL", function(_, msg)
    msg = ns.SafeStr(msg)
    if msg and OpenWorld() then OnSkill(ns.CleanText(msg) or msg) end
end)
ns.On("CHAT_MSG_LOOT", function(_, msg) OnLoot(msg) end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
    if unit == "player" then OnSpell(ns.SpellName(ns.SafeNum(spellID))) end
end)
ns.On("LOOT_OPENED", function() OnLootOpened() end)
ns.On({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE" }, function()
    local n = TradeName()
    if n then P.craftName = n end
end)
ns.On("CRAFT_SHOW", function()
    local n = CraftWindowName()
    if n then P.craftName = n end
end)
ns.On({ "TRADE_SKILL_CLOSE", "CRAFT_CLOSE" }, function()
    -- (the last item of "Create all" can land just after the window shuts)
    if P.craftName then P.craftLast, P.craftAt = P.craftName, GetTime() end
    P.craftName = nil
end)
-- gathering keeps to one zone: a new zone starts new sittings
ns.On("ZONE_CHANGED_NEW_AREA", function()
    if not OpenWorld() then return end
    local names = {}
    for name, s in pairs(Open()) do
        if s.kind ~= "craft" then names[#names + 1] = name end
    end
    for _, name in ipairs(names) do Close(name) end
end)
ns.On("PLAYER_LOGIN", function() pcall(LearnProfessions) end)
ns.On("SKILL_LINES_CHANGED", function() pcall(LearnProfessions) end)

-- a run's life: clean at the start, write out what is open at the end (a
-- pause keeps it open), watch again what a reload brought back
ns.OnRun("start", function() P.fishAt, P.lastLoot = nil, nil end)
ns.OnRun("flush", function(run, why)
    -- (a logout may be a /reload that goes on: "restore" decides)
    if type(run) == "table" and not run.paused and why ~= "logout" then
        CloseAll()
        run.profOpen = nil
    end
end)
-- an open-world run that becomes a dungeon's run writes its sittings now
ns.Listen("runSwitched", function(run)
    if type(run) == "table" and run.switchedFrom == "world" then CloseAll() end
end)
ns.OnRun("restore", function(run, goesOn)
    if type(run) ~= "table" or type(run.profOpen) ~= "table" then return end
    if goesOn ~= false then
        for _, s in pairs(run.profOpen) do s.watching = nil Watch(s) end
        return
    end
    -- the run is closed as interrupted: its sittings are written into it,
    -- at the time each one was last busy
    -- (the run's own last-seen times stay as they were: they decide where
    -- the interrupted run ends)
    local seen, busy = run.lastSeen, run.lastEventAt
    local names = {}
    for name in pairs(run.profOpen) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local s = run.profOpen[name]
        local line = type(s) == "table" and ns.ProfessionLine(s)
        if line and WorldRun(run) and ns.PushTimeline then
            local stamp = date and tonumber(s.last) and date("%H:%M:%S", s.last) or nil
            ns.PushTimeline(run, stamp, line, true)
        end
    end
    run.lastSeen, run.lastEventAt = seen, busy
    run.profOpen = nil
end)
