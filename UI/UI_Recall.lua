local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- MEMORIES FROM OLD BOOKS (1.1.0): the screen
-- Features/Recall makes a memory and tells ns.Notify("recall", "show",
-- memory) (and ("recall", "hide", "cut", key) when a fight or a landing
-- cuts one short). This file listens, picks the look the player chose
-- (Options > Notifications > Memories) and keeps what the three looks share:
--
--   THOUGHT  a few words floating over the world (UI_RecallThought.lua)
--   SLIP     a slip of the book's parchment above the chat (UI_RecallSlip.lua)
--   CHAT     one local line in the chat window, with the book as a link
--
-- A look is { Show(c), Hide(c, secs) } and is put in R.looks. c is what is
-- showing now: { m = memory, look, t0, preview, ended, hovered }.
-- What the player did with it goes to ns.RecallOutcome (never for a
-- preview): opened / hovered / faded / closed / notTonight / fewer /
-- barred / quiet. A cut one was already reported by the data side.
-- The screen never words anything and never keeps a word: the memory's
-- words are made in the engine, from the bank.
-- Nothing here is sent; the chat line is local (AddMessage), never a
-- whisper and never a question.
--
--   UI.recall.Preview()       one memory now, outside every rule, counts
--                             for nothing (Options, /retold memory)
--   UI.recall.Showing()       what is showing now, or nil
-- =========================================================
local R = { looks = {}, chat = {}, nPreview = 0 }
UI.recall = R

R.COLOR = {
    cream = { 0.93, 0.89, 0.80 },
    who = { 0.80, 0.74, 0.64 },
    ember = { 0.90, 0.48, 0.28 },      -- the heading: lighter than the book's red, which is too dark outdoors
    link = { 0.95, 0.62, 0.34 },       -- "Open the book"
    ink = { 0.16, 0.10, 0.05 },        -- on parchment
    red = { 0.56, 0.16, 0.14 },
}

function R.Clock() return GetTime and GetTime() or 0 end
function R.Moving() return ns.Get("bookMotion") and true or false end
function R.Scale()
    local N = UI.note
    return (N and N.SCALES and N.SCALES[ns.Get("noteSize")]) or 1
end
local function IsOver(f)
    if not f then return false end
    if f.IsMouseOver then
        local ok, v = pcall(f.IsMouseOver, f)
        if ok then return v and true or false end
    end
    if MouseIsOver then
        local ok, v = pcall(MouseIsOver, f)
        return ok and v and true or false
    end
    return false
end
R.IsOver = IsOver

-- ---------------------------------------------------------
-- Words on the screen: a friend's name softly in their class colour
-- ---------------------------------------------------------
local function Soft(text, classFile)
    local key = ns.ClassToken and ns.ClassToken(classFile)
    local hex = key and ns.CLASS_COLORS and ns.CLASS_COLORS[key]
    if type(hex) ~= "string" or #hex ~= 6 then return text end
    local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
    if not (r and g and b) then return text end
    -- a third of the way to cream, so a bright class is not harsh over snow
    r, g, b = r + (237 - r) * 0.35, g + (227 - g) * 0.35, b + (204 - b) * 0.35
    return string.format("|cff%02x%02x%02x%s|r", math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5), text)
end

function R.Dress(text, names)
    text = tostring(text or "")
    for _, n in ipairs(names or {}) do
        if type(n.text) == "string" and n.text ~= "" and n.classFile then
            local pat = "%f[%w]" .. (n.text:gsub("%p", "%%%0")) .. "%f[%W]"
            text = text:gsub(pat, function() return Soft(n.text, n.classFile) end, 1)
        end
    end
    return text
end

-- A choice: ink words with a thin underline
function R.InkWord(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(18)
    b.label = UI.BookText(b, "OVERLAY", "body", 12)
    b.label:SetPoint("LEFT")
    b.under = b:CreateTexture(nil, "ARTWORK")
    b.under:SetTexture(UI.SOLID_TEX)
    b.under:SetHeight(1)
    b.under:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -1)
    b.under:SetPoint("TOPRIGHT", b.label, "BOTTOMRIGHT", 0, -1)
    b.size = size
    b:RegisterForClicks("LeftButtonUp")
    function b:SetWords(words, c, shadow)
        if UI.BookFont then UI.BookFont(self.label, "body", self.size) end
        self.label:SetTextColor(c[1], c[2], c[3])
        if shadow then
            self.label:SetShadowColor(0, 0, 0, 0.9)
            self.label:SetShadowOffset(1, -1)
        else
            self.label:SetShadowColor(0, 0, 0, 0)
        end
        self.label:SetText(words or "")
        self.under:SetVertexColor(c[1], c[2], c[3], 0.8)
        self:SetWidth(math.ceil(self.label:GetStringWidth() or 40) + 2)
    end
    b:SetScript("OnEnter", function(self) self.under:SetHeight(2) end)
    b:SetScript("OnLeave", function(self) self.under:SetHeight(1) end)
    return b
