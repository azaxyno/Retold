local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE ROOM (0.8.0, part 7): the window is one painted study. The
-- painting fills the window; the view through its window is drawn behind
-- it; the objects in it (the ledger, the key, ...) are invisible buttons
-- that catch the light and show what they do under the mouse. Every view but
-- the Library opens as a leaf in front of the dimmed room.
--
-- Every picture and every place comes from the theme (UI_RoomTheme.lua);
-- this file never names a file or a spot of the painting itself.
--
--   R.Place(frame, rect)      keeps a frame on a share of the painting
--   R.AddSpot(name, def)      a clickable object (name from the theme)
--   R.OnLight(fn)             called when the light changes (night, dusk, day)
--   R.OnMix(fn)               called with (night, warm) each time they move
--   R.Painted(parent, rect, files)  a part of the painting by day and by night
--   R.Shade(tex, zone)        a picture drawn over the painting takes its light
--   UI.ShowLeaf(section)      the leaf comes forward (nil: back to the room)
--   R.Sheet(frame)            a sheet of paper (letter, guide note, news)
-- =========================================================
local T = UI.ROOM_THEME
local R = { spots = {}, placed = {}, sways = {}, lightHooks = {}, mixHooks = {}, painted = {}, shaded = {}, pictures = { n = 0, bad = {} } }
UI.room = R
R.theme = T

local base = UI.frame:GetFrameLevel() or 40

local function Layer(level, name)
    local f = CreateFrame("Frame", nil, UI.frame)
    f:SetPoint("TOPLEFT", 1, -1)
    f:SetPoint("BOTTOMRIGHT", -1, 1)
    f:SetFrameLevel(base + level)
    if name then ns.WatchFrame(f, name) end
    return f
end

-- back to front: the view outside, the painting, what moves, the objects
R.frame = Layer(1, "room")
R.paint = Layer(3)
R.fx = Layer(4)
R.stage = Layer(6)

-- =========================================================
-- Places: shares of the painting, kept through every resize
-- =========================================================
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

-- =========================================================
-- The painting, the view through the window, and the light (0.8.1: the
-- study is painted by day and by night; the night picture lies over the
-- day one as strong as the night is, and dusk and dawn warm the whole
-- room. The light moves with the player's own clock, a little each
-- minute, so it never jumps.)
-- =========================================================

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
    table.insert(R.painted, pair)
    return pair
end

