local ADDON_NAME, ns = ...

-- =========================================================
-- Notes (0.8.3; Archie the messenger until 0.8.2): the data side of every
-- question and notice the addon starts by itself (start recording a
-- dungeon, welcome back, a story offered by a friend, a newer version,
-- met again, the run notices). Confirmations the player started
-- themselves (delete, end, replace) keep the plain box.
--
-- A file that asks or tells something registers its kind once:
-- (1.0.1: `switch` = a setting that, when false, keeps the kind quiet:
-- a notice is not shown, a question is let go unseen, as if not asked)
--   ns.RegisterMessage(kind, { head = "A dungeon", exempt = true,
--       dontAsk = { label = "Don't ask about dungeons", key = "instanceRecord",
--                   value = "OFF", word = "dungeon questions",
--                   where = "Options > Recording > Dungeons" } })
-- and then asks or tells through
--   ns.Ask{ kind, say = "the note's line",
--           buttons = { { label, fn, notNow = true }, ... },
--           stay = true (no timer: waits for an answer),
--           still = function() return true end (asked again just before it
--           shows: false lets it go unseen, see "drop" below),
--           dropped = function() ... end (runs instead of the notNow button
--           when the question is never shown) }
--   ns.Tell{ kind, say, buttons, secs, fallback = function() ... end }
-- ns.Ask sends ns.Notify("ask", m) and ns.Tell ns.Notify("tell", m);
-- UI/UI_Note.lua shows them as a small note above the chat. A question
-- always has a real no: a button marked notNow, and a timer or a note
-- that is never shown counts as that no, never as yes.
-- The UI answers through ns.MessageAnswer(m, i or "timeout") and
-- ns.MessageDontAsk(m). Nothing here is saved, except the note's spot on
-- the screen (ns.SaveNoteSpot).
-- =========================================================
local KINDS = {}
ns.MESSAGE_KINDS = KINDS

-- "Not now" (or a timer that ran out) in a row, per kind, this session.
-- After STOP_AFTER of them the note asks once whether to stop asking.
local STOP_AFTER = 3
local streak = {}

function ns.RegisterMessage(kind, def)
    if type(kind) ~= "string" or type(def) ~= "table" then return end
    KINDS[kind] = def
end

local function Def(m)
    m.def = m.def or KINDS[m.kind] or {}
    return m.def
end

local function Run(fn, what)
    if type(fn) ~= "function" then return end
    local ok, err = pcall(fn)
    if not ok then ns.Debug("error", "note " .. tostring(what) .. ": " .. tostring(err)) end
end

-- The kind's own switch is off (Options > Notifications)
local function Quiet(m)
    local key = m.def and m.def.switch
    return key ~= nil and ns.Get(key) == false
end
ns.MessageQuiet = function(kind) return Quiet({ def = KINDS[kind] }) end

-- A question (true when it was sent to the note)
function ns.Ask(m)
    if type(m) ~= "table" then return false end
    Def(m)
    if Quiet(m) then
        ns.Debug("note", "quiet: " .. tostring(m.kind))
        m.ask = true
        ns.MessageAnswer(m, "drop")
        return false
    end
    m.ask = true
    m.buttons = m.buttons or {}
    ns.Debug("note", "asks: " .. tostring(m.kind))
    ns.Notify("ask", m)
    return true
end

-- A notice
function ns.Tell(m)
    if type(m) ~= "table" then return false end
    Def(m)
    if Quiet(m) then ns.Debug("note", "quiet: " .. tostring(m.kind)) return false end
    m.ask = false
    ns.Debug("note", "tells: " .. tostring(m.kind))
    ns.Notify("tell", m)
    return true
end

local function NotNow(m)
    local n = (streak[m.kind] or 0) + 1
    streak[m.kind] = n
    local d = m.def and m.def.dontAsk
    if n < STOP_AFTER or not d then return end
    streak[m.kind] = 0
    ns.Ask({ kind = "stopAsking", say = "Stop asking about " .. tostring(d.word or m.kind) .. "?",
        buttons = {
            { label = "Yes, stop", fn = function() ns.MessageDontAsk(m) end },
            { label = "Keep asking", notNow = true },
        } })
end

