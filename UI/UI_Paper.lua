local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Retold 0.8.1 part 5: THE PAPER LOOK. Every window, menu, panel
-- and button of the addon is drawn here, by UI.Skin(frame, kind): cream
-- paper under dark ink, brass buttons, ink lines to write on, ink tick
-- boxes and brass scroll grips. The look is one table, UI.PAPER: no other
-- file names a paper colour.
--
-- Ink: the windows were written for dark glass, with light text. A window
-- of paper (a "root": a top-level kind below) is inked when it shows: each
-- FontString's colour and the |cff colour codes in its text are turned to a
-- dark ink of the same hue (UI.InkColor), and later SetText calls are inked
-- as they come. Edit boxes keep their text as it is (what you copy or save
-- is what was written) and only get the ink colour, except a box marked
-- rpcInkText that only shows text to read. A frame with rpcNoInk = true
-- (a 3D scene, the room) is left as it is, with everything inside it.
-- The pictures are made by Dev/book/make_paper_art.py.
-- =========================================================
local ART = "Interface\\AddOns\\Retold\\Media\\Paper\\"

UI.PAPER = {
    paper = UI.ART .. "paper.png",            -- the book's cream paper
    -- the inks: body text, quiet text, headings, and a light wash that
    -- groups a part of a window (r, g, b, a)
    -- (0.8.1 fix part 5: every ink darker, so a window reads at a glance)
    ink = { 0.12, 0.07, 0.03 }, muted = { 0.30, 0.21, 0.12 }, head = { 0.34, 0.08, 0.03 },
    -- 0.8.3: the red ink of a heading on paper, as the Journal writes it
    -- ("Who was there"): every page's headings are written in it
    headHex = "8a2a1a",
    -- a colour this light or lighter (0..1) is turned into ink
    inkAbove = 0.42,
    -- a light colour becomes ink of the same hue at this brightness; golds
    -- turn toward brown, so a heading reads as old gilt ink
    inkValue = 0.34, goldValue = 0.33, goldHue = 30,
    -- 0.8.1 fix part 5: the smallest text in these windows (pt): a smaller
    -- one is raised to it when the window is inked (a leaf: Options,
    -- Companions, the Journal, Copy)
    minText = { leaf = 11 },
    -- each kind: paper (its tone r, g, b, a: a window of its own) or wash (a
    -- tint over the paper it lies on: a part of a window), and its edge
    kinds = {
        window   = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.36, 0.23, 0.10, 0.90 } },
        prompt   = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.36, 0.23, 0.10, 0.90 } },
        menu     = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.36, 0.23, 0.10, 0.90 } },
        picker   = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.36, 0.23, 0.10, 0.90 } },
        tome     = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.36, 0.23, 0.10, 0.90 } },
        toast    = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.30, 0.48, 0.22, 0.90 } },
        notice   = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.36, 0.23, 0.10, 0.90 } },
        -- (1.4.0) a leaf and a sheet are the window's own parchment and
        -- leather edge: no second paper tone left on the dialogs, the drawers
        -- and the pages that kept the older one
        leaf     = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.36, 0.23, 0.10, 0.90 } },
        sheet    = { paper = { 1.00, 0.97, 0.90, 1 }, edge = { 0.36, 0.23, 0.10, 0.90 } },
        box      = { wash = { 0.45, 0.31, 0.16, 0.07 }, edge = { 0.36, 0.23, 0.10, 0.40 } },
        field    = { wash = { 0.45, 0.31, 0.16, 0.06 }, edge = { 0.36, 0.23, 0.10, 0.35 } },
        panel    = { wash = { 0.45, 0.31, 0.16, 0.06 }, edge = { 0.36, 0.23, 0.10, 0.30 } },
        bar      = { wash = { 0.45, 0.31, 0.16, 0.08 }, edge = { 0.36, 0.23, 0.10, 0.35 } },
        card     = { wash = { 0.45, 0.31, 0.16, 0.05 }, edge = { 0.36, 0.23, 0.10, 0.28 } },
        ["card.hover"]    = { wash = { 0.55, 0.38, 0.16, 0.12 }, edge = { 0.40, 0.25, 0.08, 0.55 } },
        ["card.selected"] = { wash = { 0.55, 0.36, 0.12, 0.18 }, edge = { 0.46, 0.26, 0.06, 0.85 } },
        iconFrame = { wash = { 0.20, 0.13, 0.06, 0.85 }, edge = { 0.62, 0.46, 0.18, 0.95 } },
    },
    -- these stay dark glass: the main window under the painted room, and
    -- the stage under a 3D scene (r, g, b, a of the glass, then the edge)
    dark = {
        copy  = { 0.03, 0.02, 0.02, 1.00, 0.78, 0.62, 0.28, 0.70 },
        stage = { 0.10, 0.09, 0.08, 1.00, 0.70, 0.55, 0.25, 0.70 },
    },
    -- the brass button: its picture in three parts (cap: the share of the
    -- picture each end takes), the ink of its label by style, the plate's
    -- tone by style, the hover light and the 1-pixel press
    button = {
        -- (0.8.1 fix part 5: a lighter brass face, made by
        -- Dev/book/make_window_art.py, under darker labels at labelSize pt)
        tex = ART .. "button.png", cap = 0.125, labelSize = 11,
        ink = {
            plain = { 0.18, 0.09, 0.02 }, gold = { 0.18, 0.09, 0.02 }, tool = { 0.08, 0.14, 0.28 },
            good = { 0.06, 0.24, 0.04 }, danger = { 0.44, 0.05, 0.03 }, locked = { 0.36, 0.07, 0.01 },
            off = { 0.32, 0.27, 0.21 }, rail = { 0.14, 0.08, 0.03 }, line = { 0.14, 0.08, 0.03 },
        },
        tone = {
            plain = { 1, 1, 1, 1 }, locked = { 1, 0.92, 0.70, 1 }, off = { 0.70, 0.66, 0.60, 0.65 },
            danger = { 1, 0.90, 0.84, 1 },
        },
        glow = { 1.0, 0.86, 0.50, 0.30 },
        lineGlow = { 0.55, 0.36, 0.12, 0.14 },  -- a "line" button (a menu's line) on hover
        -- 0.8.3: every button on paper is written like the Journal's: words
        -- in ink with a thin ink line under them, no brass plate ("plate"
        -- brings the plates back). Only a button on dark glass (a 3D
        -- scene's stage, the copy window) keeps its plate. The link's ink
        -- by style, and its line (r, g, b, a)
        look = "link",
        linkInk = {
            plain = { 0.14, 0.08, 0.03 }, gold = { 0.14, 0.08, 0.03 }, tool = { 0.14, 0.08, 0.03 },
            good = { 0.14, 0.08, 0.03 }, danger = { 0.54, 0.16, 0.10 }, locked = { 0.54, 0.16, 0.10 },
            off = { 0.40, 0.33, 0.25 },
        },
        under = { 0.30, 0.16, 0.05, 0.55 }, underLocked = { 0.55, 0.14, 0.10, 0.90 },
    },
    -- the RP button over the game world (dark glass, as before)
    glassButton = { 0.18, 0.15, 0.09, 0.94, 0.82, 0.65, 0.30, 0.85 },
    tickbox = ART .. "tickbox.png", tick = ART .. "tick.png", tickInk = { 0.16, 0.10, 0.05 },
    thumb = ART .. "thumb.png",
    -- the ink line a field is written on (r, g, b, a) and its height
    line = { 0.30, 0.19, 0.08, 0.60 }, lineH = 1,
    -- the Journal: the open ledger, and the part of each page it writes on
    -- (shares of the picture: left, top, right, bottom)
    journal = {
        tex = ART .. "journal.png", aspect = 1600 / 976,
        pages = { { 0.090, 0.050, 0.478, 0.945 }, { 0.525, 0.050, 0.912, 0.945 } },
    },
}
local P = UI.PAPER

-- The type of a box you write or copy in (0.8.3): the Journal's own (it was
-- the chat's plainer type), small in a compact box
function UI.BoxFont(eb, small)
    if not (eb and eb.SetFontObject) then return end
    local obj = (small and GameFontHighlightSmall) or GameFontHighlight or ChatFontNormal
    if obj then pcall(eb.SetFontObject, eb, obj) end
end

-- A heading on paper, in the Journal's red ink (0.8.3)
function UI.HeadText(text) return "|cff" .. P.headHex .. tostring(text or "") .. "|r" end

-- =========================================================
-- Ink colours
-- =========================================================
local function Lum(r, g, b) return 0.299 * r + 0.587 * g + 0.114 * b end

local function HSV(r, g, b)
    local mx, mn = math.max(r, g, b), math.min(r, g, b)
    local d = mx - mn
    local h = 0
    if d > 0 then
        if mx == r then h = ((g - b) / d) % 6
        elseif mx == g then h = (b - r) / d + 2
        else h = (r - g) / d + 4 end
        h = h * 60
    end
    return h, (mx > 0) and d / mx or 0, mx
end

local function RGB(h, s, v)
    local c = v * s
    local x = c * (1 - math.abs((h / 60) % 2 - 1))
    local m = v - c
    local r, g, b
    if h < 60 then r, g, b = c, x, 0
    elseif h < 120 then r, g, b = x, c, 0
    elseif h < 180 then r, g, b = 0, c, x
    elseif h < 240 then r, g, b = 0, x, c
    elseif h < 300 then r, g, b = x, 0, c
    else r, g, b = c, 0, x end
    return r + m, g + m, b + m
end

-- A colour for paper: a dark colour stays, a light grey or white becomes
-- the body ink (or the quiet ink when it was a mid grey), and a light
-- colour becomes a dark ink of its own hue.
function UI.InkColor(r, g, b)
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return r, g, b end
    if Lum(r, g, b) < P.inkAbove then return r, g, b end
    local h, s, v = HSV(r, g, b)
    if s < 0.22 then
        local ink = (Lum(r, g, b) > 0.74) and P.ink or P.muted
        return ink[1], ink[2], ink[3]
    end
    if h >= 35 and h <= 70 then
        return RGB(P.goldHue, math.max(s, 0.85), P.goldValue)
    end
    return RGB(h, math.min(1, math.max(s, 0.65)), P.inkValue)
end

-- 1.0: a class colour that still reads as that class on paper: the
-- class's own hue, as bright as the paper allows and left as it is by
-- the ink (a grey class, the priest's, becomes a slate ink). Hex, or nil.
local classInk = {}
function UI.ClassInk(classFile)
    local key = ns.ClassToken and ns.ClassToken(classFile)
    local hex = key and ns.CLASS_COLORS[key]
    if not hex then return nil end
    if classInk[key] then return classInk[key] end
    local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
    local h, s = HSV(r, g, b)
    local out
    if s < 0.22 then
        out = "4f5566"
    else
        s = math.max(s, 0.7)
        local v = 0.78
        while v > 0.3 and Lum(RGB(h, s, v)) >= 0.38 do v = v - 0.01 end
        local cr, cg, cb = RGB(h, s, v)
        out = string.format("%02x%02x%02x", math.floor(cr * 255), math.floor(cg * 255), math.floor(cb * 255))
    end
    classInk[key] = out
    return out
end

-- A name in its class's paper ink, after the class's small crest when
-- the client has one ("" crest otherwise)
function UI.ClassName(text, classFile, crest)
    text = tostring(text or "")
    local hex = UI.ClassInk(classFile)
    local icon = (crest and ns.ClassIconText) and ns.ClassIconText(classFile, crest) or ""
    if icon ~= "" and not icon:find(" $") then icon = icon .. " " end
    return icon .. (hex and ("|cff" .. hex .. text .. "|r") or text)
end

local hexCache = {}
local function InkHex(hex)
    local done = hexCache[hex]
    if done then return done end
    local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
    if not (r and g and b) then return hex end
    local ir, ig, ib = UI.InkColor(r / 255, g / 255, b / 255)
    done = string.format("%02x%02x%02x", math.floor(ir * 255 + 0.5), math.floor(ig * 255 + 0.5), math.floor(ib * 255 + 0.5))
    hexCache[hex] = done
    return done
end

-- Every |cAARRGGBB in a text, turned to ink
function UI.InkText(text)
    if type(text) ~= "string" or not text:find("|c", 1, true) then return text end
    return (text:gsub("|c(%x%x)(%x%x%x%x%x%x)", function(a, hex) return "|c" .. a .. InkHex(hex) end))
end

-- =========================================================
-- The skin
-- =========================================================
-- the window kinds that are a paper window of their own: a "root" that is
-- inked as it shows
local ROOTS = { window = true, prompt = true, menu = true, picker = true, tome = true,
    toast = true, notice = true, leaf = true, sheet = true }
UI.paperRoots = {}

local function Backdrop(frame, file, r, g, b, a, er, eg, eb, ea)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({
        bgFile = file, edgeFile = UI.SOLID_TEX, tile = false, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(r, g, b, a)
    frame:SetBackdropBorderColor(er, eg, eb, ea)
end

-- The brass plate of a button: three textures, a hover light and the
-- style's tone. Made once per button.
local function Plate(btn)
    if btn.rpcPlate then return btn.rpcPlate end
    local B = P.button
    local pl = {}
    local function Part(l, r)
        local t = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
        t:SetTexture(B.tex)
        t:SetTexCoord(l, r, 0, 1)
        return t
    end
    pl.left, pl.mid, pl.right = Part(0, B.cap), Part(B.cap, 1 - B.cap), Part(1 - B.cap, 1)
    pl.glow = btn:CreateTexture(nil, "BACKGROUND", nil, 2)
    pl.glow:SetTexture(UI.SOLID_TEX)
    pl.glow:SetBlendMode("ADD")
    pl.glow:SetPoint("TOPLEFT", 2, -2)
    pl.glow:SetPoint("BOTTOMRIGHT", -2, 2)
    pl.glow:Hide()
    function pl.Place()
        local h = btn:GetHeight() or 20
        local capW = math.max(4, math.floor(h * 0.5 + 0.5))
        pl.left:ClearAllPoints()
        pl.left:SetPoint("TOPLEFT")
        pl.left:SetPoint("BOTTOMLEFT")
        pl.left:SetWidth(capW)
        pl.right:ClearAllPoints()
        pl.right:SetPoint("TOPRIGHT")
        pl.right:SetPoint("BOTTOMRIGHT")
        pl.right:SetWidth(capW)
        pl.mid:ClearAllPoints()
        pl.mid:SetPoint("TOPLEFT", pl.left, "TOPRIGHT")
        pl.mid:SetPoint("BOTTOMRIGHT", pl.right, "BOTTOMLEFT")
    end
    -- the ink line under a link's words (0.8.3), as wide as the words
    pl.under = btn:CreateTexture(nil, "ARTWORK")
    pl.under:SetTexture(UI.SOLID_TEX)
    pl.under:SetHeight(1)
    pl.under:Hide()
    -- (shown only on a link, under two or more letters, when the button
    -- draws no line of its own)
    function pl.FitUnder()
        local lbl = btn.label
        local text = lbl and lbl:GetText() or ""
        local lined = pl.isLink and (not btn.under) and #text > 1
        pl.under:SetShown(lined and true or false)
        if not lined then return end
        local w = (lbl.GetStringWidth and lbl:GetStringWidth()) or 0
        local most = (btn:GetWidth() or 0) - 6
        if most > 0 and w > most then w = most end
        pl.under:ClearAllPoints()
        pl.under:SetPoint("TOP", lbl, "BOTTOM", 0, -1)
        pl.under:SetWidth(math.max(1, w))
    end
    if btn.SetText then
        local setText = btn.SetText
        btn.SetText = function(self, ...)
            setText(self, ...)
            pl.FitUnder()
        end
    end
    pl.Place()
    if btn.HookScript then btn:HookScript("OnSizeChanged", function() pl.Place() pl.FitUnder() end) end
    btn.rpcPlate = pl
    return pl
end

local function ButtonStyle(kind)
    local style = kind:match("^button%.(.+)$") or "plain"
    return style
end

-- A button on dark glass (a 3D scene's stage, the copy window) keeps its
-- brass plate: ink would not read there
local function OnDarkGlass(btn)
    local p = btn.GetParent and btn:GetParent()
    for _ = 1, 8 do
        if not p then return false end
        -- (the nearest window decides: a paper leaf or box inside the dark
        -- main window is paper)
        if p.rpcSkin and ROOTS[p.rpcSkin] then return false end
        if p.rpcSkin and P.dark[p.rpcSkin] then return true end
        p = p.GetParent and p:GetParent()
    end
    return false
end

-- Written like the Journal's links (0.8.3): its words in ink, a thin line
-- under them (none under one letter or sign, or when the button draws its
-- own line), no plate
local function SkinLink(btn, style, pl)
    local B = P.button
    for _, t in ipairs({ pl.left, pl.mid, pl.right }) do t:Hide() end
    pl.style = "line"
    local ink = B.linkInk[style] or B.linkInk.plain
    local u = (style == "locked") and B.underLocked or B.under
    pl.under:SetVertexColor(u[1], u[2], u[3], (style == "off") and u[4] * 0.5 or u[4])
    pl.isLink = true
    pl.FitUnder()
    return ink
end

-- Draw a button of a style: its plate (none for "rail" and "line", and for
-- every button on paper while the look is "link"), its tone and its
-- label's ink
local function SkinButton(btn, kind)
    local B = P.button
    local style = ButtonStyle(kind)
    local pl = Plate(btn)
    -- the RP button over the game world keeps its dark glass
    if btn.accentStyle == "glass" then
        for _, t in ipairs({ pl.left, pl.mid, pl.right }) do t:Hide() end
        local g = P.glassButton
        UI.ApplyDarkGlass(btn, g[1], g[2], g[3], g[4], g[5], g[6], g[7], g[8])
        pl.style = "glass"
        return
    end
    if btn.SetBackdrop then btn:SetBackdrop(nil) end
    -- a line of a menu has no plate, in every state
    -- (1.1.1: a framed button of Options draws its own parchment frame, UI_OptionsKit.lua)
    local bare = (btn.accentStyle == "line" or btn.accentStyle == "rail" or style == "rail" or style == "line" or btn.framed)
    local tone = B.tone[style] or B.tone.plain
    for _, t in ipairs({ pl.left, pl.mid, pl.right }) do
        t:SetShown(not bare)
        t:SetVertexColor(tone[1], tone[2], tone[3], tone[4] or 1)
        if t.SetDesaturated then t:SetDesaturated(style == "off") end
    end
    pl.style = bare and "line" or style
    pl.isLink = false
    pl.under:Hide()
    local ink = B.ink[style] or B.ink.plain
    if bare and style ~= "off" and style ~= "locked" then ink = B.ink[btn.accentStyle or style] or B.ink.line end
    if not bare and B.look == "link" and not OnDarkGlass(btn) then ink = SkinLink(btn, style, pl) end
    if btn.label then
        btn.label:SetTextColor(ink[1], ink[2], ink[3])
        btn.label:SetShadowColor(0, 0, 0, 0)
        -- (0.8.1 fix part 5: a small label grows to the button's size)
        if not btn.rpcLabelSized and btn.label.GetFont then
            btn.rpcLabelSized = true
            local file, size, flags = btn.label:GetFont()
            if type(size) == "number" and size < B.labelSize and file then
                -- (1.4 Round A: a book-type label keeps its face, and its
                -- wait for the face, through UI.BookFont)
                if btn.labelKind and UI.BookFont then
                    UI.BookFont(btn.label, btn.labelKind, B.labelSize, flags)
                else
                    pcall(btn.label.SetFont, btn.label, file, B.labelSize, flags or "")
                end
            end
        end
    end
end

-- Light a button under the mouse (and take the light off)
function UI.PlateHover(btn, on)
    local pl = btn and btn.rpcPlate
    if not pl then return end
    local g = (pl.style == "line" or pl.style == "rail") and P.button.lineGlow or P.button.glow
    pl.glow:SetBlendMode((pl.style == "line" or pl.style == "rail") and "BLEND" or "ADD")
    pl.glow:SetVertexColor(g[1], g[2], g[3], g[4])
    pl.glow:SetShown(on and true or false)
end

-- The label sinks two pixels while the button is held (0.8.1 part 6)
function UI.PlatePress(btn, down)
    if not (btn and btn.label) then return end
    if (btn.rpcPressed or false) == down then return end
    btn.rpcPressed = down
    local n = btn.label:GetNumPoints() or 0
    if n == 0 or not btn.label.GetPoint then return end
    local pts = {}
    for i = 1, n do pts[i] = { btn.label:GetPoint(i) } end
    btn.label:ClearAllPoints()
    for _, p in ipairs(pts) do
        if type(p[1]) == "string" then
            btn.label:SetPoint(p[1], p[2], p[3], p[4] or 0, (p[5] or 0) + (down and -2 or 2))
        end
    end
end

-- 0.8.1: ONE SKIN CALL. kind: a key of UI.PAPER.kinds, a dark kind, or
-- "button" / "button.<style>". custom = { bg = {r, g, b, a}, edge = {...} }:
-- on paper only a clear bg (alpha 0) and the edge are kept (a companion's
-- colour on its card's edge); a dark kind takes both.
function UI.Skin(frame, kind, custom)
    if not frame then return end
    kind = kind or "window"
    frame.rpcSkin = kind
    if kind == "button" or kind:find("^button%.") then
        SkinButton(frame, kind)
        return
    end
    local dark = P.dark[kind]
    if dark then
        local bg, edge = custom and custom.bg, custom and custom.edge
        local r, g, b, a = dark[1], dark[2], dark[3], dark[4]
        if bg then r, g, b, a = bg[1], bg[2], bg[3], bg[4] or a end
        local er, eg, eb, ea = dark[5], dark[6], dark[7], dark[8]
        if edge then er, eg, eb, ea = edge[1], edge[2], edge[3], edge[4] or ea end
        UI.ApplyDarkGlass(frame, r, g, b, a, er, eg, eb, ea)
        frame.rpcNoInk = true
        return
    end
    local k = P.kinds[kind] or P.kinds.window
    local e = (custom and custom.edge) or k.edge
    local clear = custom and custom.bg and (custom.bg[4] or 1) == 0
    if k.paper and not clear then
        local t = k.paper
        Backdrop(frame, P.paper, t[1], t[2], t[3], t[4], e[1], e[2], e[3], e[4] or 1)
    else
        local w = clear and { 0, 0, 0, 0 } or k.wash or { 0, 0, 0, 0 }
        Backdrop(frame, UI.SOLID_TEX, w[1], w[2], w[3], w[4], e[1], e[2], e[3], e[4] or 1)
    end
    if ROOTS[kind] and not frame.rpcPaperRoot then
        frame.rpcPaperRoot = true
        UI.paperRoots[#UI.paperRoots + 1] = frame
        if frame.HookScript then
            frame:HookScript("OnShow", function(self)
                if UI.paperSweeper then UI.paperSweeper:Show() end
                UI.InkSweep(self)
                if C_Timer and C_Timer.After then C_Timer.After(0, function() UI.InkSweep(self) end) end
            end)
        end
    end
end

-- (older names, kept for the files that call them)
function UI.ApplyPanelLook(frame) UI.Skin(frame, "field") end
function UI.ApplyStoryTomeLook(frame) UI.Skin(frame, "tome") end

-- =========================================================
-- The ink sweep: a paper window and everything in it
-- =========================================================
local function InkFont(fs)
    local setText, setColor, setFormatted = fs.SetText, fs.SetTextColor, fs.SetFormattedText
    if setText then fs.SetText = function(self, text, ...) return setText(self, UI.InkText(text), ...) end end
    if setFormatted then
        fs.SetFormattedText = function(self, fmt, ...)
            return setText(self, UI.InkText(string.format(fmt, ...)))
        end
    end
    if setColor then
        fs.SetTextColor = function(self, r, g, b, a)
            local ir, ig, ib = UI.InkColor(r, g, b)
            return setColor(self, ir, ig, ib, a)
        end
    end
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0) end
    if fs.GetTextColor and setColor then
        local r, g, b, a = fs:GetTextColor()
        if type(r) == "number" then fs:SetTextColor(r, g, b, a) end
    end
    if setText and fs.GetText then
        local text = fs:GetText()
        if type(text) == "string" and text:find("|c", 1, true) then fs:SetText(text) end
    end
end

-- an edit box: ink, and an ink line to write on in place of the game's box
local function InkEdit(eb)
    -- a box that only shows text written for reading (rpcInkText: the
    -- Journal's summary, the Copy page's preview) has its colours inked too;
    -- any other box keeps its text exactly as written or pasted
    if eb.rpcInkText and eb.SetText then
        local setText = eb.SetText
        eb.SetText = function(self, text, ...) return setText(self, UI.InkText(text), ...) end
        local cur = eb.GetText and eb:GetText()
        if type(cur) == "string" and cur:find("|c", 1, true) then eb:SetText(cur) end
    end
    if eb.SetTextColor then
        local setColor = eb.SetTextColor
        eb.SetTextColor = function(self, r, g, b, a)
            local ir, ig, ib = UI.InkColor(r, g, b)
            return setColor(self, ir, ig, ib, a)
        end
        local r, g, b, a = 1, 1, 1, 1
        if eb.GetTextColor then r, g, b, a = eb:GetTextColor() end
        if type(r) ~= "number" then r, g, b, a = 1, 1, 1, 1 end
        eb:SetTextColor(r, g, b, a)
    end
    if eb.SetShadowColor then eb:SetShadowColor(0, 0, 0, 0) end
    if eb.IsMultiLine and eb:IsMultiLine() then return end
    -- 1.0 (O1): the game's box font keeps a thick outline, which after the
    -- ink recolour drew numbers as black blobs: the same face and size,
    -- plain, like ink on the paper
    if eb.GetFont and eb.SetFont then
        local file, size, flags = eb:GetFont()
        if type(file) == "string" and type(size) == "number" and type(flags) == "string" and flags ~= "" then
            pcall(eb.SetFont, eb, file, size, "")
        end
    end
    -- the game's box (InputBoxTemplate's three pieces) gives way to a line
    local name = eb.GetName and eb:GetName()
    local hid = false
    for _, key in ipairs({ "Left", "Middle", "Right", "Mid" }) do
        local t = eb[key] or (name and _G[name .. key])
        if t and t.Hide then t:Hide(); t:SetAlpha(0); hid = true end
    end
    if not eb.rpcLine then
        local line = eb:CreateTexture(nil, "BACKGROUND")
        line:SetTexture(UI.SOLID_TEX)
        line:SetVertexColor(P.line[1], P.line[2], P.line[3], P.line[4])
        line:SetHeight(P.lineH)
        line:SetPoint("BOTTOMLEFT", hid and -4 or 0, 1)
        line:SetPoint("BOTTOMRIGHT", 0, 1)
        eb.rpcLine = line
    end
end

local function InkCheck(cb)
    local function Set(fn, tex, r, g, b, a)
        if not cb[fn] then return end
        cb[fn](cb, tex)
        local getter = cb["G" .. fn:sub(2)]
        local t = getter and getter(cb)
        if t and t.SetVertexColor then t:SetVertexColor(r, g, b, a or 1) end
    end
    local ink = P.tickInk
    Set("SetNormalTexture", P.tickbox, ink[1], ink[2], ink[3], 0.95)
    Set("SetPushedTexture", P.tickbox, ink[1], ink[2], ink[3], 1)
    Set("SetHighlightTexture", P.tickbox, 0.55, 0.36, 0.12, 0.35)
    Set("SetCheckedTexture", P.tick, ink[1], ink[2], ink[3], 1)
    Set("SetDisabledCheckedTexture", P.tick, 0.45, 0.40, 0.34, 0.8)
end

local function InkScroll(sf)
    local bar = sf.ScrollBar or (sf.GetName and sf:GetName() and _G[sf:GetName() .. "ScrollBar"])
    if not bar or bar.rpcInk then return end
    bar.rpcInk = true
    local thumb = bar.GetThumbTexture and bar:GetThumbTexture()
    if thumb and thumb.SetTexture then
        thumb:SetTexture(P.thumb)
        thumb:SetTexCoord(0, 1, 0, 1)
        if thumb.SetSize then thumb:SetSize(10, 26) end
    end
end

local function Kind(o)
    return (o.GetObjectType and o:GetObjectType()) or ""
end

-- 0.8.1 fix part 5: text smaller than the window's least size (P.minText)
-- is raised to it, now and whenever its font is set again
local sweepMin
UI.textLifted = 0
local function Lift(fs, min)
    local file, size, flags = fs:GetFont()
    if type(size) == "number" and size > 0 and size < min - 0.5 and file then
        fs.rpcSetFont(fs, file, min, flags or "")
        UI.textLifted = UI.textLifted + 1
        if ns.SelfCheckNote then ns.SelfCheckNote("window text raised", UI.textLifted .. " small lines to " .. min .. " pt") end
    end
end
local function Bigger(fs, min)
    if not (min and fs.GetFont and fs.SetFont) or fs.rpcSetFont then return end
    local setFont = fs.SetFont
    fs.rpcSetFont = setFont
    fs.SetFont = function(self, file, size, flags)
        if type(size) == "number" and size < min then size = min end
        return setFont(self, file, size, flags)
    end
    if fs.SetFontObject then
        local setObj = fs.SetFontObject
        fs.SetFontObject = function(self, ...)
            local r = setObj(self, ...)
            Lift(self, min)
            return r
        end
    end
    Lift(fs, min)
end

-- (the regions and children are walked without a table for each frame:
-- the sweep runs over every shown paper window a few times a second)
local Sweep
local function SweepRegions(...)
    for i = 1, select("#", ...) do
        local r = select(i, ...)
        if type(r) == "table" and not r.rpcInk and Kind(r) == "FontString" then
            r.rpcInk = true
            InkFont(r)
            if sweepMin then Bigger(r, sweepMin) end
        end
    end
end
local function SweepChildren(depth, ...)
    for i = 1, select("#", ...) do Sweep((select(i, ...)), depth) end
end

Sweep = function(o, depth)
    if depth > 14 or type(o) ~= "table" then return end
    if o.rpcNoInk then return end
    local kind = Kind(o)
    if not o.rpcInk then
        o.rpcInk = true
        if kind == "EditBox" then
            InkEdit(o)
        elseif kind == "CheckButton" then
            InkCheck(o)
        elseif kind == "ScrollFrame" then
            InkScroll(o)
        end
    end
    if o.GetRegions then SweepRegions(o:GetRegions()) end
    if o.GetChildren then SweepChildren(depth + 1, o:GetChildren()) end
end

-- Ink a paper window and everything in it (only what is new is touched)
function UI.InkSweep(root)
    if not root then return end
    sweepMin = P.minText[root.rpcSkin or ""]
    local ok, err = pcall(Sweep, root, 0)
    sweepMin = nil
    if not ok and ns.Debug then ns.Debug("error", "Retold paper ink: " .. tostring(err)) end
end

-- Lines and rows made later (a list that fills) are inked within a moment:
-- one quiet pass over the shown paper windows every 0.4 s
do
    -- (1.1.1: it sleeps while no paper window shows; one showing wakes it)
    local sweeper = CreateFrame("Frame")
    sweeper:Hide()
    local acc = 0
    sweeper:SetScript("OnUpdate", function(self, elapsed)
        acc = acc + (elapsed or 0)
        if acc < 0.4 then return end
        acc = 0
        local any = false
        for _, f in ipairs(UI.paperRoots) do
            if f.IsVisible and f:IsVisible() then
                any = true
                UI.InkSweep(f)
            end
        end
        if not any then self:Hide() end
    end)
    UI.paperSweeper = sweeper
end

-- Ink one line made outside a paper window that will sit on paper
function UI.InkNow(fs)
    if fs and not fs.rpcInk then
        fs.rpcInk = true
        InkFont(fs)
    end
    return fs
end

-- For the tests and the self-check: every shown text in a paper window
-- that is still too light to read on paper (what, and where)
function UI.TooLight(root)
    local bad = {}
    local function Light(r, g, b) return type(r) == "number" and Lum(r, g, b) >= P.inkAbove end
    local function Look(o, depth, path)
        if depth > 14 or type(o) ~= "table" or o.rpcNoInk then return end
        if o.GetRegions then
            for _, r in ipairs({ o:GetRegions() }) do
                if type(r) == "table" and Kind(r) == "FontString" and r.IsShown and r:IsShown() then
                    local text = r.GetText and r:GetText()
                    if type(text) == "string" and text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("%S") then
                        if r.GetTextColor and Light(r:GetTextColor()) then
                            bad[#bad + 1] = path .. ": " .. text
                        else
                            for hex in text:gmatch("|c%x%x(%x%x%x%x%x%x)") do
                                local cr, cg, cb = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
                                if Light(cr, cg, cb) then bad[#bad + 1] = path .. ": " .. text break end
                            end
                        end
                    end
                end
            end
        end
        if o.GetChildren then
            for i, c in ipairs({ o:GetChildren() }) do Look(c, depth + 1, path .. "." .. i) end
        end
    end
    Look(root, 0, "root")
    return bad
end

-- =========================================================
-- A sheet of paper (the guide's notes, the What's new page, the letters):
-- the theme's paper under a thin edge. UI.SheetInk colors a line for it
-- ("head", "muted" or the body ink) and UI.OnSheet takes the shadow off a
-- FontString, which paper does not want. (Build 6A: moved here from the
-- old room's file; the theme is read when a sheet is made.)
-- =========================================================
function UI.Sheet(f)
    local s = UI.ROOM_THEME.sheet
    UI.Skin(f, "sheet", { edge = s.edge })
    f.paper = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.paper:SetPoint("TOPLEFT", 1, -1)
    f.paper:SetPoint("BOTTOMRIGHT", -1, 1)
    f.paper:SetTexture(s.paper)
    return f
end

function UI.SheetInk(text, kind)
    local s = UI.ROOM_THEME.sheet
    return "|cff" .. ((kind == "head" and s.head) or (kind == "muted" and s.muted) or s.inkHex) .. tostring(text or "") .. "|r"
end

function UI.OnSheet(fs, width, justify)
    fs:SetShadowColor(0, 0, 0, 0)
    fs:SetTextColor(UI.ROOM_THEME.sheet.ink[1], UI.ROOM_THEME.sheet.ink[2], UI.ROOM_THEME.sheet.ink[3])
    if width then fs:SetWidth(width) end
    fs:SetJustifyH(justify or "LEFT")
    if fs.SetSpacing then fs:SetSpacing(2) end
    return fs
end
