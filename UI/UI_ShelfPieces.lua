local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE UNFINISHED BOOKS (1.0): one piece for each recording that has no
-- story yet, on the lowest board of the study's bookcase (and the same
-- pieces in the Library's Unfinished tab, UI_ShelfBooks.lua).
--  * how long it ran picks the piece: a rolled scroll for one short
--    evening, then a tied bundle of one, two or three books;
--  * how old it is dims it: a little after some days, dusty grey after
--    some weeks;
--  * the recording still going stands first, with a loose page on top
--    and the quill's red ribbon; the page lifts in the fire's draught
--    now and then (only with Animations and Room motion on);
--  * past four pieces (or a full board) a paper tag says "+N"; a click on
--    it opens the Library's Unfinished tab.
-- Every piece lies along the board in the bookcase's perspective (its
-- foot along the board, its top toward the vanishing point), in the
-- shade of the board above and the room's night, with a contact shadow.
-- Pointing names the place and day; a click opens it in the Journal.
-- Which pictures and sizes: theme `unfinished` (UI_StudyTheme.lua).
-- =========================================================
local S = UI.shelf
local R = UI.room
local T = UI.ROOM_THEME
local UF = T.unfinished
local B = UI.storyBook
local U = { pieces = {} }
UI.unfinished = U

local GOLD = "|cffffd100"

-- How many days ago a recording last recorded
local function AgeDays(adv)
    local t = tonumber(adv.endTime) or tonumber(adv.lastSeen) or tonumber(adv.startTime)
    if not t or not time then return 0 end
    return math.max(0, (time() - t) / 86400)
end

-- Which piece a recording is: { key, def (the theme's piece), tint (its
-- age), age (1 to 3), live }
function U.PieceOf(adv, live)
    local mins = ((ns.GetRunDuration and ns.GetRunDuration(adv)) or 0) / 60
    local key
    if mins < UF.scroll then key = "scroll"
    elseif mins < UF.bundles[1] then key = "bundle1"
    elseif mins < UF.bundles[2] then key = "bundle2"
    else key = "bundle3" end
    local A = UF.age
    local days = live and 0 or AgeDays(adv)
    local step = (days < A.days[1] and 1) or (days < A.days[2] and 2) or 3
    return { key = key, def = UF.pieces[key], tint = A.tints[step], age = step, live = live and true or nil }
end

-- The Library's picture of a recording: its file, its age's tint, its
-- width as a share of the widest piece and its height over its width
function U.ForLibrary(adv)
    local pc = U.PieceOf(adv)
    local widest = 0
    for _, p in pairs(UF.pieces) do widest = math.max(widest, p.w) end
    return pc.def.file, pc.tint, pc.def.w / math.max(0.001, widest), pc.def.aspect
end

-- =========================================================
-- A piece on the board
-- =========================================================
local function Tip(self)
    local adv = self.adv
    if not adv then return end
    local place = adv.instanceName or adv.zone or ""
    UI.Tooltip(self, GOLD .. tostring(adv.title or "Adventure") .. "|r",
        (place ~= "" and (place .. "  -  ") or "") .. (adv.dateStr or adv.startDate or adv.date or ""),
        self.live and "|cffd7c4a3Still being recorded.|r" or "|cffd7c4a3No story yet.|r",
        self.live and "|cff8f9ba8Click: open it in the Journal.|r"
            or "|cff8f9ba8Click: open it in the Journal and create its story.|r")
end

