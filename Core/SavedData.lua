local ADDON_NAME, ns = ...

-- =========================================================
-- Saved data (0.8.0: split out of Core.lua). ns.EnsureDB makes the saved
-- file (RetoldDB) fit this version:
--   1. the upgrade steps (the list is in SavedDataUpgrades.lua, loaded right
--      before this file), each run once, in order;
--   2. the checks that run every login (defaults, missing fields).
--
-- UPGRADE STEPS. One numbered list replaces the old migratedV... flags.
-- RetoldDB.dataVersion is the number of the last step that ran.
-- Rules:
--   * Add a new step at the END, with the next number. Never reorder,
--     renumber or delete a step: players' files remember the number.
--   * A step gets the saved table and must be safe on data that is
--     missing anything (a new player's file runs every step once).
--   * Steps run BEFORE the every-login checks, so a step can't count on
--     defaults being filled in. Use the Normalize* helpers when it needs
--     them (step 7 does).
--   * Every step has a test on old-shaped data in
--     Dev/harness/scenarios/upgrades.lua.
-- Steps 1-8 are the old flags, in the order the old code ran them (not
-- by version). `legacy` names the flag a file from before 0.8.0 carries:
-- such a file has no dataVersion yet, so a step runs when its flag is
-- missing. The flags stay in old files (an older addon version still
-- reads them); new files never get them.
-- =========================================================

local Normalize = ns.SavedDataNormalize
local NormalizePlayers, NormalizeRuns = Normalize.Players, Normalize.Runs


-- Runs the steps this file has not had yet. False when one failed: it is
-- in the debug log and the session's self-check, later steps wait, and the
-- next login tries again. The number of the step that failed is the
-- second value.
function ns.RunDataUpgrades(db)
    local function Try(step)
        local ok, err = pcall(step.run, db)
        if ok then
            ns.Debug("info", "saved data: step " .. step.n .. " done (" .. step.name .. ")")
        else
            ns.Debug("error", "saved data: step " .. step.n .. " failed (" .. step.name .. "): " .. tostring(err))
            -- (the saved file's report says it too: the addon carries on
            -- with data that is not fully upgraded until the next login)
            if ns.SelfCheckSeen then ns.SelfCheckSeen("data step failed", "step " .. step.n .. ": " .. tostring(err)) end
        end
        return ok
    end
    local have = tonumber(db.dataVersion)
    if not have then
        -- a file from before 0.8.0 (or a new one): the old flags say
        -- which of the first steps it already had
        local oldFile = false
        for _, step in ipairs(ns.DATA_UPGRADES) do
            if step.legacy and db[step.legacy] then oldFile = true end
        end
        have = 0
        for _, step in ipairs(ns.DATA_UPGRADES) do
            if step.legacy then
                if not db[step.legacy] then
                    if not Try(step) then return false, step.n end
                    -- an old file keeps its flags complete, so a retry
                    -- after a failed step never repeats this one
                    if oldFile then db[step.legacy] = true end
                end
                have = step.n
            end
        end
        db.dataVersion = have
    end
    for _, step in ipairs(ns.DATA_UPGRADES) do
        if step.n > have then
            if not Try(step) then return false, step.n end
            have = step.n
            db.dataVersion = have
        end
    end
    return true
end

-- The full check runs once per RetoldDB table (it also runs the
-- upgrade steps and rebuilds old Full Logs). Later calls return at once:
-- EnsureDB is called on every copy, and a slow copy was one lead in the
-- 0.4.0 Ctrl+C bug.
local LEGACY_ADDON = "RPChronicler"
local dupWarned, dupPopped = false, false

local function HasSavedContent(db)
    if type(db) ~= "table" then return false end
    if db.wipedAt then return true end
    if type(db.stories) == "table" and next(db.stories) ~= nil then return true end
    if type(db.adventures) == "table" and next(db.adventures) ~= nil then return true end
    return false
end

local pendingImportMsg = nil

-- =========================================================
-- Load guard (1.4.0). When one of the addon's files fails to load, the
-- game still loads the others and still hands over the saved file. An
-- upgrade step or an every-login check that then finds a function
-- missing could skip its work and still count as done, and the saved
-- file would carry the gap for ever. So nothing in the saved file is
-- moved, upgraded or rewritten unless the whole addon loaded:
--   * ns.LOAD_COMPLETE is set by the last line of UI/UI_Commands.lua,
--     the toc's last file (the release's too);
--   * Core/Debug.lua counts the errors from our files that come while
--     loading (ns.NoteLoadError); files before it are checked by a name
--     each defines near its end (LOAD_MARKS);
--   * the upgrade list is whole (numbered 1..n with no gap).
-- A held session prints one chat line at login and says why in the
-- self-check; the next login with a whole addon upgrades as usual.
-- =========================================================
local LOAD_MARKS = {
    "PushBounded",          -- Core/Core.lua
    "InspectLook",          -- Core/Game.lua
    "QuietMay",             -- Core/Quiet.lua
    "GetRoleTag",           -- Core/Text.lua
    "SavedDataNormalize",   -- Core/SavedDataUpgrades.lua
    "AccountCharacters",    -- Core/Characters.lua
    "SaveNoteSpot",         -- Core/Messenger.lua
    "RenameQuestionDue",    -- Core/CharRename.lua
    "GetUnitRole",          -- Features/People/Roles.lua
    "BuildDebugReport",     -- Core/Debug.lua
}