end

-- ---------------------------------------------------------
-- What the player did with it
-- ---------------------------------------------------------
function R.Showing() return R.cur end

-- A memory that was only a preview (or from the example book) is never kept
function R.Report(out)
    local c = R.cur
    if not c or c.ended or c.preview then return false end
    if out == "hovered" then
        if c.hovered then return false end
        c.hovered = true
    elseif out == "faded" then
        -- (it was read with the mouse over it: that stays the answer)
        if c.hovered then return false end
        c.ended = true
    else
        c.ended = true
    end
    return ns.RecallOutcome(c.m.key, out, R.Clock() - c.t0)
end

-- Whatever the answer, the memory goes: quickly, or at once
function R.End(secs)
    local c = R.cur
    if not c then return end
    c.ended = true
    c.look.Hide(c, secs)
end

-- the look says it is gone
function R.Done(c)
    if R.cur == c then R.cur = nil end
end

-- The book line under a memory (short on a flight), or "" when there is none
function R.AttrOf(m)
    local a = m and (m.trigger == "flight" and m.attrShort or m.attr)
    return ns.StripColors and ns.StripColors(tostring(a or "")) or tostring(a or "")
end

-- A memory of a book that can be opened (a look-ahead for an empty shelf has none)
function R.HasBook(m)
    if m and type(m.volume) == "table" and m.volume.volId ~= nil then return UI.OpenVolume ~= nil end
    return m and not m.empty and m.storyId ~= nil and tostring(m.storyId) ~= ""
end

