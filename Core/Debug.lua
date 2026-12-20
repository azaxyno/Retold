local ADDON_NAME, ns = ...

-- =========================================================
-- Debug log (0.4.0)
-- A ring buffer of about 300 lines in RetoldDB.debugLog. It holds Retold's
-- own Lua errors, blocked-action events and lifecycle events (load,
-- recording start / pause / end, imports). It never stores chat text.
-- "/rp debug" shows it with version, client and settings for bug reports.
-- 0.8.0: the self-check at the end of this file adds what the addon's
-- own windows, menus and animations really did.
-- =========================================================
local MAX_LINES = 300
local MAX_SESSIONS = 5  -- 0.8.0: self-check tallies kept (one per login)
local MAX_ERRORS = 20  -- 0.6.3: Retold's own errors kept in the saved file
local MAX_CHECKS = 10  -- 0.6.3: client checks kept (one per login)
local pending = {}   -- lines logged before SavedVariables are loaded
local pendingErrors = {}
local ready = false
-- 0.8.0: this session's self-check tally (see the end of this file)
local session = { anims = {}, ui = {}, errors = 0, blocked = 0 }

local function Stamp()
    return (date and date("%Y-%m-%d %H:%M:%S")) or tostring(time and time() or "")
end

-- 1.0: a test build (a version with a letter, "1.0.0a") keeps a much
-- longer log, so one whole play session fits for the checks after it
-- after it; a release keeps MAX_LINES
function ns.IsTestBuild()
    return tostring(ns.VERSION or ""):match("^%d+%.%d+%.%d+%a") ~= nil
end
local TEST_LINES = 4000
local function MaxLines() return ns.IsTestBuild() and TEST_LINES or MAX_LINES end

local function Push(line)
    local most = MaxLines()
    if ready and RetoldDB then
        RetoldDB.debugLog = type(RetoldDB.debugLog) == "table" and RetoldDB.debugLog or {}
        local log = RetoldDB.debugLog
        table.insert(log, line)
        while #log > most do table.remove(log, 1) end
    else
        table.insert(pending, line)
        while #pending > most do table.remove(pending, 1) end
    end
end

-- 0.6.3: errors are also kept on their own (last 20, repeats counted),
-- with the addon version and client build, so a bug report needs no
-- second try: "/rp debug" or the saved file already holds them.
-- Options > Privacy > Keep error reports turns this off.
local function KeepError(e)
    if not (ready and RetoldDB) then
        if #pendingErrors < MAX_ERRORS then table.insert(pendingErrors, e) end
        return
    end
    if not ns.Get("keepErrors") then return end
    RetoldDB.errors = type(RetoldDB.errors) == "table" and RetoldDB.errors or {}
    local list = RetoldDB.errors
    for _, old in ipairs(list) do
        if old.msg == e.msg and old.v == e.v then
            old.n = (old.n or 1) + 1
            old.at = e.at
            return
        end
    end
    table.insert(list, e)
    while #list > MAX_ERRORS do table.remove(list, 1) end
end

-- kind: "info", "run", "error", "blocked", "copy", "verbose"
-- 0.6.1: the log is always on. "verbose" lines are kept only while
-- "/rp debug verbose" is on for this session (ns.debugVerbose).
function ns.Debug(kind, msg)
    if kind == "verbose" and not ns.debugVerbose then return end
    local text = tostring(msg or ""):gsub("[\r\n]+", " / ")
    if #text > 400 then text = text:sub(1, 400) .. "..." end
    Push(string.format("[%s] %s: %s", Stamp(), kind or "info", text))
    if kind == "error" or kind == "blocked" then
        if kind == "error" then session.errors = session.errors + 1 else session.blocked = session.blocked + 1 end
        -- 0.8.1 part 9: the session report names each error with its file
        -- and line (the first 10 different ones)
        session.errList = session.errList or {}
        local short = text:gsub("Interface[\\/]AddOns[\\/]Retold[\\/]", ""):sub(1, 200)
        local known = false
        for _, e in ipairs(session.errList) do if e == short then known = true break end end
        if not known and #session.errList < 10 then table.insert(session.errList, short) end
        KeepError({ at = Stamp(), v = tostring(ns.VERSION or "?"), build = ns.ClientBuild and ns.ClientBuild() or nil,
            kind = kind, msg = text:sub(1, 300), stack = ns.lastErrorStack, n = 1 })
        ns.lastErrorStack = nil
    end
