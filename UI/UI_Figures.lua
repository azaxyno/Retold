local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Story scenes (0.6.4): the party of a story, standing together on a
-- misty backdrop at the top of the story's cover, and facing each boss
-- in that boss's scene.
--
-- Each member is shown exactly as they are, or as a shadow (a standing rule):
--  * Real: a live 3D model, only while that player is near you (the game
--    can only draw another player's real look while they are visible).
--    You are always Real on your own stories, in the gear from the run.
--  * Figure: a pale ink drawing of their race and sex (Media\Shadows;
--    0.8.1 part 6, black cut-outs before), with a soft glow in their
--    class color. Never a stand-in with a wrong face, hair, body or
--    gender.
-- Every figure is drawn at the same scale, so a gnome stands smaller than
-- a tauren, and Real models use the camera the shadows were made with.
--
-- Size: the row fits up to five figures in the reader's width. 0.6.7
--: the mouse wheel and + / - zoom around the figures, dragging
-- moves the camera any way (up to a face, down to the boots), and a click
-- on the scene or Enlarge opens the whole party side by side in a big
-- window. Nothing here is protected, so it is safe in combat, and models
-- are cleared when the scene hides.
-- =========================================================
local MEDIA = "Interface\\AddOns\\Retold\\Media\\"
local SHADOW_FILE = {
    [1] = "human", [2] = "orc", [3] = "dwarf", [4] = "nightelf", [5] = "undead", [6] = "tauren",
    [7] = "gnome", [8] = "troll", [9] = "goblin", [10] = "bloodelf", [11] = "draenei", [22] = "worgen",
    [95] = "skyborne_highorder", [96] = "skyborne_windshaper",
}
-- The cut-outs: the figure box is 196x256 inside a 256x256 texture
local TEX_L, TEX_R = 30 / 256, 226 / 256
local FIG_ASPECT = 196 / 256
-- The capture box around that crop (Real models use the same camera)
local CAP_W, CAP_H = 716 / 596, 896 / 780     -- capture size / crop size
local CAP_X = 60 / 596                        -- crop left inside the capture
local MAX_MEMBERS = 5
-- 0.6.7 (tested in game): where each shadow's head is, as a share of the
-- texture's height (its feet stand at about 0.955). A live figure is
-- fitted to its own race's shadow, so you stand exactly as tall as a
-- shadow of your race would (measured from Media/Shadows).
local SHADOW_TOP = {
    f_bloodelf = 0.305, f_draenei = 0.156, f_dwarf = 0.441, f_gnome = 0.531, f_goblin = 0.484,
    f_human = 0.316, f_nightelf = 0.191, f_orc = 0.242, f_skyborne_highorder = 0.312,
    f_skyborne_windshaper = 0.312, f_tauren = 0.039, f_troll = 0.156, f_undead = 0.332, f_worgen = 0.133,
    m_bloodelf = 0.250, m_draenei = 0.078, m_dwarf = 0.430, m_gnome = 0.562, m_goblin = 0.488,
    m_human = 0.266, m_nightelf = 0.145, m_orc = 0.223, m_skyborne_highorder = 0.234,
    m_skyborne_windshaper = 0.230, m_tauren = 0.0, m_troll = 0.176, m_undead = 0.355, m_worgen = 0.129,
    unknown = 0.152,
}
local SHADOW_FEET = 0.955

-- Class colors, as in the story palette (Priest gray, never white)
local CLASS_RGB = {
    WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 },
    ROGUE = { 1.00, 0.96, 0.41 }, PRIEST = { 0.75, 0.75, 0.75 }, SHAMAN = { 0.00, 0.44, 0.87 },
    MAGE = { 0.41, 0.80, 0.94 }, WARLOCK = { 0.58, 0.51, 0.79 }, DRUID = { 1.00, 0.49, 0.04 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 }, MONK = { 0.00, 1.00, 0.59 }, DEMONHUNTER = { 0.64, 0.19, 0.79 },
    EVOKER = { 0.20, 0.58, 0.50 },
}
local ROLE_ORDER = { TANK = 1, HEALER = 2, DAMAGER = 3 }

local function ClassRGB(p)
    local cls = tostring(p and p.classFile or ""):upper()
    local rgb = CLASS_RGB[cls]
    if rgb then return rgb end
    -- 0.8.2: a class this version does not know (an empty one is an older run)
    if cls ~= "" and ns.Unknown then ns.Unknown("class colour", cls) end
    return { 0.85, 0.80, 0.70 }
end

local function Hex(rgb)
    return string.format("%02x%02x%02x", math.floor(rgb[1] * 255), math.floor(rgb[2] * 255), math.floor(rgb[3] * 255))
end

-- 0.6.4: an older run that never recorded someone's race and sex gets a
-- blurred, raceless figure, never another race's outline (a standing rule)
function ns.ShadowTexture(race, sex)
    local file = SHADOW_FILE[tonumber(race) or 0]
    sex = tonumber(sex)
    if not file or (sex ~= 2 and sex ~= 3) then
        -- 0.8.2: a race this version has no figure for (no race at all is an older run)
        if not file and tonumber(race) and ns.Unknown then ns.Unknown("race figure", race) end
        return MEDIA .. "Shadows\\unknown.png", true
    end
    return MEDIA .. "Shadows\\" .. ((sex == 3) and "f_" or "m_") .. file .. ".png"