function ns.NoteLoadError(text)
    ns.loadErrors = (ns.loadErrors or 0) + 1
    ns.loadErrorFirst = ns.loadErrorFirst or tostring(text or "?"):sub(1, 160)
end

-- True when every file of the addon loaded; else false and why
function ns.AddonLoadWhole()
    if not ns.LOAD_COMPLETE then return false, "the last file did not finish loading" end
    if ns.loadErrors then return false, ns.loadErrors .. " error(s) while loading: " .. tostring(ns.loadErrorFirst) end
    for _, name in ipairs(LOAD_MARKS) do
        if ns[name] == nil then return false, "missing " .. name end
    end
    local steps = ns.DATA_UPGRADES
    if type(steps) ~= "table" or #steps == 0 then return false, "no upgrade list" end
    for i, step in ipairs(steps) do
        if type(step) ~= "table" or step.n ~= i or type(step.run) ~= "function" then
            return false, "upgrade list broken at " .. i
        end
    end
    return true
end

local heldWhy, heldTold = nil, false
local HELD_MSG = "|cffffd100Retold:|r |cffff6b6bsome of its files did not load, so your books, companions and settings were left exactly as they are this session. Reinstall Retold and restart the game to get everything back.|r"

-- True (and logged once) while the saved file must be left alone
function ns.SavedDataHeld()
    local whole, why = ns.AddonLoadWhole()
    if whole then return false end
    if not heldWhy then
        heldWhy = why
        if ns.Debug then pcall(ns.Debug, "error", "saved data held: " .. tostring(why)) end
        if ns.SelfCheckSeen then pcall(ns.SelfCheckSeen, "saved data held", why) end
    end
    return true
end

local function TellHeld()
    if heldTold or not ns.SavedDataHeld() then return end
    heldTold = true
    print(HELD_MSG)
end

local function FlushImportMsg()
    if pendingImportMsg then
        print(pendingImportMsg)
        pendingImportMsg = nil
    end
end

-- Legacy SavedVariables migration: if the user renamed WTF RPChronicler.lua
-- to Retold.lua (or upgrades with RPChroniclerDB still loaded), copy all data
-- cleanly into RetoldDB once when RetoldDB has no saved books/runs yet, then clear it.
function ns.MigrateLegacyDB()
    -- (1.4.0: a half-loaded addon moves nothing between the two files)
    if ns.SavedDataHeld() then return end
    local ok, err = pcall(function()
        local legacy = _G.RPChroniclerDB
        if type(legacy) == "table" and next(legacy) ~= nil then
            local current = _G.RetoldDB
            if not HasSavedContent(current) then
                _G.RetoldDB = legacy
                ns._dbChecked = nil
                local nBooks = type(legacy.stories) == "table" and #legacy.stories or 0
                local msg = "Retold: Imported " .. nBooks .. (nBooks == 1 and " book" or " books") .. " from your RPChronicler save."
                pendingImportMsg = "|cffffd100Retold:|r Imported " .. nBooks .. (nBooks == 1 and " book" or " books") .. " from your RPChronicler save."
                if ns.Debug then ns.Debug("info", msg) end
            else
                if ns.Debug then ns.Debug("info", "skipped RPChroniclerDB migration: RetoldDB already has saved books/runs or wipedAt") end
            end
            _G.RPChroniclerDB = nil
        elseif legacy ~= nil then
            _G.RPChroniclerDB = nil
        end
        if type(_G.RetoldDB) ~= "table" then _G.RetoldDB = {} end
    end)
    if not ok then
        if ns.Debug then ns.Debug("error", "MigrateLegacyDB: " .. tostring(err)) end
        if type(_G.RetoldDB) ~= "table" then _G.RetoldDB = {} end
    end
end

local function LegacyAddOnLoaded()
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, LEGACY_ADDON)
        if ok then return loaded and true or false end
    end
    if IsAddOnLoaded then
        local ok, loaded = pcall(IsAddOnLoaded, LEGACY_ADDON)
        if ok then return loaded and true or false end
    end
    return false
