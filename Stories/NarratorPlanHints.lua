-- Retold - NarratorPlanHints.lua (1.4.0, Wave 0 split of NarratorPlan.lua, no change)
-- The plan told to an AI: the shape hints, the guard and the plain-lines description.
local _, ns = ...
local Plan = ns.narratorPlan
local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end


-- A plan in a few plain lines, for the evaluation tool and the tests
-- (phase 5) The plan in a few plain lines for the Full Log's header
-- (StoryNotes.lua), so an AI that tells the run zooms in where the
-- built-in book does: the shape, the moments told in full with their
-- clock time, the lords summed up in a line, and what the log cannot
-- know. Facts and pointers only; no wording of the story.
Plan.SHAPE_HINT = {
    clean_sweep = "clean_sweep (the place was cleared with no great setback: the climax is the last lord)",
    gritty_comeback = "gritty_comeback (a wipe or a failed try, then the place cleared after it: the setback and the comeback are the story)",
    unfinished_delve = "unfinished_delve (they left with the place still standing: end on that, never on a victory)",
    social_or_errand_road = "social_or_errand_road (a day on the open road: the talk and the people lead, the errands and fights are the way)",
    note = "note (a short, thin outing: a few plain paragraphs in one chapter, nothing dressed up)",
}
Plan.HINT_GUARD = "Only what the log holds: it has no other player's spells or moves, so never invent them, nor weather; "
    .. "the light is only what \"Time of day:\" says; chants and lines in another tongue stay as they were said."
local SPOT_WORDS = { wipe = "the wipe", closeCall = "a close call", fellAgain = "down again", fall = "a fall",
    finalBoss = "the last lord", tries = "beaten on a later try", longest = "the longest fight", reset = "a failed try",
    friction = "hard words", rp = "talk in character", laugh = "a line that landed", chant = "a chant", counsel = "the party talking it through",
    cheer = "the cheering", runback = "the party talking on the way back after the wipe", qa = "a quick question and a flat answer" }