local function MakePiece()
    local b = CreateFrame("Button", nil, S.frame)
    b.tipAnchor = "ANCHOR_RIGHT"
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints(b)
    R.Steady(b.tex)
    R.Shade(b.tex, "bookcase")
    R.Ground(b, "piece")
    b.shine = b:CreateTexture(nil, "BACKGROUND", nil, -6)
    b.shine:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.shine:SetTexture(T.ground.file)
    b.shine:SetBlendMode("ADD")
    b.shine:SetVertexColor(1, 0.86, 0.48, 0.55)
    b.shine:Hide()
    -- the recording still going: the quill's ribbon down its front and a
    -- loose page on top (its own frame, so the draught can lift it)
    b.ribbon = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.ribbon:SetTexture(UF.ribbon.file)
    R.Steady(b.ribbon)
    R.Shade(b.ribbon, "bookcase")
    R.Tint(b.ribbon, UF.ribbon.tint[1], UF.ribbon.tint[2], UF.ribbon.tint[3])
    b.ribbon:Hide()
    b.leafFrame = CreateFrame("Frame", nil, b)
    b.leaf = b.leafFrame:CreateTexture(nil, "ARTWORK", nil, 3)
    b.leaf:SetAllPoints(b.leafFrame)
    b.leaf:SetTexture(UF.leaf.file)
    R.Steady(b.leaf)
    R.Shade(b.leaf, "bookcase")
    R.Tint(b.leaf, UF.leaf.tint[1], UF.leaf.tint[2], UF.leaf.tint[3])
    b.leafFrame:Hide()
    b:SetScript("OnEnter", function(self)
        S.Lift(self, math.max(2, 3 * R.Unit()))
        if self.restTint then R.Tint(self.tex, math.min(1, self.restTint[1] * 1.24), math.min(1, self.restTint[2] * 1.18), math.min(1, self.restTint[3] * 1.06)) end
        self.shine:Show()
        if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
        U.hovering = true
        Tip(self)
    end)
    b:SetScript("OnLeave", function(self)
        S.Lift(self, 0)
        if self.restTint then R.Tint(self.tex, self.restTint[1], self.restTint[2], self.restTint[3]) end
        self.shine:Hide()
        if ResetCursor then pcall(ResetCursor) end
        U.hovering = nil
        UI.HideTooltip()
    end)
    b:SetScript("OnHide", function(self)
        if self.restTint then R.Tint(self.tex, self.restTint[1], self.restTint[2], self.restTint[3]) end
        self.shine:Hide()
        if ResetCursor then pcall(ResetCursor) end
    end)
    b:SetScript("OnClick", function(self)
        UI.HideTooltip()
        if self.adv and UI.OpenRecording then UI.OpenRecording(self.adv.id) end
    end)
    return b
end

local function MakeTag()
    local b = CreateFrame("Button", nil, S.frame)
    b.tipAnchor = "ANCHOR_RIGHT"
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints(b)
    b.tex:SetTexture(UF.tag.file)
    R.Steady(b.tex)
    R.Shade(b.tex, "bookcase")
    R.Tint(b.tex, UF.tint[1], UF.tint[2], UF.tint[3])
    R.Ground(b, "lying")
    b.shine = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.shine:SetAllPoints(b)
    b.shine:SetTexture(UF.tag.file)
    b.shine:SetBlendMode("ADD")
    b.shine:SetVertexColor(1, 0.86, 0.48, 0.32)
    b.shine:Hide()
    local N = UF.tag.number
    b.fs = b:CreateFontString(nil, "OVERLAY")
    pcall(b.fs.SetFont, b.fs, UI.GOLD_FONT or "Fonts\\FRIZQT__.TTF", N.size, "")
    b.fs:SetTextColor(N.ink[1], N.ink[2], N.ink[3])
    b.fs:SetShadowOffset(0, 0)
    b:SetScript("OnEnter", function(self)
        S.Lift(self, math.max(2, 3 * R.Unit()))
        self.shine:Show()
        if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
        UI.Tooltip(self, GOLD .. self.more .. " more unfinished " .. (self.more == 1 and "book" or "books") .. "|r",
            "|cff8f9ba8Click: see them all in the Journal.|r")
    end)
    b:SetScript("OnLeave", function(self)
        S.Lift(self, 0)
        self.shine:Hide()
        if ResetCursor then pcall(ResetCursor) end
        UI.HideTooltip()
    end)
    b:SetScript("OnHide", function(self)
        self.shine:Hide()
        if ResetCursor then pcall(ResetCursor) end
    end)
    b:SetScript("OnClick", function()
        UI.HideTooltip()
        -- (1.0.0a, the author: they are no Library shelf; the Journal lists them)
        if UI.ShowSection then UI.ShowSection("ADVENTURES") end
    end)
    return b
end

