local ADDON_NAME, ns = ...

-- =========================================================
-- Bond receipts (1.1.0, companions overhaul): a time together that made
-- no book still counts between friends. When a run is judged too thin for
-- a book (capture "quiet", Stories/BookOffer.lua) it stays in the Journal
-- for a while, but the Journal drops quiet runs first when it is full; so
-- the moment it is judged, a small receipt of it is kept here: who was
-- there, where, when, and the kinds of moment it held. A fire shared with
-- someone (MetEvents.lua) is kept the same way. Bonds.lua reads the
-- receipts beside the books and runs, so a smooth dungeon or a quiet
-- evening on the road still builds a bond and can bring a letter.
--
-- Each character's own (RetoldDB.bondReceipts, swapped at login with the
-- other people tables, Core/Characters.lua), oldest first, at most
-- ns.BOND_RECEIPTS_MAX:
--   { runId (none for a fire), at, secs, zone, evening, kind = "dungeon" |
--     "world" | "fire", people = { "First Last", ... },
--     moments = { ["First Last"] = { "whole", "talk", ... } },
--     wipes, few, foe, foeN, foeBoss (a dungeon only, when it had them),
--     1.2: source = "rts", journeyId, instanceId (an imported run) }
-- Plain facts only: never a word anyone said, never a boss killed or an
-- item. Nothing is kept while "Remember people you meet" is off, and
-- Forget (Options > Who to remember) takes away everyone not a companion.
-- In character later: a receipt is never shown as such; the letters
-- word its moments ("You shared a fire with Tavish in Elwynn Forest").
-- =========================================================

ns.BOND_RECEIPTS_MAX = 200
ns.BOND_FIRE_KIND = "byTheFire"

local function Store()
    if type(RetoldDB) ~= "table" then return {} end
    RetoldDB.bondReceipts = type(RetoldDB.bondReceipts) == "table" and RetoldDB.bondReceipts or {}
    return RetoldDB.bondReceipts
end

