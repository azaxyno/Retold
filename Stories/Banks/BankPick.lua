-- Retold - Banks/BankPick.lua (1.1.0)
-- The one way into the flavor banks (Stories/Banks/Bank_*.lua):
--   ns.NARRATOR_BANKS.<bank>.<language>[group] = { need = { facts }, lines = { ... } }
-- A group may be said only when every fact it declares it needs is held.
-- That rule is written here once, for everyone who words something from
-- a bank: the built-in writer (pen.Bank in NarratorTalk.lua, which then
-- picks with the book's own seed and cooldown ring) and memories from old
-- books (Features/Recall).
--
--   ns.BankLines(bank, group, facts)
--       the group's wordings, or nil when the bank has no such group or
--       a needed fact is missing
--   ns.BankSay(bank, group, facts, slots, seed, ring)
--       one wording with its {slots} filled, and its number in the
--       group; nil when BankLines gives nothing. `seed` (any text or
--       number) decides the pick: the same seed, the same wording.
--       `ring` (optional, the caller's own list) holds the wordings said
--       lately as "bank.group#n": one in the ring is stepped past while
--       another is free. The caller adds the returned one to its ring.
-- Data in, text out: nothing is saved here.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

function ns.BankLines(bank, group, facts)
    local b = ns.NARRATOR_BANKS and ns.NARRATOR_BANKS[bank]
    b = b and (b[ns.NarratorLanguage()] or b.enUS)
    local g = b and b[group]
    if not g or type(g.need) ~= "table" then return nil end
    for _, need in ipairs(g.need) do
        if not (facts and facts[need]) then return nil end
    end
    return g.lines
end

-- A small steady number from any text (the same on every client)
function ns.BankHash(seed)
    local h = 5381
    local s = tostring(seed or "")
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
    return h
end

function ns.BankFrameKey(bank, group, n)
    return tostring(bank) .. "." .. tostring(group) .. "#" .. tostring(n)
end

function ns.BankSay(bank, group, facts, slots, seed, ring)
    local lines = ns.BankLines(bank, group, facts)
    if type(lines) == "string" then lines = { lines } end
    if type(lines) ~= "table" or #lines == 0 then return nil end
    local at = (ns.BankHash(seed) % #lines) + 1
    if ring and #lines > 1 then
        local warm = {}
        for _, key in ipairs(ring) do warm[key] = true end
        for step = 0, #lines - 1 do
            local cand = ((at - 1 + step) % #lines) + 1
            if not warm[ns.BankFrameKey(bank, group, cand)] then at = cand break end
        end
    end
    local out = lines[at]:gsub("{(%w+)}", function(k)
        local v = slots and slots[k]
        return v ~= nil and tostring(v) or ""
    end)
    return out, at
end
