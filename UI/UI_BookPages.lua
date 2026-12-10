local ADDON_NAME, ns = ...
-- The open book's pages (0.8.0: split out of UI_Book.lua): K.Paginate lays
-- a book out as pages of placed items, K.DrawPage and K.Render draw them.
local UI = ns.UI
local B = UI.storyBook
local K = UI.book

local GOLD, SPACING, PARA_GAP, PAD_TOP = K.GOLD, K.SPACING, K.PARA_GAP, K.PAD_TOP

-- =========================================================
-- Paginating: the open book as a list of pages of placed items
-- =========================================================
local function PlainLower(line)
    return ns.StripColors(line or ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):lower():match("^%s*(.-)%s*$") or ""
end

-- A chapter heading: "Chapter 1: ...", or a Prologue / Epilogue line
function K.IsChapterHead(pl)
    local bare = pl:gsub("^#+%s*", "")
    if bare:match("^chapter%s") then return true end
    for _, w in ipairs({ "prologue", "epilogue", "interlude" }) do
        if bare == w or bare:match("^" .. w .. "%s*[:%-]") then return #bare <= 80 end
    end
    return false
end

-- The story's lines without its header (title, place line, date and
-- party) and its closing tally: the title page shows those
-- the words a footer with a single number starts with
K.FOOTER_ONE = { foes = true, quests = true, levels = true, level = true, deaths = true, wipes = true, kills = true }