end

-- 0.8.1 part 6: the race figures are ink drawings in their own colours,
-- so they are drawn untinted. The raceless figure of an older run stays a
-- blurred shape, washed in ink.
-- (Round B2) `soft`: on the Companions book's parchment the raceless figure
-- is a light sepia wash instead (only the Companions callers ask for it;
-- every dark background keeps the strong shape)
local INK_UNKNOWN, INK_SOFT = { 0.20, 0.12, 0.08, 0.80 }, { 0.45, 0.34, 0.24, 0.45 }
local softSeen = {}
local function InkFigure(t, unknown, soft)
    if not t then return end
    if unknown then
        local c = soft and INK_SOFT or INK_UNKNOWN
        t:SetVertexColor(c[1], c[2], c[3], c[4])
        -- (1.4 polish) unknown.png is cream ink since the polish pass
        -- (Dev/art/make_unknown_figure.py), so the tint is the colour drawn
        local look = (soft and "soft sepia wash" or "strong shape") .. ", cream file tinted"
        if not softSeen[look] then
            softSeen[look] = true
            if ns.SelfCheckSeen then ns.SelfCheckSeen("unknown figure", look) end
        end
    else
        t:SetVertexColor(1, 1, 1, 1)
    end
end

-- The unit for a member who is near you right now (visible), or nil
-- 1.0 (tested in game with /retold figtest): the game draws a player from
-- "target", "focus" or their group name, but draws nothing at all from a
-- nameplate name, although it says the model loaded. `drawable` asks only
-- for a name the game can draw from; without it a nameplate still counts
-- as near (the teal frame).
local function NearUnit(name, drawable)
    if type(name) ~= "string" or name == "" then return nil end
    local low = name:lower()
    local function Match(u)
        if not UnitExists(u) or not ns.SafeBool(UnitIsPlayer(u)) then return false end
        local full = ns.GetUnitFullName(u)
        if not full or full:lower() ~= low then return false end
        if not UnitIsVisible then return true end
        local ok, vis = pcall(UnitIsVisible, u)
        return ok and vis == true
    end
    -- 1.0: the steadiest name first (party and raid stay put), "mouseover"
    -- never; the wall pins the figure again whenever this answer changes
    -- (UI_CompanionWall.lua, KeepPinned).
    for i = 1, 4 do
        local pu = "party" .. i
        if UnitExists(pu) and Match(pu) then return pu end
    end
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do
            local ru = "raid" .. i
            if UnitExists(ru) and Match(ru) then return ru end
        end
    end
    for _, u in ipairs({ "focus", "target" }) do
        if UnitExists(u) and Match(u) then return u end
    end
    if drawable then return nil end
    for i = 1, 40 do
        local np = "nameplate" .. i
        if UnitExists(np) and Match(np) then return np end
    end
    return nil
end

