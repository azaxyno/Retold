-- Retold - NarratorStage.lua (1.3, pass 2b: staged talk in the book and on Page 1)
-- A staged block: a short lead line in the narrator's voice, then the lines
-- of one exchange as typed, one a line ("Name: line"), no verb on any of
-- them. Chosen ONCE a run (St.Book, before the walk) and told by the chapter
-- book AND Page 1, so both show the same exchange:
--  * the book stages every standout exchange in full: 3-6 lines, four a
--    book at most, ten minutes apart at least;
--  * Page 1 keeps one or two of the book's blocks, 3-5 lines of them
--    (NarratorScenesV2.lua, St.Pick with `within`).
-- A block is plain text in the story (the lead line, then one paragraph a
-- line): no new tag, so a shared book reads the same on an older client
-- and in StoryViewer.html. The book's page indents the lines
-- (UI/UI_BookSpeech.lua, K.StagedLine) and the self-check counts them.
-- In the walk a block is one sentence carrying its lines behind marks
-- (St.Sentence); Narrator.lua cuts it into the lead and its line
-- paragraphs (St.Split) when the book is put together. Only with the
-- chronicler on (plan.voice == 2): with it off nothing here runs.
-- Never staged: table talk (Tier 1), a line the narrator tells in its own
-- words, the minute a whole party fell, panic, anyone who had left.
-- Data in, text out. Local only.
local _, ns = ...

