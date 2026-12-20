local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- ONE PARCHMENT DROPDOWN FOR THE WHOLE ADDON (1.4, Build 3). No dark grey
-- game dropdown or list is ever seen on a page: a picker is parchment with
-- a sepia edge, dark ink and an ink arrow, closed and open.
--
--   UI.PaperDropdown(parent, width, height) -> picker
--     picker:SetItems(list, chosenKey, onPick)   list = { { key, text } ... }
--     picker:SetChosen(key)                      picker:SetLabel(text)
--     picker.way   always "ink" (1.4 Round A: the addon's own button)
--   UI.PaperDropdown.IsOpen()       true while any picker's list shows
--   UI.PaperDropdown.OnToggle(fn)   fn(open, picker) on every open and on
--                                   EVERY close (a pick, a click away,
--                                   Escape, the owner hiding)
--   UI.PaperDropdown.Way()          the way the last picker was made
--
-- The button is the addon's own, on the book's paper; its list is the
-- addon's own parchment menu (UI.OpenMenu), so a grey list can never show.
-- The self-check ("paper dropdown") says whether the paper drew and the
-- words' font file; a piece that fails says so in a test build, in one red
-- line.
-- Escape closes an open list first (the menu is one of the window's
-- popups) and does nothing else.
-- =========================================================
local PD = {}
UI.PaperDropdown = setmetatable(PD, { __call = function(_, ...) return PD.Make(...) end })

PD.INK = { 0.12, 0.08, 0.05 }             -- #1f140d
PD.CHOSEN = "781717"
PD.SIZE = 13

local listeners, open = {}, nil
PD.calls = 0

local function Tell(isOpen, picker)
    PD.calls = PD.calls + 1
    for _, fn in ipairs(listeners) do pcall(fn, isOpen, picker) end
end

function PD.OnToggle(fn)
    if type(fn) == "function" then listeners[#listeners + 1] = fn end
end
function PD.IsOpen() return open ~= nil end
function PD.Way() return PD.lastWay end

local loudSaid = {}
local function Loud(msg)
    ns.Debug("ui", "paper dropdown: " .. msg)
    if loudSaid[msg] or not (ns.IsTestBuild and ns.IsTestBuild()) then return end
    loudSaid[msg] = true
    local cf = DEFAULT_CHAT_FRAME
    if cf and cf.AddMessage then pcall(cf.AddMessage, cf, "|cffff2020Retold test build - paper dropdown: " .. msg .. "|r") end
end

-- the open list went away (whatever closed it): told once
local function Closed()
    if not open then return end
    local was = open
    open = nil
    if was.Paint then was:Paint(false) end
    Tell(false, was)
end
if UI.menu and UI.menu.HookScript then UI.menu:HookScript("OnHide", Closed) end

-- ---------------------------------------------------------
-- The paper on a button (1.4 Round A): the book's own paper picture,
-- toned to sit on walnut and on cream alike (never brighter than #f2e6cf),
-- a 1-pixel sepia edge (#6e5438) with a lighter line inside it, and a
-- small ink chevron drawn in code, straight
-- ---------------------------------------------------------
PD.PAPER = UI.ART .. "paper.png"
PD.TONE = { 0.93, 0.88, 0.78, 1 }          -- the paper's tone: at most #f2e6cf
PD.EDGE = { 0.431, 0.329, 0.220, 1 }      -- #6e5438
PD.INNER = { 1, 0.96, 0.88, 0.45 }        -- the lighter inner line
PD.CHEVRON = { w = 8, h = 4, t = 1.6 }
local function Frame(b, list, c, inset, layer, sub)
    for k = 1, 4 do
        local t = b:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(UI.SOLID_TEX)
        t:SetVertexColor(c[1], c[2], c[3], c[4])
        list[k] = t
    end
    list[1]:SetPoint("TOPLEFT", inset, -inset) list[1]:SetPoint("TOPRIGHT", -inset, -inset) list[1]:SetHeight(1)
    list[2]:SetPoint("BOTTOMLEFT", inset, inset) list[2]:SetPoint("BOTTOMRIGHT", -inset, inset) list[2]:SetHeight(1)
    list[3]:SetPoint("TOPLEFT", inset, -inset) list[3]:SetPoint("BOTTOMLEFT", inset, inset) list[3]:SetWidth(1)
    list[4]:SetPoint("TOPRIGHT", -inset, -inset) list[4]:SetPoint("BOTTOMRIGHT", -inset, inset) list[4]:SetWidth(1)
end
-- the ink chevron: two strokes meeting under the middle (nil when this
-- client has no lines)
local function Chevron(b)
    if not b.CreateLine then return nil end
    local C = PD.CHEVRON
    local ok = pcall(function()
        b.chev = {}
        for k = 1, 2 do
            local ln = b:CreateLine(nil, "OVERLAY")
            ln:SetColorTexture(PD.INK[1], PD.INK[2], PD.INK[3], 0.9)
            ln:SetThickness(C.t)
            b.chev[k] = ln
        end
        local cx = -7 - C.w / 2
        b.chev[1]:SetStartPoint("RIGHT", b, cx - C.w / 2, C.h / 2)
        b.chev[1]:SetEndPoint("RIGHT", b, cx, -C.h / 2)
        b.chev[2]:SetStartPoint("RIGHT", b, cx, -C.h / 2)
        b.chev[2]:SetEndPoint("RIGHT", b, cx + C.w / 2, C.h / 2)
    end)
    return ok and "chevron" or nil
end
local function Dress(b, w, h)
    b:SetSize(w, h)
    b.fill = b:CreateTexture(nil, "BORDER", nil, 6)
    b.fill:SetAllPoints()
    local drawn = b.fill:SetTexture(PD.PAPER)
    b.fill:SetVertexColor(PD.TONE[1], PD.TONE[2], PD.TONE[3], PD.TONE[4])
    b.paperDrawn = drawn ~= false
    if not b.paperDrawn then
        b.fill:SetTexture(UI.SOLID_TEX)
        Loud("the paper picture did not draw: a plain fill")
    end
    b.hl = b:CreateTexture(nil, "BORDER", nil, 7)
    b.hl:SetAllPoints()
    b.hl:SetTexture(UI.SOLID_TEX)
    b.hl:SetVertexColor(0.85, 0.62, 0.20, 0.14)
    b.hl:Hide()
    b.edge, b.inner = {}, {}
    Frame(b, b.edge, PD.EDGE, 0, "ARTWORK", 6)
    Frame(b, b.inner, PD.INNER, 1, "ARTWORK", 5)
    b.words = UI.BookText(b, "OVERLAY", "strong", PD.SIZE)
    b.words:SetPoint("LEFT", b, "LEFT", 7, 0)
    b.words:SetPoint("RIGHT", b, "RIGHT", -20, 0)
    b.words:SetJustifyH("LEFT")
    b.words:SetWordWrap(false)
    b.words:SetTextColor(PD.INK[1], PD.INK[2], PD.INK[3])
    b.arrowWay = Chevron(b)
    if not b.arrowWay then
        -- (no lines on this client: a small ink "v" in the label face)
        b.arrowText = UI.BookText(b, "OVERLAY", "label", 12)
        b.arrowText:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        b.arrowText:SetTextColor(PD.INK[1], PD.INK[2], PD.INK[3])
        b.arrowText:SetText("v")
        b.arrowWay = "letter"
        Loud("no lines on this client: the arrow is a letter")
    end
    function b:Paint(over)
        self.hl:SetShown((over or open == self) and true or false)
    end
end

-- what the self-check says of a picker: its paper and its words' face
local function Proof(b)
    local ok, file = pcall(b.words.GetFont, b.words)
    return string.format("ink; paper %s; arrow %s; words %s", b.paperDrawn and "drawn" or "NOT DRAWN",
        tostring(b.arrowWay), ok and tostring(file) or "?")
end
PD.Proof = Proof

function PD.Make(parent, width, height)
    width, height = width or 150, height or 22
    local b = CreateFrame("Button", nil, parent)
    -- (1.4 Round A: always the addon's own button; the game's dropdown
    -- with its art put away is gone)
    b.way = "ink"
    PD.lastWay = "ink"
    Dress(b, width, height)
    if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp") end
    b.items, b.chosen = {}, nil
    b:SetScript("OnEnter", function(self) self:Paint(true) end)
    b:SetScript("OnLeave", function(self) self:Paint(false) end)
    b:SetScript("OnClick", function(self) PD.Toggle(self) end)
    b:HookScript("OnHide", function(self) if open == self then UI.CloseMenu() Closed() end end)
    b:HookScript("OnShow", function(self) self:SetLabel(self.label) end)
    PD.made[b] = true
    PD.lastMade = b

    function b:SetLabel(text)
        UI.BookFont(self.words, "strong", PD.SIZE)
        self.words:SetText(tostring(text or ""))
        self.label = text
    end
    function b:SetChosen(key)
        self.chosen = key
        for _, it in ipairs(self.items) do
            if it.key == key then self:SetLabel(it.label or it.text) return end
        end
        self:SetLabel(self.empty or "")
    end
    function b:SetItems(list, chosenKey, onPick)
        self.items = list or {}
        self.onPick = onPick or self.onPick
        self:SetChosen(chosenKey)
    end
    b:SetLabel("")
    if ns.SelfCheckNote then ns.SelfCheckNote("paper dropdown", Proof(b)) end
    return b
end
-- (every picker made, weakly: a late book face sets their words again)
PD.made = setmetatable({}, { __mode = "k" })
ns.Listen("fontLoaded", function()
    for b in pairs(PD.made) do
        if b.SetLabel then pcall(b.SetLabel, b, b.label) end
    end
    local last = PD.lastMade
    if last and ns.SelfCheckNote then ns.SelfCheckNote("paper dropdown", Proof(last)) end
end)

-- Opens the list of `b` (or closes it when it is open)
function PD.Toggle(b)
    if open == b then UI.CloseMenu() Closed() return false end
    if open then UI.CloseMenu() Closed() end
    local items = {}
    for _, it in ipairs(b.items or {}) do
        local key = it.key
        local on = key == b.chosen
        items[#items + 1] = { text = (on and ("|cff" .. PD.CHOSEN) or "|cff2a1d15") .. tostring(it.text) .. "|r",
            fn = function()
                b:SetChosen(key)
                if b.onPick then b.onPick(key) end
            end }
    end
    if #items == 0 or not UI.OpenMenu then return false end
    UI.OpenMenu(b, items, { width = math.max(b:GetWidth() or 120, 140) })
    open = b
    b:Paint(true)
    Tell(true, b)
    return true
end
