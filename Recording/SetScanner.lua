local ADDON_NAME, ns = ...

-- =========================================================
-- The recorder's armor sets on a raid night (1.1.0, raids in Alpha;
-- Dev/RAID_CONTRACT.md). No set is written into the addon: a piece is a
-- set piece when the game says so (GetItemInfo's item set id), whatever
-- raid or tier it comes from. When a raid night closes this writes:
--   keyLoot[i].isSetPiece  on a find of the recorder or of the inner
--                          circle that the game calls a set piece (never
--                          on the company's: their finds are not kept);
--   run.setMilestones      the recorder's own sets only: { setID,
--                          setName, count, total, kind, source, itemId }.
--                          kind: "first" (the set's first piece), "bonus"
--                          (the count crossed a step where pieces begin
--                          to work together) or "full" (every piece);
--   run.lootHighlight      up to four finds worth a line, the recorder's
--                          first: { itemId, name, q, who, tier, isSet,
--                          worn, contested }.
-- How many pieces you hold is what you wear plus what you won tonight
-- (your own bags and bank are not searched; nobody is inspected). The
-- size of a set is the game's own list of it, when the game gives one;
-- the steps of a set (where its pieces begin to work together) are read
-- from the game's own tooltip of the piece: a bonus not yet earned reads
-- "(3) Set: ..." and gives its step; one already earned reads only
-- "Set: ..." (the old client's way) and hides it. Only a step the game
-- hid is filled in from ns.SET_BONUS_STEPS, and the milestone then says
-- stepsGuessed (the quiet report keeps each set's steps and where they
-- came from, so the first real raid night shows whether the guess held).
-- In character: a set is "the pieces beginning to answer one another";
-- no count is ever worded outside Page 2.
-- =========================================================
-- A GUESS, used only for a step the tooltip hides: the old game's sets
-- by their size (eight-piece raid sets 3 and 8, with dungeon sets 2 4 6 8
-- the other common shape; five-piece 3 and 5; three-piece 3). Not seen on
-- Forever yet: check against selfCheck.lastRaid.sets after a real night.
ns.SET_BONUS_STEPS = { { size = 8, steps = { 3, 8 } }, { size = 5, steps = { 3, 5 } }, { size = 3, steps = { 3 } } }
local HIGHLIGHT_MAX = 4
local SLOTS = 19

local function Fields(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get or item == nil then return nil end
    local ok, r = pcall(function() return { get(item) } end)
    if not ok or type(r) ~= "table" or r[1] == nil then return nil end
    return r
end

-- the game's set id of an item (id or link); nil when it is of no set, or not known yet
function ns.ItemSetOf(item)
    local r = Fields(item)
    local id = r and ns.SafeNum(r[16]) or nil
    return (id and id > 0) and id or nil
end

local function SetName(setID)
    local f = (C_Item and C_Item.GetItemSetInfo) or GetItemSetInfo
    if not f then return nil end
    local ok, name = pcall(f, setID)
    name = ok and ns.SafeStr(name) or nil
    return (name and name ~= "") and name or nil
end

-- ---- what the piece's own tooltip says of its set ----------------------
local learned = {}   -- [setID] = { [step] = true }, steps the game showed this session

local function Pattern(fmt, fallback)
    if type(fmt) ~= "string" or fmt == "" then return fallback end
    local p = fmt:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1"):gsub("%%%%d", "(%%d+)"):gsub("%%%%s", "(.+)")
    return "^" .. p
end

-- { total, worn, steps = { n, ... } (shown by the game), hidden = how many
-- earned bonuses hid their step } from the piece's tooltip, else nil
function ns.SetTooltip(itemId)
    local get = C_TooltipInfo and C_TooltipInfo.GetItemByID
    itemId = tonumber(itemId)
    if not get or not itemId then return nil end
    local ok, data = pcall(get, itemId)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    local numbered = Pattern(_G.ITEM_SET_BONUS_GRAY, "^%((%d+)%) Set: (.+)")
    local plain = Pattern(_G.ITEM_SET_BONUS, "^Set: (.+)")
    local out = { steps = {}, hidden = 0 }
    for _, line in ipairs(data.lines) do
        local text = type(line) == "table" and ns.SafeStr(line.leftText) or nil
        if text then
            text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            local n = text:match(numbered)
            if n then out.steps[#out.steps + 1] = tonumber(n)
            elseif text:match(plain) then out.hidden = out.hidden + 1
            elseif not out.total then
                local have, all = text:match("%((%d+)/(%d+)%)%s*$")
                if all then
                    out.worn, out.total = tonumber(have), tonumber(all)
                    out.name = text:match("^(.-)%s*%(%d+/%d+%)%s*$")
                end
            end
        end
    end
    if not out.total and #out.steps == 0 and out.hidden == 0 then return nil end
    return out
end

local function SetSize(setID, itemId)
    local f = C_LootJournal and C_LootJournal.GetItemSetItems
    if f then
        local ok, items = pcall(f, setID)
        local n = ok and type(items) == "table" and #items or 0
        if n > 0 then return n end
    end
    local tip = itemId and ns.SetTooltip(itemId)
    return tip and tip.total or nil
end

ns.SetNameOf, ns.SetSizeOf = SetName, SetSize

local function Guess(total)
    for _, s in ipairs(ns.SET_BONUS_STEPS) do
        if total and total >= s.size then return s.steps end
    end
    return {}
end

-- the set's steps, and how they were known: "game" (all shown by the
-- tooltip), "partly" (some hidden steps guessed) or "guess"
function ns.SetSteps(setID, itemId, total)
    local tip = itemId and ns.SetTooltip(itemId)
    local have = learned[setID] or {}
    learned[setID] = have
    for _, n in ipairs(tip and tip.steps or {}) do have[n] = true end
    local list = {}
    for n in pairs(have) do list[#list + 1] = n end
    table.sort(list)
    if tip and tip.hidden == 0 and #list > 0 then return list, "game" end
    -- the hidden steps lie below the lowest step shown: the guess fills
    -- only those, never one the game already showed
    local low = list[1] or math.huge
    local missing = tip and tip.hidden or nil
    local add = {}
    for _, g in ipairs(Guess(total or (tip and tip.total))) do
        if g < low and not have[g] then add[#add + 1] = g end
    end
    if missing and missing > 0 then while #add > missing do table.remove(add, 1) end end
    for _, g in ipairs(add) do list[#list + 1] = g end
    table.sort(list)
    return list, (#add > 0 and #list > #add) and "partly" or (#add > 0 and "guess" or (#list > 0 and "game" or "guess"))
end

-- which milestone a set reached going from before to after pieces:
-- "full", "bonus", "first" or nil; and true when the step was a guess
function ns.SetMilestoneKind(setID, itemId, total, before, after)
    before, after = tonumber(before) or 0, tonumber(after) or 0
    if after <= before then return nil end
    if total and after >= total and before < total then return "full", false end
    local steps, from = ns.SetSteps(setID, itemId, total)
    for _, st in ipairs(steps) do
        if before < st and after >= st then return "bonus", from ~= "game" end
    end
    if before == 0 and after >= 1 then return "first", false end
    return nil
end

local function Me(run)
    local p = type(run.participants) == "table" and run.participants[1]
    return p and p.name or (ns.PlayerName and ns.PlayerName()) or nil
end

local function IsMe(run, who)
    if type(who) ~= "string" or who == "" then return false end
    local me = Me(run)
    if me and who == me then return true end
    local short = ns.StripRealm and UnitName and ns.StripRealm(ns.SafeStr(UnitName("player")) or "") or nil
    return short ~= nil and short ~= "" and (who == short or (ns.SplitFullName and ns.SplitFullName(who) == short)) or false
end

local function Inner(run)
    local set = {}
    for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
        if type(p) == "table" and p.name and (p.tier == "inner" or p.tier == nil) then set[p.name] = true end
    end
    return set
end

-- what you wear, by set: { [setID] = { [itemId] = true } }
local function Worn()
    local by = {}
    if not GetInventoryItemID then return by end
    for slot = 1, SLOTS do
        local ok, id = pcall(GetInventoryItemID, "player", slot)
        id = ok and ns.SafeNum(id) or nil
        local setID = id and ns.ItemSetOf(id)
        if setID then
            by[setID] = by[setID] or {}
            by[setID][id] = true
        end
    end
    return by
end

local function Count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

local function Scan(run)
    local inner = Inner(run)
    local mine = {}      -- [setID] = { ids = { [itemId] = true }, craft =, itemId = }
    for _, e in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        if type(e) == "table" and e.id and type(e.looter) == "string" then
            local own = IsMe(run, e.looter)
            if own or inner[e.looter] then
                local setID = ns.ItemSetOf(e.link or e.id) or ns.ItemSetOf(e.id)
                if setID then
                    e.isSetPiece = true
                    if own then
                        local m = mine[setID]
                        if not m then m = { ids = {}, craft = true } mine[setID] = m end
                        m.ids[e.id] = true
                        m.itemId = e.id
                        if e.source ~= "crafted" then m.craft = false end
                    end
                end
            end
        end
    end
    -- the recorder's sets: before tonight, and now
    local out, seen = {}, {}
    local worn = next(mine) and Worn() or {}
    local order = {}
    for setID in pairs(mine) do order[#order + 1] = setID end
    table.sort(order)
    for _, setID in ipairs(order) do
        local m = mine[setID]
        local all, before = {}, 0
        for id in pairs(worn[setID] or {}) do
            all[id] = true
            if not m.ids[id] then before = before + 1 end
        end
        for id in pairs(m.ids) do all[id] = true end
        local after = Count(all)
        local total = SetSize(setID, m.itemId)
        if total and after > total then after = total end
        local name = SetName(setID)
        local kind, guessed = ns.SetMilestoneKind(setID, m.itemId, total, before, after)
        local steps, from = ns.SetSteps(setID, m.itemId, total)
        seen[#seen + 1] = { setID = setID, setName = name, count = after, total = total, itemId = m.itemId,
            steps = table.concat(steps, "/"), stepsFrom = from }
        if kind then
            out[#out + 1] = { setID = setID, setName = name, count = after, total = total, kind = kind,
                source = m.craft and "craft" or "drop", itemId = m.itemId, stepsGuessed = guessed or nil }
        end
    end
    return out, seen
end

-- the finds worth a line: the recorder's set pieces, what the recorder put
-- on at once, then the inner circle's set pieces and epics
local function Highlight(run)
    local inner = Inner(run)
    local ranked = {}
    for i, e in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        if type(e) == "table" and type(e.looter) == "string" and (e.plain or e.id) then
            local own = IsMe(run, e.looter)
            local q = tonumber(e.q) or 0
            local rank
            if own and (e.isSetPiece or q >= 5) then rank = 1
            elseif own and e.worn and q >= 4 then rank = 2
            elseif own and q >= 4 then rank = 3
            elseif inner[e.looter] and (e.isSetPiece or (e.contested and q >= 4)) then rank = 4
            elseif inner[e.looter] and q >= 4 then rank = 5 end
            if rank then ranked[#ranked + 1] = { e = e, rank = rank, seq = i, own = own } end
        end
    end
    table.sort(ranked, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.seq < b.seq
    end)
    local out = {}
    for i = 1, math.min(HIGHLIGHT_MAX, #ranked) do
        local e, r = ranked[i].e, ranked[i]
        local name = type(e.plain) == "string" and e.plain:gsub("^%[", ""):gsub("%]$", "") or nil
        out[i] = { itemId = e.id, name = name, q = tonumber(e.q), who = r.own and (Me(run) or e.looter) or e.looter, tier = "inner",
            isSet = e.isSetPiece and true or nil, worn = e.worn and true or nil,
            contested = (not r.own and e.contested) and true or nil }
    end
    return out
end

-- ---- items that look like set pieces but carry no set id (1.1.1, proof only) ----
-- Nothing is decided from this: it only says, in the quiet report and the
-- debug log, whether the game has sets whose pieces lack an id. Item ids
-- and the tooltip's own header only; never saved by this file.
local IDLESS_MAX = 8
local idless = {}    -- run id -> { "item=.. header=.. have=.. of=..", ... }

local function Idless(run)
    local list, seenId = {}, {}
    local function Look(itemId, where)
        itemId = tonumber(itemId)
        if not itemId or seenId[itemId] or #list >= IDLESS_MAX then return end
        seenId[itemId] = true
        if ns.ItemSetOf(itemId) then return end
        if not Fields(itemId) then return end   -- not known yet: no word either way
        local tip = ns.SetTooltip(itemId)
        if tip and tip.total then
            list[#list + 1] = string.format("item=%d from=%s header=%s have=%s of=%s steps=%d", itemId, where,
                tostring(tip.name or "?"), tostring(tip.worn or "?"), tostring(tip.total), #tip.steps)
        end
    end
    local inner = Inner(run)
    for _, e in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        if type(e) == "table" and e.id and type(e.looter) == "string" and (IsMe(run, e.looter) or inner[e.looter]) then
            Look(e.id, "drop")
        end
    end
    if GetInventoryItemID then
        for slot = 1, SLOTS do
            local ok, id = pcall(GetInventoryItemID, "player", slot)
            if ok then Look(ns.SafeNum(id), "worn") end
        end
    end
    return list
end

-- the id-less set-like items met on this night (for the quiet report)
function ns.RaidIdlessSeen(run)
    return type(run) == "table" and idless[run.id or run] or {}
end

-- ---- items not in the client's cache yet ---------------------------------
-- GetItemInfo may know nothing of a piece found tonight until the client has
-- loaded it; the scan is asked again a little later (two more times at most).
local RETRY_AFTER = { 2, 6 }

local function Uncached(run)
    local n, inner = 0, Inner(run)
    for _, e in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        if type(e) == "table" and e.id and type(e.looter) == "string" and (IsMe(run, e.looter) or inner[e.looter])
            and not Fields(e.link or e.id) and not Fields(e.id) then
            n = n + 1
            local req = C_Item and C_Item.RequestLoadItemDataByID
            if req then pcall(req, e.id) end
        end
    end
    return n
end

local seenBy = {}    -- run id -> the sets met tonight, for the quiet report (never saved by this file)

-- the sets the recorder's finds of this night belong to: { setID, setName, count, total, itemId }
function ns.RaidSetsSeen(run)
    if type(run) ~= "table" then return {} end
    if seenBy[run.id or run] then return seenBy[run.id or run] end
    local ok, _, seen = pcall(Scan, run)
    return ok and seen or {}
end

-- Reads the night's finds and writes the set facts; never an error to the run
function ns.RaidScanSets(run)
    if type(run) ~= "table" or not run.isRaid or run.legacyRaid then return false end
    local ok, milestones, seen = pcall(Scan, run)
    if not ok then
        ns.Debug("info", "set scan: " .. tostring(milestones))
        return false
    end
    seenBy[run.id or run] = seen
    local okI, found = pcall(Idless, run)
    if okI then
        idless[run.id or run] = found
        for _, line in ipairs(found) do ns.Debug("info", "set-like item with no set id: " .. line) end
    end
    if #milestones > 0 then run.setMilestones = milestones
    elseif type(run.setMilestones) ~= "table" then run.setMilestones = {} end
    local okH, list = pcall(Highlight, run)
    if okH and #list > 0 then run.lootHighlight = list
    elseif not okH then ns.Debug("info", "raid spoils: " .. tostring(list)) end
    return true
end

function ns.RaidScanSetsLater(run, step)
    step = step or 1
    if not (type(run) == "table" and RETRY_AFTER[step] and C_Timer and C_Timer.After) then return end
    local okU, n = pcall(Uncached, run)
    if not (okU and n > 0) then return end
    C_Timer.After(RETRY_AFTER[step] - (RETRY_AFTER[step - 1] or 0), function()
        ns.RaidScanSets(run)
        ns.RaidScanSetsLater(run, step + 1)
    end)
end

ns.OnRun("ending", function(run)
    ns.RaidScanSets(run)
    ns.RaidScanSetsLater(run, 1)
end)
ns.OnRun("ended", function(run) if type(run) == "table" then seenBy[run.id or run] = nil end end)
