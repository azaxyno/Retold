local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE TOOLTIP (0.8.2): what a thing in the window is, on a slip of the
-- shelf tags' parchment, its title in the engraver's capitals and its
-- lines in the book's reading face, in ink. It was the game's grey
-- tooltip over the painted room (and the room's objects showed a gold
-- name with a glow under them): one paper and two faces everywhere now.
--
--   UI.Tooltip(owner, title, line, ...)   shows it for `owner`
--   UI.HideTooltip()                      hides it
--
-- A thing outside the window (the minimap button) keeps the game's own
-- tooltip, as does an item's tooltip (the game draws those).
-- owner.tipOwner: the tooltip hangs on another frame (a row of buttons);
-- owner.tipAnchor: which side ("ANCHOR_RIGHT", "ANCHOR_TOP", ...).
-- The tooltip always stays inside the window and off its top bar.
-- Its look is the theme's `tip` (UI_StudyTheme.lua).
-- =========================================================
local T = UI.ROOM_THEME
local TP = T.tip
local TOP_BAR = 40      -- the window's top bar, kept free

local Tip = { shown = 0 }
UI.tip = Tip

-- =========================================================
-- Inks: colors written for the dark grey tooltip read badly on paper. A
-- pale or greyish one becomes the muted ink; a strong one keeps its hue,
-- darkened until it reads on the paper. The title is all ink.
-- =========================================================
local function Darker(hex)
    local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    if hi <= 0 or (hi - lo) / hi < 0.35 then return TP.muted end
    local lum = 0.30 * r + 0.59 * g + 0.11 * b
    if lum <= TP.lum then return hex end
    local k = TP.lum / lum
    return string.format("%02x%02x%02x", math.floor(r * k * 255 + 0.5), math.floor(g * k * 255 + 0.5), math.floor(b * k * 255 + 0.5))
end

function Tip.Ink(text)
    return (tostring(text or ""):gsub("|c%x%x(%x%x%x%x%x%x)", function(hex) return "|cff" .. Darker(hex) end))
end

