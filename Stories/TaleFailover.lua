local _, ns = ...

-- =========================================================
-- The short tale, the lower half of Page 2 (1.1.0, writer overhaul
-- phase 5). A run with finds worth showing has its spoils there
-- (TaleSpoils.lua). A run without them used to leave the place empty.
-- Now it is the first of these that the run can fill, in this order:
--   spoils   the finds worth showing (as before)
--   words    one to three lines someone really said, as the tale and
--            its talk cards hold them, else from the run's own talk
--   moments  two or three things that happened: a fall told twice, a
--            close call, the lord that held out longest, a step gained,
--            the errands seen through
--   road     the places crossed, in order, and the foes met at each
-- Facts only: every row is a line that was said or a count the run
-- kept; nothing is made up and no figure is shown as a figure. Data
-- only (UI_Tale.lua draws the rows); nothing is saved, so older books,
-- shared books and AI books get the same page with no data step.
-- In character: the heads and the rows are worded here, where shown;
-- a later full in-character telling changes only these strings.
-- =========================================================
local Tale = ns.tale
local Count, First = Tale.Count, Tale.First

Tale.PAGE2 = {
    rows = 3,           -- rows under the head, at most
    wordsSure = 2,      -- kept lines that win over moments by their number alone
    quoteMax = 96,      -- letters of a kept line; a longer one ends in "..."
    fightLong = 45,     -- seconds: a road fight this long may be "the longest fight"
    momentsMin = 2,     -- moments are shown only when there are this many,
    weighty = 1,        -- and at least this many of them are more than routine
    foes = 2,           -- foes named for one place on the road
}
Tale.PAGE2_HEAD = { words = "Words kept", moments = "Moments remembered", road = "The road taken" }

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end
local function Plain(s)
    s = ns.StripColors(tostring(s or "")):gsub("|H.-|h", ""):gsub("|h", "")
    s = s:gsub("%[level:[^=%]]*=%s*([^%]]-)%s*%]", "%1"):gsub("%[item:[^=%]]-=%s*([^%]]-)%s*%]", "%1")
    return s
end
local function List(names)
    local n = #names
    if n == 0 then return "" end
    if n == 1 then return names[1] end
    return table.concat(names, ", ", 1, n - 1) .. " and " .. names[n]
end
local function Inked(p, first)
    return p and p.ink and ("|cff" .. p.ink .. first .. "|r") or first
end

-- ---------------------------------------------------------
-- words: lines someone really said
-- ---------------------------------------------------------
-- A line fit to keep: plain letters only (a line in another tongue is
-- kept as the book wrote it), not a single stray word
function Tale.KeptLine(q)
    q = Trim(Plain(q):gsub("%s+", " "))
    q = q:gsub("^[\"']+", ""):gsub("[\"']+$", ""):gsub("[%.,;:]+$", "")
    if q == "" or q:find("[\128-\255]") or q:find("|", 1, true) then return nil end
    if #q < 6 and not q:find("%s") then return nil end
    local most = Tale.PAGE2.quoteMax
    if #q > most then q = q:sub(1, most - 3):gsub("%s+%S*$", "") .. "..." end
    return q
end