-- The story's members for the scene: you in the middle when it is your
-- story, then tank, healer and damage dealers around you
local function SceneMembers(st)
    local me = st.char and st.char == ns.PlayerName()
    -- 0.6.4: one figure per person, also for stories recorded before the
    -- roster fix ("Corwin" and "Corwin Hale")
    local list = ns.StoryParty(st)
    local total = #list
    local you
    for i, p in ipairs(list) do
        if st.char and p.name == st.char then you = table.remove(list, i) break end
    end
    table.sort(list, function(a, b)
        local ra, rb = ROLE_ORDER[a.role or ""] or 4, ROLE_ORDER[b.role or ""] or 4
        if ra ~= rb then return ra < rb end
        return (a.name or "") < (b.name or "")
    end)
    while #list > MAX_MEMBERS - (you and 1 or 0) do table.remove(list) end
    local out = {}
    for _, p in ipairs(list) do table.insert(out, { p = p }) end
    if you then table.insert(out, math.floor(#out / 2) + 1, { p = you, isYou = me }) end
    local more = math.max(0, total - #out)
    return out, more
end

-- =========================================================
-- One figure slot: glow, shadow or live model, and a name
-- =========================================================
local function NewSlot(parent, scene)
    local s = CreateFrame("Frame", nil, parent)
    s.scene = scene
    s.glow = s:CreateTexture(nil, "BACKGROUND", nil, 2)
    s.glow:SetTexture(MEDIA .. "Scene\\glow.png")
    s.glow:SetBlendMode("BLEND")
    s.foot = s:CreateTexture(nil, "BACKGROUND", nil, 3)
    s.foot:SetTexture(MEDIA .. "Scene\\glow.png")
    s.foot:SetVertexColor(0, 0, 0, 0.75)
    s.shadow = s:CreateTexture(nil, "ARTWORK")
    s.shadow:SetTexCoord(TEX_L, TEX_R, 0, 1)
    s.icon = s:CreateTexture(nil, "ARTWORK", nil, 1)
    s.name = UI.BookText(s, "OVERLAY", "body", 12)
    s.name:SetWordWrap(false)
    s.name:SetShadowOffset(1, -1)
    s.name:SetShadowColor(0, 0, 0, 1)
    s:EnableMouse(true)
    s:SetScript("OnEnter", function(self)
        if self.tipTitle then UI.Tooltip(self, self.tipTitle) end
    end)
    s:SetScript("OnLeave", function() UI.HideTooltip() end)
    -- 0.6.4: click a figure for its card (level, looks, what they wore and
    -- won). 0.6.7: a drag that starts on a figure moves the camera instead.
    s:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and self.scene then self.scene:BeginDrag() end
    end)
    s:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" then return end
        local moved = self.scene and self.scene:EndDrag()
        if not moved and self.onClick then UI.HideTooltip(); self.onClick(self) end
    end)
    return s
end

-- =========================================================
-- 0.6.7 (tested in game): a live figure stands exactly as tall as its race's
-- shadow. Its ModelScene covers the figure box, and once the model has
-- loaded the camera is placed from the model's own bounding box: the feet
-- on the shadows' ground line, the head where the race's shadow has its
-- head. If the client can't measure the model, the camera the shadows
-- were captured with is used.
-- =========================================================
local FOV = 0.8

local function ApplyCam(s)
    local m, c = s.model, s.cam
    if not m or not c then return end
    local z = s.camZoom or 1
    local px = s.camPanX or 0
    local pz = s.camPanZ or 0
    -- closer in, and rising toward the face
    pcall(m.SetCameraPosition, m, c.d / z, px, c.z + (c.head - c.z) * (1 - 1 / z) * 0.75 + pz)
end

-- Part 7: a figure whose model is placed shows. In a scene the figures
-- wait for each other and fade in together (Scene:Reveal); until then
-- their race shadow stands in their place, so a slot is never empty.
local function Reveal(s)
    s.ready = true
    if s.scene and s.scene.Reveal then return s.scene:Reveal() end
    if s.model then s.model:SetAlpha(1) end
    if s.shadow then s.shadow:Hide() end
end

-- 0.8.1 (seen in game): the game shrinks a reused actor by about a third
-- each time a model is set on it (actor scale 1.00, 0.67, 0.44, 0.29 ...
-- on the same figure as one book after another was opened), so a figure
-- got smaller on every open. Its scale is set back to 1, the scale the
-- race shadows were captured at.
local function ActorScale(a)
    if not (a and a.GetScale) then return nil end
    local ok, v = pcall(a.GetScale, a)
    return ok and tonumber(v) or nil
end
local function ResetScale(s)
    local a = s.model and s.model.actor
    if a and a.SetScale then pcall(a.SetScale, a, 1) end
end

-- 1.1.0 (seen in game: two companions drew pitch black on the wall while
-- the others beside them drew fine). A ModelScene made here had no light
-- of its own, only whatever the game started it with, and a figure whose
-- body was still being put together when it first drew could stay dark.
-- Every figure now gets its own soft light from the front (the ambient
-- part alone keeps a body from ever drawing black), and it is set again
-- whenever the figure shows, once it is placed, and once more a moment
-- later.
local FIG_LIGHT = {
    dir = { -0.45, 0.60, -0.55 },
    diffuse = { 0.85, 0.80, 0.72 },
    ambient = { 0.55, 0.53, 0.52 },
}
local function Light(m)
    if not m then return end
    pcall(m.SetLightVisible, m, true)
    local E = _G["Enum"]
    local dirType = type(E) == "table" and type(E.ModelLightType) == "table" and E.ModelLightType.Directional
    if m.SetLightType and dirType then pcall(m.SetLightType, m, dirType) end
    local L = FIG_LIGHT
    pcall(m.SetLightDirection, m, L.dir[1], L.dir[2], L.dir[3])
    pcall(m.SetLightDiffuseColor, m, L.diffuse[1], L.diffuse[2], L.diffuse[3])
    local ok = pcall(m.SetLightAmbientColor, m, L.ambient[1], L.ambient[2], L.ambient[3])
    m.lightOK = ok and true or false
end

-- The name a unit stands for now (a unit name moves from one person to
-- another, so a later pass checks it is still the same person)
local function UnitWho(unit)
    if type(unit) ~= "string" or not UnitExists(unit) then return nil end
    local ok, full = pcall(ns.GetUnitFullName, unit)
    return ok and type(full) == "string" and full:lower() or nil
end

-- A figure drawn from a person near you is drawn from them once more a
-- moment after it is placed: by then the game has finished their body
-- (skin, face, what they wear), and a drawing made before that could
-- stay black. Only while the slot still holds that model and the unit is
-- still the same person; then light and camera are set again.
local function AfterPlaced(s)
    local m = s.model
    if not (m and C_Timer and C_Timer.After) then return end
    local turn = (s.lightTurn or 0) + 1
    s.lightTurn = turn
    C_Timer.After(0.1, function()
        if s.lightTurn ~= turn or s.model ~= m then return end
        local again = s.redraw
        s.redraw = nil
        local a = m.actor
        if again and a and UnitWho(again.unit) == again.who
            and pcall(a.SetModelByUnit, a, again.unit, false, true, false, true) then
            if again.gear and a.Undress then
                pcall(a.Undress, a)
                for _, g in ipairs(again.gear) do
                    if type(g) == "table" and g.link then pcall(a.TryOn, a, g.link) end
                end
            end
            pcall(a.SetYaw, a, s.camYaw or 0)
            if a.SetScale then pcall(a.SetScale, a, 1) end
            ns.Debug("ui", "figure drawn again from " .. again.unit .. " once placed")
            if ns.SelfCheckSeen then ns.SelfCheckSeen("figure light", "drawn again once placed") end
        end
        Light(m)
        ApplyCam(s)
        -- 1.1.0: one self-check note per figure (race id, how it was
        -- drawn, whether the light is set), so a dark figure can be told
        -- from the others in the report
        if ns.SelfCheckSeen and s.figPath then
            ns.SelfCheckSeen("figure look", string.format("%s race %s light %s",
                s.figPath, tostring(s.figRace or "?"), m.lightOK and "set" or "not set"))
        end
    end)
end

local function FixedCamera(s, bz, tz)
    ResetScale(s)
    if s.cardFrame then
        if type(bz) == "number" and type(tz) == "number" and tz > bz then
            local span = tz - bz
            local mid = (bz + tz) / 2
            -- Fit ~82% of viewport height so tall races (Tauren, Orc, High/Night Elf) keep clear headroom above horns/ears while short races stay legible
            s.cam = { d = math.max(2.60, span * 1.44), z = mid + span * 0.02, head = tz - span * 0.14 }
        else
            s.cam = { d = 3.15, z = 1.08, head = 1.78 }
        end
        s.fixed, s.framed = true, true
        s.model:ClearAllPoints()
        s.model:SetAllPoints(s)
        if s.camYaw and s.model.actor and s.model.actor.SetYaw then
            pcall(s.model.actor.SetYaw, s.model.actor, s.camYaw)
        end
    else
        s.cam = { d = 5.5, z = 1.1, head = 1.7 }
        s.fixed, s.framed = true, true
        if s.fitW then
            s.model:ClearAllPoints()
            s.model:SetSize(s.fitW * CAP_W, s.fitH * CAP_H)
            s.model:SetPoint("TOPLEFT", s, "TOPLEFT", -s.fitW * CAP_X, 0)
        end
    end
    Light(s.model)
    ApplyCam(s)
    Reveal(s)
    AfterPlaced(s)
end

-- The model's feet and head heights, or nil while it isn't loaded
local function ModelHeight(a)
    if not a or not a.GetActiveBoundingBox then return nil end
    local ok, b1, b2, b3, t1, t2, t3 = pcall(a.GetActiveBoundingBox, a)
    if not ok or b1 == nil then return nil end
    local bz, tz
    if type(b1) == "table" or type(b1) == "userdata" then
        bz, tz = b1.z, b2 and b2.z
    else
        bz, tz = b3, t3
    end
    if type(bz) ~= "number" or type(tz) ~= "number" then return nil end
    -- part 7: a playable body is about 0.8 to 3.5 yards tall. A box out of
    -- that range (seen in game: tiny figures at the bottom of the stage)
    -- is not trusted; the fixed camera is used instead
    if tz - bz < 0.6 or tz - bz > 4 then return false end
    return bz, tz
end

-- What the game really did with a figure, for the debug log (read back,
-- so a figure drawn the wrong size can be told apart in the self-check)
local function CamNote(s, what, bz, tz, was)
    local m = s.model
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("figure", string.format("%s %dx%d", what, math.floor((m and m:GetWidth() or 0) + 0.5), math.floor((m and m:GetHeight() or 0) + 0.5)))
    end
    local function Get(obj, fn, ...)
        if not (obj and obj[fn]) then return "?" end
        local ok, a, b, c = pcall(obj[fn], obj, ...)
        if not ok then return "x" end
        if c ~= nil then return string.format("%.2f/%.2f/%.2f", tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0) end
        return string.format("%.2f", tonumber(a) or 0)
    end
    ns.Debug("ui", string.format("figure %s: box %s, fov %s, camera %s, actor scale %s%s, frame %dx%d at %s",
        what, bz and string.format("%.2f", tz - bz) or "?", Get(m, "GetCameraFieldOfView"),
        Get(m, "GetCameraPosition"), Get(m and m.actor, "GetScale"),
        (was and math.abs(was - 1) > 0.01) and string.format(" (the game had %.2f)", was) or "",
        math.floor((m and m:GetWidth() or 0) + 0.5), math.floor((m and m:GetHeight() or 0) + 0.5), Get(m, "GetEffectiveScale")))
end

-- 0.8.1 (seen in game): the model's own box is not a steady measure. The
-- same character measured 2.09 and 2.68 yards a moment apart, and was
-- drawn at half the shadow's height and smaller on each open. Every live
-- figure now uses the camera the race shadows were captured with, so it
-- stands exactly where and as tall as its shadow; the box is only noted.
local function FrameActor(s)
    local m = s.model
    if not m or not m.actor or s.fixed then return false end
    local bz, tz = ModelHeight(m.actor)
    -- nil: not loaded yet (asked again on the next frames)
    if bz == nil then return false end
    pcall(m.SetCameraFieldOfView, m, FOV)
    local was = ActorScale(m.actor)
    FixedCamera(s, bz, tz)
    CamNote(s, "framed", bz or nil, tz, was)
    return true
end

-- A ModelScene with one actor and the shadows' camera. Its figure slot is
-- m.slot (a kept likeness, below, moves from slot to slot).
local function NewScene(parent)
    local ok, m = pcall(CreateFrame, "ModelScene", nil, parent)
    if not ok or not m or not m.CreateActor then return nil end
    pcall(m.SetCameraNearClip, m, 0.1)
    pcall(m.SetCameraFarClip, m, 100)
    pcall(m.SetCameraFieldOfView, m, FOV)
    pcall(m.SetCameraPosition, m, 5.5, 0, 1.1)
    pcall(m.SetCameraOrientationByYawPitchRoll, m, math.pi, 0, 0)
    Light(m)
    -- (shown again, as a kept likeness lent to a portrait is: its light
    -- and camera are set again, and once more a moment later)
    m:HookScript("OnShow", function(self)
        Light(self)
        local s = self.slot
        if s and s.model == self and s.framed then
            ApplyCam(s)
            AfterPlaced(s)
        end
    end)
    local okA, actor = pcall(m.CreateActor, m)
    if not okA or not actor then return nil end
    m.actor = actor
    m:EnableMouse(false)
    if m.EnableMouseWheel then pcall(m.EnableMouseWheel, m, false) end
    if m.SetMouseClickEnabled then pcall(m.SetMouseClickEnabled, m, false) end
    if m.SetMouseMotionEnabled then pcall(m.SetMouseMotionEnabled, m, false) end
    pcall(actor.SetScript, actor, "OnModelLoaded", function()
        local s = m.slot
        if s and s.model == m and not s.framed then FrameActor(s) end
    end)
    -- until the model is measured it stays invisible (no jump in size)
    m:SetScript("OnUpdate", function(self, elapsed)
        local s = self.slot
        if not s or s.model ~= self or s.framed then return end
        self.wait = (self.wait or 0) + (elapsed or 0)
        if not FrameActor(s) and self.wait > 1.5 then
            -- 1.0 (seen in game: a companion near you showed an empty
            -- card): a figure on its own whose model never loaded at all
            -- keeps its race shadow until the model comes, instead of
            -- showing an empty frame. (In a scene the figures wait for
            -- each other, so they are placed as before.)
            local a = self.actor
            if not s.scene and a and a.GetActiveBoundingBox and ModelHeight(a) == nil then
                if not self.noted then self.noted = true; CamNote(s, "not loaded yet, shadow kept") end
                return
            end
            local was = ActorScale(self.actor)
            FixedCamera(s)
            CamNote(s, "placed unmeasured", nil, nil, was)
        end
    end)
    return m
end

-- =========================================================
-- 1.0: KEPT LIKENESSES. The game draws someone you are not grouped with
-- only from "target", "focus" or "mouseover" (never from a nameplate),
-- and a drawing it has made stays when that name moves on (tested in
-- game with /retold figtest). So whenever a companion is your target, focus,
-- under the mouse or in your group, they are drawn once into a model of
-- their own and kept for this session; the Companions wall lends that
-- model to their portrait while they stand near you. Nothing is saved.
-- =========================================================
local KEPT, KEPT_ORDER, KEPT_MAX = {}, {}, 12

-- parks a kept model out of sight (it still loads while parked)
-- 1.0 (seen in game: a companion kept while targeted went back to ink
-- when the target was cleared): a model off the screen or fully clear
-- is never drawn, so the game never loaded it while it still knew who
-- they were. A parked model now sits on the screen, one pixel in the
-- bottom left corner and all but clear, so the game loads it at once.
-- 1.1.0 (a one pixel model could come back black): it is parked at the
-- size of a normal figure, still all but clear.
local PARK_W, PARK_H = 140, 210
local function Park(k)
    k.slot = nil
    k:SetParent(UIParent)
    k:ClearAllPoints()
    k:SetSize(PARK_W, PARK_H)
    k:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    k:SetFrameStrata("BACKGROUND")
    k:SetAlpha(0.01)
    k:Show()
end

local function KeepLook(key, unit)
    if type(key) ~= "string" or type(unit) ~= "string" or unit:find("^nameplate") then return end
    local k = KEPT[key]
    if k and k.slot then return end
    if not k then
        if #KEPT_ORDER >= KEPT_MAX then
            for i, old in ipairs(KEPT_ORDER) do
                local o = KEPT[old]
                if o and not o.slot then
                    table.remove(KEPT_ORDER, i)
                    KEPT[old] = nil
                    pcall(o.actor.ClearModel, o.actor)
                    o:Hide()
                    break
                end
            end
            if #KEPT_ORDER >= KEPT_MAX then return end
        end
        k = NewScene(UIParent)
        if not k then return end
        k.kept = key
        KEPT[key] = k
        table.insert(KEPT_ORDER, key)
        Park(k)
    end
    if pcall(k.actor.SetModelByUnit, k.actor, unit, false, true, false, true) then
        pcall(k.actor.SetYaw, k.actor, 0)
        k.has = true
        -- 1.1.0 (a likeness kept the moment someone came under the mouse
        -- could stay black): it is drawn from them once more a moment
        -- later, while that unit is still the same person
        local who = UnitWho(unit)
        if who and C_Timer and C_Timer.After then
            C_Timer.After(0.5, function()
                if KEPT[key] ~= k or UnitWho(unit) ~= who then return end
                if pcall(k.actor.SetModelByUnit, k.actor, unit, false, true, false, true) then
                    pcall(k.actor.SetYaw, k.actor, 0)
                    if k.actor.SetScale then pcall(k.actor.SetScale, k.actor, 1) end
                    Light(k)
                    if k.slot and k.slot.model == k and k.slot.framed then ApplyCam(k.slot) end
                end
            end)
        end
        if ns.Notify then ns.Notify("figureKept", key) end
        -- (the test build notes whether the game really loaded it)
        if C_Timer and C_Timer.After then
            C_Timer.After(1, function()
                local bz, tz = ModelHeight(k.actor)
                ns.Debug("ui", string.format("figure kept from %s: %s", unit,
                    bz and string.format("loaded, box %.2f", tz - bz) or (bz == false and "loaded, box odd") or "not loaded"))
            end)
        end
    end
end

local function HasKept(key) return KEPT[key] ~= nil and KEPT[key].has == true end

-- the companion a unit is, when it is another player on your wall
local function KeepUnit(unit)
    if not (UnitExists(unit) and ns.SafeBool(UnitIsPlayer(unit))) then return end
    if ns.SafeBool(UnitIsUnit and UnitIsUnit(unit, "player")) then return end
    local ok, vis = pcall(UnitIsVisible, unit)
    if UnitIsVisible and not (ok and vis == true) then return end
    local key = ns.CompanionByName and ns.CompanionByName(ns.UnitCompanionName(unit))
    local d = key and RetoldDB and RetoldDB.players and RetoldDB.players[key]
    if d and d.kind ~= "npc" and d.kind ~= "pet" then KeepLook(key, unit) end
end
local function KeepGroup()
    for i = 1, 4 do KeepUnit("party" .. i) end
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do KeepUnit("raid" .. i) end
    end
end
ns.On("PLAYER_TARGET_CHANGED", function() KeepUnit("target") end)
ns.On("PLAYER_FOCUS_CHANGED", function() KeepUnit("focus") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() KeepUnit("mouseover") end)
ns.On("GROUP_ROSTER_UPDATE", KeepGroup)
-- (a right-click add: they are already your target when they become a companion)
if ns.Listen then
    ns.Listen("companionChanged", function()
        KeepUnit("target")
        KeepUnit("focus")
        KeepGroup()
    end)
end

-- gives a slot's borrowed kept model back to the keeper
local function ReturnKept(s)
    local k = s.model
    if not (k and k.kept) then return end
    k:SetAlpha(0)
    Park(k)
    s.model = s.ownModel
    if s.model then s.model:Hide() end
end

-- A live model box for a slot, made the first time it is needed
local function SlotModel(s)
    ReturnKept(s)
    if s.model ~= nil then return s.model or nil end
    s.model = false
    local m = NewScene(s)
    if not m then return nil end
    m.slot = s
    s.model, s.ownModel = m, m
    return m
end

local function ClearSlotModel(s)
    s.framed, s.fixed, s.cam, s.ready = false, false, nil, nil
    s.redraw, s.lightTurn = nil, nil
    ReturnKept(s)
    if s.model and s.model.actor then pcall(s.model.actor.ClearModel, s.model.actor) end
    if s.model then s.model:Hide() end
end

-- Draws a live model of unit; dressed in gear (the run's) when given.
-- False when this client can't.
local function ShowReal(s, unit, gear)
    -- (the game draws nothing from a nameplate name, see NearUnit)
    if type(unit) ~= "string" or unit:find("^nameplate") then return false end
    local m = SlotModel(s)
    if not m then return false end
    local a = m.actor
    s.framed, s.fixed, s.cam, s.ready = false, false, nil, nil
    local ok = pcall(a.SetModelByUnit, a, unit, false, true, false, true)
    if not ok then return false end
    s.redraw = { unit = unit, who = UnitWho(unit), gear = gear }
    s.figPath = "drawn"
    local okR, _, _, rid = pcall(UnitRace, unit)
    s.figRace = okR and ns.SafeNum(rid) or nil
    if gear and a.Undress then
        pcall(a.Undress, a)
        for _, g in ipairs(gear) do
            if type(g) == "table" and g.link then pcall(a.TryOn, a, g.link) end
        end
    end
    pcall(a.SetYaw, a, 0)
    ResetScale(s)
    m.wait, m.noted = 0, nil
    m:SetAlpha(0)
    m:Show()
    -- framed once the model has loaded (OnModelLoaded, or the next frames)
    return true
end

-- 0.7.0: a dressed stand-in for someone who is not near you: their race in
-- the outfit they wore (look.slots appearances, else their gear links),
-- on a body of your own sex (the game can't draw the other sex from your
-- model). A book's author may carry a likeness they picked (an NPC face,
-- p.face): that model is undressed and dressed the same way where the
-- client allows. Every step is in a pcall; a refusal falls back to the
-- shadow. Returns "face", "standin" or false.
local function Dress(a, p)
    local look = type(p.look) == "table" and p.look or nil
    local dressed = false
    if a.Undress then pcall(a.Undress, a) end
    if look and type(look.slots) == "table" and a.SetItemTransmogInfo and ItemUtil and ItemUtil.CreateItemTransmogInfo then
        for slot, v in pairs(look.slots) do
            if type(v) == "table" and (v.a or 0) > 0 then
                local okI, info = pcall(ItemUtil.CreateItemTransmogInfo, v.a, v.s or 0, v.i or 0)
                if okI and info and pcall(a.SetItemTransmogInfo, a, info, slot) then dressed = true end
            end
        end
    end
    if not dressed and a.TryOn then
        for _, g in ipairs(type(p.gear) == "table" and p.gear or {}) do
            if type(g) == "table" and g.link and pcall(a.TryOn, a, g.link) then dressed = true end
        end
    end
    return dressed
end

-- Can `p` be shown as a likeness? Their race and what they wore are
-- recorded, and either they chose a face, or their body is your own
-- character's (the game lends your body, in their race; it can't lend the
-- other one). 1.0: a scene asks this of everyone first (all or none).
local function CanStandIn(p)
    if ns.Get("standIns") == false or type(p) ~= "table" then return false end
    local look = type(p.look) == "table" and p.look or nil
    local race = tonumber((look and look.race) or p.race)
    local sex = tonumber((look and look.sex) or p.sex)
    if not race or not (look or type(p.gear) == "table" and #p.gear > 0) then return false end
    if type(p.face) == "table" and tonumber(p.face.id) then return true end
    local mySex = ns.SafeNum(UnitSex and UnitSex("player"))
    return sex ~= nil and mySex ~= nil and sex == mySex
end

local function ShowStandIn(s, p)
    if not CanStandIn(p) then return false end
    local look = type(p.look) == "table" and p.look or nil
    local race = tonumber((look and look.race) or p.race)
    local sex = tonumber((look and look.sex) or p.sex)
    local m = SlotModel(s)
    if not m then return false end
    local a = m.actor
    s.framed, s.fixed, s.cam, s.ready = false, false, nil, nil
    s.redraw = nil
    s.figPath, s.figRace = "stand-in", race
    local kind
    if type(p.face) == "table" and tonumber(p.face.id) and a.SetModelByCreatureDisplayID
        and pcall(a.SetModelByCreatureDisplayID, a, tonumber(p.face.id)) then
        kind = "face"
    else
        local mySex = ns.SafeNum(UnitSex and UnitSex("player"))
        if not sex or not mySex or sex ~= mySex then return false end
        if not pcall(a.SetModelByUnit, a, "player", false, true, false, true, false, race) then return false end
        kind = "standin"
    end
    Dress(a, p)
    pcall(a.SetYaw, a, 0)
    ResetScale(s)
    m.wait, m.noted = 0, nil
    m:SetAlpha(0)
    m:Show()
    -- framed once the model has loaded (OnModelLoaded, or the next frames)
    return kind
end
UI.ShowStandIn = ShowStandIn
UI.CanStandIn = CanStandIn
local STAND_TIP = { face = "The likeness they chose, in the outfit they wore. The game can't send a face.",
    standin = "A likeness: their race and the outfit they wore. Faces can't be recorded." }

-- Places the model box over the slot's figure box (w x h)
local function FitModel(s, w, h)
    if not s.model then return end
    s.fitW, s.fitH = w, h
    s.model:ClearAllPoints()
    if s.fixed and not s.cardFrame then
        s.model:SetSize(w * CAP_W, h * CAP_H)
        s.model:SetPoint("TOPLEFT", s, "TOPLEFT", -w * CAP_X, 0)
    else
        s.model:SetAllPoints(s)
    end
end

-- 1.0: lends a slot the model kept for `key` (KEPT LIKENESSES above).
-- False when none is kept.
local function ShowKept(s, key)
    local k = KEPT[key]
    if k and k.has then ns.Debug("ui", "figure kept lent to a portrait") end
    if not (k and k.has) then return false end
    if k.slot and k.slot ~= s then return false end
    if s.model and s.model ~= k then s.model:Hide() end
    s.framed, s.fixed, s.cam, s.ready = false, false, nil, nil
    s.redraw = nil
    k.slot = s
    s.figPath = "kept"
    local kd = RetoldDB and RetoldDB.players and RetoldDB.players[key]
    s.figRace = kd and tonumber(kd.race) or nil
    k:SetParent(s)
    k:SetAlpha(0)
    s.model = k
    ResetScale(s)
    k.wait, k.noted = 0, nil
    k:Show()
    if s.fitW then FitModel(s, s.fitW, s.fitH) end
    -- framed on the next frames, as a model set by unit is
    return true
end

-- =========================================================
-- The boss box: a model of the boss when the game can draw it, else its
-- icon, always with a crimson glow
-- =========================================================
-- 0.6.4: puts a story's boss into a PlayerModel: its display ID (recorded
-- in the fight, remembered from a later meeting, or from the Encounter
-- Journal), else its creature ID. True when a model was set.
local function SetBossModel(m, st, name)
    if not m then return false end
    pcall(m.ClearModel, m)
    local display, npc = ns.BossLooks(st, name)
    local shown = false
    if display and m.SetDisplayInfo then shown = pcall(m.SetDisplayInfo, m, display) end
    if not shown and npc and m.SetCreature then shown = pcall(m.SetCreature, m, npc) end
    if shown then pcall(m.SetFacing, m, -0.5) end
    return shown
