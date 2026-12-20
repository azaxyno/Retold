local ADDON_NAME, ns = ...
-- =========================================================
-- A FRIEND'S HELP BETWEEN FIGHTS (1.4.0): inside a dungeon or a raid, while
-- a run records, two plain facts of care for the Full Log:
--   [HELP] Thal Ironfist blessed Mira Dawnsong with Arcane Intellect
--          a long blessing (two minutes or more) a group member laid on
--          you, out of combat, once per giver and blessing a run
--   [HELP] Mira Dawnsong gave Thal Ironfist 20 Conjured Water
--          food or drink handed over in a finished trade with a group
--          member, either way (any food or drink: no gold or quality bar)
-- In character they read as care: "Thal laid a blessing of the mind on
-- Mira before the long walk down", "Mira passed Thal water from her own
-- pack". Facts only: who, to whom, what and how many.
-- Only the game's aura and trade events (no chat, no whisper), guarded
-- through ns.SafeField / ns.SafeRows / ns.SafeStr / ns.SafeNum: a list or a
-- name the client hides inside an instance is skipped quietly and counted.
-- The line kind "partyHelp" stands in the "Fights and kills" group of the
-- Full Log (Options), so that switch turns it off. The counts (seen,
-- skipped and why, recorded) go to the self-check, so one real dungeon
-- night proves what the client gives.
-- =========================================================
ns.RegisterLogCat("combat", "partyHelp")
ns.RegisterLogTag(95, "[HELP]", "care between fights (\"Thal blessed Mira with Arcane Intellect\", \"Mira gave Thal 20 Water\"): brief, and only where it matters.")

local H = {
    BLESS_MIN = 120,      -- seconds an aura must last to be a blessing (no heal over time, no short shield)
    LINE_GAP = 1,         -- seconds between two lines of the same kind (a burst of auras on login)
    counts = { auraSeen = 0, auraHidden = 0, auraFight = 0, auraOther = 0, auraRecorded = 0,
        tradeSeen = 0, tradeHidden = 0, tradeOther = 0, tradeRecorded = 0 },
    blessed = {},         -- [runId] = { [giver|spellId] = true }
    trade = nil,
}
ns.partyHelp = H   -- for the harness

local function CountText()
    local c = H.counts
    return string.format("blessings seen %d, hidden %d, in a fight %d, not a group member's %d, recorded %d; trades seen %d, hidden %d, not food or drink %d, recorded %d",
        c.auraSeen, c.auraHidden, c.auraFight, c.auraOther, c.auraRecorded, c.tradeSeen, c.tradeHidden, c.tradeOther, c.tradeRecorded)
end
H.CountText = CountText

local function Note()
    if ns.SelfCheckNote then ns.SelfCheckNote("party help in instances", CountText()) end
end

-- recording, inside a dungeon or a raid, with the line kind on
local function Recording()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if not run or run.paused then return nil end
    local _, inside = ns.InstanceKind()
    if not inside or not ns.LogOn("partyHelp") then return nil end
    return run
end

local GROUP = { party1 = true, party2 = true, party3 = true, party4 = true }
local function GroupToken(u)
    return GROUP[u] or (type(u) == "string" and u:find("^raid%d+$") ~= nil)
end

local function NameOf(unit)
    local ok, n = pcall(UnitName, unit)
    n = ok and ns.SafeStr(n) or nil
    if not n or n == "" then return nil end
    n = ns.StripRealm(n)
    return (ns.ResolveCanonicalPlayerName and ns.ResolveCanonicalPlayerName(n)) or n
end

local function InFight()
    if InCombatLockdown and ns.SafeBool(InCombatLockdown()) == true then return true end
    return UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player")) == true or false
end

-- ---------------------------------------------------------
-- Blessings laid on you
-- ---------------------------------------------------------
function H.Aura(rows)
    local run = Recording()
    if not run then return end
    if not rows then
        H.counts.auraHidden = H.counts.auraHidden + 1
        Note()
        return
    end
    local me = NameOf("player")
    for _, a in ipairs(rows) do
        if ns.SafeBool(a.isHelpful) then
            H.counts.auraSeen = H.counts.auraSeen + 1
            local src = ns.SafeStr(a.sourceUnit)
            local sid = ns.SafeNum(a.spellId)
            local dur = ns.SafeNum(a.duration)
            if (a.sourceUnit ~= nil and not src) or (a.spellId ~= nil and not sid) then
                H.counts.auraHidden = H.counts.auraHidden + 1
            elseif InFight() then
                H.counts.auraFight = H.counts.auraFight + 1
            elseif not (src and GroupToken(src) and sid and dur and dur >= H.BLESS_MIN) then
                H.counts.auraOther = H.counts.auraOther + 1
            else
                local who = NameOf(src)
                local spell = ns.SpellName(sid)
                local id = tostring(run.id or run.startTime or "run")
                H.blessed[id] = H.blessed[id] or {}
                local key = tostring(who) .. "|" .. sid
                if who and spell and me and not H.blessed[id][key] then
                    H.blessed[id][key] = true
                    H.counts.auraRecorded = H.counts.auraRecorded + 1
                    ns.RecordAdventureLine(string.format("[HELP] %s blessed %s with %s", who, me, spell))
                    ns.Debug("info", "party help: a blessing recorded")
                elseif not (who and spell) then
                    H.counts.auraHidden = H.counts.auraHidden + 1
                end
            end
        end
    end
    Note()
