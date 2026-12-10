local ADDON_NAME, ns = ...

-- =========================================================
-- RAID PROBE (1.1.0a test builds only). The first look at what this
-- client says inside a raid, so the raid books are built on facts and
-- not guesses. It fires by itself on entering a raid (and when the
-- raid lockouts or the group change), reads only, and keeps the
-- answers in the self-check ("found", key "raid"), saved at logout.
-- Nothing is shown, played, said in chat or sent to anyone, and no
-- names or chat text are kept: only the shape of each message.
--
--  * door: the raid's instance id, name, difficulty and size on entry;
--  * lockouts: GetNumSavedInstances with each reset as seconds and as
--    a timestamp, and the bosses the game lists for each;
--  * bosses: ENCOUNTER_START / ENCOUNTER_END / BOSS_KILL ids and names;
--  * sets: itemSetID and binding of worn and carried items, and of
--    each item looted in the raid (a drop, against a crafted piece);
--  * chat: raid, raid leader, raid warning and instance chat events,
--    counted, with the shape of the sender and whether it was readable;
--  * group: raid size, groups and roles as numbers only.
-- =========================================================
if not (ns.IsTestBuild and ns.IsTestBuild()) then return end

local CAP = 40
local raid

local function Flag(fn, ...)
    if not fn then return "missing" end
    local ok, v = pcall(fn, ...)
    if not ok then return "error" end
    if ns.IsSecret and ns.IsSecret(v) then return "secret" end
    return tostring(v)
end

local function Add(list, text)
    if #list < CAP then list[#list + 1] = text end
end

local function Save()
    if not raid and ns.SelfCheckNote then
        raid = { doors = {}, lockouts = {}, bosses = {}, sets = {}, loot = {}, chat = {}, group = {} }
        ns.SelfCheckNote("raid", raid)
    end
    return raid
end

local function ItemSet(id)
    local get = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not get then return nil end
    local ok, r = pcall(function() return { get(id) } end)
    if not ok or type(r) ~= "table" then return nil end
    -- 3 quality, 14 bind type, 15 expansion, 16 item set id
    return ns.SafeNum(r[16]), ns.SafeNum(r[14]), ns.SafeNum(r[3]), ns.SafeStr(r[2])
end

local function SetName(setId)
    local f = C_Item and C_Item.GetItemSetInfo or GetItemSetInfo
    if not f then return "no API" end
    local ok, name = pcall(f, setId)
    return ok and (ns.SafeStr(name) or "nil") or "error"
end

local function Door()
    local r = Save()
    if not r or not IsInInstance then return end
    local ok, inside, kind = pcall(IsInInstance)
    if not ok or not ns.SafeBool(inside) then return end
    local name, itype, diffId, diffName, maxPlayers, _, _, instanceId = GetInstanceInfo()
    r.inInstanceType = ns.SafeStr(kind)
    local text = string.format("%s id=%s type=%s diff=%s/%s max=%s zone=%s map=%s",
        ns.SafeStr(name) or "?", tostring(ns.SafeNum(instanceId)), tostring(ns.SafeStr(itype)),
        tostring(ns.SafeNum(diffId)), tostring(ns.SafeStr(diffName)), tostring(ns.SafeNum(maxPlayers)),
        tostring(Flag(GetRealZoneText)), tostring(Flag(C_Map and C_Map.GetBestMapForUnit, "player")))
    -- every door once, raid or not, so the first look is never lost
    for _, d in ipairs(r.doors) do if d == text then return end end
    Add(r.doors, text)
end