do
    R.Painted(R.paint, nil, T.painting, "painting")
    local view = CreateFrame("Frame", nil, R.frame)
    -- (0.8.3: one level under the weather, which is one under the
    -- painting: the rain town and the falling rain were two frames on one
    -- level, and the client drew the town over the rain)
    R.viewLevel = base + 1
    view:SetFrameLevel(R.viewLevel)
    if view.SetClipsChildren then pcall(view.SetClipsChildren, view, true) end
    R.Place(view, T.window.rect)
    R.view = view
    -- the town by day, at dusk over it, at night over both; 0.8.1 fix
    -- part 3: the same town in the rain over the dry one (its strength
    -- is the weather's, UI_RoomWeather)
    local function Views(owner, files, name, layer)
        local set = {}
        for i, when in ipairs({ "day", "dusk", "night" }) do
            local t = owner:CreateTexture(nil, layer or "BACKGROUND", nil, i)
            t:SetAllPoints(owner)
            R.Steady(t)
            Load(t, files[when], name .. " " .. when)
            if i > 1 then t:SetAlpha(0) end
            set[when] = t
        end
        return set
    end
    R.views = Views(view, T.window.views, "view")
    R.viewSets = { R.views }
    -- 0.8.1: and the same town under snow (R.towns.rain, R.towns.snow;
    -- R.wet is the rainy one)
    -- 0.8.3: drawn in the view itself, each on its own draw layer over
    -- the dry one; R.towns[name] is its strength (GetAlpha / SetAlpha,
    -- what the weather fades), times the light's mix on each picture
    R.towns = {}
    local function TownAlpha(town)
        local set, a = town.set, town.a
        set.day:SetAlpha(a)
        set.dusk:SetAlpha((R.warm or 0) * a)
        set.night:SetAlpha((R.night or 0) * a)
    end
    R.TownAlpha = TownAlpha
    for i, name in ipairs({ "rain", "snow" }) do
        if T.window[name] then
            local town = { a = 0, name = name }
            town.set = Views(view, T.window[name], "view " .. name, i == 1 and "BORDER" or "ARTWORK")
            town.set.town = town
            function town:GetAlpha() return self.a end
            function town:SetAlpha(a) self.a = a or 0; TownAlpha(self) end
            TownAlpha(town)
            R.towns[name] = town
            R.viewSets[#R.viewSets + 1] = town.set
        end
    end
    R.wet = R.towns.rain

    -- the low sun's warmth, multiplied over the room and what stands in it
    -- (under an open book, the leaves and the names)
    local warm = CreateFrame("Frame", nil, UI.frame)
    warm:SetPoint("TOPLEFT", 1, -1)
    warm:SetPoint("BOTTOMRIGHT", -1, 1)
    warm:SetFrameLevel(base + 16)
    warm.tex = warm:CreateTexture(nil, "OVERLAY", nil, 7)
    warm.tex:SetAllPoints(warm)
    warm.tex:SetTexture(UI.SOLID_TEX)
    warm.mod = pcall(warm.tex.SetBlendMode, warm.tex, "MOD")
    warm:Hide()
    R.warmth = warm
end

-- The hour: the player's own clock (0.8.1: the realm's clock could be an
-- hour off, so the room said dusk at login and day a moment later)
function R.Hour()
    local h = date and tonumber(date("%H"))
    if h and h >= 0 and h < 24 then return h end
    if GetGameTime then
        local ok, gh = pcall(GetGameTime)
        gh = ok and ns.SafeNum(gh)
        if gh and gh >= 0 and gh < 24 then return gh end
    end
    return 21
end

-- The hour with its minutes (17.5 is half past five in the afternoon)
function R.Clock()
    local m = date and tonumber(date("%M")) or 0
    return R.Hour() + math.max(0, math.min(59, m or 0)) / 60
end

-- The season by the player's calendar month (northern seasons):
-- "winter" (Dec to Feb), "spring", "summer" or "autumn"
local SEASONS = { "winter", "winter", "spring", "spring", "spring", "summer",
    "summer", "summer", "autumn", "autumn", "autumn", "winter" }
function R.Season(month)
    month = tonumber(month) or (date and tonumber(date("%m"))) or 1
    return SEASONS[month] or "winter"
end

-- How much night (0 to 1) and how much warm low sun (0 to 1) the room has
-- at an hour (with minutes) of a month: the theme's dawn before midday,
-- its dusk after, around the season's sunrise and sunset
local function Curve(points, t)
    if t <= points[1][1] then return points[1][2], points[1][3] end
    for i = 2, #points do
        local a, b = points[i - 1], points[i]
        if t <= b[1] then
            local k = (t - a[1]) / (b[1] - a[1])
            return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
        end
    end
    local last = points[#points]
    return last[2], last[3]
end

-- 1.0 (A21): the hour the window keeps when a time of day is chosen
-- (Options > Effects > Time of day); nil while it follows the clock
function R.ChosenHour(month)
    local pick = ns.Get("roomTime")
    if pick == "DAY" then return 12 end
    if pick == "NIGHT" then return 0 end
    if pick == "DUSK" then
        local sun = T.sun[R.Season(month)] or T.sun.winter
        return sun[2]
    end
    return nil
end

function R.Mix(hour, month)
    if not hour and R.forcedHour then hour = R.forcedHour end
    if not hour then hour = R.ChosenHour(month) end
    hour = tonumber(hour) or R.Clock()
    local sun = T.sun[R.Season(month)] or T.sun.winter
    if hour < (sun[1] + sun[2]) / 2 then return Curve(T.dawn, hour - sun[1]) end
    return Curve(T.dusk, hour - sun[2])
end

-- The light's name from how much night and warmth there is
local function Named(night, warm)
    if warm >= 0.5 then return "dusk" end
    if night >= 0.5 then return "night" end
    return "day"
end

-- "night", "dusk" or "day" at an hour of a month (now by default)
function R.LightNow(hour, month)
    return Named(R.Mix(hour, month))
end

-- 0.8.1 last test, for trying the room out (/rp room): the room shows
-- this light until it is set back. "day", "dusk", "night", an hour (0 to
-- 24), or nil for the player's own clock again. Returns the hour used.
local FORCED = { day = 12, noon = 12, night = 0, midnight = 0 }
function R.ForceLight(what)
    local hour
    if what == "dusk" then
        local sun = T.sun[R.Season()] or T.sun.winter
        hour = sun[2]
    elseif what == "dawn" then
        local sun = T.sun[R.Season()] or T.sun.winter
        hour = sun[1]
    elseif what ~= nil then
        hour = FORCED[what] or tonumber(what)
        if hour and (hour < 0 or hour > 24) then hour = nil end
    end
    R.forcedHour = hour
    R.ApplyLight(true)
    if UI.roomMotion and UI.roomMotion.Sync then pcall(UI.roomMotion.Sync) end
    return hour
end

function R.OnLight(fn) table.insert(R.lightHooks, fn) end
function R.OnMix(fn) table.insert(R.mixHooks, fn) end

-- =========================================================
-- The shared light: a picture drawn over the painting takes the color its
-- part of the room has (theme shade: its night color; by day it is as
-- painted). R.Tint sets its own color under that light (a brass plate
-- that brightens under the mouse). 0.8.2: a picture near the hearth
-- also takes the fire's flicker (R.FireLight: how much, 0 to 1), as
-- strong as the fire's light in the room (R.SetFire, from the flames)
-- =========================================================
R.fireLit, R.fireLevel = {}, 1
local function ShadeColor(zone)
    local c = T.shade[zone]
    local n = R.night or 0
    if not c then return 1, 1, 1 end
    return 1 + (c[1] - 1) * n, 1 + (c[2] - 1) * n, 1 + (c[3] - 1) * n
end

-- (the spines' stamped titles are dimmed the same way, UI_SpineStamp.lua)
R.ShadeColor = ShadeColor

local function Apply(tex)
    local r, g, b = ShadeColor(tex.rpcZone)
    local own = tex.rpcOwn or { 1, 1, 1 }
    -- (the fire dims it a little as it dies down, never brightens it)
    local f = 1 - (tex.rpcFire or 0) * (1 - R.fireLevel)
    tex:SetVertexColor(r * own[1] * f, g * own[2] * f, b * own[3] * f)
end

function R.FireLight(tex, weight)
    if not tex or not weight or weight <= 0 then return end
    tex.rpcFire = weight
    table.insert(R.fireLit, tex)
    Apply(tex)
end

-- level: how strong the fire's light is now (0 to 1; 1 while it rests)
function R.SetFire(level)
    level = math.max(0, math.min(1, level or 1))
    if math.abs(level - R.fireLevel) < 0.004 then return end
    R.fireLevel = level
    for _, tex in ipairs(R.fireLit) do Apply(tex) end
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

function R.Shade(tex, zone)
    if not tex or not zone then return end
    tex.rpcZone = zone
    table.insert(R.shaded, tex)
    Apply(tex)
end

function R.Tint(tex, r, g, b)
    if not tex then return end
    if not tex.rpcZone then tex:SetVertexColor(r, g, b) return end
    tex.rpcOwn = { r, g, b }
    Apply(tex)
end

function R.ApplyLight(force)
    local night, warm = R.Mix()
    -- (in steps of a hundredth: the room changes a little each minute)
    night = math.floor(night * 100 + 0.5) / 100
    warm = math.floor(warm * 100 + 0.5) / 100
    if night == R.night and warm == R.warm and not force then return end
    R.night, R.warm = night, warm
    for _, pair in ipairs(R.painted) do pair.night:SetAlpha(night) end
    for _, set in ipairs(R.viewSets) do
        if set.town then
            R.TownAlpha(set.town)
        else
            set.dusk:SetAlpha(warm)
            set.night:SetAlpha(night)
        end
    end
    for _, tex in ipairs(R.shaded) do Apply(tex) end
    for _, fn in ipairs(R.mixHooks) do pcall(fn, night, warm) end
    local W = R.warmth
    if warm > 0.01 then
        local c = T.warm
        if W.mod then
            W.tex:SetVertexColor(1 + (c[1] - 1) * warm, 1 + (c[2] - 1) * warm, 1 + (c[3] - 1) * warm, 1)
        else
            W.tex:SetVertexColor(1, 0.55, 0.2, 0.18 * warm)
        end
        W:Show()
    else
        W:Hide()
    end
    local name = Named(night, warm)
    if name == R.light and not force then return end
    R.light = name
    ns.Debug("info", string.format("room light: %s (%s, %s; night %.2f, warm %.2f)", name,
        date and date("%H:%M") or tostring(R.Hour()), R.Season(), night, warm))
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("room light", name)
        ns.SelfCheckSeen("room season", R.Season())
    end
    for _, fn in ipairs(R.lightHooks) do pcall(fn, name, T.lights[name]) end
end

-- Is the fire burning in this light? (0.8.1: in every light, low by day)
function R.Lit()
    local l = T.lights[R.light or R.LightNow()]
    return l and (l.fire or 0) > 0 or false
end

-- =========================================================
-- Objects: an invisible button over a painted thing. def: label (its
-- name, the tooltip's title), tip (one line under it), onClick(button), picture (a
-- drawn object, like the letter; else the theme's). A drawn object with
-- `sway` in the theme hangs and sways (R.sways).
-- =========================================================
R.TAG_IDLE_ALPHA = 0.78

local function SpotOver(b)
    if b.IsMouseOver and b:IsMouseOver() then return true end
    if b.tag and b.tag.IsShown and b.tag:IsShown() and b.tag.IsMouseOver and b.tag:IsMouseOver() then return true end
    if b.extraOver and b.extraOver() then return true end
    return false
end

function R.AddSpot(name, def)
    local o = T.objects[name]
    if not o then return nil end
    local b = CreateFrame("Button", nil, R.stage)
    b:SetFrameLevel(R.stage:GetFrameLevel() + 1 + (o.level or 0))
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.def = def
    local picture = def.picture or o.picture
    if picture then
        b.picture = b:CreateTexture(nil, "ARTWORK")
        b.picture:SetAllPoints(b)
        b.picture:SetTexture(picture)
        R.Steady(b.picture)
        R.Shade(b.picture, o.shade)
        if o.tint then R.Tint(b.picture, o.tint[1], o.tint[2], o.tint[3]) end
        -- 0.8.2: a thing that hangs sways a little (UI_RoomMotion steps it)
        if o.sway then table.insert(R.sways, { tex = b.picture, owner = b, def = o.sway }) end
        -- 0.8.2: it casts a soft shadow where it touches the room, and one
        -- near the hearth takes the fire's flicker
        if o.ground then R.Ground(b, o.ground) end
        if o.fire then R.FireLight(b.picture, o.fire) end
    end
    -- 0.8.2: a tag that hangs from it (the key's "Options"): drawn, swung
    -- and shaded like the thing itself; pointing at it is pointing at the
    -- thing, a click on it is a click on the thing
    if o.tag then
        local tg = CreateFrame("Button", nil, R.stage)
        tg:SetFrameLevel(o.tag.level and (R.stage:GetFrameLevel() + 1 + o.tag.level) or b:GetFrameLevel())
        tg:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        R.Place(tg, o.tag.rect)
        tg.picture = tg:CreateTexture(nil, "ARTWORK")
        tg.picture:SetAllPoints(tg)
        tg.picture:SetTexture(o.tag.picture)
        R.Steady(tg.picture)
        R.Shade(tg.picture, o.tag.shade or o.shade)
        if o.tag.tint then
            tg.restTint = { o.tag.tint[1] * 0.86, o.tag.tint[2] * 0.86, o.tag.tint[3] * 0.86 }
            tg.hoverTint = { math.min(1, o.tag.tint[1] * 1.18), math.min(1, o.tag.tint[2] * 1.15), math.min(1, o.tag.tint[3] * 1.10) }
            R.Tint(tg.picture, tg.restTint[1], tg.restTint[2], tg.restTint[3])
        end
        if o.tag.sway then table.insert(R.sways, { tex = tg.picture, owner = tg, def = o.tag.sway }) end
        if o.tag.ground then R.Ground(tg, o.tag.ground) end
        if o.fire then R.FireLight(tg.picture, o.fire) end
        tg.tipOwner = b
        tg.spot = b
        for _, ev in ipairs({ "OnEnter", "OnLeave" }) do
            tg:SetScript(ev, function() local fn = b:GetScript(ev); if fn then fn(b) end end)
        end
        tg:SetScript("OnClick", function(_, button) local fn = b:GetScript("OnClick"); if fn then fn(b, button) end end)
        b:HookScript("OnShow", function()
            if tg.restTint then R.Tint(tg.picture, tg.restTint[1], tg.restTint[2], tg.restTint[3]) end
            tg:Show()
        end)
        b:HookScript("OnHide", function() tg:Hide() end)
        if not b:IsShown() then tg:Hide() else tg:Show() end
        b.tag = tg
        -- 1.1.1: its name shows on hover only, once the thing was used (UI_RoomHints)
        if R.LabelTag then R.LabelTag(name, tg) end
    end
    -- 0.8.2: its name and what it does on the parchment tooltip, below or
    -- beside it (never top-anchored so tall/upper tooltips stay in bounds)
    b.tipAnchor = (name == "taleStand") and "ANCHOR_RIGHT" or ((o.label == "BOTTOM") and "ANCHOR_BOTTOM" or nil)
    b:SetScript("OnEnter", function(self)
        local d = self.def
        local label = tostring(type(d.label) == "function" and d.label() or d.label or "")
        -- 1.1.1: a thing whose tag already shows its name does not say it
        -- twice: only the line about it, under the tag (a name that changes
        -- with the state, the quill's, still leads)
        -- (the quill too: its tag names it and the ink at work shows the state)
        local named = self.tag ~= nil
        if named then
            label = ""
            self.tipOwner = self.tag
        end
        -- 1.1.1: no descriptive hover text on the study's objects, ever: only
        -- the thing's own name, and only where no tag already shows it
        if not named and label ~= "" then UI.Tooltip(self, label) end
        if ns.Debug and not self.tipLogged then
            self.tipLogged = true
            ns.Debug("ui", string.format("spot tooltip %s: name %s, description none, tag %s", tostring(name),
                (not named and label ~= "") and "shown" or "dropped", self.tag and "yes" or "no"))
        end
        -- 0.8.2: it catches the light (UI_RoomHints.lua)
        if self.catch and not self.catch.dark then self.catch:To(T.catch.hover, T.catch.fadeIn) end
        if self.tag and self.tag.hoverTint then R.Tint(self.tag.picture, self.tag.hoverTint[1], self.tag.hoverTint[2], self.tag.hoverTint[3]) end
        if self.tag and R.TagHover then R.TagHover(self.tag, true) end
        if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
        if R.Hovered then R.Hovered(self) end
    end)
    b:SetScript("OnLeave", function(self)
        if SpotOver(self) then return end
        UI.HideTooltip()
        if self.catch then self.catch:Rest(T.catch.fadeOut) end
        if self.tag and self.tag.restTint then R.Tint(self.tag.picture, self.tag.restTint[1], self.tag.restTint[2], self.tag.restTint[3]) end
        if self.tag and R.TagHover then R.TagHover(self.tag, false) end
        if ResetCursor then pcall(ResetCursor) end
        if R.Hovered then R.Hovered(nil) end
    end)
    b:SetScript("OnHide", function(self)
        if UI.tip and UI.tip.owner == self then UI.HideTooltip() end
        if self.catch then self.catch:Off() end
        if self.tag and self.tag.restTint then R.Tint(self.tag.picture, self.tag.restTint[1], self.tag.restTint[2], self.tag.restTint[3]) end
        if self.tag and R.TagHover then R.TagHover(self.tag, false, 0) end
        if ResetCursor then pcall(ResetCursor) end
    end)
    b:SetScript("OnClick", function(self, button)
        if UI.HideTooltip then UI.HideTooltip() end
        if ResetCursor then pcall(ResetCursor) end
        if R.Used then R.Used(name) end
        if self.def.onClick then self.def.onClick(button, self) end
    end)
    -- 0.8.2: the light it catches under the mouse, and by itself until it
    -- is used once (drawn pieces glow additively like painted ones)
    if R.Catch then
        local A = T.catch.always
        b.catch = R.Catch(b, o.rect, { picture = picture,
            tag = b.tag, tagPic = o.tag and o.tag.picture or nil,
            level = b:GetFrameLevel() + 1, rest = A and not (A.skip and A.skip[name]) or nil })
        b.catch.spotName = name
        if b.tag and b.catch.tagPic and R.SyncTag then b.tag.catchTag = b.catch.tagPic; R.SyncTag(b.tag, 0) end
        R.Hintable(name, b.catch, function() return b:IsShown() and not b.unlit end)
        -- 1.0.1: its always-on faint light comes back only while actually visible
        b:HookScript("OnShow", function(self) if self.catch and self:IsVisible() then self.catch:Rest(0) end end)
        if b:IsVisible() then b.catch:Rest(0) end
    end
    if not R.catchSyncHooked then
        R.catchSyncHooked = true
        UI.frame:HookScript("OnShow", function()
            for _, c in ipairs(R.catches) do
                if c.owner and not c.owner:IsShown() then
                    c:Off()
                elseif c.owner and c.owner:IsShown() and c.rests and not c.dark then
                    c:Rest(0)
                end
            end
        end)
    end
    R.spots[name] = b
    R.Place(b, o.rect)
    return b
end

-- A thing that catches no light for now, under the mouse or by itself
-- (0.8.3: the inkwell while its quill is out writing; its light is the
-- painting, which still shows the quill)
-- 1.0.1: dark = no always-on light either (the inkwell while its quill
-- is out); a thing that is only unlit (the letters, the reading stand)
-- keeps the faint light that says it can be clicked
function R.Unlit(b, on, dark)
    b.unlit = on and true or nil
    if not b.catch then return end
    b.catch.dark = (on and dark) and true or nil
    if R.hinting and R.hinting.catch == b.catch and on then R.hinting = nil end
    if b:IsShown() then b.catch:Rest(0) else b.catch:Off() end
end

-- =========================================================
-- The dimmer room (a setting), the veil behind a leaf, and the leaf
-- =========================================================
do
    -- over the painting and the fire, under the books and the names
    local dim = Layer(5)
    dim.tex = dim:CreateTexture(nil, "ARTWORK")
    dim.tex:SetAllPoints(dim)
    dim.tex:SetTexture(UI.SOLID_TEX)
    dim.tex:SetVertexColor(T.dimmer[1], T.dimmer[2], T.dimmer[3], T.dimmer[4])
    dim:Hide()
    R.dimmer = dim
    function R.SyncDimmer()
        if ns.Get("roomDim") then dim:Show() else dim:Hide() end
    end
    ns.Listen("setting", function(key) if key == "roomDim" then R.SyncDimmer() end end)

    -- the veil: it also keeps clicks off the room while a leaf is open,
    -- and still lets you drag the window by it
    local veil = Layer(30)
    veil.tex = veil:CreateTexture(nil, "ARTWORK")
    veil.tex:SetAllPoints(veil)
    veil.tex:SetTexture(UI.SOLID_TEX)
    veil.tex:SetVertexColor(T.veil[1], T.veil[2], T.veil[3], T.veil[4])
    UI.DragsWindow(veil, "room")
    veil:Hide()
    R.veil = veil
end

do
    local L = T.leaf
    local FR = L.frame
    local leaf = CreateFrame("Frame", nil, UI.frame, UI.BACKDROP)
    leaf:SetFrameLevel(base + 40)
    -- (0.8.1: its paper, where nothing else takes the mouse, moves the window)
    UI.DragsWindow(leaf, "leaf")
    leaf:Hide()
    -- the room rests behind a leaf (UI_RoomMotion.lua)
    leaf:HookScript("OnShow", function() if UI.roomMotion then UI.roomMotion.SetCovered("leaf", true) end end)
    leaf:HookScript("OnHide", function() if UI.roomMotion then UI.roomMotion.SetCovered("leaf", false) end end)
    ns.WatchFrame(leaf, "leaf")
    -- 0.8.1 fix part 5: the leaf draws its own frame (leather, page, brass),
    -- so its backdrop is clear; it is still a paper window to ink
    UI.Skin(leaf, "leaf", { bg = { 0, 0, 0, 0 }, edge = { 0, 0, 0, 0 } })
    local leather = leaf:CreateTexture(nil, "BACKGROUND", nil, 0)
    leather:SetAllPoints(leaf)
    leather:SetTexture(FR.leather)
    leaf.leather = leather
    local paper = leaf:CreateTexture(nil, "BACKGROUND", nil, 1)
    paper:SetTexture(L.paper)
    paper:SetVertexColor(L.tint[1], L.tint[2], L.tint[3])
    leaf.paper = paper
    -- the page's edge where it meets the leather: four thin ink lines
    leaf.pageEdge = {}
    for i = 1, 4 do
        local e = leaf:CreateTexture(nil, "BACKGROUND", nil, 2)
        e:SetTexture(UI.SOLID_TEX)
        e:SetVertexColor(FR.pageEdge[1], FR.pageEdge[2], FR.pageEdge[3], FR.pageEdge[4])
        leaf.pageEdge[i] = e
    end
    leaf.corners = {}
    local coords = { { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }
    for _, c in ipairs(coords) do
        local t = leaf:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture(FR.corner)
        t:SetPoint(c[1], 0, 0)
        t:SetTexCoord(c[2], c[3], c[4], c[5])
        leaf.corners[#leaf.corners + 1] = t
    end
    UI.leaf = leaf

    -- the ribbon with the leaf's name: light words on red, so it is kept
    -- out of the ink (rpcNoInk) and takes no mouse
    local ribbon = CreateFrame("Frame", nil, leaf)
    ribbon.rpcNoInk = true
    ribbon:SetFrameLevel(leaf:GetFrameLevel() + 20)
    ribbon.tex = ribbon:CreateTexture(nil, "ARTWORK")
    ribbon.tex:SetAllPoints(ribbon)
    ribbon.tex:SetTexture(FR.ribbon)
    ribbon:Show()
    leaf.ribbon = ribbon
    leaf.title = ribbon:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    if UI.BookFont then UI.BookFont(leaf.title, "title", FR.titleSize) else pcall(leaf.title.SetFont, leaf.title, UI.GOLD_FONT, FR.titleSize, "") end
    leaf.title:SetTextColor(FR.titleInk[1], FR.titleInk[2], FR.titleInk[3])
    leaf.title:SetShadowColor(0.10, 0.02, 0.01, 0.9)
    leaf.title:SetShadowOffset(1, -1)
    leaf.title:SetJustifyH("CENTER")
    leaf.title:SetWordWrap(false)
    -- (kept for the files that read it; the ribbon is the leaf's heading now)
    local rule = leaf:CreateTexture(nil, "ARTWORK")
    rule:SetTexture(UI.SOLID_TEX)
    rule:SetVertexColor(L.edge[1], L.edge[2], L.edge[3], 0)
    rule:SetHeight(1)
    rule:Hide()
    leaf.rule = rule

    -- 0.8.2: the page's own brass x on its top-right corner: back to the
    -- study (a page opened straight from its key closes the window, as
    -- Escape does there). The window's x hides while a page is open.
    leaf.back = UI.BookIconButton(leaf, "close", FR.closeSize)
    leaf.back:SetFrameLevel(leaf:GetFrameLevel() + 30)
    R.leafBack = leaf.back
    leaf.back.tipTitle = "|cffffd100Back to the study|r"
    leaf.back:SetScript("OnClick", function()
        if UI.openedDirect then UI.frame:Hide() else UI.ShowSection("BOOK") end
    end)

    -- the part of the leaf a view fills
    local content = CreateFrame("Frame", nil, leaf)
    UI.content = content

    -- 0.8.1 part 5: a leaf's look. "paper" is the page bound in leather;
    -- "journal" is the ledger open on the desk (UI.PAPER.journal): the leaf
    -- takes the ledger's shape, and the view is written on its two pages.
    local function Look() return leaf.look == "journal" and UI.PAPER.journal or nil end

    -- the two pages of a ledger leaf, from the left of the view (x0, x1 of
    -- each), or nil on a plain leaf
    function UI.LeafPages()
        local J = Look()
        if not J then return nil end
        -- (0.8.2 fix: the size PlaceLeaf gave the leaf, not the one the
        -- game may not have worked out yet: the pages were split for the
        -- wider leaf while the guide's note made it shorter)
        local W = leaf.placedW or leaf:GetWidth() or 0
        local p1, p2 = J.pages[1], J.pages[2]
        local x0 = p1[1] * W + 4
        return { { 0, p1[3] * W - x0 - 4 }, { p2[1] * W - x0 + 4, p2[3] * W - x0 } }
    end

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

    local function PlaceLeaf()
        local w, h = R.Size()
        local l, t = L.margin[1] * w, L.margin[2] * h
        local r, b = l, L.margin[2] * h + (R.leafFoot or 0)
        local J = Look()
        local rw, rh = RibbonSize(w)
        if J then l, t, r, b = R.LedgerRect() end
        leaf:ClearAllPoints()
        leaf:SetPoint("TOPLEFT", R.frame, "TOPLEFT", l, -t)
        leaf:SetPoint("BOTTOMRIGHT", R.frame, "BOTTOMRIGHT", -r, b)
        -- the frame: the page inside the leather, the corners, the ribbon
        local B = J and 0 or FR.border
        paper:ClearAllPoints()
        paper:SetPoint("TOPLEFT", B, -B)
        paper:SetPoint("BOTTOMRIGHT", -B, B)
        leather:SetShown(not J)
        local e = leaf.pageEdge
        for _, t2 in ipairs(e) do t2:ClearAllPoints(); t2:SetShown(not J) end
        e[1]:SetPoint("TOPLEFT", B - 1, -(B - 1)); e[1]:SetPoint("TOPRIGHT", -(B - 1), -(B - 1)); e[1]:SetHeight(1)
        e[2]:SetPoint("BOTTOMLEFT", B - 1, B - 1); e[2]:SetPoint("BOTTOMRIGHT", -(B - 1), B - 1); e[2]:SetHeight(1)
        e[3]:SetPoint("TOPLEFT", B - 1, -(B - 1)); e[3]:SetPoint("BOTTOMLEFT", B - 1, B - 1); e[3]:SetWidth(1)
        e[4]:SetPoint("TOPRIGHT", -(B - 1), -(B - 1)); e[4]:SetPoint("BOTTOMRIGHT", -(B - 1), B - 1); e[4]:SetWidth(1)
        local cs = J and FR.ledgerCorner or FR.cornerSize
        for _, c in ipairs(leaf.corners) do c:SetSize(cs, cs) end
        ribbon:SetSize(rw, rh)
        ribbon:ClearAllPoints()
        ribbon:SetPoint("BOTTOM", leaf, "TOP", 0, J and (FR.lap - rh) or (FR.rise - rh))
        local tx = FR.text
        leaf.title:ClearAllPoints()
        leaf.title:SetPoint("TOPLEFT", ribbon, "TOPLEFT", tx[1] * rw, -tx[2] * rh)
        leaf.title:SetPoint("BOTTOMRIGHT", ribbon, "TOPLEFT", tx[3] * rw, -tx[4] * rh)
        -- what is written on it
        content:ClearAllPoints()
        leaf.back:ClearAllPoints()
        local below = rh - (J and FR.lap or FR.rise)   -- how far the ribbon hangs into the leaf
        if J then
            local W, H = w - l - r, h - t - b
            local p1, p2 = J.pages[1], J.pages[2]
            leaf.placedW, leaf.placedH = W, H
            leaf.back:SetPoint("TOPRIGHT", -2, -2)
            content:SetPoint("TOPLEFT", p1[1] * W + 4, -(p1[2] * H + 32))
            -- (0.8.2 fix: room at the foot of the pages for the status
            -- line, which lay on the ledger's page edges)
            content:SetPoint("BOTTOMRIGHT", -((1 - p2[3]) * W), (1 - p2[4]) * H + 4 + R.LEDGER_FOOT)
        else
            leaf.back:SetPoint("TOPRIGHT", -(B - 7), -(B - 7))
            content:SetPoint("TOPLEFT", B + 10, -math.max(B + 36, below + 6))
            content:SetPoint("BOTTOMRIGHT", -(B + 10), B + 14 + R.STATUS_LIFT)
        end
        -- (the status line stands on the leaf's pages: it follows them)
        if leaf.placeStatus and UI.statusOnRoom == false then leaf.placeStatus(true) end
        leaf.frameNote = string.format("%s %dx%d, leather %d px, corners %d px, ribbon %dx%d", leaf.look or "paper",
            math.floor(w - l - r + 0.5), math.floor(h - t - b + 0.5), J and 0 or B, cs, rw, rh)
    end
    function UI.SetLeafLook(look)
        look = look or "paper"
        local J = (look == "journal") and UI.PAPER.journal or nil
        leaf.look = look
        if J then
            paper:SetTexture(J.tex)
            paper:SetVertexColor(1, 1, 1)
        else
            paper:SetTexture(L.paper)
            paper:SetVertexColor(L.tint[1], L.tint[2], L.tint[3])
        end
        PlaceLeaf()
        for _, fn in ipairs(UI.leafLookHooks) do pcall(fn, look) end
    end
    UI.leafLookHooks = {}
    R.LEDGER_FOOT = 18
    R.STATUS_LIFT = 22   -- (11 Dec: 9 still sat on the dark foot)
    PlaceLeaf()
    UI.AddReflow(PlaceLeaf)
    -- 0.8.1: room kept free under the leaf (the guide's note stands there,
    -- so it never covers the leaf); 0 gives it back
    function R.SetLeafFoot(px)
        px = math.max(0, math.floor(px or 0))
        if px == (R.leafFoot or 0) then return end
        R.leafFoot = px
        PlaceLeaf()
        -- (0.8.2 fix: what is laid out by the leaf's size follows it, as
        -- when the window changes size: the Journal kept the pages of the
        -- taller leaf while the guide's note stood under it)
        if UI.Reflow then UI.Reflow() end
    end

    -- the status line: at the foot of the open leaf, or of the room
    local function PlaceStatus(onLeaf)
        local bar = UI.statusBar
        bar:ClearAllPoints()
        if onLeaf then
            -- (0.8.1 fix part 5: on the page, clear of the leather and its corners)
            local J = Look()
            if J and leaf.placedW then
                -- (0.8.2 fix: on the ledger, at the foot of its pages, not
                -- on the page edges under them)
                local W, H = leaf.placedW, leaf.placedH
                local p1, p2 = J.pages[1], J.pages[2]
                -- (11 Dec: the ledger's foot line stands lifted clear of the page's dark foot too)
                local lift = 4 + R.STATUS_LIFT
                bar:SetPoint("BOTTOMLEFT", leaf, "BOTTOMLEFT", p1[1] * W + 8, (1 - p1[4]) * H + lift)
                -- (1.0.1, the author 4 Dec: the line ran on under the right
                -- page's words; it stays on the left page now, two lines
                -- at most)
                bar:SetPoint("BOTTOMRIGHT", leaf, "BOTTOMLEFT", p1[3] * W - 40, (1 - p1[4]) * H + lift)
            else
                -- (1.1.1: lifted clear of the page's dark foot)
                local inset = T.leaf.frame.border + R.STATUS_LIFT
                bar:SetPoint("BOTTOMLEFT", leaf, "BOTTOMLEFT", T.leaf.frame.cornerSize, inset)
                bar:SetPoint("BOTTOMRIGHT", leaf, "BOTTOMRIGHT", -T.leaf.frame.cornerSize, inset)
            end
        else
            bar:SetPoint("BOTTOMLEFT", UI.frame, "BOTTOMLEFT", 28, 8)
            bar:SetPoint("BOTTOMRIGHT", UI.frame, "BOTTOMRIGHT", -28, 8)
        end
        UI.statusOnRoom = not onLeaf
    end
    leaf.placeStatus = PlaceStatus

    -- sec: an entry of UI.sections (its title heads the leaf), or nil for
    -- the bare room
    -- 0.8.1 part 6: the leaf slides up from the desk and settles, and
    -- slides back down when it closes (Animations)
    function UI.ShowLeaf(sec)
        if sec then
            -- (the book's title face again: the game may load it late)
            if UI.BookFont then UI.BookFont(leaf.title, "title", T.leaf.frame.titleSize) end
            leaf.title:SetText(tostring(sec.title or ""))
            leaf.back.tipTitle = UI.openedDirect and "|cffffd100Close|r" or "|cffffd100Back to the study|r"
            leaf.back.tipText = UI.openedDirect and "Closes Retold. The Escape key does the same."
                or "Closes this page. The Escape key does the same."
            if (sec.look or "paper") ~= leaf.look then UI.SetLeafLook(sec.look) end
            -- 0.8.1 fix part 5: the frame each leaf showed in, for the log
            local note = tostring(sec.title or "?") .. ": " .. tostring(leaf.frameNote)
            if leaf.lastNote ~= note then
                leaf.lastNote = note
                ns.Debug("ui", "leaf frame: " .. note)
                if ns.SelfCheckSeen then ns.SelfCheckSeen("leaf frame", tostring(sec.title or "?") .. " " .. tostring(leaf.look or "paper")) end
            end
            R.veil:Show()
            local fresh = not leaf:IsShown() or UI.motion.Leaving(leaf)
            UI.motion.CancelLeave(leaf)
            leaf:Show()
            if fresh then UI.motion.Enter(leaf, "leaf") end
        elseif leaf:IsShown() and not UI.motion.Leaving(leaf) then
            UI.motion.Leave(leaf, "leaf", function()
                leaf:Hide()
                R.veil:Hide()
            end)
        end
        PlaceStatus(sec ~= nil)
    end
    PlaceStatus(false)
end

-- =========================================================
-- A sheet of paper lying over the room (the first visit's letter, the
-- guide's notes, the What's new page): the theme's paper under a thin
-- edge. R.Ink colors a line for it ("head", "muted" or the body ink) and
-- R.OnSheet takes the shadow off a FontString, which paper does not want.
-- =========================================================
function R.Sheet(f)
    local s = T.sheet
    UI.Skin(f, "sheet", { edge = s.edge })
    f.paper = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.paper:SetPoint("TOPLEFT", 1, -1)
    f.paper:SetPoint("BOTTOMRIGHT", -1, 1)
    f.paper:SetTexture(s.paper)
    return f
end

function R.Ink(text, kind)
    local s = T.sheet
    return "|cff" .. ((kind == "head" and s.head) or (kind == "muted" and s.muted) or s.inkHex) .. tostring(text or "") .. "|r"
end

function R.OnSheet(fs, width, justify)
    fs:SetShadowColor(0, 0, 0, 0)
    fs:SetTextColor(T.sheet.ink[1], T.sheet.ink[2], T.sheet.ink[3])
    if width then fs:SetWidth(width) end
    fs:SetJustifyH(justify or "LEFT")
    if fs.SetSpacing then fs:SetSpacing(2) end
    return fs
end

-- The window's close button, over everything
do
    local x = UI.CloseButton(UI.frame)
    x:SetFrameLevel(base + 170)
    x:SetPoint("TOPRIGHT", -8, -8)
    x.tipTitle = "|cffffd100Close|r"
    x.tipText = "Closes Retold. The book button opens it again."
    x:SetScript("OnClick", function() UI.frame:Hide() end)
    -- (0.8.2: only in the bare study; a page, book or close-up has its own)
    UI.closeBtn = x
    UI.SyncCloseButton()
end

-- brass corners over the painting's corners (0.8.1: and over the
-- window's frame, UI_Window.lua)
do
    local top = Layer(156)
    local coords = { { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }
    for _, c in ipairs(coords) do
        local t = top:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(T.leaf.corner)
        t:SetSize(30, 30)
        t:SetPoint(c[1], 0, 0)
        t:SetTexCoord(c[2], c[3], c[4], c[5])
    end
end

-- The light follows the clock while the window is open
UI.frame:HookScript("OnShow", function()
    R.ApplyLight()
    R.SyncDimmer()
end)
do
    local acc = 0
    R.frame:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 60 then return end
        acc = 0
        R.ApplyLight()
    end)
end
R.ApplyLight(true)

-- 1.0: a time of day chosen in Options shows at once
ns.Listen("setting", function(key)
    if key ~= "roomTime" then return end
    R.ApplyLight(true)
    if UI.roomMotion and UI.roomMotion.Sync then pcall(UI.roomMotion.Sync) end
end)
