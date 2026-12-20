local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Options' controls (1.1.1, options overhaul): one look on every tab.
--   a true/false setting  -> a check box and its label (the whole row clicks)
--   a setting of choices  -> its label on the left, a framed < value >
--                            selector at a fixed place on the right
--   a number setting      -> its label, then a framed - [ n ] + stepper
--   an action             -> a framed parchment button
-- Every control carries findLabel / findTip (or tipTitle) for Search, and
-- optKind for the self-check's counts (UI_Options.lua, O.LogLooks). Each
-- setting row shows its help as a tooltip under it.
-- The section blocks (sec:Rows, sec:Number, sec:Grid, sec:Buttons,
-- sec:Text, sec:Custom) are laid by O.LayTab.
-- =========================================================
local O = UI.options
local Sec, L = O.Sec, O.LOOK
local K = {}
O.kit = K

K.EDGE = { 0.30, 0.16, 0.05, 0.55 }
K.FILL = { 0.62, 0.45, 0.20, 0.10 }
K.HOVER = { 0.55, 0.36, 0.12, 0.10 }
K.MUTED = "|cff8f9ba8"

local function Solid(f, layer, c, sub)
    local t = f:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(UI.SOLID_TEX)
    t:SetVertexColor(c[1], c[2], c[3], c[4])
    return t
end

-- a parchment frame: a light wash under a thin ink edge
function K.Frame(f, fill)
    if f.optFrame then return f.optFrame end
    local fr = {}
    fr.fill = Solid(f, "BACKGROUND", fill or K.FILL, -2)
    fr.fill:SetAllPoints(f)
    local e = K.EDGE
    fr.top = Solid(f, "BORDER", e) fr.top:SetHeight(1)
    fr.top:SetPoint("TOPLEFT") fr.top:SetPoint("TOPRIGHT")
    fr.bottom = Solid(f, "BORDER", e) fr.bottom:SetHeight(1)
    fr.bottom:SetPoint("BOTTOMLEFT") fr.bottom:SetPoint("BOTTOMRIGHT")
    fr.left = Solid(f, "BORDER", e) fr.left:SetWidth(1)
    fr.left:SetPoint("TOPLEFT") fr.left:SetPoint("BOTTOMLEFT")
    fr.right = Solid(f, "BORDER", e) fr.right:SetWidth(1)
    fr.right:SetPoint("TOPRIGHT") fr.right:SetPoint("BOTTOMRIGHT")
    f.optFrame = fr
    return fr
end

-- (1.4, package 3E) the tick box's template through the native art door:
-- the modern one where the game has it, today's UICheckButtonTemplate else
K.TICK_FALLBACK = "UICheckButtonTemplate"
function K.TickTemplate()
    if not K.tick then
        local N = UI.Native
        local ok, t = pcall(function() return N and N.TemplateFor and N.TemplateFor("tickBox") end)
        K.tick = (ok and type(t) == "string" and t) or K.TICK_FALLBACK
    end
    return K.tick
end
function K.NativeTick() return K.TickTemplate() ~= K.TICK_FALLBACK end

local function Tip(self)
    local d = self.def or self
    if d.tip or self.tipLine then
        UI.Tooltip(self, "|cffffd100" .. tostring(d.label or self.findLabel or "") .. "|r", self.tipLine or d.tip)
    end
end

-- A framed parchment button. style: "gold" (default), "tool" or "danger"
-- (Build 5: every style is the one parchment button of the sweep,
-- UI.PaperButtonLook: cream paper, sepia edge, dark ink, never red; a
-- "danger" one still asks before it acts, in its own words)
function K.Button(parent, text, tip, onClick, style)
    local b = UI.CreateSleekButton(parent, 120, 24, nil, style or "gold")
    b.optStyle = style or "gold"
    b.framed = true
    b.ApplyNormalLook()
    b:SetText(text)
    if UI.PaperButtonLook then UI.PaperButtonLook(b) else K.Frame(b) end
    b.minW, b.extraW = 72, 14
    b.optKind = "button"
    local plain = tostring(text or "")
    if ns.StripColors then plain = ns.StripColors(plain) end
    b.tipTitle = "|cffffd100" .. plain .. "|r"
    b.tipText = tip
    b.tipAnchor = "ANCHOR_BOTTOM"
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

-- a small arrow of a selector or stepper
local function Arrow(parent, text, fn)
    local b = UI.CreateSleekButton(parent, 20, 20, text, "line")
    b.minW = 20
    b:SetScript("OnClick", function() fn() end)
    return b
end

