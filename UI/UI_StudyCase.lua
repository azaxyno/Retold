local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE NEW STUDY'S BOOKCASE (1.4, package 3A).
-- The newest 36 group adventures that are books (ns.CaseBooks,
-- Stories/ShelfFind.lua) stand as spines in A.SpineRect(row 1-3, i 1-12),
-- newest at the top left. A spine is strictly upright: leather (fix round 1:
-- the old bookcase's hand-painted pale vellum spine, C.SpineArt, drained of
-- its own colour and tinted with the cover's colour held to a muted leather,
-- C.Tint, and darkened with the room's light), a soft dark shade at its top
-- and sides so it sits in the shelf's shadow, two thin dull-gold bands, and
-- its place's stamp (UI.shelf.PlaceStamp, UI_SpineStamp.lua). No lettering: a spine is about 20 units wide. Under
-- the mouse it lifts 4 units and a brass plate (plate-brass) shows its title
-- in the game's own text, kept inside the window's own edges. A click opens
-- that adventure on the open book (UI.OpenTale). Fewer books leave places
-- empty; no books leave the case bare, with no hint.
-- Self-check: "study spines" (count, picture, shade, three sample tints,
-- the light), "click landed" (one spine is watched).
-- =========================================================
local ST = UI.study
if not ST then return end
local A = ns.Art
local C = { spines = {} }
ST.case_ = C

C.MOST = (A.SHELF_ROWS and #A.SHELF_ROWS or 3) * (A.SPINES_PER_ROW or 12)
C.LIFT = 4
C.GOLD = { 0.80, 0.64, 0.30 }        -- the place stamp
C.BAND = { 0.56, 0.45, 0.24, 0.85 }  -- the two bands: dull gold
-- the leather every cover's colour is pulled toward, how far, the most
-- colour a spine keeps (saturation), and how the room's light darkens it
C.LEATHER = { 0.40, 0.27, 0.17 }
C.PULL = 0.25
C.SAT = 0.35
C.LIGHT = { day = 1.00, dusk = 0.84, night = 0.66 }
-- the pale picture is about 0.6 bright: the tint is lifted to make up for it
C.LIFT_TINT = 1.5
-- the shade: its top share of the spine and its side share, and how dark
C.SHADE_TOP, C.SHADE_SIDE = 0.30, 0.28
C.SHADE_A = { top = 0.60, side = 0.45 }

-- ---------------------------------------------------------
-- The one door to the spine picture: the old bookcase's palest straight
-- spine (vellum), so the tint is the book's and not the picture's
-- ---------------------------------------------------------
C.ART_NAME = "spine-07.png"
function C.SpineArt()
    if C.art ~= nil then return C.art or nil, C.ART_NAME end
    C.art = false
    local T = UI.ROOM_THEME
    for _, sp in ipairs((T and T.spines) or {}) do
        if type(sp.file) == "string" and sp.file:sub(-#C.ART_NAME) == C.ART_NAME then C.art = sp.file break end
    end
    if not C.art then C.art = "Interface\\AddOns\\Retold\\Media\\Shelf\\" .. C.ART_NAME end
    return C.art, C.ART_NAME
end

-- the cover's colour as muted leather in this light (each 0 to 1)
function C.Tint(r, g, b, light)
    r, g, b = tonumber(r) or 0.36, tonumber(g) or 0.16, tonumber(b) or 0.10
    -- pulled toward leather, then the saturation capped (each channel
    -- drawn toward the colour's brightest)
    local L, p = C.LEATHER, C.PULL
    r, g, b = r + (L[1] - r) * p, g + (L[2] - g) * p, b + (L[3] - b) * p
    local mx, mn = math.max(r, g, b), math.min(r, g, b)
    local sat = mx > 0 and (mx - mn) / mx or 0
    if sat > C.SAT then
        local k = C.SAT / sat
        r, g, b = mx - (mx - r) * k, mx - (mx - g) * k, mx - (mx - b) * k
    end
    local f = (C.LIGHT[light or "day"] or 1) * C.LIFT_TINT
    local function c(v) return math.max(0, math.min(1, v * f)) end
    return c(r), c(g), c(b)
end

-- the leather a story is bound in (its cover's colour, as the shelf has it)
function C.Leather(st)
    local B = UI.storyBook
    if B and B.SpineOf and B.LeatherOf then
        local ok, r, g, b = pcall(function()
            local sp = B.SpineOf(st)
            return B.LeatherOf(sp.color)
        end)
        if ok and tonumber(r) and tonumber(g) and tonumber(b) then return r, g, b end
    end
    return 0.36, 0.16, 0.10
end

function C.Title(st)
    local t = ""
    if ns.BookFacts then
        local ok, facts = pcall(ns.BookFacts, st)
        if ok and type(facts) == "table" then t = tostring(facts.title or "") end
    end
    if t == "" then t = tostring(st and st.title or "") end
    t = t:gsub("||", "|")
    if ns.StripColors then t = ns.StripColors(t) end
    t = t:gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
    if t == "" then t = "An adventure" end
    return t
end

-- ---------------------------------------------------------
-- The brass plate under the mouse
-- ---------------------------------------------------------
local plate = CreateFrame("Frame", nil, ST.top)
plate:SetFrameLevel(ST.LEVEL + ST.LEVELS.top + 2)
if plate.EnableMouse then plate:EnableMouse(false) end
plate:Hide()
plate.back = plate:CreateTexture(nil, "BACKGROUND")
plate.back:SetAllPoints(plate)
plate.back:SetColorTexture(0.42, 0.32, 0.14, 1)
plate.art = plate:CreateTexture(nil, "ARTWORK")
plate.art:SetAllPoints(plate)
do
    local _, level = A.Place(plate.art, "study", "plate-brass")
    plate.artLevel = level
    ST.levels["study.plate-brass"] = level
    plate.back:SetShown(level ~= "art")
end
plate.text = UI.BookText(plate, "OVERLAY", "body", 12)
plate.text:SetPoint("CENTER", plate, "CENTER", 0, 0)
plate.text:SetJustifyH("CENTER")
plate.text:SetWordWrap(false)
plate.text:SetTextColor(0.20, 0.12, 0.05)
plate.text:SetShadowOffset(0, 0)
do
    local file, size, flags = plate.text:GetFont()
    if file and (tonumber(size) or 0) < 13 then pcall(plate.text.SetFont, plate.text, file, 13, flags) end
end
ns.WatchFrame(plate, "study spine plate")
C.plate = plate

-- the plate over a spine: as wide as its title, never under 3 to 1 (the
-- painting's own shape), kept inside the room's edges
function C.ShowPlate(b)
    local title = C.Title(b.story)
    plate.text:SetText(title)
    local w, h = ST.Size()
    local ph = math.max(26, math.floor(h * 0.045 + 0.5))
    local tw = tonumber(plate.text:GetStringWidth()) or 0
    local pw = math.max(ph * 3, tw + ph * 1.4)
    pw = math.min(pw, w - 8)
    plate:SetSize(pw, ph)
    local r = b.rect
    local cx = (r[1] + r[3] / 2) * w
    local x = math.max(4, math.min(cx - pw / 2, w - pw - 4))
    local y = r[2] * h - C.LIFT - ph - 4
    if y < 4 then y = (r[2] + r[4]) * h + 4 end
    plate:ClearAllPoints()
    plate:SetPoint("TOPLEFT", ST.frame, "TOPLEFT", x, -y)
    plate:Show()
    C.plateAt = { x = x, y = y, w = pw, h = ph, room = w }
    if ns.SelfCheckNote then
        ns.SelfCheckNote("study spine plate", string.format("%dx%d at %d,%d of %d wide (%s)", math.floor(pw + 0.5), math.floor(ph + 0.5),
            math.floor(x + 0.5), math.floor(y + 0.5), math.floor(w + 0.5), x >= 0 and x + pw <= w and "inside" or "OUTSIDE"))
    end
end

-- ---------------------------------------------------------
-- A spine
-- ---------------------------------------------------------
-- a soft dark shade: black from alpha `a1` (left or bottom) to `a2` (right
-- or top); "gradient" when the game shades it, "flat" when it can't (then
-- one even, lighter shade)
function C.Shade(t, orient, a1, a2)
    t:SetColorTexture(1, 1, 1, 1)
    local ok = false
    if t.SetGradient and CreateColor then
        ok = pcall(t.SetGradient, t, orient, CreateColor(0, 0, 0, a1), CreateColor(0, 0, 0, a2))
    end
    if not ok and t.SetGradientAlpha then
        ok = pcall(t.SetGradientAlpha, t, orient, 0, 0, 0, a1, 0, 0, 0, a2)
    end
    if not ok then t:SetColorTexture(0, 0, 0, math.max(a1, a2) * 0.5) end
    C.shadeKind = ok and "gradient" or "flat"
    return C.shadeKind
end

local function Band(body, at)
    local t = body:CreateTexture(nil, "ARTWORK", nil, 2)
    t:SetColorTexture(C.BAND[1], C.BAND[2], C.BAND[3], C.BAND[4])
    t.at = at
    return t
end

local function Lay(b)
    local body = b.body
    local w, h = b:GetWidth() or 0, b:GetHeight() or 0
    local edge = math.max(1, math.floor(w * 0.12 + 0.5))
    local side = math.max(1, math.floor(w * C.SHADE_SIDE + 0.5))
    b.edgeL:SetWidth(side)
    b.edgeR:SetWidth(side)
    b.shadeTop:SetHeight(math.max(1, math.floor(h * C.SHADE_TOP + 0.5)))
    for _, t in ipairs(b.bands) do
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", body, "TOPLEFT", edge, -math.floor(h * t.at + 0.5))
        t:SetPoint("TOPRIGHT", body, "TOPRIGHT", -edge, -math.floor(h * t.at + 0.5))
        t:SetHeight(math.max(1, math.floor(h * 0.014 + 0.5)))
    end
    local s = math.max(4, math.floor(w * 0.78 + 0.5))
    b.stamp:SetSize(s, s)
    b.stamp:ClearAllPoints()
    b.stamp:SetPoint("CENTER", body, "TOP", 0, -math.floor(h * 0.58 + 0.5))
end

local function Lift(b, on)
    b.body:ClearAllPoints()
    b.body:SetPoint("TOPLEFT", b, "TOPLEFT", 0, on and C.LIFT or 0)
    b.body:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, on and C.LIFT or 0)
    b.lifted = on and true or false
end

local function Spine(k)
    local b = C.spines[k]
    if b then return b end
    b = CreateFrame("Button", nil, ST.spines)
    b:SetFrameLevel(ST.spines:GetFrameLevel())
    b:RegisterForClicks("LeftButtonUp")
    local body = CreateFrame("Frame", nil, b)
    body:SetFrameLevel(b:GetFrameLevel())
    if body.EnableMouse then body:EnableMouse(false) end
    body:Show()
    b.body = body
    Lift(b, false)
    b.leather = body:CreateTexture(nil, "BACKGROUND")
    b.leather:SetAllPoints(body)
    do
        local file = C.SpineArt()
        local ok = pcall(b.leather.SetTexture, b.leather, file)
        if ok and b.leather.SetDesaturated then b.desat = pcall(b.leather.SetDesaturated, b.leather, true) end
        if not ok then b.leather:SetColorTexture(1, 1, 1, 1) end
        b.artSet = ok
    end
    -- the shelf's shadow: the sides and the top, soft
    b.edgeL = body:CreateTexture(nil, "BORDER")
    b.edgeL:SetPoint("TOPLEFT", body, "TOPLEFT")
    b.edgeL:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT")
    b.edgeR = body:CreateTexture(nil, "BORDER")
    b.edgeR:SetPoint("TOPRIGHT", body, "TOPRIGHT")
    b.edgeR:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT")
    b.shadeTop = body:CreateTexture(nil, "BORDER", nil, 1)
    b.shadeTop:SetPoint("TOPLEFT", body, "TOPLEFT")
    b.shadeTop:SetPoint("TOPRIGHT", body, "TOPRIGHT")
    b.shade = C.Shade(b.edgeL, "HORIZONTAL", C.SHADE_A.side, 0)
    C.Shade(b.edgeR, "HORIZONTAL", 0, C.SHADE_A.side)
    C.Shade(b.shadeTop, "VERTICAL", 0, C.SHADE_A.top)
    b.bands = { Band(body, 0.09), Band(body, 0.87) }
    b.stamp = body:CreateTexture(nil, "ARTWORK", nil, 3)
    b.stamp:SetVertexColor(C.GOLD[1], C.GOLD[2], C.GOLD[3])
    b:HookScript("OnSizeChanged", function() Lay(b) end)
    b:SetScript("OnEnter", function(self)
        Lift(self, true)
        C.ShowPlate(self)
    end)
    b:SetScript("OnLeave", function(self)
        Lift(self, false)
        plate:Hide()
    end)
    b:SetScript("OnClick", function(self)
        local st = self.story
        if not st then return end
        plate:Hide()
        Lift(self, false)
        local ok, opened = pcall(UI.OpenTale, st.id)
        if not ok then ns.Debug("error", "study spine: " .. tostring(opened)) end
        ns.Debug("ui", "study spine: " .. tostring(st.id) .. (ok and opened and " opened" or " did not open"))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("study spine opened", ok and opened and "yes" or "no") end
    end)
    if UI.WatchClick then UI.WatchClick(b, "study spine " .. k) end
    -- (Build 2) the spine under the pointer lights too: its own leather laid
    -- over itself, warmed (ST.Warm, after the scripts so its hook stays)
    if ST.Warm then b.warm = ST.Warm(b, b.leather, "study spine " .. k) end
    b:Hide()
    ns.WatchFrame(b, "study spine")
    C.spines[k] = b
    return b
end

local function Dress(b, st)
    b.story = st
    b.cover = { C.Leather(st) }
    C.Light(b)
    local S = UI.shelf
    local file
    if S and S.PlaceStamp then
        local ok, f = pcall(S.PlaceStamp, st)
        if ok then file = f end
    end
    if file then
        b.stamp:SetTexture(file)
        b.stamp:Show()
    else
        b.stamp:Hide()
    end
    Lay(b)
end

-- the tint of one spine in the room's light now
function C.Light(b, light)
    light = light or ST.light or "day"
    local c = b.cover or { 0.36, 0.16, 0.10 }
    local r, g, bl = C.Tint(c[1], c[2], c[3], light)
    b.leather:SetVertexColor(r, g, bl, 1)
    b.tint = { r, g, bl }
end

-- the k-th book's place: row 1 to 3, i 1 to 12, newest top left
function C.SpotOf(k)
    local per = A.SPINES_PER_ROW or 12
    local row = math.floor((k - 1) / per) + 1
    local i = (k - 1) % per + 1
    return A.SpineRect(row, i), row, i
end

function C.Sync()
    local list, total = {}, 0
    if ns.CaseBooks then
        local ok, l, t = pcall(ns.CaseBooks, C.MOST)
        if ok and type(l) == "table" then list, total = l, tonumber(t) or #l end
    end
    local n = math.min(#list, C.MOST)
    for k = 1, n do
        local rect = C.SpotOf(k)
        local b = Spine(k)
        if rect then
            b.rect = rect
            ST.Place(b, rect)
            Dress(b, list[k])
            Lift(b, false)
            b:Show()
        else
            b:Hide()
        end
    end
    for k = n + 1, #C.spines do
        C.spines[k]:Hide()
        C.spines[k].story = nil
    end
    if not (C.spines[1] and C.spines[1]:IsShown() and C.spines[1]:IsMouseOver()) then plate:Hide() end
    C.shown, C.total = n, total
    C.Log()
    return n, total
end

function C.Log()
    local first = "none"
    local b = C.spines[1]
    if (C.shown or 0) > 0 and b then
        local es, x, y = 1, 0, 0
        pcall(function()
            es = tonumber(b:GetEffectiveScale()) or 1
            x = tonumber(b:GetLeft()) or 0
            y = tonumber(b:GetTop()) or 0
        end)
        first = string.format("%d,%d %dx%d px", math.floor(x * es + 0.5), math.floor(y * es + 0.5),
            math.floor((b:GetWidth() or 0) * es + 0.5), math.floor((b:GetHeight() or 0) * es + 0.5))
    end
    local tints = {}
    for k = 1, math.min(C.shown or 0, #C.spines) do
        local sb = C.spines[k]
        if #tints < 3 and sb:IsShown() and sb.tint then
            local r, g, bl = sb.leather:GetVertexColor()
            tints[#tints + 1] = string.format("%.2f,%.2f,%.2f", tonumber(r) or -1, tonumber(g) or -1, tonumber(bl) or -1)
        end
    end
    local pic = "none"
    if b and (C.shown or 0) > 0 then
        local got = b.leather.GetTexture and b.leather:GetTexture()
        pic = (b.artSet and got ~= nil) and (C.ART_NAME .. (b.desat and " drained" or " NOT drained")) or "picture MISSING (plain)"
    end
    local line = string.format("%d shown of %d books, first %s, picture %s, shade %s, light %s, tints %s", C.shown or 0, C.total or 0, first,
        pic, tostring(C.shadeKind or "none"), tostring(ST.light or "?"), #tints > 0 and table.concat(tints, " / ") or "none")
    C.line = line
    if ns.SelfCheckNote then ns.SelfCheckNote("study spines", line) end
end

ST.OnShown(function() C.Sync() end)
ST.OnLight(function(light)
    for k = 1, #C.spines do
        local b = C.spines[k]
        if b:IsShown() then C.Light(b, light) end
    end
    if ST.frame:IsShown() and (C.shown or 0) > 0 then C.Log() end
end)
ST.OnLog(function() C.Log() end)
for _, sig in ipairs({ "shelfChanged", "storyAdded", "volumeChanged" }) do
    ns.Listen(sig, function() if ST.frame:IsShown() then C.Sync() end end)
end