-- Puts `b` (w x h pixels) with its left foot at `left`, `floor` (pixels
-- from the painting's left and top) along a board falling `slope` pixels
-- a pixel to the right: its foot along the board, its top toward the
-- vanishing point. Returns how far (pixels, up is +) its top right and
-- bottom right corners moved, and true when it is slanted.
local function Lay(b, left, floor, w, h, slope, texes)
    b:SetSize(math.max(1, w), math.max(1, h))
    b.px, b.py = left, -floor
    S.Lift(b, 0)
    return 0, 0, false
end

function U.HideAll()
    for _, b in ipairs(U.pieces) do
        b:Hide()
        b.adv, b.live = nil, nil
    end
    if U.tag then U.tag:Hide() end
    if U.draught then pcall(U.draught.Stop, U.draught) end
    U.leafOwner = nil
end

-- The recording still going: the ribbon and the loose page on its piece
local function DressLive(b, sw, sh, slope, top, foot)
    local L, Rb = UF.leaf, UF.ribbon
    -- (how much higher the piece's foot is `x` pixels along it)
    local function Up(x) return foot * x / math.max(1, sw) end
    local rw, rh = sw * Rb.w, sh * Rb.h
    local rx = sw * Rb.x
    b.ribbon:ClearAllPoints()
    b.ribbon:SetSize(math.max(1, rw), math.max(1, rh))
    b.ribbon:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", rx, sh * 0.06 + Up(rx + rw / 2))
    b.ribbon:Show()
    local lw = sw * L.w
    local lh = lw * L.aspect
    local lx = sw * L.at[1]
    -- (its foot sinks into the piece's top by `at[2]` of the piece)
    local ly = sh * (1 - L.at[2]) + Up(lx) + (top - foot) * lx / math.max(1, sw) * (1 - L.at[2])
    b.leafFrame:ClearAllPoints()
    b.leafFrame:SetSize(math.max(1, lw), math.max(1, lh))
    b.leafFrame:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", lx, ly)
    b.leafFrame:Show()
    U.leafOwner = b
end

-- Stands the unfinished books on `board` (the live recording first, then
-- `waiting`, newest first). Returns how many pieces stand and how many
-- of them are in the bookcase's perspective.
function U.Stand(board, waiting)
    local W, H = R.Size()
    local u = R.Unit()
    local list = {}
    local live = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if live then list[1] = { adv = live, live = true } end
    for _, adv in ipairs(waiting or {}) do list[#list + 1] = { adv = adv } end
    local n, slanted, x = 0, 0, board.lead or 0
    local kinds = {}
    for i, it in ipairs(list) do
        local pc = U.PieceOf(it.adv, it.live)
        local d = S.Depth(board, x)
        local w = pc.def.w * d
        local rest = #list - i
        local need = x + w + (rest > 0 and (UF.gap + UF.tag.w) * d or 0)
        if i > UF.most or need > board[3] then break end
        n = n + 1
        local b = U.pieces[n] or MakePiece()
        U.pieces[n] = b
        b.adv, b.live = it.adv, it.live
        b.tex:SetTexture(pc.def.file)
        b.restTint = { UF.tint[1] * pc.tint[1], UF.tint[2] * pc.tint[2], UF.tint[3] * pc.tint[3] }
        R.Tint(b.tex, b.restTint[1], b.restTint[2], b.restTint[3])
        local sw, sh = w * W, w * W * pc.def.aspect
        b.shine:SetSize(math.max(1, sw * 1.45), math.max(1, sh * 1.45))
        local floor = S.BoardY(board, x) * H
        local slope = (S.BoardY(board, x + w) - S.BoardY(board, x)) * H / math.max(1, sw)
        local top, foot, on = Lay(b, (board[1] + x) * W, floor, sw, sh, slope, { b.tex })
        if on then slanted = slanted + 1 end
        if it.live then
            DressLive(b, sw, sh, slope, top, foot)
        else
            b.ribbon:Hide()
            b.leafFrame:Hide()
        end
        b:Show()
        kinds[#kinds + 1] = pc.key .. (pc.age > 1 and (pc.age == 2 and " dim" or " dusty") or "") .. (it.live and " live" or "")
        -- (no two rows alike: each gap a little off, by its recording)
        local nudge = (((B.Hash(it.adv.id) % 5) - 2) / 2) * UF.nudge
        x = x + w + (UF.gap + nudge) * d
    end
    -- the rest: a paper tag with how many more
    local more = #list - n
    if more > 0 then
        U.tag = U.tag or MakeTag()
        local t = U.tag
        local d = S.Depth(board, x)
        local tw = UF.tag.w * d * W
        local th = tw * UF.tag.aspect
        local floor = S.BoardY(board, x) * H
        local slope = (S.BoardY(board, x + UF.tag.w * d) - S.BoardY(board, x)) * H / math.max(1, tw)
        local top, foot = Lay(t, (board[1] + x) * W, floor, tw, th, slope, { t.tex, t.shine })
        local N = UF.tag.number
        t.more = more
        pcall(t.fs.SetFont, t.fs, UI.GOLD_FONT or "Fonts\\FRIZQT__.TTF", math.max(6, math.floor(N.size * u * d + 0.5)), "")
        t.fs:SetText("+" .. more)
        -- (where the number sits moves up with the slanted tag's right side)
        local up = (foot * N.at[2] + top * (1 - N.at[2])) * N.at[1]
        t.fs:ClearAllPoints()
        t.fs:SetPoint("CENTER", t, "TOPLEFT", N.at[1] * tw, -N.at[2] * th + up)
        if B.canRotate and t.fs.SetRotation then
            pcall(t.fs.SetRotation, t.fs, math.rad(N.turn) + math.atan(-slope))
        end
        t:Show()
        kinds[#kinds + 1] = "+" .. more
    end
    local note = (#kinds > 0) and table.concat(kinds, ", ") or "none"
    if note ~= U.note then
        U.note = note
        ns.Debug("ui", "unfinished books on the board: " .. note)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("unfinished books", note) end
    end
    return n, slanted
end

-- =========================================================
-- The loose page in the fire's draught
-- =========================================================
local function Draught()
    if U.draught then return U.draught end
    local owner = U.leafOwner and U.leafOwner.leafFrame
    if not owner or not owner.CreateAnimationGroup then return nil end
    local ok, ag = pcall(owner.CreateAnimationGroup, owner)
    if not ok or not ag then return nil end
    local D = UF.draught
    ag.up = ag:CreateAnimation("Translation")
    ag.up:SetTarget(owner)
    ag.up:SetDuration(D.up)
    ag.up:SetOrder(1)
    pcall(ag.up.SetSmoothing, ag.up, "IN_OUT")
    ag.down = ag:CreateAnimation("Translation")
    ag.down:SetTarget(owner)
    ag.down:SetDuration(D.down)
    ag.down:SetOrder(2)
    pcall(ag.down.SetSmoothing, ag.down, "IN_OUT")
    ag.owner = owner
    ns.WatchAnim(ag, "unfinished page draught")
    U.draught = ag
    return ag
end

do
    local tick = CreateFrame("Frame", nil, UI.frame)
    local acc, last, wait = 0, nil, nil
    local function NextWait()
        local e = UF.draught.every
        return e[1] + math.random() * math.max(0, e[2] - e[1])
    end
    tick:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.5 then return end
        acc = 0
        local now = GetTime and GetTime() or 0
        last = last or now
        wait = wait or NextWait()
        if now - last < wait then return end
        local b = U.leafOwner
        if not (b and b:IsVisible() and b.leafFrame:IsVisible()) or U.hovering then return end
        local M = UI.roomMotion
        if not (M and M.On and M.On()) or (M.Resting and M.Resting()) then return end
        if ns.state and ns.state.section ~= "BOOK" then return end
        last, wait = now, nil
        local ag = Draught()
        -- (the group belongs to the page it was made on: the live piece is
        -- always the first, so it is the same page)
        if not ag or ag.owner ~= b.leafFrame or ag:IsPlaying() then return end
        local lift = UF.draught.lift * R.Unit()
        ag.up:SetOffset(0, lift)
        ag.down:SetOffset(0, -lift)
        ag:Play()
        ns.Debug("ui", "unfinished books: the loose page lifts in the draught")
    end)
    U.tick = tick
end

-- a recording starts, pauses or ends: the board changes
ns.Listen("runChanged", function()
    if UI.frame:IsShown() and S.frame and S.frame:IsShown() and S.Refresh then S.Refresh() end
end)

-- (Build 6A: the bookcase stands straight; the slant left with UI_ShelfSlant.lua)
-- Stands a book with its left foot at `left`, `floor` (pixels from the
-- painting's left and top). Leaning left by `a`: its top rests on the
-- book before it and its lower left corner on the board (the upright
-- frame is placed round the turned book's middle).
function S.Stand(b, left, floor, bw, bh, a)
    if a ~= 0 then
        local cx = left + bw / 2 * math.cos(a) + bh / 2 * math.sin(a)
        local cy = floor - (bw / 2 * math.sin(a) + bh / 2 * math.cos(a))
        b.px = cx - bw / 2
        b.py = -(cy + bh / 2)
    else
        b.px = left
        b.py = -floor
    end
    b.lean = a
    b:SetAlpha(1)
    S.Lift(b, 0)
end
