local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Search in Options (1 Dec): one box at the top of the contents page.
-- Typing lists the matching settings of every page (their names and their
-- help lines, read from the rows the pages built, so nothing is written
-- twice); a click opens that page with the setting lit for a moment. An
-- empty box shows the pages as before. Nothing is saved.
-- A row is found when it carries findLabel (and findTip), as every
-- control of UI_OptionsKit.lua does, or a tipTitle (the tabs' buttons).
-- 1.1.1: eight tabs of sections; a section's heading is found too, and
-- a found row's tab scrolls to it before it is lit.
-- =========================================================
local O = UI.options
local F = { rows = 14, rowH = 20, litColor = { 1.00, 0.86, 0.62 }, litAlpha = 0.30, litSecs = 1.6 }
O.find = F

local function Plain(text)
    text = tostring(text or "")
    if ns.StripColors then text = ns.StripColors(text) end
    return (text:gsub("||", "|"):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- every findable row of a tab, in the order the tab holds them (a part
-- hidden on its tab is skipped)
local function Collect(frame, page, out, seen)
    for _, c in ipairs({ frame:GetChildren() }) do
        if not c.optHidden then
            local label = c.findLabel or (c.tipTitle and Plain(c.tipTitle))
            if type(label) == "string" and label ~= "" and not seen[label:lower()] then
                seen[label:lower()] = true
                out[#out + 1] = { page = page, label = Plain(label), tip = Plain(c.findTip or c.tipText), widget = c }
            end
            Collect(c, page, out, seen)
        end
    end
end

-- The matches for a text: names first, then help lines, then whole tabs
-- and sections whose name matches. Each: { page (the tab), label, tip,
-- widget, pageLabel }
function O.FindSettings(text)
    local q = Plain(text):lower()
    if q == "" then return {} end
    local byName, byTip, pagesFound = {}, {}, {}
    for _, item in ipairs(O.PAGE_ORDER) do
        local p = O.pages[item.key]
        if p then
            -- (laid out first, so what a tab hides right now is known)
            pcall(O.LayTab, item.key)
            if item.label:lower():find(q, 1, true) then
                pagesFound[#pagesFound + 1] = { page = item.key, label = item.label, tip = "", pageLabel = item.label }
            end
            for _, sec in ipairs(O.tabs[item.key].sections) do
                if sec.head and not sec.frame.optHidden and sec.head:lower():find(q, 1, true) then
                    pagesFound[#pagesFound + 1] = { page = item.key, section = sec.key, label = sec.head, tip = "",
                        pageLabel = item.label, widget = sec.headFs }
                end
            end
            local rows = {}
            Collect(p, item.key, rows, {})
            for _, r in ipairs(rows) do
                r.pageLabel = item.label
                if r.label:lower():find(q, 1, true) then
                    byName[#byName + 1] = r
                elseif r.tip:lower():find(q, 1, true) then
                    byTip[#byTip + 1] = r
                end
            end
        end
    end
    local out = {}
    for _, list in ipairs({ byName, byTip, pagesFound }) do
        for _, r in ipairs(list) do out[#out + 1] = r end
    end
    return out
end

-- ---------------------------------------------------------
-- The box, under the contents' heading
-- ---------------------------------------------------------
local box = CreateFrame("EditBox", "RetoldOptSearch", O.nav, "InputBoxTemplate")
box:SetHeight(20)
box:SetPoint("TOPLEFT", O.nav, "TOPLEFT", 6, -28)
box:SetPoint("RIGHT", O.nav, "RIGHT", -8, 0)
box:SetAutoFocus(false)
box:SetMaxLetters(40)
F.box = box
local hint = UI.BookText(box, "OVERLAY", "body", 12)
hint:SetPoint("LEFT", 2, 0)
hint:SetText("|cff8f9ba8Search settings|r")
F.hint = hint

-- the list of matches, in the settings page's place
local results = CreateFrame("Frame", nil, O.area)
results:SetAllPoints(O.area)
results:Hide()
F.results = results
ns.WatchFrame(results, "options search")
local head = UI.Label(results, UI.HeadText("Search"), "head")
head:SetPoint("TOPLEFT", 0, 0)
F.head = head
local none = UI.Label(results, "")
none:SetPoint("TOPLEFT", 0, -26)
none:SetPoint("RIGHT", results, "RIGHT", 0, 0)
F.none = none
F.buttons = {}

-- the light that falls on a found setting for a moment
local lit = CreateFrame("Frame", nil, O.area)
lit:Hide()
local litTex = lit:CreateTexture(nil, "OVERLAY")
litTex:SetAllPoints(lit)
litTex:SetTexture("Interface\\Buttons\\WHITE8X8")
litTex:SetVertexColor(F.litColor[1], F.litColor[2], F.litColor[3])
lit:SetAlpha(F.litAlpha)
F.lit = lit
if lit.CreateAnimationGroup then
    pcall(function()
        local g = lit:CreateAnimationGroup()
        local a = g:CreateAnimation("Alpha")
        a:SetTarget(lit)
        a:SetFromAlpha(F.litAlpha)
        a:SetToAlpha(0)
        a:SetDuration(F.litSecs)
        a:SetStartDelay(0.4)
        g:SetScript("OnFinished", function() lit:Hide() end)
        ns.WatchAnim(g, "options search light")
        F.litAnim = g
    end)
end

function F.Light(widget)
    if not widget or not widget.GetCenter then return end
    lit:ClearAllPoints()
    lit:SetPoint("TOPLEFT", widget, "TOPLEFT", -3, 3)
    lit:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 3, -3)
    lit:SetFrameLevel((widget.GetFrameLevel and widget:GetFrameLevel() or 1) + 2)
    lit:SetAlpha(F.litAlpha)
    lit:Show()
    if F.litAnim and ns.Get("bookMotion") then
        F.litAnim:Stop()
        F.litAnim:Play()
    elseif C_Timer and C_Timer.After then
        C_Timer.After(F.litSecs, function() lit:Hide() end)
    end
end

local function Row(i)
    local b = F.buttons[i]
    if b then return b end
    b = UI.CreateSleekButton(results, 250, F.rowH - 2, "", "line")
    b:SetPoint("TOPLEFT", 0, -26 - (i - 1) * F.rowH)
    b:SetPoint("RIGHT", results, "RIGHT", 0, 0)
    if b.label then
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", 4, 0)
        b.label:SetPoint("RIGHT", -4, 0)
        b.label:SetJustifyH("LEFT")
    end
    b:SetScript("OnClick", function(self) F.Open(self.found) end)
    F.buttons[i] = b
    return b
end

-- Opens a found setting's page and lights it
function F.Open(r)
    if type(r) ~= "table" then return end
    F.busy = true
    box:SetText("")
    box:ClearFocus()
    F.busy = nil
    results:Hide()
    UI.ShowOptionsPage(r.page)
    ns.Debug("ui", "options search: opened " .. tostring(r.page) .. " > " .. tostring(r.label))
    -- (the tab scrolls to it, then it is lit)
    local y = r.widget and O.OffsetOf(r.page, r.widget)
    if y then O.ScrollTo(r.page, y - 40) end
    if r.widget then F.Light(r.widget) end
end

function F.Show(text)
    local q = Plain(text)
    hint:SetShown(q == "" and not box:HasFocus())
    if q == "" then
        if results:IsShown() then
            results:Hide()
            UI.ShowOptionsPage(RetoldDB and RetoldDB.optionsPage)
        end
        return {}
    end
    for _, p in pairs(O.pages) do p:Hide() end
    results:Show()
    local found = O.FindSettings(q)
    none:SetText(#found == 0 and ("|cff8f9ba8Nothing matches \"" .. q .. "\".|r") or "")
    for i = 1, math.max(#F.buttons, math.min(#found, F.rows)) do
        local r = found[i]
        local b = (r and i <= F.rows) and Row(i) or F.buttons[i]
        if b then
            if r and i <= F.rows then
                b.found = r
                local where = (r.label == r.pageLabel) and "tab" or ("in " .. r.pageLabel)
                b:SetText("|cffd8dee9" .. r.label .. "|r  |cff8f9ba8" .. where .. "|r")
                b.tipTitle = "|cffffd100" .. r.label .. "|r"
                b.tipText = (r.tip ~= "" and r.tip) or ("Opens " .. r.pageLabel .. ".")
                b:Show()
            else
                b.found = nil
                b:Hide()
            end
        end
    end
    if #found > F.rows then
        none:SetText("")
    end
    return found
end

box:SetScript("OnTextChanged", function(self)
    if F.busy then return end
    F.Show(self:GetText())
end)
box:SetScript("OnEditFocusGained", function() hint:Hide() end)
box:SetScript("OnEditFocusLost", function(self) hint:SetShown(Plain(self:GetText()) == "") end)
box:SetScript("OnEscapePressed", function(self)
    self:SetText("")
    self:ClearFocus()
    F.Show("")
end)
box:SetScript("OnEnterPressed", function(self)
    local b = F.buttons[1]
    if results:IsShown() and b and b:IsShown() and b.found then F.Open(b.found) else self:ClearFocus() end
end)

-- a page opened from the contents ends the search
for _, b in pairs(O.navButtons) do
    b:HookScript("OnClick", function()
        if box:GetText() ~= "" then
            F.busy = true
            box:SetText("")
            F.busy = nil
            hint:SetShown(not box:HasFocus())
        end
        results:Hide()
    end)
end

-- the window closed or Options left: the box starts empty next time
function F.Reset()
    F.busy = true
    box:SetText("")
    box:ClearFocus()
    F.busy = nil
    hint:Show()
    results:Hide()
    lit:Hide()
end

-- 1.4 (package 3E): the box on another page (the Options place's left
-- page: host is a frame the box fills), and back under the contents
function F.Dock(host)
    if not host then return end
    box:SetParent(host)
    box:ClearAllPoints()
    box:SetAllPoints(host)
    pcall(box.SetFrameLevel, box, (host.GetFrameLevel and host:GetFrameLevel() or 0) + 1)
    F.docked = host
end

function F.Home()
    if not F.docked then return end
    F.docked = nil
    box:SetParent(O.nav)
    box:ClearAllPoints()
    box:SetHeight(20)
    box:SetPoint("TOPLEFT", O.nav, "TOPLEFT", 6, -28)
    box:SetPoint("RIGHT", O.nav, "RIGHT", -8, 0)
    pcall(box.SetFrameLevel, box, (O.nav.GetFrameLevel and O.nav:GetFrameLevel() or 0) + 1)
end

if UI.SetSectionOnShow then
    local view = O.nav:GetParent()
    if view and view.HookScript then
        view:HookScript("OnHide", function() F.Reset() end)
    end
end