end
UI.SetBossModel = SetBossModel
-- Whether a boss model can be drawn by now: true or false, or nil when
-- this client cannot say (OnModelLoaded does not fire for every model)
local function BossModelReady(m)
    if not (m and m.GetModelFileID) then return nil end
    local ok, id = pcall(m.GetModelFileID, m)
    if not ok then return nil end
    return (type(id) == "number" and id > 0) or (type(id) == "string" and id ~= "") or false
end
UI.BossModelReady = BossModelReady
local BOSS_UNKNOWN = "Its look isn't known: the game's journal doesn't have it and it isn't in Retold's list of bosses yet."

-- 0.6.8: poses, from the game's own animations (a model without one
-- stands): ready to fight, or the boss lying dead after the kill
local ANIM_STAND, ANIM_DEAD, ANIM_READY1H, ANIM_READYBOW, ANIM_READYSPELL = 0, 6, 26, 29, 51
local CASTERS = { MAGE = true, PRIEST = true, WARLOCK = true, SHAMAN = true, DRUID = true }
local function Pose(s, p, pose)
    local a = s.model and s.model.actor
    if not (a and a.SetAnimation) then return end
    local anim = ANIM_STAND
    if pose == "fight" then
        local cf = p and p.classFile or ""
        anim = (cf == "HUNTER" and ANIM_READYBOW) or (CASTERS[cf] and ANIM_READYSPELL) or ANIM_READY1H
    end
    pcall(a.SetAnimation, a, anim)
