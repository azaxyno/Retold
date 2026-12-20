local ADDON_NAME, ns = ...

-- =========================================================
-- Book effects (1.4, Solo Living Volumes, package F). Small, quiet
-- motions for the volume pages: a wax seal that comes down, an ink stamp
-- for ledger marks, a staggered fade-in for a page that changes, a slow
-- ember glow on an open grudge and a few of the game's own sounds.
--
--   ns.FX.WaxSeal(parent, style, onDone [, opts])   styles: revenge, bound, achievement
--   ns.FX.InkStamp(parent, style [, opts])
--   ns.FX.InkReveal(regions, stagger)
--   ns.FX.Ember(frame, on)
--   ns.FX.Sound(key)  keys: page_turn, wax_stamp, quill_mark, revenge_chime, volume_open
--
-- Everything is behind the switch volumeFX: off means the end state at
-- once, no motion and no sound. Nothing runs while its frame is hidden
-- and no OnUpdate is used (animation groups only), so there is nothing
-- left running. None of it touches a protected frame: safe in combat.
-- Pictures come from ns.Art.Seal / ns.Art.Stamp when they exist and
-- answer with a file; otherwise a plain ring, never a missing square.
-- Each effect writes one debug line of what it really showed.
-- =========================================================
local FX = {}
ns.FX = FX

local RING = "Interface\\Minimap\\UI-Minimap-Background"
local EMBER_TEX = "Interface\\AddOns\\Retold\\Media\\FX\\glow.png"

local stats = { seals = 0, stamps = 0, reveals = 0, embers = 0, sounds = 0, silent = 0 }
function FX.Stats() return stats end

function FX.On()
    local v = ns.Get and ns.Get("volumeFX")
    return v ~= false
end

local function Dbg(msg)
    if ns.Debug then ns.Debug("fx", msg) end
end

