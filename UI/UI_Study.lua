local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE NEW STUDY (1.4 UI overhaul, wave 3, package 3A: the room).
-- One painted room fills the window (aspect 1.6). (Build 6A: the old room
-- and the switch that brought it back are gone.)
--
-- Layers, back to front, each a frame of UI.study.frame:
--   sky      the view through the window (UI_StudySky.lua)
--   weather  rain, fog or snow falling outside (UI_StudySky.lua)
--   room     room-day, room-dusk and room-night laid over each other
--   hearth   the fire and the two candle flames (UI_StudyHearth.lua)
--   keeps    the keepsakes on the mantel (UI_StudyHearth.lua)
--   spines   the bookcase's books (UI_StudyCase.lua)
--   desk     UI.study.desk: the lower half, the three desk-oak lights only
--            (package 3B fills it)
--   top      UI.study.top: the Pure Room View button and 3B's plates
--
-- For the desk (3B) and the other study files:
--   UI.study.Show()               the study, whatever stood in front of it
--   UI.study.Light()              "day", "dusk" or "night" now
--   UI.study.OnLight(fn)          fn(light, night, warm) when the light moves
--   UI.study.Place(frame, x, y, w, h)   keeps a frame on shares of the room
--   UI.study.OnPure(fn)           fn(on) when Pure Room View turns on or off
--   UI.study.Pure()               true while the desk is put away
--   UI.study.SetPure(on)          puts the desk away (true) or back
-- The light is the study's clock and seasons (UI.room.Mix and
-- UI.room.LightNow, UI_StudyLight.lua): never worked out again here.
--
-- Every picture comes through the art door (ns.Art.Place / PlaceAtRect,
-- UI_ArtSpaces.lua); every place from that file's tables.
-- Self-check: "study shown", "study layers", "pure room" (and the lines of
-- the other study files).
-- =========================================================
local A = ns.Art
local RM = UI.room
if not (A and RM and UI.frame) then return end

local ST = { placed = {}, lightHooks = {}, pureHooks = {}, pure = false, shown = {} }
UI.study = ST

