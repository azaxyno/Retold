local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- "Tell it anew (updated 1.3 writer)" and "Revert" (1.3): a small pill button
-- at the foot of Page 1. Only while the chronicler switch is on, on a
-- dungeon book the built-in writer told before 1.3 and whose recording is
-- on this PC (ns.MayRetell answers; the data is Stories/StoryRetell.lua).
-- It tells the book again in place, keeps its title and marks, and after
-- that the same spot reads "Revert" with one quiet line under it. No
-- popup, no question, no hover tip. Closing the book makes the new telling
-- stay (the snapshot is dropped on hide).
-- =========================================================
local L = TL.LEFT
local LABEL_NEW = "Tell it anew (updated 1.3 writer)"
local LABEL_REVERT = "Revert"
local NOTE = "Press Revert before you close this book to get the old telling back."

local f = TL.frame
-- (1.3 polish, the author's look: the plain word link sat on the page's curled foot
-- and read as part of the page) a small parchment pill with an ink border,
-- a quill before the words, a warmer fill under the mouse; lifted clear of
-- the curl, at the right of Page 1's foot, as wide as its words.
TL.RETELL = { h = 24, top = 60, padL = 26, padR = 10, icon = 14 }
local RB = TL.RETELL
local btn = TL.WordLink(f, 200, RB.h, LABEL_NEW, function() end)
btn:SetPoint("TOPRIGHT", f, "TOPLEFT", L.x + L.w, -(TL.H - RB.top))
btn:SetFrameLevel(f:GetFrameLevel() + 12)
btn:Hide()
ns.WatchFrame(btn, "tale retell button")
TL.retell = btn
btn.text:ClearAllPoints()
btn.text:SetPoint("RIGHT", -RB.padR, 0)
btn.under:SetAlpha(0)   -- (the pill is the button now; no underline)
local function Solid(layer, sub, r, g, b, a)
    local t = btn:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(UI.SOLID_TEX)
    t:SetVertexColor(r, g, b, a)
    return t
end
btn.fill = Solid("BACKGROUND", -2, 0.93, 0.85, 0.66, 0.92)
btn.fill:SetAllPoints()
btn.hl:SetVertexColor(0.95, 0.70, 0.30, 0.30)   -- (the hover warms the fill)
btn.edges = {}
for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local e = Solid("BORDER", 0, 0.45, 0.24, 0.10, 0.85)
    e:SetPoint(side[1])
    e:SetPoint(side[2])
    if side[3] then e:SetWidth(side[3]) end
    if side[4] then e:SetHeight(side[4]) end
    btn.edges[i] = e
end
btn.icon = btn:CreateTexture(nil, "ARTWORK")
btn.icon:SetTexture(TL.ART .. "ink-quill.png")
btn.icon:SetSize(RB.icon, RB.icon)
btn.icon:SetPoint("LEFT", 8, 0)
btn.onEnter = function(self)
    for _, e in ipairs(self.edges) do e:SetVertexColor(0.72, 0.35, 0.12, 1) end
end
btn.onLeave = function(self)
    for _, e in ipairs(self.edges) do e:SetVertexColor(0.45, 0.24, 0.10, 0.85) end
end

local quiet = TL.Text(f, "italic", 12, "RIGHT")
quiet:SetPoint("TOPLEFT", f, "TOPLEFT", L.x, -(TL.H - RB.top + RB.h + 3))
quiet:SetWidth(L.w - 2)
quiet:SetText("|cff" .. TL.MUTED .. NOTE .. "|r")
quiet:Hide()

local function Width() return TL.Unbounded(btn.text) end
-- the pill as wide as its words
local function Fit()
    btn:SetWidth(math.floor(Width() + RB.padL + RB.padR + 0.5))
end
-- (for the next logout) where the button really stands and how big it is
local function Where()
    local l, b = btn:GetLeft(), btn:GetBottom()
    local fl, fb = f:GetLeft(), f:GetBottom()
    if not (l and b and fl and fb) then return string.format("%dx%d px, not placed yet", math.floor(btn:GetWidth() + 0.5), math.floor(btn:GetHeight() + 0.5)) end
    return string.format("%dx%d px at %d,%d from the folio's bottom left (bottom %d px above the page foot)",
        math.floor(btn:GetWidth() + 0.5), math.floor(btn:GetHeight() + 0.5), math.floor(l - fl + 0.5), math.floor(b - fb + 0.5), math.floor(b - fb + 0.5))
end

local function Refresh()
    local st = TL.st
    local may, why = false, "no book"
    if TL.layout == "folio" and TL.id and st then may, why = ns.MayRetell(st) end
    local told = may and st.prevTell ~= nil
    local was = btn.shown
    if may then
        btn.SetLabel(told and LABEL_REVERT or LABEL_NEW)
        Fit()
        btn:Show()
        if told then quiet:Show() else quiet:Hide() end
    else
        btn:Hide()
        quiet:Hide()
    end
    btn.shown = may and (told and "revert" or "new") or false
    if ns.Debug and (was ~= btn.shown or may) then
        ns.Debug("ui", string.format("retell: button %s (%s)%s", may and "shown" or "hidden", tostring(why),
            may and string.format(", label width %d of %d px, %s", math.floor(Width() + 0.5), L.w, Where()) or ""))
    end
    if not may and TL.layout == "folio" and TL.id and st and ns.SelfCheckSeen then
        ns.SelfCheckSeen("tale retell button hidden", tostring(why))
    end
    if may and ns.SelfCheckSeen then ns.SelfCheckSeen("tale retell button", (told and "revert" or "new") .. ", " .. Where()) end
end

btn:SetScript("OnClick", function()
    local st = TL.st
    if not st or not ns.MayRetell(st) then return end
    if st.prevTell ~= nil then
        ns.RevertRetell(st.id)
    else
        local ok = ns.RetellBook(st.runId, { keep = true })
        if not ok then
            UI.SetStatus("That run has too little in it for a book.", "error")
            return
        end
        ns.Debug("ui", string.format("retell: label width %d of %d px", math.floor(Width() + 0.5), L.w))
    end
    -- the pages are laid again in place (the book stays open)
    UI.OpenTale(st.id)
end)

TL.On("opened", Refresh)
TL.On("layout", function(layout) if layout ~= "folio" then btn:Hide() quiet:Hide() end end)
TL.On("closed", function()
    if TL.id then ns.ClearRetell(TL.id, "close") end
    btn:Hide()
    quiet:Hide()
end)
