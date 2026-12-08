local ADDON_NAME, ns = ...

-- =========================================================
-- Retold window shell (0.3.0)
-- This file loads first among the UI files: it creates ns.UI and the
-- look every window shares (theme, buttons, rows of buttons, menus that
-- close on an outside click). 0.8.0: the main window itself lives in
-- UI_Window.lua and the small boxes (toast, prompt, copy box, one-line
-- question) in UI_Dialogs.lua. Each section of the window has its own
-- UI_*.lua file. Shared pieces travel on ns.UI so no single file gets
-- near Lua 5.1's 200-local limit.
-- =========================================================
ns.UI = ns.UI or {}
local UI = ns.UI

UI.SOLID_TEX = "Interface\\Buttons\\WHITE8x8"
UI.BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil
UI.ART = "Interface\\AddOns\\Retold\\Media\\Book\\"
UI.GOLD_FONT = "Fonts\\MORPHEUS.TTF"

UI.ICONS = {
    COPY       = "Interface\\Icons\\INV_Scroll_03",
    PLAYERS    = "Interface\\Icons\\Spell_Holy_PrayerOfFortitude",
    ADVENTURES = "Interface\\AddOns\\Retold\\Media\\Icons\\tab_adventures.png", -- 0.6.6: our spyglass, used nowhere else (0.6.7: with .png)
    OPTIONS    = "Interface\\Icons\\INV_Misc_Gear_01",
    STORY      = "Interface\\Icons\\INV_Misc_Book_09",
    MARK       = "Interface\\Icons\\INV_Misc_Note_01",
    DOT        = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask",
}

-- 0.6.1: every setting and its default lives in ns.SETTINGS (Core.lua);
-- this only makes sure the saved data is ready
function UI.EnsureOptions()
    ns.EnsureDB()
    if type(RetoldDB.optionsPage) ~= "string" then RetoldDB.optionsPage = "GENERAL" end
end

-- =========================================================
-- Dark-glass theme helpers
-- =========================================================
-- 0.7.0 (the Library look): every panel is warm leather and brass. The
-- old cool blue-greys are turned to the same darkness in brown here, so
-- every view takes the new look without its own colors changing.
function UI.Warm(r, g, b)
    if not (r and g and b) or b <= r then return r, g, b end
    local l = (r + g + b) / 3
    return math.min(1, l * 1.32), l, l * 0.68
end

