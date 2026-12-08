local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The bookcase (UI_Shelf.lua): dragging a book to another place among
-- the books or onto another shelf's board. The close-up shelf has its
-- own drop places (UI_ShelfClose.lua); the order is saved through the
-- shelf functions in Stories/Shelves.lua.
-- =========================================================
local S = UI.shelf
if not S then return end
local B = UI.storyBook
local R = UI.room
local BC = UI.ROOM_THEME.bookcase
local Lift = S.Lift

-- =========================================================
-- Drag and drop: a book goes where it is dropped, between two books or
-- on another shelf's board, and the shelves keep "Your order"
-- =========================================================
do
    local function Ghost()
        if S.ghost then return S.ghost end
        local g = CreateFrame("Frame", nil, UIParent)
        g:SetFrameStrata("TOOLTIP")
        g.tex = g:CreateTexture(nil, "ARTWORK")
        g.tex:SetAllPoints()
        g:SetScript("OnUpdate", function(self)
            if not GetCursorPosition then return end
            local x, y = GetCursorPosition()
            local sc = UIParent:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / sc, y / sc)
        end)
        g:Hide()
        S.ghost = g
        return g
    end

    -- Where the mouse is in the painting (shares of its width and height)
    local function CursorShare()
        if not GetCursorPosition then return nil end
        local cx, cy = GetCursorPosition()
        -- (over the close-up: shares of the shelf, which lies inset)
        local C = S.close
        local on = (C and C.frame and C.frame:IsShown()) and C.frame or R.frame
        local sc = on:GetEffectiveScale() or 1
        local left, top = on:GetLeft(), on:GetTop()
        local W, H
        if on == R.frame then W, H = R.Size() else W, H = C.Size() end
        if not (cx and cy and left and top) then return nil end
        return (cx / sc - left) / W, (top - cy / sc) / H
    end

    -- The row under a point and the place between its books; a point on
    -- no board gives nil
    function S.DropTarget(x, y)
        if not x then return nil end
        if S.close and S.close.frame:IsShown() then return S.close.DropTarget(x, y) end
        for _, row in ipairs(S.rows or {}) do
            local board = BC.boards[row.board]
            local at = S.BoardY(board, x - board[1])
            if x >= board[1] - 0.01 and x <= board[1] + board[3] + 0.01 and y >= at - board[4] and y <= at + 0.03 then
                -- before the first book whose middle is right of the point
                local k = #row.items + 1
                for n, bk in ipairs(row.books or {}) do
                    if x - board[1] < bk.at + bk.w / 2 then k = n break end
                end
                return row, row.from + k - 1
            end
        end
        return nil
    end

    function S.BeginDrag(b)
        if not b.open or b.open.kind ~= "story" or b.open.id == ns.EXAMPLE_ID then return end
        UI.HideTooltip()
        S.HideTag()
        UI.CloseMenu()
        local g = Ghost()
        g:SetSize(b:GetWidth() or 28, b:GetHeight() or 70)
        local st = ns.FindStory(b.open.id)
        g.tex:SetTexture(B.SpineOf(st).file)
        g:SetAlpha(0.9)
        g:Show()
        Lift(b, 0)
        b.shine:Hide()
        b:SetAlpha(0.3)
        if b.side then b.side:SetAlpha(0.3) end
        b.shadow:SetAlpha(0.3)
        S.dragging = b.open.id
    end

    -- x, y: where it was dropped (tests pass them; the game reads the mouse)
    function S.EndDrag(b, x, y)
        if S.ghost then S.ghost:Hide() end
        b:SetAlpha(1)
        if b.side then b.side:SetAlpha(1) end
        b.shadow:SetAlpha(1)
        local sid = S.dragging
        S.dragging = nil
        if not sid then return false end
        if not x then x, y = CursorShare() end
        local row, index = S.DropTarget(x, y)
        local st = ns.FindStory(sid)
        if not row or not st then return false end
        local from = ns.StoryShelf(st)
        -- dropped within its own shelf after itself: the gap it left closes
        if from == row.shelf.id and b.index and index > b.index then index = index - 1 end
        local ok, switched = ns.PlaceStory(sid, row.shelf.id, index)
        if not ok then return false end
        B.Sound("IG_ABILITY_PAGE_TURN")
        if from ~= row.shelf.id then UI.SetStatus("Moved to " .. row.shelf.name .. ".", "good")
        elseif switched then UI.SetStatus("Your shelves now keep your own order. Arrange by Where on the shelf up close brings the places back.", "good") end
        return true
    end
end