-- =========================================================
-- The slip: nine pieces of the paper, a soft shadow, a title and up to
-- a handful of lines (more are made when a tooltip needs them)
-- =========================================================
local function Slip()
    if Tip.frame then return Tip.frame end
    local f = CreateFrame("Frame", nil, UI.frame)
    f:SetFrameStrata("TOOLTIP")
    if f.SetToplevel then f:SetToplevel(true) end
    f:EnableMouse(false)
    f:Hide()
    -- the paper in nine pieces: the corners as painted, the rest stretched
    local s, c = TP.slice, TP.corner
    local cuts = { { 0, s }, { s, 1 - s }, { 1 - s, 1 } }
    f.pieces = {}
    for row = 1, 3 do
        for col = 1, 3 do
            local t = f:CreateTexture(nil, "BACKGROUND", nil, 1)
            t:SetTexture(TP.file)
            t:SetTexCoord(cuts[col][1], cuts[col][2], cuts[row][1], cuts[row][2])
            f.pieces[#f.pieces + 1] = t
        end
    end
    local P = f.pieces
    local function Corner(t, point) t:SetSize(c, c) t:SetPoint(point, f, point, 0, 0) end
    Corner(P[1], "TOPLEFT"); Corner(P[3], "TOPRIGHT"); Corner(P[7], "BOTTOMLEFT"); Corner(P[9], "BOTTOMRIGHT")
    P[2]:SetPoint("TOPLEFT", P[1], "TOPRIGHT"); P[2]:SetPoint("BOTTOMRIGHT", P[3], "BOTTOMLEFT")
    P[8]:SetPoint("TOPLEFT", P[7], "TOPRIGHT"); P[8]:SetPoint("BOTTOMRIGHT", P[9], "BOTTOMLEFT")
    P[4]:SetPoint("TOPLEFT", P[1], "BOTTOMLEFT"); P[4]:SetPoint("BOTTOMRIGHT", P[7], "TOPRIGHT")
    P[6]:SetPoint("TOPLEFT", P[3], "BOTTOMLEFT"); P[6]:SetPoint("BOTTOMRIGHT", P[9], "TOPRIGHT")
    P[5]:SetPoint("TOPLEFT", P[1], "BOTTOMRIGHT"); P[5]:SetPoint("BOTTOMRIGHT", P[9], "TOPLEFT")
    -- the shadow it casts on what is under it (the same paper, in black)
    f.shadow = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    f.shadow:SetTexture(TP.file)
    f.shadow:SetVertexColor(0, 0, 0, TP.shadow[3])
    f.shadow:SetPoint("TOPLEFT", TP.shadow[1], TP.shadow[2])
    f.shadow:SetPoint("BOTTOMRIGHT", TP.shadow[1], TP.shadow[2])
    f.title = UI.BookText(f, "OVERLAY", "body", 12)
    f.lines = {}
    ns.WatchFrame(f, "paper tooltip")
    Tip.frame = f
    return f
end

local function Line(f, i)
    local fs = f.lines[i]
    if fs then return fs end
    fs = UI.BookText(f, "OVERLAY", "body", 12)
    f.lines[i] = fs
    return fs
end

-- a FontString's own width, unwrapped
local function Natural(fs)
    if fs.GetUnboundedStringWidth then
        local ok, w = pcall(fs.GetUnboundedStringWidth, fs)
        if ok and type(w) == "number" then return w end
    end
    return fs:GetStringWidth() or 0
end

local function Dress(fs, face, text, ink)
    if UI.BookFont then UI.BookFont(fs, face[1], face[2]) end
    fs:SetShadowColor(0, 0, 0, 0)
    ink = ink or TP.ink
    fs:SetTextColor(ink[1], ink[2], ink[3])
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    fs:SetWidth(TP.width - 2 * TP.pad[1])
    fs:SetText(text)
end

-- =========================================================
-- Where it stands: beside its owner on the anchor's side (below it in
-- the window's upper half, above it in the lower half, by default), then
-- kept inside the window, all in the window's own coordinates
-- =========================================================
local SIDES = {
    ANCHOR_RIGHT = "right", ANCHOR_LEFT = "left",
    ANCHOR_TOP = "above", ANCHOR_TOPLEFT = "above", ANCHOR_TOPRIGHT = "above",
    ANCHOR_BOTTOM = "below", ANCHOR_BOTTOMLEFT = "below", ANCHOR_BOTTOMRIGHT = "below",
}

function Tip.Place(f, anchor, side)
    local map = UI.wayMap and UI.wayMap.Frame and UI.wayMap.Frame()
    local box = (UI.frame and UI.frame.IsVisible and UI.frame:IsVisible() and UI.frame)
        or (map and map.IsVisible and map:IsVisible() and map) or UI.frame
    local bs = (box.GetEffectiveScale and box:GetEffectiveScale()) or 1
    if bs <= 0 then bs = 1 end
    local k = ((anchor.GetEffectiveScale and anchor:GetEffectiveScale()) or bs) / bs
    local L, B = box:GetLeft() or 0, box:GetBottom() or 0
    local W, H = box:GetWidth() or 0, box:GetHeight() or 0
    -- the owner's box, from the window's bottom left
    local al, ar = (anchor:GetLeft() or 0) * k - L, (anchor:GetRight() or 0) * k - L
    local at, ab = (anchor:GetTop() or 0) * k - B, (anchor:GetBottom() or 0) * k - B
    local tw, th = f:GetWidth() or 0, f:GetHeight() or 0
    local gap, top = 4, H - (box == UI.frame and TOP_BAR or 8)
    local roomBelow = ab - gap - gap >= th
    local roomAbove = top - gap - (at + gap) >= th
    local roomRight = W - gap - (ar + gap) >= tw
    local roomLeft = al - gap - gap >= tw
    if not side then
        side = (roomBelow and "below") or (roomRight and "right") or (roomLeft and "left") or (roomAbove and "above") or "below"
    elseif side == "above" and not roomAbove then
        side = (roomBelow and "below") or (roomRight and "right") or (roomLeft and "left") or "below"
    end
    local x, y      -- the tooltip's top left
    if side == "right" or side == "left" then
        x = (side == "right") and (ar + gap) or (al - gap - tw)
        if x + tw > W - gap then x = al - gap - tw end
        if x < gap then x = ar + gap end
        y = at
    else
        x = (al + ar) / 2 - tw / 2
        y = (side == "below") and (ab - gap) or (at + gap + th)
        if side == "above" and y > top - gap then y = ab - gap end
        if side == "below" and y - th < gap then y = at + gap + th end
    end
    local minX, maxX = gap, math.max(gap, W - gap - tw)
    local minY, maxY = gap + th, math.max(gap + th, top - gap)
    local sw = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    local sh = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
    if sw > 0 and sh > 0 and UIParent.GetEffectiveScale then
        local ps = UIParent:GetEffectiveScale() or 1
        local ratio = ps / bs
        local scrL, scrR = 4 * ratio - L, (sw - 4) * ratio - L
        local scrB, scrT = 4 * ratio - B, (sh - 4) * ratio - B
        minX = math.max(minX, scrL)
        maxX = math.min(maxX, math.max(minX, scrR - tw))
        minY = math.max(minY, scrB + th)
        maxY = math.min(maxY, math.max(minY, scrT))
    end
    x = math.max(minX, math.min(maxX, x))
    y = math.max(minY, math.min(maxY, y))
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", box, "BOTTOMLEFT", x, y)
    return side
end

-- =========================================================
-- Show and hide
-- =========================================================
local function InWindow(f)
    local box = UI.frame
    -- (0.8.3 test: the way map is a window of its own, on paper too)
    local map = UI.wayMap and UI.wayMap.Frame and UI.wayMap.Frame()
    local boxOn = box and box.IsVisible and box:IsVisible()
    local mapOn = map and map.IsVisible and map:IsVisible()
    if not (boxOn or mapOn) then return false end
    if not (f and f.IsVisible and f:IsVisible()) then return false end
    -- (a frame of the window: one of its own, at any depth)
    local p, n = f, 0
    while p and n < 40 do
        if (boxOn and p == box) or (mapOn and p == map) then return true end
        p = p.GetParent and p:GetParent() or nil
        n = n + 1
    end
    return false
end

local TOP_ANCHORS = { ANCHOR_TOP = true, ANCHOR_TOPLEFT = true, ANCHOR_TOPRIGHT = true }
function Tip.GameAnchor(anchor, preferred)
    local sw = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 1600
    local sh = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 900
    local ps = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    local as = (anchor and anchor.GetEffectiveScale and anchor:GetEffectiveScale()) or ps
    local cx, cy = nil, nil
    if anchor and anchor.GetCenter then cx, cy = anchor:GetCenter() end
    local x = cx and (cx * as / ps) or (sw / 2)
    local y = cy and (cy * as / ps) or (sh / 2)
    if preferred and not TOP_ANCHORS[preferred] then
        if preferred == "ANCHOR_RIGHT" and x > sw * 0.72 then return "ANCHOR_LEFT" end
        if preferred == "ANCHOR_LEFT" and x < sw * 0.28 then return "ANCHOR_RIGHT" end
        return preferred
    end
    if y < sh * 0.22 then return (x > sw * 0.65) and "ANCHOR_LEFT" or "ANCHOR_RIGHT" end
    return (x > sw * 0.65) and "ANCHOR_BOTTOMLEFT" or "ANCHOR_BOTTOMRIGHT"
end

local function GameTip(owner, anchor, title, ...)
    if not GameTooltip then return end
    GameTooltip:SetOwner(anchor, Tip.GameAnchor(anchor, owner.tipAnchor))
    if GameTooltip.SetClampedToScreen then pcall(GameTooltip.SetClampedToScreen, GameTooltip, true) end
    GameTooltip:SetText(title or "", 1, 1, 1)
    for i = 1, select("#", ...) do
        local l = select(i, ...)
        if l and l ~= "" then GameTooltip:AddLine(l, 0.82, 0.82, 0.82, true) end
    end
    GameTooltip:Show()
end

function UI.Tooltip(owner, title, ...)
    -- 1.1.1: proof for the logout: every tooltip shown, once per title, with how many lines it carries
    if ns.Debug then
        Tip.seen = Tip.seen or {}
        local key = ns.StripColors and ns.StripColors(tostring(title or "")) or tostring(title or "")
        if not Tip.seen[key] then
            Tip.seen[key] = true
            ns.Debug("ui", string.format("tooltip shown: %s, %d extra lines", key, select("#", ...)))
        end
    end
    local anchor = owner.tipOwner or owner
    if not InWindow(anchor) then return GameTip(owner, anchor, title, ...) end
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
    local f = Slip()
    local pad, inner = TP.pad, TP.width - 2 * TP.pad[1]
    -- the title, all in ink
    local head = ns.StripColors and ns.StripColors(tostring(title or "")) or tostring(title or "")
    -- (the title as the Journal's headings: its red ink)
    Dress(f.title, TP.title, head, UI.PAPER and UI.PAPER.head)
    local w = (head ~= "") and Natural(f.title) or 0
    local n = 0
    for i = 1, select("#", ...) do
        local text = select(i, ...)
        if text and text ~= "" then
            n = n + 1
            local fs = Line(f, n)
            Dress(fs, TP.body, Tip.Ink(text))
            w = math.max(w, Natural(fs))
        end
    end
    for i = n + 1, #f.lines do f.lines[i]:Hide() end
    -- as wide as its longest line, wrapped at the widest
    w = math.min(inner, math.max(40, w + 1))
    local y = pad[2]
    local prev
    for i, fs in ipairs({ f.title, unpack(f.lines, 1, n) }) do
        fs:SetWidth(w)
        fs:ClearAllPoints()
        if i == 1 and head == "" then
            fs:Hide()
        else
            fs:SetPoint("TOPLEFT", f, "TOPLEFT", pad[1], -y)
            fs:Show()
            y = y + (fs:GetStringHeight() or 12) + TP.gap
            prev = fs
        end
    end
    f:SetSize(w + 2 * pad[1], y - (prev and TP.gap or 0) + pad[2])
    local side = Tip.Place(f, anchor, SIDES[owner.tipAnchor or ""])
    f:Show()
    Tip.owner = owner
    Tip.shown = Tip.shown + 1
    local note = string.format("%dx%d, %s, %s", math.floor((f:GetWidth() or 0) + 0.5), math.floor((f:GetHeight() or 0) + 0.5),
        tostring(side), (UI.BookFontRefused and UI.BookFontRefused(TP.title[1])) and "game font" or tostring(TP.title[1]))
    if Tip.said ~= note and Tip.shown <= 3 then
        Tip.said = note
        ns.Debug("ui", "paper tooltip: " .. note)
    end
    -- 1.1.1: where it really stood against what it points at, once per
    -- pointed-at thing, so a tooltip over its own label shows in the log
    local key = tostring(owner.def and owner.def.label or head) .. "|" .. tostring(math.floor((anchor:GetLeft() or 0) + 0.5))
    Tip.seen = Tip.seen or {}
    if not Tip.seen[key] and ns.Debug then
        Tip.seen[key] = true
        local function R(fr)
            local ok, v = pcall(function()
                return string.format("%d,%d-%d,%d", math.floor((fr:GetLeft() or 0) + 0.5), math.floor((fr:GetBottom() or 0) + 0.5),
                    math.floor((fr:GetRight() or 0) + 0.5), math.floor((fr:GetTop() or 0) + 0.5))
            end)
            return ok and v or "?"
        end
        local overlap = "?"
        pcall(function()
            overlap = (f:GetLeft() < anchor:GetRight() and f:GetRight() > anchor:GetLeft()
                and f:GetBottom() < anchor:GetTop() and f:GetTop() > anchor:GetBottom()) and "COVERS" or "clear"
        end)
        ns.Debug("ui", string.format("paper tooltip over %s: title %s, side %s, tip %s, pointed-at %s, %s",
            tostring(type(owner.def and owner.def.label) == "string" and owner.def.label or head ~= "" and head or "(tag)"),
            head ~= "" and "shown" or "none", tostring(side), R(f), R(anchor), overlap))
    end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("paper tooltip", "shown") end
end

function UI.HideTooltip()
    if Tip.frame then Tip.frame:Hide() end
    Tip.owner = nil
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
end

-- 1.0.1 (the author 5 Dec: "hover on items without showing full replacement and
-- just the item info"): an item's own tooltip in a tooltip of our own, so
-- the game's side-by-side comparison with what you wear never opens (the
-- player's own compare setting is left alone). extra: grey lines under it.
-- Returns the tooltip, or nil when the game would not show the link.
-- (19 Dec) Inside the book reader an item is told on our own parchment
-- slip, never on the game's dark tooltip: its name and the grey lines under
-- it. A reader registers its frames here (UI.PaperItemRoot); anything under
-- one of them takes the slip.
UI.paperItemRoots = UI.paperItemRoots or {}
function UI.PaperItemRoot(frame) if frame then UI.paperItemRoots[frame] = true end end
local function UnderPaperRoot(owner)
    local p = owner
    for _ = 1, 16 do
        if type(p) ~= "table" then return false end
        if UI.paperItemRoots[p] then return true end
        p = p.GetParent and p:GetParent()
    end
    return false
end
function UI.PaperItemTip(owner, link, extra, name)
    name = name or (type(link) == "string" and link:match("|h%[(.-)%]|h")) or (type(link) == "string" and link:match("%[(.-)%]"))
    if not name or name == "" then return nil end
    local lines = {}
    for _, l in ipairs(type(extra) == "table" and extra or {}) do lines[#lines + 1] = l end
    UI.Tooltip(owner, name, unpack(lines))
    Tip.paperItem = true
    return Tip.frame or true
end
function UI.ItemTip(owner, anchor, link, extra)
    if not (link and CreateFrame) then return nil end
    if UnderPaperRoot(owner) then return UI.PaperItemTip(owner, link, extra) end
    if not UI.itemTip then
        local ok, tip = pcall(CreateFrame, "GameTooltip", "RetoldItemTip", UIParent, "GameTooltipTemplate")
        if not ok or not tip then return nil end
        tip:SetFrameStrata("TOOLTIP")
        UI.itemTip = tip
    end
    local tip = UI.itemTip
    tip:SetOwner(owner, Tip.GameAnchor(owner, anchor or "ANCHOR_RIGHT"))
    if tip.SetClampedToScreen then pcall(tip.SetClampedToScreen, tip, true) end
    if not pcall(tip.SetHyperlink, tip, link) then tip:Hide() return nil end
    for _, l in ipairs(type(extra) == "table" and extra or {}) do tip:AddLine(l, 0.62, 0.62, 0.62, true) end
    tip:Show()
    return tip
end
function UI.HideItemTip()
    if UI.itemTip then UI.itemTip:Hide() end
    if Tip.paperItem then
        Tip.paperItem = nil
        UI.HideTooltip()
    end
end
