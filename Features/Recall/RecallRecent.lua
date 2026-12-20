local _, ns = ...

-- =========================================================
-- Latest Thoughts (1.4 window, package 1C): the right leaf of the folio on
-- the study's desk, as data. The memories shown lately, read from the log
-- the engine already keeps (RetoldDB.chars[..].recall.log: keys, times and
-- outcomes only). NOTHING new is saved, and the log is never touched: no
-- word and no name is kept for this, ever.
--
--   ns.RecentThoughts(limit) -> a list, newest first, of
--       { text, where, at, when, open = { type, id [, cardId] },
--         line, line2, who, short, names, kind }
--     text   the memory worded fresh from its book through the bank (the
--            same engine that showed it: Rc.Read finds it by its key, Rc.Word
--            words it), so the wording may differ from the night it showed
--     where  "campfire" | "flight" | "friends" (from the row's trigger; the
--            screen picks the icon)
--     when   "just now", "this evening", "earlier today", "yesterday",
--            "three days ago" (by the day that turns at 05:00)
--     (1.4 Pass 1c, the desk journal) trigger (the row's own), head
--            ("Campfire - 22m ago", RR.Head), quote (the text, or its short
--            form, within RR.QUOTE characters; nil when neither fits) and
--            form ("long" | "short" | "too long"); (Pass 1e) quoteShort, the
--            short form where the long one was taken and differs;
--            (Build 2) badge: campfire | flight | reunion | road, or nil
--            (a road moment is "road", and its head reads "Road - 2h ago")
--     open   { type = "story", id } or, for a moment of the road,
--            { type = "volume", id = volume id, cardId }
--   Rows left out: an outcome of notTonight, barred, quiet, fewer or
--   closedFast; a book that is gone; a memory its book no longer gives (a
--   memory of meeting a friend again is read for that friend, whose name the
--   log rightly never kept: it is looked for among the book's own company).
--   With the Memories switch off the list is empty.
-- =========================================================

local RR = {
    LIMIT = 3,
    SKIP = { notTonight = true, barred = true, quiet = true, fewer = true, closedFast = true },
    WHERE = { campfire = "campfire", flight = "flight", reunion = "friends" },
    JUST_NOW = 10 * 60,         -- this close, it was "just now"
    EVENING = 17,               -- from this hour (until the day turns), "this evening"
    ROLES = { "ladder.last", "ladder.first", "ladder", "last", "first" },
    PEOPLE = 6,                 -- a friend's memory: company members tried, at most
    ROWS = 30,                  -- log rows read for one answer, at most
    -- (1.4 Pass 1c) the desk journal's slip: the trigger's name, the age,
    -- and the quote's budget in characters (three lines of the page)
    TRIGGER = { campfire = "Campfire", flight = "On the Wing", reunion = "Reunion", road = "Road" },
    -- (Build 2) the journal's round badge, by the row's trigger; a memory of
    -- a road moment (it opens My Journey) takes the compass whatever its
    -- trigger
    BADGE = { campfire = "campfire", flight = "flight", reunion = "reunion" },
    TRIGGER_ANY = "A memory",
    QUOTE = 90,
}
ns.RECALL_RECENT = RR

local function Now() return time and time() or 0 end

local function Number(n)
    local VN = ns.narratorVolume
    return VN and VN.Number and VN.Number(n) or tostring(n)
end

-- The worded "when" of a moment, by the day that turns at 05:00
function RR.When(at, now)
    now, at = now or Now(), tonumber(at) or 0
    if not ns.DayStart then return nil end
    local days = math.floor((ns.DayStart(now) - ns.DayStart(at)) / 86400 + 0.5)
    if days <= 0 then
        if now - at < RR.JUST_NOW then return "just now" end
        local h = tonumber(date("%H", at)) or 12
        local turn = (ns.RECALL and tonumber(ns.RECALL.dayTurn)) or 5
        if h >= RR.EVENING or h < turn then return "this evening" end
        return "earlier today"
    end
    if days == 1 then return "yesterday" end
    return Number(days) .. " days ago"
end

-- (1.4 Pass 1c) The specific age of a moment, for a label: "22m ago",
-- "2h ago", "Yesterday", "3 days ago" (the one function for it)
function RR.Age(at, now)
    now, at = now or Now(), tonumber(at) or 0
    local secs = math.max(0, now - at)
    if secs < 3600 then return string.format("%dm ago", math.max(1, math.floor(secs / 60))) end
    if secs < 86400 then return string.format("%dh ago", math.floor(secs / 3600)) end
    if secs < 2 * 86400 then return "Yesterday" end
    return string.format("%d days ago", math.floor(secs / 86400))
end

-- "Campfire - 22m ago"
function RR.Head(trigger, at, now)
    return (RR.TRIGGER[trigger or ""] or RR.TRIGGER_ANY) .. " - " .. RR.Age(at, now)
end

-- The words the journal shows: the long telling when it is within the
-- budget, else its short form, else nil (the thought is not shown on the
-- journal; it still lives in its book). Never cut.
function RR.Quote(text, short)
    if type(text) == "string" and text ~= "" and #text <= RR.QUOTE then return text, "long" end
    if type(short) == "string" and short ~= "" then
        short = (ns.StripColors and ns.StripColors(short) or short):gsub("%s+", " "):match("^%s*(.-)%s*$")
        if short ~= "" and #short <= RR.QUOTE then return short, "short" end
    end
    return nil, "too long"
end

-- The log as it is, never made: nil when this character has none
local function Log()
    if type(RetoldDB) ~= "table" or not (ns.Me and ns.Me()) or not ns.CharState then return nil end
    local c = ns.CharState()
    local r = type(c) == "table" and c.recall or nil
    return type(r) == "table" and type(r.log) == "table" and r.log or nil
end

local function Find(list, key)
    for _, m in ipairs(type(list) == "table" and list or {}) do
        if m.key == key then return m end
    end
    return nil
end

-- The memory a row showed, read from its book again
local function Refind(Rc, row, story)
    local run = ns.StoryRun and ns.StoryRun(story) or nil
    local ok, list = pcall(Rc.Read, story, run, {})
    local m = ok and Find(list, row.key) or nil
    if m or row.trigger ~= "reunion" then return m end
    -- (a friend met again: the memory was read for them)
    local tried = 0
    for _, p in ipairs(type(story.participants) == "table" and story.participants or {}) do
        if tried >= RR.PEOPLE then break end
        if type(p) == "table" and type(p.name) == "string" and not (ns.SameCharacter and ns.SameCharacter(p.name, ns.Me())) then
            tried = tried + 1
            for _, role in ipairs(RR.ROLES) do
                local okP, l = pcall(Rc.Read, story, run, { person = p.name, personRole = role })
                m = okP and Find(l, row.key) or nil
                if m then return m end
            end
        end
    end
    return nil
end

local function Row(Rc, row, now)
    if type(row) ~= "table" or not row.key or RR.SKIP[row.out or ""] then return nil end
    local story = row.storyId ~= nil and ns.FindStory and ns.FindStory(row.storyId) or nil
    if type(story) ~= "table" then return nil end
    local m = Refind(Rc, row, story)
    if not m then return nil end
    local trigger = row.trigger or "campfire"
    local ok, w = pcall(Rc.Word, m, story, trigger, nil, now, tostring(row.key) .. ":" .. tostring(row.at))
    if not ok or type(w) ~= "table" then return nil end
    local line = tostring(w.line or "")
    local text = line .. (w.line2 and (" " .. tostring(w.line2)) or "")
    if (w.who or "") ~= "" then text = text .. " " .. tostring(w.who) end
    text = (ns.StripColors and ns.StripColors(text) or text):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if text == "" then return nil end
    local open = { type = "story", id = story.id }
    if type(w.volume) == "table" and w.volume.volId then
        open = { type = "volume", id = w.volume.volId, cardId = w.volume.cardId }
    end
    local badge = RR.BADGE[trigger]
    local headKey = trigger
    if open.type == "volume" then badge, headKey = "road", "road" end
    local quote, form = RR.Quote(text, w.short)
    -- (Pass 1e) the short form as well, where the long one was taken: the
    -- journal falls back to it to fit three memories
    local quoteShort
    if form == "long" then
        local sq = RR.Quote(nil, w.short)
        if sq and sq ~= quote then quoteShort = sq end
    end
    return { text = text, where = RR.WHERE[trigger] or "campfire", at = tonumber(row.at) or 0, when = RR.When(row.at, now),
        open = open, line = w.line, line2 = w.line2, who = w.who, short = w.short, names = w.names, kind = row.kind,
        trigger = trigger, head = RR.Head(headKey, row.at, now), quote = quote, form = form, quoteShort = quoteShort,
        badge = badge }
end

-- (Build 2) Variety: of the rows read (newest first, RR.ROWS at most), the
-- newest of EACH different badge comes first, then the rest by recency, so
-- three campfires never hide a flight; the answer is newest first
function RR.Vary(rows, limit)
    local pick, seen, taken = {}, {}, {}
    for i, r in ipairs(rows) do
        local k = r.badge or "none"
        if #pick < limit and not seen[k] then seen[k] = true taken[i] = true pick[#pick + 1] = r end
    end
    for i, r in ipairs(rows) do
        if #pick >= limit then break end
        if not taken[i] then taken[i] = true pick[#pick + 1] = r end
    end
    table.sort(pick, function(a, b) return (a.at or 0) > (b.at or 0) end)
    return pick
end

-- (1.4 polish) The answer is kept until a memory, a book, a volume or a
-- setting changes (RR.FORGET), the log grows or its newest row changes,
-- or RR.KEEP_SECS pass (the ages read "22m ago"). A tab switch read every
-- memory again each time.
RR.KEEP_SECS = 60
RR.FORGET = { "recall", "campfire", "shelfChanged", "storyAdded", "storyDeleted", "talesChanged",
              "volumeChanged", "volumeBound", "setting", "charRenamed" }
RR.kept = nil
function RR.Forget() RR.kept = nil end
if ns.Listen then
    for _, sig in ipairs(RR.FORGET) do ns.Listen(sig, RR.Forget) end
end

function ns.RecentThoughts(limit)
    limit = math.max(1, math.floor(tonumber(limit) or RR.LIMIT))
    local PF = ns.perf
    local t0 = PF and PF.cur and PF.Clock()
    local log = (ns.Get and ns.Get("recall")) and Log() or nil
    -- (a cheap print of the rows read: their key, time and outcome)
    local stamp = {}
    if log then
        for i = #log, math.max(1, #log - RR.ROWS + 1), -1 do
            local row = log[i]
            if type(row) == "table" then stamp[#stamp + 1] = tostring(row.key) .. "@" .. tostring(row.at) .. "=" .. tostring(row.out) end
        end
    end
    stamp = table.concat(stamp, ";")
    local k = RR.kept
    local now = Now()
    if k and k.limit == limit and k.log == log and k.stamp == stamp and now - k.at < RR.KEEP_SECS and now >= k.at then
        if t0 then PF.Add("RecentThoughts", (PF.Clock() or t0) - t0, true) end
        return k.out
    end
    local out = RR.ReadThoughts(limit)
    RR.kept = { limit = limit, log = log, stamp = stamp, at = now, out = out }
    if t0 then PF.Add("RecentThoughts", (PF.Clock() or t0) - t0) end
    return out
end

function RR.ReadThoughts(limit)
    local out = {}
    if not (ns.Get and ns.Get("recall")) then return out end
    local Rc = ns.recall
    if not (Rc and Rc.Read and Rc.Word) then return out end
    local log = Log()
    if not log then return out end
    local now, read, had = Now(), 0, {}
    for i = #log, 1, -1 do
        if read >= RR.ROWS then break end
        read = read + 1
        local row = log[i]
        -- (the same memory shown twice is one thought, at its latest)
        local key = type(row) == "table" and row.key or nil
        if key ~= nil and not had[key] then
            local ok, r = pcall(Row, Rc, row, now)
            if not ok then ns.Debug("error", "latest thoughts: " .. tostring(r))
            elseif r then had[key] = true out[#out + 1] = r end
        end
    end
    return RR.Vary(out, limit)
end
