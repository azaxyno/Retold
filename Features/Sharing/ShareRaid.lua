local ADDON_NAME, ns = ...

-- =========================================================
-- A raid night's facts in a shared book (1.1.0). A book given to a friend
-- is told on their side as the raid night it was: its acts, the ledger of
-- the lords on its second page, the count of the company. What travels
-- (Dev/RAID_CONTRACT.md), each as a line an older reader skips:
--   @raid   size, company count, how many lords the place holds
--   @rb     a lord of the place, in the journal's order: id, name, wing
--   @rl     a lord's night: id, name, wing, first pull, last end, tries,
--           felled, first time, length, how many of the company fell,
--           shut, the friends who fell, the friends pulled back
--   @rk     a rest: from, to
--   @rlock  the lockout: reset time, which visit, how far the last went
--   @rloot  a find worth a line: item id, whose, worn, a set piece, a roll
--   @rset   a set milestone: set id, its name, pieces, size, kind, source
-- Only the inner circle is ever named: a name that is not the teller's or
-- on the book's own roster of friends is dropped before the line is
-- written, and again when it is read. The company is its count. A raid
-- leader's kept calls, who came late and the earlier book's id stay home.
--   ns.shareRaid.Lines(st)          the lines for a book
--   ns.shareRaid.Read(d, key, f)    one line read into d.raid
--   ns.shareRaid.Keep(st, d)        what was read, laid on the new book
-- =========================================================
local SR = {}
ns.shareRaid = SR
local CAP = { lords = 40, rests = 20, loot = 4, sets = 8, names = 8, inner = 9 }
SR.CAP = CAP

local function Plain(v, cap)
    local s = ns.ShareClean(v == nil and "" or v):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[\t\n,]", " ")
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    if #s > (cap or 60) then s = s:sub(1, cap or 60) end
    return s
end
local function Num(v, lo, hi)
    local n = tonumber(v)
    if not n or n ~= n then return nil end
    if lo and n < lo then return nil end
    if hi and n > hi then return nil end
    return n
end
local function Flag(v) return v and 1 or 0 end
local function Low(n) return tostring(n or ""):lower() end
local function First(n) return tostring(n or ""):match("^(%S+)") or "" end

-- the names a book may say: the teller and the friends on its roster
local function Inner(st)
    local set = {}
    local function Add(n)
        if type(n) ~= "string" or n == "" then return end
        n = ns.StripRealm and ns.StripRealm(n) or n
        set[Low(n)] = true
        set[Low(First(n))] = true
    end
    Add(st.char)
    for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
        if type(p) == "table" and p.tier ~= "company" then Add(p.name) end
    end
    return set
end
local function Names(list, inner)
    local out = {}
    for _, n in ipairs(type(list) == "table" and list or {}) do
        if type(n) == "string" and #out < CAP.names and (inner[Low(n)] or inner[Low(First(n))]) then out[#out + 1] = Plain(n, 60) end
    end
    return table.concat(out, ",")
end
local function Line(key, ...)
    local t = { ... }
    for i = 1, select("#", ...) do t[i] = t[i] == nil and "" or tostring(t[i]) end
    return "@" .. key .. " " .. table.concat(t, "\t")
end

