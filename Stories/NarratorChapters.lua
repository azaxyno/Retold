-- Retold - NarratorChapters.lua (1.0: split out of NarratorTale.lua)
-- The built-in writer cuts the tale's paragraphs into chapters and finds
-- what each is about (its best short line, a boss, a wipe, a place, the
-- one its errands were for); Narrator.lua names them. Data only, local.
-- 1.1.0: a delve is cut where the story plan's acts turn (the gathering,
-- the way in, the setback or the shift, the climax: NarratorPlan.lua),
-- and each chapter carries its act's title; the open road keeps its
-- chapters by place and weight.
local _, ns = ...
local Tale = ns.narratorTale

-- (12 Dec) a line of chat shorthand ("gz maren", "ty all", "brb") is
-- told where it was said, but never names a chapter
Tale.CHAT_SHORTHAND = { gz = true, grats = true, gratz = true, grz = true, ty = true, thx = true, tyvm = true, lol = true, lmao = true,
    brb = true, afk = true, oom = true, gg = true, wp = true, np = true, kk = true, ok = true, k = true, inc = true, pls = true, plz = true }
function Tale.ChatShorthand(text)
    for w in tostring(text or ""):lower():gmatch("[%a']+") do
        if Tale.CHAT_SHORTHAND[w] then return true end
    end
    return false
end

