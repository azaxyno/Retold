local ADDON_NAME, ns = ...
-- The words of a book page (1.2: moved out of UI_BookPages.lua, no change in
-- behaviour): the large first letter of a chapter (K.DropCap) and the
-- spoken words (K.SpeechParts). Loaded before UI_BookPages.lua.
local UI = ns.UI
local K = UI.book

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
-- 1.2 (two tiers of chat): a quote of three words or fewer stays in its
-- line, and so do the quotes of a sentence that holds two or more of
-- them ("x," said Dorin, and Isolde answered, "y."): only a lone quote
-- that is a sentence of its own (four words or more) is set apart.
-- =========================================================
do
    local OPEN = { ['"'] = '"', ["\226\128\156"] = "\226\128\157" }
    local function Plain(t)
        return ns.StripColors(t):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    end
    local function Inner(q)
        return (Plain(q):gsub('^%s*["\226\128\156]+', ""):gsub('["\226\128\157]+%s*$', ""))
    end
    local function Spoken(q)
        local _, words = Inner(q):gsub("%S+", "")
        return words >= 4
    end
    -- do two quotes in a row stand in one sentence? (nothing ends the
    -- sentence between them: a quote's own closing mark, or one outside)
    local function SameSentence(text, a, b)
        local inner = Inner(text:sub(a[1], a[2]))
        local gap = Plain(text:sub(a[2] + 1, b[1] - 1))
        if gap:find("[%.!%?]%s") or gap:find("[%.!%?]%s*$") then return false end
        if inner:find("%.%s*$") then return false end
        if inner:find("[!%?]%s*$") and not gap:find("^%s*%l") then return false end
        return true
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
        -- the quotes of one sentence: two or more stay in the line
        local crowd = {}
        local first = 1
        for k = 1, #quotes do
            if k == #quotes or not SameSentence(text, quotes[k], quotes[k + 1]) then
                if k > first then for j = first, k do crowd[j] = true end end
                first = k + 1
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
        local apart, inline = 0, 0
        for k, q in ipairs(quotes) do
            local seg = text:sub(q[1], q[2])
            if crowd[k] or not Spoken(seg) then
                inline = inline + 1
            elseif Spoken(seg) then
                apart = apart + 1
                Push(from, q[1] - 1, false)
                Push(q[1], q[2], true)
                from = q[2] + 1
            end
        end
        K.speechStats = K.speechStats or { apart = 0, inline = 0 }
        K.speechStats.apart, K.speechStats.inline = K.speechStats.apart + apart, K.speechStats.inline + inline
        if from == 1 then return { { text = text } } end
        Push(from, n, false)
        if #parts == 0 then return { { text = text } } end
        return parts
    end
end

-- =========================================================
-- 1.3 (pass 2b): staged talk. The chronicler sets a standout exchange as
-- a lead line ending on a colon, then one paragraph a line, "Name: line"
-- as typed (Stories/NarratorStage.lua). K.StagedLine(paras, i) says
-- whether paragraph i is such a line and gives it with the name inked;
-- the book sets it indented (UI_BookPages.lua) and counts it for the
-- self-check ("book staged talk"). Plain text: an older client shows the
-- same lines unindented.
-- =========================================================
K.STAGE_INDENT = 18
do
    local function Plain(t)
        return (ns.StripColors(tostring(t or "")):gsub("|H.-|h", ""):gsub("|h", ""))
    end
    local function Line(t)
        local who, rest = Plain(t):match("^([^%s:]+): (.+)$")
        if not who or #who > 24 then return nil end
        return who, rest
    end
    function K.StagedLine(paras, i)
        local t = paras and paras[i]
        if type(t) ~= "string" or i <= 1 then return nil end
        local who, rest = Line(t)
        if not who then return nil end
        -- (what stands before it: the lead line, ending on a colon, or another line of it)
        local j, back = i - 1, 0
        while j >= 1 and back < 8 do
            local p = Plain(paras[j]):gsub("%s+$", "")
            if Line(paras[j]) then
                j, back = j - 1, back + 1
            else
                if p:sub(-1) ~= ":" then return nil end
                return "|cff" .. K.Style().head .. who .. ":|r " .. rest
            end
        end
        return nil
    end
end

