local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The Road (1.0): the keepsake page of how your character grew, on the
-- Journal's right page ("Your road", over the list), and a small road on
-- a kept companion's page in the Companions book. The facts are the
-- Road's (Features/Road/Road.lua); this file only words them: one row per
-- step, the place, who was there and what it came right after. Every
-- tenth step is larger, with its chapter emblem, kept or not; the next
-- round number is "still ahead". A row from a recorded run opens its book.
-- A level is shown through ns.Say (a number in the game telling; in a
-- Full RP telling it reads as a rank and a step, with no number).
-- =========================================================
local A, P = UI.adventures, UI.companions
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

-- "with Morai, after Rethilgore" (plain words from the step's facts)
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
-- The Journal's Road page
-- =========================================================
RO.frame = CreateFrame("Frame", nil, A.recView)
RO.frame:SetPoint("TOPLEFT", A.right, "TOPLEFT", 0, 0)
RO.frame:SetPoint("BOTTOMRIGHT", A.right, "BOTTOMRIGHT", 0, 0)
RO.frame:Hide()
ns.WatchFrame(RO.frame, "road page")
local f = RO.frame

RO.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
RO.head:SetPoint("TOPLEFT", 0, -2)
RO.head:SetPoint("RIGHT", f, "RIGHT", -60, 0)
RO.head:SetJustifyH("LEFT")
RO.head:SetWordWrap(false)
if UI.BookFont then UI.BookFont(RO.head, "title", 17) end
RO.back = A.Link(f, "< The runs", function() RO.Close() end)
RO.back:SetPoint("TOPRIGHT", 0, -4)
RO.back.tipTitle = "|cffffd100The runs|r"
RO.back.tipText = "Back to the run picked on the left."

-- your other characters' roads, as words under the heading
RO.who = {}
RO.rule = f:CreateTexture(nil, "ARTWORK")
RO.rule:SetTexture(UI.SOLID_TEX)
RO.rule:SetVertexColor(0.36, 0.23, 0.10, 0.45)
RO.rule:SetHeight(1)

RO.scroll = CreateFrame("ScrollFrame", "RetoldRoadScroll", f, "UIPanelScrollFrameTemplate")
RO.scroll:SetPoint("BOTTOMRIGHT", -24, 4)
RO.child = CreateFrame("Frame", nil, RO.scroll)
RO.child:SetSize(200, 10)
RO.scroll:SetScrollChild(RO.child)

RO.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
RO.empty:SetJustifyH("LEFT")
RO.empty:SetJustifyV("TOP")
RO.empty:SetSpacing(3)

local function Row(i)
    local r = RO.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, RO.child)
    r.num = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.num:SetPoint("LEFT", 24, 0)
    r.num:SetWidth(34)
    r.num:SetJustifyH("RIGHT")
    r.num:SetWordWrap(false)
    r.emblem = r:CreateTexture(nil, "ARTWORK")
    r.emblem:SetSize(22, 22)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetPoint("LEFT", r.num, "RIGHT", 8, 0)
    r.text:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.rule = r:CreateTexture(nil, "ARTWORK")
    r.rule:SetTexture(UI.SOLID_TEX)
    r.rule:SetVertexColor(0.36, 0.23, 0.10, 0.22)
    r.rule:SetHeight(1)
    r.rule:SetPoint("BOTTOMLEFT", 0, 0)
    r.rule:SetPoint("BOTTOMRIGHT", 0, 0)
    r:SetScript("OnEnter", function(self)
        if self.tipTitle then UI.Tooltip(self, self.tipTitle, unpack(self.tipLines or {})) end
        if self.storyId then self.text:SetAlpha(0.75) end
    end)
    r:SetScript("OnLeave", function(self) self.text:SetAlpha(1) UI.HideTooltip() end)
    r:SetScript("OnClick", function(self) if self.storyId then UI.OpenStoryBook(self.storyId) end end)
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