end

local function ShowBoss(slot, name, st, pose)
    slot.icon:Hide()
    if slot.bossModel == nil then
        local ok, m = pcall(CreateFrame, "PlayerModel", nil, slot)
        slot.bossModel = (ok and m) or false
        if slot.bossModel then slot.bossModel:SetAllPoints(slot) end
    end
    local m = slot.bossModel
    local shown = m and SetBossModel(m, st, name) or false
    if m then if shown then m:Show() else m:Hide() end end
    -- 0.8.1: a soft wash of ink in the boss's shape stands there until
    -- the model has loaded, and stays when the game cannot draw it (it
    -- was a solid black shape that read as a missing picture)
    slot.icon:SetTexture(UI.BookArt("bossInk"))
    slot.icon:SetTexCoord(0, 1, 0, 1)
    slot.icon:SetVertexColor(0.20, 0.12, 0.08, 0.85)
    slot.icon:ClearAllPoints()
    slot.icon:SetAllPoints(slot)
    slot.icon:Show()
    if shown then
        local anim = (pose == "fall") and ANIM_DEAD or ((pose == "fight") and ANIM_READY1H or ANIM_STAND)
        if m.SetAnimation then pcall(m.SetAnimation, m, anim) end
        -- again once the model has loaded (a new model starts standing)
        pcall(m.SetScript, m, "OnModelLoaded", function(self)
            slot.icon:Hide()
            if self.SetAnimation then pcall(self.SetAnimation, self, anim) end
        end)
        -- a model that was ready at once never says it has loaded
        slot.bossAsk = (slot.bossAsk or 0) + 1
        local ask = slot.bossAsk
        if C_Timer and C_Timer.After then
            for _, wait in ipairs({ 0.4, 1.5 }) do
                C_Timer.After(wait, function()
                    if slot.bossAsk == ask and BossModelReady(m) ~= false then slot.icon:Hide() end
                end)
            end
        end
    end
    slot.tipTitle = "|cffdc143c" .. name .. "|r"
    slot.tipText = shown and "Boss" or ("Boss. " .. BOSS_UNKNOWN)
