local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WELCOME'S PIECES (1.1.0). What the welcome tour's sheets share
-- (the letter, the notes in the study, the final card): the art, a sheet
-- of paper in a dark wood frame, the crimson button, the ink link, the
-- lines of text and the sounds. One look, written once.
--   Kt.ART                         the pictures (Media/Paper)
--   Kt.Wood(frame)                 paper in a dark wood frame
--   Kt.Button(parent, w, h, text)  parchment (Build 5: was crimson and gold); :SetWords(text)
--   Kt.Link(parent, text, pale)    an underlined line that is a button
--   Kt.Line(parent, kind, size, width, justify)   a line of ink
--   Kt.Ink(text, kind)             colored for paper ("head", "muted", "warm")
--   Kt.Sound(what)                 "seal", "quill", "book", "chime", "stamp"
-- =========================================================
local Kt = {}
UI.welcomeKit = Kt

local SH = UI.ROOM_THEME.sheet
local MEDIA = "Interface\\AddOns\\Retold\\Media\\Paper\\"

Kt.ART = {
    stamp = SH.welcome.stamp,
    stampLeft = MEDIA .. "retold-welcome-stamp-left.png",
    stampRight = MEDIA .. "retold-welcome-stamp-right.png",
    crack = MEDIA .. "retold-stamp-crack.png",
    divider = SH.welcome.divider,
    ember = SH.welcome.ember,
    ring = MEDIA .. "retold-spotlight-ring.png",
    sweep = MEDIA .. "retold-ink-sweep.png",
    hole = MEDIA .. "retold-spot-hole.png",
}

-- the inks: near-black brown on the paper, the Journal's red for a
-- heading, a warm brown for the last words, cream on the dark room
Kt.INK = { body = "24160b", head = SH.head, muted = SH.muted, warm = "5a2a10", link = SH.link, cream = "fff3d6", pale = "c9b48a" }
-- the frame's wood, its thin lighter line, and the button
Kt.WOOD = { dark = { 0.10, 0.06, 0.03 }, rim = { 0.42, 0.29, 0.15 }, width = 4 }
-- (Build 5) the welcome's buttons are the sweep's parchment button: cream
-- paper, a 1-pixel sepia edge, dark ink, a little darker under the pointer
-- (they were deep red with a gold rim and cream words)
Kt.BUTTON = { fill = { 0.95, 0.90, 0.80 }, over = { 0.86, 0.78, 0.64 }, edge = { 0.62, 0.52, 0.38 }, text = "1f140d", rim = 1 }

-- the game's own sounds (each guarded: a missing one is silence)
Kt.SOUNDS = {
    seal = "IG_ABILITY_PAGE_TURN", quill = "IG_QUEST_LIST_OPEN", book = "IG_SPELLBOOK_OPEN",
    chime = "IG_PLAYER_INVITE", stamp = "IG_CHARACTER_INFO_TAB",
}
function Kt.Sound(what)
    local key = Kt.SOUNDS[what]
    if key and PlaySound and SOUNDKIT and SOUNDKIT[key] then pcall(PlaySound, SOUNDKIT[key]) end
end

function Kt.Ink(text, kind)
    return "|cff" .. (Kt.INK[kind or "body"] or Kt.INK.body) .. tostring(text or "") .. "|r"
end

-- Paper in a dark wood frame: the wood, a thin lighter line, the paper
function Kt.Wood(f)
    local Wd = Kt.WOOD
    f.wood = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    f.wood:SetAllPoints(f)
    f.wood:SetColorTexture(Wd.dark[1], Wd.dark[2], Wd.dark[3], 1)
    f.rim = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.rim:SetPoint("TOPLEFT", Wd.width - 1, -(Wd.width - 1))
    f.rim:SetPoint("BOTTOMRIGHT", -(Wd.width - 1), Wd.width - 1)
    f.rim:SetColorTexture(Wd.rim[1], Wd.rim[2], Wd.rim[3], 1)
    f.paper = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.paper:SetPoint("TOPLEFT", Wd.width, -Wd.width)
    f.paper:SetPoint("BOTTOMRIGHT", -Wd.width, Wd.width)
    f.paper:SetTexture(SH.paper)
    return f
