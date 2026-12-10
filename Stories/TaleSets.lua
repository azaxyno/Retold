local _, ns = ...

-- =========================================================
-- The short tale, sets (1.1.0; the architect's rulings C1, C2, C4).
-- A set made whole on a dungeon or a day in the world is told where the
-- run's own book shows it:
--  * Page 2, the spoils: the piece that made it whole is a find of its
--    own (put first, or added when it came another way, bought or made),
--    and a set piece says how far its set has come ("3 of 5 of the set",
--    "the set made whole"): numbers only on Page 2;
--  * Page 1: one interlude at the scene where it happened, only when it
--    happened on this run (yours: the piece and how long it was missing,
--    as words; a friend's: the piece only). At most two a tale.
-- A raid night tells its own sets (TaleRaid.lua, NarratorRaidRealize.lua).
-- Built when the tale is opened from the saved facts (run.setGrindEnd,
-- run.friendSets, run.setMilestones; Recording/SetGrind.lua); nothing
-- here is saved.
-- =========================================================
local Tale = ns.tale
Tale.SET_BEATS_MAX = 2

local function RaidNight(st) return st.isRaid and not st.legacyRaid end
local function First(name) return (tostring(name or ""):match("^(%S+)")) end

-- the progress of each piece: itemId -> { count, total, setName, whole, who }
function Tale.SetProgressOf(st)
    local by = {}
    for _, ms in ipairs(type(st.setMilestones) == "table" and st.setMilestones or {}) do
        local id = type(ms) == "table" and tonumber(ms.itemId)
        if id and tonumber(ms.count) and tonumber(ms.total) then
            by[id] = { count = tonumber(ms.count), total = tonumber(ms.total), setName = ms.setName, whole = ms.kind == "full" or nil }
        end
    end
    local g = type(st.setGrindEnd) == "table" and st.setGrindEnd or nil
    if g and tonumber(g.itemId) then
        local p = by[tonumber(g.itemId)] or { setName = g.setName }
        p.whole = true
        by[tonumber(g.itemId)] = p
    end
    for _, f in ipairs(type(st.friendSets) == "table" and st.friendSets or {}) do
        if type(f) == "table" and tonumber(f.itemId) and tonumber(f.total) then
            by[tonumber(f.itemId)] = { count = tonumber(f.total), total = tonumber(f.total), setName = f.setName, whole = true, who = First(f.who) }
        end
    end
    return by
end

-- Page 2: set pieces carry their progress, and the piece that made your
-- set whole is always among the four. Returns spoils, more.
function Tale.SetSpoils(st, spoils, more, rest)
    if type(st) ~= "table" or RaidNight(st) or type(spoils) ~= "table" then return spoils, more end
    local by = Tale.SetProgressOf(st)
    local function Mark(it)
        local p = it and tonumber(it.id) and by[tonumber(it.id)]
        if p then it.setProgress = p end
        return p
    end
    for _, it in ipairs(spoils) do Mark(it) end
    local g = type(st.setGrindEnd) == "table" and st.setGrindEnd or nil
    local id = g and tonumber(g.itemId)
    if not id then return spoils, more end
    for _, it in ipairs(spoils) do if tonumber(it.id) == id then return spoils, more end end
    -- among the rest: brought up front
    local found
    for i, it in ipairs(type(rest) == "table" and rest or {}) do
        if tonumber(it.id) == id then found = table.remove(rest, i) break end
    end
    if found then
        more = math.max(0, (tonumber(more) or 0) - 1)
    else
        -- (bought, made or given: it was not a find of this run's loot)
        local look = ns.ItemLook({ id = id }) or {}
        found = { name = Tale.ItemTitle(look, { id = id }), link = look.link, q = look.q or 4, icon = look.icon, id = id,
            waiting = look.waiting, who = First(st.char or (ns.PlayerName and ns.PlayerName())) }
    end
    Mark(found)
    table.insert(spoils, 1, found)
    if #spoils > 4 then
        local last = table.remove(spoils)
        if type(rest) == "table" then table.insert(rest, 1, last) end
        more = (tonumber(more) or 0) + 1
    end
    return spoils, more
end

-- the scene a moment of the run belongs to (its span), else the last
local function SceneAt(scenes, t)
    t = tonumber(t)
    if t then
        for _, sc in ipairs(scenes) do
            local a, b = tonumber(sc.startT), tonumber(sc.endT)
            if a and b and t >= a and t <= b then return sc end
        end
    end
    return scenes[#scenes]
end

-- Page 1: the interludes. sc.sets = { { words, icon, id } }
function Tale.SetBeats(st, scenes)
    if type(st) ~= "table" or RaidNight(st) or type(scenes) ~= "table" or #scenes == 0 or not ns.SetWholeWords then return end
    local n = 0
    local function Add(sc, words, id)
        if not sc or not words or n >= Tale.SET_BEATS_MAX or sc.ai then return end
        local look = id and ns.ItemLook({ id = id }) or nil
        sc.sets = sc.sets or {}
        sc.sets[#sc.sets + 1] = { words = words, icon = look and look.icon or nil, id = id }
        n = n + 1
    end
    local g = type(st.setGrindEnd) == "table" and st.setGrindEnd or nil
    if g then
        Add(SceneAt(scenes, g.t), ns.SetWholeWords({ setName = g.setName, itemId = g.itemId, place = g.place,
            who = st.char or (ns.PlayerName and ns.PlayerName()), mine = true, secs = g.secs, tries = g.tries }, st.id), tonumber(g.itemId))
    end
    for _, f in ipairs(type(st.friendSets) == "table" and st.friendSets or {}) do
        if type(f) == "table" then
            Add(scenes[#scenes], ns.SetWholeWords({ setName = f.setName, itemId = f.itemId, who = f.who }, st.id), tonumber(f.itemId))
        end
    end
end

-- ---------------------------------------------------------
-- Page 2's run highlights (1.1.0, the endgame pool; TaleReckoning.lua
-- keeps the order): a set made whole on this run, and how far a set came.
-- Plain numbers, Page 2 only. c: the ledger's reading (st, spoils, rest).
-- ---------------------------------------------------------
local function SetName(name) return type(name) == "string" and name ~= "" and name or nil end
local function ItemName(id)
    local look = id and ns.ItemLook and ns.ItemLook({ id = id }) or nil
    return look and Tale.ItemTitle and Tale.ItemTitle(look, { id = id }) or nil
end
-- every piece of the run that carries its set's progress, mine or a friend's
local function Pieces(c)
    local out = {}
    for _, list in ipairs({ c.spoils or {}, c.rest or {} }) do
        for _, it in ipairs(list) do
            if type(it.setProgress) == "table" and tonumber(it.setProgress.count) then out[#out + 1] = it end
        end
    end
    return out
end
Tale.AddHighlight({ key = "set_full", label = "Set Completed", icon = "ink-loot.png", fn = function(c)
    local st = c.st
    local g = type(st.setGrindEnd) == "table" and st.setGrindEnd or nil
    local full
    for _, ms in ipairs(type(st.setMilestones) == "table" and st.setMilestones or {}) do
        if type(ms) == "table" and ms.kind == "full" then full = ms break end
    end
    local friend = type(st.friendSets) == "table" and st.friendSets[1] or nil
    if not (g or full or type(friend) == "table") then return nil end
    local name = SetName(g and g.setName) or SetName(full and full.setName) or SetName(friend and friend.setName)
    local total = tonumber(full and full.total) or tonumber(friend and friend.total)
    local who = (g or full) and First(st.char or st.owner or (ns.PlayerName and ns.PlayerName())) or (friend and First(friend.who))
    local id = tonumber(g and g.itemId) or tonumber(full and full.itemId) or tonumber(friend and friend.itemId)
    local lines = {}
    local piece = ItemName(id)
    if piece then lines[#lines + 1] = "The last piece: " .. piece end
    if who then lines[#lines + 1] = "Made whole by " .. who end
    if g and tonumber(g.secs) and g.secs > 0 then
        lines[#lines + 1] = "Missing for " .. Tale.Span(g.secs) .. (tonumber(g.tries) and g.tries > 0 and (", " .. g.tries .. (g.tries == 1 and " run" or " runs") .. " back") or "")
    end
    local count = total and (total .. "/" .. total) or "whole"
    return { name = name or ((who or "A") .. (total and "" or " set")), num = name and count or (total and (count .. " set") or "set made whole"),
        lines = #lines > 0 and lines or { "A set made whole on this run" }, t = g and tonumber(g.t) or nil }
end })
Tale.AddHighlight({ key = "set_piece", label = "Set Piece", icon = "ink-loot.png", fn = function(c)
    local list, best = {}, nil
    for _, ms in ipairs(type(c.st.setMilestones) == "table" and c.st.setMilestones or {}) do
        if type(ms) == "table" and ms.kind == "bonus" and tonumber(ms.count) and tonumber(ms.total) then
            list[#list + 1] = { name = ItemName(tonumber(ms.itemId)), who = First(c.st.char or ""), count = tonumber(ms.count),
                total = tonumber(ms.total), setName = SetName(ms.setName) }
        end
    end
    for _, it in ipairs(Pieces(c)) do
        local p = it.setProgress
        if not p.whole and tonumber(p.count) >= 2 and tonumber(p.total) then
            local dup = false
            for _, l in ipairs(list) do if l.name and l.name == it.name then dup = true end end
            if not dup then
                list[#list + 1] = { name = it.name, q = it.q, who = it.who and First(it.who), count = tonumber(p.count), total = tonumber(p.total), setName = SetName(p.setName) }
            end
        end
    end
    if #list == 0 then return nil end
    for _, l in ipairs(list) do if not best or l.count > best.count then best = l end end
    local lines = {}
    for _, l in ipairs(list) do
        local hex = l.q and ns.QUALITY_HEX and ns.QUALITY_HEX[l.q]
        local nm = l.name and (hex and ("|cff" .. hex .. l.name .. "|r") or l.name) or (l.setName or "A piece")
        lines[#lines + 1] = (l.who and (l.who .. ": ") or "") .. nm .. " - " .. l.count .. " of " .. l.total
    end
    return { name = best.setName or (best.who and (best.who .. "'s set")) or "Set", num = best.count .. "/" .. best.total .. (#list > 1 and (" +" .. (#list - 1)) or ""),
        lines = lines }
end })