-- ---------------------------------------------------------
-- A setting row. d: { key, label, tip, names = { choice = words },
-- after = fn, shown = fn, active = fn }
-- ---------------------------------------------------------
local function Words(d, v)
    return (d.names and d.names[v]) or tostring(v)
end

local function Step(row, dir)
    if row.inactive then return end
    local d, s = row.def, row.setting
    if s.choices then
        local idx = 1
        for ci, c in ipairs(s.choices) do if c == ns.Get(d.key) then idx = ci end end
        local n = #s.choices
        ns.Set(d.key, s.choices[((idx - 1 + (dir or 1)) % n) + 1])
    else
        ns.Toggle(d.key)
    end
    if d.after then pcall(d.after) end
    UI.RefreshOptionsPage()
end

function K.Row(parent, d)
    local s = ns.SETTING[d.key]
    if not s then
        ns.Debug("error", "Retold options: no setting " .. tostring(d.key))
        return nil
    end
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(L.rowH)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.def, row.setting = d, s
    row.findLabel, row.findTip = d.label, d.tip
    row.tipAnchor = "ANCHOR_BOTTOM"
    row.hover = Solid(row, "BACKGROUND", K.HOVER, -3)
    row.hover:SetAllPoints(row)
    row.hover:Hide()
    row.label = UI.BookText(row, "OVERLAY", "body", 12)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    if s.choices then
        row.optKind = "choice"
        row.label:SetPoint("LEFT", row, "LEFT", 2, 0)
        local box = CreateFrame("Frame", nil, row)
        box:SetSize(L.ctrlW, 22)
        K.Frame(box)
        row.box = box
        row.prev = Arrow(box, "<", function() Step(row, -1) end)
        row.prev:SetPoint("LEFT", box, "LEFT", 1, 0)
        row.next = Arrow(box, ">", function() Step(row, 1) end)
        row.next:SetPoint("RIGHT", box, "RIGHT", -1, 0)
        row.value = UI.BookText(box, "OVERLAY", "body", 12)
        row.value:SetPoint("LEFT", row.prev, "RIGHT", 2, 0)
        row.value:SetPoint("RIGHT", row.next, "LEFT", -2, 0)
        row.value:SetJustifyH("CENTER")
        row.value:SetWordWrap(false)
        for _, a in ipairs({ row.prev, row.next }) do
            a.tipOwner = row
            a:HookScript("OnEnter", function() Tip(row) row.hover:Show() end)
            a:HookScript("OnLeave", function() row.hover:Hide() end)
        end
    else
        row.optKind = "check"
        local cb = CreateFrame("CheckButton", nil, row, K.TickTemplate())
        cb:SetSize(22, 22)
        cb:SetPoint("LEFT", row, "LEFT", 0, 0)
        cb:SetScript("OnClick", function() Step(row, 1) end)
        cb:SetScript("OnEnter", function() Tip(row) row.hover:Show() end)
        cb:SetScript("OnLeave", function() row.hover:Hide() UI.HideTooltip() end)
        row.check = cb
        row.label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        row.label:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    end
    row:SetScript("OnClick", function(self, button) Step(self, button == "RightButton" and -1 or 1) end)
    row:SetScript("OnEnter", function(self) Tip(self) self.hover:Show() end)
    row:SetScript("OnLeave", function(self) self.hover:Hide() UI.HideTooltip() end)
    function row:GetText()
        local v = ns.Get(d.key)
        if s.choices then return tostring(d.label) .. ": " .. Words(d, v) end
        return tostring(d.label) .. ": " .. (v and "ON" or "OFF")
    end
    -- the place of the selector, from the row's left
    function row:Place(w, ctrlX)
        self:SetWidth(w)
        if self.box then
            local x = math.min(ctrlX, math.max(120, w - L.ctrlW))
            self.label:SetWidth(math.max(60, x - 10))
            self.box:ClearAllPoints()
            self.box:SetPoint("LEFT", self, "LEFT", x, 0)
        end
    end
    function row:Refresh()
        local v = ns.Get(d.key)
        self.label:SetText(d.label)
        if self.check then
            self.check:SetChecked(v and true or false)
        else
            self.value:SetText(Words(d, v))
        end
        local active = not d.active or d.active() ~= false
        self.inactive = not active or nil
        self:SetAlpha(active and 1 or 0.45)
        if self.check then if active then self.check:Enable() else self.check:Disable() end end
    end
    return row
end

