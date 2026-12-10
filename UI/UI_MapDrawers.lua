local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The big map's drawers and brass (1.0, mockups 7 and 8). The large map
-- fills its window; what was beside it now waits on its edges:
--  * "Places, in order" (left): every stop of the run, numbered as on
--    the map (the way in, each place, each boss, each wipe), with its
--    piece, how far into the run and what happened there. A click flies
--    the map to it.
--  * "The party" (right): the party page as it was (who, how they were,
--    and the bosses each one finished).
-- Both are closed until pulled: a click on the edge's tab slides one out
-- over the map, another click (or Escape on the map) puts it back.
--  * Brass +, - and Fit in the corner, a brass "?" that opens a parchment
--    card with each piece's own picture, and the first time, one small
--    note: "Scroll to zoom, drag to move".
-- The window, its sizes and the time bar are UI_MapWindow.lua; all share
-- UI.wayMap (Mp).
-- =========================================================
local Mp = UI.wayMap or {}
UI.wayMap = Mp

local W = ns.way
local floor, min, max = math.floor, math.min, math.max
local T = UI.ROOM_THEME

Mp.DRAWER_W = 250       -- an open drawer's width
Mp.DRAWER_TAB = 22      -- the closed drawer's tab on the edge
Mp.STOP_ROW = 40        -- a stop's row in "Places, in order"
Mp.TOLD_SECS = 9        -- the first-time note stays this long
local INK = { 0.16, 0.10, 0.05 }
local DIM = { 0.43, 0.33, 0.23 }

local drawers = {}
Mp.drawers = drawers
Mp.rows, Mp.placeRows = Mp.rows or {}, Mp.placeRows or {}

-- =========================================================
-- Words for a stop
-- =========================================================
-- "0:00", "6 min", "1 h 02"
function Mp.Since(t)
    t = floor(tonumber(t) or 0)
    if t < 60 then return "0:" .. string.format("%02d", t) end
    if t < 3600 then return floor(t / 60) .. " min" end
    return floor(t / 3600) .. " h " .. string.format("%02d", floor(t % 3600 / 60))
end

