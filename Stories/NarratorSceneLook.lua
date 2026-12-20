-- Retold - NarratorSceneLook.lua (1.4.0, Wave 0 split of NarratorScenes.lua, no change)
-- What the book knows of its own sentences, handed to Scenes.Settle (Scenes.Look).
local _, ns = ...
local Scenes = ns.narratorScenes
local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- What the book knows of its own sentences, for Scenes.Settle: the lines
-- it quoted (pen.quoted: who, when, how much they landed), the lords of
-- the run, the best prize (the one Page 2 puts first, R.BestItem), the
-- errands it told (pen.errandsTold) and the run's lines for the steps in
-- growing (the tale's own Tale.LevelTiers). Data only.
function Scenes.Look(pen, read, adv)
    local Talk, E, R = ns.narratorTalk, ns.narratorErrands, ns.narrator
    local H = read.happened or {}
    local falls = {}
    for _, d in ipairs(H.deaths or {}) do falls[#falls + 1] = tonumber(d.t) end
    for _, w in ipairs(H.wipes or {}) do falls[#falls + 1] = tonumber(w.t) end
    local told, names = pen.errandsTold or {}, {}
    -- (1.3: the new Page 1 reads the run and words through the book's pen)
    local look = { lords = {}, pen = pen, read = read, adv = adv }
    -- (12 Dec) the errands past the day's first few (Plan.ERRANDS_TOLD):
    -- the only bookkeeping a raised road floor still lets go (Settle)
    local first = ns.narratorPlan and ns.narratorPlan.ERRANDS_TOLD or 3
    if read.world and #told > first then
        look.lateErrands = {}
        for i = first + 1, #told do look.lateErrands[Trim(tostring(told[i].s or ""))] = true end
    end
    -- (12 Dec) the lords Page 1 must name: the last one brought down, and
    -- every one that threw them back
    look.keyLords = {}
    for _, b in ipairs(R.Bosses(read.events or {})) do look.lords[#look.lords + 1] = b.foe end
    if not read.world and ns.narratorPlan and ns.narratorPlan.MustName then
        for _, foe in ipairs(ns.narratorPlan.MustName(read.events)) do look.keyLords[foe] = true end
    end
    -- (12 Dec) on the open road a foe with a name of its own is one of them
    local W = ns.NarratorWords and ns.NarratorWords()
    if read.world and W and type(W.named) == "table" then
        local named = {}
        for foe in pairs(W.named) do named[#named + 1] = foe end
        table.sort(named)
        for _, foe in ipairs(named) do look.lords[#look.lords + 1] = foe end
    end
    -- a hard run keeps two lines someone said on Page 1 (Scenes.Settle)
    local hardWords = false
    for _, ex in ipairs(read.exchanges or {}) do if ex.friction then hardWords = true end end
    look.hard = #(H.wipes or {}) > 0 or #(H.deaths or {}) >= 3 or hardWords
    local best = R.BestItem(adv)
    look.prize = best and best.name or nil
    -- (the quoted lines a sentence holds: a quote is the same words, or
    -- begins with them where the book set a closing mark)
    local function Lines(sentence)
        local out = {}
        for q in sentence:gmatch('"([^"]*)"') do
            for _, g in ipairs(pen.quoted or {}) do
                local t = tostring(g.text or "")
                if t ~= "" and (q == t or q:sub(1, #t) == t or (#t >= 8 and q:find(t, 1, true))) then out[#out + 1] = g end
            end
        end
        return out
    end
    function look.Said(sentence)
        local list = Lines(sentence)
        if #list == 0 then return nil end
        local info = { errands = {} }
        for _, g in ipairs(list) do
            local u = g.u or {}
            local n = Talk.Spark(u)
            if not info.spark or n > info.spark then info.spark = n end
            if u.parting then info.late = true end
            -- (1.2, W3: the line of the walk back that the way back sets up)
            if u.runbackPin then info.runback = true end
            for _, ft in ipairs(falls) do
                local d = ft - (tonumber(u.tEnd or u.t) or -1e9)
                if d >= 0 and d <= Scenes.SETUP_FALL then info.sets = true end
            end
            for _, e in ipairs(told) do
                if e.q then
                    names[e.q] = names[e.q] or E.Names(e.q)
                    if E.About(e.q, u.text, names[e.q]) then info.errands[e.q] = true end
                end
            end
        end
        return info
    end
    function look.Payoff(sentence)
        local plain = ns.StripColors(sentence)
        local q
        for _, e in ipairs(told) do
            if e.s ~= "" and plain:find(ns.StripColors(e.s), 1, true) then q = e.q end
        end
        return q
    end
    -- (read.events are the run's own lines as the tale reads them, R.Events)
    function look.Levels(scenes)
        local Tl = ns.tale
        if Tl and Tl.LevelTiers then Tl.LevelTiers(adv, scenes, read.events or {}, pen.voice == 2) end
    end
    return look
end