local function Group()
    local r = Save()
    if not r then return end
    local g = r.group
    g.isInRaid = Flag(IsInRaid)
    g.isInGroup = Flag(IsInGroup)
    g.members = Flag(GetNumGroupMembers)
    g.raidDifficulty = Flag(GetRaidDifficultyID)
    local groups, roles, n = {}, {}, tonumber(g.members) or 0
    if GetRaidRosterInfo and n > 0 and g.isInRaid == "true" then
        for i = 1, math.min(n, 40) do
            local ok, _, _, sub, _, _, _, _, _, _, role = pcall(GetRaidRosterInfo, i)
            if ok then
                sub = ns.SafeNum(sub)
                if sub then groups[sub] = (groups[sub] or 0) + 1 end
                role = ns.SafeStr(role) or "none"
                roles[role] = (roles[role] or 0) + 1
            end
        end
    end
    local gs, rs = {}, {}
    for k, v in pairs(groups) do gs[#gs + 1] = k .. "=" .. v end
    for k, v in pairs(roles) do rs[#rs + 1] = k .. "=" .. v end
    table.sort(gs) table.sort(rs)
    g.subgroups = table.concat(gs, " ")
    g.roles = table.concat(rs, " ")
end

local function Lockouts()
    local r = Save()
    if not r or not GetNumSavedInstances then return end
    local l = r.lockouts
    for k in pairs(l) do l[k] = nil end
    local okN, n = pcall(GetNumSavedInstances)
    n = okN and ns.SafeNum(n) or 0
    l.count = n
    l.readAt = time and time() or 0
    for i = 1, math.min(n or 0, 20) do
        local ok, name, lockId, reset, diff, locked, extended, _, isRaid, maxPlayers, diffName, numEnc, prog, _, instanceId =
            pcall(GetSavedInstanceInfo, i)
        if ok then
            reset = ns.SafeNum(reset)
            local entry = string.format("%s instanceId=%s lockoutId=%s diff=%s/%s raid=%s max=%s locked=%s extended=%s reset=%ss resetAt=%s bosses=%s/%s",
                ns.SafeStr(name) or "?", tostring(ns.SafeNum(instanceId)), tostring(ns.SafeNum(lockId)),
                tostring(ns.SafeNum(diff)), tostring(ns.SafeStr(diffName)), tostring(ns.SafeBool(isRaid)),
                tostring(ns.SafeNum(maxPlayers)), tostring(ns.SafeBool(locked)), tostring(ns.SafeBool(extended)),
                tostring(reset), tostring(reset and l.readAt and (l.readAt + reset) or nil),
                tostring(ns.SafeNum(prog)), tostring(ns.SafeNum(numEnc)))
            local names = {}
            if GetSavedInstanceEncounterInfo then
                for j = 1, math.min(ns.SafeNum(numEnc) or 0, 20) do
                    local okE, bname, _, dead = pcall(GetSavedInstanceEncounterInfo, i, j)
                    if okE then names[#names + 1] = (ns.SafeStr(bname) or "?") .. (ns.SafeBool(dead) and "+" or "-") end
                end
            end
            l["saved" .. i] = entry .. " | " .. table.concat(names, ", ")
        end
    end
    if GetSavedInstanceChatLink == nil then l.chatLink = "missing" end
    l.hasRequestRaidInfo = RequestRaidInfo and true or false
end

local function Sets()
    local r = Save()
    if not r then return end
    local s = r.sets
    local counts, bits = {}, {}
    local function Take(id, where)
        local setId, bind, quality = ItemSet(id)
        if not setId then
            if setId == nil then s.itemInfoMissing = (s.itemInfoMissing or 0) + 1 end
            return
        end
        if setId <= 0 then return end
        counts[setId] = (counts[setId] or 0) + 1
        Add(bits, string.format("%s item=%s set=%s bind=%s q=%s", where, id, setId, tostring(bind), tostring(quality)))
    end
    for slot = 1, 19 do
        local ok, id = pcall(GetInventoryItemID, "player", slot)
        id = ok and ns.SafeNum(id) or nil
        if id then Take(id, "worn" .. slot) end
    end
    local get = C_Container and C_Container.GetContainerItemID
    local nSlots = C_Container and C_Container.GetContainerNumSlots
    if get and nSlots then
        for bag = 0, 5 do
            local okS, slots = pcall(nSlots, bag)
            for slot = 1, (okS and ns.SafeNum(slots)) or 0 do
                local ok, id = pcall(get, bag, slot)
                id = ok and ns.SafeNum(id) or nil
                if id then Take(id, "bag" .. bag) end
            end
        end
    end
    s.items = bits
    local per = {}
    for setId, c in pairs(counts) do per[#per + 1] = string.format("set %d: %d pieces (%s)", setId, c, SetName(setId)) end
    table.sort(per)
    s.pieces = per
    s.getItemInfoSetIdIndex16 = (C_Item and C_Item.GetItemInfo or GetItemInfo) and "tested" or "no API"
    s.readAt = time and time() or 0
end

local CHAT = { "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" }

local function Shape(sender)
    if ns.IsSecret and ns.IsSecret(sender) then return "secret" end
    if type(sender) ~= "string" then return type(sender) end
    local dash = sender:find("-", 1, true) and "realm" or "norealm"
    local space = sender:find(" ", 1, true) and "spaced" or "single"
    return dash .. "/" .. space
end

ns.On(CHAT, function(event, text, sender)
    local r = Save()
    if not r then return end
    local c = r.chat[event] or { n = 0, shapes = {} }
    r.chat[event] = c
    c.n = c.n + 1
    local shape = Shape(sender) .. (ns.IsSecret and ns.IsSecret(text) and "/textSecret" or "/textReadable")
    c.shapes[shape] = (c.shapes[shape] or 0) + 1
end)

ns.On("ENCOUNTER_START", function(_, id, name, diff, size)
    local r = Save()
    if r then Add(r.bosses, string.format("START id=%s %s diff=%s size=%s", tostring(ns.SafeNum(id)), tostring(ns.SafeStr(name)), tostring(ns.SafeNum(diff)), tostring(ns.SafeNum(size)))) end
end)
ns.On("ENCOUNTER_END", function(_, id, name, diff, size, success)
    local r = Save()
    if r then Add(r.bosses, string.format("END id=%s %s diff=%s size=%s success=%s", tostring(ns.SafeNum(id)), tostring(ns.SafeStr(name)), tostring(ns.SafeNum(diff)), tostring(ns.SafeNum(size)), tostring(ns.SafeNum(success)))) end
end)
ns.On("BOSS_KILL", function(_, id, name)
    local r = Save()
    if r then Add(r.bosses, string.format("KILL id=%s %s", tostring(ns.SafeNum(id)), tostring(ns.SafeStr(name)))) end
end)

-- an item the player looted inside an instance: its set and binding
ns.On("CHAT_MSG_LOOT", function(_, text)
    local r = Save()
    if not r or not IsInInstance or not ns.SafeBool(select(1, IsInInstance())) then return end
    text = ns.SafeStr(text)
    if not text then return end
    local id = tonumber(text:match("|Hitem:(%d+)"))
    if not id then return end
    local setId, bind, quality = ItemSet(id)
    if setId and setId > 0 then
        Add(r.loot, string.format("looted item=%s set=%s bind=%s q=%s", id, setId, tostring(bind), tostring(quality)))
    end
end)

local function Everything()
    Door()
    Group()
    Sets()
    if RequestRaidInfo then pcall(RequestRaidInfo) end
    Lockouts()
end

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

ns.On({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }, function()
    Later(4, Everything)
end)
ns.On("UPDATE_INSTANCE_INFO", function() Lockouts() end)
ns.On("GROUP_ROSTER_UPDATE", function() Group() end)
ns.On("ENCOUNTER_END", function() Later(3, Sets) end)
ns.On("PLAYER_LOGOUT", function() Sets() Lockouts() Group() end)
ns.On("PLAYER_LOGIN", function() Save() end)
