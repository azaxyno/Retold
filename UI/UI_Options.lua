local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- OPTIONS section (behind the gear): pages listed down the left.
-- 0.6.1: six pages built from ns.SETTINGS (Core.lua). Every row reads and
-- writes through ns.Get / ns.Set; the page code never edits saved data.
-- =========================================================
local view = UI.NewSection("OPTIONS", "Options", "Settings are saved for your whole account.")
-- the brass key beside the window
UI.room.AddSpot("key", { label = "Options", tip = "Settings, privacy and what's new",
    onClick = function() UI.ShowSection("OPTIONS") end })
local O = { pages = {}, navButtons = {}, refresh = {} }
UI.options = O

-- 0.8.1 fix part 5: Options is a book open at two pages. The left page
-- is its contents (each page's name in ink, a quill at the one open), the
-- right page holds that page's settings; the fold between them is the
-- book's own page shade. The left page is the narrower one, so every
-- page of settings keeps its room.
local SPREAD = { share = 0.24, min = 150, max = 210, gap = 26, rowH = 26, top = 58,
    quill = "Interface\\AddOns\\Retold\\Media\\Book\\icon-quill.png" }
O.nav = CreateFrame("Frame", nil, view)
O.nav:SetWidth(SPREAD.min)
O.nav:SetPoint("TOPLEFT", 0, 0)
O.nav:SetPoint("BOTTOMLEFT", 0, 0)
-- (0.8.3: written like the Journal: the game's type, headings in red ink)
O.navHead = UI.Label(O.nav, UI.HeadText("Contents"), "GameFontNormalLarge")
O.navHead:SetPoint("TOPLEFT", 6, -2)
O.marker = O.nav:CreateTexture(nil, "OVERLAY")
O.marker:SetTexture(SPREAD.quill)
O.marker:SetSize(18, 18)
O.marker:Hide()

O.area = CreateFrame("Frame", nil, view)
O.area:SetPoint("TOPLEFT", O.nav, "TOPRIGHT", SPREAD.gap, -4)
O.area:SetPoint("BOTTOMRIGHT", 0, 0)

-- the two pages' light: the book's page shade, dark at the fold (on the
-- leaf's whole page, under the ribbon)
O.shadeL = view:CreateTexture(nil, "BACKGROUND")
O.shadeR = view:CreateTexture(nil, "BACKGROUND")
for _, t in ipairs({ O.shadeL, O.shadeR }) do
    t:SetTexture(UI.BookArt and UI.BookArt("pageshade") or "Interface\\AddOns\\Retold\\Media\\Book\\pageshade.png")
    t:SetAlpha(0.85)
end
O.shadeL:SetTexCoord(1, 0, 0, 1)

-- rpCopy = true: the page only exists while RP Copy is on
local PAGE_ORDER = {
    { key = "GENERAL", label = "General" },
    { key = "RECORDING", label = "Recording" },
    { key = "MAP", label = "Map" },
    { key = "NOTES", label = "Notifications" },
    { key = "COMPANIONS", label = "Companions" },
    { key = "PEOPLE", label = "Who to remember" },
    { key = "AI", label = "Stories" },
    { key = "TALE", label = "Short tales" },
    { key = "EFFECTS", label = "Effects" },
    { key = "FIRE", label = "Reading by the fire" },
    -- (1.0.1, the author 5 Dec: everything for your own AI in one place, near the end)
    { key = "AICOPY", label = "AI & Copy" },
    { key = "SLICES", label = "Copy tabs", rpCopy = true },
    { key = "PRIVACY", label = "Privacy" },
    { key = "ABOUT", label = "About" },
}
-- Old page keys (saved as the last page you opened) land on their new page
local OLD_PAGES = { KEYS = "GENERAL", ADVENTURES = "RECORDING", FULLLOG = "RECORDING", SUMMARY = "RECORDING",
    STORIES = "AI", DEBUG = "PRIVACY", ARCHIE = "NOTES" }

local function NewPage(key, heading)
    local p = CreateFrame("Frame", nil, O.area)
    p:SetAllPoints(O.area)
    p:Hide()
    local h = UI.Label(p, UI.HeadText(heading), "GameFontNormalLarge")
    h:SetPoint("TOPLEFT", 0, 0)
    p.heading = h
    p.pageKey = key
    O.pages[key] = p
    return p
end

local function Note(parent, text, x, y, width)
    local fs = UI.Label(parent, text, "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", x, y)
    if width then
        fs:SetWidth(width)
    else
        fs:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    end
    fs:SetJustifyV("TOP")
    return fs
end

local function PageShown(item)
    return not item.rpCopy or ns.RpCopyOn()
end

-- the page shade of the two pages, from the leaf's page edges to the fold
local function PlaceShade()
    local paper = UI.leaf and UI.leaf.paper
    if not paper then return end
    local pl, nr = paper.GetLeft and paper:GetLeft(), O.nav.GetRight and O.nav:GetRight()
    local w = (type(pl) == "number" and type(nr) == "number" and nr > pl) and (nr - pl)
        or ((O.nav:GetWidth() or SPREAD.min) + 22)
    w = math.floor(w + SPREAD.gap / 2 + 0.5)
    O.shadeL:ClearAllPoints()
    O.shadeL:SetPoint("TOPLEFT", paper, "TOPLEFT")
    O.shadeL:SetPoint("BOTTOMLEFT", paper, "BOTTOMLEFT")
    O.shadeL:SetWidth(w)
    O.shadeR:ClearAllPoints()
    O.shadeR:SetPoint("TOPLEFT", O.shadeL, "TOPRIGHT")
    O.shadeR:SetPoint("BOTTOMRIGHT", paper, "BOTTOMRIGHT")
    O.spreadNote = string.format("left page %d px, right page %d px", w, math.floor((paper:GetWidth() or 0) - w + 0.5))
end

local function LayoutNav()
    local i = 0
    -- 0.8.1 fix part 5: the contents page is a share of the spread, and
    -- at least as wide as its longest name (with the quill's room)
    local need = 0
    for _, item in ipairs(PAGE_ORDER) do
        local b = O.navButtons[item.key]
        if b then need = math.max(need, UI.ButtonWidth(b) + 24) end
    end
    local vw = view:GetWidth() or 0
    local w = math.max(SPREAD.min, math.min(SPREAD.max, math.floor(vw * SPREAD.share)))
    w = math.max(w, math.min(need, SPREAD.max))
    O.nav:SetWidth(w)
    for _, item in ipairs(PAGE_ORDER) do
        local b = O.navButtons[item.key]
        if PageShown(item) then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 0, -SPREAD.top - i * SPREAD.rowH)
            b:SetWidth(w - 6)
            b:Show()
            i = i + 1
        else
            b:Hide()
        end
    end
    PlaceShade()
end

local function PageKey(key)
    key = OLD_PAGES[key] or key
    for _, item in ipairs(PAGE_ORDER) do
        if item.key == key then return PageShown(item) and key or "GENERAL" end
    end
    return "GENERAL"
end

function UI.RefreshOptionsPage()
    UI.EnsureOptions()
    local fn = O.refresh[PageKey(RetoldDB.optionsPage)]
    if fn then fn() end
end

function UI.ShowOptionsPage(key)
    UI.EnsureOptions()
    key = PageKey(key)
    RetoldDB.optionsPage = key
    -- (a page shown ends a search's list: UI_OptionsSearch.lua)
    if O.find and O.find.results then O.find.results:Hide() end
    LayoutNav()
    for k, p in pairs(O.pages) do
        if k == key then p:Show() else p:Hide() end
    end
    for k, b in pairs(O.navButtons) do
        if k == key then b:LockHighlight() else b:UnlockHighlight() end
    end
    -- the quill points at the open page
    local cur = O.navButtons[key]
    O.marker:ClearAllPoints()
    O.marker:SetPoint("LEFT", cur, "LEFT", 0, 0)
    O.marker:Show()
    if O.lastShown ~= key then
        O.lastShown = key
        ns.Debug("ui", "options spread: " .. key .. " open (" .. tostring(O.spreadNote) .. ")")
        if ns.SelfCheckSeen then ns.SelfCheckSeen("options page", key) end
    end
    UI.RefreshOptionsPage()
end

function UI.OpenOptionsPage(key)
    UI.EnsureOptions()
    RetoldDB.optionsPage = PageKey(key)
    if UI.frame:IsShown() then
        UI.ShowSection("OPTIONS")
    else
        Retold_Open("", "OPTIONS")
    end
end

for _, item in ipairs(PAGE_ORDER) do
    -- an entry of the contents: a line of ink, no brass
    local b = UI.CreateSleekButton(O.nav, SPREAD.min, 22, item.label, "line")
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 22, 0)
    b.label:SetPoint("RIGHT", -4, 0)
    b.label:SetJustifyH("LEFT")
    if b.label.SetFontObject then b.label:SetFontObject("GameFontNormal") end
    b:SetScript("OnClick", function() UI.ShowOptionsPage(item.key) end)
    O.navButtons[item.key] = b
end
LayoutNav()
UI.AddReflow(function() if view:IsVisible() then LayoutNav() end end)

-- ---------------------------------------------------------
-- Rows bound to ns.SETTINGS keys
-- ---------------------------------------------------------
-- One row per setting: an ON/OFF button, a button that steps through the
-- choices, or a number box. defs: { key, label, tip, names = {choice = text}, after }
local function SettingRows(p, y, defs)
    local rows, buttons = {}, {}
    for i, d in ipairs(defs) do
        local s = ns.SETTING[d.key]
        local b = UI.CreateSleekButton(p, 250, 20, "")
        b:SetPoint("TOPLEFT", 0, y - (i - 1) * 24)
        b.tipTitle, b.tipText = "|cffffd100" .. d.label .. "|r", d.tip
        b.findLabel, b.findTip = d.label, d.tip
        b:SetScript("OnClick", function()
            if s.choices then
                local idx = 1
                for ci, c in ipairs(s.choices) do if c == ns.Get(d.key) then idx = ci end end
                ns.Set(d.key, s.choices[(idx % #s.choices) + 1])
            else
                ns.Toggle(d.key)
            end
            if d.after then pcall(d.after) end
            UI.RefreshOptionsPage()
        end)
        rows[i] = { btn = b, def = d, setting = s }
        buttons[i] = b
    end
    return function()
        for _, r in ipairs(rows) do
            local v = ns.Get(r.def.key)
            if r.setting.choices then
                r.btn:SetText("|cffd8dee9" .. r.def.label .. ":|r |cffffd100" .. (r.def.names[v] or tostring(v)) .. "|r")
            else
                UI.SetToggleLook(r.btn, v and true or false, r.def.label .. ": ON", r.def.label .. ": OFF")
            end
            -- 0.6.3: at least 250 wide, wider when the label needs it
            if not r.fixedW then
                local maxW = math.max(250, math.floor(p:GetWidth() or 0))
                r.btn:SetWidth(math.min(maxW, math.max(250, UI.ButtonWidth(r.btn))))
            end
        end
    end, y - #defs * 24, buttons, rows
end

-- A number box for a number setting (its min and max come from ns.SETTINGS)
local function NumberRow(p, x, y, label, key, tip, boxW)
    local s = ns.SETTING[key]
    local lbl = UI.Label(p, label, "GameFontHighlightSmall")
    lbl:SetPoint("TOPLEFT", x, y - 4)
    local eb = CreateFrame("EditBox", "RetoldOptNum_" .. key, p, "InputBoxTemplate")
    eb:SetSize(boxW or 44, 20)
    eb:SetPoint("TOPLEFT", x + 180, y)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(7)
    -- (1.0, O1: the label's own plain type, never the chat box's outline)
    if eb.SetFontObject then pcall(eb.SetFontObject, eb, "GameFontHighlightSmall") end
    eb.findLabel, eb.findTip = label, tip
    local function Commit(self)
        self:SetText(tostring(ns.Set(key, self:GetText()) or ns.Get(key)))
        self:ClearFocus()
    end
    eb:SetScript("OnEnterPressed", Commit)
    eb:SetScript("OnEditFocusLost", Commit)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnter", function(self)
        UI.Tooltip(self, "|cffffd100" .. label .. "|r", (tip or "") .. string.format(" From %d to %d. Default %d.", s.min, s.max, s.default))
    end)
    eb:SetScript("OnLeave", UI.HideTooltip)
    return function() eb:SetText(tostring(ns.Get(key))) end, eb, lbl
end

-- A grid of check boxes bound to a table of booleans (missing = on)
local function CheckGrid(p, y, defs, store, prefix, colW)
    local checks = {}
    local half = math.ceil(#defs / 2)
    for i, d in ipairs(defs) do
        local cb = CreateFrame("CheckButton", prefix .. d.key, p, "UICheckButtonTemplate")
        cb:SetSize(18, 18)
        local col = (i <= half) and 0 or 1
        local row = (i <= half) and (i - 1) or (i - half - 1)
        cb:SetPoint("TOPLEFT", col * (colW or 180), y - row * 18)
        local lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        lbl:SetText(d.label)
        cb.label = lbl
        cb.findLabel, cb.findTip = d.label, d.tip
        if d.tip then
            cb:SetScript("OnEnter", function(self) UI.Tooltip(self, "|cffffd100" .. d.label .. "|r", d.tip) end)
            cb:SetScript("OnLeave", UI.HideTooltip)
        end
        cb:SetScript("OnClick", function(self)
            local t = store()
            t[d.key] = self:GetChecked() and true or false
        end)
        checks[d.key] = cb
    end
    return function()
        local t = store()
        for key, cb in pairs(checks) do cb:SetChecked(t[key] ~= false) end
    end, y - half * 18, checks
end
UI.OptionsCheckGrid = CheckGrid
-- (0.8.2: the pages are built in files of their own, which find these on
-- O: UI_OptionsCopy.lua, UI_OptionsRecording.lua, UI_OptionsMap.lua, UI_OptionsPeople.lua,
-- UI_OptionsArchie.lua and UI_OptionsPrivacy.lua)
O.NewPage, O.Note, O.SettingRows, O.NumberRow, O.CheckGrid, O.LayoutNav = NewPage, Note, SettingRows, NumberRow, CheckGrid, LayoutNav
-- (Search in Options, UI_OptionsSearch.lua, reads the contents from these)
O.PAGE_ORDER, O.PageShown = PAGE_ORDER, PageShown

UI.SetSectionOnShow("OPTIONS", function()
    UI.EnsureOptions()
    UI.ShowOptionsPage(RetoldDB.optionsPage)
    -- (the fold is placed again once the window has its size)
    if C_Timer and C_Timer.After then C_Timer.After(0, function() if view:IsVisible() then LayoutNav() end end) end
end)

UI.AddReflow(function()
    if view:IsShown() then UI.RefreshOptionsPage() end
end)