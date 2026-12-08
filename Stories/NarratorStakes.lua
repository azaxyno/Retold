-- Retold - NarratorStakes.lua (1.0)
-- What a quest giver said that is worth a quote. The built-in writer used
-- to quote whatever came first ("Are you prepared for your next task?",
-- a murloc that was never there); a real book quotes the line that lands:
-- the news, the fear, the loss ("As I had feared, the cure does not
-- work"). Each sentence is weighed by the lexicon's stakes words
-- (NarratorLexicon.lua, L.stakes); filler weighs nothing. Data only: the
-- tale (NarratorTale.lua) decides where a quote goes. Local only.
local _, ns = ...
local S = ns.narratorSpeech

local K = {}
ns.narratorStakes = K

-- what may follow a cue in the same word ("sick" + "ness", "demon" +
-- "ic"); anything else is another word ("mad" in "made")
local ENDING = { s = true, es = true, d = true, ed = true, ing = true, ness = true, ly = true, ful = true, ic = true, ous = true,
    er = true, ers = true, ies = true, ened = true, en = true, ion = true, ions = true }

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- the sentences of a text, as written
local function Sentences(text)
    local out = {}
    for s in (tostring(text or "") .. " "):gmatch("(.-[%.!%?]+[\"']?)%s+") do
        s = Trim(s)
        if s ~= "" then out[#out + 1] = s end
    end
    if #out == 0 and Trim(text) ~= "" then out[1] = Trim(text) end
    return out
end
K.Sentences = Sentences

-- How much one sentence weighs (0: filler or plain words)
function K.Weigh(sentence)
    local L = ns.NarratorLexicon()
    local low = tostring(sentence or ""):lower()
    if low == "" then return 0 end
    for _, f in ipairs(L.stakesFiller or {}) do
        if low:find(f, 1, f:find("%%") == nil) then return 0 end
    end
    -- words as written: a name in the middle of a sentence ("the
    -- Darkshore") is no "dark"
    local words, n = {}, 0
    for w in tostring(sentence):gmatch("[%a']+") do
        n = n + 1
        if n == 1 or not w:find("^%u") then words[#words + 1] = w:lower() end
    end
    local weight = 0
    for _, tier in ipairs(L.stakes or {}) do
        for _, cue in ipairs(tier.cues) do
            local hit = false
            if cue:find(" ", 1, true) then
                hit = low:find(cue, 1, true) ~= nil
            else
                for _, w in ipairs(words) do
                    if w == cue or (w:sub(1, #cue) == cue and ENDING[w:sub(#cue + 1)]) then hit = true break end
                end
            end
            if hit then weight = weight + tier.w end
        end
    end
    return weight
end

-- The best words of a text, fit to print: one sentence (two when the
-- first is short and the second weighs too), at most max letters, never
-- one with a swear, a link or a stage direction. Returns words, weight;
-- nil when nothing in it weighs at least least (default 3).
function K.Best(text, max, least)
    max, least = max or 130, least or 3
    text = ns.StripColors and ns.StripColors(tostring(text or "")) or tostring(text or "")
    local list = Sentences(text)
    -- the first sentence that weighs: in a real speech the news comes
    -- first ("As I had feared, the cure does not work.")
    local best, bestW, bestI
    for i, s in ipairs(list) do
        -- (a sentence the log cut short, "...", is never quoted)
        if #s <= max and not s:find("[<>|%[%]]") and not s:find("%.%.%.") and not (S and S.HasSwear and S.HasSwear(s))
            and select(2, s:gsub("%S+", "")) >= 4 then
            local w = K.Weigh(s)
            if w >= least then best, bestW, bestI = s, w, i break end
        end
    end
    if not best then return nil end
    -- a short sentence takes the next one along when that one weighs too
    local nx = list[bestI + 1]
    if nx and #best < 60 and #best + #nx + 1 <= max + 60 and K.Weigh(nx) > 0 and not nx:find("[<>|%[%]]") and not nx:find("%.%.%.") then
        best = best .. " " .. nx
    end
    -- a line cut from a longer speech keeps no dangling quote marks
    best = best:gsub('^"', ""):gsub('"$', "")
    return best, bestW
end
