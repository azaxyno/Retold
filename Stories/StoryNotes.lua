-- Retold - StoryNotes.lua (0.8.3)
-- "Story notes:" in the Full Log's header: the moments the built-in
-- writer found in the run's own talk (NarratorMoments.lua), so an AI that
-- tells the run is pointed at what matters too. One reading, two writers.
--  * the lines that landed (a laugh, a quick comeback, a line the next
--    minute proved wrong, an in-character line), as it was typed
--    word and never a whisper;
--  * the talk about why each fall happened, and someone's trouble told
--    whole (what they needed, what they were told, how it ended);
--  * the names the talk kept coming back to.
-- Each note carries the clock time of its line, so it points into the
-- log below. Only while the Full Log keeps group chat (Options > Group
-- chat): with chat off there is nothing to point at. Local only: it reads
-- the saved run and stores nothing.
local _, ns = ...
local M = ns.narratorMoments
local S = ns.narratorSpeech

local NOTES_MAX = 11

local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end

local function Quote(u, P, text)
    local q = S.Tidy(text or u.text, P.Cap)
    if not q then return nil end
    q = q:gsub("%[([^%]]+)%]", "%1")
    if #q > 120 then q = q:sub(1, 117):gsub("%s+%S*$", "") .. "..." end
    return "\"" .. q .. "\""
end

local function At(u) return u.clock and ("[" .. u.clock .. "] ") or "" end

-- The notes of one run as plain lines (nil when there are none)
-- (read: the run as already read, so the header reads it once)
function M.Notes(adv, read)
    if type(adv) ~= "table" then return nil end
    read = read or M.Read(adv)
    local P, H = read.people, read.happened
    -- the clock time of each line, from its event
    for _, u in ipairs(read.utts) do
        u.clock = u.clock or (u.i and read.events[u.i] and read.events[u.i].clock)
    end
    local out, used = {}, {}
    local function Add(line) if #out < NOTES_MAX then out[#out + 1] = "- " .. line end end
    local function Line(u, why, text)
        if used[u] then return end
        local q = Quote(u, P, text)
        if not q then return end
        used[u] = true
        Add(At(u) .. why .. ": " .. First(u.who) .. " " .. q)
    end
    -- the falls first: what was said about why
    for _, grp in ipairs(H.groups) do
        local why = {}
        for _, u in ipairs(grp.after or {}) do
            if u.picked and not u.throwaway and (u.act == "ownup" or u.act == "cause" or u.act == "think" or u.act == "forgot") then
                why[#why + 1] = First(u.who)
            end
        end
        if #why > 0 and grp.wipe then
            local names, seen = {}, {}
            for _, n in ipairs(why) do if not seen[n] then seen[n] = true names[#names + 1] = n end end
            Add(At(grp.deaths[1]) .. "The wipe: the party talked about why after it (" .. table.concat(names, ", ") .. ")")
        end
    end
    -- someone's trouble
    local arcs = {}
    for _, u in ipairs(read.utts) do
        if u.inArc and not arcs[u.inArc] then
            arcs[u.inArc] = true
            local last = u.inArc
            Add(At(u) .. First(last.who) .. "'s trouble starts here; " .. (last.clock and ("gave up at " .. last.clock) or "gave up later"))
        end
    end
    -- the lines that landed
    for _, u in ipairs(read.utts) do
        if u.tooSoon and u.soonSure then
            Line(u, "Spoke too soon")
            if u.tooSoon then Line(u.tooSoon, "A moment later") end
        end
    end
    for _, u in ipairs(read.utts) do
        if u.landed then Line(u, "Made them laugh") end
    end
    for _, u in ipairs(read.utts) do
        if u.inCharacter and u.picked then Line(u, "In character") end
    end
    for _, u in ipairs(read.utts) do
        if u.isComeback and u.picked then Line(u, "A quick comeback") end
    end
    -- (1.1.0) a warning shouted in capitals, a flat answer to a why or how,
    -- and the party talking on the way back after a wipe
    for _, u in ipairs(read.utts) do
        if u.shout and u.picked then Line(u, "Shouted a warning (capitals in the log)", u.shout) end
    end
    for _, u in ipairs(read.utts) do
        local v = u.qaQ
        if type(v) == "table" and not used[u] then
            local q1, q2 = Quote(u, P), Quote(v, P)
            if q1 and q2 then
                used[u], used[v] = true, true
                Add(At(u) .. "A quick question and a flat answer, said straight: " .. First(u.who) .. " " .. q1 .. ", " .. First(v.who) .. " " .. q2)
            end
        end
    end
    local Plan = ns.narratorPlan
    for _, ex in ipairs(read.exchanges or {}) do
        if Plan and Plan.RunBack and #(ex.speakers or {}) >= 3 and #ex.utts >= 5 and Plan.RunBack(read, ex) then
            local names = {}
            for i, who in ipairs(ex.speakers) do if i <= 4 then names[#names + 1] = First(who) end end
            Add(At(ex.utts[1]) .. "On the way back after the wipe the party talked it over (" .. table.concat(names, ", ") .. ")")
            break
        end
    end
    -- the names the talk kept coming back to
    for _, th in ipairs(read.threads or {}) do
        if th.named and th.word then Add("The talk kept coming back to " .. th.word) end
    end
    if #out == 0 then return nil end
    table.insert(out, 1, "Story notes (from the party's own talk; preserve their exact words, slang and swearing, never sanitize or censor player quotes):")
    return out
end

-- (1.1.0, writer overhaul phase 5) "Story plan:": the same plan the
-- built-in book is told from (NarratorPlan.lua, never a second planner):
-- the run's shape, the two or three moments to tell in full, the lords to
-- sum up, and what the log cannot know. A few lines, so an AI book and a
-- built-in book of one run have the same bones. It reads the saved run
-- and stores nothing; it stands in the header whether or not chat is kept.
function M.PlanHints(adv, read)
    -- (a raid night has its own header: Stories/TemplateRaid.lua, built from
    -- the raid planner's plan when it exists and from the saved raid facts)
    if type(adv) == "table" and adv.isRaid and not adv.legacyRaid and ns.RaidPlanHints then
        local RP = ns.narratorRaidPlan
        local plan
        if RP and RP.Build and RP.Facts then
            -- (the raid planner reads the raid's own facts, RP.Facts, never
            -- the dungeon reader's reading)
            local okP, got = pcall(function() return RP.Build(RP.Facts(adv), ns.BookSeed and ns.BookSeed(adv) or 0) end)
            plan = okP and type(got) == "table" and got or nil
        end
        local okR, lines = pcall(ns.RaidPlanHints, adv, plan)
        return okR and lines or nil
    end
    local Plan = ns.narratorPlan
    if type(adv) ~= "table" or not (Plan and Plan.Build and Plan.Hints) then return nil end
    read = read or M.Read(adv)
    local seed = ns.BookSeed and ns.BookSeed(adv) or 0
    local ok, plan = pcall(Plan.Build, read, seed)
    if not ok or type(plan) ~= "table" then return nil end
    local okH, lines = pcall(Plan.Hints, plan, read)
    return okH and lines or nil
end

ns.RegisterLogHeader(30, function(adv)
    if type(adv) ~= "table" then return nil end
    local ok, read = pcall(M.Read, adv)
    if not ok or type(read) ~= "table" then return nil end
    local out = {}
    for _, l in ipairs(ns.LogOn("chat") and M.Notes(adv, read) or {}) do out[#out + 1] = l end
    for _, l in ipairs(M.PlanHints(adv, read) or {}) do out[#out + 1] = l end
    return #out > 0 and out or nil
end)
