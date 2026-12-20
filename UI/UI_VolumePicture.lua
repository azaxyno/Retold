local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- The solo book's pictures (1.4, milestone 4, package P): what both of
-- its pages draw from the art registry, the zone maps and the shipped ink.
--   VP.ArcIcon(arc)            the ink icon of a card (Media\Tale\ink-*.png)
--   VP.Emblem(art)             a moment's chapter emblem, or nil
--   VP.Disc(parent, size)      a cream disc (a pin, a class dot)
--   VP.Soft(frame, tex)        fades a picture's edges into the page
--   VP.Banner(box, tex, vol, head)            the left page's band
--   VP.ZoneMap(box, wash, ink, mapId)          a shipped zone map, sepia
--   VP.Hero(hero, card, m, vol, head)          a moment's picture: the ladder
-- The ladder for a moment, first answer wins (the approved mockup and the
-- M4 spec): the plate ns.Art.Moment gives ("foe" or "moment"); the foe's
-- 3D figure (ns.Art.Figure, the book figures' model call, guarded; a model
-- that does not load falls through); the chapter emblem on the scene wash;
-- the zone's banner or its ink wash; plain parchment (the drawn warm paper
-- once it is shipped, else nothing drawn). The 1.4 art pack (18 Dec) ships
-- every moment and foe plate, so a moment's plate answers first.
-- Every step says in the debug log which one drew and at what size, and
-- every custom file says once whether the game really loaded it (ns.Art.Probe).
-- =========================================================
local VP = {}
UI.volumePicture = VP

