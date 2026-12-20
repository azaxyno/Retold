local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE NEW STUDY'S DESK (1.4 UI overhaul, wave 3, package 3B).
-- The desk is seen from above; nothing on it stands up or tilts. This
-- file lays the stations in UI.study.desk at their rects of the art table
-- (UI_ArtSpaces.lua) and keeps them in step; each station is its own file:
--   the folio         UI_StudyFolio.lua     Tonight's Chronicle, Latest Thoughts
--   the tome on show  UI_StudyShow.lua      the newest unread adventure
--   register, letters UI_StudyRegister.lua  Companions and the letters waiting
--   the quill         UI_StudyQuill.lua     recording
-- and here the desk candle's flame, on the painted candlestick's wick
-- (A.ROOM_MARKS.deskWick), lit at dusk and by night (A.ROOM_LIGHTS).
--
-- For the station files:
--   D.root                 the stations' layer (hides with the desk)
--   D.LEVEL, D.OVER, D.TOP frame levels: a station, what lies on it, a
--                          small control over both (all under ST.MAX_LEVEL)
--   D.Rect(key)            a copy of a desk key's rect (shares of the room)
--   D.Station(name, key, kind)  a frame ("Button" or "Frame") on that rect
--   D.Paint(frame, key, sub)    a painting at its rect (through the art door)
--   D.OnSync(fn)           fn(why) whenever the desk is laid again
--   D.OnLog(fn)            fn(why) when the self-check is written
--   D.Open(open)           opens { type = "story"|"volume", id, cardId }
--   D.Hidden()             why the stations are not shown now, or nil
--   D.Try(file, piece, fn) builds one piece through pcall: a failure is
--                          logged with the file's name and the next piece
--                          is built (1.4 fix round 1: a file's setup never
--                          stops half-way again); returns fn's answer
--   D.Built(name)          said as the LAST line of a station file's setup
-- Pure Room View hides all of it with the desk (UI_Study.lua); away
-- reading never shows it.
-- Self-check: "desk rects", "desk candle", "desk built" (which station
-- files ran their setup to the end, and the pieces that failed; each
-- station also writes its own line).
-- =========================================================
local ST = UI.study
local A = ns.Art
if not (ST and A and ST.desk and ST.frame) then return end

local D = { syncHooks = {}, logHooks = {}, stations = {} }
ST.desk_ = D

