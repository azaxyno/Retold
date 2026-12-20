local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- ONE WARM SCROLL BAR FOR THE WHOLE ADDON (1.4, Build 3). The book's red
-- ribbon track with its brass caps and a brass bead to drag, in place of
-- the game's grey bar on a scroll frame.
--
--   UI.WarmScroll(scrollFrame, opts) -> bar
--     hides the game's own bar of a scroll frame made from a template
--     (ScrollBar, or <name>ScrollBar), lays the ribbon beside it and keeps
--     the bead where the scroll is; the wheel scrolls (opts.step units a
--     notch, default 40), the bead can be dragged, a click on the track
--     moves a view's worth. bar:Sync() places the bead again (called on
--     every scroll and size change by itself).
-- The two hand-built ribbons (UI_TaleStory.lua, UI_VolumeDesk.lua) stay as
-- they are; new screens call this.
-- =========================================================
local WS = {}
UI.warmScroll = WS
WS.ART = "Interface\\AddOns\\Retold\\Media\\Tale\\"
WS.W, WS.BEAD = { 14, 18 }, { 18, 24 }
WS.made = 0

local N = function(v) return tonumber(v) or 0 end

local function Tex(parent, file, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(WS.ART .. file)
    return t
end

local function GameBar(sc)
    local bar = sc.ScrollBar
    local name = sc.GetName and sc:GetName()
    if not bar and name then bar = _G[name .. "ScrollBar"] end
    return bar
end

function UI.WarmScroll(sc, opts)
    if not (sc and sc.GetVerticalScroll) then return nil end
    if sc.warmBar then return sc.warmBar end
    opts = opts or {}
    local step = opts.step or 40
    local game = GameBar(sc)
    if game then
        pcall(game.Hide, game)
        pcall(game.SetAlpha, game, 0)
        if game.HookScript then pcall(game.HookScript, game, "OnShow", function(self) self:Hide() end) end
    end
    local host = sc:GetParent() or sc
    local rib = CreateFrame("Button", nil, host)
    rib:SetPoint("TOPLEFT", sc, "TOPRIGHT", opts.gap or 6, -8)
    rib:SetPoint("BOTTOMLEFT", sc, "BOTTOMRIGHT", opts.gap or 6, 8)
    rib:SetWidth(WS.W[1])
    rib.track = Tex(rib, "scrollbar-ribbon.png")
    rib.track:SetAllPoints()
    rib.capUp = Tex(rib, "scrollbar-cap-up.png", "OVERLAY")
    rib.capUp:SetSize(WS.W[2], 21)
    rib.capUp:SetPoint("BOTTOM", rib, "TOP", 0, -6)
    rib.capDown = Tex(rib, "scrollbar-cap-down.png", "OVERLAY")
    rib.capDown:SetSize(WS.W[2], 21)
    rib.capDown:SetPoint("TOP", rib, "BOTTOM", 0, 6)
    local bead = CreateFrame("Button", nil, rib)
    bead:SetSize(WS.BEAD[1], WS.BEAD[2])
    bead.tex = Tex(bead, "scrollbar-bead.png", "OVERLAY")
    bead.tex:SetAllPoints()
    rib.bead = bead
    rib.game = game and "hidden" or "none"
    sc.warmBar = rib
    WS.made = WS.made + 1

    local function Range()
        local child = sc.GetScrollChild and sc:GetScrollChild()
        local r = sc.GetVerticalScrollRange and N(sc:GetVerticalScrollRange()) or 0
        if r <= 0 and child then r = math.max(0, N(child:GetHeight()) - N(sc:GetHeight())) end
        return r
    end
    function rib:Sync()
        local range = Range()
        self:SetShown(range > 2)
        local h = N(self:GetHeight()) - WS.BEAD[2]
        local v = range > 0 and math.min(1, N(sc:GetVerticalScroll()) / range) or 0
        bead:ClearAllPoints()
        bead:SetPoint("TOP", self, "TOP", 0, -v * math.max(0, h))
    end
    function rib:To(y)
        sc:SetVerticalScroll(math.max(0, math.min(Range(), y)))
        self:Sync()
    end
    sc:EnableMouseWheel(true)
    sc:SetScript("OnMouseWheel", function(_, d) rib:To(N(sc:GetVerticalScroll()) - (d or 0) * step) end)
    sc:HookScript("OnVerticalScroll", function() rib:Sync() end)
    sc:HookScript("OnScrollRangeChanged", function() rib:Sync() end)
    sc:HookScript("OnSizeChanged", function() rib:Sync() end)
    rib:RegisterForClicks("LeftButtonUp")
    rib:SetScript("OnClick", function(self)
        local _, cy = GetCursorPosition and GetCursorPosition()
        local sc2 = self:GetEffectiveScale() or 1
        local mid = bead:GetTop() and bead:GetBottom() and (bead:GetTop() + bead:GetBottom()) / 2
        if not (cy and mid) then return end
        local view = N(sc:GetHeight()) * 0.9
        self:To(N(sc:GetVerticalScroll()) + ((cy / sc2 > mid) and -view or view))
    end)
    bead:RegisterForDrag("LeftButton")
    bead:SetScript("OnDragStart", function(self) self.dragging = true end)
    bead:SetScript("OnDragStop", function(self) self.dragging = nil end)
    bead:SetScript("OnUpdate", function(self)
        if not self.dragging or not GetCursorPosition then return end
        local _, cy = GetCursorPosition()
        local s = rib:GetEffectiveScale() or 1
        local top, h = rib:GetTop(), N(rib:GetHeight()) - WS.BEAD[2]
        if not (top and cy) or h <= 0 then return end
        local v = math.max(0, math.min(1, (top - cy / s - WS.BEAD[2] / 2) / h))
        rib:To(v * Range())
    end)
    rib:Sync()
    -- (Build 6A) the named bars, so the proof says which windows carry one
    if opts.name then
        WS.names = WS.names or {}
        WS.names[#WS.names + 1] = tostring(opts.name)
    end
    if ns.SelfCheckNote then
        ns.SelfCheckNote("warm scroll", WS.made .. " made, the game's bar " .. rib.game
            .. (WS.names and (" (" .. table.concat(WS.names, ", ") .. ")") or ""))
    end
    return rib
end

-- the scroll frames made before this file loaded (UI.WarmScrollLater)
for _, q in ipairs(UI.warmQueue or {}) do pcall(UI.WarmScroll, q[1], q[2]) end
UI.warmQueue = nil
