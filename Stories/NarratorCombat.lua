-- Retold - NarratorCombat.lua (1.1.0, writer overhaul phase 2)
-- The verified facts of a fight, gathered once for the writer to plan
-- with. Forever blocks the combat log for other players, so this holds
-- ONLY what the recording itself saw and NarratorRead.lua already parsed:
--     { kind = "boss" | "fall" | "fight", foe, from, t, dur, attempt,
--       myMoves   the recorder's own moves ("used A x6, B"), at most 3
--       classes   { name = classFile } and roles { name = role } of the
--                 party, from the roster
--       fell      who fell in it (the fight or kill line, or the death group)
--       petDeaths { who, pet } inside it       cc { who, what } party crowd control
--       flee      how many foes turned to run  wipes, resets  before this kill
--       wipe      true when the party wiped }
-- Another player's spells and choreography are never read or guessed.
-- Attached as e.combat on the event (a boss kill, a fight) or grp.combat
-- on a fall, and listed in order as read.combats. Reads the run only.
local _, ns = ...

local Cb = {}
ns.narratorCombat = Cb

local MAJOR_FIGHT = 60      -- seconds: a fight this long, or with a fall or a foe that fled, is major
local WINDOW = 5            -- seconds around a fight where pets and crowd control belong to it

local function Copy(list)
    local out = {}
    for _, v in ipairs(list or {}) do out[#out + 1] = v end
    return out
end

-- the recorder's own moves from a parsed move list, the three first
local function Mine(moves)
    for _, m in ipairs(moves or {}) do
        if m.who == "you" then
            local out = {}
            for i = 1, math.min(3, #m.moves) do out[i] = m.moves[i] end
            return out
        end
    end
    return {}
end

function Cb.Build(read)
    local P, H = read.people, read.happened
    local out = {}
    local classes, roles = {}, {}
    for _, p in ipairs(P and P.list or {}) do
        local cls = p.classFile or p.class
        if cls then classes[p.name] = cls end
        if p.role then roles[p.name] = p.role end
    end

    local side = {}
    for _, e in ipairs(read.events or {}) do
        if e.kind == "petdeath" or e.kind == "cc" then side[#side + 1] = e end
    end
    local function Around(from, to)
        local pets, cc = {}, {}
        for _, e in ipairs(side) do
            if e.t >= from - WINDOW and e.t <= to + WINDOW then
                if e.kind == "petdeath" and #pets < 4 then pets[#pets + 1] = { who = e.who, pet = e.pet }
                elseif e.kind == "cc" and #cc < 6 then cc[#cc + 1] = { who = e.who, what = e.what } end
            end
        end
        return pets, cc
    end
    local function Make(kind, foe, from, to, e)
        local pets, cc = Around(from, to)
        local c = { kind = kind, foe = foe, from = from, t = to, dur = e.dur, attempt = e.attempt,
            myMoves = Mine(e.moves), classes = classes, roles = roles, fell = Copy(e.fell),
            petDeaths = pets, cc = cc, flee = tonumber(e.flee) or 0, wipes = 0, resets = 0 }
        out[#out + 1] = c
        return c
    end

    -- boss kills: the tries before each kill (wipes and resets on the same foe)
    -- (the lost tries are picked out once: a long night has many lines and few of these)
    local lastKill, lost = {}, {}
    for _, w in ipairs(read.events or {}) do
        if w.kind == "wipe" or w.kind == "reset" then lost[#lost + 1] = w end
    end
    for _, e in ipairs(read.events or {}) do
        if e.kind == "bosskill" then
            local c = Make("boss", e.foe, e.from or (e.t - (e.dur or 0)), e.t, e)
            for _, w in ipairs(lost) do
                if w.t > (lastKill[e.foe] or -1) and w.t < e.t and w.foe == e.foe then
                    if w.kind == "wipe" then c.wipes = c.wipes + 1 elseif w.kind == "reset" then c.resets = c.resets + 1 end
                end
            end
            lastKill[e.foe] = e.t
            e.combat = c
        elseif e.kind == "fight" and e.dur and ((e.dur >= MAJOR_FIGHT) or #(e.fell or {}) > 0 or (tonumber(e.flee) or 0) > 0) then
            e.combat = Make("fight", e.foes, e.t - e.dur, e.t, e)
        end
    end
    -- a fall of the party (deaths close together), with its wipe
    for _, grp in ipairs(H and H.groups or {}) do
        local fell = {}
        for _, d in ipairs(grp.deaths) do fell[#fell + 1] = d.who end
        local foe = (grp.boss and grp.boss.foe) or grp.deaths[1].foe
        local c = Make("fall", foe, grp.from, grp.to, { dur = grp.fight and grp.fight.dur, fell = fell,
            moves = grp.fight and grp.fight.e and grp.fight.e.moves })
        c.wipe = grp.wipe and true or nil
        if grp.wipe then c.wipes = 1 end
        grp.combat = c
    end
    table.sort(out, function(a, b) return a.t < b.t end)
    return out
end
