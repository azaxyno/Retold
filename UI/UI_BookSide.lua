local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- BOOKS TURNED WITH THE BOOKCASE (0.8.2 fix, the author's 1 Dec look): the
-- bookcase is painted turned a little to the right (its right end is
-- farther away), and the books on it turn with it: beside each spine a
-- little of its left cover shows, running back into the case toward the
-- painting's second vanishing point (far off on the left, on the same
-- eye line as the first). A nearer book (on its left) covers the cover
-- of the one behind it, so only the part above a shorter neighbour and
-- in the gaps shows, as on a real shelf seen at an angle.
--
-- The covers are drawn on the bookcase's own frame, over the books'
-- shadows and under every spine: the leftmost (nearest) book's cover on
-- top. The look: UI_StudyTheme.lua
-- (`bookcase.side`); the picture: Dev/book/make_book_side.py.
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local R = UI.room
local T = UI.ROOM_THEME
local BS = T.bookcase.side

-- The second vanishing point (pixels from the painting's left and top),
-- where the lines running back into the bookcase meet; nil without the
-- first one
function S.DepthPoint()
    local vx, vy = S.Vanish()
    if not (vx and BS) then return nil end
    local W, H = R.Size()
    local VX, VY, CX, F = vx * W, vy * H, W / 2, W * BS.focal
    if VX <= CX then return nil end
    return CX - F * F / (VX - CX), VY
end

local function Make(b)
    local t = (b:GetParent() or S.frame):CreateTexture(nil, "BORDER")
    t:SetTexture(BS.file)
    R.Shade(t, "bookcase")
    t:Hide()
    b.side = t
    -- (the cover goes and comes back with its book)
    b:HookScript("OnHide", function(self) self.side:Hide() end)
    b:HookScript("OnShow", function(self) self.side:SetShown(self.sideOn == true) end)
    return t
end

-- The left cover of book `b` (`bw` x `bh` pixels, its left foot at
-- `left`, `floor` from the painting's left and top; the `k`th of its
-- row from the left) in its `spine`'s leather; hidden when `on` is
-- false. True when it shows.
function S.Side(b, k, left, floor, bw, bh, spine, on)
    local t = b.side or Make(b)
    local dx, dy = S.DepthPoint()
    local w = dx and (left - dx) * BS.depth or 0
    b.sideOn = (on and B.canSlant and spine and w >= 1) and true or false
    if not b.sideOn then
        t:Hide()
        return false
    end
    -- (nearer books over farther ones: 16 a layer, the first 16 on top)
    t:SetDrawLayer(k <= 16 and "ARTWORK" or "BORDER", 7 - ((k - 1) % 16))
    t:ClearAllPoints()
    t:SetPoint("TOPRIGHT", b, "TOPLEFT", 0.5, 0)
    t:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", 0.5, 0)
    t:SetWidth(w + 0.5)
    -- its far corners run back toward the second vanishing point
    pcall(t.SetVertexOffset, t, 1, 0, -(dy - (floor - bh)) * BS.depth)
    pcall(t.SetVertexOffset, t, 2, 0, -(dy - floor) * BS.depth)
    local c = spine.cover or spine.color or { 0.3, 0.2, 0.1 }
    R.Tint(t, c[1] * BS.tint, c[2] * BS.tint, c[3] * BS.tint)
    t:SetShown(b:IsShown())
    return true
end
