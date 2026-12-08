local _, ns = ...

-- =========================================================
-- The short tale, the prose of the left page (1.0.4, from TaleBuild.lua):
-- the scenes a tale tells, { head, text, levels } each.
--  * the AI's own short tale, taken out of its book on import
--    (ns.TakeShortTale -> st.taleScenes);
--  * the built-in writer's own scenes, saved with its book in the same
--    place (NarratorScenes.lua lays them out from the story plan);
--  * for a book saved before that, each chapter cut to its strongest
--    sentences (Tale.Condense: only this older way).
-- =========================================================
local Tale = ns.tale
local Trim = Tale.Trim

local function WordCap(s, maxLen)
    s = Trim(s)
    if #s <= maxLen then return s end
    local cut = s:sub(1, maxLen)
    local space = cut:match("^(.*)%s+%S*$")
    if space and #space >= math.floor(maxLen * 0.4) then cut = space end
    return (cut:gsub("[%s,;:%-]+$", "")) .. "..."
end

-- ---------------------------------------------------------
-- The AI's own short tale, taken out of a book's text on import
-- ---------------------------------------------------------
Tale.SCENES_MAX, Tale.SCENE_CHARS = 12, 900

-- Returns the text without the block, and its scenes ({ head, text }) or nil
function ns.TakeShortTale(text)
    if type(text) ~= "string" or not text:find("hort tale", 1, true) then return text, nil end
    local lines, out, scenes = {}, {}, {}
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    local inside, cur = false, nil
    for _, line in ipairs(lines) do
        local plain = Trim(ns.StripColors(line)):gsub("^#+%s*", "")
        if not inside and plain:match("^[Ss]hort [Tt]ale:?%s*$") then
            inside = true
        elseif inside and (plain:match("^[Ee]nd of [Ss]hort [Tt]ale") or plain:match("^[Rr]un ID:")) then
            inside = false
            if plain:match("^[Rr]un ID:") then out[#out + 1] = line end
        elseif inside then
            local head = plain:match("^[Ss]cene%s*%d*:%s*(.+)$")
            local one = not cur and plain:match("^[Ll]ine:%s*(.+)$")
            if one then
                -- (the author 5 Dec) the AI's own line under the tale's title
                scenes.line = WordCap(one, 160)
            elseif head then
                if #scenes < Tale.SCENES_MAX then
                    cur = { head = head:sub(1, 60), text = "" }
                    scenes[#scenes + 1] = cur
                else
                    cur = nil
                end
            elseif cur and plain ~= "" and #cur.text < Tale.SCENE_CHARS then
                cur.text = Trim(cur.text .. " " .. Trim(line))
            end
        else
            out[#out + 1] = line
        end
    end
    if #scenes == 0 then return text, nil end
    local kept = {}
    for _, s in ipairs(scenes) do if s.text ~= "" then kept[#kept + 1] = s end end
    kept.line = scenes.line
    return (table.concat(out, "\n"):gsub("\n\n\n+", "\n\n")), (#kept > 0 and kept or nil)
end

-- ---------------------------------------------------------
-- The book's own words, made ready for the tale: the marks the book
-- draws (emblems, shots, margin marks) left out, an item mark keeps the
-- teller's words, a level mark becomes its own beat
-- ---------------------------------------------------------
local function Clean(line)
    line = line:gsub("%[emblem:[^%]]*%]", ""):gsub("%[Shot [^%]]*%]", ""):gsub("%[mark:[^%]]*%]", "")
    line = line:gsub("|T.-|t", ""):gsub("|A.-|a", "")
    line = line:gsub("%[item:%s*[^=%]]-%s*=%s*([^%]]-)%s*%]", "%1")
    return line
end

-- Level marks in a paragraph: { who, words } each, and the text without them
local function Levels(para)
    local beats = {}
    local rest = para:gsub("%[level:%s*([^=%]]-)%s+%d+%s*=%s*([^%]]-)%s*%]", function(who, words)
        beats[#beats + 1] = { who = Trim(who), words = Trim(words) }
        return ""
    end)
    return beats, Trim(rest:gsub("%s%s+", " "))
end

-- The footer lines a book ends on ("Bosses: 8 | Wipes: 0 | Deaths: 0",
-- "Foes: 14 | Deaths: 2", "Quests: 3", "Run ID: ..."): facts for the
-- reckoning, never prose for the tale (the leak seen in Shadowfang Keep)
local function IsFooterLine(plain)
    if plain:find("^Run ID:") then return true end
    if plain:find("[%.!?\"]") then return false end
    return plain:find("^%u[%a ]*:%s*%d+%s*|") ~= nil or plain:find("^%u[%a ]*:%s*%d+%s*$") ~= nil
end
Tale.IsFooterLine = IsFooterLine

-- The chapters of a book: { head, paras }
function Tale.Chapters(text)
    local list, cur = {}, nil
    for line in (tostring(text or "") .. "\n"):gmatch("([^\n]*)\n") do
        local plain = Trim(ns.StripColors(line))
        local head = plain:match("^[Cc]hapter%s+[%w]+:%s*(.+)$")
        if head then
            cur = { head = head, paras = {} }
            list[#list + 1] = cur
        elseif cur and plain ~= "" and not IsFooterLine(plain) then
            local c = Trim(Clean(line))
            if ns.StripColors(c):find("%a") then cur.paras[#cur.paras + 1] = c end
        end
    end
    return list
end

-- Sentences of a paragraph (colour codes kept; a quote stays whole)
local function Sentences(para)
    local out, buf, quote = {}, "", false
    for i = 1, #para do
        local ch = para:sub(i, i)
        buf = buf .. ch
        if ch == '"' then quote = not quote end
        if not quote and (ch == "." or ch == "!" or ch == "?") then
            local nxt = para:sub(i + 1, i + 1)
            if nxt == " " or nxt == "" or nxt == '"' or nxt == "|" then
                out[#out + 1] = Trim(buf)
                buf = ""
            end
        end
    end
    if Trim(buf) ~= "" then out[#out + 1] = Trim(buf) end
    return out
end
Tale.Sentences = Sentences

local function Words(s) return select(2, ns.StripColors(s):gsub("%S+", "")) end

-- A chapter in a few sentences: its first, then the strongest (a boss, a
-- fall, a real line, a friend named), in the book's order, about `most` words
local BOSS_HEX = ns.COLORS and ns.COLORS.boss
local STRONG = { " fell", " died", "wipe", "dead", " slain", " saved", " fled", "last breath", "brought down", "at last" }
function Tale.Condense(paras, most, names)
    local all = {}
    for p, para in ipairs(paras) do
        for s, sen in ipairs(Sentences(para)) do
            local low = ns.StripColors(sen):lower()
            local score = 0
            if p == 1 and s == 1 then score = score + 5 end
            if BOSS_HEX and sen:find("|cff" .. BOSS_HEX, 1, true) then score = score + 3 end
            if sen:find('"', 1, true) then score = score + 2 end
            for _, w in ipairs(STRONG) do if low:find(w, 1, true) then score = score + 2 break end end
            for _, n in ipairs(names or {}) do if low:find(n, 1, true) then score = score + 1 break end end
            all[#all + 1] = { at = #all + 1, text = sen, words = Words(sen), score = score }
        end
    end
    local pick = {}
    for _, x in ipairs(all) do pick[#pick + 1] = x end
    table.sort(pick, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.at < b.at end)
    local keep, n = {}, 0
    for _, x in ipairs(pick) do
        if n == 0 or n + x.words <= most then
            keep[x.at] = true
            n = n + x.words
        end
    end
    local out = {}
    for _, x in ipairs(all) do if keep[x.at] then out[#out + 1] = x.text end end
    return table.concat(out, " ")
end

-- The scenes the left page tells: { head, text, levels }
function Tale.Scenes(st)
    local names = {}
    for _, p in ipairs(Tale.Party(st)) do names[#names + 1] = p.first:lower() end
    local scenes = {}
    if type(st.taleScenes) == "table" and #st.taleScenes > 0 then
        for _, s in ipairs(st.taleScenes) do
            local raw = ns.CalmStoryColors and ns.CalmStoryColors(s.text or "", st) or (s.text or "")
            local levels, text = Levels(Clean(raw))
            -- (1.0.4: a built-in scene brings the talk behind its quotes)
            scenes[#scenes + 1] = { head = s.head, text = text, levels = levels, ai = not st.quick or nil,
                talk = st.quick and type(s.talk) == "table" and s.talk or nil }
        end
        -- (1.0.4: a built-in book's scenes were written from its story plan)
        return scenes, st.quick and "plan" or "ai"
    end
    -- a chapter in its strongest sentences: a quick book is already short
    local most = st.quick and 90 or 70
    local storyText = ns.CalmStoryColors and ns.CalmStoryColors(st.story, st) or st.story
    for _, ch in ipairs(Tale.Chapters(storyText)) do
        local levels, paras = {}, {}
        for _, para in ipairs(ch.paras) do
            local l, rest = Levels(para)
            for _, b in ipairs(l) do levels[#levels + 1] = b end
            if rest ~= "" then paras[#paras + 1] = rest end
        end
        local text = Tale.Condense(paras, most, names)
        if text ~= "" or #levels > 0 then scenes[#scenes + 1] = { head = ch.head, text = text, levels = levels } end
    end
    return scenes, st.quick and "quick" or "book"
end