local St = {}
-- (the pen and the frame's facts a book's block was led with, kept beside it
-- and not in it, so the plan's dump stays as it was)
local BOOK = setmetatable({}, { __mode = "k" })
ns.narratorStage = St

St.MIN, St.MAX = 3, 6           -- lines of a block in the book
St.PAGE_MAX = 5                 -- lines of a block on Page 1
St.BOOK_BLOCKS = 4              -- blocks a book at most
St.BOOK_FLOOR, St.BOOK_SHARE = 5, 0.65 -- a book block scores this much, and this share of the best
St.APART = 600                  -- seconds between two blocks
St.LEAD_MIN, St.LEAD_MAX = 6, 12 -- words in a lead line
St.LINE_MAX = 150               -- letters of a block line (a card's own cut)
St.AFTER_KILL = 90              -- seconds: talk this soon after a lord fell is "just after" it
St.NO_STAGE = { panic = true }  -- a fight going wrong is told by the narrator, never staged
St.REPLY_GAP, St.CUT_GAP, St.OPEN_COST, St.CUT_COST = 10, 5, 1.0, 0.4
St.TOPIC_GAP = 10               -- seconds of quiet before a line that opens a new topic
St.PAYOFF_THANKS = 40           -- (pass 2c) seconds: thanks after giving up are the same payoff
-- the marks of a block inside the walk's sentence (never in a book's text)
St.LEAD, St.LINE = "\26", "\25"

local function First(s) return (tostring(s or ""):match("^(%S+)") or tostring(s or "")) end
local function WordCount(s)
    s = ns.StripColors and ns.StripColors(tostring(s or "")) or tostring(s or "")
    return select(2, s:gsub("%S+", ""))
end

-- every line of an exchange, cleaned of the game's codes, as typed
function St.Lines(ex, pen, P)
    local S, T1 = ns.narratorSpeech, ns.narratorTier1
    local out = {}
    for _, v in ipairs(ex.utts or {}) do
        local who = First(P and P.Full and P.Full(v.who) or v.who)
        local tier1 = T1 and T1.Match and pen and T1.Match(v, pen) or nil
        for _, part in ipairs(v.parts or { v.text }) do
            local text = S and S.Clean and S.Clean(part) or part
            if text and text ~= "" then
                if #text > St.LINE_MAX then text = text:sub(1, St.LINE_MAX):gsub("%s+%S*$", "") .. "..." end
                out[#out + 1] = { who = who, text = text, u = v, t = tonumber(v.t) or 0, tier1 = tier1 ~= nil,
                    late = v.parting and true or false }
            end
        end
    end
    return out
end

-- the party line said just before time t, anywhere in the run (a block's
-- first line may answer a line of the exchange before it)
local function PrevChat(read, t)
    local P, best = read.people, nil
    for _, u in ipairs(read.utts or {}) do
        if u.kind == "chat" and u.party and tonumber(u.t) and u.t < t and (not best or u.t > best.t) then best = u end
    end
    return best and { t = best.t, who = First(P and P.Full and P.Full(best.who) or best.who) } or nil
end

-- a line that opens a new topic inside an exchange: after a pause, not
-- answering a question or any line before it, and sharing no word with
-- the two lines before it ("you wound me dorn" ... "i named the first
-- snail. gregory"). A block never runs back across one.
local function Words(s)
    local out = {}
    for wd in tostring(s or ""):lower():gmatch("[%a']+") do if #wd >= 4 then out[wd] = true end end
    return out
end
function St.Opens(lines, k)
    local l, p = lines[k], lines[k - 1]
    if not (l and p) then return false end
    if l.t - p.t < St.TOPIC_GAP then return false end
    if tostring(p.text):match("%?%s*$") then return false end
    local u = l.u or {}
    if u.qaA or u.answers or u.reply or u.replyKept or u.echo or u.reaction then return false end
    -- (pass 2c) a block is cut only at its payoff: the line that ends someone's
    -- trouble (the arc's own last line, NarratorMoments) and the thanks they
    -- gave right after it belong to the talk before them
    local pu = p.u or {}
    if u.inArc and (u.inArc == u or u.inArc == pu.inArc) then return false end
    if pu.inArc == pu and l.who == p.who and l.t - p.t <= St.PAYOFF_THANKS then
        for _, a in ipairs(u.acts or {}) do if a.act == "thanks" then return false end end
    end
    local mine = Words(l.text)
    for m = math.max(1, k - 2), k - 1 do
        for wd in pairs(Words(lines[m].text)) do if mine[wd] then return false end end
    end
    return true
end

-- the windows of 3..max lines worth staging, best first, `want` of them,
-- St.APART apart. o.max: lines at most; o.within: only windows inside one
-- of these blocks (the page keeps the book's own); o.told: lines the
-- narrator already told in its own words.
function St.Pick(read, plan, pen, info, want, o)
    o = o or {}
    local Talk = ns.narratorTalk
    local P = read.people
    local maxN = o.max or St.PAGE_MAX
    local cands = {}
    local told = o.told or {}
    for _, ex in ipairs(read.exchanges or {}) do
        local lines = St.Lines(ex, pen, P)
        local inside
        if o.within then
            for _, b in ipairs(o.within) do if b.ex == ex then inside = b end end
        end
        if #lines >= St.MIN and not St.NO_STAGE[ex.shape or ""] and not St.NO_STAGE[ex.intent or ""] and (inside or not o.within) then
            -- every window of 3..max lines in a row: two voices, no table talk,
            -- nobody who had left, and it ends on someone answering
            for i = 1, #lines - St.MIN + 1 do
                for n = St.MIN, maxN do
                    local j = i + n - 1
                    if j > #lines then break end
                    if inside and (i < inside.from or j > inside.to) then break end
                    -- (pass 2c) Page 1 shows the book's block whole: no window cut short of its payoff
                    local cutShort = inside and o.whole and (i ~= inside.from or j ~= inside.to)
                    -- (whole turns only: it starts where a voice starts and ends where one stops)
                    local startOK = (i == 1 or lines[i - 1].who ~= lines[i].who)
                        -- (pass 2b: never opening on a bare "yeh" or ":D" that answers what it does not show)
                        and WordCount(lines[i].text) >= 2
                    local endOK = j == #lines or lines[j + 1].who ~= lines[j].who
                    local ok, voices, vs, sum, punch, best = startOK and endOK and not cutShort, {}, 0, 0, nil, -1
                    for k = i, j do
                        local l = lines[k]
                        -- (never across a new topic: the block starts at it)
                        if k > i and St.Opens(lines, k) then ok = false break end
                        -- (no table talk, nobody who had left, nothing the narrator told
                        -- in its own words, nothing said as the party went under)
                        if l.tier1 or l.late or told[l.u] or l.u.afterFall or l.u.dying then ok = false break end
                        if info.wipeT and l.t >= info.wipeT - 60 and l.t <= info.wipeT + 30 then ok = false break end
                        if not voices[l.who] then voices[l.who] = true vs = vs + 1 end
                        local sp = Talk and Talk.Spark and Talk.Spark(l.u) or 0
                        l.spark = sp
                        sum = sum + sp
                        if sp > best then best, punch = sp, k end
                    end
                    -- (a setup before the line that landed, by another voice)
                    if ok and vs >= 2 and punch and punch > i and lines[i].who ~= lines[punch].who and best > 0 then
                        local score = best + 0.25 * (sum - best) + (vs >= 3 and 0.5 or 0)
                        -- (the author, 13 Dec: a block opens on its topic, not on a
                        -- reply to a line it does not show, and does not stop
                        -- just before the answer that came straight after it)
                        local before = i > 1 and lines[i - 1] or PrevChat(read, lines[i].t)
                        if before and before.who ~= lines[i].who and lines[i].t - before.t <= St.REPLY_GAP then score = score - St.OPEN_COST end
                        if j < #lines and lines[j + 1].who ~= lines[j].who and lines[j + 1].t - lines[j].t <= St.CUT_GAP then
                            score = score - St.CUT_COST
                        end
                        cands[#cands + 1] = { ex = ex, from = i, to = j, lines = lines, score = score, t = lines[i].t, tEnd = lines[j].t }
                    end
                end
            end
        end
    end
    table.sort(cands, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if (a.to - a.from) ~= (b.to - b.from) then return (a.to - a.from) > (b.to - b.from) end
        return a.t < b.t
    end)
    local out, used = {}, {}
    for _, c in ipairs(cands) do
        if #out >= want then break end
        if c.score > 0 and not used[c.ex] then
            local far = true
            for _, x in ipairs(out) do if math.abs(x.t - c.t) < St.APART then far = false end end
            if far then
                used[c.ex] = true
                out[#out + 1] = c
            end
        end
    end
    return out, cands
end

-- the lead line: the block's shape, its moment (just after a lord fell,
-- after the last one, on the walk back), 6-12 words (Banks/Bank_Page.lua)
-- (`avoid`, optional: a claim the telling already holds, ns.BankHolds; the
-- wordings that say it again are left out, and with none left, no lead)
function St.Lead(pen, blk, info, avoid)
    local ex = blk.ex
    local f = { stage = true }
    if ex.shape then f["shape:" .. ex.shape] = true end
    -- (the lord that fell last before it, within St.AFTER_KILL seconds; or
    -- the last lord of all, any time before it)
    local foe
    for _, L in ipairs(info.lords or {}) do
        if L.killT and L.killT <= blk.t then
            if L.final then f["after:end"] = true f["after:kill"] = true foe = L.foe
            elseif blk.t - L.killT <= St.AFTER_KILL and not f["after:end"] then f["after:kill"] = true foe = L.foe end
        end
    end
    local group = ns.BankBest("page", "stage", f)
    if not group then return nil end
    local s
    if avoid then
        local lines = ns.BankFree("page", group, f, avoid)
        s = lines and pen.Raw("bank.page." .. group, { foe = foe or "" }, lines)
    else
        s = pen.Bank("page", group, f, { foe = foe or "" })
    end
    if not s then return nil end
    if foe then s = pen.W.LordCase(s, { foe }) end
    local n = WordCount(s)
    if n < St.LEAD_MIN or n > St.LEAD_MAX then return nil end
    return s
end

-- =========================================================
-- The book's blocks, once a run, before the walk: plan.stage = { blocks,
-- of = { [utterance] = block } } (and pen.stage, which Talk.Tell reads).
-- =========================================================
function St.Book(read, plan, pen)
    local fr = plan.frame
    local info = fr and fr.info or {}
    local picked = St.Pick(read, plan, pen, info, St.BOOK_BLOCKS, { max = St.MAX })
    -- (standout exchanges only: near the best of the night, never a weak one to fill a quota)
    local top = picked[1] and picked[1].score or 0
    for i = #picked, 1, -1 do
        if picked[i].score < math.max(St.BOOK_FLOOR, top * St.BOOK_SHARE) then table.remove(picked, i) end
    end
    local stage = { blocks = {}, of = {} }
    table.sort(picked, function(a, b) return a.t < b.t end)
    for _, blk in ipairs(picked) do
        local lead = St.Lead(pen, blk, info)
        if lead then
            blk.lead = lead
            BOOK[blk] = { pen = pen, info = info }
            stage.blocks[#stage.blocks + 1] = blk
            for k = blk.from, blk.to do stage.of[blk.lines[k].u] = stage.of[blk.lines[k].u] or blk end
        end
    end
    plan.stage, pen.stage = stage, stage
    return stage
end

-- the walk's sentence for a block: the lead, then each line behind a mark
function St.Sentence(blk)
    local parts = { (tostring(blk.lead):gsub("%s+$", "")) .. St.LEAD }
    for k = blk.from, blk.to do
        local l = blk.lines[k]
        parts[#parts + 1] = St.LINE .. l.who .. ": " .. l.text
    end
    return table.concat(parts) .. St.LINE .. St.LINE
end

-- put a block once, wherever the walk meets it first (its first line told,
-- or its own walk item); every line of it is told then
function St.Put(blk, put)
    if blk.put then return false end
    blk.put = true
    -- (13 Dec) "the place was theirs" once a book: a lead that would say it
    -- again after a lord's last line said it is worded afresh without it
    local bk = BOOK[blk]
    local pen = bk and bk.pen
    if pen and pen.voice == 2 then
        if pen.theirsBook and ns.BankHolds(blk.lead, "theirs") then
            local lead = St.Lead(pen, blk, bk.info, "theirs")
            if lead then blk.lead = lead end
        end
        if ns.BankHolds(blk.lead, "theirs") then pen.theirsBook = true end
    end
    for k = blk.from, blk.to do blk.lines[k].u.told = true end
    put(St.Sentence(blk))
    return true
end

-- the walk item at the block's time (NarratorTale.lua Gather): a block
-- none of whose lines the walk told yet is put here
ns.narratorTale.WALK.stage = function(w, blk)
    if blk.put then return end
    local para = w.Into({ talk = true, misc = true, boss = true, fall = true }, blk.t, 75) or w.Open("talk", blk.t)
    St.Put(blk, function(s) w.Put(s) end)
    para.last = math.max(para.last or blk.t, blk.tEnd or blk.t)
    para.stage = true
end

-- a paragraph's text cut at a block: { { text, line = true|nil }, ... }.
-- The lead stays at the end of the text before the lines, with St.LEAD
-- after it (Page 1 leaves that sentence out; Tale.Unmark takes the mark).
function St.Split(text)
    local at = text:find(St.LEAD, 1, true)
    if not at then return nil end
    local out = { { text = text:sub(1, at) } }
    local rest = text:sub(at + 1)
    while true do
        local line, after = rest:match("^" .. St.LINE .. "([^" .. St.LINE .. "]+)(.*)$")
        if not line then break end
        out[#out + 1] = { text = line, line = true }
        rest = after
    end
    rest = rest:gsub("^" .. St.LINE .. St.LINE, ""):gsub("^%s+", "")
    if rest ~= "" then
        local more = St.Split(rest)
        if more then for _, p in ipairs(more) do out[#out + 1] = p end
        else out[#out + 1] = { text = rest } end
    end
    return out
end

-- Page 1 without the book's lead lines (it lays its own block, St.Pick)
function St.DropLeads(text, CUT)
    if not tostring(text or ""):find(St.LEAD, 1, true) then return text end
    local parts, out = {}, {}
    for piece in (text .. CUT):gmatch("(.-)" .. CUT) do parts[#parts + 1] = piece end
    out[1] = parts[1]
    for i = 2, #parts do
        if not parts[i]:find(St.LEAD, 1, true) then out[#out + 1] = parts[i] end
    end
    return (table.concat(out, CUT):gsub("%s+$", ""))
end

-- what the book staged, for the bench and the debug log
function St.Describe(plan)
    local s = plan and plan.stage
    if not s then return "stage: off" end
    local b = {}
    for _, blk in ipairs(s.blocks) do
        b[#b + 1] = string.format("t=%d %s/%s %d lines%s", blk.t, tostring(blk.ex.shape), tostring(blk.ex.intent), blk.to - blk.from + 1,
            blk.put and "" or " (not put)")
    end
    return "book blocks: " .. (#b > 0 and table.concat(b, "; ") or "none")
end
