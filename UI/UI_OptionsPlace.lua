local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- OPTIONS ON THE OPEN BOOK (1.4 window, wave 3, package 3E). What the
-- rail's Options tab opens while the new study is on:
--   * the left page: "Options", the search box (UI_OptionsSearch.lua),
--     the contents (the tabs of UI_Options.lua, read from O.PAGE_ORDER)
--     and the foot line "Settings are saved for your whole account.";
--   * the right page: the chosen tab, made by its own file's rows
--     (UI_OptionsKit.lua, every row reading and writing ns.Get / ns.Set),
--     laid 512 units wide in the tab's one scroll frame. Nothing above it
--     clips. Per-setting hover tips stay as they are.
-- Nothing is built twice: the tabs' frames are lent to the right page
-- (O.Dock) and given back to the old Options section (O.Home) when the
-- book is put away, so the old window works as before with the switch off.
-- Nothing here is saved, but the last tab, as before (RetoldDB.optionsPage).
--   UI.OpenOptionsPlace(pageKey)   the door (a tab, section or old page key)
--   UI.optionsPlace                this place (the tests reach its parts)
-- Self-check: "options place" (page, rows, scroll range, native tick box,
-- the right page's rect), "click landed" on a tick box and a selector of
-- the scrolled page (TL.WatchClick), WatchFrame "options place".
-- =========================================================
local O, S, TL = UI.options, UI.spread, UI.tale
local F = O.find
local P = {}
UI.optionsPlace = P

P.KEY = "options"
P.HEAD = { y = 0, size = 24 }
P.SEARCH = { y = 44, w = 300, h = 22 }
P.NAV = { y = 92, rowH = 30, w = 300, h = 24, indent = 26, quill = 18 }
P.FOOT = { size = 14, h = 22 }
P.RIGHT_H = 650          -- the settings column, from the right page's top
P.MIN_TEXT = 12          -- the smallest text on the book (units)

local built = false

-- ---------------------------------------------------------
-- The smallest text: raised to 12 units while the tabs lie on the book,
-- each line's own size given back when they go home
-- ---------------------------------------------------------
P.lifted = {}
local function Lift(f, depth)
    if depth > 14 or not f then return end
    if f.GetRegions then
        for _, r in ipairs({ f:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "FontString" and r.GetFont and not P.lifted[r] then
                local file, size, flags = r:GetFont()
                if type(size) == "number" and size < P.MIN_TEXT and file then
                    P.lifted[r] = { file, size, flags }
                    pcall(r.SetFont, r, file, P.MIN_TEXT, flags or "")
                end
            end
        end
    end
    if f.GetChildren then
        for _, c in ipairs({ f:GetChildren() }) do Lift(c, depth + 1) end
    end
end
function P.Lift() pcall(Lift, O.area, 0) end
function P.Unlift()
    for r, f in pairs(P.lifted) do pcall(r.SetFont, r, f[1], f[2], f[3] or "") end
    P.lifted = {}
end

-- ---------------------------------------------------------
-- Building the two pages (once, on the first open)
-- ---------------------------------------------------------
local function Text(parent, kind, size)
    if TL and TL.Text then return TL.Text(parent, kind, size) end
    local fs = UI.BookText(parent, "OVERLAY", "label", 12)
    fs:SetJustifyH("LEFT")
    return fs
end

local function NavButton(item, i)
    local b = UI.CreateSleekButton(P.left, P.NAV.w, P.NAV.h, item.label, "line")
    b:SetPoint("TOPLEFT", P.left, "TOPLEFT", 0, -(P.NAV.y + (i - 1) * P.NAV.rowH))
    if b.label then
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", P.NAV.indent, 0)
        b.label:SetPoint("RIGHT", -4, 0)
        b.label:SetJustifyH("LEFT")
        if UI.BookFont then UI.BookFont(b.label, "body", 16) end
    end
    b.tabKey = item.key
    b:SetScript("OnClick", function()
        if F and F.Reset then F.Reset() end
        UI.ShowOptionsPage(item.key)
    end)
    return b
end

function P.Build()
    if built then return P.host end
    if not (S and S.Host) then return nil end
    local host = S.Host(P.KEY)
    if not host then return nil end
    built = true
    P.host = host
    ns.WatchFrame(host, "options place")
    local LP = TL and TL.LEFT or { x = S.LEFT.x, y = 86, w = S.LEFT.w }
    local RP = TL and TL.RIGHT or { x = S.RIGHT.x, y = 86, w = S.RIGHT.w, h = 675 }
    local H = RP.h or 675

    -- the left page: its name, the search, the contents, the foot line
    local left = CreateFrame("Frame", nil, host)
    left:SetSize(LP.w, H)
    left:SetPoint("TOPLEFT", host, "TOPLEFT", LP.x, -LP.y)
    P.left = left
    P.head = Text(left, "title", P.HEAD.size)
    P.head:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -P.HEAD.y)
    P.head:SetText(UI.HeadText("Options"))

    local sh = CreateFrame("Frame", nil, left)
    sh:SetSize(P.SEARCH.w, P.SEARCH.h)
    sh:SetPoint("TOPLEFT", left, "TOPLEFT", 6, -P.SEARCH.y)
    P.searchHost = sh

    P.nav = {}
    for i, item in ipairs(O.PAGE_ORDER) do P.nav[item.key] = NavButton(item, i) end
    P.marker = left:CreateTexture(nil, "OVERLAY")
    P.marker:SetTexture(O.QUILL)
    P.marker:SetSize(P.NAV.quill, P.NAV.quill)
    P.marker:Hide()

    P.foot = Text(left, "italic", P.FOOT.size)
    P.foot:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 0, 0)
    P.foot:SetWidth(LP.w)
    P.foot:SetText("|cff" .. (TL and TL.MUTED or "6b5236") .. O.FOOT .. "|r")

    -- the right page: the settings column (the tabs are lent to it)
    local right = CreateFrame("Frame", nil, host)
    right:SetSize(RP.w, P.RIGHT_H)
    right:SetPoint("TOPLEFT", host, "TOPLEFT", RP.x, -RP.y)
    right.searchHost = sh
    P.right = right

    -- the ink of the paper: light text written for dark glass is inked
    -- while the place shows (UI_Paper.lua)
    host.rpcSkin = "leaf"
    if UI.paperRoots then UI.paperRoots[#UI.paperRoots + 1] = host end
    host:HookScript("OnShow", function(self)
        if UI.paperSweeper then UI.paperSweeper:Show() end
        if UI.InkSweep then UI.InkSweep(self) end
        -- the window hidden and shown again (the fire view hides it) while
        -- this place is open: the tabs went home on the hide, bring them back
        if S.OpenKey() == P.KEY and not O.dockedTo then
            O.Dock(P.right)
            UI.ShowOptionsPage(RetoldDB and RetoldDB.optionsPage)
            P.Mark(RetoldDB and RetoldDB.optionsPage)
            if ns.SelfCheckNote then
                ns.SelfCheckNote("options place back", "page " .. tostring(RetoldDB and RetoldDB.optionsPage)
                    .. ", docked " .. (O.dockedTo and "yes" or "no"))
            end
        end
    end)
    -- the book put away: the tabs go home, the search starts empty
    host:HookScript("OnHide", function()
        if F and F.Reset then F.Reset() end
        P.Unlift()
        O.Home()
    end)

    -- the open tab is marked on this page's contents too
    table.insert(O.shownHooks, function(tab) P.Mark(tab) end)
    -- Escape (and the book's x) first ends a search
    S.OnBack(function()
        if S.OpenKey() ~= P.KEY then return false end
        if F and F.results and F.results:IsShown() then
            F.Reset()
            UI.ShowOptionsPage(RetoldDB and RetoldDB.optionsPage)
            return true
        end
        return false
    end)
    return host
end

-- the quill points at the open tab; the found rows of a tab are watched
function P.Mark(tab)
    if not P.nav then return end
    for k, b in pairs(P.nav) do
        if k == tab then b:LockHighlight() else b:UnlockHighlight() end
    end
    local cur = P.nav[tab]
    if cur then
        P.marker:ClearAllPoints()
        P.marker:SetPoint("LEFT", cur, "LEFT", 2, 0)
        P.marker:SetShown(S.OpenKey() == P.KEY)
    end
    if S.OpenKey() == P.KEY then
        P.Lift()
        P.WatchTab(tab)
    end
end

-- ---------------------------------------------------------
-- What a tab holds: its rows (every control the kit made, a part the tab
-- hides now left out), the first tick box and the first selector
-- ---------------------------------------------------------
local function Walk(f, out, depth)
    if depth > 12 or not f or f.optHidden then return end
    if f.optKind then
        out.rows = out.rows + 1
        if f.optKind == "check" and not out.tick and f.check then out.tick = f.check end
        if f.optKind == "choice" and not out.choice and f.next then out.choice = f.next end
    end
    if f.GetChildren then
        for _, c in ipairs({ f:GetChildren() }) do Walk(c, out, depth + 1) end
    end
end

function P.Rows(tab)
    local T = O.tabs[tab]
    local out = { rows = 0 }
    if T then pcall(Walk, T.frame.child, out, 0) end
    return out.rows, out
end

-- one tick box and one selector of each tab say where a click landed
function P.WatchTab(tab)
    if not (TL and TL.WatchClick) then return end
    local _, found = P.Rows(tab)
    if found.tick then TL.WatchClick(found.tick, "options tick box " .. tostring(tab)) end
    if found.choice then TL.WatchClick(found.choice, "options dropdown " .. tostring(tab)) end
end

-- ---------------------------------------------------------
-- The door
-- ---------------------------------------------------------
function UI.OpenOptionsPlace(pageKey)
    if UI.EnsureOptions then UI.EnsureOptions() end
    if not P.Build() then return false end
    if not S.Open(P.KEY) then return false end
    O.Dock(P.right)
    if F and F.Reset then F.Reset() end
    UI.ShowOptionsPage(pageKey or (RetoldDB and RetoldDB.optionsPage))
    P.Mark(RetoldDB and RetoldDB.optionsPage)
    if ns.Notify then ns.Notify("placeShown", "options") end
    if ns.Debug then ns.Debug("ui", "options place open: " .. tostring(RetoldDB and RetoldDB.optionsPage)) end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() if S.OpenKey() == P.KEY then P.LogLooks() end end)
    else
        P.LogLooks()
    end
    return true
end

-- what the game drew, half a second after the place opens
function P.LogLooks()
    local tab = O.TabOf(RetoldDB and RetoldDB.optionsPage)
    local T = O.tabs[tab]
    if not T then return end
    local n = P.Rows(tab)
    local ok, range = pcall(function()
        return math.max(0, math.floor((T.frame.child:GetHeight() or 0) - (T.frame.scroll:GetHeight() or 0) + 0.5))
    end)
    local rect = TL and TL.ScreenRect and TL.ScreenRect(P.right) or "unread"
    local line = string.format("page %s, %d rows, scroll range %s, native tick box %s, column %d wide, right page %s",
        tostring(tab), n, ok and tostring(range) or "unread", O.kit.NativeTick() and "yes" or "no",
        math.floor(T.width or 0), rect)
    P.lastLine = line
    if ns.Debug then ns.Debug("ui", "options place: " .. line) end
    if ns.SelfCheckNote then ns.SelfCheckNote("options place", line) end
end