D.LEVEL = ST.LEVEL + ST.LEVELS.desk + 1
D.OVER = D.LEVEL + 1
D.TOP = D.LEVEL + 2
-- (never over the study's own ceiling)
if D.TOP > ST.MAX_LEVEL then D.LEVEL, D.OVER, D.TOP = ST.MAX_LEVEL - 2, ST.MAX_LEVEL - 1, ST.MAX_LEVEL end

-- the stations' layer: over the desk's three lights, the size of the room
-- (the rects are shares of the room), a child of the desk so it goes with it
local root = CreateFrame("Frame", nil, ST.desk)
root:SetPoint("TOPLEFT", ST.frame, "TOPLEFT", 0, 0)
root:SetPoint("BOTTOMRIGHT", ST.frame, "BOTTOMRIGHT", 0, 0)
root:SetFrameLevel(D.LEVEL)
if root.EnableMouse then root:EnableMouse(false) end
root:Show()
ns.WatchFrame(root, "desk stations")
D.root = root

-- ---------------------------------------------------------
-- Building piece by piece
-- ---------------------------------------------------------
D.STATIONS = { "folio", "show", "register", "quill" }
D.built, D.failed = {}, {}
-- (Build 2) a test build is loud: one red chat line per message, once; a
-- release only logs it
local loudSaid = {}
function D.Loud(msg)
    msg = tostring(msg)
    ns.Debug("error", "study desk: " .. msg)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("desk error", msg) end
    if loudSaid[msg] or not (ns.IsTestBuild and ns.IsTestBuild()) then return end
    loudSaid[msg] = true
    local cf = DEFAULT_CHAT_FRAME
    if cf and cf.AddMessage then pcall(cf.AddMessage, cf, "|cffff2020Retold test build - study desk: " .. msg .. "|r") end
end
function D.Try(file, piece, fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    local list = D.failed[file] or {}
    D.failed[file] = list
    list[#list + 1] = piece
    D.Loud(tostring(file) .. ": " .. tostring(piece) .. " not built: " .. tostring(a))
    return nil
end
function D.Built(name) D.built[name] = true end

function D.Rect(key)
    local info = A.SpaceInfo("study", key)
    local r = info and info.rect
    return r and { r[1], r[2], r[3], r[4] } or nil
end

function D.Station(name, key, kind)
    local fr = CreateFrame(kind or "Frame", nil, root)
    fr:SetFrameLevel(D.LEVEL)
    local r = key and D.Rect(key)
    if r then ST.Place(fr, r) end
    fr:Show()
    ns.WatchFrame(fr, "desk " .. name)
    D.stations[#D.stations + 1] = { name = name, frame = fr }
    return fr
end

function D.Paint(fr, key, sub)
    return ST.Paint(fr, "study", key, sub or 0)
end

function D.OnSync(fn) if type(fn) == "function" then D.syncHooks[#D.syncHooks + 1] = fn end end
function D.OnLog(fn) if type(fn) == "function" then D.logHooks[#D.logHooks + 1] = fn end end

-- Opens what a desk line or the tome is about: an adventure on the open
-- book, a solo moment in My Journey (its volume at its card)
function D.Open(open)
    if type(open) ~= "table" or open.id == nil then return false end
    if UI.HideTooltip then UI.HideTooltip() end
    local ok, shown = false, false
    if open.type == "volume" and UI.OpenVolume then
        ok, shown = pcall(UI.OpenVolume, open.id, open.cardId)
    elseif open.type == "story" and UI.OpenChronicle then
        ok, shown = pcall(UI.OpenChronicle, open.id)
        -- (the full book opens when the tale cannot: that is shown too)
        if ok and not shown then shown = true end
    end
    if not ok then ns.Debug("error", "desk open: " .. tostring(shown)) return false end
    ns.Debug("ui", "desk opened " .. tostring(open.type) .. " " .. tostring(open.id))
    return shown and true or false
end

-- Why the stations are not on the desk now (nil: they are)
function D.Hidden()
    if UI.away and UI.away.scene and UI.away.scene.IsShown and UI.away.scene:IsShown() then return "away" end
    if ST.Pure and ST.Pure() then return "pure" end
    return nil
end

-- A frame's place on the screen in pixels
function D.ScreenRect(fr)
    local TL = UI.tale
    if TL and TL.ScreenRect then return TL.ScreenRect(fr) end
    return "unread"
end

-- ---------------------------------------------------------
-- The desk candle's flame
-- ---------------------------------------------------------
local M = UI.roomMotion
local CD = (UI.ROOM_THEME and UI.ROOM_THEME.candles) or {}
local C = { t = 0 }
D.candle = C
D.Try("UI_StudyDesk.lua", "candle", function()
    local fr = CreateFrame("Frame", nil, root)
    fr:SetFrameLevel(D.LEVEL)
    if fr.EnableMouse then fr:EnableMouse(false) end
    fr:Hide()
    ns.WatchFrame(fr, "desk candle")
    C.frame = fr
    if CD.flame and M then
        local def = CD.flame
        local fb = { owner = fr, def = def, t = 13, rate = 1, drift = CD.drift,
            driftSecs = (CD.driftSecs and CD.driftSecs[2]) or (CD.driftSecs and CD.driftSecs[1]) or 7, phase = 0.4, frame = -1, shown = 0 }
        for i, key in ipairs({ "a", "b" }) do
            local t = fr:CreateTexture(nil, "ARTWORK", nil, i - 1)
            t:SetAllPoints(fr)
            t:SetTexture(def.file)
            pcall(t.SetBlendMode, t, "ADD")
            if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
            fb[key] = t
        end
        local pace = CD.pace or { 1, 1 }
        fb.rate = pace[1] + (M.Rnd and M.Rnd(3, 31) or 0.5) * (pace[2] - pace[1])
        M.Still(fb)
        C.flip = fb
    end
    -- the flame's cell stands on the wick, the size of the mantel's candles
    local K = ST.hearth_
    local h = (K and K.CANDLE_H) or 0.034
    local cell = CD.flame and CD.flame.cell or { 48, 64 }
    local w = h * (cell[1] / cell[2]) / 1.6
    local wick = CD.wick or 0.88
    local mark = A.ROOM_MARKS.deskWick
    ST.Place(fr, mark[1] - w / 2, mark[2] - h * wick, w, h)
    -- the flame steps while it burns and the room moves
    fr:SetScript("OnUpdate", function(_, elapsed)
        local fb = C.flip
        if not (fb and C.moving) then return end
        local dt = math.min(elapsed or 0, 0.25)
        local rate = fb.rate or 1
        if fb.drift then
            fb.phase = (fb.phase + dt / fb.driftSecs) % 1
            rate = rate * (1 + fb.drift * math.sin(fb.phase * 2 * math.pi))
        end
        fb.t = fb.t + dt * (fb.def.fps or 8) * rate
        M.Show(fb, fb.t)
    end)
end)

function C.Sync(light)
    if not C.frame then C.lit, C.moving = false, false return false end
    light = light or ST.light or ST.Light()
    local rule = A.ROOM_LIGHTS[light] or A.ROOM_LIGHTS.day
    local lit = rule.deskCandle and true or false
    C.frame:SetShown(lit)
    C.lit = lit
    C.moving = (M and M.On and M.On()) and not (M.Resting and M.Resting() == "combat") or false
    if C.flip and not C.moving then M.Still(C.flip) end
    return lit
end

-- ---------------------------------------------------------
-- Laying the desk
-- ---------------------------------------------------------
function D.Sync(why)
    local hidden = D.Hidden()
    root:SetShown(hidden ~= "away")
    D.hidden = hidden
    C.Sync()
    for _, fn in ipairs(D.syncHooks) do
        local ok, err = pcall(fn, why)
        if not ok then ns.Debug("error", "desk " .. tostring(why) .. ": " .. tostring(err)) end
    end
end

-- When the study shows, and when what a station shows changes
ST.OnShown(function(why) D.Sync(why or "shown") end)
ST.OnLight(function(light) C.Sync(light) end)
ST.OnReflow(function() if ST.IsShown() then D.Sync("resize") end end)
ST.OnPure(function(on) if not on and ST.IsShown() then D.Sync("desk back") end end)
local function Again(why) return function() if ST.IsShown() then D.Sync(why) end end end
for _, msg in ipairs({ "runChanged", "lettersChanged", "talesChanged", "shelfChanged", "storyAdded", "storyDeleted",
    "volumeChanged", "volumeSeen", "recall", "campfire" }) do
    ns.Listen(msg, Again(msg))
end
ns.Listen("setting", function(key)
    if (key == "bookMotion" or key == "roomMotion" or key == "suggestFriends" or key == "recall" or key == "soloVolumes")
        and ST.IsShown() then D.Sync("setting") end
end)
ns.On({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function()
    if ST.IsShown() then C.Sync() end
end)

-- ---------------------------------------------------------
-- What the game really drew (self-check)
-- ---------------------------------------------------------
function D.Log(why)
    local parts = {}
    for _, s in ipairs(D.stations) do
        parts[#parts + 1] = s.name .. " " .. D.ScreenRect(s.frame) .. (s.frame:IsShown() and "" or " (hidden)")
    end
    D.rectsLine = table.concat(parts, "; ") .. (D.hidden and (", hidden: " .. D.hidden) or "")
    if ns.SelfCheckNote then ns.SelfCheckNote("desk rects", D.rectsLine) end
    D.candleLine = C.frame and string.format("%s, %s at %s", C.lit and "lit" or "out", C.moving and "moving" or "still", D.ScreenRect(C.frame))
        or "not built"
    if ns.SelfCheckNote then ns.SelfCheckNote("desk candle", D.candleLine) end
    D.builtLine = D.BuiltLine()
    if ns.SelfCheckNote then ns.SelfCheckNote("desk built", D.builtLine) end
    for _, fn in ipairs(D.logHooks) do
        local ok, err = pcall(fn, why)
        if not ok then ns.Debug("error", "desk log: " .. tostring(err)) end
    end
    ns.Debug("ui", "desk (" .. tostring(why) .. "): " .. D.rectsLine)
end
-- "folio yes, show yes, register yes, quill yes" (a file that stopped
-- before its last line says no), then the pieces that failed by file
function D.BuiltLine()
    local parts = {}
    for _, name in ipairs(D.STATIONS) do parts[#parts + 1] = name .. (D.built[name] and " yes" or " no") end
    local bad = {}
    for file, list in pairs(D.failed) do bad[#bad + 1] = file .. " (" .. table.concat(list, ", ") .. ")" end
    table.sort(bad)
    return table.concat(parts, ", ") .. (#bad > 0 and ("; failed: " .. table.concat(bad, "; ")) or "; failed: none")
end
ST.OnLog(function(why) D.Log(why) end)