function SR.Lines(st)
    local L = {}
    if type(st) ~= "table" or not st.isRaid or st.legacyRaid then return L end
    local inner = Inner(st)
    L[#L + 1] = Line("raid", Num(st.raidSize, 1, 40) or "", Num(st.companyCount, 0, 39) or 0, Num(st.totalBosses, 1, CAP.lords) or "")
    for i, j in ipairs(type(st.raidBosses) == "table" and st.raidBosses or {}) do
        if i > CAP.lords then break end
        if type(j) == "table" and Num(j.encId, 0, 1e7) then L[#L + 1] = Line("rb", j.encId, Plain(j.name), Plain(j.wing, 40)) end
    end
    -- (the lords met, in a steady order)
    local met = {}
    for id, b in pairs(type(st.bosses) == "table" and st.bosses or {}) do
        if type(b) == "table" and Num(b.encId or id, 0, 1e7) then met[#met + 1] = { id = Num(b.encId or id), b = b } end
    end
    table.sort(met, function(x, y) return x.id < y.id end)
    for i, m in ipairs(met) do
        if i > CAP.lords then break end
        local b = m.b
        L[#L + 1] = Line("rl", m.id, Plain(b.name), Plain(b.wing, 40), Num(b.firstT, 0, 1e6) or "", Num(b.lastT, 0, 1e6) or "",
            Num(b.tries, 0, 999) or 0, Flag(b.killed), Flag(b.firstKill), Num(b.dur, 0, 1e5) or "", Num(b.companyDeaths, 0, 40) or 0,
            Flag(b.locked), Names(b.innerFalls, inner), Names(b.saves, inner))
    end
    for i, k in ipairs(type(st.breaks) == "table" and st.breaks or {}) do
        if i > CAP.rests then break end
        if type(k) == "table" and Num(k.startT, 0, 1e6) and Num(k.endT, 0, 1e6) then L[#L + 1] = Line("rk", k.startT, k.endT) end
    end
    local lk = type(st.lockout) == "table" and st.lockout or nil
    if lk then L[#L + 1] = Line("rlock", Num(lk.resetT, 1e9, 1e11) or "", Num(lk.visitNum, 1, 99) or "", Num(lk.prevFurthestBoss, 0, CAP.lords) or "") end
    local n = 0
    for _, it in ipairs(type(st.lootHighlight) == "table" and st.lootHighlight or {}) do
        -- (a find is told only with a name the book may say)
        if type(it) == "table" and n < CAP.loot and Num(it.itemId, 1, 1e7) and type(it.who) == "string" and it.tier ~= "company"
            and (inner[Low(it.who)] or inner[Low(First(it.who))]) then
            n = n + 1
            L[#L + 1] = Line("rloot", it.itemId, Plain(it.who), Flag(it.isSet), Flag(it.worn), Flag(it.contested))
        end
    end
    for i, m in ipairs(type(st.setMilestones) == "table" and st.setMilestones or {}) do
        if i > CAP.sets then break end
        if type(m) == "table" then
            L[#L + 1] = Line("rset", Num(m.setID, 0, 1e7) or "", Plain(m.setName), Num(m.count, 0, 20) or "", Num(m.total, 0, 20) or "",
                Plain(m.kind, 10), Plain(m.source, 10))
        end
    end
    return L
end

-- ---------------------------------------------------------
-- Reading: every field is checked; a line that does not fit is skipped
-- ---------------------------------------------------------
local KINDS = { first = true, bonus = true, full = true }
local SOURCES = { drop = true, craft = true }
local function List(text)
    local out = {}
    for n in tostring(text or ""):gmatch("[^,]+") do
        n = Plain(n, 60)
        if n ~= "" and #out < CAP.names then out[#out + 1] = n end
    end
    return out
end
local READ = {
    raid = function(r, f)
        r.on = true
        r.size, r.company, r.total = Num(f[1], 1, 40), Num(f[2], 0, 39) or 0, Num(f[3], 1, CAP.lords)
    end,
    rb = function(r, f)
        local id = Num(f[1], 0, 1e7)
        if not id or #r.place >= CAP.lords then return end
        local wing = Plain(f[3], 40)
        r.place[#r.place + 1] = { encId = id, name = Plain(f[2]) ~= "" and Plain(f[2]) or nil, wing = wing ~= "" and wing or nil }
    end,
    rl = function(r, f)
        local id = Num(f[1], 0, 1e7)
        if not id or r.lordN >= CAP.lords or r.lords[id] then return end
        r.lordN = r.lordN + 1
        local name, wing = Plain(f[2]), Plain(f[3], 40)
        r.lords[id] = { encId = id, name = name ~= "" and name or nil, wing = wing ~= "" and wing or nil,
            firstT = Num(f[4], 0, 1e6), lastT = Num(f[5], 0, 1e6), tries = Num(f[6], 0, 999) or 0, killed = Num(f[7]) == 1,
            firstKill = Num(f[8]) == 1 or nil, dur = Num(f[9], 0, 1e5), companyDeaths = Num(f[10], 0, 40) or 0,
            locked = Num(f[11]) == 1 or nil, innerFalls = List(f[12]), saves = List(f[13]) }
    end,
    rk = function(r, f)
        local a, b = Num(f[1], 0, 1e6), Num(f[2], 0, 1e6)
        if a and b and b >= a and #r.rests < CAP.rests then r.rests[#r.rests + 1] = { startT = a, endT = b } end
    end,
    rlock = function(r, f)
        r.lockout = { resetT = Num(f[1], 1e9, 1e11), visitNum = Num(f[2], 1, 99), prevFurthestBoss = Num(f[3], 0, CAP.lords) }
    end,
    rloot = function(r, f)
        local id, who = Num(f[1], 1, 1e7), Plain(f[2])
        if id and who ~= "" and #r.loot < CAP.loot then
            r.loot[#r.loot + 1] = { itemId = id, who = who, tier = "inner", isSet = Num(f[3]) == 1 or nil, worn = Num(f[4]) == 1 or nil,
                contested = Num(f[5]) == 1 or nil }
        end
    end,
    rset = function(r, f)
        local kind, source = Plain(f[5], 10), Plain(f[6], 10)
        if not KINDS[kind] or #r.sets >= CAP.sets then return end
        r.sets[#r.sets + 1] = { setID = Num(f[1], 0, 1e7), setName = Plain(f[2]) ~= "" and Plain(f[2]) or nil, count = Num(f[3], 0, 20),
            total = Num(f[4], 0, 20), kind = kind, source = SOURCES[source] and source or nil }
    end,
}
SR.KEYS = {}
for k in pairs(READ) do SR.KEYS[#SR.KEYS + 1] = k end

function SR.Read(d, key, f)
    if type(d) ~= "table" or not READ[key] then return end
    d.raid = d.raid or { place = {}, lords = {}, lordN = 0, rests = {}, loot = {}, sets = {} }
    READ[key](d.raid, f or {})
end

-- What came with the book, laid on it. Names are checked once more
-- against the book's own roster: nobody else is kept.
function SR.Keep(st, d)
    local r = type(d) == "table" and d.raid or nil
    if type(st) ~= "table" or type(r) ~= "table" or not r.on or st.kind ~= "raid" then return false end
    st.isRaid, st.legacyRaid = true, nil
    st.raidSize = r.size or 10
    st.companyCount = r.company or 0
    for _, p in ipairs(type(st.participants) == "table" and st.participants or {}) do
        if type(p) == "table" then p.tier = "inner" end
    end
    local inner = Inner(st)
    local function Only(list)
        local out = {}
        for _, n in ipairs(list or {}) do if inner[Low(n)] or inner[Low(First(n))] then out[#out + 1] = n end end
        return out
    end
    st.bosses = {}
    for id, b in pairs(r.lords) do
        b.innerFalls, b.saves = Only(b.innerFalls), Only(b.saves)
        st.bosses[id] = b
    end
    if #r.place > 0 then st.raidBosses = r.place end
    -- (how many lords the place holds is never guessed: only what the teller's book said)
    st.totalBosses = r.total
    st.breaks = r.rests
    st.lockout = r.lockout
    st.lootHighlight = {}
    for _, it in ipairs(r.loot) do
        if inner[Low(it.who)] or inner[Low(First(it.who))] then st.lootHighlight[#st.lootHighlight + 1] = it end
    end
    if #r.sets > 0 then st.setMilestones = r.sets end
    return true
end
