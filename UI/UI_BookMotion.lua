local ADDON_NAME, ns = ...
-- =========================================================
-- THE PAGE TURN (0.8.1 part 4). A page turns as a sheet of paper bent
-- over the spine (UI_BookBend.lua). The words never bend and old and
-- new words are never seen together:
--   1. a plain page fades in over the page that will turn, so its words
--      leave it (T.flat);
--   2. the page under it is written, the plain page becomes the sheet
--      and the sheet goes over, showing the new page as it lifts and
--      covering the old one where it comes down;
--   3. it lands as a plain page again, the page under it is written and
--      the plain page fades away: the words appear where it landed.
-- One page (a narrow window): the sheet turns away over the left edge,
-- or comes back from it.
-- A jump of several spreads (Contents, a chapter) riffles up to three
-- sheets. A page can also be taken by its outer edge: it follows the
-- mouse, and goes over or falls back when let go (a click on the edge
-- turns it). A sheet is turned by a corner, which leads the rest of it:
-- the bottom one, or the top one of a page taken by the upper half of
-- its edge.
-- Everything moves from one clock, T.Step, run by a frame's OnUpdate
-- while a turn lasts; each turn is told to the self-check by name
-- ("page turn (bent live)", "page dragged (drawn frames)").
-- =========================================================
local UI = ns.UI
local B = UI.storyBook
local K = UI.book
local BT = UI.BOOK_THEME
local TT = BT.turn

local T = { sheets = {}, zones = {} }
K.turn = T

-- frame levels over the book's own: the plain page lies over a page and
-- all it holds (a party scene's buttons reach 37), under the
-- arrows (39); the sheets fly over those (40 to 46)
local FLAT, SHEETS = 38, 43

do
    local tome = K.tome
    local level = tome:GetFrameLevel() or 1
    local flat = K.MakePage(FLAT)
    flat.under = flat:CreateTexture(nil, "BACKGROUND", nil, -8)
    flat.under:SetAllPoints(flat)
    flat.under:SetTexture(UI.SOLID_TEX)
    flat:Hide()
    T.flat = ns.WatchFrame(flat, "page lying plain")
    for i = 1, TT.riffle.max do T.sheets[i] = K.NewSheet() end
    ns.WatchFrame(T.sheets[1].frame, "turning page")
    local driver = CreateFrame("Frame", nil, tome)
    driver:Hide()
    -- (a step that throws ends the turn, and the page is drawn a simpler
    -- way from then on: T.Failed)
    driver:SetScript("OnUpdate", function()
        local ok, err = pcall(T.Step, GetTime())
        if not ok then T.Failed(err) end
    end)
    T.driver = driver

    -- a page's outer edge can be taken with the mouse
    for side = 1, 2 do
        local z = CreateFrame("Frame", nil, tome)
        z:SetFrameLevel(level + 9)
        z:EnableMouse(true)
        z:EnableMouseWheel(true)
        z:SetScript("OnMouseWheel", function(_, delta) K.Wheel(delta) end)
        z.light = z:CreateTexture(nil, "OVERLAY")
        z.light:SetAllPoints(z)
        z.light:SetTexture(UI.SOLID_TEX)
        if z.light.SetBlendMode then z.light:SetBlendMode("ADD") end
        z.light:SetAlpha(0)
        z:SetScript("OnEnter", function(self) self.light:SetAlpha(0.07) end)
        z:SetScript("OnLeave", function(self) self.light:SetAlpha(0) end)
        z:SetScript("OnMouseDown", function(_, button)
            if button == "LeftButton" or button == nil then T.Grab(side == 2 and 1 or -1) end
        end)
        z:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" or button == nil then T.LetGo() end
        end)
        T.zones[side] = z
    end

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

-- The edges that can be taken: the left page's left and the right
-- page's right (K.Layout)
function K.PlaceTurnZones()
    local w = TT.drag.zone
    local l = K.pages[1]
    local r = K.single and l or K.pages[2]
    local zl, zr = T.zones[1], T.zones[2]
    zl:ClearAllPoints()
    zl:SetPoint("TOPLEFT", l, "TOPLEFT", 0, 0)
    zl:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", 0, 0)
    zl:SetWidth(w)
    zr:ClearAllPoints()
    zr:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
    zr:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
    zr:SetWidth(w)
end

