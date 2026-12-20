local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The small boxes (0.8.0: split out of UI_Shell.lua): the toast, the
-- prompt, the copy box and the one-line question.
-- =========================================================

-- =========================================================
-- Bound in leather (0.8.1): the copy box and the one-line question are
-- bound like the leaves (UI_Room.lua): the page lies in dark leather with
-- a brass corner at each corner, and the box's name is on the red ribbon
-- above it. The pictures and sizes are the theme's (T.leaf, T.leaf.frame).
-- Returns the ribbon; ribbon:SetTitle(text) writes the name (colour codes
-- are dropped, and a long name is set smaller so it fits).
-- =========================================================
local BIND = {
    border = 10,       -- leather px around the page (a leaf has 12)
    corner = 30,       -- brass corner px
    hang = 20,         -- how far the ribbon hangs over the page's top
    ribbonMin = 190, ribbonMax = 320, minTitle = 11,
}
UI.BIND_LOOK = BIND

function UI.BindInLeather(f, kind)
    local T = UI.ROOM_THEME
    local L = T and T.leaf
    local FR = L and L.frame
    if not FR then UI.Skin(f, kind); return nil end
    local B = BIND.border
    UI.Skin(f, kind, { bg = { 0, 0, 0, 0 }, edge = { 0, 0, 0, 0 } })
    local leather = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    leather:SetAllPoints(f)
    leather:SetTexture(FR.leather)
    local paper = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    paper:SetTexture(L.paper)
    paper:SetVertexColor(L.tint[1], L.tint[2], L.tint[3])
    paper:SetPoint("TOPLEFT", B, -B)
    paper:SetPoint("BOTTOMRIGHT", -B, B)
    local pe = FR.pageEdge
    local edges = {
        { "TOPLEFT", B - 1, -(B - 1), "TOPRIGHT", -(B - 1), -(B - 1), "h" },
        { "BOTTOMLEFT", B - 1, B - 1, "BOTTOMRIGHT", -(B - 1), B - 1, "h" },
        { "TOPLEFT", B - 1, -(B - 1), "BOTTOMLEFT", B - 1, B - 1, "w" },
        { "TOPRIGHT", -(B - 1), -(B - 1), "BOTTOMRIGHT", -(B - 1), B - 1, "w" },
    }
    for _, e in ipairs(edges) do
        local t = f:CreateTexture(nil, "BACKGROUND", nil, 2)
        t:SetTexture(UI.SOLID_TEX)
        t:SetVertexColor(pe[1], pe[2], pe[3], pe[4])
        t:SetPoint(e[1], e[2], e[3])
        t:SetPoint(e[4], e[5], e[6])
        if e[7] == "h" then t:SetHeight(1) else t:SetWidth(1) end
    end
    for _, c in ipairs({ { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }) do
        local t = f:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture(FR.corner)
        t:SetSize(BIND.corner, BIND.corner)
        t:SetPoint(c[1], 0, 0)
        t:SetTexCoord(c[2], c[3], c[4], c[5])
    end
    -- the ribbon: light words on red, kept out of the ink, no mouse
    local ribbon = CreateFrame("Frame", nil, f)
    ribbon.rpcNoInk = true
    ribbon:SetFrameLevel(f:GetFrameLevel() + 20)
    local tex = ribbon:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(ribbon)
    tex:SetTexture(FR.ribbon)
    local title = UI.BookText(ribbon, "OVERLAY", "label", 16)
    title:SetTextColor(FR.titleInk[1], FR.titleInk[2], FR.titleInk[3])
    title:SetShadowColor(0.10, 0.02, 0.01, 0.9)
    title:SetShadowOffset(1, -1)
    title:SetJustifyH("CENTER")
    title:SetWordWrap(false)
    ribbon.title = title
    local function Font(size)
        if UI.BookFont then UI.BookFont(title, "title", size) else pcall(title.SetFont, title, UI.GOLD_FONT, size, "") end
    end
    function ribbon:SetTitle(text)
        text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local tx = FR.text
        local share = tx[3] - tx[1]
        local size = FR.titleSize
        Font(size)
        title:SetText(text)
        local maxW = math.min(BIND.ribbonMax, math.max(BIND.ribbonMin, (f:GetWidth() or 400) - 2 * BIND.corner))
        local need = (title:GetStringWidth() or 0) / share + 8
        while need > maxW and size > BIND.minTitle do
            size = size - 1
            Font(size)
            need = (title:GetStringWidth() or 0) / share + 8
        end
        local rw = math.floor(math.max(BIND.ribbonMin, math.min(maxW, need)) + 0.5)
        local rh = math.floor(rw / FR.aspect + 0.5)
        self:SetSize(rw, rh)
        self:ClearAllPoints()
        self:SetPoint("BOTTOM", f, "TOP", 0, -BIND.hang)
        title:ClearAllPoints()
        title:SetPoint("TOPLEFT", self, "TOPLEFT", tx[1] * rw, -tx[2] * rh)
        title:SetPoint("BOTTOMRIGHT", self, "TOPLEFT", tx[3] * rw, -tx[4] * rh)
        self.note = string.format("ribbon %dx%d, title %d pt", rw, rh, size)
        -- (1.4.0) PROOF: the page's tone is the window's, the title in the book's face
        if ns.SelfCheckSeen then
            local face = select(1, title:GetFont())
            face = tostring(face or "none"):match("([^\\/]+)$") or tostring(face)
            ns.SelfCheckSeen("dialog look", string.format("page %.2f/%.2f/%.2f, border %d px, ribbon title %s %d pt",
                L.tint[1], L.tint[2], L.tint[3], B, face, size))
        end
    end
    f.rpcBound = true
    return ribbon
end

-- =========================================================
-- Toast banner (shown even when the window is closed)
-- =========================================================
do
    local toast = CreateFrame("Frame", "RetoldToastFrame", UIParent, UI.BACKDROP)
    UI.toastFrame = toast
    ns.WatchFrame(toast, "toast")
    toast:SetSize(330, 30)
    toast:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 140)
    toast:SetFrameStrata("FULLSCREEN_DIALOG")
    toast:Hide()
    UI.Skin(toast, "toast")

    local toastText = UI.BookText(toast, "OVERLAY", "body", 12)
    toastText:SetPoint("CENTER", 0, 0)

    toast:SetScript("OnUpdate", function(self, elapsed)
        if self.hideIn then
            self.hideIn = self.hideIn - elapsed
            if self.hideIn <= 0 then
                self.hideIn = nil
                self:Hide()
            end
        end
    end)

    function UI.ShowToast(msg, duration, borderR, borderG, borderB)
        toastText:SetText(msg or "")
        toast:SetWidth(math.max(330, (toastText:GetStringWidth() or 300) + 30))
        toast:SetBackdropBorderColor(borderR or 0.36, borderG or 0.72, borderB or 0.36, 0.92)
        toast.hideIn = duration or 2.0
        toast:Show()
    end