-- The player's answer: button i, or "timeout" (counts as the button
-- marked notNow, or as nothing for a notice), or "drop" (never shown:
-- m.dropped runs if it has one, else the notNow button, but it is no
-- "Not now" of the player's), or "unseen" (let go unread: a notice runs
-- its fallback, a question is a "drop")
function ns.MessageAnswer(m, i)
    if type(m) ~= "table" or m.answered then return end
    m.answered = true
    -- "unseen": the note had to let it go before the player read it (a long
    -- fight, too many waiting). A notice then says itself the plain way
    -- (its fallback: the chat line, the banner); else it is a "drop".
    if i == "unseen" then
        if not m.ask and type(m.fallback) == "function" then
            ns.Debug("note", tostring(m.kind) .. ": unseen, said the plain way")
            Run(m.fallback, (m.kind or "?") .. " fallback")
            return
        end
        i = "drop"
    end
    if i == "drop" and type(m.dropped) == "function" then
        ns.Debug("note", tostring(m.kind) .. ": dropped")
        Run(m.dropped, m.kind)
        return
    end
    local b
    if i == "timeout" or i == "drop" then
        for _, x in ipairs(m.buttons or {}) do if x.notNow then b = x end end
    else
        b = m.buttons and m.buttons[i]
    end
    ns.Debug("note", tostring(m.kind) .. ": " .. (b and tostring(b.label) or tostring(i)))
    if b then Run(b.fn, m.kind) end
    if not m.ask or m.kind == "stopAsking" then return end
    if i == "drop" then return end
    if i == "timeout" or (b and b.notNow) then Def(m) NotNow(m) else streak[m.kind] = 0 end
end

-- "Don't ask about ...": the question is put away as "Not now" and the
-- kind's Options switch is flipped; a note says once where to undo it.
function ns.MessageDontAsk(m)
    if type(m) ~= "table" then return false end
    local d = Def(m).dontAsk
    if not d then return false end
    if not m.answered then
        m.answered = true
        for _, x in ipairs(m.buttons or {}) do if x.notNow then Run(x.fn, m.kind) end end
    end
    streak[m.kind] = 0
    ns.Set(d.key, d.value)
    ns.Debug("note", tostring(m.kind) .. ": don't ask (" .. tostring(d.key) .. ")")
    ns.Tell({ kind = "undo", say = "All right, no more " .. tostring(d.word or "of those") .. ". " ..
        tostring(d.where or "Options") .. " turns it back on.", secs = 8 })
    return true
end

-- A question that no longer stands (what it asked about ran out): no
-- button runs, and the note lets it go if it waits or is showing
function ns.MessageWithdraw(m)
    if type(m) ~= "table" or m.answered then return false end
    m.answered = true
    ns.Debug("note", tostring(m.kind) .. ": withdrawn")
    return true
end

-- How many "Not now" in a row (the tests read it)
function ns.MessageStreak(kind) return streak[kind] or 0 end

-- The note's own kinds
ns.RegisterMessage("stopAsking", { head = "A question", exempt = true })
ns.RegisterMessage("undo", { head = "Noted" })
ns.RegisterMessage("sample", { head = "A note" })

-- Something the addon suggests once, ever (kept in RetoldDB.suggested
-- by key). Left for a later part: the "Detailed combat log" switch is
-- offered this way, ns.SuggestOnce("combatLog", { kind = "combatLog", ... })
-- after registering its kind. False when it was asked before.
function ns.SuggestOnce(key, m)
    if type(key) ~= "string" or type(m) ~= "table" or not RetoldDB then return false end
    RetoldDB.suggested = RetoldDB.suggested or {}
    if RetoldDB.suggested[key] then return false end
    RetoldDB.suggested[key] = time and time() or true
    -- (a suggestion the note never showed, its line being full, was not made:
    -- it may come again)
    local dropped = m.dropped
    m.dropped = function()
        if RetoldDB.suggested then RetoldDB.suggested[key] = nil end
        if type(dropped) == "function" then dropped() end
    end
    ns.Ask(m)
    return true
end

-- The note's spot on the screen (dragged by the player), or nil
function ns.NoteSpot()
    local s = RetoldDB and RetoldDB.noteSpot
    if type(s) == "table" and tonumber(s.x) and tonumber(s.y) then return s.x, s.y end
    return nil
end

function ns.SaveNoteSpot(x, y)
    if not RetoldDB then return end
    if x and y then
        RetoldDB.noteSpot = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    else
        RetoldDB.noteSpot = nil
    end
end
