local ADDON_NAME, ns = ...

-- =========================================================
-- Companion import, source 2: Total RP 3 (read only).
-- The people the player gave a relation or wrote a note on in Total RP 3.
-- The directory of everyone it ever received (TRP3_Register.profiles) is
-- only looked up by id, never listed: a mouseover is not a choice.
-- Layout: Dev/ADDON_INTEROP_SCHEMAS.md, section 4.
--   RELATIONS  people with a relation or a note come to the list
--   ENRICH     only companions already on the wall get the details
-- In character later: a relation reads as how the two stand (friend,
-- kin, rival); a note stays the player's own words.
-- =========================================================

local TAG = { FAMILY = "family", FRIEND = "friend", LOVE = "friend", UNFRIENDLY = "rival" }
local BUILTIN = { UNFRIENDLY = "Unfriendly", NEUTRAL = "Neutral", BUSINESS = "Business",
    FRIEND = "Friend", LOVE = "Love", FAMILY = "Family" }

local function G(name) return rawget(_G, name) end
local function T(v) return type(v) == "table" and v or nil end

-- The player's own profile id: Total RP 3's own answer first, then its
-- list of own characters ("First Last" on Forever, "Name-Realm" elsewhere)
local function OwnProfileId()
    local api = T(G("AddOn_TotalRP3"))
    local player = api and T(api.Player)
    if player and type(player.GetCurrentUser) == "function" then
        local ok, user = pcall(player.GetCurrentUser)
        if ok and type(user) == "table" and type(user.GetProfileID) == "function" then
            local ok2, id = pcall(user.GetProfileID, user)
            if ok2 and type(id) == "string" and id ~= "" then return id end
        end
    end
    local chars = T(G("TRP3_Characters"))
    if not chars then return nil end
    local me = ns.Me and ns.Me() or nil
    if not me then return nil end
    for _, key in ipairs({ me, ns.MyCharKey and ns.MyCharKey() or false, (me:gsub("%s", "-")) }) do
        local rec = key and T(chars[key])
        if rec and type(rec.profileID) == "string" and rec.profileID ~= "" then return rec.profileID end
    end
    return nil
end

