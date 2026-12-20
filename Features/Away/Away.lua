local ADDON_NAME, ns = ...

-- =========================================================
-- READING BY THE FIRE WHILE YOU'RE AWAY (0.8.4)
-- When you have been away (the game's AFK flag) for a while, the study
-- opens by itself and your character reads your latest book by the fire
-- (the scene is UI_Away.lua). Off unless you turn it on (`awayReading`).
--
-- This file decides when: it watches the AFK flag, keeps the list of
-- times it never opens, closes on anything that needs you, and picks the
-- story and the lines that lift from its pages. It reads only your own
-- saved stories. It records nothing and sends nothing.
--
--   ns.AwayOpen(example)   opens now (example: "Test", until a key or a click)
--   ns.AwayClose(why)      closes; never a yes to anything
--   ns.AwayIsOpen()
--   (when it may open: ns.QuietMay("away", trigger) in Core/Quiet.lua;
--   another reason not to: ns.QuietGuard(fn), the context word is "away"
--   and the trigger "example" for the look the player asked for)
--   ns.AwayLines(story)    the story's sentences, in order, for the words in the air
-- Tells: "away" ("open", { story, lines, example }) and ("close", why).
-- =========================================================
local WAIT = 120            -- seconds away before the study opens
local RETRY = 15           -- seconds between tries while something is in the way
local LONGEST = 20 * 60     -- it closes by itself after this
local EXAMPLE_SECS = 5
ns.AWAY_WAIT, ns.AWAY_EXAMPLE_SECS = WAIT, EXAMPLE_SECS

local A = { open = false, away = false, token = 0, turn = 0 }
ns.away = A

local function After(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) end
end

-- ---------------------------------------------------------
-- When it never opens. Each guard returns a word (why not) or nil.
-- ---------------------------------------------------------
-- (1.1.0: the list itself is ns.QuietGuard in Core/Quiet.lua, shared with
-- every feature that shows something by itself; a fight, being dead and
-- a loading screen are there. These are this feature's own.)
local function Mine(fn)
    ns.QuietGuard(function(context, trigger)
        if context == "away" then return fn(trigger == "example") end
    end)
end

Mine(function()
    local _, inside = ns.InstanceKind()
    if inside then return "instance" end
end)
Mine(function()
    if UnitOnTaxi and ns.SafeBool(UnitOnTaxi("player")) then return "flight" end
end)
Mine(function()
    -- waiting for a dungeon group or a battleground
    if GetLFGMode then
        for category = 1, 6 do
            local ok, mode = pcall(GetLFGMode, category)
            if ok and mode ~= nil and not ns.IsSecret(mode) then return "queue" end
        end
    end
    if GetBattlefieldStatus then
        for i = 1, (GetMaxBattlefieldID and GetMaxBattlefieldID() or 3) do
            local ok, status = pcall(GetBattlefieldStatus, i)
            status = ok and ns.SafeStr(status) or nil
            if status == "queued" or status == "confirm" or status == "active" then return "queue" end
        end
    end
end)
Mine(function()
    -- another addon already has a screen for this
    local E = type(ElvUI) == "table" and ElvUI[1]
    if type(E) == "table" and type(E.db) == "table" and type(E.db.general) == "table" and E.db.general.afk then
        return "another away screen"
    end
end)

local function MayOpen(example)
    return ns.QuietMay("away", example and "example" or nil)
end

-- ---------------------------------------------------------
-- The story and its lines
-- ---------------------------------------------------------
local function Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- What keeps a colour in the air (the author, 3 Dec: who is who, softly): the
-- names the book's pages keep coloured (ns.CalmStoryColors: the party in
-- their class colours, their pets, the bosses) and whether a quote is
-- something the world's people said. The words stay plain text; the
-- view tints them (UI_Away.lua).
local function Marks(raw, st)
    if not ns.CalmStoryColors then return nil end
    local ok, calm = pcall(ns.CalmStoryColors, raw, st)
    if not ok or type(calm) ~= "string" then return nil end
    local names, said = {}, {}
    local npcSaid = ns.COLORS and ns.COLORS.npcSaid
    local boss = ns.COLORS and ns.COLORS.boss
    for hex, inner in calm:gmatch("|c%x%x(%x%x%x%x%x%x)(.-)|r") do
        hex = hex:lower()
        local bare = ns.StripColors(inner):gsub("^%s+", ""):gsub("%s+$", "")
        if bare:find('^"') then
            if hex == npcSaid then said[#said + 1] = bare end
        elseif bare ~= "" then
            -- (Forever has no death knights: their red is a foe's crimson)
            if hex == "c41f3b" then hex = boss end
            names[#names + 1] = { text = bare, hex = hex }
        end
    end
    if #names == 0 and #said == 0 then return nil end
    return { names = names, said = said }
end

local function Body(st)
    local text = ns.NormalizeStoryText(st.story or "")
    if ns.StripShotMarkers then text = ns.StripShotMarkers(text) end
    if ns.StripEmblemLines then text = ns.StripEmblemLines(text) end
    -- a level mark shows only its own words, like in the book
    if ns.LevelMarkers then text = ns.LevelMarkers(text) end
    -- (and an item mark, which was read out raw: "[item: Rockslicer = Rockslicer]")
    if ns.StripItemMarks then text = ns.StripItemMarks(text) end
    text = text:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|n", "\n")
    local out = {}
    -- what is not the tale: the title, the built-in writer's label, the
    -- highlight card ("Item of the run: ..."), the header and footer lines
    local skip = {}
    local meta = ns.ParseStoryMeta and ns.ParseStoryMeta(st.story or "") or {}
    for _, t in ipairs({ st.title, meta.title, ns.BookFacts and ns.BookFacts(st).title }) do
        if type(t) == "string" and t ~= "" then skip[Trim(ns.StripColors(t))] = true end
    end
    local words = ns.NarratorWords and ns.NarratorWords()
    local label = words and words.lines and words.lines["label"]
    if label then skip[label] = true end
    for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
        local plain = Trim(ns.StripColors(raw):gsub("||", "|"))
        local chapter = plain:match("^[Cc]hapter%s")
        local head = plain:match("^[Tt]itle:") or plain:match("^[Dd]ate:") or plain:match("^[Cc]over:")
            or plain:match("^[Bb]ack cover:") or plain:match("^%[")
            or plain:match("^%(") or plain:find(" | ", 1, true) or skip[plain]
            or (ns.HighlightLine and ns.HighlightLine(plain))
            or plain:match("^[Pp]arty:") or plain:match("^[Bb]osses:")
        if chapter then
            out[#out + 1] = { text = plain, chapter = true }
        elseif plain ~= "" and not head then
            -- the first name the line colours is who it is about
            out[#out + 1] = { text = plain, who = raw:match("|c%x%x%x%x%x%x%x%x(.-)|r"), marks = Marks(raw, st) }
        end
    end
    return out
end

-- The story read in its own order, a sentence at a time (0.8.4, the author:
-- the words flow across the room like a page). A sentence is never cut
-- inside quote marks, and a line that is only a quote stays whole, with
-- who said it when the line before names them.
local function Sentences(text)
    local out, start, quote = {}, 1, false
    local n = #text
    for i = 1, n do
        local c = text:sub(i, i)
        if c == '"' then
            quote = not quote
            -- "Wait." she said: the quote ends the sentence only before a capital
            if not quote and text:sub(i - 1, i - 1):match("[%.!?]") and text:sub(i + 1, i + 2):match("^%s%u") then
                out[#out + 1] = Trim(text:sub(start, i)); start = i + 1
            end
        elseif not quote and c:match("[%.!?]") and text:sub(i + 1, i + 1):match("%s") then
            out[#out + 1] = Trim(text:sub(start, i)); start = i + 1
        end
    end
    local rest = Trim(text:sub(start))
    if rest ~= "" then out[#out + 1] = rest end
    return out
end

-- the coloured names a sentence holds: { ["Isolde"] = "69ccf0", ... },
-- each word of a name on its own (a sentence often says only the first)
local function NamesIn(text, marks)
    if not (marks and marks.names) then return nil end
    local out, any = {}, false
    for _, m in ipairs(marks.names) do
        if text:find(m.text, 1, true) then
            for word in m.text:gmatch("%S+") do
                local key = word:gsub("[%p]+$", "")
                if #key >= 2 then out[key] = m.hex; any = true end
            end
        else
            local first = m.text:match("^(%S+)%s")
            if first and #first >= 3 and text:find(first, 1, true) then out[first] = m.hex; any = true end
        end
    end
    return any and out or nil
end

-- whether a sentence holds what one of the world's people said
local function NpcSaid(text, marks)
    for _, q in ipairs(marks and marks.said or {}) do
        if text:find(q, 1, true) then return true end
    end
    return nil
end

function ns.AwayLines(st)
    if type(st) ~= "table" then return {} end
    local body = Body(st)
    local list = {}
    -- (the title, when the text carries it as a line of its own)
    local title = Trim(ns.StripColors(tostring(st.title or (ns.BookFacts and ns.BookFacts(st).title) or "")))
    for i, line in ipairs(body) do
        if line.text == title then line = { text = "" } end
        if line.chapter then
            list[#list + 1] = { text = line.text, chapter = true }
            line = { text = "" }
        end
        local whole = line.text:match('^"[^"]+"$')
        local who
        if whole then
            local lead = body[i - 1]
            who = lead and lead.who
            if who and (#who > 40 or who:find('"', 1, true)) then who = nil end
        end
        for _, one in ipairs(whole and { line.text } or Sentences(line.text)) do
            if one ~= "" and #one <= 300 then
                list[#list + 1] = { text = one, who = who, said = one:sub(1, 1) == '"' or nil,
                    names = NamesIn(one, line.marks), npcSaid = NpcSaid(one, line.marks) }
            end
        end
        if #list >= 160 then break end
    end
    return list
end

-- The book read this time: the newest story; each later time in the same
-- session the next one, so it is not always the same book
-- The next book after this one: the next older, and after the oldest the
-- newest again, so the stories go round while you are away
function ns.AwayNextStory(st)
    local list = ns.GetStories and ns.GetStories() or {}
    if #list == 0 then return st end
    for i, s in ipairs(list) do
        if s == st then return list[i % #list + 1] end
    end
    return list[1]
end

local function Story(example)
    local list = ns.GetStories and ns.GetStories() or {}
    if #list == 0 then
        if example and ns.BuildExampleStory then
            local ok, st = pcall(ns.BuildExampleStory)
            if ok and type(st) == "table" then return st end
        end
        return nil
    end
    if example then return list[1] end
    A.turn = A.turn + 1
    return list[(A.turn - 1) % #list + 1]
end

-- ---------------------------------------------------------
-- Open and close
-- ---------------------------------------------------------
function ns.AwayIsOpen() return A.open end

function ns.AwayClose(why)
    if not A.open then return end
    A.open, A.example = false, nil
    A.token = A.token + 1
    ns.Debug("info", "away reading closed: " .. tostring(why or "closed"))
    ns.Notify("away", "close", why)
end

function ns.AwayOpen(example)
    if A.open then return false end
    local ok, why = MayOpen(example)
    if not ok then
        ns.Debug("info", "away reading stays shut: " .. tostring(why))
        return false, why
    end
    local st = Story(example)
    A.open, A.example = true, example and true or nil
    A.token = A.token + 1
    local token = A.token
    ns.Debug("info", "away reading opened" .. (example and " (example)" or "") .. ": " .. tostring(st and st.title or "no story yet"))
    ns.Notify("away", "open", { story = st, lines = st and ns.AwayLines(st) or {}, example = A.example })
    -- (the example, "Test", stays until a key or a click like the real
    -- one, with the same longest time as a safety)
    After(LONGEST, function()
        if A.open and A.token == token then ns.AwayClose(example and "example over" or "long enough") end
    end)
    return true
end

-- The AFK flag: the study opens once you have been away for WAIT seconds,
-- at most once each time you are away
local function Flag()
    local away = UnitIsAFK and ns.SafeBool(UnitIsAFK("player")) or false
    if away == A.away then return end
    A.away = away
    A.token = A.token + 1
    ns.Debug("info", "away flag: " .. (away and "away" or "back") .. (away and ns.AwayOn() and (", opens in " .. WAIT .. " s") or ""))
    if not away then
        if A.open and not A.example then ns.AwayClose("back") end
        return
    end
    if not ns.AwayOn() then
        ns.Debug("info", "away reading: you went away but it is off (awayReading=" .. tostring(ns.Get("awayReading"))
            .. (ns.AWAY_PAUSED and ", put away in this version" or "") .. ")")
        return
    end
    local token = A.token
    -- A reason not to open (a fight, a loading screen, a window of ours
    -- left open) only delays it: it asks again every RETRY seconds for as
    -- long as you stay away, and the debug log names the reason.
    local function Try()
        if not (A.away and A.token == token) or A.open then return end
        if not ns.AwayOn() then
            ns.Debug("info", "away reading: switch turned off while away")
            return
        end
        local ok, why = ns.AwayOpen()
        if not ok and why then
            if why ~= A.lastWhy then
                ns.Debug("info", "away reading waits: " .. tostring(why))
                A.lastWhy = why
            end
            After(RETRY, Try)
        end
    end
    A.lastWhy = nil
    After(WAIT, Try)
end
ns.On("PLAYER_FLAGS_CHANGED", function(_, unit)
    if unit == nil or unit == "player" then Flag() end
end)

-- Anything that needs you closes it
ns.On({ "PLAYER_REGEN_DISABLED", "READY_CHECK", "LFG_PROPOSAL_SHOW", "LFG_ROLE_CHECK_SHOW", "PARTY_INVITE_REQUEST",
    "DUEL_REQUESTED", "TRADE_SHOW", "CONFIRM_SUMMON", "RESURRECT_REQUEST", "PLAYER_DEAD", "PLAYER_CAMPING",
    "PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_STATUS" },
    function(event)
        if not A.open then return end
        if event == "UPDATE_BATTLEFIELD_STATUS" and MayOpen() then return end
        ns.AwayClose("needed: " .. event)
    end)

-- Turned off while it shows: it closes
ns.Listen("setting", function(key, v)
    if key == "awayReading" and not v and A.open and not A.example then ns.AwayClose("turned off") end
end)
