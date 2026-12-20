local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE AWAY STAGE (1.4.0, reading by the fire while you're away; the locked
-- design of 19 Dec). Its own layer over the game, never the main window:
--   * the veil: the whole screen, a deep warm sepia-black at 96 percent (the
--     fireside portrait, 20 Dec: the game's HUD and other addons' panels
--     never show round the study); a click on it closes the view;
--   * the stage: 1.6 wide to 1 high in the middle of the screen, on strata
--     FULLSCREEN, so the game's own dialogs (FULLSCREEN_DIALOG and up) stay
--     over it. Back to front: its warm ground, the live Study room (hosted by
--     UI_AwayRoom.lua) under a warm dark reading scrim, the player's own
--     figure as a fireside portrait (UI.reader, here), a soft warm wash
--     (fireGlow), the soft dark edges and the foot fade the figure's chest
--     dissolves into (AW.edges, above the wash so it never draws the stage's
--     box back), the words (UI_Away.lua), and on the bottom row the small
--     links, the small open book (away-open-book; a click opens the story)
--     and the envelope (UI_FireLetter.lua).
-- The two paintings (the open book, the envelope) come only through the art
-- door (ns.Art, space "away"), their rects only from its table. Numbers: UI.AWAY_THEME (UI_AwayTheme.lua).
--
--   AW.Layout()          sizes and places everything for the screen now
--   AW.ShowStage(info)   AW.HideStage(why)
-- =========================================================
local A = ns.Art
local T = UI.AWAY_THEME
local RT = UI.ROOM_THEME.away
local AW = { lines = nil, at = 0, token = 0, pages = 0 }
UI.away = AW

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- =========================================================
-- THE READER: your own figure on the stage (moved here from UI_Reader.lua
-- in Build 6A, when the old study's chair back and Companions book left).
-- Your own character, drawn live, stands in the lit study turned a little
-- toward the story, framed head to waist like a portrait; the foot fade
-- (AW.edges) dissolves the chest and arms. The game's plain standing idle, never a sit, nothing in the hands,
-- the helm off and the weapons put away. The size and height come from the
-- model's own bounding box (RD.Compute: a natural curve, so a short race
-- stays short and a tall one never reaches the top of the box or the text
-- column); a race's row (UI.AWAY_THEME.framing) is a multiplier and an
-- offset on that, and the numbers used when the game gives no box. A 3D
-- figure does not fade or hide with its parent: the stage shows and hides
-- it by hand, and each is logged.
--   UI.reader.Attach(parent)   the figure's box on the stage (once)
--   UI.reader.Show(opts)       opts: { race, sex (2 man, 3 woman), test, unit ("player" or "target") }
--   UI.reader.Compute(box, row) -> scale, lift, how, info (pure: the box is { minX, minY, minZ, maxX, maxY, maxZ })
--   UI.reader.Hide(why)        UI.reader.Shown()
--   UI.reader.RowFor(race, sex) -> row, its name
-- =========================================================
local RD = {}
UI.reader = RD
do
local HEAD_SLOT = 1
local function Theme() return UI.AWAY_THEME and UI.AWAY_THEME.figure or {} end
local function Framing() return UI.AWAY_THEME and UI.AWAY_THEME.framing or {} end

