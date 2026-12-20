local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- OPTIONS section (behind the brass key): a book open at two pages. The
-- left page is the contents (the search box, then the eight tabs), the
-- right page holds the open tab's settings in one scrolling column.
--
-- 1.1.1 (options overhaul): eight tabs, each made of sections. A section
-- has a red heading with a rule under it and a list of blocks laid one
-- under the other, left-aligned: setting rows (a check box, or a label
-- with a < value > selector at a fixed place), number steppers, check
-- grids, framed buttons and short notes. The controls are made in
-- UI_OptionsKit.lua; the pages declare their sections in their own files
-- (General, Recording, Map, Notifications, Chronicles & Recalls,
-- Companions & People, Story templates, Privacy & About).
--
--   O.Section(tab, order, key, head, opts)   a section of a tab; returns sec
--   sec:Rows(defs, opts) / sec:Number(...) / sec:Grid(...) / sec:Buttons(list)
--   sec:Text(text, opts) / sec:Custom(region, lay, shown)
--   O.LayTab(tab)        lays a tab out (its values read again)
--   UI.ShowOptionsPage(key)   a tab key, or a section key (the tab opens
--                        there), or an old page key from earlier versions
-- Every row reads and writes through ns.Get / ns.Set; the page code never
-- edits saved data.
-- =========================================================
-- (1.4: the foot line is read by the Options place on the open book too)
local FOOT = "Settings are saved for your whole account."
local view = UI.NewSection("OPTIONS", "Options", FOOT)
local O = { pages = {}, sections = {}, navButtons = {}, refresh = {}, tabs = {}, shownHooks = {} }
UI.options = O
O.FOOT, O.view = FOOT, view

-- the spread's numbers, and the look of the settings column
local SPREAD = { share = 0.24, min = 150, max = 210, gap = 26, rowH = 26, top = 58,
    quill = "Interface\\AddOns\\Retold\\Media\\Book\\icon-quill.png" }
O.QUILL = SPREAD.quill
O.LOOK = {
    titleH = 30,        -- the tab's name over its column
    headH = 22,         -- a section's heading and its rule
    rule = { 0.30, 0.16, 0.05, 0.35 },
    secGap = 18,        -- between two sections
    gap = 8,            -- between two blocks of a section
    rowH = 26,          -- one setting row
    scrollW = 26,       -- the scroll bar's room on the right
    ctrlX = { share = 0.50, min = 210, max = 300 },   -- where selectors start
    ctrlW = 190,        -- a selector's width
}

