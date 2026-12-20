local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE SPREAD (1.4 UI overhaul, package 0: the host skeleton).
-- Tabs 2 to 6 of the 1.4 window (My Journey, Adventures, Companions,
-- Bring in a story, Options) and every open adventure are drawn on one
-- open book that fills RetoldFrame edge to edge. The book is a canvas of
-- 1312 x 820 units, scaled by (window width / 1312): at the default
-- 1040 x 650 window the scale is 0.793. The canvas keeps the old tale
-- folio's height (its vertical measures stay as they are) and widens the
-- two pages from 410 to 512 units.
--   UI.spread.UNITS  = { w = 1312, h = 820 }
--   UI.spread.LEFT   = { x = 92,  y = 52, w = 512, h = 709 }   (left page)
--   UI.spread.RIGHT  = { x = 708, y = 52, w = 512, h = 709 }   (right page)
--   UI.spread.GUTTER = 656                                      (the fold)
-- A page file takes its rects from these, never from numbers of its own.
-- The canvas does not clip (wave 2: a clipping frame shifts click areas
-- in scroll frames under it on the modern client); the map drawer has a
-- clipping frame of its own (TL.drawerClip, UI_TaleDesk.lua).
--
-- In this package nothing opens it but the tester command
-- "/retold test spread", which shows the empty book with the two page
-- rects outlined. The self-check notes what the game really drew.
--
-- Wave 1 (package 1A): the spread is a host for the page packages.
--   S.Host(key)   a frame on the canvas a section is made on
--                 (UI.NewSection(key, title, hint, onShow, S.Host(key)))
--   S.Open(key)   shows the book with that host, the room hidden behind it
--   S.Close()     puts the book away and gives the room back
-- An open spread is an inside view (the window's x waits) and Escape
-- closes it first. No section lives on it yet: each page package moves
-- its own.
-- =========================================================
local S = {}
UI.spread = S

S.UNITS = { w = 1312, h = 820 }
S.LEFT = { x = 92, y = 52, w = 512, h = 709 }
S.RIGHT = { x = 708, y = 52, w = 512, h = 709 }
S.GUTTER = 656

local built = false

local function Outline(frame, r, g, b)
    local lines = {}
    for i = 1, 4 do
        local t = frame:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(r, g, b, 0.85)
        lines[i] = t
    end
    lines[1]:SetPoint("TOPLEFT") lines[1]:SetPoint("TOPRIGHT") lines[1]:SetHeight(2)
    lines[2]:SetPoint("BOTTOMLEFT") lines[2]:SetPoint("BOTTOMRIGHT") lines[2]:SetHeight(2)
    lines[3]:SetPoint("TOPLEFT") lines[3]:SetPoint("BOTTOMLEFT") lines[3]:SetWidth(2)
    lines[4]:SetPoint("TOPRIGHT") lines[4]:SetPoint("BOTTOMRIGHT") lines[4]:SetWidth(2)
    return lines
end

local function Page(canvas, rect, name)
    local p = CreateFrame("Frame", nil, canvas)
    p:SetSize(rect.w, rect.h)
    p:SetPoint("TOPLEFT", canvas, "TOPLEFT", rect.x, -rect.y)
    p.rect = rect
    p.pageName = name
    -- the test outline and its label (shown only by the tester command)
    p.outline = Outline(p, 0.55, 0.22, 0.12)
    local fs = UI.BookText(p, "OVERLAY", "label", 12)
    fs:SetPoint("TOP", p, "TOP", 0, -10)
    fs:SetTextColor(0.35, 0.18, 0.1)
    fs:SetText(string.format("%s page %dx%d at x %d", name, rect.w, rect.h, rect.x))
    p.label = fs
    return p
end

local function SetOutlines(on)
    for _, p in ipairs({ S.left, S.right }) do
        for _, t in ipairs(p.outline) do t:SetShown(on) end
        p.label:SetShown(on)
    end
    if S.gutterLine then S.gutterLine:SetShown(on) end
end

function S.Build()
    if built then return S.frame end
    local host = UI.frame
    if not host then return nil end
    built = true
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(host)
    pcall(f.SetFrameLevel, f, (host.GetFrameLevel and host:GetFrameLevel() or 0) + 60)
    f:EnableMouse(true)
    f:Hide()
    S.frame = f
    ns.WatchFrame(f, "spread")

    local c = CreateFrame("Frame", nil, f)
    c:SetSize(S.UNITS.w, S.UNITS.h)
    c:SetPoint("CENTER", f, "CENTER", 0, 0)
    -- (wave 2, the engine addendum: the canvas never clips. On the modern
    -- client a clipping frame can shift the click areas of buttons inside a
    -- scroll frame under it, so the one clipping frame of the book is the
    -- map drawer's own, TL.drawerClip in UI_TaleDesk.lua)
    S.clips = false
    S.canvas = c

    local bg = c:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(c)
    S.bg = bg

    S.left = Page(c, S.LEFT, "left")
    S.right = Page(c, S.RIGHT, "right")
    local g = c:CreateTexture(nil, "OVERLAY")
    g:SetColorTexture(0.55, 0.22, 0.12, 0.5)
    g:SetSize(1, S.LEFT.h)
    g:SetPoint("TOP", c, "TOPLEFT", S.GUTTER, -S.LEFT.y)
    S.gutterLine = g

    -- (Pass 1e, 19 Dec: no game close button on any spread. The window's
    -- own brass close shows on every place and open book and closes
    -- Retold; Escape keeps the step back, S.Back. S.close stays nil.)
    S.closeTemplate = "none"

    f:SetScript("OnSizeChanged", function() S.Layout() end)
    SetOutlines(false)
    return f
end

-- The canvas's scale follows the window's width (the window keeps 1.6 to 1)
function S.Layout()
    if not (S.frame and S.canvas) then return end
    local w = S.frame:GetWidth() or 0
    if w <= 0 then return end
    local scale = w / S.UNITS.w
    pcall(S.canvas.SetScale, S.canvas, scale)
    S.scale = scale
end

-- What the game really drew, once per show (half a second later, after layout)
local function Rect(fr)
    if not (fr and fr.GetLeft) then return "none" end
    local ok, l, t, w, h, es = pcall(function()
        return fr:GetLeft(), fr:GetTop(), fr:GetWidth(), fr:GetHeight(), fr:GetEffectiveScale()
    end)
    if not ok or not (l and t and w and h and es) then return "unread" end
    return string.format("%d,%d %dx%d px", math.floor(l * es + 0.5), math.floor(t * es + 0.5),
        math.floor(w * es + 0.5), math.floor(h * es + 0.5))
end

function S.LogLooks(why)
    if not S.frame then return end
    local W, H = S.frame:GetWidth() or 0, S.frame:GetHeight() or 0
    local line = string.format("spread %s: window %dx%d, scale %.3f, canvas %s, left %s, right %s, clip %s, art %s, close %s",
        tostring(why), math.floor(W + 0.5), math.floor(H + 0.5), S.scale or 0, Rect(S.canvas), Rect(S.left),
        Rect(S.right), tostring(S.clips), tostring(S.artLevel), tostring(S.closeTemplate))
    if ns.Debug then ns.Debug("ui", line) end
    if ns.SelfCheckNote then ns.SelfCheckNote("spread", line) end
    if ns.SelfCheckNote then ns.SelfCheckNote("spread clips", S.clips and "yes" or "no") end
    -- the screen, to read the page rects against
    if UIParent and UIParent.GetWidth then
        local es = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
        if ns.SelfCheckNote then
            ns.SelfCheckNote("spread screen", string.format("%dx%d px", math.floor((UIParent:GetWidth() or 0) * es + 0.5),
                math.floor((UIParent:GetHeight() or 0) * es + 0.5)))
        end
    end
end

-- Shows the book for a tab key (in this package only "test", from the tester
-- command). opts.outline draws the two page rects and their labels.
function S.Show(key, opts)
    if not S.Build() then return false end
    S.current = key
    for _, h in pairs(S.hosts or {}) do h:Hide() end
    local _, level = ns.Art.Place(S.bg, "ui", "book-spread")
    S.artLevel = level
    SetOutlines(opts and opts.outline and true or false)
    -- the study opens first (the book lies over it), as any other way in does
    if UI.frame and not UI.frame:IsShown() and Retold_Open then pcall(Retold_Open, "", "BOOK") end
    if UI.frame and not UI.frame:IsShown() then UI.frame:Show() end
    S.frame:Show()
    S.Layout()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() if S.frame:IsShown() then S.LogLooks(key) end end)
    else
        S.LogLooks(key)
    end
    return true
end


function S.IsShown()
    return S.frame ~= nil and S.frame:IsShown()
end

-- =========================================================
-- The host for the page packages (wave 1, package 1A)
-- =========================================================
S.hosts = {}

-- A frame on the canvas, the size of the whole book, made once per key
function S.Host(key)
    if key == nil then return nil end
    if S.hosts[key] then return S.hosts[key] end
    if not S.Build() then return nil end
    local h = CreateFrame("Frame", nil, S.canvas)
    h:SetAllPoints(S.canvas)
    pcall(h.SetFrameLevel, h, (S.canvas.GetFrameLevel and S.canvas:GetFrameLevel() or 0) + 2)
    h:Hide()
    h.hostKey = key
    S.hosts[key] = h
    ns.WatchFrame(h, "spread host " .. tostring(key))
    return h
end

-- (wave 2, package 2A) A frame on the unscaled layer of the book, above
-- the canvas: for what keeps its own size and must not be scaled twice
-- (the chapter book of "Full Book", its pages and 3D figures). S.Open
-- shows it as it shows a canvas host.
function S.HostFlat(key)
    if key == nil then return nil end
    if S.hosts[key] then return S.hosts[key] end
    if not S.Build() then return nil end
    local h = CreateFrame("Frame", nil, S.frame)
    h:SetAllPoints(S.frame)
    pcall(h.SetFrameLevel, h, (S.canvas.GetFrameLevel and S.canvas:GetFrameLevel() or 0) + 50)
    h:Hide()
    h.hostKey = key
    h.flat = true
    S.hosts[key] = h
    ns.WatchFrame(h, "spread host " .. tostring(key))
    return h
end

-- Shows the book with the host of `key` and hides the room behind it.
-- Returns false when the book cannot be made (no window yet).
function S.Open(key)
    if key == nil or not S.Build() then return false end
    local host = S.hosts[key] or S.Host(key)
    for k, h in pairs(S.hosts) do
        if k ~= key then h:Hide() end
    end
    S.current = key
    S.openKey = key
    local _, level = ns.Art.Place(S.bg, "ui", "book-spread")
    S.artLevel = level
    SetOutlines(false)
    if UI.frame and not UI.frame:IsShown() then UI.frame:Show() end
    S.frame:Show()
    host:Show()
    S.Layout()
    if ns.Debug then ns.Debug("ui", "spread open: " .. tostring(key) .. ", art " .. tostring(level)) end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("spread open", tostring(key)) end
    if UI.SyncCloseButton then UI.SyncCloseButton() end
    S.SeeClose(key)
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() if S.openKey == key and S.frame:IsShown() then S.LogLooks(key) end end)
    end
    return true