-- character ids by profile id, walked once (the directory can be large)
local function CharactersByProfile(reg)
    local by = {}
    for id, rec in pairs(T(reg.character) or {}) do
        local pid = type(id) == "string" and type(rec) == "table" and rec.profileID
        if type(pid) == "string" then
            local list = by[pid]
            if not list then list = {} by[pid] = list end
            list[#list + 1] = id
        end
    end
    for _, list in pairs(by) do table.sort(list) end
    return by
end

-- "First Last" for a profile: a character id that names it, else the
-- profile's own first and last name
local function NameOf(pid, reg, by)
    local profile = T(T(reg.profiles) and reg.profiles[pid])
    for _, id in ipairs(by[pid] or {}) do
        local plain = id:match("^(.-)%-[^%-]*$")
        local key = id:find("%s") and id or (plain and plain:find("%s") and plain) or id
        if ns.ImportKey(key) then return key end
    end
    local link = profile and T(profile.link)
    if link then
        local ids = {}
        for id in pairs(link) do if type(id) == "string" then ids[#ids + 1] = id end end
        table.sort(ids)
        for _, id in ipairs(ids) do if ns.ImportKey(id) then return id end end
    end
    local c = profile and T(profile.characteristics)
    local fn, ln = c and ns.SafeStr(c.FN), c and ns.SafeStr(c.LN)
    if fn and fn ~= "" and ln and ln ~= "" then return fn .. " " .. ln end
    return nil
end

-- 1.2: personality read from a profile: the preset sliders (clearly off
-- centre only), then a small keyword pass over custom slider words, the
-- misc info nickname/motto and the at-first-glance titles. Sliders weigh
-- more than words. Returns up to two archetype keys, or nil.
-- [preset id] = { left-word trait, right-word trait }
local PRESET = {
    [1] = { "eccentric", "stoic" }, [4] = { "protective", nil }, [6] = { nil, "fierce" },
    [7] = { "eccentric", "stoic" }, [8] = { "reckless", "protective" },
    [9] = { "cautious", "reckless" }, [10] = { "stoic", "jester" }, [11] = { "fierce", "cautious" },
}
local WORDS = {
    reckless = { "reckless", "impulsive", "rash", "daring", "hasty", "wild" },
    stoic = { "stoic", "calm", "stern", "disciplined", "patient", "quiet", "serious" },
    jester = { "jest", "joker", "funny", "playful", "merry", "prank", "cheerful" },
    protective = { "protect", "guardian", "loyal", "shield", "defender", "kind" },
    cautious = { "cautious", "careful", "wary", "timid", "shy", "suspicious" },
    fierce = { "fierce", "brutal", "fury", "ferocious", "battle", "warrior", "bold" },
    eccentric = { "eccentric", "odd", "strange", "mad", "quirky", "weird", "dreamer" },
}
local function Traits(profile)
    local score = {}
    local function Add(k, n) if k then score[k] = (score[k] or 0) + n end end
    local function Scan(text, n)
        text = type(text) == "string" and text:lower() or nil
        if not text or text == "" then return end
        for k, list in pairs(WORDS) do
            for _, w in ipairs(list) do
                if text:find(w, 1, true) then Add(k, n) break end
            end
        end
    end
    local ch = T(profile.characteristics)
    for _, s in ipairs(ch and T(ch.PS) or {}) do
        if type(s) == "table" then
            local v = tonumber(s.V2)
            if not v and tonumber(s.VA) then v = math.floor(tonumber(s.VA) * 20 / 6 + 0.5) end
            v = v or 10
            local pre = tonumber(s.ID) and PRESET[tonumber(s.ID)]
            if pre then
                if v <= 6 then Add(pre[1], 10 - v) elseif v >= 14 then Add(pre[2], v - 10) end
            else
                -- custom pair: the word on the side the slider leans to
                if v <= 6 then Scan(s.LT, 2) elseif v >= 14 then Scan(s.RT, 2) end
            end
        end
    end
    for _, m in ipairs(ch and T(ch.MI) or {}) do
        if type(m) == "table" and (m.ID == 3 or m.ID == 4) then Scan(m.VA, 1) end
    end
    local pe = T(T(profile.misc) and profile.misc.PE)
    for _, slot in pairs(pe or {}) do
        if type(slot) == "table" and slot.AC == true then Scan(slot.TI, 1) Scan(slot.TX, 1) end
    end
    local keys = {}
    for k, n in pairs(score) do if n >= 2 then keys[#keys + 1] = k end end
    table.sort(keys, function(a, b) if score[a] ~= score[b] then return score[a] > score[b] end return a < b end)
    if #keys == 0 then return nil end
    return { keys[1], keys[2] }
end
ns.Trp3ReadTraits = Traits

local function Read(mode, ctx)
    local reg = T(G("TRP3_Register"))
    if not reg or not T(reg.character) or not T(reg.profiles) then return nil, "no register" end
    local profiles = T(G("TRP3_Profiles"))
    local ownId = OwnProfileId()
    local own = ownId and profiles and T(profiles[ownId]) or nil
    if not own then return nil, "no own profile" end
    local Clean = ctx and ctx.Clean or ns.CleanRpText
    local enrichOnly = mode == "ENRICH"

    local cfg = T(G("TRP3_Configuration"))
    local custom = cfg and T(cfg.register_relation_list) or {}

    local by = CharactersByProfile(reg)
    local order, rows = {}, {}
    local function Row(pid)
        local r = rows[pid]
        if not r then r = {} rows[pid] = r order[#order + 1] = pid end
        return r
    end
    -- relations: set on the player's own profile only
    for pid, rel in pairs(T(own.relation) or {}) do
        if type(pid) == "string" and type(rel) == "string" and rel ~= "" and rel ~= "NONE" then
            Row(pid).relation = rel
        end
    end
    -- notes: on the own profile first, then the account-wide ones
    for _, src in ipairs({ T(own.notes) or {}, T(G("TRP3_Notes")) or {} }) do
        for pid, text in pairs(src) do
            if type(pid) == "string" and type(text) == "string" and text ~= "" then
                local r = Row(pid)
                r.note = r.note or text
            end
        end
    end

    -- 1.2: companions already on the wall are looked up by name, so their
    -- personality can fill even with no relation or note (never offered)
    local have = {}
    for _, pid in ipairs(order) do have[pid] = true end
    local extra = {}
    for key in pairs(T(ctx and ctx.companions) or {}) do
        for _, id in ipairs({ key, (key:gsub("%s", "-")) }) do
            local rec = T(reg.character[id])
            local pid = rec and rec.profileID
            if type(pid) == "string" and not have[pid] then
                have[pid] = true
                extra[pid] = true
                Row(pid)
                break
            end
        end
    end

    table.sort(order)
    local candidates, skipped = {}, 0
    for _, pid in ipairs(order) do
        local r = rows[pid]
        local name = NameOf(pid, reg, by)
        if not name or pid == ownId then
            skipped = skipped + 1
        else
            local c = { name = name, id = pid, tags = {}, enrichOnly = (enrichOnly or extra[pid]) or nil }
            if r.relation then
                c.relation = r.relation
                local def = T(custom[r.relation])
                c.relationName = BUILTIN[r.relation] or (def and ns.SafeStr(def.name)) or nil
                if c.relationName and Clean then c.relationName = Clean(c.relationName, 40) end
                local tag = TAG[r.relation]
                if tag then c.tags[1] = tag end
                c.curated = (tag == "friend" or tag == "family")
            end
            c.traits = Traits(T(reg.profiles[pid]) or {})
            if c.curated == nil then c.curated = false end
            if r.note and Clean then c.note = Clean(r.note, ns.IMPORT_NOTE_MAX) end
            -- facts the directory knows (often missing)
            local ch
            for _, id in ipairs(by[pid] or {}) do ch = T(reg.character[id]) if ch then break end end
            if ch then
                c.race = ns.SafeStr(ch.race)
                c.classFile = ns.SafeStr(ch.class)
                c.guild = ns.SafeStr(ch.guild)
            end
            candidates[#candidates + 1] = c
        end
    end
    return { candidates = candidates, skipped = skipped }
end

ns.RegisterImportSource({
    id = "trp3", order = 20, label = "Total RP 3", addon = "totalRP3",
    setting = "importTrp3", curated = { RELATIONS = true }, Read = Read,
})
