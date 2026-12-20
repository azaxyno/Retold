local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Bringing a story in (1.0, mockup 10: one paper, one check).
--
-- UI.StoryPaste(parent, width, boxH): step 3 of the Tell it richer page
-- (UI_TellRicher.lua) and the whole of the Library's Import page below.
-- A lined box to paste into, and under it a check that reads the story at
-- once: its title, its chapters, whether a back cover came with it and
-- which adventure it goes with (by its Run ID). Problems are said in plain
-- words. A friend's share code is recognised and goes to the Gifts shelf.
-- With a recording behind it the story is held against it
-- (ns.StoryStrays, Stories/StoryTrust.lua): a telling whose numbers or
-- whole-run claims differ from what was recorded lists them and asks
-- "Keep it, marked" (ns.MarkToldFreely) or "Don't import". Nothing is saved
-- until a link is clicked; Escape and closing never save.
--
-- UI.OpenStoryImportModal(adv, st): the Library's Import page (the rolled
-- scroll by the globe, a book's Re-import without its recording): "For:
-- Link automatically (change)" over the same paste box.
-- =========================================================

-- (Build 5) THE PARCHMENT BUTTON of the sweep: cream paper, a 1-pixel
-- sepia edge, dark ink, a little darker under the pointer. No red ink,
-- no brass plate. Laid over a UI.CreateSleekButton (it becomes a framed,
-- bare button, so the skin draws no plate and no link line) or any button
-- with a .label. Made here because this is the first of the sweep's files
-- the game loads; Options, the tours and What's new call it too.
--   UI.PaperButtonLook(b) -> b        UI.paperButtons: how many are dressed
UI.PAPER_BUTTON = { fill = { 0.95, 0.90, 0.80, 0.96 }, over = { 0.86, 0.78, 0.64, 0.98 },
    edge = { 0.62, 0.52, 0.38, 1 }, ink = { 0.12, 0.08, 0.05 } }
UI.paperButtons = 0
function UI.PaperButtonLook(b)
    if not b then return b end
    local PB = UI.PAPER_BUTTON
    if not b.paperLook then
        local p = { edge = {} }
        p.fill = b:CreateTexture(nil, "BACKGROUND", nil, 3)
        p.fill:SetAllPoints()
        p.fill:SetTexture(UI.SOLID_TEX)
        for k = 1, 4 do
            local t = b:CreateTexture(nil, "BORDER", nil, 3)
            t:SetTexture(UI.SOLID_TEX)
            t:SetVertexColor(PB.edge[1], PB.edge[2], PB.edge[3], PB.edge[4])
            p.edge[k] = t
        end
        p.edge[1]:SetPoint("TOPLEFT") p.edge[1]:SetPoint("TOPRIGHT") p.edge[1]:SetHeight(1)
        p.edge[2]:SetPoint("BOTTOMLEFT") p.edge[2]:SetPoint("BOTTOMRIGHT") p.edge[2]:SetHeight(1)
        p.edge[3]:SetPoint("TOPLEFT") p.edge[3]:SetPoint("BOTTOMLEFT") p.edge[3]:SetWidth(1)
        p.edge[4]:SetPoint("TOPRIGHT") p.edge[4]:SetPoint("BOTTOMRIGHT") p.edge[4]:SetWidth(1)
        function p.Paint(over)
            local c = over and PB.over or PB.fill
            p.fill:SetVertexColor(c[1], c[2], c[3], c[4])
        end
        p.Paint(false)
        b.paperLook = p
        if b.HookScript then
            b:HookScript("OnEnter", function(self) if not self.isDisabled then self.paperLook.Paint(true) end end)
            b:HookScript("OnLeave", function(self) self.paperLook.Paint(false) end)
        end
        UI.paperButtons = UI.paperButtons + 1
        -- (proof for the logout: what the game really drew, on the first show)
        if b.HookScript then
            b:HookScript("OnShow", function(self)
                if self.paperSeen or not ns.SelfCheckNote then return end
                self.paperSeen = true
                local r, g, bl = self.label and self.label:GetTextColor()
                ns.SelfCheckNote("parchment buttons", string.format("%d dressed; %q shown %dx%d, fill %s, ink %.2f %.2f %.2f",
                    UI.paperButtons, tostring(self.GetText and self:GetText() or "?"), math.floor((self:GetWidth() or 0) + 0.5),
                    math.floor((self:GetHeight() or 0) + 0.5), tostring(self.paperLook.fill:IsShown()), r or -1, g or -1, bl or -1))
            end)
        end
    end
    -- (a sleek button: no plate, no link line, plain dark ink, every state)
    if b.ApplyNormalLook then
        b.framed = true
        if b.accentStyle ~= "line" then b.accentStyle = "plain" end
        if b.optFrame then
            for _, t in pairs(b.optFrame) do if type(t) == "table" and t.Hide then t:Hide() end end
        end
        b.ApplyNormalLook()
    end
    if b.label and b.label.SetTextColor then
        b.label:SetTextColor(PB.ink[1], PB.ink[2], PB.ink[3])
        if b.label.SetShadowColor then b.label:SetShadowColor(0, 0, 0, 0) end
    end
    return b
