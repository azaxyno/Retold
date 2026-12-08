local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The mark quill (0.8.3): a small quill on screen, only while a run is
-- written (not paused) and the "markQuill" setting is on. A click marks
-- the moment (ns.MarkOwnMoment, Recording/Marks.lua); the quill dips once
-- to say so, with no chat line. Drag it where you like: its place is kept
-- (RetoldDB.markQuillPos). The Mark key and /retold mark do the same
-- with or without it. A right-click opens its menu: a tick for a picture
-- with each mark (markShot, off by default) and Hide the quill.
-- =========================================================
local q = CreateFrame("Button", "RetoldMarkQuill", UIParent)
UI.markQuill = q
ns.WatchFrame(q, "mark quill")
q:SetSize(34, 34)
q:SetPoint("CENTER", UIParent, "CENTER", 260, -160)
q:SetFrameStrata("MEDIUM")
q:SetMovable(true)
q:EnableMouse(true)
q:SetClampedToScreen(true)
q:RegisterForDrag("LeftButton")
q:RegisterForClicks("LeftButtonUp", "RightButtonUp")
q:Hide()

q.glow = q:CreateTexture(nil, "BACKGROUND")
q.glow:SetPoint("CENTER")
q.glow:SetSize(40, 40)
q.glow:SetTexture("Interface\\AddOns\\Retold\\Media\\Book\\ring.png")
q.glow:SetVertexColor(0.95, 0.80, 0.45, 0.35)
q.pen = q:CreateTexture(nil, "ARTWORK")
q.pen:SetAllPoints(q)
q.pen:SetTexture("Interface\\AddOns\\Retold\\Media\\Book\\icon-quill.png")

-- the dip: down a little and back, once per mark
if q.CreateAnimationGroup then
    pcall(function()
        local g = q:CreateAnimationGroup()
        local down = g:CreateAnimation("Translation")
        down:SetOffset(3, -6)
        down:SetDuration(0.12)
        down:SetOrder(1)
        local up = g:CreateAnimation("Translation")
        up:SetOffset(-3, 6)
        up:SetDuration(0.22)
        up:SetOrder(2)
        if up.SetSmoothing then up:SetSmoothing("OUT") end
        ns.WatchAnim(g, "mark quill dips")
        q.dip = g
    end)
end

local function Place()
    local p = RetoldDB and RetoldDB.markQuillPos
    if type(p) == "table" and p[1] then
        q:ClearAllPoints()
        q:SetPoint(p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
    end
end

q:SetScript("OnDragStart", q.StartMoving)
q:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint(1)
    if point and RetoldDB then
        RetoldDB.markQuillPos = { point, relPoint or point, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) }
    end
end)
-- The quill's own menu (right-click)
function UI.OpenMarkQuillMenu()
    UI.HideTooltip()
    return UI.OpenMenu(q, {
        { text = "Take a picture when I mark", check = ns.Get("markShot") == true,
          tipTitle = "Take a picture when I mark",
          tip = "Ticked: each moment you mark also takes a screenshot. Not ticked (default): no picture.",
          fn = function() return ns.Toggle("markShot") end },
        { text = "Hide the quill",
          tipTitle = "Hide the quill",
          tip = "The Mark key and /retold mark still mark. The book button's menu or Options > Recording shows it again.",
          fn = function() ns.Set("markQuill", false) end },
    }, { width = 210 })
end

q:SetScript("OnClick", function(_, button)
    if button == "RightButton" then UI.OpenMarkQuillMenu() return end
    if Retold_MarkMoment then Retold_MarkMoment() end
end)
q:SetScript("OnEnter", function(self)
    self.glow:SetVertexColor(0.95, 0.80, 0.45, 0.7)
    local run = ns.GetActiveAdventure()
    local own = run and select(1, ns.MarkCounts(run)) or 0
    UI.Tooltip(self, "|cffffd100Mark this moment|r",
        "Click when something happens: the last half minute becomes a scene in the book. Drag to move. Right-click to hide it or to take a picture with each mark.",
        own > 0 and (own .. (own == 1 and " moment" or " moments") .. " marked by you in this run.") or nil)
end)
q:SetScript("OnLeave", function(self)
    self.glow:SetVertexColor(0.95, 0.80, 0.45, 0.35)
    UI.HideTooltip()
end)

-- Shown only while a run is written and the setting is on
function UI.RefreshMarkQuill()
    local run = ns.GetActiveAdventure()
    local want = run and not run.paused and ns.Get("markQuill") ~= false
    if want then
        if not q:IsShown() then Place() end
        q:Show()
    else
        q:Hide()
    end
end

ns.Listen("runChanged", function() UI.RefreshMarkQuill() end)
ns.Listen("setting", function(key) if key == "markQuill" then UI.RefreshMarkQuill() end end)
ns.Listen("marked", function(mark)
    if mark and mark.own and q:IsShown() and q.dip then
        q.dip:Stop()
        q.dip:Play()
    end
end)
ns.On("PLAYER_LOGIN", function() UI.RefreshMarkQuill() end)
if ns.OnRun then
    ns.OnRun("started", function() UI.RefreshMarkQuill() end)
    ns.OnRun("resumed", function() UI.RefreshMarkQuill() end)
    ns.OnRun("ended", function() UI.RefreshMarkQuill() end)
end