end

-- 0.7.0 animation check (promised animations did not play): every
-- watched AnimationGroup logs how long it really ran. One that "finishes"
-- in about 0 seconds never played. Seen in /rp debug. 0.8.0: each run is
-- also counted in the session's self-check, and one that is stopped
-- before its end (a looping one, or a page turned mid-animation) counts
-- as cut instead of vanishing.
function ns.WatchAnim(ag, name)
    if not ag or not ag.HookScript then return end
    pcall(ag.HookScript, ag, "OnPlay", function(self) self.rpcPlayAt = GetTime() end)
    pcall(ag.HookScript, ag, "OnFinished", function(self) ns.AnimDone(self, name) end)
    pcall(ag.HookScript, ag, "OnStop", function(self) ns.AnimDone(self, name, true) end)
    ag.rpcAnimName = name
end

function ns.AnimDone(ag, name, cut)
    local at = ag and ag.rpcPlayAt
    if not at then return end
    ag.rpcPlayAt = nil
    local took = GetTime() - at
    name = tostring(name or ag.rpcAnimName or "?")
    local played = took >= 0.03
    local a = session.anims[name]
    if not a then a = { n = 0, bad = 0, cut = 0 } session.anims[name] = a end
    a.n = a.n + 1
    if cut then
        a.cut = a.cut + 1
    elseif not played then
        a.bad = a.bad + 1
    else
        local t = math.floor(took * 100 + 0.5) / 100
        a.min = math.min(a.min or t, t)
        a.max = math.max(a.max or t, t)
    end
    if cut then
        ns.Debug("anim", string.format("%s stopped after %.2fs", name, took))
    else
        ns.Debug("anim", string.format("%s ran %.2fs%s", name, took, played and "" or " (did not play)"))
    end
    return took
end

-- A looping animation never finishes by itself, so its first full loop is
-- what says it really plays (the room's fire, candles and weather). It is
-- counted once per start, with the time that loop took.
function ns.WatchLoop(ag, name)
    if not ag or not ag.HookScript then return end
    ag.rpcAnimName = name
    pcall(ag.HookScript, ag, "OnPlay", function(self) self.rpcLoopAt = GetTime() end)
    pcall(ag.HookScript, ag, "OnLoop", function(self)
        local at = self.rpcLoopAt
        if not at then return end
        self.rpcLoopAt = nil
        local took = GetTime() - at
        local a = session.anims[name]
        if not a then a = { n = 0, bad = 0, cut = 0 } session.anims[name] = a end
        a.n = a.n + 1
        if took < 0.03 then
            a.bad = a.bad + 1
        else
            local t = math.floor(took * 100 + 0.5) / 100
            a.min = math.min(a.min or t, t)
            a.max = math.max(a.max or t, t)
        end
        if a.n == 1 then
            ns.Debug("anim", string.format("%s loops (first loop %.2fs%s)", name, took, took >= 0.03 and "" or ", did not play"))
        end
    end)
end

-- 0.8.0: every window and menu of the addon says when it shows and hides
-- (the file that creates it calls this once), so a menu that never
-- closed or a window that never opened is in the log. The hooks are set
-- at login, or a moment after a window made later, so the window's own
-- OnShow and OnHide handlers are already in place under them.
local watchQueue = {}
local function HookFrame(frame, name)
    local function Seen(what)
        local u = session.ui[name]
        if not u then u = { shown = 0, hidden = 0 } session.ui[name] = u end
        u[what] = u[what] + 1
        ns.Debug("ui", name .. " " .. what)
    end
    pcall(frame.HookScript, frame, "OnShow", function() Seen("shown") end)
    pcall(frame.HookScript, frame, "OnHide", function() Seen("hidden") end)
    if frame.IsVisible and frame:IsVisible() then Seen("shown") end
end
ns.watchNames = ns.watchNames or {}
function ns.WatchFrame(frame, name)
    if not frame or not frame.HookScript or frame.rpcWatch then return frame end
    frame.rpcWatch = name
    if name ~= nil then ns.watchNames[tostring(name)] = true end
    if not ready then
        table.insert(watchQueue, { frame, name })
    elseif C_Timer and C_Timer.After then
        C_Timer.After(0, function() HookFrame(frame, name) end)
    else
        HookFrame(frame, name)
    end
    return frame
end

-- (1.4 polish) TAB TIMINGS. A rail tab opens a window: PF.Begin(tag), the
-- slow helpers add their time to it (PF.Time / PF.Add, with how many of
-- their calls a cache answered), PF.Mark("click") after the click's own
-- work and PF.Finish() on the next frame. The line reads
-- "perf: library 84.1 ms in the click, 120.3 ms to the next frame |
-- FitTitle 40x (32 cached) 12.0 ms, ...", in the debug log; the self-check
-- keeps each tab's slowest line ("perf library") and the last few short
-- ones ("perf tabs"). With no debugprofilestop nothing is timed.
ns.perf = ns.perf or {}
local PF = ns.perf
function PF.Clock()
    local fn = debugprofilestop
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn)
    return ok and tonumber(v) or nil