local N = TL.N
VP.ROOT = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"
VP.EMBLEMS = VP.ROOT .. "Emblems\\"
VP.GLOW = VP.ROOT .. "FX\\glow.png"
VP.CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
-- A plate (a banner or a moment's picture) is painted 512 x 256. The
-- banner shows its middle 125 rows. (1.4, wave 2, package 2E) The pages
-- are 512 wide now, so both show at the plate's own size: the banner
-- 512 x 125 across the left page, a moment's plate whole at 512 x 256 on
-- the right page, never cropped and never stretched (1.4 rulings, Q2).
VP.PLATE = { w = 512, h = 256 }
VP.BANNER_ROWS = 125
VP.BANNER_V = { (VP.PLATE.h - VP.BANNER_ROWS) / 2 / VP.PLATE.h, 1 - (VP.PLATE.h - VP.BANNER_ROWS) / 2 / VP.PLATE.h }
VP.HERO_V = { 0, 1 }
VP.HERO = { w = UI.tale.RIGHT.w, emblem = 160, model = 340 }
VP.HERO.h = math.floor(VP.HERO.w * VP.PLATE.h / VP.PLATE.w + 0.5)
-- the model is given this long to load before the ladder goes on
VP.MODEL_WAIT = 1.0

-- the ink icon of each kind of card (the mockup's set, all shipped)
VP.ARC_ICON = { arrival = "ink-door", ["return"] = "ink-flag", fall = "ink-death", debt = "ink-fight",
    settled = "ink-boss-comeback", stranger = "ink-people", company = "ink-bond", named = "ink-boss-fall",
    road = "ink-up", errand = "ink-letter", edge = "ink-down", kept = "ink-loot", mark = "ink-quill",
    tale = "ink-letter", later = "ink-time" }
-- SetTexture, with the art registry's one-line proof of what the game loaded
function VP.SetTex(tex, path, where)
    if ns.Art and ns.Art.SetTex then return ns.Art.SetTex(tex, path, where) end
    return tex:SetTexture(path)
end

-- The bottom step: the drawn warm paper on a texture, or hidden while it is pending.
-- True when the paper was drawn.
function VP.Paper(tex, v)
    local p, how = nil, "flat"
    if ns.Art and ns.Art.Parchment then
        local ok, a, b = pcall(ns.Art.Parchment)
        if ok then p, how = a, b end
    end
    if how == "paper" and p then
        VP.SetTex(tex, p, "paper")
        tex:SetVertexColor(1, 1, 1, 1)
        tex:SetTexCoord(0, 1, v and v[1] or 0, v and v[2] or 1)
        tex:SetAlpha(1)
        tex:Show()
        return true
    end
    tex:Hide()
    return false
end

function VP.ArcIcon(arc) return TL.ART .. (VP.ARC_ICON[arc or ""] or "ink-star") .. ".png" end

-- 1.4 rulings (the 23 icon keys): a card's or a pin's icon comes from the
-- art registry (ns.Art.IconKey -> ns.Art.Icon: the hand-inked icon when it
-- is shipped, else the old ink icon); without the registry's icons, the
-- arc's ink icon. Returns the path and where it came from ("icon key" or
-- "arc"), for the debug log.
function VP.Icon(card)
    local A = ns.Art
    if card and A and A.Icon and A.IconKey then
        local okK, key = pcall(A.IconKey, card)
        if okK and key then
            local okP, path, level = pcall(A.Icon, key)
            if okP and type(path) == "string" and path ~= "" then return path, "icon " .. tostring(key), level == "icon" end
        end
    end
    return VP.ArcIcon(card and card.arc), "arc " .. tostring(card and card.arc), false
end

-- a moment's chapter emblem, by the card's art (the shipped Media\Emblems set)
VP.KIND_EMBLEM = { death = "death", grudge = "battle", revenge = "victory", stranger = "meeting", level = "travel",
    arrive = "map", close_call = "escape", gear = "loot", milestone = "letter", dungeon_link = "crypt",
    elite = "beast", rare = "beast", quest_turn = "quest" }
function VP.Emblem(art)
    local e = VP.KIND_EMBLEM[art or ""]
    return e and (VP.EMBLEMS .. e .. ".png") or nil
end

-- ink for the ember (an open score) and the class inks made for parchment
VP.EMBER = { 0.62, 0.26, 0.10 }
-- 1.4 rulings (Q8): a speaker's name stands in a darker class ink. The
-- tale's class inks are taken a shade deeper here until they read on the
-- parchment at a contrast of 4.5 to 1 or more (the priest's grey and the
-- rogue's yellow were the faintest); the hue is kept.
VP.PAPER = { 0.902, 0.827, 0.678 }
VP.INK_CONTRAST = 4.5
local function Lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
local function Lum(r, g, b) return 0.2126 * Lin(r) + 0.7152 * Lin(g) + 0.0722 * Lin(b) end
function VP.Contrast(r, g, b)
    local P = VP.PAPER
    return (Lum(P[1], P[2], P[3]) + 0.05) / (Lum(r, g, b) + 0.05)
end
local deep = {}
function VP.ClassInk(class)
    local T = ns.tale
    local hex = class and T and T.ClassInk and T.ClassInk(class) or nil
    if not hex or #hex ~= 6 then return hex end
    if deep[hex] then return deep[hex] end
    local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
    local k = 1
    while k > 0.2 and VP.Contrast(r * k, g * k, b * k) < VP.INK_CONTRAST do k = k - 0.02 end
    local out = string.format("%02x%02x%02x", math.floor(r * k * 255 + 0.5), math.floor(g * k * 255 + 0.5), math.floor(b * k * 255 + 0.5))
    deep[hex] = out
    ns.Debug("ui", string.format("volume class ink %s: %s -> %s, contrast %.1f", tostring(class), hex, out,
        VP.Contrast(r * k, g * k, b * k)))
    return out
end

function VP.Disc(parent, size, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    t:SetTexture(VP.CIRCLE)
    if size then t:SetSize(size, size) end
    return t
end

-- Fades a picture's edges into the page: the room's soft glow as its mask
-- (guarded: a client without masks shows the picture with its edges)
function VP.Soft(frame, tex)
    if not (frame and frame.CreateMaskTexture and tex and tex.AddMaskTexture) then return false end
    local m = frame.rpcSoftMask
    if m == nil then
        local ok, mk = pcall(frame.CreateMaskTexture, frame)
        m = ok and mk or false
        if m and not pcall(m.SetTexture, m, VP.GLOW, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then m = false end
        if m then
            m:SetPoint("TOPLEFT", frame, "TOPLEFT", -frame:GetWidth() * 0.12, frame:GetHeight() * 0.18)
            m:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", frame:GetWidth() * 0.12, -frame:GetHeight() * 0.18)
        end
        frame.rpcSoftMask = m
    end
    if not m then return false end
    tex.rpcMasks = tex.rpcMasks or {}
    if not tex.rpcMasks[m] then
        if pcall(tex.AddMaskTexture, tex, m) then tex.rpcMasks[m] = true end
    end
    return tex.rpcMasks[m] and true or false
end

-- The zone of the atlas (the way map's shipped drawings), or nil
function VP.Zone(mapId)
    local A = ns.wayAtlas
    return A and A.zones and mapId and A.zones[tonumber(mapId)] or nil
end
function VP.ZonePath(file)
    local A = ns.wayAtlas
    return (A and A.FOLDER or (VP.ROOT .. "Map\\")) .. file
end

-- The left page's band: the biome plate, else the zone's ink wash, else
-- nothing (a month has no zone: plain parchment). Returns the step.
function VP.Banner(box, tex, vol, head)
    local path, level = nil, "parchment"
    if ns.Art and ns.Art.Biome then
        local ok, p, l = pcall(ns.Art.Biome, vol)
        if ok then path, level = p, l end
    end
    tex:SetVertexColor(1, 1, 1, 1)
    if level == "biome" and path then
        VP.SetTex(tex, path, "banner")
        tex:SetTexCoord(0, 1, VP.BANNER_V[1], VP.BANNER_V[2])
        tex:SetAlpha(1)
        tex:Show()
    else
        local zone = head and head.mode ~= "endgame" and VP.Zone(head.mapId) or nil
        if zone and zone.wash then
            level = "wash"
            tex:SetTexture(VP.ZonePath(zone.wash))
            tex:SetTexCoord(0, 1, 0.25, 0.75)
            tex:SetAlpha(0.55)
            tex:Show()
        else
            level = VP.Paper(tex, VP.BANNER_V) and "paper" or "parchment"
        end
    end
    VP.Soft(box, tex)
    return level
end

-- A shipped zone map on a box: the land's colour wash under the ink, both
-- faded at the edges, a little sepia. False when the atlas has no drawing.
function VP.ZoneMap(box, wash, ink, mapId)
    local zone = VP.Zone(mapId)
    if not (zone and zone.file) then
        wash:Hide()
        ink:Hide()
        return false
    end
    if zone.wash then
        wash:SetTexture(VP.ZonePath(zone.wash))
        wash:SetAlpha(0.62)
        wash:Show()
        VP.Soft(box, wash)
    else
        wash:Hide()
    end
    ink:SetTexture(VP.ZonePath(zone.file))
    ink:SetVertexColor(0.62, 0.46, 0.30, 1)
    ink:SetAlpha(0.85)
    ink:Show()
    VP.Soft(box, ink)
    return true
end

-- ---------------------------------------------------------
-- A moment's picture
-- ---------------------------------------------------------
-- (the registry reads a beat: one is put together from the card and its
-- detail, never read from the saved volume)
local HOW_OF, MILE_OF = {}, {}
do
    local TV = ns.taleVolume
    for k, v in pairs(TV and TV.HOW or {}) do HOW_OF[v] = k end
    for k, v in pairs(TV and TV.MILESTONE or {}) do MILE_OF[v] = k end
end
function VP.BeatOf(card, m)
    local b = { kind = card.art, isEpilogue = card.epilogue, mapId = m and m.where and m.where.mapId }
    for _, r in ipairs(m and m.facts or {}) do
        if r.label == "How you met" and HOW_OF[r.value] then b.how = HOW_OF[r.value] end
        if r.label == "What" and MILE_OF[r.value] then b.how = MILE_OF[r.value] end
    end
    if card.art == "milestone" and not b.how and card.arc == "mark" then b.how = "mark" end
    if m and m.foe then
        b.foe, b.creatureId, b.isPlayer = m.foe.name, m.foe.creatureId, m.foe.isPlayer
    end
    return b
end

-- the hero's pieces, made once
function VP.MakeHero(hero)
    local H = VP.HERO
    hero.plate = hero:CreateTexture(nil, "ARTWORK", nil, 1)
    hero.plate:SetAllPoints(hero)
    hero.wash = hero:CreateTexture(nil, "ARTWORK", nil, 0)
    hero.wash:SetAllPoints(hero)
    hero.wash:SetTexture(TL.ART .. "scene-wash.png")
    hero.emblem = hero:CreateTexture(nil, "ARTWORK", nil, 2)
    hero.emblem:SetSize(H.emblem, H.emblem)
    hero.emblem:SetPoint("CENTER", hero, "CENTER", 0, 0)
    hero.ground = hero:CreateTexture(nil, "ARTWORK", nil, 2)
    hero.ground:SetTexture(VP.GLOW)
    hero.ground:SetVertexColor(0.30, 0.18, 0.08, 0.35)
    hero.ground:SetSize(220, 46)
    hero.ground:SetPoint("BOTTOM", hero, "BOTTOM", 0, 10)
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, hero)
    hero.model = ok and m or nil
    if hero.model then
        hero.model:SetSize(H.model, H.h)
        hero.model:SetPoint("CENTER", hero, "CENTER", 0, 0)
        hero.model:Hide()
    end
    VP.Soft(hero, hero.plate)
    VP.Soft(hero, hero.wash)
end

local function Clear(hero)
    hero.plate:Hide()
    hero.wash:Hide()
    hero.emblem:Hide()
    hero.ground:Hide()
    if hero.model then
        hero.model:Hide()
        pcall(hero.model.ClearModel, hero.model)
    end
    hero.token = (hero.token or 0) + 1
end

local function Told(hero, step, why)
    hero.step = step
    local w, h = N(hero:GetWidth()), N(hero:GetHeight())
    local line = string.format("volume picture: card %s, step %s%s, %dx%d, shown %s", tostring(hero.cardId), step,
        why and (" (" .. why .. ")") or "", math.floor(w + 0.5), math.floor(h + 0.5), tostring(hero:IsVisible() and true or false))
    ns.Debug("ui", line)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("volume picture step", step) end
    if hero.onStep then pcall(hero.onStep, step) end
end

-- steps from `from` down: 3 emblem, 4 banner or wash, 5 parchment
local function Lower(hero, card, m, vol, from, why)
    if from <= 3 then
        local e = VP.Emblem(card.art)
        if e then
            hero.wash:SetTexture(TL.ART .. "scene-wash.png")
            hero.wash:SetTexCoord(0, 1, 0, 1)
            hero.wash:SetVertexColor(1, 1, 1, 1)
            hero.wash:SetAlpha(1)
            hero.wash:Show()
            hero.emblem:SetTexture(e)
            hero.emblem:SetVertexColor(1, 1, 1, 0.92)
            hero.emblem:Show()
            return Told(hero, "emblem", why)
        end
    end
    if from <= 4 then
        local path, level
        if ns.Art and ns.Art.Moment then
            local ok, p, l = pcall(ns.Art.Moment, VP.BeatOf(card, m), vol)
            if ok then path, level = p, l end
        end
        if level == "biome" and path then
            VP.SetTex(hero.plate, path, "moment banner")
            hero.plate:SetTexCoord(0, 1, 0, 1)
            hero.plate:SetAlpha(0.9)
            hero.plate:Show()
            return Told(hero, "banner", why)
        end
        local mapId = (m and m.where and m.where.mapId) or hero.mapId
        local zone = VP.Zone(mapId) or VP.Zone(hero.mapId)
        if zone and zone.wash then
            hero.wash:SetTexture(VP.ZonePath(zone.wash))
            hero.wash:SetTexCoord(0, 1, 0, 1)
            hero.wash:SetAlpha(0.7)
            hero.wash:Show()
            return Told(hero, "wash", why)
        end
    end
    if VP.Paper(hero.plate) then return Told(hero, "paper", why) end
    return Told(hero, "parchment", why)
end

-- hero.mapId: the map the page shows (a wash when the moment has none)
function VP.Hero(hero, card, m, vol)
    if not hero.plate then VP.MakeHero(hero) end
    Clear(hero)
    hero.cardId = card and card.id
    if not card then return Told(hero, "parchment", "no card") end
    -- 1. the plate
    local beat = VP.BeatOf(card, m)
    local path, level
    if ns.Art and ns.Art.Moment then
        local ok, p, l = pcall(ns.Art.Moment, beat, vol)
        if ok then path, level = p, l end
    end
    if (level == "foe" or level == "moment") and path then
        VP.SetTex(hero.plate, path, "plate " .. level)
        hero.plate:SetTexCoord(0, 1, VP.HERO_V[1], VP.HERO_V[2])
        hero.plate:SetAlpha(1)
        hero.plate:Show()
        return Told(hero, "plate " .. level)
    end
    -- 2. the foe's figure
    local id = ns.Art and ns.Art.Figure and ns.Art.Figure(beat)
    local mdl = hero.model
    if id and mdl and mdl.SetCreature then
        local shown = pcall(mdl.SetCreature, mdl, id)
        if shown then
            pcall(mdl.SetFacing, mdl, 0.45)
            mdl:Show()
            hero.ground:Show()
            hero.wash:SetTexture(TL.ART .. "scene-wash.png")
            hero.wash:SetTexCoord(0, 1, 0, 1)
            hero.wash:SetAlpha(0.55)
            hero.wash:Show()
            Told(hero, "figure", "creature " .. tostring(id))
            -- (a model that did not load gives way to the next step)
            local token = hero.token
            if C_Timer and C_Timer.After then
                C_Timer.After(VP.MODEL_WAIT, function()
                    if hero.token ~= token or not hero:IsVisible() then return end
                    local ready = UI.BossModelReady and UI.BossModelReady(mdl)
                    if ready == false then
                        mdl:Hide()
                        pcall(mdl.ClearModel, mdl)
                        hero.ground:Hide()
                        hero.wash:Hide()
                        Lower(hero, card, m, vol, 3, "creature " .. tostring(id) .. " did not load")
                    else
                        ns.Debug("ui", string.format("volume picture: card %s, figure %s (%s)", tostring(card.id),
                            ready and "loaded" or "cannot say", tostring(id)))
                    end
                end)
            end
            return "figure"
        end
    end
    return Lower(hero, card, m, vol, 3, id and "model would not set" or nil)
end

function VP.ReleaseHero(hero)
    if hero and hero.plate then Clear(hero) end
end

-- ---------------------------------------------------------
-- Small figures (1.4 rulings, the mockup's bug 3): "You, then and now" on
-- the overview and a stranger's likeness beside what they said. The book
-- figures' own code draws them (UI.figures: a likeness in the race and the
-- outfit kept, on your own body), else the race's ink figure, else the
-- raceless shape. p = { race, sex, look, class }. Returns how it was drawn:
-- "standin", "face", "ink" or "shape".
-- ---------------------------------------------------------
function VP.FigureSlot(holder)
    if holder.fig ~= nil then return holder.fig or nil end
    local F = UI.figures
    local ok, s = false, nil
    if F and F.NewSlot then ok, s = pcall(F.NewSlot, holder, nil) end
    if not (ok and s) then holder.fig = false return nil end
    s.cardFrame = true
    s:SetAllPoints(holder)
    s:EnableMouse(false)
    s.shadow:SetAllPoints(s)
    if s.glow then s.glow:Hide() end
    if s.foot then s.foot:Hide() end
    holder.fig = s
    return s
end

function VP.Figure(holder, p)
    local s = VP.FigureSlot(holder)
    if not s then return "none" end
    local F = UI.figures
    pcall(function() if F.ClearSlotModel then F.ClearSlotModel(s) end end)
    s.shadow:Hide()
    local how
    if type(p) == "table" and F.ShowStandIn then
        local ok, kind = pcall(F.ShowStandIn, s, p)
        how = ok and kind or nil
    end
    if how then
        pcall(F.FitModel, s, s:GetWidth(), s:GetHeight())
        return how
    end
    local look = type(p) == "table" and type(p.look) == "table" and p.look or nil
    local race = type(p) == "table" and (p.race or (look and look.race)) or nil
    local sex = type(p) == "table" and (p.sex or (look and look.sex)) or nil
    local tex, unknown = ns.ShadowTexture(race, sex)
    s.shadow:SetTexture(tex)
    if F.InkFigure then F.InkFigure(s.shadow, unknown) end
    s.shadow:Show()
    return unknown and "shape" or "ink"
end

function VP.ReleaseFigure(holder)
    local s = holder and holder.fig
    if not s then return end
    local F = UI.figures
    pcall(function() if F and F.ClearSlotModel then F.ClearSlotModel(s) end end)
    s.shadow:Hide()
end

-- A 3D model is not cut by a scrolling page the way words are: a figure
-- that is not wholly in sight is put out of sight (its model with it) and
-- comes back when it is scrolled into view. Returns true when it shows.
function VP.InView(frame, scroll, target)
    if not (frame and scroll and frame:GetTop() and scroll:GetTop()) then return true end
    local top, bottom = N(frame:GetTop()), N(frame:GetBottom())
    local sTop, sBottom = N(scroll:GetTop()), N(scroll:GetBottom())
    local inside = top <= sTop + 1 and bottom >= sBottom - 1
    local t = target or frame
    if t.SetAlpha then t:SetAlpha(inside and 1 or 0) end
    return inside
end