O.nav = CreateFrame("Frame", nil, view)
O.nav:SetWidth(SPREAD.min)
O.nav:SetPoint("TOPLEFT", 0, 0)
O.nav:SetPoint("BOTTOMLEFT", 0, 0)
-- (0.8.3: written like the Journal: the game's type, headings in red ink)
O.navHead = UI.Label(O.nav, UI.HeadText("Contents"), "head")
O.navHead:SetPoint("TOPLEFT", 6, -2)
O.marker = O.nav:CreateTexture(nil, "OVERLAY")
O.marker:SetTexture(SPREAD.quill)
O.marker:SetSize(18, 18)
O.marker:Hide()

O.area = CreateFrame("Frame", nil, view)
O.area:SetPoint("TOPLEFT", O.nav, "TOPRIGHT", SPREAD.gap, -4)
O.area:SetPoint("BOTTOMRIGHT", 0, 0)

-- the two pages' light: the book's page shade, dark at the fold
O.shadeL = view:CreateTexture(nil, "BACKGROUND")
O.shadeR = view:CreateTexture(nil, "BACKGROUND")
for _, t in ipairs({ O.shadeL, O.shadeR }) do
    t:SetTexture(UI.BookArt and UI.BookArt("pageshade") or "Interface\\AddOns\\Retold\\Media\\Book\\pageshade.png")
    t:SetAlpha(0.85)
end
O.shadeL:SetTexCoord(1, 0, 0, 1)

-- The eight tabs (1.1.1). No tab is ever hidden. (1.4: Clipboard & Export
-- is Story templates now that Copy for RP is gone; its inside key stays
-- COPY, so a saved last page and the search still land on it.)
local PAGE_ORDER = {
    { key = "GENERAL", label = "General" },
    { key = "RECORDING", label = "Recording" },
    { key = "MAP", label = "Map" },
    { key = "NOTES", label = "Notifications" },
    { key = "BOOKS", label = "Chronicles & Recalls" },
    { key = "PEOPLE", label = "Companions & People" },
    { key = "COPY", label = "Story templates" },
    { key = "PRIVACY", label = "Privacy & About" },
}
-- Keys of earlier versions (saved as the last page you opened, or asked for
-- by other windows) land on their tab, at their section where it has one
local OLD_PAGES = { KEYS = "GENERAL", ADVENTURES = "RECORDING", FULLLOG = "RECORDING", SUMMARY = "RECORDING",
    STORIES = "BOOKS", DEBUG = "PRIVACY", ARCHIE = "NOTES", AICOPY = "COPY", SLICES = "COPY" }

local function TabOf(key)
    key = OLD_PAGES[key] or key
    for _, item in ipairs(PAGE_ORDER) do
        if item.key == key then return key end
    end
    local sec = O.sections[key]
    if sec then return sec.tab, sec end
    return "GENERAL"
end

local function PageShown() return true end

-- ---------------------------------------------------------
-- A tab: its name, then a scrolling column of sections
-- ---------------------------------------------------------
local function NewTab(item)
    local p = CreateFrame("Frame", nil, O.area)
    p:SetAllPoints(O.area)
    p:Hide()
    p.pageKey = item.key
    p.heading = UI.Label(p, UI.HeadText(item.label), "head")
    p.heading:SetPoint("TOPLEFT", 0, 0)
    local scroll = CreateFrame("ScrollFrame", "RetoldOptScroll_" .. item.key, p, "UIPanelScrollFrameTemplate")
    scroll.scrollBarHideable = true
    scroll:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -O.LOOK.titleH)
    scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -(O.LOOK.scrollW - 4), 0)
    scroll:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(300, 100)
    scroll:SetScrollChild(child)
    -- (Build 5) the warm ribbon bar in place of the game's grey one
    scroll.warm = UI.WarmScroll and UI.WarmScroll(scroll, { gap = 4, step = 40 }) or nil
    p:HookScript("OnShow", function()
        if not ns.SelfCheckNote then return end
        local bar = scroll.ScrollBar or _G["RetoldOptScroll_" .. item.key .. "ScrollBar"]
        ns.SelfCheckNote("options warm scroll", string.format("%s: ribbon %s, game bar shown %s", tostring(item.key),
            scroll.warm and "yes" or "NO", tostring(bar and bar.IsShown and bar:IsShown() or false)))
    end)
    p.scroll, p.child = scroll, child
    O.pages[item.key] = p
    O.tabs[item.key] = { key = item.key, label = item.label, frame = p, sections = {} }
    return p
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
    local need = 0
    for _, item in ipairs(PAGE_ORDER) do
        local b = O.navButtons[item.key]
        if b then need = math.max(need, UI.ButtonWidth(b) + 24) end
    end
    local vw = view:GetWidth() or 0
    local w = math.max(SPREAD.min, math.min(SPREAD.max, math.floor(vw * SPREAD.share)))
    w = math.max(w, math.min(need, SPREAD.max))
    O.nav:SetWidth(w)
    for i, item in ipairs(PAGE_ORDER) do
        local b = O.navButtons[item.key]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 0, -SPREAD.top - (i - 1) * SPREAD.rowH)
        b:SetWidth(w - 6)
        b:Show()
    end
    PlaceShade()
end

-- ---------------------------------------------------------
-- Sections and their blocks
-- ---------------------------------------------------------
local Sec = {}
Sec.__index = Sec
O.Sec = Sec   -- (its blocks: UI_OptionsKit.lua)

-- tab: a key of PAGE_ORDER; order: where it stands in the tab; key: its
-- own key (UI.ShowOptionsPage(key) opens the tab there); head: its heading
-- (nil: none); opts.shown: a function, the section hides while it says no
function O.Section(tab, order, key, head, opts)
    local T = O.tabs[tab]
    if not T then return nil end
    local holder = CreateFrame("Frame", nil, T.frame.child)
    holder:SetSize(300, 10)
    holder.secKey = key
    local sec = setmetatable({ tab = tab, order = order, key = key, head = head, frame = holder,
        blocks = {}, opts = opts or {} }, Sec)
    if head then
        sec.headFs = UI.Label(T.frame.child, UI.HeadText(head), "label")
        sec.rule = T.frame.child:CreateTexture(nil, "ARTWORK")
        sec.rule:SetTexture(UI.SOLID_TEX or "Interface\\Buttons\\WHITE8X8")
        local c = O.LOOK.rule
        sec.rule:SetVertexColor(c[1], c[2], c[3], c[4])
        sec.rule:SetHeight(1)
    end
    table.insert(T.sections, sec)
    table.sort(T.sections, function(a, b) return a.order < b.order end)
    O.sections[key] = sec
    return sec
