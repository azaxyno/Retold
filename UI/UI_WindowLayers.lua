local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE WINDOW'S LAYER (1.4 UI fix round 1, package F1; Pass 1: watch only).
-- The author saw a quest tracker drawn over the bookmark rail. RetoldFrame
-- stands on strata DIALOG at level 40 (UI_Window.lua). At every show this
-- file reads the strata and level the game reports for the window, the
-- rail, one tab and its face, the study's top layer and the Pure Room
-- View button, and
--   1. mends a piece of the window that stands on another strata than the
--      window (it takes the window's again), and puts the window back on
--      DIALOG if anything moved it;
--   2. reads the game's own quest trackers, as before;
--   3. (Pass 1) walks every frame the game has (EnumerateFrames, no mouse
--      needed, guarded and capped) and names any shown frame that is not
--      ours, overlaps the window or its row of tabs, and stands above it
--      (a higher strata, or the same strata at a higher level): a
--      third-party tracker is named this way.
-- Pass 1 took the self-lift out (lifting the window to FULLSCREEN did not
-- help and could put the game's popups under it): this file only reads
-- and reports; the tabs moved to the top edge instead.
-- Self-check "window layers": each piece's strata, level, visible and
-- alpha, each tracker's strata, level and overlap, then "over us:" with
-- each foreign frame's name, strata, level and pixel rect (or "none"),
-- and the verdict.
-- =========================================================
local W = {}
UI.windowLayers = W

W.BASE = "DIALOG"
-- how many frames the scan reads at most, and how many it names
W.SCAN_MAX, W.NAME_MAX = 30000, 6
W.RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
-- the game's quest trackers (modern, 1.15 and older names) and the timer
-- that hangs under them
W.TRACKERS = { "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame", "QuestTimerFrame" }
-- how far a tracker's own frames are walked for their highest level
W.WALK_MAX, W.WALK_DEPTH = 400, 6

local function Rank(s) return W.RANK[tostring(s)] or 0 end

local function Get(fr, method)
    if not (fr and fr[method]) then return nil end
    local ok, v = pcall(fr[method], fr)
    if ok then return v end
    return nil
end

-- the pieces of the window the author named, by name for the line
function W.Pieces()
    local R, ST = UI.rail, UI.study
    local tab = R and R.byKey and (R.byKey.study or R.tabs and R.tabs[1])
    return {
        { "window", UI.frame },
        { "rail", R and R.frame },
        { "tab", tab },
        { "face", tab and tab.face },
        { "study top", ST and ST.top },
        { "pure room view", ST and ST.pureButton },
    }
end

-- the highest frame level among a frame and its own frames
function W.TopLevel(fr)
    local best, seen = Get(fr, "GetFrameLevel") or 0, 0
    local function Walk(f, depth)
        if depth > W.WALK_DEPTH or seen >= W.WALK_MAX or not f.GetChildren then return end
        local ok, kids = pcall(function() return { f:GetChildren() } end)
        if not ok then return end
        for _, k in ipairs(kids) do
            seen = seen + 1
            if seen >= W.WALK_MAX then return end
            local lv = Get(k, "GetFrameLevel")
            if type(lv) == "number" and lv > best then best = lv end
            Walk(k, depth + 1)
        end
    end
    pcall(Walk, fr, 1)
    return best
end

-- a frame's rect in the screen's pixels: left, right, bottom, top
local function PxRect(fr)
    local ok, l, r, b, t, es = pcall(function()
        return fr:GetLeft(), fr:GetRight(), fr:GetBottom(), fr:GetTop(), fr:GetEffectiveScale()
    end)
    if not ok or type(l) ~= "number" or type(r) ~= "number" or type(b) ~= "number" or type(t) ~= "number" or type(es) ~= "number" then return nil end
    return l * es, r * es, b * es, t * es
end
W.PxRect = PxRect

local function Overlaps(a, b)
    if not (a and b) then return nil end
    return a[1] < b[2] and b[1] < a[2] and a[3] < b[4] and b[3] < a[4]
end

-- the window and the rail together, in pixels
local function OurRect()
    local l, r, b, t = PxRect(UI.frame)
    if not l then return nil end
    local R = UI.rail
    if R and R.frame then
        local rl, rr, rb, rt = PxRect(R.frame)
        if rr and rr > r then r = rr end
        if rb and rb < b then b = rb end
        if rt and rt > t then t = rt end
        if rl and rl < l then l = rl end
    end
    return { l, r, b, t }
end

-- Each tracker the game has: { name, strata, level, top level, shown, overlaps }
function W.ReadTrackers()
    local out, ours = {}, OurRect()
    for _, name in ipairs(W.TRACKERS) do
        local fr = _G[name]
        if type(fr) == "table" and fr.GetFrameStrata then
            local l, r, b, t = PxRect(fr)
            out[#out + 1] = {
                name = name,
                strata = tostring(Get(fr, "GetFrameStrata") or "?"),
                level = Get(fr, "GetFrameLevel") or 0,
                top = W.TopLevel(fr),
                shown = Get(fr, "IsVisible") and true or false,
                over = l and Overlaps(ours, { l, r, b, t }) or nil,
            }
        end
    end
    return out
end

-- Does this tracker stand over the window? true, with why
function W.Over(tr, strata, level)
    if not tr.shown then return false, "hidden" end
    if tr.over == false then return false, "beside" end
    local a, b = Rank(tr.strata), Rank(strata)
    if a < b then return false, "under ours" end
    if a > b then return true, "higher layer" end
    if (tonumber(tr.top) or 0) >= (tonumber(level) or 0) then return true, "same layer, higher level" end
    return false, "same layer, under ours"
end

-- Is `fr` ours: the window, anything under it, or anything named Retold?
local function Ours(fr)
    local name = Get(fr, "GetName")
    if type(name) == "string" and name:find("^Retold") then return true end
    local p, depth = fr, 0
    while p and depth < 40 do
        if p == UI.frame then return true end
        p = Get(p, "GetParent")
        depth = depth + 1
    end
    return false
end
W.Ours = Ours

-- a frame's name for the line: its own, or the game's debug name, or "unnamed"
local function NameOf(fr)
    local n = Get(fr, "GetName")
    if type(n) == "string" and n ~= "" then return n end
    n = Get(fr, "GetDebugName")
    if type(n) == "string" and n ~= "" then return n end
    return "unnamed"
end

-- A frame's value read through the guarded readers: the value, and true
-- when the game hid it (a secret value: comparing it throws, Pass 1's scan
-- stopped on one)
local SAFE = { bool = "SafeBool", num = "SafeNum", str = "SafeStr" }
local function SafeGet(fr, method, kind)
    local raw = Get(fr, method)
    if raw == nil then return nil, false end
    local fn = ns[SAFE[kind] or "SafeStr"]
    if type(fn) ~= "function" then return nil, true end
    local ok, v = pcall(fn, raw)
    if not ok then return nil, true end
    return v, v == nil
end
W.SafeGet = SafeGet

-- one frame's rect in pixels, nil when unread or hidden
local function SafeRect(fr)
    local vals, hidden = {}, false
    for i, m in ipairs({ "GetLeft", "GetRight", "GetBottom", "GetTop", "GetEffectiveScale" }) do
        local v, h = SafeGet(fr, m, "num")
        if h then hidden = true end
        vals[i] = v
    end
    if hidden then return nil, true end
    local l, r, b, t, es = vals[1], vals[2], vals[3], vals[4], vals[5]
    if not (l and r and b and t and es) then return nil, false end
    return { l * es, r * es, b * es, t * es }, false
end

-- Every shown frame that is not ours, overlaps the window or its tabs, and
-- stands above the window. A frame whose parent is named too is left out
-- (its parent stands for it). Every value is read through ns.SafeBool /
-- SafeNum / SafeStr: a frame whose values are hidden is skipped and
-- counted. Returns the list, how many frames were read, whether the walk
-- was cut short, an error (the walk stopped), how many were skipped, and
-- the name of the frame the walk stopped at.
function W.ScanOver(strata, level)
    local out, read, cut, skipped = {}, 0, false, 0
    if type(EnumerateFrames) ~= "function" then return out, 0, false, "no frame walk", 0 end
    local ours = OurRect()
    if not ours then return out, 0, false, "window rect unread", 0 end
    local rank, lv = Rank(strata), tonumber(level) or 0
    local hit = {}
    local function Look(fr)
        local vis, h1 = SafeGet(fr, "IsVisible", "bool")
        if h1 then return "hidden" end
        if not vis then return end
        local s, h2 = SafeGet(fr, "GetFrameStrata", "str")
        local flv, h3 = SafeGet(fr, "GetFrameLevel", "num")
        if h2 or h3 then return "hidden" end
        local r = Rank(s)
        local above = r > rank or (r == rank and (flv or 0) > lv)
        if not (above and r < W.RANK.TOOLTIP) then return end
        local rect, h4 = SafeRect(fr)
        if h4 then return "hidden" end
        if rect and rect[2] - rect[1] >= 2 and rect[4] - rect[3] >= 2 and Overlaps(ours, rect) and not Ours(fr) then
            hit[fr] = { name = NameOf(fr), strata = tostring(s), level = flv or 0, rect = rect, fr = fr }
        end
    end
    local fr, last
    local okFirst, first = pcall(EnumerateFrames)
    if not okFirst then return out, 0, false, "walk stopped at the start: " .. tostring(first), 0, "start" end
    fr = first
    while fr do
        read = read + 1
        if read > W.SCAN_MAX then cut = true break end
        local ok, why = pcall(Look, fr)
        if not ok or why == "hidden" then skipped = skipped + 1 end
        last = fr
        local okN, nxt = pcall(EnumerateFrames, fr)
        if not okN then
            local at = NameOf(last)
            return out, read, cut, "walk stopped: " .. tostring(nxt), skipped, at
        end
        fr = nxt
    end
    for f, info in pairs(hit) do
        local p = Get(f, "GetParent")
        if not (p and hit[p]) then out[#out + 1] = info end
    end
    table.sort(out, function(x, y)
        if Rank(x.strata) ~= Rank(y.strata) then return Rank(x.strata) > Rank(y.strata) end
        return (tonumber(x.level) or 0) > (tonumber(y.level) or 0)
    end)
    return out, read, cut, nil, skipped
end

local function SetStrata(fr, st)
    if fr and fr.SetFrameStrata then pcall(fr.SetFrameStrata, fr, st) end
end

-- Reads, mends and writes the proof line. Returns the line.
-- (1.4 polish) `noWalk`: the frame walk was made already this session;
-- the line says so and keeps what it found then
function W.Check(why, noWalk)
    if not UI.frame then return nil end
    local did = {}
    local winStrata = Get(UI.frame, "GetFrameStrata")
    if winStrata ~= W.BASE then
        did[#did + 1] = "window was " .. tostring(winStrata) .. ", set " .. W.BASE
        SetStrata(UI.frame, W.BASE)
        winStrata = W.BASE
    end
    local parts = {}
    for _, p in ipairs(W.Pieces()) do
        local name, fr = p[1], p[2]
        if fr then
            local s = Get(fr, "GetFrameStrata")
            if name ~= "window" and s ~= winStrata then
                did[#did + 1] = string.format("%s was %s", name, tostring(s))
                SetStrata(fr, winStrata)
                s = Get(fr, "GetFrameStrata")
            end
            local alpha = Get(fr, "GetEffectiveAlpha") or Get(fr, "GetAlpha")
            parts[#parts + 1] = string.format("%s %s %s %s a%.2f%s", name, tostring(s), tostring(Get(fr, "GetFrameLevel")),
                Get(fr, "IsVisible") and "vis" or "hid", tonumber(alpha) or 0,
                (name == "window" and Get(fr, "IsToplevel")) and " top" or "")
        else
            parts[#parts + 1] = name .. " none"
        end
    end
    local winLevel = Get(UI.frame, "GetFrameLevel") or 0
    local trackers, over = W.ReadTrackers(), nil
    local tparts = {}
    for _, tr in ipairs(trackers) do
        local o, reason = W.Over(tr, winStrata, winLevel)
        if o and not over then over = tr.name .. " (" .. reason .. ")" end
        tparts[#tparts + 1] = string.format("%s %s %s..%s %s %s: %s", tr.name, tr.strata, tostring(tr.level), tostring(tr.top),
            tr.shown and "shown" or "hidden", tr.over == nil and "rect unread" or (tr.over and "overlaps" or "apart"), reason)
    end
    -- (Pass 1) any frame of anyone's over us; (Pass 1b) in a test build only
    local found, read, cut, err, skipped, stoppedAt = {}, 0, false, nil, 0, nil
    -- (1.4 polish) the walk runs once a session, at the window's first
    -- show (deferred out of the click); later shows read the cheap parts
    -- only and say the walk was already made, with its time
    local scanned = ns.IsTestBuild and ns.IsTestBuild() and not (noWalk and W.scannedOnce)
    if scanned then
        W.scannedOnce = true
        local PF = ns.perf
        local t0 = PF and PF.Clock and PF.Clock()
        found, read, cut, err, skipped, stoppedAt = W.ScanOver(winStrata, winLevel)
        W.scanMs = t0 and ((PF.Clock() or t0) - t0) or nil
        W.scanFound = found
    elseif noWalk and W.scannedOnce then
        found = W.scanFound or {}
    end
    skipped = skipped or 0
    local fparts = {}
    for i, f in ipairs(found) do
        if i > W.NAME_MAX then fparts[#fparts + 1] = (#found - W.NAME_MAX) .. " more" break end
        local r = f.rect
        fparts[#fparts + 1] = string.format("%s %s %s at %d,%d %dx%d px", f.name, f.strata, tostring(f.level),
            math.floor(r[1] + 0.5), math.floor(r[4] + 0.5), math.floor(r[2] - r[1] + 0.5), math.floor(r[4] - r[3] + 0.5))
    end
    W.foreign = found
    local scan
    if not scanned and noWalk and W.scannedOnce then
        scan = string.format("walked once at the first show (%s ms, %d found), not again", W.scanMs and string.format("%.1f", W.scanMs) or "?", #found)
    elseif not scanned then
        scan = "not scanned (test builds only)"
    elseif err then
        scan = "unread (" .. err .. ")"
    else
        scan = (#fparts > 0 and table.concat(fparts, "; ") or "none") .. string.format(" (%d frames read, %d skipped as hidden%s)",
            read, skipped, cut and ", cut short" or "")
    end
    local verdict
    if #found > 0 then
        verdict = "FRAME OVER THE WINDOW: " .. found[1].name
    elseif over then
        verdict = "TRACKER OVER THE WINDOW: " .. over
    elseif scanned and (err or cut) then
        -- (a walk that did not finish never says clear)
        verdict = string.format("scan incomplete (%d skipped, stopped at %s)", skipped, err and tostring(stoppedAt or "?")
            or ("frame " .. tostring(read) .. ", the most read"))
    elseif not scanned and noWalk and W.scannedOnce then
        verdict = "trackers clear (frame walk made once this session)"
    elseif not scanned then
        verdict = "trackers clear (no frame scan in a release)"
    else
        verdict = "clear, nothing over the window"
    end
    local line = string.format("%s: %s | trackers: %s | over us: %s | %s%s", tostring(why), table.concat(parts, ", "),
        #tparts > 0 and table.concat(tparts, "; ") or "none found", scan, verdict,
        #did > 0 and (" | mended: " .. table.concat(did, "; ")) or "")
    W.line, W.verdict = line, verdict
    ns.Debug("ui", "window layers " .. line)
    if ns.SelfCheckNote then ns.SelfCheckNote("window layers", line) end
    return line
end

-- ---------------------------------------------------------
-- Wiring: at every show, once the study and the rail are drawn
-- ---------------------------------------------------------
if UI.frame then
    UI.frame:HookScript("OnShow", function()
        local function Run()
            if not UI.frame:IsShown() then return end
            local ok, err = pcall(W.Check, "show", W.scannedOnce)
            if not ok then ns.Debug("error", "window layers: " .. tostring(err)) end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0.3, Run) else Run() end
    end)
end
