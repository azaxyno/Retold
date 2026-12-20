local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE QUILL ON THE DESK (1.4 UI overhaul, wave 3, package 3B).
-- The quill lies on the desk (desk-quill-idle). While a run records it is
-- the inked quill (desk-quill-rec), with the run's time beside it in the
-- game's text and two small word buttons, "Mark" and "Stop"; paused it is
-- the idle quill and "Paused" (and "Stop").
-- The same facts and actions as today's quill (UI_Quill.lua): with no run
-- a click starts one (Retold_StartRun); while one runs a click opens
-- today's quill menu (UI.OpenQuillMenu), here under this quill. "Mark" and
-- "Stop" press that menu's own lines (Mark this moment; Stop..., which
-- asks first), so nothing is done twice and nothing new is done. Nothing
-- here is a protected call.
-- Self-check: "desk quill: idle|rec|paused".
-- =========================================================
local ST = UI.study
local D = ST and ST.desk_
if not D then return end

local QD = {}
D.quill = QD

local q = D.Station("quill", "desk-quill-idle", "Button")
q:RegisterForClicks("LeftButtonUp", "RightButtonUp")
QD.button = q
QD.idle = D.Paint(q, "desk-quill-idle", 0)
QD.rec = D.Paint(q, "desk-quill-rec", 1)
-- (hover: the quill showing now, idle or recording, laid over itself and
-- warmed; Pass 1e)
q.warm = ST.Warm(q, function() return QD.state == "rec" and QD.rec or QD.idle end, "quill",
    ST.WarmArt(function() return QD.state == "rec" and "desk-quill-rec" or "desk-quill-idle" end))

-- what the quill shows now: "idle", "rec" or "paused"
function QD.State()
    local run = ns.GetActiveAdventure and ns.GetActiveAdventure()
    if not run then return "idle", nil end
    return run.paused and "paused" or "rec", run
end

function QD.Elapsed(run)
    local secs = math.max(0, time() - (tonumber(run.startTime) or time()))
    return string.format("%d:%02d", math.floor(secs / 3600), math.floor(secs / 60) % 60)
end

-- the quill's menu (UI.OpenQuillMenu, UI_Quill.lua), laid under this
-- quill. With `capture`, the lines are only read, not shown.
function QD.Menu(capture)
    if not UI.OpenQuillMenu then return nil end
    local real = UI.OpenMenu
    local got
    if capture then UI.OpenMenu = function(_, items) got = items end end
    local ok, err = pcall(UI.OpenQuillMenu, q, { up = true })
    UI.OpenMenu = real
    if not capture then got = got or true end
    if not ok then ns.Debug("error", "desk quill menu: " .. tostring(err)) end
    return got
end

-- presses a line of today's menu by its first word ("Mark", "Stop")
function QD.Press(word)
    for _, it in ipairs(QD.Menu(true) or {}) do
        local text = ns.StripColors and ns.StripColors(tostring(it.text or "")) or tostring(it.text or "")
        if not it.head and text:find("^" .. word) then
            if it.disabled or not it.fn then return false end
            it.fn()
            QD.pressed = word
            return true
        end
    end
    return false
end

function QD.Click()
    if UI.HideTooltip then UI.HideTooltip() end
    local state = QD.State()
    if state == "idle" then
        if Retold_StartRun then Retold_StartRun() end
        QD.did = "start"
    else
        QD.Menu(false)
        QD.did = "menu"
    end
    if UI.RefreshQuill then UI.RefreshQuill() end
    QD.Sync()
end
q:SetScript("OnClick", function() QD.Click() end)
if UI.WatchClick then UI.WatchClick(q, "desk quill") end

-- the time and the two words, in a column right of the quill
local side = CreateFrame("Frame", nil, D.root)
side:SetFrameLevel(D.OVER)
if side.EnableMouse then side:EnableMouse(false) end
side:Hide()
ns.WatchFrame(side, "desk quill words")
QD.side = side
QD.time = UI.BookText(side, "OVERLAY", "body", 12)
QD.time:SetJustifyH("LEFT")
QD.time:SetWordWrap(false)
QD.time:SetTextColor(1.00, 0.90, 0.70)
QD.time:SetShadowColor(0, 0, 0, 0.9)
QD.time:SetShadowOffset(1, -1)

