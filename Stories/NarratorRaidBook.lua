-- Retold - NarratorRaidBook.lua (1.2, split from NarratorRaidRealize.lua)
-- The raid night's book: its title and covers, the composing of the
-- chapters from the plan (RZ.Compose), the facts of a night (RZ.Facts),
-- the hour it ended (RZ.EndHour) and the book writer that ns.BuildBook
-- asks (RZ.Book). Moved out of NarratorRaidRealize.lua whole; nothing in
-- it changed. Local only.
local _, ns = ...
local Tale = ns.narratorTale
local Scenes = ns.narratorScenes
local RP = ns.narratorRaidPlan
local RT = ns.narratorRaidTalk
local RZ = ns.narratorRaidRealize
local Q = ns.narratorRaidQuill   -- NarratorRaidQuill.lua
local C, First, Friends, GOLD, Inside, Lang, MUTED, NewQuill, Num, Quote = Q.C, Q.First, Q.Friends, Q.GOLD, Q.Inside, Q.Lang, Q.MUTED, Q.NewQuill, Q.Num, Q.Quote
local Z = ns.narratorRaidTell   -- NarratorRaidRealize.lua
local ActTitle, Attendance, Ending, TellAct = Z.ActTitle, Z.Attendance, Z.Ending, Z.TellAct

-- ---------------------------------------------------------------
-- The title and the covers
-- ---------------------------------------------------------------
local function Title(q, o)
    local plan, raid = q.plan, q.raid
    local most = ns.BOOK_TITLE_MAX or 24
    local place = tostring(raid.place or "The Place")
    local b = plan.climaxBoss or plan.wall
    local lord = b and type(b.name) == "string" and b.name ~= "" and b.name or nil
    local fit = {}
    for _, tpl in ipairs(Lang(ns.NARRATOR_BANKS.raid and ns.NARRATOR_BANKS.raid.TITLES)[o.quiet and "none" or (plan.hard and "the_hard_visit" or tostring(plan.archetype))] or {}) do
        local needsLord = tpl:find("{lord}", 1, true)
        local killed = b and b.killed
        -- (a lord "falls" in a title only when it fell)
        if not (needsLord and (not lord or (tpl:find("Fall", 1, true) and not killed))) then
            local t = tpl:gsub("^{place}", place):gsub("^{lord}", lord or ""):gsub("{place}", Inside(place)):gsub("{lord}", Inside(lord or ""))
            if #t <= most then fit[#fit + 1] = t end
        end
    end
    local pick = fit[1] or place
    if ns.UniqueBookTitle then return ns.UniqueBookTitle(pick, o.taken or {}, fit) end
    return pick
end

