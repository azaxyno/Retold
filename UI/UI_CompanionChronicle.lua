local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- A companion's page, the shared chronicle (1.2). Three pieces, all
-- worded here (the facts come from ns.CompanionChronicle and ns.Bond):
--   the bond line in the head ("7 adventures together. Last walked:
--   Blackfathom Deeps, 8 December. Known since 20 November."),
--   the personality words and where a person came from, in the head,
--   and the "Shared chronicle" list: every book and every quieter time
--   together, newest first, six at a time ("Earlier...").
-- Nothing here is clickable but the book titles and "Earlier...", and
-- nothing has hover text. UI_CompanionPage.lua calls P.chronicle.HeadExtras
-- and P.chronicle.Draw.
-- In character later: a book row reads as a chapter title and where it
-- happened, a quiet row as an evening in a place; only this file's
-- words change.
-- =========================================================
local P = UI.companions
local page = P.page
local Link = P.Link

local STEP = 6
local ROW_H = 30
local C = {}
P.chronicle = C
C.shown = STEP
C.key = nil

local function Line(parent)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end

-- ---- the head: bond line and personality
page.bondLine = Line(page)
page.traitLine = Line(page)
page.bondLine:Hide()
page.traitLine:Hide()

local function Plural(n, one, many) return n == 1 and one or (n .. " " .. many) end

-- "under an hour", "about two hours" (words, not a clock)
local NUMW = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten" }
function C.HowLong(secs)
    secs = tonumber(secs) or 0
    if secs <= 0 then return nil end
    if secs < 3600 then return "under an hour" end
    local h = math.floor(secs / 3600 + 0.5)
    if h <= 1 then return "about an hour" end
    return "about " .. (NUMW[h] or tostring(h)) .. " hours"
end

local function Fell(row)
    if row.source then return nil end
    local f, all = tonumber(row.fell), tonumber(row.partyFell)
    if f and f > 0 then return f == 1 and "they fell once" or (f == 2 and "they fell twice" or "they fell " .. f .. " times") end
    if f == 0 and all == 0 then return "nobody fell" end
    if all and all > 0 and f == 0 then return all == 1 and "one fell" or (all == 2 and "two fell" or all .. " fell") end
    return nil
end

function C.BondLine(key, data, rows)
    if #rows == 0 then return nil end
    local s = #rows == 1 and "One adventure together." or (#rows .. " adventures together.")
    local last = rows[1]
    local day = ns.CompanionCopy.Day(last.at)
    local bits = {}
    if last.place and last.place ~= "" then bits[#bits + 1] = last.place end
    if day then bits[#bits + 1] = day end
    if #bits > 0 then s = s .. " Last walked: " .. table.concat(bits, ", ") .. "." end
    local since = data and ns.StampTime and ns.StampTime(data.firstMet)
    local sday = since and ns.CompanionCopy.Day(since)
    if sday then s = s .. " Known since " .. sday .. "." end
    return s
end

function C.TraitLine(data)
    local words = {}
    local label = {}
    for _, t in ipairs(ns.COMPANION_TRAITS or {}) do label[t.key] = t.label end
    for _, k in ipairs(type(data.traits) == "table" and data.traits or {}) do
        if label[k] then words[#words + 1] = label[k] end
    end
    local from = {}
    if #words > 0 then
        for _, src in ipairs(type(data.traitsFrom) == "table" and data.traitsFrom or {}) do
            if src == "trp3" or src == "msp" then
                from[#from + 1] = "from " .. tostring(ns.COMPANION_TRAIT_SOURCES[src]) break
            end
        end
    end
    local came
    local def = data.importSource and ns.ImportSource and ns.ImportSource(data.importSource)
    if def and def.label then came = "from " .. tostring(def.label) end
    local out = {}
    if #words > 0 then out[#out + 1] = table.concat(words, ", ") end
    if from[1] then out[#out + 1] = from[1] end
    if came then out[#out + 1] = came end
    if #out == 0 then return nil, #words, from[1] ~= nil, came ~= nil end
    return table.concat(out, "   "), #words, from[1] ~= nil, came ~= nil
end

-- Places the head's extra lines under the who line; returns their height.
function C.HeadExtras(key, data, width, muted)
    local rows = ns.CompanionChronicle(key)
    C.rows = rows
    local bond = C.BondLine(key, data, rows)
    local trait, nWords, hasFrom, hasCame = C.TraitLine(data)
    local h, prev = 0, page.who
    for _, pair in ipairs({ { page.bondLine, bond }, { page.traitLine, trait } }) do
        local fs, text = pair[1], pair[2]
        if text then
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -3)
            fs:SetWidth(width)
            fs:SetText("|cff" .. muted .. text .. "|r")
            fs:Show()
            h = h + 3 + math.ceil(fs:GetStringHeight() or 12)
            prev = fs
        else
            fs:SetText("")
            fs:Hide()
        end
    end
    C.head = { bond = bond ~= nil, count = #rows, words = nWords, from = hasFrom or hasCame }
    return h
end

-- ---- the list
local frame = CreateFrame("Frame", nil, page.content)
frame:Hide()
C.frame = frame
frame.heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
frame.heading:SetJustifyH("LEFT")
frame.heading:SetPoint("TOPLEFT", 0, 0)
frame.heading:SetText("Shared chronicle")
frame.rows = {}
frame.more = Link(frame, "Earlier...", function()
    C.shown = C.shown + STEP
    local at = page.scroll:GetVerticalScroll() or 0
    if ns.SelfCheckSeen then ns.SelfCheckSeen("companions page", "chronicle: earlier clicked") end
    if C.key then P.ShowPage(C.key) page.scroll:SetVerticalScroll(at) end
end)
frame.more:Hide()
ns.WatchFrame(frame, "companion chronicle")

local function RowOf(i)
    local r = frame.rows[i]
    if not r then
        r = {}
        r.title = Link(frame, "", nil)
        r.facts = Line(frame)
        r.facts:SetWordWrap(false)
        frame.rows[i] = r
    end
    return r
end

local function Facts(row)
    local bits = {}
    if row.place and row.place ~= "" then bits[#bits + 1] = row.place end
    local day = ns.CompanionCopy.Day(row.at)
    if day then bits[#bits + 1] = day end
    local long = C.HowLong(row.secs)
    if long then bits[#bits + 1] = long end
    local fell = Fell(row)
    if fell then bits[#bits + 1] = fell end
    if row.kind == "run" then bits[#bits + 1] = row.live and "recording" or "no story yet" end
    return table.concat(bits, ", ")
end

local function QuietText(row)
    local day = ns.CompanionCopy.Day(row.at)
    local where = row.place and row.place ~= "" and row.place or nil
    local s
    if row.source then
        local def = ns.ImportSource and ns.ImportSource(row.source)
        s = "Ran " .. (where or "a place") .. " together" .. (day and (", " .. day) or "")
        s = s .. " - via " .. tostring(def and def.label or "another addon")
    else
        s = "An evening" .. (where and (" in " .. where) or "") .. (day and (", " .. day) or "")
    end
    return s .. "."
end

-- Draws the list for key; returns its height (0 when there is nothing).
function C.Draw(key, head, muted, width)
    if C.key ~= key then C.key, C.shown = key, STEP end
    local rows = C.rows or ns.CompanionChronicle(key)
    for _, r in ipairs(frame.rows) do r.title:Hide() r.facts:Hide() end
    frame.more:Hide()
    if #rows == 0 then
        frame:Hide()
        C.report(key, rows, 0, 0)
        return 0
    end
    frame:SetWidth(width)
    frame.heading:SetText("|cff" .. head .. "Shared chronicle|r")
    local y = math.ceil(frame.heading:GetStringHeight() or 14) + 4
    local shown = math.min(#rows, C.shown)
    for i = 1, shown do
        local row, r = rows[i], RowOf(i)
        if row.kind == "quiet" then
            r.title:Hide()
            r.facts:ClearAllPoints()
            r.facts:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -y)
            r.facts:SetWidth(width - 8)
            r.facts:SetWordWrap(true)
            r.facts:SetText("|cff" .. muted .. QuietText(row) .. "|r")
            r.facts:Show()
            y = y + math.ceil(r.facts:GetStringHeight() or 12) + 6
        else
            local title = ns.StripColors(tostring(row.title or "Adventure"))
            if #title > 38 then title = title:sub(1, 36) .. "..." end
            r.title:SetLabel(title, row.kind == "book" and head or muted)
            r.title:SetScript("OnClick", function()
                if ns.SelfCheckSeen then ns.SelfCheckSeen("companions page", "chronicle: a book opened from a row") end
                if row.storyId then UI.OpenChronicle(row.storyId) elseif row.runId then UI.OpenRecording(row.runId) end
            end)
            r.title:ClearAllPoints()
            r.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -y)
            r.title:Show()
            r.facts:ClearAllPoints()
            r.facts:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -(y + 15))
            r.facts:SetWidth(width - 8)
            r.facts:SetWordWrap(false)
            r.facts:SetText("|cff" .. muted .. Facts(row) .. "|r")
            r.facts:Show()
            y = y + ROW_H
        end
    end
    if #rows > shown then
        frame.more:SetLabel("Earlier...", head)
        frame.more:ClearAllPoints()
        frame.more:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -y)
        frame.more:Show()
        y = y + 20
    end
    frame:SetHeight(y)
    frame:Show()
    C.report(key, rows, shown, y)
    return y
end

-- ---- in-game proof: what was drawn, once per change, no name in it
local lastSig
function C.report(key, rows, shown, height)
    local b, r, q, i = 0, 0, 0, 0
    for _, row in ipairs(rows) do
        if row.kind == "book" then b = b + 1 elseif row.kind == "run" then r = r + 1 else q = q + 1 end
        if row.source then i = i + 1 end
    end
    local h = C.head or {}
    local overlap = false
    local function Box(o)
        if not o or not o.IsShown or not o:IsShown() then return nil end
        local l, rr, t, bt = o.GetLeft and o:GetLeft(), o.GetRight and o:GetRight(), o.GetTop and o:GetTop(), o.GetBottom and o:GetBottom()
        if l and rr and t and bt then return l, rr, t, bt end
    end
    local headW = page.who and page.who:GetWidth() or 0
    for _, fs in ipairs({ page.bondLine, page.traitLine }) do
        local l, rr, t, bt = Box(fs)
        if l then
            for _, btn in ipairs({ page.editBtn, page.pinBtn }) do
                local l2, r2, t2, b2 = Box(btn)
                if l2 and l < r2 and l2 < rr and bt < t2 and b2 < t then overlap = true end
            end
        end
        if fs:IsShown() and (fs:GetStringWidth() or 0) > (fs:GetWidth() or 0) + 1 and fs:GetWidth() > 0 then overlap = true end
    end
    local sig = table.concat({ #rows, shown, tostring(frame.more:IsShown()), tostring(h.bond), h.count or 0, h.words or 0,
        tostring(h.from), tostring(overlap), math.floor(height) }, "|")
    if sig == lastSig then return end
    lastSig = sig
    ns.Debug("ui", string.format("companion chronicle: %d rows (%d books, %d runs, %d quiet, %d imported), shown %d, earlier link %s, bond line %s [count %d], personality words %d, source label %s, content height %d in a page of %d, head height %d%s",
        #rows, b, r, q, i, shown, frame.more:IsShown() and "yes" or "no", h.bond and "yes" or "no", h.count or 0, h.words or 0,
        h.from and "yes" or "no", math.floor(height), math.floor(page.scroll:GetHeight() or 0), math.floor(headW > 0 and (page.rule:GetTop() and page:GetTop() and (page:GetTop() - page.rule:GetTop()) or 0) or 0),
        overlap and " OVERLAP" or ""))
    if ns.SelfCheckSeen and #rows > 0 then ns.SelfCheckSeen("companions page", "chronicle drawn") end
end

ns.Listen("companionChanged", function() lastSig = nil end)