local base = UI.frame:GetFrameLevel() or 40
-- (the levels the old room left: everything of the study, the desk's
-- pieces and plates too, stays at ST.MAX_LEVEL or under, so the open book
-- and the window's own pieces always lie in front of it)
ST.LEVEL = base + 17
ST.MAX_LEVEL = base + 29
-- each layer's level over ST.LEVEL
-- (Pass 1b: "frost" lies over the falling weather and under the room, so
-- every layer from the room up moved one level; the order is unchanged)
ST.LEVELS = { sky = 1, weather = 2, frost = 3, room = 4, hearth = 5, keeps = 6, spines = 7, desk = 8, top = 10 }

local f = CreateFrame("Frame", "RetoldStudy", UI.frame)
f:SetPoint("TOPLEFT", UI.frame, "TOPLEFT", 1, -1)
f:SetPoint("BOTTOMRIGHT", UI.frame, "BOTTOMRIGHT", -1, 1)
f:SetFrameLevel(ST.LEVEL)
f:Hide()
ST.frame = f
ns.WatchFrame(f, "study")
-- (the bare room moves the window, the way the old room's veil does)
if UI.DragsWindow then UI.DragsWindow(f, "study") end

local function Layer(key)
    local l = CreateFrame("Frame", nil, f)
    l:SetAllPoints(f)
    l:SetFrameLevel(ST.LEVEL + ST.LEVELS[key])
    if l.EnableMouse then l:EnableMouse(false) end
    l:Show()
    ns.WatchFrame(l, "study " .. key)
    return l
end
ST.sky = Layer("sky")
ST.weather = Layer("weather")
ST.frost = Layer("frost")
ST.room = Layer("room")
ST.hearth = Layer("hearth")
ST.keeps = Layer("keeps")
ST.spines = Layer("spines")
ST.top = Layer("top")

-- the desk: the lower half of the room (desk-oak's own rect), holding only
-- its three lights; package 3B lays the desk's pieces in it
do
    local d = CreateFrame("Frame", nil, f)
    d:SetFrameLevel(ST.LEVEL + ST.LEVELS.desk)
    if d.EnableMouse then d:EnableMouse(false) end
    d:Show()
    ns.WatchFrame(d, "study desk")
    ST.desk = d
end

-- ---------------------------------------------------------
-- Places: shares of the room, kept through every resize
-- ---------------------------------------------------------
function ST.Size()
    local w, h = f:GetWidth() or 0, f:GetHeight() or 0
    if w < 10 or h < 10 then
        w = (UI.frame:GetWidth() or 0) - 2
        h = (UI.frame:GetHeight() or 0) - 2
    end
    if w < 10 or h < 10 then w, h = (UI.DEFAULT_W or 1040) - 2, (UI.DEFAULT_H or 650) - 2 end
    return w, h
end

local function Put(fr, r)
    local w, h = ST.Size()
    fr:ClearAllPoints()
    fr:SetPoint("TOPLEFT", f, "TOPLEFT", r[1] * w, -r[2] * h)
    fr:SetSize(math.max(1, r[3] * w), math.max(1, r[4] * h))
end

-- x, y, w, h as shares of the room (or one table { x, y, w, h })
function ST.Place(fr, x, y, w, h)
    if not fr then return end
    local r = type(x) == "table" and { x[1], x[2], x[3], x[4] } or { x, y, w, h }
    if not (tonumber(r[1]) and tonumber(r[2]) and tonumber(r[3]) and tonumber(r[4])) then return end
    for _, p in ipairs(ST.placed) do
        if p.frame == fr then p.rect = r Put(fr, r) return end
    end
    ST.placed[#ST.placed + 1] = { frame = fr, rect = r }
    Put(fr, r)
end

-- a texture of a space at its key's rect (A.PlaceAtRect), again on each resize
ST.atRect = {}
function ST.AtRect(tex, space, key)
    if not tex then return false end
    local ok = A.PlaceAtRect(tex, f, space, key)
    if ok then ST.atRect[#ST.atRect + 1] = { tex = tex, space = space, key = key } end
    return ok
end

ST.reflowHooks = {}
function ST.OnReflow(fn) ST.reflowHooks[#ST.reflowHooks + 1] = fn end

function ST.Reflow()
    for _, p in ipairs(ST.placed) do Put(p.frame, p.rect) end
    for _, t in ipairs(ST.atRect) do A.PlaceAtRect(t.tex, f, t.space, t.key) end
    for _, fn in ipairs(ST.reflowHooks) do pcall(fn) end
end
f:SetScript("OnSizeChanged", function() ST.Reflow() end)

-- the desk stands on desk-oak's rect
do
    local info = A.SpaceInfo("study", "desk-oak-day")
    local r = info and info.rect or { 0, 0.5, 1, 0.5 }
    ST.Place(ST.desk, r[1], r[2], r[3], r[4])
end

-- ---------------------------------------------------------
-- The paintings of the room and the desk, three lights each
-- ---------------------------------------------------------
-- which paintings showed a placeholder (test build) or nothing (release)
ST.levels = {}
local function Paint(layer, space, key, sub, fill)
    local t = layer:CreateTexture(nil, "ARTWORK", nil, sub or 0)
    if fill then t:SetAllPoints(fill) else ST.AtRect(t, space, key) end
    if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
    if t.SetTexelSnappingBias then pcall(t.SetTexelSnappingBias, t, 0) end
    local _, level = A.Place(t, space, key)
    ST.levels[space .. "." .. key] = level
    return t
end
ST.Paint = Paint

-- ---------------------------------------------------------
-- Hover in the study (Pass 1e; Build 2: at 0.32): a prop lights as its own picture laid over
-- itself on the HIGHLIGHT layer, added and warmed, never a flat colour box.
-- `src` is the picture (or a function giving the one showing now: the
-- quill's idle or rec); `paint(copy, src)` puts the same picture on the
-- copy and says how ("file", "atlas"), else the copy takes src's atlas, or
-- its file and corners. Done again on every hover, so it follows the
-- prop's state. The proof "study highlights" lists every copy.
-- ---------------------------------------------------------
ST.WARM = { tint = { 1.00, 0.85, 0.55 }, alpha = 0.32 }   -- (Build 2: 0.16 read too faint on a 4K screen)
ST.warms = {}
function ST.CopyPicture(copy, src)
    if not (src and copy) then return nil end
    local ok, atlas = pcall(function() return src:GetAtlas() end)
    if ok and type(atlas) == "string" and atlas ~= "" and copy.SetAtlas and pcall(copy.SetAtlas, copy, atlas) then return "atlas" end
    local ok2, file = pcall(function() return src:GetTexture() end)
    if not (ok2 and (type(file) == "string" or (type(file) == "number" and file > 0))) then return nil end
    copy:SetTexture(file)
    local c = { pcall(function() return src:GetTexCoord() end) }
    if c[1] and type(c[2]) == "number" and copy.SetTexCoord then
        pcall(copy.SetTexCoord, copy, c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9])
    end
    return "file"
end
function ST.Warm(owner, src, name, paint)
    if not (owner and owner.CreateTexture) then return nil end
    local w = owner:CreateTexture(nil, "HIGHLIGHT")
    w.warmName = name or "a prop"
    local function Now() if type(src) == "function" then return src() end return src end
    function w.Follow()
        local s = Now()
        w:ClearAllPoints()
        w:SetAllPoints(s or owner)
        local how
        if paint then
            local ok, got = pcall(paint, w, s)
            how = ok and got or nil
        end
        if not how then how = ST.CopyPicture(w, s) end
        w.how = how or "nothing"
        if w.SetBlendMode then pcall(w.SetBlendMode, w, "ADD") end
        w:SetVertexColor(ST.WARM.tint[1], ST.WARM.tint[2], ST.WARM.tint[3])
        w:SetAlpha(ST.WARM.alpha)
    end
    w.Follow()
    if owner.HookScript then owner:HookScript("OnEnter", function() pcall(w.Follow) end) end
    ST.warms[#ST.warms + 1] = w
    return w
end
-- a piece of the art registry on a copy: the painter for ST.Warm
function ST.WarmArt(key)
    return function(copy)
        local A2 = ns.Art
        if not (A2 and A2.Place) then return nil end
        local k = type(key) == "function" and key() or key
        if not k then return nil end
        A2.Place(copy, "study", k)
        if copy.rtPlaceholder then copy.rtPlaceholder:Hide() end
        return "file " .. k
    end
end

-- back to front: day, night, dusk (dusk's warmth lies over night's dark)
ST.rooms = {
    day = Paint(ST.room, "study", "room-day", 0, ST.room),
    night = Paint(ST.room, "study", "room-night", 1, ST.room),
    dusk = Paint(ST.room, "study", "room-dusk", 2, ST.room),
}
ST.desks = {
    day = Paint(ST.desk, "study", "desk-oak-day", 0, ST.desk),
    night = Paint(ST.desk, "study", "desk-oak-night", 1, ST.desk),
    dusk = Paint(ST.desk, "study", "desk-oak-dusk", 2, ST.desk),
}

-- the paintings this study draws that are still placeholders (named in the
-- self-check, so a logout says which ones were not real art)
function ST.Placeholders()
    local out = {}
    for id, level in pairs(ST.levels) do
        if level ~= "art" then out[#out + 1] = id .. " " .. tostring(level) end
    end
    table.sort(out)
    return out
end

-- ---------------------------------------------------------
-- The light: the study's clock and seasons (UI_StudyLight.lua)
-- ---------------------------------------------------------
function ST.Mix()
    local ok, night, warm = pcall(RM.Mix)
    if not ok then return 0, 0 end
    return tonumber(night) or 0, tonumber(warm) or 0
end

function ST.Light()
    local ok, name = pcall(RM.LightNow)
    if ok and (name == "day" or name == "dusk" or name == "night") then return name end
    return "day"
end

function ST.OnLight(fn) if type(fn) == "function" then ST.lightHooks[#ST.lightHooks + 1] = fn end end

local function Fade(set, night, warm)
    set.day:SetAlpha(1)
    set.night:SetAlpha(night)
    set.dusk:SetAlpha(warm)
end

function ST.ApplyLight(force)
    local night, warm = ST.Mix()
    night = math.floor(night * 100 + 0.5) / 100
    warm = math.floor(warm * 100 + 0.5) / 100
    local name = ST.Light()
    if not force and night == ST.night and warm == ST.warm and name == ST.light then return end
    ST.night, ST.warm = night, warm
    Fade(ST.rooms, night, warm)
    Fade(ST.desks, night, warm)
    local changed = name ~= ST.light
    ST.light = name
    for _, fn in ipairs(ST.lightHooks) do
        local ok, err = pcall(fn, name, night, warm)
        if not ok then ns.Debug("error", "study light: " .. tostring(err)) end
    end
    if changed then ns.Debug("ui", string.format("study light: %s (night %.2f, warm %.2f)", name, night, warm)) end
end
-- (the tester's door "/retold test room dusk" and the Time of day setting
-- move the study's light too)
if RM.OnMix then RM.OnMix(function() if f:IsShown() then ST.ApplyLight(true) end end) end

-- ---------------------------------------------------------
-- Shown whenever the window is open and no place covers it
-- ---------------------------------------------------------
local function SpreadOpen()
    local S = UI.spread
    return S and S.IsShown and S.IsShown() and true or false
end

-- Should the study show now?
function ST.Wanted()
    -- (reading by the fire borrows the room for its stage: UI_AwayRoom.lua)
    if ST.hosted then return true end
    if not UI.frame:IsShown() then return false end
    if SpreadOpen() then return false end
    return true
end

-- ---------------------------------------------------------
-- A floor for small words (Pass 1b, the author's ruling of 19 Dec: "12
-- units or 11 pixels, whichever is larger"; Pass 1e: the pixels are counted
-- on a 1080-high reference screen, whatever the monitor)
-- ---------------------------------------------------------
-- A reference pixel: units x the text's effective scale x (1080 / 768).
-- On a 2160-high screen a physical pixel is half of one, so the floor
-- means the same visible size on any screen. The physical pixel
-- (ST.RealK: units x scale x the screen's physical height / 768) stays
-- for what must be one real pixel (a slip's border). Proof lines print
-- the units, the ref px and the physical px.
ST.FLOOR_PX = 11
ST.FLOOR_UNITS = 12
ST.REF_H = 1080
ST.floored = setmetatable({}, { __mode = "k" })
function ST.PhysH()
    local GPS = _G.GetPhysicalScreenSize
    if GPS then
        local ok, _, h = pcall(GPS)
        h = ok and tonumber(h)
        if h and h > 0 then return h end
    end
    return 768
end
-- the effective scale of a text (or its parent), 1 where unread
function ST.Es(region)
    local ok, es = pcall(function() return region:GetEffectiveScale() end)
    es = ok and tonumber(es)
    if es and es > 0 then return es end
    ok, es = pcall(function() return region:GetParent():GetEffectiveScale() end)
    es = ok and tonumber(es)
    return (es and es > 0) and es or 1
end
-- physical pixels per unit for a region
function ST.RealK(region) return ST.Es(region or f) * ST.PhysH() / 768 end
-- reference (1080-high) pixels per unit for a region: what the floor counts
function ST.RefK(region) return ST.Es(region or f) * ST.REF_H / 768 end
-- "16 u / 15.8 ref px / 31.5 phys px" for a height in units on a region
function ST.PtReal(units, region)
    units = tonumber(units) or 0
    return string.format("%s u / %.1f ref px / %.1f phys px", (string.format("%.1f", units):gsub("%.0$", "")),
        units * ST.RefK(region), units * ST.RealK(region))
end
-- the size to set: the larger of `units` and the floor, counted on region
function ST.FloorUnits(units, region)
    units = math.max(tonumber(units) or ST.FLOOR_UNITS, ST.FLOOR_UNITS)
    local need = ST.FLOOR_PX / math.max(0.05, ST.RefK(region))
    if need > units then units = math.ceil(need * 2) / 2 end
    return units
end
-- sets a text's size to its floored size, keeping its face and flags; kept
-- in a list so a new scale sets it again (ST.ReFloor)
function ST.TextFloor(fs, units)
    if not (fs and fs.GetFont and fs.SetFont) then return units end
    local size = ST.FloorUnits(units, fs)
    local ok, file, _, flags = pcall(fs.GetFont, fs)
    if ok and type(file) == "string" and file ~= "" then pcall(fs.SetFont, fs, file, size, flags or "") end
    ST.floored[fs] = tonumber(units) or ST.FLOOR_UNITS
    fs.floorUnits, fs.floorSize = tonumber(units) or ST.FLOOR_UNITS, size
    return size
end
-- every floored text again (a new UI scale or window size)
ST.floorHooks = {}
function ST.OnFloor(fn) ST.floorHooks[#ST.floorHooks + 1] = fn end
function ST.ReFloor()
    for fs, units in pairs(ST.floored) do pcall(ST.TextFloor, fs, units) end
    for _, fn in ipairs(ST.floorHooks) do pcall(fn) end
end
-- a text sized by its own file through ST.FloorUnits says what the floor
-- did to it (the stand's small line, the NEW pill, the register's plate),
-- so the proof can name what moved
ST.floorNotes = {}
function ST.FloorNote(name, units, size)
    if type(name) ~= "string" then return end
    ST.floorNotes[name] = { tonumber(units) or 0, tonumber(size) or 0 }
end
-- "floor 11 ref px (a 1080-high screen), applied to M texts (R raised),
-- screen H high; raised: stand small line 12 to 13 u, ..." (Pass 1e)
function ST.FloorLine()
    local n, raised = 0, 0
    for fs, units in pairs(ST.floored) do
        n = n + 1
        if (fs.floorSize or units) > units then raised = raised + 1 end
    end
    local moved, kept = {}, {}
    for name, v in pairs(ST.floorNotes) do
        if v[2] > v[1] then moved[#moved + 1] = string.format("%s %s to %s u", name, (string.format("%.1f", v[1]):gsub("%.0$", "")), (string.format("%.1f", v[2]):gsub("%.0$", "")))
        else kept[#kept + 1] = name end
    end
    table.sort(moved)
    table.sort(kept)
    return string.format("floor %d ref px (a %d-high screen), applied to %d texts (%d raised), screen %d high; raised: %s; kept: %s",
        ST.FLOOR_PX, ST.REF_H, n, raised, ST.PhysH(), #moved > 0 and table.concat(moved, ", ") or "none", #kept > 0 and table.concat(kept, ", ") or "none")
end
ST.OnReflow(function() ST.ReFloor() end)
if ns.On then
    ns.On({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }, function() if f:IsShown() then ST.ReFloor() end end)
end

ST.showHooks = {}
function ST.OnShown(fn) ST.showHooks[#ST.showHooks + 1] = fn end

-- The study shows or steps aside as the window and the open book say
function ST.Sync(why)
    local want = ST.Wanted()
    if want then
        local was = f:IsShown()
        f:Show()
        if not was then
            ST.Reflow()
            ST.ApplyLight(true)
            for _, fn in ipairs(ST.showHooks) do
                local ok, err = pcall(fn, why)
                if not ok then ns.Debug("error", "study show: " .. tostring(err)) end
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(0.5, function() if f:IsShown() then ST.LogLooks(why or "shown") end end)
            end
        end
    else
        f:Hide()
    end
    return f:IsShown()
end

function ST.IsShown() return f:IsShown() end

-- The study, whatever stood in front of it: an open tale, the open book of
-- the spread, a chapter book, a page of the old window. Opens the window
-- when it is shut. Returns true when the study shows.
function ST.Show()
    local TL = UI.tale
    if TL and TL.Leave then pcall(TL.Leave)
    elseif TL and TL.frame and TL.frame:IsShown() then TL.frame:Hide() end
    if SpreadOpen() then UI.spread.Close() end
    local K = UI.book
    if K and K.frame and K.frame:IsShown() and K.PutAway then pcall(K.PutAway, "study", true) end
    if UI.shelf and UI.shelf.CloseCloseup then pcall(UI.shelf.CloseCloseup) end
    if not UI.frame:IsShown() then
        if Retold_Open then Retold_Open("", "BOOK") end
    elseif ns.state.section ~= "BOOK" then
        UI.ShowSection("BOOK")
    end
    ST.Sync("show")
    if f:IsShown() then ns.Notify("placeShown", "study") end
    return f:IsShown()
end

-- the open book of the spread hides the study and gives it back
do
    local S = UI.spread
    if S and S.Open and S.Close then
        local open, close = S.Open, S.Close
        S.Open = function(...)
            local ok = open(...)
            ST.Sync("book open")
            return ok
        end
        S.Close = function(...)
            local r = close(...)
            ST.Sync("book closed")
            return r
        end
        S.Hide = S.Close
    end
end
UI.frame:HookScript("OnShow", function() ST.Sync("window") end)
UI.frame:HookScript("OnHide", function() ST.Sync("window closed") end)
ns.Listen("section", function() ST.Sync("section") end)

-- the light follows the clock while the study shows
do
    local acc = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        if acc < 60 then return end
        acc = 0
        ST.ApplyLight()
    end)
end

-- ---------------------------------------------------------
-- Pure Room View: the desk put away, the whole room and its rug
-- (session only, nothing saved)
-- ---------------------------------------------------------
function ST.OnPure(fn) if type(fn) == "function" then ST.pureHooks[#ST.pureHooks + 1] = fn end end
function ST.Pure() return ST.pure == true end

local pureBtn
local function PureLook()
    if not pureBtn then return end
    local N = UI.Native
    -- (the game's own small icons: a spyglass to look at the room, a book to
    -- bring the desk back)
    local file = ST.pure and "Interface\\Icons\\INV_Misc_Book_09" or "Interface\\Icons\\INV_Misc_Spyglass_03"
    if N and N.Atlas then N.Atlas(pureBtn.icon, nil, file, 0.08, 0.92, 0.08, 0.92)
    else pureBtn.icon:SetTexture(file) end
    if pureBtn.warm then pcall(pureBtn.warm.Follow) end
end

function ST.SetPure(on)
    on = on and true or false
    if on == ST.pure then return end
    ST.pure = on
    ST.desk:SetShown(not on)
    PureLook()
    for _, fn in ipairs(ST.pureHooks) do pcall(fn, on) end
    ns.Debug("ui", "pure room view " .. (on and "on" or "off"))
    if ns.SelfCheckNote then ns.SelfCheckNote("pure room", on and "on" or "off") end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("pure room", on and "on" or "off") end
    ns.Notify("studyPure", on)
end

do
    local b = CreateFrame("Button", "RetoldStudyPureView", ST.top)
    b:SetFrameLevel(ST.LEVEL + ST.LEVELS.top + 1)
    b:RegisterForClicks("LeftButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    b.rim = b:CreateTexture(nil, "BORDER")
    b.rim:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
    b.rim:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
    b.rim:SetColorTexture(0.10, 0.07, 0.04, 0.85)
    -- (hover: its own icon laid over itself, warmed; Pass 1e)
    b.warm = ST.Warm(b, b.icon, "pure room view")
    b:SetScript("OnEnter", function(self)
        if UI.Tooltip then UI.Tooltip(self, ST.pure and "Show the desk" or "Pure Room View") end
    end)
    b:SetScript("OnLeave", function() if UI.HideTooltip then UI.HideTooltip() end end)
    b:SetScript("OnClick", function()
        ST.SetPure(not ST.pure)
        if UI.Tooltip and b.IsMouseOver and b:IsMouseOver() then UI.Tooltip(b, ST.pure and "Show the desk" or "Pure Room View") end
    end)
    b:Show()
    ns.WatchFrame(b, "study pure room view")
    if UI.WatchClick then UI.WatchClick(b, "pure room view") end
    pureBtn = b
    ST.pureButton = b
    PureLook()
    -- the room's lower right corner, just above the desk line (a square of
    -- the room's height)
    local function Spot()
        local w, h = ST.Size()
        local line = A.ROOM_MARKS and A.ROOM_MARKS.deskLine or 0.52
        local size = math.max(20, math.floor(h * 0.042 + 0.5))
        b:ClearAllPoints()
        b:SetSize(size, size)
        b:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", w - math.floor(w * 0.012 + 0.5), -(line * h - math.floor(h * 0.012 + 0.5)))
    end
    ST.OnReflow(Spot)
    Spot()
end

-- Escape with the desk away brings the desk back before it closes the window
UI.OnEscape(function()
    if not (f:IsShown() and ST.pure) then return false end
    if UI.InsideView and UI.InsideView() then return false end
    ST.SetPure(false)
    return true
end)
-- (the desk comes back with each new session of the window: nothing is saved)
UI.frame:HookScript("OnHide", function() if ST.pure then ST.SetPure(false) end end)

-- ---------------------------------------------------------
-- What the game really drew (self-check)
-- ---------------------------------------------------------
local function Lv(fr) return fr and fr.GetFrameLevel and (tonumber(fr:GetFrameLevel()) or 0) or 0 end

function ST.LogLooks(why)
    local w, h = ST.Size()
    local es = 1
    pcall(function() es = tonumber(f:GetEffectiveScale()) or 1 end)
    local weather = ST.weatherKind or "clear"
    local line = string.format("%dx%d (%dx%d px), light %s, weather %s", math.floor(w + 0.5), math.floor(h + 0.5),
        math.floor(w * es + 0.5), math.floor(h * es + 0.5), tostring(ST.light or ST.Light()), tostring(weather))
    ST.shownLine = line
    ns.Debug("ui", "study shown (" .. tostring(why) .. "): " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("study shown", line) end
    local layers = string.format("sky %d / weather %d / room %d / hearth %d / keepsakes %d / spines %d / desk %d / top %d (window %d)",
        Lv(ST.sky), Lv(ST.weather), Lv(ST.room), Lv(ST.hearth), Lv(ST.keeps), Lv(ST.spines), Lv(ST.desk), Lv(ST.top), Lv(UI.frame))
    ST.layersLine = layers
    if ns.SelfCheckNote then ns.SelfCheckNote("study layers", layers) end
    local ph = ST.Placeholders()
    ST.placeholderLine = #ph == 0 and "none" or table.concat(ph, ", ")
    if ns.SelfCheckNote then ns.SelfCheckNote("study placeholders", ST.placeholderLine) end
    if ns.SelfCheckNote then ns.SelfCheckNote("pure room", ST.pure and "on" or "off") end
    ST.highlightsLine = ST.HighlightsLine()
    if ns.SelfCheckNote then ns.SelfCheckNote("study highlights", ST.highlightsLine) end
    if ns.IsTestBuild and ns.IsTestBuild() then
        ST.hoverSeenLine = ST.HoverSeenLine()
        if ns.SelfCheckNote then ns.SelfCheckNote("study hover seen", ST.hoverSeenLine) end
    end
    for _, fn in ipairs(ST.logHooks or {}) do pcall(fn, why) end
    ST.floorLine = ST.FloorLine()
    if ns.SelfCheckNote then ns.SelfCheckNote("study floor", ST.floorLine) end
end

-- every frame under the study, the study first (children before their own
-- children); `fn(frame, depth)`
function ST.Walk(fn)
    local seen = {}
    local function Go(fr, depth)
        if not fr or seen[fr] or depth > 12 then return end
        seen[fr] = true
        fn(fr, depth)
        local ok, kids = pcall(function() return { fr:GetChildren() } end)
        if ok then for _, k in ipairs(kids) do Go(k, depth + 1) end end
    end
    Go(f, 0)
end
local function Name(fr)
    local n = fr and fr.GetName and fr:GetName()
    if type(n) == "string" then return n end
    return (fr and type(fr.rpcWatch) == "string" and fr.rpcWatch) or "unnamed"
end
-- "flat colour boxes 0; warm copies N: quill: own picture (file desk-quill-idle),
-- ADD, 0.32; ..." (Pass 1e; Build 2 at 0.32, the spines counted as one entry). A HIGHLIGHT texture under the study that is
-- no warm copy and shows no picture of its own is a flat box, named.
function ST.HighlightsLine()
    local warm = {}
    for _, w in ipairs(ST.warms) do warm[w] = true end
    local flat = {}
    ST.Walk(function(fr)
        local ok, regions = pcall(function() return { fr:GetRegions() } end)
        if not ok then return end
        for _, r in ipairs(regions) do
            local isTex = r.GetObjectType and r:GetObjectType() == "Texture"
            local layer = isTex and r.GetDrawLayer and r:GetDrawLayer()
            if layer == "HIGHLIGHT" and not warm[r] then
                local okA, atlas = pcall(function() return r:GetAtlas() end)
                local okT, file = pcall(function() return r:GetTexture() end)
                local pic = (okA and type(atlas) == "string" and atlas ~= "")
                    or (okT and (type(file) == "string" and not file:find("^FileData ID 0") or (type(file) == "number" and file > 0)))
                if not pic then flat[#flat + 1] = Name(fr) end
            end
        end
    end)
    local parts = {}
    local spines, spineA, spineHow = 0, 0, nil
    for _, w in ipairs(ST.warms) do
        local a = 0
        pcall(function() a = w:GetAlpha() end)
        if tostring(w.warmName):find("^study spine") then
            spines, spineA, spineHow = spines + 1, tonumber(a) or 0, spineHow or w.how
        else
            parts[#parts + 1] = string.format("%s: own picture (%s), ADD, %.2f", w.warmName, tostring(w.how), tonumber(a) or 0)
        end
    end
    if spines > 0 then parts[#parts + 1] = string.format("%d study spines: own leather (%s), ADD, %.2f", spines, tostring(spineHow), spineA) end
    return string.format("flat colour boxes %d%s; warm copies %d: %s", #flat, #flat > 0 and (" (" .. table.concat(flat, ", ") .. ")") or "",
        #parts, #parts > 0 and table.concat(parts, "; ") or "none")
end
-- (test builds) the named frames under the study that take the mouse while
-- it shows, up to 30, with their rects
function ST.HoverSeenLine()
    local list = {}
    local Rect = UI.tale and UI.tale.ScreenRect
    ST.Walk(function(fr, depth)
        if depth == 0 or #list >= 30 then return end
        local okM, mouse = pcall(function() return fr:IsMouseEnabled() end)
        local okV, vis = pcall(function() return fr:IsVisible() end)
        if okM and mouse and okV and vis and Name(fr) ~= "unnamed" then
            list[#list + 1] = Name(fr) .. " " .. (Rect and Rect(fr) or "unread")
        end
    end)
    return #list .. " take the mouse" .. (#list > 0 and (": " .. table.concat(list, "; ")) or "")
end
ST.logHooks = {}
function ST.OnLog(fn) ST.logHooks[#ST.logHooks + 1] = fn end
