local ADDON_NAME, ns = ...

-- =========================================================
-- Marks (0.8.3): moments worth a scene. Two kinds:
--  * yours: the quill on screen, the Mark key or /retold mark. It keeps the
--    last MARK_SPAN seconds as it stood when you marked it.
--  * automatic: quiet, nothing pops up (setting "autoMarks"): a boss
--    down, a fall, a wipe, a level, an epic find, and a burst of laughter
--    after something said in character. Taken AUTO_WAIT seconds after it
--    happened, so the talk right after it is kept too. Capped per run;
--    yours always come first in the book.
-- A mark holds facts only, never worded text (Stories/MarkWords.lua words
-- it where it is shown):
--   { at = time(), stamp = "21:14:05", from = "21:13:35", own = true|nil,
--     why = "boss"|"fall"|"wipe"|"level"|"epic"|"laugh"|nil,
--     who = name, foe = name, item = name, n = level, where = place,
--     lines = { { who = name, text = words, ch = "Say" } }, note = your words,
--     party = { { who = name, h = "x"|"1".."4"|"?", m = "0".."3"|"" } } }
--   (party, 0.8.3: health and mana in steps as the way map keeps them,
--   added by Features/Way through ns.RegisterMarkFacts)
-- In character a mark reads the same: who was there, what was said, who
-- fell or what was found; MarkWords picks the wording.
-- The run keeps them in adv.highlights (the name from 0.4.0); the Full Log
-- line is [HIGHLIGHT] (Runs.lua registers the tag).
-- Chat is only read to find the moment: whispers and OOC never go in.
-- =========================================================
ns.MARK_SPAN = 30
ns.RegisterMessage("mark", { head = "Your mark" })
local AUTO_WAIT = 15
local AUTO_CAP = 12
local LINES_KEPT = 6
-- a lower rank gives way when two things happen close together
local RANK = { laugh = 1, fall = 2, level = 3, epic = 4, boss = 5, wipe = 6 }
-- the least time between two automatic marks of one kind
local GAP = { laugh = 180, fall = 90, level = 30, epic = 20, boss = 10, wipe = 30 }
-- chat that can be part of a moment (never whispers)
local CHAT = { Say = true, Yell = true, Party = true, ["Party Leader"] = true, Raid = true, ["Raid Leader"] = true,
    Instance = true, ["Instance Leader"] = true, Emote = true }

local function Secs(stamp)
    local h, m, s = tostring(stamp or ""):match("^(%d+):(%d+):(%d+)")
    return h and (tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)) or nil
end
ns.MarkClock = Secs

local function Stamp(secs)
    secs = math.floor(secs) % 86400
    return string.format("%02d:%02d:%02d", math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60)
end

