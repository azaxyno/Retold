local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE READER IN THE ARMCHAIR (0.8.4: reading by the fire while you're
-- away). Your own character, drawn live, sits in the study's armchair,
-- turned to the open book on the table.
--
-- How it sits in the painting: the paintings have a see-through hole
-- where the chair's back shows between its wings, and that part of the
-- painting (the patch) is drawn behind them, so the room looks the same
-- with nobody in it. The figure is drawn between the two, so the table,
-- the blanket on the near arm and the wings stay in front of it (cut by
-- the painting itself), and the dimmer room, the dusk warmth and the veil
-- fall on it as on the painting. Places and light: theme `reader`
-- (UI_RoomTheme.lua); the hole: Dev/room/make_reader_art.py.
--
-- At home: weapons put away and the helm off. Every body is sized to the
-- chair (nobody bigger than they are, a tauren a little smaller), from
-- the race heights the book's figures already use. There is no
-- sit-and-read animation in the game: the reader sits in the chair pose,
-- turned toward the table. What lies on the lap lies on the CHAIR, the
-- same place for every race: a cushion on a blanket (red for the Horde,
-- blue for the Alliance) over lap, hands and legs, and the open book
-- standing on the cushion right under the face, in the leather of the
-- story being told (theme `reader.rest`, `reader.book`). A race has only
-- its size and how high it sits.
--
--   UI.reader.Show(pose)   pose: { unit ("player" when none), anim, yaw, lean, race, fit, pitch, flip, cloak,
--                                  story (its leather is the book's), leather, side, book = false }
--   UI.reader.Hide()
-- =========================================================
local R = UI.room
local T = UI.ROOM_THEME.reader
local RD = { pose = nil }
UI.reader = RD

local base = UI.frame:GetFrameLevel() or 40
local FOV = 0.5
local HEAD_SLOT, BACK_SLOT = 1, 15

-- (the home clothes are asked of the game early, so they are known by
-- the time someone sits down)
if T.home and C_Item and C_Item.RequestLoadItemDataByID then
    for _, item in ipairs(T.home) do
        local id = tonumber(tostring(item):match("item:(%d+)"))
        if id then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
end

-- The pose every reader sits in (theme `reader`; the pose test tries others)
RD.DEFAULT = { anim = T.anim, yaw = T.yaw, lean = T.lean, fit = true }

-- the chair's back, behind the painting's hole (always there)
RD.patch = R.Painted(R.frame, T.patch.rect, T.patch, "chair back", "ARTWORK")

-- the Companions book on the table (always there, but put away while a
-- reader sits)
RD.register = R.Painted(R.paint, T.register.rect, T.register, "companions book", "OVERLAY")
local function Register(on)
    RD.register.day:SetShown(on)
    RD.register.night:SetShown(on)
    local reg = R.spots and R.spots.register
    if reg and reg.tag then
        local inAway = UI.away and UI.away.scene and UI.away.scene:IsShown()
        reg.tag:SetShown(on and reg:IsShown() and not inAway)
    end
    -- (1.0: the letters lying on it go with it, UI_LetterPile.lua)
    if UI.letterPile then UI.letterPile.Sync() end
end

-- a soft shade on the chair's back behind the reader
local shade = R.frame:CreateTexture(nil, "OVERLAY")
R.Place(shade, T.shadow.rect)
shade:SetTexture(R.theme.ground.file)
shade:SetVertexColor(0, 0, 0, T.shadow.alpha)
R.Steady(shade)
shade:Hide()
RD.shade = shade

-- the table's shadow on her legs and the rug under it (over the painting,
-- so it falls on both alike and has no edge)
local under
if T.under then
    under = R.paint:CreateTexture(nil, "OVERLAY")
    R.Place(under, T.under.rect)
    under:SetTexture(R.theme.ground.file)
    under:SetVertexColor(0, 0, 0, T.under.alpha)
    R.Steady(under)
    under:Hide()
    RD.under = under
end

-- what lies on her lap: under the painting (the chair's arms and the
-- table stay in front, cut by the painting itself) and over the figure
local held, heldShade, rest
-- where each piece lies now (copies of the theme's places, grown or
-- shrunk for a big or small build; R.Place keeps them for a new size)
local restAt, bookAt, shadeAt
if T.book and T.rest then
    local function Copy(r) return { r[1], r[2], r[3], r[4] } end
    restAt, bookAt, shadeAt = Copy(T.rest.rect), Copy(T.book.rect), Copy(T.book.shadow.rect)
    rest = R.paint:CreateTexture(nil, "BACKGROUND", nil, 1)
    R.Place(rest, restAt)
    R.Steady(rest)
    R.Shade(rest, "table")
    rest:Hide()
    RD.rest = rest
    -- under a small build's shorter blanket: the chair's own picture over
    -- the reader from just under the table down (theme rest.short.cover)
    local sh, p = T.rest.short, T.patch.rect
    if sh and sh.cover then
        local v0 = (sh.cover - p[2]) / p[4]
        RD.cover = R.Painted(R.paint, { p[1], sh.cover, p[3], p[2] + p[4] - sh.cover }, T.patch, "chair cover", "BACKGROUND", -3)
        for _, t in pairs({ RD.cover.day, RD.cover.night }) do
            t:SetTexCoord(0, 1, v0, 1)
            t:Hide()
        end
    end
    -- (4 Dec, the author: "a tiny bit of animation so it won't feel like a
    -- picture") the blanket breathes: its hem moves a hair down and
    -- back, slowly, from the lap, where the cushion and book stay still
    local sw = T.rest.sway
    if sw and rest.CreateAnimationGroup then
        pcall(function()
            local ag = rest:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Scale")
            if a.SetScaleFrom then a:SetScaleFrom(1, 1); a:SetScaleTo(1 - sw.narrow, 1 + sw.stretch)
            else a:SetScale(1 - sw.narrow, 1 + sw.stretch) end
            a:SetOrigin("TOP", 0, 0)
            a:SetDuration(sw.time)
            if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
            RD.sway = ag
            if ns.WatchAnim then ns.WatchAnim(ag, "reader's blanket breathes") end
        end)
    end
    heldShade = R.paint:CreateTexture(nil, "BACKGROUND", nil, 2)
    R.Place(heldShade, shadeAt)
    heldShade:SetTexture(R.theme.ground.file)
    heldShade:SetVertexColor(0, 0, 0, T.book.shadow.alpha)
    R.Steady(heldShade)
    heldShade:Hide()
    held = R.paint:CreateTexture(nil, "BACKGROUND", nil, 3)
    R.Place(held, bookAt)
    R.Steady(held)
    R.Shade(held, "table")
    held:Hide()
    RD.held = held
    RD.bookAt = bookAt
end

-- How big the cushion, blanket and book are for this race's build (theme
-- `reader.props`, chosen by `seat[race].props`; 1 for everybody else)
local function PropsSize(race)
    local seat = T.seat and T.seat[race]
    local p = seat and seat.props and T.props and T.props[seat.props]
    return (p and p.size) or 1, (p and p.wide) or 1, (p and p.short) and true or false
end
RD.PropsSize = PropsSize

-- Grows the pieces by `k` from where the cushion meets the lap, so they
-- stay on the chair in the same place
local function SizeProps(k, wide, short)
    if not rest then return end
    local r = T.rest.rect
    local cx, lap = r[1] + r[3] / 2, r[2] + r[4] * (T.rest.lap or 0.3)
    local w, h = R.Size()
    local own = (short and T.rest.short) and { r[1], r[2], r[3], T.rest.short.h } or r
    for tex, pair in pairs({ [rest] = { restAt, own }, [held] = { bookAt, T.book.rect }, [heldShade] = { shadeAt, T.book.shadow.rect } }) do
        local at, from = pair[1], pair[2]
        at[1] = cx + (from[1] - cx) * k
        at[2] = lap + (from[2] - lap) * k
        at[3], at[4] = from[3] * k, from[4] * k
        if tex == rest and wide and wide ~= 1 then
            at[1] = cx - (cx - at[1]) * wide
            at[3] = at[3] * wide
        end
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", R.frame, "TOPLEFT", at[1] * w, -at[2] * h)
        tex:SetSize(math.max(1, at[3] * w), math.max(1, at[4] * h))
    end
    RD.propsSize = k
end

-- The reader's side, for the blanket's wool ("horde" / "alliance")
local function Side()
    local f = UnitFactionGroup and ns.SafeStr(UnitFactionGroup("player")) or nil
    f = f and f:lower()
    return T.rest.files[f] and f or T.rest.side
end

-- The leather of the book a story is bound in on the shelf: the reader
-- holds that very book (nil: no story, the theme's own leather)
function RD.LeatherOf(st)
    local SB = UI.storyBook
    if type(st) ~= "table" or not (SB and SB.SpineOf and UI.BookCover) then return nil end
    local ok, spine = pcall(SB.SpineOf, st)
    local cover = ok and type(spine) == "table" and UI.BookCover(spine.color)
    return cover and cover.file and cover.file:match("^cover%-(%a+)$") or nil
end

local function Held(pose)
    if not held then return end
    local on = pose and pose.book ~= false
    if on then
        local leather = pose.leather or RD.LeatherOf(pose.story)
        if not T.book.files[leather] then leather = T.book.leather end
        held:SetTexture(T.book.files[leather])
        RD.leather = leather
        local side = T.rest.files[pose.side] and pose.side or Side()
        local files = (RD.short and T.rest.short) and T.rest.short.files or T.rest.files
        rest:SetTexture(files[side] or T.rest.files[side])
        RD.side = side
    end
    held:SetShown(on and true or false)
    heldShade:SetShown(on and true or false)
    rest:SetShown(on and true or false)
    if RD.cover then
        local c = (on and RD.short) and true or false
        RD.cover.day:SetShown(c)
        RD.cover.night:SetShown(c)
    end
    if RD.sway then
        if on then
            if not RD.sway:IsPlaying() then RD.sway:Play() end
        else
            RD.sway:Stop()
        end
    end
end

-- the figure: between the patch (+1) and the painting (+3)
local holder = CreateFrame("Frame", nil, UI.frame)
holder:SetFrameLevel(base + 2)
R.Place(holder, T.model)
holder:Hide()
ns.WatchFrame(holder, "reader")
RD.holder = holder

local scene
local function Scene()
    if scene ~= nil then return scene or nil end
    scene = false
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
    pcall(m.SetCameraFieldOfView, m, FOV)
    local okA, actor = pcall(m.CreateActor, m)
    if not okA or not actor then return nil end
    m.actor = actor
    scene = m
    return m
end

-- The camera: the box shows `T.model[4] / T.yard` yards from top to
-- bottom, the floor where the painting's floor is under the chair, the
-- reader in the middle of the seat. pose.pitch looks down on the reader
-- (the painting is seen a little from above).
local function Camera(m, pose)
    local h = T.model[4]
    local yards = h / T.yard
    local d = yards / (2 * math.tan(FOV / 2))
    local cy = T.model[2] + h / 2
    local zc = (T.floor - cy) / T.yard
    local p = pose.pitch or 0
    pcall(m.SetCameraPosition, m, d, 0, zc + d * math.tan(p))
    pcall(m.SetCameraOrientationByYawPitchRoll, m, math.pi, p, 0)
    RD.cam = { d = d, z = zc, pitch = p }
end

-- The room's light on the model: warm from the fire, cooler by night
local function Light()
    local m = scene
    if not m then return end
    local n = R.night or 0
    local L = (RD.pose and RD.pose.light) or T.light
    local function Mix(a, b)
        return a[1] + (b[1] - a[1]) * n, a[2] + (b[2] - a[2]) * n, a[3] + (b[3] - a[3]) * n
    end
    local flip = RD.pose and RD.pose.flip and -1 or 1
    pcall(m.SetLightVisible, m, true)
    pcall(m.SetLightDirection, m, -0.45, 0.70 * flip, -0.55)
    pcall(m.SetLightDiffuseColor, m, Mix(L.day.diffuse, L.night.diffuse))
    pcall(m.SetLightAmbientColor, m, Mix(L.day.ambient, L.night.ambient))
end
R.OnMix(function() if holder:IsShown() then Light() end end)

-- The seat of a race (theme `reader.seat`), with a man's own `m` values
-- on top (1.0 sit test of every race: the women's seats left the men too
-- big, cut at the legs or not looking at the book)
-- (and a woman's own `f`, from the same test as a woman)
local function SeatOf(race, sex)
    local seat = T.seat and race and T.seat[race]
    local own = seat and ((sex == 3) and seat.f or (sex ~= 3 and seat.m))
    if not own then return seat end
    local out = {}
    for k, v in pairs(seat) do out[k] = v end
    for k, v in pairs(own) do out[k] = v end
    out.size = (seat.size or 1) * (own.size or 1)
    return out
end
RD.SeatOf = SeatOf

-- How much smaller a tall body is drawn so it sits in the chair like a
-- human woman (from the race heights of the book's figures; the chair
-- was fitted to women). Never bigger: the chair pose already lifts a
-- small body to the seat.
-- (1.0, seen in game: a human man, drawn at his own size, was wider than
-- the chair's back and sat with his knees far apart, so one leg was cut
-- at the edge of the gap under the table. A man is now drawn the height
-- of a woman of his race, and `male` times that, for his broader build.)
local function Fit(race, sex)
    local F = UI.figures
    if not (F and F.SHADOW_TOP and F.SHADOW_FILE) then return 1 end
    local s = sex == 3 and "f_" or "m_"
    local file = F.SHADOW_FILE[race]
    local top = file and F.SHADOW_TOP[s .. file]
    local ref = F.SHADOW_TOP["f_human"]
    if not top or not ref then return 1 end
    local feet = F.SHADOW_FEET or 0.955
    local k = (feet - ref) / math.max(0.1, feet - top) * ((T.bulk and T.bulk[race]) or 1)
    -- (sit test, a night elf man: sized all the way down to a human
    -- woman's height his face sank behind the book; `ease` takes only
    -- part of the way, as a power of the full share)
    k = math.min(1, k) ^ (T.ease or 1)
    if sex ~= 3 then k = k * (T.male or 1) end
    local seat = SeatOf(race, sex)
    return math.max(T.least or 0.6, math.min(1, k)) * ((seat and seat.size) or 1)
end
RD.Fit = Fit

-- How a race sits (theme `reader.seat`): yards lifted, the bend
local function Seat(race, pose, sex)
    local seat = SeatOf(race, sex)
    -- (a woman sat upright and looked past the book: she bends `leanF`)
    local lean = (seat and seat.lean) or (sex == 3 and pose.fit ~= false and T.leanF) or pose.lean or 0
    return (T.lift or 0) + ((seat and seat.lift) or 0), lean
end

-- The pose on a loaded model (asked again a moment later: the game sets
-- some of it back while the model is still loading)
local function Pose(a, pose, scale, lift, lean, yaw, aside)
    if pose.anim and a.SetAnimation then pcall(a.SetAnimation, a, pose.anim) end
    if a.SetYaw then pcall(a.SetYaw, a, yaw or pose.yaw or 0) end
    if a.SetPitch then pcall(a.SetPitch, a, lean or pose.lean or 0) end
    -- (`aside`: yards to the side, the theme's or the race's own seat.aside)
    if a.SetPosition then pcall(a.SetPosition, a, 0, aside or T.aside or 0, lift or 0) end
    if a.SetScale then pcall(a.SetScale, a, scale) end
    if a.SetDesaturation then pcall(a.SetDesaturation, a, pose.soft or T.soft or 0) end
    -- at home everybody wears the same plain clothes (theme `reader.home`),
    -- not their armour, cloak or weapons, so every body sits the chair alike
    if T.home and a.Undress and a.TryOn then
        pcall(a.Undress, a)
        for _, item in ipairs(T.home) do pcall(a.TryOn, a, item) end
    elseif a.UndressSlot then
        pcall(a.UndressSlot, a, HEAD_SLOT)
        if pose.cloak == false then pcall(a.UndressSlot, a, BACK_SLOT) end
    end
end

-- Where the loaded model's lowest and highest points are, in yards above
-- the painting's floor (scaled and lifted as drawn), or nil while it
-- isn't loaded. The test build's /retold sit prints it, so the legs under
-- the table can be checked race by race.
local function Feet(a, scale, lift)
    if not a or not a.GetActiveBoundingBox then return nil end
    local ok, b1, b2, b3, t1, t2, t3 = pcall(a.GetActiveBoundingBox, a)
    if not ok or b1 == nil then return nil end
    local bz, tz
    if type(b1) == "table" or type(b1) == "userdata" then bz, tz = b1.z, b2 and b2.z else bz, tz = b3, t3 end
    if type(bz) ~= "number" or type(tz) ~= "number" then return nil end
    return bz * scale + lift, tz * scale + lift
end
RD.Feet = function()
    local a = scene and scene.actor
    if not (a and RD.pose and RD.scale) then return nil end
    return Feet(a, RD.scale, RD.lift or 0)
end

-- Seats the reader in `pose` (RD.DEFAULT when nil). False when this
-- client can't draw it.
function RD.Show(pose)
    pose = pose or RD.DEFAULT
    -- (1.0: the player can leave the chair empty, Options > Reading by the fire)
    if ns.Get("readerShown") == false and not pose.test then
        ns.Debug("ui", "armchair reader: left empty (readerShown off, race "
            .. tostring(UnitRace and select(3, UnitRace("player"))) .. ", saved "
            .. tostring(RetoldDB and RetoldDB.readerShown) .. ")")
        RD.Hide()
        return false
    end
    local m = Scene()
    if not m then return false end
    local a = m.actor
    RD.pose = pose
    local race = pose.race
    local unit = pose.unit or "player"
    -- (1.0: `UnitRace and UnitRace(unit)` kept only the race's name, so a
    -- reader's own race was never known and nobody was sized to the chair)
    local myRace
    if UnitRace then myRace = select(3, UnitRace(unit)) end
    local sex = ns.SafeNum(UnitSex and UnitSex(unit))
    local ok = pcall(a.SetModelByUnit, a, unit, true, true, true, true, false, race)
    if not ok then
        ns.Debug("warn", "reader: SetModelByUnit refused")
        return false
    end
    local as = race or ns.SafeNum(myRace)
    local scale = (pose.fit ~= false) and Fit(as, sex) or 1
    local lift, lean = Seat(as, pose, sex)
    -- (a race may turn its own way toward the table: theme seat[race].yaw;
    -- a pose that names its own turn keeps it)
    local seat = SeatOf(as, sex)
    local aside = seat and seat.aside
    local yaw = (pose == RD.DEFAULT or pose.fit) and seat and seat.yaw or nil
    Camera(m, pose)
    Light()
    Pose(a, pose, scale, lift, lean, yaw, aside)
    pcall(a.SetScript, a, "OnModelLoaded", function() Pose(a, pose, scale, lift, lean, yaw, aside) end)
    if C_Timer and C_Timer.After then
        C_Timer.After(0.3, function() if RD.pose == pose then Pose(a, pose, scale, lift, lean, yaw, aside) end end)
        C_Timer.After(1.0, function() if RD.pose == pose then Pose(a, pose, scale, lift, lean, yaw, aside) end end)
    end
    -- (pose.empty: nobody in the chair, only what lies on it)
    m:SetShown(not pose.empty)
    holder:Show()
    shade:Show()
    if under then under:SetShown(not pose.empty) end
    RD.short = select(3, PropsSize(as))
    Held(pose)
    SizeProps(PropsSize(as))
    RD.propsWide = select(2, PropsSize(as))
    Register(false)
    RD.scale, RD.lift = scale, lift
    ns.Debug("ui", string.format("reader: %s, anim %s, yaw %.2f, lean %.2f, lift %.2f, race %s, sex %s, scale %.2f, props %.2f, camera %.2f/%.2f pitch %.2f",
        unit, tostring(pose.anim), yaw or pose.yaw or 0, lean, lift, tostring(race or "own"), tostring(sex), scale, RD.propsSize or 1, RD.cam.d, RD.cam.z, RD.cam.pitch))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("reader", "seated") end
    return true
end

function RD.Hide()
    RD.pose = nil
    holder:Hide()
    shade:Hide()
    if under then under:Hide() end
    Held(nil)
    Register(true)
    if scene and scene.actor then pcall(scene.actor.ClearModel, scene.actor) end
end

function RD.Shown() return holder:IsShown() end

-- how solid she is (reading by the fire: as see-through as the room
-- around her; a model takes no alpha from its window)
function RD.SetAlpha(a)
    holder:SetAlpha(a)
    if scene and scene.actor and scene.actor.SetAlpha then pcall(scene.actor.SetAlpha, scene.actor, a) end
end

-- the book in her hands changes (reading by the fire goes on to the next one)
function RD.SetBook(st)
    if not RD.pose then return end
    RD.pose.story = st
    Held(RD.pose)
end

