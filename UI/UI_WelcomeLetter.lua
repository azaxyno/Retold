local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WELCOME LETTER (1.1.0, beat 0 of the welcome; UI_Welcome.lua runs
-- the whole). A folded sheet over the game world, under a soft dark
-- vignette: "A Letter for You", the ink stamp with the hearth's glow
-- breathing behind it and a few embers, one line and a pale Not now.
-- A click on the stamp cracks it: the two halves part, the crack glows
-- between them, embers fly, and after a breath the study opens while the
-- letter fades away. Not now and Escape are the real No (onNo).
--   L.Show(onOpen, onNo)   shows the letter
--   L.Hide()               takes it away without a No (the flow's end)
--   L.Stash() / L.Unstash()  hides it and brings it back (reading by
--                          the fire), never a No
-- With Room motion off nothing breathes, drifts or flies, the halves part
-- at once and the letter simply goes.
-- =========================================================
local L = {}
UI.welcomeLetter = L

local Kt = UI.welcomeKit
local A = UI.onbAnim

L.W, L.H = 480, 400
L.STAMP = 150
L.WORDS = {
    title = "A Letter for You",
    line = "Click the seal to open your study.",
    notNow = "Not now",
    notNowTip = "Keeps Retold completely off until you open /retold and begin.",
}
-- the breath of the glow, the crack, the hold before the study opens and
-- the letter's fade
L.GLOW = { color = { 1.00, 0.67, 0.24 }, low = 0.55, high = 0.95, secs = 3.5, hover = 1.06 }
L.CRACK = { apart = 6, turn = 3, burst = 10, hold = 0.22, fade = 0.45 }

-- the vignette: the game world dims behind the letter
local veil = CreateFrame("Frame", nil, UIParent)
veil:SetAllPoints(UIParent)
veil:SetFrameStrata("FULLSCREEN_DIALOG")
veil:SetFrameLevel(5)
veil:EnableMouse(false)
veil.tex = veil:CreateTexture(nil, "BACKGROUND")
veil.tex:SetAllPoints(veil)
veil.tex:SetColorTexture(0, 0, 0, 0.45)
veil:Hide()
L.veil = veil

local f = CreateFrame("Frame", "RetoldWelcomeLetter", UIParent)
ns.WatchFrame(f, "welcome letter")
f:SetSize(L.W, L.H)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
f:SetFrameStrata("FULLSCREEN_DIALOG")
f:SetFrameLevel(30)
f:EnableMouse(true)
f:SetClampedToScreen(true)
f:Hide()
L.frame = f
-- Escape is Not now
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldWelcomeLetter") end

-- the folded sheet: the paper, a thin dark edge and two faint folds
do
    local SH = UI.ROOM_THEME.sheet
    f.edge = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.edge:SetAllPoints(f)
    f.edge:SetColorTexture(0.54, 0.44, 0.26, 1)
    f.paper = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.paper:SetPoint("TOPLEFT", 1, -1)
    f.paper:SetPoint("BOTTOMRIGHT", -1, 1)
    f.paper:SetTexture(SH.paper)
    f.folds = {}
    for i = 1, 2 do
        local t = f:CreateTexture(nil, "BACKGROUND", nil, 2)
        t:SetColorTexture(0.31, 0.20, 0.08, 0.18)
        t:SetHeight(2)
        t:SetPoint("TOPLEFT", 1, -math.floor(L.H * i / 3))
        t:SetPoint("TOPRIGHT", -1, -math.floor(L.H * i / 3))
        f.folds[i] = t
    end
end

f.title = Kt.Line(f, "title", 27, L.W - 60)
f.title:SetText(Kt.Ink(L.WORDS.title, "head"))
f.title:SetPoint("TOP", 0, -34)

-- the stamp: a button, the hearth's glow behind it, the whole stamp, its
-- two halves (hidden until the crack) and the crack between them
local seal = CreateFrame("Button", nil, f)
seal:SetSize(L.STAMP, L.STAMP)
seal:SetPoint("TOP", 0, -100)
L.seal = seal

local glow = CreateFrame("Frame", nil, f)
glow:SetSize(L.STAMP * 1.6, L.STAMP * 1.6)
glow:SetPoint("CENTER", seal, "CENTER", 0, 0)
glow:SetFrameLevel(math.max(1, (seal:GetFrameLevel() or 2) - 1))
glow:EnableMouse(false)
glow.tex = glow:CreateTexture(nil, "ARTWORK")
glow.tex:SetAllPoints(glow)
glow.tex:SetTexture(Kt.ART.ember)
glow.tex:SetVertexColor(L.GLOW.color[1], L.GLOW.color[2], L.GLOW.color[3])
glow:SetAlpha(L.GLOW.low)
glow.ag = A.Breath(glow, "welcome letter glow", L.GLOW.low, L.GLOW.high, L.GLOW.secs)
L.glow = glow

local function Art(path, layer, sub)
    local t = seal:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetAllPoints(seal)
    t:SetTexture(path)
    return t
end
seal.whole = Art(Kt.ART.stamp)
seal.left = Art(Kt.ART.stampLeft)
seal.right = Art(Kt.ART.stampRight)
seal.crack = Art(Kt.ART.crack, "OVERLAY", 1)
seal.crack:SetBlendMode("ADD")

local embers = A.NewEmbers(f, 12, (seal:GetFrameLevel() or 2) + 2)
L.embers = embers
-- the four that drift up round the stamp while the letter waits
local DRIFT = A.Spots(4, L.STAMP * 0.9, { y = -L.STAMP * 0.3, size = { 10, 16 }, rise = { 70, 120 }, secs = { 3.8, 5.6 }, sway = 8, peak = 0.7, gap = 1.1 })

local function Turn(tex, deg)
    if tex.SetRotation then pcall(tex.SetRotation, tex, math.rad(deg or 0)) end
end

-- The stamp whole again, the halves and the crack away
local function Mend()
    seal.whole:Show()
    for _, half in ipairs({ seal.left, seal.right }) do
        half:ClearAllPoints()
        half:SetAllPoints(seal)
        Turn(half, 0)
        half:Hide()
    end
    seal.crack:Hide()
    seal:SetScale(1)
end

-- The halves part and the crack glows between them
local function Crack()
    local C = L.CRACK
    seal.whole:Hide()
    seal.left:ClearAllPoints()
    seal.left:SetPoint("TOPLEFT", -C.apart, 1)
    seal.left:SetPoint("BOTTOMRIGHT", -C.apart, 1)
    seal.right:ClearAllPoints()
    seal.right:SetPoint("TOPLEFT", C.apart, -1)
    seal.right:SetPoint("BOTTOMRIGHT", C.apart, -1)
    Turn(seal.left, C.turn)
    Turn(seal.right, -C.turn)
    seal.left:Show()
    seal.right:Show()
    seal.crack:Show()
end

f.line = Kt.Line(f, "body", 19, L.W - 60)
f.line:SetText(Kt.Ink(L.WORDS.line))
f.line:SetPoint("TOP", seal, "BOTTOM", 0, -26)

f.notNow = Kt.Link(f, L.WORDS.notNow, "muted", 15)
f.notNow:SetPoint("BOTTOM", 0, 22)
f.notNow.tipTitle = "|cffffd100" .. L.WORDS.notNow .. "|r"
f.notNow.tipText = L.WORDS.notNowTip
L.notNow = f.notNow

-- (the quiet flag: the letter goes, and it is not a No)
local function Away(quiet)
    L.quiet = quiet and true or nil
    f:Hide()
    L.quiet = nil
end

local function Motions(on)
    A.Play(glow.ag, on)
    if on and A.Moving() then
        embers:Drift(seal, "CENTER", DRIFT)
    else
        embers:Stop()
        glow:SetAlpha(L.GLOW.low)
    end
end

function L.Show(onOpen, onNo)
    L.onOpen, L.onNo = onOpen, onNo
    L.cracking = nil
    Mend()
    veil:Show()
    f:SetAlpha(1)
    f:Show()
    Motions(true)
    ns.SelfCheckSeen("welcome", "the letter shown")
    ns.Debug("ui", "welcome letter shown")
end

function L.Hide()
    L.onOpen, L.onNo, L.cracking = nil, nil, nil
    Away(true)
end

-- (reading by the fire puts it aside and gives it back; never a No)
function L.Stash()
    if not f:IsShown() then return false end
    L.stashed = true
    Away(true)
    return true
end
function L.Unstash()
    if not L.stashed then return false end
    L.stashed = nil
    veil:Show()
    f:SetAlpha(1)
    f:Show()
    Motions(true)
    return true
end

f:SetScript("OnHide", function()
    Motions(false)
    veil:Hide()
    if L.quiet or L.cracking then return end
    -- Escape (UISpecialFrames) or anything else that closed it: the No
    local no = L.onNo
    L.onOpen, L.onNo = nil, nil
    if no then no() end
end)

f.notNow:SetScript("OnClick", function() Away(false) end)

seal:SetScript("OnEnter", function()
    if L.cracking then return end
    seal:SetScale(L.GLOW.hover)
    glow.tex:SetVertexColor(1, 0.80, 0.42)
end)
seal:SetScript("OnLeave", function()
    if L.cracking then return end
    seal:SetScale(1)
    glow.tex:SetVertexColor(L.GLOW.color[1], L.GLOW.color[2], L.GLOW.color[3])
end)

-- The click: the crack, a breath, then the study opens and the letter
-- fades away above it
seal:SetScript("OnClick", function()
    if L.cracking or not f:IsShown() then return end
    L.cracking = true
    local C = L.CRACK
    seal:SetScale(1)
    Crack()
    Kt.Sound("seal")
    embers:Burst(seal, C.burst)
    ns.SelfCheckSeen("welcome", "the stamp cracked")
    A.After(A.Moving() and C.hold or 0, function()
        local open = L.onOpen
        L.onOpen, L.onNo = nil, nil
        veil:Hide()
        if open then open() end
        if A.Moving() then
            A.Fade(f, 0, C.fade, function() L.cracking = nil end)
        else
            f:Hide()
            L.cracking = nil
        end
    end)
end)