-- This character's receipts, oldest first; everyone = every character's
-- on this account (the letters preview, Bonds.lua's ns.Bonds(true))
function ns.BondReceipts(everyone)
    if type(RetoldDB) ~= "table" then return {} end
    if not everyone then return Store() end
    local out = {}
    for _, r in ipairs(Store()) do out[#out + 1] = r end
    for _, c in pairs(type(RetoldDB.chars) == "table" and RetoldDB.chars or {}) do
        local list = type(c) == "table" and type(c.people) == "table" and c.people.bondReceipts
        for _, r in ipairs(type(list) == "table" and list or {}) do out[#out + 1] = r end
    end
    table.sort(out, function(a, b) return (tonumber(a.at) or 0) < (tonumber(b.at) or 0) end)
    return out
end

-- A run's receipt, made from the run (not saved): nil when nobody in it
-- stayed long enough to count (Bonds.lua leaves out who only passed by)
function ns.BondReceiptOf(run, me)
    if type(run) ~= "table" or not ns.bonds or not ns.bonds.Read then return nil end
    local map = {}
    ns.bonds.Read(map, me or (ns.Me and ns.Me()), run)
    local at = tonumber(run.startTime) or 0
    if at <= 0 then return nil end
    local dungeon = run.kind == "dungeon" or run.kind == "raid"
    local r = { runId = run.id, at = at, secs = tonumber(run.duration) or 0, evening = ns.MetEvening and ns.MetEvening(at) or nil,
        kind = dungeon and "dungeon" or "world", people = {}, moments = {} }
    local keys = {}
    for key in pairs(map) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local t = map[key].times and map[key].times[1]
        if t then
            r.people[#r.people + 1] = key
            r.zone = r.zone or t.where
            local list = {}
            for k in pairs(t.kinds or {}) do list[#list + 1] = k end
            table.sort(list)
            if #list > 0 then r.moments[key] = list end
            if dungeon then
                if (t.wipes or 0) > 0 then r.wipes = t.wipes end
                r.few = r.few or t.few
                if t.foe then r.foe, r.foeN, r.foeBoss = t.foe, t.foeN, t.foeBoss end
            end
        end
    end
    if #r.people == 0 then return nil end
    return r
end

local function Add(r)
    local list = Store()
    list[#list + 1] = r
    while #list > ns.BOND_RECEIPTS_MAX do table.remove(list, 1) end
    ns.Notify("bondReceipt", r)
    return r
end

-- 1.2: a receipt made elsewhere (an imported run, ImportCore.lua) goes in
-- at its own time, so the oldest still leave first when the list is full
function ns.AddBondReceipt(r)
    if type(r) ~= "table" or (tonumber(r.at) or 0) <= 0 or type(r.people) ~= "table" then return nil end
    local list = Store()
    local at, i = tonumber(r.at), #list + 1
    while i > 1 and (tonumber(type(list[i - 1]) == "table" and list[i - 1].at) or 0) > at do i = i - 1 end
    table.insert(list, i, r)
    while #list > ns.BOND_RECEIPTS_MAX do table.remove(list, 1) end
    ns.Notify("bondReceipt", r)
    return r
end

-- Keeps a quiet run's receipt (once per run). Returns it, or nil.
function ns.SaveBondReceipt(run)
    if type(run) ~= "table" or not run.id or not ns.Get("metRemember") then return nil end
    if run.isSimulated then return nil end
    for _, r in ipairs(Store()) do if r.runId == run.id then return r end end
    local r = ns.BondReceiptOf(run)
    if not r then return nil end
    return Add(r)
end

ns.Listen("runJudged", function(run, capture)
    if capture == "quiet" and (not ns.IsMine or ns.IsMine(run)) then pcall(ns.SaveBondReceipt, run) end
end)

-- A fire shared with someone this evening (MetEvents.lua says when): one
-- receipt an evening, each person in it once. Returns true when it is new.
function ns.NoteByTheFire(name, zone, now)
    if not ns.Get("metRemember") or ns.Dormant() or type(name) ~= "string" then return false end
    name = ns.StripRealm and ns.StripRealm(name) or name
    if not name:find("%S%s+%S") then return false end
    if ns.SameCharacter(name, ns.Me and ns.Me()) then return false end
    now = now or (time and time()) or 0
    local ev = ns.MetEvening and ns.MetEvening(now) or now
    local r
    local list = Store()
    for i = #list, 1, -1 do
        local x = list[i]
        if type(x) == "table" and x.kind == "fire" and x.evening == ev then r = x break end
    end
    if r then
        for _, p in ipairs(r.people) do if ns.SameCharacter(p, name) then return false end end
        r.people[#r.people + 1] = name
        r.moments[name] = { ns.BOND_FIRE_KIND }
        ns.Notify("bondReceipt", r)
        return true
    end
    Add({ at = now, secs = 0, evening = ev, kind = "fire", zone = zone, people = { name },
        moments = { [name] = { ns.BOND_FIRE_KIND } } })
    return true
end

-- Forget (Options > Who to remember): everyone not a companion leaves the
-- receipts too; a receipt with nobody left goes
function ns.ForgetBondReceipts()
    local list, players = Store(), type(RetoldDB) == "table" and RetoldDB.players or {}
    local function Kept(name)
        for key in pairs(players or {}) do if ns.SameCharacter(key, name) then return true end end
        return false
    end
    for i = #list, 1, -1 do
        local r = list[i]
        local people, moments = {}, {}
        for _, p in ipairs(type(r) == "table" and type(r.people) == "table" and r.people or {}) do
            if Kept(p) then
                people[#people + 1] = p
                moments[p] = r.moments and r.moments[p] or nil
            end
        end
        if #people == 0 then table.remove(list, i) else r.people, r.moments = people, moments end
    end
    ns.Notify("bondReceipt", nil)
end