-- "[21:14:05] [Party | In Combat] Bramwell Hollis: Told you." -> seconds,
-- the chat kind, who and the words (nil for any other line)
local function ChatLine(line)
    local plain = ns.StripColors(tostring(line or ""))
    local stamp, tag, rest = plain:match("^%[(%d+:%d+:%d+)%]%s*%[([^%]]+)%]%s*(.*)$")
    if not stamp then return nil end
    local base = tag:match("^(.-)%s*|") or tag
    if not CHAT[base] then return Secs(stamp), nil end
    local who, text = rest:match("^(.-): (.+)$")
    if not who then return Secs(stamp), nil end
    if base == "Emote" then
        -- "Perrin Stormrider: Perrin Stormrider laughs." keeps the deed
        if text:sub(1, #who) == who then text = text:sub(#who + 1):gsub("^%s+", "") end
    end
    return Secs(stamp), { who = who, text = text:sub(1, 200), ch = base }
end

-- The run's lines of the last `span` seconds up to `upTo` (seconds of the
-- day): the chat (newest LINES_KEPT), the foe or boss and who fell
local function Gather(run, upTo, span)
    local got, foe, fell = {}, nil, {}
    local tl = type(run.fullTimeline) == "table" and run.fullTimeline or {}
    for i = #tl, math.max(1, #tl - 400), -1 do
        local secs, chat = ChatLine(tl[i])
        if secs then
            local ago = upTo - secs
            if ago < -3600 then ago = ago + 86400 end
            if ago > span then break end
            if chat and not ns.IsOocText(chat.text) then
                if #got < LINES_KEPT then table.insert(got, 1, chat) end
            elseif not chat then
                local body = ns.StripColors(tostring(tl[i])):gsub("^%[[^%]]*%]%s*", "")
                local f = body:match("^%[BOSS KILL%] (.-) after ") or body:match("^%[BOSS KILL%] (.-) %-") or body:match("^%[BOSS KILL%] (.+)$")
                    or body:match("^%[BOSS ENGAGED%] (.-) %(") or body:match("^%[BOSS ENGAGED%] (.+)$")
                foe = foe or f
                local who = body:match("^%[DEATH%] (.-) fell to ") or body:match("^%[DEATH%] (.-) died")
                -- 1.1.0: an older line may name a first name alone
                if who and ns.RunMemberName then who = ns.RunMemberName(who, run) or who end
                if who then table.insert(fell, 1, who) end
            end
        end
    end
    return got, foe, (#fell > 0 and fell or nil)
end

-- 0.8.3: features add their own facts to a mark as it is kept (the
-- party's health and mana: Features/Way). fn(mark, run) writes fields.
local factFns = {}
function ns.RegisterMarkFacts(fn) factFns[#factFns + 1] = fn end

-- The one way to keep a mark on the live run. opts: own (true for yours),
-- why, who, foe, item, n, note, at (time() it happened), stamp (its clock)
-- Returns the mark, or nil and why not.
function ns.MarkMoment(opts)
    opts = opts or {}
    local run = ns.GetActiveAdventure()
    if not run then return nil, "Nothing is being written right now." end
    if run.paused then return nil, "Writing is paused. Resume it first." end
    local nowStamp = ns.PreciseStamp()
    local now = Secs(nowStamp) or 0
    local happened = Secs(opts.stamp) or now
    -- (an automatic mark is taken a little after it happened: the moment
    -- reaches back from when it happened)
    local late = now - happened
    if late < 0 then late = late + 86400 end
    if late > 120 then late = 0 end
    local span = ns.MARK_SPAN + late
    local lines, foe, fell = Gather(run, now, span)
    local mark = {
        at = opts.at or time(), stamp = opts.stamp or nowStamp, from = Stamp(now - span),
        own = opts.own and true or nil, why = opts.why, who = opts.who, foe = opts.foe or foe, item = opts.item, n = opts.n,
        where = ns.GetCurrentWhere(), lines = lines, fell = fell,
    }
    for _, fn in ipairs(factFns) do
        local ok, err = pcall(fn, mark, run)
        if not ok then ns.Debug("run", "mark facts: " .. tostring(err)) end
    end
    local note = opts.note and ns.StripColors(tostring(opts.note)):gsub("[\r\n]+", " "):match("^%s*(.-)%s*$")
    if note and note ~= "" and ns.LogOn("notes") then mark.note = note:sub(1, 200) end
    run.highlights = run.highlights or {}
    table.insert(run.highlights, mark)
    -- one line in the Full Log: whose mark, why, and where the moment
    -- starts (the lines from then on are the moment)
    local head = (mark.own and "yours" or ("auto, " .. (mark.why or "moment"))) .. ", from " .. mark.from
    -- (how everyone stood then: "(party: Bramble barely standing)")
    local party = ns.MarkPartyWords and ns.MarkPartyWords(mark)
    if party then head = head .. " (party: " .. party .. ")" end
    ns.PushTimeline(run, nowStamp, "[HIGHLIGHT] " .. head .. (mark.note and (": " .. mark.note) or ""))
    ns.Debug("run", "mark: " .. head .. ", " .. #lines .. " lines kept")
    ns.Notify("marked", mark)
    ns.Notify("runChanged")
    return mark
end

-- How many marks of each kind the live run has
function ns.MarkCounts(run)
    local own, auto = 0, 0
    for _, h in ipairs(type(run) == "table" and type(run.highlights) == "table" and run.highlights or {}) do
        if type(h) == "table" and not h.own then auto = auto + 1 else own = own + 1 end
    end
    return own, auto
end

-- Your own mark (the quill on screen, the key, /retold mark [words]).
-- Returns ok and a short line for whoever asked.
-- 1.4: a mark made while nothing records. A feature plugs in with
-- ns.RegisterBareMark(fn): fn(note) says nothing (nil) when it is not
-- interested, else true or false and one short line for whoever asked.
local bare = {}
function ns.RegisterBareMark(fn) bare[#bare + 1] = fn end

function ns.MarkOwnMoment(note)
    if not ns.GetActiveAdventure() then
        for _, fn in ipairs(bare) do
            local ok, kept, say = pcall(fn, note)
            if ok and kept ~= nil then return kept and true or false, say end
        end
    end
    local mark, why = ns.MarkMoment({ own = true, note = note })
    if not mark then return false, why end
    -- a picture only when you asked for one (markShot, off by default)
    if ns.Get("markShot") then ns.RequestScreenshot("mark", "Marked moment") end
    return true, "Moment marked."
end

-- The Mark key (Bindings.xml) and the book button's menu: no chat line;
-- the quill on screen dips (it listens to "marked")
function Retold_MarkMoment()
    local ok, why = ns.MarkOwnMoment(nil)
    if not ok and ns.Tell then ns.Tell({ kind = "mark", say = why, secs = 5 }) end
end

-- =========================================================
-- Automatic marks: read from the run's own lines as they are written
-- =========================================================
local pending, last, laughs = nil, {}, nil

local function AutoOn() return ns.Get("autoMarks") ~= false end

local function Take(run)
    local p = pending
    pending = nil
    if not p or ns.GetActiveAdventure() ~= run or run.paused then return end
    local _, auto = ns.MarkCounts(run)
    if auto >= AUTO_CAP then return end
    p.opts.why = p.why
    ns.MarkMoment(p.opts)
    last[p.why] = GetTime and GetTime() or time()
end

local function Want(run, why, opts)
    if not AutoOn() then return end
    local t = GetTime and GetTime() or time()
    if last[why] and t - last[why] < (GAP[why] or 30) then return end
    if pending and pending.run == run then
        -- two things close together are one moment: the bigger one names it
        -- (it keeps the time the moment began)
        if RANK[why] > RANK[pending.why] then
            opts.stamp, opts.at = pending.opts.stamp, pending.opts.at
            pending.why, pending.opts = why, opts
        end
        return
    end
    opts.stamp = ns.PreciseStamp()
    opts.at = time()
    pending = { run = run, why = why, opts = opts }
    if C_Timer and C_Timer.After then C_Timer.After(AUTO_WAIT, function() Take(run) end) else Take(run) end
end
ns.AutoMarkWait = function() return AUTO_WAIT end

local LAUGH_EMOTE = { "laugh", "giggle", "chuckle", "cackle", "guffaw", "snicker", "rofl", "lol" }
local function Laughs(text, emote)
    local low = tostring(text or ""):lower()
    if emote then
        for _, w in ipairs(LAUGH_EMOTE) do if low:find(w, 1, true) then return true end end
        return false
    end
    local S = ns.narratorSpeech
    if S and S.HasLaugh then
        local ok, yes = pcall(S.HasLaugh, text)
        if ok then return yes and true or false end
    end
    return low:find("haha", 1, true) or low:find("%f[%a]lol%f[%A]") or low:find("%f[%a]lmao%f[%A]") or low:find("xd%f[%A]") ~= nil
end

local function InCharacter(text)
    local M = ns.narratorMoments
    if M and M.InCharacter then
        local ok, yes = pcall(M.InCharacter, text)
        if ok then return yes end
    end
    return false
end

-- One line just written to the live run
local function OnLine(run, entry)
    if run ~= ns.GetActiveAdventure() then return end
    local body = ns.StripColors(tostring(entry or ""))
    local tag = body:match("^%[([^%]]+)%]")
    if not tag then return end
    local base = tag:match("^(.-)%s*|") or tag
    if base == "BOSS KILL" then
        Want(run, "boss", { foe = body:match("^%[BOSS KILL%] (.-) after ") or body:match("^%[BOSS KILL%] (.-) %-") or body:match("^%[BOSS KILL%] (.+)$") })
    elseif base:match("^WIPE") then
        Want(run, "wipe", {})
    elseif base == "DEATH" then
        local who = body:match("^%[DEATH%] (.-) fell to ") or body:match("^%[DEATH%] (.-) died")
        if who and ns.RunMemberName then who = ns.RunMemberName(who, run) or who end
        Want(run, "fall", { who = who })
    elseif base == "LEVEL" then
        local who, n = body:match("^%[LEVEL%] (.-) reached level (%d+)")
        Want(run, "level", { who = who, n = tonumber(n) })
    elseif base == "LOOT" then
        local who, item = body:match("^%[LOOT%] (.-) received (%[.-%]).-%(epic")
        if not who then who, item = body:match("^%[LOOT%] (.-) received (.-) %(epic") end
        if item then Want(run, "epic", { who = who, item = (item:gsub("[%[%]]", "")) }) end
    elseif CHAT[base] then
        local who, text = body:match("^%[[^%]]+%]%s*(.-): (.+)$")
        if not who then return end
        local t = GetTime and GetTime() or time()
        if Laughs(text, base == "Emote") then
            -- a laugh at what someone else said in character, just now
            if laughs and laughs.who ~= who and t - laughs.t <= 20 then
                laughs.n = laughs.n + ((base == "Emote") and 2 or 1)
                laughs.by[who] = true
                if laughs.n >= 2 and not laughs.done then
                    laughs.done = true
                    Want(run, "laugh", { who = laughs.who })
                end
            end
        elseif base ~= "Emote" and InCharacter(text) then
            laughs = { who = who, t = t, n = 0, by = {} }
        end
    end
end

ns.OnTimelineLine(OnLine)
ns.OnRun("start", function() pending, last, laughs = nil, {}, nil end)
