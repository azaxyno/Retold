local ADDON_NAME, ns = ...
-- =========================================================
-- TURNING THE CHAPTER BOOK'S PAGES (0.8.1 part 4; 1.4.0: the bent sheet,
-- the drawn frames and the page taken by its edge are gone: the book
-- always sits on the open spread now, where pages turn at once). What is
-- left is the way a page is asked to turn: the arrows and the contents
-- call K.Turn and K.GoTo, a click on a page or the mouse wheel over it
-- turns it, and K.Show lays the spread of the page asked for.
-- =========================================================
local UI = ns.UI
local B = UI.storyBook
local K = UI.book

do
    -- 0.8.1 last test: a click anywhere on a page turns it, the left page
    -- back and the right page on (one page: on). What lies on a page and
    -- takes clicks of its own (a name, a boss, the party picture) keeps them.
    for side, p in ipairs(K.pages) do
        p:EnableMouse(true)
        if p.EnableMouseWheel then p:EnableMouseWheel(true) end
        p:SetScript("OnMouseWheel", function(_, delta) K.Wheel(delta) end)
        p:SetScript("OnMouseUp", function(self, button)
            if button ~= "LeftButton" and button ~= nil then return end
            if self.IsMouseOver and not self:IsMouseOver() then return end
            K.Turn((side == 1 and not K.single) and -1 or 1)
        end)
    end
end

-- =========================================================
-- Turning
-- =========================================================
-- Turns to the spread of page `n`; dir 1 forward, -1 back
function K.Show(n, dir)
    local target = K.SpreadOf(n)
    if target == K.at then return end
    -- a cover still moving finishes at once
    K.Settle()
    dir = dir or (target > K.at and 1 or -1)
    B.Sound("IG_ABILITY_PAGE_TURN")
    K.at = target
    K.Render()
end

function K.Turn(d)
    if not K.list then return end
    if K.menu then K.menu:Hide() end
    if B.ClosePopups then B.ClosePopups() end
    -- a closed book opens; past the first or last pages it closes
    if K.state == "FRONT" then if d > 0 then K.OpenCover("FRONT") end return end
    if K.state == "BACK" then if d < 0 then K.OpenCover("BACK") end return end
    local step = K.single and 1 or 2
    local target = K.at + d * step
    if target < 1 then return K.CloseCover("FRONT") end
    if target > #K.list then return K.CloseCover("BACK") end
    K.Show(target, d)
end

function K.GoTo(n)
    if K.menu then K.menu:Hide() end
    if B.ClosePopups then B.ClosePopups() end
    if K.state ~= "OPEN" then return K.ShowOpen(n) end
    K.Show(n)
end

-- The wheel is never ignored
function K.Wheel(delta)
    K.Turn(delta < 0 and 1 or -1)
end
