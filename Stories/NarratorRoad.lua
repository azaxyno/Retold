-- Retold - NarratorRoad.lua (1.0)
-- The open road, read for the book (data only; NarratorTale.lua words it
-- through NarratorWords.lua):
--  * Road.Strangers: the people met on the way who were not in the party,
--    told only when it mattered: someone who shares your family name and
--    stopped with you, a real conversation (whispers both ways, many of
--    them), or a stranger who would not stop (emote after emote). A thank
--    you for a buff, a wave, one kiss blown: never. Whispers count only as
--    sent or received (NarratorRead.lua drops their words): what was said
--    in one is never quoted or retold. A book names them by first name.
--    Options > Recording > Strangers in my books turns it off.
--  * Road.Fights: the fights worth a line in an open-world run alone: foes
--    that kept turning to run, a fight broken off (unless a quest goal
--    explains it), told once per kind of foe.
-- Local only: it reads the saved run and stores nothing.
local _, ns = ...

local Road = {}
ns.narratorRoad = Road

local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Last(full) return tostring(full or ""):match("^%S+%s+(%S+)$") end

-- A player's name as the log writes it: "First Last" (Forever names are
-- unique only as both); a name with a server ("Alice-Realm") is cut
local function PlayerName(s)
    s = tostring(s or ""):gsub("%-[%w']+$", "")
    if s:match("^%u[%a']+ %u[%a']+$") then return s end
    return nil
end

-- emotes that are only manners: a thank you for a buff, a wave, a bow
local MANNERS = { thank = true, thanks = true, wave = true, waves = true, bow = true, bows = true, greet = true, greets = true,
    cheer = true, cheers = true, hello = true, nod = true, nods = true, salute = true, salutes = true, smile = true, smiles = true }

local MIN_TALK = 6     -- whispers both ways, in all, for "a real conversation"
local MIN_FUSS = 4     -- emotes (not manners) from one stranger

function Road.Strangers(read)
    if ns.Get and ns.Get("bookStrangers") == false then return {} end
    local P, events = read.people, read.events
    local you = P.you
    local family = Last(you)
    local by, order = {}, {}
    local function Get(name, t)
        if not name or P.Is(name) or name == you then return nil end
        local s = by[name]
        if not s then
            s = { name = name, t = t, wIn = 0, wOut = 0, eIn = 0, eOut = 0, fuss = 0 }
            by[name] = s
            order[#order + 1] = s
        end
        return s
    end
    for _, e in ipairs(events) do
        if e.kind == "whisper" then
            local s = Get(PlayerName(e.who), e.t)
            if s then if e.out then s.wOut = s.wOut + 1 else s.wIn = s.wIn + 1 end end
        elseif e.kind == "emote" then
            local verb = tostring(e.text or ""):lower():match("^%s*([%a']+)")
            if e.own or P.Full(e.who) == you then
                -- "You thank Zeh Vemundr."
                local s = Get(PlayerName(tostring(e.text or ""):match("(%u[%a']+ %u[%a']+)")), e.t)
                if s then s.eOut = s.eOut + 1 end
            else
                local s = Get(PlayerName(e.who), e.t)
                if s then
                    s.eIn = s.eIn + 1
                    if not MANNERS[verb or ""] then s.fuss = s.fuss + 1 end
                end
            end
        end
    end
    local out = {}
    for _, s in ipairs(order) do
        local talked = s.wIn > 0 and s.wOut > 0 and (s.wIn + s.wOut) >= MIN_TALK
        local met = (s.wIn > 0 and s.wOut > 0) or (s.eIn > 0 and s.eOut > 0)
        local kin = family and Last(s.name) == family and First(s.name) ~= First(you)
        local how
        if kin and met then how = talked and "kinTalk" or "kin"
        elseif talked then how = "talk"
        elseif s.fuss >= MIN_FUSS then how = "fuss" end
        if how then out[#out + 1] = { t = s.t, how = how, first = First(s.name), family = family } end
    end
    -- the one who shares your name first, then the rest in order; two at most
    table.sort(out, function(a, b)
        local ka, kb = a.how:find("^kin") ~= nil, b.how:find("^kin") ~= nil
        if ka ~= kb then return ka end
        return a.t < b.t
    end)
    while #out > 2 do table.remove(out) end
    return out
end

-- The fights of a run alone in the open world worth a line of their own
function Road.Fights(read)
    local out, seen = {}, {}
    if not read.world or #read.people.list > 1 then return out end
    local events = read.events
    for i, e in ipairs(events) do
        if e.kind == "fight" then
            local foes = ns.narratorTale.Foes(e.foes)
            local main = foes[1] and foes[1].name
            local n = 0
            for _, f in ipairs(foes) do n = n + (f.n or 1) end
            n = math.max(n, tonumber(e.n) or 0)
            -- broken off, unless a quest goal right after explains it
            -- (a beast caught, a thing used)
            local explained = false
            for k = i + 1, math.min(#events, i + 6) do
                if events[k].t - e.t > 15 then break end
                if events[k].kind == "objective" then explained = true end
            end
            local how
            if e.outcome == "left" and not explained then how = "left"
            elseif (e.flee or 0) >= 2 and e.outcome ~= "left" then how = "fled" end
            if how and main and not seen[main .. how] then
                seen[main .. how] = true
                out[#out + 1] = { t = e.t, how = how, foe = main, many = n > 1, flee = e.flee }
            end
        end
    end
    return out
end
