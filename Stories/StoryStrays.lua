-- Retold - StoryStrays.lua (1.0; 1.1.0: hard facts only)
-- An AI telling held against the recording it comes in for (A28), before
-- it is kept. Only what can be counted is checked (the author, 9 Dec:
-- "only real data"; RPChronicler-next/IMPORT_CHECK_FACTS_DESIGN.txt):
--  * The footer, number by number: Bosses, Wipes, Deaths (dungeon and
--    raid); Foes, Quests, Levels, Deaths (open world). The template lets
--    a zero part be left out, so a footer without Deaths (or a dungeon
--    footer without Wipes, or an open-world footer without Foes or
--    Quests) says none.
--  * Whole-run claims, read only where the book speaks of the whole run:
--    the Back cover line and the short tale's "Line:" sentence (inside a
--    chapter "nobody fell" is often true of one fight). Each claim is one
--    row of CLAIMS.
-- Names, bosses, items, quotes, places, lore and prose are never checked:
-- telling the world is the AI's job. A built-in book from the same run
-- always comes out clean.
-- One fact is enough (STRAY_LINE): the import page (UI_StoryImport.lua)
-- asks "Keep it, marked" or "Don't import"; a kept story carries
-- st.trust.free, shown as "Told freely" on its details and sent with it
-- when it is shared. ns.SealStory starts every new seal without it, so a
-- truer import clears the mark.
-- (In character the mark would read: "The count in this tale is not the
-- count of that day.")
local _, ns = ...

ns.STRAY_LINE = 1           -- facts that differ before the warning
local LIST_MAX = 8          -- facts kept on the book, for the hover

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
-- "1 death", "2 deaths"
local ONE = { bosses = "boss", wipes = "wipe", deaths = "death", foes = "foe", quests = "quest" }
local function Noun(label, n)
    label = tostring(label):lower()
    return tostring(n) == "1" and ONE[label] or label
end
local function Plain(s) return ns.StripColors and ns.StripColors(tostring(s or "")) or tostring(s or "") end

-- Deaths: the log sometimes writes one fall twice (short name, then full
-- name, the same second). Returns the falls (one per person within 3
-- seconds) and the lines as read; a book may say either.
local function Deaths(run)
    local M = ns.narratorMoments
    local ok, read = pcall(function() return M.Read(run) end)
    if not (ok and type(read) == "table" and read.happened) then return nil end
    local list = read.happened.deaths or {}
    local last, falls = {}, 0
    for _, e in ipairs(list) do
        local t = tonumber(e.t) or 0
        if not (last[e.who] and t - last[e.who] <= 3) then falls = falls + 1 end
        last[e.who] = t
    end
    return falls, math.max(#list, tonumber(read.happened.deathLines) or 0)
end

-- What the recording counts: low and high (equal but for deaths), or nil
-- when the run does not record it
local function Count(run, key)
    if key == "kills" then
        local seen, n = {}, 0
        for _, b in ipairs(type(run.bossKills) == "table" and run.bossKills or {}) do
            if not seen[b] then seen[b] = true n = n + 1 end
        end
        return n, n
    end
    if key == "deaths" then return Deaths(run) end
    local field = ({ wipes = "wipes", foes = "foesDefeated", quests = "questsDone" })[key]
    local n = field and tonumber(run[field])
    if key == "wipes" then n = n or 0 end
    if n then return n, n end
end

local LABEL = { kills = "Bosses", wipes = "Wipes", deaths = "Deaths", foes = "Foes", quests = "Quests" }
local FOOT_ORDER = { "kills", "wipes", "deaths", "foes", "quests" }

-- Numbers as a back cover writes them ("no deaths" is a zero)
local NUM = { no = 0, zero = 0, one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9, ten = 10,
    eleven = 11, twelve = 12, thirteen = 13, fourteen = 14, fifteen = 15, sixteen = 16, seventeen = 17, eighteen = 18,
    nineteen = 19, twenty = 20 }

-- The whole-run claims. A row is one claim:
--   count  what the recording counts (Count above)
--   says   "none": a phrase says there were none (find patterns, on the
--          lower-case plain words); "more": a number right before one of
--          its nouns is more than recorded; "fewer": fewer than recorded
-- A new claim is one more row.
local function NoneOf(subjects, verbs)
    local out = {}
    for _, s in ipairs(subjects) do
        -- (up to three words between: "no one in the party fell")
        for _, v in ipairs(verbs) do out[#out + 1] = "%f[%a]" .. s .. "%s+%a*%s*%a*%s*%a*%s*" .. v .. "%f[%A]" end
    end
    return out
end
local CLAIMS = {
    { count = "deaths", says = "none", find = NoneOf({ "nobody", "no one", "none", "not one", "not a soul" },
        { "fell", "fallen", "died", "was lost", "were lost" }) },
    { count = "deaths", says = "none", find = { "%f[%a]without a death", "%f[%a]without a single death", "%f[%a]without a loss",
        "%f[%a]without a single loss", "%f[%a]without loss%f[%A]", "%f[%a]all%s+%a*%s*walked out alive" } },
    { count = "wipes", says = "none", find = { "%f[%a]without a wipe", "%f[%a]without a single wipe", "%f[%a]never wiped" } },
    { count = "kills", says = "more", nouns = { bosses = true, boss = true } },
    { count = "foes", says = "more", nouns = { foes = true } },
    { count = "quests", says = "more", nouns = { quests = true } },
    { count = "deaths", says = "fewer", nouns = { death = true, deaths = true, fell = true } },
    { count = "wipes", says = "fewer", nouns = { wipe = true, wipes = true } },
}
ns.STRAY_CLAIMS = CLAIMS

-- The words, each with what follows it up to the next word
local function Tokens(text)
    local out = {}
    for w, sep in text:gmatch("([%w']+)([^%w']*)") do out[#out + 1] = { w = w, sep = sep } end
    return out
end
-- "fell" counts only where it ends the thought ("two fell", "two fell
-- before the end"), never "one fell swoop"
local AFTER_FELL = { ["and"] = true, but = true, ["to"] = true, ["in"] = true, before = true, at = true, as = true, that = true, there = true }
local function FellEnds(tok, i)
    if tok[i].sep:find("[%.,;:!%?]") or not tok[i + 1] then return true end
    return AFTER_FELL[tok[i + 1].w] == true
end

-- "no one fell", "not one fell", "every one fell" are not counts
local NOT_A_COUNT = { no = true, ["not"] = true, every = true, any = true }

-- Every claim the words make: { row, said, phrase }
local function Claims(text)
    local low = Plain(text):lower():gsub("%s+", " ")
    local found = {}
    for _, row in ipairs(CLAIMS) do
        if row.says == "none" then
            for _, pat in ipairs(row.find) do
                local a, b = low:find(pat)
                if a then found[#found + 1] = { row = row, said = 0, phrase = low:sub(a, b) } break end
            end
        else
            local tok = Tokens(low)
            for i = 2, #tok do
                local noun, prev = tok[i].w, tok[i - 1]
                local n = row.nouns[noun] and (NUM[prev.w] or tonumber(prev.w))
                local before = tok[i - 2] and tok[i - 2].w
                if n and prev.sep:find("^%s+$") and not NOT_A_COUNT[before or ""] and not (noun == "fell" and not FellEnds(tok, i)) then
                    local phrase = prev.w .. " " .. noun
                    -- "more than 8 bosses", "over eight foes": at least one more
                    local m2, m1 = tok[i - 3], tok[i - 2]
                    if m1 and (m1.w == "over" or (m1.w == "than" and m2 and m2.w == "more")) then
                        n = n + 1
                        phrase = (m1.w == "over" and "over " or "more than ") .. phrase
                    end
                    found[#found + 1] = { row = row, said = n, phrase = phrase }
                end
            end
        end
    end
    return found
end

-- ns.StoryStrays(text, run) -> list, tooMany. Each entry is a plain fact,
-- { kind = "count" | "claim", text = "Label: said, recorded N" } (a claim
-- says its words in quotes). No run: nothing can be checked ({}, false).
function ns.StoryStrays(text, run)
    if type(text) ~= "string" or type(run) ~= "table" then return {}, false end
    local raw = ns.NormalizeStoryText and ns.NormalizeStoryText(text) or text
    -- the short tale comes after the footer: its "Line:" is a claim, and
    -- without it the footer is the book's last lines again
    local body, tale = raw, nil
    if ns.TakeShortTale then
        local ok, b, t = pcall(ns.TakeShortTale, raw)
        if ok and type(b) == "string" then body, tale = b, t end
    end
    local okMeta, meta = pcall(ns.ParseStoryMeta, body)
    if not okMeta or type(meta) ~= "table" then meta = {} end
    local out, seen = {}, {}
    local function Add(kind, key, said, real)
        local t = LABEL[key] .. ": " .. said .. ", recorded " .. real
        if seen[t] then return end
        seen[t] = true
        out[#out + 1] = { kind = kind, text = t }
    end
    -- the footer
    local dungeonFoot = meta.kills ~= nil
    local hasFoot = meta.kills or meta.wipes or meta.deaths or meta.foes or meta.quests or meta.levels
    if hasFoot then
        for _, key in ipairs(FOOT_ORDER) do
            local said = tonumber(meta[key])
            -- (a part left out is a zero: Deaths always, Wipes in a dungeon,
            -- Foes and Quests in the open world)
            if said == nil and (key == "deaths" or (key == "wipes" and dungeonFoot)
                or ((key == "foes" or key == "quests") and not dungeonFoot)) then said = 0 end
            local lo, hi = Count(run, key)
            if said and lo and (said < lo or said > hi) then Add("count", key, said, lo) end
        end
        if meta.levels and tonumber(run.levelStart) and tonumber(run.levelEnd) then
            local a, b = tostring(meta.levels):match("(%d+)%D+(%d+)")
            if a and (tonumber(a) ~= tonumber(run.levelStart) or tonumber(b) ~= tonumber(run.levelEnd)) then
                out[#out + 1] = { kind = "count", text = "Levels: " .. a .. " -> " .. b .. ", recorded " .. run.levelStart .. " -> " .. run.levelEnd }
            end
        end
    end
    -- the whole-run claims
    local whole = Trim((meta.back or "") .. " " .. (type(tale) == "table" and tale.line or ""))
    if whole ~= "" then
        for _, c in ipairs(Claims(whole)) do
            local lo, hi = Count(run, c.row.count)
            local wrong = lo and ((c.row.says == "none" and lo > 0) or (c.row.says == "more" and c.said > hi)
                or (c.row.says == "fewer" and c.said < lo))
            if wrong then Add("claim", c.row.count, "\"" .. c.phrase .. "\"", lo) end
        end
    end
    return out, #out >= ns.STRAY_LINE
end

-- The import page keeps a story the player chose to keep: it is marked
-- "Told freely" with what strayed (at most LIST_MAX, "kind:text")
function ns.MarkToldFreely(storyId, list)
    local st = type(storyId) == "table" and storyId or (ns.FindStory and ns.FindStory(storyId))
    if type(st) ~= "table" or type(st.trust) ~= "table" then return false end
    local kept = {}
    for _, e in ipairs(type(list) == "table" and list or {}) do
        if #kept >= LIST_MAX then break end
        if type(e) == "table" and e.text then kept[#kept + 1] = tostring(e.kind or "name") .. ":" .. tostring(e.text):sub(1, 80) end
    end
    st.trust.free = { n = type(list) == "table" and #list or 0, list = kept }
    ns.Debug("run", "story kept, told freely (" .. st.trust.free.n .. " facts differ from the recording)")
    if ns.Notify then ns.Notify("shelfChanged", st.shelf) end
    return true
end

-- The strays a book carries: { n, list } (list empty on a friend's book:
-- only the count travels), or nil. An older book reads as not checked.
function ns.StoryToldFreely(st)
    if type(st) ~= "table" or type(st.trust) ~= "table" then return nil end
    local free = st.trust.free
    if type(free) == "table" and (tonumber(free.n) or 0) > 0 then return { n = tonumber(free.n), list = free.list or {} } end
    local from = type(st.trust.from) == "table" and st.trust.from or nil
    if from and (tonumber(from.free) or 0) > 0 then return { n = tonumber(from.free), list = {} } end
    return nil
end

-- One fact in plain words, for the import page and the hover:
-- "3 quests (the recording has 1)", "says \"nobody fell\" (the recording
-- has 2 deaths)". Anything else (a mark from before 1.1.0) is its text.
function ns.StrayWords(entry)
    local kind, text
    if type(entry) == "table" then kind, text = entry.kind, entry.text
    else kind, text = tostring(entry or ""):match("^(%a+):(.*)$") end
    if not kind then return tostring(entry or "") end
    text = Plain(text)
    local label, said, real = text:match("^(.-): (.-), recorded (.+)$")
    if kind == "count" and label == "Levels" then
        return "levels " .. said .. " (the recording has " .. real .. ")"
    elseif kind == "count" and label then
        return said .. " " .. Noun(label, said) .. " (the recording has " .. real .. ")"
    elseif kind == "claim" and label then
        return "says " .. said .. " (the recording has " .. real .. " " .. Noun(label, real) .. ")"
    end
    return text
end