end

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

-- Every run you can attach a story to: the live one first, then saved ones
local function AllRuns()
    local list = {}
    local active = ns.GetActiveAdventure()
    if active then table.insert(list, active) end
    for _, adv in ipairs(ns.MyRuns()) do table.insert(list, adv) end
    return list
end
UI.AllRuns = AllRuns

local function Plain(s) return ns.StripColors(tostring(s or "")) end

UI.STRAY_SHOWN = 4   -- strays named on the page; the rest are "and N more"

-- The first lines of the story's first chapter, for the check's quote
local function FirstWords(text)
    local plain = Plain(ns.NormalizeStoryText(text)):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    local inChapter = false
    for line in (plain .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if line:match("^[Cc]hapter%s") then
            inChapter = true
        elseif inChapter and line ~= "" and not line:match("^%[") then
            if #line > 90 then line = line:sub(1, 87):gsub("%s+%S*$", "") .. "..." end
            return line
        end
    end
    return nil
end

-- =========================================================
-- The paste box and its check
-- =========================================================
function UI.StoryPaste(parent, width, boxH)
    local p = { ctx = {} }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, boxH + 66)
    p.frame = f

    local boxBg = CreateFrame("Frame", nil, f, UI.BACKDROP)
    boxBg:SetPoint("TOPLEFT", 0, 0)
    boxBg:SetPoint("TOPRIGHT", 0, 0)
    boxBg:SetHeight(boxH)
    UI.Skin(boxBg, "box")
    p.boxBg = boxBg

    -- faint ink rules under the lines a story is written on
    p.rules = {}
    function p.Rule()
        local _, size = p.box:GetFont()
        local step = math.floor((tonumber(size) or 12) + 3)
        local n = math.floor((boxH - 12) / step)
        for i = 1, math.max(n, #p.rules) do
            local r = p.rules[i]
            if not r then
                r = boxBg:CreateTexture(nil, "BORDER")
                r:SetTexture(UI.SOLID_TEX)
                r:SetVertexColor(0.36, 0.23, 0.10, 0.16)
                r:SetHeight(1)
                p.rules[i] = r
            end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 8, -(6 + i * step))
            r:SetPoint("TOPRIGHT", -26, -(6 + i * step))
            r:SetShown(i <= n)
        end
    end

    local scroll = CreateFrame("ScrollFrame", nil, boxBg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)
    local eb = CreateFrame("EditBox", nil, scroll)
    eb:SetMultiLine(true)
    eb:SetMaxLetters(0)
    UI.BoxFont(eb)
    eb:SetWidth(width - 44)
    eb:SetHeight(boxH - 12)
    eb:SetAutoFocus(false)
    scroll:SetScrollChild(eb)
    -- (Build 5) the warm ribbon bar in place of the game's grey one (the
    -- helper loads after this file: a box made at load gets it when shown)
    local function Warm()
        if p.warmBar or not UI.WarmScroll then return p.warmBar end
        p.warmBar = UI.WarmScroll(scroll, { gap = 4, step = 30 })
        return p.warmBar
    end
    p.Warm = Warm
    if not Warm() then scroll:HookScript("OnShow", Warm) end
    scroll:HookScript("OnShow", function()
        if ns.SelfCheckNote then
            local bar = scroll.ScrollBar
            ns.SelfCheckNote("import warm scroll", string.format("ribbon %s, game bar shown %s", p.warmBar and "yes" or "NO",
                tostring(bar and bar.IsShown and bar:IsShown() or false)))
        end
    end)
    p.box = eb
    -- (a click anywhere on the box puts the cursor in it)
    boxBg:EnableMouse(true)
    boxBg:SetScript("OnMouseDown", function() eb:SetFocus() end)
    -- the empty box says what to do
    p.hint = UI.Label(boxBg, "|cff8f7a60Click here and press Ctrl+V.|r")
    p.hint:SetPoint("TOPLEFT", 10, -8)

    -- the check: one line on the story, one for its first words or what is wrong
    p.head = UI.Label(f, "")
    p.head:SetPoint("TOPLEFT", boxBg, "BOTTOMLEFT", 2, -6)
    p.head:SetPoint("RIGHT", f, "RIGHT", -2, 0)
    p.head:SetWordWrap(false)
    p.line = UI.Label(f, "")
    p.line:SetPoint("TOPLEFT", p.head, "BOTTOMLEFT", 0, -4)
    p.line:SetPoint("RIGHT", f, "RIGHT", -2, 0)
    p.line:SetWordWrap(true)
    p.line:SetJustifyV("TOP")
    if p.line.SetSpacing then p.line:SetSpacing(2) end

    -- (a check a moment after the last change: a long story is read once,
    -- not on every letter typed)
    local token = 0
    eb:SetScript("OnTextChanged", function(self, userInput)
        scroll:UpdateScrollChildRect()
        p.hint:SetShown((self:GetText() or "") == "")
        if not userInput then return end
        -- 1.0: the game escapes pasted colour codes, so the box showed the
        -- story as "|cffffd100Title...|r": they are turned back into
        -- colours (only |c and |r; every other code stays plain text)
        local raw = self:GetText() or ""
        if raw:find("||[cCrR]") then
            local shown = raw:gsub("||([cC]%x%x%x%x%x%x%x%x)", "|%1"):gsub("||([rR])", "|%1")
            if shown ~= raw then
                local at = self:GetCursorPosition() or #raw
                self:SetText(shown)
                self:SetCursorPosition(math.max(0, math.min(#shown, at - (#raw - #shown))))
            end
        end
        token = token + 1
        local mine = token
        Later(0.3, function() if mine == token then p.Check() end end)
    end)
    eb:SetScript("OnEscapePressed", function() if p.onEscape then p.onEscape() end end)

    -- Reads what is pasted. r.state: "empty", "share" or "story";
    -- r.problems (plain words), r.blocked (no story to put in), r.run (the
    -- recording it goes with), r.strays and r.free (too far from it)
    function p.Read()
        local raw = eb:GetText() or ""
        local r = { raw = raw, problems = {}, strays = {} }
        if raw:match("^%s*$") then r.state = "empty" return r end
        if ns.IsShareCode and ns.IsShareCode(raw) then
            r.state = "share"
            r.share, r.why = ns.ReadShareCode(raw)
            if not r.share then
                r.blocked = true
                table.insert(r.problems, ns.SHARE_WHY[r.why] or "That share code could not be read.")
            end
            return r
        end
        r.state = "story"
        local text = ns.NormalizeStoryText(raw)
        local ok, meta = pcall(ns.ParseStoryMeta, text)
        r.meta = ok and type(meta) == "table" and meta or { chapters = {} }
        r.code = ns.ReadStoryRunCode(text)
        r.run, r.how = ns.ImportRun(raw, p.ctx.advId, p.ctx.storyId)
        r.first = FirstWords(raw)
        local chapters = #(r.meta.chapters or {})
        if not r.meta.title and chapters == 0 then
            r.blocked = true
            table.insert(r.problems, "This doesn't read like a story yet: there is no Title line and no chapters. Copy the whole answer, from its first line to its last.")
        elseif not r.meta.title then
            table.insert(r.problems, "This story has no Title line: copy the whole answer, from the first line.")
        elseif chapters == 0 then
            table.insert(r.problems, "No chapters found (\"Chapter 1: ...\"): copy the whole answer, down to its last line.")
        end
        -- a story written for another adventure than the one this page is for
        if r.code and r.run and (r.how == "picked" or r.how == "story") and ns.RunCode(r.run) ~= r.code then
            local other = ns.FindAdventureByCode(r.code)
            r.otherRun = other
            table.insert(r.problems, "Its Run ID belongs to " .. (other and ("another adventure, " .. Plain(other.title or other.zone)) or "another adventure") ..
                ". Paste the story written for this one, or put it in here anyway.")
        end
        -- held against the recording (A28)
        if r.run and not r.blocked and ns.StoryStrays then
            local okS, list, tooMany = pcall(ns.StoryStrays, raw, r.run)
            if okS and type(list) == "table" then
                r.strays = list
                r.free = tooMany and #list > 0 or false
            end
        end
        return r
    end

    local function Names(list)
        local out = {}
        for i, s in ipairs(list) do
            if i > UI.STRAY_SHOWN then break end
            -- (each fact in the same words as the book's hover)
            local t = Plain(ns.StrayWords and ns.StrayWords(s) or (type(s) == "table" and s.text or s))
            if #t > 64 then t = t:sub(1, 61) .. "..." end
            out[#out + 1] = t
        end
        local more = #list - #out
        return table.concat(out, ", ") .. (more > 0 and (" and " .. more .. " more") or "")
    end

    -- Shows the check and tells the page (p.onCheck) which links to show
    function p.Check()
        local r = p.Read()
        p.last = r
        local head, line = "", ""
        if r.state == "share" then
            if r.share then
                head = "|cff8a2a1aA friend's book:|r |cff3b2418" .. Plain(r.share.title or "a story") .. "|r"
                line = "|cff4b3424It goes on your Gifts shelf in the Library.|r"
            end
        elseif r.state == "story" then
            local m = r.meta
            local parts = {}
            local n = #(m.chapters or {})
            if n > 0 then parts[#parts + 1] = n .. (n == 1 and " chapter" or " chapters") end
            if m.back then parts[#parts + 1] = "back cover found" end
            if r.run then
                if p.ctx.page == "run" then
                    if not r.otherRun then parts[#parts + 1] = "matches this adventure" end
                elseif r.how == "story" then
                    parts[#parts + 1] = "replaces this book"
                else
                    parts[#parts + 1] = "for " .. Plain(r.run.title or r.run.zone or "its recording")
                        .. (r.how == "code" and " (by its Run ID)" or "")
                end
            elseif p.ctx.storyId then
                parts[#parts + 1] = "replaces this book"
            else
                parts[#parts + 1] = "kept as a book of its own (its recording isn't on this PC)"
            end
            local title = m.title and Plain(m.title) or "Untitled"
            if #title > 40 then title = title:sub(1, 37) .. "..." end
            head = "|cff8a2a1a" .. title .. "|r  |cff7a624a" .. table.concat(parts, ", ") .. "|r"
            if r.free then
                line = "|cffb3140f" .. ns.TOLD_FREELY_MARK .. ":|r |cff4b3424this book differs from the recording:|r |cff8a2a1a" .. Names(r.strays) ..
                    ".|r\n|cff4b3424Keep it with a red \"Told freely\" mark on the book, or don't import it.|r"
            elseif #r.problems > 0 then
                line = "|cff8a2a1a" .. r.problems[1] .. "|r"
            elseif r.first then
                line = "|cff4b3424\"" .. r.first .. "\"|r"
            end
        end
        if #r.problems > 0 and (r.state == "share" or r.blocked) then
            line = "|cff8a2a1a" .. r.problems[1] .. "|r"
        end
        p.head:SetText(head)
        p.line:SetText(line)
        if p.onCheck then p.onCheck(r) end
        return r
    end

    -- Saves what is pasted. marked: "Keep it, marked". Calls p.onDone(id,
    -- linked, how) when something was put in; false when nothing was.
    function p.Commit(marked)
        local r = p.Check()
        if r.state == "empty" or r.blocked then return false end
        if r.state == "share" then
            local d = r.share
            local function Save(mode)
                local okS, sid = ns.AddSharedStory(d, { via = "code", mode = mode })
                if okS and p.onDone then p.onDone(sid, nil, "gift") end
            end
            if ns.FindSharedStory(d.from, d.src) then
                UI.ShowPrompt("|cffffd100You already have this book.|r Replace your copy or keep both?",
                    "Replace", function() Save("replace") end, "Keep both", function() Save("both") end, "Cancel", nil)
            else
                Save()
            end
            return true
        end
        if r.free and not marked then return false end
        local ok, storyId, linked = ns.ImportStory(r.raw, p.ctx.advId, p.ctx.storyId)
        if not ok then
            p.line:SetText("|cff8a2a1aCould not put this story in the book.|r")
            return false
        end
        if r.free and marked and ns.MarkToldFreely then pcall(ns.MarkToldFreely, storyId, r.strays) end
        ns.Debug("run", string.format("story put in from the paste page (%s, %d strays%s)",
            tostring(p.ctx.page), #r.strays, r.free and ", told freely" or ""))
        ns.Notify("storyAdded", storyId)
        ns.Notify("runChanged")
        if p.onDone then p.onDone(storyId, linked, r.free and "free" or "story") end
        return true
    end

    -- "Don't import": nothing changes; the box is cleared for another paste
    function p.Clear(note)
        eb:SetText("")
        p.Check()
        if note then p.line:SetText(note) end
        eb:SetFocus()
    end

    function p.Reset(ctx)
        p.ctx = ctx or {}
        token = token + 1
        eb:SetText("")
        p.hint:Show()
        p.Rule()
        p.Check()
    end
    return p
end

-- The links under a paste box: what a click does follows the check
-- (Put it in the book / Put it on the Gifts shelf / Keep it, marked and
-- Don't import). Returns the two links; page.p is the paste box.
-- (1.4, package 3E) words.put: the plain story's link in other words (the
-- Options place says "Make it the book"); a gift and a marked keep stay as
-- they are.
function UI.StoryPasteLinks(parent, p, words)
    local A = UI.adventures
    local PUT = (type(words) == "table" and words.put) or "Put it in the book"
    local put = UI.PaperButtonLook(UI.CreateSleekButton(parent, 120, 18, PUT, "plain"))
    local no = A.Link(parent, "Don't import", nil)
    put:SetScript("OnClick", function() p.Commit(p.last and p.last.free) end)
    no:SetScript("OnClick", function()
        p.Clear("|cff4b3424Nothing changed. Ask your own storyteller to keep to the log, then paste its story again.|r")
    end)
    local function Label(b, text)
        b:SetText(text)
        b:SetWidth(UI.ButtonWidth(b))
    end
    local base = p.onCheck
    p.onCheck = function(r)
        if r.state == "share" then
            Label(put, "Put it on the Gifts shelf")
        elseif r.free then
            Label(put, "Keep it, marked")
        else
            Label(put, PUT)
        end
        if r.state == "empty" or r.blocked then put:Disable() else put:Enable() end
        no:SetShown(r.free and true or false)
        if base then base(r) end
    end
    put.tipTitle = "|cffffd100" .. PUT .. "|r"
    put.tipText = "The story you pasted becomes the book. The book as it is now is kept until you click this."
    return put, no
end

-- =========================================================
-- The Library's Import page: no run to start from
-- =========================================================
local imp = {}
UI.storyImport = imp   -- (the tests reach its parts)
do
    local BIND = UI.BIND_LOOK
    local f = CreateFrame("Frame", "RetoldStoryImportFrame", UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "story import")
    f:SetSize(560, 440)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    f:Hide()
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldStoryImportFrame") end
    local ribbon = UI.BindInLeather(f, "window")
    if ribbon then ribbon:SetTitle("Import a story") end
    imp.frame = f
    local B = BIND and BIND.border or 10
    local TOP = B + (BIND and BIND.hang or 20) + 8
    local L, W = B + 22, 560 - 2 * (B + 22)

    local closeX = UI.CloseButton(f)
    closeX:SetPoint("TOPRIGHT", -(B + 6), -(B + 6))
    closeX:SetScript("OnClick", function() f:Hide() end)

    imp.title = UI.Label(f, "")
    imp.title:SetPoint("TOPLEFT", L, -TOP)
    imp.title:SetWidth(W)
    imp.title:SetJustifyH("CENTER")
    imp.title:SetWordWrap(true)
    imp.title:SetText("|cff7a624aPaste a story from your own storyteller, or a friend's share code.|r")

    -- For: Link automatically (change)
    imp.forLabel = UI.Label(f, UI.HeadText("For:"), "label")
    imp.forLabel:SetPoint("TOPLEFT", L, -(TOP + 30))
    imp.runLabel = UI.Label(f, "")
    imp.runLabel:SetPoint("LEFT", imp.forLabel, "RIGHT", 6, 0)
    imp.runLabel:SetWordWrap(false)
    imp.change = UI.adventures.Link(f, "change", function(self) imp.OpenRunMenu(self) end)
    imp.change:SetPoint("LEFT", imp.runLabel, "RIGHT", 6, 0)

    local p = UI.StoryPaste(f, W, 214)
    p.frame:SetPoint("TOPLEFT", L, -(TOP + 54))
    p.onEscape = function() f:Hide() end
    imp.p = p
    imp.editBox = p.box

    imp.put, imp.no = UI.StoryPasteLinks(f, p)
    imp.put:SetPoint("BOTTOMLEFT", L, B + 16)
    imp.no:SetPoint("LEFT", imp.put, "RIGHT", 16, 0)
    local quiet = UI.Label(f, "|cff8f7a60Escape closes, nothing changes|r")
    quiet:SetPoint("BOTTOMRIGHT", -(B + 22), B + 18)

    p.onDone = function(id, linked, how)
        f:Hide()
        imp.Done(id, linked, how)
    end
end

-- A story put in: its book opens and the status line says where it went
-- (the Import page and the place on the open book, UI_ImportPlace.lua)
function imp.Done(id, linked, how)
    UI.OpenStoryBook(id)
    if how == "gift" then
        UI.SetStatus("The book is on your Gifts shelf.", "good")
    elseif linked then
        UI.SetStatus("Story saved to the Story Book, linked to " .. Plain(linked.title or "its recording") .. ".", "good")
    else
        UI.SetStatus("Story saved to the Story Book (no linked recording).", "good")
    end
end

-- "For:" says where the story goes; (change) picks a run, or Link automatically
function imp.ShowFor()
    local f = imp.frame
    local st = f.targetStoryId and ns.FindStory(f.targetStoryId)
    if st then
        imp.runLabel:SetText("|cff3b2418" .. Plain(ns.GetBookInfo(st).name or st.title or "this book") .. "|r |cff7a624a(this book is replaced)|r")
        imp.change:Hide()
    else
        local adv = f.targetAdvId and ns.FindAdventure(f.targetAdvId)
        if adv then
            imp.runLabel:SetText("|cff3b2418" .. Plain(adv.title or adv.zone or "Adventure") .. "|r |cff7a624a" .. tostring(adv.startDate or "") .. "|r")
        else
            imp.runLabel:SetText("|cff3b2418Link automatically|r")
        end
        imp.change:Show()
    end
    imp.p.ctx = { page = "library", advId = f.targetAdvId, storyId = f.targetStoryId }
end

imp.MENU_RUNS = 12   -- runs offered under (change), newest first
function imp.OpenRunMenu(anchor)
    local items = { { text = "Link automatically (by the story's Run ID)", fn = function()
        imp.frame.targetAdvId = nil; imp.ShowFor(); imp.p.Check()
    end } }
    for i, adv in ipairs(AllRuns()) do
        if i > imp.MENU_RUNS then break end
        local id = adv.id
        local has = ns.RunHasStory(adv) and " (has a book)" or ""
        items[#items + 1] = { text = Plain(adv.title or adv.zone or "Adventure") .. ", " .. tostring(adv.startDate or ""):sub(1, 10) .. has,
            fn = function() imp.frame.targetAdvId = id; imp.ShowFor(); imp.p.Check() end }
    end
    UI.OpenMenu(anchor, items, { width = 400 })
    if UI.menu and UI.menu.Raise then UI.menu:Raise() end
end

-- adv: the run to import for (nil = link automatically); st: a story to replace
local function OpenStoryImportModal(adv, st)
    local f = imp.frame
    f.targetStoryId = st and st.id or nil
    if st and not adv then adv = ns.StoryRun(st) end
    f.targetAdvId = adv and adv.id or nil
    imp.ShowFor()
    imp.p.Reset(imp.p.ctx)
    f:Show()
    imp.p.Rule()
    imp.p.box:SetFocus()
end
UI.OpenStoryImportModal = OpenStoryImportModal


-- =========================================================
-- 0.8.2: a book a friend sent is on your shelf: a note says so, with
-- Open it (the chat line is printed as before)
-- =========================================================
ns.Listen("shareReceived", function(id)
    local st = id and ns.FindStory(id)
    if not st then return end
    ns.Tell({ kind = "storyArrived", secs = 12,
        say = "|cffeceff1" .. ns.StripColors(tostring(st.title or "A story")) .. "|r is on your Gifts shelf.",
        buttons = {
            -- (Round B1, audit A20) the Short Tale first, the Full Book when
            -- the gift has no tale: the one door every "open this book" asks
            { label = "Open it", fn = function() ns.Notify("openBook", id) end },
        } })
end)