-- The paragraphs cut into chapters of about the same weight. A wipe
-- opens a chapter; a chapter ends after a boss, not in the middle of a
-- scene. (The open road, and a book with no plan.)
local function ByWeight(blocks, max, world)
    local total = 0
    for _, b in ipairs(blocks) do total = total + #b.s end
    local want = math.max(1, math.min(max or 5, math.floor(total / 9) + 1))
    local ideal = total / want
    local chapters = { { blocks = {}, weight = 0 } }
    local left = total
    for i, b in ipairs(blocks) do
        local ch = chapters[#chapters]
        local prev = blocks[i - 1]
        local w = #b.s
        local arc
        for k = i - 1, 1, -1 do
            if blocks[k].kind ~= "shot" then arc = blocks[k].arc break end
        end
        local boundary = (b.kind == "fall" and b.wipe and not b.second) or (prev and prev.kind == "boss" and prev.killed and b.kind ~= "boss")
            or (world and (b.kind == "place" or b.place)) or (b.kind == "end" and ch.weight >= ideal * 0.9)
        -- (1.0: the gathering ends where they went in, and the way home
        -- begins a chapter of its own)
        if b.chapterStart and ch.weight > 0 then
            ch = { blocks = {}, weight = 0 }
            chapters[#chapters + 1] = ch
        elseif #chapters < want and ch.weight > 0 and b.kind ~= "shot" and left >= math.min(4, ideal * 0.5) and not b.second
            and not (b.arc and b.arc == arc)
            and ((boundary and ch.weight >= ideal * 0.6) or ch.weight >= ideal * 1.3) and not (b.kind == "end" and not boundary) then
            ch = { blocks = {}, weight = 0 }
            chapters[#chapters + 1] = ch
        end
        ch.blocks[#ch.blocks + 1] = b
        ch.weight = ch.weight + w
        left = left - w
    end
    -- a last chapter with next to nothing in it joins the one before
    if #chapters > 1 and chapters[#chapters].weight <= 2 and not (chapters[#chapters].blocks[1] or {}).chapterStart then
        local last = table.remove(chapters)
        for _, b in ipairs(last.blocks) do table.insert(chapters[#chapters].blocks, b) end
        chapters[#chapters].weight = chapters[#chapters].weight + last.weight
    end
    return chapters
end

-- 1.1.0: the paragraphs cut where the plan's acts turn. A paragraph
-- belongs to the act its moment falls in (a boss's shout may come before
-- its room: the kill decides); a picture stays with the paragraph before
-- it; the way in and the way home still open chapters of their own. An
-- act with next to nothing told in it joins its neighbour.
local function ByActs(blocks, plan)
    local chapters = {}
    local ch
    local function New(act, start)
        ch = { blocks = {}, weight = 0, act = act, forced = start }
        chapters[#chapters + 1] = ch
    end
    for _, b in ipairs(blocks) do
        local act = plan.ActAt(b.at or b.t)
        if not ch then
            New(act, b.chapterStart)
        elseif b.kind == "shot" or b.second then
            -- (stays where it is)
        elseif b.chapterStart and ch.weight > 0 then
            New(b.kind == "end" and ch.act or act, true)
        elseif b.kind ~= "end" and act ~= ch.act and act and (not ch.act or act.n > ch.act.n) then
            if ch.weight > 0 then New(act) else ch.act = act end
        end
        ch.blocks[#ch.blocks + 1] = b
        ch.weight = ch.weight + #b.s
        if b.title == "chapter.home" then ch.home = true end
    end
    -- an act with next to nothing in it: into the next one (the last one
    -- into the one before), unless it is the way in or the way home
    -- (the first chapter also carries the book's opening: it stays when
    -- anything at all is told in it)
    local n = 1
    while n <= #chapters and #chapters > 1 do
        local c = chapters[n]
        if c.weight <= (n == 1 and 0 or 1) and not c.home then
            local into = chapters[n + 1] or chapters[n - 1]
            local front = chapters[n + 1] ~= nil
            for k, b in ipairs(c.blocks) do
                if front then table.insert(into.blocks, k, b) else into.blocks[#into.blocks + 1] = b end
            end
            into.weight = into.weight + c.weight
            table.remove(chapters, n)
        else
            n = n + 1
        end
    end
    for _, c in ipairs(chapters) do
        c.title = not c.home and c.act and c.act.title or nil
    end
    return chapters
end

-- =========================================================
-- Tale.Chapters(blocks, max, world, plan) ->
--   { { blocks = {...}, title (the act's), gem, wipe, boss, place, ... } }
-- =========================================================
function Tale.Chapters(blocks, max, world, plan)
    local chapters
    if plan and not world and #(plan.acts or {}) > 0 and (max or 5) > 1 then chapters = ByActs(blocks, plan)
    else chapters = ByWeight(blocks, max, world) end
    -- what each chapter is about
    for n, ch in ipairs(chapters) do
        local gem, wipe, boss, place, fallOf, talk, other = nil, false, nil, nil, nil, 0, 0
        for _, b in ipairs(ch.blocks) do
            for _, g in ipairs(b.gems or {}) do
                local words = select(2, g.text:gsub("%S+", ""))
                -- the best short line: one said about a fall first, then the longest
                local rank = (b.kind == "fall" and 10 or 0) + words
                if words >= 2 and words <= 4 and not Tale.ChatShorthand(g.text) and (not gem or rank > gem.rank) then
                    -- (1.0: who said it and around what, for the back cover)
                    gem = { text = g.text, rank = rank, u = g.u, fall = b.kind == "fall", wipe = b.wipe,
                        before = b.kind == "fall" and g.u and tonumber(g.u.t) and g.u.t < (tonumber(b.t) or 0) or nil }
                end
            end
            if b.wipe then wipe = true end
            if b.kind == "fall" and not fallOf then fallOf = b.fallOf end
            if b.kind == "boss" and b.killed then boss = b.foe end
            if b.place and not place then place = b.place end
            if b.giver and not ch.giver then ch.giver = b.giver end
            if b.title and not ch.named then ch.named = b.title end
            if b.kind == "talk" then talk = talk + #b.s elseif b.kind ~= "shot" then other = other + #b.s end
        end
        ch.gem, ch.wipe, ch.boss, ch.place, ch.fallOf = gem and gem.text, wipe, boss, place, fallOf
        ch.gemOf = gem
        ch.talky = talk > other * 2
        ch.first, ch.final = n == 1, n == #chapters
    end
    return chapters
end