-- The framing row of a race and sex: { scale, lift, aside [, turn] } and its name
-- (a fourth number, when a row has one, replaces the figure's turn for that row)
-- ("Gnome woman", or "default")
function RD.RowFor(race, sex)
    local F = Framing()
    local r = race and F[race]
    local own = r and ((sex == 3) and r.f or r.m)
    if own then return own, r.name .. ((sex == 3) and " woman" or " man") end
    return F.default or { 1, 0, 0 }, "default"
end

local holder, scene
function RD.Attach(parent)
    if holder then return holder end
    holder = CreateFrame("Frame", nil, parent)
    holder:SetFrameLevel((parent:GetFrameLevel() or 0) + 2)
    holder:Hide()
    ns.WatchFrame(holder, "away figure")
    RD.holder = holder
    return holder
end

local function Scene()
    if scene ~= nil then return scene or nil end
    scene = false
    if not holder then return nil end
    local ok, m = pcall(CreateFrame, "ModelScene", nil, holder)
    if not ok or not m or not m.CreateActor then
        ns.Debug("warn", "reader: this client has no ModelScene")
        return nil
    end
    m:SetAllPoints(holder)
    m:SetFrameLevel(holder:GetFrameLevel())
    m:EnableMouse(false)
    if m.EnableMouseWheel then pcall(m.EnableMouseWheel, m, false) end
    pcall(m.SetCameraNearClip, m, 0.1)
    pcall(m.SetCameraFarClip, m, 100)
    pcall(m.SetCameraFieldOfView, m, Theme().fov or 0.5)
    local okA, actor = pcall(m.CreateActor, m)
    if not okA or not actor then return nil end
    m.actor = actor
    scene = m
    RD.scene = m
    return m
end

-- The camera: straight on, level (no tilt), pulled back: `cam.d` yards from
-- the figure, `cam.z` yards above its feet
local function Camera(m)
    local TH = Theme()
    local cam = TH.cam or { d = 3.40, z = 1.45 }
    pcall(m.SetCameraPosition, m, cam.d, 0, cam.z)
    pcall(m.SetCameraOrientationByYawPitchRoll, m, math.pi, 0, 0)
    RD.cam = { d = cam.d, z = cam.z }
end

-- warm from the fire on the left. Each call is guarded (a function this
-- client lacks would fail silently), so the self-check line "away light"
-- says for each whether it exists and was taken, and what the scene reads
-- back: if the figure still looks full-bright against the dimmed study, this
-- line tells whether the client ignores the calls or only needs them enabled.
local function Light(m)
    local L = Theme().light
    if not L then return end
    local said = {}
    local function Call(name, ...)
        local f = m[name]
        if type(f) ~= "function" then said[#said + 1] = name .. " missing" return end
        local ok = pcall(f, m, ...)
        said[#said + 1] = name .. (ok and " ok" or " refused")
    end
    Call("SetLightVisible", true)
    -- the game's own name for a directional light, never a bare number (a
    -- bare 1 drew every figure black on 20 Dec)
    local E = _G["Enum"]
    local dirType = type(E) == "table" and type(E.ModelLightType) == "table" and E.ModelLightType.Directional
    if dirType ~= nil then Call("SetLightType", dirType) else said[#said + 1] = "no directional light type named" end
    Call("SetLightDirection", L.dir[1], L.dir[2], L.dir[3])
    Call("SetLightDiffuseColor", L.diffuse[1], L.diffuse[2], L.diffuse[3])
    Call("SetLightAmbientColor", L.ambient[1], L.ambient[2], L.ambient[3])
    local back = {}
    local function Read(name)
        local f = m[name]
        if type(f) ~= "function" then back[#back + 1] = name .. " missing" return end
        local ok, a, b, c = pcall(f, m)
        if not ok then back[#back + 1] = name .. " refused" return end
        local nums = {}
        for _, v in ipairs({ a, b, c }) do
            if type(v) == "number" then nums[#nums + 1] = string.format("%.2f", v)
            elseif v ~= nil then nums[#nums + 1] = tostring(v) end
        end
        back[#back + 1] = name .. " " .. (#nums > 0 and table.concat(nums, ",") or "nil")
    end
    Read("IsLightVisible"); Read("GetLightType"); Read("GetLightDirection"); Read("GetLightDiffuseColor"); Read("GetLightAmbientColor")
    local line = string.format("asked dir %.2f,%.2f,%.2f (directional = %s) diffuse %.2f,%.2f,%.2f ambient %.2f,%.2f,%.2f; calls: %s; reads back: %s",
        L.dir[1], L.dir[2], L.dir[3], tostring(dirType), L.diffuse[1], L.diffuse[2], L.diffuse[3], L.ambient[1], L.ambient[2], L.ambient[3], table.concat(said, ", "), table.concat(back, ", "))
    line = line .. string.format("; hearth flicker %s", (L.flicker and ns.Get("roomMotion") ~= false) and
        string.format("on, +/- %.0f%%", (L.flicker.share or 0) * 100) or "off (Animate the study off)")
    RD.lightProof = line
    if ns.SelfCheckNote then ns.SelfCheckNote("away light", line) end
    ns.Debug("ui", "away light " .. line)
end

-- The hearth flicker on the figure: the diffuse light's strength times `k`
-- (1 = the theme's base). Called by the view's driver (UI_AwayLife.lua)
-- while the view shows and Animate the study is on; RD.Flicker(1) puts the
-- base back. What it really did is kept for the self-check ("away flicker").
local flick = { n = 0, refused = 0 }
RD.flick = flick
function RD.Flicker(k)
    local L = Theme().light
    local m = scene
    if not (L and m and type(m.SetLightDiffuseColor) == "function") then return false end
    k = tonumber(k) or 1
    local ok = pcall(m.SetLightDiffuseColor, m, math.min(1, L.diffuse[1] * k), math.min(1, L.diffuse[2] * k), math.min(1, L.diffuse[3] * k))
    if ok then
        flick.n = flick.n + 1
        if k ~= 1 then
            flick.lo = math.min(flick.lo or k, k)
            flick.hi = math.max(flick.hi or k, k)
        end
    else
        flick.refused = flick.refused + 1
    end
    return ok
end
function RD.FlickerProve(why)
    local line = string.format("%s: %d sets (%d refused), strength %s to %s of the base",
        tostring(why), flick.n, flick.refused,
        flick.lo and string.format("%.2f", flick.lo) or "never moved", flick.hi and string.format("%.2f", flick.hi) or "-")
    local m = scene
    if m and type(m.GetLightDiffuseColor) == "function" then
        local ok, r, g, b = pcall(m.GetLightDiffuseColor, m)
        if ok and type(r) == "number" then line = line .. string.format(", reads back %.2f,%.2f,%.2f", r, g or 0, b or 0) end
    end
    if ns.SelfCheckNote then ns.SelfCheckNote("away flicker", line) end
    ns.Debug("ui", "away flicker " .. line)
    flick.n, flick.refused, flick.lo, flick.hi = 0, 0, nil, nil
    return line
end

-- The model's raw bounding box as six numbers { minX, minY, minZ, maxX, maxY,
-- maxZ } (yards), or nil while it isn't loaded or the client says nothing
local function ReadBox(a)
    if not a or not a.GetActiveBoundingBox then return nil end
    local ok, b1, b2, b3, b4, b5, b6 = pcall(a.GetActiveBoundingBox, a)
    if not ok or b1 == nil then return nil end
    local t
    if type(b1) == "number" then
        t = { b1, b2, b3, b4, b5, b6 }
    else
        -- (two points with x, y and z)
        local okp, v = pcall(function() return { b1.x, b1.y, b1.z, b2.x, b2.y, b2.z } end)
        t = okp and v or nil
    end
    if not t then return nil end
    for i = 1, 6 do if type(t[i]) ~= "number" then return nil end end
    return t
end
RD.ReadBox = ReadBox

-- The size and the height of the figure from its own box. `box` as ReadBox
-- gives it (nil: no box yet), `row` the race's { scale, lift, aside [, turn] }.
-- Height is z; the side to side width is y (the camera looks along x, so x is
-- the model's depth, snout to tail: logged, never used for the size).
-- Returns scale, lift (yards), "box" or "fallback", and what it worked from.
-- The camera sees `cam.d * 2 * tan(fov / 2)` yards from the top to the foot of
-- the figure's box, centred `cam.z` yards above the feet; the box's top is the
-- stage's top (rect y 0), so a share of the stage's height under the top is a
-- known number of yards.
function RD.Compute(box, row)
    local TH = Theme()
    local F, cam, fov = TH.frame or {}, TH.cam or { d = 3.40, z = 1.45 }, TH.fov or 0.5
    local rect = TH.rect or { 0, 0, 1, 0.98 }
    row = row or { 1, 0, 0 }
    local rs, rl = row[1] or 1, row[2] or 0
    local seen = 2 * cam.d * math.tan(fov / 2)
    local zTop = cam.z + seen / 2
    local perStage = seen / (rect[4] or 1)
    local function HeadZ(room) return zTop - (room - (rect[2] or 0)) * perStage end
    if not box then
        return (F.fallbackScale or 0.85) * rs, (F.fallbackLift or 0.08) + rl, "fallback", { zTop = zTop }
    end
    local h = box[6] - box[3]
    local w = box[5] - box[2]
    local d = box[4] - box[1]
    local short, full, tallH = F.short or 1.50, F.full or 1.80, F.tallH or 2.00
    local shortScale = F.shortScale or 0.88
    -- by height: a smooth curve with no jump (short ones a little small, then
    -- 1.00, then the tall drawn at tallH / h)
    local base
    if h <= short then
        base = shortScale
    elseif h < full then
        base = shortScale + (1 - shortScale) * (h - short) / (full - short)
    else
        base = math.min(1, tallH / math.max(h, 0.01))
    end
    -- by width, side to side only
    base = math.min(base, (F.wideW or 1.40) / math.max(w, 0.01))
    -- pulled back: medium and tall figures a share smaller, eased in from
    -- `short` (none) to `full` (all of it); never under `least`
    local pb = math.max(0, math.min(1, (h - short) / math.max(full - short, 0.01)))
    base = base * (1 - (1 - (F.back or 1)) * pb)
    base = math.max(F.least or 0.60, math.min(1, base))
    local scale = base * rs
    -- the head's room under the stage's top: short ones sit lower, tall ones
    -- never closer than `roomLeast`
    local u = math.max(0, math.min(1, (h - short) / (tallH - short)))
    local room = (F.roomShort or 0.40) + ((F.roomTall or 0.30) - (F.roomShort or 0.40)) * u
    room = math.max(room, F.roomLeast or 0.28)
    -- medium and tall stand a little lower (the crisp foot cut takes them at
    -- mid chest); eased in like `back`, so a short one never moves
    room = room + (F.drop or 0) * pb
    local lift = HeadZ(room) - box[6] * scale + rl
    return scale, lift, "box", { h = h, w = w, d = d, base = base, room = room, zTop = zTop, perStage = perStage }
end

-- Where the head and the feet stand on the stage (shares of its height from
-- the top) for a fit, and whether the feet are under the foot fade
function RD.Where(box, scale, lift, fadeTop)
    if not box then return nil end
    local TH = Theme()
    local cam, fov, rect = TH.cam or { d = 3.40, z = 1.45 }, TH.fov or 0.5, TH.rect or { 0, 0, 1, 0.98 }
    local seen = 2 * cam.d * math.tan(fov / 2)
    local zTop = cam.z + seen / 2
    local function Y(z) return (rect[2] or 0) + (zTop - z) / seen * (rect[4] or 1) end
    local head, feet = Y(box[6] * scale + lift), Y(box[3] * scale + lift)
    return { head = head, feet = feet, feetHidden = fadeTop and feet >= fadeTop or nil }
end

-- the pose on a loaded model (asked again a moment later: the game sets
-- some of it back while the model is still loading). The size and height are
-- read from the model's own box each time it is asked, with the model put
-- back to its natural size and place first so the box is the raw one; when
-- no box is there yet, the last good fit stays and else the safe numbers.
-- The animation is set only when the game reads back another one (or cannot
-- say): setting the same idle again restarts it in view.
local function Pose(a, row)
    local TH = Theme()
    local used = RD.used
    if a.SetAnimation then
        local want = RD.anim or TH.anim or 0
        local now
        if a.GetAnimation then
            local ok, v = pcall(a.GetAnimation, a)
            now = ok and v or nil
        end
        if now ~= want then
            pcall(a.SetAnimation, a, want)
            if used then used.animSets = (used.animSets or 0) + 1 end
        end
    end
    if a.SetYaw then pcall(a.SetYaw, a, row[4] or TH.turn or 0) end
    if a.SetPitch then pcall(a.SetPitch, a, 0) end
    if a.SetScale then pcall(a.SetScale, a, 1) end
    if a.SetPosition then pcall(a.SetPosition, a, 0, 0, 0) end
    local box = ReadBox(a)
    local scale, lift, how, info
    if not box and used and used.fit and used.fit.how == "box" then
        scale, lift, how, info = used.fit.scale, used.fit.lift, "box", used.fit.info
        box = used.fit.box
    else
        scale, lift, how, info = RD.Compute(box, row)
    end
    if a.SetScale then pcall(a.SetScale, a, scale) end
    if a.SetPosition then pcall(a.SetPosition, a, 0, row[3] or 0, lift) end
    if a.UndressSlot then pcall(a.UndressSlot, a, HEAD_SLOT) end
    if used then
        used.scale, used.lift = scale, lift
        used.fit = { scale = scale, lift = lift, how = how, info = info, box = box }
    end
    return how
end

-- The loaded model's height as drawn (yards), or nil while it isn't loaded
local function Height(a, scale)
    local b = ReadBox(a)
    if not b then return nil end
    return (b[6] - b[3]) * (scale or 1)
end

-- What the game says of the figure now, for the self-check
local function Report(why)
    local u = RD.used
    if not u then return end
    local a = scene and scene.actor
    local loaded
    if a and a.IsLoaded then
        local ok, v = pcall(a.IsLoaded, a)
        loaded = ok and (v == true)
    end
    local fit = u.fit or {}
    local h = fit.info and fit.info.h and fit.info.h * (u.scale or 1) or nil
    local hw, hh = 0, 0
    if holder then hw, hh = tonumber(holder:GetWidth()) or 0, tonumber(holder:GetHeight()) or 0 end
    local where = fit.box and RD.Where(fit.box, u.scale or 1, u.lift or 0, AW.FadeTopShare and AW.FadeTopShare()) or nil
    local plays = RD.Playing and RD.Playing()
    local info = fit.info or {}
    local line = string.format("%s: race %s, sex %s, row %s (%.2f, %.2f, %.2f), fit %s scale %.2f lift %.2f room %s yaw %.2f, box %dx%d, model %s, height %s, side width %s, depth %s, plays %s (set %d times)%s",
        tostring(why), tostring(u.race), tostring(u.sex), u.rowName, (u.row and u.row[1]) or 1, (u.row and u.row[2]) or 0, u.aside or 0,
        tostring(fit.how or "none"), u.scale or 0, u.lift or 0, info.room and string.format("%.3f", info.room) or "-", (u.row and u.row[4]) or Theme().turn or 0,
        math.floor(hw + 0.5), math.floor(hh + 0.5), loaded and "loaded" or "not reported",
        h and string.format("%.2f", h) or "unknown",
        info.w and string.format("%.2f", info.w) or "unknown", info.d and string.format("%.2f", info.d) or "unknown",
        tostring(plays), u.animSets or 0,
        where and string.format(", head %.0f%% from the top, feet at %.0f%% (%s)", where.head * 100, where.feet * 100,
            where.feetHidden == nil and "fade line unknown" or (where.feetHidden and "under the foot fade" or "FEET SHOW ABOVE THE FADE")) or "")
    RD.lastReport = line
    if ns.SelfCheckNote then ns.SelfCheckNote("away figure", line) end
    ns.Debug("ui", "away figure " .. line)
    if AW.ProvePose then pcall(AW.ProvePose, why) end
end
RD.Report = Report

-- The tester commands: hold an animation of the game's on the figure (nil: the
-- standing idle again), and put the pose up again as it stands now
function RD.Repose()
    local a = scene and scene.actor
    if not (a and RD.used and RD.used.row) then return false end
    Pose(a, RD.used.row)
    return true
end
function RD.Hold(id)
    RD.anim = id
    return RD.Repose()
end
function RD.Playing()
    local a = scene and scene.actor
    if not (a and a.GetAnimation) then return nil end
    local ok, v = pcall(a.GetAnimation, a)
    return ok and v or nil
end

-- Stands the figure in the room. False when this client can't draw it or the
-- player left the chair empty (Options). opts.unit: "player" (the default) or
-- "target" (a tester's look at any other model).
function RD.Show(opts)
    opts = opts or {}
    if not holder then return false end
    if ns.Get("readerShown") == false and not opts.test then
        RD.Hide("left empty (Options)")
        return false
    end
    local m = Scene()
    if not m then return false end
    local a = m.actor
    local unit = opts.unit or "player"
    local myRace = UnitRace and ns.SafeNum(select(3, UnitRace(unit))) or nil
    local mySex = UnitSex and ns.SafeNum(UnitSex(unit)) or nil
    local race = opts.race or myRace
    local sex = opts.sex or mySex
    -- (opts.race: the game draws your own character as that race, in your
    -- own body: Forever ignores a sex asked of SetModelByUnit, 20 Dec shots)
    RD.asked = { race = opts.race, unit = unit }
    local ok = pcall(a.SetModelByUnit, a, unit, true, true, true, true, false, opts.race)
    if not ok then
        ns.Debug("warn", "reader: SetModelByUnit refused")
        return false
    end
    local row, rowName = RD.RowFor(race, sex)
    RD.used = { race = race, sex = sex, row = row, rowName = rowName, unit = unit,
        scale = row[1] or 1, lift = row[2] or 0, aside = row[3] or 0 }
    Camera(m)
    Light(m)
    Pose(a, row)
    pcall(a.SetScript, a, "OnModelLoaded", function()
        Pose(a, row)
        Report("loaded")
    end)
    local used = RD.used
    if C_Timer and C_Timer.After then
        -- (the model loads on its own time: the box is read again a moment later)
        C_Timer.After(0.15, function() if RD.used == used then Pose(a, row) end end)
        C_Timer.After(0.3, function() if RD.used == used then Pose(a, row) end end)
        C_Timer.After(1.0, function() if RD.used == used and holder:IsShown() then Pose(a, row) Report("after a second") end end)
    end
    m:Show()
    holder:Show()
    Report("shown")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("away figure", "shown: " .. rowName) end
    return true
end

function RD.Hide(why)
    if not holder then return end
    local was = holder:IsShown()
    holder:Hide()
    if scene and scene.actor then pcall(scene.actor.ClearModel, scene.actor) end
    if was then
        ns.Debug("ui", "away figure hidden: " .. tostring(why or "closed"))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("away figure", "hidden: " .. tostring(why or "closed")) end
    end
    RD.used = nil
    RD.anim = nil
end

-- What the game says the actor loaded, for the shots command: the race and
-- sex enum asked, the model file id and the active bounding box
function RD.Facts()
    local a = scene and scene.actor
    local asked = RD.asked or {}
    local out = { string.format("unit %s, asked race %s", tostring(asked.unit or "player"), tostring(asked.race)) }
    if not a then out[#out + 1] = "no actor" return table.concat(out, ", ") end
    if a.GetModelFileID then
        local ok, v = pcall(a.GetModelFileID, a)
        out[#out + 1] = "model file " .. (ok and tostring(v) or "refused")
    else
        out[#out + 1] = "no GetModelFileID"
    end
    if a.GetActiveBoundingBox then
        local ok, b1, b2, b3, b4, b5, b6 = pcall(a.GetActiveBoundingBox, a)
        if not ok or b1 == nil then
            out[#out + 1] = "box " .. (ok and "not loaded" or "refused")
        elseif type(b1) == "number" then
            out[#out + 1] = string.format("box x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f (depth x %.2f, side width y %.2f, height %.2f)",
                b1, b4 or 0, b2 or 0, b5 or 0, b3 or 0, b6 or 0, (b4 or 0) - b1, (b5 or 0) - (b2 or 0), (b6 or 0) - (b3 or 0))
        else
            local okx, txt = pcall(function()
                local lo, hi = b1, b2
                return string.format("box x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f (depth x %.2f, side width y %.2f, height %.2f)",
                    lo.x, hi.x, lo.y, hi.y, lo.z, hi.z, hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
            end)
            out[#out + 1] = okx and txt or ("box " .. type(b1))
        end
    else
        out[#out + 1] = "no GetActiveBoundingBox"
    end
    local b = ReadBox(a)
    if b then
        out[#out + 1] = string.format("raw box (minX %.3f, minY %.3f, minZ %.3f, maxX %.3f, maxY %.3f, maxZ %.3f)", b[1], b[2], b[3], b[4], b[5], b[6])
    end
    local u = RD.used
    if u and u.fit then
        out[#out + 1] = string.format("fit %s: scale %.3f, lift %.3f, aside %.2f, yaw %.2f", tostring(u.fit.how), u.scale or 0, u.lift or 0,
            u.aside or 0, (u.row and u.row[4]) or Theme().turn or 0)
    end
    return table.concat(out, ", ")
end

function RD.Shown() return holder and holder:IsShown() or false end
end

-- ---------------------------------------------------------
-- The veil over the whole game
-- ---------------------------------------------------------
-- (96 percent dark: the game does not show through; a click still closes)
local veil = CreateFrame("Button", nil, UIParent)
veil:SetFrameStrata("FULLSCREEN")
veil:SetFrameLevel(1)
if veil.SetIgnoreParentAlpha then veil:SetIgnoreParentAlpha(true) end
veil:SetAllPoints(UIParent)
veil:RegisterForClicks("LeftButtonUp", "RightButtonUp")
veil.tex = veil:CreateTexture(nil, "BACKGROUND")
veil.tex:SetAllPoints(veil)
veil.tex:SetTexture(UI.SOLID_TEX)
veil.tex:SetVertexColor(T.veil.color[1], T.veil.color[2], T.veil.color[3], T.veil.alpha)
veil:Hide()
ns.WatchFrame(veil, "away veil")
AW.veil = veil

-- ---------------------------------------------------------
-- The stage
-- ---------------------------------------------------------
local stage = CreateFrame("Button", nil, UIParent)
stage:SetFrameStrata("FULLSCREEN")
stage:SetFrameLevel(10)
if stage.SetIgnoreParentAlpha then stage:SetIgnoreParentAlpha(true) end
stage:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
stage:SetSize(1040, 650)
stage:RegisterForClicks("LeftButtonUp", "RightButtonUp")
stage:Hide()
ns.WatchFrame(stage, "away stage")
-- (AW.scene and AW.frame: what other files ask, "is the away view up")
AW.stage, AW.scene, AW.frame = stage, stage, stage
local BASE = stage:GetFrameLevel() or 10
-- Back to front: the live Study room (UI_AwayRoom.lua) sits at `study` and up
-- (its own layers take about a dozen levels, the visible ones the first
-- seven), then the reading scrim over all of it, then the figure, the warm
-- wash, the soft edges and the foot fade (above the wash: the wash is added
-- over the whole stage and would draw its box back), the words, the small
-- open book and the envelope, the links, the curtain (over everything of
-- the stage) and the look page.
AW.LEVELS = { study = BASE + 1, scrim = BASE + 16, figure = BASE + 17, wash = BASE + 19, edges = BASE + 20, words = BASE + 21, book = BASE + 23, envelope = BASE + 23,
    links = BASE + 25, curtain = BASE + 27, sheet = BASE + 35 }

-- the stage's own warm ground, under the live room (seen only if the room
-- cannot be hosted)
local ground = stage:CreateTexture(nil, "BACKGROUND", nil, -8)
ground:SetAllPoints(stage)
AW.ground = ground
ground:SetTexture(UI.SOLID_TEX)
ground:SetVertexColor(unpack(T.stage.ground))

-- the figure's box
local holder = UI.reader and UI.reader.Attach and UI.reader.Attach(stage)
if holder then holder:SetFrameLevel(AW.LEVELS.figure) end

-- the warm wash (fireGlow), over the painting and the figure
local wash = CreateFrame("Frame", nil, stage)
wash:SetAllPoints(stage)
wash:SetFrameLevel(AW.LEVELS.wash)
wash.tex = wash:CreateTexture(nil, "ARTWORK")
wash.tex:SetAllPoints(wash)
wash.tex:SetTexture(UI.SOLID_TEX)
wash.tex:SetVertexColor(T.glow.color[1], T.glow.color[2], T.glow.color[3])
pcall(wash.tex.SetBlendMode, wash.tex, "ADD")
AW.glow = wash

-- the soft edges and the foot fade (UI.AWAY_THEME.edges), in the veil's colour,
-- inside the stage: top, left and right fade inward from the stage's edge;
-- the foot, across the whole width, is clear at edges.foot[1], dark at
-- edges.foot[2] and solid from there to the foot. The figure's chest and
-- arms dissolve into it like a portrait's vignette.
local EG = T.edges
local edges = CreateFrame("Frame", nil, stage)
edges:SetAllPoints(stage)
edges:SetFrameLevel(AW.LEVELS.edges)
if edges.EnableMouse then edges:EnableMouse(false) end
ns.WatchFrame(edges, "away edges")
AW.edges = edges
local edgeParts = {}
-- (SetGradient takes colour objects on this client; with none, a plain band
-- at the mean)
local function Fade(name, dir, a0, a1)
    local t = edges:CreateTexture(nil, "ARTWORK")
    t:SetTexture(UI.SOLID_TEX)
    t.name = name
    local c = T.veil.color
    local ok = false
    if a0 ~= a1 and t.SetGradient and CreateColor then
        t:SetVertexColor(1, 1, 1, 1)
        ok = pcall(t.SetGradient, t, dir, CreateColor(c[1], c[2], c[3], a0), CreateColor(c[1], c[2], c[3], a1))
    end
    if not ok then t:SetVertexColor(c[1], c[2], c[3], a0 == a1 and a0 or (a0 + a1) / 2) end
    t.gradient = ok or a0 == a1
    edgeParts[#edgeParts + 1] = t
    edgeParts[name] = t
    return t
end
-- (HORIZONTAL runs left to right, VERTICAL from the foot up)
Fade("top", "VERTICAL", 0, EG.alpha)
Fade("left", "HORIZONTAL", EG.alpha, 0)
Fade("right", "HORIZONTAL", 0, EG.alpha)
-- (the foot: a tight feather, then fully solid: a crisp cut, no half-dark
-- ghost of a waist or a hanging arm)
local FA = EG.footAlpha or EG.alpha
Fade("foot", "VERTICAL", FA, 0)
Fade("footSolid", "VERTICAL", FA, FA)
AW.edgeParts = edgeParts

-- the front: the words' layer (UI_Away.lua writes on it), the corner lines
local front = CreateFrame("Frame", nil, stage)
front:SetAllPoints(stage)
front:SetFrameLevel(AW.LEVELS.words)
AW.front = front

-- the small open book on the bottom row, left of the envelope: a click opens
-- the story being told.
local book = CreateFrame("Button", nil, stage)
book:SetFrameLevel(AW.LEVELS.book)
book:RegisterForClicks("LeftButtonUp")
book.tex = book:CreateTexture(nil, "ARTWORK")
book.tex:SetAllPoints(book)
ns.WatchFrame(book, "away open book")
AW.book = book

-- ---------------------------------------------------------
-- The corner lines
-- ---------------------------------------------------------
local INK = RT.ink
local F = UI.BOOK_THEME and UI.BOOK_THEME.fonts or {}
-- the book's faces go through UI.BookFont (a face that loads late is set
-- again by itself); only a def that is not one of the book's (the game's
-- own letters) is set by hand
local function Font(fs, def, size)
    for kind, f in pairs(F) do
        if f == def then UI.BookFont(fs, kind, size); return end
    end
    pcall(fs.SetFont, fs, (def and def.file) or "Fonts\\FRIZQT__.TTF", size, "")
end
AW.Font = Font

local CO = T.corner
local title = UI.BookText(front, "OVERLAY", "label", 16)
title:SetJustifyH("LEFT")
title:SetTextColor(INK[1], INK[2], INK[3], CO.alpha)
title:SetShadowColor(0, 0, 0, 0.8); title:SetShadowOffset(1, -1)
local byline = UI.BookText(front, "OVERLAY", "italic", 12)
byline:SetJustifyH("LEFT")
byline:SetTextColor(INK[1], INK[2], INK[3], CO.byAlpha)
byline:SetShadowColor(0, 0, 0, 0.8); byline:SetShadowOffset(1, -1)
byline:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
local hint = UI.BookText(front, "OVERLAY", "italic", 12)
hint:SetJustifyH("RIGHT")
hint:SetTextColor(INK[1], INK[2], INK[3], CO.hintAlpha)
hint:SetShadowColor(0, 0, 0, 0.8); hint:SetShadowOffset(1, -1)
AW.title, AW.byline, AW.hint = title, byline, hint
-- (20 Dec: the corner's name above every fade and the curtain's art on the
-- words' layer: its own top sublayer, so nothing on the front covers it)
pcall(title.SetDrawLayer, title, "OVERLAY", 7)
pcall(byline.SetDrawLayer, byline, "OVERLAY", 7)

local function N(v) return math.floor((tonumber(v) or 0) + 0.5) end

-- What the game shows of the corner's name, for the self-check ("away
-- title"): its words, shown or not, the drawn width and height, where its top
-- stands (pixels under the stage's top) and its frame level against the edges
function AW.ProveTitle(why)
    local ok, line = pcall(function()
        local st = stage:GetTop() or 0
        local file, size = nil, nil
        if title.GetFont then file, size = title:GetFont() end
        local tw = title.GetStringWidth and title:GetStringWidth() or 0
        local th = title.GetStringHeight and title:GetStringHeight() or 0
        local fl, el = front:GetFrameLevel() or -1, edges:GetFrameLevel() or -1
        local top = st - (title:GetTop() or st)
        local by = st - (byline:GetTop() or st)
        return string.format("%s: \"%s\" %s, drawn %dx%d, font %s %s, top %d px under the stage's top (byline at %d px), words level %d %s edges %d, alpha %.2f",
            tostring(why), tostring(title:GetText() or ""), title:IsVisible() and "visible" or "NOT VISIBLE",
            N(tw), N(th), tostring(file and file:match("[^\\/]+$") or file), tostring(size and N(size) or "?"),
            N(top), N(by), N(fl), fl > el and "above" or "NOT ABOVE", N(el), select(4, title:GetTextColor()) or 0)
    end)
    line = ok and line or ("could not read: " .. tostring(line))
    if ns.SelfCheckNote then ns.SelfCheckNote("away title", line) end
    ns.Debug("ui", "away title " .. line)
    return line
end

-- ---------------------------------------------------------
-- The small links at the bottom: the sound, Change the look, the real no
-- ---------------------------------------------------------
local LK = T.links
local links = CreateFrame("Frame", nil, stage)
links:SetAllPoints(stage)
links:SetFrameLevel(AW.LEVELS.links)
AW.links = links

local function Link(text)
    local b = CreateFrame("Button", nil, links)
    b:SetFrameLevel(AW.LEVELS.links)
    b.label = UI.BookText(b, "OVERLAY", "body", LK.size)
    b.label:SetPoint("RIGHT")
    b.label:SetTextColor(INK[1], INK[2], INK[3], LK.alpha)
    b.label:SetText(text)
    b:SetSize(math.ceil(b.label:GetStringWidth() or 120) + 6, LK.row)
    b:SetScript("OnEnter", function(self) self.label:SetAlpha(1) end)
    b:SetScript("OnLeave", function(self) self.label:SetAlpha(LK.alpha) end)
    return b
end

-- (0.8.3.1, the author) the fire and the rain on or off (`roomSound`, the study's too)
local speaker = CreateFrame("Button", nil, links)
speaker:SetFrameLevel(AW.LEVELS.links)
speaker:SetSize(LK.row, LK.row)
speaker.icon = speaker:CreateTexture(nil, "ARTWORK")
speaker.icon:SetAllPoints(speaker)
speaker.word = UI.BookText(speaker, "OVERLAY", "body", LK.size)
speaker.word:SetPoint("RIGHT")
speaker.word:SetTextColor(INK[1], INK[2], INK[3], LK.alpha)
local function SyncSpeaker()
    local on = ns.Get("roomSound") ~= false
    local how = UI.Native and UI.Native.Atlas(speaker.icon, on and "voicechat-icon-speaker" or "voicechat-icon-speaker-mute", nil)
    if how == "atlas" then
        speaker.word:SetText("")
        speaker.icon:Show()
        speaker:SetWidth(LK.row)
    else
        -- (no such picture in this client: a word instead)
        speaker.icon:Hide()
        speaker.word:SetText(on and "Sound on" or "Sound off")
        speaker:SetWidth(math.ceil(speaker.word:GetStringWidth() or 60) + 4)
    end
    speaker.icon:SetVertexColor(INK[1], INK[2], INK[3])
    speaker:SetAlpha(LK.alpha)
end
speaker:SetScript("OnEnter", function(self) self:SetAlpha(1) end)
speaker:SetScript("OnLeave", function(self) self:SetAlpha(LK.alpha) end)
speaker:SetScript("OnClick", function()
    ns.Set("roomSound", ns.Get("roomSound") == false)
    SyncSpeaker()
end)
ns.Listen("setting", function(key) if key == "roomSound" then SyncSpeaker() end end)
SyncSpeaker()
AW.speaker, AW.SyncSpeaker = speaker, SyncSpeaker

-- "Don't open this when I'm away": the real no
local never = Link("Don't open this when I'm away")
never:SetScript("OnClick", function()
    ns.Set("awayReading", false)
    if ns.AwayIsOpen() then ns.AwayClose("turned off") end
    print("|cffffd100Retold|r It won't open while you're away. |cff9aa5b4Turn it on again in Options > Chronicles & Recalls > Reading by the fire.|r")
end)
AW.never = never

-- 1.0 (A20): "Change the look": the four controls on a small sheet over the view
local look = Link("Change the look")
look:SetScript("OnClick", function() if UI.fireLook then UI.fireLook.Float() end end)
AW.look = look

-- ---------------------------------------------------------
-- Sizes and places
-- ---------------------------------------------------------
-- The stage's size for the screen now: `height` of the screen's height,
-- never wider than `most` of its width, always 1.6 to 1
local function StageSize()
    local sw = tonumber(UIParent:GetWidth()) or 0
    local sh = tonumber(UIParent:GetHeight()) or 0
    if sw <= 1 or sh <= 1 then sw, sh = 1280, 800 end
    local h = sh * T.stage.height
    local w = h * T.stage.aspect
    if w > sw * T.stage.most then
        w = sw * T.stage.most
        h = w / T.stage.aspect
    end
    return math.floor(w + 0.5), math.floor(h + 0.5), sw, sh
end
AW.StageSize = StageSize

-- a frame at a share-rect of the stage
local function AtRect(f, r)
    local w, h = stage:GetWidth() or 1, stage:GetHeight() or 1
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", stage, "TOPLEFT", r[1] * w, -r[2] * h)
    f:SetSize(math.max(1, r[3] * w), math.max(1, r[4] * h))
end
AW.AtRect = AtRect

local function Px(share, least)
    local h = stage:GetHeight() or 600
    return math.max(least or 12, math.floor(h * share + 0.5))
end
AW.Px = Px

-- the painting of a key on a texture, and on the frame that holds it at its
-- registry rect; says how it went ("art", "placeholder", "pending")
local pieces = {}
local function Paint(tex, key, frame)
    local _, how = A.Place(tex, "away", key)
    local info = A.SpaceInfo and A.SpaceInfo("away", key)
    if frame and info and info.rect then
        AtRect(frame, info.rect)
        tex:ClearAllPoints()
        tex:SetAllPoints(frame)
    elseif info and info.rect then
        A.PlaceAtRect(tex, stage, "away", key)
    end
    pieces[key] = how or "unknown"
    return how
end
AW.Paint = Paint

-- where the foot fade begins (clear above it), a share of the stage's height from its top
function AW.FadeTopShare()
    return T.edges.foot[1]
end

function AW.Layout()
    local w, h = StageSize()
    stage:SetSize(w, h)
    stage:ClearAllPoints()
    stage:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    -- the soft edges, inside the stage
    local e = math.max(1, math.floor(h * EG.size + 0.5))
    local P = edgeParts
    P.top:ClearAllPoints()
    P.top:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0); P.top:SetPoint("TOPRIGHT", stage, "TOPRIGHT", 0, 0); P.top:SetHeight(e)
    P.left:ClearAllPoints()
    P.left:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0); P.left:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", 0, 0); P.left:SetWidth(e)
    P.right:ClearAllPoints()
    P.right:SetPoint("TOPRIGHT", stage, "TOPRIGHT", 0, 0); P.right:SetPoint("BOTTOMRIGHT", stage, "BOTTOMRIGHT", 0, 0); P.right:SetWidth(e)
    local f0, f1 = EG.foot[1], EG.foot[2]
    P.foot:ClearAllPoints()
    P.foot:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, -f0 * h); P.foot:SetPoint("TOPRIGHT", stage, "TOPRIGHT", 0, -f0 * h)
    P.foot:SetHeight(math.max(1, (f1 - f0) * h))
    P.footSolid:ClearAllPoints()
    P.footSolid:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, -f1 * h); P.footSolid:SetPoint("BOTTOMRIGHT", stage, "BOTTOMRIGHT", 0, 0)
    Paint(book.tex, "away-open-book", book)
    if holder then AtRect(holder, T.figure.rect) end
    if AW.LifeLayout then AW.LifeLayout() end
    if AW.RoomLayout then AW.RoomLayout() end
    -- the corner lines
    Font(title, F.title, Px(CO.size, CO.least))
    Font(byline, F.italic, Px(CO.by, CO.least))
    Font(hint, F.italic, Px(CO.by, CO.least))
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", stage, "TOPLEFT", w * CO.at[1], -h * CO.at[2])
    -- (a long title or byline never runs under the hint at the top right)
    title:SetWidth(w * (CO.width or 0.52)); byline:SetWidth(w * (CO.width or 0.52))
    title:SetWordWrap(false); byline:SetWordWrap(false)
    hint:ClearAllPoints()
    hint:SetPoint("TOPRIGHT", stage, "TOPRIGHT", -w * CO.at[1], -h * CO.at[2])
    -- the links, one bottom row ending left of the small open book, all in
    -- the solid dark of the foot fade (clear of the figure's portrait): the
    -- speaker, the real no (only away for real), then Change the look
    speaker:ClearAllPoints()
    speaker:SetPoint("BOTTOMRIGHT", stage, "BOTTOMLEFT", w * LK.right, LK.bottom)
    never:ClearAllPoints()
    never:SetPoint("RIGHT", speaker, "LEFT", -LK.gap, 0)
    look:ClearAllPoints()
    look:SetPoint("RIGHT", never:IsShown() and never or speaker, "LEFT", -LK.gap, 0)
    if UI.fireLetter and UI.fireLetter.Place then UI.fireLetter.Place() end
    AW.laidOut = { w = w, h = h }
end

-- the warm wash follows fireGlow (100 = the first look; 0 = none)
function AW.Glow()
    local k = (tonumber(ns.Get("fireGlow")) or 100) / 100
    AW.glowBase = Clamp(T.glow.alpha * k, 0, 0.5)
    wash.tex:SetAlpha(AW.glowBase)
    wash.tex:SetShown(k > 0)
    if AW.LifeGlow then AW.LifeGlow() end
end

-- ---------------------------------------------------------
-- What the game shows, for the self-check
-- ---------------------------------------------------------
function AW.ProveStage()
    local ok, line = pcall(function()
        local sw, sh = GetScreenWidth and GetScreenWidth() or 0, GetScreenHeight and GetScreenHeight() or 0
        local cx, cy = stage:GetCenter()
        local fl = holder and holder:GetFrameLevel() or -1
        local bl = book:GetFrameLevel() or -1
        local el = edges:GetFrameLevel() or -1
        local wl = wash:GetFrameLevel() or -1
        return string.format("screen %dx%d (ui %dx%d), stage %dx%d at %d,%d, strata veil %s/%d stage %s/%d, figure %d, book %d (%s), edges %d (%s), veil alpha %.2f",
            N(sw), N(sh), N(UIParent:GetWidth()), N(UIParent:GetHeight()), N(stage:GetWidth()), N(stage:GetHeight()),
            N(cx), N(cy), tostring(veil:GetFrameStrata()), N(veil:GetFrameLevel()), tostring(stage:GetFrameStrata()),
            N(stage:GetFrameLevel()), N(fl), N(bl), bl > fl and "book above figure" or "BOOK NOT ABOVE FIGURE",
            N(el), el > wl and "above the warm wash" or "NOT ABOVE THE WASH",
            T.veil.alpha * (veil:GetAlpha() or 1))
    end)
    line = ok and line or ("could not read: " .. tostring(line))
    AW.stageProof = line
    if ns.SelfCheckNote then ns.SelfCheckNote("away stage", line) end
    ns.Debug("ui", "away stage: " .. line)
    return line
end

-- The release check: for the framing row in use, one line per row (kept
-- under its own name, so one logout after "/retold test awayposes" holds
-- every row stepped through): the figure's box on the stage (x,y from its
-- top left, w x h), the foot fade's top (clear above) and solid lines in
-- pixels from the stage's top, and the share of the figure's box above the
-- fade (what shows in full).
function AW.ProvePose(why)
    local u = RD.used
    if not (u and holder) then return nil end
    local ok, line = pcall(function()
        local sl, st = stage:GetLeft() or 0, stage:GetTop() or 0
        local sh = stage:GetHeight() or 1
        local function Box(f)
            return N((f:GetLeft() or 0) - sl), N(st - (f:GetTop() or 0)), N(f:GetWidth()), N(f:GetHeight())
        end
        local fx, fy, fw, fh = Box(holder)
        local top, solid = EG.foot[1] * sh, EG.foot[2] * sh
        local above = fh > 0 and math.max(0, math.min(1, (top - fy) / fh)) or 0
        return string.format("%s (%s): figure %d,%d %dx%d, fade from %d px solid from %d px of %d (%d%% of the figure's box above the fade), row %.2f/%.2f/%.2f yaw %.2f",
            tostring(u.rowName), tostring(why), fx, fy, fw, fh, N(top), N(solid), N(sh), N(above * 100),
            u.scale or 0, u.lift or 0, u.aside or 0, (u.row and u.row[4]) or (T.figure.turn or 0))
    end)
    line = ok and line or ("could not read: " .. tostring(line))
    AW.poseProof = line
    if ns.SelfCheckNote then ns.SelfCheckNote("away pose " .. tostring(u.rowName), line) end
    ns.Debug("ui", "away pose " .. line)
    return line
end

function AW.ProvePieces()
    local ok, line = pcall(function()
        local function R(f)
            return string.format("%d,%d %dx%d", N((f:GetLeft() or 0) - (stage:GetLeft() or 0)),
                N((stage:GetTop() or 0) - (f:GetTop() or 0)), N(f:GetWidth()), N(f:GetHeight()))
        end
        local FLt = UI.fireLetter
        local env = FLt and FLt.envelope
        -- (the small book must stand clear of the envelope, the three links
        -- and the words' column)
        local function Over(a, b)
            if not (a and b and a.GetLeft and b.GetLeft) then return false end
            local al, ar, at, ab = a:GetLeft() or 0, a:GetRight() or 0, a:GetTop() or 0, a:GetBottom() or 0
            local bl, br, bt, bb = b:GetLeft() or 0, b:GetRight() or 0, b:GetTop() or 0, b:GetBottom() or 0
            return al < br - 0.5 and bl < ar - 0.5 and ab < bt - 0.5 and bb < at - 0.5
        end
        local hits = {}
        if env and Over(book, env) then hits[#hits + 1] = "the envelope" end
        for name, f in pairs({ sound = speaker, ["don't open"] = never, ["change the look"] = look }) do
            if Over(book, f) then hits[#hits + 1] = name end
        end
        local W = T.words.rect
        local bl = ((book:GetLeft() or 0) - (stage:GetLeft() or 0)) / math.max(1, stage:GetWidth() or 1)
        local bt = ((stage:GetTop() or 0) - (book:GetTop() or 0)) / math.max(1, stage:GetHeight() or 1)
        local br = bl + (book:GetWidth() or 0) / math.max(1, stage:GetWidth() or 1)
        if bl < W[1] + W[3] and br > W[1] and bt < W[2] + W[4] then hits[#hits + 1] = "the words' column" end
        table.sort(hits)
        return string.format("open book %s at %s, envelope %s at %s, links sound %s, don't open %s, change the look %s, %s, %s",
            tostring(pieces["away-open-book"]), R(book),
            tostring(pieces["away-envelope"] or "not laid"), env and R(env) or "-",
            R(speaker), R(never), R(look),
            #hits == 0 and "no overlap" or ("BOOK OVERLAPS " .. table.concat(hits, ", ")),
            FLt and FLt.why or "envelope not asked yet")
    end)
    line = ok and line or ("could not read: " .. tostring(line))
    AW.piecesProof = line
    if ns.SelfCheckNote then ns.SelfCheckNote("away pieces", line) end
    ns.Debug("ui", "away pieces: " .. line)
    return line
end

-- ---------------------------------------------------------
-- Showing and hiding. The view comes in softly (bookMotion on); the figure
-- is shown by hand once it is in (a model does not fade with its frame),
-- and goes first on closing.
-- ---------------------------------------------------------
-- The view comes in as one scene in two phases (UI_AwayLife.lua): first a
-- dark curtain over the whole stage fades in while the room, the fire, the
-- figure, the words and the book stay hidden; at 20 percent of the opening
-- the curtain is fully dark and everything is shown behind it; then the
-- curtain fades away. Nothing flashes and the 3D figure never pops in.
local function Look(k)
    veil:SetAlpha(k)
    stage:SetAlpha(1)
    if AW.LifeLook then AW.LifeLook(k) end
end
AW.Look = Look

-- the figure goes up once the curtain is dark (or at once with no motion)
function AW.FigureUp()
    if AW.figureAsked then return end
    AW.figureAsked = true
    AW.figureUp = UI.reader and UI.reader.Show and UI.reader.Show(AW.figureOpts or {}) or false
end

local fade = CreateFrame("Frame")
fade:Hide()
fade:SetScript("OnUpdate", function(self, dt)
    self.t = (self.t or 0) + dt
    local k = math.min(1, self.t / T.open)
    self.n = (self.n or 0) + 1
    Look(k)
    if AW.LifeFrame then AW.LifeFrame(self.n, k) end
    if k >= 1 then self:Hide() end
end)

function AW.ShowStage(figureOpts)
    AW.Layout()
    AW.Glow()
    SyncSpeaker()
    veil:Show()
    stage:Show()
    -- the live Study room goes under everything (its parts hidden behind the curtain until it lifts)
    if AW.RoomUp then pcall(AW.RoomUp) end
    -- (the scrim as the game draws it, on every open, once the room is in)
    local shownAt = (AW.shownCount or 0) + 1
    AW.shownCount = shownAt
    if C_Timer and C_Timer.After then
        C_Timer.After(0.6, function()
            if AW.shownCount == shownAt and stage:IsShown() and AW.room and AW.room.ProveScrim then AW.room.ProveScrim() end
        end)
    end
    AW.figureOpts = figureOpts
    local motion = ns.Get("bookMotion") ~= false
    AW.figureAsked = false
    if AW.LifeShow then AW.LifeShow() end
    if motion then
        Look(0)
        fade.t, fade.n = 0, 0
        fade:Show()
    else
        Look(1)
        fade:Hide()
        AW.FigureUp()
    end
    AW.ProveStage()
end

function AW.HideStage(why)
    fade:Hide()
    AW.FigureIn = nil
    if UI.reader and UI.reader.Hide then UI.reader.Hide(why) end
    if AW.LifeHide then AW.LifeHide(why) end
    -- the Study is given back whole to the window before the stage goes
    if AW.RoomDown then pcall(AW.RoomDown, why) end
    stage:Hide()
    veil:Hide()
    Look(1)
end

-- the screen changes size: everything again
ns.On({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }, function()
    if stage:IsShown() then AW.Layout() AW.ProveStage() end
end)
