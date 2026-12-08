local ADDON_NAME, ns = ...

-- =========================================================
-- RP PROFILES, WHAT WE KEEP (0.8.3). The reader is RpProfiles.lua.
--
-- * Short copies for your companions and the people you really met (not
--   the strangers in Total RP 3's directory): RetoldDB.rpProfiles,
--   keyed by the name we know them by:
--     rpProfiles["Thal Brightwind"] = { title =, currently =, about =,
--         notes =, rpName =, source = "Total RP 3", ver =, at = time }
--   Read only here (the RP addon owns them): refreshed at login, every few
--   minutes and when someone new is met or added, whenever the RP addon
--   holds a newer version. They stay if the RP addon is turned off later;
--   a copy goes when its person is forgotten, and all of them go when
--   Options > Privacy > Read RP profiles is turned off.
-- * A run keeps its party's short lines as they were then
--   (run.rpLines[name] = "Knight of the Silver Hand. A tall, scarred..."),
--   at most ns.RP_RUN_LINE letters each, for the Full Log's [RP] lines.
-- * The live copy gets an [RP Profile] block for the people in the scene,
--   and your own profile goes with your character's journal
--   (ns.MyRpLine, read by Journal.lua's copy block).
-- In character, a profile is how the player describes their character:
-- the book never quotes it, it only colours how people look and act.
-- =========================================================

ns.RP_RUN_LINE = 140      -- letters of one [RP] line in the Full Log
ns.RP_RUN_MAX = 8         -- [RP] lines in one run's Full Log
ns.RP_COPY_MAX = 3        -- [RP Profile] blocks in one copy

ns.RegisterLogGroup(75, { key = "roleplay", label = "Who people are, as played", cats = { "journal", "rpProfiles" },
    tip = "Your character's journal (the My character page in Companions, entries written before the run ended) and, when you use Total RP 3 or MyRolePlay, one short line per party member from their RP profile." })
ns.RegisterLogTag(205, "[RP]", "how a player describes their own character in their RP profile (title, looks, manner): let it colour how they look and act, never quote it.")

local function Trim(s) return (tostring(s or "")):match("^%s*(.-)%s*$") end

local function DB()
    RetoldDB = RetoldDB or {}
    RetoldDB.rpProfiles = type(RetoldDB.rpProfiles) == "table" and RetoldDB.rpProfiles or {}
    return RetoldDB.rpProfiles
end

local FIELDS = { "title", "currently", "about", "notes", "rpName", "source", "ver" }

-- The people we keep copies for: companions (players) and the people you
-- met, by the name we know them by. Only full names (a first name alone
-- repeats on Forever).
local function KeptNames()
    local out = {}
    local function Add(name)
        name = Trim(name)
        local _, last = ns.SplitFullName(name)
        if name ~= "" and last and last ~= "" then out[name] = true end
    end
    for key, d in pairs(RetoldDB.players or {}) do
        if type(d) == "table" and (d.kind or "player") == "player" then Add(key) end
    end
    if ns.MetList then for _, m in ipairs(ns.MetList()) do Add(m.key) end end
    return out
end

local function Differs(a, b)
    for _, k in ipairs(FIELDS) do if a[k] ~= b[k] then return true end end
    return false
end

-- Reads every kept person again and keeps what is newer. Returns how many
-- copies changed. Nothing happens in combat or with the switch off.
local lastReport
function ns.RefreshRpProfiles()
    if not ns.RpProfilesOn() or not ns.RpSourceName() then return 0 end
    if InCombatLockdown and InCombatLockdown() then return 0 end
    local db, kept = DB(), KeptNames()
    local changed, have, gone = 0, 0, 0
    for name in pairs(kept) do
        local p = ns.ReadRpProfile(name)
        if p then
            local old = db[name]
            if type(old) ~= "table" or Differs(old, p) then
                local copy = { at = time() }
                for _, k in ipairs(FIELDS) do copy[k] = p[k] end
                db[name] = copy
                changed = changed + 1
            end
        end
        if db[name] then have = have + 1 end
    end
    for name in pairs(db) do
        if not kept[name] then db[name] = nil gone = gone + 1 end
    end
    local report = string.format("RP profiles: %s; %d copies kept, %d changed, %d let go", ns.RpReaderReport(), have, changed, gone)
    if report ~= lastReport then
        lastReport = report
        ns.Debug("profiles", report)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("rp profiles", ns.RpSourceName() .. ", " .. have .. " kept") end
    end
    if changed > 0 or gone > 0 then ns.Notify("rpProfilesChanged") end
    return changed
end

-- Someone's profile: what the RP addon holds now, else the copy we keep.
-- nil with the switch off.
function ns.RpProfile(name)
    if not ns.RpProfilesOn() or type(name) ~= "string" or name == "" then return nil end
    -- you: your own profile (Total RP 3 keeps it apart from everyone else's)
    if ns.PlayerName and name == ns.PlayerName() then return ns.ReadMyRpProfile() end
    local p = ns.ReadRpProfile(name)
    if p then return p end
    local db = DB()
    if type(db[name]) == "table" then return db[name] end
    local low = name:lower()
    for k, v in pairs(db) do
        if type(v) == "table" and k:lower() == low then return v end
    end
    return nil
end

-- "Knight of the Silver Hand. A tall, scarred elf who..." (title and the
-- start of the description, cut at a word end)
local function Joined(p, max)
    if type(p) ~= "table" then return nil end
    local parts = {}
    if p.title then parts[#parts + 1] = (p.title:gsub("[%.%s]+$", "")) .. "." end
    if p.about then parts[#parts + 1] = p.about end
    if #parts == 0 then return nil end
    return ns.ClipWords(table.concat(parts, " "), max)
end

function ns.RpLine(name, max)
    return Joined(ns.RpProfile(name), max or ns.RP_RUN_LINE)
end

-- Your own, for your copies (with your character's journal): title, age,
-- height and build when given, and the start of your description
function ns.MyRpLine()
    local p = ns.ReadMyRpProfile()
    if not p then return nil end
    local looks = {}
    if p.age then looks[#looks + 1] = "age " .. p.age end
    if p.height then looks[#looks + 1] = "height " .. p.height end
    if p.build then looks[#looks + 1] = "build " .. p.build end
    local text = Joined({ title = p.title, about = p.about }, ns.RP_MY_ABOUT_MAX + ns.RP_FIELD_MAX)
    if #looks > 0 then text = (text and (text .. " ") or "") .. "(" .. table.concat(looks, ", ") .. ")" end
    return text
end

-- ---------------------------------------------------------
-- A run keeps its party's lines as they were when each one joined
-- ---------------------------------------------------------
local function CaptureRunLines(run)
    if type(run) ~= "table" or not ns.RpProfilesOn() then return end
    local count = 0
    for _ in pairs(type(run.rpLines) == "table" and run.rpLines or {}) do count = count + 1 end
    for _, p in ipairs(ns.MergedRoster and ns.MergedRoster(run.participants) or run.participants or {}) do
        if count >= ns.RP_RUN_MAX then break end
        local name = type(p) == "table" and Trim(p.name) or ""
        if name ~= "" and not (run.rpLines and run.rpLines[name]) then
            local line = ns.RpLine(name, ns.RP_RUN_LINE)
            if line then
                run.rpLines = type(run.rpLines) == "table" and run.rpLines or {}
                run.rpLines[name] = line
                count = count + 1
            end
        end
    end
end
ns.CaptureRunRpLines = CaptureRunLines

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

ns.OnRun("started", function(run) Later(5, function() CaptureRunLines(run) end) end)
ns.OnRun("flush", function(run) CaptureRunLines(run) end)
local rosterPending = false
ns.On("GROUP_ROSTER_UPDATE", function()
    if rosterPending or not ns.GetActiveAdventure() then return end
    rosterPending = true
    Later(6, function()
        rosterPending = false
        CaptureRunLines(ns.GetActiveAdventure())
    end)
end)

-- The Full Log: one [RP] line per party member, yours first, written once
-- under the roster and never again in the timeline
ns.RegisterLogHeader(28, function(adv)
    if not ns.LogOn("rpProfiles") or not ns.RpProfilesOn() or type(adv) ~= "table" or type(adv.rpLines) ~= "table" then return nil end
    local names, out = {}, {}
    for name in pairs(adv.rpLines) do names[#names + 1] = name end
    local me = Trim(adv.char)
    table.sort(names, function(a, b)
        if (a == me) ~= (b == me) then return a == me end
        return a < b
    end)
    for i, name in ipairs(names) do
        if i > ns.RP_RUN_MAX then break end
        out[#out + 1] = "[RP] " .. name .. ": " .. tostring(adv.rpLines[name])
    end
    return #out > 0 and out or nil
end)

-- ---------------------------------------------------------
-- The live copy: an [RP Profile] block for the people in the scene
-- ---------------------------------------------------------
ns.RegisterCopyBlock(20, function(people)
    if not ns.RpProfilesOn() then return nil end
    local me = ns.PlayerName and ns.PlayerName() or nil
    local lines, n = {}, 0
    local function Field(label, text)
        if text then lines[#lines + 1] = ns.ColorText(label, ns.COLORS.lootType) .. " " .. ns.ColorText(text, ns.COLORS.softWhite) end
    end
    for _, name in ipairs(people or {}) do
        if n >= ns.RP_COPY_MAX then break end
        local p = name ~= me and ns.RpProfile(name)
        if p and (p.title or p.currently or p.about) then
            n = n + 1
            lines[#lines + 1] = ns.ColorText("[RP Profile:", ns.COLORS.gold) .. " " .. ns.ColorText(name, ns.COLORS.speaker)
                .. ns.ColorText("]", ns.COLORS.gold) .. (p.rpName and (" " .. ns.ColorText("(plays as " .. p.rpName .. ")", ns.COLORS.muted)) or "")
            Field("Title:", p.title)
            Field("Currently:", p.currently)
            Field("Looks and manner:", p.about)
            Field("Your Total RP 3 note:", p.notes and ns.ClipWords(p.notes, 200) or nil)
        end
    end
    return n > 0 and lines or nil
end)

-- ---------------------------------------------------------
-- When to read again
-- ---------------------------------------------------------
local pending = false
local function Soon()
    if pending then return end
    pending = true
    Later(3, function()
        pending = false
        ns.RefreshRpProfiles()
    end)
end
ns.Listen("companionAdded", Soon)
ns.Listen("metChanged", Soon)
ns.Listen("setting", function(key, v)
    if key ~= "readRpProfiles" then return end
    if v == false then
        -- off: nothing more is read, and the copies we kept are let go
        RetoldDB.rpProfiles = {}
        -- (and the short lines each recording kept, as the privacy text says)
        local runs = 0
        for _, adv in ipairs(RetoldDB.adventures or {}) do
            if type(adv) == "table" and adv.rpLines then adv.rpLines = nil runs = runs + 1 end
        end
        local live = ns.GetActiveAdventure and ns.GetActiveAdventure()
        if type(live) == "table" and live.rpLines then live.rpLines = nil runs = runs + 1 end
        ns.Debug("profiles", "Read RP profiles turned off: the kept copies were deleted (and the lines of " .. runs .. " recordings)")
        ns.Notify("rpProfilesChanged")
    else
        Soon()
    end
end)
ns.On("PLAYER_LOGIN", function()
    Later(20, function() ns.RefreshRpProfiles() end)
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(300, function() pcall(ns.RefreshRpProfiles) end)
    end
end)