-- The stops of a way, in time order: the way in, each place (its first
-- visit), each boss (its first fight) and each wipe. Each is { kind, t,
-- name, words, piece, m } (m: its pin's data, for the map to fly to).
function Mp.Stops(way)
    local out = {}
    if not way then return out end
    for _, tab in ipairs(way.tabs) do
        for _, m in ipairs(tab.marks) do
            if m.kind == "door" then out[#out + 1] = { kind = "door", t = m.t, name = "Way in", piece = "gate", m = m, tab = tab } end
            if m.kind == "wipe" then
                out[#out + 1] = { kind = "wipe", t = m.t, name = "Wipe, ran back", piece = Mp.SidePiece("h_wipe"), m = m, tab = tab }
            end
        end
        for _, md in ipairs(tab.medals) do
            local words = md.killed and "beaten" or (md.wipes > 0 and "still standing" or "left standing")
            if md.killed and md.wipes > 0 then words = "beaten after " .. md.wipes .. (md.wipes == 1 and " wipe" or " wipes") end
            out[#out + 1] = { kind = "boss", t = md.t, name = md.name, words = words, piece = md.killed and "boss_down" or "boss", m = md, tab = tab }
            -- a boss's own wipes are told on its row, not as stops of their own
            for _, m in ipairs(tab.marks) do
                if m.kind == "wipe" and m.e and m.e.foe and m.e.foe == md.name then m.ofBoss = true end
            end
        end
    end
    local seen = {}
    for _, s in ipairs(way.seals or {}) do
        local key = tostring(s.place or ""):lower()
        if not seen[key] then
            seen[key] = true
            out[#out + 1] = { kind = "place", t = s.t, name = tostring(s.place), piece = Mp.SidePiece("h_place"), m = s, tab = s.tab, tips = s.tips }
        end
    end
    for i = #out, 1, -1 do
        if out[i].kind == "wipe" and out[i].m.ofBoss then table.remove(out, i) end
    end
    table.sort(out, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        local o = { door = 0, place = 1, boss = 2, wipe = 3 }
        return o[a.kind] < o[b.kind]
    end)
    -- what happened at each place, up to the next stop
    local marks = {}
    for _, tab in ipairs(way.tabs) do for _, m in ipairs(tab.marks) do marks[#marks + 1] = m end end
    for i, s in ipairs(out) do
        s.n = i
        if s.kind == "place" then
            local t1 = out[i + 1] and out[i + 1].t or math.huge
            local loot, quest, falls, said = 0, 0, 0, 0
            for _, m in ipairs(marks) do
                if m.t >= s.t and m.t < t1 then
                    if m.kind == "loot" then loot = loot + 1
                    elseif m.kind == "quest" then quest = quest + 1
                    elseif m.kind == "death" then falls = falls + 1
                    elseif m.kind == "chat" then said = said + 1 end
                end
            end
            local bits = {}
            local stay = s.tips and s.tips[1] and s.tips[1]:match("^Stayed .-: (.+)$")
            if stay then bits[#bits + 1] = stay end
            if quest > 0 and not (stay and stay:find("quest")) then bits[#bits + 1] = quest == 1 and "quest done" or (quest .. " quests done") end
            if falls > 0 and not (stay and stay:find("fall")) then bits[#bits + 1] = falls == 1 and "a fall" or (falls .. " falls") end
            if loot > 0 then bits[#bits + 1] = "loot" end
            if said > 0 then bits[#bits + 1] = "words said" end
            s.words = #bits > 0 and table.concat(bits, ", ") or nil
        end
    end
    return out
end

-- =========================================================
-- A drawer
-- =========================================================
local function Turned(fs, text)
    -- (the tab's name runs up the edge when the client can turn type,
    -- else one letter under the other)
    if fs.SetRotation and pcall(fs.SetRotation, fs, math.pi / 2) then
        fs:SetText(text)
        return
    end
    fs:SetText((text:gsub("(.)", "%1\n"):gsub("\n$", "")))
end

local function MakeDrawer(f, key, title, side)
    local d = CreateFrame("Frame", nil, Mp.over)
    d.key, d.side = key, side
    d:SetFrameLevel((Mp.over:GetFrameLevel() or 1) + 10)
    d.sheet = CreateFrame("Frame", nil, d, UI.BACKDROP)
    d.sheet:SetAllPoints(d)
    UI.Skin(d.sheet, "sheet")
    d.sheet:EnableMouse(true)
    d.head = Mp.Text(d.sheet, "title", 16)
    d.head:SetPoint("TOPLEFT", 14, -14)
    d.head:SetWidth(Mp.DRAWER_W - 28)
    d.head:SetText(title)
    -- the tab on the edge: leather with the name running up it
    d.tab = CreateFrame("Button", nil, Mp.over)
    d.tab:SetFrameLevel(d:GetFrameLevel() + 2)
    d.tab:SetSize(Mp.DRAWER_TAB, 150)
    d.tab.bg = d.tab:CreateTexture(nil, "BACKGROUND")
    d.tab.bg:SetAllPoints(d.tab)
    d.tab.bg:SetColorTexture(0.33, 0.21, 0.12, 0.96)
    d.tab.edge = d.tab:CreateTexture(nil, "BORDER")
    d.tab.edge:SetPoint("TOPLEFT", 1, -1)
    d.tab.edge:SetPoint("BOTTOMRIGHT", -1, 1)
    d.tab.edge:SetColorTexture(0.42, 0.29, 0.17, 0.9)
    d.tab.text = d.tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    UI.BookFont(d.tab.text, "title", 11)
    d.tab.text:SetTextColor(0.95, 0.86, 0.66)
    d.tab.text:SetPoint("CENTER", 0, 0)
    Turned(d.tab.text, title:upper())
    d.tab.tipTitle = "|cffffd100" .. title .. "|r"
    d.tab.tipText = "Pull it out over the map; click again to put it back."
    d.tab:SetScript("OnClick", function() Mp.OpenDrawer(key, not d.open) end)
    d.tab:SetScript("OnEnter", function(self) self.bg:SetColorTexture(0.42, 0.27, 0.15, 0.98) UI.Tooltip(self, self.tipTitle, self.tipText) end)
    d.tab:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0.33, 0.21, 0.12, 0.96) UI.HideTooltip() end)
    d:Hide()
    ns.WatchFrame(d, "map drawer " .. key)
    drawers[key] = d
    return d
end

-- Where a drawer and its tab stand: closed, only the tab on the edge;
-- open (u = 1), the sheet over the map with the tab on its outer edge
local function Place(d, u)
    local stage = Mp.stage
    local w, h = Mp.DRAWER_W, max(120, (stage:GetHeight() or 400) - 16)
    local shift = w * (u or 0)
    d:SetSize(w, h)
    d:ClearAllPoints()
    d.tab:ClearAllPoints()
    if d.side == "LEFT" then
        d:SetPoint("TOPRIGHT", stage, "TOPLEFT", shift, -8)
        d.tab:SetPoint("LEFT", stage, "LEFT", shift - 2, 0)
    else
        d:SetPoint("TOPLEFT", stage, "TOPRIGHT", -shift, -8)
        d.tab:SetPoint("RIGHT", stage, "RIGHT", -shift + 2, 0)
    end
    d:SetShown(u and u > 0.01 or false)
    d.u = u
end

-- Pulls a drawer out (or puts it back); the other one goes back first
function Mp.OpenDrawer(key, on)
    local d = drawers[key]
    if not d then return end
    on = on and true or false
    if on then
        for k, o in pairs(drawers) do if k ~= key and o.open then Mp.OpenDrawer(k, false) end end
        if key == "party" then Mp.Side() Mp.Wake() else Mp.Places() end
    end
    d.open = on
    local from, to = d.u or 0, on and 1 or 0
    if not UI.motion.On() then Place(d, to) return end
    Mp.Tween(d, 0.25, function(u) Place(d, from + (to - from) * Mp.EaseOut(u)) end, function() Place(d, to) end,
        on and "map drawer opens" or "map drawer closes")
    Mp.Wake()
end

-- Shows the drawers' tabs for a size (none on the small map) and puts
-- them where the stage now is
function Mp.ArrangeDrawers(small)
    for key, d in pairs(drawers) do
        local want = not small and (key ~= "party" or Mp.HasPartyPage())
        d.tab:SetShown(want and true or false)
        if not want then d.open = false end
        Place(d, want and (d.open and 1 or 0) or 0)
    end
    Mp.Brass(small)
end

-- =========================================================
-- Places, in order
-- =========================================================
local function StopRow(d, i)
    local r = Mp.placeRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, d.sheet)
    r:SetSize(Mp.DRAWER_W - 28, Mp.STOP_ROW - 2)
    r.ring = r:CreateTexture(nil, "ARTWORK")
    Mp.Tile(r.ring, "marks", "ring")
    r.ring:SetVertexColor(0.25, 0.15, 0.08)
    r.ring:SetSize(22, 22)
    r.ring:SetPoint("LEFT", 0, 0)
    r.num = Mp.Text(r, "body", 11)
    r.num:SetPoint("CENTER", r.ring, "CENTER", 0, 0)
    r.num:SetJustifyH("CENTER")
    r.piece = r:CreateTexture(nil, "ARTWORK")
    r.piece:SetSize(30, 30)
    r.piece:SetPoint("LEFT", r.ring, "RIGHT", 4, 0)
    r.text = Mp.Text(r, "body", 13)
    r.text:SetPoint("TOPLEFT", r.piece, "TOPRIGHT", 6, 2)
    r.text:SetWidth(Mp.DRAWER_W - 28 - 64)
    r.text:SetWordWrap(false)
    r.sub = Mp.Text(r, "italic", 11)
    r.sub:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -1)
    r.sub:SetWidth(Mp.DRAWER_W - 28 - 64)
    r.sub:SetWordWrap(false)
    r.sub:SetTextColor(DIM[1], DIM[2], DIM[3])
    r.rule = r:CreateTexture(nil, "BORDER")
    r.rule:SetHeight(1)
    r.rule:SetPoint("BOTTOMLEFT", 0, -1)
    r.rule:SetPoint("BOTTOMRIGHT", 0, -1)
    r.rule:SetColorTexture(0.40, 0.30, 0.20, 0.25)
    r.lit = r:CreateTexture(nil, "BACKGROUND")
    r.lit:SetAllPoints(r)
    r.lit:SetColorTexture(0.62, 0.40, 0.18, 0.16)
    r.lit:Hide()
    r:SetScript("OnEnter", function(self) self.over = true if self.seal then Mp.Lift(self.seal, true) end Mp.PlaceLook(self) end)
    r:SetScript("OnLeave", function(self) self.over = nil if self.seal then Mp.Lift(self.seal, false) end Mp.PlaceLook(self) end)
    -- (0.8.2: the quill walks there, it does not jump)
    r:SetScript("OnClick", function(self) Mp.GlideTo(self.stop.t, { [self.stop.m] = true }, Mp.WALK_JUMP, true) end)
    Mp.placeRows[i] = r
    return r
end

function Mp.Places()
    local d = drawers.places
    if not d then return end
    local stops = {}
    for _, s in ipairs(Mp.Stops(Mp.way)) do
        -- (the book's map lists only the stops the pages have reached)
        if not (Mp.upTo and s.t > Mp.upTo) then stops[#stops + 1] = s end
    end
    Mp.stops = stops
    for _, r in ipairs(Mp.placeRows) do r:Hide() end
    local room = floor(((d:GetHeight() or 400) - 48 - 60) / Mp.STOP_ROW)
    local shown = min(#stops, max(3, room))
    if #stops > shown then shown = shown - 1 end
    for i = 1, shown do
        local s = stops[i]
        local r = StopRow(d, i)
        r.stop = s
        r.seal = s.kind == "place" and s.m or nil
        r.num:SetText(tostring(s.n))
        Mp.Tile(r.piece, "pieces", s.piece)
        r.text:SetText(s.name)
        r.sub:SetText(Mp.Since(s.t) .. (s.words and (" - " .. s.words) or ""))
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", d.head, "BOTTOMLEFT", 0, -10 - (i - 1) * Mp.STOP_ROW)
        r:Show()
        Mp.PlaceLook(r)
    end
    d.more:ClearAllPoints()
    d.more:SetPoint("TOPLEFT", d.head, "BOTTOMLEFT", 0, -12 - shown * Mp.STOP_ROW)
    d.more:SetText(#stops == 0 and "No places were written down." or (#stops > shown and ("and " .. (#stops - shown) .. " more") or ""))
    local adv = Mp.way and Mp.way.adv
    local counts = (adv and UI.RunCounts) and UI.RunCounts(adv) or ""
    d.counts:SetText(counts ~= "" and ("Along the way: " .. counts .. ".") or "")
end

-- A row of the list: the stop the story is at in red, those to come faint
function Mp.PlaceLook(r)
    local T, s = Mp.T or 0, r.stop
    if not s then return end
    local now
    for _, x in ipairs(Mp.stops or {}) do if x.t <= T then now = x end end
    local lit = r.over or r.lit_ or (Mp.lit and Mp.lit[s.m])
    r.lit:SetShown(lit and true or false)
    if lit then r.text:SetTextColor(0.62, 0.36, 0.04)
    elseif now == s then r.text:SetTextColor(0.55, 0.10, 0.06)
    elseif s.t <= T then r.text:SetTextColor(INK[1], INK[2], INK[3])
    else r.text:SetTextColor(0.52, 0.44, 0.34) end
    r.piece:SetAlpha(s.t <= T and 1 or 0.55)
end

-- the mouse on a piece lights its line of the list
Mp.OnPinHover = function(m, on)
    for _, r in ipairs(Mp.placeRows) do
        if r.stop and r.stop.m == m and r:IsShown() then
            r.lit_ = on or nil
            Mp.PlaceLook(r)
        end
    end
end

-- =========================================================
-- The party
-- =========================================================
local HEALTH = { ["4"] = "Unhurt", ["3"] = "A few scrapes", ["2"] = "Bloodied", ["1"] = "Barely standing", x = "Fallen", ["?"] = "Hard to tell" }
local MANA = { ["3"] = "mana full", ["2"] = "drawing on reserves", ["1"] = "mana running low", ["0"] = "mana spent" }
local TIRED = { [0] = "The party is fresh.", [1] = "The party is steady on its feet.", [2] = "The party is growing tired.", [3] = "The party is weary to the bone." }
Mp.HEALTH, Mp.MANA, Mp.TIRED = HEALTH, MANA, TIRED

local function Row(side, i)
    local r = Mp.rows[i]
    if r then return r end
    local w = Mp.DRAWER_W - 28
    r = CreateFrame("Frame", nil, side.sheet)
    r:SetSize(w, 56)
    r.fig = r:CreateTexture(nil, "ARTWORK")
    -- (0.8.3 test: the figure fills the middle of its square picture; drawn
    -- whole into a narrow box it was a sliver. Its middle, unsqueezed)
    r.fig:SetSize(26, 50)
    r.fig:SetTexCoord(0.27, 0.73, 0.10, 1.0)
    r.fig:SetPoint("LEFT", 4, 0)
    r.name = Mp.Text(r, "body", 14)
    r.name:SetPoint("TOPLEFT", 40, -1)
    r.name:SetWidth(w - 44)
    r.name:SetWordWrap(false)
    r.state = Mp.Text(r, "italic", 12)
    r.state:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.state:SetWidth(w - 44)
    r.state:SetWordWrap(false)
    r.hp = r:CreateTexture(nil, "ARTWORK")
    r.hp:SetHeight(3)
    r.hp:SetPoint("TOPLEFT", r.state, "BOTTOMLEFT", 0, -3)
    r.hp:SetColorTexture(0.55, 0.12, 0.08, 0.85)
    r.mp = r:CreateTexture(nil, "ARTWORK")
    r.mp:SetHeight(3)
    r.mp:SetPoint("TOPLEFT", r.hp, "BOTTOMLEFT", 0, -2)
    r.mp:SetColorTexture(0.15, 0.25, 0.50, 0.85)
    -- 1.0: the bosses this one finished so far ("Finished Aku'mai")
    r.kills = Mp.Text(r, "italic", 11)
    r.kills:SetPoint("TOPLEFT", r.mp, "BOTTOMLEFT", 0, -3)
    r.kills:SetWidth(w - 44)
    r.kills:SetWordWrap(false)
    r.kills:SetTextColor(DIM[1], DIM[2], DIM[3])
    r.hpW, r.mpW = 1, 1
    Mp.rows[i] = r
    return r
end

-- Who a name is: race, sex and class from the run's party, else live
function Mp.Who(name, unit)
    for _, p in ipairs(Mp.roster or {}) do
        local short = ns.StripRealm and ns.StripRealm(p.name) or p.name
        -- (a full name or a first name, either side: old snapshots keep first names)
        if short == name or (short and name and (short:match("^(%S+)") == name or name:match("^(%S+)") == short)) then return p end
    end
    if unit and UnitExists and UnitExists(unit) then
        -- (read through the safe helpers: inside a dungeon the game may
        -- hide a unit's values)
        local okC, _, classFile = pcall(UnitClass, unit)
        local okR, _, _, race = pcall(UnitRace, unit)
        local okS, sex = pcall(UnitSex or function() end, unit)
        return { classFile = okC and ns.SafeStr(classFile) or nil, race = okR and ns.SafeNum(race) or nil, sex = okS and ns.SafeNum(sex) or nil }
    end
    return {}
end

-- The bosses a party page name finished by a moment: "Finished Aku'mai
-- and Kelris", or nil. (Names on the page are first names or full; a
-- finisher is kept by full name.)
function Mp.FinishedBy(way, name, T)
    if not (way and way.finished and type(name) == "string") then return nil end
    local first = name:match("^(%S+)")
    local list = {}
    for _, f in ipairs(way.finished) do
        if f.t <= (T or math.huge) then
            for _, who in ipairs(f.who) do
                if who == name or who:match("^(%S+)") == first then list[#list + 1] = f.foe break end
            end
        end
    end
    if #list == 0 then return nil end
    local text = #list == 1 and list[1] or (table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list])
    return "Finished " .. text
end

function Mp.Side()
    local side = drawers.party
    if not side then return end
    local snap
    if not Mp.live and Mp.snaps and #Mp.snaps > 0 then
        snap = W.SnapAt(Mp.snaps, Mp.T or 0)
        Mp.sideSnap = snap
        side.head:SetText("The party, " .. Mp.Stamp(snap.t) .. " in")
    else
        Mp.sideSnap = nil
        snap = W.Now(Mp.adv and Mp.adv == ns.GetActiveAdventure() and Mp.adv or nil)
        local part = ns.DayPart and ns.DayPart()
        side.head:SetText("Here and now" .. (part and (", " .. part) or ""))
    end
    side.place:SetText(snap.place ~= "" and snap.place or "Somewhere on the road")
    side.tired:SetText(TIRED[snap.f or 0] or "")
    local y = -(14 + 22 + 6 + (side.place:GetStringHeight() or 14) + 6 + 16 + 14)
    for _, r in ipairs(Mp.rows) do r:Hide() end
    for i, m in ipairs(snap.members) do
        if i > 5 then break end
        local r = Row(side, i)
        local p = Mp.Who(m.name, m.unit)
        local path, unknown = ns.ShadowTexture(p.race, p.sex)
        r.fig:SetTexture(path)
        UI.figures.InkFigure(r.fig, unknown)
        local rgb = UI.figures.ClassRGB(p)
        r.name:SetText("|cff" .. UI.figures.Hex({ rgb[1] * 0.62, rgb[2] * 0.62, rgb[3] * 0.62 }) .. m.name .. "|r")
        -- (nothing is shown for one who finished nothing: nobody looks left out)
        r.kills:SetText((Mp.sideSnap and Mp.FinishedBy(Mp.way, m.name, Mp.T)) or "")
        -- (0.8.1 last test: health the game would not tell is left out,
        -- not shown as "Hard to tell" every time)
        local words = HEALTH[m.h] or ""
        if m.h == "?" then words = "" end
        if m.h ~= "x" and MANA[m.m] then words = words ~= "" and (words .. ", " .. MANA[m.m]) or (MANA[m.m]:gsub("^%l", string.upper)) end
        words = words ~= "" and (words .. ".") or ""
        local hp, mp = tonumber(m.h), tonumber(m.m)
        r.hp:SetShown(hp ~= nil)
        r.mp:SetShown(mp ~= nil and m.h ~= "x")
        local hpTo, mpTo = max(1, (hp or 0) / 4 * 120), max(1, (mp or 0) / 3 * 120)
        local same = r.who == m.name
        if same and (words ~= r.words or hpTo ~= r.hpW or mpTo ~= r.mpW) then
            -- the lines ease to their new length and the words change with a short fade
            local hp0, mp0, changed = r.hpW, r.mpW, words ~= r.words
            Mp.Tween(r, 0.3, function(u)
                local e = Mp.EaseOut(u)
                r.hp:SetWidth(hp0 + (hpTo - hp0) * e)
                r.mp:SetWidth(mp0 + (mpTo - mp0) * e)
                if changed then
                    if u >= 0.5 then r.state:SetText(words) end
                    r.state:SetAlpha(u < 0.5 and (1 - u * 2) or (u - 0.5) * 2)
                end
            end, nil, "map party changes")
        else
            r.state:SetText(words)
            r.state:SetAlpha(1)
            r.hp:SetWidth(hpTo)
            r.mp:SetWidth(mpTo)
        end
        r.who, r.words, r.hpW, r.mpW = m.name, words, hpTo, mpTo
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", side.sheet, "TOPLEFT", 14, y)
        r:Show()
        y = y - 64
    end
end

-- =========================================================
-- The brass: +, -, Fit and "Map key"
-- =========================================================
local function Knob(parent, label, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 30, 30)
    b.bg = b:CreateTexture(nil, "ARTWORK")
    b.bg:SetAllPoints(b)
    if w then b.bg:SetTexture(T.brass) else b.bg:SetTexture(T.bookcase.knob.file) end
    b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    UI.BookFont(b.fs, "title", w and 13 or 16)
    b.fs:SetPoint("CENTER", 0, w and 0 or 1)
    b.fs:SetText(label)
    b.fs:SetTextColor(T.brassInk[1], T.brassInk[2], T.brassInk[3])
    -- engraved: a little light caught under the cut
    b.fs:SetShadowColor(T.brassCut[1], T.brassCut[2], T.brassCut[3], T.brassCut[4])
    b.fs:SetShadowOffset(0, -1)
    b:SetScript("OnEnter", function(self)
        self.bg:SetVertexColor(1, 0.92, 0.70)
        if self.tipTitle then UI.Tooltip(self, self.tipTitle, self.tipText) end
    end)
    b:SetScript("OnLeave", function(self) self.bg:SetVertexColor(1, 1, 1) UI.HideTooltip() end)
    return b
end

-- What the marks mean: each piece's own picture and its words (the
-- pieces of the player's side)
Mp.KEY = {
    { "stop", "A stop, numbered in the order you got there" },
    { "boss", "A boss; lying down once beaten" },
    { "party", "Your party, one stone for each friend" },
    { "chest", "Loot" },
    { "lantern", "A moment you marked" },
    { "h_words", "Words worth reading" },
    { "h_fall", "A fall" },
    { "h_wipe", "A wipe" },
    { "h_rest", "A rest by the fire" },
    { "h_flight", "A flight" },
    { "scroll", "A quest done" },
    { "gate", "The way in" },
}

local function MakeKey(stage)
    local c = CreateFrame("Frame", nil, Mp.over, UI.BACKDROP)
    c:SetFrameLevel((Mp.over:GetFrameLevel() or 1) + 14)
    UI.Skin(c, "sheet")
    c:SetSize(300, 64 + #Mp.KEY * 30)
    c:EnableMouse(true)
    c.head = Mp.Text(c, "title", 15)
    c.head:SetPoint("TOPLEFT", 16, -14)
    c.head:SetText("What the marks mean")
    c.rows = {}
    for i, k in ipairs(Mp.KEY) do
        local pic = c:CreateTexture(nil, "ARTWORK")
        pic:SetSize(28, 28)
        pic:SetPoint("TOPLEFT", 16, -38 - (i - 1) * 30)
        local fs = Mp.Text(c, "body", 13)
        fs:SetPoint("LEFT", pic, "RIGHT", 10, 0)
        fs:SetWidth(240)
        fs:SetWordWrap(false)
        fs:SetText(k[2])
        local num
        if k[1] == "stop" then
            num = Mp.Text(c, "body", 11)
            num:SetPoint("CENTER", pic, "CENTER", 0, 0)
            num:SetJustifyH("CENTER")
            num:SetText("2")
        end
        c.rows[i] = { pic = pic, key = k[1], num = num }
    end
    c.foot = Mp.Text(c, "italic", 12)
    c.foot:SetPoint("BOTTOMLEFT", 16, 12)
    c.foot:SetTextColor(DIM[1], DIM[2], DIM[3])
    c.foot:SetText("Rest the mouse on a piece to read it.")
    c:SetScript("OnLeave", function(self) if not self:IsMouseOver() then self:Hide() end end)
    c:Hide()
    ns.WatchFrame(c, "map key card")
    return c
end

-- The key's pictures for the player's side
function Mp.FillKey()
    local c = Mp.key
    if not c then return end
    for _, row in ipairs(c.rows) do
        local pic = row.pic
        pic:SetVertexColor(1, 1, 1)
        if row.key == "stop" then
            Mp.Tile(pic, "marks", "ring")
            pic:SetVertexColor(0.25, 0.15, 0.08)
        elseif row.key == "party" then
            Mp.Tile(pic, "party", (Mp.Faction() == "Alliance" and "alliance" or "horde") .. "1")
        else
            Mp.Tile(pic, "pieces", Mp.SidePiece(row.key))
        end
    end
end

function Mp.ShowKey(on)
    local c = Mp.key
    if not c then return end
    if on then
        Mp.FillKey()
        c:ClearAllPoints()
        c:SetPoint("BOTTOMRIGHT", Mp.brass.help, "TOPRIGHT", 0, 6)
        Mp.OpenDrawer("places", false)
    end
    c:SetShown(on and true or false)
end

-- One small note, once ever: "Scroll to zoom, drag to move"
function Mp.TellZoom()
    local v = Mp.SavedView()
    local note = Mp.brass and Mp.brass.told
    if not note or v.toldZoom or Mp.small then return end
    v.toldZoom = true
    note:Show()
    note:SetAlpha(1)
    ns.SelfCheckSeen("map zoom note", "shown")
    if C_Timer and C_Timer.After then C_Timer.After(Mp.TOLD_SECS, Mp.HideZoomNote) end
end

function Mp.HideZoomNote()
    local note = Mp.brass and Mp.brass.told
    if note and note:IsShown() then note:Hide() end
end

function Mp.MakeBrass()
    local over, stage = Mp.over, Mp.stage
    local br = {}
    Mp.brass = br
    br.plus = Knob(over, "+")
    br.plus.tipTitle, br.plus.tipText = "|cffffd100Closer|r", "The mouse wheel does the same, toward where it points."
    br.plus:SetScript("OnClick", function() Mp.HideZoomNote() Mp.ZoomAt(1.4, true) end)
    br.minus = Knob(over, "-")
    br.minus.tipTitle, br.minus.tipText = "|cffffd100Farther|r", "The mouse wheel does the same."
    br.minus:SetScript("OnClick", function() Mp.HideZoomNote() Mp.ZoomAt(1 / 1.4, true) end)
    br.fit = Knob(over, "Fit", 52)
    br.fit.tipTitle, br.fit.tipText = "|cffffd100Fit|r", "The whole way in view again."
    br.fit:SetScript("OnClick", function() Mp.HideZoomNote() Mp.FitWay() end)
    -- (1.0, seen in game: the small "?" knob went unnoticed; it is a brass
    -- plate that says what it is, beside Fit at the bottom right)
    br.help = Knob(over, "Map key", 84)
    br.help.tipTitle = nil
    br.help:SetScript("OnClick", function() Mp.ShowKey(not Mp.key:IsShown()) end)
    br.help:HookScript("OnEnter", function() Mp.ShowKey(true) end)
    br.help:HookScript("OnLeave", function()
        if Mp.key and not Mp.key:IsMouseOver() then Mp.ShowKey(false) end
    end)
    -- the first-time note, on a slip of paper by the brass
    local told = CreateFrame("Frame", nil, over)
    told:SetFrameLevel((over:GetFrameLevel() or 1) + 6)
    told.slip = told:CreateTexture(nil, "BACKGROUND")
    told.slip:SetAllPoints(told)
    told.slip:SetColorTexture(0.94, 0.88, 0.74, 0.95)
    told.text = Mp.Text(told, "italic", 13)
    told.text:SetPoint("CENTER", 0, 0)
    told.text:SetText("Scroll to zoom, drag to move")
    told:SetSize(210, 26)
    told:Hide()
    br.told = told
    Mp.key = MakeKey(stage)
    for _, b in ipairs({ br.plus, br.minus, br.fit, br.help }) do b:SetFrameLevel((over:GetFrameLevel() or 1) + 5) end
end

-- The brass in the stage's corners (none on the small map)
function Mp.Brass(small)
    local br, stage = Mp.brass, Mp.stage
    if not br then return end
    local e = floor((stage:GetWidth() or 860) * Mp.EDGE + 0.5) + 10
    for _, b in ipairs({ br.plus, br.minus, br.fit, br.help }) do b:SetShown(not small) end
    if small then br.told:Hide() Mp.ShowKey(false) return end
    br.minus:ClearAllPoints()
    br.minus:SetPoint("BOTTOMRIGHT", stage, "BOTTOMRIGHT", -e - 34, e + 4)
    br.plus:ClearAllPoints()
    br.plus:SetPoint("BOTTOM", br.minus, "TOP", 0, 4)
    br.fit:ClearAllPoints()
    br.fit:SetPoint("RIGHT", br.minus, "LEFT", -6, 0)
    br.help:ClearAllPoints()
    br.help:SetPoint("RIGHT", br.fit, "LEFT", -6, 0)
    br.told:ClearAllPoints()
    br.told:SetPoint("BOTTOMRIGHT", br.help, "TOPLEFT", -4, 20)
end

-- Fit: the whole way of this tab in view (a floor is shown whole)
function Mp.FitWay()
    local tab = Mp.tab
    if tab and (tab.kind == "zone" or tab.kind == "plain") then
        local x0, y0, x1, y1 = Mp.Bounds(tab)
        if x0 then Mp.ShowBox(x0, y0, x1, y1, 3) return end
    end
    Mp.ShowBox(0, 0, 1, 1, 1)
end

-- =========================================================
-- Making them (UI_MapWindow's Make calls this once)
-- =========================================================
function Mp.MakeDrawers(f)
    local places = MakeDrawer(f, "places", "Places, in order", "LEFT")
    Mp.places = places
    places.more = Mp.Text(places.sheet, "italic", 12)
    places.counts = Mp.Text(places.sheet, "italic", 12)
    places.counts:SetPoint("BOTTOMLEFT", 14, 30)
    places.counts:SetWidth(Mp.DRAWER_W - 28)
    places.counts:SetJustifyH("LEFT")
    places.counts:SetTextColor(DIM[1], DIM[2], DIM[3])
    places.foot = Mp.Text(places.sheet, "italic", 12)
    places.foot:SetPoint("BOTTOMLEFT", 14, 12)
    places.foot:SetTextColor(DIM[1], DIM[2], DIM[3])
    places.foot:SetText("Click a stop: the map flies there.")

    local side = MakeDrawer(f, "party", "The party", "RIGHT")
    Mp.side = side
    side.place = Mp.Text(side.sheet, "italic", 13)
    side.place:SetPoint("TOPLEFT", side.head, "BOTTOMLEFT", 0, -6)
    side.place:SetWidth(Mp.DRAWER_W - 28)
    side.tired = Mp.Text(side.sheet, "italic", 13)
    side.tired:SetPoint("TOPLEFT", side.place, "BOTTOMLEFT", 0, -6)
    side.tired:SetWidth(Mp.DRAWER_W - 28)
    side.now = UI.CreateSleekButton(side.sheet, 110, 20, "Here and now", "tool")
    side.now:SetPoint("BOTTOMLEFT", 12, 12)
    side.now.tipTitle, side.now.tipText = "|cffffd100Here and now|r", "Where you are and how your party is right now. Play or the slider go back to the run."
    side.now:SetScript("OnClick", function() Mp.live = true Mp.Side() Mp.Wake() end)
    Mp.MakeBrass()
end