end

-- A block: lay(holder, y, w) places it with its top y px under the
-- section's top and returns its height; shown(): false hides it;
-- regions: what it shows (hidden with it)
function Sec:Add(block)
    table.insert(self.blocks, block)
    return block
end

local function SetHidden(regions, hidden)
    for _, r in ipairs(regions or {}) do
        r.optHidden = hidden or nil
        if hidden then r:Hide() else r:Show() end
    end
end

local function Lay(sec, y0, w)
    local holder = sec.frame
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", holder:GetParent(), "TOPLEFT", 0, -y0)
    holder:SetWidth(w)
    local y, first = 0, true
    for _, b in ipairs(sec.blocks) do
        local on = not b.shown or b.shown() ~= false
        SetHidden(b.regions, not on)
        if on then
            if not first then y = y + (b.gapAbove or O.LOOK.gap) end
            first = false
            local ok, h = pcall(b.lay, holder, y, w)
            if not ok then
                ns.Debug("error", "Retold options: " .. tostring(sec.key) .. ": " .. tostring(h))
                h = 0
            end
            y = y + math.max(0, math.floor((tonumber(h) or 0) + 0.5))
        end
    end
    holder:SetHeight(math.max(1, y))
    return y
end

-- Lays a tab out: every section's values read again, top to bottom
function O.LayTab(tabKey)
    local T = O.tabs[tabKey]
    if not T then return end
    local p = T.frame
    local w = math.floor((p:GetWidth() or 0) - O.LOOK.scrollW)
    if w < 240 then w = 420 end
    p.child:SetWidth(w)
    O.ctrlX = math.max(O.LOOK.ctrlX.min, math.min(O.LOOK.ctrlX.max, math.floor(w * O.LOOK.ctrlX.share)))
    local y = 0
    local any = false
    for _, sec in ipairs(T.sections) do
        local on = not sec.opts.shown or sec.opts.shown() ~= false
        local hidden = not on
        sec.frame.optHidden = hidden or nil
        sec.frame:SetShown(on)
        if sec.headFs then sec.headFs:SetShown(on) sec.rule:SetShown(on) end
        if on then
            if any then y = y + O.LOOK.secGap end
            any = true
            if sec.refresh then pcall(sec.refresh) end
            if sec.headFs then
                sec.headFs:ClearAllPoints()
                sec.headFs:SetPoint("TOPLEFT", p.child, "TOPLEFT", 0, -y)
                sec.rule:ClearAllPoints()
                sec.rule:SetPoint("TOPLEFT", p.child, "TOPLEFT", 0, -(y + 17))
                sec.rule:SetWidth(w)
                y = y + O.LOOK.headH + 4
            end
            sec.top = y
            y = y + Lay(sec, y, w)
        end
    end
    p.child:SetHeight(math.max(10, y + 12))
    T.height, T.width = y, w
    if p.scroll.UpdateScrollChildRect then p.scroll:UpdateScrollChildRect() end
    if p.scroll.warm then p.scroll.warm:Sync() end
    return y
end

-- Scrolls the open tab so a section's top (or a found row) is in view
function O.ScrollTo(tabKey, y)
    local T = O.tabs[tabKey]
    if not T or not y then return end
    local p = T.frame
    local view = p.scroll:GetHeight() or 0
    local most = math.max(0, (T.height or 0) - view + 12)
    local to = math.max(0, math.min(most, y - 8))
    local bar = p.scroll.ScrollBar or (p.scroll.GetName and p.scroll:GetName() and _G[p.scroll:GetName() .. "ScrollBar"])
    if bar and bar.SetValue then pcall(bar.SetValue, bar, to) end
    if p.scroll.SetVerticalScroll then pcall(p.scroll.SetVerticalScroll, p.scroll, to) end
end

