local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE BOOKCASE'S PLACES (Build 6A: the helpers the bookcase files kept of
-- the old room, UI_Room.lua). Places are shares of the window, kept through
-- every resize:
--   R.Size() / R.Unit()            the holder's size, one step of scale
--   R.Place(frame, rect) / R.PlaceAround(frame, cx, cy, size)
--   R.Steady(tex)                  a picture that never slips by a pixel
--   R.Painted(parent, rect, files, name, ...)   a picture by day and by night
--   R.Ground(owner, kind, target)  a soft contact shadow under a piece
--   R.LedgerRect()                 where the Library's close-up lies
-- The light they take is UI_StudyLight.lua's (R.Shade, R.Tint).
-- =========================================================
local R = UI.room
local T = UI.ROOM_THEME
if not (R and T) then return end
R.placed, R.pictures = R.placed or {}, R.pictures or { n = 0, bad = {} }

function R.Size()
    local w, h = R.frame:GetWidth() or 0, R.frame:GetHeight() or 0
    if w < 10 or h < 10 then w, h = UI.DEFAULT_W - 2, UI.DEFAULT_H - 2 end
    return w, h
end

-- One step of the room's own scale (1 at the default window width)
function R.Unit()
    local w = R.Size()
    return w / (UI.DEFAULT_W - 2)
end

local function Put(frame, rect)
    local w, h = R.Size()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", R.frame, "TOPLEFT", rect[1] * w, -rect[2] * h)
    frame:SetSize(math.max(1, rect[3] * w), math.max(1, rect[4] * h))
end

-- 0.8.2: a picture laid over the painting is not pulled to whole screen
-- pixels: it sits exactly on its share of the painting (which is not
-- pulled either), so the two never slip against each other by a pixel
-- while the window changes size
function R.Steady(tex)
    if tex.SetSnapToPixelGrid then pcall(tex.SetSnapToPixelGrid, tex, false) end
    if tex.SetTexelSnappingBias then pcall(tex.SetTexelSnappingBias, tex, 0) end
end

function R.Place(frame, rect)
    table.insert(R.placed, { frame = frame, rect = rect })
    Put(frame, rect)
end

-- A square of `size` (a share of the width) around a middle point
function R.PlaceAround(frame, cx, cy, size)
    table.insert(R.placed, { frame = frame, around = { cx, cy, size } })
    local w, h = R.Size()
    frame:ClearAllPoints()
    frame:SetSize(size * w, size * w)
    frame:SetPoint("CENTER", R.frame, "TOPLEFT", cx * w, -cy * h)
end

function R.Reflow()
    local w, h = R.Size()
    for _, p in ipairs(R.placed) do
        if p.rect then
            Put(p.frame, p.rect)
        else
            p.frame:ClearAllPoints()
            p.frame:SetSize(p.around[3] * w, p.around[3] * w)
            p.frame:SetPoint("CENTER", R.frame, "TOPLEFT", p.around[1] * w, -p.around[2] * h)
        end
    end
end
UI.AddReflow(function() R.Reflow() end)