local function Word(label, word)
    local b = CreateFrame("Button", nil, side)
    b:SetFrameLevel(D.TOP)
    b:RegisterForClicks("LeftButtonUp")
    b.text = UI.BookText(b, "OVERLAY", "body", 12)
    b.text:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.text:SetTextColor(1.00, 0.82, 0.45)
    b.text:SetShadowColor(0, 0, 0, 0.9)
    b.text:SetShadowOffset(1, -1)
    b.text:SetText(label)
    -- (hover: the word itself brightens, no box; Pass 1e)
    b:SetScript("OnEnter", function() b.text:SetTextColor(1.00, 0.93, 0.72) end)
    b:SetScript("OnLeave", function() b.text:SetTextColor(1.00, 0.82, 0.45) end)
    b:SetScript("OnClick", function() QD.Press(word) QD.Sync() end)
    b:Show()
    ns.WatchFrame(b, "desk quill " .. word:lower())
    return b
end
QD.mark = Word("Mark", "Mark")
QD.stop = Word("Stop", "Stop")

function QD.PlaceSide()
    local W, H = ST.Size()
    local r = D.Rect("desk-quill-idle")
    if not r then return end
    local size = math.max(12, math.floor(H * 0.020 + 0.5))
    local row = size + 8
    local x = (r[1] + r[3]) * W + 6
    -- (beside the quill's top; fix round 1: the floating Companions plate
    -- under the register is gone, its name is on the register's cover)
    local y = (r[2] + r[4] * 0.30) * H
    side:ClearAllPoints()
    side:SetPoint("TOPLEFT", ST.frame, "TOPLEFT", x, -y)
    side:SetSize(math.max(40, W - x - 6), row * 3)
    for i, fs in ipairs({ QD.time, QD.mark.text, QD.stop.text }) do
        local u = ST.FloorUnits and ST.FloorUnits(size, fs) or size
        if i > 1 and UI.BookFont then
            -- (Build 2) "Mark" and "Stop" in the book's face
            UI.BookFont(fs, "bold", u)
        else
            local file, _, flags = fs:GetFont()
            pcall(fs.SetFont, fs, file or "Fonts\\FRIZQT__.TTF", u, flags)
        end
        if ST.floored then ST.floored[fs] = u end
        if i == 1 then
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", side, "TOPLEFT", 0, 0)
        end
    end
    for i, b in ipairs({ QD.mark, QD.stop }) do
        local tw = tonumber(b.text:GetStringWidth()) or 0
        b:SetSize(math.max(tw + 4, size * 3), row)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", side, "TOPLEFT", 0, -row * i)
    end
end

function QD.Sync()
    local state, run = QD.State()
    QD.state = state
    if state == "rec" then
        ns.Art.Place(QD.rec, "study", "desk-quill-rec")
        QD.idle:Hide()
        if QD.idle.rtPlaceholder then QD.idle.rtPlaceholder:Hide() end
    else
        ns.Art.Place(QD.idle, "study", "desk-quill-idle")
        QD.rec:Hide()
        if QD.rec.rtPlaceholder then QD.rec.rtPlaceholder:Hide() end
    end
    if state == "idle" then
        side:Hide()
    else
        QD.PlaceSide()
        QD.time:SetText(state == "paused" and "Paused" or QD.Elapsed(run))
        QD.mark:SetShown(state == "rec")
        QD.stop:Show()
        side:Show()
    end
    if state ~= QD.said then
        QD.said = state
        ns.Debug("ui", "desk quill: " .. state)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("desk quill", state) end
    end
    return state
end

-- the run's time moves on while it records
do
    local acc = 0
    side:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        if acc < 1 then return end
        acc = 0
        if QD.state ~= "idle" then
            local state = QD.State()
            if state ~= QD.state then QD.Sync()
            elseif state == "rec" then
                local _, run = QD.State()
                if run then QD.time:SetText(QD.Elapsed(run)) end
            end
        end
    end)
end

D.OnSync(function() QD.Sync() end)
D.OnLog(function()
    if ns.SelfCheckNote then ns.SelfCheckNote("desk quill", QD.state or "idle") end
end)

-- (the setup's last line: a file stopped half-way never says this)
QD.built = true
if D.Built then D.Built("quill") end