-- where a widget of a tab stands, from the top of its column
function O.OffsetOf(tabKey, widget)
    local T = O.tabs[tabKey]
    if not T or not widget then return nil end
    local ok, y = pcall(function()
        local top, ctop = widget:GetTop(), T.frame.child:GetTop()
        if type(top) == "number" and type(ctop) == "number" then return ctop - top end
    end)
    if ok and y then return y end
    -- (no place on screen yet: the section's own top)
    local f = widget
    for _ = 1, 8 do
        if not f then break end
        if f.secKey and O.sections[f.secKey] then return O.sections[f.secKey].top end
        f = f.GetParent and f:GetParent()
    end
    return nil
end

-- ---------------------------------------------------------
-- Showing a tab
-- ---------------------------------------------------------
function UI.RefreshOptionsPage()
    UI.EnsureOptions()
    local key = TabOf(RetoldDB.optionsPage)
    O.LayTab(key)
    local fn = O.refresh[key]
    if fn then pcall(fn) end
end

function UI.ShowOptionsPage(key)
    UI.EnsureOptions()
    local tab, sec = TabOf(key)
    RetoldDB.optionsPage = tab
    -- (a page shown ends a search's list: UI_OptionsSearch.lua)
    if O.find and O.find.results then O.find.results:Hide() end
    LayoutNav()
    for k, p in pairs(O.pages) do
        if k == tab then p:Show() else p:Hide() end
    end
    for k, b in pairs(O.navButtons) do
        if k == tab then b:LockHighlight() else b:UnlockHighlight() end
    end
    -- the quill points at the open page
    local cur = O.navButtons[tab]
    O.marker:ClearAllPoints()
    O.marker:SetPoint("LEFT", cur, "LEFT", 0, 0)
    O.marker:Show()
    if sec and sec.key and O.openFor and O.openFor[sec.key] then O.openFor[sec.key]() end
    UI.RefreshOptionsPage()
    O.ScrollTo(tab, sec and sec.top or 0)
    -- (again once the column has its size: a section asked for by name)
    if sec and C_Timer and C_Timer.After then
        C_Timer.After(0.05, function() if O.pages[tab]:IsVisible() then O.ScrollTo(tab, sec.top) end end)
    end
    -- (1.4: the Options place on the open book marks its own contents)
    for _, fn in ipairs(O.shownHooks) do pcall(fn, tab, sec) end
    if O.lastShown ~= tab then
        O.lastShown = tab
        ns.Debug("ui", "options spread: " .. tab .. " open (" .. tostring(O.spreadNote) .. ")")
        if ns.SelfCheckSeen then ns.SelfCheckSeen("options page", tab) end
        if O.LogLooks and C_Timer and C_Timer.After then
            C_Timer.After(0.5, function() if O.pages[tab]:IsVisible() then O.LogLooks(tab) end end)
        end
    end
end

function UI.OpenOptionsPage(key)
    UI.EnsureOptions()
    -- (1.4: with the new study, Options is a place on the open book)
    if UI.WayIn then
        if UI.WayIn("options page " .. tostring(key or "last"), "options", key) then return true end
    end
    local tab, sec = TabOf(key)
    RetoldDB.optionsPage = tab
    O.pendingSection = sec and sec.key or nil
    if UI.frame:IsShown() then
        UI.ShowSection("OPTIONS")
    else
        Retold_Open("", "OPTIONS")
    end
end

for _, item in ipairs(PAGE_ORDER) do
    NewTab(item)
    -- an entry of the contents: a line of ink, no brass
    local b = UI.CreateSleekButton(O.nav, SPREAD.min, 22, item.label, "line")
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 22, 0)
    b.label:SetPoint("RIGHT", -4, 0)
    b.label:SetJustifyH("LEFT")
    UI.BookFont(b.label, "strong", 12)
    b:SetScript("OnClick", function() UI.ShowOptionsPage(item.key) end)
    O.navButtons[item.key] = b
end
LayoutNav()
UI.AddReflow(function() if view:IsVisible() then LayoutNav() end end)

O.LayoutNav, O.PAGE_ORDER, O.PageShown, O.TabOf = LayoutNav, PAGE_ORDER, PageShown, TabOf

-- ---------------------------------------------------------
-- 1.4 (package 3E): the same tabs, hosted on another page. O.Dock(frame)
-- lays the settings column (every tab, the search's list) over frame;
-- O.Home() gives it back to this section. Nothing is built twice: the
-- rows stay the rows of the tabs' own files.
-- ---------------------------------------------------------
function O.Dock(frame)
    if not frame then return end
    O.area:SetParent(frame)
    O.area:ClearAllPoints()
    O.area:SetAllPoints(frame)
    pcall(O.area.SetFrameLevel, O.area, (frame.GetFrameLevel and frame:GetFrameLevel() or 0) + 1)
    O.dockedTo = frame
    if O.find and O.find.Dock then O.find.Dock(frame.searchHost) end
end

function O.Home()
    if not O.dockedTo then return end
    O.dockedTo = nil
    O.area:SetParent(view)
    O.area:ClearAllPoints()
    O.area:SetPoint("TOPLEFT", O.nav, "TOPRIGHT", SPREAD.gap, -4)
    O.area:SetPoint("BOTTOMRIGHT", 0, 0)
    pcall(O.area.SetFrameLevel, O.area, (view.GetFrameLevel and view:GetFrameLevel() or 0) + 1)
    if O.find and O.find.Home then O.find.Home() end
end

UI.SetSectionOnShow("OPTIONS", function()
    UI.EnsureOptions()
    O.Home()
    local sec = O.pendingSection
    O.pendingSection = nil
    UI.ShowOptionsPage(sec or RetoldDB.optionsPage)
    -- (the fold is placed again once the window has its size)
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            if view:IsVisible() then
                LayoutNav()
                UI.RefreshOptionsPage()
            end
        end)
    end
end)

UI.AddReflow(function()
    if view:IsShown() then UI.RefreshOptionsPage() end
end)

-- ---------------------------------------------------------
-- 1.1.1: what a tab really draws, for the self-check (only the game can
-- show it): the count of each kind of control, the column's height
-- against the view, and every line of text that runs past its own width
-- or past the page's right edge (clipped). Once a session per tab, half
-- a second after it opens.
-- ---------------------------------------------------------
O.looked = {}
local function Kinds(f, out, depth)
    if depth > 10 or not f or (f.IsShown and not f:IsShown()) then return end
    if f.optKind then out[f.optKind] = (out[f.optKind] or 0) + 1 end
    if f.GetRegions then
        for _, r in ipairs({ f:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsShown() and (r:GetText() or "") ~= "" then
                out.text = (out.text or 0) + 1
                local ok, over = pcall(function()
                    local sw = (r.GetUnboundedStringWidth and r:GetUnboundedStringWidth()) or r:GetStringWidth() or 0
                    local fw = r:GetWidth() or 0
                    local right, edge = r:GetRight(), O.area:GetRight()
                    local wraps = r.CanWordWrap and r:CanWordWrap()
                    if (not wraps and fw > 0 and sw > fw + 2) then return "cut" end
                    if type(right) == "number" and type(edge) == "number" and right > edge + 2 then return "past" end
                end)
                if ok and over then
                    out.clipped = (out.clipped or 0) + 1
                    if #out.cutList < 3 then
                        local t = ns.StripColors and ns.StripColors(r:GetText()) or r:GetText()
                        out.cutList[#out.cutList + 1] = over .. ":" .. tostring(t):sub(1, 24)
                    end
                end
            end
        end
    end
    if f.GetChildren then
        for _, c in ipairs({ f:GetChildren() }) do Kinds(c, out, depth + 1) end
    end
end

function O.LogLooks(tab)
    local T = O.tabs[tab]
    if not T or O.looked[tab] then return end
    O.looked[tab] = true
    local out = { cutList = {} }
    pcall(Kinds, T.frame, out, 0)
    local viewH = math.floor((T.frame.scroll:GetHeight() or 0) + 0.5)
    local line = string.format("%d sections, check %d, choice %d, number %d, button %d, grid %d, text %d, column %dx%d in %d view, clipped %d%s",
        #T.sections, out.check or 0, out.choice or 0, out.number or 0, out.button or 0, out.grid or 0, out.text or 0,
        math.floor(T.width or 0), math.floor(T.height or 0), viewH, out.clipped or 0,
        (#out.cutList > 0) and (" (" .. table.concat(out.cutList, "; ") .. ")") or "")
    ns.Debug("ui", "options tab " .. tab .. ": " .. line)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("options tab " .. tab, line) end
    -- the window's foot line ("Settings are saved for your whole account.")
    local fs, leaf = UI.statusText, UI.leaf
    if fs and leaf and not O.looked.foot then
        O.looked.foot = true
        local ok, note = pcall(function()
            local b, lb = fs:GetBottom(), leaf:GetBottom()
            local r, lr = fs:GetRight(), leaf:GetRight()
            local sc = T.frame.scroll
            local sb = sc and sc.GetBottom and sc:GetBottom()
            local ft = fs.GetTop and fs:GetTop()
            return string.format("%d px over the leaf's foot, %d px inside its right edge, %d lines, text top %d px under the scroll's bottom (negative = overlap)",
                math.floor((b or 0) - (lb or 0) + 0.5), math.floor((lr or 0) - (r or 0) + 0.5),
                fs.GetNumLines and fs:GetNumLines() or 0, math.floor(((sb or 0) - (ft or 0)) + 0.5))
        end)
        if ok and note then
            ns.Debug("ui", "options foot line: " .. note)
            if ns.SelfCheckSeen then ns.SelfCheckSeen("options foot line", note) end
        end
    end
end
