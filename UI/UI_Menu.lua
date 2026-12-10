local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- One small menu for every right-click in the room (0.8.0, part 7): the
-- quill, a book, a shelf's brass plate, the sort label. It closes on a
-- click outside it, on Escape, and when one of its lines is clicked.
--
--   UI.OpenMenu(anchor, items, opts)
--     items: { { text = "...", fn = function() end, disabled = true,
--                head = true (a gold heading, not clickable),
--                check = true / false (a tick box before the words: a
--                switch; the menu stays open and the box follows fn) }, ... }
--     opts:  width (default 200), right = true (hangs from the anchor's
--            right end), up = true (opens above the anchor)
--   UI.CloseMenu()
-- =========================================================
local menu = CreateFrame("Frame", "RetoldMenu", UIParent, UI.BACKDROP)
ns.WatchFrame(menu, "menu")
menu:SetFrameStrata("TOOLTIP")   -- above every window, so a menu over a paste box is not under its edit box
menu:SetSize(200, 10)
menu:EnableMouse(true)
menu:Hide()
UI.ApplyStoryTomeLook(menu)
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldMenu") end
UI.menu = menu

local rows = {}
local function Row(i)
    local b = rows[i]
    if b then return b end
    b = UI.CreateSleekButton(menu, 188, 20, "", "line")
    b.label:SetJustifyH("LEFT")
    b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
    -- (a line that is a switch: an ink tick box, ticked when on)
    local P = UI.PAPER
    b.box = b:CreateTexture(nil, "ARTWORK")
    b.box:SetTexture(P.tickbox)
    b.box:SetVertexColor(P.tickInk[1], P.tickInk[2], P.tickInk[3], 0.95)
    b.box:SetSize(14, 14)
    b.box:SetPoint("LEFT", 5, 0)
    b.tick = b:CreateTexture(nil, "OVERLAY")
    b.tick:SetTexture(P.tick)
    b.tick:SetVertexColor(P.tickInk[1], P.tickInk[2], P.tickInk[3], 1)
    b.tick:SetSize(14, 14)
    b.tick:SetPoint("CENTER", b.box, "CENTER", 0, 0)
    b.box:Hide(); b.tick:Hide()
    rows[i] = b
    return b
end

function UI.CloseMenu() menu:Hide() end

function UI.OpenMenu(anchor, items, opts)
    opts = opts or {}
    local w = opts.width or 200
    for _, b in ipairs(rows) do b:Hide() end
    local n, heads = 0, false
    for _, it in ipairs(items or {}) do if it.head then heads = true end end
    for _, it in ipairs(items or {}) do
        n = n + 1
        local b = Row(n)
        b:SetWidth(w - 12)
        -- a heading reads as one on paper: faded and flush left, with its
        -- lines set in under it; it is never a button
        b:SetText(tostring(it.text or ""))
        b.isHead = it.head and true or nil
        b.tipTitle, b.tipText = it.tipTitle, it.tip
        local isCheck = it.check ~= nil
        b.box:SetShown(isCheck)
        b.tick:SetShown(isCheck and it.check == true)
        b:SetScript("OnClick", function()
            if isCheck then
                -- a switch flips in place: the box shows what fn returned
                local on = it.fn and it.fn()
                if on ~= nil then it.check = on and true or false end
                b.tick:SetShown(it.check == true)
                return
            end
            menu:Hide()
            if it.fn then it.fn() end
        end)
        if it.head or it.disabled or not it.fn then b:Disable() else b:Enable() end
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", (isCheck and 24) or ((heads and not it.head) and 16) or 5, 0)
        b.label:SetPoint("RIGHT", -5, 0)
        b.label:SetAlpha(it.head and 0.6 or (it.disabled and 0.5 or 1))
        b:Show()
    end
    menu.count = n
    menu:SetSize(w, 12 + math.max(1, n) * 22)
    menu:ClearAllPoints()
    anchor = anchor or UI.frame
    local side = opts.right and "RIGHT" or "LEFT"
    if opts.up then
        menu:SetPoint("BOTTOM" .. side, anchor, "TOP" .. side, 0, 2)
    else
        menu:SetPoint("TOP" .. side, anchor, "BOTTOM" .. side, 0, -2)
    end
    if menu.SetClampedToScreen then menu:SetClampedToScreen(true) end
    menu:Show()
    -- 0.8.1 part 6: a menu drops open
    UI.motion.Enter(menu, "menu")
    UI.CloseOnOutsideClick(menu, anchor)
    return menu
end

-- A line as plain words (no colors, no mark or space in front)
local function Plain(b)
    return (ns.StripColors(b:GetText() or ""):gsub("^[%s>]+", ""))
end

-- Tests press a line of the open menu by its place or its text
function UI.MenuPress(which)
    if not menu:IsShown() then return false end
    for i = 1, menu.count or 0 do
        local b = rows[i]
        local plain = Plain(b)
        if (which == i or plain == which) and not b.isDisabled then
            b:GetScript("OnClick")(b)
            return true
        end
    end
    return false
end

-- What the open menu says, line by line (for tests)
function UI.MenuLines()
    local out = {}
    if not menu:IsShown() then return out end
    for i = 1, menu.count or 0 do out[i] = Plain(rows[i]) end
    return out
end

UI.frame:HookScript("OnHide", function() menu:Hide() end)
