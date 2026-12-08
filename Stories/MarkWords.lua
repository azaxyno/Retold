local ADDON_NAME, ns = ...

-- =========================================================
-- MarkWords (0.8.3): a marked moment worded where it is shown (the
-- Journal's Moments, the book's look back at the end, the Summary). The
-- marks themselves are facts (Recording/Marks.lua); every word of a mark
-- line comes from NarratorWords ("mark.*"), so a telling in character
-- swaps those lines only. Quotes are cleaned as the built-in writer
-- cleans them (no swearing, no OOC, never a whisper).
-- =========================================================

-- A mark from before 0.8.3 that is still a line of text (a shared book
-- from an older version): read as your own mark
local function Fact(h)
    if type(h) == "table" then return h end
    if type(h) ~= "string" then return nil end
    local stamp, rest = h:match("^%[(%d+:%d+:%d+)%]%s*(.*)$")
    rest = rest or h
    local m = { own = true, stamp = stamp }
    local who, text = rest:match("^%[[^%]]+%]%s*(.-): (.+)$")
    if who and not rest:match("^%[Whisper") then m.lines = { { who = who, text = text } }
    elseif not rest:match("^%[") and not rest:match("^Memorable moment in ") then m.note = rest end
    return m
end

-- The marks of a run or a story, yours first, each kind in time order
function ns.MarkList(owner)
    local out = {}
    for i, h in ipairs(type(owner) == "table" and type(owner.highlights) == "table" and owner.highlights or {}) do
        local m = Fact(h)
        if m then out[#out + 1] = { m = m, i = i } end
    end
    table.sort(out, function(a, b)
        if (a.m.own and 1 or 0) ~= (b.m.own and 1 or 0) then return a.m.own and true or false end
        return a.i < b.i
    end)
    for i, e in ipairs(out) do out[i] = e.m end
    return out
end

local function First(name) return (tostring(name or ""):match("^(%S+)") or tostring(name or "")) end

-- One line said in the moment, cleaned; nil when none is fit to show
local function Clean(text)
    local S = ns.narratorSpeech
    text = ns.StripColors(tostring(text or "")):gsub("||", "|")
    if ns.IsOocText(text) then return nil end
    if S then
        if S.HasSwear and S.HasSwear(text) then
            local ok, tidy = pcall(S.Tidy, text, 160)
            if not ok or not tidy or tidy == "" or S.HasSwear(tidy) then return nil end
            text = tidy
        end
    end
    text = text:match("^%s*(.-)%s*$")
    if text == "" then return nil end
    if #text > 160 then text = (text:sub(1, 157):match("^(.*)%s") or text:sub(1, 157)) .. "..." end
    return text
end

-- 1.0 (the author: "srry door" is out of character): a line the moments list
-- may show at all: said in character, or at least a few words with no
-- chat shorthand in them
local function Showable(text)
    local M = ns.narratorMoments
    if M and M.InCharacter then
        local ok, yes = pcall(M.InCharacter, text)
        if ok and yes then return true end
    end
    local L = ns.NarratorLexicon and ns.NarratorLexicon()
    local words = 0
    for w in text:lower():gmatch("[%a']+") do
        words = words + 1
        local short = L and L.chatspeak and L.chatspeak[w]
        if short and not (L.apostrophe and L.apostrophe[w]) and not short:find("'", 1, true) then return false end
    end
    return words >= 4
end

-- The line that best tells the moment: the one the mark is about (a
-- laugh: the line they laughed at), else a line said in character, else
-- the longest of those fit to show
local function BestLine(m)
    local M = ns.narratorMoments
    local best, score
    for _, l in ipairs(type(m.lines) == "table" and m.lines or {}) do
        if l.ch ~= "Emote" then
            local text = Clean(l.text)
            if text and Showable(text) then
                local s = math.min(#text, 80)
                if m.who and l.who == m.who then s = s + 200 end
                if M and M.InCharacter then
                    local ok, yes = pcall(M.InCharacter, text)
                    if ok and yes then s = s + 100 end
                end
                if not score or s >= score then best, score = { who = l.who, text = text }, s end
            end
        end
    end
    return best
end

-- A mark worded for a page: { own, when = "Shimmer Ridge, 21:14",
-- lead = "The Frostmane Seer went down.", who = name, quote = words }.
-- name(full) colours a name as the page writes it (plain when nil).
function ns.MarkGlance(h, name)
    local m = Fact(h)
    if not m then return nil end
    name = name or function(n) return n end
    local W = ns.NarratorWords()
    local L = W.lines
    local function Fill(key, t) return L[key] and W.Fill(type(L[key]) == "table" and L[key][1] or L[key], t) or nil end
    local who = m.who and name(m.who) or nil
    local lead
    if m.why == "boss" and m.foe then lead = Fill("mark.boss", { foe = m.foe })
    elseif m.why == "wipe" then lead = Fill(m.foe and "mark.wipeFoe" or "mark.wipe", { foe = m.foe })
    elseif m.why == "fall" and who then lead = Fill(m.foe and "mark.fallFoe" or "mark.fall", { who = who, foe = m.foe })
    elseif m.why == "level" and who and m.n then lead = Fill("mark.level", { who = who, n = m.n })
    elseif m.why == "epic" and who and m.item then lead = Fill("mark.epic", { who = who, item = m.item })
    elseif m.why == "laugh" and who then lead = Fill("mark.laugh", { who = who }) end
    local line = BestLine(m)
    local where = tostring(m.where or ""):match("%s%-%s(.+)$") or m.where
    local when = (m.stamp or ""):match("^(%d+:%d+)")
    local out = { own = m.own and true or false, lead = lead, note = m.note and Clean(m.note) or nil,
        when = (where and when) and (where .. ", " .. when) or where or when }
    if line then out.who, out.quote = name(First(line.who) == line.who and line.who or line.who), line.text end
    return out
end

-- 0.8.3: how the party stood in a marked moment. The states, worst
-- first: fallen, barely (standing), hurt (badly), dry (out of mana), low
-- (on mana). ns.MarkParty(m) -> { { who, state } } (only those not well)
-- and whether everyone known was well; ns.MarkPartyWords(m) -> "Bramble
-- barely standing, Wren out of mana" or "all well" (nil when unknown).
-- The words are NarratorWords' "state.*" (in character they read the same).
local HEALTH = { x = "fallen", ["1"] = "barely", ["2"] = "hurt" }
local MANA = { ["0"] = "dry", ["1"] = "low" }
ns.MARK_STATES = { "fallen", "barely", "hurt", "dry", "low" }
function ns.MarkParty(h)
    local m = Fact(h)
    local out, known = {}, 0
    for _, p in ipairs(m and type(m.party) == "table" and m.party or {}) do
        local state = HEALTH[tostring(p.h)] or MANA[tostring(p.m)]
        if p.h ~= "?" or p.m ~= "" then known = known + 1 end
        if state and p.who then out[#out + 1] = { who = p.who, state = state } end
    end
    return out, known > 0 and #out == 0
end
function ns.MarkPartyWords(h, name)
    local list, well = ns.MarkParty(h)
    if well then return ns.NarratorWords().lines["state.allWell"] end
    if #list == 0 then return nil end
    name = name or First
    local W = ns.NarratorWords()
    local bits = {}
    for _, p in ipairs(list) do bits[#bits + 1] = name(p.who) .. " " .. W.lines["state.short." .. p.state] end
    return table.concat(bits, ", ")
end
-- the same words read back from a Full Log line ("Bramble Thornfoot
-- barely standing, Wren out of mana"): { { who, state } }, well
function ns.ReadMarkParty(text)
    text = tostring(text or "")
    local W = ns.NarratorWords()
    if text == W.lines["state.allWell"] then return {}, true end
    local out = {}
    for item in (text .. ","):gmatch("%s*(.-)%s*,") do
        for _, state in ipairs(ns.MARK_STATES) do
            local words = W.lines["state.short." .. state]
            if item:sub(-#words - 1) == " " .. words then
                out[#out + 1] = { who = item:sub(1, #item - #words - 1), state = state }
                break
            end
        end
    end
    return out, false
end

-- "[mark:own]" / "[mark:auto]": the built-in book's line before a marked
-- moment's paragraph (the book draws a ribbon or a ring in the margin;
-- the viewer and the export leave it out). Returns "own", "auto" or nil.
function ns.MarkLine(line)
    local how = ns.StripColors(tostring(line or "")):match("^%s*%[[Mm]ark:%s*(%a+)%s*%]%s*$")
    how = how and how:lower()
    return (how == "own" or how == "auto") and how or nil
end

-- A mark as one plain line (the Summary and the Full Log header)
function ns.MarkPlain(h)
    local g = ns.MarkGlance(h, function(n) return First(n) end)
    if not g then return nil end
    local bits = {}
    if g.lead then bits[#bits + 1] = g.lead end
    if g.quote then bits[#bits + 1] = First(g.who) .. ": \"" .. g.quote .. "\"" end
    if g.note then bits[#bits + 1] = "\"" .. g.note .. "\"" end
    local party = ns.MarkPartyWords(h)
    if party then bits[#bits + 1] = "(party: " .. party .. ")" end
    local text = table.concat(bits, " ")
    return (g.when and (g.when .. ": ") or "") .. (text ~= "" and text or "marked"), g.own
end
