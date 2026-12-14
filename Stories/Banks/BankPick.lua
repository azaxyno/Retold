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

-- (1.3) ns.BankUnclaimed(bank, group, lines, claim): the group's wordings
-- without the ones it marks as saying `claim` (a group's `claims` table,
-- { [n] = "finish" }: wording n says the others finished the fight). The
-- caller asks it before it draws, so a wording is never cut after. Never
-- empty: with every wording marked, the lines as they are.
function ns.BankUnclaimed(bank, group, lines, claim)
    local b = ns.NARRATOR_BANKS and ns.NARRATOR_BANKS[bank]
    b = b and (b[ns.NarratorLanguage()] or b.enUS)
    local g = b and b[group]
    if type(lines) ~= "table" or not g or type(g.claims) ~= "table" or g.lines ~= lines then return lines end
    -- (`claim`: one claim, or several as { finish = true, only = true })
    local out = {}
    for i, s in ipairs(lines) do
        local c = g.claims[i]
        local drop = type(claim) == "table" and (c ~= nil and claim[c]) or c == claim
        if not drop then out[#out + 1] = s end
    end
    return #out > 0 and out or lines
end

-- (1.3) the words of a claim, to know whether a telling already holds it
-- ("the place was theirs" once a telling, the author 13 Dec)
ns.BANK_CLAIM_WORDS = { finish = "finished it without", theirs = "place was theirs", only = "the only one to fall" }
function ns.BankHolds(text, claim)
    local w = ns.BANK_CLAIM_WORDS[claim]
    return w ~= nil and tostring(text or ""):lower():find(w, 1, true) ~= nil
end
-- (1.3) ns.BankFree(bank, group, claim): the group's wordings without the
-- ones that say `claim`, or nil when every one says it (then the line is
-- not said at all)
function ns.BankFree(bank, group, facts, claim)
    local lines = ns.BankLines(bank, group, facts)
    if not lines then return nil end
    local b = ns.NARRATOR_BANKS[bank]
    b = b and (b[ns.NarratorLanguage()] or b.enUS)
    local marks = b and b[group] and b[group].claims
    if type(marks) ~= "table" then return lines end
    local out = {}
    for i, s in ipairs(lines) do if marks[i] ~= claim then out[#out + 1] = s end end
    return #out > 0 and out or nil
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

-- (1.3) ns.BankBest(bank, prefix, facts): of the bank's groups whose name is
-- `prefix` or begins with `prefix.`, the one with the most needs, all held
-- (the most specific that is true); ties go to the name first in order.
-- `prefer` (optional, a fact): a group that needs it wins over any that does not,
-- so the story's own frame wins over a side fact. nil when none holds.
function ns.BankBest(bank, prefix, facts, prefer)
    local b = ns.NARRATOR_BANKS and ns.NARRATOR_BANKS[bank]
    b = b and (b[ns.NarratorLanguage()] or b.enUS)
    if not b then return nil end
    local best, most
    for name, g in pairs(b) do
        if (name == prefix or name:sub(1, #prefix + 1) == prefix .. ".") and type(g.need) == "table" and ns.BankLines(bank, name, facts) then
            local n = #g.need
            if prefer then
                for _, need in ipairs(g.need) do if need == prefer then n = n + 100 break end end
            end
            if not most or n > most or (n == most and name < best) then best, most = name, n end
        end
    end
    return best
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

-- (1.3) a name that ends in s takes only the apostrophe: "Skul's" stays, but
-- "the Lost Dwarves's hammer" is told "the Lost Dwarves' hammer".
function ns.PossessiveS(text)
    if type(text) ~= "string" then return text end
    return (text:gsub("([sS])'s%f[%A]", "%1'"))
end
