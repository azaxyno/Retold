local ADDON_NAME, ns = ...

-- =========================================================
-- RAID JOURNAL PROBE (1.1.0a test builds only). Next to RaidProbe: a
-- few seconds after login, asks the Encounter Journal which raids this
-- client lists and each one's bosses (journal id and the dungeon
-- encounter id that ENCOUNTER_START gives), so the Tier 1 raids' boss
-- ids are known without having to fight them. Read only: never while the
-- journal is open or in combat (tried again later), and its tier and
-- chosen raid are put back as they were. Answers: self-check "found", key
-- "raidJournal". Nothing is shown or sent.
-- =========================================================
if not (ns.IsTestBuild and ns.IsTestBuild()) then return end

local function Say(v)
    if v == nil then return "nil" end
    if ns.IsSecret and ns.IsSecret(v) then return "secret" end
    return tostring(v)
end
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local res = { pcall(fn, ...) }
    if not res[1] then return nil end
    return res[2], res[3], res[4], res[5], res[6], res[7], res[8]
end

local function Read(out)
    if type(EJ_GetInstanceByIndex) ~= "function" then
        local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        Call(load, "Blizzard_EncounterJournal")
    end
    if not (type(EJ_GetInstanceByIndex) == "function" and type(EJ_GetNumTiers) == "function" and type(EJ_SelectTier) == "function") then
        out.note = "journal calls missing"
        return
    end
    -- the journal is the player's: never while it is open, and its tier
    -- and chosen raid are put back as they were
    local ej = _G.EncounterJournal
    if ej and ej.IsShown and ej:IsShown() then
        out.note = "journal open; waited"
        return false
    end
    local was = Call(EJ_GetCurrentTier)
    local wasInstance = ej and tonumber(ej.instanceID) or nil
    local wasEncounter = ej and tonumber(ej.encounterID) or nil
    local tiers = tonumber(Call(EJ_GetNumTiers)) or 0
    for tier = 1, tiers do
        Call(EJ_SelectTier, tier)
        for i = 1, 30 do
            local jid, name = Call(EJ_GetInstanceByIndex, i, true)
            if not jid then break end
            local row = { tier = tier, journalID = Say(jid), name = Say(name), bosses = {} }
            if EJ_SelectInstance and EJ_GetEncounterInfoByIndex then
                Call(EJ_SelectInstance, jid)
                for b = 1, 25 do
                    local bname, _, jeid, _, _, _, dungeonEncounterID = Call(EJ_GetEncounterInfoByIndex, b)
                    if not bname then break end
                    row.bosses[#row.bosses + 1] = Say(bname) .. " journal=" .. Say(jeid) .. " encounter=" .. Say(dungeonEncounterID)
                end
            end
            if #out.raids < 60 then out.raids[#out.raids + 1] = row end
        end
    end
    if tonumber(was) then Call(EJ_SelectTier, was) end
    if wasInstance and EJ_SelectInstance then
        Call(EJ_SelectInstance, wasInstance)
        if wasEncounter and EJ_SelectEncounter then Call(EJ_SelectEncounter, wasEncounter) end
    end
    return true
end

ns.On("PLAYER_LOGIN", function()
    local out = { raids = {} }
    if ns.SelfCheckNote then ns.SelfCheckNote("raidJournal", out) end
    local tries = 0
    local function Go()
        -- out of combat only; a journal that is open is tried again later
        if UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player")) then
            tries = tries + 1
            if tries < 6 and C_Timer and C_Timer.After then C_Timer.After(30, Go) end
            return
        end
        local ok, done = pcall(Read, out)
        if not ok then ns.Debug("info", "Raid journal probe failed: " .. tostring(done)) return end
        if done == false then
            tries = tries + 1
            if tries < 6 and C_Timer and C_Timer.After then C_Timer.After(30, Go) end
        else
            out.note = nil
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(12, Go) else Go() end
end)
