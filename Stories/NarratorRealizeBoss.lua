-- Retold - NarratorRealizeBoss.lua (1.2, split from NarratorRealize.lua)
-- A boss, told from the walk (NarratorTale.lua): its engage, the fight's
-- texture, the kill, a reset, a shout, a close save, a raising. One entry
-- each in Tale.WALK. Moved out of NarratorRealize.lua whole; nothing in
-- it changed. Local only.
local _, ns = ...
local Stakes = ns.narratorStakes
local Plan = ns.narratorPlan
local Tale = ns.narratorTale
local Cards = ns.narratorCards
local Combat = ns.NARRATOR_BANKS.combat           -- Banks/Bank_Combat.lua
local Atmosphere = ns.NARRATOR_BANKS.atmosphere   -- Banks/Bank_Atmosphere.lua
local WALK = Tale.WALK
local FOLLOWS, MINOR, FILL = Tale.FOLLOWS, Tale.MINOR, Tale.FILL
local Shared = ns.narratorRealize   -- helpers shared with NarratorRealize.lua
local Weigh = Shared.Weigh
local Falls = ns.narratorFalls     -- (1.3) the chronicler's kill bank, plan.voice == 2 only

-- =========================================================
-- A boss
-- =========================================================
function WALK.engage(w, e)
    w.engaged[e.foe] = (w.engaged[e.foe] or 0) + 1
    w.engageT = tonumber(e.t) or w.engageT
end

