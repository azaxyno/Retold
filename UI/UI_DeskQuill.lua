local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE QUILL WRITES (0.8.3; the author, 2 Dec: "a tiny small cozy detail"). While
-- a run records, the quill leaves the inkwell and writes three short
-- lines on the ledger's right page, word by word, at the page's slant, in
-- one thin line of ink; it rests a moment while the ink fades, and
-- writes again, for as long as the run records (the author: it repeats; no wax
-- seal). Paused or not recording, it stands in the inkwell (the
-- painting's own quill) and the ink stays as it was. With the room's
-- motion off the three lines are written and the quill rests at the end
-- of the last one.
--
-- The right page is always blank (a picture laid over the painting), so
-- the ink is the only writing on it. The inkwell without its quill is a
-- picture too (`patch`); both are cut from the painting, so they match
-- it exactly. The look: UI_RoomTheme.lua (`deskQuill`); the pictures:
-- Dev/room/make_quill_art.py.
-- =========================================================
local R = UI.room
local T = UI.ROOM_THEME
local Q = T.deskQuill
local D = { t = 0, strokes = {} }
UI.deskQuill = D

-- the blank page and its ink are part of the painting's layer, so the
-- room's light and the hover light fall on them as on the painting
D.page = R.Painted(R.paint, Q.page.rect, Q.page, "blank ledger page", "OVERLAY")

-- One thin line of ink: each word a few short strokes that zigzag a
-- little (shown far away as handwriting)
local BITS = 3
if R.paint.CreateLine then
    pcall(function()
        for i = 1, #Q.lines do
            D.strokes[i] = {}
            for j = 1, #Q.words do
                for k = 1, BITS do
                    local s = R.paint:CreateLine(nil, "OVERLAY", nil, 5)
                    s:Hide()
                    table.insert(D.strokes[i], { line = s, word = j, bit = k })
                end
            end
        end
    end)
end

-- The inkwell without its quill and the quill are drawn in the painting's
-- own layer (over the blank page and the ink), so everything laid over the
-- room lies over them as over the painting: the light, the dimmer room,
-- the veil behind a page, a shade (0.8.3 fix: drawn higher, they stayed
-- bright as a quill-shaped glow while the room was dimmed). Each is a
-- frame of its own that holds the place; its pictures show with it.
local function InPainting(holder, files, name, sub)
    local pair = R.Painted(R.paint, nil, files, name, "OVERLAY", sub, holder)
    local function Shown(on)
        pair.day:SetShown(on)
        pair.night:SetShown(on)
    end
    Shown(false)
    holder:HookScript("OnShow", function() Shown(true) end)
    holder:HookScript("OnHide", function() Shown(false) end)
    return pair
end

local patch = CreateFrame("Frame", nil, R.frame)
patch:EnableMouse(false)
R.Place(patch, Q.patch.rect)
InPainting(patch, Q.patch, "inkwell without its quill", 2)
patch:Hide()
ns.WatchFrame(patch, "inkwell without its quill")
D.patch = patch

local quill = CreateFrame("Frame", nil, R.frame)
quill:EnableMouse(false)
-- (sublevels: the page 1-2, the inkwell 3-4, the ink 5, the quill 6-7)
D.pair = InPainting(quill, { day = Q.quill.file, night = Q.quill.file }, "desk quill", 5)
-- (dimmed to the painting's own quill, so it never looks lit up)
D.pair.day:SetVertexColor(Q.dayTint[1], Q.dayTint[2], Q.dayTint[3], 1)
D.pair.night:SetVertexColor(Q.nightTint[1], Q.nightTint[2], Q.nightTint[3], 1)
quill:Hide()
ns.WatchFrame(quill, "desk quill")
D.quill = quill

-- the time the three lines take, and one whole page (with the rest and
-- the ink fading)
D.total = #Q.lines * Q.secs + (#Q.lines - 1) * Q.move
D.cycle = D.total + Q.rest + Q.fade

-- A point `f` (0 to 1) along line i, with the hand's small wiggle
-- (`zig`: -1 to 1)
local function Along(i, f, zig)
    local L = Q.lines[i]
    return L[1] + (L[3] - L[1]) * f, L[2] + (L[4] - L[2]) * f + (zig or 0) * Q.wiggle
end

-- The wiggle at `f` inside word j: up and down at each stroke's end
local function Zig(j, f)
    local w = Q.words[j]
    local u = (f - w[1]) / (w[2] - w[1]) * BITS
    local k = math.floor(u)
    local a, b = (k % 2 == 0) and 1 or -1, (k % 2 == 0) and -1 or 1
    return a + (b - a) * (u - k)
end

-- Which word `f` is in (nil: between words)
local function WordAt(f)
    for j, w in ipairs(Q.words) do
        if f >= w[1] and f <= w[2] then return j end
    end
end

-- Where the writing is `t` seconds into a page: the nib (x, y, shares
-- of the painting), the line it is on, how far along (0 to 1) and how
-- strong the ink is (it fades at the page's end)
function D.Pose(t)
    local step = Q.secs + Q.move
    local n = #Q.lines
    if t >= D.total then
        local x, y = Along(n, 1)
        local p = (t - D.total - Q.rest) / Q.fade
        if p <= 0 then return x, y, n, 1, 1 end
        -- the ink fades as the quill goes back up to the first line
        p = math.min(1, p)
        local x1, y1 = Along(1, 0)
        return x + (x1 - x) * p, y + (y1 - y) * p - math.sin(p * math.pi) * Q.raise * 2, n, 1, 1 - p
    end
    t = math.max(0, t)
    local row = math.min(n, math.floor(t / step) + 1)
    local into = t - (row - 1) * step
    if into <= Q.secs then
        local f = into / Q.secs
        local j = WordAt(f)
        local x, y = Along(row, f, j and Zig(j, f) or 0)
        if not j then
            -- lifted a little between words
            local prev, nxt = 0, 1
            for _, w in ipairs(Q.words) do
                if w[2] < f then prev = w[2] end
                if w[1] > f then nxt = w[1] break end
            end
            y = y - math.sin((f - prev) / math.max(0.001, nxt - prev) * math.pi) * Q.hop
        end
        return x, y, row, f, 1
    end
    -- lifted, over to the start of the next line
    local p = (into - Q.secs) / Q.move
    local x0, y0 = Along(row, 1)
    local x1, y1 = Along(row + 1, 0)
    return x0 + (x1 - x0) * p, y0 + (y1 - y0) * p - math.sin(p * math.pi) * Q.raise, row, 1, 1
end

-- The ink, written up to `f` along line `row` (the lines before it
-- whole), `alpha` strong (0 to 1)
function D.Ink(row, f, alpha)
    alpha = alpha or 1
    if alpha <= 0 then row, f = 1, 0 end
    local W, H = R.Size()
    local thick = math.max(0.7, Q.inkW * W)
    for i, list in ipairs(D.strokes) do
        local upTo = (i < row) and 1 or (i == row and f or 0)
        for _, s in ipairs(list) do
            local w = Q.words[s.word]
            local u0 = w[1] + (w[2] - w[1]) * (s.bit - 1) / BITS
            local u1 = w[1] + (w[2] - w[1]) * s.bit / BITS
            if upTo <= u0 then
                s.line:Hide()
            else
                local e = math.min(upTo, u1)
                local x0, y0 = Along(i, u0, Zig(s.word, u0))
                local x1, y1 = Along(i, e, Zig(s.word, math.min(e, u1 - 0.0001)))
                s.line:SetStartPoint("TOPLEFT", R.frame, x0 * W, -y0 * H)
                s.line:SetEndPoint("TOPLEFT", R.frame, x1 * W, -y1 * H)
                s.line:SetThickness(thick)
                s.line:SetAlpha(alpha)
                s.line:Show()
            end
        end
    end
    D.inked = { row, f, alpha }
end

-- the ink's colour, in the table's light (bluer by night, as the page)
local function InkColor()
    local c = Q.ink
    local r, g, b = R.ShadeColor("table")
    for _, list in ipairs(D.strokes) do
        for _, s in ipairs(list) do
            s.line:SetColorTexture(c[1] * r, c[2] * g, c[3] * b, c[4])
        end
    end
end
InkColor()
R.OnMix(function() InkColor() end)

-- The quill with its nib at x, y (shares of the painting)
function D.PlaceQuill(x, y)
    local W, H = R.Size()
    local qw, qh = Q.quill.w * W, Q.quill.h * H
    quill:SetSize(qw, qh)
    quill:ClearAllPoints()
    quill:SetPoint("TOPLEFT", R.frame, "TOPLEFT", x * W - Q.tip[1] * qw, -(y * H - Q.tip[2] * qh))
    D.nib = { x, y }
end

-- The writing at `t` seconds: the nib and the ink behind it
function D.Show(t)
    local x, y, row, f, ink = D.Pose(t)
    D.Ink(row, f, ink)
    D.PlaceQuill(x, y)
end

-- the writing, as a looping group on the quill (one loop a second), so
-- the self-check sees it play; page after page while the run records
local function Tick(_, elapsed)
    D.t = (D.t + (elapsed or 0)) % D.cycle
    D.Show(D.t)
end
do
    if quill.CreateAnimationGroup then
        local ok = pcall(function()
            local ag = quill:CreateAnimationGroup()
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(1)
            a:SetToAlpha(1)
            a:SetDuration(1)
            ag:SetLooping("REPEAT")
            ag:SetScript("OnUpdate", Tick)
            D.ag = ag
        end)
        if not ok then D.ag = nil end
    end
    if D.ag then ns.WatchLoop(D.ag, "desk quill writing") end
end

-- Pictures that cover the whole room (the shelf close-up) hide the quill
-- and its patch too (0.8.3 fix; they now lie under them anyway)
D.covers = {}
local function Covered()
    for _, f in ipairs(D.covers) do
        if f:IsShown() then return true end
    end
    return false
end
function D.HideUnder(frame)
    table.insert(D.covers, frame)
    local function Again() if UI.QuillState then D.Sync(UI.QuillState()) end end
    frame:HookScript("OnShow", Again)
    frame:HookScript("OnHide", Again)
end

-- Writing, resting on the page or in the inkwell: called with the quill's
-- state. A new run starts a fresh page; a pause keeps the page as it is.
function D.Sync(state)
    local recording = state == "recording"
    if recording then
        local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
        local key = run and (run.startTime or run)
        if key ~= D.run then
            D.run = key
            D.t = 0
        end
    end
    local covered = Covered()
    local out = recording and UI.frame:IsShown() and not covered
    local M = UI.roomMotion
    local moving = out and M and M.moving and D.ag ~= nil
    if out and not moving then D.t = D.total end
    local was = D.state
    D.state = out and (moving and "writing" or "written") or (recording and covered and "covered") or "inkwell"
    patch:SetShown(out)
    quill:SetShown(out)
    -- while it is out, the inkwell's spot catches no light under the mouse
    -- nor by itself as a hint (its light is the painting's own quill,
    -- which would glow again around the inkwell)
    if UI.quill then
        R.Unlit(UI.quill, out, true)
        if UI.quill.tag then
            -- (1.1.1: its Record tag is faint while the quill is out; how
            -- much of it shows is the room's labels' say, UI_RoomHints)
            UI.quill.tag.dim = out and 0.45 or nil
            if R.SyncTag then R.SyncTag(UI.quill.tag, 0.2) else UI.quill.tag:SetAlpha(out and 0.45 or 1) end
        end
    end
    if moving then
        if not D.ag:IsPlaying() then D.ag:Play() end
    elseif D.ag and D.ag:IsPlaying() then
        D.ag:Stop()
    end
    -- (the ink stays when the quill goes back; it shows how far it got)
    D.Show(D.t)
    if D.state ~= was then
        ns.Debug("ui", "desk quill: " .. (D.state == "inkwell" and "in the inkwell"
            or D.state == "writing" and "writing on the ledger"
            or D.state == "covered" and "hidden under the shelf close-up"
            or "resting on the ledger, lines written"))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("desk quill", D.state) end
    end
end

-- (the ink and the quill are placed by points, so they follow a resize)
UI.AddReflow(function() D.Show(D.t) end)
R.OnLight(function() if UI.QuillState then D.Sync(UI.QuillState()) end end)
ns.Listen("setting", function(key)
    if (key == "bookMotion" or key == "roomMotion") and UI.QuillState then D.Sync(UI.QuillState()) end
end)
UI.frame:HookScript("OnShow", function() if UI.QuillState then D.Sync(UI.QuillState()) end end)
UI.frame:HookScript("OnHide", function() if UI.QuillState then D.Sync(UI.QuillState()) end end)