-- ---------------------------------------------------------
-- Sound: the game's own sounds only, the first name that exists
-- ---------------------------------------------------------
local SOUNDS = {
    page_turn     = { "IG_ABILITY_PAGE_TURN", "IG_CHARACTER_INFO_TAB" },
    wax_stamp     = { "IG_BACKPACK_CLOSE", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
    quill_mark    = { "IG_ABILITY_ICON_DROP", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
    revenge_chime = { "IG_QUEST_LIST_COMPLETE", "MAP_PING" },
    volume_open   = { "IG_CHARACTER_INFO_OPEN", "IG_SPELLBOOK_OPEN" },
}
FX.SOUND_KEYS = {}
for k in pairs(SOUNDS) do FX.SOUND_KEYS[#FX.SOUND_KEYS + 1] = k end
table.sort(FX.SOUND_KEYS)

local lastSound = {}
function FX.Sound(key)
    if not FX.On() then stats.silent = stats.silent + 1 return false end
    local names = SOUNDS[key]
    if not names or not PlaySound or not SOUNDKIT then return false end
    local now = GetTime and GetTime() or 0
    if lastSound[key] and now - lastSound[key] < 0.15 then return false end
    for _, n in ipairs(names) do
        local id = SOUNDKIT[n]
        if id then
            local ok = pcall(PlaySound, id)
            if ok then
                lastSound[key] = now
                stats.sounds = stats.sounds + 1
                -- (which of the game's sounds answered: only the ear in the game can judge it)
                if ns.SelfCheckSeen then ns.SelfCheckSeen("fx sound", key .. " = " .. n) end
                return true
            end
        end
    end
    return false
end

-- ---------------------------------------------------------
-- Small animation helpers (all guarded: a missing API means no motion)
-- ---------------------------------------------------------
local function NewGroup(frame, name)
    if not frame or not frame.CreateAnimationGroup then return nil end
    local ok, g = pcall(frame.CreateAnimationGroup, frame)
    if not ok or not g then return nil end
    if ns.WatchAnim then ns.WatchAnim(g, name) end
    return g
end

local function AddAlpha(g, from, to, dur, order, delay)
    local ok, a = pcall(g.CreateAnimation, g, "Alpha")
    if not ok or not a then return nil end
    pcall(function()
        a:SetFromAlpha(from)
        a:SetToAlpha(to)
        a:SetDuration(dur)
        a:SetOrder(order or 1)
        if delay and delay > 0 then a:SetStartDelay(delay) end
    end)
    return a
end

local function AddScale(g, from, to, dur, order)
    local ok, a = pcall(g.CreateAnimation, g, "Scale")
    if not ok or not a then return nil end
    pcall(function()
        if a.SetScaleFrom then
            a:SetScaleFrom(from, from)
            a:SetScaleTo(to, to)
        elseif a.SetScale then
            a:SetScale(to / from, to / from)
        end
        a:SetDuration(dur)
        a:SetOrder(order or 1)
    end)
    return a
end

local function AddMove(g, dx, dy, dur, order)
    local ok, a = pcall(g.CreateAnimation, g, "Translation")
    if not ok or not a then return nil end
    pcall(function()
        if a.SetOffset then a:SetOffset(dx, dy) end
        a:SetDuration(dur)
        a:SetOrder(order or 1)
    end)
    return a
end

-- The picture for a mark: the art registry's file when it gave one, else a ring
local STYLE_TINT = {
    revenge     = { 0.50, 0.10, 0.08 },
    bound       = { 0.58, 0.16, 0.12 },
    achievement = { 0.62, 0.46, 0.14 },
}
local INK_TINT = { 0.12, 0.09, 0.07 }

local function MarkTexture(kind, style)
    local art = ns.Art
    local fn = art and art[kind]
    if type(fn) == "function" then
        local ok, path, level = pcall(fn, style)
        if ok and type(path) == "string" and path ~= "" then
            return path, tostring(level or "art"), false
        end
    end
    return RING, "ring", true
end

local function SizeText(f)
    local w, h = 0, 0
    if f and f.GetWidth then
        local ok, a, b = pcall(function() return f:GetWidth(), f:GetHeight() end)
        if ok then w, h = a or 0, b or 0 end
    end
    return string.format("%dx%d", math.floor(w + 0.5), math.floor(h + 0.5))
end

local function Shown(f)
    if not f or not f.IsShown then return false end
    local ok, v = pcall(f.IsShown, f)
    return ok and v and true or false
end

-- One mark frame per parent and kind, kept and reused
local function MarkFrame(parent, kind, size)
    parent.rpcFX = parent.rpcFX or {}
    local m = parent.rpcFX[kind]
    if m then return m end
    if not CreateFrame then return nil end
    local ok, f = pcall(CreateFrame, "Frame", nil, parent)
    if not ok or not f then return nil end
    pcall(function()
        f:SetSize(size, size)
        f:SetPoint("CENTER", parent, "CENTER", 0, 0)
        if f.SetFrameLevel and parent.GetFrameLevel then f:SetFrameLevel(parent:GetFrameLevel() + 8) end
        f:EnableMouse(false)
    end)
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints(f)
    m = { frame = f, tex = t }
    parent.rpcFX[kind] = m
    if ns.WatchFrame then ns.WatchFrame(f, "volume " .. kind .. " mark") end
    f:Hide()
    return m
end

local function Place(m, opts)
    if not opts then return end
    pcall(function()
        if opts.size then m.frame:SetSize(opts.size, opts.size) end
        if opts.point then
            m.frame:ClearAllPoints()
            m.frame:SetPoint(opts.point, opts.relTo or m.frame:GetParent(), opts.relPoint or opts.point, opts.x or 0, opts.y or 0)
        end
    end)
end

local function Skin(m, kind, style)
    local path, level, ring = MarkTexture(kind == "seal" and "Seal" or "Stamp", style)
    pcall(function()
        if ns.Art and ns.Art.SetTex then ns.Art.SetTex(m.tex, path, kind) else m.tex:SetTexture(path) end
        if ring then
            local c = (kind == "seal") and (STYLE_TINT[style] or STYLE_TINT.bound) or INK_TINT
            m.tex:SetVertexColor(c[1], c[2], c[3], kind == "seal" and 1 or 0.85)
        else
            m.tex:SetVertexColor(1, 1, 1, 1)
        end
    end)
    return path, level
end

-- ---------------------------------------------------------
-- Wax seal: large, a touch small, rest; the page settles two pixels
-- ---------------------------------------------------------
local function Settle(parent)
    if parent.rpcFXSettle == nil then
        local g = NewGroup(parent, "page settles under the seal")
        if g then
            AddMove(g, 0, -2, 0.07, 1)
            AddMove(g, 0, 2, 0.09, 2)
        end
        parent.rpcFXSettle = g or false
    end
    local g = parent.rpcFXSettle
    if g and Shown(parent) then pcall(g.Play, g) end
end

function FX.WaxSeal(parent, style, onDone, opts)
    if not parent then if onDone then pcall(onDone) end return nil end
    style = STYLE_TINT[style] and style or "bound"
    local m = MarkFrame(parent, "seal", 64)
    if not m then if onDone then pcall(onDone) end return nil end
    Place(m, opts)
    local path, level = Skin(m, "seal", style)
    local f = m.frame
    stats.seals = stats.seals + 1

    local function Done(how)
        pcall(function() f:SetAlpha(1) end)
        Dbg(string.format("wax seal %s (%s): %s, %s, texture %s (%s), shown %s", style, how,
            SizeText(f), SizeText(parent), tostring(path), level, tostring(Shown(f))))
        if onDone then pcall(onDone) end
    end

    pcall(function() f:Show() f:SetAlpha(1) end)
    if m.ag then pcall(m.ag.Stop, m.ag) end
    -- (opts.still: a seal that came down before rests where it lies)
    if not FX.On() or not Shown(parent) or (opts and opts.still) then
        Done((opts and opts.still) and "came down before, at rest" or (FX.On() and "parent hidden, at rest" or "effects off, at rest"))
        return f
    end

    if m.ag == nil then
        local g = NewGroup(f, "wax seal comes down")
        if g then
            AddAlpha(g, 0, 1, 0.12, 1)
            AddScale(g, 1.7, 0.9, 0.14, 1)
            AddScale(g, 0.9, 1.0, 0.10, 2)
            pcall(g.SetScript, g, "OnFinished", function() if m.done then m.done("played") end end)
        end
        m.ag = g or false
    end
    if not m.ag then
        Done("no animation api, at rest")
        return f
    end
    m.done = Done
    pcall(function() f:SetAlpha(0) end)
    FX.Sound("wax_stamp")
    Settle(parent)
    pcall(m.ag.Play, m.ag)
    return f
end

-- ---------------------------------------------------------
-- Ink stamp: quick, flat, no bounce
-- ---------------------------------------------------------
function FX.InkStamp(parent, style, opts)
    if not parent then return nil end
    local m = MarkFrame(parent, "stamp", 40)
    if not m then return nil end
    Place(m, opts)
    local path, level = Skin(m, "stamp", style or "ink")
    local f = m.frame
    stats.stamps = stats.stamps + 1
    pcall(function() f:Show() f:SetAlpha(1) end)
    if m.ag then pcall(m.ag.Stop, m.ag) end
    local played = false
    if FX.On() and Shown(parent) then
        if m.ag == nil then
            local g = NewGroup(f, "ink stamp lands")
            if g then
                AddAlpha(g, 0, 1, 0.08, 1)
                AddScale(g, 1.08, 1.0, 0.08, 1)
                pcall(g.SetScript, g, "OnFinished", function() pcall(f.SetAlpha, f, 1) end)
            end
            m.ag = g or false
        end
        if m.ag then
            pcall(function() f:SetAlpha(0) end)
            FX.Sound("quill_mark")
            played = pcall(m.ag.Play, m.ag)
        end
    end
    Dbg(string.format("ink stamp %s: %s, texture %s (%s), %s", tostring(style), SizeText(f),
        tostring(path), level, played and "played" or "at rest"))
    return f
end

-- ---------------------------------------------------------
-- Ink reveal: a short staggered fade-in for a page that changes
-- ---------------------------------------------------------
local MAX_TOTAL = 0.6

function FX.InkReveal(regions, stagger)
    if type(regions) ~= "table" then return 0 end
    stagger = tonumber(stagger) or 0.04
    local list = {}
    for _, r in ipairs(regions) do if r and r.SetAlpha then list[#list + 1] = r end end
    local n = #list
    stats.reveals = stats.reveals + 1
    local played = 0
    local on = FX.On()
    if n > 1 and stagger * (n - 1) > MAX_TOTAL then stagger = MAX_TOTAL / (n - 1) end
    for i, r in ipairs(list) do
        local go = on and Shown(r)
        if r.rpcFXReveal and r.rpcFXReveal.Stop then pcall(r.rpcFXReveal.Stop, r.rpcFXReveal) end
        pcall(r.SetAlpha, r, 1)
        if go then
            if r.rpcFXReveal == nil then
                local g = NewGroup(r, "page ink fades in")
                if g then
                    local a = AddAlpha(g, 0, 1, 0.18, 1)
                    pcall(g.SetScript, g, "OnFinished", function() pcall(r.SetAlpha, r, 1) end)
                    r.rpcFXRevealA = a
                end
                r.rpcFXReveal = g or false
            end
            local g = r.rpcFXReveal
            if g then
                pcall(function() if r.rpcFXRevealA then r.rpcFXRevealA:SetStartDelay((i - 1) * stagger) end end)
                pcall(r.SetAlpha, r, 0)
                if pcall(g.Play, g) then played = played + 1 end
            end
        end
    end
    Dbg(string.format("ink reveal: %d regions, %d faded in, stagger %.3f, effects %s", n, played, stagger, on and "on" or "off"))
    return played
end

-- ---------------------------------------------------------
-- Ember: a slow glow on an open grudge; stops the moment it is hidden or off
-- ---------------------------------------------------------
local function EmberStop(e)
    if e.ag then pcall(e.ag.Stop, e.ag) end
    pcall(function() e.tex:SetAlpha(0) e.tex:Hide() end)
    e.running = false
end

local function EmberStart(frame, e)
    if e.running then return end
    if not FX.On() or not Shown(frame) then return end
    if e.ag == nil then
        local g = NewGroup(e.tex, "ember glow")
        if g then
            pcall(function() g:SetLooping("BOUNCE") end)
            AddAlpha(g, 0.25, 0.85, 1.6, 1)
        end
        e.ag = g or false
    end
    if not e.ag then return end
    pcall(function() e.tex:Show() e.tex:SetAlpha(0.25) end)
    e.running = pcall(e.ag.Play, e.ag)
end

function FX.Ember(frame, on)
    if not frame or not frame.CreateTexture then return false end
    local e = frame.rpcEmber
    if not e then
        if not on then return false end
        local t = frame:CreateTexture(nil, "BACKGROUND")
        pcall(function()
            t:SetAllPoints(frame)
            -- (a soft round glow, never a flat box: the frame is sized to its row).
            -- The drawn oxblood-and-amber glow keeps its own colours; the
            -- plain room glow is tinted ember.
            local drawn = ns.Art and ns.Art.EmberGlow and ns.Art.EmberGlow()
            if drawn then
                ns.Art.SetTex(t, drawn, "ember")
                t:SetVertexColor(1, 1, 1, 1)
            else
                t:SetTexture(EMBER_TEX)
                t:SetVertexColor(0.85, 0.36, 0.10, 1)
            end
            t:SetAlpha(0)
            t:Hide()
        end)
        e = { tex = t, wanted = false, running = false }
        frame.rpcEmber = e
        stats.embers = stats.embers + 1
        if frame.HookScript then
            pcall(frame.HookScript, frame, "OnHide", function() EmberStop(e) end)
            pcall(frame.HookScript, frame, "OnShow", function() if e.wanted then EmberStart(frame, e) end end)
        end
    end
    e.wanted = on and true or false
    if e.wanted then
        EmberStart(frame, e)
    else
        EmberStop(e)
    end
    Dbg(string.format("ember %s: %s, frame %s, glow %s", e.wanted and "on" or "off",
        SizeText(frame), Shown(frame) and "shown" or "hidden", e.running and "glowing" or "still"))
    return e.running
end