-- What the recording itself saw of a spotlight fight, two things at
-- most: the recorder's own moves, someone caught by the foe's crowd
-- control, a pet that died in it. Never a blow nobody logged.
-- (phase 4: worded from Banks/Bank_Combat.lua. Every group there names
-- the facts it needs and Combat.Facts reads them from the fight's own
-- record, so a sentence whose fact is not in the log cannot be said.
-- Three things at most for the last lord, two for anyone else. `key`:
-- how the kill itself was told, so nothing is said twice.)
local function Texture(w, e, key)
    local pen, W, P, st, plan = w.pen, w.W, w.P, w.st, w.plan
    local c = e.combat or {}
    local moves = Plan.Moves(c.myMoves, 2)
    local f = Combat.Facts(c, moves)
    -- (12 Dec) "nobody fell" and "stood from first to last" are the winning
    -- pull's; after lost tries they read false
    local lost = key == "boss.killTries" or key == "boss.killWall"
    if lost then f.noFall = nil end
    local climax = plan and plan.climaxKill == e
    local n, most = 0, climax and 3 or 2
    local function Say(group, slots)
        if n >= most then return false end
        local s
        if pen.voice == 2 and group == "pet" then
            -- (pass 2c) the chronicler never says "It cost Aloria Cation.": a pet is
            -- named as one (the wording stays in the bank for the 1.2.0 telling)
            local keep = {}
            for _, t in ipairs(ns.BankLines("combat", group, f) or {}) do
                if t:gsub("{%w+}", ""):find("pet", 1, true) then keep[#keep + 1] = t end
            end
            s = #keep > 0 and pen.Raw("bank.combat." .. group, slots, keep) or nil
        else
            s = pen.Bank("combat", group, f, slots)
        end
        if not s then return false end
        w.Put(s, MINOR)
        n = n + 1
        return true
    end
    -- the recorder's own part, by its school when all of it is of one
    if f.myMoves then
        local you = pen.Forms(w.you)
        local slots = { who = you.Sub, whose = you.Pos, moves = W.List(moves) }
        local school
        for _, row in ipairs(Combat.SCHOOL) do if f[row[1]] then school = row[1] end end
        local _ = (school and Say("moves." .. school, slots)) or Say("moves", slots)
    end
    for _, x in ipairs(c.cc or {}) do
        local who = x.who and P.Full(x.who)
        if who and P.Is(who) and x.what and x.what ~= "mind control" then
            Say("cc", { whom = pen.Name(who), what = x.what })
            break
        end
    end
    for _, pet in ipairs(c.petDeaths or {}) do
        local owner = pet.who and P.Full(pet.who)
        if n < most and owner and P.Is(owner) and pet.pet and not st.petTold[pet.pet] then
            st.petTold[pet.pet] = true
            Say("pet", { owner = pen.Name(owner), pet = pet.pet })
        end
    end
    -- who stood where, once in a book: at the last lord when there is one
    if not lost and not st.rolesSaid and (climax or not (plan and plan.climaxKill)) and (f.tank or f.healer) then
        local tank, healer = f.tank and P.Full(f.tankName), f.healer and P.Full(f.healerName)
        if tank and not P.Is(tank) then f.tank, tank = nil, nil end
        if healer and not P.Is(healer) then f.healer, healer = nil, nil end
        local slots = { tank = tank and pen.Name(tank), healer = healer and pen.Name(healer) }
        if Say("roles", slots) or Say("healer", slots) or Say("tank", slots) then st.rolesSaid = true end
    end
    Say(f.fleeMany and "fleeMany" or "flee")
    -- how long, and what it had cost before, where the kill has not said it
    local plain = key == "boss.kill" or key == "boss.killAnother" or key == "boss.killLord" or key == "boss.killAsSaid"
    if plain and w.C.fastest ~= e and w.C.slowest ~= e then Say("long") end
    if key ~= "boss.killTries" and key ~= "boss.killWall" then
        local _ = Say("wipes") or Say("resets")
    end
end

-- (phase 4) the talk before a spotlight fight, or the cheering after
-- it, in a sentence that names who talked (Banks/Bank_Exchanges.lua);
-- its words open the lines themselves on the short tale's page
local function Told(w, ex, group, foe)
    local pen, W = w.pen, w.W
    local names, voices = {}, ex.voices or ex.speakers or {}
    for i = 1, math.min(3, #voices) do names[i] = pen.Name(voices[i]) end
    if #names < 2 then return nil end
    local f = { ["intent:" .. group] = true }
    if foe then f["after:bosskill"] = true end
    local slots = { who = W.List(names), foe = foe, a = "\5", z = "\6" }
    local s = (foe and pen.Bank("exchanges", group .. ".after:bosskill", f, slots)) or pen.Bank("exchanges", group, f, slots)
    if not s then return nil end
    Cards.Note(pen, s:match("\5(.-)\6"), "words", nil, ex)
    return (s:gsub("[\5\6]", ""))
end

-- A montage: the routine bosses in a row are told once, when the first
-- of them falls (the plan knows the rest); the others only keep the
-- paragraph's time, so its picture and its spoils still find it
local function Montage(w, e, m, para)
    local pen, W, st = w.pen, w.W, w.st
    local group = m.group
    para.montage = group
    st.montaged, st.montagePara = group, para
    st.lastKill = nil
    local n, foes = w.Stretch(e.from or e.t, true)
    local way = n >= 2 and foes or nil
    local names = {}
    for i, k in ipairs(group.kills) do names[i] = pen.Boss(k.foe, #group.kills > 1) end
    local key
    if #names > 1 then
        key = way and "boss.montageWay" or "boss.montage"
    else
        -- (the last boss of the run, after the last lord: a coda)
        local plan, kills = w.plan, w.H.kills
        local last = kills[#kills]
        for _, k in ipairs(kills) do if k.t > last.t then last = k end end
        local coda = plan.climaxKill and plan.climaxKill ~= e and e == last and e.t > plan.climaxKill.t
        key = (coda and "boss.coda") or (way and "boss.montageOneWay") or "boss.montageOne"
    end
    -- (phase 4: a word of the place going on, then the bosses, both
    -- from the banks; the coda keeps its own line)
    local slots = { foe = names[1], list = W.List(names), foes = way }
    local said
    if key ~= "boss.coda" then
        if #names > 1 and #para.s > 0 then
            local air = Atmosphere.Bridge(pen, w.placeName)
            if air then w.Put(air, FILL) end
        end
        -- (1.2: the shape of the line changes from one montage to the next: a book never
        -- sets two running in the same shape; the pick is seeded by the book)
        local base = key:gsub("^boss%.", "")
        local shapes = way and { "pre", "lord", "after" } or { "lord", "lead" }
        local pool = {}
        for _, sh in ipairs(shapes) do if sh ~= st.montageShape then pool[#pool + 1] = sh end end
        if #pool == 0 then pool = shapes end
        local pick = pool[(ns.BankHash(tostring(pen.n) .. "montage" .. tostring(e.t)) % #pool) + 1]
        local group = base
        if way and pick ~= "pre" then group = base .. (pick == "lord" and "Lord" or "After")
        elseif not way and pick == "lead" then group = base .. "Lead" end
        said = pen.Bank("combat", group, { montage = true, way = way and true or nil, lead = pick == "lead" or nil,
            lord = (way and pick == "lord") or nil, after = pick == "after" or nil }, slots)
        if said then st.montageShape = pick end
    end
    -- (a routine boss in a row is the first thing Page 1 lets go)
    w.Put(said or pen.Raw(key, slots), key ~= "boss.coda" and FILL or nil)
end

-- (12 Dec, item 170) a lord that cost a friend's fall did not "fall
-- quickly", however short the fight was
local function CostFriend(w, e)
    local from = (tonumber(e.t) or 0) - math.max(tonumber(e.dur) or 0, 0) - 5
    for _, d in ipairs(w.events or {}) do
        if d.kind == "death" and d.foe == e.foe and (tonumber(d.t) or 0) >= from and (tonumber(d.t) or 0) <= (tonumber(e.t) or 0) then return true end
    end
    return false
end

function WALK.bosskill(w, e)
    local pen, W, C, st, plan = w.pen, w.W, w.C, w.st, w.plan
    local m = plan and plan.of[e]
    local mode = m and m.mode or "normal"
    local cur = w.cur
    local before, beforeT = cur and cur.s[#cur.s], cur and cur.last
    local prevKill = st.lastKill
    st.killed[e.foe] = true
    -- a later boss of a montage already told: only its paragraph keeps pace
    if mode == "montage" and m.nth > 1 and st.montaged == m.group then
        -- (whatever was put down since: the paragraph that told it)
        local told = st.montagePara
        if told and told.montage == m.group then told.foe, told.last = e.foe, math.max(told.last, e.t) end
        w.fightMark = math.max(w.fightMark, e.t)
        return
    end
    local para = w.Into({ boss = true }, e.t, 600)
    if not (para and para.foe == e.foe) then
        -- (0.8.3: another boss's paragraph keeps its own last moment,
        -- the map beside the book reads it)
        if para then para.last = beforeT end
        para = w.Open("boss", e.t)
        para.foe = e.foe
    else
        w.ActBridge(e.t)
    end
    para.killed, para.at = true, e.t
    Weigh(para, m)
    if mode == "montage" then
        Montage(w, e, m, para)
        w.fightMark = math.max(w.fightMark, e.t)
        return
    end
    local spot = mode == "spotlight"
    -- (the talk before a spotlight fight, when they stopped for it)
    local counsel = spot and plan.counsel[e]
    if counsel and not st.exTold[counsel] then
        st.exTold[counsel] = true
        w.Put(Told(w, counsel, "strategy") or pen.Raw("boss.spotCounsel"), MINOR)
    end
    local lead = w.StretchLead(e.from or e.t)
    local tries = math.max(tonumber(e.attempt) or 1, w.engaged[e.foe] or 1)
    local key = "boss.kill"
    local wall = plan and plan.walls and plan.walls[e.foe]
    if wall then key = "boss.killWall"
    elseif tries > 1 then key = "boss.killTries"
    elseif e.dur and e.dur >= 150 then key = "boss.killLong"
    elseif e.dur and e.dur > 0 and e.dur <= 45 and (not w.quickSaid or C.fastest == e) and not CostFriend(w, e) then
        key, w.quickSaid = "boss.killQuick", true
    end
    -- the talk just before named this boss: the kill answers it
    local prev = before and e.t - (beforeT or 0) <= 300 and Tale.Unmark(before):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower() or ""
    local named = false
    for word in tostring(e.foe):gsub("'", ""):gmatch("%a+") do
        if #word >= 5 and prev:gsub("'", ""):find(word:lower(), 1, true) and (prev:find(" could ") or prev:find("need") or prev:find("go after")
            or prev:find("wanted") or prev:find(" kill")) then named = true end
    end
    if named and lead == "" and key ~= "boss.killTries" and key ~= "boss.killWall" and not prev:find("\"") then key = "boss.killAsSaid" end
    -- (1.0: a plain kill right after another plain one reads as more of
    -- the same, not a second "X fell.")
    if key == "boss.kill" and lead == "" and prevKill == "boss.kill" and e.t - (st.lastKillT or 0) <= 900 then key = "boss.killAnother" end
    -- (1.1.0: the last lord of the place never falls as one more of the same)
    if spot and plan.climaxKill == e and (key == "boss.kill" or key == "boss.killAnother") then key = "boss.killLord" end
    st.lastKill, st.lastKillT = key, e.t
    local said
    if plan and plan.voice == 2 then
        -- (1.3) a lord's end from the kill bank: never "went down"
        local g = plan.frame and plan.frame.info and plan.frame.info.grudge
        said = Falls.Kill(w, e, key, pen.Boss(e.foe), { nth = W.Nth(tries), costly = CostFriend(w, e),
            last = plan.climaxKill == e, grudge = g and g.foe == e.foe })
    end
    said = said or pen.Raw(key, { foe = pen.Boss(e.foe), nth = W.Nth(tries), n = W.Number(tries) })
    -- (1.3, pass 2b) a lord's own line that opens on a word of its own
    -- ("For a long time ...", "At last ...") does not run on after the
    -- lead's comma, and a lead is never left as a fragment: the fights
    -- before it are told as a sentence of their own
    if lead ~= "" and plan and plan.voice == 2 and said:match("^%u") then
        local first = said:match("^(%u%l*)")
        local name = tostring(pen.Boss(e.foe))
        if first and not name:find(first, 1, true) and (W.Small(said) == said or said:match("^At last")) then
            local sw = w.stretchSaid or {}
            local whole = (sw.n or 0) >= 1 and pen.Raw(sw.foes and "stretch.own" or "stretch.ownPlain",
                { fights = W.Cap(W.Fights(sw.n)), foes = sw.foes })
            if whole and whole ~= "" then w.Put(whole) end
            lead = ""
        end
    end
    -- ("One fight later, they brought down ...": a plain word after the lead goes small)
    if lead ~= "" then said = W.Small(said) end
    w.Put(lead .. said)
    if wall then w.Tag(Tale.KEEP) end
    if C.fastest == e and key ~= "boss.killTries" and key ~= "boss.killWall" then w.Put(pen.Raw((plan and plan.voice == 2 and not C.fastestDay) and "boss.fastestLord" or "boss.fastest"), FOLLOWS)
    elseif C.slowest == e and (e.dur or 0) >= 50 then w.Put(pen.Raw((plan and plan.voice == 2 and not C.slowestDay) and "boss.slowestLord" or "boss.slowest"), FOLLOWS) end
    if spot then
        Texture(w, e, key)
        -- (the last lord of the place, when the plan knows it is)
        if plan.lastLord and plan.climaxKill == e then
            w.Put(pen.Raw("boss.spotMaster", { place = W.Place(w.placeName) }))
        end
        local cheer = plan.cheer[e]
        if cheer and not st.exTold[cheer] then
            st.exTold[cheer] = true
            w.Put(Told(w, cheer, "celebration", pen.Boss(e.foe)) or pen.Raw("boss.spotCheer"), MINOR)
        end
    end
    w.fightMark = math.max(w.fightMark, e.t)
end

function WALK.reset(w, e)
    local pen = w.pen
    -- (12 Dec) a wall: the first lost try names how many there were in
    -- all (held on Page 1); the ones after it are not told one by one
    local wall = w.plan and w.plan.walls and w.plan.walls[e.foe]
    local st = w.st
    if wall and st.wallTold and st.wallTold[e.foe] then
        w.fightMark = math.max(w.fightMark, e.t)
        return
    end
    -- (1.3) with the chronicler on, a lord's lost tries are told once: the
    -- first; his end says how many it took (Bank_Kills kill.grudge)
    if not wall and w.plan and w.plan.voice == 2 then
        st.resetSaid = st.resetSaid or {}
        if st.resetSaid[e.foe] then
            w.fightMark = math.max(w.fightMark, e.t)
            return
        end
        st.resetSaid[e.foe] = true
    end
    local para = w.Open("boss", e.t)
    para.foe = e.foe
    Weigh(para, w.plan and w.plan.of[e])
    if wall then
        st.wallTold = st.wallTold or {}
        st.wallTold[e.foe] = true
        w.Put(pen.Raw("boss.wall", { foe = pen.Boss(e.foe), times = w.W.Times(wall) }))
        w.Tag(Tale.KEEP)
    else
        w.Put(pen.Raw((tonumber(e.pct) or 100) <= 15 and "boss.resetClose" or "boss.reset", { foe = pen.Boss(e.foe) }))
        w.st.resetTold = e.foe
    end
    -- (12 Dec) the fights before a lost try are behind them: the kill that
    -- comes later counts only the fights fought after it ("A few fights
    -- later ... fell on the second attempt" with none between was wrong)
    w.fightMark = math.max(w.fightMark, e.t)
end

function WALK.npc(w, e)
    local pen, P, st = w.pen, w.P, w.st
    local yelled = w.yelled
    -- a boss's shout before it falls; in the open world a voice now and then
    local isBoss = P.boss[e.who]
    -- (1.0: in the open world only a line that weighs: "Be cleansed!"
    -- said at every bear is no story)
    local words = isBoss and Tale.NpcWords(e.text, 110) or (w.world and Stakes.Best(e.text, 110)) or nil
    if words and st.quoted[words] then words = nil end
    if words and not yelled[e.who] and not yelled[words] and ((isBoss and st.npcQuotes < 4) or (w.world and st.npcQuotes < 2 and not e.combat)) then
        yelled[e.who], yelled[words], st.quoted[words] = true, true, true
        st.npcQuotes = st.npcQuotes + 1
        local para
        if isBoss then
            para = w.Open("boss", e.t)
            para.foe, para.yell = e.who, true
        else
            para = w.Into({ errand = true, misc = true, place = true }, e.t, 120) or w.Open("misc", e.t)
        end
        w.Put(pen.Raw(isBoss and "boss.yell" or "npc.said", { who = isBoss and pen.Boss(e.who) or pen.Npc(e.who) }) .. " " .. w.NpcQuote(words))
    end
end

function WALK.saved(w, e)
    local pen, P = w.pen, w.P
    local _ = w.Into({ boss = true, misc = true, fall = true }, e.t, 90) or w.Open("misc", e.t)
    local who, by = P.Full(e.who), P.Full(e.by)
    local t = pen.Slots(who)
    w.Put(pen.Raw(by ~= who and "saved.by" or "saved.own", { who = pen.Name(who), by = pen.Name(by), spell = e.spell, him = t.him }))
end

function WALK.rez(w, e)
    local pen, P = w.pen, w.P
    local _ = w.Into({ fall = true, misc = true }, e.t, 240) or w.Open("misc", e.t)
    -- (phase 4: "Mira raised her", when the paragraph is about who fell)
    local who = pen.Name(P.Full(e.who))
    w.Put(pen.Raw("fall.raised", { who = who, target = pen.Forms(P.Full(e.target)).obj }))
end