function K.StoryBody(st, info)
    local raw = B.StoryText(st)
    local text = K.Inked(raw)
    local lines = {}
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do table.insert(lines, line) end
    local want = PlainLower(info.name)
    local seen, i = 0, 1
    while i <= #lines and seen < 4 do
        local pl = PlainLower(lines[i])
        if pl ~= "" then
            seen = seen + 1
            local bare = pl:gsub("^#+%s*", "")
            -- line 1 is the title when it is the book's name, labeled, or
            -- a short line that is not a sentence
            -- 0.6.7: and a short place line under it ("Ragefire Chasm -
            -- Beneath Orgrimmar"), which used to fill a page of its own
            local head = K.IsChapterHead(pl)
            -- part 7: and the facts lines of a shared copy whose bars were
            -- lost on the way ("Blackfathom Deeps 1h 27m Ashenvale ...")
            local place = PlainLower(info.instance ~= "" and info.instance or info.zone or "")
            local facts = seen <= 3 and #bare <= 240 and place ~= "" and bare:sub(1, #place) == place
                and (bare:match("%d+%s*h%s") or bare:match("%d+%s*m%s") or bare:match("%d+%s*m$") or bare:match("%d+%s*s$") or bare:match("%d+%s*s%s"))
            local header = not head and ((seen == 1 and (bare == want or pl:match("^title:") or pl:match("^@title")
                    or (#bare <= 100 and not bare:match("[%.!?\"]$"))))
                or (seen <= 3 and #bare <= 80 and not bare:match("[%.!?\":,;]$"))
                or facts
                or pl:find(" | ", 1, true) or pl:match("^date:") or pl:match("^party:"))
            if not header then break end
            lines[i] = ""
        end
        i = i + 1
    end
    -- 0.8.0: the built-in book's label and its highlight card are on the
    -- title page, not the pages
    for j = 1, math.min(#lines, 14) do
        local pl = PlainLower(lines[j])
        if K.IsChapterHead(pl) then break end
        if ns.HighlightLine(ns.StripColors(lines[j])) or ns.IsBookLabel(pl) then lines[j] = "" end
    end
    for j = #lines, math.max(1, #lines - 3), -1 do
        local pl = PlainLower(lines[j])
        if pl ~= "" then
            -- (0.8.2: and a footer with one number, "Foes: 1")
            if pl:match("bosses") or (pl:find("|", 1, true) and (pl:match("wipes?:") or pl:match("deaths?:") or pl:match("foes") or pl:match("quests?")))
                or K.FOOTER_ONE[pl:match("^%s*(%a+)[%a ]-:%s*[%d%s%->]+$") or ""] then
                lines[j] = ""
            end
            break
        end
    end
    -- chapters of paragraphs (one line is one paragraph)
    -- 0.7.0: an [emblem:key] line gives its chapter an emblem (right after
    -- the heading, or just before it)
    local chapters, cur, pending, marked = {}, nil, nil, nil
    for _, line in ipairs(lines) do
        local pl = PlainLower(line)
        local em = ns.EmblemLine and ns.EmblemLine(line)
        -- 0.8.3: a [mark:own] / [mark:auto] line marks the paragraph after it
        local mk = not em and pl:find("[mark:", 1, true) and ns.MarkLine(line)
        if mk then
            marked = mk
        elseif em then
            if cur and #cur.paras == 0 and not cur.emblem then cur.emblem = em else pending = em end
        elseif K.IsChapterHead(pl) then
            -- (part 7: a chapter's name carries no boss or item icon)
            cur = { head = ns.StripColors(line):gsub("|T.-|t%s*", ""):gsub("|A.-|a%s*", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("^%s*#+%s*", ""):match("^%s*(.-)%s*$"), paras = {}, emblem = pending }
            pending = nil
            table.insert(chapters, cur)
        elseif pl ~= "" then
            if not cur then
                cur = { paras = {} }
                table.insert(chapters, cur)
            end
            table.insert(cur.paras, line)
            if marked then
                cur.marks = cur.marks or {}
                cur.marks[#cur.paras] = marked
                marked = nil
            end
        end
    end
    return chapters, text
end

local function Add(page, item)
    table.insert(page.items, item)
    return item
end

-- 0.8.1: the large first letter of a chapter. The letter stands in the
-- title face, as tall as the theme's lines of type, with the start of
-- the paragraph beside it and the rest under it at full width. Returns
-- what is left of the paragraph (or nil) and the new y. A paragraph that
-- opens with a quote, an icon or a link keeps its plain start.
function K.DropCap(page, t, y, H, lineH)
    local DC = UI.BOOK_THEME.type.dropCap
    local pre, letter, rest = t:match("^(|c%x%x%x%x%x%x%x%x)(%a)(.*)$")
    if not pre then
        letter, rest = t:match("^(%a)(.*)$")
        pre = nil
    end
    if not letter or (rest or "") == "" then return t, y end
    local capH = lineH * DC.lines + K.SPACING
    if y + capH + lineH > H then return t, y end
    local size = math.floor(K.size * DC.size + 0.5)
    local ink = pre or ("|cff" .. K.Style().head)
    local capText = ink .. letter .. "|r"
    local capW = math.ceil(K.MeasureWidth(capText, size, "title")) + 2
    local w = K.cw - capW
    if w < 80 then return t, y end
    local beside = (pre or "") .. rest
    Add(page, { type = "text", text = capText, size = size, font = "title", y = y - 2, h = capH, w = capW })
    local h = K.Measure(beside, nil, nil, w)
    if h <= capH then
        Add(page, { type = "text", text = beside, y = y, h = h, x = capW, w = w })
        return nil, y + math.max(capH, h) + K.PARA_GAP
    end
    local head, tail = K.SplitToFit(beside, capH, w)
    if not head then return t, y end
    Add(page, { type = "text", text = head, y = y, h = capH, x = capW, w = w })
    return tail, y + capH + K.SPACING
end

-- =========================================================
-- 0.8.1 part 3: spoken words. K.SpeechParts(text) cuts a paragraph into
-- its parts: { text, spoken }. A quote is spoken when it is a sentence
-- (it ends in . ! ? , or has four words or more); a word in quotes
-- ("the so-called "Lord"") stays in its line. Colours carry over each
-- cut, links are never cut, and a part that is only the words around
-- a quote loses its loose comma.
-- =========================================================
do
    local OPEN = { ['"'] = '"', ["\226\128\156"] = "\226\128\157" }
    local function Plain(t)
        return ns.StripColors(t):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    end
    local function Spoken(q)
        local inner = Plain(q):gsub('^%s*["\226\128\156]+', ""):gsub('["\226\128\157]+%s*$', "")
        local _, words = inner:gsub("%S+", "")
        return words >= 4 or inner:match("[%.!?,]%s*$") ~= nil or inner:match("%.%.%.") ~= nil
    end
    -- the colour code open at the end of `t`
    local function Open(t)
        local open, i = nil, 1
        while true do
            local a = t:find("|", i, true)
            if not a then return open end
            local nx = t:sub(a + 1, a + 1)
            if nx == "c" and t:sub(a + 2, a + 9):match("^%x%x%x%x%x%x%x%x$") then
                open, i = t:sub(a, a + 9), a + 10
            elseif nx == "r" then
                open, i = nil, a + 2
            else
                i = a + 1
            end
        end
    end
    function K.SpeechParts(text)
        if type(text) ~= "string" or not (text:find('"', 1, true) or text:find("\226\128\156", 1, true)) then
            return { { text = text } }
        end
        -- the quotes: { from, to } outside links and codes
        local quotes, i, n = {}, 1, #text
        local qStart, qClose
        while i <= n do
            local c = text:sub(i, i)
            if c == "|" then
                local nx = text:sub(i + 1, i + 1)
                if nx == "H" then
                    local e = text:find("|h", i + 2, true)
                    e = e and text:find("|h", e + 2, true)
                    i = e and (e + 2) or (n + 1)
                elseif nx == "T" or nx == "A" then
                    local e = text:find(nx == "T" and "|t" or "|a", i + 2, true)
                    i = e and (e + 2) or (n + 1)
                elseif nx == "c" then
                    i = i + 10
                else
                    i = i + 2
                end
            else
                local three = text:sub(i, i + 2)
                local mark = OPEN[c] and c or (OPEN[three] and three) or nil
                local closing = qStart and ((qClose == '"' and c == '"' and '"') or (qClose ~= '"' and three == qClose and three))
                if closing then
                    table.insert(quotes, { qStart, i + #closing - 1 })
                    qStart, qClose = nil, nil
                    i = i + #closing
                elseif mark and not qStart then
                    qStart, qClose = i, OPEN[mark]
                    i = i + #mark
                else
                    i = i + 1
                end
            end
        end
        local parts, carry, from = {}, nil, 1
        local function Push(a, b, spoken)
            if b < a then return end
            local raw = text:sub(a, b)
            local body = (carry or "") .. raw
            local open = Open(body)
            carry = open
            if open then body = body .. "|r" end
            local plain = Plain(body):match("^%s*(.-)%s*$")
            if plain == "" then return end
            if not plain:find("[%w]") and #parts > 0 then
                -- a stray mark after a quote ("!") goes back on the quote
                local last = parts[#parts]
                last.text = last.text .. body:gsub("^%s+", "")
                return
            end
            body = body:gsub("^%s+", ""):gsub("%s+$", "")
            if not spoken then
                -- the loose comma that tied it to the quote before it
                -- (a Lua pattern can't repeat a group, so the colour code
                -- a part may open with is set aside first)
                local code, rest = body:match("^(|c%x%x%x%x%x%x%x%x)(.*)$")
                rest = (rest or body):gsub("^[,;:]%s*", "")
                body = (code or "") .. rest
            end
            table.insert(parts, { text = body, spoken = spoken or nil })
        end
        for _, q in ipairs(quotes) do
            local seg = text:sub(q[1], q[2])
            if Spoken(seg) then
                Push(from, q[1] - 1, false)
                Push(q[1], q[2], true)
                from = q[2] + 1
            end
        end
        if from == 1 then return { { text = text } } end
        Push(from, n, false)
        if #parts == 0 then return { { text = text } } end
        return parts
    end
end

-- A title page and the chapters of one story
function K.AddStory(pages, st, index, total)
    local info = ns.GetBookInfo(st)
    local style = K.Style()
    local H, W = K.ch, K.cw
    -- in two-page mode a story starts on a left-hand page
    if not K.single and #pages % 2 == 1 then
        -- (1.0: an empty page is left empty, never a lone ornament)
        local blank = { items = {}, storyId = st.id, blank = true }
        table.insert(pages, blank)
    end
    local page = { items = {}, storyId = st.id, titlePage = true }
    table.insert(pages, page)
    local y = 0
    local party = type(st.participants) == "table" and #st.participants > 0
    if ns.Get("storyCover") and party and UI.CreateStoryScene then
        local h = math.floor(math.max(110, math.min(230, H * 0.40)))
        Add(page, { type = "scene", story = st, y = y, h = h })
        y = y + h + 12
    else
        Add(page, { type = "icon", path = ns.GetAdventureIcon(st), y = y + 4, h = 52 })
        y = y + 64
    end
    if index then
        local t = "|cff" .. style.muted .. "Story " .. index .. " of " .. total .. "|r"
        local h = K.Measure(t, K.size - 1)
        Add(page, { type = "text", text = t, size = K.size - 1, center = true, y = y, h = h })
        y = y + h + 4
    end
    local TY = UI.BOOK_THEME.type
    local tsize = K.cw > TY.titleAt and TY.title or TY.smallTitle
    local title = "|cff" .. style.head .. ns.StripColors(info.name or "") .. "|r"
    local th = K.Measure(title, tsize, "title")
    Add(page, { type = "text", text = title, size = tsize, font = "title", center = true, y = y, h = th })
    y = y + th + 4
    local place = ns.BookPlace(info)
    if place ~= "" then
        local t = "|cff" .. style.muted .. place .. "|r"
        local h = K.Measure(t, K.size)
        Add(page, { type = "text", text = t, center = true, y = y, h = h })
        y = y + h + 4
    end
    -- 0.8.1: the date in italics under the place
    if (info.date or "") ~= "" then
        local t = "|cff" .. style.muted .. info.date .. "|r"
        local h = K.Measure(t, K.size, "italic")
        Add(page, { type = "text", text = t, font = "italic", center = true, y = y, h = h })
        y = y + h + 4
    end
    Add(page, { type = "flourish", y = y + 2, h = 14 })
    y = y + 22
    local function Fact(label, value)
        return "|cff" .. style.muted .. label .. ":|r  " .. value
    end
    local facts = {}
    table.insert(facts, Fact("Run", ns.GetRunKindLabel(st) .. ((info.duration or "") ~= "" and (", " .. info.duration) or "")))
    -- 0.8.0: each name with the game's race and class icons
    table.insert(facts, Fact("Party", (info.party ~= "" and K.Inked(ns.PartyWithIcons(st, info.party, K.size))) or "solo"))
    -- (0.8.3, the author: the counts left the title page; the map's
    -- Places page tells them, UI.RunCounts)
    -- (0.8.3: the built-in writer's label stays in the saved tale, but the
    -- title page no longer shows it)
    -- 0.8.2 plan, part 8: "Not recorded" and "Edited", small and quiet
    -- (StoryTrust.lua)
    -- (1.0: a "(!)" note, the AI's own additions, stands out in red)
    for _, note in ipairs(ns.StoryTrustNotes(st)) do
        if note == ns.TOLD_FREELY_MARK then
            -- (a link, so the mouse over it shows what it means: UI_BookMenu)
            table.insert(facts, "|Hrpcnote:free|h|cffb3140f" .. note .. "|r|h")
        else
            table.insert(facts, "|cff" .. style.muted .. note .. "|r")
        end
    end
    local ft = table.concat(facts, "\n")
    -- (0.8.3 test: with the map beside it the narrower page ran the last
    -- fact line into the page arrow and number: the facts get smaller
    -- until they fit)
    local lineH = K.Measure("Ag", K.size) + 1
    local hasTale = ns.BuildTale and not st.example and ns.BuildTale(st) ~= nil
    local th2 = lineH + 4
    local fsize = K.size + TY.facts
    local fh = K.Measure(ft, fsize)
    while y + fh + (hasTale and (th2 + 8) or 0) > H and fsize > K.size - 3 do
        fsize = fsize - 1
        fh = K.Measure(ft, fsize)
    end
    Add(page, { type = "text", text = ft, size = fsize, y = y, h = fh })
    y = y + fh + 12
    if hasTale then
        Add(page, { type = "link", text = "Read the short tale  -  two pages with its map", story = st, taleSwitch = true,
            y = math.min(y, math.max(0, H - th2)), h = th2 })
        y = y + th2 + 8
    end
    -- (0.8.3: no highlight card and no look-back page in the book; the
    -- numbers wait for a statistics page of their own, later)

    -- the story's pages; the chapter list on the title page fills in after
    local chapters = K.StoryBody(st, info)
    -- 0.7.0: the bosses this story names, for the hover popup
    K.storyBosses = K.storyBosses or {}
    K.storyBosses[st.id] = ns.StoryBosses and ns.StoryBosses(st, st.story or "") or {}
    local starts = {}
    -- 0.8.2 (the author): the chapters are listed on a Contents page of their
    -- own, facing the title page (it is filled in once the chapters' pages
    -- are known)
    local contents
    -- (1.1.0: not in the example book: the welcome opens it at the party
    -- facing Chapter 1)
    if #chapters > 0 and not st.noContents then
        contents = { items = {}, storyId = st.id, contentsPage = true }
        table.insert(pages, contents)
    end
    local cur, cy
    local inChapter
    local function NewPage()
        -- (0.8.2: each page knows its chapter, for the map beside the book)
        cur = { items = {}, storyId = st.id, chapter = inChapter }
        table.insert(pages, cur)
        cy = 0
    end
    for ci, ch in ipairs(chapters) do
        -- every chapter starts on a page of its own (0.8.1: a chapter begins
        -- and ends on its own pages, even a short one)
        inChapter = { n = ci, head = ch.head and ns.StripColors(ch.head) or nil }
        NewPage()
        starts[ci] = #pages
        -- 0.7.0: the chapter's emblem over its heading (default when the
        -- story names none or an unknown one)
        if ch.head or ch.emblem then
            local eh = UI.BOOK_THEME.emblemSize
            Add(cur, { type = "icon", emblem = true, path = ns.EmblemPath and ns.EmblemPath(ch.emblem) or nil, y = cy, h = eh })
            cy = cy + eh + 6
        end
        if ch.head then
            local hs = K.size + TY.chapter
            local t = "|cff" .. style.head .. ch.head .. "|r"
            local h = K.Measure(t, hs, "title")
            Add(cur, { type = "text", text = t, size = hs, font = "title", center = true, y = cy, h = h })
            cy = cy + h + 2
            Add(cur, { type = "flourish", y = cy + 2, h = 14 })
            cy = cy + 22
        end
        for pi, para in ipairs(ch.paras) do
            -- 0.8.3: a moment you marked wears a ribbon in the margin beside
            -- its first line (1.0.1: automatic moments no longer wear a
            -- ring; a ring before every paragraph read as a list)
            local mk = ch.marks and ch.marks[pi]
            if mk == "own" then
                if cy + lineH > H then NewPage() end
                Add(cur, { type = "mark", how = mk, y = cy, h = lineH })
            end
            -- 1.0: a tenth step told alone is a milestone: its chapter
            -- emblem, the words centred and larger, a thin rule under them
            local ms, msWords = nil, nil
            if UI.levelCard then ms, msWords = UI.levelCard.Milestone(para) end
            local parts = ms and {} or K.SpeechParts(para)
            if ms then
                local LV = UI.BOOK_THEME.level
                local eh = UI.BOOK_THEME.emblemSize
                local link = para:match("^%s*(|Hrpclevel:[^|]*|h)") or ""
                local t = link .. msWords .. "|h"
                local size = K.size + (LV.milestone or 3)
                local th = K.Measure(t, size)
                if cy > 0 and cy + 8 + eh + 6 + th + 22 > H then NewPage() end
                if cy > 0 then cy = cy + 8 end
                Add(cur, { type = "icon", emblem = true, milestone = ms,
                    path = ns.EmblemPath and ns.EmblemPath(ns.MilestoneEmblem and ns.MilestoneEmblem(ms) or "crown") or nil, y = cy, h = eh })
                cy = cy + eh + 6
                Add(cur, { type = "text", text = t, size = size, center = true, y = cy, h = th })
                cy = cy + th + 4
                Add(cur, { type = "flourish", y = cy, h = 14 })
                cy = cy + 14 + PARA_GAP + 4
            end
            -- 0.8.1 part 3: what is spoken stands on its own line in the
            -- italic face, as books set it (the game can't change the face
            -- inside one line); the parts of one paragraph keep close
            for qi, part in ipairs(parts) do
                local t, guard, font = part.text, 0, part.spoken and "italic" or nil
                local gap = qi < #parts and SPACING or PARA_GAP
                -- 0.8.1: a large first letter opens each chapter
                if pi == 1 and qi == 1 and not font and K.DropCap then t, cy = K.DropCap(cur, t, cy, H, lineH) end
                -- (1.1.0: words that lead into what is said keep their last
                -- line on the page where the saying starts)
                local keep = not font and parts[qi + 1] and parts[qi + 1].spoken
                while t and guard < 50 do
                    guard = guard + 1
                    local h = K.Measure(t, nil, font)
                    if keep and cy > 0 and cy + h <= H and cy + h + gap + lineH > H then
                        -- (under three lines it moves whole: never one alone)
                        local head, tail
                        if h >= lineH * 3 - 1 then head, tail = K.SplitToFit(t, h - lineH - 1, nil, font) end
                        if head and tail then
                            Add(cur, { type = "text", text = head, font = font, y = cy, h = K.Measure(head, nil, font) })
                            t = tail
                        end
                        NewPage()
                    elseif cy + h <= H or cy == 0 and h > H and K.SplitToFit(t, H, nil, font) == nil then
                        Add(cur, { type = "text", text = t, font = font, y = cy, h = h })
                        cy = cy + h + gap
                        t = nil
                    elseif H - cy >= lineH * 2 then
                        local head, tail = K.SplitToFit(t, H - cy, nil, font)
                        -- (0.8.3 test: a chapter's last word stood alone on
                        -- a page; one line is never left over by itself)
                        if head and tail and H - cy >= lineH * 3 and K.Measure(tail, nil, font) <= lineH + 1 then
                            local h2, t2 = K.SplitToFit(t, H - cy - lineH, nil, font)
                            if h2 and t2 then head, tail = h2, t2 end
                        end
                        if head then
                            Add(cur, { type = "text", text = head, font = font, y = cy, h = K.Measure(head, nil, font) })
                        end
                        NewPage()
                        t = tail
                    else
                        NewPage()
                    end
                end
            end
        end
    end
    -- the end of the story
    if cur and cy + 30 <= H then
        Add(cur, { type = "flourish", y = cy + 8, h = 14 })
    end
    -- the Contents page: its heading, then one line per chapter (as many
    -- as fit)
    if contents then
        local ly = math.floor(H * 0.04)
        local t = "|cff" .. style.head .. "Contents|r"
        local th = K.Measure(t, K.size + 3, "title")
        Add(contents, { type = "text", text = t, size = K.size + 3, font = "title", center = true, y = ly, h = th })
        ly = ly + th + 4
        Add(contents, { type = "flourish", y = ly + 2, h = 14 })
        ly = ly + 30
        for ci, ch in ipairs(chapters) do
            if ly + lineH + 6 > H then break end
            Add(contents, { type = "link", text = ch.head or "Prologue", page = starts[ci], story = st, y = ly, h = lineH + 6 })
            ly = ly + lineH + 6
        end
    end
    return starts
end

-- 0.8.3: the art of a marked moment in the margin
K.MARK_ART = { own = "Interface\\AddOns\\Retold\\Media\\Book\\icon-bookmark.png",
    auto = "Interface\\AddOns\\Retold\\Media\\Book\\ring.png" }

-- 1.0.1: the ink of a signature (iron-gall blue-black, as from a quill)
K.SIGN_INK = "1c2440"

-- 0.8.1 fix part 4: the last page of a story, "The End" (its summary
-- is on the back cover, K.BackSummary).
function K.AddEnd(pages, st)
    local style = K.Style()
    local H = K.ch
    local page = { items = {}, storyId = st.id, ending = true }
    local y = math.floor(H * 0.06)
    local t = "|cff" .. style.head .. "The End|r"
    local th = K.Measure(t, K.size + 5, "title")
    Add(page, { type = "text", text = t, size = K.size + 5, font = "title", center = true, y = y, h = th })
    y = y + th + 4
    Add(page, { type = "flourish", y = y + 2, h = 14 })
    y = y + 26
    -- 1.0.1 (the author 5 Dec): signed at the end, in ink, with the name the
    -- teller wrote on their letter (Options > General changes it)
    local sig = ns.BookSignature and ns.BookSignature(st)
    if sig then
        local signed = "|cff" .. style.muted .. "Signed,|r"
        local sh = K.Measure(signed, K.size - 2, "italic")
        Add(page, { type = "text", text = signed, size = K.size - 2, font = "italic", center = true, y = y, h = sh })
        y = y + sh + 2
        -- (signed by hand: the drawing, in the same ink)
        local drawn = ns.BookSignatureDrawn and ns.BookSignatureDrawn(st)
        if drawn then
            local dw = math.min(K.cw, 300)
            Add(page, { type = "ink", code = drawn, w = dw, h = dw / 3, y = y, h2 = dw / 3, signature = true, name = sig })
            table.insert(pages, page)
            return page
        end
        local ink = "|cff" .. K.SIGN_INK .. sig .. "|r"
        local ih = K.Measure(ink, K.size + 12, "sign") + 6
        Add(page, { type = "text", text = ink, size = K.size + 12, font = "sign", center = true, y = y, h = ih, signature = true })
    end
    table.insert(pages, page)
    return page
end

-- The pages of the open book
function K.Paginate()
    local pages = {}
    local open = ns.state.bookOpen
    K.storyPage = {}
    if open.kind == "story" then
        local st = ns.FindStory(open.id)
        if st then
            K.storyPage[st.id] = 1
            K.AddStory(pages, st)
            K.AddEnd(pages, st)
        end
    else
        local c = ns.FindChronicle(open.id)
        local style = K.Style()
        local stories = c and ns.ChronicleStories(c) or {}
        -- the cover page
        local cover = { items = {}, cover = true }
        table.insert(pages, cover)
        local H, y = K.ch, 0
        local tsize = K.cw > 260 and 24 or 19
        local title = "|cff" .. style.head .. (c and c.title or "") .. "|r"
        local th = K.Measure(title, tsize, "title")
        local cov = c and ns.ChronicleCover(c)
        local scene = cov and type(cov.participants) == "table" and #cov.participants > 0 and ns.Get("storyCover") and UI.CreateStoryScene
        y = math.floor(H * 0.08)
        Add(cover, { type = "text", text = title, size = tsize, font = "title", center = true, y = y, h = th })
        y = y + th + 4
        Add(cover, { type = "flourish", y = y + 2, h = 14 })
        y = y + 26
        if scene then
            local h = math.floor(math.max(110, math.min(240, H * 0.45)))
            Add(cover, { type = "scene", story = cov, y = y, h = h })
            y = y + h + 12
        end
        local first, last = stories[1], stories[#stories]
        local sub
        if first then
            local d1, d2 = (ns.GetBookInfo(first).date or ""):sub(1, 10), (ns.GetBookInfo(last).date or ""):sub(1, 10)
            sub = string.format("%d %s, %s", #stories, #stories == 1 and "story" or "stories",
                (d1 == d2 or d2 == "") and d1 or (d1 .. " to " .. d2))
        else
            sub = "An empty volume"
        end
        local st_ = "|cff" .. style.muted .. sub .. "|r"
        Add(cover, { type = "text", text = st_, center = true, y = y, h = K.Measure(st_) })
        -- the contents (more pages when it is long)
        local lineH = K.Measure("Ag", K.size) + 1
        local rowH = lineH + 6
        local perPage = math.max(3, math.floor((H - 50) / rowH))
        local nToc = math.max(1, math.ceil(#stories / perPage))
        local tocPages = {}
        for i = 1, nToc do
            local p = { items = {}, contents = true }
            table.insert(pages, p)
            tocPages[i] = p
            local head = "|cff" .. style.head .. "Contents|r"
            Add(p, { type = "text", text = head, size = K.size + 3, font = "title", center = true, y = 0, h = K.Measure(head, K.size + 3, "title") })
            Add(p, { type = "flourish", y = 24, h = 14 })
        end
        if #stories == 0 then
            local t = "|cff" .. style.muted .. "No stories yet. Open a story, then Book > Add to a chronicle puts it here.|r"
            Add(tocPages[1], { type = "text", text = t, y = 50, h = K.Measure(t) })
        end
        local rows = {}
        for i, st in ipairs(stories) do
            local p = tocPages[math.floor((i - 1) / perPage) + 1]
            local y2 = 50 + ((i - 1) % perPage) * rowH
            rows[i] = Add(p, { type = "link", text = i .. ".  " .. ns.StripColors(ns.GetBookInfo(st).name or ""), story = st,
                manage = true, index = i, count = #stories, cover = (cov == st), y = y2, h = rowH })
        end
        for i, st in ipairs(stories) do
            K.AddStory(pages, st, i, #stories)
            for n, pg in ipairs(pages) do
                if pg.storyId == st.id and pg.titlePage then K.storyPage[st.id] = n break end
            end
            rows[i].page = K.storyPage[st.id]
        end
    end
    -- 0.6.7: a last right-hand page that would stay blank says The End
    -- (0.8.1 fix part 4: a story ends on its own "The End" page, and a
    -- blank one after it only keeps the spread whole)
    local ended = pages[#pages] and pages[#pages].ending
    if ended and not K.single and #pages % 2 == 1 then
        -- (1.0: left empty, never a lone ornament)
        local blank = { items = {}, storyId = pages[#pages].storyId, blank = true }
        table.insert(pages, blank)
    elseif not ended and not K.single and #pages % 2 == 1 and #pages > 1 then
        local style = K.Style()
        local t = "|cff" .. style.head .. "The End|r"
        local h = K.Measure(t, K.size + 5, "title")
        local mid = math.floor(K.ch / 2)
        table.insert(pages, { items = {
            { type = "text", text = t, size = K.size + 5, font = "title", center = true, y = mid - h - 6, h = h },
            { type = "flourish", y = mid + 4, h = 14 },
        }, storyId = pages[#pages].storyId, blank = true })
    end
    K.list = pages
    return pages
end

-- =========================================================
-- Drawing a page
-- =========================================================
local function PoolFS(p, i)
    local fs = p.fs[i]
    if not fs then
        fs = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetJustifyV("TOP")
        p.fs[i] = fs
    end
    return fs
end

local function PoolTex(p, i)
    local t = p.tex[i]
    if not t then
        t = p:CreateTexture(nil, "ARTWORK")
        p.tex[i] = t
    end
    return t
end

local function LinkEnter(self)
    self.hl:SetVertexColor(0.85, 0.62, 0.20, 0.24)
    self.hl:Show()
    local c = self.hoverColor
    if c then
        self.label:SetTextColor(c[1], c[2], c[3])
        if self.under then
            self.under:SetVertexColor(c[1], c[2], c[3], 0.78)
            self.under:Show()
        end
    end
    if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
    if self.manage then
        for _, b in ipairs(self.tools) do b:Show() end
    end
    if self.story then B.StoryTip(self, self.story) end
end
local function LinkLeave(self)
    UI.HideTooltip()
    if self.IsMouseOver and self:IsMouseOver() then return end
    self.hl:Hide()
    if self.under then self.under:Hide() end
    local rc = self.restColor
    if rc then self.label:SetTextColor(rc[1], rc[2], rc[3]) end
    if ResetCursor then pcall(ResetCursor) end
    for _, b in ipairs(self.tools) do b:Hide() end
end

local function PoolLink(p, i)
    local r = p.links[i]
    if r then return r end
    r = CreateFrame("Button", nil, p)
    r:SetFrameLevel(p:GetFrameLevel() + 5)
    r.hl = r:CreateTexture(nil, "BACKGROUND")
    r.hl:SetAllPoints(r)
    r.hl:SetTexture(UI.SOLID_TEX)
    r.hl:SetVertexColor(0.85, 0.62, 0.20, 0.16)
    r.hl:Hide()
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.label:SetPoint("LEFT", 2, 0)
    r.label:SetJustifyH("LEFT")
    r.label:SetWordWrap(false)
    r.under = r:CreateTexture(nil, "ARTWORK")
    r.under:SetTexture(UI.SOLID_TEX)
    r.under:SetHeight(1)
    r.under:SetPoint("TOPLEFT", r.label, "BOTTOMLEFT", 0, -1)
    r.under:SetPoint("TOPRIGHT", r.label, "BOTTOMRIGHT", 0, -1)
    r.under:Hide()
    r.num = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.num:SetPoint("RIGHT", -2, 0)
    r.num:SetJustifyH("RIGHT")
    r.label:SetPoint("RIGHT", r.num, "LEFT", -8, 0)
    -- order and cover tools of a chronicle's contents, shown on hover
    r.tools = {}
    local function Tool(text, tip, fn)
        local b = UI.CreateSleekButton(r, 38, 16, text, "tool")
        b.tipTitle, b.tipText = GOLD .. text .. "|r", tip
        b:SetScript("OnClick", function() fn(r) end)
        b:HookScript("OnLeave", function() LinkLeave(r) end)
        b:Hide()
        table.insert(r.tools, b)
        return b
    end
    local out = Tool("Out", "Takes this story out of the chronicle. It stays in the Story Book.", function(x) ns.RemoveStoryFromChronicle(x.story.id) end)
    out:SetPoint("RIGHT", r.num, "LEFT", -6, 0)
    local cov = Tool("Cover", "Shows this story's party scene on the chronicle's cover.", function(x) ns.SetChronicleCover(ns.state.bookOpen.id, x.story.id) end)
    cov:SetPoint("RIGHT", out, "LEFT", -2, 0)
    local down = Tool("Down", "Moves this story one place later.", function(x) ns.MoveChronicleStory(x.story.id, 1) end)
    down:SetPoint("RIGHT", cov, "LEFT", -2, 0)
    local up = Tool("Up", "Moves this story one place earlier.", function(x) ns.MoveChronicleStory(x.story.id, -1) end)
    up:SetPoint("RIGHT", down, "LEFT", -2, 0)
    r.up, r.down, r.cov = up, down, cov
    r:SetScript("OnEnter", LinkEnter)
    r:SetScript("OnLeave", LinkLeave)
    r:SetScript("OnClick", function(self)
        if self.taleSwitch and self.story and UI.OpenTale then
            UI.OpenTale(self.story.id)
            return
        end
        if self.page then K.GoTo(self.page) end
    end)
    p.links[i] = r
    return r
end

-- A scene as a still picture, for the turning leaf (a live model cannot
-- be squeezed by an animation): the painting printed on the page (0.8.1
-- fix part 4: it was a dark box) and the party's shadows
local function StillScene(p, it, x0, top, ntex)
    local function Tex()
        ntex = ntex + 1
        local t = PoolTex(p, ntex)
        t:ClearAllPoints()
        t:SetTexCoord(0, 1, 0, 1)
        return t
    end
    local stage = Tex()
    stage:SetTexture((UI.ScenePagePicture(it.story)))
    stage:SetVertexColor(1, 1, 1, 1)
    stage:SetPoint("TOPLEFT", p, "TOPLEFT", x0, -(top + it.y))
    stage:SetSize(K.cw, it.h)
    stage:Show()
    local people = type(it.story) == "table" and type(it.story.participants) == "table" and it.story.participants or {}
    local n = math.min(#people, 5)
    local h = it.h * 0.7
    local w = h * 0.5
    local step = math.min(w * 0.9, (K.cw - 16 - w) / math.max(1, n - 1))
    local left = x0 + (K.cw - (w + (n - 1) * step)) / 2
    for i = 1, n do
        local t = Tex()
        local tex, unknown = ns.ShadowTexture(people[i].race, people[i].sex)
        t:SetTexture(tex)
        t:SetTexCoord(UI.figures.TEX_L, UI.figures.TEX_R, 0, 1)
        UI.figures.InkFigure(t, unknown)
        t:SetSize(w, h)
        t:SetPoint("BOTTOMLEFT", p, "TOPLEFT", left + (i - 1) * step, -(top + it.y + it.h - 20))
        t:Show()
    end
    return ntex
end

-- Draws page `n` of the open book on side `side` (1 left, 2 right)
function K.DrawPage(side, n)
    return K.DrawOn(K.pages[side], side, n)
end

-- An open book's pages without their words (while the window is resized)
function K.Blank()
    for _, p in ipairs(K.pages) do
        for _, x in ipairs(p.fs) do x:Hide() end
        for _, x in ipairs(p.tex) do x:Hide() end
        for _, x in ipairs(p.links) do x:Hide() end
        if p.scene then p.scene.frame:Hide() end
        if p.bossScene then p.bossScene.frame:Hide() end
        p.num:SetText("")
    end
    K.sig = nil     -- the next show lays the pages out and draws them again
end

-- Draws page `n` on the page frame `p` as it lies on side `side`. still:
-- for the turning leaf, where a 3D scene is a still picture
function K.DrawOn(p, side, n, still)
    local style = K.Style()
    for _, x in ipairs(p.fs) do x:Hide() end
    for _, x in ipairs(p.tex) do x:Hide() end
    for _, x in ipairs(p.links) do x:Hide() end
    -- the 3D scene and boss panel stay up when this page shows them
    -- again (hiding them would reload their models)
    local usedScene, usedBoss = false, false
    local function Finish()
        if p.scene and not usedScene then p.scene.frame:Hide() end
        if p.bossScene and not usedBoss then p.bossScene.frame:Hide() end
    end
    local page = K.list and K.list[n]
    p.num:SetText(page and tostring(n) or "")
    if not page then return Finish() end
    if page.storyId and not still then B.seen[page.storyId] = true end
    local x0, top = K.TextX(side), PAD_TOP
    if p.inkHost then p.inkHost:Hide() end
    local nfs, ntex, nlink = 0, 0, 0
    for _, it in ipairs(page.items) do
        if it.type == "text" then
            nfs = nfs + 1
            local fs = PoolFS(p, nfs)
            UI.BookFont(fs, it.font or "body", it.size or K.size)
            fs:SetSpacing(SPACING)
            fs:SetWidth(it.w or K.cw)
            fs:SetWordWrap(true)
            fs:SetJustifyH(it.center and "CENTER" or "LEFT")
            fs:SetTextColor(style.body[1], style.body[2], style.body[3])
            fs:SetShadowOffset(style.shadow > 0 and 1 or 0, style.shadow > 0 and -1 or 0)
            fs:SetShadowColor(0, 0, 0, style.shadow)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", p, "TOPLEFT", x0 + (it.x or 0), -(top + it.y))
            fs:SetText(K.BossLinks(it.text, page.storyId))
            fs:Show()
        elseif it.type == "flourish" or it.type == "icon" then
            ntex = ntex + 1
            local t = PoolTex(p, ntex)
            t:ClearAllPoints()
            if it.type == "flourish" then
                t:SetTexture(B.Art("flourish"))
                t:SetTexCoord(0, 1, 0, 1)
                t:SetSize(math.min(160, K.cw * 0.6), 14)
                t:SetVertexColor(K.Night() and 1 or 0.75, K.Night() and 1 or 0.55, K.Night() and 1 or 0.30)
            elseif it.emblem then
                -- 0.8.1 part 3: emblems are painted medallions, in their
                -- own colours
                t:SetTexture(it.path)
                t:SetTexCoord(0, 1, 0, 1)
                t:SetSize(it.h, it.h)
                t:SetVertexColor(1, 1, 1)
            else
                t:SetTexture(it.path)
                t:SetTexCoord(ns.IconCoords(it.path))
                t:SetSize(it.h, it.h)
                t:SetVertexColor(1, 1, 1)
            end
            t:SetPoint("TOP", p, "TOPLEFT", x0 + K.cw / 2, -(top + it.y))
            t:Show()
        elseif it.type == "ink" then
            -- 1.0.1: a signature drawn by hand (UI_SignPad.lua)
            p.inkHost = p.inkHost or CreateFrame("Frame", nil, p)
            local host = p.inkHost
            host:ClearAllPoints()
            host:SetSize(it.w, it.h)
            host:SetPoint("TOP", p, "TOPLEFT", x0 + K.cw / 2, -(top + it.y))
            local c = K.SIGN_INK
            local r, g, b = tonumber(c:sub(1, 2), 16) / 255, tonumber(c:sub(3, 4), 16) / 255, tonumber(c:sub(5, 6), 16) / 255
            UI.DrawInk(host, ns.SignStrokes(it.code), it.w, it.h, { r, g, b, 0.95 }, 2)
            host:Show()
            p.inkUsed = true
        elseif it.type == "mark" then
            -- 0.8.3: the ribbon (yours) or the ring (automatic) in the margin
            ntex = ntex + 1
            local t = PoolTex(p, ntex)
            t:ClearAllPoints()
            t:SetTexCoord(0, 1, 0, 1)
            if it.how == "own" then
                t:SetTexture(K.MARK_ART.own)
                t:SetSize(9, 13)
                t:SetVertexColor(0.72, 0.18, 0.14)
            else
                t:SetTexture(K.MARK_ART.auto)
                t:SetSize(9, 9)
                t:SetVertexColor(0.55, 0.40, 0.22)
            end
            t:SetPoint("TOPRIGHT", p, "TOPLEFT", x0 - 5, -(top + it.y + 2))
            t:Show()
        elseif it.type == "link" then
            nlink = nlink + 1
            local r = PoolLink(p, nlink)
            r.story, r.page, r.manage, r.taleSwitch = it.story, it.page, it.manage, it.taleSwitch
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", p, "TOPLEFT", x0, -(top + it.y))
            r:SetSize(K.cw, it.h)
            for _, fs in ipairs({ r.label, r.num }) do
                UI.BookFont(fs, "body", K.size)
                fs:SetTextColor(style.body[1], style.body[2], style.body[3])
                fs:SetShadowOffset(0, 0)
            end
            r.restColor = style.body
            r.hoverColor = K.Night() and { 1.00, 0.86, 0.48 } or { 0.54, 0.16, 0.10 }
            r.label:SetText(it.text)
            r.num:SetText(it.page and ("|cff" .. style.muted .. it.page .. "|r") or "")
            if it.manage then
                if it.index == 1 then r.up:Disable() else r.up:Enable() end
                if it.index == it.count then r.down:Disable() else r.down:Enable() end
                if it.cover then r.cov:Disable() else r.cov:Enable() end
            end
            r.hl:Hide()
            if r.under then r.under:Hide() end
            for _, b in ipairs(r.tools) do b:Hide() end
            if still then r:EnableMouse(false) end
            r:Show()
        elseif still and (it.type == "scene" or it.type == "boss") then
            ntex = StillScene(p, it, x0, top, ntex)
        elseif it.type == "scene" and not K.noModels then
            if not p.scene then
                local ok, scene = pcall(UI.CreateStoryScene, p, {
                    page = true,
                    bigTip = "Shows the whole party side by side in a big window. Or click the scene.",
                    onBig = function(sc) UI.OpenBigScene(sc.story, sc.view, ns.GetBookInfo(sc.story).name) end,
                })
                if ok and scene then
                    p.scene = scene
                    scene.frame:SetFrameLevel(p:GetFrameLevel() + 4)
                end
            end
            if p.scene then
                usedScene = true
                local sc = p.scene
                sc.frame:ClearAllPoints()
                sc.frame:SetPoint("TOPLEFT", p, "TOPLEFT", x0, -(top + it.y))
                sc.frame:SetSize(K.cw, it.h)
                if sc.story ~= it.story then
                    sc.frame:Show()
                    pcall(sc.SetStory, sc, it.story)
                elseif not sc.frame:IsShown() then
                    sc.frame:Show()
                end
            end
        elseif it.type == "boss" and not K.noModels then
            if not p.bossScene then
                local ok, scene = pcall(UI.CreateStoryScene, p, {
                    page = true,
                    bigTip = "Shows this fight in a big window. Or click the scene.",
                    onBig = function(sc) UI.OpenBigScene(sc.story, sc.view, ns.GetBookInfo(sc.story).name, sc.bossName) end,
                })
                if ok and scene then
                    p.bossScene = scene
                    scene.frame:SetFrameLevel(p:GetFrameLevel() + 4)
                end
            end
            if p.bossScene then
                usedBoss = true
                local sc = p.bossScene
                sc.frame:ClearAllPoints()
                sc.frame:SetPoint("TOPLEFT", p, "TOPLEFT", x0, -(top + it.y))
                sc.frame:SetSize(K.cw, it.h)
                if sc.story ~= it.story or sc.bossName ~= it.boss then
                    sc.frame:Show()
                    pcall(sc.SetBoss, sc, it.story, it.boss)
                elseif not sc.frame:IsShown() then
                    sc.frame:Show()
                end
            end
        end
    end
    Finish()
end

-- Both pages, the corners and the page count
function K.Render(sides)
    local n = #(K.list or {})
    local l, r = K.pages[1], K.pages[2]
    if K.single then
        if not sides or sides[1] then K.DrawPage(1, K.at) end
        K.Arrows(K.at <= 1, K.at >= n)
        K.pageText:SetText("|cffd7c4a3" .. K.at .. " of " .. n .. "|r")
    else
        if not sides or sides[1] then K.DrawPage(1, K.at) end
        if not sides or sides[2] then K.DrawPage(2, K.at + 1) end
        K.Arrows(K.at <= 1, K.at + 1 >= n)
        K.pageText:SetText("|cffd7c4a3" .. K.at .. (K.at + 1 <= n and ("-" .. (K.at + 1)) or "") .. " of " .. n .. "|r")
    end
    if K.list and K.list[K.at] and K.list[K.at].storyId then ns.state.bookStoryId = K.list[K.at].storyId end
    if K.Edges then K.Edges() end
    -- 0.6.8: the open story's music (dungeons and raids)
    local page = K.list and K.list[K.at]
    if UI.BookMusic then UI.BookMusic(page and page.storyId and ns.FindStory(page.storyId) or nil) end
    K.last[K.Key()] = K.at
end

function K.Key()
    local o = ns.state.bookOpen or {}
    return tostring(o.kind) .. ":" .. tostring(o.id)
end

-- The first page shown when page `n` is wanted (a spread starts odd)
function K.SpreadOf(n)
    n = math.max(1, math.min(n, #(K.list or {})))
    if K.single then return n end
    return (n % 2 == 1) and n or (n - 1)
end
