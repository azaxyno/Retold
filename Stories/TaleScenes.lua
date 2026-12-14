local _, ns = ...

-- =========================================================
-- The short tale, the prose of the left page (1.1.0, from TaleBuild.lua):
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

-- The footer lines a book ends on ("Bosses: 8 | Wipes: 0 | Deaths: 0",
-- "Foes: 14 | Deaths: 2", "Quests: 3", "Run ID: ..."): facts for the
-- reckoning, never prose for the tale (the leak seen in Shadowfang Keep)
local function IsFooterLine(plain)
    if plain:find("^Run ID:") then return true end
    if plain:find("[%.!?\"]") then return false end
    return plain:find("^%u[%a ]*:%s*%d+%s*|") ~= nil or plain:find("^%u[%a ]*:%s*%d+%s*$") ~= nil
end
Tale.IsFooterLine = IsFooterLine
-- (the two-page overhaul) A footer that ran on into a scene's words
-- ("... fell quiet behind them. Bosses: 2 | Wipes: 1 | Deaths: 0 |"): a
-- book whose short tale was taken in before the block ended at its
-- footer keeps it in the saved scene, so the tale drops it as it reads
local FOOT_KEYS = { "Bosses", "Boss kills", "Wipes", "Deaths", "Foes", "Quests", "Levels" }
function Tale.DropFooter(text)
    text = tostring(text or "")
    local cut
    for _, k in ipairs(FOOT_KEYS) do
        local a = text:find("%f[%a]" .. k .. ":%s*%d")
        if a and (not cut or a < cut) then cut = a end
    end
    local id = text:find("%f[%a]Run ID:")
    if id and (not cut or id < cut) then cut = id end
    if not cut then return text end
    return (text:sub(1, cut - 1):gsub("[%s|]+$", ""))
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
        elseif inside and (plain:match("^[Ee]nd of [Ss]hort [Tt]ale") or plain:match("^[Rr]un ID:") or IsFooterLine(plain)) then
            -- (the block also ends at the book's footer: an AI that leaves
            -- out "End of short tale" must not get the footer into a scene,
            -- and the book keeps its footer and its Run ID)
            inside = false
            if not plain:match("^[Ee]nd of [Ss]hort [Tt]ale") then out[#out + 1] = line end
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
-- (1.3, the chronicler's page) with `inline`, a step that has words leaves a
-- token where it stood, "\2<n>\3" (n = its place in the scene's levels), so the
-- page can tell it where it happened (Tale.InlineLevels, TaleBuild.lua)
local function Levels(para, inline)
    local beats = {}
    local rest = para:gsub("%[level:%s*([^=%]]-)%s+(%d+)%s*=%s*([^%]]-)%s*%]", function(who, n, words)
        beats[#beats + 1] = { who = Trim(who), n = tonumber(n), words = Trim(words) }
        if inline and beats[#beats].words ~= "" then return " \2" .. #beats .. "\3 " end
        return ""
    end)
    return beats, Trim(rest:gsub("%s%s+", " "))
end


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
        if ch == '"' then
            quote = not quote
            -- (a quote that ends its sentence inside the marks: ... a shortcut?" Then)
            if not quote and para:sub(i - 1, i - 1):find("[%.!%?]") and para:sub(i + 1, i + 1) == " " then
                out[#out + 1] = Trim(buf)
                buf = ""
            end
        end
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

-- ---------------------------------------------------------
-- (10 Dec, the approved spread; open time only, the book stays as it is)
-- ---------------------------------------------------------
-- The first mention's ", a gnome warlock," is the full book's: Page 1 keeps
-- the name alone ("Corvin, a gnome warlock, told them" -> "Corvin told them")
Tale.CLASS_WORDS = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }
function Tale.StripAppositive(text)
    text = tostring(text or "")
    for _, cls in ipairs(Tale.CLASS_WORDS) do
        for _, race in ipairs({ "%a+", "%a+ %a+" }) do
            local pat = ", an? " .. race .. " " .. cls .. "([,%.!%?])"
            text = text:gsub(pat, function(p) return p == "," and "" or p end)
        end
    end
    return text
end
-- Page 1 calls the company by first name ("Corvin Tinkerfoot" -> "Corvin")
function Tale.FirstNames(text, party)
    text = tostring(text or "")
    for _, p in ipairs(party or {}) do
        local full, first = tostring(p.name or ""), tostring(p.first or "")
        if first ~= "" and full ~= first and full:find(" ", 1, true) then
            local out, at = {}, 1
            while true do
                local a, b = text:find(full, at, true)
                if not a then break end
                out[#out + 1] = text:sub(at, a - 1) .. first
                at = b + 1
            end
            out[#out + 1] = text:sub(at)
            text = table.concat(out)
        end
        -- (a surname from the character's profile, inked with the name: "|cff..Corvin Tinkerfoot|r")
        if first ~= "" then
            local esc = first:gsub("(%W)", "%%%1")
            text = text:gsub("(" .. esc .. ")%s+[%u\195-\244][^%s|]*(|r)", "%1%2")
        end
    end
    return text
end
-- a short sentence that only quotes one word of shorthand ('Wrenna said "oom".')
-- leaves Page 1 (books written before the writer's own stoplist)
function Tale.DropShorthand(text)
    local Short = ns.narratorScenes and ns.narratorScenes.Shorthand
    if not Short then return text end
    local keep = {}
    for _, sen in ipairs(Sentences(tostring(text or ""))) do
        local plain = ns.StripColors(sen)
        local quotes = select(2, plain:gsub('"', ""))
        if not (quotes == 2 and Short(plain) and select(2, plain:gsub("%S+", "")) <= 6) then keep[#keep + 1] = sen end
    end
    local out = Trim(table.concat(keep, " "))
    return ns.StripColors(out):find("%a") and out or text
end
-- (a sentence that leans on the one before, "It was ...", keeps it: never lifted)
local function Leans(sen)
    local Sc = ns.narratorScenes
    return sen ~= nil and Sc and Sc.Leans and Sc.Leans(sen) and true or false
end
-- A scene's first talk card whose quote the scene's words hold becomes the
-- scene's Dialogue Beat (sc.beat: the line quoted and the one after it,
-- shorthand left out, and every line for "+N lines"); the sentence that
-- quoted it leaves the words, so the talk is told once.
Tale.BEAT_LINES = 2
-- (10 Dec) a line as the words and a card hold it, to tell one from the
-- other: no colours, no case, no closing mark ("Jholy shit i didnt know.")
local function SameLine(a, b)
    local function N(x)
        x = ns.StripColors(tostring(x or "")):lower():gsub("%.%.%.$", "")
        return (x:gsub("^[%s%p]+", ""):gsub("[%s%p]+$", ""))
    end
    a, b = N(a), N(b)
    if a == "" or b == "" then return false end
    if a == b then return true end
    local short, long = a, b
    if #short > #long then short, long = long, short end
    return #short >= 8 and long:sub(1, #short) == short
end
-- does a sentence quote one of these lines
local function QuotesOne(sen, lines)
    for q in ns.StripColors(tostring(sen or "")):gmatch('"([^"]+)"') do
        for _, l in ipairs(lines) do
            if type(l) == "table" and SameLine(q, l.text) then return true end
        end
    end
    return false
end
-- (10 Dec) a sentence that answers the one before it ("Bramwell answered:
-- ...") is never left behind a sentence it did not answer
local REPLY = { "answered", "replied", "shot back", "fired back", "came back with", "went on", "added" }
local function Replies(sen)
    local plain = ns.StripColors(tostring(sen or "")):lower()
    for _, v in ipairs(REPLY) do
        if plain:find("^%S+ " .. v .. "[:%s,]") then return true end
    end
    -- (12 Dec) the raid book's answers: "To which Garrick said, ...",
    -- "Garrick had an answer ready: ..."
    return plain:find("^to which ") ~= nil or plain:find("^%S+ had an answer ready") ~= nil
end
Tale.LiftQuotesOne, Tale.LiftReplies = QuotesOne, Replies
function Tale.LiftTalk(sc)
    if type(sc) ~= "table" or type(sc.talk) ~= "table" then return end
    local Short = ns.narratorScenes and ns.narratorScenes.Shorthand
    for k, tk in ipairs(sc.talk) do
        local lines = type(tk.lines) == "table" and tk.lines or {}
        if tk.kind ~= "words" and type(tk.w) == "string" and tk.w ~= "" and #lines > 0 then
            local text = tostring(sc.text or "")
            local list, hit = Sentences(text), nil
            for i, sen in ipairs(list) do if sen:find('"' .. tk.w, 1, true) then hit = i break end end
            if hit and Leans(list[hit + 1]) then hit = nil end
            if hit then
                -- (the quoted line, then the one after it; a word of shorthand never shows)
                local from = 1
                for i, l in ipairs(lines) do
                    if type(l) == "table" and type(l.text) == "string" and l.text:sub(1, #tk.w) == tk.w then from = i break end
                end
                local shown = {}
                for i = from, #lines do
                    local l = lines[i]
                    if #shown >= Tale.BEAT_LINES then break end
                    if type(l) == "table" and type(l.text) == "string" and not (Short and Short('"' .. l.text .. '"')) then shown[#shown + 1] = l end
                end
                -- (10 Dec) the sentences right after it that quote a line the
                -- beat shows leave with it: the answer goes with its question,
                -- never told twice nor left to answer the sentence before
                local last = hit
                while list[last + 1] and QuotesOne(list[last + 1], shown) do last = last + 1 end
                -- (an answer still left behind, or a sentence that leans on
                -- the lifted ones: the scene keeps its words, nothing lifted)
                if Replies(list[last + 1]) or (last > hit and Leans(list[last + 1])) then shown = {} end
                for _ = hit, last do table.remove(list, hit) end
                local rest = Trim(table.concat(list, " "))
                if #shown > 0 and ns.StripColors(rest):find("%a") then
                    sc.text = rest
                    sc.beat = { lines = shown, all = lines, more = math.max(0, #lines - #shown), kind = tk.kind }
                    table.remove(sc.talk, k)
                    return
                end
            end
        end
    end
end
-- (1.3) a scene of the new Page 1: its card of kind "stage" (NarratorScenesV2
-- V.Seal) is its staged block, every line it shows, and every line of the
-- exchange behind "+N lines"
function Tale.LiftStage(sc)
    if type(sc) ~= "table" or type(sc.talk) ~= "table" then return end
    for k, tk in ipairs(sc.talk) do
        if tk.kind == "stage" and type(tk.lines) == "table" then
            local from, n = tonumber(tk.from) or 1, tonumber(tk.shown) or #tk.lines
            local shown = {}
            for i = from, math.min(#tk.lines, from + n - 1) do
                local l = tk.lines[i]
                if type(l) == "table" and type(l.text) == "string" then shown[#shown + 1] = l end
            end
            if #shown > 0 then
                sc.beat = { lines = shown, all = tk.lines, more = math.max(0, #tk.lines - #shown), kind = "stage" }
                table.remove(sc.talk, k)
            end
            return
        end
    end
end
-- (a book with no talk card for a scene: the lines quoted as "Name asked:
-- "..."" one after another, two at most, stand as its beat instead)
function Tale.LiftQuoted(sc, party)
    if type(sc) ~= "table" or sc.beat then return end
    local firsts = {}
    for _, p in ipairs(party or {}) do if p.first then firsts[p.first] = true end end
    local list = Sentences(tostring(sc.text or ""))
    local from, lines
    for i, sen in ipairs(list) do
        local who, said = ns.StripColors(sen):match('^(%S+)[^:"]-:%s*"(.+)"%s*$')
        if who and firsts[who] and said and not said:find('"', 1, true) then
            if lines and from + #lines == i and #lines < Tale.BEAT_LINES then
                lines[#lines + 1] = { who = who, text = said }
            elseif not lines then
                from, lines = i, { { who = who, text = said } }
            end
        elseif lines then
            break
        end
    end
    if not lines or Leans(list[from + #lines]) or Replies(list[from + #lines]) then return end
    for _ = 1, #lines do table.remove(list, from) end
    local rest = Trim(table.concat(list, " "))
    if not ns.StripColors(rest):find("%a") then return end
    sc.text = rest
    sc.beat = { lines = lines, all = lines, more = 0, kind = "quote" }
end

-- The scenes the left page tells: { head, text, levels }
function Tale.Scenes(st)
    local names = {}
    local party = Tale.Party(st)
    for _, p in ipairs(party) do names[#names + 1] = p.first:lower() end
    local scenes = {}
    if type(st.taleScenes) == "table" and #st.taleScenes > 0 then
        for _, s in ipairs(st.taleScenes) do
            local raw = ns.CalmStoryColors and ns.CalmStoryColors(s.text or "", st) or (s.text or "")
            local levels, text = Levels(Clean(Tale.DropFooter(raw)), st.quick and s.v2 and true or false)
            -- (1.1.0: a built-in scene brings the talk behind its quotes,
            -- and the moments of the run it tells, startT to endT in
            -- seconds from the run's first line, for the map and the ribbon)
            local t0, t1 = st.quick and tonumber(s.startT) or nil, st.quick and tonumber(s.endT) or nil
            if text ~= "" or #levels > 0 then
                local talk
                if st.quick and type(s.talk) == "table" then
                    talk = {}
                    for i, tk in ipairs(s.talk) do talk[i] = tk end
                end
                if st.quick then text = Tale.DropShorthand(Tale.FirstNames(Tale.StripAppositive(text), party)) end
                local sc = { head = s.head, text = text, levels = levels,
                    ai = not st.quick or nil, talk = talk,
                    startT = t0 and t1 and t0 or nil, endT = t0 and t1 and math.max(t0, t1) or nil }
                if st.quick and s.v2 then
                    -- (1.3, a page written by the new Page 1: its staged block is
                    -- the scene's only lifted talk, drawn where its text marks it)
                    sc.v2 = true
                    Tale.LiftStage(sc)
                else
                    Tale.LiftTalk(sc)
                    if st.quick then Tale.LiftQuoted(sc, party) end
                end
                scenes[#scenes + 1] = sc
            end
        end
        -- (1.1.0: a built-in book's scenes were written from its story plan)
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
