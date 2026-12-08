local ADDON_NAME, ns = ...

-- =========================================================
-- Editing a run (0.8.0: split out of Runs.lua).

-- =========================================================
-- Fixing a run (0.6.3): replace a wrong name (a player, boss, foe,
-- companion or pet) before writing the story. The recording itself is
-- never changed: the fixes are a list applied to the Summary, the Full
-- Log and the story's copy of the run, so every fix can be undone.
-- =========================================================
local function EscapePattern(str)
    return (str:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0"))
end

-- One fixed name pattern: whole words only, so "Rat" never changes "Pirate"
local function FixPattern(from)
    local p = EscapePattern(from)
    if from:sub(1, 1):match("%w") then p = "%f[%w]" .. p end
    if from:sub(-1):match("%w") then p = p .. "%f[%W]" end
    return p
end

function ns.ApplyRunFixes(adv, text)
    if type(text) ~= "string" or type(adv) ~= "table" or type(adv.fixes) ~= "table" then return text end
    for _, fx in ipairs(adv.fixes) do
        if type(fx) == "table" and type(fx.from) == "string" and fx.from ~= "" and type(fx.to) == "string" then
            text = text:gsub(FixPattern(fx.from), (fx.to:gsub("%%", "%%%%")))
        end
    end
    return text
end

-- A single name with the run's fixes applied
function ns.FixedName(adv, name)
    if type(name) ~= "string" then return name end
    return ns.ApplyRunFixes(adv, name)
end

-- How many name fixes a run keeps: the Edit run sheet lists them all, each
-- with its Undo
ns.RUN_FIX_MAX = 10

-- Adds a fix. Returns true, or false and why.
function ns.AddRunFix(advId, from, to)
    local adv = ns.FindAdventure(advId)
    if not adv then return false, "Pick a recording first." end
    from = tostring(from or ""):gsub("||", "|"):match("^%s*(.-)%s*$")
    to = tostring(to or ""):gsub("||", "|"):match("^%s*(.-)%s*$")
    from, to = ns.StripColors(from), ns.StripColors(to)
    if from == "" or to == "" then return false, "Type the wrong name and the right one." end
    if from == to then return false, "The new name is the same as the old one." end
    adv.fixes = type(adv.fixes) == "table" and adv.fixes or {}
    for _, fx in ipairs(adv.fixes) do
        if fx.from == from then
            fx.to = to
            if adv.exportText then adv.exportText = ns.BuildAdventureFullLog(adv) end
            ns.Notify("runChanged", adv)
            return true
        end
    end
    if #adv.fixes >= ns.RUN_FIX_MAX then return false, "A run keeps at most " .. ns.RUN_FIX_MAX .. " fixes. Undo one first." end
    table.insert(adv.fixes, { from = from, to = to })
    if adv.exportText then adv.exportText = ns.BuildAdventureFullLog(adv) end
    ns.Notify("runChanged", adv)
    return true
end

-- Undoes a fix: the recorded name comes back
function ns.RemoveRunFix(advId, idx)
    local adv = ns.FindAdventure(advId)
    if not adv or type(adv.fixes) ~= "table" or not adv.fixes[idx] then return false end
    table.remove(adv.fixes, idx)
    if adv.exportText then adv.exportText = ns.BuildAdventureFullLog(adv) end
    ns.Notify("runChanged", adv)
    return true
end

-- The names in a run that may need a fix: party, pets, bosses, named
-- foes and companions met, most important first (no duplicates)
function ns.RunNames(adv)
    local out, seen = {}, {}
    local function Add(n)
        n = type(n) == "string" and n:match("^%s*(.-)%s*$") or nil
        if n and n ~= "" and not seen[n:lower()] and #out < 24 then
            seen[n:lower()] = true
            table.insert(out, n)
        end
    end
    if type(adv) ~= "table" then return out end
    for _, p in ipairs(adv.participants or {}) do
        Add(p.name)
        if type(p.pet) == "string" then Add(p.pet:match("^(.-)%s*%(") or p.pet) end
    end
    for _, b in ipairs(adv.bossKills or {}) do Add(b) end
    for _, k in ipairs(adv.kills or {}) do Add(k) end
    local met = {}
    for k in pairs(type(adv.metCompanions) == "table" and adv.metCompanions or {}) do table.insert(met, k) end
    table.sort(met)
    for _, k in ipairs(met) do Add(k) end
    local foes = {}
    for k, n in pairs(type(adv.killCounts) == "table" and adv.killCounts or {}) do table.insert(foes, { k = k, n = n }) end
    table.sort(foes, function(x, y) if x.n ~= y.n then return x.n > y.n end return x.k < y.k end)
    for _, f in ipairs(foes) do Add(f.k) end
    return out
end

-- A story keeps its own copy of the run: give that copy the fixed names
-- (boss icons and the party line read them)
function ns.FixRunCopy(st)
    if type(st) ~= "table" or type(st.fixes) ~= "table" or #st.fixes == 0 then return end
    local function F(n) return ns.ApplyRunFixes(st, n) end
    for _, p in ipairs(st.participants or {}) do p.name = F(p.name); if p.pet then p.pet = F(p.pet) end end
    for i, b in ipairs(st.bossKills or {}) do st.bossKills[i] = F(b) end
    for i, k in ipairs(st.kills or {}) do st.kills[i] = F(k) end
    if type(st.bossInfo) == "table" then
        local info = {}
        for k, v in pairs(st.bossInfo) do info[F(k)] = v end
        st.bossInfo = info
    end
    st.title = F(st.title)
end

-- =========================================================
-- 0.6.5: edit a run by hand (live or saved): pick its dungeon, fix
-- a member's role. Both can be undone.
-- =========================================================

-- Sets the dungeon of a dungeon run. The recorded name is kept (the live
-- run still compares against it), and a title that was the old name
-- follows the new one. name nil or "" undoes the pick.
function ns.SetRunDungeon(advId, name, ejId)
    local adv = ns.FindAdventure(advId)
    if not adv then return false, "Pick a recording first." end
    if adv.kind == "world" then return false, "Only a dungeon run has a dungeon." end
    name = name and tostring(name):match("^%s*(.-)%s*$") or ""
    local old = adv.instanceName
    if name == "" then
        if not adv.instanceRecorded then return false, "Nothing to undo." end
        name = adv.instanceRecorded
        adv.instanceRecorded = nil
        if adv.ejRecorded ~= nil then adv.ejInstance = adv.ejRecorded or nil end
        adv.ejRecorded = nil
    else
        if not adv.instanceRecorded then
            adv.instanceRecorded = old or ""
            adv.ejRecorded = adv.ejInstance or false
        end
        adv.ejInstance = ejId or nil
    end
    if adv.title == old or adv.title == adv.zone or (adv.title or "") == "" then adv.title = name end
    adv.instanceName = name
    if adv.book and adv.book.instance == old then adv.book.instance = nil end
    if adv.exportText then adv.exportText = ns.BuildAdventureFullLog(adv) end
    ns.Notify("runChanged", adv)
    return true
end
