-- Retold - StoryStrays.lua (1.0)
-- An AI telling that strays from the recording (A28). A story from the
-- player's AI is checked against the run it comes in for, before it is
-- kept: what the story names that the recording does not have.
--  * Checked exactly, as the story template colours them: every person
--    in a class colour must be in the party or in the recording, every
--    boss in the boss colour must be in the recording, every
--    [item: Name = ...] must be in the recording (its loot, gear or any
--    line).
--  * Quotes, loosely (the AI cleans typos): what an NPC says (in its
--    colour) must be close to a recorded line, and a quote of four words
--    or more in the party's words must be close to something recorded.
--  * The footer's counts (bosses, wipes, deaths; foes, quests, levels)
--    must match the recording.
--  * Lore words (Elune, the Light, a dungeon's history), places and
--    plain prose are never counted: telling the world is the AI's job.
-- Too many strays (STRAY_LINE) and the import page (UI_StoryImport.lua)
-- asks "Keep it, marked" or "Don't import"; a kept story carries
-- st.trust.free, shown as "Told freely" on its details and sent with it
-- when it is shared. ns.SealStory starts every new seal without it, so a
-- truer import clears the mark.
-- Honest marking only: this checks names and words, it proves nothing.
-- (In character the mark would read: "Some of this tale was told more
-- freely than it was lived.")
local _, ns = ...

-- the line: this many names (people, bosses, items), or this many
-- quotes, or any wrong count
ns.STRAY_LINE = { names = 3, quotes = 2, counts = 1 }
local LIST_MAX = 8          -- strays kept on the book, for the hover

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function Low(s) return Trim(s):lower() end
local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end

-- what the recording knows, as one lower-case haystack plus sets
local function Known(run)
    local k = { names = {}, text = {}, lines = {} }
    local function Name(n)
        n = Low(ns.StripColors and ns.StripColors(tostring(n or "")) or n)
        if n ~= "" then
            k.names[n] = true
            k.names[First(n)] = true
        end
    end
    Name(run.char)
    for _, p in ipairs(type(run.participants) == "table" and run.participants or {}) do
        if type(p) == "table" then Name(p.name) elseif type(p) == "string" then Name(p) end
    end
    for n in pairs(type(run.metCompanions) == "table" and run.metCompanions or {}) do Name(n) end
    local tl = type(run.fullTimeline) == "table" and run.fullTimeline or {}
    for _, line in ipairs(tl) do
        local l = tostring(line)
        k.lines[#k.lines + 1] = l
        k.text[#k.text + 1] = l:lower()
    end
    for _, key in ipairs({ "bossKills", "kills" }) do
        for _, b in ipairs(type(run[key]) == "table" and run[key] or {}) do k.text[#k.text + 1] = tostring(b):lower() end
    end
    for _, it in ipairs(type(run.keyLoot) == "table" and run.keyLoot or {}) do
        local n = type(it) == "table" and (it.name or it.colored or it.link) or it
        k.text[#k.text + 1] = tostring(n or ""):lower()
    end
    -- gear worn by the party (names only)
    for _, list in pairs(type(run.gear) == "table" and run.gear or {}) do
        for _, it in ipairs(type(list) == "table" and list or {}) do
            if type(it) == "table" then k.text[#k.text + 1] = tostring(it.name or it.link or ""):lower() end
        end
    end
    k.all = table.concat(k.text, "\n")
    return k
end

local function InRecording(k, name)
    name = Low(name)
    if name == "" then return true end
    if k.names[name] then return true end
    return k.all:find(name, 1, true) ~= nil
end

-- words of three letters or more, for loose matching
local function Words(s)
    local out = {}
    for w in tostring(s or ""):lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gmatch("[%a']+") do
        w = w:gsub("'", "")
        if #w >= 3 then out[#out + 1] = w end
    end
    return out
end

-- a quote is close to a recorded line when half its words are in one line
local function QuoteRecorded(k, quote)
    local qw = Words(quote)
    if #qw < 2 then return true end
    for _, line in ipairs(k.text) do
        local have = 0
        for _, w in ipairs(qw) do if line:find(w, 1, true) then have = have + 1 end end
        if have * 2 >= #qw then return true end
    end
    return false
end

local function Count(run, key)
    if key == "kills" then
        local seen, n = {}, 0
        for _, b in ipairs(type(run.bossKills) == "table" and run.bossKills or {}) do
            if not seen[b] then seen[b] = true n = n + 1 end
        end
        return n
    end
    if key == "wipes" then return tonumber(run.wipes) or 0 end
    if key == "foes" then return tonumber(run.foesDefeated) or 0 end
    if key == "quests" then return tonumber(run.questsDone) or 0 end
    if key == "deaths" then
        local M = ns.narratorMoments
        local ok, read = pcall(function() return M.Read(run) end)
        if ok and type(read) == "table" and read.happened then return #read.happened.deaths end
        return nil
    end
end

local COUNT_WORDS = { kills = "Bosses", wipes = "Wipes", deaths = "Deaths", foes = "Foes", quests = "Quests" }

-- ns.StoryStrays(text, run) -> list, tooMany. Each entry is a plain fact
-- { kind = "name" | "boss" | "item" | "quote" | "count", text = "..." }.
-- No run: nothing can be checked ({}, false).
function ns.StoryStrays(text, run)
    if type(text) ~= "string" or type(run) ~= "table" then return {}, false end
    local raw = ns.NormalizeStoryText and ns.NormalizeStoryText(text) or text
    local k = Known(run)
    local out, seen = {}, {}
    local n = { names = 0, quotes = 0, counts = 0 }
    local function Add(kind, what, tally)
        what = Trim(what)
        if what == "" or seen[kind .. ":" .. what:lower()] then return end
        seen[kind .. ":" .. what:lower()] = true
        out[#out + 1] = { kind = kind, text = what }
        n[tally] = n[tally] + 1
    end
    local bossHex = ns.COLORS and ns.COLORS.boss and ns.COLORS.boss:lower()
    local saidHex = ns.COLORS and ns.COLORS.npcSaid and ns.COLORS.npcSaid:lower()
    local classHex = {}
    for _, hex in pairs(ns.CLASS_COLORS or {}) do classHex[tostring(hex):lower()] = true end
    -- (the header and footer lines are the book's own, not the telling)
    local body = {}
    for line in (raw .. "\n"):gmatch("([^\n]*)\n") do
        local plain = ns.StripColors and ns.StripColors(line) or line
        if not (plain:match("^%s*[Tt]itle:") or plain:match("^%s*[Dd]ate:") or plain:match("^%s*Run ID:")
            or plain:match("^%s*Cover:") or plain:match("^%s*Back cover:")) then
            body[#body + 1] = line
        end
    end
    body = table.concat(body, "\n")
    -- coloured names and words
    for hex, words in body:gmatch("|c%x%x(%x%x%x%x%x%x)(.-)|r") do
        hex = hex:lower()
        if hex == bossHex then
            if not InRecording(k, words) then Add("boss", words, "names") end
        elseif hex == saidHex then
            local q = words:gsub('^%s*"', ""):gsub('"%s*$', "")
            if not QuoteRecorded(k, q) then Add("quote", q, "quotes") end
        elseif classHex[hex] then
            if not InRecording(k, words) then Add("name", words, "names") end
        end
    end
    -- items
    for name in body:gmatch("%[item:%s*([^=%]]-)%s*=") do
        if not InRecording(k, name) then Add("item", name, "names") end
    end
    -- the party's own words: quotes of four words or more, outside the
    -- NPC colour (lore and inscriptions are rare enough to pass)
    local noNpc = body:gsub("|c%x%x" .. (saidHex or "zzzzzz") .. ".-|r", "")
    local plainBody = ns.StripColors and ns.StripColors(noNpc) or noNpc
    for q in plainBody:gmatch('"([^"\n]+)"') do
        if #Words(q) >= 4 and not QuoteRecorded(k, q) then Add("quote", q, "quotes") end
    end
    -- the footer
    local okMeta, meta = pcall(ns.ParseStoryMeta, raw)
    if okMeta and type(meta) == "table" then
        for key, label in pairs(COUNT_WORDS) do
            local said = tonumber(meta[key])
            local real = said and Count(run, key)
            if said and real and said ~= real then Add("count", label .. ": " .. said .. ", recorded " .. real, "counts") end
        end
        if meta.levels and tonumber(run.levelStart) and tonumber(run.levelEnd) then
            local a, b = tostring(meta.levels):match("(%d+)%D+(%d+)")
            if a and (tonumber(a) ~= tonumber(run.levelStart) or tonumber(b) ~= tonumber(run.levelEnd)) then
                Add("count", "Levels: " .. meta.levels .. ", recorded " .. run.levelStart .. " -> " .. run.levelEnd, "counts")
            end
        end
    end
    table.sort(out, function(a, b)
        local order = { count = 1, quote = 2, name = 3, boss = 4, item = 5 }
        if a.kind ~= b.kind then return (order[a.kind] or 9) < (order[b.kind] or 9) end
        return a.text < b.text
    end)
    local L = ns.STRAY_LINE
    local tooMany = n.names >= L.names or n.quotes >= L.quotes or n.counts >= L.counts
    return out, tooMany
end

-- The import page keeps a story the player chose to keep: it is marked
-- "Told freely" with what strayed (at most LIST_MAX, "kind:text")
function ns.MarkToldFreely(storyId, list)
    local st = type(storyId) == "table" and storyId or (ns.FindStory and ns.FindStory(storyId))
    if type(st) ~= "table" or type(st.trust) ~= "table" then return false end
    local kept = {}
    for _, e in ipairs(type(list) == "table" and list or {}) do
        if #kept >= LIST_MAX then break end
        if type(e) == "table" and e.text then kept[#kept + 1] = tostring(e.kind or "name") .. ":" .. tostring(e.text):sub(1, 80) end
    end
    st.trust.free = { n = type(list) == "table" and #list or 0, list = kept }
    ns.Debug("run", "story kept, told freely (" .. st.trust.free.n .. " not in the recording)")
    if ns.Notify then ns.Notify("shelfChanged", st.shelf) end
    return true
end

-- The strays a book carries: { n, list } (list empty on a friend's book:
-- only the count travels), or nil. An older book reads as not checked.
function ns.StoryToldFreely(st)
    if type(st) ~= "table" or type(st.trust) ~= "table" then return nil end
    local free = st.trust.free
    if type(free) == "table" and (tonumber(free.n) or 0) > 0 then return { n = tonumber(free.n), list = free.list or {} } end
    local from = type(st.trust.from) == "table" and st.trust.from or nil
    if from and (tonumber(from.free) or 0) > 0 then return { n = tonumber(from.free), list = {} } end
    return nil
end

-- One line a stray, in plain words, for a hover
local KIND_WORDS = { name = "Someone not in the recording", boss = "A boss not in the recording", item = "An item not in the recording",
    quote = "Words nobody said", count = "A count that differs" }
function ns.StrayWords(entry)
    local kind, text
    if type(entry) == "table" then kind, text = entry.kind, entry.text
    else kind, text = tostring(entry or ""):match("^(%a+):(.*)$") end
    if not kind then return tostring(entry or "") end
    return (KIND_WORDS[kind] or "Not in the recording") .. ": " .. tostring(text)
end