end

-- Puts the book away (whatever opened it) and gives the room back
function S.Close()
    local was = S.openKey or S.current
    for _, h in pairs(S.hosts) do h:Hide() end
    if S.frame then S.frame:Hide() end
    S.current, S.openKey = nil, nil
    if was ~= nil and ns.Debug then ns.Debug("ui", "spread closed: " .. tostring(was)) end
    if UI.SyncCloseButton then UI.SyncCloseButton() end
end

-- the tester's Hide is the same step
S.Hide = S.Close

-- (wave 2) One step back, as Escape takes it: what is open on the book
-- (S.OnBack(fn), fn() true when it took the step; the last added is
-- asked first), else the book is put away
S.backSteps = {}
function S.OnBack(fn) table.insert(S.backSteps, 1, fn) end
function S.Back()
    for _, fn in ipairs(S.backSteps) do
        local ok, done = pcall(fn)
        if ok and done then return true end
    end
    S.Close()
    return true
end

-- (Pass 1e) proof: "spread close": any game close button on the book
-- (a button whose picture is the game's close art), and whether the
-- window's brass close shows, per place opened this session
S.closeSeen = {}
local function GameX(root, depth)
    if not (root and root.GetChildren) or depth > 6 then return 0 end
    local n = 0
    for _, c in ipairs({ root:GetChildren() }) do
        local okT, kind = pcall(c.GetObjectType, c)
        if okT and kind == "Button" and c:IsShown() and c.GetNormalTexture then
            local okN, t = pcall(c.GetNormalTexture, c)
            local pic = ""
            if okN and t then
                local okA, a = pcall(function() return t.GetAtlas and t:GetAtlas() end)
                local okF, f = pcall(function() return t.GetTexture and t:GetTexture() end)
                pic = tostring(okA and a or "") .. tostring(okF and f or "")
            end
            if pic:lower():find("close", 1, true) then n = n + 1 end
        end
        n = n + GameX(c, depth + 1)
    end
    return n
end
function S.SeeClose(key)
    if not key then return end
    local x = UI.closeBtn
    S.closeSeen[key] = { gameX = GameX(S.frame, 0), brass = x and x:IsShown() and true or false }
    local places, xs, parts = 0, 0, {}
    for k, v in pairs(S.closeSeen) do
        places = places + 1
        xs = xs + v.gameX
        parts[#parts + 1] = k .. " " .. (v.brass and "yes" or "NO")
    end
    table.sort(parts)
    local line = string.format("game x: %s on %d places; brass shown: %s", xs == 0 and "none" or (xs .. " FOUND"), places,
        table.concat(parts, ", "))
    if ns.SelfCheckNote then ns.SelfCheckNote("spread close", line) end
    if ns.Debug then ns.Debug("ui", "spread close: " .. line) end
end

-- A host's key while the book is open on it, else nil
function S.OpenKey()
    if S.IsShown() then return S.openKey end
    return nil
end

-- the open book stands in front of the study (the window's x waits), and
-- Escape closes it before anything behind it
UI.AddInsideView(function() return S.IsShown() end)
UI.OnEscape(function()
    if not S.IsShown() then return false end
    S.Close()
    return true
end)