end

ns.On("UNIT_AURA", function(_, unit, info)
    if unit ~= "player" or not Recording() then return end
    -- (a full refresh gives no list: nothing to read, nothing counted)
    local added = ns.SafeField(info, "addedAuras")
    if added == nil and not (type(info) == "table" and ns.IsSecret and ns.IsSecret(info)) then return end
    H.Aura(ns.SafeRows(added, { "isHelpful", "sourceUnit", "spellId", "duration" }))
end)

-- ---------------------------------------------------------
-- Food and drink handed over in a trade
-- ---------------------------------------------------------
local function FoodOrDrink(link)
    if type(link) ~= "string" then return nil end
    local fn = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not fn then return nil end
    local ok, _, _, _, _, _, classID, subclassID = pcall(fn, link)
    if not ok then return nil end
    -- the game's item class 0 (consumable), subclass 5 (food and drink)
    return ns.SafeNum(classID) == 0 and ns.SafeNum(subclassID) == 5
end

local function Slot(infoFn, linkFn, i)
    if not (infoFn and linkFn) then return nil end
    local ok, name, _, count = pcall(infoFn, i)
    local okL, link = pcall(linkFn, i)
    name = ok and ns.SafeStr(name) or nil
    link = okL and ns.SafeStr(link) or nil
    if not name or name == "" then return nil end
    return { name = name, count = ok and ns.SafeNum(count) or 1, food = FoodOrDrink(link) }
end

local function ReadTrade()
    local t = H.trade
    -- once both sides accepted or the window closed, the slots are final: a
    -- slot the game empties while closing must never wipe what was traded
    if not t or t.locked or t.closedAt then return end
    t.mine, t.theirs = {}, {}
    for i = 1, (MAX_TRADABLE_ITEMS or 6) do
        local a = Slot(GetTradePlayerItemInfo, GetTradePlayerItemLink, i)
        if a then t.mine[#t.mine + 1] = a end
        local b = Slot(GetTradeTargetItemInfo, GetTradeTargetItemLink, i)
        if b then t.theirs[#t.theirs + 1] = b end
    end
end

ns.On("TRADE_SHOW", function()
    H.trade = nil
    if not Recording() then return end
    local who = NameOf("NPC")
    local inGroup = false
    if who and UnitInParty then
        local ok, yes = pcall(UnitInParty, "NPC")
        inGroup = ok and ns.SafeBool(yes) == true
    end
    if who and not inGroup and UnitInRaid then
        local ok, yes = pcall(UnitInRaid, "NPC")
        inGroup = ok and ns.SafeNum(yes) ~= nil
    end
    H.trade = { who = who, group = inGroup, hidden = who == nil }
    ReadTrade()
end)
ns.On({ "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED" }, function()
    if H.trade then ReadTrade() end
end)
ns.On("TRADE_ACCEPT_UPDATE", function(_, mine, theirs)
    local t = H.trade
    if not t then return end
    ReadTrade()
    if ns.SafeNum(mine) == 1 and ns.SafeNum(theirs) == 1 then t.locked = true end
end)
ns.On("TRADE_CLOSED", function()
    -- (the closing comes before or after the "complete" line: keep what was
    -- read, and read no more)
    if H.trade then H.trade.closedAt = GetTime and GetTime() or 0 end
end)

function H.TradeDone(t)
    if not t then return end
    H.counts.tradeSeen = H.counts.tradeSeen + 1
    local me = NameOf("player")
    if t.hidden or not me then
        H.counts.tradeHidden = H.counts.tradeHidden + 1
        Note()
        return
    end
    local any = false
    if t.group and Recording() then
        for _, x in ipairs(t.mine or {}) do
            if x.food then
                any = true
                ns.RecordAdventureLine(string.format("[HELP] %s gave %s %d %s", me, t.who, x.count or 1, x.name))
            end
        end
        for _, x in ipairs(t.theirs or {}) do
            if x.food then
                any = true
                ns.RecordAdventureLine(string.format("[HELP] %s gave %s %d %s", t.who, me, x.count or 1, x.name))
            end
        end
    end
    if any then
        H.counts.tradeRecorded = H.counts.tradeRecorded + 1
        ns.Debug("info", "party help: food or drink handed over, recorded")
    else
        H.counts.tradeOther = H.counts.tradeOther + 1
    end
    Note()
end

ns.On("UI_INFO_MESSAGE", function(_, _, msg)
    if not H.trade then return end
    -- a cancelled trade forgets what it held
    if ERR_TRADE_CANCELLED and ns.SafeStr(msg) == ERR_TRADE_CANCELLED then H.trade = nil return end
    if not ERR_TRADE_COMPLETE or ns.SafeStr(msg) ~= ERR_TRADE_COMPLETE then return end
    local t = H.trade
    H.trade = nil
    H.TradeDone(t)
end)

-- a run's end forgets which blessings it told
ns.OnRun("ended", function(run)
    if type(run) == "table" then H.blessed[tostring(run.id or run.startTime or "run")] = nil end
end)
