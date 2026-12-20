-- Retold - NarratorPeopleIntro.lua (1.4.0, Wave 0 split of NarratorPeople.lua, no change)
-- Where a friend is introduced in the text (Pe.Introduce, Pe.IntroLine) and what the
-- people reading used and left untold (Pe.Report).
local _, ns = ...
local Pe = ns.narratorPeople
local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Note(pen, s) local log = pen.folkLog if log then log[#log + 1] = s end end


-- where an introduction reads well: the name opens a sentence and a
-- verb follows it ("Brenna laughed."), never inside a list or after "of"
local function GoodSpot(text, a, b)
    -- (the opening's place for introduction lines is no word)
    -- (1.1.0: nor are the marks the sentences of a paragraph carry; 1.2:
    -- any of them, the Page 1 tags too)
    local before, after = text:sub(1, a - 1):gsub("%c", ""), text:sub(b + 1)
    -- (1.0: or at the end of a sentence, "Then came Booms Baby.")
    if after:find("^[%.!]") and before:find("%a%s+$") and not before:find("[%.!%?:;]%s+$") then return "end" end
    if not after:find("^ %l") or after:find("^ and ") or after:find("^ or ") then return false end
    -- (1.2: or after "with" in the line that names who led and who healed:
    -- "with Marisol, a human paladin, keeping them alive")
    if before:find("%f[%a]with%s+$") then return true end
    -- (1.0: also right after a tag that opens the paragraph, "[level: ...] ")
    return before == "" or before:find("[%.!%?:;]%s+$") ~= nil or before:find("[%.!%?]\"%s+$") ~= nil
        or before:find("^%[[^%]]*%]%s+$") ~= nil
end

local function FindName(text, toks, from)
    local best, bestEnd, bestTok
    for _, tok in ipairs(toks) do
        local a, b = text:find(tok, from, true)
        if a and (not best or a < best) then best, bestEnd, bestTok = a, b, tok end
    end
    return best, bestEnd, bestTok
end
-- (1.2) a first name inside a mark's own words ("[level: ... = Tobren and
-- Isolde cheered them on.]"): the book prints them, so it is a mention
local function FindInMark(text, first)
    local at = 1
    while true do
        local a, b = text:find("%[level:[^%]]*%]", at)
        if not a then return nil end
        local eq = text:find("=", a, true)
        if eq and eq < b then
            local p = text:sub(eq, b):find("%f[%w']" .. first:gsub("%p", "%%%0") .. "%f[^%w']")
            if p then return a end
        end
        at = b + 1
    end
end
-- the sentence a position stands in: where it begins (its CUT mark) and
-- ends, in a paragraph put down by Narrator.lua
local function SentenceAt(text, pos)
    local from = 1
    local k = 1
    while true do
        local c = text:find("\4", k, true)
        if not c or c > pos then break end
        from, k = c, c + 1
    end
    local to = text:find("\4", pos, true)
    return from, (to and to - 1 or #text)
end

-- Pe.Introduce(pen, out, paras, late): puts each person's few words at their
-- first mention in the book's paragraphs (out[i] for i in paras, in
-- order). 1.2 (readability phase 3, the author's ruling W2): the
-- introduction is the person's FIRST appearance, never after it: inside
-- that sentence where the name opens it (or follows "with" in the roles
-- line), else a sentence of its own just before it; never inside a fall
-- (Tale.NOINTRO) and never on a find (the history a familiar face is
-- introduced by does not hang on a loot line). For anyone who went in
-- with them from the start (all but late: { [full] = true }, the ones who
-- came in later in a friend's place) that sentence of its own stands in
-- the opening instead (returned: "Toa Ra, a troll priest, was with them
-- too."), as do the lines about anyone the
-- tale never names. The name is the first name (the whole one where two
-- share it), as pen.Name writes it.
function Pe.Introduce(pen, out, paras, late)
    late = type(late) == "table" and late or {}
    local P = pen.P
    local Tale = ns.narratorTale
    local CUT, FILL = Tale and Tale.CUT or "\4", Tale and Tale.FILL or "\7"
    local NOINTRO = Tale and Tale.NOINTRO or "\22"
    local extra, unseen, cast = {}, {}, {}
    -- where the opening's lines go, and where the second chapter begins
    local atPara, atPos, ch2
    for _, i in ipairs(paras) do
        local p = out[i]:find("\1", 1, true)
        if p and not atPara then atPara, atPos = i, p end
    end
    local heads = 0
    for j = 1, #out do
        if tostring(out[j]):find("^|c%x%x%x%x%x%x%x%xChapter %d+:") then
            heads = heads + 1
            if heads == 2 then ch2 = j break end
        end
    end
    -- the player's own character first: the others' few words may name them
    local order = {}
    for _, p in ipairs(P.list) do if p.name == P.you then order[#order + 1] = p end end
    for _, p in ipairs(P.list) do if p.name ~= P.you then order[#order + 1] = p end end
    for _, p in ipairs(order) do
        local full = p.name
        local appos = Pe.Appositive(pen, full)
        if appos then
            local hex = pen.ClassInk and pen.ClassInk(full)
            local done, named = false, false
            local f = pen.folk and pen.folk.by[P.Full(full)]
            local known = f and f.apposKind == "known"
            local name = pen.Name(full)
            if hex then
                local fullTok, firstTok = pen.Ink(hex, full), pen.Ink(hex, First(full))
                local toks = { fullTok }
                if firstTok ~= fullTok then toks[2] = firstTok end
                for _, i in ipairs(paras) do
                    local text = out[i]
                    local a, b, tok = FindName(text, toks, 1)
                    local m = FindInMark(text, First(full))
                    if m and (not a or m < a) then a, b, tok = m, nil, nil end
                    if a then
                        named = true
                        local s0, s1 = SentenceAt(text, a)
                        local sen = text:sub(s0, s1)
                        local spot = tok and GoodSpot(text, a, b)
                        if spot and not sen:find(NOINTRO, 1, true) and not sen:find("[item:", 1, true)
                            and not (known and spot == "end") then
                            out[i] = text:sub(1, a - 1) .. tok .. ", " .. appos .. (spot == "end" and "" or ",") .. text:sub(b + 1)
                            done = true
                        else
                            -- a sentence of its own, right before this one
                            -- (in the first chapter, the opening's, when
                            -- the opening comes first)
                            -- (1.2: one who went in with them from the start is
                            -- introduced in the opening, before any of it;
                            -- one who came in later, where they come in)
                            local inOpening = atPara and (i > atPara or (i == atPara and a > atPos))
                                and (not late[P.Full(full)] or not ch2 or i < ch2)
                            if not inOpening then
                                local line = Pe.IntroLine(pen, full, name, appos, f)
                                -- (never between a sentence and the one leaning on it:
                                -- before the first of them)
                                while s0 > 1 and (text:match("^\4([%c]*)", s0) or ""):find("\2", 1, true) do
                                    local p0 = SentenceAt(text, s0 - 1)
                                    if p0 >= s0 then break end
                                    s0 = p0
                                end
                                -- (Page 1 tells no introduction of its own: an empty
                                -- short telling, so its sentences stand as before)
                                out[i] = text:sub(1, s0 - 1) .. CUT .. FILL .. line .. "\20 \20 " .. text:sub(s0)
                                done = true
                            end
                        end
                        break
                    end
                end
            end
            if not done then
                -- (the ones the first chapter names only in passing are told
                -- together in the opening: "With them were ...")
                if named and (known or full == P.you) then extra[#extra + 1] = Pe.IntroLine(pen, full, name, appos, f)
                elseif named then cast[#cast + 1] = { name = name, who = appos }
                else unseen[#unseen + 1] = { name = name, who = appos } end
                Note(pen, "intro line: " .. First(full))
            else
                Note(pen, "introduced: " .. First(full))
            end
        end
    end
    if #cast == 1 then
        extra[#extra + 1] = pen.Line("intro.withThem", cast[1])
    elseif #cast > 1 then
        local each = {}
        for _, u in ipairs(cast) do each[#each + 1] = u.name .. ", " .. u.who end
        local list = #each == 2 and (each[1] .. ", and " .. each[2]) or (table.concat(each, "; ", 1, #each - 1) .. "; and " .. each[#each])
        extra[#extra + 1] = pen.Line("intro.withThemAll", { list = list })
    end
    -- the ones the tale never names: one line each, or one cast line
    if #unseen == 1 then
        table.insert(extra, 1, pen.Line("intro.withThem", unseen[1]))
    elseif #unseen > 1 then
        local each = {}
        for _, u in ipairs(unseen) do each[#each + 1] = u.name .. ", " .. u.who end
        local list = table.concat(each, "; ", 1, #each - 1) .. "; and " .. each[#each]
        table.insert(extra, 1, pen.Line(#unseen == #P.list and "intro.cast" or "intro.withThemAll", { list = list }))
    end
    return extra
end

-- (1.2) the sentence of its own that introduces someone: a familiar face
-- by what the two have been through, anyone else by what they are
function Pe.IntroLine(pen, full, name, appos, f)
    local P = pen.P
    if f and f.apposKind == "known" then
        -- (a familiar face is never "X was a <race> <class>")
        local slots = { name = name, owner = First(P.you), place = f.knownPlace or (f.metZone and pen.W.Place(f.metZone)) or nil }
        local anchor = f.knownAnchor
        local state = pen.introState
        local line
        if anchor and state then
            local g = "intro." .. anchor.group
            local at
            line, at = ns.BankSay("intros", g, { [anchor.group:gsub("%.", "")] = true }, slots,
                tostring(pen.seed0 or 0) .. ":" .. full .. ":i", state.ring)
            if line then state.ring[#state.ring + 1] = ns.BankFrameKey("intros", g, at) end
        end
        return line or pen.Line("intro.known." .. (f.knownKey == "other" and "comp" or f.knownKey or "comp"), slots)
    end
    return pen.Line("intro.was", { name = name, who = appos })
end

-- ---------------------------------------------------------
-- Pe.Report(pen): what a book used and passed over, for reviewing real
-- books (Dev/writer_review.py): { log, known, untold } (lists of lines)
-- ---------------------------------------------------------
function Pe.Report(pen)
    local unused = {}
    for _, f in ipairs(pen.folk and pen.folk.list or {}) do
        local has = {}
        if f.rel then has[#has + 1] = "relationship" end
        if #f.traits > 0 then has[#has + 1] = "traits " .. table.concat(f.traits, "+") end
        if f.tone then has[#has + 1] = "tone " .. f.tone end
        if f.title then has[#has + 1] = "rp title" end
        if f.runs + f.roads > 0 then has[#has + 1] = (f.runs + f.roads) .. " runs before" end
        local habits = {}
        for h in pairs(f.habits) do habits[#habits + 1] = h end
        table.sort(habits)
        if #habits > 0 then has[#has + 1] = "habits " .. table.concat(habits, "+") end
        if f.metToday then has[#has + 1] = "met today" end
        unused[#unused + 1] = f.first .. ": " .. (#has > 0 and table.concat(has, ", ") or "nothing known")
            .. (pen.beaten[f.name] and " (beat told)" or "")
    end
    -- the lines the moments picked that the tale did not tell
    local untold = {}
    for _, u in ipairs(pen.read and pen.read.utts or {}) do
        if u.picked and not u.told and u.picked ~= "farewell" then
            untold[#untold + 1] = First(u.who) .. " (" .. tostring(u.act) .. "): " .. tostring(u.text or ""):sub(1, 80)
        end
    end
    return { log = pen.folkLog or {}, known = unused, untold = untold }
end
