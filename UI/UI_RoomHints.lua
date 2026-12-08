local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- WHAT YOU CAN CLICK (0.8.2): everything in the study that opens
-- something catches the light under the mouse, and a thing never used
-- yet catches it by itself now and then, so a new player finds the quill,
-- the bookcase and the rest without a sign on them.
--
-- The light is the painting itself laid over the thing again, added and
-- warmed, under a soft oval (no halo, no outline), plus a faint warm
-- light in the same oval so dark wood lifts too. Numbers: theme `catch`.
--
--   R.Catch(owner, rect, opts)  the light for a thing at `rect` (shares of
--                               the painting); opts.level: its frame level
--                               (default: over the room's objects).
--                               Returns c with c:To(alpha, secs)
--   R.Hintable(name, c, shown)  a thing that may catch the light by itself
--                               until ns.HintDone("room:" .. name)
--   R.Used(name)                the player used it: no more idle light
--   c:Rest(secs)                back to its always-on faint light (1.0.1;
--                               nothing for a light made without opts.rest
--                               or while c.dark)
-- =========================================================
local R = UI.room
local T = UI.ROOM_THEME
local C = T.catch
local base = UI.frame:GetFrameLevel() or 40

R.catches, R.hintables = {}, {}

local function Clamp(v) return math.max(0, math.min(1, v)) end

-- the light's own fade: one OnUpdate per light, only while it moves
local function Step(self, elapsed)
    local c = self.catch
    c.t = c.t + elapsed
    local k = (c.secs > 0) and math.min(1, c.t / c.secs) or 1
    -- (eased: it swells and settles like a candle catching)
    k = k * k * (3 - 2 * k)
    local a = c.from + (c.to - c.from) * k
    c.alpha = a
    self:SetAlpha(a)
    if c.over then
        local rest = c:RestLevel()
        local span = math.max(0.05, (C.hover or 0.72) - rest)
        local ha = math.max(0, math.min(1, (a - rest) / span)) * 0.22
        if ha > 0.002 then c.over:SetAlpha(ha); c.over:Show() else c.over:SetAlpha(0); c.over:Hide() end
    end
    if k >= 1 then
        self:SetScript("OnUpdate", nil)
        if a <= 0.001 then self:Hide() end
        c.atRest = c.rests and c.to > 0 and c.to == c:RestLevel() or nil
        if c.done then local fn = c.done; c.done = nil; pcall(fn) end
    end
end

local Catch = {}
Catch.__index = Catch

-- to: how strong (0 = gone), over secs; done: called when it gets there
function Catch:To(to, secs, done)
    if self.owner and not self.owner:IsShown() then return self:Off() end
    local f = self.frame
    if self.to == (to or 0) and not done and (f:GetScript("OnUpdate") or math.abs((self.alpha or 0) - (to or 0)) <= 0.005) then
        return
    end
    self.atRest = nil
    self.from, self.to, self.t, self.secs, self.done = self.alpha or 0, to or 0, 0, secs or 0, done
    if self.to > 0 then f:Show() end
    f:SetScript("OnUpdate", Step)
    Step(f, 0)
end

-- Syncs a drawn object's additive glow texture when its picture changes
function Catch:SetPicture(file)
    if self.pic and file then self.pic:SetTexture(file) end
end

-- 1.0.1: how strong it rests (0: it has no always-on light, or is dark)
function Catch:RestLevel()
    local A = C.always
    if not (self.rests and A) or self.dark then return 0 end
    if A.skip and self.spotName and A.skip[self.spotName] then return 0 end
    return self.drawn and A.drawn or A.level
end

function Catch:Rest(secs)
    if self.owner and not self.owner:IsShown() then return self:Off() end
    local to = self:RestLevel()
    if to <= 0 and (self.alpha or 0) <= 0.001 then return self:Off() end
    self:To(to, secs or C.fadeOut)
end

function Catch:Off()
    self.done = nil
    self.atRest = nil
    self.alpha = 0
    self.frame:SetScript("OnUpdate", nil)
    self.frame:SetAlpha(0)
    self.frame:Hide()
    if self.over then self.over:SetAlpha(0); self.over:Hide() end
end

-- the day and night halves follow the room's light: added together they
-- make the painting as it is now
local function Mix(c, night)
    if c.day then c.day:SetAlpha(1 - night) end
    if c.night then c.night:SetAlpha(night) end
end
R.OnMix(function(night) for _, c in ipairs(R.catches) do Mix(c, night) end end)

function R.Catch(owner, rect, opts)
    opts = opts or {}
    local soft = opts.soft or C.soft
    local box = {
        Clamp(rect[1] - rect[3] * soft), Clamp(rect[2] - rect[4] * soft),
    }
    box[3] = Clamp(rect[1] + rect[3] * (1 + soft)) - box[1]
    box[4] = Clamp(rect[2] + rect[4] * (1 + soft)) - box[2]
    local f = CreateFrame("Frame", nil, UI.frame)
    local under = opts.picture and owner and owner.GetFrameLevel
    f:SetFrameLevel(under and math.max(1, owner:GetFrameLevel() - 1) or (opts.level or (base + 15)))
    f:EnableMouse(false)
    R.Place(f, box)
    f:SetAlpha(0)
    f:Hide()
    local c = setmetatable({ frame = f, alpha = 0, box = box, owner = owner, rests = opts.rest and true or nil,
        phase = math.random() * 6.28 }, Catch)
    f.catch = c
    if opts.picture then
        -- Cutout objects brighten softly on hover without 4-direction outline rings
        local ov = CreateFrame("Frame", nil, UI.frame)
        ov:SetFrameLevel(opts.level or (base + 15))
        ov:EnableMouse(false)
        ov:SetAllPoints(owner)
        ov:SetAlpha(0)
        ov:Hide()
        local pt = ov:CreateTexture(nil, "ARTWORK", nil, 1)
        pt:SetAllPoints(ov)
        R.Steady(pt)
        pt:SetTexture(opts.picture)
        pt:SetBlendMode("ADD")
        pt:SetVertexColor(C.tint[1], C.tint[2], C.tint[3], 1)
        c.pic = pt
        if opts.tag and opts.tagPic then
            local tt = ov:CreateTexture(nil, "ARTWORK", nil, 2)
            tt:SetPoint("TOPLEFT", opts.tag, "TOPLEFT")
            tt:SetPoint("BOTTOMRIGHT", opts.tag, "BOTTOMRIGHT")
            R.Steady(tt)
            tt:SetTexture(opts.tagPic)
            tt:SetBlendMode("ADD")
            tt:SetVertexColor(C.tint[1], C.tint[2], C.tint[3], 1)
            c.tagPic = tt
        end
        c.over = ov
    end
    local mask
    if not opts.picture and f.CreateMaskTexture then
        local ok = pcall(function()
            mask = f:CreateMaskTexture()
            mask:SetAllPoints(f)
            mask:SetTexture(C.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        end)
        if not ok then mask = nil end
    end
    if mask and not opts.liftOnly then
        for _, when in ipairs({ "day", "night" }) do
            local t = f:CreateTexture(nil, "ARTWORK", nil, when == "day" and 1 or 2)
            t:SetAllPoints(f)
            R.Steady(t)
            t:SetTexture(T.painting[when])
            t:SetTexCoord(box[1], box[1] + box[3], box[2], box[2] + box[4])
            t:SetBlendMode("ADD")
            t:SetVertexColor(C.tint[1], C.tint[2], C.tint[3], 1)
            pcall(t.AddMaskTexture, t, mask)
            c[when] = t
        end
        Mix(c, R.night or 0)
        c.masked = true
    end
    if not opts.picture then
        local lift = f:CreateTexture(nil, "ARTWORK", nil, 3)
        lift:SetAllPoints(f)
        lift:SetTexture(C.mask)
        lift:SetBlendMode("ADD")
        lift:SetVertexColor(C.tint[1], C.tint[2], C.tint[3], c.masked and C.lift or C.lift * 2.5)
        c.lift = lift
    end
    c.drawn = (not c.masked and not opts.picture) or nil
    table.insert(R.catches, c)
    return c
end

-- 1.0.1: the always-on lights breathe slowly together (each in its own
-- phase), only while they rest and only with the book's motion on
do
    local breath = CreateFrame("Frame", nil, UI.frame)
    local acc = 0
    breath:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.05 then return end
        acc = 0
        local A = C.always
        if not A or not ns.Get("bookMotion") then return end
        local now = GetTime and GetTime() or 0
        local w = 6.2832 / math.max(1, A.period or 7)
        for _, c in ipairs(R.catches) do
            if c.owner and not c.owner:IsVisible() then
                c:Off()
            elseif c.atRest then
                local base = c:RestLevel()
                local a = base * (1 - (A.breathe or 0) * 0.5 * (1 + math.sin(now * w + c.phase)))
                c.alpha = a
                c.frame:SetAlpha(a)
            end
        end
    end)
    R.breath = breath
end

-- =========================================================
-- Things you have not used yet catch the light by themselves
-- =========================================================
local function Key(name) return "room:" .. tostring(name) end

-- shown: a function, true while the thing can be clicked
function R.Hintable(name, c, shown)
    if not c then return end
    R.hintables[name] = { catch = c, shown = shown }
end

function R.Used(name)
    if ns.HintWanted and ns.HintWanted(Key(name)) then
        ns.HintDone(Key(name))
        ns.Debug("ui", "room: first use of the " .. tostring(name))
    end
end

-- the mouse is on one of the room's things (it stops the idle light)
function R.Hovered(on)
    R.hovering = on and true or nil
    R.lastHover = GetTime and GetTime() or 0
    if on and R.hinting then
        local h = R.hinting
        R.hinting = nil
        if h.catch.owner ~= on then h.catch:Rest(C.fadeOut) end
    end
end

-- which thing to light next, or nil (also what the tests ask)
function R.NextHint()
    local list = {}
    for name, h in pairs(R.hintables) do
        if ns.HintWanted and ns.HintWanted(Key(name)) and (not h.shown or h.shown()) then
            list[#list + 1] = name
        end
    end
    if #list == 0 then return nil end
    table.sort(list)
    R.hintTurn = ((R.hintTurn or 0) % #list) + 1
    return list[R.hintTurn]
end

-- plays one idle light now (returns the thing's name)
function R.PlayHint(name)
    local h = R.hintables[name or ""]
    if not h then return nil end
    local I = C.idle
    R.hinting = h
    h.catch:To(I.peak, I.up, function()
        if R.hinting == h then
            h.catch:To(h.catch:RestLevel(), I.down, function() if R.hinting == h then R.hinting = nil end end)
        end
    end)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("room hint", name) end
    ns.Debug("ui", "room: the " .. name .. " catches the light (not used yet)")
    return name
end

do
    local tick = CreateFrame("Frame", nil, UI.frame)
    local acc, last, wait = 0, nil, nil
    -- (0.8.1 fix: a wait of its own each time, between every[1] and
    -- every[2] seconds, so the light never falls like a metronome)
    local function NextWait(I)
        local e = I.every
        if type(e) ~= "table" then return tonumber(e) or 25 end
        return e[1] + math.random() * math.max(0, (e[2] or e[1]) - e[1])
    end
    tick:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.5 then return end
        acc = 0
        local now = GetTime and GetTime() or 0
        last = last or now
        if R.hovering or R.hinting or not ns.Get("bookMotion") then return end
        if UI.roomMotion and UI.roomMotion.Resting and UI.roomMotion.Resting() then return end
        if ns.state and ns.state.section ~= "BOOK" then return end
        local I = C.idle
        wait = wait or NextWait(I)
        if now - (R.lastHover or 0) < I.rest or now - last < wait then return end
        last, wait = now, nil
        local name = R.NextHint()
        if name then R.PlayHint(name) end
    end)
    R.hintTick = tick
end