-- ---------------------------------------------------------
-- A number stepper: label, then - [ n ] + (min, max and default from
-- ns.SETTINGS; the box takes typing too)
-- ---------------------------------------------------------
function K.Number(parent, key, label, tip)
    local s = ns.SETTING[key]
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(L.rowH)
    row:EnableMouse(true)
    row.optKind = "number"
    row.findLabel, row.findTip = label, tip
    row.tipLine = (tip or "") .. string.format(" From %d to %d. Default %d.", s.min, s.max, s.default)
    row.tipAnchor = "ANCHOR_BOTTOM"
    row.label = UI.BookText(row, "OVERLAY", "body", 12)
    row.label:SetPoint("LEFT", row, "LEFT", 2, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.label:SetText(label)
    row:SetScript("OnEnter", function(self) UI.Tooltip(self, "|cffffd100" .. label .. "|r", self.tipLine) end)
    row:SetScript("OnLeave", UI.HideTooltip)
    local step = (s.max - s.min >= 1000) and 10 or 1
    local holder = CreateFrame("Frame", nil, row)
    holder:SetSize(118, 22)
    row.box = holder
    local eb = CreateFrame("EditBox", "RetoldOptNum_" .. key, holder, "InputBoxTemplate")
    eb:SetSize(62, 20)
    eb:SetPoint("CENTER", holder, "CENTER", 0, 0)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(7)
    eb:SetJustifyH("CENTER")
    UI.BookFont(eb, "body", 12)
    -- (the paper's ink draws no line under it: the box has its own frame)
    eb.rpcLine = true
    local frameBox = CreateFrame("Frame", nil, holder)
    frameBox:SetPoint("TOPLEFT", eb, "TOPLEFT", -4, 1)
    frameBox:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 2, -1)
    K.Frame(frameBox)
    local function Show() eb:SetText(tostring(ns.Get(key))) end
    local function Commit(self)
        self:SetText(tostring(ns.Set(key, self:GetText()) or ns.Get(key)))
        self:ClearFocus()
    end
    eb:SetScript("OnEnterPressed", Commit)
    eb:SetScript("OnEditFocusLost", Commit)
    eb:SetScript("OnEscapePressed", function(self) Show() self:ClearFocus() end)
    eb:SetScript("OnEnter", function() UI.Tooltip(row, "|cffffd100" .. label .. "|r", row.tipLine) end)
    eb:SetScript("OnLeave", UI.HideTooltip)
    local minus = Arrow(holder, "-", function() ns.Set(key, (ns.Get(key) or s.default) - step) Show() end)
    minus:SetPoint("RIGHT", eb, "LEFT", -6, 0)
    local plus = Arrow(holder, "+", function() ns.Set(key, (ns.Get(key) or s.default) + step) Show() end)
    plus:SetPoint("LEFT", eb, "RIGHT", 4, 0)
    row.edit, row.minus, row.plus = eb, minus, plus
    function row:Place(w, ctrlX)
        self:SetWidth(w)
        local x = math.min(ctrlX, math.max(120, w - 130))
        self.label:SetWidth(math.max(60, x - 10))
        holder:ClearAllPoints()
        holder:SetPoint("LEFT", self, "LEFT", x, 0)
    end
    function row:Refresh() Show() end
    function row:SetActive(on)
        self:SetAlpha(on and 1 or 0.45)
        for _, b in ipairs({ minus, plus }) do if on then b:Enable() else b:Disable() end end
        eb:EnableMouse(on and true or false)
    end
    return row
end

-- ---------------------------------------------------------
-- A check box of a grid (bound to a table of booleans, or to its own
-- get and set)
-- ---------------------------------------------------------
function K.GridCheck(parent, d, isOn, setOn, prefix)
    local cb = CreateFrame("CheckButton", prefix and (prefix .. d.key) or nil, parent, K.TickTemplate())
    cb:SetSize(22, 22)
    cb.optKind = "grid"
    local lbl = UI.BookText(cb, "OVERLAY", "body", 12)
    lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    lbl:SetText(d.label)
    cb.label = lbl
    cb.findLabel, cb.findTip = d.label, d.tip
    cb.tipAnchor = "ANCHOR_BOTTOM"
    if d.tip then
        cb:SetScript("OnEnter", function(self) UI.Tooltip(self, "|cffffd100" .. d.label .. "|r", d.tip) end)
        cb:SetScript("OnLeave", UI.HideTooltip)
    end
    cb:SetScript("OnClick", function(self) setOn(d.key, self:GetChecked() and true or false) end)
    cb.Refresh = function() cb:SetChecked(isOn(d.key) and true or false) end
    return cb
end

-- ---------------------------------------------------------
-- The blocks of a section
-- ---------------------------------------------------------
local function Shown(r) return not r.def or not r.def.shown or r.def.shown() ~= false end

-- Setting rows, one under the other; opts.cols = 2 lays the check boxes
-- two to a line. Returns the rows, and the rows by key.
function Sec:Rows(defs, opts)
    opts = opts or {}
    local rows, byKey = {}, {}
    for _, d in ipairs(defs) do
        local r = K.Row(self.frame, d)
        if r then
            rows[#rows + 1] = r
            byKey[d.key] = r
        end
    end
    self:Add({ regions = rows, shown = opts.shown, gapAbove = opts.gapAbove, lay = function(holder, y, w)
        local cols = (opts.cols == 2 and w >= 520) and 2 or 1
        local colW = math.floor((w - (cols - 1) * 12) / cols)
        local h, col = 0, 0
        for _, r in ipairs(rows) do
            local on = Shown(r)
            r.optHidden = (not on) or nil
            r:SetShown(on)
            if on then
                local two = cols == 2 and r.check
                if not two and col > 0 then h, col = h + L.rowH, 0 end
                r:Refresh()
                r:Place(two and colW or w, O.ctrlX or 240)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", holder, "TOPLEFT", two and col * (colW + 12) or 0, -(y + h))
                if two then
                    col = col + 1
                    if col >= cols then h, col = h + L.rowH, 0 end
                else
                    h = h + L.rowH
                end
            end
        end
        if col > 0 then h = h + L.rowH end
        return h
    end })
    return rows, byKey
end

-- A number stepper row
function Sec:Number(key, label, tip, opts)
    opts = opts or {}
    local r = K.Number(self.frame, key, label, tip)
    self:Add({ regions = { r }, shown = opts.shown, gapAbove = opts.gapAbove, lay = function(holder, y, w)
        r:Refresh()
        if opts.active then r:SetActive(opts.active() ~= false) end
        r:Place(w, O.ctrlX or 240)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
        return L.rowH
    end })
    return r
end

-- A grid of check boxes, two columns. isOn(key), setOn(key, on).
-- opts: prefix (a global name for each box), cols, shown, after(key)
function Sec:Grid(defs, isOn, setOn, opts)
    opts = opts or {}
    local checks, list = {}, {}
    local function Set(key, on)
        setOn(key, on)
        if opts.after then pcall(opts.after, key) end
    end
    for _, d in ipairs(defs) do
        local cb = K.GridCheck(self.frame, d, isOn, Set, opts.prefix)
        checks[d.key] = cb
        list[#list + 1] = cb
    end
    local block = self:Add({ regions = list, shown = opts.shown, gapAbove = opts.gapAbove, lay = function(holder, y, w)
        local cols = (w >= 360) and (opts.cols or 2) or 1
        local colW = math.floor(w / cols)
        local per = math.ceil(#list / cols)
        for i, cb in ipairs(list) do
            cb.Refresh()
            local col = math.floor((i - 1) / per)
            local row = (i - 1) % per
            cb:ClearAllPoints()
            cb:SetPoint("TOPLEFT", holder, "TOPLEFT", col * colW, -(y + row * 24))
            cb.label:SetWidth(math.max(40, colW - 30))
        end
        if opts.cap then pcall(opts.cap) end
        return per * 24
    end })
    return checks, block
end

-- Framed buttons in a row that wraps (opts.shown)
function Sec:Buttons(list, opts)
    opts = opts or {}
    self:Add({ regions = list, shown = opts.shown, gapAbove = opts.gapAbove, lay = function(holder, y, w)
        if opts.before then pcall(opts.before) end
        return UI.FlowRow(holder, list, nil, { y = y, width = w, rowH = 24, gap = 8 })
    end })
    return list
end

-- A short note: words that wrap at the column's width. text: a string
-- or a function giving one (empty: the note takes no room).
-- opts: muted (default true), font, shown
function Sec:Text(text, opts)
    opts = opts or {}
    local fs = UI.Label(self.frame, "", opts.font)
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    if fs.SetSpacing then fs:SetSpacing(2) end
    self:Add({ regions = { fs }, shown = opts.shown, gapAbove = opts.gapAbove, lay = function(holder, y, w)
        local t = type(text) == "function" and text() or text
        t = tostring(t or "")
        if t == "" then fs:SetText("") return 0 end
        if opts.muted ~= false and not t:find("^|c") then t = K.MUTED .. t .. "|r" end
        fs:SetText(t)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
        fs:SetWidth(w)
        return math.ceil(fs:GetStringHeight() or 14) + 2
    end })
    return fs
end

-- Anything else: lay(holder, y, w) places it and returns its height
function Sec:Custom(region, lay, shown, opts)
    opts = opts or {}
    self:Add({ regions = { region }, shown = shown, gapAbove = opts.gapAbove, lay = lay })
    return region
end