-- A picture of the room, kept in the session report when it is missing
local function Load(tex, file, name)
    local ok, res = pcall(tex.SetTexture, tex, file)
    -- (as far as the client tells: SetTexture says false, or the texture
    -- holds nothing. 0.8.1 last test: not by GetTextureFileID, which is 0
    -- for an addon's own picture on Forever, so every picture read as
    -- missing while the room showed)
    local held = true
    if tex.GetTexture then
        local okT, got = pcall(tex.GetTexture, tex)
        if okT and got == nil then held = false end
    end
    local good = ok and res ~= false and held
    local P = R.pictures
    P.n = P.n + 1
    if not good then P.bad[#P.bad + 1] = name end
    if ns.SelfCheckNote then
        ns.SelfCheckNote("room pictures", string.format("%d of %d loaded", P.n - #P.bad, P.n)
            .. (#P.bad > 0 and (", missing: " .. table.concat(P.bad, ", ")) or ""))
    end
    if not good then ns.Debug("warn", "room picture missing: " .. name) end
    return good
end

-- A part of the painting by day and by night (files.day, files.night),
-- on `parent` at rect (nil: all of it); the night one's strength follows
-- the light. Returns the pair.
-- (0.8.3: `sub` raises its draw sublevel, `anchor` is the frame it fills
-- when it is not the parent: a piece drawn in the painting's own layer)
function R.Painted(parent, rect, files, name, layer, sub, anchor)
    local pair = {}
    for i, when in ipairs({ "day", "night" }) do
        local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, (sub or 0) + i)
        if rect then R.Place(t, rect) else t:SetAllPoints(anchor or parent) end
        R.Steady(t)
        Load(t, files[when], (name or "painting") .. " " .. when)
        pair[when] = t
    end
    pair.night:SetAlpha(R.night or 0)
    R.OnMix(function(night) pair.night:SetAlpha(night) end)
    return pair
end

-- =========================================================
-- 0.8.2: a contact shadow under a piece laid over the painting (the
-- theme's `ground`: the soft round blot, in black), so nothing floats.
-- kind: its entry in ground (x and y shift as shares of the piece's
-- width and height, how much wider and taller, how dark; the light comes
-- from the window and the fire, so shadows fall left and down). It is
-- drawn on `owner` under its picture and follows its size.
-- =========================================================
function R.Ground(owner, kind, target)
    local G = T.ground and T.ground[kind]
    if not owner or not G then return nil end
    target = target or owner
    local t = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
    t:SetTexture(T.ground.file)
    t:SetVertexColor(0, 0, 0, G[5])
    R.Steady(t)
    local function Fit()
        local w, h = target:GetWidth() or 0, target:GetHeight() or 0
        local gw, gh = w * G[3], h * G[4]
        t:ClearAllPoints()
        t:SetSize(math.max(1, gw), math.max(1, gh))
        t:SetPoint("CENTER", target, "CENTER", G[1] * w, -G[2] * h)
    end
    Fit()
    target:HookScript("OnSizeChanged", Fit)
    R.grounded = (R.grounded or 0) + 1
    if ns.SelfCheckNote then ns.SelfCheckNote("room contact shadows", R.grounded .. " pieces") end
    return t
end

-- =========================================================
-- Where the Library's close-up lies (it opened where the old room's
-- ledger lay): its left, top, right and bottom gaps (pixels) and its
-- ribbon's size, in the middle of the room with room above for the ribbon
-- =========================================================
local L = T.leaf
local FR = L.frame
-- the ribbon's size at this room width
local function RibbonSize(w)
    local rw = math.floor(math.max(FR.ribbonMin, math.min(FR.ribbonMax, w * FR.ribbonShare)) + 0.5)
    return rw, math.floor(rw / FR.aspect + 0.5)
end

-- Where the open ledger lies in the room: its left, top, right and
-- bottom gaps (pixels) and its ribbon's size. The ledger keeps its own
-- shape, in the middle of the room, with room above it for the
-- ribbon. (0.8.3: the Library's close-up shelf opens in the same place,
-- UI_ShelfClose.lua)
function R.LedgerRect()
    local w, h = R.Size()
    local J = UI.PAPER.journal
    local l, t = L.margin[1] * w, L.margin[2] * h
    local r, b = l, L.margin[2] * h + (R.leafFoot or 0)
    local rw, rh = RibbonSize(w)
    t = math.max(t, rh - FR.lap + 2)
    local bw, bh = w - l - r, h - t - b
    local fw = math.min(bw, bh * J.aspect)
    local fh = fw / J.aspect
    l, r = l + (bw - fw) / 2, r + (bw - fw) / 2
    t, b = t + (bh - fh) / 2, b + (bh - fh) / 2
    return l, t, r, b, rw, rh
end

function R.LedgerRect()
    local w, h = R.Size()
    local J = UI.PAPER.journal
    local l, t = L.margin[1] * w, L.margin[2] * h
    local r, b = l, L.margin[2] * h
    local rw, rh = RibbonSize(w)
    t = math.max(t, rh - FR.lap + 2)
    local bw, bh = w - l - r, h - t - b
    local fw = math.min(bw, bh * J.aspect)
    local fh = fw / J.aspect
    l, r = l + (bw - fw) / 2, r + (bw - fw) / 2
    t, b = t + (bh - fh) / 2, b + (bh - fh) / 2
    return l, t, r, b, rw, rh
end

-- Build 6B: the old room's pictures folder is gone; what the study and the
-- Library still draw moved to Media/Shelf, Media/FX and Media/Paper (the
-- theme writes each path once). A wrong path draws a green box in the game
-- and nothing in the tests, so once a login every picture the theme names
-- (and each place stamp) is set on one hidden texture and the self-check
-- keeps "moved pictures: N of M loaded" with any that did not load, as far
-- as the client tells (SetTexture says false, or the texture holds nothing).
function R.ProveMovedPictures()
    local files, seen = {}, {}
    local function Add(f)
        if type(f) == "string" and f:lower():find("%.png$") and not seen[f] then seen[f] = true files[#files + 1] = f end
    end
    local function Walk(t, depth)
        if depth > 6 then return end
        for _, v in pairs(t) do
            if type(v) == "table" then Walk(v, depth + 1) else Add(v) end
        end
    end
    Walk(T, 0)
    local SS = T.spineStamp
    if SS and SS.stamps then
        local names = {}
        for _, n in pairs(SS.places or {}) do names[n] = true end
        if SS.other then names[SS.other] = true end
        for n in pairs(names) do Add(SS.stamps .. n .. ".png") end
    end
    Add("Interface\\AddOns\\Retold\\Media\\Shelf\\contact.png")
    Add("Interface\\AddOns\\Retold\\Media\\Paper\\wax-button.png")
    table.sort(files)
    R.proofTex = R.proofTex or (R.frame and R.frame:CreateTexture(nil, "BACKGROUND"))
    local tex = R.proofTex
    if not tex then return nil end
    tex:Hide()
    local bad = {}
    for _, f in ipairs(files) do
        local ok, res = pcall(tex.SetTexture, tex, f)
        local held = true
        if tex.GetTexture then
            local okT, got = pcall(tex.GetTexture, tex)
            if okT and got == nil then held = false end
        end
        if not (ok and res ~= false and held) then bad[#bad + 1] = (f:match("Media\\(.+)$") or f) end
    end
    pcall(tex.SetTexture, tex, nil)
    local line = string.format("%d of %d loaded (Shelf, FX, Paper)", #files - #bad, #files)
        .. (#bad > 0 and (", missing: " .. table.concat(bad, ", ")) or "")
    R.movedProof = line
    if ns.SelfCheckNote then ns.SelfCheckNote("moved pictures", line) end
    if ns.Debug then ns.Debug(#bad > 0 and "warn" or "ui", "moved pictures: " .. line) end
    return line, #bad
end
ns.On("PLAYER_ENTERING_WORLD", function()
    if R.movedDone then return end
    R.movedDone = true
    if C_Timer and C_Timer.After then C_Timer.After(4, function() pcall(R.ProveMovedPictures) end) else pcall(R.ProveMovedPictures) end
end)
