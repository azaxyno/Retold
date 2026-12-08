-- Retold - StoryNotes.lua (0.8.3)
-- "Story notes:" in the Full Log's header: the moments the built-in
-- writer found in the run's own talk (NarratorMoments.lua), so an AI that
-- tells the run is pointed at what matters too. One reading, two writers.
--  * the lines that landed (a laugh, a quick comeback, a line the next
--    minute proved wrong, an in-character line), cleaned, never a swear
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

local NOTES_MAX = 8

local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end

local function Quote(u, P)
    local q = S.Tidy(u.text, P.Cap)
    if not q or S.HasSwear(q) then return nil end
    q = q:gsub("%[([^%]]+)%]", "%1")
    if #q > 120 then q = q:sub(1, 117):gsub("%s+%S*$", "") .. "..." end
    return "\"" .. q .. "\""
end

local function At(u) return u.clock and ("[" .. u.clock .. "] ") or "" end

-- The notes of one run as plain lines (nil when there are none)
function M.Notes(adv)
    if type(adv) ~= "table" then return nil end
    local read = M.Read(adv)
    local P, H = read.people, read.happened
    -- the clock time of each line, from its event
    for _, u in ipairs(read.utts) do
        u.clock = u.clock or (u.i and read.events[u.i] and read.events[u.i].clock)
    end
    local out, used = {}, {}
    local function Add(line) if #out < NOTES_MAX then out[#out + 1] = "- " .. line end end
    local function Line(u, why)
        if used[u] then return end
        local q = Quote(u, P)
        if not q then return end
        used[u] = true
        Add(At(u) .. why .. ": " .. First(u.who) .. " " .. q)
    end
    -- the falls first: what was said about why
    for _, grp in ipairs(H.groups) do
        local why = {}
        for _, u in ipairs(grp.after or {}) do
            if u.picked and not u.throwaway and (u.act == "ownup" or u.act == "think" or u.act == "forgot") then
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
    -- the names the talk kept coming back to
    for _, th in ipairs(read.threads or {}) do
        if th.named and th.word then Add("The talk kept coming back to " .. th.word) end
    end
    if #out == 0 then return nil end
    table.insert(out, 1, "Story notes (from the party's own talk; quotes cleaned, never print swearing):")
    return out
end

ns.RegisterLogHeader(30, function(adv)
    if not ns.LogOn("chat") then return nil end
    return M.Notes(adv)
end)