end

-- A line of ink. kind: "body", "italic" (the book's faces), "title" (the
-- game's gold face) or "chat" (the game's own chat face)
local function Face(fs, kind, size)
    if kind == "title" then
        UI.BookFont(fs, "label", size or 20)
    elseif kind ~= "chat" and UI.BookFont then
        UI.BookFont(fs, kind == "italic" and "italic" or "body", size or 14)
    end
end
function Kt.Line(parent, kind, size, width, justify)
    local fs = UI.BookText(parent, "OVERLAY", "body", 12)
    fs.ktKind, fs.ktSize = kind, size
    Face(fs, kind, size)
    UI.OnSheet(fs, width, justify or "CENTER")
    return fs
end
-- The book's faces may be refused while the game loads (a line made then
-- draws nothing): each shown card asks for its lines' faces again
function Kt.Refont(...)
    for i = 1, select("#", ...) do
        local fs = select(i, ...)
        if fs and fs.ktKind then Face(fs, fs.ktKind, fs.ktSize) end
    end
end

function Kt.Button(parent, w, h, text)
    local Bn = Kt.BUTTON
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetAllPoints(b)
    b.edge:SetColorTexture(Bn.edge[1], Bn.edge[2], Bn.edge[3], 1)
    b.fill = b:CreateTexture(nil, "BORDER")
    b.fill:SetPoint("TOPLEFT", Bn.rim or 2, -(Bn.rim or 2))
    b.fill:SetPoint("BOTTOMRIGHT", -(Bn.rim or 2), Bn.rim or 2)
    b.fill:SetColorTexture(Bn.fill[1], Bn.fill[2], Bn.fill[3], 1)
    b.label = UI.BookText(b, "OVERLAY", "body", 12)
    UI.BookFont(b.label, "label", math.max(13, math.floor(h * 0.5)))
    b.label:SetTextColor(1, 0.82, 0)
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetShadowColor(0, 0, 0, 0)
    b.label:SetShadowOffset(0, 0)
    function b:SetWords(t)
        self.words = t
        self.label:SetText("|cff" .. Bn.text .. tostring(t or "") .. "|r")
    end
    function b:GetText() return self.words end
    b.paperLook = true
    b:SetWords(text)
    b:SetScript("OnEnter", function(self)
        self.fill:SetColorTexture(Bn.over[1], Bn.over[2], Bn.over[3], 1)
        if self.tipTitle then UI.Tooltip(self, self.tipTitle) end
    end)
    b:SetScript("OnLeave", function(self)
        self.fill:SetColorTexture(Bn.fill[1], Bn.fill[2], Bn.fill[3], 1)
        UI.HideTooltip()
    end)
    return b
end

-- An underlined line that is a button (Not now, the privacy link, Clear).
-- pale: written on the dark room, not on paper
function Kt.Link(parent, text, kind, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(16)
    b.label = Kt.Line(b, "body", size or 13, nil, "CENTER")
    b.label:SetPoint("CENTER")
    local hex = Kt.INK[kind or "muted"] or Kt.INK.muted
    b.label:SetText("|cff" .. hex .. text .. "|r")
    b:SetWidth(math.ceil(b.label:GetStringWidth() or 60) + 4)
    b.under = b:CreateTexture(nil, "ARTWORK")
    b.under:SetHeight(1)
    b.under:SetColorTexture(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 0.6)
    b.under:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -1)
    b.under:SetPoint("TOPRIGHT", b.label, "BOTTOMRIGHT", 0, -1)
    b:SetScript("OnEnter", function(self) if self.tipTitle then UI.Tooltip(self, self.tipTitle) end end)
    b:SetScript("OnLeave", UI.HideTooltip)
    return b
end

-- A text's height, whole pixels, at least `min`
function Kt.H(fs, min)
    return math.max(min or 12, math.floor((fs:GetStringHeight() or min or 12) + 0.5))
end