local function Covers(q, friends, quiet)
    local pen, plan = q.pen, q.plan
    local names = {}
    for i, n in ipairs(friends) do
        if i > RZ.FRIENDS then break end
        names[#names + 1] = First(n)
    end
    local list = #friends > RZ.FRIENDS and (table.concat(names, ", ") .. " and others besides") or q.W.List(names)
    local slots = q.Slots({ me = First(q.me), friends = list })
    local short = {}
    for i = 1, math.min(RZ.COVER_FRIENDS, #names) do short[i] = names[i] end
    local cover = #friends > 0 and q.Say("cover.circle", { circle = true }, q.Slots({ me = First(q.me), friends = q.W.List(short) }))
        or q.Say("cover.alone", { noCircle = true }, slots)
    local arch = quiet and "none" or tostring(plan.archetype)
    local bits = { q.Say("back." .. arch, { back = true, [arch] = true }, slots) }
    if #friends > 0 then bits[#bits + 1] = q.Say("back.friends", { circle = true }, slots) end
    return cover, table.concat(bits, " ")
end

-- ---------------------------------------------------------------
-- RZ.Compose
-- ---------------------------------------------------------------
function RZ.Compose(raid, plan, o)
    if type(raid) ~= "table" or type(plan) ~= "table" then return nil end
    o = o or {}
    o.seed = Num(o.seed, plan.seed or 0)
    -- a night on which no lord was met is one short act of its own (the
    -- plan keeps none: its ledger and its linter read it as it is)
    local acts = type(plan.acts) == "table" and plan.acts or {}
    local quiet = #acts == 0
    if quiet then acts = { { n = 1, key = "act.none", from = 0, to = Num(raid.secs, 0), bosses = {}, quiet = true } } end
    o.acts, o.quiet = acts, quiet
    local q = NewQuill(raid, plan, o)
    local friends = Friends(q)
    local total = #(raid.journal or {})
    if total == 0 then total = Num(raid.totalBosses, 0) end
    -- (a set made stronger or whole away from the halls since the last
    -- night: one quiet sentence of the opening, the strongest of them)
    for _, ms in ipairs(type(raid.pendingMilestones) == "table" and raid.pendingMilestones or {}) do
        if type(ms) == "table" and (ms.kind == "full" or (ms.kind == "bonus" and not o.away)) then o.away = ms.kind end
    end
    local state = { o = o, friends = friends, doneSaid = {}, used = {}, struggled = {}, key = {}, lastAct = {}, total = total, quiet = quiet,
        attendance = Attendance(q, acts), talk = RT and RT.Pick(raid, plan, acts) or {} }
    for _, act in ipairs(acts) do
        for _, b in ipairs(act.bosses) do state.lastAct[b] = act end
    end
    -- the one call of the raid's leader the book tells (the heaviest the
    -- plan weighed that is fit to quote), before the lord it came before;
    -- and the recorder's set, where it came together
    local function ActAt(t)
        local at = acts[1]
        for _, a in ipairs(acts) do if t >= a.from then at = a end end
        return at
    end
    for _, m in ipairs(plan.moments or {}) do
        local quote = m.kind == "raidCallout" and Quote(m.quote)
        -- (12 Dec) a call to go again before any try was lost is not told
        if quote and RT.Retry(m.quote.text) and not RT.LostBefore(raid, plan, m.t) then quote = nil end
        if quote then
            local t = Num(m.t, 0)
            state.callout = { quote = quote, t = t }
            -- (12 Dec) a call to go again, said between the tries on a
            -- lord, is told with that lord's tries
            if RT.Retry(m.quote.text) then
                for _, b in ipairs(plan.visited or {}) do
                    if b.wipes > 0 and t >= Num(b.t, 0) and t <= Num(b.tEnd, Num(b.t, 0)) then state.callout.during = b break end
                end
            end
            for _, b in ipairs(plan.visited or {}) do
                if state.callout.during then break end
                if t > 0 and Num(b.t, 0) >= t then state.callout.before = b break end
            end
            if not state.callout.before and not state.callout.during then state.callout.act = t > 0 and ActAt(t) or acts[#acts] end
            break
        end
    end
    for _, ms in ipairs(type(raid.setMilestones) == "table" and raid.setMilestones or {}) do
        if type(ms) == "table" and (ms.kind == "bonus" or ms.kind == "full") and type(ms.setName) == "string" and ms.setName ~= "" then
            local t = Num(ms.t, nil)
            local grind = ms.kind == "full" and type(raid.setGrindEnd) == "table" and raid.setGrindEnd.setName == ms.setName and raid.setGrindEnd or nil
            state.set = { kind = ms.kind, setName = ms.setName, t = t or 0, act = t and ActAt(t) or acts[#acts], grind = grind }
            break
        end
    end
    -- a night on which nobody fell at all, and whether a friend left early
    -- (12 Dec) the last lord that fell that night
    for _, b in ipairs(plan.visited or {}) do if b.killed then state.finalLord = b end end
    state.clean = true
    for _, b in ipairs(plan.visited or {}) do
        if b.wipes > 0 or Num(b.companyDeaths, 0) > 0 or #b.innerFalls > 0 then state.clean = false end
    end
    for _, a in pairs(type(raid.innerAttendance) == "table" and raid.innerAttendance or {}) do
        if type(a) == "table" and a.leaveT then state.left = true end
    end
    -- (the covers first: they name people by the first name, in no ink,
    -- before the book's own first naming of them)
    local title = Title(q, o)
    local cover, back = Covers(q, friends, quiet)
    local chapters = {}
    for k, act in ipairs(acts) do chapters[k] = TellAct(q, act, k, state) end
    Ending(q, chapters[#chapters], state)

    local out = {}
    local place = tostring(raid.place or "The Place")
    out[#out + 1] = C(GOLD, "Title: " .. title)
    out[#out + 1] = C(MUTED, place .. (o.duration and (" | " .. o.duration) or ""))
    local party = { q.me }
    for _, n in ipairs(friends) do party[#party + 1] = n end
    out[#out + 1] = C(MUTED, "Date: " .. tostring(o.date or "-") .. (#party > 1 and (" | Party: " .. table.concat(party, ", ")) or ""))
    out[#out + 1] = C(MUTED, ns.BOOK_LABEL or "")
    if cover then out[#out + 1] = C(MUTED, "Cover: " .. cover) end
    if back and back ~= "" then out[#out + 1] = C(MUTED, "Back cover: " .. back) end
    out[#out + 1] = ""
    local spans, page = {}, {}
    for i, ch in ipairs(chapters) do
        out[#out + 1] = C(GOLD, "Chapter " .. i .. ": " .. ch.head)
        out[#out + 1] = "[emblem:" .. ch.emblem .. "]"
        local sc = { head = ch.head, pri = ch.pri, paras = {} }
        for _, p in ipairs(ch.paras) do
            out[#out + 1] = Tale.Unmark(p.text)
            spans[#spans + 1] = { math.floor(p.t0), math.floor(math.max(p.t0, p.t1)) }
            sc.paras[#sc.paras + 1] = { text = p.text, rank = p.rank, weight = p.weight, t0 = math.floor(p.t0), t1 = math.floor(math.max(p.t0, p.t1)),
                soul = p.soul, fill = p.fill }
        end
        page[#page + 1] = sc
        out[#out + 1] = ""
    end
    -- Page 1: the acts as its scenes, under their headings, inside the
    -- plan's budget (a scene cut in two takes a heading no act has)
    local words = 0
    for _, ch in ipairs(chapters) do
        for _, p in ipairs(ch.paras) do words = words + Scenes.Words(Tale.Unmark(p.text)) end
    end
    local b = plan.budget or {}
    if quiet then b = { floor = 0, lo = RP.BUDGET.short.lo, hi = RP.BUDGET.short.hi, scenesMin = 1, scenesMax = 2 } end
    -- Page 1 is a share of its book, but never cut below the middle of
    -- the plan's own target (240 to 320 words, or 160 to 240) while the
    -- book holds that much: a shorter book is shown whole, like a note
    local lo, hi = Num(b.lo, Num(b.floor, 0)), Num(b.hi, 320)
    local most = math.min(hi, math.max(math.floor(words * RZ.SHARE + 0.5), math.min(words, math.floor((lo + hi) / 2))))
    b.max, b.min = most, math.min(most, lo)
    -- (12 Dec, regression of c983a26: lords dropped from Page 1) what
    -- Page 1 must hold: every lord named once, the last one and every one
    -- that threw them back before anything said
    local look = { lords = {}, keyLords = {}, hard = not state.clean }
    for _, v in ipairs(plan.visited or {}) do
        local name = type(v.name) == "string" and ns.StripColors(v.name) or nil
        if name and name ~= "" then
            look.lords[#look.lords + 1] = name
            if v.wipes >= 1 or v == state.finalLord then look.keyLords[name] = true end
        end
    end
    local scenes = Scenes.Build(page, { budget = { min = b.min, max = b.max, scenesMin = b.scenesMin or 2, scenesMax = b.scenesMax or 4 } }, function(isLast)
        return ActTitle({ key = quiet and "act.none" or (isLast and "act.dawn" or "act.deep") }, state.used, o.endHour)
    end, nil, look)

    -- the footer, as the story templates write it (counts live here)
    local killed, wipes, deaths = 0, 0, 0
    for _, b in ipairs(plan.visited or {}) do
        if b.killed then killed = killed + 1 end
        wipes = wipes + (b.wipes or 0)
        deaths = deaths + Num(b.companyDeaths, 0) + #(b.innerFalls or {})
    end
    out[#out + 1] = C(MUTED, string.format("Bosses: %d | Wipes: %d | Deaths: %d", killed, Num(o.wipes, wipes), deaths))
    if o.code then out[#out + 1] = C(MUTED, "Run ID: " .. tostring(o.code)) end
    return table.concat(out, "\n"), spans, scenes, { title = title, chapters = chapters, friends = friends, me = q.me }
end

-- ---------------------------------------------------------------
-- From a saved night
-- ---------------------------------------------------------------
-- the planner's facts of a saved run, with what the words need on top:
-- each lord's name where the run kept one (bossInfo is keyed by the
-- encounter's own name), the recorder, the place
function RZ.Facts(adv)
    local raid = RP and RP.Facts and RP.Facts(adv)
    if not raid then return nil end
    raid.me = raid.me or adv.char
    raid.place = adv.instanceName or raid.place or adv.title
    local names = {}
    for name, info in pairs(type(adv.bossInfo) == "table" and adv.bossInfo or {}) do
        if type(name) == "string" and type(info) == "table" and info.encounter then names[tostring(info.encounter)] = name end
    end
    -- (the place's own list of lords saved with the night, raidBosses,
    -- stands in when the planner's facts carry no journal; a lord's own
    -- saved name and times come first)
    local saved = type(adv.raidBosses) == "table" and adv.raidBosses or {}
    if #raid.journal == 0 and #saved > 0 then
        raid.journal = {}
        for i, j in ipairs(saved) do
            if type(j) == "table" then raid.journal[#raid.journal + 1] = { encId = j.encId, name = j.name, wing = j.wing, order = i, locked = j.locked } end
        end
    end
    raid.totalBosses = raid.totalBosses or tonumber(adv.totalBosses)
    -- (the end of a set's long wait, Recording/SetGrind.lua)
    raid.setGrindEnd = type(adv.setGrindEnd) == "table" and adv.setGrindEnd or nil
    -- what friends said, and when the tries were lost (never saved: read
    -- from the night's own log each time the book is made)
    if RT and RT.FromRun then raid.talk, raid.marks = RT.FromRun(adv) end
    for _, j in ipairs(raid.journal) do
        if type(j.name) == "string" and j.encId ~= nil and not names[tostring(j.encId)] then names[tostring(j.encId)] = j.name end
    end
    local raw = type(adv.bosses) == "table" and adv.bosses or {}
    for _, b in ipairs(raid.bosses) do
        local r = raw[b.encId] or raw[tostring(b.encId)]
        b.name = b.name or names[tostring(b.encId)]
        if b.name and ns.SafeStr then b.name = ns.SafeStr(b.name) end
        if not b.tEnd and type(r) == "table" and tonumber(r.lastT) then b.tEnd = tonumber(r.lastT) end
    end
    return raid
end

-- the hour, by the recorder's own clock, at which the night ended; nil
-- when the run kept no end
function RZ.EndHour(adv)
    local t = type(adv) == "table" and tonumber(adv.endTime) or nil
    if not t or t <= 0 or not date then return nil end
    local ok, h = pcall(date, "%H", t)
    return ok and tonumber(h) or nil
end

function RZ.Book(adv)
    if type(adv) ~= "table" or not adv.isRaid or adv.legacyRaid then return nil end
    local raid = RZ.Facts(adv)
    if not raid then return nil end
    local seed = ns.BookSeed and ns.BookSeed(adv) or 0
    local plan = RP.Build(raid, seed)
    if not plan then return nil end
    -- (the Return's words by sentence, so Page 1 takes them whole)
    local RR = ns.narratorRaidReturn
    local opening
    local d = RR and RR.ForRun and RR.ForRun(adv)
    if d and RR.Opening then
        local words, parts = RR.Opening(d, { place = d.place, crowd = plan.crowd, seed = seed })
        opening = (type(parts) == "table" and #parts > 0) and parts or words
    end
    local mine = ns.StoryForRun and adv.id and ns.StoryForRun(adv.id)
    local dur = ns.GetRunDuration and ns.FormatDuration and ns.FormatDuration(ns.GetRunDuration(adv)):gsub(" 00s$", "") or nil
    local text, spans, scenes = RZ.Compose(raid, plan, {
        seed = seed, opening = opening, date = adv.startDate, duration = dur,
        code = ns.RunCode and ns.RunCode(adv), taken = ns.TakenBookTitles and ns.TakenBookTitles(mine and mine.id) or {},
        wipes = adv.wipes, endHour = RZ.EndHour(adv),
        -- (1.3) the chronicler's switch, read once here: the raid's fall
        -- and kill layers (NarratorRaidQuill.lua q.v2)
        v2 = ns.CHRONICLER and true or nil,
    })
    if not text then return nil end
    return text, spans, nil, scenes, plan
end

-- A raid night with the raid facts is told here, not by the dungeon writer
if ns.RegisterBookWriter then ns.RegisterBookWriter("raid", RZ.Book) end