function Plan.Hints(plan, read)
    if type(plan) ~= "table" then return nil end
    local events = read and read.events or {}
    local function Clock(m)
        local ex = m.kind == "exchange" and m.ref or nil
        local u = ex and ex.utts and ex.utts[1]
        local e = u and u.i and events[u.i]
        if not (e and e.clock) then
            for _, x in ipairs(events) do
                if (tonumber(x.t) or -1) >= (m.kind == "boss" and m.t or m.from) and x.clock then e = x break end
            end
        end
        return e and e.clock and ("[" .. e.clock .. "] ") or ""
    end
    local function What(m)
        local words = SPOT_WORDS[m.why] or m.why
        if m.kind == "boss" or m.kind == "reset" then return tostring(m.ref.foe) .. (m.why ~= "boss" and (", " .. words) or "") end
        if m.kind == "fall" then
            local d = m.ref.deaths and m.ref.deaths[1]
            if m.why == "wipe" or not (d and d.who) then return words end
            return First(d.who) .. ", " .. words
        end
        if m.kind == "save" then return First(m.ref.who) .. " pulled back from the edge" end
        if m.kind == "exchange" then
            local ex = m.ref
            return words .. ((m.why == "chant" and ex.reply) and " and its answer" or "")
        end
        return words
    end
    local out = { "Story plan (how the built-in book shapes this run: zoom in on the spotlights, sum up the rest):" }
    out[#out + 1] = "- Shape: " .. (Plan.SHAPE_HINT[plan.archetype] or tostring(plan.archetype))
    local spots = {}
    for _, m in ipairs(plan.spots or {}) do spots[#spots + 1] = m end
    table.sort(spots, function(a, b) if a.from ~= b.from then return a.from < b.from end return a.seq < b.seq end)
    local told, isSpot = {}, {}
    for i, m in ipairs(spots) do
        isSpot[m] = true
        if i <= 3 then told[#told + 1] = Clock(m) .. What(m) end
    end
    if #told > 0 then out[#out + 1] = "- Spotlights: " .. table.concat(told, "; ") end
    -- (what was said that is worth its own words and is no spotlight)
    local said = {}
    for _, m in ipairs(plan.moments or {}) do
        if m.kind == "exchange" and not isSpot[m] and #said < 2 and (m.why == "chant" or m.why == "friction" or m.why == "laugh" or m.why == "rp" or m.why == "runback" or m.why == "qa") then
            said[#said + 1] = Clock(m) .. What(m)
        end
    end
    if #said > 0 then out[#out + 1] = "- Also worth their own words: " .. table.concat(said, "; ") end
    -- (1.1.0) what one voice kept doing, and the way back: facts only
    local VOICE_WORDS = { leading = "gave most of the orders", lost = "asked the way again and again",
        hurrying = "kept pressing the others to hurry", mana = "called for mana more than once" }
    for _, th in ipairs(plan.voices or {}) do
        local e = th.lastU and th.lastU.i and events[th.lastU.i]
        local at = e and e.clock and (" (last at " .. e.clock .. ")") or ""
        out[#out + 1] = "- Through the run: " .. First(th.who) .. " " .. (VOICE_WORDS[th.kind] or th.kind) .. at
            .. (th.answered and "; one answer in character follows it, tell the two together" or "")
    end
    if plan.wayBack then
        out[#out + 1] = "- After the wipe the player's own way back went by " .. table.concat(plan.wayBack.places, ", then ")
            .. " (the others' way is not logged: never say who took the shortcut)"
    end
    local groups = {}
    for _, g in ipairs(plan.montages or {}) do
        local names = {}
        for _, k in ipairs(g.kills or {}) do names[#names + 1] = tostring(k.foe) end
        if #names > 0 then groups[#groups + 1] = table.concat(names, ", ") end
    end
    if #groups > 0 then out[#out + 1] = "- Routine bosses, one line or a quick montage for each group: " .. table.concat(groups, "; ") end
    -- (1.1.0: a dungeon run again after an earlier book of it: what
    -- changed, as the built-in book opens on it; NarratorRaidReturn.lua)
    local RR = ns.narratorRaidReturn
    if RR and RR.Hints and read and type(read.adv) == "table" and read.adv.kind == "dungeon" then
        local okR, back = pcall(RR.Hints, read.adv)
        for _, line in ipairs(okR and type(back) == "table" and back or {}) do out[#out + 1] = line end
    end
    out[#out + 1] = "- " .. Plan.HINT_GUARD
    return out
end

function Plan.Describe(plan)
    local out = { "archetype=" .. tostring(plan.archetype) .. (plan.lean and (" lean=" .. plan.lean) or "") .. " full=" .. tostring(plan.full) }
    for _, m in ipairs(plan.moments) do
        local what = (m.kind == "boss" or m.kind == "reset") and tostring(m.ref.foe) or (m.kind == "exchange" and m.ref.intent) or m.why
        out[#out + 1] = string.format("moment t=%d %s/%s w=%d %s%s", m.t, m.kind, m.why, m.weight, m.mode, what and (" " .. what) or "")
    end
    for _, a in ipairs(plan.acts or {}) do
        local t = a.title or {}
        out[#out + 1] = string.format("act %s from=%d title=%s", a.key, a.from, tostring(t.boss or t.key or t.place or "-"))
    end
    for i, g in ipairs(plan.montages or {}) do
        local names = {}
        for _, k in ipairs(g.kills) do names[#names + 1] = k.foe end
        out[#out + 1] = "montage " .. i .. ": " .. table.concat(names, ", ")
    end
    for _, leg in ipairs(plan.legs or {}) do
        out[#out + 1] = string.format("leg %s fights=%d foes=%s", tostring(leg.place), leg.fights, table.concat(leg.foes, ", "))
    end
    for _, sp in ipairs(plan.apart or {}) do out[#out + 1] = ns.narratorMeanwhile.Describe(sp) end
    for _, th in ipairs(plan.voices or {}) do out[#out + 1] = ns.narratorVoices.Describe(th) end
    if plan.wayBack then out[#out + 1] = "wayback " .. tostring(plan.wayBack.place) .. " t=" .. plan.wayBack.t end
    for i, ex in ipairs(plan.asides or {}) do
        out[#out + 1] = "aside " .. i .. ": " .. tostring(ex.intent) .. " (" .. #ex.utts .. " lines)"
    end
    -- the chronicler's fall-line slots (voice 2 only; plan.frame is never set otherwise)
    local slots = plan.frame and ns.narratorFalls and ns.narratorFalls.DescribeSlots(plan)
    if slots then out[#out + 1] = slots end
    return out
end