-- ---------------------------------------------------------
-- The remembered moment: the page of the open book that holds it
-- ---------------------------------------------------------
-- (plain words only: colours, links and marks out, lower case)
local function Plain(s)
    s = tostring(s or ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", " "):gsub("|A.-|a", " ")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:lower():gsub("[^%w']+", " ")
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
R.MOMENT = { words = 6, least = 3 }   -- a long line is looked for by its first words
local function Needle(w)
    local n, out = 0, {}
    for word in Plain(w):gmatch("%S+") do
        n = n + 1
        if n > R.MOMENT.words then break end
        out[#out + 1] = word
    end
    local s = table.concat(out, " ")
    return #s >= R.MOMENT.least and s or nil
end
-- The first page of the story `id` in `list` (the book's pages) that holds
-- the moment: its words in their order (the best first), else its level
-- mark; nil when the book does not hold it (a freely told one may not).
-- Second result: what matched ("word", "look", "level"), for the debug line.
-- A book names a lord by his look ("a trogg chieftain of the caves"), so
-- when no word is on a page the lord's long, then short, look is tried.
-- A player's name alone is on every page and is never a fallback by itself.
function R.MomentPage(list, id, moment)
    if type(list) ~= "table" or type(moment) ~= "table" then return nil end
    local texts = {}
    for n, pg in ipairs(list) do
        if type(pg) == "table" and pg.storyId ~= nil and tostring(pg.storyId) == tostring(id)
            and not (pg.titlePage or pg.contentsPage or pg.contents or pg.cover or pg.blank) then
            local raw = {}
            for _, it in ipairs(type(pg.items) == "table" and pg.items or {}) do
                if type(it) == "table" and type(it.text) == "string" then raw[#raw + 1] = it.text end
            end
            raw = table.concat(raw, " ")
            texts[#texts + 1] = { n = n, raw = raw, plain = " " .. Plain(raw) .. " " }
        end
    end
    for _, w in ipairs(type(moment.words) == "table" and moment.words or {}) do
        local needle = Needle(w)
        if needle then
            for _, t in ipairs(texts) do
                if t.plain:find(" " .. needle .. " ", 1, true) then return t.n, "word" end
            end
        end
    end
    if ns.BossWords then
        for which = 1, 2 do
            for _, w in ipairs(type(moment.words) == "table" and moment.words or {}) do
                local ok, a, b = pcall(ns.BossWords, w)
                local look = ok and (which == 1 and a or b) or nil
                local needle = type(look) == "string" and Needle(look) or nil
                if needle then
                    for _, t in ipairs(texts) do
                        if t.plain:find(" " .. needle .. " ", 1, true) then return t.n, "look" end
                    end
                end
            end
        end
    end
    if moment.level then
        local tag = "rpclevel:" .. tostring(moment.level) .. ":"
        for _, t in ipairs(texts) do
            if t.raw:find(tag, 1, true) then return t.n, "level" end
        end
    end
    return nil
end

-- Opens book `id` at the remembered moment, or at its front when the
-- moment is not in it
function R.OpenAt(id, moment)
    if not UI.OpenStoryBook then return end
    if type(moment) ~= "table" then return UI.OpenStoryBook(id) end
    UI.OpenStoryBook(id, function(list)
        local n, how = R.MomentPage(list, id, moment)
        ns.Debug("ui", "memory: book opened " .. (n and ("at page " .. n .. " (matched by " .. tostring(how) .. ")") or "at the front (moment not found)"))
        return n
    end)
end

function R.Open()
    local c = R.cur
    if not c then return end
    if not R.HasBook(c.m) then return end
    local id, moment = c.m.storyId, c.m.moment
    R.Report("opened")
    R.End(0.3)
    -- (1.4, Recall 2.0) a moment of the solo road opens its volume at that
    -- moment (the volume's overview when the moment is no longer in it)
    local v = c.m.volume
    if type(v) == "table" and v.volId ~= nil and UI.OpenVolume then
        -- (is the moment still kept? else the volume opens at its overview)
        local vol = ns.VolumeOf and ns.VolumeOf(v.volId)
        local kept = false
        for _, b in ipairs(type(vol) == "table" and type(vol.beats) == "table" and vol.beats or {}) do
            if type(b) == "table" and v.cardId ~= nil and b.id == v.cardId then kept = true break end
        end
        local ok, shown = pcall(UI.OpenVolume, v.volId, kept and v.cardId or nil)
        local where = kept and "at its moment" or "at its overview"
        ns.Debug("ui", "memory: volume opened " .. ((ok and shown) and where or "not (" .. tostring(shown) .. ")"))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("memory opened a volume", (ok and shown) and where or "no") end
        return
    end
    R.OpenAt(id, moment)
end

function R.NotTonight()
    R.Report("notTonight")
    R.End(0.3)
end

function R.Close()
    R.Report("closed")
    R.End(0.3)
end

-- The small menu (right click anywhere on it, or the "..." word)
function R.Menu(anchor)
    local c = R.cur
    if not c then return end
    local function Answer(out)
        return function()
            R.Report(out)
            R.End(0.3)
        end
    end
    UI.OpenMenu(anchor, {
        { text = "Fewer memories like this", fn = Answer("fewer") },
        { text = "Not from this book again", fn = Answer("barred") },
        { text = "Quiet until tomorrow", fn = Answer("quiet") },
        { text = "Memory options", fn = function()
            R.End(0.3)
            UI.OpenOptionsPage("MEMORIES")
        end },
    }, { width = 210 })
end

-- ---------------------------------------------------------
-- The chat line: one local line, the book's title as a link
-- ---------------------------------------------------------
local function Clean(s)
    s = ns.StripColors and ns.StripColors(tostring(s or "")) or tostring(s or "")
    return (s:gsub("[%[%]|]", ""))
end

R.looks.CHAT = {
    Show = function(c)
        local m = c.m
        local line = R.Dress(Clean(tostring(m.line or "") .. (m.line2 and (" " .. tostring(m.line2)) or "")), m.names)
        local who = R.Dress(Clean(m.who), m.names)
        local text = line .. ((who ~= "") and (" " .. who) or "")
        if m.example then text = text .. " (the example book)" end
        local head = Clean(m.head)
        local attr = Clean(R.AttrOf(m))
        local link = ""
        if R.HasBook(m) and not m.volume then
            -- the book's line is the link: a click opens that exact book
            local label = attr ~= "" and attr or Clean(m.title)
            link = "  |cfff2a05a|Haddon:Retold:book:" .. tostring(m.storyId) .. "|h[" .. label .. "]|h|r"
            R.chat[tostring(m.storyId)] = { key = m.key, preview = c.preview, opened = false, moment = m.moment }
            R.chatLast = tostring(m.storyId)
        elseif attr ~= "" then
            link = "  |cff9aa5b4" .. attr .. "|r"
        end
        if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
            pcall(DEFAULT_CHAT_FRAME.AddMessage, DEFAULT_CHAT_FRAME,
                "|cffd9b36cRetold:|r " .. (head ~= "" and ("|cffd9b36c" .. head .. "|r ") or "") .. "|cffe8dcc4" .. text .. "|r" .. link)
        end
        -- (a line in the chat has no life of its own: it can only be shown, and opened)
        R.cur = nil
    end,
    Hide = function() end,
}

-- the book from a chat line, the link or the command
function R.OpenChat(id)
    id = tostring(id or R.chatLast or "")
    if id == "" or id == "nil" then return end
    local rec = R.chat[id]
    if rec and not rec.opened then
        rec.opened = true
        if not rec.preview then ns.RecallOutcome(rec.key, "opened") end
    end
    -- (no book, no open: never "book:nil"); at the moment the line remembered
    R.OpenAt(id, rec and rec.moment)
end

local lastLink, lastLinkAt = nil, 0
local function OnLink(link)
    local id = type(link) == "string" and link:match("^addon:Retold:book:(.+)$")
    if not id then return end
    -- (the game may tell both ways at once: one click opens one book)
    local now = R.Clock()
    if id == lastLink and now - lastLinkAt < 0.5 then return end
    lastLink, lastLinkAt = id, now
    R.OpenChat(id)
end
if EventRegistry and EventRegistry.RegisterCallback then
    pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", function(_, link) OnLink(link) end, R)
end
if hooksecurefunc then pcall(hooksecurefunc, "SetItemRef", function(link) OnLink(link) end) end

-- ---------------------------------------------------------
-- The way in
-- ---------------------------------------------------------
function R.Show(m)
    if R.cur then
        -- a newer one takes its place; nothing is said of the old one
        R.cur.ended = true
        R.cur.look.Hide(R.cur, 0)
        R.cur = nil
    end
    local look = R.looks[ns.Get("recallLook")] or R.looks.THOUGHT
    local c = { m = m, look = look, t0 = R.Clock(), preview = R.previewing and true or false }
    R.cur = c
    look.Show(c)
    -- the first real campfire or flight memory: one quiet line, once
    if m.firstReal and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        pcall(DEFAULT_CHAT_FRAME.AddMessage, DEFAULT_CHAT_FRAME,
            "|cff9aa5b4A memory from your shelf. Adjust anytime in Options.|r")
    end
end

-- A fight or a landing cut it (the data side reported it already)
function R.Cut(key, secs)
    local c = R.cur
    if not c or (key and c.m.key ~= key) then return end
    c.ended = true
    c.look.Hide(c, secs or 0.5)
end

ns.Listen("recall", function(what, a, b, c)
    if what == "show" then
        if type(a) == "table" then R.Show(a) end
    elseif what == "hide" then
        R.Cut(b, tonumber(c))
    end
end)

-- a fight: it goes (the data side reports a memory it asked for; a
-- preview was never asked for)
ns.On("PLAYER_REGEN_DISABLED", function()
    local c = R.cur
    if c then R.Cut(nil, 0) end
end)

-- turned off while one shows: it goes
ns.Listen("setting", function(key, value)
    if key == "recall" and not value and R.cur then R.End(0.3) end
end)

-- With Alt+Z the whole interface is hidden, and a frame under UIParent hides
-- with it. A memory that shows then stands under WorldFrame instead, at the
-- size and place it would have had (it is still anchored to UIParent, which
-- keeps its shape while hidden). The look calls this when it shows.
function R.Stage(f, strata)
    if not f or not f.SetParent then return end
    local hidden = UIParent and UIParent.IsShown and not UIParent:IsShown()
    local ui = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    local worldScale = (WorldFrame and WorldFrame.GetEffectiveScale and WorldFrame:GetEffectiveScale()) or 1
    if hidden and WorldFrame then
        f:SetParent(WorldFrame)
        f:SetScale(R.Scale() * ui / worldScale)
    else
        f:SetParent(UIParent)
        f:SetScale(R.Scale())
    end
    R.stagedHidden = hidden and true or false
    R.staged = { f = f, strata = strata }
    if f.GetName and ns.SelfCheckNote then
        local ok, w, h = pcall(function() return f:GetWidth(), f:GetHeight() end)
        ns.SelfCheckNote("memory with UI hidden", string.format("%s: %s (scale %.2f, %sx%s, strata %s)",
            tostring(f:GetName()), hidden and "under WorldFrame" or "under UIParent", f:GetScale() or 0,
            tostring(ok and w and math.floor(w) or "?"), tostring(ok and h and math.floor(h) or "?"), tostring(strata or f:GetFrameStrata())))
    end
    if hidden and ns.SelfCheckSeen then ns.SelfCheckSeen("memory shown with UIParent hidden", f:GetName() or "?") end
end

-- Alt+Z while a memory is already showing: it moves under WorldFrame at
-- once, with the same size, place, strata and level, and back under
-- UIParent when the interface comes back.
function R.Restage(why)
    local c, s = R.cur, R.staged
    if not (c and not c.ended and s and s.f and s.f.IsShown and s.f:IsShown()) then return false end
    local f = s.f
    -- (a drag never carries over to the other parent)
    if R.thought and R.thought.frame == f and R.thought.EndDrag then R.thought.EndDrag("interface") end
    local strata = f.GetFrameStrata and f:GetFrameStrata() or s.strata
    local level = f.GetFrameLevel and f:GetFrameLevel()
    R.Stage(f, strata)
    if strata and f.SetFrameStrata then f:SetFrameStrata(strata) end
    if level and f.SetFrameLevel then f:SetFrameLevel(level) end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("memory moved as the interface " .. tostring(why), f:GetName() or "?") end
    return true
end
if UIParent and UIParent.HookScript then
    pcall(UIParent.HookScript, UIParent, "OnHide", function() R.Restage("hid") end)
    pcall(UIParent.HookScript, UIParent, "OnShow", function() R.Restage("came back") end)
end

-- The key: one memory now (the example book when there are none yet),
-- outside the pace and the switches, but not through a fight, a loading
-- screen, a cinematic and the rest. Counts for nothing.
function R.Call()
    R.nPreview = R.nPreview + 1
    R.previewing = true
    local m, why = ns.RecallShow("campfire", { preview = true, call = true, n = R.nPreview })
    R.previewing = false
    if not m then
        local text = why == "dry" and "Nothing is worth showing from your books just now."
            or (why and why ~= "no books" and ("A memory waits: not now (" .. tostring(why) .. ")."))
            or "There is no memory to show yet."
        if ns.SelfCheckSeen then ns.SelfCheckSeen("call a memory refused", tostring(why)) end
        if UIParent and UIParent:IsShown() and UI.SetStatus then UI.SetStatus(text, "warn")
        elseif UIErrorsFrame and UIErrorsFrame.AddMessage then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, text, 0.9, 0.8, 0.5) end
    end
    return m
end

-- One memory now, from the player's own books (the example book when there
-- are none yet), outside every rule. It says so when it is the example.
function R.Preview()
    R.nPreview = R.nPreview + 1
    R.previewing = true
    local m, why = ns.RecallShow("preview", { preview = true, n = R.nPreview })
    R.previewing = false
    -- (proof for the next logout: what the click did and where the memory stands)
    local f = R.staged and R.staged.f
    local ok, shown = pcall(function() return f and f:IsShown() end)
    local strata = f and f.GetFrameStrata and f:GetFrameStrata() or "?"
    local win = UI.frame and UI.frame.GetFrameStrata and UI.frame:GetFrameStrata() or "none"
    local line = string.format("click %d: %s%s, look %s, memory frame %s, strata %s (window %s), alpha %s",
        R.nPreview, m and "shown" or "refused", m and "" or (" (" .. tostring(why) .. ")"),
        tostring(ns.Get("recallLook")), (ok and shown) and "shown" or "not shown", tostring(strata), tostring(win),
        tostring(f and f.GetAlpha and f:GetAlpha() or "?"))
    ns.Debug("recall", "preview " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("memory preview click", line) end
    if not m and UI.SetStatus then
        UI.SetStatus(why == "dry" and "Nothing is worth showing from your books just now."
            or "There is no memory to show yet.", "warn")
    end
    return m
end

-- (the key "Call up a memory" that calls R.Call is a test build's only:
-- UI/UI_TestCommands.lua and Bindings.xml's dev-only block)

-- the fire view opens: a memory that is showing goes away at once, without
-- an answer (the player did not answer it) and it does not come back
ns.Listen("away", function(what)
    if what ~= "open" or not R.cur then return end
    local c = R.cur
    c.ended = true
    R.End(0)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("memory put away for away reading", c.preview and "preview" or "memory") end
end)
