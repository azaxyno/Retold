local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The Road (1.0): the keepsake page of how your character grew, on My
-- Journey's "Your Road" pill (1.4, package 2F), and a small road on
-- a kept companion's page in the Companions book. The facts are the
-- Road's (Features/Road/Road.lua); this file only words them: one row per
-- step, the place, who was there and what it came right after. Every
-- tenth step is larger, with its chapter emblem, kept or not; the next
-- round number is "still ahead". A row from a recorded run opens its book.
-- A level is shown through ns.Say (a number in the game telling; in a
-- Full RP telling it reads as a rank and a step, with no number).
-- =========================================================
local P = UI.companions
local RO = { rows = {} }
UI.road = RO
local ROW_H, MILE_H = 22, 30

local function Hex(c) return string.format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
local MUTED = Hex(UI.PAPER.muted)

local function First(name) return (tostring(name or ""):match("^(%S+)")) or tostring(name or "") end

local function Names(list)
    local n = {}
    for i, x in ipairs(list or {}) do n[i] = First(x) end
    if #n == 0 then return nil end
    if #n > 3 then return #n .. " friends" end
    if #n == 1 then return n[1] end
    return table.concat(n, ", ", 1, #n - 1) .. " and " .. n[#n]
end

local AFTER = {
    quest = function(n) return n and ("after " .. n) or "after an errand" end,
    boss = function(n) return n and ("after " .. n) or "after a hard fight" end,
    fall = function() return "after a fall" end,
    place = function(n) return n and ("on reaching " .. n) or "on the road" end,
    fight = function() return "mid-fight" end,
}

-- "with Corwin, after Rethilgore" (plain words from the step's facts)
function RO.Detail(e, mine, me)
    if type(e) ~= "table" then return "" end
    if e.apart then return "while apart" end
    local bits = {}
    local with = {}
    for _, n in ipairs(type(e.with) == "table" and e.with or {}) do
        if not ns.SameCharacter(n, me) then with[#with + 1] = n end
    end
    local names = Names(with)
    if names then bits[#bits + 1] = "with " .. names
    elseif mine then bits[#bits + 1] = "alone" end
    local a = type(e.after) == "table" and AFTER[e.after.kind]
    if a then bits[#bits + 1] = a(e.after.name) end
    return table.concat(bits, ", ")
end

-- The step's title: "24" in the game telling (the page's number column),
-- the words in a Full RP telling
local function Step(level)
    if ns.FullRp and ns.FullRp() then return ns.Say("level", level) end
    return tostring(level)
end

-- What the Road page lists for someone: { level, entry, ahead = true }
function RO.Rows(name)
    local out, seen, top = {}, {}, 0
    for _, s in ipairs(ns.RoadOf(name)) do
        out[#out + 1] = { level = s.level, entry = s.entry }
        seen[s.level] = true
        top = math.max(top, s.level)
    end
    -- every tenth step shows, kept or not (it was reached before the road
    -- was kept); the next round one is still ahead
    for lv = ns.ROAD_STEP, top, ns.ROAD_STEP do
        if not seen[lv] then out[#out + 1] = { level = lv } end
    end
    local nextRound = (math.floor(top / ns.ROAD_STEP) + 1) * ns.ROAD_STEP
    if top > 0 and nextRound <= 60 then out[#out + 1] = { level = nextRound, ahead = true } end
    table.sort(out, function(a, b) return a.level < b.level end)
    return out
end

-- =========================================================
-- Your Road (1.4, package 2F): the pill "Your Road" of My Journey shows it
-- on the open book's left page (UI.journey.roadHost, under the pills). It
-- left the Journal's right page, where it stood beside Select until 1.4.
-- Dark ink on the cream paper, book faces; a row of a recorded run opens
-- its book.
-- =========================================================
local J, TL = UI.journey, UI.tale
local INK = TL.INK
RO.frame = J.roadHost
ns.WatchFrame(RO.frame, "road page")
local f = RO.frame
local PAGE_W = TL.pageL.rect.w
RO.ROW = { num = 40, emblem = 22, size = 15, mile = 16 }

RO.head = TL.Text(f, "title", 20)
RO.head:SetPoint("TOPLEFT", 0, -4)
RO.head:SetWidth(PAGE_W)
RO.head:SetWordWrap(false)

-- your other characters' roads, as words under the heading
RO.who = {}
RO.rule = f:CreateTexture(nil, "ARTWORK")
RO.rule:SetTexture(UI.SOLID_TEX)
RO.rule:SetVertexColor(INK[1], INK[2], INK[3], 0.3)
RO.rule:SetHeight(1)

-- (the game's own scroll frame, through the native door: its bar is looked
-- at again after the play probe)
local tpl = UI.Native and UI.Native.Template and UI.Native.Template("UIPanelScrollFrameTemplate", nil, "ScrollFrame")
RO.scroll = CreateFrame("ScrollFrame", "RetoldRoadScroll", f, tpl)
RO.scroll:SetPoint("BOTTOMRIGHT", tpl and -24 or 0, 18)
RO.child = CreateFrame("Frame", nil, RO.scroll)
RO.child:SetSize(200, 10)
RO.scroll:SetScrollChild(RO.child)
RO.scroll:EnableMouseWheel(true)
RO.scroll:SetScript("OnMouseWheel", function(self, d)
    local range = math.max(0, (RO.child:GetHeight() or 0) - (self:GetHeight() or 0))
    self:SetVerticalScroll(math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - d * 40)))
end)
RO.barW = tpl and 24 or 0

RO.empty = TL.Text(f, "italic", 15)
RO.empty:SetJustifyH("LEFT")
RO.empty:SetJustifyV("TOP")
RO.empty:SetSpacing(3)

local function Row(i)
    local r = RO.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, RO.child)
    r.num = TL.Text(r, "title", RO.ROW.size, "RIGHT")
    r.num:SetPoint("LEFT", 24, 0)
    r.num:SetWidth(RO.ROW.num)
    r.num:SetJustifyV("MIDDLE")
    r.num:SetWordWrap(false)
    r.emblem = r:CreateTexture(nil, "ARTWORK")
    r.emblem:SetSize(RO.ROW.emblem, RO.ROW.emblem)
    r.text = TL.Text(r, "body", RO.ROW.size)
    r.text:SetPoint("LEFT", r.num, "RIGHT", 8, 0)
    r.text:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.text:SetJustifyV("MIDDLE")
    r.text:SetWordWrap(false)
    r.rule = r:CreateTexture(nil, "ARTWORK")
    r.rule:SetTexture(UI.SOLID_TEX)
    r.rule:SetVertexColor(INK[1], INK[2], INK[3], 0.18)
    r.rule:SetHeight(1)
    r.rule:SetPoint("BOTTOMLEFT", 0, 0)
    r.rule:SetPoint("BOTTOMRIGHT", 0, 0)
    r:SetScript("OnEnter", function(self)
        if self.tipTitle then UI.Tooltip(self, self.tipTitle) end
        if self.storyId then self.text:SetAlpha(0.75) end
    end)
    r:SetScript("OnLeave", function(self) self.text:SetAlpha(1) UI.HideTooltip() end)
    r:SetScript("OnClick", function(self) if self.storyId then UI.OpenChronicle(self.storyId) end end)
    r.tipAnchor = "ANCHOR_RIGHT"
    RO.rows[i] = r
    return r
end

-- What the card says about a step (the Road's facts since the step before)
local function TipLines(name, level, entry)
    local lines = {}
    local where = entry.zone and (entry.sub and (entry.sub .. ", " .. entry.zone) or entry.zone)
    local when = entry.t and date and date("%d %b %Y", entry.t)
    if where or when then lines[#lines + 1] = (where or "") .. ((where and when) and ", " or "") .. (when or "") end
    local sum = ns.LevelSummary(name, level)
    local since = sum and sum.since
    if since and since.runs > 0 then
        local s = {}
        if since.evenings > 0 then s[#s + 1] = since.evenings .. (since.evenings == 1 and " evening" or " evenings") .. " on the road" end
        if #since.people > 0 then s[#s + 1] = "with " .. Names(since.people) end
        if #since.bosses > 0 then s[#s + 1] = "foes like " .. since.bosses[1] end
        lines[#lines + 1] = "|cff" .. MUTED .. "Since the step before:|r " .. table.concat(s, ", ")
    end
    for _, l in ipairs(sum and sum.learned or {}) do
        lines[#lines + 1] = "|cff" .. MUTED .. "Learned after:|r " .. l.what
    end
    return lines
end

-- Your own characters that have a road (yours first)
function RO.Mine()
    local me = ns.Me and ns.Me()
    local out = {}
    for key, r in pairs(type(RetoldDB) == "table" and type(RetoldDB.road) == "table" and RetoldDB.road or {}) do
        if type(r) == "table" and r.mine and not ns.SameCharacter(key, me) then out[#out + 1] = key end
    end
    table.sort(out)
    if me then table.insert(out, 1, me) end
    return out
end

local MUTED_INK = "6b5236"
-- (Round B2) the warm ribbon bar in place of the game's grey one, laid on the
-- first fill: UI_WarmScroll.lua loads after this file
function RO.DressBar()
    if RO.scroll.warmBar or not UI.WarmScroll then return RO.scroll.warmBar end
    local ok, bar = pcall(UI.WarmScroll, RO.scroll, { gap = 4 })
    RO.barKind = ok and bar and "warm ribbon" or "game"
    ns.Debug("ui", "your road scroll bar: " .. RO.barKind)
    if ns.SelfCheckNote then ns.SelfCheckNote("your road scroll bar", RO.barKind) end
    if not (ok and bar) and UI.Loud then UI.Loud("your road", "the warm scroll bar was not laid; the game's bar stays") end
    return ok and bar or nil
end
function RO.Fill()
    local name = RO.name or (ns.Me and ns.Me())
    if not name then return end
    RO.DressBar()
    local W = PAGE_W
    TL.Font(RO.head, "title", 20)
    RO.head:SetText("|cff" .. TL.RED .. First(name) .. "'s Road|r")
    -- the other characters, as words
    for _, b in ipairs(RO.who) do b:Hide() end
    local mine = RO.Mine()
    local prev
    if #mine > 1 then
        for i, key in ipairs(mine) do
            local b = RO.who[i]
            if not b then
                b = TL.WordLink(f, 80, 18, "", nil)
                b.text:ClearAllPoints()
                b.text:SetPoint("LEFT", 2, 0)
                b.text:SetJustifyH("LEFT")
                RO.who[i] = b
            end
            b.SetLabel(First(key), ns.SameCharacter(key, name))
            b:SetWidth(math.ceil(TL.Unbounded(b.text) + 8))
            b:SetScript("OnClick", function() RO.name = key RO.Fill() end)
            b:ClearAllPoints()
            if prev then b:SetPoint("LEFT", prev, "RIGHT", 12, 0) else b:SetPoint("TOPLEFT", RO.head, "BOTTOMLEFT", 0, -6) end
            b:Show()
            prev = b
        end
    end
    RO.rule:ClearAllPoints()
    RO.rule:SetPoint("TOPLEFT", prev or RO.head, "BOTTOMLEFT", 0, -8)
    RO.rule:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    RO.scroll:ClearAllPoints()
    RO.scroll:SetPoint("TOPLEFT", RO.rule, "BOTTOMLEFT", 0, -8)
    RO.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -RO.barW, 18)
    local rowsW = W - RO.barW
    RO.child:SetWidth(rowsW)
    local list = RO.Rows(name)
    local y = 0
    local full = ns.FullRp and ns.FullRp()
    for i, s in ipairs(list) do
        local r = Row(i)
        local mile = ns.IsMilestone(s.level)
        local h = mile and MILE_H or ROW_H
        r:ClearAllPoints()
        r:SetSize(rowsW, h)
        r:SetPoint("TOPLEFT", 0, -y)
        y = y + h
        TL.Font(r.num, "title", mile and RO.ROW.mile or RO.ROW.size)
        r.num:SetText("|cff" .. TL.RED .. Step(s.level) .. "|r")
        r.num:SetWidth(full and 110 or RO.ROW.num)
        local key = mile and ns.MilestoneEmblem(s.level)
        if key and ns.EmblemPath then
            r.emblem:SetTexture(ns.EmblemPath(key))
            r.emblem:ClearAllPoints()
            r.emblem:SetPoint("LEFT", 0, 0)
            r.emblem:SetAlpha(s.ahead and 0.45 or 1)
            r.emblem:Show()
        else
            r.emblem:Hide()
        end
        local e = s.entry
        r.storyId, r.tipTitle, r.tipLines = nil, nil, nil
        TL.Font(r.text, mile and "title" or "body", RO.ROW.size)
        if s.ahead then
            r.text:SetText("|cff" .. MUTED_INK .. "... still ahead|r")
        elseif not e then
            r.text:SetText("|cff" .. MUTED_INK .. "reached before the road was kept|r")
        else
            local where = e.sub or e.zone or "somewhere on the road"
            local detail = RO.Detail(e, true, name)
            r.text:SetText(where .. (detail ~= "" and (" |cff" .. MUTED_INK .. "- " .. detail .. "|r") or ""))
            local st = e.run and ns.StoryForRun and ns.StoryForRun(e.run)
            r.storyId = st and st.id or nil
            r.tipTitle = "|cffffd100" .. ns.Say("level", s.level) .. "|r"
            r.tipLines = TipLines(name, s.level, e)
            if r.storyId then r.tipLines[#r.tipLines + 1] = "|cff8f9ba8Click to open its book.|r" end
        end
        r:Show()
    end
    for i = #list + 1, #RO.rows do RO.rows[i]:Hide() end
    RO.child:SetHeight(math.max(10, y))
    RO.empty:ClearAllPoints()
    RO.empty:SetPoint("TOPLEFT", RO.rule, "BOTTOMLEFT", 0, -12)
    RO.empty:SetPoint("RIGHT", f, "RIGHT", -20, 0)
    if #list == 0 then
        TL.Font(RO.empty, "italic", 15)
        RO.empty:SetText(ns.Get("keepRoad") and "Your road starts with the next step you take. Every time you grow, it is written here: where you were, who was with you and what came just before."
            or "Keep my road is off in Options, so no steps are written down.")
        RO.empty:Show()
    else
        RO.empty:Hide()
    end
    local note = tostring(#list) .. tostring(name)
    if note ~= RO.note then
        RO.note = note
        ns.Debug("ui", string.format("journey road page: %d rows for %s, %d wide, shown %s", #list, tostring(name), rowsW,
            tostring(f:IsVisible() and true or false)))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("journey road page", #list > 0 and "rows" or "empty") end
    end
end

-- Opens Your Road in My Journey (another character's when named)
function RO.Open(name)
    RO.name = name
    if not (TL.frame:IsShown() and TL.layout == "volume") then
        if J.Open then J.Open() end
    end
    J.SetPill("road")
    RO.Fill()
    return true
end
function RO.Close()
    if J.pill == "road" then J.SetPill("all") end
end
function RO.IsOpen() return J.pill == "road" and f:IsShown() end
ns.Listen("roadChanged", function() if f:IsVisible() then RO.Fill() end end)

-- =========================================================
-- A kept companion's small road (their page in the Companions book):
-- the latest steps, newest first. nil when nothing is kept.
-- =========================================================
function P.RoadText(key, head, most)
    local road = ns.RoadOf(key)
    if #road == 0 then return nil end
    local lines = { "|cff" .. head .. "Their road|r" }
    for i = #road, math.max(1, #road - (most or 4) + 1), -1 do
        local s = road[i]
        local e = s.entry
        local detail
        if e.apart then detail = "while apart"
        else
            local d = RO.Detail(e, false, key)
            detail = (e.zone or "") .. (d ~= "" and (", " .. d) or "")
        end
        lines[#lines + 1] = ns.Say("level", s.level) .. ": |cff" .. MUTED .. detail .. "|r"
    end
    return table.concat(lines, "\n")
end