end

-- 1.1.0 (in-game proof): what the game says about a figure's model right
-- now, for the debug log: whether its body has loaded (and how tall it
-- measures), or that the slot has no model at all
local function ModelState(s)
    local m = s and s.model
    if not m then return "no model" end
    local a = m.actor
    local loaded
    if a and a.IsLoaded then
        local ok, v = pcall(a.IsLoaded, a)
        if ok and type(v) == "boolean" then loaded = v end
    end
    local bz, tz = ModelHeight(a)
    local box = bz and string.format("box %.2f", tz - bz) or (bz == false and "box odd" or "no box")
    if loaded == nil then return box end
    return (loaded and "loaded, " or "not loaded, ") .. box
end

-- Shared with UI_Scenes.lua and UI_FigureWindow.lua
UI.figures = {
    ModelState = ModelState,
    ApplyCam = ApplyCam, BOSS_UNKNOWN = BOSS_UNKNOWN, ClassRGB = ClassRGB, ClearSlotModel = ClearSlotModel,
    FIG_ASPECT = FIG_ASPECT, FitModel = FitModel, HasKept = HasKept, Hex = Hex, InkFigure = InkFigure, INK_SOFT = INK_SOFT, INK_UNKNOWN = INK_UNKNOWN, MEDIA = MEDIA, NearUnit = NearUnit,
    NewSlot = NewSlot, Pose = Pose, SHADOW_TOP = SHADOW_TOP, SHADOW_FEET = SHADOW_FEET, SHADOW_FILE = SHADOW_FILE, STAND_TIP = STAND_TIP, SceneMembers = SceneMembers,
    SetBossModel = SetBossModel, ShowBoss = ShowBoss, ShowKept = ShowKept, ShowReal = ShowReal, ShowStandIn = ShowStandIn, CanStandIn = CanStandIn,
    TEX_L = TEX_L, TEX_R = TEX_R,
}