end
function PF.Begin(tag)
    local t0 = PF.Clock()
    if not t0 then PF.cur = nil return end
    PF.cur = { tag = tostring(tag), t0 = t0, parts = {}, order = {} }
end
function PF.Add(name, ms, cached)
    local c = PF.cur
    if not c then return end
    local p = c.parts[name]
    if not p then p = { n = 0, ms = 0, hit = 0 } c.parts[name] = p c.order[#c.order + 1] = name end
    p.n = p.n + 1
    p.ms = p.ms + (tonumber(ms) or 0)
    if cached then p.hit = p.hit + 1 end
end
local function Pack(...) return { n = select("#", ...), ... } end
function PF.Time(name, fn, ...)
    if not PF.cur then return fn(...) end
    local t = PF.Clock()
    local r = Pack(fn(...))
    PF.Add(name, (PF.Clock() or t) - t)
    return unpack(r, 1, r.n)
end
function PF.Mark(stage)
    local c = PF.cur
    if not c then return end
    c[stage] = (PF.Clock() or c.t0) - c.t0
end
function PF.Finish()
    local c = PF.cur
    if not c then return nil end
    PF.cur = nil
    local total = (PF.Clock() or c.t0) - c.t0
    local parts = {}
    table.sort(c.order, function(a, b) return c.parts[a].ms > c.parts[b].ms end)
    for _, name in ipairs(c.order) do
        local p = c.parts[name]
        parts[#parts + 1] = string.format("%s %dx%s %.1f ms%s", name, p.n, p.hit > 0 and (" (" .. p.hit .. " cached)") or "", p.ms,
            p.texts and (" (" .. tostring(p.texts) .. ")") or "")
    end
    local line = string.format("perf: %s %.1f ms in the click, %.1f ms to the next frame | %s", c.tag, tonumber(c.click) or total,
        total, #parts > 0 and table.concat(parts, ", ") or "no slow helper ran")
    ns.Debug("perf", line)
    PF.worst = PF.worst or {}
    if not PF.worst[c.tag] or total > PF.worst[c.tag] then
        PF.worst[c.tag] = total
        ns.SelfCheckNote("perf " .. c.tag, line)
    end
    ns.SelfCheckSeen("perf tabs", string.format("%s %.0f/%.0f ms", c.tag, tonumber(c.click) or total, total))
    PF.last = line
    return line
end

-- 0.8.1: a finding of this login for the self-check (the UI probes of
-- UI_Probes.lua: which of the game's frames, sounds and functions this
-- client has). Kept with the session, so the saved file says it.
function ns.SelfCheckNote(key, value)
    if type(key) ~= "string" then return end
    session.found = session.found or {}
    session.found[key] = value
end

-- 0.8.1 part 9: something the session met, kept once each (the room's
-- light and weather, the book fonts, how each figure was framed, places
-- with no icon), so the report at logout lists them even after the
-- 300-line log has moved past them
function ns.SelfCheckSeen(key, value)
    if type(key) ~= "string" or value == nil then return end
    session.seen = session.seen or {}
    local list = session.seen[key]
    if not list then list = {} session.seen[key] = list end
    value = tostring(value):sub(1, 80)
    for _, v in ipairs(list) do if v == value then return end end
    if #list < 12 then table.insert(list, value) end
end

-- 0.8.2: content the addon does not know yet (a new dungeon, zone, boss,
-- race, class or emblem Forever adds). The caller shows its one generic
-- placeholder; this says so once a session: "no dungeon map: Name" in the
-- debug log and the session report, so the next version can add it.
do
    local told = {}
    function ns.Unknown(kind, name)
        if type(kind) ~= "string" then return end
        name = tostring(name == nil and "?" or name)
        local key = kind .. "\0" .. name
        if told[key] then return end
        told[key] = true
        ns.Debug("info", "no " .. kind .. ": " .. name .. " (a placeholder shows)")
        ns.SelfCheckSeen("no " .. kind, name)
    end
end

-- Called once RetoldDB is loaded (PLAYER_LOGIN): pending lines join the saved log
function ns.DebugReady()
    if ready then return end
    ready = true
    -- 0.6.6: after an update, errors saved by older versions are dropped
    -- (they are fixed or no longer apply), so a bug report shows only
    -- what still happens on this version
    if RetoldDB and type(RetoldDB.errors) == "table" then
        local cur, keep = tostring(ns.VERSION or "?"), {}
        for _, e in ipairs(RetoldDB.errors) do
            if type(e) == "table" and e.v == cur then keep[#keep + 1] = e end
        end
        RetoldDB.errors = keep
    end
    for _, line in ipairs(pending) do Push(line) end
    pending = {}
    for _, e in ipairs(pendingErrors) do KeepError(e) end
    pendingErrors = {}
    for _, w in ipairs(watchQueue) do HookFrame(w[1], w[2]) end
    watchQueue = {}
    -- 0.8.0: this session's self-check joins the saved file (the last few
    -- logins are kept; Keep error reports off = nothing is kept)
    session.at, session.v, session.build = Stamp(), tostring(ns.VERSION or "?"), ns.ClientBuild and ns.ClientBuild() or nil
    -- (1.0: the file's size is measured at logout, when it is written;
    -- walking a big file at login was most of the login's time)
    if RetoldDB and ns.Get("keepErrors") then
        RetoldDB.selfCheck = type(RetoldDB.selfCheck) == "table" and RetoldDB.selfCheck or {}
        local list = RetoldDB.selfCheck
        table.insert(list, session)
        while #list > MAX_SESSIONS do table.remove(list, 1) end
    end
end

-- 0.6.3: what this client offers Retold, saved once per login (last
-- 10), so a bug report shows which game functions were missing
local CHECKS = {
    { "Addon messages", function() return C_ChatInfo and C_ChatInfo.SendAddonMessage end },
    { "Options > AddOns", function() return Settings and Settings.RegisterCanvasLayoutCategory end },
    { "Character model", function() return CreateFrame and pcall(CreateFrame, "DressUpModel") end },
    { "Timers", function() return C_Timer and C_Timer.After end },
    { "Quest log", function() return C_QuestLog and C_QuestLog.GetQuestObjectives end },
    { "Item links", function() return GetInventoryItemLink end },
    { "Screenshots", function() return Screenshot end },
    { "Keyboard listener", function() return CreateFrame and pcall(function() return CreateFrame("Frame").SetPropagateKeyboardInput end) end },
    { "Secret values", function() return issecretvalue or canaccessvalue end },
    { "Right-click menu", function() return Menu and Menu.ModifyMenu end },
}
function ns.RunClientCheck()
    local missing = {}
    for _, c in ipairs(CHECKS) do
        local ok, has = pcall(c[2])
        if not ok or not has then table.insert(missing, c[1]) end
    end
    if not RetoldDB or not ns.Get("keepErrors") then return missing end
    RetoldDB.clientChecks = type(RetoldDB.clientChecks) == "table" and RetoldDB.clientChecks or {}
    local list = RetoldDB.clientChecks
    table.insert(list, { at = Stamp(), v = tostring(ns.VERSION or "?"), build = ns.ClientBuild and ns.ClientBuild() or nil,
        missing = #missing > 0 and table.concat(missing, ", ") or "none" })
    while #list > MAX_CHECKS do table.remove(list, 1) end
    return missing
end

-- Forget the saved errors and checks (/rp debug clear)
function ns.ClearDebugData()
    if not RetoldDB then return end
    RetoldDB.debugLog = {}
    RetoldDB.errors = {}
    RetoldDB.clientChecks = {}
    session.anims, session.ui, session.errors, session.blocked = {}, {}, 0, 0
    session.seen, session.errList, session.redErrors = nil, nil, nil
    RetoldDB.selfCheck = ns.Get("keepErrors") and { session } or {}
end

-- Lua errors: chain onto the current handler and only record ours.
-- The previous handler always runs, so BugSack and the default popup still work.
do
    local prev = geterrorhandler and geterrorhandler()
    if seterrorhandler and type(prev) == "function" then
        local ok = pcall(seterrorhandler, function(msg, ...)
            local text = tostring(msg or "")
            if text:find("Retold", 1, true) then
                -- (1.4.0: an error while the files still load means part of
                -- the addon is missing; SavedData.lua then leaves the saved
                -- file as it is for this session)
                if not ns.LOAD_COMPLETE and ns.NoteLoadError then pcall(ns.NoteLoadError, text) end
                if debugstack then
                    local ok2, st = pcall(debugstack, 3, 6, 0)
                    if ok2 and type(st) == "string" then ns.lastErrorStack = st:gsub("Interface[\\/]AddOns[\\/]", ""):sub(1, 400) end
                end
                pcall(ns.Debug, "error", text)
            end
            return prev(msg, ...)
        end)
        if not ok then ns.Debug("info", "could not hook the error handler") end
    end
end

-- 0.8.0: a red error ("You're doing that too fast") that shows right after
-- one of our own calls to the server (party gear inspect, the version
-- notice, a shared book) goes to the debug log, so it can be fixed
local lastCall, lastCallAt
function ns.NoteServerCall(what)
    lastCall, lastCallAt = what, GetTime and GetTime() or 0
end
ns.On("UI_ERROR_MESSAGE", function(_, _, msg)
    if not lastCallAt or not GetTime or (GetTime() - lastCallAt) > 1 then return end
    lastCallAt = nil
    ns.Debug("info", "red error right after our " .. tostring(lastCall) .. ": " .. tostring(ns.SafeStr and ns.SafeStr(msg) or "?"))
    session.redErrors = (session.redErrors or 0) + 1
end)

-- 0.8.0: about how big the saved file is (kilobytes), counted once a
-- login. Strings, keys and a little for each entry, like the file itself.
function ns.SavedSizeKB(t)
    local seen, total = {}, 0
    local function Walk(v, depth)
        local tv = type(v)
        if tv == "string" then total = total + #v + 4
        elseif tv == "table" then
            if seen[v] or depth > 30 then return end
            seen[v] = true
            total = total + 4
            for k, x in pairs(v) do
                Walk(k, depth + 1)
                Walk(x, depth + 1)
                total = total + depth + 4
            end
        else total = total + 6 end
    end
    Walk(t or RetoldDB, 0)
    return math.floor(total / 1024 + 0.5)
end

ns.On("PLAYER_LOGOUT", function()
    local okSize, kb = pcall(ns.SavedSizeKB)
    if okSize then session.saveKB = kb end
    -- 1.4: always said, so a 0 proves the count was kept (ns.SafeRows, Core.lua)
    if ns.HiddenListsSkipped then ns.SelfCheckNote("hidden aura lists skipped", ns.HiddenListsSkipped()) end
end)

-- Blocked actions that name Retold
ns.On({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }, function(event, addon, func)
    if tostring(addon or "") == ADDON_NAME then
        ns.Debug("blocked", event .. " " .. tostring(func or "?"))
    end
end)

-- =========================================================
-- Self-check (0.8.0): what the tests outside the game can't see. Each
-- watched animation (ns.WatchAnim) and each window or menu (ns.WatchFrame)
-- is counted for this session, with the session's errors and blocked
-- actions. The tally is kept with the debug log in the saved file (the
-- last 5 logins), on this PC only, and "/rp debug" shows it.
-- =========================================================
-- The lines of one session's tally; the first is the summary. An
-- animation marked DID NOT PLAY finished in about 0 seconds.
-- (noProbes: without the probes' lines, which are the same at every
-- login of a client and are logged once at login)
function ns.SelfCheckLines(sess, noProbes)
    sess = type(sess) == "table" and sess or session
    local out, names = {}, {}
    local anims = type(sess.anims) == "table" and sess.anims or {}
    for name in pairs(anims) do names[#names + 1] = name end
    table.sort(names)
    local played, bad = 0, 0
    for _, name in ipairs(names) do
        local a = anims[name]
        played, bad = played + (a.n or 0), bad + (a.bad or 0)
        local line = string.format("  anim %s: %dx", name, a.n or 0)
        if a.min then line = line .. string.format(", %.2f to %.2fs", a.min, a.max or a.min) end
        if (a.cut or 0) > 0 then line = line .. ", " .. a.cut .. " stopped early" end
        if (a.bad or 0) > 0 then line = line .. ", " .. a.bad .. " DID NOT PLAY" end
        out[#out + 1] = line
    end
    local ui = type(sess.ui) == "table" and sess.ui or {}
    names = {}
    for name in pairs(ui) do names[#names + 1] = name end
    table.sort(names)
    local shown = 0
    for _, name in ipairs(names) do
        local u = ui[name]
        shown = shown + (u.shown or 0)
        out[#out + 1] = string.format("  %s: shown %d, hidden %d", name, u.shown or 0, u.hidden or 0)
    end
    -- 0.8.1: what the probes found (UI_Probes.lua)
    local found = type(sess.found) == "table" and type(sess.found.probes) == "table" and sess.found.probes or nil
    if found and not noProbes then
        local keys = {}
        for k in pairs(found) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do out[#out + 1] = "  found " .. k .. ": " .. tostring(found[k]) end
    end
    -- 0.8.1 part 4: every other finding of the session, by its name (how
    -- the turning page was drawn, whether a moved corner held)
    if type(sess.found) == "table" then
        local keys = {}
        for k, v in pairs(sess.found) do
            if k ~= "probes" and type(v) ~= "table" then keys[#keys + 1] = k end
        end
        table.sort(keys)
        for _, k in ipairs(keys) do out[#out + 1] = "  found " .. k .. ": " .. tostring(sess.found[k]) end
    end
    -- 0.8.1 part 9: what the session met, and its errors by file and line
    if type(sess.seen) == "table" then
        local keys = {}
        for k in pairs(sess.seen) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do
            if type(sess.seen[k]) == "table" then out[#out + 1] = "  seen " .. k .. ": " .. table.concat(sess.seen[k], ", ") end
        end
    end
    for _, e in ipairs(type(sess.errList) == "table" and sess.errList or {}) do out[#out + 1] = "  error " .. tostring(e) end
    table.insert(out, 1, string.format("Self-check (%s, v%s): %d animations (%d did not play), %d windows and menus shown, %d errors, %d blocked",
        tostring(sess.at or "this session"), tostring(sess.v or ns.VERSION or "?"), played, bad, shown,
        sess.errors or 0, sess.blocked or 0) .. (sess.saveKB and string.format(", save file about %d KB", sess.saveKB) or "")
        .. ((sess.redErrors or 0) > 0 and string.format(", %d red errors after our calls", sess.redErrors) or ""))
    return out
end

-- 0.8.1 part 9: the session report at logout. The saved log ends with
-- the whole self-check of this session (each window, menu and page that
-- showed, each animation that played, the page-turn way, the light and
-- weather, the fonts, the probes, the figures, places with no icon and
-- every error with its file and line), so one play session and a logout
-- tell all. Nothing to switch on.
function ns.WriteSessionReport()
    session.endAt = Stamp()
    local lines = ns.SelfCheckLines(nil, true)
    -- Keep error reports off: no self-check is kept, so only its first
    -- line (the counts) ends the log, as before 0.8.1
    if RetoldDB and not ns.Get("keepErrors") then
        ns.Debug("info", lines[1])
        return 1
    end
    ns.Debug("report", "session report, " .. #lines .. " lines")
    for _, line in ipairs(lines) do ns.Debug("report", (line:gsub("^%s+", ""))) end
    return #lines
end
ns.On("PLAYER_LOGOUT", function() pcall(ns.WriteSessionReport) end)

-- The text "/rp debug" shows
function ns.BuildDebugReport()
    local out = {}
    local function add(s) table.insert(out, s) end
    add("Retold debug report")
    add("Version: " .. tostring(ns.VERSION or "?"))
    if GetBuildInfo then
        local ok, ver, build, bdate, iface = pcall(GetBuildInfo)
        if ok then add(string.format("Client: %s (build %s, %s), interface %s", tostring(ver), tostring(build), tostring(bdate), tostring(iface))) end
    end
    if GetLocale then add("Locale: " .. tostring(GetLocale())) end
    local db = RetoldDB or {}
    local set = {}
    for _, d in ipairs(ns.SETTINGS) do table.insert(set, d.key .. " " .. tostring(ns.Get(d.key))) end
    add("Settings: " .. table.concat(set, ", ") .. ", verbose " .. tostring(ns.debugVerbose and true or false))
    local off = {}
    for _, g in ipairs(ns.LOG_GROUPS) do
        if not (db.logGroups or {})[g.key] then table.insert(off, g.key) end
    end
    add("Full Log groups off: " .. (#off > 0 and table.concat(off, ", ") or "none"))
    local run = ns.GetActiveAdventure()
    add(string.format("Saved runs: %d | Live run: %s | Companions: %d",
        #(db.adventures or {}), run and ((run.paused and "paused" or "recording") .. " (" .. (run.kind or "?") .. ")") or "none",
        (function() local n = 0 for _ in pairs(db.players or {}) do n = n + 1 end return n end)()))
    -- 0.5.0: what Forever actually hands us for names (Companions 2.0 check)
    local st = ns.state or {}
    local tName, tFull, tPvp = "-", "-", "-"
    if UnitExists and UnitExists("target") then
        tName = ns.SafeStr(UnitName and UnitName("target")) or "?"
        tFull = ns.SafeStr(ns.GetUnitFullName("target")) or "?"
        tPvp = ns.SafeStr(UnitPVPName and UnitPVPName("target")) or "?"
    end
    add(string.format("Names: last chat author raw [%s] | target UnitName [%s], full [%s], PVP name [%s]",
        tostring(st.lastRawAuthor or "-"), tostring(tName), tostring(tFull), tostring(tPvp)))
    -- 0.6.3: errors kept across sessions, and the last client checks
    local errs = type(db.errors) == "table" and db.errors or {}
    add("")
    add(string.format("Saved errors (%d, newest last):", #errs))
    if #errs == 0 then add("(none)") end
    for _, e in ipairs(errs) do
        add(string.format("[%s] v%s, client %s, %dx: %s", tostring(e.at), tostring(e.v), tostring(e.build or "?"), e.n or 1, tostring(e.msg)))
        if e.stack then add("    " .. tostring(e.stack):gsub("\n", "\n    ")) end
    end
    local checks = type(db.clientChecks) == "table" and db.clientChecks or {}
    local last = checks[#checks]
    if last then add(string.format("Client check (%s, v%s, client %s): missing %s", tostring(last.at), tostring(last.v), tostring(last.build or "?"), tostring(last.missing))) end
    -- 0.8.0: the self-check of this session, and of the login before it
    add("")
    for _, line in ipairs(ns.SelfCheckLines()) do add(line) end
    local kept = type(db.selfCheck) == "table" and db.selfCheck or {}
    local before = kept[#kept] == session and kept[#kept - 1] or kept[#kept]
    if type(before) == "table" and before ~= session then
        for _, line in ipairs(ns.SelfCheckLines(before)) do add(line) end
    end
    add("")
    add("Log (oldest first):")
    local log = (ready and db.debugLog) or pending
    if type(log) ~= "table" or #log == 0 then
        add("(empty)")
    else
        for _, line in ipairs(log) do add(line) end
    end
    return table.concat(out, "\n")
end

ns.Debug("info", "files loaded")