end

local function DisableLegacyAddOn()
    if C_AddOns and C_AddOns.DisableAddOn then
        pcall(C_AddOns.DisableAddOn, LEGACY_ADDON)
    elseif DisableAddOn then
        pcall(DisableAddOn, LEGACY_ADDON)
    end
end

local DUP_MSG = "The old RPChronicler folder is still installed, so it was switched off for your next login. You can delete Interface\\AddOns\\RPChronicler once your books show in Retold."

function ns.CheckDuplicateLegacyAddOn(canPopup)
    if not LegacyAddOnLoaded() then return false end
    DisableLegacyAddOn()
    if not dupWarned then
        dupWarned = true
        print("|cffffd100Retold|r |cffff6b6b" .. DUP_MSG .. "|r")
    end
    -- (1.1.0: this file says so; the note itself is the UI's: UI_Note.lua)
    if canPopup and not dupPopped then
        dupPopped = true
        ns.Notify("duplicateAddon", DUP_MSG)
    end
    return true
end

ns.On("ADDON_LOADED", function(_, name)
    if name == ADDON_NAME then
        ns.MigrateLegacyDB()
        ns.EnsureDB()
        ns.CheckDuplicateLegacyAddOn(false)
    elseif name == LEGACY_ADDON then
        ns.CheckDuplicateLegacyAddOn(false)
    end
end)

ns.On("VARIABLES_LOADED", function()
    ns.MigrateLegacyDB()
    ns.EnsureDB()
end)

ns.On("PLAYER_LOGIN", function()
    ns.MigrateLegacyDB()
    ns.EnsureDB()
    TellHeld()
    FlushImportMsg()
    ns.CheckDuplicateLegacyAddOn(true)
end)

function ns.EnsureDB()
    ns.MigrateLegacyDB()
    if RetoldDB and ns._dbChecked == RetoldDB then return end
    RetoldDB = RetoldDB or {}
    local db = RetoldDB
    if ns.SavedDataHeld() then
        -- (1.4.0, the load guard above) no step, no check, no rewrite: only
        -- the empty places the rest of the code reads, where none exist
        for _, k in ipairs({ "players", "adventures", "stories", "journals", "rpProfiles", "logGroups", "capture", "taleRows", "chars" }) do
            if db[k] == nil then db[k] = {} end
        end
        return
    end
    db.players = db.players or {}
    db.adventures = db.adventures or {}

    ns.RunDataUpgrades(db)

    -- (1.1.0: a player's own quickBookAsk and newsLetter are never
    -- rewritten; the defaults of those two are for new files only)

    -- Every login: settings hold a valid value, and nothing is missing
    for _, d in ipairs(ns.SETTINGS) do
        db[d.key] = ns.CoerceSetting(d, db[d.key])
    end
    -- (1.4: Copy for RP is gone. A player's old copy tabs and lastSliceId
    -- stay in the file untouched; nothing reads or makes them any more)
    db.logGroups = type(db.logGroups) == "table" and db.logGroups or {}
    for _, g in ipairs(ns.LOG_GROUPS) do
        if db.logGroups[g.key] == nil then db.logGroups[g.key] = true end
    end
    db.capture = type(db.capture) == "table" and db.capture or {}
    for _, c in ipairs(ns.CAPTURE_TYPES) do
        if db.capture[c.key] == nil then db.capture[c.key] = true end
    end
    -- 1.0.1: which rows the short tale's reckoning shows (Options > Short tales)
    db.taleRows = type(db.taleRows) == "table" and db.taleRows or {}
    for _, r in ipairs(ns.TALE_ROWS or {}) do
        if db.taleRows[r.key] == nil then db.taleRows[r.key] = r.on and true or false end
    end
    db.stories = type(db.stories) == "table" and db.stories or {}
    -- 0.8.2: one journal per character (Features/People/Journal.lua)
    db.journals = type(db.journals) == "table" and db.journals or {}
    -- 0.8.3: short copies of RP profiles (Features/Profiles/ProfileKeep.lua)
    db.rpProfiles = type(db.rpProfiles) == "table" and db.rpProfiles or {}
    -- (1.1 dungeons saved by themselves, the capture audit and the met
    -- live table are created by data step 28)
    NormalizePlayers(db)
    NormalizeRuns(db)
    -- 0.6.3: link stories imported without a Run ID to their recording
    if ns.RelinkStories and not ns.storiesRelinked then
        ns.storiesRelinked = true
        pcall(ns.RelinkStories)
    end
    ns._dbChecked = db
end