function RO.Fill()
    local name = RO.name or (ns.Me and ns.Me())
    if not name then return end
    local W = math.floor((f:GetWidth() or 0) > 60 and f:GetWidth() or 320)
    RO.head:SetText(UI.HeadText(First(name) .. "'s Road"))
    -- the other characters, as words
    for _, b in ipairs(RO.who) do b:Hide() end
    local mine = RO.Mine()
    local prev
    if #mine > 1 then
        for i, key in ipairs(mine) do
            local b = RO.who[i]
            if not b then b = A.Link(f, "", nil) RO.who[i] = b end
            A.Relabel(b, ns.SameCharacter(key, name) and ("|cff" .. UI.PAPER.headHex .. First(key) .. "|r") or First(key))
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
    RO.scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    local rowsW = W - 24
    RO.child:SetWidth(rowsW)
    local list = RO.Rows(name)
    local y = 0
    for i, s in ipairs(list) do
        local r = Row(i)
        local mile = ns.IsMilestone(s.level)
        local h = mile and MILE_H or ROW_H
        r:ClearAllPoints()
        r:SetSize(rowsW, h)
        r:SetPoint("TOPLEFT", 0, -y)
        y = y + h
        pcall(r.num.SetFontObject, r.num, mile and GameFontNormalLarge or GameFontNormal)
        r.num:SetText(UI.HeadText(Step(s.level)))
        r.num:SetWidth(ns.FullRp and ns.FullRp() and 110 or 34)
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
        if s.ahead then
            r.text:SetText("|cff" .. MUTED .. "... still ahead|r")
        elseif not e then
            r.text:SetText("|cff" .. MUTED .. "reached before the road was kept|r")
        else
            local where = e.sub or e.zone or "somewhere on the road"
            local detail = RO.Detail(e, true, name)
            r.text:SetText(where .. (detail ~= "" and (" |cff" .. MUTED .. "- " .. detail .. "|r") or ""))
            local st = e.run and ns.StoryForRun and ns.StoryForRun(e.run)
            r.storyId = st and st.id or nil
            r.tipTitle = "|cffffd100" .. ns.Say("level", s.level) .. "|r"
            r.tipLines = TipLines(name, s.level, e)
            if r.storyId then r.tipLines[#r.tipLines + 1] = "|cff8f9ba8Click to open its book.|r" end
        end
        pcall(r.text.SetFontObject, r.text, mile and GameFontNormal or GameFontHighlight)
        r:Show()
    end
    for i = #list + 1, #RO.rows do RO.rows[i]:Hide() end
    RO.child:SetHeight(math.max(10, y))
    RO.empty:ClearAllPoints()
    RO.empty:SetPoint("TOPLEFT", RO.rule, "BOTTOMLEFT", 0, -12)
    RO.empty:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    if #list == 0 then
        RO.empty:SetText(ns.Get("keepRoad") and "Your road starts with the next step you take. Every time you grow, it is written here: where you were, who was with you and what came just before."
            or "Keep my road is off in Options, so no steps are written down.")
        RO.empty:Show()
    else
        RO.empty:Hide()
    end
    local note = tostring(#list)
    if note ~= RO.note then
        RO.note = note
        ns.Debug("ui", "journal road page: " .. #list .. " rows for " .. tostring(name))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("journal road page", #list > 0 and "rows" or "empty") end
    end
end

function RO.Open(name)
    RO.name = name
    RO.open = true
    RO.selAt = ns.state.selectedAdventureId
    A.right:Hide()
    f:Show()
    RO.Fill()
end

function RO.Close()
    RO.open = nil
    f:Hide()
    A.right:Show()
    UI.RefreshAdventuresTab()
end

-- "Your road" on the left page, beside Select
A.roadLink = A.Link(A.list, "Your road", function()
    if RO.open then RO.Close() else RO.Open(nil) end
end)
A.roadLink:SetPoint("RIGHT", A.pickBtn, "LEFT", -12, 0)
A.roadLink.tipTitle = "|cffffd100Your road|r"
A.roadLink.tipText = "Every step your character grew: where, with whom, and what came just before."

-- picking a run on the left brings its page back
function A.AfterRefresh()
    if RO.open and ns.state.selectedAdventureId ~= RO.selAt then
        RO.open = nil
        f:Hide()
    end
    if RO.open then A.right:Hide() RO.Fill() else f:Hide() A.right:Show() end
end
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
