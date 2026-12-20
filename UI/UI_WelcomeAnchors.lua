local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE HELPERS' ANCHORS (1.4 UI overhaul, wave 4, package 4C).
-- One small table that says where a thing of the room is, by name, for
-- everything that points at it: the letter's "Show me" notes and their
-- arrows (UI_Guide.lua, UI_News.lua).
--
--   W.NAMES            the names it answers: study, bookcase, stand,
--                      quill, folio, register, fire, window, and the
--                      rail: rail, journey, adventures, companions,
--                      import, options
--   W.New()            true once the study is built
--   W.Room()           the study's frame; W.Size() its width and height
--   W.Rect(name)       { x, y, w, h }, shares of the room, or nil, why
--                      (the rail's tabs stand outside the room: no rect)
--   W.Frame(name)      a frame on the thing, or nil, why. A thing that is
--                      only painted gets a still, mouse-less frame on its
--                      rect, kept there through every resize.
--   W.Mid(name)        the middle of its rect (x, y shares), or nil
--   W.Ask(name)        frame, rect, why: and it says so in the self-check
--                      ("welcome anchors"), once per name and answer
--   W.ScreenRect(f)    "x,y WxH px" as the game drew it (for the logs)
-- The answers come from UI.study (its desk stations and the painted
-- room's places, UI/UI_ArtSpaces.lua) and the rail (UI.rail.byKey).
-- (Build 6A: the old room's answers left with the old room.)
-- A name with no answer is nil with its why: it never throws.
-- =========================================================
local W = { proxies = {}, seen = {}, order = {} }
UI.welcomeAnchors = W

W.NAMES = { "study", "bookcase", "stand", "quill", "folio", "register", "fire", "window",
    "rail", "journey", "adventures", "companions", "import", "options" }
W.RAIL = { journey = true, adventures = true, companions = true, import = true, options = true }

function W.New()
    return (UI.study and UI.study.frame) and true or false
end

function W.Room()
    return UI.study and UI.study.frame or nil
end

function W.Size()
    if UI.study and UI.study.Size then return UI.study.Size() end
    return (UI.DEFAULT_W or 1040) - 2, (UI.DEFAULT_H or 650) - 2
end

local function Copy(r)
    if type(r) ~= "table" or not (tonumber(r[1]) and tonumber(r[2]) and tonumber(r[3]) and tonumber(r[4])) then return nil end
    return { r[1], r[2], r[3], r[4] }
end

local function Desk() return UI.study and UI.study.desk_ end
local function DeskRect(key)
    local D = Desk()
    return D and D.Rect and Copy(D.Rect(key)) or nil
end
local function Spot(key)
    local A = ns.Art
    return A and A.RoomSpot and Copy(A.RoomSpot(key)) or nil
end

-- ---------------------------------------------------------
-- The new study: each name's rect and, where the study has one, its frame
-- ---------------------------------------------------------
local NEW = {
    study = { rect = function() return { 0, 0, 1, 1 } end, frame = function() return UI.study.frame end },
    bookcase = { rect = function() return Spot("bookcase") end },
    -- (the tome on show stands on the stand; a new book shows there with its ribbon)
    stand = { rect = function() return DeskRect("desk-stand-lip") end,
        frame = function() local D = Desk() return D and D.show and D.show.tome end },
    quill = { rect = function() return DeskRect("desk-quill-idle") end,
        frame = function() local D = Desk() return D and D.quill and D.quill.button end },
    folio = { rect = function() return DeskRect("desk-folio") end,
        frame = function() local D = Desk() return D and D.folio and D.folio.frame end },
    register = { rect = function() return DeskRect("desk-letters-1") end,
        frame = function()
            local D = Desk()
            local RG = D and D.register
            if not RG then return nil end
            -- (Build 3b: no register book; the letters while some wait,
            -- else no frame, and the tour's note waits at the window's foot)
            if RG.pile and RG.pile:IsShown() then return RG.pile end
            return nil
        end,
        -- (no stand-in frame on the bare oak when no letter lies there)
        bare = "no letters on the desk, bare oak" },
    -- the painted fire on the left: its firebox
    fire = { rect = function() return Spot("firebox") end },
    window = { rect = function() return Spot("window-glass") end },
}

-- ---------------------------------------------------------
-- The rail's tabs (both studies: the rail stands in every view)
-- ---------------------------------------------------------
local function Rail()
    local R = UI.rail
    if not R then return nil end
    if not R.frame and R.Build then pcall(R.Build) end
    return R
end
local function Tab(key)
    local R = Rail()
    return R and R.byKey and R.byKey[key] or nil
end

-- ---------------------------------------------------------
-- The answers
-- ---------------------------------------------------------
local function Known(name)
    for _, n in ipairs(W.NAMES) do if n == name then return true end end
    return false
end

function W.Rect(name)
    if not Known(name) then return nil, "no such name" end
    if name == "rail" or W.RAIL[name] then return nil, "on the rail, outside the room" end
    local def = W.New() and NEW[name] or nil
    if not def then return nil, "no answer" end
    if def.none then return nil, def.none end
    if not def.rect then return nil, "no rect" end
    local ok, r = pcall(def.rect)
    if not ok then return nil, "rect failed: " .. tostring(r) end
    if not r then return nil, "no rect in the art table" end
    return r
end

function W.Mid(name)
    local r = W.Rect(name)
    if not r then return nil end
    return r[1] + r[3] / 2, r[2] + r[4] / 2
end

-- a still frame on a painted thing's rect (the study keeps it there
-- through every resize)
local function Proxy(name, rect)
    local key = name
    local p = W.proxies[key]
    local room = W.Room()
    if not room then return nil end
    if not p then
        p = CreateFrame("Frame", nil, room)
        if p.EnableMouse then p:EnableMouse(false) end
        p.anchorName = name
        W.proxies[key] = p
    end
    if UI.study.Place then
        UI.study.Place(p, rect)
    else
        local w, h = W.Size()
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", room, "TOPLEFT", rect[1] * w, -rect[2] * h)
        p:SetSize(math.max(1, rect[3] * w), math.max(1, rect[4] * h))
    end
    p:Show()
    return p
end

function W.Frame(name)
    if not Known(name) then return nil, "no such name" end
    if name == "rail" then
        local R = Rail()
        if R and R.frame then return R.frame end
        return nil, "the rail is not built"
    end
    if W.RAIL[name] then
        local tab = Tab(name)
        if tab then return tab end
        return nil, "no " .. name .. " tab on the rail"
    end
    local def = W.New() and NEW[name] or nil
    if not def then return nil, "no answer" end
    if def.none then return nil, def.none end
    if def.frame then
        local ok, f = pcall(def.frame)
        if ok and f then return f end
    end
    if def.bare then return nil, def.bare end
    local r, why = W.Rect(name)
    if not r then return nil, why end
    return Proxy(name, r)
end

-- a frame's rect on the screen in real px, from the top left
function W.ScreenRect(f)
    if not (f and f.GetLeft) then return "none" end
    local ok, l, t, w, h, es = pcall(function()
        return f:GetLeft(), f:GetTop(), f:GetWidth(), f:GetHeight(), f:GetEffectiveScale()
    end)
    if not ok or not (tonumber(l) and tonumber(t) and tonumber(w) and tonumber(h) and tonumber(es)) then return "unread" end
    return string.format("%d,%d %dx%d px", math.floor(l * es + 0.5), math.floor(t * es + 0.5),
        math.floor(w * es + 0.5), math.floor(h * es + 0.5))
end

-- frame, rect, why; noted once per name and answer ("welcome anchors")
function W.Ask(name)
    local f, why = W.Frame(name)
    local r = W.Rect(name)
    local line
    if f then
        line = string.format("%s (%s)", W.ScreenRect(f), "study")
    else
        line = "no answer: " .. tostring(why)
    end
    if W.seen[name] ~= line then
        if W.seen[name] == nil then W.order[#W.order + 1] = name end
        W.seen[name] = line
        local parts = {}
        for _, n in ipairs(W.order) do parts[#parts + 1] = n .. " " .. W.seen[n] end
        if ns.SelfCheckNote then ns.SelfCheckNote("welcome anchors", table.concat(parts, "; ")) end
        ns.Debug("ui", "welcome anchor " .. name .. ": " .. line)
    end
    return f, r, why
end