end

-- =========================================================
-- Run notice (0.8.0): a small gold-framed line just above the chat
-- that says a recording switched to a dungeon run (or went on after
-- you left it), fading out after a few seconds. Never clickable.
-- =========================================================
do
    local n = CreateFrame("Frame", "RetoldRunNotice", UIParent, UI.BACKDROP)
    -- 1.0.1: the toast and this banner follow Options > Notifications > Note size
    function UI.ScaleScreenNotes(scale)
        UI.screenNoteScale = scale or 1
        n:SetScale(scale or 1)
        if UI.toastFrame then UI.toastFrame:SetScale(scale or 1) end
    end
    ns.WatchFrame(n, "run notice")
    n:SetSize(300, 44)
    n:SetFrameStrata("HIGH")
    n:EnableMouse(false)
    n:Hide()
    UI.Skin(n, "notice")

    local quill = n:CreateTexture(nil, "ARTWORK")
    quill:SetSize(30, 30)
    quill:SetPoint("LEFT", 8, 0)
    quill:SetTexture(UI.ART .. "quill.png")

    local title = n:CreateFontString(nil, "OVERLAY")
    title:SetPoint("TOPLEFT", quill, "TOPRIGHT", 8, 1)
    UI.BookFont(title, "label", 15)
    title:SetTextColor(1, 0.82, 0.25)
    local sub = UI.BookText(n, "OVERLAY", "body", 12)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)

    local fade
    if n.CreateAnimationGroup then
        pcall(function()
            fade = n:CreateAnimationGroup()
            local a = fade:CreateAnimation("Alpha")
            a:SetFromAlpha(1)
            a:SetToAlpha(0)
            a:SetDuration(0.8)
            a:SetStartDelay(4)
            fade:SetScript("OnFinished", function() n:Hide() end)
            ns.WatchAnim(fade, "run notice fade")
        end)
    end

    -- Cleanly above the chat frame and its tabs, else bottom left
    if UI.AboveChat then UI.AboveChat.Add(n, 3) end
    local function Place()
        if UI.AboveChat then
            UI.AboveChat.Layout()
            return
        end
        n:ClearAllPoints()
        local chat = DEFAULT_CHAT_FRAME
        local ok = chat and chat.IsShown and chat:IsShown()
            and pcall(n.SetPoint, n, "BOTTOMLEFT", chat, "TOPLEFT", 0, 64)
        if not ok then n:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 32, 300) end
    end

    function UI.ShowRunNotice(head, line)
        title:SetText(head or "")
        sub:SetText(line or "")
        local w = math.max(title:GetStringWidth() or 200, sub:GetStringWidth() or 0)
        n:SetWidth(math.min(460, w + 62))
        Place()
        if fade then fade:Stop() end
        n:SetAlpha(1)
        n:Show()
        if fade then
            fade:Play()
        elseif C_Timer and C_Timer.After then
            C_Timer.After(5, function() n:Hide() end)
        end
    end

    -- 0.8.3: a note says it (Core/Messenger.lua); the banner is its plain way
    ns.Listen("runSwitched", function(run, how)
        local name = (run and (run.instanceName or run.title)) or "the dungeon"
        local head, line, say
        if how == "left" then
            head, line = "Still recording", "|cffd7c4a3Left " .. name .. ". End the run in the Journal when the story is done.|r"
            say = "Still writing! You left |cffeceff1" .. name .. "|r. End the run in the Journal when the story is done."
        else
            head, line = "Recording switched to dungeon run", "|cffd7c4a3" .. name .. ": the road here is its opening.|r"
            say = "This is now the story of |cffeceff1" .. name .. "|r. The road here is its opening."
        end
        ns.Tell({ kind = "runNotice", say = say, secs = 6, fallback = function() UI.ShowRunNotice(head, line) end })
    end)