function UI.ApplyDarkGlass(frame, bgR, bgG, bgB, bgA, brR, brG, brB, brA)
    if not frame or not frame.SetBackdrop then return end
    bgR, bgG, bgB = UI.Warm(bgR or 0.06, bgG or 0.07, bgB or 0.10)
    brR, brG, brB = UI.Warm(brR or 0.72, brG or 0.58, brB or 0.28)
    frame:SetBackdrop({
        bgFile = UI.SOLID_TEX,
        edgeFile = UI.SOLID_TEX,
        tile = false,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(bgR or 0.06, bgG or 0.07, bgB or 0.10, bgA or 0.94)
    frame:SetBackdropBorderColor(brR or 0.72, brG or 0.58, brB or 0.28, brA or 0.45)
end

-- 0.8.1: UI.Skin, the one call that draws every window, panel and button,
-- is in UI_Paper.lua (loaded right after this file), with the paper look.

function UI.Label(parent, text, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormalSmall")
    fs:SetJustifyH("LEFT")
    fs:SetText(text or "")
    return fs
end

-- (the tooltip, UI.Tooltip and UI.HideTooltip: UI_Tip.lua)

function UI.CreateSleekButton(parent, width, height, text, accentStyle)
    local btn = CreateFrame("Button", nil, parent, UI.BACKDROP)
    if width and height then btn:SetSize(width, height) end

    btn.accentStyle = accentStyle
    btn.isLocked = false
    btn.isDisabled = false

    local function ApplyNormalLook()
        local style = (btn.isDisabled and "off") or (btn.isLocked and "locked") or btn.accentStyle
        -- the brass plate and the label's ink of each style (UI_Paper.lua)
        UI.Skin(btn, style and ("button." .. style) or "button")
        if btn.icon then btn.icon:SetDesaturated(btn.isDisabled and true or false) end
    end
    btn.ApplyNormalLook = ApplyNormalLook

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.label:SetPoint("LEFT", 5, 0)
    btn.label:SetPoint("RIGHT", -5, 0)
    btn.label:SetJustifyH("CENTER")
    btn.label:SetWordWrap(false)

    function btn:SetText(str) self.label:SetText(str or "") end
    function btn:GetText() return self.label:GetText() end

    -- Small icon on the left of the label
    function btn:SetIcon(texture, size)
        if not self.icon then
            self.icon = self:CreateTexture(nil, "ARTWORK")
            self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        local s = size or (self:GetHeight() - 6)
        self.icon:SetSize(s, s)
        self.icon:ClearAllPoints()
        self.icon:SetPoint("LEFT", 4, 0)
        self.icon:SetTexture(texture)
        self.label:ClearAllPoints()
        self.label:SetPoint("LEFT", self.icon, "RIGHT", 4, 0)
        self.label:SetPoint("RIGHT", -5, 0)
    end

    function btn:LockHighlight()
        self.isLocked = true
        ApplyNormalLook()
    end

    function btn:UnlockHighlight()
        self.isLocked = false
        ApplyNormalLook()
    end

    local origEnable = btn.Enable
    local origDisable = btn.Disable
    function btn:Enable()
        self.isDisabled = false
        if origEnable then origEnable(self) end
        ApplyNormalLook()
    end

    function btn:Disable()
        self.isDisabled = true
        if origDisable then origDisable(self) end
        ApplyNormalLook()
    end

    btn:SetScript("OnEnter", function(self)
        if self.isDisabled then return end
        UI.PlateHover(self, true)
        if self.tipTitle then UI.Tooltip(self, self.tipTitle, self.tipText) end
    end)

    btn:SetScript("OnLeave", function(self)
        UI.PlateHover(self, false)
        UI.PlatePress(self, false)
        ApplyNormalLook()
        UI.HideTooltip()
    end)
    btn:SetScript("OnMouseDown", function(self) if not self.isDisabled then UI.PlatePress(self, true) end end)
    btn:SetScript("OnMouseUp", function(self) UI.PlatePress(self, false) end)

    ApplyNormalLook()
    if text then btn:SetText(text) end
    return btn
end

-- =========================================================
-- Responsive rows (0.6.3): one helper lays out every row of buttons.
-- Each button is sized to its text (font and UI scale included). When a
-- row runs out of room its buttons switch to their short labels, then
-- the row wraps onto more lines, so buttons never overlap or clip at any
-- window or font size. Views call it from their refresh and on resize,
-- and anchor what sits below the row to the height it returns.
-- =========================================================
do
    local function TextWidth(fs)
        local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
        return tonumber(w) or 0
    end

    -- Full and (optional) short label for a button in a flowing row
    function UI.SetButtonLabels(btn, full, short)
        btn.fullText, btn.shortText = full, short
        btn:SetText(btn.useShort and short or full)
    end

    -- The width a button needs for its current label (and icon)
    function UI.ButtonWidth(btn)
        local w = TextWidth(btn.label) + 16 + (btn.extraW or 0)
        if btn.icon and btn.icon:IsShown() then w = w + (btn.icon:GetWidth() or 0) + 4 end
        return math.max(btn.minW or 28, math.ceil(w))
    end

    local function Labels(list, short)
        for _, b in ipairs(list) do
            if b.fullText then
                b.useShort = short and b.shortText and true or false
                b:SetText(b.useShort and b.shortText or b.fullText)
            end
        end
    end

    local function Shown(list)
        local out = {}
        for _, b in ipairs(list or {}) do
            if b and b:IsShown() then table.insert(out, b) end
        end
        return out
    end

    local function Sum(list, gap)
        local t = 0
        for i, b in ipairs(list) do t = t + UI.ButtonWidth(b) + (i > 1 and gap or 0) end
        return t
    end

    -- parent: the frame the buttons sit in; left: buttons from the left
    -- edge; right: buttons kept together on the right edge. opts: x, y
    -- (offsets from parent's TOPLEFT), width (default: parent's), gap,
    -- rowH. Returns the height used.
    function UI.FlowRow(parent, left, right, opts)
        opts = opts or {}
        local gap, rowH = opts.gap or 4, opts.rowH or 22
        local x0, y0 = opts.x or 0, opts.y or 0
        local W = math.floor(opts.width or (parent:GetWidth() or 0))
        left, right = Shown(left), Shown(right)
        if W < 40 then W = 400 end
        Labels(left, false)
        Labels(right, false)
        local need = Sum(left, gap) + Sum(right, gap) + ((#left > 0 and #right > 0) and 12 or 0)
        if need > W then
            Labels(left, true)
            Labels(right, true)
        end
        local x, row = 0, 0
        local function Put(b, px, w)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", parent, "TOPLEFT", x0 + px, -(y0 + row * (rowH + gap)))
            b:SetWidth(w)
            b:SetHeight(rowH)
        end
        for _, b in ipairs(left) do
            local w = math.min(UI.ButtonWidth(b), W)
            if x > 0 and x + w > W then row, x = row + 1, 0 end
            Put(b, x, w)
            x = x + w + gap
        end
        if #right > 0 then
            local rw = Sum(right, gap)
            if x > 0 and x + 8 + rw > W then row, x = row + 1, 0 end
            if rw <= W then
                local px = W - rw
                for _, b in ipairs(right) do
                    local w = UI.ButtonWidth(b)
                    Put(b, px, w)
                    px = px + w + gap
                end
            else
                x = 0
                for _, b in ipairs(right) do
                    local w = math.min(UI.ButtonWidth(b), W)
                    if x > 0 and x + w > W then row, x = row + 1, 0 end
                    Put(b, x, w)
                    x = x + w + gap
                end
            end
        end
        if #left == 0 and #right == 0 then return 0 end
        return (row + 1) * rowH + row * gap
    end
end

-- A two-state toggle button: label "Name: ON" / "Name: OFF"
function UI.SetToggleLook(btn, isOn, onText, offText)
    btn:SetText(isOn and ("|cff5cb85c" .. onText .. "|r") or ("|cff9aa5b4" .. offText .. "|r"))
    if isOn then btn:LockHighlight() else btn:UnlockHighlight() end
end

-- =========================================================
-- 0.7.0: a menu closes when you click anywhere outside it (and
-- outside the button that opened it, which toggles it itself)
-- =========================================================
do
    local open = {}
    function UI.CloseOnOutsideClick(menu, anchor)
        if menu then open[menu] = anchor or true end
    end
    ns.On("GLOBAL_MOUSE_DOWN", function()
        for m, anchor in pairs(open) do
            if not m:IsShown() then
                open[m] = nil
            elseif not m:IsMouseOver() and not (type(anchor) == "table" and anchor.IsMouseOver and anchor:IsMouseOver()) then
                m:Hide()
                open[m] = nil
            end
        end
    end)
end
