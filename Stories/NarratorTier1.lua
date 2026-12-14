-- Retold - NarratorTier1.lua (1.2)
-- Tier 1 of the two tiers of chat (the author's ruling of 12 Dec): the
-- narrator tells routine talk in a few plain situations (ns.NarratorLexicon
-- tier1) from a fixed line of Banks/Bank_Told.lua that holds none of the
-- typed words. The line as typed stays in the talk card of the two pages
-- (Cards.Note kind "told") and in the Full Log. Everything else is Tier 2:
-- quoted as typed or left out. High precision or nothing: a line is Tier 1
-- only when the WHOLE cleaned line is one situation, is short, has no
-- laugh or smiley, is no one in character, has no spark, and its speaker
-- is in the party. When unsure it is Tier 2. Not a filter: nothing a
-- player typed is hidden by it.
--   T1.Norm(text)        the line as the table reads it
--   T1.Match(u, pen, o)  the situation key of a line, or nil
--   T1.Tell(u, pen, Put, o)  tells it (true) and notes its card
local _, ns = ...
local S = ns.narratorSpeech

local T1 = {}
ns.narratorTier1 = T1

-- what a spark is: any of these on the line means it was more than routine
local SPARK = { "landed", "isComeback", "comeback", "reaction", "inCharacter", "shout", "replyKept", "dying", "punchline", "banter",
    "isBanter", "setupOf", "echo", "qaQ", "qaA", "cheer", "tongue", "meme", "stranger", "tooSoon", "afterSoon", "parting", "goodbye",
    "playAlong", "reactTo" }

function T1.Norm(text)
    local low = tostring(text or ""):lower():gsub("[^%a%d' ]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    local L = ns.NarratorLexicon()
    local words = {}
    for w in low:gmatch("%S+") do words[#words + 1] = w end
    while #words > 1 and L.tier1Lead[words[1]] do table.remove(words, 1) end
    while #words > 1 and L.tier1Strip[words[#words]] do table.remove(words) end
    return table.concat(words, " "), #words
end

-- the table as sets of whole lines, built once per language
local built
local function Index()
    local L = ns.NarratorLexicon()
    if built and built.L == L then return built end
    built = { L = L, list = L.tier1 or {} }
    for _, e in ipairs(built.list) do
        e.set, e.qset = {}, {}
        for _, l in ipairs(e.lines or {}) do e.set[l] = true end
        for _, l in ipairs(e.qlines or {}) do e.qset[l] = true end
        -- (a text the class that GIVES the thing types is an offer, never a request)
        e.giver = {}
        for _, n in ipairs(e.nouns or {}) do
            local gs = e.givers
            if e.giversOf and e.giversOf[n] then
                gs = {}
                for c in e.giversOf[n]:gmatch("%a+") do gs[c] = true end
            end
            for _, f in ipairs(e.frames or {}) do
                local text = (f:gsub("%%s", n))
                e.set[text] = true
                if gs and (not e.bareGivers or f == "%s") then e.giver[text] = gs end
                if e.bareGivers and f == "%s" then e.giver[text] = e.bareGivers end
            end
        end
    end
    return built
end

local function Whole(u)
    local out = {}
    for _, part in ipairs(u.parts or { u.text }) do
        local c = S.Clean(part)
        if c and c ~= "" then out[#out + 1] = c end
    end
    return table.concat(out, " ")
end

local function ClassOf(pen, who)
    local P = pen.P
    local p = P and P.by and P.by[P.Full(who)]
    local c = p and tostring(p.class or ""):lower() or ""
    return c ~= "" and c or nil
end

local function Fight(u, pen)
    if u.combat then return true end
    local H = pen.read and pen.read.happened
    return H and H.FightAt and H.FightAt(u.t) and true or false
end
T1.InFight = Fight

-- did this person ask for a moment a while before (so "back" is the other end of it)?
local function PausedBefore(u, pen)
    local utts = pen.read and pen.read.utts
    if not utts or not u.n then return false end
    for k = u.n - 1, math.max(1, u.n - 60) do
        local v = utts[k]
        if v and v.kind == "chat" and v.who == u.who then
            if (u.t - (v.tEnd or v.t)) > 1200 then return false end
            local e = T1.Match(v, pen, { raw = true })
            if e == "pause" then return true end
        end
    end
    return false
end

-- was this person down (a death logged for them before this line, and no raise since)?
local function Down(u, pen)
    local ev = pen.read and pen.read.events
    if not ev then return false end
    local P, me, down = pen.P, nil, false
    me = P and P.Full and P.Full(u.who) or u.who
    for _, x in ipairs(ev) do
        if (x.t or 0) > (u.t or 0) then break end
        if x.kind == "death" and (P and P.Full and P.Full(x.who) or x.who) == me then down = true end
        if x.kind == "rez" and (P and P.Full and P.Full(x.target) or x.target) == me then down = false end
    end
    return down
end

-- The situation a line is, or nil. o.raw: read the words alone, with no
-- care for the paragraph (the "back" check reads the line before it so).
function T1.Match(u, pen, o)
    if type(u) ~= "table" or u.kind ~= "chat" or not u.party then return nil end
    o = o or {}
    local text = Whole(u)
    if text == "" or S.HasLaugh(text) or (S.NoSmileys and S.NoSmileys(text) ~= text) then return nil end
    local norm, n = T1.Norm(text)
    if norm == "" or n > 8 then return nil end
    if not o.raw then
        for _, k in ipairs(SPARK) do if u[k] then return nil end end
        if ns.narratorMoments and ns.narratorMoments.InCharacter then
            local ok, yes = pcall(ns.narratorMoments.InCharacter, u.text)
            if ok and yes then return nil end
        end
    end
    local asked = tostring(u.text or ""):find("%?") ~= nil
    for _, e in ipairs(Index().list) do
        if n <= (e.max or 6) then
            local hit = e.set[norm] or (asked and e.qset[norm]) or false
            if not hit then for _, p in ipairs(e.pats or {}) do if norm:find(p) then hit = true break end end end
            if hit then
                if e.roles and not (ClassOf(pen, u.who) and e.roles[ClassOf(pen, u.who)]) then return nil end
                -- a question to the healer, not the speaker's own state
                if e.asksNot and asked then return nil end
                if (e.key == "pause" or e.key == "back") and asked then return nil end
                local gs = e.giver and e.giver[norm]
                if gs and ClassOf(pen, u.who) and gs[ClassOf(pen, u.who)] then return nil end
                if e.mustBeDown and not o.raw and not Down(u, pen) then return nil end
                if not o.raw then
                    if e.calm and Fight(u, pen) then return nil end
                    if e.notAfterFall and u.afterFall then return nil end
                    if e.noAnswer and u.answers then return nil end
                    if e.noGrant and (u.granted or u.helper) then return nil end
                    if e.after and not PausedBefore(u, pen) then return nil end
                    if e.key == "ready" and not (asked or norm:find("^are ") or norm:find("^is ") or norm:find("^all ") or norm:find("^every")) then return nil end
                end
                return e.key
            end
        end
    end
    return nil
end

-- Tell it: one fixed line, then its typed lines noted for the card. The
-- same situation from the same person is told once a chapter-book (a run).
function T1.Tell(u, pen, Put, o)
    local key = T1.Match(u, pen, o)
    if not key then return false end
    pen.t1Seen = pen.t1Seen or {}
    local seen = tostring(u.who) .. "\1" .. key
    -- (told once; the repeat stays in its card and the Full Log, never quoted)
    if pen.t1Seen[seen] then return true end
    local t = pen.Slots(u.who)
    t.a, t.z = "\5", "\6"
    local facts = { ["t1:" .. key] = true }
    -- (pass 2c) the chronicler: "oom" typed in the middle of a fight is running
    -- dry there, not asking for a pause (its own group, mana.inFight)
    local group = key
    if pen.voice == 2 and key == "mana" and Fight(u, pen) then facts.inFight = true group = "mana.inFight" end
    local s = pen.Bank("told", group, facts, t)
    if not s then return false end
    pen.t1Seen[seen] = true
    pen.t1Said = pen.t1Said or {}
    pen.t1Said[key] = true
    if ns.narratorCards then ns.narratorCards.Note(pen, s:match("\5(.-)\6"), "told", u) end
    Put((s:gsub("[\5\6]", "")))
    return true
end