-- The plain page over the page of `side`, at `alpha`
local function LayFlat(side, alpha)
    local flat = T.flat
    local right = side == 2 and not K.single
    flat:ClearAllPoints()
    flat:SetAllPoints(K.pages[K.single and 1 or side])
    K.Paper(flat.bg, right)
    local tone = K.Style().tone or 1
    flat.under:SetVertexColor(0.62 * tone, 0.55 * tone, 0.42 * tone, 1)
    -- the fold's shadow as on the page under it (K.Layout)
    if right or K.single then flat.light:SetTexCoord(0, 1, 0, 1) else flat.light:SetTexCoord(1, 0, 0, 1) end
    -- (1.0: as strong as on that page: the thick book's ledger has its own fold)
    local under = K.pages[K.single and 1 or side].light
    flat.light:SetAlpha(under and under.GetAlpha and under:GetAlpha() or (K.single and 0.6 or 1))
    flat.num:SetText("")
    flat:SetAlpha(alpha)
    flat:Show()
end

-- Said once a session (and again when the way changes): how the page
-- is drawn on this client, for the debug log and the self-check
local said, cornersRead
local function Say()
    local how = K.TurnSaid()
    if said == how then return end
    said = how
    if ns.Debug then ns.Debug("ui", "page turn: " .. how) end
    if ns.SelfCheckNote then ns.SelfCheckNote("pageTurn", how) end
end
-- ... and whether a moved corner stayed moved (read back once from a
-- lifted strip)
local function ReadCorners(sheet)
    if cornersRead or sheet.mode ~= "BEND" then return end
    local tex = sheet.strips[#sheet.strips]
    if not (tex and tex.GetVertexOffset and sheet.m and sheet.m.z[#sheet.strips] > 0.2) then return end
    cornersRead = true
    local ok, _, y = pcall(tex.GetVertexOffset, tex, 1)
    y = ok and tonumber(y) or nil
    local held = y and y > 1
    local text = held and string.format("held (read back %.1f)", y) or ("not read back (" .. tostring(y) .. ")")
    if ns.Debug then ns.Debug("ui", "page turn: a moved corner " .. text) end
    if ns.SelfCheckNote then ns.SelfCheckNote("pageTurnCorners", held and true or text) end
end

-- =========================================================
-- A turn, as a plan
-- =========================================================
-- From the spread of oldAt to that of newAt; dir 1 forward, -1 back.
-- The sheet's moments run from t0 to t1 (one page: half the way, over
-- the left edge). from: the page the sheet lifts off; to: where it lands.
local function NewPlan(oldAt, newAt, dir, drag)
    local single = K.single and true or false
    local step = single and 1 or 2
    local p = {
        dir = dir, oldAt = oldAt, newAt = newAt, single = single, drag = drag and true or false,
        from = single and 1 or (dir > 0 and 2 or 1),
        to = single and 1 or (dir > 0 and 1 or 2),
        t0 = (single and dir < 0) and 0.5 or 0,
        t1 = single and (dir > 0 and 0.5 or 0) or 1,
        back = (not single) and dir < 0,
        -- the words leave before the sheet lifts, and come where it lands
        -- (one page: a sheet turning away uncovers the new page by
        -- itself; one coming back covers the old)
        hasIn = not (single and dir < 0),
        hasOut = not (single and dir > 0),
        fly = TT.time * (single and 0.6 or 1),
        n = 1,
    }
    if not drag then
        p.n = math.max(1, math.min(TT.riffle.max, math.floor(math.abs(newAt - oldAt) / step + 0.5)))
    end
    return p
end

-- Hides all that moves and tells the self-check how the turn went
local function Stop(plan, cut)
    T.plan = nil
    T.driver:Hide()
    T.flat:Hide()
    for _, s in ipairs(T.sheets) do s:Hide() end
    if plan and plan.clock and ns.AnimDone then
        local mode = T.sheets[1].mode == "BEND" and "bent live" or "drawn frames"
        ns.AnimDone(plan.clock, (plan.drag and "page dragged (" or "page turn (") .. mode .. ")", cut)
    end
end

local function Done(plan)
    Stop(plan)
    K.busy = nil
    K.Edges()
end

-- One sheet of the plan at the moment t
local function Place(plan, i, t)
    local sheet = T.sheets[i]
    -- (one page: the sheet thins away as it stands on the edge)
    local alpha = plan.single and math.max(0, math.min(1, (0.5 - t) / 0.1)) or 1
    -- of two sheets in the air, the one further on is above until they
    -- are over the top, and under after it
    local ahead = (t < 0.5) == (plan.t1 > plan.t0)
    sheet.frame:SetFrameLevel((K.tome:GetFrameLevel() or 1) + SHEETS + (ahead and -i or i))
    sheet:Set(t, plan.back, alpha, plan.lead)
    ReadCorners(sheet)
end

-- The page edges follow the turn: `part` of the way from the old spread
-- to the new
local function Edges(plan, part)
    K.Edges(plan.oldAt + (plan.newAt - plan.oldAt) * math.max(0, math.min(1, part)))
end

-- The words have left the page: the page under it is written and the
-- sheet takes the plain page's place
local function Lift(plan, now)
    if plan.hasIn then
        if plan.drag then
            -- (a page held by its edge may still fall back: only the
            -- page under it is drawn, the book stays where it was)
            K.DrawPage(plan.from, plan.newAt + ((not plan.single and plan.dir > 0) and 1 or 0))
        elseif plan.single then
            K.Render()
        else
            K.Render({ [plan.from] = true })
        end
    end
    T.flat:Hide()
    plan.phase = plan.drag and (plan.let and "let" or "drag") or "fly"
    plan.at, plan.last, plan.shown = now, now, plan.t0
end

-- The sheets are down: plain paper lies where they landed, the page
-- under it is written, and the paper fades
local function Land(plan, now)
    for _, s in ipairs(T.sheets) do s:Hide() end
    if plan.revert then
        -- a page let go too early lies on its own page again
        if not plan.hasIn then return Done(plan) end
        LayFlat(plan.from, 1)
        K.Render()
    elseif plan.hasOut then
        LayFlat(plan.to, 1)
        if plan.drag or plan.single then K.Render() else K.Render({ [plan.to] = true }) end
    else
        if plan.drag then K.Render() end
        return Done(plan)
    end
    plan.phase, plan.at = "out", now
end

local function Begin(plan)
    local now = GetTime()
    T.plan = plan
    plan.started, plan.clock = now, { rpcPlayAt = now }
    K.busy, K.busySince = true, now
    for i = 1, plan.n do
        T.sheets[i]:Dress()
        T.sheets[i].steps = 0
    end
    Say()
    if plan.hasIn then
        plan.phase, plan.at = "in", now
        LayFlat(plan.from, 0)
    else
        Lift(plan, now)
        Place(plan, 1, plan.t0)
    end
    T.driver:Show()
end

-- Where the mouse holds the sheet: the moment at which its outer edge
-- is under the cursor
local function MouseMoment(plan)
    local spine, _, W = K.TurnSpot()
    local scale = (K.tome.GetEffectiveScale and K.tome:GetEffectiveScale()) or 1
    if scale <= 0 then scale = 1 end
    local cx = (GetCursorPosition and select(1, GetCursorPosition()) or 0) / scale - (K.tome:GetLeft() or 0)
    local x = (cx - spine) / math.max(1, W)
    if plan.back then x = -x end
    local t = K.BendMoment(x)
    local lo, hi = math.min(plan.t0, plan.t1), math.max(plan.t0, plan.t1)
    return math.max(lo, math.min(hi, t))
end

-- A turn that threw an error is ended with its pages as they should be,
-- and never left half way: a bent page gives way to the drawn frames for
-- the rest of the session, and drawn frames to pages that change at once
function T.Failed(err)
    local bent = T.sheets[1].mode == "BEND"
    if ns.Debug then
        ns.Debug("error", "Retold page turn (" .. (bent and "bent live" or "drawn frames") .. ") failed: " .. tostring(err))
    end
    if bent then K.bend.failed = true else T.broken = true end
    pcall(K.Settle)
    K.busy = nil
end
local function Start(plan)
    local ok, err = pcall(Begin, plan)
    if not ok then T.Failed(err) end
end

-- =========================================================
-- The clock
-- =========================================================
function T.Step(now)
    local plan = T.plan
    if not plan then
        T.driver:Hide()
        return
    end
    now = now or GetTime()
    if plan.phase == "in" then
        local a = (now - plan.at) / TT.fadeIn
        if a < 1 then
            T.flat:SetAlpha(math.max(0, a))
            return
        end
        Lift(plan, now)
    end
    if plan.phase == "fly" then
        local landed, sum = 0, 0
        for i = 1, plan.n do
            local tau = (now - plan.at - (i - 1) * TT.riffle.gap) / plan.fly
            if tau >= 1 then
                T.sheets[i]:Hide()
                landed = landed + 1
                sum = sum + 1
            elseif tau < 0 then
                -- (still one of the pages lying under the first)
                T.sheets[i]:Hide()
            else
                Place(plan, i, plan.t0 + (plan.t1 - plan.t0) * tau)
                sum = sum + tau
            end
        end
        -- a sheet that came down lies as plain paper under those still
        -- in the air
        if landed > 0 and landed < plan.n and plan.hasOut and not T.flat:IsShown() then LayFlat(plan.to, 1) end
        Edges(plan, sum / plan.n)
        if landed == plan.n then Land(plan, now) end
    elseif plan.phase == "drag" or plan.phase == "let" then
        local dt = math.max(0, now - (plan.last or now))
        plan.last = now
        local range = math.abs(plan.t1 - plan.t0)
        if plan.phase == "drag" then
            if IsMouseButtonDown and IsMouseButtonDown("LeftButton") == false then
                T.LetGo()
            else
                -- the sheet follows the hand with a little weight
                local want = MouseMoment(plan)
                plan.shown = plan.shown + (want - plan.shown) * math.min(1, dt * 14)
            end
        end
        if plan.phase == "let" then
            local move = dt * range / plan.fly * 1.15
            if math.abs(plan.goal - plan.shown) <= move then plan.shown = plan.goal
            else plan.shown = plan.shown + (plan.goal > plan.shown and move or -move) end
        end
        Place(plan, 1, plan.shown)
        Edges(plan, range > 0 and math.abs(plan.shown - plan.t0) / range or 0)
        if plan.phase == "let" and plan.shown == plan.goal then Land(plan, now) end
    elseif plan.phase == "out" then
        local a = 1 - (now - plan.at) / TT.fadeOut
        if a > 0 then T.flat:SetAlpha(a) else Done(plan) end
    end
end

-- Stops a running turn (K.Settle then shows the pages as they should be)
function K.SettleLeaf()
    if T.plan then
        Stop(T.plan, true)
    else
        T.driver:Hide()
        T.flat:Hide()
        for _, s in ipairs(T.sheets) do s:Hide() end
    end
end

-- =========================================================
-- A page taken by its edge
-- =========================================================
function T.Grab(dir)
    T.click = nil
    if not (K.list and K.state == "OPEN") or UI.sizing then return end
    if K.busy then K.Settle() end
    local target = K.at + dir * (K.single and 1 or 2)
    -- past the first or last pages, or with animations off, a click on
    -- the edge is a click on the arrow
    if target < 1 or target > #K.list or not K.Motion() or T.broken then
        T.click = dir
        return
    end
    if B.ClosePopups then B.ClosePopups() end
    local plan = NewPlan(K.at, target, dir, true)
    local cx, cy = 0, 0
    if GetCursorPosition then cx, cy = GetCursorPosition() end
    plan.grabX = cx
    -- taken by the upper half of its edge, the sheet's top corner leads
    local scale = (K.tome.GetEffectiveScale and K.tome:GetEffectiveScale()) or 1
    local mid = ((K.tome:GetTop() or 0) + (K.tome:GetBottom() or 0)) / 2
    if scale > 0 and (cy or 0) / scale > mid then plan.lead = -1 end
    Start(plan)
end

function T.LetGo()
    if T.click then
        local dir = T.click
        T.click = nil
        return K.Turn(dir)
    end
    local plan = T.plan
    if not (plan and plan.drag) or plan.let then return end
    plan.let = true
    local now = GetTime()
    local cx = GetCursorPosition and select(1, GetCursorPosition()) or 0
    -- let go at once without moving: a click, the page turns
    local click = plan.phase == "in" or ((now - plan.started) < 0.3 and math.abs(cx - (plan.grabX or cx)) < 6)
    local range = math.abs(plan.t1 - plan.t0)
    local part = (plan.shown and range > 0) and math.abs(plan.shown - plan.t0) / range or 0
    if click or part >= TT.drag.over then
        plan.goal = plan.t1
        K.at = plan.newAt
        B.Sound("IG_ABILITY_PAGE_TURN")
    else
        plan.goal, plan.revert = plan.t0, true
    end
    if plan.phase == "drag" then plan.phase, plan.last = "let", now end
end

-- =========================================================
-- Turning
-- =========================================================
-- Turns to the spread of page `n`; dir 1 forward, -1 back
function K.Show(n, dir)
    local target = K.SpreadOf(n)
    if target == K.at then return end
    -- a turn still running finishes at once, then this one starts
    K.Settle()
    dir = dir or (target > K.at and 1 or -1)
    B.Sound("IG_ABILITY_PAGE_TURN")
    local old = K.at
    K.at = target
    if not K.Motion() or T.broken then
        K.Render()
        return
    end
    Start(NewPlan(old, target, dir))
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

-- The wheel is never ignored: a turn still moving is finished at once
function K.Wheel(delta)
    K.Turn(delta < 0 and 1 or -1)
end

-- the drawn sheet's picture is asked for when the book opens, so the
-- first turn already has it
K.frame:HookScript("OnShow", function()
    if K.TurnMode() == "FRAMES" then
        for _, s in ipairs(T.sheets) do s:Dress() end
    end
end)