end

-- =========================================================
-- Prompt (0.4.0): a small question box with up to four buttons, for the
-- confirmations the player starts (delete, end, replace). Never protected.
-- 0.8.3: the last button is always the safe one (Keep, Cancel, Close), and
-- Escape presses it: Escape never means yes.
-- =========================================================
do
    local p = CreateFrame("Frame", "RetoldPromptFrame", UIParent, UI.BACKDROP)
    ns.WatchFrame(p, "prompt")
    p:SetSize(380, 112)
    p:SetPoint("TOP", UIParent, "TOP", 0, -170)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    UI.Movable(p)
    p:Hide()
    UI.Skin(p, "prompt")

    local text = UI.BookText(p, "OVERLAY", "body", 12)
    p.text = text
    text:SetPoint("TOPLEFT", 14, -14)
    text:SetPoint("TOPRIGHT", -14, -14)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    text:SetSpacing(3)

    -- 0.8.0: a question asked while another is open waits its turn
    -- ("Write this story now?" and then "Start recording this run?")
    local waiting = {}
    local btns = {}
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldPromptFrame") end
    local function NextOne()
        if p:IsShown() then return end
        local nextOne = table.remove(waiting, 1)
        if nextOne then UI.ShowPrompt(unpack(nextOne, 1, nextOne.n)) end
    end
    for i = 1, 4 do
        local b = UI.CreateSleekButton(p, 110, 24, "", i == 1 and "gold" or nil)
        if i == 1 then b:SetPoint("BOTTOMLEFT", 14, 12) else b:SetPoint("LEFT", btns[i - 1], "RIGHT", 6, 0) end
        b:SetScript("OnClick", function(self)
            p.answering = true
            p:Hide()
            p.answering = nil
            if self.fn then pcall(self.fn) end
            -- (a button that opened another box keeps the waiting ones
            -- waiting: they come after that box)
            NextOne()
        end)
        btns[i] = b
    end
    p.btns = btns   -- (the tests press them)
    -- Escape (or anything else that closes it): its last, safe button
    p:SetScript("OnHide", function()
        if p.answering then return end
        local last
        for i = 4, 1, -1 do if btns[i]:IsShown() then last = btns[i] break end end
        ns.Debug("ui", "prompt closed: " .. tostring(last and last:GetText() or "no button"))
        if last and last.fn then pcall(last.fn) end
        NextOne()
    end)

    -- UI.ShowPrompt(text, label1, fn1, label2, fn2, label3, fn3, label4, fn4)
    function UI.ShowPrompt(msg, ...)
        if p:IsShown() then
            if #waiting < 4 then table.insert(waiting, { n = select("#", ...) + 1, msg, ... }) end
            return
        end
        text:SetText(msg or "")
        local args = { ... }
        for i = 1, 4 do
            local label, fn = args[i * 2 - 1], args[i * 2]
            if label then
                btns[i]:SetText(label)
                btns[i]:SetWidth(math.max(90, (btns[i].label:GetStringWidth() or 60) + 24))
                btns[i].fn = fn
                btns[i]:Show()
            else
                btns[i]:Hide()
            end
        end
        -- (four buttons may need a wider box)
        local need = 28
        for i = 1, 4 do if btns[i]:IsShown() then need = need + (btns[i]:GetWidth() or 90) + 6 end end
        p:SetWidth(math.max(380, need))
        p:SetHeight(math.max(96, (text:GetStringHeight() or 30) + 60))
        p:Show()
        local seen = {}
        for i = 1, 4 do if btns[i]:IsShown() then seen[#seen + 1] = tostring(btns[i].label and btns[i].label:GetText() or "?") end end
        p.lastButtons = seen
        ns.Debug("ui", "prompt shown, buttons: " .. table.concat(seen, ", "))
        ns.SelfCheckSeen("buttons on question", table.concat(seen, "+"))
    end
    UI.promptFrame = p
    -- the labels of the buttons the open question shows (the self-check and the tests read it)
    function UI.PromptButtons() return p:IsShown() and p.lastButtons or {} end
    -- Presses button i of the open question (the smoke test answers with it)
    function UI.AnswerPrompt(i)
        local b = btns[i]
        if not (p:IsShown() and b and b:IsShown()) then return false end
        p.answering = true
        p:Hide()
        p.answering = nil
        if b.fn then pcall(b.fn) end
        return true
    end
    -- 0.6.1: the recorder asks its questions through ns.Notify("prompt", ...)
    ns.Listen("prompt", UI.ShowPrompt)
end

-- =========================================================
-- Copy box (0.4.0): a read-only text box with Select All, for sharing a
-- story as plain text and for the /rp debug report
-- =========================================================
do
    local f = CreateFrame("Frame", "RetoldCopyBoxFrame", UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "copy box")
    f:SetSize(580, 420)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    UI.Movable(f)
    f:Hide()
    -- 0.8.1: bound in leather, its name on the ribbon
    local ribbon = UI.BindInLeather(f, "window")
    local B = BIND.border
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldCopyBoxFrame") end

    local sub = UI.Label(f, "")
    sub:SetPoint("TOPLEFT", B + 12, -(B + BIND.hang + 6))
    sub:SetPoint("RIGHT", -(B + 36), 0)

    local closeX = UI.CloseButton(f)
    closeX:SetPoint("TOPRIGHT", -(B + 6), -(B + 6))
    closeX:SetScript("OnClick", function() f:Hide() end)

    local boxBg = CreateFrame("Frame", nil, f, UI.BACKDROP)
    boxBg:SetPoint("TOPLEFT", B + 10, -(B + BIND.hang + 26))
    boxBg:SetPoint("BOTTOMRIGHT", -(B + 10), B + 40)
    UI.ApplyPanelLook(boxBg)

    local scroll = CreateFrame("ScrollFrame", "RetoldCopyBoxScroll", boxBg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    UI.WarmScrollLater(scroll, { gap = 4, step = 40, name = "copy box" })
    local eb = CreateFrame("EditBox", "RetoldCopyBoxEditBox", scroll)
    eb:SetMultiLine(true)
    eb:SetMaxLetters(0)
    UI.BoxFont(eb)
    eb:SetWidth(490)
    eb:SetHeight(300)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    -- Read-only: typing puts the text back
    eb:SetScript("OnTextChanged", function(self, userInput)
        if userInput and f.text then self:SetText(f.text); self:HighlightText() end
        scroll:UpdateScrollChildRect()
    end)
    scroll:SetScrollChild(eb)
    -- 0.5.1: a quick-copy box closes itself once Ctrl+C has copied
    eb:SetScript("OnKeyDown", function(self, key)
        if f.autoClose and key == "C" and IsControlKeyDown() then
            self:HighlightText()
            ns.Debug("copy", "copy box Ctrl+C: len " .. #(self:GetText() or ""))
            UI.ShowToast("|cffffd100Copied|r |cff5cb85cto clipboard!|r", 1.8, 0.36, 0.72, 0.36)
            f.autoClose = false
            if C_Timer and C_Timer.After then C_Timer.After(0.25, function() f:Hide() end) else f:Hide() end
        end
    end)

    local selBtn = UI.CreateSleekButton(f, 110, 24, "Select All", "gold")
    selBtn:SetPoint("BOTTOMLEFT", B + 10, B + 8)
    selBtn:SetScript("OnClick", function()
        eb:SetFocus()
        eb:HighlightText()
    end)
    local hint = UI.Label(f, "|cff9aa5b4Then press Ctrl+C to copy.|r")
    hint:SetPoint("LEFT", selBtn, "RIGHT", 8, 0)
    local closeBtn = UI.CreateSleekButton(f, 80, 24, "Close", "danger")
    closeBtn:SetPoint("BOTTOMRIGHT", -(B + 10), B + 8)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    function UI.ShowCopyBox(titleText, subText, body, autoClose)
        f.text = body or ""
        f.autoClose = autoClose and true or false
        sub:SetText(subText or "")
        eb:SetText(f.text)
        f:Show()
        if ribbon then
            ribbon:SetTitle(titleText or "Retold")
            ns.Debug("copy", "copy box shown (bound in leather, " .. tostring(ribbon.note) .. ")")
        end
        eb:SetFocus()
        eb:HighlightText()
        eb:SetCursorPosition(0)
        eb:HighlightText()
    end
end

-- =========================================================
-- One-line question (0.6.3): a small box with one text line, used for
-- a story note (/rp note) and the Ctrl+C instruction for the AI.
-- UI.AskLine{ title, sub, placeholder, okText, onAccept(text), onEscape() }
-- Enter accepts (an empty line too); Esc calls onEscape, or just closes.
-- 0.6.4: the box lays out top-down from its help text (a two-line help
-- text no longer runs under the input), and UI.AskLineCopy(title, text)
-- turns the same small box into a copy step: the text is selected in a
-- compact box, Ctrl+C copies it and the box closes by itself.
-- =========================================================
do
    local f = CreateFrame("Frame", "RetoldAskLineFrame", UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "one-line question")
    -- Escape closes it even when the line has lost the keyboard (it then
    -- only closes: nothing is taken as an answer)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldAskLineFrame") end
    f:SetSize(460, 112)
    f:SetPoint("TOP", UIParent, "TOP", 0, -200)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    UI.Movable(f)
    f:Hide()
    -- 0.8.1: bound in leather, its name on the ribbon
    local ribbon = UI.BindInLeather(f, "prompt")
    local B = BIND.border
    local TOP = B + BIND.hang + 6
    local function SetTitle(text)
        if ribbon then
            ribbon:SetTitle(text)
            ns.Debug("copy", "one-line box shown (bound in leather, " .. tostring(ribbon.note) .. ")")
        end
    end

    local sub = UI.Label(f, "")
    sub:SetPoint("TOPLEFT", B + 12, -TOP)
    sub:SetPoint("RIGHT", -(B + 32), 0)
    sub:SetWordWrap(true)
    local closeX = UI.CloseButton(f)
    closeX:SetPoint("TOPRIGHT", -(B + 6), -(B + 6))

    local eb = CreateFrame("EditBox", "RetoldAskLineBox", f, "InputBoxTemplate")
    eb:SetHeight(22)
    eb:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 6, -8)
    eb:SetPoint("RIGHT", f, "RIGHT", -(B + 14), 0)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(240)
    local hint = UI.BookText(eb, "OVERLAY", "body", 12) hint:SetTextColor(0.45, 0.40, 0.34)
    hint:SetPoint("LEFT", 2, 0)

    local okBtn = UI.CreateSleekButton(f, 90, 22, "OK", "gold")
    okBtn:SetPoint("BOTTOMLEFT", B + 10, B + 6)
    local keys = UI.Label(f, "")
    keys:SetPoint("LEFT", okBtn, "RIGHT", 8, 0)

    -- The copy step: a compact read-only box with the text selected
    local copyBg = CreateFrame("Frame", nil, f, UI.BACKDROP)
    copyBg:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -8)
    copyBg:SetPoint("RIGHT", f, "RIGHT", -(B + 12), 0)
    copyBg:SetHeight(64)
    UI.ApplyPanelLook(copyBg)
    copyBg:Hide()
    local copyScroll = CreateFrame("ScrollFrame", "RetoldAskLineCopyScroll", copyBg, "UIPanelScrollFrameTemplate")
    copyScroll:SetPoint("TOPLEFT", 6, -6)
    copyScroll:SetPoint("BOTTOMRIGHT", -26, 6)
    UI.WarmScrollLater(copyScroll, { gap = 4, step = 40, name = "ask line" })
    local copyEb = CreateFrame("EditBox", "RetoldAskLineCopyBox", copyScroll)
    copyEb:SetMultiLine(true)
    copyEb:SetMaxLetters(0)
    if copyEb.SetMaxBytes then pcall(copyEb.SetMaxBytes, copyEb, 0) end
    UI.BoxFont(copyEb, true)
    copyEb:SetWidth(380)
    copyEb:SetHeight(200)
    copyEb:SetAutoFocus(false)
    copyScroll:SetScrollChild(copyEb)

    local opts
    local copyText
    local function Close() f:Hide() end
    local function Accept()
        local o = opts
        local text = ((eb:GetText() or ""):gsub("||", "|")):match("^%s*(.-)%s*$")
        f:Hide()
        if o and o.onAccept then pcall(o.onAccept, text) end
    end
    local function Escape()
        local o = opts
        f:Hide()
        if o and o.onEscape then pcall(o.onEscape) end
    end
    copyEb:SetScript("OnEscapePressed", Close)
    copyEb:SetScript("OnTextChanged", function(self, userInput)
        -- read-only: typing puts the text back
        if userInput and copyText then self:SetText(copyText); self:HighlightText() end
        copyScroll:UpdateScrollChildRect()
    end)
    -- 0.6.5: set when Ctrl in the instruction line switched to the copy
    -- step; any other key than C then goes back to the line (Ctrl+V,
    -- Ctrl+A ... keep working there)
    local backTo
    copyEb:SetScript("OnKeyDown", function(self, key)
        if backTo and key ~= "C" and key ~= "LCTRL" and key ~= "RCTRL" then
            local b = backTo
            backTo = nil
            UI.AskLine(b.opts)
            eb:SetText(b.text)
            eb:SetCursorPosition(#b.text)
            return
        end
        if key == "C" and IsControlKeyDown() and copyText then
            backTo = nil
            self:HighlightText()
            ns.Debug("copy", "instruction popup Ctrl+C: len " .. #(self:GetText() or ""))
            UI.ShowToast("|cffffd100Copied|r |cff5cb85cto clipboard!|r", 1.8, 0.36, 0.72, 0.36)
            copyText = nil
            if C_Timer and C_Timer.After then C_Timer.After(0.25, Close) else Close() end
        end
    end)
    copyEb:SetScript("OnMouseUp", function(self) self:HighlightText() end)

    -- Height from the help text down: title, help, box, buttons
    local function FitHeight(boxH)
        f:SetHeight(TOP + math.ceil(sub:GetStringHeight() or 14) + 8 + boxH + 10 + 22 + B + 6)
    end
    eb:SetScript("OnEnterPressed", Accept)
    -- 0.6.5: Ctrl in the instruction line selects the whole copy
    -- right away (instruction included), so the C of Ctrl+C copies it: one
    -- Ctrl+C, no Enter and no second press. An addon can't write to the
    -- clipboard; the game copies the selected text itself.
    eb:SetScript("OnKeyDown", function(self, key)
        if (key ~= "LCTRL" and key ~= "RCTRL") or not (opts and opts.ctrlCopy) then return end
        local text = ((self:GetText() or ""):gsub("||", "|")):match("^%s*(.-)%s*$")
        local ok, body, head = pcall(opts.ctrlCopy, text)
        if not ok or type(body) ~= "string" then return end
        local keep = { opts = opts, text = self:GetText() or "" }
        UI.AskLineCopy(head, body)
        backTo = keep
    end)
    eb:SetScript("OnEscapePressed", Escape)
    eb:SetScript("OnTextChanged", function(self)
        if (self:GetText() or "") == "" then hint:Show() else hint:Hide() end
    end)
    -- 0.8.0: opts.complete(typed) gives a whole name; the rest is filled in
    -- and selected, so typing on replaces it and Enter takes it
    eb:SetScript("OnChar", function(self)
        if not opts.complete then return end
        local typed = self:GetText() or ""
        local ok, full = pcall(opts.complete, typed)
        if not ok or type(full) ~= "string" or #full <= #typed or full:sub(1, #typed):lower() ~= typed:lower() then return end
        self:SetText(typed .. full:sub(#typed + 1))
        self:HighlightText(#typed, #full)
        self:SetCursorPosition(#typed)
    end)
    okBtn:SetScript("OnClick", function()
        if copyBg:IsShown() then
            copyEb:SetFocus()
            copyEb:HighlightText()
        else
            Accept()
        end
    end)
    closeX:SetScript("OnClick", Close)
    f:SetScript("OnHide", function()
        eb:ClearFocus()
        copyEb:ClearFocus()
        copyText = nil
    end)

    function UI.AskLine(o)
        opts = o or {}
        backTo = nil
        SetTitle(opts.title or "Retold")
        sub:SetText("|cffb0bac5" .. (opts.sub or "") .. "|r")
        hint:SetText(opts.placeholder or "")
        okBtn:SetText(opts.okText or "OK")
        okBtn:SetWidth(UI.ButtonWidth(okBtn))
        keys:SetText("|cff8f9ba8" .. (opts.keys or "Enter: OK   Esc: cancel") .. "|r")
        eb:SetText("")
        hint:Show()
        copyBg:Hide()
        eb:Show()
        copyText = nil
        f:Show()
        FitHeight(22)
        eb:SetFocus()
    end

    -- 1.1.0: an optional side choice, UI.AskLineCopy(title, text, { line, label, fn }):
    -- one short line under the instruction and one button at the bottom right
    local extraBtn = UI.CreateSleekButton(f, 110, 22, "", "tool")
    extraBtn:SetPoint("BOTTOMRIGHT", -(B + 10), B + 6)
    extraBtn:Hide()
    extraBtn:SetScript("OnClick", function()
        local fn = extraBtn.fn
        f:Hide()
        if fn then pcall(fn) end
    end)
    function UI.AskLineCopy(titleText, body, extra)
        opts = {}
        backTo = nil
        copyText = body or ""
        SetTitle(titleText or "Retold")
        local line = ""
        if type(extra) == "table" and extra.label then
            line = "\n|cffb0bac5" .. tostring(extra.line or "") .. "|r"
            extraBtn.fn = extra.fn
            extraBtn:SetText(extra.label)
            extraBtn:SetWidth(UI.ButtonWidth(extraBtn))
            extraBtn:Show()
        else
            extraBtn.fn = nil
            extraBtn:Hide()
        end
        sub:SetText("|cffb0bac5Selected. Press |cffffd100Ctrl+C|cffb0bac5 to copy, and this closes by itself.|r" .. line)
        okBtn:SetText("Select all")
        okBtn:SetWidth(UI.ButtonWidth(okBtn))
        keys:SetText("|cff8f9ba8Ctrl+C: copy   Esc: close|r")
        eb:ClearFocus()
        eb:Hide()
        copyBg:Show()
        copyEb:SetWidth(math.max(200, (copyScroll:GetWidth() or 380)))
        copyEb:SetText(copyText)
        f:Show()
        FitHeight(64)
        copyEb:SetFocus()
        copyEb:SetCursorPosition(0)
        copyEb:HighlightText()
        local seen = { tostring(okBtn:GetText() or "") }
        if extraBtn:IsShown() then seen[#seen + 1] = tostring(extraBtn:GetText() or "") end
        f.lastButtons = seen
        ns.Debug("ui", "copy-line box shown, buttons: " .. table.concat(seen, ", "))
        ns.SelfCheckSeen("buttons on copy-line box", table.concat(seen, "+"))
    end
    function UI.AskLineButtons() return f:IsShown() and f.lastButtons or {} end
    UI.askLine = f
end