-- The quotes of a text with who said each: the party member named in
-- the same sentence before the quote. A quote with nobody named beside
-- it ("She said ...") is left out rather than guessed; what an NPC says
-- (written in the NPC ink) is never a kept word.
local function QuotesOf(text, byFirst, into, seen, kind)
    local npc = tostring(ns.COLORS and ns.COLORS.npcSaid or ""):lower()
    text = tostring(text or ""):gsub("|[cC]%x%x(%x%x%x%x%x%x)(\"[^\"]*\")", function(hex, q)
        if hex:lower() == npc then return " ~ " end
    end)
    text = Plain(text)
    local pos, fragFrom = 1, 1
    while true do
        local a, b, q = text:find("\"([^\"]+)\"", pos)
        if not a then break end
        local frag = text:sub(fragFrom, a - 1)
        -- (the sentence the quote stands in: after the last full stop)
        local cut, at = 0, 1
        while true do
            local _, e = frag:find("[%.!%?][\"']?%s", at)
            if not e then break end
            cut, at = e, e + 1
        end
        frag = " " .. frag:sub(cut + 1) .. " "
        local who, first
        for name, p in pairs(byFirst) do
            local i = frag:find("[^%a]" .. name:gsub("%p", "%%%0") .. "[^%a]")
            if i and (not first or i < first) then who, first = name, i end
        end
        local line = who and Tale.KeptLine(q)
        if line and not seen[line:lower()] then
            seen[line:lower()] = true
            into[#into + 1] = { who = who, text = line, kind = kind or "quote" }
        end
        pos, fragFrom = b + 1, b + 1
    end
end

-- The lines the tale's talk cards open from (a chant, a quote): the
-- card knows who said them
local function CardWords(scenes, byFirst, into, seen)
    local function Key(s) return (tostring(s or ""):lower():gsub("[^%w%s]", ""):gsub("%s+", " ")) end
    for _, sc in ipairs(scenes or {}) do
        for _, tk in ipairs(type(sc.talk) == "table" and sc.talk or {}) do
            if (tk.kind == "chant" or tk.kind == "quote") and type(tk.w) == "string" then
                local want = Key(tk.w)
                for _, l in ipairs(type(tk.lines) == "table" and tk.lines or {}) do
                    local who = type(l) == "table" and type(l.who) == "string" and First(l.who) or nil
                    local said = who and Key(l.text) or ""
                    -- (a line under three letters, ":D" or "k", is inside almost any line: it never counts as a match)
                    local function Letters(s) return #(s:gsub("[^%a]", "")) end
                    if who and byFirst[who] and Letters(want) >= 3 and Letters(said) >= 3
                        and (said:find(want, 1, true) or want:find(said, 1, true)) then
                        local line = Tale.KeptLine(tk.w)
                        if line and not seen[line:lower()] then
                            seen[line:lower()] = true
                            into[#into + 1] = { who = who, text = line, kind = tk.kind, flag = true }
                        end
                        break
                    end
                end
            end
        end
    end
end

-- The run's own talk, when its recording is kept and the tale quotes
-- nothing: a chant, a line that landed, a line in character or in
-- another tongue; never table talk
local function RunWords(st, byFirst, into, seen)
    local run = ns.StoryRun and ns.StoryRun(st) or nil
    local M, S = ns.narratorMoments, ns.narratorSpeech
    if not (run and M and M.Read and S and S.Tidy) then return end
    local read = Tale.RunRead(run)
    if type(read) ~= "table" then return end
    for _, u in ipairs(read.utts or {}) do
        local who = u.who and First(u.who) or nil
        if who and byFirst[who] and not u.throwaway and not u.whisper and (u.cheer or u.landed or u.inCharacter or u.tongue or u.isComeback) then
            local okT, tidy = pcall(S.Tidy, u.text, read.people and read.people.Cap)
            local line = okT and tidy and Tale.KeptLine(tidy) or nil
            if line and not seen[line:lower()] then
                seen[line:lower()] = true
                into[#into + 1] = { who = who, text = line, kind = u.cheer and "chant" or "quote",
                    flag = (u.cheer or u.landed or u.inCharacter or u.tongue) and true or nil }
            end
        end
    end
end

-- Is a quoted line one the run itself marks (a chant, a line that
-- landed, in character or in another tongue)? Asked only for a line
-- that stands alone, so the recording is read at most once.
local function Marked(st, text)
    local run = ns.StoryRun and ns.StoryRun(st) or nil
    local read = run and Tale.RunRead(run)
    if type(read) ~= "table" then return false end
    local function Key(s) return (tostring(s or ""):lower():gsub("[^%w%s]", ""):gsub("%s+", " ")) end
    local want = Key(text):gsub("%s*$", "")
    if want == "" then return false end
    for _, u in ipairs(read.utts or {}) do
        if (u.cheer or u.landed or u.inCharacter or u.tongue) and not u.throwaway then
            local said = Key(u.text)
            if said:find(want, 1, true) or (said ~= "" and want:find(said, 1, true)) then return true end
        end
    end
    return false
end

-- 1.1.0: how strong each gathered line is, from the run's own reading
-- of it (NarratorTalk.lua, Talk.Spark) when its recording is kept; a
-- line the recording does not hold, or a book without one, has none.
local function Sparks(st, all)
    local run = ns.StoryRun and ns.StoryRun(st) or nil
    local read = run and Tale.RunRead(run)
    local Spark = ns.narratorTalk and ns.narratorTalk.Spark
    if type(read) ~= "table" or not Spark then return end
    local function Key(s) return (tostring(s or ""):lower():gsub("[^%w%s]", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
    local keys = {}
    for i, u in ipairs(read.utts or {}) do keys[i] = (not u.whisper and u.who) and Key(u.text) or "" end
    for _, q in ipairs(all) do
        local want = Key(q.text)
        if want ~= "" then
            for i, u in ipairs(read.utts) do
                local said = keys[i]
                if said ~= "" and First(u.who) == q.who and (said:find(want, 1, true) or want:find(said, 1, true)) then
                    local n = Spark(u)
                    if not q.spark or n > q.spark then q.spark = n end
                end
            end
        end
    end
end

-- The rows, and whether they are worth the block by themselves: two
-- lines or more, or one the run marks (Tale.PAGE2.wordsSure). A single
-- plain quote gives way to what happened (Tale.Page2).
function Tale.WordsKept(st, scenes, party)
    local byFirst = {}
    for _, p in ipairs(party or {}) do if p.first and p.first ~= "" then byFirst[p.first] = p end end
    if not next(byFirst) then return {}, false end
    local all, seen = {}, {}
    CardWords(scenes, byFirst, all, seen)
    for _, sc in ipairs(scenes or {}) do QuotesOf(sc.text, byFirst, all, seen) end
    if #all < Tale.PAGE2.rows then QuotesOf(st.story, byFirst, all, seen) end
    if #all == 0 then RunWords(st, byFirst, all, seen) end
    -- a chant first, then one line a voice, then the rest
    -- (1.1.0: of one voice its strongest line, not the first one told:
    -- the line said in character or laughed at before a flat one, and,
    -- where the recording says nothing, a line that says something by
    -- itself before a question or a word or two; when there are more
    -- voices than rows, the voices with the strongest lines)
    pcall(Sparks, st, all)
    local function Whole(q) return not q.text:find("%?") and select(2, q.text:gsub("%S+", "")) >= 5 end
    local function Stronger(a, b)
        local sa, sb = a.spark or -1, b.spark or -1
        if sa ~= sb then return sa > sb end
        local wa, wb = Whole(a), Whole(b)
        if wa ~= wb then return wa end
        return a.at < b.at
    end
    for i, q in ipairs(all) do q.at = i end
    local rows, took, voices = {}, {}, {}
    local function Row(q)
        took[q.at], voices[q.who] = true, true
        rows[#rows + 1] = { kind = q.kind, who = q.who, text = q.text, flag = q.flag or q.kind == "chant" or nil,
            line = Inked(byFirst[q.who], q.who) .. ": \"" .. q.text .. "\"" }
    end
    for _, q in ipairs(all) do
        if #rows < Tale.PAGE2.rows and q.kind == "chant" and not voices[q.who] then Row(q) end
    end
    local best, order = {}, {}
    for _, q in ipairs(all) do
        if not took[q.at] and not voices[q.who] then
            if not best[q.who] then order[#order + 1] = q.who end
            if not best[q.who] or Stronger(q, best[q.who]) then best[q.who] = q end
        end
    end
    local picks = {}
    for _, who in ipairs(order) do picks[#picks + 1] = best[who] end
    table.sort(picks, Stronger)
    while #picks > Tale.PAGE2.rows - #rows do table.remove(picks) end
    -- (on the page in the order they were told)
    table.sort(picks, function(a, b) return a.at < b.at end)
    for _, q in ipairs(picks) do Row(q) end
    local rest = {}
    for _, q in ipairs(all) do if not took[q.at] then rest[#rest + 1] = q end end
    table.sort(rest, Stronger)
    for _, q in ipairs(rest) do
        if #rows < Tale.PAGE2.rows then Row(q) end
    end
    local sure = #rows >= Tale.PAGE2.wordsSure
    for _, r in ipairs(rows) do if r.flag then sure = true end end
    if not sure and #rows > 0 then
        local okM, marked = pcall(Marked, st, rows[1].text)
        if okM and marked then rows[1].flag, sure = true, true end
    end
    return rows, sure
end

-- ---------------------------------------------------------
-- moments: what happened, from the run's own lines when they are
-- kept, else from the counts saved with the book
-- ---------------------------------------------------------
local function Events(st)
    return Tale.Events(st)
end
local function Twice(n) return (n == 2 and "twice") or (Count(n) .. " times") end
-- (12 Dec) a foe as a row says it: a lord of the run (a kill, an engage,
-- the saved bosses) or a name of its own goes bare ("Charlga Razorflank",
-- "the Candle Twins"); only a plain foe takes "a"
function Tale.FoeWord(foe, st, ev)
    foe = tostring(foe or "")
    if foe:find("^The ") then return (foe:gsub("^The ", "the ")) end
    local lord = false
    for _, e in ipairs(ev or {}) do
        if (e.kind == "kill" or e.kind == "engage" or e.kind == "bosskill") and e.foe == foe then lord = true break end
    end
    for _, b in ipairs(type(st) == "table" and type(st.bossKills) == "table" and st.bossKills or {}) do
        if b == foe or (type(b) == "table" and b.name == foe) then lord = true end
    end
    if lord then return foe end
    return ns.NarratorWords().A(foe)
end

function Tale.MomentsRemembered(st, ev, party)
    local byFirst = {}
    for _, p in ipairs(party or {}) do byFirst[p.first] = p end
    local function Name(who)
        local f = First(who)
        return Inked(byFirst[f], f)
    end
    local rows, weighty = {}, 0
    local function Add(kind, line, heavy)
        rows[#rows + 1] = { kind = kind, line = line }
        if heavy then weighty = weighty + 1 end
    end
    local wipes, deaths = tonumber(st.wipes) or 0, tonumber(st.deaths) or 0
    local fell, order, foeOf, low, lowWho = {}, {}, {}, nil, nil
    local steps, stepSeen, long, named = {}, {}, nil, nil
    for _, e in ipairs(ev or {}) do
        if e.kind == "death" and e.who then
            local f = First(e.who)
            if not fell[f] then order[#order + 1] = f end
            fell[f] = (fell[f] or 0) + 1
            foeOf[f] = (foeOf[f] == nil and (e.foe or false)) or (foeOf[f] == e.foe and e.foe) or false
        elseif e.kind == "danger" and e.who and tonumber(e.pct) and (not low or e.pct < low) then
            low, lowWho = e.pct, First(e.who)
        elseif e.kind == "level" and e.who then
            local f = First(e.who)
            if byFirst[f] and not stepSeen[f] then stepSeen[f] = true steps[#steps + 1] = f end
        elseif e.kind == "fight" and tonumber(e.dur) and e.dur >= Tale.PAGE2.fightLong and (not long or e.dur > long.dur) then
            long = e
        elseif e.kind == "kill" and e.foe and not named then
            named = e.foe
        end
    end
    -- 1. a hard stretch: all of them down, the same one down again, a close call
    if wipes > 0 then
        Add("wipe", wipes == 1 and "Once, all of them fell." or ("All of them fell " .. Twice(wipes) .. "."), true)
    end
    local again
    -- (down with everyone else is the wipe's line, not a fall of one's own)
    for _, f in ipairs(order) do if fell[f] >= 2 and fell[f] > wipes and (not again or fell[f] > fell[again]) then again = f end end
    if again then
        local foe = foeOf[again]
        -- (12 Dec) "both times" only for two; a lord by its own name, "the"
        -- for one whose name begins with "The", "a" only for a plain foe
        local n = fell[again]
        Add("fellAgain", Name(again) .. " fell " .. Twice(n) .. (foe and ((n == 2 and ", both times to " or ", every time to ") .. Tale.FoeWord(foe, st, ev)) or "") .. ".", true)
    elseif wipes == 0 and #order == 1 then
        local f = order[1]
        Add("fall", Name(f) .. " fell" .. (foeOf[f] and (" to " .. Tale.FoeWord(foeOf[f], st, ev)) or "") .. ".", true)
    elseif wipes == 0 and #order > 1 then
        local names = {}
        for _, f in ipairs(order) do names[#names + 1] = Name(f) end
        Add("fall", List(names) .. " each fell once.", true)
    elseif wipes == 0 and not ev and deaths > 0 then
        Add("fall", deaths == 1 and "One of them fell on the way." or ("Someone fell " .. Twice(deaths) .. " on the way."), true)
    end
    if lowWho and not fell[lowWho] then
        Add("close", Name(lowWho) .. " came closest to falling, and did not.", true)
    end
    -- 2. the fight that held out
    local R = ns.narrator
    local hard = ev and R and R.HardestLord and R.Bosses and R.HardestLord((R.Bosses(ev))) or nil   -- (pass 2c: one definition)
    local lords = type(st.bossKills) == "table" and st.bossKills or {}
    if hard and hard.foe then
        Add("boss", hard.foe .. ((hard.failed or 0) > 0 and " had to be tried more than once." or " held out the longest."), true)
    elseif #lords > 0 and type(lords[#lords]) == "string" then
        Add("boss", lords[#lords] .. " was the last to fall.", true)
    elseif long and long.foes then
        local foes = {}
        for foe in tostring(long.foes):gmatch("[^,]+") do
            foe = Trim(foe):gsub("^%d+x?%s+", "")
            if #foes < Tale.PAGE2.foes and foe ~= "" then foes[#foes + 1] = ns.NarratorWords().Plural(foe) end
        end
        if #foes > 0 then Add("longest", "The longest fight was against " .. List(foes) .. ".", false) end
    end
    -- 3. a foe with a name of its own, out in the world
    if named and #lords == 0 and not (st.kind == "dungeon" or st.kind == "raid") then
        Add("foe", Cap(ns.NarratorWords().A(named)) .. " was brought down.", true)
    end
    -- 4. a step gained (never the word or the number)
    if #steps > 0 then
        local names = {}
        for _, f in ipairs(steps) do names[#names + 1] = Name(f) end
        Add("step", List(names) .. (#names > 1 and " each grew stronger on the way." or " grew stronger on the way."), true)
    end
    -- 5. the errands seen through
    local q = tonumber(st.questsDone) or 0
    if q > 0 then
        Add("errand", q == 1 and "One errand was seen through." or (Cap(Count(q)) .. " errands were seen through."), false)
    end
    while #rows > Tale.PAGE2.rows do table.remove(rows) end
    return rows, weighty
end

-- ---------------------------------------------------------
-- road: the places crossed, in order, and the foes met at each
-- ---------------------------------------------------------
local function PlaceName(p)
    p = Trim(p)
    return Trim(p:match("%s%-%s(.+)$") or p)
end
function Tale.RoadTaken(st, ev)
    local order, by = {}, {}
    local function At(name)
        name = PlaceName(name)
        if name == "" then return nil end
        if not by[name] then
            by[name] = { place = name, n = {}, foes = {} }
            order[#order + 1] = by[name]
        end
        return by[name]
    end
    local function Met(leg, foe, n)
        -- (a fight's line may count its foes: "3 Murloc Tidecaller", "14x ...")
        local lead
        lead, foe = Trim(foe):match("^(%d*)x?%s*(.-)$")
        n = (tonumber(n) or 1) * (tonumber(lead) or 1)
        if not leg or foe == "" then return end
        if not leg.n[foe] then leg.foes[#leg.foes + 1] = foe end
        leg.n[foe] = (leg.n[foe] or 0) + (tonumber(n) or 1)
    end
    local zone = Trim(st.zone or "")
    if ev then
        local cur
        for _, e in ipairs(ev) do
            if (e.kind == "begin" or e.kind == "place") and e.place then
                cur = At(e.place) or cur
            elseif e.kind == "fight" and e.foes then
                cur = cur or At(zone ~= "" and zone or (st.instanceName or ""))
                for foe in tostring(e.foes):gmatch("[^,]+") do Met(cur, foe, e.n) end
            end
        end
    end
    if #order == 0 then
        for _, p in ipairs(type(st.places) == "table" and st.places or {}) do if type(p) == "string" then At(p) end end
    end
    -- (the land itself is no stop on the way when its places are named)
    if #order > 1 then
        for i = #order, 1, -1 do
            local leg = order[i]
            if #leg.foes == 0 and zone:find(leg.place, 1, true) == 1 then table.remove(order, i) end
        end
    end
    local W = ns.NarratorWords()
    local rows, withFoes = {}, 0
    for _, leg in ipairs(order) do if #leg.foes > 0 then withFoes = withFoes + 1 end end
    if withFoes > 0 then
        -- up to three stops, the ones with a fight first, told in the order crossed
        local keep, n = {}, 0
        for _, leg in ipairs(order) do if #leg.foes > 0 and n < Tale.PAGE2.rows then keep[leg], n = true, n + 1 end end
        for _, leg in ipairs(order) do if not keep[leg] and n < Tale.PAGE2.rows then keep[leg], n = true, n + 1 end end
        for _, leg in ipairs(order) do
            if keep[leg] then
                local foes = {}
                for _, f in ipairs(leg.foes) do foes[#foes + 1] = f end
                table.sort(foes, function(a, b)
                    if leg.n[a] ~= leg.n[b] then return leg.n[a] > leg.n[b] end
                    return a < b
                end)
                local names = {}
                for i = 1, math.min(#foes, Tale.PAGE2.foes) do names[i] = W.Plural(foes[i]) end
                rows[#rows + 1] = { kind = "place", place = leg.place, line = "|cff" .. Tale.LINK .. leg.place .. "|r" .. (#names > 0 and (": " .. List(names)) or "") }
            end
        end
        return rows
    end
    -- no fight is placed: the way in one line, and the foes of the day in another
    if #order > 0 then
        local names = {}
        for i, leg in ipairs(order) do if i <= 4 then names[#names + 1] = leg.place end end
        rows[#rows + 1] = { kind = "way", line = table.concat(names, ", then ") }
    elseif zone ~= "" or (st.instanceName or "") ~= "" then
        rows[#rows + 1] = { kind = "way", line = Tale.Place(st.zone, st.instanceName) }
    end
    local foes = {}
    for foe, n in pairs(type(st.killCounts) == "table" and st.killCounts or {}) do
        if type(foe) == "string" and tonumber(n) then foes[#foes + 1] = foe end
    end
    table.sort(foes, function(a, b)
        local na, nb = tonumber(st.killCounts[a]), tonumber(st.killCounts[b])
        if na ~= nb then return na > nb end
        return a < b
    end)
    if #foes > 0 then
        local names = {}
        for i = 1, math.min(#foes, Tale.PAGE2.foes + 1) do names[i] = W.Plural(foes[i]) end
        rows[#rows + 1] = { kind = "foes", line = "Met on the way: " .. List(names) }
    end
    return rows
end

-- ---------------------------------------------------------
-- Tale.Page2(st, spoils, scenes, party) -> tier, head, rows
-- The first of spoils, words, moments, road that has something to show.
-- rows: { { kind, line, who?, text?, place? } }, `line` ready to draw
-- (class ink and place ink as colour codes, plain letters otherwise).
-- With spoils the rows are empty: the finds themselves are the block.
-- ---------------------------------------------------------
function Tale.Page2(st, spoils, scenes, party)
    if type(spoils) == "table" and #spoils > 0 then return "spoils", Tale.SpoilsHead(st), {} end
    local ok, words, sure = pcall(Tale.WordsKept, st, scenes, party)
    if not ok then words, sure = {}, false end
    if sure and #words > 0 then return "words", Tale.PAGE2_HEAD.words, words end
    local ev = Events(st)
    local okM, moments, weighty = pcall(Tale.MomentsRemembered, st, ev, party)
    if not okM then moments, weighty = {}, 0 end
    if #moments >= Tale.PAGE2.momentsMin and weighty >= Tale.PAGE2.weighty then
        return "moments", Tale.PAGE2_HEAD.moments, moments
    end
    -- (one plain quote and nothing much that happened: the quote)
    if #words > 0 then return "words", Tale.PAGE2_HEAD.words, words end
    local okR, road = pcall(Tale.RoadTaken, st, ev)
    if okR and #road > 0 then return "road", Tale.PAGE2_HEAD.road, road end
    -- (one thing that happened is still more than nothing)
    if #moments > 0 then return "moments", Tale.PAGE2_HEAD.moments, moments end
    -- (a book that holds no place and no count: no head is drawn at all)
    return "road", nil, {}
end

-- ---------------------------------------------------------
-- Page 2's run ledger for a book whose run lines are not kept (a book from
-- before 1.1.0, a shared one, a run since cleared): the strip comes from
-- the book's saved counts (TaleReckoning's Tale.Vitals already reads
-- them), "The pace of it" is an even bar for each lord that fell, in the
-- order kept, with no time beside it, and the highlights can fall back on
-- the foes beaten and a first visit. In character: the clerk's list of the
-- lords, without the clock.
-- ---------------------------------------------------------
Tale.LedgerShapers = Tale.LedgerShapers or {}
Tale.LedgerShapers.any = function(L, c)
    local pace = L.pace or { bars = {}, wipes = {}, levels = {} }
    L.pace = pace
    if #(pace.bars or {}) > 0 then return end
    local kills = type(c.st.bossKills) == "table" and c.st.bossKills or {}
    local bars = {}
    for i, b in ipairs(kills) do
        local n = type(b) == "table" and (b.name or b.foe) or b
        if type(n) == "string" and n ~= "" then
            local name = Tale.BossName(n)
            bars[#bars + 1] = { kind = "boss", name = name, short = Tale.ShortName(name), t = i, untimed = true, falls = 0,
                title = name, lines = { "Boss " .. i .. " of " .. #kills .. " to fall", "Its time was not kept" } }
        end
    end
    if #bars == 0 then return end
    if c.mode ~= "world" then bars[#bars].final = true end
    pace.bars, pace.untimed = bars, true
    pace.secs = math.max(tonumber(pace.secs) or 0, 1)
    pace.wipes, pace.levels = {}, {}
end
-- the old-book stats: at the end of the pool, so a kept run's own come first
local function Old(c) return c.ev == nil end
Tale.AddHighlight({ key = "foes", label = "Foes Defeated", icon = "ink-fight.png", fn = function(c)
    local n = tonumber(c.st.foesDefeated) or 0
    if not Old(c) or n <= 0 then return nil end
    return { num = n .. (n == 1 and " foe" or " foes"), lines = { n .. " foes fell, the lords not counted" } }
end })
Tale.AddHighlight({ key = "new", label = "First Time Here", icon = "ink-door.png", fn = function(c)
    if not Old(c) or not Tale.FirstTimeHere(c.st) or c.mode == "world" then return nil end
    local place = c.st.instanceName or c.st.zone
    return { name = place, num = "1st visit", lines = { "The first book kept in " .. tostring(place or "this place") } }
end })

-- (Pass 1e) the short wording of a highlight's label, for a row whose
-- value leaves the label no room: made here, never cut where it is drawn.
-- By the label shown (TaleReckoning's Tale.Highlights reads it).
Tale.HIGHLIGHT_SHORT = {
    ["Closest Call"] = "Close Call", ["Hardest Fight"] = "Hardest", ["Wall Broken"] = "Wall", ["Deadliest Foe"] = "Deadliest",
    ["Clutch Revives"] = "Revives", ["Quickest Kill"] = "Quickest", ["Quests Done"] = "Quests", ["Most to Say"] = "Most Said",
    ["Loot Haul"] = "Loot", ["Clean Sweep"] = "Clean", ["Roads Together"] = "Roads", ["Foes Defeated"] = "Foes",
    ["First Time Here"] = "New", ["First Kill"] = "First", ["Epic Drop"] = "Epic", ["Set Completed"] = "Set Done",
    ["Set Piece"] = "Set",
}
